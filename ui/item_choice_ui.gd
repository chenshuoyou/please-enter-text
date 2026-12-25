class_name ItemChoiceUI
extends CanvasLayer
## 扑克牌三选一 Roguelite 升级选择界面：
## - 收到 RunState.build.item_choice_requested(options, reason) 后暂停游戏，展开 P5 遮罩、标题条、牌堆与垃圾桶
## - 三张 PokerCard 从左下牌堆洗牌飞出并翻面呈扇形摊开，支持鼠标悬停/点击及键盘 1/2/3 选择
## - 选后立刻提交 RunState.build.choose_item_by_index(i)，选中牌飞向左下武器栏，另两张揉成纸团抛进右下垃圾桶
## - --autoplay 运行时（除 --autoplay=cards 外）或 fast_mode=true 时跳过全部动画，不拖慢自动测试

signal choice_opened(options: Array, reason: String)
signal item_chosen(item_id: String)
signal skill_replace_opened(new_skill_id: String, current_slots: Array)

const TEX_TITLE_BANNER: Texture2D = preload("res://ui/kit/cards/title_banner.png")
const TEX_DECK: Texture2D = preload("res://ui/kit/cards/deck.png")
const TEX_TRASH_BIN: Texture2D = preload("res://ui/kit/cards/trash_bin.png")
const CARD_STAGE_3D_SCRIPT = preload("res://ui/card_stage_3d.gd")

## 外部（测试或 autoplay）可显式开关快进跳过动画；默认在普通 --autoplay 下自动启用
static var fast_mode: bool = false
static var _cli_checked: bool = false
static var _cli_auto_fast: bool = false

var _backdrop: _ChoiceBackdrop = null
var _root: Control = null
var _title_banner: TextureRect = null
var _title_key_badge: Control = null
var _deck_rect: TextureRect = null
var _trash_root: Control = null
var _trash_rect: TextureRect = null
var _trash_count_panel: Panel = null
var _trash_count_label: Label = null
var _cards_layer: Control = null
var _stage_3d: Control = null
var _hint_label: Label = null
var _custom_title_panel: PanelContainer = null
var _custom_title_label: Label = null
var _yanpai_btn: Button = null
var _replace_overlay: Control = null
var _replace_title_label: Label = null
var _replace_desc_label: Label = null
var _replace_btn_f: Button = null
var _replace_btn_c: Button = null
var _replace_btn_cancel: Button = null
var _replace_open: bool = false

var _cards: Array[PokerCard] = []
var _current_options: Array[Dictionary] = []
var _current_reason: String = ""
var _is_open: bool = false
var _is_closing: bool = false
var _is_rerolling: bool = false
var _resumed_early: bool = false # 选完立刻恢复战斗，收尾动画在前景继续放
var _is_preview_mode: bool = false
var _using_3d: bool = false
var _displayed_trash_count: int = 0
var _opening_tween: Tween = null
var _closing_tween: Tween = null
var _trash_shake_tween: Tween = null
var _aux_tweens: Array[Tween] = []


class _ChoiceBackdrop extends Control:
	var fade_alpha: float = 1.0:
		set(v):
			fade_alpha = clampf(v, 0.0, 1.0)
			queue_redraw()

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 1.0 or h <= 1.0:
			return
		var a: float = fade_alpha
		# 主压暗底色
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.03, 0.05, 0.72 * a), true)

		# P5 风格斜切暗红/黑条纹装饰（中上宽红带 + 左中黑斜带 + 右下红暗角）
		var red_band := PackedVector2Array([
			Vector2(0.0, h * 0.14),
			Vector2(w, h * 0.07),
			Vector2(w, h * 0.27),
			Vector2(0.0, h * 0.34),
		])
		draw_colored_polygon(red_band, Color(0.62, 0.05, 0.11, 0.34 * a))

		var dark_stripe := PackedVector2Array([
			Vector2(0.0, h * 0.34),
			Vector2(w, h * 0.27),
			Vector2(w, h * 0.31),
			Vector2(0.0, h * 0.38),
		])
		draw_colored_polygon(dark_stripe, Color(0.02, 0.01, 0.02, 0.55 * a))

		var lower_red := PackedVector2Array([
			Vector2(0.0, h * 0.68),
			Vector2(w, h * 0.58),
			Vector2(w, h * 0.78),
			Vector2(0.0, h * 0.88),
		])
		draw_colored_polygon(lower_red, Color(0.55, 0.04, 0.10, 0.22 * a))

		# 顶部细斜红黑线增加漫画冲击感
		var slash_count: int = 8
		var step: float = w / float(slash_count)
		for i: int in range(slash_count):
			var x0: float = float(i) * step - 40.0
			var stripe := PackedVector2Array([
				Vector2(x0, h * 0.12),
				Vector2(x0 + step * 0.32, h * 0.10),
				Vector2(x0 + step * 0.16, h * 0.33),
				Vector2(x0 - step * 0.16, h * 0.35),
			])
			draw_colored_polygon(stripe, Color(0.04, 0.02, 0.03, 0.22 * a))


class _TitleKeyBadge extends Control:
	var font: Font = null

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		P5Theme.draw_box(self, r, P5Theme.BLACK, 12.0, P5Theme.RED, 3.0, P5Theme.CREAM, Vector2(3.0, 3.0))
		if font != null:
			var txt: String = "1 / 2 / 3"
			var fsz: int = clampi(int(roundf(size.y * 0.50)), 14, 24)
			var tsz: Vector2 = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fsz)
			var pos := Vector2((size.x - tsz.x) * 0.5, (size.y + tsz.y * 0.52) * 0.5)
			draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fsz, P5Theme.WHITE)


func _ready() -> void:
	layer = 18
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_detect_cli_fast_mode()
	_build_ui()

	if RunState.build != null:
		if not RunState.build.item_choice_requested.is_connected(_on_item_choice_requested):
			RunState.build.item_choice_requested.connect(_on_item_choice_requested)
		if not RunState.build.skill_replace_requested.is_connected(_on_skill_replace_requested):
			RunState.build.skill_replace_requested.connect(_on_skill_replace_requested)
	if not RunState.run_finished.is_connected(_on_run_finished):
		RunState.run_finished.connect(_on_run_finished)
	if get_viewport() != null and not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)


func _exit_tree() -> void:
	_kill_all_tweens()
	if (_is_open or _is_closing or _replace_open) and is_inside_tree():
		get_tree().paused = false
	if RunState.build != null:
		if RunState.build.item_choice_requested.is_connected(_on_item_choice_requested):
			RunState.build.item_choice_requested.disconnect(_on_item_choice_requested)
		if RunState.build.skill_replace_requested.is_connected(_on_skill_replace_requested):
			RunState.build.skill_replace_requested.disconnect(_on_skill_replace_requested)
	if RunState.run_finished.is_connected(_on_run_finished):
		RunState.run_finished.disconnect(_on_run_finished)


