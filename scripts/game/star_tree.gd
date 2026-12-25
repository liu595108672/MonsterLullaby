class_name StarTree
extends RefCounted

## 星盘运行时：圣光 / 烈焰 / 亡魂三派的「已点亮节点 → 参数表 → 定时触发」。
## 从 world.gd 拆出（world 只保留遗物计时与一行转发）。
## 这里不做任何特殊渲染：全部伤害与特效复用 world 的 spawn_* / damage_enemy。

var w: Node = null          # world 引用（player / fx_root / spawn_* / rng / elapsed）

# ---- 定时器与状态
var holy_t := 6.0
var flame_t := 0.0
var flame_ult_t := 5.0
var soul_n := 0
var tide_n := 0
var meteor_t := 8.0
var flame_pools: Array = []
var holy_pools: Array = []
var aura_node: FXAura = null


func _init(p_w: Node) -> void:
	w = p_w


func _u(nid: String) -> bool:
	return GameData.node_unlocked(nid)


func _stamp(e: Node2D, ms: int) -> void:
	# 挂在 elapsed（游戏时钟）上：升级/暂停期间印记不流逝
	if is_instance_valid(e):
		e.set_meta("mark_until", w.elapsed + float(ms) / 1000.0)


## 每帧驱动（world._update_gear 转发）
func tick(delta: float) -> void:
	if _u("holy_core"):
		_geometry_holy(delta)
	if _u("flame_core"):
		_geometry_flame(delta)
	# 陨火：定时砸敌群最密处
	if _u("flame_meteor"):
		meteor_t -= delta
		if meteor_t <= 0.0:
			meteor_t = 8.0
			var at := _densest_point(w.player.position)
			w.spawn_spark(at, Color("ffcf8a"), 2.4)
			w.spawn_nova(at, 70.0 * w.player.damage_mult, 150.0 * w.player.area_mult, 520.0, Color("f0905a"))
			_flame_pool(at, 78.0 * w.player.area_mult, 2.2, 12.0)
			w.shake = maxf(w.shake, 4.5)


## 敌人死亡挂钩：烈焰爆裂 / 圣辉回血 / 灵魂收割 / 魂潮
func on_enemy_died(e: Enemy) -> void:
	var pos := e.position
	if _u("flame_core") and w.rng.randf() < _flame_rate():
		var fp := _flame_params()
		w.spawn_nova(pos, float(fp["blast_dmg"]) * w.player.damage_mult, float(fp["blast_rad"]) * w.player.area_mult, 560.0, Color("e0874a"))
		if bool(fp["blast_pool"]) and w.rng.randf() < 0.4:
			_flame_pool(pos, float(fp["blast_pool_rad"]) * w.player.area_mult, float(fp["blast_pool_dur"]), float(fp["pool_dmg"]))
	if _u("holy_mercy") and w.rng.randf() < 0.15:
		w.player.heal(2.0)
	if _u("soul_core"):
		_harvest(pos)
	if _u("soul_tide"):
		tide_n += 1
		if tide_n >= 12:
			tide_n = 0
			_soul_tide()


## 玩家受击挂钩：烬心 20% 概率立刻反喷一圈火环
func on_player_hurt() -> void:
	if _u("flame_heart") and w.rng.randf() < 0.2:
		w.spawn_nova(w.player.position, 26.0 * w.player.damage_mult, 190.0 * w.player.area_mult, 640.0, Color("ef8f52"))
		w.spawn_spark(w.player.position, Color("ffd0a0"), 1.8)


## 亡魂派弹幕命中回调（projectile on_hit == "soul" 时由 world 转发）
func handle_projectile_hit(e: Node2D, pos: Vector2, dmg: float, depth: int) -> void:
	var p := _soul_params()
	if bool(p["split"]):
		var r: float = 70.0 * (1.5 if bool(p["echo"]) else 1.0) * w.player.area_mult
		var d := dmg * (0.6 * (1.4 if bool(p["echo"]) else 1.0))
		w.spawn_nova(pos, d, r, 520.0, Color("b18ad8"))
	if bool(p["mark"]) and is_instance_valid(e) and not bool(e.get("dead")):
		_stamp(e, 3000)
	if is_instance_valid(e) and bool(e.get("dead")):
		if bool(p["reap"]):
			w.gold_earned += 1
		if bool(p["death"]) and depth < 3 and w.rng.randf() < 0.25:
			_fire_soul(1, depth + 1)


