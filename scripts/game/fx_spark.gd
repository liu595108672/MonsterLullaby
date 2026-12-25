class_name FXSpark
extends Node2D

## 命中/死亡的小火花。

var life := 0.34
var t := 0.0
var color := Color("e8d9a8")
var dots: Array = []


func setup(pos: Vector2, p_color: Color, scale: float = 1.0) -> void:
	position = pos
	color = p_color
	z_index = 30
	for i in 7:
		var a := randf() * TAU
		dots.append({"dir": Vector2(cos(a), sin(a)), "dist": randf_range(10.0, 34.0) * scale, "r": randf_range(1.6, 3.6) * scale})


func _process(delta: float) -> void:
	t += delta
	if t >= life:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var k := clampf(t / life, 0.0, 1.0)
	var ease_k := 1.0 - pow(1.0 - k, 2.0)
	for d in dots:
		var p: Vector2 = d["dir"] * float(d["dist"]) * ease_k
		draw_circle(p, float(d["r"]) * (1.0 - k * 0.6), Color(color, 0.9 * (1.0 - k)))
	draw_circle(Vector2.ZERO, 9.0 * (1.0 - k) + 2.0, Color(color, 0.25 * (1.0 - k)))
