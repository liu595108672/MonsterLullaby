class_name GameWorld
extends Node2D

## 一局游戏的全部逻辑：地图、刷怪导演、伤害结算、升级、结算。

const CELL := 80.0
const MAX_ENEMIES := 260
const MAX_PICKUPS := 300

var hero_id := "knight"
var map_id := "dungeon"
var map_data: Dictionary = {}

var player: Player
var camera: Camera2D
var hud: HUD
var levelup: LevelUpOverlay
var pause_ui: PauseOverlay
var bg_layer: CanvasLayer
var bg_rect: TextureRect
var bg_fallback: ColorRect
var bg_tex_size := Vector2(512, 512)
var fx_root: Node2D
var ui_layer: CanvasLayer
var dust: CPUParticles2D

var enemies: Array = []
var pickups: Array = []
var grid: Dictionary = {}
var rng := RandomNumberGenerator.new()

var elapsed := 0.0
var run_time := GameContent.RUN_TIME
var kills := 0
var gold_earned := 0
var level := 1
var xp := 0.0
var xp_need := 8.0
var pending_levels := 0
var current_cards: Array = []

var boss: Enemy = null
var boss_spawned := false
var boss_defeated := false
var elite_timer := 95.0
var spawn_timer := 0.9

var hp_mult := 1.0
var speed_mult := 1.0
var spawn_interval := 1.15
var shake := 0.0
var state := "playing"
var accept_input := true
var _end_started := false

var text_budget := 10
var text_timer := 0.0
var _base_time_scale := 1.0
var _stop_until := 0
var _deferred: Array = []   # 游戏时钟延时事件：暂停/选卡时不流逝（替代 create_timer）
var autoplay := false
var godmode := false
var recycled := 0   # 本次已远敌回收的只数（[SIM] 里可见回收是否在工作）
var _autoplay_timer := 0.0
var _log_timer := 0.0
var _sim_quit_at := 0.0

# ---- 遗物 / 技能树运行时计时
var gear_holy_t := 6.0
var gear_flame_t := 0.0
var gear_flame_ult_t := 5.0
var gear_soul_n := 0
var gear_tide_n := 0
var gear_meteor_t := 8.0
var flame_pools: Array = []
var holy_pools: Array = []
var gear_ember_t := 22.5   # 半充能进场：等满周期才首触的话，前期体感等于没带
var gear_pend_t := 30.0
var aura_node: FXAura = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	rng.randomize()
	hero_id = GameData.hero_id
	map_id = GameData.map_id
	map_data = GameContent.MAPS[map_id]
	autoplay = OS.get_cmdline_args().has("--autoplay")
	godmode = OS.get_cmdline_args().has("--godmode")
	# 自动验收参数：--hero=xxx 指定角色，--speed=3 加速，--simsec=480 到点退出
	for a in OS.get_cmdline_args():
		if a.begins_with("--hero="):
			hero_id = a.split("=")[1]
		elif a.begins_with("--speed="):
			Engine.time_scale = maxf(0.5, float(a.split("=")[1]))
		elif a.begins_with("--simsec="):
			_sim_quit_at = float(a.split("=")[1])

	_build_background()
	_build_player()
	_build_camera()
	_build_ui()
	Sfx.start_music()
	accept_input = true
	_base_time_scale = Engine.time_scale
	hud.show_banner(String(map_data["name"]), String(map_data["desc"]), 3.4)
	# 收藏家之手：开局白送一级
	if GameData.relic_equipped("collector"):
		call_deferred("_grant_collector")


func _grant_collector() -> void:
	gain_xp(xp_need)


# ------------------------------------------------------------------ 构建
func _build_background() -> void:
	bg_layer = CanvasLayer.new()
	bg_layer.layer = -10
	add_child(bg_layer)

	var path := GameContent.sprite_path(String(map_data["bg"]) + "_tile")
	bg_fallback = ColorRect.new()
	bg_fallback.color = map_data.get("base", Color("221c19"))
	bg_layer.add_child(bg_fallback)

	if ResourceLoader.exists(path):
		bg_rect = TextureRect.new()
		bg_rect.texture = load(path)
		bg_rect.stretch_mode = TextureRect.STRETCH_TILE
		bg_rect.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg_rect.modulate = Color(1, 1, 1, 0.62)
		if bg_rect.texture != null:
			bg_tex_size = bg_rect.texture.get_size()
		bg_layer.add_child(bg_rect)

	var tint := ColorRect.new()
	tint.color = map_data["overlay"]
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg_layer.add_child(tint)

	var vig := ColorRect.new()
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shader_path := "res://assets/shaders/vignette.gdshader"
	if ResourceLoader.exists(shader_path):
		var mat := ShaderMaterial.new()
		mat.shader = load(shader_path)
		vig.material = mat
	vig.color = Color(0, 0, 0, 0) if vig.material != null else Color(0.02, 0.01, 0.02, 0.35)
	bg_layer.add_child(vig)


func _build_player() -> void:
	player = Player.new()
	add_child(player)
	player.setup(self, hero_id)
	player.died.connect(_on_player_died)
	player.position = Vector2.ZERO
	fx_root = Node2D.new()
	fx_root.z_index = 18
	add_child(fx_root)


func _build_camera() -> void:
	camera = Camera2D.new()
	camera.position = Vector2.ZERO
	camera.zoom = Vector2(1, 1)
	add_child(camera)
	camera.make_current()

	dust = CPUParticles2D.new()
	dust.amount = 18
	dust.lifetime = 7.0
	dust.preprocess = 4.0
	dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	dust.emission_rect_extents = Vector2(700, 420)
	dust.direction = Vector2(0.3, -1)
	dust.spread = 60.0
	dust.initial_velocity_min = 4.0
	dust.initial_velocity_max = 16.0
	dust.gravity = Vector2(0, -1.5)
	dust.scale_amount_min = 1.0
	dust.scale_amount_max = 2.6
	dust.color = Color(0.92, 0.86, 0.70, 0.13)
	camera.add_child(dust)


