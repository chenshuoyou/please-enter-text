class_name PoincareChoiceUI
extends CanvasLayer
## 庞加莱回归定理弹窗（P5 红黑米白剪纸斜切风）：
## - 【1 · 回到过去】录像带倒带回到倒计时剩 5 秒，所有状态恢复（每局仅一次）
## - 【2 · 从零开始】接受归零，获得稀有卡「零的觉醒」（之后成长翻倍）

signal rewind_chosen()
signal accept_zero_chosen()
signal choice_opened()

const P5_RED := Color(0.843, 0.078, 0.102)
const P5_CREAM := Color(0.949, 0.890, 0.741)
const P5_BLACK := Color(0.055, 0.047, 0.055)
const P5_WHITE := Color(0.98, 0.97, 0.94)


class P5ChoiceBackdrop extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		resized.connect(queue_redraw)

	func _draw() -> void:
		var vp: Vector2 = size
		draw_rect(Rect2(Vector2.ZERO, vp), Color(0.03, 0.02, 0.03, 0.82), true)
		# 左上与右下 P5 斜切猩红装饰带 + 半调网点
		var tl_slash := PackedVector2Array([
			Vector2(0.0, 0.0),
			Vector2(vp.x * 0.34, 0.0),
			Vector2(vp.x * 0.16, vp.y * 0.24),
			Vector2(0.0, vp.y * 0.30),
		])
		draw_colored_polygon(tl_slash, Color(P5_RED.r, P5_RED.g, P5_RED.b, 0.28))
		var br_slash := PackedVector2Array([
			Vector2(vp.x, vp.y),
			Vector2(vp.x * 0.66, vp.y),
			Vector2(vp.x * 0.84, vp.y * 0.76),
			Vector2(vp.x, vp.y * 0.70),
		])
		draw_colored_polygon(br_slash, Color(P5_RED.r, P5_RED.g, P5_RED.b, 0.28))
		P5Theme.draw_halftone(self, Rect2(14.0, 14.0, 170.0, 110.0), Color(P5_RED.r, P5_RED.g, P5_RED.b, 0.22), 9.0, 2.0)
		P5Theme.draw_halftone(self, Rect2(vp.x - 184.0, vp.y - 124.0, 170.0, 110.0), Color(P5_RED.r, P5_RED.g, P5_RED.b, 0.22), 9.0, 2.0)


