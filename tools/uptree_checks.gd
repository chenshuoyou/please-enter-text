class_name UptreeChecks
extends RefCounted
## 升级树单测 + 实测数据（打印 [Upt]），由 nailong_tests 调用

var t: Node
var w: Node
var p: Player
var b: BuildState
var o := Vector3(0.0, Tuning.BLOCK_ROAD_Y, 0.0)


func run(host: Node, world: Node, player: Player) -> void:
	t = host
	w = world
	p = player
	b = RunState.build
	var lv: int = Investigation.wanted_level
	var cash: int = RunState.cash_on_hand
	Investigation.set_paused(true)
	p.global_position = o
	p.set("_is_caught", false)
	RunState.run_ended = false
	p.get_weapon_mods().set_physics_process(false)
	p.set_physics_process(false)
	p.set_process(false)
	_clear()
	_state_checks()
	_offer_checks()
	_shop_checks()
	await _skill_checks()
	await _mod_checks()
	_clear()
	b.reset_for_run()
	Investigation.wanted_level = lv
	RunState.cash_on_hand = cash
	p.get_weapon_mods().set_physics_process(true)
	p.set_physics_process(true)
	p.set_process(true)


func _clear() -> void:
	var layer: Node = FX.get_vfx_layer()
	for d: Node in (layer.get_children() if is_instance_valid(layer) else []):
		if d is MemeRuntime.DadeStrikeNode:
			d.free()
	for g: StringName in [&"police", &"skill_lingers", &"bombs"]:
		for n: Node in t.get_tree().get_nodes_in_group(g).duplicate():
			if is_instance_valid(n):
				n.free()


func _cop(at: Vector3, hp: int = 4000, tier: int = PoliceTiers.Tier.PATROL) -> Police:
	var c := Police.new()
	c.setup(tier, p, [], 1.0, 1.0)
	w.add_child(c)
	c.global_position = o + at
	c.max_hp = hp
	c.hp = hp
	c.force_downed_roll = 1.0
	c.set_physics_process(false)
	return c


func _aim(at: Vector3) -> void:
	p.set("_aim_world_pos", o + at)
	p.set("_aim_dir", Vector3(at.x, 0.0, at.z).normalized())


