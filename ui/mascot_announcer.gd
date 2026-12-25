class_name MascotAnnouncerHud
extends Control
## 右下角真猫“耄耋”小吉祥物（紧急提醒员 + 惊喜夸你 + 红温应激 + 3 次叛变演出 + 指人的手）：
## - 待机：mascot_idle（平静大眼），以底边为轴有节奏弹性挤压拉伸，偶尔多弹一下/歪头
## - 紧急提醒（哈气）：播 maodie_anim/hiss_0..5（11fps 停在最后一帧，结束倒放回平静），快速抖+拉长，同时召唤 mascot_point_hand 指向危险/玩家
## - 惊喜/夸你：哈气提醒后玩家听劝没受伤（或楼塌避开），切 mascot_wow，向上弹起再落地压扁，气泡“哦？难道说……你听劝了？”（1.5s 后回待机）
## - 应激红温：哈气提醒后 3 秒内玩家仍受伤，切新版 mascot_stress（按高度统一显示），剧烈不规则弹跳 + 脸涨红 + 炸毛线 + 头顶热气线
## - 叛变（第 3 次应激）：红温到顶剧烈抖动、气泡“哈！！！！”，跳出右下角 HUD 落进场景触发 Boss 战；右下角留“出走中”空纸板
## - 打赢回归：缩回贴纸大小、脸恢复正常、跳回右下角，复用 mascot_wow 并冒出“……哈。”，本局不再叛变

signal betrayal_started()
signal betrayal_leap_started()
signal betrayal_landed()
signal return_completed()

const TEX_IDLE: Texture2D = preload("res://ui/kit/mascot_idle.png")
const TEX_HISS: Texture2D = preload("res://ui/kit/mascot_hiss.png")
const TEX_STRESS: Texture2D = preload("res://ui/kit/mascot_stress.png")
const TEX_WOW: Texture2D = preload("res://ui/kit/mascot_wow.png")
const TEX_POINT_HAND: Texture2D = preload("res://ui/kit/mascot_point_hand.png")
const HEAT_SHADER: Shader = preload("res://ui/mascot_heat.gdshader")

const HISS_FRAMES: Array[Texture2D] = [
	preload("res://ui/kit/maodie_anim/hiss_0.png"),
	preload("res://ui/kit/maodie_anim/hiss_1.png"),
	preload("res://ui/kit/maodie_anim/hiss_2.png"),
	preload("res://ui/kit/maodie_anim/hiss_3.png"),
	preload("res://ui/kit/maodie_anim/hiss_4.png"),
	preload("res://ui/kit/maodie_anim/hiss_5.png"),
]

const PANEL_W: float = 476.0
const PANEL_H: float = 216.0
const MASCOT_H: float = 120.0
const MASCOT_FOOT := Vector2(394.0, 218.0) # 贴右下角（兼容更宽的应激贴图，右侧不裁切且不挡左侧道具栏）
const MOUTH_ANCHOR := Vector2(354.0, 150.0) # 猫嘴附近气泡弹出锚点

const MAX_QUEUE_SIZE: int = 4
const HISS_HURT_WINDOW: float = 3.0
const STRESS_DURATION: float = 1.5
const WOW_DURATION: float = 1.5
const HISS_ANIM_FPS: float = 11.0
const TRANS_SQUASH_DUR: float = 0.34
const HAND_POP_DUR: float = 0.16
const HAND_RETRACT_DUR: float = 0.20

const STRESS_LINES: Array[String] = [
	"哈！！叫你跑！",
	"哈！！我都哈气提醒了！",
	"哈！！快躲开啊！",
]

enum BetrayState {
	NONE = 0,
	CHARGING = 1, # 红温到顶 + 剧烈抖动 + “哈！！！！”
	LEAPING_OUT = 2, # 从右下角 HUD 跳出落进场景
	ABSENT = 3, # Boss 战中，右下角留“出走中”空纸板
	RETURNING = 4, # 打赢后缩回贴纸大小飞回右下角
}

enum VisualState {
	IDLE = 0,
	HISS = 1,
	HISS_OUT = 2,
	STRESS = 3,
	WOW = 4,
	HAPPY = 5,
	CHARGING = 6,
}


class _FgOverlay extends Control:
	var owner_hud: MascotAnnouncerHud = null

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if owner_hud != null:
			owner_hud._draw_foreground(self)


class _LeapOverlay extends Control:
	var owner_hud: MascotAnnouncerHud = null

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if owner_hud != null:
			owner_hud._draw_fullscreen_overlay(self)


var _font: Font = null
var _t: float = 0.0
var _tilt_wait: float = 2.6
var _tilt_timer: float = 0.0
var _tilt_dir: float = 1.0
var _happy_timer: float = 0.0
var _pop_strength: float = 0.0

# 弹性状态切换过冲
var _prev_visual_state: int = VisualState.IDLE
var _trans_timer: float = 0.0

# 哈气逐帧动画（hiss_0..5 正放/停尾帧/倒放）
var _hiss_frame_f: float = 0.0
var _hiss_reversing: bool = false

# 惊喜/夸你状态（“哦？难道说……你听劝了？”）
var _wow_timer: float = 0.0
var _wow_elapsed: float = 0.0
var _wow_text: String = "哦？难道说……你听劝了？"
var _wow_cd: float = 0.0
var _alert_hurt_flag: bool = false
var _recent_collapse_timer: float = 0.0

# 哈气与应激
var _hiss_window_timer: float = 0.0 # 哈气提醒后的 3 秒应激监听窗口
var _hiss_grace_timer: float = 0.0 # 防同一帧由低血/麻痹刚触发哈气时立即自触发应激
var _stress_timer: float = 0.0
var _stress_elapsed: float = 0.0
var _stress_text: String = "哈！！叫你跑！"
var _stress_idx: int = 0

var count_stress: bool = true # 画中世界里关掉：只哈气、不计数、不跳出来打架
# 红温与叛变状态
var _stress_count: int = 0
var _heat_level: float = 0.0
var _heat_target: float = 0.0
var _betrayed_once: bool = false
var _betray_state: int = BetrayState.NONE
var _betray_timer: float = 0.0
var _betray_duration: float = 0.85
var _leap_target_screen_pos: Vector2 = Vector2(720.0, 340.0)
var _leap_start_screen_pos: Vector2 = Vector2(1200.0, 660.0)
var _leap_target_provider: Callable = Callable()
var _betrayal_blocked_provider: Callable = Callable()
var _humble_timer: float = 0.0 # 打赢回归后的“……哈。”气泡计时
var _humble_elapsed: float = 0.0

# 指向危险/玩家的橘色小手（全屏绘制）
var _camera_ref: Camera3D = null
var _player_ref: Node3D = null
var _hand_active: bool = false
var _hand_retracting: bool = false
var _hand_anim_t: float = 0.0
var _hand_cur_pos: Vector2 = Vector2(1150.0, 600.0)
var _hand_cur_angle: float = PI
var _hand_retract_start: Vector2 = Vector2(1150.0, 600.0)
var _hand_target_world: Vector3 = Vector3.ZERO
var _hand_has_world_pos: bool = false
var _hand_target_node: Node3D = null
var _hand_screen_override: Vector2 = Vector2.ZERO
var _hand_has_screen_override: bool = false

var _current: Dictionary = {}
var _queue: Array[Dictionary] = []

# 子节点：底影 + 着色器贴纸（支持脸部红温）+ 前景特效/气泡层 + 全屏覆盖层（指人手 + 叛变飞跃）
var _cat_shadow: TextureRect = null
var _cat_rect: TextureRect = null
var _cat_heat_mat: ShaderMaterial = null
var _fg_overlay: _FgOverlay = null
var _leap_overlay: _LeapOverlay = null

# 供 _fg_overlay 同步当前猫的位置与尺寸
var _last_cat_center: Vector2 = Vector2(394.0, 158.0)
var _last_cat_h: float = 120.0
var _last_stressed: bool = false
var _last_hissing: bool = false
var _last_charging: bool = false
var _last_wow: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = -PANEL_W
	offset_right = 0.0
	offset_top = -PANEL_H
	offset_bottom = 0.0
	_font = P5Theme.heavy_font()

	_cat_shadow = TextureRect.new()
	_cat_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cat_shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cat_shadow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_cat_shadow.modulate = Color(0.03, 0.02, 0.03, 0.52)
	add_child(_cat_shadow)

	_cat_heat_mat = ShaderMaterial.new()
	_cat_heat_mat.shader = HEAT_SHADER
	_cat_heat_mat.set_shader_parameter("heat_level", 0.0)
	_cat_heat_mat.set_shader_parameter("time_sec", 0.0)

	_cat_rect = TextureRect.new()
	_cat_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cat_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cat_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_cat_rect.material = _cat_heat_mat
	add_child(_cat_rect)

	_fg_overlay = _FgOverlay.new()
	_fg_overlay.owner_hud = self
	_fg_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_fg_overlay)


func attach_leap_overlay(hud_root: Control) -> void:
	if is_instance_valid(_leap_overlay) or hud_root == null:
		return
	_leap_overlay = _LeapOverlay.new()
	_leap_overlay.name = "MascotLeapOverlay"
	_leap_overlay.owner_hud = self
	_leap_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud_root.add_child(_leap_overlay)


func set_world_projector(cam: Camera3D, player: Node3D) -> void:
	_camera_ref = cam
	_player_ref = player


