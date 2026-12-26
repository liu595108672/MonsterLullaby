class_name PoseSprite
extends Sprite2D

## 纸片人姿态动画器：序列帧负责「手脚怎么摆」，程序化负责「节奏和冲击」。
##
## 两层分工：
##   1. 序列帧层：anim/<key>_a.png / _b.png 交替 = 迈步；anim/<key>_atk.png = 挥击定格。
##      没有序列帧的角色自动退回原来那张单图，行为跟改造前一致。
##   2. 程序化层：上下起伏、前后倾、落地挤压拉伸、受击变形、死亡倒地。
##      只改 position / rotation / scale，不新增节点，260 只同屏也不掉帧。
##
## 用法：
##   var p := PoseSprite.new(); p.setup("knight", 92.0); add_child(p)
##   p.tick(delta, moving, speed_ratio, facing_x)   # 每帧
##   p.attack("melee_arc") / p.hurt(from_pos - position) / p.death()

const BASE_DIR := "res://assets/sprites/anim/"
const SINGLE_DIR := "res://assets/sprites/"

## 每类武器的出手节奏（秒 + 位移像素）。windup 蓄力、strike 出手、recover 收招。
const PROFILES := {
	"melee_arc":  {"windup": 0.09, "strike": 0.07, "recover": 0.16, "back": 7.0, "lunge": 9.0, "back_rot": 6.0, "hit_rot": 11.0},
	"boomerang":  {"windup": 0.07, "strike": 0.06, "recover": 0.14, "back": 4.0, "lunge": 6.0, "back_rot": 4.0, "hit_rot": 7.0},
	"projectile": {"windup": 0.06, "strike": 0.05, "recover": 0.12, "back": 5.0, "lunge": 2.0, "back_rot": 3.0, "hit_rot": -4.0},
	"chain":      {"windup": 0.07, "strike": 0.05, "recover": 0.13, "back": 5.0, "lunge": 2.0, "back_rot": 4.0, "hit_rot": -6.0},
	"nova":       {"windup": 0.11, "strike": 0.06, "recover": 0.15, "back": 3.0, "lunge": 4.0, "back_rot": 5.0, "hit_rot": 8.0},
	"zone":       {"windup": 0.08, "strike": 0.05, "recover": 0.12, "back": 3.0, "lunge": 3.0, "back_rot": 3.0, "hit_rot": 5.0},
	# v0.11 新武器：旋身 / 甩鞭 / 撒箭 / 环形弹幕 / 举手召雷 / 双臂前指 / 过顶投掷 / 张臂爆发
	"spin":       {"windup": 0.10, "strike": 0.34, "recover": 0.10, "back": 2.0, "lunge": 0.0, "back_rot": 4.0, "hit_rot": 0.0},
	"whip":       {"windup": 0.08, "strike": 0.06, "recover": 0.16, "back": 7.0, "lunge": 8.0, "back_rot": 6.0, "hit_rot": 9.0},
	"fan":        {"windup": 0.10, "strike": 0.05, "recover": 0.15, "back": 4.0, "lunge": 3.0, "back_rot": 3.0, "hit_rot": -3.0},
	"ring":       {"windup": 0.08, "strike": 0.06, "recover": 0.16, "back": 3.0, "lunge": 3.0, "back_rot": 4.0, "hit_rot": 7.0},
	"strike":     {"windup": 0.14, "strike": 0.08, "recover": 0.18, "back": 3.0, "lunge": 0.0, "back_rot": 5.0, "hit_rot": -4.0},
	"beam":       {"windup": 0.10, "strike": 0.07, "recover": 0.20, "back": 5.0, "lunge": 6.0, "back_rot": 4.0, "hit_rot": 8.0},
	"lob":        {"windup": 0.10, "strike": 0.06, "recover": 0.16, "back": 6.0, "lunge": 6.0, "back_rot": 5.0, "hit_rot": 8.0},
	"frost":      {"windup": 0.09, "strike": 0.06, "recover": 0.18, "back": 3.0, "lunge": 3.0, "back_rot": 4.0, "hit_rot": 8.0},
	# 环绕光盾命中时的小反应（短、轻），不是一次真正的出手
	"orbit":      {"windup": 0.04, "strike": 0.06, "recover": 0.16, "back": 1.0, "lunge": 1.0, "back_rot": 1.0, "hit_rot": 2.0},
}

var walk_frames: Array = []
var atk_frame: Texture2D = null
var idle_frame: Texture2D = null
var wind_frame: Texture2D = null   # 可选蓄力帧（key_wind.png，没有则退回走路帧）
var has_tex := false
var _key := ""

var base_scale := Vector2.ONE
var base_offset := Vector2.ZERO