# ------------------------------------------------------------------ 圣光星盘
func _holy_params() -> Dictionary:
	var count := GameData.path_unlocked_count("holy")
	var dmg := 1.0
	if _u("holy_wrath"):
		dmg += 0.4
	if _u("holy_focus"):
		dmg += 0.4
	if _u("holy_mark"):
		dmg += 0.02 * float(count)
	var area := 1.0
	if _u("holy_wide"):
		area += 0.35
	if _u("holy_reach"):
		area += 0.2
	if _u("holy_focus"):
		area -= 0.2
	var interval := 6.0
	if _u("holy_haste"):
		interval -= 1.5
	if _u("holy_zenith"):
		interval -= 1.0
	var cols := 1
	if _u("holy_twin"):
		cols += 1
	if _u("holy_zenith"):
		cols += 1
	return {"dmg": dmg, "area": maxf(0.5, area), "interval": maxf(1.6, interval), "cols": cols}


func _geometry_holy(delta: float) -> void:
	holy_t -= delta
	if holy_t > 0.0:
		return
	var p := _holy_params()
	holy_t = float(p["interval"])
	if _u("holy_watch") and w.player.hp < w.player.max_hp * 0.35:
		holy_t *= 0.5
	var dmg: float = 46.0 * float(p["dmg"]) * w.player.damage_mult
	var rad: float = 64.0 * float(p["area"]) * w.player.area_mult
	var anchor: Node2D = w.nearest_enemy(w.player.position, 680.0)
	var last: Vector2 = anchor.position if anchor != null else w.player.position
	for i in int(p["cols"]):
		var center := _densest_point(last)
		_strike_beam(center, rad, dmg)
		last = center + Vector2(w.rng.randf_range(-150, 150), w.rng.randf_range(-150, 150))
	Sfx.play("explode", -12.0, 1.35, 0.06)


func _densest_point(seed_pos: Vector2) -> Vector2:
	var best := seed_pos
	var best_score := -1.0
	var cands: Array = w.neighbors(seed_pos, 230.0)
	if cands.size() > 14:
		var step := maxi(1, cands.size() / 14)
		var picked: Array = []
		for i in range(0, cands.size(), step):
			picked.append(cands[i])
		cands = picked
	for c in cands:
		if not is_instance_valid(c):
			continue
		var score := 0.0
		for o in w.neighbors(c.position, 110.0):
			if is_instance_valid(o):
				score += 1.0
		if score > best_score:
			best_score = score
			best = c.position
	return best


func _strike_beam(center: Vector2, rad: float, dmg: float) -> void:
	var b := FXBeam.new()
	w.fx_root.add_child(b)
	b.setup(center, rad, Color("f3dfa8"))
	w.spawn_spark(center, Color("f7ecc0"), 1.8)
	w.shake = maxf(w.shake, 3.0)
	var knock := 180.0 if _u("holy_scorch") else 90.0
	var condemn := 1.45 if _u("holy_condemn") else 1.0
	for e in w.neighbors(center, rad + 60.0):
		if not is_instance_valid(e) or e.dead:
			continue
		if e.position.distance_to(center) <= rad + e.radius:
			var d := dmg
			if condemn > 1.0 and (e.is_elite or e.is_boss):
				d *= condemn
			w.damage_enemy(e, d, center, knock)
			if _u("holy_scorch") and is_instance_valid(e) and not e.dead:
				_stamp(e, 3000)
	if _u("holy_emberpool"):
		_spawn_holy_pool(center)
	if _u("holy_doom"):
		_doom_after(center, rad, dmg)
	if _u("holy_grace"):
		w.player.heal(3.0)


func _spawn_holy_pool(center: Vector2) -> void:
	holy_pools = _live_pools(holy_pools)
	if holy_pools.size() >= (6 if _u("holy_eternal") else 3):
		return
	var radius: float = 62.0 * (1.5 if _u("holy_spread") else 1.0) * w.player.area_mult
	var dur := 2.0 + (1.0 if _u("holy_spread") else 0.0) + (1.0 if _u("holy_eternal") else 0.0)
	var pdmg: float = 10.0 * (1.6 if _u("holy_eternal") else 1.0) * w.player.damage_mult
	var fx := FXZone.new()
	w.fx_root.add_child(fx)
	fx.setup(w, center, pdmg, radius, dur, 0.45, Color("e8c07a"))
	holy_pools.append(fx)


