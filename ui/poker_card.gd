class_name PokerCard
extends Control
## 扑克牌三选一单张卡牌控件：
## - 读取 ui/kit/cards/layout.json 按归一化坐标摆放插画框、名牌条、描述区、左上与右下倒置角标
## - 支持 new_weapon / weapon_upgrade / evolution / item / dodge_node / sage_gift / meme 七种类型
## - 支持 normal / hover（上移 18px、放大 1.06、红光描边）/ pressed 状态
## - 提供暂停期间也能运行的 flip_to_face / fly_to / crumple_and_throw 动画接口

signal card_clicked(card: PokerCard)
signal card_hovered(card: PokerCard, is_hovered: bool)

const CARD_ASPECT: float = 398.0 / 554.0
const HOVER_LIFT_PX: float = 18.0
const HOVER_SCALE: float = 1.06

const LAYOUT_JSON_PATH: String = "res://ui/kit/cards/layout.json"
const TEX_FACE_NORMAL: Texture2D = preload("res://ui/kit/cards/face_normal.png")
const TEX_FACE_GOLD: Texture2D = preload("res://ui/kit/cards/face_gold.png")
const TEX_FACE_JOKER: Texture2D = preload("res://ui/kit/cards/face_joker.png")
const TEX_BACK: Texture2D = preload("res://ui/kit/cards/back.png")
const TEX_ART_RED: Texture2D = preload("res://ui/kit/cards/art_red.png")
const TEX_ART_GOLD: Texture2D = preload("res://ui/kit/cards/art_gold.png")
const TEX_ART_BLUE: Texture2D = preload("res://ui/kit/cards/art_blue.png")
const TEX_PAPER_A: Texture2D = preload("res://ui/kit/cards/paper_ball_a.png")
const TEX_PAPER_B: Texture2D = preload("res://ui/kit/cards/paper_ball_b.png")

const SUIT_SPADE: String = "spade"
const SUIT_HEART: String = "heart"
const SUIT_CLUB: String = "club"
const SUIT_DIAMOND: String = "diamond"
const SUIT_JOKER: String = "joker"

const COL_SUIT_RED := Color(0.84, 0.08, 0.14)
const COL_SUIT_BLACK := Color(0.08, 0.07, 0.08)
const COL_SUIT_GOLD := Color(0.98, 0.78, 0.12)
const COL_JOKER_LIGHT := Color(0.98, 0.94, 0.80)

static var _layout_cache: Dictionary = {}
static var _highlight_regex: RegEx = null
static var _upgrade_lv_regex: RegEx = null
static var _crumple_tex_cache: ImageTexture = null

var card_index: int = 0
var option_data: Dictionary = {}
var base_position: Vector2 = Vector2.ZERO
var base_rotation: float = 0.0
var base_scale: Vector2 = Vector2.ONE
var base_z_index: int = 0
var interactive: bool = true

var _face_key: String = "face_normal"
var _suit: String = SUIT_SPADE
var _rank_text: String = "A"
var _corner_color: Color = COL_SUIT_BLACK
var _is_showing_back: bool = false
var _is_crumpled: bool = false
var _is_used_crumpled: bool = false
var _is_hovered: bool = false
var _is_pressed: bool = false
var _state_tween: Tween = null
var _action_tween: Tween = null

var _glow_panel: Panel = null
var _face_root: Control = null
var _face_tex_rect: TextureRect = null
var _art_mask: PolyMask = null
var _art_bg_rect: TextureRect = null
var _art_content: Control = null
var _art_border: _ArtBorderOverlay = null
var _corner_tl: _CornerMarkControl = null
var _corner_br: _CornerMarkControl = null
var _name_label: Label = null
var _desc_rtl: RichTextLabel = null
var _back_rect: TextureRect = null
var _paper_rect: TextureRect = null
var _crumple_overlay: TextureRect = null
var _secondhand_badge: _SecondHandBadge = null


class _SecondHandBadge extends Control:
	var font: Font = null

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		P5Theme.draw_box(self, r, Color(0.76, 0.14, 0.12, 0.96), 7.0, P5Theme.BLACK, 2.5, Color(0.95, 0.86, 0.56, 0.95), Vector2(2.5, 2.5))
		var f: Font = font if font != null else P5Theme.heavy_font()
		var txt: String = "二手"
		var fsz: int = clampi(int(roundf(size.y * 0.54)), 11, 20)
		var tsz: Vector2 = f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fsz)
		var pos := Vector2((size.x - tsz.x) * 0.5, (size.y + tsz.y * 0.52) * 0.5)
		draw_string_outline(f, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fsz, 3, P5Theme.BLACK)
		draw_string(f, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fsz, Color(1.0, 0.94, 0.72))


class _ArtBorderOverlay extends Control:
	var points: PackedVector2Array = PackedVector2Array()
	var border_color: Color = Color(0.06, 0.05, 0.06)
	var border_width: float = 3.8

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if points.size() < 3:
			return
		var closed: PackedVector2Array = points.duplicate()
		closed.append(points[0])
		draw_polyline(closed, border_color, border_width, true)


class _DodgeArtControl extends Control:
	var branch_id: String = ""

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if branch_id.is_empty():
			return
		var side: float = minf(size.x, size.y)
		var c: Vector2 = size * 0.5
		# 背后垫一块亮圆盘：影子和井盖本身很黑，直接放在深蓝底上看不清
		draw_circle(c, side * 0.41, Color(0.62, 0.86, 1.0, 0.92))
		draw_circle(c, side * 0.33, Color(0.9, 0.97, 1.0, 0.95))
		var icon_rect := Rect2(c - Vector2(side, side) * 0.42, Vector2(side, side) * 0.84)
		DodgeTreeDefs.draw_branch_icon(self, branch_id, icon_rect)


class _FallbackSuitArtControl extends Control:
	var suit: String = SUIT_HEART
	var fill_color: Color = COL_SUIT_RED

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.34
		draw_circle(c, r * 1.15, Color(0.98, 0.94, 0.84, 0.92))
		draw_arc(c, r * 1.15, 0.0, TAU, 32, Color(0.08, 0.07, 0.08), 3.0, true)
		PokerCard.draw_suit_symbol(self, suit, c, r * 0.82, fill_color, Color(0.08, 0.07, 0.08))


