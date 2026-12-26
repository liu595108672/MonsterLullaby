class_name FXStatus
extends Node2D

## 敌人身上的状态覆盖层：盖在纸偶之上画点燃火舌 / 冰缓冰棱。
## （Enemy 自己的 _draw 在子节点之下，会被纸偶挡住，所以单独挂一层）

var burn := 0.0     # 点燃剩余时间
var chill := 0.0    # 冰缓剩余时间
var t := 0.0
var radius := 15.0
var height := 36.0


func _process(delta: float) -> void:
	t += delta
	if burn > 0.0 or chill > 0.0:
		queue_redraw()


## 一簇火舌：根部宽、向上收尖，尖头左右摇摆
func _flame(bx: float, by: float, wd: float, hgt: float, sway: float, c: Color) -> void:
	var tip := Vector2(bx + sway, by - hgt)
	draw_colored_polygon(PackedVector2Array([
		Vector2(bx - wd, by), Vector2(bx + wd, by),
		Vector2(bx + wd * 0.62, by - hgt * 0.55), tip, Vector2(bx - wd * 0.62, by - hgt * 0.55),
	]), c)


func _draw() -> void:
	if burn > 0.0:
		# 三簇沿身体往上舔的火舌（越往上越小），外加一点头顶的跳动亮斑
		for i in 3:
			var f := float(i) / 2.0
			var bx := sin(t * 13.0 + float(i) * 2.1) * (5.0 - 2.0 * f)
			var by := -height * (0.30 + 0.42 * f)
			var hgt := (32.0 - 9.0 * f) * (0.82 + 0.18 * sin(t * 19.0 + float(i) * 1.3))
			var wd := 9.0 - 2.4 * f
			var sway := sin(t * 15.0 + float(i)) * (5.0 - 1.5 * f)
			_flame(bx, by, wd, hgt, sway, Color(1.0, 0.48, 0.16, 0.62))
			_flame(bx, by - 1.0, wd * 0.55, hgt * 0.62, sway * 0.8, Color(1.0, 0.82, 0.42, 0.85))
			_flame(bx, by - 1.5, wd * 0.26, hgt * 0.32, sway * 0.5, Color(1.0, 0.96, 0.80, 0.9))
		var fl := 0.6 + 0.4 * sin(t * 21.0)
		draw_circle(Vector2(sin(t * 9.0) * 3.0, -height * 1.04), 3.4 * fl, Color(1.0, 0.94, 0.70, 0.85))
	if chill > 0.0:
		# 三根挂在身上的冰棱
		for i in 3:
			var a := float(i) * TAU / 3.0 + 0.6
			var p := Vector2(cos(a) * radius * 0.85, -height * 0.55 + sin(a) * height * 0.25)
			draw_line(p, p + Vector2(0.0, 13.0), Color(0.78, 0.93, 1.0, 0.85), 2.8)
			draw_line(p + Vector2(-3.0, 9.0), p + Vector2(3.0, 9.0), Color(0.85, 0.96, 1.0, 0.8), 2.0)
			draw_circle(p + Vector2(0.0, -1.5), 2.6, Color(0.92, 0.98, 1.0, 0.9))