# --- 状态与存档 ---
func _state_checks() -> void:
	b.reset_for_run()
	t.check(b.get_skill_count() == 0 and b.free_rerolls_left == Tuning.UPT_REROLL_FREE, "upt_reset_clean")
	b.grant_starter_skill()
	t.check(b.has_skill("slam"), "upt_starter_skill_slam")
	t.check(b.upgrade_skill("slam") == 2 and b.get_skill_branch("slam").is_empty(), "upt_skill_lv2_no_branch")
	t.check(b.upgrade_skill("slam", "b") == 3 and b.get_skill_branch("slam") == "b", "upt_skill_lv3_branch")
	t.check(b.upgrade_skill("slam", "a") == 3 and b.get_skill_branch("slam") == "b", "upt_skill_branch_locked")
	b.upgrade_weapon("bat", "form_bat")
	b.upgrade_weapon("bat")
	b.upgrade_weapon("bat", "frenzy")
	var snap: Dictionary = b.capture_snapshot()
	b.equip_skill("palm")
	b._pending_replace_skill_id = "roar"
	b.resolve_skill_replace(0)
	t.check(b.has_skill("roar") and b.get_skill_level("slam") == 1, "upt_replaced_skill_loses_level")
	b.reset_for_run()
	t.check(b.get_skill_level("slam") == 1 and (b.get_weapon_entry("bat")["mods"] as Array).is_empty(), "upt_reset_clears_upgrades")
	b.restore_snapshot(snap)
	t.check(b.get_skill_level("slam") == 3 and b.get_skill_branch("slam") == "b" and WeaponMods.has("bat", "frenzy"), "upt_snapshot_restores")
	# 暂停页升级树：选的亮、放弃的暗、没到的留着
	var tree := UpgradeTreeView.new()
	tree.size = Vector2(560.0, 500.0)
	w.add_child(tree)
	tree.refresh(b)
	var srow: Dictionary = UpgradeTreeView.build_skill_row(b, "slam")
	var wrow: Dictionary = UpgradeTreeView.build_weapon_row(b.get_weapon_entry("bat"))
	t.check(srow["steps"].size() == 3 and srow["steps"][2][0]["state"] == 0 and srow["steps"][2][1]["state"] == 2, "upt_tree_skill_branch_lit")
	var picks: Array = wrow["steps"][3].map(func(n: Dictionary) -> int: return n["state"])
	t.check(wrow["steps"].size() == Tuning.WEAPON_MAX_LEVEL + 1 and picks == [0, 2] and wrow["steps"][1][0]["state"] == 2 and wrow["steps"][4][0]["state"] == 1, "upt_tree_weapon_fork_lit")
	t.check(tree.get_child_count() == 2 + b.get_weapons().size() and (tree.get_child(0) as UpgradeTreeView.TreeRow).hits.size() == 4, "upt_tree_rows")
	tree.free()
	b.add_weapon("katana", 4)
	t.check(b.get_weapon_entry("katana")["mods"] == ["form_katana", "bleed"], "upt_high_level_weapon_gets_mods")
	var forks_ok: bool = true
	for wid: String in WeaponDefs.ALL_WEAPON_IDS:
		for flv: int in WeaponModDefs.FORK_LEVELS:
			var f: Array = WeaponModDefs.get_fork(wid, flv)
			forks_ok = forks_ok and f.size() >= 2 and WeaponModDefs.MODS.has(f[0]) and WeaponModDefs.MODS.has(f[1]) and f[0] != f[1]
	t.check(forks_ok, "upt_all_weapons_have_two_forks")
	for lv: int in range(1, 5):
		Investigation.wanted_level = lv
		var d: float = float(lv - 1)
		var plain: float = 1.0 + Tuning.POLICE_HP_LINEAR_PER_LV * d + Tuning.POLICE_HP_QUAD_PER_LV * d * d
		t.check(is_equal_approx(Investigation.get_police_hp_mult(), plain * Tuning.UPT_EARLY_HP[lv - 1]), "upt_early_hp_lv%d" % lv)


	var ex: float = Investigation.boss_expected_dps(14)
	t.check(is_equal_approx(ex, 32.0) and is_equal_approx(Investigation.boss_expected_dps(12), 25.0) and Investigation.boss_expected_dps(40) > 160.0, "upt_boss_expected_curve")
	t.check(is_equal_approx(Investigation.boss_dps_capped(30.0, 14), 30.0) and is_equal_approx(Investigation.boss_dps_capped(90.0, 14), ex * Tuning.BOSS_DPS_FOLLOW_CAP), "upt_boss_hp_stops_following")
	var strong: float = Investigation.boss_dps_capped(400.0, 14)
	t.check(is_equal_approx(strong / 400.0, Tuning.BOSS_MIN_TARGET_RATIO), "upt_boss_never_under_45_percent")


