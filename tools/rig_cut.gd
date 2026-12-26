extends SceneTree

## 半自动切块：手写粗区域（tools/rig_regions.gd）∩ 原画不透明像素 → 精确多边形，
## 烘焙进 scripts/data/skeleton_rigs.gd 的 BAKED 区段（标记之间，别手改）。
##
## 部件字段：
##   name / bone / z        名称、所绑骨骼、绘制层
##   take   粗区域多边形（原图像素坐标）：这块部件"想要"的范围，会自动裁到不透明像素
##   cut    可选，默认 = take；从更下层部件手里"拿走"的范围。想留重叠余量时写得比 take 小
##   under  可选，画在它上面的部件名列表——那些部件的 cut 会从本块里挖掉
##   alpha  可选，不透明判定阈值（默认 0.2，与 rig_bench 覆盖诊断的 0.25 对齐；火焰/光晕这类软边部件调更低）
##   fill_of + host        垫底块：给 host 补一块位于 fill_of 部件正下方的贴图
##                         （fill_of 移开后露出的洞用它堵），uv_off / uv_mirror_x / color 决定贴什么
##   margin 垫底块向外扩的像素（默认 4）
##   poly   手写部件：原样输出（可配 uv_off / uv_rect / color）
##
## 运行：Godot --headless --path . -s tools/rig_cut.gd
##      总是全量重写 BAKED 区段（只烘一部分会把别的角色从文件里抹掉）；
##      加 --debug=/tmp/x 额外输出分区着色图 <key>_own.png / <key>_fill.png，--keys= 只筛调试输出

const REGIONS_PATH := "res://tools/rig_regions.gd"
const RIGS_PATH := "res://scripts/data/skeleton_rigs.gd"
const BEGIN_MARK := "\t# ---- BEGIN BAKED"
const END_MARK := "\t# ---- END BAKED"
const EPS := 1.2
const MIN_AREA := 10.0

var _keys: Array = []
var _debug_dir := ""


func _init() -> void:
	var args := OS.get_cmdline_args()
	args.append_array(OS.get_cmdline_user_args())
	for a in args:
		if a.begins_with("--keys="):
			for k in a.split("=")[1].split(","):
				_keys.append(String(k))
		elif a.begins_with("--debug="):
			_debug_dir = a.split("=")[1]
		elif a == "--selftest":
			_selftest()
			return
	var regions: Dictionary = load(REGIONS_PATH).REGIONS
	var out := ""
	for k in regions.keys():
		out += _bake(String(k), regions[String(k)])
	_write_rigs(out)
	quit()


# ------------------------------------------------------------------ 烘焙
func _bake(key: String, spec: Dictionary) -> String:
	var img := Image.load_from_file(ProjectSettings.globalize_path(String(spec["image"])))
	if img == null:
		printerr("[RIGCUT] image missing: ", spec["image"])
		return ""
	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	var data := img.get_data()
	var parts: Array = spec["parts"]

	# 1. 普通部件掩码
	var masks: Dictionary = {}
	for p in parts:
		var pd: Dictionary = p
		if pd.has("poly") or pd.has("fill_of"):
			continue
		masks[String(pd["name"])] = _mask(_poly(pd, "take"), pd.get("under", []), parts, data, w, h, float(pd.get("alpha", 0.2)))
	# 2. 垫底块掩码
	for p in parts:
		var pd: Dictionary = p
		if pd.has("fill_of"):
			masks[String(pd["name"])] = _fill_mask(pd, masks, parts, data, w, h)

	# 每块外扩 1px：相邻部件在接缝处互相咬住一像素。简化后的边界可能向内偏零点几像素，
	# 不外扩的话像素中心会落在两边之外，渲染出来就是一条发丝暗缝
	for nm in masks.keys():
		(masks[nm] as BitMap).grow_mask(1, Rect2i(0, 0, w, h))

	# 3. 多边形化 + 输出
	var lines := ""
	var total_pts := 0
	var dbg_colors: Dictionary = {}
	var ci := 0
	for p in parts:
		var pd: Dictionary = p
		var nm := String(pd["name"])
		lines += "\t\t\t# %s\n" % nm
		if pd.has("poly"):
			lines += _emit(_poly(pd, "poly"), pd, "poly")
			total_pts += _poly(pd, "poly").size()
			continue
		var polys := _polys(masks[nm] as BitMap, w, h)
		var kept := 0
		for pg in polys:
			if _area_abs(pg) < MIN_AREA:
				continue
			lines += _emit(pg, pd, "poly")
			total_pts += pg.size()
			kept += 1
		var np := 0
		for pg in polys:
			np += pg.size()
		print("[RIGCUT] %s/%s polys=%d pts=%d" % [key, nm, kept, np])
		dbg_colors[nm] = Color.from_hsv(fmod(float(ci) * 0.37, 1.0), 0.75, 1.0)
		ci += 1
	print("[RIGCUT] %s total points=%d" % [key, total_pts])

	if _debug_dir != "" and (_keys.is_empty() or _keys.has(key)):
		_debug_img(key, img, masks, dbg_colors, parts)

	var s := "\t\"%s\": {\n" % key
	s += "\t\t\"image\": \"%s\",\n" % String(spec["image"])
	s += "\t\t\"ref_h\": %.1f,\n" % float(spec.get("ref_h", 512))
	s += "\t\t\"feet\": %s,\n" % _v(spec["feet"])
	s += "\t\t\"bones\": [\n"
	for bd in spec["bones"]:
		var b: Dictionary = bd
		s += "\t\t\t{\"name\": \"%s\", \"parent\": \"%s\", \"at\": %s},\n" % [String(b["name"]), String(b.get("parent", "")), _v(b["at"])]
	s += "\t\t],\n"
	s += "\t\t\"parts\": [\n"
	s += lines
	s += "\t\t],\n\t},\n"
	return s