var state := "idle"       # idle / walk / attack / hurt / dead
var state_t := 0.0
var clock := 0.0
var walk_t := 0.0
var frame_i := 0
var face_x := 1.0
var last_face := 1.0
var turn_squash := 0.0    # 转向压扁：翻面瞬间压横向再弹回

var _prof: Dictionary = {}
var _hurt_vec := Vector2.ZERO
var _frozen := false
var home := Vector2.ZERO   # 落位点：姿态偏移叠在它上面，不会把节点位置吃掉


func setup(key: String, body_h: float) -> void:
	_key = key
	# 相位随机：全员同帧呼吸的"军训感"是僵硬感的一大来源
	clock = randf_range(0.0, 8.0)
	var list: Array = []
	for i in 10:
		var p := BASE_DIR + key + "_%03d.png" % i
		if not ResourceLoader.exists(p):
			break
		var t: Texture2D = load(p)
		if t == null:
			break
		list.append(t)
	if list.size() >= 2:
		walk_frames = list
		var patk := BASE_DIR + key + "_atk.png"
		if ResourceLoader.exists(patk):
			atk_frame = load(patk)
		var pidle := BASE_DIR + key + "_idle.png"
		if ResourceLoader.exists(pidle):
			idle_frame = load(pidle)
		var pwind := BASE_DIR + key + "_wind.png"
		if ResourceLoader.exists(pwind):
			wind_frame = load(pwind)
		_set_tex(list[0], body_h)
		return
	# 退回单图
	var ps := SINGLE_DIR + key + ".png"
	if ResourceLoader.exists(ps):
		var t: Texture2D = load(ps)
		if t != null:
			walk_frames = [t]
			_set_tex(t, body_h)
			return
	has_tex = false


func _set_tex(t: Texture2D, body_h: float) -> void:
	texture = t
	has_tex = true
	var h := maxf(1.0, float(t.get_height()))
	# 打包时写下的基准身高（贴图像素），拿它换算世界尺寸，
	# 这样画布为了容纳举剑等高姿态而变高时，角色不会被缩水
	var ref_h := h
	var meta := BASE_DIR + _key + ".txt"
	if FileAccess.file_exists(meta):
		var f := FileAccess.open(meta, FileAccess.READ)
		if f != null:
			var v := int(f.get_line().strip_edges())
			if v > 8:
				ref_h = float(v)
	var s := body_h / ref_h
	base_scale = Vector2(s, s)
	scale = base_scale
	# 画布底部 = 脚底，所以整体上抬半个画布高，脚正好落在节点原点
	base_offset = Vector2(0, -h * 0.5)
	offset = base_offset


func current_frame_index() -> int:
	return frame_i % maxi(1, walk_frames.size())


# ------------------------------------------------------------------ 每帧驱动
func tick(delta: float, moving: bool, speed_ratio: float, facing_x: float) -> void:
	clock += delta
	if facing_x < -0.05:
		face_x = -1.0
	elif facing_x > 0.05:
		face_x = 1.0
	# 转向压扁：翻面不是瞬切，横向压一下再弹回
	if face_x != last_face:
		turn_squash = 1.0
		last_face = face_x
	turn_squash = maxf(0.0, turn_squash - 5.0 * delta)
	flip_h = face_x < 0.0
	if _frozen or not has_tex:
		return
	match state:
		"attack":
			_tick_attack(delta)
		"hurt":
			_tick_hurt(delta)
		"dead":
			return
		_:
			_tick_move(delta, moving, speed_ratio)


func _tick_move(delta: float, moving: bool, ratio: float) -> void:
	var bob := 0.0
	var rot := 0.0
	var sx := 1.0
	var sy := 1.0
	var xoff := 0.0
	var ratio_c := clampf(ratio, 0.0, 1.0)
	if moving:
		state = "walk"
		# 步频随速度缩放：跑得越快迈得越密
		walk_t += delta * (3.5 + 5.0 * ratio_c)
		frame_i = int(floor(walk_t))
		var ph := walk_t * PI
		bob = -absf(sin(ph)) * (2.6 + 1.6 * ratio_c)     # 两次落地，中间抬升
		xoff = sin(ph) * (1.6 + 1.2 * ratio_c)           # 每步左右晃肩
		rot = sin(ph * 2.0) * deg_to_rad(2.0)            # 左右轻微摆动
		rot += face_x * deg_to_rad(2.0 + 6.0 * ratio_c)  # 朝移动方向前倾，有"冲劲"
		xoff += face_x * ratio_c * 2.0
		sx = 1.0 + 0.028 * sin(ph * 2.0)
		sy = 1.0 - 0.028 * sin(ph * 2.0)
	else:
		state = "idle"
		frame_i = 0
		# 待机：呼吸 + 缓慢重心转移（相位随机，不再全员同步）
		bob = sin(clock * 2.2) * 1.8
		xoff = sin(clock * 0.7) * 2.0
		sy = 1.0 + 0.02 * sin(clock * 2.2)
		sx = 1.0 - 0.014 * sin(clock * 2.2)
		rot = sin(clock * 1.1) * deg_to_rad(1.1)
	# 转向压扁叠乘到走/待机姿态上
	sx *= 1.0 - 0.32 * turn_squash
	sy *= 1.0 + 0.10 * turn_squash
	_set_frame()
	_apply(Vector2(xoff, bob), rot, sx, sy)


