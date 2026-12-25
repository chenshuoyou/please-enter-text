class_name NailongPhase2
extends Node3D
## 奶蛙二阶段本体形态专属出招状态机（9 形态 × 严格三段：前摇预警 -> 出手判定 -> 收势硬直）。
## 本体在场上走动/跳跃靠近，出招时停下并切换 form_moves/<id>_0/1/2 姿势贴图，预警范围 = 实际判定范围。

signal move_started(form_id: String)
signal move_stage_changed(form_id: String, stage_name: String)
signal move_impact(form_id: String)

enum Stage {
	IDLE = 0,
	WINDUP = 1,
	ACTIVE = 2,
	RECOVERY = 3,
}

const MOVE_NAMES: Dictionary = {
	"cien": "爱的抱抱",
	"pingjing": "禅定一掌",
	"bengzhu": "三连砸地",
	"sikao": "思考者石化",
	"emo": "恶魔冲锋",
	"shenge": "神罚",
	"fennu": "暴走三连撞",
	"youyu": "泪如雨下",
	"gaoxing": "笑到打滚",
}

const FORM_COLORS: Dictionary = {
	"cien": Color(1.0, 0.42, 0.62),
	"pingjing": Color(0.45, 0.78, 1.0),
	"bengzhu": Color(0.95, 0.78, 0.24),
	"sikao": Color(0.62, 0.72, 0.88),
	"emo": Color(0.96, 0.20, 0.14),
	"shenge": Color(0.76, 0.34, 1.0),
	"fennu": Color(0.98, 0.14, 0.18),
	"youyu": Color(0.32, 0.70, 1.0),
	"gaoxing": Color(1.0, 0.84, 0.22),
}

var boss: Node3D
var player: Node3D
var sprite_pivot: Node3D
var sprite: Sprite3D
var caption: Label3D
var ground_shadow: MeshInstance3D
var ground_shadow_outer: MeshInstance3D
var base_dust_root: Node3D
var base_dust_puffs: Array[MeshInstance3D] = []

var enabled: bool = true
var active_form: int = -1
var active_form_id: String = ""
var current: String = ""
var stage: int = Stage.IDLE
var stage_timer: float = 0.0
var stage_dur: float = 0.0
var cooldown: float = 0.5
var _t: float = 0.0

# 公共几何与单招状态
var _origin: Vector3 = Vector3.ZERO
var _dir: Vector3 = Vector3(0.0, 0.0, 1.0)
var _seg_start: Vector3 = Vector3.ZERO
var _seg_len: float = 10.0
var _traveled: float = 0.0
var _hit_once: bool = false
var _afterimage_timer: float = 0.0
var _ambient_dust_timer: float = 0.0
var _sub_step: int = 0
var _sub_timer: float = 0.0

# 慈爱：前摇打断状态
var cien_windup_damage: int = 0
var cien_interrupted: bool = false
var _cien_heart_timer: float = 0.0

# 平静：静止领域与掌风
var _pingjing_field: Node3D = null
var _pingjing_wave: MeshInstance3D = null
var _pingjing_slow_tick: float = 0.0

# 绷住：三连砸地
var _bengzhu_slam_idx: int = 0
var _bengzhu_slam_center: Vector3 = Vector3.ZERO

# 深度思考：思考者石化 + 速度预判泡泡
var _sikao_bubbles: Array[Dictionary] = []
var _sikao_spawned: int = 0
var _sikao_spawn_timer: float = 0.0
var sikao_last_predicted: Vector3 = Vector3.ZERO

# 恶魔：冲锋留火 + 扇形喷火
var _emo_phase: int = 0 # 0=冲锋, 1=喷火前摇, 2=喷火出手
var _emo_next_fire_dist: float = 0.0
var _emo_breath_origin: Vector3 = Vector3.ZERO
var _emo_breath_dir: Vector3 = Vector3(0.0, 0.0, 1.0)
var _emo_breath_hit: bool = false

# 神格：追踪紫光柱 + 十字圣光
var _shenge_phase: int = 0 # 0=光柱序列, 1=十字预警, 2=十字圣光释放
var _shenge_pillar_idx: int = 0
var _shenge_target: Vector3 = Vector3.ZERO
var _shenge_cross_center: Vector3 = Vector3.ZERO
var _shenge_invuln: bool = false

# 愤怒：暴走三连撞
var _fennu_charge_idx: int = 0
var _fennu_turning: bool = false

# 忧郁：泪弹波次 + 水坑
var _youyu_waves_fired: int = 0
var _youyu_puddle_spawned: bool = false

# 高兴：滚球旋转
var _roll_angle: float = 0.0

# 程序化动画与贴图追踪
var _base_pitch: float = 0.0
var _vis_y: float = 0.0
var _vis_scale: Vector3 = Vector3.ONE
var _vis_tilt_z: float = 0.0
var _vis_lean_x: float = 0.0
var _facing_left: bool = false
var _current_tex_path: String = ""

var _active_warnings: Array[Node3D] = []
var _aux_nodes: Array[Node3D] = []
var gait := NaiGait.new()


func setup(p_boss: Node3D, p_player: Node3D, p_sprite: Sprite3D, p_pivot: Node3D, p_anchors: Dictionary = {}) -> void:
	boss = p_boss
	player = p_player
	sprite = p_sprite
	sprite_pivot = p_pivot
	_base_pitch = -deg_to_rad(Tuning.CAMERA_PITCH_DEG * Tuning.NAILONG_SPRITE_PITCH_RATIO)
	if not p_anchors.is_empty():
		ground_shadow = p_anchors.get("shadow", null)
		ground_shadow_outer = p_anchors.get("shadow_outer", null)
		base_dust_root = p_anchors.get("dust_root", null)
		var puffs: Variant = p_anchors.get("dust_puffs", [])
		if puffs is Array:
			for pf: Variant in puffs:
				if pf is MeshInstance3D:
					base_dust_puffs.append(pf as MeshInstance3D)
	caption = NailongVisual.label(boss, "", Tuning.NAILONG_HEIGHT + (1.8 if NaiFx.on() else 1.05))
	caption.modulate = P5Theme.CREAM
	cooldown = Tuning.NAILONG_P2_FORM_FIRST_GAP


func _exit_tree() -> void:
	clear_warnings()
	clear_aux()
	_reset_sprite_spin()


func clear_warnings() -> void:
	for w: Node3D in _active_warnings:
		if is_instance_valid(w):
			w.queue_free()
	_active_warnings.clear()


func clear_aux() -> void:
	for a: Node3D in _aux_nodes:
		if is_instance_valid(a):
			a.queue_free()
	_aux_nodes.clear()
	_pingjing_field = null
	_pingjing_wave = null
	_sikao_bubbles.clear()


func get_active_warnings() -> Array[Node3D]:
	var alive: Array[Node3D] = []
	for w: Node3D in _active_warnings:
		if is_instance_valid(w):
			alive.append(w)
	_active_warnings = alive
	return alive


func get_current_pose_path() -> String:
	return _current_tex_path


func get_stage_name() -> String:
	match stage:
		Stage.IDLE:
			return "idle"
		Stage.WINDUP:
			return "windup"
		Stage.ACTIVE:
			return "active"
		Stage.RECOVERY:
			return "recovery"
	return "idle"


func is_move_invulnerable() -> bool:
	if current == "sikao" and stage == Stage.WINDUP:
		return true
	if current == "shenge" and _shenge_invuln:
		return true
	return false


func set_active_form(form_idx: int) -> void:
	active_form = form_idx
	active_form_id = NailongWheel.IDS[form_idx] if form_idx >= 0 and form_idx < NailongWheel.IDS.size() else ""
	reset_to_idle(Tuning.NAILONG_P2_FORM_FIRST_GAP)


func reset_to_idle(custom_gap: float = -1.0) -> void:
	clear_warnings()
	clear_aux()
	_reset_sprite_spin()
	current = ""
	stage = Stage.IDLE
	stage_timer = 0.0
	stage_dur = 0.0
	_shenge_invuln = false
	cien_windup_damage = 0
	cien_interrupted = false
	cooldown = (custom_gap if custom_gap >= 0.0 else Tuning.NAILONG_P2_MOVE_GAP) / StageRun.pace_rule()
	_vis_y = 0.0
	_vis_scale = Vector3.ONE
	_vis_tilt_z = 0.0
	_vis_lean_x = 0.0
	if is_instance_valid(caption):
		caption.text = ""
	if not active_form_id.is_empty():
		_set_idle_pose(active_form_id)


func _reset_sprite_spin() -> void:
	_roll_angle = 0.0
	if sprite != null:
		sprite.rotation.z = 0.0
		sprite.offset = Vector2.ZERO
		if sprite.texture != null:
			sprite.position.y = float(sprite.texture.get_height()) * sprite.pixel_size * 0.5


func _vfx_parent() -> Node3D:
	var layer: Node3D = FX.get_vfx_layer()
	if is_instance_valid(layer):
		return layer
	var sc: Node = get_tree().current_scene
	return sc as Node3D if sc is Node3D else boss.get_parent() as Node3D


func _dir_to_player() -> Vector3:
	if not is_instance_valid(player):
		return Vector3(0.0, 0.0, 1.0)
	var v := Vector3(player.global_position.x - boss.global_position.x, 0.0, player.global_position.z - boss.global_position.z)
	return v.normalized() if v.length_squared() > 0.0005 else Vector3(0.0, 0.0, 1.0)


func _update_facing(dir_xz: Vector3) -> void:
	if absf(dir_xz.x) > 0.14:
		_facing_left = dir_xz.x < 0.0


func _set_form_pose(form_id: String, pose_idx: int) -> void:
	var path := "form_moves/%s_%d" % [form_id, pose_idx]
	if sprite == null:
		return
	if _current_tex_path != path:
		_current_tex_path = path
		var h: float = Tuning.NAILONG_HEIGHT * Tuning.NAILONG_P2_POSE_HEIGHT_SCALE
		NailongVisual.set_texture(sprite, path, h)
		if is_instance_valid(boss) and boss.has_method("sync_hitbox_to_posture"):
			boss.call("sync_hitbox_to_posture")


func _set_idle_pose(form_id: String) -> void:
	var path := "forms/" + form_id
	if sprite == null:
		return
	if _current_tex_path != path:
		_current_tex_path = path
		NailongVisual.set_texture(sprite, path, Tuning.NAILONG_HEIGHT)
		if is_instance_valid(boss) and boss.has_method("sync_hitbox_to_posture"):
			boss.call("sync_hitbox_to_posture")


func _compute_clear_line_len(origin: Vector3, dir_xz: Vector3, max_dist: float) -> float:
	var best_len: float = max_dist
	var w3d: World3D = boss.get_world_3d()
	if w3d != null:
		var q := PhysicsRayQueryParameters3D.create(origin + Vector3.UP, origin + dir_xz * max_dist + Vector3.UP, 1)
		q.collide_with_areas = false
		q.collide_with_bodies = true
		var wall: Dictionary = w3d.direct_space_state.intersect_ray(q)
		if not wall.is_empty():
			var hit_p: Vector3 = wall["position"] as Vector3
			best_len = minf(best_len, maxf(2.4, Vector2(hit_p.x - origin.x, hit_p.z - origin.z).length() - 0.6))
	var steps: int = 24
	for i: int in range(1, steps + 1):
		var d: float = best_len * float(i) / float(steps)
		var probe: Vector3 = origin + dir_xz * d
		if is_instance_valid(boss) and not bool(boss.call("inside_arena", probe)):
			best_len = maxf(2.4, best_len * float(i - 1) / float(steps))
			break
	return best_len


