class_name FXSlash
extends Node2D

## 弧形刀气：纯绘制，跟随随时间收束。

var angle := 0.0
var radius := 90.0
var arc := 2.0
var color := Color("eadfc0")
var t := 0.0
var life := 0.22


func setup(pos: Vector2, p_angle: float, p_radius: float, p_arc: float, p_color: Color) -> void:
	position = pos
	angle = p_angle
	radius = p_radius
	arc = p_arc
	color = p_color
	z_index = 25
	rotation = angle


func _process(delta: float) -> void:
	t += delta
	if t >= life:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var k := clampf(t / life, 0.0, 1.0)
	var a0 := -arc * 0.5 + arc * 0.5 * k
	var a1 := arc * 0.5
	var r := radius * (0.86 + 0.16 * k)
	var w := 14.0 * (1.0 - k) + 2.0
	draw_arc(Vector2.ZERO, r, a0, a1, 28, Color(color, 0.75 * (1.0 - k)), w)
	draw_arc(Vector2.ZERO, r * 0.94, a0, a1, 28, Color(1, 1, 1, 0.45 * (1.0 - k)), maxf(1.0, w * 0.3))
	draw_arc(Vector2.ZERO, r * 1.06, a0, a1, 28, Color(color, 0.22 * (1.0 - k)), 2.0)
