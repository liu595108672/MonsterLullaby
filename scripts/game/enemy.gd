class_name Enemy
extends Node2D

## 敌人：由 World 统一 tick，支持普通 / 精英 / Boss 三种形态。

var world: Node = null
var key: String = ""
var data: Dictionary = {}

var hp := 10.0
var max_hp := 10.0
var speed := 80.0
var move_mult := 1.0
var damage := 8.0
var radius := 15.0
var xp := 1.0
var gold_chance := 0.05
var is_elite := false
var is_boss := false
var dead := false

var pose: PoseSprite
var flash := 0.0
var knock := Vector2.ZERO
var attack_cd := 0.0
var t := 0.0
var wobble := 0.0
var _placeholder := false
var _tint := Color.WHITE
var _body_h := 36.0
# ---- setup 时缓存的行为/外观参数（每帧 200 只怪 ×60Hz 查 Dictionary 太贵）
var _erratic := 0.0
var _ghost := false
var _pose_phase := 0   # 动作 LOD 分帧计数（T2 档隔帧更新 pose）

const TINT_FLASH := Color(1.85, 1.72, 1.58)
const TINT_WINDUP := Color(1.32, 0.92, 0.84)
const TINT_P2 := Color(1.22, 0.84, 0.80)
const TINT_ELITE := Color(1.16, 0.94, 0.92)
const TINT_BURN := Color(1.30, 0.86, 0.62)
const TINT_CHILL := Color(0.76, 0.92, 1.26)

# ---- 状态（由 world.damage_enemy 的被动触发写入；持续伤害不暴击、不击退、不再触发被动）
var burn_t := 0.0
var burn_dps := 0.0
var burn_acc := 0.0
var burn_tick := 0.0
var chill_t := 0.0
var chill_mult := 1.0
var _status_fx: FXStatus = null

var boss_state := "chase"
var boss_timer := 3.2
var dash_dir := Vector2.RIGHT
var summon_cd := 7.0
var phase2 := false


func setup(p_world: Node, p_key: String, pos: Vector2, elite: bool, hp_mult: float, speed_mult: float, tint: Color) -> void:
	world = p_world
	key = p_key
	if GameContent.BOSSES.has(key):
		data = GameContent.BOSSES[key]
	else:
		data = GameContent.ENEMIES[key]
	position = pos
	is_boss = bool(data.get("boss", false))
	is_elite = elite and not is_boss
	_tint = tint
	_erratic = float(data.get("erratic", 0.0))
	_ghost = bool(data.get("ghost", false))

	hp = float(data["hp"]) * hp_mult
	damage = float(data["damage"]) * (1.0 + (hp_mult - 1.0) * 0.35)
	speed = float(data["speed"]) * speed_mult
	radius = float(data["radius"])
	xp = float(data["xp"])
	gold_chance = float(data["gold"])
	if is_elite:
		hp *= 7.0
		damage *= 1.6
		radius *= 1.3
		xp *= 8.0
		gold_chance = 1.0
		speed *= 0.92
	max_hp = hp
	wobble = randf() * TAU

	var h := float(data["height"])
	if is_elite:
		h *= 1.42
	if is_boss:
		h *= 1.05
	_body_h = h
	set_meta("body_h", h)
	_build_sprite(h)
	z_index = 10 if not is_boss else 12


func _build_sprite(h: float) -> void:
	pose = PoseSprite.new()
	add_child(pose)
	pose.setup(String(data["sprite"]), h)
	_placeholder = not pose.has_tex
	pose.modulate = _tint
	# 状态覆盖层懒创建：绝大多数怪从头到尾不吃状态，白挂一层就是白多一个画布节点


# ------------------------------------------------------------------ 每帧逻辑
func tick(delta: float) -> void:
	if dead or world == null:
		return
	t += delta
	flash = maxf(0.0, flash - delta)
	attack_cd = maxf(0.0, attack_cd - delta)

	var player: Player = world.player
	if player == null or not player.alive:
		return
	var to_player: Vector2 = player.position - position
	var dist := to_player.length()
	var dir := to_player / maxf(dist, 0.001)

	move_mult = move_toward(move_mult, 1.0, 3.0 * delta)
	var move_speed := speed * move_mult
	if is_boss:
		var r := _boss_ai(delta, dir, dist)
		move_speed = r

	if _erratic > 0.0:
		dir = dir.rotated(sin(t * 3.1 + wobble) * 0.5 * _erratic)

	knock = knock.lerp(Vector2.ZERO, minf(1.0, 7.0 * delta))
	position += (dir * move_speed + knock) * delta

	# 接触伤害
	if dist < radius + Player.RADIUS + 4.0 and attack_cd <= 0.0:
		attack_cd = 0.7
		player.take_damage(damage, position)
		if pose != null:
			pose.attack("melee_arc")   # 扑咬/挥爪，不是白贴上去
		knock += -dir * 90.0
		if is_boss:
			knock += -dir * 160.0

	_animate(delta, dir)