func _live_pools(list: Array) -> Array:
	var out: Array = []
	for z in list:
		if is_instance_valid(z):
			out.append(z)
	return out


func _doom_after(center: Vector2, rad: float, dmg: float) -> void:
	w.defer_game(0.35, func():
		w.spawn_nova(center, dmg * 0.6, rad * 0.9, 620.0, Color("f0d79a"))
		w.shake = maxf(w.shake, 2.5)
	)


# ------------------------------------------------------------------ 烈焰星盘
func _flame_params() -> Dictionary:
	var rad := 88.0
	if _u("flame_p1"):
		rad *= 1.3
	var dmg := 10.0
	if _u("flame_burn"):
		dmg += 3.5
	if _u("flame_inferno"):
		dmg += 4.5
	var blast_rad := 66.0
	if _u("flame_chain"):
		blast_rad *= 1.55
	var blast_dmg := 14.0
	if _u("flame_p3"):
		blast_dmg *= 1.5
	if _u("flame_hellfire"):
		blast_dmg *= 1.3
	var ext := 1.5 if _u("flame_tar") else 1.0
	var rings := 1
	if _u("flame_double"):
		rings += 1
	if _u("flame_triple"):
		rings += 1
	return {
		"rad": rad, "dmg": dmg, "slow": _u("flame_ash"),
		"blast_dmg": blast_dmg, "blast_rad": blast_rad,
		"blast_pool": _u("flame_fuse"),
		"blast_pool_rad": 58.0 * ext, "blast_pool_dur": 2.0 + (1.5 if _u("flame_tar") else 0.0),
		"ult": _u("flame_ult"),
		"ult_interval": 2.5 if _u("flame_volcano") else 5.0,
		"rings": rings,
		"ult_pool": _u("flame_ground"),
		"pool_dmg": 9.0 * (1.6 if _u("flame_pyre") else 1.0),
		"pool_rad": 62.0 * (1.3 if _u("flame_pyre") else 1.0),
		"pool_dur": 2.5,
	}


func _flame_rate() -> float:
	if _u("flame_hellfire"):
		return 1.0
	return 0.38 if _u("flame_p2") else 0.15


func _geometry_flame(delta: float) -> void:
	var p := _flame_params()
	var rad: float = float(p["rad"]) * w.player.area_mult
	if aura_node == null or not is_instance_valid(aura_node):
		aura_node = FXAura.new()
		w.add_child(aura_node)
		aura_node.setup(w.player, rad, Color("d98055"))
	else:
		aura_node.set_radius(rad)
	flame_t -= delta
	if flame_t <= 0.0:
		flame_t = 0.30
		var dmg: float = float(p["dmg"]) * w.player.damage_mult
		for e in w.neighbors(w.player.position, rad + 44.0):
			if not is_instance_valid(e) or e.dead:
				continue
			if e.position.distance_to(w.player.position) <= rad + e.radius:
				w.damage_enemy(e, dmg, w.player.position, 12.0)
				if bool(p["slow"]) and is_instance_valid(e):
					e.move_mult = minf(e.move_mult, 0.75)
	if bool(p["ult"]):
		flame_ult_t -= delta
		if flame_ult_t <= 0.0:
			flame_ult_t = float(p["ult_interval"])
			for i in int(p["rings"]):
				_flame_ring(i)
			if bool(p["ult_pool"]):
				_flame_pool(w.player.position, float(p["pool_rad"]) * w.player.area_mult, float(p["pool_dur"]), float(p["pool_dmg"]))


func _flame_ring(i: int) -> void:
	if i <= 0:
		w.spawn_nova(w.player.position, 22.0 * w.player.damage_mult, 175.0 * w.player.area_mult, 660.0, Color("e0864a"))
		return
	w.defer_game(0.18 * float(i), func():
		if w.player != null and is_instance_valid(w.player):
			w.spawn_nova(w.player.position, 22.0 * w.player.damage_mult, 175.0 * w.player.area_mult, 660.0, Color("e0864a"))
	)


