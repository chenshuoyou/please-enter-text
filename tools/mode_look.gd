extends Node
## 封面新东西的截图：菜单、两个模式页、小猫。--out=目录
func _ready() -> void:
	var out: String = "."
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	TitleScreen.stay = true
	TitleScreen.seen_file = "user://mode_look.cfg"
	var t: TitleScreen = load(TitleScreen.SELF).instantiate()
	add_child(t)
	t.ITEMS = TitleScreen.SAVED
	t._save = {"stage": {"index": 6, "world": "ink", "mode": "endless"}, "player": {"hp": 90, "max_hp": 130}}
	await _wait(1.8)
	await _shot(out + "/mode_a.png")
	for i: int in range(t.ITEMS.size()):
		if t.ITEMS[i]["id"] == "mode":
			t._pick(i)
	t._press()
	await _wait(0.5)
	await _shot(out + "/mode_b.png")
	var p: ModePanel = t._panel
	p._set_tab(1)
	p._row = 1
	p._step(0, 1)
	await _wait(0.3)
	await _shot(out + "/mode_c.png")
	p._close()
	await _wait(0.3)
	t._pick(t._count() - 1)
	t._press()
	await _wait(0.5)
	await _shot(out + "/mode_d.png")
	get_tree().quit()


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _shot(p: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(p)
