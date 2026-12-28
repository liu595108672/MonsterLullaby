class_name Weapon
extends Node2D

## 通用武器：按 kind 决定开火方式，冷却与数值由 GameContent 决定。
## 近战 / 射线 / 天降类在这里直接结算伤害并生成专属特效；弹道类交给 world.spawn_projectile。
## 长条形判定（长鞭 / 射线）共用 _hit_line：以出手点为原点，沿方向投影判"在线内"。

var id: String = ""
var level: int = 1
var player: Player = null
var world: Node = null

var timer := 0.0
var orbit_angle := 0.0
var orbit_clock := 0.0
var orbit_nodes: Array[Node2D] = []
var orbit_hit_at: Dictionary = {}
var spin_dir := 1.0        # 旋风斩：交替旋转方向
var whip_side := 1.0       # 长鞭：交替上下甩
var ring_offset := 0.0     # 奥术回环：每一轮错开半个角度
var summon_nodes: Array = []   # 幽魂灯


func setup(pid: String, p: Player) -> void:
	id = pid
	player = p
	world = p.world
	timer = randf_range(0.02, 0.35)
	if kind() == "orbit":
		rebuild_orbit()
	elif kind() == "summon":
		rebuild_summon()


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
	if kind() == "summon":
		_tick_summon(delta)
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
		"spin":
			return _fire_spin()
		"whip":
			return _fire_whip()
		"fan":
			return _fire_fan()
		"ring":
			return _fire_ring()
		"strike":
			return _fire_strike()
		"beam":
			return _fire_beam()
		"lob":
			return _fire_lob()
		"frost":
			return _fire_frost()
	return false


func weapon_color() -> Color:
	return Color(GameContent.WEAPONS[id].get("color", Color("f0dcb0")))


## 长条形判定：原点 origin、朝向 dir、长 length、半宽 half_w；返回命中数量
func _hit_line(origin: Vector2, dir: Vector2, length: float, half_w: float, dmg: float, knock: float, col: Color) -> int:
	var normal := Vector2(-dir.y, dir.x)
	var hit := 0
	for e in world.neighbors(origin, length + 60.0):
		if not is_instance_valid(e) or bool(e.get("dead")):
			continue
		var rel: Vector2 = e.position - origin
		var along := rel.dot(dir)
		if along < -10.0 or along > length + float(e.get("radius")):
			continue
		if absf(rel.dot(normal)) > half_w + float(e.get("radius")):
			continue
		world.damage_enemy(e, dmg, origin, knock, true, col)
		hit += 1
	return hit


## 怪堆最密处：射程内取若干候选，谁周围 90 像素里同伴最多就砸谁
func _densest(range: float) -> Vector2:
	var cands: Array = world.nearest_enemies(player.position, range, 14)
	var best: Vector2 = player.position + player.facing * range * 0.6
	var best_score := -1.0
	for c in cands:
		if not is_instance_valid(c):
			continue
		var score := 0.0
		for o in world.neighbors(c.position, 90.0):
			if is_instance_valid(o) and not bool(o.get("dead")):
				score += 1.0
		if score > best_score:
			best_score = score
			best = c.position
	return best


# ------------------------------------------------------------------ 近战
func _fire_spin() -> bool:
	var s := stats()
	var fx := FXSpin.new()
	world.fx_root.add_child(fx)
	fx.setup(world, player, float(s["damage"]) * player.damage_mult, float(s["radius"]) * player.area_mult, int(s["hits"]), weapon_color(), spin_dir)
	spin_dir = -spin_dir
	world.shake = maxf(float(world.get("shake")), 3.0)
	Sfx.play("swing", -5.0, 0.85, 0.12)
	return true


func _fire_whip() -> bool:
	var s := stats()
	var dir: Vector2 = player.facing
	var length := float(s["length"]) * player.area_mult
	var target: Node2D = world.nearest_enemy(player.position, length * 1.1)
	if target != null:
		dir = (target.position - player.position).normalized()
	var col := weapon_color()
	var origin: Vector2 = player.position + Vector2(0.0, -44.0)
	var hit := _hit_line(origin, dir, length, float(s["width"]) * 0.5 * player.area_mult,
		float(s["damage"]) * player.damage_mult, float(s["knock"]), col)
	var fx := FXWhip.new()
	world.fx_root.add_child(fx)
	fx.setup(origin, dir, length, col, whip_side)
	whip_side = -whip_side
	if hit > 0:
		world.shake = maxf(float(world.get("shake")), 3.0)
		# 梢头炸开几片荆棘碎叶
		world.spawn_shards(origin + dir * length * 0.9, col.lightened(0.2), 5, 120.0, 300.0, dir, 1.4, 420.0, 0.9)
	Sfx.play("swing", -4.0, 1.7, 0.1)
	return true


