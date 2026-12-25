extends Node

# 3D 打击感中枢（Autoload: FX）
# 沿用旧版规则：顿帧、慢镜头、trauma 镜头震动、方向性镜头推力、连击与金币计分、3D 碎块/残骸/粒子/跳字生成

signal coins_changed(total_coins: int)
signal combo_changed(combo: int)
signal item_hit(world_pos: Vector3)
signal item_broken(world_pos: Vector3, is_big: bool)
signal explosion_occurred(world_pos: Vector3, radius: float, is_car_blast: bool)
signal police_blasted(police: Node3D, origin: Vector3)

const _DEBRIS_SCRIPT_PATH: String = "res://fx/debris.gd"
const _POPUP_SCRIPT_PATH: String = "res://fx/popup_text.gd"
const _FOOD_SCRIPT_PATH: String = "res://breakables/food_item.gd"
const _BOMB_PICKUP_SCRIPT_PATH: String = "res://bombs/bomb_pickup.gd"
const _CARD_SHARD_SCRIPT_PATH: String = "res://cards/card_shard.gd"
const _PICKUP_ITEM_SCRIPT_PATH: String = "res://items/pickup_item.gd"

var _debris_script: GDScript = null
var _popup_script: GDScript = null
var _food_script: GDScript = null
var _bomb_pickup_script: GDScript = null
var _card_shard_script: GDScript = null
var _pickup_item_script: GDScript = null

var total_coins: int = 0
var combo: int = 0
var _combo_timer: float = 0.0

var _camera: Camera3D = null
var _marks_layer: Node3D = null
var _debris_layer: Node3D = null
var _vfx_layer: Node3D = null
var _popup_layer: Node3D = null
var _bombs_layer: Node3D = null
var _debris_list: Array[Node3D] = []
var _scorch_list: Array[Decal] = []
var _p5_pool: Array = []
var _p5_pool_cursor: int = 0
var _p5_last_hit_msec: int = 0
var _p5_last_slam_msec: int = 0
var _p5_last_muzzle_msec: int = 0
const _P5_POOL_MAX: int = 24

# 顿帧状态（使用真实时间与 token 防重叠覆盖）
var _hitstop_active: bool = false
var _hitstop_end_usec: int = 0
var _hitstop_token: int = 0

# 慢镜头状态（顿帧结束后才进入）
var _slowmo_pending: bool = false
var _slowmo_active: bool = false
var _slowmo_elapsed: float = 0.0
var _slowmo_hold_duration: float = 0.5
var _slowmo_pending_duration: float = 0.5
var _time_scale_override_active: bool = false
var _time_scale_override: float = 1.0

# 平衡 1：完美闪避子弹时间（严格按真实毫秒时钟恢复，确保不卡慢动作）
var _dodge_slowmo_active: bool = false
var _dodge_slowmo_end_msec: int = 0
var _dodge_slowmo_scale: float = 0.30

# 镜头震动（trauma 模型 + 方向推力，按真实时间计算，慢镜头照样震）
var _trauma: float = 0.0
var _zoom_punch: float = 0.0 # 重击时镜头猛地凑近几分之一度，立刻弹回
var _camera_push: Vector2 = Vector2.ZERO # x = h_offset 推力, y = v_offset 推力
var _noise := FastNoiseLite.new()
var _noise_time: float = 0.0
var _last_tick_usec: int = 0

var _ui_font: Font = null


func _ready() -> void:
	_noise.seed = 2026
	_noise.frequency = 1.0
	_last_tick_usec = Time.get_ticks_usec()
	_debris_script = load(_DEBRIS_SCRIPT_PATH) as GDScript
	_popup_script = load(_POPUP_SCRIPT_PATH) as GDScript
	_food_script = load(_FOOD_SCRIPT_PATH) as GDScript
	_bomb_pickup_script = load(_BOMB_PICKUP_SCRIPT_PATH) as GDScript
	_card_shard_script = load(_CARD_SHARD_SCRIPT_PATH) as GDScript
	_pickup_item_script = load(_PICKUP_ITEM_SCRIPT_PATH) as GDScript
	_init_ui_font()


func _init_ui_font() -> void:
	var sys_font := SystemFont.new()
	sys_font.font_names = PackedStringArray([
		"Microsoft YaHei",
		"SimHei",
		"Noto Sans CJK SC",
		"PingFang SC",
		"Segoe UI",
		"sans-serif",
	])
	sys_font.font_weight = 700
	sys_font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	_ui_font = sys_font


func get_ui_font() -> Font:
	if _ui_font == null:
		_init_ui_font()
	return _ui_font


func register_scene_refs(cam: Camera3D, marks_layer: Node3D, debris_layer: Node3D, vfx_layer: Node3D, popup_layer: Node3D, bombs_layer: Node3D = null) -> void:
	_camera = cam
	_marks_layer = marks_layer
	_debris_layer = debris_layer
	_vfx_layer = vfx_layer
	_popup_layer = popup_layer
	_bombs_layer = bombs_layer
	_debris_list.clear()
	_scorch_list.clear()
	_p5_pool.clear()
	_p5_pool_cursor = 0
	_p5_last_hit_msec = 0
	_p5_last_slam_msec = 0
	_p5_last_muzzle_msec = 0


func get_bombs_layer() -> Node3D:
	if is_instance_valid(_bombs_layer):
		return _bombs_layer
	return _vfx_layer


func get_vfx_layer() -> Node3D:
	return _vfx_layer


