class_name PopupText3D
extends Label3D

# 3D 金币跳字（Label3D）：始终面向镜头、不被家具遮挡、带描边、弹出回弹上飘淡出

enum Kind { HIT, CRIT, HURT, HEAL }
const NUM_COL: Array[Color] = [Color(0.98, 0.96, 0.9), Color(1.0, 0.8, 0.26), Color(1.0, 0.3, 0.26), Color(0.42, 0.95, 0.5)]
var _start_pos: Vector3 = Vector3.ZERO
var _peak: float = 0.0 # 0 = 用 Tuning 里的弹跳幅度
var _rise: float = -1.0
var _kind: int = Kind.HIT
var _amount: int = 0
var _born: int = 0
var _elapsed: float = 0.0
var _total_duration: float = 0.95
var _base_color: Color = Color.WHITE


func setup(p_pos: Vector3, p_text: String, is_big: bool, p_color: Color, p_font: Font) -> void:
	position = p_pos
	_start_pos = p_pos
	text = p_text
	_base_color = p_color
	font = p_font

	font_size = Tuning.POPUP_BASE_FONT_SIZE
	outline_size = Tuning.POPUP_OUTLINE_SIZE
	if is_big:
		font_size = int(roundf(float(Tuning.POPUP_BASE_FONT_SIZE) * Tuning.POPUP_BREAK_FONT_MULT))
		outline_size = Tuning.POPUP_OUTLINE_SIZE + 4

	pixel_size = Tuning.POPUP_PIXEL_SIZE
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	no_depth_test = true
	shaded = false
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	render_priority = 20
	outline_render_priority = 19

	modulate = _base_color
	outline_modulate = Palette.OUTLINE

	_total_duration = Tuning.POPUP_HOLD_DURATION + Tuning.POPUP_FADE_DURATION
	scale = Vector3(0.55, 0.55, 0.55)


## 画中世界的伤害数字：小、短、只有四种颜色（普通白、暴击金、自己掉血红、回血绿）
func setup_number(at: Vector3, n: int, kind: int, p_font: Font) -> void:
	setup(at, "", false, NUM_COL[kind], p_font)
	_peak = 1.22
	_rise = 0.7
	_born = Time.get_ticks_msec()
	_kind = kind
	_amount = 0
	add_amount(n, kind)


func can_merge(at: Vector3, kind: int) -> bool:
	if (_kind <= Kind.CRIT) != (kind <= Kind.CRIT) or (kind > Kind.CRIT and kind != _kind):
		return false
	return _elapsed < 0.5 and Time.get_ticks_msec() - _born < 1500 and _start_pos.distance_to(at) < 1.7


func add_amount(n: int, kind: int) -> void:
	_amount += n
	if kind == Kind.CRIT and _kind == Kind.HIT:
		_kind = Kind.CRIT
	_base_color = NUM_COL[_kind]
	modulate = _base_color
	outline_modulate = Palette.OUTLINE
	text = ("+%d" if _kind == Kind.HEAL else ("-%d" if _kind == Kind.HURT else "%d")) % _amount
	var px: int = 31 if _kind != Kind.CRIT else 39
	if _amount >= 60:
		px += 8 # 累加出来的大数字大一号，爽感留给它
	if font_size != px:
		font_size = px
	outline_size = 9
	# 已经飘起来的数字不弹回原处，只是再蹦一下、重新计时
	if _elapsed > 0.0:
		_start_pos.y = position.y - 0.7 * 0.35
		_elapsed = 0.0


func setup_line(at: Vector3, p_text: String, keep: bool, col: Color, p_font: Font) -> void:
	setup(at, p_text, false, col, p_font)
	_peak = 1.12
	_rise = 0.35
	font_size = 40 if keep else 32
	outline_size = 10
	render_priority = 22
	outline_render_priority = 21


func _process(delta: float) -> void:
	_elapsed += delta

	# 1. 弹出放大到峰值再回弹到 1.0
	var s: float = 1.0
	var peak: float = _peak if _peak > 0.0 else Tuning.POPUP_SCALE_PEAK
	if _elapsed < Tuning.POPUP_POP_UP_TIME:
		var t: float = _elapsed / maxf(Tuning.POPUP_POP_UP_TIME, 0.001)
		s = lerpf(0.55, peak, t)
	elif _elapsed < Tuning.POPUP_POP_UP_TIME + Tuning.POPUP_POP_SETTLE_TIME:
		var t: float = (_elapsed - Tuning.POPUP_POP_UP_TIME) / maxf(Tuning.POPUP_POP_SETTLE_TIME, 0.001)
		s = lerpf(peak, 1.0, t)
	else:
		s = 1.0
	scale = Vector3(s, s, s)

	# 2. 向上缓出飘动
	var float_p: float = clampf(_elapsed / maxf(Tuning.POPUP_HOLD_DURATION, 0.01), 0.0, 1.0)
	var ease_out: float = 1.0 - pow(1.0 - float_p, 3.0)
	position.y = _start_pos.y + (_rise if _rise >= 0.0 else Tuning.POPUP_FLOAT_DIST) * ease_out

	# 3. 停留结束后淡出
	if _elapsed > Tuning.POPUP_HOLD_DURATION:
		var fade_p: float = clampf((_elapsed - Tuning.POPUP_HOLD_DURATION) / maxf(Tuning.POPUP_FADE_DURATION, 0.01), 0.0, 1.0)
		var a: float = 1.0 - fade_p
		modulate = Color(_base_color.r, _base_color.g, _base_color.b, a)
		outline_modulate = Color(Palette.OUTLINE.r, Palette.OUTLINE.g, Palette.OUTLINE.b, a)

	if _elapsed >= _total_duration:
		queue_free()