class _CornerMarkControl extends Control:
	var rank_text: String = "A"
	var suit: String = SUIT_SPADE
	var fill_color: Color = COL_SUIT_BLACK
	var outline_color: Color = Color(0.0, 0.0, 0.0, 0.0)
	var is_joker: bool = false
	var inverted: bool = false
	var font: Font = null

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if font == null:
			return
		var w: float = size.x
		var h: float = size.y
		if inverted:
			draw_set_transform(Vector2(w, h), PI, Vector2.ONE)

		if is_joker:
			var letters: String = "JOKER"
			var fsz: int = clampi(int(roundf(h * 0.215)), 10, 22)
			var step_y: float = h * 0.195
			var start_y: float = fsz * 0.92
			for idx: int in range(letters.length()):
				var ch: String = letters.substr(idx, 1)
				var ch_sz: Vector2 = font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fsz)
				var pos := Vector2((w - ch_sz.x) * 0.5, start_y + float(idx) * step_y)
				if outline_color.a > 0.01:
					draw_string_outline(font, pos, ch, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fsz, 4, outline_color)
				draw_string(font, pos, ch, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fsz, fill_color)
			return

		var rank_fsz: int = clampi(int(roundf(h * 0.44)), 14, 34)
		var r_sz: Vector2 = font.get_string_size(rank_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, rank_fsz)
		var r_pos := Vector2((w - r_sz.x) * 0.5, h * 0.42)
		if outline_color.a > 0.01:
			draw_string_outline(font, r_pos, rank_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, rank_fsz, 4, outline_color)
		draw_string(font, r_pos, rank_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, rank_fsz, fill_color)

		var suit_center := Vector2(w * 0.5, h * 0.69)
		var suit_r: float = minf(w, h) * 0.21
		PokerCard.draw_suit_symbol(self, suit, suit_center, suit_r, fill_color, outline_color)


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	custom_minimum_size = Vector2(256.0, 356.0)
	size = Vector2(256.0, 356.0)
	pivot_offset = size * 0.5


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_nodes()
	if not mouse_entered.is_connected(_on_mouse_entered):
		mouse_entered.connect(_on_mouse_entered)
	if not mouse_exited.is_connected(_on_mouse_exited):
		mouse_exited.connect(_on_mouse_exited)
	if not resized.is_connected(_on_resized):
		resized.connect(_on_resized)
	_layout_children()


func _exit_tree() -> void:
	_kill_tweens()


func _kill_tweens() -> void:
	if _state_tween != null and _state_tween.is_valid():
		_state_tween.kill()
	_state_tween = null
	if _action_tween != null and _action_tween.is_valid():
		_action_tween.kill()
	_action_tween = null


func _ensure_nodes() -> void:
	if _face_root != null:
		return

	# Hover 红色外发光层（在牌面下方）
	_glow_panel = Panel.new()
	_glow_panel.name = "HoverGlow"
	_glow_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow_panel.visible = false
	var glow_sb := StyleBoxFlat.new()
	glow_sb.bg_color = Color(1.0, 0.12, 0.18, 0.22)
	glow_sb.border_color = Color(1.0, 0.16, 0.20, 0.96)
	glow_sb.set_border_width_all(4)
	glow_sb.set_corner_radius_all(18)
	glow_sb.shadow_color = Color(1.0, 0.08, 0.14, 0.92)
	glow_sb.shadow_size = 18
	glow_sb.shadow_offset = Vector2.ZERO
	_glow_panel.add_theme_stylebox_override(&"panel", glow_sb)
	add_child(_glow_panel)

	_face_root = Control.new()
	_face_root.name = "FaceRoot"
	_face_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_face_root)
	_face_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_face_tex_rect = TextureRect.new()
	_face_tex_rect.name = "FaceTemplate"
	_face_tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face_tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_face_tex_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_face_root.add_child(_face_tex_rect)
	_face_tex_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_art_mask = PolyMask.new()
	_art_mask.name = "ArtMask"
	_face_root.add_child(_art_mask)
	_art_mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_art_bg_rect = TextureRect.new()
	_art_bg_rect.name = "ArtBackground"
	_art_bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art_bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art_bg_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_art_mask.add_child(_art_bg_rect)

	_art_border = _ArtBorderOverlay.new()
	_art_border.name = "ArtBorder"
	_face_root.add_child(_art_border)
	_art_border.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_corner_tl = _CornerMarkControl.new()
	_corner_tl.name = "CornerTL"
	_corner_tl.font = P5Theme.heavy_font()
	_face_root.add_child(_corner_tl)

	_corner_br = _CornerMarkControl.new()
	_corner_br.name = "CornerBR"
	_corner_br.font = P5Theme.heavy_font()
	_corner_br.inverted = true
	_face_root.add_child(_corner_br)

	_name_label = Label.new()
	_name_label.name = "CardName"
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name_label.clip_text = true
	_name_label.add_theme_font_override(&"font", P5Theme.heavy_font())
	_face_root.add_child(_name_label)

	_desc_rtl = RichTextLabel.new()
	_desc_rtl.name = "CardDesc"
	_desc_rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desc_rtl.bbcode_enabled = true
	_desc_rtl.scroll_active = false
	_desc_rtl.fit_content = false
	_desc_rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_rtl.add_theme_font_override(&"normal_font", P5Theme.heavy_font())
	_desc_rtl.add_theme_font_override(&"bold_font", P5Theme.heavy_font())
	_desc_rtl.add_theme_color_override(&"default_color", P5Theme.INK)
	_desc_rtl.add_theme_constant_override(&"line_separation", 2)
	_face_root.add_child(_desc_rtl)

	_back_rect = TextureRect.new()
	_back_rect.name = "CardBack"
	_back_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back_rect.texture = TEX_BACK
	_back_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_back_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_back_rect.visible = false
	add_child(_back_rect)
	_back_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_paper_rect = TextureRect.new()
	_paper_rect.name = "PaperBall"
	_paper_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paper_rect.texture = TEX_PAPER_A
	_paper_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_paper_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_paper_rect.visible = false
	add_child(_paper_rect)
	_paper_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_crumple_overlay = TextureRect.new()
	_crumple_overlay.name = "CrumpleOverlay"
	_crumple_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crumple_overlay.texture = _get_crumple_texture()
	_crumple_overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_crumple_overlay.stretch_mode = TextureRect.STRETCH_SCALE
	_crumple_overlay.visible = false
	_face_root.add_child(_crumple_overlay)
	_crumple_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_secondhand_badge = _SecondHandBadge.new()
	_secondhand_badge.name = "SecondHandBadge"
	_secondhand_badge.font = P5Theme.heavy_font()
	_secondhand_badge.visible = false
	_face_root.add_child(_secondhand_badge)


