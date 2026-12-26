extends Node2D

## 骨骼纸偶验收条：原画 vs 静止 vs 待机 vs 走路四相位 vs 蓄力/出手/受击。
## 同时做覆盖诊断：原画不透明像素若没被任何切块覆盖，会在 rig_cover_<key>.png 里标成品红。
## 用法：Godot --path . res://tools/rig_bench.tscn  [--keys=knight,dancer]
## 蓄力 / 出手两格用各职业的起手武器动作（见 ATTACK_KIND）；动态效果用 rig_motion.tscn 录。

const CELL_W := 230.0
const CELL_H := 270.0
const BODY_H := 190.0
const ATTACK_KIND := {"knight": "melee_arc", "mage": "projectile", "ranger": "boomerang", "sister": "nova", "dancer": "chain"}

var keys: Array = []


func _ready() -> void:
	for a in OS.get_cmdline_args():
		if a.begins_with("--keys="):
			for k in a.split("=")[1].split(","):
				keys.append(String(k))
	if keys.is_empty():
		keys = SkeletonRigs.RIGS.keys()
	# 待机/走路带随机相位，固定种子让每次验收图可比
	seed(20261226)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots"))
	for k in keys:
		if not SkeletonRigs.RIGS.has(k):
			printerr("[RIG] no rig for key: ", k, "（先跑 tools/rig_cut.gd 烘焙）")
			continue
		await _render_key(String(k))
	get_tree().quit()


func _render_key(key: String) -> void:
	for c in get_children():
		c.queue_free()
	await get_tree().process_frame
	var titles := ["原图", "静止", "待机", "走0", "走1", "走2", "走3", "蓄力", "出手", "受击"]
	var w := CELL_W * 5.0
	var h := CELL_H * 2.0 + 30.0
	var cam := Camera2D.new()
	cam.position = Vector2(w * 0.5, h * 0.5)
	var vp := get_viewport().get_visible_rect().size
	var z := minf(vp.x / w, vp.y / h)
	cam.zoom = Vector2(z, z)
	add_child(cam)
	cam.make_current()
	var bg := ColorRect.new()
	bg.color = Color("1b1a19")
	bg.size = Vector2(w, h)
	add_child(bg)
	var font: Font = UITheme.font()
	for i in titles.size():
		var col: int = i % 5
		var row: int = i / 5
		var l := Label.new()
		l.text = titles[i]
		l.add_theme_font_override("font", font)
		l.add_theme_font_size_override("font_size", 15)
		l.add_theme_color_override("font_color", Color(0.82, 0.78, 0.68))
		l.position = Vector2(CELL_W * float(col) + 8.0, 4.0 + CELL_H * float(row))
		l.size = Vector2(CELL_W, 20.0)
		add_child(l)
		var base := Vector2(CELL_W * (float(col) + 0.5), CELL_H * float(row) + CELL_H - 24.0)
		match i:
			0:
				_orig(key, base)
			1:
				_moment(key, base, "rest", 0.0)
			2:
				_moment(key, base, "idle", 0.0)
			3, 4, 5, 6:
				_moment(key, base, "walk", float(i - 3) * 0.5)
			7:
				_moment(key, base, "windup", 0.0)
			8:
				_moment(key, base, "strike", 0.0)
			9:
				_moment(key, base, "hurt", 0.0)
	_coverage(key)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("res://shots/rig_bench_%s.png" % key))
	print("rig bench saved: ", key)


func _orig(key: String, pos: Vector2) -> void:
	var rig: Dictionary = SkeletonRigs.RIGS[key]
	var tex: Texture2D = load(String(rig["image"]))
	var sp := Sprite2D.new()
	sp.texture = tex
	var s: float = BODY_H / float(rig["ref_h"])
	sp.scale = Vector2(s, s)
	sp.offset = Vector2(0, -tex.get_height() * 0.5)
	sp.position = pos
	add_child(sp)


func _moment(key: String, pos: Vector2, mode: String, phase: float) -> void:
	var kind := String(ATTACK_KIND.get(key, "melee_arc"))
	var prof: Dictionary = PoseSprite.PROFILES.get(kind, PoseSprite.PROFILES["melee_arc"])
	var a := SkeletonActor.new()
	add_child(a)
	a.home = pos
	a.position = pos
	a.setup(key, BODY_H)
	match mode:
		"rest":
			a._reset_pose()
		"idle":
			a.tick(0.35, false, 0.0, 1.0)
		"walk":
			a.walk_t = phase
			a.tick(0.0, true, 0.7, 1.0)
		"windup":
			a.attack(kind)
			a.tick(float(prof["windup"]) - 0.005, false, 0.0, 1.0)
		"strike":
			a.attack(kind)
			a.tick(float(prof["windup"]) + float(prof["strike"]) * 0.6, false, 0.0, 1.0)
		"hurt":
			a.hurt(Vector2(1, 0))
			a.tick(0.03, false, 0.0, 1.0)


## 覆盖诊断：原画不透明像素（每 3px 采样）是否落在某个切块多边形里
func _coverage(key: String) -> void:
	var rig: Dictionary = SkeletonRigs.RIGS[key]
	var tex: Texture2D = load(String(rig["image"]))
	if tex == null:
		return
	var img: Image = tex.get_image()
	if img == null:
		return
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	var polys: Array = []
	for pd in rig["parts"]:
		polys.append(PackedVector2Array(pd["poly"]))
	var missing := 0
	var dbg: Image = img.duplicate()
	dbg.convert(Image.FORMAT_RGBA8)
	for y in range(0, h, 3):
		for x in range(0, w, 3):
			if img.get_pixel(x, y).a <= 0.25:
				continue
			var pt := Vector2(float(x) + 0.5, float(y) + 0.5)
			var inside := false
			for poly in polys:
				if Geometry2D.is_point_in_polygon(pt, poly):
					inside = true
					break
			if not inside:
				missing += 1
				dbg.set_pixel(x, y, Color(1, 0, 1, 1))
	print("[RIG] %s coverage missing samples=%d (3px step)" % [key, missing])
	dbg.save_png(ProjectSettings.globalize_path("res://shots/rig_cover_%s.png" % key))
