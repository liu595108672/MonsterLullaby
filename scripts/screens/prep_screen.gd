extends Control

## 备战：选骑士 + 选地牢。

var sel_hero := "knight"
var sel_map := "dungeon"
var endless := false
var hero_buttons: Dictionary = {}
var map_buttons: Dictionary = {}
var active_chips: Dictionary = {}
var start_btn: Button
var warn_label: Label


func _ready() -> void:
	theme = UITheme.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sel_hero = GameData.hero_id
	sel_map = GameData.map_id
	endless = GameData.mode == "endless"
	_build()
	_refresh_selection()


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color("161211")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var topbar := Control.new()
	topbar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	topbar.custom_minimum_size = Vector2(0, 68)
	add_child(topbar)

	var back := UITheme.button("← 返回", 17)
	back.position = Vector2(28, 20)
	back.custom_minimum_size = Vector2(110, 38)
	back.pressed.connect(func():
		Sfx.play("ui", -6.0)
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	)
	topbar.add_child(back)

	var title := UITheme.title("备战 · 无尽" if endless else "备战", 34, Color(0.96, 0.91, 0.80))
	title.position = Vector2(560, 18)
	title.custom_minimum_size = Vector2(160, 0)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	topbar.add_child(title)

	var gold := UITheme.label("魂晶 %d" % GameData.gold, 18, Color("d9b45a"))
	gold.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	gold.position = Vector2(-210, 26)
	gold.custom_minimum_size = Vector2(180, 0)
	gold.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	topbar.add_child(gold)

	# ---------------- 角色
	var h1 := UITheme.label("选择角色", 20, Color("c8a24a"))
	h1.position = Vector2(60, 76)
	add_child(h1)
	var h1s := UITheme.label("起手武器与专属被动各不相同，其余靠局内成长", 14, Color(0.66, 0.61, 0.52))
	h1s.position = Vector2(160, 82)
	add_child(h1s)

	var hero_grid := GridContainer.new()
	hero_grid.columns = 3
	hero_grid.position = Vector2(60, 106)
	hero_grid.add_theme_constant_override("h_separation", 16)
	hero_grid.add_theme_constant_override("v_separation", 10)
	add_child(hero_grid)
	for hid in GameContent.HEROES.keys():
		hid = String(hid)
		var b := _hero_card(hid)
		hero_grid.add_child(b)
		hero_buttons[hid] = b

	# ---------------- 地牢
	if endless:
		_build_endless_stages()
	else:
		var h2 := UITheme.label("选择地牢", 20, Color("c8a24a"))
		h2.position = Vector2(60, 384)
		add_child(h2)
		var h2s := UITheme.label("越深的地牢，怪物越硬，魂晶也越多", 14, Color(0.66, 0.61, 0.52))
		h2s.position = Vector2(160, 390)
		add_child(h2s)

		var map_row := HBoxContainer.new()
		map_row.position = Vector2(60, 414)
		map_row.add_theme_constant_override("separation", 22)
		add_child(map_row)
		for mid in GameContent.MAPS.keys():
			mid = String(mid)
			var b := _map_card(mid)
			map_row.add_child(b)
			map_buttons[mid] = b

	# ---------------- 出发
	var start := UITheme.button("开 始 无 尽 挑 战" if endless else "踏 入 地 牢", 26)
	start.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	start.position = Vector2(-170, -84)
	start.custom_minimum_size = Vector2(340, 56)
	start.add_theme_stylebox_override("normal", UITheme.panel(Color(0.30, 0.16, 0.11, 0.98), 6, Color("c8a24a"), 2))
	start.add_theme_stylebox_override("hover", UITheme.panel(Color(0.42, 0.22, 0.13, 1.0), 6, Color("e3c273"), 3))
	start.pressed.connect(_start_run)
	add_child(start)
	start_btn = start

	warn_label = UITheme.label("", 15, Color("d0705a"))
	warn_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	warn_label.position = Vector2(-260, -56)
	warn_label.custom_minimum_size = Vector2(520, 0)
	warn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	warn_label.modulate.a = 0.0
	add_child(warn_label)

	var tip := UITheme.label("WASD / 方向键移动 · 攻击全自动 · Q / E 主动技能 · ESC 暂停", 14, Color(0.62, 0.57, 0.48))
	tip.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	tip.position = Vector2(-260, -22)
	tip.custom_minimum_size = Vector2(520, 0)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(tip)

	# ---------------- 出征摘要（遗物 / 技能树）
	var sum_box := PanelContainer.new()
	sum_box.position = Vector2(56, 620)
	sum_box.custom_minimum_size = Vector2(336, 62)
	sum_box.add_theme_stylebox_override("panel", UITheme.panel(Color(0.09, 0.08, 0.07, 0.92), 6, Color(0.30, 0.27, 0.22, 0.9), 1))
	add_child(sum_box)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 14)
	pad.add_theme_constant_override("margin_right", 14)
	pad.add_theme_constant_override("margin_top", 7)
	pad.add_theme_constant_override("margin_bottom", 7)
	sum_box.add_child(pad)
	var sum := VBoxContainer.new()
	sum.add_theme_constant_override("separation", 2)
	pad.add_child(sum)

	var rel_names: Array = []
	for rid in GameData.relic_picks:
		if GameContent.RELICS.has(rid):
			rel_names.append(String(GameContent.RELICS[rid]["name"]))
	var rel_txt := "、".join(rel_names) if not rel_names.is_empty() else "无"
	var rl := UITheme.label("遗物 · " + rel_txt, 14, Color("c8a24a"))
	sum.add_child(rl)

	var nd_names: Array = []
	for pid in GameContent.TREE.keys():
		var n := GameData.path_unlocked_count(String(pid))
		if n > 0:
			nd_names.append("%s %d/%d" % [GameContent.TREE[pid]["name"], n, GameContent.tree_nodes(String(pid)).size()])
	var nd_txt := "、".join(nd_names) if not nd_names.is_empty() else "无（去圣坛点亮）"
	var tl := UITheme.label("技能树 · " + nd_txt, 14, Color("b79ad0"))
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tl.custom_minimum_size = Vector2(300, 0)
	sum.add_child(tl)

	# ---------------- 主动技能（选 2，Q / E 释放）
	var act_box := PanelContainer.new()
	act_box.position = Vector2(850, 588)
	act_box.custom_minimum_size = Vector2(412, 100)
	act_box.add_theme_stylebox_override("panel", UITheme.panel(Color(0.09, 0.08, 0.07, 0.92), 6, Color(0.30, 0.27, 0.22, 0.9), 1))
	add_child(act_box)
	var apad := MarginContainer.new()
	apad.add_theme_constant_override("margin_left", 12)
	apad.add_theme_constant_override("margin_right", 12)
	apad.add_theme_constant_override("margin_top", 5)
	apad.add_theme_constant_override("margin_bottom", 6)
	act_box.add_child(apad)
	var av := VBoxContainer.new()
	av.add_theme_constant_override("separation", 4)
	apad.add_child(av)
	var atitle := UITheme.label("主动技能 · 选 2（Q / E 释放，次数有限）", 12, Color("c8a24a"))
	av.add_child(atitle)
	# 11 个芯片排两行（6 + 5）
	var arows: Array = [HBoxContainer.new(), HBoxContainer.new()]
	for r2 in arows:
		(r2 as HBoxContainer).add_theme_constant_override("separation", 3)
		av.add_child(r2)
	var akeys := GameContent.ACTIVE_SKILLS.keys()
	for i in akeys.size():
		(arows[i / 6] as HBoxContainer).add_child(_active_chip(String(akeys[i])))


