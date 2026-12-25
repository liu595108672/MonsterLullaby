extends Node2D

## 动作验收条：把每个角色的「待机 / 走路四相位 / 出手 / 受击」并排画成一条胶片，
## 一张截图就能看出帧间有没有跳尺寸、跳位置、朝向翻转。
## 用法：Godot --path . res://tools/anim_bench.tscn --keys=knight,skeleton --out=anim_bench
## 不加 --keys 时默认跑全部角色。

const CELL_W := 150.0
const CELL_H := 200.0
const ROW_GAP := 26.0
const BODY_H := 96.0

var keys: Array = []
var out_name := "anim_bench"
var cam: Camera2D


func _ready() -> void:
	for a in OS.get_cmdline_args():
		if a.begins_with("--keys="):
			for k in a.split("=")[1].split(","):
				keys.append(String(k))
		elif a.begins_with("--out="):
			out_name = a.split("=")[1]
	if keys.is_empty():
		keys = ["knight", "mage", "ranger", "sister", "dancer",
			"skeleton", "ghoul", "golem", "imp", "bat", "wraith",
			"boss_guard", "boss_lich", "boss_demon"]
	_build()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots"))
	img.save_png(ProjectSettings.globalize_path("res://shots/%s.png" % out_name))
	print("bench saved: ", out_name)
	get_tree().quit()


func _build() -> void:
	var w := CELL_W * 8.0
	var h := (CELL_H + ROW_GAP) * float(keys.size()) + 40.0
	cam = Camera2D.new()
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
	var titles := ["待机", "迈步1", "迈步2", "迈步3", "迈步4", "蓄力", "出手", "受击"]
	for i in titles.size():
		var l := Label.new()
		l.text = String(titles[i])
		l.add_theme_font_override("font", font)
		l.add_theme_font_size_override("font_size", 15)
		l.add_theme_color_override("font_color", Color(0.82, 0.78, 0.68))
		l.position = Vector2(CELL_W * float(i) + 8.0, 6.0)
		l.size = Vector2(CELL_W, 20.0)
		add_child(l)

	for r in keys.size():
		var key := String(keys[r])
		var y := 32.0 + (CELL_H + ROW_GAP) * float(r)
		var name_l := Label.new()
		name_l.text = key
		name_l.add_theme_font_override("font", font)
		name_l.add_theme_font_size_override("font_size", 14)
		name_l.add_theme_color_override("font_color", Color(0.62, 0.58, 0.50))
		name_l.position = Vector2(8.0, y + CELL_H - 16.0)
		name_l.size = Vector2(200.0, 18.0)
		add_child(name_l)

		# 待机
		_moment(key, Vector2(CELL_W * 0.5, y + CELL_H - 30.0), "idle", 0.0)
		# 走路四相位
		for i in 4:
			_moment(key, Vector2(CELL_W * (1.5 + float(i)), y + CELL_H - 30.0), "walk", float(i) + 0.5)
		# 蓄力 / 出手
		_moment(key, Vector2(CELL_W * 5.5, y + CELL_H - 30.0), "windup", 0.0)
		_moment(key, Vector2(CELL_W * 6.5, y + CELL_H - 30.0), "strike", 0.0)
		# 受击
		_moment(key, Vector2(CELL_W * 7.5, y + CELL_H - 30.0), "hurt", 0.0)


func _moment(key: String, pos: Vector2, mode: String, phase: float) -> void:
	var p := PoseSprite.new()
	add_child(p)
	p.setup(key, BODY_H)
	p.home = pos
	match mode:
		"idle":
			p.tick(0.0, false, 0.0, 1.0)
		"walk":
			p.walk_t = phase
			p.tick(0.0, true, 0.7, 1.0)
		"windup":
			p.attack("melee_arc")
			p.state_t = float(PoseSprite.PROFILES["melee_arc"]["windup"]) - 0.005
			p.tick(0.0, false, 0.0, 1.0)
		"strike":
			p.attack("melee_arc")
			p.state_t = float(PoseSprite.PROFILES["melee_arc"]["windup"]) + float(PoseSprite.PROFILES["melee_arc"]["strike"]) * 0.6
			p.tick(0.0, false, 0.0, 1.0)
		"hurt":
			p.hurt(Vector2(1, 0))
			p.state_t = 0.03
			p.tick(0.0, false, 0.0, 1.0)
