class_name StageHud
extends CanvasLayer
## 画中世界的界面：第几幅画、拆迁指标、标题卡、Boss 登场卡、选画。

var _flow: StageFlow
var _root: Control
var _title: TitleCard
static var current: StageHud = null
var _toast: Label
var _caption: PanelContainer
var _caption_text: Label
var _caption_tw: Tween
var _pick: PickPanel
var _fade: ColorRect
var _cards: CardPickPanel
var _bounty_card: BountyCard
var _hints: KeyHints


func _ready() -> void:
	layer = 6
	process_mode = Node.PROCESS_MODE_ALWAYS


func setup(flow: StageFlow) -> void:
	current = self
	_flow = flow
	(flow._world.call("get_hud") as Node).call("set_stage_mode")
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bounty_card = BountyCard.new()
	_bounty_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_bounty_card)
	_bounty_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title = TitleCard.new()
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_title)
	_title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_toast = Label.new()
	_toast.add_theme_font_override(&"font", P5Theme.heavy_font())
	_toast.add_theme_font_size_override(&"font_size", 25)
	_toast.add_theme_color_override(&"font_color", P5Theme.WHITE)
	_toast.add_theme_color_override(&"font_outline_color", P5Theme.BLACK)
	_toast.add_theme_constant_override(&"outline_size", 10)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.visible = false
	_root.add_child(_toast)
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.offset_left = -400.0
	_toast.offset_right = 400.0
	_toast.offset_top = 104.0
	_hints = KeyHints.new()
	_root.add_child(_hints)
	_hints.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade = ColorRect.new()
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.color = Color(1, 1, 1, 0)
	_root.add_child(_fade)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## 拆迁指标画在通缉条下面那条黑底上（ConceptHud）
## 新手才有：第一幅画开头那排键帽
func show_key_hints() -> void:
	if not KeyHints.known() and not Keys.touch:
		_hints.begin()


func set_restart_hold(k: float) -> void:
	_hints.hold = k


func set_quota(k: float) -> void:
	(_flow._world.call("get_hud") as Node).call("set_stage_quota", k)


func set_duel(on: bool) -> void:
	_hints.quiet = on
	var hud: Node = _flow._world.call("get_hud")
	if hud.has_method("set_duel_mode"):
		hud.call("set_duel_mode", on)


func is_toasting() -> bool:
	return _toast.visible


