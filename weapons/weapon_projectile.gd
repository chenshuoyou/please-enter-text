class_name WeaponProjectile
extends Node3D

# 玩家武器投射物与飞行物统一载体（M4-3）：
# - KIND_NAIL：钉枪钢钉（概率钉墙、5级穿透、进化“霰钉”撞墙散射4枚金钉）
# - KIND_PELLET：霰弹枪弹丸（超远击退、5级破盾、进化“一发入魂”第5发爆炸弹）
# - KIND_ROCKET：火箭筒火箭弹（撞物复用大爆炸、进化“烟花筒”分裂6发彩色烟花小火箭）
# - KIND_CHAIR：回旋椅子（3D旋转椅子飞出折返、去回两段撞击、进化“追踪飞椅”自动索敌连撞）
# - KIND_SWORD_WAVE：进化武士刀“村雨”穿透弯月剑气

const KIND_NAIL: int = 0
const KIND_PELLET: int = 1
const KIND_ROCKET: int = 2
const KIND_CHAIR: int = 3
const KIND_SWORD_WAVE: int = 4

var kind: int = KIND_NAIL
var weapon_id: String = "nailgun"
var weapon_level: int = 1
var evolved: bool = false
var owner_player: Node3D = null

var velocity: Vector3 = Vector3.ZERO
var speed: float = 20.0
var damage: int = 1
var wall_mult: float = 1.0
var kb_mult: float = 1.0
var max_range: float = 15.0
var pierce_left: int = 0
var is_heavy_wall: bool = false
var break_shield: bool = false
var is_explosive_slug: bool = false
var blast_radius: float = 3.2
var is_scatter_child: bool = false
var is_firework_child: bool = false
var firework_color: Color = Palette.WEAPON_FIREWORK_A
var custom_wave_color: Color = Color.TRANSPARENT
var custom_hit_popup: String = ""

var _traveled: float = 0.0
var _age: float = 0.0
var _max_lifetime: float = 4.0
var _consumed: bool = false
var _hit_ids: Dictionary = {}
var _trail_timer: float = 0.0
var _spin_root: Node3D = null
var _split_ready: bool = false # 分裂词条：消失时分成几枚小的
var _split_back: bool = false # 撞墙时朝反方向弹开
var _pierce_gain: float = 1.0

# 回旋椅子专用状态
var _chair_returning: bool = false
var _hover_t: float = 0.0 # 原地打转还剩多久
var _hovered: bool = false
var _hover_hit: float = 0.0
var _chair_homing_hits_left: int = 0
var _chair_target_cop: Node3D = null


func setup_projectile(cfg: Dictionary) -> void:
	kind = int(cfg.get("kind", KIND_NAIL))
	weapon_id = String(cfg.get("weapon_id", "nailgun"))
	weapon_level = int(cfg.get("level", 1))
	evolved = bool(cfg.get("evolved", false))
	owner_player = cfg.get("owner", null) as Node3D

	var start_pos: Vector3 = cfg.get("start_pos", Vector3.ZERO) as Vector3
	var dir: Vector3 = cfg.get("dir", Vector3(0.0, 0.0, -1.0)) as Vector3
	dir.y = 0.0
	dir = dir.normalized() if dir.length_squared() > 0.0001 else Vector3(0.0, 0.0, -1.0)

	speed = float(cfg.get("speed", 20.0))
	damage = maxi(1, int(cfg.get("damage", 1)))
	wall_mult = float(cfg.get("wall_mult", 1.0))
	kb_mult = float(cfg.get("kb_mult", 1.0))
	max_range = float(cfg.get("max_range", 15.0))
	pierce_left = int(cfg.get("pierce", 0))
	is_heavy_wall = bool(cfg.get("is_heavy_wall", false))
	if not bool(cfg.get("is_split_child", false)) and not bool(cfg.get("is_scatter_child", false)) and not bool(cfg.get("is_firework_child", false)) and kind != KIND_CHAIR and kind != KIND_SWORD_WAVE:
		_split_ready = WeaponMods.has(weapon_id, "split")
		if WeaponMods.has(weapon_id, "pierce") and kind != KIND_ROCKET:
			pierce_left += Tuning.UPT_PIERCE_ADD
			_pierce_gain = Tuning.UPT_PIERCE_GAIN
	break_shield = bool(cfg.get("break_shield", false))
	is_explosive_slug = bool(cfg.get("is_explosive_slug", false))
	blast_radius = float(cfg.get("blast_radius", Tuning.WEAPON_ROCKET_BLAST_RADIUS))
	is_scatter_child = bool(cfg.get("is_scatter_child", false))
	is_firework_child = bool(cfg.get("is_firework_child", false))
	firework_color = cfg.get("firework_color", Palette.WEAPON_FIREWORK_A) as Color
	custom_wave_color = cfg.get("custom_wave_color", Color.TRANSPARENT) as Color
	custom_hit_popup = String(cfg.get("custom_hit_popup", ""))

	velocity = dir * speed
	global_position = start_pos
	_traveled = 0.0
	_age = 0.0
	_consumed = false
	_hit_ids.clear()
	_chair_returning = false
	_chair_homing_hits_left = Tuning.WEAPON_CHAIR_EVO_HOMING_HITS if (kind == KIND_CHAIR and evolved) else 0
	_chair_target_cop = null
	_max_lifetime = 5.0 if kind == KIND_CHAIR else clampf(max_range / maxf(speed, 1.0) + 0.6, 0.5, 4.5)

	if kind == KIND_ROCKET:
		add_to_group(&"player_rockets")
	_build_visuals()
	_orient_along_velocity()