func _spawn_afterimage(tint: Color) -> void:
	var parent_3d: Node3D = _vfx_parent()
	if not is_instance_valid(parent_3d) or sprite_pivot == null or sprite == null or sprite.texture == null:
		return
	var ghost := NailongAttacks.AfterimageGhost.new()
	parent_3d.add_child(ghost)
	ghost.setup_ghost(sprite_pivot, sprite, tint, 0.44, Tuning.NAILONG_AFTERIMAGE_LIFETIME)


func _spawn_circle_warning(pos: Vector3, radius: float, dur: float, col: Color = NailongAttacks.WARN_RED) -> MaodieAttacks.BossCircleWarningNode:
	var parent_3d: Node3D = _vfx_parent()
	if not is_instance_valid(parent_3d):
		return null
	var warn := MaodieAttacks.BossCircleWarningNode.new()
	parent_3d.add_child(warn)
	var gy: float = FX.sample_ground_y(pos, Tuning.BLOCK_ROAD_Y)
	warn.global_position = Vector3(pos.x, gy + 0.06, pos.z)
	warn.setup_circle(radius, dur, col, true)
	_active_warnings.append(warn)
	return warn


func _spawn_cone_warning(origin: Vector3, dir_xz: Vector3, radius: float, half_deg: float, dur: float, col: Color = NailongAttacks.WARN_RED) -> MaodieAttacks.ConeWarningNode:
	var parent_3d: Node3D = _vfx_parent()
	if not is_instance_valid(parent_3d):
		return null
	var warn := MaodieAttacks.ConeWarningNode.new()
	parent_3d.add_child(warn)
	var gy: float = FX.sample_ground_y(origin, Tuning.BLOCK_ROAD_Y)
	warn.global_position = Vector3(origin.x, gy + 0.06, origin.z)
	warn.setup_cone(radius, half_deg, dir_xz, dur, col)
	_active_warnings.append(warn)
	return warn


func _spawn_rect_warning(origin: Vector3, dir_xz: Vector3, width: float, length: float, dur: float, col: Color = NailongAttacks.WARN_RED) -> NailongAttacks.RectWarningNode:
	var parent_3d: Node3D = _vfx_parent()
	if not is_instance_valid(parent_3d):
		return null
	var warn := NailongAttacks.RectWarningNode.new()
	parent_3d.add_child(warn)
	var gy: float = FX.sample_ground_y(origin, Tuning.BLOCK_ROAD_Y)
	warn.global_position = Vector3(origin.x, gy + 0.06, origin.z)
	warn.setup_rect(width, length, dir_xz, dur, col)
	_active_warnings.append(warn)
	return warn


func _spawn_charge_warning(origin: Vector3, dir_xz: Vector3, width: float, length: float, dur: float) -> MaodieAttacks.ChargeLineWarningNode:
	var parent_3d: Node3D = _vfx_parent()
	if not is_instance_valid(parent_3d):
		return null
	var warn := MaodieAttacks.ChargeLineWarningNode.new()
	var gy: float = FX.sample_ground_y(origin, Tuning.BLOCK_ROAD_Y)
	warn.position = Vector3(origin.x, gy + 0.06, origin.z)
	warn.setup_line(width, length, dir_xz, dur)
	parent_3d.add_child(warn)
	_active_warnings.append(warn)
	return warn


func _apply_hit_to_player(damage: int, source_pos: Vector3, knockback_dist: float, tag: String, kb_dir_override: Vector3 = Vector3.ZERO) -> void:
	if not is_instance_valid(player):
		return
	var dealt: int = maxi(1, damage)
	player.call("take_damage", dealt, source_pos, 0.0, 0.0, 1.0, false, tag)
	if knockback_dist > 0.1:
		var kdir: Vector3 = kb_dir_override
		if kdir.length_squared() < 0.01:
			kdir = Vector3(player.global_position.x - source_pos.x, 0.0, player.global_position.z - source_pos.z)
		kdir = kdir.normalized() if kdir.length_squared() > 0.001 else Vector3(0.0, 0.0, 1.0)
		var kb_target: Vector3 = boss.call("clamp_position", player.global_position + kdir * knockback_dist * 0.45) as Vector3
		player.global_position = player.global_position.lerp(kb_target, 0.72)


# ===================== 供玩家完美闪避检测 =====================

func is_telegraphing_near(pos: Vector3) -> bool:
	if not enabled or current.is_empty():
		return false
	if stage != Stage.WINDUP and stage != Stage.ACTIVE:
		return false
	match current:
		"cien":
			return NailongAttacks.point_in_cone_xz(pos, _origin, _dir, Tuning.NAILONG_P2_CIEN_RANGE + 0.6, Tuning.NAILONG_P2_CIEN_HALF_DEG + 6.0)
		"pingjing":
			return NailongAttacks.point_in_rect_xz(pos, _origin, _dir, Tuning.NAILONG_P2_PINGJING_WIDTH + 0.8, -0.4, _seg_len + 0.6)
		"bengzhu":
			var r: float = _bengzhu_radius_for(_bengzhu_slam_idx)
			return NailongAttacks.point_in_circle_xz(pos, _bengzhu_slam_center, r + 0.7)
		"sikao":
			for b: Dictionary in _sikao_bubbles:
				if not bool(b.get("exploded", false)):
					if NailongAttacks.point_in_circle_xz(pos, b["target"] as Vector3, Tuning.NAILONG_P2_SIKAO_BUBBLE_RADIUS + 0.7):
						return true
			return false
		"emo":
			if _emo_phase == 0:
				return NailongAttacks.point_in_capsule_xz(pos, _seg_start, _seg_start + _dir * _seg_len, Tuning.NAILONG_P2_EMO_CHARGE_WIDTH * 0.5 + 0.7)
			return NailongAttacks.point_in_cone_xz(pos, _emo_breath_origin, _emo_breath_dir, Tuning.NAILONG_P2_EMO_BREATH_RADIUS + 0.6, Tuning.NAILONG_P2_EMO_BREATH_HALF_DEG + 6.0)
		"shenge":
			if _shenge_phase == 0:
				return NailongAttacks.point_in_circle_xz(pos, _shenge_target, Tuning.NAILONG_P2_SHENGE_PILLAR_RADIUS + 0.7)
			return _point_in_shenge_cross(pos, 0.6)
		"fennu":
			return NailongAttacks.point_in_capsule_xz(pos, _seg_start, _seg_start + _dir * _seg_len, Tuning.NAILONG_P2_FENNU_WIDTH * 0.5 + 0.7)
		"youyu":
			return NailongAttacks.point_in_circle_xz(pos, _origin, Tuning.NAILONG_P2_YOUYU_RADIUS + 0.6)
		"gaoxing":
			return NailongAttacks.point_in_capsule_xz(pos, _seg_start, _seg_start + _dir * _seg_len, Tuning.NAILONG_P2_GAOXING_WIDTH * 0.5 + 0.7)
	return false


# ===================== 慈爱前摇受击打断回调 =====================

func on_boss_damaged(dealt: int) -> bool:
	if current == "cien" and stage == Stage.WINDUP and dealt > 0:
		cien_windup_damage += dealt
		if cien_windup_damage >= Tuning.NAILONG_P2_CIEN_INTERRUPT_DAMAGE:
			cien_interrupted = true
			clear_warnings()
			clear_aux()
			SFX.play("shield_block", 1.1, 0.82)
			FX.spawn_sparks(boss.global_position + Vector3(0.0, 2.2, 0.0), Vector3.UP, 20, Palette.PARRY_GOLD)
			FX.spawn_popup(boss.global_position + Vector3(0.0, Tuning.NAILONG_HEIGHT + 0.6, 0.0), "打断！", true, Color.GOLD)
			_enter_recovery(Tuning.NAILONG_P2_CIEN_INTERRUPT_RECOVERY_SEC)
			move_stage_changed.emit("cien", "interrupted")
			return true
	return false


# ===================== 招式入口（外部与测试均可直接 begin(form_id)） =====================

func begin(form_id: String) -> void:
	clear_warnings()
	clear_aux()
	_reset_sprite_spin()
	current = form_id
	active_form_id = form_id
	var idx: int = NailongWheel.IDS.find(form_id)
	if idx >= 0:
		active_form = idx
	stage = Stage.WINDUP
	stage_timer = 0.0
	_hit_once = false
	_traveled = 0.0
	_afterimage_timer = 0.0
	_sub_step = 0
	_sub_timer = 0.0
	_shenge_invuln = false
	cien_windup_damage = 0
	cien_interrupted = false
	_vis_y = 0.0
	_vis_scale = Vector3.ONE
	_vis_tilt_z = 0.0
	_vis_lean_x = 0.0

	_origin = boss.global_position
	_dir = _dir_to_player()
	_update_facing(_dir)

	if is_instance_valid(caption):
		caption.text = String(MOVE_NAMES.get(form_id, form_id))
		caption.modulate = FORM_COLORS.get(form_id, P5Theme.CREAM) as Color

	_set_form_pose(form_id, 0)
	SFX.play("enemy_windup", 0.9, 1.0)

	match form_id:
		"cien":
			_start_cien()
		"pingjing":
			_start_pingjing()
		"bengzhu":
			_start_bengzhu()
		"sikao":
			_start_sikao()
		"emo":
			_start_emo()
		"shenge":
			_start_shenge()
		"fennu":
			_start_fennu()
		"youyu":
			_start_youyu()
		"gaoxing":
			_start_gaoxing()
		_:
			_start_cien()

	move_started.emit(form_id)
	move_stage_changed.emit(form_id, "windup")


# ===================== 0. 慈爱 cien —— 爱的抱抱 =====================

func _start_cien() -> void:
	stage_dur = Tuning.NAILONG_P2_CIEN_WINDUP_SEC
	_cien_heart_timer = 0.05
	_spawn_cone_warning(_origin, _dir, Tuning.NAILONG_P2_CIEN_RANGE, Tuning.NAILONG_P2_CIEN_HALF_DEG, stage_dur, FORM_COLORS["cien"])


func _step_cien_windup(delta: float) -> void:
	var p: float = clampf(stage_timer / maxf(stage_dur, 0.01), 0.0, 1.0)
	_vis_scale = Vector3(lerpf(1.0, 1.18, p), lerpf(1.0, 0.88, p), 1.0)
	_vis_lean_x = lerpf(0.0, -0.14, p)
	_cien_heart_timer -= delta
	if _cien_heart_timer <= 0.0:
		_cien_heart_timer = 0.22
		if NaiFx.on(): # 爱心从四周往怀里吸
			var ha: float = randf() * TAU
			NaiFx.heart(boss.global_position + Vector3(cos(ha) * 3.4, 1.0 + randf() * 1.6, sin(ha) * 2.4), 0.62, 0.55, boss.global_position + Vector3(0.0, 1.9, 0.4))
		else:
			FX.spawn_popup(boss.global_position + Vector3(randf_range(-1.4, 1.4), Tuning.NAILONG_HEIGHT * 0.72, randf_range(-0.4, 0.4)), "♥", false, Color(1.0, 0.45, 0.68))
	if p >= 1.0:
		_execute_cien_hug()


