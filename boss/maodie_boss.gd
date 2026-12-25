class_name MaodieBoss
extends CharacterBody3D
## 应激者 耄耋 Boss 本体（两阶段 10 招式完整状态机 + 真猫逐帧动作贴纸）：
## - 本体待机/受击复用 ui/kit/mascot_idle/hiss/stress/wow.png（约 4.2m 高大立牌，不修改原图）
## - 动作帧（10–12fps 抽帧感，按立牌高度统一缩放、底边对齐）：
##   - swipe_0..6：连抓循环（3–4 下，每循环出红爪痕与判定）；叛变落地抓一下用其中一次
##   - kungfu_0..9：圆头拳法（站立组合拳，4 段前方小范围判定，一二阶段可用）
##   - fire_0..6：二阶段哈气·烈焰（扇形预警 + 扫射火焰 + 地面火焰池，持续 1.75s）
##   - leap_0..4：圆头陨落起跳/空中帧（落地切现有贴图 + 冲击波）
## - 身后浮现放大版 LionPhantom（约猫立牌 1.7–2.0 倍，一阶段半透明轮廓清楚，二阶段更实）
## - 立牌底边配双层落地软阴影 + 着地烟尘云团，柔化硬直线切口

signal ambush_claw_hit()
signal battle_started(max_hp: int)
signal hp_changed(cur_hp: int, max_hp: int)
signal phase2_started()
signal attack_started(skill_id: String, phase: int)
signal attack_impact(skill_id: String, phase: int)
signal claw_screen_fx(side: int, big: bool)
signal defeated(world_pos: Vector3)

const TEX_IDLE: Texture2D = preload("res://ui/kit/mascot_idle.png")
const TEX_HISS: Texture2D = preload("res://ui/kit/mascot_hiss.png")
const TEX_STRESS: Texture2D = preload("res://ui/kit/mascot_stress.png")
const TEX_WOW: Texture2D = preload("res://ui/kit/mascot_wow.png")
const LionPhantomScript = preload("res://boss/lion_phantom.gd")

const ANIM_SWIPE: Array[Texture2D] = [
	preload("res://ui/kit/maodie_anim/swipe_0.png"),
	preload("res://ui/kit/maodie_anim/swipe_1.png"),
	preload("res://ui/kit/maodie_anim/swipe_2.png"),
	preload("res://ui/kit/maodie_anim/swipe_3.png"),
	preload("res://ui/kit/maodie_anim/swipe_4.png"),
	preload("res://ui/kit/maodie_anim/swipe_5.png"),
	preload("res://ui/kit/maodie_anim/swipe_6.png"),
]
const SWIPE_BOTTOM_PAD: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 28.0 / 320.0, 76.0 / 320.0]

const ANIM_KUNGFU: Array[Texture2D] = [
	preload("res://ui/kit/maodie_anim/kungfu_0.png"),
	preload("res://ui/kit/maodie_anim/kungfu_1.png"),
	preload("res://ui/kit/maodie_anim/kungfu_2.png"),
	preload("res://ui/kit/maodie_anim/kungfu_3.png"),
	preload("res://ui/kit/maodie_anim/kungfu_4.png"),
	preload("res://ui/kit/maodie_anim/kungfu_5.png"),
	preload("res://ui/kit/maodie_anim/kungfu_6.png"),
	preload("res://ui/kit/maodie_anim/kungfu_7.png"),
	preload("res://ui/kit/maodie_anim/kungfu_8.png"),
	preload("res://ui/kit/maodie_anim/kungfu_9.png"),
]
const KUNGFU_BOTTOM_PAD: Array[float] = [
	33.0 / 320.0, 44.0 / 320.0, 0.0, 73.0 / 320.0, 57.0 / 320.0,
	57.0 / 320.0, 0.0, 0.0, 53.0 / 320.0, 35.0 / 320.0,
]
const KUNGFU_HIT_FRAMES: Array[int] = [3, 5, 7, 9]

const ANIM_FIRE: Array[Texture2D] = [
	preload("res://ui/kit/maodie_anim/fire_0.png"),
	preload("res://ui/kit/maodie_anim/fire_1.png"),
	preload("res://ui/kit/maodie_anim/fire_2.png"),
	preload("res://ui/kit/maodie_anim/fire_3.png"),
	preload("res://ui/kit/maodie_anim/fire_4.png"),
	preload("res://ui/kit/maodie_anim/fire_5.png"),
	preload("res://ui/kit/maodie_anim/fire_6.png"),
]

const ANIM_LEAP: Array[Texture2D] = [
	preload("res://ui/kit/maodie_anim/leap_0.png"),
	preload("res://ui/kit/maodie_anim/leap_1.png"),
	preload("res://ui/kit/maodie_anim/leap_2.png"),
	preload("res://ui/kit/maodie_anim/leap_3.png"),
	preload("res://ui/kit/maodie_anim/leap_4.png"),
]
const LEAP_BOTTOM_PAD: Array[float] = [0.0, 0.0, 0.0, 16.0 / 320.0, 28.0 / 320.0]

enum State {
	AMBUSH_POUNCE = 0,
	AMBUSH_CLAW = 1,
	IDLE_CHASE = 2,
	HISS_WINDUP = 3,
	HISS_RECOVER = 4,
	CHARGE_WINDUP = 5,
	CHARGE_DASH = 6,
	CHARGE_RECOVER = 7,
	CLAW_APPROACH = 8,
	CLAW_SWING = 9,
	CLAW_RECOVER = 10,
	FUR_WINDUP = 11,
	FUR_RECOVER = 12,
	KUNGFU_APPROACH = 13,
	KUNGFU_COMBO = 14,
	KUNGFU_RECOVER = 15,
	PHASE2_TRANSITION = 16,
	LION_POUNCE_WAIT = 17,
	DUAL_ROAR_WINDUP = 18,
	DUAL_ROAR_SECOND = 19,
	DUAL_ROAR_RECOVER = 20,
	METEOR_JUMP = 21,
	METEOR_SLAM = 22,
	FLAME_WINDUP = 23,
	FLAME_SPRAY = 24,
	FLAME_RECOVER = 25,
	DEFEATED = 26,
	BIG = 27, # 压场招「激光笔」
}

var max_hp: int = 260
var hp: int = 260
var phase: int = 1

var _player: Node3D = null
var _bounds: Rect2 = Rect2(-98.0, -68.0, 196.0, 136.0)
var _state: int = State.AMBUSH_POUNCE
var _state_timer: float = 0.0
var _state_dur: float = 0.35
var _t: float = 0.0
var _built: bool = false
var _defeated_flag: bool = false
var _phase2_triggered: bool = false
var _battle_announced: bool = false

# 视觉组件
var _sprite: Sprite3D = null
var _ground_shadow: MeshInstance3D = null
var _ground_shadow_outer: MeshInstance3D = null
var _base_dust_root: Node3D = null
var _base_dust_puffs: Array[MeshInstance3D] = []
static var _soft_radial_tex: ImageTexture = null
var _lion: LionPhantom = null
var _base_pixel_size: float = 0.014
var _cur_bottom_pad_ratio: float = 0.0
var _prowl: float = 1.0 # 往哪边绕
var _visual_y_offset: float = 0.0
var _visual_scale_mult: Vector3 = Vector3.ONE
var _flash_timer: float = 0.0
var _hit_shake_timer: float = 0.0
var _ambient_dust_timer: float = 0.0
var _current_tex_key: String = "hiss"

# 招式队列（涵盖全部既有招式 + 圆头拳法 + 二阶段哈气·烈焰）
var _p1_queue: Array[String] = ["hiss_wave", "round_charge", "triple_claw", "laser_pen", "kungfu_combo", "fur_burst"]
var _p2_queue: Array[String] = ["lion_pounce", "hiss_flame", "dual_roar", "laser_pen", "meteor", "kungfu_combo", "charge_combo", "triple_claw", "fur_burst"]
var _p1_idx: int = 0
var _forced_i: int = 0
var _p2_idx: int = 0
var _current_skill_id: String = ""

# 招式运行时参数
var _aim_dir: Vector3 = Vector3(0.0, 0.0, 1.0)
var _active_warning: Node3D = null
var _active_warning_2: Node3D = null
var _active_flame_cone: MaodieAttacks.FlameConeVisual = null
var _ambush_start_pos: Vector3 = Vector3.ZERO
var _ambush_target_pos: Vector3 = Vector3.ZERO
var _ambush_claw_fired: bool = false
var _charge_traveled: float = 0.0
var _charge_hit_player: bool = false
var _charge_combo_followup: bool = false

# 连抓动画循环状态
var _claw_anim_t: float = 0.0
var _claw_total_loops: int = 3
var _claw_last_hit_loop: int = -1
var _claw_finishing: bool = false

# 圆头拳法状态
var _kungfu_anim_t: float = 0.0
var _kungfu_last_frame: int = -1

# 哈气·烈焰状态
var _flame_base_yaw: float = 0.0
var _flame_sweep_sign: float = 1.0
var _flame_tick_timer: float = 0.0
var _flame_pool_timer: float = 0.0
var _flame_fx_timer: float = 0.0
var _flame_anim_t: float = 0.0

var _meteor_target: Vector3 = Vector3.ZERO
var _meteor_start: Vector3 = Vector3.ZERO
var _meteor_locked: bool = false
var _lion_pounce_done: bool = false
var _defeat_reward_given: bool = false
var _defeat_emitted: bool = false


func setup(p_player: Node3D, p_bounds: Rect2, spawn_pos: Vector3) -> void:
	_player = p_player
	_bounds = p_bounds
	max_hp = Investigation.boss_hp("耄耋", Tuning.MAODIE_MAX_HP, 1.0, float(get_meta("boss_multiplier", 1.0)))
	hp = max_hp
	phase = 1
	var gy: float = FX.sample_ground_y(spawn_pos, Tuning.BLOCK_ROAD_Y)
	global_position = Vector3(spawn_pos.x, gy, spawn_pos.z)
	if is_inside_tree() and not _built:
		_build_visuals()
	_begin_ambush_pounce()


func _ready() -> void:
	add_to_group(&"maodie_boss")
	collision_layer = 128
	collision_mask = 0
	if not _built:
		_build_visuals()


func _exit_tree() -> void:
	_clear_warnings()
	_clear_flame_cone()
	if is_instance_valid(_lion):
		_lion.queue_free()
	_lion = null


func is_defeated() -> bool:
	return _defeated_flag


func is_invulnerable() -> bool:
	return _defeated_flag or _state == State.AMBUSH_POUNCE or _state == State.AMBUSH_CLAW or _state == State.PHASE2_TRANSITION or _state == State.METEOR_JUMP


func get_current_skill_id() -> String:
	return _current_skill_id


func get_phase() -> int:
	return phase


