class_name PoliceMech
extends CharacterBody3D

# 警用机甲 Boss ·「警用机甲 · 铁壁」（通缉 Lv.15 警方最终防线，全剧仅登场一次）
# - 3D 模型：res://police/mech/mech.glb（5.45m 高，正面 +Z），全不透明材质外扩黑色背面描边，Mat_Glass 不描边
# - 驾驶舱 2D 纸片 emoji 巡警驾驶员（Pilot_Anchor 下），透过玻璃清楚可见，表情随状态实时切换
# - 独立红蓝警灯（Siren_Red / Siren_Blue 独立材质实例，不影响导弹头），狂暴时快闪
# - 装甲系统：完好时免疫普通近战（弹开+火星），吃炸弹/车爆/弹反导弹/开车撞；击破后 4 块外甲飞出，12 秒后重新装回
# - 五大招式（全地面精准预警 + 三段式前摇/出手/硬直）：跳跃砸地 / 火箭冲拳 / 机枪扫射 / 肩部导弹齐射 / 大喇叭喊话

signal battle_started(max_hp_val: int)
signal hp_changed(cur_hp: int, max_hp_val: int)
signal enraged()
signal armor_broken_event()
signal armor_restored_event()
signal move_phase_changed(move_id: String, phase: String)
signal hurt_triggered()
signal defeated(mech: PoliceMech, death_pos: Vector3)

const MECH_GLB_PATH: String = "res://police/mech/mech.glb"
const ProjectileScript = preload("res://police/projectile.gd")

const _OUTLINE_SHADER_CODE: String = """
shader_type spatial;
render_mode cull_front, unshaded, depth_draw_opaque;
uniform float outline_width = 0.032;
uniform vec4 outline_color : source_color = vec4(0.05, 0.05, 0.07, 1.0);
void vertex() {
	VERTEX += normalize(NORMAL) * outline_width;
}
void fragment() {
	ALBEDO = outline_color.rgb;
}
"""

enum State {
	CARRIED,
	STUNNED,
	CHASE,
	HURT,
	ATTACK_WINDUP,
	ATTACK_ACTIVE,
	ATTACK_RECOVERY,
	DEFEATED_KNEEL,
	DESTROYED,
}

const ALL_MOVES: Array[String] = [
	"jump_slam",
	"rocket_punch",
	"gatling_sweep",
	"missile_barrage",
	"megaphone",
]


# === 地面预警图形（预警范围严格等于实际判定范围） ===

class MechCircleWarning extends DangerZone:
	func setup_warning(p_radius: float, p_duration: float, p_color: Color = Color(1.0, 0.16, 0.14)) -> void:
		make(Shape.DISC, {"radius": maxf(p_radius, 0.4)}, maxf(p_duration, 0.15), p_color)


class MechLineWarning extends DangerZone:
	func setup_warning(p_width: float, p_length: float, p_duration: float) -> void:
		make(Shape.RECT, {"width": maxf(p_width, 0.6), "length": maxf(p_length, 1.0)}, maxf(p_duration, 0.15), Palette.TANK_WARNING_RED)


class MechSectorWarning extends DangerZone:
	func setup_warning(p_range: float, p_half_deg: float, p_duration: float, p_color: Color = Color(1.0, 0.24, 0.12)) -> void:
		make(Shape.CONE, {"radius": p_range, "half_angle": deg_to_rad(clampf(p_half_deg, 5.0, 175.0))}, maxf(p_duration, 0.15), p_color)

	static func _build_sector_mesh(r: float, half_rad: float, segs: int) -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i: int in range(segs):
			var a0: float = lerpf(-half_rad, half_rad, float(i) / float(segs))
			var a1: float = lerpf(-half_rad, half_rad, float(i + 1) / float(segs))
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3.ZERO)
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(sin(a0) * r, 0.0, cos(a0) * r))
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(sin(a1) * r, 0.0, cos(a1) * r))
		return st.commit()

	static func _build_sector_rim_mesh(r: float, half_rad: float, segs: int, thick: float) -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var r_in: float = maxf(0.1, r - thick)
		for i: int in range(segs):
			var a0: float = lerpf(-half_rad, half_rad, float(i) / float(segs))
			var a1: float = lerpf(-half_rad, half_rad, float(i + 1) / float(segs))
			var p0 := Vector3(sin(a0) * r_in, 0.0, cos(a0) * r_in)
			var p1 := Vector3(sin(a0) * r, 0.0, cos(a0) * r)
			var p2 := Vector3(sin(a1) * r, 0.0, cos(a1) * r)
			var p3 := Vector3(sin(a1) * r_in, 0.0, cos(a1) * r_in)
			st.set_normal(Vector3.UP); st.add_vertex(p0)
			st.set_normal(Vector3.UP); st.add_vertex(p1)
			st.set_normal(Vector3.UP); st.add_vertex(p2)
			st.set_normal(Vector3.UP); st.add_vertex(p0)
			st.set_normal(Vector3.UP); st.add_vertex(p2)
			st.set_normal(Vector3.UP); st.add_vertex(p3)
		# 左右两条射线边
		for sgn: float in [-1.0, 1.0]:
			var ang: float = sgn * half_rad
			var d := Vector3(sin(ang), 0.0, cos(ang))
			var n := Vector3(d.z, 0.0, -d.x) * (thick * 0.5)
			var a := -n
			var b := n
			var c := d * r + n
			var e := d * r - n
			st.set_normal(Vector3.UP); st.add_vertex(a)
			st.set_normal(Vector3.UP); st.add_vertex(b)
			st.set_normal(Vector3.UP); st.add_vertex(c)
			st.set_normal(Vector3.UP); st.add_vertex(a)
			st.set_normal(Vector3.UP); st.add_vertex(c)
			st.set_normal(Vector3.UP); st.add_vertex(e)
		return st.commit()


# === 核心数值与状态 ===

var max_hp: int = 600
var hp: int = 600
var max_armor: int = 150
var armor: int = 150

var state: int = State.CARRIED
var current_move: String = ""
var is_enraged: bool = false

var _player: Node3D = null
var _world: Node = null
var _bounds: Rect2 = Rect2(-98.0, -68.0, 196.0, 136.0)
var _built: bool = false
var _battle_started_emitted: bool = false

var _facing_yaw: float = 0.0
var _state_timer: float = 0.0
var _attack_cd: float = 1.6
var _move_deck_idx: int = 0
var _move_counts: Dictionary = {
	"jump_slam": 0,
	"rocket_punch": 0,
	"gatling_sweep": 0,
	"missile_barrage": 0,
	"megaphone": 0,
}
var armor_break_count: int = 0

var _armor_broken: bool = false
var _armor_restore_timer: float = 0.0
var _deflect_popup_cd: float = 0.0
var _vehicle_ram_cd: float = 0.0
var _flash_timer: float = 0.0
var _siren_phase: float = 0.0
var _walk_phase: float = 0.0
var _idle_phase: float = 0.0
var _blocked_timer: float = 0.0
var _hop_active: bool = false
var _hop_timer: float = 0.0
var _hop_start: Vector3 = Vector3.ZERO
var _hop_target: Vector3 = Vector3.ZERO

# 招式运行时数据
var _active_warning: Node3D = null
var _jump_start_pos: Vector3 = Vector3.ZERO
var _jump_target_pos: Vector3 = Vector3.ZERO
var _jump_elapsed: float = 0.0

var _punch_dir: Vector3 = Vector3.FORWARD
var _punch_detached: bool = false
var _punch_returning: bool = false
var _punch_hit_player: bool = false
var _punch_traveled: float = 0.0
var _punch_origin_world: Vector3 = Vector3.ZERO
var _punch_fx_timer: float = 0.0
var _punch_rest_parent: Node3D = null
var _punch_rest_transform: Transform3D = Transform3D.IDENTITY

var _gun_base_yaw: float = 0.0
var _gun_spin_speed: float = 0.0
var _gun_fire_timer: float = 0.0
var _gun_elapsed: float = 0.0
var _gun_duration: float = 2.0
var _gun_steam_timer: float = 0.0

var _missile_fired_this_move: bool = false

var _mega_dir: Vector3 = Vector3.FORWARD
var _mega_hit_applied: bool = false
var _mega_wave_timer: float = 0.0

var _defeat_smoke_timer: float = 0.0

# === 3D 模型零件与材质引用 ===

var _model_root: Node3D = null
var _mech_scene_root: Node3D = null
var _parts: Dictionary = {} # part_name -> Node3D
var _rest_pos: Dictionary = {} # part_name -> Vector3
var _rest_rot: Dictionary = {} # part_name -> Vector3

var _outline_mat: ShaderMaterial = null
var _siren_red_mat: StandardMaterial3D = null
var _siren_blue_mat: StandardMaterial3D = null
var _fist_mats: Array[StandardMaterial3D] = []
var _body_mats: Array[Dictionary] = [] # {"mat": StandardMaterial3D, "em_on": bool, "em_col": Color, "em_energy": float}

# 2D 纸片驾驶员（Pilot_Anchor 下）
var _pilot_billboard: Node3D = null
var _pilot_body: Sprite3D = null
var _pilot_face: Sprite3D = null
var _pilot_hat: Sprite3D = null
var _pilot_face_tex_cache: Dictionary = {}
var _pilot_current_face: String = ""

# 晕眩圈（钢索断摔落 / 眩晕）
var _dizzy_ring: Node3D = null

# 头顶 3D 血条 + 护甲条
var _hp_bar_root: Node3D = null
var _hp_bar_sprite: Sprite3D = null
var _hp_bar_img: Image = null
var _hp_bar_tex: ImageTexture = null
var _hp_label: Label3D = null


func setup(p_player: Node3D, p_world: Node, p_bounds: Rect2, start_pos: Vector3, start_carried: bool = true) -> void:
	_player = p_player
	_world = p_world
	_bounds = p_bounds
	max_hp = Tuning.MECH_MAX_HP
	hp = max_hp
	max_armor = Tuning.MECH_ARMOR_MAX
	armor = max_armor
	_armor_broken = false
	_armor_restore_timer = 0.0
	is_enraged = false
	state = State.CARRIED if start_carried else State.CHASE
	global_position = start_pos
	if is_instance_valid(_player):
		var to_p := Vector3(_player.global_position.x - start_pos.x, 0.0, _player.global_position.z - start_pos.z)
		if to_p.length_squared() > 0.01:
			_facing_yaw = atan2(to_p.x, to_p.z)
	if is_inside_tree() and not _built:
		_build_visuals()
	_sync_model_yaw()
	_refresh_hp_bar()


func _ready() -> void:
	add_to_group(&"police_mechs")
	collision_layer = 128
	collision_mask = 0
	if not _built:
		_build_visuals()
	_sync_model_yaw()
	_refresh_hp_bar()


func _exit_tree() -> void:
	_clear_active_warning()
	_reattach_fist_immediately()


func is_defeated() -> bool:
	return state == State.DEFEATED_KNEEL or state == State.DESTROYED


func has_armor() -> bool:
	return not _armor_broken and armor > 0


func is_carried() -> bool:
	return state == State.CARRIED


func is_stunned() -> bool:
	return state == State.STUNNED


func get_move_counts() -> Dictionary:
	return _move_counts.duplicate()


func get_hoist_anchor_world(idx: int) -> Vector3:
	# 3 根钢索在机甲头顶的挂点（左肩/右肩/顶背中心）
	var sc: float = Tuning.MECH_SCALE
	var local_pts: Array[Vector3] = [
		Vector3(1.18 * sc, 4.35 * sc, 0.05 * sc),
		Vector3(-1.18 * sc, 4.35 * sc, 0.05 * sc),
		Vector3(0.0, 4.75 * sc, -0.45 * sc),
	]
	var lp: Vector3 = local_pts[idx % local_pts.size()]
	if is_instance_valid(_model_root):
		return _model_root.to_global(lp / maxf(sc, 0.01))
	return global_position + lp


