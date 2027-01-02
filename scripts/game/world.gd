class_name GameWorld
extends Node2D

## 一局游戏的全部逻辑：地图、刷怪导演、伤害结算、升级、结算。

const CELL := 80.0
const MAX_ENEMIES := 110      # 普通敌人同屏上限：v0.20.2 从 150 下调（性能取舍，配合远敌回收场面上依旧够密）；精英与 BOSS 不受限
const MAX_PICKUPS := 120      # 掉落上限：满员后新掉落并入最近的同类（不丢奖励）。120 而不是更多：每个都是 节点+画布项+每帧 _process
const MAX_PROJECTILES := 120  # 在场弹道上限：主要弹道（玩家武器/星盘）不受限，衍生的（回响/分裂）满了就舍弃
# 同屏特效节点软上限：超了以后非关键特效（碎屑/火花/环）跳过生成。数值由画质分档驱动（见 _set_quality）
const FX_MAX_TIERS := [240, 150, 90, 50]

var hero_id := "knight"
var max_enemies := MAX_ENEMIES   # 普通敌人上限（--cap=N 可临时改，验收用）
var map_id := "dungeon"
var map_data: Dictionary = {}

var player: Player
var camera: Camera2D
var hud: HUD
var levelup: LevelUpOverlay
var pause_ui: PauseOverlay
var touch_controls: TouchControls
var bg_layer: CanvasLayer
var bg_rect: TextureRect
var bg_fallback: ColorRect
var bg_tint: ColorRect
var vig_rect: ColorRect         # 暗角层（带 shader）：降档时整体隐藏，省一层全屏片元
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
var elite_timer := 60.0
var spawn_timer := 0.9
# ---- 无尽模式：波次推进、地牢轮转、波次事件
var endless := false
var wave := 1
var _stage_idx := -1
var _start_wave := 1
var _cap_override := -1

var hp_mult := 1.0
var speed_mult := 1.0
var spawn_interval := 1.15
var shake := 0.0
var state := "playing"
var accept_input := true
var _end_started := false

var text_budget := 10
var text_timer := 0.0
var shard_budget := 16   # 每 0.1 秒最多溅多少次碎屑：群怪里命中数上百，不设预算会刷爆
var _slash_flip := 1.0   # 刀光挥击方向，左右交替
var _base_time_scale := 1.0
var _stop_until := 0
var _deferred: Array = []   # 游戏时钟延时事件：暂停/选卡时不流逝（替代 create_timer）
var autoplay := false
var godmode := false
var _hud_gear_dirty := true   # 武器/被动/主动栏有变化时置位，_process 里按需重建
# ---- 自适应画质：按实测帧率分档降/升特效负载（弱机保帧率、强机满特效）
var _q_tier := 0              # 0 满档 / 1 降档 / 2 再降
var _q_fx_base := 1.0         # 本局起始 fx_scale（触屏设备开局自带 0.55）
var _q_t0 := 0                # 真实时钟采样窗口起点
var _q_frames := 0
var _q_low_t := 0.0           # 低帧已持续秒数（连续 2s <48fps 降一档）
var _q_high_t := 0.0          # 高帧已持续秒数（连续 6s >57fps 升回一档）
var fx_max_nodes := 240       # 特效软上限（随档位）
var _fx_size_mult := 1.0      # 大特效的视觉尺寸系数（只缩观感，不动伤害判定半径）
var _show_fps := false
var _fps_timer := 0.0
# ---- 敌人动作 LOD：屏外怪不更新纸偶动画，T2 档全场动画 30Hz（逻辑移动/攻击不受影响）
var _vis_rect := Rect2(-4000, -4000, 8000, 8000)   # 可视区（世界坐标，含边距），enemy._animate 每帧查
var _pose_step := 1                                 # 1=60Hz；画质 T2 时=2（隔帧更新 pose，delta 累积不丢时长）
# ---- --prof：逐段物理帧耗时统计（验收/性能定位用；见 _physics_process 里的采样）
var _prof := false
var _prof_acc := {"cleanup": 0.0, "grid": 0.0, "tick": 0.0, "separate": 0.0, "recycle": 0.0, "slow": 0.0, "frame": 0.0, "proc": 0.0, "gear": 0.0}
var _prof_frames := 0
var _prof_frames_p := 0
var recycled := 0   # 本次已远敌回收的只数（[SIM] 里可见回收是否在工作）
var say_cd := 0.0   # 台词气泡冷却：低血/满跳触发共用，避免刷屏
# ---- 主动技能（保命，Q/E 释放，每局次数有限）
var active_charges: Array = [0, 0]
var active_cd := 0.0
var _slow_t := 0.0        # 时之禁锢：全场减速剩余时间
var _slow_mult := 1.0
var _test_actives := false
var _test_weapons := ""      # --weapons=a,b：开局强制换成这套装备（验收 / 平衡采样用）
var _test_wlv := 0           # --wlv=N：强制装备的等级（默认 1）
var _test_passives: Array = []   # --passives=a,b：开局点亮的通用被动（1 级）
var no_levelup := false      # --nolevelup：经验照收但不弹卡，纯看某套装备的表现
var _test_stand := false     # --stand：自动打怪时原地不动，让怪围上来（看近身武器用）
# ---- 职业专属机制线的计时器（对应技能点亮后才开始 tick）
var hs_aegis_t := 10.0
var hs_stomp_t := 4.0
var hs_roll_t := 6.0
var hs_candle_t := 5.0
var hs_thunder_t := 6.0
var hs_field_t := 0.0
var _autoplay_timer := 0.0
var _log_timer := 0.0
var _sim_quit_at := 0.0

# ---- 遗物计时（三派星盘运行时已拆至 star_tree.gd）
var gear_ember_t := 22.5   # 半充能进场：等满周期才首触的话，前期体感等于没带
var gear_pend_t := 30.0
var star: StarTree = null  # 星盘运行时，_ready 里随玩家一起创建


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	rng.randomize()
	hero_id = GameData.hero_id
	map_id = GameData.map_id
	map_data = GameContent.MAPS[map_id]
	autoplay = OS.get_cmdline_args().has("--autoplay")
	godmode = OS.get_cmdline_args().has("--godmode")
	_prof = OS.get_cmdline_args().has("--prof")
	_show_fps = OS.has_feature("web") or OS.get_cmdline_args().has("--showfps")
	_q_fx_base = GameData.fx_scale   # 触屏设备开局自带 0.55，档位在此基础上浮动
	_test_actives = OS.get_cmdline_args().has("--actives")
	no_levelup = OS.get_cmdline_args().has("--nolevelup")
	# 自动验收参数：--hero=xxx 指定角色，--speed=3 加速，--simsec=300 到点退出
	for a in OS.get_cmdline_args():
		if a.begins_with("--hero="):
			hero_id = a.split("=")[1]
		elif a.begins_with("--speed="):
			Engine.time_scale = maxf(0.5, float(a.split("=")[1]))
		elif a.begins_with("--simsec="):
			_sim_quit_at = float(a.split("=")[1])
		elif a.begins_with("--activepick="):
			# 测试用：临时改本局携带的主动技能（不写存档）
			GameData.active_picks = Array(a.split("=")[1].split(","))
		elif a.begins_with("--weapons="):
			_test_weapons = a.split("=")[1]
		elif a.begins_with("--wlv="):
			_test_wlv = int(a.split("=")[1])
		elif a == "--stand":
			_test_stand = true
		elif a.begins_with("--cap="):
			_cap_override = maxi(0, int(a.split("=")[1]))
			max_enemies = _cap_override
		elif a.begins_with("--passives="):
			for x in a.split("=")[1].split(","):
				_test_passives.append(String(x))
		elif a.begins_with("--startwave="):
			_start_wave = maxi(1, int(a.split("=")[1]))

	endless = GameData.mode == "endless" or OS.get_cmdline_args().has("--endless")
	if endless:
		wave = maxi(1, _start_wave)
		elapsed = float(wave - 1) * GameContent.ENDLESS_WAVE_TIME
		map_id = GameContent.endless_map_id(wave)
		map_data = GameContent.MAPS[map_id]
		_stage_idx = GameContent.endless_stage(wave)

	_build_background()
	_build_player()
	if _test_weapons != "":
		var loadout: Array = []
		for x in _test_weapons.split(","):
			if GameContent.WEAPONS.has(x):
				loadout.append(String(x))
		player.set_loadout(loadout, maxi(1, _test_wlv))
	for pid in _test_passives:
		if GameContent.PASSIVES.has(pid):
			player.passives[pid] = int(player.passives.get(pid, 0)) + 1
	player.recalc()
	star = StarTree.new(self)
	_init_actives()
	_build_camera()
	_build_ui()
	Sfx.start_music()
	accept_input = true
	_base_time_scale = Engine.time_scale
	hud.show_banner(String(map_data["name"]), String(map_data["desc"]), 3.4)
	# 开场词：角色的第一句台词
	var open_line := String(GameContent.HEROES[hero_id].get("open_line", ""))
	if open_line != "":
		hero_say(open_line, true)
	# 收藏家之手：开局白送一级
	if GameData.relic_equipped("collector"):
		call_deferred("_grant_collector")
	# --skillall=1：点亮本职业全部专属技能（验收/平衡测试用）
	if OS.get_cmdline_args().has("--skillall=1"):
		for sd in GameContent.HERO_SKILLS.get(hero_id, []):
			player.skills[String(sd["id"])] = 1
		player.recalc()
	# 测试用 --startwave=N：直接从第 N 波开打（若该波是事件波，立刻触发精英/BOSS 波）
	if endless and _start_wave > 1:
		_update_difficulty()
		_on_wave_start(wave)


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

	bg_tint = ColorRect.new()
	bg_tint.color = map_data["overlay"]
	bg_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg_tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg_layer.add_child(bg_tint)

	var vig := ColorRect.new()
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vig_rect = vig
	var shader_path := "res://assets/shaders/vignette.gdshader"
	if ResourceLoader.exists(shader_path):
		var mat := ShaderMaterial.new()
		mat.shader = load(shader_path)
		vig.material = mat
	vig.color = Color(0, 0, 0, 0) if vig.material != null else Color(0.02, 0.01, 0.02, 0.35)
	bg_layer.add_child(vig)


