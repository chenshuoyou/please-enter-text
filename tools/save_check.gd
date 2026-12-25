extends Node
## 实测「继续游戏」和按键页：真的从封面进游戏、打一会儿、回封面、接着打，逐项比对。
## 用法：res://tools/save_check.tscn -- --save=user://check.save --out=目录

var _out: String = "D:/ai/claude_work/uptree/shots/save"
var _bad: int = 0
var _n: int = 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(_out)
	TitleScreen.seen_file = "user://title_test.cfg"
	TitleScreen._mark_seen()
	GameSettings.storage_path = "user://settings_test.cfg"
	GameSettings.loaded = false
	Birthday.answered = true
	StageSave.enabled()
	StageSave.wipe()
	TitleScreen.stay = true
	_move.call_deferred()


func _move() -> void:
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.current_scene = null
	tree.root.add_child(self)
	process_mode = Node.PROCESS_MODE_ALWAYS
	await _to_title()
	await _keys(tree)
	await _round(tree)
	print("[存档检查] 共 %d 项，失败 %d 项" % [_n, _bad])
	StageSave.wipe()
	tree.quit()


func _ok(what: String, good: bool, more: String = "") -> void:
	_n += 1
	if not good:
		_bad += 1
	print("[存档检查] %s %s %s" % ["通过" if good else "失败", what, more])


func _to_title() -> void:
	TitleScreen.back(get_tree())
	await _wait(1.6)


func _title() -> TitleScreen:
	return get_tree().current_scene as TitleScreen


func _flow() -> StageFlow:
	return get_tree().current_scene.get("_stage_flow") as StageFlow


# ---------------------------------------------------------------- 按键页
func _keys(_tree: SceneTree) -> void:
	var t := _title()
	KeyHints.known()
	_ok("没存档时第一个按钮是开始游戏", t.ITEMS[0]["id"] == "start")
	t._pick(t.ITEMS.find_custom(func(m: Dictionary) -> bool: return m["id"] == "set"))
	t._press()
	await _wait(0.4)
	await _shot("k0_settings")
	var at: Vector2 = t._row_rect(4).get_center()
	_mouse(at, MOUSE_BUTTON_LEFT)
	await _wait(0.6)
	var p := t._panel as KeysPanel
	_ok("设置里点得开按键页", p != null)
	await _shot("k1_keys")
	var mid: Vector2 = p.size * 0.5
	_mouse(mid + p._spot("dash").get_center(), MOUSE_BUTTON_LEFT)
	await _wait(0.3)
	await _shot("k2_wait")
	_key(KEY_SHIFT)
	await _wait(0.2)
	_ok("冲刺换成 Shift", Keys.code("dash") == KEY_SHIFT, Keys.text("dash"))
	_mouse(mid + p._spot("drop").get_center(), MOUSE_BUTTON_LEFT)
	await _wait(0.2)
	_key(KEY_F)
	await _wait(0.3)
	_ok("脚下放雷抢了 F，招式一换成 Q", Keys.code("drop") == KEY_F and Keys.code("skill1") == KEY_Q)
	await _shot("k3_swap")
	_mouse(mid + p._spot("throw").get_center(), MOUSE_BUTTON_LEFT)
	await _wait(0.2)
	_mouse(mid + Vector2(300, 0), MOUSE_BUTTON_MIDDLE)
	await _wait(0.2)
	_ok("扔炸弹换成鼠标中键", Keys.code("throw") == -MOUSE_BUTTON_MIDDLE)
	_mouse(mid + p._spot("skill2").get_center(), MOUSE_BUTTON_LEFT)
	await _wait(0.2)
	_key(KEY_ESCAPE)
	await _wait(0.2)
	_ok("等键时按 Esc 只是取消", Keys.code("skill2") == KEY_C and t._panel != null)
	Keys._now.clear()
	GameSettings.load_settings()
	_ok("改过的键存盘后读得回来", Keys.code("dash") == KEY_SHIFT and Keys.code("drop") == KEY_F and Keys.code("throw") == -MOUSE_BUTTON_MIDDLE)
	GameSettings.set_sfx_volume(0.5)
	GameSettings.load_settings()
	_ok("调音量不会把改过的键冲掉", Keys.code("dash") == KEY_SHIFT)
	_mouse(mid + p._spot("#reset").get_center(), MOUSE_BUTTON_LEFT)
	await _wait(0.2)
	_ok("恢复默认", not Keys.changed())
	_key(KEY_ESCAPE)
	await _wait(0.4)
	_ok("Esc 关掉按键页，设置还开着", t._panel == null and t._set_on)
	t._close_settings()
	await _wait(0.3)