func setup(opt: Dictionary) -> void:
	_ensure_nodes()
	option_data = opt.duplicate(true)
	_is_crumpled = false
	_paper_rect.visible = false

	var ctype: String = String(opt.get("choice_type", "item"))
	var wid: String = String(opt.get("weapon_id", ""))
	var iid: String = String(opt.get("id", ""))
	var branch_id: String = String(opt.get("branch", ""))
	var tex_path: String = String(opt.get("tex_path", ""))

	var face_tex: Texture2D = TEX_FACE_NORMAL
	var art_bg_tex: Texture2D = TEX_ART_RED
	var corner_outline := Color(0.0, 0.0, 0.0, 0.0)
	var name_color: Color = P5Theme.WHITE

	match ctype:
		"new_weapon":
			_face_key = "face_normal"
			face_tex = TEX_FACE_NORMAL
			art_bg_tex = TEX_ART_RED
			_suit = SUIT_SPADE
			_rank_text = "1"
			_corner_color = COL_SUIT_BLACK
		"weapon_upgrade":
			_face_key = "face_normal"
			face_tex = TEX_FACE_NORMAL
			art_bg_tex = TEX_ART_RED
			_suit = SUIT_SPADE
			_rank_text = _extract_upgrade_rank(opt)
			_corner_color = COL_SUIT_BLACK
		"evolution":
			_face_key = "face_gold"
			face_tex = TEX_FACE_GOLD
			art_bg_tex = TEX_ART_GOLD
			_suit = SUIT_SPADE
			_rank_text = "★"
			_corner_color = COL_SUIT_GOLD
			corner_outline = P5Theme.BLACK
			name_color = Color(1.0, 0.94, 0.68)
		"dodge_node":
			_face_key = "face_normal"
			face_tex = TEX_FACE_NORMAL
			art_bg_tex = TEX_ART_BLUE
			_suit = SUIT_CLUB
			_rank_text = str(maxi(1, int(opt.get("tier", 1))))
			_corner_color = COL_SUIT_BLACK
		"skill", "skill_up":
			_face_key = "face_normal"
			face_tex = TEX_FACE_NORMAL
			art_bg_tex = TEX_ART_RED
			_suit = SUIT_DIAMOND
			_rank_text = str(maxi(1, int(opt.get("level", 1))))
			_corner_color = COL_SUIT_RED
		"sage_gift":
			_face_key = "face_gold"
			face_tex = TEX_FACE_GOLD
			art_bg_tex = TEX_ART_GOLD
			_suit = SUIT_DIAMOND
			_rank_text = "K"
			_corner_color = COL_SUIT_RED
			corner_outline = P5Theme.WHITE
			name_color = Color(1.0, 0.95, 0.78)
		"meme":
			_face_key = "face_joker"
			face_tex = TEX_FACE_JOKER
			art_bg_tex = null
			_suit = SUIT_JOKER
			_rank_text = "JOKER"
			_corner_color = COL_JOKER_LIGHT
			corner_outline = P5Theme.BLACK
			name_color = P5Theme.INK
		"tarot":
			_face_key = "face_gold"
			face_tex = TEX_FACE_GOLD
			art_bg_tex = TEX_ART_GOLD
			_suit = SUIT_DIAMOND
			_rank_text = "★"
			_corner_color = COL_SUIT_GOLD
			corner_outline = P5Theme.BLACK
			name_color = Color(1.0, 0.94, 0.68)
		_:
			# 默认 item
			_face_key = "face_normal"
			face_tex = TEX_FACE_NORMAL
			art_bg_tex = TEX_ART_RED
			_suit = SUIT_HEART
			_rank_text = "A"
			_corner_color = COL_SUIT_RED

	_face_tex_rect.texture = face_tex
	_art_bg_rect.texture = art_bg_tex
	_art_bg_rect.visible = (art_bg_tex != null)
	_art_border.border_color = P5Theme.BLACK if ctype != "meme" else Color(0.08, 0.07, 0.08)

	# 重建插画主体节点
	if _art_content != null and is_instance_valid(_art_content):
		_art_content.queue_free()
		_art_content = null

	if ctype == "dodge_node":
		var d_ctrl := _DodgeArtControl.new()
		d_ctrl.branch_id = branch_id
		_art_mask.add_child(d_ctrl)
		_art_content = d_ctrl
	elif ctype in ["skill", "skill_up"] and SkillDefs.get_icon(String(opt.get("skill_id", ""))) != null:
		var ic := TextureRect.new()
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		ic.texture = SkillDefs.get_icon(String(opt["skill_id"]))
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_art_mask.add_child(ic)
		_art_content = ic
	elif ctype == "sage_gift":
		var s_tex: Texture2D = _safe_load_texture(tex_path)
		if s_tex != null:
			var tr := TextureRect.new()
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tr.texture = s_tex
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			_art_mask.add_child(tr)
			_art_content = tr
		else:
			_art_content = _add_fallback_suit_art(_suit, _corner_color)
	elif ctype == "meme":
		var m_tex: Texture2D = _safe_load_texture(tex_path)
		if m_tex != null:
			var tr := TextureRect.new()
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tr.texture = m_tex
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			_art_mask.add_child(tr)
			_art_content = tr
		else:
			_art_content = _add_fallback_suit_art(SUIT_DIAMOND, COL_SUIT_GOLD)
	elif ctype == "evolution" or ctype == "weapon_upgrade" or ctype == "new_weapon":
		var w_tex: Texture2D = null
		if ctype == "evolution" and not wid.is_empty():
			w_tex = _safe_load_texture("res://ui/kit/weapons/%s_evo.png" % wid)
		if w_tex == null and not wid.is_empty():
			w_tex = _safe_load_texture("res://ui/kit/weapons/%s.png" % String(opt.get("icon_weapon_id", wid)))
		if w_tex != null:
			var tr := TextureRect.new()
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tr.texture = w_tex
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			_art_mask.add_child(tr)
			_art_content = tr
		else:
			_art_content = _add_fallback_suit_art(_suit, _corner_color)
	else:
		# item
		var item_tex: Texture2D = _safe_load_texture("res://ui/kit/items/%s.png" % iid) if not iid.is_empty() else null
		if item_tex != null:
			var tr := TextureRect.new()
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tr.texture = item_tex
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			_art_mask.add_child(tr)
			_art_content = tr
		else:
			_art_content = _add_fallback_suit_art(_suit, _corner_color)

	# 角标配置
	var is_joker_card: bool = (ctype == "meme")
	_corner_tl.rank_text = _rank_text
	_corner_tl.suit = _suit
	_corner_tl.fill_color = _corner_color
	_corner_tl.outline_color = corner_outline
	_corner_tl.is_joker = is_joker_card
	_corner_tl.queue_redraw()

	_corner_br.rank_text = _rank_text
	_corner_br.suit = _suit
	# Joker 右下角落在米白描述框右侧，黑字白描边更清晰
	_corner_br.fill_color = P5Theme.INK if is_joker_card else _corner_color
	_corner_br.outline_color = P5Theme.CREAM if is_joker_card else corner_outline
	_corner_br.is_joker = is_joker_card
	_corner_br.queue_redraw()

	# 名牌条文字
	_name_label.text = String(opt.get("name", ""))
	_name_label.add_theme_color_override(&"font_color", name_color)
	if ctype == "meme":
		_name_label.add_theme_constant_override(&"outline_size", 0)
	else:
		_name_label.add_theme_color_override(&"font_outline_color", P5Theme.BLACK)
		_name_label.add_theme_constant_override(&"outline_size", 2)

	# 描述区文字（带 subtitle 与红字加粗数值高亮）
	_apply_description_text(opt)
	set_crumpled_used(bool(opt.get("crumpled", false)) or bool(opt.get("is_used", false)))
	_layout_children()
	show_face()


