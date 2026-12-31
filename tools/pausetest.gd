extends Node

## 暂停/三选一冻结回归测试：树 paused 时英雄、武器、弹道、特效、掉落、敌人必须全部静止。
## 背景：world 根是 PROCESS_MODE_ALWAYS（暂停键/选卡界面要响应），战斗实体若不显式 PAUSABLE
## 就会继承"暂停免疫"——症状是暂停时敌人停了、英雄还能跑还能打、宝石照捡。
## 用法：godot --headless --path . res://tools/pausetest.tscn --godmode --hero=ranger --nolevelup --fixed-fps 60
## 不带 --autoplay：英雄站桩，游侠匕首自动出手，等怪靠近后逐项断言。--nolevelup 防中途弹选卡 UI。

var _world: Node = null
var _fails := 0
var _t0 := 0


func _process(_delta: float) -> void:
	# 兜底：流程卡死（比如 paused 下 physics_frame 不再发出）别让进程挂着
	if _t0 > 0 and Time.get_ticks_msec() - _t0 > 90000:
		print("[PAUSETEST] timeout, quit")
		get_tree().quit(1)


func _ready() -> void:
	_t0 = Time.get_ticks_msec()
	var packed: PackedScene = load("res://scenes/game.tscn")
	_world = packed.instantiate()
	add_child(_world)
	# 等怪围上来、匕首在飞、地上有掉落
	for i in 9:
		await get_tree().physics_frame
	await get_tree().create_timer(9.0, true).timeout
	await _test_freeze("pause")     # 真暂停：toggle_pause(true)（state=paused + 树 paused）
	await _test_freeze("levelup")   # 三选一：state=levelup + 树 paused（_open_levelup 的冻结条件）
	if _fails == 0:
		print("[PAUSETEST] pass")
	else:
		print("[PAUSETEST] failed=%d" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)


func _snapshot() -> Dictionary:
	var snap := {"player": (_world.player as Node2D).position, "enemies": [], "fx": {}, "pickups": {}, "wtimer": -1.0}
	for e in _world.enemies:
		if is_instance_valid(e):
			snap["enemies"].append(e.position)
	for c in _world.fx_root.get_children():
		if is_instance_valid(c):
			snap["fx"][c.get_instance_id()] = c.position
	for p in _world.pickups:
		if is_instance_valid(p):
			snap["pickups"][p.get_instance_id()] = p.position
	var wdict: Dictionary = _world.player.get("weapons")
	for k in wdict.keys():
		snap["wtimer"] = (wdict[k] as Weapon).timer
		break
	return snap


func _fail(msg: String) -> void:
	_fails += 1
	print("[PAUSETEST] FAIL: %s" % msg)


func _test_freeze(tag: String) -> void:
	if _world.state != "playing" or get_tree().paused:
		_fail("%s: 进入前状态不对 state=%s paused=%s" % [tag, _world.state, str(get_tree().paused)])
		return
	var before := _snapshot()
	if tag == "pause":
		_world.toggle_pause(true)
	else:
		# 与 _open_levelup 的冻结条件一致：state=levelup + 树暂停（不弹真实 UI）
		_world.state = "levelup"
		get_tree().paused = true
	for i in 30:
		await get_tree().physics_frame
	var after := _snapshot()
	if tag == "pause":
		_world.toggle_pause(false)
	else:
		_world.state = "playing"
		get_tree().paused = false
	if after["player"] != before["player"]:
		_fail("%s: 英雄动了 %s -> %s" % [tag, str(before["player"]), str(after["player"])])
	if (after["enemies"] as Array) != (before["enemies"] as Array):
		_fail("%s: 敌人动了（%d 只）" % [tag, (before["enemies"] as Array).size()])
	# 弹道/特效与掉落按实例 id 配对：暂停瞬间排进 queue_free 的节点会被延迟删除（容忍），
	# 但存活者位置必须纹丝不动，且冻结期间绝不允许新增节点
	for coll in ["fx", "pickups"]:
		var b: Dictionary = before[coll]
		var a: Dictionary = after[coll]
		var moved := 0
		for id in b.keys():
			if a.has(id) and a[id] != b[id]:
				moved += 1
		if moved > 0:
			_fail("%s: %s 有 %d 个存活节点动了" % [tag, coll, moved])
		for id in a.keys():
			if not b.has(id):
				_fail("%s: 冻结期间新增了 %s 节点" % [tag, coll])
				break
	if absf(float(after["wtimer"]) - float(before["wtimer"])) > 0.0001:
		_fail("%s: 武器计时器在走 %.3f -> %.3f" % [tag, float(before["wtimer"]), float(after["wtimer"])])
	if get_tree().paused:
		_fail("%s: 结束后树仍是 paused" % tag)