func set_carried_pose(tilt_deg: float = 0.0) -> void:
	state = State.CARRIED
	collision_layer = 0
	if is_instance_valid(_model_root):
		_model_root.rotation = Vector3(deg_to_rad(tilt_deg * 0.4), _facing_yaw, deg_to_rad(tilt_deg))
	_set_pilot_face("angry" if absf(tilt_deg) < 5.0 else "scream")


func on_drop_landed(was_cut: bool, land_pos: Vector3) -> void:
	var gy: float = FX.sample_ground_y(land_pos, Tuning.BLOCK_ROAD_Y)
	global_position = Vector3(
		clampf(land_pos.x, _bounds.position.x + 3.0, _bounds.end.x - 3.0),
		gy,
		clampf(land_pos.z, _bounds.position.y + 3.0, _bounds.end.y - 3.0)
	)
	collision_layer = 128
	if is_instance_valid(_model_root):
		_model_root.rotation = Vector3(0.0, _facing_yaw, 0.0)

	# 落地砸地特效与震屏
	SFX.play("stamp_slam", 3.0)
	FX.add_trauma(0.95)
	FX.spawn_dust(global_position, Vector3.UP, 34, Palette.WALL_BRICK_DUST, Vector3(2.8, 0.7, 2.8))
	FX.spawn_sparks(global_position + Vector3(0.0, 0.5, 0.0), Vector3.UP, 24, Palette.EXPLOSION_SHOCKWAVE)
	_spawn_shockwave_ring(global_position + Vector3(0.0, 0.08, 0.0), Tuning.MECH_DROP_SLAM_RADIUS, Palette.EXPLOSION_SHOCKWAVE)
	_scatter_nearby_building_dust(global_position, 11.0)

	if not _battle_started_emitted:
		_battle_started_emitted = true
		battle_started.emit(max_hp)
		hp_changed.emit(hp, max_hp)

	if was_cut:
		# 钢索被打断：歪着摔落，硬直 4 秒 + 头顶晕圈 + 驾驶员 dizzy
		state = State.STUNNED
		_state_timer = Tuning.MECH_DROP_CUT_STUN_SEC
		_set_pilot_face("dizzy")
		if _dizzy_ring != null:
			_dizzy_ring.visible = true
		SFX.play("metal_break", 1.5)
		FX.spawn_popup(global_position + Vector3(0.0, 4.8, 0.0), "钢索断了! 硬直 4 秒!", true, Palette.PARRY_GOLD)
	else:
		# 正常空投落地：落点震波推开并伤害范围内的玩家与警察
		_apply_slam_shockwave(global_position, Tuning.MECH_DROP_SLAM_RADIUS, Tuning.MECH_DROP_SLAM_DAMAGE, Tuning.MECH_DROP_SLAM_KNOCKBACK, "mech_drop")
		state = State.CHASE
		_attack_cd = 1.4
		_set_pilot_face("angry")
		FX.spawn_popup(global_position + Vector3(0.0, 4.8, 0.0), "警用机甲 · 铁壁 降临!", true, Palette.TANK_WARNING_RED)
	_refresh_hp_bar()


func is_telegraphing_near(world_pos: Vector3) -> bool:
	if state != State.ATTACK_WINDUP and state != State.ATTACK_ACTIVE:
		return false
	if current_move == "jump_slam":
		return Vector2(world_pos.x - _jump_target_pos.x, world_pos.z - _jump_target_pos.z).length() <= Tuning.MECH_JUMP_RADIUS + 0.6
	elif current_move == "rocket_punch":
		var seg_end: Vector3 = global_position + _punch_dir * Tuning.MECH_PUNCH_RANGE
		return _dist_pt_seg_xz(world_pos, global_position, seg_end) <= Tuning.MECH_PUNCH_WIDTH * 0.5 + 0.6
	elif current_move == "megaphone":
		var to_w := Vector3(world_pos.x - global_position.x, 0.0, world_pos.z - global_position.z)
		if to_w.length() <= Tuning.MECH_MEGA_RANGE and to_w.length_squared() > 0.01:
			return _mega_dir.angle_to(to_w.normalized()) <= deg_to_rad(Tuning.MECH_MEGA_HALF_ANGLE_DEG)
	return false


# === 受击与装甲逻辑 ===

func on_deflect_melee(hit_pos: Vector3, hit_dir: Vector3) -> void:
	if is_defeated() or state == State.CARRIED:
		return
	SFX.play("metal_hit", 0.8)
	FX.spawn_sparks(hit_pos, -hit_dir, 16, Palette.SPARK)
	FX.add_trauma(0.16)
	if _deflect_popup_cd <= 0.0:
		_deflect_popup_cd = 0.75
		FX.spawn_popup(hit_pos + Vector3(0.0, 0.9, 0.0), "装甲弹开!", false, Palette.METAL)


func take_heavy_damage(amount: int, source_label: String, hit_pos: Vector3, is_parry: bool = false) -> void:
	if is_defeated() or state == State.CARRIED or amount <= 0:
		return
	var actual_hp_dmg: int = amount
	if _armor_broken:
		actual_hp_dmg = int(roundf(float(amount) * 1.25))

	hp = maxi(0, hp - actual_hp_dmg)
	_flash_timer = 0.14
	_set_body_flash(true)

	SFX.play("metal_break", 1.0)
	FX.spawn_sparks(hit_pos + Vector3(0.0, 0.8, 0.0), Vector3.UP, 26, Palette.PARRY_GOLD if is_parry else Palette.EXPLOSION_CORE)
	FX.spawn_popup(
		global_position + Vector3(0.0, 5.2, 0.0),
		"%s -%d" % [source_label, actual_hp_dmg],
		true,
		Palette.PARRY_GOLD if is_parry else Palette.EXPLOSION_SHOCKWAVE
	)
	FX.add_trauma(0.48)

	# 削减外甲耐久（弹反导弹额外破甲）
	var broke_now: bool = false
	if not _armor_broken:
		var armor_dmg: int = int(roundf(float(amount) * (1.30 if is_parry else 1.0)))
		armor = maxi(0, armor - armor_dmg)
		if armor <= 0:
			broke_now = true
			_trigger_armor_break()

	hp_changed.emit(hp, max_hp)
	_refresh_hp_bar()

	if hp <= 0:
		_begin_defeat()
		return

	_check_enrage()

	if (is_parry or broke_now) and state != State.STUNNED:
		_enter_hurt_stagger(broke_now)


var cracks := ArmorCracks.new()


func take_melee_damage(amount: int, source_label: String, hit_pos: Vector3, hit_dir: Vector3, weapon := "", evolved := false) -> int:
	if is_defeated() or state == State.CARRIED or amount <= 0:
		return 0
	if has_armor():
		var chip := mini(armor, ArmorCracks.chip(amount))
		armor -= chip
		SFX.play("metal_hit")
		FX.spawn_sparks(hit_pos, -hit_dir, Tuning.ARMOR_CHIP_SPARKS, Palette.SPARK)
		FX.spawn_popup(hit_pos, "-%d" % chip, false, Palette.COIN)
		if cracks.strike(self, Tuning.ARMOR_MECH_HEIGHT, weapon, Tuning.ARMOR_MECH_STACKS) or armor <= 0:
			_trigger_armor_break()
			_enter_hurt_stagger(true)
		_refresh_hp_bar()
		return chip
	if not weapon.is_empty():
		amount = maxi(4, roundi(amount * (3.0 if evolved else ArmorCracks.break_mult())))
	amount = mini(hp, amount)
	hp = maxi(0, hp - amount)
	_flash_timer = 0.10
	_set_body_flash(true)
	SFX.play("metal_hit", 0.5, 0.85)
	FX.spawn_sparks(hit_pos, -hit_dir, 14, Palette.SPARK)
	FX.spawn_popup(global_position + Vector3(0.0, 4.9, 0.0), "%s -%d" % [source_label, amount], false, Palette.COIN)
	FX.add_trauma(0.22)
	hp_changed.emit(hp, max_hp)
	_refresh_hp_bar()
	if hp <= 0:
		_begin_defeat()
		return amount
	_check_enrage()
	return amount


func _trigger_armor_break() -> void:
	if _armor_broken:
		return
	_armor_broken = true
	armor = 0
	armor_break_count += 1
	_armor_restore_timer = Tuning.MECH_ARMOR_BROKEN_DURATION
	_set_pilot_face("scream")

	SFX.play("car_explode", 0.5)
	FX.trigger_hitstop(0.07)
	FX.add_trauma(0.75)
	cracks.shatter(global_position + Vector3.UP * Tuning.ARMOR_MECH_HEIGHT)

	# 4 块装甲零件变成物理刚体向四周炸飞
	var armor_dirs: Dictionary = {
		"Armor_Chest": Vector3(0.0, 0.55, 1.0),
		"Armor_Shoulder_L": Vector3(1.0, 0.72, 0.15),
		"Armor_Shoulder_R": Vector3(-1.0, 0.72, 0.15),
		"Armor_Back": Vector3(0.0, 0.60, -1.0),
	}
	for part_name: String in armor_dirs.keys():
		var nd: Node3D = _parts.get(part_name) as Node3D
		if not is_instance_valid(nd) or not (nd is MeshInstance3D):
			continue
		var mi: MeshInstance3D = nd as MeshInstance3D
		var w_pos: Vector3 = mi.global_position
		var local_dir: Vector3 = (armor_dirs[part_name] as Vector3).normalized()
		var world_dir: Vector3 = (_model_root.global_basis * local_dir).normalized() if is_instance_valid(_model_root) else local_dir
		mi.visible = false
		if mi.mesh != null:
			var aabb: AABB = mi.mesh.get_aabb()
			var mat_copy: Material = mi.get_active_material(0)
			FX.spawn_debris(
				w_pos,
				Debris3D.Kind.CUSTOM_MESH,
				aabb.size * Tuning.MECH_SCALE,
				Palette.TANK_HULL,
				world_dir * randf_range(6.5, 9.5) + Vector3(0.0, randf_range(4.0, 6.8), 0.0),
				Vector3(randf_range(-8.0, 8.0), randf_range(-8.0, 8.0), randf_range(-8.0, 8.0)),
				mi.mesh,
				mat_copy
			)
		FX.spawn_sparks(w_pos, world_dir, 14, Palette.EXPLOSION_CORE)

	armor_broken_event.emit()


func _restore_armor() -> void:
	if not _armor_broken or is_defeated():
		return
	_armor_broken = false
	armor = max_armor
	SFX.play("metal_hit", 1.2, 0.72)
	FX.spawn_popup(global_position + Vector3(0.0, 5.4, 0.0), "装甲重新合上!", true, Palette.METAL)

	for part_name: String in ["Armor_Chest", "Armor_Shoulder_L", "Armor_Shoulder_R", "Armor_Back"]:
		var nd: Node3D = _parts.get(part_name) as Node3D
		if not is_instance_valid(nd):
			continue
		nd.visible = true
		nd.scale = Vector3(0.12, 0.12, 0.12)
		var tw: Tween = create_tween()
		tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(nd, "scale", Vector3.ONE, 0.38)
		FX.spawn_sparks(nd.global_position, Vector3.UP, 8, Palette.SPARK)

	if state == State.CHASE:
		_set_pilot_face("angry")
	_refresh_hp_bar()
	armor_restored_event.emit()


func _enter_hurt_stagger(from_armor_break: bool) -> void:
	_clear_active_warning()
	_reattach_fist_immediately()
	_close_pod_lids_smooth()
	state = State.HURT
	_state_timer = Tuning.MECH_HURT_STAGGER_SEC
	_set_pilot_face("scream" if from_armor_break else "hurt")
	hurt_triggered.emit()


func _check_enrage() -> void:
	if is_enraged or is_defeated():
		return
	if float(hp) / float(maxi(max_hp, 1)) < Tuning.MECH_ENRAGE_HP_RATIO:
		is_enraged = true
		SFX.play("siren", 2.0, 1.25)
		FX.add_trauma(0.65)
		FX.spawn_popup(global_position + Vector3(0.0, 5.8, 0.0), "警用机甲狂暴! 警灯超频!", true, Palette.POLICE_ALERT_RED)
		enraged.emit()


