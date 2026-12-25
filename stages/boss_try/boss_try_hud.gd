class_name BossTryHud
extends CanvasLayer
## 试打时的一行提示：Boss 出什么招，就写这招怎么躲。打完或倒下弹一个小面板：再来 / 下一个 / 回选单。

var _world: Node3D
var _player: Player
var _boss: Node3D
var _paint: Paint
var _plate: String = ""
var _plate_name: String = ""
var _hold: float = 0.0
var _tips: bool = true
var _jumped: bool = false
var _refills: int = 0
var _last_hit: Array = []
var _over: String = "" # win / lose
var _over_t: float = 0.0


func setup(world: Node3D, player: Player) -> void:
	_world = world
	_player = player
	layer = 21
	process_mode = Node.PROCESS_MODE_ALWAYS
	world.connect("whimsical_spawned", func(b: Node3D, _k: String) -> void: _boss = b)
	player.player_damaged_by.connect(func(_key: String, _n: int) -> void:
		if _plate_name != "":
			_last_hit = [_plate_name, _plate])
	_paint = Paint.new()
	_paint.hud = self
	_paint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_paint)
	_paint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	_paint.queue_redraw()
	if _over != "":
		_over_t += delta
		if _over_t > 1.4:
			_paint.mouse_filter = Control.MOUSE_FILTER_STOP
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	if RunState.run_ended:
		finish(false)
		return
	if BossTry.easy and _player.hp > 0 and _player.hp < _player.max_hp * 0.4:
		_player.hp = _player.max_hp
		_player.hp_changed.emit(_player.hp, _player.max_hp)
		_refills += 1
		SFX.play("card_slot_full", -4.0)
	_hold -= delta
	if not is_instance_valid(_boss):
		return
	if not _jumped and BossTry.from_phase > 1:
		var ready: bool = not bool(_boss.call("is_invulnerable")) and not (_boss is ExtraBossBase and (_boss as ExtraBossBase)._state == ExtraBossBase.State.INTRO)
		if ready:
			_jumped = true
			BossTry.jump(_boss, BossTry.from_phase)
		return
	var id: String = BossTry.move_of(_boss)
	if id == "ultimate":
		_plate_name = "最后一招"
		_plate = "十秒内跑出大红圈，圈里必死！" if BossTry.cur()["kind"] == "课本物理" else "站到金色的“不动点”上，或者跑出大圈！"
		_hold = 0.6
	elif id != "":
		var v: Array = BossTry.tip(BossTry.cur(), int(_boss.get("phase")), id)
		if not v.is_empty():
			_plate_name = v[0]
			_plate = v[1]
			_hold = 0.7
	if _hold <= 0.0:
		_plate_name = ""


func finish(win: bool) -> void:
	if _over != "":
		return
	_over = "win" if win else "lose"
	_over_t = 0.0


func _unhandled_key_input(e: InputEvent) -> void:
	var k: InputEventKey = e as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if k.physical_keycode in [KEY_T, KEY_H]: # 先吃掉按键再换场景，换完这里就没有视口了
		get_viewport().set_input_as_handled()
	match k.physical_keycode:
		KEY_T: act("menu")
		KEY_H:
			_tips = not _tips
		KEY_N:
			if _over != "": act("next")


func act(id: String) -> void:
	get_tree().paused = false
	FX.reset_state()
	if id == "menu":
		get_tree().change_scene_to_file(BossTry.MENU)
		return
	if id == "next":
		BossTry.pick = (BossTry.pick + 1) % BossTry.LIST.size()
		BossTry.from_phase = 1
	get_tree().reload_current_scene()


