extends Control

## 主菜单。

var help_panel: Control
var debug_btn: Button
var gold_label: Label
var endless_panel: Control
var board_box: VBoxContainer


func _ready() -> void:
	theme = UITheme.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	Sfx.start_music()


func _build() -> void:
	var bg_path := "res://assets/sprites/title_bg.png"
	if ResourceLoader.exists(bg_path):
		var bg := TextureRect.new()
		bg.texture = load(bg_path)
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bg)
	else:
		var fallback := ColorRect.new()
		fallback.color = Color("1a1512")
		fallback.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(fallback)

	var shade := ColorRect.new()
	shade.color = Color(0.04, 0.03, 0.03, 0.52)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	var grad := TextureRect.new()
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.025, 0.018, 0.022, 0.92))
	g.set_color(1, Color(0.025, 0.018, 0.022, 0.0))
	gt.gradient = g
	gt.width = 512
	gt.height = 8
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(1, 0)
	grad.texture = gt
	grad.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	grad.stretch_mode = TextureRect.STRETCH_SCALE
	grad.set_anchors_preset(Control.PRESET_TOP_LEFT)
	grad.size = Vector2(700, 720)
	grad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(grad)

	var col := VBoxContainer.new()
	col.position = Vector2(92, 132)
	col.add_theme_constant_override("separation", 6)
	col.custom_minimum_size = Vector2(460, 0)
	add_child(col)

	var t1 := UITheme.title("怪物安眠曲", 68, Color(0.97, 0.92, 0.81))
	col.add_child(t1)
	var t2 := UITheme.label("Monster Lullaby · 地牢幸存者", 26, Color("c8a24a"))
	col.add_child(t2)
	var t3 := UITheme.label("水彩绘本风 · 割草肉鸽", 17, Color(0.78, 0.73, 0.63))
	col.add_child(t3)
	col.add_child(UITheme.spacer(34))

	var start := _menu_button("开始冒险", 24, func(): _go_mode("res://scenes/prep.tscn", "normal"))
	col.add_child(start)
	var endless := _menu_button("无尽模式", 20, _toggle_endless)
	col.add_child(endless)
	var altar := _menu_button("圣坛 · 永久强化", 20, func(): _go("res://scenes/altar.tscn"))
	col.add_child(altar)
	var help := _menu_button("玩法说明", 20, _toggle_help)
	col.add_child(help)
	var quit := _menu_button("退出游戏", 20, func(): get_tree().quit())
	col.add_child(quit)

	# 底部存档信息
	var info := HBoxContainer.new()
	info.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	info.position = Vector2(92, -62)
	info.add_theme_constant_override("separation", 26)
	add_child(info)
	gold_label = UITheme.label("魂晶 %d" % GameData.gold, 17, Color("d9b45a"))
	info.add_child(gold_label)
	var wins := UITheme.label("通关 %d 次" % GameData.wins, 17, Color(0.82, 0.76, 0.65))
	info.add_child(wins)
	var best := UITheme.label("最佳生存 %s" % UITheme.format_time(GameData.best_time), 17, Color(0.82, 0.76, 0.65))
	info.add_child(best)
	var eb := GameData.best_endless()
	if not eb.is_empty():
		var eb_label := UITheme.label("无尽最佳 第 %d 波 · %s" % [int(eb.get("wave", 1)), UITheme.format_time(float(eb.get("time", 0.0)))], 17, Color(0.80, 0.72, 0.92))
		info.add_child(eb_label)

	var ver := UITheme.label("v0.20.2 · Godot 4.7 · 深度性能优化：动作LOD/图元瘦身/敌量下调 · Web 右下角有 FPS 读数", 13, Color(0.55, 0.50, 0.44))
	ver.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.position = Vector2(-460, -46)
	ver.custom_minimum_size = Vector2(420, 0)
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(ver)

	# 调试模式开关：一键把魂晶与全部永久强化拉满（开之前先备份原存档，关掉即恢复）
	debug_btn = UITheme.button("", 14)
	debug_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	debug_btn.position = Vector2(-252, -88)
	debug_btn.size = Vector2(220, 34)
	debug_btn.custom_minimum_size = Vector2(220, 34)
	debug_btn.tooltip_text = "开启后魂晶、圣坛强化、遗物、星盘全部拉满；原存档会先备份，关掉即恢复"
	debug_btn.pressed.connect(_toggle_debug)
	add_child(debug_btn)
	_refresh_debug()

	_build_help()
	_build_endless()


