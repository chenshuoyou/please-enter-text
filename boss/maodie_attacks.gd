class_name MaodieAttacks
extends RefCounted
## 耄耋 Boss 招式预警、弹幕与冲击波组件（复用现有 ProcTextures、VFX3D、FX、projectiles 弹反组）

const WARN_RED := Color(0.95, 0.10, 0.16)
const LION_GOLD := Color(1.0, 0.78, 0.20)


## 招式 1 哈气冲击：地面红色扇形预警 + 由内向外充能填充
class ConeWarningNode extends DangerZone:
	var _duration: float = 0.6
	var _radius: float = 7.6
	var _half_rad: float = 0.66

	func setup_cone(p_radius: float, p_half_deg: float, p_dir_xz: Vector3, p_dur: float, p_color: Color = WARN_RED) -> void:
		_radius = maxf(p_radius, 1.0)
		_half_rad = deg_to_rad(clampf(p_half_deg, 10.0, 85.0))
		_duration = maxf(p_dur, 0.15)
		rotation = Vector3(0.0, atan2(p_dir_xz.x, p_dir_xz.z), 0.0)
		make(Shape.CONE, {"radius": _radius, "half_angle": _half_rad}, _duration, p_color)

	static func _build_sector_mesh(rad: float, half_rad: float, segs: int) -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i: int in range(segs):
			var a0: float = lerpf(-half_rad, half_rad, float(i) / float(segs))
			var a1: float = lerpf(-half_rad, half_rad, float(i + 1) / float(segs))
			st.add_vertex(Vector3.ZERO)
			st.add_vertex(Vector3(sin(a0) * rad, 0.0, cos(a0) * rad))
			st.add_vertex(Vector3(sin(a1) * rad, 0.0, cos(a1) * rad))
		return st.commit()

	static func _build_sector_rim_mesh(rad: float, half_rad: float, segs: int, w: float) -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var r_in: float = maxf(0.1, rad - w)
		# 外弧条
		for i: int in range(segs):
			var a0: float = lerpf(-half_rad, half_rad, float(i) / float(segs))
			var a1: float = lerpf(-half_rad, half_rad, float(i + 1) / float(segs))
			var p00 := Vector3(sin(a0) * r_in, 0.0, cos(a0) * r_in)
			var p01 := Vector3(sin(a0) * rad, 0.0, cos(a0) * rad)
			var p10 := Vector3(sin(a1) * r_in, 0.0, cos(a1) * r_in)
			var p11 := Vector3(sin(a1) * rad, 0.0, cos(a1) * rad)
			st.add_vertex(p00); st.add_vertex(p01); st.add_vertex(p11)
			st.add_vertex(p00); st.add_vertex(p11); st.add_vertex(p10)
		# 两条侧边线
		for side_s: float in [-1.0, 1.0]:
			var a: float = half_rad * side_s
			var fwd := Vector3(sin(a), 0.0, cos(a))
			var perp := Vector3(cos(a), 0.0, -sin(a)) * (w * 0.45)
			var q0 := -perp
			var q1 := perp
			var q2 := fwd * rad + perp
			var q3 := fwd * rad - perp
			st.add_vertex(q0); st.add_vertex(q1); st.add_vertex(q2)
			st.add_vertex(q0); st.add_vertex(q2); st.add_vertex(q3)
		return st.commit()


## 招式 2 圆头冲撞：地面直线冲锋跑道预警
class ChargeLineWarningNode extends DangerZone:
	var _duration: float = 0.72
	var _length: float = 13.5
	var _width: float = 2.3

	func setup_line(p_width: float, p_length: float, p_dir_xz: Vector3, p_dur: float) -> void:
		_width = maxf(p_width, 0.8)
		_length = maxf(p_length, 2.0)
		_duration = maxf(p_dur, 0.15)
		rotation = Vector3(0.0, atan2(p_dir_xz.x, p_dir_xz.z), 0.0)
		make(Shape.RECT, {"width": _width, "length": _length}, _duration, WARN_RED)


