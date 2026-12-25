class_name SkillRoar
extends SkillBase

# 4. 龙吼·滚：
# 朝鼠标方向吼一声，60° 扇形、12m 范围内的人、车、家具、可破坏物全部被吹飞（按距离衰减）；
# 屏幕上有一圈冲击波扩散，飘“滚！”。

var _elapsed: float = 0.0
var _roar_dir: Vector3 = Vector3(0.0, 0.0, -1.0)
var _origin: Vector3 = Vector3.ZERO
var _half_rad: float = 0.5
var _range: float = 12.0
var _flying: Array[Police] = []
var _bowled: Dictionary = {}
var _bowl_cnt: int = 0


func start(_aim_pos: Vector3, aim_dir: Vector3) -> void:
	if not is_instance_valid(player):
		finish()
		return
	_origin = player.global_position
	_roar_dir = get_flat_dir(Vector3.ZERO, aim_dir)
	_half_rad = PI if branch == "b" else deg_to_rad(Tuning.SKILL_ROAR_HALF_DEG)
	_range = area(Tuning.SKILL_ROAR_RANGE) * (Tuning.UPT_ROAR_RING_RANGE if branch == "b" else 1.0)
	FX.add_camera_push(_roar_dir, 0.5)
	player.set_facing_from_dir(_roar_dir)

	var parent: Node3D = get_vfx_parent()
	if parent != null:
		_build_wave_visuals(parent)

	_execute_roar_blast()


func _step_bowling() -> void:
	# 保龄球：飞出去的人沿途撞倒别人，被撞的也受伤
	var dmg: int = scaled_damage(Tuning.UPT_ROAR_BOWL_DMG)
	for i: int in range(_flying.size() - 1, -1, -1):
		var ball: Variant = _flying[i]
		if not is_instance_valid(ball):
			_flying.remove_at(i)
			continue
		var bpos: Vector3 = (ball as Police).global_position
		for cop: Police in police_in_radius(bpos, Tuning.UPT_ROAR_BOWL_RADIUS):
			if _bowled.has(cop.get_instance_id()):
				continue
			_bowled[cop.get_instance_id()] = true
			_bowl_cnt += 1
			hit_police(cop, get_flat_dir(_origin, cop.global_position), dmg, 5.0, 1.6, 0, false, "", Color.TRANSPARENT, "police_hit", true)
			if _bowl_cnt == 3:
				FX.spawn_popup(cop.global_position + Vector3(0.0, 2.4, 0.0), "全中！", true, Palette.WEAPON_EVOLVED_GOLD)
				SFX.play("card_gold", 0.5)


func _build_wave_visuals(parent: Node3D) -> void:
	# 龙头从身后探出来，张嘴，声浪一层层推出去
	var full: bool = branch == "b"
	var half: float = PI if full else _half_rad
	HeroFx.roar_dragon(parent, _origin, _roar_dir, 0.62 if full else 0.50, full)
	for i: int in range(4):
		HeroFx.shell(parent, _origin + Vector3.UP * 0.15, _range, _roar_dir, half, 2.9 - 0.25 * float(i), 0.72, 0.06 + 0.12 * float(i))
	HeroFx.ring(parent, _origin, _range, _roar_dir, 3.2 if full else half, 0.6, 0.03, 0.30, 0.10, "jade")
	ArcanaFX.flash_light(parent, _origin + _roar_dir * 3.0 + Vector3(0.0, 2.2, 0.0), HeroFx.cols("jade")[1], 4.0, 11.0, 0.3)


func _is_in_cone(world_pos: Vector3, extra_r: float = 0.0) -> Dictionary:
	var diff := Vector3(world_pos.x - _origin.x, 0.0, world_pos.z - _origin.z)
	var dist: float = diff.length()
	var max_r: float = _range + extra_r
	if dist > max_r:
		return {"hit": false}
	var dir_n: Vector3 = diff / dist if dist > 0.02 else _roar_dir
	var half_rad: float = _half_rad + 0.001
	if dist > 1.2 and dir_n.angle_to(_roar_dir) > half_rad:
		return {"hit": false}
	var falloff: float = clampf(1.0 - dist / maxf(max_r, 0.5), 0.20, 1.0)
	return {"hit": true, "dir": dir_n, "dist": dist, "falloff": falloff}