## 供玩家完美闪避检测：Boss 正在近距离危险出招前摇末尾、挥击或喷火中
func is_telegraphing_near(pos: Vector3) -> bool:
	if _defeated_flag:
		return false
	if is_instance_valid(_big) and _big.near(pos):
		return true
	var d_xz: float = Vector2(pos.x - global_position.x, pos.z - global_position.z).length()
	if _state == State.CHARGE_DASH and d_xz <= 4.2:
		return true
	if _state == State.HISS_WINDUP and (_state_dur - _state_timer) <= 0.30 and d_xz <= Tuning.MAODIE_HISS_RANGE + 0.8:
		return true
	if _state == State.CLAW_SWING and d_xz <= Tuning.MAODIE_CLAW_RANGE_BIG + 0.9:
		return true
	if (_state == State.KUNGFU_APPROACH or _state == State.KUNGFU_COMBO) and d_xz <= Tuning.MAODIE_KUNGFU_RANGE + 0.9:
		return true
	if (_state == State.FLAME_WINDUP or _state == State.FLAME_SPRAY) and d_xz <= Tuning.MAODIE_FLAME_RANGE + 0.6:
		return true
	if _state == State.METEOR_JUMP and _meteor_locked and (_state_dur - _state_timer) <= 0.30:
		if Vector2(pos.x - _meteor_target.x, pos.z - _meteor_target.z).length() <= Tuning.MAODIE_METEOR_RADIUS + 0.8:
			return true
	return false


static func _get_soft_radial_tex() -> ImageTexture:
	if _soft_radial_tex != null:
		return _soft_radial_tex
	var sz: int = 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz - 1) * 0.5
	for y: int in range(sz):
		for x: int in range(sz):
			var dx: float = (float(x) - half) / half
			var dy: float = (float(y) - half) / half
			var r: float = sqrt(dx * dx + dy * dy)
			var a: float = clampf(1.0 - r, 0.0, 1.0)
			# 平滑实心高斯羽化，无圆环硬边
			a = a * a * (3.0 - 2.0 * a)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	_soft_radial_tex = ImageTexture.create_from_image(img)
	return _soft_radial_tex


func _build_visuals() -> void:
	_built = true
	var soft_tex: ImageTexture = _get_soft_radial_tex()

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = Tuning.MAODIE_HIT_RADIUS
	cap.height = Tuning.MAODIE_VISUAL_HEIGHT
	col.shape = cap
	col.position = Vector3(0.0, Tuning.MAODIE_VISUAL_HEIGHT * 0.5, 0.0)
	add_child(col)

	# 1. 双层纯径向羽化落地软阴影（托住猫立牌底边，略向相机前伸消除悬空硬切感）
	_ground_shadow_outer = MeshInstance3D.new()
	_ground_shadow_outer.name = "GroundShadowOuter"
	_ground_shadow_outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sp_out := PlaneMesh.new()
	sp_out.size = Vector2(6.8, 4.4)
	_ground_shadow_outer.mesh = sp_out
	_ground_shadow_outer.position = Vector3(0.0, 0.035, 0.18)
	var smat_out := StandardMaterial3D.new()
	smat_out.albedo_texture = soft_tex
	smat_out.albedo_color = Color(0.03, 0.02, 0.03, 0.42)
	smat_out.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat_out.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat_out.cull_mode = BaseMaterial3D.CULL_DISABLED
	smat_out.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_ground_shadow_outer.material_override = smat_out
	add_child(_ground_shadow_outer)

	_ground_shadow = MeshInstance3D.new()
	_ground_shadow.name = "GroundShadow"
	_ground_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sp := PlaneMesh.new()
	sp.size = Vector2(5.2, 2.9)
	_ground_shadow.mesh = sp
	_ground_shadow.position = Vector3(0.0, 0.048, 0.22)
	var smat := StandardMaterial3D.new()
	smat.albedo_texture = soft_tex
	smat.albedo_color = Color(0.02, 0.015, 0.02, 0.86)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.cull_mode = BaseMaterial3D.CULL_DISABLED
	smat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_ground_shadow.material_override = smat
	add_child(_ground_shadow)

	# 2. 立牌脚底蓬松落地烟尘云团（柔化立牌底边硬直线，让它稳稳踏在地上）
	_base_dust_root = Node3D.new()
	_base_dust_root.name = "BaseDustCluster"
	add_child(_base_dust_root)
	_base_dust_puffs.clear()
	var puff_specs: Array = [
		[Vector3(-1.62, 0.26, 0.24), Vector2(2.05, 0.92), 0.42],
		[Vector3(-0.82, 0.22, 0.34), Vector2(2.35, 0.96), 0.48],
		[Vector3(0.04, 0.20, 0.38), Vector2(2.55, 1.00), 0.50],
		[Vector3(0.86, 0.23, 0.33), Vector2(2.30, 0.94), 0.46],
		[Vector3(1.64, 0.27, 0.22), Vector2(2.00, 0.90), 0.40],
	]
	for i: int in range(puff_specs.size()):
		var spec: Array = puff_specs[i] as Array
		var puff := MeshInstance3D.new()
		puff.name = "BaseDust_%d" % i
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var qm := QuadMesh.new()
		qm.size = spec[1] as Vector2
		puff.mesh = qm
		puff.position = spec[0] as Vector3
		var dmat := StandardMaterial3D.new()
		dmat.albedo_texture = soft_tex
		dmat.albedo_color = Color(0.82, 0.77, 0.71, float(spec[2]))
		dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dmat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		dmat.billboard_keep_scale = true
		dmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		dmat.render_priority = 8
		puff.material_override = dmat
		_base_dust_root.add_child(puff)
		_base_dust_puffs.append(puff)

	# 3. 真猫大立牌 Sprite3D（严格使用原始贴纸与动作帧，不修改图片；高度 ~4.2m = 2.5 倍主角）
	_sprite = Sprite3D.new()
	_sprite.name = "MaodieSprite"
	_sprite.texture = TEX_HISS
	_base_pixel_size = Tuning.MAODIE_VISUAL_HEIGHT / maxf(float(TEX_HISS.get_height()), 1.0)
	_sprite.pixel_size = _base_pixel_size
	_sprite.centered = true
	_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_sprite.shaded = false
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sprite.render_priority = 6
	_sprite.position = Vector3(0.0, Tuning.MAODIE_VISUAL_HEIGHT * 0.5, 0.0)
	add_child(_sprite)

	# 4. 身后猩红+金色狮子幻影（约猫立牌 1.7–2.0 倍）
	_lion = LionPhantomScript.new() as LionPhantom
	_lion.name = "LionPhantom"
	add_child(_lion)
	_lion.setup(self)


func _set_sticker(key: String) -> void:
	var tex: Texture2D = TEX_IDLE
	match key:
		"hiss":
			tex = TEX_HISS
		"stress":
			tex = TEX_STRESS
		"wow":
			tex = TEX_WOW
		_:
			tex = TEX_IDLE
	_set_anim_texture(tex, "sticker_" + key, 0.0)


func _set_anim_texture(tex: Texture2D, key: String, bottom_pad_ratio: float = 0.0) -> void:
	if _sprite == null or tex == null:
		return
	if _current_tex_key == key:
		return
	_current_tex_key = key
	_cur_bottom_pad_ratio = bottom_pad_ratio
	_sprite.texture = tex
	_base_pixel_size = Tuning.MAODIE_VISUAL_HEIGHT / maxf(float(tex.get_height()), 1.0)
	_sprite.pixel_size = _base_pixel_size


func _anim_fps() -> float:
	return Tuning.MAODIE_ANIM_FPS * _speed_mult()


func _speed_mult() -> float:
	return Tuning.MAODIE_PHASE2_SPEED_MULT if phase >= 2 else 1.0


func _scaled_dur(base_sec: float) -> float:
	return maxf(0.12, base_sec / _speed_mult())


func _clear_warnings() -> void:
	if is_instance_valid(_active_warning):
		_active_warning.queue_free()
	_active_warning = null
	if is_instance_valid(_active_warning_2):
		_active_warning_2.queue_free()
	_active_warning_2 = null


func _clear_flame_cone() -> void:
	if is_instance_valid(_active_flame_cone):
		_active_flame_cone.queue_free()
	_active_flame_cone = null


func _dir_to_player() -> Vector3:
	if not is_instance_valid(_player):
		return Vector3(0.0, 0.0, 1.0)
	var v := Vector3(_player.global_position.x - global_position.x, 0.0, _player.global_position.z - global_position.z)
	return v.normalized() if v.length_squared() > 0.001 else Vector3(0.0, 0.0, 1.0)


func _dist_to_player() -> float:
	if not is_instance_valid(_player):
		return 999.0
	return Vector2(_player.global_position.x - global_position.x, _player.global_position.z - global_position.z).length()


func _clamp_to_bounds(p: Vector3) -> Vector3:
	var x: float = clampf(p.x, _bounds.position.x + 2.5, _bounds.end.x - 2.5)
	var z: float = clampf(p.z, _bounds.position.y + 2.5, _bounds.end.y - 2.5)
	var gy: float = FX.sample_ground_y(Vector3(x, p.y, z), Tuning.BLOCK_ROAD_Y)
	return Vector3(x, gy, z)


# ===================== 开场落地扑抓（使用一次 swipe 动作帧） =====================
func _begin_ambush_pounce() -> void:
	_state = State.AMBUSH_POUNCE
	_state_timer = 0.0
	_state_dur = 0.30
	_ambush_claw_fired = false
	_set_anim_texture(ANIM_SWIPE[0], "swipe_0", SWIPE_BOTTOM_PAD[0])
	_ambush_start_pos = global_position
	var ppos: Vector3 = _player.global_position if is_instance_valid(_player) else global_position
	var to_p := Vector3(ppos.x - global_position.x, 0.0, ppos.z - global_position.z)
	var d: float = to_p.length()
	var dir: Vector3 = to_p.normalized() if d > 0.05 else Vector3(0.0, 0.0, 1.0)
	_ambush_target_pos = _clamp_to_bounds(ppos - dir * 1.9)

	SFX.play("land_thud", 1.8)
	FX.add_trauma(0.55)
	FX.spawn_dust(global_position, Vector3.UP, 28, Palette.RUBBLE_DUST, Vector3(1.6, 0.4, 1.6))
	MaodieAttacks.spawn_boss_ring(global_position, 3.6, MaodieAttacks.WARN_RED, 0.34)
	FX.spawn_popup(global_position + Vector3(0.0, 4.3, 0.0), "哈！！！！", true, MaodieAttacks.WARN_RED)


func _begin_ambush_claw_anim() -> void:
	_state = State.AMBUSH_CLAW
	_state_timer = 0.0
	_state_dur = 5.0 / Tuning.MAODIE_ANIM_FPS # 播完 swipe_1..5 一次挥爪
	_ambush_claw_fired = false
	_set_anim_texture(ANIM_SWIPE[1], "swipe_1", SWIPE_BOTTOM_PAD[1])


func _execute_ambush_claw_hit() -> void:
	_ambush_claw_fired = true
	SFX.play("maodie_claw", 1.8)
	FX.add_trauma(0.45)
	claw_screen_fx.emit(0, false)
	if is_instance_valid(_player):
		FX.spawn_sparks(_player.global_position + Vector3(0.0, 1.1, 0.0), _dir_to_player(), 18, MaodieAttacks.WARN_RED)
		if _player.has_method("take_damage"):
			_player.call("take_damage", Tuning.MAODIE_AMBUSH_CLAW_DAMAGE, global_position, 0.0, 0.0, 1.0, false, "maodie_ambush")
		if _player.has_method("apply_external_knockback"):
			_player.call("apply_external_knockback", _dir_to_player(), 2.4, 0.22)
	ambush_claw_hit.emit()
	if not _battle_announced:
		_battle_announced = true
		battle_started.emit(max_hp)
		hp_changed.emit(hp, max_hp)