func _begin_defeat() -> void:
	if is_defeated():
		return
	_clear_active_warning()
	_reattach_fist_immediately()
	state = State.DEFEATED_KNEEL
	_state_timer = Tuning.MECH_DEFEAT_DELAY
	_defeat_smoke_timer = 0.0
	collision_layer = 0
	if _dizzy_ring != null:
		_dizzy_ring.visible = false
	_set_pilot_face("spiral")
	_refresh_hp_bar()
	SFX.play("metal_break", 2.0, 0.65)
	FX.add_trauma(0.70)
	FX.spawn_popup(global_position + Vector3(0.0, 5.4, 0.0), "警用机甲失控冒烟!", true, Palette.EXPLOSION_FIRE)


func _finish_defeat_explosion() -> void:
	if state == State.DESTROYED:
		return
	state = State.DESTROYED
	var death_pos: Vector3 = global_position

	# 超大爆炸 + 慢镜头 + 大量金币与奖励
	var tree: SceneTree = get_tree()
	if tree != null:
		ExplosionSystem.detonate(tree, death_pos, 6.8, true, self, true, false)
	SFX.play("car_explode", 3.5)
	FX.trigger_hitstop(0.14)
	FX.trigger_slowmo(1.10)
	FX.add_trauma(1.0)

	# 焦黑残留 + 隐藏主体炸飞零件
	for part_name: String in ["Torso", "Arm_L_Upper", "Arm_R_Upper", "Pod_L", "Pod_R", "Megaphone"]:
		var nd: Node3D = _parts.get(part_name) as Node3D
		if is_instance_valid(nd) and nd is MeshInstance3D:
			var mi: MeshInstance3D = nd as MeshInstance3D
			if mi.mesh != null:
				FX.spawn_debris(
					mi.global_position,
					Debris3D.Kind.CUSTOM_MESH,
					mi.mesh.get_aabb().size * 0.65,
					Palette.SCORCH_MARK,
					Vector3(randf_range(-7.0, 7.0), randf_range(7.0, 12.0), randf_range(-7.0, 7.0)),
					Vector3(randf_range(-9.0, 9.0), randf_range(-9.0, 9.0), randf_range(-9.0, 9.0)),
					mi.mesh,
					mi.get_active_material(0)
				)
	if is_instance_valid(_model_root):
		_model_root.visible = false
	if is_instance_valid(_hp_bar_root):
		_hp_bar_root.visible = false

	RunState.record_police_kill("mech")
	Investigation.add_kill_progress("mech")
	RunState.add_cash(Tuning.MECH_DEFEAT_LOSS)
	var card_hint: String = ""
	if RunState.build != null:
		var card_rec: Dictionary = RunState.build.grant_guaranteed_card(ArcanaDefs.RARITY_LEGENDARY)
		card_hint = "  %s[%s]!" % [String(card_rec.get("name", "")), String(card_rec.get("rarity_full_name", "金卡"))]

	FX.spawn_popup(
		death_pos + Vector3(0.0, 3.4, 0.0),
		"警用机甲击毁! 损失+%s%s" % [RunState.format_money(Tuning.MECH_DEFEAT_LOSS), card_hint],
		true,
		Palette.COIN
	)

	for i: int in range(60):
		var ang: float = TAU * float(i) / 60.0 + randf_range(-0.1, 0.1)
		var spd: float = randf_range(3.2, 9.2)
		FX.spawn_debris(
			death_pos + Vector3(0.0, 1.6, 0.0),
			Debris3D.Kind.GOLD_COIN,
			Vector3(0.28, 0.06, 0.28),
			Palette.COIN,
			Vector3(cos(ang) * spd, randf_range(5.5, 10.5), sin(ang) * spd),
			Vector3(randf_range(-11.0, 11.0), randf_range(-11.0, 11.0), randf_range(-11.0, 11.0))
		)

	defeated.emit(self, death_pos)
	var cleanup_tw: Tween = create_tween()
	cleanup_tw.tween_interval(3.0)
	cleanup_tw.tween_callback(queue_free)


# === 构建 3D 模型、描边材质、2D 纸片驾驶员、头顶血条 ===

func _build_visuals() -> void:
	_built = true
	_parts.clear()
	_rest_pos.clear()
	_rest_rot.clear()
	_body_mats.clear()
	_fist_mats.clear()

	# 碰撞盒（第 8 层 128）
	var col := CollisionShape3D.new()
	var cap := CylinderShape3D.new()
	cap.radius = Tuning.MECH_BODY_RADIUS
	cap.height = 5.4 * Tuning.MECH_SCALE
	col.shape = cap
	col.position = Vector3(0.0, cap.height * 0.5, 0.0)
	add_child(col)

	_model_root = Node3D.new()
	_model_root.name = "MechModelRoot"
	_model_root.scale = Vector3.ONE * Tuning.MECH_SCALE
	add_child(_model_root)

	# 卡通背面外扩黑色描边 next_pass 着色器材质
	var sh := Shader.new()
	sh.code = _OUTLINE_SHADER_CODE
	_outline_mat = ShaderMaterial.new()
	_outline_mat.shader = sh
	_outline_mat.set_shader_parameter("outline_width", Tuning.MECH_OUTLINE_WIDTH)
	_outline_mat.set_shader_parameter("outline_color", Color(0.05, 0.05, 0.07, 1.0))

	# 实例化 mech.glb
	var ps: PackedScene = load(MECH_GLB_PATH) as PackedScene
	if ps != null:
		_mech_scene_root = ps.instantiate() as Node3D
		if _mech_scene_root != null:
			_mech_scene_root.name = "MechGLB"
			_model_root.add_child(_mech_scene_root)
			_index_parts_and_setup_materials(_mech_scene_root)
	else:
		push_error("[PoliceMech] 无法加载 3D 模型: %s" % MECH_GLB_PATH)

	# 在 Pilot_Anchor 下创建 2D 纸片 emoji 巡警驾驶员
	_build_pilot_sprite()

	# 晕眩环（钢索打断硬直用）
	_build_dizzy_ring()

	# 头顶悬浮 3D 血条与护甲条
	_build_hp_bar()


func _index_parts_and_setup_materials(node: Node) -> void:
	if node is Node3D:
		var n3: Node3D = node as Node3D
		_parts[node.name] = n3
		_rest_pos[node.name] = n3.position
		_rest_rot[node.name] = n3.rotation

	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			var sc: int = mi.mesh.get_surface_count()
			for si: int in range(sc):
				var orig_m: Material = mi.mesh.surface_get_material(si)
				if orig_m == null:
					continue
				var m_name: String = orig_m.resource_name
				var dup_m: Material = orig_m.duplicate()
				if dup_m is StandardMaterial3D:
					var sm: StandardMaterial3D = dup_m as StandardMaterial3D
					if m_name == "Mat_Glass" or node.name == "Cockpit_Glass":
						# 玻璃罩不加描边，高 render_priority 保证 2D 纸片驾驶员先画、玻璃半透明叠在外面
						sm.next_pass = null
						sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
						sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
						sm.render_priority = 8
						sm.albedo_color = Color(sm.albedo_color.r * 0.6 + 0.4, sm.albedo_color.g * 0.6 + 0.4, sm.albedo_color.b * 0.6 + 0.4, 0.16) # Claude：玻璃更淡更透，驾驶员看得清
					else:
						if Tuning.ENABLE_OUTLINE:
							sm.next_pass = _outline_mat
						if node.name == "Siren_Red" and m_name == "Mat_Siren_Red":
							sm.emission_enabled = true
							sm.emission = Palette.SIREN_RED
							sm.emission_energy_multiplier = 4.2
							_siren_red_mat = sm
						elif node.name == "Siren_Blue" and m_name == "Mat_Siren_Blue":
							sm.emission_enabled = true
							sm.emission = Palette.SIREN_BLUE
							sm.emission_energy_multiplier = 4.2
							_siren_blue_mat = sm
						else:
							if node.name == "Pod_L" or node.name == "Pod_R":
								# 导弹巢内部弹头不要跟着警灯乱闪，关闭多余强发光
								if m_name == "Mat_Siren_Red":
									sm.emission_enabled = false
							_body_mats.append({
								"mat": sm,
								"em_on": sm.emission_enabled,
								"em_col": sm.emission,
								"em_energy": sm.emission_energy_multiplier,
							})
							if node.name == "Fist_R":
								_fist_mats.append(sm)
				mi.set_surface_override_material(si, dup_m)

	for ch: Node in node.get_children():
		_index_parts_and_setup_materials(ch)


func _build_pilot_sprite() -> void:
	var anchor: Node3D = _parts.get("Pilot_Anchor") as Node3D
	if not is_instance_valid(anchor):
		anchor = _parts.get("Torso") as Node3D
	if not is_instance_valid(anchor):
		return

	_pilot_billboard = Node3D.new()
	_pilot_billboard.name = "PilotBillboard"
	# 略微抬高并稍向前，使 2D 纸片巡警的头脸正对风挡玻璃中央
	_pilot_billboard.position = Vector3(0.0, -0.12, 0.46) # Claude：往前贴近风挡、往下沉，俯视角下不被舱顶挡住
	anchor.add_child(_pilot_billboard)

	var pilot_h: float = 1.32
	var px_size: float = pilot_h / 158.0

	_pilot_body = Sprite3D.new()
	_pilot_body.name = "PilotBody"
	_pilot_body.texture = load("res://ui/kit/police/patrol/idle.png") as Texture2D
	_pilot_body.pixel_size = px_size
	_pilot_body.centered = true
	_pilot_body.shaded = false
	_pilot_body.double_sided = true
	_pilot_body.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_pilot_body.alpha_scissor_threshold = 0.5
	_pilot_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pilot_body.render_priority = 1
	# 脚底在 y = 244 / 256，中心在 128 -> 向上偏移 116px
	_pilot_body.position = Vector3(0.0, 116.0 * px_size, 0.0)
	_pilot_billboard.add_child(_pilot_body)

	# 头部圆心在 idle.png 的 (82.8, 121.8), 半径 29.0px
	var head_y_from_foot: float = (244.0 - 121.8) * px_size
	var face_px_size: float = (29.0 * 2.0 / 256.0) * px_size * 1.5 # Claude：emoji 大头更夸张

	_pilot_face = Sprite3D.new()
	_pilot_face.name = "PilotFace"
	_pilot_face.pixel_size = face_px_size
	_pilot_face.centered = true
	_pilot_face.shaded = false
	_pilot_face.double_sided = true
	_pilot_face.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_pilot_face.alpha_scissor_threshold = 0.5
	_pilot_face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pilot_face.render_priority = 2
	_pilot_face.position = Vector3(0.0, head_y_from_foot, 0.03)
	_pilot_billboard.add_child(_pilot_face)

	_pilot_hat = Sprite3D.new()
	_pilot_hat.name = "PilotHat"
	_pilot_hat.texture = load("res://ui/kit/police/patrol/hat.png") as Texture2D
	_pilot_hat.pixel_size = px_size
	_pilot_hat.centered = true
	_pilot_hat.shaded = false
	_pilot_hat.double_sided = true
	_pilot_hat.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_pilot_hat.alpha_scissor_threshold = 0.5
	_pilot_hat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pilot_hat.render_priority = 3
	_pilot_hat.position = Vector3(0.0, head_y_from_foot + 26.0 * px_size, 0.06)
	_pilot_billboard.add_child(_pilot_hat)

	_set_pilot_face("angry")


func _set_pilot_face(face_name: String) -> void:
	if _pilot_face == null or face_name == _pilot_current_face:
		return
	_pilot_current_face = face_name
	if not _pilot_face_tex_cache.has(face_name):
		var path: String = "res://ui/kit/police/emoji_ol/%s.png" % face_name
		var tex: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
		if tex == null:
			tex = load("res://ui/kit/police/emoji_ol/angry.png") as Texture2D
		_pilot_face_tex_cache[face_name] = tex
	_pilot_face.texture = _pilot_face_tex_cache[face_name] as Texture2D


