class_name MechDropship
extends Node3D

# 警用机甲空投编队（3 架简化运输直升机 + 3 根可打断钢索 + 巨大落点阴影与红圈）：
# 1. 在玩家附近避开建筑中心选定落点，地面生成巨大阴影 + 红色预警圈
# 2. 3 架运输直升机吊着机甲从屏幕外飞入 -> 到落点上空悬停 2.5s -> 钢索断开 -> 机甲砸地震波，直升机飞离
# 3. 吊运途中任意一根钢索被玩家近战/炸弹/远程击中（1 下即断），机甲歪着提前摔落并硬直 4 秒

signal drop_warning_started(drop_pos: Vector3)
signal carry_in_view(mech: PoliceMech)
signal cable_cut(mech: PoliceMech, cut_pos: Vector3)
signal mech_landed(mech: PoliceMech, land_pos: Vector3, was_cut: bool)

enum Phase {
	APPROACH,
	HOVER,
	FALLING,
	FLY_AWAY,
}


class CableTarget extends Node3D:
	var cable_index: int = 0
	var hp: int = 1
	var _owner_drop: MechDropship = null
	var _cut: bool = false

	func setup_target(p_owner: MechDropship, idx: int, p_hp: int) -> void:
		_owner_drop = p_owner
		cable_index = idx
		hp = maxi(1, p_hp)

	func _ready() -> void:
		add_to_group(&"mech_cables")

	func cut_by_player(hit_pos: Vector3, source_label: String) -> void:
		if _cut or not is_instance_valid(_owner_drop):
			return
		hp -= 1
		if hp <= 0:
			_cut = true
			_owner_drop._on_cable_cut(cable_index, hit_pos, source_label)


const HELI_OFFSETS: Array[Vector3] = [
	Vector3(-3.4, 8.6, 1.3),
	Vector3(3.4, 8.6, 1.3),
	Vector3(0.0, 9.1, -3.1),
]

var _mech: PoliceMech = null
var _drop_pos: Vector3 = Vector3.ZERO
var _start_pos: Vector3 = Vector3.ZERO
var _cur_carrier_xz: Vector3 = Vector3.ZERO
var _phase: int = Phase.APPROACH
var _phase_timer: float = 0.0
var _carry_view_emitted: bool = false
var _was_cable_cut: bool = false
var _fall_vel_y: float = 0.0
var _fall_tilt_deg: float = 0.0
var _rotor_sfx_timer: float = 0.0
var _siren_phase: float = 0.0

var _helis: Array[Node3D] = []
var _main_rotors: Array[Node3D] = []
var _tail_rotors: Array[Node3D] = []
var _strobe_reds: Array[StandardMaterial3D] = []
var _strobe_blues: Array[StandardMaterial3D] = []
var _cable_meshes: Array[MeshInstance3D] = []
var _cable_targets: Array[CableTarget] = []
var _heli_fly_dirs: Array[Vector3] = []

var _drop_shadow: MeshInstance3D = null
var _drop_warning_ring: PoliceMech.MechCircleWarning = null


func setup(p_mech: PoliceMech, p_drop_pos: Vector3) -> void:
	_mech = p_mech
	var gy: float = FX.sample_ground_y(p_drop_pos, Tuning.BLOCK_ROAD_Y)
	_drop_pos = Vector3(p_drop_pos.x, gy, p_drop_pos.z)
	# 从东北/西北侧屏幕外约 26m 飞进来，确保 52° 俯视角下全程清晰入画
	var approach_dir := Vector3(-0.78, 0.0, -0.62).normalized()
	_start_pos = _drop_pos + approach_dir * 26.0
	_cur_carrier_xz = _start_pos
	_phase = Phase.APPROACH
	_phase_timer = 0.0
	_was_cable_cut = false
	_carry_view_emitted = false

	_build_drop_markers()
	_build_transport_helicopters()
	_build_cables()
	_sync_carrier_positions(0.0)
	if is_instance_valid(_mech):
		_mech.set_carried_pose(0.0)
	drop_warning_started.emit(_drop_pos)


func _exit_tree() -> void:
	_clear_drop_markers()
	_clear_cables()


func get_drop_pos() -> Vector3:
	return _drop_pos


func is_carrying() -> bool:
	return _phase == Phase.APPROACH or _phase == Phase.HOVER


func get_carrier_ground_pos() -> Vector3:
	return Vector3(_cur_carrier_xz.x, _drop_pos.y, _cur_carrier_xz.z)