func _build_visuals() -> void:
	var gold_col: Color = Palette.WEAPON_EVOLVED_GOLD
	var glow_col: Color = Palette.WEAPON_EVOLVED_GLOW

	match kind:
		KIND_NAIL:
			var nail_mesh := MeshInstance3D.new()
			nail_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.025
			cyl.bottom_radius = 0.042
			cyl.height = 0.44
			cyl.radial_segments = 6
			nail_mesh.mesh = cyl
			nail_mesh.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
			var mat := StandardMaterial3D.new()
			mat.albedo_color = gold_col if (evolved or is_scatter_child) else Palette.WEAPON_NAIL_STEEL
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.emission_enabled = true
			mat.emission = glow_col if (evolved or is_scatter_child) else Palette.WEAPON_NAILGUN_BODY
			mat.emission_energy_multiplier = 3.6 if (evolved or is_scatter_child) else 2.4
			nail_mesh.material_override = mat
			add_child(nail_mesh)

		KIND_PELLET:
			var pel := MeshInstance3D.new()
			pel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var sph := SphereMesh.new()
			var r: float = 0.14 if is_explosive_slug else 0.075
			sph.radius = r
			sph.height = r * 2.0
			sph.radial_segments = 8
			sph.rings = 4
			pel.mesh = sph
			var mat := StandardMaterial3D.new()
			var pcol: Color = Palette.EXPLOSION_FIRE if is_explosive_slug else (gold_col if evolved else Palette.SPARK)
			mat.albedo_color = pcol
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.emission_enabled = true
			mat.emission = pcol
			mat.emission_energy_multiplier = 5.4 if is_explosive_slug else 3.6
			pel.material_override = mat
			add_child(pel)

		KIND_ROCKET:
			var sc: float = 0.65 if is_firework_child else 1.0
			var body := MeshInstance3D.new()
			body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.11 * sc
			cyl.bottom_radius = 0.11 * sc
			cyl.height = 0.62 * sc
			cyl.radial_segments = 10
			body.mesh = cyl
			body.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
			var bmat := StandardMaterial3D.new()
			bmat.albedo_color = firework_color if is_firework_child else (gold_col if evolved else Palette.WEAPON_ROCKET_TUBE)
			bmat.emission_enabled = is_firework_child or evolved
			bmat.emission = firework_color if is_firework_child else gold_col
			bmat.emission_energy_multiplier = 3.2 if is_firework_child else 1.5
			body.material_override = bmat
			add_child(body)

			var nose := MeshInstance3D.new()
			nose.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var cone := CylinderMesh.new()
			cone.top_radius = 0.01
			cone.bottom_radius = 0.12 * sc
			cone.height = 0.24 * sc
			cone.radial_segments = 10
			nose.mesh = cone
			nose.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
			nose.position = Vector3(0.0, 0.0, -0.40 * sc)
			var nmat := StandardMaterial3D.new()
			nmat.albedo_color = firework_color if is_firework_child else Palette.WEAPON_ROCKET_WARHEAD
			nmat.emission_enabled = true
			nmat.emission = nmat.albedo_color
			nmat.emission_energy_multiplier = 2.8
			nose.material_override = nmat
			add_child(nose)

		KIND_CHAIR:
			_spin_root = Node3D.new()
			add_child(_spin_root)
			var sc: float = 1.24 if weapon_level >= 3 else 1.0
			if evolved:
				sc *= 1.12
			var cmat := StandardMaterial3D.new()
			cmat.albedo_color = gold_col if evolved else Palette.WEAPON_CHAIR_WOOD
			cmat.roughness = 0.45 if evolved else 0.72
			if evolved:
				cmat.emission_enabled = true
				cmat.emission = gold_col
				cmat.emission_energy_multiplier = 1.6
			ProcTextures.apply_outline(cmat, true)

			var seat := MeshInstance3D.new()
			var sb := BoxMesh.new()
			sb.size = Vector3(0.54, 0.08, 0.54) * sc
			seat.mesh = sb
			seat.material_override = cmat
			_spin_root.add_child(seat)

			var back := MeshInstance3D.new()
			var bb := BoxMesh.new()
			bb.size = Vector3(0.54, 0.52, 0.08) * sc
			back.mesh = bb
			back.position = Vector3(0.0, 0.28 * sc, 0.23 * sc)
			back.material_override = cmat
			_spin_root.add_child(back)

			for lx: float in [-0.21, 0.21]:
				for lz: float in [-0.21, 0.21]:
					var leg := MeshInstance3D.new()
					var lb := BoxMesh.new()
					lb.size = Vector3(0.07, 0.40, 0.07) * sc
					leg.mesh = lb
					leg.position = Vector3(lx * sc, -0.22 * sc, lz * sc)
					leg.material_override = cmat
					_spin_root.add_child(leg)

		KIND_SWORD_WAVE:
			var wave := MeshInstance3D.new()
			wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var box := BoxMesh.new()
			box.size = Vector3(2.1, 0.14, 0.42)
			wave.mesh = box
			var wave_col: Color = custom_wave_color if custom_wave_color.a > 0.01 else (gold_col if evolved else Palette.WEAPON_KATANA_BLADE)
			var wmat := StandardMaterial3D.new()
			wmat.albedo_color = Color(wave_col.r, wave_col.g, wave_col.b, 0.92)
			wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			wmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			wmat.emission_enabled = true
			wmat.emission = wave_col
			wmat.emission_energy_multiplier = 5.0
			wave.material_override = wmat
			add_child(wave)


func _orient_along_velocity() -> void:
	if not is_inside_tree() or velocity.length_squared() < 0.0001:
		return
	var fwd: Vector3 = velocity.normalized()
	var up_ref: Vector3 = Vector3.UP if absf(fwd.dot(Vector3.UP)) < 0.96 else Vector3.FORWARD
	look_at(global_position + fwd, up_ref)


