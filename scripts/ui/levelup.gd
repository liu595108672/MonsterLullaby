class_name LevelUpOverlay
extends Control

## 升级三选一：卡牌 + 数字键 1/2/3。

signal picked(index: int)

var world: Node = null
var row: HBoxContainer
var title_label: Label
var level_label: Label
var _cards: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.theme()
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.color = Color(0.035, 0.028, 0.026, 0.9)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	title_label = UITheme.title("获得了新的力量", 40, Color(0.98, 0.92, 0.80))
	title_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title_label.position = Vector2(-400, 54)
	title_label.custom_minimum_size = Vector2(800, 0)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(title_label)

	level_label = UITheme.label("等级 2", 18, Color(0.85, 0.78, 0.62))
	level_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	level_label.position = Vector2(-300, 112)
	level_label.custom_minimum_size = Vector2(600, 0)
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(level_label)

	row = HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_CENTER)
	row.position = Vector2(-540, -140)
	row.custom_minimum_size = Vector2(1080, 360)
	row.add_theme_constant_override("separation", 30)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(row)

	var hint_text := "点击卡牌选择强化" if UITheme.touch_mode else "按 1 / 2 / 3 或点击卡牌选择"
	var hint := UITheme.label(hint_text, 16, Color(0.70, 0.65, 0.55))
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.position = Vector2(-300, -60)
	hint.custom_minimum_size = Vector2(600, 0)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(hint)


func open(cards: Array, level: int) -> void:
	_cards = cards
	level_label.text = "等级 %d · 选择一项强化" % level
	for c in row.get_children():
		c.queue_free()
	for i in cards.size():
		row.add_child(_make_card(cards[i], i))
	visible = true
	modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.14)


func close() -> void:
	visible = false


func _make_card(card: Dictionary, index: int) -> Control:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(330, 344)
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_stylebox_override("normal", UITheme.panel(Color(0.125, 0.105, 0.095, 0.98), 8, Color(0.40, 0.34, 0.26, 1.0), 2))
	btn.add_theme_stylebox_override("hover", UITheme.panel(Color(0.18, 0.145, 0.115, 1.0), 8, Color(0.85, 0.70, 0.40, 1.0), 3))
	btn.add_theme_stylebox_override("pressed", UITheme.panel(Color(0.16, 0.13, 0.10, 1.0), 8, Color(0.95, 0.80, 0.50, 1.0), 3))
	btn.pressed.connect(func(): picked.emit(index))

	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 22
	v.offset_right = -22
	v.offset_top = 26
	v.offset_bottom = -18
	v.add_theme_constant_override("separation", 8)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(v)

	var color: Color = card["color"]
	var icon_wrap := CenterContainer.new()
	icon_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_wrap.custom_minimum_size = Vector2(0, 92)
	v.add_child(icon_wrap)
	var icon := UITheme.glyph_icon(String(card["glyph"]), color, 78)
	icon_wrap.add_child(icon)

	var title := UITheme.label(String(card["title"]), 24, Color(0.97, 0.92, 0.82))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)

	var sub := UITheme.label(String(card["subtitle"]), 16, color.lightened(0.45))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)

	v.add_child(UITheme.spacer(4))

	var desc := UITheme.rich(String(card["desc"]), 16, Color(0.82, 0.77, 0.68))
	desc.custom_minimum_size = Vector2(280, 0)
	v.add_child(desc)

	var filler := Control.new()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	filler.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(filler)

	var detail := UITheme.label(String(card["detail"]), 15, Color(0.95, 0.84, 0.55))
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.custom_minimum_size = Vector2(280, 0)
	v.add_child(detail)

	var key := UITheme.label(str(index + 1), 15, Color(0.62, 0.56, 0.46))
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(key)
	return btn


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("pick_1"):
		picked.emit(0)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pick_2"):
		picked.emit(1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pick_3"):
		picked.emit(2)
		get_viewport().set_input_as_handled()
