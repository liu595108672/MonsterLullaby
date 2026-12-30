extends Control

## 局末结算。

var r: Dictionary = {}


func _ready() -> void:
	theme = UITheme.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r = GameData.last_result
	_build()


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color("100d0d")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	# 背景：封面插画压暗 + 模糊感，避免结算页一片死黑
	var bg_tex := TextureRect.new()
	bg_tex.texture = load("res://assets/sprites/title_bg.png")
	bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg_tex.modulate = Color(0.55, 0.50, 0.48, 0.55)
	bg_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg_tex)

	var veil := ColorRect.new()
	veil.color = Color(0.06, 0.05, 0.05, 0.72)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)

	var win := bool(r.get("win", false))
	var retreat := bool(r.get("retreat", false))
	var endless := bool(r.get("endless", false))
	var accent := Color("b79ad0") if endless else (Color("c8a24a") if win else Color("a85048"))

	var halo := ColorRect.new()
	halo.color = Color(accent, 0.10) if (win or endless) else Color(0.35, 0.10, 0.08, 0.18)
	halo.set_anchors_preset(Control.PRESET_CENTER_TOP)
	halo.position = Vector2(-320, 40)
	halo.custom_minimum_size = Vector2(640, 180)
	halo.size = Vector2(640, 180)
	add_child(halo)

	var title_text := ("无 尽 撤 退" if retreat else "无 尽 终 章") if endless else ("通 关" if win else ("撤 退" if retreat else "你 倒 下 了"))
	var title := UITheme.title(title_text, 62, accent.lightened(0.25))
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.position = Vector2(-400, 66)
	title.custom_minimum_size = Vector2(800, 0)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(title)

	var hero: Dictionary = GameContent.HEROES[String(r.get("hero", "knight"))]
	var map: Dictionary = GameContent.MAPS[String(r.get("map", "dungeon"))]
	var sub_text := ("%s · 无尽模式" % String(hero["name"])) if endless else ("%s · %s" % [hero["name"], map["name"]])
	var sub := UITheme.label(sub_text, 18, Color(0.80, 0.75, 0.65))
	sub.set_anchors_preset(Control.PRESET_CENTER_TOP)
	sub.position = Vector2(-400, 146)
	sub.custom_minimum_size = Vector2(800, 0)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(sub)

	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.position = Vector2(-320, -100)
	card.custom_minimum_size = Vector2(640, 0)
	card.add_theme_stylebox_override("panel", UITheme.panel(Color(0.115, 0.10, 0.09, 0.98), 8, Color(0.40, 0.34, 0.26, 1.0), 2))
	add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)

	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 8)
	v.add_child(g)

	var stats := [
		["生存时间", UITheme.format_time(float(r.get("time", 0.0)))],
		["击杀", str(int(r.get("kills", 0)))],
		["到达等级", "Lv.%d" % int(r.get("level", 1))],
		["本局魂晶", "+%d" % int(r.get("gold", 0))],
	]
	if endless:
		stats[2] = ["到达波次", "第 %d 波" % int(r.get("wave", 1))]
	for pair in stats:
		var cell := VBoxContainer.new()
		cell.custom_minimum_size = Vector2(148, 0)
		cell.add_theme_constant_override("separation", 0)
		var lab := UITheme.label(pair[0], 13, Color(0.66, 0.61, 0.52))
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(lab)
		var val := UITheme.label(pair[1], 26, Color(0.96, 0.91, 0.80))
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(val)
		if pair[0] == "本局魂晶":
			val.add_theme_color_override("font_color", Color("d9b45a"))
		g.add_child(cell)

	v.add_child(UITheme.hline(600))

	var total_text := "魂晶总计 %d　·　最佳生存 %s" % [GameData.gold, UITheme.format_time(GameData.best_time)]
	var note_text := "通关奖励已累加。去圣坛把魂晶换成下一次的底气。" if win else "魂晶照样结算。下一局的你会更难杀。"
	if endless:
		var eb := GameData.best_endless()
		total_text = "魂晶总计 %d" % GameData.gold
		if not eb.is_empty():
			total_text += "　·　历史最佳 第 %d 波 · %s" % [int(eb.get("wave", 1)), UITheme.format_time(float(eb.get("time", 0.0)))]
		var rank := int(r.get("rank", 0))
		if bool(r.get("ranked", false)):
			note_text = ("无尽榜单第 %d 名　·　魂晶已结算" % rank) if rank > 0 else "本局未进前 10　·　魂晶已结算"
		else:
			note_text = "调试模式 · 本局不计入无尽榜单　·　魂晶已结算"
	var total := UITheme.label(total_text, 17, Color(0.82, 0.76, 0.64))
	total.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(total)

	var note := UITheme.label(note_text, 14, Color(0.66, 0.61, 0.52))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(note)

	var loadout := String(r.get("loadout", ""))
	if loadout != "":
		v.add_child(UITheme.hline(600))
		var lo := UITheme.label("携带　" + loadout, 14, Color(0.72, 0.67, 0.57))
		lo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(lo)

	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	row.position = Vector2(-330, -96)
	row.add_theme_constant_override("separation", 18)
	add_child(row)

	var again := UITheme.button("再 来 一 局", 20)
	again.custom_minimum_size = Vector2(200, 50)
	again.pressed.connect(func():
		Sfx.play("ui", -4.0)
		get_tree().change_scene_to_file("res://scenes/game.tscn")
	)
	row.add_child(again)

	var prep := UITheme.button("更换配置", 20)
	prep.custom_minimum_size = Vector2(180, 50)
	prep.pressed.connect(func():
		Sfx.play("ui", -4.0)
		get_tree().change_scene_to_file("res://scenes/prep.tscn")
	)
	row.add_child(prep)

	var home := UITheme.button("返回营地", 20)
	home.custom_minimum_size = Vector2(180, 50)
	home.pressed.connect(func():
		Sfx.play("ui", -4.0)
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	)
	row.add_child(home)
