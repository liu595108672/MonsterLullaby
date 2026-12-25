class_name SkeletonActor
extends Node2D

## 骨骼纸偶（Skeleton2D + Polygon2D）。
## 把一张待机原画按部件切成多边形，每块 100% 绑定一根 Bone2D，由程序化骨架动画驱动：
## 待机呼吸、走路摆腿、蓄力/出手/收招、受击、倒地。
## 对外接口与 PoseSprite 严格对齐（setup / tick / attack / hurt / death / reset_pose /
## current_frame_index / has_tex / state / home / modulate），Player 按 sprite key 自动选用。

var rig: Dictionary = {}
var style := ""
var skel: Skeleton2D = null
var bones: Dictionary = {}        # 骨骼名 -> Bone2D
var bone_paths: Dictionary = {}   # 骨骼名 -> 从 Skeleton2D 根算起的节点路径
var rest_pos: Dictionary = {}     # 骨骼名 -> 静止位（父骨骼局部坐标）

var has_tex := false
var state := "idle"        # idle / walk / attack / hurt / dead
var state_t := 0.0
var clock := 0.0
var walk_t := 0.0
var frame_i := 0
var face_x := 1.0
var home := Vector2.ZERO

var _frozen := false
var _moving := false
var _ratio := 0.0
var _prof: Dictionary = {}
var _hurt_vec := Vector2.ZERO
var _atk_kind := "melee_arc"


static func has_rig(key: String) -> bool:
	return SkeletonRigs.RIGS.has(key)


func setup(key: String, body_h: float) -> void:
	if not SkeletonRigs.RIGS.has(key):
		return
	rig = SkeletonRigs.RIGS[key]
	style = String(rig.get("style", key))
	var tex: Texture2D = load(String(rig["image"]))
	if tex == null:
		return
	clock = randf_range(0.0, 8.0)
	var s: float = body_h / float(rig["ref_h"])
	skel = Skeleton2D.new()
	skel.name = "Skel"
	skel.scale = Vector2(s, s)
	var feet: Vector2 = rig["feet"]
	skel.position = Vector2(-feet.x * s, -feet.y * s)
	add_child(skel)

	# ---- 骨骼：先建父，再加子；rest 用父骨骼局部坐标
	var at_map: Dictionary = {}
	for bd in rig["bones"]:
		at_map[String(bd["name"])] = bd["at"]
	for bd in rig["bones"]:
		var bname := String(bd["name"])
		var pname := String(bd.get("parent", ""))
		var at: Vector2 = bd["at"]
		var b := Bone2D.new()
		b.name = bname
		b.set_autocalculate_length_and_angle(false)
		b.length = 16.0
		if pname == "":
			b.position = at
			skel.add_child(b)
		else:
			var pb: Bone2D = bones[pname]
			b.position = at - (at_map[pname] as Vector2)
			pb.add_child(b)
		b.rest = Transform2D(0.0, b.position)
		bones[bname] = b
		rest_pos[bname] = b.position
		bone_paths[bname] = (bname if pname == "" else String(bone_paths[pname]) + "/" + bname)

	# ---- 部件：每块 Polygon2D 直接贴在原图像素坐标系里，uv = 顶点坐标，
	#      再整块绑到一根骨头上（权重全 1 = 刚体跟随）
	for pd in rig["parts"]:
		var poly := Polygon2D.new()
		var pts: PackedVector2Array = PackedVector2Array(pd["poly"])
		poly.polygon = pts
		if pd.has("color"):
			poly.color = pd["color"]
		else:
			poly.texture = tex
			if pd.has("uv_off"):
				# 错位 UV：把别处的原画纹理（干净盔甲/披风）采样到垫底块上
				var off: Vector2 = pd["uv_off"]
				var uv := PackedVector2Array()
				for p in pts:
					uv.append(p + off)
				poly.uv = uv
			elif pd.has("uv_mirror_x"):
				# 镜像采样：以 x=axis 为镜轴，接缝处与原图纹理对齐（胸口缺口垫底用）
				var mx: float = float(pd["uv_mirror_x"])
				var uvm := PackedVector2Array()
				for p in pts:
					uvm.append(Vector2(2.0 * mx - p.x, p.y))
				poly.uv = uvm
			else:
				poly.uv = pts
		skel.add_child(poly)
		poly.skeleton = NodePath("..")
		if pd.has("bone"):
			var w := PackedFloat32Array()
			for i in pts.size():
				w.append(1.0)
			# add_bone 的路径是相对 Skeleton2D 的完整节点路径（root/body/arm_front）
			poly.add_bone(NodePath(String(bone_paths[String(pd["bone"])])), w)
		poly.z_index = int(pd.get("z", 0))
	has_tex = true
	_reset_pose()


