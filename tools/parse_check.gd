extends Node

## 全量解析检查：把 scripts/ 与 tools/ 下每一个 .gd 都 load 一遍。
## 运行时自检只编译"被场景用到"的脚本，解析错误会在别的场景里才炸——
## 这个工具补上盲区：任何 parse error 都以非零码退出。
## 运行：godot --headless --path . res://tools/parse_check.tscn

func _ready() -> void:
	var bad: Array = []
	var n := 0
	for path in _all_scripts("res://scripts") + _all_scripts("res://tools"):
		var s = load(path)
		n += 1
		# load() 对编译失败的脚本未必返回 null，用 reload() 错误码做准绳；
		# autoload 单例 reload 会失败但能实例化；自身脚本跳过（正在运行中）
		var ok := false
		if s != null and s is Script:
			var sc := s as Script
			if sc.reload() == OK:
				ok = true
			elif sc.can_instantiate():
				ok = true
		if path == "res://tools/parse_check.gd":
			ok = true
		if s == null or not ok:
			bad.append(path)
	for b in bad:
		printerr("[PARSE-FAIL] ", b)
	print("[PARSE] checked=%d failed=%d" % [n, bad.size()])
	get_tree().quit(1 if bad.size() > 0 else 0)


func _all_scripts(dir_path: String) -> Array:
	var out: Array = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return out
	dir.list_dir_begin()
	var f := dir.get_next()
	while f != "":
		var full := dir_path + "/" + f
		if dir.current_is_dir() and not f.begins_with("."):
			out.append_array(_all_scripts(full))
		elif f.ends_with(".gd"):
			out.append(full)
		f = dir.get_next()
	return out
