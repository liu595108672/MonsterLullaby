class_name HUD
extends Control

## 战斗内界面：血条、经验条、计时、武器栏、Boss 血条、横幅提示。

var world: Node = null

var hp_bar: ProgressBar
var hp_label: Label
var xp_bar: ProgressBar
var lv_label: Label
var time_label: Label
var time_sub: Label
var kills_label: Label
var gold_label: Label
var weapon_row: HBoxContainer
var passive_row: HBoxContainer
var active_row: HBoxContainer
var active_panels: Array = []      # 两个主动技能槽的面板引用（释放/失败时闪烁用）
var cast_rect: TextureRect         # 主动技能释放时的全屏技能色边缘闪光
var boss_bg: Panel
var boss_box: VBoxContainer
var boss_bar: ProgressBar
var boss_name: Label
var banner_title: Label
var banner_sub: Label
var toast_label: Label
var fps_label: Label
var hurt_rect: TextureRect
var _banner_tween: Tween
var _toast_tween: Tween
var _last_weapons := ""
var _last_passives := ""
var _last_active := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UITheme.theme()
	_build()


func _build() -> void:
	# 受击提示走屏幕边缘晕染（中央留清），比整屏刷红更不挡视线
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.0))
	grad.set_color(1, Color(1, 1, 1, 1.0))
	grad.add_point(0.68, Color(1, 1, 1, 0.0))
	var vig := GradientTexture2D.new()
	vig.gradient = grad
	vig.fill = GradientTexture2D.FILL_RADIAL
	vig.fill_from = Vector2(0.5, 0.5)
	vig.fill_to = Vector2(1.02, 0.5)
	vig.width = 256
	vig.height = 256
	hurt_rect = TextureRect.new()
	hurt_rect.texture = vig
	hurt_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hurt_rect.stretch_mode = TextureRect.STRETCH_SCALE
	hurt_rect.modulate = Color(0.75, 0.05, 0.05, 0.0)
	hurt_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hurt_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hurt_rect)

	# 主动技能释放反馈：同一张暗角染成技能色，边缘闪一下（中央留清，不挡视线）
	cast_rect = TextureRect.new()
	cast_rect.texture = vig
	cast_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cast_rect.stretch_mode = TextureRect.STRETCH_SCALE
	cast_rect.modulate = Color(1, 1, 1, 0.0)
	cast_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cast_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cast_rect)

	# ---------------- 左上：生命 + 武器
	var left := VBoxContainer.new()
	left.position = Vector2(26, 22)
	left.add_theme_constant_override("separation", 8)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(left)

	hp_bar = _make_bar(Color("a83b32"), Color("d0705a"), 318, 24)
	hp_bar.max_value = 100
	hp_bar.value = 100
	left.add_child(hp_bar)
	hp_label = UITheme.label("生命 100 / 100", 15, Color(0.98, 0.93, 0.84))
	hp_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hp_bar.add_child(hp_label)

	weapon_row = HBoxContainer.new()
	weapon_row.add_theme_constant_override("separation", 6)
	weapon_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(weapon_row)

	passive_row = HBoxContainer.new()
	passive_row.add_theme_constant_override("separation", 4)
	passive_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(passive_row)

	# ---------------- 中上：计时 + Boss
	var clock_bg := Panel.new()
	clock_bg.set_anchors_preset(Control.PRESET_CENTER_TOP)
	clock_bg.position = Vector2(-160, 6)
	clock_bg.custom_minimum_size = Vector2(320, 84)
	clock_bg.size = Vector2(320, 84)
	clock_bg.add_theme_stylebox_override("panel", UITheme.panel(Color(0.055, 0.048, 0.042, 0.62), 12, Color(0, 0, 0, 0), 0))
	clock_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(clock_bg)

	var center := VBoxContainer.new()
	center.set_anchors_preset(Control.PRESET_CENTER_TOP)
	center.position = Vector2(-200, 14)
	center.custom_minimum_size = Vector2(400, 0)
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	time_label = UITheme.title("00:00", 42, Color(0.96, 0.91, 0.82))
	time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(time_label)
	time_sub = UITheme.label("第 1 分钟", 15, Color(0.80, 0.74, 0.62))
	time_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(time_sub)

	boss_bg = Panel.new()
	boss_bg.set_anchors_preset(Control.PRESET_CENTER_TOP)
	boss_bg.position = Vector2(-292, 114)
	boss_bg.size = Vector2(584, 48)
	boss_bg.add_theme_stylebox_override("panel", UITheme.panel(Color(0.06, 0.05, 0.045, 0.55), 8, Color(0, 0, 0, 0), 0))
	boss_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_bg.visible = false
	add_child(boss_bg)

	boss_box = VBoxContainer.new()
	boss_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	boss_box.position = Vector2(-280, 122)
	boss_box.custom_minimum_size = Vector2(560, 0)
	boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_box.visible = false
	add_child(boss_box)
	boss_name = UITheme.label("BOSS", 16, Color(0.95, 0.78, 0.6))
	boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_box.add_child(boss_name)
	boss_bar = _make_bar(Color("8c2b28"), Color("d0a04a"), 560, 14)
	boss_bar.max_value = 100
	boss_bar.value = 100
	boss_box.add_child(boss_bar)

	# ---------------- 右上：统计
	var right := VBoxContainer.new()
	right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	right.position = Vector2(-280, 24)
	right.custom_minimum_size = Vector2(250, 0)
	right.alignment = BoxContainer.ALIGNMENT_END
	right.add_theme_constant_override("separation", 4)
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(right)
	kills_label = UITheme.label("击杀 0", 18, Color(0.90, 0.85, 0.76))
	kills_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(kills_label)
	gold_label = UITheme.label("魂晶 0", 18, Color("d9b45a"))
	gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(gold_label)

	# ---------------- 右上：暂停按钮（手机触屏的主入口；桌面也能点，键盘 ESC 不变）
	var pause_btn := Button.new()
	pause_btn.text = "II"
	pause_btn.custom_minimum_size = Vector2(48, 48)
	pause_btn.focus_mode = Control.FOCUS_NONE
	pause_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pause_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pause_btn.position = Vector2(-72, 88)
	pause_btn.pressed.connect(_on_pause_pressed)
	add_child(pause_btn)

	# ---------------- 底部：经验条
	var bottom := Control.new()
	bottom.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bottom.position = Vector2(-330, -56)
	bottom.custom_minimum_size = Vector2(660, 40)
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bottom)

	lv_label = UITheme.label("Lv.1", 15, Color(0.95, 0.90, 0.80))
	lv_label.position = Vector2(0, -4)
	bottom.add_child(lv_label)

	xp_bar = _make_bar(Color("5d7fa0"), Color("9fc4d8"), 600, 12)
	xp_bar.position = Vector2(52, 8)
	xp_bar.max_value = 10
	xp_bar.value = 0
	bottom.add_child(xp_bar)

	# ---------------- 主动技能（桌面左下贴 Q/E 键位；触屏移到右下放大成按钮，左手移动右手施法）
	active_row = HBoxContainer.new()
	if UITheme.touch_mode:
		active_row.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		active_row.position = Vector2(-216, -104)
	else:
		active_row.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		active_row.position = Vector2(26, -84)
	active_row.add_theme_constant_override("separation", 10)
	active_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(active_row)

	# ---------------- 横幅
	banner_title = UITheme.title("", 40, Color(0.96, 0.90, 0.78))
	banner_title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	banner_title.position = Vector2(-400, 214)
	banner_title.custom_minimum_size = Vector2(800, 0)
	banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_title.modulate.a = 0.0
	add_child(banner_title)

	banner_sub = UITheme.label("", 18, Color(0.86, 0.80, 0.68))
	banner_sub.set_anchors_preset(Control.PRESET_CENTER_TOP)
	banner_sub.position = Vector2(-400, 274)
	banner_sub.custom_minimum_size = Vector2(800, 0)
	banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_sub.modulate.a = 0.0
	add_child(banner_sub)

	toast_label = UITheme.label("", 18, Color(0.95, 0.84, 0.55))
	toast_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	toast_label.position = Vector2(-300, -110)
	toast_label.custom_minimum_size = Vector2(600, 0)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.modulate.a = 0.0
	add_child(toast_label)

	# FPS/画质档读数：Web 版与 --showfps 时可见，验证性能用
	fps_label = UITheme.label("", 13, Color(0.78, 0.74, 0.62))
	fps_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	fps_label.position = Vector2(-130, -26)
	fps_label.custom_minimum_size = Vector2(120, 18)
	fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	fps_label.visible = false
	add_child(fps_label)


