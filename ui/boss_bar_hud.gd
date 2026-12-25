class_name BossBarHud
extends Control
## 耄耋 Boss 战专属 HUD：
## - 底部中央 P5 风斜切 Boss 血条（位于左下 HUD 与底部道具栏上方，零重叠）
## - 一阶段名号「哈气之王 耄耋」（Maodie, the First Hiss Lord）
## - 二阶段改名演出「初代圆头王 耄耋」（Maodie, the First Roundhead Lord）
## - 登场大字「应激者 耄耋」与转阶段大字「哈——气——」
## - 全屏三道猩红爪痕撕裂特效（叛变扑抓 / 三连抓）

const PHASE1_TITLE: String = "哈气之王 耄耋"
const PHASE1_SUB: String = "Maodie, the First Hiss Lord"
const PHASE2_TITLE: String = "初代圆头王 耄耋"
const PHASE2_SUB: String = "Maodie, the First Roundhead Lord"
const INTRO_TITLE: String = "应激者 耄耋"
const INTRO_SUB: String = "MAODIE, THE STRESSED"

const GOLD := Color(0.98, 0.78, 0.22)
const BAR_W: float = 480.0
const BAR_LEFT: float = 652.0 # 招式栏（F/C 两格）占到 x=634，血条从它右边开始
const BAR_H: float = 24.0

var _sage_tex: Texture2D = null
var _sage_cast_text: String = ""
var _sage_cast_timer: float = 0.0

var _font: Font = null
var _serif_font: Font = null
var _t: float = 0.0

# 血条状态
var _bar_active: bool = false
var _bar_alpha: float = 0.0
var _hp: int = 260
var _max_hp: int = 260
var _hp_ratio: float = 1.0
var _trail_ratio: float = 1.0
var _hit_flash: float = 0.0
var _phase: int = 1
var _rename_timer: float = 0.0 # >0 表示正在播放一阶段->二阶段改名演出

# 可配置 Boss 主题名号（默认保持耄耋原样，供课本 Boss 复用）
var _cfg_intro_title: String = INTRO_TITLE
var _cfg_intro_sub: String = INTRO_SUB
var _cfg_p1_title: String = PHASE1_TITLE
var _cfg_p1_sub: String = PHASE1_SUB
var _cfg_p2_title: String = PHASE2_TITLE
var _cfg_p2_sub: String = PHASE2_SUB
var _cfg_p2_banner: String = "哈——气——"
var _cfg_p2_banner_sub: String = "初代圆头王 耄耋  ·  " + PHASE2_SUB
var _cfg_p2_badge: String = "狮魂"
var _cfg_defeat_title: String = "耄耋已服气"
var _cfg_defeat_sub: String = "MAODIE CALMED DOWN"

# 期末周边缘倒计时（纯气氛）
var _exam_countdown_active: bool = false
var _exam_days_left: int = 7

# 终末技全屏倒计时（核爆 / 归零）
var _ult_countdown_active: bool = false
var _ult_seconds_left: float = 10.0
var _ult_mode: String = "nuke" # "nuke" | "zero"

# 屏幕闪白/归零闪光 与 庞加莱倒带特效
var _flash_color: Color = Color.WHITE
var _flash_timer: float = 0.0
var _flash_dur: float = 0.5
var _rewind_timer: float = 0.0
var _rewind_dur: float = 1.2

# 居中大字横幅状态
var _banner_timer: float = 0.0
var _banner_duration: float = 2.4
var _banner_main: String = ""
var _banner_sub: String = ""
var _banner_is_phase2: bool = false

# 屏幕三道红爪痕实例列表：{age, duration, side, big, seed_rot, origin_frac}
var _claw_marks: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_font = P5Theme.heavy_font()
	_serif_font = P5Theme.serif_heavy_font()


func reset_theme_to_maodie() -> void:
	_cfg_intro_title = INTRO_TITLE
	_cfg_intro_sub = INTRO_SUB
	_cfg_p1_title = PHASE1_TITLE
	_cfg_p1_sub = PHASE1_SUB
	_cfg_p2_title = PHASE2_TITLE
	_cfg_p2_sub = PHASE2_SUB
	_cfg_p2_banner = "哈——气——"
	_cfg_p2_banner_sub = "初代圆头王 耄耋  ·  " + PHASE2_SUB
	_cfg_p2_badge = "狮魂"
	_cfg_defeat_title = "耄耋已服气"
	_cfg_defeat_sub = "MAODIE CALMED DOWN"
	_exam_countdown_active = false
	_ult_countdown_active = false


