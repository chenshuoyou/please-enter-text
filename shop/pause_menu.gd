class_name PauseMenu
extends CanvasLayer

# 三页暂停菜单（P5 红黑米白剪报风格，使用 P5Kit / P5Plate / P5Theme）：
# - Esc 打开/关闭（get_tree().paused = true），三选一、开塔罗牌、结算、Boss 求饶打开时不响应
# - Q/E 或点击顶部页签切换三页：
#   0. 状态：主角立绘、血量、六项基础属性等级与实际数值、武器、招式、闪避、本局拿到的所有牌（缩略+悬停看说明）
#   1. 67 商店：左侧健身角（花钱练）+ 右侧胖蜘蛛侠 67 商店
#   2. 设置：总音量、音乐音量、音效音量、全屏开关、生日入口（搬进来）、退出游戏（原 Esc 退出移到此）

signal menu_opened(tab_idx: int)
signal menu_closed()
signal tab_changed(tab_idx: int)

const TAB_STATUS: int = 0
const TAB_SHOP: int = 1
const TAB_SETTINGS: int = 2
const TAB_NAMES: Array[String] = ["状态", "67 商店", "设置"]

const TEX_PORTRAIT_BASE: Texture2D = preload("res://ui/portrait/chiyu_base.png")

var _world: Node = null
var _player: Node = null
var _birthday_prompt: Node = null

var _is_open: bool = false
var _current_tab: int = TAB_STATUS

var _root: Control = null
var _tab_buttons: Array[Button] = []
var _pages: Array[Control] = []

# 状态页控件
var _status_hp_bar: ProgressBar = null
var _status_hp_label: Label = null
var _status_meta_label: Label = null
var _status_stats_box: VBoxContainer = null
var _status_equip_label: RichTextLabel = null
var _status_cards_grid: GridContainer = null
var _status_tree: UpgradeTreeView = null
var _status_right_btns: Array[Button] = []
var _status_right_pages: Array[Control] = []
var _status_hover_title: Label = null
var _status_hover_sub: Label = null
var _status_hover_desc: Label = null

# 67 商店页
var _shop_view: Shop67View = null

# 设置页控件
var _master_slider: HSlider = null
var _master_val_lbl: Label = null
var _music_slider: HSlider = null
var _music_val_lbl: Label = null
var _sfx_slider: HSlider = null
var _sfx_val_lbl: Label = null
var _fullscreen_btn: CheckButton = null
var _fresh_btn: CheckButton = null
var _birthday_value_lbl: Label = null
var _syncing_settings_ui: bool = false
var _front: Control = null # 盖在菜单上面的按键页或确认框


func _init() -> void:
	layer = 22
	process_mode = Node.PROCESS_MODE_ALWAYS


func setup(world: Node, player: Node, birthday_prompt: Node = null) -> void:
	_world = world
	_player = player
	_birthday_prompt = birthday_prompt
	if _shop_view != null:
		_shop_view.setup_refs(_world, _player)


func set_birthday_prompt(prompt: Node) -> void:
	_birthday_prompt = prompt
	if is_instance_valid(_birthday_prompt) and _birthday_prompt.has_signal("finished"):
		if not _birthday_prompt.is_connected(&"finished", _on_birthday_finished):
			_birthday_prompt.connect(&"finished", _on_birthday_finished)


func _ready() -> void:
	layer = 22
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build_ui()
	if _shop_view != null:
		_shop_view.setup_refs(_world, _player)
	if not RunState.run_finished.is_connected(_on_run_finished):
		RunState.run_finished.connect(_on_run_finished)


func _exit_tree() -> void:
	if _is_open and is_inside_tree():
		get_tree().paused = false
	if RunState.run_finished.is_connected(_on_run_finished):
		RunState.run_finished.disconnect(_on_run_finished)


func is_open() -> bool:
	return _is_open


func get_current_tab() -> int:
	return _current_tab


func get_shop_view() -> Shop67View:
	return _shop_view


func get_escape_block_reason() -> String:
	if _is_open:
		return ""
	if RunState.run_ended:
		return "run_ended"
	if is_instance_valid(_world):
		var res_scr: Variant = _world.get("_result_screen")
		if is_instance_valid(res_scr) and res_scr is CanvasLayer and (res_scr as CanvasLayer).visible:
			return "result_screen"
		if _world.has_method("get_item_choice_ui"):
			var ic: Node = _world.call("get_item_choice_ui") as Node
			if is_instance_valid(ic) and ic.has_method("is_open") and bool(ic.call("is_open")):
				return "item_choice"
		if _world.has_method("get_tarot_overlay"):
			var tarot: Node = _world.call("get_tarot_overlay") as Node
			if is_instance_valid(tarot) and tarot.has_method("is_playing") and bool(tarot.call("is_playing")):
				return "tarot_overlay"
		if _world.has_method("get_poincare_ui"):
			var poinc: Node = _world.call("get_poincare_ui") as Node
			if is_instance_valid(poinc) and poinc.has_method("is_open") and bool(poinc.call("is_open")):
				return "poincare"
		var nailong: Variant = _world.get("_active_nailong_boss")
		if is_instance_valid(nailong):
			var n_choice: Variant = nailong.get("choice")
			if is_instance_valid(n_choice) and n_choice.has_method("is_open") and bool(n_choice.call("is_open")):
				return "nailong_choice"
		if _world.has_method("is_birthday_prompt_open") and bool(_world.call("is_birthday_prompt_open")):
			return "birthday_prompt"
	return ""


func can_open_from_escape() -> bool:
	return get_escape_block_reason().is_empty()


