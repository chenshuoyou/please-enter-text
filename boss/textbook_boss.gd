class_name TextbookBoss
extends CharacterBody3D
## 课本 Boss 通用本体脚本：《高等数学 第七版》与《大学物理 第三版》共用一套状态机，切换招式表与智者阵容。
## 一阶段是立体的大书自己打；二阶段学者从书页里站起来，踩着摊开的书滑着走：先七位接力，再两两搭档出组合技。
## 尊重历史人物：真人画像只在右上角名牌整张展示，场上的是代码搭的铜版画小人，不贴照片、不丑化。

signal battle_started(max_hp: int)
signal hp_changed(cur_hp: int, max_hp: int)
signal phase2_started()
signal exam_week_changed(days_left: int, active: bool)
signal attack_started(skill_id: String, phase: int, sage_id: String)
signal attack_impact(skill_id: String, phase: int, sage_id: String)
signal ultimate_started(ult_id: String, center: Vector3, radius: float, fixed_point: Vector3)
signal ultimate_countdown_tick(seconds_left: float, ult_id: String, active: bool)
signal nuke_detonated(center: Vector3, radius: float)
signal zero_snapshot_requested()
signal zero_detonated(center: Vector3, radius: float, fixed_point: Vector3, player_zeroed: bool, saved_by_fixed_point: bool)
signal poincare_choice_requested()
signal defeated(book_type: String, world_pos: Vector3)

enum State {
	INTRO = 0,
	IDLE_HOVER = 1,
	SKILL_WINDUP = 2,
	SKILL_EXEC = 3,
	SKILL_RECOVER = 4,
	PHASE2_TRANSITION = 5,
	ULT_COUNTDOWN = 6,
	ULT_POST_WAIT = 7,
	POINCARE_WAIT = 8,
	DEFEATED = 9,
	SAGE_ENTER = 10, # 从书页里弹起来
	SAGE_LEAVE = 12, # 合书退场
	BIG = 13, # 压场招
}

var book_type: String = TextbookDefs.BOOK_MATH
var book_def: Dictionary = {}
var max_hp: int = 340
var hp: int = 340
var phase: int = 1
var demo_hp_floor: int = 0 # 仅用于 --autoplay 展示全招式时的血量保底（正常游玩始终为 0）

var _player: Node3D = null
var _world: Node = null
var _bounds: Rect2 = Rect2(-98.0, -68.0, 196.0, 136.0)
var _state: int = State.INTRO
var _state_timer: float = 0.0
var _state_dur: float = 1.4
var _t: float = 0.0
var _built: bool = false
var _defeated_flag: bool = false
var _phase2_triggered: bool = false
var _final_week_active: bool = false
var _exam_days: int = 7
var _exam_tick_accum: float = 0.0

# 视觉节点
var _tex_closed: Texture2D = null
var _tex_open: Texture2D = null
var _sprite: Sprite3D = null
var _shadow: MeshInstance3D = null
var _is_open_pose: bool = false
var _hover_height: float = 0.75
var _flash_timer: float = 0.0
var _page_particle_timer: float = 0.0
var _base_pixel_size: float = 0.004
const BOOK_VISUAL_SCALE := 1.6

# 演员：立体大书 + 从书里走出来的智者
var _act: SageAct = null
var _sid: String = ""
var _beats: Array[String] = [] # 这一节接下来要做的事
var _lesson: int = -1 # 第几节
var _lesson_done: int = 0 # 讲完几节
var _only_sages: Array[String] = [] # 验收用
var _only_combo: Array[String] = []
var _slide := Vector3.ZERO # 踩着书滑行的速度
var _face_lock: bool = false
var _smash_cd: float = 0.0
var _page_at: Vector3 = Vector3.ZERO
var _was_at: Vector3 = Vector3.ZERO
var _speed: float = 0.0
var _ult_sages: Array[SageRig] = []

# 招式队列
var _p1_queue: Array[String] = ["page_blades", "fill_blank", "book_slam", "big", "homework_bomb", "highlighter", "fail_stamp"]
var _p1_idx: int = 0
var _p2_queue: Array[Dictionary] = [] # 每位智者一项 {id, skills}
var _p2_idx: int = 0
var _cur_skill: Dictionary = {}
var _skill_impact_done: bool = false
var _skill_sub_timer: float = 0.0
var _skill_sub_count: int = 0
var _slam_target: Vector3 = Vector3.ZERO
var _slam_start: Vector3 = Vector3.ZERO
var _active_warning: Node3D = null

# 海森堡测不准虚影
var _heisenberg_clones: Array[Node3D] = []
var _heisenberg_active: bool = false
var _heisenberg_jump_timer: float = 0.0
var _heisenberg_origin: Vector3 = Vector3.ZERO

# 终末技状态
var _ult_started: bool = false
var _ult_id: String = "zero"
var _ult_center: Vector3 = Vector3.ZERO
var _ult_zone: TextbookAttacks.UltimateZoneNode = null
var _ult_fixed_point: Vector3 = Vector3.ZERO
var _ult_countdown: float = 10.0
var _ult_snapshot_taken: bool = false
var _ult_mascot_warn_cd: float = 0.0
var _poincare_rewind_used: bool = false
var _waiting_poincare_choice: bool = false


func setup(p_book_type: String, p_player: Node3D, p_bounds: Rect2, spawn_pos: Vector3, p_world: Node = null) -> void:
	book_type = p_book_type if (p_book_type == TextbookDefs.BOOK_MATH or p_book_type == TextbookDefs.BOOK_PHYSICS) else TextbookDefs.BOOK_MATH
	book_def = TextbookDefs.get_book_def(book_type)
	_ult_id = String(book_def.get("ult_id", "zero"))
	_player = p_player
	_world = p_world
	_bounds = p_bounds
	max_hp = Investigation.boss_hp("课本", Tuning.TEXTBOOK_MAX_HP, 1.0, float(get_meta("boss_multiplier", 1.0)))
	hp = max_hp
	phase = 1

	_tex_closed = load(String(book_def["closed_tex"])) as Texture2D
	_tex_open = load(String(book_def["open_tex"])) as Texture2D

	_p2_queue.clear()
	for s_def: Dictionary in (book_def["sages"] as Array):
		_p2_queue.append(s_def)
	for arg: String in OS.get_cmdline_user_args(): # 验收和录像用：--sage=newton,einstein 只上这几位；--boss-move=fill_blank 一阶段只出这几招
		if arg.begins_with("--sage="):
			var want: PackedStringArray = arg.trim_prefix("--sage=").split(",", false)
			var only: Array[Dictionary] = []
			for w: String in want:
				for s: Dictionary in _p2_queue:
					if String(s["id"]) == w:
						only.append(s)
			if not only.is_empty():
				_p2_queue = only
				_only_sages.assign(want)
		elif arg.begins_with("--combo="): # 验收和录像用：二阶段只出这几个组合技
			_only_combo.assign(arg.trim_prefix("--combo=").split(",", false))
		elif arg.begins_with("--boss-move="):
			_p1_queue.assign(arg.trim_prefix("--boss-move=").split(",", false))
			_only_big = _p1_queue.size() == 1 and _p1_queue[0] == "big"

	var gy: float = FX.sample_ground_y(spawn_pos, Tuning.BLOCK_ROAD_Y)
	global_position = Vector3(spawn_pos.x, gy, spawn_pos.z)
	if is_inside_tree() and not _built:
		_build_visuals()

	_state = State.INTRO
	_state_timer = 0.0
	_state_dur = Tuning.TEXTBOOK_INTRO_SEC
	_set_book_pose(false)
	SFX.play("card_slot_full", 2.0)
	FX.add_trauma(0.45)
	FX.spawn_landing_ring(global_position, 4.5)
	battle_started.emit(max_hp)
	if OS.get_cmdline_user_args().has("--boss-log"):
		attack_started.connect(func(id: String, _p: int, what: String) -> void: print("[课本] 第%d节 %s %s 血%d/%d" % [_lesson, id, what, hp, max_hp]))
	if OS.get_cmdline_user_args().has("--boss-p2"): # 验收用：直接从二阶段开打
		hp = roundi(max_hp * Tuning.TEXTBOOK_PHASE2_HP_RATIO)
		_begin_phase2_transition.call_deferred()


func _ready() -> void:
	add_to_group(&"maodie_boss")
	add_to_group(&"textbook_boss")
	collision_layer = 128
	collision_mask = 0
	if not _built and not book_def.is_empty():
		_build_visuals()


func _exit_tree() -> void:
	_clear_warning()
	_clear_heisenberg_clones()
	_clear_ult_sages()
	if is_instance_valid(_ult_zone):
		_ult_zone.queue_free()
	_ult_zone = null


func is_defeated() -> bool:
	return _defeated_flag


func is_invulnerable() -> bool:
	return _defeated_flag or _state == State.INTRO or _state == State.PHASE2_TRANSITION or _state == State.ULT_COUNTDOWN or _state == State.ULT_POST_WAIT or _state == State.POINCARE_WAIT


func get_phase() -> int:
	return phase


func get_book_type() -> String:
	return book_type


func get_ultimate_center() -> Vector3:
	return _ult_center


