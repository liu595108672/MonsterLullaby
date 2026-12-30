class_name FXSoul
extends Node2D

## 死亡魂光：一小团淡光摇曳着上升、消散（替代原来孤零零的一朵火花）。

var life := 0.8
var t := 0.0
var color := Color(0.86, 0.90, 0.98)
var ph := 0.0
var rise := 52.0


func _init() -> void:
	material = GameContent.fx_material()


func setup(pos: Vector2, p_color: Color = Color(0.86, 0.90, 0.98), p_rise: float = 52.0, p_life: float = 0.8) -> void:
	position = pos
	color = p_color
	rise = p_rise
	life = p_life
	ph = randf() * TAU
	z_index = 29


func _process(delta: float) -> void:
	t += delta
	if t >= life:
		queue_free()
		return
	queue_redraw()


func _offset(k: float) -> Vector2:
	return Vector2(sin(k * 5.0 + ph) * 7.0 * k, -rise * (1.0 - pow(1.0 - k, 1.6)))


func _draw() -> void:
	var k := clampf(t / life, 0.0, 1.0)
	var a := (1.0 - k) * minf(1.0, k * 8.0 + 0.2)
	var p := _offset(k)
	# 拖尾：沿轨迹往回取三个点
	for i in 3:
		var kb := maxf(0.0, k - 0.07 * float(i + 1))
		var pb := _offset(kb)
		draw_circle(pb, 6.0 - 1.4 * float(i), Color(color, a * (0.4 - 0.1 * float(i))))
	draw_circle(p, 14.0, Color(color, a * 0.3))
	draw_circle(p, 6.0, Color(color, a * 0.9))
	draw_circle(p, 2.6, Color(1.0, 1.0, 1.0, a))
