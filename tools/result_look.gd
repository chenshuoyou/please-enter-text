extends Node
## 结算画面截图：无尽倒下、自定义八幅通关、自定义一幅通关。--out=目录
func _ready() -> void:
	var out: String = "."
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	TitleScreen.seen_file = "user://result_look.cfg"
	await get_tree().create_timer(4.0).timeout
	await _one("endless", {}, 6, false, out + "/res_a.png")
	await _one("custom", {"n": 8}, 7, true, out + "/res_b.png")
	await _one("custom", {"n": 1}, 0, true, out + "/res_c.png")
	await _one("story", {}, 2, false, out + "/res_d.png")
	get_tree().quit()


func _one(m: String, r: Dictionary, at: int, won: bool, path: String) -> void:
	StageRun.set_mode(m, r)
	StageRun.start("real", 0)
	var ids: Array = ["pop", "ink", "grid", "star", "monet", "ukiyo", "neon"]
	for i: int in range(at):
		StageRun.advance({"world": ids[i], "cursed": false, "reward": "card"}, {})
	StageFlow.new_best = m == "endless"
	var s: ResultScreen = load("res://ui/result_screen.tscn").instantiate() if ResourceLoader.exists("res://ui/result_screen.tscn") else ResultScreen.new()
	add_child(s)
	s.show_summary({"stage_mode": true, "stage_won": won, "stage_index": at, "stage_name": String(StageRun.def()["name"]), "elapsed": 754.0, "max_wanted_level": 18, "total_kills": 243, "buildings_collapsed": 41, "items_broken": 620, "perfect_dodges": 37})
	await get_tree().create_timer(3.0, true, false, true).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	s.free()
	get_tree().paused = false