func _flame_pool(pos: Vector2, rad: float, dur: float, dmg: float) -> void:
	flame_pools = _live_pools(flame_pools)
	if flame_pools.size() >= 6:
		return
	var fx := FXZone.new()
	w.fx_root.add_child(fx)
	fx.setup(w, pos, dmg * w.player.damage_mult, rad, dur, 0.45, Color("e0a05a"))
	flame_pools.append(fx)


# ------------------------------------------------------------------ 亡魂星盘
func _soul_params() -> Dictionary:
	var need := 8
	if _u("soul_p1"):
		need -= 2
	if _u("soul_swarm"):
		need -= 2
	if _u("soul_legion"):
		need -= 1
	if _u("soul_harvest"):
		need -= 1
	var dmg := 46.0
	if _u("soul_p3"):
		dmg *= 1.5
	if _u("soul_heavy"):
		dmg *= 1.4
	if _u("soul_harvest"):
		dmg *= 1.4
	var pierce := 1
	if _u("soul_p2"):
		pierce += 1
	if _u("soul_pierce"):
		pierce += 2
	if _u("soul_void"):
		pierce = 999
	var heal := 0.0
	if _u("soul_ult"):
		heal = 6.0
	if _u("soul_leech"):
		heal = 10.0
	return {
		"need": maxi(2, need), "dmg": dmg, "pierce": pierce,
		"count": 2 if _u("soul_twin") else 1, "heal": heal,
		"pct": 0.03 if _u("soul_blood") else 0.0,
		"split": _u("soul_split"), "echo": _u("soul_echo"),
		"mark": _u("soul_mark"), "reap": _u("soul_reap"),
		"death": _u("soul_death"), "gem": _u("soul_ult") or _u("soul_leech"),
	}


func _harvest(pos: Vector2) -> void:
	soul_n += 1
	var p := _soul_params()
	if soul_n < int(p["need"]):
		return
	soul_n = 0
	_fire_soul(int(p["count"]), 0)
	var heal: float = float(p["heal"]) + float(p["pct"]) * w.player.max_hp
	if heal > 0.0:
		w.player.heal(heal)
	if bool(p["gem"]):
		w.spawn_pickup("gem", pos, 2)
		if _u("soul_leech"):
			w.spawn_pickup("gem", pos + Vector2(0, -16), 2)
	Sfx.play("shoot", -10.0, 0.72, 0.05)


func _fire_soul(count: int, depth: int) -> void:
	var p := _soul_params()
	var tgt: Node2D = w.nearest_enemy(w.player.position, 900.0)
	var base_dir := Vector2.RIGHT
	if tgt != null:
		base_dir = (tgt.position - w.player.position).normalized()
	for i in count:
		var dir := base_dir
		if count > 1:
			dir = base_dir.rotated((float(i) - (float(count) - 1.0) * 0.5) * 0.22)
		w.spawn_projectile({
			"pos": w.player.position + Vector2(0, -10),
			"dir": dir,
			"damage": float(p["dmg"]) * w.player.damage_mult,
			"pierce": int(p["pierce"]),
			"speed": 640.0,
			"life": 2.6,
			"texture": "gem",
			"size": 42.0,
			"homing": tgt,
			"homing_strength": 7.0,
			"spin": 2.2,
			"tint": Color(0.80, 0.62, 1.0, 1.0),
			"trail": Color("c9a6f0"),
			"on_hit": "soul",
			"depth": depth,
		})


func _soul_tide() -> void:
	var p := _soul_params()
	var tgt: Node2D = w.nearest_enemy(w.player.position, 900.0)
	var base := Vector2.RIGHT
	if tgt != null:
		base = (tgt.position - w.player.position).normalized()
	for i in 8:
		var dir := base.rotated(float(i) * TAU / 8.0)
		w.spawn_projectile({
			"pos": w.player.position,
			"dir": dir,
			"damage": float(p["dmg"]) * 0.55 * w.player.damage_mult,
			"pierce": 1,
			"speed": 560.0,
			"life": 2.0,
			"texture": "gem",
			"size": 32.0,
			"homing": tgt,
			"homing_strength": 3.0,
			"spin": 3.0,
			"tint": Color(0.66, 0.52, 0.98, 0.9),
			"trail": Color("9d7bc8"),
			"on_hit": "soul",
		})
	Sfx.play("shoot", -13.0, 0.6, 0.05)