func _emit(pg: PackedVector2Array, pd: Dictionary, src_key: String) -> String:
	var s := "\t\t\t{\"bone\": \"%s\", \"z\": %d" % [String(pd["bone"]), int(pd["z"])]
	if pd.has("color"):
		s += ", \"color\": Color(\"%s\")" % (pd["color"] as Color).to_html(false)
	if pd.has("uv_off"):
		s += ", \"uv_off\": %s" % _v(pd["uv_off"])
	elif pd.has("uv_mirror_x"):
		s += ", \"uv_mirror_x\": %.1f" % float(pd["uv_mirror_x"])
	elif pd.has("uv_rect"):
		s += ", \"uv\": [%s]" % _fmt_uv(pg, pd["uv_rect"])
	s += ", \"poly\": [%s]},\n" % _fmt_poly(pg)
	return s


func _fmt_poly(pg: PackedVector2Array) -> String:
	var out := ""
	for i in pg.size():
		if i > 0 and i % 4 == 0:
			out += "\n\t\t\t\t"
		out += _v(pg[i]) + ", "
	return out.trim_suffix(", ")


func _fmt_uv(pg: PackedVector2Array, rect: Rect2) -> String:
	# 把多边形包围盒拉伸映射到原图上的一个矩形（给"凭空补出来的"部件采样干净纹理）
	var bb := _bbox(pg, 100000, 100000)
	var sx: float = rect.size.x / maxf(1.0, float(bb.size.x))
	var sy: float = rect.size.y / maxf(1.0, float(bb.size.y))
	var out := ""
	for i in pg.size():
		if i > 0 and i % 4 == 0:
			out += "\n\t\t\t\t"
		var p := Vector2(rect.position.x + (pg[i].x - float(bb.position.x)) * sx, rect.position.y + (pg[i].y - float(bb.position.y)) * sy)
		out += _v(p) + ", "
	return out.trim_suffix(", ")


func _v(p: Vector2) -> String:
	var x := snappedf(p.x, 0.1)
	var y := snappedf(p.y, 0.1)
	return "Vector2(%s, %s)" % [_n(x), _n(y)]


func _n(f: float) -> String:
	if absf(f - roundf(f)) < 0.05:
		return str(int(roundf(f)))
	return ("%.1f" % f)


# ------------------------------------------------------------------ 掩码
func _poly(pd: Dictionary, k: String) -> PackedVector2Array:
	return PackedVector2Array(pd[k])


func _find(parts: Array, nm: String) -> Dictionary:
	for p in parts:
		if String(p["name"]) == nm:
			return p
	printerr("[RIGCUT] unknown part in under/host: ", nm)
	return {}


## 某部件"从别人手里拿走"的范围：cut > take > poly（手写部件）
func _cut_poly(parts: Array, nm: String) -> PackedVector2Array:
	var cp := _find(parts, nm)
	for k in ["cut", "take", "poly"]:
		if cp.has(k):
			return _poly(cp, k)
	return PackedVector2Array()


