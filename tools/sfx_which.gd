extends Node
## 看现在用的是哪版音效
func _ready() -> void:
	await get_tree().create_timer(1.0).timeout
	print("[音效] 新版=%s 设置=%s" % [SFX.fresh, GameSettings.fresh_sfx])
	get_tree().quit()
