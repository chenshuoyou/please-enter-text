class_name PlayChecks
extends UptreeChecks
## 武器类型、命运牌、塔罗搭档的单测，由 nailong_tests 调用。造人、瞄准这些沿用 UptreeChecks

var g: GadgetWeapons


func run(host: Node, world: Node, player: Player) -> void:
	t = host
	w = world
	p = player
	b = RunState.build
	g = p.get_gadgets()
	var lv: int = Investigation.wanted_level
	Investigation.set_paused(true)
	RunState.run_ended = false
	p.global_position = o
	p.get_weapon_mods().set_physics_process(false)
	g.set_physics_process(false)
	p.set_physics_process(false)
	p.set_process(false)
	_clear()
	_type_checks()
	await _gadget_checks()
	await _more_checks()
	await _dash_checks()
	_branch_checks()
	_fate_checks()
	_clear()
	b.reset_for_run()
	g.clear()
	Investigation.wanted_level = lv
	p.get_weapon_mods().set_physics_process(true)
	g.set_physics_process(true)
	p.set_physics_process(true)
	p.set_process(true)


# --- 类型与换家伙 ---
func _type_checks() -> void:
	b.reset_for_run()
	Investigation.wanted_level = 6
	b._choice_offer_count = 3
	var seen: Dictionary = {}
	var forms: Dictionary = {}
	for i: int in range(300):
		for x: Dictionary in b._generate_choice_options(false):
			if x["choice_type"] == "new_weapon":
				seen[x["weapon_id"]] = true
			if String(x.get("weapon_mod", "")).begins_with("form_"):
				forms[x["weapon_mod"]] = true
	t.check(not (seen.has("bat") or seen.has("katana") or seen.has("pan") or seen.has("fish") or seen.has("shotgun")), "wt_branches_never_offered_as_new")
	t.check(seen.size() == 15 and forms.size() == 4, "wt_all_types_and_forms_offered")
	b.upgrade_weapon("bat", "form_fish")
	t.check(not b.has_weapon("bat") and int(b.get_weapon_entry("fish")["level"]) == 2 and b.get_weapon_count() == 1, "wt_swap_keeps_slot")
	t.check(b.owns_weapon_type("katana") and not b.can_take_weapon("bat") and not b.can_take_weapon("shotgun") and b.can_take_weapon("nailgun"), "wt_one_per_type")
	var n: int = 0
	for wid: String in ["nailgun", "robot", "banana", "speaker", "swatter", "rocket"]:
		n += int(b.add_weapon(wid))
	t.check(n == 5 and b.get_weapon_count() == 6 and not b.can_add_weapon(), "wt_six_slots")
	# 每一把都至少有一条别人没有的岔路；没有两把是同一对
	var uses: Dictionary = {}
	for wid: String in WeaponDefs.ALL_WEAPON_IDS:
		for lv: int in WeaponModDefs.FORK_LEVELS:
			for m: String in WeaponModDefs.get_fork(wid, lv):
				if WeaponModDefs.form_weapon(m).is_empty():
					uses[m] = int(uses.get(m, 0)) + 1
	var own: bool = true
	for wid: String in WeaponDefs.ALL_WEAPON_IDS:
		var has_own: bool = false
		for lv: int in WeaponModDefs.FORK_LEVELS:
			for m: String in WeaponModDefs.get_fork(wid, lv):
				has_own = has_own or int(uses.get(m, 0)) == 1
		own = own and (has_own or wid == "bat")
		if not has_own:
			print("[Play] 没有独有岔路：", wid)
	t.check(own, "wt_every_weapon_has_its_own_fork")
	for wid: String in ["robot", "banana", "speaker", "swatter", "trash_ball", "laser_pen", "vacuum", "plunger"]:
		t.check(P5Kit.weapon_icon(wid) != null and not ItemDefs.get_def(WeaponDefs.get_evolve_item_id(wid)).is_empty(), "wt_icon_and_recipe_%s" % wid)


# --- 四种新武器 ---
func _gear(wid: String, lv: int, mods: Array, evo: bool = false) -> void:
	_clear()
	g.clear()
	g.stats.clear()
	b.reset_for_run()
	b.add_weapon(wid, lv)
	b.get_weapon_entry(wid)["mods"] = mods
	b.get_weapon_entry(wid)["evolved"] = evo
	p.get_weapon_mods().reset()
	p.global_position = o
	_aim(Vector3(0, 0, -4))


