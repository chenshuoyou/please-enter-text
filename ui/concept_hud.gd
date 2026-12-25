class_name ConceptHud
extends Control
## 按设定图 1:1 还原的 HUD 层。所有坐标都是在设定图（1280x720）上量出来的。
## 分层（从下到上）：
##   1 底板：各窗口下面的深色内底（back_*.png，CLIP_CHILDREN_AND_DRAW 严格裁剪）
##   2 动态填充：通缉进度、碎卡（红/米白交替斜格）、武器图标与冷却、冲刺斜格、血量
##   3 框架：设定图原样的边框/刻度/横幅，窗口处挖空（frame_*.png）——盖住填充的边缘
##   4 图标：炸弹（塔罗小牌条在 tarot_strip.gd）
##   5 文字
## 分数剪报字、连击星、头像在 hud.gd 里，排在本层之上。
## 数据不自己算，每帧从旧 HUD 节点读（旧节点留着但全透明），旧的信号/逻辑不用动。

const FRAME_TL: Texture2D = preload("res://ui/kit/frame_tl.png") # 设定图 (0,0) 起 530x170
const FRAME_WANTED: Texture2D = preload("res://ui/kit/frame_wanted.png") # (370,10) 起 540x95
const BACK_WANTED: Texture2D = preload("res://ui/kit/back_wanted.png")
const FRAME_BL: Texture2D = preload("res://ui/kit/frame_bl_left.png") # (0,490) 起 690x230，不含冲刺和炸弹
const FRAME_DASH: Texture2D = preload("res://ui/kit/frame_bl_dash.png") # 同一张图里的冲刺条和炸弹牌，整体右移给 5、6 号武器格让位
const SLOT_EXTRA: Texture2D = preload("res://ui/kit/weapon_slot_extra.png") # 4 号格的框，(384,580) 起 72x77
const BACK_BL: Texture2D = preload("res://ui/kit/back_bl.png")
const BOMB_TEX: Texture2D = preload("res://ui/kit/bomb_icon.png")

const RECT_TL := Rect2(0.0, 0.0, 530.0, 170.0)
const RECT_WANTED := Rect2(370.0, 10.0, 540.0, 95.0)
const RECT_BL := Rect2(0.0, 490.0, 690.0, 230.0)

# ---- 窗口精确四角（[TL, TR, BR, BL]，直接从 frame_*.png 透明洞量出，1280x720 坐标）
const WANTED_QUAD: Array[Vector2] = [
	Vector2(421.5, 52.0), Vector2(863.0, 45.5), Vector2(858.0, 60.5), Vector2(416.5, 64.5),
]
const SHARD_QUADS: Array = [
	[Vector2(196.0, 557.0), Vector2(233.5, 557.0), Vector2(231.0, 576.0), Vector2(193.0, 576.0)],
	[Vector2(238.0, 557.0), Vector2(276.5, 557.0), Vector2(273.5, 576.0), Vector2(235.5, 576.0)],
	[Vector2(280.5, 557.0), Vector2(319.0, 557.5), Vector2(316.0, 576.0), Vector2(277.5, 575.5)],
	[Vector2(323.0, 557.0), Vector2(361.5, 557.0), Vector2(358.5, 575.5), Vector2(320.0, 575.5)],
	[Vector2(365.5, 557.0), Vector2(404.5, 557.5), Vector2(401.5, 575.5), Vector2(362.5, 575.5)],
	[Vector2(408.5, 557.0), Vector2(447.0, 557.5), Vector2(444.5, 575.5), Vector2(405.5, 575.5)],
]
const SLOT_QUADS: Array = [
	[Vector2(195.6, 596.0), Vector2(244.7, 591.7), Vector2(241.0, 641.2), Vector2(197.6, 645.7)],
	[Vector2(261.6, 596.0), Vector2(310.7, 591.7), Vector2(307.0, 641.2), Vector2(263.6, 645.7)],
	[Vector2(327.6, 596.0), Vector2(376.7, 591.7), Vector2(373.0, 641.2), Vector2(329.6, 645.7)],
	[Vector2(393.6, 596.0), Vector2(442.7, 591.7), Vector2(439.0, 641.2), Vector2(395.6, 645.7)],
	[Vector2(459.6, 596.0), Vector2(508.7, 591.7), Vector2(505.0, 641.2), Vector2(461.6, 645.7)],
	[Vector2(525.6, 596.0), Vector2(574.7, 591.7), Vector2(571.0, 641.2), Vector2(527.6, 645.7)],
]
const SLOT_BAKED: int = 4 # 前 4 格的框画死在 FRAME_BL 里
const SLOT_STEP: float = 66.0
const DASH_DX: float = 134.0
const DASH_QUAD: Array[Vector2] = [
	Vector2(509.0 + DASH_DX, 628.5), Vector2(656.5 + DASH_DX, 628.5), Vector2(648.2 + DASH_DX, 648.0), Vector2(500.7 + DASH_DX, 648.0),
]
const DASH_COUNT: int = 10
const HP_QUAD: Array[Vector2] = [
	Vector2(200.0, 666.5), Vector2(442.0, 660.5), Vector2(432.5, 686.5), Vector2(191.0, 692.0),
]

