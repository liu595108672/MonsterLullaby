class_name Pickup
extends Node2D

## 经验宝石 / 魂晶：先飞散，再被玩家磁吸拾取。

var world: Node = null
var kind := "gem"
var value := 1
var vel := Vector2.ZERO
var t := 0.0
var magnet := false
var collected := false
var sprite: Sprite2D


func setup(p_world: Node, p_kind: String, pos: Vector2, p_value: int) -> void:
	world = p_world
	kind = p_kind
	value = p_value
	position = pos
	z_index = 8
	vel = Vector2.RIGHT.rotated(randf() * TAU) * randf_range(40.0, 110.0)
	var key := "gem" if kind == "gem" else "coin"
	var path := GameContent.sprite_path(key)
	sprite = Sprite2D.new()
	var h := 22.0 if kind == "gem" else 18.0
	if value >= 10:
		h = 30.0
	if ResourceLoader.exists(path):
		sprite.texture = load(path)
		if sprite.texture != null:
			var sc := h / maxf(1.0, float(sprite.texture.get_height()))
			sprite.scale = Vector2(sc, sc)
	add_child(sprite)
	if kind == "coin":
		sprite.modulate = Color(1.0, 0.95, 0.75)


func _process(delta: float) -> void:
	if world == null or collected:
		return
	t += delta
	vel = vel.lerp(Vector2.ZERO, minf(1.0, 6.0 * delta))
	position += vel * delta

	var player: Player = world.player
	if player == null or not player.alive:
		return
	var d := global_position.distance_to(player.position)
	if d < player.pickup_radius:
		magnet = true
	if magnet:
		var dir := (player.position - global_position).normalized()
		position += dir * (340.0 + 420.0 * clampf(1.0 - d / maxf(player.pickup_radius, 1.0), 0.0, 1.0)) * delta
		if d < 22.0:
			collect()


func collect() -> void:
	if collected:
		return
	collected = true
	world.collect_pickup(self)
	queue_free()


func _draw() -> void:
	if sprite == null or sprite.texture == null:
		var c := Color("7fb8d8") if kind == "gem" else Color("d9b45a")
		draw_circle(Vector2.ZERO, 7.0, c)
	if kind == "gem":
		var a := 0.25 + 0.2 * sin(t * 4.0)
		draw_circle(Vector2.ZERO, 11.0, Color(0.55, 0.75, 0.95, a * 0.5))
