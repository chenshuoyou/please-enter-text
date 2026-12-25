extends Node
## 把几个现有音效存成 wav，做新旧对比用：-- --out=目录 --keys=a,b


func _ready() -> void:
	var out: String = ""
	var keys: PackedStringArray = []
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--keys="):
			keys = a.trim_prefix("--keys=").split(",")
	for k: String in keys:
		var list: Array = SFX._sounds.get(k, [])
		if list.is_empty():
			print("[dump] 没有 ", k)
			continue
		(list[0] as AudioStreamWAV).save_to_wav(out.path_join(k + ".wav"))
	print("[dump] 完 ", keys.size())
	get_tree().quit()
