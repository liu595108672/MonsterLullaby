extends Control

## 主菜单。

var help_panel: Control
var debug_btn: Button
var gold_label: Label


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

	var start := _menu_button("开始冒险", 24, func(): _go("res://scenes/prep.tscn"))
	col.add_child(start)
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

	var ver := UITheme.label("v0.12.1 · Godot 4.7 · 自动攻击 / 站桩也能打赢前面的怪", 13, Color(0.55, 0.50, 0.44))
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
		["通关", "撑过 8 分钟，击杀从地里爬出来的 BOSS。"],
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
