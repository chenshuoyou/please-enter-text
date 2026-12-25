extends Node
## 封面和漫画的截图：--out=目录，自动按一遍菜单，再把漫画每一格各拍一张


func _ready() -> void:
	var out: String = "D:/ai/claude_work/story/shots"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		if a.begins_with("--tint="):
			VoidWorld.tint = a.trim_prefix("--tint=")
	DirAccess.make_dir_recursive_absolute(out)
	TitleScreen.stay = true
	var t: TitleScreen = load(TitleScreen.SELF).instantiate()
	add_child(t)
	if OS.get_cmdline_user_args().has("--splash"): # 重拍启动画面：第一帧、不带标题
		t._ui.visible = false
		await _wait(0.05)
		await _shot(out + "/splash_raw.png")
		get_tree().quit()
		return
	await _wait(1.6)
	await _shot(out + "/a_start.png")
	if OS.get_cmdline_user_args().has("--one"):
		get_tree().quit()
		return
	var at: Vector2 = t._chip_rect(0).get_center()
	if OS.get_cmdline_user_args().has("--clip"): # 录展示小视频
		await _wait(0.6)
		_mouse(at, false)
		await _wait(0.7)
		_mouse(at, true)
		(t._panel as TitleLetter).copy = func(_s: String) -> void: pass
		await _wait(4.2)
		_mouse(t.size * 0.5 + Vector2(0, -26) + (t._panel as TitleLetter)._button().get_center(), true)
		await _wait(1.6)
		_key(KEY_ESCAPE)
		await _wait(0.9)
		_mouse(t._chip_rect(1).get_center(), false)
		await _wait(0.6)
		_mouse(t._chip_rect(1).get_center(), true)
		await _wait(4.0)
		_key(KEY_ESCAPE)
		await _wait(1.0)
		get_tree().quit()
		return
	_mouse(at, false)
	await _wait(0.5)
	await _shot(out + "/m_hover.png")
	_mouse(at, true)
	await _wait(0.12)
	_mouse(at, true) # 双击的第二下不该把动画跳过去
	print("[双击] 信还在放动画=", (t._panel as TitleLetter)._t < 1.0)
	var got: Array = []
	(t._panel as TitleLetter).copy = func(s: String) -> void: got.append(s)
	for i: int in range(20): # 拆信连拍
		await _wait(0.1)
		await _shot(out + "/open_%02d.png" % i)
	await _wait(0.4)
	_mouse(t.size * 0.5 + Vector2(0, -26) + (t._panel as TitleLetter)._button().get_center(), true)
	await _wait(0.2)
	await _shot(out + "/m_copied.png")
	print("[邮箱] 复制到：", got)
	_key(KEY_ESCAPE)
	for i: int in range(3):
		await _wait(0.08)
		await _shot(out + "/shut_%d.png" % i)
	await _wait(0.4)
	print("[信] 收起来了=", t._panel == null)
	_mouse(t._chip_rect(1).get_center(), true)
	await _wait(0.12)
	_mouse(t._chip_rect(1).get_center(), true)
	await _wait(0.23)
	print("[双击] 日志还开着=", t._panel != null and (t._panel as TitleLog)._out < 0.0)
	await _shot(out + "/log_0.png")
	await _wait(1.2)
	await _shot(out + "/log_1.png")
	_mouse(Vector2(100, 100), true)
	await _wait(0.4)
	print("[日志] 收起来了=", t._panel == null)
	if OS.get_cmdline_user_args().has("--mail"):
		get_tree().quit()
		return
	_mouse(Vector2(640, 330), false)
	await _wait(1.0)
	t._pick(t.ITEMS.find_custom(func(m: Dictionary) -> bool: return m["id"] == "story"))
	await _wait(0.4)
	await _shot(out + "/b_story.png")
	t._pick(t.ITEMS.find_custom(func(m: Dictionary) -> bool: return m["id"] == "quit"))
	await _wait(0.4)
	await _shot(out + "/c_quit.png")
	t._pick(t.ITEMS.find_custom(func(m: Dictionary) -> bool: return m["id"] == "set"))
	t._press()
	await _wait(0.5)
	await _shot(out + "/d_set.png")
	t._close_settings()
	t._pick(t.ITEMS.find_custom(func(m: Dictionary) -> bool: return m["id"] == "story"))
	await _wait(0.3)
	t._press()
	await _wait(0.4)
	await _shot(out + "/e_dive.png")
	await _wait(0.2)
	await _shot(out + "/e_crack.png")
	await _wait(0.35)
	await _shot(out + "/f_fly.png")
	for i: int in range(7):
		await _wait(1.5)
		await _shot(out + "/p%d.png" % (i + 1))
		if i < 6 and is_instance_valid(t._comic):
			t._comic._reveal()
	get_tree().quit()


func _mouse(at: Vector2, click: bool) -> void:
	var e: InputEventMouse = InputEventMouseButton.new() if click else InputEventMouseMotion.new()
	e.position = at
	e.global_position = at
	if click:
		(e as InputEventMouseButton).button_index = MOUSE_BUTTON_LEFT
		(e as InputEventMouseButton).pressed = true
	get_viewport().push_input(e, true)


func _key(k: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = true
	get_viewport().push_input(e, true)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _shot(p: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(p)
