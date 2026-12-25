class_name NailongStand
extends Node3D
## 奶蛙一/二/三阶段共用完整三段式出招状态机（蓄力预警 -> 出招拉伸残影 -> 收招喘气硬直）。
## 参照 MaodieBoss 架构：预警形状 = 精确伤害范围、距离感知选招、穿插小动作、静态贴纸程序化弹跳变形。

signal attack_started(id: String)
signal attack_stage_changed(id: String, stage_name: String)
signal attack_impact(id: String)

enum Stage {
	IDLE = 0,
	INTERLUDE = 1,
	WINDUP = 2,
	ACTIVE = 3,
	BOUNCE_WINDUP = 4,
	RECOVERY = 5,
}

const MOVES: Array[String] = ["point", "kick", "bridge", "snake", "laugh_up", "belly_laugh", "gesture", "shy_wave"]
const CLOSE_MOVES: Array[String] = ["point", "kick", "belly_laugh"]
const FAR_MOVES: Array[String] = ["gesture", "snake", "bridge", "shy_wave"]
const INTERLUDES: Array[String] = ["thumbs_up", "think", "lie_flat"]
const MOVE_NAMES: Dictionary = {
	"point": "就是你！",
	"kick": "奶蛙飞踢",
	"bridge": "下腰倒爬",
	"snake": "蛇形扭动",
	"laugh_up": "仰天大笑",
	"belly_laugh": "捧腹大笑",
	"gesture": "比划比划",
	"shy_wave": "害羞挥手",
	"lie_flat": "躺平 · zzz",
	"think": "深度思考 · 预判！",
	"thumbs_up": "点赞 · 下招强化！",
}

var boss: Node3D
var player: Node3D
var actor: Node3D
var sprite_pivot: Node3D
var sprite: Sprite3D
var caption: Label3D
var ground_shadow: MeshInstance3D
var ground_shadow_outer: MeshInstance3D
var base_dust_root: Node3D
var base_dust_puffs: Array[MeshInstance3D] = []

var current: String = ""
var stage: int = Stage.IDLE
var stage_timer: float = 0.0
var stage_dur: float = 0.0
var cooldown: float = 0.0
var enabled: bool = true
var phantom: bool = false
var idle_texture: String = "phase1"
var idle_gap_mult: float = 1.0

# 轮盘形态与增益倍率
var predictive: bool = false
var empowered: bool = false
var damage_scale: float = 1.0
var speed_scale: float = 1.0
var knockback_scale: float = 1.0
var _boost: bool = false

# 选招状态（看距离 + 不连出同招 + 穿插小动作）
var last_move: String = ""
var _moves_since_interlude: int = 0
var _interlude_cursor: int = 0
var _move_staleness: Dictionary = {}
var laugh_clock: float = 0.0
var _t: float = 0.0

# 当前招式运行时几何与状态
var aim: Vector3 = Vector3.ZERO
var direction: Vector3 = Vector3.FORWARD
var start: Vector3 = Vector3.ZERO
var fired: bool = false
var bounced: bool = false
var _hit_player_this_move: bool = false
var _traveled: float = 0.0
var _prev_traveled: float = 0.0
var _seg_len: float = 10.0
var _seg_start: Vector3 = Vector3.ZERO
var _next_hazard_dist: float = 0.0
var _wave_fired_count: int = 0
var _volley_fired_count: int = 0
var _rest_tick: float = 0.0
var _afterimage_timer: float = 0.0
var _ambient_dust_timer: float = 0.0
var _point_locked: bool = false

# 程序化动画参数（底部轴心挤压拉伸 + 前后/左右倾角 + 受击抖动）
var _base_pitch: float = 0.0
var _visual_y_offset: float = 0.0
var _visual_scale_mult: Vector3 = Vector3.ONE
var _visual_tilt_z: float = 0.0
var _visual_lean_x: float = 0.0
var _facing_left: bool = false
var _current_tex_path: String = ""
var _active_warnings: Array[Node3D] = []
var _ghost_trails: Array[Sprite3D] = [] # 二阶段替身常驻微弱残影层
var gait := NaiGait.new()


func setup(p_boss: Node3D, p_player: Node3D, p_actor: Node3D, p_sprite: Sprite3D, is_phantom: bool = false, p_pivot: Node3D = null, p_anchors: Dictionary = {}) -> void:
	boss = p_boss
	player = p_player
	actor = p_actor
	sprite = p_sprite
	sprite_pivot = p_pivot if p_pivot != null else (p_sprite.get_parent() as Node3D)
	phantom = is_phantom
	_base_pitch = -deg_to_rad(Tuning.CAMERA_PITCH_DEG * Tuning.NAILONG_SPRITE_PITCH_RATIO)
	for m: String in MOVES:
		_move_staleness[m] = 0

	if not p_anchors.is_empty():
		ground_shadow = p_anchors.get("shadow", null)
		ground_shadow_outer = p_anchors.get("shadow_outer", null)
		base_dust_root = p_anchors.get("dust_root", null)
		var puffs: Variant = p_anchors.get("dust_puffs", [])
		if puffs is Array:
			for pf: Variant in puffs:
				if pf is MeshInstance3D:
					base_dust_puffs.append(pf as MeshInstance3D)

	caption = NailongVisual.label(actor, "", Tuning.NAILONG_HEIGHT + (1.7 if NaiFx.on() else 1.0))
	if phantom:
		sprite.modulate = Color(0.86, 0.92, 1.0, Tuning.NAILONG_STAND_ALPHA)
		for i: int in range(2):
			var trail := NailongVisual.sticker(sprite_pivot, idle_texture, Tuning.NAILONG_HEIGHT, false)
			trail.modulate = Color(0.55, 0.72, 1.0, 0.14 - float(i) * 0.04)
			trail.position.x = float(i + 1) * -0.26
			trail.position.z = float(i + 1) * -0.14
			trail.render_priority = 4
			_ghost_trails.append(trail)

	cooldown = 0.35
	_set_pose_texture(idle_texture)


func _exit_tree() -> void:
	clear_warnings()


func clear_warnings() -> void:
	for w: Node3D in _active_warnings:
		if is_instance_valid(w):
			w.queue_free()
	_active_warnings.clear()


func get_active_warnings() -> Array[Node3D]:
	var alive: Array[Node3D] = []
	for w: Node3D in _active_warnings:
		if is_instance_valid(w):
			alive.append(w)
	_active_warnings = alive
	return alive


func reset_to_idle(custom_gap: float = -1.0) -> void:
	clear_warnings()
	current = ""
	stage = Stage.IDLE
	stage_timer = 0.0
	stage_dur = 0.0
	cooldown = (custom_gap if custom_gap >= 0.0 else _scaled_dur(Tuning.NAILONG_IDLE_GAP * idle_gap_mult)) / StageRun.pace_rule()
	_visual_y_offset = 0.0
	_visual_scale_mult = Vector3.ONE
	_visual_tilt_z = 0.0
	_visual_lean_x = 0.0
	if is_instance_valid(caption):
		caption.text = ""
	_set_pose_texture(idle_texture)


func get_stage_name() -> String:
	match stage:
		Stage.IDLE:
			return "idle"
		Stage.INTERLUDE:
			return "interlude"
		Stage.WINDUP, Stage.BOUNCE_WINDUP:
			return "windup"
		Stage.ACTIVE:
			return "active"
		Stage.RECOVERY:
			return "recovery"
		_:
			return "idle"


func _scaled_dur(base_sec: float) -> float:
	return maxf(0.12, base_sec / maxf(speed_scale, 0.35))


func _vfx_parent() -> Node3D:
	var layer: Node3D = FX.get_vfx_layer()
	if is_instance_valid(layer):
		return layer
	var sc: Node = get_tree().current_scene
	return sc as Node3D if sc is Node3D else actor.get_parent() as Node3D


func _dist_to_player() -> float:
	if not is_instance_valid(player):
		return 999.0
	return Vector2(player.global_position.x - actor.global_position.x, player.global_position.z - actor.global_position.z).length()


func _dir_to_player() -> Vector3:
	if not is_instance_valid(player):
		return Vector3(0.0, 0.0, 1.0)
	var v := Vector3(player.global_position.x - actor.global_position.x, 0.0, player.global_position.z - actor.global_position.z)
	return v.normalized() if v.length_squared() > 0.0005 else Vector3(0.0, 0.0, 1.0)


func _aim_point_with_prediction() -> Vector3:
	if not is_instance_valid(player):
		return actor.global_position + Vector3.FORWARD * 4.0
	var target: Vector3 = player.global_position
	var use_pred: bool = predictive or (is_instance_valid(boss) and int(boss.get("form")) == 3)
	if use_pred:
		var vel: Variant = player.get("velocity")
		if vel is Vector3:
			target += (vel as Vector3) * Tuning.NAILONG_PREDICTION_TIME
		predictive = false
	return boss.call("clamp_position", target) as Vector3


func _update_facing(dir_xz: Vector3) -> void:
	if absf(dir_xz.x) > 0.14:
		_facing_left = dir_xz.x < 0.0


func _set_pose_texture(path: String) -> void:
	if sprite == null or _current_tex_path == path:
		return
	_current_tex_path = path
	NailongVisual.set_texture(sprite, path, Tuning.NAILONG_HEIGHT)
	if is_instance_valid(boss) and boss.has_method("sync_hitbox_to_posture") and not phantom:
		boss.call("sync_hitbox_to_posture")


func _play_anim_frame(anim_id: String, t: float, fps_mult: float = 1.0) -> void:
	var count: int = 6 if anim_id == "shy_wave" else 10
	var idx: int = int(floorf(t * Tuning.NAILONG_ANIM_FPS * speed_scale * fps_mult)) % count
	_set_pose_texture("anim/%s_%d" % [anim_id, idx])


