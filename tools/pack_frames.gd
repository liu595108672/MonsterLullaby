extends SceneTree

## 序列帧打包：切格 -> 裁透明边 -> 统一比例 -> 按脚底中线对齐 -> 输出到 assets/sprites/anim/
##
## 输入两种放法，任选其一：
##   A. assets/sprites/anim/raw/<key>/sheet.png  —— 一张 2×2 四格动作表
##      格子顺序：左上=idle 待机 / 右上=000 走A / 左下=001 走B / 右下=atk 攻击
##   B. assets/sprites/anim/raw/<key>/{idle,000,001,atk}.png —— 已经切好的单帧
## 输出：assets/sprites/anim/<key>_idle.png / _000.png / _001.png / _atk.png + <key>.txt
## 运行：Godot --headless --path . -s tools/pack_frames.gd
##
## 两条关键规则：
## 1. 同一角色所有帧共用同一个缩放比例（四格表天然一致），逐帧归一反而会把
##    蹲低的跨步帧放大去凑高度，播放时角色忽大忽小。
## 2. 每帧的脚底中点钉在画布底部中央 —— 每帧裁边后的包围盒都不一样，不钉就会左右横跳。

const RAW_DIR := "res://assets/sprites/anim/raw"
const OUT_DIR := "res://assets/sprites/anim"
const TARGET_H := 512      # 待机帧的身体高度基准（运行时再按角色数据缩放）
const PAD_X := 6
const FEET_BAND := 0.07    # 用底部 7% 的像素算脚底中线
const SHEET_ORDER := ["idle", "000", "001", "atk"]


func _init() -> void:
	var dir := DirAccess.open(RAW_DIR)
	if dir == null:
		print("no raw dir: ", RAW_DIR)
		quit()
		return
	var ok := 0
	for key in dir.get_directories():
		if _pack(key):
			ok += 1
	print("packed ", ok, " characters")
	quit()


func _pack(key: String) -> bool:
	var items := _load_sheet(key)
	if items.is_empty():
		items = _load_frames(key)
	if items.size() < 2:
		print("skip ", key, ": need at least 2 frames")
		return false

	# 定比例：整角色共用一个缩放系数
	var ref_px := 0.0
	for it in items:
		if String(it["name"]) == "idle":
			ref_px = float((it["img"] as Image).get_height())
	if ref_px <= 0.0:
		ref_px = float((items[0]["img"] as Image).get_height())
	var sc := float(TARGET_H) / maxf(1.0, ref_px)

	var max_w := 0
	var max_h := 0
	var ref_h := 0.0
	for it in items:
		var img: Image = it["img"]
		var nw: int = maxi(1, int(round(float(img.get_width()) * sc)))
		var nh: int = maxi(1, int(round(float(img.get_height()) * sc)))
		img.resize(nw, nh, Image.INTERPOLATE_LANCZOS)
		it["feet"] = _feet_x(img)
		if String(it["name"]) == "idle":
			ref_h = float(nh)
		max_w = maxi(max_w, nw)
		max_h = maxi(max_h, nh)
	if ref_h <= 0.0:
		ref_h = float(max_h)

	var canvas_w: int = max_w + PAD_X * 2
	var canvas_h: int = max_h

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	for it in items:
		var img: Image = it["img"]
		var canvas := Image.create(canvas_w, canvas_h, false, Image.FORMAT_RGBA8)
		canvas.fill(Color(0, 0, 0, 0))
		var x: int = int(round(float(canvas_w) * 0.5 - float(it["feet"])))
		var y: int = canvas_h - img.get_height()
		canvas.blend_rect(img, Rect2i(0, 0, img.get_width(), img.get_height()), Vector2i(x, y))
		var suffix := "_" + String(it["name"])
		canvas.save_png(ProjectSettings.globalize_path(OUT_DIR + "/" + key + suffix + ".png"))
		print("  %s%s.png  feet_x=%d  body=%dx%d" % [key, suffix, int(it["feet"]), img.get_width(), img.get_height()])

	# 记下基准身高：运行时按 body_h / ref_h 缩放，不同角色的大小才对
	var f := FileAccess.open(ProjectSettings.globalize_path(OUT_DIR + "/" + key + ".txt"), FileAccess.WRITE)
	if f != null:
		f.store_line(str(int(round(ref_h))))
	return true


## 2×2 四格表：按象限切
func _load_sheet(key: String) -> Array:
	var path := RAW_DIR + "/" + key + "/sheet.png"
	if not FileAccess.file_exists(ProjectSettings.globalize_path(path)):
		return []
	var sh := Image.load_from_file(ProjectSettings.globalize_path(path))
	if sh == null:
		return []
	sh.convert(Image.FORMAT_RGBA8)
	var hw := int(sh.get_width() / 2)
	var hh := int(sh.get_height() / 2)
	var rects := [
		Rect2i(0, 0, hw, hh),
		Rect2i(hw, 0, hw, hh),
		Rect2i(0, hh, hw, hh),
		Rect2i(hw, hh, hw, hh),
	]
	var out := []
	for i in rects.size():
		var im := _crop(sh.get_region(rects[i]))
		if im == null:
			continue
		out.append({"name": String(SHEET_ORDER[i]), "img": im})
	return out


## 已经切好的单帧
func _load_frames(key: String) -> Array:
	var src_dir := DirAccess.open(RAW_DIR + "/" + key)
	if src_dir == null:
		return []
	var files := []
	for f in src_dir.get_files():
		if f.ends_with(".png"):
			files.append(f)
	files.sort()
	var out := []
	for f in files:
		var img := Image.load_from_file(ProjectSettings.globalize_path(RAW_DIR + "/" + key + "/" + f))
		if img == null:
			continue
		img.convert(Image.FORMAT_RGBA8)
		var im := _crop(img)
		if im == null:
			continue
		out.append({"name": String(f.get_basename()), "img": im})
	return out


func _crop(img: Image) -> Image:
	var used := img.get_used_rect()
	if used.size.x < 4 or used.size.y < 4:
		return null
	return img.get_region(used)


## 底部 FEET_BAND 范围内所有不透明像素的横向重心 = 脚底中线
func _feet_x(img: Image) -> float:
	var w := img.get_width()
	var h := img.get_height()
	var y0: int = maxi(0, h - int(ceil(float(h) * FEET_BAND)))
	var sum := 0.0
	var n := 0
	for y in range(y0, h):
		for x in w:
			if img.get_pixel(x, y).a > 0.16:
				sum += float(x)
				n += 1
	if n == 0:
		return float(w) * 0.5
	return sum / float(n)
