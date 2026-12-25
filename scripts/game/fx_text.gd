class_name FXText
extends Node2D

## 飘字：伤害数字 / 拾取提示。

func setup(pos: Vector2, text: String, color: Color, size: int, rise: float = 44.0) -> void:
	position = pos
	z_index = 70
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", UITheme.font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("outline_size", 5)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.04, 0.9))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(120, 24)
	l.position = Vector2(-60, -12)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "position", pos + Vector2(randf_range(-10, 10), -rise), 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(self, "modulate:a", 0.0, 0.45).set_delay(0.28)
	tw.set_parallel(false)
	tw.tween_callback(queue_free)