func _execute_cien_hug() -> void:
	clear_warnings()
	stage = Stage.ACTIVE
	stage_timer = 0.0
	stage_dur = Tuning.NAILONG_P2_CIEN_ACTIVE_SEC
	_set_form_pose("cien", 1)
	_seg_start = _origin
	_seg_len = minf(_compute_clear_line_len(_origin, _dir, Tuning.NAILONG_P2_CIEN_LUNGE_DIST), Tuning.NAILONG_P2_CIEN_RANGE)
	_vis_scale = Vector3(1.24, 0.86, 1.0)
	_vis_lean_x = 0.16
	SFX.play("dash_whoosh", 1.5, 1.12)
	FX.spawn_dust(_origin, -_dir, 14, Palette.RUBBLE_DUST, Vector3(1.0, 0.35, 1.0))
	if NaiFx.on():
		NaiFx.crown(_origin, Tuning.NAILONG_P2_CIEN_RANGE, 1.5, [Color("#b83862"), Color("#f07a9a"), Color("#ffc4ce"), Color("#fff3f0")], _dir, deg_to_rad(Tuning.NAILONG_P2_CIEN_HALF_DEG))
		for i: int in range(5):
			var hd: Vector3 = _dir.rotated(Vector3.UP, deg_to_rad(Tuning.NAILONG_P2_CIEN_HALF_DEG) * (i - 2) * 0.42)
			NaiFx.heart(_origin + hd * 1.2 + Vector3.UP * 1.5, 1.15 if i == 2 else 0.8, 0.5, _origin + hd * Tuning.NAILONG_P2_CIEN_RANGE + Vector3.UP * 1.2)

	# 精确扇形范围判定（与前摇扇形预警半径、半角完全一致）
	if not _hit_once and is_instance_valid(player):
		if NailongAttacks.point_in_cone_xz(player.global_position, _origin, _dir, Tuning.NAILONG_P2_CIEN_RANGE, Tuning.NAILONG_P2_CIEN_HALF_DEG):
			_hit_once = true
			_apply_hit_to_player(Tuning.NAILONG_P2_CIEN_DAMAGE, _origin, Tuning.NAILONG_P2_CIEN_KNOCKBACK, "nailong_p2_cien", _dir)
			boss.call("heal_boss", Tuning.NAILONG_P2_CIEN_HEAL)
			FX.spawn_popup(boss.global_position + Vector3(0.0, Tuning.NAILONG_HEIGHT + 0.5, 0.0), "抱住啦! +%d♥" % Tuning.NAILONG_P2_CIEN_HEAL, true, Color(0.45, 1.0, 0.65))
			FX.spawn_sparks(player.global_position + Vector3(0.0, 1.2, 0.0), Vector3.UP, 18, Color(1.0, 0.45, 0.70))

	move_impact.emit("cien")
	move_stage_changed.emit("cien", "active")


func _step_cien_active(delta: float) -> void:
	var p: float = clampf(stage_timer / maxf(stage_dur, 0.01), 0.0, 1.0)
	var ease_p: float = 1.0 - pow(1.0 - p, 2.0)
	var target_pos: Vector3 = boss.call("clamp_position", _seg_start + _dir * (_seg_len * ease_p)) as Vector3
	boss.global_position = target_pos
	_vis_y = sin(p * PI) * 0.55
	_vis_scale = Vector3(lerpf(1.24, 1.04, p), lerpf(0.86, 0.98, p), 1.0)
	_afterimage_timer -= delta
	if _afterimage_timer <= 0.0:
		_afterimage_timer = 0.09
		_spawn_afterimage(FORM_COLORS["cien"])
	# 扑出过程中若玩家走入原扇形预警范围同样精确判定（最多中一次）
	if not _hit_once and is_instance_valid(player):
		if NailongAttacks.point_in_cone_xz(player.global_position, _origin, _dir, Tuning.NAILONG_P2_CIEN_RANGE, Tuning.NAILONG_P2_CIEN_HALF_DEG):
			_hit_once = true
			_apply_hit_to_player(Tuning.NAILONG_P2_CIEN_DAMAGE, _origin, Tuning.NAILONG_P2_CIEN_KNOCKBACK, "nailong_p2_cien", _dir)
			boss.call("heal_boss", Tuning.NAILONG_P2_CIEN_HEAL)
			FX.spawn_popup(boss.global_position + Vector3(0.0, Tuning.NAILONG_HEIGHT + 0.5, 0.0), "抱住啦! +%d♥" % Tuning.NAILONG_P2_CIEN_HEAL, true, Color(0.45, 1.0, 0.65))
	if p >= 1.0:
		_enter_recovery(Tuning.NAILONG_P2_CIEN_RECOVERY_SEC)


# ===================== 1. 平静 pingjing —— 禅定一掌 =====================

func _start_pingjing() -> void:
	stage_dur = Tuning.NAILONG_P2_PINGJING_WINDUP_SEC
	_seg_len = _compute_clear_line_len(_origin, _dir, Tuning.NAILONG_P2_PINGJING_LENGTH)
	_pingjing_slow_tick = 0.0
	# 脚下“静止领域”蓝圈（持续至出手结束）
	_pingjing_field = _spawn_static_field_disc(_origin, Tuning.NAILONG_P2_PINGJING_FIELD_RADIUS)
	# 直线大掌风矩形预警（宽度 = 实际判定宽度，长度 = 实际判定长度）
	_spawn_rect_warning(_origin, _dir, Tuning.NAILONG_P2_PINGJING_WIDTH, _seg_len, stage_dur, FORM_COLORS["pingjing"])


func _spawn_static_field_disc(center: Vector3, radius: float) -> Node3D:
	var parent_3d: Node3D = _vfx_parent()
	if not is_instance_valid(parent_3d):
		return null
	var root := Node3D.new()
	root.name = "PingjingStaticField"
	var gy: float = FX.sample_ground_y(center, Tuning.BLOCK_ROAD_Y)
	parent_3d.add_child(root)
	root.global_position = Vector3(center.x, gy + 0.04, center.z)
	if NaiFx.on(): # 一圈圈水纹加一朵莲花座
		var ripple := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2.ONE * radius * 2.0
		ripple.mesh = pm
		var rm := ShaderMaterial.new()
		rm.shader = preload("res://boss/nailong3d/ripple.gdshader")
		ripple.material_override = rm
		ripple.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(ripple)
		_aux_nodes.append(root)
		_aux_nodes.append(NaiFx.lotus(center, 2.7))
		return root
	var disc := MeshInstance3D.new()
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = 0.03
	cyl.radial_segments = 36
	disc.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.32, 0.72, 1.0, 0.24)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	mat.emission = Color(0.38, 0.78, 1.0)
	mat.emission_energy_multiplier = 1.9
	disc.material_override = mat
	root.add_child(disc)

	# 外沿蓝白光环
	var rim := MeshInstance3D.new()
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var torus := TorusMesh.new()
	torus.inner_radius = maxf(0.2, radius - 0.14)
	torus.outer_radius = radius + 0.06
	torus.rings = 36
	torus.ring_segments = 8
	rim.mesh = torus
	rim.position.y = 0.04
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.68, 0.90, 1.0, 0.85)
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.emission_enabled = true
	rmat.emission = Color(0.45, 0.84, 1.0)
	rmat.emission_energy_multiplier = 3.2
	rim.material_override = rmat
	root.add_child(rim)

	_aux_nodes.append(root)
	return root


func _tick_pingjing_field(delta: float) -> void:
	_pingjing_slow_tick -= delta
	if _pingjing_slow_tick <= 0.0 and is_instance_valid(player):
		_pingjing_slow_tick = 0.16
		if NailongAttacks.point_in_circle_xz(player.global_position, _origin, Tuning.NAILONG_P2_PINGJING_FIELD_RADIUS):
			player.call("apply_textbook_slow", 0.35, Tuning.NAILONG_P2_PINGJING_FIELD_SLOW)


func _step_pingjing_windup(delta: float) -> void:
	var p: float = clampf(stage_timer / maxf(stage_dur, 0.01), 0.0, 1.0)
	_vis_y = lerpf(0.0, Tuning.NAILONG_P2_PINGJING_FLOAT_HEIGHT, 1.0 - pow(1.0 - p, 2.0)) + sin(_t * 6.0) * 0.08
	_vis_scale = Vector3(1.0 + 0.03 * sin(_t * 5.0), 1.0 - 0.03 * sin(_t * 5.0), 1.0)
	_tick_pingjing_field(delta)
	if p >= 1.0:
		_execute_pingjing_palm()


func _execute_pingjing_palm() -> void:
	clear_warnings()
	stage = Stage.ACTIVE
	stage_timer = 0.0
	stage_dur = Tuning.NAILONG_P2_PINGJING_ACTIVE_SEC
	_set_form_pose("pingjing", 1)
	_vis_y = Tuning.NAILONG_P2_PINGJING_FLOAT_HEIGHT * 0.85
	_vis_scale = Vector3(1.22, 0.90, 1.0)
	_vis_lean_x = 0.12

	SFX.play("sledge_slam", 1.5, 1.25)
	FX.add_trauma(0.45)
	if NaiFx.on():
		var pw: MeshInstance3D = NaiFx.palm(Tuning.NAILONG_P2_PINGJING_WIDTH * 1.25)
		_vfx_parent().add_child(pw)
		_aux_nodes.append(pw)
		_pingjing_wave = pw
		_pose_palm(0.0)
		NaiFx.crown(_origin + _dir * 1.2, 3.2, 1.4, NaiFx.TEAR, _dir, 1.1)
		move_impact.emit("pingjing")
		move_stage_changed.emit("pingjing", "active")
		return
	FX.spawn_sparks(_origin + _dir * 1.4 + Vector3(0.0, 1.6, 0.0), _dir, 22, FORM_COLORS["pingjing"])

	# 3D 发光大掌风冲击面（沿矩形跑道扫出）
	var parent_3d: Node3D = _vfx_parent()
	if is_instance_valid(parent_3d):
		var wave := MeshInstance3D.new()
		wave.name = "PingjingPalmWave"
		wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var box := BoxMesh.new()
		box.size = Vector3(Tuning.NAILONG_P2_PINGJING_WIDTH, 2.2, 0.65)
		wave.mesh = box
		var wmat := StandardMaterial3D.new()
		wmat.albedo_color = Color(0.55, 0.88, 1.0, 0.78)
		wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		wmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		wmat.emission_enabled = true
		wmat.emission = Color(0.45, 0.84, 1.0)
		wmat.emission_energy_multiplier = 4.2
		wave.material_override = wmat
		var yaw: float = atan2(_dir.x, _dir.z)
		wave.rotation = Vector3(0.0, yaw, 0.0)
		parent_3d.add_child(wave)
		wave.global_position = _origin + _dir * 0.8 + Vector3(0.0, 1.35, 0.0)
		_aux_nodes.append(wave)
		_pingjing_wave = wave

	move_impact.emit("pingjing")
	move_stage_changed.emit("pingjing", "active")


## 立着的果冻大手掌，一路推过去，边推边抖
func _pose_palm(p: float) -> void:
	var front: float = _seg_len * clampf(p * 1.15, 0.0, 1.0)
	var size: float = Tuning.NAILONG_P2_PINGJING_WIDTH * 1.25 * clampf(0.45 + p * 4.0, 0.0, 1.0) * (1.0 - 0.85 * smoothstep(0.86, 1.0, p))
	var w: float = sin(_t * 30.0) * 0.07 * (1.0 - p)
	var b := Basis(Vector3.UP, atan2(_dir.x, _dir.z) + PI) * Basis(Vector3.RIGHT, PI * 0.5 - 0.22) # 手掌本来平着：立起来，手指朝天，掌心朝前推
	_pingjing_wave.global_transform = Transform3D(b * Basis.from_scale(Vector3(1.0 + w, 1.0, 1.0 - w) * size), _origin + _dir * front + Vector3.UP * size * 0.46)
	if fposmod(_t, 0.09) < 0.017:
		NaiFx.plop(_origin + _dir * front, 1.6, NaiFx.TEAR)