func set_leap_target_provider(provider: Callable) -> void:
	_leap_target_provider = provider


func set_betrayal_blocked_provider(provider: Callable) -> void:
	_betrayal_blocked_provider = provider


func get_stress_count() -> int:
	return _stress_count


## 换了一幅画：它还记着上一幅里被惹毛了几次
func set_stress_count(n: int) -> void:
	_stress_count = n


func get_heat_level() -> float:
	return _heat_level


func is_boss_absent() -> bool:
	return _betray_state == BetrayState.LEAPING_OUT or _betray_state == BetrayState.ABSENT or _betray_state == BetrayState.RETURNING


func is_betrayal_in_progress() -> bool:
	return _betray_state != BetrayState.NONE


func is_wow_active() -> bool:
	return _wow_timer > 0.0


var _calm: bool = false
var _calm_last: int = -99999


## 画中世界用：猫缩小一圈，只说要紧的
func set_calm() -> void:
	_calm = true
	pivot_offset = Vector2(PANEL_W, PANEL_H)
	scale = Vector2.ONE * 0.8


## 推入一条紧急哈气提醒；可选传入危险的 3D 世界坐标或节点供指人的手实时追踪
func push_alert(
	tag: String,
	text: String,
	duration: float = 2.6,
	priority: int = 1,
	show_countdown: bool = false,
	dedupe_key: String = "",
	target_world_pos: Variant = null,
	target_node: Node3D = null
) -> void:
	if _betray_state != BetrayState.NONE:
		return
	if _calm and priority < 3:
		# 画中世界：被电、被照到这类屏幕上看得见的事不用再说一遍；要紧的也隔一阵才提醒
		var now: int = Time.get_ticks_msec()
		if priority < 2 or now - _calm_last < 9000:
			return
		_calm_last = now
	var clean: String = text.strip_edges()
	if clean.is_empty():
		return
	if not clean.begins_with("哈"):
		clean = "哈——！" + clean
	var dur: float = maxf(duration, 1.4)

	var has_wpos: bool = target_world_pos is Vector3
	var wpos: Vector3 = target_world_pos as Vector3 if has_wpos else Vector3.ZERO

	if not _current.is_empty() and not dedupe_key.is_empty() and String(_current.get("dedupe_key", "")) == dedupe_key:
		if priority >= 2:
			_current["tag"] = tag
			_current["text"] = clean
			_current["duration"] = dur
			_current["remaining"] = dur
			_current["show_countdown"] = show_countdown
			_current["has_world_pos"] = has_wpos
			_current["world_pos"] = wpos
			_current["target_node"] = target_node
			_hiss_window_timer = HISS_HURT_WINDOW
			_hiss_grace_timer = 0.15
			_alert_hurt_flag = false
			_pop_strength = 1.0
			_bind_hand_for_entry(_current)
			_redraw_all()
		return

	if not dedupe_key.is_empty():
		for q_item: Dictionary in _queue:
			if String(q_item.get("dedupe_key", "")) == dedupe_key:
				q_item["text"] = clean
				q_item["duration"] = dur
				q_item["remaining"] = dur
				q_item["has_world_pos"] = has_wpos
				q_item["world_pos"] = wpos
				q_item["target_node"] = target_node
				return

	var entry: Dictionary = {
		"tag": tag,
		"text": clean,
		"duration": dur,
		"remaining": dur,
		"priority": priority,
		"show_countdown": show_countdown,
		"dedupe_key": dedupe_key,
		"elapsed": 0.0,
		"has_world_pos": has_wpos,
		"world_pos": wpos,
		"target_node": target_node,
		"is_collapse": dedupe_key.begins_with("collapse_"),
	}

	if _current.is_empty():
		_start_alert(entry)
	elif priority > int(_current.get("priority", 0)):
		if float(_current.get("remaining", 0.0)) > 0.9:
			var prev: Dictionary = _current.duplicate()
			prev["elapsed"] = 0.0
			_queue.push_front(prev)
		_start_alert(entry)
	else:
		if _queue.size() < MAX_QUEUE_SIZE:
			_queue.append(entry)
		elif priority >= int(_queue[_queue.size() - 1].get("priority", 0)):
			_queue[_queue.size() - 1] = entry


## 玩家受伤回调接入：记录当前提醒期间受伤；哈气提醒后 3 秒内玩家仍受伤则记 1 次应激，满 3 次触发叛变！
func notify_player_hurt() -> void:
	if _betray_state != BetrayState.NONE:
		return
	if not _current.is_empty() or _hiss_window_timer > 0.0:
		_alert_hurt_flag = true
	if _hiss_window_timer <= 0.0 or _hiss_grace_timer > 0.0 or _stress_timer > 0.0:
		return
	trigger_stress()


## 现有楼塌完成回调接入（show_demolish_stamp）：若刚提醒楼塌且玩家听劝未受伤，触发“惊喜/夸你”
func notify_collapse_finished() -> void:
	if _betray_state != BetrayState.NONE or _stress_timer > 0.0:
		return
	var in_collapse_alert: bool = (not _current.is_empty()) and bool(_current.get("is_collapse", false))
	if (in_collapse_alert or _recent_collapse_timer > 0.0) and not _alert_hurt_flag:
		if in_collapse_alert:
			_current.clear()
			_retract_hand()
		_recent_collapse_timer = 0.0
		trigger_wow("哦？难道说……你听劝了？")
		return
	trigger_happy(2.0)


## 触发第四状态“惊喜/夸你”（mascot_wow.png，弹起落地压扁，1.5s 后回待机）
func trigger_wow(custom_text: String = "哦？难道说……你听劝了？", duration: float = WOW_DURATION) -> void:
	if _betray_state != BetrayState.NONE:
		return
	_wow_timer = maxf(duration, 1.0)
	_wow_elapsed = 0.0
	_wow_text = custom_text if not custom_text.is_empty() else "哦？难道说……你听劝了？"
	_wow_cd = 2.6
	_happy_timer = 0.0
	_humble_timer = 0.0
	_hiss_reversing = false
	_hiss_frame_f = 0.0
	_hiss_window_timer = 0.0
	_pop_strength = 1.0
	_retract_hand()
	_redraw_all()


## 触发一次应激（自动累加红温与计数；满 3 次且本局未叛变则进入叛变演出）
func trigger_stress(custom_text: String = "") -> void:
	if _betray_state != BetrayState.NONE:
		return
	_stress_count = _stress_count + 1 if count_stress else 1
	_hiss_window_timer = 0.0
	_alert_hurt_flag = true
	_wow_timer = 0.0
	_happy_timer = 0.0
	_humble_timer = 0.0
	_hiss_reversing = false
	_pop_strength = 1.0
	_retract_hand()

	var blocked: bool = _betrayal_blocked_provider.is_valid() and bool(_betrayal_blocked_provider.call())
	if not _betrayed_once and not blocked and _stress_count >= Tuning.MAODIE_STRESS_TRIGGER_COUNT:
		_begin_betrayal_sequence()
		return

	_stress_timer = STRESS_DURATION
	_stress_elapsed = 0.0
	_heat_target = clampf(0.56 + float(_stress_count - 1) * 0.28, 0.56, 0.92)
	if not custom_text.is_empty():
		_stress_text = custom_text
	else:
		_stress_text = STRESS_LINES[_stress_idx % STRESS_LINES.size()]
		_stress_idx += 1
	_redraw_all()


## 供 --autoplay=maodie 直接触发完整叛变演出（红温满值 -> “哈！！！！” -> 跳出 HUD 落进场景）
func force_trigger_betrayal(repeat: bool = false) -> void:
	if _betray_state != BetrayState.NONE or (_betrayed_once and not repeat):
		return
	_stress_count = maxi(_stress_count, Tuning.MAODIE_STRESS_TRIGGER_COUNT)
	_begin_betrayal_sequence()


func _begin_betrayal_sequence() -> void:
	_betray_state = BetrayState.CHARGING
	_betray_timer = 0.0
	_betray_duration = Tuning.MAODIE_BETRAY_CHARGE_SEC
	_current.clear()
	_queue.clear()
	_stress_timer = 0.0
	_wow_timer = 0.0
	_happy_timer = 0.0
	_humble_timer = 0.0
	_hiss_reversing = false
	_retract_hand()
	_heat_level = maxf(_heat_level, 0.85)
	_heat_target = 1.0
	_pop_strength = 1.0
	SFX.play("maodie_hiss", 2.0)
	FX.add_trauma(0.32)
	_sync_cat_sprite_nodes()
	betrayal_started.emit()
	_redraw_all()


## Boss 战打赢：耄耋缩回贴纸大小、脸恢复正常、跳回右下角并弹出“……哈。”
func play_return_from_boss(from_screen_pos: Vector2) -> void:
	_betrayed_once = true
	_betray_state = BetrayState.RETURNING
	_betray_timer = 0.0
	_betray_duration = 0.62
	_heat_level = 0.0
	_heat_target = 0.0
	_stress_count = 0
	_current.clear()
	_queue.clear()
	_retract_hand()
	var vp_size: Vector2 = get_viewport_rect().size
	_leap_start_screen_pos = from_screen_pos
	_leap_target_screen_pos = vp_size - (Vector2(PANEL_W, PANEL_H) - MASCOT_FOOT + Vector2(0.0, MASCOT_H * 0.5)) * scale
	_redraw_all()


