extends Node
## 拿一份旧版的存档接着打，看读不读得出来。参数：--save=路径
func _ready() -> void:
	var d: Dictionary = StageSave.read()
	print("[旧存档] 读到=%s %s" % [not d.is_empty(), StageSave.brief(d) if not d.is_empty() else ""])
	if d.is_empty():
		get_tree().quit(1)
		return
	StageSave.apply(d)
	_go.call_deferred(get_tree(), d)


func _go(tree: SceneTree, d: Dictionary) -> void:
	reparent(tree.root)
	tree.current_scene = null # 不然换场景会把自己也删掉
	tree.change_scene_to_file("res://scenes/main.tscn")
	await tree.create_timer(12.0, true).timeout
	var p: Node = tree.get_first_node_in_group(&"player")
	print("[旧存档] 接上了 第%d幅 %s 血 %d（存的时候 %d） 武器 %d 把 结束=%s" % [StageRun.index + 1, StageRun.world, p.hp, int(d["player"].get("hp", 0)), RunState.build.weapon_history.size(), RunState.run_ended])
	tree.quit()