func set_crumpled_used(enabled: bool) -> void:
	_ensure_nodes()
	_is_used_crumpled = enabled
	if _crumple_overlay != null:
		_crumple_overlay.visible = enabled
	if _secondhand_badge != null:
		_secondhand_badge.visible = enabled
	if _face_root != null:
		# 皱卡整体叠偏黄陈旧色调，区分正常新卡
		_face_root.modulate = Color(0.95, 0.89, 0.70, 1.0) if enabled else Color.WHITE


func is_crumpled_used() -> bool:
	return _is_used_crumpled


static func _get_crumple_texture() -> ImageTexture:
	if _crumple_tex_cache != null:
		return _crumple_tex_cache
	var tw: int = 256
	var th: int = 356
	var img := Image.create(tw, th, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.86, 0.74, 0.42, 0.14))
	var rng := RandomNumberGenerator.new()
	rng.seed = 67067
	# 细微纸张泛黄与脏污噪点
	for y: int in range(0, th, 2):
		for x: int in range(0, tw, 2):
			var n: float = rng.randf()
			var edge_d: float = minf(minf(float(x) / float(tw), float(tw - x) / float(tw)), minf(float(y) / float(th), float(th - y) / float(th)))
			var edge_stain: float = clampf((0.12 - edge_d) / 0.12, 0.0, 1.0) * 0.28
			var col: Color
			if n < 0.14:
				col = Color(0.45, 0.34, 0.16, 0.16 + edge_stain)
			elif n > 0.88:
				col = Color(1.0, 0.96, 0.82, 0.14)
			else:
				col = Color(0.84, 0.72, 0.40, 0.10 + edge_stain)
			img.set_pixel(x, y, col)
			if x + 1 < tw:
				img.set_pixel(x + 1, y, col)
			if y + 1 < th:
				img.set_pixel(x, y + 1, col)
			if x + 1 < tw and y + 1 < th:
				img.set_pixel(x + 1, y + 1, col)
	# 14 条主次揉皱折痕（暗沟 + 亮脊配对，立体折纸质感）
	var creases: Array = [
		[Vector2(18, 26), Vector2(236, 178)],
		[Vector2(244, 52), Vector2(16, 268)],
		[Vector2(8, 152), Vector2(248, 214)],
		[Vector2(62, 10), Vector2(184, 344)],
		[Vector2(210, 14), Vector2(44, 336)],
		[Vector2(12, 296), Vector2(234, 242)],
		[Vector2(30, 88), Vector2(198, 42)],
		[Vector2(128, 12), Vector2(104, 348)],
		[Vector2(16, 206), Vector2(162, 344)],
		[Vector2(114, 18), Vector2(246, 122)],
		[Vector2(42, 180), Vector2(218, 310)],
		[Vector2(174, 86), Vector2(24, 198)],
	]
	for seg_v: Variant in creases:
		var seg: Array = seg_v as Array
		var p0: Vector2 = seg[0] as Vector2
		var p1: Vector2 = seg[1] as Vector2
		var diff: Vector2 = p1 - p0
		var steps: int = maxi(1, int(ceilf(diff.length())))
		var perp: Vector2 = diff.orthogonal().normalized()
		for s: int in range(steps + 1):
			var t: float = float(s) / float(steps)
			var jitter: float = sin(t * 17.0 + p0.x * 0.1) * 1.6
			var pt: Vector2 = p0.lerp(p1, t) + perp * jitter
			for d: int in range(-2, 3):
				var px: int = int(roundf(pt.x + perp.x * float(d)))
				var py: int = int(roundf(pt.y + perp.y * float(d)))
				if px < 0 or px >= tw or py < 0 or py >= th:
					continue
				var prev: Color = img.get_pixel(px, py)
				var add_c: Color
				if d <= 0:
					add_c = Color(0.24, 0.16, 0.06, 0.36 if d == 0 else 0.18)
				else:
					add_c = Color(1.0, 0.96, 0.84, 0.34 if d == 1 else 0.15)
				img.set_pixel(px, py, prev.blend(add_c))
	_crumple_tex_cache = ImageTexture.create_from_image(img)
	return _crumple_tex_cache


