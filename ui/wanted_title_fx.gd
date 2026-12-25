class_name WantedTitleFx
extends Control
## 上中通缉标题行（"通缉 ★★★★★+ Lv.6"）动效组件：
## 1. "通缉"逐字错相上下跳动 + 警灯红蓝交替闪烁（含外发光 + 粗黑描边）
## 2. 星星为普通五角星外形（粗黑描边），内部像液体容器随通缉进度从左到右、从底往上灌满，
##    液色由米白渐红，液面带多频不规则波浪；超过 5 星保留 "+" 标记
## 3. "Lv.数字"顶部带向上飘动的燃烧火焰，字身保留粗黑描边确保清晰可读

const STAR_SHADER: Shader = preload("res://ui/wanted_star.gdshader")
const FLAME_SHADER: Shader = preload("res://ui/wanted_flame.gdshader")

const SIREN_RED := Color(1.0, 0.14, 0.22)
const SIREN_BLUE := Color(0.15, 0.35, 1.0)
const MAX_STARS: int = 5
const STAR_SIZE: float = 23.0
const STAR_STEP: float = 21.5
const STAR_PHASES: Array[float] = [0.13, 0.47, 0.81, 0.29, 0.64]

var _font: Font = null
var _t: float = 0.0
var _stars: Array[ColorRect] = []
var _star_mats: Array[ShaderMaterial] = []
var _flame_rect: ColorRect = null
var _flame_mat: ShaderMaterial = null
var _lv_anchor := Vector2.ZERO
var _lv_text: String = "Lv.1"
var _plus_anchor := Vector2.ZERO
var _show_plus: bool = false
var _tong_pos := Vector2.ZERO
var _ji_pos := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = P5Theme.heavy_font()

	# 火焰层放在父节点绘制之后/底层（show_behind_parent=true 确保 Lv.数字 本体压在火焰之上清晰可读）
	_flame_rect = ColorRect.new()
	_flame_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flame_rect.show_behind_parent = true
	_flame_rect.color = Color.WHITE
	_flame_mat = ShaderMaterial.new()
	_flame_mat.shader = FLAME_SHADER
	_flame_rect.material = _flame_mat
	add_child(_flame_rect)

	# 5 颗液态五角星节点（用独立 ShaderMaterial 控制各自的填充高度与波浪相位）
	for i: int in range(MAX_STARS):
		var sr := ColorRect.new()
		sr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sr.color = Color.WHITE
		sr.size = Vector2(STAR_SIZE, STAR_SIZE)
		var mat := ShaderMaterial.new()
		mat.shader = STAR_SHADER
		mat.set_shader_parameter("phase_seed", STAR_PHASES[i])
		sr.material = mat
		add_child(sr)
		_stars.append(sr)
		_star_mats.append(mat)


func _process(delta: float) -> void:
	_t += delta
	_sync_layout_and_shaders()
	queue_redraw()


func _sync_layout_and_shaders() -> void:
	var lv: int = maxi(Investigation.wanted_level, 1)
	var ratio: float = clampf(Investigation.get_level_ratio(), 0.0, 1.0)
	var star_cnt: int = mini(lv, MAX_STARS)
	_show_plus = lv > MAX_STARS
	_lv_text = "Lv.%d" % lv

	var fs_title: int = 21
	var fs_lv: int = 21
	var w_char: float = _font.get_string_size("通", HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs_title).x
	var w_tongji: float = w_char * 2.0 + 2.0
	var gap_after_title: float = 8.0
	var w_stars: float = STAR_SIZE + float(maxi(star_cnt - 1, 0)) * STAR_STEP
	var w_plus: float = 13.0 if _show_plus else 0.0
	var gap_before_lv: float = 10.0
	var w_lv: float = _font.get_string_size(_lv_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs_lv).x

	var total_w: float = w_tongji + gap_after_title + w_stars + w_plus + gap_before_lv + w_lv
	var max_w: float = 250.0
	var sc: float = minf(1.0, max_w / maxf(total_w, 1.0))
	scale = Vector2(sc, sc)
	pivot_offset = size * 0.5

	var cy: float = size.y * 0.5
	var cur_x: float = (size.x - total_w) * 0.5

	_tong_pos = Vector2(cur_x + w_char * 0.5, cy)
	_ji_pos = Vector2(cur_x + w_char * 1.5 + 2.0, cy)
	cur_x += w_tongji + gap_after_title

	# 逐颗更新五角星位置与从左到右依次灌满的液面参数
	var total_fill: float = ratio * float(star_cnt)
	for i: int in range(MAX_STARS):
		var sr: ColorRect = _stars[i]
		if i < star_cnt:
			sr.visible = true
			sr.position = Vector2(cur_x + float(i) * STAR_STEP, cy - STAR_SIZE * 0.5 - 1.0)
			var f: float = clampf(total_fill - float(i), 0.0, 1.0)
			var mat: ShaderMaterial = _star_mats[i]
			mat.set_shader_parameter("fill_amount", f)
			mat.set_shader_parameter("color_progress", ratio)
			mat.set_shader_parameter("time_sec", _t)
		else:
			sr.visible = false
	cur_x += w_stars

	if _show_plus:
		_plus_anchor = Vector2(cur_x + w_plus * 0.5 - 1.0, cy)
		cur_x += w_plus

	cur_x += gap_before_lv
	_lv_anchor = Vector2(cur_x + w_lv * 0.5, cy)

	# 火焰条紧贴 Lv.数字 上沿并向上飘出（顶部留边，绝不被屏幕顶边裁平）
	if _flame_rect != null and _flame_mat != null:
		var flame_w: float = w_lv + 18.0
		var flame_h: float = 24.0 + clampf(float(lv - 1) * 0.8, 0.0, 4.5)
		_flame_rect.position = Vector2(_lv_anchor.x - flame_w * 0.5, maxf(-3.0, cy - flame_h + 4.5))
		_flame_rect.size = Vector2(flame_w, flame_h)
		_flame_mat.set_shader_parameter("time_sec", _t)
		var flame_int: float = clampf(0.88 + float(lv - 1) * 0.12 + ratio * 0.20, 0.88, 1.65)
		_flame_mat.set_shader_parameter("intensity", flame_int)