## 多边形在某一行像素上的填充区间（偶奇规则），返回 [[x0, x1), ...]
func _spans(poly: PackedVector2Array, y: int) -> Array:
	var yc := float(y) + 0.5
	var xs: Array = []
	var n := poly.size()
	for i in n:
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % n]
		if (a.y <= yc and b.y > yc) or (b.y <= yc and a.y > yc):
			xs.append(a.x + (yc - a.y) * (b.x - a.x) / (b.y - a.y))
	if xs.size() < 2:
		return []
	xs.sort()
	var out: Array = []
	var i := 0
	while i + 1 < xs.size():
		out.append([int(ceil(xs[i] - 0.5)), int(ceil(xs[i + 1] - 0.5))])
		i += 2
	return out


## a − b（区间集）
func _sub(a: Array, b: Array) -> Array:
	var out: Array = []
	for s in a:
		var pieces: Array = [[s[0], s[1]]]
		for c in b:
			var nxt: Array = []
			for q in pieces:
				if c[1] <= q[0] or c[0] >= q[1]:
					nxt.append(q)
					continue
				if c[0] > q[0]:
					nxt.append([q[0], c[0]])
				if c[1] < q[1]:
					nxt.append([c[1], q[1]])
			pieces = nxt
		out.append_array(pieces)
	return out


func _bbox(poly: PackedVector2Array, w: int, h: int) -> Rect2i:
	var x0 := w
	var y0 := h
	var x1 := 0
	var y1 := 0
	for p in poly:
		x0 = mini(x0, int(floor(p.x)))
		y0 = mini(y0, int(floor(p.y)))
		x1 = maxi(x1, int(ceil(p.x)))
		y1 = maxi(y1, int(ceil(p.y)))
	return Rect2i(maxi(0, x0), maxi(0, y0), mini(w, x1) - maxi(0, x0), mini(h, y1) - maxi(0, y0))


func _alpha_at(data: PackedByteArray, w: int, x: int, y: int) -> int:
	return data[(y * w + x) * 4 + 3]


func _mask(take: PackedVector2Array, under: Array, parts: Array, data: PackedByteArray, w: int, h: int, thr: float) -> BitMap:
	var m := BitMap.new()
	m.create(Vector2i(w, h))
	var cuts: Array = []
	for un in under:
		cuts.append(_cut_poly(parts, String(un)))
	var lim := int(thr * 255.0)
	var bb := _bbox(take, w, h)
	for y in range(bb.position.y, bb.position.y + bb.size.y):
		var spans := _spans(take, y)
		if spans.is_empty():
			continue
		for c in cuts:
			spans = _sub(spans, _spans(c, y))
		for s in spans:
			for x in range(maxi(bb.position.x, s[0]), mini(bb.position.x + bb.size.x, s[1])):
				if _alpha_at(data, w, x, y) > lim:
					m.set_bit(x, y, true)
	return m


## 垫底块 = (上面那块的形状 外扩 margin) ∩ 宿主区域 ∩ 不透明，再挖掉宿主之上其它部件
func _fill_mask(pd: Dictionary, masks: Dictionary, parts: Array, data: PackedByteArray, w: int, h: int) -> BitMap:
	var top := _find(parts, String(pd["fill_of"]))
	var host := _find(parts, String(pd["host"]))
	var m: BitMap = (masks[String(pd["fill_of"])] as BitMap).duplicate()
	m.grow_mask(int(pd.get("margin", 4)), Rect2i(0, 0, w, h))
	var lim := int(float(host.get("alpha", 0.2)) * 255.0)
	var cuts: Array = []
	for q in parts:
		var qd: Dictionary = q
		if qd.has("poly") or qd.has("fill_of") or not qd.has("take"):
			continue
		if String(qd["name"]) == String(pd["fill_of"]) or String(qd["name"]) == String(pd["host"]):
			continue
		if float(qd["z"]) <= float(host["z"]):
			continue
		cuts.append(_cut_poly(parts, String(qd["name"])))
	var take := _poly(host, "take")
	var bb := _bbox(take, w, h)
	var out := BitMap.new()
	out.create(Vector2i(w, h))
	for y in range(bb.position.y, bb.position.y + bb.size.y):
		var spans := _spans(take, y)
		if spans.is_empty():
			continue
		for c in cuts:
			spans = _sub(spans, _spans(c, y))
		for s in spans:
			for x in range(maxi(bb.position.x, s[0]), mini(bb.position.x + bb.size.x, s[1])):
				if m.get_bit(x, y) and _alpha_at(data, w, x, y) > lim:
					out.set_bit(x, y, true)
	# 采样自检：uv 偏移落进透明像素的比例
	var bad := 0
	var n := 0
	if pd.has("uv_off"):
		var off: Vector2 = pd["uv_off"]
		for y in range(bb.position.y, bb.position.y + bb.size.y):
			for x in range(bb.position.x, bb.position.x + bb.size.x):
				if not out.get_bit(x, y):
					continue
				n += 1
				var sx := int(x + off.x)
				var sy := int(y + off.y)
				if sx < 0 or sy < 0 or sx >= w or sy >= h or _alpha_at(data, w, sx, sy) < 200:
					bad += 1
		if n > 0:
			print("[RIGCUT]   filler %s samples=%d transparent=%d (%.0f%%)" % [String(pd["name"]), n, bad, 100.0 * float(bad) / float(n)])
	return out