func _enter_idle_chase(custom_wait: float = -1.0) -> void:
	_clear_warnings()
	_clear_flame_cone()
	_state = State.IDLE_CHASE
	_state_timer = 0.0
	if randf() < 0.5:
		_prowl = -_prowl
	_state_dur = custom_wait if custom_wait > 0.0 else _scaled_dur(Tuning.MAODIE_ATTACK_IDLE_GAP) / StageRun.pace_rule()
	_visual_y_offset = 0.0
	_visual_scale_mult = Vector3.ONE
	_set_sticker("idle")


# ===================== 选招与招式入口 =====================
func _choose_next_attack() -> void:
	var skill: String = ""
	if phase == 1:
		skill = _p1_queue[_p1_idx % _p1_queue.size()]
		_p1_idx += 1
	else:
		skill = _p2_queue[_p2_idx % _p2_queue.size()]
		_p2_idx += 1
	for arg: String in OS.get_cmdline_user_args(): # --boss-move=招式1,招式2：只按顺序出这几招，验收和录像用
		if arg.begins_with("--boss-move="):
			var only: PackedStringArray = arg.trim_prefix("--boss-move=").split(",", false)
			skill = only[_forced_i % only.size()]
			_forced_i += 1

	_current_skill_id = skill
	match skill:
		"hiss_wave":
			_start_hiss_wave()
		"round_charge":
			_charge_combo_followup = false
			_start_round_charge()
		"charge_combo":
			_charge_combo_followup = true
			_start_round_charge()
		"triple_claw":
			_start_triple_claw()
		"kungfu_combo":
			_start_kungfu_combo()
		"fur_burst":
			_start_fur_burst()
		"lion_pounce":
			_start_lion_pounce()
		"hiss_flame":
			_start_hiss_flame()
		"dual_roar":
			_start_dual_roar()
		"meteor":
			_start_meteor()
		"laser_pen":
			_start_laser_pen()
		_:
			_start_hiss_wave()


# --- 压场招：激光笔（boss/extra/big/cat_laser.gd）---
var _big: BigMove = null
var _look: Vector3 = Vector3.ZERO


func _start_laser_pen() -> void:
	_clear_warnings()
	_state = State.BIG
	_state_timer = 0.0
	_state_dur = 60.0
	_set_sticker("wow")
	_big = BigMove.start("耄耋", self, _player, _bounds, "maodie", 1.0, MaodieAttacks.WARN_RED, phase >= 2)
	_big.over.connect(func(stun: float) -> void:
		_big = null
		_state_timer = 0.0
		_state_dur = stun if stun > 0.0 else 0.6
		_visual_y_offset = 0.0
		_set_sticker("stress" if stun > 0.0 else "idle"))
	attack_started.emit("laser_pen", phase)


## 压场招告诉它红点在哪
func watch(at: Vector3) -> void:
	_look = at


func _stop_big() -> void:
	if is_instance_valid(_big):
		_big.cancel()
	_big = null


## 眼睛盯着红点，绕着场子一窜一窜地跟，但不真扑上去
func _step_big(delta: float) -> void:
	if not is_instance_valid(_big):
		if _state_dur > 1.0: # 拍晕了：原地打晃
			_visual_scale_mult = Vector3(1.0 + 0.05 * sin(_t * 9.0), 1.0 - 0.05 * sin(_t * 9.0), 1.0)
			if fmod(_t, 0.4) < delta:
				FX.spawn_sparks(global_position + Vector3(0, 3.4, 0), Vector3.UP, 5, Color("#ffe066"))
		if _state_timer >= _state_dur:
			_enter_idle_chase()
		return
	if _look == Vector3.ZERO:
		return
	var to := Vector3(_look.x - global_position.x, 0.0, _look.z - global_position.z)
	var d: float = maxf(to.length(), 0.05)
	var hop: float = fposmod(_t, 0.7) / 0.7
	var dir: Vector3 = (to / d).cross(Vector3.UP) * _prowl + to / d * clampf((d - 7.0) * 0.5, -1.0, 1.0)
	if hop < 0.45:
		global_position = _clamp_to_bounds(global_position + dir.normalized() * 6.0 * delta)
		_visual_y_offset = sin(hop / 0.45 * PI) * 0.7
	else:
		_visual_y_offset = 0.0


# --- 招式 1：哈气冲击 ---
func _start_hiss_wave() -> void:
	_clear_warnings()
	_state = State.HISS_WINDUP
	_state_timer = 0.0
	_state_dur = _scaled_dur(Tuning.MAODIE_HISS_WINDUP_SEC)
	_aim_dir = _dir_to_player()
	_set_sticker("hiss")
	SFX.play("enemy_windup", 0.5)
	if is_instance_valid(_lion) and phase == 1:
		_lion.trigger_assist_roar(_state_dur + 0.25)

	var vfx_layer: Node3D = FX.get_vfx_layer()
	if is_instance_valid(vfx_layer):
		var warn := MaodieAttacks.ConeWarningNode.new()
		warn.name = "MaodieHissWarn"
		warn.position = Vector3(global_position.x, global_position.y + 0.06, global_position.z)
		warn.setup_cone(Tuning.MAODIE_HISS_RANGE, Tuning.MAODIE_HISS_HALF_DEG, _aim_dir, _state_dur)
		vfx_layer.add_child(warn)
		_active_warning = warn
	attack_started.emit("hiss_wave", phase)


func _fire_hiss_wave() -> void:
	_clear_warnings()
	SFX.play("maodie_hiss", 2.0)
	FX.add_trauma(0.42)
	var vfx_layer: Node3D = FX.get_vfx_layer()
	if is_instance_valid(vfx_layer):
		var wave := MaodieAttacks.HissWaveVisual.new()
		vfx_layer.add_child(wave)
		wave.setup_wave(global_position, _aim_dir, Tuning.MAODIE_HISS_RANGE, Tuning.MAODIE_HISS_HALF_DEG)
	FX.spawn_sparks(global_position + _aim_dir * 1.6 + Vector3(0.0, 1.5, 0.0), _aim_dir, 26, MaodieAttacks.WARN_RED)
	FX.spawn_dust(global_position + _aim_dir * 2.5, _aim_dir, 18, Palette.RUBBLE_DUST, Vector3(1.2, 0.5, 1.2))
	FX.spawn_popup(global_position + Vector3(0.0, 4.3, 0.0), "哈——!", true, MaodieAttacks.WARN_RED)

	if is_instance_valid(_player):
		var to_p := Vector3(_player.global_position.x - global_position.x, 0.0, _player.global_position.z - global_position.z)
		var d: float = to_p.length()
		var half_rad: float = deg_to_rad(Tuning.MAODIE_HISS_HALF_DEG)
		if d <= Tuning.MAODIE_HISS_RANGE and (d < 1.2 or _aim_dir.angle_to(to_p.normalized()) <= half_rad):
			var push_d: Vector3 = to_p.normalized() if d > 0.05 else _aim_dir
			if _player.has_method("take_damage"):
				_player.call("take_damage", Tuning.MAODIE_HISS_DAMAGE, global_position, 0.0, 0.0, 1.0, false, "maodie_hiss")
			if _player.has_method("apply_external_knockback"):
				_player.call("apply_external_knockback", push_d, Tuning.MAODIE_HISS_KNOCKBACK_DIST, 0.28)

	attack_impact.emit("hiss_wave", phase)
	_state = State.HISS_RECOVER
	_state_timer = 0.0
	_state_dur = _scaled_dur(0.50)


# --- 招式 2（与二阶段连段）：圆头冲撞 ---
func _start_round_charge() -> void:
	_clear_warnings()
	_state = State.CHARGE_WINDUP
	_state_timer = 0.0
	_state_dur = _scaled_dur(Tuning.MAODIE_CHARGE_WINDUP_SEC)
	_aim_dir = _dir_to_player()
	_charge_traveled = 0.0
	_charge_hit_player = false
	_set_sticker("hiss")
	SFX.play("enemy_windup", 1.0, 0.85)

	var vfx_layer: Node3D = FX.get_vfx_layer()
	if is_instance_valid(vfx_layer):
		var warn := MaodieAttacks.ChargeLineWarningNode.new()
		warn.name = "MaodieChargeWarn"
		warn.position = Vector3(global_position.x, global_position.y + 0.06, global_position.z)
		warn.setup_line(Tuning.MAODIE_CHARGE_WIDTH, Tuning.MAODIE_CHARGE_DIST, _aim_dir, _state_dur)
		vfx_layer.add_child(warn)
		_active_warning = warn
	attack_started.emit("charge_combo" if _charge_combo_followup else "round_charge", phase)


func _begin_charge_dash() -> void:
	_clear_warnings()
	_state = State.CHARGE_DASH
	_state_timer = 0.0
	_charge_traveled = 0.0
	_charge_hit_player = false
	SFX.play("dash_whoosh", 2.0, 0.72)
	FX.add_trauma(0.35)
	FX.spawn_dust(global_position, -_aim_dir, 22, Palette.RUBBLE_DUST, Vector3(1.1, 0.5, 1.1))
	FX.spawn_popup(global_position + Vector3(0.0, 4.2, 0.0), "圆头冲撞!", true, MaodieAttacks.WARN_RED)
	attack_impact.emit("charge_combo" if _charge_combo_followup else "round_charge", phase)


func _step_charge_dash(delta: float) -> void:
	var spd: float = Tuning.MAODIE_CHARGE_SPEED * _speed_mult()
	var step_d: float = spd * delta
	var next_p: Vector3 = _clamp_to_bounds(global_position + _aim_dir * step_d)
	var moved: float = Vector2(next_p.x - global_position.x, next_p.z - global_position.z).length()
	global_position = next_p
	_charge_traveled += maxf(moved, step_d * 0.5)

	_crush_obstacles(_aim_dir, Tuning.MAODIE_CHARGE_WIDTH * 0.95)

	if int(_charge_traveled * 2.0) != int((_charge_traveled - step_d) * 2.0):
		FX.spawn_dust(global_position, -_aim_dir, 8, Palette.WALL_BRICK_DUST, Vector3(0.8, 0.4, 0.8))

	if not _charge_hit_player and is_instance_valid(_player):
		var to_p := Vector3(_player.global_position.x - global_position.x, 0.0, _player.global_position.z - global_position.z)
		if to_p.length() <= Tuning.MAODIE_CHARGE_WIDTH * 0.85:
			if _player.has_method("take_damage"):
				var ok: Variant = _player.call("take_damage", Tuning.MAODIE_CHARGE_DAMAGE, global_position, 0.0, 0.0, 1.0, false, "maodie_ram")
				if ok is bool and bool(ok):
					_charge_hit_player = true
					var push_d: Vector3 = to_p.normalized() if to_p.length_squared() > 0.01 else _aim_dir
					if _player.has_method("apply_external_knockback"):
						_player.call("apply_external_knockback", push_d, Tuning.MAODIE_CHARGE_KNOCKBACK_DIST, 0.30)
					SFX.play("dash_bonk", 1.5)
					FX.add_trauma(0.58)
					FX.spawn_sparks(_player.global_position + Vector3(0.0, 1.0, 0.0), push_d, 20, MaodieAttacks.WARN_RED)

	if _charge_traveled >= Tuning.MAODIE_CHARGE_DIST:
		if _charge_combo_followup and phase >= 2:
			_charge_combo_followup = false
			_start_lion_pounce(true)
		else:
			_state = State.CHARGE_RECOVER
			_state_timer = 0.0
			_state_dur = _scaled_dur(0.55)


