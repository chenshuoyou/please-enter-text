class_name SkillBase
extends Node

# 所有主角主动招式的基类：
# - 统一伤害倍率、对 6 类 Boss / 警察 / 墙板 / 可破坏物的受击与破甲裂痕接口
# - 统一记录本招命中的 hit / dmg / broke 统计，供 SkillRunner 打印 [Skill] 日志
# - 统一跟踪临时 VFX 节点并在取消或结束时清理

var skill_id: String = ""
var skill_def: Dictionary = {}
var player: Player = null
var runner: Node = null

var level: int = 1 # 招式等级 1~3
var branch: String = "" # Lv.3 选的打法："a" / "b"
var stat_hit: int = 0
var stat_dmg: int = 0
var stat_broke: int = 0
var _finished: bool = false
var _owned_vfx: Array[Node] = []


func setup(p_skill_id: String, p_def: Dictionary, p_player: Player, p_runner: Node) -> void:
	skill_id = p_skill_id
	skill_def = p_def
	player = p_player
	runner = p_runner
	if RunState.build != null:
		level = RunState.build.get_skill_level(p_skill_id)
		branch = RunState.build.get_skill_branch(p_skill_id)


func start(_aim_pos: Vector3, _aim_dir: Vector3) -> void:
	pass


func step(_delta: float, _unscaled_dt: float) -> void:
	pass


func is_finished() -> bool:
	return _finished


func get_protection_override() -> int:
	return int(skill_def.get("protection", Tuning.SKILL_PROTECT_NONE))


func locks_player_movement() -> bool:
	return false


func abort() -> void:
	_finished = true
	cleanup_owned_vfx()


func finish() -> void:
	_finished = true


func track_vfx(node: Node) -> Node:
	if is_instance_valid(node):
		_owned_vfx.append(node)
	return node


func cleanup_owned_vfx() -> void:
	for n: Node in _owned_vfx:
		if is_instance_valid(n):
			n.queue_free()
	_owned_vfx.clear()


func _exit_tree() -> void:
	cleanup_owned_vfx()


# === 公共数值与目标辅助接口 ===

func scaled_damage(base_dmg: int) -> int:
	if base_dmg <= 0:
		return 0
	var lv_dmg: int = maxi(1, roundi(float(base_dmg) * Tuning.UPT_SKILL_DMG[clampi(level - 1, 0, 2)]))
	if RunState.build != null:
		return RunState.build.compute_attack_damage(maxi(1, roundi(float(lv_dmg) * FateRuntime.skill_dmg_mult())))
	return lv_dmg


func area(base_radius: float) -> float:
	# 随招式等级变大的范围
	return base_radius * Tuning.UPT_SKILL_AREA[clampi(level - 1, 0, 2)]


func police_in_radius(center: Vector3, radius: float) -> Array[Police]:
	var out: Array[Police] = []
	for p_v: Variant in get_tree().get_nodes_in_group(&"police"):
		if not is_instance_valid(p_v) or not (p_v is Police) or (p_v as Node).is_queued_for_deletion():
			continue
		var cop: Police = p_v as Police
		if cop.is_dead() or cop.state == Police.State.CAUGHT_PILE:
			continue
		if Vector2(cop.global_position.x - center.x, cop.global_position.z - center.z).length() <= radius:
			out.append(cop)
	return out


func pull_police(center: Vector3, radius: float, dist: float, stop_at: float = 1.1) -> void:
	# 把范围内的警察往中心拖，走碰撞，不会穿墙
	for cop: Police in police_in_radius(center, radius):
		var gap: float = Vector2(cop.global_position.x - center.x, cop.global_position.z - center.z).length() - stop_at
		if gap > 0.02:
			cop.move_and_collide(get_flat_dir(cop.global_position, center) * minf(dist, gap))


func find_next_enemy(origin: Vector3, max_range: float, exclude: Dictionary) -> Node3D:
	# 找没打过的最近敌人，连招用；警察优先，其次地面 Boss
	var best: Node3D = null
	var best_d: float = max_range
	for cop: Police in police_in_radius(origin, max_range):
		if exclude.has(cop.get_instance_id()):
			continue
		var d: float = Vector2(cop.global_position.x - origin.x, cop.global_position.z - origin.z).length()
		if d <= best_d:
			best_d = d
			best = cop
	if best != null:
		return best
	for grp: StringName in [&"maodie_boss", &"tanks", &"police_mechs", &"helicopters"]:
		for b_v: Variant in get_tree().get_nodes_in_group(grp):
			if not is_instance_valid(b_v) or not (b_v is Node3D) or (b_v as Node).is_queued_for_deletion() or exclude.has(b_v.get_instance_id()):
				continue
			if (b_v.has_method("is_defeated") and bool(b_v.call("is_defeated"))) or (b_v.has_method("is_destroyed") and bool(b_v.call("is_destroyed"))):
				continue
			var b3d: Node3D = b_v as Node3D
			var d2: float = Vector2(b3d.global_position.x - origin.x, b3d.global_position.z - origin.z).length()
			if d2 <= best_d:
				best_d = d2
				best = b3d
	return best


