class_name SkeletonMotion
extends RefCounted

## 骨骼纸偶的程序化动作：每个职业一组 idle / walk / attack / hurt。
## 全是静态函数，只操作 SkeletonActor 的姿态原语（actor 每帧先复位到静止位，再往上加当帧姿态）。
## 约定：原画一律朝右；骨骼旋转正 = 画面上顺时针 ——
##       垂下的手脚往左（身后）摆、平举的手往下压、抬头 = 负。
## walk_t 的单位是"步"：左腿相位 sin(walk_t·π) 每 2 歒一个周期。

## 走路步频（步/秒）：[低速, 满速]。满速约 6–7 步/秒时脚的滑动量和腿摆幅度刚好对得上
const STEP_RATE := {
	"knight": [3.5, 5.0],
	"dancer": [3.5, 5.0],
	"mage": [3.0, 4.0],
	"ranger": [3.0, 4.2],
	"sister": [2.8, 3.9],
}


static func step_rate(style: String, ratio: float) -> float:
	var r: Array = STEP_RATE.get(style, STEP_RATE["knight"])
	return float(r[0]) + float(r[1]) * clampf(ratio, 0.0, 1.0)


## 每帧入口：按职业分派
static func pose(a: SkeletonActor) -> void:
	match a.style:
		"dancer":
			_dancer(a)
		"mage":
			_mage(a)
		"ranger":
			_ranger(a)
		"sister":
			_sister(a)
		_:
			_knight(a)


static func _knight(a: SkeletonActor) -> void:
	if a._moving:
		_knight_walk(a)
	else:
		_knight_idle(a)
	if a.state == "attack":
		_knight_attack(a)
	elif a.state == "hurt":
		_knight_hurt(a)


static func _dancer(a: SkeletonActor) -> void:
	if a._moving:
		_dancer_walk(a)
	else:
		_dancer_idle(a)
	if a.state == "attack":
		_dancer_attack(a)
	elif a.state == "hurt":
		_dancer_hurt(a)


static func _mage(a: SkeletonActor) -> void:
	if a._moving:
		_mage_walk(a)
	else:
		_mage_idle(a)
	if a.state == "attack":
		_mage_attack(a)
	elif a.state == "hurt":
		_hurt(a, "body", "head", [["arm_front", 0.16], ["arm_back", 0.22], ["drape", 0.12]], 0.12, 8.0)


static func _ranger(a: SkeletonActor) -> void:
	if a._moving:
		_ranger_walk(a)
	else:
		_ranger_idle(a)
	if a.state == "attack":
		_ranger_attack(a)
	elif a.state == "hurt":
		_hurt(a, "torso", "head", [["arm_front", 0.16], ["arm_back", 0.22], ["cape_l", 0.10]], 0.13, 8.0)


static func _sister(a: SkeletonActor) -> void:
	if a._moving:
		_sister_walk(a)
	else:
		_sister_idle(a)
	if a.state == "attack":
		_sister_attack(a)
	elif a.state == "hurt":
		_hurt(a, "torso", "head", [["arm_front", 0.14], ["arm_back", 0.20], ["lantern", 0.26]], 0.12, 8.0)


# ================================================================== 通用积木
## 双段腿走路：大腿前后交替摆；小腿只在自己那条腿的"摆动相"屈膝（脚跟抬起），支撑相基本伸直
static func _legs(a: SkeletonActor, thigh_l: String, shin_l: String, thigh_r: String, shin_r: String, amp: float, knee: float) -> void:
	var p := a.walk_t * PI
	var s := sin(p)
	var c := cos(p)
	a._rot(thigh_l, s * amp)
	a._rot(thigh_r, -s * amp)
	# 左腿大腿角从 -1 走到 +1（c>0）是支撑相、反过来（c<0）是摆动相；右腿相反
	a._rot(shin_l, maxf(0.0, -c) * knee + maxf(0.0, c) * knee * 0.12)
	a._rot(shin_r, maxf(0.0, c) * knee + maxf(0.0, -c) * knee * 0.12)