# ------------------------------------------------------------------ 弹道
func _fire_fan() -> bool:
	var s := stats()
	var count := int(s["count"])
	var target: Node2D = world.nearest_enemy(player.position, 640.0)
	if target == null:
		return false
	var dir: Vector2 = (target.position - player.position).normalized()
	var spread := deg_to_rad(float(s.get("spread", 50.0)))
	var col := weapon_color()
	for i in count:
		var f := (float(i) / float(maxi(1, count - 1))) - 0.5 if count > 1 else 0.0
		world.spawn_projectile({
			"pos": player.position + Vector2(0.0, -40.0),
			"dir": dir.rotated(f * spread + randf_range(-0.012, 0.012)),
			"damage": float(s["damage"]) * player.damage_mult,
			"pierce": int(s["pierce"]),
			"speed": float(s["speed"]),
			"life": float(s["range"]) * player.area_mult / float(s["speed"]),
			"texture": "",
			"style": "arrow",
			"size": 30.0,
			"spin": 0.0,
			"tint": col,
			"trail": Color(col, 0.9),
			"hit_color": col,
		})
	Sfx.play("swing", -6.0, 1.5, 0.1)
	return true


func _fire_ring() -> bool:
	if world.nearest_enemy(player.position, 520.0) == null:
		return false
	var s := stats()
	var count := int(s["count"])
	var col := weapon_color()
	ring_offset += PI / float(maxi(1, count))
	for i in count:
		var a := ring_offset + TAU * float(i) / float(count)
		world.spawn_projectile({
			"pos": player.position + Vector2(0.0, -34.0),
			"dir": Vector2.RIGHT.rotated(a),
			"damage": float(s["damage"]) * player.damage_mult,
			"pierce": int(s["pierce"]),
			"speed": float(s["speed"]),
			"life": float(s["range"]) * player.area_mult / float(s["speed"]),
			"texture": "",
			"style": "orb",
			"size": 20.0,
			"spin": 0.0,
			"tint": col,
			"trail": col.lightened(0.3),
			"hit_color": col,
		})
	Sfx.play("shoot", -7.0, 0.8, 0.1)
	return true


# ------------------------------------------------------------------ 法术
func _fire_strike() -> bool:
	var s := stats()
	var range := float(s["range"]) * player.area_mult
	var falls := int(s["falls"])
	var cands: Array = world.nearest_enemies(player.position, range, falls * 3)
	if cands.is_empty():
		return false
	var col := weapon_color()
	var zone: Dictionary = {}
	if level >= 3:
		zone = {"damage": 5.0 * player.damage_mult, "radius": 34.0 * player.area_mult, "duration": 1.4, "tick": 0.4}
	for i in falls:
		var t: Node2D = cands[i % cands.size()]
		if not is_instance_valid(t):
			continue
		world.spawn_strike(t.position, float(s["damage"]) * player.damage_mult, float(s["radius"]) * player.area_mult, col, "meteor", 0.42, 0.26, zone)
	Sfx.play("shoot", -8.0, 0.6, 0.15)
	return true


func _fire_beam() -> bool:
	var s := stats()
	var length := float(s["length"]) * player.area_mult
	var beams := 2 if level >= 3 else 1
	var cands: Array = world.nearest_enemies(player.position, length, beams)
	if cands.is_empty():
		return false
	var col := weapon_color()
	var origin: Vector2 = player.position + Vector2(0.0, -40.0)
	var dmg := float(s["damage"]) * player.damage_mult
	for t in cands:
		if not is_instance_valid(t):
			continue
		var dir: Vector2 = (t.position - origin).normalized()
		var hit := _hit_line(origin, dir, length, float(s["width"]) * 0.5 * player.area_mult, dmg, float(s["knock"]), col)
		# 被贯穿的敌人身上炸开光屑
		if hit > 0 and int(world.get("shard_budget")) > 2:
			world.spawn_shards(t.position + Vector2(0.0, -16.0), col.lightened(0.3), 5, 140.0, 320.0, dir, 1.2, 240.0, 0.9)
		var fx := FXLance.new()
		world.fx_root.add_child(fx)
		fx.setup(origin, dir.angle(), length, col, float(s["width"]) * player.area_mult)
		world.shake = maxf(float(world.get("shake")), 4.0)
	Sfx.play("shoot", -5.0, 2.0, 0.12)
	return true


