extends Node
## 看包里的音效齐不齐：名单上的每一个都得真的读得出来
func _ready() -> void:
	await get_tree().create_timer(1.0).timeout
	var bad: Array = []
	for key: String in SFX.FRESH:
		var list: Array = SFX._sounds.get(key, [])
		if list.size() != int(SFX.FRESH[key]) or list.any(func(s: Variant) -> bool: return not (s is AudioStream)):
			bad.append(key)
	print("[音效] 一共 %d 种，主要的 %d 种，缺 %s" % [SFX._sounds.size(), SFX.FRESH.size(), bad])
	get_tree().quit(0 if bad.is_empty() else 1)
