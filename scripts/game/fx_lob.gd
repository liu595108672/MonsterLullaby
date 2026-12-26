class_name FXLob
extends Node2D

## 抛物线投掷物（爆裂火球）：从出手点沿弧线飞到落点，落地炸开范围伤害，可留一片火。
## 节点本身走地面投影，球体在绘制时抬高——影子留在地上，一眼看出"飞过去了"。

var world: Node = null
var from := Vector2.ZERO
var to := Vector2.ZERO
var flight := 0.55
var height := 150.0
var damage := 30.0
var radius := 88.0
var color := Color("ef8a4a")
var knock := 160.0
var zone_stats: Dictionary = {}

var t := 0.0
var done := false


func setup(p_world: Node, p_from: Vector2, p_to: Vector2, p_damage: float, p_radius: float, p_color: Color,
		p_flight: float = 0.55, p_height: float = 150.0, p_zone: Dictionary = {}) -> void:
	world = p_world
	from = p_from
	to = p_to
	damage = p_damage
	radius = p_radius
	color = p_color
	flight = maxf(0.2, p_flight)
	height = p_height
	zone_stats = p_zone
	position = from
	z_index = 21


func _process(delta: float) -> void:
	t += delta
	var k := t / flight
	if k >= 1.0:
		if not done:
			done = true
			_impact()
		queue_free()
		return
	position = from.lerp(to, k)
	queue_redraw()


func _impact() -> void:
	if world == null:
		return
	for e in world.neighbors(to, radius + 40.0):
		if not is_instance_valid(e) or bool(e.get("dead")):
			continue
		if to.distance_to(e.position) <= radius + float(e.get("radius")):
			world.damage_enemy(e, damage, to, knock, true, color)
	world.spawn_ring(to, radius * 0.30, radius * 1.15, 0.32, color, 5.0, 0.72)
	world.spawn_ring(to, radius * 0.10, radius * 0.70, 0.20, Color("fff0c8"), 3.0, 0.72)
	world.spawn_shards(to, color, 10, 150.0, 380.0, Vector2.INF, TAU, 520.0, 1.1)
	if not zone_stats.is_empty():
		world.spawn_zone(to, float(zone_stats.get("damage", 6.0)), float(zone_stats.get("radius", radius * 0.8)),
			float(zone_stats.get("duration", 1.6)), float(zone_stats.get("tick", 0.4)), color)
	world.shake = maxf(float(world.get("shake")), 5.0)
	Sfx.play("explode", -7.0, 1.25, 0.08)


func _draw() -> void:
	var k := clampf(t / flight, 0.0, 1.0)
	var h := sin(k * PI) * height
	# 地上的影子：球飞得越高影子越小越淡
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.55))
	var lift := h / maxf(height, 1.0)
	draw_circle(Vector2(0.0, 4.0), 15.0 - 6.0 * lift, Color(0.0, 0.0, 0.0, 0.26 - 0.10 * lift))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var c := Vector2(0.0, -42.0 - h)
	# 尾焰：沿轨迹往回取几个点
	for i in 6:
		var kk := k - 0.028 * float(i + 1)
		if kk < 0.0:
			break
		var pb := from.lerp(to, kk) - position + Vector2(0.0, -42.0 - sin(kk * PI) * height)
		draw_circle(pb, 9.5 - 1.3 * float(i), Color(color, 0.36 - 0.05 * float(i)))
	var flick := 1.0 + 0.12 * sin(t * 60.0)
	draw_circle(c, 21.0 * flick, Color(color, 0.24))
	draw_circle(c, 11.5, Color(color, 0.96))
	draw_circle(c + Vector2(0.0, -2.0), 5.5, Color(1.0, 0.95, 0.76))
	# 火舌
	draw_circle(c + Vector2(-4.0, -13.0 * flick), 4.0, Color(color.lightened(0.2), 0.75))
	draw_circle(c + Vector2(5.0, -11.0), 3.0, Color(1.0, 0.86, 0.55, 0.7))