func _fire_lob() -> bool:
	var s := stats()
	var range := float(s["range"]) * player.area_mult
	var count := int(s["count"])
	var cands: Array = world.nearest_enemies(player.position, range, count * 3)
	if cands.is_empty():
		return false
	var col := weapon_color()
	var zone := {"damage": 6.0 * player.damage_mult, "radius": float(s["radius"]) * 0.62 * player.area_mult,
		"duration": float(s["duration"]), "tick": 0.4}
	for i in count:
		var at: Vector2 = _densest(range)
		if i > 0:
			var t: Node2D = cands[(i * 3) % cands.size()]
			if is_instance_valid(t):
				at = t.position
		if at.distance_to(player.position) > range:
			at = player.position + (at - player.position).limit_length(range)
		var fx := FXLob.new()
		world.fx_root.add_child(fx)
		fx.setup(world, player.position + Vector2(0.0, -40.0), at, float(s["damage"]) * player.damage_mult,
			float(s["radius"]) * player.area_mult, col, 0.52 + 0.06 * float(i), 150.0, zone)
	Sfx.play("swing", -7.0, 0.8, 0.12)
	return true


func _fire_frost() -> bool:
	var s := stats()
	var radius := float(s["radius"]) * player.area_mult
	if world.nearest_enemy(player.position, radius + 40.0) == null:
		return false
	var col := weapon_color()
	var fx := FXNova.new()
	world.fx_root.add_child(fx)
	fx.setup(world, player.position, float(s["damage"]) * player.damage_mult, radius, float(s["speed"]), col, "frost")
	fx.slow = float(s["slow"])
	fx.slow_dur = float(s["duration"])
	world.spawn_shards(player.position + Vector2(0.0, -20.0), Color("dff3ff"), 14, 180.0, 420.0, Vector2.INF, TAU, 380.0, 1.0)
	world.shake = maxf(float(world.get("shake")), 4.0)
	Sfx.play("pickup", -6.0, 0.55, 0.15)
	return true


# ------------------------------------------------------------------ 幽魂灯
func rebuild_summon() -> void:
	for n in summon_nodes:
		if is_instance_valid(n):
			n.queue_free()
	summon_nodes.clear()
	var s := stats()
	var count := int(s["count"])
	var col := weapon_color()
	for i in count:
		var w := FXWisp.new()
		world.fx_root.add_child(w)
		w.setup(world, player, i, count, float(s["damage"]) * player.damage_mult, col,
			float(s["range"]) * player.area_mult, float(s["cooldown"]), float(s["speed"]))
		summon_nodes.append(w)


func _tick_summon(_delta: float) -> void:
	var s := stats()
	if summon_nodes.size() != int(s["count"]):
		rebuild_summon()
		return
	# 灯魂自己计时开火；这里只同步会随升级 / 被动变化的伤害与射程
	for n in summon_nodes:
		if is_instance_valid(n):
			n.damage = float(s["damage"]) * player.damage_mult
			n.fire_range = float(s["range"]) * player.area_mult


func _fire_arc() -> bool:
	var s := stats()
	var reach := float(s["range"]) * player.area_mult
	var dir: Vector2 = player.facing
	var target: Node2D = world.nearest_enemy(player.position, reach * 1.9)
	if target != null:
		dir = (target.position - player.position).normalized()
	var ang := dir.angle()
	world.spawn_slash(player.position, ang, reach, deg_to_rad(float(s["arc"])), float(s["damage"]) * player.damage_mult, float(s["knock"]), weapon_color())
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
			"hit_color": Color("f0dfa0"),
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
			"hit_color": Color("cfd8d0"),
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
			world.damage_enemy(e, dmg, wp, 90.0, true, Color("b9c8d8"))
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
