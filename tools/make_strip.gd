extends SceneTree

## 把连拍出来的 <name>_0.png … 横向拼成一条，方便一张图看动作是否连续。
## 运行：Godot --headless --path . -s tools/make_strip.gd -- --name=anim_game --count=6

func _init() -> void:
	var name := "anim_game"
	var count := 6
	var args := OS.get_cmdline_args()
	args.append_array(OS.get_cmdline_user_args())
	for a in args:
		if a.begins_with("--name="):
			name = a.split("=")[1]
		elif a.begins_with("--count="):
			count = int(a.split("=")[1])
	var imgs := []
	var w := 0
	var h := 0
	for i in count:
		var p := ProjectSettings.globalize_path("res://shots/%s_%d.png" % [name, i])
		var im := Image.load_from_file(p)
		if im == null:
			print("missing ", p)
			continue
		im.convert(Image.FORMAT_RGBA8)
		w += im.get_width()
		h = maxi(h, im.get_height())
		imgs.append(im)
	if imgs.is_empty():
		quit()
		return
	var strip := Image.create(w, h, false, Image.FORMAT_RGBA8)
	strip.fill(Color(0.06, 0.06, 0.06, 1.0))
	var x := 0
	for i in imgs.size():
		var im: Image = imgs[i]
		strip.blit_rect(im, Rect2i(0, 0, im.get_width(), im.get_height()), Vector2i(x, 0))
		if i > 0:
			for yy in h:
				strip.set_pixel(x, yy, Color(1, 0.85, 0.4, 0.9))
		x += im.get_width()
	var out := ProjectSettings.globalize_path("res://shots/%s_strip.png" % name)
	strip.save_png(out)
	print("strip saved: ", out, "  ", strip.get_width(), "x", strip.get_height())
	quit()
