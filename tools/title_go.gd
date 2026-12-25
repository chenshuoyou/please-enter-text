extends Node
## 走一遍完整流程：封面按回车 → 漫画 → 进游戏 → 暂停菜单回封面 → 再开始（这次不放漫画）。全用真实输入事件。

var _out: String = "D:/ai/claude_work/story/shots"
var _t0: int = 0


func _ready() -> void:
	TitleScreen.seen_file = "user://title_test.cfg"
	if FileAccess.file_exists(TitleScreen.seen_file):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TitleScreen.seen_file))
	TitleScreen.stay = true
	_move.call_deferred()


func _move() -> void:
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.current_scene = null
	tree.root.add_child(self)
	process_mode = Node.PROCESS_MODE_ALWAYS
	tree.change_scene_to_file(TitleScreen.SELF)
	_go(tree)


## 录展示视频：封面停一会儿、挨个扫过按钮、漫画按自己的节奏放完、进游戏
func _show(tree: SceneTree) -> void:
	await _wait(3.2)
	for i: int in range(3):
		_key(KEY_DOWN)
		await _wait(0.55)
	for i: int in range(3):
		_key(KEY_UP)
		await _wait(0.25)
	await _wait(0.8)
	_key(KEY_ENTER)
	await _in_game()
	await _wait(1.0)
	Birthday.answered = true
	for n: Node in tree.root.find_children("*", "Button", true, false):
		if (n as Button).text == "稍后再说":
			(n as Button).pressed.emit()
	await _wait(4.5)
	tree.quit()


func _go(tree: SceneTree) -> void:
	if OS.get_cmdline_user_args().has("--show"):
		_show(tree)
		return
	await _wait(1.2)
	_say("封面出来用了 %d ms（从程序启动算），现在 %d 帧" % [Time.get_ticks_msec() - 1200, Engine.get_frames_per_second()])
	await _wait(1.5)
	_say("稳定后 %d 帧 音乐=%s" % [Engine.get_frames_per_second(), Music.current_world()])
	_key(KEY_DOWN)
	_key(KEY_UP)
	_key(KEY_ENTER)
	await _wait(2.4)
	var t := tree.current_scene as TitleScreen
	_say("漫画开着=%s" % (t != null and t._comic != null))
	for i: int in range(3):
		_key(KEY_SPACE)
		await _wait(0.4)
	_say("第几页=%d 第几格=%d" % [t._comic._page, t._comic._shown])
	_t0 = Time.get_ticks_msec()
	_say("漫画音乐=%s" % Music.current_world())
	_key(KEY_ESCAPE)
	await _wait(0.1)
	await _shot("g1_note")
	await _in_game()
	_say("进游戏用时 %d ms 场景=%s 暂停=%s 速度=%.2f 抗锯齿=%d" % [Time.get_ticks_msec() - _t0, tree.current_scene.name, tree.paused, Engine.time_scale, get_viewport().msaa_2d])
	await _shot("g2_in")
	await _wait(3.0)
	await _shot("g3_play")
	_key(KEY_ESCAPE)
	await _wait(0.6)
	await _shot("g4_menu")
	var btn: Button = tree.root.find_child("BackToTitleButton", true, false) as Button
	_say("回封面按钮=%s" % (btn != null))
	btn.pressed.emit()
	await _wait(0.5)
	for n: Node in tree.root.find_children("*", "", true, false): # 现在会先问一句
		if n is ConfirmBox:
			n.call("_done", true)
	await _wait(2.0)
	_say("回来了=%s 暂停=%s" % [tree.current_scene is TitleScreen, tree.paused])
	await _shot("g5_back")
	var at: Vector2 = (tree.current_scene as TitleScreen)._item_rect(0).get_center()
	_mouse(at, false)
	_mouse(at, true)
	_t0 = Time.get_ticks_msec()
	await _in_game()
	_say("第二次直接进游戏 %d ms" % (Time.get_ticks_msec() - _t0))
	await _wait(1.5)
	await _shot("g6_again")
	_say("进游戏后音乐=%s" % Music.current_world())
	_say("流程走完")
	tree.quit()


func _in_game() -> void:
	for i: int in range(3600):
		await get_tree().process_frame
		var c := get_tree().current_scene
		if c != null and not (c is TitleScreen):
			return


func _say(s: String) -> void:
	print("[流程] ", s)


func _key(k: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = down
		Input.parse_input_event(e)


func _mouse(at: Vector2, click: bool) -> void:
	var scr: Vector2 = get_viewport().get_screen_transform() * at
	if not click:
		var m := InputEventMouseMotion.new()
		m.position = scr
		Input.parse_input_event(m)
		return
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = scr
		e.pressed = down
		Input.parse_input_event(e)


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, n])
