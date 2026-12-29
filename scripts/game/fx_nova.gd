class_name FXNova
extends Node2D

## 扩散的环形冲击（光污染版）：起爆白闪 + 三重冲击环 + 旋转放射光线 +
## 轮缘刺（style="frost" 时换成六臂冰晶）+ 环上流光 + 贴地光斑 + 到位后的余晖环。
## 环每扫过一个敌人只结算一次；slow > 0 时扫到的敌人附带减速（冰霜冲击）。

const FADE := 0.32   # 主环到位后的余晖时长

var world: Node = null
var damage := 20.0
var max_radius := 150.0
var speed := 420.0
var color := Color("d98055")
var slow := 0.0        # > 0：扫到的敌人减速这个比例
var slow_dur := 0.0
var knock := 180.0
var style := ""        # "frost"：轮缘画冰晶；其余画火舌刺
var spikes: Array = []   # 轮缘刺：{a 角度, len 相对长度, w 相对粗细}
var rays: Array = []     # 放射光线：{a 角度, len 相对长度, w 线宽}
var dots: Array = []     # 环上流光：{a 角度, sp 速度系数}
var r := 12.0
var prev_r := 0.0
var fade_t := -1.0       # >= 0：进入余晖阶段
var hit_ids: Dictionary = {}


func setup(p_world: Node, pos: Vector2, p_damage: float, p_radius: float, p_speed: float, p_color: Color, p_style: String = "") -> void:
	world = p_world
	position = pos
	damage = p_damage
	max_radius = p_radius
	speed = p_speed
	color = p_color
	style = p_style
	z_index = 24
	for i in 14:
		spikes.append({"a": TAU * float(i) / 14.0 + randf_range(-0.15, 0.15), "len": randf_range(0.10, 0.24), "w": randf_range(0.025, 0.06)})
	for i in 10:
		rays.append({"a": TAU * float(i) / 10.0 + randf_range(-0.22, 0.22), "len": randf_range(0.55, 1.0), "w": randf_range(2.4, 4.6)})
	# 起爆粒子：一圈火花从中心炸出去
	var pt := CPUParticles2D.new()
	pt.amount = 26
	pt.lifetime = 0.5
	pt.one_shot = true
	pt.explosiveness = 1.0
	pt.spread = 180.0
	pt.gravity = Vector2.ZERO
	pt.initial_velocity_min = 220.0
	pt.initial_velocity_max = 520.0
	pt.scale_amount_min = 1.8
	pt.scale_amount_max = 4.6
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.97, 0.9, 1.0))
	ramp.set_color(1, Color(color, 0.0))
	pt.color_ramp = ramp
	pt.emitting = true
	add_child(pt)

	for i in 12:
		dots.append({"a": TAU * float(i) / 12.0 + randf_range(-0.1, 0.1), "sp": randf_range(0.85, 1.3)})


func _process(delta: float) -> void:
	if fade_t >= 0.0:
		fade_t += delta
		if fade_t >= FADE:
			queue_free()
			return
		queue_redraw()
		return
	prev_r = r
	r += speed * delta
	_damage_ring()
	queue_redraw()
	if r > max_radius + 20.0:
		fade_t = 0.0


func _damage_ring() -> void:
	if world == null:
		return
	var near: Array = world.neighbors(position, r + 40.0)
	for e in near:
		if not is_instance_valid(e) or bool(e.get("dead")):
			continue
		var key: int = e.get_instance_id()
		if hit_ids.has(key):
			continue
		var d: float = position.distance_to(e.position)
		if d <= r + float(e.get("radius")) and d >= prev_r - float(e.get("radius")) - 20.0:
			hit_ids[key] = true
			world.damage_enemy(e, damage, position, knock, true, color)
			if slow > 0.0 and e.has_method("chill"):
				e.chill(1.0 - slow, slow_dur)