func _make_bar(fill: Color, border: Color, w: int, h: int) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(w, h)
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", UITheme.panel(Color(0.07, 0.06, 0.06, 0.85), 3, Color(border, 0.45), 1))
	bar.add_theme_stylebox_override("fill", UITheme.panel(fill, 3, Color(border, 0.9), 1))
	return bar


# ------------------------------------------------------------------ 更新
func set_hp(hp: float, max_hp: float) -> void:
	hp_bar.max_value = maxf(1.0, max_hp)
	hp_bar.value = clampf(hp, 0.0, max_hp)
	hp_label.text = "生命 %d / %d" % [int(ceil(maxf(hp, 0.0))), int(max_hp)]


func set_xp(xp: float, need: float, level: int) -> void:
	xp_bar.max_value = maxf(1.0, need)
	xp_bar.value = clampf(xp, 0.0, need)
	lv_label.text = "Lv.%d" % level


func set_stats(elapsed: float, run_time: float, kills: int, gold: int) -> void:
	time_label.text = UITheme.format_time(elapsed)
	var left := maxf(0.0, run_time - elapsed)
	if left > 0.0:
		time_sub.text = "第 %d 分钟 · BOSS 还有 %s" % [int(elapsed / 60.0) + 1, UITheme.format_time(left)]
	else:
		time_sub.text = "BOSS 已降临"
	kills_label.text = "击杀 %d" % kills
	gold_label.text = "魂晶 %d" % gold


