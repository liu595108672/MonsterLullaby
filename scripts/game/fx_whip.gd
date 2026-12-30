class_name FXWhip
extends Node2D

## 荆棘长鞭：朝面向方向甩出一条带着波动、随即回抽的鞭痕（伤害由武器在甩出瞬间结算）。
## 每次出手交替上下甩，避免每一下都一模一样。

var length := 260.0
var color := Color("c2cf8e")
var side := 1.0
var t := 0.0
var duration := 0.27


func _init() -> void:
	material = GameContent.fx_material()


func setup(pos: Vector2, dir: Vector2, p_length: float, p_color: Color, p_side: float) -> void:
	position = pos
	rotation = dir.angle()
	length = p_length
	color = p_color
	side = signf(p_side) if p_side != 0.0 else 1.0
	z_index = 25


func _process(delta: float) -> void:
	t += delta
	if t >= duration:
		queue_free()
		return
	queue_redraw()


## 伸展比例：前 55% 时间甩到最长，之后回抽
func _ext() -> float:
	var k := t / duration
	if k < 0.55:
		return sin(clampf(k / 0.55, 0.0, 1.0) * PI * 0.5)
	return clampf(1.0 - (k - 0.55) / 0.45, 0.0, 1.0)


func _points() -> PackedVector2Array:
	var ext := _ext()
	var pts := PackedVector2Array()
	var n := 20
	for i in n + 1:
		var f := float(i) / float(n)
		var along := f * length * ext
		var wave := sin(f * 7.5 - t * 40.0) * 13.0 * (1.0 - f) * side
		pts.append(Vector2(along, wave))
	return pts


func _draw() -> void:
	var k := clampf(t / duration, 0.0, 1.0)
	var fade := 1.0 - k * k
	var pts := _points()
	var n := pts.size() - 1
	# 外晕
	for i in n:
		var f := float(i) / float(n)
		draw_line(pts[i], pts[i + 1], Color(color, 0.36 * fade), (24.0 - 15.0 * f))
	# 主体：从握柄到梢头由粗变细
	for i in n:
		var f := float(i) / float(n)
		draw_line(pts[i], pts[i + 1], Color(color, 0.95 * fade), 13.5 - 9.5 * f)
		draw_line(pts[i], pts[i + 1], Color(1.0, 1.0, 0.92, 0.7 * fade), 3.2 - 1.6 * f)
	# 荆棘刺：每隔两节朝外侧挑一根
	for i in range(2, n - 1, 2):
		var f := float(i) / float(n)
		var tangent: Vector2 = (pts[i + 1] - pts[i - 1]).normalized()
		var normal := Vector2(-tangent.y, tangent.x) * (5.0 - 3.0 * f) * (1.0 if (i >> 1) % 2 == 0 else -1.0)
		draw_line(pts[i], pts[i] + normal, Color(color.lightened(0.25), 0.7 * fade), 1.4)
	# 梢头闪光：甩到最长的那一瞬
	var tip: Vector2 = pts[n]
	var ext := _ext()
	if ext > 0.9:
		draw_circle(tip, 14.0 * (1.0 - k) + 4.0, Color(1.0, 1.0, 0.9, 0.55 * fade))
	draw_circle(tip, 4.0, Color(1.0, 1.0, 0.92, 0.95 * fade))