func configure_boss_theme(cfg: Dictionary) -> void:
	_cfg_intro_title = String(cfg.get("intro_title", INTRO_TITLE))
	_cfg_intro_sub = String(cfg.get("intro_sub", INTRO_SUB))
	_cfg_p1_title = String(cfg.get("p1_title", PHASE1_TITLE))
	_cfg_p1_sub = String(cfg.get("p1_sub", PHASE1_SUB))
	_cfg_p2_title = String(cfg.get("p2_title", PHASE2_TITLE))
	_cfg_p2_sub = String(cfg.get("p2_sub", PHASE2_SUB))
	_cfg_p2_banner = String(cfg.get("p2_banner", "巨人的肩膀"))
	_cfg_p2_banner_sub = String(cfg.get("p2_banner_sub", _cfg_p2_title))
	_cfg_p2_badge = String(cfg.get("p2_badge", "智者"))
	_cfg_defeat_title = String(cfg.get("defeat_title", "课本已修完"))
	_cfg_defeat_sub = String(cfg.get("defeat_sub", "CREDITS EARNED"))
	_exam_countdown_active = false
	_ult_countdown_active = false


## 打到一半换名号（不重置别的）
func rename_boss(title: String, sub: String) -> void:
	_cfg_p1_title = title
	_cfg_p2_title = title
	_cfg_p1_sub = sub
	_cfg_p2_sub = sub


func show_boss_intro(max_hp_val: int) -> void:
	_max_hp = maxi(max_hp_val, 1)
	_hp = _max_hp
	_hp_ratio = 1.0
	_trail_ratio = 1.0
	_phase = 1
	_rename_timer = 0.0
	_bar_active = true
	if not StageRun.active: # 画中世界有自己的出场字幕，不重复弹
		_trigger_banner(_cfg_intro_title, _cfg_intro_sub, 2.5, false)
	queue_redraw()


func is_banner_active() -> bool:
	return _banner_timer > 0.0


func show_custom_banner(main_txt: String, sub_txt: String, dur: float = 2.2, is_gold: bool = true) -> void:
	_trigger_banner(main_txt, sub_txt, dur, is_gold)
	queue_redraw()


func set_exam_countdown(days_left: int, active: bool) -> void:
	_exam_days_left = maxi(days_left, 0)
	# 用户 2026-12-14：正值期末周，"距离期末考试还有 X 天"倒计时先不显示（加速机制保留）
	_exam_countdown_active = false
	queue_redraw()


func set_ultimate_countdown(seconds_left: float, mode: String, active: bool) -> void:
	_sage_cast_timer = 0.0
	_ult_seconds_left = maxf(seconds_left, 0.0)
	_ult_mode = mode
	_ult_countdown_active = active
	queue_redraw()


func trigger_screen_flash(col: Color, duration: float = 0.9) -> void:
	_flash_color = col
	_flash_dur = maxf(duration, 0.1)
	_flash_timer = _flash_dur
	queue_redraw()


func trigger_rewind_overlay(duration: float = 1.35) -> void:
	_rewind_dur = maxf(duration, 0.2)
	_rewind_timer = _rewind_dur
	queue_redraw()


func update_hp(cur_hp: int, max_hp_val: int) -> void:
	var prev_hp: int = _hp
	_max_hp = maxi(max_hp_val, 1)
	_hp = clampi(cur_hp, 0, _max_hp)
	_hp_ratio = clampf(float(_hp) / float(_max_hp), 0.0, 1.0)
	if _hp < prev_hp:
		_hit_flash = 1.0
	queue_redraw()


func trigger_phase2_rename() -> void:
	_phase = 2
	_rename_timer = 1.6
	_hit_flash = 1.0
	_exam_countdown_active = false
	_trigger_banner(_cfg_p2_banner, _cfg_p2_banner_sub, 2.2, true)
	queue_redraw()


func hide_boss_bar(defeated: bool = false) -> void:
	_bar_active = false
	_exam_countdown_active = false
	_ult_countdown_active = false
	if defeated:
		_trigger_banner(_cfg_defeat_title, _cfg_defeat_sub, 2.0, true)
	queue_redraw()


## 在屏幕划出红爪痕：side=-1 偏左，1 偏右，0 中央；big=true 为特写大爪
func trigger_claw_marks(side: int = 0, big: bool = false) -> void:
	var ox: float = 0.50 + float(side) * 0.14
	var oy: float = 0.45 + randf_range(-0.04, 0.04)
	var base_rot: float = deg_to_rad(-28.0 if side <= 0 else 28.0) + randf_range(-0.12, 0.12)
	_claw_marks.append({
		"age": 0.0,
		"duration": 0.62 if big else 0.48,
		"side": side,
		"big": big,
		"rot": base_rot,
		"origin_frac": Vector2(ox, oy),
	})
	queue_redraw()