func _step_pingjing_active(delta: float) -> void:
	var p: float = clampf(stage_timer / maxf(stage_dur, 0.01), 0.0, 1.0)
	_tick_pingjing_field(delta)
	var cur_front: float = _seg_len * clampf(p * 1.15, 0.0, 1.0)
	if is_instance_valid(_pingjing_wave) and NaiFx.on():
		_pose_palm(p)
	elif is_instance_valid(_pingjing_wave):
		_pingjing_wave.global_position = _origin + _dir * cur_front + Vector3(0.0, 1.35, 0.0)
		_pingjing_wave.scale = Vector3(1.0 + 0.12 * p, 1.0 + 0.15 * sin(p * PI), 1.0)
	# 精确矩形掌风判定（与 RectWarningNode 同宽同长）
	if not _hit_once and is_instance_valid(player):
		if NailongAttacks.point_in_rect_xz(player.global_position, _origin, _dir, Tuning.NAILONG_P2_PINGJING_WIDTH, 0.0, cur_front):
			_hit_once = true
			_apply_hit_to_player(Tuning.NAILONG_P2_PINGJING_DAMAGE, _origin, Tuning.NAILONG_P2_PINGJING_KNOCKBACK, "nailong_p2_pingjing", _dir)
			FX.spawn_sparks(player.global_position + Vector3(0.0, 1.1, 0.0), _dir, 16, FORM_COLORS["pingjing"])
	_vis_y = lerpf(Tuning.NAILONG_P2_PINGJING_FLOAT_HEIGHT * 0.85, 0.25, p)
	if p >= 1.0:
		clear_aux()
		_enter_recovery(Tuning.NAILONG_P2_PINGJING_RECOVERY_SEC)


# ===================== 2. 绷住 bengzhu —— 三连砸地 =====================

func _bengzhu_radius_for(idx: int) -> float:
	match idx:
		0:
			return Tuning.NAILONG_P2_BENGZHU_R1
		1:
			return Tuning.NAILONG_P2_BENGZHU_R2
		_:
			return Tuning.NAILONG_P2_BENGZHU_R3


func _start_bengzhu() -> void:
	stage_dur = Tuning.NAILONG_P2_BENGZHU_WINDUP_SEC
	_bengzhu_slam_idx = 0
	_bengzhu_slam_center = _origin
	_spawn_circle_warning(_bengzhu_slam_center, _bengzhu_radius_for(0), stage_dur, NailongAttacks.WARN_RED)
	FX.spawn_sparks(_origin + Vector3(0.0, 2.2, 0.0), Vector3.UP, 14, FORM_COLORS["bengzhu"])


func _step_bengzhu_windup() -> void:
	var p: float = clampf(stage_timer / maxf(stage_dur, 0.01), 0.0, 1.0)
	_vis_scale = Vector3(lerpf(1.0, 1.24, p), lerpf(1.0, 0.86, p), 1.0)
	_vis_y = sin(p * PI) * 0.35
	if p >= 1.0:
		_enter_bengzhu_active()


func _enter_bengzhu_active() -> void:
	stage = Stage.ACTIVE
	stage_timer = 0.0
	_sub_timer = 0.0
	_bengzhu_slam_idx = 0
	_set_form_pose("bengzhu", 1)
	_execute_bengzhu_slam(0)
	move_stage_changed.emit("bengzhu", "active")


func _execute_bengzhu_slam(idx: int) -> void:
	clear_warnings()
	var r: float = _bengzhu_radius_for(idx)
	_bengzhu_slam_center = boss.global_position
	_vis_y = 0.0
	_vis_scale = Vector3(1.36, 0.66, 1.0)
	SFX.play("sledge_slam", 2.0 + float(idx) * 0.25, 0.96 - float(idx) * 0.09)
	FX.add_trauma(0.55 + float(idx) * 0.14)
	MaodieAttacks.spawn_boss_ring(_bengzhu_slam_center, r, NailongAttacks.WARN_RED, 0.38)
	MaodieAttacks.spawn_boss_ring(_bengzhu_slam_center, r * 0.80, FORM_COLORS["bengzhu"], 0.30)
	FX.spawn_dust(_bengzhu_slam_center, Vector3.UP, 22 + idx * 6, Palette.RUBBLE_DUST, Vector3(r * 0.35, 0.4, r * 0.35))
	NaiFx.slam(_bengzhu_slam_center, r)
	if not NaiFx.on():
		FX.spawn_scorch_decal(_bengzhu_slam_center, r * 0.65)
	for i: int in range(0 if NaiFx.on() else 6 + idx * 2):
		var ang: float = TAU * float(i) / float(6 + idx * 2)
		var out_d := Vector3(cos(ang), 0.0, sin(ang))
		FX.spawn_debris(
			_bengzhu_slam_center + out_d * (r * 0.45) + Vector3(0.0, 0.3, 0.0),
			Debris3D.Kind.WOOD_CHIP,
			Vector3(0.28, 0.22, 0.28),
			Palette.WALL_BRICK_DUST,
			out_d * randf_range(3.5, 6.5) + Vector3(0.0, randf_range(3.2, 5.6), 0.0),
			Vector3(randf_range(-8.0, 8.0), randf_range(-8.0, 8.0), randf_range(-8.0, 8.0))
		)

	# 严格圆形判定：半径 = 本拳预警圆半径 R1 / R2 / R3
	if is_instance_valid(player):
		if NailongAttacks.point_in_circle_xz(player.global_position, _bengzhu_slam_center, r):
			_apply_hit_to_player(Tuning.NAILONG_P2_BENGZHU_DAMAGE, _bengzhu_slam_center, Tuning.NAILONG_P2_BENGZHU_KNOCKBACK, "nailong_p2_bengzhu")

	move_impact.emit("bengzhu")
	_bengzhu_slam_idx = idx + 1
	_sub_timer = 0.0
	if _bengzhu_slam_idx < 3:
		_spawn_circle_warning(boss.global_position, _bengzhu_radius_for(_bengzhu_slam_idx), Tuning.NAILONG_P2_BENGZHU_SLAM_GAP_SEC, NailongAttacks.WARN_RED)


func _step_bengzhu_active(delta: float) -> void:
	_sub_timer += delta
	var gap: float = Tuning.NAILONG_P2_BENGZHU_SLAM_GAP_SEC
	var p: float = clampf(_sub_timer / maxf(gap, 0.01), 0.0, 1.0)
	if _bengzhu_slam_idx < 3:
		# 抬拳准备下一拳砸地
		_vis_y = sin(p * PI) * (0.55 + float(_bengzhu_slam_idx) * 0.20)
		_vis_scale = Vector3(lerpf(1.32, 0.88, p), lerpf(0.70, 1.18, p), 1.0)
		if _sub_timer >= gap:
			_execute_bengzhu_slam(_bengzhu_slam_idx)
	else:
		_vis_scale = Vector3(lerpf(1.36, 1.0, p), lerpf(0.66, 1.0, p), 1.0)
		if _sub_timer >= 0.32:
			_enter_recovery(Tuning.NAILONG_P2_BENGZHU_RECOVERY_SEC)


# ===================== 3. 深度思考 sikao —— 思考者石化 =====================

func _predict_sikao_target(spread_index: int = 0) -> Vector3:
	if not is_instance_valid(player):
		return _origin + Vector3(0.0, 0.0, 4.0)
	var base_p: Vector3 = player.global_position
	var vel_v: Variant = player.get("velocity")
	var vel_xz := Vector3.ZERO
	if vel_v is Vector3:
		var v3: Vector3 = vel_v as Vector3
		vel_xz = Vector3(v3.x, 0.0, v3.z)
	var lead: Vector3 = vel_xz * Tuning.NAILONG_P2_SIKAO_PREDICT_SEC
	# 玩家静止时按索引略微错开形成覆盖阵型，移动时精确按速度预判
	if vel_xz.length_squared() < 0.25 and spread_index > 0:
		var ang: float = float(spread_index) * 2.1
		lead = Vector3(cos(ang), 0.0, sin(ang)) * 1.4
	var res: Vector3 = boss.call("clamp_position", base_p + lead) as Vector3
	sikao_last_predicted = res
	return res


func _spawn_sikao_bubble(idx: int) -> void:
	var target: Vector3 = _predict_sikao_target(idx)
	var flight_dur: float = 0.65
	var warn: MaodieAttacks.BossCircleWarningNode = _spawn_circle_warning(target, Tuning.NAILONG_P2_SIKAO_BUBBLE_RADIUS, flight_dur, FORM_COLORS["sikao"])
	var parent_3d: Node3D = _vfx_parent()
	var bubble_node: Node3D = null
	if NaiFx.on() and is_instance_valid(parent_3d):
		bubble_node = NaiFx.cloud(1.35)
		parent_3d.add_child(bubble_node)
		bubble_node.global_position = boss.global_position + Vector3(0.0, Tuning.NAILONG_HEIGHT * 0.92, 0.0)
		_aux_nodes.append(bubble_node)
	elif is_instance_valid(parent_3d):
		bubble_node = Node3D.new()
		bubble_node.name = "SikaoThoughtBubble_%d" % idx
		var ball := MeshInstance3D.new()
		ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sm := SphereMesh.new()
		sm.radius = 0.62
		sm.height = 1.12
		ball.mesh = sm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.92, 0.96, 1.0, 0.92)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.emission_enabled = true
		mat.emission = Color(0.68, 0.82, 1.0)
		mat.emission_energy_multiplier = 2.8
		ball.material_override = mat
		bubble_node.add_child(ball)
		# 小拖尾气泡
		var dot := MeshInstance3D.new()
		var dm := SphereMesh.new()
		dm.radius = 0.26
		dm.height = 0.52
		dot.mesh = dm
		dot.position = Vector3(-0.35, -0.58, 0.0)
		dot.material_override = mat
		bubble_node.add_child(dot)
		var start_p: Vector3 = boss.global_position + Vector3(0.0, Tuning.NAILONG_HEIGHT * 0.92, 0.0)
		parent_3d.add_child(bubble_node)
		bubble_node.global_position = start_p
		_aux_nodes.append(bubble_node)

	_sikao_bubbles.append({
		"start": boss.global_position + Vector3(0.0, Tuning.NAILONG_HEIGHT * 0.92, 0.0),
		"target": target,
		"age": 0.0,
		"dur": flight_dur,
		"node": bubble_node,
		"warn": warn,
		"exploded": false,
	})