func _physics_process(delta: float) -> void:
	var milk_boss := get_tree().get_first_node_in_group("nailong_boss")
	if is_instance_valid(milk_boss) and milk_boss.get("form") == 1:
		delta *= Tuning.NAILONG_CALM_MULT
	if _consumed or RunState.run_ended:
		if RunState.run_ended and not _consumed:
			_consumed = true
			queue_free()
		return

	_age += delta
	if _age >= _max_lifetime:
		if kind == KIND_ROCKET or is_explosive_slug:
			_trigger_blast(global_position)
		else:
			_consumed = true
			queue_free()
		return

	var prev_pos: Vector3 = global_position

	# 回旋椅子轨迹控制：去程 -> 追踪弹跳（进化）-> 返航回玩家手中
	if kind == KIND_CHAIR:
		if _spin_root != null:
			_spin_root.rotation.y += delta * 18.0
		if _chair_returning:
			if not is_instance_valid(owner_player):
				_consumed = true
				queue_free()
				return
			var target_back: Vector3 = owner_player.global_position + Vector3(0.0, 0.95, 0.0)
			var to_p := Vector3(target_back.x - global_position.x, 0.0, target_back.z - global_position.z)
			var dist_p: float = to_p.length()
			if dist_p <= 0.95:
				if WeaponMods.has(weapon_id, "catch"):
					owner_player.catch_weapon(weapon_id)
				_consumed = true
				queue_free()
				return
			velocity = (to_p / dist_p) * (speed * 1.18)
		elif _hover_t > 0.0:
			# 原地打转：绕小圈，每 0.2 秒重新算一轮命中
			_hover_t -= delta
			_hover_hit -= delta
			velocity = velocity.normalized().rotated(Vector3.UP, delta * 14.0) * 5.0
			if _hover_hit <= 0.0:
				_hover_hit = 0.2
				_hit_ids.clear()
			if _hover_t <= 0.0:
				_chair_returning = true
				_hit_ids.clear()
		else:
			if evolved and _chair_homing_hits_left > 0:
				_update_chair_homing(delta)
			if _traveled >= max_range:
				_turn_chair_back()

	var step_vec: Vector3 = velocity * delta
	var next_pos: Vector3 = prev_pos + step_vec
	_traveled += step_vec.length()

	# 尾迹特效
	_trail_timer -= delta
	if _trail_timer <= 0.0:
		if kind == KIND_ROCKET:
			_trail_timer = 0.045
			var tail_col: Color = firework_color if is_firework_child else Palette.EXPLOSION_FIRE
			FX.spawn_sparks(global_position, -velocity.normalized(), 3, tail_col)
			if not is_firework_child:
				FX.spawn_smoke(global_position, 1)
		elif kind == KIND_SWORD_WAVE:
			_trail_timer = 0.04
			var w_tail_col: Color = custom_wave_color if custom_wave_color.a > 0.01 else Palette.WEAPON_EVOLVED_GOLD
			FX.spawn_sparks(global_position, -velocity.normalized(), 4, w_tail_col)
		elif kind == KIND_CHAIR and evolved:
			_trail_timer = 0.06
			FX.spawn_sparks(global_position, Vector3.UP, 3, Palette.WEAPON_EVOLVED_GOLD)

	_check_hits(prev_pos, next_pos)
	if _consumed:
		_maybe_split()

	if not _consumed:
		global_position = next_pos
		if kind != KIND_CHAIR:
			_orient_along_velocity()
		if kind != KIND_CHAIR and _traveled >= max_range:
			if kind == KIND_ROCKET or is_explosive_slug:
				_trigger_blast(global_position)
			else:
				_consumed = true
				queue_free()
			_maybe_split()
		elif absf(global_position.x) > Tuning.CITY_HALF_WIDTH + 4.0 or absf(global_position.z) > Tuning.CITY_HALF_DEPTH + 4.0:
			_consumed = true
			queue_free()


func _use_pierce() -> void:
	pierce_left -= 1
	if _pierce_gain > 1.0:
		var up: float = float(damage) * _pierce_gain
		damage = floori(up) + int(randf() < up - floorf(up))


func _maybe_split() -> void:
	var parent_3d: Node3D = get_parent() as Node3D
	if not _split_ready or RunState.run_ended or not is_instance_valid(parent_3d):
		return
	_split_ready = false
	if is_instance_valid(WeaponMods.current):
		WeaponMods.current._count("split")
	var fwd: Vector3 = velocity.normalized() * (-1.0 if _split_back else 1.0)
	var cnt: int = Tuning.UPT_SPLIT_PELLETS if kind == KIND_PELLET else Tuning.UPT_SPLIT_COUNT
	for i: int in range(cnt):
		var ndir: Vector3 = fwd.rotated(Vector3.UP, lerpf(-0.55, 0.55, float(i) / float(maxi(cnt - 1, 1))))
		var child: WeaponProjectile = (get_script() as GDScript).new() as WeaponProjectile
		parent_3d.add_child(child)
		child.setup_projectile({
			"kind": kind, "weapon_id": weapon_id, "level": weapon_level, "evolved": false, "owner": owner_player,
			"start_pos": global_position + ndir * 0.2, "dir": ndir, "speed": speed * 0.85,
			"damage": maxi(1, roundi(float(damage) * Tuning.UPT_SPLIT_RATIO)), "wall_mult": wall_mult, "kb_mult": kb_mult * 0.5,
			"max_range": Tuning.UPT_SPLIT_RANGE, "break_shield": break_shield, "is_split_child": true,
			"is_firework_child": kind == KIND_ROCKET, "blast_radius": Tuning.WEAPON_ROCKET_EVO_SUB_RADIUS,
		})
		child._hit_ids = _hit_ids.duplicate()


func _update_chair_homing(delta: float) -> void:
	if not is_instance_valid(_chair_target_cop) or _hit_ids.has(_chair_target_cop.get_instance_id()) or (_chair_target_cop.has_method("is_dead") and bool(_chair_target_cop.call("is_dead"))):
		_chair_target_cop = _find_nearest_unhit_cop(global_position, 12.0)
	if is_instance_valid(_chair_target_cop):
		var to_c := Vector3(_chair_target_cop.global_position.x - global_position.x, 0.0, _chair_target_cop.global_position.z - global_position.z)
		if to_c.length_squared() > 0.04:
			var desired: Vector3 = to_c.normalized() * speed
			velocity = velocity.lerp(desired, clampf(delta * 9.5, 0.0, 1.0))
			if velocity.length_squared() > 0.01:
				velocity = velocity.normalized() * speed