func _refresh_debug() -> void:
	var on := GameData.debug_mode
	debug_btn.text = "调试模式：开（已拉满）" if on else "调试模式：关"
	debug_btn.add_theme_color_override("font_color", Color("e3c273") if on else Color(0.58, 0.54, 0.48))
	gold_label.text = "魂晶 %d" % GameData.gold


func _toggle_debug() -> void:
	GameData.set_debug_mode(not GameData.debug_mode)
	_refresh_debug()
	if GameData.debug_mode:
		Sfx.play("levelup", -8.0, 1.2, 0.05)
	else:
		Sfx.play("ui", -8.0, 1.0)


func _menu_button(text: String, size: int, cb: Callable) -> Button:
	var b := UITheme.button(text, size)
	b.custom_minimum_size = Vector2(300, 50)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(func():
		Sfx.play("ui", -6.0, 1.0, 0.05)
		cb.call()
	)
	b.mouse_entered.connect(func(): Sfx.play("ui", -22.0, 1.4, 0.03))
	return b


func _go(path: String) -> void:
	get_tree().change_scene_to_file(path)


func _go_mode(path: String, m: String) -> void:
	GameData.mode = m
	get_tree().change_scene_to_file(path)


func _build_help() -> void:
	help_panel = Control.new()
	help_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	help_panel.visible = false
	help_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(help_panel)

	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.03, 0.85)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	help_panel.add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-360, -238)
	panel.custom_minimum_size = Vector2(720, 0)
	panel.add_theme_stylebox_override("panel", UITheme.panel(Color(0.105, 0.092, 0.082, 0.985), 10, Color(0.46, 0.38, 0.28, 1.0), 2))
	help_panel.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 38)
	margin.add_theme_constant_override("margin_right", 38)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 26)
	panel.add_child(margin)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	margin.add_child(v)

	var title := UITheme.label("玩法说明", 30, Color("e3c273"))
	v.add_child(title)
	v.add_child(UITheme.hline(644))

	var rows := GridContainer.new()
	rows.columns = 2
	rows.add_theme_constant_override("h_separation", 24)
	rows.add_theme_constant_override("v_separation", 13)
	v.add_child(rows)
	var tips := [
		["移动", "WASD 或方向键，武器全自动开火，你只管跑位。"],
		["升级", "拾取蓝色经验宝石，升级后三选一（键盘 1 / 2 / 3 或点击）。"],
		["武器", "最多带 6 把武器，每把 5 级；被动最多叠 5 级。"],
		["魂晶", "击杀掉落的金色结晶，局末结算，可在圣坛买永久强化。"],
		["通关", "撑过 5 分钟，击杀从地里爬出来的 BOSS。"],
		["暂停", "ESC，可随时继续或放弃本局。"],
	]
	for t in tips:
		var k := UITheme.label(String(t[0]), 17, Color("d9b45a"))
		k.custom_minimum_size = Vector2(64, 0)
		rows.add_child(k)
		var d := UITheme.label(String(t[1]), 17, Color(0.88, 0.83, 0.73))
		d.custom_minimum_size = Vector2(540, 0)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rows.add_child(d)

	v.add_child(UITheme.spacer(6))
	var close_wrap := CenterContainer.new()
	v.add_child(close_wrap)
	var close := UITheme.button("知 道 了", 20)
	close.custom_minimum_size = Vector2(260, 48)
	close.pressed.connect(func():
		Sfx.play("ui", -6.0)
		help_panel.visible = false
	)
	close_wrap.add_child(close)


func _toggle_help() -> void:
	help_panel.visible = not help_panel.visible


