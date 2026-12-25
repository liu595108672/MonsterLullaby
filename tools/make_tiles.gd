extends SceneTree

## 把地面图缩到 384 并做成镜像平铺的 768x768 无缝贴图。
## 运行：Godot --headless --path . -s tools/make_tiles.gd

const SRC := ["floor_dungeon", "floor_grave", "floor_abyss"]
const BASE := 256


func _init() -> void:
	for key in SRC:
		var path := ProjectSettings.globalize_path("res://assets/sprites/%s.png" % key)
		var img := Image.load_from_file(path)
		if img == null:
			print("skip ", key)
			continue
		img.convert(Image.FORMAT_RGB8)
		# 裁掉四周（生成图的暗角），只取中心区域，避免平铺出现亮斑光晕
		var w := img.get_width()
		var h := img.get_height()
		var side := int(min(w, h) * 0.74)
		img = img.get_region(Rect2i((w - side) / 2, (h - side) / 2, side, side))
		img.resize(BASE, BASE, Image.INTERPOLATE_LANCZOS)
		var out := Image.create(BASE * 2, BASE * 2, false, Image.FORMAT_RGB8)
		out.blit_rect(img, Rect2i(0, 0, BASE, BASE), Vector2i(0, 0))
		var fx := img.duplicate() as Image
		fx.flip_x()
		out.blit_rect(fx, Rect2i(0, 0, BASE, BASE), Vector2i(BASE, 0))
		var fy := img.duplicate() as Image
		fy.flip_y()
		out.blit_rect(fy, Rect2i(0, 0, BASE, BASE), Vector2i(0, BASE))
		var fxy := img.duplicate() as Image
		fxy.flip_x()
		fxy.flip_y()
		out.blit_rect(fxy, Rect2i(0, 0, BASE, BASE), Vector2i(BASE, BASE))
		var save_path := ProjectSettings.globalize_path("res://assets/sprites/%s_tile.png" % key)
		out.save_png(save_path)
		print("tile ", key, " ", BASE * 2)
	quit()