func _build_dizzy_ring() -> void:
	_dizzy_ring = Node3D.new()
	_dizzy_ring.name = "DizzyRing"
	_dizzy_ring.position = Vector3(0.0, 5.55 * Tuning.MECH_SCALE, 0.0)
	_dizzy_ring.visible = false
	add_child(_dizzy_ring)

	var star_mat := StandardMaterial3D.new()
	star_mat.albedo_color = Palette.PARRY_GOLD
	star_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	star_mat.emission_enabled = true
	star_mat.emission = Palette.PARRY_GOLD
	star_mat.emission_energy_multiplier = 3.2

	var ring_mesh := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 1.05
	tor.outer_radius = 1.18
	ring_mesh.mesh = tor
	ring_mesh.material_override = star_mat
	_dizzy_ring.add_child(ring_mesh)

	var sph := SphereMesh.new()
	sph.radius = 0.22
	sph.height = 0.44
	for i: int in range(4):
		var a: float = TAU * float(i) / 4.0
		var st := MeshInstance3D.new()
		st.mesh = sph
		st.position = Vector3(cos(a) * 1.15, 0.08, sin(a) * 1.15)
		st.material_override = star_mat
		_dizzy_ring.add_child(st)


func _build_hp_bar() -> void:
	_hp_bar_root = Node3D.new()
	_hp_bar_root.name = "MechHPBar"
	_hp_bar_root.position = Vector3(0.0, 6.25 * Tuning.MECH_SCALE, 0.0)
	add_child(_hp_bar_root)

	_hp_bar_img = Image.create_empty(200, 28, false, Image.FORMAT_RGBA8)
	_hp_bar_tex = ImageTexture.create_from_image(_hp_bar_img)
	_hp_bar_sprite = Sprite3D.new()
	_hp_bar_sprite.texture = _hp_bar_tex
	_hp_bar_sprite.pixel_size = 0.017
	_hp_bar_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hp_bar_sprite.no_depth_test = true
	_hp_bar_sprite.shaded = false
	_hp_bar_sprite.render_priority = 24
	_hp_bar_root.add_child(_hp_bar_sprite)

	_hp_label = Label3D.new()
	_hp_label.position = Vector3(0.0, 0.42, 0.0)
	_hp_label.text = "警用机甲 · 铁壁"
	_hp_label.font = FX.get_ui_font()
	_hp_label.font_size = 38
	_hp_label.outline_size = 9
	_hp_label.pixel_size = 0.012
	_hp_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hp_label.no_depth_test = true
	_hp_label.shaded = false
	_hp_label.render_priority = 25
	_hp_label.outline_render_priority = 24
	_hp_label.modulate = Palette.UI_TEXT
	_hp_label.outline_modulate = Palette.OUTLINE
	_hp_bar_root.add_child(_hp_label)


func _refresh_hp_bar() -> void:
	if _hp_bar_root == null or _hp_bar_img == null or _hp_bar_tex == null:
		return
	if is_defeated() or state == State.CARRIED:
		_hp_bar_root.visible = false
		return
	_hp_bar_root.visible = true
	var hp_ratio: float = clampf(float(hp) / float(maxi(max_hp, 1)), 0.0, 1.0)
	var ar_ratio: float = 0.0 if _armor_broken else clampf(float(armor) / float(maxi(max_armor, 1)), 0.0, 1.0)

	_hp_bar_img.fill(Palette.OUTLINE)
	# 上半：HP 条
	_hp_bar_img.fill_rect(Rect2i(2, 2, 196, 14), Palette.HP_BAR_BG)
	var hp_w: int = int(roundf(196.0 * hp_ratio))
	if hp_w > 0:
		var fill_col: Color = Palette.POLICE_ALERT_RED if is_enraged else (Palette.INV_ACTIVE_FILL if hp_ratio <= 0.55 else Color(0.92, 0.24, 0.20))
		_hp_bar_img.fill_rect(Rect2i(2, 2, hp_w, 14), fill_col)
	# 下半：装甲条（碎裂期间显示恢复倒计时橙黄条）
	_hp_bar_img.fill_rect(Rect2i(2, 18, 196, 8), Color(0.12, 0.14, 0.18))
	if _armor_broken:
		var rec_p: float = 1.0 - clampf(_armor_restore_timer / maxf(Tuning.MECH_ARMOR_BROKEN_DURATION, 0.1), 0.0, 1.0)
		var rec_w: int = int(roundf(196.0 * rec_p))
		if rec_w > 0:
			_hp_bar_img.fill_rect(Rect2i(2, 18, rec_w, 8), Color(0.95, 0.62, 0.16))
	else:
		var ar_w: int = int(roundf(196.0 * ar_ratio))
		if ar_w > 0:
			_hp_bar_img.fill_rect(Rect2i(2, 18, ar_w, 8), Color(0.35, 0.78, 0.98))
	_hp_bar_tex.update(_hp_bar_img)

	if _hp_label != null:
		var tag: String = " [破甲]" if _armor_broken else (" [狂暴]" if is_enraged else "")
		_hp_label.text = "警用机甲 · 铁壁%s  %d/%d" % [tag, hp, max_hp]


func _set_body_flash(active: bool) -> void:
	for rec: Dictionary in _body_mats:
		var mat: StandardMaterial3D = rec["mat"] as StandardMaterial3D
		if mat == null:
			continue
		if active:
			mat.emission_enabled = true
			mat.emission = Palette.UI_TEXT
			mat.emission_energy_multiplier = 1.9
		else:
			mat.emission_enabled = bool(rec["em_on"])
			mat.emission = rec["em_col"] as Color
			mat.emission_energy_multiplier = float(rec["em_energy"])


func _set_fist_glow(intensity: float) -> void:
	for mat: StandardMaterial3D in _fist_mats:
		if intensity > 0.01:
			mat.emission_enabled = true
			mat.emission = Palette.EXPLOSION_FIRE
			mat.emission_energy_multiplier = intensity
		else:
			mat.emission_enabled = false


# === 每帧视觉更新（警灯、驾驶员朝向、部件动画） ===

func _process(delta: float) -> void:
	if state == State.DESTROYED:
		return

	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		if _flash_timer <= 0.0:
			_set_body_flash(false)

	# 顶部红蓝警灯独立交替闪烁（狂暴快闪）
	var siren_hz: float = 9.5 if is_enraged else 3.4
	_siren_phase += delta * siren_hz * TAU
	var red_on: bool = sin(_siren_phase) >= 0.0
	if _siren_red_mat != null:
		_siren_red_mat.emission_energy_multiplier = (5.2 if is_enraged else 4.0) if red_on else 0.15
	if _siren_blue_mat != null:
		_siren_blue_mat.emission_energy_multiplier = 0.15 if red_on else (5.2 if is_enraged else 4.0)

	# 2D 纸片驾驶员始终朝向相机（billboard Y）
	if is_instance_valid(_pilot_billboard) and is_inside_tree():
		var vp: Viewport = get_viewport()
		var cam: Camera3D = vp.get_camera_3d() if vp != null else null
		if cam != null:
			var cam_z: Vector3 = cam.global_basis.z
			var yaw_c: float = atan2(cam_z.x, cam_z.z)
			_pilot_billboard.global_rotation = Vector3(0.0, yaw_c, 0.0)

	# 晕眩圈旋转
	if _dizzy_ring != null and _dizzy_ring.visible:
		_dizzy_ring.rotation.y += delta * 5.2

	# 部件姿态动画更新
	_update_part_animations(delta)


func _physics_process(delta: float) -> void:
	if state == State.DESTROYED or RunState.run_ended:
		return

	if _deflect_popup_cd > 0.0:
		_deflect_popup_cd = maxf(0.0, _deflect_popup_cd - delta)
	if _vehicle_ram_cd > 0.0:
		_vehicle_ram_cd = maxf(0.0, _vehicle_ram_cd - delta)

	if not is_defeated():
		cracks.tick(delta, self, Tuning.ARMOR_MECH_HEIGHT, _armor_broken)
	# 装甲碎裂 12 秒倒计时
	if _armor_broken and not is_defeated() and state != State.CARRIED:
		_armor_restore_timer -= delta
		_refresh_hp_bar()
		if _armor_restore_timer <= 0.0:
			_restore_armor()

	# 被击败跪地冒黑烟 -> 2 秒后超大爆炸
	if state == State.DEFEATED_KNEEL:
		_state_timer -= delta
		_defeat_smoke_timer -= delta
		if _defeat_smoke_timer <= 0.0:
			_defeat_smoke_timer = 0.14
			var sp_pos: Vector3 = global_position + Vector3(randf_range(-1.1, 1.1), randf_range(1.6, 3.8), randf_range(-1.1, 1.1))
			FX.spawn_smoke(sp_pos, 6)
			FX.spawn_sparks(sp_pos, Vector3.UP, 8, Palette.EXPLOSION_FIRE)
		if _state_timer <= 0.0:
			_finish_defeat_explosion()
		return

	if state == State.CARRIED:
		return

	# 检查玩家是否正开车高速撞向机甲（不改 player_vehicle.gd，直接调用已有接口）
	_check_player_vehicle_ram()

	# 硬直 / 晕眩
	if state == State.STUNNED:
		_state_timer -= delta
		if _state_timer <= 0.0:
			if _dizzy_ring != null:
				_dizzy_ring.visible = false
			state = State.CHASE
			_attack_cd = 1.0
			_set_pilot_face("scream" if _armor_broken else "angry")
		return

	if state == State.HURT:
		_state_timer -= delta
		if _state_timer <= 0.0:
			state = State.CHASE
			_attack_cd = minf(_attack_cd, 0.85)
			_set_pilot_face("scream" if _armor_broken else "angry")
		return

	if not is_instance_valid(_player):
		return

	# 招式状态机
	if state == State.ATTACK_WINDUP or state == State.ATTACK_ACTIVE or state == State.ATTACK_RECOVERY:
		_step_current_move(delta)
		return

	# 追击玩家 + 倒计时出招
	_step_chase_and_select_move(delta)


func _check_player_vehicle_ram() -> void:
	if _vehicle_ram_cd > 0.0 or not is_instance_valid(_player):
		return
	if not (_player.has_method("is_driving") and bool(_player.call("is_driving"))):
		return
	var car_v: Variant = _player.call("get_driven_vehicle") if _player.has_method("get_driven_vehicle") else null
	var vc_v: Variant = _player.call("get_vehicle_controller") if _player.has_method("get_vehicle_controller") else null
	if not is_instance_valid(car_v) or not (car_v is Node3D) or not is_instance_valid(vc_v):
		return
	var car3d: Node3D = car_v as Node3D
	var spd: float = absf(float(vc_v.call("get_current_speed")))
	if spd < Tuning.DRIVE_POLICE_MIN_SPEED:
		return
	var surf: Vector3 = car3d.call("get_closest_point_to", global_position) as Vector3 if car3d.has_method("get_closest_point_to") else car3d.global_position
	var d_xz: float = Vector2(surf.x - global_position.x, surf.z - global_position.z).length()
	if d_xz <= Tuning.MECH_BODY_RADIUS + 0.85:
		_vehicle_ram_cd = 0.65
		var t: float = clampf((spd - Tuning.DRIVE_POLICE_MIN_SPEED) / maxf(Tuning.DRIVE_MAX_SPEED - Tuning.DRIVE_POLICE_MIN_SPEED, 1.0), 0.0, 1.0)
		var dmg: int = int(roundf(lerpf(float(Tuning.MECH_VEHICLE_RAM_DAMAGE_MIN), float(Tuning.MECH_VEHICLE_RAM_DAMAGE_MAX), t)))
		take_heavy_damage(dmg, "开车撞击", surf + Vector3(0.0, 1.0, 0.0), false)
		# 让玩家车辆受反震掉少量血并减速弹回
		var bounce_dir := Vector3(car3d.global_position.x - global_position.x, 0.0, car3d.global_position.z - global_position.z)
		bounce_dir = bounce_dir.normalized() if bounce_dir.length_squared() > 0.001 else Vector3.BACK
		if car3d.has_method("take_hit"):
			car3d.call("take_hit", 4, bounce_dir, surf, true, 0.0, true)
		var cur_v: float = float(vc_v.get(&"speed"))
		vc_v.set(&"speed", -signf(cur_v) * 3.5)


