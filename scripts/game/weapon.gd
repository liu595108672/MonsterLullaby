class_name Weapon
extends Node2D

## 通用武器：按 kind 决定开火方式，冷却与数值由 GameContent 决定。

var id: String = ""
var level: int = 1
var player: Player = null
var world: Node = null

var timer := 0.0
var orbit_angle := 0.0
var orbit_clock := 0.0
var orbit_nodes: Array[Node2D] = []
var orbit_hit_at: Dictionary = {}


func setup(pid: String, p: Player) -> void:
	id = pid
	player = p
	world = p.world
	timer = randf_range(0.02, 0.35)
	if kind() == "orbit":
		rebuild_orbit()


func def() -> Dictionary:
	return GameContent.WEAPONS[id]


func kind() -> String:
	return String(def()["kind"])


func stats() -> Dictionary:
	return GameContent.weapon_stats(id, level)


func _process(delta: float) -> void:
	if player == null or not player.alive or world == null:
		return
	if bool(world.get("accept_input")) == false:
		return
	if kind() == "orbit":
		_tick_orbit(delta)
		return
	timer -= delta
	if timer > 0.0:
		return
	if _fire():
		player.on_attack(kind())
		timer = maxf(0.10, float(stats()["cooldown"]) * player.cd_mult)
	else:
		timer = 0.10


func _fire() -> bool:
	match kind():
		"melee_arc":
			return _fire_arc()
		"projectile":
			return _fire_bolt()
		"boomerang":
			return _fire_dagger()
		"nova":
			return _fire_nova()
		"chain":
			return _fire_chain()
		"zone":
			return _fire_zone()
	return false


func _fire_arc() -> bool:
	var s := stats()
	var reach := float(s["range"]) * player.area_mult
	var dir: Vector2 = player.facing
	var target: Node2D = world.nearest_enemy(player.position, reach * 1.9)
	if target != null:
		dir = (target.position - player.position).normalized()
	var ang := dir.angle()
	world.spawn_slash(player.position, ang, reach, deg_to_rad(float(s["arc"])), float(s["damage"]) * player.damage_mult, float(s["knock"]))
	Sfx.play("swing", -6.0, 1.0, 0.12)
	return true


func _fire_bolt() -> bool:
	var s := stats()
	var count := int(s["count"])
	var targets: Array = world.nearest_enemies(player.position, 900.0, count)
	if targets.is_empty():
		return false
	var extra_total := count - targets.size()
	for i in count:
		var tgt: Node2D = targets[i % targets.size()]
		var dir: Vector2 = (tgt.position - player.position).normalized()
		# 超出目标数的弹在对称扇区里散开，不再全部歪向同一侧
		if i >= targets.size() and extra_total > 0:
			dir = dir.rotated(deg_to_rad(7.0) * (float(i - targets.size()) - float(extra_total - 1) * 0.5))
		world.spawn_projectile({
			"pos": player.position,
			"dir": dir,
			"damage": float(s["damage"]) * player.damage_mult,
			"pierce": int(s["pierce"]),
			"speed": float(s["speed"]),
			"life": float(s["life"]),
			"texture": "bolt",
			"size": 30.0,
			"homing": tgt,
			"homing_strength": 5.2,
			"spin": 0.0,
			"trail": Color("f0dfa0"),
		})
	Sfx.play("shoot", -8.0, 1.05, 0.1)
	return true


func _fire_dagger() -> bool:
	var s := stats()
	var count := int(s["count"])
	var dir: Vector2 = player.facing
	var target: Node2D = world.nearest_enemy(player.position, 900.0)
	if target != null:
		dir = (target.position - player.position).normalized()
	for i in count:
		var a := deg_to_rad(-9.0 * (count - 1) * 0.5 + 9.0 * i)
		world.spawn_projectile({
			"pos": player.position,
			"dir": dir.rotated(a),
			"damage": float(s["damage"]) * player.damage_mult,
			"pierce": 2,
			"speed": float(s["speed"]),
			"life": 3.0,
			"texture": "dagger",
			"size": 26.0,
			"range": float(s["range"]) * player.area_mult,
			"returning": true,
			"spin": 22.0,
			"trail": Color("cfd8d0"),
		})
	Sfx.play("swing", -7.0, 1.25, 0.12)
	return true