## 无尽模式：计时器下面显示「第 N 波 · 当前地牢」
func set_endless_stats(elapsed: float, wave: int, kills: int, gold: int, stage_name: String) -> void:
	time_label.text = UITheme.format_time(elapsed)
	time_sub.text = "第 %d 波 · %s" % [wave, stage_name]
	kills_label.text = "击杀 %d" % kills
	gold_label.text = "魂晶 %d" % gold


func set_kills(k: int) -> void:
	kills_label.text = "击杀 %d" % k


## FPS/画质档读数（右下角，set_fps_visible 打开才显示）
func set_fps_visible(on: bool) -> void:
	fps_label.visible = on


func set_fps(fps: int, tier: int) -> void:
	if not fps_label.visible:
		return
	fps_label.text = "%d FPS%s" % [fps, "" if tier == 0 else " · 画质%d" % tier]


func set_boss(ratio: float, boss_name_text: String) -> void:
	if ratio < 0.0:
		boss_box.visible = false
		boss_bg.visible = false
		return
	boss_box.visible = true
	boss_bg.visible = true
	boss_bar.value = clampf(ratio, 0.0, 1.0) * 100.0
	boss_name.text = boss_name_text


func set_weapons(list: Array) -> void:
	var sig := ""
	for w in list:
		sig += "%s%d," % [w["glyph"], int(w["level"])]
	if sig == _last_weapons:
		return
	_last_weapons = sig
	for c in weapon_row.get_children():
		c.queue_free()
	for w in list:
		weapon_row.add_child(_slot(String(w["glyph"]), w["color"], int(w["level"])))


func _slot(glyph: String, color: Color, lv: int) -> Control:
	var holder := Panel.new()
	holder.custom_minimum_size = Vector2(46, 46)
	holder.add_theme_stylebox_override("panel", UITheme.panel(color.darkened(0.78), 5, color, 1))
	var g := UITheme.label(glyph, 22, color.lightened(0.35))
	g.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	g.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	g.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	g.position = Vector2(0, -3)
	holder.add_child(g)
	var l := UITheme.label(str(lv), 12, Color(0.98, 0.94, 0.86))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	l.position = Vector2(-18, -17)
	l.size = Vector2(14, 14)
	holder.add_child(l)
	return holder


## 被动栏：条目为 {glyph, color, lv}（通用被动 + 职业专属技能合并，player.passive_chips() 产出）
## 主动技能栏：两格 {key, glyph, color, charges}（player 槽位由 world._active_slots 产出）
func set_active(slots: Array) -> void:
	var sig := ""
	for s in slots:
		sig += "%s%s%d" % [String(s.get("key", "")), String(s.get("glyph", "")), int(s.get("charges", 0))]
	if sig == _last_active:
		return
	_last_active = sig
	for c in active_row.get_children():
		c.queue_free()
	active_panels.clear()
	var touch := UITheme.touch_mode
	for i in slots.size():
		var s: Dictionary = slots[i]
		var col: Color = s["color"]
		var ch := int(s["charges"])
		var spent := ch <= 0
		# 槽位做成按钮：点击/触摸 = 释放该技能（与键盘 Q/E 同路径），样式沿用原面板
		var holder := Button.new()
		holder.custom_minimum_size = Vector2(96, 84) if touch else Vector2(84, 44)
		holder.focus_mode = Control.FOCUS_NONE
		holder.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var sb := UITheme.panel(
			Color(0.10, 0.09, 0.08, 0.86), 6,
			Color(col, 0.65) if not spent else Color(col, 0.22), 2)
		holder.add_theme_stylebox_override("normal", sb)
		holder.add_theme_stylebox_override("hover", sb.duplicate())
		holder.add_theme_stylebox_override("pressed", sb.duplicate())
		if spent:
			holder.modulate = Color(1, 1, 1, 0.45)
		if not touch:
			# 键位角标仅桌面显示（触屏没有 Q/E）
			var key := UITheme.label(String(s["key"]), 12, Color(0.78, 0.72, 0.60))
			key.position = Vector2(7, 2)
			holder.add_child(key)
		var g := UITheme.label(String(s["glyph"]), 32 if touch else 21, col.lightened(0.35) if not spent else Color(0.55, 0.53, 0.50))
		g.position = Vector2(12, 18) if touch else Vector2(9, 13)
		holder.add_child(g)
		var cnt := UITheme.label("×%d" % ch, 15 if touch else 13, Color(0.95, 0.90, 0.80) if not spent else Color(0.5, 0.48, 0.45))
		if touch:
			cnt.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
			cnt.position = Vector2(-44, -28)
			cnt.custom_minimum_size = Vector2(36, 18)
		else:
			cnt.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
			cnt.position = Vector2(-34, 2)
			cnt.custom_minimum_size = Vector2(28, 16)
		cnt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		holder.add_child(cnt)
		holder.pressed.connect(_on_active_pressed.bind(i))
		active_row.add_child(holder)
		active_panels.append(holder)


