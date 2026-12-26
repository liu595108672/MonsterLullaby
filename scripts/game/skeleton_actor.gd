class_name SkeletonActor
extends Node2D

## 骨骼纸偶（Skeleton2D + Polygon2D）。
## 把一张待机原画按部件切成多边形，每块 100% 绑定一根 Bone2D，由程序化骨架动画驱动：
## 待机呼吸、走路摆腿、蓄力/出手/收招、受击、倒地。
## 本类只负责搭骨架、提供姿态原语（_rot / _shift / _scale / _set_z / _tint）与对外接口；
## 各职业怎么摆姿势全在 skeleton_motion.gd。
## 对外接口与 PoseSprite 严格对齐（setup / tick / attack / hurt / death / reset_pose /
## current_frame_index / has_tex / state / home / modulate），Player 按 sprite key 自动选用。

var rig: Dictionary = {}
var style := ""
var skel: Skeleton2D = null
var bones: Dictionary = {}        # 骨骼名 -> Bone2D
var bone_paths: Dictionary = {}   # 骨骼名 -> 从 Skeleton2D 根算起的节点路径
var rest_pos: Dictionary = {}     # 骨骼名 -> 静止位（父骨骼局部坐标）
var bone_polys: Dictionary = {}   # 骨骼名 -> [Polygon2D]（换层 / 调色用）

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
var spin_face := 1.0     # 旋身动作里快速左右翻面用的额外朝向（每帧复位为 1）


static func has_rig(key: String) -> bool:
	return SkeletonRigs.RIGS.has(key)


## 去掉相距不到 1.5px 的重复点与共线点（三角化器对它们很敏感）
static func clean_polygon(pg: PackedVector2Array) -> PackedVector2Array:
	var pts: Array = []
	for p in pg:
		if pts.is_empty() or (pts[pts.size() - 1] as Vector2).distance_to(p) >= 1.5:
			pts.append(p)
	while pts.size() > 2 and (pts[0] as Vector2).distance_to(pts[pts.size() - 1]) < 1.5:
		pts.pop_back()
	var out := PackedVector2Array()
	var n := pts.size()
	for i in n:
		var a: Vector2 = pts[(i - 1 + n) % n]
		var b: Vector2 = pts[i]
		var c: Vector2 = pts[(i + 1) % n]
		if absf((b - a).cross(c - b)) >= 0.5:
			out.append(b)
	return out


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
		if Geometry2D.triangulate_polygon(pts).is_empty():
			# 三角化失败时 Polygon2D 会静默不画：去掉贴在一起的重复点/共线点再试一次
			pts = clean_polygon(pts)
			if Geometry2D.triangulate_polygon(pts).is_empty():
				push_warning("SkeletonActor %s: part(%s) 无法三角化，将不显示" % [key, String(pd.get("bone", ""))])
		poly.polygon = pts
		if pd.has("color"):
			poly.color = pd["color"]
		else:
			poly.texture = tex
			if pd.has("uv"):
				# 显式 UV 顶点（凭空补出来的部件，映射到原图一块干净纹理上）
				poly.uv = PackedVector2Array(pd["uv"])
			elif pd.has("uv_off"):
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
		poly.set_meta("base_z", poly.z_index)
		poly.set_meta("base_color", poly.color)
		var bn := String(pd.get("bone", ""))
		if not bone_polys.has(bn):
			bone_polys[bn] = []
		bone_polys[bn].append(poly)
	has_tex = true
	_reset_pose()


# ------------------------------------------------------------------ 每帧驱动
func tick(delta: float, moving: bool, speed_ratio: float, facing_x: float) -> void:
	clock += delta
	if facing_x < -0.05:
		face_x = -1.0
	elif facing_x > 0.05:
		face_x = 1.0
	scale.x = face_x * spin_face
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
		walk_t += delta * SkeletonMotion.step_rate(style, _ratio)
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


# ------------------------------------------------------------------ 姿态原语
## 每帧先回到静止位（旋转/位移/缩放/层级/颜色全部复位），再由 SkeletonMotion 叠加当帧姿态
func _reset_pose() -> void:
	spin_face = 1.0
	for n in bones.keys():
		var b: Bone2D = bones[n]
		b.rotation = 0.0
		b.position = rest_pos[n]
		b.scale = Vector2.ONE
	for n in bone_polys.keys():
		for p in bone_polys[n]:
			var poly := p as Polygon2D
			poly.z_index = int(poly.get_meta("base_z"))
			poly.color = poly.get_meta("base_color")


func _rot(bname: String, ang: float) -> void:
	var b: Bone2D = bones.get(bname, null)
	if b != null:
		b.rotation += ang


func _shift(bname: String, off: Vector2) -> void:
	var b: Bone2D = bones.get(bname, null)
	if b != null:
		b.position += off


## 骨骼缩放（以骨骼枢轴为中心）：火焰明灭、灯笼涨缩这类"呼吸"用它，别去动 Polygon2D
func _scale(bname: String, s: Vector2) -> void:
	var b: Bone2D = bones.get(bname, null)
	if b != null:
		b.scale = s


## 在当前缩放上再乘（先摆大姿势，再叠明灭）
func _scale_mul(bname: String, s: Vector2) -> void:
	var b: Bone2D = bones.get(bname, null)
	if b != null:
		b.scale *= s


## 整根骨骼上的部件换绘制层（掷匕时手臂要挥到躯干前面，就得临时抬到躯干之上）
func _set_z(bname: String, z: int) -> void:
	if not bone_polys.has(bname):
		return
	for p in bone_polys[bname]:
		(p as Polygon2D).z_index = z


func _reset_z(bname: String) -> void:
	if not bone_polys.has(bname):
		return
	for p in bone_polys[bname]:
		var poly := p as Polygon2D
		poly.z_index = int(poly.get_meta("base_z"))


## 整根骨骼上的部件叠色（乘法）：灯笼一亮、火焰一炸
func _tint(bname: String, c: Color) -> void:
	if not bone_polys.has(bname):
		return
	for p in bone_polys[bname]:
		var poly := p as Polygon2D
		poly.color = (poly.get_meta("base_color") as Color) * c


func _apply_pose() -> void:
	if not has_tex:
		return
	_reset_pose()
	SkeletonMotion.pose(self)
	# 旋身动作会在姿态里改 spin_face，这里立刻生效而不是等到下一帧
	scale.x = face_x * spin_face


func _attack_total() -> float:
	return float(_prof.get("windup", 0.08)) + float(_prof.get("strike", 0.06)) + float(_prof.get("recover", 0.14))


func _ease_out(t: float) -> float:
	var x := clampf(t, 0.0, 1.0)
	return 1.0 - pow(1.0 - x, 3.0)