func spawn_linger(mode: String, pos: Vector3, conf: Dictionary = {}) -> void:
	# 招式结束后还留在场上的效果（灼烧、余韵斩、侧翼篮球）
	var parent: Node3D = get_vfx_parent()
	if parent == null:
		return
	var node := SkillLinger.new()
	node.name = "SkillLinger_%s" % mode
	parent.add_child(node)
	node.global_position = pos
	node.begin(mode, self, conf)


func get_vfx_parent() -> Node3D:
	var vfx_layer: Node3D = FX.get_vfx_layer()
	if is_instance_valid(vfx_layer):
		return vfx_layer
	if is_instance_valid(player) and player.get_parent() is Node3D:
		return player.get_parent() as Node3D
	return null


func get_flat_dir(from_pos: Vector3, to_pos: Vector3, fallback: Vector3 = Vector3(0.0, 0.0, -1.0)) -> Vector3:
	var d := Vector3(to_pos.x - from_pos.x, 0.0, to_pos.z - from_pos.z)
	if d.length_squared() > 0.0004:
		return d.normalized()
	var fb := Vector3(fallback.x, 0.0, fallback.z)
	return fb.normalized() if fb.length_squared() > 0.0004 else Vector3(0.0, 0.0, -1.0)


func is_point_on_screen(world_pos: Vector3) -> bool:
	var tree: SceneTree = get_tree()
	if tree == null or tree.root == null:
		return true
	var vp: Viewport = tree.root.get_viewport()
	var cam: Camera3D = vp.get_camera_3d() if vp != null else null
	if cam == null:
		if is_instance_valid(player):
			return Vector2(world_pos.x - player.global_position.x, world_pos.z - player.global_position.z).length() <= Tuning.SKILL_SLASH_FALLBACK_RADIUS
		return true
	if cam.is_position_behind(world_pos):
		return false
	var vp_sz: Vector2 = vp.get_visible_rect().size
	if vp_sz.x <= 1.0 or vp_sz.y <= 1.0:
		if is_instance_valid(player):
			return Vector2(world_pos.x - player.global_position.x, world_pos.z - player.global_position.z).length() <= Tuning.SKILL_SLASH_FALLBACK_RADIUS
		return true
	var sp: Vector2 = cam.unproject_position(world_pos)
	var pad: float = 48.0
	return sp.x >= -pad and sp.x <= vp_sz.x + pad and sp.y >= -pad and sp.y <= vp_sz.y + pad


func apply_armor_cracks(target: Node3D, crack_layers: int, instant_break: bool = false) -> bool:
	if not is_instance_valid(target):
		return false
	if crack_layers <= 0 and not instant_break:
		return false

	# 1. 装甲车（走现有 cracks 与 break_left 接口，不改 armored_tank.gd）
	if target is ArmoredTank:
		var tank: ArmoredTank = target as ArmoredTank
		if tank.is_destroyed() or tank.break_left > 0.0:
			return false
		if instant_break:
			tank.break_left = Tuning.ARMOR_BREAK_SEC
			tank.cracks.shatter(tank.global_position + Vector3.UP * Tuning.ARMOR_TANK_HEIGHT)
			return true
		if tank.cracks.strike_stacks(tank, Tuning.ARMOR_TANK_HEIGHT, crack_layers, Tuning.ARMOR_CRACK_STACKS):
			tank.break_left = Tuning.ARMOR_BREAK_SEC
			tank.cracks.shatter(tank.global_position + Vector3.UP * Tuning.ARMOR_TANK_HEIGHT)
			return true
		return false

	# 2. 警用机甲 Boss（外甲）
	if target is PoliceMech:
		var mech: PoliceMech = target as PoliceMech
		if mech.is_defeated() or not mech.has_armor():
			return false
		if instant_break:
			mech._trigger_armor_break()
			mech._enter_hurt_stagger(true)
			return true
		if mech.cracks.strike_stacks(mech, Tuning.ARMOR_MECH_HEIGHT, crack_layers, Tuning.ARMOR_MECH_STACKS):
			mech._trigger_armor_break()
			mech._enter_hurt_stagger(true)
			return true
		return false

	# 3. 防暴警盾牌
	if target is Police:
		var cop: Police = target as Police
		if cop.is_dead() or not cop._has_shield:
			return false
		if instant_break:
			cop._lose_shield()
			return true
		if cop.cracks.strike_stacks(cop, Tuning.ARMOR_SHIELD_HEIGHT, crack_layers, Tuning.ARMOR_SHIELD_HITS):
			cop._lose_shield()
			return true
		return false

	return false