var hud: Node = null
var group_tl: Control = null
var group_bl: Control = null
var stage: bool = false: # 画中世界：通缉星和红条照旧，下面那条黑底改写「第几幅、拆迁指标」
	set(v):
		stage = v
		if is_instance_valid(_top_root):
			_top_root.pivot_offset = Vector2(640.0, 0.0)
			_top_root.scale = Vector2.ONE * (0.92 if v else 1.0)
var stage_k: float = 0.0 # 拆迁指标完成多少
var _stage_shown: float = 0.0
var duel: bool = false # 关卡 Boss 战：上中这块慢慢收起来，把位置让给 Boss
var _top_root: Control = null
var _font: Font = null
var _layers: Array[Control] = []
var _wanted_title_fx: WantedTitleFx = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_font = P5Theme.heavy_font()
	group_tl = _make_group(0.0, 0.0, Vector2.ZERO, Callable(), Callable(), _draw_tl)
	var top_root: Control = _make_group(0.5, 0.0, Vector2(-640.0, 0.0), _back_top, _fill_top, _draw_top)
	_top_root = top_root
	_wanted_title_fx = WantedTitleFx.new()
	_wanted_title_fx.name = "WantedTitleFx"
	_wanted_title_fx.position = Vector2(488.0, 4.0)
	_wanted_title_fx.size = Vector2(300.0, 48.0)
	top_root.add_child(_wanted_title_fx)
	group_bl = _make_group(0.0, 1.0, Vector2(0.0, -720.0), _back_bl, _fill_bl, _draw_bl)


## 一组 = 底板(当遮罩) ⊃ 动态填充，再叠 框架+图标+文字
func _make_group(ax: float, ay: float, off: Vector2, back: Callable, fill: Callable, front: Callable) -> Control:
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.anchor_left = ax
	root.anchor_right = ax
	root.anchor_top = ay
	root.anchor_bottom = ay
	root.offset_left = off.x
	root.offset_top = off.y
	root.offset_right = off.x + 1280.0
	root.offset_bottom = off.y + 720.0
	add_child(root)
	if back.is_valid():
		var b := _Layer.new()
		b.painter = back
		b.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW # 填充只在底板（窗口形状）里显示
		b.size = Vector2(1280.0, 720.0)
		root.add_child(b)
		_layers.append(b)
		var f := _Layer.new()
		f.painter = fill
		f.size = Vector2(1280.0, 720.0)
		b.add_child(f)
		_layers.append(f)
	var fr := _Layer.new()
	fr.painter = front
	fr.size = Vector2(1280.0, 720.0)
	root.add_child(fr)
	_layers.append(fr)
	return root


func _process(delta: float) -> void:
	_stage_shown = lerpf(_stage_shown, stage_k, 1.0 - exp(-8.0 * delta))
	_top_root.modulate.a = move_toward(_top_root.modulate.a, 0.0 if duel else 1.0, delta * 3.0)
	_top_root.visible = _top_root.modulate.a > 0.01
	for l: Control in _layers:
		l.queue_redraw()


func _hud_val(name_: String) -> Variant:
	return hud.get(name_) if hud != null else null


