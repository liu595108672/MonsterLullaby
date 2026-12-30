class_name FXSpin
extends Node2D

## 旋风斩：贴着玩家转一圈半的双弧刀光，转的过程中分段结算范围伤害。
## 带三层残影，读起来是"人变成了一个旋转的刀轮"。

var world: Node = null
var player: Node2D = null
var damage := 14.0
var radius := 96.0
var hits := 2
var color := Color("f0e2bf")
var dir := 1.0        # 旋转方向，武器每次出手交替
var knock := 120.0

var t := 0.0
var duration := 0.40
var next_hit := 0


func _init() -> void:
	material = GameContent.fx_material()


func setup(p_world: Node, p_player: Node2D, p_damage: float, p_radius: float, p_hits: int, p_color: Color, p_dir: float) -> void:
	world = p_world
	player = p_player
	damage = p_damage
	radius = p_radius
	hits = maxi(1, p_hits)
	color = p_color
	dir = signf(p_dir) if p_dir != 0.0 else 1.0
	z_index = -3   # 刀轮从玩家身后绕过去（fx_root 18 → 15：盖住敌人、让过玩家）
	if player != null:
		position = player.position


func _process(delta: float) -> void:
	t += delta
	if t >= duration:
		queue_free()
		return
	if player != null and is_instance_valid(player):
		position = player.position
	# 伤害均摊在转动的前 80% 时间里，每一段都要真的转到位才结算
	var step := duration * 0.8 / float(hits)
	while next_hit < hits and t >= step * float(next_hit) + 0.04:
		next_hit += 1
		_do_hit()
	queue_redraw()


func _do_hit() -> void:
	if world == null:
		return
	var touched := 0
	var near: Array = world.neighbors(position, radius + 40.0)
	for e in near:
		if not is_instance_valid(e) or bool(e.get("dead")):
			continue
		if position.distance_to(e.position) <= radius + float(e.get("radius")):
			world.damage_enemy(e, damage, position, knock, true, color)
			touched += 1
	if touched > 0:
		world.spawn_ring(position, radius * 0.5, radius * 1.14, 0.22, color, 3.0, 0.62, true)
	world.shake = maxf(float(world.get("shake")), 2.5)


func _arc(base: float, r: float, w: float, alpha: float) -> void:
	# 一段顺着旋转方向逐渐变亮的弧（前缘最亮）
	var n := 14
	var span := 1.35
	var prev := Vector2.ZERO
	for i in n + 1:
		var f := float(i) / float(n)
		var p := Vector2.from_angle(base - dir * span * (1.0 - f)) * r
		if i > 0:
			var a := alpha * (0.18 + 0.82 * f * f)
			draw_line(prev, p, Color(color, a), w * (0.35 + 0.65 * f))
		prev = p
	# 前缘的一线白刃
	var tip := Vector2.from_angle(base) * r
	var back := Vector2.from_angle(base - dir * 0.22) * r
	draw_line(back, tip, Color(1.0, 1.0, 0.96, alpha * 0.9), maxf(1.0, w * 0.28))


func _draw() -> void:
	var k := clampf(t / duration, 0.0, 1.0)
	# 起手先蓄半拍，随后甩开
	var spin_k := clampf((k - 0.12) / 0.76, 0.0, 1.0)
	var ang := dir * TAU * 1.5 * (1.0 - pow(1.0 - spin_k, 2.0))
	var fade := 1.0 - k * k
	draw_set_transform(Vector2(0.0, 2.0), 0.0, Vector2(1.0, 0.82))
	draw_circle(Vector2.ZERO, radius * 0.98, Color(color, 0.18 * fade))
	for g in 4:
		var a0 := ang - dir * 0.30 * float(g)
		var r := radius * (1.0 - 0.022 * float(g))
		var w := 26.0 - 4.2 * float(g)
		var alpha := fade * (0.95 - 0.19 * float(g))
		_arc(a0, r, w, alpha)
		_arc(a0 + PI, r, w, alpha)
	# 轮缘的速度线
	for i in 8:
		var la := ang + dir * (0.9 + 0.5 * sin(float(i) * 2.3 + t * 30.0)) + TAU * float(i) / 8.0
		var p0 := Vector2.from_angle(la) * radius * 0.70
		var p1 := Vector2.from_angle(la) * radius * 1.10
		draw_line(p0, p1, Color(1.0, 1.0, 0.95, 0.32 * fade), 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
