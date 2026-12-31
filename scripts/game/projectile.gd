class_name Projectile
extends Node2D

## 通用弹道：直飞 / 追踪 / 回旋，自带穿透与命中记录。
## 外形二选一：给 texture 用贴图；给 style 用程序化绘制（arrow 箭矢 / orb 光球）。
## 自带锥形拖尾（按移动距离采样），命中特效颜色由 hit_color 决定。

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
var style := ""                      # 程序化外形："arrow" / "orb"（没有贴图时生效）
var tint := Color.WHITE
var hit_color := Color(0, 0, 0, 0)   # 命中特效颜色；alpha=0 表示用默认暖白
var procs := true                    # 是否触发被动效果（衍生弹道传 false，避免回响套回响）
var trail_pts: PackedVector2Array = PackedVector2Array()
var _hit_acc := 0.0                  # 命中判定按 ~30Hz 走：满屏上百只弹道时省一半的近邻查询
var _hit_buf: Array = []             # 近邻查询复用缓冲（neighbors_buf 填充）
var _trail_max := 9                  # 拖尾点数上限：画质降档时缩短（每帧少画一半线段）

var sprite: Sprite2D


func _init() -> void:
	material = GameContent.fx_material()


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
	style = String(cfg.get("style", ""))
	tint = cfg.get("tint", Color.WHITE)
	hit_color = cfg.get("hit_color", Color(0, 0, 0, 0))
	procs = bool(cfg.get("procs", true))
	radius = float(cfg.get("size", 30.0)) * 0.32
	z_index = 15

	sprite = Sprite2D.new()
	var path := GameContent.sprite_path(String(cfg.get("texture", "")))
	if ResourceLoader.exists(path):
		sprite.texture = load(path)
		if sprite.texture != null:
			var sc := float(cfg.get("size", 30.0)) / maxf(1.0, float(sprite.texture.get_height()))
			sprite.scale = Vector2(sc, sc)
	sprite.modulate = tint
	add_child(sprite)
	# 生成时的画质档位决定拖尾长度（弹道都是短命的，不用追帧更新）
	_trail_max = 9 if GameData.fx_scale > 0.8 else (6 if GameData.fx_scale > 0.45 else 4)
	trail_pts.append(position)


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
	# 拖尾按距离采样：每挪动 7 像素记一个点，快慢弹道的尾巴长度一致
	if trail_pts.is_empty() or position.distance_squared_to(trail_pts[0]) > 49.0:
		trail_pts.insert(0, position)
		if trail_pts.size() > _trail_max:
			trail_pts.resize(_trail_max)
	# 回旋镖飞满射程才折返（原先 returning 在生成时就为 true，导致匕首第一帧
	# 判定 "离玩家 0px < 26" 直接消失——攻击动作有、伤害永远为零）
	if boomerang and range_limit > 0.0 and not returning and travelled >= range_limit:
		returning = true
		hit_ids.clear()

	if spin != 0.0 and sprite != null:
		sprite.rotation += spin * delta
	if not returning and homing != null and is_instance_valid(homing) and sprite != null and spin == 0.0:
		sprite.rotation = velocity.angle()

	_hit_acc += delta
	if _hit_acc >= 0.032:
		# 判定间隔里飞过的路程也盖进查询半径，低帧率时不会穿过去打不到
		var since := _hit_acc
		_hit_acc = 0.0
		_check_hits(radius + 26.0 + velocity.length() * since)
	queue_redraw()


func _check_hits(query_r: float) -> void:
	var near: Array = world.neighbors_buf(position, query_r, _hit_buf)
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
		world.damage_enemy(e, damage, position, 70.0, procs, hit_color)
		if on_hit != "" and world.has_method("handle_projectile_hit"):
			world.handle_projectile_hit(on_hit, e, position, damage, depth)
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
	world.spawn_ring(position, 3.0, 16.0, 0.18, trail_color, 2.0)
	queue_free()


func _draw() -> void:
	# 锥形拖尾：越靠尾端越细越淡
	var n := trail_pts.size()
	for i in n - 1:
		var f := 1.0 - float(i) / float(maxi(1, n - 1))
		var a: Vector2 = trail_pts[i] - position
		var b: Vector2 = trail_pts[i + 1] - position
		draw_line(a, b, Color(trail_color, 0.22 * f), 14.0 * f + 1.0)
		draw_line(a, b, Color(trail_color, 0.75 * f), 5.5 * f + 0.5)
	if style == "" or sprite == null or sprite.texture != null:
		return
	var d := velocity.normalized() if velocity.length_squared() > 1.0 else Vector2.RIGHT
	var nrm := Vector2(-d.y, d.x)
	if style == "arrow":
		draw_line(-d * 15.0, d * 9.0, Color(0.85, 0.75, 0.58), 2.6)
		draw_colored_polygon(PackedVector2Array([d * 18.0, d * 9.0 + nrm * 4.2, d * 9.0 - nrm * 4.2]), Color(0.96, 0.97, 1.0))
		draw_line(-d * 15.0, -d * 10.0 + nrm * 4.0, Color(tint, 1.0), 2.4)
		draw_line(-d * 15.0, -d * 10.0 - nrm * 4.0, Color(tint, 1.0), 2.4)
	elif style == "orb":
		var pulse := 1.0 + 0.12 * sin(Time.get_ticks_msec() * 0.03)
		draw_circle(Vector2.ZERO, 14.0 * pulse, Color(tint, 0.3))
		draw_circle(Vector2.ZERO, 7.0, Color(tint, 0.95))
		draw_circle(Vector2.ZERO, 3.2, Color(1.0, 1.0, 1.0, 0.98))