class P5SkewCard extends MarginContainer:
	var slant_px: float = 20.0

	func _ready() -> void:
		add_theme_constant_override(&"margin_left", 44)
		add_theme_constant_override(&"margin_right", 44)
		add_theme_constant_override(&"margin_top", 30)
		add_theme_constant_override(&"margin_bottom", 32)
		resized.connect(queue_redraw)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var s: float = slant_px
		# 1. 错位旋转的猩红剪纸背板 + 黑边 + 网点
		var back_r := Rect2(r.position + Vector2(14.0, 13.0), r.size)
		var back_outer := _tilted_slant(back_r.grow(5.0), s + 3.0, deg_to_rad(-1.35))
		var back_inner := _tilted_slant(back_r, s + 2.0, deg_to_rad(-1.35))
		draw_colored_polygon(back_outer, P5_BLACK)
		draw_colored_polygon(back_inner, P5_RED)
		# 在右缘与底缘猩红露边处叠加网点
		P5Theme.draw_halftone(self, Rect2(r.end.x - 6.0, r.position.y + 18.0, 24.0, r.size.y - 24.0), Color(P5_BLACK.r, P5_BLACK.g, P5_BLACK.b, 0.36), 6.0, 1.5)
		P5Theme.draw_halftone(self, Rect2(r.position.x + 18.0, r.end.y - 2.0, r.size.x - 24.0, 20.0), Color(P5_BLACK.r, P5_BLACK.g, P5_BLACK.b, 0.36), 6.0, 1.5)

		# 2. 主卡片粗黑外框
		draw_colored_polygon(P5Theme.slant(r.grow(9.0), s + 2.0), P5_BLACK)
		# 3. 米白粗描边
		draw_colored_polygon(P5Theme.slant(r.grow(4.5), s + 1.0), P5_CREAM)
		# 4. 内黑底卡片
		var card_poly: PackedVector2Array = P5Theme.slant(r, s)
		draw_colored_polygon(card_poly, Color(P5_BLACK.r, P5_BLACK.g, P5_BLACK.b, 0.98))

		# 5. 卡片左上角猩红斜切装饰角块 + 右下角斜条
		var top_accent := PackedVector2Array([
			card_poly[0],
			card_poly[0].lerp(card_poly[1], 0.34),
			card_poly[0].lerp(card_poly[1], 0.24) + Vector2(0.0, 44.0),
			card_poly[0].lerp(card_poly[3], 0.26),
		])
		draw_colored_polygon(top_accent, Color(P5_RED.r, P5_RED.g, P5_RED.b, 0.88))
		P5Theme.draw_halftone(self, Rect2(r.position.x + s + 4.0, r.position.y + 4.0, r.size.x * 0.22, 34.0), Color(P5_BLACK.r, P5_BLACK.g, P5_BLACK.b, 0.26), 6.0, 1.4)

		var bot_accent := PackedVector2Array([
			card_poly[2],
			card_poly[2].lerp(card_poly[3], 0.26),
			card_poly[2].lerp(card_poly[3], 0.18) - Vector2(0.0, 26.0),
			card_poly[2].lerp(card_poly[1], 0.16),
		])
		draw_colored_polygon(bot_accent, Color(P5_RED.r, P5_RED.g, P5_RED.b, 0.85))

		# 6. 顶边细红装饰线
		draw_line(card_poly[0] + Vector2(6.0, 6.0), card_poly[1] + Vector2(-12.0, 6.0), P5_RED, 3.0)

	static func _tilted_slant(r: Rect2, s: float, angle: float) -> PackedVector2Array:
		var poly: PackedVector2Array = P5Theme.slant(r, s)
		var c: Vector2 = r.get_center()
		var out := PackedVector2Array()
		for pt: Vector2 in poly:
			out.append(c + (pt - c).rotated(angle))
		return out