# --- 抽卡 ---
func _offer_checks() -> void:
	b.reset_for_run()
	b.grant_starter_skill()
	Investigation.wanted_level = 1
	var first: Array[Dictionary] = b._generate_choice_options(true)
	t.check(first.size() == 3 and first.all(func(x: Dictionary) -> bool: return x["choice_type"] == "skill"), "upt_first_offer_three_skills")
	Investigation.wanted_level = 6
	b._choice_offer_count = 3
	b.equip_skill("kick")
	b.upgrade_skill("slam")
	b.add_weapon("flail")
	b.grant_dodge_node_directly("iron_1")
	var size_ok: bool = true
	var pair_ok: bool = true
	var uniq_ok: bool = true
	var kinds: Dictionary = {}
	for i: int in range(400):
		var opts: Array[Dictionary] = b._generate_choice_options(false)
		size_ok = size_ok and opts.size() == 3
		var forks: Dictionary = {}
		var ids: Dictionary = {}
		for x: Dictionary in opts:
			kinds[x["choice_type"]] = int(kinds.get(x["choice_type"], 0)) + 1
			ids[x["id"]] = true
			var fk: String = String(x.get("fork_key", ""))
			if not fk.is_empty():
				forks[fk] = int(forks.get(fk, 0)) + 1
		uniq_ok = uniq_ok and ids.size() == opts.size()
		for k: Variant in forks:
			pair_ok = pair_ok and int(forks[k]) == (3 if String(k) == "wpn_bat_2" else 2)
	print("[Upt] offer kinds /400 = ", kinds)
	t.check(size_ok, "upt_offer_always_three")
	t.check(pair_ok and uniq_ok, "upt_fork_cards_come_in_pairs")
	t.check(kinds.has("weapon_upgrade") and kinds.has("skill_up") and kinds.has("dodge_node") and kinds.has("item") and kinds.has("new_weapon") and kinds.has("skill"), "upt_offer_covers_all_kinds")
	# 选中岔路
	var card: Dictionary = {}
	while card.is_empty():
		for x: Dictionary in b._generate_choice_options(false):
			if x.get("weapon_mod", "") == "wall_boom":
				card = x
	b._current_choice_options = [card]
	b._choice_open = true
	b.choose_item_by_index(0)
	t.check(int(b.get_weapon_entry("flail")["level"]) == 2 and b.get_weapon_entry("flail")["mods"] == ["wall_boom"], "upt_choose_weapon_fork")
	b._current_choice_options.assign(SkillDefs.build_upgrade_options("slam", 2))
	b._choice_open = true
	b.choose_item_by_index(1)
	t.check(b.get_skill_level("slam") == 3 and b.get_skill_branch("slam") == "b", "upt_choose_skill_fork")
	# 重随：2 次免费，然后 200、400，钱不够就不行
	b._current_choice_options = b._generate_choice_options(false)
	b._choice_open = true
	var rc: int = Tuning.UPT_REROLL_BASE * 6 # 通缉 6 级
	RunState.cash_on_hand = rc * 3 + 100
	b.reroll_current_choice()
	b.reroll_current_choice()
	t.check(b.free_rerolls_left == 0 and RunState.cash_on_hand == rc * 3 + 100, "upt_reroll_two_free")
	b.reroll_current_choice()
	t.check(RunState.cash_on_hand == rc * 2 + 100 and b.paid_reroll_cost() == rc * 2, "upt_reroll_price_scales")
	b.reroll_current_choice()
	t.check(RunState.cash_on_hand == 100 and b.reroll_source().is_empty() and b.reroll_current_choice().is_empty(), "upt_reroll_doubles_and_stops")
	b._choice_open = false
	b._current_choice_options.clear()


