extends Control

## 圣坛：三页——永久强化 / 遗物 / 技能树，全部用魂晶结算。

var grid: GridContainer
var gold_label: Label
var sub: Label
var hint: Label
var tab_bar: HBoxContainer
var content: Control
var tab := "meta"
var chart: StarChart
var tree_path := "holy"
var tree_sel := ""
var node_name: Label
var node_state: Label
var node_desc: Label
var node_buy: Button
var path_counts: Dictionary = {}

const TAB_DEFS := [
	["meta", "圣 坛"],
	["relic", "遗 物"],
	["active", "主动技"],
	["tree", "技能树"],
]


func _ready() -> void:
	theme = UITheme.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color("14100f")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var glow := ColorRect.new()
	glow.color = Color(0.16, 0.13, 0.09, 0.55)
	glow.set_anchors_preset(Control.PRESET_TOP_WIDE)
	glow.custom_minimum_size = Vector2(0, 150)
	glow.size.y = 150
	add_child(glow)

	var back := UITheme.button("← 返回", 17)
	back.position = Vector2(28, 20)
	back.custom_minimum_size = Vector2(110, 38)
	back.pressed.connect(func():
		Sfx.play("ui", -6.0)
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	)
	add_child(back)

	var title := UITheme.title("圣 坛", 34, Color("e3c273"))
	title.position = Vector2(280, 16)
	title.custom_minimum_size = Vector2(180, 0)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(title)

	gold_label = UITheme.label("", 20, Color("d9b45a"))
	gold_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	gold_label.position = Vector2(-230, 24)
	gold_label.custom_minimum_size = Vector2(200, 0)
	gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(gold_label)

	tab_bar = HBoxContainer.new()
	tab_bar.position = Vector2(60, 68)
	tab_bar.add_theme_constant_override("separation", 10)
	add_child(tab_bar)

	sub = UITheme.label("", 14, Color(0.70, 0.64, 0.54))
	sub.position = Vector2(400, 76)
	sub.custom_minimum_size = Vector2(620, 0)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(sub)

	content = Control.new()
	content.position = Vector2(0, 116)
	content.custom_minimum_size = Vector2(1080, 560)
	add_child(content)

	hint = UITheme.label("", 15, Color("d98a72"))
	hint.position = Vector2(70, 676)
	hint.custom_minimum_size = Vector2(940, 0)
	add_child(hint)

	_switch("meta")


func _switch(which: String) -> void:
	tab = which
	hint.text = ""
	hint.add_theme_color_override("font_color", Color("d98a72"))
	for c in tab_bar.get_children():
		c.queue_free()
	for def in TAB_DEFS:
		var id := String(def[0])
		var btn := UITheme.button(String(def[1]), 17)
		btn.custom_minimum_size = Vector2(132, 36)
		btn.pressed.connect(func():
			Sfx.play("ui", -10.0)
			_switch(id)
		)
		tab_bar.add_child(btn)
	_refresh()


func _refresh() -> void:
	gold_label.text = "魂晶 %d" % GameData.gold
	for c in content.get_children():
		c.queue_free()
	grid = null
	match tab:
		"meta":
			sub.text = "魂晶在每一局结束时结算，这里的强化永久生效"
			_build_meta()
		"relic":
			sub.text = "遗物买断后可携带出征，默认 %d 个携带位" % GameData.relic_slots
			_build_relic()
		"active":
			sub.text = "强力主动技能用魂晶买断，一次解锁永久可用；备战页选 2 个出征"
			_build_active()
		"tree":
			sub.text = "点亮即永久生效，不限数量；但要先点亮它连着的父节点"
			_build_tree()


# ------------------------------------------------------------------ 强化页
func _build_meta() -> void:
	grid = GridContainer.new()
	grid.columns = 2
	grid.position = Vector2(70, 4)
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 12)
	content.add_child(grid)
	for id in GameContent.META.keys():
		grid.add_child(_meta_row(String(id)))