func _fire(wid: String, dmg: int = 10) -> void:
	var e: Dictionary = b.get_weapon_entry(wid)
	var st: Dictionary = WeaponDefs.get_level_stats(wid, int(e["level"]), bool(e["evolved"]))
	g.fire(wid, int(e["level"]), bool(e["evolved"]), dmg, float(st["range"]), float(st["kb_mult"]))


func _run(sec: float) -> void:
	for i: int in range(ceili(sec * 30.0)):
		g.step(1.0 / 30.0)


func _gadget_checks() -> void:
	# 跟班：自己跑过去撞
	_gear("robot", 1, [])
	var c: Police = _cop(Vector3(3, 0, -3))
	await t.get_tree().physics_frame
	for i: int in range(4):
		_fire("robot")
		_run(0.9)
	t.check(c.hp <= 4000 - 20 and int(g.stats.get("ram", 0)) >= 2, "wt_robot_hunts_by_itself")
	_gear("robot", 4, ["twin", "selfdestruct", "wet", "vacuum"], true)
	c = _cop(Vector3(2, 0, -2))
	_cop(Vector3(2.6, 0, -2.6))
	await t.get_tree().physics_frame
	for i: int in range(26):
		_fire("robot")
		_run(0.45)
	print("[Play] robot ", g.stats)
	t.check(g._robots.size() == 2 and g.stats.has("selfdestruct") and g.stats.has("wet") and g.stats.has("sweep") and g.stats.has("vacuum"), "wt_robot_forks_fire")
	b.weapons.clear()
	_run(0.1)
	t.check(g._robots.is_empty(), "wt_robot_leaves_with_weapon")

	# 陷阱：踩到就滑
	_gear("banana", 1, [])
	c = _cop(Vector3(0, 0, -4))
	await t.get_tree().physics_frame
	_fire("banana")
	t.check(g._peels.size() == 1 and c.hp == 4000, "wt_peel_waits")
	c.global_position = (g._peels[0]["to"] as Vector3)
	_run(0.6)
	t.check(c.hp < 4000 and c.is_stunned() and int(g.stats["slip"]) == 1, "wt_peel_slips")
	_gear("banana", 4, ["triple", "bowling", "peel_boom"], true)
	for i: int in range(4):
		_cop(Vector3(i * 0.8 - 1.2, 0, -3))
	await t.get_tree().physics_frame
	for i: int in range(4):
		_fire("banana")
		_run(1.2)
	print("[Play] banana ", g.stats)
	t.check(g.stats.has("bowling") and g.stats.has("peel_boom") and g.stats.has("again") and g._peels.size() <= 18, "wt_banana_forks_fire")

	# 节拍：第 4 拍是重拍
	_gear("speaker", 1, [])
	c = _cop(Vector3(0, 0, -1.5))
	var lost: Array[int] = []
	for i: int in range(4):
		var before: int = c.hp
		_fire("speaker")
		_run(0.4)
		lost.append(before - c.hp)
	t.check(lost[0] == 10 and lost[2] == 10 and lost[3] == 25, "wt_fourth_beat_is_heavy")
	_gear("speaker", 5, ["bass", "tempo", "resonance", "dance"])
	c = _cop(Vector3(0, 0, -1.5))
	for i: int in range(12):
		_fire("speaker")
		_run(0.3)
	print("[Play] speaker ", g.stats)
	t.check(g.stats.has("resonance") and g.stats.has("dance") and g.cd_mult("speaker") < 0.9, "wt_speaker_forks_fire")

	# 电：一个接一个跳
	_gear("swatter", 1, [])
	var line: Array[Police] = []
	for i: int in range(6):
		line.append(_cop(Vector3(0, 0, -2.0 - i * 2.0)))
	_fire("swatter", 20)
	var hurt: int = line.filter(func(x: Police) -> bool: return x.hp < 4000).size()
	t.check(hurt == 4 and 4000 - line[0].hp > 4000 - line[3].hp, "wt_zap_jumps_three")
	_gear("swatter", 5, ["jumps", "paralyze", "net", "guard"], true)
	for i: int in range(6):
		_cop(Vector3(i * 1.5 - 3.0, 0, -3))
	_fire("swatter", 20)
	_run(1.0)
	print("[Play] swatter ", g.stats)
	t.check(g.stats.has("net") and g.stats.has("net_hit") and g.stats.has("paralyze") and int(g.stats["hop"]) == 6, "wt_swatter_forks_fire")


