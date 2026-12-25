class_name FXBeam
extends Node2D

## 审判之光：从天而降的光柱 + 落点扩散环。

var life := 0.0
var duration := 0.44
var radius := 62.0
var color := Color("f3dfa8")
var tall := 300.0


func setup(pos: Vector2, p_radius: float, p_color: Color) -> void:
	position = pos
	radius = p_radius
	color = p_color
	z_index = 23


func _process(delta: float) -> void:
	life += delta
	if life >= duration:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var k := clampf(life / duration, 0.0, 1.0)
	var a := 1.0 - k
	var a_in := minf(1.0, k * 8.0)
	var w := 22.0 * (1.0 - 0.4 * k)
	var segs := 12
	var seg_h := tall / float(segs)
	# 竖向渐变：越往上越淡
	for i in segs:
		var t0 := float(i) / float(segs)
		var al := 0.36 * (1.0 - t0 * 0.58) * a * a_in
		draw_rect(Rect2(-w * 0.5, -tall + seg_h * i, w, seg_h + 1.0), Color(color, al))
	# 核心亮线 + 两侧外晕
	draw_rect(Rect2(-w * 0.17, -tall, w * 0.34, tall), Color(1.0, 1.0, 0.96, 0.34 * a * a_in))
	draw_rect(Rect2(-w * 0.95, -tall * 0.55, w * 1.9, tall * 0.55), Color(color, 0.09 * a * a_in))
	# 落点
	var r := radius * (0.45 + 0.55 * k)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.46))
	draw_circle(Vector2.ZERO, r, Color(color, 0.26 * a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(1.0, 0.97, 0.8, 0.8 * a), 3.0)
	draw_arc(Vector2.ZERO, r * 1.18, 0.0, TAU, 48, Color(color, 0.35 * a), 2.0)
