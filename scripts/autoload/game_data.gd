extends Node

## 全局数据：输入映射、存档、元进度、上一局结果。

const SAVE_PATH := "user://save_data.json"
const DEBUG_BACKUP_PATH := "user://save_debug_backup.json"   # 开调试模式前的存档备份，关掉时还回去
const DEBUG_GOLD := 999999

var gold: int = 0
var meta: Dictionary = {}        # 圣坛升级 id -> 等级
var relics: Array = []           # 已买断的遗物 id
var relic_picks: Array = []      # 本局携带（上限 relic_slots）
var relic_slots: int = 1
var tree_unlocked: Array = []    # 已点亮的星盘节点 id（点亮即永久生效）
var heroes: Array = ["knight", "mage", "ranger"]   # 已解锁角色 id（无 unlock 字段的角色天生免费）
var active_picks: Array = ["aegis", "heal"]        # 本局携带的主动技能（最多 2 个，槽1=Q 槽2=E）
var actives_unlocked: Array = []                   # 已买断的强力主动技能 id（免费技能天生可用）
var best_time: float = 0.0
var runs: int = 0
var wins: int = 0
var sfx_on: bool = true
var music_on: bool = true
var sfx_volume: float = 0.8        # 0.0–1.0，暂停菜单滑条
var music_volume: float = 0.7
var shake_on: bool = true          # 屏幕震动开关
var debug_mode: bool = false       # 调试模式：魂晶与全部永久强化拉满（原存档备份，关掉即恢复）
var mode: String = "normal"        # 当前玩法："normal" 普通通关 / "endless" 无尽模式（运行时状态，不存档）
var endless_board: Array = []      # 无尽榜单：[{hero, wave, time, kills, date}]，按 time 降序，最多 ENDLESS_BOARD_MAX 条

const ENDLESS_BOARD_MAX := 10

var hero_id: String = "knight"
var map_id: String = "dungeon"
var last_result: Dictionary = {}

var is_touch := false              # 触屏设备（手机浏览器）：显示摇杆、精简键位提示
var fx_scale := 1.0                # 特效数量系数：触屏设备降档保帧率


func _ready() -> void:
	is_touch = DisplayServer.is_touchscreen_available()
	fx_scale = 0.55 if is_touch else 1.0
	_setup_input()
	load_save()
	if OS.get_cmdline_args().has("--endless"):
		mode = "endless"   # 测试/截图工具用：无头启动任意场景时也能进入无尽态


# ------------------------------------------------------------------ 输入
func _setup_input() -> void:
	_bind("move_left", [KEY_A, KEY_LEFT])
	_bind("move_right", [KEY_D, KEY_RIGHT])
	_bind("move_up", [KEY_W, KEY_UP])
	_bind("move_down", [KEY_S, KEY_DOWN])
	_bind("pause_game", [KEY_ESCAPE, KEY_P])
	_bind("pick_1", [KEY_1])
	_bind("pick_2", [KEY_2])
	_bind("pick_3", [KEY_3])
	_bind("restart", [KEY_R])
	_bind("active_1", [KEY_Q, KEY_J])
	_bind("active_2", [KEY_E, KEY_K])