# 站着挨打的假 Boss：只记掉了多少血
class DummyBoss extends Node3D:
	var hp: int = 100000
	var hits: int = 0

	func get_hit_radius() -> float:
		return 1.0

	func take_damage(d: int, _a: Variant = null, _b: Variant = null, _c: Variant = null, _e: Variant = null) -> int:
		hp -= d
		hits += 1
		return d


func _boss(at: Vector3) -> DummyBoss:
	var d := DummyBoss.new()
	w.add_child(d)
	d.global_position = o + at
	d.add_to_group(&"maodie_boss")
	return d


# 假子弹：放在 projectiles 组里
class DummyShot extends Node3D:
	func is_parried() -> bool:
		return false


func _shot(at: Vector3) -> DummyShot:
	var d := DummyShot.new()
	w.add_child(d)
	d.global_position = o + at
	d.add_to_group(&"projectiles")
	return d


func _wall(at: Vector3) -> StaticBody3D:
	var s := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(8.0, 4.0, 0.4)
	cs.shape = bx
	s.add_child(cs)
	s.collision_layer = 1
	w.add_child(s)
	s.global_position = o + at + Vector3(0, 2, 0)
	return s


func _frames(n: int) -> void:
	# 顿帧按真实时间走，电脑忙不忙会差很多帧，所以顿住的帧不算数
	for i: int in range(n):
		await t.get_tree().physics_frame
		var guard: int = 0
		while Engine.time_scale < 0.5 and guard < 3000:
			guard += 1
			await t.get_tree().physics_frame


