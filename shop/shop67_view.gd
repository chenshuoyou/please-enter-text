class_name Shop67View
extends Control

# 暂停菜单第 2 页：左侧“健身角（基础属性：花钱练）” + 右侧“67 商店”
# - 严格按参考图 shop_preview.jpg 构图：shop_bg.png（1536x1024）作背景、
#   胖蜘蛛侠 MJ 厨师长 owner.png 站在柜台后面且不挡“67 商店”招牌、
#   shop_bg.png y=668 以下单独切前景层盖住老板下半身
# - 全部动画使用 PROCESS_MODE_ALWAYS 与真实时间推进
# - 支持买新卡、买皱卡（血量上限 -3 最低 60）、以及“老板看你老实”抽卡（含 35% 耄耋扑上来抓老板改给新卡包）

signal shop_event_logged(msg: String)

const TEX_SHOP_BG: Texture2D = preload("res://ui/kit/shop67/shop_bg.png")
const TEX_OWNER: Texture2D = preload("res://ui/kit/shop67/owner.png")
const TEX_PAPER_A: Texture2D = preload("res://ui/kit/cards/paper_ball_a.png")
const TEX_PAPER_B: Texture2D = preload("res://ui/kit/cards/paper_ball_b.png")

const MAODIE_SWIPE_FRAMES: Array[Texture2D] = [
	preload("res://ui/kit/maodie_anim/swipe_0.png"),
	preload("res://ui/kit/maodie_anim/swipe_1.png"),
	preload("res://ui/kit/maodie_anim/swipe_2.png"),
	preload("res://ui/kit/maodie_anim/swipe_3.png"),
	preload("res://ui/kit/maodie_anim/swipe_4.png"),
	preload("res://ui/kit/maodie_anim/swipe_5.png"),
	preload("res://ui/kit/maodie_anim/swipe_6.png"),
]

const BG_W: float = 1536.0
const BG_H: float = 1024.0

var _world: Node = null
var _player: Node = null

var _gym_panel: PanelContainer = null
var _gym_cash_label: Label = null
var _stat_rows: Dictionary = {} # stat_id -> Dictionary of controls

var _stage_host: Control = null
var _stage_clip: Control = null
var _bg_rect: TextureRect = null
var _owner_rect: TextureRect = null
var _counter_fg_rect: TextureRect = null
var _bubble_panel: PanelContainer = null
var _bubble_label: Label = null
var _quota_label: Label = null
var _shelf_layer: Control = null
var _shelf_cards: Array[Dictionary] = []
var _gacha_btn: Button = null

# 抽卡动画覆盖层
var _gacha_overlay: Control = null
var _gacha_dim: ColorRect = null
var _gacha_title: Label = null
var _gacha_hint: Label = null
var _gacha_balls: Array[TextureRect] = []
var _gacha_maodie: TextureRect = null
var _gacha_pack_root: Control = null
var _gacha_pack_top: ColorRect = null
var _gacha_pack_bot: ColorRect = null
var _gacha_pack_lbl: Label = null
var _gacha_cards_layer: Control = null
var _gacha_cards: Array[PokerCard] = []

var _gacha_active: bool = false
var _gacha_picking: bool = false
var _gacha_elapsed: float = 0.0
var _gacha_data: Dictionary = {}
var _gacha_hiss_played: bool = false
var _gacha_cards_spawned: bool = false
var _gacha_maodie_shown: bool = false
var _gacha_pack_opened: bool = false

# 老板实时动画（真实时间）
var _last_usec: int = 0
var _anim_t: float = 0.0
var _owner_bounce_t: float = 0.0
var _owner_hurt_t: float = 0.0
var _owner_base_pos: Vector2 = Vector2.ZERO
var _owner_base_size: Vector2 = Vector2(220.0, 260.0)


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func setup_refs(world: Node, player: Node) -> void:
	_world = world
	_player = player


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_last_usec = Time.get_ticks_usec()
	_build_ui()
	resized.connect(_layout_stage)
	_stage_host.resized.connect(_layout_stage)
	if not RunState.cash_changed.is_connected(_on_cash_changed):
		RunState.cash_changed.connect(_on_cash_changed)
	if RunState.build != null:
		if not RunState.build.hero_stat_upgraded.is_connected(_on_stat_upgraded):
			RunState.build.hero_stat_upgraded.connect(_on_stat_upgraded)
		if not RunState.build.hero_auto_train_changed.is_connected(_on_auto_train_changed):
			RunState.build.hero_auto_train_changed.connect(_on_auto_train_changed)
		if not RunState.build.shop67_restocked.is_connected(_on_shop_restocked):
			RunState.build.shop67_restocked.connect(_on_shop_restocked)
	call_deferred("_layout_stage")


func _exit_tree() -> void:
	if RunState.cash_changed.is_connected(_on_cash_changed):
		RunState.cash_changed.disconnect(_on_cash_changed)
	if RunState.build != null:
		if RunState.build.hero_stat_upgraded.is_connected(_on_stat_upgraded):
			RunState.build.hero_stat_upgraded.disconnect(_on_stat_upgraded)
		if RunState.build.hero_auto_train_changed.is_connected(_on_auto_train_changed):
			RunState.build.hero_auto_train_changed.disconnect(_on_auto_train_changed)
		if RunState.build.shop67_restocked.is_connected(_on_shop_restocked):
			RunState.build.shop67_restocked.disconnect(_on_shop_restocked)


