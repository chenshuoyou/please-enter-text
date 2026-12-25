class_name ItemIconsHud
extends Control
## 屏幕最下面一行的道具图标徽章栏（替代原纯文字列表）：
## - 位于炸弹计数框右侧（炸弹框跟着 5、6 号武器格右移过，见 ConceptHud.DASH_DX）起往右排，底边对齐炸弹框，止于右下吉祥物预留区
## - P5 剪纸贴纸风：粗黑描边、黑/红/米白配色、微倾错位投影；叠加数量小红字 ×N；新获得弹跳 + 短暂名字/说明条
## - 图标优先加载 ui/kit/items/<id>.png，缺图时自动绘制通用 P5 徽章 + 首字兜底

const BAR_LEFT: float = 604.0 + ConceptHud.DASH_DX
const BAR_RIGHT: float = 1128.0
const PET_LEFT: float = 1030.0 # 右下角坐着生肖奶的时候，只排到它左边
const BAR_TOP_FROM_BOT: float = 122.0 # 上方预留 60px 给新获得道具名字/说明气泡
const BAR_BOT_FROM_BOT: float = 18.0 # 底边对齐炸弹框底部（720 - 18 = 702）

const ICON_SIZE: float = 38.0
const DEFAULT_STEP: float = 44.0
const MIN_STEP: float = 37.0
const TOAST_DUR: float = 3.6

var _font: Font = null
var _t: float = 0.0
var _icon_cache: Dictionary = {} # item_id -> Texture2D or null
var _entries: Array[Dictionary] = [] # [{id, count, used}]
var _pop_timers: Dictionary = {} # item_id -> float (0..1 弹跳进度)
var _toast_item_id: String = ""
var _toast_name: String = ""
var _toast_desc: String = ""
var _toast_timer: float = 0.0
var _toast_idx: int = 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_left = 0.0
	anchor_right = 0.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = BAR_LEFT
	offset_right = BAR_RIGHT
	offset_top = -BAR_TOP_FROM_BOT
	offset_bottom = -BAR_BOT_FROM_BOT
	_font = P5Theme.heavy_font()


func sync_items(acquired_ids: Array[String], cicada_used: bool) -> void:
	var prev_counts: Dictionary = {}
	for e: Dictionary in _entries:
		prev_counts[String(e["id"])] = int(e["count"])

	var order: Array[String] = []
	var counts: Dictionary = {}
	for iid: String in acquired_ids:
		if not counts.has(iid):
			order.append(iid)
			counts[iid] = 1
		else:
			counts[iid] = int(counts[iid]) + 1

	_entries.clear()
	for idx: int in range(order.size()):
		var iid: String = order[idx]
		var cnt: int = int(counts[iid])
		_entries.append({
			"id": iid,
			"count": cnt,
			"used": (iid == "cicada_shell" and cicada_used),
		})
		if cnt > int(prev_counts.get(iid, 0)):
			_pop_timers[iid] = 1.0
	queue_redraw()


func notify_item_acquired(item_id: String, item_def: Dictionary = {}) -> void:
	_pop_timers[item_id] = 1.0
	var def: Dictionary = item_def
	if def.is_empty():
		def = MemeDefs.get_def(item_id) if MemeDefs.is_meme_id(item_id) else ItemDefs.get_def(item_id)
	_toast_item_id = item_id
	var fallback_nm: String = MemeDefs.get_meme_name(item_id) if MemeDefs.is_meme_id(item_id) else ItemDefs.get_item_name(item_id)
	_toast_name = String(def.get("name", fallback_nm))
	_toast_desc = String(def.get("desc", ""))
	_toast_timer = TOAST_DUR
	_toast_idx = maxi(_entries.size() - 1, 0)
	for i: int in range(_entries.size()):
		if String(_entries[i]["id"]) == item_id:
			_toast_idx = i
			break
	queue_redraw()


func _get_icon_tex(item_id: String) -> Texture2D:
	if not _icon_cache.has(item_id):
		var path: String = MemeDefs.get_tex_path(item_id) if MemeDefs.is_meme_id(item_id) else ("res://ui/kit/items/%s.png" % item_id)
		_icon_cache[item_id] = load(path) if (not path.is_empty() and ResourceLoader.exists(path)) else null
	return _icon_cache[item_id] as Texture2D


func _process(delta: float) -> void:
	_t += delta
	var dirty: bool = false
	if not _pop_timers.is_empty():
		var finished: Array[String] = []
		for iid_v: Variant in _pop_timers.keys():
			var iid: String = String(iid_v)
			var rem: float = float(_pop_timers[iid]) - delta * 2.4
			if rem <= 0.0:
				finished.append(iid)
			else:
				_pop_timers[iid] = rem
		for iid: String in finished:
			_pop_timers.erase(iid)
		dirty = true

	if _toast_timer > 0.0:
		_toast_timer = maxf(0.0, _toast_timer - delta)
		dirty = true

	if dirty:
		queue_redraw()