func _crush_obstacles(fwd: Vector3, radius: float) -> void:
	var probe: Vector3 = global_position + fwd * 0.8
	var w3d: World3D = get_world_3d()
	if w3d == null:
		return
	var near_t: Dictionary = SpatialQuery.nearby_targets(w3d, probe, radius + 1.0, radius + 1.0)
	for w_v: Variant in (near_t["wall_panels"] as Array):
		if not is_instance_valid(w_v) or not (w_v is Node3D):
			continue
		var wp: Node3D = w_v as Node3D
		if wp.has_method("is_broken") and bool(wp.call("is_broken")):
			continue
		if bool(wp.get(&"is_lintel")):
			continue
		if not wp.has_method("get_closest_point_to"):
			continue
		var cw: Vector3 = wp.call("get_closest_point_to", Vector3(probe.x, 1.0, probe.z)) as Vector3
		if Vector2(cw.x - probe.x, cw.z - probe.z).length() <= radius:
			var w_max: int = int(wp.get(&"max_hp"))
			wp.call("take_hit", maxi(w_max, 18), fwd, cw, true, false, true)
			FX.add_trauma(0.32)
			FX.spawn_dust(cw, fwd, 14, Palette.WALL_BRICK_DUST, Vector3(0.6, 0.6, 0.6))

	for b_v: Variant in (near_t["breakables"] as Array):
		if not is_instance_valid(b_v) or not (b_v is Node3D):
			continue
		var b3d: Node3D = b_v as Node3D
		if b3d.has_method("is_broken") and bool(b3d.call("is_broken")):
			continue
		var b_type: int = int(b3d.get(&"mat_type"))
		if b_type == BreakableMaterials.Type.CAMERA:
			continue
		if not b3d.has_method("get_closest_point_to"):
			continue
		var cb: Vector3 = b3d.call("get_closest_point_to", Vector3(probe.x, 0.8, probe.z)) as Vector3
		if Vector2(cb.x - probe.x, cb.z - probe.z).length() <= radius:
			if (b_type == BreakableMaterials.Type.CAR or b_type == BreakableMaterials.Type.POLICE_CAR or b_type == BreakableMaterials.Type.NEWS_VAN) and b3d.has_method("is_car_burning") and bool(b3d.call("is_car_burning")):
				continue
			var b_max: int = int(b3d.get(&"max_hp"))
			b3d.call("take_hit", maxi(b_max, 12), fwd, cb, false, 2.4, true)


# --- 招式 3：连抓（冲镜头挥爪动作帧 swipe_0..6 循环 3–4 下，每循环出红爪痕与判定） ---
func _start_triple_claw() -> void:
	_clear_warnings()
	_state = State.CLAW_APPROACH
	_state_timer = 0.0
	_state_dur = _scaled_dur(0.65)
	_aim_dir = _dir_to_player()
	_set_anim_texture(ANIM_SWIPE[0], "swipe_0", SWIPE_BOTTOM_PAD[0])
	SFX.play("enemy_windup", 0.7, 1.15)
	var vfx_layer: Node3D = FX.get_vfx_layer()
	if is_instance_valid(vfx_layer):
		var warn := MaodieAttacks.ConeWarningNode.new()
		warn.name = "MaodieClawWarn"
		warn.position = Vector3(global_position.x, global_position.y + 0.07, global_position.z)
		warn.setup_cone(Tuning.MAODIE_CLAW_RANGE_BIG, 65.0, _aim_dir, _state_dur)
		vfx_layer.add_child(warn)
		_active_warning = warn
	attack_started.emit("triple_claw", phase)


func _begin_claw_loop() -> void:
	_clear_warnings()
	_state = State.CLAW_SWING
	_state_timer = 0.0
	_claw_anim_t = 0.0
	_claw_total_loops = Tuning.MAODIE_CLAW_LOOP_COUNT_P2 if phase >= 2 else Tuning.MAODIE_CLAW_LOOP_COUNT_P1
	_claw_last_hit_loop = -1
	_claw_finishing = false
	_aim_dir = _dir_to_player()
	FX.spawn_popup(global_position + Vector3(0.0, 4.3, 0.0), "连抓!", true, MaodieAttacks.WARN_RED)


func _step_claw_loop(delta: float) -> void:
	var fps: float = _anim_fps()
	_claw_anim_t += delta * fps
	# 动作帧序列：先 1 帧 swipe_0 -> 循环 _claw_total_loops 次 [swipe_1, 2, 3, 4] -> 收尾 [swipe_5, 6]
	var total_loop_frames: int = _claw_total_loops * 4
	var idx_raw: int = int(floorf(_claw_anim_t))
	var frame_i: int = 0

	if idx_raw < 1:
		frame_i = 0
	elif idx_raw < 1 + total_loop_frames:
		var rel: int = idx_raw - 1
		var loop_idx: int = rel / 4
		var sub_f: int = rel % 4 # 0..3 -> swipe_1..4
		frame_i = 1 + sub_f
		# 每次循环挥到 swipe_2（冲镜头挥爪峰值）判定一次伤害并出一道红爪痕！
		if sub_f == 1 and loop_idx > _claw_last_hit_loop:
			_claw_last_hit_loop = loop_idx
			_execute_claw_loop_hit(loop_idx)
	elif idx_raw < 1 + total_loop_frames + 2:
		var end_i: int = idx_raw - (1 + total_loop_frames)
		frame_i = 5 + end_i
	else:
		attack_impact.emit("triple_claw", phase)
		_state = State.CLAW_RECOVER
		_state_timer = 0.0
		_state_dur = _scaled_dur(0.48)
		return

	_set_anim_texture(ANIM_SWIPE[frame_i], "swipe_%d" % frame_i, SWIPE_BOTTOM_PAD[frame_i])
	# 挥爪瞬间弹性扑前放大
	if frame_i >= 2 and frame_i <= 4:
		_visual_scale_mult = Vector3(1.14, 1.08, 1.0)
	else:
		_visual_scale_mult = _visual_scale_mult.lerp(Vector3.ONE, clampf(delta * 12.0, 0.0, 1.0))


func _execute_claw_loop_hit(loop_idx: int) -> void:
	_aim_dir = _dir_to_player()
	var is_big: bool = (loop_idx == _claw_total_loops - 1)
	var side: int = 0 if is_big else (-1 if (loop_idx % 2 == 0) else 1)
	var rng: float = Tuning.MAODIE_CLAW_RANGE_BIG if is_big else Tuning.MAODIE_CLAW_RANGE
	var dmg: int = Tuning.MAODIE_CLAW_DAMAGE_BIG if is_big else Tuning.MAODIE_CLAW_DAMAGE_SMALL

	global_position = _clamp_to_bounds(global_position + _aim_dir * (1.15 if is_big else 0.72))
	SFX.play("maodie_claw", 2.2 if is_big else 1.1, 0.85 if is_big else (1.16 if (loop_idx % 2 == 0) else 1.02))
	FX.add_trauma(0.54 if is_big else 0.28)
	FX.spawn_sparks(global_position + _aim_dir * 1.8 + Vector3(0.0, 1.3, 0.0), _aim_dir, 26 if is_big else 14, MaodieAttacks.WARN_RED)
	claw_screen_fx.emit(side, is_big)
	if is_big:
		MaodieAttacks.spawn_boss_ring(global_position + _aim_dir * 1.3, rng, MaodieAttacks.WARN_RED, 0.30)

	if is_instance_valid(_player):
		var to_p := Vector3(_player.global_position.x - global_position.x, 0.0, _player.global_position.z - global_position.z)
		var d: float = to_p.length()
		var half_rad: float = deg_to_rad(78.0 if is_big else 62.0)
		if d <= rng and (d < 1.35 or _aim_dir.angle_to(to_p.normalized()) <= half_rad):
			if _player.has_method("take_damage"):
				_player.call("take_damage", dmg, global_position, 0.0, 0.0, 1.0, false, "maodie_claw")
			if _player.has_method("apply_external_knockback"):
				var pd: Vector3 = to_p.normalized() if d > 0.05 else _aim_dir
				_player.call("apply_external_knockback", pd, 3.6 if is_big else 1.5, 0.24)


# --- 新增招式：圆头拳法（功夫耄耋 kungfu_0..9，一二阶段可用，4 段前方小范围判定） ---
func _start_kungfu_combo() -> void:
	_clear_warnings()
	_state = State.KUNGFU_APPROACH
	_state_timer = 0.0
	_state_dur = _scaled_dur(Tuning.MAODIE_KUNGFU_WINDUP_SEC + 0.28)
	_aim_dir = _dir_to_player()
	_set_anim_texture(ANIM_KUNGFU[0], "kungfu_0", KUNGFU_BOTTOM_PAD[0])
	SFX.play("enemy_windup", 0.9, 1.25)

	var vfx_layer: Node3D = FX.get_vfx_layer()
	if is_instance_valid(vfx_layer):
		var warn := MaodieAttacks.ConeWarningNode.new()
		warn.name = "MaodieKungfuWarn"
		warn.position = Vector3(global_position.x, global_position.y + 0.07, global_position.z)
		warn.setup_cone(Tuning.MAODIE_KUNGFU_RANGE, Tuning.MAODIE_KUNGFU_HALF_DEG, _aim_dir, _state_dur, MaodieAttacks.LION_GOLD)
		vfx_layer.add_child(warn)
		_active_warning = warn
	attack_started.emit("kungfu_combo", phase)


func _begin_kungfu_sequence() -> void:
	_clear_warnings()
	_state = State.KUNGFU_COMBO
	_state_timer = 0.0
	_kungfu_anim_t = 0.0
	_kungfu_last_frame = -1
	_aim_dir = _dir_to_player()
	FX.spawn_popup(global_position + Vector3(0.0, 4.4, 0.0), "圆头拳法!", true, MaodieAttacks.LION_GOLD)


func _step_kungfu_sequence(delta: float) -> void:
	var fps: float = _anim_fps()
	_kungfu_anim_t += delta * fps
	var fi: int = int(floorf(_kungfu_anim_t))
	if fi >= ANIM_KUNGFU.size():
		attack_impact.emit("kungfu_combo", phase)
		_state = State.KUNGFU_RECOVER
		_state_timer = 0.0
		_state_dur = _scaled_dur(0.46)
		return

	_set_anim_texture(ANIM_KUNGFU[fi], "kungfu_%d" % fi, KUNGFU_BOTTOM_PAD[fi])
	if fi != _kungfu_last_frame:
		_kungfu_last_frame = fi
		if KUNGFU_HIT_FRAMES.has(fi):
			_execute_kungfu_punch(fi == KUNGFU_HIT_FRAMES[KUNGFU_HIT_FRAMES.size() - 1])

	# 出拳帧前冲微拉宽，收招帧回弹
	if KUNGFU_HIT_FRAMES.has(fi):
		_visual_scale_mult = Vector3(1.12, 1.04, 1.0)
	else:
		_visual_scale_mult = _visual_scale_mult.lerp(Vector3.ONE, clampf(delta * 12.0, 0.0, 1.0))