## 身体起伏：步频的两倍。单腿支撑的中点（两腿交叉、p=0/π）最高，双脚落地时最低
static func _bob(a: SkeletonActor, bone: String, height: float, lateral: float) -> void:
	var p := a.walk_t * PI
	a._shift(bone, Vector2(sin(p) * lateral, -height * (0.5 + 0.5 * cos(2.0 * p))))


## 布料（披风/裙摆/垂袖）的走路摆动：往后拖 + 随步频抖
static func _cloth(a: SkeletonActor, bone: String, drag: float, flutter: float, phase: float) -> void:
	var p := a.walk_t * PI
	a._rot(bone, drag + sin(2.0 * p + phase) * flutter)


## 攻击三段式关键帧播放：蓄力(0→wind) → 出手(wind→hit) → 收招(hit→0)，各段缓出。
## 关键帧 = {骨骼名: [旋转, dx, dy]}，没写的骨骼保持基础姿态；
## 键名 "scale:骨骼" = [sx, sy] 骨骼缩放，"tint:骨骼" = [r, g, b] 叠色。
static func _keyframes(a: SkeletonActor, kf: Dictionary) -> void:
	var w: float = float(a._prof.get("windup", 0.08))
	var st: float = float(a._prof.get("strike", 0.06))
	var r: float = float(a._prof.get("recover", 0.14))
	var t := a.state_t
	var wind: Dictionary = kf.get("wind", {})
	var hit: Dictionary = kf.get("hit", {})
	if t < w:
		_blend(a, {}, wind, a._ease_out(t / maxf(w, 0.001)))
	elif t < w + st:
		_blend(a, wind, hit, a._ease_out((t - w) / maxf(st, 0.001)))
	else:
		_blend(a, hit, {}, a._ease_out(clampf((t - w - st) / maxf(r, 0.001), 0.0, 1.0)))


## 收招进度（0 = 刚出手，1 = 收完），给需要在收招途中改层级的动作用
static func _recover_k(a: SkeletonActor) -> float:
	var w: float = float(a._prof.get("windup", 0.08))
	var st: float = float(a._prof.get("strike", 0.06))
	var r: float = float(a._prof.get("recover", 0.14))
	return clampf((a.state_t - w - st) / maxf(r, 0.001), 0.0, 1.0)


static func _blend(a: SkeletonActor, from: Dictionary, to: Dictionary, e: float) -> void:
	var keys: Array = from.keys()
	for k in to.keys():
		if not from.has(k):
			keys.append(k)
	for k in keys:
		var ks := String(k)
		var base: Array = [1.0, 1.0, 0.0] if (ks.begins_with("scale:") or ks.begins_with("tint:")) else [0.0, 0.0, 0.0]
		var av: Array = from.get(k, base)
		var bv: Array = to.get(k, base)
		if ks.begins_with("scale:"):
			a._scale(ks.trim_prefix("scale:"), Vector2(lerpf(float(av[0]), float(bv[0]), e), lerpf(float(av[1]), float(bv[1]), e)))
		elif ks.begins_with("tint:"):
			a._tint(ks.trim_prefix("tint:"), Color(lerpf(float(av[0]), float(bv[0]), e), lerpf(float(av[1]), float(bv[1]), e), lerpf(float(av[2]), float(bv[2]), e)))
		else:
			a._rot(ks, lerpf(float(av[0]), float(bv[0]), e))
			a._shift(ks, Vector2(lerpf(float(av[1]), float(bv[1]), e), lerpf(float(av[2]), float(bv[2]), e)))


## 受击包络：0.05 秒冲到最大、0.15 秒缓回
static func _hurt_env(a: SkeletonActor) -> float:
	if a.state_t < 0.05:
		return a.state_t / 0.05
	return 1.0 - a._ease_out(clampf((a.state_t - 0.05) / 0.15, 0.0, 1.0))