func _find_nearest_unhit_cop(from_pos: Vector3, max_d: float) -> Node3D:
	var best: Node3D = null
	var best_d2: float = max_d * max_d
	for node: Node in get_tree().get_nodes_in_group(&"police"):
		if not is_instance_valid(node) or not (node is Node3D):
			continue
		if _hit_ids.has(node.get_instance_id()):
			continue
		if node.has_method("is_dead") and bool(node.call("is_dead")):
			continue
		var n3: Node3D = node as Node3D
		var d2: float = n3.global_position.distance_squared_to(from_pos)
		if d2 < best_d2:
			best_d2 = d2
			best = n3
	return best


func _check_hits(prev_pos: Vector3, next_pos: Vector3) -> void:
	var dir_xz := Vector3(velocity.x, 0.0, velocity.z)
	dir_xz = dir_xz.normalized() if dir_xz.length_squared() > 0.0001 else Vector3(0.0, 0.0, -1.0)
	var hit_rad: float = 0.95 if kind == KIND_SWORD_WAVE else (0.72 if kind == KIND_CHAIR else (0.52 if kind == KIND_ROCKET else 0.40))

	# 0.8 医疗兵担架独立受击盒（打中担架伤员摔落）
	for st_v: Variant in get_tree().get_nodes_in_group(&"stretcher_hitboxes").duplicate():
		if _consumed:
			return
		if not is_instance_valid(st_v) or not (st_v is Node3D):
			continue
		var st3d: Node3D = st_v as Node3D
		var st_id: int = st3d.get_instance_id()
		if _hit_ids.has(st_id):
			continue
		var seg_st: Vector3 = _closest_point_on_seg(st3d.global_position, prev_pos, next_pos)
		if Vector2(seg_st.x - st3d.global_position.x, seg_st.z - st3d.global_position.z).length() <= hit_rad + 0.85:
			_hit_ids[st_id] = true
			var sq_v: Variant = st3d.get_meta("medic_squad", null)
			if is_instance_valid(sq_v) and sq_v.has_method("take_stretcher_hit"):
				sq_v.call("take_stretcher_hit", dir_xz, damage)
			if kind != KIND_CHAIR and kind != KIND_SWORD_WAVE:
				_consumed = true
				queue_free()
				return

	# 0.9 自爆无人机群（远程弹丸命中不弹反，原地坠毁小爆一下）
	for dr_v: Variant in get_tree().get_nodes_in_group(&"suicide_drones").duplicate():
		if _consumed:
			return
		if not is_instance_valid(dr_v) or not (dr_v is Node3D):
			continue
		var dr3d: Node3D = dr_v as Node3D
		if dr3d.has_method("is_dead") and bool(dr3d.call("is_dead")):
			continue
		var seg_dr: Vector3 = _closest_point_on_seg(dr3d.global_position, prev_pos, next_pos)
		if Vector2(seg_dr.x - dr3d.global_position.x, seg_dr.z - dr3d.global_position.z).length() <= hit_rad + 0.65:
			if dr3d.has_method("crash_destroy"):
				dr3d.call("crash_destroy")
			if kind != KIND_CHAIR and kind != KIND_SWORD_WAVE:
				_consumed = true
				queue_free()
				return

	# 0.95 高压水枪车（远程弹丸可直接造成车体伤害）
	for wt_v: Variant in get_tree().get_nodes_in_group(&"water_trucks").duplicate():
		if _consumed:
			return
		if not is_instance_valid(wt_v) or not (wt_v is Node3D):
			continue
		var wt3d: Node3D = wt_v as Node3D
		if wt3d.has_method("is_destroyed") and bool(wt3d.call("is_destroyed")):
			continue
		var wt_id: int = wt3d.get_instance_id()
		if _hit_ids.has(wt_id):
			continue
		var seg_wt: Vector3 = _closest_point_on_seg(wt3d.global_position + Vector3(0.0, 1.2, 0.0), prev_pos, next_pos)
		if Vector2(seg_wt.x - wt3d.global_position.x, seg_wt.z - wt3d.global_position.z).length() <= hit_rad + 1.85:
			_hit_ids[wt_id] = true
			if kind == KIND_ROCKET or is_explosive_slug:
				_trigger_blast(seg_wt)
				return
			if wt3d.has_method("take_player_damage"):
				wt3d.call("take_player_damage", damage, seg_wt, weapon_id)
			if kind != KIND_CHAIR and kind != KIND_SWORD_WAVE:
				_consumed = true
				queue_free()
				return

	# 1. 警察
	var police_snap: Array = get_tree().get_nodes_in_group(&"police").duplicate()
	for p_v: Variant in police_snap:
		if _consumed:
			return
		if not is_instance_valid(p_v) or not (p_v is Node3D):
			continue
		var pid: int = (p_v as Node).get_instance_id()
		if _hit_ids.has(pid):
			continue
		var cop3d: Node3D = p_v as Node3D
		if cop3d.has_method("is_dead") and bool(cop3d.call("is_dead")):
			continue
		if cop3d.has_method("is_in_caught_pile") and bool(cop3d.call("is_in_caught_pile")):
			continue
		var c_pos: Vector3 = cop3d.global_position + Vector3(0.0, 0.9, 0.0)
		var seg_pt: Vector3 = _closest_point_on_seg(c_pos, prev_pos, next_pos)
		var d_xz: float = Vector2(seg_pt.x - c_pos.x, seg_pt.z - c_pos.z).length()
		if d_xz > hit_rad + 0.34:
			continue

		_hit_ids[pid] = true
		if kind == KIND_ROCKET or is_explosive_slug:
			if kind == KIND_ROCKET and weapon_level >= 5 and cop3d.has_method("take_weapon_hit"):
				cop3d.call("take_weapon_hit", dir_xz, prev_pos, damage, 4.5, 16.0, 1.8, weapon_id, true, "", "直击!", Palette.EXPLOSION_CORE, true)
			_trigger_blast(seg_pt)
			return

		# 防暴盾判定（非破盾弹丸会被挡住）
		if not break_shield and kind != KIND_SWORD_WAVE and cop3d.has_method("is_blocked_by_shield") and bool(cop3d.call("is_blocked_by_shield", prev_pos)):
			if cop3d.has_method("trigger_shield_block"):
				cop3d.call("trigger_shield_block", prev_pos)
			if kind == KIND_NAIL and evolved and not is_scatter_child:
				_spawn_scatter_nails(seg_pt, -dir_xz)
			if kind != KIND_CHAIR:
				_consumed = true
				queue_free()
				return
			continue

		var kb_d: float = Tuning.WEAPON_SHOTGUN_KNOCKBACK_DIST * (kb_mult / 2.2) if kind == KIND_PELLET else (Tuning.POLICE_KNOCKBACK_DIST * kb_mult)
		var kb_s: float = 19.5 if kind == KIND_PELLET else (13.0 * sqrt(maxf(kb_mult, 0.4)))
		var stun_t: float = 1.6 if (kind == KIND_CHAIR and weapon_level >= 3) else (1.1 if kind == KIND_PELLET else 0.55)
		if cop3d.has_method("take_weapon_hit"):
			var pop_col: Color = custom_wave_color if custom_wave_color.a > 0.01 else Color.TRANSPARENT
			cop3d.call("take_weapon_hit", dir_xz, prev_pos, damage, kb_d, kb_s, stun_t, weapon_id, break_shield, "", custom_hit_popup, pop_col, true, true)
			if is_instance_valid(owner_player):
				owner_player.trigger_sage_hit_passives(seg_pt, evolved)
				if owner_player.has_method("get_meme_runtime"):
					var mr_p: Node = owner_player.call("get_meme_runtime") as Node
					if is_instance_valid(mr_p) and mr_p.has_method("on_enemy_hit"):
						mr_p.call("on_enemy_hit", cop3d, cop3d.global_position)
		if kind == KIND_NAIL and is_instance_valid(cop3d) and not bool(cop3d.call("is_dead")):
			var pin_chance: float = Tuning.WEAPON_NAIL_PIN_CHANCE + float(weapon_level - 1) * 0.08
			if randf() < pin_chance and cop3d.has_method("apply_nail_pin"):
				var pin_dur: float = Tuning.WEAPON_NAIL_PIN_DURATION + (0.5 if weapon_level >= 5 else 0.0)
				cop3d.call("apply_nail_pin", pin_dur, dir_xz)

		if kind == KIND_CHAIR:
			if evolved and not _chair_returning:
				_chair_homing_hits_left -= 1
				_chair_target_cop = null
				if _chair_homing_hits_left <= 0:
					_chair_returning = true
					_hit_ids.clear()
		elif kind == KIND_SWORD_WAVE:
			pass
		else:
			if pierce_left > 0:
				_use_pierce()
			else:
				_consumed = true
				queue_free()
				return

	# 2. 装甲车与直升机（火箭/爆炸弹/剑气/高伤）
	for t_v: Variant in get_tree().get_nodes_in_group(&"tanks").duplicate():
		if _consumed:
			return
		if not is_instance_valid(t_v) or not (t_v is Node3D):
			continue
		var tid: int = (t_v as Node).get_instance_id()
		if _hit_ids.has(tid):
			continue
		var t3d: Node3D = t_v as Node3D
		if t3d.has_method("is_destroyed") and bool(t3d.call("is_destroyed")):
			continue
		var seg_pt: Vector3 = _closest_point_on_seg(t3d.global_position + Vector3(0.0, 1.1, 0.0), prev_pos, next_pos)
		if Vector2(seg_pt.x - t3d.global_position.x, seg_pt.z - t3d.global_position.z).length() <= 2.15:
			_hit_ids[tid] = true
			if kind == KIND_ROCKET or is_explosive_slug:
				if kind == KIND_ROCKET and weapon_level >= 5 and t3d.has_method("take_heavy_damage"):
					t3d.call("take_heavy_damage", 15, "穿甲火箭", seg_pt)
					if RunState.build != null:
						RunState.build.record_weapon_damage(weapon_id, 15)
				_trigger_blast(seg_pt)
				return
			elif kind == KIND_SWORD_WAVE and t3d.has_method("take_heavy_damage"):
				t3d.call("take_heavy_damage", damage, "村雨剑气", seg_pt)
				if RunState.build != null:
					RunState.build.record_weapon_damage(weapon_id, damage)
			else:
				if t3d.has_method("on_deflect_melee"):
					t3d.call("on_deflect_melee", seg_pt, dir_xz)
				if kind == KIND_NAIL and evolved and not is_scatter_child:
					_spawn_scatter_nails(seg_pt, -dir_xz)
				if kind != KIND_CHAIR and kind != KIND_SWORD_WAVE:
					_consumed = true
					queue_free()
					return

	# 2.2 警用机甲空投钢索与本体
	for cb_v: Variant in get_tree().get_nodes_in_group(&"mech_cables").duplicate():
		if _consumed:
			return
		if not is_instance_valid(cb_v) or not (cb_v is Node3D):
			continue
		var cb3d: Node3D = cb_v as Node3D
		var seg_cb: Vector3 = _closest_point_on_seg(cb3d.global_position, prev_pos, next_pos)
		if Vector2(seg_cb.x - cb3d.global_position.x, seg_cb.z - cb3d.global_position.z).length() <= Tuning.MECH_DROP_CABLE_HIT_RADIUS + hit_rad:
			if cb3d.has_method("cut_by_player"):
				cb3d.call("cut_by_player", seg_cb, "远程命中")
			if kind == KIND_ROCKET or is_explosive_slug:
				_trigger_blast(seg_cb)
			else:
				_consumed = true
				queue_free()
			return

	for mc_v: Variant in get_tree().get_nodes_in_group(&"police_mechs").duplicate():
		if _consumed:
			return
		if not is_instance_valid(mc_v) or not (mc_v is Node3D):
			continue
		var mcid: int = (mc_v as Node).get_instance_id()
		if _hit_ids.has(mcid):
			continue
		var mc3d: Node3D = mc_v as Node3D
		if mc3d.has_method("is_defeated") and bool(mc3d.call("is_defeated")):
			continue
		var seg_mc: Vector3 = _closest_point_on_seg(mc3d.global_position + Vector3(0.0, 2.0, 0.0), prev_pos, next_pos)
		if Vector2(seg_mc.x - mc3d.global_position.x, seg_mc.z - mc3d.global_position.z).length() <= Tuning.MECH_BODY_RADIUS + hit_rad:
			_hit_ids[mcid] = true
			if kind == KIND_ROCKET or is_explosive_slug:
				_trigger_blast(seg_mc)
				return
			var mc_armored: bool = mc3d.has_method("has_armor") and bool(mc3d.call("has_armor"))
			if mc_armored:
				if mc3d.has_method("on_deflect_melee"):
					mc3d.call("on_deflect_melee", seg_mc, dir_xz)
			elif mc3d.has_method("take_melee_damage"):
				mc3d.call("take_melee_damage", damage, "远程火力", seg_mc, dir_xz)
				if RunState.build != null:
					RunState.build.record_weapon_damage(weapon_id, damage)
			if kind != KIND_CHAIR and kind != KIND_SWORD_WAVE:
				_consumed = true
				queue_free()
				return

	# 2.5 耄耋 Boss（所有玩家远程武器与剑气/飞椅均可命中）
	for m_v: Variant in get_tree().get_nodes_in_group(&"maodie_boss") + get_tree().get_nodes_in_group(&"helicopters"):
		if _consumed:
			return
		if not is_instance_valid(m_v) or not (m_v is Node3D):
			continue
		var mid: int = (m_v as Node).get_instance_id()
		if _hit_ids.has(mid):
			continue
		var m3d: Node3D = m_v as Node3D
		if m3d.has_method("is_defeated") and bool(m3d.call("is_defeated")):
			continue
		var seg_m: Vector3 = _closest_point_on_seg(m3d.global_position + Vector3(0.0, 1.5, 0.0), prev_pos, next_pos)
		var proj_hit_boss: bool = bool(m3d.call("intersects_segment_xz", prev_pos, next_pos, hit_rad)) if m3d.has_method("intersects_segment_xz") else (Vector2(seg_m.x - m3d.global_position.x, seg_m.z - m3d.global_position.z).length() <= hit_rad + (float(m3d.call("get_hit_radius")) if m3d.has_method("get_hit_radius") else Tuning.MAODIE_HIT_RADIUS))
		if proj_hit_boss:
			_hit_ids[mid] = true
			if kind == KIND_ROCKET or is_explosive_slug:
				_trigger_blast(seg_m)
				return
			if m3d.has_method("take_damage"):
				var landed: Variant = m3d.call("take_damage", damage, dir_xz, seg_m, custom_hit_popup, evolved)
				if (landed == null or landed == true) and is_instance_valid(owner_player):
					owner_player.trigger_sage_hit_passives(seg_m, evolved)
					if owner_player.has_method("get_meme_runtime"):
						var mr_b: Node = owner_player.call("get_meme_runtime") as Node
						if is_instance_valid(mr_b) and mr_b.has_method("on_enemy_hit"):
							mr_b.call("on_enemy_hit", m3d, m3d.global_position)
				if RunState.build != null:
					RunState.build.record_weapon_damage(weapon_id, damage)
				if is_instance_valid(WeaponMods.current):
					WeaponMods.current.on_boss_hit(m3d, weapon_id, damage, dir_xz)
			if kind != KIND_CHAIR and kind != KIND_SWORD_WAVE:
				if pierce_left > 0:
					_use_pierce()
				else:
					_consumed = true
					queue_free()
					return

	# 3. 家具与车辆
	var nearby: Dictionary = _query_nearby_targets(prev_pos, next_pos, hit_rad)
	var breakables_snap: Array = nearby["breakables"]
	for b_v: Variant in breakables_snap:
		if _consumed:
			return
		if not is_instance_valid(b_v) or not (b_v is Node3D):
			continue
		var bid: int = (b_v as Node).get_instance_id()
		if _hit_ids.has(bid):
			continue
		var b3d: Node3D = b_v as Node3D
		if b3d.has_method("is_broken") and bool(b3d.call("is_broken")):
			continue
		if not b3d.has_method("get_closest_point_to"):
			continue
		var mid_pt: Vector3 = (prev_pos + next_pos) * 0.5
		var closest: Vector3 = b3d.call("get_closest_point_to", mid_pt) as Vector3
		var seg_pt: Vector3 = _closest_point_on_seg(closest, prev_pos, next_pos)
		if seg_pt.distance_to(closest) > hit_rad:
			continue
		_hit_ids[bid] = true

		if kind == KIND_ROCKET or is_explosive_slug:
			_trigger_blast(closest)
			return
		if b3d.has_method("take_hit"):
			b3d.call("take_hit", damage, dir_xz, closest, false, maxf(0.8, kb_mult), true)
			if RunState.build != null:
				RunState.build.record_weapon_damage(weapon_id, damage)
		FX.spawn_sparks(closest, -dir_xz, 6, Palette.WEAPON_EVOLVED_GOLD if evolved else Palette.SPARK)
		if kind == KIND_NAIL and evolved and not is_scatter_child:
			_spawn_scatter_nails(closest, -dir_xz)
		if kind != KIND_CHAIR and kind != KIND_SWORD_WAVE:
			if pierce_left > 0:
				_use_pierce()
			else:
				_consumed = true
				queue_free()
				return

	# 4. 墙板与承重柱
	var walls_snap: Array = nearby["wall_panels"]
	for w_v: Variant in walls_snap:
		if _consumed:
			return
		if not is_instance_valid(w_v) or not (w_v is Node3D):
			continue
		var wid: int = (w_v as Node).get_instance_id()
		if _hit_ids.has(wid):
			continue
		var wp: Node3D = w_v as Node3D
		if wp.has_method("is_broken") and bool(wp.call("is_broken")):
			continue
		if not wp.has_method("get_closest_point_to"):
			continue
		var mid_w: Vector3 = (prev_pos + next_pos) * 0.5
		var closest_w: Vector3 = wp.call("get_closest_point_to", mid_w) as Vector3
		var seg_pt: Vector3 = _closest_point_on_seg(closest_w, prev_pos, next_pos)
		if seg_pt.distance_to(closest_w) > hit_rad:
			continue
		_hit_ids[wid] = true
		_split_back = true

		if kind == KIND_ROCKET or is_explosive_slug:
			_trigger_blast(closest_w)
			return
		var w_dmg: int = maxi(1, int(roundf(float(damage) * wall_mult)))
		if RunState.build != null and RunState.build.has_method("get_wall_damage_bonus"):
			w_dmg += RunState.build.get_wall_damage_bonus()
		if wp.has_method("take_hit"):
			wp.call("take_hit", w_dmg, dir_xz, closest_w, false, true, is_heavy_wall)
			if RunState.build != null:
				RunState.build.record_weapon_damage(weapon_id, w_dmg)
		FX.spawn_sparks(closest_w, -dir_xz, 7, Palette.WEAPON_EVOLVED_GOLD if evolved else Palette.SPARK)
		if kind == KIND_NAIL and evolved and not is_scatter_child:
			_spawn_scatter_nails(closest_w, -dir_xz)
		if kind == KIND_CHAIR:
			if not _chair_returning and _hover_t <= 0.0:
				_turn_chair_back()
		elif kind != KIND_SWORD_WAVE:
			_consumed = true
			queue_free()
			return

	# 5. 新闻大屏与施工工人
	for ns_v: Variant in get_tree().get_nodes_in_group(&"news_screens").duplicate():
		if _consumed:
			return
		if not is_instance_valid(ns_v) or not (ns_v is Node3D):
			continue
		var nsid: int = (ns_v as Node).get_instance_id()
		if _hit_ids.has(nsid):
			continue
		var ns3d: Node3D = ns_v as Node3D
		if ns3d.has_method("is_broken") and bool(ns3d.call("is_broken")):
			continue
		var seg_pt: Vector3 = _closest_point_on_seg(ns3d.global_position, prev_pos, next_pos)
		if Vector2(seg_pt.x - ns3d.global_position.x, seg_pt.z - ns3d.global_position.z).length() <= hit_rad + 1.1:
			_hit_ids[nsid] = true
			if kind == KIND_ROCKET or is_explosive_slug:
				_trigger_blast(seg_pt)
				return
			if ns3d.has_method("take_hit"):
				ns3d.call("take_hit", damage, dir_xz, ns3d.global_position)
				if RunState.build != null:
					RunState.build.record_weapon_damage(weapon_id, damage)
			if kind != KIND_CHAIR and kind != KIND_SWORD_WAVE:
				_consumed = true
				queue_free()
				return

	for grp_civ_p: StringName in [&"construction_workers", &"reporters"]:
		for wk_v: Variant in get_tree().get_nodes_in_group(grp_civ_p).duplicate():
			if _consumed:
				return
			if not is_instance_valid(wk_v) or not (wk_v is Node3D):
				continue
			var wkid: int = (wk_v as Node).get_instance_id()
			if _hit_ids.has(wkid):
				continue
			var wk3d: Node3D = wk_v as Node3D
			if wk3d.has_method("is_dead") and bool(wk3d.call("is_dead")):
				continue
			var seg_pt_w: Vector3 = _closest_point_on_seg(wk3d.global_position + Vector3(0.0, 0.9, 0.0), prev_pos, next_pos)
			if Vector2(seg_pt_w.x - wk3d.global_position.x, seg_pt_w.z - wk3d.global_position.z).length() <= hit_rad + 0.36:
				_hit_ids[wkid] = true
				if kind == KIND_ROCKET or is_explosive_slug:
					_trigger_blast(seg_pt_w)
					return
				if wk3d.has_method("take_player_hit"):
					wk3d.call("take_player_hit", dir_xz, prev_pos, damage)
					if RunState.build != null:
						RunState.build.record_weapon_damage(weapon_id, damage)
				if kind != KIND_CHAIR and kind != KIND_SWORD_WAVE:
					_consumed = true
					queue_free()
					return