## 在斜四边形 [TL, TR, BR, BL] 里按双线性坐标 (u0..u1, v0..v1) 切出一个斜率完全一致的子四边形
static func _quad_sub(q: Array, u0: float, u1: float, v0: float, v1: float) -> PackedVector2Array:
	var tl: Vector2 = q[0] as Vector2
	var tr: Vector2 = q[1] as Vector2
	var br: Vector2 = q[2] as Vector2
	var bl: Vector2 = q[3] as Vector2
	var top0: Vector2 = tl.lerp(tr, u0)
	var bot0: Vector2 = bl.lerp(br, u0)
	var top1: Vector2 = tl.lerp(tr, u1)
	var bot1: Vector2 = bl.lerp(br, u1)
	return PackedVector2Array([
		top0.lerp(bot0, v0),
		top1.lerp(bot1, v0),
		top1.lerp(bot1, v1),
		top0.lerp(bot0, v1),
	])


static func _quad_center(q: Array) -> Vector2:
	return ((q[0] as Vector2) + (q[1] as Vector2) + (q[2] as Vector2) + (q[3] as Vector2)) * 0.25


static func _quad_point(q: Array, u: float, v: float) -> Vector2:
	var top: Vector2 = (q[0] as Vector2).lerp(q[1] as Vector2, u)
	var bot: Vector2 = (q[3] as Vector2).lerp(q[2] as Vector2, u)
	return top.lerp(bot, v)


## 画一行字：center 是字的视觉中心
func _text(ci: CanvasItem, s: String, center: Vector2, fs: int, col: Color, outline: int = 0, rot: float = 0.0, out_col: Color = P5Theme.BLACK, max_w: float = 0.0) -> void:
	var sz: Vector2 = _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs)
	var k: float = 1.0
	if max_w > 0.0 and sz.x > max_w:
		k = max_w / sz.x
	ci.draw_set_transform(center, rot, Vector2(k, k))
	var pos := Vector2(-sz.x * 0.5, fs * 0.36)
	if outline > 0:
		ci.draw_string_outline(_font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, outline, out_col)
	ci.draw_string(_font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, col)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ================= 左上：横幅 + 存活/消灭标签 =================
func _draw_tl(ci: CanvasItem) -> void:
	ci.draw_texture_rect(FRAME_TL, RECT_TL, false)
	var lbl: Label = _hud_val("_survival_label") as Label
	if lbl == null:
		return
	var parts: PackedStringArray = lbl.text.split("   ")
	if parts.size() >= 2:
		_text(ci, parts[0], Vector2(78.0, 104.0), 19, P5Theme.INK, 0, deg_to_rad(-4.0), P5Theme.BLACK, 106.0)
		_text(ci, parts[1], Vector2(186.0, 96.0), 19, P5Theme.INK, 0, deg_to_rad(-5.0), P5Theme.BLACK, 96.0)


# ================= 上中：通缉 =================
func _back_top(ci: CanvasItem) -> void:
	ci.draw_texture_rect(BACK_WANTED, RECT_WANTED, false)


func _fill_top(ci: CanvasItem) -> void:
	# 按通缉斜框精确四边形填充：右端切口斜率与框一致，并被 BACK_WANTED 裁剪、FRAME_WANTED 压边
	var ratio: float = clampf(Investigation.get_level_ratio(), 0.0, 1.0)
	if ratio > 0.003:
		var red: Color = P5Theme.RED
		if Investigation.is_filling_recently:
			red = red.lerp(P5Theme.WHITE, 0.3 * (0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.014)))
		var u1: float = 1.012 if ratio >= 0.999 else ratio
		ci.draw_colored_polygon(_quad_sub(WANTED_QUAD, -0.01, u1, -0.15, 1.15), red)


func _draw_top(ci: CanvasItem) -> void:
	ci.draw_texture_rect(FRAME_WANTED, RECT_WANTED, false)
	if stage:
		_draw_stage_strip(ci)
	# 5 文字（通缉标题行已交由 _wanted_title_fx 绘制动效）
	var bar_txt: Label = _hud_val("_wanted_bar_text") as Label
	if bar_txt != null:
		_text(ci, bar_txt.text, Vector2(640.0, 55.0), 13, P5Theme.WHITE, 5)
	var info: Label = _hud_val("_wanted_info_label") as Label
	if info != null and info.text != "" and not StageRun.active:
		_text(ci, info.text, Vector2(640.0, 86.0), 14, P5Theme.WHITE, 4, 0.0, P5Theme.BLACK, 490.0)