func get_debris_count() -> int:
	return _debris_list.size()


func is_slowmo_active() -> bool:
	return _slowmo_active or _slowmo_pending or _dodge_slowmo_active


func is_perfect_dodge_slowmo_active() -> bool:
	return _dodge_slowmo_active


func notify_explosion(world_pos: Vector3, radius: float, is_car_blast: bool) -> void:
	explosion_occurred.emit(world_pos, radius, is_car_blast)


func notify_police_blasted(police: Node3D, origin: Vector3) -> void:
	police_blasted.emit(police, origin)


# 字典保持生成顺序，避免不同父节点的场景树顺序干扰最旧判定。
var _ground_drops := {}


func _forget_drop(id: int) -> void:
	_ground_drops.erase(id)


func _track_drop(drop: Node3D) -> void:
	var id := drop.get_instance_id()
	_ground_drops[id] = drop
	drop.tree_exiting.connect(_forget_drop.bind(id), CONNECT_ONE_SHOT)
	while _ground_drops.size() > Tuning.DROP_LIMIT:
		var oldest_id: int = _ground_drops.keys()[0]
		var oldest: Node3D = _ground_drops[oldest_id]
		_ground_drops.erase(oldest_id)
		if not is_instance_valid(oldest) or oldest.is_queued_for_deletion():
			continue
		var player := get_tree().get_first_node_in_group("player") as Node3D
		if not is_instance_valid(player):
			oldest.queue_free()
			continue
		oldest.set_meta("auto_collect", true)
		oldest.set_physics_process(false)
		if oldest is RigidBody3D:
			oldest.freeze = true
			oldest.collision_layer = 0
			oldest.collision_mask = 0
		var flight := oldest.create_tween()
		flight.tween_property(oldest, "global_position", player.global_position + Vector3.UP, Tuning.DROP_FLY_SEC)
		flight.tween_callback(_absorb_drop.bind(oldest, player))


func _absorb_drop(drop: Node3D, player: Node3D) -> void:
	if is_instance_valid(drop):
		if is_instance_valid(player) and not RunState.run_ended:
			drop.call("_collect", player)
		else:
			drop.queue_free()


var view_roll: float = 0.0 # 镜头故意歪多少（弧度），压场招用


func reset_state() -> void:
	view_roll = 0.0
	_ground_drops.clear()
	Engine.time_scale = 1.0
	_time_scale_override_active = false
	_time_scale_override = 1.0
	_hitstop_active = false
	_hitstop_end_usec = 0
	_hitstop_token += 1
	_slowmo_pending = false
	_slowmo_active = false
	_slowmo_elapsed = 0.0
	_slowmo_hold_duration = Tuning.SLOWMO_HOLD_DURATION
	_slowmo_pending_duration = Tuning.SLOWMO_HOLD_DURATION
	_dodge_slowmo_active = false
	_dodge_slowmo_end_msec = 0
	_dodge_slowmo_scale = Tuning.PERFECT_DODGE_SLOWMO_SCALE
	_trauma = 0.0
	_camera_push = Vector2.ZERO
	total_coins = 0
	combo = 0
	_combo_timer = 0.0
	_debris_list.clear()
	_scorch_list.clear()
	_p5_pool.clear()
	_p5_pool_cursor = 0
	_p5_last_hit_msec = 0
	_p5_last_slam_msec = 0
	_p5_last_muzzle_msec = 0
	_last_tick_usec = Time.get_ticks_usec()
	if is_instance_valid(_camera):
		_camera.h_offset = 0.0
		_camera.v_offset = 0.0
		_camera.rotation.z = 0.0
	coins_changed.emit(total_coins)
	combo_changed.emit(combo)


func _process(delta: float) -> void:
	var now_usec: int = Time.get_ticks_usec()
	var real_dt: float = clampf(float(now_usec - _last_tick_usec) / 1_000_000.0, 0.0, 0.1)
	_last_tick_usec = now_usec

	# 1. 慢镜头推进（按真实时间，且在顿帧结束后生效；若被捕演出锁管时间缩放则优先维持）
	if _time_scale_override_active:
		Engine.time_scale = _time_scale_override
	elif _dodge_slowmo_active:
		if Time.get_ticks_msec() >= _dodge_slowmo_end_msec:
			_dodge_slowmo_active = false
			if not _hitstop_active and not _slowmo_active:
				Engine.time_scale = 1.0
		elif not _hitstop_active:
			Engine.time_scale = _dodge_slowmo_scale
	elif _slowmo_active and not _hitstop_active:
		_slowmo_elapsed += real_dt
		if _slowmo_elapsed < _slowmo_hold_duration:
			Engine.time_scale = Tuning.SLOWMO_TIME_SCALE
		elif _slowmo_elapsed < _slowmo_hold_duration + Tuning.SLOWMO_RECOVER_DURATION:
			var t: float = (_slowmo_elapsed - _slowmo_hold_duration) / maxf(Tuning.SLOWMO_RECOVER_DURATION, 0.001)
			Engine.time_scale = lerpf(Tuning.SLOWMO_TIME_SCALE, 1.0, clampf(t, 0.0, 1.0))
		else:
			_slowmo_active = false
			Engine.time_scale = 1.0

	# 2. 镜头震动与方向推力（作用在 Camera3D 的 h_offset / v_offset 和轻微滚转，按真实时间计算）
	if _trauma > 0.0:
		_trauma = maxf(0.0, _trauma - Tuning.SHAKE_DECAY_RATE * real_dt)
	_camera_push = _camera_push.lerp(Vector2.ZERO, 1.0 - exp(-Tuning.CAMERA_PUSH_DECAY * real_dt))

	if _zoom_punch > 0.0:
		_zoom_punch = 0.0 if _zoom_punch < 0.01 else _zoom_punch * exp(-9.0 * real_dt)
		if is_instance_valid(_camera):
			_camera.fov = Tuning.CAMERA_FOV - _zoom_punch
	if is_instance_valid(_camera):
		var shake: float = _trauma * _trauma
		if shake > 0.0001:
			_noise_time += real_dt * Tuning.SHAKE_NOISE_SPEED
			var ox: float = Tuning.SHAKE_MAX_OFFSET * shake * _noise.get_noise_2d(0.0, _noise_time)
			var oy: float = Tuning.SHAKE_MAX_OFFSET * shake * _noise.get_noise_2d(100.0, _noise_time)
			var roll_rad: float = deg_to_rad(Tuning.SHAKE_MAX_ROTATION_DEG) * shake * _noise.get_noise_2d(200.0, _noise_time)
			_camera.h_offset = ox + _camera_push.x
			_camera.v_offset = oy + _camera_push.y
			_camera.rotation.z = roll_rad + view_roll
		else:
			_camera.h_offset = _camera_push.x
			_camera.v_offset = _camera_push.y
			_camera.rotation.z = view_roll

	# 3. 连击计时（按游戏时间，避免顿帧/慢镜头吃掉玩家连击窗口）
	if combo > 0:
		_combo_timer -= delta
		if _combo_timer <= 0.0:
			combo = 0
			_combo_timer = 0.0
			combo_changed.emit(combo)