func _spawn_scatter_nails(origin: Vector3, bounce_dir: Vector3) -> void:
	# 进化“霰钉”：钉子打墙或物体后向四周反弹散射 4 枚金钉
	var parent_3d: Node3D = get_parent() as Node3D
	if not is_instance_valid(parent_3d):
		return
	var proj_script: GDScript = get_script() as GDScript
	if proj_script == null:
		return
	var base_ang: float = atan2(bounce_dir.z, bounce_dir.x)
	var cnt: int = maxi(2, Tuning.WEAPON_NAIL_SCATTER_COUNT)
	for i: int in range(cnt):
		var spread: float = lerpf(-1.05, 1.05, float(i) / float(maxi(cnt - 1, 1))) + randf_range(-0.12, 0.12)
		var ang: float = base_ang + spread
		var ndir := Vector3(cos(ang), 0.0, sin(ang))
		var child: WeaponProjectile = proj_script.new() as WeaponProjectile
		child.name = "ScatterNail_%d_%d" % [Time.get_ticks_msec(), i]
		parent_3d.add_child(child)
		child.setup_projectile({
			"kind": KIND_NAIL,
			"weapon_id": weapon_id,
			"level": weapon_level,
			"evolved": true,
			"owner": owner_player,
			"start_pos": origin + ndir * 0.22,
			"dir": ndir,
			"speed": Tuning.WEAPON_NAIL_SPEED * 0.92,
			"damage": maxi(1, damage),
			"wall_mult": wall_mult,
			"kb_mult": kb_mult,
			"max_range": 7.5,
			"pierce": 0,
			"is_scatter_child": true,
		})
	FX.spawn_sparks(origin, bounce_dir, 14, Palette.WEAPON_EVOLVED_GOLD)


