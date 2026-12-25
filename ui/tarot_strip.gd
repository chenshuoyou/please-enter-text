class_name TarotStrip
extends Control

# 左下角碎卡槽上方的塔罗小牌条：插画缩略图 + 阶（★）+ 升阶进度条 + 状态小字。
# 触发时那张牌弹起并亮一下；最多显示 6 张，多出来的写「+N」；诅咒倒计时写在牌条上面。

const X0: float = 193.0
const BOTTOM: float = 547.0
const CARD := Vector2(38.0, 56.0)
const STEP: float = 41.0
const MAX_SHOWN: int = 6

var _font: Font = null
var _pop: Dictionary = {} # 牌 -> 弹起剩余（1→0）
var _level: Dictionary = {} # 牌 -> 升阶高亮剩余
var _runtime: ArcanaRuntime = null
var _build: BuildState = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_font = P5Theme.heavy_font()


func get_order() -> Array[int]:
	# 点数高的在前
	var ids: Array[int] = []
	if RunState.build == null:
		return ids
	for id_v: Variant in RunState.build.arcana_points.keys():
		if RunState.build.get_arcana_points(int(id_v)) > 0:
			ids.append(int(id_v))
	ids.sort_custom(func(a: int, b: int) -> bool:
		var pa: int = RunState.build.get_arcana_points(a)
		var pb: int = RunState.build.get_arcana_points(b)
		return pa > pb if pa != pb else a < b)
	# 合体的两张牌挨着放，中间好连线
	for id: int in ids.duplicate():
		if RunState.build.has_duo(ArcanaDefs.pair_of(id)):
			var mate: int = ArcanaDefs.partner_of(id)
			if ids.find(mate) > ids.find(id) + 1:
				ids.erase(mate)
				ids.insert(ids.find(id) + 1, mate)
	return ids


func _process(delta: float) -> void:
	if ArcanaRuntime.current != _runtime and is_instance_valid(ArcanaRuntime.current):
		_runtime = ArcanaRuntime.current
		_runtime.card_triggered.connect(func(id: int) -> void: _pop[id] = 1.0)
	if RunState.build != _build and RunState.build != null:
		_build = RunState.build
		_build.arcana_tier_up.connect(func(id: int, _t: int) -> void: _level[id] = 1.0)
	var rdt: float = delta / maxf(Engine.time_scale, 0.05)
	for k: Variant in _pop.keys():
		_pop[k] = maxf(0.0, float(_pop[k]) - rdt * 3.6)
	for k: Variant in _level.keys():
		_level[k] = maxf(0.0, float(_level[k]) - rdt * 0.8)
	queue_redraw()


func _draw() -> void:
	if RunState.build == null:
		return
	var ids: Array[int] = get_order()
	var shown: int = mini(ids.size(), MAX_SHOWN)
	for i: int in range(shown):
		_draw_card(ids[i], X0 + STEP * float(i))
		if i > 0 and ArcanaDefs.partner_of(ids[i]) == ids[i - 1] and RunState.build.has_duo(ArcanaDefs.pair_of(ids[i])):
			_draw_link(X0 + STEP * float(i) - (STEP - CARD.x) * 0.5)
	if shown < MAX_SHOWN and not ids.is_empty():
		_draw_ghost(ids, X0 + STEP * float(shown))
	_draw_fates()
	if ids.size() > shown:
		_text("+%d" % (ids.size() - shown), Vector2(X0 + STEP * float(shown) + 8.0, BOTTOM - CARD.y + 6.0), 14, P5Theme.WHITE)
	_draw_curses(ids.is_empty())


func _draw_card(id: int, x: float) -> void:
	var b: BuildState = RunState.build
	var pts: int = b.get_arcana_points(id)
	var pop: float = float(_pop.get(id, 0.0))
	var lv: float = float(_level.get(id, 0.0))
	var st: Dictionary = b.arcana_stacks.get(id, {}) as Dictionary
	var frame_col: Color = TarotFaceDrawer.FRAME_COLORS[clampi(int(st.get("max_rarity", 0)), 0, 4)]
	var center := Vector2(x + CARD.x * 0.5, BOTTOM - CARD.y * 0.5 - 6.0 * sin(pop * PI))
	draw_set_transform(center, 0.0, Vector2.ONE * (1.0 + 0.16 * pop + 0.12 * lv))
	var r := Rect2(-CARD * 0.5, CARD)
	if lv > 0.0:
		draw_rect(r.grow(5.0), Color(1.0, 0.86, 0.35, lv * 0.8))
	draw_rect(r.grow(2.5), P5Theme.BLACK)
	draw_rect(r, TarotFaceDrawer.PAPER)
	draw_texture_rect(ArcanaDefs.get_thumb(id), Rect2(r.position + Vector2(2.0, 2.0), Vector2(CARD.x - 4.0, CARD.y - 8.0)), false)
	draw_rect(r.grow(-0.75), frame_col if frame_col != TarotFaceDrawer.FRAME_COLORS[0] else TarotFaceDrawer.INK, false, 1.5)
	if pop > 0.0:
		draw_rect(r, Color(1.0, 1.0, 1.0, pop * 0.55))
	# 底部进度条：离下一阶还有多远
	var bar := Rect2(r.position + Vector2(2.0, CARD.y - 5.5), Vector2(CARD.x - 4.0, 4.0))
	draw_rect(bar, P5Theme.BLACK)
	bar.size.x *= ArcanaDefs.get_tier_progress(pts)
	draw_rect(bar, P5Theme.RED if b.get_arcana_tier(id) < 3 else Palette.WEAPON_EVOLVED_GOLD)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_text("★".repeat(b.get_arcana_tier(id)), center + Vector2(0.0, CARD.y * 0.5 - 13.0), 10, Palette.WEAPON_EVOLVED_GOLD)
	var note: String = _runtime.get_note(id) if is_instance_valid(_runtime) else ""
	if not note.is_empty():
		_text(note, center - Vector2(0.0, CARD.y * 0.5 + 7.0), 11, P5Theme.WHITE)


