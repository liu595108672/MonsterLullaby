extends Node

## 截图工具：加载指定界面，等待若干秒后保存 PNG。
## 用法：Godot --path . res://tools/shot.tscn --screen=main_menu

var _screen := "main_menu"
var _wait := 1.8
var _mode := ""
var _out := ""
var _after := 0.0
var _tab := ""
var _grant := false
var _gear := ""
var _gold := -1
var _unlock := ""
var _focus := ""
var _treepath := ""
var _cards := ""
var _debug := ""


func _ready() -> void:
	for a in OS.get_cmdline_args():
		if a.begins_with("--screen="):
			_screen = a.split("=")[1]
		elif a.begins_with("--hero="):
			GameData.hero_id = a.split("=")[1]
		elif a.begins_with("--map="):
			GameData.map_id = a.split("=")[1]
		elif a.begins_with("--mode="):
			_mode = a.split("=")[1]
		elif a.begins_with("--wait="):
			_wait = float(a.split("=")[1])
		elif a.begins_with("--timescale="):
			Engine.time_scale = float(a.split("=")[1])
		elif a.begins_with("--after="):
			_after = float(a.split("=")[1])
		elif a.begins_with("--focus="):
			_focus = a.split("=")[1]
		elif a.begins_with("--treepath="):
			_treepath = a.split("=")[1]
		elif a.begins_with("--tab="):
			_tab = a.split("=")[1]
		elif a.begins_with("--gold="):
			_gold = int(a.split("=")[1])
		elif a.begins_with("--unlock="):
			_unlock = a.split("=")[1]
		elif a.begins_with("--gear="):
			_gear = a.split("=")[1]
		elif a.begins_with("--grant="):
			_grant = true
		elif a.begins_with("--out="):
			_out = a.split("=")[1]
		elif a.begins_with("--cards="):
			_cards = a.split("=")[1]
		elif a.begins_with("--debug="):
			_debug = a.split("=")[1]
		elif a.begins_with("--burst="):
			_burst = int(a.split("=")[1])
		elif a.begins_with("--gap="):
			_gap = float(a.split("=")[1])
		elif a.begins_with("--crop="):
			_crop = a.split("=")[1]
	if _debug == "1":
		GameData.set_debug_mode(true)
	elif _debug == "0":
		GameData.set_debug_mode(false)
	if _grant:
		GameData.gold = 2400
		GameData.relic_slots = 2
		for rid in GameContent.RELICS.keys():
			if not GameData.relics.has(rid):
				GameData.relics.append(rid)
		for pid in GameContent.TREE.keys():
			for n in GameContent.TREE[pid]["nodes"]:
				if not GameData.tree_unlocked.has(n["id"]):
					GameData.tree_unlocked.append(n["id"])
		GameData.relic_picks = ["bloodpact", "pendulum"]
		for aid in GameContent.ACTIVE_SKILLS.keys():
			if not GameData.actives_unlocked.has(aid):
				GameData.actives_unlocked.append(String(aid))
	if _gold >= 0:
		GameData.gold = _gold
	if _unlock != "":
		for x in _unlock.split(","):
			GameData.tree_unlocked.append(String(x))
	if _gear != "":
		# 只点亮指定流派的整张星盘，便于单派验收
		GameData.tree_unlocked = []
		for n in GameContent.tree_nodes(_gear):
			GameData.tree_unlocked.append(String(n["id"]))

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots"))
	var packed: PackedScene = load("res://scenes/%s.tscn" % _screen)
	if packed == null:
		print("no scene ", _screen)
		get_tree().quit()
		return
	var inst := packed.instantiate()
	add_child(inst)

	await get_tree().create_timer(_wait, true).timeout

	if _tab != "" and inst.has_method("_switch"):
		if _treepath != "" and _tab == "tree":
			inst.tree_path = _treepath
			inst.tree_sel = ""
		inst._switch(_tab)
		await get_tree().create_timer(0.4, true).timeout
		if _focus != "" and inst.has_method("_on_star_click"):
			inst._on_star_click(_focus)
			await get_tree().create_timer(0.25, true).timeout
	elif _mode == "levelup" and inst.has_method("_open_levelup"):
		inst.autoplay = false
		inst._open_levelup()
		# --skill=1：把三张卡换成职业专属技能（取前三条），专门验收卡面
		if OS.get_cmdline_args().has("--skill=1"):
			var lines: Array = GameContent.HERO_SKILLS[inst.hero_id]
			inst.levelup.open([
				inst._make_card("skill", String(lines[0]["id"])),
				inst._make_card("skill", String(lines[1]["id"])),
				inst._make_card("skill", String(lines[2]["id"])),
			], 3)
		# --cards=a,b,c：把三张卡换成指定的武器 / 被动（验收卡面文案）
		if _cards != "":
			var forced: Array = []
			for x in _cards.split(","):
				var cid := String(x)
				if GameContent.WEAPONS.has(cid):
					forced.append(inst._make_card("weapon_up" if int(inst.player.weapon_level(cid)) > 0 else "weapon_new", cid))
				elif GameContent.PASSIVES.has(cid):
					forced.append(inst._make_card("passive", cid))
			if forced.size() == 3:
				inst.levelup.open(forced, 3)
		await get_tree().create_timer(0.5, true).timeout
	elif _mode == "beam" and _screen == "game":
		inst.star.holy_t = 0.0
		await get_tree().create_timer(0.16, true).timeout
	elif _mode == "boss" and _screen == "game":
		inst.elapsed = GameContent.RUN_TIME - 0.4
		await get_tree().create_timer(2.2, true).timeout
	elif _mode == "phase2" and _screen == "game":
		# 快进到 BOSS 并直接打到半血，抓二阶段横幅与怒色
		inst.elapsed = GameContent.RUN_TIME - 0.4
		await get_tree().create_timer(2.2, true).timeout
		if inst.boss != null and is_instance_valid(inst.boss):
			inst.boss.take_damage(inst.boss.hp * 0.55, inst.boss.position + Vector2(0, -60), 0.0, false)
		await get_tree().create_timer(0.35, true).timeout
	elif _mode == "panel" and _screen == "main_menu":
		inst.help_panel.visible = true
		await get_tree().create_timer(0.3, true).timeout
	elif _mode == "pause" and _screen == "game":
		inst.toggle_pause(true)
		await get_tree().create_timer(0.3, true).timeout

	if _after > 0.0:
		await get_tree().create_timer(_after, true).timeout

	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var base := _out if _out != "" else "%s%s" % [_screen, ("_" + _mode) if _mode != "" else ""]
	var out := ProjectSettings.globalize_path("res://shots/%s.png" % base)
	img.save_png(out)
	print("shot saved: ", out)
	if _burst > 1:
		await _burst_shots(base)
	get_tree().quit()


## 连拍：每 gap 秒抓一帧，存成 <base>_0.png、_1.png … 用来看动作到底有没有动
var _burst := 0
var _gap := 0.08
var _crop := ""


func _burst_shots(base: String) -> void:
	for i in _burst:
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		if _crop != "":
			var p := _crop.split(",")
			if p.size() == 4:
				var r := Rect2i(int(p[0]), int(p[1]), int(p[2]), int(p[3]))
				r = r.intersection(Rect2i(Vector2i.ZERO, img.get_size()))
				img = img.get_region(r)
		img.save_png(ProjectSettings.globalize_path("res://shots/%s_%d.png" % [base, i]))
		await get_tree().create_timer(_gap, true).timeout
	print("burst saved: ", _burst, " frames")
