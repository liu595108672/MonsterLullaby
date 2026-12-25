class_name PauseOverlay
extends Control

## 暂停菜单：继续 / 音量滑条 / 屏幕震动 / 放弃本局。

var world: Node = null
var stats_label: Label
var sfx_slider: HSlider
var sfx_pct: Label
var music_slider: HSlider
var music_pct: Label
var shake_btn: Button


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
	panel.position = Vector2(-220, -215)
	panel.custom_minimum_size = Vector2(440, 430)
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

	var sfx_row := _slider_row("音效", GameData.sfx_volume)
	v.add_child(sfx_row["row"])
	sfx_slider = sfx_row["slider"]
	sfx_pct = sfx_row["pct"]
	sfx_slider.value_changed.connect(_on_sfx_changed)

	var music_row := _slider_row("音乐", GameData.music_volume)
	v.add_child(music_row["row"])
	music_slider = music_row["slider"]
	music_pct = music_row["pct"]
	music_slider.value_changed.connect(_on_music_changed)

	shake_btn = UITheme.button("", 18)
	shake_btn.pressed.connect(_toggle_shake)
	v.add_child(shake_btn)

	var retreat := UITheme.button("放弃本局 · 返回营地", 18)
	retreat.pressed.connect(func(): world.retreat())
	v.add_child(retreat)

	var tip := UITheme.label("ESC 继续 · WASD / 方向键移动 · Q / E 主动技能", 14, Color(0.62, 0.57, 0.48))
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(tip)


## 一行设置项：名称 + 滑条 + 百分比。
func _slider_row(label_text: String, value: float) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var lab := UITheme.label(label_text, 18, Color(0.85, 0.80, 0.70))
	lab.custom_minimum_size = Vector2(56, 0)
	row.add_child(lab)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = value
	slider.custom_minimum_size = Vector2(180, 24)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(slider)
	var pct := UITheme.label("%d%%" % int(round(value * 100.0)), 16, Color(0.90, 0.84, 0.72))
	pct.custom_minimum_size = Vector2(46, 0)
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(pct)
	return {"row": row, "slider": slider, "pct": pct}


func open() -> void:
	visible = true
	_refresh_labels()


func close() -> void:
	visible = false


func _refresh_labels() -> void:
	sfx_pct.text = "%d%%" % int(round(GameData.sfx_volume * 100.0))
	music_pct.text = "%d%%" % int(round(GameData.music_volume * 100.0))
	shake_btn.text = "屏幕震动：%s" % ("开" if GameData.shake_on else "关")
	if world != null:
		stats_label.text = "时间 %s · 击杀 %d · 等级 %d · 魂晶 %d" % [
			UITheme.format_time(float(world.get("elapsed"))),
			int(world.get("kills")), int(world.get("level")), int(world.get("gold_earned"))
		]


func _on_sfx_changed(v: float) -> void:
	GameData.sfx_volume = v
	GameData.save_game()
	sfx_pct.text = "%d%%" % int(round(v * 100.0))
	Sfx.play("ui", -8.0, 1.0, 0.0)   # 拖动即试听


func _on_music_changed(v: float) -> void:
	GameData.music_volume = v
	GameData.save_game()
	music_pct.text = "%d%%" % int(round(v * 100.0))
	GameData.music_on = v > 0.001
	Sfx.apply_music_volume()


func _toggle_shake() -> void:
	GameData.shake_on = not GameData.shake_on
	GameData.save_game()
	_refresh_labels()
