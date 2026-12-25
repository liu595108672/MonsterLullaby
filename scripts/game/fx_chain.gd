class_name FXChain
extends Node2D

## 雷霆锁链：预生成折线，短暂闪烁。

var segments: Array = []
var t := 0.0
var life := 0.22
var color := Color("b7c6e6")


func setup(start: Vector2, points: Array, p_color: Color) -> void:
	position = start
	color = p_color
	z_index = 26
	var from := Vector2.ZERO
	for p in points:
		var to: Vector2 = p - start
		segments.append(_jagged(from, to))
		from = to


func _jagged(a: Vector2, b: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var steps := 5
	var dir := (b - a)
	var n := Vector2(-dir.y, dir.x).normalized()
	for i in steps + 1:
		var f := float(i) / float(steps)
		var p := a + dir * f
		if i > 0 and i < steps:
			p += n * randf_range(-9.0, 9.0)
		out.append(p)
	return out


func _process(delta: float) -> void:
	t += delta
	if t >= life:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var k := clampf(t / life, 0.0, 1.0)
	var a := 1.0 - k
	for seg in segments:
		draw_polyline(seg, Color(color, 0.30 * a), 7.0)
		draw_polyline(seg, Color(color, 0.85 * a), 2.5)
		draw_polyline(seg, Color(1, 1, 1, 0.7 * a), 1.0)