func get_fixed_point_world() -> Vector3:
	return _ult_fixed_point


func is_in_ultimate() -> bool:
	return _state == State.ULT_COUNTDOWN or _state == State.ULT_POST_WAIT or _state == State.POINCARE_WAIT


func is_telegraphing_near(pos: Vector3) -> bool:
	if _defeated_flag or is_invulnerable():
		return false
	var d_xz: float = Vector2(pos.x - global_position.x, pos.z - global_position.z).length()
	if is_instance_valid(_big) and _big.near(pos):
		return true
	if _state == State.SKILL_WINDUP and d_xz <= 6.5:
		return true
	if _state == State.SKILL_EXEC and String(_cur_skill.get("id", "")) == "book_slam":
		if Vector2(pos.x - _slam_target.x, pos.z - _slam_target.z).length() <= 4.2:
			return true
	return false


func _build_visuals() -> void:
	_built = true
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = Tuning.TEXTBOOK_HIT_RADIUS
	cap.height = Tuning.TEXTBOOK_VISUAL_HEIGHT
	col.shape = cap
	col.position = Vector3(0.0, Tuning.TEXTBOOK_VISUAL_HEIGHT * 0.5, 0.0)
	add_child(col)

	_shadow = MeshInstance3D.new()
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sp := CylinderMesh.new()
	sp.top_radius = 2.3
	sp.bottom_radius = 2.3
	sp.height = 0.01
	_shadow.mesh = sp
	_shadow.position = Vector3(0.0, 0.05, 0.15)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.03, 0.02, 0.04, 0.42)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.cull_mode = BaseMaterial3D.CULL_DISABLED
	smat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_shadow.material_override = smat
	add_child(_shadow)

	_sprite = Sprite3D.new() # 藏起来的替身：受击时的闪白和抖动都记在它身上，再转给立体模型
	_sprite.name = "TextbookSprite"
	_sprite.texture = _tex_closed
	_sprite.layers = 0
	add_child(_sprite)
	_act = SageAct.new()
	add_child(_act)
	_act.setup(book_type)
	_was_at = global_position
	_set_book_pose(false)


func _set_book_pose(open_pose: bool) -> void:
	_is_open_pose = open_pose


func _speed_mult() -> float:
	var m: float = 1.0
	if phase >= 2:
		m *= Tuning.TEXTBOOK_PHASE2_SPEED_MULT
	elif _final_week_active:
		m *= Tuning.TEXTBOOK_FINAL_WEEK_SPEED_MULT
	return m


func take_damage(amount: int, hit_dir: Vector3, hit_pos: Vector3, source_label: String = "", is_heavy: bool = false) -> bool:
	if _defeated_flag or amount <= 0:
		return false
	if is_invulnerable():
		return false

	var real_dmg: int = BossGuard.trim(self, maxi(1, amount), max_hp)
	if phase == 2 and not _ult_started and _only_sages.is_empty(): # 这一节还没讲完：血到了底线就少掉些，免得一套连招把后面的学者全跳过去
		var over: int = mini(real_dmg, _lesson_floor() - (hp - real_dmg))
		if over > 0:
			real_dmg = maxi(1, real_dmg - over + ceili(over * 0.22))
	var floor_hp: int = maxi(0, demo_hp_floor)
	hp = maxi(floor_hp, hp - real_dmg)
	HitFeel.boss_hit(self, [_sprite], _sprite, Tuning.TEXTBOOK_VISUAL_HEIGHT, hit_dir, hit_pos - hit_dir * 0.7, is_heavy)
	SFX.boss_hurt("课本", real_dmg, is_heavy, "wood_hit" if not is_heavy else "metal_hit")
	var pop_txt: String = "-%d" % real_dmg if source_label.is_empty() else "%s -%d" % [source_label, real_dmg]
	FX.spawn_popup(global_position + Vector3(0.0, Tuning.TEXTBOOK_VISUAL_HEIGHT + 0.3, 0.0), pop_txt, is_heavy, TextbookAttacks.GOLD if is_heavy else Color.WHITE)
	hp_changed.emit(hp, max_hp)

	# 期末周检查（一阶段低于 68% HP 自动激活）
	if phase == 1 and not _final_week_active and float(hp) / float(max_hp) <= Tuning.TEXTBOOK_FINAL_WEEK_HP_RATIO:
		_final_week_active = true
		_exam_days = 7
		_exam_tick_accum = 0.0
		exam_week_changed.emit(_exam_days, true)
		FX.spawn_popup(global_position + Vector3(0.0, 4.8, 0.0), "狂翻页！招式全面加速！", true, TextbookAttacks.P5_RED)

	# 50% 转阶段：巨人的肩膀
	if not _phase2_triggered and hp > 0 and float(hp) / float(max_hp) <= Tuning.TEXTBOOK_PHASE2_HP_RATIO:
		_begin_phase2_transition()
		return true

	# 血条清空：进入终末技（不立即死亡）
	if hp <= 0 and not _ult_started:
		_begin_ultimate()
	return true


func _begin_phase2_transition() -> void:
	_stop_big()
	_phase2_triggered = true
	phase = 2
	_final_week_active = false
	exam_week_changed.emit(0, false)
	_clear_warning()
	_clear_heisenberg_clones()
	_act.ride = true
	_state = State.PHASE2_TRANSITION
	_state_timer = 0.0
	_state_dur = Tuning.TEXTBOOK_PHASE2_TRANSITION_SEC
	_set_book_pose(true)
	SageFx.pages(global_position + Vector3.UP * 3.0, 60, 9.0, Vector3.ZERO, SageFx.CREAM, 9.0)
	SageFx.shock(global_position, 11.0, TextbookAttacks.GOLD, 0.6)
	SFX.play("card_slot_full", 3.5)
	FX.add_trauma(0.68)
	FX.spawn_landing_ring(global_position, 7.5)
	FX.spawn_sparks(global_position + Vector3(0.0, 2.5, 0.0), Vector3.UP, 36, TextbookAttacks.GOLD)
	phase2_started.emit()


func _begin_ultimate() -> void:
	_stop_big()
	_ult_started = true
	_clear_warning()
	_clear_heisenberg_clones()
	_act._drop_rig()
	_act.go("ult") # 书飞到半空自己翻，七位智者一起站到圈外
	_state = State.ULT_COUNTDOWN
	_ult_countdown = Tuning.TEXTBOOK_ULT_COUNTDOWN
	_ult_snapshot_taken = false
	_ult_mascot_warn_cd = 0.0
	_set_book_pose(true)

	# 终末技圆心放在课本当前位置（限制在城市边界内）
	var cx: float = clampf(global_position.x, -Tuning.CITY_HALF_WIDTH + 20.0, Tuning.CITY_HALF_WIDTH - 20.0)
	var cz: float = clampf(global_position.z, -Tuning.CITY_HALF_DEPTH + 20.0, Tuning.CITY_HALF_DEPTH - 20.0)
	var gy: float = FX.sample_ground_y(Vector3(cx, 0.0, cz), Tuning.BLOCK_ROAD_Y)
	_ult_center = Vector3(cx, gy, cz)
	global_position = _ult_center

	# 布劳威尔不动点（仅归零）：位于圈内半径 7~11m 处
	var fp_ang: float = randf() * TAU
	var fp_r: float = randf_range(7.0, 10.5)
	var fp_off := Vector3(cos(fp_ang) * fp_r, 0.0, sin(fp_ang) * fp_r)

	var vfx_layer: Node3D = FX.get_vfx_layer()
	if is_instance_valid(vfx_layer):
		_ult_zone = TextbookAttacks.UltimateZoneNode.new()
		vfx_layer.add_child(_ult_zone)
		_ult_zone.setup_ultimate_zone(_ult_center, Tuning.TEXTBOOK_ULT_RADIUS, _ult_id == "zero", fp_off)
		_ult_fixed_point = _ult_zone.fixed_point_world

	_spawn_ult_sages()
	SFX.play("building_creak", 3.0)
	FX.add_trauma(0.55)
	ultimate_started.emit(_ult_id, _ult_center, Tuning.TEXTBOOK_ULT_RADIUS, _ult_fixed_point)
	ultimate_countdown_tick.emit(_ult_countdown, _ult_id, true)


## 庞加莱回归：玩家选择“回到过去”（倒带回倒计时剩 5 秒，每局仅一次）
func apply_poincare_rewind() -> void:
	if not _waiting_poincare_choice or _poincare_rewind_used:
		return
	_poincare_rewind_used = true
	_waiting_poincare_choice = false
	_state = State.ULT_COUNTDOWN
	_ult_countdown = Tuning.TEXTBOOK_ZERO_REWIND_TO_SEC
	_ult_snapshot_taken = true
	if not is_instance_valid(_ult_zone):
		var vfx_layer: Node3D = FX.get_vfx_layer()
		if is_instance_valid(vfx_layer):
			var fp_off: Vector3 = _ult_fixed_point - _ult_center
			_ult_zone = TextbookAttacks.UltimateZoneNode.new()
			vfx_layer.add_child(_ult_zone)
			_ult_zone.setup_ultimate_zone(_ult_center, Tuning.TEXTBOOK_ULT_RADIUS, true, fp_off)
	ultimate_countdown_tick.emit(_ult_countdown, _ult_id, true)


