extends Node2D

## 骨骼纸偶动作录制：按真实时间步进 tick、逐帧截图，输出帧条图（一张图看连续姿态）+ 逐帧 PNG（拼成 mp4 看动态）。
## 必须带窗口跑（不能 --headless，frame_post_draw 会永挂）。
## 用法：Godot --path . res://tools/rig_motion.tscn --keys=mage,ranger,sister --mode=walk
##   --mode=idle|walk|attack      attack 在第 0.3 秒出手，之后每 0.9 秒再出一次
##   --kind=boomerang             attack 用的武器动作（默认各职业的起手武器）
##   --moving=1                   attack 模式下边走边出
##   --ratio=0.9                  速度比（移速 / 220），决定步频与幅度
##   --fps=30 --slow=1            录制帧率与慢放倍数（slow=4 即 1/4 速度）
##   --seconds=1.6 --body=190     时长、角色身高像素（游戏内是 92）
##   --zoom=2                     帧条 / 逐帧图的放大倍数（最近邻）
##   --view=full|lower|upper|legs 帧条取景：全身 / 下半身 / 上半身（手、武器）/ 只看腿脚
##   --cols=10 --every=1          帧条每行格数、隔几帧取一格
##   --at=0.3                     attack 模式第一次出手的时刻（秒）；配合 --slow 做慢动作逐帧看
##   --frames                     额外保存逐帧 PNG（默认只出帧条；attack 模式总是保存）
##   --out=/tmp/rig_motion        输出目录：sheet_<key>_<mode>.png 帧条，<key>_<mode>_%04d.png 逐帧

const DEFAULT_KIND := {"knight": "melee_arc", "mage": "projectile", "ranger": "boomerang", "sister": "orbit", "dancer": "chain"}
const ATTACK_AT := 0.3
const ATTACK_EVERY := 0.9

var _keys: Array = []
var _mode := "walk"
var _kind := ""
var _moving := false
var _ratio := 0.9
var _fps := 30
var _slow := 1
var _seconds := 1.6
var _body := 190.0
var _zoom := 2
var _view := "full"
var _cols := 10
var _every := 1
var _at := ATTACK_AT
## 取景框（单位 = 身高，原点在脚底）：x0, y0, x1, y1
const VIEWS := {
	"full": Vector4(-1.3, -1.35, 1.3, 0.1),
	"lower": Vector4(-0.8, -0.62, 0.8, 0.1),
	"legs": Vector4(-0.55, -0.5, 0.55, 0.1),
	"upper": Vector4(-0.75, -1.35, 1.0, -0.3),
}
var _out := "/tmp/rig_motion"
var _frames := false        # 是否额外保存逐帧 PNG（拼 mp4 用）


func _ready() -> void:
	for a in OS.get_cmdline_args():
		if a.begins_with("--keys="):
			for k in a.split("=")[1].split(","):
				_keys.append(String(k))
		elif a.begins_with("--mode="):
			_mode = a.split("=")[1]
		elif a.begins_with("--kind="):
			_kind = a.split("=")[1]
		elif a.begins_with("--moving="):
			_moving = a.split("=")[1] == "1"
		elif a.begins_with("--ratio="):
			_ratio = float(a.split("=")[1])
		elif a.begins_with("--fps="):
			_fps = int(a.split("=")[1])
		elif a.begins_with("--slow="):
			_slow = float(a.split("=")[1])
		elif a.begins_with("--seconds="):
			_seconds = float(a.split("=")[1])
		elif a.begins_with("--body="):
			_body = float(a.split("=")[1])
		elif a.begins_with("--zoom="):
			_zoom = int(a.split("=")[1])
		elif a.begins_with("--out="):
			_out = a.split("=")[1]
		elif a == "--frames":
			_frames = true
		elif a.begins_with("--view="):
			_view = a.split("=")[1]
		elif a.begins_with("--cols="):
			_cols = int(a.split("=")[1])
		elif a.begins_with("--every="):
			_every = maxi(1, int(a.split("=")[1]))
		elif a.begins_with("--at="):
			_at = float(a.split("=")[1])
	if _keys.is_empty():
		_keys = ["knight", "dancer", "mage", "ranger", "sister"]
	DirAccess.make_dir_recursive_absolute(_out)
	seed(20261226)
	for k in _keys:
		await _record(String(k))
	get_tree().quit()


