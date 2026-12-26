class_name FXZone
extends Node2D

## 圣水领域：留在地上的持续伤害水洼。

var world: Node = null
var damage := 6.0
var radius := 80.0
var duration := 4.0
var tick_interval := 0.4
var color := Color("9cc4bd")

var elapsed := 0.0
var tick_timer := 0.0
var seed_offset := 0.0


func setup(p_world: Node, pos: Vector2, p_damage: float, p_radius: float, p_duration: float, p_tick: float, p_color: Color = Color("9cc4bd")) -> void:
	world = p_world
	position = pos
	damage = p_damage
	radius = p_radius
	duration = p_duration
	tick_interval = maxf(0.12, p_tick)
	color = p_color
	seed_offset = randf() * 10.0
	z_index = 4


func _process(delta: float) -> void:
	elapsed += delta
	tick_timer -= delta
	if tick_timer <= 0.0:
		tick_timer += tick_interval
		_tick()
	queue_redraw()
	if elapsed >= duration:
		queue_free()


func _tick() -> void:
	if world == null:
		return
	var near: Array = world.neighbors(position, radius + 30.0)
	for e in near:
		if not is_instance_valid(e) or bool(e.get("dead")):
			continue
		if position.distance_to(e.position) <= radius + float(e.get("radius")):
			world.damage_enemy(e, damage, position, 0.0, false, color)
	if randf() < 0.5:
		world.spawn_spark(position + Vector2(randf_range(-radius, radius), randf_range(-radius, radius) * 0.6), color, 0.4)


func _draw() -> void:
	var fade := 1.0
	if elapsed > duration - 0.7:
		fade = clampf((duration - elapsed) / 0.7, 0.0, 1.0)
	var wob := sin(elapsed * 3.0 + seed_offset) * 2.0
	draw_circle(Vector2.ZERO, radius + wob, Color(color, 0.13 * fade))
	draw_circle(Vector2.ZERO, radius * 0.72, Color(color, 0.07 * fade))
	draw_arc(Vector2.ZERO, radius + wob, 0.0, TAU, 40, Color(color, 0.45 * fade), 2.0)
	for i in 5:
		var a := elapsed * 1.6 + float(i) * TAU / 5.0 + seed_offset
		var p := Vector2(cos(a), sin(a)) * radius * 0.62
		draw_circle(p, 3.0 + sin(elapsed * 5.0 + i) * 1.2, Color(1, 1, 1, 0.18 * fade))
