extends Node

## 临时规则自测：节点数量、环号与父链深度一致、整盘可点亮、meta 汇总。

func _ready() -> void:
	var lines: Array = []
	for path in GameContent.tree_paths():
		var c := {}
		for n in GameContent.tree_nodes(path):
			var k := int(n["ring"])
			c[k] = int(c.get(k, 0)) + 1
		lines.append("%s nodes=%d rings=%s" % [path, GameContent.tree_nodes(path).size(), str(c)])
		for n in GameContent.tree_nodes(path):
			var id := str(n["id"])
			var d := GameContent.tree_depth(path, id)
			if d != int(n["ring"]) + 1:
				lines.append("  RING MISMATCH %s ring=%d depth=%d" % [id, int(n["ring"]), d])
			for ch in GameContent.tree_children(path, id):
				if str(GameContent.tree_node(ch)["ring"]) == str(n["ring"]):
					lines.append("  SAME RING CHILD %s -> %s" % [id, ch])
	# 父未亮时子节点必须拦住
	GameData.tree_unlocked.clear()
	var guard := GameData.node_check("holy_doom")
	lines.append("guard(holy_doom, parent off)=%s" % guard)
	for path in GameContent.tree_paths():
		GameData.gold = 999999
		var nodes: Array = GameContent.tree_nodes(path).duplicate()
		nodes.sort_custom(func(a, b): return int(a["ring"]) < int(b["ring"]))
		var failed := 0
		for n in nodes:
			if not GameData.unlock_node(str(n["id"])):
				failed += 1
				lines.append("  UNLOCK FAIL %s (%s)" % [str(n["id"]), GameData.node_check(str(n["id"]))])
		lines.append("%s unlocked=%d/20 failed=%d" % [path, GameData.path_unlocked_count(path), failed])
	lines.append("meta_bonus=%s" % str(GameData.meta_bonus()))
	# 单派成本
	for path in GameContent.tree_paths():
		var sum := 0
		for n in GameContent.tree_nodes(path):
			sum += int(n["cost"])
		lines.append("%s total_cost=%d" % [path, sum])
	for l in lines:
		print("[TEST] " + l)
	print("[TEST] done")
	get_tree().quit()