func _step_chase_and_select_move(delta: float) -> void:
	var p_pos: Vector3 = _player.global_position
	var to_p := Vector3(p_pos.x - global_position.x, 0.0, p_pos.z - global_position.z)
	var dist_p: float = to_p.length()

	# 平滑转向面向玩家
	if dist_p > 0.35:
		var target_yaw: float = atan2(to_p.x, to_p.z)
		_facing_yaw = _move_angle_toward(_facing_yaw, target_yaw, Tuning.MECH_TURN_SPEED * delta)
	_sync_model_yaw()

	# 正在原地跃过障碍建筑
	if _hop_active:
		_hop_timer += delta
		var p_hop: float = clampf(_hop_timer / 0.65, 0.0, 1.0)
		var xz_p: Vector3 = _hop_start.lerp(_hop_target, p_hop)
		var gy_h: float = FX.sample_ground_y(xz_p, Tuning.BLOCK_ROAD_Y)
		global_position = Vector3(xz_p.x, gy_h + sin(p_hop * PI) * 4.5, xz_p.z)
		if p_hop >= 1.0:
			_hop_active = false
			SFX.play("land_thud", 0.5)
			FX.spawn_dust(global_position, Vector3.UP, 14, Palette.WALL_BRICK_DUST, Vector3(1.5, 0.4, 1.5))
		return

	# 走路追击（不撞穿建筑，遇到建筑挡路则尝试侧绕或跳过去）
	var spd: float = Tuning.MECH_MOVE_SPEED * (Tuning.MECH_ENRAGE_SPEED_MULT if is_enraged else 1.0)
	var moving: bool = false
	if dist_p > 3.6:
		var fwd := Vector3(sin(_facing_yaw), 0.0, cos(_facing_yaw))
		var step_pos: Vector3 = global_position + fwd * (spd * delta)
		step_pos.x = clampf(step_pos.x, _bounds.position.x + 3.0, _bounds.end.x - 3.0)
		step_pos.z = clampf(step_pos.z, _bounds.position.y + 3.0, _bounds.end.y - 3.0)

		if not _is_blocked_by_building(step_pos):
			var gy: float = FX.sample_ground_y(step_pos, Tuning.BLOCK_ROAD_Y)
			global_position = Vector3(step_pos.x, lerpf(global_position.y, gy, clampf(delta * 10.0, 0.0, 1.0)), step_pos.z)
			_blocked_timer = 0.0
			moving = true
		else:
			# 尝试左右滑步绕行；卡住超过 0.55s 直接原地跳过建筑！
			var right_v := Vector3(-fwd.z, 0.0, fwd.x)
			var try_l: Vector3 = global_position + right_v * (spd * 0.85 * delta)
			var try_r: Vector3 = global_position - right_v * (spd * 0.85 * delta)
			if not _is_blocked_by_building(try_l):
				global_position.x = try_l.x
				global_position.z = try_l.z
				moving = true
				_blocked_timer += delta * 0.5
			elif not _is_blocked_by_building(try_r):
				global_position.x = try_r.x
				global_position.z = try_r.z
				moving = true
				_blocked_timer += delta * 0.5
			else:
				_blocked_timer += delta
			if _blocked_timer >= 0.55:
				_blocked_timer = 0.0
				_hop_active = true
				_hop_timer = 0.0
				_hop_start = global_position
				var hop_dir: Vector3 = to_p.normalized()
				var hop_dest: Vector3 = global_position + hop_dir * minf(dist_p, 9.5)
				hop_dest.x = clampf(hop_dest.x, _bounds.position.x + 3.5, _bounds.end.x - 3.5)
				hop_dest.z = clampf(hop_dest.z, _bounds.position.y + 3.5, _bounds.end.y - 3.5)
				_hop_target = hop_dest
				SFX.play("bomb_jump_whoosh", 0.5)

	if moving:
		_walk_phase += delta * (7.2 if is_enraged else 5.8)

	# 攻击冷却 -> 轮换释放五大招式（保证玩家与 autoplay 都能完整见招拆招）
	_attack_cd -= delta
	if _attack_cd <= 0.0 and dist_p <= 28.0:
		var chosen: String = _pick_next_move(dist_p)
		_start_move(chosen)


func _is_blocked_by_building(world_pos: Vector3) -> bool:
	var world_3d: World3D = get_world_3d()
	if world_3d == null:
		return false
	var from_p := Vector3(global_position.x, global_position.y + 1.2, global_position.z)
	var to_p := Vector3(world_pos.x, global_position.y + 1.2, world_pos.z)
	var dir_v := to_p - from_p
	if dir_v.length_squared() < 0.0001:
		return false
	var probe_end: Vector3 = from_p + dir_v.normalized() * (Tuning.MECH_BODY_RADIUS + 0.55)
	var q := PhysicsRayQueryParameters3D.create(from_p, probe_end, 1)
	q.collide_with_areas = false
	q.collide_with_bodies = true
	var hit: Dictionary = world_3d.direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return false
	var col: Object = hit.get("collider")
	if col is Node and (col as Node).name == "WorldGroundPhysics":
		return false
	return true


func _pick_next_move(dist_p: float) -> String:
	# 前 5 次严格轮流施展 5 个不同招式，确保每种招式都被覆盖；之后结合距离加权轮换
	if _move_deck_idx < ALL_MOVES.size():
		var m: String = ALL_MOVES[_move_deck_idx]
		_move_deck_idx += 1
		return m
	var candidates: Array[String] = []
	if dist_p <= 7.5:
		candidates = ["jump_slam", "megaphone", "gatling_sweep", "missile_barrage", "rocket_punch"]
	elif dist_p <= 15.0:
		candidates = ["rocket_punch", "gatling_sweep", "missile_barrage", "jump_slam", "megaphone"]
	else:
		candidates = ["missile_barrage", "jump_slam", "rocket_punch", "gatling_sweep"]
	# 优先挑最近没用过的招式
	var filtered: Array[String] = []
	for c: String in candidates:
		if c != current_move:
			filtered.append(c)
	return filtered[randi() % filtered.size()] if not filtered.is_empty() else ALL_MOVES[0]


# === 五大招式三段状态机 ===

func _start_move(move_id: String) -> void:
	_clear_active_warning()
	current_move = move_id
	_move_counts[move_id] = int(_move_counts.get(move_id, 0)) + 1
	state = State.ATTACK_WINDUP
	_set_pilot_face("rage")

	var p_pos: Vector3 = _player.global_position if is_instance_valid(_player) else (global_position + Vector3(0.0, 0.0, 6.0))
	var to_p := Vector3(p_pos.x - global_position.x, 0.0, p_pos.z - global_position.z)
	var dir_p: Vector3 = to_p.normalized() if to_p.length_squared() > 0.01 else Vector3(sin(_facing_yaw), 0.0, cos(_facing_yaw))
	_facing_yaw = atan2(dir_p.x, dir_p.z)
	_sync_model_yaw()

	var vfx_layer: Node3D = FX.get_vfx_layer()

	match move_id:
		"jump_slam":
			_state_timer = Tuning.MECH_JUMP_WINDUP_SEC
			_jump_start_pos = global_position
			var jump_vec: Vector3 = to_p.limit_length(14.5)
			var raw_t: Vector3 = global_position + jump_vec
			raw_t.x = clampf(raw_t.x, _bounds.position.x + 3.5, _bounds.end.x - 3.5)
			raw_t.z = clampf(raw_t.z, _bounds.position.y + 3.5, _bounds.end.y - 3.5)
			raw_t.y = FX.sample_ground_y(raw_t, Tuning.BLOCK_ROAD_Y)
			_jump_target_pos = raw_t
			_jump_elapsed = 0.0
			if is_instance_valid(vfx_layer):
				var warn := MechCircleWarning.new()
				warn.name = "MechJumpWarning"
				warn.position = Vector3(_jump_target_pos.x, _jump_target_pos.y + 0.04, _jump_target_pos.z)
				warn.setup_warning(Tuning.MECH_JUMP_RADIUS, Tuning.MECH_JUMP_WINDUP_SEC + Tuning.MECH_JUMP_AIR_SEC)
				vfx_layer.add_child(warn)
				_active_warning = warn
			SFX.play("enemy_windup", 1.2, 0.72)

		"rocket_punch":
			_state_timer = Tuning.MECH_PUNCH_WINDUP_SEC
			_punch_dir = dir_p
			_punch_detached = false
			_punch_returning = false
			_punch_hit_player = false
			_punch_traveled = 0.0
			if is_instance_valid(vfx_layer):
				var lwarn := MechLineWarning.new()
				lwarn.name = "MechPunchWarning"
				var gy_p: float = FX.sample_ground_y(global_position, Tuning.BLOCK_ROAD_Y)
				lwarn.position = Vector3(global_position.x, gy_p + 0.04, global_position.z)
				lwarn.rotation.y = _facing_yaw
				lwarn.setup_warning(Tuning.MECH_PUNCH_WIDTH, Tuning.MECH_PUNCH_RANGE, Tuning.MECH_PUNCH_WINDUP_SEC)
				vfx_layer.add_child(lwarn)
				_active_warning = lwarn
			SFX.play("enemy_windup", 1.5, 0.85)

		"gatling_sweep":
			_state_timer = Tuning.MECH_GUN_SPIN_SEC
			_gun_base_yaw = _facing_yaw
			_gun_spin_speed = 2.0
			_gun_elapsed = 0.0
			_gun_duration = Tuning.MECH_GUN_ENRAGE_FIRE_SEC if is_enraged else Tuning.MECH_GUN_FIRE_SEC
			_gun_fire_timer = 0.0
			_gun_steam_timer = 0.0
			if is_instance_valid(vfx_layer):
				var swarn := MechSectorWarning.new()
				swarn.name = "MechGatlingWarning"
				var gy_g: float = FX.sample_ground_y(global_position, Tuning.BLOCK_ROAD_Y)
				swarn.position = Vector3(global_position.x, gy_g + 0.04, global_position.z)
				swarn.rotation.y = _gun_base_yaw
				swarn.setup_warning(Tuning.MECH_GUN_RANGE, Tuning.MECH_GUN_HALF_ANGLE_DEG, Tuning.MECH_GUN_SPIN_SEC, Palette.TANK_WARNING_RED)
				vfx_layer.add_child(swarn)
				_active_warning = swarn
			SFX.play("chainsaw_buzz", -2.0, 0.80)

		"missile_barrage":
			_state_timer = Tuning.MECH_MISSILE_WINDUP_SEC
			_missile_fired_this_move = false
			SFX.play("metal_hit", 0.5, 1.30)

		"megaphone":
			_state_timer = Tuning.MECH_MEGA_WINDUP_SEC
			_mega_dir = dir_p
			_mega_hit_applied = false
			_mega_wave_timer = 0.0
			if is_instance_valid(vfx_layer):
				var mwarn := MechSectorWarning.new()
				mwarn.name = "MechMegaWarning"
				var gy_m: float = FX.sample_ground_y(global_position, Tuning.BLOCK_ROAD_Y)
				mwarn.position = Vector3(global_position.x, gy_m + 0.04, global_position.z)
				mwarn.rotation.y = _facing_yaw
				mwarn.setup_warning(Tuning.MECH_MEGA_RANGE, Tuning.MECH_MEGA_HALF_ANGLE_DEG, Tuning.MECH_MEGA_WINDUP_SEC, Color(0.28, 0.78, 1.0))
				vfx_layer.add_child(mwarn)
				_active_warning = mwarn
			SFX.play("siren", 0.8, 1.15)

	move_phase_changed.emit(current_move, "windup")


func _step_current_move(delta: float) -> void:
	match current_move:
		"jump_slam":
			_step_jump_slam(delta)
		"rocket_punch":
			_step_rocket_punch(delta)
		"gatling_sweep":
			_step_gatling_sweep(delta)
		"missile_barrage":
			_step_missile_barrage(delta)
		"megaphone":
			_step_megaphone(delta)