## 无尽模式的「地牢轮转」说明卡（取代普通模式的选图区）
func _build_endless_stages() -> void:
	var h2 := UITheme.label("无尽轮转", 20, Color("c8a24a"))
	h2.position = Vector2(60, 384)
	add_child(h2)
	var h2s := UITheme.label("三座地牢轮番上阵，每 10 波换一座，敌人一波比一波强", 14, Color(0.66, 0.61, 0.52))
	h2s.position = Vector2(160, 390)
	add_child(h2s)

	var box := PanelContainer.new()
	box.position = Vector2(60, 414)
	box.custom_minimum_size = Vector2(740, 156)
	box.add_theme_stylebox_override("panel", UITheme.panel(Color(0.115, 0.10, 0.09, 0.94), 8, Color(0.40, 0.34, 0.26, 1.0), 2))
	add_child(box)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 16)
	pad.add_theme_constant_override("margin_right", 16)
	pad.add_theme_constant_override("margin_top", 8)
	pad.add_theme_constant_override("margin_bottom", 8)
	box.add_child(pad)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	pad.add_child(v)
	var map_keys := GameContent.MAPS.keys()
	for i in map_keys.size():
		var mid := String(map_keys[i])
		var d: Dictionary = GameContent.MAPS[mid]
		var pool: Dictionary = d["pool"]
		var names: Array = []
		for k in pool.keys():
			names.append(String(GameContent.ENEMIES[k]["name"]))
		var line := "第 %d–%d 波 · %s —— 出没：%s" % [i * 10 + 1, i * 10 + 10, String(d["name"]), "、".join(names)]
		v.add_child(UITheme.label(line, 14, Color(0.88, 0.83, 0.73)))
	var ev := UITheme.label("每座地牢第 5 波：2 只精英；第 10 波：3 只精英 + BOSS。30 波后进入下一轮循环，强度继续叠加。", 13, Color(0.74, 0.66, 0.86))
	ev.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ev.custom_minimum_size = Vector2(700, 0)
	v.add_child(ev)