## 通用圆形预警圈（可选阴影扩散）
class BossCircleWarningNode extends DangerZone:
	var _duration: float = 0.85
	var _radius: float = 3.5
	var _shadow_mesh: MeshInstance3D = null

	func setup_circle(p_radius: float, p_dur: float, p_color: Color = WARN_RED, show_shadow: bool = false) -> void:
		_radius = maxf(p_radius, 0.6)
		_duration = maxf(p_dur, 0.15)
		make(Shape.DISC, {"radius": _radius}, _duration, p_color)

		if show_shadow:
			# 圆头陨落：地面越来越大的深色圆影
			_shadow_mesh = MeshInstance3D.new()
			_shadow_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var sp := PlaneMesh.new()
			sp.size = Vector2(_radius * 1.9, _radius * 1.9)
			_shadow_mesh.mesh = sp
			_shadow_mesh.position = Vector3(0.0, 0.024, 0.0)
			var smat := StandardMaterial3D.new()
			smat.albedo_texture = ProcTextures.get_landing_shadow_texture()
			smat.albedo_color = Color(0.04, 0.02, 0.04, 0.85)
			smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			smat.cull_mode = BaseMaterial3D.CULL_DISABLED
			_shadow_mesh.material_override = smat
			_shadow_mesh.scale = Vector3(0.22, 1.0, 0.22)
			add_child(_shadow_mesh)

	func _process(delta: float) -> void:
		super(delta)
		if _shadow_mesh != null:
			var p: float = clampf(_dz_age / _duration, 0.0, 1.0)
			var sh_sc: float = lerpf(0.22, 1.08, p * p)
			_shadow_mesh.scale = Vector3(sh_sc, 1.0, sh_sc)