func _draw() -> void:
	if _font == null:
		return

	# 1. "通缉"逐字上下跳动 + 警灯红蓝交替（一红一蓝轮换）
	var siren_mix: float = smoothstep(-0.35, 0.35, sin(_t * 13.5))
	var col_tong: Color = SIREN_RED.lerp(SIREN_BLUE, siren_mix)
	var col_ji: Color = SIREN_BLUE.lerp(SIREN_RED, siren_mix)
	var bob_tong: float = sin(_t * 5.4) * 2.4
	var bob_ji: float = sin(_t * 5.4 + 1.9) * 2.4
	var rot_tong: float = sin(_t * 5.4) * deg_to_rad(-3.2)
	var rot_ji: float = sin(_t * 5.4 + 1.9) * deg_to_rad(3.2)

	_draw_siren_char("通", _tong_pos + Vector2(0.0, bob_tong), 22, col_tong, rot_tong)
	_draw_siren_char("缉", _ji_pos + Vector2(0.0, bob_ji), 22, col_ji, rot_ji)

	# 2. 超过 5 星的 "+" 标记（白/米白随进度泛红 + 粗黑描边）
	if _show_plus:
		var ratio: float = clampf(Investigation.get_level_ratio(), 0.0, 1.0)
		var plus_col: Color = P5Theme.CREAM.lerp(SIREN_RED, ratio * 0.75 + 0.25)
		var pulse_y: float = sin(_t * 6.0) * 1.1
		_draw_outlined_text("+", _plus_anchor + Vector2(0.0, pulse_y), 20, plus_col, 7)

	# 3. "Lv.数字"（保留粗黑描边与纯白字身，压在火焰基部上方保证清晰可读）
	var lv_col: Color = P5Theme.WHITE.lerp(P5Theme.CREAM, 0.20 + 0.15 * sin(_t * 10.0))
	_draw_outlined_text(_lv_text, _lv_anchor, 21, lv_col, 7)


func _draw_siren_char(ch: String, center: Vector2, fs: int, col: Color, rot: float) -> void:
	# 警灯外发光晕（柔和叠在字背后）
	draw_circle(center, 15.0, Color(col.r, col.g, col.b, 0.24))
	draw_circle(center, 10.0, Color(col.r, col.g, col.b, 0.34))
	var sz: Vector2 = _font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs)
	draw_set_transform(center, rot, Vector2.ONE)
	var pos := Vector2(-sz.x * 0.5, float(fs) * 0.36)
	# 极细外辉光描边 + 粗黑 P5 描边 + 警灯高亮色字身
	draw_string_outline(_font, pos, ch, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, 11, Color(col.r, col.g, col.b, 0.42))
	draw_string_outline(_font, pos, ch, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, 7, P5Theme.BLACK)
	draw_string(_font, pos, ch, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, col.lerp(P5Theme.WHITE, 0.18))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_outlined_text(s: String, center: Vector2, fs: int, col: Color, outline: int) -> void:
	var sz: Vector2 = _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs)
	draw_set_transform(center, 0.0, Vector2.ONE)
	var pos := Vector2(-sz.x * 0.5, float(fs) * 0.36)
	draw_string_outline(_font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, outline, P5Theme.BLACK)
	draw_string(_font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