func _bind(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = int(k)
		InputMap.action_add_event(action, ev)


# ------------------------------------------------------------------ 存档
func load_save() -> void:
	var cfg := ConfigFile.new()
	var err := cfg.load(SAVE_PATH)
	if err != OK:
		return
	gold = int(cfg.get_value("save", "gold", 0))
	meta = cfg.get_value("save", "meta", {})
	best_time = float(cfg.get_value("save", "best_time", 0.0))
	relics = cfg.get_value("save", "relics", [])
	relic_picks = cfg.get_value("save", "relic_picks", [])
	relic_slots = int(cfg.get_value("save", "relic_slots", 1))
	tree_unlocked = cfg.get_value("save", "tree_unlocked", [])
	heroes = cfg.get_value("save", "heroes", ["knight", "mage", "ranger"])
	active_picks = cfg.get_value("save", "active_picks", ["aegis", "heal"])
	actives_unlocked = cfg.get_value("save", "actives_unlocked", [])
	# 旧版「每局装备 3 个」的字段已废弃，读档时直接忽略
	runs = int(cfg.get_value("save", "runs", 0))
	wins = int(cfg.get_value("save", "wins", 0))
	sfx_on = bool(cfg.get_value("save", "sfx_on", true))
	music_on = bool(cfg.get_value("save", "music_on", true))
	sfx_volume = clampf(float(cfg.get_value("save", "sfx_volume", 0.8)), 0.0, 1.0)
	music_volume = clampf(float(cfg.get_value("save", "music_volume", 0.7)), 0.0, 1.0)
	shake_on = bool(cfg.get_value("save", "shake_on", true))
	debug_mode = bool(cfg.get_value("save", "debug_mode", false))
	endless_board = cfg.get_value("save", "endless_board", [])
	if typeof(meta) != TYPE_DICTIONARY:
		meta = {}
	if typeof(relics) != TYPE_ARRAY:
		relics = []
	if typeof(relic_picks) != TYPE_ARRAY:
		relic_picks = []
	if typeof(tree_unlocked) != TYPE_ARRAY:
		tree_unlocked = []
	if typeof(heroes) != TYPE_ARRAY or heroes.is_empty():
		heroes = ["knight", "mage", "ranger"]
	if typeof(active_picks) != TYPE_ARRAY:
		active_picks = ["aegis", "heal"]
	if typeof(actives_unlocked) != TYPE_ARRAY:
		actives_unlocked = []
	if typeof(endless_board) != TYPE_ARRAY:
		endless_board = []
	# 榜单条目做一次清洗：只留合法 dict，按生存时间降序、最多 10 条
	var clean_board: Array = []
	for rec in endless_board:
		if typeof(rec) == TYPE_DICTIONARY and rec.has("time"):
			clean_board.append({
				"hero": String(rec.get("hero", "knight")),
				"wave": int(rec.get("wave", 1)),
				"time": float(rec.get("time", 0.0)),
				"kills": int(rec.get("kills", 0)),
				"date": String(rec.get("date", "")),
			})
	clean_board.sort_custom(func(a, b): return float(a["time"]) > float(b["time"]))
	if clean_board.size() > ENDLESS_BOARD_MAX:
		clean_board.resize(ENDLESS_BOARD_MAX)
	endless_board = clean_board



func save_game() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("save", "gold", gold)
	cfg.set_value("save", "meta", meta)
	cfg.set_value("save", "best_time", best_time)
	cfg.set_value("save", "relics", relics)
	cfg.set_value("save", "relic_picks", relic_picks)
	cfg.set_value("save", "relic_slots", relic_slots)
	cfg.set_value("save", "tree_unlocked", tree_unlocked)
	cfg.set_value("save", "heroes", heroes)
	cfg.set_value("save", "active_picks", active_picks)
	cfg.set_value("save", "actives_unlocked", actives_unlocked)
	cfg.set_value("save", "runs", runs)
	cfg.set_value("save", "wins", wins)
	cfg.set_value("save", "sfx_on", sfx_on)
	cfg.set_value("save", "music_on", music_on)
	cfg.set_value("save", "sfx_volume", sfx_volume)
	cfg.set_value("save", "music_volume", music_volume)
	cfg.set_value("save", "shake_on", shake_on)
	cfg.set_value("save", "debug_mode", debug_mode)
	cfg.set_value("save", "endless_board", endless_board)
	cfg.save(SAVE_PATH)


# ------------------------------------------------------------------ 元进度
func meta_level(id: String) -> int:
	return int(meta.get(id, 0))


func meta_cost(id: String) -> int:
	var d: Dictionary = GameContent.META[id]
	return int(round(float(d["cost"]) + float(d["step"]) * meta_level(id)))


func can_buy(id: String) -> bool:
	return meta_level(id) < int(GameContent.META[id]["max"]) and gold >= meta_cost(id)


func buy_meta(id: String) -> bool:
	if not can_buy(id):
		return false
	gold -= meta_cost(id)
	meta[id] = meta_level(id) + 1
	save_game()
	return true


func meta_bonus() -> Dictionary:
	var b := {
		"hp": 0.0, "damage": 0.0, "cd": 0.0, "speed": 0.0, "gold": 0.0,
		"pickup": 0.0, "crit": 0.0, "revive": 0.0, "armor": 0.0, "area": 0.0, "regen": 0.0,
		"hp_mult": 0.0, "hurt": 0.0,
	}
	for id in GameContent.META.keys():
		var lv := meta_level(id)
		if lv <= 0:
			continue
		var ap: Dictionary = GameContent.META[id]["apply"]
		for k in ap.keys():
			b[k] = float(b.get(k, 0.0)) + float(ap[k]) * lv
	# 遗物：买断后按携带的生效
	for rid in relic_picks:
		if not GameContent.RELICS.has(rid):
			continue
		var ra: Dictionary = GameContent.RELICS[rid]["apply"]
		for k in ra.keys():
			b[k] = float(b.get(k, 0.0)) + float(ra[k])
	# 技能树：已点亮的节点全部生效（数值型 apply）
	for nid in tree_unlocked:
		var nd: Dictionary = GameContent.tree_node(String(nid))
		if nd.is_empty():
			continue
		var ta: Dictionary = nd.get("apply", {})
		for k in ta.keys():
			b[k] = float(b.get(k, 0.0)) + float(ta[k])
	return b


# ------------------------------------------------------------------ 遗物
func has_relic(id: String) -> bool:
	return relics.has(id)


func relic_equipped(id: String) -> bool:
	return relic_picks.has(id)


func buy_relic(id: String) -> bool:
	if has_relic(id) or not GameContent.RELICS.has(id):
		return false
	var cost := int(GameContent.RELICS[id]["cost"])
	if gold < cost:
		return false
	gold -= cost
	relics.append(id)
	if relic_picks.size() < relic_slots:
		relic_picks.append(id)
	save_game()
	return true


func buy_relic_slot() -> bool:
	if relic_slots >= 2:
		return false
	if gold < GameContent.RELIC_SLOT_COST:
		return false
	gold -= GameContent.RELIC_SLOT_COST
	relic_slots = 2
	save_game()
	return true


func toggle_relic(id: String) -> String:
	if not has_relic(id):
		return "locked"
	if relic_equipped(id):
		relic_picks.erase(id)
		save_game()
		return ""
	if relic_picks.size() >= relic_slots:
		return "full"
	relic_picks.append(id)
	save_game()
	return ""


# ------------------------------------------------------------------ 角色解锁
func hero_unlocked(id: String) -> bool:
	if not GameContent.HEROES.has(id):
		return false
	return not GameContent.HEROES[id].has("unlock") or heroes.has(id)


func hero_unlock_cost(id: String) -> int:
	return int(GameContent.HEROES[id].get("unlock", 0))


func unlock_hero(id: String) -> bool:
	if hero_unlocked(id) or gold < hero_unlock_cost(id):
		return false
	gold -= hero_unlock_cost(id)
	heroes.append(id)
	save_game()
	return true


# ------------------------------------------------------------------ 主动技能携带（每局 2 个）
func active_equipped(id: String) -> bool:
	return active_picks.has(id)


## 返回 "" 表示成功；"full" 已满 2 个；"none" 无效 id
## 强力主动技能（带 unlock 字段）需在圣坛买断；已携带的不会被收回（ grandfather ）
func active_unlocked(id: String) -> bool:
	if not GameContent.ACTIVE_SKILLS.has(id):
		return false
	return not GameContent.ACTIVE_SKILLS[id].has("unlock") or actives_unlocked.has(id)


func buy_active(id: String) -> bool:
	if not GameContent.ACTIVE_SKILLS.has(id) or active_unlocked(id):
		return false
	var cost := int(GameContent.ACTIVE_SKILLS[id]["unlock"])
	if gold < cost:
		return false
	gold -= cost
	actives_unlocked.append(id)
	save_game()
	return true


func toggle_active(id: String) -> String:
	if not GameContent.ACTIVE_SKILLS.has(id):
		return "none"
	if active_picks.has(id):
		active_picks.erase(id)
		save_game()
		return ""
	if not active_unlocked(id):
		return "locked"
	if active_picks.size() >= 2:
		return "full"
	active_picks.append(id)
	save_game()
	return ""


# ------------------------------------------------------------------ 技能树（星盘）
func node_unlocked(id: String) -> bool:
	return tree_unlocked.has(id)


func node_cost(id: String) -> int:
	var nd: Dictionary = GameContent.tree_node(id)
	if nd.is_empty():
		return 0
	return int(nd["cost"])


## 返回 "" 表示可以点亮，否则是原因：owned / parent / gold
func node_check(id: String) -> String:
	var nd: Dictionary = GameContent.tree_node(id)
	if nd.is_empty():
		return "none"
	if node_unlocked(id):
		return "owned"
	var parent := String(nd.get("parent", ""))
	if parent != "" and not node_unlocked(parent):
		return "parent"
	if gold < int(nd["cost"]):
		return "gold"
	return ""


func unlock_node(id: String) -> bool:
	if node_check(id) != "":
		return false
	gold -= node_cost(id)
	tree_unlocked.append(id)
	save_game()
	return true


func path_unlocked_count(path_id: String) -> int:
	var n := 0
	for nd in GameContent.tree_nodes(path_id):
		if node_unlocked(String(nd["id"])):
			n += 1
	return n


func add_gold(n: int) -> void:
	gold = max(0, gold + n)
	save_game()


# ------------------------------------------------------------------ 调试模式
## 把魂晶与全部永久成长拉满：圣坛全满级、遗物全买断 + 双格、三派星盘全亮、角色全解锁
func _debug_fill() -> void:
	gold = DEBUG_GOLD
	for id in GameContent.META.keys():
		meta[id] = int(GameContent.META[id]["max"])
	relic_slots = 2
	for rid in GameContent.RELICS.keys():
		if not relics.has(rid):
			relics.append(String(rid))
	relic_picks = ["bloodpact", "pendulum"]
	for pid in GameContent.TREE.keys():
		for nd in GameContent.tree_nodes(String(pid)):
			var nid := String(nd["id"])
			if not tree_unlocked.has(nid):
				tree_unlocked.append(nid)
	for hid in GameContent.HEROES.keys():
		if not heroes.has(hid):
			heroes.append(String(hid))
	for aid in GameContent.ACTIVE_SKILLS.keys():
		if not actives_unlocked.has(aid):
			actives_unlocked.append(String(aid))


## 开 / 关调试模式：开启前先把手上的存档备份，关闭时原样还回去（调试期间的进度不落盘）
func set_debug_mode(on: bool) -> void:
	if on == debug_mode:
		return
	if on:
		save_game()
		DirAccess.copy_absolute(ProjectSettings.globalize_path(SAVE_PATH), ProjectSettings.globalize_path(DEBUG_BACKUP_PATH))
		debug_mode = true
		_debug_fill()
		save_game()
		return
	debug_mode = false
	if FileAccess.file_exists(DEBUG_BACKUP_PATH):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(DEBUG_BACKUP_PATH), ProjectSettings.globalize_path(SAVE_PATH))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(DEBUG_BACKUP_PATH))
		load_save()
	else:
		save_game()