func _execute_kungfu_punch(is_final: bool) -> void:
	_aim_dir = _dir_to_player()
	global_position = _clamp_to_bounds(global_position + _aim_dir * (1.05 if is_final else 0.58))
	SFX.play("dash_bonk" if is_final else "police_hit", 1.5 if is_final else 0.9, 0.85 if is_final else randf_range(1.05, 1.25))
	FX.add_trauma(0.45 if is_final else 0.20)
	var punch_pos: Vector3 = global_position + _aim_dir * 1.9 + Vector3(0.0, 1.4, 0.0)
	FX.spawn_sparks(punch_pos, _aim_dir, 22 if is_final else 12, MaodieAttacks.LION_GOLD if is_final else MaodieAttacks.WARN_RED)
	FX.spawn_dust(global_position, -_aim_dir, 8, Palette.RUBBLE_DUST, Vector3(0.8, 0.3, 0.8))
	if is_final:
		MaodieAttacks.spawn_boss_ring(global_position + _aim_dir * 1.4, Tuning.MAODIE_KUNGFU_RANGE, MaodieAttacks.LION_GOLD, 0.28)

	if is_instance_valid(_player):
		var to_p := Vector3(_player.global_position.x - global_position.x, 0.0, _player.global_position.z - global_position.z)
		var d: float = to_p.length()
		var half_rad: float = deg_to_rad(Tuning.MAODIE_KUNGFU_HALF_DEG)
		if d <= Tuning.MAODIE_KUNGFU_RANGE and (d < 1.3 or _aim_dir.angle_to(to_p.normalized()) <= half_rad):
			var dmg: int = Tuning.MAODIE_KUNGFU_DAMAGE_FINAL if is_final else Tuning.MAODIE_KUNGFU_DAMAGE_LIGHT
			if _player.has_method("take_damage"):
				_player.call("take_damage", dmg, global_position, 0.0, 0.0, 1.0, false, "maodie_kungfu")
			if _player.has_method("apply_external_knockback"):
				var pd: Vector3 = to_p.normalized() if d > 0.05 else _aim_dir
				_player.call("apply_external_knockback", pd, Tuning.MAODIE_KUNGFU_KNOCKBACK if is_final else 1.1, 0.24 if is_final else 0.14)


# --- 招式 4：应激炸毛（四周射出一圈猫毛刺弹幕） ---
func _start_fur_burst() -> void:
	_clear_warnings()
	_state = State.FUR_WINDUP
	_state_timer = 0.0
	_state_dur = _scaled_dur(Tuning.MAODIE_FUR_WINDUP_SEC)
	_set_sticker("stress")
	SFX.play("enemy_windup", 1.0, 1.3)

	var vfx_layer: Node3D = FX.get_vfx_layer()
	if is_instance_valid(vfx_layer):
		var warn := MaodieAttacks.BossCircleWarningNode.new()
		warn.name = "MaodieFurWarn"
		warn.position = Vector3(global_position.x, global_position.y + 0.06, global_position.z)
		warn.setup_circle(3.8, _state_dur, MaodieAttacks.WARN_RED, false)
		vfx_layer.add_child(warn)
		_active_warning = warn
	attack_started.emit("fur_burst", phase)


func _fire_fur_burst() -> void:
	_clear_warnings()
	_set_sticker("hiss")
	SFX.play("maodie_hiss", 1.8, 1.25)
	FX.add_trauma(0.45)
	MaodieAttacks.spawn_boss_ring(global_position, 4.4, MaodieAttacks.WARN_RED, 0.30)
	FX.spawn_sparks(global_position + Vector3(0.0, 1.4, 0.0), Vector3.UP, 32, MaodieAttacks.WARN_RED)
	FX.spawn_popup(global_position + Vector3(0.0, 4.3, 0.0), "应激炸毛!", true, MaodieAttacks.WARN_RED)

	var vfx_layer: Node3D = FX.get_vfx_layer()
	var parent_3d: Node3D = vfx_layer if is_instance_valid(vfx_layer) else (get_parent() as Node3D)
	if is_instance_valid(parent_3d):
		var count: int = Tuning.MAODIE_FUR_SPIKE_COUNT + (4 if phase >= 2 else 0)
		var base_ang: float = atan2(_dir_to_player().z, _dir_to_player().x)
		var spd: float = Tuning.MAODIE_FUR_SPIKE_SPEED * (1.15 if phase >= 2 else 1.0)
		for i: int in range(count):
			var ang: float = base_ang + TAU * float(i) / float(count)
			var d := Vector3(cos(ang), 0.0, sin(ang))
			var sp := MaodieAttacks.FurSpikeProjectile.new()
			sp.name = "FurSpike_%d_%d" % [Time.get_ticks_msec(), i]
			parent_3d.add_child(sp)
			sp.setup_spike(global_position + Vector3(0.0, 1.05, 0.0) + d * 1.1, d, spd, self)

	attack_impact.emit("fur_burst", phase)
	_state = State.FUR_RECOVER
	_state_timer = 0.0
	_state_dur = _scaled_dur(0.55)


# --- 转阶段（50% HP） ---
func _start_phase2_transition() -> void:
	_stop_big()
	_phase2_triggered = true
	phase = 2
	_clear_warnings()
	_clear_flame_cone()
	_state = State.PHASE2_TRANSITION
	_state_timer = 0.0
	_state_dur = Tuning.MAODIE_PHASE2_TRANSITION_SEC
	_visual_y_offset = 0.0
	_set_sticker("hiss")

	SFX.play("maodie_hiss", 2.2, 0.85)
	FX.add_trauma(0.95)
	MaodieAttacks.spawn_boss_ring(global_position, 9.5, MaodieAttacks.LION_GOLD, 0.60)
	MaodieAttacks.spawn_boss_ring(global_position, 7.0, MaodieAttacks.WARN_RED, 0.48)
	FX.spawn_sparks(global_position + Vector3(0.0, 2.2, 0.0), Vector3.UP, 48, MaodieAttacks.LION_GOLD)
	FX.spawn_popup(global_position + Vector3(0.0, 4.8, 0.0), "哈——气——!!", true, MaodieAttacks.LION_GOLD)

	if is_instance_valid(_lion):
		_lion.trigger_manifest(_state_dur)
	phase2_started.emit()


# --- 招式 5：狮魂扑击 ---
func _start_lion_pounce(from_combo: bool = false) -> void:
	_clear_warnings()
	_state = State.LION_POUNCE_WAIT
	_state_timer = 0.0
	_lion_pounce_done = false
	var warn_dur: float = _scaled_dur(Tuning.MAODIE_LION_POUNCE_WARN_SEC * (0.85 if from_combo else 1.0))
	_state_dur = warn_dur + 0.52
	_set_sticker("hiss")

	var target_pos: Vector3 = _player.global_position if is_instance_valid(_player) else (global_position + _aim_dir * 4.0)
	target_pos = _clamp_to_bounds(target_pos)

	var vfx_layer: Node3D = FX.get_vfx_layer()
	if is_instance_valid(vfx_layer):
		var warn := MaodieAttacks.BossCircleWarningNode.new()
		warn.name = "MaodieLionPounceWarn"
		warn.position = Vector3(target_pos.x, target_pos.y + 0.07, target_pos.z)
		warn.setup_circle(Tuning.MAODIE_LION_POUNCE_RADIUS, warn_dur, MaodieAttacks.LION_GOLD, false)
		vfx_layer.add_child(warn)
		_active_warning = warn

	var tag: String = "charge_combo" if from_combo else "lion_pounce"
	if not from_combo:
		attack_started.emit("lion_pounce", phase)
	if is_instance_valid(_lion):
		_lion.start_pounce(target_pos, warn_dur, Callable(self, "_on_lion_pounce_impact").bind(tag))
	else:
		_on_lion_pounce_impact(target_pos, tag)


func _on_lion_pounce_impact(impact_pos: Vector3, tag: String) -> void:
	_clear_warnings()
	_lion_pounce_done = true
	SFX.play("sledge_slam", 2.4, 0.78)
	FX.add_trauma(0.72)
	MaodieAttacks.spawn_boss_ring(impact_pos, Tuning.MAODIE_LION_POUNCE_RADIUS * 1.25, MaodieAttacks.LION_GOLD, 0.42)
	MaodieAttacks.spawn_boss_ring(impact_pos, Tuning.MAODIE_LION_POUNCE_RADIUS * 0.95, MaodieAttacks.WARN_RED, 0.34)
	FX.spawn_fire_puff(impact_pos + Vector3(0.0, 0.5, 0.0), 1.6)
	FX.spawn_sparks(impact_pos + Vector3(0.0, 0.8, 0.0), Vector3.UP, 34, MaodieAttacks.LION_GOLD)
	FX.spawn_dust(impact_pos, Vector3.UP, 24, Palette.RUBBLE_DUST, Vector3(1.6, 0.4, 1.6))

	if is_instance_valid(_player):
		var to_p := Vector3(_player.global_position.x - impact_pos.x, 0.0, _player.global_position.z - impact_pos.z)
		var d: float = to_p.length()
		if d <= Tuning.MAODIE_LION_POUNCE_RADIUS:
			if _player.has_method("take_damage"):
				_player.call("take_damage", Tuning.MAODIE_LION_POUNCE_DAMAGE, impact_pos, 0.0, 0.0, 1.0, false, "maodie_lion_pounce")
			if _player.has_method("apply_external_knockback"):
				var pd: Vector3 = to_p.normalized() if d > 0.05 else Vector3.RIGHT
				_player.call("apply_external_knockback", pd, Tuning.MAODIE_LION_POUNCE_KNOCKBACK, 0.30)

	attack_impact.emit(tag, phase)


# --- 新增二阶段招式：哈气·烈焰（喷火 fire_0..6 + 扇形预警 + 持续 1.75s 横扫火焰与地面火海） ---
func _start_hiss_flame() -> void:
	_clear_warnings()
	_clear_flame_cone()
	_state = State.FLAME_WINDUP
	_state_timer = 0.0
	_state_dur = _scaled_dur(Tuning.MAODIE_FLAME_WINDUP_SEC)
	_aim_dir = _dir_to_player()
	_flame_base_yaw = atan2(_aim_dir.x, _aim_dir.z)
	_flame_sweep_sign = 1.0 if (randf() > 0.5) else -1.0
	_set_anim_texture(ANIM_FIRE[0], "fire_0", 0.0)
	SFX.play("enemy_windup", 1.1, 0.78)
	if is_instance_valid(_lion):
		_lion.trigger_assist_roar(_state_dur + Tuning.MAODIE_FLAME_DURATION * 0.5)

	var vfx_layer: Node3D = FX.get_vfx_layer()
	if is_instance_valid(vfx_layer):
		var warn := MaodieAttacks.ConeWarningNode.new()
		warn.name = "MaodieFlameWarn"
		warn.position = Vector3(global_position.x, global_position.y + 0.07, global_position.z)
		var total_half_deg: float = Tuning.MAODIE_FLAME_SWEEP_DEG * 0.5 + Tuning.MAODIE_FLAME_HALF_DEG
		warn.setup_cone(Tuning.MAODIE_FLAME_RANGE, total_half_deg, _aim_dir, _state_dur, Palette.MOLOTOV_WARN_ORANGE)
		vfx_layer.add_child(warn)
		_active_warning = warn
	attack_started.emit("hiss_flame", phase)