static func _detect_cli_fast_mode() -> void:
	if _cli_checked:
		return
	_cli_checked = true
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		args = OS.get_cmdline_args()
	for arg: String in args:
		if arg == "--autoplay":
			_cli_auto_fast = true
			return
		elif arg.begins_with("--autoplay="):
			var mode_str: String = arg.substr("--autoplay=".length()).strip_edges().to_lower()
			# cards 截图模式需要完整演出，其余 autoplay 跳过动画保速度
			_cli_auto_fast = (mode_str != "cards")
			return


func _should_skip_animations() -> bool:
	return fast_mode or _cli_auto_fast


static func set_cli_auto_fast(enabled: bool) -> void:
	_cli_checked = true
	_cli_auto_fast = enabled


func is_open() -> bool:
	return _is_open or _replace_open


func is_skill_replace_open() -> bool:
	return _replace_open


func get_cards() -> Array[PokerCard]:
	return _cards


func is_using_3d() -> bool:
	return _using_3d


func get_stage_3d() -> Control:
	return _stage_3d


func set_hover_card_for_preview(index: int, mouse_norm: Vector2 = Vector2(0.65, 0.38)) -> void:
	if _using_3d and _stage_3d != null:
		_stage_3d.set_forced_hover(index, mouse_norm)
	elif index >= 0 and index < _cards.size() and is_instance_valid(_cards[index]):
		_cards[index].set_hovered_forced(true, false)


func _build_ui() -> void:
	_backdrop = _ChoiceBackdrop.new()
	_backdrop.name = "ItemChoiceBackdrop"
	add_child(_backdrop)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_root = Control.new()
	_root.name = "PokerChoiceRoot"
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# 三渲二 3D 卡牌舞台（透明 SubViewport，位于暗底遮罩之上、标题条与 2D 数字徽章之下）
	_stage_3d = CARD_STAGE_3D_SCRIPT.new() as Control
	_stage_3d.name = "CardStage3D"
	_stage_3d.connect(&"card_clicked", _on_3d_card_clicked)
	_stage_3d.connect(&"trash_impact", _on_3d_trash_impact)
	_stage_3d.connect(&"closing_finished", _on_3d_closing_finished)
	_root.add_child(_stage_3d)

	# 顶部标题条「选一张带走！」+ 右侧 1/2/3 键标 + 特殊事件标题条（如「小丑竟是我自己」）
	_title_banner = TextureRect.new()
	_title_banner.name = "TitleBanner"
	_title_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_banner.texture = TEX_TITLE_BANNER
	_title_banner.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_title_banner.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_root.add_child(_title_banner)

	_custom_title_panel = PanelContainer.new()
	_custom_title_panel.name = "CustomTitleBanner"
	_custom_title_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_custom_title_panel.visible = false
	var ct_sb := StyleBoxFlat.new()
	ct_sb.bg_color = P5Theme.BLACK
	ct_sb.border_color = Color(0.98, 0.78, 0.14)
	ct_sb.set_border_width_all(4)
	ct_sb.set_corner_radius_all(8)
	ct_sb.content_margin_left = 26.0
	ct_sb.content_margin_right = 26.0
	ct_sb.content_margin_top = 10.0
	ct_sb.content_margin_bottom = 10.0
	ct_sb.shadow_color = P5Theme.RED
	ct_sb.shadow_size = 2
	ct_sb.shadow_offset = Vector2(5.0, 5.0)
	ct_sb.skew = Vector2(0.14, 0.0)
	_custom_title_panel.add_theme_stylebox_override(&"panel", ct_sb)
	_root.add_child(_custom_title_panel)

	_custom_title_label = Label.new()
	_custom_title_label.name = "CustomTitleLabel"
	_custom_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_custom_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_custom_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_custom_title_label.text = "小丑竟是我自己"
	_custom_title_label.add_theme_font_override(&"font", P5Theme.heavy_font())
	_custom_title_label.add_theme_font_size_override(&"font_size", 34)
	_custom_title_label.add_theme_color_override(&"font_color", Color(1.0, 0.92, 0.24))
	_custom_title_label.add_theme_color_override(&"font_outline_color", P5Theme.BLACK)
	_custom_title_label.add_theme_constant_override(&"outline_size", 6)
	_custom_title_panel.add_child(_custom_title_label)

	_title_key_badge = _TitleKeyBadge.new()
	_title_key_badge.name = "TitleKeyBadge"
	_title_key_badge.font = P5Theme.heavy_font()
	_root.add_child(_title_key_badge)

	# 左下角牌堆（赤羽头像上方，约屏幕 x=8%, y=62%）
	_deck_rect = TextureRect.new()
	_deck_rect.name = "PokerDeck"
	_deck_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_deck_rect.texture = TEX_DECK
	_deck_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_deck_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_root.add_child(_deck_rect)

	# 右下角垃圾桶（耄耋头像左上方）+ 弃牌计数徽章
	_trash_root = Control.new()
	_trash_root.name = "TrashBinRoot"
	_trash_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_trash_root)

	_trash_rect = TextureRect.new()
	_trash_rect.name = "TrashBin"
	_trash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_trash_rect.texture = TEX_TRASH_BIN
	_trash_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_trash_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_trash_root.add_child(_trash_rect)
	_trash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_trash_count_panel = Panel.new()
	_trash_count_panel.name = "TrashCountBadge"
	_trash_count_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge_sb := StyleBoxFlat.new()
	badge_sb.bg_color = P5Theme.RED
	badge_sb.border_color = P5Theme.CREAM
	badge_sb.set_border_width_all(2)
	badge_sb.set_corner_radius_all(12)
	badge_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.65)
	badge_sb.shadow_size = 3
	badge_sb.shadow_offset = Vector2(2.0, 2.0)
	_trash_count_panel.add_theme_stylebox_override(&"panel", badge_sb)
	_trash_root.add_child(_trash_count_panel)

	_trash_count_label = Label.new()
	_trash_count_label.name = "TrashCountLabel"
	_trash_count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_trash_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_trash_count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_trash_count_label.text = "0"
	_trash_count_label.add_theme_font_override(&"font", P5Theme.heavy_font())
	_trash_count_label.add_theme_font_size_override(&"font_size", 18)
	_trash_count_label.add_theme_color_override(&"font_color", P5Theme.WHITE)
	_trash_count_label.add_theme_color_override(&"font_outline_color", P5Theme.BLACK)
	_trash_count_label.add_theme_constant_override(&"outline_size", 3)
	_trash_count_panel.add_child(_trash_count_label)
	_trash_count_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# 卡牌容器层（位于牌堆与垃圾桶之上）
	_cards_layer = Control.new()
	_cards_layer.name = "CardsLayer"
	_cards_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_cards_layer)
	_cards_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# 底部提示小字
	_hint_label = Label.new()
	_hint_label.name = "BottomHint"
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.text = "按 1 / 2 / 3 或点击"
	_hint_label.add_theme_font_override(&"font", P5Theme.heavy_font())
	_hint_label.add_theme_font_size_override(&"font_size", 16)
	_hint_label.add_theme_color_override(&"font_color", P5Theme.CREAM)
	_hint_label.add_theme_color_override(&"font_outline_color", P5Theme.BLACK)
	_hint_label.add_theme_constant_override(&"outline_size", 4)
	_root.add_child(_hint_label)

	# 9 号梗卡『我要验牌』按钮（左下牌堆旁，3D 版与 2D 后备版共用）
	_yanpai_btn = Button.new()
	_yanpai_btn.name = "YanpaiRerollButton"
	_yanpai_btn.process_mode = Node.PROCESS_MODE_ALWAYS
	_yanpai_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_yanpai_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_yanpai_btn.focus_mode = Control.FOCUS_NONE
	_yanpai_btn.visible = false
	_yanpai_btn.text = "我要验牌! (3) [R]"
	_yanpai_btn.add_theme_font_override(&"font", P5Theme.heavy_font())
	_yanpai_btn.add_theme_font_size_override(&"font_size", 17)
	_yanpai_btn.add_theme_color_override(&"font_color", P5Theme.WHITE)
	_yanpai_btn.add_theme_color_override(&"font_hover_color", Color(1.0, 0.94, 0.35))
	_yanpai_btn.add_theme_color_override(&"font_disabled_color", Color(0.62, 0.60, 0.58))
	var btn_norm := StyleBoxFlat.new()
	btn_norm.bg_color = P5Theme.RED
	btn_norm.border_color = P5Theme.CREAM
	btn_norm.set_border_width_all(3)
	btn_norm.set_corner_radius_all(8)
	btn_norm.shadow_color = P5Theme.BLACK
	btn_norm.shadow_size = 2
	btn_norm.shadow_offset = Vector2(3.0, 3.0)
	btn_norm.content_margin_left = 10.0
	btn_norm.content_margin_right = 10.0
	btn_norm.content_margin_top = 6.0
	btn_norm.content_margin_bottom = 6.0
	var btn_hover: StyleBoxFlat = btn_norm.duplicate() as StyleBoxFlat
	btn_hover.bg_color = Color(0.95, 0.14, 0.20)
	btn_hover.border_color = Color(1.0, 0.90, 0.22)
	var btn_dis: StyleBoxFlat = btn_norm.duplicate() as StyleBoxFlat
	btn_dis.bg_color = Color(0.24, 0.22, 0.24)
	btn_dis.border_color = Color(0.45, 0.43, 0.43)
	_yanpai_btn.add_theme_stylebox_override(&"normal", btn_norm)
	_yanpai_btn.add_theme_stylebox_override(&"hover", btn_hover)
	_yanpai_btn.add_theme_stylebox_override(&"pressed", btn_hover)
	_yanpai_btn.add_theme_stylebox_override(&"disabled", btn_dis)
	_yanpai_btn.pressed.connect(_on_yanpai_btn_pressed)
	_root.add_child(_yanpai_btn)
	_build_skill_replace_overlay()


