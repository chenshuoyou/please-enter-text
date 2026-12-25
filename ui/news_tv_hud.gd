class_name NewsTvHud
extends Control
## 右上角 P5 风小电视 + 对话气泡式新闻播报。
## 平时安静待机（轻晃 + CRT 扫描线/雪花）；来新闻时从电视左侧依次弹出斜切锯齿长条气泡，
## 尖角指向电视，错位倾斜停留几秒后收回，绝不遮挡通缉条和左上分数。

const PANEL_W: float = 365.0
const PANEL_H: float = 268.0
const TV_CENTER := Vector2(314.0, 66.0)

var _font: Font = null
var _t: float = 0.0
var _tv_pop: float = 0.0 # 新闻弹出时的电视弹跳强度
var _active_timer: float = 0.0
var _total_dur: float = 3.8
var _bubbles: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 0.0
	anchor_bottom = 0.0
	offset_left = -PANEL_W
	offset_right = 0.0
	offset_top = 0.0
	offset_bottom = PANEL_H
	_font = P5Theme.heavy_font()


func push_news(headline: String) -> void:
	var clean: String = headline.strip_edges()
	if clean.is_empty():
		return
	_bubbles.clear()

	# 拆成 1 条红黑标签 + 2~3 条错位对话气泡（避免太长挡住通缉条）
	var tag: String = "★ 突发新闻 ★"
	var body: String = clean
	for prefix_tok: String in ["史诗级灾害！", "特大新闻！", "重大新闻！", "突发：", "重大现场："]:
		if body.begins_with(prefix_tok):
			tag = "★ %s ★" % prefix_tok.trim_suffix("！").trim_suffix("：")
			body = body.substr(prefix_tok.length()).strip_edges()
			break

	var lines: Array[String] = _wrap_headline(body)
	var all_entries: Array[Dictionary] = []
	all_entries.append({"text": tag, "kind": 0, "fs": 15, "rot": -3.2})
	for idx: int in range(lines.size()):
		all_entries.append({
			"text": lines[idx],
			"kind": 1 if (idx % 2 == 0) else 2, # 黑底白字 / 白底黑字交替
			"fs": 15,
			"rot": -2.2 if (idx % 2 == 0) else 1.8,
		})

	# 排版：前两条在电视左侧（保持 x >= 8，绝不碰 x=910 的通缉条），第 3 条起在电视下方略向右错开
	var cur_y: float = 26.0
	for i: int in range(all_entries.size()):
		var e: Dictionary = all_entries[i]
		var txt: String = String(e["text"])
		var fs: int = int(e["fs"])
		var t_sz: Vector2 = _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs)
		var max_bw: float = 236.0 if cur_y < 96.0 else 308.0
		var bw: float = clampf(t_sz.x + 28.0, 118.0, max_bw)
		var bh: float = 30.0 if i == 0 else 34.0
		var right_edge: float = 258.0 if cur_y < 96.0 else (334.0 - float((i + 1) % 2) * 14.0)
		var bx: float = maxf(8.0, right_edge - bw)
		_bubbles.append({
			"text": txt,
			"kind": int(e["kind"]),
			"fs": fs,
			"rect": Rect2(bx, cur_y, bw, bh),
			"rot": deg_to_rad(float(e["rot"])),
			"delay": float(i) * 0.075,
			"has_tail": i <= 1,
			"seed": i * 37 + txt.length() * 13,
		})
		cur_y += bh + 7.0

	_total_dur = maxf(Tuning.NEWS_BANNER_DURATION + 0.8, 3.8)
	_active_timer = _total_dur
	_tv_pop = 1.0
	queue_redraw()


func _wrap_headline(body: String) -> Array[String]:
	var out: Array[String] = []
	if body.is_empty():
		return out
	# 先按逗号/叹号分句，再按字数切行（第 1 行在通缉条右侧，限 12 字；后续行在通缉条下方，限 16 字）
	var rem: String = body
	var line_idx: int = 0
	while not rem.is_empty() and out.size() < 3:
		var limit: int = 12 if line_idx == 0 else 16
		if rem.length() <= limit or out.size() == 2:
			out.append(rem if rem.length() <= limit + 2 else (rem.substr(0, limit + 1) + "…"))
			break
		var cut: int = -1
		for sep: String in ["，", "！", "。", "：", "、", " "]:
			var pos: int = rem.rfind(sep, limit)
			if pos >= 5:
				cut = pos + 1
				break
		if cut < 0:
			cut = limit
		out.append(rem.substr(0, cut).strip_edges())
		rem = rem.substr(cut).strip_edges()
		line_idx += 1
	return out