func _begin_flame_spray() -> void:
	_clear_warnings()
	_state = State.FLAME_SPRAY
	_state_timer = 0.0
	_state_dur = Tuning.MAODIE_FLAME_DURATION
	_flame_anim_t = 0.0
	_flame_tick_timer = 0.08
	_flame_pool_timer = 0.12
	_flame_fx_timer = 0.0

	var start_yaw: float = _flame_base_yaw - deg_to_rad(Tuning.MAODIE_FLAME_SWEEP_DEG * 0.5) * _flame_sweep_sign
	var start_dir := Vector3(sin(start_yaw), 0.0, cos(start_yaw))
	var vfx_layer: Node3D = FX.get_vfx_layer()
	if is_instance_valid(vfx_layer):
		_active_flame_cone = MaodieAttacks.FlameConeVisual.new()
		_active_flame_cone.name = "MaodieFlameCone"
		vfx_layer.add_child(_active_flame_cone)
		_active_flame_cone.setup_flame_cone(global_position, start_dir, Tuning.MAODIE_FLAME_RANGE, Tuning.MAODIE_FLAME_HALF_DEG)

	SFX.play("maodie_hiss", 1.8, 0.90)
	SFX.play("flame_whoosh", 1.8)
	FX.add_trauma(0.42)
	FX.spawn_popup(global_position + Vector3(0.0, 4.5, 0.0), "哈气·烈焰!!", true, Palette.MOLOTOV_POOL_FIRE)
	attack_impact.emit("hiss_flame", phase)


func _step_flame_spray(delta: float) -> void:
	var p: float = clampf(_state_timer / maxf(_state_dur, 0.01), 0.0, 1.0)
	# 循环播放喷火帧 fire_2..5（10–12fps 抽帧感）
	_flame_anim_t += delta * Tuning.MAODIE_ANIM_FPS
	var fire_loop_idx: int = 2 + (int(floorf(_flame_anim_t)) % 4)
	_set_anim_texture(ANIM_FIRE[fire_loop_idx], "fire_%d" % fire_loop_idx, 0.0)

	# 喷火方向平滑扫过一个扇形角度
	var half_sweep_rad: float = deg_to_rad(Tuning.MAODIE_FLAME_SWEEP_DEG * 0.5)
	var cur_yaw: float = _flame_base_yaw + lerpf(-half_sweep_rad, half_sweep_rad, p) * _flame_sweep_sign
	var cur_dir := Vector3(sin(cur_yaw), 0.0, cos(cur_yaw))

	if is_instance_valid(_active_flame_cone):
		_active_flame_cone.set_pose(global_position, cur_dir)

	# 火焰粒子与喷火音效
	_flame_fx_timer -= delta
	if _flame_fx_timer <= 0.0:
		_flame_fx_timer = 0.13
		var d_rand: float = randf_range(2.2, Tuning.MAODIE_FLAME_RANGE * 0.86)
		var a_rand: float = cur_yaw + randf_range(-0.24, 0.24)
		var fpos: Vector3 = global_position + Vector3(sin(a_rand) * d_rand, 0.55, cos(a_rand) * d_rand)
		FX.spawn_fire_puff(fpos, randf_range(0.95, 1.35))
		FX.spawn_sparks(global_position + cur_dir * 1.8 + Vector3(0.0, 1.8, 0.0), cur_dir, 6, Palette.EXPLOSION_CORE)

	# 沿扫射地面落下复用燃烧瓶火焰风格的地面火池
	_flame_pool_timer -= delta
	if _flame_pool_timer <= 0.0:
		_flame_pool_timer = 0.34
		SFX.play("flame_whoosh", 0.9, randf_range(0.92, 1.12))
		var vfx_layer: Node3D = FX.get_vfx_layer()
		if is_instance_valid(vfx_layer):
			var pool_pos: Vector3 = _clamp_to_bounds(global_position + cur_dir * (Tuning.MAODIE_FLAME_RANGE * 0.56))
			var pool := MaodieAttacks.MaodieFirePoolNode.new()
			pool.name = "MaodieFirePool_%d" % Time.get_ticks_msec()
			vfx_layer.add_child(pool)
			pool.setup_pool(pool_pos, Tuning.MAODIE_FLAME_POOL_RADIUS, Tuning.MAODIE_FLAME_POOL_DURATION, Tuning.MAODIE_FLAME_POOL_DPS)

	# 扇形火锥实时灼烧判定
	_flame_tick_timer -= delta
	if _flame_tick_timer <= 0.0:
		_flame_tick_timer = Tuning.MAODIE_FLAME_TICK_SEC
		if is_instance_valid(_player):
			var to_p := Vector3(_player.global_position.x - global_position.x, 0.0, _player.global_position.z - global_position.z)
			var d: float = to_p.length()
			var half_rad: float = deg_to_rad(Tuning.MAODIE_FLAME_HALF_DEG + 4.0)
			if d <= Tuning.MAODIE_FLAME_RANGE and (d < 1.3 or cur_dir.angle_to(to_p.normalized()) <= half_rad):
				if _player.has_method("take_damage"):
					var ok: Variant = _player.call("take_damage", Tuning.MAODIE_FLAME_TICK_DAMAGE, global_position, 0.0, 0.0, 1.0, false, "maodie_flame")
					if ok is bool and bool(ok):
						FX.spawn_fire_puff(_player.global_position + Vector3(0.0, 0.7, 0.0), 0.95)

	if p >= 1.0:
		_clear_flame_cone()
		_set_anim_texture(ANIM_FIRE[6], "fire_6", 0.0)
		_state = State.FLAME_RECOVER
		_state_timer = 0.0
		_state_dur = _scaled_dur(0.45)


# --- 招式 6：双王咆哮（猫和狮魂先后震出两圈 360° 环形冲击波） ---
func _start_dual_roar() -> void:
	_clear_warnings()
	_state = State.DUAL_ROAR_WINDUP
	_state_timer = 0.0
	_state_dur = _scaled_dur(Tuning.MAODIE_DUAL_ROAR_WINDUP_SEC)
	_set_sticker("hiss")
	SFX.play("enemy_windup", 1.2, 0.8)
	if is_instance_valid(_lion):
		_lion.start_dual_roar(_state_dur + Tuning.MAODIE_DUAL_ROAR_GAP_SEC + 0.45)

	var vfx_layer: Node3D = FX.get_vfx_layer()
	if is_instance_valid(vfx_layer):
		var w1 := MaodieAttacks.BossCircleWarningNode.new()
		w1.position = Vector3(global_position.x, global_position.y + 0.06, global_position.z)
		w1.setup_circle(5.0, _state_dur, MaodieAttacks.WARN_RED, false)
		vfx_layer.add_child(w1)
		_active_warning = w1

		var w2 := MaodieAttacks.BossCircleWarningNode.new()
		w2.position = Vector3(global_position.x, global_position.y + 0.08, global_position.z)
		w2.setup_circle(8.2, _state_dur, MaodieAttacks.LION_GOLD, false)
		vfx_layer.add_child(w2)
		_active_warning_2 = w2

	attack_started.emit("dual_roar", phase)


func _spawn_roar_ring(is_second: bool) -> void:
	var vfx_layer: Node3D = FX.get_vfx_layer()
	var parent_3d: Node3D = vfx_layer if is_instance_valid(vfx_layer) else (get_parent() as Node3D)
	if is_instance_valid(parent_3d):
		var ring := MaodieAttacks.RoarShockwaveRing.new()
		ring.name = "DualRoarRing_%d" % (2 if is_second else 1)
		parent_3d.add_child(ring)
		ring.setup_wave(
			global_position,
			Tuning.MAODIE_DUAL_ROAR_MAX_RADIUS,
			Tuning.MAODIE_DUAL_ROAR_RING_SPEED * (1.12 if is_second else 1.0),
			Tuning.MAODIE_DUAL_ROAR_RING_BAND,
			Tuning.MAODIE_DUAL_ROAR_DAMAGE,
			MaodieAttacks.LION_GOLD if is_second else MaodieAttacks.WARN_RED
		)
	SFX.play("maodie_roar" if is_second else "maodie_hiss", 2.2)
	FX.add_trauma(0.65)
	FX.spawn_sparks(global_position + Vector3(0.0, 2.0, 0.0), Vector3.UP, 30, MaodieAttacks.LION_GOLD if is_second else MaodieAttacks.WARN_RED)
	if not is_second:
		FX.spawn_popup(global_position + Vector3(0.0, 4.6, 0.0), "双王咆哮!", true, MaodieAttacks.LION_GOLD)
		attack_impact.emit("dual_roar", phase)


# --- 招式 7：圆头陨落（起跳/空中用 leap_0..4，落地切现有贴图 + 冲击波碎石） ---
func _start_meteor() -> void:
	_clear_warnings()
	_state = State.METEOR_JUMP
	_state_timer = 0.0
	_state_dur = _scaled_dur(Tuning.MAODIE_METEOR_WARN_SEC)
	_meteor_start = global_position
	_meteor_target = _clamp_to_bounds(_player.global_position if is_instance_valid(_player) else global_position)
	_meteor_locked = false
	_set_anim_texture(ANIM_LEAP[0], "leap_0", LEAP_BOTTOM_PAD[0])
	SFX.play("bomb_jump_whoosh", 1.8, 0.85)
	FX.spawn_dust(global_position, Vector3.UP, 20, Palette.RUBBLE_DUST, Vector3(1.2, 0.3, 1.2))

	var vfx_layer: Node3D = FX.get_vfx_layer()
	if is_instance_valid(vfx_layer):
		var warn := MaodieAttacks.BossCircleWarningNode.new()
		warn.name = "MaodieMeteorWarn"
		warn.position = Vector3(_meteor_target.x, _meteor_target.y + 0.06, _meteor_target.z)
		warn.setup_circle(Tuning.MAODIE_METEOR_RADIUS, _state_dur, MaodieAttacks.WARN_RED, true)
		vfx_layer.add_child(warn)
		_active_warning = warn
	# 它自己盯着脚下砸，毛球往前头、侧面、更远处砸，不让人一直往一个方向跑
	FarDrops.rain(self, _player, _bounds, 5, 10, "maodie_ball", ["ball", Color("#e8a13a"), 0.9], 0.30)
	attack_started.emit("meteor", phase)