## 下面那条黑底：拆迁指标从左往右涨，中间一道刻度 = 特殊 Boss 出场
const STRIP_QUAD: Array[Vector2] = [Vector2(385.5, 78.0), Vector2(894.0, 75.5), Vector2(886.0, 96.5), Vector2(391.5, 97.0)]
func _draw_stage_strip(ci: CanvasItem) -> void:
	var acc: Color = StageRun.def()["accent"]
	if _stage_shown > 0.004:
		ci.draw_colored_polygon(_quad_sub(STRIP_QUAD, 0.0, clampf(_stage_shown, 0.0, 1.0), 0.0, 1.0), Color(acc.darkened(0.25), 0.92))
	for at: float in [StageFlow.MID_AT, StageFlow.HEAVY_AT]:
		var m: PackedVector2Array = _quad_sub(STRIP_QUAD, at, at, 0.0, 1.0)
		ci.draw_line(m[0] + Vector2(3.0, 0.0), m[3] - Vector2(3.0, 0.0), P5Theme.CREAM, 2.5)
	var of: String = "第 %d 幅 / %d" % [StageRun.index + 1, StageRun.total()] if StageRun.total() > 0 else "无尽 · 第 %d 幅" % (StageRun.index + 1)
	_text(ci, "%s · %s · 拆迁 %d%%" % [of, StageRun.def()["name"], roundi(_stage_shown * 100.0)], Vector2(640.0, 86.0), 15, P5Theme.WHITE, 5, 0.0, P5Theme.BLACK, 480.0)


# ================= 左下 =================
func _back_bl(ci: CanvasItem) -> void:
	# 冲刺条的底也在这张图里：左半照画，右半跟着右移
	var ts: Vector2 = BACK_BL.get_size()
	var cut: float = 458.0
	var k: float = ts.x / RECT_BL.size.x
	ci.draw_texture_rect_region(BACK_BL, Rect2(0.0, RECT_BL.position.y, cut, RECT_BL.size.y), Rect2(0.0, 0.0, cut * k, ts.y))
	ci.draw_texture_rect_region(BACK_BL, Rect2(cut + DASH_DX, RECT_BL.position.y, RECT_BL.size.x - cut, RECT_BL.size.y), Rect2(cut * k, 0.0, ts.x - cut * k, ts.y))
	for i: int in range(SLOT_BAKED, SLOT_QUADS.size()):
		ci.draw_colored_polygon(_quad_sub(SLOT_QUADS[i] as Array, -0.05, 1.05, -0.05, 1.05), Color(0.10, 0.09, 0.095))


func _fill_bl(ci: CanvasItem) -> void:
	_fill_shards(ci)
	_fill_weapons(ci)
	_fill_hp(ci)
	_fill_dash(ci)


func _draw_bl(ci: CanvasItem) -> void:
	ci.draw_texture_rect(FRAME_BL, RECT_BL, false)
	ci.draw_texture_rect(FRAME_DASH, Rect2(RECT_BL.position + Vector2(DASH_DX, 0.0), RECT_BL.size), false)
	for i: int in range(SLOT_BAKED, SLOT_QUADS.size()):
		ci.draw_texture_rect(SLOT_EXTRA, Rect2(384.0 + SLOT_STEP * float(i - SLOT_BAKED + 1), 580.0, 72.0, 77.0), false)
	# 4 图标
	ci.draw_texture_rect(BOMB_TEX, Rect2(455.0 + DASH_DX, 649.0, 46.0, 46.0), false)
	# 5 文字
	_text_shards(ci)
	_text_weapons(ci)
	_text_hp(ci)
	_text_dash_bomb(ci)