func set_time_scale_override(active: bool, scale: float = 1.0) -> void:
	_time_scale_override_active = active
	_time_scale_override = scale
	if active:
		_hitstop_active = false
		_slowmo_pending = false
		_slowmo_active = false
		_dodge_slowmo_active = false
		Engine.time_scale = scale
	else:
		Engine.time_scale = 1.0


func force_restore_time_scale() -> void:
	# 强制恢复 time_scale=1.0（三选一暂停、死亡/结算等入口必须调用，防止子弹时间残留）
	_dodge_slowmo_active = false
	_dodge_slowmo_end_msec = 0
	_hitstop_active = false
	_hitstop_token += 1
	_slowmo_pending = false
	_slowmo_active = false
	_time_scale_override_active = false
	Engine.time_scale = 1.0


func trigger_perfect_dodge_slowmo(scale: float = -1.0, real_duration: float = -1.0) -> void:
	if _time_scale_override_active:
		return
	var s: float = Tuning.PERFECT_DODGE_SLOWMO_SCALE if scale <= 0.0 else clampf(scale, 0.05, 1.0)
	var dur: float = Tuning.PERFECT_DODGE_SLOWMO_DURATION if real_duration <= 0.0 else maxf(real_duration, 0.05)
	var end_msec: int = Time.get_ticks_msec() + int(roundf(dur * 1000.0))
	if _dodge_slowmo_active:
		# 完美闪避和「世界」牌叠在一起时：取更慢的倍率、更晚的结束时间，不互相打断
		s = minf(s, _dodge_slowmo_scale)
		end_msec = maxi(end_msec, _dodge_slowmo_end_msec)
	_dodge_slowmo_active = true
	_dodge_slowmo_scale = s
	_dodge_slowmo_end_msec = end_msec
	if not _hitstop_active:
		Engine.time_scale = _dodge_slowmo_scale


func trigger_hitstop(duration: float) -> void:
	if _time_scale_override_active or duration <= 0.0:
		return
	var now_usec: int = Time.get_ticks_usec()
	var new_end_usec: int = now_usec + int(duration * 1_000_000.0)
	if _hitstop_active and new_end_usec <= _hitstop_end_usec:
		return
	_hitstop_end_usec = new_end_usec
	_hitstop_active = true
	_hitstop_token += 1
	var my_token: int = _hitstop_token
	Engine.time_scale = Tuning.HITSTOP_TIME_SCALE
	var timer: SceneTreeTimer = get_tree().create_timer(duration, true, false, true)
	timer.timeout.connect(_on_hitstop_timeout.bind(my_token))


func _on_hitstop_timeout(token: int) -> void:
	if token != _hitstop_token:
		return
	_hitstop_active = false
	if _time_scale_override_active:
		Engine.time_scale = _time_scale_override
		return
	if _slowmo_pending:
		_start_slowmo(_slowmo_pending_duration)
	elif _dodge_slowmo_active:
		if Time.get_ticks_msec() < _dodge_slowmo_end_msec:
			Engine.time_scale = _dodge_slowmo_scale
		else:
			_dodge_slowmo_active = false
			Engine.time_scale = 1.0
	elif _slowmo_active:
		if _slowmo_elapsed < _slowmo_hold_duration:
			Engine.time_scale = Tuning.SLOWMO_TIME_SCALE
		else:
			var t: float = (_slowmo_elapsed - _slowmo_hold_duration) / maxf(Tuning.SLOWMO_RECOVER_DURATION, 0.001)
			Engine.time_scale = lerpf(Tuning.SLOWMO_TIME_SCALE, 1.0, clampf(t, 0.0, 1.0))
	else:
		Engine.time_scale = 1.0