static func _hurt_dx(a: SkeletonActor) -> float:
	var dx: float = a._hurt_vec.x
	return dx if absf(dx) >= 0.2 else 1.0


## 受击：朝来击的反方向弹一下，limbs = [[骨骼名, 反向甩幅], ...] 滞后甩动
static func _hurt(a: SkeletonActor, torso: String, head: String, limbs: Array, amount: float, push: float) -> void:
	var env := _hurt_env(a)
	var dx := _hurt_dx(a)
	a._rot(torso, dx * amount * env)
	a._rot(head, dx * amount * 0.8 * env)
	for l in limbs:
		a._rot(String(l[0]), -dx * float(l[1]) * env)
	a._shift(torso, Vector2(dx * push * env, 0.0))


static func _knight_hurt(a: SkeletonActor) -> void:
	var env := _hurt_env(a)
	var dx := _hurt_dx(a)
	a._rot("body", dx * 0.13 * env)
	a._rot("head", dx * 0.10 * env)
	a._rot("arm_front", -dx * 0.18 * env)
	a._rot("arm_back", -dx * 0.24 * env)
	a._shift("body", Vector2(dx * 9.0 * env, 0.0))


# ================================================================== 铁皮骑士：重甲、沉重、大开大合
## 持剑备战姿：手臂前举、剑斜指前方（原画垂剑在腰侧，在游戏尺寸下像插在腰间）
const KNIGHT_ARM_READY := -0.40


static func _knight_idle(a: SkeletonActor) -> void:
	var t := a.clock
	a._shift("body", Vector2(0.0, sin(t * 2.2) * 5.0))
	a._rot("body", sin(t * 1.1) * 0.02)
	a._rot("head", sin(t * 1.3 + 0.6) * 0.03 - 0.02)
	a._rot("arm_front", KNIGHT_ARM_READY + sin(t * 2.2 + 0.8) * 0.035)
	a._rot("arm_back", sin(t * 2.2) * 0.04)
	a._rot("cape_l", sin(t * 1.4 + 0.3) * 0.06 + 0.02)
	a._rot("cape_r", sin(t * 1.4 + 1.2) * 0.06)


static func _knight_walk(a: SkeletonActor) -> void:
	var p := a.walk_t * PI
	var r := a._ratio
	var sw: float = 0.34 + 0.08 * r
	a._rot("leg_front", sin(p) * sw)
	a._rot("leg_back", -sin(p) * sw)
	a._rot("body", 0.05 + 0.03 * r + sin(p * 2.0) * 0.015)
	a._shift("body", Vector2(sin(p) * 5.0, -absf(sin(p)) * (9.0 + 5.0 * r)))
	a._rot("head", -0.04 - sin(p * 2.0) * 0.02)
	a._rot("arm_front", KNIGHT_ARM_READY - sin(p) * 0.08)
	a._rot("arm_back", sin(p) * 0.30)
	a._rot("cape_l", sin(p * 2.0 + 0.5) * 0.07 + 0.05)
	a._rot("cape_r", sin(p * 2.0 + 1.3) * 0.07 + 0.06)