func _add_fallback_suit_art(p_suit: String, p_col: Color) -> Control:
	var fb := _FallbackSuitArtControl.new()
	fb.suit = p_suit
	fb.fill_color = p_col
	_art_mask.add_child(fb)
	return fb


func _on_resized() -> void:
	pivot_offset = size * 0.5
	_layout_children()


func _layout_children() -> void:
	if _face_root == null or size.x <= 1.0 or size.y <= 1.0:
		return
	var w: float = size.x
	var h: float = size.y
	var lay: Dictionary = _get_layout_for(_face_key)

	# 红色外发光层略宽于卡面
	_glow_panel.position = Vector2(-5.0, -5.0)
	_glow_panel.size = size + Vector2(10.0, 10.0)

	# 插画框多边形
	var raw_poly: Array = lay.get("art_poly", [[0.2588, 0.0993], [0.9221, 0.0993], [0.8317, 0.5596], [0.1231, 0.5596]]) as Array
	var pts := PackedVector2Array()
	var min_x: float = w
	var max_x: float = 0.0
	var min_y: float = h
	var max_y: float = 0.0
	for p_v: Variant in raw_poly:
		var pair: Array = p_v as Array
		var pt := Vector2(float(pair[0]) * w, float(pair[1]) * h)
		pts.append(pt)
		min_x = minf(min_x, pt.x)
		max_x = maxf(max_x, pt.x)
		min_y = minf(min_y, pt.y)
		max_y = maxf(max_y, pt.y)
	_art_mask.points = pts
	_art_mask.queue_redraw()
	_art_border.points = pts
	_art_border.border_color = Color(0.95, 0.78, 0.14) if _face_key == "face_joker" else P5Theme.BLACK
	_art_border.queue_redraw()

	var bbox := Rect2(Vector2(min_x, min_y), Vector2(max_x - min_x, max_y - min_y))
	_art_bg_rect.position = bbox.position - Vector2(3.0, 3.0)
	_art_bg_rect.size = bbox.size + Vector2(6.0, 6.0)

	# 计算平行四边形内接安全矩形（给智者画像与常规插画使用，保证不裁切）
	var safe_left: float = maxf(pts[0].x, pts[3].x) if pts.size() >= 4 else bbox.position.x
	var safe_right: float = minf(pts[1].x, pts[2].x) if pts.size() >= 4 else bbox.end.x
	var safe_top: float = bbox.position.y
	var safe_bot: float = bbox.end.y
	var safe_rect := Rect2(
		Vector2(safe_left, safe_top),
		Vector2(maxf(20.0, safe_right - safe_left), maxf(20.0, safe_bot - safe_top))
	)

	var ctype: String = String(option_data.get("choice_type", "item"))
	if _art_content != null and is_instance_valid(_art_content):
		if ctype == "meme" or (ctype in ["skill", "skill_up"] and _art_content is TextureRect):
			# 梗图照片、招式图铺满整个 art_poly 外接矩形并保持比例裁切（cover）
			_art_content.position = bbox.position - Vector2(2.0, 2.0)
			_art_content.size = bbox.size + Vector2(4.0, 4.0)
			_art_content.pivot_offset = _art_content.size * 0.5
			_art_content.rotation_degrees = 0.0
		elif ctype == "sage_gift":
			# 智者画像：安全内接矩形居中完整展示，绝不裁脸、不拉伸、不歪头
			var pad_x: float = safe_rect.size.x * 0.03
			var pad_y: float = safe_rect.size.y * 0.03
			_art_content.position = safe_rect.position + Vector2(pad_x, pad_y)
			_art_content.size = safe_rect.size - Vector2(pad_x * 2.0, pad_y * 2.0)
			_art_content.pivot_offset = _art_content.size * 0.5
			_art_content.rotation_degrees = 0.0
		else:
			# 武器 / 进化 / 道具 / 闪避：居中放在插画框内，带 -8° 轻微倾斜增强动感
			var center: Vector2 = bbox.get_center()
			var art_w: float = bbox.size.x * 0.72
			var art_h: float = bbox.size.y * 0.84
			_art_content.size = Vector2(art_w, art_h)
			_art_content.position = center - Vector2(art_w, art_h) * 0.5
			_art_content.pivot_offset = _art_content.size * 0.5
			_art_content.rotation_degrees = -8.0

	# 角标区域
	var tl_arr: Array = lay.get("corner_tl", [0.03, 0.02, 0.20, 0.20]) as Array
	var br_arr: Array = lay.get("corner_br", [0.80, 0.80, 0.97, 0.98]) as Array
	if ctype == "meme":
		# Joker 竖写 5 字母，避开顶部边角并贴合黑底左侧与右下米白边缘
		_corner_tl.position = Vector2(0.035 * w, 0.075 * h)
		_corner_tl.size = Vector2(0.13 * w, 0.26 * h)
		_corner_br.position = Vector2(0.82 * w, 0.745 * h)
		_corner_br.size = Vector2(0.105 * w, 0.185 * h)
	elif _face_key == "face_gold":
		# 金牌四角自带四角星，水平内移避开星尖，清晰不重叠
		_corner_tl.position = Vector2((float(tl_arr[0]) + 0.045) * w, (float(tl_arr[1]) + 0.025) * h)
		_corner_tl.size = Vector2((float(tl_arr[2]) - float(tl_arr[0])) * w, (float(tl_arr[3]) - float(tl_arr[1])) * h)
		_corner_br.position = Vector2((float(br_arr[0]) - 0.045) * w, (float(br_arr[1]) - 0.035) * h)
		_corner_br.size = Vector2((float(br_arr[2]) - float(br_arr[0])) * w, (float(br_arr[3]) - float(br_arr[1])) * h)
	else:
		_corner_tl.position = Vector2(float(tl_arr[0]) * w, float(tl_arr[1]) * h)
		_corner_tl.size = Vector2((float(tl_arr[2]) - float(tl_arr[0])) * w, (float(tl_arr[3]) - float(tl_arr[1])) * h)
		_corner_br.position = Vector2(float(br_arr[0]) * w, (float(br_arr[1]) - 0.015) * h)
		_corner_br.size = Vector2((float(br_arr[2]) - float(br_arr[0])) * w, (float(br_arr[3]) - float(br_arr[1])) * h)
	_corner_tl.queue_redraw()
	_corner_br.queue_redraw()

	# 名牌条（自动缩小字号防溢出）
	var nb_arr: Array = lay.get("name_bar_y", [0.5884, 0.7112]) as Array
	var nb_y0: float = float(nb_arr[0]) * h
	var nb_y1: float = float(nb_arr[1]) * h
	var nb_x0: float = 0.12 * w
	var nb_x1: float = 0.88 * w
	_name_label.position = Vector2(nb_x0, nb_y0)
	_name_label.size = Vector2(nb_x1 - nb_x0, nb_y1 - nb_y0)
	_fit_name_font_size()

	# 描述区（严守底部细横线之上，绝不压线）
	var dr_arr: Array = lay.get("desc_rect", [0.12, 0.7292, 0.80, 0.93]) as Array
	var dx0: float = minf(float(dr_arr[0]), 0.09) * w
	var dy0: float = float(dr_arr[1]) * h
	var dx1: float = (0.765 if _face_key == "face_gold" else float(dr_arr[2])) * w
	var dy1: float = minf(float(dr_arr[3]), 0.915) * h
	_desc_rtl.position = Vector2(dx0, dy0)
	_desc_rtl.size = Vector2(dx1 - dx0, dy1 - dy0)
	_apply_description_text(option_data)
	if _secondhand_badge != null:
		var bw: float = clampf(w * 0.30, 46.0, 82.0)
		var bh: float = clampf(h * 0.095, 22.0, 34.0)
		_secondhand_badge.size = Vector2(bw, bh)
		_secondhand_badge.position = Vector2(w - bw - w * 0.04, h * 0.03)
		_secondhand_badge.rotation_degrees = 8.0
		_secondhand_badge.pivot_offset = _secondhand_badge.size * 0.5
		_secondhand_badge.queue_redraw()