func _spawn_afterimage(tint: Color = Color.TRANSPARENT) -> void:
	var parent_3d: Node3D = _vfx_parent()
	if not is_instance_valid(parent_3d) or sprite_pivot == null or sprite == null or sprite.texture == null:
		return
	var col: Color = tint
	if col.a <= 0.01:
		if phantom:
			col = NailongAttacks.STAND_TINT
		elif is_instance_valid(boss) and int(boss.get("phase")) >= 3:
			col = Color(1.0, 0.88, 0.30)
		elif _boost:
			col = Color(1.0, 0.72, 0.18)
		else:
			col = NailongAttacks.MILK_GOLD
	var ghost := NailongAttacks.AfterimageGhost.new()
	parent_3d.add_child(ghost)
	var alpha: float = 0.32 if phantom else 0.44
	ghost.setup_ghost(sprite_pivot, sprite, col, alpha, Tuning.NAILONG_AFTERIMAGE_LIFETIME)


# ===================== 距离感知选招（参照耄耋 _choose_next_attack） =====================

func choose_next_move(dist_to_player: float) -> String:
	# 周期捧腹大笑触发（近中距离且不连出）
	if laugh_clock >= Tuning.NAILONG_PASSIVE_INTERVAL and last_move != "belly_laugh" and dist_to_player < Tuning.NAILONG_CLOSE_RANGE * 1.25:
		return "belly_laugh"

	var pool: Array[String] = []
	if dist_to_player < Tuning.NAILONG_CLOSE_RANGE:
		for m: String in CLOSE_MOVES:
			if m != last_move:
				pool.append(m)
	else:
		# 中远距离优先 gesture / snake / bridge / shy_wave；中距（5~9m）久未出仰天大笑时顺带纳入
		if dist_to_player <= 9.2 and last_move != "laugh_up" and int(_move_staleness.get("laugh_up", 0)) >= 3:
			return "laugh_up"
		for m: String in FAR_MOVES:
			if m != last_move:
				pool.append(m)

	if pool.is_empty():
		for m: String in MOVES:
			if m != last_move:
				pool.append(m)

	# 池内按“久未出场权重”加权随机，确保招式自然轮换且手感富于变化
	var total_w: float = 0.0
	var weights: Array[float] = []
	for m: String in pool:
		var w: float = 1.0 + float(int(_move_staleness.get(m, 0))) * 1.4
		weights.append(w)
		total_w += w
	var roll: float = randf() * total_w
	var acc: float = 0.0
	for i: int in range(pool.size()):
		acc += weights[i]
		if roll <= acc:
			return pool[i]
	return pool[0]


func _choose_interlude() -> String:
	# 优先在低血量时偶尔穿插躺平回血；否则轮换点赞/思考/躺平
	var idx: int = _interlude_cursor % INTERLUDES.size()
	_interlude_cursor += 1
	var pick: String = INTERLUDES[idx]
	if pick == "lie_flat" and is_instance_valid(boss):
		var cur_hp: int = int(boss.get("hp"))
		var m_hp: int = maxi(1, int(boss.get("max_hp")))
		if float(cur_hp) > float(m_hp) * 0.96 and not phantom:
			# 满血时若未受伤也允许短躺平卖萌，保持可玩性
			return "lie_flat"
	return pick


# ===================== 供玩家完美闪避检测 =====================

func is_telegraphing_near(pos: Vector3) -> bool:
	if not enabled or current.is_empty():
		return false
	if stage != Stage.WINDUP and stage != Stage.ACTIVE and stage != Stage.BOUNCE_WINDUP:
		return false
	match current:
		"point":
			return NailongAttacks.point_in_circle_xz(pos, aim, Tuning.NAILONG_SLAM_RADIUS + 0.8)
		"kick":
			var end_pt: Vector3 = _seg_start + direction * _seg_len
			return NailongAttacks.point_in_capsule_xz(pos, _seg_start, end_pt, Tuning.NAILONG_KICK_WIDTH * 0.5 + 0.8)
		"bridge":
			return NailongAttacks.point_in_rect_xz(pos, start, direction, Tuning.NAILONG_BRIDGE_WIDTH + 1.2, -0.5, _seg_len + 0.8)
		"snake":
			return NailongAttacks.point_in_wave_xz(pos, start, direction, 0.0, _seg_len, Tuning.NAILONG_SNAKE_WAVE_FREQ, Tuning.NAILONG_SNAKE_WAVE_AMP, Tuning.NAILONG_SNAKE_WIDTH * 0.5 + 0.8)
		"laugh_up":
			return NailongAttacks.point_in_circle_xz(pos, actor.global_position, Tuning.NAILONG_LAUGH_RADIUS + 0.5)
		"belly_laugh":
			return NailongAttacks.point_in_circle_xz(pos, actor.global_position, Tuning.NAILONG_BELLY_WARN_RADIUS + 0.8)
		"shy_wave":
			return NailongAttacks.point_in_circle_xz(pos, aim, Tuning.NAILONG_SHY_RADIUS + 0.8)
		"gesture":
			var to_p := Vector3(pos.x - actor.global_position.x, 0.0, pos.z - actor.global_position.z)
			return to_p.length() <= Tuning.NAILONG_GESTURE_RANGE and (to_p.length() < 1.5 or direction.angle_to(to_p.normalized()) <= deg_to_rad(Tuning.NAILONG_GESTURE_HALF_DEG + 10.0))
	return false


# ===================== 招式入口（外部与测试均可直接 begin(id)） =====================

func begin(id: String) -> void:
	clear_warnings()
	current = id
	stage_timer = 0.0
	fired = false
	bounced = false
	_hit_player_this_move = false
	_traveled = 0.0
	_prev_traveled = 0.0
	_wave_fired_count = 0
	_volley_fired_count = 0
	_rest_tick = 0.0
	_afterimage_timer = 0.0
	_point_locked = false
	_visual_y_offset = 0.0
	_visual_scale_mult = Vector3.ONE
	_visual_tilt_z = 0.0
	_visual_lean_x = 0.0
	start = actor.global_position

	if id in INTERLUDES:
		_start_interlude(id)
		return

	# 更新选招历史与陈旧度
	last_move = id
	for m: String in MOVES:
		_move_staleness[m] = 0 if m == id else (int(_move_staleness.get(m, 0)) + 1)

	aim = _aim_point_with_prediction()
	var to_aim := Vector3(aim.x - start.x, 0.0, aim.z - start.z)
	direction = to_aim.normalized() if to_aim.length_squared() > 0.001 else _dir_to_player()
	_update_facing(direction)

	_boost = empowered
	empowered = false
	if is_instance_valid(caption):
		var prefix: String = "★ " if _boost else ""
		caption.text = prefix + String(MOVE_NAMES.get(id, id))
		caption.modulate = NailongAttacks.MILK_GOLD if _boost else Color.WHITE

	match id:
		"point":
			_start_point()
		"kick":
			_start_kick()
		"bridge":
			_start_bridge()
		"snake":
			_start_snake()
		"laugh_up":
			_start_laugh_up()
		"belly_laugh":
			_start_belly_laugh()
		"gesture":
			_start_gesture()
		"shy_wave":
			_start_shy_wave()
		_:
			_start_point()

	attack_started.emit(id)
	attack_stage_changed.emit(id, "windup")


# ===================== 穿插小动作（thumbs_up / think / lie_flat） =====================

func _start_interlude(id: String) -> void:
	stage = Stage.INTERLUDE
	stage_timer = 0.0
	_boost = false
	if is_instance_valid(caption):
		caption.text = String(MOVE_NAMES.get(id, id))
		caption.modulate = NailongAttacks.MILK_GOLD
	_set_pose_texture("moves/" + id)

	match id:
		"thumbs_up":
			stage_dur = _scaled_dur(Tuning.NAILONG_INTERLUDE_BUFF_SEC)
			empowered = true
			SFX.play("enemy_windup", 0.7, 1.35)
			FX.spawn_sparks(actor.global_position + Vector3(0.0, 2.2, 0.0), Vector3.UP, 16, NailongAttacks.MILK_GOLD)
			FX.spawn_popup(actor.global_position + Vector3(0.0, Tuning.NAILONG_HEIGHT + 0.3, 0.0), "点赞! 下招×1.5!", true, NailongAttacks.MILK_GOLD)
		"think":
			stage_dur = _scaled_dur(Tuning.NAILONG_INTERLUDE_BUFF_SEC)
			predictive = true
			SFX.play("enemy_windup", 0.5, 1.18)
			FX.spawn_popup(actor.global_position + Vector3(0.0, Tuning.NAILONG_HEIGHT + 0.3, 0.0), "深度思考？预判!", true, Color(0.55, 0.88, 1.0))
		"lie_flat":
			stage_dur = _scaled_dur(Tuning.NAILONG_INTERLUDE_REST_SEC)
			_rest_tick = 0.25
			if is_instance_valid(boss):
				boss.set("rest_damage", 0)
			FX.spawn_dust(actor.global_position, Vector3.UP, 10, Palette.RUBBLE_DUST, Vector3(1.4, 0.25, 0.8))
			FX.spawn_popup(actor.global_position + Vector3(0.0, 2.6, 0.0), "躺平回血 zzz", false, NailongAttacks.MILK_GOLD)

	attack_started.emit(id)
	attack_stage_changed.emit(id, "interlude")


func _step_interlude(delta: float) -> void:
	var p: float = clampf(stage_timer / maxf(stage_dur, 0.01), 0.0, 1.0)
	match current:
		"thumbs_up":
			var pop: float = sin(p * PI)
			_visual_scale_mult = Vector3(1.0 - 0.10 * pop + 0.18 * (1.0 - p), 1.0 + 0.16 * pop - 0.12 * (1.0 - p), 1.0)
			_visual_y_offset = pop * 0.45
			_visual_tilt_z = sin(p * TAU) * 0.10
		"think":
			_visual_scale_mult = Vector3(1.0 + 0.04 * sin(p * TAU), 1.0 - 0.04 * sin(p * TAU), 1.0)
			_visual_tilt_z = 0.15 * sin(p * PI)
			_visual_lean_x = -0.08 * sin(p * PI)
		"lie_flat":
			var breath: float = sin(_t * 6.5)
			_visual_scale_mult = Vector3(1.05 + 0.05 * breath, 0.94 - 0.05 * breath, 1.0)
			_rest_tick -= delta
			if _rest_tick <= 0.0:
				_rest_tick = Tuning.NAILONG_INTERLUDE_REST_TICK
				if is_instance_valid(boss):
					boss.call("heal_boss", Tuning.NAILONG_REST_HEAL)
				FX.spawn_popup(actor.global_position + Vector3(randf_range(-0.8, 0.8), 2.3, 0.0), "zzz +%d" % Tuning.NAILONG_REST_HEAL, false, Color(0.55, 1.0, 0.62))

	if stage_timer >= stage_dur:
		# 小动作结束不额外浪费回合，立刻接下一主招
		var finished: String = current
		current = ""
		stage = Stage.IDLE
		_visual_y_offset = 0.0
		_visual_scale_mult = Vector3.ONE
		_visual_tilt_z = 0.0
		_visual_lean_x = 0.0
		if is_instance_valid(caption):
			caption.text = ""
		cooldown = 0.12 if finished != "lie_flat" else 0.20