func _detonate_sikao_bubble(b: Dictionary) -> void:
	if bool(b.get("exploded", false)):
		return
	b["exploded"] = true
	var tgt: Vector3 = b["target"] as Vector3
	var node: Variant = b.get("node", null)
	if is_instance_valid(node):
		(node as Node3D).queue_free()
	var warn: Variant = b.get("warn", null)
	if is_instance_valid(warn):
		(warn as Node3D).queue_free()
	SFX.play("bomb_explode", 0.9, 1.35)
	MaodieAttacks.spawn_boss_ring(tgt, Tuning.NAILONG_P2_SIKAO_BUBBLE_RADIUS, FORM_COLORS["sikao"], 0.34)
	FX.spawn_sparks(tgt + Vector3(0.0, 0.5, 0.0), Vector3.UP, 16, Color(0.80, 0.90, 1.0))
	FX.spawn_dust(tgt, Vector3.UP, 10, Palette.RUBBLE_DUST, Vector3(1.1, 0.3, 1.1))
	if NaiFx.on():
		ChunkBurst.burst(NaiFx.layer(), NaiFx.ground(tgt, 0.3), 14, [Color("#f6f3ea"), Color("#ffffff"), Color("#9db8da")], 0.42, 5.0, 7.0, 0.8, 0.8)
		ChunkBurst.slabs(NaiFx.layer(), NaiFx.ground(tgt, 0.0), Tuning.NAILONG_P2_SIKAO_BUBBLE_RADIUS * 0.9, HeroFx.stone(), 0.6, 0.36)
	if is_instance_valid(player):
		if NailongAttacks.point_in_circle_xz(player.global_position, tgt, Tuning.NAILONG_P2_SIKAO_BUBBLE_RADIUS):
			_apply_hit_to_player(Tuning.NAILONG_P2_SIKAO_DAMAGE, tgt, Tuning.NAILONG_P2_SIKAO_KNOCKBACK, "nailong_p2_sikao")
	move_impact.emit("sikao")


func _start_sikao() -> void:
	stage_dur = Tuning.NAILONG_P2_SIKAO_WINDUP_SEC
	_sikao_bubbles.clear()
	_sikao_spawned = 0
	_sikao_spawn_timer = 0.0
	# 立即生成第 1 个预判思想泡泡 + 预警圆
	_spawn_sikao_bubble(0)
	_sikao_spawned = 1
	_sikao_spawn_timer = 0.42


func _step_sikao_windup(delta: float) -> void:
	var p: float = clampf(stage_timer / maxf(stage_dur, 0.01), 0.0, 1.0)
	# 石像沉稳微颤
	_vis_scale = Vector3(1.0 + 0.015 * sin(_t * 4.0), 1.0 - 0.015 * sin(_t * 4.0), 1.0)
	_sikao_spawn_timer -= delta
	if _sikao_spawn_timer <= 0.0 and _sikao_spawned < Tuning.NAILONG_P2_SIKAO_BUBBLE_COUNT:
		_spawn_sikao_bubble(_sikao_spawned)
		_sikao_spawned += 1
		_sikao_spawn_timer = 0.38

	for b: Dictionary in _sikao_bubbles:
		if bool(b.get("exploded", false)):
			continue
		b["age"] = float(b["age"]) + delta
		var bp: float = clampf(float(b["age"]) / maxf(float(b["dur"]), 0.01), 0.0, 1.0)
		var node: Variant = b.get("node", null)
		if is_instance_valid(node):
			var st: Vector3 = b["start"] as Vector3
			var tg: Vector3 = b["target"] as Vector3
			var pos: Vector3 = st.lerp(tg, bp)
			pos.y += sin(bp * PI) * 3.0
			(node as Node3D).global_position = pos
		if bp >= 1.0:
			_detonate_sikao_bubble(b)

	if p >= 1.0:
		_execute_sikao_shatter()


func _execute_sikao_shatter() -> void:
	# 引爆剩余未炸泡泡，同时石像碎裂掉碎石、解除无敌
	for b: Dictionary in _sikao_bubbles:
		if not bool(b.get("exploded", false)):
			_detonate_sikao_bubble(b)
	clear_warnings()
	clear_aux()
	stage = Stage.ACTIVE
	stage_timer = 0.0
	stage_dur = Tuning.NAILONG_P2_SIKAO_ACTIVE_SEC
	_set_form_pose("sikao", 1)
	_vis_scale = Vector3(1.22, 0.84, 1.0)
	SFX.play("sledge_slam", 1.8, 1.18)
	FX.add_trauma(0.55)
	FX.spawn_dust(boss.global_position, Vector3.UP, 24, Color(0.68, 0.68, 0.72), Vector3(1.6, 0.6, 1.6))
	if NaiFx.on(): # 石头壳一块块崩掉，露出里面的软身子
		ChunkBurst.burst(NaiFx.layer(), boss.global_position + Vector3.UP * 1.6, 26, [Color("#9a9a96"), Color("#c9c8c2"), Color("#5a5a5c")], 0.72, 7.0, 7.5, 1.2, 1.1)
		HeroFx.crack(NaiFx.layer(), NaiFx.ground(boss.global_position, 0.0), 3.0, 4.0)
	for i: int in range(0 if NaiFx.on() else 14):
		var ang: float = TAU * float(i) / 14.0 + randf_range(-0.15, 0.15)
		var out_d := Vector3(cos(ang), 0.0, sin(ang))
		FX.spawn_debris(
			boss.global_position + out_d * randf_range(0.5, 1.4) + Vector3(0.0, randf_range(0.8, 2.4), 0.0),
			Debris3D.Kind.WOOD_CHIP,
			Vector3(0.34, 0.28, 0.34),
			Color(0.58, 0.60, 0.64),
			out_d * randf_range(3.2, 6.8) + Vector3(0.0, randf_range(2.8, 5.8), 0.0),
			Vector3(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0), randf_range(-10.0, 10.0))
		)
	move_stage_changed.emit("sikao", "active")


func _step_sikao_active() -> void:
	var p: float = clampf(stage_timer / maxf(stage_dur, 0.01), 0.0, 1.0)
	_vis_scale = Vector3(lerpf(1.22, 1.0, p), lerpf(0.84, 1.0, p), 1.0)
	if p >= 1.0:
		_enter_recovery(Tuning.NAILONG_P2_SIKAO_RECOVERY_SEC)


# ===================== 4. 恶魔 emo —— 恶魔冲锋 + 喷火 =====================

func _start_emo() -> void:
	stage_dur = Tuning.NAILONG_P2_EMO_WINDUP_SEC
	_emo_phase = 0
	_emo_breath_hit = false
	_seg_start = _origin
	_seg_len = _compute_clear_line_len(_seg_start, _dir, Tuning.NAILONG_P2_EMO_CHARGE_DIST)
	_spawn_charge_warning(_seg_start, _dir, Tuning.NAILONG_P2_EMO_CHARGE_WIDTH, _seg_len, stage_dur)


func _step_emo_windup() -> void:
	var p: float = clampf(stage_timer / maxf(stage_dur, 0.01), 0.0, 1.0)
	_vis_scale = Vector3(lerpf(1.0, 1.24, p), lerpf(1.0, 0.78, p), 1.0)
	_vis_lean_x = lerpf(0.0, 0.16, p)
	if p >= 1.0:
		_begin_emo_charge()


func _begin_emo_charge() -> void:
	clear_warnings()
	stage = Stage.ACTIVE
	stage_timer = 0.0
	_emo_phase = 0
	_traveled = 0.0
	_emo_next_fire_dist = 1.4
	_hit_once = false
	_set_form_pose("emo", 1)
	_vis_scale = Vector3(1.24, 0.84, 1.0)
	SFX.play("dash_whoosh", 1.9, 0.80)
	FX.add_trauma(0.40)
	FX.spawn_sparks(boss.global_position + Vector3(0.0, 1.0, 0.0), -_dir, 18, Color(1.0, 0.36, 0.10))
	move_impact.emit("emo")
	move_stage_changed.emit("emo", "active")


func _begin_emo_breath_warn() -> void:
	clear_warnings()
	_emo_phase = 1
	_sub_timer = 0.0
	_emo_breath_origin = boss.global_position
	_emo_breath_dir = _dir_to_player()
	_update_facing(_emo_breath_dir)
	_spawn_cone_warning(_emo_breath_origin, _emo_breath_dir, Tuning.NAILONG_P2_EMO_BREATH_RADIUS, Tuning.NAILONG_P2_EMO_BREATH_HALF_DEG, Tuning.NAILONG_P2_EMO_BREATH_WARN_SEC, Color(1.0, 0.30, 0.08))
	SFX.play("enemy_windup", 0.9, 0.82)


func _execute_emo_breath() -> void:
	clear_warnings()
	_emo_phase = 2
	_sub_timer = 0.0
	_set_form_pose("emo", 2)
	_vis_scale = Vector3(1.20, 0.90, 1.0)
	SFX.play("bomb_explode", 1.3, 1.10)
	FX.add_trauma(0.45)
	# 扇形火焰粒子流
	var half_rad: float = deg_to_rad(Tuning.NAILONG_P2_EMO_BREATH_HALF_DEG)
	NaiFx.breath(_emo_breath_origin, _emo_breath_dir, Tuning.NAILONG_P2_EMO_BREATH_RADIUS, half_rad)
	for i: int in range(0 if NaiFx.on() else 7):
		var frac: float = lerpf(-1.0, 1.0, float(i) / 6.0)
		var fdir: Vector3 = _emo_breath_dir.rotated(Vector3.UP, frac * half_rad)
		var fpos: Vector3 = _emo_breath_origin + fdir * (Tuning.NAILONG_P2_EMO_BREATH_RADIUS * 0.55) + Vector3(0.0, 0.6, 0.0)
		FX.spawn_sparks(fpos, fdir, 10, Color(1.0, 0.42, 0.08))
	# 精确扇形判定（与 ConeWarningNode 完全一致）
	if not _emo_breath_hit and is_instance_valid(player):
		if NailongAttacks.point_in_cone_xz(player.global_position, _emo_breath_origin, _emo_breath_dir, Tuning.NAILONG_P2_EMO_BREATH_RADIUS, Tuning.NAILONG_P2_EMO_BREATH_HALF_DEG):
			_emo_breath_hit = true
			_apply_hit_to_player(Tuning.NAILONG_P2_EMO_BREATH_DAMAGE, _emo_breath_origin, Tuning.NAILONG_P2_EMO_KNOCKBACK, "nailong_p2_emo_breath", _emo_breath_dir)
	move_impact.emit("emo")


func _step_emo_active(delta: float) -> void:
	if _emo_phase == 0:
		var step_d: float = Tuning.NAILONG_P2_EMO_CHARGE_SPEED * delta
		var prev_pos: Vector3 = boss.global_position
		var cand: Vector3 = prev_pos + _dir * step_d
		var blocked: bool = _is_dash_blocked(prev_pos, cand, _dir)
		var next_pos: Vector3 = prev_pos if blocked else (boss.call("clamp_position", cand) as Vector3)
		var moved: float = Vector2(next_pos.x - prev_pos.x, next_pos.z - prev_pos.z).length()
		boss.global_position = next_pos
		_traveled += maxf(moved, step_d * 0.35)
		_afterimage_timer -= delta
		if _afterimage_timer <= 0.0:
			_afterimage_timer = 0.065
			_spawn_afterimage(Color(1.0, 0.32, 0.12))
		if _traveled >= _emo_next_fire_dist:
			_emo_next_fire_dist += Tuning.NAILONG_P2_EMO_FIRE_STEP
			boss.call("spawn_hazard", boss.global_position, true)
		if not _hit_once and is_instance_valid(player):
			if NailongAttacks.point_in_capsule_xz(player.global_position, _seg_start, boss.global_position, Tuning.NAILONG_P2_EMO_CHARGE_WIDTH * 0.5):
				_hit_once = true
				_apply_hit_to_player(Tuning.NAILONG_P2_EMO_CHARGE_DAMAGE, boss.global_position, Tuning.NAILONG_P2_EMO_KNOCKBACK, "nailong_p2_emo_charge", _dir)
		if blocked or _traveled >= _seg_len:
			_begin_emo_breath_warn()
	elif _emo_phase == 1:
		_sub_timer += delta
		var wp: float = clampf(_sub_timer / maxf(Tuning.NAILONG_P2_EMO_BREATH_WARN_SEC, 0.01), 0.0, 1.0)
		_vis_scale = Vector3(lerpf(1.0, 1.18, wp), lerpf(1.0, 0.86, wp), 1.0)
		if _sub_timer >= Tuning.NAILONG_P2_EMO_BREATH_WARN_SEC:
			_execute_emo_breath()
	else:
		_sub_timer += delta
		if _sub_timer >= Tuning.NAILONG_P2_EMO_BREATH_ACTIVE_SEC:
			_enter_recovery(Tuning.NAILONG_P2_EMO_RECOVERY_SEC)