func _fill_shards(ci: CanvasItem) -> void:
	var bar: Object = _hud_val("_card_slot_bar")
	if bar == null:
		return
	var n: int = (bar.get("shards") as Array).size()
	var full: bool = bool(bar.get("is_full"))
	var pulse: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.016)
	for i: int in range(SHARD_QUADS.size()):
		if i < n:
			# 红 / 米白交替充能；集满时整体闪亮
			var col: Color = P5Theme.RED if (i % 2 == 0) else P5Theme.CREAM
			if full:
				col = col.lerp(P5Theme.WHITE, 0.25 + 0.50 * pulse)
			# 每格只画精确斜四边形（微扩 0.8px 压在 4.5px 黑隔断下，绝不串到相邻格）
			ci.draw_colored_polygon(_quad_sub(SHARD_QUADS[i] as Array, -0.02, 1.02, -0.06, 1.06), col)
		elif i == n and RunState.build != null and RunState.build.slot_part > 0.01: # 正在攒的这一格
			ci.draw_colored_polygon(_quad_sub(SHARD_QUADS[i] as Array, -0.02, RunState.build.slot_part, -0.06, 1.06), Color(P5Theme.RED if (i % 2 == 0) else P5Theme.CREAM, 0.5))


func _text_shards(ci: CanvasItem) -> void:
	var bar: Object = _hud_val("_card_slot_bar")
	if bar == null:
		return
	var n: int = (bar.get("shards") as Array).size()
	_text(ci, "碎卡 %d / %d" % [n, SHARD_QUADS.size()], Vector2(320.0, 566.5), 15, P5Theme.WHITE, 7)


func _fill_hp(ci: CanvasItem) -> void:
	var ratio: float = clampf(float(_hud_val("_hp_ratio")), 0.0, 1.0)
	var trail: float = clampf(float(_hud_val("_hp_trail_ratio")), 0.0, 1.0)
	if trail > ratio + 0.004:
		var tu1: float = 1.015 if trail >= 0.999 else trail
		ci.draw_colored_polygon(_quad_sub(HP_QUAD, -0.012, tu1, -0.10, 1.10), Color(P5Theme.CREAM, 0.72))
	if ratio <= 0.002:
		return
	var col: Color = P5Theme.RED
	if ratio <= 0.3:
		col = Color(1.0, 0.62, 0.12)
	elif ratio <= 0.6:
		col = Color(0.92, 0.32, 0.1)
	var u1: float = 1.015 if ratio >= 0.999 else ratio
	ci.draw_colored_polygon(_quad_sub(HP_QUAD, -0.012, u1, -0.10, 1.10), col)


func _text_hp(ci: CanvasItem) -> void:
	var lbl: Label = _hud_val("_hp_label") as Label
	if lbl != null:
		_text(ci, lbl.text.replace(" ", "").replace("HP", "HP ").replace("/", " / "), _quad_center(HP_QUAD) + Vector2(0.0, 1.0), 23, P5Theme.WHITE, 7)


func _fill_dash(ci: CanvasItem) -> void:
	var bar: Object = _hud_val("_dash_charges_bar")
	if bar == null:
		return
	var cur: int = int(bar.get("cur_charges"))
	var mx: int = maxi(int(bar.get("max_charges")), 1)
	var fill: float = float(bar.get("fill_ratio"))
	var over: bool = bool(bar.get("overclock_active"))
	var per: float = float(DASH_COUNT) / float(mx)
	var lit: float = (float(cur) + (fill if cur < mx else 0.0)) * per
	var ready_col: Color = Palette.WEAPON_EVOLVED_GOLD if over else P5Theme.CREAM
	var pad_u: float = 0.010
	var gap_u: float = 0.013
	var seg_u: float = (1.0 - 2.0 * pad_u - gap_u * float(DASH_COUNT - 1)) / float(DASH_COUNT)
	for k: int in range(DASH_COUNT):
		var col: Color = Color(0.28, 0.27, 0.28)
		if float(k) + 1.0 <= lit + 0.001:
			col = ready_col
		elif float(k) < lit:
			col = P5Theme.RED if not over else ready_col.darkened(0.45)
		var u0: float = pad_u + float(k) * (seg_u + gap_u)
		var u1: float = u0 + seg_u
		ci.draw_colored_polygon(_quad_sub(DASH_QUAD, u0, u1, 0.04, 0.96), col)