## 强拆成功欢呼：仅空闲且未叛变出走时触发
func trigger_happy(duration: float = 1.8) -> void:
	if _betray_state != BetrayState.NONE:
		return
	if _current.is_empty() and _queue.is_empty() and _stress_timer <= 0.0 and _wow_timer <= 0.0:
		_happy_timer = maxf(_happy_timer, duration)
		_pop_strength = 0.8
		_redraw_all()


func is_alerting() -> bool:
	return _betray_state == BetrayState.CHARGING or _stress_timer > 0.0 or not _current.is_empty()


## 供截屏演示指定指人手屏幕目标（常规玩法自动使用 3D 投影）
func debug_set_hand_screen_target(screen_pos: Vector2) -> void:
	_hand_screen_override = screen_pos
	_hand_has_screen_override = true


func debug_clear_hand_screen_target() -> void:
	_hand_has_screen_override = false


func _start_alert(entry: Dictionary) -> void:
	var was_hissing: bool = (not _current.is_empty()) or _hiss_reversing
	_current = entry
	_wow_timer = 0.0
	_happy_timer = 0.0
	_humble_timer = 0.0
	_hiss_reversing = false
	if not was_hissing:
		_hiss_frame_f = 0.0
	_hiss_window_timer = HISS_HURT_WINDOW
	_hiss_grace_timer = 0.15
	_alert_hurt_flag = false
	if bool(entry.get("is_collapse", false)):
		_recent_collapse_timer = float(entry.get("duration", 2.5)) + 1.2
	_pop_strength = 1.0
	_bind_hand_for_entry(entry)
	_redraw_all()


func _bind_hand_for_entry(entry: Dictionary) -> void:
	_hand_has_world_pos = bool(entry.get("has_world_pos", false))
	_hand_target_world = entry.get("world_pos", Vector3.ZERO) as Vector3
	var tn: Variant = entry.get("target_node", null)
	_hand_target_node = tn as Node3D if (is_instance_valid(tn) and tn is Node3D) else null # 先查还在不在，目标可能刚被删掉
	if not _hand_active or _hand_retracting:
		_hand_active = true
		_hand_retracting = false
		_hand_anim_t = 0.0
		_hand_cur_pos = _get_mascot_screen_origin()
		_hand_cur_angle = PI


func _retract_hand() -> void:
	if _hand_active and not _hand_retracting:
		_hand_retracting = true
		_hand_anim_t = 0.0
		_hand_retract_start = _hand_cur_pos


func _get_mascot_screen_origin() -> Vector2:
	var vp_size: Vector2 = get_viewport_rect().size
	if vp_size.x <= 1.0:
		vp_size = Vector2(1280.0, 720.0)
	return vp_size - (Vector2(PANEL_W, PANEL_H) - MASCOT_FOOT + Vector2(36.0, MASCOT_H * 0.65)) * scale


func _process(delta: float) -> void:
	_t += delta
	if _pop_strength > 0.0:
		_pop_strength = maxf(0.0, _pop_strength - delta * 3.8)
	if _trans_timer > 0.0:
		_trans_timer = maxf(0.0, _trans_timer - delta)
	if _hiss_window_timer > 0.0:
		_hiss_window_timer = maxf(0.0, _hiss_window_timer - delta)
	if _hiss_grace_timer > 0.0:
		_hiss_grace_timer = maxf(0.0, _hiss_grace_timer - delta)
	if _wow_cd > 0.0:
		_wow_cd = maxf(0.0, _wow_cd - delta)
	if _recent_collapse_timer > 0.0:
		_recent_collapse_timer = maxf(0.0, _recent_collapse_timer - delta)

	# 叛变与回归状态机推进
	if _betray_state == BetrayState.CHARGING:
		_betray_timer += delta
		_heat_level = move_toward(_heat_level, 1.0, delta * 2.2)
		if _betray_timer >= _betray_duration:
			_start_leap_out()
	elif _betray_state == BetrayState.LEAPING_OUT:
		_betray_timer += delta
		if _betray_timer >= _betray_duration:
			_betray_state = BetrayState.ABSENT
			_betray_timer = 0.0
			betrayal_landed.emit()
	elif _betray_state == BetrayState.RETURNING:
		_betray_timer += delta
		if _betray_timer >= _betray_duration:
			_betray_state = BetrayState.NONE
			_betray_timer = 0.0
			_heat_level = 0.0
			_heat_target = 0.0
			_humble_timer = 3.8
			_humble_elapsed = 0.0
			_pop_strength = 0.85
			_trans_timer = TRANS_SQUASH_DUR
			return_completed.emit()
	else:
		# 常规态：红温缓慢攀升或随应激次数变慢退散
		if _stress_timer > 0.0:
			_stress_elapsed += delta
			_stress_timer = maxf(0.0, _stress_timer - delta)
			_heat_level = move_toward(_heat_level, _heat_target, delta * 1.45)
		else:
			var floor_heat: float = 0.0 if _betrayed_once else minf(0.56, float(_stress_count) * Tuning.MAODIE_HEAT_FLOOR_PER_STRESS)
			var rates: Array[float] = Tuning.MAODIE_HEAT_DECAY_RATES
			var r_idx: int = clampi(maxi(_stress_count - 1, 0), 0, rates.size() - 1)
			var decay_spd: float = rates[r_idx] if not rates.is_empty() else 0.14
			_heat_level = move_toward(_heat_level, floor_heat, delta * decay_spd)

		if _humble_timer > 0.0:
			_humble_elapsed += delta
			_humble_timer = maxf(0.0, _humble_timer - delta)

		if _wow_timer > 0.0:
			_wow_elapsed += delta
			_wow_timer = maxf(0.0, _wow_timer - delta)

		if not _current.is_empty():
			_current["elapsed"] = float(_current["elapsed"]) + delta
			_current["remaining"] = maxf(0.0, float(_current["remaining"]) - delta)
			# 哈气动作帧正播（11fps，停在最后一帧 hiss_5）
			_hiss_frame_f = minf(float(HISS_FRAMES.size() - 1), _hiss_frame_f + delta * HISS_ANIM_FPS)
			if float(_current["remaining"]) <= 0.0:
				var finished_key: String = String(_current.get("dedupe_key", ""))
				var listened: bool = (not _alert_hurt_flag) and (_stress_timer <= 0.0) and (finished_key != "cicada")
				_current.clear()
				if not _queue.is_empty():
					var next_e: Dictionary = _queue.pop_front() as Dictionary
					_start_alert(next_e)
				elif listened and _wow_cd <= 0.0:
					# 玩家听劝了：提醒结束没受伤，触发惊喜/夸你！
					trigger_wow("哦？难道说……你听劝了？")
				else:
					# 提醒结束：倒放回平静 + 指人手缩回
					_hiss_reversing = true
					_retract_hand()
		elif _hiss_reversing:
			_hiss_frame_f = maxf(0.0, _hiss_frame_f - delta * HISS_ANIM_FPS)
			if _hiss_frame_f <= 0.01:
				_hiss_frame_f = 0.0
				_hiss_reversing = false
		elif _happy_timer > 0.0:
			_happy_timer = maxf(0.0, _happy_timer - delta)
		elif _stress_timer <= 0.0 and _wow_timer <= 0.0:
			if _tilt_timer > 0.0:
				_tilt_timer = maxf(0.0, _tilt_timer - delta)
			else:
				_tilt_wait -= delta
				if _tilt_wait <= 0.0:
					_tilt_timer = 0.95
					_tilt_dir = -_tilt_dir
					_tilt_wait = 3.2 + fmod(_t * 1.63, 2.4)

	_update_point_hand(delta)
	_sync_cat_sprite_nodes()
	_redraw_all()


func _update_point_hand(delta: float) -> void:
	if not _hand_active:
		return
	if _betray_state != BetrayState.NONE:
		_hand_active = false
		_hand_retracting = false
		return

	var origin: Vector2 = _get_mascot_screen_origin()
	if _hand_retracting:
		_hand_anim_t += delta
		var p: float = clampf(_hand_anim_t / HAND_RETRACT_DUR, 0.0, 1.0)
		var ease_in: float = p * p
		_hand_cur_pos = _hand_retract_start.lerp(origin, ease_in)
		if p >= 1.0:
			_hand_active = false
			_hand_retracting = false
		return

	_hand_anim_t += delta
	var vp_size: Vector2 = get_viewport_rect().size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		return

	var desired_pos: Vector2 = vp_size * 0.5
	var desired_angle: float = PI

	if _hand_has_screen_override:
		var sp: Vector2 = _hand_screen_override
		var from_dir: Vector2 = (origin - sp)
		var off_dir: Vector2 = from_dir.normalized() if from_dir.length_squared() > 1.0 else Vector2(1.0, 0.4).normalized()
		desired_pos = sp + off_dir * 66.0
		desired_pos.x = clampf(desired_pos.x, 76.0, vp_size.x - 76.0)
		desired_pos.y = clampf(desired_pos.y, 92.0, vp_size.y - 108.0)
		desired_angle = (sp - desired_pos).angle()
	else:
		var world_pt := Vector3.ZERO
		var valid_world: bool = false
		if is_instance_valid(_hand_target_node):
			world_pt = _hand_target_node.global_position + Vector3(0.0, 1.5, 0.0)
			valid_world = true
		elif _hand_has_world_pos:
			world_pt = _hand_target_world + Vector3(0.0, 1.5, 0.0)
			valid_world = true
		elif is_instance_valid(_player_ref):
			world_pt = _player_ref.global_position + Vector3(0.0, 1.2, 0.0)
			valid_world = true

		if valid_world and is_instance_valid(_camera_ref):
			var proj: Dictionary = _project_hand_target(world_pt, vp_size)
			desired_pos = proj["hand_pos"] as Vector2
			desired_angle = float(proj["angle"])
		else:
			desired_pos = Vector2(vp_size.x * 0.54, vp_size.y * 0.50)
			desired_angle = (Vector2(vp_size.x * 0.5, vp_size.y * 0.5) - desired_pos).angle()

	if _hand_anim_t <= HAND_POP_DUR:
		var pop_p: float = clampf(_hand_anim_t / HAND_POP_DUR, 0.0, 1.0)
		var fly_p: float = 1.0 - pow(1.0 - pop_p, 3.0)
		_hand_cur_pos = origin.lerp(desired_pos, fly_p)
		_hand_cur_angle = desired_angle
	else:
		_hand_cur_pos = _hand_cur_pos.lerp(desired_pos, clampf(delta * 12.0, 0.0, 1.0))
		_hand_cur_angle = lerp_angle(_hand_cur_angle, desired_angle, clampf(delta * 14.0, 0.0, 1.0))