func _active_chip(aid: String) -> Button:
	var d: Dictionary = GameContent.ACTIVE_SKILLS[aid]
	var locked: bool = not GameData.active_unlocked(aid)
	var b := Button.new()
	b.custom_minimum_size = Vector2(45, 30)   # 11 个芯片排两行（6 + 5）
	b.focus_mode = Control.FOCUS_NONE
	b.text = ("%s 锁" % String(d["glyph"])) if locked else ("%s×%d" % [String(d["glyph"]), int(d["charges"])])
	b.add_theme_font_size_override("font_size", 13)
	b.tooltip_text = ("%s：%s\n未解锁 · 圣坛「主动技」页 %d 魂晶买断" % [String(d["name"]), String(d["desc"]), int(d.get("unlock", 0))]) if locked else ("%s：%s" % [String(d["name"]), String(d["desc"])])
	b.pressed.connect(func():
		Sfx.play("ui", -6.0, 1.05)
		var r := GameData.toggle_active(aid)
		if r == "full":
			_warn("最多携带 2 个主动技能，先取消一个")
		elif r == "locked":
			_warn("「%s」未解锁：去圣坛「主动技」页用 %d 魂晶买断" % [String(d["name"]), int(d.get("unlock", 0))])
			Sfx.play("ui", -14.0, 0.8)
		_refresh_selection()
	)
	active_chips[aid] = b
	return b