func _build_ui() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	ui_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(ui_layer)

	hud = HUD.new()
	hud.world = self
	ui_layer.add_child(hud)

	levelup = LevelUpOverlay.new()
	levelup.world = self
	ui_layer.add_child(levelup)
	levelup.picked.connect(_on_card_picked)

	pause_ui = PauseOverlay.new()
	pause_ui.world = self
	ui_layer.add_child(pause_ui)

	hud.set_weapons(_weapon_hud())
	hud.set_passives(player.passives)
	hud.set_hp(player.hp, player.max_hp)
	hud.set_xp(xp, xp_need, level)


# ------------------------------------------------------------------ 主循环
func _process(delta: float) -> void:
	_tick_hitstop()
	if _sim_quit_at > 0.0 and elapsed >= _sim_quit_at:
		Engine.time_scale = 1.0
		get_tree().quit()
		return
	text_timer += delta
	if text_timer >= 0.1:
		text_timer = 0.0
		text_budget = 10

	if state != "playing":
		_update_camera(delta, true)
		return

	elapsed += delta
	_update_difficulty()
	_update_spawner(delta)
	_update_camera(delta, false)
	_update_background()
	_update_gear(delta)
	_tick_deferred()

	hud.set_hp(player.hp, player.max_hp)
	hud.set_xp(xp, xp_need, level)
	hud.set_stats(elapsed, run_time, kills, gold_earned)
	hud.set_weapons(_weapon_hud())
	hud.set_passives(player.passives)
	if boss != null and is_instance_valid(boss):
		hud.set_boss(boss.hp / maxf(boss.max_hp, 1.0), String(boss.data["name"]))
	elif boss_spawned and boss == null:
		hud.set_boss(-1.0, "")

	if not boss_spawned and elapsed >= run_time:
		_spawn_boss()

	if shake > 0.0:
		shake = maxf(0.0, shake - 34.0 * delta)

	if autoplay:
		_autoplay_tick(delta)


func _physics_process(delta: float) -> void:
	if state != "playing":
		return
	_cleanup_lists()
	_rebuild_grid()
	for e in enemies:
		if is_instance_valid(e):
			e.tick(delta)
	_separate()
	_recycle_far()


const RECYCLE_DIST := 980.0   # 视野半对角 ≈735px，超出这个距离的怪玩家已经看不见
const RECYCLE_RING := 700.0

## 远敌回收：被甩在身后的怪不再占着同屏上限，传回视野外一圈重新进场。
## 没有它，跑图流会把上限填满看不见的死重量，正面反而刷不出怪。
func _recycle_far() -> void:
	if player == null:
		return
	var pp := player.position
	var moved := 0
	for e in enemies:
		if moved >= 40:
			break
		if not is_instance_valid(e) or bool(e.get("dead")) or e.is_boss:
			continue
		if pp.distance_squared_to(e.position) <= RECYCLE_DIST * RECYCLE_DIST:
			continue
		var ang := rng.randf() * TAU
		e.position = pp + Vector2(cos(ang), sin(ang)) * (RECYCLE_RING + rng.randf_range(0.0, 80.0))
		e.knock = Vector2.ZERO
		recycled += 1
		moved += 1


func _cleanup_lists() -> void:
	var i := enemies.size() - 1
	while i >= 0:
		var e = enemies[i]
		if not is_instance_valid(e) or bool(e.get("dead")):
			enemies.remove_at(i)
		i -= 1
	i = pickups.size() - 1
	while i >= 0:
		if not is_instance_valid(pickups[i]):
			pickups.remove_at(i)
		i -= 1


func _rebuild_grid() -> void:
	grid.clear()
	for e in enemies:
		if not is_instance_valid(e):
			continue
		var k := Vector2i(floor(e.position.x / CELL), floor(e.position.y / CELL))
		if not grid.has(k):
			grid[k] = []
		grid[k].append(e)


func _separate() -> void:
	for e in enemies:
		if not is_instance_valid(e) or bool(e.get("dead")) or e.is_boss:
			continue
		if bool(e.data.get("ghost", false)):
			continue
		var push := Vector2.ZERO
		var near: Array = neighbors(e.position, e.radius * 2.6)
		for o in near:
			if o == e:
				continue
			var d: Vector2 = e.position - o.position
			var dist := d.length()
			var min_dist: float = (e.radius + float(o.radius)) * 1.18
			if dist < min_dist and dist > 0.5:
				push += d / dist * (min_dist - dist)
		if push.length_squared() > 0.01:
			e.position += push.limit_length(e.radius * 2.0) * 0.72


func _update_difficulty() -> void:
	var t := clampf(elapsed, 0.0, run_time)
	var minutes := t / 60.0
	hp_mult = (1.0 + minutes * 0.28 + pow(minutes, 1.7) * 0.014) * float(map_data["hp_mult"])
	speed_mult = 1.0 + clampf(t / run_time, 0.0, 1.0) * 0.16
	spawn_interval = lerpf(0.72, 0.36, clampf(t / run_time, 0.0, 1.0))


func _update_spawner(delta: float) -> void:
	spawn_timer -= delta
	if spawn_timer <= 0.0:
		spawn_timer = spawn_interval
		var batch := 2 + int(elapsed / 105.0)
		for i in batch:
			if enemies.size() < MAX_ENEMIES:
				_spawn_random()

	elite_timer -= delta
	if elite_timer <= 0.0:
		elite_timer = 100.0
		_spawn_elite()


func _update_camera(delta: float, frozen: bool) -> void:
	if player != null:
		var target := player.position
		if frozen:
			camera.position = target
		else:
			var k := 1.0 - exp(-9.0 * delta)
			camera.position = camera.position.lerp(target, k)
	var s := shake
	if s > 0.0 and GameData.shake_on:
		camera.offset = Vector2(rng.randf_range(-s, s), rng.randf_range(-s, s))
	else:
		camera.offset = Vector2.ZERO


func _update_background() -> void:
	var vp := get_viewport_rect().size
	if bg_fallback != null:
		bg_fallback.size = vp
	if bg_rect == null:
		return
	var cam := camera.get_screen_center_position()
	bg_rect.size = vp + bg_tex_size * 2.0
	bg_rect.position = Vector2(
		fposmod(-cam.x + vp.x * 0.5, bg_tex_size.x) - bg_tex_size.x,
		fposmod(-cam.y + vp.y * 0.5, bg_tex_size.y) - bg_tex_size.y
	)
	dust.position = Vector2(0, 0)