func toggle_from_escape() -> bool:
	if _is_open:
		close_menu()
		return true
	if not can_open_from_escape():
		return false
	open_menu(_current_tab, false)
	return true


func open_menu(tab_idx: int = -1, bypass_guard: bool = false) -> bool:
	if not bypass_guard and not _is_open and not can_open_from_escape():
		return false
	if tab_idx >= 0 and tab_idx < TAB_NAMES.size():
		_current_tab = tab_idx
	_is_open = true
	visible = true
	if is_inside_tree():
		get_tree().paused = true
	switch_tab(_current_tab)
	SFX.play("item_popup", -3.0)
	menu_opened.emit(_current_tab)
	return true


func close_menu() -> void:
	if not _is_open:
		return
	if is_instance_valid(_front):
		_front.queue_free()
		_front = null
	_is_open = false
	visible = false
	if is_inside_tree():
		get_tree().paused = false
	SFX.play("card_flip", -4.0)
	menu_closed.emit()


func switch_tab(tab_idx: int) -> void:
	_current_tab = posmod(tab_idx, TAB_NAMES.size())
	for i: int in range(_pages.size()):
		_pages[i].visible = (i == _current_tab)
	for i: int in range(_tab_buttons.size()):
		_update_tab_button_style(_tab_buttons[i], i == _current_tab)
	if _current_tab == TAB_STATUS:
		refresh_status_page()
	elif _current_tab == TAB_SHOP and _shop_view != null:
		_shop_view.open_view()
	elif _current_tab == TAB_SETTINGS:
		refresh_settings_page()
	tab_changed.emit(_current_tab)


func _build_ui() -> void:
	var font: Font = P5Theme.heavy_font()

	var dim := ColorRect.new()
	dim.name = "PauseDim"
	dim.color = Color(0.04, 0.02, 0.04, 0.84)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# 沿用 P5Plate 红黑网点底板装饰
	var plate_tl := P5Plate.new()
	plate_tl.mode = 0
	plate_tl.modulate = Color(1.0, 1.0, 1.0, 0.45)
	add_child(plate_tl)
	plate_tl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var plate_bl := P5Plate.new()
	plate_bl.mode = 1
	plate_bl.modulate = Color(1.0, 1.0, 1.0, 0.35)
	add_child(plate_bl)
	plate_bl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_root = Control.new()
	_root.name = "PauseRoot"
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override(&"margin_left", 24)
	margin.add_theme_constant_override(&"margin_right", 24)
	margin.add_theme_constant_override(&"margin_top", 16)
	margin.add_theme_constant_override(&"margin_bottom", 18)
	_root.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var main_v := VBoxContainer.new()
	main_v.add_theme_constant_override(&"separation", 12)
	margin.add_child(main_v)

	# === 顶部页签栏 ===
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override(&"separation", 12)
	top_bar.custom_minimum_size = Vector2(0.0, 52.0)
	main_v.add_child(top_bar)

	var q_lbl := Label.new()
	q_lbl.text = "[Q] ◀"
	q_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	q_lbl.add_theme_font_override(&"font", font)
	q_lbl.add_theme_font_size_override(&"font_size", 18)
	q_lbl.add_theme_color_override(&"font_color", P5Theme.CREAM)
	top_bar.add_child(q_lbl)

	_tab_buttons.clear()
	for i: int in range(TAB_NAMES.size()):
		var btn := Button.new()
		btn.name = "TabBtn_%d" % i
		btn.process_mode = Node.PROCESS_MODE_ALWAYS
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.text = " %d · %s " % [i + 1, TAB_NAMES[i]]
		btn.custom_minimum_size = Vector2(180.0, 44.0)
		btn.add_theme_font_override(&"font", font)
		btn.add_theme_font_size_override(&"font_size", 20)
		btn.pressed.connect(func() -> void:
			SFX.play("card_flip", -4.0)
			switch_tab(i)
		)
		top_bar.add_child(btn)
		_tab_buttons.append(btn)

	var e_lbl := Label.new()
	e_lbl.text = "▶ [E]"
	e_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	e_lbl.add_theme_font_override(&"font", font)
	e_lbl.add_theme_font_size_override(&"font_size", 18)
	e_lbl.add_theme_color_override(&"font_color", P5Theme.CREAM)
	top_bar.add_child(e_lbl)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(spacer)

	var resume_btn := Button.new()
	resume_btn.name = "ResumeButton"
	resume_btn.process_mode = Node.PROCESS_MODE_ALWAYS
	resume_btn.focus_mode = Control.FOCUS_NONE
	resume_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	resume_btn.text = "继续游戏 [Esc]"
	resume_btn.custom_minimum_size = Vector2(170.0, 42.0)
	resume_btn.add_theme_font_override(&"font", font)
	resume_btn.add_theme_font_size_override(&"font_size", 17)
	resume_btn.add_theme_color_override(&"font_color", P5Theme.WHITE)
	var rb_sb := P5Theme.style(P5Theme.BLACK, P5Theme.CREAM, 3, 0.14, P5Theme.RED)
	resume_btn.add_theme_stylebox_override(&"normal", rb_sb)
	var rb_h := P5Theme.style(P5Theme.RED, P5Theme.WHITE, 3, 0.14, P5Theme.CREAM)
	resume_btn.add_theme_stylebox_override(&"hover", rb_h)
	resume_btn.add_theme_stylebox_override(&"pressed", rb_h)
	resume_btn.pressed.connect(close_menu)
	top_bar.add_child(resume_btn)

	# === 内容容器（三页） ===
	var content_stack := Control.new()
	content_stack.name = "PauseContentStack"
	content_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_v.add_child(content_stack)

	var status_page: Control = _build_status_page(font)
	content_stack.add_child(status_page)
	status_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_shop_view = Shop67View.new()
	_shop_view.name = "Shop67TabPage"
	content_stack.add_child(_shop_view)
	_shop_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var settings_page: Control = _build_settings_page(font)
	content_stack.add_child(settings_page)
	settings_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# 按键一直列在最底下，忘了就来看一眼（局内那排只露一小会儿）
	var keys := KeyHints.new()
	keys.custom_minimum_size = Vector2(0.0, 40.0)
	keys.pin()
	keys.visible = not Keys.touch
	main_v.add_child(keys)

	_pages = [status_page, _shop_view, settings_page]
	switch_tab(TAB_STATUS)