func _meta_row(id: String) -> Control:
	var d: Dictionary = GameContent.META[id]
	var lv := GameData.meta_level(id)
	var maxlv := int(d["max"])
	var full := lv >= maxlv
	var cost := GameData.meta_cost(id)

	var panel := _panel(Vector2(560, 108))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	panel.add_child(h)

	var icon := UITheme.glyph_icon(String(d["glyph"]), Color("c8a24a"), 56)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(icon)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	v.add_child(UITheme.label(String(d["name"]), 20, Color(0.96, 0.91, 0.81)))
	var pips := ""
	for i in maxlv:
		pips += "●" if i < lv else "○"
	v.add_child(UITheme.label(pips + "  %d/%d" % [lv, maxlv], 13, Color("c8a24a")))
	v.add_child(UITheme.label(String(d["desc"]), 13, Color(0.74, 0.69, 0.60)))

	var v2 := VBoxContainer.new()
	v2.alignment = BoxContainer.ALIGNMENT_CENTER
	v2.add_theme_constant_override("separation", 4)
	h.add_child(v2)
	var price := UITheme.label("已满级" if full else "%d 魂晶" % cost, 15, Color("d9b45a") if not full else Color(0.55, 0.52, 0.46))
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v2.add_child(price)
	var btn := UITheme.button("强化", 16)
	btn.custom_minimum_size = Vector2(96, 36)
	btn.disabled = full or GameData.gold < cost
	btn.pressed.connect(func():
		if GameData.buy_meta(id):
			Sfx.play("levelup", -8.0, 1.2, 0.03)
			_refresh()
		else:
			Sfx.play("ui", -14.0, 0.8)
	)
	v2.add_child(btn)
	return _pad(panel, 14)


# ------------------------------------------------------------------ 遗物页
func _build_relic() -> void:
	var wrap := VBoxContainer.new()
	wrap.position = Vector2(70, 4)
	wrap.add_theme_constant_override("separation", 12)
	content.add_child(wrap)

	var slot := _panel(Vector2(1122, 56))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	slot.add_child(h)
	var info := UITheme.label("携带位  %d / %d" % [GameData.relic_picks.size(), GameData.relic_slots], 18, Color("d9b45a"))
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(info)
	var note := UITheme.label("已买断的遗物永久保存，可随时更换携带", 13, Color(0.70, 0.64, 0.54))
	note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(note)
	if GameData.relic_slots < 2:
		var b := UITheme.button("解锁第二格  %d" % GameContent.RELIC_SLOT_COST, 15)
		b.custom_minimum_size = Vector2(200, 36)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.disabled = GameData.gold < GameContent.RELIC_SLOT_COST
		b.pressed.connect(func():
			if GameData.buy_relic_slot():
				Sfx.play("levelup", -6.0, 0.9, 0.03)
				_switch("relic")
			else:
				hint.text = "魂晶不够，再下几趟地牢。"
		)
		h.add_child(b)
	wrap.add_child(_pad(slot, 14))

	grid = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 12)
	wrap.add_child(grid)

	for id in GameContent.RELICS.keys():
		grid.add_child(_relic_row(String(id)))


