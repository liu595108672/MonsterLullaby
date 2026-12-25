class_name StarChart
extends Control

## 星盘：按「环号 + 角度」自动排布节点，连线表示前置关系，点亮状态实时刷新。

signal focused(node_id: String)
signal activated(node_id: String)

const RX := [0.0, 118.0, 208.0, 300.0, 392.0]
const RY := [0.0, 68.0, 120.0, 170.0, 212.0]
const NODE_D := 44.0
const CORE_D := 58.0

var path_id := "holy"
var color := Color("d8c07a")
var center := Vector2(500, 228)
var selected := ""
var hovered := ""

var _nodes: Array = []
var _btns: Dictionary = {}
var _pos: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(1000, 456)


func setup(p_path: String) -> void:
	path_id = p_path
	var d: Dictionary = GameContent.TREE[path_id]
	color = d["color"]
	_nodes = GameContent.tree_nodes(path_id)
	for c in get_children():
		c.queue_free()
	_btns.clear()
	_pos.clear()
	for n in _nodes:
		var id := String(n["id"])
		var ring := int(n["ring"])
		var deg := float(n["deg"])
		var r: float = float(RX[mini(ring, RX.size() - 1)])
		var ry: float = float(RY[mini(ring, RY.size() - 1)])
		var p := center + Vector2(cos(deg_to_rad(deg)) * r, -sin(deg_to_rad(deg)) * ry)
		_pos[id] = p
		_btns[id] = _make_btn(n, p)
	refresh_states()
	queue_redraw()


func _make_btn(n: Dictionary, p: Vector2) -> Button:
	var id := String(n["id"])
	var is_core := int(n["ring"]) == 0
	var d := CORE_D if is_core else NODE_D
	var b := Button.new()
	b.text = String(n["glyph"])
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(d, d)
	b.size = Vector2(d, d)
	b.position = p - Vector2(d, d) * 0.5
	b.pivot_offset = Vector2(d, d) * 0.5
	b.add_theme_font_size_override("font_size", 22 if is_core else 18)
	b.add_theme_color_override("font_color", Color(0.92, 0.87, 0.76))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.86))
	b.add_theme_color_override("font_pressed_color", Color(1.0, 0.96, 0.86))
	b.mouse_entered.connect(func():
		hovered = id
		queue_redraw()
		focused.emit(id)
	)
	b.mouse_exited.connect(func():
		if hovered == id:
			hovered = ""
			queue_redraw()
	)
	b.pressed.connect(func():
		selected = id
		queue_redraw()
		activated.emit(id)
	)
	add_child(b)
	return b


func refresh_states() -> void:
	for n in _nodes:
		var id := String(n["id"])
		var b: Button = _btns.get(id, null)
		if b == null:
			continue
		var owned := GameData.node_unlocked(id)
		var chk := GameData.node_check(id)
		var is_core := int(n["ring"]) == 0
		var rad := 999
		var bg := Color(0.13, 0.12, 0.105, 0.97)
		var border := Color(0.40, 0.36, 0.29, 1.0)
		if owned:
			bg = Color(color.r * 0.36, color.g * 0.31, color.b * 0.18, 1.0)
			border = color
		elif chk == "":
			bg = Color(0.20, 0.17, 0.13, 0.98)
			border = Color(color.r * 0.85, color.g * 0.78, color.b * 0.58, 1.0)
		else:
			bg = Color(0.12, 0.11, 0.10, 0.95)
			border = Color(0.34, 0.31, 0.26, 1.0)
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg
		sb.border_color = border
		sb.set_border_width_all(3 if owned else 2)
		sb.set_corner_radius_all(rad)
		sb.set_content_margin_all(0)
		b.add_theme_stylebox_override("normal", sb)
		var sbh := sb.duplicate() as StyleBoxFlat
		sbh.bg_color = bg.lightened(0.10)
		sbh.border_color = border.lightened(0.25)
		b.add_theme_stylebox_override("hover", sbh)
		var sbp := sb.duplicate() as StyleBoxFlat
		sbp.bg_color = bg.lightened(0.16)
		sbp.border_color = Color(1.0, 0.92, 0.70)
		b.add_theme_stylebox_override("pressed", sbp)
		b.modulate = Color(1, 1, 1, 1) if (owned or chk == "") else Color(0.86, 0.86, 0.86, 0.92)
	queue_redraw()


func _draw() -> void:
	# 背景星尘
	for i in 46:
		var ang := float(i) * 2.399963
		var rr := 60.0 + float(i) * 9.0
		var pp := center + Vector2(cos(ang) * rr, sin(ang) * rr * 0.56)
		draw_circle(pp, 1.2, Color(0.85, 0.80, 0.66, 0.10))

	# 环线
	for ring in range(1, RX.size()):
		var rx: float = RX[ring]
		var ry: float = RY[ring]
		draw_set_transform(center, 0.0, Vector2(1.0, ry / rx))
		draw_arc(Vector2.ZERO, rx, 0.0, TAU, 72, Color(0.72, 0.66, 0.52, 0.17), 1.5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 核心光晕
	var cp: Vector2 = _pos.get(GameContent.tree_core_id(path_id), center)
	var core_owned := GameData.node_unlocked(GameContent.tree_core_id(path_id))
	var glow := 0.18 if core_owned else 0.07
	for i in 4:
		draw_circle(cp, 38.0 + float(i) * 18.0, Color(color.r, color.g, color.b, glow * (1.0 - float(i) * 0.24)))

	# 连线
	for n in _nodes:
		var id := String(n["id"])
		var parent := String(n["parent"])
		if parent == "" or not _pos.has(parent):
			continue
		var a: Vector2 = _pos[parent]
		var bpt: Vector2 = _pos[id]
		var both := GameData.node_unlocked(parent) and GameData.node_unlocked(id)
		var parent_owned := GameData.node_unlocked(parent)
		var col := Color(0.34, 0.31, 0.26, 0.30)
		var w := 1.6
		if both:
			col = Color(color.r, color.g, color.b, 0.85)
			w = 2.6
		elif parent_owned:
			col = Color(color.r * 0.9, color.g * 0.85, color.b * 0.7, 0.42)
			w = 2.0
		# 端点收进来一点，别戳到圆钮中间
		var dir := (bpt - a).normalized()
		draw_line(a + dir * 18.0, bpt - dir * 18.0, col, w, true)

	# 选中框
	if selected != "" and _pos.has(selected):
		var sp: Vector2 = _pos[selected]
		var sd := 32.0 if selected != GameContent.tree_core_id(path_id) else 40.0
		draw_arc(sp, sd, 0.0, TAU, 40, Color(1.0, 0.94, 0.74, 0.95), 2.6)
