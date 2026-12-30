class_name FXShards
extends Node2D

## 方向性碎片：命中 / 死亡 / 爆炸时朝一个方向溅出的碎屑。
## 带重力与空气阻力，沿速度方向拉长——比单纯的圆点更有"打碎了什么"的体感。
## dir 传 Vector2.INF 表示朝四面八方溅。

var life := 0.42
var t := 0.0
var color := Color("e8d9a8")
var items: Array = []   # {pos, vel, len, w, rot, spin}


func _init() -> void:
	material = GameContent.fx_material()


func setup(pos: Vector2, p_color: Color, count: int, speed_min: float, speed_max: float, dir: Vector2 = Vector2.INF,
		spread: float = TAU, gravity: float = 520.0, p_scale: float = 1.0) -> void:
	position = pos
	color = p_color
	z_index = 31
	for i in count:
		var d: Vector2
		if dir == Vector2.INF:
			d = Vector2.RIGHT.rotated(randf() * TAU)
		else:
			d = dir.normalized().rotated(randf_range(-spread, spread) * 0.5)
		var v := randf_range(speed_min, speed_max) * p_scale
		items.append({
			"pos": Vector2(randf_range(-3.0, 3.0), randf_range(-3.0, 3.0)),
			"vel": d * v,
			"len": randf_range(6.0, 14.0) * p_scale,
			"w": randf_range(1.5, 3.2) * p_scale,
			"rot": randf() * TAU,
			"spin": randf_range(-9.0, 9.0),
			"g": gravity,
		})
	if gravity <= 0.0:
		life = randf_range(0.22, 0.34)


func _process(delta: float) -> void:
	t += delta
	if t >= life:
		queue_free()
		return
	for it in items:
		var v: Vector2 = it["vel"]
		v.y += float(it["g"]) * delta
		v *= maxf(0.0, 1.0 - 3.2 * delta)
		it["vel"] = v
		it["pos"] = (it["pos"] as Vector2) + v * delta
		it["rot"] = float(it["rot"]) + float(it["spin"]) * delta
	queue_redraw()


func _draw() -> void:
	var k := clampf(t / life, 0.0, 1.0)
	var a := 1.0 - k * k
	for it in items:
		var v: Vector2 = it["vel"]
		var d := v.normalized() if v.length_squared() > 4.0 else Vector2.RIGHT.rotated(float(it["rot"]))
		var p: Vector2 = it["pos"]
		var half: Vector2 = d * float(it["len"]) * 0.5
		draw_line(p - half, p + half, Color(color, a), float(it["w"]))
	# 中心的一闪（前 40% 时间）
	if k < 0.4:
		draw_circle(Vector2.ZERO, 12.0 * (1.0 - k / 0.4), Color(color, 0.45 * (1.0 - k / 0.4)))