func _build_drop_markers() -> void:
	var vfx_layer: Node3D = FX.get_vfx_layer()
	var marker_parent: Node3D = vfx_layer if is_instance_valid(vfx_layer) else self

	# 巨大落点阴影
	_drop_shadow = MeshInstance3D.new()
	_drop_shadow.name = "MechDropShadow"
	_drop_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sp := PlaneMesh.new()
	sp.size = Vector2(Tuning.MECH_DROP_SLAM_RADIUS * 1.9, Tuning.MECH_DROP_SLAM_RADIUS * 1.9)
	_drop_shadow.mesh = sp
	var sm := StandardMaterial3D.new()
	sm.albedo_texture = ProcTextures.get_soft_shadow_texture()
	sm.albedo_color = Color(0.04, 0.04, 0.06, 0.85)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_drop_shadow.material_override = sm
	_drop_shadow.position = _drop_pos + Vector3(0.0, 0.032, 0.0)
	_drop_shadow.scale = Vector3(0.45, 1.0, 0.45)
	marker_parent.add_child(_drop_shadow)

	# 巨大落点红圈预警
	_drop_warning_ring = PoliceMech.MechCircleWarning.new()
	_drop_warning_ring.name = "MechDropWarnRing"
	_drop_warning_ring.position = _drop_pos + Vector3(0.0, 0.045, 0.0)
	_drop_warning_ring.setup_warning(
		Tuning.MECH_DROP_SLAM_RADIUS,
		Tuning.MECH_DROP_APPROACH_SEC + Tuning.MECH_DROP_HOVER_SEC,
		Palette.TANK_WARNING_RED
	)
	marker_parent.add_child(_drop_warning_ring)


func _clear_drop_markers() -> void:
	if is_instance_valid(_drop_shadow):
		_drop_shadow.queue_free()
	_drop_shadow = null
	if is_instance_valid(_drop_warning_ring):
		_drop_warning_ring.queue_free()
	_drop_warning_ring = null


func _build_transport_helicopters() -> void:
	_helis.clear()
	_main_rotors.clear()
	_tail_rotors.clear()
	_strobe_reds.clear()
	_strobe_blues.clear()
	_heli_fly_dirs.clear()

	var fly_dirs: Array[Vector3] = [
		Vector3(-0.92, 0.48, -0.35).normalized(),
		Vector3(0.92, 0.48, -0.35).normalized(),
		Vector3(0.0, 0.52, -0.88).normalized(),
	]

	for i: int in range(3):
		var heli := Node3D.new()
		heli.name = "TransportHeli_%d" % i
		add_child(heli)
		_helis.append(heli)
		_heli_fly_dirs.append(fly_dirs[i])

		# 和警用直升机同一套外观，换成没武器、带绞盘的运输型
		var v := HeliVisual.new()
		v.transport = true
		v.scale = Vector3.ONE * 0.9
		heli.add_child(v)
		v.build()
		_strobe_reds.append(v.siren_red)
		_strobe_blues.append(v.siren_blue)
		_main_rotors.append(v.main_rotor)
		_tail_rotors.append(v.tail_rotor)


func _build_cables() -> void:
	_clear_cables()
	var cable_mat := StandardMaterial3D.new()
	cable_mat.albedo_color = Color(0.88, 0.78, 0.28)
	cable_mat.metallic = 0.65
	cable_mat.roughness = 0.35
	cable_mat.emission_enabled = true
	cable_mat.emission = Color(0.95, 0.75, 0.22)
	cable_mat.emission_energy_multiplier = 0.9

	var hook_mat := StandardMaterial3D.new()
	hook_mat.albedo_color = Palette.PARRY_GOLD
	hook_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hook_mat.emission_enabled = true
	hook_mat.emission = Palette.PARRY_GOLD
	hook_mat.emission_energy_multiplier = 2.6

	for i: int in range(3):
		var c_inst := MeshInstance3D.new()
		c_inst.name = "HoistCable_%d" % i
		c_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.075
		cyl.bottom_radius = 0.075
		cyl.height = 1.0
		cyl.radial_segments = 8
		c_inst.mesh = cyl
		c_inst.material_override = cable_mat
		add_child(c_inst)
		_cable_meshes.append(c_inst)

		# 可打断钢索受击节点（带醒目金色锁扣环提示玩家可挥击/炸断）
		var tgt := CableTarget.new()
		tgt.name = "MechCableTarget_%d" % i
		tgt.setup_target(self, i, Tuning.MECH_DROP_CABLE_HP)
		var ring_m := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 0.28
		sph.height = 0.56
		ring_m.mesh = sph
		ring_m.material_override = hook_mat
		tgt.add_child(ring_m)
		add_child(tgt)
		_cable_targets.append(tgt)