func _build_player() -> void:
	player = Player.new()
	# 世界根节点是 ALWAYS（暂停键/选卡界面要响应），战斗实体必须显式 PAUSABLE，
	# 否则暂停/三选一时英雄照样能跑、武器照样开火、弹道照飞、宝石照捡——只有敌人停住
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(player)
	player.setup(self, hero_id)
	player.died.connect(_on_player_died)
	player.position = Vector2.ZERO
	fx_root = Node2D.new()
	fx_root.z_index = 18
	fx_root.process_mode = Node.PROCESS_MODE_PAUSABLE   # 弹道/特效随树冻结：暂停时弹在半空、领域不跳伤
	add_child(fx_root)


func _build_camera() -> void:
	camera = Camera2D.new()
	camera.position = Vector2.ZERO
	camera.zoom = Vector2(1, 1)
	camera.process_mode = Node.PROCESS_MODE_PAUSABLE   # 挂在相机下的尘埃粒子随树冻结
	add_child(camera)
	camera.make_current()

	dust = CPUParticles2D.new()
	dust.amount = maxi(1, int(18.0 * GameData.fx_scale))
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

	# 虚拟摇杆垫在最底层（后加的 HUD 按钮优先收输入，摇杆吃剩余的全部触摸）
	touch_controls = TouchControls.new()
	ui_layer.add_child(touch_controls)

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
	hud.set_passives(player.passive_chips())
	hud.set_active(_active_slots())
	hud.set_hp(player.hp, player.max_hp)
	hud.set_xp(xp, xp_need, level)
	hud.set_fps_visible(_show_fps)


# ------------------------------------------------------------------ 主循环
func _process(delta: float) -> void:
	var pw := Time.get_ticks_usec() if _prof else 0
	_sample_quality(delta)
	_tick_hitstop()
	if _sim_quit_at > 0.0 and elapsed >= _sim_quit_at:
		Engine.time_scale = 1.0
		get_tree().quit()
		return
	text_timer += delta
	if text_timer >= 0.1:
		text_timer = 0.0
		text_budget = maxi(1, int(10.0 * GameData.fx_scale))
		shard_budget = maxi(1, int(16.0 * GameData.fx_scale))
	_fps_timer += delta
	if _fps_timer >= 0.5:
		_fps_timer = 0.0
		hud.set_fps(Engine.get_frames_per_second(), _q_tier)
	say_cd = maxf(0.0, say_cd - delta)
	active_cd = maxf(0.0, active_cd - delta)

	if state != "playing":
		_update_camera(delta, true)
		return

	_update_hero_skills(delta)   # 专属技能计时跟对局走：暂停/选卡时不悄悄触发金身/重踏/落雷
	elapsed += delta
	_update_difficulty()
	if endless:
		_update_endless_wave()
	_update_spawner(delta)
	_update_camera(delta, false)
	_update_background()
	var pg := Time.get_ticks_usec() if _prof else 0
	_update_gear(delta)
	if _prof:
		_prof_acc["gear"] += Time.get_ticks_usec() - pg
	_tick_deferred()

	hud.set_hp(player.hp, player.max_hp)
	hud.set_xp(xp, xp_need, level)
	_hud_stats()
	# 武器/被动栏只在变化时重建（升级/选卡/放技能），不再每帧白造一遍字典数组
	if _hud_gear_dirty:
		_hud_gear_dirty = false
		hud.set_weapons(_weapon_hud())
		hud.set_passives(player.passive_chips())
		hud.set_active(_active_slots())
	if endless:
		var lb := _living_boss()
		if lb != null:
			hud.set_boss(lb.hp / maxf(lb.max_hp, 1.0), String(lb.data["name"]))
		else:
			hud.set_boss(-1.0, "")
	else:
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
		# 低血时把主动技能当保命用（真实玩家不会把圣盾/圣疗攒到死）
		if player.hp < player.max_hp * 0.42:
			if int(active_charges[0]) > 0:
				use_active(0)
			elif int(active_charges[1]) > 0:
				use_active(1)
	# --actives：开局依次把两个槽位的主动技能各放一次（验收用）
	if _test_actives and elapsed > 1.2:
		_test_actives = false
		active_cd = 0.0
		use_active(0)
		active_cd = 0.0
		use_active(1)
	if _prof:
		_prof_acc["proc"] += Time.get_ticks_usec() - pw
		_prof_frames_p += 1
		if _prof_frames_p >= 300:
			var f := float(_prof_frames_p)
			var n_fx := fx_root.get_child_count() if fx_root != null else 0
			print("[PROFP] proc=%.2fms gear=%.2fms fx_nodes=%d pickups=%d proj=%d objs=%d" % [
				_prof_acc["proc"] / f / 1000.0, _prof_acc["gear"] / f / 1000.0, n_fx,
				pickups.size(), _count_projectiles(), Performance.get_monitor(Performance.OBJECT_COUNT)])
			_prof_acc["proc"] = 0.0
			_prof_acc["gear"] = 0.0
			_prof_frames_p = 0


func _physics_process(delta: float) -> void:
	if state != "playing":
		return
	queue_redraw()   # 影子层：所有怪的脚下阴影/精英环画在根节点这一个画布项里（省 N 个 item + 批次）
	# 可视区给动作 LOD 用：屏外怪跳过纸偶动画（渲染端反正把它们剔了，动画状态冻在原地无感知）
	var vp := get_viewport_rect().size
	var zoom_f := 1.0 if camera == null else maxf(0.01, camera.zoom.x)
	var center := camera.get_screen_center_position() if camera != null else player.position
	var half := vp * 0.5 / zoom_f + Vector2(140, 140)   # 边距：出屏一点点仍有动画，进屏不跳变
	_vis_rect = Rect2(center - half, half * 2.0)
	var t0 := Time.get_ticks_usec() if _prof else 0
	_cleanup_lists()
	_rebuild_grid()
	var t1 := Time.get_ticks_usec() if _prof else 0
	for e in enemies:
		if is_instance_valid(e):
			e.tick(delta)
			e.tick_status(delta)
	var t2 := Time.get_ticks_usec() if _prof else 0
	_separate()
	var t3 := Time.get_ticks_usec() if _prof else 0
	_recycle_far()
	var t4 := Time.get_ticks_usec() if _prof else 0
	# 时之禁锢：全场减速（每帧压住 move_mult，敌人自己的恢复逻辑追不上来）
	if _slow_t > 0.0:
		_slow_t = maxf(0.0, _slow_t - delta)
		for e in enemies:
			if not is_instance_valid(e) or e.dead:
				continue
			var m := _slow_mult
			if e.is_boss:
				m = lerpf(1.0, _slow_mult, 0.35)   # BOSS 减速打折
			e.move_mult = minf(e.move_mult, m)
	if _prof:
		var t5 := Time.get_ticks_usec()
		_prof_acc["cleanup"] += t1 - t0
		_prof_acc["grid"] += t2 - t1   # grid + 全部敌人 tick 合计
		_prof_acc["separate"] += t3 - t2
		_prof_acc["recycle"] += t4 - t3
		_prof_acc["slow"] += t5 - t4
		_prof_acc["frame"] += t5 - t0
		_prof_frames += 1
		if _prof_frames >= 120:
			var f := float(_prof_frames)
			var line := "[PROF] enemies=%d wallms=%d" % [enemies.size(), Time.get_ticks_msec() % 1000000]
			for k in ["cleanup", "grid", "separate", "recycle", "slow", "frame"]:
				line += " %s=%.2fms" % [k, _prof_acc[k] / f / 1000.0]
			print(line)
			_prof_frames = 0
			for k in _prof_acc:
				_prof_acc[k] = 0.0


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
		if not is_instance_valid(e) or e.dead or e.is_boss:
			continue
		if pp.distance_squared_to(e.position) <= RECYCLE_DIST * RECYCLE_DIST:
			continue
		var ang := rng.randf() * TAU
		e.position = pp + Vector2(cos(ang), sin(ang)) * (RECYCLE_RING + rng.randf_range(0.0, 80.0))
		e.knock = Vector2.ZERO
		recycled += 1
		moved += 1