# ===================== 招式 1：就是你！（point） =====================

func _find_safe_dest(from_pos: Vector3, desired_pos: Vector3, clearance: float = 1.6) -> Vector3:
	var clamped: Vector3 = boss.call("clamp_position", desired_pos) as Vector3
	var w3d: World3D = actor.get_world_3d()
	if w3d == null:
		return clamped
	var start_p := Vector3(from_pos.x, from_pos.y + 1.1, from_pos.z)
	var end_p := Vector3(clamped.x, clamped.y + 1.1, clamped.z)
	if start_p.distance_squared_to(end_p) > 0.05:
		var q := PhysicsRayQueryParameters3D.create(start_p, end_p, 1)
		q.collide_with_areas = false
		q.collide_with_bodies = true
		var hit: Dictionary = w3d.direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			var hp: Vector3 = hit["position"] as Vector3
			var back_dir := Vector3(from_pos.x - clamped.x, 0.0, from_pos.z - clamped.z).normalized()
			return boss.call("clamp_position", Vector3(hp.x, clamped.y, hp.z) + back_dir * clearance) as Vector3
	return clamped


func _start_point() -> void:
	stage = Stage.WINDUP
	stage_dur = _scaled_dur(Tuning.NAILONG_POINT_WINDUP_SEC)
	aim = _find_safe_dest(actor.global_position, aim, 1.8)
	_set_pose_texture(idle_texture)
	SFX.play("enemy_windup", 0.9, 1.05)

	var parent_3d: Node3D = _vfx_parent()
	if is_instance_valid(parent_3d):
		var warn := MaodieAttacks.BossCircleWarningNode.new()
		warn.name = "NailongPointWarn"
		parent_3d.add_child(warn)
		var gy: float = FX.sample_ground_y(aim, Tuning.BLOCK_ROAD_Y)
		warn.global_position = Vector3(aim.x, gy + 0.06, aim.z)
		warn.setup_circle(Tuning.NAILONG_SLAM_RADIUS, stage_dur, NailongAttacks.WARN_RED, true)
		_active_warnings.append(warn)


func _step_point_windup(delta: float) -> void:
	var p: float = clampf(stage_timer / maxf(stage_dur, 0.01), 0.0, 1.0)
	if p < Tuning.NAILONG_POINT_TRACK_RATIO and is_instance_valid(player):
		var desired: Vector3 = _find_safe_dest(actor.global_position, player.global_position, 1.8)
		aim = aim.lerp(desired, clampf(delta * 4.2, 0.0, 1.0))
		if not _active_warnings.is_empty() and is_instance_valid(_active_warnings[0]):
			var gy: float = FX.sample_ground_y(aim, Tuning.BLOCK_ROAD_Y)
			_active_warnings[0].global_position = Vector3(aim.x, gy + 0.06, aim.z)
	else:
		_point_locked = true

	var crouch_end: float = Tuning.NAILONG_POINT_CROUCH_RATIO
	if p < crouch_end:
		# 地面蓄力深压扁 + 后仰
		var cp: float = p / maxf(crouch_end, 0.01)
		_visual_scale_mult = Vector3(lerpf(1.0, 1.32, cp), lerpf(1.0, 0.68, cp), 1.0)
		_visual_lean_x = lerpf(0.0, -0.18, cp)
		_visual_y_offset = 0.0
	else:
		# 起跳弧线 + 纵向拉伸 + 空中残影
		var air_p: float = (p - crouch_end) / maxf(1.0 - crouch_end, 0.01)
		if air_p < 0.08 and _visual_y_offset <= 0.05:
			SFX.play("bomb_jump_whoosh", 1.5, 0.92)
			FX.spawn_dust(start, Vector3.UP, 16, Palette.RUBBLE_DUST, Vector3(1.2, 0.3, 1.2))
			NaiFx.crown(start, 1.7, 0.8)
		var horiz_p: float = clampf(air_p / 0.78, 0.0, 1.0)
		actor.global_position = start.lerp(aim, horiz_p)
		if air_p < 0.68:
			var up_p: float = air_p / 0.68
			_visual_y_offset = sin(up_p * PI * 0.5) * Tuning.NAILONG_POINT_JUMP_HEIGHT
			_visual_scale_mult = Vector3(0.78, 1.32, 1.0)
			_visual_lean_x = -0.10
		else:
			var fall_p: float = (air_p - 0.68) / 0.32
			actor.global_position = aim
			_visual_y_offset = lerpf(Tuning.NAILONG_POINT_JUMP_HEIGHT, 0.0, fall_p * fall_p)
			_visual_scale_mult = Vector3(0.84, 1.24, 1.0)
			_visual_lean_x = 0.22
		_afterimage_timer -= delta
		if _afterimage_timer <= 0.0:
			_afterimage_timer = Tuning.NAILONG_AFTERIMAGE_INTERVAL * 1.15
			_spawn_afterimage()

	if p >= 1.0:
		_execute_point_slam()


func _execute_point_slam() -> void:
	clear_warnings()
	stage = Stage.ACTIVE
	stage_timer = 0.0
	stage_dur = _scaled_dur(Tuning.NAILONG_POINT_ACTIVE_SEC)
	actor.global_position = aim
	_visual_y_offset = 0.0
	_visual_scale_mult = Vector3(1.44, 0.56, 1.0)
	_visual_lean_x = 0.16

	SFX.play("sledge_slam", 2.2, 0.85)
	FX.add_trauma(0.76)
	MaodieAttacks.spawn_boss_ring(aim, Tuning.NAILONG_SLAM_RADIUS * 1.15, NailongAttacks.WARN_RED, 0.38)
	MaodieAttacks.spawn_boss_ring(aim, Tuning.NAILONG_SLAM_RADIUS * 0.85, NailongAttacks.MILK_GOLD, 0.30)
	FX.spawn_dust(aim, Vector3.UP, 30, Palette.RUBBLE_DUST, Vector3(1.9, 0.45, 1.9))
	FX.spawn_sparks(aim + Vector3(0.0, 0.5, 0.0), Vector3.UP, 26, NailongAttacks.MILK_GOLD)
	NaiFx.slam(aim, Tuning.NAILONG_SLAM_RADIUS)
	if not NaiFx.on():
		FX.spawn_scorch_decal(aim, Tuning.NAILONG_SLAM_RADIUS * 0.78)
	for i: int in range(0 if NaiFx.on() else 10):
		var ang: float = TAU * float(i) / 10.0 + randf_range(-0.15, 0.15)
		var out_d := Vector3(cos(ang), 0.0, sin(ang))
		FX.spawn_debris(
			aim + out_d * randf_range(0.5, 1.2) + Vector3(0.0, 0.35, 0.0),
			Debris3D.Kind.WOOD_CHIP,
			Vector3(0.32, 0.24, 0.32),
			Palette.WALL_BRICK_DUST,
			out_d * randf_range(3.8, 7.6) + Vector3(0.0, randf_range(3.6, 6.8), 0.0),
			Vector3(randf_range(-9.0, 9.0), randf_range(-9.0, 9.0), randf_range(-9.0, 9.0))
		)

	# 严格预警内判定：仅玩家站在亮红圆形预警内才受伤
	if not _hit_player_this_move and is_instance_valid(player):
		if NailongAttacks.point_in_circle_xz(player.global_position, aim, Tuning.NAILONG_SLAM_RADIUS):
			_apply_hit_to_player(_calc_damage(Tuning.NAILONG_POINT_DAMAGE), aim, Tuning.NAILONG_POINT_KNOCKBACK, "nailong_point")

	if is_instance_valid(boss) and int(boss.get("form")) == 4:
		boss.call("spawn_hazard", aim, true)

	_emit_impact()
	attack_stage_changed.emit(current, "active")


# ===================== 招式 2：奶蛙飞踢（kick，ChargeLineWarningNode + 胶囊判定 + 墙面反弹） =====================

func _compute_clear_line_len(origin: Vector3, dir_xz: Vector3, max_dist: float) -> float:
	var best_len: float = max_dist
	var w3d: World3D = actor.get_world_3d()
	if w3d != null:
		var q := PhysicsRayQueryParameters3D.create(origin + Vector3.UP, origin + dir_xz * max_dist + Vector3.UP, 1)
		q.collide_with_areas = false
		q.collide_with_bodies = true
		var wall: Dictionary = w3d.direct_space_state.intersect_ray(q)
		if not wall.is_empty():
			var hit_p: Vector3 = wall["position"] as Vector3
			best_len = minf(best_len, maxf(2.2, Vector2(hit_p.x - origin.x, hit_p.z - origin.z).length() - 0.6))
	# 同样按竞技场边界截断，保证红条不出界
	var steps: int = 24
	for i: int in range(1, steps + 1):
		var d: float = best_len * float(i) / float(steps)
		var probe: Vector3 = origin + dir_xz * d
		if is_instance_valid(boss) and not bool(boss.call("inside_arena", probe)):
			best_len = maxf(2.2, best_len * float(i - 1) / float(steps))
			break
	return best_len


func _spawn_charge_line_warning(origin: Vector3, dir_xz: Vector3, width: float, length: float, dur: float) -> void:
	var parent_3d: Node3D = _vfx_parent()
	if not is_instance_valid(parent_3d):
		return
	var warn := MaodieAttacks.ChargeLineWarningNode.new()
	warn.name = "NailongKickWarn"
	var gy: float = FX.sample_ground_y(origin, Tuning.BLOCK_ROAD_Y)
	warn.position = Vector3(origin.x, gy + 0.06, origin.z)
	warn.setup_line(width, length, dir_xz, dur)
	parent_3d.add_child(warn)
	_active_warnings.append(warn)


