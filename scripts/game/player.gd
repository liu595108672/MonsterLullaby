class_name Player
extends Node2D

## 玩家：移动、属性结算、武器挂载、受伤与复活。

signal died

const RADIUS := 16.0
const SPRITE_HEIGHT := 92.0

var world: Node = null
var hero_id: String = "knight"
var hero: Dictionary = {}

var max_hp := 100.0
var hp := 100.0
var speed := 210.0
var damage_mult := 1.0
var cd_mult := 1.0
var area_mult := 1.0
var crit := 0.05
var crit_mult := 2.0
var armor := 0.0
var pickup_radius := 108.0
var regen := 0.0
var gold_mult := 1.0
var revives := 0
var hurt_mult := 1.0

var passives: Dictionary = {}     # id -> 等级
var skills: Dictionary = {}       # 职业专属技能 id -> 等级
var weapons: Dictionary = {}      # id -> Weapon
var weapon_order: Array = []

var facing := Vector2.RIGHT
var iframes := 0.0
var atk_lock := 0.0
var alive := true
var t := 0.0
var moving := false

var orbit_speed_bonus := 0.0   # 修女「灯火不灭」：低血时光盾加速
var chain_ramp := 0.0          # 妖姬「雷音递进」：闪电每多跳一个目标的伤害增幅
var low_hp := false            # 低血状态（提灯变亮）
var rage_t := 0.0              # 狂化剩余时间（主动技能）：攻速减半冷却、伤害 +30%、移速 +15%

var pose = null                 # PoseSprite 或 SkeletonActor（五职业都有骨骼切块，走 SkeletonActor）
var _placeholder := false
var _mods: Dictionary = {}
var _last_step := -1   # 走路换帧计数：脚印扬尘按步频触发


func setup(p_world: Node, p_hero_id: String) -> void:
	world = p_world
	hero_id = p_hero_id
	hero = GameContent.HEROES[hero_id]
	chain_ramp = float(hero.get("chain_ramp", 0.0))
	_mods = GameData.meta_bonus().duplicate()
	recalc(true)
	hp = max_hp
	_build_sprite()
	add_weapon(String(hero["start_weapon"]))
	z_index = 20


func _build_sprite() -> void:
	var skey := String(hero["sprite"])
	# 有骨骼切块数据的角色用 Skeleton2D + Polygon2D 纸偶，没有 rig 的 key 仍走 PoseSprite 兜底
	if SkeletonActor.has_rig(skey):
		pose = SkeletonActor.new()
		add_child(pose)
		pose.setup(skey, SPRITE_HEIGHT)
	else:
		pose = PoseSprite.new()
		add_child(pose)
		pose.setup(skey, SPRITE_HEIGHT)
	_placeholder = not pose.has_tex


# ------------------------------------------------------------------ 属性
func recalc(full: bool = false) -> void:
	var m := GameData.meta_bonus().duplicate()
	for pid in passives.keys():
		var lv := int(passives[pid])
		if lv <= 0:
			continue
		var ap: Dictionary = GameContent.PASSIVES[pid]["apply"]
		for k in ap.keys():
			m[k] = float(m.get(k, 0.0)) + float(ap[k]) * lv
	# 职业专属技能的数值行（apply 走同一套 key）
	for sd in GameContent.HERO_SKILLS.get(hero_id, []):
		var slv := skill_lv(String(sd["id"]))
		if slv <= 0:
			continue
		var sap: Dictionary = sd.get("apply", {})
		for k in sap.keys():
			m[k] = float(m.get(k, 0.0)) + float(sap[k]) * float(slv)
	_mods = m

	var old_max := max_hp
	max_hp = (float(hero["hp"]) + float(m.get("hp", 0.0))) * maxf(0.4, 1.0 + float(m.get("hp_mult", 0.0)))
	if not full:
		hp = minf(max_hp, hp + maxf(0.0, max_hp - old_max))
	hp = minf(hp, max_hp)
	# 狂化期间：攻速翻倍、伤害 +30%、移速 +15%（开始 / 结束时都会 recalc 一次）
	var raging := rage_t > 0.0
	speed = float(hero["speed"]) * (1.0 + float(m.get("speed", 0.0))) * (1.15 if raging else 1.0)
	damage_mult = float(hero["damage"]) * (1.0 + float(m.get("damage", 0.0))) * (1.3 if raging else 1.0)
	cd_mult = clampf((1.0 - float(m.get("cd", 0.0))) * (0.5 if raging else 1.0), 0.20, 1.0)
	area_mult = 1.0 + float(m.get("area", 0.0))
	crit = clampf(float(hero["crit"]) + float(m.get("crit", 0.0)), 0.0, 0.95)
	armor = clampf(float(hero["armor"]) + float(m.get("armor", 0.0)), 0.0, 0.72)
	pickup_radius = 108.0 * (1.0 + float(m.get("pickup", 0.0)))
	regen = float(m.get("regen", 0.0))
	gold_mult = 1.0 + float(m.get("gold", 0.0))
	revives = int(m.get("revive", 0.0))
	hurt_mult = 1.0 + float(m.get("hurt", 0.0))