class FurSpikeProjectile extends Node3D:
	var velocity: Vector3 = Vector3.ZERO
	var parried: bool = false
	var perfect_parry: bool = false
	var _age: float = 0.0
	var _max_lifetime: float = 2.8
	var _consumed: bool = false
	var _core_mat: StandardMaterial3D = null
	var _owner_boss: Node3D = null
	var _shard: MeshInstance3D = null

	func _ready() -> void:
		add_to_group(&"projectiles")

	func setup_spike(start_pos: Vector3, dir_xz: Vector3, speed: float, owner_boss: Node3D) -> void:
		_owner_boss = owner_boss
		var d := Vector3(dir_xz.x, 0.0, dir_xz.z)
		d = d.normalized() if d.length_squared() > 0.001 else Vector3(0.0, 0.0, 1.0)
		velocity = d * maxf(speed, 2.0)
		global_position = start_pos
		_build_mesh()
		_orient()

	func is_parried() -> bool:
		return parried

	func is_shell() -> bool:
		return false

	func is_net() -> bool:
		return false

	func parry(aim_dir_xz: Vector3, _aim_world_pos: Vector3, is_perfect: bool, _player_node: Node3D = null) -> void:
		if parried or _consumed:
			return
		parried = true
		perfect_parry = is_perfect
		_age = 0.0
		_max_lifetime = 2.4
		var d := Vector3(aim_dir_xz.x, 0.0, aim_dir_xz.z)
		if is_instance_valid(_owner_boss):
			var to_b := Vector3(_owner_boss.global_position.x - global_position.x, 0.0, _owner_boss.global_position.z - global_position.z)
			if to_b.length_squared() > 0.04:
				d = to_b.normalized()
		elif d.length_squared() < 0.001:
			d = -velocity.normalized()
		velocity = d.normalized() * (Tuning.MAODIE_FUR_SPIKE_SPEED * Tuning.PARRY_SPEED_MULT)
		if _core_mat != null:
			_core_mat.albedo_color = Palette.PARRY_PERFECT_GOLD if is_perfect else Palette.PARRY_GOLD
			_core_mat.emission = Palette.PARRY_GOLD
			_core_mat.emission_energy_multiplier = 6.0
		_orient()

	func _build_mesh() -> void:
		# 尖锐的猫毛针刺造型（双锥/棱柱 + 红黑配色）
		var spike := MeshInstance3D.new()
		spike.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cone := CylinderMesh.new()
		cone.top_radius = 0.015
		cone.bottom_radius = 0.14
		cone.height = 1.15
		cone.radial_segments = 6
		spike.mesh = cone
		spike.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
		_core_mat = StandardMaterial3D.new()
		_core_mat.albedo_color = Color(0.96, 0.16, 0.18)
		_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_core_mat.emission_enabled = true
		_core_mat.emission = Color(1.0, 0.24, 0.14)
		_core_mat.emission_energy_multiplier = 4.2
		spike.material_override = _core_mat
		add_child(spike)

		spike.visible = false
		_shard = HeroFx.trail(self, "cat", 6)
		HeroFx.param(_shard, "needle", 1.0)

	func _orient() -> void:
		if not is_inside_tree() or velocity.length_squared() < 0.001:
			return
		var fwd: Vector3 = velocity.normalized()
		look_at(global_position + fwd, Vector3.UP)
		if is_instance_valid(_shard):
			HeroFx.place_trail(_shard, global_position + fwd * 0.9, fwd, 2.1, 0.46)

	func _physics_process(delta: float) -> void:
		if Time.get_ticks_msec() < int(get_meta("sage_slow_until", 0)):
			delta *= Tuning.TEXTBOOK_GIFT_TIME_MULT
		if _consumed or RunState.run_ended:
			if not _consumed:
				_consumed = true
				queue_free()
			return
		_age += delta
		if _age >= _max_lifetime:
			_consumed = true
			queue_free()
			return

		var prev_pos: Vector3 = global_position
		var next_pos: Vector3 = prev_pos + velocity * delta
		var dir_xz := Vector3(velocity.x, 0.0, velocity.z).normalized()

		if parried:
			for b_node: Node in get_tree().get_nodes_in_group(&"maodie_boss"):
				if not is_instance_valid(b_node) or not (b_node is Node3D):
					continue
				if b_node.has_method("is_defeated") and bool(b_node.call("is_defeated")):
					continue
				var b3d: Node3D = b_node as Node3D
				var d_xz: float = Vector2(next_pos.x - b3d.global_position.x, next_pos.z - b3d.global_position.z).length()
				if d_xz <= Tuning.MAODIE_HIT_RADIUS + 0.55:
					if b3d.has_method("take_damage"):
						b3d.call("take_damage", Tuning.MAODIE_FUR_PARRY_DAMAGE, dir_xz, next_pos, "弹反猫毛刺", perfect_parry)
					FX.spawn_sparks(next_pos, -dir_xz, 18, Palette.PARRY_GOLD)
					_consumed = true
					queue_free()
					return
		else:
			for pl_node: Node in get_tree().get_nodes_in_group(&"player"):
				if not is_instance_valid(pl_node) or not (pl_node is Node3D):
					continue
				var pl: Node3D = pl_node as Node3D
				var p_ctr: Vector3 = pl.global_position + Vector3(0.0, 0.95, 0.0)
				var d_xz: float = Vector2(next_pos.x - p_ctr.x, next_pos.z - p_ctr.z).length()
				var dy: float = absf(next_pos.y - p_ctr.y)
				if d_xz <= Tuning.PLAYER_RADIUS + 0.34 and dy <= 1.25:
					if pl.has_method("take_damage"):
						var hit_ok: Variant = pl.call("take_damage", Tuning.MAODIE_FUR_SPIKE_DAMAGE, prev_pos, 0.0, 0.0, 1.0, false, "maodie_fur")
						if hit_ok is bool and bool(hit_ok):
							FX.spawn_sparks(next_pos, -dir_xz, 10, WARN_RED)
							_consumed = true
							queue_free()
							return
						# 若玩家处于闪避无敌帧，则允许毛刺直接穿身而过，体现“可以闪避穿过”！

		# 撞墙销毁
		var w3d: World3D = get_world_3d()
		if w3d != null and prev_pos.distance_squared_to(next_pos) > 0.0001:
			var q := PhysicsRayQueryParameters3D.create(prev_pos, next_pos, 1)
			q.collide_with_areas = false
			q.collide_with_bodies = true
			var hit: Dictionary = w3d.direct_space_state.intersect_ray(q)
			if not hit.is_empty():
				FX.spawn_sparks(hit["position"] as Vector3, -dir_xz, 6, WARN_RED)
				_consumed = true
				queue_free()
				return

		global_position = next_pos
		_orient()