func _boss_ai(delta: float, dir: Vector2, dist: float) -> float:
	boss_timer -= delta
	summon_cd -= delta
	var mult := 1.0
	match boss_state:
		"chase":
			if boss_timer <= 0.0 and dist < 620.0:
				boss_state = "windup"
				boss_timer = 0.5 if phase2 else 0.8
				Sfx.play("boss_roar", -10.0, 1.3, 0.05)
				if pose != null:
					pose.attack("nova")   # 蓄力→前冲，别无声无息贴脸
		"windup":
			mult = 0.0
			if boss_timer <= 0.0:
				boss_state = "dash"
				boss_timer = 0.7 if phase2 else 0.55
				dash_dir = dir
		"dash":
			mult = 0.0
			position += dash_dir * speed * (9.5 if phase2 else 7.0) * delta
			if boss_timer <= 0.0:
				boss_state = "chase"
				boss_timer = randf_range(1.4, 2.0) if phase2 else randf_range(2.4, 3.4)
	if summon_cd <= 0.0:
		summon_cd = 5.0 if phase2 else 9.0
		world.boss_summon(self)
	return speed * mult


func _animate(delta: float, dir: Vector2) -> void:
	if pose == null:
		return
	# 动作 LOD：屏外怪直接不更新纸偶——渲染端本来就把它剔了，动画冻在原地玩家看不见；
	# 走回屏内的第一帧恢复动画（姿态差一帧无人能察觉）。T2 档再全场隔帧 30Hz。
	if not world._vis_rect.has_point(position):
		return
	var step: int = world._pose_step
	if step > 1:
		_pose_phase += 1
		if _pose_phase < step:
			return
		_pose_phase = 0
		delta *= float(step)   # 跳过的时长补进动画钟，步频/相位不丢
	var ratio := clampf(speed * move_mult / 170.0, 0.0, 1.0)
	var moving := move_mult > 0.15
	pose.tick(delta, moving, ratio, dir.x)
	var tint := _tint
	if flash > 0.0:
		tint = TINT_FLASH
	elif is_boss and boss_state == "windup":
		tint = TINT_WINDUP
	elif is_boss and phase2:
		tint = TINT_P2   # 二阶段常驻怒色
	elif is_elite:
		tint = tint * TINT_ELITE
	# 状态染色：点燃偏暖、冰缓偏冷
	if burn_t > 0.0:
		tint = tint * TINT_BURN
	if chill_t > 0.0:
		tint = tint * TINT_CHILL
	pose.modulate = tint
	if _ghost:
		pose.modulate.a = 0.62 + 0.18 * sin(t * 4.0)
	if _placeholder:
		queue_redraw()


# ------------------------------------------------------------------ 状态
## 点燃：dur 秒内每秒掉 dps 血。已在燃烧时取更强的那份、时间取更长的
func burn(dps: float, dur: float) -> void:
	if dead:
		return
	burn_dps = maxf(burn_dps, dps) if burn_t > 0.0 else dps
	burn_t = maxf(burn_t, dur)


## 冰缓：dur 秒内移速压到 mult 倍（BOSS 减速效果减半）
func chill(mult: float, dur: float) -> void:
	if dead:
		return
	if is_boss:
		mult = lerpf(1.0, mult, 0.5)
	chill_mult = minf(chill_mult, mult) if chill_t > 0.0 else mult
	chill_t = maxf(chill_t, dur)