## 某项加成的合计值（被动 / 专属技能 apply 里同名的 key 相加），命中触发类被动用它取概率与强度
func mod_bonus(key: String) -> float:
	return float(_mods.get(key, 0.0))


func start_rage(sec: float) -> void:
	rage_t = maxf(rage_t, sec)
	recalc()


func add_passive(pid: String) -> void:
	passives[pid] = int(passives.get(pid, 0)) + 1
	recalc()


func skill_lv(id: String) -> int:
	return int(skills.get(id, 0))


func add_skill(id: String) -> void:
	skills[id] = skill_lv(id) + 1
	recalc()


## HUD 被动栏的展示条目：通用被动 + 职业专属技能合并
func passive_chips() -> Array:
	var out: Array = []
	for pid in passives.keys():
		var lv := int(passives[pid])
		if lv <= 0:
			continue
		var p: Dictionary = GameContent.PASSIVES[String(pid)]
		out.append({"glyph": p["glyph"], "color": p["color"], "lv": lv})
	for sid in skills.keys():
		var slv := int(skills[sid])
		if slv <= 0:
			continue
		for sd in GameContent.HERO_SKILLS.get(hero_id, []):
			if String(sd["id"]) == String(sid):
				out.append({"glyph": sd["glyph"], "color": sd["color"], "lv": slv})
	return out


func add_weapon(wid: String) -> void:
	if weapons.has(wid):
		return
	var w := Weapon.new()
	add_child(w)
	w.setup(wid, self)
	weapons[wid] = w
	weapon_order.append(wid)


## 测试用：把开局武器整套换成 ids，每把等级 lv（orbit 类换完要重建节点）
func set_loadout(ids: Array, lv: int) -> void:
	for wid in weapons.keys():
		var old: Weapon = weapons[wid]
		if is_instance_valid(old):
			old.queue_free()
	weapons.clear()
	weapon_order.clear()
	for id in ids:
		add_weapon(String(id))
		if lv > 1 and weapons.has(id):
			var w: Weapon = weapons[id]
			w.level = mini(lv, GameContent.weapon_level_cap())
			if String(GameContent.WEAPONS[id]["kind"]) == "orbit":
				w.rebuild_orbit()


func upgrade_weapon(wid: String) -> void:
	if weapons.has(wid):
		var w: Weapon = weapons[wid]
		w.level = mini(w.level + 1, GameContent.weapon_level_cap())
		if String(GameContent.WEAPONS[wid]["kind"]) == "orbit":
			w.rebuild_orbit()


func weapon_level(wid: String) -> int:
	if weapons.has(wid):
		return int((weapons[wid] as Weapon).level)
	return 0


# ------------------------------------------------------------------ 循环
func _physics_process(delta: float) -> void:
	if not alive:
		return
	t += delta
	iframes = maxf(0.0, iframes - delta)
	atk_lock = maxf(0.0, atk_lock - delta)

	var dir := Vector2.ZERO
	if world == null or not bool(world.get("accept_input")):
		pass
	elif bool(world.get("autoplay")):
		dir = world.autopilot_dir()
	else:
		# 触屏/鼠标虚拟摇杆优先，无摇杆输入时回退键盘
		var td: Vector2 = world.touch_dir() if world.has_method("touch_dir") else Vector2.ZERO
		if td.length_squared() > 0.01:
			dir = td
		else:
			dir.x = Input.get_axis("move_left", "move_right")
			dir.y = Input.get_axis("move_up", "move_down")
	moving = dir.length_squared() > 0.01
	if moving:
		dir = dir.normalized()
		position += dir * speed * delta
		facing = dir

	if regen > 0.0:
		hp = minf(max_hp, hp + regen * delta)
	if rage_t > 0.0:
		rage_t -= delta
		if rage_t <= 0.0:
			rage_t = 0.0
			recalc()
		elif world != null and randf() < delta * 16.0:
			world.spawn_spark(position + Vector2(randf_range(-16.0, 16.0), randf_range(-74.0, -6.0)), Color("ff8a5a"), 0.5)

	_tick_passive()
	_animate(delta)