func _trigger_banner(main_txt: String, sub_txt: String, dur: float, is_p2: bool) -> void:
	_banner_main = main_txt
	_banner_sub = sub_txt
	_banner_duration = maxf(dur, 0.6)
	_banner_timer = _banner_duration
	_banner_is_phase2 = is_p2


func _process(delta: float) -> void:
	# 首次编译着色器可能出现长帧，名号演出不应在首帧就跳过。
	delta = minf(delta, 0.05)
	_t += delta
	var dirty: bool = RunState.build != null and RunState.build.has_sage_gift("sage_schrodinger")
	if _sage_cast_timer > 0.0:
		_sage_cast_timer = maxf(0.0, _sage_cast_timer - delta)
		dirty = true

	var target_a: float = 1.0 if _bar_active else 0.0
	if absf(_bar_alpha - target_a) > 0.002:
		_bar_alpha = move_toward(_bar_alpha, target_a, delta * (3.2 if _bar_active else 2.6))
		dirty = true

	if _bar_alpha > 0.01:
		if absf(_trail_ratio - _hp_ratio) > 0.002:
			_trail_ratio = move_toward(_trail_ratio, _hp_ratio, delta * 0.36)
			dirty = true
		if _hit_flash > 0.0:
			_hit_flash = maxf(0.0, _hit_flash - delta * 4.2)
			dirty = true
		if _rename_timer > 0.0:
			_rename_timer = maxf(0.0, _rename_timer - delta)
			dirty = true
		if _phase >= 2:
			dirty = true # 二阶段金红脉动

	if _banner_timer > 0.0:
		_banner_timer = maxf(0.0, _banner_timer - delta)
		dirty = true

	if _exam_countdown_active or _ult_countdown_active:
		dirty = true

	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		dirty = true

	if _rewind_timer > 0.0:
		_rewind_timer = maxf(0.0, _rewind_timer - delta)
		dirty = true

	if not _claw_marks.is_empty():
		for i: int in range(_claw_marks.size() - 1, -1, -1):
			var cm: Dictionary = _claw_marks[i]
			cm["age"] = float(cm["age"]) + delta
			if float(cm["age"]) >= float(cm["duration"]):
				_claw_marks.remove_at(i)
		dirty = true

	if dirty:
		queue_redraw()


func _draw() -> void:
	if _font == null:
		return
	var vp: Vector2 = size
	if vp.x < 10.0 or vp.y < 10.0:
		vp = get_viewport_rect().size

	if not _claw_marks.is_empty():
		_draw_claw_marks(vp)
	if _exam_countdown_active:
		_draw_exam_countdown(vp)
	if _ult_countdown_active and _banner_timer <= 0.25:
		_draw_ultimate_countdown(vp)
	if _bar_alpha > 0.01:
		_draw_boss_bar(vp)
	if _banner_timer > 0.0:
		_draw_center_banner(vp)
	if RunState.build != null and RunState.build.sage_box_available:
		draw_string_outline(_font, Vector2(vp.x - 300.0, 470.0), "[%s] 开启薛定谔之箱（一次）" % Keys.text("box"), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 5, P5Theme.BLACK)
		draw_string(_font, Vector2(vp.x - 300.0, 470.0), "[%s] 开启薛定谔之箱（一次）" % Keys.text("box"), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, GOLD)
	if _sage_cast_timer > 0.0 and _sage_tex != null:
		_draw_sage_cast(vp)
	if _rewind_timer > 0.0:
		_draw_rewind_overlay(vp)
	if _flash_timer > 0.0:
		var fa: float = clampf(_flash_timer / maxf(_flash_dur, 0.05), 0.0, 1.0)
		draw_rect(Rect2(Vector2.ZERO, vp), Color(_flash_color.r, _flash_color.g, _flash_color.b, fa * _flash_color.a), true)