# ------------------------------------------------------------------ 刷怪
func _spawn_random() -> void:
	var key := _pick_enemy_key()
	var ang := rng.randf() * TAU
	var dist := rng.randf_range(660.0, 800.0)
	var pos := player.position + Vector2(cos(ang), sin(ang)) * dist
	_spawn_enemy(key, pos, false)


func _spawn_elite() -> void:
	var key := String(map_data["elite"])
	var ang := rng.randf() * TAU
	var pos := player.position + Vector2(cos(ang), sin(ang)) * 640.0
	var e := _spawn_enemy(key, pos, true)
	if e != null:
		hud.show_banner("精英出现", "它闻到了你的味道", 2.2)
		hud.toast("精英出现！")
		Sfx.play("boss_roar", -12.0, 0.8, 0.05)


func _pick_enemy_key() -> String:
	var pool: Dictionary = map_data["pool"]
	var total := 0.0
	for k in pool.keys():
		total += float(pool[k])
	var r := rng.randf() * total
	for k in pool.keys():
		r -= float(pool[k])
		if r <= 0.0:
			return String(k)
	return String(pool.keys()[0])


func _spawn_enemy(key: String, pos: Vector2, elite: bool, ignore_cap: bool = false) -> Enemy:
	if not ignore_cap and enemies.size() >= MAX_ENEMIES + 20:
		return null
	var e := Enemy.new()
	e.setup(self, key, pos, elite, hp_mult, speed_mult, map_data["ambient"])
	add_child(e)
	enemies.append(e)
	return e


func _spawn_boss() -> void:
	boss_spawned = true
	var key := String(map_data["boss"])
	var pos := player.position + Vector2(0, -430.0)
	# ignore_cap：BOSS 时刻恰逢满场也必须生成成功——这里原本是唯一的崩溃点
	boss = _spawn_enemy(key, pos, false, true)
	shake = 12.0
	Sfx.play("boss_roar", -3.0, 0.9, 0.02)
	hud.show_banner("BOSS 来袭", String(boss.data["name"]), 3.2)
	hud.toast("击败它即可通关")


func boss_summon(b: Enemy) -> void:
	var key := _pick_enemy_key()
	for i in (7 if b.phase2 else 5):
		var ang := rng.randf() * TAU
		var pos := b.position + Vector2(cos(ang), sin(ang)) * rng.randf_range(80.0, 170.0)
		var e := _spawn_enemy(key, pos, false)
		if e != null:
			e.knock = Vector2(cos(ang), sin(ang)) * 120.0
	spawn_spark(b.position, Color("d08055"), 2.0)


## BOSS 半血二阶段：由 Enemy.take_damage 触发，这里只负责演出与播报。
func on_boss_phase2(b: Enemy) -> void:
	shake = 14.0
	Sfx.play("boss_roar", -2.0, 0.75, 0.02)
	spawn_spark(b.position, Color("d05a45"), 3.0)
	hud.show_banner(String(b.data["name"]) + " 狂怒了", "第二阶段 · 攻势全面提速", 2.6)


# ------------------------------------------------------------------ 空间查询
func neighbors(pos: Vector2, r: float) -> Array:
	var out := []
	var cx0 := int(floor((pos.x - r) / CELL))
	var cx1 := int(floor((pos.x + r) / CELL))
	var cy0 := int(floor((pos.y - r) / CELL))
	var cy1 := int(floor((pos.y + r) / CELL))
	for cx in range(cx0, cx1 + 1):
		for cy in range(cy0, cy1 + 1):
			var k := Vector2i(cx, cy)
			if grid.has(k):
				out.append_array(grid[k])
	return out


func nearest_enemy(pos: Vector2, max_range: float) -> Node2D:
	return _nearest(pos, max_range, {})


func nearest_enemy_excluding(pos: Vector2, max_range: float, exclude: Dictionary) -> Node2D:
	return _nearest(pos, max_range, exclude)


## 近邻查询：范围小走空间哈希格子，范围大到格子数超过敌人数就直接线性扫，两头都不吃亏。
func _nearest(pos: Vector2, max_range: float, exclude: Dictionary) -> Node2D:
	var cr := int(ceil(max_range / CELL)) + 1
	if cr * cr > enemies.size():
		return _nearest_linear(pos, max_range, exclude)
	var best: Node2D = null
	var best_d := max_range * max_range
	var cx := int(floor(pos.x / CELL))
	var cy := int(floor(pos.y / CELL))
	for dx in range(-cr, cr + 1):
		for dy in range(-cr, cr + 1):
			var k := Vector2i(cx + dx, cy + dy)
			if not grid.has(k):
				continue
			for e in grid[k]:
				if not is_instance_valid(e) or bool(e.get("dead")) or exclude.has(e.get_instance_id()):
					continue
				var d: float = pos.distance_squared_to(e.position)
				if d < best_d:
					best_d = d
					best = e
	return best


func _nearest_linear(pos: Vector2, max_range: float, exclude: Dictionary) -> Node2D:
	var best: Node2D = null
	var best_d := max_range * max_range
	for e in enemies:
		if not is_instance_valid(e) or bool(e.get("dead")) or exclude.has(e.get_instance_id()):
			continue
		var d: float = pos.distance_squared_to(e.position)
		if d < best_d:
			best_d = d
			best = e
	return best