# ------------------------------------------------------------------ 多边形化
func _area_abs(pg: PackedVector2Array) -> float:
	if pg.size() < 3:
		return 0.0
	var a := 0.0
	for i in pg.size():
		var p: Vector2 = pg[i]
		var q: Vector2 = pg[(i + 1) % pg.size()]
		a += p.x * q.y - q.x * p.y
	return absf(a) * 0.5


## 掩码 → 多边形列表：最大的那块为主体，其余作为独立碎块保留
## （引擎只返回外轮廓；被围住的"洞"交给纹理自身的透明去处理）
func _polys(m: BitMap, w: int, h: int) -> Array:
	var raw: Array = m.opaque_to_polygons(Rect2i(0, 0, w, h), EPS)
	if raw.is_empty():
		return []
	var items: Array = []
	for pg in raw:
		if _area_abs(PackedVector2Array(pg)) < MIN_AREA:
			continue
		var cp := _clean(PackedVector2Array(pg))
		if _area_abs(cp) >= MIN_AREA:
			items.append(cp)
	items.sort_custom(func(a: PackedVector2Array, b: PackedVector2Array) -> bool: return _area_abs(a) > _area_abs(b))
	return items


## marching-squares 的输出带相邻 1px 的重复点和共线点，Godot 的三角化器碰到会静默失败
## （Polygon2D 直接不画）。去重 + 去共线，再验一次三角化；不行就加大力度重试。
func _clean(pg: PackedVector2Array) -> PackedVector2Array:
	var tries := [[1.5, 0.5], [3.0, 2.0], [5.0, 8.0]]
	for t in tries:
		var out := _dedupe(pg, float(t[0]), float(t[1]))
		if _tri_ok(out):
			return out
	printerr("[RIGCUT]   polygon still fails to triangulate after cleaning: ", pg)
	return _dedupe(pg, 3.0, 2.0)


func _dedupe(pg: PackedVector2Array, min_dist: float, min_turn: float) -> PackedVector2Array:
	var pts: Array = []
	for p in pg:
		if pts.is_empty() or (pts[pts.size() - 1] as Vector2).distance_to(p) >= min_dist:
			pts.append(p)
	while pts.size() > 2 and (pts[0] as Vector2).distance_to(pts[pts.size() - 1]) < min_dist:
		pts.pop_back()
	var out := PackedVector2Array()
	var n := pts.size()
	for i in n:
		var a: Vector2 = pts[(i - 1 + n) % n]
		var b: Vector2 = pts[i]
		var c: Vector2 = pts[(i + 1) % n]
		if absf((b - a).cross(c - b)) >= min_turn:
			out.append(b)
	return out


func _tri_ok(pg: PackedVector2Array) -> bool:
	if pg.size() < 3:
		return false
	var idx := Geometry2D.triangulate_polygon(pg)
	if idx.is_empty():
		return false
	var tri := 0.0
	var i := 0
	while i + 2 < idx.size():
		tri += _area_abs(PackedVector2Array([pg[idx[i]], pg[idx[i + 1]], pg[idx[i + 2]]]))
		i += 3
	return absf(tri - _area_abs(pg)) <= maxf(4.0, _area_abs(pg) * 0.02)