func _hero_card(hid: String) -> Button:
	var d: Dictionary = GameContent.HEROES[hid]
	var b := Button.new()
	b.custom_minimum_size = Vector2(372, 126)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func():
		Sfx.play("ui", -6.0, 1.1)
		sel_hero = hid
		_refresh_selection()
	)
	var head := HBoxContainer.new()
	head.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	head.offset_left = 14
	head.offset_right = -14
	head.offset_top = 8
	head.offset_bottom = -8
	head.add_theme_constant_override("separation", 12)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(head)

	var portrait := TextureRect.new()
	portrait.custom_minimum_size = Vector2(76, 110)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var path := GameContent.sprite_path(String(d["sprite"]))
	if ResourceLoader.exists(path):
		portrait.texture = load(path)
	head.add_child(portrait)

	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 1)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(info)

	var name := UITheme.label(String(d["name"]), 21, Color(0.97, 0.92, 0.82))
	info.add_child(name)
	var tag := UITheme.label(String(d["tag"]), 13, d["color"].lightened(0.35))
	info.add_child(tag)
	var wd: Dictionary = GameContent.WEAPONS[String(d["start_weapon"])]
	var start_weapon := UITheme.label("初始武器 · %s" % wd["name"], 12, Color(0.80, 0.74, 0.62))
	info.add_child(start_weapon)

	var stats := UITheme.label(
		"生命 %d　速度 %d　减伤 %d%%　暴击 %d%%" % [
			int(d["hp"]), int(d["speed"]), int(float(d["armor"]) * 100.0), int(float(d["crit"]) * 100.0)
		],
		11, Color(0.78, 0.72, 0.61))
	stats.autowrap_mode = TextServer.AUTOWRAP_OFF
	info.add_child(stats)

	var desc := UITheme.label(String(d["desc"]), 11, Color(0.70, 0.65, 0.56))
	desc.autowrap_mode = TextServer.AUTOWRAP_OFF
	desc.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	desc.custom_minimum_size = Vector2(250, 0)
	info.add_child(desc)

	# 未解锁角色：整卡压灰 + 角标
	if not GameData.hero_unlocked(hid):
		b.modulate = Color(0.68, 0.66, 0.70, 1.0)
		var badge := UITheme.label("未解锁 · %d 魂晶" % GameData.hero_unlock_cost(hid), 13, Color("d9b45a"))
		badge.position = Vector2(252, 8)
		badge.custom_minimum_size = Vector2(106, 0)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		b.add_child(badge)
	return b


func _map_card(mid: String) -> Button:
	var d: Dictionary = GameContent.MAPS[mid]
	var b := Button.new()
	b.custom_minimum_size = Vector2(372, 200)
	b.focus_mode = Control.FOCUS_NONE
	b.clip_contents = true
	b.pressed.connect(func():
		Sfx.play("ui", -6.0, 0.9)
		sel_map = mid
		_refresh_selection()
	)

	var thumb_path := GameContent.sprite_path(String(d["bg"]))
	if ResourceLoader.exists(thumb_path):
		var thumb := TextureRect.new()
		thumb.texture = load(thumb_path)
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		thumb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		thumb.modulate = Color(0.88, 0.85, 0.82, 0.72)
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(thumb)

	# 上深下浅的渐变：顶部文字清晰，底部露出地面贴图
	var veil := TextureRect.new()
	var vt := GradientTexture2D.new()
	var vg := Gradient.new()
	vg.set_color(0, Color(0.035, 0.030, 0.030, 0.93))
	vg.set_color(1, Color(0.035, 0.030, 0.030, 0.28))
	vg.add_point(0.62, Color(0.035, 0.030, 0.030, 0.62))
	vt.gradient = vg
	vt.width = 8
	vt.height = 256
	vt.fill_from = Vector2(0, 0)
	vt.fill_to = Vector2(0, 1)
	veil.texture = vt
	veil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	veil.stretch_mode = TextureRect.STRETCH_SCALE
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(veil)

	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 18
	v.offset_right = -18
	v.offset_top = 14
	v.offset_bottom = -12
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)

	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(head)
	var name := UITheme.label(String(d["name"]), 24, Color(0.97, 0.92, 0.82))
	head.add_child(name)
	var danger := UITheme.label("危险 " + "◆".repeat(int(d["danger"])), 14, Color("c87a5a"))
	danger.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	danger.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(danger)

	var desc := UITheme.rich(String(d["desc"]), 14, Color(0.78, 0.73, 0.64))
	desc.custom_minimum_size = Vector2(336, 0)
	v.add_child(desc)

	var pool: Dictionary = d["pool"]
	var names: Array = []
	for k in pool.keys():
		var ed: Dictionary = GameContent.ENEMIES[k]
		names.append(ed["name"])
	var enemies := UITheme.label("出没：" + "、".join(names), 13, Color(0.70, 0.65, 0.56))
	enemies.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(enemies)
	return b