func _start_kick() -> void:
	stage = Stage.WINDUP
	stage_dur = _scaled_dur(Tuning.NAILONG_KICK_WINDUP_SEC)
	_set_pose_texture("moves/kick")
	_seg_start = actor.global_position
	_seg_len = _compute_clear_line_len(_seg_start, direction, Tuning.NAILONG_KICK_DIST)
	_traveled = 0.0
	_prev_traveled = 0.0
	_next_hazard_dist = 1.6
	SFX.play("enemy_windup", 1.0, 0.90)
	_spawn_charge_line_warning(_seg_start, direction, Tuning.NAILONG_KICK_WIDTH, _seg_len, stage_dur)


func _step_kick_windup() -> void:
	var p: float = clampf(stage_timer / maxf(stage_dur, 0.01), 0.0, 1.0)
	var sign_x: float = -1.0 if _facing_left else 1.0
	_visual_scale_mult = Vector3(lerpf(1.0, 1.24, p), lerpf(1.0, 0.78, p), 1.0)
	_visual_tilt_z = lerpf(0.0, 0.24 * sign_x, p)
	_visual_lean_x = lerpf(0.0, -0.14, p)
	if p >= 1.0:
		_begin_kick_dash()


func _begin_kick_dash() -> void:
	clear_warnings()
	stage = Stage.ACTIVE
	stage_timer = 0.0
	_traveled = 0.0
	_prev_traveled = 0.0
	_next_hazard_dist = 1.6
	var sign_x: float = -1.0 if _facing_left else 1.0
	_visual_scale_mult = Vector3(1.26, 0.84, 1.0)
	_visual_tilt_z = -0.26 * sign_x
	_visual_lean_x = 0.14

	SFX.play("dash_whoosh", 1.9, 0.82 if not bounced else 1.08)
	NaiFx.crown(actor.global_position, 2.0, 0.9, NaiFx.MILK, -direction, 1.0)
	FX.add_trauma(0.36)
	FX.spawn_dust(actor.global_position, -direction, 20, Palette.RUBBLE_DUST, Vector3(1.1, 0.45, 1.1))
	if bounced:
		FX.spawn_popup(actor.global_position + Vector3(0.0, 4.3, 0.0), "反弹飞踢!!", true, NailongAttacks.WARN_RED)
	if not bounced:
		_emit_impact()
		attack_stage_changed.emit(current, "active")


func _step_kick_active(delta: float) -> void:
	var spd: float = Tuning.NAILONG_KICK_DASH_SPEED * speed_scale
	var step_d: float = spd * delta
	var prev_pos: Vector3 = actor.global_position
	var candidate: Vector3 = prev_pos + direction * step_d
	var hit_wall: bool = false
	var wall_normal: Vector3 = -direction

	var w3d: World3D = actor.get_world_3d()
	if w3d != null:
		var q := PhysicsRayQueryParameters3D.create(prev_pos + Vector3.UP, candidate + direction * 0.9 + Vector3.UP, 1)
		q.collide_with_areas = false
		q.collide_with_bodies = true
		var wall: Dictionary = w3d.direct_space_state.intersect_ray(q)
		if not wall.is_empty():
			hit_wall = true
			wall_normal = Vector3((wall["normal"] as Vector3).x, 0.0, (wall["normal"] as Vector3).z).normalized()
			if wall_normal.length_squared() < 0.01:
				wall_normal = -direction

	if not hit_wall and is_instance_valid(boss) and not bool(boss.call("inside_arena", candidate)):
		hit_wall = true
		var clamped: Vector3 = boss.call("clamp_position", candidate) as Vector3
		var push_in := Vector3(clamped.x - candidate.x, 0.0, clamped.z - candidate.z)
		wall_normal = push_in.normalized() if push_in.length_squared() > 0.001 else -direction

	var next_pos: Vector3 = prev_pos if hit_wall else (boss.call("clamp_position", candidate) as Vector3)
	var moved: float = Vector2(next_pos.x - prev_pos.x, next_pos.z - prev_pos.z).length()
	actor.global_position = next_pos
	_prev_traveled = _traveled
	_traveled += maxf(moved, step_d * 0.35)

	# 沿路径残影 + 尘土 + 恶魔火地面
	_afterimage_timer -= delta
	if _afterimage_timer <= 0.0:
		_afterimage_timer = Tuning.NAILONG_AFTERIMAGE_INTERVAL
		_spawn_afterimage()
		FX.spawn_dust(actor.global_position, -direction, 5, Palette.RUBBLE_DUST, Vector3(0.7, 0.3, 0.7))

	if is_instance_valid(boss) and int(boss.get("form")) == 4 and _traveled >= _next_hazard_dist:
		_next_hazard_dist += Tuning.NAILONG_SNAKE_HAZARD_STEP
		boss.call("spawn_hazard", actor.global_position, true)

	# 严格沿冲刺胶囊体判定（与 ChargeLineWarningNode 同宽），本招最多命中一次
	if not _hit_player_this_move and is_instance_valid(player):
		if NailongAttacks.point_in_capsule_xz(player.global_position, _seg_start, actor.global_position, Tuning.NAILONG_KICK_WIDTH * 0.5):
			_apply_hit_to_player(_calc_damage(Tuning.NAILONG_KICK_DAMAGE), actor.global_position, Tuning.NAILONG_KICK_KNOCKBACK, "nailong_kick", direction)

	if hit_wall and not bounced:
		bounced = true
		FX.spawn_sparks(actor.global_position + Vector3.UP * 1.4, wall_normal, 18, NailongAttacks.MILK_GOLD)
		NaiFx.crown(actor.global_position, 2.6, 1.6, NaiFx.MILK, wall_normal, 1.2)
		FX.add_trauma(0.45)
		SFX.play("dash_bonk", 1.4, 1.05)
		direction = direction.bounce(wall_normal)
		direction.y = 0.0
		if direction.length_squared() < 0.01:
			direction = _dir_to_player()
		else:
			direction = direction.normalized()
		_update_facing(direction)
		_seg_start = actor.global_position
		_seg_len = _compute_clear_line_len(_seg_start, direction, Tuning.NAILONG_KICK_BOUNCE_DIST)
		stage = Stage.BOUNCE_WINDUP
		stage_timer = 0.0
		stage_dur = _scaled_dur(Tuning.NAILONG_KICK_BOUNCE_WINDUP_SEC)
		_spawn_charge_line_warning(_seg_start, direction, Tuning.NAILONG_KICK_WIDTH, _seg_len, stage_dur)
		return

	if hit_wall or _traveled >= _seg_len:
		_enter_recovery(Tuning.NAILONG_KICK_RECOVERY_SEC)


# ===================== 招式 3：下腰倒爬（bridge，长方形预警 + 精确长方形判定） =====================

func _start_bridge() -> void:
	stage = Stage.WINDUP
	stage_dur = _scaled_dur(Tuning.NAILONG_BRIDGE_WINDUP_SEC)
	_set_pose_texture("moves/bridge")
	_seg_len = _compute_clear_line_len(start, direction, Tuning.NAILONG_BRIDGE_DIST)
	_traveled = 0.0
	_prev_traveled = 0.0
	_next_hazard_dist = 1.8
	SFX.play("enemy_windup", 1.0, 0.78)

	var parent_3d: Node3D = _vfx_parent()
	if is_instance_valid(parent_3d):
		var warn := NailongAttacks.RectWarningNode.new()
		warn.name = "NailongBridgeWarn"
		var gy: float = FX.sample_ground_y(start, Tuning.BLOCK_ROAD_Y)
		warn.position = Vector3(start.x, gy + 0.06, start.z)
		warn.setup_rect(Tuning.NAILONG_BRIDGE_WIDTH, _seg_len, direction, stage_dur, NailongAttacks.WARN_RED)
		parent_3d.add_child(warn)
		_active_warnings.append(warn)


func _step_bridge_windup() -> void:
	var p: float = clampf(stage_timer / maxf(stage_dur, 0.01), 0.0, 1.0)
	_visual_scale_mult = Vector3(lerpf(1.0, 1.24, p), lerpf(1.0, 0.74, p), 1.0)
	_visual_lean_x = lerpf(0.0, -0.18, p)
	_visual_tilt_z = sin(_t * 32.0) * 0.08 * p
	if p >= 1.0:
		_begin_bridge_crawl()


func _begin_bridge_crawl() -> void:
	clear_warnings()
	stage = Stage.ACTIVE
	stage_timer = 0.0
	_traveled = 0.0
	_prev_traveled = 0.0
	SFX.play("dash_whoosh", 1.8, 0.68)
	FX.add_trauma(0.38)
	FX.spawn_dust(actor.global_position, -direction, 22, Palette.RUBBLE_DUST, Vector3(1.5, 0.4, 1.5))
	pass  # 招式名已由头顶字条显示，去掉重复弹字（Claude 2026-12-15）
	_emit_impact()
	attack_stage_changed.emit(current, "active")