# ------------------------------------------------------------------ 每帧驱动
func tick(delta: float, moving: bool, speed_ratio: float, facing_x: float) -> void:
	clock += delta
	if facing_x < -0.05:
		face_x = -1.0
	elif facing_x > 0.05:
		face_x = 1.0
	scale.x = face_x
	if _frozen or not has_tex:
		return
	_moving = moving
	_ratio = clampf(speed_ratio, 0.0, 1.0)
	position = home
	if state == "attack":
		state_t += delta
		if state_t >= _attack_total():
			state = "walk" if _moving else "idle"
			state_t = 0.0
	elif state == "hurt":
		state_t += delta
		if state_t >= 0.20:
			state = "walk" if _moving else "idle"
			state_t = 0.0
	elif state == "dead":
		return
	else:
		state = "walk" if _moving else "idle"
	if _moving:
		walk_t += delta * (3.5 + 5.0 * _ratio)
		frame_i = int(floor(walk_t))
	else:
		frame_i = 0
	_apply_pose()


func current_frame_index() -> int:
	return frame_i


func attack(kind: String) -> void:
	if not has_tex or state == "dead":
		return
	_prof = PoseSprite.PROFILES.get(kind, PoseSprite.PROFILES["melee_arc"])
	_atk_kind = kind
	state = "attack"
	state_t = 0.0


func hurt(dir: Vector2) -> void:
	if not has_tex or state == "dead":
		return
	_hurt_vec = dir.normalized() if dir.length_squared() > 0.001 else Vector2.ZERO
	state = "hurt"
	state_t = 0.0


func death() -> void:
	if not has_tex or state == "dead":
		return
	state = "dead"
	_frozen = true
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "rotation", -face_x * deg_to_rad(78.0), 0.36).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(self, "position:y", home.y + 4.0, 0.36)
	tw.tween_property(self, "modulate:a", 0.0, 0.42).set_delay(0.18)


func reset_pose() -> void:
	state = "idle"
	state_t = 0.0
	_frozen = false
	position = home
	rotation = 0.0
	scale = Vector2(face_x, 1.0)
	modulate.a = 1.0
	_reset_pose()


# ------------------------------------------------------------------ 姿态
func _reset_pose() -> void:
	for n in bones.keys():
		var b: Bone2D = bones[n]
		b.rotation = 0.0
		b.position = rest_pos[n]


func _rot(bname: String, ang: float) -> void:
	var b: Bone2D = bones.get(bname, null)
	if b != null:
		b.rotation += ang


func _shift(bname: String, off: Vector2) -> void:
	var b: Bone2D = bones.get(bname, null)
	if b != null:
		b.position += off


func _apply_pose() -> void:
	if not has_tex:
		return
	_reset_pose()
	if _moving:
		if style == "dancer":
			_dancer_walk(_ratio)
		else:
			_knight_walk(_ratio)
	else:
		if style == "dancer":
			_dancer_idle()
		else:
			_knight_idle()
	if state == "attack":
		if style == "dancer":
			_dancer_attack()
		else:
			_knight_attack()
	elif state == "hurt":
		_hurt_pose()


func _attack_total() -> float:
	return float(_prof.get("windup", 0.08)) + float(_prof.get("strike", 0.06)) + float(_prof.get("recover", 0.14))


func _ease_out(t: float) -> float:
	var x := clampf(t, 0.0, 1.0)
	return 1.0 - pow(1.0 - x, 3.0)