static func _knight_attack(a: SkeletonActor) -> void:
	var w: float = float(a._prof.get("windup", 0.08))
	var st: float = float(a._prof.get("strike", 0.06))
	var r: float = float(a._prof.get("recover", 0.14))
	var t := a.state_t
	var arm_peak := 1.15      # 举剑后仰
	var arm_hit := -1.30      # 前斩
	var body_back := -0.075
	var body_hit := 0.16
	var lunge := 12.0
	# 基础层已经加了 KNIGHT_ARM_READY（持剑姿），这里都是相对它的增量
	if t < w:
		var k: float = a._ease_out(t / maxf(w, 0.001))
		a._rot("arm_front", lerpf(KNIGHT_ARM_READY, arm_peak, k) - KNIGHT_ARM_READY)
		a._rot("body", body_back * k)
		a._rot("head", -0.05 * k)
		a._shift("body", Vector2(-5.0 * k, -2.0 * k))
	elif t < w + st:
		var k2: float = (t - w) / maxf(st, 0.001)
		var e: float = a._ease_out(k2)
		a._rot("arm_front", lerpf(arm_peak, arm_hit, e) - KNIGHT_ARM_READY)
		a._rot("body", lerpf(body_back, body_hit, e))
		a._rot("head", lerpf(-0.05, 0.03, e))
		a._shift("body", Vector2(lerpf(-5.0, lunge, e), -3.0 * sin(k2 * PI)))
	else:
		var k3: float = clampf((t - w - st) / maxf(r, 0.001), 0.0, 1.0)
		var e3: float = a._ease_out(k3)
		a._rot("arm_front", lerpf(arm_hit, KNIGHT_ARM_READY, e3) - KNIGHT_ARM_READY)
		a._rot("body", lerpf(body_hit, 0.0, e3))
		a._rot("head", lerpf(0.03, 0.0, e3))
		a._shift("body", Vector2(lerpf(lunge, 0.0, e3), 0.0))


# ================================================================== 紫电妖姬：轻盈、飘、裙摆滞后
static func _dancer_idle(a: SkeletonActor) -> void:
	var t := a.clock
	var sway: float = sin(t * 1.5)
	a._shift("torso", Vector2(sway * 6.0, sin(t * 2.1) * 3.0))
	a._rot("torso", sway * 0.035)
	a._rot("head", sin(t * 1.3 + 0.9) * 0.05)
	a._rot("arm_l", sin(t * 1.5 + 1.0) * 0.07 - 0.02)
	a._rot("arm_r", sin(t * 1.5 + 2.2) * 0.06)
	a._rot("skirt_l", sin(t * 1.4 + 0.3) * 0.06)
	a._rot("skirt_r", sin(t * 1.4 + 1.5) * 0.06)
	a._rot("leg", sin(t * 1.8) * 0.015)


static func _dancer_walk(a: SkeletonActor) -> void:
	var p := a.walk_t * PI
	var sway: float = sin(p)
	a._shift("torso", Vector2(sway * 8.0, -absf(sin(p)) * (5.0 + 3.5 * a._ratio)))
	a._rot("torso", sway * 0.05 + 0.03)
	a._rot("head", -sway * 0.04)
	a._rot("leg", sin(p) * 0.30)
	a._rot("arm_l", sin(p + 0.8) * 0.14)
	a._rot("arm_r", -sin(p) * 0.16)
	a._rot("skirt_l", sin(p - 0.5) * 0.22 + 0.05)
	a._rot("skirt_r", sin(p - 1.1) * 0.22 + 0.05)


static func _dancer_attack(a: SkeletonActor) -> void:
	var w: float = float(a._prof.get("windup", 0.08))
	var st: float = float(a._prof.get("strike", 0.06))
	var r: float = float(a._prof.get("recover", 0.14))
	var t := a.state_t
	if t < w:
		var k: float = a._ease_out(t / maxf(w, 0.001))
		a._rot("torso", -0.13 * k)
		a._rot("arm_l", 0.30 * k)
		a._rot("arm_r", -0.25 * k)
		a._rot("head", 0.08 * k)
		a._rot("skirt_l", -0.07 * k)
		a._rot("skirt_r", -0.05 * k)
		a._shift("torso", Vector2(-4.0 * k, -2.0 * k))
	elif t < w + st:
		var k2: float = (t - w) / maxf(st, 0.001)
		var e: float = a._ease_out(k2)
		a._rot("torso", lerpf(-0.13, 0.20, e))
		a._rot("arm_l", lerpf(0.30, -0.75, e))
		a._rot("arm_r", lerpf(-0.25, 0.55, e))
		a._rot("head", lerpf(0.08, -0.06, e))
		a._rot("skirt_l", lerpf(-0.07, -0.32, e))
		a._rot("skirt_r", lerpf(-0.05, 0.28, e))
		a._shift("torso", Vector2(lerpf(-4.0, 12.0, e), -3.0 * sin(k2 * PI)))
	else:
		var k3: float = clampf((t - w - st) / maxf(r, 0.001), 0.0, 1.0)
		var e3: float = a._ease_out(k3)
		a._rot("torso", lerpf(0.20, 0.0, e3))
		a._rot("arm_l", lerpf(-0.75, 0.0, e3))
		a._rot("arm_r", lerpf(0.55, 0.0, e3))
		a._rot("head", lerpf(-0.06, 0.0, e3))
		a._rot("skirt_l", lerpf(-0.32, 0.0, e3))
		a._rot("skirt_r", lerpf(0.28, 0.0, e3))
		a._shift("torso", Vector2(lerpf(12.0, 0.0, e3), 0.0))


