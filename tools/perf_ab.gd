extends Node

## 逐类冻结 A/B 台：加载真实战斗（带游戏侧命令行参数：--autoplay --godmode --nolevelup --endless --startwave=N），
## 等战斗进入稳态后按阶段把某一类节点的 _process 关掉，对比平均每帧墙钟耗时，定位 CPU 大头在哪类节点。
## 用法：Godot --headless --path . res://tools/perf_ab.tscn --autoplay --godmode --nolevelup --endless --startwave=300 --prof --simsec=99999 --fixed-fps 60
##   --warm=秒   稳态前的游戏时间（默认 40）；--frames=每阶段采多少帧（默认 240）
## 阶段：baseline → -pickup → -fx（弹道以外特效）→ -proj → -all（fx_root 全冻结）
## 注意：冻结会改变战斗节奏（弹道冻结=不再命中/暴击），结论看相对量而非绝对量。

var _warm := 40.0
var _frames := 240
var _world: Node = null
var _phase := -1
var _n := 0
var _last := 0
var _acc := 0.0
var _t0 := 0

const PHASES := ["baseline", "-pickup", "-fx", "-proj", "-all"]


func _ready() -> void:
	_t0 = Time.get_ticks_msec()
	for a in OS.get_cmdline_args():
		if a.begins_with("--warm="):
			_warm = float(a.split("=")[1])
		elif a.begins_with("--frames="):
			_frames = maxi(60, int(a.split("=")[1]))
	var packed: PackedScene = load("res://scenes/game.tscn")
	_world = packed.instantiate()
	add_child(_world)
	await get_tree().create_timer(_warm, true).timeout
	_phase = 0
	_n = 0
	_last = 0
	print("[AB] warm done, enemies=%d" % _world.enemies.size())


func _process(_delta: float) -> void:
	# 兜底：流程卡死别让进程挂着
	if _t0 > 0 and Time.get_ticks_msec() - _t0 > 300000:
		print("[AB] timeout, quit")
		get_tree().quit()
		return
	if _phase < 0:
		return
	var now := Time.get_ticks_usec()
	if _last > 0:
		_acc += float(now - _last) / 1000.0
	_last = now
	_n += 1
	if _n < _frames:
		return
	var avg := _acc / float(_n)
	print("[AB] %-9s avg=%.2fms  enemies=%d proj=%d fx=%d pickups=%d" % [
		PHASES[_phase], avg, _world.enemies.size(), _world._count_projectiles(),
		_world.fx_root.get_child_count(), _world.pickups.size()])
	_phase += 1
	_apply_phase()
	if _phase >= PHASES.size():
		print("[AB] done")
		get_tree().quit()
		return
	_n = 0
	_acc = 0.0
	_last = 0


func _apply_phase() -> void:
	if _world == null or not is_instance_valid(_world):
		return
	# 每个阶段在上一阶段基础上叠加冻结（递进归因），baseline 不动任何节点
	match PHASES[_phase]:
		"-pickup":
			for p in _world.pickups:
				if is_instance_valid(p):
					p.set_process(false)
		"-fx":
			for c in _world.fx_root.get_children():
				if is_instance_valid(c) and not (c is Projectile):
					c.set_process(false)
		"-proj":
			for c in _world.fx_root.get_children():
				if is_instance_valid(c) and (c is Projectile):
					c.set_process(false)
		"-all":
			for c in _world.fx_root.get_children():
				if is_instance_valid(c):
					c.set_process(false)