## 影子层：所有存活怪的脚下阴影 + 精英光环画在根节点一个画布项里。
## 逐怪一个 item 时 compat 渲染器要逐项处理/合批；合成一项后同样的图元只过一次状态机。
## 倒地演出期（dead=true，已从列表摘除）和没贴图的占位怪由 enemy 自己补画。
func _draw() -> void:
	var any := false
	for e in enemies:
		if not is_instance_valid(e) or e.dead or e._placeholder:
			continue
		var er: float = e.radius
		draw_set_transform(Vector2(e.position.x, e.position.y + 2.0), 0.0, Vector2(1.0, 0.42))
		draw_circle(Vector2.ZERO, er * 1.05, Color(0.0, 0.0, 0.0, 0.28))
		if bool(e.get("is_elite")):
			draw_circle(Vector2.ZERO, er * 1.85, Color(0.55, 0.12, 0.10, 0.18))
			draw_arc(Vector2.ZERO, er * 1.85, 0.0, TAU, 32, Color(0.80, 0.26, 0.22, 0.55), 2.0)
		any = true
	if any:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _cleanup_lists() -> void:
	var i := enemies.size() - 1
	while i >= 0:
		var e = enemies[i]
		if not is_instance_valid(e) or e.dead:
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
	# 满场怪时这里是每帧 150+ 次查询：复用同一个 buf，先比平方距离再开方，只有真重叠的才算推力
	var buf: Array = []
	for e in enemies:
		if not is_instance_valid(e) or e.dead or e.is_boss:
			continue
		if bool(e.data.get("ghost", false)):
			continue
		var push := Vector2.ZERO
		var near: Array = neighbors_buf(e.position, e.radius * 2.6, buf)
		for o in near:
			if o == e:
				continue
			var d: Vector2 = e.position - o.position
			var min_dist: float = (e.radius + float(o.radius)) * 1.18
			var d2 := d.length_squared()
			if d2 > min_dist * min_dist or d2 < 0.25:
				continue
			var dist := sqrt(d2)
			push += d / dist * (min_dist - dist)
		if push.length_squared() > 0.01:
			e.position += push.limit_length(e.radius * 2.0) * 0.72


func _update_difficulty() -> void:
	if endless:
		var w := int(elapsed / GameContent.ENDLESS_WAVE_TIME) + 1
		var stage := GameContent.endless_stage(w)
		if stage != _stage_idx:
			_apply_stage(GameContent.endless_map_id(w), stage)
		hp_mult = GameContent.endless_hp_mult(w)
		speed_mult = GameContent.endless_speed_mult(w)
		spawn_interval = GameContent.endless_spawn_interval(w)
		if _cap_override < 0:
			max_enemies = GameContent.endless_cap(w)
		return
	var t := clampf(elapsed, 0.0, run_time)
	var p := t / run_time
	# 血量按实际分钟推进：5 分钟一局的前 5 分钟与旧 8 分钟版完全一致（终盘 2.62×）
	var minutes := t / 60.0
	hp_mult = (1.0 + minutes * 0.28 + pow(minutes, 1.7) * 0.014) * float(map_data["hp_mult"])
	speed_mult = 1.0 + p * 0.16
	spawn_interval = lerpf(0.72, 0.36, p)


## 无尽模式：换场——切换地牢（怪物池 / 地面贴图 / 色调）并发换场公告
func _apply_stage(mid: String, stage: int) -> void:
	_stage_idx = stage
	map_id = mid
	map_data = GameContent.MAPS[mid]
	if bg_fallback != null:
		bg_fallback.color = map_data.get("base", Color("221c19"))
	if bg_rect != null:
		var path := GameContent.sprite_path(String(map_data["bg"]) + "_tile")
		if ResourceLoader.exists(path):
			var tex = load(path)
			if tex != null:
				bg_rect.texture = tex
				bg_tex_size = tex.get_size()
	if bg_tint != null:
		bg_tint.color = map_data["overlay"]
	if elapsed > 0.01 and hud != null:
		var cyc := int(stage / GameContent.ENDLESS_STAGE_MAPS.size())
		var nm := String(map_data["name"])
		if cyc > 0:
			nm = "第 %d 轮 · %s" % [cyc + 1, nm]
		hud.show_banner(nm, String(map_data["desc"]), 3.0)
		Sfx.play("levelup", -6.0, 0.9, 0.04)


func _stage_label() -> String:
	var cyc := int(_stage_idx / GameContent.ENDLESS_STAGE_MAPS.size())
	var nm := String(map_data["name"])
	if cyc > 0:
		return "第 %d 轮·%s" % [cyc + 1, nm]
	return nm


func _update_endless_wave() -> void:
	var w := int(elapsed / GameContent.ENDLESS_WAVE_TIME) + 1
	while wave < w:
		wave += 1
		_on_wave_start(wave)


## 波次事件：每座地牢第 5 波 2 只精英；第 10 波 3 只精英 + BOSS；其余只是普通波
func _on_wave_start(w: int) -> void:
	var in_stage := int((w - 1) % GameContent.ENDLESS_STAGE_WAVES) + 1
	var ev := GameContent.endless_event(w)
	if ev == "boss":
		_spawn_endless_boss_wave(w)
	elif ev == "elite":
		_spawn_endless_elites(2)
		hud.show_banner("第 %d 波 · 精英来袭" % w, "2 只精英正在逼近", 2.4)
		hud.toast("第 %d 波 · 精英出现！" % w)
		Sfx.play("boss_roar", -12.0, 0.8, 0.05)
	elif w > 1 and in_stage != 1:
		# 第 1 波开局与换场地牢（第 1 波位）已经有横幅了，不重复 toast
		hud.toast("第 %d 波" % w)


func _spawn_endless_elites(count: int) -> void:
	var key := String(map_data["elite"])
	var base_ang := rng.randf() * TAU
	for i in count:
		var ang := base_ang + TAU * float(i) / float(maxi(count, 1))
		var pos := player.position + Vector2.from_angle(ang) * 620.0
		var e := _spawn_enemy(key, pos, true, true, GameContent.ENDLESS_ELITE_HP_MULT)
		if e != null:
			_elite_entrance(e)


func _spawn_endless_boss_wave(w: int) -> void:
	_spawn_endless_elites(3)
	var key := String(map_data["boss"])
	var pos := player.position + Vector2(0, -430.0)
	var b := _spawn_enemy(key, pos, false, true, GameContent.ENDLESS_BOSS_HP_MULT)
	if b != null:
		boss = b
		boss_spawned = true
		shake = 12.0
		Sfx.play("boss_roar", -3.0, 0.9, 0.02)
		_boss_entrance(b)
		hud.show_banner("第 %d 波 · BOSS 来袭" % w, String(b.data["name"]), 3.2)
		hud.toast("击败 BOSS，继续前进")
		if autoplay:
			print("[SIM] boss_spawn w=%d t=%.1f hp=%.0f" % [w, elapsed, b.max_hp])


## BOSS 登场秀：三重贴地冲击环 + 大爆闪 + 满天碎光
func _boss_entrance(b: Enemy) -> void:
	spawn_ring(b.position, 40.0, 320.0, 0.7, Color("d06050"), 6.0, 0.6, true)
	spawn_ring(b.position, 20.0, 220.0, 0.5, Color(1.0, 0.9, 0.8), 3.5, 0.6, true)
	spawn_ring(b.position, 60.0, 160.0, 0.9, Color("a84040"), 3.0, 0.6, true)
	spawn_burst(b.position, Color("e0705a"), 150.0, true)
	spawn_shards(b.position + Vector2(0.0, -40.0), Color("f0a090"), 16, 240.0, 520.0, Vector2(0, -1), 1.4, 460.0, 1.2)


func _living_boss() -> Enemy:
	for e in enemies:
		if is_instance_valid(e) and e.is_boss and not e.dead:
			return e
	return null


func _hud_stats() -> void:
	if endless:
		hud.set_endless_stats(elapsed, wave, kills, gold_earned, _stage_label())
	else:
		hud.set_stats(elapsed, run_time, kills, gold_earned)


## 当前存活的普通敌人数量：精英与 BOSS 不占上限名额（也不受上限限制）
func _normal_enemy_count() -> int:
	var n := 0
	for e in enemies:
		if not is_instance_valid(e) or e.dead:
			continue
		if e.is_elite or e.is_boss:
			continue
		n += 1
	return n


func _update_spawner(delta: float) -> void:
	spawn_timer -= delta
	if spawn_timer <= 0.0:
		spawn_timer = spawn_interval
		# 每波只数随进度加：普通模式开局 2 只、末段 6 只/波；无尽模式按波次一直加到上限
		var batch := 2 + int(clampf(elapsed / run_time, 0.0, 1.0) * 4.6)
		if endless:
			batch = GameContent.endless_batch(wave)
		for i in batch:
			if _normal_enemy_count() < max_enemies:
				_spawn_random()

	if endless:
		return   # 无尽模式的精英由波次事件安排（第 5/15/25… 波），不走定时精英
	# 每 60 秒一只精英：5 分钟一局共 4 只（与 8 分钟版的 4 只持平），最后一只在 BOSS 前 60 秒
	elite_timer -= delta
	if elite_timer <= 0.0:
		elite_timer = 60.0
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
	var e := _spawn_enemy(key, pos, true, true)   # 精英不设限：普通怪满场也照常出现
	if e != null:
		_elite_entrance(e)
		hud.show_banner("精英出现", "它闻到了你的味道", 2.2)
		hud.toast("精英出现！")
		Sfx.play("boss_roar", -12.0, 0.8, 0.05)