static func _dancer_hurt(a: SkeletonActor) -> void:
	var env := _hurt_env(a)
	var dx := _hurt_dx(a)
	a._rot("torso", dx * 0.14 * env)
	a._rot("head", dx * 0.12 * env)
	a._rot("arm_l", -dx * 0.20 * env)
	a._rot("arm_r", -dx * 0.18 * env)
	a._rot("skirt_l", dx * 0.10 * env)
	a._rot("skirt_r", dx * 0.10 * env)
	a._shift("torso", Vector2(dx * 8.0 * env, 0.0))


# ================================================================== 灰烬法师：长袍曳地、只露靴子，靠袍摆+垂袖+火焰说话
static func _mage_idle(a: SkeletonActor) -> void:
	var t := a.clock
	a._shift("body", Vector2(0.0, sin(t * 1.6) * 4.0))
	a._rot("body", sin(t * 0.9) * 0.018)
	a._rot("head", sin(t * 1.1 + 0.7) * 0.028 - 0.02)
	a._rot("arm_front", sin(t * 1.6 + 0.5) * 0.03)
	a._rot("arm_back", sin(t * 1.6 + 1.4) * 0.03)
	a._rot("drape", sin(t * 1.2 + 0.9) * 0.035)
	a._rot("skirt_l", sin(t * 0.8 + 0.2) * 0.012)
	a._rot("skirt_r", sin(t * 0.8 + 1.9) * 0.012)
	_flame(a, 1.0)


static func _mage_walk(a: SkeletonActor) -> void:
	var p := a.walk_t * PI
	var r := a._ratio
	var s := sin(p)
	# 袍摆两半交替摆动，行走时整体往后拖一点
	var sway: float = 0.05 + 0.03 * r
	a._rot("skirt_l", -s * sway + 0.02 * r)
	a._rot("skirt_r", s * sway + 0.02 * r)
	# 靴子从袍摆下交替探出：往前迈的那只略抬
	a._rot("boot_l", -s * 0.22)
	a._rot("boot_r", s * 0.22)
	a._shift("boot_l", Vector2(0.0, -maxf(0.0, -s) * 10.0))
	a._shift("boot_r", Vector2(0.0, -maxf(0.0, s) * 10.0))
	_bob(a, "body", 3.5 + 3.0 * r, 4.0)
	a._rot("body", 0.035 + 0.03 * r)
	a._rot("head", -0.03 - sin(p * 2.0) * 0.015)
	# 后手随步频摆，托焰手只轻轻起伏；垂袖滞后
	a._rot("arm_back", -s * 0.10)
	a._rot("arm_front", sin(p * 2.0 + 0.5) * 0.03)
	_cloth(a, "drape", 0.04 + 0.03 * r, 0.05, 0.7)
	_flame(a, 1.0 + 0.12 * r)


## 火焰明灭：以手心为枢轴缩放（底部不动，火苗往上窜）
static func _flame(a: SkeletonActor, k: float) -> void:
	var t := a.clock
	var sx := k * (1.0 + sin(t * 9.3) * 0.05 + sin(t * 17.7) * 0.03)
	var sy := k * (1.0 + sin(t * 11.1 + 1.3) * 0.08 + sin(t * 23.0) * 0.04)
	a._scale_mul("flame", Vector2(sx, sy))
	a._rot("flame", sin(t * 7.7) * 0.04)


