class_name SkillFalcon
extends SkillBase

# 6. 隼拳：
# 蓄力 1 秒，拳头越来越亮，蓄力时可以转向；朝鼠标方向打出一拳，
# 直线上的第一个敌人被打飞 15m，沿途打穿最多 3 堵墙（走现有 WallPanel.take_hit 接口），
# 飞行中撞到的其他警察也会受伤，对带甲目标叠加 3 层裂痕。

var _elapsed: float = 0.0
var _phase: int = 0 # 0=蓄力 1.0s, 1=拳劲/敌人直线飞出 15m
var _punch_dir: Vector3 = Vector3(0.0, 0.0, -1.0)
var _fist_orb: MeshInstance3D = null
var _aim_line: MeshInstance3D = null
var _trail: MeshInstance3D = null
var _fly_from: Vector3 = Vector3.ZERO

var _flying_target: Node3D = null
var _fly_pos: Vector3 = Vector3.ZERO
var _fly_traveled: float = 0.0
var _walls_broken: int = 0
var _hit_wall_ids: Dictionary = {}
var _hit_police_ids: Dictionary = {}
var _hit_prop_ids: Dictionary = {}
var _bird: HeroFx.Bird = null
var _gather_t: float = 0.0


func locks_player_movement() -> bool:
	return _phase == 0


func get_protection_override() -> int:
	return Tuning.SKILL_PROTECT_INVULN if _phase == 1 else Tuning.SKILL_FALCON_PROTECT


func start(_aim_pos: Vector3, aim_dir: Vector3) -> void:
	if not is_instance_valid(player):
		finish()
		return
	_punch_dir = get_flat_dir(Vector3.ZERO, aim_dir)
	player.set_facing_from_dir(_punch_dir)
	var parent: Node3D = get_vfx_parent()
	if parent != null:
		_build_charge_vfx(parent)
	SFX.play("flame_whoosh", -2.0, 0.85)


func _build_charge_vfx(parent: Node3D) -> void:
	# 蓄力：身前一只越来越大的火拳，脚下一条火线指着要打的方向
	_fist_orb = HeroFx.body(parent, "fist")
	_fist_orb.name = "SkillFalconChargeFist"
	HeroFx.param(_fist_orb, "tail_from", 0.34)
	HeroFx.param(_fist_orb, "tail_to", 0.92)
	track_vfx(_fist_orb)
	HeroFx.Flames.make(parent, 50).follow(_fist_orb, "fist", 80.0, 0.42, 0.30, 0.0)
	_aim_line = HeroFx.trail(parent, false, 3)
	_aim_line.name = "SkillFalconAimLine"
	track_vfx(_aim_line)


func step(delta: float, _unscaled_dt: float) -> void:
	if not is_instance_valid(player):
		finish()
		return
	_elapsed += delta
	var charge_t: float = Tuning.UPT_FALCON_QUICK_CHARGE if branch == "a" else Tuning.SKILL_FALCON_CHARGE_TIME

	if _phase == 0:
		# 蓄力期间可随鼠标转向
		_punch_dir = get_flat_dir(Vector3.ZERO, player.get_aim_dir(), _punch_dir)
		player.set_facing_from_dir(_punch_dir)
		var t: float = clampf(_elapsed / maxf(charge_t, 0.1), 0.0, 1.0)
		if is_instance_valid(_fist_orb):
			var shake := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * 0.07 * t
			# 拳头越攒越大、越往后收，出手才有劲
			var at: Vector3 = player.global_position + Vector3(0.0, 1.25, 0.0) + _punch_dir * lerpf(2.2, 1.6, t) + shake
			_fist_orb.global_transform = Transform3D(HeroFx.facing(_punch_dir).scaled_local(Vector3.ONE * lerpf(1.1, 3.3, t)), at)
			HeroFx.param(_fist_orb, "hot", 0.55 * t * (0.6 + 0.4 * sin(_elapsed * 40.0)))
			_gather_t -= delta
			if _gather_t <= 0.0:
				_gather_t = 0.24
				HeroFx.needles(get_vfx_parent(), at, 8, 0.4, 3.0, 0.20, 0.26, false)
		if is_instance_valid(_aim_line):
			# 光从脚下往前长，长到头就是要出手了
			var reach_t: float = Tuning.SKILL_FALCON_FLY_DIST * lerpf(0.12, 1.0, t)
			HeroFx.place_trail(_aim_line, player.global_position + Vector3(0.0, 0.12, 0.0) + _punch_dir * reach_t, _punch_dir, reach_t, lerpf(0.35, 0.9, t))
		if randf() < 0.35:
			FX.spawn_sparks(player.global_position + Vector3(0.0, 0.95, 0.0) + _punch_dir * 0.65, -_punch_dir, 3, HeroFx.cols()[0])

		if _elapsed >= charge_t:
			_release_punch()
		return

	# Phase 1: 直线飞行 15m，沿途最多穿 3 堵墙并撞伤其他警察
	_step_flight(delta)


