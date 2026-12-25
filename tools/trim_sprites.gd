extends SceneTree

## 工具脚本：裁掉透明边、限制最大尺寸，输出到 assets/sprites/。
## 运行：Godot --headless --path . -s tools/trim_sprites.gd

const RAW_DIR := "res://assets/sprites/raw"
const OUT_DIR := "res://assets/sprites"
const KEEP_FULL := ["floor_dungeon", "floor_grave", "floor_abyss", "title_bg"]
const SIZES := {"title_bg": 1920, "floor_dungeon": 1024, "floor_grave": 1024, "floor_abyss": 1024}


func _init() -> void:
	var dir := DirAccess.open(RAW_DIR)
	if dir == null:
		print("no raw dir")
		quit()
		return
	var done := 0
	for f in dir.get_files():
		if not f.ends_with(".png"):
			continue
		var key := f.get_basename()
		var path := ProjectSettings.globalize_path(RAW_DIR + "/" + f)
		var img := Image.load_from_file(path)
		if img == null:
			print("skip ", f)
			continue
		img.convert(Image.FORMAT_RGBA8)
		var max_dim: int = int(SIZES.get(key, 512))
		if not (key in KEEP_FULL):
			var used := img.get_used_rect()
			if used.size.x > 5 and used.size.y > 5:
				var pad := 8
				var x0: int = maxi(0, used.position.x - pad)
				var y0: int = maxi(0, used.position.y - pad)
				var x1: int = mini(img.get_width(), used.position.x + used.size.x + pad)
				var y1: int = mini(img.get_height(), used.position.y + used.size.y + pad)
				img = img.get_region(Rect2i(x0, y0, x1 - x0, y1 - y0))
		var w := img.get_width()
		var h := img.get_height()
		var scale := float(max_dim) / float(maxi(w, h))
		if scale < 1.0:
			img.resize(maxi(1, int(w * scale)), maxi(1, int(h * scale)), Image.INTERPOLATE_LANCZOS)
		img.save_png(ProjectSettings.globalize_path(OUT_DIR + "/" + key + ".png"))
		done += 1
		print("wrote %s.png  %dx%d" % [key, img.get_width(), img.get_height()])
	print("done ", done)
	quit()