## 庞加莱回归：玩家选择“从零开始”
func apply_poincare_accept_zero() -> void:
	if not _waiting_poincare_choice:
		return
	_waiting_poincare_choice = false
	_finish_defeat()


func can_use_poincare_rewind() -> bool:
	return not _poincare_rewind_used


func _finish_defeat() -> void:
	if _defeated_flag:
		return
	_defeated_flag = true
	_state = State.DEFEATED
	_clear_ult_sages()
	SageFx.pages(global_position + Vector3.UP * 3.0, 70, 9.0, Vector3.ZERO, SageFx.CREAM, 9.0)
	_clear_warning()
	_clear_heisenberg_clones()
	if is_instance_valid(_ult_zone):
		_ult_zone.queue_free()
		_ult_zone = null
	ultimate_countdown_tick.emit(0.0, _ult_id, false)
	exam_week_changed.emit(0, false)
	FX.spawn_sparks(global_position + Vector3(0.0, 2.2, 0.0), Vector3.UP, 36, TextbookAttacks.GOLD)
	defeated.emit(book_type, global_position)
	var tw: Tween = create_tween()
	tw.tween_property(self, "scale", Vector3(0.05, 0.05, 0.05), 0.55)
	tw.tween_callback(queue_free)


func _physics_process(delta: float) -> void:
	if Time.get_ticks_msec() < int(get_meta("sage_slow_until", 0)):
		delta *= Tuning.TEXTBOOK_GIFT_TIME_MULT
	if _defeated_flag or RunState.run_ended:
		return
	_t += delta
	_flash_timer = maxf(0.0, _flash_timer - delta)
	_smash_cd -= delta
	if _smash_cd <= 0.0 and _state != State.INTRO:
		_smash_cd = 0.2
		_smash(global_position, 2.4 if phase >= 2 else 2.9)

	# 期末周倒计时气氛更新
	if _final_week_active:
		_exam_tick_accum += delta
		if _exam_tick_accum >= 2.6:
			_exam_tick_accum = 0.0
			_exam_days = maxi(1, _exam_days - 1)
			exam_week_changed.emit(_exam_days, true)

	# 翻开状态自动飘散小纸页粒子
	if _is_open_pose:
		_page_particle_timer -= delta
		if _page_particle_timer <= 0.0:
			_page_particle_timer = 0.30 if phase == 1 else 0.7
			SageFx.pages(global_position + Vector3(0.0, 3.0, 0.0), 2, 3.0)

	# 海森堡虚影跳动维护
	if _heisenberg_active:
		_tick_heisenberg(delta)

	match _state:
		State.INTRO:
			_state_timer += delta
			_hover_height = lerpf(4.8, 0.85, clampf(_state_timer / maxf(_state_dur, 0.1), 0.0, 1.0))
			if _state_timer >= _state_dur:
				_state = State.IDLE_HOVER
				_state_timer = 0.0
				_state_dur = 0.55
		State.IDLE_HOVER:
			_step_idle_hover(delta)
		State.BIG: # 一边放一边继续飘
			_state_timer = 0.0
			_state_dur = 9.0
			_step_idle_hover(delta)
		State.SKILL_WINDUP:
			_step_skill_windup(delta)
		State.SKILL_EXEC:
			_step_skill_exec(delta)
		State.SKILL_RECOVER:
			_step_skill_recover(delta)
		State.SAGE_ENTER:
			_state_timer += delta
			if _state_timer >= 1.0:
				_rest(0.05)
		State.SAGE_LEAVE:
			_state_timer += delta
			if _state_timer >= 0.56:
				_pick_next_skill()
		State.PHASE2_TRANSITION:
			_state_timer += delta
			_hover_height = lerpf(0.85, 2.4, clampf(_state_timer / maxf(_state_dur, 0.1), 0.0, 1.0))
			if _state_timer >= _state_dur:
				_hover_height = 1.05
				_state = State.IDLE_HOVER
				_state_timer = 0.0
				_state_dur = 0.10
		State.ULT_COUNTDOWN:
			_step_ultimate_countdown(delta)
		State.ULT_POST_WAIT:
			_state_timer += delta
			if _state_timer >= _state_dur:
				if _ult_id == "zero" and _waiting_poincare_choice:
					_state = State.POINCARE_WAIT
					poincare_choice_requested.emit()
				else:
					_finish_defeat()
		State.POINCARE_WAIT:
			pass

	_update_book_sprite_transform(delta)


func _update_book_sprite_transform(delta: float) -> void:
	if _act == null:
		return
	var mv := Vector3(global_position.x - _was_at.x, 0.0, global_position.z - _was_at.z)
	_was_at = global_position
	_speed = lerpf(_speed, minf(mv.length() / maxf(delta, 0.001), 9.0), 0.25)
	if is_instance_valid(_player) and not _face_lock:
		var to_p := Vector3(_player.global_position.x - global_position.x, 0.0, _player.global_position.z - global_position.z)
		if to_p.length_squared() > 0.05:
			_act.face = lerp_angle(_act.face, atan2(to_p.x, to_p.z), 1.0 - exp(-delta * 9.0))
	var ov: ShaderMaterial = _sprite.material_overlay as ShaderMaterial
	var flash: Color = ov.get_shader_parameter("col") as Color if ov != null else Color(1, 1, 1, 0)
	if _state == State.ULT_COUNTDOWN:
		var p: float = 1.0 - clampf(_ult_countdown / maxf(Tuning.TEXTBOOK_ULT_COUNTDOWN, 0.1), 0.0, 1.0)
		var glow: Color = TextbookAttacks.CYAN if _ult_id == "zero" else Color(1.0, 0.45, 0.2)
		flash = Color(glow.r, glow.g, glow.b, p * (0.35 + 0.25 * sin(_t * (6.0 + p * 20.0))))
	_act.slam_k = -1.0
	if String(_cur_skill.get("id", "")) == "book_slam" and phase == 1:
		if _state == State.SKILL_WINDUP:
			_act.slam_k = clampf(_state_timer / maxf(_state_dur, 0.1), 0.0, 0.99)
		elif _state == State.SKILL_EXEC:
			_act.slam_k = 1.0
	_act.tick(minf(delta, 0.05), _hover_height + sin(_t * 2.8) * 0.18, _speed, flash, _sprite.rotation.z, _is_open_pose)
	_act.position = Vector3(_sprite.position.x, 0.0, _sprite.position.z)
	_shadow.scale = Vector3(1, 1, 0.72) if not _act.has_sage() else Vector3(0.42, 1, 0.36)
	_shadow.visible = _act.mode != "ground"


## 二阶段：踩着书滑。平时绕着主角兜圈，放组合技时飘到自己的位置
func _glide(delta: float) -> void:
	if not is_instance_valid(_player):
		return
	var goal: Vector3
	if _big is SageCombo:
		goal = (_big as SageCombo).seat
	else:
		var off := Vector3(global_position.x - _player.global_position.x, 0.0, global_position.z - _player.global_position.z)
		off = off.normalized() if off.length_squared() > 0.1 else Vector3.FORWARD
		goal = _player.global_position + off.rotated(Vector3.UP, 0.75 if sin(_t * 0.5) >= 0.0 else -0.75) * 6.2
	var want: Vector3 = (Vector3(goal.x - global_position.x, 0.0, goal.z - global_position.z) * 2.6).limit_length(9.0 if _big is SageCombo else 5.2)
	_slide = _slide.lerp(want, 1.0 - exp(-delta * 4.5))
	global_position += _slide * delta
	_act._way = _slide.normalized() if _slide.length() > 0.4 else Vector3.ZERO
	_clamp_to_bounds()


func _step_idle_hover(delta: float) -> void:
	_state_timer += delta
	if phase >= 2:
		_glide(delta)
		if _state != State.BIG and _state_timer >= _state_dur / _speed_mult():
			_pick_next_skill()
		return
	_hover_height = move_toward(_hover_height, 0.85, delta * 3.0)
	if is_instance_valid(_player):
		var to_p := Vector3(_player.global_position.x - global_position.x, 0.0, _player.global_position.z - global_position.z)
		var dist: float = to_p.length()
		var move_dir: Vector3 = Vector3.ZERO
		if dist > 8.5:
			move_dir = to_p.normalized()
		elif dist < 4.5 and dist > 0.1:
			move_dir = -to_p.normalized()
		else:
			var perp := Vector3(-to_p.z, 0.0, to_p.x).normalized()
			move_dir = perp * (1.0 if sin(_t * 0.7) >= 0.0 else -1.0)
		global_position += move_dir * Tuning.TEXTBOOK_MOVE_SPEED * _speed_mult() * delta
		_clamp_to_bounds()

	if _state_timer >= _state_dur / _speed_mult():
		_pick_next_skill()


func _clamp_to_bounds() -> void:
	global_position.x = clampf(global_position.x, _bounds.position.x + 3.0, _bounds.end.x - 3.0)
	global_position.z = clampf(global_position.z, _bounds.position.y + 3.0, _bounds.end.y - 3.0)
	global_position.y = FX.sample_ground_y(global_position, Tuning.BLOCK_ROAD_Y)