func _fit_name_font_size() -> void:
	if _name_label == null:
		return
	var txt: String = _name_label.text
	var font: Font = P5Theme.heavy_font()
	var max_w: float = maxf(24.0, _name_label.size.x - 10.0)
	var max_h: float = maxf(16.0, _name_label.size.y * 0.74)
	var fsz: int = clampi(int(roundf(minf(size.y * 0.068, max_h))), 14, 28)
	while fsz > 12:
		var m_sz: Vector2 = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fsz)
		if m_sz.x <= max_w:
			break
		fsz -= 1
	_name_label.add_theme_font_size_override(&"font_size", fsz)


func _apply_description_text(opt: Dictionary) -> void:
	if _desc_rtl == null:
		return
	var raw_desc: String = String(opt.get("desc", "")).strip_edges()
	var raw_sub: String = String(opt.get("subtitle", "")).strip_edges()

	# 根据描述框可用尺寸与总行数自适应字号，确保长文案绝不压底线或溢出
	var has_sub: bool = not raw_sub.is_empty()
	var box_w: float = maxf(60.0, _desc_rtl.size.x)
	var box_h: float = maxf(32.0, _desc_rtl.size.y)
	var base_fsz: int = clampi(int(roundf(size.y * 0.047)), 13, 18)
	var sub_fsz: int = maxi(10, base_fsz - 3)
	while base_fsz > 10:
		sub_fsz = maxi(9, base_fsz - 3)
		var est_h: float = _estimate_desc_height(raw_sub, raw_desc, box_w, base_fsz, sub_fsz, has_sub)
		if est_h <= box_h - 2.0:
			break
		base_fsz -= 1

	_desc_rtl.add_theme_constant_override(&"line_separation", 1)
	_desc_rtl.add_theme_font_size_override(&"normal_font_size", base_fsz)
	_desc_rtl.add_theme_font_size_override(&"bold_font_size", base_fsz)

	var bb: String = ""
	if has_sub:
		var esc_sub: String = _escape_bbcode(raw_sub)
		bb += "[color=#7a2428][font_size=%d]%s[/font_size][/color]\n" % [sub_fsz, esc_sub]
	bb += _format_desc_bbcode(raw_desc)
	_desc_rtl.text = bb


func _estimate_desc_height(sub_txt: String, desc_txt: String, box_w: float, base_fsz: int, sub_fsz: int, has_sub: bool) -> float:
	var total_h: float = 0.0
	if has_sub:
		var sub_chars_per_line: float = maxf(6.0, box_w / maxf(6.0, float(sub_fsz) * 0.72))
		var sub_lines: int = maxi(1, int(ceilf(float(sub_txt.length()) / sub_chars_per_line)))
		total_h += float(sub_lines) * (float(sub_fsz) * 1.28 + 1.0)
	var chars_per_line: float = maxf(6.0, box_w / maxf(7.0, float(base_fsz) * 0.92))
	var desc_lines: int = 0
	for para: String in desc_txt.split("\n"):
		desc_lines += maxi(1, int(ceilf(float(maxi(1, para.length())) / chars_per_line)))
	total_h += float(desc_lines) * (float(base_fsz) * 1.32 + 1.0)
	return total_h


func _escape_bbcode(text: String) -> String:
	return text.replace("[", "[lb]")


func _format_desc_bbcode(raw: String) -> String:
	var escaped: String = _escape_bbcode(raw)
	if _highlight_regex == null:
		_highlight_regex = RegEx.new()
		_highlight_regex.compile("([+＋\\-－×¥￥]?\\d+(?:[.,]\\d+)?(?:%|秒|m|s|层|次|颗|点|米)?|Lv\\.\\d+|wow)")
	return _highlight_regex.sub(escaped, "[color=#c81220][b]$1[/b][/color]", true)