func nearest_enemies(pos: Vector2, max_range: float, count: int) -> Array:
	var cand: Array = []
	var max_d := max_range * max_range
	var cr := int(ceil(max_range / CELL)) + 1
	var cx := int(floor(pos.x / CELL))
	var cy := int(floor(pos.y / CELL))
	if cr * cr > enemies.size():
		for e in enemies:
			if not is_instance_valid(e) or bool(e.get("dead")):
				continue
			var d0: float = pos.distance_squared_to(e.position)
			if d0 <= max_d:
				cand.append([d0, e])
	else:
		for dx in range(-cr, cr + 1):
			for dy in range(-cr, cr + 1):
				var k := Vector2i(cx + dx, cy + dy)
				if not grid.has(k):
					continue
				for e in grid[k]:
					if not is_instance_valid(e) or bool(e.get("dead")):
						continue
					var d: float = pos.distance_squared_to(e.position)
					if d <= max_d:
						cand.append([d, e])
	cand.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	var out: Array = []
	for i in mini(count, cand.size()):
		out.append(cand[i][1])
	return out


# ------------------------------------------------------------------ 伤害
func damage_enemy(e: Node2D, amount: float, from_pos: Vector2, knock_force: float = 0.0) -> void:
	if not is_instance_valid(e) or bool(e.get("dead")):
		return
	var dmg := amount
	if elapsed < float(e.get_meta("mark_until", 0.0)):
		dmg *= 1.15
	var crit := false
	if rng.randf() < player.crit:
		dmg *= player.crit_mult
		crit = true
	e.take_damage(dmg, from_pos, knock_force, crit)
	if crit:
		shake = maxf(shake, 2.0)
		_hitstop(70)


# 打击停顿：命中瞬间把时间几乎冻住几十毫秒，是"打到了"最直接的体感来源。
# 用真实时钟计时，并且同时只允许一个停顿，避免群怪暴击把画面冻死。
func _hitstop(ms: int) -> void:
	if _stop_until > 0 or state != "playing":
		return
	_stop_until = Time.get_ticks_msec() + ms
	Engine.time_scale = 0.05


func _tick_hitstop() -> void:
	if _stop_until > 0 and Time.get_ticks_msec() >= _stop_until:
		_stop_until = 0
		Engine.time_scale = _base_time_scale


# ------------------------------------------------ 游戏时钟延时事件
## SceneTreeTimer 踩的是真实时钟：升级暂停时照走（回调因 state 检查被整段丢掉）、
## hitstop 期间被 time_scale 拖慢。统一走 elapsed，暂停自然冻结。
func defer_game(seconds: float, fn: Callable) -> void:
	_deferred.append({"t": elapsed + seconds, "fn": fn})


func _tick_deferred() -> void:
	if _deferred.is_empty():
		return
	var still: Array = []
	for d in _deferred:
		if elapsed >= float(d["t"]):
			(d["fn"] as Callable).call()
		else:
			still.append(d)
	_deferred = still


func spawn_damage_text(pos: Vector2, amount: float, crit: bool) -> void:
	if text_budget <= 0:
		return
	text_budget -= 1
	var t := FXText.new()
	fx_root.add_child(t)
	var col := Color(0.95, 0.88, 0.70) if not crit else Color(1.0, 0.80, 0.34)
	var size := 17 if not crit else 23
	t.setup(pos, str(int(round(amount))), col, size, 42.0 if crit else 32.0)


func spawn_spark(pos: Vector2, color: Color, scale: float = 1.0) -> void:
	var s := FXSpark.new()
	fx_root.add_child(s)
	s.setup(pos, color, scale)


func spawn_slash(pos: Vector2, angle: float, radius: float, arc: float, damage: float, knock: float) -> void:
	var fx := FXSlash.new()
	fx_root.add_child(fx)
	fx.setup(pos, angle, radius, arc, Color("f0e2bf"))
	var near: Array = neighbors(pos, radius + 40.0)
	for e in near:
		if not is_instance_valid(e) or bool(e.get("dead")):
			continue
		var to_e: Vector2 = e.position - pos
		var d := to_e.length()
		if d > radius + float(e.get("radius")):
			continue
		var diff := absf(wrapf(to_e.angle() - angle, -PI, PI))
		if diff <= arc * 0.5 + 0.18:
			damage_enemy(e, damage, pos, knock)


func spawn_nova(pos: Vector2, damage: float, radius: float, speed: float, color: Color) -> void:
	var fx := FXNova.new()
	fx_root.add_child(fx)
	fx.setup(self, pos, damage, radius, speed, color)
	shake = maxf(shake, 4.0)


func spawn_zone(pos: Vector2, damage: float, radius: float, duration: float, tick: float, color: Color = Color("9cc4bd")) -> void:
	var fx := FXZone.new()
	fx_root.add_child(fx)
	fx.setup(self, pos, damage, radius, duration, tick, color)


func spawn_chain(from_pos: Vector2, damage: float, chains: int, chain_range: float) -> void:
	var first := nearest_enemy(from_pos, chain_range)
	if first == null:
		return
	# 妖姬「雷音递进」：每多跳一个目标，该跳伤害递增；其他角色 chain_ramp 为 0
	var ramp := float(player.get("chain_ramp"))
	var points: Array = []
	var visited: Dictionary = {}
	var current: Node2D = first
	var anchor := from_pos
	for i in chains:
		if current == null or not is_instance_valid(current):
			break
		visited[current.get_instance_id()] = true
		points.append(current.position)
		damage_enemy(current, damage * (1.0 + ramp * float(i)), anchor, 30.0)
		anchor = current.position
		current = nearest_enemy_excluding(anchor, chain_range, visited)
	var fx := FXChain.new()
	fx_root.add_child(fx)
	var tint := Color("b7c6e6")
	if ramp > 0.0:
		tint = Color(player.hero.get("color", Color("b7c6e6")) as Color).lightened(0.34)
	fx.setup(from_pos, points, tint)


func spawn_projectile(cfg: Dictionary) -> void:
	var p := Projectile.new()
	fx_root.add_child(p)
	p.setup(cfg, player)


func spawn_pickup(kind: String, pos: Vector2, value: int) -> void:
	if pickups.size() >= MAX_PICKUPS:
		return
	var p := Pickup.new()
	add_child(p)
	p.setup(self, kind, pos, value)
	pickups.append(p)


func collect_pickup(p: Pickup) -> void:
	if p.kind == "gem":
		gain_xp(float(p.value))
		Sfx.play("pickup", -14.0, 1.0 + minf(0.5, float(p.value) * 0.04), 0.05)
	else:
		var g := int(round(float(p.value) * player.gold_mult))
		gold_earned += g
		Sfx.play("coin", -9.0, 1.0, 0.08)