func _project_hand_target(world_pt: Vector3, vp_size: Vector2) -> Dictionary:
	var is_behind: bool = _camera_ref.is_position_behind(world_pt)
	var sp: Vector2 = _camera_ref.unproject_position(world_pt)
	var pad_x: float = 82.0
	var pad_top: float = 96.0
	var pad_bot: float = 114.0
	var on_screen: bool = (not is_behind) \
		and sp.x >= pad_x and sp.x <= vp_size.x - pad_x \
		and sp.y >= pad_top and sp.y <= vp_size.y - pad_bot

	if on_screen:
		# 屏幕内：停在目标旁边，指尖指向目标中心（不挡住目标，也不落进右下气泡区）
		var origin: Vector2 = _get_mascot_screen_origin()
		var to_origin: Vector2 = origin - sp
		var side_dir: Vector2 = to_origin.normalized() if to_origin.length_squared() > 16.0 else Vector2(1.0, 0.35).normalized()
		var hand_p: Vector2 = sp + side_dir * 72.0
		# 若停靠点落入右下吉祥物/气泡区，则自动切换到目标左上方指向它，避免遮挡气泡文字
		if hand_p.x > vp_size.x - 460.0 and hand_p.y > vp_size.y - 205.0:
			hand_p = sp + Vector2(-72.0, -44.0)
		hand_p.x = clampf(hand_p.x, pad_x, vp_size.x - pad_x)
		hand_p.y = clampf(hand_p.y, pad_top, vp_size.y - pad_bot)
		var ang: float = (sp - hand_p).angle() if (sp - hand_p).length_squared() > 4.0 else side_dir.angle() + PI
		return {"hand_pos": hand_p, "angle": ang}

	# 屏幕外或在相机背后：贴着屏幕边缘指向目标方向
	var vp_center: Vector2 = vp_size * 0.5
	var dir := Vector2.ZERO
	if is_behind:
		var cam_local: Vector3 = _camera_ref.global_transform.affine_inverse() * world_pt
		dir = Vector2(cam_local.x, -cam_local.y)
		dir = dir.normalized() if dir.length_squared() > 0.0001 else Vector2.DOWN
	else:
		var delta_v: Vector2 = sp - vp_center
		dir = delta_v.normalized() if delta_v.length_squared() > 0.0001 else Vector2.DOWN

	var half_w: float = maxf(vp_size.x * 0.5 - pad_x, 32.0)
	var half_h_top: float = maxf(vp_center.y - pad_top, 32.0)
	var half_h_bot: float = maxf(vp_size.y - pad_bot - vp_center.y, 32.0)
	var half_h: float = half_h_top if dir.y < 0.0 else half_h_bot
	var tx: float = half_w / maxf(absf(dir.x), 0.0001)
	var ty: float = half_h / maxf(absf(dir.y), 0.0001)
	var edge_pos: Vector2 = vp_center + dir * minf(tx, ty)
	return {"hand_pos": edge_pos, "angle": dir.angle()}


func _start_leap_out() -> void:
	_betray_state = BetrayState.LEAPING_OUT
	_betray_timer = 0.0
	_betray_duration = Tuning.MAODIE_BETRAY_LEAP_SEC
	var vp_size: Vector2 = get_viewport_rect().size
	_leap_start_screen_pos = vp_size - (Vector2(PANEL_W, PANEL_H) - MASCOT_FOOT + Vector2(0.0, MASCOT_H * 0.5)) * scale
	_leap_target_screen_pos = Vector2(vp_size.x * 0.56, vp_size.y * 0.46)
	if _leap_target_provider.is_valid():
		var res: Variant = _leap_target_provider.call()
		if res is Vector2:
			_leap_target_screen_pos = res as Vector2
	SFX.play("bomb_jump_whoosh", 1.5)
	betrayal_leap_started.emit()


func _redraw_all() -> void:
	queue_redraw()
	if is_instance_valid(_fg_overlay):
		_fg_overlay.queue_redraw()
	if is_instance_valid(_leap_overlay):
		_leap_overlay.queue_redraw()


## 状态切换时的弹性过冲系数：先猛压扁 -> 再“啵”地弹高过冲 -> 弹簧回弹
func _eval_transition_squash() -> Vector2:
	if _trans_timer <= 0.0:
		return Vector2.ONE
	var u: float = clampf(1.0 - _trans_timer / TRANS_SQUASH_DUR, 0.0, 1.0)
	var sy: float = 1.0
	if u < 0.24:
		var a: float = u / 0.24
		sy = lerpf(1.0, 0.70, sin(a * PI * 0.5))
	elif u < 0.54:
		var b: float = (u - 0.24) / 0.30
		sy = lerpf(0.70, 1.28, 1.0 - pow(1.0 - b, 2.2))
	else:
		var c: float = (u - 0.54) / 0.46
		sy = 1.0 + 0.28 * exp(-5.2 * c) * cos(c * PI * 2.1)
	var sx: float = 1.0 / sqrt(maxf(sy, 0.45))
	return Vector2(sx, sy)