func _clear_cables() -> void:
	for cm: MeshInstance3D in _cable_meshes:
		if is_instance_valid(cm):
			cm.queue_free()
	_cable_meshes.clear()
	for ct: CableTarget in _cable_targets:
		if is_instance_valid(ct):
			ct.queue_free()
	_cable_targets.clear()


func _on_cable_cut(idx: int, hit_pos: Vector3, _source_label: String) -> void:
	if _phase != Phase.APPROACH and _phase != Phase.HOVER:
		return
	_was_cable_cut = true
	SFX.play("metal_break", 2.2, 1.35)
	FX.spawn_sparks(hit_pos, Vector3.UP, 28, Palette.PARRY_GOLD)
	FX.add_trauma(0.55)
	FX.spawn_popup(_cur_carrier_xz + Vector3(0.0, 5.2, 0.0), "钢索断了!", true, Palette.PARRY_GOLD)

	# 断开全部钢索，机甲在当前位置歪着提前摔落
	_clear_cables()
	_clear_drop_markers()
	_drop_pos = Vector3(_cur_carrier_xz.x, FX.sample_ground_y(_cur_carrier_xz, Tuning.BLOCK_ROAD_Y), _cur_carrier_xz.z)
	_phase = Phase.FALLING
	_phase_timer = 0.0
	_fall_vel_y = -2.0
	_fall_tilt_deg = 22.0 if (idx % 2 == 0) else -22.0
	if is_instance_valid(_mech):
		_mech.set_carried_pose(_fall_tilt_deg)
		cable_cut.emit(_mech, hit_pos)


func _release_cables_normal() -> void:
	_was_cable_cut = false
	SFX.play("metal_hit", 1.2, 1.4)
	_clear_cables()
	_phase = Phase.FALLING
	_phase_timer = 0.0
	_fall_vel_y = -1.5
	_fall_tilt_deg = 0.0


func _process(delta: float) -> void:
	# 旋翼高速旋转 + 红蓝频闪
	for mr: Node3D in _main_rotors:
		if is_instance_valid(mr):
			mr.rotation.y += delta * 25.0
	for tr: Node3D in _tail_rotors:
		if is_instance_valid(tr):
			tr.rotation.x += delta * 34.0
	_siren_phase += delta * 6.5 * TAU
	var red_on: bool = sin(_siren_phase) >= 0.0
	for rm: StandardMaterial3D in _strobe_reds:
		rm.emission_energy_multiplier = 4.2 if red_on else 0.15
	for bm: StandardMaterial3D in _strobe_blues:
		bm.emission_energy_multiplier = 0.15 if red_on else 4.2


func _physics_process(delta: float) -> void:
	if RunState.run_ended:
		return

	_rotor_sfx_timer -= delta
	if _rotor_sfx_timer <= 0.0 and _phase != Phase.FLY_AWAY:
		_rotor_sfx_timer = 0.42
		SFX.play("heli_rotor", -6.0)

	_phase_timer += delta

	match _phase:
		Phase.APPROACH:
			var dur: float = maxf(Tuning.MECH_DROP_APPROACH_SEC, 0.5)
			var t: float = clampf(_phase_timer / dur, 0.0, 1.0)
			var ease_t: float = 1.0 - pow(1.0 - t, 2.5)
			_cur_carrier_xz = _start_pos.lerp(_drop_pos, ease_t)
			_sync_carrier_positions(t)
			if not _carry_view_emitted and t >= 0.62 and is_instance_valid(_mech):
				_carry_view_emitted = true
				carry_in_view.emit(_mech)
			if t >= 1.0:
				_phase = Phase.HOVER
				_phase_timer = 0.0

		Phase.HOVER:
			_cur_carrier_xz = _drop_pos
			_sync_carrier_positions(1.0)
			if not _carry_view_emitted and is_instance_valid(_mech):
				_carry_view_emitted = true
				carry_in_view.emit(_mech)
			if _phase_timer >= Tuning.MECH_DROP_HOVER_SEC:
				_release_cables_normal()

		Phase.FALLING:
			# 机甲重力下落砸地，同时 3 架运输直升机开始拉升飞离
			_move_helis_away(delta)
			if is_instance_valid(_mech):
				_fall_vel_y -= 28.0 * delta
				_mech.global_position.y += _fall_vel_y * delta
				if _was_cable_cut:
					_fall_tilt_deg = move_toward(_fall_tilt_deg, signf(_fall_tilt_deg) * 34.0, delta * 45.0)
					_mech.set_carried_pose(_fall_tilt_deg)
				if _mech.global_position.y <= _drop_pos.y:
					_clear_drop_markers()
					_mech.on_drop_landed(_was_cable_cut, _drop_pos)
					mech_landed.emit(_mech, _drop_pos, _was_cable_cut)
					_phase = Phase.FLY_AWAY
					_phase_timer = 0.0
			else:
				_phase = Phase.FLY_AWAY
				_phase_timer = 0.0

		Phase.FLY_AWAY:
			_move_helis_away(delta)
			if _phase_timer >= 3.5:
				queue_free()