# ------------------------------------------------------------------ 敌人死亡
func on_enemy_died(e: Enemy) -> void:
	kills += 1
	var pos := e.position
	spawn_spark(pos + Vector2(0, -18), Color(0.85, 0.78, 0.66), 1.0 if not e.is_boss else 3.0)
	if e.is_boss:
		shake = 18.0
		Sfx.play("explode", -2.0, 0.7, 0.02)
		for i in 16:
			var ang := rng.randf() * TAU
			spawn_pickup("gem", pos + Vector2(cos(ang), sin(ang)) * rng.randf_range(20, 120), 6)
		for i in 6:
			spawn_pickup("coin", pos + Vector2(rng.randf_range(-70, 70), rng.randf_range(-50, 50)), 5)
		boss_defeated = true
		boss = null
		_end_run(true)
		return
	elif e.is_elite:
		Sfx.play("explode", -8.0, 1.0, 0.05)
		shake = maxf(shake, 5.0)
		spawn_pickup("gem", pos, int(maxf(1.0, e.xp * 0.6)))
		for i in 3:
			spawn_pickup("coin", pos + Vector2(rng.randf_range(-30, 30), rng.randf_range(-24, 24)), 3)
	else:
		if rng.randf() < 0.35:
			Sfx.play("death", -18.0, 1.1, 0.15)

	spawn_pickup("gem", pos, int(maxf(1.0, e.xp)))
	if rng.randf() < e.gold_chance:
		spawn_pickup("coin", pos + Vector2(rng.randf_range(-12, 12), rng.randf_range(-10, 10)), 2)
	if e.is_elite and GameData.relic_equipped("greedeye"):
		for i in 3:
			spawn_pickup("gem", pos + Vector2(rng.randf_range(-46, 46), rng.randf_range(-38, 38)), 3)
	if _u("flame_core") and rng.randf() < _flame_rate():
		var fp := _flame_params()
		spawn_nova(pos, float(fp["blast_dmg"]) * player.damage_mult, float(fp["blast_rad"]) * player.area_mult, 560.0, Color("e0874a"))
		if bool(fp["blast_pool"]) and rng.randf() < 0.4:
			_flame_pool(pos, float(fp["blast_pool_rad"]) * player.area_mult, float(fp["blast_pool_dur"]), float(fp["pool_dmg"]))
	if _u("holy_mercy") and rng.randf() < 0.15:
		player.heal(2.0)
	if _u("soul_core"):
		_harvest(pos)
	if _u("soul_tide"):
		gear_tide_n += 1
		if gear_tide_n >= 12:
			gear_tide_n = 0
			_soul_tide()
	hud.set_kills(kills)


# ------------------------------------------------------------- 遗物 / 技能树运行时
func _u(nid: String) -> bool:
	return GameData.node_unlocked(nid)


func _stamp(e: Node2D, ms: int) -> void:
	# 挂在 elapsed（游戏时钟）上：升级/暂停期间印记不流逝
	if is_instance_valid(e):
		e.set_meta("mark_until", elapsed + float(ms) / 1000.0)


func _update_gear(delta: float) -> void:
	# 不灭余烬：定时自动新星
	if GameData.relic_equipped("ember"):
		gear_ember_t -= delta
		if gear_ember_t <= 0.0:
			gear_ember_t = 45.0
			spawn_nova(player.position, 30.0 * player.damage_mult, 165.0 * player.area_mult, 620.0, Color("e08a4e"))
			spawn_spark(player.position, Color("f0a05a"), 1.6)
	# 钟摆护符：定时无敌
	if GameData.relic_equipped("pendulum"):
		gear_pend_t -= delta
		if gear_pend_t <= 0.0:
			gear_pend_t = 60.0
			player.iframes = maxf(player.iframes, 3.0)
			spawn_nova(player.position, 0.0, 96.0, 520.0, Color("8fa6c8"))
			hud.toast("钟摆护符：3 秒无敌")

	if _u("holy_core"):
		_geometry_holy(delta)
	if _u("flame_core"):
		_geometry_flame(delta)
	# 陨火：定时砸敌群最密处
	if _u("flame_meteor"):
		gear_meteor_t -= delta
		if gear_meteor_t <= 0.0:
			gear_meteor_t = 8.0
			var at := _densest_point(player.position)
			spawn_spark(at, Color("ffcf8a"), 2.4)
			spawn_nova(at, 70.0 * player.damage_mult, 150.0 * player.area_mult, 520.0, Color("f0905a"))
			_flame_pool(at, 78.0 * player.area_mult, 2.2, 12.0)
			shake = maxf(shake, 4.5)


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
	gear_holy_t -= delta
	if gear_holy_t > 0.0:
		return
	var p := _holy_params()
	gear_holy_t = float(p["interval"])
	if _u("holy_watch") and player.hp < player.max_hp * 0.35:
		gear_holy_t *= 0.5
	var dmg := 46.0 * float(p["dmg"]) * player.damage_mult
	var rad := 64.0 * float(p["area"]) * player.area_mult
	var anchor: Node2D = nearest_enemy(player.position, 680.0)
	var last: Vector2 = anchor.position if anchor != null else player.position
	for i in int(p["cols"]):
		var center := _densest_point(last)
		_strike_beam(center, rad, dmg)
		last = center + Vector2(rng.randf_range(-150, 150), rng.randf_range(-150, 150))
	Sfx.play("explode", -12.0, 1.35, 0.06)


func _densest_point(seed_pos: Vector2) -> Vector2:
	var best := seed_pos
	var best_score := -1.0
	var cands := neighbors(seed_pos, 230.0)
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
		for o in neighbors(c.position, 110.0):
			if is_instance_valid(o):
				score += 1.0
		if score > best_score:
			best_score = score
			best = c.position
	return best