func hit_police(
	cop: Police,
	hit_dir: Vector3,
	damage: int,
	knockback_dist: float,
	stun_sec: float,
	crack_layers: int = 0,
	instant_break: bool = false,
	popup_text: String = "",
	popup_color: Color = Color.TRANSPARENT,
	custom_sfx: String = "",
	suppress_hitstop: bool = true
) -> int:
	if not is_instance_valid(cop) or cop.is_dead() or cop.state == Police.State.CAUGHT_PILE:
		return 0
	apply_armor_cracks(cop, crack_layers, instant_break)
	var kb_spd: float = clampf(sqrt(maxf(knockback_dist, 0.2) * 32.0), 6.0, 24.0)
	var before_hp: int = cop.hp
	var dealt: int = cop.take_weapon_hit(
		hit_dir,
		player.global_position if is_instance_valid(player) else cop.global_position,
		maxi(1, damage),
		knockback_dist,
		kb_spd,
		stun_sec,
		"skill_" + skill_id,
		instant_break,
		custom_sfx,
		popup_text,
		popup_color,
		suppress_hitstop,
		false
	)
	var actual: int = maxi(dealt, maxi(0, before_hp - cop.hp))
	if actual > 0:
		stat_hit += 1
		stat_dmg += actual
	return actual


func hit_all_bosses_in_radius(
	center: Vector3,
	radius: float,
	base_damage: int,
	source_label: String,
	crack_layers: int = 0,
	instant_break: bool = false,
	can_hit_heli: bool = true, # 以前默认打不到天上，直升机几乎免疫所有招式
	boss_dmg_mult: float = 1.0,
	already_hit_ids: Dictionary = {}
) -> int:
	var tree: SceneTree = get_tree()
	if tree == null:
		return 0
	var hit_cnt: int = 0
	var eff_dmg: int = maxi(1, int(roundf(float(base_damage) * boss_dmg_mult)))

	# 1. 耄耋 / 课本 / 奶蛙（全部在 maodie_boss 组）
	for m_v: Variant in tree.get_nodes_in_group(&"maodie_boss").duplicate():
		if not is_instance_valid(m_v) or not (m_v is Node3D) or (m_v as Node).is_queued_for_deletion():
			continue
		var m3d: Node3D = m_v as Node3D
		if already_hit_ids.has(m3d.get_instance_id()):
			continue
		if m3d.has_method("is_defeated") and bool(m3d.call("is_defeated")):
			continue
		var hit_m: bool = false
		if m3d.has_method("intersects_circle_xz"):
			hit_m = bool(m3d.call("intersects_circle_xz", center, radius))
		else:
			var hr: float = float(m3d.call("get_hit_radius")) if m3d.has_method("get_hit_radius") else Tuning.MAODIE_HIT_RADIUS
			hit_m = Vector2(m3d.global_position.x - center.x, m3d.global_position.z - center.z).length() <= radius + hr
		if hit_m and m3d.has_method("take_damage"):
			already_hit_ids[m3d.get_instance_id()] = true
			var d_dir: Vector3 = get_flat_dir(center, m3d.global_position)
			var pre_hp: int = int(m3d.get("hp")) if m3d.get("hp") != null else eff_dmg
			m3d.call("take_damage", eff_dmg, d_dir, m3d.global_position + Vector3(0.0, 1.4, 0.0), source_label, true)
			var post_hp: int = int(m3d.get("hp")) if m3d.get("hp") != null else maxi(0, pre_hp - eff_dmg)
			var dealt_m: int = maxi(1, pre_hp - post_hp) if pre_hp > post_hp else eff_dmg
			stat_hit += 1
			stat_dmg += dealt_m
			hit_cnt += 1

	# 2. 装甲车
	for t_v: Variant in tree.get_nodes_in_group(&"tanks").duplicate():
		if not is_instance_valid(t_v) or not (t_v is ArmoredTank) or (t_v as Node).is_queued_for_deletion():
			continue
		var tank: ArmoredTank = t_v as ArmoredTank
		if already_hit_ids.has(tank.get_instance_id()) or tank.is_destroyed():
			continue
		var d_t: float = Vector2(tank.global_position.x - center.x, tank.global_position.z - center.z).length()
		if d_t <= radius + tank.get_hull_radius():
			already_hit_ids[tank.get_instance_id()] = true
			var pre_hp: int = tank.hp
			var broke_arm: bool = apply_armor_cracks(tank, crack_layers, instant_break)
			var total_t_dmg: int = eff_dmg + (roundi(float(tank.max_hp) * Tuning.ARMOR_TANK_FRACTURE) if broke_arm else 0)
			tank.take_heavy_damage(total_t_dmg, source_label, tank.global_position + Vector3(0.0, 1.2, 0.0))
			var dealt_t: int = maxi(0, pre_hp - tank.hp)
			if dealt_t > 0:
				stat_hit += 1
				stat_dmg += dealt_t
				hit_cnt += 1

	# 3. 警用机甲 Boss
	for mc_v: Variant in tree.get_nodes_in_group(&"police_mechs").duplicate():
		if not is_instance_valid(mc_v) or not (mc_v is PoliceMech) or (mc_v as Node).is_queued_for_deletion():
			continue
		var mech: PoliceMech = mc_v as PoliceMech
		if already_hit_ids.has(mech.get_instance_id()) or mech.is_defeated():
			continue
		var d_mc: float = Vector2(mech.global_position.x - center.x, mech.global_position.z - center.z).length()
		if d_mc <= radius + Tuning.MECH_BODY_RADIUS:
			already_hit_ids[mech.get_instance_id()] = true
			var pre_hp: int = mech.hp
			apply_armor_cracks(mech, crack_layers, instant_break)
			mech.take_heavy_damage(eff_dmg, source_label, mech.global_position + Vector3(0.0, 2.0, 0.0))
			var dealt_mc: int = maxi(0, pre_hp - mech.hp)
			if dealt_mc > 0:
				stat_hit += 1
				stat_dmg += dealt_mc
				hit_cnt += 1

	# 4. 警用直升机
	if can_hit_heli:
		for h_v: Variant in tree.get_nodes_in_group(&"helicopters").duplicate():
			if not is_instance_valid(h_v) or not (h_v is PoliceHelicopter) or (h_v as Node).is_queued_for_deletion():
				continue
			var heli: PoliceHelicopter = h_v as PoliceHelicopter
			if already_hit_ids.has(heli.get_instance_id()) or heli.is_destroyed():
				continue
			var d_h: float = Vector2(heli.global_position.x - center.x, heli.global_position.z - center.z).length()
			if d_h <= radius + 2.2:
				already_hit_ids[heli.get_instance_id()] = true
				var pre_hp: int = heli.hp
				heli.take_damage(eff_dmg, source_label, heli.global_position)
				var dealt_h: int = maxi(0, pre_hp - heli.hp)
				if dealt_h > 0:
					stat_hit += 1
					stat_dmg += dealt_h
					hit_cnt += 1

	return hit_cnt