# ===================== 5. 神格 shenge —— 神罚 =====================

func _point_in_shenge_cross(pos: Vector3, extra: float = 0.0) -> bool:
	var w: float = Tuning.NAILONG_P2_SHENGE_CROSS_WIDTH + extra * 2.0
	var l: float = Tuning.NAILONG_P2_SHENGE_CROSS_LEN + extra
	return NailongAttacks.point_in_rect_xz(pos, _shenge_cross_center, Vector3(1.0, 0.0, 0.0), w, -l, l) \
		or NailongAttacks.point_in_rect_xz(pos, _shenge_cross_center, Vector3(0.0, 0.0, 1.0), w, -l, l)


func _spawn_shenge_cross_warnings(center: Vector3, dur: float) -> void:
	var w: float = Tuning.NAILONG_P2_SHENGE_CROSS_WIDTH
	var l: float = Tuning.NAILONG_P2_SHENGE_CROSS_LEN
	var col := Color(0.86, 0.56, 1.0)
	_spawn_rect_warning(center, Vector3(1.0, 0.0, 0.0), w, l, dur, col)
	_spawn_rect_warning(center, Vector3(-1.0, 0.0, 0.0), w, l, dur, col)
	_spawn_rect_warning(center, Vector3(0.0, 0.0, 1.0), w, l, dur, col)
	_spawn_rect_warning(center, Vector3(0.0, 0.0, -1.0), w, l, dur, col)


func _spawn_purple_pillar_vfx(pos: Vector3, radius: float) -> void:
	if NaiFx.on():
		NaiFx.pillar(pos, radius)
		return
	var parent_3d: Node3D = _vfx_parent()
	if not is_instance_valid(parent_3d):
		return
	var beam := MeshInstance3D.new()
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = Tuning.NAILONG_ENTRANCE_HEIGHT
	beam.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.74, 0.24, 1.0, 0.52)
	mat.emission_enabled = true
	mat.emission = Color(0.76, 0.30, 1.0)
	mat.emission_energy_multiplier = 3.8
	beam.material_override = mat
	parent_3d.add_child(beam)
	beam.global_position = pos + Vector3.UP * (cyl.height * 0.5)
	get_tree().create_timer(0.45).timeout.connect(func():
		if is_instance_valid(beam):
			beam.queue_free()
	)


func _spawn_holy_cross_vfx(center: Vector3) -> void:
	if NaiFx.on():
		NaiFx.cross(center, Tuning.NAILONG_P2_SHENGE_CROSS_WIDTH, Tuning.NAILONG_P2_SHENGE_CROSS_LEN)
		return
	var parent_3d: Node3D = _vfx_parent()
	if not is_instance_valid(parent_3d):
		return
	var w: float = Tuning.NAILONG_P2_SHENGE_CROSS_WIDTH
	var full_l: float = Tuning.NAILONG_P2_SHENGE_CROSS_LEN * 2.0
	for axis: int in range(2):
		var bar := MeshInstance3D.new()
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var box := BoxMesh.new()
		box.size = Vector3(full_l, 2.8, w) if axis == 0 else Vector3(w, 2.8, full_l)
		bar.mesh = box
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(1.0, 0.92, 0.65, 0.62)
		mat.emission_enabled = true
		mat.emission = Color(0.95, 0.78, 1.0)
		mat.emission_energy_multiplier = 4.8
		bar.material_override = mat
		parent_3d.add_child(bar)
		bar.global_position = center + Vector3(0.0, 1.4, 0.0)
		get_tree().create_timer(0.48).timeout.connect(func():
			if is_instance_valid(bar):
				bar.queue_free()
		)


func _start_shenge() -> void:
	stage_dur = Tuning.NAILONG_P2_SHENGE_WINDUP_SEC
	_shenge_invuln = true
	_shenge_phase = 0
	_shenge_pillar_idx = 0
	_shenge_target = boss.call("clamp_position", player.global_position) as Vector3 if is_instance_valid(player) else _origin + Vector3(0.0, 0.0, 4.0)
	_shenge_cross_center = _origin
	_spawn_circle_warning(_shenge_target, Tuning.NAILONG_P2_SHENGE_PILLAR_RADIUS, stage_dur, FORM_COLORS["shenge"])


func _step_shenge_windup() -> void:
	var p: float = clampf(stage_timer / maxf(stage_dur, 0.01), 0.0, 1.0)
	_vis_y = lerpf(0.0, Tuning.NAILONG_P2_SHENGE_FLOAT_HEIGHT, 1.0 - pow(1.0 - p, 2.0)) + sin(_t * 8.0) * 0.10
	if p >= 1.0:
		_enter_shenge_active()


func _enter_shenge_active() -> void:
	stage = Stage.ACTIVE
	stage_timer = 0.0
	_sub_timer = 0.0
	_shenge_phase = 0
	_set_form_pose("shenge", 1)
	_fire_shenge_pillar()
	move_stage_changed.emit("shenge", "active")


func _fire_shenge_pillar() -> void:
	clear_warnings()
	var pos: Vector3 = _shenge_target
	_spawn_purple_pillar_vfx(pos, Tuning.NAILONG_P2_SHENGE_PILLAR_RADIUS)
	SFX.play("sledge_slam", 1.7, 1.28)
	FX.add_trauma(0.42)
	MaodieAttacks.spawn_boss_ring(pos, Tuning.NAILONG_P2_SHENGE_PILLAR_RADIUS, FORM_COLORS["shenge"], 0.34)
	FX.spawn_sparks(pos + Vector3(0.0, 0.8, 0.0), Vector3.UP, 18, FORM_COLORS["shenge"])
	if is_instance_valid(player):
		if NailongAttacks.point_in_circle_xz(player.global_position, pos, Tuning.NAILONG_P2_SHENGE_PILLAR_RADIUS):
			_apply_hit_to_player(Tuning.NAILONG_P2_SHENGE_PILLAR_DAMAGE, pos, 2.4, "nailong_p2_shenge_pillar")
	move_impact.emit("shenge")

	_shenge_pillar_idx += 1
	_sub_timer = 0.0
	if _shenge_pillar_idx < Tuning.NAILONG_P2_SHENGE_PILLAR_COUNT:
		_shenge_target = boss.call("clamp_position", player.global_position) as Vector3 if is_instance_valid(player) else pos
		_spawn_circle_warning(_shenge_target, Tuning.NAILONG_P2_SHENGE_PILLAR_RADIUS, Tuning.NAILONG_P2_SHENGE_PILLAR_DELAY, FORM_COLORS["shenge"])
	else:
		_shenge_phase = 1
		_shenge_cross_center = boss.global_position
		_spawn_shenge_cross_warnings(_shenge_cross_center, Tuning.NAILONG_P2_SHENGE_CROSS_DELAY)


func _execute_shenge_cross() -> void:
	clear_warnings()
	_shenge_phase = 2
	_shenge_invuln = false
	_sub_timer = 0.0
	_set_form_pose("shenge", 2)
	_spawn_holy_cross_vfx(_shenge_cross_center)
	SFX.play("bomb_explode", 1.8, 0.92)
	FX.add_trauma(0.68)
	MaodieAttacks.spawn_boss_ring(_shenge_cross_center, 6.5, Color(1.0, 0.90, 0.55), 0.42)
	if is_instance_valid(player):
		if _point_in_shenge_cross(player.global_position, 0.0):
			_apply_hit_to_player(Tuning.NAILONG_P2_SHENGE_CROSS_DAMAGE, _shenge_cross_center, 4.2, "nailong_p2_shenge_cross")
	move_impact.emit("shenge")


func _step_shenge_active(delta: float) -> void:
	_sub_timer += delta
	_vis_y = Tuning.NAILONG_P2_SHENGE_FLOAT_HEIGHT + sin(_t * 8.0) * 0.12 if _shenge_phase < 2 else lerpf(Tuning.NAILONG_P2_SHENGE_FLOAT_HEIGHT, 0.0, clampf(_sub_timer / 0.38, 0.0, 1.0))
	if _shenge_phase == 0:
		if _sub_timer >= Tuning.NAILONG_P2_SHENGE_PILLAR_DELAY:
			_fire_shenge_pillar()
	elif _shenge_phase == 1:
		if _sub_timer >= Tuning.NAILONG_P2_SHENGE_CROSS_DELAY:
			_execute_shenge_cross()
	else:
		if _sub_timer >= 0.40:
			_enter_recovery(Tuning.NAILONG_P2_SHENGE_RECOVERY_SEC)


# ===================== 6. 愤怒 fennu —— 暴走三连撞 =====================

func _start_fennu() -> void:
	stage_dur = Tuning.NAILONG_P2_FENNU_WINDUP_SEC
	_fennu_charge_idx = 0
	_fennu_turning = false
	_seg_start = _origin
	_seg_len = _compute_clear_line_len(_seg_start, _dir, Tuning.NAILONG_P2_FENNU_DIST)
	_spawn_charge_warning(_seg_start, _dir, Tuning.NAILONG_P2_FENNU_WIDTH, _seg_len, stage_dur)
	FX.spawn_sparks(_origin + Vector3(0.0, 2.4, 0.0), Vector3.UP, 14, FORM_COLORS["fennu"])


func _step_fennu_windup() -> void:
	var p: float = clampf(stage_timer / maxf(stage_dur, 0.01), 0.0, 1.0)
	_vis_scale = Vector3(lerpf(1.0, 1.26, p), lerpf(1.0, 0.78, p), 1.0)
	if p >= 1.0:
		_begin_fennu_dash()


func _begin_fennu_dash() -> void:
	clear_warnings()
	stage = Stage.ACTIVE
	if _fennu_charge_idx == 0:
		stage_timer = 0.0
	_fennu_turning = false
	_traveled = 0.0
	_hit_once = false
	_set_form_pose("fennu", 1)
	_vis_scale = Vector3(1.26, 0.84, 1.0)
	SFX.play("dash_whoosh", 1.9, 0.90 + float(_fennu_charge_idx) * 0.12)
	NaiFx.crown(boss.global_position, 2.2, 1.0, NaiFx.HOT, -_dir, 1.0)
	FX.add_trauma(0.35)
	FX.spawn_dust(boss.global_position, -_dir, 16, Palette.RUBBLE_DUST, Vector3(1.0, 0.35, 1.0))
	move_impact.emit("fennu")
	if _fennu_charge_idx == 0:
		move_stage_changed.emit("fennu", "active")