class P5TagRibbon extends Control:
	var text: String = "" :
		set(v):
			text = v
			queue_redraw()
	var _font: Font = null

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(0.0, 32.0)
		_font = P5Theme.heavy_font()

	func _draw() -> void:
		if text.is_empty():
			return
		var f: Font = _font if _font != null else P5Theme.heavy_font()
		var fs: int = 14
		var tsz: Vector2 = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs)
		var w: float = tsz.x + 36.0
		var h: float = 26.0
		var cx: float = size.x * 0.5
		var cy: float = size.y * 0.5
		var rect := Rect2(-w * 0.5, -h * 0.5, w, h)
		draw_set_transform(Vector2(cx, cy), deg_to_rad(-1.6), Vector2.ONE)
		draw_colored_polygon(P5Theme.slant(Rect2(rect.position + Vector2(4.0, 4.0), rect.size), 9.0), P5_RED)
		draw_colored_polygon(P5Theme.slant(rect.grow(3.0), 9.5), P5_BLACK)
		draw_colored_polygon(P5Theme.slant(rect, 9.0), P5_CREAM)
		draw_string(f, Vector2(-tsz.x * 0.5, 5.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, P5_BLACK)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


class P5TiltedTitle extends Control:
	var text: String = "" :
		set(v):
			text = v
			queue_redraw()
	var font_size: int = 44
	var tilt_deg: float = -2.2
	var _font: Font = null

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(0.0, 62.0)
		_font = P5Theme.heavy_font()

	func _draw() -> void:
		if text.is_empty():
			return
		var f: Font = _font if _font != null else P5Theme.heavy_font()
		var tsz: Vector2 = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
		var max_w: float = maxf(size.x - 24.0, 200.0)
		var sc: float = minf(1.0, max_w / maxf(tsz.x, 1.0))
		var center := Vector2(size.x * 0.5, size.y * 0.5)
		draw_set_transform(center, deg_to_rad(tilt_deg), Vector2(sc, sc))
		# 标题下方斜切红条底衬
		var under_w: float = tsz.x * 0.86
		var under_r := Rect2(-under_w * 0.5 + 8.0, 10.0, under_w, 12.0)
		draw_colored_polygon(P5Theme.slant(under_r, 12.0), P5_RED)
		# 红底错位影 + 粗黑描边 + 粗体白字
		var pos := Vector2(-tsz.x * 0.5, font_size * 0.34)
		draw_string_outline(f, pos + Vector2(4.0, 4.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, 10, P5_RED)
		draw_string_outline(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, 11, P5_BLACK)
		draw_string(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, P5_WHITE)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


class P5ChoiceButton extends Button:
	var is_active_choice: bool = false :
		set(v):
			if is_active_choice != v:
				is_active_choice = v
				queue_redraw()
	var key_badge: String = ""
	var _anim_t: float = 0.0
	var _hover_scale: float = 1.0
	var _font: Font = null

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		custom_minimum_size = Vector2(620.0, 62.0)
		_font = P5Theme.heavy_font()
		var empty := StyleBoxEmpty.new()
		add_theme_stylebox_override(&"normal", empty)
		add_theme_stylebox_override(&"hover", empty)
		add_theme_stylebox_override(&"pressed", empty)
		add_theme_stylebox_override(&"disabled", empty)
		add_theme_stylebox_override(&"focus", empty)
		add_theme_color_override(&"font_color", Color(0, 0, 0, 0))
		add_theme_color_override(&"font_hover_color", Color(0, 0, 0, 0))
		add_theme_color_override(&"font_pressed_color", Color(0, 0, 0, 0))
		add_theme_color_override(&"font_disabled_color", Color(0, 0, 0, 0))
		add_theme_color_override(&"font_focus_color", Color(0, 0, 0, 0))
		mouse_entered.connect(func(): queue_redraw())
		mouse_exited.connect(func(): queue_redraw())

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_anim_t += delta
		var selected: bool = (is_active_choice or is_hovered()) and not disabled
		var target_scale: float = 1.045 if selected else 1.0
		_hover_scale = lerpf(_hover_scale, target_scale, minf(1.0, delta * 18.0))
		if selected or absf(_hover_scale - 1.0) > 0.002:
			queue_redraw()

	func _draw() -> void:
		var f: Font = _font if _font != null else P5Theme.heavy_font()
		var selected: bool = (is_active_choice or is_hovered()) and not disabled
		var jitter := Vector2.ZERO
		var rot: float = 0.0
		if selected:
			jitter = Vector2(sin(_anim_t * 42.0) * 1.8, cos(_anim_t * 53.0) * 1.1)
			rot = deg_to_rad(-1.1 + sin(_anim_t * 28.0) * 0.35)
		var center: Vector2 = size * 0.5
		var w: float = size.x - 16.0
		var h: float = size.y - 10.0
		var r := Rect2(-w * 0.5, -h * 0.5, w, h)
		var slant: float = 16.0

		draw_set_transform(center + jitter, rot, Vector2(_hover_scale, _hover_scale))
		if disabled:
			draw_colored_polygon(P5Theme.slant(r.grow(3.5), slant + 1.0), P5_BLACK)
			draw_colored_polygon(P5Theme.slant(r, slant), Color(0.16, 0.15, 0.16, 0.92))
		elif selected:
			# 选中态：猩红主底 + 米白粗框 + 粗黑外边 + 米白错位影（红/黑反色高亮）
			draw_colored_polygon(P5Theme.slant(Rect2(r.position + Vector2(6.0, 6.0), r.size), slant), P5_CREAM)
			draw_colored_polygon(P5Theme.slant(r.grow(5.5), slant + 1.5), P5_BLACK)
			draw_colored_polygon(P5Theme.slant(r.grow(2.5), slant + 0.8), P5_CREAM)
			draw_colored_polygon(P5Theme.slant(r, slant), P5_RED)
			# 左侧黑色斜条箭头区
			var left_cut := PackedVector2Array([
				Vector2(r.position.x + slant, r.position.y),
				Vector2(r.position.x + slant + 44.0, r.position.y),
				Vector2(r.position.x + 44.0, r.end.y),
				Vector2(r.position.x, r.end.y),
			])
			draw_colored_polygon(left_cut, P5_BLACK)
			# 跳动白色小三角 ▶
			var ax: float = r.position.x + 24.0 + sin(_anim_t * 16.0) * 3.0
			var tri := PackedVector2Array([
				Vector2(ax - 5.0, -7.0),
				Vector2(ax + 7.0, 0.0),
				Vector2(ax - 5.0, 7.0),
			])
			draw_colored_polygon(tri, P5_CREAM)
		else:
			# 未选中态：纯黑主底 + 猩红错位影 + 米白描边 + 左侧红条（与选中态红/黑反色）
			draw_colored_polygon(P5Theme.slant(Rect2(r.position + Vector2(5.0, 5.0), r.size), slant), P5_RED)
			draw_colored_polygon(P5Theme.slant(r.grow(4.5), slant + 1.0), P5_BLACK)
			draw_colored_polygon(P5Theme.slant(r.grow(2.0), slant + 0.5), P5_CREAM)
			draw_colored_polygon(P5Theme.slant(r, slant), P5_BLACK)
			var left_bar := PackedVector2Array([
				Vector2(r.position.x + slant, r.position.y),
				Vector2(r.position.x + slant + 14.0, r.position.y),
				Vector2(r.position.x + 14.0, r.end.y),
				Vector2(r.position.x, r.end.y),
			])
			draw_colored_polygon(left_bar, P5_RED)

		# 按钮文字（粗体白字 + 粗黑描边，过长自动微缩）
		var fs: int = 20
		var tsz: Vector2 = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs)
		var avail_w: float = w - 82.0
		var ts: float = minf(1.0, avail_w / maxf(tsz.x, 1.0))
		var text_x_off: float = 14.0 if selected else 4.0
		var text_col: Color = Color(0.55, 0.52, 0.50) if disabled else (P5_WHITE if selected else P5_CREAM)
		draw_set_transform(center + jitter + Vector2(text_x_off, 0.0), rot, Vector2(_hover_scale * ts, _hover_scale * ts))
		var tpos := Vector2(-tsz.x * 0.5, fs * 0.35)
		draw_string_outline(f, tpos, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, 6, P5_BLACK)
		draw_string(f, tpos, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, text_col)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


var _backdrop: Control = null
var _card: P5SkewCard = null
var _vbox: VBoxContainer = null
var _tag_ribbon: P5TagRibbon = null
var _title_view: P5TiltedTitle = null
var _desc_label: Label = null
var _rewind_btn: P5ChoiceButton = null
var _zero_btn: P5ChoiceButton = null
var _is_open: bool = false
var _can_rewind: bool = true
var _selected_index: int = 0


func _ready() -> void:
	layer = 19
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build_ui()


func is_open() -> bool:
	return _is_open


func open_choice(can_rewind: bool) -> void:
	_can_rewind = can_rewind
	if _rewind_btn != null:
		_rewind_btn.disabled = not can_rewind
		_rewind_btn.text = "【1】回到过去（倒带回 T-5 秒，恢复全部装备与损失）" if can_rewind else "【1】回到过去（本局已使用过一次）"
	_set_selected_index(0 if can_rewind else 1)
	_is_open = true
	visible = true
	FX.force_restore_time_scale()
	get_tree().paused = true
	SFX.play("item_popup", 1.5)
	choice_opened.emit()


func choose_rewind() -> void:
	if not _is_open or not _can_rewind:
		return
	_close()
	rewind_chosen.emit()


func choose_accept_zero() -> void:
	if not _is_open:
		return
	_close()
	accept_zero_chosen.emit()


func _close() -> void:
	_is_open = false
	visible = false
	if is_inside_tree():
		get_tree().paused = false


func _set_selected_index(idx: int) -> void:
	if idx == 0 and not _can_rewind:
		idx = 1
	_selected_index = clampi(idx, 0, 1)
	if _rewind_btn != null:
		_rewind_btn.is_active_choice = (_selected_index == 0 and _can_rewind)
	if _zero_btn != null:
		_zero_btn.is_active_choice = (_selected_index == 1)


func _build_ui() -> void:
	var font: Font = P5Theme.heavy_font()

	_backdrop = P5ChoiceBackdrop.new()
	add_child(_backdrop)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_card = P5SkewCard.new()
	_card.custom_minimum_size = Vector2(740.0, 0.0)
	center.add_child(_card)

	_vbox = VBoxContainer.new()
	_vbox.add_theme_constant_override(&"separation", 14)
	_card.add_child(_vbox)

	_tag_ribbon = P5TagRibbon.new()
	_tag_ribbon.text = "POINCARÉ RECURRENCE THEOREM"
	_vbox.add_child(_tag_ribbon)

	_title_view = P5TiltedTitle.new()
	_title_view.text = "庞加莱回归定理"
	_vbox.add_child(_title_view)

	_desc_label = Label.new()
	_desc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_label.text = "“系统终将回到无限接近初始的状态——要回到过去吗？”"
	_desc_label.add_theme_font_override(&"font", font)
	_desc_label.add_theme_font_size_override(&"font_size", 20)
	_desc_label.add_theme_color_override(&"font_color", P5_CREAM)
	_desc_label.add_theme_color_override(&"font_outline_color", P5_BLACK)
	_desc_label.add_theme_constant_override(&"outline_size", 5)
	_vbox.add_child(_desc_label)

	_rewind_btn = _make_choice_button(
		font,
		"【1】回到过去（倒带回 T-5 秒，恢复全部装备与损失）",
		P5_RED,
		P5_CREAM
	)
	_rewind_btn.is_active_choice = true
	_rewind_btn.mouse_entered.connect(func(): _set_selected_index(0))
	_rewind_btn.pressed.connect(choose_rewind)
	_vbox.add_child(_rewind_btn)

	_zero_btn = _make_choice_button(
		font,
		"【2】从零开始（接受归零，获得稀有卡「零的觉醒」：成长翻倍！）",
		P5_BLACK,
		P5_CREAM
	)
	_zero_btn.is_active_choice = false
	_zero_btn.mouse_entered.connect(func(): _set_selected_index(1))
	_zero_btn.pressed.connect(choose_accept_zero)
	_vbox.add_child(_zero_btn)


func _make_choice_button(_font: Font, txt: String, _bg: Color, _border: Color) -> P5ChoiceButton:
	var btn := P5ChoiceButton.new()
	btn.text = txt
	return btn


func _unhandled_input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo:
			if ke.physical_keycode == KEY_1 or ke.physical_keycode == KEY_KP_1:
				if _can_rewind:
					get_viewport().set_input_as_handled()
					choose_rewind()
			elif ke.physical_keycode == KEY_2 or ke.physical_keycode == KEY_KP_2:
				get_viewport().set_input_as_handled()
				choose_accept_zero()
			elif ke.physical_keycode == KEY_UP or ke.physical_keycode == KEY_W:
				get_viewport().set_input_as_handled()
				_set_selected_index(0)
			elif ke.physical_keycode == KEY_DOWN or ke.physical_keycode == KEY_S:
				get_viewport().set_input_as_handled()
				_set_selected_index(1)
			elif ke.physical_keycode == KEY_ENTER or ke.physical_keycode == KEY_KP_ENTER or ke.physical_keycode == KEY_SPACE:
				get_viewport().set_input_as_handled()
				if _selected_index == 0 and _can_rewind:
					choose_rewind()
				else:
					choose_accept_zero()
