class_name DemolishContractControl
extends Control
## 右侧斜向滑入的 P5 风"强拆成功"拆迁合同通知书。
## 流程：屏幕最右侧斜滑进入 -> 停顿并砸下红色"强拆成功"印章（带纸面震动）-> 停留展示 -> 向右滑出。

const CARD_W: float = 312.0
const CARD_H: float = 216.0
const SLIDE_IN_DUR: float = 0.13
const STAMP_AT: float = 0.11
const STAMP_SLAM_DUR: float = 0.08
const HOLD_END: float = 2.45
const TOTAL_DUR: float = 2.85

var _font: Font = null
var _serif_font: Font = null
var _building_name: String = ""
var _loss_text: String = ""
var _serial_no: int = 0
var _age: float = -1.0
var _stamped_sfx: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 0.5
	anchor_bottom = 0.5
	size = Vector2(CARD_W, CARD_H)
	pivot_offset = Vector2(CARD_W * 0.5, CARD_H * 0.5)
	_font = P5Theme.heavy_font()
	_serif_font = P5Theme.serif_heavy_font()
	visible = false


func show_contract(p_building_name: String, p_loss_counted: int) -> void:
	_building_name = p_building_name if not p_building_name.is_empty() else "目标建筑"
	_loss_text = "+%s" % RunState.format_money(p_loss_counted)
	_serial_no += 1
	_age = 0.0
	_stamped_sfx = false
	visible = true
	_apply_transform()
	queue_redraw()


func is_showing() -> bool:
	return visible and _age >= 0.0 and _age < TOTAL_DUR


func step(real_dt: float) -> void:
	if not visible or _age < 0.0:
		return
	_age += real_dt
	if not _stamped_sfx and _age >= STAMP_AT:
		_stamped_sfx = true
		SFX.play("stamp_slam", 2.0)
	if _age >= TOTAL_DUR:
		_age = -1.0
		visible = false
		return
	_apply_transform()
	queue_redraw()


func _apply_transform() -> void:
	# 休止位置：右侧贴边留 22px，竖直在屏幕中偏上（避开右上电视气泡与右下操作提示）
	var rest_x: float = -CARD_W - 22.0
	var off_x: float = 54.0
	var rest_y: float = -114.0
	var cur_x: float = rest_x
	var cur_y: float = rest_y
	var rot_deg: float = -4.5

	if _age < SLIDE_IN_DUR:
		var t: float = clampf(_age / SLIDE_IN_DUR, 0.0, 1.0)
		var ease_out: float = 1.0 - pow(1.0 - t, 3.0)
		cur_x = lerpf(off_x, rest_x, ease_out)
		cur_y = lerpf(rest_y - 34.0, rest_y, ease_out)
		rot_deg = lerpf(-11.0, -4.5, ease_out)
	elif _age > HOLD_END:
		var t2: float = clampf((_age - HOLD_END) / (TOTAL_DUR - HOLD_END), 0.0, 1.0)
		var ease_in: float = t2 * t2 * t2
		cur_x = lerpf(rest_x, off_x, ease_in)
		cur_y = lerpf(rest_y, rest_y + 28.0, ease_in)
		rot_deg = lerpf(-4.5, 4.0, ease_in)
	else:
		# 盖章瞬间的纸张震动 + 停留微浮
		var shake := Vector2.ZERO
		if _age >= STAMP_AT and _age < STAMP_AT + 0.24:
			var sa: float = _age - STAMP_AT
			var decay: float = exp(-sa * 18.0)
			shake = Vector2(sin(sa * 95.0) * 5.0, cos(sa * 82.0) * 4.5) * decay
		var idle_y: float = sin(_age * 3.0) * 1.4
		cur_x = rest_x + shake.x
		cur_y = rest_y + shake.y + idle_y

	offset_left = cur_x
	offset_right = cur_x + CARD_W
	offset_top = cur_y
	offset_bottom = cur_y + CARD_H
	rotation = deg_to_rad(rot_deg)