func _relic_row(id: String) -> Control:
	var d: Dictionary = GameContent.RELICS[id]
	var owned := GameData.has_relic(id)
	var equipped := GameData.relic_equipped(id)
	var cost := int(d["cost"])
	var col: Color = d["color"]

	var panel := _panel(Vector2(560, 108))
	if equipped:
		panel.add_theme_stylebox_override("panel", UITheme.panel(Color(0.14, 0.12, 0.095, 0.98), 7, col, 2))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	panel.add_child(h)

	var icon := UITheme.glyph_icon(String(d["glyph"]), col, 56)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(icon)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var tag := "携带中" if equipped else ("已拥有" if owned else "未获得")
	v.add_child(UITheme.label(String(d["name"]) + "   " + tag, 19, Color(0.96, 0.91, 0.81)))
	v.add_child(UITheme.label(String(d["desc"]), 13, Color(0.74, 0.69, 0.60)))

	var v2 := VBoxContainer.new()
	v2.alignment = BoxContainer.ALIGNMENT_CENTER
	v2.add_theme_constant_override("separation", 4)
	h.add_child(v2)
	var price := UITheme.label("已买断" if owned else "%d 魂晶" % cost, 15, Color("d9b45a") if not owned else Color(0.62, 0.57, 0.48))
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v2.add_child(price)

	var btn := UITheme.button("买下" if not owned else ("卸下" if equipped else "携带"), 16)
	btn.custom_minimum_size = Vector2(96, 36)
	if not owned:
		btn.disabled = GameData.gold < cost
		btn.pressed.connect(func():
			if GameData.buy_relic(id):
				Sfx.play("levelup", -6.0, 1.1, 0.03)
				_switch("relic")
			else:
				Sfx.play("ui", -14.0, 0.8)
		)
	else:
		btn.pressed.connect(func():
			var r := GameData.toggle_relic(id)
			if r == "full":
				hint.text = "携带位已满（%d 个），先卸下一件再带。" % GameData.relic_slots
				Sfx.play("ui", -14.0, 0.8)
			else:
				Sfx.play("ui", -10.0, 1.05)
			_switch("relic")
		)
	v2.add_child(btn)
	return _pad(panel, 14)


# ------------------------------------------------------------------ 主动技解锁页
func _build_active() -> void:
	var holder := VBoxContainer.new()
	holder.position = Vector2(40, 4)
	holder.add_theme_constant_override("separation", 12)
	content.add_child(holder)
	grid = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 12)
	holder.add_child(grid)
	# 只列需要买断的强力技能（免费的基础保命技不进这个页）
	for id in GameContent.ACTIVE_SKILLS.keys():
		if GameContent.ACTIVE_SKILLS[id].has("unlock"):
			grid.add_child(_active_unlock_row(String(id)))
	var total := 0
	var owned := 0
	for id in GameContent.ACTIVE_SKILLS.keys():
		if GameContent.ACTIVE_SKILLS[id].has("unlock"):
			total += 1
			if GameData.actives_unlocked.has(id):
				owned += 1
	var tip := UITheme.label("强力技能解锁进度  %d / %d  ·  解锁后到备战页勾选携带（Q / E 释放）" % [owned, total], 14, Color(0.70, 0.64, 0.54))
	holder.add_child(tip)


func _active_unlock_row(id: String) -> Control:
	var d: Dictionary = GameContent.ACTIVE_SKILLS[id]
	var owned: bool = GameData.actives_unlocked.has(id)
	var cost := int(d["unlock"])
	var col: Color = d["color"]

	var panel := _panel(Vector2(560, 108))
	if owned:
		panel.add_theme_stylebox_override("panel", UITheme.panel(Color(0.14, 0.12, 0.095, 0.98), 7, col, 2))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	panel.add_child(h)

	var icon := UITheme.glyph_icon(String(d["glyph"]), col, 56)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(icon)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var tag := "已解锁" if owned else "未解锁"
	v.add_child(UITheme.label(String(d["name"]) + "   " + tag + "   每局 %d 次" % int(d["charges"]), 19, Color(0.96, 0.91, 0.81)))
	v.add_child(UITheme.label(String(d["desc"]), 13, Color(0.74, 0.69, 0.60)))

	var v2 := VBoxContainer.new()
	v2.alignment = BoxContainer.ALIGNMENT_CENTER
	v2.add_theme_constant_override("separation", 4)
	h.add_child(v2)
	var price := UITheme.label("已解锁" if owned else "%d 魂晶" % cost, 15, Color("d9b45a") if not owned else Color(0.62, 0.57, 0.48))
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v2.add_child(price)

	var btn := UITheme.button("买断" if not owned else "已解锁", 16)
	btn.custom_minimum_size = Vector2(96, 36)
	if owned:
		btn.disabled = true
	else:
		btn.disabled = GameData.gold < cost
		btn.pressed.connect(func():
			if GameData.buy_active(id):
				Sfx.play("levelup", -6.0, 1.1, 0.03)
				_switch("active")
			else:
				Sfx.play("ui", -14.0, 0.8)
		)
	v2.add_child(btn)
	return _pad(panel, 14)