func _step_fennu_active(delta: float) -> void:
	if _fennu_turning:
		_sub_timer += delta
		var tp: float = clampf(_sub_timer / maxf(Tuning.NAILONG_P2_FENNU_TURN_SEC, 0.01), 0.0, 1.0)
		_vis_scale = Vector3(lerpf(1.22, 1.08, tp), lerpf(0.80, 0.92, tp), 1.0)
		if _sub_timer >= Tuning.NAILONG_P2_FENNU_TURN_SEC:
			_begin_fennu_dash()
		return

	var step_d: float = Tuning.NAILONG_P2_FENNU_SPEED * delta
	var prev_pos: Vector3 = boss.global_position
	var cand: Vector3 = prev_pos + _dir * step_d
	var blocked: bool = _is_dash_blocked(prev_pos, cand, _dir)
	var next_pos: Vector3 = prev_pos if blocked else (boss.call("clamp_position", cand) as Vector3)
	var moved: float = Vector2(next_pos.x - prev_pos.x, next_pos.z - prev_pos.z).length()
	boss.global_position = next_pos
	_traveled += maxf(moved, step_d * 0.35)

	_afterimage_timer -= delta
	if _afterimage_timer <= 0.0:
		_afterimage_timer = 0.055
		_spawn_afterimage(FORM_COLORS["fennu"])

	if not _hit_once and is_instance_valid(player):
		if NailongAttacks.point_in_capsule_xz(player.global_position, _seg_start, boss.global_position, Tuning.NAILONG_P2_FENNU_WIDTH * 0.5):
			_hit_once = true
			_apply_hit_to_player(Tuning.NAILONG_P2_FENNU_DAMAGE, boss.global_position, Tuning.NAILONG_P2_FENNU_KNOCKBACK, "nailong_p2_fennu", _dir)

	if blocked or _traveled >= _seg_len:
		_fennu_charge_idx += 1
		if _fennu_charge_idx < Tuning.NAILONG_P2_FENNU_CHARGES:
			# 急刹调头 + 铺设下一段直线预警
			_fennu_turning = true
			_sub_timer = 0.0
			_set_form_pose("fennu", 2)
			SFX.play("dash_bonk", 1.2, 1.15)
			FX.spawn_dust(boss.global_position, _dir, 14, Palette.RUBBLE_DUST, Vector3(1.1, 0.3, 1.1))
			_seg_start = boss.global_position
			_dir = _dir_to_player()
			_update_facing(_dir)
			_seg_len = _compute_clear_line_len(_seg_start, _dir, Tuning.NAILONG_P2_FENNU_DIST)
			_spawn_charge_warning(_seg_start, _dir, Tuning.NAILONG_P2_FENNU_WIDTH, _seg_len, Tuning.NAILONG_P2_FENNU_TURN_SEC)
		else:
			_enter_recovery(Tuning.NAILONG_P2_FENNU_RECOVERY_SEC)


# ===================== 7. 忧郁 youyu —— 泪如雨下 =====================

func _start_youyu() -> void:
	stage_dur = Tuning.NAILONG_P2_YOUYU_WINDUP_SEC
	_youyu_waves_fired = 0
	_youyu_puddle_spawned = false
	_spawn_circle_warning(_origin, Tuning.NAILONG_P2_YOUYU_RADIUS, stage_dur, FORM_COLORS["youyu"])


func _step_youyu_windup() -> void:
	var p: float = clampf(stage_timer / maxf(stage_dur, 0.01), 0.0, 1.0)
	_vis_scale = Vector3(1.0 + 0.06 * sin(_t * 16.0), 1.0 - 0.06 * sin(_t * 16.0), 1.0)
	if p >= 1.0:
		_enter_youyu_active()


func _spawn_tear_wave(wave_idx: int) -> void:
	var parent_node: Node = get_tree().current_scene
	if not is_instance_valid(parent_node):
		return
	var count: int = Tuning.NAILONG_P2_YOUYU_BULLETS
	var angle_off: float = float(wave_idx) * (PI / float(maxi(count, 1)))
	SFX.play("enemy_windup", 0.9, 1.28)
	for i: int in range(count):
		var ang: float = TAU * float(i) / float(count) + angle_off
		var d := Vector3(cos(ang), 0.0, sin(ang))
		var proj := preload("res://boss/nailong_projectile.gd").new()
		parent_node.add_child(proj)
		proj.setup(_origin + Vector3(0.0, 1.15, 0.0) + d * 0.7, d, boss, Tuning.NAILONG_P2_YOUYU_BULLET_DAMAGE)
		# 泪弹染成冰蓝发光色
		var cmat: Variant = proj.get("_core_mat")
		if cmat is StandardMaterial3D:
			(cmat as StandardMaterial3D).albedo_color = Color(0.45, 0.85, 1.0)
			(cmat as StandardMaterial3D).emission = Color(0.28, 0.74, 1.0)
		var tmat: Variant = proj.get("_tail_mat")
		if tmat is StandardMaterial3D:
			(tmat as StandardMaterial3D).albedo_color = Color(0.22, 0.56, 0.96, 0.85)
			(tmat as StandardMaterial3D).emission = Color(0.24, 0.65, 1.0)


func _spawn_youyu_puddle() -> void:
	if _youyu_puddle_spawned:
		return
	_youyu_puddle_spawned = true
	var parent_node: Node = get_tree().current_scene
	if not is_instance_valid(parent_node):
		return
	var hazard := preload("res://boss/nailong_hazard.gd").new()
	parent_node.add_child(hazard)
	hazard.setup(
		_origin,
		player,
		Color(0.24, 0.64, 0.96),
		Tuning.NAILONG_P2_YOUYU_PUDDLE_RADIUS,
		Tuning.NAILONG_P2_YOUYU_PUDDLE_DAMAGE,
		Tuning.NAILONG_P2_YOUYU_PUDDLE_SLOW,
		false
	)
	MaodieAttacks.spawn_boss_ring(_origin, Tuning.NAILONG_P2_YOUYU_PUDDLE_RADIUS, FORM_COLORS["youyu"], 0.40)


func _enter_youyu_active() -> void:
	clear_warnings()
	stage = Stage.ACTIVE
	stage_timer = 0.0
	stage_dur = Tuning.NAILONG_P2_YOUYU_ACTIVE_SEC
	_set_form_pose("youyu", 1)
	_vis_scale = Vector3(1.16, 0.86, 1.0)
	NaiFx.crown(_origin, Tuning.NAILONG_P2_YOUYU_RADIUS, 2.0, NaiFx.TEAR)
	FX.spawn_sparks(_origin + Vector3(0.0, 1.5, 0.0), Vector3.UP, 20, FORM_COLORS["youyu"])
	MaodieAttacks.spawn_boss_ring(_origin, Tuning.NAILONG_P2_YOUYU_RADIUS, FORM_COLORS["youyu"], 0.35)
	# 精确圆内泪涌判定（与前摇预警圆完全一致）
	if not _hit_once and is_instance_valid(player):
		if NailongAttacks.point_in_circle_xz(player.global_position, _origin, Tuning.NAILONG_P2_YOUYU_RADIUS):
			_hit_once = true
			_apply_hit_to_player(Tuning.NAILONG_P2_YOUYU_SPLASH_DAMAGE, _origin, 2.2, "nailong_p2_youyu")
	_spawn_tear_wave(0)
	_youyu_waves_fired = 1
	move_impact.emit("youyu")
	move_stage_changed.emit("youyu", "active")


func _step_youyu_active() -> void:
	var p: float = clampf(stage_timer / maxf(stage_dur, 0.01), 0.0, 1.0)
	_vis_scale = Vector3(1.04 + 0.08 * sin(_t * 18.0), 0.94 - 0.08 * sin(_t * 18.0), 1.0)
	var target_waves: int = Tuning.NAILONG_P2_YOUYU_WAVES
	if _youyu_waves_fired < target_waves and p >= float(_youyu_waves_fired) / float(maxi(target_waves, 1)):
		_spawn_tear_wave(_youyu_waves_fired)
		_youyu_waves_fired += 1
	if p >= 1.0:
		_spawn_youyu_puddle()
		_enter_recovery(Tuning.NAILONG_P2_YOUYU_RECOVERY_SEC)


# ===================== 8. 高兴 gaoxing —— 笑到打滚 =====================

func _start_gaoxing() -> void:
	stage_dur = Tuning.NAILONG_P2_GAOXING_WINDUP_SEC
	_seg_start = _origin
	_seg_len = _compute_clear_line_len(_seg_start, _dir, Tuning.NAILONG_P2_GAOXING_DIST)
	_spawn_charge_warning(_seg_start, _dir, Tuning.NAILONG_P2_GAOXING_WIDTH, _seg_len, stage_dur)
	if NaiFx.on():
		for i: int in range(3):
			NaiFx.shout(_origin + Vector3((i - 1) * 1.5, 3.0, -1.4), "哈", FORM_COLORS["gaoxing"], 1.25)
	else:
		FX.spawn_popup(_origin + Vector3(0.0, Tuning.NAILONG_HEIGHT + 0.4, 0.0), "哈哈哈!", false, FORM_COLORS["gaoxing"])


func _step_gaoxing_windup() -> void:
	var p: float = clampf(stage_timer / maxf(stage_dur, 0.01), 0.0, 1.0)
	var laugh: float = sin(_t * 22.0)
	_vis_scale = Vector3(1.0 + 0.10 * laugh, 1.0 - 0.10 * laugh, 1.0)
	_vis_lean_x = lerpf(0.0, -0.22, p)
	_vis_tilt_z = sin(_t * 14.0) * 0.10
	if p >= 1.0:
		_begin_gaoxing_roll()


func _begin_gaoxing_roll() -> void:
	clear_warnings()
	stage = Stage.ACTIVE
	stage_timer = 0.0
	_traveled = 0.0
	_hit_once = false
	_roll_angle = 0.0
	_set_form_pose("gaoxing", 1)
	# 将旋转中心校准到团球视觉球心（gaoxing_1 球心位于 516px 画布下方 ~72px 处）
	if sprite != null and sprite.texture != null:
		sprite.offset = Vector2(0.0, 72.0)
		var h: float = float(sprite.texture.get_height()) * sprite.pixel_size
		sprite.position.y = h * 0.5 - 72.0 * sprite.pixel_size
	SFX.play("dash_whoosh", 1.8, 1.15)
	FX.add_trauma(0.32)
	FX.spawn_dust(boss.global_position, -_dir, 16, Palette.RUBBLE_DUST, Vector3(1.1, 0.3, 1.1))
	move_impact.emit("gaoxing")
	move_stage_changed.emit("gaoxing", "active")


func _step_gaoxing_active(delta: float) -> void:
	var step_d: float = Tuning.NAILONG_P2_GAOXING_SPEED * delta
	var prev_pos: Vector3 = boss.global_position
	var cand: Vector3 = prev_pos + _dir * step_d
	var blocked: bool = _is_dash_blocked(prev_pos, cand, _dir)
	var next_pos: Vector3 = prev_pos if blocked else (boss.call("clamp_position", cand) as Vector3)
	var moved: float = Vector2(next_pos.x - prev_pos.x, next_pos.z - prev_pos.z).length()
	boss.global_position = next_pos
	_traveled += maxf(moved, step_d * 0.35)

	# 滚动时贴图绕自身球心高速旋转
	var spin_sign: float = 1.0 if _facing_left else -1.0
	_roll_angle += spin_sign * Tuning.NAILONG_P2_GAOXING_SPIN_SPEED * delta
	if sprite != null:
		sprite.rotation.z = _roll_angle
	_vis_y = absf(sin(_t * 16.0)) * 0.20

	_afterimage_timer -= delta
	if _afterimage_timer <= 0.0:
		_afterimage_timer = 0.075
		_spawn_afterimage(FORM_COLORS["gaoxing"])
		_sub_step += 1
		if _sub_step % 3 == 0:
			NaiFx.shout(boss.global_position + Vector3(0.0, 2.6, -0.8), "哈", FORM_COLORS["gaoxing"], 1.0, 0.4)
			NaiFx.plop(boss.global_position, 1.2)
		FX.spawn_dust(boss.global_position, -_dir, 4, Palette.RUBBLE_DUST, Vector3(0.7, 0.25, 0.7))

	if not _hit_once and is_instance_valid(player):
		if NailongAttacks.point_in_capsule_xz(player.global_position, _seg_start, boss.global_position, Tuning.NAILONG_P2_GAOXING_WIDTH * 0.5):
			_hit_once = true
			_apply_hit_to_player(Tuning.NAILONG_P2_GAOXING_DAMAGE, boss.global_position, Tuning.NAILONG_P2_GAOXING_KNOCKBACK, "nailong_p2_gaoxing", _dir)

	if blocked or _traveled >= _seg_len:
		_reset_sprite_spin()
		_enter_recovery(Tuning.NAILONG_P2_GAOXING_RECOVERY_SEC)