func _draw() -> void:
	if _font == null:
		return

	# 1. 手剪纸片轮廓 + 错位硬黑影 + 粗黑边 + 米白合同纸底
	var paper := PackedVector2Array([
		Vector2(5.0, 2.0),
		Vector2(CARD_W - 2.0, 0.0),
		Vector2(CARD_W - 6.0, CARD_H - 3.0),
		Vector2(0.0, CARD_H),
	])
	var shadow := PackedVector2Array()
	for p: Vector2 in paper:
		shadow.append(p + Vector2(8.0, 9.0))
	draw_colored_polygon(shadow, Color(P5Theme.BLACK, 0.84))
	draw_colored_polygon(paper, P5Theme.BLACK)

	var inner := PackedVector2Array([
		Vector2(9.0, 6.0),
		Vector2(CARD_W - 6.0, 4.0),
		Vector2(CARD_W - 10.0, CARD_H - 7.0),
		Vector2(4.0, CARD_H - 4.0),
	])
	draw_colored_polygon(inner, P5Theme.CREAM)

	# 右下角淡淡的红网点装饰
	P5Theme.draw_halftone(self, Rect2(CARD_W - 118.0, CARD_H - 76.0, 102.0, 62.0), Color(P5Theme.RED, 0.14), 8.0, 1.5)

	# 2. 顶部黑色合同抬头条 + 猩红分隔线
	var hdr := PackedVector2Array([
		Vector2(9.0, 6.0),
		Vector2(CARD_W - 6.0, 4.0),
		Vector2(CARD_W - 7.0, 44.0),
		Vector2(8.0, 46.0),
	])
	draw_colored_polygon(hdr, P5Theme.BLACK)
	draw_line(Vector2(8.0, 47.5), Vector2(CARD_W - 7.0, 45.5), P5Theme.RED, 3.5)

	# 抬头文字 + 编号
	draw_string(_font, Vector2(20.0, 33.0), "拆 迁 执 行 合 同", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 21, P5Theme.WHITE)
	var no_txt: String = "NO.%03d" % _serial_no
	var no_sz: Vector2 = _font.get_string_size(no_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12)
	var tag_rect := Rect2(CARD_W - no_sz.x - 24.0, 14.0, no_sz.x + 12.0, 20.0)
	draw_colored_polygon(P5Theme.slant(tag_rect, 4.0), P5Theme.RED)
	draw_string(_font, Vector2(tag_rect.position.x + 6.0, tag_rect.position.y + 15.0), no_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, P5Theme.WHITE)

	# 3. 合同正文：目标建筑 + 核定损失 + 签署条
	var ink_dim := Color(P5Theme.INK, 0.72)
	draw_string(_font, Vector2(20.0, 71.0), "拆迁标的：", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13, ink_dim)
	_draw_fit_string(_font, _building_name, Vector2(92.0, 74.0), 21, P5Theme.INK, CARD_W - 112.0)
	draw_line(Vector2(20.0, 82.0), Vector2(CARD_W - 20.0, 80.5), Color(P5Theme.INK, 0.45), 1.6)

	draw_string(_font, Vector2(20.0, 112.0), "核定损失：", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13, ink_dim)
	_draw_fit_string(_font, _loss_text, Vector2(92.0, 116.0), 24, P5Theme.RED, CARD_W - 112.0)
	draw_line(Vector2(20.0, 124.0), Vector2(CARD_W - 20.0, 122.5), Color(P5Theme.INK, 0.45), 1.6)

	# 合同条款小字与签章栏
	draw_string(_font, Vector2(20.0, 148.0), "执行状态：主体结构已夷为平地", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, ink_dim)
	draw_string(_font, Vector2(20.0, 170.0), "甲方签章：______________", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, ink_dim)
	draw_string(_font, Vector2(20.0, 193.0), "生效日期：即刻生效 · 概不负责", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11, Color(P5Theme.INK, 0.55))

	# 4. 红色"强拆成功"印章（滑入到位后猛砸盖章）
	if _age >= STAMP_AT:
		_draw_red_stamp()


func _draw_red_stamp() -> void:
	var sa: float = _age - STAMP_AT
	var sc: float = 1.0
	var alpha: float = 1.0
	if sa < STAMP_SLAM_DUR:
		var t: float = sa / STAMP_SLAM_DUR
		sc = lerpf(2.7, 0.92, t * t)
		alpha = clampf(t * 1.5, 0.2, 1.0)
	elif sa < STAMP_SLAM_DUR + 0.10:
		var t2: float = (sa - STAMP_SLAM_DUR) / 0.10
		sc = lerpf(0.92, 1.0, t2)

	var stamp_c := Vector2(CARD_W - 96.0, CARD_H - 60.0)
	var sw: float = 152.0
	var sh: float = 68.0
	var stamp_red := Color(P5Theme.RED.r, P5Theme.RED.g, P5Theme.RED.b, 0.94 * alpha)
	var stamp_fill := Color(P5Theme.RED.r, P5Theme.RED.g, P5Theme.RED.b, 0.13 * alpha)

	draw_set_transform(stamp_c, deg_to_rad(-14.5), Vector2(sc, sc))

	# 盖章瞬间飞溅的 6 道红墨短线
	if sa < 0.22:
		var burst_a: float = (1.0 - sa / 0.22) * 0.85
		var bc := Color(P5Theme.RED.r, P5Theme.RED.g, P5Theme.RED.b, burst_a)
		for k: int in range(6):
			var ang: float = float(k) * TAU / 6.0 + 0.25
			var d := Vector2(cos(ang), sin(ang))
			draw_line(d * Vector2(sw * 0.52, sh * 0.56), d * Vector2(sw * 0.66, sh * 0.78), bc, 2.8)

	var outer := Rect2(-sw * 0.5, -sh * 0.5, sw, sh)
	var inner := outer.grow(-6.0)
	draw_rect(outer, stamp_fill, true)
	draw_rect(outer, stamp_red, false, 4.5)
	draw_rect(inner, stamp_red, false, 1.8)

	var sf: Font = _serif_font if _serif_font != null else _font
	var main_txt: String = "强拆成功"
	var msz: Vector2 = sf.get_string_size(main_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 30)
	draw_string(sf, Vector2(-msz.x * 0.5, 5.0), main_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 30, stamp_red)

	var sub_txt: String = "★ 核准生效 ★"
	var ssz: Vector2 = _font.get_string_size(sub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11)
	draw_string(_font, Vector2(-ssz.x * 0.5, 22.0), sub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11, stamp_red)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_fit_string(f: Font, text: String, pos: Vector2, fs: int, col: Color, max_w: float) -> void:
	var sz: Vector2 = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs)
	if max_w > 0.0 and sz.x > max_w:
		var k: float = max_w / sz.x
		draw_set_transform(pos, 0.0, Vector2(k, k))
		draw_string(f, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, col)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_string(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, col)