# ------------------------------------------------------------------ 技能树页（星盘）
func _build_tree() -> void:
	var row := HBoxContainer.new()
	row.position = Vector2(58, -6)
	row.add_theme_constant_override("separation", 8)
	content.add_child(row)
	for pid in GameContent.TREE.keys():
		var d: Dictionary = GameContent.TREE[pid]
		var on: bool = String(pid) == tree_path
		var b := UITheme.button(String(d["name"]), 15)
		b.custom_minimum_size = Vector2(104, 30)
		if on:
			b.add_theme_stylebox_override("normal", UITheme.panel(Color(0.24, 0.20, 0.13, 1.0), 6, Color(d["color"]), 2))
		b.pressed.connect(func():
			Sfx.play("ui", -10.0, 1.05)
			tree_path = String(pid)
			tree_sel = ""
			_switch("tree")
		)
		row.add_child(b)
		var cnt := UITheme.label("%d/%d" % [GameData.path_unlocked_count(String(pid)), GameContent.tree_nodes(String(pid)).size()], 12, Color(0.62, 0.57, 0.48))
		cnt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(cnt)
		path_counts[String(pid)] = cnt

	chart = StarChart.new()
	chart.position = Vector2(0, 34)
	chart.custom_minimum_size = Vector2(1000, 456)
	content.add_child(chart)
	chart.focused.connect(_on_star_focus)
	chart.activated.connect(_on_star_click)
	chart.setup(tree_path)

	# 右侧：本派简介与发展思路（三派的 intro / guide 写在 content.gd TREE 里）
	var td: Dictionary = GameContent.TREE[tree_path]
	var intro := _panel(Vector2(260, 456))
	intro.position = Vector2(1016, 34)
	content.add_child(intro)
	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 7)
	intro.add_child(iv)
	iv.add_child(UITheme.label(String(td["name"]) + " · " + String(td["motto"]), 15, Color(td["color"]).lightened(0.25)))
	var itext := UITheme.label(String(td.get("intro", "")), 12, Color(0.80, 0.75, 0.66))
	itext.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	itext.custom_minimum_size = Vector2(232, 0)
	iv.add_child(itext)
	iv.add_child(UITheme.spacer(4))
	iv.add_child(UITheme.label("发展思路", 13, Color("c8a24a")))
	for line in td.get("guide", []):
		var g := UITheme.label("· " + String(line), 12, Color(0.76, 0.71, 0.62))
		g.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		g.custom_minimum_size = Vector2(232, 0)
		iv.add_child(g)

	# 底部详情条
	var bar := _pad(_panel(Vector2(1000, 74)), 14)
	bar.position = Vector2(18, 484)
	bar.custom_minimum_size = Vector2(964, 74)
	content.add_child(bar)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	bar.add_child(h)

	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(330, 0)
	left.add_theme_constant_override("separation", 2)
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(left)
	node_name = UITheme.label("点一个节点查看", 19, Color(0.96, 0.91, 0.81))
	left.add_child(node_name)
	node_state = UITheme.label("环 1 起步，沿连线往里点", 12, Color(0.66, 0.61, 0.52))
	left.add_child(node_state)

	node_desc = UITheme.label("", 14, Color(0.78, 0.73, 0.63))
	node_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node_desc.custom_minimum_size = Vector2(470, 0)
	node_desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	node_desc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(node_desc)

	node_buy = UITheme.button("点亮", 17)
	node_buy.custom_minimum_size = Vector2(132, 42)
	node_buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	node_buy.disabled = true
	node_buy.pressed.connect(_buy_selected)
	h.add_child(node_buy)

	if tree_sel != "":
		_show_node(tree_sel)