func _step_bridge_active(delta: float) -> void:
	var spd: float = Tuning.NAILONG_BRIDGE_DASH_SPEED * speed_scale
	var step_d: float = spd * delta
	_prev_traveled = _traveled
	_traveled = minf(_seg_len, _traveled + step_d)
	var next_pos: Vector3 = boss.call("clamp_position", start + direction * _traveled) as Vector3
	var w3d: World3D = actor.get_world_3d()
	if w3d != null:
		var q := PhysicsRayQueryParameters3D.create(actor.global_position + Vector3.UP, next_pos + direction * 1.1 + Vector3.UP, 1)
		q.collide_with_areas = false
		q.collide_with_bodies = true
		if not w3d.direct_space_state.intersect_ray(q).is_empty():
			FX.spawn_sparks(actor.global_position + Vector3.UP, -direction, 10, NailongAttacks.MILK_GOLD)
			_visual_y_offset = 0.0
			_enter_recovery(Tuning.NAILONG_BRIDGE_RECOVERY_SEC)
			return
	actor.global_position = next_pos

	# 诡异快速倒爬的律动摇摆与压扁弹跳
	var scuttle: float = sin(_t * 36.0)
	_visual_scale_mult = Vector3(1.12 + 0.10 * scuttle, 0.88 - 0.08 * scuttle, 1.0)
	_visual_tilt_z = scuttle * 0.18
	_visual_lean_x = 0.12
	_visual_y_offset = absf(scuttle) * 0.22

	_afterimage_timer -= delta
	if _afterimage_timer <= 0.0:
		_afterimage_timer = Tuning.NAILONG_AFTERIMAGE_INTERVAL * 0.9
		_spawn_afterimage()
		FX.spawn_dust(actor.global_position, -direction, 6, Palette.RUBBLE_DUST, Vector3(1.2, 0.25, 0.8))

	if is_instance_valid(boss) and int(boss.get("form")) == 4 and _traveled >= _next_hazard_dist:
		_next_hazard_dist += Tuning.NAILONG_SNAKE_HAZARD_STEP
		boss.call("spawn_hazard", actor.global_position, true)

	# 严格长方形预警区域内判定（随推进段扫过），本招最多命中一次
	if not _hit_player_this_move and is_instance_valid(player):
		var sweep_start: float = maxf(0.0, _prev_traveled - 0.9)
		if NailongAttacks.point_in_rect_xz(player.global_position, start, direction, Tuning.NAILONG_BRIDGE_WIDTH, sweep_start, _traveled + 0.35):
			_apply_hit_to_player(_calc_damage(Tuning.NAILONG_BRIDGE_DAMAGE), actor.global_position, Tuning.NAILONG_BRIDGE_KNOCKBACK, "nailong_bridge", direction)

	if _traveled >= _seg_len:
		_visual_y_offset = 0.0
		_enter_recovery(Tuning.NAILONG_BRIDGE_RECOVERY_SEC)


# ===================== 招式 4：蛇形扭动（snake，波浪路径预警 + 沿路径判定） =====================

func _start_snake() -> void:
	stage = Stage.WINDUP
	stage_dur = _scaled_dur(Tuning.NAILONG_SNAKE_WINDUP_SEC)
	_set_pose_texture("moves/snake")
	_seg_len = _compute_clear_line_len(start, direction, Tuning.NAILONG_SNAKE_DIST)
	_traveled = 0.0
	_prev_traveled = 0.0
	_next_hazard_dist = 1.4
	SFX.play("enemy_windup", 0.9, 1.12)

	var parent_3d: Node3D = _vfx_parent()
	if is_instance_valid(parent_3d):
		var warn := NailongAttacks.WavePathWarningNode.new()
		warn.name = "NailongSnakeWarn"
		var gy: float = FX.sample_ground_y(start, Tuning.BLOCK_ROAD_Y)
		warn.position = Vector3(start.x, gy + 0.06, start.z)
		warn.setup_wave_path(
			_seg_len,
			Tuning.NAILONG_SNAKE_WIDTH,
			direction,
			Tuning.NAILONG_SNAKE_WAVE_FREQ,
			Tuning.NAILONG_SNAKE_WAVE_AMP,
			stage_dur,
			NailongAttacks.WARN_RED
		)
		parent_3d.add_child(warn)
		_active_warnings.append(warn)


func _step_snake_windup() -> void:
	var p: float = clampf(stage_timer / maxf(stage_dur, 0.01), 0.0, 1.0)
	_visual_scale_mult = Vector3(lerpf(1.0, 1.24, p), lerpf(1.0, 0.78, p), 1.0)
	_visual_tilt_z = sin(_t * 26.0) * 0.24 * p
	_visual_lean_x = -0.10 * p
	if p >= 1.0:
		_begin_snake_slither()


func _begin_snake_slither() -> void:
	clear_warnings()
	stage = Stage.ACTIVE
	stage_timer = 0.0
	_traveled = 0.0
	_prev_traveled = 0.0
	_next_hazard_dist = 1.4
	SFX.play("dash_whoosh", 1.6, 1.15)
	FX.add_trauma(0.32)
	FX.spawn_dust(actor.global_position, -direction, 16, Palette.RUBBLE_DUST, Vector3(1.1, 0.35, 1.1))
	pass  # 招式名已由头顶字条显示，去掉重复弹字（Claude 2026-12-15）
	_emit_impact()
	attack_stage_changed.emit(current, "active")


func _step_snake_active(delta: float) -> void:
	var spd: float = Tuning.NAILONG_SNAKE_DASH_SPEED * speed_scale
	_prev_traveled = _traveled
	_traveled = minf(_seg_len, _traveled + spd * delta)
	var raw_pos: Vector3 = NailongAttacks.wave_point(start, direction, _traveled, Tuning.NAILONG_SNAKE_WAVE_FREQ, Tuning.NAILONG_SNAKE_WAVE_AMP)
	var next_pos: Vector3 = boss.call("clamp_position", raw_pos) as Vector3
	var w3d: World3D = actor.get_world_3d()
	if w3d != null and actor.global_position.distance_squared_to(next_pos) > 0.01:
		var move_dir := Vector3(next_pos.x - actor.global_position.x, 0.0, next_pos.z - actor.global_position.z).normalized()
		var q := PhysicsRayQueryParameters3D.create(actor.global_position + Vector3.UP, next_pos + move_dir * 0.9 + Vector3.UP, 1)
		q.collide_with_areas = false
		q.collide_with_bodies = true
		if not w3d.direct_space_state.intersect_ray(q).is_empty():
			_enter_recovery(Tuning.NAILONG_SNAKE_RECOVERY_SEC)
			return
	actor.global_position = next_pos

	var wave_slope: float = cos(_traveled * Tuning.NAILONG_SNAKE_WAVE_FREQ)
	_visual_scale_mult = Vector3(1.14 + 0.08 * absf(wave_slope), 0.90, 1.0)
	_visual_tilt_z = wave_slope * 0.30
	_visual_lean_x = 0.10

	_afterimage_timer -= delta
	if _afterimage_timer <= 0.0:
		_afterimage_timer = Tuning.NAILONG_AFTERIMAGE_INTERVAL
		_spawn_afterimage()

	if _traveled >= _next_hazard_dist:
		_next_hazard_dist += Tuning.NAILONG_SNAKE_HAZARD_STEP
		if is_instance_valid(boss):
			boss.call("spawn_hazard", actor.global_position, int(boss.get("form")) == 4)

	# 严格沿波浪预警路径判定，本招最多命中一次
	if not _hit_player_this_move and is_instance_valid(player):
		var s0: float = maxf(0.0, _prev_traveled - 0.7)
		if NailongAttacks.point_in_wave_xz(
			player.global_position,
			start,
			direction,
			s0,
			_traveled,
			Tuning.NAILONG_SNAKE_WAVE_FREQ,
			Tuning.NAILONG_SNAKE_WAVE_AMP,
			Tuning.NAILONG_SNAKE_WIDTH * 0.5
		):
			_apply_hit_to_player(_calc_damage(Tuning.NAILONG_SNAKE_DAMAGE), actor.global_position, Tuning.NAILONG_SNAKE_KNOCKBACK, "nailong_snake", direction)

	if _traveled >= _seg_len:
		_enter_recovery(Tuning.NAILONG_SNAKE_RECOVERY_SEC)


# ===================== 招式 5：仰天大笑（laugh_up，双圈预警 + 3 圈扩散笑声波） =====================

func _start_laugh_up() -> void:
	stage = Stage.WINDUP
	stage_dur = _scaled_dur(Tuning.NAILONG_LAUGH_WINDUP_SEC)
	_set_pose_texture("anim/laugh_up_0")
	_wave_fired_count = 0
	SFX.play("enemy_windup", 1.1, 0.85)
	SFX.play("nailong_laugh_short", 1.5, 0.95)

	var parent_3d: Node3D = _vfx_parent()
	if is_instance_valid(parent_3d):
		var gy: float = FX.sample_ground_y(actor.global_position, Tuning.BLOCK_ROAD_Y)
		var w1 := MaodieAttacks.BossCircleWarningNode.new()
		w1.name = "NailongLaughWarnInner"
		w1.position = Vector3(actor.global_position.x, gy + 0.06, actor.global_position.z)
		w1.setup_circle(Tuning.NAILONG_LAUGH_WARN_INNER, stage_dur, NailongAttacks.WARN_RED, false)
		parent_3d.add_child(w1)
		_active_warnings.append(w1)

		var w2 := MaodieAttacks.BossCircleWarningNode.new()
		w2.name = "NailongLaughWarnOuter"
		w2.position = Vector3(actor.global_position.x, gy + 0.08, actor.global_position.z)
		w2.setup_circle(Tuning.NAILONG_LAUGH_WARN_OUTER, stage_dur, NailongAttacks.MILK_GOLD, false)
		parent_3d.add_child(w2)
		_active_warnings.append(w2)


func _step_laugh_windup() -> void:
	var p: float = clampf(stage_timer / maxf(stage_dur, 0.01), 0.0, 1.0)
	var fi: int = 0 if p < 0.5 else 1
	_set_pose_texture("anim/laugh_up_%d" % fi)
	_visual_scale_mult = Vector3(lerpf(1.0, 1.24, p), lerpf(1.0, 0.84, p), 1.0)
	_visual_lean_x = lerpf(0.0, -0.24, p)
	if p >= 1.0:
		clear_warnings()
		stage = Stage.ACTIVE
		stage_timer = 0.0
		stage_dur = _scaled_dur(Tuning.NAILONG_LAUGH_ACTIVE_SEC)
		_wave_fired_count = 0
		_fire_laugh_wave()
		_emit_impact()
		attack_stage_changed.emit(current, "active")