func _draw() -> void:
	if _entries.is_empty():
		return

	var avail_w: float = size.x - 4.0 - (BAR_RIGHT - PET_LEFT if get_tree().has_group(&"nailong_pet") else 0.0)
	var total: int = _entries.size()
	var step: float = DEFAULT_STEP
	var show_count: int = total
	var overflow: int = 0

	# 自适应排布：超出默认宽度时先缩间距，仍放不下则末尾显示 "+N"
	if total > 1 and ICON_SIZE + float(total - 1) * step > avail_w:
		step = maxf(MIN_STEP, (avail_w - ICON_SIZE) / float(total - 1))
	var max_fit: int = maxi(1, int(floorf((avail_w - ICON_SIZE) / step)) + 1)
	if total > max_fit:
		show_count = maxi(1, max_fit - 1)
		overflow = total - show_count

	var row_cy: float = size.y - ICON_SIZE * 0.5 - 3.0
	var toast_anchor_x: float = 24.0

	for i: int in range(show_count):
		var e: Dictionary = _entries[i]
		var iid: String = String(e["id"])
		var cnt: int = int(e["count"])
		var used: bool = bool(e["used"])
		var cx: float = ICON_SIZE * 0.5 + 3.0 + float(i) * step
		if i == _toast_idx or iid == _toast_item_id:
			toast_anchor_x = cx
		_draw_badge(Vector2(cx, row_cy), i, iid, cnt, used)

	if overflow > 0:
		var ox: float = ICON_SIZE * 0.5 + 3.0 + float(show_count) * step
		_draw_overflow_badge(Vector2(ox, row_cy), overflow)

	if _toast_timer > 0.0 and not _toast_name.is_empty():
		_draw_acquired_toast(toast_anchor_x, row_cy - ICON_SIZE * 0.5 - 12.0)