func _record(key: String) -> void:
	for c in get_children():
		c.queue_free()
	await get_tree().process_frame
	var kind := _kind if _kind != "" else String(DEFAULT_KIND.get(key, "melee_arc"))
	var tag := key + "_" + _mode
	if _mode == "attack":
		tag += "_" + kind + ("_mv" if _moving else "")
	# 取景框：脚底在 (W/2, 1.3*body)，头顶上方留 0.35*body 给举剑 / 火焰
	var w := int(_body * 2.6)
	var h := int(_body * 1.45)
	var feet := Vector2(w * 0.5, _body * 1.3)
	var bg := ColorRect.new()
	bg.color = Color("1b1a19")
	bg.size = Vector2(w, h)
	add_child(bg)
	var ground := ColorRect.new()
	ground.color = Color("34302c")
	ground.position = Vector2(0, feet.y + 2.0)
	ground.size = Vector2(w, h - feet.y - 2.0)
	add_child(ground)
	var actor := SkeletonActor.new()
	add_child(actor)
	actor.home = feet
	actor.position = feet
	actor.setup(key, _body)
	# 固定相位，保证每次录制可比
	actor.clock = 0.0
	actor.walk_t = 0.0
	# --slow 只是让每帧推进的时间变小（慢放），要覆盖同样的时长就得多录帧
	var frames := int(ceil(_seconds * _fps * _slow))
	var dt := 1.0 / (float(_fps) * _slow)
	var next_at := _at
	var raw: Array = []
	for i in frames:
		var t := float(i) * dt
		if _mode == "attack" and t >= next_at:
			actor.attack(kind)
			next_at += ATTACK_EVERY
		var mv := _mode == "walk" or (_mode == "attack" and _moving)
		actor.tick(dt, mv, _ratio, 1.0)
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		raw.append(img.get_region(Rect2i(0, 0, w, h)))
	# 逐帧图（拼 mp4 用）
	if _frames:
		for i in raw.size():
			(raw[i] as Image).save_png("%s/%s_%04d.png" % [_out, tag, i])
	# 拼帧条：只截取景框，放大到看得清
	var v: Vector4 = VIEWS.get(_view, VIEWS["full"])
	var cx := int(feet.x + v.x * _body)
	var cy := int(feet.y + v.y * _body)
	var cw := int((v.z - v.x) * _body)
	var ch := int((v.w - v.y) * _body)
	var picked: Array = []
	for i in raw.size():
		if i % _every == 0:
			picked.append(raw[i])
	var cols := mini(picked.size(), _cols)
	var rows := int(ceil(float(picked.size()) / float(cols)))
	var sheet := Image.create((cw * _zoom + 4) * cols, (ch * _zoom + 4) * rows, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.09, 0.09, 0.09, 1.0))
	for i in picked.size():
		var fr: Image = (picked[i] as Image).get_region(Rect2i(cx, cy, cw, ch))
		if _zoom != 1:
			fr.resize(cw * _zoom, ch * _zoom, Image.INTERPOLATE_NEAREST)
		sheet.blit_rect(fr, Rect2i(0, 0, cw * _zoom, ch * _zoom), Vector2i((cw * _zoom + 4) * (i % cols), (ch * _zoom + 4) * (i / cols)))
	sheet.save_png("%s/sheet_%s.png" % [_out, tag])
	print("[MOTION] %s frames=%d dt=%.4f -> sheet_%s.png" % [tag, frames, dt, tag])