func _build_skill_replace_overlay() -> void:
	_replace_overlay = Control.new()
	_replace_overlay.name = "SkillReplaceOverlay"
	_replace_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	_replace_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_replace_overlay.visible = false
	add_child(_replace_overlay)
	_replace_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.02, 0.04, 0.76)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_replace_overlay.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -280.0
	panel.offset_right = 280.0
	panel.offset_top = -175.0
	panel.offset_bottom = 175.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = P5Theme.BLACK
	sb.border_color = P5Theme.RED
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 26.0
	sb.content_margin_right = 26.0
	sb.content_margin_top = 20.0
	sb.content_margin_bottom = 20.0
	sb.shadow_color = P5Theme.RED
	sb.shadow_size = 3
	sb.shadow_offset = Vector2(6.0, 6.0)
	panel.add_theme_stylebox_override(&"panel", sb)
	_replace_overlay.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override(&"separation", 12)
	panel.add_child(vbox)

	var font: Font = P5Theme.heavy_font()
	_replace_title_label = Label.new()
	_replace_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_replace_title_label.text = "招式槽已满 · 选择替换"
	_replace_title_label.add_theme_font_override(&"font", font)
	_replace_title_label.add_theme_font_size_override(&"font_size", 28)
	_replace_title_label.add_theme_color_override(&"font_color", Palette.WEAPON_EVOLVED_GOLD)
	vbox.add_child(_replace_title_label)

	_replace_desc_label = Label.new()
	_replace_desc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_replace_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_replace_desc_label.text = ""
	_replace_desc_label.add_theme_font_override(&"font", font)
	_replace_desc_label.add_theme_font_size_override(&"font_size", 16)
	_replace_desc_label.add_theme_color_override(&"font_color", P5Theme.CREAM)
	vbox.add_child(_replace_desc_label)

	_replace_btn_f = _make_replace_btn(font, _slot_text(0), P5Theme.RED)
	_replace_btn_f.pressed.connect(choose_skill_replace.bind(0))
	vbox.add_child(_replace_btn_f)

	_replace_btn_c = _make_replace_btn(font, _slot_text(1), P5Theme.RED)
	_replace_btn_c.pressed.connect(choose_skill_replace.bind(1))
	vbox.add_child(_replace_btn_c)

	_replace_btn_cancel = _make_replace_btn(font, "放弃（保留原招式）" if Keys.touch else "[3 / Esc] 放弃（保留原招式）", Color(0.24, 0.22, 0.24))
	_replace_btn_cancel.pressed.connect(choose_skill_replace.bind(-1))
	vbox.add_child(_replace_btn_cancel)


func _slot_text(i: int) -> String:
	if Keys.touch:
		return "换掉招式%s" % ["一", "二"][i]
	return ["[1 / F] 替换 F 槽", "[2 / C] 替换 C 槽"][i]


func _make_replace_btn(font: Font, label_text: String, bg_col: Color) -> Button:
	var btn := Button.new()
	btn.process_mode = Node.PROCESS_MODE_ALWAYS
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.text = label_text
	btn.custom_minimum_size = Vector2(0.0, 56.0 if Keys.touch else 44.0) # 手指要按得准
	btn.add_theme_font_override(&"font", font)
	btn.add_theme_font_size_override(&"font_size", 18)
	btn.add_theme_color_override(&"font_color", P5Theme.WHITE)
	var sb_n := StyleBoxFlat.new()
	sb_n.bg_color = bg_col
	sb_n.border_color = P5Theme.CREAM
	sb_n.set_border_width_all(2)
	sb_n.set_corner_radius_all(6)
	var sb_h: StyleBoxFlat = sb_n.duplicate() as StyleBoxFlat
	sb_h.bg_color = bg_col.lightened(0.16)
	sb_h.border_color = Palette.WEAPON_EVOLVED_GOLD
	btn.add_theme_stylebox_override(&"normal", sb_n)
	btn.add_theme_stylebox_override(&"hover", sb_h)
	btn.add_theme_stylebox_override(&"pressed", sb_h)
	return btn