func hit_single_boss(
	boss: Node3D,
	hit_dir: Vector3,
	base_damage: int,
	source_label: String,
	crack_layers: int = 0,
	instant_break: bool = false,
	boss_dmg_mult: float = 1.0
) -> int:
	if not is_instance_valid(boss):
		return 0
	var eff_dmg: int = maxi(1, int(roundf(float(base_damage) * boss_dmg_mult)))
	if boss is ArmoredTank:
		var tank: ArmoredTank = boss as ArmoredTank
		if tank.is_destroyed():
			return 0
		var pre_hp: int = tank.hp
		var broke_arm: bool = apply_armor_cracks(tank, crack_layers, instant_break)
		var total_t_dmg: int = eff_dmg + (roundi(float(tank.max_hp) * Tuning.ARMOR_TANK_FRACTURE) if broke_arm else 0)
		tank.take_heavy_damage(total_t_dmg, source_label, tank.global_position + Vector3(0.0, 1.2, 0.0))
		var dealt: int = maxi(0, pre_hp - tank.hp)
		if dealt > 0:
			stat_hit += 1
			stat_dmg += dealt
		return dealt
	if boss is PoliceMech:
		var mech: PoliceMech = boss as PoliceMech
		if mech.is_defeated():
			return 0
		var pre_hp: int = mech.hp
		apply_armor_cracks(mech, crack_layers, instant_break)
		mech.take_heavy_damage(eff_dmg, source_label, mech.global_position + Vector3(0.0, 2.0, 0.0))
		var dealt: int = maxi(0, pre_hp - mech.hp)
		if dealt > 0:
			stat_hit += 1
			stat_dmg += dealt
		return dealt
	if boss is PoliceHelicopter:
		var heli: PoliceHelicopter = boss as PoliceHelicopter
		if heli.is_destroyed():
			return 0
		var pre_hp: int = heli.hp
		heli.take_damage(eff_dmg, source_label, heli.global_position)
		var dealt: int = maxi(0, pre_hp - heli.hp)
		if dealt > 0:
			stat_hit += 1
			stat_dmg += dealt
		return dealt
	if boss.has_method("take_damage"):
		if boss.has_method("is_defeated") and bool(boss.call("is_defeated")):
			return 0
		var pre_hp: int = int(boss.get("hp")) if boss.get("hp") != null else eff_dmg
		boss.call("take_damage", eff_dmg, hit_dir, boss.global_position + Vector3(0.0, 1.4, 0.0), source_label, true)
		var post_hp: int = int(boss.get("hp")) if boss.get("hp") != null else maxi(0, pre_hp - eff_dmg)
		var dealt: int = maxi(1, pre_hp - post_hp) if pre_hp > post_hp else eff_dmg
		stat_hit += 1
		stat_dmg += dealt
		return dealt
	return 0


