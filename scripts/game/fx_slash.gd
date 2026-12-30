class_name FXSlash
extends Node2D

## 弧形刀气：纯绘制，随时间从一侧扫到另一侧。挥击方向交替（左一下右一下），
## 刀光是"拖尾 → 前缘"渐亮的带子，外加三层残影、速度线与一圈余晖——不再是一段静止的弧。

var angle := 0.0
var radius := 90.0
var arc := 2.0
var color := Color("eadfc0")
var t := 0.0
var life := 0.22
var flip := 1.0     # 挥击方向：+1 角度递增方向扫，-1 反过来


func _init() -> void:
	material = GameContent.fx_material()


func setup(pos: Vector2, p_angle: float, p_radius: float, p_arc: float, p_color: Color, p_flip: float = 1.0) -> void:
	position = pos
	angle = p_angle
	radius = p_radius
	arc = p_arc
	color = p_color
	flip = signf(p_flip) if p_flip != 0.0 else 1.0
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
	var e := 1.0 - pow(1.0 - k, 2.0)        # 前缘先快后慢
	var lo := -arc * 0.5
	var hi := arc * 0.5
	var lead := lerpf(lo, hi, e)
	var tail := maxf(lo, lead - arc * 0.92)
	var r := radius * (0.86 + 0.16 * k)
	var fade := (1.0 - k) * (1.0 - k)
	var n := 16
	var pts := PackedVector2Array()
	for i in n + 1:
		pts.append(Vector2.from_angle(lerpf(tail, lead, float(i) / float(n)) * flip) * r)
	for i in n:
		var f := float(i) / float(n)
		# 外层柔光
		draw_line(pts[i], pts[i + 1], Color(color, 0.28 * fade * (0.25 + 0.75 * f)), 32.0 * (0.35 + 0.65 * f) * (1.0 - 0.5 * k))
		# 主体
		draw_line(pts[i], pts[i + 1], Color(color, 0.95 * fade * (0.15 + 0.85 * f)), 16.0 * (0.3 + 0.7 * f))
		# 白刃
		draw_line(pts[i], pts[i + 1], Color(1.0, 1.0, 0.97, 0.7 * fade * (0.2 + 0.8 * f)), 4.2)
	# 前缘附近三条放射状速度线
	for j in 3:
		var a := (lead - flip * (0.05 + 0.11 * float(j)))
		draw_line(Vector2.from_angle(a) * r * (0.74 - 0.05 * float(j)), Vector2.from_angle(a) * r * (1.14 - 0.03 * float(j)),
			Color(1.0, 1.0, 1.0, 0.5 * fade), 2.0)
	# 余晖：整段弧淡淡留一下
	draw_arc(Vector2.ZERO, r * 1.04, lo, hi, 28, Color(color, 0.24 * fade), 3.0)