func _update_tab_button_style(btn: Button, active: bool) -> void:
	var sb: StyleBoxFlat
	if active:
		sb = P5Theme.style(P5Theme.RED, P5Theme.CREAM, 3, 0.16, P5Theme.WHITE)
		btn.add_theme_color_override(&"font_color", P5Theme.WHITE)
		btn.add_theme_color_override(&"font_hover_color", P5Theme.WHITE)
	else:
		sb = P5Theme.style(P5Theme.BLACK, Color(0.55, 0.50, 0.45), 2, 0.16, P5Theme.RED_DARK)
		btn.add_theme_color_override(&"font_color", P5Theme.CREAM)
		btn.add_theme_color_override(&"font_hover_color", P5Theme.WHITE)
	btn.add_theme_stylebox_override(&"normal", sb)
	btn.add_theme_stylebox_override(&"hover", sb)
	btn.add_theme_stylebox_override(&"pressed", sb)


func _build_status_page(font: Font) -> Control:
	var root := HBoxContainer.new()
	root.name = "StatusTabPage"
	root.add_theme_constant_override(&"separation", 14)

	# 左栏：主角立绘 + 血量 + 核心信息
	var left_panel := _make_p5_panel(Color(0.08, 0.06, 0.08, 0.96), P5Theme.RED)
	left_panel.custom_minimum_size = Vector2(276.0, 0.0)
	left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(left_panel)

	var lv := VBoxContainer.new()
	lv.add_theme_constant_override(&"separation", 10)
	left_panel.add_child(lv)

	var portrait_box := Control.new()
	portrait_box.custom_minimum_size = Vector2(220.0, 230.0)
	portrait_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	lv.add_child(portrait_box)
	P5Kit.add_frame(portrait_box, P5Kit.PORTRAIT_FRAME, Vector2(220.0, 226.0))
	var p_tex := TextureRect.new()
	p_tex.texture = TEX_PORTRAIT_BASE
	p_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	p_tex.position = Vector2(10.0, 8.0)
	p_tex.size = Vector2(200.0, 206.0)
	portrait_box.add_child(p_tex)

	_status_hp_bar = ProgressBar.new()
	_status_hp_bar.custom_minimum_size = Vector2(0.0, 26.0)
	_status_hp_bar.show_percentage = false
	var hb_bg := StyleBoxFlat.new()
	hb_bg.bg_color = Color(0.18, 0.14, 0.16)
	hb_bg.border_color = P5Theme.CREAM
	hb_bg.set_border_width_all(2)
	var hb_fg := StyleBoxFlat.new()
	hb_fg.bg_color = P5Theme.RED
	_status_hp_bar.add_theme_stylebox_override(&"background", hb_bg)
	_status_hp_bar.add_theme_stylebox_override(&"fill", hb_fg)
	lv.add_child(_status_hp_bar)

	_status_hp_label = Label.new()
	_status_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_hp_label.text = "HP 100 / 100"
	_status_hp_label.add_theme_font_override(&"font", font)
	_status_hp_label.add_theme_font_size_override(&"font_size", 18)
	_status_hp_label.add_theme_color_override(&"font_color", P5Theme.CREAM)
	lv.add_child(_status_hp_label)

	_status_meta_label = Label.new()
	_status_meta_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_meta_label.add_theme_font_override(&"font", font)
	_status_meta_label.add_theme_font_size_override(&"font_size", 15)
	_status_meta_label.add_theme_color_override(&"font_color", P5Theme.WHITE)
	lv.add_child(_status_meta_label)

	# 中栏：六项基础属性等级与实际数值 + 武器/招式/闪避
	var mid_panel := _make_p5_panel(Color(0.08, 0.06, 0.08, 0.96), P5Theme.CREAM)
	mid_panel.custom_minimum_size = Vector2(430.0, 0.0)
	mid_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(mid_panel)

	var mv := VBoxContainer.new()
	mv.add_theme_constant_override(&"separation", 8)
	mid_panel.add_child(mv)

	var stat_hdr := Label.new()
	stat_hdr.text = "基础属性与实际数值"
	stat_hdr.add_theme_font_override(&"font", font)
	stat_hdr.add_theme_font_size_override(&"font_size", 20)
	stat_hdr.add_theme_color_override(&"font_color", Palette.WEAPON_EVOLVED_GOLD)
	mv.add_child(stat_hdr)

	_status_stats_box = VBoxContainer.new()
	_status_stats_box.add_theme_constant_override(&"separation", 4)
	mv.add_child(_status_stats_box)

	var equip_hdr := Label.new()
	equip_hdr.text = "武器 · 招式 · 闪避"
	equip_hdr.add_theme_font_override(&"font", font)
	equip_hdr.add_theme_font_size_override(&"font_size", 19)
	equip_hdr.add_theme_color_override(&"font_color", P5Theme.RED)
	mv.add_child(equip_hdr)

	_status_equip_label = RichTextLabel.new()
	_status_equip_label.bbcode_enabled = true
	_status_equip_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_status_equip_label.add_theme_font_override(&"normal_font", font)
	_status_equip_label.add_theme_font_size_override(&"normal_font_size", 14)
	_status_equip_label.add_theme_color_override(&"default_color", P5Theme.CREAM)
	mv.add_child(_status_equip_label)

	# 右栏：本局拿到的所有牌（缩略 + 悬停说明）
	var right_panel := _make_p5_panel(Color(0.08, 0.06, 0.08, 0.96), P5Theme.RED)
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(right_panel)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override(&"separation", 8)
	right_panel.add_child(rv)

	var switch_row := HBoxContainer.new()
	switch_row.add_theme_constant_override(&"separation", 10)
	rv.add_child(switch_row)
	for i: int in range(2):
		var sw := Button.new()
		sw.text = ["升级树", "本局卡牌"][i]
		sw.focus_mode = Control.FOCUS_NONE
		sw.custom_minimum_size = Vector2(130.0, 36.0)
		sw.add_theme_font_override(&"font", font)
		sw.add_theme_font_size_override(&"font_size", 18)
		sw.pressed.connect(show_status_right.bind(i))
		switch_row.add_child(sw)
		_status_right_btns.append(sw)

	var t_scroll := ScrollContainer.new()
	t_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	t_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rv.add_child(t_scroll)
	_status_tree = UpgradeTreeView.new()
	_status_tree.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_tree.node_hovered.connect(func(title: String, sub: String, desc: String) -> void:
		_show_card_hover_info({"name": title, "subtitle": sub, "desc": desc}))
	t_scroll.add_child(_status_tree)

	var c_scroll := ScrollContainer.new()
	c_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rv.add_child(c_scroll)
	_status_right_pages = [t_scroll, c_scroll]
	show_status_right(0)

	_status_cards_grid = GridContainer.new()
	_status_cards_grid.columns = 4
	_status_cards_grid.add_theme_constant_override(&"h_separation", 8)
	_status_cards_grid.add_theme_constant_override(&"v_separation", 8)
	_status_cards_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c_scroll.add_child(_status_cards_grid)

	var hover_box := _make_p5_panel(Color(0.13, 0.09, 0.11, 0.98), P5Theme.CREAM)
	hover_box.custom_minimum_size = Vector2(0.0, 128.0)
	rv.add_child(hover_box)

	var hv := VBoxContainer.new()
	hv.add_theme_constant_override(&"separation", 4)
	hover_box.add_child(hv)

	_status_hover_title = Label.new()
	_status_hover_title.text = "点一下上面的牌看说明" if Keys.touch else "将鼠标移至上方任意牌面查看说明"
	_status_hover_title.add_theme_font_override(&"font", font)
	_status_hover_title.add_theme_font_size_override(&"font_size", 17)
	_status_hover_title.add_theme_color_override(&"font_color", Palette.WEAPON_EVOLVED_GOLD)
	hv.add_child(_status_hover_title)

	_status_hover_sub = Label.new()
	_status_hover_sub.text = ""
	_status_hover_sub.add_theme_font_override(&"font", font)
	_status_hover_sub.add_theme_font_size_override(&"font_size", 13)
	_status_hover_sub.add_theme_color_override(&"font_color", P5Theme.RED)
	hv.add_child(_status_hover_sub)

	_status_hover_desc = Label.new()
	_status_hover_desc.text = ""
	_status_hover_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_hover_desc.add_theme_font_override(&"font", font)
	_status_hover_desc.add_theme_font_size_override(&"font_size", 14)
	_status_hover_desc.add_theme_color_override(&"font_color", P5Theme.WHITE)
	hv.add_child(_status_hover_desc)

	return root


