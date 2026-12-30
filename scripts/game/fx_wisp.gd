class_name FXWisp
extends Node2D

## 幽魂灯：绕着玩家懒洋洋飘的小灯魂，自动朝附近的敌人吐小光弹。常驻；武器升阶时由武器重建。

var world: Node = null
var player: Node2D = null
var index := 0
var total := 1
var damage := 9.0
var color := Color("b9a6e0")
var fire_range := 320.0
var fire_cd := 0.8
var shot_speed := 440.0
var hit_color := Color(0, 0, 0, 0)

var t := 0.0
var clock := 0.0
var fire_t := 0.0
var trail: Array = []
var burst := 0.0


func _init() -> void:
	material = GameContent.fx_material()


func setup(p_world: Node, p_player: Node2D, p_index: int, p_total: int, p_damage: float, p_color: Color,
		p_range: float, p_fire_cd: float, p_speed: float) -> void:
	world = p_world
	player = p_player
	index = p_index
	total = maxi(1, p_total)
	damage = p_damage
	color = p_color
	fire_range = p_range
	fire_cd = p_fire_cd
	shot_speed = p_speed
	z_index = 19
	clock = randf() * 10.0
	# 错开首发的节奏，几只灯不会同一帧齐射
	fire_t = 0.25 + 0.5 * float(index) / float(total)
	if player != null:
		position = player.position + Vector2(0.0, -52.0)


func _process(delta: float) -> void:
	t += delta
	if player == null or not is_instance_valid(player) or not bool(player.get("alive")) or world == null:
		queue_free()
		return
	var ang := t * 0.9 + clock + TAU * float(index) / float(total)
	var anchor: Vector2 = player.position + Vector2(cos(ang) * 58.0, -52.0 + sin(ang) * 20.0)
	position = position.lerp(anchor, 1.0 - exp(-5.0 * delta))
	trail.insert(0, position)
	if trail.size() > 12:
		trail.resize(12)
	burst = maxf(0.0, burst - delta * 4.0)
	fire_t -= delta
	if fire_t <= 0.0:
		var tgt: Node2D = world.nearest_enemy(position, fire_range)
		if tgt != null and is_instance_valid(tgt):
			fire_t = fire_cd * float(player.get("cd_mult"))
			burst = 1.0
			var dir: Vector2 = (tgt.position - position).normalized()
			world.spawn_projectile({
				"pos": position, "dir": dir, "damage": damage, "pierce": 0, "speed": shot_speed, "life": 0.9,
				"texture": "", "style": "orb", "size": 18.0, "tint": color, "trail": color, "spin": 0.0,
				"homing": tgt, "homing_strength": 3.0, "hit_color": color,
			})
		else:
			fire_t = 0.12
	queue_redraw()


func _draw() -> void:
	var pulse := 0.85 + 0.15 * sin(t * 7.0 + clock) + burst * 0.5
	# 拖尾（存的是世界坐标，画之前换算到本地）
	var n := trail.size()
	for i in n - 1:
		var f := 1.0 - float(i) / float(maxi(1, n - 1))
		var a: Vector2 = (trail[i] as Vector2) - position
		var b: Vector2 = (trail[i + 1] as Vector2) - position
		draw_line(a, b, Color(color, 0.4 * f), 8.0 * f)
	draw_circle(Vector2.ZERO, 20.0 * pulse, Color(color, 0.24))
	draw_circle(Vector2.ZERO, 10.0 * pulse, Color(color, 0.65))
	draw_circle(Vector2.ZERO, 5.2 * pulse, Color(1.0, 1.0, 1.0, 0.98))
	draw_circle(Vector2(0.0, -9.5 * pulse), 3.0, Color(color.lightened(0.4), 0.9))