func _fire_laugh_wave() -> void:
	_wave_fired_count += 1
	var col: Color = NailongAttacks.WARN_RED if (_wave_fired_count % 2 == 1) else NailongAttacks.MILK_GOLD
	NailongVisual.wave(_vfx_parent(), actor.global_position, Tuning.NAILONG_LAUGH_RADIUS, _calc_damage(Tuning.NAILONG_LAUGH_DAMAGE), col)
	SFX.play("maodie_roar", 1.5, 1.15 + float(_wave_fired_count) * 0.08)
	FX.add_trauma(0.45)
	FX.spawn_sparks(actor.global_position + Vector3(0.0, 2.2, 0.0), Vector3.UP, 22, col)
	if NaiFx.on():
		NaiFx.shout(actor.global_position + Vector3(0.0, 3.4, -1.6), "哈", Color("#ffc21f") if _wave_fired_count % 2 == 0 else Color("#e2401f"), 1.7 + 0.45 * _wave_fired_count)
		_visual_scale_mult = Vector3(0.86, 1.30, 1.0)
		return
	var txt: String = "哈哈哈！！" if _wave_fired_count == 1 else ("哈哈哈哈！" if _wave_fired_count == 2 else "嘎哈哈哈！！")
	FX.spawn_popup(actor.global_position + Vector3(randf_range(-0.7, 0.7), Tuning.NAILONG_HEIGHT + 0.3, 0.0), txt, true, col)
	_visual_scale_mult = Vector3(1.24, 1.14, 1.0)


func _step_laugh_active(delta: float) -> void:
	_play_anim_frame("laugh_up", stage_timer, 1.1)
	_visual_scale_mult = _visual_scale_mult.lerp(Vector3(1.06, 1.06, 1.0), clampf(delta * 8.0, 0.0, 1.0))
	_visual_lean_x = -0.18 + sin(_t * 18.0) * 0.08
	var interval: float = stage_dur / float(maxi(1, Tuning.NAILONG_LAUGH_WAVE_COUNT))
	if _wave_fired_count < Tuning.NAILONG_LAUGH_WAVE_COUNT and stage_timer >= float(_wave_fired_count) * interval:
		_fire_laugh_wave()
	if stage_timer >= stage_dur:
		_enter_recovery(Tuning.NAILONG_LAUGH_RECOVERY_SEC)


# ===================== 招式 6：捧腹大笑（belly_laugh，蓄力震波 + 长喘气输出窗口） =====================

func _start_belly_laugh() -> void:
	stage = Stage.WINDUP
	stage_dur = _scaled_dur(Tuning.NAILONG_BELLY_WINDUP_SEC)
	laugh_clock = 0.0
	_set_pose_texture("anim/belly_laugh_0")
	SFX.play("enemy_windup", 0.8, 1.15)
	SFX.play("nailong_laugh_long", 1.5, 1.0)

	var parent_3d: Node3D = _vfx_parent()
	if is_instance_valid(parent_3d):
		var gy: float = FX.sample_ground_y(actor.global_position, Tuning.BLOCK_ROAD_Y)
		var warn := MaodieAttacks.BossCircleWarningNode.new()
		warn.name = "NailongBellyWarn"
		warn.position = Vector3(actor.global_position.x, gy + 0.06, actor.global_position.z)
		warn.setup_circle(Tuning.NAILONG_BELLY_WARN_RADIUS, stage_dur, NailongAttacks.WARN_RED, false)
		parent_3d.add_child(warn)
		_active_warnings.append(warn)


func _step_belly_windup() -> void:
	var p: float = clampf(stage_timer / maxf(stage_dur, 0.01), 0.0, 1.0)
	var fi: int = 0 if p < 0.5 else 1
	_set_pose_texture("anim/belly_laugh_%d" % fi)
	_visual_scale_mult = Vector3(lerpf(1.0, 1.28, p), lerpf(1.0, 0.76, p), 1.0)
	_visual_tilt_z = sin(_t * 30.0) * 0.10 * p
	if p >= 1.0:
		clear_warnings()
		stage = Stage.ACTIVE
		stage_timer = 0.0
		stage_dur = _scaled_dur(Tuning.NAILONG_BELLY_ACTIVE_SEC)
		NailongVisual.wave(_vfx_parent(), actor.global_position, Tuning.NAILONG_BELLY_WAVE_RADIUS, _calc_damage(Tuning.NAILONG_BELLY_DAMAGE), NailongAttacks.MILK_GOLD)
		SFX.play("maodie_roar", 1.3, 1.25)
		FX.add_trauma(0.38)
		FX.spawn_sparks(actor.global_position + Vector3(0.0, 2.0, 0.0), Vector3.UP, 20, NailongAttacks.MILK_GOLD)
		if NaiFx.on():
			for i: int in range(3):
				NaiFx.shout(actor.global_position + Vector3((i - 1) * 1.5, 3.0 + 0.5 * float(i == 1), -1.4), "哈", Color("#ffc21f"), 1.5)
		else:
			FX.spawn_popup(actor.global_position + Vector3(0.0, Tuning.NAILONG_HEIGHT + 0.3, 0.0), "哈哈哈哈！", true, NailongAttacks.MILK_GOLD)
		_visual_scale_mult = Vector3(1.22, 1.16, 1.0)
		_emit_impact()
		attack_stage_changed.emit(current, "active")


func _step_belly_active(delta: float) -> void:
	_play_anim_frame("belly_laugh", stage_timer, 1.0)
	_visual_scale_mult = _visual_scale_mult.lerp(Vector3.ONE, clampf(delta * 8.0, 0.0, 1.0))
	_visual_y_offset = absf(sin(stage_timer * 14.0)) * 0.35
	if stage_timer >= stage_dur:
		_visual_y_offset = 0.0
		if is_instance_valid(caption):
			caption.text = "捧腹大笑 · 破绽！"
			caption.modulate = Color(0.55, 1.0, 0.65)
		_enter_recovery(Tuning.NAILONG_BELLY_RECOVERY_SEC, true)


# ===================== 招式 7：比划比划（gesture，扇形+瞄准线预警 + 两轮弹幕） =====================

func _start_gesture() -> void:
	stage = Stage.WINDUP
	stage_dur = _scaled_dur(Tuning.NAILONG_GESTURE_WINDUP_SEC)
	_set_pose_texture("moves/gesture")
	_volley_fired_count = 0
	SFX.play("enemy_windup", 0.9, 1.22)

	var parent_3d: Node3D = _vfx_parent()
	if is_instance_valid(parent_3d):
		var gy: float = FX.sample_ground_y(actor.global_position, Tuning.BLOCK_ROAD_Y)
		var warn := NailongAttacks.AimFanWarningNode.new()
		warn.name = "NailongGestureWarn"
		warn.position = Vector3(actor.global_position.x, gy + 0.07, actor.global_position.z)
		warn.setup_aim_fan(
			Tuning.NAILONG_GESTURE_RANGE,
			Tuning.NAILONG_GESTURE_HALF_DEG,
			direction,
			Tuning.NAILONG_GESTURE_BULLETS_PER_VOLLEY,
			stage_dur,
			NailongAttacks.WARN_RED
		)
		parent_3d.add_child(warn)
		_active_warnings.append(warn)


func _step_gesture_windup() -> void:
	var p: float = clampf(stage_timer / maxf(stage_dur, 0.01), 0.0, 1.0)
	var sign_x: float = -1.0 if _facing_left else 1.0
	_visual_scale_mult = Vector3(lerpf(1.0, 0.88, p), lerpf(1.0, 1.15, p), 1.0)
	_visual_tilt_z = lerpf(0.0, 0.16 * sign_x, p)
	_visual_lean_x = lerpf(0.0, -0.14, p)
	if p >= 1.0:
		clear_warnings()
		stage = Stage.ACTIVE
		stage_timer = 0.0
		stage_dur = _scaled_dur(Tuning.NAILONG_GESTURE_ACTIVE_SEC)
		_volley_fired_count = 0
		_fire_gesture_volley()
		_emit_impact()
		attack_stage_changed.emit(current, "active")


func _fire_gesture_volley() -> void:
	_volley_fired_count += 1
	var count: int = Tuning.NAILONG_GESTURE_BULLETS_PER_VOLLEY
	var base_yaw: float = atan2(direction.x, direction.z)
	var half_rad: float = deg_to_rad(Tuning.NAILONG_GESTURE_HALF_DEG)
	var stagger_offset: float = 0.0 if (_volley_fired_count % 2 == 1) else (half_rad / float(maxi(2, count)))
	var dmg: int = _calc_damage(Tuning.NAILONG_GESTURE_DAMAGE)
	var bullet_script: GDScript = preload("res://boss/nailong_projectile.gd")
	var parent_3d: Node3D = _vfx_parent()

	for i: int in range(count):
		var frac: float = 0.0 if count == 1 else lerpf(-1.0, 1.0, float(i) / float(count - 1))
		var ang: float = base_yaw + frac * half_rad + stagger_offset
		var b_dir := Vector3(sin(ang), 0.0, cos(ang))
		var bullet: Node3D = bullet_script.new() as Node3D
		parent_3d.add_child(bullet)
		bullet.setup(actor.global_position + Vector3(0.0, 1.15, 0.0) + b_dir * 0.9, b_dir, boss, dmg)

	SFX.play("maodie_hiss", 1.3, 1.25 + float(_volley_fired_count) * 0.1)
	FX.add_trauma(0.28)
	if NaiFx.on():
		NaiFx.crown(actor.global_position + direction * 0.8, 2.6, 1.2, NaiFx.MILK, direction, deg_to_rad(Tuning.NAILONG_GESTURE_HALF_DEG), 0.4)
	else:
		FX.spawn_sparks(actor.global_position + direction * 1.4 + Vector3(0.0, 1.6, 0.0), direction, 18, NailongAttacks.MILK_GOLD)
	if _volley_fired_count == 1:
		pass  # 招式名已由头顶字条显示，去掉重复弹字（Claude 2026-12-15）
	var sign_x: float = -1.0 if _facing_left else 1.0
	_visual_scale_mult = Vector3(1.20, 0.86, 1.0)
	_visual_tilt_z = -0.18 * sign_x
	_visual_lean_x = 0.16


