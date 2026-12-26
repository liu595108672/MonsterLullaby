class_name FXLance
extends Node2D

## 圣光射线：瞬间贯穿一条直线（伤害由武器在发射瞬间结算），这里只画光束、速度线与余晖。
## 开头一帧最亮，随后从末端往回缩、熄灭。

var length := 520.0
var width := 26.0
var color := Color("f3dfa8")
var t := 0.0
var duration := 0.30


func setup(pos: Vector2, angle: float, p_length: float, p_color: Color, p_width: float = 26.0) -> void:
	position = pos
	rotation = angle
	length = p_length
	color = p_color
	width = p_width
	z_index = 25


func _process(delta: float) -> void:
	t += delta
	if t >= duration:
		queue_free()
		return
	queue_redraw()


func _taper(l: float, w0: float, w1: float, c: Color) -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(0.0, -w0), Vector2(l, -w1), Vector2(l, w1), Vector2(0.0, w0)]), c)


func _draw() -> void:
	var k := clampf(t / duration, 0.0, 1.0)
	var flick := 0.86 + 0.14 * sin(t * 95.0)
	var a := (1.0 - k) * flick * minf(1.0, t * 28.0)
	var l := length * (1.0 - 0.62 * k * k)   # 从末端往回缩
	# 三层：外晕 / 中层 / 核心
	_taper(l, width * 0.95, width * 0.42, Color(color, 0.24 * a))
	_taper(l, width * 0.52, width * 0.22, Color(color, 0.62 * a))
	draw_line(Vector2.ZERO, Vector2(l, 0.0), Color(1.0, 1.0, 0.96, 0.95 * a), maxf(1.2, width * 0.13))
	# 平行的速度线：让"贯穿"有方向感
	var s := width * (1.0 - 0.5 * k)
	draw_line(Vector2(l * 0.12, -s * 1.05), Vector2(l * 0.86, -s * 0.62), Color(color, 0.42 * a), 1.6)
	draw_line(Vector2(l * 0.12, s * 1.05), Vector2(l * 0.86, s * 0.62), Color(color, 0.42 * a), 1.6)
	draw_line(Vector2(l * 0.30, -s * 1.35), Vector2(l * 0.70, -s * 1.05), Color(1.0, 1.0, 0.95, 0.30 * a), 1.0)
	draw_line(Vector2(l * 0.30, s * 1.35), Vector2(l * 0.70, s * 1.05), Color(1.0, 1.0, 0.95, 0.30 * a), 1.0)
	# 枪口的闪光
	draw_circle(Vector2.ZERO, width * 1.25 * (1.0 - k), Color(1.0, 1.0, 0.95, 0.55 * a))
	draw_circle(Vector2.ZERO, width * 0.6 * (1.0 - k), Color(1.0, 1.0, 1.0, 0.9 * a))
	# 末端的炸点
	draw_circle(Vector2(l, 0.0), width * 0.75 * (1.0 - k * 0.5), Color(color, 0.55 * a))