func _draw_boss_bar(vp: Vector2) -> void:
	# 屏幕底部可用区域：x = 652..1132（左边是招式栏 <=634，右下吉祥物 >=1145），
	# y = 532..604（位于冲刺条 y>=628 与底部道具栏 y>=658 上方），绝不遮挡现有 HUD
	var left_safe: float = BAR_LEFT
	var bar_w: float = clampf(vp.x - left_safe - 148.0, 240.0, BAR_W)
	var bar_y: float = vp.y - (96.0 if StageRun.active else 148.0) # 720p 下 y = 572..596，标题在 534..570
	if Keys.touch: # 手机右下角是按钮：屏幕够宽就缩短一点，不够宽搬到上面正中
		if vp.x >= 1500.0:
			bar_w = minf(bar_w, vp.x - left_safe - 462.0)
		else:
			left_safe = maxf((vp.x - bar_w) * 0.5, 446.0) # 左边是损失牌
			bar_y = 66.0 # 压在 Boss 说话那一行上面
	var bar_rect := Rect2(left_safe, bar_y, bar_w, BAR_H)

	var shake_off := Vector2.ZERO
	if _hit_flash > 0.05 or _rename_timer > 0.6:
		var amp: float = 5.5 if _rename_timer > 0.6 else (_hit_flash * 3.8)
		shake_off = Vector2(sin(_t * 85.0), cos(_t * 97.0)) * amp

	var r: Rect2 = Rect2(bar_rect.position + shake_off, bar_rect.size)
	var a: float = _bar_alpha
	var is_p2: bool = (_phase >= 2)
	var pulse: float = 0.5 + 0.5 * sin(_t * 8.0)

	# 1. 上方名号区（P5 剪报风斜切铭牌 + 英文副标）
	var title_txt: String = _cfg_p2_title if is_p2 else _cfg_p1_title
	var sub_txt: String = _cfg_p2_sub if is_p2 else _cfg_p1_sub
	var title_font: Font = _serif_font if _serif_font != null else _font
	var title_x_off: float = 64.0 if is_p2 else 12.0
	var title_pos := Vector2(r.position.x + title_x_off, r.position.y - 14.0)

	# 名号黑底斜切衬条
	var plate_r := Rect2(r.position.x + 6.0, r.position.y - 44.0, r.size.x - 12.0, 34.0)
	var plate_shadow: Color = Color(GOLD.r, GOLD.g, GOLD.b, 0.85 * a) if is_p2 else Color(P5Theme.RED.r, P5Theme.RED.g, P5Theme.RED.b, 0.85 * a)
	draw_colored_polygon(P5Theme.slant(Rect2(plate_r.position + Vector2(4.0, 4.0), plate_r.size), 12.0), plate_shadow)
	draw_colored_polygon(P5Theme.slant(plate_r, 12.0), Color(P5Theme.BLACK.r, P5Theme.BLACK.g, P5Theme.BLACK.b, 0.94 * a))

	# 二阶段在名号衬条左端内部绘制徽标（狮魂 / 智者，严格不越过左边界，零碰武器槽）
	if is_p2:
		var badge_r := Rect2(r.position.x + 12.0, r.position.y - 40.0, 46.0, 26.0)
		P5Theme.draw_box(self, badge_r, P5Theme.RED, 5.0, P5Theme.BLACK, 2.2, GOLD, Vector2(2.5, 2.5))
		var b_txt: String = _cfg_p2_badge
		var b_sz: Vector2 = _font.get_string_size(b_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14)
		draw_string_outline(_font, Vector2(badge_r.get_center().x - b_sz.x * 0.5, badge_r.get_center().y + 5.0), b_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14, 3, Color(P5Theme.BLACK, a))
		draw_string(_font, Vector2(badge_r.get_center().x - b_sz.x * 0.5, badge_r.get_center().y + 5.0), b_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14, Color(GOLD, a))

	# 改名演出：前 0.55s 显示旧名被猩红斜杠划断，之后炸开新名
	if _rename_timer > 1.05:
		var slash_p: float = clampf((1.6 - _rename_timer) / 0.55, 0.0, 1.0)
		draw_string_outline(title_font, title_pos, _cfg_p1_title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 23, 5, Color(P5Theme.BLACK, a))
		draw_string(title_font, title_pos, _cfg_p1_title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 23, Color(P5Theme.WHITE, 0.72 * a))
		var p0 := Vector2(title_pos.x - 4.0, title_pos.y - 6.0)
		var p1 := p0.lerp(Vector2(title_pos.x + 190.0, title_pos.y - 12.0), slash_p)
		draw_line(p0, p1, Color(P5Theme.RED, a), 5.5)
	else:
		var title_col: Color = GOLD.lerp(P5Theme.WHITE, 0.25 + 0.25 * pulse) if is_p2 else P5Theme.WHITE
		var out_col: Color = P5Theme.RED_DARK if is_p2 else P5Theme.BLACK
		if _rename_timer > 0.0:
			var pop_s: float = 1.0 + 0.24 * clampf(_rename_timer / 1.05, 0.0, 1.0)
			draw_set_transform(title_pos, deg_to_rad(-1.5), Vector2(pop_s, pop_s))
			draw_string_outline(title_font, Vector2.ZERO, title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 23, 6, Color(out_col, a))
			draw_string(title_font, Vector2.ZERO, title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 23, Color(title_col, a))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			draw_string_outline(title_font, title_pos, title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 23, 6, Color(out_col, a))
			draw_string(title_font, title_pos, title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 23, Color(title_col, a))

	# 英文副标（放在中文名右侧）
	var t_w: float = title_font.get_string_size(title_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 23).x
	var sub_pos := Vector2(title_pos.x + t_w + 14.0, r.position.y - 16.0)
	var sub_col: Color = Color(GOLD.r, GOLD.g, GOLD.b, 0.92 * a) if is_p2 else Color(P5Theme.CREAM.r, P5Theme.CREAM.g, P5Theme.CREAM.b, 0.90 * a)
	# 右侧数值 HP
	var hp_txt: String = "%d / %d" % [_hp, _max_hp]
	var hp_sz: Vector2 = _font.get_string_size(hp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16)
	var hp_pos := Vector2(r.end.x - hp_sz.x - 16.0, r.position.y - 16.0)
	# 名字太长、副标放不下时就不画，免得和血量数字叠在一起
	if sub_pos.x + _font.get_string_size(sub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13).x < hp_pos.x - 12.0:
		draw_string_outline(_font, sub_pos, sub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13, 3, Color(P5Theme.BLACK, a))
		draw_string(_font, sub_pos, sub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13, sub_col)
	draw_string_outline(_font, hp_pos, hp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16, 4, Color(P5Theme.BLACK, a))
	draw_string(_font, hp_pos, hp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16, Color(P5Theme.CREAM, a))

	# 2. P5 斜切粗黑描边猩红血条本体
	var skew: float = 11.0
	# 米白/金色错位底影
	var shadow_col: Color = Color(GOLD.r, GOLD.g, GOLD.b, 0.88 * a) if is_p2 else Color(P5Theme.CREAM.r, P5Theme.CREAM.g, P5Theme.CREAM.b, 0.92 * a)
	draw_colored_polygon(P5Theme.slant(Rect2(r.position + Vector2(5.0, 5.0), r.size), skew), shadow_col)
	# 粗黑外框
	draw_colored_polygon(P5Theme.slant(r.grow(3.5), skew + 1.0), Color(P5Theme.BLACK, a))
	# 深灰槽底
	var inner: Rect2 = r.grow(-1.0)
	draw_colored_polygon(P5Theme.slant(inner, skew), Color(0.14, 0.11, 0.13, 0.96 * a))

	# 缓冲残影条（米白/金）
	if _trail_ratio > 0.002:
		var tr_rect := Rect2(inner.position, Vector2(inner.size.x * _trail_ratio, inner.size.y))
		draw_colored_polygon(P5Theme.slant(tr_rect, minf(skew, tr_rect.size.x * 0.45)), Color(P5Theme.CREAM.r, P5Theme.CREAM.g, P5Theme.CREAM.b, 0.80 * a))

	# 猩红主血条
	if _hp_ratio > 0.002:
		var fl_rect := Rect2(inner.position, Vector2(inner.size.x * _hp_ratio, inner.size.y))
		var base_red: Color = P5Theme.RED.lerp(Color(0.98, 0.18, 0.12), pulse * 0.28) if is_p2 else P5Theme.RED
		if _hit_flash > 0.01:
			base_red = base_red.lerp(P5Theme.WHITE, _hit_flash * 0.55)
		draw_colored_polygon(P5Theme.slant(fl_rect, minf(skew, fl_rect.size.x * 0.45)), Color(base_red, a))
		# 顶部斜切高光带
		var hi_rect := Rect2(inner.position + Vector2(2.0, 1.5), Vector2(maxf(0.0, fl_rect.size.x - 4.0), 5.5))
		if hi_rect.size.x > 6.0:
			var hi_col: Color = GOLD if is_p2 else Color(1.0, 0.82, 0.78)
			draw_colored_polygon(P5Theme.slant(hi_rect, 4.0), Color(hi_col.r, hi_col.g, hi_col.b, 0.45 * a))

	# 50% 转阶段刻度线
	var mid_x: float = inner.position.x + inner.size.x * Tuning.MAODIE_PHASE2_HP_RATIO
	draw_line(
		Vector2(mid_x + skew * 0.45, inner.position.y - 2.0),
		Vector2(mid_x - skew * 0.45, inner.end.y + 2.0),
		Color(GOLD if is_p2 else P5Theme.CREAM, 0.90 * a),
		2.8
	)