func _strike_beam(center: Vector2, rad: float, dmg: float) -> void:
	var b := FXBeam.new()
	fx_root.add_child(b)
	b.setup(center, rad, Color("f3dfa8"))
	spawn_spark(center, Color("f7ecc0"), 1.8)
	shake = maxf(shake, 3.0)
	var knock := 180.0 if _u("holy_scorch") else 90.0
	var condemn := 1.45 if _u("holy_condemn") else 1.0
	for e in neighbors(center, rad + 60.0):
		if not is_instance_valid(e) or e.dead:
			continue
		if e.position.distance_to(center) <= rad + e.radius:
			var d := dmg
			if condemn > 1.0 and (e.is_elite or e.is_boss):
				d *= condemn
			damage_enemy(e, d, center, knock)
			if _u("holy_scorch") and is_instance_valid(e) and not e.dead:
				_stamp(e, 3000)
	if _u("holy_emberpool"):
		_spawn_holy_pool(center)
	if _u("holy_doom"):
		_doom_after(center, rad, dmg)
	if _u("holy_grace"):
		player.heal(3.0)


func _spawn_holy_pool(center: Vector2) -> void:
	holy_pools = _live_pools(holy_pools)
	if holy_pools.size() >= (6 if _u("holy_eternal") else 3):
		return
	var radius := 62.0 * (1.5 if _u("holy_spread") else 1.0) * player.area_mult
	var dur := 2.0 + (1.0 if _u("holy_spread") else 0.0) + (1.0 if _u("holy_eternal") else 0.0)
	var pdmg := 10.0 * (1.6 if _u("holy_eternal") else 1.0) * player.damage_mult
	var fx := FXZone.new()
	fx_root.add_child(fx)
	fx.setup(self, center, pdmg, radius, dur, 0.45, Color("e8c07a"))
	holy_pools.append(fx)


func _live_pools(list: Array) -> Array:
	var out: Array = []
	for z in list:
		if is_instance_valid(z):
			out.append(z)
	return out