# --- 第二批新类型：滚、指挥、吞吐、拉扯 ---
func _more_checks() -> void:
	var m: GadgetMore = g.more
	# 垃圾球：碎东西会变大，大了撞 Boss 更疼，撞完瘪掉
	_gear("trash_ball", 1, [])
	_fire("trash_ball")
	var r0: float = m.ball_radius()
	for i: int in range(9):
		FX.item_broken.emit(p.global_position + Vector3(0, 0, -2), true)
	t.check(m.ball_radius() > r0 + 0.5 and is_equal_approx(float(m.ball["mass"]), GadgetMore.BALL_FULL), "wm_ball_grows_from_debris")
	var c: Police = _cop(Vector3(0, 0, -3))
	var bs: DummyBoss = _boss(Vector3(0, 0, -30))
	await _frames(1)
	_run(1.0)
	t.check(c.hp < 4000 and c.is_stunned(), "wm_ball_rolls_over_cop")
	p.global_position = o + Vector3(0, 0, -28)
	_run(1.0)
	t.check(int(g.stats.get("crash", 0)) == 1 and 100000 - bs.hp >= 60 and float(m.ball["mass"]) < 5.0, "wm_ball_big_crash_on_boss")
	_gear("trash_ball", 5, ["bigger", "kick", "sticky", "burst"], true)
	for i: int in range(5):
		_cop(Vector3(i * 0.9 - 1.8, 0, -3))
	_shot(Vector3(0, 0, -2))
	await _frames(1)
	for i: int in range(8):
		_fire("trash_ball")
		for k: int in range(3):
			FX.item_broken.emit(p.global_position + Vector3(0, 0, -2), true)
		_run(0.6)
	print("[Play] trash_ball ", g.stats)
	t.check(g.stats.has("kick") and g.stats.has("sticky") and g.stats.has("burst") and g.stats.has("ball_block"), "wm_ball_forks_fire")
	b.weapons.clear()
	_run(0.1)
	t.check(m.ball.is_empty(), "wm_ball_leaves_with_weapon")
	bs.free()

	# 逗猫激光笔：指哪扑哪；Boss 身上挂着挠
	_gear("laser_pen", 1, [])
	_aim(Vector3(4, 0, -4))
	c = _cop(Vector3(4, 0, -4))
	var c2: Police = _cop(Vector3(-5, 0, 2))
	await _frames(1)
	for i: int in range(5):
		_fire("laser_pen")
		_run(0.8)
	t.check(m.cats.size() == 2 and c.hp < 4000 and c2.hp == 4000, "wm_cats_go_where_mouse_points")
	_gear("laser_pen", 5, ["more_cats", "fat_cat", "again", "catnip"], true)
	for i: int in range(4):
		_cop(Vector3(i * 1.1 - 1.6, 0, -4))
	await _frames(1)
	for i: int in range(12):
		_fire("laser_pen")
		_run(0.75)
	print("[Play] laser_pen ", g.stats)
	t.check(m.cats.size() == 6 and g.stats.has("fat") and g.stats.has("again") and g.stats.has("catnip") and g.stats.has("laser_burn"), "wm_cat_forks_fire")
	_gear("laser_pen", 1, [])
	bs = _boss(Vector3(0, 0, -4))
	for i: int in range(5):
		_fire("laser_pen")
		_run(0.8)
	t.check(int(g.stats.get("ride", 0)) >= 2 and bs.hits >= 8, "wm_cats_hang_on_boss")
	bs.free()

	# 吸尘器：吸走子弹，攒满喷出去
	_gear("vacuum", 1, [])
	var s1: DummyShot = _shot(Vector3(0, 0, -2.5))
	var s2: DummyShot = _shot(Vector3(0, 0, 2.5))
	c = _cop(Vector3(0, 0, -3))
	await _frames(1)
	_run(0.1)
	await _frames(1)
	t.check(not is_instance_valid(s1) and is_instance_valid(s2) and int(m.vac["shots"]) == 1, "wm_vacuum_eats_bullets_in_front")
	var pull0: float = absf(c.global_position.z - o.z)
	for i: int in range(14):
		_fire("vacuum")
		_run(0.35)
	t.check(int(g.stats.get("spit", 0)) >= 1 and c.hp < 4000 - 60 and pull0 > 0.0, "wm_vacuum_spits_when_full")
	s2.free()
	_gear("vacuum", 5, ["long", "spray", "refund", "strong"], true)
	for i: int in range(4):
		_cop(Vector3(i * 1.1 - 1.6, 0, -4))
	_shot(Vector3(0, 0, 2.5))
	await _frames(1)
	for i: int in range(12):
		_fire("vacuum")
		_run(0.35)
	print("[Play] vacuum ", g.stats)
	t.check(g.stats.has("eat") and g.stats.has("spray") and g.stats.has("refund") and g.stats.has("hole"), "wm_vacuum_forks_fire")

	# 马桶搋：拽人到跟前；粘住 Boss 后冲刺能飞过去
	_gear("plunger", 1, [])
	c = _cop(Vector3(0, 0, -6))
	await _frames(1)
	_fire("plunger")
	_run(1.0)
	t.check(int(g.stats.get("yank", 0)) == 1 and c.global_position.distance_to(o) < 2.6 and c.hp < 4000, "wm_plunger_yanks_cop")
	_gear("plunger", 5, ["clash", "shield", "plow", "airburst"], true)
	for i: int in range(5):
		_cop(Vector3(i * 1.6 - 3.2, 0, -5.5))
	await _frames(1)
	for i: int in range(5):
		_fire("plunger")
		_run(1.3)
	print("[Play] plunger ", g.stats)
	t.check(g.stats.has("clash") and g.stats.has("shield") and g.stats.has("airburst") and g.stats.has("plow") and p.has_guard_shield(), "wm_plunger_forks_fire")
	p.set("_god_pan_shield", false)
	_gear("plunger", 1, [])
	var wall: StaticBody3D = _wall(Vector3(0, 0, -5))
	await _frames(2)
	_fire("plunger")
	_run(0.8)
	t.check(int(g.stats.get("yank_wall", 0)) == 1, "wm_plunger_grabs_wall")
	wall.free()
	_gear("plunger", 1, [])
	bs = _boss(Vector3(0, 0, -7))
	_fire("plunger")
	_run(0.5)
	t.check(m.grapple_target(Vector3.ZERO) == bs and m.grapple_target(Vector3(0, 0, 1)) == null, "wm_plunger_sticks_to_boss")
	var hp0: int = bs.hp
	await _dash(Vector3.ZERO, 40)
	print("[Play] rope ", p.get_dash_styles().stats, " p=", p.global_position, " dmg=", hp0 - bs.hp)
	t.check(p.get_dash_styles().stats.has("grapple") and p.global_position.distance_to(bs.global_position) < 3.4 and hp0 - bs.hp >= 20, "wm_dash_flies_along_rope")
	bs.free()
	_clear()


