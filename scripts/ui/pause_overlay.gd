class_name PauseOverlay
extends Control

## 暂停菜单。

var world: Node = null
var stats_label: Label
var sfx_btn: Button
var music_btn: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.theme()
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.03, 0.04, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-220, -190)
	panel.custom_minimum_size = Vector2(440, 380)
	panel.add_theme_stylebox_override("panel", UITheme.panel(Color(0.10, 0.088, 0.078, 0.98), 8, Color(0.45, 0.38, 0.28, 1.0), 2))
	add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.set("theme_override_constants/margin_left", 30)
	panel.add_child(v)

	var title := UITheme.title("暂停", 34, Color(0.96, 0.91, 0.80))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)

	stats_label = UITheme.label("", 16, Color(0.80, 0.75, 0.65))
	stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(stats_label)
	v.add_child(UITheme.spacer(6))

	var resume := UITheme.button("继续游戏", 20)
	resume.pressed.connect(func(): world.toggle_pause(false))
	v.add_child(resume)

	sfx_btn = UITheme.button("音效：开", 18)
	sfx_btn.pressed.connect(_toggle_sfx)
	v.add_child(sfx_btn)

	music_btn = UITheme.button("音乐：开", 18)
	music_btn.pressed.connect(_toggle_music)
	v.add_child(music_btn)

	var retreat := UITheme.button("放弃本局 · 返回营地", 18)
	retreat.pressed.connect(func(): world.retreat())
	v.add_child(retreat)

	var tip := UITheme.label("ESC 继续 · WASD / 方向键移动", 14, Color(0.62, 0.57, 0.48))
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(tip)


func open() -> void:
	visible = true
	_refresh_labels()


func close() -> void:
	visible = false


func _refresh_labels() -> void:
	sfx_btn.text = "音效：%s" % ("开" if GameData.sfx_on else "关")
	music_btn.text = "音乐：%s" % ("开" if GameData.music_on else "关")
	if world != null:
		stats_label.text = "时间 %s · 击杀 %d · 等级 %d · 魂晶 %d" % [
			UITheme.format_time(float(world.get("elapsed"))),
			int(world.get("kills")), int(world.get("level")), int(world.get("gold_earned"))
		]


func _toggle_sfx() -> void:
	GameData.sfx_on = not GameData.sfx_on
	GameData.save_game()
	_refresh_labels()


func _toggle_music() -> void:
	GameData.music_on = not GameData.music_on
	GameData.save_game()
	Sfx.refresh_settings()
	_refresh_labels()