func _on_star_focus(id: String) -> void:
	if tree_sel == "":
		_show_node(id)


func _on_star_click(id: String) -> void:
	tree_sel = id
	_show_node(id)


func _show_node(id: String) -> void:
	var nd: Dictionary = GameContent.tree_node(id)
	if nd.is_empty():
		return
	var owned := GameData.node_unlocked(id)
	var is_core := String(nd["parent"]) == ""
	var ring := int(nd["ring"]) + 1
	node_name.text = String(nd["name"]) + ("　★" if is_core else "")
	node_desc.text = String(nd["desc"])
	var chk := GameData.node_check(id)
	if owned:
		node_state.text = "已点亮 · 第 %d 环 · 永久生效" % ring
		node_state.add_theme_color_override("font_color", Color("d9b45a"))
		node_buy.text = "已点亮"
		node_buy.disabled = true
	else:
		node_state.add_theme_color_override("font_color", Color(0.66, 0.61, 0.52))
		match chk:
			"parent":
				var p := GameContent.tree_node(String(nd["parent"]))
				node_state.text = "第 %d 环 · 需先点亮「%s」" % [ring, String(p.get("name", ""))]
				node_buy.text = "未解锁"
				node_buy.disabled = true
			"gold":
				node_state.text = "第 %d 环 · 魂晶不足" % ring
				node_buy.text = "%d 魂晶" % int(nd["cost"])
				node_buy.disabled = true
			_:
				node_state.text = "第 %d 环 · 可以点亮" % ring
				node_buy.text = "点亮 %d" % int(nd["cost"])
				node_buy.disabled = false


func _buy_selected() -> void:
	if tree_sel == "":
		return
	var nd: Dictionary = GameContent.tree_node(tree_sel)
	if nd.is_empty():
		return
	if GameData.unlock_node(tree_sel):
		Sfx.play("levelup", -6.0, 1.15, 0.03)
		hud_toast("点亮「%s」" % nd["name"])
		chart.selected = tree_sel
		chart.refresh_states()
		gold_label.text = "魂晶 %d" % GameData.gold
		_show_node(tree_sel)
		_refresh_path_count()
	else:
		var chk := GameData.node_check(tree_sel)
		if chk == "parent":
			var p := GameContent.tree_node(String(nd["parent"]))
			hint.text = "「%s」还亮着灭的，先点亮它。" % String(p.get("name", ""))
		elif chk == "gold":
			hint.text = "魂晶不够，再下几趟地牢。"
		Sfx.play("ui", -14.0, 0.8)


func _refresh_path_count() -> void:
	for pid in path_counts.keys():
		var lbl: Label = path_counts[pid]
		if is_instance_valid(lbl):
			lbl.text = "%d/%d" % [GameData.path_unlocked_count(String(pid)), GameContent.tree_nodes(String(pid)).size()]


func hud_toast(t: String) -> void:
	hint.text = t
	hint.add_theme_color_override("font_color", Color("c8a24a"))


# ------------------------------------------------------------------ 小工具
func _panel(size: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = size
	panel.add_theme_stylebox_override("panel", UITheme.panel(Color(0.115, 0.10, 0.09, 0.96), 7, Color(0.34, 0.30, 0.24, 1.0), 2))
	return panel


func _pad(panel: PanelContainer, m: int) -> PanelContainer:
	var mc := MarginContainer.new()
	mc.add_theme_constant_override("margin_left", m)
	mc.add_theme_constant_override("margin_right", m)
	mc.add_theme_constant_override("margin_top", int(m * 0.6))
	mc.add_theme_constant_override("margin_bottom", int(m * 0.6))
	for k in panel.get_children():
		panel.remove_child(k)
		mc.add_child(k)
	panel.add_child(mc)
	return panel


func _spacer_row(w: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, 0)
	return c
