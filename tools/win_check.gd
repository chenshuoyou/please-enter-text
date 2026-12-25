extends Node
## 最大化 / 全屏以后换地图，窗口不许缩回去
func _ready() -> void:
	_go.call_deferred(get_tree())


func _go(tree: SceneTree) -> void:
	reparent(tree.root)
	tree.current_scene = null
	tree.change_scene_to_file("res://scenes/main.tscn")
	await tree.create_timer(5.0, true).timeout
	for c: Array in [["最大化", false, DisplayServer.WINDOW_MODE_MAXIMIZED], ["设置里全屏", true, DisplayServer.WINDOW_MODE_FULLSCREEN]]:
		if c[1]:
			GameSettings.set_fullscreen(true)
		else:
			DisplayServer.window_set_mode(c[2])
		await tree.create_timer(1.0, true).timeout
		var a: int = DisplayServer.window_get_mode()
		tree.paused = false
		tree.reload_current_scene()
		await tree.create_timer(5.0, true).timeout
		var b: int = DisplayServer.window_get_mode()
		print("[窗口] %s：换图前 %d 换图后 %d %s" % [c[0], a, b, "通过" if a == c[2] and b == a else "失败"])
	GameSettings.set_fullscreen(false)
	await tree.create_timer(1.0, true).timeout
	print("[窗口] 关掉全屏后 %d（0 是窗口）" % DisplayServer.window_get_mode())
	tree.quit()