func _sync_carrier_positions(approach_p: float) -> void:
	var sway_x: float = sin(_phase_timer * 2.4) * 0.35
	var sway_z: float = cos(_phase_timer * 2.0) * 0.25
	var base_gy: float = FX.sample_ground_y(_cur_carrier_xz, Tuning.BLOCK_ROAD_Y)
	var carry_h: float = lerpf(Tuning.MECH_DROP_CARRY_HEIGHT + 3.8, Tuning.MECH_DROP_CARRY_HEIGHT, approach_p)
	var mech_pos := Vector3(_cur_carrier_xz.x + sway_x * 0.5, base_gy + carry_h, _cur_carrier_xz.z + sway_z * 0.5)

	if is_instance_valid(_mech):
		_mech.global_position = mech_pos

	if is_instance_valid(_drop_shadow):
		var sh_sc: float = lerpf(0.45, 1.05, approach_p)
		_drop_shadow.scale = Vector3(sh_sc, 1.0, sh_sc)

	var move_yaw: float = atan2(_drop_pos.x - _start_pos.x, _drop_pos.z - _start_pos.z)
	for i: int in range(_helis.size()):
		var h: Node3D = _helis[i]
		if not is_instance_valid(h):
			continue
		var off: Vector3 = HELI_OFFSETS[i]
		h.global_position = Vector3(
			_cur_carrier_xz.x + off.x + sway_x,
			base_gy + carry_h + (off.y - 2.6),
			_cur_carrier_xz.z + off.z + sway_z
		)
		h.rotation = Vector3(deg_to_rad(10.0 if _phase == Phase.APPROACH else 2.0), move_yaw, deg_to_rad(sin(_phase_timer * 2.2 + float(i)) * 5.0))

		# 更新 3 根钢索从直升机机腹连到机甲顶部挂点
		if i < _cable_meshes.size() and is_instance_valid(_cable_meshes[i]) and is_instance_valid(_mech):
			var p_top: Vector3 = h.global_position + Vector3(0.0, -0.70, 0.0)
			var p_bot: Vector3 = _mech.get_hoist_anchor_world(i)
			_position_cylinder_between(_cable_meshes[i], p_top, p_bot)
			if i < _cable_targets.size() and is_instance_valid(_cable_targets[i]):
				_cable_targets[i].global_position = p_bot.lerp(p_top, 0.25)


func _move_helis_away(delta: float) -> void:
	for i: int in range(_helis.size()):
		var h: Node3D = _helis[i]
		if not is_instance_valid(h):
			continue
		var dir: Vector3 = _heli_fly_dirs[i]
		h.global_position += dir * (16.0 * delta)
		h.rotation.y = atan2(dir.x, dir.z)
		h.rotation.x = deg_to_rad(-16.0)


static func _position_cylinder_between(mesh_inst: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var vec: Vector3 = b - a
	var length: float = maxf(vec.length(), 0.05)
	var y_axis: Vector3 = vec / length
	var ref_v: Vector3 = Vector3.FORWARD if absf(y_axis.dot(Vector3.FORWARD)) < 0.94 else Vector3.RIGHT
	var x_axis: Vector3 = y_axis.cross(ref_v).normalized()
	var z_axis: Vector3 = x_axis.cross(y_axis).normalized()
	mesh_inst.global_transform = Transform3D(Basis(x_axis, y_axis * length, z_axis), (a + b) * 0.5)