# ---------------------------------------------------------------- 存档
func _state(f: StageFlow) -> Dictionary:
	var b: BuildState = RunState.build
	var inv: Dictionary = Investigation.capture_snapshot()
	return {
		"第几幅": StageRun.index, "世界": StageRun.world, "真迹": StageRun.cursed, "奖励": StageRun.reward, "打过": StageRun.bosses_beaten.duplicate(), "去过": StageRun.visited.duplicate(),
		"血": f._player.hp, "血上限": f._player.max_hp, "炸弹": f._player.bomb_count, "地图": f._world.call("get_seed"),
		"指标": snappedf(f.score, 0.1), "特殊Boss打完": f._mid_done, "特殊Boss": f._mid, "重兵打完": f._heavy == 2, "命运牌待抽": f._fate_due,
		"强化": b.capture_snapshot().hash(), "武器": b.weapons.size(), "牌": b.opened_cards.size(), "钱": RunState.cash_on_hand, "砸坏": RunState.items_broken, "击倒": RunState.total_kills,
		"通缉": inv["wanted_level"], "商店": b.shop67.capture_snapshot().hash(), "属性": str(b.hero_stats.levels),
	}


func _same(name: String, a: Dictionary, b: Dictionary, skip: Array = []) -> void:
	var diff: Array = []
	for k: String in a:
		if not skip.has(k) and str(a[k]) != str(b[k]):
			diff.append("%s：%s → %s" % [k, a[k], b[k]])
	_ok(name, diff.is_empty(), " | ".join(diff))


func _enter(id: String) -> void:
	var t := _title()
	for i: int in range(t.ITEMS.size()):
		if t.ITEMS[i]["id"] == id:
			_mouse(t._item_rect(i).get_center(), 0)
			_mouse(t._item_rect(i).get_center(), MOUSE_BUTTON_LEFT)


func _in_game() -> void:
	for i: int in range(1500):
		await get_tree().process_frame
		var c := get_tree().current_scene
		if c != null and not (c is TitleScreen) and c.get("_stage_flow") != null:
			break
	await _wait(0.6)


## 从暂停菜单回封面：真的按 Esc、点按钮、点确认
func _leave(shot: String) -> void:
	_key(KEY_ESCAPE)
	await _wait(0.5)
	var menu: PauseMenu = get_tree().current_scene.get("_pause_menu")
	menu.switch_tab(PauseMenu.TAB_SETTINGS)
	await _wait(0.2)
	await _shot(shot + "_menu")
	(get_tree().root.find_child("BackToTitleButton", true, false) as Button).pressed.emit()
	await _wait(0.4)
	await _shot(shot + "_ask")
	_ok("点回封面先问一句，没直接走", not get_tree().current_scene is TitleScreen)
	var box := menu._front as ConfirmBox
	print("[存档检查] 问话框已经摆了 %.2f 秒，帧率 %d" % [box._t, Engine.get_frames_per_second()])
	while box._t < 0.4: # 刚弹出来的一小会儿不收点击，机器忙时多等等
		await _wait(0.05)
	_mouse(box.size * 0.5 + box._spot(true).get_center(), MOUSE_BUTTON_LEFT)
	await _wait(1.8)