# --- 压场招：物理是重力横过来，数学是不等式（boss/extra/big）---
var _big: BigMove = null
var _only_big: bool = false # 验收用：--boss-move=big


func _start_big() -> void:
	_cur_skill = {}
	_state = State.BIG
	_state_timer = 0.0
	_set_book_pose(true)
	_big = BigMove.start(book_type, self, _player, _bounds, "textbook", 1.0, TextbookAttacks.P5_RED, phase >= 2)
	if _big == null:
		_rest(0.2)
		return
	if phase >= 2:
		_act.act("raise")
	_big.over.connect(func(stun: float) -> void:
		_big = null
		if _state == State.BIG:
			_rest(maxf(stun, 0.8)))
	attack_started.emit("big", phase, "")


func _stop_big() -> void:
	if is_instance_valid(_big):
		_big.cancel()
	_big = null


func _pick_next_skill() -> void:
	if _only_big or (phase == 1 and _p1_queue[_p1_idx % _p1_queue.size()] == "big"):
		_p1_idx += 1
		_start_big()
		return
	if phase == 1:
		var sk_id: String = _p1_queue[_p1_idx % _p1_queue.size()]
		_p1_idx += 1
		_cur_skill = {"id": sk_id, "sage_id": "", "label": sk_id, "formula": ""}
	elif not _next_beat():
		return

	var sid: String = String(_cur_skill.get("sage_id", ""))
	var sk: String = String(_cur_skill["id"])
	_state = State.SKILL_WINDUP
	_state_timer = 0.0
	_skill_impact_done = false
	_skill_sub_timer = 0.0
	_skill_sub_count = 0
	_set_book_pose(sk != "book_slam")

	match sk:
		"book_slam":
			_state_dur = Tuning.TEXTBOOK_SLAM_WARN_SEC / _speed_mult()
			_slam_start = global_position
			_slam_target = _player.global_position if is_instance_valid(_player) else global_position
			_slam_target.y = FX.sample_ground_y(_slam_target, Tuning.BLOCK_ROAD_Y)
			var warn := TextbookAttacks.BookSlamWarning.new()
			warn.setup_box(Tuning.TEXTBOOK_SLAM_HALF_X, Tuning.TEXTBOOK_SLAM_HALF_Z, _state_dur)
			_attach_vfx(warn, _slam_target + Vector3(0.0, 0.05, 0.0))
			_active_warning = warn
		"newton_fma": # 整圈推开，先画圈再推
			_state_dur = 0.90
			_warn(DangerZone.Shape.DISC, {"radius": 8.5}, _state_dur, global_position, Vector3.BACK)
		_:
			_state_dur = 0.52 / _speed_mult()
	if phase >= 2:
		_act.act(String(CAST.get(sk, "read")))
		_act.ring(3.6)
		SFX.play("card_slot_full", -3.0, 1.4)

	if sk in ["newton_apples", "galileo_drop", "gauss_normal", "maxwell_lightning"]: # 往下掉东西的几招：远处也掉，把人圈住
		var ink: Dictionary = {"newton_apples": ["ball", Color("#d8342c"), 0.8], "galileo_drop": ["ball", Color("#5a5f6b"), 0.9], "gauss_normal": ["cone", Color("#f3efe2"), 0.9], "maxwell_lightning": ["tube", Color("#ffd23e"), 0.8]}
		FarDrops.rain(self, _player, _bounds, 4 if phase == 1 else 5, 9, "textbook_far", ink[sk], 0.45)

	attack_started.emit(sk, phase, sid)


# 每招怎么施法：read 念书 / raise 指天 / point 往前指 / wind_up 举书往下砸
const CAST: Dictionary = {"gauss_normal": "raise", "euler_identity": "raise", "riemann_sum": "raise", "descartes_coord": "point", "fourier_series": "point", "leibniz_integral": "wind_r", "newton_apples": "raise", "newton_gravity": "raise", "newton_fma": "wind_up", "galileo_drop": "raise", "archimedes_lever": "wind_up", "einstein_beam": "point", "maxwell_lightning": "raise"}


## 书和人都不绕路：挡在身上的桌椅花盆直接撞碎，免得把他们遮住（车留给玩家）
func _smash(at: Vector3, r: float) -> void:
	for b_v: Variant in (SpatialQuery.nearby_targets(get_world_3d(), at, r, r)["breakables"] as Array):
		if not is_instance_valid(b_v) or not (b_v is Node3D):
			continue
		var b: Node3D = b_v
		if bool(b.call("is_broken")) or int(b.get(&"mat_type")) in [BreakableMaterials.Type.CAR, BreakableMaterials.Type.POLICE_CAR, BreakableMaterials.Type.NEWS_VAN, BreakableMaterials.Type.CAMERA]:
			continue
		var d := Vector3(b.global_position.x - at.x, 0.0, b.global_position.z - at.z)
		b.call("take_hit", maxi(int(b.get(&"max_hp")), 12), d.normalized() if d.length_squared() > 0.01 else Vector3.FORWARD, b.global_position + Vector3.UP * 0.5, false, 2.0, true)


func _rest(sec: float) -> void:
	_state = State.IDLE_HOVER
	_state_timer = 0.0
	_state_dur = sec / StageRun.pace_rule()
	_cur_skill = {}


## 二阶段的节奏：先七位一起上来接力，再两两搭档出组合技。每一节：主讲踩着书上场 → 自己的一招 → 组合技 → 换下一位。
## 返回 true 表示接着走施法流程
func _next_beat() -> bool:
	if _beats.is_empty():
		_lesson += 1
		if not _only_sages.is_empty(): # 验收用：只看这几位自己的招
			var s: Dictionary = _p2_queue[_lesson % _p2_queue.size()]
			_beats = ["enter:" + String(s["id"])]
			for i: int in range((s["skills"] as Array).size()):
				_beats.append(str(i))
		else:
			var list: Array[String] = _lessons()
			var combo: String = list[_lesson % list.size()]
			var lead: String = String((SageCombo.LIST[combo] as Array)[2])
			_beats = ["enter:" + lead]
			if _lesson % list.size() != 0 and hp > _lesson_floor() + 1: # 血已经压到这一节的底了：不磨蹭，直接上组合技
				_beats.append(str(_lesson / list.size()))
			_beats.append("combo:" + combo)
			if _lesson >= list.size() and _lesson % 2 == 1: # 第二遍开始夹一次压场招
				_beats.append("big")
		_beats.append("leave")
	var b: String = _beats.pop_front()
	if b.begins_with("enter:"):
		_sid = b.trim_prefix("enter:")
		_cur_skill = {}
		_set_book_pose(true)
		_state = State.SAGE_ENTER
		_state_timer = 0.0
		_act.enter(_sid)
		attack_started.emit("sage_enter", phase, _sid)
		return false
	if b.begins_with("combo:"):
		_start_combo(b.trim_prefix("combo:"))
		return false
	if b == "big":
		_start_big()
		return false
	if b == "leave":
		_cur_skill = {}
		_state = State.SAGE_LEAVE
		_state_timer = 0.0
		_act.leave()
		return false
	var sage: Dictionary = {}
	for s: Dictionary in _p2_queue:
		if String(s["id"]) == _sid:
			sage = s
	var skills: Array = sage["skills"]
	var sk: Dictionary = skills[int(b) % skills.size()]
	_cur_skill = {"sage_id": _sid, "sage_name": String(sage["name"]), "id": String(sk["id"]), "label": String(sk["label"]), "formula": String(sk["formula"])}
	return true


func _lessons() -> Array[String]:
	if not _only_combo.is_empty():
		return _only_combo
	if book_type == TextbookDefs.BOOK_MATH:
		return ["relay_math", "wave", "area", "bridges", "margin"]
	return ["relay_physics", "fall", "light", "cat", "lever"]


## 这一节讲完之前，血最多掉到哪：保证每位学者都露过脸
func _lesson_floor() -> int:
	return roundi(max_hp * Tuning.TEXTBOOK_PHASE2_HP_RATIO * (1.0 - minf(float(_lesson_done + 1) / 5.0, 1.0)))


func _start_combo(what: String) -> void:
	_cur_skill = {"id": "combo_" + what, "sage_id": _sid}
	_state = State.BIG
	_state_timer = 0.0
	_act.act("read")
	_act.ring(3.6)
	_big = SageCombo.begin(what, self, _player, _bounds, _lesson >= 5)
	_big.over.connect(func(_stun: float) -> void:
		_big = null
		_lesson_done += 1
		_act.ring_off()
		_act.act("idle")
		if _state == State.BIG:
			_rest(0.35))
	attack_started.emit("combo_" + what, phase, _sid)


func _warn(shape: int, dims: Dictionary, sec: float, at: Vector3, dir: Vector3) -> void:
	_clear_warning()
	var z := DangerZone.new()
	_attach_vfx(z, SageFx.ground(at))
	z.rotation.y = atan2(dir.x, dir.z)
	z.make(shape, dims, sec, TextbookAttacks.P5_RED)
	_active_warning = z