func _enter_recovery(sec: float) -> void:
	_clear_active_warning()
	_set_fist_glow(0.0)
	state = State.ATTACK_RECOVERY
	_state_timer = sec
	move_phase_changed.emit(current_move, "recovery")


func _finish_move_to_chase() -> void:
	_clear_active_warning()
	_reattach_fist_immediately()
	_set_fist_glow(0.0)
	state = State.CHASE
	var base_cd: float = Tuning.MECH_ATTACK_COOLDOWN
	_attack_cd = base_cd * (Tuning.MECH_ENRAGE_COOLDOWN_MULT if is_enraged else 1.0)
	_set_pilot_face("scream" if _armor_broken else "angry")


# 招式 1：跳跃砸地
func _step_jump_slam(delta: float) -> void:
	if state == State.ATTACK_WINDUP:
		_state_timer -= delta
		if _state_timer <= 0.0:
			state = State.ATTACK_ACTIVE
			_jump_elapsed = 0.0
			SFX.play("bomb_jump_whoosh", 1.8, 0.72)
			FX.spawn_dust(global_position, Vector3.UP, 22, Palette.WALL_BRICK_DUST, Vector3(1.8, 0.4, 1.8))
			move_phase_changed.emit(current_move, "active")
	elif state == State.ATTACK_ACTIVE:
		_jump_elapsed += delta
		var p: float = clampf(_jump_elapsed / maxf(Tuning.MECH_JUMP_AIR_SEC, 0.2), 0.0, 1.0)
		var xz: Vector3 = _jump_start_pos.lerp(_jump_target_pos, p)
		var arc_y: float = sin(p * PI) * Tuning.MECH_JUMP_HEIGHT
		global_position = Vector3(xz.x, lerpf(_jump_start_pos.y, _jump_target_pos.y, p) + arc_y, xz.z)
		if p >= 1.0:
			global_position = _jump_target_pos
			SFX.play("stamp_slam", 2.8)
			FX.add_trauma(0.85)
			FX.spawn_dust(global_position, Vector3.UP, 28, Palette.WALL_BRICK_DUST, Vector3(2.4, 0.6, 2.4))
			FX.spawn_sparks(global_position + Vector3(0.0, 0.4, 0.0), Vector3.UP, 22, Palette.EXPLOSION_SHOCKWAVE)
			_spawn_shockwave_ring(global_position + Vector3(0.0, 0.08, 0.0), Tuning.MECH_JUMP_RADIUS, Palette.TANK_WARNING_RED)
			_apply_slam_shockwave(global_position, Tuning.MECH_JUMP_RADIUS, Tuning.MECH_JUMP_DAMAGE, Tuning.MECH_JUMP_KNOCKBACK, "mech_jump")
			_enter_recovery(Tuning.MECH_JUMP_RECOVERY_SEC)
	elif state == State.ATTACK_RECOVERY:
		_state_timer -= delta
		if _state_timer <= 0.0:
			_finish_move_to_chase()


# 招式 2：火箭冲拳
func _step_rocket_punch(delta: float) -> void:
	if state == State.ATTACK_WINDUP:
		_state_timer -= delta
		var p: float = 1.0 - clampf(_state_timer / maxf(Tuning.MECH_PUNCH_WINDUP_SEC, 0.1), 0.0, 1.0)
		_set_fist_glow(lerpf(1.2, 5.8, p))
		if _state_timer <= 0.0:
			_clear_active_warning()
			state = State.ATTACK_ACTIVE
			_launch_rocket_fist()
			move_phase_changed.emit(current_move, "active")
	elif state == State.ATTACK_ACTIVE:
		var fist: Node3D = _parts.get("Fist_R") as Node3D
		if not is_instance_valid(fist):
			_enter_recovery(Tuning.MECH_PUNCH_RECOVERY_SEC)
			return
		var prev_p: Vector3 = fist.global_position
		var step: float = Tuning.MECH_PUNCH_SPEED * delta
		var next_p: Vector3 = prev_p + _punch_dir * step
		_punch_traveled += step

		# 火焰尾巴粒子
		_punch_fx_timer -= delta
		if _punch_fx_timer <= 0.0:
			_punch_fx_timer = 0.035
			FX.spawn_fire_puff(prev_p - _punch_dir * 0.45, 0.75)
			FX.spawn_sparks(prev_p - _punch_dir * 0.35, -_punch_dir, 6, Palette.EXPLOSION_CORE)

		# 命中玩家判定
		if not _punch_hit_player and is_instance_valid(_player):
			var p_pos: Vector3 = _player.global_position
			var d_pl: float = _dist_pt_seg_xz(p_pos, prev_p, next_p)
			if d_pl <= Tuning.MECH_PUNCH_WIDTH * 0.5 + Tuning.PLAYER_RADIUS and absf(p_pos.y - global_position.y) <= 2.4:
				_punch_hit_player = true
				if _player.has_method("take_damage"):
					_player.call("take_damage", Tuning.MECH_PUNCH_DAMAGE, prev_p, 0.0, 0.0, 1.0, true, "mech_punch")
				if _player.has_method("apply_external_knockback"):
					_player.call("apply_external_knockback", _punch_dir, Tuning.MECH_PUNCH_KNOCKBACK, 0.28)
				SFX.play("dash_bonk", 1.8)
				FX.add_trauma(0.55)
				FX.spawn_sparks(p_pos + Vector3(0.0, 1.0, 0.0), _punch_dir, 18, Palette.EXPLOSION_CORE)

		# 撞墙爆炸或飞到最大距离
		var hit_wall: bool = false
		var world_3d: World3D = get_world_3d()
		if world_3d != null and _punch_traveled >= 1.2:
			var q := PhysicsRayQueryParameters3D.create(prev_p, next_p, 1 | 4)
			q.collide_with_areas = false
			q.collide_with_bodies = true
			var hit: Dictionary = world_3d.direct_space_state.intersect_ray(q)
			if not hit.is_empty():
				var col: Object = hit["collider"]
				if not (col is Node and (col as Node).name == "WorldGroundPhysics"):
					hit_wall = true
					next_p = hit["position"] as Vector3
					if col is Node:
						var cn: Node = col as Node
						if cn.is_in_group(&"wall_panels") and cn.has_method("take_hit"):
							cn.call("take_hit", 12, _punch_dir, next_p, true, true, true)
						elif cn.is_in_group(&"breakables") and cn.has_method("take_hit"):
							cn.call("take_hit", 16, _punch_dir, next_p, false, 3.0, true)

		fist.global_position = next_p
		if hit_wall or _punch_traveled >= Tuning.MECH_PUNCH_RANGE:
			# 爆炸特效并进入 1.5s 硬直窗口（拳头飞回）
			SFX.play("bomb_explode", 1.4)
			FX.spawn_explosion_vfx(next_p, 2.8, false)
			FX.add_trauma(0.52)
			_punch_returning = true
			_enter_recovery(Tuning.MECH_PUNCH_RECOVERY_SEC)
	elif state == State.ATTACK_RECOVERY:
		_state_timer -= delta
		# 硬直后半段将飞出的铁拳拉回手腕
		if _punch_detached and _punch_returning:
			var fist: Node3D = _parts.get("Fist_R") as Node3D
			var fore: Node3D = _parts.get("Arm_R_Fore") as Node3D
			if is_instance_valid(fist) and is_instance_valid(fore):
				var target_w: Vector3 = fore.to_global(_punch_rest_transform.origin)
				var to_w: Vector3 = target_w - fist.global_position
				var step_r: float = Tuning.MECH_PUNCH_RETURN_SPEED * delta
				if _state_timer <= 0.65:
					if to_w.length() <= step_r + 0.15:
						_reattach_fist_immediately()
					else:
						fist.global_position += to_w.normalized() * step_r
		if _state_timer <= 0.0:
			_reattach_fist_immediately()
			_finish_move_to_chase()


func _launch_rocket_fist() -> void:
	var fist: Node3D = _parts.get("Fist_R") as Node3D
	var fore: Node3D = _parts.get("Arm_R_Fore") as Node3D
	if not is_instance_valid(fist) or not is_instance_valid(fore):
		return
	_punch_rest_parent = fore
	_punch_rest_transform = fist.transform
	var world_tf: Transform3D = fist.global_transform
	_punch_origin_world = world_tf.origin
	fist.top_level = true
	fist.global_transform = world_tf
	# 让铁拳保持在玩家躯干高度附近飞行，既有压迫感又易看清
	fist.global_position.y = FX.sample_ground_y(global_position, Tuning.BLOCK_ROAD_Y) + 1.35
	_punch_detached = true
	SFX.play("rocket_launch", 1.8, 0.82)
	FX.spawn_fire_puff(fist.global_position, 1.2)
	FX.add_trauma(0.35)


func _reattach_fist_immediately() -> void:
	if not _punch_detached:
		return
	var fist: Node3D = _parts.get("Fist_R") as Node3D
	if is_instance_valid(fist):
		fist.top_level = false
		fist.transform = _punch_rest_transform
	_punch_detached = false
	_punch_returning = false


# 招式 3：机枪扫射
func _step_gatling_sweep(delta: float) -> void:
	if state == State.ATTACK_WINDUP:
		_state_timer -= delta
		var p: float = 1.0 - clampf(_state_timer / maxf(Tuning.MECH_GUN_SPIN_SEC, 0.1), 0.0, 1.0)
		_gun_spin_speed = lerpf(2.0, 28.0, p * p)
		# 预热冒蒸汽
		_gun_steam_timer -= delta
		if _gun_steam_timer <= 0.0:
			_gun_steam_timer = 0.14
			var barrels: Node3D = _parts.get("Gatling_Barrels") as Node3D
			if is_instance_valid(barrels):
				FX.spawn_smoke(barrels.global_position, 2)
		if _state_timer <= 0.0:
			_clear_active_warning()
			state = State.ATTACK_ACTIVE
			_gun_elapsed = 0.0
			_gun_fire_timer = 0.0
			move_phase_changed.emit(current_move, "active")
	elif state == State.ATTACK_ACTIVE:
		_gun_elapsed += delta
		_gun_spin_speed = 32.0
		var sweep_norm: float = sin(_gun_elapsed * 3.1) # 左右往复扫射
		var half_rad: float = deg_to_rad(Tuning.MECH_GUN_HALF_ANGLE_DEG)
		var cur_yaw: float = _gun_base_yaw + sweep_norm * half_rad
		_facing_yaw = _move_angle_toward(_facing_yaw, _gun_base_yaw + sweep_norm * half_rad * 0.45, delta * 3.5)
		_sync_model_yaw()

		_gun_fire_timer -= delta
		if _gun_fire_timer <= 0.0:
			_gun_fire_timer = Tuning.MECH_GUN_FIRE_INTERVAL
			_fire_gatling_bullet(cur_yaw)

		if _gun_elapsed >= _gun_duration:
			_enter_recovery(Tuning.MECH_GUN_RECOVERY_SEC)
	elif state == State.ATTACK_RECOVERY:
		_state_timer -= delta
		_gun_spin_speed = move_toward(_gun_spin_speed, 0.0, delta * 36.0)
		if _state_timer <= 0.0:
			_gun_spin_speed = 0.0
			_finish_move_to_chase()


func _fire_gatling_bullet(yaw: float) -> void:
	var vfx_layer: Node3D = FX.get_vfx_layer()
	var parent_3d: Node3D = vfx_layer if is_instance_valid(vfx_layer) else get_parent() as Node3D
	if not is_instance_valid(parent_3d):
		return
	var barrels: Node3D = _parts.get("Gatling_Barrels") as Node3D
	var spread: float = randf_range(-0.045, 0.045)
	var dir_xz := Vector3(sin(yaw + spread), 0.0, cos(yaw + spread)).normalized()
	var muzzle_pos: Vector3
	if is_instance_valid(barrels):
		muzzle_pos = barrels.global_position + dir_xz * (0.95 * Tuning.MECH_SCALE)
	else:
		muzzle_pos = global_position + Vector3(0.0, 2.2, 0.0) + dir_xz * 1.4
	# 稍微压低弹道到胸口高度，使玩家需走位或躲墙后
	var target_h: float = FX.sample_ground_y(global_position, Tuning.BLOCK_ROAD_Y) + 1.05
	var aim_pt: Vector3 = Vector3(muzzle_pos.x, target_h, muzzle_pos.z) + dir_xz * 9.0
	var dir_3d: Vector3 = (aim_pt - muzzle_pos).normalized()

	var bullet: PoliceProjectile = ProjectileScript.new() as PoliceProjectile
	bullet.name = "MechBullet_%d" % Time.get_ticks_usec()
	parent_3d.add_child(bullet)
	bullet.setup_mech_bullet(muzzle_pos, dir_3d, Tuning.MECH_GUN_BULLET_SPEED, Tuning.MECH_GUN_BULLET_DAMAGE, self)
	SFX.play("gunshot", -3.0, randf_range(1.15, 1.32))
	FX.spawn_sparks(muzzle_pos, dir_3d, 5, Palette.EXPLOSION_CORE)


