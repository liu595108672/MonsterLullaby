class_name FXNova
extends Node2D

## 烈焰新星：扩散的环形伤害，环每扫过一个敌人只结算一次。

var world: Node = null
var damage := 20.0
var max_radius := 150.0
var speed := 420.0
var color := Color("d98055")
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
			world.damage_enemy(e, damage, position, 180.0)


func _draw() -> void:
	var k := clampf(r / maxf(max_radius, 1.0), 0.0, 1.0)
	var alpha := (1.0 - k) * 0.9
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 56, Color(color, alpha), 10.0 * (1.0 - k) + 2.0)
	draw_arc(Vector2.ZERO, r * 0.96, 0.0, TAU, 56, Color(1, 0.92, 0.75, alpha * 0.7), 3.0)
	draw_circle(Vector2.ZERO, r * 0.92, Color(color, 0.05 * (1.0 - k)))