func _extract_upgrade_rank(opt: Dictionary) -> String:
	if opt.has("level"):
		return str(int(opt["level"]))
	if opt.has("next_level"):
		return str(int(opt["next_level"]))
	var iid: String = String(opt.get("id", ""))
	if iid.begins_with("upg_"):
		var parts: PackedStringArray = iid.split("_")
		if parts.size() >= 3 and parts[parts.size() - 1].is_valid_int():
			return parts[parts.size() - 1]
	var nm: String = String(opt.get("name", ""))
	if _upgrade_lv_regex == null:
		_upgrade_lv_regex = RegEx.new()
		_upgrade_lv_regex.compile("Lv\\.(\\d+)\\s*$")
	var m: RegExMatch = _upgrade_lv_regex.search(nm)
	if m != null:
		return m.get_string(1)
	return "2"


func show_back() -> void:
	_ensure_nodes()
	_is_showing_back = true
	_face_root.visible = false
	_back_rect.visible = true
	_paper_rect.visible = false
	_glow_panel.visible = false


func show_face() -> void:
	_ensure_nodes()
	_is_showing_back = false
	_face_root.visible = not _is_crumpled
	_back_rect.visible = false
	_paper_rect.visible = _is_crumpled


func set_hovered_forced(hovered: bool, instant: bool = false) -> void:
	_is_hovered = hovered
	_is_pressed = false
	_apply_visual_state(instant)


func _gui_input(event: InputEvent) -> void:
	if not interactive or _is_crumpled or _is_showing_back:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_is_pressed = true
				_apply_visual_state(false)
			else:
				var was_pressed: bool = _is_pressed
				_is_pressed = false
				_apply_visual_state(false)
				if was_pressed and Rect2(Vector2.ZERO, size).has_point(mb.position):
					accept_event()
					card_clicked.emit(self)


func _on_mouse_entered() -> void:
	if not interactive or _is_crumpled or _is_showing_back:
		return
	_is_hovered = true
	_apply_visual_state(false)
	card_hovered.emit(self, true)


func _on_mouse_exited() -> void:
	if not _is_hovered and not _is_pressed:
		return
	_is_hovered = false
	_is_pressed = false
	_apply_visual_state(false)
	card_hovered.emit(self, false)


func _apply_visual_state(instant: bool) -> void:
	if _is_crumpled or _is_showing_back:
		return
	if _state_tween != null and _state_tween.is_valid():
		_state_tween.kill()
		_state_tween = null

	var target_pos: Vector2 = base_position
	var target_scale: Vector2 = base_scale
	var target_rot: float = base_rotation
	var show_glow: bool = false

	if _is_pressed:
		target_pos = base_position + Vector2(0.0, -HOVER_LIFT_PX + 5.0)
		target_scale = base_scale * 1.02
		target_rot = 0.0
		show_glow = true
		z_index = base_z_index + 20
	elif _is_hovered:
		target_pos = base_position + Vector2(0.0, -HOVER_LIFT_PX)
		target_scale = base_scale * HOVER_SCALE
		target_rot = 0.0
		show_glow = true
		z_index = base_z_index + 20
	else:
		z_index = base_z_index

	_glow_panel.visible = show_glow

	if instant or not is_inside_tree():
		position = target_pos
		scale = target_scale
		rotation = target_rot
		return

	_state_tween = create_tween()
	_state_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_state_tween.set_parallel(true)
	_state_tween.set_trans(Tween.TRANS_BACK if _is_hovered else Tween.TRANS_QUAD)
	_state_tween.set_ease(Tween.EASE_OUT)
	_state_tween.tween_property(self, "position", target_pos, 0.14)
	_state_tween.tween_property(self, "scale", target_scale, 0.14)
	_state_tween.tween_property(self, "rotation", target_rot, 0.14)


func flip_to_face(duration: float = 0.28) -> Tween:
	_ensure_nodes()
	show_back()
	if duration <= 0.001 or not is_inside_tree():
		show_face()
		scale = base_scale
		return null

	var tw: Tween = create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	var half_a: float = duration * 0.45
	var half_b: float = duration * 0.55
	tw.tween_property(self, "scale:x", 0.03, half_a).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(show_face)
	tw.tween_property(self, "scale:x", base_scale.x, half_b).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return tw


func fly_to(target: Vector2, duration: float = 0.32, target_rot: float = 0.0, target_scale: Vector2 = Vector2.ONE, fade_out: bool = false) -> Tween:
	_ensure_nodes()
	if _state_tween != null and _state_tween.is_valid():
		_state_tween.kill()
		_state_tween = null
	if duration <= 0.001 or not is_inside_tree():
		position = target
		rotation = target_rot
		scale = target_scale
		if fade_out:
			modulate.a = 0.0
		return null

	var tw: Tween = create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_CUBIC)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "position", target, duration)
	tw.tween_property(self, "rotation", target_rot, duration)
	tw.tween_property(self, "scale", target_scale, duration)
	if fade_out:
		tw.tween_property(self, "modulate:a", 0.0, duration * 0.85).set_delay(duration * 0.15)
	_action_tween = tw
	return tw