## 椅子到头了：有「原地打转」先转一会儿，没有就直接往回飞
func _turn_chair_back() -> void:
	_hit_ids.clear()
	if not _hovered and WeaponMods.has(weapon_id, "hover"):
		_hovered = true
		_hover_t = Tuning.WTYPE_HOVER_SEC
		if is_instance_valid(GadgetWeapons.current):
			GadgetWeapons.current.stats["hover"] = int(GadgetWeapons.current.stats.get("hover", 0)) + 1
	else:
		_chair_returning = true


func _trigger_blast(origin: Vector3) -> void:
	if _consumed:
		return
	_consumed = true
	var tree: SceneTree = get_tree()
	if tree == null:
		queue_free()
		return

	RunState.set_last_weapon_name(WeaponDefs.get_display_name(weapon_id, evolved))
	var rad_mult: float = RunState.build.get_bomb_radius_mult() if RunState.build != null else 1.0
	var eff_r: float = blast_radius * rad_mult
	var walls_before: int = _count_walls_near(origin, eff_r) if WeaponMods.has(weapon_id, "demolish") else 0
	ExplosionSystem.detonate(tree, origin, eff_r, false, self, true, false)
	if is_instance_valid(WeaponMods.current) and not is_firework_child:
		WeaponMods.current.on_blast(origin, eff_r, weapon_id, damage, walls_before > 0 and _count_walls_near(origin, eff_r) < walls_before)

	# 火箭筒/爆炸弹爆炸范围伤害统计给对应武器
	if RunState.build != null:
		var est_dmg: int = maxi(damage, int(roundf(eff_r * 4.0)))
		RunState.build.record_weapon_damage(weapon_id, est_dmg)

	if is_firework_child:
		FX.spawn_sparks(origin + Vector3(0.0, 0.6, 0.0), Vector3.UP, 24, firework_color)
	elif kind == KIND_ROCKET and evolved:
		_spawn_firework_children(origin)

	queue_free()


