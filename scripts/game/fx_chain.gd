class_name FXChain
extends Node2D

## 雷霆锁链：折线每 0.045 秒重新抖一次（电弧会"跳"），末端渐隐。

var segments: Array = []
var joints: Array = []     # 折点（相对起点），用来重新生成抖动
var jitter_t := 0.0
var t := 0.0
var life := 0.22
var color := Color("b7c6e6")


func _init() -> void:
	material = GameContent.fx_material()


func setup(start: Vector2, points: Array, p_color: Color) -> void:
	position = start
	color = p_color
	z_index = 26
	joints.append(Vector2.ZERO)
	for p in points:
		joints.append(p - start)
	_rebuild()


func _rebuild() -> void:
	segments.clear()
	for i in joints.size() - 1:
		segments.append(_jagged(joints[i], joints[i + 1]))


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
	jitter_t += delta
	if jitter_t >= 0.045:
		jitter_t = 0.0
		_rebuild()
	queue_redraw()


func _draw() -> void:
	var k := clampf(t / life, 0.0, 1.0)
	var a := 1.0 - k
	for seg in segments:
		draw_polyline(seg, Color(color, 0.4 * a), 10.0)
		draw_polyline(seg, Color(color, 0.9 * a), 3.4)
		draw_polyline(seg, Color(1, 1, 1, 0.85 * a), 1.4)
