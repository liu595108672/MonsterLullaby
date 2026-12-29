class_name FXBurst
extends Node2D

## 打击点的爆闪组合：中心白闪 + 双重冲击环 + 放射光线 + 贴地光斑。
## 伤害结算仍由调用方负责，这里只管"炸开了"的观感。strong=true 时更大更久。

var color := Color("ef8a4a")
var radius := 80.0
var strong := false
var t := 0.0
var duration := 0.38
var rays: Array = []


func setup(pos: Vector2, p_color: Color, p_radius: float, p_strong: bool = false) -> void:
	position = pos
	color = p_color
	radius = maxf(30.0, p_radius)
	strong = p_strong
	duration = 0.52 if strong else 0.38
	z_index = 26
	for i in 12:
		rays.append({"a": TAU * float(i) / 12.0 + randf_range(-0.15, 0.15), "len": randf_range(0.6, 1.0), "w": randf_range(2.4, 4.8)})
	# 一次性粒子爆裂：火花朝四面八方飞散（CPUParticles2D，爆完随本节点一起释放）
	var pt := CPUParticles2D.new()
	pt.amount = 30 if strong else 20
	pt.lifetime = 0.55
	pt.one_shot = true
	pt.explosiveness = 1.0
	pt.spread = 180.0
	pt.gravity = Vector2.ZERO
	pt.initial_velocity_min = 140.0
	pt.initial_velocity_max = (420.0 if strong else 320.0)
	pt.scale_amount_min = 1.6
	pt.scale_amount_max = 4.2
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.98, 0.92, 1.0))
	ramp.set_color(1, Color(color, 0.0))
	pt.color_ramp = ramp
	pt.emitting = true
	add_child(pt)


func _process(delta: float) -> void:
	t += delta
	if t >= duration:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var k := clampf(t / duration, 0.0, 1.0)
	var a := 1.0 - k
	# 中心白闪：前 22% 时间炸一团
	if k < 0.22:
		var fk := k / 0.22
		draw_circle(Vector2.ZERO, radius * (0.30 + 0.50 * fk), Color(1.0, 1.0, 1.0, 0.9 * (1.0 - fk)))
		draw_circle(Vector2.ZERO, radius * (0.45 * fk + 0.15), Color(color.lightened(0.4), 0.55 * (1.0 - fk)))
	# 双重冲击环：外环快、内环亮
	var e1 := 1.0 - pow(1.0 - minf(1.0, k / 0.55), 2.2)
	var ring_a := radius * (0.25 + 0.95 * e1)
	draw_arc(Vector2.ZERO, ring_a, 0.0, TAU, 48, Color(color, 0.8 * a), 8.0 * a + 1.5)
	var e2 := 1.0 - pow(1.0 - minf(1.0, k / 0.80), 2.0)
	var ring_b := radius * (0.15 + 0.72 * e2)
	draw_arc(Vector2.ZERO, ring_b, 0.0, TAU, 48, Color(1.0, 1.0, 0.97, 0.65 * a), 2.0)
	# 放射光线：从中心甩出去，微微旋转
	var rot := k * 0.5
	for ray in rays:
		var ang: float = float(ray["a"]) + rot
		var ray0 := radius * 0.18
		var ray1 := radius * (0.25 + 0.95 * float(ray["len"]) * e1)
		draw_line(Vector2.from_angle(ang) * ray0, Vector2.from_angle(ang) * ray1, Color(color, 0.55 * a), float(ray["w"]))
		draw_line(Vector2.from_angle(ang) * ray1 * 0.6, Vector2.from_angle(ang) * ray1, Color(1.0, 1.0, 0.97, 0.4 * a), maxf(1.0, float(ray["w"]) * 0.4))
	# 贴地光斑：整段生命周期里慢慢淡掉
	draw_set_transform(Vector2(0.0, 2.0), 0.0, Vector2(1.0, 0.55))
	draw_circle(Vector2.ZERO, radius * (0.6 + 0.5 * e1), Color(color, 0.16 * a))
	draw_arc(Vector2.ZERO, radius * 1.05, 0.0, TAU, 44, Color(color, 0.4 * a), 2.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