## 真的按一次冲刺，跑 n 个物理帧；again > 0 表示第几帧再按一次
func _dash(dir: Vector3, n: int, again: int = 0, attack: bool = false) -> void:
	p.set_physics_process(true)
	p.external_control = true
	p.external_move_dir = dir
	p.external_aim_pos = p.get_aim_world_pos()
	p.input_locked = false
	p.set("_dash_charges", 3)
	p.set("_dash_timer", 0.0)
	p.set("_weapon_silence_timer", 0.0)
	p.external_dash = true
	p.external_attack = attack
	for i: int in range(n):
		if again > 0 and i == again:
			p.external_dash = true
		await _frames(1)
	p.external_attack = false
	p.external_move_dir = Vector3.ZERO
	p.set_physics_process(false)


func _style(ids: Array, wid: String = "", lv: int = 1) -> DashStyles:
	_clear()
	g.clear()
	b.reset_for_run()
	if wid != "":
		b.weapons.clear()
		b.add_weapon(wid, lv)
	for id: String in ids:
		b.grant_dodge_node_directly(id)
	if float(p.get("_dash_timer")) > 0.0:
		p.call("_end_dash", false)
	p.global_position = o
	p.velocity = Vector3.ZERO
	p.set("_dash_timer", 0.0)
	Engine.time_scale = 1.0
	p.set("_paralyze_timer", 0.0)
	p.set("_wall_stun_timer", 0.0)
	p.set("_ext_knock_timer", 0.0)
	_aim(Vector3(0, 0, -4))
	var d: DashStyles = p.get_dash_styles()
	d.reset()
	d.stats.clear()
	return d