# 招式 4：肩部导弹齐射
func _step_missile_barrage(delta: float) -> void:
	if state == State.ATTACK_WINDUP:
		_state_timer -= delta
		if _state_timer <= 0.0:
			state = State.ATTACK_ACTIVE
			_state_timer = 0.65
			if not _missile_fired_this_move:
				_missile_fired_this_move = true
				_fire_missile_salvo()
			move_phase_changed.emit(current_move, "active")
	elif state == State.ATTACK_ACTIVE:
		_state_timer -= delta
		if _state_timer <= 0.0:
			_enter_recovery(Tuning.MECH_MISSILE_RECOVERY_SEC)
	elif state == State.ATTACK_RECOVERY:
		_state_timer -= delta
		if _state_timer <= 0.0:
			_finish_move_to_chase()


func _fire_missile_salvo() -> void:
	var vfx_layer: Node3D = FX.get_vfx_layer()
	var parent_3d: Node3D = vfx_layer if is_instance_valid(vfx_layer) else get_parent() as Node3D
	if not is_instance_valid(parent_3d):
		return
	var p_pos: Vector3 = _player.global_position if is_instance_valid(_player) else (global_position + Vector3(0.0, 0.0, 7.0))
	var count: int = randi_range(Tuning.MECH_MISSILE_COUNT_MIN, Tuning.MECH_MISSILE_COUNT_MAX)
	var pod_l: Node3D = _parts.get("Pod_L") as Node3D
	var pod_r: Node3D = _parts.get("Pod_R") as Node3D

	SFX.play("rocket_launch", 1.5, 1.05)
	FX.add_trauma(0.32)

	for i: int in range(count):
		var target_xz: Vector3
		if i == 0:
			target_xz = p_pos
		else:
			var ang: float = TAU * float(i - 1) / float(maxi(count - 1, 1)) + randf_range(-0.28, 0.28)
			var dist: float = randf_range(2.6, 5.8)
			target_xz = p_pos + Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
		target_xz.x = clampf(target_xz.x, _bounds.position.x + 2.5, _bounds.end.x - 2.5)
		target_xz.z = clampf(target_xz.z, _bounds.position.y + 2.5, _bounds.end.y - 2.5)
		var gy: float = FX.sample_ground_y(target_xz, Tuning.BLOCK_ROAD_Y)
		var land_pt := Vector3(target_xz.x, gy + 0.04, target_xz.z)

		var warn := MechCircleWarning.new()
		warn.name = "MechMissileWarn_%d" % i
		warn.position = land_pt
		warn.setup_warning(Tuning.MECH_MISSILE_BLAST_RADIUS, Tuning.MECH_MISSILE_FLIGHT_SEC)
		parent_3d.add_child(warn)

		var src_pod: Node3D = pod_l if (i % 2 == 0) else pod_r
		var start_p: Vector3 = (src_pod.global_position + Vector3(0.0, 0.45, 0.0)) if is_instance_valid(src_pod) else (global_position + Vector3(0.0, 4.0, 0.0))
		FX.spawn_smoke(start_p, 3)

		var missile: PoliceProjectile = ProjectileScript.new() as PoliceProjectile
		missile.name = "MechMissile_%d_%d" % [Time.get_ticks_msec(), i]
		parent_3d.add_child(missile)
		var stagger_t: float = Tuning.MECH_MISSILE_FLIGHT_SEC + float(i) * 0.07
		missile.setup_mech_missile(
			start_p,
			land_pt + Vector3(0.0, 0.30, 0.0),
			stagger_t,
			Tuning.MECH_MISSILE_BLAST_RADIUS,
			Tuning.MECH_MISSILE_DAMAGE,
			self,
			warn
		)


# 招式 5：大喇叭喊话
func _step_megaphone(delta: float) -> void:
	if state == State.ATTACK_WINDUP:
		_state_timer -= delta
		if _state_timer <= 0.0:
			_clear_active_warning()
			state = State.ATTACK_ACTIVE
			_state_timer = Tuning.MECH_MEGA_ACTIVE_SEC
			_mega_hit_applied = false
			_mega_wave_timer = 0.0
			_trigger_megaphone_blast()
			move_phase_changed.emit(current_move, "active")
	elif state == State.ATTACK_ACTIVE:
		_state_timer -= delta
		_mega_wave_timer -= delta
		if _mega_wave_timer <= 0.0:
			_mega_wave_timer = 0.16
			var mega: Node3D = _parts.get("Megaphone") as Node3D
			var origin_m: Vector3 = mega.global_position if is_instance_valid(mega) else (global_position + Vector3(0.0, 4.0, 0.0))
			_spawn_sonic_ring(origin_m + _mega_dir * 0.8, _mega_dir)
		if _state_timer <= 0.0:
			_enter_recovery(Tuning.MECH_MEGA_RECOVERY_SEC)
	elif state == State.ATTACK_RECOVERY:
		_state_timer -= delta
		if _state_timer <= 0.0:
			_finish_move_to_chase()


func _trigger_megaphone_blast() -> void:
	if _mega_hit_applied:
		return
	_mega_hit_applied = true
	SFX.play("maodie_roar", 2.5, 0.82)
	FX.add_trauma(0.45)
	FX.spawn_popup(global_position + Vector3(0.0, 5.6, 0.0), "放下武器！！", true, Color(0.42, 0.88, 1.0))

	if is_instance_valid(_player):
		var to_p := Vector3(_player.global_position.x - global_position.x, 0.0, _player.global_position.z - global_position.z)
		var dist_p: float = to_p.length()
		var in_sector: bool = dist_p <= Tuning.MECH_MEGA_RANGE and (dist_p < 1.0 or _mega_dir.angle_to(to_p.normalized()) <= deg_to_rad(Tuning.MECH_MEGA_HALF_ANGLE_DEG))
		if in_sector:
			var push_d: Vector3 = to_p.normalized() if to_p.length_squared() > 0.01 else _mega_dir
			if _player.has_method("take_damage"):
				_player.call("take_damage", Tuning.MECH_MEGA_DAMAGE, global_position, 0.0, 0.0, 1.0, true, "mech_megaphone")
			if _player.has_method("apply_external_knockback"):
				_player.call("apply_external_knockback", push_d, Tuning.MECH_MEGA_KNOCKBACK, 0.34)
			FX.spawn_sparks(_player.global_position + Vector3(0.0, 1.0, 0.0), push_d, 14, Color(0.42, 0.88, 1.0))

	# 可选强化：让附近警察朝玩家短暂加速逼近
	var buffed: int = 0
	for p_v: Variant in get_tree().get_nodes_in_group(&"police"):
		if not is_instance_valid(p_v) or not (p_v is Node3D):
			continue
		if p_v.has_method("is_dead") and bool(p_v.call("is_dead")):
			continue
		var p3: Node3D = p_v as Node3D
		if Vector2(p3.global_position.x - global_position.x, p3.global_position.z - global_position.z).length() <= Tuning.MECH_MEGA_POLICE_BUFF_RADIUS:
			if is_instance_valid(_player) and p3.has_method("apply_soft_nudge"):
				var to_pl := Vector3(_player.global_position.x - p3.global_position.x, 0.0, _player.global_position.z - p3.global_position.z)
				if to_pl.length_squared() > 0.04:
					p3.call("apply_soft_nudge", to_pl.normalized(), 2.2, 11.5)
					buffed += 1
	if buffed > 0:
		FX.spawn_popup(global_position + Vector3(0.0, 4.9, 0.0), "全警加速突击! ×%d" % buffed, false, Palette.SIREN_BLUE)


# === 3D 零件程序化动画（Tween/插值驱动，无骨骼） ===