func _tick_attack(delta: float) -> void:
	state_t += delta
	var w := float(_prof.get("windup", 0.08))
	var s := float(_prof.get("strike", 0.06))
	var r := float(_prof.get("recover", 0.14))
	var back := float(_prof.get("back", 5.0))
	var lunge := float(_prof.get("lunge", 6.0))
	var br := deg_to_rad(float(_prof.get("back_rot", 4.0)))
	var hr := deg_to_rad(float(_prof.get("hit_rot", 8.0)))
	if state_t < w:
		var k := state_t / maxf(w, 0.001)
		_set_frame(-2)
		# 蓄力：后坐 + 压扁（ anticipation 越足，出手越有分量）
		_apply(Vector2(-back * k * face_x, 0), -br * k * 1.2, 1.0 + 0.06 * k, 1.0 - 0.08 * k)
		return
	if state_t < w + s:
		var k := (state_t - w) / maxf(s, 0.001)
		var e := _out(k)
		_set_frame(-1)  # -1 = 攻击定格帧
		# 出手：过冲位移 + 小跳步 + 拉伸，打出去有"重量"
		_apply(
			Vector2((lerpf(-back, lunge, e) + 3.0 * sin(k * PI)) * face_x, -2.5 * e),
			lerpf(-br, hr, e), 1.0 - 0.03 * e, 1.0 + 0.09 * e)
		return
	var k2 := clampf((state_t - w - s) / maxf(r, 0.001), 0.0, 1.0)
	var e2 := _out(k2)
	_set_frame(0)
	_apply(Vector2(lerpf(lunge, 0.0, e2) * face_x, 0), lerpf(hr, 0.0, e2), 1.0, 1.0)
	if k2 >= 1.0:
		state = "idle"
		state_t = 0.0


func _tick_hurt(delta: float) -> void:
	state_t += delta
	var dur := 0.20
	var k := clampf(state_t / dur, 0.0, 1.0)
	# 前 0.05s 被压扁并后推，之后弹回并带一点过冲
	var squash: float
	var push: float
	if state_t < 0.05:
		squash = state_t / 0.05
		push = squash
	else:
		var kk := clampf((state_t - 0.05) / (dur - 0.05), 0.0, 1.0)
		squash = 1.0 - _out(kk)
		push = 1.0 - _out(kk)
	var sx := 1.0 - 0.16 * squash
	var sy := 1.0 + 0.10 * squash
	var ox := _hurt_vec.x * 6.0 * push
	var oy := _hurt_vec.y * 3.0 * push
	_set_frame(0)
	_apply(Vector2(ox, oy), -_hurt_vec.x * deg_to_rad(6.0) * squash, sx, sy)
	if k >= 1.0:
		state = "idle"
		state_t = 0.0


func _set_frame(idx: int = 0) -> void:
	if walk_frames.is_empty():
		return
	if idx == -1:
		texture = atk_frame if atk_frame != null else walk_frames[0]
		return
	if idx == -2:
		# 蓄力帧：没画 wind 帧的角色退回第一帧走路帧
		texture = wind_frame if wind_frame != null else walk_frames[0]
		return
	if idx == 0 and idle_frame != null and state == "idle":
		texture = idle_frame
		return
	texture = walk_frames[idx % walk_frames.size()]


func _apply(pos: Vector2, rot: float, sx: float, sy: float) -> void:
	position = home + pos
	rotation = rot
	scale = Vector2(base_scale.x * sx, base_scale.y * sy)
	offset = base_offset


# ------------------------------------------------------------------ 外部事件
func attack(kind: String) -> void:
	if not has_tex or state == "dead":
		return
	_prof = PROFILES.get(kind, PROFILES["melee_arc"])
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
	scale = base_scale
	offset = base_offset
	modulate.a = 1.0


func _out(t: float) -> float:
	# 缓出，带一点点回弹感
	var x := clampf(t, 0.0, 1.0)
	return 1.0 - pow(1.0 - x, 3.0)
