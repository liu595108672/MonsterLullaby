class_name FXRing
extends Node2D

## 通用圆环：扩散（冲击 / 升级 / 拾取）或收缩（落点预警标记）。
## squash < 1 时压成贴地的椭圆。

var r0 := 8.0
var r1 := 90.0
var duration := 0.35
var color := Color("eadfc0")
var width := 4.0
var squash := 1.0
var fill := 0.0        # 起始填充透明度（随时间衰减到 0）
var shrink := false    # true：从 r1 收缩到 r0（落点预警）
var dashed := false    # 预警标记用虚线
var star := false      # 画成四角星芒（暴击用）
var t := 0.0


func _init() -> void:
	material = GameContent.fx_material()


func setup(pos: Vector2, p_r0: float, p_r1: float, p_duration: float, p_color: Color, p_width: float = 4.0, p_squash: float = 1.0) -> void:
	position = pos
	r0 = p_r0
	r1 = p_r1
	duration = maxf(0.05, p_duration)
	color = p_color
	width = p_width
	squash = p_squash
	z_index = 27


func _process(delta: float) -> void:
	t += delta
	if t >= duration:
		queue_free()
		return
	queue_redraw()


func radius_now() -> float:
	var k := clampf(t / duration, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - k, 2.2)   # 先快后慢
	if shrink:
		return lerpf(r1, r0, e)
	return lerpf(r0, r1, e)


func _draw() -> void:
	var k := clampf(t / duration, 0.0, 1.0)
	var r := radius_now()
	var a := (1.0 - k) if not shrink else (0.35 + 0.65 * k)
	if star:
		var pts := PackedVector2Array()
		for i in 8:
			var ang := TAU * float(i) / 8.0 - PI * 0.5
			var rr := r * (1.0 if i % 2 == 0 else 0.24)
			pts.append(Vector2.from_angle(ang) * rr)
		draw_circle(Vector2.ZERO, r * 0.48, Color(1.0, 0.97, 0.86, 0.32 * a))
		draw_colored_polygon(pts, Color(1.0, 0.97, 0.88, 0.85 * a))
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, squash))
	if fill > 0.0:
		draw_circle(Vector2.ZERO, r, Color(color, fill * (1.0 - k)))
	if dashed:
		var n := 12
		var step := TAU / float(n)
		var rot := t * 1.6
		for i in n:
			var a0 := rot + step * float(i)
			draw_arc(Vector2.ZERO, r, a0, a0 + step * 0.55, 4, Color(color, a), width)
		# 中心十字
		draw_line(Vector2(-r * 0.22, 0.0), Vector2(r * 0.22, 0.0), Color(color, a * 0.7), 1.5)
		draw_line(Vector2(0.0, -r * 0.22), Vector2(0.0, r * 0.22), Color(color, a * 0.7), 1.5)
	else:
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 56, Color(color, a), width * (1.0 - 0.5 * k))
		draw_arc(Vector2.ZERO, r * 0.9, 0.0, TAU, 56, Color(1.0, 1.0, 1.0, 0.5 * a), maxf(1.2, width * 0.35))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