func _round(tree: SceneTree) -> void:
	_enter("start")
	await _in_game()
	var f := _flow()
	for i: int in range(60): # 开局的命运牌摆出来，没选就关窗口
		await _wait(0.1)
		if f._ui.get_card_panel() != null:
			break
	await _wait(0.6)
	f.save_now()
	await _to_title()
	_enter("resume")
	await _in_game()
	f = _flow()
	_ok("命运牌没选就退出，回来还有得选", f._fate_due)
	for i: int in range(60):
		await _wait(0.1)
		if f._ui.get_card_panel() != null:
			break
	await _wait(1.0)
	_key(KEY_4)
	await _wait(1.2)
	_ok("命运牌选完了", f._ui.get_card_panel() == null)
	_ok("进第一幅画就有存档", not StageSave.read().is_empty())
	# 换到第二幅画的状态：带一身东西，打完了特殊 Boss
	var b: BuildState = RunState.build
	f._fate_due = false
	b.add_weapon("fish", 2)
	b.grant_arcana(3, 5)
	b.take_fate(FateDefs.offer([])[0])
	await _clear_choices()
	b.hero_stats.levels[HeroStats.ORDER[0]] = 2
	RunState.add_cash(4321)
	RunState.items_broken = 77
	f._player.max_hp += 25
	f._player.hp = 63
	f._mid_done = true
	f.score = f.quota * 0.55
	f._enter(StageFlow.Phase.SMASH)
	StageRun.bosses_beaten.append("耄耋")
	await _wait(0.3)
	# 重开键：点一下没事
	_hold(KEY_R, true)
	await _wait(0.6)
	await _shot("s1_hold")
	_hold(KEY_R, false)
	await _wait(0.3)
	_ok("碰一下重开键不会重开", is_instance_valid(f) and f.score > 10.0)
	f._player.hp = 63
	var a: Dictionary = _state(f)
	await _leave("s2")
	for i: int in range(80): # 机器忙的时候加载慢，等封面出来
		if _title() != null:
			break
		await _wait(0.1)
	await _wait(0.4)
	var t := _title()
	_ok("回到封面，第一个按钮是继续游戏", t != null and t.ITEMS[0]["id"] == "resume")
	await _shot("s3_title")
	_enter("start")
	await _wait(0.5)
	await _shot("s4_sure")
	_ok("有存档时点新的一局会先问", t._panel is ConfirmBox)
	_key(KEY_ESCAPE)
	await _wait(0.3)
	_ok("算了以后存档还在", not StageSave.read().is_empty() and t._panel == null)
	_enter("resume")
	await _in_game()
	f = _flow()
	_same("继续以后和离开时一样", a, _state(f), ["砸坏"])
	await _wait(2.0)
	await _shot("s5_back")
	_ok("接着打时不再出新手提示", f._ui._hints._left.is_empty())
	# 选强化选到一半关窗口：回来重新弹
	b = RunState.build
	b.request_item_choice("存档检查")
	await _wait(0.4)
	_ok("选卡开着时也存得上", b.is_item_choice_open() and f.save_now())
	await _to_title()
	_enter("resume")
	await _in_game()
	f = _flow()
	await _wait(2.4)
	_ok("没选完的强化重新弹出来", RunState.build.is_item_choice_open())
	await _clear_choices()
	f._player.hp = 63
	# Boss 打到一半退出：回来从开打前接着
	f.score = f.quota
	f._heavy = 2
	f._ready_k = 2
	f._player.hp = 88
	await _wait(3.8)
	_ok("进了关底 Boss 战", f.phase == StageFlow.Phase.FINAL, str(f.phase))
	f._player.hp = 5
	await _leave("s6")
	_enter("resume")
	await _in_game()
	f = _flow()
	_ok("Boss 战退出：血量按开打前算", f._player.hp >= 80, str(f._player.hp))
	await _wait(4.5)
	_ok("Boss 战退出：回来重新打这场", f.phase in [StageFlow.Phase.FINAL_INTRO, StageFlow.Phase.FINAL], str(f.phase))
	# 打赢领奖时直接关掉窗口：回来接着挑画
	for n: Node in tree.get_nodes_in_group(&"maodie_boss"):
		n.queue_free()
	f._boss_seen = true
	await _wait(5.0)
	_ok("打赢以后存了一次", bool(StageSave.read().get("flow", {}).get("won", false)))
	await _to_title()
	_enter("resume")
	await _in_game()
	f = _flow()
	_ok("领奖中途退出：回来还是赢了的状态", f.phase in [StageFlow.Phase.REWARD, StageFlow.Phase.PICK], str(f.phase))
	for i: int in range(60):
		await _wait(0.25)
		if RunState.build.is_item_choice_open():
			_key(KEY_1)
		if f._ui.get_pick() != null:
			break
	_ok("领完奖能挑下一幅画", f._ui.get_pick() != null, str(f.phase))
	await _wait(0.8)
	await _shot("s7_pick")
	var offers: String = str(f._offers)
	get_tree().paused = false
	await _to_title()
	_enter("resume")
	await _in_game()
	f = _flow()
	await _wait(3.4)
	_ok("挑画时退出：回来还是那几幅", str(f._offers) == offers and f._ui.get_pick() != null)
	if f._ui.get_pick() != null:
		f._ui._pick.queue_free()
		f._ui._pick = null
		get_tree().paused = false
		f._on_picked(f._offers[0])
		await _wait(3.5)
		f = _flow()
		_ok("进了第二幅画，存档跟着走", StageRun.index == 1 and int(StageSave.read()["stage"]["index"]) == 1)
	# 坏档
	var raw: PackedByteArray = FileAccess.get_file_as_bytes(StageSave.path)
	var w := FileAccess.open(StageSave.path, FileAccess.WRITE)
	w.store_buffer(raw.slice(0, raw.size() / 2))
	w.close()
	_ok("存档坏了当没有，不报错", StageSave.read().is_empty())
	_ok("还能重新存上", f.save_now() and not StageSave.read().is_empty())
	var t0: int = Time.get_ticks_usec()
	f.save_now()
	_ok("存一次够快", Time.get_ticks_usec() - t0 < 6000, "%.1f 毫秒，%d 字节" % [(Time.get_ticks_usec() - t0) / 1000.0, raw.size()])
	# 按住重开
	_hold(KEY_R, true)
	await _wait(1.6)
	_hold(KEY_R, false)
	await _wait(1.5)
	_ok("按住一秒才重开", StageRun.index == 0 and _flow().score < 1.0)
	RunState.end_run(false)
	_ok("这局结束，存档就没了", StageSave.read().is_empty())


# ---------------------------------------------------------------- 工具
func _clear_choices() -> void:
	await _wait(0.8)
	for i: int in range(30):
		if not RunState.build.is_choice_open():
			return
		_key(KEY_1)
		await _wait(0.4)


func _hold(k: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = down
	Input.parse_input_event(e)


func _key(k: Key) -> void:
	_hold(k, true)
	_hold(k, false)


## b 为 0 只是移过去
func _mouse(at: Vector2, b: int) -> void:
	var scr: Vector2 = get_viewport().get_screen_transform() * at
	if b == 0:
		var m := InputEventMouseMotion.new()
		m.position = scr
		Input.parse_input_event(m)
		return
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = b as MouseButton
		e.position = scr
		e.pressed = down
		Input.parse_input_event(e)


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _shot(n: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, n])
