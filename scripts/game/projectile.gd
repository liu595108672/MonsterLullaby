class_name Projectile
extends Node2D

## 通用弹道：直飞 / 追踪 / 回旋，自带穿透与命中记录。

var world: Node = null
var player: Player = null
var velocity := Vector2.ZERO
var damage := 0.0
var pierce := 0
var life := 2.0
var homing: Node2D = null
var homing_strength := 0.0
var boomerang := false     # 回旋镖类型：飞满射程后折返（cfg "returning": true）
var returning := false     # 当前是否处于折返段（由 boomerang 触达 range_limit 置位）
var range_limit := 0.0
var travelled := 0.0
var spin := 0.0
var radius := 13.0
var hit_ids: Dictionary = {}
var trail_color := Color(1, 1, 1, 0.35)
var dead := false
var on_hit := ""
var depth := 0

var sprite: Sprite2D


func setup(cfg: Dictionary, p_player: Player) -> void:
	player = p_player
	world = p_player.world
	position = cfg.get("pos", Vector2.ZERO)
	var dir: Vector2 = cfg.get("dir", Vector2.RIGHT)
	if dir.length_squared() < 0.001:
		dir = Vector2.RIGHT
	velocity = dir.normalized() * float(cfg.get("speed", 500.0))
	damage = float(cfg.get("damage", 10.0))
	pierce = int(cfg.get("pierce", 0))
	life = float(cfg.get("life", 2.0))
	homing = cfg.get("homing", null)
	homing_strength = float(cfg.get("homing_strength", 0.0))
	boomerang = bool(cfg.get("returning", false))
	returning = false
	range_limit = float(cfg.get("range", 0.0))
	spin = float(cfg.get("spin", 0.0))
	trail_color = cfg.get("trail", Color(1, 1, 1, 0.3))
	on_hit = String(cfg.get("on_hit", ""))
	depth = int(cfg.get("depth", 0))
	radius = float(cfg.get("size", 30.0)) * 0.32
	z_index = 15

	sprite = Sprite2D.new()
	var path := GameContent.sprite_path(String(cfg.get("texture", "")))
	if ResourceLoader.exists(path):
		sprite.texture = load(path)
		if sprite.texture != null:
			var sc := float(cfg.get("size", 30.0)) / maxf(1.0, float(sprite.texture.get_height()))
			sprite.scale = Vector2(sc, sc)
	sprite.modulate = cfg.get("tint", Color.WHITE)
	add_child(sprite)


func _process(delta: float) -> void:
	if dead:
		return
	life -= delta
	if life <= 0.0:
		_vanish()
		return

	if returning and player != null and is_instance_valid(player):
		var to_p: Vector2 = player.position - position
		if to_p.length() < 26.0:
			_vanish()
			return
		velocity = velocity.lerp(to_p.normalized() * velocity.length() * 1.12, 4.0 * delta)
	elif homing_strength > 0.0 and homing != null and is_instance_valid(homing) and not bool(homing.get("dead")):
		var to_e: Vector2 = homing.position - position
		if to_e.length_squared() > 1.0:
			velocity = velocity.lerp(to_e.normalized() * velocity.length(), clampf(homing_strength * delta, 0.0, 1.0))

	position += velocity * delta
	travelled += velocity.length() * delta
	# 回旋镖飞满射程才折返（原先 returning 在生成时就为 true，导致匕首第一帧
	# 判定 "离玩家 0px < 26" 直接消失——攻击动作有、伤害永远为零）
	if boomerang and range_limit > 0.0 and not returning and travelled >= range_limit:
		returning = true
		hit_ids.clear()

	if spin != 0.0 and sprite != null:
		sprite.rotation += spin * delta
	if not returning and homing != null and is_instance_valid(homing) and sprite != null and spin == 0.0:
		sprite.rotation = velocity.angle()

	_check_hits()
	queue_redraw()


func _check_hits() -> void:
	var near: Array = world.neighbors(position, radius + 26.0)
	for e in near:
		if not is_instance_valid(e) or bool(e.get("dead")):
			continue
		var key: int = e.get_instance_id()
		if hit_ids.has(key):
			continue
		var dist: float = position.distance_to(e.position)
		if dist > radius + float(e.get("radius")):
			continue
		hit_ids[key] = true
		world.damage_enemy(e, damage, position, 70.0)
		if on_hit != "" and world.has_method("handle_projectile_hit"):
			world.handle_projectile_hit(on_hit, e, position, damage, depth)
		world.spawn_spark(position, Color("e8d9a8"), 0.6)
		# 回旋镖不吃穿透：去程命中再多也必须飞回来（折返时 hit_ids 已清空），
		# 每段路程每个敌人只判一次；其余弹道按 pierce 消耗
		if not boomerang:
			pierce -= 1
			if pierce < 0:
				_vanish()
				return


func _vanish() -> void:
	if dead:
		return
	dead = true
	world.spawn_spark(position, trail_color, 0.5)
	queue_free()


func _draw() -> void:
	if velocity.length_squared() > 1.0:
		var back := -velocity.normalized() * 26.0
		draw_line(Vector2.ZERO, back, Color(trail_color, 0.22), 6.0)
		draw_line(Vector2.ZERO, back * 0.6, Color(trail_color, 0.12), 11.0)