## 终末技：这本书的智者全部站到圈外，一人一张法阵
func _spawn_ult_sages() -> void:
	_clear_ult_sages()
	var layer: Node3D = FX.get_vfx_layer()
	if not is_instance_valid(layer):
		return
	var n: int = _p2_queue.size()
	for i: int in range(n):
		var a: float = PI * 0.5 + TAU * float(i) / n
		var r := SageRig.new()
		layer.add_child(r)
		r.setup(String(_p2_queue[i]["id"]))
		var out := Vector3(cos(a), 0, sin(a))
		r.global_position = SageFx.ground(_ult_center + out * (Tuning.TEXTBOOK_ULT_RADIUS + 1.6), 0.0)
		r.set_meta("face", atan2(-out.x, -out.z))
		r.set_meta("wait", 0.25 + 0.16 * i)
		r.pop = 0.0
		r.visible = false
		r.pose({"rx": -2.5, "rz": 0.35, "re": 0.15, "lx": -2.5, "lz": 0.35, "le": 0.15, "hx": -0.4, "b": -0.08})
		_ult_sages.append(r)


func _tick_ult_sages(delta: float) -> void:
	for r: SageRig in _ult_sages:
		if not is_instance_valid(r):
			continue
		var w: float = float(r.get_meta("wait")) - delta
		r.set_meta("wait", w)
		if w > 0.0:
			continue
		if not r.visible:
			r.visible = true
			SageFx.pages(r.global_position + Vector3.UP * 0.5, 8, 3.5)
			var c: MeshInstance3D = SageFx.circle(r.get_parent() as Node3D, r.sid, 3.4, Tuning.TEXTBOOK_ULT_COUNTDOWN)
			c.global_position = r.global_position + Vector3.UP * 0.09
			r.set_meta("ring", c)
		r.pop = minf(r.pop + delta * 1.7, 1.0)
		r.tick(delta)
		r.basis = Basis(Vector3.UP, float(r.get_meta("face"))) * r.lie_basis() * Basis.from_scale(r._flat * 1.5)
		r.set_look(Color(1, 1, 1, 0), 1.0, 0.45 * r.pop, 1.0 - clampf(-w * 1.4 - 0.4, 0.0, 1.0))


func _clear_ult_sages() -> void:
	for r: SageRig in _ult_sages:
		if is_instance_valid(r):
			if r.is_inside_tree() and is_instance_valid(FX.get_vfx_layer()) and is_inside_tree():
				SageFx.pages(r.global_position + Vector3.UP * 1.5, 10, 4.0)
			if r.has_meta("ring") and is_instance_valid(r.get_meta("ring")):
				(r.get_meta("ring") as Node).queue_free()
			r.queue_free()
	_ult_sages.clear()


func _step_skill_windup(delta: float) -> void:
	_state_timer += delta
	var sk: String = String(_cur_skill.get("id", ""))
	if sk == "book_slam":
		var p: float = clampf(_state_timer / maxf(_state_dur, 0.1), 0.0, 1.0)
		global_position = _slam_start.lerp(_slam_target, p)
		_hover_height = lerpf(0.85, 5.2, sin(p * PI * 0.7))
	if _state_timer >= _state_dur:
		_enter_skill_exec()