## 施法：先把火收回胸前、身子后坐，再整条手臂向前推出、火焰炸大
const MAGE_CAST := {
	"wind": {
		"body": [-0.07, -4.0, 2.0], "head": [-0.04, 0.0, 0.0],
		"arm_front": [0.16, -14.0, 6.0], "drape": [0.12, 0.0, 0.0], "arm_back": [-0.08, 0.0, 0.0],
		"skirt_l": [-0.02, 0.0, 0.0], "scale:flame": [0.65, 0.55],
	},
	"hit": {
		"body": [0.12, 10.0, -2.0], "head": [0.03, 0.0, 0.0],
		"arm_front": [-0.10, 22.0, -6.0], "drape": [-0.16, 0.0, 0.0], "arm_back": [0.12, 0.0, 0.0],
		"skirt_r": [-0.03, 0.0, 0.0], "scale:flame": [1.45, 1.5],
	},
}
## 新星：双臂张开，火焰高举过肩
const MAGE_NOVA := {
	"wind": {
		"body": [-0.10, -3.0, 4.0], "head": [-0.06, 0.0, 0.0],
		"arm_front": [0.22, -8.0, 10.0], "drape": [0.14, 0.0, 0.0], "arm_back": [0.08, 0.0, 0.0],
		"skirt_l": [-0.02, 0.0, 0.0], "skirt_r": [0.02, 0.0, 0.0], "scale:flame": [0.6, 0.5],
	},
	"hit": {
		"body": [0.04, 0.0, -7.0], "head": [-0.05, 0.0, 0.0],
		"arm_front": [-0.42, 4.0, -12.0], "drape": [0.22, 0.0, 0.0], "arm_back": [0.55, 0.0, 0.0],
		"skirt_l": [0.05, 0.0, 0.0], "skirt_r": [-0.05, 0.0, 0.0], "scale:flame": [1.7, 1.8],
	},
}
## 连锁闪电 / 领域：举手向天 or 向下泼洒
const MAGE_CHAIN := {
	"wind": {"body": [-0.05, -2.0, 2.0], "arm_front": [0.18, -6.0, 8.0], "drape": [0.1, 0.0, 0.0], "scale:flame": [0.8, 0.7]},
	"hit": {"body": [-0.06, 0.0, -6.0], "head": [-0.08, 0.0, 0.0], "arm_front": [-0.5, 2.0, -16.0], "drape": [0.3, 0.0, 0.0], "scale:flame": [1.5, 1.9]},
}
const MAGE_ZONE := {
	"wind": {"body": [-0.08, -3.0, 0.0], "arm_front": [0.25, -10.0, 6.0], "drape": [0.12, 0.0, 0.0], "scale:flame": [0.7, 0.6]},
	"hit": {"body": [0.18, 8.0, 6.0], "head": [0.06, 0.0, 0.0], "arm_front": [0.38, 16.0, 12.0], "drape": [-0.25, 0.0, 0.0], "scale:flame": [1.4, 1.2]},
}


static func _mage_attack(a: SkeletonActor) -> void:
	match a._atk_kind:
		"nova":
			_keyframes(a, MAGE_NOVA)
		"chain":
			_keyframes(a, MAGE_CHAIN)
		"zone":
			_keyframes(a, MAGE_ZONE)
		_:
			_keyframes(a, MAGE_CAST)
	_flame(a, 1.0)