## 精英登场秀：贴地红环荡开 + 落点爆闪 + 朝上喷一圈碎光
func _elite_entrance(e: Enemy) -> void:
	spawn_ring(e.position, 30.0, 200.0, 0.55, Color("d06050"), 5.0, 0.6, true)
	spawn_ring(e.position, 14.0, 110.0, 0.35, Color(1.0, 0.9, 0.8), 3.0, 0.6, true)
	spawn_burst(e.position, Color("e08a4e"), 90.0, true)
	spawn_shards(e.position, Color("f0a878"), 12, 200.0, 420.0, Vector2(0, -1), 1.2, 420.0, 1.1)
	shake = maxf(shake, 6.0)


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


## ignore_cap=true 的调用（精英、BOSS）不受普通敌人上限约束；hp_scale 给无尽模式的 BOSS/精英血量打折用
func _spawn_enemy(key: String, pos: Vector2, elite: bool, ignore_cap: bool = false, hp_scale: float = 1.0) -> Enemy:
	if not ignore_cap and not elite and _normal_enemy_count() >= max_enemies:
		return null
	var e := Enemy.new()
	e.setup(self, key, pos, elite, hp_mult * hp_scale, speed_mult, map_data["ambient"])
	e.process_mode = Node.PROCESS_MODE_PAUSABLE   # 随树冻结：暂停时倒地动画/状态层也停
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
	_boss_entrance(boss)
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
	return neighbors_buf(pos, r, [])


## 零分配版近邻查询：把结果填进调用方复用的 buf（每帧几十次查询时省掉等量的数组分配）。
## 调用方保证回调链里不再嵌套查询（例如弹道命中循环里只会走 damage_enemy → _nearest，后者直接读 grid）。
func neighbors_buf(pos: Vector2, r: float, buf: Array) -> Array:
	buf.clear()
	var cx0 := int(floor((pos.x - r) / CELL))
	var cx1 := int(floor((pos.x + r) / CELL))
	var cy0 := int(floor((pos.y - r) / CELL))
	var cy1 := int(floor((pos.y + r) / CELL))
	for cx in range(cx0, cx1 + 1):
		for cy in range(cy0, cy1 + 1):
			var k := Vector2i(cx, cy)
			if grid.has(k):
				buf.append_array(grid[k])
	return buf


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
				if not is_instance_valid(e) or e.dead or exclude.has(e.get_instance_id()):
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
		if not is_instance_valid(e) or e.dead or exclude.has(e.get_instance_id()):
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
			if not is_instance_valid(e) or e.dead:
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
					if not is_instance_valid(e) or e.dead:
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
## 直接命中的统一入口。proc=false 表示"这不是一次直接命中"（领域跳伤、衍生弹道），不触发被动特效；
## fx_color 指定命中碎屑的颜色（alpha=0 用默认暖白）。
func damage_enemy(e: Node2D, amount: float, from_pos: Vector2, knock_force: float = 0.0, proc: bool = true,
		fx_color: Color = Color(0, 0, 0, 0)) -> void:
	if not is_instance_valid(e) or e.dead:
		return
	var dmg := amount
	if elapsed < float(e.get_meta("mark_until", 0.0)):
		dmg *= 1.15
	# 游侠「弱点洞察」：命中时概率洞穿，2 秒内受伤 +15%（影响后续命中）
	var insight := player.skill_lv("ranger_insight")
	if insight > 0 and elapsed >= float(e.get_meta("mark_until", 0.0)) and rng.randf() < 0.18 + 0.07 * float(insight):
		e.set_meta("mark_until", elapsed + 2.0)
	var crit := false
	if rng.randf() < player.crit:
		dmg *= player.crit_mult
		crit = true
	e.take_damage(dmg, from_pos, knock_force, crit)
	var col := fx_color if fx_color.a > 0.0 else Color("f0dcb0")
	var h := float(e.get_meta("body_h", 36.0))
	if crit:
		shake = maxf(shake, 2.0)
		_hitstop(70)
		spawn_crit_burst(e.position + Vector2(0.0, -h * 0.55), col)
	else:
		spawn_hit_shards(e.position, from_pos, col)
	if proc:
		_roll_procs(e, dmg)


## 命中后的被动触发：引燃 / 霜寒 / 噬血 / 回响。都是按概率、每次直接命中各判一次。
func _roll_procs(e: Node2D, dmg: float) -> void:
	if player == null or not is_instance_valid(player) or not is_instance_valid(e):
		return
	if rng.randf() < 0.07 + player.mod_bonus("ignite") and e.has_method("burn"):
		e.burn(3.0 + player.mod_bonus("burn"), 3.0)
	if rng.randf() < 0.10 + player.mod_bonus("chill") and e.has_method("chill"):
		e.chill(0.15 + player.mod_bonus("chill"), 1.6)
	if rng.randf() < 0.01 + player.mod_bonus("leech"):
		player.heal(1.0)
		spawn_shards(e.position, Color("8fe0a0"), 2, 240.0, 340.0, player.position - e.position, 0.25, 0.0, 0.8)
	if rng.randf() < 0.04 + player.mod_bonus("echo"):
		var other: Node2D = nearest_enemy_excluding(e.position, 260.0, {e.get_instance_id(): true})
		if other != null:
			spawn_projectile({
				"pos": e.position, "dir": other.position - e.position, "damage": dmg * 0.6, "pierce": 0,
				"speed": 660.0, "life": 0.45, "texture": "", "style": "orb", "size": 16.0,
				"tint": Color("f2e4b4"), "trail": Color("f2e4b4"), "homing": other, "homing_strength": 4.0,
				"hit_color": Color("f2e4b4"), "procs": false,
			})


## 持续伤害的小飘字（橙色、小一号），与普通伤害共用每帧文字预算
func spawn_dot_text(pos: Vector2, amount: float) -> void:
	if text_budget <= 0 or _fx_over_budget():
		return
	text_budget -= 1
	var t := FXText.new()
	fx_root.add_child(t)
	t.setup(pos, str(int(round(amount))), Color(1.0, 0.64, 0.34), 13, 22.0, 0.7)


func spawn_hit_shards(pos: Vector2, from_pos: Vector2, color: Color) -> void:
	if shard_budget <= 0:
		return
	shard_budget -= 1
	var dir: Vector2 = pos - from_pos
	if dir.length_squared() < 1.0:
		dir = Vector2.RIGHT.rotated(randf() * TAU)
	spawn_shards(pos + Vector2(0.0, -16.0), color, 4, 90.0, 230.0, dir, 1.7, 500.0, 0.85)


func spawn_crit_burst(pos: Vector2, color: Color) -> void:
	var star := FXRing.new()
	fx_root.add_child(star)
	star.setup(pos, 20.0, 74.0 * _fx_size_mult, 0.24, Color(1.0, 0.88, 0.56))
	star.star = true
	spawn_shards(pos, color.lightened(0.35), 12, 200.0, 420.0, Vector2.INF, TAU, 0.0, 1.2)


func spawn_shards(pos: Vector2, color: Color, count: int, speed_min: float, speed_max: float, dir: Vector2 = Vector2.INF,
		spread: float = TAU, gravity: float = 520.0, p_scale: float = 1.0) -> void:
	if _fx_over_budget():
		return
	var fx := FXShards.new()
	fx_root.add_child(fx)
	fx.setup(pos, color, count, speed_min, speed_max, dir, spread, gravity, p_scale)


## 打击点的爆闪组合（FXBurst）：白闪 + 双冲击环 + 放射光线 + 贴地光斑。strong=true 更大更久。
## 尺寸乘画质档系数（纯视觉，伤害由调用方结算）。
func spawn_burst(pos: Vector2, color: Color, radius: float, strong: bool = false) -> void:
	var fx := FXBurst.new()
	fx_root.add_child(fx)
	fx.setup(pos, color, radius * _fx_size_mult, strong)


func spawn_ring(pos: Vector2, r0: float, r1: float, duration: float, color: Color, width: float = 4.0, squash: float = 1.0,
		ground: bool = false) -> void:
	if _fx_over_budget():
		return
	var fx := FXRing.new()
	fx_root.add_child(fx)
	fx.setup(pos, r0, r1 * _fx_size_mult, duration, color, width, squash)
	if ground:
		fx.z_index = -9   # 贴地：压在敌人脚下


func spawn_soul(pos: Vector2, color: Color = Color(0.86, 0.90, 0.98), rise: float = 52.0, life: float = 0.8) -> void:
	if _fx_over_budget():
		return
	var fx := FXSoul.new()
	fx_root.add_child(fx)
	fx.setup(pos, color, rise, life)


func spawn_levelup_fx() -> void:
	if player == null or not is_instance_valid(player):
		return
	var fx := FXLevelUp.new()
	fx_root.add_child(fx)
	fx.setup(player)


## 天降打击（陨星 / 落雷）。zone_stats 非空时落地留一片持续区域。
func spawn_strike(pos: Vector2, damage: float, radius: float, color: Color, style: String = "meteor",
		telegraph: float = 0.38, fall: float = 0.24, zone_stats: Dictionary = {}) -> void:
	var fx := FXStrike.new()
	fx_root.add_child(fx)
	fx.setup(self, pos, damage, radius, color, style, telegraph, fall)
	fx.zone = not zone_stats.is_empty()
	fx.zone_stats = zone_stats