func _update_part_animations(delta: float) -> void:
	_idle_phase += delta * 2.6
	var lerp_k: float = clampf(delta * 10.0, 0.0, 1.0)

	# 默认目标相对偏移（全部叠加在 rest_pos / rest_rot 上）
	var hips_dy: float = 0.0
	var torso_dy: float = sin(_idle_phase) * 0.045
	var torso_rot := Vector3.ZERO
	var leg_l_thigh_rx: float = 0.0
	var leg_l_shin_rx: float = 0.0
	var leg_r_thigh_rx: float = 0.0
	var leg_r_shin_rx: float = 0.0
	var arm_r_rot := Vector3.ZERO
	var arm_l_rot := Vector3.ZERO
	var pod_lid_rx: float = 0.0
	var mega_rot := Vector3.ZERO
	var mega_off := Vector3.ZERO

	match state:
		State.CARRIED:
			# 吊运：双臂下垂，双腿微微摇晃
			var sway: float = sin(_idle_phase * 1.4) * 0.14
			arm_r_rot = Vector3(0.45, 0.0, -0.22)
			arm_l_rot = Vector3(0.45, 0.0, 0.22)
			leg_l_thigh_rx = 0.18 + sway
			leg_l_shin_rx = 0.28
			leg_r_thigh_rx = 0.18 - sway
			leg_r_shin_rx = 0.28

		State.STUNNED:
			# 钢索断摔落硬直：机身歪斜下沉，双臂无力晃动
			hips_dy = -0.35
			torso_rot = Vector3(0.26, sin(_idle_phase * 2.2) * 0.14, 0.22)
			leg_l_thigh_rx = -0.45
			leg_l_shin_rx = 0.80
			leg_r_thigh_rx = -0.45
			leg_r_shin_rx = 0.80
			arm_r_rot = Vector3(0.50, 0.0, -0.25)
			arm_l_rot = Vector3(0.50, 0.0, 0.25)

		State.HURT:
			# 受击后仰抖动
			torso_rot = Vector3(-0.34, sin(_idle_phase * 18.0) * 0.12, sin(_idle_phase * 21.0) * 0.10)
			arm_r_rot = Vector3(-0.35, 0.0, -0.30)
			arm_l_rot = Vector3(-0.35, 0.0, 0.30)

		State.DEFEATED_KNEEL:
			# 单膝跪地冒黑烟
			hips_dy = -0.62
			torso_rot = Vector3(0.42, 0.0, 0.12)
			leg_l_thigh_rx = -0.95
			leg_l_shin_rx = 1.05
			leg_r_thigh_rx = 0.40
			leg_r_shin_rx = 1.25
			arm_r_rot = Vector3(0.65, 0.0, -0.20)
			arm_l_rot = Vector3(0.65, 0.0, 0.20)

		State.CHASE:
			# 走路交替摆腿、Hips 颠簸、Torso 晃动
			var s: float = sin(_walk_phase)
			var c: float = absf(cos(_walk_phase))
			hips_dy = c * 0.12
			torso_rot = Vector3(0.05, s * 0.08, -s * 0.06)
			leg_l_thigh_rx = -s * 0.48
			leg_l_shin_rx = maxf(0.0, s) * 0.55
			leg_r_thigh_rx = s * 0.48
			leg_r_shin_rx = maxf(0.0, -s) * 0.55
			arm_r_rot = Vector3(s * 0.22, 0.0, 0.0)
			arm_l_rot = Vector3(-s * 0.22, 0.0, 0.0)

		State.ATTACK_WINDUP, State.ATTACK_ACTIVE, State.ATTACK_RECOVERY:
			match current_move:
				"jump_slam":
					if state == State.ATTACK_WINDUP:
						hips_dy = -0.45
						torso_rot = Vector3(0.32, 0.0, 0.0)
						leg_l_thigh_rx = -0.70
						leg_l_shin_rx = 1.15
						leg_r_thigh_rx = -0.70
						leg_r_shin_rx = 1.15
						arm_r_rot = Vector3(0.45, 0.0, -0.30)
						arm_l_rot = Vector3(0.45, 0.0, 0.30)
					elif state == State.ATTACK_ACTIVE:
						hips_dy = 0.10
						torso_rot = Vector3(0.18, 0.0, 0.0)
						leg_l_thigh_rx = -0.45
						leg_l_shin_rx = 0.75
						leg_r_thigh_rx = -0.25
						leg_r_shin_rx = 0.55
						arm_r_rot = Vector3(-0.85, 0.0, -0.35)
						arm_l_rot = Vector3(-0.85, 0.0, 0.35)
					else:
						var rec_p: float = clampf(_state_timer / maxf(Tuning.MECH_JUMP_RECOVERY_SEC, 0.1), 0.0, 1.0)
						hips_dy = -0.42 * rec_p
						torso_rot = Vector3(0.28 * rec_p, 0.0, 0.0)
						leg_l_thigh_rx = -0.60 * rec_p
						leg_l_shin_rx = 1.00 * rec_p
						leg_r_thigh_rx = -0.60 * rec_p
						leg_r_shin_rx = 1.00 * rec_p

				"rocket_punch":
					if state == State.ATTACK_WINDUP:
						torso_rot = Vector3(-0.08, -0.42, 0.0)
						arm_r_rot = Vector3(0.65, -0.25, -0.18)
						arm_l_rot = Vector3(-0.20, 0.25, 0.12)
					elif state == State.ATTACK_ACTIVE:
						torso_rot = Vector3(0.12, 0.25, 0.0)
						arm_r_rot = Vector3(-0.42, 0.0, 0.0)
						arm_l_rot = Vector3(0.25, 0.0, 0.15)
					else:
						torso_rot = Vector3(0.18, 0.15, 0.0)
						arm_r_rot = Vector3(-0.18, 0.0, -0.10)

				"gatling_sweep":
					if state == State.ATTACK_WINDUP:
						torso_rot = Vector3(0.06, -0.20, 0.0)
						arm_l_rot = Vector3(-0.32, 0.0, 0.08)
					elif state == State.ATTACK_ACTIVE:
						var sw: float = sin(_gun_elapsed * 3.1)
						torso_rot = Vector3(0.08, sw * 0.22, 0.0)
						arm_l_rot = Vector3(-0.38, sw * 0.48, 0.05)
					else:
						arm_l_rot = Vector3(-0.10, 0.0, 0.0)

				"missile_barrage":
					if state == State.ATTACK_WINDUP or state == State.ATTACK_ACTIVE:
						pod_lid_rx = deg_to_rad(-115.0)
						torso_rot = Vector3(-0.14, 0.0, 0.0)
						arm_r_rot = Vector3(0.18, 0.0, -0.22)
						arm_l_rot = Vector3(0.18, 0.0, 0.22)
					else:
						pod_lid_rx = 0.0

				"megaphone":
					if state == State.ATTACK_WINDUP or state == State.ATTACK_ACTIVE:
						torso_rot = Vector3(0.24, 0.0, 0.0)
						mega_rot = Vector3(deg_to_rad(28.0), deg_to_rad(18.0), 0.0)
						mega_off = Vector3(0.08, 0.18, 0.85)
						arm_r_rot = Vector3(-0.35, 0.0, -0.20)
						arm_l_rot = Vector3(-0.35, 0.0, 0.20)

	# 应用平滑插值到各 3D 零件
	_lerp_part_pos("Hips", Vector3(0.0, hips_dy, 0.0), lerp_k)
	_lerp_part_pos("Torso", Vector3(0.0, torso_dy, 0.0), lerp_k)
	_lerp_part_rot("Torso", torso_rot, lerp_k)
	_lerp_part_rot("Leg_L_Thigh", Vector3(leg_l_thigh_rx, 0.0, 0.0), lerp_k)
	_lerp_part_rot("Leg_L_Shin", Vector3(leg_l_shin_rx, 0.0, 0.0), lerp_k)
	_lerp_part_rot("Leg_R_Thigh", Vector3(leg_r_thigh_rx, 0.0, 0.0), lerp_k)
	_lerp_part_rot("Leg_R_Shin", Vector3(leg_r_shin_rx, 0.0, 0.0), lerp_k)
	_lerp_part_rot("Arm_R_Upper", arm_r_rot, lerp_k)
	_lerp_part_rot("Arm_L_Upper", arm_l_rot, lerp_k)
	_lerp_part_rot("Pod_L_Lid", Vector3(pod_lid_rx, 0.0, 0.0), clampf(delta * 12.0, 0.0, 1.0))
	_lerp_part_rot("Pod_R_Lid", Vector3(pod_lid_rx, 0.0, 0.0), clampf(delta * 12.0, 0.0, 1.0))
	_lerp_part_rot("Megaphone", mega_rot, lerp_k)
	_lerp_part_pos("Megaphone", mega_off, lerp_k)

	# 加特林枪管绕自身 Z 轴自转（Godot 导入后枪管沿 +Z 伸出）
	if _gun_spin_speed > 0.01:
		var barrels: Node3D = _parts.get("Gatling_Barrels") as Node3D
		if is_instance_valid(barrels):
			barrels.rotation.z += _gun_spin_speed * delta


func _lerp_part_pos(part_name: String, delta_pos: Vector3, k: float) -> void:
	var nd: Node3D = _parts.get(part_name) as Node3D
	if not is_instance_valid(nd) or not _rest_pos.has(part_name):
		return
	var target: Vector3 = (_rest_pos[part_name] as Vector3) + delta_pos
	nd.position = nd.position.lerp(target, k)


func _lerp_part_rot(part_name: String, delta_rot: Vector3, k: float) -> void:
	var nd: Node3D = _parts.get(part_name) as Node3D
	if not is_instance_valid(nd) or not _rest_rot.has(part_name):
		return
	var target: Vector3 = (_rest_rot[part_name] as Vector3) + delta_rot
	nd.rotation = nd.rotation.lerp(target, k)


func _close_pod_lids_smooth() -> void:
	for lid_n: String in ["Pod_L_Lid", "Pod_R_Lid"]:
		var nd: Node3D = _parts.get(lid_n) as Node3D
		if is_instance_valid(nd) and _rest_rot.has(lid_n):
			nd.rotation = _rest_rot[lid_n] as Vector3


func _sync_model_yaw() -> void:
	if is_instance_valid(_model_root) and state != State.CARRIED:
		_model_root.rotation = Vector3(0.0, _facing_yaw, 0.0)


func _clear_active_warning() -> void:
	if is_instance_valid(_active_warning):
		_active_warning.queue_free()
	_active_warning = null


# === 辅助视觉与震波结算 ===

func _apply_slam_shockwave(origin: Vector3, radius: float, damage: int, knockback: float, src_tag: String) -> void:
	if is_instance_valid(_player):
		var to_p := Vector3(_player.global_position.x - origin.x, 0.0, _player.global_position.z - origin.z)
		if to_p.length() <= radius and absf(_player.global_position.y - origin.y) <= 2.4:
			var push_d: Vector3 = to_p.normalized() if to_p.length_squared() > 0.01 else Vector3.RIGHT
			if _player.has_method("take_damage"):
				_player.call("take_damage", damage, origin, 0.0, 0.0, 1.0, true, src_tag)
			if _player.has_method("apply_external_knockback"):
				_player.call("apply_external_knockback", push_d, knockback, 0.30)

	# 震开附近可破坏家具与围观单位
	for p_v: Variant in get_tree().get_nodes_in_group(&"police"):
		if not is_instance_valid(p_v) or not (p_v is Node3D):
			continue
		var p3: Node3D = p_v as Node3D
		var to_c := Vector3(p3.global_position.x - origin.x, 0.0, p3.global_position.z - origin.z)
		if to_c.length() <= radius and to_c.length_squared() > 0.01 and p3.has_method("apply_soft_nudge"):
			p3.call("apply_soft_nudge", to_c.normalized(), 2.8, 12.0)


func _scatter_nearby_building_dust(center: Vector3, radius: float) -> void:
	var near_t: Dictionary = SpatialQuery.nearby_targets(get_world_3d(), center, radius, radius)
	var walls: Array = near_t.get("wall_panels", [])
	var spawned: int = 0
	for w_v: Variant in walls:
		if spawned >= 12:
			break
		if not is_instance_valid(w_v) or not (w_v is Node3D):
			continue
		var wp: Node3D = w_v as Node3D
		FX.spawn_dust(wp.global_position + Vector3(0.0, 2.0, 0.0), Vector3.DOWN, 4, Palette.WALL_BRICK_DUST, Vector3(0.4, 0.4, 0.4))
		spawned += 1


func _spawn_shockwave_ring(pos: Vector3, radius: float, col: Color) -> void:
	var vfx_layer: Node3D = FX.get_vfx_layer()
	if not is_instance_valid(vfx_layer):
		return
	var ring := MeshInstance3D.new()
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var plane := PlaneMesh.new()
	plane.size = Vector2(radius * 2.2, radius * 2.2)
	ring.mesh = plane
	ring.position = pos
	ring.scale = Vector3(0.15, 1.0, 0.15)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ProcTextures.get_ring_texture()
	mat.albedo_color = Color(col.r, col.g, col.b, 0.92)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 3.8
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	ring.material_override = mat
	vfx_layer.add_child(ring)

	var tw: Tween = ring.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(1.15, 1.0, 1.15), 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.36)
	tw.chain().tween_callback(ring.queue_free)


func _spawn_sonic_ring(origin: Vector3, dir_xz: Vector3) -> void:
	var vfx_layer: Node3D = FX.get_vfx_layer()
	if not is_instance_valid(vfx_layer):
		return
	var tor_inst := MeshInstance3D.new()
	tor_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tor := TorusMesh.new()
	tor.inner_radius = 0.55
	tor.outer_radius = 0.72
	tor_inst.mesh = tor
	var mat := StandardMaterial3D.new()
	var col := Color(0.38, 0.88, 1.0)
	mat.albedo_color = Color(col.r, col.g, col.b, 0.82)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 3.4
	tor_inst.material_override = mat
	vfx_layer.add_child(tor_inst)
	tor_inst.global_position = origin
	var yaw: float = atan2(dir_xz.x, dir_xz.z)
	tor_inst.rotation = Vector3(PI * 0.5, yaw, 0.0)
	tor_inst.scale = Vector3(0.6, 0.6, 0.6)

	var end_p: Vector3 = origin + dir_xz * (Tuning.MECH_MEGA_RANGE * 0.82)
	end_p.y = FX.sample_ground_y(end_p, Tuning.BLOCK_ROAD_Y) + 1.3
	var tw: Tween = tor_inst.create_tween()
	tw.set_parallel(true)
	tw.tween_property(tor_inst, "global_position", end_p, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(tor_inst, "scale", Vector3(4.2, 4.2, 4.2), 0.45)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.45)
	tw.chain().tween_callback(tor_inst.queue_free)


static func _move_angle_toward(cur_ang: float, target_ang: float, max_step: float) -> float:
	var diff: float = wrapf(target_ang - cur_ang, -PI, PI)
	if absf(diff) <= max_step:
		return target_ang
	return cur_ang + signf(diff) * max_step


static func _dist_pt_seg_xz(pt: Vector3, a: Vector3, b: Vector3) -> float:
	var p2 := Vector2(pt.x, pt.z)
	var a2 := Vector2(a.x, a.z)
	var b2 := Vector2(b.x, b.z)
	var ab: Vector2 = b2 - a2
	var len_sq: float = ab.length_squared()
	if len_sq < 0.0001:
		return p2.distance_to(a2)
	var t: float = clampf((p2 - a2).dot(ab) / len_sq, 0.0, 1.0)
	return p2.distance_to(a2 + ab * t)