func _sync_cat_sprite_nodes() -> void:
	if _cat_rect == null or _cat_shadow == null:
		return
	var show_in_hud: bool = (_betray_state == BetrayState.NONE or _betray_state == BetrayState.CHARGING)
	_cat_rect.visible = show_in_hud
	_cat_shadow.visible = show_in_hud
	if not show_in_hud:
		return

	var charging: bool = _betray_state == BetrayState.CHARGING
	var stressed: bool = charging or (_stress_timer > 0.0)
	var hissing: bool = (not stressed) and (not _current.is_empty())
	var hiss_out: bool = (not stressed) and (not hissing) and _hiss_reversing
	var wow: bool = (not stressed) and (not hissing) and (not hiss_out) and (_wow_timer > 0.0)
	var happy: bool = (not stressed) and (not hissing) and (not hiss_out) and (not wow) and (_happy_timer > 0.0)

	var cur_vstate: int = VisualState.IDLE
	if charging:
		cur_vstate = VisualState.CHARGING
	elif stressed:
		cur_vstate = VisualState.STRESS
	elif hissing:
		cur_vstate = VisualState.HISS
	elif hiss_out:
		cur_vstate = VisualState.HISS_OUT
	elif wow:
		cur_vstate = VisualState.WOW
	elif happy:
		cur_vstate = VisualState.HAPPY

	# 状态切换时触发先压扁再“啵”弹高过冲（HISS_OUT 平滑回 IDLE 除外）
	if cur_vstate != _prev_visual_state:
		if not (_prev_visual_state == VisualState.HISS_OUT and cur_vstate == VisualState.IDLE) and not (_prev_visual_state == VisualState.HISS and cur_vstate == VisualState.HISS_OUT):
			_trans_timer = TRANS_SQUASH_DUR
		_prev_visual_state = cur_vstate

	# 选定当前贴图（按高度统一显示，绝不跳位置）
	var tex: Texture2D = TEX_IDLE
	if charging:
		tex = HISS_FRAMES[HISS_FRAMES.size() - 1]
	elif stressed:
		tex = TEX_STRESS
	elif hissing or hiss_out:
		var fi: int = clampi(int(floorf(_hiss_frame_f + 0.001)), 0, HISS_FRAMES.size() - 1)
		tex = HISS_FRAMES[fi]
	elif wow or _humble_timer > 0.0:
		tex = TEX_WOW
	else:
		tex = TEX_IDLE

	var aspect: float = float(tex.get_width()) / maxf(float(tex.get_height()), 1.0)
	# 统一按基准高度 MASCOT_H 显示（新版更宽的 mascot_stress 也严格按高度统一，底边钉住不跳）
	var draw_h: float = MASCOT_H * (1.16 if charging else 1.0)
	var draw_w: float = draw_h * aspect

	var foot: Vector2 = MASCOT_FOOT
	var rot: float = 0.0
	var sx: float = 1.0
	var sy: float = 1.0

	if charging:
		# 叛变前红温到顶：猛烈挤压膨胀 + 极限抖动准备跃出（底边锚定）
		var p_c: float = clampf(_betray_timer / maxf(_betray_duration, 0.01), 0.0, 1.0)
		var amp: float = lerpf(4.5, 10.5, p_c)
		var shake := Vector2(sin(_t * 88.0), cos(_t * 103.0) * 0.35) * amp
		foot = MASCOT_FOOT + Vector2(-4.0, 0.0) + shake
		rot = sin(_t * 72.0) * deg_to_rad(10.5)
		var crouch: float = sin(p_c * PI)
		sy = lerpf(1.06, 1.24, p_c) * (1.0 - 0.14 * crouch)
		sx = lerpf(1.06, 1.22, p_c) * (1.0 + 0.16 * crouch)
	elif stressed:
		# 应激态：剧烈不规则弹跳（起跳拉长、落地猛压扁、高频抖动歪斜）
		var wave1: float = absf(sin(_t * 13.8))
		var wave2: float = absf(sin(_t * 22.9 + 1.15))
		var bounce: float = clampf(wave1 * 0.68 + wave2 * 0.32, 0.0, 1.0)
		var jump_y: float = maxf(0.0, bounce - 0.22) * 34.0
		var shake := Vector2(sin(_t * 68.0) * (5.2 + 3.0 * _pop_strength), 0.0)
		foot = MASCOT_FOOT + Vector2(-2.0, -jump_y) + shake
		rot = sin(_t * 48.0) * deg_to_rad(8.5) + cos(_t * 31.0) * deg_to_rad(4.2)
		if jump_y < 2.5:
			# 砸地压扁
			sy = 0.76
			sx = 1.26
		else:
			# 弹起拉长
			var air_t: float = clampf(jump_y / 26.0, 0.0, 1.0)
			sy = lerpf(0.96, 1.24, air_t)
			sx = 1.0 / sqrt(sy)
	elif hissing:
		# 哈气态：快速抖 + 明显纵向拉长，底边贴住不漂
		var fast_vib: float = sin(_t * 32.0)
		var shake_x: float = sin(_t * 58.0) * (3.8 + 2.8 * _pop_strength)
		foot = MASCOT_FOOT + Vector2(-2.0 + shake_x, 0.0)
		rot = deg_to_rad(-3.2) + sin(_t * 26.0) * deg_to_rad(3.2)
		sy = 1.14 + 0.08 * fast_vib + 0.08 * _pop_strength
		sx = (1.0 / sqrt(maxf(sy, 0.6))) * (1.0 + 0.03 * cos(_t * 40.0))
	elif hiss_out:
		# 哈气倒放回平静：平缓收缩回 1.0，底边贴住
		var p_out: float = clampf(_hiss_frame_f / float(HISS_FRAMES.size() - 1), 0.0, 1.0)
		sy = lerpf(1.0, 1.10, p_out)
		sx = 1.0 / sqrt(sy)
		rot = deg_to_rad(-2.0) * p_out
	elif wow:
		# 惊喜/夸你：预压扁 -> 向上弹起拉长 -> 落地压扁 -> 弹簧余震
		var e: float = _wow_elapsed
		var jump_y: float = 0.0
		if e < 0.11:
			var a: float = e / 0.11
			sy = lerpf(1.0, 0.74, sin(a * PI * 0.5))
			sx = 1.0 / sqrt(sy)
		elif e < 0.44:
			var b: float = (e - 0.11) / 0.33
			jump_y = sin(b * PI) * 38.0
			sy = 1.0 + 0.24 * sin(b * PI)
			sx = 1.0 / sqrt(sy)
			rot = deg_to_rad(-7.0) * sin(b * PI)
		elif e < 0.68:
			var c: float = (e - 0.44) / 0.24
			# 落地压扁后回弹
			sy = 1.0 - 0.26 * sin((1.0 - c) * PI) * (1.0 - c * 0.3)
			if c < 0.45:
				sy = lerpf(1.0, 0.72, sin((c / 0.45) * PI * 0.5))
			else:
				var c2: float = (c - 0.45) / 0.55
				sy = lerpf(0.72, 1.08, 1.0 - pow(1.0 - c2, 2.0))
			sx = 1.0 / sqrt(maxf(sy, 0.5))
			rot = deg_to_rad(4.0) * sin(c * PI)
		else:
			var d: float = e - 0.68
			sy = 1.0 + 0.10 * exp(-3.2 * d) * cos(d * 18.0)
			sx = 1.0 / sqrt(maxf(sy, 0.5))
			rot = sin(d * 10.0) * deg_to_rad(4.5) * exp(-1.6 * d)
		foot = MASCOT_FOOT + Vector2(0.0, -jump_y)
	elif happy:
		# 强拆欢呼：活泼弹性跳动 + 压扁拉长
		var phase_h: float = fmod(_t * 2.4, 1.0)
		var hop_y: float = sin(phase_h * PI) * 16.0 if phase_h < 0.72 else 0.0
		if hop_y > 1.0:
			sy = 1.14
		else:
			sy = 0.84
		sx = 1.0 / sqrt(sy)
		foot = MASCOT_FOOT + Vector2(0.0, -hop_y)
		rot = sin(_t * 10.0) * deg_to_rad(7.5)
	else:
		# 待机：以底边为轴，有节奏上下压扁—拉长（纵向 ±10-12%、横向反向补偿，周期 1.28s，偶尔多弹一下），保持底边贴住不漂
		var period: float = 1.28
		var cyc_i: int = int(floorf(_t / period))
		var ph: float = fmod(_t, period) / period
		var base_sy: float = 1.0
		if ph < 0.36:
			# 压扁蓄力（到 0.89）
			var u1: float = ph / 0.36
			base_sy = lerpf(1.0, 0.89, sin(u1 * PI * 0.5))
		elif ph < 0.68:
			# 弹性拉长（到 1.115）
			var u2: float = (ph - 0.36) / 0.32
			base_sy = lerpf(0.89, 1.115, sin(u2 * PI * 0.5))
		else:
			# 弹簧回弹稳定回 1.0
			var u3: float = (ph - 0.68) / 0.32
			base_sy = 1.0 + 0.115 * exp(-4.8 * u3) * cos(u3 * PI * 1.85)

		# 每隔 3 个周期偶尔多弹一下（俏皮小双弹）
		if cyc_i % 3 == 2 and ph >= 0.60 and ph <= 0.96:
			var db: float = (ph - 0.60) / 0.36
			base_sy += sin(db * TAU) * 0.095

		sy = base_sy
		sx = 1.0 / sqrt(maxf(sy, 0.5))

		var tilt_amt: float = 0.0
		if _tilt_timer > 0.0:
			var tp: float = 1.0 - _tilt_timer / 0.95
			tilt_amt = sin(tp * PI) * deg_to_rad(9.5) * _tilt_dir
		rot = tilt_amt + sin(_t * 2.4) * deg_to_rad(2.2)

	# 叠加状态切换时的“先猛压扁再啵弹高过冲”弹性缩放
	var trans_s: Vector2 = _eval_transition_squash()
	sx = clampf(sx * trans_s.x, 0.62, 1.48)
	sy = clampf(sy * trans_s.y, 0.62, 1.48)

	_last_cat_center = foot + Vector2(0.0, -draw_h * sy * 0.5)
	_last_cat_h = draw_h
	_last_stressed = stressed
	_last_hissing = hissing
	_last_charging = charging
	_last_wow = wow

	var sz := Vector2(draw_w, draw_h)
	var piv := Vector2(draw_w * 0.5, draw_h) # 严格以底边中点为轴！
	var pos: Vector2 = foot - piv

	_cat_shadow.texture = tex
	_cat_shadow.size = sz
	_cat_shadow.pivot_offset = piv
	_cat_shadow.position = pos + Vector2(4.0, 4.0)
	_cat_shadow.rotation = rot
	_cat_shadow.scale = Vector2(sx, sy)

	_cat_rect.texture = tex
	_cat_rect.size = sz
	_cat_rect.pivot_offset = piv
	_cat_rect.position = pos
	_cat_rect.rotation = rot
	_cat_rect.scale = Vector2(sx, sy)

	if _cat_heat_mat != null:
		_cat_heat_mat.set_shader_parameter("heat_level", clampf(_heat_level, 0.0, 1.0))
		_cat_heat_mat.set_shader_parameter("time_sec", _t)


func _draw() -> void:
	# 底层：出走空纸板，或猫身背后的红温脉冲光晕与底层炸毛放射线
	if _betray_state == BetrayState.LEAPING_OUT or _betray_state == BetrayState.ABSENT or _betray_state == BetrayState.RETURNING:
		_draw_absent_cardboard()
		return

	if _last_stressed or _last_hissing or _heat_level > 0.25:
		var aura_r: float = _last_cat_h * (0.64 if _last_charging else (0.56 if _last_stressed else 0.48))
		var base_a: float = 0.42 if _last_charging else (0.30 if _last_stressed else (0.20 if _last_hissing else _heat_level * 0.26))
		var aura_a: float = base_a + 0.12 * (0.5 + 0.5 * sin(_t * 18.0))
		draw_circle(_last_cat_center, aura_r, Color(P5Theme.RED.r, P5Theme.RED.g, P5Theme.RED.b, aura_a))
	elif _last_wow:
		var wow_a: float = 0.26 + 0.10 * (0.5 + 0.5 * sin(_t * 14.0))
		draw_circle(_last_cat_center, _last_cat_h * 0.54, Color(1.0, 0.82, 0.22, wow_a))

	if _last_stressed:
		_draw_stress_frizz_back(self, _last_cat_center, _last_cat_h * (0.58 if _last_charging else 0.54))


