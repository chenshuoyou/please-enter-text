extends CanvasLayer
signal finished()

const P5_RED := Color(0.843, 0.078, 0.102)
const P5_CREAM := Color(0.949, 0.890, 0.741)
const P5_BLACK := Color(0.055, 0.047, 0.055)
const P5_WHITE := Color(0.98, 0.97, 0.94)


class P5SettingsTagButton extends Button:
	var _font: Font = null

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_font = P5Theme.heavy_font()
		var empty := StyleBoxEmpty.new()
		add_theme_stylebox_override(&"normal", empty)
		add_theme_stylebox_override(&"hover", empty)
		add_theme_stylebox_override(&"pressed", empty)
		add_theme_stylebox_override(&"focus", empty)
		add_theme_color_override(&"font_color", Color(0, 0, 0, 0))
		add_theme_color_override(&"font_hover_color", Color(0, 0, 0, 0))
		add_theme_color_override(&"font_pressed_color", Color(0, 0, 0, 0))
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _draw() -> void:
		var f: Font = _font if _font != null else P5Theme.heavy_font()
		var hov: bool = is_hovered()
		var r := Rect2(4.0, 3.0, size.x - 10.0, size.y - 8.0)
		var slant: float = 8.0
		var shadow_col: Color = P5_CREAM if hov else P5_RED
		var fill_col: Color = P5_RED if hov else P5_BLACK
		draw_colored_polygon(P5Theme.slant(Rect2(r.position + Vector2(3.0, 3.0), r.size), slant), shadow_col)
		draw_colored_polygon(P5Theme.slant(r.grow(3.0), slant + 0.8), P5_BLACK)
		draw_colored_polygon(P5Theme.slant(r.grow(1.4), slant + 0.4), P5_CREAM)
		draw_colored_polygon(P5Theme.slant(r, slant), fill_col)
		var fs: int = 13
		var tsz: Vector2 = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs)
		var pos := Vector2((size.x - tsz.x) * 0.5, size.y * 0.5 + 4.5)
		draw_string_outline(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, 4, P5_BLACK)
		draw_string(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, P5_WHITE if hov else P5_CREAM)


var _settings_tag_btn: Button
var _panel: Control
var _fields: Array[SpinBox] = []
var _error: Label
var _save_btn: PoincareChoiceUI.P5ChoiceButton
var _skip_btn: PoincareChoiceUI.P5ChoiceButton
var _was_paused := false


func _ready() -> void:
	layer = 25
	process_mode = Node.PROCESS_MODE_ALWAYS
	var settings := P5SettingsTagButton.new()
	settings.text = "设置 · 生日"
	settings.position = Vector2(1078, 6)
	settings.size = Vector2(114, 32)
	settings.pressed.connect(open)
	add_child(settings)
	_settings_tag_btn = settings

	_panel = PoincareChoiceUI.P5ChoiceBackdrop.new()
	add_child(_panel)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var card := PoincareChoiceUI.P5SkewCard.new()
	card.custom_minimum_size = Vector2(620.0, 0.0)
	center.add_child(card)

	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 16)
	card.add_child(box)

	var tag := PoincareChoiceUI.P5TagRibbon.new()
	tag.text = "BIRTHDAY · PROFILE"
	box.add_child(tag)

	var title := PoincareChoiceUI.P5TiltedTitle.new()
	title.text = "你的生日？"
	title.font_size = 44
	box.add_child(title)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 14)
	box.add_child(row)

	var font: Font = P5Theme.heavy_font()
	for i in 3:
		var field := SpinBox.new()
		field.min_value = 1920 if i == 0 else 1
		field.max_value = 2050 if i == 0 else (12 if i == 1 else 31)
		field.value = [2000, 1, 1][i]
		field.suffix = [" 年", " 月", " 日"][i]
		field.custom_minimum_size = Vector2(166.0, 50.0)
		_style_spinbox(field, font)
		row.add_child(field)
		_fields.append(field)

	_error = Label.new()
	_error.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_error.text = "仅保存在本机，用于生日礼物与春节生肖。"
	_error.add_theme_font_override(&"font", font)
	_error.add_theme_font_size_override(&"font_size", 17)
	_error.add_theme_color_override(&"font_color", P5_CREAM)
	_error.add_theme_color_override(&"font_outline_color", P5_BLACK)
	_error.add_theme_constant_override(&"outline_size", 4)
	box.add_child(_error)

	_save_btn = PoincareChoiceUI.P5ChoiceButton.new()
	_save_btn.text = "保存生日"
	_save_btn.custom_minimum_size = Vector2(520.0, 58.0)
	_save_btn.is_active_choice = true
	_save_btn.mouse_entered.connect(func():
		_save_btn.is_active_choice = true
		if is_instance_valid(_skip_btn):
			_skip_btn.is_active_choice = false
	)
	_save_btn.pressed.connect(_save.bind(false))
	box.add_child(_save_btn)

	_skip_btn = PoincareChoiceUI.P5ChoiceButton.new()
	_skip_btn.text = "稍后再说"
	_skip_btn.custom_minimum_size = Vector2(520.0, 58.0)
	_skip_btn.is_active_choice = false
	_skip_btn.mouse_entered.connect(func():
		_save_btn.is_active_choice = false
		_skip_btn.is_active_choice = true
	)
	_skip_btn.pressed.connect(_save.bind(true))
	box.add_child(_skip_btn)

	_panel.hide()