func _count_walls_near(origin: Vector3, r: float) -> int:
	var n: int = 0
	for w_v: Variant in get_tree().get_nodes_in_group(&"wall_panels"):
		if is_instance_valid(w_v) and w_v is Node3D and not bool(w_v.call("is_broken")) and (w_v as Node3D).global_position.distance_to(origin) <= r + 1.5:
			n += 1
	return n


func _spawn_firework_children(origin: Vector3) -> void:
	# 进化“烟花筒”：主火箭爆炸分裂出 6 发彩色烟花小火箭
	var parent_3d: Node3D = get_parent() as Node3D
	if not is_instance_valid(parent_3d):
		return
	var proj_script: GDScript = get_script() as GDScript
	if proj_script == null:
		return
	var colors: Array[Color] = [
		Palette.WEAPON_FIREWORK_A,
		Palette.WEAPON_FIREWORK_B,
		Palette.WEAPON_FIREWORK_C,
		Palette.WEAPON_FIREWORK_D,
		Palette.EXPLOSION_FIRE,
		Palette.RARITY_EPIC,
	]
	var cnt: int = maxi(3, Tuning.WEAPON_ROCKET_EVO_SUB_COUNT)
	var base_ang: float = randf_range(0.0, TAU)
	for i: int in range(cnt):
		var ang: float = base_ang + TAU * float(i) / float(cnt) + randf_range(-0.18, 0.18)
		var fdir := Vector3(cos(ang), 0.0, sin(ang))
		var child: WeaponProjectile = proj_script.new() as WeaponProjectile
		child.name = "FireworkRocket_%d_%d" % [Time.get_ticks_msec(), i]
		parent_3d.add_child(child)
		child.setup_projectile({
			"kind": KIND_ROCKET,
			"weapon_id": weapon_id,
			"level": weapon_level,
			"evolved": true,
			"owner": owner_player,
			"start_pos": origin + fdir * 0.45 + Vector3(0.0, 0.25, 0.0),
			"dir": fdir,
			"speed": 11.5,
			"damage": maxi(3, int(roundf(float(damage) * 0.45))),
			"wall_mult": wall_mult,
			"kb_mult": 1.4,
			"max_range": randf_range(2.4, 3.8),
			"blast_radius": Tuning.WEAPON_ROCKET_EVO_SUB_RADIUS,
			"is_heavy_wall": true,
			"is_firework_child": true,
			"firework_color": colors[i % colors.size()],
		})
	FX.spawn_popup(origin + Vector3(0.0, 1.8, 0.0), "烟花筒!", true, Palette.WEAPON_FIREWORK_A)