func hit_breakables_and_walls_in_radius(
	center: Vector3,
	radius: float,
	prop_damage: int,
	wall_damage: int,
	impulse_mult: float = 3.0,
	crush_all: bool = false
) -> int:
	var tree: SceneTree = get_tree()
	if tree == null:
		return 0
	var broke_now: int = 0
	var center_mid := Vector3(center.x, center.y + 0.6, center.z)

	for node_v: Variant in tree.get_nodes_in_group(&"breakables").duplicate():
		if not is_instance_valid(node_v) or not (node_v is Breakable):
			continue
		var b: Breakable = node_v as Breakable
		if b.is_broken():
			continue
		var closest: Vector3 = b.get_closest_point_to(center_mid)
		if Vector2(closest.x - center.x, closest.z - center.z).length() > radius:
			continue
		var out_dir: Vector3 = get_flat_dir(center, b.global_position)
		var dmg_b: int = (b.max_hp + 50) if crush_all else maxi(1, prop_damage)
		var was_broken: bool = b.is_broken()
		b.take_hit(dmg_b, out_dir, closest, false, impulse_mult, true)
		if not was_broken and b.is_broken():
			broke_now += 1
			stat_broke += 1

	for w_v: Variant in tree.get_nodes_in_group(&"wall_panels").duplicate():
		if not is_instance_valid(w_v) or not (w_v is Node3D):
			continue
		var wp: Node3D = w_v as Node3D
		if not wp.has_method("is_broken") or bool(wp.call("is_broken")):
			continue
		var closest_w: Vector3 = wp.call("get_closest_point_to", center_mid) as Vector3
		if Vector2(closest_w.x - center.x, closest_w.z - center.z).length() > radius:
			continue
		var w_center: Vector3 = wp.call("get_world_center") as Vector3
		var out_w: Vector3 = get_flat_dir(center, w_center)
		var w_max_hp: int = int(wp.get(&"max_hp"))
		var dmg_w: int = (w_max_hp + 50) if crush_all else maxi(1, wall_damage)
		var broke_w: bool = bool(wp.call("take_hit", dmg_w, out_w, closest_w, false, true, true))
		if broke_w:
			broke_now += 1
			stat_broke += 1

	# 额外波及自爆无人机与高压水枪车
	for dr_v: Variant in tree.get_nodes_in_group(&"suicide_drones").duplicate():
		if is_instance_valid(dr_v) and dr_v is Node3D:
			var dr3d: Node3D = dr_v as Node3D
			if Vector2(dr3d.global_position.x - center.x, dr3d.global_position.z - center.z).length() <= radius + 0.8:
				if dr3d.has_method("crash_destroy"):
					dr3d.call("crash_destroy")
					stat_hit += 1
	for wt_v: Variant in tree.get_nodes_in_group(&"water_trucks").duplicate():
		if is_instance_valid(wt_v) and wt_v is Node3D:
			var wt3d: Node3D = wt_v as Node3D
			if Vector2(wt3d.global_position.x - center.x, wt3d.global_position.z - center.z).length() <= radius + 2.0:
				if wt3d.has_method("take_player_damage"):
					wt3d.call("take_player_damage", maxi(4, prop_damage), wt3d.global_position + Vector3(0.0, 1.2, 0.0), "skill_" + skill_id)
					stat_hit += 1

	return broke_now


