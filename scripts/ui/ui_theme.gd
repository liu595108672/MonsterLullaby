class_name UITheme
extends RefCounted

## 统一的水彩羊皮纸风格 UI：主题、面板、文字、按钮工厂。

const INK := Color("241f1c")
const PARCHMENT := Color("e8dcc2")
const PARCHMENT_DIM := Color("b8ab92")
const GOLD := Color("c8a24a")
const GOLD_BRIGHT := Color("e3c273")
const BLOOD := Color("8c3b34")
const DARK := Color("141110")
const PANEL_BG := Color(0.115, 0.098, 0.090, 0.94)

static var _theme: Theme = null
static var _font: Font = null
static var _touch_checked := false
static var touch_mode := false     # 触屏设备：按钮加大触控目标、界面隐藏键盘提示（首次 theme() 时探测）


static func font() -> Font:
	if _font != null:
		return _font
	var path := "res://assets/fonts/cjk.otf"
	if ResourceLoader.exists(path):
		var f = load(path)
		if f is Font:
			_font = f
	if _font == null:
		_font = ThemeDB.fallback_font
	return _font


static func theme() -> Theme:
	if not _touch_checked:
		_touch_checked = true
		touch_mode = DisplayServer.is_touchscreen_available()
	if _theme != null:
		return _theme
	var t := Theme.new()
	var f := font()
	t.default_font = f
	t.default_font_size = 20

	# ---- 按钮（触屏设备上下边距加大，触控目标更好按）
	var bm := 13 if touch_mode else 9
	var normal := panel(Color(0.145, 0.120, 0.105, 0.96), 5, Color(0.45, 0.38, 0.28, 1.0), 2)
	normal.content_margin_left = 18
	normal.content_margin_right = 18
	normal.content_margin_top = bm
	normal.content_margin_bottom = bm
	var hover := panel(Color(0.22, 0.176, 0.13, 0.98), 5, GOLD, 2)
	hover.content_margin_left = 18
	hover.content_margin_right = 18
	hover.content_margin_top = bm
	hover.content_margin_bottom = bm
	var pressed := panel(Color(0.10, 0.085, 0.075, 1.0), 5, GOLD_BRIGHT, 2)
	pressed.content_margin_left = 18
	pressed.content_margin_right = 18
	pressed.content_margin_top = bm
	pressed.content_margin_bottom = bm
	var disabled := panel(Color(0.10, 0.09, 0.085, 0.8), 5, Color(0.28, 0.25, 0.22, 1.0), 2)
	disabled.content_margin_left = 18
	disabled.content_margin_right = 18
	disabled.content_margin_top = bm
	disabled.content_margin_bottom = bm

	t.set_stylebox("normal", "Button", normal)
	t.set_stylebox("hover", "Button", hover)
	t.set_stylebox("pressed", "Button", pressed)
	t.set_stylebox("disabled", "Button", disabled)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", PARCHMENT)
	t.set_color("font_hover_color", "Button", GOLD_BRIGHT)
	t.set_color("font_pressed_color", "Button", GOLD_BRIGHT)
	t.set_color("font_disabled_color", "Button", Color(0.45, 0.42, 0.38, 1.0))
	t.set_font_size("font_size", "Button", 20)

	t.set_color("font_color", "Label", PARCHMENT)
	t.set_color("default_color", "RichTextLabel", PARCHMENT)
	t.set_stylebox("panel", "PanelContainer", panel(PANEL_BG, 6, Color(0.38, 0.32, 0.24, 1.0), 2))
	t.set_font("normal_font", "RichTextLabel", f)
	t.set_font_size("normal_font_size", "RichTextLabel", 18)
	t.set_color("font_color", "ProgressBar", PARCHMENT)
	t.set_stylebox("background", "ProgressBar", panel(Color(0.08, 0.07, 0.07, 0.9), 3, Color(0.3, 0.26, 0.22, 1.0), 1))
	t.set_stylebox("fill", "ProgressBar", panel(GOLD, 3, Color(0, 0, 0, 0), 0))
	_theme = t
	return t


static func panel(bg: Color, radius: int = 6, border: Color = Color(0, 0, 0, 0), border_w: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.border_color = border
	sb.border_width_left = border_w
	sb.border_width_right = border_w
	sb.border_width_top = border_w
	sb.border_width_bottom = border_w
	return sb


static func label(text: String, size: int = 20, color: Color = PARCHMENT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func rich(text: String, size: int = 18, color: Color = PARCHMENT) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.text = text
	r.fit_content = true
	r.scroll_active = false
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_override("normal_font", font())
	r.add_theme_font_override("bold_font", font())
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_color_override("default_color", color)
	return r


static func button(text: String, size: int = 20) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", font())
	b.add_theme_font_size_override("font_size", size)
	b.focus_mode = Control.FOCUS_NONE
	return b


## 带描边的标题
static func title(text: String, size: int = 64, color: Color = PARCHMENT) -> Label:
	var l := label(text, size, color)
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.04, 0.85))
	return l


static func glyph_icon(glyph: String, color: Color, size: float) -> Control:
	var holder := Panel.new()
	holder.custom_minimum_size = Vector2(size, size)
	holder.add_theme_stylebox_override("panel", panel(color.darkened(0.72), int(size * 0.16), color, 2))
	var l := label(glyph, int(size * 0.52), color.lightened(0.45))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(l)
	return holder


static func spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func hline(width: float, color: Color = Color(0.45, 0.38, 0.28, 0.6)) -> Control:
	var c := ColorRect.new()
	c.color = color
	c.custom_minimum_size = Vector2(width, 1)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func format_time(t: float) -> String:
	var sec := int(t)
	return "%02d:%02d" % [sec / 60, sec % 60]