func _refresh_selection() -> void:
	for hid in hero_buttons.keys():
		var b: Button = hero_buttons[hid]
		var on: bool = String(hid) == sel_hero
		var lk: bool = not GameData.hero_unlocked(String(hid))
		var bg := Color(0.20, 0.165, 0.135, 1.0) if on else Color(0.115, 0.10, 0.09, 0.96)
		var bd := Color("c8a24a") if on else Color(0.34, 0.30, 0.25, 1.0)
		if lk:
			bg = bg * Color(0.55, 0.55, 0.60, 1.0)
			bd = Color(0.26, 0.24, 0.21, 1.0)
		b.add_theme_stylebox_override("normal", UITheme.panel(bg, 8, bd, 3 if on else 2))
		b.add_theme_stylebox_override("hover", UITheme.panel(Color(0.22, 0.18, 0.14, 1.0), 8, Color("d8b96a") if not lk else Color(0.30, 0.27, 0.22, 1.0), 3))
		b.add_theme_stylebox_override("pressed", UITheme.panel(Color(0.18, 0.15, 0.12, 1.0), 8, Color("e3c273"), 3))
	for aid in active_chips.keys():
		var ab: Button = active_chips[aid]
		var aon: bool = GameData.active_equipped(String(aid))
		var acol: Color = GameContent.ACTIVE_SKILLS[aid]["color"]
		var alk: bool = not GameData.active_unlocked(String(aid))
		ab.add_theme_color_override("font_color", Color(0.52, 0.50, 0.47) if alk else (acol.lightened(0.35) if aon else Color(0.70, 0.65, 0.56)))
		ab.add_theme_stylebox_override("normal", UITheme.panel(
			Color(0.24, 0.19, 0.14, 1.0) if aon else Color(0.12, 0.11, 0.10, 0.95),
			5, acol if aon else Color(0.34, 0.30, 0.25, 1.0), 2 if aon else 1))
		ab.add_theme_stylebox_override("hover", UITheme.panel(Color(0.22, 0.18, 0.14, 1.0), 5, Color("d8b96a"), 2))
		ab.add_theme_stylebox_override("pressed", UITheme.panel(Color(0.18, 0.15, 0.12, 1.0), 5, Color("e3c273"), 2))
	if start_btn != null:
		if not GameData.hero_unlocked(sel_hero):
			start_btn.text = "解锁并出战 · %d 魂晶" % GameData.hero_unlock_cost(sel_hero)
		else:
			start_btn.text = "开 始 无 尽 挑 战" if endless else "踏 入 地 牢"
	for mid in map_buttons.keys():
		var b: Button = map_buttons[mid]
		var on: bool = String(mid) == sel_map
		b.add_theme_stylebox_override("normal", UITheme.panel(
			Color(0.18, 0.15, 0.13, 0.92) if on else Color(0.10, 0.09, 0.08, 0.88),
			8, Color("c8a24a") if on else Color(0.34, 0.30, 0.25, 1.0), 3 if on else 2))
		b.add_theme_stylebox_override("hover", UITheme.panel(Color(0.20, 0.17, 0.14, 0.95), 8, Color("d8b96a"), 3))
		b.add_theme_stylebox_override("pressed", UITheme.panel(Color(0.17, 0.14, 0.12, 0.95), 8, Color("e3c273"), 3))


func _start_run() -> void:
	# 选中未解锁角色时，这个按钮就是解锁入口
	if not GameData.hero_unlocked(sel_hero):
		var cost := GameData.hero_unlock_cost(sel_hero)
		var d: Dictionary = GameContent.HEROES[sel_hero]
		if not GameData.unlock_hero(sel_hero):
			_warn("魂晶不足：解锁%s还需 %d 魂晶" % [String(d["name"]), cost - GameData.gold])
			Sfx.play("ui", -8.0, 0.6)
			return
		Sfx.play("coin", -2.0, 1.25)
		_refresh_selection()
	GameData.hero_id = sel_hero
	if not endless:
		GameData.map_id = sel_map
	Sfx.play("ui", -3.0, 0.85)
	get_tree().change_scene_to_file("res://scenes/game.tscn")


func _warn(text: String) -> void:
	warn_label.text = text
	warn_label.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(1.8)
	tw.tween_property(warn_label, "modulate:a", 0.0, 0.6)