func _find_first_target_in_line() -> Node3D:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	var origin: Vector3 = player.global_position
	var reach: float = area(Tuning.SKILL_FALCON_REACH)
	var half_w: float = Tuning.SKILL_FALCON_WIDTH * 0.5 + 0.55
	var best_node: Node3D = null
	var best_proj: float = reach + 1.0

	for p_v: Variant in tree.get_nodes_in_group(&"police"):
		if not is_instance_valid(p_v) or not (p_v is Police):
			continue
		var cop: Police = p_v as Police
		if cop.is_dead():
			continue
		var rel := Vector3(cop.global_position.x - origin.x, 0.0, cop.global_position.z - origin.z)
		var proj: float = rel.dot(_punch_dir)
		if proj < -0.3 or proj > reach:
			continue
		var perp: float = (rel - _punch_dir * proj).length()
		if perp <= half_w and proj < best_proj:
			best_proj = proj
			best_node = cop

	if best_node != null:
		return best_node

	for grp: StringName in [&"maodie_boss", &"tanks", &"police_mechs", &"helicopters"]:
		for b_v: Variant in tree.get_nodes_in_group(grp):
			if not is_instance_valid(b_v) or not (b_v is Node3D):
				continue
			if b_v.has_method("is_defeated") and bool(b_v.call("is_defeated")):
				continue
			if b_v.has_method("is_destroyed") and bool(b_v.call("is_destroyed")):
				continue
			var b3d: Node3D = b_v as Node3D
			var rel_b := Vector3(b3d.global_position.x - origin.x, 0.0, b3d.global_position.z - origin.z)
			var proj_b: float = rel_b.dot(_punch_dir)
			if proj_b < -0.5 or proj_b > reach + 1.8:
				continue
			var perp_b: float = (rel_b - _punch_dir * proj_b).length()
			if perp_b <= half_w + 1.4 and proj_b < best_proj:
				best_proj = proj_b
				best_node = b3d
	return best_node


func _release_punch() -> void:
	_phase = 1
	if is_instance_valid(_aim_line):
		_aim_line.visible = false
	if is_instance_valid(_fist_orb):
		_fist_orb.visible = false

	SFX.play("flame_whoosh", 1.8, 0.95)
	SFX.play("sledge_slam", 1.6, 1.1)
	FX.add_trauma(Tuning.SKILL_FALCON_SHAKE)
	FX.trigger_hitstop(0.07)
	FX.add_camera_push(_punch_dir, 0.7)
	FX.spawn_sparks(player.global_position + Vector3(0.0, 1.0, 0.0) + _punch_dir * 1.1, _punch_dir, 18, HeroFx.cols()[0])
	RunState.emit_noise(125.0, player.global_position)

	var first: Node3D = _find_first_target_in_line()
	var dmg: int = scaled_damage(Tuning.SKILL_FALCON_DAMAGE)
	var cracks: int = Tuning.SKILL_CRACK_STACKS
	_fly_pos = player.global_position + _punch_dir * 1.2
	_fly_traveled = 0.0
	_walls_broken = 0

	if is_instance_valid(first):
		_fly_pos = first.global_position
		if first is Police:
			var cop: Police = first as Police
			_hit_police_ids[cop.get_instance_id()] = true
			_flying_target = cop
			# 先造成重拳伤害并叠 3 层裂痕（若直接击杀依然沿途打出穿透冲击波）
			hit_police(cop, _punch_dir, dmg, 2.0, 2.0, cracks, false, "隼拳重击!", Color(1.0, 0.55, 0.14), "sledge_slam", true)
		else:
			hit_single_boss(first, _punch_dir, dmg, "隼拳", cracks, false, 1.0)
			_flying_target = null

	# 飞行火球指示器（包裹飞出去的敌人或烈焰拳劲）
	var parent: Node3D = get_vfx_parent()
	if parent != null:
		# 火隼：真的飞出去一只，后面拖着火
		_fly_from = _fly_pos - _punch_dir * 1.2
		_trail = HeroFx.trail(parent, false, 6)
		track_vfx(_trail)
		_bird = HeroFx.Bird.make(parent)
		_bird.setp("tail_from", 1.10)
		_bird.setp("tail_to", 2.30)
		track_vfx(_bird)
		HeroFx.Flames.make(parent, 80).follow(_bird.mesh, "bird", 230.0, 0.34, 0.26, 0.15).rise = Vector3.UP * 1.6 - _punch_dir * 5.0
		_place_falcon()
		HeroFx.shock(parent, player.global_position, 2.6, 0.38, 1.2)
		HeroFx.needles(parent, player.global_position + Vector3.UP, 10, 0.8, 5.0, 0.36, 0.26, true, _punch_dir, 0.5)