# 打击停顿：命中瞬间把时间几乎冻住几十毫秒，是"打到了"最直接的体感来源。
# 用真实时钟计时，并且同时只允许一个停顿；停顿结束后还有一段冷却，
# 不然满场怪时每次暴击都接着续上，time_scale 会被钉死在 0.05，整局像在放慢动作。
const HITSTOP_CD_MS := 180

var _hitstop_cd_until := 0

func _hitstop(ms: int) -> void:
	if _stop_until > 0 or state != "playing":
		return
	var now := Time.get_ticks_msec()
	if now < _hitstop_cd_until:
		return
	_stop_until = now + ms
	Engine.time_scale = 0.05


func _tick_hitstop() -> void:
	if _stop_until > 0 and Time.get_ticks_msec() >= _stop_until:
		_stop_until = 0
		Engine.time_scale = _base_time_scale
		_hitstop_cd_until = Time.get_ticks_msec() + HITSTOP_CD_MS


## 画质分档采样：真实时钟统计帧率，连续 2 秒 <48fps 降一档（<30fps 立即降）、连续 6 秒 >57fps 升回一档。
## 满场怪 + 满屏特效时逐级退（特效预算 → 大特效尺寸 → 尘埃/暗角整层 → 动画 20Hz），先把观感磨掉、保住帧率。
func _sample_quality(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if _q_t0 <= 0:
		_q_t0 = now
		_q_frames = 0
		return
	_q_frames += 1
	var wall_ms := now - _q_t0
	if wall_ms < 1000:
		return
	var fps := float(_q_frames) * 1000.0 / float(wall_ms)
	_q_t0 = now
	_q_frames = 0
	# 已经压到帧率红线以下就别再等 2 秒观察期了（弱机爬坡期间每秒都是折磨）
	if fps < 30.0 and _q_tier < FX_MAX_TIERS.size() - 1:
		_q_low_t = 0.0
		_q_high_t = 0.0
		_set_quality(_q_tier + 1)
		return
	if fps < 48.0:
		_q_low_t += float(wall_ms) / 1000.0
		_q_high_t = 0.0
		if _q_low_t >= 2.0 and _q_tier < FX_MAX_TIERS.size() - 1:
			_set_quality(_q_tier + 1)
	else:
		_q_low_t = 0.0
		if fps > 57.0:
			_q_high_t += float(wall_ms) / 1000.0
			if _q_high_t >= 6.0 and _q_tier > 0:
				_set_quality(_q_tier - 1)
		else:
			_q_high_t = 0.0


## 应用画质档位：只动观感参数（特效预算/尺寸/尘埃/暗角/动画步长），不动伤害与判定
func _set_quality(t: int) -> void:
	_q_tier = t
	match t:
		1:
			GameData.fx_scale = _q_fx_base * 0.6
			_fx_size_mult = 0.85
		2:
			GameData.fx_scale = _q_fx_base * 0.4
			_fx_size_mult = 0.7
			_pose_step = 2   # 全场纸偶动画 30Hz（移动/攻击逻辑仍是 60Hz）
		3:
			GameData.fx_scale = _q_fx_base * 0.25
			_fx_size_mult = 0.55
			_pose_step = 3   # 救急档：动画 20Hz，特效只剩读得懂的关键件
		_:
			GameData.fx_scale = _q_fx_base
			_fx_size_mult = 1.0
			_pose_step = 1
	fx_max_nodes = int(FX_MAX_TIERS[t])
	if dust != null:
		dust.visible = t < 2
	if vig_rect != null:
		vig_rect.visible = t < 1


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
	if text_budget <= 0 or _fx_over_budget():
		return
	text_budget -= 1
	var t := FXText.new()
	fx_root.add_child(t)
	var col := Color(0.95, 0.88, 0.70) if not crit else Color(1.0, 0.80, 0.34)
	var size := 17 if not crit else 23
	t.setup(pos, str(int(round(amount))), col, size, 42.0 if crit else 32.0)


## 角色台词气泡：头顶冒一句台词，慢慢消散。force=true 绕过冷却（开场词专用）。
func hero_say(text: String, force: bool = false) -> void:
	if text == "" or (not force and say_cd > 0.0):
		return
	say_cd = 25.0
	if player == null or not is_instance_valid(player):
		return
	var t := FXText.new()
	fx_root.add_child(t)
	t.setup(player.position + Vector2(0, -96), text, Color(0.98, 0.95, 0.86), 19, 22.0, 2.4)


## 职业专属机制线（计时型）：金身/重踏/翻滚/烛照/雷云/静电场。
## 各线只在对应技能已点亮时运行；全部复用 nova/neighbors/iframes，零新增系统。
func _update_hero_skills(delta: float) -> void:
	# 骑士「金身」：周期性无敌
	var aegis := player.skill_lv("knight_aegis")
	if aegis > 0:
		hs_aegis_t -= delta
		if hs_aegis_t <= 0.0:
			hs_aegis_t = 20.0 - 4.0 * float(aegis)
			player.iframes = maxf(player.iframes, 2.0)
			spawn_nova(player.position, 0.0, 90.0, 480.0, Color("e3c273"))
	# 骑士「重踏」：周期性践踏 + 减速
	var stomp := player.skill_lv("knight_stomp")
	if stomp > 0:
		hs_stomp_t -= delta
		if hs_stomp_t <= 0.0:
			hs_stomp_t = 8.0
			var srad := (90.0 + 18.0 * float(stomp)) * player.area_mult
			spawn_nova(player.position, 10.0 + 6.0 * float(stomp), srad, 520.0, Color("b8554e"))
			for e in neighbors(player.position, srad + 30.0):
				if is_instance_valid(e) and not e.dead and e.position.distance_to(player.position) <= srad + e.radius:
					e.move_mult = minf(e.move_mult, 0.65)
	# 游侠「翻滚闪避」：周期性位移 + 短无敌
	var roll := player.skill_lv("ranger_roll")
	if roll > 0:
		hs_roll_t -= delta
		if hs_roll_t <= 0.0:
			hs_roll_t = 12.0 - 3.0 * float(roll)
			player.position += player.facing * (140.0 + 30.0 * float(roll))
			player.iframes = maxf(player.iframes, 0.5)
			spawn_spark(player.position, Color("9cc4bd"), 1.4)
	# 修女「烛照」：周期性圣光冲击
	var candle := player.skill_lv("sister_candle")
	if candle > 0:
		hs_candle_t -= delta
		if hs_candle_t <= 0.0:
			hs_candle_t = 10.0
			spawn_nova(player.position, 12.0 + 7.0 * float(candle), (100.0 + 16.0 * float(candle)) * player.area_mult, 540.0, Color("e8d493"))
	# 妖姬「雷云落雷」：敌群最密处周期性落雷（复用星盘的最密点采样）
	var bolt := player.skill_lv("dancer_bolt")
	if bolt > 0:
		hs_thunder_t -= delta
		if hs_thunder_t <= 0.0:
			hs_thunder_t = 12.0
			var at := star._densest_point(player.position)
			spawn_nova(at, 14.0 + 8.0 * float(bolt), (110.0 + 18.0 * float(bolt)) * player.area_mult, 560.0, Color("a9b8d8"))
			spawn_spark(at, Color("c9d6f0"), 2.2)
	# 妖姬「静电场」：贴身麻痹（伤害 + 减速）
	var field := player.skill_lv("dancer_field")
	if field > 0:
		hs_field_t -= delta
		if hs_field_t <= 0.0:
			hs_field_t = 0.5
			var frad := (70.0 + 10.0 * float(field)) * player.area_mult
			for e in neighbors(player.position, frad + 30.0):
				if is_instance_valid(e) and not e.dead and e.position.distance_to(player.position) <= frad + e.radius:
					damage_enemy(e, 3.0 + 2.0 * float(field), player.position, 20.0)
					e.move_mult = minf(e.move_mult, 0.7)


func spawn_spark(pos: Vector2, color: Color, scale: float = 1.0) -> void:
	if _fx_over_budget():
		return
	var s := FXSpark.new()
	fx_root.add_child(s)
	s.setup(pos, color, scale)


func spawn_slash(pos: Vector2, angle: float, radius: float, arc: float, damage: float, knock: float, color: Color = Color("f0e2bf")) -> void:
	var fx := FXSlash.new()
	fx_root.add_child(fx)
	_slash_flip = -_slash_flip
	fx.setup(pos, angle, radius, arc, color, _slash_flip)
	var near: Array = neighbors(pos, radius + 40.0)
	for e in near:
		if not is_instance_valid(e) or e.dead:
			continue
		var to_e: Vector2 = e.position - pos
		var d := to_e.length()
		if d > radius + e.radius:
			continue
		var diff := absf(wrapf(to_e.angle() - angle, -PI, PI))
		if diff <= arc * 0.5 + 0.18:
			damage_enemy(e, damage, pos, knock, true, color)


func spawn_nova(pos: Vector2, damage: float, radius: float, speed: float, color: Color) -> void:
	var fx := FXNova.new()
	fx_root.add_child(fx)
	fx.setup(self, pos, damage, radius, speed, color, "", _fx_size_mult)   # 尺寸系数只缩绘制，伤害判定按原半径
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
	var jumps := 0
	for i in chains:
		if current == null or not is_instance_valid(current):
			break
		visited[current.get_instance_id()] = true
		points.append(current.position)
		damage_enemy(current, damage * (1.0 + ramp * float(i)), anchor, 30.0, true, Color("b7c6e6"))
		# 每个被劈中的目标身上冒一朵电火花
		spawn_spark(current.position + Vector2(0.0, -14.0), Color("d6e2ff"), 0.8)
		anchor = current.position
		jumps += 1
		current = nearest_enemy_excluding(anchor, chain_range, visited)
	# 「雷音递进」奖赏时刻：一道雷跳满 4 个目标，妖姬说一句
	if jumps >= 4:
		hero_say(String(GameContent.HEROES[hero_id].get("combo_line", "")))
	# 妖姬「电磁过载」：雷链命中 3 目标以上，落点炸冲击
	var overload := player.skill_lv("dancer_overload")
	if overload > 0 and jumps >= 3:
		spawn_nova(anchor, 8.0 + 5.0 * float(overload), (56.0 + 12.0 * float(overload)) * player.area_mult, 520.0, Color("9d86cc"))
	var fx := FXChain.new()
	fx_root.add_child(fx)
	var tint := Color("b7c6e6")
	if ramp > 0.0:
		tint = Color(player.hero.get("color", Color("b7c6e6")) as Color).lightened(0.34)
	fx.setup(from_pos, points, tint)


func spawn_projectile(cfg: Dictionary) -> void:
	# 弹道洪峰闸门：满场怪 + 星盘弹幕 + 回响连爆时在场弹道能滚到 160+，每只每帧都在查近邻。
	# 玩家武器与星盘的主要弹道不受限（火力不能缩水），只拦"衍生出来的"（回响 orb / 亡魂分裂弹）。
	if _count_projectiles() >= MAX_PROJECTILES:
		if not bool(cfg.get("procs", true)) or int(cfg.get("depth", 0)) > 0:
			return
	var p := Projectile.new()
	fx_root.add_child(p)
	p.setup(cfg, player)


## 在场弹道数（fx_root 下的 Projectile 实例）
func _count_projectiles() -> int:
	var n := 0
	for c in fx_root.get_children():
		if c is Projectile:
			n += 1
	return n


## 特效软预算：非关键特效在节点超员时跳过，防止满场怪时 fx_root 无限膨胀（每帧重画 + 反复建删节点）。
## 上限随画质档位变化（fx_max_nodes），弱机上自动收得更紧。
func _fx_over_budget() -> bool:
	var n := 0
	for c in fx_root.get_children():
		if c is Projectile:
			continue
		n += 1
		if n > fx_max_nodes:
			return true
	return false


func spawn_pickup(kind: String, pos: Vector2, value: int) -> void:
	if pickups.size() >= MAX_PICKUPS:
		_merge_pickup(kind, value)   # 满地都是时并进最近的一颗，不掉在地上消失
		return
	var p := Pickup.new()
	p.process_mode = Node.PROCESS_MODE_PAUSABLE   # 随树冻结：暂停/选卡时宝石不磁吸、不捡取
	add_child(p)
	p.setup(self, kind, pos, value)
	pickups.append(p)


## 掉落达到上限时：把新掉落的价值并进离玩家最近的同类，不丢奖励也不再新增节点
func _merge_pickup(kind: String, value: int) -> void:
	var ref := player.position if player != null and is_instance_valid(player) else Vector2.ZERO
	var best: Pickup = null
	var best_d := INF
	for p in pickups:
		if not is_instance_valid(p) or p.kind != kind:
			continue
		var d: float = p.position.distance_squared_to(ref)
		if d < best_d:
			best_d = d
			best = p
	if best == null:
		return
	best.value += value
	if best.value >= 10 and best.sprite != null and best.sprite.texture != null:
		var sc := 30.0 / maxf(1.0, float(best.sprite.texture.get_height()))
		best.sprite.scale = Vector2(sc, sc)


func collect_pickup(p: Pickup) -> void:
	if p.kind == "gem":
		gain_xp(float(p.value))
		Sfx.play("pickup", -14.0, 1.0 + minf(0.5, float(p.value) * 0.04), 0.05)
	else:
		var g := int(round(float(p.value) * GameContent.COIN_REWARD_MULT * player.gold_mult))
		gold_earned += g
		Sfx.play("coin", -9.0, 1.0, 0.08)


# ------------------------------------------------------------------ 主动技能（保命）
func _init_actives() -> void:
	active_charges.clear()
	for i in 2:
		var sid := String(GameData.active_picks[i]) if i < GameData.active_picks.size() else ""
		var d: Dictionary = GameContent.ACTIVE_SKILLS.get(sid, {})
		active_charges.append(int(d.get("charges", 0)))


## HUD 用：两个槽位的 键位 / id / 图标 / 颜色 / 名称 / 剩余次数
func _active_slots() -> Array:
	var out: Array = []
	var keys := ["Q", "E"]
	for i in 2:
		var sid := String(GameData.active_picks[i]) if i < GameData.active_picks.size() else ""
		var d: Dictionary = GameContent.ACTIVE_SKILLS.get(sid, {})
		out.append({
			"key": keys[i], "id": sid,
			"glyph": String(d.get("glyph", "？")), "color": d.get("color", Color(0.5, 0.5, 0.5)),
			"name": String(d.get("name", "空")),
			"charges": int(active_charges[i]) if i < active_charges.size() else 0,
		})
	return out


## 释放槽位 slot（0=Q / 1=E）的主动技能
func use_active(slot: int) -> void:
	if state != "playing" or active_cd > 0.0 or slot < 0 or slot > 1:
		return
	if slot >= GameData.active_picks.size():
		return
	var sid := String(GameData.active_picks[slot])
	var d: Dictionary = GameContent.ACTIVE_SKILLS.get(sid, {})
	if d.is_empty():
		return
	if int(active_charges[slot]) <= 0:
		hud.toast("「%s」次数已用尽" % String(d["name"]))
		hud.flash_active(slot, true)
		Sfx.play("ui", -10.0, 0.7, 0.05)
		return
	active_charges[slot] = int(active_charges[slot]) - 1
	active_cd = 0.35
	_hud_gear_dirty = true
	_apply_active(sid)
	# ---- 释放反馈四件套：脚下技能色冲击环 + 施法起手式 + 技能名飘字 + 全屏边缘技能色闪光
	var scol: Color = Color(d["color"])
	spawn_ring(player.position + Vector2(0.0, -36.0), 24.0, 118.0, 0.34, scol, 4.0)
	spawn_ring(player.position + Vector2(0.0, -36.0), 8.0, 58.0, 0.22, Color(1.0, 1.0, 1.0), 2.5)
	player.on_active_cast()
	var ft := FXText.new()
	fx_root.add_child(ft)
	ft.setup(player.position + Vector2(0.0, -100.0), "「%s」" % String(d["name"]), scol.lightened(0.35), 20, 46.0)
	hud.toast("释放「%s」 · 剩余 %d 次" % [String(d["name"]), int(active_charges[slot])])
	hud.set_active(_active_slots())
	hud.flash_active(slot, false)
	hud.flash_cast(scol)
	Sfx.play("revive", -14.0, 1.5, 0.04)


func _apply_active(sid: String) -> void:
	match sid:
		"aegis":
			player.iframes = maxf(player.iframes, 3.0)
			spawn_nova(player.position, 0.0, 130.0, 480.0, Color("e3c273"))
			spawn_spark(player.position, Color("f7e9b8"), 2.0)
			shake = maxf(shake, 4.0)
			Sfx.play("revive", -4.0, 1.1, 0.03)
		"heal":
			var amt := player.max_hp * 0.45
			player.heal(amt)
			spawn_nova(player.position, 0.0, 110.0, 460.0, Color("8fb89a"))
			var t := FXText.new()
			fx_root.add_child(t)
			t.setup(player.position + Vector2(0, -56), "+%d" % int(round(amt)), Color("8fe0a0"), 22, 30.0)
			Sfx.play("levelup", -8.0, 1.3, 0.05)
		"dash":
			var dir: Vector2 = player.facing
			if dir.length_squared() < 0.01:
				dir = Vector2.RIGHT
			dir = dir.normalized()
			var from := player.position
			player.iframes = maxf(player.iframes, 0.8)
			player.position += dir * 240.0
			for i in 5:
				spawn_spark(from.lerp(player.position, float(i) / 4.0), Color("9cc4bd"), 1.0 + 0.2 * float(i))
			Sfx.play("swing", -4.0, 1.5, 0.05)
		"freeze":
			_slow_t = 5.0
			_slow_mult = 0.3
			spawn_nova(player.position, 0.0, 560.0, 1100.0, Color("9d86cc"))
			spawn_burst(player.position, Color("c9a6e8"), 170.0, false)
			shake = maxf(shake, 3.0)
			Sfx.play("boss_roar", -8.0, 1.6, 0.03)
		"shockwave":
			var rad := 360.0
			for e in neighbors(player.position, rad + 60.0):
				if not is_instance_valid(e) or e.dead:
					continue
				if e.position.distance_to(player.position) <= rad + e.radius:
					damage_enemy(e, 45.0 * player.damage_mult, player.position, 520.0)
			spawn_nova(player.position, 0.0, rad, 720.0, Color("d08055"))
			spawn_burst(player.position, Color("ffb070"), rad * 0.7, true)
			spawn_spark(player.position, Color("ffd0a0"), 1.8)
			shake = maxf(shake, 6.0)
			Sfx.play("explode", -4.0, 1.1, 0.04)
		"judgment":
			var radj := 480.0
			for e in neighbors(player.position, radj + 60.0):
				if not is_instance_valid(e) or e.dead:
					continue
				if e.position.distance_to(player.position) <= radj + e.radius:
					damage_enemy(e, 140.0 * player.damage_mult, player.position, 380.0)
			spawn_nova(player.position, 0.0, radj, 1300.0, Color("f0d79a"))
			spawn_burst(player.position, Color("fff0b8"), radj * 0.55, true)
			spawn_spark(player.position, Color("fff3cc"), 2.4)
			shake = maxf(shake, 10.0)
			Sfx.play("explode", -2.0, 0.7, 0.03)
		"rage":
			# 狂化：6 秒攻速翻倍、伤害 +30%（player.recalc 里读 rage_t）
			player.start_rage(6.0)
			var aura := FXAura.new()
			fx_root.add_child(aura)
			aura.setup(player, 76.0, Color("d9604c"))
			aura.life = 6.0
			spawn_ring(player.position, 18.0, 160.0, 0.45, Color("d9604c"), 5.0, 0.72)
			spawn_shards(player.position + Vector2(0.0, -30.0), Color("ff9a70"), 12, 160.0, 400.0, Vector2.INF, TAU, 300.0, 1.1)
			shake = maxf(shake, 6.0)
			Sfx.play("boss_roar", -6.0, 1.4, 0.05)
		"storm":
			# 雷暴：4 秒里接连劈 8 道，每次都砸在当时身边的怪堆里
			for i in 8:
				defer_game(0.12 + 0.46 * float(i), _storm_strike)
			spawn_ring(player.position, 30.0, 220.0, 0.4, Color("b7c6e6"), 3.0, 0.7)
			Sfx.play("boss_roar", -9.0, 1.8, 0.05)
		"purge":
			# 湮灭领域：380 范围 400 固定伤害清杂兵（不吃武器加成，保底清场）
			var rad_p := 380.0
			for e in neighbors(player.position, rad_p + 60.0):
				if not is_instance_valid(e) or e.dead:
					continue
				if e.position.distance_to(player.position) <= rad_p + e.radius:
					damage_enemy(e, 400.0, player.position, 260.0, false, Color("dce6ff"))
			spawn_nova(player.position, 0.0, rad_p, 900.0, Color("c9d6f0"))
			spawn_burst(player.position, Color("e6eeff"), rad_p * 0.6, true)
			_hitstop(90)
			shake = maxf(shake, 9.0)
			Sfx.play("explode", -3.0, 0.8, 0.04)
		"cannon":
			# 破军光炮：朝面朝方向的贯穿直线，320 固定伤害
			var dir_c: Vector2 = player.facing
			if dir_c.length_squared() < 0.01:
				dir_c = Vector2.RIGHT
			dir_c = dir_c.normalized()
			var origin: Vector2 = player.position + Vector2(0.0, -40.0)
			var length_c := 620.0
			var half_w := 75.0
			var normal := Vector2(-dir_c.y, dir_c.x)
			for e in neighbors(origin, length_c + 60.0):
				if not is_instance_valid(e) or e.dead:
					continue
				var rel: Vector2 = e.position - origin
				var along := rel.dot(dir_c)
				if along < -10.0 or along > length_c + e.radius:
					continue
				if absf(rel.dot(normal)) > half_w + e.radius:
					continue
				damage_enemy(e, 320.0, origin, 200.0, false, Color("f6e8bd"))
			var lance := FXLance.new()
			fx_root.add_child(lance)
			lance.setup(origin, dir_c.angle(), length_c, Color("f3dfa8"), 150.0)
			spawn_burst(origin, Color("fff3cc"), 120.0, false)
			spawn_shards(origin + dir_c * length_c, Color("f3dfa8"), 10, 160.0, 380.0, dir_c, 1.6, 260.0, 1.0)
			shake = maxf(shake, 6.0)
			Sfx.play("shoot", -3.0, 0.7, 0.1)
		"execute":
			# 处决：190 范围内非 BOSS 敌人立即死亡（精英照杀）
			var rad_x := 190.0
			var executed := 0
			for e in neighbors(player.position, rad_x + 60.0):
				if not is_instance_valid(e) or e.dead:
					continue
				if e.position.distance_to(player.position) > rad_x + e.radius:
					continue
				if e.is_boss:
					continue
				executed += 1
				e.hp = 0.0
				e._die()
			spawn_burst(player.position, Color("e06a5a"), rad_x, true)
			spawn_ring(player.position, rad_x * 1.15, 16.0, 0.42, Color("b8554e"), 4.0, 0.72)
			spawn_shards(player.position + Vector2(0.0, -20.0), Color("ff9a8a"), 14, 200.0, 420.0, Vector2.INF, TAU, 420.0, 1.2)
			_hitstop(110)
			shake = maxf(shake, 8.0)
			if executed >= 8:
				hero_say("都安睡吧。")
			Sfx.play("explode", -4.0, 0.6, 0.05)


func _storm_strike() -> void:
	if state != "playing" or player == null or not is_instance_valid(player):
		return
	var cands: Array = nearest_enemies(player.position, 300.0, 6)
	var at: Vector2 = player.position
	if cands.is_empty():
		at = player.position + Vector2.RIGHT.rotated(rng.randf() * TAU) * rng.randf_range(90.0, 240.0)
	else:
		var pick: Node2D = cands[rng.randi_range(0, cands.size() - 1)]
		if is_instance_valid(pick):
			at = pick.position
	spawn_strike(at, 34.0 * player.damage_mult, 80.0 * player.area_mult, Color("b7c6e6"), "bolt", 0.10, 0.10)


# ------------------------------------------------------------------ 敌人死亡
func on_enemy_died(e: Enemy) -> void:
	kills += 1
	var pos := e.position
	if e.is_boss:
		spawn_spark(pos + Vector2(0, -18), Color(0.85, 0.78, 0.66), 3.0)
	else:
		# 倒地三件套：脚下扬起一圈尘、一缕魂光升起、几片碎屑——比孤零零一朵火花更像"解决了一个"
		var h := float(e.get_meta("body_h", 36.0))
		spawn_ring(pos, 6.0, 30.0, 0.30, Color(0.78, 0.72, 0.60), 3.0, 0.5, true)
		spawn_soul(pos + Vector2(0.0, -h * 0.5), Color(0.86, 0.90, 0.98), h * 0.9 + 22.0, 0.75)
		if shard_budget > 4:
			shard_budget -= 1
			spawn_shards(pos + Vector2(0.0, -h * 0.5), Color(0.85, 0.78, 0.66), 5, 70.0, 200.0, Vector2.INF, TAU, 520.0, 0.8)
	if e.is_boss:
		shake = 18.0
		Sfx.play("explode", -2.0, 0.7, 0.02)
		for i in 16:
			var ang := rng.randf() * TAU
			spawn_pickup("gem", pos + Vector2(cos(ang), sin(ang)) * rng.randf_range(20, 120), 6)
		for i in 6:
			spawn_pickup("coin", pos + Vector2(rng.randf_range(-70, 70), rng.randf_range(-50, 50)), 5)
		boss_defeated = true
		if boss == e:
			boss = null
		if endless:
			# 无尽模式：BOSS 击破只是里程碑，不结束对局
			if autoplay:
				print("[SIM] boss_kill w=%d t=%.1f" % [wave, elapsed])
			hud.show_banner("BOSS 击破", "无尽仍在继续…", 2.4)
			Sfx.play("win", -8.0, 1.2, 0.0)
		else:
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
	# 法师「余烬共鸣」：击杀概率留下火池
	var ember := player.skill_lv("mage_ember")
	if ember > 0 and rng.randf() < 0.12 + 0.06 * float(ember):
		spawn_zone(pos, 6.0 + 2.0 * float(ember), (52.0 + 6.0 * float(ember)) * player.area_mult, 2.0, 0.45, Color("e0874a"))
	star.on_enemy_died(e)
	hud.set_kills(kills)


# ------------------------------------------------------------- 遗物计时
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
	# 三派星盘（圣光/烈焰/亡魂）的参数折算与触发 → star_tree.gd
	star.tick(delta)


func handle_projectile_hit(kind: String, e: Node2D, pos: Vector2, dmg: float, depth: int) -> void:
	if kind == "soul":
		star.handle_projectile_hit(e, pos, dmg, depth)


# ------------------------------------------------------------------ 玩家事件
func on_player_hurt(amount: float) -> void:
	shake = maxf(shake, 6.0)
	_hitstop(55)
	star.on_player_hurt()
	# 骑士「不屈怒火」：受击向四周炸反击冲击
	var riposte := player.skill_lv("knight_riposte")
	if riposte > 0:
		spawn_nova(player.position, 8.0 + 6.0 * float(riposte), (64.0 + 16.0 * float(riposte)) * player.area_mult, 560.0, Color("d9c6a0"))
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
	if no_levelup:
		return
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
		spawn_levelup_fx()
		_apply_card(_autoplay_pick_index())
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
		spawn_levelup_fx()
	accept_input = true
	hud.set_weapons(_weapon_hud())
	hud.set_passives(player.passive_chips())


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
		"skill":
			player.add_skill(String(c["id"]))
			hud.toast("专属技能：%s" % c["title"])
		"heal":
			player.heal(player.max_hp * 0.3)
		"gold":
			gold_earned += 20
	_hud_gear_dirty = true
	hud.set_hp(player.hp, player.max_hp)
	hud.set_xp(xp, xp_need, level)
	_hud_stats()
	hud.set_weapons(_weapon_hud())
	hud.set_passives(player.passive_chips())


func build_cards() -> Array:
	var pool: Array = []
	for wid in GameContent.WEAPONS.keys():
		wid = String(wid)
		var lv := player.weapon_level(wid)
		if lv > 0 and lv < GameContent.weapon_level_cap():
			pool.append({"type": "weapon_up", "id": wid, "w": 2.3})
		elif lv == 0 and player.weapon_order.size() < GameContent.WEAPON_SLOTS:
			pool.append({"type": "weapon_new", "id": wid, "w": 1.70})
	for pid in GameContent.PASSIVES.keys():
		pid = String(pid)
		var lvp := int(player.passives.get(pid, 0))
		if lvp < int(GameContent.PASSIVES[pid]["max"]):
			pool.append({"type": "passive", "id": pid, "w": 1.35})
	# 本职业的专属技能线：只对该职业出现在卡池里
	for sd in GameContent.HERO_SKILLS.get(hero_id, []):
		var sid := String(sd["id"])
		if player.skill_lv(sid) < int(sd["max"]):
			pool.append({"type": "skill", "id": sid, "w": 1.2})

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
				"desc": String(p["desc"]),
				"detail": ("%s · 上限 %d 级" % [String(p["detail_per"]), int(p["max"])]) if p.has("detail_per") else ("上限 %d 级" % int(p["max"])),
			}
		"skill":
			var sd: Dictionary = {}
			for cand in GameContent.HERO_SKILLS[hero_id]:
				if String(cand["id"]) == id:
					sd = cand
					break
			var lv3 := player.skill_lv(id)
			var per := String(sd.get("detail_per", ""))
			var detail := ("%s · 上限 %d 级" % [per, int(sd["max"])]) if per != "" else ("上限 %d 级" % int(sd["max"]))
			return {
				"type": type, "id": id, "glyph": sd["glyph"], "color": sd["color"],
				"title": "专属 · %s" % String(sd["name"]), "subtitle": "等级 %d → %d" % [lv3, lv3 + 1],
				"desc": String(sd["desc"]), "detail": detail,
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


## 卡面数值项的显示格式：整数 / 百分比 / 秒 / 普通数值（标签取自武器表的 stat_text）
const STAT_KIND := {
	"count": "int", "pierce": "int", "chains": "int", "hits": "int", "falls": "int", "waves": "int",
	"slow": "pct", "cooldown": "sec", "duration": "sec", "tick": "sec",
}


func _fmt_stat(key: String, v: float) -> String:
	match String(STAT_KIND.get(key, "num")):
		"int":
			return str(int(round(v)))
		"pct":
			return "%d%%" % int(round(v * 100.0))
		"sec":
			return "%ss" % GameContent.shorten(v)
		_:
			return GameContent.shorten(v)


func _weapon_detail(id: String, lv: int) -> String:
	var w: Dictionary = GameContent.WEAPONS[id]
	var s := GameContent.weapon_stats(id, lv)
	var labels: Dictionary = w.get("stat_text", {})
	var parts: Array = []
	for k in labels.keys():
		var ks := String(k)
		if not s.has(ks):
			continue
		if ks == "cooldown" and float(s[ks]) <= 0.0:
			continue
		parts.append("%s %s" % [String(labels[k]), _fmt_stat(ks, float(s[ks]))])
	return "｜".join(parts)


func _weapon_diff(id: String, from_lv: int, to_lv: int) -> String:
	var w: Dictionary = GameContent.WEAPONS[id]
	var a := GameContent.weapon_stats(id, from_lv)
	var b := GameContent.weapon_stats(id, to_lv)
	var labels: Dictionary = w.get("stat_text", {})
	var parts: Array = []
	for k in labels.keys():
		var ks := String(k)
		if not a.has(ks) or not b.has(ks):
			continue
		var va := float(a[ks])
		var vb := float(b[ks])
		# 显示出来一模一样的（冷却只差 0.05 秒之类）就不列了，免得出现"0.9s→0.9s"
		var sa := _fmt_stat(ks, va)
		var sb := _fmt_stat(ks, vb)
		if sa == sb:
			continue
		parts.append("%s %s→%s" % [String(labels[k]), sa, sb])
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
		return
	# 主动技能：Q / E（备用键 J / K）
	if state == "playing":
		if event.is_action_pressed("active_1"):
			use_active(0)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("active_2"):
			use_active(1)
			get_viewport().set_input_as_handled()


## 玩家读取虚拟摇杆方向（触屏/鼠标拖动；无摇杆输入时 player 回退键盘）
func touch_dir() -> Vector2:
	return touch_controls.joy if touch_controls != null else Vector2.ZERO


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
		"loadout": " · ".join(parts), "endless": endless, "wave": wave,
	}
	GameData.record_result(result)
	if autoplay:
		print("[SIM] end t=%.1f wave=%d kills=%d lv=%d gold=%d win=%s retreat=%s" % [
			elapsed, wave, kills, level, gold_earned, str(win), str(retreat_flag)])
		if OS.get_cmdline_args().has("--simquit"):
			get_tree().quit()
			return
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
		print("[SIM] t=%.0f w=%d lv=%d kills=%d hp=%.0f/%.0f enemies=%d weapons=%d gold=%d recycled=%d act=%d/%d fps=%d" % [
			elapsed, wave, level, kills, player.hp, player.max_hp, enemies.size(), player.weapon_order.size(), gold_earned, recycled,
			int(active_charges[0]), int(active_charges[1]), Engine.get_frames_per_second()
		])
	if player == null or not player.alive:
		return