# --- 四种冲法、冲刺招 ---
func _dash_checks() -> void:
	# 选牌：第 2 次升级整手是冲法；选了一种就不再出别的；三张到顶
	b.reset_for_run()
	b._choice_offer_count = 2
	b._choice_open = true
	var opts: Array[Dictionary] = b._generate_choice_options(false)
	var brs: Dictionary = {}
	for x: Dictionary in opts:
		if x["choice_type"] == "dodge_node" and int(x["tier"]) == 1:
			brs[x["branch"]] = true
	t.check(opts.size() == 3 and brs.size() == 3, "ds_second_offer_picks_a_style")
	b.grant_dodge_node_directly("phantom_1")
	t.check(b.get_dash_style() == "phantom" and b.has_dodge_node("phantom_t2") and not DodgeTreeDefs.are_prereqs_met("iron_1", b._dodge_node_set) and DodgeTreeDefs.are_prereqs_met("phantom_2", b._dodge_node_set), "ds_only_one_style")
	for cnt: int in [5, 9]:
		b._choice_offer_count = cnt
		var hand: Array[Dictionary] = b._generate_choice_options(false)
		print("[Play] offer ", cnt, " ", hand.map(func(x: Dictionary) -> String: return "%s:%s" % [x["choice_type"], x["id"]]))
		for x: Dictionary in hand:
			if x["choice_type"] == "dodge_node":
				b.grant_dodge_node_directly(String(x["id"]))
				break
	b._choice_open = false
	t.check(b.get_dodge_branch_count("phantom") == 3 and b.has_dodge_node("phantom_t5"), "ds_three_cards_reach_the_top")
	var row: Dictionary = UpgradeTreeView.build_dodge_row(b)
	t.check((row["steps"] as Array).size() == 4 and int(row["steps"][0][1]["state"]) == 2 and int(row["steps"][0][0]["state"]) == 0 and int(row["steps"][2][0]["state"]) == 2, "ds_upgrade_tree_row")

	# 泥头车：顶着人走，拍到墙上
	var d: DashStyles = _style(["iron_1"])
	var c: Police = _cop(Vector3(0, 0, -2))
	var c2: Police = _cop(Vector3(0.5, 0, -2.6))
	var wall: StaticBody3D = _wall(Vector3(0, 0, -5.6))
	await _dash(Vector3(0, 0, -1), 45)
	print("[Play] truck ", d.stats, " cop z=", c.global_position.z)
	t.check(int(d.stats.get("carry", 0)) == 2 and d.stats.has("slam") and c.hp < 3990 and c2.hp < 3990 and c.global_position.z < -3.6, "ds_truck_slams_into_wall")
	wall.free()
	d = _style(["iron_1", "iron_2", "iron_3"])
	var bs: DummyBoss = _boss(Vector3(0, 0, -4.5))
	await _dash(Vector3(0, 0, -1), 20) # 别按太久，撞完还按着前进会自己走过去
	print("[Play] ram ", d.stats, " p=", p.global_position, " hits=", bs.hits)
	t.check(d.stats.has("ram_boss") and bs.hits >= 1 and p.global_position.z > bs.global_position.z + 0.6, "ds_truck_rams_boss")
	bs.free()

	# 影子：瞬移，再按一次换回来；离开的地方炸
	d = _style(["phantom_1", "phantom_2", "phantom_3"])
	await _dash(Vector3(0, 0, -1), 12)
	var far: Vector3 = p.global_position
	t.check(far.z < -3.5, "ds_blink_moves")
	d = _style(["phantom_1", "phantom_2", "phantom_3"])
	bs = _boss(Vector3(0, 0, -4.6))
	await _dash(Vector3(0, 0, -1), 40, 20)
	print("[Play] shadow ", d.stats, " hits=", bs.hits)
	t.check(d.stats.has("swap") and d.stats.has("swap_cut") and p.global_position.z > -3.2 and bs.hits >= 2, "ds_swap_back_cuts_boss")
	bs.free()

	# 滑板：能拐弯；再按一次跳起来砸
	d = _style(["mobility_1", "mobility_2"])
	t.check(int(p.get("_dash_max_charges")) == 2, "ds_skate_two_charges")
	await _dash(Vector3(0, 0, -1), 14)
	p.set_physics_process(true)
	p.external_move_dir = Vector3(1, 0, 0)
	await _frames(26)
	p.set_physics_process(false)
	print("[Play] skate ", d.stats, " at=", p.global_position)
	t.check(p.global_position.x > 1.6 and p.global_position.z < -1.2 and d.stats.has("drift"), "ds_skate_turns_and_drifts")
	d = _style(["mobility_1"])
	c = _cop(Vector3(1.2, 0, -4.4))
	await _dash(Vector3(0, 0, -1), 50, 18)
	print("[Play] ollie ", d.stats, " p=", p.global_position, " c=", c.global_position, " hp=", c.hp)
	t.check(d.stats.has("ollie") and c.hp < 4000, "ds_ollie_slam")

	# 钻井盖：地下打不着，出来顶飞；冷却从出来开始算
	d = _style(["manhole_1", "manhole_2", "manhole_3"])
	bs = _boss(Vector3(0, 0, -4))
	c = _cop(Vector3(0, 0, -8.5))
	await _dash(Vector3(0, 0, -1), 20)
	var hp0: int = p.hp
	t.check(d.is_digging() and not p.take_damage(5, o) and p.hp == hp0 and not (p.get("_char_sprite") as Node3D).visible, "ds_underground_is_safe")
	p.set_physics_process(true)
	p.external_move_dir = Vector3(0, 0, -1)
	for i: int in range(400): # 顶到人会顿帧，按真出来了为准
		await _frames(1)
		if not d.is_digging():
			break
	await _frames(40)
	p.external_move_dir = Vector3.ZERO
	p.set_physics_process(false)
	print("[Play] manhole ", d.stats, " z=", p.global_position.z)
	t.check(not d.is_digging() and (p.get("_char_sprite") as Node3D).visible and c.hp < 4000 and bs.hits >= 1 and d.stats.has("geyser") and d.stats.has("bump") and p.global_position.z < -7.0, "ds_manhole_pops_up")
	bs.free()

	# 冲刺招：跳砸、冲刺斩、连射
	d = _style(["iron_1"], "sledgehammer")
	bs = _boss(Vector3(0, 0, -7))
	await _dash(Vector3(0, 0, -1), 55, 0, true)
	t.check(d.stats.has("jump_slam") and bs.hits >= 1, "ds_hammer_jump_slam")
	bs.free()
	d = _style([], "katana")
	c = _cop(Vector3(0.6, 0, -2))
	await _dash(Vector3(0, 0, -1), 30, 0, true)
	t.check(d.stats.has("dash_slash") and c.hp < 4000, "ds_swing_dash_slash")
	d = _style([], "nailgun")
	await _dash(Vector3(0, 0, 1), 30)
	t.check(d.stats.has("gun_back") and not d.stats.has("gun"), "ds_gun_shoots_while_backing_off")
	p.external_control = false
	_style([])