func _place_falcon() -> void:
	var head: Vector3 = _fly_pos + Vector3(0.0, 1.35, 0.0)
	if is_instance_valid(_bird):
		var grow: float = lerpf(1.7, 3.0, clampf(_fly_traveled / 3.0, 0.0, 1.0))
		var pull: float = 0.55 * clampf(1.0 - _fly_traveled / 5.0, 0.0, 1.0) # 出膛那一下拉长收窄，飞起来再张开
		_bird.global_transform = Transform3D(HeroFx.facing(_punch_dir).scaled_local(Vector3(grow * (1.0 - pull * 0.6), grow, grow * (1.0 + pull))), head)
		_bird.setp("flap", 0.28 + 0.45 * (1.0 - pull * 1.8))
		_bird.setp("hot", clampf(1.0 - _fly_traveled / 1.2, 0.0, 1.0) * 0.6)
	if is_instance_valid(_trail):
		var back: float = clampf(Vector2(_fly_pos.x - _fly_from.x, _fly_pos.z - _fly_from.z).length(), 0.4, 9.0)
		HeroFx.place_trail(_trail, head - _punch_dir * 0.4, _punch_dir, maxf(back, 0.4), 1.7)


func _step_flight(delta: float) -> void:
	var fly_speed: float = 34.0
	var step_dist: float = minf(fly_speed * delta, Tuning.SKILL_FALCON_FLY_DIST - _fly_traveled)
	var prev_pos: Vector3 = _fly_pos
	_fly_pos += _punch_dir * step_dist
	_fly_traveled += step_dist

	if is_instance_valid(_flying_target) and _flying_target is Police:
		var cop: Police = _flying_target as Police
		if not cop.is_dead():
			var gy: float = FX.sample_ground_y(_fly_pos, cop.global_position.y)
			cop.global_position = Vector3(_fly_pos.x, gy + 0.12, _fly_pos.z)
	_place_falcon()

	# 检测本步线段上经过的墙板（最多打穿 3 堵墙）、警察与家具
	var blocked_by_4th_wall: bool = _check_flight_segment(prev_pos, _fly_pos)
	if blocked_by_4th_wall or _fly_traveled >= Tuning.SKILL_FALCON_FLY_DIST - 0.05:
		if branch == "b":
			_blast_at_end()
		_end_burst()
		cleanup_owned_vfx()
		finish()


func _end_burst() -> void:
	# 收尾：火隼炸散，拖尾慢慢熄
	var parent: Node3D = get_vfx_parent()
	if parent == null:
		return
	var tail: MeshInstance3D = HeroFx.trail(parent)
	HeroFx.place_trail(tail, _fly_pos + Vector3(0.0, 1.35, 0.0), _punch_dir, 8.0, 1.8)
	HeroFx.fade_trail(tail, 0.28)
	var b: HeroFx.Bird = HeroFx.Bird.make(parent)
	b.global_transform = Transform3D(HeroFx.facing(_punch_dir).scaled_local(Vector3.ONE * 3.0), _fly_pos + Vector3(0.0, 1.35, 0.0))
	var tw: Tween = b.create_tween()
	tw.tween_method(func(q: float) -> void:
		b.setp("dissolve", q)
		b.scale = Vector3.ONE * lerpf(3.0, 3.8, q), 0.0, 1.0, 0.26)
	tw.tween_callback(b.queue_free)
	var ground := Vector3(_fly_pos.x, FX.sample_ground_y(_fly_pos, player.global_position.y), _fly_pos.z)
	HeroFx.shock(parent, ground, 3.4, 0.48, 1.9)
	HeroFx.blaze(parent, _fly_pos + Vector3.UP, 14, 2.4, 1.9, 0.45)
	HeroFx.needles(parent, ground + Vector3.UP, 12, 0.6, 4.6, 0.36, 0.30, true, _punch_dir, 1.2)


func _blast_at_end() -> void:
	# 爆裂拳：飞到终点炸一圈
	var c := Vector3(_fly_pos.x, FX.sample_ground_y(_fly_pos, player.global_position.y), _fly_pos.z)
	var r: float = area(Tuning.UPT_FALCON_BLAST_RADIUS)
	var dmg: int = scaled_damage(Tuning.UPT_FALCON_BLAST_DMG)
	for cop: Police in police_in_radius(c, r):
		hit_police(cop, get_flat_dir(c, cop.global_position), dmg, 5.0, 1.6, 1, false, "", Color.TRANSPARENT, "police_hit", true)
	hit_all_bosses_in_radius(c, r, dmg, "爆裂拳", 1)
	hit_breakables_and_walls_in_radius(c, r, dmg, maxi(6, dmg / 2), 4.0)
	SFX.play("bomb_explode", 1.0, 0.95)
	FX.add_trauma(0.7)
	FX.spawn_explosion_vfx(c, r, true)


