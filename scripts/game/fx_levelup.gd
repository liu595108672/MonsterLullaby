class_name FXLevelUp
extends Node2D

## 升级时刻：脚下一亮、两圈金环荡开、身前一束光柱闪一下、几点光尘升起。
## 跟着玩家走（选完卡往往立刻继续跑）。这是全局少数几个值得庆祝的时刻之一，宁可夸张一点。

var t := 0.0
var duration := 0.9
var color := Color("f6d27a")
var motes: Array = []
var target: Node2D = null


func _init() -> void:
	material = GameContent.fx_material()


func setup(p_target: Node2D, p_color: Color = Color("f6d27a")) -> void:
	target = p_target
	color = p_color
	z_index = 28
	for i in 14:
		var a := randf() * TAU
		motes.append({
			"off": Vector2(cos(a), sin(a) * 0.6) * randf_range(16.0, 54.0),
			"h": randf_range(56.0, 130.0), "r": randf_range(2.6, 5.2),
			"delay": randf_range(0.0, 0.3), "sway": randf_range(-10.0, 10.0),
		})


func _process(delta: float) -> void:
	t += delta
	if t >= duration:
		queue_free()
		return
	if target != null and is_instance_valid(target):
		position = target.position
	queue_redraw()


func _draw() -> void:
	var k := clampf(t / duration, 0.0, 1.0)
	var a := 1.0 - k
	# 光柱：前一半时间里闪一下，向上收窄、越往上越淡，随后整体熄灭
	if k < 0.5:
		var kk := k / 0.5
		var w := 84.0 * (1.0 - 0.45 * kk)
		var tall := 300.0
		var alpha := (1.0 - kk * kk) * 0.85
		var n := 8
		for i in n:
			var f0 := float(i) / float(n)
			var f1 := float(i + 1) / float(n)
			var y0 := -tall * (1.0 - f0)
			var y1 := -tall * (1.0 - f1) - 1.0
			var hw0 := w * 0.5 * lerpf(1.0, 0.42, f0)
			var hw1 := w * 0.5 * lerpf(1.0, 0.42, f1)
			draw_colored_polygon(PackedVector2Array([Vector2(-hw0, y0), Vector2(hw0, y0), Vector2(hw1, y1), Vector2(-hw1, y1)]),
				Color(color, alpha * (0.22 + 0.78 * f0)))
		draw_rect(Rect2(-w * 0.09, -tall, w * 0.18, tall), Color(1.0, 0.98, 0.90, alpha * 0.95))
	# 脚下：先整体一亮，再荡开两圈金环
	draw_set_transform(Vector2(0.0, 2.0), 0.0, Vector2(1.0, 0.5))
	var flash := maxf(0.0, 1.0 - k * 5.0)
	if flash > 0.0:
		draw_circle(Vector2.ZERO, 92.0, Color(1.0, 0.95, 0.75, 0.45 * flash))
	var r := 24.0 + 132.0 * (1.0 - pow(1.0 - k, 2.4))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(color, a), 9.0 * (1.0 - k) + 2.0)
	draw_arc(Vector2.ZERO, r * 0.72, 0.0, TAU, 48, Color(1.0, 0.97, 0.80, 0.7 * a), 3.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# 升起的光尘
	for m in motes:
		var span := maxf(0.1, duration - float(m["delay"]))
		var mt := (t - float(m["delay"])) / span
		if mt <= 0.0 or mt >= 1.0:
			continue
		var e := 1.0 - pow(1.0 - mt, 2.0)
		var p: Vector2 = (m["off"] as Vector2) + Vector2(sin(mt * 5.0 + float(m["h"])) * float(m["sway"]), -float(m["h"]) * e)
		var rr := float(m["r"]) * (1.0 - mt * 0.5)
		var ma := 1.0 - mt
		draw_circle(p, rr * 2.6, Color(color, 0.3 * ma))
		draw_circle(p, rr, Color(1.0, 0.94, 0.70, ma))