func _tick_passive() -> void:
	var was_low := low_hp
	low_hp = String(hero.get("passive", "")) == "lamp" and hp <= max_hp * 0.35
	orbit_speed_bonus = 0.35 if low_hp else 0.0
	if low_hp != was_low or low_hp:
		queue_redraw()
	if low_hp and not was_low and pose != null:
		pose.attack("nova")   # 灯火不灭触发：举灯一亮，不是默默变红
	if low_hp and not was_low and world != null:
		world.hero_say(String(hero.get("low_line", "")))


func _animate(delta: float) -> void:
	if pose == null:
		return
	pose.tick(delta, moving, speed / 220.0, facing.x)
	# 脚印扬尘：每次迈步在脚下冒一点土，走路就有了"着地感"
	var fi: int = pose.current_frame_index()
	if moving and fi != _last_step and world != null:
		_last_step = fi
		world.spawn_spark(position + Vector2(0, 2), Color(0.82, 0.78, 0.68, 0.55), 0.4)
	if iframes > 0.0:
		pose.modulate.a = 0.45 + 0.55 * absf(sin(t * 32.0))
	else:
		pose.modulate.a = 1.0
	if _placeholder:
		queue_redraw()


## 由 Weapon 在成功出手时回调，播对应武器的出手动作
func on_attack(kind: String) -> void:
	if pose == null or atk_lock > 0.0:
		return
	atk_lock = 0.30   # 六把武器同时开火时不至于连成一串抽搐，每 0.3s 最多一次挥击
	pose.attack(kind)


## 主动技能施放的起手式：借攻击姿势给一个明显的"放技能了"动作
func on_active_cast() -> void:
	if pose != null and (pose.state == "idle" or pose.state == "walk"):
		atk_lock = maxf(atk_lock, 0.30)
		pose.attack("nova")


## 环绕光盾命中时的小反应：灯笼轻轻一提。不走 on_attack 的出手锁（光盾连着命中会把别的武器动作饿死），
## 只在当前没在出招时触发，正在播的出手动作优先
func on_orbit_hit() -> void:
	if pose != null and (pose.state == "idle" or pose.state == "walk"):
		pose.attack("orbit")


## 被打中：朝打击来向反方向缩一下
func on_hurt(from_pos: Vector2) -> void:
	if pose != null:
		pose.hurt(position - from_pos)


func take_damage(amount: float, from_pos: Vector2 = Vector2.INF) -> void:
	if not alive or iframes > 0.0:
		return
	if world != null and bool(world.get("godmode")):
		return
	var extra_armor := 0.0
	if String(hero.get("passive", "")) == "lamp" and hp <= max_hp * 0.35:
		extra_armor = 0.18
	var dmg := amount * hurt_mult * (1.0 - clampf(armor + extra_armor, 0.0, 0.72))
	hp -= dmg
	iframes = 0.6
	if from_pos != Vector2.INF:
		on_hurt(from_pos)
	if world != null:
		world.on_player_hurt(dmg)
	Sfx.play("hurt", -2.0, 1.0, 0.12)
	if hp <= 0.0:
		if revives > 0:
			revives -= 1
			hp = max_hp * 0.5
			iframes = 2.2
			if world != null:
				world.on_revive()
		else:
			hp = 0.0
			alive = false
			if pose != null:
				pose.death()
			died.emit()


func heal(amount: float) -> void:
	hp = minf(max_hp, hp + amount)


func _draw() -> void:
	# 影子
	draw_set_transform(Vector2(0, 3), 0.0, Vector2(1.0, 0.42))
	draw_circle(Vector2.ZERO, 17.0, Color(0.0, 0.0, 0.0, 0.30))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_arc(Vector2(0, 2), 27.0, 0.0, TAU, 40, Color(0.95, 0.85, 0.55, 0.30), 2.0)
	draw_arc(Vector2(0, 2), 31.0, 0.0, TAU, 40, Color(0.95, 0.85, 0.55, 0.12), 3.0)
	if low_hp:
		# 灯火不灭：低血时脚下一圈暖橙光斑，一眼看出"现在很硬"
		var pulse := 0.5 + 0.5 * sin(t * 6.0)
		draw_circle(Vector2(0, 2), 40.0 + pulse * 4.0, Color(1.0, 0.72, 0.36, 0.10 + 0.06 * pulse))
		draw_arc(Vector2(0, 2), 36.0, 0.0, TAU, 46, Color(1.0, 0.78, 0.42, 0.55), 2.5)
	if _placeholder:
		var c: Color = hero.get("color", Color("c8a24a"))
		draw_circle(Vector2(0, -34), 20.0, c)
		draw_rect(Rect2(-10, -22, 20, 30), c.darkened(0.35))