func _draw_foreground(ci: CanvasItem) -> void:
	if _betray_state == BetrayState.LEAPING_OUT or _betray_state == BetrayState.ABSENT or _betray_state == BetrayState.RETURNING:
		return

	# 1. 头顶红温蒸汽/热气曲线（红温越浓越密越长）
	if _heat_level > 0.14:
		_draw_heat_steam_lines(ci, _last_cat_center, _last_cat_h * 0.52, _heat_level)

	# 2. 前景炸毛线 / 哈气爆发线 / 惊喜小闪星
	if _last_stressed:
		_draw_stress_frizz_front(ci, _last_cat_center, _last_cat_h * 0.52)
	elif _last_hissing:
		_draw_hiss_sparks(ci, _last_cat_center, _last_cat_h * 0.50)
	elif _last_wow:
		_draw_wow_sparkles(ci, _last_cat_center, _last_cat_h * 0.52)

	# 3. 气泡层（确保压在猫贴纸与热气之上）
	if _betray_state == BetrayState.CHARGING:
		var pop_p: float = clampf(_betray_timer / 0.14, 0.0, 1.0)
		var sc: float = _pop_curve(pop_p) * 1.12
		_draw_speech_bubble_layout(ci, "💢 红温爆表！", "哈！！！！", pop_p, 1.0, sc, true, true)
	elif _stress_timer > 0.0:
		_draw_stress_bubble(ci)
	elif not _current.is_empty():
		_draw_hiss_bubble(ci)
	elif _wow_timer > 0.0:
		_draw_wow_bubble(ci)
	elif _humble_timer > 0.0:
		_draw_humble_bubble(ci)


func _draw_fullscreen_overlay(ci: CanvasItem) -> void:
	if _hand_active and _betray_state == BetrayState.NONE:
		_draw_point_hand(ci)
	_draw_leap_overlay(ci)