func _draw_badge(center: Vector2, idx: int, item_id: String, count: int, used: bool) -> void:
	var pop_v: float = float(_pop_timers.get(item_id, 0.0))
	var sc: float = 1.0
	var bounce_y: float = 0.0
	if pop_v > 0.0:
		# 新获得道具弹性跳起
		var p: float = 1.0 - pop_v
		sc = 1.0 + 0.36 * sin(p * PI) * (1.0 - p * 0.35)
		bounce_y = -11.0 * sin(p * PI)

	var tilt: float = deg_to_rad(-3.8 if (idx % 2 == 0) else 3.4)
	var half: float = ICON_SIZE * 0.5
	var skew: float = 3.2
	var poly := PackedVector2Array([
		Vector2(-half + skew, -half),
		Vector2(half, -half - 0.8),
		Vector2(half - skew, half),
		Vector2(-half, half + 0.8),
	])

	draw_set_transform(center + Vector2(0.0, bounce_y), tilt, Vector2(sc, sc))

	# 错位硬阴影 + 粗黑外轮廓 + 米白/金色贴纸边 + 深色内底
	var is_meme: bool = MemeDefs.is_meme_id(item_id)
	var shadow_col: Color = P5Theme.RED if pop_v > 0.15 else P5Theme.BLACK
	draw_colored_polygon(NewsTvHud._offset_poly(poly, Vector2(3.0, 3.5)), Color(shadow_col, 0.88))
	draw_colored_polygon(NewsTvHud._expand_poly(poly, 2.4), P5Theme.BLACK)
	var border_col: Color = Color(0.96, 0.78, 0.16) if (is_meme and not used) else (P5Theme.CREAM if not used else Color(0.55, 0.52, 0.50))
	draw_colored_polygon(NewsTvHud._expand_poly(poly, 0.8), border_col)
	draw_colored_polygon(NewsTvHud._expand_poly(poly, -1.4), Color(0.11, 0.10, 0.11) if not used else Color(0.16, 0.15, 0.16))

	# 图标贴图或兜底首字徽章
	var tex: Texture2D = _get_icon_tex(item_id)
	if tex != null:
		var pad: float = 3.0
		var ir := Rect2(Vector2(-half + pad, -half + pad), Vector2(ICON_SIZE - pad * 2.0, ICON_SIZE - pad * 2.0))
		var tint: Color = Color(0.55, 0.55, 0.55, 0.65) if used else Color.WHITE
		draw_texture_rect(tex, ir, false, tint)
	elif _font != null:
		# 兜底：猩红小斜块 + 首字白字黑边
		var fallback_nm: String = MemeDefs.get_meme_name(item_id) if is_meme else ItemDefs.get_item_name(item_id)
		var ch: String = fallback_nm.substr(0, 1)
		var csz: Vector2 = _font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18)
		var cpos := Vector2(-csz.x * 0.5, 6.5)
		draw_string_outline(_font, cpos, ch, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18, 4, P5Theme.BLACK)
		draw_string(_font, cpos, ch, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18, P5Theme.CREAM if not used else Color(0.6, 0.6, 0.6))

	# 一次性道具已触发斜杠标记（金蝉脱壳）
	if used:
		draw_line(Vector2(-half + 5.0, half - 5.0), Vector2(half - 5.0, -half + 5.0), P5Theme.BLACK, 4.5)
		draw_line(Vector2(-half + 5.0, half - 5.0), Vector2(half - 5.0, -half + 5.0), P5Theme.RED, 2.2)

	# 电子木鱼功德数显示在图标右下角
	if item_id == "meme_muyu" and RunState.build != null and _font != null:
		var merit_n: int = RunState.build.muyu_merit
		var mt: String = "%d" % merit_n
		var msz: Vector2 = _font.get_string_size(mt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12)
		var mpos := Vector2(half - msz.x + 2.0, half + 1.0)
		var mcol: Color = Color(1.0, 0.92, 0.25) if merit_n >= Tuning.MEME_MUYU_MAX_MERIT else P5Theme.CREAM
		draw_string_outline(_font, mpos, mt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, 4, P5Theme.BLACK)
		draw_string(_font, mpos, mt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, mcol)
	# 叠加数量：右下小红字 ×N
	elif count > 1 and _font != null:
		var st: String = "×%d" % count
		var ssz: Vector2 = _font.get_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12)
		var spos := Vector2(half - ssz.x + 2.0, half + 1.0)
		draw_string_outline(_font, spos, st, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, 4, P5Theme.BLACK)
		draw_string(_font, spos, st, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, P5Theme.RED.lerp(P5Theme.WHITE, 0.15))

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_overflow_badge(center: Vector2, extra: int) -> void:
	var half: float = ICON_SIZE * 0.5
	var poly := PackedVector2Array([
		Vector2(-half + 3.0, -half),
		Vector2(half, -half),
		Vector2(half - 3.0, half),
		Vector2(-half, half),
	])
	draw_set_transform(center, deg_to_rad(-2.5), Vector2.ONE)
	draw_colored_polygon(NewsTvHud._offset_poly(poly, Vector2(3.0, 3.5)), P5Theme.BLACK)
	draw_colored_polygon(NewsTvHud._expand_poly(poly, 2.2), P5Theme.CREAM)
	draw_colored_polygon(poly, P5Theme.RED)
	if _font != null:
		var txt: String = "+%d" % extra
		var sz: Vector2 = _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16)
		var pos := Vector2(-sz.x * 0.5, 6.0)
		draw_string_outline(_font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16, 4, P5Theme.BLACK)
		draw_string(_font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16, P5Theme.WHITE)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_acquired_toast(anchor_x: float, bottom_y: float) -> void:
	if _font == null:
		return
	var fade: float = clampf(_toast_timer / 0.35, 0.0, 1.0)
	var pop: float = clampf((TOAST_DUR - _toast_timer) / 0.15, 0.0, 1.0)
	var sc: float = lerpf(0.75, 1.0, pop)
	var short_desc: String = _toast_desc if _toast_desc.length() <= 24 else (_toast_desc.substr(0, 23) + "…")
	var label_txt: String = "★ %s" % _toast_name
	if not short_desc.is_empty():
		label_txt += "  %s" % short_desc

	var fs: int = 12
	var tsz: Vector2 = _font.get_string_size(label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs)
	var bw: float = clampf(tsz.x + 22.0, 120.0, size.x - 16.0)
	var bh: float = 24.0
	var cx: float = clampf(anchor_x, bw * 0.5 + 4.0, size.x - bw * 0.5 - 4.0)
	var cy: float = bottom_y - bh * 0.5

	var hw: float = bw * 0.5
	var hh: float = bh * 0.5
	var poly := PackedVector2Array([
		Vector2(-hw + 4.0, -hh),
		Vector2(hw, -hh),
		Vector2(hw - 4.0, hh),
		Vector2(-hw, hh),
	])
	draw_set_transform(Vector2(cx, cy), deg_to_rad(-1.2), Vector2(sc, sc))
	draw_colored_polygon(NewsTvHud._offset_poly(poly, Vector2(2.5, 3.0)), Color(P5Theme.RED, 0.85 * fade))
	draw_colored_polygon(NewsTvHud._expand_poly(poly, 2.0), Color(P5Theme.CREAM, fade))
	draw_colored_polygon(poly, Color(P5Theme.BLACK, 0.94 * fade))
	var avail_w: float = bw - 16.0
	var tk: float = minf(1.0, avail_w / maxf(tsz.x, 1.0))
	if tk < 0.999:
		draw_set_transform(Vector2(cx, cy), deg_to_rad(-1.2), Vector2(sc * tk, sc * tk))
	var pos := Vector2(-tsz.x * 0.5, float(fs) * 0.35)
	draw_string(_font, pos, label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, Color(P5Theme.WHITE, fade))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