# --- 招式 ---
func _cast(sid: String, lv: int, br: String, layout: Array, aim: Vector3, hp: int = 4000) -> Dictionary:
	_clear()
	b.reset_for_run()
	b.skill_slots = [sid, ""]
	b.skill_levels[sid] = lv
	if not br.is_empty():
		b.skill_branches[sid] = br
	b.skills_changed.emit()
	p.global_position = o
	p.velocity = Vector3.ZERO
	_aim(aim)
	var cops: Array[Police] = []
	for v: Vector3 in layout:
		cops.append(_cop(v, hp))
	await t.get_tree().physics_frame
	await t.get_tree().physics_frame
	var runner: SkillRunner = p.get_skill_runner()
	runner.set_process(false)
	runner.set_physics_process(false)
	_aim(aim)
	p.global_position = o
	runner.reset_cooldowns()
	var ok: bool = runner.try_cast_slot(0)
	var time: float = 0.0
	while runner.is_skill_active() and time < 12.0:
		runner.step_active_for_test(0.02, 0.02)
		time += 0.02
	var linger: int = 0
	for n: Node in t.get_tree().get_nodes_in_group(&"skill_lingers"):
		linger += 1
		n.set_process(false)
		for _i: int in range(500):
			if n.is_queued_for_deletion():
				break
			(n as SkillLinger).step(0.02)
	runner.set_process(true)
	runner.set_physics_process(true)
	var total: int = 0
	var hurt: int = 0
	for c: Police in cops:
		if is_instance_valid(c):
			total += hp - c.hp
			hurt += int(c.hp < hp)
	var out: Dictionary = {"ok": ok, "dmg": total, "hurt": hurt, "time": time, "cd": runner._cooldowns[0], "cdmax": runner._cooldown_max[0], "linger": linger, "cops": cops, "y": p.global_position.y - FX.sample_ground_y(p.global_position, o.y)}
	print("[Upt] skill %s Lv%d%s dmg=%d hurt=%d/%d time=%.2fs cd=%.1f/%.1f" % [sid, lv, br, total, hurt, cops.size(), time, out["cd"], out["cdmax"]])
	return out


func _skill_checks() -> void:
	# 两圈人：近处 6 个，外面 6 个，朝 -Z 出招
	var ring: Array = []
	for i: int in range(6):
		ring.append(Vector3(0.0, 0.0, -2.2).rotated(Vector3.UP, TAU * i / 6.0))
		ring.append(Vector3(0.0, 0.0, -5.0).rotated(Vector3.UP, TAU * i / 6.0 + 0.3))
	var aim := Vector3(0.0, 0.0, -4.0)
	var r: Dictionary = {}
	for sid: String in SkillDefs.get_all_ids():
		var base: Dictionary = await _cast(sid, 1, "", ring, aim)
		var two: Dictionary = await _cast(sid, 2, "", ring, aim)
		var a: Dictionary = await _cast(sid, 3, "a", ring, aim)
		var c: Dictionary = await _cast(sid, 3, "b", ring, aim)
		r[sid] = {"1": base, "2": two, "a": a, "b": c}
		t.check(base["ok"] and int(base["dmg"]) > 0 and int(two["dmg"]) > int(base["dmg"]) and float(two["cdmax"]) < float(base["cdmax"]), "upt_%s_lv2_stronger" % sid)
		t.check(int(a["dmg"]) > int(two["dmg"]) and int(c["dmg"]) > int(two["dmg"]), "upt_%s_lv3_both_stronger" % sid)
		for _f: int in range(300):
			if is_equal_approx(Engine.time_scale, 1.0):
				break
			await t.get_tree().process_frame
			OS.delay_msec(4)
		t.check(is_equal_approx(Engine.time_scale, 1.0) and not p.get_skill_runner().is_skill_active() and absf(float(c["y"])) < 0.1, "upt_%s_ends_clean y=%.2f ts=%.2f" % [sid, float(c["y"]), Engine.time_scale])
	t.check(int(r["palm"]["b"]["linger"]) == 1 and float(r["palm"]["a"]["time"]) > float(r["palm"]["2"]["time"]) + 0.8, "upt_palm_chain_and_burn")
	t.check(int(r["atata"]["a"]["hurt"]) >= 3 and int(r["atata"]["2"]["hurt"]) == 1, "upt_atata_three_targets")
	t.check(int(r["roar"]["b"]["hurt"]) > int(r["roar"]["2"]["hurt"]), "upt_roar_ring_hits_behind")
	t.check(float(r["falcon"]["a"]["time"]) < float(r["falcon"]["2"]["time"]) - 0.3, "upt_falcon_quick")
	t.check(int(r["fadeaway"]["a"]["linger"]) == 2, "upt_fadeaway_three_balls")
	var kill: Dictionary = await _cast("atata", 3, "b", [Vector3(0, 0, -2)], aim, 5)
	t.check(is_zero_approx(float(kill["cd"])), "upt_atata_kill_refreshes")
	var hot: Dictionary = await _cast("fadeaway", 3, "b", [Vector3(0, 0, -5.5)], Vector3(0, 0, -5.5))
	t.check(float(hot["cd"]) <= Tuning.UPT_FADE_HOT_CD + 0.01, "upt_fadeaway_hot_hand")
	var far: Dictionary = await _cast("slam", 3, "b", [Vector3(0, 0, -11)], aim)
	t.check(int(far["hurt"]) == 1, "upt_slam_rift_reaches_far")
	p.hp = p.max_hp - 20
	var hp0: int = p.hp
	await _cast("dunk", 3, "b", [Vector3(0, 0, -3)], aim)
	t.check(p.hp == hp0 + Tuning.UPT_DUNK_BLOCK_HEAL, "upt_dunk_block_heals")
	p.hp = p.max_hp
	# 招式放到一半不弹选卡，放完才弹
	b.reset_for_run()
	b.skill_slots = ["slam", ""]
	b.skills_changed.emit()
	var runner: SkillRunner = p.get_skill_runner()
	runner.reset_cooldowns()
	runner.try_cast_slot(0)
	b.request_item_choice("test")
	t.check(not b.is_item_choice_open() and runner.is_skill_active(), "upt_choice_waits_for_skill")
	for _i: int in range(200):
		runner.step_active_for_test(0.02, 0.02)
	await t.get_tree().process_frame
	await t.get_tree().process_frame
	t.check(b.is_item_choice_open(), "upt_choice_opens_after_skill")
	b._choice_open = false
	b._current_choice_options.clear()
	for ui: Node in w.find_children("*", "ItemChoiceUI", true, false):
		ui.call("_finish_closing_immediately", true)
	t.get_tree().paused = false


