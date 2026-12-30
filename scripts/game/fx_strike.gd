class_name FXStrike
extends Node2D

## 天降打击：先在落点画预警标记 → 一块东西砸下来 → 落地范围伤害 + 冲击环。
## style = "meteor"：拖着火焰从右上方斜砸下来，有下落时间；
## style = "bolt"  ：一道竖直的落雷，几乎没有前摇（雷暴 / 雷系技能用）。

var world: Node = null
var damage := 30.0
var radius := 70.0
var color := Color("e89a5a")
var style := "meteor"
var telegraph := 0.38
var fall := 0.24
var knock := 220.0
var zone := false          # 落地是否留一片火（由 world.spawn_zone 负责）
var zone_stats: Dictionary = {}

var t := 0.0
var hit_done := false
var jag: PackedVector2Array = PackedVector2Array()
var jag_t := 0.0
const FADE := 0.18
const FROM := Vector2(320.0, -600.0)
const GROUND_Z := -9   # fx_root 的 z 是 18：-9 → 9，压在敌人（10）脚下
const AIR_Z := 6       # 下落中：24，在玩家之上
const FADE_Z := -6     # 落地余晖：12，盖住敌人脚、仍在玩家身后


func _init() -> void:
	material = GameContent.fx_material()


func setup(p_world: Node, pos: Vector2, p_damage: float, p_radius: float, p_color: Color, p_style: String = "meteor",
		p_telegraph: float = 0.38, p_fall: float = 0.24, p_knock: float = 220.0) -> void:
	world = p_world
	position = pos
	damage = p_damage
	radius = p_radius
	color = p_color
	style = p_style
	telegraph = p_telegraph
	fall = p_fall
	knock = p_knock
	z_index = GROUND_Z
	jag = _make_jag()


func _make_jag() -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := 9
	for i in n + 1:
		var f := float(i) / float(n)
		var x := randf_range(-15.0, 15.0) if (i > 0 and i < n) else 0.0
		out.append(Vector2(x, -440.0 * (1.0 - f)))
	return out


func _process(delta: float) -> void:
	t += delta
	var total := telegraph + fall + FADE
	if t >= total:
		queue_free()
		return
	# 预警标记贴地画（压在敌人脚下），下落中的东西抬到敌人之上，落地冲击再回到贴地
	if not hit_done and t >= telegraph:
		z_index = AIR_Z
	if not hit_done and t >= telegraph + fall:
		hit_done = true
		z_index = FADE_Z
		_impact()
	if style == "bolt" and t >= telegraph:
		jag_t += delta
		if jag_t >= 0.045:
			jag_t = 0.0
			jag = _make_jag()
	queue_redraw()


func _impact() -> void:
	if world == null:
		return
	for e in world.neighbors(position, radius + 40.0):
		if not is_instance_valid(e) or bool(e.get("dead")):
			continue
		if position.distance_to(e.position) <= radius + float(e.get("radius")):
			world.damage_enemy(e, damage, position, knock, true, color)
	world.spawn_burst(position, color, radius, true)
	world.spawn_ring(position, 6.0, radius * 0.68, 0.18, Color(1.0, 0.95, 0.80), 7.0, 0.66, true)
	world.spawn_ring(position, radius * 0.2, radius * 1.05, 0.30, color, 3.5, 0.62, true)
	world.spawn_shards(position, color.lightened(0.3), 14, 130.0, 340.0, Vector2.INF, TAU, 460.0, 1.0)
	# 向上喷起的一股火屑（落雷是朝上的电火花）
	var up := Vector2(0.0, -1.0) if style == "meteor" else Vector2(0.0, 1.0)
	world.spawn_shards(position + Vector2(0.0, -6.0), color.lightened(0.15), 12, 240.0, 460.0, up, 2.0, 640.0, 1.1)
	if zone and not zone_stats.is_empty():
		world.spawn_zone(position, float(zone_stats.get("damage", 6.0)), float(zone_stats.get("radius", radius * 0.8)),
			float(zone_stats.get("duration", 1.6)), float(zone_stats.get("tick", 0.4)), color)
	world.shake = maxf(float(world.get("shake")), 5.0)
	if style == "bolt":
		Sfx.play("shoot", -6.0, 2.2, 0.05)
	else:
		Sfx.play("explode", -9.0, randf_range(1.1, 1.35), 0.06)


func _draw() -> void:
	if t < telegraph:
		# 落点预警：填充慢慢涨起来的一圈虚线
		var k := clampf(t / maxf(telegraph, 0.01), 0.0, 1.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.62))
		draw_circle(Vector2.ZERO, radius, Color(color, 0.14 + 0.18 * k))
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 44, Color(color, 0.55 + 0.4 * k), 2.8)
		var n := 10
		var rot := t * 2.2
		for i in n:
			var a0 := rot + TAU * float(i) / float(n)
			draw_arc(Vector2.ZERO, radius * 1.28, a0, a0 + TAU / float(n) * 0.5, 4, Color(color, 0.65), 2.8)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	var ta := t - telegraph
	if ta < fall:
		if style == "meteor":
			var k := clampf(ta / maxf(fall, 0.01), 0.0, 1.0)
			var e := 0.35 * k + 0.65 * k * k
			var head := FROM.lerp(Vector2.ZERO, e)
			var back := head + (FROM - head).limit_length(170.0)
			# 地面上越来越近的影子
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.6))
			draw_circle(Vector2.ZERO, radius * (0.35 + 0.65 * k), Color(0.0, 0.0, 0.0, 0.22))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			draw_line(head, back, Color(color, 0.55), 32.0)
			draw_line(head, back, Color(1.0, 0.90, 0.66, 0.8), 14.0)
			draw_circle(head, 26.0, Color(color, 0.95))
			draw_circle(head, 15.0, Color(1.0, 0.95, 0.80))
		else:
			var k2 := clampf(ta / maxf(fall, 0.01), 0.0, 1.0)
			var a := 1.0 - k2 * 0.4
			for i in jag.size() - 1:
				draw_line(jag[i], jag[i + 1], Color(color, 0.35 * a), 11.0)
			for i in jag.size() - 1:
				draw_line(jag[i], jag[i + 1], Color(color, 0.95 * a), 3.4)
			for i in jag.size() - 1:
				draw_line(jag[i], jag[i + 1], Color(1.0, 1.0, 1.0, 0.9 * a), 1.4)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.6))
			draw_circle(Vector2.ZERO, radius * (0.7 + 0.3 * k2), Color(color, 0.42 * a))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		var kf := clampf((ta - fall) / FADE, 0.0, 1.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.62))
		draw_circle(Vector2.ZERO, radius * (0.7 + 0.6 * kf), Color(color, 0.5 * (1.0 - kf)))
		draw_arc(Vector2.ZERO, radius * (0.8 + 0.5 * kf), 0.0, TAU, 44, Color(1.0, 0.96, 0.85, 0.4 * (1.0 - kf)), 4.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