## 招式 6 双王咆哮：360° 扩散环形冲击波（贴在环带上且未腾空/未闪避无敌才扣血）
class RoarShockwaveRing extends Node3D:
	var _radius: float = 1.0
	var _max_radius: float = 12.0
	var _speed: float = 10.5
	var _band: float = 1.15
	var _damage: int = 12
	var _col: Color = WARN_RED
	var _hit_player: bool = false
	var _ring_mesh: MeshInstance3D = null
	var _crown: MeshInstance3D = null

	func setup_wave(p_origin: Vector3, p_max_r: float, p_speed: float, p_band: float, p_dmg: int, p_color: Color) -> void:
		var gy: float = FX.sample_ground_y(p_origin, 0.0)
		global_position = Vector3(p_origin.x, gy + 0.14, p_origin.z)
		_radius = 1.1
		_max_radius = maxf(p_max_r, 3.0)
		_speed = maxf(p_speed, 2.0)
		_band = maxf(p_band, 0.4)
		_damage = maxi(p_dmg, 1)
		_col = p_color

		var which: String = "gold" if _col.g > 0.5 else "cat"
		_ring_mesh = HeroFx.patch(self, 0, _radius, 3.2, which)
		HeroFx.param(_ring_mesh, "thick", 0.34)
		_crown = HeroFx.crown(self, _max_radius, which)

	func _physics_process(delta: float) -> void:
		if Time.get_ticks_msec() < int(get_meta("sage_slow_until", 0)):
			delta *= Tuning.TEXTBOOK_GIFT_TIME_MULT
		if RunState.run_ended:
			queue_free()
			return
		_radius += _speed * delta
		if _radius >= _max_radius:
			queue_free()
			return

		var t: float = clampf(_radius / _max_radius, 0.0, 1.0)
		_ring_mesh.scale = Vector3(_radius, 1.0, _radius)
		HeroFx.param(_ring_mesh, "progress", t * 0.75)
		_crown.scale = Vector3(_radius * 0.92, 1.9, _radius * 0.92)
		HeroFx.param(_crown, "progress", 0.16 + t * 0.62)

		if not _hit_player:
			for pl_node: Node in get_tree().get_nodes_in_group(&"player"):
				if not is_instance_valid(pl_node) or not (pl_node is Node3D):
					continue
				var pl: Node3D = pl_node as Node3D
				# 炸弹跳腾空可跳过环形冲击波
				if pl.has_method("is_airborne") and bool(pl.call("is_airborne")):
					continue
				var to_p := Vector3(pl.global_position.x - global_position.x, 0.0, pl.global_position.z - global_position.z)
				var d: float = to_p.length()
				if absf(d - _radius) <= _band:
					if pl.has_method("take_damage"):
						var ok: Variant = pl.call("take_damage", _damage, global_position, 0.0, 0.0, 1.0, false, "maodie_roar")
						if ok is bool and bool(ok):
							_hit_player = true
							var push_d: Vector3 = to_p.normalized() if d > 0.05 else Vector3.RIGHT
							if pl.has_method("apply_external_knockback"):
								pl.call("apply_external_knockback", push_d, 3.2, 0.24)
							FX.spawn_sparks(pl.global_position + Vector3(0.0, 0.9, 0.0), push_d, 14, _col)
							break


## 招式 1 哈气扇形视觉气浪爆发（3D 贴地扇形冲击波迅速外推淡出）
class HissWaveVisual extends Node3D:
	func setup_wave(p_pos: Vector3, p_dir_xz: Vector3, p_radius: float, p_half_deg: float) -> void:
		var at := Vector3(p_pos.x, FX.sample_ground_y(p_pos, 0.0), p_pos.z)
		var layer: Node3D = get_parent() as Node3D
		var half: float = deg_to_rad(p_half_deg)
		for i: int in range(3): # 一层一层往外推的气浪，不再是贴地红扇子
			HeroFx.shell(layer, at + Vector3.UP * 0.1, p_radius * 1.04, p_dir_xz, half, 2.5 - 0.35 * float(i), 0.42, 0.055 * float(i), "cat")
		HeroFx.ring(layer, at, p_radius * 1.04, p_dir_xz, half, 0.40, 0.0, 0.40, 0.10, "cat")
		HeroFx.needles(layer, at + Vector3.UP * 1.4, 10, 0.8, p_radius * 0.95, 0.34, 0.26, true, p_dir_xz, half * 0.9, "cat", 0.12)
		queue_free.call_deferred()


## 二阶段哈气·烈焰：扫射中的扇形烈焰视觉束（炽橙红底盘 + 跳动立体火舌）
class FlameConeVisual extends Node3D:
	var _radius: float = 8.4
	var _half_rad: float = 0.38
	var _fan: MeshInstance3D = null
	var _fl: HeroFx.Flames = null
	var _acc: float = 0.0

	func setup_flame_cone(p_origin: Vector3, p_dir_xz: Vector3, p_radius: float, p_half_deg: float) -> void:
		_radius = maxf(p_radius, 2.0)
		_half_rad = deg_to_rad(clampf(p_half_deg, 10.0, 65.0))
		_fan = HeroFx.patch(self, 4, _radius, _half_rad, "cat")
		_fan.position.y = 0.10
		_fan.rotation.y = -PI * 0.5 # 扇面画在 +X，本节点朝 +Z
		_fl = HeroFx.Flames.make(FX.get_vfx_layer(), 90, "fire", 7)
		_fl.hold = self
		set_pose(p_origin, p_dir_xz)

	func set_pose(p_origin: Vector3, p_dir_xz: Vector3) -> void:
		var gy: float = FX.sample_ground_y(p_origin, 0.0)
		global_position = Vector3(p_origin.x, gy + 0.05, p_origin.z)
		rotation = Vector3(0.0, atan2(p_dir_xz.x, p_dir_xz.z), 0.0)

	func _process(delta: float) -> void:
		if not is_instance_valid(_fl):
			return
		_acc += delta * 95.0
		while _acc >= 1.0: # 从嘴边喷出去，越远越大
			_acc -= 1.0
			var d: Vector3 = global_basis.z.rotated(Vector3.UP, randf_range(-1.0, 1.0) * _half_rad * 0.85)
			var k: float = randf()
			_fl.add(global_position + d * _radius * (0.12 + 0.45 * k) + Vector3.UP * randf_range(0.3, 1.1), d * _radius * 1.5 + Vector3.UP * 0.8, lerpf(1.0, 2.4, k), 0.34)