func _text_dash_bomb(ci: CanvasItem) -> void:
	var bar: Object = _hud_val("_dash_charges_bar")
	if bar != null:
		var over: bool = bool(bar.get("overclock_active"))
		var lbl: String = "超频" if over else ("充能" if int(bar.get("max_charges")) > 1 else "冲刺")
		_text(ci, lbl, Vector2(484.0 + DASH_DX, 638.0), 16, P5Theme.WHITE)
	var dots: Object = _hud_val("_bomb_dots")
	if dots != null:
		_text(ci, "炸弹", Vector2(511.0 + DASH_DX, 681.0), 15, P5Theme.WHITE)
		_text(ci, str(int(dots.get("count"))), Vector2(546.0 + DASH_DX, 677.0), 30, P5Theme.WHITE)
		_text(ci, "/ %d" % int(dots.get("max_count")), Vector2(569.0 + DASH_DX, 683.0), 14, P5Theme.WHITE)


## 武器图标、斜切冷却遮罩和当前近战角标放在裁剪层里，由 FRAME_BL 盖边
func _fill_weapons(ci: CanvasItem) -> void:
	var slots: Array = _hud_val("_weapon_slots")
	if slots == null:
		return
	for i: int in range(mini(slots.size(), SLOT_QUADS.size())):
		var s: Object = slots[i]
		var wid: String = String(s.get("weapon_id"))
		if wid.is_empty():
			continue
		var q: Array = SLOT_QUADS[i] as Array
		var evolved: bool = bool(s.get("evolved"))
		if evolved:
			# 进化武器：格内微金底光（裁在窗口形状内）
			ci.draw_colored_polygon(_quad_sub(q, -0.02, 1.02, -0.02, 1.02), Color(Palette.WEAPON_EVOLVED_GOLD, 0.18))
		var icon_c: Vector2 = _quad_point(q, 0.50, 0.37)
		var tex: Texture2D = P5Kit.weapon_icon(wid)
		if tex != null:
			var isz: float = 35.0
			ci.draw_texture_rect(tex, Rect2(icon_c - Vector2(isz, isz) * 0.5, Vector2(isz, isz)), false, Color(1.0, 0.88, 0.42) if evolved else Color.WHITE)
		else:
			WeaponDefs.draw_weapon_icon(ci, wid, Rect2(icon_c - Vector2(16.0, 16.0), Vector2(32.0, 32.0)), evolved)
		var cd: float = clampf(float(s.get("cd_ratio")), 0.0, 1.0)
		if cd > 0.01:
			ci.draw_colored_polygon(_quad_sub(q, -0.04, 1.04, 1.0 - cd, 1.04), Palette.WEAPON_SLOT_CD_MASK)
		if bool(s.get("is_active_melee")):
			var tl: Vector2 = q[0] as Vector2
			var tr: Vector2 = q[1] as Vector2
			var bl: Vector2 = q[3] as Vector2
			ci.draw_colored_polygon(PackedVector2Array([tl + Vector2(-2.0, -2.0), tl.lerp(tr, 0.30) + Vector2(0.0, -2.0), tl.lerp(bl, 0.28) + Vector2(-2.0, 0.0)]), P5Theme.CREAM)


func _text_weapons(ci: CanvasItem) -> void:
	var slots: Array = _hud_val("_weapon_slots")
	if slots == null:
		return
	for i: int in range(mini(slots.size(), SLOT_QUADS.size())):
		var s: Object = slots[i]
		var wid: String = String(s.get("weapon_id"))
		if wid.is_empty():
			continue
		var q: Array = SLOT_QUADS[i] as Array
		var evolved: bool = bool(s.get("evolved"))
		var lv_txt: String = "进化" if evolved else ("Lv.%d" % int(s.get("level")))
		var lv_pos: Vector2 = _quad_point(q, 0.50, 0.83)
		_text(ci, lv_txt, lv_pos, 13, Palette.WEAPON_EVOLVED_GOLD if evolved else P5Theme.WHITE, 5)


class _Layer:
	extends Control
	var painter: Callable

	func _draw() -> void:
		if painter.is_valid():
			painter.call(self)