func _draw() -> void:
	if fade_t >= 0.0:
		# 余晖：主环停在最大半径上慢慢熄灭
		var kf := fade_t / FADE
		var af := 1.0 - kf
		draw_arc(Vector2.ZERO, max_radius, 0.0, TAU, 56, Color(color, 0.38 * af), 6.0 * af + 1.0)
		draw_arc(Vector2.ZERO, max_radius * 0.88, 0.0, TAU, 56, Color(1.0, 1.0, 1.0, 0.22 * af), 2.0)
		draw_set_transform(Vector2(0.0, 2.0), 0.0, Vector2(1.0, 0.5))
		draw_circle(Vector2.ZERO, max_radius * 0.8, Color(color, 0.10 * af))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	var k := clampf(r / maxf(max_radius, 1.0), 0.0, 1.0)
	var alpha := (1.0 - k) * 0.9
	# 起爆白闪：前 30% 扩散时间里中心炸一团
	if k < 0.30:
		var fk := k / 0.30
		draw_circle(Vector2.ZERO, max_radius * 0.5 * (0.35 + 0.65 * fk), Color(1.0, 1.0, 1.0, 0.85 * (1.0 - fk)))
		draw_circle(Vector2.ZERO, max_radius * 0.28 * (0.35 + 0.65 * fk), Color(color.lightened(0.4), 0.9 * (1.0 - fk)))
	# 贴地光斑（随环一起长大）
	draw_set_transform(Vector2(0.0, 2.0), 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, r * 0.95, Color(color, 0.11 * alpha))
	draw_arc(Vector2.ZERO, r * 0.8, 0.0, TAU, 44, Color(color, 0.30 * alpha), 5.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# 旋转放射光线：从中心伸到环外，随扩散慢慢转
	var rot := r * 0.004
	for ray in rays:
		var a: float = float(ray["a"]) + rot
		var r0 := r * 0.22
		var r1 := r * (0.55 + 0.50 * float(ray["len"]))
		draw_line(Vector2.from_angle(a) * r0, Vector2.from_angle(a) * r1, Color(color, 0.40 * alpha), float(ray["w"]))
		draw_line(Vector2.from_angle(a) * r1 * 0.65, Vector2.from_angle(a) * r1, Color(1.0, 1.0, 0.97, 0.35 * alpha), maxf(1.0, float(ray["w"]) * 0.4))
	# 轮缘装饰：火舌刺 / 六臂冰晶
	var w := 16.0 * (1.0 - k) + 3.0
	for sp in spikes:
		var sa: float = float(sp["a"]) + r * 0.0035
		var sd := Vector2.from_angle(sa)
		var p := sd * r
		var ln := float(sp["len"]) * (1.0 - 0.5 * k)
		if style == "frost":
			var arm := (11.0 + 7.0 * float(sp["len"])) * (1.0 - 0.4 * k)
			for j in 3:
				var da := sa + PI / 6.0 + PI * float(j) / 3.0
				var dv := Vector2.from_angle(da) * arm
				draw_line(p - dv, p + dv, Color(0.90, 0.97, 1.0, alpha * 0.8), 2.6)
			draw_circle(p, 2.2, Color(1.0, 1.0, 1.0, alpha * 0.9))
		else:
			draw_line(p, sd * r * (1.0 + ln), Color(color, alpha * 0.70), w * float(sp["w"]) * 3.2 + 1.0)
			draw_line(sd * r * (1.0 + ln * 0.35), sd * r * (1.0 + ln * 0.8), Color(1.0, 0.97, 0.90, alpha * 0.45), 1.2)
	# 三重冲击环
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 56, Color(color, alpha), w)
	draw_arc(Vector2.ZERO, r * 0.86, 0.0, TAU, 56, Color(1.0, 0.92, 0.75, alpha * 0.7), 3.0)
	draw_arc(Vector2.ZERO, r * 1.08, 0.0, TAU, 56, Color(color, alpha * 0.35), 2.5)
	# 环上流光
	for d in dots:
		var da: float = float(d["a"]) + r * 0.006 * float(d["sp"])
		var dp := Vector2.from_angle(da) * r * (0.92 + 0.10 * float(d["sp"]))
		draw_circle(dp, 2.2 + 1.6 * float(d["sp"]), Color(1.0, 0.96, 0.86, 0.75 * alpha))
	# 中心余温
	draw_circle(Vector2.ZERO, r * 0.5, Color(color, 0.06 * alpha))
	draw_circle(Vector2.ZERO, r * 0.92, Color(color, 0.05 * (1.0 - k)))