## autoplay 的选卡：近似一个普通玩家——优先升武器，其次新武器 / 专属技能 / 被动，残血才拿治疗
func _autoplay_pick_index() -> int:
	var best := 0
	var best_w := -1.0
	for i in current_cards.size():
		var c: Dictionary = current_cards[i]
		var w := 1.0
		match String(c.get("type", "")):
			"weapon_up":
				w = 3.0
			"weapon_new":
				w = 2.2
			"skill":
				w = 1.9
			"passive":
				w = 1.5
			"heal":
				w = 2.4 if player.hp < player.max_hp * 0.45 else 0.15
			"gold":
				w = 0.4
		w *= rng.randf_range(0.7, 1.3)
		if w > best_w:
			best_w = w
			best = i
	return best


## 最近的一颗掉落（宝石 / 魂晶），autoplay 用来顺手捡地上掉落
func _nearest_pickup(pos: Vector2, max_range: float) -> Node2D:
	var best: Node2D = null
	var best_d := max_range * max_range
	for p in pickups:
		if not is_instance_valid(p):
			continue
		var d: float = pos.distance_squared_to(p.position)
		if d < best_d:
			best_d = d
			best = p
	return best


## 简单避障：想要的移动方向上叠一层近身敌人的排斥力（模拟真人不会直挺挺撞进怪堆）
func _autopilot_avoid(desired: Vector2) -> Vector2:
	var push := Vector2.ZERO
	for e in neighbors(player.position, 120.0):
		if not is_instance_valid(e) or e.dead:
			continue
		var d: Vector2 = player.position - e.position
		var dist := d.length()
		var safe := 58.0 + float(e.radius)
		if dist < safe and dist > 0.1:
			push += d / dist * (1.0 - dist / safe)
	if push.length_squared() > 0.01:
		return (desired.normalized() + push * 1.7).normalized()
	return desired