func _execute_roar_blast() -> void:
	FX.spawn_popup(_origin + _roar_dir * 2.2 + Vector3(0.0, 2.0, 0.0), "滚！", true, Color(0.82, 0.98, 1.0))
	SFX.play("maodie_roar", 1.8)
	SFX.play("dash_whoosh", 1.0, 0.72)
	FX.add_trauma(Tuning.SKILL_ROAR_SHAKE)
	FX.spawn_dust(_origin + _roar_dir * 2.0 + Vector3(0.0, 0.4, 0.0), _roar_dir, 26, Palette.DASH_DUST, Vector3(1.8, 0.5, 1.8))
	RunState.emit_noise(140.0, _origin)

	var tree: SceneTree = get_tree()
	if tree == null:
		return

	# 1. 警察：按距离衰减吹飞 + 伤害 + 眩晕
	for p_v: Variant in tree.get_nodes_in_group(&"police").duplicate():
		if not is_instance_valid(p_v) or not (p_v is Police) or (p_v as Node).is_queued_for_deletion():
			continue
		var cop: Police = p_v as Police
		if cop.is_dead():
			continue
		var chk: Dictionary = _is_in_cone(cop.global_position, 0.4)
		if not bool(chk["hit"]):
			continue
		var fo: float = float(chk["falloff"])
		var d_dir: Vector3 = chk["dir"] as Vector3
		var dmg: int = scaled_damage(int(roundf(lerpf(float(Tuning.SKILL_ROAR_DMG_MIN), float(Tuning.SKILL_ROAR_DMG_MAX), fo))))
		var kb: float = lerpf(Tuning.SKILL_ROAR_KB_MIN, Tuning.SKILL_ROAR_KB_MAX, fo)
		hit_police(cop, d_dir, dmg, kb, Tuning.SKILL_ROAR_STUN, 0, false, "", Color.TRANSPARENT, "police_hit", true)
		if branch == "a" and _flying.size() < Tuning.UPT_ROAR_BOWL_MAX and is_instance_valid(cop):
			_flying.append(cop)
			_bowled[cop.get_instance_id()] = true

	# 2. 全部 Boss（含空中直升机，龙吼声波向上扩散）
	for grp: StringName in [&"maodie_boss", &"tanks", &"police_mechs", &"helicopters"]:
		for b_v: Variant in tree.get_nodes_in_group(grp).duplicate():
			if not is_instance_valid(b_v) or not (b_v is Node3D):
				continue
			var b3d: Node3D = b_v as Node3D
			var chk_b: Dictionary = _is_in_cone(b3d.global_position, 1.8)
			if not bool(chk_b["hit"]):
				continue
			var fo_b: float = float(chk_b["falloff"])
			var dmg_b: int = scaled_damage(int(roundf(lerpf(float(Tuning.SKILL_ROAR_DMG_MIN), float(Tuning.SKILL_ROAR_DMG_MAX), fo_b))))
			hit_single_boss(b3d, chk_b["dir"] as Vector3, dmg_b, "龙吼·滚", 0, false, 1.0)

	# 3. 车辆、家具、可破坏物：按距离衰减强力吹飞
	for node_v: Variant in tree.get_nodes_in_group(&"breakables").duplicate():
		if not is_instance_valid(node_v) or not (node_v is Breakable):
			continue
		var b: Breakable = node_v as Breakable
		if b.is_broken():
			continue
		var chk_p: Dictionary = _is_in_cone(b.global_position, 0.8)
		if not bool(chk_p["hit"]):
			continue
		var fo_p: float = float(chk_p["falloff"])
		var dir_p: Vector3 = chk_p["dir"] as Vector3
		if b.has_meta("roadblock_controller"):
			var rb: Variant = b.get_meta("roadblock_controller")
			if is_instance_valid(rb) and rb.has_method("trigger_flip"):
				rb.call("trigger_flip", dir_p)
		var was_broken: bool = b.is_broken()
		var prop_dmg: int = maxi(2, int(roundf(lerpf(4.0, 14.0, fo_p))))
		var imp_m: float = lerpf(2.2, 6.4, fo_p)
		b.take_hit(prop_dmg, dir_p, b.global_position, false, imp_m, true)
		if is_instance_valid(b) and not b.is_broken() and b is RigidBody3D:
			var rb_b: RigidBody3D = b as RigidBody3D
			if not rb_b.freeze:
				rb_b.sleeping = false
				rb_b.apply_central_impulse((dir_p * 16.0 + Vector3(0.0, 4.5, 0.0)) * fo_p * clampf(rb_b.mass * 0.45, 0.6, 5.0))
		if not was_broken and b.is_broken():
			stat_broke += 1

	# 4. 扇形内墙板受冲击波破坏
	for w_v: Variant in tree.get_nodes_in_group(&"wall_panels").duplicate():
		if not is_instance_valid(w_v) or not (w_v is Node3D):
			continue
		var wp: Node3D = w_v as Node3D
		if not wp.has_method("is_broken") or bool(wp.call("is_broken")):
			continue
		var wc: Vector3 = wp.call("get_world_center") as Vector3
		var chk_w: Dictionary = _is_in_cone(wc, 0.4)
		if not bool(chk_w["hit"]):
			continue
		var fo_w: float = float(chk_w["falloff"])
		var w_dmg: int = maxi(2, int(roundf(lerpf(2.0, 8.0, fo_w))))
		if bool(wp.call("take_hit", w_dmg, chk_w["dir"] as Vector3, wc, false, true, true)):
			stat_broke += 1


func step(delta: float, _unscaled_dt: float) -> void:
	_elapsed += delta
	var dur: float = 0.9 if branch == "a" else 0.45
	if branch == "a":
		_step_bowling()
	if _elapsed >= dur:
		cleanup_owned_vfx()
		finish()