func _enter_skill_exec() -> void:
	_clear_warning()
	_state = State.SKILL_EXEC
	_state_timer = 0.0
	_skill_sub_timer = 0.0
	_skill_sub_count = 0
	var sk: String = String(_cur_skill.get("id", ""))
	var sid: String = String(_cur_skill.get("sage_id", ""))
	var ppos: Vector3 = _player.global_position if is_instance_valid(_player) else (global_position + Vector3(0.0, 0.0, 4.0))
	var to_p := Vector3(ppos.x - global_position.x, 0.0, ppos.z - global_position.z)
	var aim_dir: Vector3 = to_p.normalized() if to_p.length_squared() > 0.01 else Vector3.BACK
	var yaw: float = atan2(aim_dir.x, aim_dir.z)
	if phase >= 2 and sk in ["newton_fma", "archimedes_lever"]:
		_act.act("hit_down")

	match sk:
		"fill_blank": # 一张大书页拍下来，站进挖好的空格就没事
			_state_dur = 1.9
			var fb := FillBlank.new()
			_attach_vfx(fb, Vector3.ZERO)
			fb.setup(ppos, _player, book_type, Tuning.TEXTBOOK_SLAM_DAMAGE, 1.75)
			_page_at = ppos
			attack_impact.emit(sk, phase, sid)
		# === 一阶段通用 6 招（第 6 招期末周为自动血量加速态） ===
		"page_blades":
			_state_dur = 0.45
			var n: int = Tuning.TEXTBOOK_PAGE_BLADE_COUNT
			var formulas: Array[String] = ["∫dx", "lim", "Σ", "dy/dx", "F=ma", "E=mc²", "∇×E"]
			for i: int in range(n):
				var frac: float = (float(i) / maxf(float(n - 1), 1.0)) * 2.0 - 1.0
				var d_rot: Vector3 = aim_dir.rotated(Vector3.UP, frac * deg_to_rad(36.0))
				_spawn_proj({
					"style": "page",
					"text": formulas[i % formulas.size()],
					"pos": global_position + Vector3(0.0, 1.4, 0.0),
					"dir": d_rot,
					"speed": Tuning.TEXTBOOK_PAGE_BLADE_SPEED,
					"damage": Tuning.TEXTBOOK_PAGE_BLADE_DAMAGE,
					"radius": 0.65,
					"spin": 7.0,
					"src_key": "textbook_page_blade",
				})
			SFX.play("whoosh", 1.5)
			attack_impact.emit(sk, phase, sid)

		"book_slam":
			_state_dur = 0.35
			_set_book_pose(false)
			_hover_height = 0.0
			global_position = _slam_target
			SFX.play("building_collapse", -2.0)
			FX.add_trauma(0.62)
			FX.spawn_landing_ring(_slam_target, Tuning.TEXTBOOK_SLAM_WAVE_RADIUS)
			SageFx.pages(_slam_target + Vector3.UP * 0.4, 34, 8.0, Vector3.ZERO, SageFx.CREAM, 6.5)
			SageFx.shock(_slam_target, Tuning.TEXTBOOK_SLAM_WAVE_RADIUS + 0.6, TextbookAttacks.P5_RED)
			HeroFx.crack(FX.get_vfx_layer(), _slam_target, 3.6, 4.0)
			ChunkBurst.burst(FX.get_vfx_layer(), _slam_target, 14, HeroFx.stone(), 0.36, 6.5, 7.0, 0.5, 0.9)
			if is_instance_valid(_player):
				var d: float = Vector2(_player.global_position.x - _slam_target.x, _player.global_position.z - _slam_target.z).length()
				if d <= Tuning.TEXTBOOK_SLAM_WAVE_RADIUS:
					TextbookAttacks._hit_player(_player, Tuning.TEXTBOOK_SLAM_DAMAGE, _slam_target, "textbook_slam")
			attack_impact.emit(sk, phase, sid)

		"homework_bomb":
			_state_dur = 0.85
			var cnt: int = Tuning.TEXTBOOK_HOMEWORK_COUNT
			for i: int in range(cnt):
				var target_p: Vector3 = ppos if i == 0 else (ppos + Vector3(randf_range(-6.2, 6.2), 0.0, randf_range(-6.2, 6.2)))
				var drop := TextbookAttacks.FallingStrikeNode.new()
				_attach_vfx(drop, Vector3.ZERO)
				drop.setup_drop({
					"player": _player,
					"pos": target_p,
					"kind": "homework",
					"label": "习题 1-%d" % (i + 1),
					"warn_sec": Tuning.TEXTBOOK_HOMEWORK_WARN_SEC + float(i) * 0.14,
					"radius": Tuning.TEXTBOOK_HOMEWORK_RADIUS,
					"damage": Tuning.TEXTBOOK_HOMEWORK_DAMAGE,
					"src_key": "textbook_homework",
				})
			attack_impact.emit(sk, phase, sid)

		"highlighter":
			_state_dur = 0.65
			for i: int in range(Tuning.TEXTBOOK_HIGHLIGHT_LINES):
				var ang_off: float = (float(i) - 1.0) * deg_to_rad(24.0)
				var ldir: Vector3 = aim_dir.rotated(Vector3.UP, ang_off)
				var hl := TextbookAttacks.HighlighterLineNode.new()
				_attach_vfx(hl, Vector3.ZERO)
				hl.setup_line(global_position, ldir, Tuning.TEXTBOOK_HIGHLIGHT_LEN, Tuning.TEXTBOOK_HIGHLIGHT_WIDTH, Tuning.TEXTBOOK_HIGHLIGHT_DURATION, Tuning.TEXTBOOK_HIGHLIGHT_DPS, _player)
			SFX.play("electric_hit", 0.5)
			attack_impact.emit(sk, phase, sid)

		"fail_stamp":
			_state_dur = 0.60
			for i: int in range(Tuning.TEXTBOOK_STAMP_COUNT):
				var ang: float = (float(i) - 1.5) * deg_to_rad(28.0)
				var d_s: Vector3 = aim_dir.rotated(Vector3.UP, ang)
				_spawn_proj({
					"style": "stamp59",
					"pos": global_position + Vector3(0.0, 1.5, 0.0),
					"dir": d_s,
					"speed": Tuning.TEXTBOOK_STAMP_SPEED,
					"damage": Tuning.TEXTBOOK_STAMP_DAMAGE,
					"radius": 0.78,
					"homing_turn": Tuning.TEXTBOOK_STAMP_TURN_RATE,
					"life": 4.8,
					"src_key": "textbook_fail59",
				})
			SFX.play("wood_hit", 1.0)
			attack_impact.emit(sk, phase, sid)

		# === 二阶段：《高等数学》智者 9 招 ===
		"gauss_sum":
			# 连续射出小弹，最后汇聚一颗 5050 巨弹（在 _step_skill_exec 里逐发射出）
			_state_dur = Tuning.TEXTBOOK_GAUSS_SMALL_COUNT * Tuning.TEXTBOOK_GAUSS_SHOT_INTERVAL + 0.45
			attack_impact.emit(sk, phase, sid)

		"gauss_normal":
			_state_dur = 1.15
			var nd := TextbookAttacks.NormalDistributionZone.new()
			_attach_vfx(nd, Vector3.ZERO)
			nd.setup_zone(ppos, yaw, _player)
			attack_impact.emit(sk, phase, sid)

		"euler_identity":
			_state_dur = 2.05
			var eu := TextbookAttacks.EulerIdentityNode.new()
			_attach_vfx(eu, Vector3.ZERO)
			eu.setup_euler(ppos, _player)
			attack_impact.emit(sk, phase, sid)

		"euler_bridges":
			_state_dur = 1.05
			var br := TextbookAttacks.EulerSevenBridgesNode.new()
			_attach_vfx(br, Vector3.ZERO)
			br.setup_bridges(ppos, _player)
			attack_impact.emit(sk, phase, sid)

		"leibniz_integral":
			_state_dur = 1.50
			var sc := TextbookAttacks.LeibnizIntegralScytheNode.new()
			_attach_vfx(sc, Vector3.ZERO)
			sc.setup_scythe(global_position, aim_dir, _player)
			attack_impact.emit(sk, phase, sid)

		"riemann_sum":
			_state_dur = 1.35
			var rm := TextbookAttacks.RiemannSumNode.new()
			_attach_vfx(rm, Vector3.ZERO)
			rm.setup_riemann(ppos, yaw, _player, false)
			attack_impact.emit(sk, phase, sid)

		"descartes_coord":
			_state_dur = 1.50
			var gr := TextbookAttacks.DescartesGridVisual.new()
			_attach_vfx(gr, Vector3.ZERO)
			gr.setup_grid(global_position + aim_dir * 6.0, yaw)
			for i: int in range(6):
				_spawn_proj({
					"style": "orb",
					"text": "sin",
					"color": TextbookAttacks.CYAN,
					"pos": global_position + Vector3(0.0, 1.35, 0.0),
					"dir": aim_dir,
					"speed": 9.8,
					"damage": Tuning.TEXTBOOK_DESCARTES_DAMAGE,
					"radius": 0.62,
					"sine_amp": 2.4,
					"sine_freq": 0.55,
					"sine_phase": float(i) * (PI / 3.0),
					"life": 4.0,
					"src_key": "textbook_descartes",
				})
			attack_impact.emit(sk, phase, sid)

		"fourier_series":
			_state_dur = 1.65
			var perp := Vector3(-aim_dir.z, 0.0, aim_dir.x)
			# 3 次谐波叠加推近的方波墙（留出 1 个通道缺口给玩家穿过）
			var gap_idx: int = randi_range(2, 6)
			for col_i: int in range(9):
				if col_i == gap_idx:
					continue
				var lat: float = (float(col_i) - 4.0) * 1.45
				_spawn_proj({
					"style": "wave_block",
					"color": TextbookAttacks.GOLD if col_i % 2 == 0 else TextbookAttacks.P5_RED,
					"pos": global_position + perp * lat + Vector3(0.0, 0.9, 0.0),
					"dir": aim_dir,
					"speed": 8.6,
					"damage": Tuning.TEXTBOOK_FOURIER_DAMAGE,
					"radius": 0.68,
					"sine_amp": 0.45,
					"sine_freq": 0.9,
					"sine_phase": float(col_i) * 0.4,
					"life": 3.8,
					"src_key": "textbook_fourier",
				})
			attack_impact.emit(sk, phase, sid)

		"fermat_margin":
			_state_dur = 1.05
			var fm := TextbookAttacks.FermatMarginZone.new()
			_attach_vfx(fm, Vector3.ZERO)
			fm.setup_margin(ppos, _player)
			attack_impact.emit(sk, phase, sid)

		# === 二阶段：《大学物理》智者 10 招 ===
		"newton_apples":
			_state_dur = 1.05
			for i: int in range(Tuning.TEXTBOOK_NEWTON_APPLE_COUNT):
				var tp: Vector3 = ppos if i == 0 else (ppos + Vector3(randf_range(-6.5, 6.5), 0.0, randf_range(-6.5, 6.5)))
				var ap := TextbookAttacks.FallingStrikeNode.new()
				_attach_vfx(ap, Vector3.ZERO)
				ap.setup_drop({
					"player": _player,
					"pos": tp,
					"kind": "apple",
					"warn_sec": 0.85 + float(i) * 0.12,
					"radius": 1.65,
					"damage": Tuning.TEXTBOOK_NEWTON_APPLE_DAMAGE,
					"stun": Tuning.TEXTBOOK_NEWTON_APPLE_STUN,
					"src_key": "textbook_newton_apple",
				})
			attack_impact.emit(sk, phase, sid)

		"newton_gravity":
			_state_dur = Tuning.TEXTBOOK_NEWTON_GRAVITY_SEC
			var well: MeshInstance3D = SageFx.spell(FX.get_vfx_layer(), 1, 15.0, Color("#ff7a5a"), Color("#1a1430"), 0)
			well.global_position = SageFx.ground(global_position, 0.04)
			SageFx.run(well, "fade", 0.0, 0.85, 0.4)
			SageFx.run(well, "fade", 0.85, 0.0, 0.4, true, Tuning.TEXTBOOK_NEWTON_GRAVITY_SEC - 0.4)
			attack_impact.emit(sk, phase, sid)

		"newton_fma":
			_state_dur = 0.85
			SFX.play("explosion_bomb", -3.0)
			_clear_warning()
			SageFx.shock(global_position, 9.5, Color("#ff4a3d"), 0.5)
			HeroFx.crack(FX.get_vfx_layer(), global_position, 5.0, 4.0)
			ChunkBurst.slabs(FX.get_vfx_layer(), global_position, 6.5, HeroFx.stone(), 1.4)
			SageFx.pages(global_position + Vector3.UP, 30, 11.0, Vector3.ZERO, SageFx.CREAM, 4.0)
			var fw: MeshInstance3D = SageFx.glyph("F=ma", Color("#ff4a3d"), 1.0, 0.35, 4.0)
			FX.get_vfx_layer().add_child(fw)
			fw.global_position = global_position + Vector3.UP * 4.4
			fw.basis = SageFx.face_cam() * Basis.from_scale(Vector3.ONE * 0.4)
			var ftw: Tween = fw.create_tween()
			ftw.tween_property(fw, "scale", Vector3.ONE * 1.9, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			ftw.tween_interval(0.55)
			ftw.tween_property(fw, "scale", Vector3.ONE * 0.01, 0.15)
			ftw.tween_callback(fw.queue_free)
			if is_instance_valid(_player):
				var to_pl := Vector3(_player.global_position.x - global_position.x, 0.0, _player.global_position.z - global_position.z)
				if to_pl.length() <= 8.5:
					var cur_spd: float = Vector2(_player.velocity.x, _player.velocity.z).length() if _player is CharacterBody3D else 4.0
					var kb_dist: float = clampf(2.4 + cur_spd * 1.15, 2.5, 11.5)
					TextbookAttacks._hit_player(_player, Tuning.TEXTBOOK_NEWTON_FMA_DAMAGE, global_position, "textbook_newton_fma")
					if _player.has_method("apply_external_knockback"):
						_player.call("apply_external_knockback", to_pl.normalized() if to_pl.length_squared() > 0.01 else Vector3.BACK, kb_dist, 0.36)
					FX.spawn_popup(_player.global_position + Vector3(0.0, 2.2, 0.0), "F=ma 击退 %.1fm!" % kb_dist, false, TextbookAttacks.GOLD)
			attack_impact.emit(sk, phase, sid)

		"galileo_drop":
			_state_dur = 1.25
			# 斜塔从主角身后的地里长出来，一大一小两个铁球从塔顶同时滚下、同时砸地
			var perp := Vector3(1.0, 0.0, 0.0)
			var tower_at: Vector3 = SageFx.ground(ppos + Vector3(-1.5, 0, -5.5), 0.0)
			var tw_n: Node3D = SageFx.tower()
			FX.get_vfx_layer().add_child(tw_n)
			tw_n.global_position = tower_at + Vector3.DOWN * 7.5
			tw_n.rotation = Vector3(0.12, 0.0, -0.10)
			SageFx.shock(tower_at, 4.0, Color("#ff9a3c"))
			var ttw: Tween = tw_n.create_tween()
			ttw.tween_property(tw_n, "global_position", tower_at, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			ttw.tween_interval(1.4)
			ttw.tween_property(tw_n, "global_position", tower_at + Vector3.DOWN * 7.8, 0.4).set_ease(Tween.EASE_IN)
			ttw.tween_callback(tw_n.queue_free)
			for idx: int in range(2):
				var is_big: bool = (idx == 0)
				var ball_p: Vector3 = ppos + perp * (-2.2 if is_big else 2.2)
				var gb := TextbookAttacks.FallingStrikeNode.new()
				_attach_vfx(gb, Vector3.ZERO)
				gb.setup_drop({
					"player": _player,
					"pos": ball_p,
					"kind": "iron_ball",
					"ball_radius": 1.25 if is_big else 0.55,
					"from": tower_at + Vector3(0.0, 7.6, 0.8) - ball_p,
					"label": "大铁球 10kg" if is_big else "小铁球 1kg",
					"warn_sec": 1.05,
					"radius": 2.6 if is_big else 2.0,
					"damage": Tuning.TEXTBOOK_GALILEO_DAMAGE,
					"src_key": "textbook_galileo",
				})
			attack_impact.emit(sk, phase, sid)

		"archimedes_lever":
			_state_dur = 1.05
			var lv := TextbookAttacks.ArchimedesLeverNode.new()
			_attach_vfx(lv, Vector3.ZERO)
			lv.setup_lever(ppos, yaw + PI * 0.5, _player)
			attack_impact.emit(sk, phase, sid)

		"einstein_beam":
			_state_dur = Tuning.TEXTBOOK_EINSTEIN_BEAM_SEC + 0.75
			var ls := TextbookAttacks.EinsteinLaserNode.new()
			_attach_vfx(ls, global_position)
			ls.setup_laser(self, _player, aim_dir)
			SFX.play("electric_break", 1.0)
			attack_impact.emit(sk, phase, sid)

		"einstein_relativity":
			_state_dur = 1.05
			var rz := TextbookAttacks.RelativitySlowZone.new()
			_attach_vfx(rz, Vector3.ZERO)
			rz.setup_zone(ppos, _player)
			attack_impact.emit(sk, phase, sid)

		"maxwell_lightning":
			_state_dur = 1.65
			# 东西南北 4 个方向依次劈下闪电
			for i: int in range(4):
				var l_yaw: float = float(i) * (PI * 0.25)
				var bolt := TextbookAttacks.MaxwellLightningBolt.new()
				_attach_vfx(bolt, Vector3.ZERO)
				bolt.setup_bolt(ppos, l_yaw, float(i) * 0.28, _player)
			attack_impact.emit(sk, phase, sid)

		"schrodinger_box":
			_state_dur = 1.15
			var outcomes: Array[String] = ["heal", "bomb", "maodie"]
			outcomes.shuffle()
			for i: int in range(3):
				var ang: float = float(i) * (TAU / 3.0) + randf() * 0.4
				var bpos: Vector3 = ppos + Vector3(cos(ang) * 3.6, 0.0, sin(ang) * 3.6)
				var bx := TextbookAttacks.SchrodingerBoxNode.new()
				_attach_vfx(bx, Vector3.ZERO)
				bx.setup_box(bpos, outcomes[i], _player)
			attack_impact.emit(sk, phase, sid)

		"heisenberg_uncertainty":
			_state_dur = Tuning.TEXTBOOK_HEISENBERG_SEC
			_start_heisenberg_clones()
			attack_impact.emit(sk, phase, sid)

		_:
			_state_dur = 0.5


func _step_skill_exec(delta: float) -> void:
	_state_timer += delta
	var sk: String = String(_cur_skill.get("id", ""))
	if sk == "fill_blank": # 书自己让到一边，别挡着空格
		var side: float = signf(global_position.x - _page_at.x) if absf(global_position.x - _page_at.x) > 0.5 else 1.0
		var to_side := Vector3(_page_at.x + side * 9.6 - global_position.x, 0.0, _page_at.z - 1.5 - global_position.z)
		global_position += to_side.limit_length(11.0 * delta)
		_clamp_to_bounds()
	elif sk == "gauss_sum":
		_skill_sub_timer += delta
		while _skill_sub_timer >= Tuning.TEXTBOOK_GAUSS_SHOT_INTERVAL and _skill_sub_count < Tuning.TEXTBOOK_GAUSS_SMALL_COUNT:
			_skill_sub_timer -= Tuning.TEXTBOOK_GAUSS_SHOT_INTERVAL
			_skill_sub_count += 1
			var display_n: int = _skill_sub_count
			var ppos: Vector3 = _player.global_position if is_instance_valid(_player) else (global_position + Vector3(0.0, 0.0, 5.0))
			var dir_v := Vector3(ppos.x - global_position.x, 0.0, ppos.z - global_position.z).normalized()
			var jitter: float = randf_range(-0.22, 0.22)
			_spawn_proj({
				"style": "orb",
				"text": "%d" % display_n,
				"color": TextbookAttacks.CYAN,
				"pos": global_position + Vector3(0.0, 1.4, 0.0),
				"dir": dir_v.rotated(Vector3.UP, jitter),
				"speed": 12.8,
				"damage": Tuning.TEXTBOOK_GAUSS_SMALL_DAMAGE,
				"reflect": 0.1, # 一百颗一起弹回去，每颗只算一点，不然一锤就把整段打没了
				"radius": 0.46,
				"src_key": "textbook_gauss_small",
			})
			if _skill_sub_count == Tuning.TEXTBOOK_GAUSS_SMALL_COUNT:
				attack_impact.emit("gauss_5050", phase, "gauss")
				# 终结合成一颗“5050”巨弹！
				SFX.play("explosion_bomb", -2.0)
				_spawn_proj({
					"style": "orb",
					"text": "5050",
					"color": TextbookAttacks.GOLD,
					"pos": global_position + Vector3(0.0, 1.8, 0.0),
					"dir": dir_v,
					"speed": 10.2,
					"damage": Tuning.TEXTBOOK_GAUSS_BIG_DAMAGE,
					"radius": 1.35,
					"life": 5.0,
					"src_key": "textbook_gauss_5050",
				})
	elif sk == "newton_gravity":
		if is_instance_valid(_player):
			var to_b := Vector3(global_position.x - _player.global_position.x, 0.0, global_position.z - _player.global_position.z)
			var dist: float = to_b.length()
			if dist > 2.0 and dist < 15.0:
				_player.global_position += to_b.normalized() * Tuning.TEXTBOOK_NEWTON_GRAVITY_PULL * delta
		_skill_sub_timer -= delta
		if _skill_sub_timer <= 0.0:
			_skill_sub_timer = 0.42
			for debris: Node in get_tree().get_nodes_in_group(&"debris"):
				if debris is RigidBody3D:
					var body: RigidBody3D = debris as RigidBody3D
					var inward: Vector3 = global_position - body.global_position
					inward.y = 0.0
					if inward.length() < 15.0 and inward.length() > 1.0:
						body.freeze = false
						body.sleeping = false
						body.linear_velocity = inward.normalized() * Tuning.TEXTBOOK_NEWTON_GRAVITY_PULL
						if is_instance_valid(_player) and body.global_position.distance_to(_player.global_position) < 1.5:
							TextbookAttacks._hit_player(_player, Tuning.TEXTBOOK_NEWTON_GRAVITY_DEBRIS_DMG, body.global_position, "textbook_gravity_debris")
			var ang: float = randf() * TAU
			var rock_pos: Vector3 = global_position + Vector3(cos(ang) * 11.0, 1.2, sin(ang) * 11.0)
			var inward: Vector3 = (global_position - rock_pos).normalized()
			inward.y = 0.0
			_spawn_proj({
				"style": "orb",
				"text": "G",
				"color": Color(0.62, 0.56, 0.52),
				"pos": rock_pos,
				"dir": inward,
				"speed": 9.2,
				"damage": Tuning.TEXTBOOK_NEWTON_GRAVITY_DEBRIS_DMG,
				"radius": 0.62,
				"life": 1.35,
				"src_key": "textbook_newton_gravity",
			})

	if _state_timer >= _state_dur:
		if _heisenberg_active:
			_clear_heisenberg_clones()
		_state = State.SKILL_RECOVER
		_state_timer = 0.0
		_state_dur = Tuning.TEXTBOOK_IDLE_GAP / _speed_mult() / StageRun.pace_rule()
		_set_book_pose(false)
		_face_lock = false
		if phase >= 2:
			_act.ring_off()
			_act.act("idle")


func _step_skill_recover(delta: float) -> void:
	_state_timer += delta
	_hover_height = move_toward(_hover_height, 0.85, delta * 3.0)
	if _state_timer >= _state_dur:
		_state = State.IDLE_HOVER
		_state_timer = 0.0
		_state_dur = 0.45


func _start_heisenberg_clones() -> void:
	_clear_heisenberg_clones()
	_heisenberg_active = true
	_heisenberg_origin = global_position
	_heisenberg_jump_timer = 0.0
	var vfx_layer: Node3D = FX.get_vfx_layer()
	if not is_instance_valid(vfx_layer):
		return
	for i: int in range(4):
		var cl := SageRig.new()
		cl.name = "HeisenbergClone_%d" % i
		vfx_layer.add_child(cl)
		cl.setup("heisenberg")
		cl.pose({"rx": -1.05, "rz": 0.55, "re": 0.75, "lx": -1.05, "lz": 0.55, "le": 0.75})
		_heisenberg_clones.append(cl)
	_relocate_heisenberg_positions()


func _relocate_heisenberg_positions() -> void:
	var slots: Array[Vector3] = []
	var base_ang: float = randf() * TAU
	for i: int in range(5):
		var a: float = base_ang + float(i) * (TAU / 5.0)
		var pt: Vector3 = _heisenberg_origin + Vector3(cos(a) * 6.0, 0.0, sin(a) * 6.0)
		pt.x = clampf(pt.x, _bounds.position.x + 3.5, _bounds.end.x - 3.5)
		pt.z = clampf(pt.z, _bounds.position.y + 3.5, _bounds.end.y - 3.5)
		pt.y = FX.sample_ground_y(pt, Tuning.BLOCK_ROAD_Y)
		slots.append(pt)
	slots.shuffle()
	global_position = slots[0]
	SFX.play("whoosh", -4.0, 1.5)
	for i: int in range(_heisenberg_clones.size()):
		if is_instance_valid(_heisenberg_clones[i]):
			_heisenberg_clones[i].global_position = slots[i + 1]
	for s: Vector3 in slots:
		SageFx.shock(s, 2.2, Color("#36e0c0"), 0.3)


func _tick_heisenberg(delta: float) -> void:
	for c: Node3D in _heisenberg_clones: # 假的发虚、手里没有书
		if is_instance_valid(c):
			var g: SageRig = c as SageRig
			g.tick(delta)
			g.basis = Basis(Vector3.UP, _act.face) * Basis.from_scale(Vector3.ONE * SageAct.TALL)
			g.set_look(Color(0.6, 1.0, 0.92, 0.35), 0.42 + 0.14 * sin(_t * 17.0 + c.get_index()))
	_heisenberg_jump_timer += delta
	if _heisenberg_jump_timer >= 0.95:
		_heisenberg_jump_timer = 0.0
		_relocate_heisenberg_positions()


func _clear_heisenberg_clones() -> void:
	_heisenberg_active = false
	for cl: Node3D in _heisenberg_clones:
		if is_instance_valid(cl):
			cl.queue_free()
	_heisenberg_clones.clear()


func _step_ultimate_countdown(delta: float) -> void:
	_hover_height = move_toward(_hover_height, 3.6, delta * 2.4)
	_tick_ult_sages(delta)
	_ult_countdown = maxf(0.0, _ult_countdown - delta)
	ultimate_countdown_tick.emit(_ult_countdown, _ult_id, true)

	# 归零在剩余 5 秒时触发快照（供庞加莱“回到过去”倒带用）
	if _ult_id == "zero" and not _ult_snapshot_taken and _ult_countdown <= Tuning.TEXTBOOK_ZERO_REWIND_TO_SEC:
		_ult_snapshot_taken = true
		zero_snapshot_requested.emit()

	# 核爆期间复用吉祥物耄耋疯狂哈气 + 手指指向圈外！
	if _ult_id == "nuke":
		_ult_mascot_warn_cd -= delta
		if _ult_mascot_warn_cd <= 0.0:
			_ult_mascot_warn_cd = 1.65
			_push_mascot_nuke_warning()

	if _ult_countdown <= 0.0:
		_execute_ultimate_detonation()


func _push_mascot_nuke_warning() -> void:
	if not is_instance_valid(_world) or not _world.has_method("get_hud"):
		return
	var hud_node: Node = _world.call("get_hud") as Node
	if not is_instance_valid(hud_node) or not hud_node.has_method("get_mascot_announcer"):
		return
	var mascot: MascotAnnouncerHud = hud_node.call("get_mascot_announcer") as MascotAnnouncerHud
	if not is_instance_valid(mascot):
		return
	var escape_dir := Vector3(1.0, 0.0, 0.0)
	if is_instance_valid(_player):
		var out_v := Vector3(_player.global_position.x - _ult_center.x, 0.0, _player.global_position.z - _ult_center.z)
		if out_v.length_squared() > 0.05:
			escape_dir = out_v.normalized()
	var safe_target: Vector3 = _ult_center + escape_dir * (Tuning.TEXTBOOK_ULT_RADIUS + 4.5)
	mascot.push_alert("nuke", "哈！！快跑出红圈！！要核爆了！！", 2.0, 4, false, "textbook_nuke", safe_target)


func _execute_ultimate_detonation() -> void:
	ultimate_countdown_tick.emit(0.0, _ult_id, false)
	var rad: float = Tuning.TEXTBOOK_ULT_RADIUS
	if _ult_id == "nuke":
		SFX.play("building_collapse", 4.0)
		SFX.play("explosion_car", 3.5)
		FX.add_trauma(1.0)
		var vfx_layer: Node3D = FX.get_vfx_layer()
		if is_instance_valid(vfx_layer):
			var cloud := TextbookAttacks.MushroomCloudFx.new()
			vfx_layer.add_child(cloud)
			cloud.setup_cloud(_ult_center)
		nuke_detonated.emit(_ult_center, rad)

		if is_instance_valid(_player):
			var dp: float = Vector2(_player.global_position.x - _ult_center.x, _player.global_position.z - _ult_center.z).length()
			if dp <= rad:
				# 核爆圈内直接死亡（跳过无敌帧）
				if _player.has_method("force_kill_by_ultimate"):
					_player.call("force_kill_by_ultimate", _ult_center, "textbook_nuke")
				else:
					TextbookAttacks._hit_player(_player, 9999, _ult_center, "textbook_nuke")
			else:
				FX.spawn_popup(_player.global_position + Vector3(0.0, 2.3, 0.0), "躲过核爆！冲击波震荡！", true, TextbookAttacks.GOLD)
				if _player.has_method("apply_external_knockback"):
					var out_d := Vector3(_player.global_position.x - _ult_center.x, 0.0, _player.global_position.z - _ult_center.z).normalized()
					_player.call("apply_external_knockback", out_d, 2.4, 0.25)

		if is_instance_valid(_ult_zone):
			_ult_zone.queue_free()
			_ult_zone = null
		_state = State.ULT_POST_WAIT
		_state_timer = 0.0
		_state_dur = 1.65
	else:
		# 归零：检测玩家是否在圈内 & 是否站在布劳威尔不动点
		SFX.play("electric_break", 3.5)
		FX.add_trauma(0.85)
		FX.spawn_landing_ring(_ult_center, rad)
		var in_circle: bool = false
		var on_fixed: bool = false
		if is_instance_valid(_player):
			var dp: float = Vector2(_player.global_position.x - _ult_center.x, _player.global_position.z - _ult_center.z).length()
			in_circle = dp <= rad
			var dfp: float = Vector2(_player.global_position.x - _ult_fixed_point.x, _player.global_position.z - _ult_fixed_point.z).length()
			on_fixed = dfp <= Tuning.TEXTBOOK_ZERO_FIXED_POINT_RADIUS + 0.35

		var player_zeroed: bool = in_circle and not on_fixed
		zero_detonated.emit(_ult_center, rad, _ult_fixed_point, player_zeroed, in_circle and on_fixed)

		if is_instance_valid(_ult_zone):
			_ult_zone.queue_free()
			_ult_zone = null

		if player_zeroed:
			_waiting_poincare_choice = true
			_state = State.ULT_POST_WAIT
			_state_timer = 0.0
			_state_dur = Tuning.TEXTBOOK_ZERO_POINCARE_DELAY
		else:
			if is_instance_valid(_player):
				var msg: String = "布劳威尔不动点生效 · 免疫归零！" if on_fixed else "成功逃出归零区域！"
				FX.spawn_popup(_player.global_position + Vector3(0.0, 2.4, 0.0), msg, true, TextbookAttacks.GOLD)
			_state = State.ULT_POST_WAIT
			_state_timer = 0.0
			_state_dur = 1.45


func _spawn_proj(cfg: Dictionary) -> void:
	var vfx_layer: Node3D = FX.get_vfx_layer()
	if not is_instance_valid(vfx_layer):
		return
	cfg["boss"] = self
	cfg["player"] = _player
	var p := TextbookAttacks.TextbookProjectile.new()
	vfx_layer.add_child(p)
	p.setup_proj(cfg)


func _attach_vfx(node: Node3D, world_pos: Vector3) -> void:
	var vfx_layer: Node3D = FX.get_vfx_layer()
	if not is_instance_valid(vfx_layer):
		node.queue_free()
		return
	vfx_layer.add_child(node)
	if world_pos != Vector3.ZERO:
		node.global_position = world_pos


func _clear_warning() -> void:
	if is_instance_valid(_active_warning):
		_active_warning.queue_free()
	_active_warning = null