func trigger_slowmo(custom_hold: float = -1.0) -> void:
	var target_hold: float = Tuning.SLOWMO_HOLD_DURATION if custom_hold <= 0.0 else custom_hold
	if _hitstop_active:
		if _slowmo_pending:
			_slowmo_pending_duration = maxf(_slowmo_pending_duration, target_hold)
		else:
			_slowmo_pending = true
			_slowmo_pending_duration = target_hold
	else:
		_start_slowmo(target_hold)


func _start_slowmo(hold_dur: float) -> void:
	_slowmo_pending = false
	if _slowmo_active:
		var remain: float = maxf(0.0, _slowmo_hold_duration - _slowmo_elapsed)
		if hold_dur <= remain:
			return
	_slowmo_active = true
	_slowmo_elapsed = 0.0
	_slowmo_hold_duration = maxf(hold_dur, 0.05)
	Engine.time_scale = Tuning.SLOWMO_TIME_SCALE


func punch_zoom(deg: float) -> void:
	_zoom_punch = maxf(_zoom_punch, deg)


func add_trauma(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


func add_camera_push(dir_xz: Vector3, amount: float) -> void:
	var flat := Vector2(dir_xz.x, -dir_xz.z)
	if flat.length_squared() < 0.0001:
		return
	_camera_push += flat.normalized() * amount
	var max_push: float = maxf(Tuning.CAMERA_BREAK_PUSH * 1.5, Tuning.CAMERA_DASH_PUSH * 1.25)
	if _camera_push.length() > max_push:
		_camera_push = _camera_push.normalized() * max_push


func register_hit_reward(base_coins: int, world_pos: Vector3, is_break: bool, is_big: bool = false) -> int:
	combo += 1
	_combo_timer = Tuning.COMBO_WINDOW
	var mult: float = 1.0
	if combo >= Tuning.COMBO_BONUS_THRESHOLD:
		mult = 1.0 + Tuning.COMBO_BONUS_PER_HIT * float(combo)
	var blast_div: bool = false
	if RunState.build != null:
		var is_exp_break: bool = is_break and RunState.build.in_explosion_damage
		blast_div = is_exp_break and RunState.build.has_item("blast_dividend")
		mult *= RunState.build.get_coin_mult(is_exp_break)
	var earned: int = int(roundf(float(base_coins) * mult))
	total_coins += earned
	RunState.add_cash(earned)
	RunState.record_combo(combo)
	coins_changed.emit(total_coins)
	combo_changed.emit(combo)

	var label_text: String = "+%d ×2!" % earned if blast_div else "+%d" % earned
	var jitter := Vector3(randf_range(-0.22, 0.22), randf_range(0.35, 0.55), randf_range(-0.18, 0.18))
	spawn_popup(world_pos + jitter, label_text, is_break, Palette.COIN)
	if blast_div and RunState.build != null:
		RunState.build.notify_item_triggered("blast_dividend", world_pos)

	item_hit.emit(world_pos)
	if is_break:
		item_broken.emit(world_pos, is_big)
	return earned


var _recent_popups: Array = [] # [起点位置, 毫秒, 宽, 高]，飘字自动错开用


func _popup_box(text: String, is_big: bool) -> Vector2:
	# 估算飘字在世界里的宽高（米）：中文按全角、英文数字按半角算
	var px: float = float(Tuning.POPUP_BASE_FONT_SIZE) * (Tuning.POPUP_BREAK_FONT_MULT if is_big else 1.0) * Tuning.POPUP_PIXEL_SIZE
	var units: float = 0.0
	for ch: String in text:
		units += 1.0 if ch.unicode_at(0) > 0x2E80 else 0.55
	return Vector2(maxf(units, 1.0) * px, px * 1.2)


# === 画中世界的飘字：一眼只看一件事 ===
# 伤害只剩数字（不带武器名），同一个目标连着挨打就往上累加；提醒的话同时只有一句；口号和状态词大多不飘，
# 因为血条、头顶记号和左上角的总数已经说过一遍了。
const POP_KEEP: Array[String] = ["快跑", "奶瓶", "打断", "答对", "伤害 ×", "伤害 ÷", "定格", "再按一次", "飞过去", "滚满", "电击网", "禁武", "复活", "留1血", "金蝉脱壳", "★ 进化", "哈！", "哈—", "圆头", "连抓", "炸毛", "哈气", "双王", "集合", "再送", "归我", "归零", "×0"]
const POP_NEVER: Array[String] = ["要塌了", "击倒", "霸体", "上限", "车辆警报", "日灼", "补刀", "盾挡", "弹开", "装甲弹", "¥", "通缉", "闪避充能", "就这？", "看破", "闪得漂亮", "砸地", "钉住", "撞晕", "震翻", "砸晕", "炸弹"]
const POP_NUM_MAX: int = 6 # 场上最多几个伤害数字
var _num_pops: Array[PopupText3D] = []
var _line_pop: PopupText3D = null
var _line_ms: int = -99999
var _line_said: Dictionary = {}
var _num_re: RegEx = null


func _has_any(text: String, words: Array[String]) -> bool:
	for w: String in words:
		if text.contains(w):
			return true
	return false


func _stage_popup(at: Vector3, text: String, is_big: bool, color: Color) -> void:
	var keep: bool = _has_any(text, POP_KEEP)
	if not keep:
		if text.contains("HP") or text.begins_with("吸血") or text.begins_with("喝奶"):
			var hp: int = _tail_number(text.replace("HP", "").strip_edges())
			if hp > 0 and not text.contains("上限"):
				_pop_number(at, hp, PopupText3D.Kind.HURT if text.contains("-") else PopupText3D.Kind.HEAL)
			return
		if _has_any(text, POP_NEVER) or text.begins_with("+"):
			return
		var n: int = _tail_number(text)
		if n > 0:
			_pop_number(at, n, PopupText3D.Kind.CRIT if text.contains("暴击") else PopupText3D.Kind.HIT)
			return
	_pop_line(at, text, keep, color)


## 句尾的伤害数：「夜刃 -32」「撞！ 130」「15」都算；「×3」「2.5s」「(1/3)」不算
func _tail_number(text: String) -> int:
	if _num_re == null:
		_num_re = RegEx.create_from_string("(?:^|[\\s\\-+！!])(\\d+)[!！]?$")
	var m: RegExMatch = _num_re.search(text)
	return int(m.get_string(1)) if m != null else 0


func _pop_number(at: Vector3, n: int, kind: int) -> void:
	for i: int in range(_num_pops.size() - 1, -1, -1):
		if not is_instance_valid(_num_pops[i]):
			_num_pops.remove_at(i)
	for q: PopupText3D in _num_pops:
		if q.can_merge(at, kind):
			q.add_amount(n, kind)
			return
	if _num_pops.size() >= POP_NUM_MAX:
		if kind == PopupText3D.Kind.HIT:
			return
		_num_pops[0].queue_free()
		_num_pops.remove_at(0)
	var pop: PopupText3D = _popup_script.new() as PopupText3D
	_popup_layer.add_child(pop)
	pop.setup_number(at, n, kind, get_ui_font())
	_num_pops.append(pop)


## 一句话的提醒。keep = 不看会吃亏的；其他的只当调味，隔几秒才冒一句，同一句半分钟内不重复
func _pop_line(at: Vector3, text: String, keep: bool, color: Color) -> void:
	var now: int = Time.get_ticks_msec()
	if not keep:
		if now - _line_ms < 5000 or now - int(_line_said.get(text, -99999)) < 30000:
			return
	elif now - int(_line_said.get(text, -99999)) < 900:
		return
	if is_instance_valid(_line_pop):
		_line_pop.queue_free()
	_line_ms = now
	_line_said[text] = now
	_line_pop = _popup_script.new() as PopupText3D
	_popup_layer.add_child(_line_pop)
	var col: Color = Color(1.0, 0.96, 0.86) if color.a <= 0.0 else color.lerp(Color(1.0, 0.96, 0.86), 0.45)
	_line_pop.setup_line(at, text, keep, col, get_ui_font())


func spawn_popup(world_pos: Vector3, text: String, is_big: bool = false, color: Color = Color.TRANSPARENT) -> void:
	if not is_instance_valid(_popup_layer) or _popup_script == null:
		return
	if StageRun.active:
		_stage_popup(world_pos, text, is_big, color)
		return
	var actual_color: Color = Palette.COIN if color.a <= 0.0 else color
	# 自动错开：按屏幕方向（相机的右/上）估算每条飘字占的框，和还在场上的飘字有重叠就沿屏幕向上挪，直到不重叠。
	# 飘字往上飘是先快后慢，所以新字只要放在旧字当前位置之上，全程都不会追上重叠。
	var now_ms: int = Time.get_ticks_msec()
	var life_ms: int = int((Tuning.POPUP_HOLD_DURATION + Tuning.POPUP_FADE_DURATION) * 1000.0)
	var cam_right := Vector3.RIGHT
	var cam_up := Vector3.UP
	var cam: Camera3D = get_viewport().get_camera_3d() if get_viewport() != null else null
	if cam != null:
		cam_right = cam.global_transform.basis.x.normalized()
		cam_up = cam.global_transform.basis.y.normalized()
	var box: Vector2 = _popup_box(text, is_big)
	var kept: Array = []
	for rec: Array in _recent_popups:
		if now_ms - int(rec[1]) <= life_ms:
			kept.append(rec)
	_recent_popups = kept
	# 一下打中一群人会冒出好几个一模一样的字：同一瞬间、同一片地方只留两个
	var same: int = 0
	for rec: Array in _recent_popups:
		if String(rec[4]) == text and now_ms - int(rec[1]) < 220 and (rec[0] as Vector3).distance_to(world_pos) < 7.0:
			same += 1
	if same >= 2:
		return
	var placed: Vector3 = world_pos
	for _iter in range(8):
		var moved := false
		for rec: Array in _recent_popups:
			# 和旧飘字“现在”的位置比（它已经往上飘了一段）；新字只要起点在旧字当前位置之上，之后也一直在它上面
			var el: float = clampf(float(now_ms - int(rec[1])) / 1000.0 / maxf(Tuning.POPUP_HOLD_DURATION, 0.01), 0.0, 1.0)
			var cur: Vector3 = (rec[0] as Vector3) + Vector3(0.0, Tuning.POPUP_FLOAT_DIST * (1.0 - pow(1.0 - el, 3.0)), 0.0)
			var d: Vector3 = placed - cur
			var dx: float = absf(d.dot(cam_right))
			var dy: float = d.dot(cam_up)
			var need_x: float = (box.x + float(rec[2])) * 0.5
			var need_y: float = (box.y + float(rec[3])) * 0.5
			if dx < need_x and absf(dy) < need_y:
				placed += cam_up * (need_y - dy + 0.05)
				moved = true
		if not moved:
			break
	_recent_popups.append([placed, now_ms, box.x, box.y, text])
	var popup: PopupText3D = _popup_script.new() as PopupText3D
	_popup_layer.add_child(popup)
	popup.setup(placed, text, is_big, actual_color, get_ui_font())


func spawn_debris_mark(world_pos: Vector3, footprint_xz: Vector2, is_tv: bool = false) -> void:
	if not is_instance_valid(_marks_layer):
		return
	var ground_y: float = 0.0
	if _marks_layer.is_inside_tree():
		var w3d: World3D = _marks_layer.get_world_3d()
		if w3d != null:
			var q := PhysicsRayQueryParameters3D.create(
				Vector3(world_pos.x, 0.45, world_pos.z),
				Vector3(world_pos.x, -0.65, world_pos.z),
				1
			)
			q.collide_with_areas = false
			q.collide_with_bodies = true
			var hit: Dictionary = w3d.direct_space_state.intersect_ray(q)
			if not hit.is_empty():
				ground_y = (hit["position"] as Vector3).y
	var mesh_inst := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(maxf(footprint_xz.x * 1.35, 0.9), maxf(footprint_xz.y * 1.35, 0.9))
	mesh_inst.mesh = plane
	mesh_inst.position = Vector3(world_pos.x, ground_y + 0.014, world_pos.z)
	mesh_inst.rotation.y = randf_range(0.0, TAU)
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ProcTextures.get_debris_mark_texture(is_tv)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.95
	mesh_inst.material_override = mat
	_marks_layer.add_child(mesh_inst)


func spawn_debris(
	world_pos: Vector3,
	kind: int,
	p_size: Vector3,
	p_color: Color,
	p_vel: Vector3,
	p_ang_vel: Vector3,
	custom_mesh: Mesh = null,
	custom_material: Material = null
) -> Node3D:
	if not is_instance_valid(_debris_layer) or _debris_script == null:
		return null
	# 全场碎块上限 250 块，超了优先删除最老的
	if GameSettings.phone and custom_mesh == null and _debris_list.size() > 24 and randf() < 0.55:
		return null # 手机上碎块多了就少撒一半，一下子撒一百多块会卡
	while _debris_list.size() >= ((60 if GameSettings.phone else 110) if StageRun.active else Tuning.DEBRIS_MAX_COUNT):
		var oldest: Variant = _debris_list.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()

	var debris: Debris3D = _debris_script.new() as Debris3D
	debris.position = world_pos
	debris.rotation = Vector3(randf_range(0.0, TAU), randf_range(0.0, TAU), randf_range(0.0, TAU))
	_debris_layer.add_child(debris)
	debris.setup(kind, p_size, p_color, p_vel, p_ang_vel, custom_mesh, custom_material)
	debris.tree_exiting.connect(unregister_debris.bind(debris))
	_debris_list.append(debris)
	return debris


func unregister_debris(debris: Node3D) -> void:
	var idx: int = _debris_list.find(debris)
	if idx >= 0:
		_debris_list.remove_at(idx)


func spawn_sparks(world_pos: Vector3, hit_dir: Vector3, count: int, primary_color: Color = Color.TRANSPARENT) -> void:
	var actual_col: Color = Palette.SPARK if primary_color.a <= 0.0 else primary_color
	VFX3D.spawn_sparks(_vfx_layer, world_pos, hit_dir, count, actual_col)


func spawn_glass_glints(world_pos: Vector3, hit_dir: Vector3, count: int) -> void:
	VFX3D.spawn_glass_glints(_vfx_layer, world_pos, hit_dir, count)


func spawn_fluff(world_pos: Vector3, hit_dir: Vector3, count: int, spread_extents: Vector3 = Vector3(0.55, 0.35, 0.35)) -> void:
	VFX3D.spawn_fluff(_vfx_layer, world_pos, hit_dir, count, spread_extents)


func spawn_smoke(world_pos: Vector3, count: int) -> void:
	VFX3D.spawn_smoke(_vfx_layer, world_pos, count)


func spawn_dust(
	world_pos: Vector3,
	hit_dir: Vector3,
	count: int,
	dust_color: Color = Color.TRANSPARENT,
	spread_extents: Vector3 = Vector3(0.45, 0.35, 0.45)
) -> void:
	VFX3D.spawn_dust(_vfx_layer, world_pos, hit_dir, count, dust_color, spread_extents)


func spawn_dash_ghost(
	world_pos: Vector3,
	sprite_tex: Texture2D,
	pixel_size: float,
	tint_color: Color = Color.TRANSPARENT,
	start_alpha: float = 0.58,
	duration: float = 0.24,
	glow_boost: float = 1.0
) -> void:
	VFX3D.spawn_dash_ghost(_vfx_layer, world_pos, sprite_tex, pixel_size, tint_color, start_alpha, duration, glow_boost)


func spawn_food(world_pos: Vector3, kind: int, vel: Vector3, spin: Vector3) -> FoodItem:
	if not is_instance_valid(_debris_layer) or _food_script == null:
		return null
	var food: FoodItem = _food_script.new() as FoodItem
	food.position = world_pos
	food.rotation = Vector3(randf_range(0.0, TAU), randf_range(0.0, TAU), randf_range(0.0, TAU))
	food.setup(kind, vel, spin)
	_debris_layer.add_child(food)
	return food


## 出没出地图边界（隐形墙只有 1 米厚，瞬移、弹飞、击退都可能越过去）
func is_out(at: Vector3, slack: float = 0.1) -> bool:
	return absf(at.x) > Tuning.CITY_HALF_WIDTH - slack or absf(at.z) > Tuning.CITY_HALF_DEPTH - slack


## 把一个点收回地图里，离边至少 margin 米；高度不动
func keep_in(at: Vector3, margin: float = 0.7) -> Vector3:
	var hx: float = Tuning.CITY_HALF_WIDTH - margin
	var hz: float = Tuning.CITY_HALF_DEPTH - margin
	return Vector3(clampf(at.x, -hx, hx), at.y, clampf(at.z, -hz, hz))


func sample_ground_y(world_pos: Vector3, fallback: float = 0.0) -> float:
	var ref_node: Node3D = _marks_layer if is_instance_valid(_marks_layer) else _vfx_layer
	if is_instance_valid(ref_node) and ref_node.is_inside_tree():
		var w3d: World3D = ref_node.get_world_3d()
		if w3d != null:
			var q := PhysicsRayQueryParameters3D.create(
				Vector3(world_pos.x, maxf(world_pos.y + 0.6, 0.8), world_pos.z),
				Vector3(world_pos.x, -0.8, world_pos.z),
				1
			)
			q.collide_with_areas = false
			q.collide_with_bodies = true
			var hit: Dictionary = w3d.direct_space_state.intersect_ray(q)
			if not hit.is_empty():
				return (hit["position"] as Vector3).y
	return fallback


func spawn_scorch_decal(world_pos: Vector3, radius: float) -> void:
	if not is_instance_valid(_marks_layer):
		return
	while _scorch_list.size() >= Tuning.BOMB_SCORCH_MAX_COUNT:
		# 课本归零可先于队列回收释放节点，先检查有效性再使用。
		var old_d: Variant = _scorch_list.pop_front()
		if is_instance_valid(old_d):
			old_d.queue_free()
	var gy: float = sample_ground_y(world_pos, 0.0)
	var diam: float = clampf(radius * 1.45, 2.2, 7.2)
	var decal := Decal.new()
	decal.name = "ScorchDecal"
	decal.size = Vector3(diam, 0.65, diam)
	decal.position = Vector3(world_pos.x, gy, world_pos.z)
	decal.rotation.y = randf_range(0.0, TAU)
	decal.texture_albedo = ProcTextures.get_scorch_decal_texture()
	decal.albedo_mix = 0.90
	decal.upper_fade = 0.28
	decal.lower_fade = 0.28
	decal.cull_mask = 1
	_marks_layer.add_child(decal)
	_scorch_list.append(decal)
	if StageRun.active: # 画面要干净：焦痕很快淡掉
		var tw: Tween = decal.create_tween()
		tw.tween_interval(1.2)
		tw.tween_property(decal, "albedo_mix", 0.0, 1.2)
		tw.tween_callback(decal.queue_free)


func spawn_explosion_vfx(world_pos: Vector3, radius: float, is_car_blast: bool) -> void:
	var gy: float = sample_ground_y(world_pos, 0.0)
	VFX3D.spawn_explosion_vfx(_vfx_layer, world_pos, radius, is_car_blast, gy, Tuning.BOMB_FLASH_DURATION, Tuning.BOMB_SMOKE_LIFETIME)
	spawn_scorch_decal(world_pos, radius)


func spawn_fire_puff(world_pos: Vector3, scale_mult: float = 1.0) -> void:
	VFX3D.spawn_fire_puff(_vfx_layer, world_pos, scale_mult)


func spawn_landing_ring(world_pos: Vector3, radius: float) -> void:
	var gy: float = sample_ground_y(world_pos, 0.0)
	VFX3D.spawn_landing_ring(_vfx_layer, world_pos, radius, gy)


func spawn_perfect_dodge_ring(world_pos: Vector3, radius: float = 2.1) -> void:
	var gy: float = sample_ground_y(world_pos, 0.0)
	VFX3D.spawn_perfect_dodge_ring(_vfx_layer, world_pos, radius, gy)


func get_p5_texture(fx_name: String) -> Texture2D:
	return VFX3D.get_p5_texture(fx_name)


func _acquire_p5_node() -> VFX3D.P5SpritePoolNode:
	if not is_instance_valid(_vfx_layer):
		return null
	# 优先复用空闲池节点
	var valid_pool: Array = []
	var free_node: VFX3D.P5SpritePoolNode = null
	for item_v: Variant in _p5_pool:
		if is_instance_valid(item_v) and item_v is VFX3D.P5SpritePoolNode:
			var n: VFX3D.P5SpritePoolNode = item_v as VFX3D.P5SpritePoolNode
			valid_pool.append(n)
			if free_node == null and not n.active:
				free_node = n
	_p5_pool = valid_pool
	if free_node != null:
		return free_node
	if _p5_pool.size() < _P5_POOL_MAX:
		var node := VFX3D.P5SpritePoolNode.new()
		node.name = "P5FxPool_%d" % _p5_pool.size()
		_vfx_layer.add_child(node)
		_p5_pool.append(node)
		return node
	var idx: int = _p5_pool_cursor % _p5_pool.size()
	_p5_pool_cursor += 1
	return _p5_pool[idx] as VFX3D.P5SpritePoolNode


## 命中特效的老入口：现在交给 HitFeel，按画风和力的方向画
func spawn_p5_hit(world_pos: Vector3, is_heavy: bool = false, gold_tint: bool = false, dir: Vector3 = Vector3.ZERO) -> void:
	HitFeel.burst(world_pos, dir, HitFeel.HEAVY if is_heavy else HitFeel.MID, gold_tint, 0.8)


func spawn_p5_slam(world_pos: Vector3, radius: float = 2.4, gold_tint: bool = false) -> void:
	var now_ms: int = Time.get_ticks_msec()
	if now_ms - _p5_last_slam_msec < 65:
		return
	_p5_last_slam_msec = now_ms
	HeroFx.thud(_vfx_layer, Vector3(world_pos.x, sample_ground_y(world_pos, world_pos.y), world_pos.z), clampf(radius, 1.2, 4.2), gold_tint)


func spawn_p5_muzzle(world_pos: Vector3, fire_dir: Vector3, gold_tint: bool = false) -> void:
	var now_ms: int = Time.get_ticks_msec()
	if now_ms - _p5_last_muzzle_msec < 28:
		return
	_p5_last_muzzle_msec = now_ms
	var tex: Texture2D = VFX3D.get_p5_texture("muzzle")
	if tex == null:
		return
	var node: VFX3D.P5SpritePoolNode = _acquire_p5_node()
	if node == null:
		return
	var max_dim: float = maxf(float(tex.get_width()), float(tex.get_height()))
	var px_size: float = 0.82 / maxf(max_dim, 1.0)
	var col: Color = Color(1.45, 1.22, 0.48, 1.0) if gold_tint else Color(1.12, 1.10, 1.06, 1.0)
	var shoot_right: bool = fire_dir.x >= 0.0
	# muzzle.png 原图火舌朝左、豁口在右；朝右开火时 flip_h=true 让火舌朝右喷出
	var tilt_z: float = clampf(-fire_dir.z * 0.45, -0.45, 0.45) * (1.0 if shoot_right else -1.0)
	node.trigger(
		tex,
		world_pos,
		px_size,
		0.14,
		Vector3(0.68, 0.68, 1.0),
		Vector3(1.24, 1.12, 1.0),
		col,
		0.98,
		BaseMaterial3D.BILLBOARD_ENABLED,
		Vector3.AXIS_Z,
		Vector3(0.0, 0.0, tilt_z),
		shoot_right,
		12,
		0.32
	)


func spawn_p5_speed_lines(world_pos: Vector3, dash_dir: Vector3) -> void:
	var tex: Texture2D = VFX3D.get_p5_texture("speed_lines")
	if tex == null:
		return
	var node: VFX3D.P5SpritePoolNode = _acquire_p5_node()
	if node == null:
		return
	var max_dim: float = maxf(float(tex.get_width()), float(tex.get_height()))
	var px_size: float = 1.95 / maxf(max_dim, 1.0)
	var dir_xz := Vector3(dash_dir.x, 0.0, dash_dir.z)
	if dir_xz.length_squared() > 0.001:
		dir_xz = dir_xz.normalized()
	else:
		dir_xz = Vector3.RIGHT
	# 平放带轻微俯仰的速度线顺着冲刺方向拖在身后
	var yaw: float = atan2(-dir_xz.z, dir_xz.x)
	node.trigger(
		tex,
		world_pos,
		px_size,
		0.22,
		Vector3(0.75, 1.0, 0.85),
		Vector3(1.25, 1.0, 1.05),
		Color(1.08, 1.05, 1.05, 1.0),
		0.92,
		BaseMaterial3D.BILLBOARD_DISABLED,
		Vector3.AXIS_Y,
		Vector3(0.0, yaw, 0.0),
		false,
		6,
		0.25,
		0.0,
		-dir_xz * 1.4
	)


func spawn_collapse_dust_wave(center_pos: Vector3, extents_xz: Vector2) -> void:
	var gy: float = sample_ground_y(center_pos, 0.0)
	VFX3D.spawn_collapse_dust_wave(_vfx_layer, center_pos, extents_xz, gy)


func spawn_bomb_pickup(world_pos: Vector3, vel: Vector3) -> Node3D:
	var target_layer: Node3D = get_bombs_layer()
	if not is_instance_valid(target_layer) or _bomb_pickup_script == null:
		return null
	var pickup: Node3D = _bomb_pickup_script.new() as Node3D
	pickup.position = world_pos
	target_layer.add_child(pickup)
	if pickup.has_method("setup"):
		pickup.call("setup", vel)
	_track_drop(pickup)
	return pickup


func spawn_card_shard(world_pos: Vector3, arcana_id: int, vel: Vector3) -> Node3D:
	var target_layer: Node3D = get_bombs_layer()
	if not is_instance_valid(target_layer) or _card_shard_script == null:
		return null
	var shard: Node3D = _card_shard_script.new() as Node3D
	shard.position = world_pos
	target_layer.add_child(shard)
	if shard.has_method("setup"):
		shard.call("setup", arcana_id, vel)
	_track_drop(shard)
	return shard


func spawn_pickup_item(world_pos: Vector3, pickup_kind: int, vel: Vector3, cash_value: int = 50) -> Node3D:
	var target_layer: Node3D = get_bombs_layer()
	if not is_instance_valid(target_layer) or _pickup_item_script == null:
		return null
	var item: Node3D = _pickup_item_script.new() as Node3D
	item.position = world_pos
	if item.has_method("setup"):
		item.call("setup", pickup_kind, vel, cash_value)
	target_layer.add_child(item)
	_track_drop(item)
	return item