func record_result(result: Dictionary) -> void:
	last_result = result
	runs += 1
	if bool(result.get("endless", false)):
		# 无尽模式：不进 wins/best_time（那是普通通关的记录），只上无尽榜单（调试模式不计入）
		gold += int(result.get("gold", 0))
		if debug_mode:
			result["rank"] = 0
			result["ranked"] = false
		else:
			var rec := {
				"hero": String(result.get("hero", "knight")),
				"wave": int(result.get("wave", 1)),
				"time": float(result.get("time", 0.0)),
				"kills": int(result.get("kills", 0)),
				"date": Time.get_date_string_from_system(),
			}
			result["rank"] = add_endless_record(rec)
			result["ranked"] = true
		last_result = result
		save_game()
		return
	if bool(result.get("win", false)):
		wins += 1
	best_time = maxf(best_time, float(result.get("time", 0.0)))
	gold += int(result.get("gold", 0))
	save_game()


# ------------------------------------------------------------------ 无尽榜单
## 记入一条无尽成绩（按生存时间降序，只留前 ENDLESS_BOARD_MAX 名）。返回名次（1 起），没进榜返回 0。
func add_endless_record(rec: Dictionary) -> int:
	endless_board.append(rec)
	endless_board.sort_custom(func(a, b): return float(a["time"]) > float(b["time"]))
	if endless_board.size() > ENDLESS_BOARD_MAX:
		endless_board.resize(ENDLESS_BOARD_MAX)
	save_game()
	for i in endless_board.size():
		if is_same(endless_board[i], rec):
			return i + 1
	return 0


func best_endless() -> Dictionary:
	if endless_board.is_empty():
		return {}
	return endless_board[0]