# ------------------------------------------------------------------ 无尽模式面板（规则 + 榜单）
func _build_endless() -> void:
	endless_panel = Control.new()
	endless_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	endless_panel.visible = false
	endless_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(endless_panel)

	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.03, 0.85)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	endless_panel.add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-390, -326)
	panel.custom_minimum_size = Vector2(780, 0)
	panel.add_theme_stylebox_override("panel", UITheme.panel(Color(0.105, 0.092, 0.082, 0.985), 10, Color(0.46, 0.38, 0.28, 1.0), 2))
	endless_panel.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 20)
	panel.add_child(margin)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	margin.add_child(v)

	var head := HBoxContainer.new()
	v.add_child(head)
	var title := UITheme.label("无尽模式", 30, Color("e3c273"))
	head.add_child(title)
	var sub := UITheme.label("连战三座地牢 · 波次不停，直到倒下", 15, Color(0.72, 0.67, 0.58))
	sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sub.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	head.add_child(sub)
	v.add_child(UITheme.hline(708))

	var rules := [
		"每 20 秒推进 1 波：1–10 波 腐旧地牢 → 11–20 波 荒芜墓园 → 21–30 波 熔火深渊，30 波后进入下一轮循环。",
		"每座地牢第 5 波：2 只精英；第 10 波：3 只精英 + BOSS（击败 BOSS 不结束对局）。",
		"波次越深，敌人的血量、移速、每波数量与同屏上限持续攀升——直到把你淹没。",
		"倒下或撤退即结算：按生存时间录入下方榜单（前 10 名），魂晶照常结算。",
	]
	for r in rules:
		var rl := UITheme.label(r, 14, Color(0.86, 0.81, 0.71))
		rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rl.custom_minimum_size = Vector2(708, 0)
		v.add_child(rl)

	v.add_child(UITheme.spacer(2))
	var bhead := HBoxContainer.new()
	v.add_child(bhead)
	var bl := UITheme.label("无尽榜单", 18, Color("d9b45a"))
	bhead.add_child(bl)
	var bls := UITheme.label("按生存时间排序 · 调试模式不计入", 12, Color(0.60, 0.56, 0.49))
	bls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bls.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bls.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	bhead.add_child(bls)

	board_box = VBoxContainer.new()
	board_box.add_theme_constant_override("separation", 3)
	v.add_child(board_box)

	v.add_child(UITheme.spacer(4))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	v.add_child(row)
	var go := UITheme.button("开 始 无 尽 挑 战", 20)
	go.custom_minimum_size = Vector2(260, 46)
	go.add_theme_stylebox_override("normal", UITheme.panel(Color(0.24, 0.16, 0.30, 0.98), 6, Color("b79ad0"), 2))
	go.add_theme_stylebox_override("hover", UITheme.panel(Color(0.34, 0.22, 0.42, 1.0), 6, Color("d4bce8"), 3))
	go.pressed.connect(func():
		Sfx.play("ui", -4.0, 0.9)
		_go_mode("res://scenes/prep.tscn", "endless")
	)
	row.add_child(go)
	var close := UITheme.button("返 回", 18)
	close.custom_minimum_size = Vector2(140, 46)
	close.pressed.connect(func():
		Sfx.play("ui", -6.0)
		endless_panel.visible = false
	)
	row.add_child(close)


func _board_row(a: String, b: String, c: String, d: String, e: String, col: Color, sz: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var specs := [
		[a, 48, HORIZONTAL_ALIGNMENT_CENTER], [b, 140, HORIZONTAL_ALIGNMENT_LEFT],
		[c, 112, HORIZONTAL_ALIGNMENT_CENTER], [d, 110, HORIZONTAL_ALIGNMENT_CENTER],
		[e, 120, HORIZONTAL_ALIGNMENT_RIGHT],
	]
	for i in specs.size():
		var sp: Array = specs[i]
		var l := UITheme.label(String(sp[0]), sz, col)
		l.custom_minimum_size = Vector2(float(sp[1]), 0)
		l.horizontal_alignment = int(sp[2])
		if i == specs.size() - 1:
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
	return row


func _refresh_endless_board() -> void:
	if board_box == null:
		return
	for c in board_box.get_children():
		c.queue_free()
	if GameData.endless_board.is_empty():
		var e := UITheme.label("暂无记录 —— 去写下第一条吧。", 15, Color(0.66, 0.61, 0.52))
		board_box.add_child(e)
		return
	board_box.add_child(_board_row("名次", "角色", "到达波次", "生存时间", "击杀", Color(0.58, 0.54, 0.47), 12))
	for i in GameData.endless_board.size():
		var rec: Dictionary = GameData.endless_board[i]
		var hid := String(rec.get("hero", "knight"))
		var hname := String(GameContent.HEROES.get(hid, {}).get("name", hid))
		var col := Color("e3c273") if i == 0 else Color(0.82, 0.77, 0.67)
		board_box.add_child(_board_row("%d" % (i + 1), hname, "第 %d 波" % int(rec.get("wave", 1)),
			UITheme.format_time(float(rec.get("time", 0.0))), "%d" % int(rec.get("kills", 0)), col, 14))


func _toggle_endless() -> void:
	_refresh_endless_board()
	endless_panel.visible = not endless_panel.visible