func _step_gesture_active(delta: float) -> void:
	_visual_scale_mult = _visual_scale_mult.lerp(Vector3.ONE, clampf(delta * 11.0, 0.0, 1.0))
	_visual_tilt_z = lerpf(_visual_tilt_z, 0.0, clampf(delta * 10.0, 0.0, 1.0))
	var gap: float = stage_dur / float(maxi(1, Tuning.NAILONG_GESTURE_VOLLEY_COUNT))
	if _volley_fired_count < Tuning.NAILONG_GESTURE_VOLLEY_COUNT and stage_timer >= float(_volley_fired_count) * gap:
		_fire_gesture_volley()
	if stage_timer >= stage_dur:
		_enter_recovery(Tuning.NAILONG_GESTURE_RECOVERY_SEC)


# ===================== 招式 8：害羞挥手（shy_wave，背后落点红圈预警 + 瞬移现身冲击） =====================

func _start_shy_wave() -> void:
	stage = Stage.WINDUP
	stage_dur = _scaled_dur(Tuning.NAILONG_SHY_WINDUP_SEC)
	_set_pose_texture("anim/shy_wave_0")
	SFX.play("enemy_windup", 0.7, 1.38)

	# 锁定玩家身后落点，并画出清晰红圈预警
	var p_aim: Vector3 = Vector3.FORWARD
	if is_instance_valid(player) and player.has_method("get_aim_dir"):
		var raw_aim: Variant = player.call("get_aim_dir")
		if raw_aim is Vector3 and (raw_aim as Vector3).length_squared() > 0.01:
			p_aim = Vector3((raw_aim as Vector3).x, 0.0, (raw_aim as Vector3).z).normalized()
	var base_target: Vector3 = _aim_point_with_prediction()
	var ref_origin: Vector3 = player.global_position if is_instance_valid(player) else start
	aim = _find_safe_dest(ref_origin, base_target - p_aim * Tuning.NAILONG_TELEPORT_DISTANCE, 1.8)
	if Vector2(aim.x - start.x, aim.z - start.z).length() < 2.2:
		aim = _find_safe_dest(ref_origin, base_target + p_aim * Tuning.NAILONG_TELEPORT_DISTANCE, 1.8)

	var parent_3d: Node3D = _vfx_parent()
	if is_instance_valid(parent_3d):
		var gy: float = FX.sample_ground_y(aim, Tuning.BLOCK_ROAD_Y)
		var warn := MaodieAttacks.BossCircleWarningNode.new()
		warn.name = "NailongShyWarn"
		warn.position = Vector3(aim.x, gy + 0.06, aim.z)
		warn.setup_circle(Tuning.NAILONG_SHY_RADIUS, stage_dur, NailongAttacks.WARN_RED, false)
		parent_3d.add_child(warn)
		_active_warnings.append(warn)


func _step_shy_windup() -> void:
	var p: float = clampf(stage_timer / maxf(stage_dur, 0.01), 0.0, 1.0)
	_play_anim_frame("shy_wave", stage_timer, 1.0)
	_visual_scale_mult = Vector3(lerpf(1.0, 1.18, p), lerpf(1.0, 0.80, p), 1.0)
	_visual_tilt_z = sin(_t * 18.0) * 0.16
	if p >= 1.0:
		_execute_shy_blink()


func _execute_shy_blink() -> void:
	clear_warnings()
	# 原地留残影与烟尘
	_spawn_afterimage(NailongAttacks.SHY_PINK)
	FX.spawn_dust(start, Vector3.UP, 14, Palette.RUBBLE_DUST, Vector3(1.1, 0.4, 1.1))
	NaiFx.crown(start, 1.8, 1.2, [Color("#c94a72"), Color("#f48aa6"), Color("#ffd0d6"), Color("#ffffff")])
	NaiFx.crown(aim, Tuning.NAILONG_SHY_RADIUS * 0.95, 1.8, [Color("#c94a72"), Color("#f48aa6"), Color("#ffd0d6"), Color("#ffffff")])
	for i: int in range(3):
		NaiFx.heart(aim + Vector3((i - 1) * 1.2, 2.6, -0.6), 0.9)

	actor.global_position = aim
	_update_facing(_dir_to_player())
	stage = Stage.ACTIVE
	stage_timer = 0.0
	stage_dur = _scaled_dur(Tuning.NAILONG_SHY_ACTIVE_SEC)
	_visual_scale_mult = Vector3(0.76, 1.34, 1.0)
	_visual_y_offset = 0.45

	SFX.play("dash_whoosh", 1.7, 1.35)
	FX.add_trauma(0.42)
	MaodieAttacks.spawn_boss_ring(aim, Tuning.NAILONG_SHY_RADIUS, NailongAttacks.SHY_PINK, 0.34)
	FX.spawn_sparks(aim + Vector3(0.0, 1.4, 0.0), Vector3.UP, 24, NailongAttacks.SHY_PINK)
	FX.spawn_dust(aim, Vector3.UP, 18, Palette.RUBBLE_DUST, Vector3(1.3, 0.35, 1.3))
	FX.spawn_popup(aim + Vector3(0.0, 4.3, 0.0), "讨厌~!", true, NailongAttacks.SHY_PINK)

	# 仅站在落点红圈预警内的玩家受伤
	if not _hit_player_this_move and is_instance_valid(player):
		if NailongAttacks.point_in_circle_xz(player.global_position, aim, Tuning.NAILONG_SHY_RADIUS):
			_apply_hit_to_player(_calc_damage(Tuning.NAILONG_SHY_DAMAGE), aim, Tuning.NAILONG_SHY_KNOCKBACK, "nailong_shy")

	if is_instance_valid(boss) and int(boss.get("form")) == 4:
		boss.call("spawn_hazard", aim, true)

	_emit_impact()
	attack_stage_changed.emit(current, "active")


func _step_shy_active(delta: float) -> void:
	var p: float = clampf(stage_timer / maxf(stage_dur, 0.01), 0.0, 1.0)
	_play_anim_frame("shy_wave", stage_timer, 1.1)
	_visual_y_offset = lerpf(0.45, 0.0, p)
	_visual_scale_mult = _visual_scale_mult.lerp(Vector3(1.22, 0.82, 1.0), clampf(delta * 10.0, 0.0, 1.0))
	if p >= 1.0:
		_visual_y_offset = 0.0
		_enter_recovery(Tuning.NAILONG_SHY_RECOVERY_SEC)


# ===================== 收招硬直（recovery，玩家输出窗口） =====================

func _enter_recovery(base_sec: float, keep_pose: bool = false) -> void:
	clear_warnings()
	stage = Stage.RECOVERY
	stage_timer = 0.0
	stage_dur = _scaled_dur(base_sec)
	_visual_y_offset = 0.0
	_visual_lean_x = 0.0
	if not keep_pose and current != "belly_laugh":
		if is_instance_valid(caption):
			caption.text = "喘气..."
			caption.modulate = Color(0.85, 0.92, 1.0, 0.92)
	attack_stage_changed.emit(current, "recovery")


func _step_recovery(delta: float) -> void:
	var p: float = clampf(stage_timer / maxf(stage_dur, 0.01), 0.0, 1.0)
	if current == "belly_laugh":
		_play_anim_frame("belly_laugh", stage_timer, 1.0)
		var laugh_bob: float = sin(_t * 14.0)
		_visual_scale_mult = Vector3(1.0 + 0.08 * laugh_bob, 1.0 - 0.08 * laugh_bob, 1.0)
		_visual_tilt_z = sin(_t * 7.5) * 0.14
	else:
		# 喘气弹性回弹（胸口起伏 + 轻晃）
		var pant: float = sin(_t * 11.0) * (1.0 - p * 0.4)
		var target_sc := Vector3(1.0 + 0.06 * pant, 1.0 - 0.07 * pant, 1.0)
		_visual_scale_mult = _visual_scale_mult.lerp(target_sc, clampf(delta * 9.0, 0.0, 1.0))
		_visual_tilt_z = lerpf(_visual_tilt_z, sin(_t * 6.0) * 0.05, clampf(delta * 8.0, 0.0, 1.0))
		_visual_lean_x = lerpf(_visual_lean_x, 0.06 * (1.0 - p), clampf(delta * 8.0, 0.0, 1.0))

	if p >= 1.0:
		_moves_since_interlude += 1
		current = ""
		stage = Stage.IDLE
		stage_timer = 0.0
		_visual_scale_mult = Vector3.ONE
		_visual_tilt_z = 0.0
		_visual_lean_x = 0.0
		_visual_y_offset = 0.0
		if is_instance_valid(caption):
			caption.text = ""
		_set_pose_texture(idle_texture)
		if _moves_since_interlude >= Tuning.NAILONG_INTERLUDE_EVERY:
			_moves_since_interlude = 0
			cooldown = _scaled_dur(0.18)
			begin(_choose_interlude())
		else:
			cooldown = _scaled_dur(Tuning.NAILONG_IDLE_GAP * idle_gap_mult) / StageRun.pace_rule()


# ===================== 统一伤害与特效反馈 =====================

func _calc_damage(base_dmg: int) -> int:
	return maxi(1, roundi(float(base_dmg) * damage_scale * (Tuning.NAILONG_THUMBS_MULT if _boost else 1.0)))


func damage() -> int:
	return _calc_damage(Tuning.NAILONG_DAMAGE)


func _apply_hit_to_player(dmg: int, from_pos: Vector3, kb_dist: float, source_tag: String, push_dir: Vector3 = Vector3.ZERO) -> void:
	if not is_instance_valid(player) or _hit_player_this_move:
		return
	var ok: Variant = player.call("take_damage", dmg, from_pos, 0.0, 0.0, 1.0, false, source_tag)
	if ok is bool and not bool(ok):
		# 玩家处于闪避无敌帧，不消耗命中也不击退
		return
	_hit_player_this_move = true
	var pd: Vector3 = push_dir
	if pd.length_squared() < 0.01:
		pd = Vector3(player.global_position.x - from_pos.x, 0.0, player.global_position.z - from_pos.z)
		pd = pd.normalized() if pd.length_squared() > 0.001 else Vector3.RIGHT
	if player.has_method("apply_external_knockback"):
		player.call("apply_external_knockback", pd, kb_dist * knockback_scale, Tuning.NAILONG_KNOCKBACK_DURATION)
	SFX.play("dash_bonk", 1.4)
	FX.add_trauma(0.54)
	FX.spawn_sparks(player.global_position + Vector3(0.0, 1.0, 0.0), pd, 20, NailongAttacks.WARN_RED)