# ===================== 硬直阶段 & 通用辅助 =====================

func _enter_recovery(dur: float) -> void:
	clear_warnings()
	_reset_sprite_spin()
	_shenge_invuln = false
	stage = Stage.RECOVERY
	stage_timer = 0.0
	stage_dur = maxf(0.25, dur)
	_vis_y = 0.0
	_vis_lean_x = 0.0
	_vis_tilt_z = 0.0
	_vis_scale = Vector3.ONE
	if not current.is_empty():
		_set_form_pose(current, 2)
		move_stage_changed.emit(current, "recovery")


func _step_recovery() -> void:
	var p: float = clampf(stage_timer / maxf(stage_dur, 0.01), 0.0, 1.0)
	var pant: float = sin(_t * 7.5)
	_vis_scale = Vector3(1.0 + 0.04 * pant, 1.0 - 0.04 * pant, 1.0)
	_vis_tilt_z = sin(_t * 7.0) * 0.12 if current == "sikao" else 0.0
	if p >= 1.0:
		var prev_id: String = current
		clear_aux()
		current = ""
		stage = Stage.IDLE
		stage_timer = 0.0
		cooldown = Tuning.NAILONG_P2_MOVE_GAP / StageRun.pace_rule()
		_vis_y = 0.0
		_vis_scale = Vector3.ONE
		_vis_tilt_z = 0.0
		_vis_lean_x = 0.0
		if is_instance_valid(caption):
			caption.text = ""
		if not active_form_id.is_empty():
			_set_idle_pose(active_form_id)
		elif not prev_id.is_empty():
			_set_idle_pose(prev_id)


func _is_dash_blocked(prev_pos: Vector3, candidate: Vector3, dir_xz: Vector3) -> bool:
	var w3d: World3D = boss.get_world_3d()
	if w3d != null:
		var q := PhysicsRayQueryParameters3D.create(prev_pos + Vector3.UP, candidate + dir_xz * 0.85 + Vector3.UP, 1)
		q.collide_with_areas = false
		q.collide_with_bodies = true
		if not w3d.direct_space_state.intersect_ray(q).is_empty():
			return true
	if is_instance_valid(boss) and not bool(boss.call("inside_arena", candidate)):
		return true
	return false


# ===================== 主循环：两招之间移动靠近 + 三段推进 + 视觉同步 =====================

func _physics_process(delta: float) -> void:
	if not is_instance_valid(boss) or RunState.run_ended or bool(boss.get("begging")):
		return
	_t += delta
	if not enabled or not is_instance_valid(player):
		_sync_visuals()
		return

	if stage == Stage.IDLE:
		_step_idle_chase(delta)
	else:
		stage_timer += delta
		match stage:
			Stage.WINDUP:
				match current:
					"cien":
						_step_cien_windup(delta)
					"pingjing":
						_step_pingjing_windup(delta)
					"bengzhu":
						_step_bengzhu_windup()
					"sikao":
						_step_sikao_windup(delta)
					"emo":
						_step_emo_windup()
					"shenge":
						_step_shenge_windup()
					"fennu":
						_step_fennu_windup()
					"youyu":
						_step_youyu_windup()
					"gaoxing":
						_step_gaoxing_windup()
			Stage.ACTIVE:
				match current:
					"cien":
						_step_cien_active(delta)
					"pingjing":
						_step_pingjing_active(delta)
					"bengzhu":
						_step_bengzhu_active(delta)
					"sikao":
						_step_sikao_active()
					"emo":
						_step_emo_active(delta)
					"shenge":
						_step_shenge_active(delta)
					"fennu":
						_step_fennu_active(delta)
					"youyu":
						_step_youyu_active()
					"gaoxing":
						_step_gaoxing_active(delta)
			Stage.RECOVERY:
				_step_recovery()

	# 脚底微尘增强接地感
	if _vis_y < 0.45:
		_ambient_dust_timer -= delta
		if _ambient_dust_timer <= 0.0:
			_ambient_dust_timer = 0.34 if stage == Stage.IDLE else 0.50
			var off := Vector3(randf_range(-1.1, 1.1), 0.08, randf_range(-0.15, 0.32))
			FX.spawn_dust(boss.global_position + off, Vector3.UP, 2, Palette.RUBBLE_DUST, Vector3(0.65, 0.16, 0.42))

	_sync_visuals()


func _step_idle_chase(delta: float) -> void:
	var to_p := Vector3(player.global_position.x - boss.global_position.x, 0.0, player.global_position.z - boss.global_position.z)
	var d: float = to_p.length()
	if d > 0.2:
		_update_facing(to_p / d)

	var spd_mult: float = Tuning.NAILONG_RAGE_MULT if active_form == 6 else 1.0
	if not active_form_id.is_empty():
		gait.step(boss, player, delta, Tuning.NAILONG_P2_MOVE_SPEED * spd_mult, Tuning.NAILONG_P2_KEEP_DIST, String(NaiGait.OF.get(active_form_id, "hop")), NaiFx.TEAR if active_form == 7 else NaiFx.MILK)
		_vis_y = gait.y
		_vis_scale = gait.scale
		_vis_tilt_z = gait.tilt
	elif d > Tuning.NAILONG_P2_KEEP_DIST:
		var spd: float = Tuning.NAILONG_P2_MOVE_SPEED * spd_mult
		var step_dir: Vector3 = to_p / d
		var next_p: Vector3 = boss.call("clamp_position", boss.global_position + step_dir * spd * delta) as Vector3
		var w3d: World3D = boss.get_world_3d()
		var blocked: bool = false
		if w3d != null:
			var q := PhysicsRayQueryParameters3D.create(boss.global_position + Vector3.UP, next_p + step_dir * 0.9 + Vector3.UP, 1)
			q.collide_with_areas = false
			q.collide_with_bodies = true
			blocked = not w3d.direct_space_state.intersect_ray(q).is_empty()
		if not blocked:
			boss.global_position = next_p
		_vis_y = absf(sin(_t * 10.2)) * 0.28
		_vis_scale = Vector3(1.0 + 0.05 * cos(_t * 10.2), 1.0 - 0.05 * cos(_t * 10.2), 1.0)
		_vis_tilt_z = sin(_t * 5.1) * 0.06
	else:
		if active_form == 8:
			# 高兴形态待机保留轻微捧腹大笑晃动感（与笑到打滚合并）
			var bob: float = sin(_t * 12.0)
			_vis_y = absf(bob) * 0.14
			_vis_scale = Vector3(1.0 + 0.07 * bob, 1.0 - 0.07 * bob, 1.0)
			_vis_tilt_z = sin(_t * 6.5) * 0.09
		else:
			_vis_y = absf(sin(_t * 5.2)) * 0.10
			_vis_scale = Vector3(1.0 + 0.03 * sin(_t * 5.2), 1.0 - 0.03 * sin(_t * 5.2), 1.0)
			_vis_tilt_z = 0.0
	_vis_lean_x = 0.0

	if active_form >= 0 and not active_form_id.is_empty():
		cooldown -= delta * spd_mult
		if cooldown <= 0.0:
			begin(active_form_id)


func _sync_visuals() -> void:
	if sprite_pivot == null or sprite == null:
		return
	var hit_shake: bool = is_instance_valid(boss) and float(boss.get("_hit_shake_timer")) > 0.0
	var windup_shake: bool = stage == Stage.WINDUP and current not in ["pingjing", "sikao", "shenge"]
	var jitter := Vector3.ZERO
	if hit_shake or windup_shake:
		var amp: float = 0.17 if hit_shake else 0.10
		jitter = Vector3(sin(_t * 76.0) * amp, cos(_t * 84.0) * amp * 0.45, 0.0)

	sprite_pivot.position = Vector3(jitter.x, _vis_y + jitter.y, jitter.z)
	sprite_pivot.scale = _vis_scale
	sprite_pivot.rotation = Vector3(_base_pitch + _vis_lean_x, 0.0, _vis_tilt_z)
	sprite.flip_h = _facing_left

	var hit_flash: bool = is_instance_valid(boss) and float(boss.get("_flash_timer")) > 0.0
	if hit_flash:
		sprite.modulate = Color(1.6, 1.5, 1.45, 1.0)
	elif is_move_invulnerable() or (active_form == 5 and float(boss.get("form_age")) < Tuning.NAILONG_DIVINE_DURATION):
		var pulse: float = 0.5 + 0.5 * sin(_t * 16.0)
		if current == "sikao":
			sprite.modulate = Color(lerpf(0.86, 1.04, pulse), lerpf(0.88, 1.06, pulse), lerpf(0.94, 1.12, pulse), 1.0)
		else:
			sprite.modulate = Color(1.0, lerpf(0.84, 1.05, pulse), 1.0, 1.0)
	elif stage == Stage.WINDUP:
		var wp: float = 0.5 + 0.5 * sin(_t * 24.0)
		var fcol: Color = FORM_COLORS.get(current, Color.WHITE) as Color
		sprite.modulate = Color.WHITE.lerp(fcol.lightened(0.45), 0.16 + wp * 0.16)
	else:
		sprite.modulate = Color.WHITE

	if is_instance_valid(caption):
		var head_h: float = Tuning.NAILONG_HEIGHT * maxf(0.92, _vis_scale.y)
		caption.position = Vector3(0.0, head_h * 0.96 + _vis_y + 0.72, -head_h * 0.56)

	var world_sz: Vector2 = NailongVisual.texture_world_size(sprite, sprite_pivot)
	var width_ratio: float = clampf(world_sz.x / 3.55, 0.65, 1.85)
	var air_sc: float = clampf(1.0 - _vis_y * 0.085, 0.38, 1.25)
	if is_instance_valid(ground_shadow):
		ground_shadow.scale = Vector3(width_ratio * air_sc, 1.0, air_sc)
	if is_instance_valid(ground_shadow_outer):
		ground_shadow_outer.scale = Vector3(width_ratio * air_sc, 1.0, air_sc)
	if is_instance_valid(base_dust_root):
		base_dust_root.visible = _vis_y < 0.65
		if base_dust_root.visible:
			for i: int in range(base_dust_puffs.size()):
				var pf: MeshInstance3D = base_dust_puffs[i]
				if is_instance_valid(pf):
					var wob: float = 1.0 + 0.08 * sin(_t * 4.5 + float(i) * 1.4)
					pf.scale = Vector3(wob * width_ratio * 0.9, wob, 1.0)