func find_nearest_helicopter(origin: Vector3, max_range: float) -> PoliceHelicopter:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	var best_h: PoliceHelicopter = null
	var best_d2: float = max_range * max_range
	for h_v: Variant in tree.get_nodes_in_group(&"helicopters"):
		if not is_instance_valid(h_v) or not (h_v is PoliceHelicopter) or (h_v as Node).is_queued_for_deletion():
			continue
		var heli: PoliceHelicopter = h_v as PoliceHelicopter
		if heli.is_destroyed():
			continue
		var d2: float = Vector2(heli.global_position.x - origin.x, heli.global_position.z - origin.z).length_squared()
		if d2 <= best_d2:
			best_d2 = d2
			best_h = heli
	return best_h


## 扑过去的招式找第一个目标：平时找最近的；手机上拖了方向，就挑那个方向上最近的，那边没人就朝那边空放
func first_enemy(max_range: float, aim_dir: Vector3) -> Node3D:
	if Keys.touch and is_instance_valid(Keys.pad) and Keys.pad.call("is_aimed"):
		return Keys.pad.call("foe_toward", player, aim_dir, max_range)
	return find_nearest_enemy(player.global_position, max_range, true, true)


func find_nearest_enemy(origin: Vector3, max_range: float, include_ground_bosses: bool = true, include_heli: bool = false) -> Node3D:
	include_heli = include_heli or include_ground_bosses # 直升机和地面重兵一样能锁
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	var best_cop: Node3D = null
	var best_cop_d2: float = max_range * max_range
	for p_v: Variant in tree.get_nodes_in_group(&"police"):
		if not is_instance_valid(p_v) or not (p_v is Police) or (p_v as Node).is_queued_for_deletion():
			continue
		var cop: Police = p_v as Police
		if cop.is_dead() or cop.state == Police.State.CAUGHT_PILE:
			continue
		var d2: float = Vector2(cop.global_position.x - origin.x, cop.global_position.z - origin.z).length_squared()
		if d2 <= best_cop_d2:
			best_cop_d2 = d2
			best_cop = cop
	if best_cop != null:
		return best_cop

	if not include_ground_bosses and not include_heli:
		return null
	var best_boss: Node3D = null
	var best_boss_d2: float = max_range * max_range
	if include_ground_bosses:
		for grp: StringName in [&"maodie_boss", &"tanks", &"police_mechs", &"helicopters"]:
			for b_v: Variant in tree.get_nodes_in_group(grp):
				if not is_instance_valid(b_v) or not (b_v is Node3D) or (b_v as Node).is_queued_for_deletion():
					continue
				if b_v.has_method("is_defeated") and bool(b_v.call("is_defeated")):
					continue
				if b_v.has_method("is_destroyed") and bool(b_v.call("is_destroyed")):
					continue
				var b3d: Node3D = b_v as Node3D
				var d2: float = Vector2(b3d.global_position.x - origin.x, b3d.global_position.z - origin.z).length_squared()
				if d2 <= best_boss_d2:
					best_boss_d2 = d2
					best_boss = b3d
	if include_heli:
		var heli_r: float = max_range + 2.2
		var best_h_d2: float = heli_r * heli_r
		for h_v: Variant in tree.get_nodes_in_group(&"helicopters"):
			if not is_instance_valid(h_v) or not (h_v is PoliceHelicopter) or (h_v as Node).is_queued_for_deletion():
				continue
			var heli: PoliceHelicopter = h_v as PoliceHelicopter
			if heli.is_destroyed():
				continue
			var d2: float = Vector2(heli.global_position.x - origin.x, heli.global_position.z - origin.z).length_squared()
			if d2 <= best_h_d2 and (best_boss == null or d2 < best_boss_d2):
				best_boss_d2 = d2
				best_h_d2 = d2
				best_boss = heli
	return best_boss