func crumple_and_throw(target_global_pos: Vector2, duration: float = 0.45) -> Tween:
	_ensure_nodes()
	interactive = false
	_is_hovered = false
	_is_pressed = false
	_glow_panel.visible = false
	if _state_tween != null and _state_tween.is_valid():
		_state_tween.kill()
		_state_tween = null

	var start_center: Vector2 = global_position + size * 0.5
	var end_center: Vector2 = target_global_pos
	var arc_height: float = clampf(start_center.distance_to(end_center) * 0.34, 105.0, 175.0)
	var ctrl_center: Vector2 = (start_center + end_center) * 0.5 + Vector2(0.0, -arc_height)
	var spin_dir: float = 1.0 if end_center.x >= start_center.x else -1.0
	var start_rot: float = rotation

	if duration <= 0.001 or not is_inside_tree():
		_switch_to_paper_ball()
		global_position = end_center - size * 0.5
		scale = Vector2(0.28, 0.28)
		modulate.a = 0.0
		return null

	var crumple_dur: float = duration * 0.24
	var fly_dur: float = duration * 0.76
	var tw: Tween = create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)

	# 第 1 段：迅速揉皱缩成团
	tw.tween_property(self, "scale", Vector2(0.46, 0.34), crumple_dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(self, "rotation", start_rot + spin_dir * 0.55, crumple_dur)
	tw.tween_callback(_switch_to_paper_ball)

	# 第 2 段：二次贝塞尔抛物线飞进垃圾桶，同时高速翻滚
	tw.tween_method(func(t: float) -> void:
		var u: float = 1.0 - t
		var p: Vector2 = u * u * start_center + 2.0 * u * t * ctrl_center + t * t * end_center
		global_position = p - size * 0.5
		rotation = start_rot + spin_dir * (0.55 + t * TAU * 1.8)
		var sc: float = lerpf(0.42, 0.22, t * t)
		scale = Vector2(sc, sc)
		if t > 0.84:
			modulate.a = lerpf(1.0, 0.0, (t - 0.84) / 0.16)
	, 0.0, 1.0, fly_dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	_action_tween = tw
	return tw


func _switch_to_paper_ball() -> void:
	_is_crumpled = true
	_face_root.visible = false
	_back_rect.visible = false
	_glow_panel.visible = false
	_paper_rect.texture = TEX_PAPER_A if (card_index % 2 == 0) else TEX_PAPER_B
	_paper_rect.visible = true
	scale = Vector2(0.42, 0.42)


static func _safe_load_texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


static func _get_layout_for(face_key: String) -> Dictionary:
	if _layout_cache.is_empty():
		var f: FileAccess = FileAccess.open(LAYOUT_JSON_PATH, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				_layout_cache = parsed as Dictionary
		if _layout_cache.is_empty():
			_layout_cache = {
				"face_normal": {
					"art_poly": [[0.2588, 0.0993], [0.9221, 0.0993], [0.8317, 0.5596], [0.1231, 0.5596]],
					"name_bar_y": [0.5884, 0.7112],
					"desc_rect": [0.12, 0.7292, 0.80, 0.93],
					"corner_tl": [0.03, 0.02, 0.20, 0.20],
					"corner_br": [0.80, 0.80, 0.97, 0.98],
				},
			}
	if _layout_cache.has(face_key) and _layout_cache[face_key] is Dictionary:
		return _layout_cache[face_key] as Dictionary
	return _layout_cache.get("face_normal", {}) as Dictionary


static func draw_suit_symbol(ci: CanvasItem, suit: String, center: Vector2, radius: float, fill_col: Color, outline_col: Color = Color(0, 0, 0, 0)) -> void:
	var has_out: bool = outline_col.a > 0.01
	var ow: float = maxf(1.8, radius * 0.22)
	match suit:
		SUIT_HEART:
			var pts := PackedVector2Array()
			var steps: int = 24
			for i: int in range(steps):
				var t: float = float(i) / float(steps) * TAU
				var hx: float = 16.0 * pow(sin(t), 3.0)
				var hy: float = -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
				pts.append(center + Vector2(hx, hy) * (radius / 15.5))
			ci.draw_colored_polygon(pts, fill_col)
			if has_out:
				var closed: PackedVector2Array = pts.duplicate()
				closed.append(pts[0])
				ci.draw_polyline(closed, outline_col, ow, true)
		SUIT_DIAMOND:
			var pts := PackedVector2Array([
				center + Vector2(0.0, -radius * 1.12),
				center + Vector2(radius * 0.86, 0.0),
				center + Vector2(0.0, radius * 1.12),
				center + Vector2(-radius * 0.86, 0.0),
			])
			ci.draw_colored_polygon(pts, fill_col)
			if has_out:
				var closed: PackedVector2Array = pts.duplicate()
				closed.append(pts[0])
				ci.draw_polyline(closed, outline_col, ow, true)
		SUIT_SPADE:
			var top_pts := PackedVector2Array()
			var steps: int = 24
			for i: int in range(steps):
				var t: float = float(i) / float(steps) * TAU
				var sx: float = 15.5 * pow(sin(t), 3.0)
				var sy: float = (12.5 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
				top_pts.append(center + Vector2(sx, sy - 2.5) * (radius / 15.5))
			var stem := PackedVector2Array([
				center + Vector2(-radius * 0.14, radius * 0.25),
				center + Vector2(radius * 0.14, radius * 0.25),
				center + Vector2(radius * 0.42, radius * 1.02),
				center + Vector2(-radius * 0.42, radius * 1.02),
			])
			if has_out:
				var out_top: PackedVector2Array = top_pts.duplicate()
				out_top.append(top_pts[0])
				ci.draw_polyline(out_top, outline_col, ow * 1.4, true)
				var out_stem: PackedVector2Array = stem.duplicate()
				out_stem.append(stem[0])
				ci.draw_polyline(out_stem, outline_col, ow * 1.2, true)
			ci.draw_colored_polygon(top_pts, fill_col)
			ci.draw_colored_polygon(stem, fill_col)
		SUIT_CLUB:
			var cr: float = radius * 0.48
			var p_top: Vector2 = center + Vector2(0.0, -radius * 0.42)
			var p_l: Vector2 = center + Vector2(-radius * 0.44, radius * 0.12)
			var p_r: Vector2 = center + Vector2(radius * 0.44, radius * 0.12)
			var stem := PackedVector2Array([
				center + Vector2(-radius * 0.14, radius * 0.16),
				center + Vector2(radius * 0.14, radius * 0.16),
				center + Vector2(radius * 0.40, radius * 1.02),
				center + Vector2(-radius * 0.40, radius * 1.02),
			])
			if has_out:
				ci.draw_circle(p_top, cr + ow * 0.5, outline_col)
				ci.draw_circle(p_l, cr + ow * 0.5, outline_col)
				ci.draw_circle(p_r, cr + ow * 0.5, outline_col)
			ci.draw_colored_polygon(stem, fill_col)
			ci.draw_circle(p_top, cr, fill_col)
			ci.draw_circle(p_l, cr, fill_col)
			ci.draw_circle(p_r, cr, fill_col)
			ci.draw_circle(center, radius * 0.22, fill_col)