# --- 武器词条 ---
func _arm(wid: String, mods: Array) -> WeaponMods:
	_clear()
	b.reset_for_run()
	if not b.has_weapon(wid):
		b.add_weapon(wid)
	b.get_weapon_entry(wid)["mods"] = mods
	var m: WeaponMods = p.get_weapon_mods()
	m.reset()
	p.global_position = o
	_aim(Vector3(0, 0, -4))
	return m


func _hit(c: Police, wid: String, dmg: int = 10) -> int:
	return c.take_weapon_hit(Vector3(0, 0, -1), o, dmg, 3.0, 12.0, 0.4, wid)


func _mod_checks() -> void:
	var m: WeaponMods = _arm("flail", ["chain"])
	var c: Police = _cop(Vector3(0, 0, -2))
	var c2: Police = _cop(Vector3(2, 0, -2))
	var c3: Police = _cop(Vector3(4, 0, -2))
	m.step(1.0)
	_hit(c, "flail")
	t.check(4000 - c.hp == 10 and 4000 - c2.hp == 5 and 4000 - c3.hp == 5, "upt_mod_chain_two_jumps")

	m = _arm("bat", ["echo"])
	c = _cop(Vector3(0, 0, -2))
	for _i: int in range(3):
		m.begin_attack("bat")
		_hit(c, "bat")
	m.step(0.2)
	t.check(4000 - c.hp == 36 and int(m.stats["echo"]) == 1, "upt_mod_echo_third_hit")

	m = _arm("katana", ["bleed"])
	c = _cop(Vector3(0, 0, -2))
	for _i: int in range(5):
		m.step(0.25)
		_hit(c, "katana")
	t.check(int(m.stats.get("bleed_burst", 0)) == 1 and 4000 - c.hp > 50, "upt_mod_bleed_bursts_at_five")

	m = _arm("katana", ["frenzy"])
	c = _cop(Vector3(0, 0, -2))
	for _i: int in range(14):
		_hit(c, "katana", 1)
	var fast: float = float(m.begin_attack("katana")["cd"])
	m.step(Tuning.UPT_FRENZY_SEC + 0.1)
	t.check(is_equal_approx(fast, 1.0 / 1.4) and is_equal_approx(float(m.begin_attack("katana")["cd"]), 1.0), "upt_mod_frenzy_caps_and_resets")

	m = _arm("bat", ["charge"])
	m.begin_attack("bat")
	var quick: float = float(m.begin_attack("bat")["mult"])
	m.step(0.9)
	t.check(is_equal_approx(quick, 1.0) and is_equal_approx(float(m.begin_attack("bat")["mult"]), Tuning.UPT_CHARGE_MULT), "upt_mod_charge")

	m = _arm("sledgehammer", ["crack"])
	c = _cop(Vector3(0, 0, -2), 4000, PoliceTiers.Tier.RIOT)
	var plain_cracks := ArmorCracks.new()
	plain_cracks.strike(c, 1.0, "bat", 9)
	var mod_cracks := ArmorCracks.new()
	mod_cracks.strike(c, 1.0, "sledgehammer", 9)
	c.shield_down = 5.0
	t.check(plain_cracks.stacks == 1 and mod_cracks.stacks == Tuning.ARMOR_HEAVY_STACKS + 1 and m.modify_police_damage(c, "sledgehammer", 10) == 14, "upt_mod_crack")

	m = _arm("sledgehammer", ["demolish"])
	c = _cop(Vector3(0, 0, -5))
	c2 = _cop(Vector3(0, 0, 4))
	m.on_wall_broken("sledgehammer", o + Vector3(0, 1, -1), Vector3(0, 0, -1))
	t.check(4000 - c.hp == Tuning.UPT_DEMO_DMG and c2.hp == 4000, "upt_mod_demolish_forward_only")

	m = _arm("pan", ["leech"])
	p.hp = p.max_hp - 30
	var hp0: int = p.hp
	for i: int in range(Tuning.UPT_LEECH_KILLS):
		c = _cop(Vector3(0, 0, -2), 1)
		_hit(c, "pan")
	t.check(p.hp == hp0 + Tuning.UPT_LEECH_HEAL, "upt_mod_leech_six_kills")
	p.hp = p.max_hp

	m = _arm("flamethrower", ["burn"])
	c = _cop(Vector3(0, 0, -2))
	c2 = _cop(Vector3(1.5, 0, -2))
	_hit(c, "flamethrower")
	t.check(c._burn_timer > 0.0 and c2._burn_timer > 0.0, "upt_mod_burn_spreads")

	# 撞墙爆：真的放一堵墙
	m = _arm("bat", ["wall_boom"])
	var wall := StaticBody3D.new()
	var sh := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6, 3, 0.3)
	sh.shape = box
	wall.add_child(sh)
	w.add_child(wall)
	wall.global_position = o + Vector3(0, 1.5, -3.0)
	c = _cop(Vector3(0, 0, -2.3))
	c2 = _cop(Vector3(1.5, 0, -2.0))
	await t.get_tree().physics_frame
	await t.get_tree().physics_frame
	_hit(c, "bat")
	m.step(0.02)
	t.check(int(m.stats.get("wall_boom", 0)) == 1 and c.hp < 3990 and c2.hp < 4000, "upt_mod_wall_boom")
	wall.free()

	# 穿透 / 分裂
	for mod: String in ["", "pierce", "split"]:
		m = _arm("nailgun", [mod] if not mod.is_empty() else [])
		var line: Array[Police] = []
		for i: int in range(4):
			line.append(_cop(Vector3(0, 0, -2.0 - i * 1.6)))
		await t.get_tree().physics_frame
		p._spawn_weapon_projectile({"kind": WeaponProjectile.KIND_NAIL, "weapon_id": "nailgun", "level": 1, "owner": p, "start_pos": o + Vector3(0, 1.05, -0.5), "dir": Vector3(0, 0, -1), "speed": 24.0, "damage": 10, "max_range": 12.0})
		for _i: int in range(45):
			await t.get_tree().physics_frame
		var lost: Array[int] = []
		for x: Police in line:
			lost.append(4000 - x.hp)
		print("[Upt] nail %s %s" % [mod if not mod.is_empty() else "plain", lost])
		var hurt: int = lost.filter(func(v: int) -> bool: return v > 0).size()
		if mod.is_empty():
			t.check(hurt == 1, "upt_nail_plain_hits_one")
		elif mod == "pierce":
			t.check(hurt == 3 and lost[2] > lost[0], "upt_mod_pierce")
		else:
			t.check(hurt >= 2 and int(m.stats.get("split", 0)) == 1, "upt_mod_split")

	# 所有词条一起上也不会互相连着触发
	m = _arm("bat", WeaponModDefs.MODS.keys())
	for i: int in range(6):
		_cop(Vector3(i * 0.8 - 2.0, 0, -2))
	var start: int = Time.get_ticks_msec()
	for i: int in range(30):
		m.step(0.25)
		m.begin_attack("bat")
		_hit(t.get_tree().get_first_node_in_group(&"police") as Police, "bat")
	print("[Upt] all mods x30 = ", m.stats, " ms=", Time.get_ticks_msec() - start)
	t.check(int(m.stats["chain"]) <= 60 and int(m.stats["echo"]) <= 10 and int(m.stats["frenzy"]) == 30, "upt_mods_never_recurse")
	# 基础冲撞
	b.reset_for_run()
	_clear()
	c = _cop(Vector3(0, 0, -1))
	await t.get_tree().physics_frame
	p._dash_hit_ids.clear()
	p._dash_dir = Vector3(0, 0, -1)
	p._sweep_dash_hits(1.5)
	t.check(4000 - c.hp >= Tuning.UPT_DASH_DMG and c.is_stunned(), "upt_base_dash_hits")