## 合体的两张中间扣一枚金色的结
func _draw_link(x: float) -> void:
	var c := Vector2(x, BOTTOM - CARD.y * 0.5)
	var glow: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.005)
	for k: float in [9.0, 6.5]:
		draw_colored_polygon(PackedVector2Array([c + Vector2(0.0, -k * 1.25), c + Vector2(k, 0.0), c + Vector2(0.0, k * 1.25), c + Vector2(-k, 0.0)]), P5Theme.BLACK if k > 7.0 else Palette.WEAPON_EVOLVED_GOLD.lightened(0.35 * glow))


## 离合体最近的那一对里还缺的牌：画成半透明，写明还差几点
func _draw_ghost(ids: Array[int], x: float) -> void:
	var b: BuildState = RunState.build
	var p: int = b.nearest_pair()
	if p < 0:
		return
	var miss: int = -1
	for k: int in range(2):
		var id: int = int(ArcanaDefs.PAIRS[p][k])
		if b.get_arcana_points(id) <= 0:
			miss = id
	if miss < 0 or ids.has(miss):
		return
	var r := Rect2(x + 1.0, BOTTOM - CARD.y, CARD.x, CARD.y)
	draw_rect(r, Color(0.0, 0.0, 0.0, 0.35))
	draw_texture_rect(ArcanaDefs.get_thumb(miss), r.grow(-2.0), false, Color(1.0, 1.0, 1.0, 0.38))
	draw_rect(r, Color(P5Theme.CREAM, 0.6), false, 1.5)
	_text("搭档", r.get_center() - Vector2(0.0, 6.0), 11, P5Theme.WHITE)
	_text("差%d" % ArcanaDefs.pair_need_points(miss), r.get_center() + Vector2(0.0, 9.0), 12, Color("#ffd65c"))


const FATE_X: float = 18.0
const FATE_BOTTOM: float = 456.0


## 命运牌竖着排在左边，从下往上
func _draw_fates() -> void:
	var fates: Array[String] = RunState.build.fates
	for i: int in range(fates.size()):
		var r := Rect2(Vector2(FATE_X, FATE_BOTTOM - CARD.y - (CARD.y + 10.0) * float(i)), CARD)
		var note: String = FateRuntime.current.get_note(fates[i]) if is_instance_valid(FateRuntime.current) else ""
		draw_rect(r.grow(3.0), P5Theme.BLACK)
		draw_rect(r.grow(1.0), Color("#d9a63c"))
		draw_texture_rect(FateDefs.get_thumb(fates[i]), r.grow(-1.0), false)
		if not note.is_empty():
			var at := Vector2(r.end.x + 8.0, r.get_center().y + 5.0)
			draw_string_outline(_font, at, note, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13, 5, P5Theme.BLACK)
			draw_string(_font, at, note, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13, Color("#ffd65c"))


func _draw_curses(no_cards: bool) -> void:
	var parts: Array[String] = []
	for cu: Dictionary in RunState.build.active_curses:
		parts.append("%s %d秒" % [cu["short"], ceili(float(cu.get("left", 0.0)))])
	if parts.is_empty():
		return
	var s: String = "诅咒  " + "   ".join(parts)
	var pos := Vector2(X0, BOTTOM - (8.0 if no_cards else CARD.y + 19.0))
	draw_string_outline(_font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14, 5, P5Theme.BLACK)
	draw_string(_font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14, Palette.TAROT_REVERSED_RED)


func _text(s: String, center: Vector2, fs: int, col: Color) -> void:
	var w: float = _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs).x
	var pos := center + Vector2(-w * 0.5, float(fs) * 0.36)
	draw_string_outline(_font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, 4, P5Theme.BLACK)
	draw_string(_font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, col)
