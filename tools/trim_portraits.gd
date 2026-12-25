extends SceneTree

## 工具脚本：裁掉立绘透明边，保留高清尺寸（长边 1024），输出到 assets/portraits/。
## 运行：Godot --headless --path . -s tools/trim_portraits.gd

const RAW_DIR := "res://assets/portraits/raw"
const OUT_DIR := "res://assets/portraits"
const MAX_DIM := 1024


func _init() -> void:
	var dir := DirAccess.open(RAW_DIR)
	if dir == null:
		print("no raw dir: ", RAW_DIR)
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
		var used := img.get_used_rect()
		if used.size.x > 5 and used.size.y > 5:
			var pad := 12
			var x0: int = maxi(0, used.position.x - pad)
			var y0: int = maxi(0, used.position.y - pad)
			var x1: int = mini(img.get_width(), used.position.x + used.size.x + pad)
			var y1: int = mini(img.get_height(), used.position.y + used.size.y + pad)
			img = img.get_region(Rect2i(x0, y0, x1 - x0, y1 - y0))
		var w := img.get_width()
		var h := img.get_height()
		var scale := float(MAX_DIM) / float(maxi(w, h))
		if scale < 1.0:
			img.resize(maxi(1, int(w * scale)), maxi(1, int(h * scale)), Image.INTERPOLATE_LANCZOS)
		img.save_png(ProjectSettings.globalize_path(OUT_DIR + "/" + key + ".png"))
		done += 1
		print("wrote %s.png  %dx%d" % [key, img.get_width(), img.get_height()])
	print("done ", done)
	quit()
