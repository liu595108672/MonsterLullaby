class_name FXNova
extends Node2D

## 扩散的环形冲击：环每扫过一个敌人只结算一次。
## 颜色决定气质（火橙 / 冰蓝 / 圣金 / 雷紫）；slow > 0 时扫到的敌人附带减速（冰霜冲击）。
## 轮缘上画一圈朝外的短刺——火是火舌、冰是冰棱，不再是光秃秃的一个圈。

var world: Node = null
var damage := 20.0
var max_radius := 150.0
var speed := 420.0
var color := Color("d98055")
var slow := 0.0        # > 0：扫到的敌人减速这个比例
var slow_dur := 0.0
var knock := 180.0
var spikes: Array = []   # 轮缘短刺：{a 角度, len 相对长度, w 相对粗细}
var r := 12.0
var prev_r := 0.0
var hit_ids: Dictionary = {}


func setup(p_world: Node, pos: Vector2, p_damage: float, p_radius: float, p_speed: float, p_color: Color) -> void:
	world = p_world
	position = pos
	damage = p_damage
	max_radius = p_radius
	speed = p_speed
	color = p_color
	z_index = 24
	for i in 14:
		spikes.append({"a": TAU * float(i) / 14.0 + randf_range(-0.15, 0.15), "len": randf_range(0.10, 0.24), "w": randf_range(0.025, 0.06)})


func _process(delta: float) -> void:
	prev_r = r
	r += speed * delta
	_damage_ring()
	queue_redraw()
	if r > max_radius + 20.0:
		queue_free()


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
	var k := clampf(r / maxf(max_radius, 1.0), 0.0, 1.0)
	var alpha := (1.0 - k) * 0.9
	# 轮缘短刺：随扩散略微旋转、越到后面越短
	var w := 10.0 * (1.0 - k) + 2.0
	for sp in spikes:
		var a: float = float(sp["a"]) + r * 0.0035
		var d := Vector2.from_angle(a)
		var ln := float(sp["len"]) * (1.0 - 0.5 * k)
		draw_line(d * r, d * r * (1.0 + ln), Color(color, alpha * 0.70), w * float(sp["w"]) * 3.2 + 1.0)
		draw_line(d * r * (1.0 + ln * 0.35), d * r * (1.0 + ln * 0.8), Color(1.0, 0.97, 0.90, alpha * 0.45), 1.2)
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 56, Color(color, alpha), w)
	draw_arc(Vector2.ZERO, r * 0.96, 0.0, TAU, 56, Color(1, 0.92, 0.75, alpha * 0.7), 3.0)
	draw_circle(Vector2.ZERO, r * 0.92, Color(color, 0.05 * (1.0 - k)))