# ---------------- 铁皮骑士：重甲、沉重、大开大合
## 持剑备战姿：手臂前举、剑斜指前方（原画垂剑在腰侧，在游戏尺寸下像插在腰间）
const KNIGHT_ARM_READY := -0.40


func _knight_idle() -> void:
	var t := clock
	_shift("body", Vector2(0.0, sin(t * 2.2) * 5.0))
	_rot("body", sin(t * 1.1) * 0.02)
	_rot("head", sin(t * 1.3 + 0.6) * 0.03 - 0.02)
	_rot("arm_front", KNIGHT_ARM_READY + sin(t * 2.2 + 0.8) * 0.035)
	_rot("arm_back", sin(t * 2.2) * 0.04)
	_rot("cape_l", sin(t * 1.4 + 0.3) * 0.06 + 0.02)
	_rot("cape_r", sin(t * 1.4 + 1.2) * 0.06)


func _knight_walk(r: float) -> void:
	var p := walk_t * PI
	var sw: float = 0.34 + 0.08 * r
	_rot("leg_front", sin(p) * sw)
	_rot("leg_back", -sin(p) * sw)
	_rot("body", 0.05 + 0.03 * r + sin(p * 2.0) * 0.015)
	_shift("body", Vector2(sin(p) * 5.0, -absf(sin(p)) * (9.0 + 5.0 * r)))
	_rot("head", -0.04 - sin(p * 2.0) * 0.02)
	_rot("arm_front", KNIGHT_ARM_READY - sin(p) * 0.08)
	_rot("arm_back", sin(p) * 0.30)
	_rot("cape_l", sin(p * 2.0 + 0.5) * 0.07 + 0.05)
	_rot("cape_r", sin(p * 2.0 + 1.3) * 0.07 + 0.06)


func _knight_attack() -> void:
	var w: float = float(_prof.get("windup", 0.08))
	var st: float = float(_prof.get("strike", 0.06))
	var r: float = float(_prof.get("recover", 0.14))
	var t := state_t
	var arm_peak := 1.15      # 举剑后仰
	var arm_hit := -1.30      # 前斩
	var body_back := -0.075
	var body_hit := 0.16
	var lunge := 12.0
	# 基础层已经加了 KNIGHT_ARM_READY（持剑姿），这里都是相对它的增量
	if t < w:
		var k: float = _ease_out(t / maxf(w, 0.001))
		_rot("arm_front", lerpf(KNIGHT_ARM_READY, arm_peak, k) - KNIGHT_ARM_READY)
		_rot("body", body_back * k)
		_rot("head", -0.05 * k)
		_shift("body", Vector2(-5.0 * k, -2.0 * k))
	elif t < w + st:
		var k2: float = (t - w) / maxf(st, 0.001)
		var e: float = _ease_out(k2)
		_rot("arm_front", lerpf(arm_peak, arm_hit, e) - KNIGHT_ARM_READY)
		_rot("body", lerpf(body_back, body_hit, e))
		_rot("head", lerpf(-0.05, 0.03, e))
		_shift("body", Vector2(lerpf(-5.0, lunge, e), -3.0 * sin(k2 * PI)))
	else:
		var k3: float = clampf((t - w - st) / maxf(r, 0.001), 0.0, 1.0)
		var e3: float = _ease_out(k3)
		_rot("arm_front", lerpf(arm_hit, KNIGHT_ARM_READY, e3) - KNIGHT_ARM_READY)
		_rot("body", lerpf(body_hit, 0.0, e3))
		_rot("head", lerpf(0.03, 0.0, e3))
		_shift("body", Vector2(lerpf(lunge, 0.0, e3), 0.0))


# ---------------- 紫电妖姬：轻盈、飘、裙摆滞后
func _dancer_idle() -> void:
	var t := clock
	var sway: float = sin(t * 1.5)
	_shift("torso", Vector2(sway * 6.0, sin(t * 2.1) * 3.0))
	_rot("torso", sway * 0.035)
	_rot("head", sin(t * 1.3 + 0.9) * 0.05)
	_rot("arm_l", sin(t * 1.5 + 1.0) * 0.07 - 0.02)
	_rot("arm_r", sin(t * 1.5 + 2.2) * 0.06)
	_rot("skirt_l", sin(t * 1.4 + 0.3) * 0.06)
	_rot("skirt_r", sin(t * 1.4 + 1.5) * 0.06)
	_rot("leg", sin(t * 1.8) * 0.015)