func _build_settings_page(font: Font) -> Control:
	var center := CenterContainer.new()
	center.name = "SettingsTabPage"

	var card := _make_p5_panel(Color(0.08, 0.06, 0.08, 0.98), P5Theme.RED)
	card.custom_minimum_size = Vector2(640.0, 480.0)
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override(&"separation", 16)
	card.add_child(vb)

	var title := Label.new()
	title.text = "系统设置 · SETTINGS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override(&"font", font)
	title.add_theme_font_size_override(&"font_size", 28)
	title.add_theme_color_override(&"font_color", P5Theme.CREAM)
	vb.add_child(title)

	# 1. 总音量
	var m_row: Dictionary = _make_volume_row(vb, "总音量", font, func(v: float) -> void:
		if _syncing_settings_ui:
			return
		GameSettings.set_master_volume(v, get_tree(), true)
		_master_val_lbl.text = "%d%%" % int(roundf(v * 100.0))
	)
	_master_slider = m_row["slider"] as HSlider
	_master_val_lbl = m_row["val_lbl"] as Label

	# 2. 音乐音量
	var mu_row: Dictionary = _make_volume_row(vb, "音乐音量", font, func(v: float) -> void:
		if _syncing_settings_ui:
			return
		GameSettings.set_music_volume(v, get_tree(), true)
		_music_val_lbl.text = "%d%%" % int(roundf(v * 100.0))
	)
	_music_slider = mu_row["slider"] as HSlider
	_music_val_lbl = mu_row["val_lbl"] as Label

	# 3. 音效音量
	var s_row: Dictionary = _make_volume_row(vb, "音效音量", font, func(v: float) -> void:
		if _syncing_settings_ui:
			return
		GameSettings.set_sfx_volume(v, get_tree(), true)
		_sfx_val_lbl.text = "%d%%" % int(roundf(v * 100.0))
	)
	_sfx_slider = s_row["slider"] as HSlider
	_sfx_val_lbl = s_row["val_lbl"] as Label

	# 4. 全屏开关
	var fs_h := HBoxContainer.new()
	vb.add_child(fs_h)
	var fs_lbl := Label.new()
	fs_lbl.text = "画面清晰（卡就关掉）" if GameSettings.phone else "全屏显示"
	fs_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fs_lbl.add_theme_font_override(&"font", font)
	fs_lbl.add_theme_font_size_override(&"font_size", 19)
	fs_lbl.add_theme_color_override(&"font_color", P5Theme.WHITE)
	fs_h.add_child(fs_lbl)

	_fullscreen_btn = CheckButton.new()
	_fullscreen_btn.name = "FullscreenCheck"
	_fullscreen_btn.process_mode = Node.PROCESS_MODE_ALWAYS
	_fullscreen_btn.focus_mode = Control.FOCUS_NONE
	_fullscreen_btn.text = "关闭"
	_fullscreen_btn.add_theme_font_override(&"font", font)
	_fullscreen_btn.add_theme_font_size_override(&"font_size", 17)
	_fullscreen_btn.toggled.connect(func(pressed: bool) -> void:
		_fullscreen_btn.text = "开启" if pressed else "关闭"
		if _syncing_settings_ui:
			return
		if GameSettings.phone:
			GameSettings.set_sharp(pressed)
		else:
			GameSettings.set_fullscreen(pressed, true)
	)
	fs_h.add_child(_fullscreen_btn)

	# 4.2 音效版本：边打边切着听
	var fr_h := HBoxContainer.new()
	vb.add_child(fr_h)
	var fr_lbl := fs_lbl.duplicate() as Label
	fr_lbl.text = "音效版本"
	fr_h.add_child(fr_lbl)
	_fresh_btn = CheckButton.new()
	_fresh_btn.name = "FreshSfxCheck"
	_fresh_btn.process_mode = Node.PROCESS_MODE_ALWAYS
	_fresh_btn.focus_mode = Control.FOCUS_NONE
	_fresh_btn.text = "原版"
	_fresh_btn.add_theme_font_override(&"font", font)
	_fresh_btn.add_theme_font_size_override(&"font_size", 17)
	_fresh_btn.toggled.connect(func(pressed: bool) -> void:
		_fresh_btn.text = "新版" if pressed else "原版"
		if _syncing_settings_ui:
			return
		GameSettings.set_fresh_sfx(pressed, get_tree())
		SFX.play("sledge_slam", -3.0)
	)
	fr_h.add_child(_fresh_btn)

	# 4.5 按键页入口
	var key_h := HBoxContainer.new()
	key_h.add_theme_constant_override(&"separation", 12)
	vb.add_child(key_h)
	var key_lbl := Label.new()
	key_lbl.text = "按键"
	key_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	key_lbl.add_theme_font_override(&"font", font)
	key_lbl.add_theme_font_size_override(&"font_size", 19)
	key_lbl.add_theme_color_override(&"font_color", P5Theme.WHITE)
	key_h.add_child(key_lbl)
	var key_btn := Button.new()
	key_btn.name = "KeysEntryButton"
	key_btn.process_mode = Node.PROCESS_MODE_ALWAYS
	key_btn.focus_mode = Control.FOCUS_NONE
	key_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	key_btn.text = "自己摆位置、调大小" if Keys.touch else "看每个键干什么、换键"
	key_btn.custom_minimum_size = Vector2(250.0, 38.0)
	key_btn.add_theme_font_override(&"font", font)
	key_btn.add_theme_font_size_override(&"font_size", 16)
	key_btn.add_theme_color_override(&"font_color", P5Theme.WHITE)
	key_btn.add_theme_stylebox_override(&"normal", P5Theme.style(P5Theme.RED, P5Theme.CREAM, 2, 0.14, P5Theme.BLACK))
	key_btn.add_theme_stylebox_override(&"hover", P5Theme.style(Color(0.95, 0.12, 0.18), P5Theme.WHITE, 2, 0.14, P5Theme.CREAM))
	key_btn.pressed.connect(open_keys)
	key_h.add_child(key_btn)

	# 5. 生日入口（从右上角搬进设置页）
	var bd_h := HBoxContainer.new()
	bd_h.add_theme_constant_override(&"separation", 12)
	vb.add_child(bd_h)
	var bd_lbl := Label.new()
	bd_lbl.text = "生日与生肖设置"
	bd_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bd_lbl.add_theme_font_override(&"font", font)
	bd_lbl.add_theme_font_size_override(&"font_size", 19)
	bd_lbl.add_theme_color_override(&"font_color", P5Theme.WHITE)
	bd_h.add_child(bd_lbl)

	_birthday_value_lbl = Label.new()
	_birthday_value_lbl.text = "未设置"
	_birthday_value_lbl.add_theme_font_override(&"font", font)
	_birthday_value_lbl.add_theme_font_size_override(&"font_size", 15)
	_birthday_value_lbl.add_theme_color_override(&"font_color", P5Theme.CREAM)
	bd_h.add_child(_birthday_value_lbl)

	var bd_btn := Button.new()
	bd_btn.name = "BirthdayEntryButton"
	bd_btn.process_mode = Node.PROCESS_MODE_ALWAYS
	bd_btn.focus_mode = Control.FOCUS_NONE
	bd_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bd_btn.text = "设置生日"
	bd_btn.custom_minimum_size = Vector2(130.0, 38.0)
	bd_btn.add_theme_font_override(&"font", font)
	bd_btn.add_theme_font_size_override(&"font_size", 16)
	bd_btn.add_theme_color_override(&"font_color", P5Theme.WHITE)
	var bd_sb := P5Theme.style(P5Theme.BLACK, P5Theme.CREAM, 2, 0.14, P5Theme.RED)
	bd_btn.add_theme_stylebox_override(&"normal", bd_sb)
	bd_btn.add_theme_stylebox_override(&"hover", P5Theme.style(P5Theme.RED, P5Theme.WHITE, 2, 0.14, P5Theme.CREAM))
	bd_btn.pressed.connect(_open_birthday_from_settings)
	bd_h.add_child(bd_btn)

	var sep := HSeparator.new()
	vb.add_child(sep)

	# 6. 退出游戏按钮（原 Esc 退出功能移到这里）
	var quit_btn := Button.new()
	quit_btn.name = "QuitGameButton"
	quit_btn.process_mode = Node.PROCESS_MODE_ALWAYS
	quit_btn.focus_mode = Control.FOCUS_NONE
	quit_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	quit_btn.text = "退出游戏"
	quit_btn.custom_minimum_size = Vector2(240.0, 48.0)
	quit_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	quit_btn.add_theme_font_override(&"font", font)
	quit_btn.add_theme_font_size_override(&"font_size", 20)
	quit_btn.add_theme_color_override(&"font_color", P5Theme.WHITE)
	quit_btn.add_theme_stylebox_override(&"normal", P5Theme.style(P5Theme.RED, P5Theme.CREAM, 3, 0.14, P5Theme.BLACK))
	quit_btn.add_theme_stylebox_override(&"hover", P5Theme.style(Color(0.95, 0.12, 0.18), P5Theme.WHITE, 3, 0.14, P5Theme.CREAM))
	quit_btn.pressed.connect(_on_quit_game_pressed)

	var title_btn: Button = quit_btn.duplicate(0) as Button
	title_btn.name = "BackToTitleButton"
	title_btn.text = "回到封面"
	title_btn.add_theme_stylebox_override(&"normal", P5Theme.style(P5Theme.BLACK, P5Theme.CREAM, 3, 0.14, P5Theme.RED))
	title_btn.pressed.connect(_on_back_to_title_pressed)
	var exits := HBoxContainer.new()
	exits.alignment = BoxContainer.ALIGNMENT_CENTER
	exits.add_theme_constant_override(&"separation", 26)
	exits.add_child(title_btn)
	exits.add_child(quit_btn)
	vb.add_child(exits)

	return center