func _execute_meteor_slam() -> void:
	_clear_warnings()
	global_position = _meteor_target
	_visual_y_offset = 0.0
	_set_sticker("hiss") # 落地用 Boss 现有贴图 + 冲击波
	SFX.play("building_collapse", 1.5, 1.15)
	FX.add_trauma(0.92)
	MaodieAttacks.spawn_boss_ring(_meteor_target, Tuning.MAODIE_METEOR_RADIUS * 1.35, MaodieAttacks.WARN_RED, 0.44)
	MaodieAttacks.spawn_boss_ring(_meteor_target, Tuning.MAODIE_METEOR_RADIUS * 0.95, MaodieAttacks.LION_GOLD, 0.36)
	FX.spawn_dust(_meteor_target, Vector3.UP, 36, Palette.RUBBLE_DUST, Vector3(2.2, 0.5, 2.2))
	FX.spawn_sparks(_meteor_target + Vector3(0.0, 0.5, 0.0), Vector3.UP, 32, MaodieAttacks.LION_GOLD)
	FX.spawn_popup(_meteor_target + Vector3(0.0, 4.4, 0.0), "圆头陨落!!", true, MaodieAttacks.WARN_RED)

	var stone_cnt: int = 16
	for i: int in range(stone_cnt):
		var ang: float = TAU * float(i) / float(stone_cnt) + randf_range(-0.12, 0.12)
		var out_d := Vector3(cos(ang), 0.0, sin(ang))
		var sp_pos: Vector3 = _meteor_target + out_d * randf_range(0.6, 1.5) + Vector3(0.0, 0.45, 0.0)
		var sz := Vector3(randf_range(0.28, 0.52), randf_range(0.22, 0.42), randf_range(0.28, 0.50))
		FX.spawn_debris(
			sp_pos,
			Debris3D.Kind.WOOD_CHIP,
			sz,
			Palette.WALL_BRICK_DUST.lerp(Palette.CURB_STONE, randf()),
			out_d * randf_range(4.2, 8.8) + Vector3(0.0, randf_range(4.0, 7.8), 0.0),
			Vector3(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0), randf_range(-10.0, 10.0))
		)

	_crush_obstacles(Vector3.ZERO, Tuning.MAODIE_METEOR_RADIUS * 0.85)

	if is_instance_valid(_player):
		var to_p := Vector3(_player.global_position.x - _meteor_target.x, 0.0, _player.global_position.z - _meteor_target.z)
		var d: float = to_p.length()
		if d <= Tuning.MAODIE_METEOR_RADIUS:
			if _player.has_method("take_damage"):
				_player.call("take_damage", Tuning.MAODIE_METEOR_DAMAGE, _meteor_target, 0.0, 0.0, 1.0, false, "maodie_meteor")
			if _player.has_method("apply_external_knockback"):
				var pd: Vector3 = to_p.normalized() if d > 0.05 else Vector3.RIGHT
				_player.call("apply_external_knockback", pd, Tuning.MAODIE_METEOR_KNOCKBACK, 0.34)

	attack_impact.emit("meteor", phase)
	_state = State.METEOR_SLAM
	_state_timer = 0.0
	_state_dur = _scaled_dur(0.62)


# ===================== 受击与击败 =====================
func take_damage(amount: int, hit_dir: Vector3, hit_pos: Vector3, source_label: String = "", is_crit: bool = false) -> void:
	if amount <= 0 or is_invulnerable():
		return
	amount = BossGuard.trim(self, amount, max_hp)
	hp = maxi(0, hp - amount)
	HitFeel.boss_hit(self, [_sprite], _sprite, Tuning.MAODIE_VISUAL_HEIGHT, hit_dir, hit_pos + Vector3.UP * 0.4 - hit_dir * 0.8, is_crit)
	hp_changed.emit(hp, max_hp)

	SFX.boss_hurt("耄耋", amount, is_crit)
	var txt: String = "%s -%d!" % [source_label, amount] if not source_label.is_empty() else "-%d" % amount
	FX.spawn_popup(global_position + Vector3(randf_range(-0.6, 0.6), 3.9, 0.0), txt, is_crit or amount >= 15, Palette.PARRY_GOLD if is_crit else Palette.UI_TEXT)

	if hp <= 0:
		_begin_defeat()
	elif not _phase2_triggered and float(hp) <= float(max_hp) * Tuning.MAODIE_PHASE2_HP_RATIO:
		_start_phase2_transition()


func _begin_defeat() -> void:
	if _defeated_flag:
		return
	_defeated_flag = true
	_stop_big()
	_clear_warnings()
	_clear_flame_cone()
	_state = State.DEFEATED
	_state_timer = 0.0
	_state_dur = 0.85
	_visual_y_offset = 0.0
	_set_sticker("stress")
	collision_layer = 0

	SFX.play("maodie_hiss", 0.5, 1.35)
	FX.trigger_hitstop(0.11)
	FX.trigger_slowmo(0.65)
	FX.add_trauma(0.85)
	MaodieAttacks.spawn_boss_ring(global_position, 6.5, MaodieAttacks.LION_GOLD, 0.45)
	if is_instance_valid(_lion):
		_lion.trigger_dissipate()

	if not _defeat_reward_given:
		_defeat_reward_given = true
		RunState.maodie_defeated = true
		RunState.add_cash(Tuning.MAODIE_DEFEAT_LOSS)
		var card_hint: String = ""
		if RunState.build != null:
			var card_rec: Dictionary = RunState.build.grant_guaranteed_card(ArcanaDefs.RARITY_EPIC)
			card_hint = "  %s[%s]!" % [String(card_rec.get("name", "")), String(card_rec.get("rarity_full_name", "紫卡"))]
		FX.spawn_popup(
			global_position + Vector3(0.0, 3.6, 0.0),
			"耄耋服气了! 损失+%s%s" % [RunState.format_money(Tuning.MAODIE_DEFEAT_LOSS), card_hint],
			true,
			Palette.COIN
		)
		for i: int in range(36):
			var ang: float = TAU * float(i) / 36.0 + randf_range(-0.12, 0.12)
			var spd: float = randf_range(2.8, 7.2)
			FX.spawn_debris(
				global_position + Vector3(0.0, 1.3, 0.0),
				Debris3D.Kind.GOLD_COIN,
				Vector3(0.24, 0.05, 0.24),
				Palette.COIN,
				Vector3(cos(ang) * spd, randf_range(4.5, 8.2), sin(ang) * spd),
				Vector3(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0), randf_range(-10.0, 10.0))
			)