# --- 老武器的新岔路 ---
func _branch_checks() -> void:
	var m: WeaponMods = _arm("pan", ["gong", "counter"])
	var c: Police = _cop(Vector3(0, 0, -2))
	var c2: Police = _cop(Vector3(-1.5, 0, 1.5))
	for i: int in range(Tuning.WTYPE_GONG_EVERY):
		_hit(c, "pan")
	t.check(int(m.stats.get("gong", 0)) == 1 and c2.hp < 4000, "wt_pan_gong")
	m.on_parry("pan")
	t.check(is_equal_approx(float(m.begin_attack("pan")["mult"]), 3.0) and is_equal_approx(float(m.begin_attack("pan")["mult"]), 1.0), "wt_pan_counter_once")
	m = _arm("fish", ["pity"])
	var got: int = 0
	for i: int in range(Tuning.WTYPE_FISH_PITY * 2):
		got += int(m.fish_pity(false))
	t.check(got == 2, "wt_fish_pity")
	m = _arm("shotgun", ["point_blank"])
	c = _cop(Vector3(0, 0, -2))
	c2 = _cop(Vector3(0, 0, -6))
	_hit(c, "shotgun")
	_hit(c2, "shotgun")
	t.check(4000 - c.hp == 18 and 4000 - c2.hp == 10, "wt_shotgun_point_blank")
	m = _arm("rocket", ["napalm"])
	g.clear()
	c = _cop(Vector3(0, 0, -3))
	m.on_blast(c.global_position, 3.0, "rocket", 12, false)
	_run(1.2)
	t.check(4000 - c.hp >= 8, "wt_rocket_napalm_burns")
	_arm("sledgehammer", ["aftershock"])
	g.clear()
	c = _cop(Vector3(0, 0, -2))
	g.aftershock(c.global_position, 9, 3.0, false)
	_run(0.3)
	var early: int = c.hp
	_run(0.4)
	t.check(early == 4000 and c.hp == 3991, "wt_sledge_aftershock")
	m = _arm("chainsaw", ["drag", "sawdust"])
	c = _cop(Vector3(0, 0, -4))
	m.step(1.0)
	m.sawdust(Vector3(0, 0, -1), 5)
	_hit(c, "chainsaw")
	t.check(4000 - c.hp == 15 and m.stats.has("drag") and m.stats.has("sawdust"), "wt_chainsaw_forks")


# --- 命运牌与塔罗搭档 ---
func _fate_checks() -> void:
	b.reset_for_run()
	t.check(FateDefs.offer([], 3).size() == 3 and FateDefs.all_ids().size() == 10, "fate_ten_cards")
	for id: String in FateDefs.all_ids():
		b.reset_for_run()
		b.take_fate(id)
		t.check(b.has_fate(id) and FateDefs.get_thumb(id) != null and not FateDefs.offer([id], 10).has(id), "fate_take_%s" % id)
	b.reset_for_run()
	t.check(b.fates.is_empty() and b.duos.is_empty(), "fate_reset_clears")
	for i: int in range(ArcanaDefs.PAIRS.size()):
		b.reset_for_run()
		var need: int = ArcanaDefs.pair_need_points(int(ArcanaDefs.PAIRS[i][0]))
		b.add_arcana_points(int(ArcanaDefs.PAIRS[i][0]), need)
		var half: bool = b.has_duo(i)
		b.add_arcana_points(int(ArcanaDefs.PAIRS[i][1]), ArcanaDefs.pair_need_points(int(ArcanaDefs.PAIRS[i][1])))
		t.check(not half and b.has_duo(i) and b.duo_missing(i) <= 0, "duo_%d_needs_both" % i)
	b.take_fate("emperor")
	var snap: Dictionary = b.capture_snapshot()
	b.reset_for_run()
	b.restore_snapshot(snap)
	t.check(b.has_fate("emperor") and b.has_duo(ArcanaDefs.PAIRS.size() - 1), "fate_duo_snapshot")