func _build_ui() -> void:
	var font: Font = P5Theme.heavy_font()

	var hbox := HBoxContainer.new()
	hbox.name = "ShopMainHBox"
	hbox.add_theme_constant_override(&"separation", 12)
	add_child(hbox)
	hbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# === 左侧：健身角（基础属性：花钱练） ===
	_gym_panel = PanelContainer.new()
	_gym_panel.name = "GymCornerPanel"
	_gym_panel.custom_minimum_size = Vector2(334.0, 0.0)
	_gym_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var gym_sb := StyleBoxFlat.new()
	gym_sb.bg_color = Color(0.08, 0.06, 0.08, 0.96)
	gym_sb.border_color = P5Theme.RED
	gym_sb.set_border_width_all(3)
	gym_sb.set_corner_radius_all(6)
	gym_sb.content_margin_left = 12.0
	gym_sb.content_margin_right = 12.0
	gym_sb.content_margin_top = 10.0
	gym_sb.content_margin_bottom = 10.0
	gym_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	gym_sb.shadow_size = 4
	gym_sb.shadow_offset = Vector2(3.0, 3.0)
	_gym_panel.add_theme_stylebox_override(&"panel", gym_sb)
	hbox.add_child(_gym_panel)

	var gym_v := VBoxContainer.new()
	gym_v.add_theme_constant_override(&"separation", 6)
	_gym_panel.add_child(gym_v)

	var gym_hdr := HBoxContainer.new()
	gym_v.add_child(gym_hdr)

	var gym_title := Label.new()
	gym_title.text = "健身角 · 基础属性"
	gym_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gym_title.add_theme_font_override(&"font", font)
	gym_title.add_theme_font_size_override(&"font_size", 20)
	gym_title.add_theme_color_override(&"font_color", P5Theme.CREAM)
	gym_hdr.add_child(gym_title)

	_gym_cash_label = Label.new()
	_gym_cash_label.text = "¥0"
	_gym_cash_label.add_theme_font_override(&"font", font)
	_gym_cash_label.add_theme_font_size_override(&"font_size", 18)
	_gym_cash_label.add_theme_color_override(&"font_color", Palette.COIN)
	gym_hdr.add_child(_gym_cash_label)

	var gym_sub := Label.new()
	gym_sub.text = "不占商店购买次数 · 开启「主练」自动升级"
	gym_sub.add_theme_font_override(&"font", font)
	gym_sub.add_theme_font_size_override(&"font_size", 11)
	gym_sub.add_theme_color_override(&"font_color", Color(0.84, 0.78, 0.68))
	gym_v.add_child(gym_sub)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	gym_v.add_child(scroll)

	var list_v := VBoxContainer.new()
	list_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_v.add_theme_constant_override(&"separation", 7)
	scroll.add_child(list_v)

	for sid: String in HeroStats.ORDER:
		_build_stat_row(list_v, sid, font)

	# === 右侧：67 商店主舞台 ===
	_stage_host = Control.new()
	_stage_host.name = "Shop67StageHost"
	_stage_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage_host.clip_contents = true
	hbox.add_child(_stage_host)

	var stage_bg_fill := ColorRect.new()
	stage_bg_fill.color = Color(0.06, 0.03, 0.04, 1.0)
	stage_bg_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_host.add_child(stage_bg_fill)
	stage_bg_fill.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_stage_clip = Control.new()
	_stage_clip.name = "ShopStageCanvas"
	_stage_clip.clip_contents = true
	_stage_host.add_child(_stage_clip)

	# 1. 背景层：shop_bg.png（1536×1024）
	_bg_rect = TextureRect.new()
	_bg_rect.name = "ShopBackground"
	_bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg_rect.texture = TEX_SHOP_BG
	_bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_stage_clip.add_child(_bg_rect)
	_bg_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# 2. 老板层：胖蜘蛛侠 MJ 厨师长 owner.png（绝不替换）
	_owner_rect = TextureRect.new()
	_owner_rect.name = "ShopOwnerMJ"
	_owner_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_owner_rect.texture = TEX_OWNER
	_owner_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_owner_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_stage_clip.add_child(_owner_rect)

	# 3. 柜台前景层：把 shop_bg.png y=668 以下切成前景层，盖在老板下半身上
	var fg_atlas := AtlasTexture.new()
	fg_atlas.atlas = TEX_SHOP_BG
	var cut_y: float = float(Tuning.SHOP_COUNTER_CUT_Y)
	fg_atlas.region = Rect2(0.0, cut_y, BG_W, BG_H - cut_y)
	_counter_fg_rect = TextureRect.new()
	_counter_fg_rect.name = "ShopCounterForeground"
	_counter_fg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_counter_fg_rect.texture = fg_atlas
	_counter_fg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_counter_fg_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_stage_clip.add_child(_counter_fg_rect)

	# 4. 老板气泡
	_bubble_panel = PanelContainer.new()
	_bubble_panel.name = "OwnerSpeechBubble"
	_bubble_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bub_sb := StyleBoxFlat.new()
	bub_sb.bg_color = P5Theme.WHITE
	bub_sb.border_color = P5Theme.BLACK
	bub_sb.set_border_width_all(3)
	bub_sb.set_corner_radius_all(12)
	bub_sb.content_margin_left = 14.0
	bub_sb.content_margin_right = 14.0
	bub_sb.content_margin_top = 8.0
	bub_sb.content_margin_bottom = 8.0
	bub_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	bub_sb.shadow_size = 3
	bub_sb.shadow_offset = Vector2(3.0, 3.0)
	_bubble_panel.add_theme_stylebox_override(&"panel", bub_sb)
	_stage_clip.add_child(_bubble_panel)

	_bubble_label = Label.new()
	_bubble_label.text = Shop67State.ENTER_LINES[0]
	_bubble_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bubble_label.add_theme_font_override(&"font", font)
	_bubble_label.add_theme_font_size_override(&"font_size", 16)
	_bubble_label.add_theme_color_override(&"font_color", P5Theme.INK)
	_bubble_panel.add_child(_bubble_label)

	# 5. 剩余购买次数角标（柜台左上）
	var quota_panel := PanelContainer.new()
	quota_panel.name = "QuotaBadge"
	quota_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var q_sb := P5Theme.style(P5Theme.BLACK, P5Theme.CREAM, 2, 0.14, P5Theme.RED)
	q_sb.content_margin_left = 12.0
	q_sb.content_margin_right = 12.0
	q_sb.content_margin_top = 4.0
	q_sb.content_margin_bottom = 4.0
	quota_panel.add_theme_stylebox_override(&"panel", q_sb)
	quota_panel.position = Vector2(14.0, 12.0)
	_stage_clip.add_child(quota_panel)

	_quota_label = Label.new()
	_quota_label.text = "本轮限购：2 / 2  ·  全场 ¥67"
	_quota_label.add_theme_font_override(&"font", font)
	_quota_label.add_theme_font_size_override(&"font_size", 14)
	_quota_label.add_theme_color_override(&"font_color", P5Theme.CREAM)
	quota_panel.add_child(_quota_label)

	# 6. 货架卡牌层（摆在柜台台面之上，2 新卡 + 最多 2 旧卡）
	_shelf_layer = Control.new()
	_shelf_layer.name = "ShopShelfLayer"
	_shelf_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_clip.add_child(_shelf_layer)
	_shelf_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# 7. 右下垃圾桶处抽卡按钮：“老板看你老实”
	_gacha_btn = Button.new()
	_gacha_btn.name = "HonestGachaButton"
	_gacha_btn.process_mode = Node.PROCESS_MODE_ALWAYS
	_gacha_btn.focus_mode = Control.FOCUS_NONE
	_gacha_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_gacha_btn.text = "老板看你老实\n抽纸团 ¥67"
	_gacha_btn.add_theme_font_override(&"font", font)
	_gacha_btn.add_theme_font_size_override(&"font_size", 14)
	_gacha_btn.add_theme_color_override(&"font_color", P5Theme.WHITE)
	var gb_n := StyleBoxFlat.new()
	gb_n.bg_color = P5Theme.RED
	gb_n.border_color = P5Theme.CREAM
	gb_n.set_border_width_all(3)
	gb_n.set_corner_radius_all(8)
	gb_n.shadow_color = P5Theme.BLACK
	gb_n.shadow_size = 3
	gb_n.shadow_offset = Vector2(3.0, 3.0)
	var gb_h: StyleBoxFlat = gb_n.duplicate() as StyleBoxFlat
	gb_h.bg_color = Color(0.95, 0.14, 0.18)
	gb_h.border_color = Palette.WEAPON_EVOLVED_GOLD
	_gacha_btn.add_theme_stylebox_override(&"normal", gb_n)
	_gacha_btn.add_theme_stylebox_override(&"hover", gb_h)
	_gacha_btn.add_theme_stylebox_override(&"pressed", gb_h)
	_gacha_btn.pressed.connect(start_gacha_ui)
	_stage_clip.add_child(_gacha_btn)

	_build_gacha_overlay(font)


