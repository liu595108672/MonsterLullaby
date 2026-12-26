extends Node

## 武器 / 特效实拍台：加载真实战斗（强制装备指定武器），按固定间隔抓玩家周围的画面拼成帧条。
## 必须带窗口跑（不能 --headless，frame_post_draw 会永挂）。
## 用法：Godot --path . res://tools/fx_bench.tscn --autoplay --godmode --nolevelup --hero=knight --weapons=meteor,beam --wlv=1
##        --wait=2.5 --frames=30 --gap=0.05 --speed=0.5 --crop=230 --zoom=1 --cols=6 --out=/tmp/fx_bench
##   --wait    开拍前先让怪聚过来的秒数（游戏时间）
##   --frames  抓多少帧；--gap  相邻两帧的真实时间间隔（秒，不受 time_scale 影响）
##   --speed   传给 game 的 Engine.time_scale（<1 即慢放，配合 --gap 抓快速特效的中间帧）
##   --crop    以玩家为中心的正方形半边长（像素）；--zoom 帧条放大倍数（最近邻）
##   --every   隔几帧取一格（帧太多时抽稀）
##   --useactive=id  槽 1 换成这个主动技能并在开拍瞬间释放（如 --useactive=storm）；--lvfx 开拍瞬间放升级特效
##   --carddump       只打印全部武器的卡面文案（数值项显示验收）然后退出
##   开拍瞬间会把所有武器的冷却清零——头几帧必定出手，不用掐冷却时间
## 输出：<out>/sheet_<tag>.png 帧条；--frames 之外另存逐帧需加 --raw。tag = hero_武器列表_等级

var _wait := 2.5
var _frames := 30
var _gap := 0.05
var _crop := 230
var _zoom := 1
var _cols := 6
var _every := 1
var _out := "/tmp/fx_bench"
var _tag := ""
var _active := ""      # --useactive=id：把槽 1 换成这个主动技能，开拍瞬间释放
var _lvfx := false     # --lvfx：开拍瞬间在玩家脚下放一次升级特效


var _t0 := 0


func _process(_delta: float) -> void:
	# 兜底：脚本出错中断了录制流程时，别让窗口永远挂着
	if _t0 > 0 and Time.get_ticks_msec() - _t0 > 90000:
		print("[FXBENCH] timeout, quit")
		get_tree().quit()


func _ready() -> void:
	_t0 = Time.get_ticks_msec()
	for a in OS.get_cmdline_args():
		if a.begins_with("--wait="):
			_wait = float(a.split("=")[1])
		elif a.begins_with("--frames="):
			_frames = maxi(1, int(a.split("=")[1]))
		elif a.begins_with("--gap="):
			_gap = maxf(0.0, float(a.split("=")[1]))
		elif a.begins_with("--crop="):
			_crop = maxi(60, int(a.split("=")[1]))
		elif a.begins_with("--zoom="):
			_zoom = maxi(1, int(a.split("=")[1]))
		elif a.begins_with("--cols="):
			_cols = maxi(1, int(a.split("=")[1]))
		elif a.begins_with("--every="):
			_every = maxi(1, int(a.split("=")[1]))
		elif a.begins_with("--out="):
			_out = a.split("=")[1]
		elif a.begins_with("--tag="):
			_tag = a.split("=")[1]
		elif a.begins_with("--useactive="):
			_active = a.split("=")[1]
		elif a == "--lvfx":
			_lvfx = true
		elif a == "--carddump":
			# 只打印全部武器 / 被动的卡面文案就退出（验收数值项显示）
			var packed0: PackedScene = load("res://scenes/game.tscn")
			var w0: Node = packed0.instantiate()
			for wid in GameContent.WEAPONS.keys():
				var id := String(wid)
				print("[CARD] %s Lv1: %s || Lv5: %s || 1→2: %s || 4→5: %s" % [id, w0.call("_weapon_detail", id, 1), w0.call("_weapon_detail", id, 5),
					w0.call("_weapon_diff", id, 1, 2), w0.call("_weapon_diff", id, 4, 5)])
			w0.free()
			get_tree().quit()
			return
	DirAccess.make_dir_recursive_absolute(_out)
	if _active != "":
		GameData.active_picks = [_active]   # 只改内存，不写存档
	var packed: PackedScene = load("res://scenes/game.tscn")
	var inst: Node = packed.instantiate()
	add_child(inst)
	await get_tree().create_timer(_wait, true).timeout
	var player: Node2D = inst.get("player") as Node2D
	if player == null:
		print("[FXBENCH] no player")
		get_tree().quit()
		return
	if _tag == "":
		var ids: Array = player.get("weapon_order")
		var names: Array = []
		for id in ids:
			names.append(String(id))
		var wl: int = 0
		if not ids.is_empty():
			var first: Weapon = (player.get("weapons") as Dictionary).get(ids[0])
			if first != null:
				wl = first.level
		_tag = "%s_%s_lv%d" % [String(inst.get("hero_id")), "_".join(names), maxi(1, wl)]

	if _lvfx:
		inst.call("spawn_levelup_fx")
	if _active != "":
		inst.set("active_cd", 0.0)
		inst.call("use_active", 0)
	# 开拍瞬间把所有武器的冷却清零：保证头几帧就能看到出手（目标型武器得等附近有怪）
	var wdict: Dictionary = player.get("weapons")
	for k in wdict.keys():
		var w: Weapon = wdict[k]
		if w != null and is_instance_valid(w):
			w.timer = 0.03

	var raw: Array = []
	for i in _frames:
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var sp: Vector2 = player.get_global_transform_with_canvas().origin
		var r := Rect2i(int(sp.x) - _crop, int(sp.y) - _crop, _crop * 2, _crop * 2)
		r = r.intersection(Rect2i(Vector2i.ZERO, img.get_size()))
		raw.append(img.get_region(r))
		if i < _frames - 1:
			await get_tree().create_timer(_gap, true, false, true).timeout

	var side := _crop * 2
	var picked: Array = []
	for i in raw.size():
		if i % _every == 0:
			picked.append(raw[i])
	var cols := mini(picked.size(), _cols)
	var rows := int(ceil(float(picked.size()) / float(cols)))
	var sheet := Image.create((side * _zoom + 4) * cols, (side * _zoom + 4) * rows, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.09, 0.09, 0.09, 1.0))
	for i in picked.size():
		var fr: Image = picked[i]
		if _zoom != 1:
			fr.resize(side * _zoom, side * _zoom, Image.INTERPOLATE_NEAREST)
		sheet.blit_rect(fr, Rect2i(0, 0, side * _zoom, side * _zoom), Vector2i((side * _zoom + 4) * (i % cols), (side * _zoom + 4) * (i / cols)))
	sheet.save_png("%s/sheet_%s.png" % [_out, _tag])
	print("[FXBENCH] %s frames=%d gap=%.3f crop=%d kills=%d -> sheet_%s.png" % [_tag, _frames, _gap, _crop, int(inst.get("kills")), _tag])
	get_tree().quit()