# --- 67 商店里的岔路牌、招式升级牌 ---
func _shop_checks() -> void:
	b.reset_for_run()
	b.equip_skill("slam")
	b.add_weapon("flail")
	var frenzy := {"choice_type": "weapon_upgrade", "id": "x1", "weapon_id": "flail", "next_level": 2, "weapon_mod": "grow", "name": "f"}
	var boom := {"choice_type": "weapon_upgrade", "id": "x2", "weapon_id": "flail", "next_level": 2, "weapon_mod": "wall_boom", "name": "b"}
	t.check(Shop67State.is_card_still_valid(b, frenzy) and Shop67State._card_identity_key(frenzy) != Shop67State._card_identity_key(boom), "upt_shop_sells_both_forks")
	b.apply_shop_card_option(frenzy, false, p)
	t.check(b.get_weapon_entry("flail")["mods"] == ["grow"] and int(b.get_weapon_entry("flail")["level"]) == 2, "upt_shop_fork_applies")
	t.check(not Shop67State.is_card_still_valid(b, boom), "upt_shop_cannot_undo_fork")
	var up: Array[Dictionary] = SkillDefs.build_upgrade_options("slam", 1)
	t.check(Shop67State.is_card_still_valid(b, up[0]), "upt_shop_skill_up_valid")
	b.apply_shop_card_option(up[0], false, p)
	t.check(b.get_skill_level("slam") == 2 and not Shop67State.is_card_still_valid(b, up[0]), "upt_shop_skill_up_applies_once")
	# 货架上连抽 60 次，全是能买的牌
	var ok: bool = true
	for i: int in range(60):
		for card: Dictionary in b.shop67.generate_new_cards(b, 2):
			ok = ok and Shop67State.is_card_still_valid(b, card)
	t.check(ok, "upt_shop_shelf_always_valid")
	b.reset_for_run()