## 自检：环状掩码能否得到带洞多边形；单个像素的多边形顶点落在哪
func _selftest() -> void:
	var m := BitMap.new()
	m.create(Vector2i(24, 24))
	for y in range(4, 20):
		for x in range(4, 20):
			if x >= 9 and x <= 14 and y >= 9 and y <= 14:
				continue
			m.set_bit(x, y, true)
	var raw: Array = m.opaque_to_polygons(Rect2i(0, 0, 24, 24), EPS)
	print("[SELFTEST] ring raw polys=", raw.size())
	for pg in raw:
		print("  cw=%s area=%.1f first=%s" % [str(Geometry2D.is_polygon_clockwise(pg)), _area_abs(pg), str(pg[0])])
	var one := BitMap.new()
	one.create(Vector2i(8, 8))
	one.set_bit(3, 3, true)
	var r2: Array = one.opaque_to_polygons(Rect2i(0, 0, 8, 8), EPS)
	print("[SELFTEST] single pixel poly=", r2)
	for pg in r2:
		print("  cw=%s" % str(Geometry2D.is_polygon_clockwise(pg)))
	if raw.size() >= 2:
		var a: PackedVector2Array = raw[0]
		var b: PackedVector2Array = raw[1]
	quit()


# ------------------------------------------------------------------ 调试图
## 两张：<key>_own.png 归属图（每个不透明像素涂上"最上层那块部件"的颜色，部件序号 × 0.37 转色相）
##      <key>_fill.png 垫底图（压暗原图上只画垫底块）
func _debug_img(key: String, img: Image, masks: Dictionary, colors: Dictionary, parts: Array) -> void:
	DirAccess.make_dir_recursive_absolute(_debug_dir)
	var w := img.get_width()
	var h := img.get_height()
	var own: Image = img.duplicate()
	own.convert(Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			own.set_pixel(x, y, Color(0.16, 0.16, 0.17, 1.0).lerp(Color(c.r, c.g, c.b, 1.0), c.a * 0.3))
	# 按 z 从低到高覆盖
	var order: Array = []
	for p in parts:
		var pd: Dictionary = p
		if masks.has(String(pd["name"])):
			order.append(pd)
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["z"]) < float(b["z"]))
	for pd in order:
		var m: BitMap = masks[String(pd["name"])]
		var col: Color = colors.get(String(pd["name"]), Color(1, 1, 1))
		for y in h:
			for x in w:
				if m.get_bit(x, y):
					var bg := own.get_pixel(x, y)
					own.set_pixel(x, y, bg.lerp(col, 0.72))
	own.save_png("%s/%s_own.png" % [_debug_dir, key])
	var fill: Image = img.duplicate()
	fill.convert(Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			c.a *= 0.45
			if c.a > 0.0:
				fill.set_pixel(x, y, Color(0.16, 0.16, 0.17, 1.0).lerp(Color(c.r, c.g, c.b, 1.0), c.a))
	for pd in order:
		if not pd.has("fill_of"):
			continue
		var m: BitMap = masks[String(pd["name"])]
		var col: Color = colors.get(String(pd["name"]), Color(1, 1, 1))
		for y in h:
			for x in w:
				if m.get_bit(x, y):
					fill.set_pixel(x, y, col)
	fill.save_png("%s/%s_fill.png" % [_debug_dir, key])
	var legend := ""
	for i in parts.size():
		legend += "%d=%s(z%s) " % [i, String(parts[i]["name"]), str(parts[i]["z"])]
	print("[RIGCUT] legend: ", legend)


# ------------------------------------------------------------------ 写回
func _write_rigs(block: String) -> void:
	var f := FileAccess.open(RIGS_PATH, FileAccess.READ)
	if f == null:
		printerr("[RIGCUT] cannot read ", RIGS_PATH)
		return
	var src := f.get_as_text()
	f.close()
	var bi := src.find(BEGIN_MARK)
	var ei := src.find(END_MARK)
	if bi < 0 or ei < 0 or ei < bi:
		printerr("[RIGCUT] markers not found in ", RIGS_PATH)
		return
	var head := src.substr(0, bi + BEGIN_MARK.length())
	var tail := src.substr(ei)
	var body := "\n"
	body += "\t# 由 tools/rig_cut.gd 生成（源：tools/rig_regions.gd）。坐标已裁到不透明像素。\n"
	body += block
	var w := FileAccess.open(RIGS_PATH, FileAccess.WRITE)
	if w == null:
		printerr("[RIGCUT] cannot write ", RIGS_PATH)
		return
	w.store_string(head + body + tail)
	w.close()
	print("[RIGCUT] wrote ", RIGS_PATH)