# ================================================================== 游荡游侠：轻快、屈膝、披风拖尾；空着的那只手掷匕
static func _ranger_idle(a: SkeletonActor) -> void:
	var t := a.clock
	a._shift("torso", Vector2(0.0, sin(t * 2.0) * 3.5))
	a._rot("torso", sin(t * 1.0) * 0.02)
	a._rot("head", sin(t * 1.2 + 0.5) * 0.035 - 0.02)
	a._rot("arm_back", sin(t * 2.0 + 0.6) * 0.035)
	a._rot("arm_front", sin(t * 2.0) * 0.02)
	a._rot("bow", sin(t * 1.5 + 1.0) * 0.02)
	a._rot("cape_l", sin(t * 1.3 + 0.3) * 0.03 + 0.02)
	a._rot("cape_r", sin(t * 1.3 + 1.5) * 0.025)
	# 呼吸时膝盖跟着微微一屈一伸
	a._rot("thigh_l", sin(t * 2.0) * 0.012)
	a._rot("shin_l", -sin(t * 2.0) * 0.025)
	a._rot("thigh_r", sin(t * 2.0 + 0.4) * 0.012)
	a._rot("shin_r", -sin(t * 2.0 + 0.4) * 0.025)


static func _ranger_walk(a: SkeletonActor) -> void:
	var p := a.walk_t * PI
	var r := a._ratio
	var s := sin(p)
	_legs(a, "thigh_l", "shin_l", "thigh_r", "shin_r", 0.30 + 0.07 * r, 0.70 + 0.25 * r)
	_bob(a, "torso", 3.0 + 3.0 * r, 3.0)
	a._rot("torso", 0.05 + 0.05 * r)
	a._rot("head", -0.035 + sin(p * 2.0) * 0.012)
	# 空手随步频大幅反摆；持弓手只小幅跟着，弓再滞后一点
	a._rot("arm_back", -s * 0.22)
	a._rot("arm_front", s * 0.07)
	a._rot("bow", sin(p - 0.6) * 0.05 + 0.05 * r)
	_cloth(a, "cape_l", 0.10 + 0.10 * r, 0.045, 0.4)
	_cloth(a, "cape_r", 0.04 + 0.05 * r, 0.03, 1.2)


## 掷匕：空手先收到身后下方（身体后坐），再侧着甩到身前 —— 手臂要临时画到躯干前面
const RANGER_THROW := {
	"wind": {
		"torso": [-0.14, -8.0, 0.0], "head": [-0.06, 0.0, 0.0],
		"arm_back": [1.35, 0.0, 0.0], "arm_front": [0.08, 0.0, 0.0], "bow": [0.05, 0.0, 0.0],
		"cape_l": [-0.05, 0.0, 0.0], "thigh_l": [0.06, 0.0, 0.0], "thigh_r": [-0.05, 0.0, 0.0],
	},
	"hit": {
		"torso": [0.20, 14.0, 0.0], "head": [0.05, 0.0, 0.0],
		"arm_back": [-1.35, 4.0, 0.0], "arm_front": [-0.10, 0.0, 0.0], "bow": [-0.12, 0.0, 0.0],
		"cape_l": [0.12, 0.0, 0.0], "thigh_l": [-0.10, 0.0, 0.0], "thigh_r": [0.08, 0.0, 0.0],
	},
}
## 近战（捡到剑之类）：弓横着一推
const RANGER_BASH := {
	"wind": {"torso": [-0.10, -5.0, 0.0], "arm_front": [0.45, -4.0, 0.0], "bow": [0.2, 0.0, 0.0], "cape_l": [-0.04, 0.0, 0.0]},
	"hit": {"torso": [0.16, 10.0, 0.0], "head": [0.04, 0.0, 0.0], "arm_front": [-0.75, 6.0, -6.0], "bow": [-0.5, 0.0, 0.0], "cape_l": [0.1, 0.0, 0.0]},
}
const RANGER_ARM_FRONT_Z := 6   # 挥到身前时的绘制层（躯干 3 之上、头 7 之下）


static func _ranger_attack(a: SkeletonActor) -> void:
	if a._atk_kind == "melee_arc":
		_keyframes(a, RANGER_BASH)
		return
	_keyframes(a, RANGER_THROW)
	# 出手后手臂越过躯干：抬到前面；收招快回到垂手时再放回身后
	var w: float = float(a._prof.get("windup", 0.08))
	var front := false
	if a.state_t >= w:
		var ang := float(RANGER_THROW["hit"]["arm_back"][0])
		var k3 := _recover_k(a)
		if k3 > 0.0:
			ang = lerpf(ang, 0.0, a._ease_out(k3))
		front = ang < -0.55
	if front:
		a._set_z("arm_back", RANGER_ARM_FRONT_Z)
	else:
		a._reset_z("arm_back")