func _make_volume_row(parent: VBoxContainer, label_text: String, font: Font, on_changed: Callable) -> Dictionary:
	var h := HBoxContainer.new()
	h.add_theme_constant_override(&"separation", 12)
	parent.add_child(h)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(120.0, 0.0)
	lbl.add_theme_font_override(&"font", font)
	lbl.add_theme_font_size_override(&"font_size", 19)
	lbl.add_theme_color_override(&"font_color", P5Theme.WHITE)
	h.add_child(lbl)

	var slider := HSlider.new()
	slider.process_mode = Node.PROCESS_MODE_ALWAYS
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = 1.0
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(on_changed)
	h.add_child(slider)

	var val_lbl := Label.new()
	val_lbl.text = "100%"
	val_lbl.custom_minimum_size = Vector2(62.0, 0.0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.add_theme_font_override(&"font", font)
	val_lbl.add_theme_font_size_override(&"font_size", 17)
	val_lbl.add_theme_color_override(&"font_color", P5Theme.CREAM)
	h.add_child(val_lbl)

	return {"slider": slider, "val_lbl": val_lbl}


func _make_p5_panel(bg: Color, border: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 12.0
	sb.content_margin_bottom = 12.0
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(4.0, 4.0)
	p.add_theme_stylebox_override(&"panel", sb)
	return p


func show_status_right(idx: int) -> void:
	for i: int in range(_status_right_pages.size()):
		_status_right_pages[i].visible = i == idx
		_update_tab_button_style(_status_right_btns[i], i == idx)


func refresh_status_page() -> void:
	if _status_tree != null:
		_status_tree.refresh(RunState.build)
	var font: Font = P5Theme.heavy_font()
	var cur_hp: int = 100
	var max_hp_v: int = 100
	if is_instance_valid(_player):
		cur_hp = int(_player.get("hp"))
		max_hp_v = maxi(1, int(_player.get("max_hp")))
	if _status_hp_bar != null:
		_status_hp_bar.max_value = float(max_hp_v)
		_status_hp_bar.value = float(cur_hp)
	if _status_hp_label != null:
		_status_hp_label.text = "HP  %d / %d" % [cur_hp, max_hp_v]
	if _status_meta_label != null:
		var mins: int = int(RunState.run_elapsed) / 60
		var secs: int = int(RunState.run_elapsed) % 60
		_status_meta_label.text = "通缉等级：Lv.%d\n本局现金：%s\n累计存款：%s\n存活时间：%02d:%02d\n消灭警察：%d\n废纸堆旧卡：%d 张" % [
			Investigation.wanted_level,
			RunState.format_money(RunState.cash_on_hand),
			RunState.format_money(RunState.banked_total),
			mins, secs,
			RunState.total_kills,
			RunState.build.trash_cards.size() if RunState.build != null else 0,
		]

	# 六项基础属性与实际数值
	if _status_stats_box != null:
		for ch: Node in _status_stats_box.get_children():
			ch.queue_free()
		var b: BuildState = RunState.build
		var hs: HeroStats = b.hero_stats if b != null else null
		if hs != null:
			var crit_pct: int = int(roundf((b.get_crit_chance_bonus() + (Tuning.MEME_DOGE_CRIT_ADD if b.has_item("meme_doge") else 0.0)) * 100.0))
			var actual_lines: Dictionary = {
				HeroStats.STAT_STRENGTH: "伤害 ×%.2f · 击退 ×%.2f%s" % [b.get_damage_mult(), b.get_knockback_mult(), (" · 普攻打墙+1" if b.get_wall_damage_bonus() > 0 else "")],
				HeroStats.STAT_HASTE: "攻速冷却 ×%.2f · 招式冷却 ×%.2f" % [b.attack_cooldown_mult(), b.get_skill_cooldown_mult()],
				HeroStats.STAT_VITALITY: "血量上限 %d%s" % [max_hp_v, (" · 致命保护(%s)" % ("已用" if hs.vitality_lethal_used else "可用")) if hs.get_level(HeroStats.STAT_VITALITY) >= 10 else ""],
				HeroStats.STAT_AGILITY: "移速 ×%.2f · 冲撞冷却 ×%.2f · 冲撞距 ×%.2f" % [b.get_move_speed_mult(), b.get_dash_cooldown_mult(), b.get_dash_distance_mult()],
				HeroStats.STAT_KEEN: "暴击率 %d%% · 暴击倍率 ×%.2f" % [crit_pct, b.get_crit_damage_mult()],
				HeroStats.STAT_ARMOR_PIERCE: "破甲伤害倍率 ×%.2f · 近战裂痕 +%d" % [ArmorCracks.break_mult(), b.get_armor_crack_bonus()],
			}
			for sid: String in HeroStats.ORDER:
				var lv_n: int = hs.get_level(sid)
				var row_lbl := Label.new()
				row_lbl.text = "【%s Lv.%d/10】 %s" % [HeroStats.get_stat_name(sid), lv_n, String(actual_lines.get(sid, ""))]
				row_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				row_lbl.add_theme_font_override(&"font", font)
				row_lbl.add_theme_font_size_override(&"font_size", 13)
				row_lbl.add_theme_color_override(&"font_color", Palette.WEAPON_EVOLVED_GOLD if lv_n >= 10 else (P5Theme.WHITE if lv_n > 0 else Color(0.75, 0.72, 0.68)))
				_status_stats_box.add_child(row_lbl)

	# 武器 / 招式 / 闪避
	if _status_equip_label != null and RunState.build != null:
		var b: BuildState = RunState.build
		var w_txt: String = b.get_active_weapons_log_text()
		var s_f: String = SkillDefs.get_skill_name(b.get_skill_in_slot(0)) if not b.get_skill_in_slot(0).is_empty() else "空"
		var s_c: String = SkillDefs.get_skill_name(b.get_skill_in_slot(1)) if not b.get_skill_in_slot(1).is_empty() else "空"
		var d_txt: String = b.get_dodge_nodes_summary()
		_status_equip_label.text = "[color=#f5e3bd]武器：[/color]%s\n[color=#f5e3bd]招式：[/color][%s] %s  |  [%s] %s\n[color=#f5e3bd]闪避：[/color]%s" % [w_txt, Keys.text("skill1"), s_f, Keys.text("skill2"), s_c, d_txt]

	# 本局拿到的所有牌缩略
	if _status_cards_grid != null and RunState.build != null:
		for ch: Node in _status_cards_grid.get_children():
			ch.queue_free()
		var all_cards: Array[Dictionary] = RunState.build.get_all_acquired_card_options()
		for opt: Dictionary in all_cards:
			var tile := _create_card_thumbnail(opt, font)
			_status_cards_grid.add_child(tile)
		_show_card_hover_info({"name": "点一下升级树或卡牌看说明" if Keys.touch else "把鼠标移到升级树或卡牌上看说明", "desc": UpgradeTreeView.HINT})


func _create_card_thumbnail(opt: Dictionary, font: Font) -> Button:
	var btn := Button.new()
	btn.process_mode = Node.PROCESS_MODE_ALWAYS
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(108.0, 126.0)
	btn.clip_text = true
	var ctype: String = String(opt.get("choice_type", "item"))
	var badge_txt: String = "道具"
	var border_col: Color = P5Theme.CREAM
	match ctype:
		"skill_up":
			badge_txt = "♦ 招式"
			border_col = P5Theme.RED
		"new_weapon", "weapon_upgrade":
			badge_txt = "♠ 武器"
		"evolution":
			badge_txt = "★ 进化"
			border_col = Palette.WEAPON_EVOLVED_GOLD
		"dodge_node":
			badge_txt = "♣ 闪避"
			border_col = Palette.DODGE_BRANCH_MOBILITY
		"skill":
			badge_txt = "♦ 招式"
			border_col = P5Theme.RED
		"meme":
			badge_txt = "JOKER"
			border_col = Palette.WEAPON_EVOLVED_GOLD
		"tarot":
			badge_txt = "★ 塔罗"
			border_col = opt.get("rarity_color", Palette.WEAPON_EVOLVED_GOLD) as Color
			btn.icon = ArcanaDefs.get_thumb(int(opt.get("arcana_id", 0)))
			btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
			btn.add_theme_constant_override(&"icon_max_width", 52)
		"sage_gift":
			badge_txt = "K 馈赠"
			border_col = Palette.WEAPON_EVOLVED_GOLD
	btn.text = "%s\n\n%s" % [badge_txt, String(opt.get("name", ""))]
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn.add_theme_font_override(&"font", font)
	btn.add_theme_font_size_override(&"font_size", 12)
	btn.add_theme_color_override(&"font_color", P5Theme.WHITE)
	var sb_n := StyleBoxFlat.new()
	sb_n.bg_color = Color(0.14, 0.11, 0.13, 0.96)
	sb_n.border_color = border_col
	sb_n.set_border_width_all(2)
	sb_n.set_corner_radius_all(6)
	sb_n.content_margin_left = 6.0
	sb_n.content_margin_right = 6.0
	sb_n.content_margin_top = 6.0
	sb_n.content_margin_bottom = 6.0
	var sb_h: StyleBoxFlat = sb_n.duplicate() as StyleBoxFlat
	sb_h.bg_color = Color(0.28, 0.08, 0.12, 0.98)
	sb_h.border_color = Palette.WEAPON_EVOLVED_GOLD
	btn.add_theme_stylebox_override(&"normal", sb_n)
	btn.add_theme_stylebox_override(&"hover", sb_h)
	btn.add_theme_stylebox_override(&"pressed", sb_h)
	btn.mouse_entered.connect(_show_card_hover_info.bind(opt))
	btn.pressed.connect(_show_card_hover_info.bind(opt))
	return btn


func _show_card_hover_info(opt: Dictionary) -> void:
	if _status_hover_title != null:
		_status_hover_title.text = String(opt.get("name", ""))
	if _status_hover_sub != null:
		_status_hover_sub.text = String(opt.get("subtitle", opt.get("category", "")))
	if _status_hover_desc != null:
		_status_hover_desc.text = String(opt.get("desc", ""))


func refresh_settings_page() -> void:
	_syncing_settings_ui = true
	if _master_slider != null:
		_master_slider.value = GameSettings.master_volume
		_master_val_lbl.text = "%d%%" % int(roundf(GameSettings.master_volume * 100.0))
	if _music_slider != null:
		_music_slider.value = GameSettings.music_volume
		_music_val_lbl.text = "%d%%" % int(roundf(GameSettings.music_volume * 100.0))
	if _sfx_slider != null:
		_sfx_slider.value = GameSettings.sfx_volume
		_sfx_val_lbl.text = "%d%%" % int(roundf(GameSettings.sfx_volume * 100.0))
	if _fullscreen_btn != null:
		var fs_on: bool = GameSettings.sharp if GameSettings.phone else GameSettings.fullscreen
		_fullscreen_btn.button_pressed = fs_on
		_fullscreen_btn.text = "开启" if fs_on else "关闭"
	if _fresh_btn != null:
		_fresh_btn.button_pressed = GameSettings.fresh_sfx
		_fresh_btn.text = "新版" if GameSettings.fresh_sfx else "原版"
	if _birthday_value_lbl != null:
		if Birthday.birthday.is_empty():
			_birthday_value_lbl.text = "尚未设置"
		else:
			_birthday_value_lbl.text = "%d 年 %d 月 %d 日" % [
				int(Birthday.birthday.get("year", 2000)),
				int(Birthday.birthday.get("month", 1)),
				int(Birthday.birthday.get("day", 1)),
			]
	_syncing_settings_ui = false


func _open_birthday_from_settings() -> void:
	if is_instance_valid(_birthday_prompt) and _birthday_prompt.has_method("open"):
		_birthday_prompt.call("open")


func _on_birthday_finished() -> void:
	if _is_open:
		get_tree().paused = true
		refresh_settings_page()


## 按键页盖在菜单上面。关掉以后，界面上写着键名的地方跟着换
func open_keys() -> void:
	if is_instance_valid(_front):
		return
	var p: Control = TouchEditor.new() if Keys.touch else KeysPanel.new() # 手机上是摆按键
	_root.add_child(p)
	_front = p
	p.connect("closed", func() -> void:
		_front = null
		var hud: Node = _world.call("get_hud") if is_instance_valid(_world) and _world.has_method("get_hud") else null
		if hud != null and hud.has_method("refresh_key_names"):
			hud.call("refresh_key_names"))


func _on_back_to_title_pressed() -> void:
	_ask_leave("回到封面？", "回封面", func() -> void: TitleScreen.back(get_tree()))


func _on_quit_game_pressed() -> void:
	_ask_leave("退出游戏？", "退出", func() -> void: get_tree().quit())


## 离开这一局之前先存档、再问一句
func _ask_leave(head: String, yes: String, go: Callable) -> void:
	if is_instance_valid(_front):
		return
	GameSettings.save_settings()
	_front = ConfirmBox.ask(_root, head, StageFlow.save_and_say(), yes, "接着玩", go)


func _on_run_finished(_summary: Dictionary) -> void:
	if _is_open:
		close_menu()


func _unhandled_input(event: InputEvent) -> void:
	if not _is_open or is_instance_valid(_front):
		return
	if is_instance_valid(_birthday_prompt) and _birthday_prompt.has_method("is_open") and bool(_birthday_prompt.call("is_open")):
		return
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo:
			if ke.physical_keycode == KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				close_menu()
			elif ke.physical_keycode == KEY_Q:
				get_viewport().set_input_as_handled()
				SFX.play("card_flip", -4.0)
				switch_tab(_current_tab - 1)
			elif ke.physical_keycode == KEY_E:
				get_viewport().set_input_as_handled()
				SFX.play("card_flip", -4.0)
				switch_tab(_current_tab + 1)