func _style_spinbox(field: SpinBox, font: Font) -> void:
	var le: LineEdit = field.get_line_edit()
	if le == null:
		return
	le.alignment = HORIZONTAL_ALIGNMENT_CENTER
	le.add_theme_font_override(&"font", font)
	le.add_theme_font_size_override(&"font_size", 20)
	le.add_theme_color_override(&"font_color", P5_WHITE)
	le.add_theme_color_override(&"font_selected_color", P5_BLACK)
	le.add_theme_color_override(&"selection_color", P5_CREAM)
	var normal_sb := StyleBoxFlat.new()
	normal_sb.bg_color = Color(0.09, 0.08, 0.09, 0.98)
	normal_sb.border_color = P5_CREAM
	normal_sb.set_border_width_all(3)
	normal_sb.set_corner_radius_all(0)
	normal_sb.skew = Vector2(0.14, 0.0)
	normal_sb.content_margin_left = 10.0
	normal_sb.content_margin_right = 10.0
	normal_sb.content_margin_top = 6.0
	normal_sb.content_margin_bottom = 6.0
	normal_sb.shadow_color = P5_RED
	normal_sb.shadow_size = 1
	normal_sb.shadow_offset = Vector2(4.0, 4.0)
	var focus_sb: StyleBoxFlat = normal_sb.duplicate() as StyleBoxFlat
	focus_sb.border_color = P5_RED
	focus_sb.bg_color = Color(0.14, 0.05, 0.06, 0.98)
	le.add_theme_stylebox_override(&"normal", normal_sb)
	le.add_theme_stylebox_override(&"focus", focus_sb)
	le.add_theme_stylebox_override(&"read_only", normal_sb)


func set_floating_button_visible(vis: bool) -> void:
	if is_instance_valid(_settings_tag_btn):
		_settings_tag_btn.visible = vis


func is_open() -> bool:
	return is_instance_valid(_panel) and _panel.visible


func open() -> void:
	_was_paused = get_tree().paused
	if not Birthday.birthday.is_empty():
		_fields[0].value = Birthday.birthday.year
		_fields[1].value = Birthday.birthday.month
		_fields[2].value = Birthday.birthday.day
	_error.text = "仅保存在本机，用于生日礼物与春节生肖。"
	_error.add_theme_color_override(&"font_color", P5_CREAM)
	_save_btn.is_active_choice = true
	_skip_btn.is_active_choice = false
	_panel.show()
	get_tree().paused = true


func _save(skip: bool) -> void:
	if not Birthday.save_birthday(int(_fields[0].value), int(_fields[1].value), int(_fields[2].value), skip):
		_error.text = "日期无效或保存失败，请检查后重试。"
		_error.add_theme_color_override(&"font_color", P5_RED)
		return
	_panel.hide()
	get_tree().paused = _was_paused
	finished.emit()