func _doom_after(center: Vector2, rad: float, dmg: float) -> void:
	defer_game(0.35, func():
		spawn_nova(center, dmg * 0.6, rad * 0.9, 620.0, Color("f0d79a"))
		shake = maxf(shake, 2.5)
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
	var rad := float(p["rad"]) * player.area_mult
	if aura_node == null or not is_instance_valid(aura_node):
		aura_node = FXAura.new()
		add_child(aura_node)
		aura_node.setup(player, rad, Color("d98055"))
	else:
		aura_node.set_radius(rad)
	gear_flame_t -= delta
	if gear_flame_t <= 0.0:
		gear_flame_t = 0.30
		var dmg := float(p["dmg"]) * player.damage_mult
		for e in neighbors(player.position, rad + 44.0):
			if not is_instance_valid(e) or e.dead:
				continue
			if e.position.distance_to(player.position) <= rad + e.radius:
				damage_enemy(e, dmg, player.position, 12.0)
				if bool(p["slow"]) and is_instance_valid(e):
					e.move_mult = minf(e.move_mult, 0.75)
	if bool(p["ult"]):
		gear_flame_ult_t -= delta
		if gear_flame_ult_t <= 0.0:
			gear_flame_ult_t = float(p["ult_interval"])
			for i in int(p["rings"]):
				_flame_ring(i)
			if bool(p["ult_pool"]):
				_flame_pool(player.position, float(p["pool_rad"]) * player.area_mult, float(p["pool_dur"]), float(p["pool_dmg"]))


func _flame_ring(i: int) -> void:
	if i <= 0:
		spawn_nova(player.position, 22.0 * player.damage_mult, 175.0 * player.area_mult, 660.0, Color("e0864a"))
		return
	defer_game(0.18 * float(i), func():
		if player != null and is_instance_valid(player):
			spawn_nova(player.position, 22.0 * player.damage_mult, 175.0 * player.area_mult, 660.0, Color("e0864a"))
	)


func _flame_pool(pos: Vector2, rad: float, dur: float, dmg: float) -> void:
	flame_pools = _live_pools(flame_pools)
	if flame_pools.size() >= 6:
		return
	var fx := FXZone.new()
	fx_root.add_child(fx)
	fx.setup(self, pos, dmg * player.damage_mult, rad, dur, 0.45, Color("e0a05a"))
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
	gear_soul_n += 1
	var p := _soul_params()
	if gear_soul_n < int(p["need"]):
		return
	gear_soul_n = 0
	_fire_soul(int(p["count"]), 0)
	var heal := float(p["heal"]) + float(p["pct"]) * player.max_hp
	if heal > 0.0:
		player.heal(heal)
	if bool(p["gem"]):
		spawn_pickup("gem", pos, 2)
		if _u("soul_leech"):
			spawn_pickup("gem", pos + Vector2(0, -16), 2)
	Sfx.play("shoot", -10.0, 0.72, 0.05)


func _fire_soul(count: int, depth: int) -> void:
	var p := _soul_params()
	var tgt: Node2D = nearest_enemy(player.position, 900.0)
	var base_dir := Vector2.RIGHT
	if tgt != null:
		base_dir = (tgt.position - player.position).normalized()
	for i in count:
		var dir := base_dir
		if count > 1:
			dir = base_dir.rotated((float(i) - (float(count) - 1.0) * 0.5) * 0.22)
		spawn_projectile({
			"pos": player.position + Vector2(0, -10),
			"dir": dir,
			"damage": float(p["dmg"]) * player.damage_mult,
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
	var tgt: Node2D = nearest_enemy(player.position, 900.0)
	var base := Vector2.RIGHT
	if tgt != null:
		base = (tgt.position - player.position).normalized()
	for i in 8:
		var dir := base.rotated(float(i) * TAU / 8.0)
		spawn_projectile({
			"pos": player.position,
			"dir": dir,
			"damage": float(p["dmg"]) * 0.55 * player.damage_mult,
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


func handle_projectile_hit(kind: String, e: Node2D, pos: Vector2, dmg: float, depth: int) -> void:
	if kind != "soul":
		return
	var p := _soul_params()
	if bool(p["split"]):
		var r := 70.0 * (1.5 if bool(p["echo"]) else 1.0) * player.area_mult
		var d := dmg * (0.6 * (1.4 if bool(p["echo"]) else 1.0))
		spawn_nova(pos, d, r, 520.0, Color("b18ad8"))
	if bool(p["mark"]) and is_instance_valid(e) and not bool(e.get("dead")):
		_stamp(e, 3000)
	if is_instance_valid(e) and bool(e.get("dead")):
		if bool(p["reap"]):
			gold_earned += 1
		if bool(p["death"]) and depth < 3 and rng.randf() < 0.25:
			_fire_soul(1, depth + 1)


# ------------------------------------------------------------------ 玩家事件
func on_player_hurt(amount: float) -> void:
	shake = maxf(shake, 6.0)
	_hitstop(55)
	if _u("flame_heart") and rng.randf() < 0.2:
		spawn_nova(player.position, 26.0 * player.damage_mult, 190.0 * player.area_mult, 640.0, Color("ef8f52"))
		spawn_spark(player.position, Color("ffd0a0"), 1.8)
	spawn_damage_text(player.position + Vector2(0, -40), amount, false)
	hud.flash_hurt()


func on_revive() -> void:
	shake = 14.0
	hud.show_banner("不屈", "你从死亡边缘爬了回来", 2.4)
	spawn_nova(player.position, player.max_hp * 0.4, 320.0, 700.0, Color("e8d493"))
	Sfx.play("revive", -2.0, 1.0, 0.02)


func _on_player_died() -> void:
	accept_input = false
	Sfx.play("death", -2.0, 0.8, 0.02)
	shake = 12.0
	_end_run(false)


# ------------------------------------------------------------------ 经验 / 升级
func gain_xp(v: float) -> void:
	xp += v
	while xp >= xp_need:
		xp -= xp_need
		level += 1
		xp_need = _xp_need_for(level)
		pending_levels += 1
	if pending_levels > 0 and state == "playing":
		_open_levelup()


func _xp_need_for(lv: int) -> float:
	return 8.0 + 6.0 * float(lv - 1) + 0.5 * pow(float(lv - 1), 1.7)


func _open_levelup() -> void:
	state = "levelup"
	current_cards = build_cards()
	Sfx.play("levelup", -4.0, 1.0, 0.02)
	if autoplay:
		_apply_card(rng.randi_range(0, maxi(0, current_cards.size() - 1)))
		pending_levels -= 1
		if pending_levels > 0:
			_open_levelup()
		else:
			state = "playing"
		return
	get_tree().paused = true
	levelup.open(current_cards, level)


func _on_card_picked(index: int) -> void:
	if state != "levelup":
		return
	if index >= 0 and index < current_cards.size():
		_apply_card(index)
	pending_levels -= 1
	if pending_levels > 0:
		current_cards = build_cards()
		Sfx.play("levelup", -6.0, 1.05, 0.02)
		levelup.open(current_cards, level)
	else:
		levelup.close()
		get_tree().paused = false
		state = "playing"
	accept_input = true
	hud.set_weapons(_weapon_hud())
	hud.set_passives(player.passives)


func _apply_card(index: int) -> void:
	var c: Dictionary = current_cards[index]
	match String(c["type"]):
		"weapon_new":
			player.add_weapon(String(c["id"]))
			hud.toast("获得新武器：%s" % c["title"])
		"weapon_up":
			player.upgrade_weapon(String(c["id"]))
		"passive":
			player.add_passive(String(c["id"]))
		"heal":
			player.heal(player.max_hp * 0.3)
		"gold":
			gold_earned += 20
	hud.set_hp(player.hp, player.max_hp)
	hud.set_xp(xp, xp_need, level)
	hud.set_stats(elapsed, run_time, kills, gold_earned)
	hud.set_weapons(_weapon_hud())
	hud.set_passives(player.passives)


func build_cards() -> Array:
	var pool: Array = []
	for wid in GameContent.WEAPONS.keys():
		wid = String(wid)
		var lv := player.weapon_level(wid)
		if lv > 0 and lv < GameContent.weapon_level_cap():
			pool.append({"type": "weapon_up", "id": wid, "w": 2.3})
		elif lv == 0 and player.weapon_order.size() < GameContent.WEAPON_SLOTS:
			pool.append({"type": "weapon_new", "id": wid, "w": 1.95})
	for pid in GameContent.PASSIVES.keys():
		pid = String(pid)
		var lvp := int(player.passives.get(pid, 0))
		if lvp < int(GameContent.PASSIVES[pid]["max"]):
			pool.append({"type": "passive", "id": pid, "w": 1.35})

	var cards: Array = []
	var used: Dictionary = {}
	while cards.size() < 3 and pool.size() > 0:
		var total := 0.0
		for o in pool:
			total += float(o["w"])
		var r := rng.randf() * total
		var pick = pool[0]
		for o in pool:
			r -= float(o["w"])
			if r <= 0.0:
				pick = o
				break
		var key := "%s_%s" % [pick["type"], pick["id"]]
		if used.has(key):
			pool.erase(pick)
			continue
		used[key] = true
		cards.append(_make_card(pick["type"], String(pick["id"])))
		pool.erase(pick)

	while cards.size() < 3:
		var extra := "heal" if cards.size() % 2 == 0 else "gold"
		cards.append(_make_card(extra, extra))
	return cards


func _make_card(type: String, id: String) -> Dictionary:
	match type:
		"weapon_new":
			var w: Dictionary = GameContent.WEAPONS[id]
			return {
				"type": type, "id": id, "glyph": w["glyph"], "color": w["color"],
				"title": String(w["name"]), "subtitle": "新武器", "desc": String(w["desc"]),
				"detail": _weapon_detail(id, 1),
			}
		"weapon_up":
			var w2: Dictionary = GameContent.WEAPONS[id]
			var lv := player.weapon_level(id)
			return {
				"type": type, "id": id, "glyph": w2["glyph"], "color": w2["color"],
				"title": String(w2["name"]), "subtitle": "等级 %d → %d" % [lv, lv + 1],
				"desc": String(w2["desc"]), "detail": _weapon_diff(id, lv, lv + 1),
			}
		"passive":
			var p: Dictionary = GameContent.PASSIVES[id]
			var lv2 := int(player.passives.get(id, 0))
			return {
				"type": type, "id": id, "glyph": p["glyph"], "color": p["color"],
				"title": "被动 · %s" % p["name"], "subtitle": "等级 %d → %d" % [lv2, lv2 + 1],
				"desc": String(p["desc"]), "detail": "上限 %d 级" % int(p["max"]),
			}
		"heal":
			return {
				"type": "heal", "id": "heal", "glyph": "血", "color": Color("c07a72"),
				"title": "圣疗药水", "subtitle": "恢复", "desc": "立刻回复 30% 生命上限。",
				"detail": "+%d HP" % int(player.max_hp * 0.3),
			}
		_:
			return {
				"type": "gold", "id": "gold", "glyph": "魂", "color": Color("c8a24a"),
				"title": "一小袋魂晶", "subtitle": "收获", "desc": "立刻获得 20 枚魂晶。",
				"detail": "+20 魂晶",
			}


func _weapon_detail(id: String, lv: int) -> String:
	var s := GameContent.weapon_stats(id, lv)
	var parts: Array = []
	parts.append("伤害 %s" % GameContent.shorten(float(s["damage"])))
	if s.has("cooldown") and float(s["cooldown"]) > 0.0:
		parts.append("冷却 %ss" % GameContent.shorten(float(s["cooldown"])))
	if s.has("count"):
		parts.append("数量 %d" % int(s["count"]))
	if s.has("range"):
		parts.append("范围 %s" % GameContent.shorten(float(s["range"])))
	if s.has("chains"):
		parts.append("跳数 %d" % int(s["chains"]))
	return "｜".join(parts)


func _weapon_diff(id: String, from_lv: int, to_lv: int) -> String:
	var a := GameContent.weapon_stats(id, from_lv)
	var b := GameContent.weapon_stats(id, to_lv)
	var parts: Array = []
	if absf(float(a["damage"]) - float(b["damage"])) > 0.4:
		parts.append("伤害 %s→%s" % [GameContent.shorten(float(a["damage"])), GameContent.shorten(float(b["damage"]))])
	for k in ["count", "pierce", "chains"]:
		if a.has(k) and b.has(k) and int(a[k]) != int(b[k]):
			parts.append("%s %d→%d" % ["数量" if k == "count" else ("穿透" if k == "pierce" else "跳数"), int(a[k]), int(b[k])])
	if a.has("cooldown") and float(a["cooldown"]) > 0.0 and absf(float(a["cooldown"]) - float(b["cooldown"])) > 0.005:
		parts.append("冷却 %ss→%ss" % [GameContent.shorten(float(a["cooldown"])), GameContent.shorten(float(b["cooldown"]))])
	if a.has("range") and absf(float(a["range"]) - float(b["range"])) > 0.4:
		parts.append("范围 %s→%s" % [GameContent.shorten(float(a["range"])), GameContent.shorten(float(b["range"]))])
	if parts.is_empty():
		parts.append("数值提升")
	return "｜".join(parts)


func _weapon_hud() -> Array:
	var out: Array = []
	for wid in player.weapon_order:
		var w: Dictionary = GameContent.WEAPONS[wid]
		out.append({"glyph": w["glyph"], "color": w["color"], "level": player.weapon_level(String(wid))})
	return out


# ------------------------------------------------------------------ 暂停 / 结算
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_game"):
		if state == "playing":
			toggle_pause(true)
			get_viewport().set_input_as_handled()
		elif state == "paused":
			toggle_pause(false)
			get_viewport().set_input_as_handled()


func toggle_pause(on: bool) -> void:
	if on:
		state = "paused"
		accept_input = false
		get_tree().paused = true
		pause_ui.open()
	else:
		state = "playing"
		accept_input = true
		get_tree().paused = false
		pause_ui.close()


func retreat() -> void:
	get_tree().paused = false
	_end_run(false, true)


func _end_run(win: bool, retreat_flag: bool = false) -> void:
	if _end_started:
		return
	_end_started = true
	state = "over"
	accept_input = false
	var parts: Array = []
	if player != null:
		for wid in player.weapon_order:
			parts.append("%s Lv.%d" % [String(GameContent.WEAPONS[wid]["name"]), player.weapon_level(wid)])
	var result := {
		"win": win, "retreat": retreat_flag, "time": elapsed, "kills": kills,
		"level": level, "gold": gold_earned, "hero": hero_id, "map": map_id,
		"loadout": " · ".join(parts),
	}
	GameData.record_result(result)
	if win:
		Sfx.play("win", -2.0, 1.0, 0.0)
		hud.show_banner("通关", "地牢暂时安静了", 3.0)
	GameData.last_result = result
	await get_tree().create_timer(1.6 if win else 1.25).timeout
	get_tree().change_scene_to_file("res://scenes/result.tscn")


# ------------------------------------------------------------------ 自动测试
func _autoplay_tick(delta: float) -> void:
	_log_timer += delta
	if _log_timer >= 10.0:
		_log_timer = 0.0
		print("[SIM] t=%.0f lv=%d kills=%d hp=%.0f/%.0f enemies=%d weapons=%d gold=%d recycled=%d fps=%d" % [
			elapsed, level, kills, player.hp, player.max_hp, enemies.size(), player.weapon_order.size(), gold_earned, recycled, Engine.get_frames_per_second()
		])
	if player == null or not player.alive:
		return


func autopilot_dir() -> Vector2:
	var nearest: Node2D = nearest_enemy(player.position, 6000.0)
	if nearest == null:
		return Vector2.ZERO
	var to_e: Vector2 = nearest.position - player.position
	var dist := to_e.length()
	if dist > 150.0:
		return to_e / maxf(dist, 0.001)
	# 贴脸时绕圈，选怪少的一侧
	var perp := Vector2(-to_e.y, to_e.x) / maxf(dist, 0.001)
	var left := 0
	var right := 0
	for e in neighbors(player.position, 170.0):
		if not is_instance_valid(e):
			continue
		var s: float = (e.position - player.position).dot(perp)
		if s > 0.0:
			left += 1
		else:
			right += 1
	return perp * (1.0 if left <= right else -1.0)