func _fire_nova() -> bool:
	var s := stats()
	world.spawn_nova(player.position, float(s["damage"]) * player.damage_mult, float(s["radius"]) * player.area_mult, float(s["speed"]), Color("d98055"))
	Sfx.play("explode", -6.0, 1.15, 0.1)
	return true


func _fire_chain() -> bool:
	var s := stats()
	var start: Node2D = world.nearest_enemy(player.position, float(s["range"]))
	if start == null:
		return false
	world.spawn_chain(player.position, float(s["damage"]) * player.damage_mult, int(s["chains"]), float(s["range"]))
	Sfx.play("shoot", -5.0, 1.6, 0.1)
	return true


func _fire_zone() -> bool:
	var s := stats()
	var pos: Vector2 = player.position + player.facing * 60.0
	var target: Node2D = world.nearest_enemy(player.position, 280.0)
	if target != null:
		pos = target.position
	world.spawn_zone(pos, float(s["damage"]) * player.damage_mult, float(s["radius"]) * player.area_mult, float(s["duration"]), float(s["tick"]))
	Sfx.play("pickup", -10.0, 0.7, 0.1)
	return true


# ------------------------------------------------------------------ 环绕圣盾
func rebuild_orbit() -> void:
	for n in orbit_nodes:
		if is_instance_valid(n):
			n.queue_free()
	orbit_nodes.clear()
	orbit_hit_at.clear()
	var s := stats()
	var count := int(s["count"])
	var path := GameContent.sprite_path("shield")
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path)
	for i in count:
		var node := Sprite2D.new()
		if tex != null:
			node.texture = tex
			var sc := 34.0 / maxf(1.0, float(tex.get_height()))
			node.scale = Vector2(sc, sc)
		else:
			node.modulate = Color("b9c8d8")
		node.z_index = 5
		add_child(node)
		orbit_nodes.append(node)


func _tick_orbit(delta: float) -> void:
	var s := stats()
	if orbit_nodes.size() != int(s["count"]):
		rebuild_orbit()
	orbit_clock += delta
	orbit_angle += float(s["speed"]) * (1.0 + player.orbit_speed_bonus) * delta
	var radius := float(s["radius"]) * player.area_mult
	var dmg := float(s["damage"]) * player.damage_mult
	for i in orbit_nodes.size():
		var n: Node2D = orbit_nodes[i]
		if not is_instance_valid(n):
			continue
		var a := orbit_angle + TAU * float(i) / float(orbit_nodes.size())
		n.position = Vector2(cos(a), sin(a)) * radius
		n.rotation = a + PI * 0.5
		# 判定必须用世界坐标：n.position 只是本地偏移，玩家离开原点后直接用会永远打不到怪
		var wp: Vector2 = player.position + n.position
		var near: Array = world.neighbors(wp, 30.0)
		for e in near:
			if not is_instance_valid(e) or bool(e.get("dead")):
				continue
			var key: int = e.get_instance_id()
			if float(orbit_hit_at.get(key, -99.0)) + float(s["hit_cd"]) > orbit_clock:
				continue
			if wp.distance_to(e.position) > 30.0 + float(e.radius):
				continue
			orbit_hit_at[key] = orbit_clock
			world.damage_enemy(e, dmg, wp, 90.0)
			# 光盾命中：持灯的手轻轻一提（环绕武器没有"出手"时刻，靠命中给出攻击反馈）
			player.on_orbit_hit()
			# 修女「圣愈之盾」：光盾命中概率回 1 血
			var grace := player.skill_lv("sister_grace")
			if grace > 0 and world.rng.randf() < 0.14 + 0.06 * float(grace):
				player.heal(1.0)


func orbit_world_positions() -> Array:
	var out := []
	for n in orbit_nodes:
		if is_instance_valid(n):
			out.append(player.position + n.position)
	return out