func _on_skill_replace_requested(new_skill_id: String, current_slots: Array) -> void:
	if RunState.run_ended or new_skill_id.is_empty():
		return
	var sdef: Dictionary = SkillDefs.get_def(new_skill_id)
	var new_name: String = String(sdef.get("name", new_skill_id))
	var new_cd: int = int(roundf(float(sdef.get("cooldown", 10.0))))
	var new_desc: String = String(sdef.get("desc", ""))
	var slot_f: String = SkillDefs.get_skill_name(String(current_slots[0])) if current_slots.size() > 0 else "空"
	var slot_c: String = SkillDefs.get_skill_name(String(current_slots[1])) if current_slots.size() > 1 else "空"

	if _replace_title_label != null:
		_replace_title_label.text = "招式槽已满 · 获得【%s】" % new_name
	if _replace_desc_label != null:
		_replace_desc_label.text = "冷却 %d 秒 · %s" % [new_cd, new_desc]
	if _replace_btn_f != null:
		_replace_btn_f.text = "%s（原：%s）" % [_slot_text(0), slot_f]
	if _replace_btn_c != null:
		_replace_btn_c.text = "%s（原：%s）" % [_slot_text(1), slot_c]

	# 关闭底层三选一卡片但保持暂停
	_finish_closing_immediately(false)
	_replace_open = true
	visible = true
	if _backdrop != null:
		_backdrop.visible = false
	if _root != null:
		_root.visible = false
	if _replace_overlay != null:
		_replace_overlay.visible = true
	FX.force_restore_time_scale()
	get_tree().paused = true
	skill_replace_opened.emit(new_skill_id, current_slots.duplicate())


func choose_skill_replace(slot_idx: int) -> void:
	if not _replace_open:
		return
	_replace_open = false
	if _replace_overlay != null:
		_replace_overlay.visible = false
	if _backdrop != null:
		_backdrop.visible = true
	if _root != null:
		_root.visible = true
	SFX.play("item_select")
	if RunState.build != null:
		var abandoned_sid: String = RunState.build.get_pending_replace_skill_id() if slot_idx < 0 else ""
		RunState.build.resolve_skill_replace(slot_idx)
		if slot_idx < 0 and not abandoned_sid.is_empty() and RunState.build.has_method("record_skill_replace_abandoned"):
			RunState.build.record_skill_replace_abandoned(abandoned_sid)
	if not _is_open and not _is_closing:
		visible = false
		if is_inside_tree():
			get_tree().paused = false


func _get_view_size() -> Vector2:
	var vp: Viewport = get_viewport()
	if vp != null:
		var sz: Vector2 = vp.get_visible_rect().size
		if sz.x > 10.0 and sz.y > 10.0:
			return sz
	return Vector2(1280.0, 720.0)


func _process(_delta: float) -> void:
	if _using_3d and (_is_open or _is_closing) and _stage_3d != null and _stage_3d.visible:
		_sync_3d_trash_badge_pos()
		_sync_yanpai_btn_pos()
		if _is_closing:
			var el: float = float(_stage_3d.call(&"get_stage_elapsed"))
			# 与 3D 舞台时间轴严格锁步：0.64s 之前保持 100% 不透明以完整呈现进桶与 +2 跳动，0.64s~0.74s 平滑淡出
			var fade_a: float = 1.0 if el < 0.64 else clampf(1.0 - (el - 0.64) / 0.10, 0.0, 1.0)
			_title_banner.modulate.a = fade_a
			if _custom_title_panel != null:
				_custom_title_panel.modulate.a = fade_a
			_title_key_badge.modulate.a = fade_a
			_hint_label.modulate.a = fade_a
			_trash_root.modulate.a = fade_a
			if _yanpai_btn != null:
				_yanpai_btn.modulate.a = fade_a


func _sync_yanpai_btn_pos() -> void:
	if _yanpai_btn == null or not _yanpai_btn.visible:
		return
	var vs: Vector2 = _get_view_size()
	var scale_h: float = vs.y / 720.0
	var bw: float = clampf(168.0 * scale_h, 136.0, 200.0)
	var bh: float = clampf(44.0 * scale_h, 36.0, 52.0)
	_yanpai_btn.size = Vector2(bw, bh)
	if _using_3d and _stage_3d != null and _stage_3d.visible and _stage_3d.has_method(&"get_deck_button_screen_pos"):
		var anchor: Vector2 = _stage_3d.call(&"get_deck_button_screen_pos") as Vector2
		_yanpai_btn.position = Vector2(
			clampf(anchor.x - bw * 0.42, 16.0, vs.x * 0.25),
			clampf(anchor.y, vs.y * 0.68, vs.y - bh - 24.0)
		)
	else:
		_yanpai_btn.position = Vector2(
			clampf(_deck_rect.position.x + (_deck_rect.size.x - bw) * 0.5, 16.0, vs.x * 0.25),
			clampf(_deck_rect.position.y + _deck_rect.size.y + 10.0, vs.y * 0.68, vs.y - bh - 24.0)
		)


func get_yanpai_button() -> Button:
	return _yanpai_btn


func _update_yanpai_button() -> void:
	if _yanpai_btn == null:
		return
	var is_sage: bool = false
	for opt: Dictionary in _current_options:
		if String(opt.get("choice_type", "")) == "sage_gift":
			is_sage = true
			break
	if RunState.build == null or is_sage or _is_preview_mode:
		_yanpai_btn.visible = false
		return
	var source: String = RunState.build.reroll_source()
	_yanpai_btn.visible = true
	_yanpai_btn.disabled = source.is_empty() or _is_rerolling or _is_closing
	match source:
		"yanpai":
			_yanpai_btn.text = "我要验牌! (%d) [R]" % RunState.build.yanpai_rerolls_left
		"free":
			_yanpai_btn.text = "免费重随 (%d) [R]" % RunState.build.free_rerolls_left
		_:
			_yanpai_btn.text = "重随 ¥%d [R]" % RunState.build.paid_reroll_cost()
	_sync_yanpai_btn_pos()


func _on_yanpai_btn_pressed() -> void:
	trigger_yanpai_reroll()