func toast(text: String, sec: float = 1.8) -> void:
	_toast.text = text
	# 顶上正挂着 Boss 横幅时往下让一格，两句话不叠在一起
	var bar: BossBarHud = (_flow._world.call("get_hud") as Node).call("get_boss_bar_hud") as BossBarHud
	_toast.offset_top = 146.0 if bar != null and bar.is_banner_active() else 104.0
	_toast.visible = true
	_toast.modulate.a = 1.0
	_toast.scale = Vector2(0.6, 0.6)
	_toast.pivot_offset = Vector2(400.0, 20.0)
	var tw: Tween = _toast.create_tween()
	tw.tween_property(_toast, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(sec)
	tw.tween_property(_toast, "modulate:a", 0.0, 0.3)
	tw.tween_callback(func() -> void: _toast.visible = false)


## 解说字幕：贴在 Boss 血条上面的一张小纸条，不占场子中间
func caption(text: String, sec: float = 2.0) -> void:
	if _caption == null:
		_caption = PanelContainer.new()
		_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("#fff4d6")
		sb.border_color = P5Theme.BLACK
		sb.set_border_width_all(3)
		sb.skew = Vector2(0.10, 0.0)
		sb.shadow_color = Color(0, 0, 0, 0.35)
		sb.shadow_offset = Vector2(4, 4)
		sb.shadow_size = 1
		sb.content_margin_left = 20.0
		sb.content_margin_right = 20.0
		sb.content_margin_top = 3.0
		sb.content_margin_bottom = 5.0
		_caption.add_theme_stylebox_override(&"panel", sb)
		_caption_text = Label.new()
		_caption_text.add_theme_font_override(&"font", P5Theme.heavy_font())
		_caption_text.add_theme_font_size_override(&"font_size", 23)
		_caption_text.add_theme_color_override(&"font_color", Color("#5a1f78"))
		_caption.add_child(_caption_text)
		_root.add_child(_caption)
		_caption.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		_caption.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_caption_text.text = "“%s”" % text
	_caption.reset_size()
	_caption.position = Vector2(minf(660.0, _root.size.x - 452.0 - _caption.size.x) if Keys.touch else 660.0, _root.size.y - 158.0 - _caption.size.y)
	_caption.pivot_offset = Vector2(0.0, _caption.size.y)
	_caption.rotation = -0.018
	_caption.visible = true
	_caption.modulate.a = 1.0
	if _caption_tw != null:
		_caption_tw.kill()
	_caption.scale = Vector2(0.86, 0.86)
	_caption_tw = create_tween()
	_caption_tw.tween_property(_caption, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_caption_tw.tween_interval(sec)
	_caption_tw.tween_property(_caption, "modulate:a", 0.0, 0.2)
	_caption_tw.tween_callback(_caption.hide)


func show_title(big: String, sub: String, rule: String, accent: Color, sec: float) -> void:
	_title.play({"big": big, "sub": sub, "rule": rule, "accent": accent, "boss": null, "cursed": StageRun.cursed}, sec)


func show_warning(small: String, big: String) -> void:
	_title.play({"big": big, "sub": small, "rule": "", "accent": P5Theme.RED, "boss": null, "cursed": false, "slim": true}, 1.4)


func show_boss_card(kind: String, theme: Dictionary, accent: Color) -> void:
	var dir: String = String(ExtraBosses.get_def(kind).get("card", ""))
	var tex: Texture2D = load(dir) as Texture2D if dir != "" and ResourceLoader.exists(dir) else null
	_title.play({"big": String(theme.get("intro_title", kind)), "sub": String(theme.get("intro_line", theme.get("intro_sub", ""))), "rule": "", "accent": accent, "boss": tex, "cursed": false}, 2.6)


func fade_out(col: Color) -> void:
	_fade.color = Color(col.lerp(Color(0.94, 0.92, 0.87), 0.6), 0.0)
	var tw: Tween = _fade.create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.95).set_ease(Tween.EASE_IN)


## 只有一条路、还是最后一幅
static func pick_title(offers: Array[Dictionary]) -> String:
	if String(offers[0]["reward"]) != "none":
		return "接着拆哪一幅？"
	return "最后一幅，小时候画的" if offers.size() == 1 else "最后一幅，拆哪一张？"


func open_pick(offers: Array[Dictionary], done: Callable) -> void:
	_pick = PickPanel.new()
	_root.add_child(_pick)
	_pick.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pick.setup(offers, func(o: Dictionary) -> void:
		get_tree().paused = false
		_pick.queue_free()
		_pick = null
		done.call(o))
	get_tree().paused = true


func get_pick() -> Control:
	return _pick


## 弹三选一的塔罗卡，等玩家选完，返回下标（不拿 = -1）。这段时间游戏暂停
func ask_cards(title: String, sub: String, cards: Array[Dictionary], skip: String) -> int:
	_cards = CardPickPanel.new()
	_root.add_child(_cards)
	_cards.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var got: Array[int] = []
	_cards.setup(title, sub, cards, skip, func(i: int) -> void: got.append(i))
	get_tree().paused = true
	while got.is_empty():
		await get_tree().process_frame
		if not is_inside_tree():
			return -1
	_cards.queue_free()
	_cards = null
	get_tree().paused = false
	return got[0]


func get_card_panel() -> CardPickPanel:
	return _cards


func bind_bounty(b: Bounty) -> void:
	_bounty_card.setup(b, _flow)


# === 悬赏单 ===
class BountyCard extends Control:
	const BOX := Vector2(262.0, 82.0)
	var _b: Bounty
	var _flow: StageFlow
	var _d: Dictionary = {}
	var _t: float = 0.0
	var _end: float = -1.0 # 结束后过了多久；-1 = 还在进行
	var _ok: bool = false
	var _bump: float = 0.0
	var _last_n: int = 0

	func setup(b: Bounty, flow: StageFlow) -> void:
		_b = b
		_flow = flow
		add_to_group(&"no_skin")
		b.posted.connect(func(d: Dictionary) -> void:
			_d = d
			_t = 0.0
			_end = -1.0
			_last_n = 0)
		b.finished.connect(func(ok: bool, _x: Dictionary) -> void:
			_ok = ok
			_end = 0.0)

	func _process(delta: float) -> void:
		if _d.is_empty():
			return
		_t += delta
		_bump = maxf(0.0, _bump - delta * 5.0)
		if int(_d["n"]) != _last_n:
			_last_n = int(_d["n"])
			_bump = 1.0
		if _end >= 0.0:
			_end += delta
			if _end > (2.1 if _ok else 1.1):
				_d = {}
		queue_redraw()

	func _draw() -> void:
		if _d.is_empty() or _flow == null:
			return
		var f: Font = P5Theme.heavy_font()
		var inn: float = 1.0 - pow(1.0 - clampf(_t / 0.3, 0.0, 1.0), 3.0)
		var a: float = 1.0
		var drop: float = 0.0
		if _flow.is_duel() and _end < 0.0:
			a = 0.0 # Boss 战里先收起来，表也停了
		if _end >= 0.0 and not _ok:
			a = clampf(1.1 - _end, 0.0, 1.0)
			drop = 120.0 * _end * _end
		elif _end > 1.7:
			a = clampf((2.1 - _end) / 0.4, 0.0, 1.0)
		if a <= 0.0:
			return
		var o := Vector2(size.x - BOX.x - 20.0 + (1.0 - inn) * 320.0, 92.0 + drop)
		draw_set_transform(o, 0.045 + (0.12 * _end if _end >= 0.0 and not _ok else 0.0), Vector2.ONE * (1.0 + 0.04 * _bump))
		var r := Rect2(Vector2.ZERO, BOX)
		draw_rect(Rect2(Vector2(5.0, 6.0), BOX), Color(0.0, 0.0, 0.0, 0.4 * a))
		draw_rect(r.grow(3.0), Color(P5Theme.BLACK, a))
		draw_rect(r, Color(Color("#f3e7cc"), a))
		draw_colored_polygon(P5Theme.slant(Rect2(-8.0, -11.0, 128.0, 25.0), 7.0), Color(P5Theme.RED if _end < 0.0 or _ok else Color("#6a6460"), a))
		draw_string(f, Vector2(4.0, 7.0), "悬赏 · %s" % _d["name"], HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15, Color(P5Theme.WHITE, a))
		# 奖励：哪张牌、几点
		var tr := Rect2(BOX.x - 54.0, 8.0, 44.0, 64.0)
		draw_rect(tr.grow(2.0), Color(P5Theme.BLACK, a))
		draw_texture_rect(ArcanaDefs.get_thumb(int(_d["arcana"])), tr, false, Color(1.0, 1.0, 1.0, a))
		draw_string_outline(f, tr.position + Vector2(-6.0, 62.0), "+%d" % int(_d["points"]), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 21, 7, Color(P5Theme.BLACK, a))
		draw_string(f, tr.position + Vector2(-6.0, 62.0), "+%d" % int(_d["points"]), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 21, Color(Color("#ffc933"), a))
		draw_string(f, Vector2(12.0, 35.0), String(_d["text"]), HORIZONTAL_ALIGNMENT_LEFT, 190.0, 15, Color(P5Theme.INK, a))
		if _end >= 0.0:
			var s: String = "「%s」+%d 点！" % [ArcanaDefs.get_arcana_def(int(_d["arcana"]))["name"], int(_d["points"])] if _ok else "没赶上"
			draw_string(f, Vector2(12.0, 64.0), s, HORIZONTAL_ALIGNMENT_LEFT, 192.0, 21, Color(P5Theme.RED if _ok else Color("#6a6460"), a))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			return
		# 进度条 + 倒计时
		var left: float = maxf(0.0, float(_d["left"]))
		var hot: bool = left < 6.0
		if int(_d["need"]) > 1:
			var bar := Rect2(12.0, 50.0, 130.0, 14.0)
			draw_rect(bar.grow(2.0), Color(P5Theme.BLACK, a))
			draw_rect(bar, Color(Color("#cbbf9f"), a))
			bar.size.x *= clampf(float(_d["n"]) / float(_d["need"]), 0.0, 1.0)
			draw_rect(bar, Color(P5Theme.RED, a))
			draw_string_outline(f, Vector2(12.0, 62.0), "%d/%d" % [int(_d["n"]), int(_d["need"])], HORIZONTAL_ALIGNMENT_CENTER, 130.0, 13, 5, Color(P5Theme.BLACK, a))
			draw_string(f, Vector2(12.0, 62.0), "%d/%d" % [int(_d["n"]), int(_d["need"])], HORIZONTAL_ALIGNMENT_CENTER, 130.0, 13, Color(P5Theme.WHITE, a))
		else:
			var at: Variant = _b.target_pos()
			if at != null:
				# 只有一个目标的不画进度条，画一个指向它的箭头
				draw_string(f, Vector2(12.0, 64.0), "目标在", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16, Color(P5Theme.INK, a))
				draw_circle(Vector2(86.0, 58.0), 15.0, Color(P5Theme.BLACK, a))
				_arrow(Vector2(86.0, 58.0), at as Vector3, a)
		draw_string(f, Vector2(150.0, 64.0), "%d秒" % ceili(left), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 17 if not hot else 19, Color(P5Theme.RED if hot and fmod(left, 0.5) > 0.25 else P5Theme.INK, a))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	## 指向目标的小箭头
	func _arrow(c: Vector2, at: Vector3, a: float) -> void:
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam == null:
			return
		var from: Vector2 = cam.unproject_position(_flow._player.global_position)
		var v: Vector2 = cam.unproject_position(at) - from
		var d: Vector2 = v.normalized() if v.length() > 1.0 else Vector2.UP
		var n := Vector2(-d.y, d.x)
		draw_colored_polygon(PackedVector2Array([c + d * 13.0, c - d * 9.0 + n * 9.0, c - d * 4.0, c - d * 9.0 - n * 9.0]), Color(Color("#ffc933"), a))


# === 标题卡 / Boss 登场卡 ===
class TitleCard extends Control:
	var _d: Dictionary = {}
	var _t: float = 99.0
	var _dur: float = 0.0

	func play(d: Dictionary, sec: float) -> void:
		# 横幅跟着画风换皮；带 Boss 立绘的那张不换，免得立绘变色
		material = UiSkin.current if d.get("boss") == null else null
		_d = d
		_t = 0.0
		_dur = sec
		visible = true

	func _process(delta: float) -> void:
		if _t > _dur:
			visible = false
			return
		_t += delta
		queue_redraw()

	func _draw() -> void:
		if _t > _dur or _d.is_empty():
			return
		var f: Font = P5Theme.heavy_font()
		var inn: float = clampf(_t / 0.22, 0.0, 1.0)
		inn = 1.0 - pow(1.0 - inn, 3.0)
		var out: float = clampf((_dur - _t) / 0.25, 0.0, 1.0)
		var k: float = minf(inn, out)
		modulate.a = out
		var acc: Color = _d["accent"]
		var tex: Texture2D = _d["boss"]
		var vw: float = size.x
		var big_h: float = 190.0 if tex != null else 118.0
		var y: float = size.y * (0.60 if tex != null else 0.30)
		var off: float = (1.0 - k) * -vw * 0.6
		if bool(_d.get("slim", false)):
			# 战斗中途报招名：顶上窄窄一条，不挡打架的地方
			var c := Vector2(vw * 0.5, size.y * 0.135)
			var words: String = String(_d["big"])
			var ww: float = f.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
			var hw: float = (maxf(ww, 150.0) * 0.5 + 46.0) * k
			draw_colored_polygon(PackedVector2Array([c + Vector2(-hw, -20.0), c + Vector2(hw + 14.0, -26.0), c + Vector2(hw, 24.0), c + Vector2(-hw - 14.0, 30.0)]), Color(0.05, 0.04, 0.05, 0.86))
			draw_line(c + Vector2(-hw - 14.0, 30.0), c + Vector2(hw, 24.0), acc, 4.0)
			draw_string(f, c + Vector2(-ww * 0.5, 14.0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, P5Theme.WHITE)
			var tip: String = String(_d["sub"])
			var sw: float = f.get_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			draw_string_outline(f, c + Vector2(-sw * 0.5, 47.0), tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 6, P5Theme.BLACK)
			draw_string(f, c + Vector2(-sw * 0.5, 47.0), tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, P5Theme.CREAM)
			return
		var band := PackedVector2Array([Vector2(off - 40.0, y + 26.0), Vector2(vw + 40.0 + off, y - 14.0), Vector2(vw + 40.0 + off, y + big_h - 22.0), Vector2(off - 40.0, y + big_h + 18.0)])
		draw_colored_polygon(band, Color(0.05, 0.04, 0.05, 0.92))
		draw_line(band[0], band[1], acc, 7.0)
		draw_line(band[3], band[2], acc, 7.0)
		if tex != null:
			var h: float = 470.0
			var tw: float = h * tex.get_width() / float(tex.get_height())
			var bx: float = vw * 0.73 - tw * 0.5 + (1.0 - k) * 420.0 - _t * 7.0
			var top: float = y + big_h - h + 6.0
			draw_texture_rect(tex, Rect2(bx + 10.0, top + 8.0, tw, h), false, Color(acc, 0.85))
			draw_texture_rect(tex, Rect2(bx, top, tw, h), false)
		var tx: float = (60.0 if tex != null else 0.0) - off * 0.4
		var width: float = vw * 0.55 if tex != null else vw
		var al: int = HORIZONTAL_ALIGNMENT_LEFT if tex != null else HORIZONTAL_ALIGNMENT_CENTER
		var fs: int = 74 if tex != null else 58
		var base: float = y + (112.0 if tex != null else 66.0)
		var big: String = String(_d["big"])
		while f.get_string_size(big, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width - 10.0 and fs > 30:
			fs -= 4
		draw_string_outline(f, Vector2(tx, base), big, al, width, fs, 14, P5Theme.BLACK)
		draw_string(f, Vector2(tx + 3.0, base + 3.0), big, al, width, fs, acc)
		draw_string(f, Vector2(tx, base), big, al, width, fs, P5Theme.WHITE)
		var sub: String = String(_d["sub"])
		var rule: String = String(_d["rule"])
		if sub != "":
			draw_string(f, Vector2(tx, base + 34.0), sub, al, width, 21, acc.lightened(0.25))
		if rule != "":
			var ry: float = y + big_h + 46.0
			draw_string_outline(f, Vector2(0.0, ry), rule, HORIZONTAL_ALIGNMENT_CENTER, vw, 23, 10, P5Theme.BLACK)
			draw_string(f, Vector2(0.0, ry), rule, HORIZONTAL_ALIGNMENT_CENTER, vw, 23, P5Theme.WHITE)
		if bool(_d["cursed"]):
			draw_string_outline(f, Vector2(0.0, y - 22.0), "真迹 · 更难，奖励翻倍", HORIZONTAL_ALIGNMENT_CENTER, vw, 22, 10, P5Theme.BLACK)
			draw_string(f, Vector2(0.0, y - 22.0), "真迹 · 更难，奖励翻倍", HORIZONTAL_ALIGNMENT_CENTER, vw, 22, Color("#ff5a4f"))


# === 选画 ===
class PickPanel extends Control:
	var _offers: Array[Dictionary] = []
	var _done: Callable
	var head: String = ""
	var _hover: int = -1
	var _want: int = -1 # 手机上点早了先记着，能选了就选它
	var _t: float = 0.0
	var _chosen: int = -1
	var _ct: float = 0.0
	var _lift: Array[float] = [0.0, 0.0, 0.0]
	var _covers: Array[Texture2D] = []

	func setup(offers: Array[Dictionary], done: Callable) -> void:
		_offers = offers
		_done = done
		if head == "":
			head = StageHud.pick_title(offers)
		for o: Dictionary in offers:
			_covers.append(WorldDefs.cover(String(o["world"])))
		mouse_filter = Control.MOUSE_FILTER_STOP
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _frame_rect(i: int) -> Rect2:
		var n: int = _offers.size()
		var w: float = 250.0
		var h: float = 375.0
		var gap: float = 96.0
		var total: float = w * n + gap * (n - 1)
		return Rect2(size.x * 0.5 - total * 0.5 + i * (w + gap), 118.0, w, h)

	## 点在哪一幅上。整一列从上到下都算，两幅中间的空当一人一半
	func _at(p: Vector2) -> int:
		for i: int in range(_offers.size()):
			var r: Rect2 = _frame_rect(i)
			if absf(p.x - r.get_center().x) < r.size.x * 0.5 + 48.0 and p.y > 70.0:
				return i
		return -1

	func pick(i: int) -> void:
		if _t < 0.5 and _t > 0.2 and Keys.touch:
			_want = i
		if _chosen >= 0 or _t < 0.5 or i < 0 or i >= _offers.size():
			return
		_chosen = i
		_ct = 0.0
		SFX.play("glass_break", 2.0)

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouse: # 点的时候也重新算：手机上手指没有“悬停”，以前点画常常没反应
			_hover = _at((e as InputEventMouse).position)
		if e is InputEventMouseMotion:
			return
		elif e is InputEventMouseButton and (e as InputEventMouseButton).pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			pick(_hover)
			accept_event()

	func _unhandled_key_input(e: InputEvent) -> void:
		var k: InputEventKey = e as InputEventKey
		if k != null and k.pressed and not k.echo and k.physical_keycode >= KEY_1 and k.physical_keycode <= KEY_3:
			pick(k.physical_keycode - KEY_1)
			get_viewport().set_input_as_handled()

	func _process(delta: float) -> void:
		delta = minf(delta / maxf(Engine.time_scale, 0.01), 0.1) # 按真实时间走：打完 Boss 那会儿是慢动作，跟着变慢的话，牌摆好了也点不动
		_t += delta
		if _want >= 0 and _t >= 0.5:
			pick(_want)
			_want = -1
		for i: int in range(3):
			_lift[i] = move_toward(_lift[i], 1.0 if i == _hover else 0.0, delta * 6.0)
		if _chosen >= 0:
			_ct += delta
			if _ct > 0.75:
				set_process(false)
				_done.call(_offers[_chosen])
				return
		queue_redraw()

	func _text(f: Font, pos: Vector2, s: String, w: float, fs: int, col: Color, ol: int = 0) -> void:
		if ol > 0:
			draw_string_outline(f, pos, s, HORIZONTAL_ALIGNMENT_CENTER, w, fs, ol, P5Theme.BLACK)
		draw_string(f, pos, s, HORIZONTAL_ALIGNMENT_CENTER, w, fs, col)

	func _draw() -> void:
		var f: Font = P5Theme.heavy_font()
		var a: float = clampf(_t / 0.3, 0.0, 1.0)
		# 展厅：深红墙 + 木地板
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.23, 0.05, 0.09, a))
		draw_rect(Rect2(0.0, size.y - 44.0, size.x, 44.0), Color(0.20, 0.11, 0.07, a))
		draw_rect(Rect2(0.0, size.y - 50.0, size.x, 7.0), Color(0.70, 0.50, 0.20, a))
		var single: bool = _offers.size() == 1
		_text(f, Vector2(0.0, 62.0), head, size.x, 44, Color(P5Theme.WHITE, a), 12)
		for i: int in range(_offers.size()):
			var o: Dictionary = _offers[i]
			var def: Dictionary = WorldDefs.get_def(String(o["world"]))
			var born: float = clampf((_t - 0.12 - 0.12 * i) / 0.32, 0.0, 1.0)
			born = 1.0 - pow(1.0 - born, 3.0)
			var r: Rect2 = _frame_rect(i)
			r.position.y += (1.0 - born) * -520.0 - _lift[i] * 12.0
			var shake: float = 0.0
			if _chosen == i:
				shake = sin(_ct * 90.0) * 5.0 * maxf(0.0, 1.0 - _ct * 2.0)
			r.position.x += shake
			# 射灯
			draw_colored_polygon(PackedVector2Array([Vector2(r.get_center().x - 26.0, 0.0), Vector2(r.get_center().x + 26.0, 0.0), Vector2(r.end.x + 60.0, size.y - 44.0), Vector2(r.position.x - 60.0, size.y - 44.0)]), Color(1.0, 0.86, 0.55, (0.05 + 0.07 * _lift[i]) * a))
			var cursed: bool = bool(o.get("cursed", false))
			var gold := Color("#d9a63c") if not cursed else Color("#c8322a")
			draw_rect(r.grow(24.0), Color(0.03, 0.01, 0.02, 0.6))
			draw_rect(r.grow(19.0), gold.darkened(0.35))
			draw_rect(r.grow(16.0), gold)
			draw_rect(r.grow(8.0), gold.lightened(0.25))
			draw_rect(r.grow(5.0), gold.darkened(0.5))
			var tex: Texture2D = _covers[i]
			if tex != null:
				draw_texture_rect(tex, r, false)
			else:
				draw_rect(r, def["bg"])
			if _chosen == i:
				_draw_cracks(r)
			var tx: float = r.position.x - 48.0
			var tw: float = r.size.x + 96.0
			if cursed:
				draw_colored_polygon(P5Theme.slant(Rect2(r.position.x - 30.0, r.position.y - 10.0, 170.0, 30.0), 10.0), P5Theme.BLACK)
				draw_string(f, Vector2(r.position.x - 14.0, r.position.y + 12.0), "真迹 更难 奖励×2", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("#ff6a5a"))
			var y0: float = r.end.y + 54.0
			_text(f, Vector2(tx, y0), "%s%s" % ["" if single else "%d  " % (i + 1), def["name"]], tw, 30, P5Theme.WHITE, 9)
			draw_multiline_string(f, Vector2(tx + 12.0, y0 + 27.0), String(def["rule"]), HORIZONTAL_ALIGNMENT_CENTER, tw - 24.0, 16, 2, P5Theme.CREAM)
			_text(f, Vector2(tx, y0 + 74.0), "关底：%s" % def["boss"], tw, 17, Color("#ff8a7a"), 6)
			if String(o["reward"]) != "none":
				_text(f, Vector2(tx, y0 + 98.0), "奖励：%s" % StageRun.reward_name(String(o["reward"])), tw, 16, Color("#ffd76a"), 6)

	func _draw_cracks(r: Rect2) -> void:
		var c: Vector2 = r.get_center() + Vector2(14.0, -20.0)
		var k: float = clampf(_ct / 0.18, 0.0, 1.0)
		for i: int in range(13):
			var ang: float = TAU * i / 13.0 + sin(i * 7.3) * 0.18
			var len: float = 330.0 * k
			var p0: Vector2 = c
			for j: int in range(5):
				var p1: Vector2 = c + Vector2.from_angle(ang + sin(i * 3.1 + j * 2.2) * 0.13) * len * (j + 1) / 5.0
				if not r.has_point(p1):
					break
				draw_line(p0, p1, Color(0.02, 0.02, 0.03, 0.85), 5.0 - j * 0.7)
				draw_line(p0 + Vector2(1.5, -1.5), p1 + Vector2(1.5, -1.5), Color(1, 1, 1, 0.8), 1.4)
				p0 = p1
		if _ct > 0.2:
			draw_circle(c, (_ct - 0.2) * 640.0, Color(1.0, 0.98, 0.92, clampf((_ct - 0.2) * 1.9, 0.0, 1.0)))