## 二阶段哈气·烈焰：沿途地面火焰池（复用燃烧瓶火焰池视觉与灼烧机制）
class MaodieFirePoolNode extends Node3D:
	var _age: float = 0.0
	var _duration: float = 2.6
	var _radius: float = 1.9
	var _dps: float = 6.0
	var _tick_timer: float = 0.12
	var _fx_timer: float = 0.0
	var _disc: MeshInstance3D = null
	var _fl: HeroFx.Flames = null

	func setup_pool(p_pos: Vector3, p_radius: float, p_dur: float, p_dps: float) -> void:
		var gy: float = FX.sample_ground_y(p_pos, 0.0)
		global_position = Vector3(p_pos.x, gy + 0.03, p_pos.z)
		_radius = maxf(p_radius, 0.9)
		_duration = maxf(p_dur, 0.6)
		_dps = maxf(p_dps, 1.0)

		_disc = HeroFx.patch(self, 5, _radius, 3.2, "cat")
		_fl = HeroFx.Flames.make(FX.get_vfx_layer(), 24, "fire", 6)
		_fl.hold = self

	func _process(delta: float) -> void:
		if RunState.run_ended:
			queue_free()
			return
		_age += delta
		if _age >= _duration:
			queue_free()
			return
		var fade: float = clampf((_duration - _age) / 0.55, 0.0, 1.0)
		HeroFx.param(_disc, "progress", minf(_age * 6.0, 1.0) * fade)
		_fx_timer -= delta
		if _fx_timer <= 0.0 and is_instance_valid(_fl):
			_fx_timer = 0.055
			var a: float = randf() * TAU
			_fl.add(global_position + Vector3(cos(a), 0.0, sin(a)) * _radius * sqrt(randf()) * 0.78, Vector3.UP * 0.7, (0.9 + _radius * 0.32) * fade, 0.46)

		_tick_timer -= delta
		if _tick_timer <= 0.0:
			_tick_timer = 0.50
			_tick_burn()

	func _tick_burn() -> void:
		for pl_node: Node in get_tree().get_nodes_in_group(&"player"):
			if not is_instance_valid(pl_node) or not (pl_node is Node3D):
				continue
			var pl: Node3D = pl_node as Node3D
			if pl.has_method("is_airborne") and bool(pl.call("is_airborne")):
				continue
			var d_xz: float = Vector2(pl.global_position.x - global_position.x, pl.global_position.z - global_position.z).length()
			if d_xz <= _radius + Tuning.PLAYER_RADIUS * 0.4:
				var dmg: int = maxi(1, int(roundf(_dps * 0.50)))
				if pl.has_method("take_damage"):
					var ok: Variant = pl.call("take_damage", dmg, global_position, 0.0, 0.0, 1.0, false, "maodie_flame")
					if ok is bool and bool(ok):
						FX.spawn_fire_puff(pl.global_position + Vector3(0.0, 0.65, 0.0), 0.7)
				break


## 辅助静态工厂：生成猩红/金色扩散冲击波环（复用 VFX3D.ExpandingRingNode）
static func spawn_boss_ring(world_pos: Vector3, max_radius: float, col: Color = WARN_RED, dur: float = 0.36) -> void:
	var vfx_layer: Node3D = FX.get_vfx_layer()
	if not is_instance_valid(vfx_layer):
		return
	var gy: float = FX.sample_ground_y(world_pos, 0.0)
	var which: String = "jade" if col.g > col.r else ("gold" if col.g > 0.5 else "cat")
	HeroFx.shock(vfx_layer, Vector3(world_pos.x, gy, world_pos.z), max_radius, dur * 1.25, 1.2 + max_radius * 0.12, which)