func trigger_yanpai_reroll() -> bool:
	if not _is_open or _is_closing or _is_rerolling or _is_preview_mode:
		return false
	if RunState.build == null or RunState.build.reroll_source().is_empty():
		return false
	if _using_3d and _stage_3d != null and _stage_3d.has_method(&"is_rerolling") and bool(_stage_3d.call(&"is_rerolling")):
		return false
	var new_opts: Array[Dictionary] = RunState.build.reroll_current_choice()
	if new_opts.is_empty():
		return false
	_current_options = new_opts
	SFX.play("card_flip", 0.5, 1.18)
	_update_yanpai_button()
	var skip_anim: bool = _should_skip_animations()
	if _using_3d and _stage_3d != null:
		if skip_anim:
			_stage_3d.set_stage_active(false)
		else:
			_stage_3d.call(&"play_reroll", _current_options, false)
		return true

	# 2D 后备版：把三张牌飞回牌堆再重新发牌
	if skip_anim:
		_clear_cards()
		_build_cards()
		_snap_opening_finished()
		return true

	_is_rerolling = true
	_update_yanpai_button()
	var deck_center: Vector2 = _deck_rect.position + _deck_rect.size * 0.5
	var gather_tw: Tween = create_tween()
	gather_tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_aux_tweens.append(gather_tw)
	gather_tw.set_parallel(true)
	for card: PokerCard in _cards:
		if not is_instance_valid(card):
			continue
		card.interactive = false
		gather_tw.tween_property(card, "position", deck_center - card.size * 0.5, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		gather_tw.tween_property(card, "scale", Vector2(0.32, 0.32), 0.18)
		gather_tw.tween_property(card, "modulate:a", 0.0, 0.18)
	gather_tw.set_parallel(false)
	gather_tw.tween_callback(func() -> void:
		_is_rerolling = false
		if not _is_open or _is_closing:
			return
		_clear_cards()
		_build_cards()
		_play_opening_animation()
		_update_yanpai_button()
	)
	return true


func _sync_3d_trash_badge_pos() -> void:
	if _stage_3d == null or _trash_root == null or _trash_count_panel == null:
		return
	var sp: Vector2 = _stage_3d.get_trash_badge_screen_pos()
	_trash_root.position = sp - _trash_root.size * 0.5
	_trash_count_panel.position = (_trash_root.size - _trash_count_panel.size) * 0.5


func _on_viewport_resized() -> void:
	if visible and not _is_closing:
		_layout_static_elements()
		if _using_3d:
			_sync_3d_trash_badge_pos()
		else:
			_relayout_open_cards()


func _layout_static_elements() -> void:
	var vs: Vector2 = _get_view_size()
	var scale_h: float = vs.y / 720.0

	# 标题条（居中偏上，留足空间避免中间牌 hover 时遮挡）
	var banner_h: float = clampf(120.0 * scale_h, 84.0, 146.0)
	var banner_w: float = banner_h * (float(TEX_TITLE_BANNER.get_width()) / maxf(1.0, float(TEX_TITLE_BANNER.get_height())))
	banner_w = minf(banner_w, vs.x * 0.52)
	_title_banner.size = Vector2(banner_w, banner_h)
	_title_banner.position = Vector2((vs.x - banner_w) * 0.5 - 24.0 * scale_h, vs.y * 0.095)
	_title_banner.pivot_offset = _title_banner.size * 0.5

	if _custom_title_panel != null:
		var ct_w: float = clampf(440.0 * scale_h, 300.0, vs.x * 0.54)
		var ct_h: float = clampf(72.0 * scale_h, 52.0, 86.0)
		_custom_title_panel.size = Vector2(ct_w, ct_h)
		_custom_title_panel.position = Vector2((vs.x - ct_w) * 0.5 - 20.0 * scale_h, vs.y * 0.105)
		_custom_title_panel.pivot_offset = _custom_title_panel.size * 0.5

	# 右侧 1 / 2 / 3 快捷键标牌
	var kb_w: float = clampf(114.0 * scale_h, 86.0, 140.0)
	var kb_h: float = clampf(38.0 * scale_h, 28.0, 46.0)
	_title_key_badge.size = Vector2(kb_w, kb_h)
	_title_key_badge.position = Vector2(_title_banner.position.x + banner_w - 18.0 * scale_h, _title_banner.position.y + banner_h * 0.42)
	_title_key_badge.rotation_degrees = -4.0
	_title_key_badge.pivot_offset = _title_key_badge.size * 0.5
	_title_key_badge.queue_redraw()

	# 左下角牌堆（x=8%, y=62%）
	var deck_h: float = clampf(138.0 * scale_h, 96.0, 168.0)
	var deck_w: float = deck_h * (float(TEX_DECK.get_width()) / maxf(1.0, float(TEX_DECK.get_height())))
	var deck_center := Vector2(vs.x * 0.088, vs.y * 0.62)
	_deck_rect.size = Vector2(deck_w, deck_h)
	_deck_rect.position = deck_center - _deck_rect.size * 0.5
	_deck_rect.pivot_offset = _deck_rect.size * 0.5

	# 右下角垃圾桶（耄耋头像左侧偏上）
	var trash_h: float = clampf(140.0 * scale_h, 96.0, 170.0)
	var trash_w: float = trash_h * (float(TEX_TRASH_BIN.get_width()) / maxf(1.0, float(TEX_TRASH_BIN.get_height())))
	var trash_center := Vector2(vs.x * 0.865, vs.y * 0.775)
	_trash_root.size = Vector2(trash_w, trash_h)
	_trash_root.position = trash_center - _trash_root.size * 0.5
	_trash_root.pivot_offset = Vector2(_trash_root.size.x * 0.5, _trash_root.size.y * 0.85)

	var badge_w: float = clampf(42.0 * scale_h, 32.0, 50.0)
	var badge_h: float = clampf(28.0 * scale_h, 22.0, 34.0)
	_trash_count_panel.size = Vector2(badge_w, badge_h)
	_trash_count_panel.position = Vector2(_trash_root.size.x * 0.5 - badge_w * 0.5, _trash_root.size.y * 0.56)
	_trash_count_panel.pivot_offset = _trash_count_panel.size * 0.5

	# 底部提示小字
	_hint_label.size = Vector2(vs.x * 0.60, 28.0)
	_hint_label.position = Vector2(vs.x * 0.20, vs.y * 0.905)
	_sync_yanpai_btn_pos()


func _compute_card_slots(count: int) -> Array[Dictionary]:
	var vs: Vector2 = _get_view_size()
	var card_h: float = clampf(vs.y * 0.515, 250.0, 410.0)
	var card_w: float = card_h * PokerCard.CARD_ASPECT
	var gap: float = clampf(24.0 * (vs.x / 1280.0), 14.0, 34.0)

	# 避免过宽时超出左右安全区
	var max_total_w: float = vs.x * 0.66
	var raw_total_w: float = card_w * float(count) + gap * float(maxi(0, count - 1))
	if raw_total_w > max_total_w and raw_total_w > 1.0:
		var shrink: float = max_total_w / raw_total_w
		card_w *= shrink
		card_h *= shrink
		gap *= shrink

	var total_w: float = card_w * float(count) + gap * float(maxi(0, count - 1))
	var start_x: float = (vs.x - total_w) * 0.5
	var center_y: float = vs.y * 0.580

	var slots: Array[Dictionary] = []
	var mid: float = float(count - 1) * 0.5
	for i: int in range(count):
		var offset_i: float = float(i) - mid
		var rot_deg: float = offset_i * 5.2
		var y_shift: float = absf(offset_i) * 14.0 - (6.0 if count == 3 and i == 1 else 0.0)
		var pos := Vector2(
			start_x + float(i) * (card_w + gap),
			center_y - card_h * 0.5 + y_shift
		)
		var z: int = 10 - int(absf(offset_i) * 2.0)
		slots.append({
			"size": Vector2(card_w, card_h),
			"pos": pos,
			"rot": deg_to_rad(rot_deg),
			"z": z,
		})
	return slots


func _relayout_open_cards() -> void:
	if _cards.is_empty():
		return
	var slots: Array[Dictionary] = _compute_card_slots(_cards.size())
	for i: int in range(_cards.size()):
		var card: PokerCard = _cards[i]
		if not is_instance_valid(card):
			continue
		var sl: Dictionary = slots[i]
		card.size = sl["size"] as Vector2
		card.base_position = sl["pos"] as Vector2
		card.base_rotation = float(sl["rot"])
		card.base_scale = Vector2.ONE
		card.base_z_index = int(sl["z"])
		card.position = card.base_position
		card.rotation = card.base_rotation
		card.scale = Vector2.ONE
		card.z_index = card.base_z_index


func _on_item_choice_requested(options: Array, reason: String) -> void:
	if RunState.run_ended or options.is_empty():
		return
	_open_options(options, reason, false)


## 供 --autoplay=cards 等预览截图构造自定义牌组（选牌时不写进 RunState.build）
func open_preview_options(options: Array, reason: String = "牌型展示") -> void:
	if options.is_empty():
		return
	_open_options(options, reason, true)


func _open_options(options: Array, reason: String, preview_mode: bool) -> void:
	# 若正在播上一轮收尾动画，立刻跳过收尾并展开新的一轮
	if _is_closing:
		_finish_closing_immediately(false)

	_kill_all_tweens()
	_clear_cards()

	_current_options.clear()
	for opt_v: Variant in options:
		if opt_v is Dictionary:
			_current_options.append((opt_v as Dictionary).duplicate(true))
	if _current_options.is_empty():
		return

	_is_preview_mode = preview_mode
	_current_reason = reason
	_is_rerolling = false
	_using_3d = Tuning.CARD_UI_3D
	_displayed_trash_count = RunState.build.discard_pile.size() if RunState.build != null else 0
	_update_trash_badge_text(_displayed_trash_count)

	var is_clown_title: bool = (reason == "小丑竟是我自己")
	if _custom_title_panel != null and _custom_title_label != null:
		_custom_title_panel.visible = is_clown_title
		_custom_title_panel.modulate.a = 1.0
		_custom_title_label.text = "🃏 %s" % reason
		_title_banner.visible = not is_clown_title

	if reason.strip_edges().is_empty():
		_hint_label.text = "按 1 / 2 / 3 或点击"
	else:
		_hint_label.text = "%s  ·  按 1 / 2 / 3 或点击" % reason
	if StageRun.active: # 上面已经有 1/2/3 的牌子，底下这行会压住炸弹栏
		_hint_label.text = ""

	_layout_static_elements()

	var skip_anim: bool = _should_skip_animations()
	if _using_3d:
		_deck_rect.visible = false
		_trash_rect.visible = false
		_cards_layer.visible = false
		if _stage_3d != null:
			if skip_anim:
				_stage_3d.set_stage_active(false)
			else:
				_stage_3d.open_options(_current_options, false, _displayed_trash_count)
				_sync_3d_trash_badge_pos()
	else:
		_deck_rect.visible = true
		_trash_rect.visible = true
		_cards_layer.visible = true
		if _stage_3d != null:
			_stage_3d.set_stage_active(false)
		_build_cards()

	_is_open = true
	_is_closing = false
	visible = true
	_update_yanpai_button()
	if _yanpai_btn != null:
		_yanpai_btn.modulate.a = 1.0
	FX.force_restore_time_scale()
	get_tree().paused = true
	SFX.play("item_popup")

	if skip_anim:
		_snap_opening_finished()
	elif _using_3d:
		_play_opening_animation_3d()
	else:
		_play_opening_animation()

	choice_opened.emit(_current_options.duplicate(true), reason)


func _build_cards() -> void:
	var slots: Array[Dictionary] = _compute_card_slots(_current_options.size())
	for i: int in range(_current_options.size()):
		var opt: Dictionary = _current_options[i]
		var sl: Dictionary = slots[i]
		var card := PokerCard.new()
		card.name = "PokerCard_%d" % i
		card.card_index = i
		card.size = sl["size"] as Vector2
		card.base_position = sl["pos"] as Vector2
		card.base_rotation = float(sl["rot"])
		card.base_scale = Vector2.ONE
		card.base_z_index = int(sl["z"])
		card.z_index = card.base_z_index
		card.setup(opt)
		card.card_clicked.connect(_on_card_clicked)
		_cards_layer.add_child(card)
		_cards.append(card)


func _snap_opening_finished() -> void:
	_backdrop.fade_alpha = 1.0
	_title_banner.modulate.a = 1.0
	_title_key_badge.modulate.a = 1.0
	_deck_rect.modulate.a = 1.0
	_deck_rect.rotation = 0.0
	_trash_root.modulate.a = 1.0
	_trash_root.rotation = 0.0
	_trash_root.scale = Vector2.ONE
	_hint_label.modulate.a = 1.0
	for card: PokerCard in _cards:
		if not is_instance_valid(card):
			continue
		card.position = card.base_position
		card.rotation = card.base_rotation
		card.scale = Vector2.ONE
		card.modulate.a = 1.0
		card.show_face()
		card.interactive = true


func _play_opening_animation() -> void:
	# 开场总时长严格控制 <= 0.6s（约 0.56s）
	var banner_target_pos: Vector2 = _title_banner.position
	var badge_target_pos: Vector2 = _title_key_badge.position
	var deck_target_pos: Vector2 = _deck_rect.position
	var deck_center: Vector2 = deck_target_pos + _deck_rect.size * 0.5

	_backdrop.fade_alpha = 0.0
	_title_banner.modulate.a = 1.0
	_title_banner.position = Vector2(-_title_banner.size.x - 40.0, banner_target_pos.y)
	_title_key_badge.position = Vector2(badge_target_pos.x - 240.0, badge_target_pos.y)
	_title_key_badge.modulate.a = 0.0
	_deck_rect.rotation_degrees = 0.0
	_deck_rect.scale = Vector2(0.72, 0.72)
	_deck_rect.modulate.a = 0.0
	_trash_root.rotation_degrees = 0.0
	_trash_root.scale = Vector2(0.70, 0.70)
	_trash_root.modulate.a = 0.0
	_hint_label.modulate.a = 0.0

	var tw: Tween = create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_opening_tween = tw

	# 背景淡入 + 标题条从左砸入 + 牌堆与垃圾桶出现
	tw.set_parallel(true)
	tw.tween_property(_backdrop, "fade_alpha", 1.0, 0.20)
	tw.tween_property(_title_banner, "position", banner_target_pos, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_title_key_badge, "position", badge_target_pos, 0.26).set_delay(0.06).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_title_key_badge, "modulate:a", 1.0, 0.18).set_delay(0.06)
	tw.tween_property(_deck_rect, "modulate:a", 1.0, 0.12)
	tw.tween_property(_deck_rect, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_trash_root, "modulate:a", 1.0, 0.18).set_delay(0.08)
	tw.tween_property(_trash_root, "scale", Vector2.ONE, 0.22).set_delay(0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_hint_label, "modulate:a", 1.0, 0.22).set_delay(0.28)

	# 牌堆轻抖洗牌（0.06s ~ 0.18s）
	var shake_tw: Tween = create_tween()
	shake_tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_aux_tweens.append(shake_tw)
	shake_tw.tween_interval(0.05)
	shake_tw.tween_property(_deck_rect, "rotation_degrees", -9.0, 0.04)
	shake_tw.tween_property(_deck_rect, "rotation_degrees", 8.0, 0.04)
	shake_tw.tween_property(_deck_rect, "rotation_degrees", -4.0, 0.03)
	shake_tw.tween_property(_deck_rect, "rotation_degrees", 0.0, 0.03)

	# 三张牌依次（间隔 0.08s）从牌堆飞到中央并翻面，最后一张在 0.10 + 0.16 + 0.30 = 0.56s 落位完成
	for i: int in range(_cards.size()):
		var card: PokerCard = _cards[i]
		card.interactive = false
		card.show_back()
		card.position = deck_center - card.size * 0.5
		card.rotation = deg_to_rad(-24.0 + float(i) * 8.0)
		card.scale = Vector2(0.32, 0.32)
		card.modulate.a = 0.0

		var delay: float = 0.10 + float(i) * 0.08
		var fly_dur: float = 0.30

		var c_tw: Tween = create_tween()
		c_tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_aux_tweens.append(c_tw)
		c_tw.tween_interval(delay)
		c_tw.tween_callback(func() -> void:
			if is_instance_valid(card):
				card.modulate.a = 1.0
				SFX.play("card_flip", -4.0, 0.96 + float(i) * 0.07)
		)
		c_tw.tween_property(card, "position", card.base_position, fly_dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		c_tw.parallel().tween_property(card, "rotation", card.base_rotation, fly_dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		c_tw.parallel().tween_property(card, "scale:y", 1.0, fly_dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		# 飞行途中同步完成牌背 -> 牌面翻转（scale.x 0.32 -> 0.02 换面 -> 1.0）
		c_tw.parallel().tween_method(func(t: float) -> void:
			if not is_instance_valid(card):
				return
			if t < 0.45:
				var p: float = t / 0.45
				card.scale.x = lerpf(0.32, 0.02, p)
			else:
				if card._is_showing_back:
					card.show_face()
				var p: float = (t - 0.45) / 0.55
				card.scale.x = lerpf(0.02, 1.0, 1.0 - pow(1.0 - p, 2.0))
		, 0.0, 1.0, fly_dur)
		c_tw.tween_callback(func() -> void:
			if is_instance_valid(card) and _is_open:
				card.show_face()
				card.scale = Vector2.ONE
				card.interactive = true
		)


func _play_opening_animation_3d() -> void:
	var banner_target_pos: Vector2 = _title_banner.position
	var badge_target_pos: Vector2 = _title_key_badge.position

	_backdrop.fade_alpha = 0.0
	_title_banner.modulate.a = 1.0
	_title_banner.position = Vector2(-_title_banner.size.x - 40.0, banner_target_pos.y)
	_title_key_badge.position = Vector2(badge_target_pos.x - 240.0, badge_target_pos.y)
	_title_key_badge.modulate.a = 0.0
	_trash_root.rotation_degrees = 0.0
	_trash_root.scale = Vector2(0.70, 0.70)
	_trash_root.modulate.a = 0.0
	_trash_count_panel.scale = Vector2.ONE
	_hint_label.modulate.a = 0.0
	_sync_3d_trash_badge_pos()

	var tw: Tween = create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_opening_tween = tw

	tw.set_parallel(true)
	tw.tween_property(_backdrop, "fade_alpha", 1.0, 0.20)
	tw.tween_property(_title_banner, "position", banner_target_pos, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_title_key_badge, "position", badge_target_pos, 0.26).set_delay(0.06).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_title_key_badge, "modulate:a", 1.0, 0.18).set_delay(0.06)
	tw.tween_property(_trash_root, "modulate:a", 1.0, 0.18).set_delay(0.08)
	tw.tween_property(_trash_root, "scale", Vector2.ONE, 0.22).set_delay(0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_hint_label, "modulate:a", 1.0, 0.22).set_delay(0.28)


func _on_3d_card_clicked(index: int) -> void:
	if not _is_open:
		return
	choose_index(index)


func _on_3d_trash_impact(discarded_count: int) -> void:
	if not _is_closing:
		return
	_displayed_trash_count += discarded_count
	_update_trash_badge_text(_displayed_trash_count)
	SFX.play("cloth_hit", -2.0, 1.15)
	if _trash_count_panel != null:
		var b_tw: Tween = create_tween()
		b_tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_aux_tweens.append(b_tw)
		b_tw.tween_property(_trash_count_panel, "scale", Vector2(1.44, 1.44), 0.07).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		b_tw.tween_property(_trash_count_panel, "scale", Vector2.ONE, 0.10)


func _on_3d_closing_finished() -> void:
	if _is_closing:
		_finish_closing_immediately(true)


func _on_card_clicked(card: PokerCard) -> void:
	if not _is_open or card == null:
		return
	choose_index(card.card_index)


func choose_index(index: int) -> void:
	if not _is_open or _current_options.is_empty():
		return
	if index < 0 or index >= _current_options.size():
		return

	_is_open = false
	SFX.play("item_select")

	# 立刻调用游戏构筑逻辑（测试和自动跑依赖同步生效）；预览模式不写入 RunState.build
	var chosen_id: String = String(_current_options[index].get("id", ""))
	var discarded_count: int = maxi(0, _current_options.size() - 1)
	if not _is_preview_mode and RunState.build != null:
		chosen_id = RunState.build.choose_item_by_index(index)
	item_chosen.emit(chosen_id)

	# 如果选择招式触发了槽满替换弹窗，直接交给替换弹窗维持暂停
	if _replace_open:
		return

	# 如果 choose_item_by_index 同步触发了结束或快进模式，直接瞬时关闭
	if _should_skip_animations() or RunState.run_ended:
		_finish_closing_immediately(true)
		return

	# 如果在上面的信号回调里立刻打开了新一轮，就不再播上一轮收尾
	if _is_open:
		return

	if _using_3d and _stage_3d != null:
		_play_closing_animation_3d(index, discarded_count)
	else:
		_play_closing_animation(index, discarded_count)


func _resume_game_now() -> void:
	_resumed_early = true
	_backdrop.fade_alpha = 0.0
	get_tree().paused = false


func _play_closing_animation_3d(chosen_idx: int, discarded_count: int) -> void:
	_is_closing = true
	_kill_all_tweens()
	_resume_game_now()
	_title_banner.modulate.a = 1.0
	if _custom_title_panel != null:
		_custom_title_panel.modulate.a = 1.0
	_title_key_badge.modulate.a = 1.0
	_hint_label.modulate.a = 1.0
	_trash_root.modulate.a = 1.0
	if _yanpai_btn != null:
		_yanpai_btn.disabled = true
	_stage_3d.start_closing(chosen_idx, discarded_count)


func _play_closing_animation(chosen_idx: int, discarded_count: int) -> void:
	_is_closing = true
	_kill_all_tweens()
	_resume_game_now()

	var vs: Vector2 = _get_view_size()
	var weapon_bar_target := Vector2(vs.x * 0.16, vs.y * 0.86)
	var trash_mouth_global: Vector2 = _trash_root.global_position + Vector2(_trash_root.size.x * 0.45, _trash_root.size.y * 0.28)

	for i: int in range(_cards.size()):
		var card: PokerCard = _cards[i]
		if not is_instance_valid(card):
			continue
		card.interactive = false
		if i == chosen_idx:
			card.show_face()
			card.z_index = 40
			var c_tw: Tween = create_tween()
			c_tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			c_tw.tween_property(card, "scale", Vector2(1.13, 1.13), 0.11).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			c_tw.tween_callback(func() -> void:
				if is_instance_valid(card):
					card.fly_to(weapon_bar_target - card.size * 0.5, 0.36, deg_to_rad(-18.0), Vector2(0.24, 0.24), true)
			)
		else:
			card.show_face()
			card.z_index = 30
			card.crumple_and_throw(trash_mouth_global, 0.42)

	# 收尾总控 Tween（总时长 0.56s <= 0.6s）
	var end_tw: Tween = create_tween()
	end_tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_closing_tween = end_tw

	# 纸团飞进桶的瞬间（0.40s）摇晃垃圾桶并把桶上数字 +discarded_count
	end_tw.tween_interval(0.39)
	end_tw.tween_callback(func() -> void:
		_displayed_trash_count += discarded_count
		_update_trash_badge_text(_displayed_trash_count)
		_shake_trash_bin()
		SFX.play("cloth_hit", -2.0, 1.15)
	)
	# 背景、标题、牌堆淡出（0.39s ~ 0.56s）
	end_tw.tween_property(_title_banner, "modulate:a", 0.0, 0.15)
	if _custom_title_panel != null:
		end_tw.parallel().tween_property(_custom_title_panel, "modulate:a", 0.0, 0.15)
	end_tw.parallel().tween_property(_title_key_badge, "modulate:a", 0.0, 0.15)
	end_tw.parallel().tween_property(_deck_rect, "modulate:a", 0.0, 0.15)
	end_tw.parallel().tween_property(_hint_label, "modulate:a", 0.0, 0.12)
	if _yanpai_btn != null:
		_yanpai_btn.disabled = true
		end_tw.parallel().tween_property(_yanpai_btn, "modulate:a", 0.0, 0.12)
	end_tw.tween_callback(func() -> void:
		_finish_closing_immediately(true)
	)


func _shake_trash_bin() -> void:
	if _trash_shake_tween != null and _trash_shake_tween.is_valid():
		_trash_shake_tween.kill()
	_trash_shake_tween = create_tween()
	_trash_shake_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_trash_shake_tween.tween_property(_trash_root, "scale", Vector2(1.18, 0.86), 0.05)
	_trash_shake_tween.parallel().tween_property(_trash_root, "rotation_degrees", -12.0, 0.05)
	_trash_shake_tween.tween_property(_trash_root, "scale", Vector2(0.94, 1.10), 0.05)
	_trash_shake_tween.parallel().tween_property(_trash_root, "rotation_degrees", 10.0, 0.05)
	_trash_shake_tween.tween_property(_trash_root, "scale", Vector2.ONE, 0.06)
	_trash_shake_tween.parallel().tween_property(_trash_root, "rotation_degrees", 0.0, 0.06)

	var b_tw: Tween = create_tween()
	b_tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	b_tw.tween_property(_trash_count_panel, "scale", Vector2(1.38, 1.38), 0.07).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	b_tw.tween_property(_trash_count_panel, "scale", Vector2.ONE, 0.09)


func _update_trash_badge_text(count: int) -> void:
	if _trash_count_label != null:
		_trash_count_label.text = str(maxi(0, count))


func _finish_closing_immediately(unpause_tree: bool) -> void:
	_is_closing = false
	_is_open = false
	_is_rerolling = false
	_is_preview_mode = false
	if _yanpai_btn != null:
		_yanpai_btn.visible = false
	_kill_all_tweens()
	_clear_cards()
	if _stage_3d != null:
		_stage_3d.finish_immediately()
	_current_options.clear()
	if RunState.build != null:
		_displayed_trash_count = RunState.build.discard_pile.size()
		_update_trash_badge_text(_displayed_trash_count)
	if unpause_tree:
		visible = false
		# 提前恢复过就别再动暂停状态，免得把玩家刚打开的暂停菜单关掉
		if is_inside_tree() and not _resumed_early:
			get_tree().paused = false
	_resumed_early = false


func _clear_cards() -> void:
	for card: PokerCard in _cards:
		if is_instance_valid(card):
			card.queue_free()
	_cards.clear()
	if _cards_layer != null:
		for child: Node in _cards_layer.get_children():
			child.queue_free()


func _kill_all_tweens() -> void:
	if _opening_tween != null and _opening_tween.is_valid():
		_opening_tween.kill()
	_opening_tween = null
	if _closing_tween != null and _closing_tween.is_valid():
		_closing_tween.kill()
	_closing_tween = null
	if _trash_shake_tween != null and _trash_shake_tween.is_valid():
		_trash_shake_tween.kill()
	_trash_shake_tween = null
	for tw: Tween in _aux_tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_aux_tweens.clear()


func _on_run_finished(_summary: Dictionary) -> void:
	if _replace_open:
		_replace_open = false
		if _replace_overlay != null:
			_replace_overlay.visible = false
		if _backdrop != null:
			_backdrop.visible = true
		if _root != null:
			_root.visible = true
		visible = false
		if is_inside_tree():
			get_tree().paused = false
	if _is_open or _is_closing:
		_finish_closing_immediately(true)


func _unhandled_input(event: InputEvent) -> void:
	if _replace_open:
		if event is InputEventKey:
			var rke: InputEventKey = event as InputEventKey
			if rke.pressed and not rke.echo:
				if rke.physical_keycode == KEY_1 or rke.physical_keycode == KEY_KP_1 or Keys.hit(rke, "skill1"):
					get_viewport().set_input_as_handled()
					choose_skill_replace(0)
				elif rke.physical_keycode == KEY_2 or rke.physical_keycode == KEY_KP_2 or Keys.hit(rke, "skill2"):
					get_viewport().set_input_as_handled()
					choose_skill_replace(1)
				elif rke.physical_keycode == KEY_3 or rke.physical_keycode == KEY_KP_3 or rke.physical_keycode == KEY_ESCAPE:
					get_viewport().set_input_as_handled()
					choose_skill_replace(-1)
		return
	if not _is_open:
		return
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo:
			if ke.physical_keycode == KEY_1 or ke.physical_keycode == KEY_KP_1:
				get_viewport().set_input_as_handled()
				choose_index(0)
			elif ke.physical_keycode == KEY_2 or ke.physical_keycode == KEY_KP_2:
				get_viewport().set_input_as_handled()
				choose_index(1)
			elif ke.physical_keycode == KEY_3 or ke.physical_keycode == KEY_KP_3:
				get_viewport().set_input_as_handled()
				choose_index(2)
			elif ke.physical_keycode == KEY_R:
				get_viewport().set_input_as_handled()
				trigger_yanpai_reroll()
