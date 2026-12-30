class_name FXZone
extends Node2D

## 地面持续领域（圣水 / 火池 / 陨星余火）：光污染版——
## 双层底光 + 内圈脉动 + 双向旋转虚线弧 + 上升光点 + 周期性竖直光柱 + 边缘光点。

var world: Node = null
var damage := 6.0
var radius := 80.0
var duration := 4.0
var tick_interval := 0.4
var color := Color("9cc4bd")

var elapsed := 0.0
var tick_timer := 0.0
var seed_offset := 0.0
var motes: Array = []   # 上升光点：{a 角度, rr 半径比例, ph 相位, sp 速度, r 尺寸}
var wisps: Array = []   # 竖直光柱：{a 角度, ph 相位}
var particles: CPUParticles2D = null


func _init() -> void:
	material = GameContent.fx_material()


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
	for i in 12:
		motes.append({"a": randf() * TAU, "rr": randf_range(0.2, 0.95), "ph": randf(), "sp": randf_range(0.22, 0.5), "r": randf_range(2.2, 4.4)})
	wisps = [{"a": randf() * TAU, "ph": 0.0}, {"a": randf() * TAU, "ph": 0.4}, {"a": randf() * TAU, "ph": 0.75}]
	# 持续粒子发射器：领域里不断飘出余烬 / 水泡（收尾前停止发射）
	var pt := CPUParticles2D.new()
	pt.material = GameContent.fx_material()
	pt.amount = maxi(1, int(22.0 * GameData.fx_scale))
	pt.lifetime = 1.3
	pt.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	pt.emission_sphere_radius = radius * 0.7
	pt.direction = Vector2(0, -1)
	pt.spread = 24.0
	pt.gravity = Vector2(0, -46)
	pt.initial_velocity_min = 10.0
	pt.initial_velocity_max = 26.0
	pt.scale_amount_min = 1.8
	pt.scale_amount_max = 4.2
	var ramp := Gradient.new()
	ramp.set_color(0, Color(color.lightened(0.3), 0.9))
	ramp.set_color(1, Color(color, 0.0))
	pt.color_ramp = ramp
	pt.emitting = true
	add_child(pt)
	particles = pt


func _process(delta: float) -> void:
	elapsed += delta
	tick_timer -= delta
	if tick_timer <= 0.0:
		tick_timer += tick_interval
		_tick()
	queue_redraw()
	if elapsed >= duration - 0.7 and particles != null:
		particles.emitting = false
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
	if randf() < 0.4:
		world.spawn_spark(position + Vector2(randf_range(-radius, radius), randf_range(-radius, radius) * 0.6), color, 0.4)


## 一段旋转虚线弧（n 段短弧围一圈）
func _dashed_arc(rr: float, rot: float, n: int, c: Color, wd: float) -> void:
	var step := TAU / float(n)
	for i in n:
		var a0 := rot + step * float(i)
		draw_arc(Vector2.ZERO, rr, a0, a0 + step * 0.55, 4, c, wd)


func _draw() -> void:
	var fade := 1.0
	if elapsed > duration - 0.7:
		fade = clampf((duration - elapsed) / 0.7, 0.0, 1.0)
	var wob := sin(elapsed * 3.0 + seed_offset) * 2.0
	var pulse := 0.5 + 0.5 * sin(elapsed * 4.0 + seed_offset)
	# 双层底光 + 内圈脉动（加法混合后叠出白热的中心）
	draw_circle(Vector2.ZERO, radius + wob, Color(color, 0.15 * fade))
	draw_circle(Vector2.ZERO, radius * 0.72, Color(color, 0.085 * fade))
	draw_circle(Vector2.ZERO, radius * 0.45 * (1.0 + 0.05 * pulse), Color(color, 0.12 * fade * (0.6 + 0.4 * pulse)))
	draw_circle(Vector2.ZERO, radius * 0.22, Color(1.0, 1.0, 1.0, 0.07 * fade * (0.5 + 0.5 * pulse)))
	# 双向旋转虚线弧（外缘 + 内缘反向转）
	_dashed_arc(radius + wob, elapsed * 0.9 + seed_offset, 12, Color(color, 0.7 * fade), 3.0)
	_dashed_arc(radius * 0.66, -elapsed * 1.3 + seed_offset, 9, Color(color.lightened(0.2), 0.45 * fade), 2.2)
	# 主环
	draw_arc(Vector2.ZERO, radius + wob, 0.0, TAU, 40, Color(color, 0.65 * fade), 3.0)
	# 上升光点：从领域里飘起来，越升越小越淡
	for m in motes:
		var h := fmod(float(m["ph"]) + elapsed * float(m["sp"]), 1.0)
		var ba := float(m["a"]) + elapsed * 0.3
		var p := Vector2(cos(ba), sin(ba) * 0.62) * radius * float(m["rr"])
		p.y -= h * 40.0
		var ma := sin(h * PI) * fade
		draw_circle(p, float(m["r"]) * (1.0 - h * 0.4), Color(color.lightened(0.3), 0.85 * ma))
		draw_circle(p, float(m["r"]) * 0.5, Color(1.0, 1.0, 1.0, 0.7 * ma))
	# 竖直光柱：边缘上周期性立起一撮细光
	for w2 in wisps:
		var h2 := fmod(float(w2["ph"]) + elapsed * 0.42, 1.0)
		var ba2: float = float(w2["a"]) + elapsed * 0.2
		var bp := Vector2(cos(ba2), sin(ba2) * 0.62) * radius * 0.8
		var wa := sin(h2 * PI) * fade
		draw_rect(Rect2(bp.x - 2.0, bp.y - 6.0 - h2 * 42.0, 4.0, 26.0), Color(color.lightened(0.35), 0.38 * wa))
		draw_rect(Rect2(bp.x - 0.7, bp.y - 6.0 - h2 * 42.0, 1.4, 26.0), Color(1.0, 1.0, 1.0, 0.45 * wa))
	# 边缘光点（原有的保留）
	for i in 5:
		var a := elapsed * 1.6 + float(i) * TAU / 5.0 + seed_offset
		var p := Vector2(cos(a), sin(a)) * radius * 0.62
		draw_circle(p, 4.0 + sin(elapsed * 5.0 + i) * 1.5, Color(1, 1, 1, 0.25 * fade))