func _build_stat_row(parent: VBoxContainer, stat_id: String, font: Font) -> void:
	var def: Dictionary = HeroStats.get_def(stat_id)
	var card := PanelContainer.new()
	card.name = "StatRow_%s" % stat_id
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.13, 0.11, 0.13, 0.96)
	sb.border_color = Color(0.45, 0.36, 0.32, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(5)
	sb.content_margin_left = 9.0
	sb.content_margin_right = 9.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	card.add_theme_stylebox_override(&"panel", sb)
	parent.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override(&"separation", 3)
	card.add_child(vbox)

	var top_h := HBoxContainer.new()
	top_h.add_theme_constant_override(&"separation", 6)
	vbox.add_child(top_h)

	var name_lbl := Label.new()
	name_lbl.text = "%s  Lv.0/10" % String(def.get("name", stat_id))
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.add_theme_font_override(&"font", font)
	name_lbl.add_theme_font_size_override(&"font_size", 15)
	name_lbl.add_theme_color_override(&"font_color", P5Theme.WHITE)
	top_h.add_child(name_lbl)

	var auto_btn := Button.new()
	auto_btn.process_mode = Node.PROCESS_MODE_ALWAYS
	auto_btn.focus_mode = Control.FOCUS_NONE
	auto_btn.toggle_mode = true
	auto_btn.text = "主练"
	auto_btn.custom_minimum_size = Vector2(54.0, 26.0)
	auto_btn.add_theme_font_override(&"font", font)
	auto_btn.add_theme_font_size_override(&"font_size", 12)
	var ab_off := StyleBoxFlat.new()
	ab_off.bg_color = Color(0.20, 0.18, 0.20)
	ab_off.border_color = Color(0.50, 0.46, 0.44)
	ab_off.set_border_width_all(2)
	ab_off.set_corner_radius_all(4)
	var ab_on := StyleBoxFlat.new()
	ab_on.bg_color = P5Theme.RED
	ab_on.border_color = Palette.WEAPON_EVOLVED_GOLD
	ab_on.set_border_width_all(2)
	ab_on.set_corner_radius_all(4)
	auto_btn.add_theme_stylebox_override(&"normal", ab_off)
	auto_btn.add_theme_stylebox_override(&"hover", ab_off)
	auto_btn.add_theme_stylebox_override(&"pressed", ab_on)
	auto_btn.pressed.connect(_on_auto_train_btn_pressed.bind(stat_id))
	top_h.add_child(auto_btn)

	var buy_btn := Button.new()
	buy_btn.process_mode = Node.PROCESS_MODE_ALWAYS
	buy_btn.focus_mode = Control.FOCUS_NONE
	buy_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	buy_btn.text = "¥67"
	buy_btn.custom_minimum_size = Vector2(92.0, 26.0)
	buy_btn.add_theme_font_override(&"font", font)
	buy_btn.add_theme_font_size_override(&"font_size", 13)
	var bb_n := StyleBoxFlat.new()
	bb_n.bg_color = Color(0.18, 0.56, 0.24)
	bb_n.border_color = P5Theme.CREAM
	bb_n.set_border_width_all(2)
	bb_n.set_corner_radius_all(4)
	var bb_h: StyleBoxFlat = bb_n.duplicate() as StyleBoxFlat
	bb_h.bg_color = Color(0.24, 0.72, 0.30)
	var bb_d := StyleBoxFlat.new()
	bb_d.bg_color = Color(0.22, 0.20, 0.22)
	bb_d.border_color = Color(0.38, 0.35, 0.35)
	bb_d.set_border_width_all(2)
	bb_d.set_corner_radius_all(4)
	buy_btn.add_theme_stylebox_override(&"normal", bb_n)
	buy_btn.add_theme_stylebox_override(&"hover", bb_h)
	buy_btn.add_theme_stylebox_override(&"pressed", bb_h)
	buy_btn.add_theme_stylebox_override(&"disabled", bb_d)
	buy_btn.pressed.connect(_on_buy_stat_pressed.bind(stat_id))
	top_h.add_child(buy_btn)

	var effect_lbl := Label.new()
	effect_lbl.text = "%s · %s" % [String(def.get("per_lv", "")), String(def.get("lv5", ""))]
	effect_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	effect_lbl.add_theme_font_override(&"font", font)
	effect_lbl.add_theme_font_size_override(&"font_size", 11)
	effect_lbl.add_theme_color_override(&"font_color", P5Theme.CREAM)
	vbox.add_child(effect_lbl)

	var mile_lbl := Label.new()
	mile_lbl.text = "%s | %s" % [String(def.get("lv5", "")), String(def.get("lv10", ""))]
	mile_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mile_lbl.add_theme_font_override(&"font", font)
	mile_lbl.add_theme_font_size_override(&"font_size", 10)
	mile_lbl.add_theme_color_override(&"font_color", Color(0.76, 0.72, 0.64))
	vbox.add_child(mile_lbl)

	_stat_rows[stat_id] = {
		"name_lbl": name_lbl,
		"auto_btn": auto_btn,
		"buy_btn": buy_btn,
		"effect_lbl": effect_lbl,
		"mile_lbl": mile_lbl,
	}


func _build_gacha_overlay(font: Font) -> void:
	_gacha_overlay = Control.new()
	_gacha_overlay.name = "ShopGachaOverlay"
	_gacha_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	_gacha_overlay.visible = false
	_gacha_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_gacha_overlay.gui_input.connect(_on_gacha_overlay_gui_input)
	_stage_clip.add_child(_gacha_overlay)
	_gacha_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_gacha_dim = ColorRect.new()
	_gacha_dim.color = Color(0.04, 0.02, 0.04, 0.56)
	_gacha_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gacha_overlay.add_child(_gacha_dim)
	_gacha_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_gacha_title = Label.new()
	_gacha_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gacha_title.text = "老板看你老实 · 垃圾桶淘货！"
	_gacha_title.add_theme_font_override(&"font", font)
	_gacha_title.add_theme_font_size_override(&"font_size", 24)
	_gacha_title.add_theme_color_override(&"font_color", Palette.WEAPON_EVOLVED_GOLD)
	_gacha_title.add_theme_color_override(&"font_outline_color", P5Theme.BLACK)
	_gacha_title.add_theme_constant_override(&"outline_size", 6)
	_gacha_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gacha_overlay.add_child(_gacha_title)

	_gacha_hint = Label.new()
	_gacha_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gacha_hint.text = "点击任意处跳过动画"
	_gacha_hint.add_theme_font_override(&"font", font)
	_gacha_hint.add_theme_font_size_override(&"font_size", 14)
	_gacha_hint.add_theme_color_override(&"font_color", P5Theme.CREAM)
	_gacha_hint.add_theme_color_override(&"font_outline_color", P5Theme.BLACK)
	_gacha_hint.add_theme_constant_override(&"outline_size", 4)
	_gacha_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gacha_overlay.add_child(_gacha_hint)

	# 3 个纸团
	_gacha_balls.clear()
	for i: int in range(3):
		var ball := TextureRect.new()
		ball.name = "PaperBall_%d" % i
		ball.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ball.texture = TEX_PAPER_A if (i % 2 == 0) else TEX_PAPER_B
		ball.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ball.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ball.size = Vector2(76.0, 76.0)
		ball.pivot_offset = ball.size * 0.5
		ball.visible = false
		_gacha_overlay.add_child(ball)
		_gacha_balls.append(ball)

	# 耄耋扑上来抓老板精灵
	_gacha_maodie = TextureRect.new()
	_gacha_maodie.name = "GachaMaodieSwipe"
	_gacha_maodie.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gacha_maodie.texture = MAODIE_SWIPE_FRAMES[0]
	_gacha_maodie.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_gacha_maodie.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_gacha_maodie.size = Vector2(260.0, 260.0)
	_gacha_maodie.pivot_offset = _gacha_maodie.size * 0.5
	_gacha_maodie.visible = false
	_gacha_overlay.add_child(_gacha_maodie)

	# 老板赔的新卡包（红黑金包装，撕开两半）
	_gacha_pack_root = Control.new()
	_gacha_pack_root.name = "NewCardPack"
	_gacha_pack_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gacha_pack_root.size = Vector2(180.0, 240.0)
	_gacha_pack_root.pivot_offset = _gacha_pack_root.size * 0.5
	_gacha_pack_root.visible = false
	_gacha_overlay.add_child(_gacha_pack_root)

	_gacha_pack_top = ColorRect.new()
	_gacha_pack_top.color = Palette.WEAPON_EVOLVED_GOLD
	_gacha_pack_top.position = Vector2(0.0, 0.0)
	_gacha_pack_top.size = Vector2(180.0, 56.0)
	_gacha_pack_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gacha_pack_root.add_child(_gacha_pack_top)

	_gacha_pack_bot = ColorRect.new()
	_gacha_pack_bot.color = P5Theme.RED
	_gacha_pack_bot.position = Vector2(0.0, 56.0)
	_gacha_pack_bot.size = Vector2(180.0, 184.0)
	_gacha_pack_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gacha_pack_root.add_child(_gacha_pack_bot)

	_gacha_pack_lbl = Label.new()
	_gacha_pack_lbl.text = "67 精选\n全新卡包"
	_gacha_pack_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gacha_pack_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_gacha_pack_lbl.position = Vector2(8.0, 74.0)
	_gacha_pack_lbl.size = Vector2(164.0, 130.0)
	_gacha_pack_lbl.add_theme_font_override(&"font", font)
	_gacha_pack_lbl.add_theme_font_size_override(&"font_size", 24)
	_gacha_pack_lbl.add_theme_color_override(&"font_color", P5Theme.WHITE)
	_gacha_pack_lbl.add_theme_color_override(&"font_outline_color", P5Theme.BLACK)
	_gacha_pack_lbl.add_theme_constant_override(&"outline_size", 5)
	_gacha_pack_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gacha_pack_root.add_child(_gacha_pack_lbl)

	_gacha_cards_layer = Control.new()
	_gacha_cards_layer.name = "GachaCardsLayer"
	_gacha_cards_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gacha_overlay.add_child(_gacha_cards_layer)
	_gacha_cards_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _layout_stage() -> void:
	if _stage_host == null or _stage_clip == null:
		return
	var avail: Vector2 = _stage_host.size
	if avail.x <= 10.0 or avail.y <= 10.0:
		return
	# 严格保持 1536x1024 (3:2) 画幅铺满居中
	var aspect: float = BG_W / BG_H
	var sw: float = avail.x
	var sh: float = sw / aspect
	if sh > avail.y:
		sh = avail.y
		sw = sh * aspect
	_stage_clip.size = Vector2(sw, sh)
	_stage_clip.position = (avail - Vector2(sw, sh)) * 0.5

	# 柜台前景层：对应原图 y=668..1024
	var cut_ratio: float = float(Tuning.SHOP_COUNTER_CUT_Y) / BG_H
	_counter_fg_rect.position = Vector2(0.0, sh * cut_ratio)
	_counter_fg_rect.size = Vector2(sw, sh * (1.0 - cut_ratio))

	# 老板（胖蜘蛛侠 MJ 厨师长）：参考 shop_preview.jpg 位置
	# 招牌底边约 y=300/1024，柜台顶边约 y=668/1024；头顶不挡住“67 商店”字，下半身落到 y=668 以下被柜台盖住
	var owner_h: float = sh * 0.445
	var tex_aspect: float = float(TEX_OWNER.get_width()) / maxf(1.0, float(TEX_OWNER.get_height()))
	var owner_w: float = owner_h * tex_aspect
	_owner_base_size = Vector2(owner_w, owner_h)
	_owner_base_pos = Vector2(sw * 0.50 - owner_w * 0.5, sh * 0.275)
	_owner_rect.size = _owner_base_size
	_owner_rect.position = _owner_base_pos
	_owner_rect.pivot_offset = Vector2(owner_w * 0.5, owner_h * 0.85)

	# 气泡：放在老板左侧货架上方，不压住招牌和老板脸
	_bubble_panel.position = Vector2(sw * 0.14, sh * 0.34)
	_bubble_panel.custom_minimum_size = Vector2(sw * 0.24, 48.0)
	_fit_bubble.call_deferred()

	# 右下垃圾桶抽卡按钮
	var gb_w: float = clampf(sw * 0.175, 118.0, 176.0)
	var gb_h: float = clampf(sh * 0.105, 52.0, 72.0)
	_gacha_btn.size = Vector2(gb_w, gb_h)
	_gacha_btn.position = Vector2(sw - gb_w - 14.0, sh - gb_h - 14.0)

	# 抽卡覆盖层标题与提示位置
	_gacha_title.position = Vector2(20.0, sh * 0.08)
	_gacha_title.size = Vector2(sw - 40.0, 40.0)
	_gacha_hint.position = Vector2(20.0, sh * 0.90)
	_gacha_hint.size = Vector2(sw - 40.0, 28.0)

	_layout_shelf_cards()
	if _gacha_picking:
		_layout_gacha_cards()


func open_view() -> void:
	if RunState.build != null and RunState.build.shop67 != null:
		RunState.build.shop67.refresh_shelf_validity(RunState.build)
		if RunState.build.shop67.is_sold_out():
			set_owner_bubble(Shop67State.SOLD_OUT_LINE)
		else:
			set_owner_bubble(RunState.build.shop67.pick_enter_line())
	_cancel_gacha_ui()
	refresh_all()
	_layout_stage()


func set_owner_bubble(line: String) -> void:
	if _bubble_label != null:
		_bubble_label.text = line
		_fit_bubble()
		_fit_bubble.call_deferred()


func _fit_bubble() -> void:
	if _bubble_panel != null:
		_bubble_panel.size = Vector2(_bubble_panel.custom_minimum_size.x, 0.0)


func get_owner_bubble_text() -> String:
	return _bubble_label.text if _bubble_label != null else ""


func trigger_owner_bounce() -> void:
	_owner_bounce_t = 0.28


func refresh_all() -> void:
	_refresh_gym_corner()
	_refresh_shelf_cards()


func _refresh_gym_corner() -> void:
	if _gym_cash_label != null:
		_gym_cash_label.text = RunState.format_money(RunState.cash_on_hand)
	if RunState.build == null or RunState.build.hero_stats == null:
		return
	var hs: HeroStats = RunState.build.hero_stats
	for sid: String in HeroStats.ORDER:
		if not _stat_rows.has(sid):
			continue
		var row: Dictionary = _stat_rows[sid] as Dictionary
		var lv: int = hs.get_level(sid)
		var def: Dictionary = HeroStats.get_def(sid)
		var name_lbl: Label = row["name_lbl"] as Label
		var auto_btn: Button = row["auto_btn"] as Button
		var buy_btn: Button = row["buy_btn"] as Button
		var effect_lbl: Label = row["effect_lbl"] as Label

		name_lbl.text = "%s  Lv.%d/%d" % [String(def.get("name", sid)), lv, Tuning.STAT_MAX_LEVEL]
		effect_lbl.text = hs.get_stat_effect_text(sid) if lv > 0 else String(def.get("per_lv", ""))
		auto_btn.set_pressed_no_signal(hs.auto_train_stat == sid)
		auto_btn.disabled = hs.is_maxed(sid)

		if hs.is_maxed(sid):
			buy_btn.text = "MAX"
			buy_btn.disabled = true
		else:
			var cost: int = hs.get_next_cost(sid)
			buy_btn.text = RunState.format_money(cost)
			buy_btn.disabled = RunState.cash_on_hand < cost


func _refresh_shelf_cards() -> void:
	for entry: Dictionary in _shelf_cards:
		var holder: Control = entry.get("holder") as Control
		if is_instance_valid(holder):
			holder.queue_free()
	_shelf_cards.clear()

	if RunState.build == null or RunState.build.shop67 == null:
		return
	var shop: Shop67State = RunState.build.shop67
	shop.refresh_shelf_validity(RunState.build)

	if _quota_label != null:
		_quota_label.text = "本轮限购：%d / %d  ·  全场 ¥%d  ·  废纸堆 %d" % [
			shop.purchases_left,
			Tuning.SHOP_MAX_PURCHASES_PER_RESTOCK,
			Tuning.SHOP_PRICE,
			shop.get_valid_trash_cards(RunState.build).size(),
		]

	if _gacha_btn != null:
		var can_g: bool = shop.can_gacha(RunState.build)
		_gacha_btn.visible = can_g
		_gacha_btn.text = "老板看你老实\n抽纸团 ¥%d" % Tuning.SHOP_PRICE

	var font: Font = P5Theme.heavy_font()
	for i: int in range(shop.stock_new.size()):
		var slot_n: Dictionary = shop.stock_new[i]
		_create_shelf_slot(slot_n, false, i, font)
	for j: int in range(shop.stock_used.size()):
		var slot_u: Dictionary = shop.stock_used[j]
		_create_shelf_slot(slot_u, true, j, font)
	_layout_shelf_cards()


func _create_shelf_slot(slot: Dictionary, is_used: bool, idx: int, font: Font) -> void:
	var holder := Control.new()
	holder.name = "ShelfSlot_%s_%d" % ["used" if is_used else "new", idx]
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shelf_layer.add_child(holder)

	var opt: Dictionary = slot.get("opt", {}) as Dictionary
	var sold: bool = bool(slot.get("sold", false))

	var card := PokerCard.new()
	card.setup(opt)
	card.set_crumpled_used(is_used)
	card.interactive = not sold
	card.modulate = Color(0.42, 0.40, 0.40, 0.65) if sold else Color.WHITE
	card.card_clicked.connect(_on_shelf_card_clicked.bind(is_used, idx))
	holder.add_child(card)
	card.custom_minimum_size = Vector2.ZERO

	var tag := Button.new()
	tag.process_mode = Node.PROCESS_MODE_ALWAYS
	tag.focus_mode = Control.FOCUS_NONE
	tag.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tag.disabled = sold
	if sold:
		tag.text = "已售罄"
	elif is_used:
		tag.text = "¥%d · 二手(HP上限-%d)" % [Tuning.SHOP_PRICE, Tuning.SHOP_USED_CARD_HP_PENALTY]
	else:
		tag.text = "¥%d · 全新" % Tuning.SHOP_PRICE
	tag.add_theme_font_override(&"font", font)
	tag.add_theme_font_size_override(&"font_size", 12)
	tag.add_theme_color_override(&"font_color", P5Theme.WHITE)
	var t_sb := StyleBoxFlat.new()
	t_sb.bg_color = Color(0.28, 0.25, 0.26) if sold else (Color(0.58, 0.34, 0.12) if is_used else P5Theme.RED)
	t_sb.border_color = P5Theme.CREAM
	t_sb.set_border_width_all(2)
	t_sb.set_corner_radius_all(5)
	tag.add_theme_stylebox_override(&"normal", t_sb)
	tag.add_theme_stylebox_override(&"hover", t_sb)
	tag.add_theme_stylebox_override(&"pressed", t_sb)
	tag.add_theme_stylebox_override(&"disabled", t_sb)
	tag.pressed.connect(func() -> void:
		_try_buy_shelf(is_used, idx)
	)
	holder.add_child(tag)

	_shelf_cards.append({
		"holder": holder,
		"card": card,
		"tag": tag,
		"is_used": is_used,
		"idx": idx,
	})


func _layout_shelf_cards() -> void:
	if _stage_clip == null or _shelf_cards.is_empty():
		return
	var sw: float = _stage_clip.size.x
	var sh: float = _stage_clip.size.y
	if sw <= 10.0 or sh <= 10.0:
		return
	var count: int = _shelf_cards.size()
	var card_h: float = clampf(sh * 0.315, 148.0, 224.0)
	var card_w: float = card_h * PokerCard.CARD_ASPECT
	var gap: float = clampf(sw * 0.022, 10.0, 24.0)
	var max_w: float = sw * 0.78
	var total_w: float = card_w * float(count) + gap * float(maxi(0, count - 1))
	if total_w > max_w and total_w > 1.0:
		var k: float = max_w / total_w
		card_w *= k
		card_h *= k
		gap *= k
		total_w = card_w * float(count) + gap * float(maxi(0, count - 1))
	var start_x: float = (sw - total_w) * 0.5 - (sw * 0.04 if _gacha_btn.visible else 0.0)
	var top_y: float = sh * 0.605
	for i: int in range(count):
		var entry: Dictionary = _shelf_cards[i]
		var holder: Control = entry["holder"] as Control
		var card: PokerCard = entry["card"] as PokerCard
		var tag: Button = entry["tag"] as Button
		holder.position = Vector2(start_x + float(i) * (card_w + gap), top_y)
		holder.size = Vector2(card_w, card_h + 32.0)
		card.size = Vector2(card_w, card_h)
		card.base_position = Vector2.ZERO
		card.position = Vector2.ZERO
		card.base_scale = Vector2.ONE
		card.scale = Vector2.ONE
		card.base_rotation = 0.0
		card.rotation = 0.0
		tag.position = Vector2(-4.0, card_h + 4.0)
		tag.size = Vector2(card_w + 8.0, 26.0)


func _on_shelf_card_clicked(_card: PokerCard, is_used: bool, idx: int) -> void:
	_try_buy_shelf(is_used, idx)


func buy_new_card(idx: int) -> Dictionary:
	return _try_buy_shelf(false, idx)


func buy_used_card(idx: int) -> Dictionary:
	return _try_buy_shelf(true, idx)


func _try_buy_shelf(is_used: bool, idx: int) -> Dictionary:
	if _gacha_active or RunState.build == null or RunState.build.shop67 == null:
		return {"ok": false}
	var res: Dictionary = RunState.build.shop67.buy_shelf_item(RunState.build, is_used, idx, _player)
	set_owner_bubble(String(res.get("line", Shop67State.BUY_LINE)))
	if bool(res.get("ok", false)):
		trigger_owner_bounce()
		SFX.play("item_select")
		refresh_all()
		shop_event_logged.emit("buy_%s:%s" % ["used" if is_used else "new", String((res.get("opt", {}) as Dictionary).get("id", ""))])
	else:
		SFX.play("dash_bonk", -4.0)
	return res


func _on_buy_stat_pressed(stat_id: String) -> void:
	if RunState.build == null:
		return
	var res: Dictionary = RunState.build.buy_hero_stat(stat_id)
	if bool(res.get("ok", false)):
		SFX.play("item_select", -1.0, 1.08)
		trigger_owner_bounce()
		set_owner_bubble("练得不错！%s Lv.%d！" % [String(res.get("name", "")), int(res.get("new_level", 1))])
		_refresh_gym_corner()
	else:
		SFX.play("dash_bonk", -4.0)
		if String(res.get("reason", "")) == "no_cash":
			set_owner_bubble(Shop67State.NO_CASH_LINE)


func _on_auto_train_btn_pressed(stat_id: String) -> void:
	if RunState.build == null:
		return
	RunState.build.set_auto_train_stat(stat_id)
	SFX.play("card_flip", -4.0)
	_refresh_gym_corner()


# === 抽卡：“老板看你老实” ===

func start_gacha_ui() -> Dictionary:
	if _gacha_active or RunState.build == null or RunState.build.shop67 == null:
		return {"ok": false}
	var res: Dictionary = RunState.build.shop67.start_gacha(RunState.build, _world)
	if not bool(res.get("ok", false)):
		set_owner_bubble(String(res.get("line", Shop67State.NO_CASH_LINE)))
		SFX.play("dash_bonk", -4.0)
		return res

	_gacha_data = res.duplicate(true)
	_gacha_active = true
	_gacha_picking = false
	_gacha_elapsed = 0.0
	_gacha_hiss_played = false
	_gacha_cards_spawned = false
	_gacha_maodie_shown = false
	_gacha_pack_opened = false

	_clear_gacha_cards()
	_gacha_overlay.visible = true
	_gacha_title.text = "老板看你老实 · 垃圾桶翻牌！"
	_gacha_hint.text = "点击任意处跳过动画"
	_gacha_maodie.visible = false
	_gacha_pack_root.visible = false
	for b: TextureRect in _gacha_balls:
		b.visible = true
		b.modulate.a = 1.0
		b.scale = Vector2.ONE

	trigger_owner_bounce()
	set_owner_bubble("来来来，全是好货……")
	SFX.play("card_flip", -2.0)
	refresh_all()
	return res


func is_gacha_active() -> bool:
	return _gacha_active


func is_gacha_picking() -> bool:
	return _gacha_picking


func skip_gacha_animation() -> void:
	if not _gacha_active or _gacha_picking:
		return
	var triggered: bool = bool(_gacha_data.get("maodie_triggered", false))
	if triggered:
		if not _gacha_hiss_played:
			_gacha_hiss_played = true
			SFX.play("maodie_hiss", 1.5)
		set_owner_bubble(Shop67State.MAODIE_SCRATCH_LINE)
		_gacha_title.text = "耄耋出手！老板赔你全新卡包 · 3 选 1（无代价）"
	else:
		_gacha_title.text = "纸团已展平 · 3 张二手皱卡挑 1 张（血量上限 -%d）" % Tuning.SHOP_USED_CARD_HP_PENALTY
	for b: TextureRect in _gacha_balls:
		b.visible = false
	_gacha_maodie.visible = false
	_gacha_pack_root.visible = false
	_enter_gacha_pick_phase()


func pick_gacha_option(index: int) -> Dictionary:
	if not _gacha_active or not _gacha_picking:
		return {"ok": false}
	var cards_arr: Array = _gacha_data.get("cards_to_pick", []) as Array
	if index < 0 or index >= cards_arr.size():
		return {"ok": false}
	var chosen_opt: Dictionary = cards_arr[index] as Dictionary
	var is_used: bool = bool(_gacha_data.get("is_used_result", true))
	var res: Dictionary = RunState.build.shop67.pick_gacha_card(RunState.build, chosen_opt, is_used, _player)
	set_owner_bubble(String(res.get("line", Shop67State.BUY_LINE)))
	trigger_owner_bounce()
	SFX.play("item_select")
	_cancel_gacha_ui()
	refresh_all()
	shop_event_logged.emit("gacha_pick_%s:%s" % ["used" if is_used else "pack", String(chosen_opt.get("id", ""))])
	return res


func _enter_gacha_pick_phase() -> void:
	if _gacha_cards_spawned:
		return
	_gacha_cards_spawned = true
	_gacha_picking = true
	_gacha_hint.text = "点击选择 1 张带走"
	_clear_gacha_cards()

	var cards_arr: Array = _gacha_data.get("cards_to_pick", []) as Array
	var is_used: bool = bool(_gacha_data.get("is_used_result", true))
	for i: int in range(cards_arr.size()):
		var opt: Dictionary = cards_arr[i] as Dictionary
		var card := PokerCard.new()
		card.card_index = i
		card.setup(opt)
		card.set_crumpled_used(is_used)
		card.interactive = true
		card.card_clicked.connect(func(_c: PokerCard) -> void:
			pick_gacha_option(i)
		)
		_gacha_cards_layer.add_child(card)
		_gacha_cards.append(card)
	_layout_gacha_cards()


func _layout_gacha_cards() -> void:
	if _stage_clip == null or _gacha_cards.is_empty():
		return
	var sw: float = _stage_clip.size.x
	var sh: float = _stage_clip.size.y
	var count: int = _gacha_cards.size()
	var ch: float = clampf(sh * 0.56, 220.0, 320.0)
	var cw: float = ch * PokerCard.CARD_ASPECT
	var gap: float = clampf(sw * 0.032, 16.0, 34.0)
	var total_w: float = cw * float(count) + gap * float(maxi(0, count - 1))
	var start_x: float = (sw - total_w) * 0.5
	var y_top: float = sh * 0.22
	for i: int in range(count):
		var card: PokerCard = _gacha_cards[i]
		if not is_instance_valid(card):
			continue
		card.size = Vector2(cw, ch)
		card.base_position = Vector2(start_x + float(i) * (cw + gap), y_top)
		card.position = card.base_position
		card.base_scale = Vector2.ONE
		card.scale = Vector2.ONE
		card.base_rotation = deg_to_rad((float(i) - float(count - 1) * 0.5) * 4.0)
		card.rotation = card.base_rotation


func _clear_gacha_cards() -> void:
	for c: PokerCard in _gacha_cards:
		if is_instance_valid(c):
			c.queue_free()
	_gacha_cards.clear()
	if _gacha_cards_layer != null:
		for ch: Node in _gacha_cards_layer.get_children():
			ch.queue_free()


func _cancel_gacha_ui() -> void:
	_gacha_active = false
	_gacha_picking = false
	_gacha_elapsed = 0.0
	_gacha_data.clear()
	_clear_gacha_cards()
	if _gacha_overlay != null:
		_gacha_overlay.visible = false


func _on_gacha_overlay_gui_input(event: InputEvent) -> void:
	if not _gacha_active or _gacha_picking:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			skip_gacha_animation()


func _process(_delta: float) -> void:
	var now_usec: int = Time.get_ticks_usec()
	var real_dt: float = clampf(float(now_usec - _last_usec) / 1_000_000.0, 0.0, 0.08)
	_last_usec = now_usec
	if not is_visible_in_tree():
		return

	_anim_t += real_dt
	_update_owner_animation(real_dt)
	if _gacha_active and not _gacha_picking:
		_update_gacha_animation(real_dt)


func _update_owner_animation(real_dt: float) -> void:
	if _owner_rect == null:
		return
	var bob_y: float = sin(_anim_t * 2.6) * 4.5
	var tilt_deg: float = sin(_anim_t * 1.45) * 2.8
	var sx: float = 1.0
	var sy: float = 1.0
	var shake_x: float = 0.0

	if _owner_bounce_t > 0.0:
		_owner_bounce_t = maxf(0.0, _owner_bounce_t - real_dt)
		var p: float = 1.0 - _owner_bounce_t / 0.28
		var env: float = sin(p * PI)
		sx = 1.0 + 0.14 * env
		sy = 1.0 - 0.10 * env
		bob_y -= 14.0 * env

	if _owner_hurt_t > 0.0:
		_owner_hurt_t = maxf(0.0, _owner_hurt_t - real_dt)
		shake_x = sin(_anim_t * 68.0) * 12.0 * (_owner_hurt_t / 0.9)
		tilt_deg += -10.0 * (_owner_hurt_t / 0.9)

	_owner_rect.position = _owner_base_pos + Vector2(shake_x, bob_y)
	_owner_rect.rotation_degrees = tilt_deg
	_owner_rect.scale = Vector2(sx, sy)


func _update_gacha_animation(real_dt: float) -> void:
	_gacha_elapsed += real_dt
	var sw: float = _stage_clip.size.x
	var sh: float = _stage_clip.size.y
	var bin_pos := Vector2(sw * 0.88, sh * 0.82)
	var triggered: bool = bool(_gacha_data.get("maodie_triggered", false))

	# 阶段 1（0.0 ~ 0.95s）：老板从垃圾桶掏出 3 个纸团抛物线扔到柜台上滚动
	if _gacha_elapsed < 0.95:
		for i: int in range(_gacha_balls.size()):
			var b: TextureRect = _gacha_balls[i]
			var target := Vector2(sw * (0.28 + float(i) * 0.22), sh * 0.66)
			var t: float = clampf((_gacha_elapsed - float(i) * 0.12) / 0.65, 0.0, 1.0)
			var u: float = 1.0 - t
			var ctrl: Vector2 = (bin_pos + target) * 0.5 + Vector2(0.0, -sh * 0.34)
			var pos: Vector2 = u * u * bin_pos + 2.0 * u * t * ctrl + t * t * target
			b.position = pos - b.size * 0.5
			b.rotation = t * TAU * 2.2
			b.scale = Vector2.ONE * lerpf(0.55, 1.0, t)
		return

	# 非耄耋分支：0.95 ~ 1.75s 纸团依次展开成皱卡 -> 1.75s 进入选卡
	if not triggered:
		var u_t: float = clampf((_gacha_elapsed - 0.95) / 0.75, 0.0, 1.0)
		for i: int in range(_gacha_balls.size()):
			var b: TextureRect = _gacha_balls[i]
			var local_t: float = clampf((u_t - float(i) * 0.18) / 0.55, 0.0, 1.0)
			b.scale = Vector2(lerpf(1.0, 2.2, local_t), lerpf(1.0, 0.2, local_t))
			b.modulate.a = 1.0 - local_t
		if _gacha_elapsed >= 1.75:
			for b: TextureRect in _gacha_balls:
				b.visible = false
			_gacha_title.text = "纸团已展平 · 3 张二手皱卡挑 1 张（血量上限 -%d）" % Tuning.SHOP_USED_CARD_HP_PENALTY
			_enter_gacha_pick_phase()
		return

	# 耄耋抓老板分支（0.95 ~ 3.10s，总时长远小于 5 秒）
	if not _gacha_hiss_played:
		_gacha_hiss_played = true
		_gacha_maodie_shown = true
		_owner_hurt_t = 0.95
		SFX.play("maodie_hiss", 1.8)
		set_owner_bubble(Shop67State.MAODIE_SCRATCH_LINE)
		_gacha_title.text = "哈！！耄耋扑上来抓老板！"

	# 0.95 ~ 1.85s：耄耋从右下角扑向老板并播放 swipe_0..6
	if _gacha_elapsed < 1.85:
		var mt: float = clampf((_gacha_elapsed - 0.95) / 0.90, 0.0, 1.0)
		_gacha_maodie.visible = true
		var start_m := Vector2(sw * 0.92, sh * 0.92)
		var end_m := Vector2(sw * 0.52, sh * 0.44)
		var leap_p: float = minf(1.0, mt * 2.2)
		_gacha_maodie.position = start_m.lerp(end_m, leap_p) - _gacha_maodie.size * 0.5
		var f_idx: int = clampi(int(floorf(mt * float(MAODIE_SWIPE_FRAMES.size()) * 1.4)) % MAODIE_SWIPE_FRAMES.size(), 0, MAODIE_SWIPE_FRAMES.size() - 1)
		_gacha_maodie.texture = MAODIE_SWIPE_FRAMES[f_idx]
		# 纸团被扫飞
		for i: int in range(_gacha_balls.size()):
			var b: TextureRect = _gacha_balls[i]
			b.position += Vector2(-260.0 * real_dt, -180.0 * real_dt)
			b.modulate.a = maxf(0.0, 1.0 - mt * 1.6)
		return

	# 1.85 ~ 2.95s：老板拿出全新卡包并撕开！
	_gacha_maodie.visible = false
	for b: TextureRect in _gacha_balls:
		b.visible = false
	_gacha_pack_root.visible = true
	var pt: float = clampf((_gacha_elapsed - 1.85) / 1.10, 0.0, 1.0)
	var pack_center := Vector2(sw * 0.5, sh * 0.52)
	_gacha_pack_root.position = pack_center - _gacha_pack_root.size * 0.5
	if pt < 0.45:
		var pop: float = pt / 0.45
		_gacha_pack_root.scale = Vector2.ONE * lerpf(0.3, 1.12, pop)
		_gacha_pack_top.position = Vector2.ZERO
		_gacha_pack_top.rotation_degrees = 0.0
	else:
		if not _gacha_pack_opened:
			_gacha_pack_opened = true
			SFX.play("card_gold", 0.5)
		var tear: float = (pt - 0.45) / 0.55
		_gacha_pack_root.scale = Vector2.ONE
		_gacha_pack_top.position = Vector2(tear * 140.0, -tear * 85.0)
		_gacha_pack_top.rotation_degrees = tear * 38.0
		_gacha_pack_root.modulate.a = 1.0 - tear * 0.75

	if _gacha_elapsed >= 3.00:
		_gacha_pack_root.visible = false
		_gacha_pack_root.modulate.a = 1.0
		_gacha_title.text = "老板赔你全新卡包 · 3 选 1（无代价！）"
		_enter_gacha_pick_phase()


func _on_cash_changed(_cash: int, _banked: int) -> void:
	if is_visible_in_tree():
		_refresh_gym_corner()


func _on_stat_upgraded(_stat_id: String, _new_lv: int, _is_auto: bool) -> void:
	if is_visible_in_tree():
		_refresh_gym_corner()


func _on_auto_train_changed(_stat_id: String) -> void:
	if is_visible_in_tree():
		_refresh_gym_corner()


func _on_shop_restocked(_new_lv: int) -> void:
	if is_visible_in_tree():
		refresh_all()