func _draw_point_hand(ci: CanvasItem) -> void:
	var sc: float = 1.0
	if _hand_retracting:
		var p: float = clampf(_hand_anim_t / HAND_RETRACT_DUR, 0.0, 1.0)
		sc = lerpf(1.0, 0.08, p * p)
	elif _hand_anim_t < HAND_POP_DUR:
		var p: float = clampf(_hand_anim_t / HAND_POP_DUR, 0.0, 1.0)
		sc = _pop_curve(p)
	if sc <= 0.04:
		return

	# 轻微前后戳动（沿手指指向方向往复戳）
	var poke_amp: float = 0.0 if _hand_retracting else (9.5 * minf(1.0, _hand_anim_t / 0.18))
	var poke_offset: float = sin(_t * 15.0) * poke_amp
	var fwd := Vector2(cos(_hand_cur_angle), sin(_hand_cur_angle))
	var draw_pos: Vector2 = _hand_cur_pos + fwd * poke_offset

	var hand_w: float = 82.0
	var hand_h: float = hand_w * (float(TEX_POINT_HAND.get_height()) / maxf(float(TEX_POINT_HAND.get_width()), 1.0))
	# 当指向左半圆时垂直翻转本地 Y，保持大拇指始终朝上自然美观
	var flip_y: float = -1.0 if (cos(_hand_cur_angle) < 0.0) else 1.0
	var dst := Rect2(Vector2(-hand_w * 0.5, -hand_h * 0.5), Vector2(hand_w, hand_h))

	# 柔和黑影 + 贴纸本体
	ci.draw_set_transform(draw_pos + Vector2(4.0, 5.0), _hand_cur_angle, Vector2(sc, sc * flip_y))
	ci.draw_texture_rect(TEX_POINT_HAND, dst, false, Color(0.04, 0.02, 0.04, 0.45))
	ci.draw_set_transform(draw_pos, _hand_cur_angle, Vector2(sc, sc * flip_y))
	ci.draw_texture_rect(TEX_POINT_HAND, dst, false, Color.WHITE)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_absent_cardboard() -> void:
	# 右下角“出走中”空纸板（P5 剪纸风虚线轮廓牌）
	var card_rect := Rect2(MASCOT_FOOT.x - 54.0, MASCOT_FOOT.y - 114.0, 108.0, 108.0)
	var center: Vector2 = card_rect.get_center()
	draw_set_transform(center, deg_to_rad(3.5), Vector2.ONE)
	var local_r := Rect2(-card_rect.size * 0.5, card_rect.size)
	P5Theme.draw_box(self, local_r, Color(0.84, 0.77, 0.62, 0.90), 6.0, P5Theme.BLACK, 3.0, Color(0.05, 0.04, 0.05, 0.55), Vector2(4.0, 4.0))
	var head_c := Vector2(0.0, -4.0)
	draw_arc(head_c, 26.0, 0.0, TAU, 20, Color(0.30, 0.25, 0.20, 0.55), 2.4)
	draw_polyline(PackedVector2Array([Vector2(-22.0, -18.0), Vector2(-24.0, -34.0), Vector2(-10.0, -26.0)]), Color(0.30, 0.25, 0.20, 0.55), 2.4)
	draw_polyline(PackedVector2Array([Vector2(22.0, -18.0), Vector2(24.0, -34.0), Vector2(10.0, -26.0)]), Color(0.30, 0.25, 0.20, 0.55), 2.4)
	if _font != null:
		draw_set_transform(center + Vector2(0.0, 14.0), deg_to_rad(-7.5), Vector2.ONE)
		P5Theme.draw_box(self, Rect2(-44.0, -13.0, 88.0, 26.0), P5Theme.RED, 5.0, P5Theme.BLACK, 2.4, P5Theme.CREAM, Vector2(2.5, 2.5))
		var txt: String = "出走中"
		var tsz: Vector2 = _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16)
		draw_string_outline(_font, Vector2(-tsz.x * 0.5, 6.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16, 4, P5Theme.BLACK)
		draw_string(_font, Vector2(-tsz.x * 0.5, 6.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16, P5Theme.WHITE)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_leap_overlay(ci: CanvasItem) -> void:
	if _betray_state != BetrayState.LEAPING_OUT and _betray_state != BetrayState.RETURNING:
		return
	var p: float = clampf(_betray_timer / maxf(_betray_duration, 0.01), 0.0, 1.0)
	var arc_h: float = 220.0 if _betray_state == BetrayState.LEAPING_OUT else 190.0
	var pos: Vector2 = _leap_start_screen_pos.lerp(_leap_target_screen_pos, p)
	pos.y -= sin(p * PI) * arc_h

	var tex: Texture2D = TEX_HISS if _betray_state == BetrayState.LEAPING_OUT else TEX_WOW
	var aspect: float = float(tex.get_width()) / maxf(float(tex.get_height()), 1.0)
	var sc: float = lerpf(1.15, 2.15, p) if _betray_state == BetrayState.LEAPING_OUT else lerpf(1.75, 1.0, p)
	var h: float = MASCOT_H * sc
	var w: float = h * aspect
	var rot: float = lerpf(deg_to_rad(-18.0), deg_to_rad(-385.0), p) if _betray_state == BetrayState.LEAPING_OUT else lerpf(deg_to_rad(360.0), 0.0, p)

	if _betray_state == BetrayState.LEAPING_OUT:
		for ti: int in range(3):
			var tp: float = maxf(0.0, p - float(ti + 1) * 0.06)
			var tpos: Vector2 = _leap_start_screen_pos.lerp(_leap_target_screen_pos, tp)
			tpos.y -= sin(tp * PI) * arc_h
			var ta: float = (0.34 - float(ti) * 0.09)
			ci.draw_circle(tpos, h * (0.32 - float(ti) * 0.05), Color(P5Theme.RED.r, P5Theme.RED.g, P5Theme.RED.b, ta))

	ci.draw_set_transform(pos, rot, Vector2.ONE)
	var dst := Rect2(Vector2(-w * 0.5, -h * 0.5), Vector2(w, h))
	ci.draw_texture_rect(tex, Rect2(dst.position + Vector2(6.0, 6.0), dst.size), false, Color(0.04, 0.02, 0.04, 0.55))
	var tint: Color = Color(1.0, 0.58, 0.54, 1.0) if _betray_state == BetrayState.LEAPING_OUT else Color.WHITE
	ci.draw_texture_rect(tex, dst, false, tint)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 头顶红温蒸汽/热气曲线
func _draw_heat_steam_lines(ci: CanvasItem, center: Vector2, rad: float, heat: float) -> void:
	var count: int = 2 if heat < 0.45 else (4 if heat < 0.80 else 6)
	var base_y: float = center.y - rad * 1.02
	for i: int in range(count):
		var frac: float = (float(i) + 0.5) / float(count) - 0.5
		var bx: float = center.x + frac * rad * 1.55
		var speed: float = 1.6 + heat * 1.8 + float(i % 2) * 0.35
		var phase: float = fmod(_t * speed + float(i) * 0.27, 1.0)
		var rise: float = phase * (24.0 + heat * 26.0)
		var seg_h: float = 16.0 + heat * 18.0
		var alpha: float = sin(phase * PI) * clampf(heat * 1.25, 0.25, 0.96)
		if alpha <= 0.04:
			continue
		var pts := PackedVector2Array()
		for k: int in range(6):
			var u: float = float(k) / 5.0
			var sx: float = bx + sin(u * TAU * 1.15 + _t * 9.0 + float(i) * 1.9) * (3.5 + heat * 2.5)
			var sy: float = base_y - rise - u * seg_h
			pts.append(Vector2(sx, sy))
		var line_col: Color = P5Theme.WHITE.lerp(P5Theme.RED, clampf(heat * 0.85, 0.2, 0.9))
		ci.draw_polyline(pts, Color(P5Theme.BLACK.r, P5Theme.BLACK.g, P5Theme.BLACK.b, alpha * 0.88), 5.0, true)
		ci.draw_polyline(pts, Color(line_col.r, line_col.g, line_col.b, alpha), 2.4, true)


## 惊喜态头顶金色四角小闪星
func _draw_wow_sparkles(ci: CanvasItem, center: Vector2, rad: float) -> void:
	var specs: Array = [
		[Vector2(-rad * 0.95, -rad * 0.88), 9.0, 0.0],
		[Vector2(rad * 0.92, -rad * 0.96), 11.0, 1.4],
		[Vector2(0.0, -rad * 1.22), 8.0, 2.7],
	]
	for sp_v: Variant in specs:
		var sp: Array = sp_v as Array
		var base_p: Vector2 = center + (sp[0] as Vector2)
		var r: float = float(sp[1]) * (0.78 + 0.30 * sin(_t * 11.0 + float(sp[2])))
		var p: Vector2 = base_p + Vector2(0.0, sin(_t * 7.0 + float(sp[2])) * 4.0)
		var poly := PackedVector2Array([
			Vector2(0.0, -r),
			Vector2(r * 0.28, -r * 0.28),
			Vector2(r, 0.0),
			Vector2(r * 0.28, r * 0.28),
			Vector2(0.0, r),
			Vector2(-r * 0.28, r * 0.28),
			Vector2(-r, 0.0),
			Vector2(-r * 0.28, -r * 0.28),
		])
		ci.draw_set_transform(p, sin(_t * 4.0 + float(sp[2])) * 0.25, Vector2.ONE)
		ci.draw_colored_polygon(NewsTvHud._expand_poly(poly, 2.2), P5Theme.BLACK)
		ci.draw_colored_polygon(poly, Color(1.0, 0.86, 0.24))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 应激态底层黑红炸毛锯齿放射线
func _draw_stress_frizz_back(ci: CanvasItem, center: Vector2, rad: float) -> void:
	var tick: int = int(floorf(_t * 18.0))
	for i: int in range(13):
		var base_ang: float = deg_to_rad(-200.0 + float(i) * 18.5)
		var jitter_a: float = sin(float(tick) * 1.7 + float(i) * 3.1) * 0.14
		var ang: float = base_ang + jitter_a
		var dir := Vector2(cos(ang), sin(ang))
		var perp := Vector2(-dir.y, dir.x)
		var r0: float = rad * 0.88
		var r1: float = rad * (1.36 + 0.18 * sin(float(tick) * 2.3 + float(i) * 4.7))
		var p0: Vector2 = center + dir * r0
		var p1: Vector2 = center + dir * lerpf(r0, r1, 0.36) + perp * (6.0 if (i % 2 == 0) else -6.0)
		var p2: Vector2 = center + dir * lerpf(r0, r1, 0.70) + perp * (-5.5 if (i % 2 == 0) else 5.5)
		var p3: Vector2 = center + dir * r1
		var pts := PackedVector2Array([p0, p1, p2, p3])
		ci.draw_polyline(pts, P5Theme.BLACK, 5.2, true)
		ci.draw_polyline(pts, P5Theme.RED if (i % 2 == 0) else P5Theme.CREAM, 2.5, true)


## 应激态前景黑红炸毛乱团（环绕头顶外侧，不遮挡猫脸）+ 飞溅漫画汗滴
func _draw_stress_frizz_front(ci: CanvasItem, center: Vector2, rad: float) -> void:
	var wobble: float = sin(_t * 36.0) * 2.0
	for side_i: int in range(2):
		var sign_x: float = -1.0 if side_i == 0 else 1.0
		var scribble_c: Vector2 = center + Vector2(sign_x * (rad * 0.96), -rad * 1.10 + wobble * sign_x)
		var pts := PackedVector2Array()
		for k: int in range(8):
			var a: float = float(k) * 1.48 + _t * 6.0 * sign_x
			var rr: float = 5.0 + float(k % 3) * 4.5
			pts.append(scribble_c + Vector2(cos(a) * rr, sin(a) * rr * 0.80))
		ci.draw_polyline(pts, P5Theme.BLACK, 4.6, true)
		ci.draw_polyline(pts, P5Theme.RED, 2.2, true)

	var drop_specs: Array = [
		[Vector2(-rad * 1.12, -rad * 0.34), deg_to_rad(-152.0), 0.0],
		[Vector2(-rad * 1.04, -rad * 0.76), deg_to_rad(-130.0), 0.35],
		[Vector2(rad * 1.06, -rad * 0.66), deg_to_rad(-44.0), 0.68],
	]
	for spec_v: Variant in drop_specs:
		var spec: Array = spec_v as Array
		var base_p: Vector2 = center + (spec[0] as Vector2)
		var ang: float = float(spec[1])
		var phase: float = fmod(_t * 2.4 + float(spec[2]), 1.0)
		var fly := Vector2(cos(ang), sin(ang)) * (phase * 8.0)
		var d_sc: float = lerpf(1.22, 0.86, phase)
		_draw_sweat_drop(ci, base_p + fly, ang, d_sc)


func _draw_sweat_drop(ci: CanvasItem, pos: Vector2, dir_ang: float, sc: float) -> void:
	var poly := PackedVector2Array([
		Vector2(-9.5, 0.0),
		Vector2(2.5, -5.2),
		Vector2(7.5, -2.6),
		Vector2(8.5, 0.0),
		Vector2(7.5, 2.6),
		Vector2(2.5, 5.2),
	])
	ci.draw_set_transform(pos, dir_ang, Vector2(sc, sc))
	ci.draw_colored_polygon(NewsTvHud._expand_poly(poly, 2.2), P5Theme.BLACK)
	ci.draw_colored_polygon(poly, P5Theme.WHITE)
	ci.draw_circle(Vector2(3.5, -1.2), 1.4, P5Theme.CREAM)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_hiss_sparks(ci: CanvasItem, center: Vector2, rad: float) -> void:
	var pulse: float = 0.5 + 0.5 * sin(_t * 20.0)
	var rays: Array = [
		[deg_to_rad(-145.0), rad * 0.92, rad * (1.24 + 0.10 * pulse)],
		[deg_to_rad(-118.0), rad * 0.96, rad * (1.30 + 0.10 * pulse)],
		[deg_to_rad(-55.0), rad * 0.92, rad * (1.22 + 0.10 * pulse)],
	]
	for r_v: Variant in rays:
		var r: Array = r_v as Array
		var ang: float = float(r[0])
		var d := Vector2(cos(ang), sin(ang))
		var p0: Vector2 = center + d * float(r[1])
		var p1: Vector2 = center + d * float(r[2])
		ci.draw_line(p0, p1, P5Theme.BLACK, 5.5)
		ci.draw_line(p0, p1, P5Theme.RED, 2.6)


func _draw_stress_bubble(ci: CanvasItem) -> void:
	var rem: float = _stress_timer
	var retract_dur: float = 0.18
	var pop_p: float = clampf(_stress_elapsed / 0.14, 0.0, 1.0)
	var ret_p: float = clampf(rem / retract_dur, 0.0, 1.0) if rem < retract_dur else 1.0
	if ret_p <= 0.01:
		return
	var sc: float = _pop_curve(pop_p) * ret_p
	var tag: String = "⚡ 应激红温 %d/%d" % [_stress_count, Tuning.MAODIE_STRESS_TRIGGER_COUNT] if count_stress else "⚡ 应激红温"
	_draw_speech_bubble_layout(ci, tag, _stress_text, pop_p, ret_p, sc, true, true)


func _draw_hiss_bubble(ci: CanvasItem) -> void:
	var elapsed: float = float(_current["elapsed"])
	var rem: float = float(_current["remaining"])
	var retract_dur: float = 0.20
	var pop_p: float = clampf(elapsed / 0.16, 0.0, 1.0)
	var ret_p: float = clampf(rem / retract_dur, 0.0, 1.0) if rem < retract_dur else 1.0
	if ret_p <= 0.01:
		return
	var sc: float = _pop_curve(pop_p) * ret_p
	var tag_txt: String = String(_current.get("tag", "⚠ 紧急提醒"))
	if bool(_current.get("show_countdown", false)):
		tag_txt = "%s  %.1fs" % [tag_txt, rem]
	var body_txt: String = String(_current.get("text", ""))
	var is_urgent: bool = int(_current.get("priority", 1)) >= 2
	_draw_speech_bubble_layout(ci, tag_txt, body_txt, pop_p, ret_p, sc, is_urgent, false)


func _draw_wow_bubble(ci: CanvasItem) -> void:
	var rem: float = _wow_timer
	var retract_dur: float = 0.20
	var pop_p: float = clampf(_wow_elapsed / 0.16, 0.0, 1.0)
	var ret_p: float = clampf(rem / retract_dur, 0.0, 1.0) if rem < retract_dur else 1.0
	if ret_p <= 0.01:
		return
	var sc: float = _pop_curve(pop_p) * ret_p
	_draw_speech_bubble_layout(ci, "✨ 听劝了？", _wow_text, pop_p, ret_p, sc, false, false, true)


func _draw_humble_bubble(ci: CanvasItem) -> void:
	var rem: float = _humble_timer
	var retract_dur: float = 0.25
	var pop_p: float = clampf(_humble_elapsed / 0.18, 0.0, 1.0)
	var ret_p: float = clampf(rem / retract_dur, 0.0, 1.0) if rem < retract_dur else 1.0
	if ret_p <= 0.01:
		return
	var sc: float = _pop_curve(pop_p) * ret_p
	_draw_speech_bubble_layout(ci, "耄耋（服了）", "……哈。", pop_p, ret_p, sc, false, false)


func _draw_speech_bubble_layout(ci: CanvasItem, tag_txt: String, body_txt: String, pop_p: float, ret_p: float, sc: float, is_urgent: bool, is_stress: bool, is_wow: bool = false) -> void:
	if _font == null:
		return
	var lines: Array[String] = _wrap_text(body_txt, 14)
	var fs_body: int = 22 if body_txt == "哈！！！！" else (18 if (is_stress and lines.size() == 1) else (17 if lines.size() == 1 else 15))
	var max_line_w: float = 0.0
	for ln: String in lines:
		max_line_w = maxf(max_line_w, _font.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs_body).x)

	var bw: float = clampf(max_line_w + 34.0, 168.0, 316.0)
	var bh: float = 42.0 if lines.size() == 1 else 56.0
	var right_x: float = 320.0
	var bx: float = maxf(10.0, right_x - bw)
	var by: float = 82.0 if lines.size() == 1 else 70.0
	if get_tree().has_group(&"nailong_pet"): # 生肖奶坐在旁边，气泡抬到它头顶上面
		by -= 86.0
	var rect := Rect2(bx, by, bw, bh)

	var move_p: float = 1.0 - pow(1.0 - pop_p, 3.0)
	var target_c: Vector2 = rect.get_center()
	var center: Vector2 = MOUTH_ANCHOR.lerp(target_c, move_p * ret_p)
	var wob: Vector2 = Vector2(sin(_t * 48.0), cos(_t * 54.0)) * 2.2 if is_stress else Vector2(0.0, sin(_t * 8.0) * 1.6)
	var rot: float = deg_to_rad(-2.6 if is_stress else -2.0) + sin(_t * (16.0 if is_stress else 6.0)) * deg_to_rad(1.2 if is_stress else 0.8)

	_draw_jagged_bubble(ci, center + wob, rect.size, rot, sc, lines, fs_body, is_urgent, is_stress, is_wow)

	var fs_tag: int = 13
	var t_sz: Vector2 = _font.get_string_size(tag_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs_tag)
	var tw: float = clampf(t_sz.x + 24.0, 108.0, 210.0)
	var th: float = 25.0
	var tag_c: Vector2 = center + wob + Vector2((-bw * 0.5 + tw * 0.5 + 8.0) * sc, (-bh * 0.5 - 7.0) * sc)
	_draw_tag_strip(ci, tag_c, Vector2(tw, th), deg_to_rad(-4.0), sc, tag_txt, fs_tag, is_urgent or is_stress, is_wow)


static func _pop_curve(pop_p: float) -> float:
	if pop_p >= 1.0:
		return 1.0
	if pop_p <= 0.62:
		return lerpf(0.12, 1.18, pop_p / 0.62)
	return lerpf(1.18, 1.0, (pop_p - 0.62) / 0.38)


func _draw_jagged_bubble(ci: CanvasItem, center: Vector2, sz: Vector2, rot: float, sc: float, lines: Array[String], fs: int, urgent: bool, is_stress: bool, is_wow: bool = false) -> void:
	var hw: float = sz.x * 0.5
	var hh: float = sz.y * 0.5
	var skew: float = 7.5
	var bg: Color = P5Theme.BLACK if is_stress else (Color(1.0, 0.97, 0.86) if is_wow else (P5Theme.CREAM.lerp(P5Theme.WHITE, 0.55) if urgent else P5Theme.WHITE))
	var fg: Color = P5Theme.WHITE if is_stress else P5Theme.INK
	var edge: Color = P5Theme.CREAM if is_stress else P5Theme.BLACK
	var shadow: Color = P5Theme.RED if (urgent or is_stress) else (Color(0.95, 0.68, 0.12) if is_wow else P5Theme.BLACK)

	ci.draw_set_transform(center, rot, Vector2(sc, sc))
	var poly := PackedVector2Array([
		Vector2(-hw + skew, -hh - 1.5),
		Vector2(-hw * 0.22, -hh + 1.8),
		Vector2(hw - 2.0, -hh - 2.0),
		Vector2(hw - skew + 2.0, hh + 1.5),
		Vector2(hw * 0.18, hh - 1.5),
		Vector2(-hw, hh + 2.0),
	])
	var tail := PackedVector2Array([
		Vector2(hw - 6.0, 2.0),
		Vector2(hw + 30.0, 28.0),
		Vector2(hw - 14.0, 17.0),
	])
	ci.draw_colored_polygon(NewsTvHud._offset_poly(tail, Vector2(4.0, 4.5)), shadow)
	ci.draw_colored_polygon(NewsTvHud._expand_poly(tail, 2.8), edge)

	ci.draw_colored_polygon(NewsTvHud._offset_poly(poly, Vector2(4.5, 5.0)), shadow)
	ci.draw_colored_polygon(NewsTvHud._expand_poly(poly, 3.2), edge)
	ci.draw_colored_polygon(poly, bg)

	var tail_in := PackedVector2Array([
		Vector2(hw - 7.0, 4.0),
		Vector2(hw + 25.0, 25.0),
		Vector2(hw - 13.0, 15.0),
	])
	ci.draw_colored_polygon(tail_in, bg)

	var avail_w: float = sz.x - 24.0
	var line_h: float = float(fs) + 5.0
	var start_y: float = -float(lines.size() - 1) * line_h * 0.5 + float(fs) * 0.35
	for i: int in range(lines.size()):
		var ln: String = lines[i]
		var lsz: Vector2 = _font.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs)
		var tk: float = minf(1.0, avail_w / maxf(lsz.x, 1.0))
		var ly: float = start_y + float(i) * line_h
		if tk < 0.999:
			ci.draw_set_transform(center, rot, Vector2(sc * tk, sc * tk))
			if is_stress:
				ci.draw_string_outline(_font, Vector2(-lsz.x * 0.5, ly / tk), ln, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, 4, P5Theme.RED)
			ci.draw_string(_font, Vector2(-lsz.x * 0.5, ly / tk), ln, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, fg)
			ci.draw_set_transform(center, rot, Vector2(sc, sc))
		else:
			if is_stress:
				ci.draw_string_outline(_font, Vector2(-lsz.x * 0.5, ly), ln, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, 4, P5Theme.RED)
			ci.draw_string(_font, Vector2(-lsz.x * 0.5, ly), ln, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, fg)

	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_tag_strip(ci: CanvasItem, center: Vector2, sz: Vector2, rot: float, sc: float, txt: String, fs: int, urgent: bool, is_wow: bool = false) -> void:
	var hw: float = sz.x * 0.5
	var hh: float = sz.y * 0.5
	var pulse: float = 0.5 + 0.5 * sin(_t * 16.0)
	var bg: Color = Color(0.95, 0.65, 0.12) if is_wow else (P5Theme.RED.lerp(Color(1.0, 0.22, 0.18), pulse * 0.35) if urgent else P5Theme.BLACK)
	var poly := PackedVector2Array([
		Vector2(-hw + 5.0, -hh),
		Vector2(hw, -hh - 1.0),
		Vector2(hw - 5.0, hh),
		Vector2(-hw, hh + 1.0),
	])
	ci.draw_set_transform(center, rot, Vector2(sc, sc))
	ci.draw_colored_polygon(NewsTvHud._offset_poly(poly, Vector2(3.0, 3.0)), P5Theme.CREAM)
	ci.draw_colored_polygon(NewsTvHud._expand_poly(poly, 2.4), P5Theme.BLACK)
	ci.draw_colored_polygon(poly, bg)
	var tsz: Vector2 = _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs)
	var pos := Vector2(-tsz.x * 0.5, float(fs) * 0.35)
	ci.draw_string_outline(_font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, 4, P5Theme.BLACK)
	ci.draw_string(_font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, P5Theme.WHITE)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _wrap_text(txt: String, limit: int) -> Array[String]:
	var out: Array[String] = []
	if txt.length() <= limit:
		out.append(txt)
		return out
	var cut: int = -1
	for sep: String in ["！", "，", "。", "：", "…", " "]:
		var pos: int = txt.rfind(sep, limit)
		if pos >= 4:
			cut = pos + 1
			break
	if cut < 0:
		cut = limit
	out.append(txt.substr(0, cut).strip_edges())
	var rest: String = txt.substr(cut).strip_edges()
	if not rest.is_empty():
		out.append(rest if rest.length() <= limit + 2 else (rest.substr(0, limit + 1) + "…"))
	return out