func is_broadcasting() -> bool:
	return _active_timer > 0.0 and not _bubbles.is_empty()


func _process(delta: float) -> void:
	_t += delta
	if _tv_pop > 0.0:
		_tv_pop = maxf(0.0, _tv_pop - delta * 3.8)
	if _active_timer > 0.0:
		_active_timer = maxf(0.0, _active_timer - delta)
		if _active_timer <= 0.0:
			_bubbles.clear()
	queue_redraw()


func _draw() -> void:
	var broadcasting: bool = is_broadcasting()
	if broadcasting:
		_draw_bubbles()
	_draw_tv(broadcasting)


func _draw_tv(active: bool) -> void:
	var idle_rock: float = sin(_t * 2.4) * deg_to_rad(1.6)
	var idle_bob: float = sin(_t * 3.2) * 1.4
	var active_shake: Vector2 = Vector2(sin(_t * 38.0), cos(_t * 43.0)) * (2.6 * _tv_pop)
	var sc: float = 1.0 + 0.14 * sin(_tv_pop * PI)
	var rot: float = deg_to_rad(-5.5) + idle_rock + (sin(_t * 16.0) * deg_to_rad(2.2) if active else 0.0)

	draw_set_transform(TV_CENTER + Vector2(0.0, idle_bob) + active_shake, rot, Vector2(sc, sc))

	# 1. 兔耳天线（轻微摆动，确保顶端和电波不顶出屏幕顶边）
	var ant_wobble: float = sin(_t * (14.0 if active else 3.5)) * (2.6 if active else 1.1)
	var base_l := Vector2(-6.0, -25.0)
	var tip_l := Vector2(-20.0 + ant_wobble, -41.0)
	var base_r := Vector2(6.0, -25.0)
	var tip_r := Vector2(22.0 - ant_wobble, -39.0)
	# 米白外描边 + 粗黑天线杆
	draw_line(base_l, tip_l, P5Theme.CREAM, 6.0)
	draw_line(base_r, tip_r, P5Theme.CREAM, 6.0)
	draw_line(base_l, tip_l, P5Theme.BLACK, 3.2)
	draw_line(base_r, tip_r, P5Theme.BLACK, 3.2)
	# 天线顶端小红球
	for tip: Vector2 in [tip_l, tip_r]:
		draw_circle(tip, 5.0, P5Theme.BLACK)
		draw_circle(tip, 3.2, P5Theme.RED if active else P5Theme.CREAM)

	# 播报时的电波闪线
	if active:
		var pulse_on: bool = fmod(_t, 0.24) < 0.16
		var sig_col: Color = P5Theme.RED if pulse_on else P5Theme.CREAM
		draw_polyline(PackedVector2Array([tip_l + Vector2(-8, -1), tip_l + Vector2(-13, -5), tip_l + Vector2(-9, -10)]), sig_col, 2.5)
		draw_polyline(PackedVector2Array([tip_r + Vector2(8, -1), tip_r + Vector2(13, -5), tip_r + Vector2(9, -10)]), sig_col, 2.5)

	# 2. 错位黑影 + 米白贴纸外框 + 粗黑机身（略梯形漫画透视）
	var body_poly := PackedVector2Array([
		Vector2(-38.0, -27.0),
		Vector2(40.0, -25.0),
		Vector2(36.0, 27.0),
		Vector2(-35.0, 25.0),
	])
	draw_colored_polygon(_offset_poly(body_poly, Vector2(5.0, 6.0)), Color(P5Theme.BLACK, 0.85))
	draw_colored_polygon(_expand_poly(body_poly, 3.2), P5Theme.CREAM)
	draw_colored_polygon(body_poly, P5Theme.BLACK)

	# 3. CRT 屏幕（左侧 72%）
	var scr_poly := PackedVector2Array([
		Vector2(-31.0, -20.0),
		Vector2(18.0, -18.5),
		Vector2(15.5, 19.5),
		Vector2(-29.0, 18.0),
	])
	var scr_col: Color = P5Theme.RED if active else P5Theme.RED_DARK
	if active and fmod(_t, 0.34) < 0.14:
		scr_col = P5Theme.RED.lerp(P5Theme.WHITE, 0.18)
	draw_colored_polygon(scr_poly, scr_col)

	# 扫描线
	var scan_off: float = fmod(_t * 18.0, 5.0)
	var sy: float = -17.0 + scan_off
	while sy < 17.0:
		draw_line(Vector2(-28.0, sy), Vector2(15.0, sy + 0.8), Color(P5Theme.BLACK, 0.30), 1.4)
		sy += 5.0

	# 雪花噪点（按 10Hz 刷新，不用 randf 避免每帧乱闪太刺眼）
	var tick: int = int(floorf(_t * 10.0))
	for k: int in range(9):
		var h: int = (tick * 73856093 + k * 19349663) & 0x7fffffff
		var nx: float = -26.0 + float(h % 37)
		var ny: float = -15.0 + float((h / 41) % 30)
		var nw: float = 3.0 + float((h / 7) % 5)
		var alpha: float = 0.55 if active else 0.32
		draw_rect(Rect2(nx, ny, nw, 2.0), Color(P5Theme.CREAM, alpha), true)

	# 屏幕高光斜条
	draw_colored_polygon(PackedVector2Array([
		Vector2(-27.0, -17.0), Vector2(-18.0, -16.8), Vector2(-24.0, -4.0), Vector2(-28.0, -4.0),
	]), Color(P5Theme.WHITE, 0.22))

	# 屏幕内小字（LIVE / NEWS）
	if _font != null:
		var lbl: String = "LIVE" if active else "NEWS"
		var lsz: Vector2 = _font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13)
		var lpos := Vector2(-6.0 - lsz.x * 0.5, 5.5)
		draw_string_outline(_font, lpos, lbl, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13, 4, P5Theme.BLACK)
		draw_string(_font, lpos, lbl, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13, P5Theme.WHITE if active else P5Theme.CREAM)

	# 4. 右侧旋钮与扬声器格栅
	draw_circle(Vector2(27.5, -10.0), 4.6, P5Theme.CREAM)
	draw_circle(Vector2(27.5, -10.0), 2.5, P5Theme.RED if active else P5Theme.BLACK)
	draw_circle(Vector2(26.5, 2.0), 4.2, P5Theme.CREAM)
	draw_circle(Vector2(26.5, 2.0), 2.1, P5Theme.BLACK)
	for g: int in range(3):
		var gy: float = 10.5 + float(g) * 3.6
		draw_line(Vector2(21.0, gy), Vector2(31.5, gy + 0.5), P5Theme.CREAM, 1.5)

	# 5. 底部两条小电视脚
	draw_colored_polygon(PackedVector2Array([Vector2(-26.0, 25.0), Vector2(-18.0, 25.5), Vector2(-21.0, 31.0), Vector2(-29.0, 30.5)]), P5Theme.BLACK)
	draw_colored_polygon(PackedVector2Array([Vector2(18.0, 26.5), Vector2(26.0, 27.0), Vector2(29.0, 32.0), Vector2(21.0, 31.5)]), P5Theme.BLACK)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_bubbles() -> void:
	var elapsed: float = _total_dur - _active_timer
	var retract_dur: float = 0.26
	var count: int = _bubbles.size()

	for i: int in range(count):
		var b: Dictionary = _bubbles[i]
		var delay: float = float(b["delay"])
		var age: float = elapsed - delay
		if age <= 0.0:
			continue

		# 弹出弹簧（0..0.22s）与末尾逆序收回
		var pop_p: float = clampf(age / 0.22, 0.0, 1.0)
		var out_delay: float = float(count - 1 - i) * 0.045
		var rem_for_this: float = _active_timer - out_delay
		var ret_p: float = 1.0
		if rem_for_this < retract_dur:
			ret_p = clampf(rem_for_this / retract_dur, 0.0, 1.0)
		if ret_p <= 0.01:
			continue

		# 过冲回弹曲线
		var sc: float = 1.0
		if pop_p < 1.0:
			sc = pop_p * pop_p * (2.6 - 1.6 * pop_p)
			if pop_p > 0.65:
				sc = lerpf(1.09, 1.0, (pop_p - 0.65) / 0.35)
			else:
				sc = lerpf(0.08, 1.09, pop_p / 0.65)
		sc *= ret_p

		var rect: Rect2 = b["rect"] as Rect2
		var target_c: Vector2 = rect.get_center()
		var move_p: float = 1.0 - pow(1.0 - pop_p, 3.0)
		var pos_c: Vector2 = TV_CENTER.lerp(target_c, move_p * ret_p)
		var wob_y: float = sin(_t * 4.5 + float(i) * 1.9) * 1.1
		var rot: float = float(b["rot"]) + sin(_t * 3.1 + float(i)) * deg_to_rad(0.6)

		_draw_one_bubble(b, pos_c + Vector2(0.0, wob_y), rot, sc)