# ===================== 每帧更新 =====================
func _physics_process(delta: float) -> void:
	if Time.get_ticks_msec() < int(get_meta("sage_slow_until", 0)):
		delta *= Tuning.TEXTBOOK_GIFT_TIME_MULT
	if RunState.run_ended:
		return
	_t += delta
	_state_timer += delta
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
	if _hit_shake_timer > 0.0:
		_hit_shake_timer = maxf(0.0, _hit_shake_timer - delta)

	match _state:
		State.AMBUSH_POUNCE:
			var p: float = clampf(_state_timer / maxf(_state_dur, 0.01), 0.0, 1.0)
			global_position = _ambush_start_pos.lerp(_ambush_target_pos, 1.0 - pow(1.0 - p, 2.5))
			_visual_y_offset = sin(p * PI) * 1.4
			var fi_a: int = 0 if p < 0.55 else 1
			_set_anim_texture(ANIM_SWIPE[fi_a], "swipe_%d" % fi_a, SWIPE_BOTTOM_PAD[fi_a])
			if p >= 1.0:
				_visual_y_offset = 0.0
				_begin_ambush_claw_anim()

		State.AMBUSH_CLAW:
			var p: float = clampf(_state_timer / maxf(_state_dur, 0.01), 0.0, 1.0)
			var fi_c: int = clampi(1 + int(floorf(_state_timer * Tuning.MAODIE_ANIM_FPS)), 1, 5)
			_set_anim_texture(ANIM_SWIPE[fi_c], "swipe_%d" % fi_c, SWIPE_BOTTOM_PAD[fi_c])
			if fi_c >= 2 and not _ambush_claw_fired:
				_execute_ambush_claw_hit()
			if p >= 1.0:
				_enter_idle_chase(0.75)

		State.BIG:
			_step_big(delta)

		State.IDLE_CHASE:
			if is_instance_valid(_player):
				var to_p := Vector3(_player.global_position.x - global_position.x, 0.0, _player.global_position.z - global_position.z)
				var d: float = to_p.length()
				if d > 3.6:
					var dir: Vector3 = (to_p / d + (to_p / d).cross(Vector3.UP) * _prowl * 0.35).normalized() # 不走直线，绕着逼过来
					var spd: float = Tuning.MAODIE_MOVE_SPEED * _speed_mult()
					global_position = _clamp_to_bounds(global_position + dir * spd * delta)
					_visual_y_offset = absf(sin(_t * 10.0)) * 0.24
				else: # 到跟前也不站住：压低身子绕着主角走，隔一下窜一步
					var fwd: Vector3 = to_p / maxf(d, 0.05)
					var beat: float = fposmod(_t, 0.62) / 0.62
					var dart: float = 1.9 if beat > 0.62 else 0.35
					var to: Vector3 = global_position + (fwd.cross(Vector3.UP) * _prowl - fwd * clampf(3.0 - d, 0.0, 0.6)) * Tuning.MAODIE_MOVE_SPEED * 0.62 * dart * _speed_mult() * delta
					var held: Vector3 = _clamp_to_bounds(to)
					if held.distance_to(to) > 0.01:
						_prowl = -_prowl
					global_position = held
					_visual_y_offset = 0.34 * sin(clampf((beat - 0.62) / 0.38, 0.0, 1.0) * PI)
					_visual_scale_mult = Vector3(1.10, 0.90, 1.0) if beat < 0.62 else Vector3(0.95, 1.07, 1.0)
			if _state_timer >= _state_dur:
				_visual_scale_mult = Vector3.ONE
				_choose_next_attack()

		State.HISS_WINDUP:
			var p: float = clampf(_state_timer / maxf(_state_dur, 0.01), 0.0, 1.0)
			_visual_scale_mult = Vector3(1.0 + 0.14 * p, 1.0 - 0.10 * p, 1.0)
			if p >= 1.0:
				_visual_scale_mult = Vector3(1.20, 1.12, 1.0)
				_fire_hiss_wave()

		State.HISS_RECOVER:
			_visual_scale_mult = _visual_scale_mult.lerp(Vector3.ONE, clampf(delta * 10.0, 0.0, 1.0))
			if _state_timer >= _state_dur:
				_enter_idle_chase()

		State.CHARGE_WINDUP:
			var p: float = clampf(_state_timer / maxf(_state_dur, 0.01), 0.0, 1.0)
			_visual_scale_mult = Vector3(1.0 + 0.14 * p, 1.0 - 0.14 * p, 1.0)
			if p >= 1.0:
				_visual_scale_mult = Vector3(1.12, 0.92, 1.0)
				_begin_charge_dash()

		State.CHARGE_DASH:
			_step_charge_dash(delta)

		State.CHARGE_RECOVER:
			_visual_scale_mult = _visual_scale_mult.lerp(Vector3.ONE, clampf(delta * 10.0, 0.0, 1.0))
			if _state_timer >= _state_dur:
				_enter_idle_chase()

		State.CLAW_APPROACH:
			var d: float = _dist_to_player()
			if d > 2.3 and is_instance_valid(_player):
				var spd: float = Tuning.MAODIE_CLAW_APPROACH_SPEED * _speed_mult()
				global_position = _clamp_to_bounds(global_position + _dir_to_player() * spd * delta)
				_visual_y_offset = absf(sin(_t * 16.0)) * 0.28
			if is_instance_valid(_active_warning):
				_active_warning.position = Vector3(global_position.x, global_position.y + 0.07, global_position.z)
			if d <= 2.5 or _state_timer >= _state_dur:
				_visual_y_offset = 0.0
				_begin_claw_loop()

		State.CLAW_SWING:
			_step_claw_loop(delta)

		State.CLAW_RECOVER:
			_visual_scale_mult = _visual_scale_mult.lerp(Vector3.ONE, clampf(delta * 10.0, 0.0, 1.0))
			if _state_timer >= _state_dur:
				_enter_idle_chase()

		State.KUNGFU_APPROACH:
			var d: float = _dist_to_player()
			if d > 2.4 and is_instance_valid(_player):
				var spd: float = Tuning.MAODIE_CLAW_APPROACH_SPEED * 0.92 * _speed_mult()
				global_position = _clamp_to_bounds(global_position + _dir_to_player() * spd * delta)
				_visual_y_offset = absf(sin(_t * 14.0)) * 0.22
			if is_instance_valid(_active_warning):
				_active_warning.position = Vector3(global_position.x, global_position.y + 0.07, global_position.z)
			if d <= 2.6 and _state_timer >= _scaled_dur(0.28):
				_visual_y_offset = 0.0
				_begin_kungfu_sequence()
			elif _state_timer >= _state_dur:
				_visual_y_offset = 0.0
				_begin_kungfu_sequence()

		State.KUNGFU_COMBO:
			_step_kungfu_sequence(delta)

		State.KUNGFU_RECOVER:
			_visual_scale_mult = _visual_scale_mult.lerp(Vector3.ONE, clampf(delta * 10.0, 0.0, 1.0))
			if _state_timer >= _state_dur:
				_enter_idle_chase()

		State.FUR_WINDUP:
			var p: float = clampf(_state_timer / maxf(_state_dur, 0.01), 0.0, 1.0)
			var puff: float = 1.0 + 0.24 * p
			_visual_scale_mult = Vector3(puff, puff, 1.0)
			if p >= 1.0:
				_visual_scale_mult = Vector3(1.30, 1.30, 1.0)
				_fire_fur_burst()

		State.FUR_RECOVER:
			_visual_scale_mult = _visual_scale_mult.lerp(Vector3.ONE, clampf(delta * 8.0, 0.0, 1.0))
			if _state_timer >= _state_dur:
				_enter_idle_chase()

		State.FLAME_WINDUP:
			var p: float = clampf(_state_timer / maxf(_state_dur, 0.01), 0.0, 1.0)
			var fi_fw: int = 0 if p < 0.55 else 1
			_set_anim_texture(ANIM_FIRE[fi_fw], "fire_%d" % fi_fw, 0.0)
			_visual_scale_mult = Vector3(1.0 + 0.12 * p, 1.0 - 0.08 * p, 1.0)
			if p >= 1.0:
				_visual_scale_mult = Vector3(1.10, 1.08, 1.0)
				_begin_flame_spray()

		State.FLAME_SPRAY:
			_step_flame_spray(delta)

		State.FLAME_RECOVER:
			_visual_scale_mult = _visual_scale_mult.lerp(Vector3.ONE, clampf(delta * 10.0, 0.0, 1.0))
			if _state_timer >= _state_dur:
				_enter_idle_chase()

		State.PHASE2_TRANSITION:
			var p: float = clampf(_state_timer / maxf(_state_dur, 0.01), 0.0, 1.0)
			_visual_scale_mult = Vector3(1.0 - 0.10 * sin(p * PI), 1.0 + 0.26 * sin(p * PI), 1.0)
			if p >= 1.0:
				_enter_idle_chase(0.45)

		State.LION_POUNCE_WAIT:
			if _state_timer >= _state_dur:
				_enter_idle_chase()

		State.DUAL_ROAR_WINDUP:
			var p: float = clampf(_state_timer / maxf(_state_dur, 0.01), 0.0, 1.0)
			_visual_scale_mult = Vector3(1.0 + 0.15 * p, 1.0 + 0.12 * p, 1.0)
			if p >= 1.0:
				_clear_warnings()
				_spawn_roar_ring(false)
				_state = State.DUAL_ROAR_SECOND
				_state_timer = 0.0
				_state_dur = _scaled_dur(Tuning.MAODIE_DUAL_ROAR_GAP_SEC)

		State.DUAL_ROAR_SECOND:
			if _state_timer >= _state_dur:
				_spawn_roar_ring(true)
				_state = State.DUAL_ROAR_RECOVER
				_state_timer = 0.0
				_state_dur = _scaled_dur(0.55)

		State.DUAL_ROAR_RECOVER:
			_visual_scale_mult = _visual_scale_mult.lerp(Vector3.ONE, clampf(delta * 8.0, 0.0, 1.0))
			if _state_timer >= _state_dur:
				_enter_idle_chase()

		State.METEOR_JUMP:
			var p: float = clampf(_state_timer / maxf(_state_dur, 0.01), 0.0, 1.0)
			if p < 0.55 and is_instance_valid(_player):
				var desired: Vector3 = _clamp_to_bounds(_player.global_position)
				_meteor_target = _meteor_target.lerp(desired, clampf(delta * 4.5, 0.0, 1.0))
				if is_instance_valid(_active_warning):
					_active_warning.position = Vector3(_meteor_target.x, _meteor_target.y + 0.06, _meteor_target.z)
			else:
				_meteor_locked = true

			# 圆头陨落起跳/空中帧：leap_0..2 起跳 -> leap_3 腾空 -> leap_4 下扑
			var lf: int = 0
			if p < 0.24:
				lf = clampi(int(floorf((p / 0.24) * 3.0)), 0, 2)
			elif p < 0.72:
				lf = 3
			else:
				lf = 4
			_set_anim_texture(ANIM_LEAP[lf], "leap_%d" % lf, LEAP_BOTTOM_PAD[lf])

			if p < 0.72:
				var up_p: float = p / 0.72
				global_position = _meteor_start.lerp(_meteor_target, up_p)
				_visual_y_offset = sin(up_p * PI * 0.5) * 11.5
			else:
				var fall_p: float = (p - 0.72) / 0.28
				global_position = _meteor_target
				_visual_y_offset = lerpf(11.5, 0.0, fall_p * fall_p)
			if p >= 1.0:
				_execute_meteor_slam()

		State.METEOR_SLAM:
			var p: float = clampf(_state_timer / maxf(_state_dur, 0.01), 0.0, 1.0)
			_visual_scale_mult = Vector3(lerpf(1.38, 1.0, p), lerpf(0.62, 1.0, p), 1.0)
			if p >= 1.0:
				_enter_idle_chase()

		State.DEFEATED:
			var p: float = clampf(_state_timer / maxf(_state_dur, 0.01), 0.0, 1.0)
			if p < 0.42:
				_visual_scale_mult = Vector3.ONE
			else:
				_set_sticker("wow") # 认输缩回时复用 mascot_wow.png
				var shrink_p: float = (p - 0.42) / 0.58
				var sc: float = lerpf(1.0, 0.22, shrink_p)
				_visual_scale_mult = Vector3(sc, sc, sc)
				_visual_y_offset = sin(shrink_p * PI) * 1.2
			if p >= 1.0 and not _defeat_emitted:
				_defeat_emitted = true
				defeated.emit(global_position)
				queue_free()
				return

	# 周期性脚底着地小烟尘粒子（让大立牌踏在地面更有分量感）
	if _state != State.METEOR_JUMP and not _defeated_flag and _visual_y_offset < 0.5:
		_ambient_dust_timer -= delta
		if _ambient_dust_timer <= 0.0:
			_ambient_dust_timer = 0.32 if _state == State.IDLE_CHASE else 0.45
			var off := Vector3(randf_range(-1.35, 1.35), 0.08, randf_range(-0.15, 0.38))
			FX.spawn_dust(global_position + off, Vector3.UP, 3, Palette.RUBBLE_DUST, Vector3(0.7, 0.18, 0.45))

	_sync_sprite_visuals()


func _sync_sprite_visuals() -> void:
	if _sprite == null:
		return
	var jitter := Vector3.ZERO
	if _hit_shake_timer > 0.0 or _state == State.FUR_WINDUP or _state == State.PHASE2_TRANSITION or _state == State.CHARGE_WINDUP or _state == State.FLAME_WINDUP:
		var amp: float = 0.20 if (_state == State.PHASE2_TRANSITION or _state == State.FUR_WINDUP) else 0.14
		jitter = Vector3(sin(_t * 78.0) * amp, cos(_t * 88.0) * amp * 0.5, 0.0)

	_sprite.scale = _visual_scale_mult
	var scaled_h: float = Tuning.MAODIE_VISUAL_HEIGHT * _visual_scale_mult.y
	# 按每帧底部透明留白比例下移补偿，确保动作帧与立牌贴纸底边严丝合缝贴地！
	var pad_comp: float = _cur_bottom_pad_ratio * scaled_h
	_sprite.position = Vector3(jitter.x, maxf(0.25, scaled_h * 0.5 - pad_comp) + _visual_y_offset + jitter.y, 0.0)

	if _defeated_flag:
		var calm_p: float = clampf(_state_timer / maxf(_state_dur, 0.01), 0.0, 1.0)
		_sprite.modulate = Color(1.0, 0.65, 0.62).lerp(Color.WHITE, calm_p)
	elif _flash_timer > 0.0:
		_sprite.modulate = Color(1.6, 1.5, 1.5, 1.0)
	elif _state == State.FLAME_SPRAY or _state == State.FLAME_WINDUP:
		var pulse_f: float = 0.5 + 0.5 * sin(_t * 24.0)
		_sprite.modulate = Color(1.0, lerpf(0.72, 0.90, pulse_f), lerpf(0.54, 0.72, pulse_f), 1.0)
	elif _state == State.FUR_WINDUP or _state == State.PHASE2_TRANSITION or _state == State.CHARGE_WINDUP:
		var pulse: float = 0.5 + 0.5 * sin(_t * 28.0)
		_sprite.modulate = Color(1.0, lerpf(0.45, 0.72, pulse), lerpf(0.42, 0.68, pulse), 1.0)
	elif phase >= 2:
		_sprite.modulate = Color(1.0, 0.80, 0.76, 1.0)
	else:
		_sprite.modulate = Color(1.0, 0.90, 0.88, 1.0)

	var grounded_vis: bool = (_state != State.METEOR_JUMP) and (not _defeated_flag)
	var sh_sc: float = clampf(1.0 - _visual_y_offset * 0.06, 0.45, 1.25)
	if _ground_shadow != null:
		_ground_shadow.visible = (_state != State.METEOR_JUMP)
		_ground_shadow.scale = Vector3(sh_sc * _visual_scale_mult.x, 1.0, sh_sc)
	if _ground_shadow_outer != null:
		_ground_shadow_outer.visible = (_state != State.METEOR_JUMP)
		_ground_shadow_outer.scale = Vector3(sh_sc * _visual_scale_mult.x, 1.0, sh_sc)
	if _base_dust_root != null:
		_base_dust_root.visible = grounded_vis and _visual_y_offset < 0.75
		if _base_dust_root.visible:
			for i: int in range(_base_dust_puffs.size()):
				var pf: MeshInstance3D = _base_dust_puffs[i]
				if not is_instance_valid(pf):
					continue
				var w: float = 0.88 + 0.16 * sin(_t * 3.6 + float(i) * 1.35)
				pf.scale = Vector3(w * _visual_scale_mult.x, 0.86 + 0.18 * cos(_t * 4.2 + float(i) * 1.1), 1.0)