func _dancer_walk(r: float) -> void:
	var p := walk_t * PI
	var sway: float = sin(p)
	_shift("torso", Vector2(sway * 8.0, -absf(sin(p)) * (5.0 + 3.5 * r)))
	_rot("torso", sway * 0.05 + 0.03)
	_rot("head", -sway * 0.04)
	_rot("leg", sin(p) * 0.30)
	_rot("arm_l", sin(p + 0.8) * 0.14)
	_rot("arm_r", -sin(p) * 0.16)
	_rot("skirt_l", sin(p - 0.5) * 0.22 + 0.05)
	_rot("skirt_r", sin(p - 1.1) * 0.22 + 0.05)


func _dancer_attack() -> void:
	var w: float = float(_prof.get("windup", 0.08))
	var st: float = float(_prof.get("strike", 0.06))
	var r: float = float(_prof.get("recover", 0.14))
	var t := state_t
	if t < w:
		var k: float = _ease_out(t / maxf(w, 0.001))
		_rot("torso", -0.13 * k)
		_rot("arm_l", 0.30 * k)
		_rot("arm_r", -0.25 * k)
		_rot("head", 0.08 * k)
		_rot("skirt_l", -0.07 * k)
		_rot("skirt_r", -0.05 * k)
		_shift("torso", Vector2(-4.0 * k, -2.0 * k))
	elif t < w + st:
		var k2: float = (t - w) / maxf(st, 0.001)
		var e: float = _ease_out(k2)
		_rot("torso", lerpf(-0.13, 0.20, e))
		_rot("arm_l", lerpf(0.30, -0.75, e))
		_rot("arm_r", lerpf(-0.25, 0.55, e))
		_rot("head", lerpf(0.08, -0.06, e))
		_rot("skirt_l", lerpf(-0.07, -0.32, e))
		_rot("skirt_r", lerpf(-0.05, 0.28, e))
		_shift("torso", Vector2(lerpf(-4.0, 12.0, e), -3.0 * sin(k2 * PI)))
	else:
		var k3: float = clampf((t - w - st) / maxf(r, 0.001), 0.0, 1.0)
		var e3: float = _ease_out(k3)
		_rot("torso", lerpf(0.20, 0.0, e3))
		_rot("arm_l", lerpf(-0.75, 0.0, e3))
		_rot("arm_r", lerpf(0.55, 0.0, e3))
		_rot("head", lerpf(-0.06, 0.0, e3))
		_rot("skirt_l", lerpf(-0.32, 0.0, e3))
		_rot("skirt_r", lerpf(0.28, 0.0, e3))
		_shift("torso", Vector2(lerpf(12.0, 0.0, e3), 0.0))


# ---------------- 受击（两职业共用，作用在各自躯干上）
func _hurt_pose() -> void:
	var env: float = 0.0
	if state_t < 0.05:
		env = state_t / 0.05
	else:
		env = 1.0 - _ease_out(clampf((state_t - 0.05) / 0.15, 0.0, 1.0))
	var dx: float = _hurt_vec.x
	if absf(dx) < 0.2:
		dx = 1.0
	if style == "dancer":
		_rot("torso", dx * 0.14 * env)
		_rot("head", dx * 0.12 * env)
		_rot("arm_l", -dx * 0.20 * env)
		_rot("arm_r", -dx * 0.18 * env)
		_rot("skirt_l", dx * 0.10 * env)
		_rot("skirt_r", dx * 0.10 * env)
		_shift("torso", Vector2(dx * 8.0 * env, 0.0))
	else:
		_rot("body", dx * 0.13 * env)
		_rot("head", dx * 0.10 * env)
		_rot("arm_front", -dx * 0.18 * env)
		_rot("arm_back", -dx * 0.24 * env)
		_shift("body", Vector2(dx * 9.0 * env, 0.0))