func _draw_one_bubble(b: Dictionary, center: Vector2, rot: float, sc: float) -> void:
	var rect: Rect2 = b["rect"] as Rect2
	var hw: float = rect.size.x * 0.5
	var hh: float = rect.size.y * 0.5
	var kind: int = int(b["kind"])
	var has_tail: bool = bool(b["has_tail"])

	# P5 选项气泡配色：0=红底白字(标签), 1=黑底白字, 2=白底黑字
	var bg: Color = P5Theme.RED if kind == 0 else (P5Theme.BLACK if kind == 1 else P5Theme.WHITE)
	var fg: Color = P5Theme.WHITE if kind <= 1 else P5Theme.INK
	var edge: Color = P5Theme.BLACK if kind != 1 else P5Theme.CREAM
	var shadow: Color = P5Theme.CREAM if kind == 0 else (P5Theme.RED if kind == 1 else P5Theme.BLACK)

	draw_set_transform(center, rot, Vector2(sc, sc))

	# 锯齿/斜切长条多边形（带尖角指向电视）
	var skew: float = 7.0
	var poly := PackedVector2Array([
		Vector2(-hw + skew, -hh - 1.0),
		Vector2(-hw * 0.25, -hh + 1.5),
		Vector2(hw - 2.0, -hh - 2.0),
		Vector2(hw - skew + 2.0, hh + 1.0),
		Vector2(hw * 0.20, hh - 1.5),
		Vector2(-hw, hh + 2.0),
	])
	if has_tail:
		# 右侧伸出一个指向小电视的锐利尖角
		var tail := PackedVector2Array([
			Vector2(hw - 5.0, -5.0),
			Vector2(hw + 18.0, 2.0),
			Vector2(hw - 7.0, 8.0),
		])
		draw_colored_polygon(_offset_poly(tail, Vector2(3.5, 4.0)), shadow)
		draw_colored_polygon(_expand_poly(tail, 2.5), edge)

	# 错位投影 + 外框 + 内部填充
	draw_colored_polygon(_offset_poly(poly, Vector2(4.0, 4.5)), shadow)
	draw_colored_polygon(_expand_poly(poly, 2.8), edge)
	draw_colored_polygon(poly, bg)

	if has_tail:
		var tail_in := PackedVector2Array([
			Vector2(hw - 6.0, -3.5),
			Vector2(hw + 15.0, 2.0),
			Vector2(hw - 8.0, 6.5),
		])
		draw_colored_polygon(tail_in, bg)

	# 文字居中，超宽自动微缩
	if _font != null:
		var txt: String = String(b["text"])
		var fs: int = int(b["fs"])
		var tsz: Vector2 = _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs)
		var avail_w: float = rect.size.x - 22.0
		var tk: float = minf(1.0, avail_w / maxf(tsz.x, 1.0))
		if tk < 0.999:
			draw_set_transform(center, rot, Vector2(sc * tk, sc * tk))
		var tpos := Vector2(-tsz.x * 0.5, float(fs) * 0.35)
		if kind == 0:
			draw_string_outline(_font, tpos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, 4, P5Theme.BLACK)
		draw_string(_font, tpos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, fg)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _offset_poly(pts: PackedVector2Array, off: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(pts.size())
	for i: int in range(pts.size()):
		out[i] = pts[i] + off
	return out


## 按边法线均匀外扩多边形，保证长条气泡上下左右描边等宽
static func _expand_poly(pts: PackedVector2Array, amt: float) -> PackedVector2Array:
	var n: int = pts.size()
	if n < 3:
		return pts
	var area2: float = 0.0
	for i: int in range(n):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % n]
		area2 += a.x * b.y - b.x * a.y
	var winding: float = 1.0 if area2 >= 0.0 else -1.0
	var out := PackedVector2Array()
	out.resize(n)
	for i: int in range(n):
		var prev_p: Vector2 = pts[(i - 1 + n) % n]
		var cur_p: Vector2 = pts[i]
		var next_p: Vector2 = pts[(i + 1) % n]
		var e1: Vector2 = (cur_p - prev_p).normalized()
		var e2: Vector2 = (next_p - cur_p).normalized()
		var n1 := Vector2(e1.y, -e1.x) * winding
		var n2 := Vector2(e2.y, -e2.x) * winding
		var bis: Vector2 = (n1 + n2).normalized()
		var denom: float = maxf(bis.dot(n1), 0.45)
		out[i] = cur_p + bis * minf(amt / denom, amt * 2.2)
	return out