## 每帧由 world 调用：结算持续伤害、压住移速、有状态时重画身上的火苗 / 冰棱
func tick_status(delta: float) -> void:
	if dead:
		return
	if burn_t > 0.0:
		burn_t -= delta
		burn_acc += burn_dps * delta
		# 不时往上飘一粒余烬（走碎屑预算，一堆怪同时烧也不会刷爆）
		if randf() < delta * 5.0 and world.shard_budget > 8:
			world.shard_budget -= 1
			world.spawn_spark(position + Vector2(randf_range(-8.0, 8.0), -radius * 1.4), Color("ff9a4a"), 0.4)
		burn_tick -= delta
		if burn_tick <= 0.0:
			burn_tick = 0.5
			var amt := burn_acc
			burn_acc = 0.0
			take_dot(amt)
	if dead:
		return
	if chill_t > 0.0:
		chill_t -= delta
		move_mult = minf(move_mult, chill_mult)
	if burn_t > 0.0 or chill_t > 0.0:
		# 第一吃到状态才补建覆盖层（画在纸偶之上，见 FXStatus）
		if _status_fx == null:
			_status_fx = FXStatus.new()
			_status_fx.z_index = 1
			_status_fx.radius = radius
			_status_fx.height = _body_h
			add_child(_status_fx)
		_status_fx.burn = maxf(0.0, burn_t)
		_status_fx.chill = maxf(0.0, chill_t)


## 持续伤害：不暴击、不击退、不触发被动；飘字小一号、橙色
func take_dot(amount: float) -> void:
	if dead or amount <= 0.0:
		return
	hp -= amount
	flash = 0.05
	if world != null and world.has_method("spawn_dot_text"):
		world.spawn_dot_text(position + Vector2(randf_range(-6.0, 6.0), -float(data.get("height", 40.0)) * 0.7), amount)
	if hp <= 0.0:
		_die()


# ------------------------------------------------------------------ 受伤
func take_damage(amount: float, from_pos: Vector2, knock_force: float, crit: bool) -> void:
	if dead:
		return
	hp -= amount
	flash = 0.11
	# BOSS 半血转阶段：攻势全面提速，转场只发生一次
	if is_boss and not phase2 and hp > 0.0 and hp <= max_hp * 0.5:
		_enter_phase2()
	if pose != null:
		pose.hurt(position - from_pos)
	if knock_force > 0.0:
		var kd := (position - from_pos)
		if kd.length_squared() < 0.01:
			kd = Vector2.RIGHT
		knock += kd.normalized() * knock_force * (0.35 if is_boss else 1.0)
	world.spawn_damage_text(position + Vector2(0, -float(data.get("height", 40.0)) * (0.75 if not is_boss else 0.6)), amount, crit)
	if crit:
		Sfx.play("hit_crit", -7.0, 1.0, 0.12)
	if hp <= 0.0:
		_die()


func _enter_phase2() -> void:
	phase2 = true
	speed *= 1.25
	flash = 0.4
	world.on_boss_phase2(self)


func _die() -> void:
	if dead:
		return
	dead = true
	queue_redraw()   # 影子层不再画我了（已出列），倒地演出期由自己补上影子
	world.on_enemy_died(self)
	if pose != null:
		pose.death()
	# 等倒地动画演完再销毁，尸体不会凭空消失
	var tw := create_tween()
	tw.tween_interval(0.48)
	tw.tween_callback(queue_free)


func _draw() -> void:
	# 存活怪的影子/精英环统一画在 world 根节点的影子层（所有怪合成一个画布项省批次）；
	# 这里只补两处：倒地演出期（影子不能凭空消失）和没贴图的占位怪。
	if dead:
		draw_set_transform(Vector2(0, 2), 0.0, Vector2(1.0, 0.42))
		draw_circle(Vector2.ZERO, radius * 1.05, Color(0.0, 0.0, 0.0, 0.28))
		if is_elite:
			draw_set_transform(Vector2(0, 2), 0.0, Vector2(1.0, 0.46))
			draw_circle(Vector2.ZERO, radius * 1.85, Color(0.55, 0.12, 0.10, 0.18))
			draw_arc(Vector2.ZERO, radius * 1.85, 0.0, TAU, 32, Color(0.80, 0.26, 0.22, 0.55), 2.0)
			draw_set_transform(Vector2(0, 2), 0.0, Vector2(1.0, 0.42))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	if _placeholder:
		draw_set_transform(Vector2(0, 2), 0.0, Vector2(1.0, 0.42))
		draw_circle(Vector2.ZERO, radius * 1.05, Color(0.0, 0.0, 0.0, 0.28))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_circle(Vector2(0, -radius * 1.6), radius, _tint.darkened(0.2))