static func _closest_point_on_seg(pt: Vector3, a: Vector3, b: Vector3) -> Vector3:
	var ab: Vector3 = b - a
	var len_sq: float = ab.length_squared()
	if len_sq < 0.000001:
		return a
	var t: float = clampf((pt - a).dot(ab) / len_sq, 0.0, 1.0)
	return a + ab * t


# Claude 加：用一次物理形状查询找出弹道附近的家具和墙板，代替每帧遍历全图几千个节点（原写法钉枪连射时掉到 5 帧）
func _query_nearby_targets(prev_pos: Vector3, next_pos: Vector3, rad: float) -> Dictionary:
	var out := {"breakables": [], "wall_panels": []}
	var margin: float = rad + 0.35
	var mn := Vector3(minf(prev_pos.x, next_pos.x) - margin, 0.0, minf(prev_pos.z, next_pos.z) - margin)
	var mx := Vector3(maxf(prev_pos.x, next_pos.x) + margin, 0.0, maxf(prev_pos.z, next_pos.z) + margin)
	var box := BoxShape3D.new()
	box.size = Vector3(maxf(mx.x - mn.x, 0.1), 6.0, maxf(mx.z - mn.z, 0.1))
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.transform = Transform3D(Basis.IDENTITY, Vector3((mn.x + mx.x) * 0.5, 2.0, (mn.z + mx.z) * 0.5))
	q.collision_mask = 0xFFFFFFFF
	q.collide_with_areas = false
	var hits: Array[Dictionary] = get_world_3d().direct_space_state.intersect_shape(q, 64)
	var seen: Dictionary = {}
	for h: Dictionary in hits:
		var n_v: Variant = h.get("collider")
		var depth: int = 0
		while depth < 4 and is_instance_valid(n_v) and n_v is Node:
			var n: Node = n_v as Node
			var nid: int = n.get_instance_id()
			if not seen.has(nid):
				if n.is_in_group(&"breakables"):
					seen[nid] = true
					(out["breakables"] as Array).append(n)
					break
				if n.is_in_group(&"wall_panels"):
					seen[nid] = true
					(out["wall_panels"] as Array).append(n)
					break
			n_v = n.get_parent()
			depth += 1
	return out