func _dist_to_seg_xz(pt: Vector3, a: Vector3, b: Vector3) -> float:
	var p2 := Vector2(pt.x, pt.z)
	var a2 := Vector2(a.x, a.z)
	var b2 := Vector2(b.x, b.z)
	var ab: Vector2 = b2 - a2
	var len_sq: float = ab.length_squared()
	if len_sq < 0.0001:
		return p2.distance_to(a2)
	var t: float = clampf((p2 - a2).dot(ab) / len_sq, 0.0, 1.0)
	return p2.distance_to(a2 + ab * t)


func _check_flight_segment(seg_a: Vector3, seg_b: Vector3) -> bool:
	var tree: SceneTree = get_tree()
	if tree == null:
		return false

	# 1. 墙板穿透：按离起点的距离从近到远排序，严格最多打穿 SKILL_FALCON_MAX_WALLS（3 堵）
	var cand_walls: Array[Dictionary] = []
	for w_v: Variant in tree.get_nodes_in_group(&"wall_panels").duplicate():
		if not is_instance_valid(w_v) or not (w_v is Node3D):
			continue
		var wp: Node3D = w_v as Node3D
		if _hit_wall_ids.has(wp.get_instance_id()):
			continue
		if not wp.has_method("is_broken") or bool(wp.call("is_broken")):
			continue
		var closest: Vector3 = wp.call("get_closest_point_to", seg_b + Vector3(0.0, 1.0, 0.0)) as Vector3
		var d_seg: float = _dist_to_seg_xz(closest, seg_a, seg_b)
		if d_seg <= 0.95:
			var proj: float = Vector2(closest.x - seg_a.x, closest.z - seg_a.z).dot(Vector2(_punch_dir.x, _punch_dir.z))
			cand_walls.append({"wp": wp, "closest": closest, "proj": proj})

	cand_walls.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["proj"]) < float(b["proj"]))
	for cw: Dictionary in cand_walls:
		var wp: Node3D = cw["wp"] as Node3D
		if not is_instance_valid(wp) or bool(wp.call("is_broken")):
			continue
		if _walls_broken >= Tuning.SKILL_FALCON_MAX_WALLS:
			# 已打穿 3 堵墙，撞到第 4 堵停下
			FX.spawn_sparks(cw["closest"] as Vector3, -_punch_dir, 14, Palette.SPARK)
			return true
		_hit_wall_ids[wp.get_instance_id()] = true
		var w_hp: int = int(wp.get(&"max_hp"))
		var broke: bool = bool(wp.call("take_hit", w_hp + 50, _punch_dir, cw["closest"] as Vector3, false, false, true))
		if broke:
			_walls_broken += 1
			stat_broke += 1
			FX.add_trauma(0.28)
			FX.spawn_dust(cw["closest"] as Vector3, _punch_dir, 14, Palette.WALL_BRICK_DUST, Vector3(0.5, 0.5, 0.5))

	# 2. 沿途撞到的其他警察也会受伤
	var col_dmg: int = scaled_damage(Tuning.SKILL_FALCON_COLLIDE_DAMAGE)
	for p_v: Variant in tree.get_nodes_in_group(&"police").duplicate():
		if not is_instance_valid(p_v) or not (p_v is Police):
			continue
		var cop: Police = p_v as Police
		if cop.is_dead() or _hit_police_ids.has(cop.get_instance_id()):
			continue
		if _dist_to_seg_xz(cop.global_position, seg_a, seg_b) <= 1.25:
			_hit_police_ids[cop.get_instance_id()] = true
			hit_police(cop, _punch_dir, col_dmg, 4.0, 1.4, 0, false, "撞飞!", Color(1.0, 0.65, 0.2), "police_hit", true)

	# 3. 沿途家具砸碎
	for b_v: Variant in tree.get_nodes_in_group(&"breakables").duplicate():
		if not is_instance_valid(b_v) or not (b_v is Breakable):
			continue
		var b: Breakable = b_v as Breakable
		if b.is_broken() or _hit_prop_ids.has(b.get_instance_id()):
			continue
		if _dist_to_seg_xz(b.global_position, seg_a, seg_b) <= 1.15:
			_hit_prop_ids[b.get_instance_id()] = true
			var was_b: bool = b.is_broken()
			b.take_hit(b.max_hp + 10, _punch_dir, b.global_position, false, 3.8, true)
			if not was_b and b.is_broken():
				stat_broke += 1

	return false