func autopilot_dir() -> Vector2:
	if _test_stand:
		return Vector2.ZERO
	var nearest: Node2D = nearest_enemy(player.position, 6000.0)
	# 优先捡近处的掉落（模拟真人边走边清地上的宝石/魂晶）：不捡的话经验全堆在地上，
	# 高密度波次里等级会被严重低估
	var pk: Node2D = _nearest_pickup(player.position, 480.0)
	if pk != null:
		var pv: Vector2 = pk.position - player.position
		var pd := pv.length()
		# 落在怪堆里的掉落不硬捡（真人也不会为了颗宝石往怪堆里钻）
		if pd > 22.0 and _pickup_safe(pk):
			return _autopilot_avoid(pv / pd)
	if nearest == null:
		return Vector2.ZERO
	var to_e: Vector2 = nearest.position - player.position
	var dist := to_e.length()
	if dist > 150.0:
		return _autopilot_avoid(to_e / maxf(dist, 0.001))
	# 贴脸时绕圈，选怪少的一侧；离得太近再往外带一点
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
	var out := perp * (1.0 if left <= right else -1.0)
	if dist < 110.0:
		out += (-to_e / maxf(dist, 0.001)) * (1.0 - dist / 110.0) * 1.3
	return _autopilot_avoid(out)


## 掉落点周围 110px 内敌人不超过 2 只才算安全，可以去捡
func _pickup_safe(pk: Node2D) -> bool:
	var n := 0
	for e in neighbors(pk.position, 110.0):
		if is_instance_valid(e) and not e.dead:
			n += 1
			if n > 2:
				return false
	return true