class Paint extends Control:
	var hud: BossTryHud
	var _hover: String = ""

	func _buttons() -> Dictionary:
		var c := Vector2(size.x * 0.5, size.y * 0.5 + 58.0)
		return {"again": Rect2(c.x - 330.0, c.y, 200.0, 56.0), "next": Rect2(c.x - 100.0, c.y, 200.0, 56.0), "menu": Rect2(c.x + 130.0, c.y, 200.0, 56.0)}

	func _gui_input(e: InputEvent) -> void:
		if hud._over == "" or hud._over_t < 1.4 or not e is InputEventMouse:
			return
		_hover = ""
		for id: String in _buttons():
			if (_buttons()[id] as Rect2).has_point((e as InputEventMouse).position):
				_hover = id
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed and _hover != "":
			hud.act(_hover)
		accept_event()

	func _mid(s: String, y: float, fs: int, col: Color) -> void:
		draw_string_outline(P5Theme.heavy_font(), Vector2(0.0, y), s, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, 8, P5Theme.BLACK)
		draw_string(P5Theme.heavy_font(), Vector2(0.0, y), s, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, col)

	func _draw() -> void:
		var f: Font = P5Theme.heavy_font()
		if hud._over == "":
			if hud._tips and hud._plate_name != "":
				var a: float = clampf(hud._hold / 0.25, 0.0, 1.0)
				var w1: float = f.get_string_size(hud._plate_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
				var w2: float = f.get_string_size(hud._plate, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
				var x: float = maxf((size.x - w1 - w2 - 74.0) * 0.5, 372.0) # 别压到左上角的数字
				P5Theme.draw_box(self, Rect2(x, 16.0, w1 + 34.0, 40.0), Color(P5Theme.RED, a), 8.0, Color(P5Theme.BLACK, a), 2.0, Color(0, 0, 0, 0))
				P5Theme.draw_box(self, Rect2(x + w1 + 30.0, 16.0, w2 + 44.0, 40.0), Color(P5Theme.BLACK, a * 0.86), 8.0, Color(P5Theme.BLACK, a * 0.86), 2.0, Color(0, 0, 0, 0))
				draw_string(f, Vector2(x + 17.0, 44.0), hud._plate_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(P5Theme.WHITE, a))
				draw_string(f, Vector2(x + w1 + 52.0, 43.0), hud._plate, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(P5Theme.CREAM, a))
			var keys: String = "T 换 Boss    R 重打    H %s提示" % ("关" if hud._tips else "开")
			draw_string_outline(f, Vector2(0.0, size.y - 14.0), keys, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 18.0, 15, 5, Color(0, 0, 0, 0.7))
			draw_string(f, Vector2(0.0, size.y - 14.0), keys, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 18.0, 15, Color(P5Theme.CREAM, 0.8))
			return
		var k: float = clampf((hud._over_t - 0.9) / 0.4, 0.0, 1.0)
		if k <= 0.0:
			return
		draw_rect(Rect2(0.0, size.y * 0.5 - 150.0, size.x, 300.0 * k), Color(0.05, 0.04, 0.05, 0.86))
		if k < 1.0:
			return
		var win: bool = hud._over == "win"
		var y: float = size.y * 0.5
		_mid("打赢了" if win else "倒下了", y - 62.0, 58, Color("#ffc94a") if win else Color("#ff5a5f"))
		var line: String = "%s 已经被你收拾了" % String(BossTry.cur()["kind"]).replace("课本", "课本 · ")
		if hud._refills > 0:
			line += "，中途回满了 %d 次血" % hud._refills
		if not win:
			line = "最后挨的是「%s」：%s" % hud._last_hit if hud._last_hit.size() == 2 else "再来一次，慢慢看它出招"
		_mid(line, y - 8.0, 21, P5Theme.CREAM)
		var names: Dictionary = {"again": "再打一次 R", "next": "下一个 N", "menu": "回选单 T"}
		for id: String in _buttons():
			var r: Rect2 = _buttons()[id]
			P5Theme.draw_box(self, r.grow(3.0 if _hover == id else 0.0), P5Theme.RED if id == "again" else Color("#3a3136"), 12.0, P5Theme.BLACK, 3.0, P5Theme.CREAM if _hover == id else Color(0, 0, 0, 0))
			draw_string(f, Vector2(r.position.x, r.position.y + 37.0), names[id], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 24, P5Theme.WHITE)