func _emit_impact() -> void:
	fired = true
	attack_impact.emit(current)
	FX.add_trauma(Tuning.NAILONG_IMPACT_TRAUMA)


# ===================== 主循环与程序化视觉同步 =====================

func _physics_process(delta: float) -> void:
	if Time.get_ticks_msec() < int(get_meta("sage_slow_until", 0)):
		delta *= Tuning.TEXTBOOK_GIFT_TIME_MULT
	if not is_instance_valid(actor) or RunState.run_ended:
		return
	_t += delta

	if not enabled or not is_instance_valid(player):
		_sync_visuals()
		return

	laugh_clock += delta
	if stage == Stage.IDLE:
		_step_idle_chase(delta)
	else:
		stage_timer += delta
		match stage:
			Stage.INTERLUDE:
				_step_interlude(delta)
			Stage.WINDUP:
				match current:
					"point":
						_step_point_windup(delta)
					"kick":
						_step_kick_windup()
					"bridge":
						_step_bridge_windup()
					"snake":
						_step_snake_windup()
					"laugh_up":
						_step_laugh_windup()
					"belly_laugh":
						_step_belly_windup()
					"gesture":
						_step_gesture_windup()
					"shy_wave":
						_step_shy_windup()
			Stage.BOUNCE_WINDUP:
				var bp: float = clampf(stage_timer / maxf(stage_dur, 0.01), 0.0, 1.0)
				_visual_scale_mult = Vector3(1.26 - 0.14 * bp, 0.76 + 0.10 * bp, 1.0)
				if bp >= 1.0:
					_begin_kick_dash()
			Stage.ACTIVE:
				match current:
					"point":
						var pp: float = clampf(stage_timer / maxf(stage_dur, 0.01), 0.0, 1.0)
						_visual_scale_mult = Vector3(lerpf(1.44, 1.12, pp), lerpf(0.56, 0.90, pp), 1.0)
						if pp >= 1.0:
							_enter_recovery(Tuning.NAILONG_POINT_RECOVERY_SEC)
					"kick":
						_step_kick_active(delta)
					"bridge":
						_step_bridge_active(delta)
					"snake":
						_step_snake_active(delta)
					"laugh_up":
						_step_laugh_active(delta)
					"belly_laugh":
						_step_belly_active(delta)
					"gesture":
						_step_gesture_active(delta)
					"shy_wave":
						_step_shy_active(delta)
			Stage.RECOVERY:
				_step_recovery(delta)

	# 脚底着地小烟尘（像耄耋一样压实接地感）
	if _visual_y_offset < 0.45 and stage != Stage.INTERLUDE:
		_ambient_dust_timer -= delta
		if _ambient_dust_timer <= 0.0:
			_ambient_dust_timer = 0.34 if stage == Stage.IDLE else 0.48
			var off := Vector3(randf_range(-1.1, 1.1), 0.08, randf_range(-0.15, 0.32))
			FX.spawn_dust(actor.global_position + off, Vector3.UP, 2, Palette.RUBBLE_DUST, Vector3(0.65, 0.16, 0.42))

	_sync_visuals()


func _step_idle_chase(delta: float) -> void:
	var to_p := Vector3(player.global_position.x - actor.global_position.x, 0.0, player.global_position.z - actor.global_position.z)
	var d: float = to_p.length()
	if d > 0.2:
		_update_facing(to_p / d)
	if actor == boss:
		gait.step(boss, player, delta, Tuning.NAILONG_IDLE_CHASE_SPEED * speed_scale, Tuning.NAILONG_IDLE_KEEP_DIST, "hop")
		_visual_y_offset = gait.y
		_visual_scale_mult = gait.scale
		_visual_tilt_z = gait.tilt
	elif d > Tuning.NAILONG_IDLE_KEEP_DIST:
		var spd: float = Tuning.NAILONG_IDLE_CHASE_SPEED * speed_scale
		var step_dir: Vector3 = to_p / d
		var next_p: Vector3 = boss.call("clamp_position", actor.global_position + step_dir * spd * delta) as Vector3
		var w3d: World3D = actor.get_world_3d()
		var blocked: bool = false
		if w3d != null:
			var q := PhysicsRayQueryParameters3D.create(actor.global_position + Vector3.UP, next_p + step_dir * 0.9 + Vector3.UP, 1)
			q.collide_with_areas = false
			q.collide_with_bodies = true
			blocked = not w3d.direct_space_state.intersect_ray(q).is_empty()
		if not blocked:
			actor.global_position = next_p
		_visual_y_offset = absf(sin(_t * 10.5)) * 0.26
		_visual_scale_mult = Vector3(1.0 + 0.05 * cos(_t * 10.5), 1.0 - 0.05 * cos(_t * 10.5), 1.0)
		_visual_tilt_z = sin(_t * 5.25) * 0.06
	else:
		_visual_y_offset = absf(sin(_t * 5.5)) * 0.10
		_visual_scale_mult = Vector3(1.0 + 0.03 * sin(_t * 5.5), 1.0 - 0.03 * sin(_t * 5.5), 1.0)
		_visual_tilt_z = 0.0
	_visual_lean_x = 0.0

	cooldown -= delta * speed_scale
	if cooldown <= 0.0:
		begin(choose_next_move(d))


func _sync_visuals() -> void:
	if sprite_pivot == null or sprite == null:
		return

	# 受击或蓄力高频抖动
	var hit_shake: bool = is_instance_valid(boss) and not phantom and float(boss.get("_hit_shake_timer")) > 0.0
	var windup_shake: bool = (stage == Stage.WINDUP or stage == Stage.BOUNCE_WINDUP)
	var jitter := Vector3.ZERO
	if hit_shake or windup_shake:
		var amp: float = 0.17 if hit_shake else 0.12
		jitter = Vector3(sin(_t * 76.0) * amp, cos(_t * 84.0) * amp * 0.45, 0.0)

	# 登场高空降落时不覆盖 Boss 自身高度控制
	var in_entrance: bool = is_instance_valid(boss) and not phantom and bool(boss.get("_entrance"))
	if not in_entrance:
		sprite_pivot.position = Vector3(jitter.x, _visual_y_offset + jitter.y, jitter.z)
		sprite_pivot.scale = _visual_scale_mult
		sprite_pivot.rotation = Vector3(_base_pitch + _visual_lean_x, 0.0, _visual_tilt_z)
		sprite.flip_h = _facing_left

	# 颜色与高光（保持二阶段半透明替身透明度 & 登场黑剪影）
	if not in_entrance:
		var base_alpha: float = Tuning.NAILONG_STAND_ALPHA if phantom else 1.0
		var hit_flash: bool = is_instance_valid(boss) and not phantom and float(boss.get("_flash_timer")) > 0.0
		if hit_flash:
			sprite.modulate = Color(1.6, 1.5, 1.45, base_alpha)
		elif stage == Stage.WINDUP or stage == Stage.BOUNCE_WINDUP:
			var pulse: float = 0.5 + 0.5 * sin(_t * 28.0)
			if current == "shy_wave":
				sprite.modulate = Color(1.0, lerpf(0.68, 0.88, pulse), lerpf(0.76, 0.92, pulse), base_alpha)
			else:
				sprite.modulate = Color(1.0, lerpf(0.55, 0.82, pulse), lerpf(0.48, 0.76, pulse), base_alpha)
		elif _boost or empowered:
			var g_pulse: float = 0.5 + 0.5 * sin(_t * 16.0)
			sprite.modulate = Color(1.0, lerpf(0.92, 1.0, g_pulse), lerpf(0.65, 0.85, g_pulse), base_alpha)
		elif phantom:
			sprite.modulate = Color(0.62, 0.74, 1.0, base_alpha)
		elif is_instance_valid(boss) and int(boss.get("phase")) >= 3:
			sprite.modulate = Color(1.0, 0.96, 0.82, base_alpha)
		else:
			sprite.modulate = Color(1.0, 1.0, 1.0, base_alpha)

	# 替身微残影同步
	for i: int in range(_ghost_trails.size()):
		var tr: Sprite3D = _ghost_trails[i]
		if is_instance_valid(tr):
			tr.texture = sprite.texture
			tr.pixel_size = sprite.pixel_size
			tr.position.y = sprite.position.y
			tr.flip_h = sprite.flip_h

	# 头顶字条按立牌倾角向 -Z 偏移，在 52° 俯视相机下稳稳浮在奶蛙头顶正上方、绝不挡脸
	if is_instance_valid(caption):
		var head_h: float = Tuning.NAILONG_HEIGHT * maxf(0.88, _visual_scale_mult.y)
		caption.position = Vector3(0.0, head_h * 0.92 + _visual_y_offset + 0.72, -head_h * 0.56)

	# 地面双层软阴影随当前贴纸宽度和腾空高度动态缩放压扁
	var world_sz: Vector2 = NailongVisual.texture_world_size(sprite, sprite_pivot)
	var width_ratio: float = clampf(world_sz.x / 3.55, 0.65, 1.85)
	var air_sc: float = clampf(1.0 - _visual_y_offset * 0.085, 0.35, 1.25)
	var slam_boost: float = 1.25 if (current == "point" and stage == Stage.ACTIVE) else 1.0
	if is_instance_valid(ground_shadow):
		ground_shadow.scale = Vector3(width_ratio * air_sc * slam_boost, 1.0, air_sc * slam_boost)
	if is_instance_valid(ground_shadow_outer):
		ground_shadow_outer.scale = Vector3(width_ratio * air_sc * slam_boost, 1.0, air_sc * slam_boost)
	if is_instance_valid(base_dust_root):
		base_dust_root.visible = (not in_entrance) and _visual_y_offset < 0.65
		if base_dust_root.visible:
			for i: int in range(base_dust_puffs.size()):
				var pf: MeshInstance3D = base_dust_puffs[i]
				if is_instance_valid(pf):
					var wob: float = 1.0 + 0.08 * sin(_t * 4.5 + float(i) * 1.4)
					pf.scale = Vector3(wob * width_ratio * 0.9, wob, 1.0)