## 点击/触摸主动技槽位 = 释放该技能（use_active 内部自判状态与次数）
func _on_active_pressed(slot: int) -> void:
	if world != null:
		world.use_active(slot)


## 暂停按钮
func _on_pause_pressed() -> void:
	if world != null:
		world.toggle_pause(true)


func set_passives(chips: Array) -> void:
	var sig := ""
	for c in chips:
		sig += "%s%d" % [c["glyph"], int(c["lv"])]
	if sig == _last_passives:
		return
	_last_passives = sig
	for c in passive_row.get_children():
		c.queue_free()
	for c in chips:
		var lv := int(c["lv"])
		if lv <= 0:
			continue
		var col: Color = c["color"]
		var chip := Panel.new()
		chip.custom_minimum_size = Vector2(34, 26)
		chip.add_theme_stylebox_override("panel", UITheme.panel(Color(0.10, 0.09, 0.08, 0.85), 4, Color(col, 0.6), 1))
		var l := UITheme.label("%s%d" % [c["glyph"], lv], 13, col.lightened(0.35))
		l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		chip.add_child(l)
		passive_row.add_child(chip)


func show_banner(title: String, sub: String, dur: float = 2.6) -> void:
	banner_title.text = title
	banner_sub.text = sub
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	banner_title.modulate.a = 0.0
	banner_sub.modulate.a = 0.0
	_banner_tween = create_tween()
	_banner_tween.set_parallel(true)
	_banner_tween.tween_property(banner_title, "modulate:a", 1.0, 0.35)
	_banner_tween.tween_property(banner_sub, "modulate:a", 1.0, 0.45)
	_banner_tween.set_parallel(false)
	_banner_tween.tween_interval(maxf(0.3, dur - 0.8))
	_banner_tween.set_parallel(true)
	_banner_tween.tween_property(banner_title, "modulate:a", 0.0, 0.5)
	_banner_tween.tween_property(banner_sub, "modulate:a", 0.0, 0.5)


func toast(text: String) -> void:
	toast_label.text = text
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	toast_label.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.6)
	_toast_tween.tween_property(toast_label, "modulate:a", 0.0, 0.6)


func flash_hurt() -> void:
	hurt_rect.modulate = Color(0.75, 0.05, 0.05, hurt_rect.modulate.a)
	var tw := create_tween()
	tw.tween_property(hurt_rect, "modulate:a", 0.45, 0.05)
	tw.tween_property(hurt_rect, "modulate:a", 0.0, 0.26)


## 主动技能槽位闪烁：slot=0/1；fail=true 红闪（次数用尽还按），否则亮一下（成功释放）
func flash_active(slot: int, fail: bool = false) -> void:
	if slot < 0 or slot >= active_panels.size():
		return
	var p: Control = active_panels[slot]
	if not is_instance_valid(p):
		return
	var base := p.modulate
	var tw := create_tween()
	if fail:
		p.modulate = Color(1.9, 0.4, 0.4, base.a)
		tw.tween_property(p, "modulate", base, 0.45)
	else:
		p.modulate = Color(2.0, 2.0, 1.5, base.a)
		tw.tween_property(p, "modulate", base, 0.35)


## 主动技能释放的全屏反馈：边缘染一层技能色，快进慢出
func flash_cast(col: Color) -> void:
	cast_rect.modulate = Color(col.r, col.g, col.b, cast_rect.modulate.a)
	var tw := create_tween()
	tw.tween_property(cast_rect, "modulate:a", 0.26, 0.06)
	tw.tween_property(cast_rect, "modulate:a", 0.0, 0.34)