# ================================================================== 提灯修女：端庄小碎步，裙摆/斗篷/灯笼各摆各的
static func _sister_idle(a: SkeletonActor) -> void:
	var t := a.clock
	a._shift("torso", Vector2(0.0, sin(t * 1.8) * 3.0))
	a._rot("torso", sin(t * 0.9) * 0.016)
	a._rot("head", sin(t * 1.1 + 0.4) * 0.03 + 0.03)
	a._rot("arm_back", sin(t * 1.8 + 0.9) * 0.03)
	a._rot("arm_front", sin(t * 1.8) * 0.025)
	a._rot("lantern", sin(t * 1.4 + 0.6) * 0.05)
	a._rot("cape_l", sin(t * 1.1 + 0.3) * 0.02)
	a._rot("cape_r", sin(t * 1.1 + 1.4) * 0.02)
	a._rot("skirt_l", sin(t * 0.7 + 0.2) * 0.01)
	a._rot("skirt_r", sin(t * 0.7 + 1.8) * 0.01)


static func _sister_walk(a: SkeletonActor) -> void:
	var p := a.walk_t * PI
	var r := a._ratio
	var s := sin(p)
	_legs(a, "thigh_l", "shin_l", "thigh_r", "shin_r", 0.24 + 0.05 * r, 0.45 + 0.15 * r)
	_bob(a, "torso", 2.5 + 3.0 * r, 3.0)
	a._rot("torso", 0.03 + 0.03 * r)
	a._rot("head", -0.02 + sin(p * 2.0) * 0.012)
	a._rot("skirt_l", -s * 0.06 + 0.015)
	a._rot("skirt_r", s * 0.06 + 0.015)
	_cloth(a, "cape_l", 0.06 + 0.07 * r, 0.04, 0.5)
	_cloth(a, "cape_r", 0.03 + 0.04 * r, 0.03, 1.3)
	a._rot("arm_back", -s * 0.14)
	a._rot("arm_front", s * 0.05)
	# 灯笼像钟摆：滞后于身体，步频两倍
	a._rot("lantern", -s * 0.10 + sin(p * 2.0 - 0.9) * 0.05)


## 举灯：灯往身前一提、亮一下（"orbit" = 光盾命中时的小反应，幅度更小）
const SISTER_RAISE := {
	"wind": {"torso": [-0.05, -2.0, 1.0], "head": [0.02, 0.0, 0.0], "arm_front": [0.14, 0.0, 0.0], "lantern": [-0.18, 0.0, 0.0],
		"arm_back": [-0.06, 0.0, 0.0], "cape_l": [-0.02, 0.0, 0.0]},
	"hit": {"torso": [0.08, 4.0, -3.0], "head": [-0.04, 0.0, 0.0], "arm_front": [-0.85, 6.0, -4.0], "lantern": [0.30, 0.0, 0.0],
		"arm_back": [0.10, 0.0, 0.0], "cape_l": [0.05, 0.0, 0.0], "tint:lantern": [1.45, 1.35, 1.05]},
}
const SISTER_FLICK := {
	"wind": {"arm_front": [0.06, 0.0, 0.0], "lantern": [-0.08, 0.0, 0.0]},
	"hit": {"arm_front": [-0.16, 1.0, -2.0], "lantern": [0.10, 0.0, 0.0], "tint:lantern": [1.3, 1.22, 1.0]},
}


static func _sister_attack(a: SkeletonActor) -> void:
	if a._atk_kind == "orbit":
		_keyframes(a, SISTER_FLICK)
	else:
		_keyframes(a, SISTER_RAISE)
