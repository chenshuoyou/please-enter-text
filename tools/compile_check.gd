extends Node
## 自检：把所有脚本都加载一遍（有些脚本只在打到那个 Boss 时才加载，导入时查不出错）。启动 tools/compile_check.tscn -- --in=res://boss
func _ready() -> void:
	var bad: int = 0
	var n: int = 0
	var roots: PackedStringArray = ["res://boss", "res://fx", "res://stages", "res://ui", "res://player"]
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--in="):
			roots = a.trim_prefix("--in=").split(",")
	while not roots.is_empty():
		var d: String = roots[0]
		roots.remove_at(0)
		for s: String in DirAccess.get_directories_at(d):
			roots.append(d + "/" + s)
		for f: String in DirAccess.get_files_at(d):
			if f.ends_with(".gd"):
				n += 1
				var g: GDScript = load(d + "/" + f) as GDScript
				if g == null or not g.can_instantiate() and not g.is_abstract():
					bad += 1
					print("[compile] 坏的：", d + "/" + f)
	print("[compile] 脚本 %d 个，坏 %d 个" % [n, bad])
	get_tree().quit(1 if bad > 0 else 0)
