class_name FXAura
extends Node2D

## 熔核光环：跟着玩家走的灼烧圈，纯表现。

var target: Node2D = null
var radius := 88.0
var color := Color("d98055")
var t := 0.0
var life := 0.0   # > 0：到期自动消失（临时光环，如狂化）；0 = 跟随目标直到目标消失


func _init() -> void:
	material = GameContent.fx_material()


func setup(p_target: Node2D, p_radius: float, p_color: Color) -> void:
	target = p_target
	radius = p_radius
	color = p_color
	z_index = -1


func set_radius(r: float) -> void:
	radius = r


func _process(delta: float) -> void:
	t += delta
	if life > 0.0:
		life -= delta
		if life <= 0.0:
			queue_free()
			return
	if target == null or not is_instance_valid(target):
		queue_free()
		return
	position = target.position + Vector2(0, 5)
	queue_redraw()


func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(t * 5.2)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.55))
	# 地面热痕
	draw_circle(Vector2.ZERO, radius, Color(color, 0.16 + 0.07 * pulse))
	draw_circle(Vector2.ZERO, radius * 0.72, Color(color, 0.13 + 0.06 * pulse))
	# 主环
	draw_arc(Vector2.ZERO, radius * (0.95 + 0.05 * pulse), 0.0, TAU, 64, Color(color, 0.85), 5.0)
	draw_arc(Vector2.ZERO, radius * (0.86 + 0.05 * pulse), 0.0, TAU, 64, Color(1.0, 0.78, 0.5, 0.45), 8.0)
	# 环上游走的火星
	for i in 10:
		var ang := t * 0.9 + TAU * float(i) / 10.0
		var rr := radius * (0.78 + 0.16 * sin(t * 2.4 + float(i)))
		var p := Vector2(cos(ang), sin(ang)) * rr
		var s := 2.8 + 1.8 * sin(t * 6.0 + float(i) * 1.7)
		draw_circle(p, maxf(1.2, s), Color(1.0, 0.80, 0.52, 0.45 + 0.3 * pulse))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