func _draw_center_banner(vp: Vector2) -> void:
	var elapsed: float = _banner_duration - _banner_timer
	var in_p: float = clampf(elapsed / 0.22, 0.0, 1.0)
	var out_p: float = clampf(_banner_timer / 0.35, 0.0, 1.0)
	var alpha: float = minf(in_p, out_p)
	if alpha <= 0.01:
		return

	var small: float = 0.62 if StageRun.active else 1.0 # 画中世界里收成顶上一小条
	var cy: float = vp.y * (0.145 if StageRun.active else 0.27)
	var band_h: float = (96.0 if _banner_is_phase2 else 82.0) * small
	var half_w: float = lerpf(vp.x * 0.08, vp.x * 0.48 * small * small, 1.0 - pow(1.0 - in_p, 3.0))
	var rect := Rect2(vp.x * 0.5 - half_w, cy - band_h * 0.5, half_w * 2.0, band_h)

	# P5 斜切电影黑红长条
	var accent: Color = GOLD if _banner_is_phase2 else P5Theme.RED
	draw_colored_polygon(P5Theme.slant(Rect2(rect.position + Vector2(8.0, 8.0), rect.size), 24.0), Color(accent.r, accent.g, accent.b, 0.82 * alpha))
	draw_colored_polygon(P5Theme.slant(rect, 24.0), Color(P5Theme.BLACK.r, P5Theme.BLACK.g, P5Theme.BLACK.b, 0.90 * alpha))
	# 上下猩红/金色细装饰线
	draw_line(Vector2(rect.position.x + 28.0, rect.position.y + 4.0), Vector2(rect.end.x - 10.0, rect.position.y + 4.0), Color(accent, alpha), 3.2)
	draw_line(Vector2(rect.position.x + 10.0, rect.end.y - 4.0), Vector2(rect.end.x - 28.0, rect.end.y - 4.0), Color(accent, alpha), 3.2)

	var main_font: Font = _serif_font if _serif_font != null else _font
	var fs_main: int = roundi((56 if _banner_is_phase2 else 48) * small)
	var sc: float = lerpf(1.32, 1.0, 1.0 - pow(1.0 - in_p, 3.0))
	var m_sz: Vector2 = main_font.get_string_size(_banner_main, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs_main)

	draw_set_transform(Vector2(vp.x * 0.5, cy - 2.0), deg_to_rad(-1.6), Vector2(sc, sc))
	var main_col: Color = GOLD if _banner_is_phase2 else P5Theme.WHITE
	var out_col: Color = P5Theme.RED if _banner_is_phase2 else P5Theme.RED_DARK
	draw_string_outline(main_font, Vector2(-m_sz.x * 0.5, 10.0), _banner_main, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs_main, 10, Color(out_col, alpha))
	draw_string(main_font, Vector2(-m_sz.x * 0.5, 10.0), _banner_main, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs_main, Color(main_col, alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if not _banner_sub.is_empty():
		var fs_sub: int = 16 if small >= 1.0 else 13
		var s_sz: Vector2 = _font.get_string_size(_banner_sub, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs_sub)
		var sub_pos := Vector2(vp.x * 0.5 - s_sz.x * 0.5, cy + band_h * 0.5 - 12.0 * small * small)
		draw_string_outline(_font, sub_pos, _banner_sub, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs_sub, 4, Color(P5Theme.BLACK, alpha))
		draw_string(_font, sub_pos, _banner_sub, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs_sub, Color(P5Theme.CREAM, alpha))


func _draw_claw_marks(vp: Vector2) -> void:
	for cm: Dictionary in _claw_marks:
		var age: float = float(cm["age"])
		var dur: float = maxf(float(cm["duration"]), 0.1)
		var big: bool = bool(cm["big"])
		var rot: float = float(cm["rot"])
		var origin_f: Vector2 = cm["origin_frac"] as Vector2
		var center := Vector2(vp.x * origin_f.x, vp.y * origin_f.y)

		var slash_p: float = clampf(age / 0.11, 0.0, 1.0)
		var fade_p: float = clampf(1.0 - maxf(0.0, age - 0.16) / maxf(dur - 0.16, 0.05), 0.0, 1.0)
		if fade_p <= 0.01:
			continue

		var claw_count: int = 4 if big else 3
		var span: float = 340.0 if big else 245.0
		var gap: float = 42.0 if big else 34.0

		draw_set_transform(center, rot, Vector2.ONE)
		for ci: int in range(claw_count):
			var offset_y: float = (float(ci) - float(claw_count - 1) * 0.5) * gap
			var len_k: float = 1.0 - absf(float(ci) - float(claw_count - 1) * 0.5) * 0.12
			var half_len: float = span * 0.5 * len_k
			var x_start: float = -half_len
			var x_end: float = lerpf(x_start + 16.0, half_len, slash_p)
			var x1: float = lerpf(x_start, x_end, 0.28)
			var mid_x: float = lerpf(x_start, x_end, 0.50)
			var x3: float = lerpf(x_start, x_end, 0.72)
			var arch: float = (18.0 if big else 13.0) * (1.0 if ci % 2 == 0 else -0.75) * slash_p
			var thick: float = (13.0 if big else 9.0) * len_k * (0.7 + 0.3 * fade_p)

			# 尖头月牙爪痕多边形（各顶点沿 X 严格单调递增，保证永不自交）
			var poly := PackedVector2Array([
				Vector2(x_start, offset_y),
				Vector2(x1, offset_y - thick * 0.85 + arch * 0.6),
				Vector2(mid_x, offset_y - thick + arch),
				Vector2(x3, offset_y - thick * 0.72 + arch * 0.5),
				Vector2(x_end, offset_y),
				Vector2(x3, offset_y + thick * 0.55 + arch * 0.5),
				Vector2(mid_x, offset_y + thick * 0.85 + arch),
				Vector2(x1, offset_y + thick * 0.70 + arch * 0.6),
			])
			# 粗黑外描边 + 猩红爪痕 + 亮白核心高光
			draw_colored_polygon(NewsTvHud._expand_poly(poly, 4.0), Color(P5Theme.BLACK, 0.92 * fade_p))
			draw_colored_polygon(poly, Color(0.95, 0.08, 0.14, 0.96 * fade_p))
			var core_line := PackedVector2Array([
				Vector2(lerpf(x_start, x_end, 0.18), offset_y + arch * 0.35),
				Vector2(mid_x, offset_y + arch * 0.92),
				Vector2(lerpf(x_start, x_end, 0.82), offset_y + arch * 0.35),
			])
			draw_polyline(core_line, Color(P5Theme.WHITE, 0.88 * fade_p), 3.2 if big else 2.2, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_exam_countdown(vp: Vector2) -> void:
	# 屏幕右侧边缘“期末周”气氛倒计时（避开右上小电视与右下吉祥物）
	var pulse: float = 0.5 + 0.5 * sin(_t * 10.0)
	var box := Rect2(vp.x - 278.0, 168.0, 256.0, 56.0)
	var bg_col: Color = P5Theme.RED.lerp(Color(0.95, 0.15, 0.18), pulse * 0.35)
	draw_colored_polygon(P5Theme.slant(Rect2(box.position + Vector2(5.0, 5.0), box.size), 12.0), P5Theme.BLACK)
	draw_colored_polygon(P5Theme.slant(box, 12.0), bg_col)
	draw_colored_polygon(P5Theme.slant(box.grow(-4.0), 10.0), Color(P5Theme.BLACK, 0.88))
	var tag_txt: String = "★ 期末周加速中 ★"
	var main_txt: String = "距离期末考试还有 %d 天" % _exam_days_left
	draw_string_outline(_font, Vector2(box.position.x + 18.0, box.position.y + 21.0), tag_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13, 3, P5Theme.BLACK)
	draw_string(_font, Vector2(box.position.x + 18.0, box.position.y + 21.0), tag_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13, GOLD)
	draw_string_outline(_font, Vector2(box.position.x + 16.0, box.position.y + 45.0), main_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 19, 4, P5Theme.BLACK)
	draw_string(_font, Vector2(box.position.x + 16.0, box.position.y + 45.0), main_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 19, P5Theme.WHITE)


func _draw_ultimate_countdown(vp: Vector2) -> void:
	var is_zero: bool = (_ult_mode == "zero")
	var accent: Color = Color(0.45, 0.88, 1.0) if is_zero else Color(1.0, 0.18, 0.18)
	var pulse: float = 0.5 + 0.5 * sin(_t * 14.0)
	var sec_i: int = int(ceilf(_ult_seconds_left))
	var box := Rect2(vp.x * 0.5 - 230.0, 114.0, 460.0, 86.0)
	draw_colored_polygon(P5Theme.slant(Rect2(box.position + Vector2(6.0, 6.0), box.size), 18.0), Color(accent.r, accent.g, accent.b, 0.78))
	draw_colored_polygon(P5Theme.slant(box, 18.0), Color(P5Theme.BLACK.r, P5Theme.BLACK.g, P5Theme.BLACK.b, 0.92))

	var title: String = "终末技 · 归零（乘以零 · det=0）" if is_zero else "终末技 · 核爆（快跑出红圈！）"
	var sub: String = "跑出蓝白「0」圈 或 站上金色不动点！" if is_zero else "圈内建筑将全部炸平 · 留在圈内必死！"
	var main_font: Font = _serif_font if _serif_font != null else _font
	var num_txt: String = "%d" % sec_i if _ult_seconds_left > 1.0 else ("%.1f" % _ult_seconds_left)
	draw_string_outline(main_font, Vector2(box.position.x + 28.0, box.position.y + 58.0), num_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 52, 8, P5Theme.BLACK)
	draw_string(main_font, Vector2(box.position.x + 28.0, box.position.y + 58.0), num_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 52, accent.lerp(P5Theme.WHITE, 0.35 * pulse))

	draw_string_outline(_font, Vector2(box.position.x + 114.0, box.position.y + 36.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 20, 4, P5Theme.BLACK)
	draw_string(_font, Vector2(box.position.x + 114.0, box.position.y + 36.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 20, P5Theme.WHITE)
	draw_string_outline(_font, Vector2(box.position.x + 114.0, box.position.y + 64.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15, 3, P5Theme.BLACK)
	draw_string(_font, Vector2(box.position.x + 114.0, box.position.y + 64.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15, P5Theme.CREAM)


func _draw_rewind_overlay(vp: Vector2) -> void:
	var p: float = clampf(_rewind_timer / maxf(_rewind_dur, 0.1), 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0.08, 0.18, 0.32, 0.42 * p), true)
	# VHS 录像带倒带扫描横纹
	var step: float = 16.0
	var y_off: float = fmod(_t * 260.0, step)
	var y: float = y_off
	while y < vp.y:
		draw_line(Vector2(0.0, y), Vector2(vp.x, y), Color(0.65, 0.92, 1.0, 0.22 * p), 2.5)
		y += step
	var main_font: Font = _serif_font if _serif_font != null else _font
	var txt: String = "◄◄ 庞加莱回归 · 回到过去 (T-5s)"
	var sz: Vector2 = main_font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 38)
	var pos := Vector2(vp.x * 0.5 - sz.x * 0.5, vp.y * 0.42)
	draw_string_outline(main_font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 38, 8, P5Theme.BLACK)
	draw_string(main_font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 38, Color(0.65, 0.96, 1.0, p))


func show_sage_cast(skill_id: String, phase_val: int, sage_id: String, book_def: Dictionary) -> void:
	if phase_val != 2 or sage_id.is_empty():
		return
	for sage: Dictionary in book_def.get("sages", []):
		if String(sage["id"]) != sage_id:
			continue
		_sage_tex = load(String(sage["tex_path"])) as Texture2D
		if skill_id == "sage_enter":
			_sage_cast_text = "%s\n%s" % [sage["name"], sage["title"]]
		for skill: Dictionary in sage["skills"]:
			if String(skill["id"]) == skill_id:
				_sage_cast_text = "%s · %s\n%s" % [sage["name"], skill["label"], skill["formula"]]
		_sage_cast_timer = 5.0 if skill_id == "gauss_sum" else 4.0
		queue_redraw()


func _draw_sage_cast(vp: Vector2) -> void:
	# 独立展示位：整张原图等比缩放，不经遮罩，不受战场建筑或底部 HUD 遮挡。
	var panel := Rect2(vp.x - 254.0, 152.0, 238.0, 282.0)
	draw_style_box(_sage_panel_style(), panel)
	var area := Rect2(panel.position + Vector2(28.0, 14.0), Vector2(182.0, 174.0))
	var tex_size := _sage_tex.get_size()
	var ratio: float = minf(area.size.x / tex_size.x, area.size.y / tex_size.y)
	var fitted: Vector2 = tex_size * ratio
	draw_texture_rect(_sage_tex, Rect2(area.get_center() - fitted * 0.5, fitted), false)
	var lines: PackedStringArray = _sage_cast_text.split("\n")
	for i: int in range(lines.size()):
		var fs: int = 18 if i == 0 else 14
		var line: String = lines[i]
		while fs > 10 and _font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > 218.0:
			fs -= 1
		var tw: float = _font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(_font, Vector2(panel.get_center().x - tw * 0.5, panel.position.y + 218.0 + i * 28.0), line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, P5Theme.CREAM)


func _sage_panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.05, 0.06, 0.94)
	sb.border_color = GOLD
	sb.set_border_width_all(2)
	return sb
