extends Node
## Godot 原生断言；生日持久化仅写项目临时目录。
var failures := 0
var checks := 0
var world: Node

class BossQueueWorld extends Node:
	var busy := true
	var requests: Array[String] = []

	func has_active_whimsical_boss() -> bool:
		return busy

	func dispatch_whimsical(kind: String, _data: Dictionary) -> void:
		requests.append(kind)


func _ready() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("[NailongTests] FAIL " + message)
	else:
		print("[NailongTests] PASS ", message)

func _run() -> void:
	check(Investigation.boss_hp("装甲车", 400, 2.0, 1.0, 1.0) == 800, "等级血量下限")
	check(Investigation.boss_hp("直升机", 400, 1.0, 1.0, 40.0) == 1200, "输出决定血量")
	check(Investigation.boss_hp("耄耋", 260, 1.0, Tuning.BOSS_WHIMSICAL_REPEAT_MULT, 20.0) == 1170, "重复倍率作用于输出")
	check(Investigation.boss_hp("奶龙", 780, 1.0, 1.3, 999.0) == 780 * Tuning.BOSS_HP_CAP, "重复后仍封顶")
	check(Investigation.boss_hp("机甲", 1800, 1.0, 1.25, 0.0) == 2250, "机甲重复倍率")
	var sample_lv := Investigation.wanted_level
	Investigation.wanted_level = 6
	check(Investigation.boss_hp("耄耋", 260) == 702, "六级稀疏采样使用实战拟合")
	var bins := Investigation._damage_bins.duplicate()
	var sample_sum := Investigation._damage_sum
	var age := Investigation._sample_age
	Investigation._damage_bins.resize(60)
	Investigation._damage_bins.fill(5)
	Investigation._damage_sum = 300
	Investigation._sample_age = 60
	check(Investigation.boss_hp("耄耋", 260) == 702, "持续小额伤害仍需检查样本总量")
	Investigation._damage_bins.fill(20)
	Investigation._damage_sum = 1200
	check(Investigation.boss_hp("耄耋", 260) == 900, "样本充足按实际六十秒输出")
	Investigation._damage_bins = bins
	Investigation._damage_sum = sample_sum
	Investigation._sample_age = age
	Investigation.wanted_level = sample_lv
	var schedule := PoliceDirector.new()
	schedule.queue_guarantees(5)
	check(schedule._debuts.is_empty(), "五级未保底")
	for lv in [6, 10, 14]:
		schedule.queue_guarantees(lv)
		# 原有三个 Boss 加上登记表里到了等级的新 Boss，一个不多一个不少
		var expected: Array = Tuning.BOSS_WHIMSICAL_ROTATION.slice(0, 1 + (lv - 6) / 4)
		for extra: String in ExtraBosses.scheduled():
			if int(ExtraBosses.get_def(extra)["guarantee_lv"]) <= lv:
				expected.append(extra)
		var queued: Array = schedule._debuts.keys()
		queued.sort()
		expected.sort()
		check(queued == expected and schedule._debuts.keys()[0] == "耄耋", "保底等级 %d" % lv)
	var mock_world := BossQueueWorld.new()
	schedule._world = mock_world
	schedule._tick_boss(120.0)
	check(mock_world.requests.is_empty() and schedule._gap == 20.0, "前场未结束不派出保底")
	mock_world.busy = false
	schedule._tick_boss(14.9)
	check(schedule._announced.is_empty(), "排队间隔未到")
	schedule._tick_boss(0.2)
	schedule._tick_boss(4.8)
	check(schedule._announced == "耄耋" and schedule._gap > 0, "间隔内只预警")
	schedule._tick_boss(0.21)
	check(mock_world.requests == ["耄耋"], "间隔及预警均结束后只派出队首")
	var debut := Node.new()
	schedule.mark_debut("耄耋", debut)
	schedule.queue_guarantees(14)
	check(debut.get_meta("guaranteed") and not schedule._debuts.has("耄耋"), "已出场不重复保底")
	schedule.mark_debut("耄耋", debut)
	check(not debut.get_meta("guaranteed") and debut.get_meta("boss_multiplier") == 1.3, "重登标记与倍率")
	debut.free()
	mock_world.free()
	schedule._debuts.clear()
	for kind in PoliceDirector.whimsical_kinds():
		schedule._seen[kind] = true
	for kind in ["装甲车", "耄耋", "直升机", "课本", "双打", "奶龙"]:
		check(schedule._next_event() == kind, "交替轮换 " + kind)
		schedule._advance_rotation(kind)
	schedule.free()
	var cash_a := PickupItem.new()
	var cash_b := PickupItem.new()
	cash_a.setup(PickupItem.KIND_CASH, Vector3.ZERO, 45)
	cash_b.setup(PickupItem.KIND_CASH, Vector3.ZERO, 65)
	add_child(cash_a)
	add_child(cash_b)
	cash_a._landed = true
	cash_b._landed = true
	cash_b.position.x = 1.51
	check(not cash_a.merge_cash(cash_b), "半径外不合并")
	cash_b.position.x = 1.5
	check(cash_a.merge_cash(cash_b) and cash_a.cash_value == 110 and not cash_a.merge_cash(cash_b), "现金合并守恒且只计一次")
	cash_a.queue_free()
	check(Investigation.grants_choice(6) and not Investigation.grants_choice(7) and Investigation.grants_choice(8) and not Investigation.grants_choice(9), "通缉隔级选卡")
	check(Police.elite_chance(7) == 0.0 and Police.elite_chance(8) == 0.08, "精英解锁")
	check(is_equal_approx(Police.elite_chance(9), 0.09) and Police.elite_chance(99) == 0.25, "精英概率封顶")
	var saved_lv := Investigation.wanted_level
	Investigation.wanted_level = 10
	check(is_equal_approx(Investigation.get_police_hp_mult(), 2.9215), "十级原血量")
	Investigation.wanted_level = 12
	check(is_equal_approx(Investigation.get_police_hp_mult(), 2.9215 * 1.13 * 1.13), "后期血量指数")
	check(is_equal_approx(Investigation.get_police_damage_mult(), 1.54 * 1.06 * 1.06), "后期伤害指数")
	check(Investigation.police_follow_mult(0, 12) == 1.0 and is_equal_approx(Investigation.police_follow_mult(999, 12), Tuning.BUFF_FOLLOW_CAP), "跟手上下限")
	Investigation.wanted_level = saved_lv
	check(PoliceDirector.rotation_kind(3, false) == "装甲车", "首次空投前轮换")
	check(PoliceDirector.rotation_kind(2, true) == "双打" and PoliceDirector.rotation_kind(3, true) == "机甲" and PoliceDirector.rotation_kind(4, true) == "装甲车", "首次空投后轮换")
	var birthday: Node = get_tree().root.get_node("Birthday")
	birthday.answered = true
	check(birthday.valid_date(2000, 2, 29), "leap_2000")
	check(not birthday.valid_date(2001, 2, 29), "reject_nonleap")
	check(not birthday.valid_date(2024, 4, 31), "reject_april31")
	check(not birthday.valid_date(1919, 12, 31), "reject_outside_table")
	var table: Array = preload("res://config/spring_festival.gd").DATES
	check(table.size() == 131, "spring_table_1920_2050")
	for y in range(1920, 2051):
		var date: int = table[y - 1920]
		birthday.birthday = {"year": y, "month": date / 100, "day": date % 100}
		check(birthday.zodiac() == posmod(y - 2020, 12), "spring_boundary_%d" % y)
		birthday.birthday.day -= 1
		# 正月初一为公历 2月1日时，前一天为1月31日。
		if birthday.birthday.day == 0:
			birthday.birthday.month = 1
			birthday.birthday.day = 31
		check(birthday.zodiac() == posmod(y - 2021, 12), "before_spring_%d" % y)
	birthday.storage_path = "res://_shots/nailong_birthday_test_%d.cfg" % OS.get_process_id()
	check(birthday.save_birthday(2000, 2, 5), "save_birthday")
	var config := ConfigFile.new()
	check(config.load(birthday.storage_path) == OK and config.get_value("birthday", "date").day == 5, "persisted_date")
	check(birthday.save_birthday(0, 0, 0, true) and birthday.birthday.is_empty(), "skip_persisted")
	check(not birthday.save_birthday(2001, 2, 29), "invalid_does_not_save")
	birthday.storage_path = birthday.PATH
	var scene: PackedScene = load("res://scenes/main.tscn")
	world = scene.instantiate()
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	await get_tree().create_timer(1).timeout
	var player: Player = world.get_node("Player")
	var drops: Array[Node3D] = []
	var start_money := RunState.cash_on_hand
	for i in range(Tuning.DROP_LIMIT + 1):
		drops.append(FX.spawn_pickup_item(player.global_position + Vector3.RIGHT * 20.0, PickupItem.KIND_CASH, Vector3.ZERO, 50))
	check(FX._ground_drops.size() == 120 and drops[0].has_meta("auto_collect") and not drops[1].has_meta("auto_collect"), "超额掉落优先吸收最旧项")
	for i in range(1, drops.size()):
		drops[i].queue_free()
	await get_tree().create_timer(Tuning.DROP_FLY_SEC + 0.1).timeout
	check(not is_instance_valid(drops[0]) and RunState.cash_on_hand > start_money, "超额现金飞行后到账")
	RunState.cash_on_hand = start_money
	check(world.get_children().any(func(n: Node): return n.get_script() == preload("res://ui/birthday_prompt.gd")), "birthday_settings_ui_connected")
	var prompt: Node
	for child: Node in world.get_children():
		if child.get_script() == preload("res://ui/birthday_prompt.gd"):
			prompt = child
	prompt.open()
	check(get_tree().paused, "birthday_prompt_pauses_game")
	if DisplayServer.get_name() != "headless":
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var shot_dir := "res://_shots/nailong_ui"
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--shot="):
				shot_dir = arg.substr(7)
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(shot_dir))
		get_viewport().get_texture().get_image().save_png(shot_dir.path_join("birthday_settings.png"))
	birthday.storage_path = "res://_shots/nailong_birthday_test_%d.cfg" % OS.get_process_id()
	prompt._save(true)
	check(not get_tree().paused, "birthday_prompt_skip_resumes")
	birthday.storage_path = birthday.PATH
	world.get_police_director().set_process(false)
	# 自然生成条件及互斥，未启用命令行直出。
	var tuning: Node = get_tree().root.get_node("Tuning")
	var investigation: Node = get_tree().root.get_node("Investigation")
	investigation.wanted_level = 11
	world.set("_whimsical_wins", 2)
	world._check_nailong_spawn()
	world.get_police_director()._tick_boss(0.0)
	world.get_police_director()._tick_boss(Tuning.BOSS_WARNING_SEC)
	check(not is_instance_valid(world.get("_active_nailong_boss")), "level11_blocked")
	investigation.wanted_level = 12
	world.set("_whimsical_wins", 1)
	world._check_nailong_spawn()
	world.get_police_director()._tick_boss(0.0)
	world.get_police_director()._tick_boss(Tuning.BOSS_WARNING_SEC)
	check(not is_instance_valid(world.get("_active_nailong_boss")), "one_boss_blocked")
	world.set("_whimsical_wins", 2)
	tuning.NAILONG_REQUIRE_TIMEWARP = true
	world._check_nailong_spawn()
	world.get_police_director()._tick_boss(0.0)
	world.get_police_director()._tick_boss(Tuning.BOSS_WARNING_SEC)
	check(not is_instance_valid(world.get("_active_nailong_boss")), "timewarp_switch_blocks")
	tuning.NAILONG_REQUIRE_TIMEWARP = false
	world._check_nailong_spawn()
	world.get_police_director()._tick_boss(0.0)
	world.get_police_director()._tick_boss(Tuning.BOSS_WARNING_SEC)
	var boss: NailongBoss = world.get("_active_nailong_boss")
	check(is_instance_valid(boss), "natural_spawn_level12_two_wins")
	check(world.spawn_textbook_boss("math", Vector3.ZERO) == null, "textbook_mutex")
	check(world.spawn_nailong_boss() == null, "nailong_mutex")
	world._spawn_maodie_boss()
	check(world.get_active_maodie_boss() == null, "maodie_mutex")
	boss.set_process(false)
	boss.attacks.set_physics_process(false)
	boss.attacks.enabled = false
	boss._entrance = false
	boss.bounds = Rect2(-24, -20, 48, 40)
	boss.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 0)
	boss.hp = boss.max_hp
	player.global_position = boss.global_position + Vector3(0, 0, 1.5)
	player.set("_aim_dir", Vector3.FORWARD)
	var melee_before := boss.hp
	player.call("_execute_melee_weapon", "bat", 1, false)
	check(boss.hp < melee_before, "real_melee_hits_nailong")

	# ===================== 修正 3 新增核心断言 =====================
	# 1. 每招出招前（windup）都有预警节点
	boss.attacks.enabled = true
	for move_id: String in NailongStand.MOVES:
		boss.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 0)
		player.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 6.0)
		boss.attacks.begin(move_id)
		check(boss.attacks.stage == NailongStand.Stage.WINDUP, "move_enters_windup_" + move_id)
		check(boss.attacks.get_active_warnings().size() >= 1, "move_has_warning_" + move_id)
		boss.attacks.clear_warnings()
	boss.attacks.reset_to_idle(99.0)

	# 2. 玩家站在预警外不受伤、站在预警内受伤（且冲刺类每招最多命中一次）
	player.remove_meta("nailong_invulnerable_until")
	# 2a. point 圆形预警
	boss.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 0)
	player.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 4.0)
	player.hp = player.max_hp
	player.set("_hurt_iframe_timer", 0.0)
	player.set("_dash_iframe_timer", 0.0)
	boss.attacks.begin("point")
	boss.attacks.aim = Vector3(0, tuning.BLOCK_ROAD_Y, 4.0)
	player.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 4.0 + tuning.NAILONG_SLAM_RADIUS + 1.8) # 预警外
	boss.attacks._execute_point_slam()
	check(player.hp == player.max_hp, "point_outside_warning_no_damage")
	player.hp = player.max_hp
	player.set("_hurt_iframe_timer", 0.0)
	player.set("_dash_iframe_timer", 0.0)
	boss.attacks.begin("point")
	boss.attacks.aim = Vector3(0, tuning.BLOCK_ROAD_Y, 4.0)
	player.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 4.0 + tuning.NAILONG_SLAM_RADIUS * 0.5) # 预警内
	boss.attacks._execute_point_slam()
	check(player.hp < player.max_hp, "point_inside_warning_takes_damage")

	# 2b. kick 胶囊体预警（外不伤、内伤且单招最多中一次）
	boss.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 0)
	player.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 5.0)
	player.hp = player.max_hp
	player.set("_hurt_iframe_timer", 0.0)
	player.set("_dash_iframe_timer", 0.0)
	boss.attacks.begin("kick")
	boss.attacks.direction = Vector3(0, 0, 1)
	boss.attacks._seg_start = boss.global_position
	boss.attacks._seg_len = 10.0
	boss.attacks._begin_kick_dash()
	player.global_position = Vector3(tuning.NAILONG_KICK_WIDTH * 0.5 + 1.8, tuning.BLOCK_ROAD_Y, 5.0) # 走廊外
	for _k in range(10):
		boss.attacks._step_kick_active(0.05)
	check(player.hp == player.max_hp, "kick_outside_warning_no_damage")
	boss.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 0)
	player.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 5.0)
	player.hp = player.max_hp
	player.set("_hurt_iframe_timer", 0.0)
	player.set("_dash_iframe_timer", 0.0)
	boss.attacks.begin("kick")
	boss.attacks.direction = Vector3(0, 0, 1)
	boss.attacks._seg_start = boss.global_position
	boss.attacks._seg_len = 10.0
	boss.attacks._begin_kick_dash()
	for _k in range(14):
		if boss.attacks.stage == NailongStand.Stage.ACTIVE:
			boss.attacks._step_kick_active(0.04)
	var hp_after_kick_1: int = player.hp
	check(hp_after_kick_1 < player.max_hp, "kick_inside_warning_takes_damage")
	player.set("_hurt_iframe_timer", 0.0)
	player.set("_dash_iframe_timer", 0.0)
	if boss.attacks.stage == NailongStand.Stage.ACTIVE:
		boss.attacks._step_kick_active(0.04)
	check(player.hp == hp_after_kick_1, "kick_hits_at_most_once")

	# 2c. bridge 长方形预警（外不伤、内伤）
	boss.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 0)
	player.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 5.0)
	player.hp = player.max_hp
	player.set("_hurt_iframe_timer", 0.0)
	player.set("_dash_iframe_timer", 0.0)
	boss.attacks.begin("bridge")
	boss.attacks.direction = Vector3(0, 0, 1)
	boss.attacks._seg_len = 10.0
	boss.attacks._begin_bridge_crawl()
	player.global_position = Vector3(tuning.NAILONG_BRIDGE_WIDTH * 0.5 + 1.6, tuning.BLOCK_ROAD_Y, 5.0) # 矩形外
	for _b in range(12):
		if boss.attacks.stage == NailongStand.Stage.ACTIVE:
			boss.attacks._step_bridge_active(0.05)
	check(player.hp == player.max_hp, "bridge_outside_warning_no_damage")
	boss.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 0)
	player.global_position = Vector3(tuning.NAILONG_BRIDGE_WIDTH * 0.35, tuning.BLOCK_ROAD_Y, 5.0) # 矩形内偏侧边
	player.hp = player.max_hp
	player.set("_hurt_iframe_timer", 0.0)
	player.set("_dash_iframe_timer", 0.0)
	boss.attacks.begin("bridge")
	boss.attacks.direction = Vector3(0, 0, 1)
	boss.attacks._seg_len = 10.0
	boss.attacks._begin_bridge_crawl()
	for _b in range(12):
		if boss.attacks.stage == NailongStand.Stage.ACTIVE:
			boss.attacks._step_bridge_active(0.05)
	check(player.hp < player.max_hp, "bridge_inside_warning_takes_damage")

	# 2d. snake 波浪路径预警（外不伤、沿波浪曲线内伤）
	boss.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 0)
	player.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 5.0)
	player.hp = player.max_hp
	player.set("_hurt_iframe_timer", 0.0)
	player.set("_dash_iframe_timer", 0.0)
	boss.attacks.begin("snake")
	boss.attacks.direction = Vector3(0, 0, 1)
	boss.attacks._seg_len = 10.0
	boss.attacks._begin_snake_slither()
	var wave_pt_5: Vector3 = NailongAttacks.wave_point(boss.attacks.start, Vector3(0, 0, 1), 5.0, tuning.NAILONG_SNAKE_WAVE_FREQ, tuning.NAILONG_SNAKE_WAVE_AMP)
	player.global_position = Vector3(wave_pt_5.x + 6.5, tuning.BLOCK_ROAD_Y, wave_pt_5.z) # 远离波浪带
	for _s in range(16):
		if boss.attacks.stage == NailongStand.Stage.ACTIVE:
			boss.attacks._step_snake_active(0.05)
	check(player.hp == player.max_hp, "snake_outside_warning_no_damage")
	boss.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 0)
	player.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 5.0)
	player.hp = player.max_hp
	player.set("_hurt_iframe_timer", 0.0)
	player.set("_dash_iframe_timer", 0.0)
	boss.attacks.begin("snake")
	boss.attacks.direction = Vector3(0, 0, 1)
	boss.attacks._seg_len = 10.0
	boss.attacks._begin_snake_slither()
	wave_pt_5 = NailongAttacks.wave_point(boss.attacks.start, Vector3(0, 0, 1), 5.0, tuning.NAILONG_SNAKE_WAVE_FREQ, tuning.NAILONG_SNAKE_WAVE_AMP)
	player.global_position = Vector3(wave_pt_5.x, tuning.BLOCK_ROAD_Y, wave_pt_5.z) # 恰好在波浪路径上
	for _s in range(16):
		if boss.attacks.stage == NailongStand.Stage.ACTIVE:
			boss.attacks._step_snake_active(0.05)
	check(player.hp < player.max_hp, "snake_inside_warning_takes_damage")

	# 2e. shy_wave 落点红圈预警（外不伤、内伤）
	boss.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 0)
	player.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 6.0)
	player.hp = player.max_hp
	player.set("_hurt_iframe_timer", 0.0)
	player.set("_dash_iframe_timer", 0.0)
	boss.attacks.begin("shy_wave")
	player.global_position = boss.attacks.aim + Vector3(tuning.NAILONG_SHY_RADIUS + 2.0, 0, 0)
	boss.attacks._execute_shy_blink()
	check(player.hp == player.max_hp, "shy_outside_warning_no_damage")
	player.hp = player.max_hp
	player.set("_hurt_iframe_timer", 0.0)
	player.set("_dash_iframe_timer", 0.0)
	boss.attacks.begin("shy_wave")
	player.global_position = boss.attacks.aim + Vector3(tuning.NAILONG_SHY_RADIUS * 0.4, 0, 0)
	boss.attacks._execute_shy_blink()
	check(player.hp < player.max_hp, "shy_inside_warning_takes_damage")
	boss.attacks.reset_to_idle(99.0)

	# 3. 宽姿势受击范围随贴纸变化，贴纸左右边缘处能被真实武器近战打中
	boss.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 0)
	NailongVisual.set_texture(boss.sprite, "phase3", tuning.NAILONG_HEIGHT)
	var r_slim: float = boss.get_hit_radius()
	boss.attacks.begin("bridge")
	var r_bridge: float = boss.get_hit_radius()
	check(r_bridge > r_slim, "hit_radius_grows_for_wide_bridge")
	check(boss.get_hit_circles().size() >= 3, "bridge_uses_multi_circle_hitbox")
	# 站到 bridge 贴纸右侧边缘（x=+2.4m），旧固定 1.2m 半径在距离 3.2m 处绝对打不到，现在扫边缘必中！
	boss.hp = boss.max_hp
	var edge_before: int = boss.hp
	player.global_position = boss.global_position + Vector3(2.4, 0, 1.8)
	player.set("_aim_dir", Vector3(0, 0, -1))
	player.call("_execute_melee_weapon", "bat", 1, false)
	check(boss.hp < edge_before, "wide_posture_edge_hit_bridge")
	boss.attacks.begin("lie_flat")
	var r_lie: float = boss.get_hit_radius()
	check(r_lie > r_bridge, "hit_radius_grows_for_wide_lie_flat")
	boss.hp = boss.max_hp
	edge_before = boss.hp
	player.global_position = boss.global_position + Vector3(-2.7, 0, 1.8)
	player.set("_aim_dir", Vector3(0, 0, -1))
	player.call("_execute_melee_weapon", "bat", 1, false)
	check(boss.hp < edge_before, "wide_posture_edge_hit_lie_flat")
	boss.attacks.reset_to_idle(99.0)

	# 4. 近/远距离选招符合任务书第 4 条，且同一招不连出两次
	boss.attacks.last_move = ""
	boss.attacks.laugh_clock = 0.0
	var close_ok := true
	var no_repeat_close := true
	var prev_m := ""
	for _i in range(18):
		var pick: String = boss.attacks.choose_next_move(3.0)
		if pick not in NailongStand.CLOSE_MOVES:
			close_ok = false
		if pick == prev_m:
			no_repeat_close = false
		prev_m = pick
		boss.attacks.last_move = pick
		for m: String in NailongStand.MOVES:
			boss.attacks._move_staleness[m] = 0 if m == pick else (int(boss.attacks._move_staleness.get(m, 0)) + 1)
	check(close_ok, "close_range_picks_close_moves")
	check(no_repeat_close, "close_range_no_consecutive_repeat")

	boss.attacks.last_move = ""
	var far_ok := true
	var no_repeat_far := true
	prev_m = ""
	for _i in range(18):
		var pick_f: String = boss.attacks.choose_next_move(10.0)
		if pick_f not in NailongStand.FAR_MOVES:
			far_ok = false
		if pick_f == prev_m:
			no_repeat_far = false
		prev_m = pick_f
		boss.attacks.last_move = pick_f
		for m: String in NailongStand.MOVES:
			boss.attacks._move_staleness[m] = 0 if m == pick_f else (int(boss.attacks._move_staleness.get(m, 0)) + 1)
	check(far_ok, "far_range_picks_far_moves")
	check(no_repeat_far, "far_range_no_consecutive_repeat")
	boss.attacks.enabled = false
	boss.attacks.reset_to_idle(99.0)

	# ===================== 原有奶蛙全流程断言 =====================
	boss.hp = boss.max_hp
	boss.attacks.begin("lie_flat")
	var before := boss.hp
	boss.take_damage(10)
	check(boss.hp == before - 5, "lie_flat_half_damage")
	boss.attacks.reset_to_idle(99.0)
	boss.take_damage(10000)
	check(boss.phase == 2 and boss.hp == boss.max_hp * 2 / 3, "phase2_one_third_boundary")
	check(boss.attacks == null, "phase2_no_stand_controller")
	check(is_instance_valid(boss.phase2_moves), "phase2_has_body_moves_controller")
	check(boss.get_parent().get_node_or_null(NodePath("NailongStandActor")) == null, "phase2_no_stand_actor")
	boss.transition = 0
	boss.phase2_moves.set_physics_process(false)
	boss.phase2_moves.enabled = true
	boss.set_form(2)
	before = boss.hp
	boss.take_damage(10)
	check(boss.hp == before - 3, "armor_30_percent")
	boss.set_form(5)
	before = boss.hp
	boss.take_damage(100)
	check(boss.hp == before, "divine_invulnerable_4s")
	boss.form_age = 4.1
	boss.take_damage(10)
	check(boss.hp == before - 10, "divine_expires")
	for i in 9:
		boss.wheel.angle = i * TAU / 9 - PI / 2 - tuning.NAILONG_POINTER_OFFSET
		check(boss.wheel.pointer_sector() == i, "wheel_hand_sector_%d" % i)

	# ===================== 修正 5：二阶段本体 9 形态专属技全面断言 =====================
	var p2: NailongPhase2 = boss.phase2_moves
	player.remove_meta("nailong_invulnerable_until")
	# 1) 9 招全部验证：前摇预警存在 + 三段姿势贴图（_0 / _1 / _2）切换
	for form_idx: int in range(9):
		var fid: String = NailongWheel.IDS[form_idx]
		boss.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 0)
		player.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 5.0)
		boss.set_form(form_idx)
		p2.begin(fid)
		check(p2.stage == NailongPhase2.Stage.WINDUP, "p2_windup_stage_" + fid)
		check(p2.get_active_warnings().size() >= 1, "p2_has_warning_" + fid)
		check(p2.get_current_pose_path() == "form_moves/%s_0" % fid and boss.sprite.texture != null and boss.sprite.texture.resource_path.ends_with("form_moves/%s_0.png" % fid), "p2_pose0_" + fid)
		match fid:
			"cien":
				p2._execute_cien_hug()
			"pingjing":
				p2._execute_pingjing_palm()
			"bengzhu":
				p2._enter_bengzhu_active()
			"sikao":
				p2._execute_sikao_shatter()
			"emo":
				p2._begin_emo_charge()
			"shenge":
				p2._enter_shenge_active()
			"fennu":
				p2._begin_fennu_dash()
			"youyu":
				p2._enter_youyu_active()
			"gaoxing":
				p2._begin_gaoxing_roll()
		check(p2.stage == NailongPhase2.Stage.ACTIVE, "p2_active_stage_" + fid)
		check(p2.get_current_pose_path() == "form_moves/%s_1" % fid and boss.sprite.texture != null and boss.sprite.texture.resource_path.ends_with("form_moves/%s_1.png" % fid), "p2_pose1_" + fid)
		p2._enter_recovery(0.8)
		check(p2.stage == NailongPhase2.Stage.RECOVERY, "p2_recovery_stage_" + fid)
		check(p2.get_current_pose_path() == "form_moves/%s_2" % fid and boss.sprite.texture != null and boss.sprite.texture.resource_path.ends_with("form_moves/%s_2.png" % fid), "p2_pose2_" + fid)
		p2.reset_to_idle(99.0)

	# 2) 深度思考石化无敌 & 神格浮空无敌
	boss.set_form(3)
	boss.form_age = 10.0
	p2.begin("sikao")
	var hp_sikao_invuln: int = boss.hp
	check(boss.is_invulnerable(), "p2_sikao_statue_invulnerable_flag")
	boss.take_damage(50)
	check(boss.hp == hp_sikao_invuln, "p2_sikao_statue_blocks_damage")
	p2._execute_sikao_shatter()
	check(not boss.is_invulnerable(), "p2_sikao_shatter_ends_invulnerable")
	boss.take_damage(10)
	check(boss.hp == hp_sikao_invuln - 10, "p2_sikao_vulnerable_after_shatter")
	p2.reset_to_idle(99.0)

	boss.set_form(5)
	boss.form_age = 10.0
	p2.begin("shenge")
	var hp_shenge_invuln: int = boss.hp
	check(boss.is_invulnerable(), "p2_shenge_float_invulnerable_flag")
	boss.take_damage(50)
	check(boss.hp == hp_shenge_invuln, "p2_shenge_float_blocks_damage")
	p2._execute_shenge_cross()
	check(not boss.is_invulnerable(), "p2_shenge_cross_ends_invulnerable")
	boss.take_damage(10)
	check(boss.hp == hp_shenge_invuln - 10, "p2_shenge_vulnerable_after_cross")
	p2.reset_to_idle(99.0)

	# 3) 慈爱前摇受够伤害可打断，且不触发熊抱伤害与回血
	boss.set_form(0)
	boss.hp = boss.max_hp * 2 / 3 + 100
	boss.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 0)
	player.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 3.0)
	p2.begin("cien")
	check(p2.stage == NailongPhase2.Stage.WINDUP, "p2_cien_interrupt_starts_windup")
	boss.take_damage(tuning.NAILONG_P2_CIEN_INTERRUPT_DAMAGE)
	check(p2.cien_interrupted and p2.stage == NailongPhase2.Stage.RECOVERY, "p2_cien_interrupted_on_damage")
	check(p2.get_active_warnings().is_empty(), "p2_cien_interrupt_clears_warning")
	p2.reset_to_idle(99.0)

	# 4) 9 招预警范围 = 实际判定范围（站预警外不伤、站预警内受伤）
	# 4.0 cien 扇形预警（内伤且奶蛙回血，外不伤）
	boss.set_form(0)
	boss.hp = boss.max_hp * 2 / 3 + 50
	boss.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 0)
	player.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 3.5)
	player.hp = player.max_hp
	player.set("_hurt_iframe_timer", 0.0)
	player.set("_dash_iframe_timer", 0.0)
	p2.begin("cien")
	p2._dir = Vector3(0, 0, 1)
	player.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, -3.0) # 扇形背后预警外
	p2._execute_cien_hug()
	check(player.hp == player.max_hp, "p2_cien_outside_no_damage")
	p2.reset_to_idle(99.0)
	boss.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 0)
	player.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 3.5)
	player.hp = player.max_hp
	player.set("_hurt_iframe_timer", 0.0)
	player.set("_dash_iframe_timer", 0.0)
	var cien_boss_hp_before: int = boss.hp
	p2.begin("cien")
	p2._dir = Vector3(0, 0, 1)
	p2._execute_cien_hug()
	check(player.hp < player.max_hp and boss.hp > cien_boss_hp_before, "p2_cien_inside_damages_and_heals")
	p2.reset_to_idle(99.0)

	# 4.1 pingjing 直线大掌风矩形预警
	boss.set_form(1)
	boss.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 0)
	player.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 5.0)
	player.hp = player.max_hp
	player.set("_hurt_iframe_timer", 0.0)
	player.set("_dash_iframe_timer", 0.0)
	p2.begin("pingjing")
	p2._dir = Vector3(0, 0, 1)
	p2._seg_len = 10.0
	p2._execute_pingjing_palm()
	player.global_position = Vector3(tuning.NAILONG_P2_PINGJING_WIDTH * 0.5 + 1.5, tuning.BLOCK_ROAD_Y, 5.0)
	p2.stage_timer = p2.stage_dur * 0.9
	p2._step_pingjing_active(0.05)
	check(player.hp == player.max_hp, "p2_pingjing_outside_no_damage")
	p2.reset_to_idle(99.0)
	player.hp = player.max_hp
	player.set("_hurt_iframe_timer", 0.0)
	player.set("_dash_iframe_timer", 0.0)
	p2.begin("pingjing")
	p2._dir = Vector3(0, 0, 1)
	p2._seg_len = 10.0
	p2._execute_pingjing_palm()
	player.global_position = Vector3(0.0, tuning.BLOCK_ROAD_Y, 5.0)
	p2.stage_timer = p2.stage_dur * 0.9
	p2._step_pingjing_active(0.05)
	check(player.hp < player.max_hp, "p2_pingjing_inside_takes_damage")
	p2.reset_to_idle(99.0)

	# 4.2 bengzhu 三连砸地递增圆预警（R1 外不伤，R1 内伤；R3 半径 > R1 且 R3 内伤）
	boss.set_form(2)
	boss.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 0)
	player.hp = player.max_hp
	player.set("_hurt_iframe_timer", 0.0)
	player.set("_dash_iframe_timer", 0.0)
	p2.begin("bengzhu")
	player.global_position = Vector3(tuning.NAILONG_P2_BENGZHU_R1 + 1.2, tuning.BLOCK_ROAD_Y, 0.0)
	p2._enter_bengzhu_active()
	check(player.hp == player.max_hp, "p2_bengzhu_r1_outside_no_damage")
	p2._execute_bengzhu_slam(2) # R3 更大，能覆盖 R1 + 1.2
	check(player.hp < player.max_hp, "p2_bengzhu_r3_inside_takes_damage")
	p2.reset_to_idle(99.0)

	# 4.3 sikao 思想泡泡按速度预判落点圆预警
	boss.set_form(3)
	boss.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 0)
	player.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 4.0)
	player.velocity = Vector3(6.0, 0.0, 0.0)
	p2.begin("sikao")
	check(p2.sikao_last_predicted.x > player.global_position.x + 1.5, "p2_sikao_predicts_velocity")
	var b0: Dictionary = p2._sikao_bubbles[0]
	var btgt: Vector3 = b0["target"] as Vector3
	player.hp = player.max_hp
	player.set("_hurt_iframe_timer", 0.0)
	player.set("_dash_iframe_timer", 0.0)
	player.global_position = btgt + Vector3(tuning.NAILONG_P2_SIKAO_BUBBLE_RADIUS + 1.5, 0.0, 0.0)
	p2._detonate_sikao_bubble(b0)
	check(player.hp == player.max_hp, "p2_sikao_outside_no_damage")
	p2.reset_to_idle(99.0)
	player.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 4.0)
	player.velocity = Vector3.ZERO
	p2.begin("sikao")
	b0 = p2._sikao_bubbles[0]
	btgt = b0["target"] as Vector3
	player.hp = player.max_hp
	player.set("_hurt_iframe_timer", 0.0)
	player.set("_dash_iframe_timer", 0.0)
	player.global_position = btgt + Vector3(0.5, 0.0, 0.0)
	p2._detonate_sikao_bubble(b0)
	check(player.hp < player.max_hp, "p2_sikao_inside_takes_damage")
	p2.reset_to_idle(99.0)

	# 4.4 emo 直线冲锋 + 扇形喷火预警
	boss.set_form(4)
	boss.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 0)
	player.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 5.0)
	player.hp = player.max_hp
	player.set("_hurt_iframe_timer", 0.0)
	player.set("_dash_iframe_timer", 0.0)
	p2.begin("emo")
	p2._dir = Vector3(0, 0, 1)
	p2._seg_start = boss.global_position
	p2._seg_len = 8.0
	p2._begin_emo_charge()
	player.global_position = Vector3(tuning.NAILONG_P2_EMO_CHARGE_WIDTH * 0.5 + 1.6, tuning.BLOCK_ROAD_Y, 4.0)
	for _em in range(10):
		if p2.stage == NailongPhase2.Stage.ACTIVE and p2._emo_phase == 0:
			p2._step_emo_active(0.05)
	check(player.hp == player.max_hp, "p2_emo_charge_outside_no_damage")
	p2._emo_breath_origin = boss.global_position
	p2._emo_breath_dir = Vector3(0, 0, 1)
	player.global_position = p2._emo_breath_origin + Vector3(0, 0, 3.0)
	p2._execute_emo_breath()
	check(player.hp < player.max_hp, "p2_emo_breath_inside_takes_damage")
	p2.reset_to_idle(99.0)

	# 4.5 shenge 紫光柱 + 十字圣光预警
	boss.set_form(5)
	boss.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 0)
	player.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 5.0)
	player.hp = player.max_hp
	player.set("_hurt_iframe_timer", 0.0)
	player.set("_dash_iframe_timer", 0.0)
	p2.begin("shenge")
	p2._shenge_cross_center = Vector3(0, tuning.BLOCK_ROAD_Y, 0)
	player.global_position = Vector3(4.5, tuning.BLOCK_ROAD_Y, 4.5) # 十字对角安全区
	p2._execute_shenge_cross()
	check(player.hp == player.max_hp, "p2_shenge_cross_outside_no_damage")
	p2.reset_to_idle(99.0)
	player.hp = player.max_hp
	player.set("_hurt_iframe_timer", 0.0)
	player.set("_dash_iframe_timer", 0.0)
	p2.begin("shenge")
	p2._shenge_cross_center = Vector3(0, tuning.BLOCK_ROAD_Y, 0)
	player.global_position = Vector3(5.0, tuning.BLOCK_ROAD_Y, 0.0) # 十字正臂内
	p2._execute_shenge_cross()
	check(player.hp < player.max_hp, "p2_shenge_cross_inside_takes_damage")
	p2.reset_to_idle(99.0)

	# 4.6 fennu 暴走三连撞直线预警
	boss.set_form(6)
	boss.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 0)
	player.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 5.0)
	player.hp = player.max_hp
	player.set("_hurt_iframe_timer", 0.0)
	player.set("_dash_iframe_timer", 0.0)
	p2.begin("fennu")
	p2._dir = Vector3(0, 0, 1)
	p2._seg_start = boss.global_position
	p2._seg_len = 8.0
	p2._begin_fennu_dash()
	player.global_position = Vector3(tuning.NAILONG_P2_FENNU_WIDTH * 0.5 + 1.6, tuning.BLOCK_ROAD_Y, 4.0)
	for _fn in range(8):
		if p2.stage == NailongPhase2.Stage.ACTIVE and not p2._fennu_turning:
			p2._step_fennu_active(0.05)
	check(player.hp == player.max_hp, "p2_fennu_outside_no_damage")
	p2.reset_to_idle(99.0)
	boss.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 0)
	player.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 4.0)
	player.hp = player.max_hp
	player.set("_hurt_iframe_timer", 0.0)
	player.set("_dash_iframe_timer", 0.0)
	p2.begin("fennu")
	p2._dir = Vector3(0, 0, 1)
	p2._seg_start = boss.global_position
	p2._seg_len = 8.0
	p2._begin_fennu_dash()
	for _fn in range(8):
		if p2.stage == NailongPhase2.Stage.ACTIVE and not p2._fennu_turning:
			p2._step_fennu_active(0.05)
	check(player.hp < player.max_hp, "p2_fennu_inside_takes_damage")
	p2.reset_to_idle(99.0)

	# 4.7 youyu 泪如雨下圆预警
	boss.set_form(7)
	boss.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 0)
	player.hp = player.max_hp
	player.set("_hurt_iframe_timer", 0.0)
	player.set("_dash_iframe_timer", 0.0)
	p2.begin("youyu")
	player.global_position = Vector3(tuning.NAILONG_P2_YOUYU_RADIUS + 1.6, tuning.BLOCK_ROAD_Y, 0.0)
	p2._enter_youyu_active()
	check(player.hp == player.max_hp, "p2_youyu_outside_no_damage")
	p2.reset_to_idle(99.0)
	player.hp = player.max_hp
	player.set("_hurt_iframe_timer", 0.0)
	player.set("_dash_iframe_timer", 0.0)
	p2.begin("youyu")
	player.global_position = Vector3(tuning.NAILONG_P2_YOUYU_RADIUS * 0.4, tuning.BLOCK_ROAD_Y, 0.0)
	p2._enter_youyu_active()
	check(player.hp < player.max_hp, "p2_youyu_inside_takes_damage")
	p2.reset_to_idle(99.0)
	for prj: Node in get_tree().get_nodes_in_group("projectiles"):
		prj.queue_free()

	# 4.8 gaoxing 笑到打滚直线预警 + 旋转滚球
	boss.set_form(8)
	boss.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 0)
	player.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 5.0)
	player.hp = player.max_hp
	player.set("_hurt_iframe_timer", 0.0)
	player.set("_dash_iframe_timer", 0.0)
	p2.begin("gaoxing")
	p2._dir = Vector3(0, 0, 1)
	p2._seg_start = boss.global_position
	p2._seg_len = 8.0
	p2._begin_gaoxing_roll()
	player.global_position = Vector3(tuning.NAILONG_P2_GAOXING_WIDTH * 0.5 + 1.6, tuning.BLOCK_ROAD_Y, 4.0)
	for _gx in range(8):
		if p2.stage == NailongPhase2.Stage.ACTIVE:
			p2._step_gaoxing_active(0.05)
	check(player.hp == player.max_hp, "p2_gaoxing_outside_no_damage")
	check(absf(boss.sprite.rotation.z) > 0.1 or p2.stage == NailongPhase2.Stage.RECOVERY, "p2_gaoxing_ball_spins")
	p2.reset_to_idle(99.0)
	boss.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 0)
	player.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 4.0)
	player.hp = player.max_hp
	player.set("_hurt_iframe_timer", 0.0)
	player.set("_dash_iframe_timer", 0.0)
	p2.begin("gaoxing")
	p2._dir = Vector3(0, 0, 1)
	p2._seg_start = boss.global_position
	p2._seg_len = 8.0
	p2._begin_gaoxing_roll()
	for _gx in range(8):
		if p2.stage == NailongPhase2.Stage.ACTIVE:
			p2._step_gaoxing_active(0.05)
	check(player.hp < player.max_hp, "p2_gaoxing_inside_takes_damage")
	p2.reset_to_idle(99.0)

	# 5) 奶警动画帧切换与朝左翻转检查
	var test_cop := Police.new()
	test_cop.setup(PoliceTiers.Tier.PATROL, player, [])
	world.get("_police_layer").add_child(test_cop)
	test_cop.global_position = Vector3(-4, tuning.BLOCK_ROAD_Y, 0)
	test_cop.set_nailong_mode("milk", boss)
	test_cop.set("_facing_dir", Vector3(-1, 0, 0))
	test_cop.call("_update_nailong_sticker", 3.0)
	check(test_cop.get("_nailong_sticker").flip_h == true and String(test_cop.get("_nailong_tex_path")).begins_with("misc/naijing_run_"), "milk_police_runs_and_flips_left")
	test_cop.state = Police.State.WINDUP
	test_cop.call("_update_nailong_sticker", 0.0)
	check(String(test_cop.get("_nailong_tex_path")) == "misc/naijing_windup", "milk_police_windup_tex")
	test_cop.call("_apply_damage", 1, Vector3.RIGHT)
	check(String(test_cop.get("_nailong_tex_path")) == "misc/naijing_hurt", "milk_police_hurt_tex")
	test_cop.queue_free()

	boss.form = -1
	var sun_light: DirectionalLight3D = world.get_node_or_null(NodePath("WindowSunLight")) as DirectionalLight3D
	var day_sun_energy: float = tuning.SUN_LIGHT_ENERGY
	if is_instance_valid(boss.moon):
		boss.moon.call("_apply_night_strength", 1.0)
		check(is_instance_valid(sun_light) and absf(sun_light.light_energy - tuning.NAILONG_NIGHT_SUN_ENERGY) < 0.05, "phase2_moonlight_3d_sun_energy")
		check(world.get_node_or_null(NodePath("NailongMoonPoolLight")) != null, "phase2_moon_pool_light_spawned")
	boss.take_damage(10000)
	check(boss.phase == 3 and boss.hp == boss.max_hp / 3, "phase3_one_third_boundary")
	if is_instance_valid(boss.moon):
		boss.moon.call("restore_daylight_immediately")
		check(is_instance_valid(sun_light) and absf(sun_light.light_energy - day_sun_energy) < 0.05, "phase3_restores_daylight_sun_energy")
	boss.transition = 0
	check(not NailongFamily.IDS.has("nai_wa"), "family_excludes_boss_nai_wa")
	check(is_instance_valid(boss.family_combos), "phase3_has_family_combos_controller")
	boss.family_combos.set_physics_process(false)
	boss.family_combos.enabled = false

	# ===================== 修正 4B：三阶段 13 个奶家连携技专项断言 =====================
	# 1. 全部 13 个连携技均进入 WINDUP 且至少有 1 个地面预警节点
	boss.family_combos.last_echoable_combo = "bean_bomb"
	for combo_id: String in NailongFamilyCombos.ALL_COMBOS:
		boss.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 0)
		player.global_position = Vector3(0, tuning.BLOCK_ROAD_Y, 6.0)
		boss.family_combos.begin(combo_id)
		check(boss.family_combos.stage == NailongFamilyCombos.Stage.WINDUP, "p3_combo_windup_" + combo_id)
		check(boss.family_combos.get_active_warnings().size() >= 1, "p3_combo_has_warning_" + combo_id)
		boss.family_combos.clear_warnings()
		boss.family_combos.clear_actors()

	# 2. 奶瓶喂奶：奶瓶有血条且打掉会中断回血并使奶蛙进入硬直
	boss.hp = boss.max_hp / 4
	boss.family_combos.begin("bottle_feed")
	var bottle: NailongFamily = boss.family_combos.active_bottle
	check(is_instance_valid(bottle) and bottle.destructible and bottle.max_hp == tuning.NAILONG_P3_BOTTLE_HP, "p3_bottle_spawned_with_hp")
	boss.family_combos._enter_active_for("bottle_feed")
	var hp_before_heal: int = boss.hp
	boss.family_combos._step_active(tuning.NAILONG_P3_BOTTLE_HEAL_TICK + 0.05)
	check(boss.hp > hp_before_heal and boss.family_combos.bottle_heal_count >= 1, "p3_bottle_heals_while_alive")
	var hp_after_one_heal: int = boss.hp
	bottle.take_damage(999)
	check(boss.family_combos.bottle_interrupted, "p3_bottle_destroy_sets_interrupted")
	check(boss.family_combos.stage == NailongFamilyCombos.Stage.STAGGER, "p3_bottle_destroy_staggers_boss")
	boss.family_combos._step_stagger(0.5)
	check(boss.hp == hp_after_one_heal, "p3_bottle_interrupted_stops_healing")
	boss.family_combos.reset_to_idle(99.0)

	# 3. 奶蛋回旋：打碎滚出的奶蛋会蹦出小奶蛙
	boss.family_combos.begin("egg_boomerang")
	boss.family_combos._enter_active_for("egg_boomerang")
	var first_egg: NailongFamily = boss.family_combos._egg_lanes[0]["actor"] as NailongFamily
	check(is_instance_valid(first_egg) and first_egg.destructible, "p3_egg_boomerang_destructible")
	first_egg.take_damage(999)
	check(get_tree().get_nodes_in_group("nailong_family").any(func(n: Node): return n is NailongFamily and n.kind == "xiao_nai_wa"), "p3_egg_shatter_spawns_xiao_nai_wa")
	boss.family_combos.reset_to_idle(99.0)

	# 4. 豆奶复读：忠实复读上一招（连续测试两招）
	boss.family_combos.begin("tea_splash")
	boss.family_combos.begin("dou_nai_echo")
	check(boss.family_combos.last_echoed_combo == "tea_splash", "p3_dou_nai_echoes_tea_splash")
	check(boss.family_combos.get_active_warnings().size() >= 1, "p3_dou_nai_echo_has_warning")
	boss.family_combos.begin("chicken_bomb")
	boss.family_combos.begin("dou_nai_echo")
	check(boss.family_combos.last_echoed_combo == "chicken_bomb", "p3_dou_nai_echoes_chicken_bomb")
	boss.family_combos.reset_to_idle(99.0)

	# 5. 三阶段距离选招与同招不连出
	boss.hp = boss.max_hp / 3
	boss.family_combos._finale_used = true
	boss.family_combos._bottle_cd = 99.0
	boss.family_combos.last_combo = ""
	boss.family_combos.last_echoable_combo = ""
	var p3_close_ok := true
	var p3_no_repeat := true
	var p3_prev := ""
	for _ci in range(16):
		var cp: String = boss.family_combos.choose_next_combo(3.2)
		if cp not in NailongFamilyCombos.CLOSE_COMBOS:
			p3_close_ok = false
		if cp == p3_prev:
			p3_no_repeat = false
		p3_prev = cp
		boss.family_combos.last_combo = cp
	check(p3_close_ok, "p3_close_range_picks_close_combos")
	check(p3_no_repeat, "p3_no_consecutive_repeat")
	boss.family_combos.reset_to_idle(99.0)
	for relative: Node in get_tree().get_nodes_in_group("nailong_family"):
		relative.queue_free()
	for i in 12:
		for meta in player.get_meta_list():
			if String(meta).begins_with("nailong_"):
				player.remove_meta(meta)
		var pet := preload("res://player/zodiac_pet.gd").new()
		world.add_child(pet)
		pet.setup(player, i)
		check(pet.sprite.texture != null, "zodiac_%d_sticker" % i)
		if i == 4:
			check(pet.sprite.texture.resource_path.ends_with("zodiac/long.png"), "zodiac_dragon_uses_long_sticker")
			if DisplayServer.get_name() != "headless":
				var shot_dir := ""
				for arg in OS.get_cmdline_user_args():
					if arg.begins_with("--shot="):
						shot_dir = arg.substr(7)
				if not shot_dir.is_empty():
					boss.visible = false
					pet.global_position = player.global_position + Vector3(1.5, 0, 1.5)
					await get_tree().process_frame
					await get_tree().process_frame
					await RenderingServer.frame_post_draw
					get_viewport().get_texture().get_image().save_png(shot_dir.path_join("zodiac_dragon.png"))
					boss.visible = true
		for key in tuning.NAILONG_PET_BONUSES[i]:
			check(player.get_meta("nailong_" + key) == tuning.NAILONG_PET_BONUSES[i][key], "zodiac_%d_bonus_%s" % [i, key])
		if i == 11:
			var food: Node3D = root_food(player.global_position)
			player.hp = player.max_hp - 30
			var food_before := player.hp
			pet._eat_food()
			check(player.hp == food_before + tuning.NAILONG_PET_FOOD_HEAL * 2, "pig_food_heals_double")
			food.queue_free()
		pet.queue_free()
	var power := preload("res://player/nailong_wheel_power.gd").new()
	world.add_child(power)
	power.setup(player)
	power._selected(4)
	check(player.get_meta("nailong_damage") == 2.0, "wheel_evil_damage_double")
	power._selected(8)
	check(player.get_meta("nailong_damage") == 1.0 and player.get_meta("nailong_coins") == 2.0, "wheel_resets_previous_buff")
	power._selected(5)
	check(int(player.get_meta("nailong_invulnerable_until")) > Time.get_ticks_msec(), "wheel_divine_invulnerability")
	power.free()
	await _run_meme_card_tests(world, player)
	# 清理仍驻场的奶龙测试对象，让双打测试从空场开始。
	if is_instance_valid(boss):
		boss.free()
	_check_difficulty_runtime(world.get_police_director())
	await _check_troops1_runtime(world, player, world.get_police_director())
	await _check_troops2_runtime(world, player, world.get_police_director())
	_check_armor_and_buffs(player)
	_check_house_skins()
	_check_hand_weapons()
	await _check_skills_and_hero_lines(world, player)
	# 前面查增援时派来的装甲车和直升机还在跑，会撞飞后面检查里的玩家
	for gn: StringName in [&"tanks", &"helicopters", &"police_mechs"]:
		for n: Node in get_tree().get_nodes_in_group(gn):
			n.queue_free()
	await get_tree().physics_frame
	await UptreeChecks.new().run(self, world, player)
	await PlayChecks.new().run(self, world, player)
	await _check_shop67_and_hero_stats(world, player)
	await _check_tarot(world, player)
	await _check_town_props(world, player)
	await _check_hit_feel(world, player)
	print("[NailongTests] RESULT checks=%d failures=%d" % [checks, failures])
	get_tree().quit(0 if failures == 0 else 1)


func _check_armor_and_buffs(player: Player) -> void:
	var b := RunState.build
	b.reset_for_run()
	player.set_meta("nailong_damage", 1.0)
	var pos := player.global_position + Vector3.FORWARD
	var tank := ArmoredTank.new()
	world.add_child(tank)
	tank.setup(player, Rect2(), pos, 0.0)
	var initial := tank.hp
	tank.take_chip_damage(20, "bat", "球棒", pos)
	check(initial - tank.hp == 7, "装甲车完整护甲承受面板的 35%")
	tank.tick_armor(2.99)
	check(tank.cracks.stacks == 1, "三秒内保留裂痕")
	tank.tick_armor(0.02)
	check(tank.cracks.stacks == 0, "三秒后开始掉层")
	for i in 7:
		tank.take_chip_damage(2, "bat", "球棒", pos)
	check(tank.break_left == 0.0 and tank.cracks.stacks == 7, "第七击仍有甲")
	tank.take_chip_damage(2, "bat", "球棒", pos)
	check(tank.break_left == 6.0 and tank.cracks.stacks == 0, "第八击破甲六秒并清层")
	check(tank.take_chip_damage(20, "bat", "球棒", pos) == 40, "破甲近战两倍")
	tank.tick_armor(6.01)
	check(tank.take_chip_damage(8, "sledgehammer", "拆迁锤", pos, true) == 8 and tank.cracks.stacks == 2, "进化锤保留重伤并加两层")
	tank.take_chip_damage(2, "flail", "链枷", pos)
	for i in 2:
		tank.take_chip_damage(8, "chainsaw", "电锯人", pos, true)
	check(tank.cracks.stacks == 4, "链枷两层，电锯前两下不加层")
	check(tank.take_chip_damage(8, "chainsaw", "电锯人", pos, true) == 8 and tank.cracks.stacks == 5, "电锯第三下加一层且重伤不减")
	var mech := PoliceMech.new()
	world.add_child(mech)
	mech.setup(player, world, Rect2(), pos, false)
	mech.take_melee_damage(20, "球棒", pos, Vector3.FORWARD, "bat")
	check(mech.armor == mech.max_armor - 7 and mech.hp == mech.max_hp, "机甲外甲削减 35%，本体不掉血")
	for i in Tuning.ARMOR_MECH_STACKS - 2:
		mech.take_melee_damage(2, "球棒", pos, Vector3.FORWARD, "bat")
	check(mech.has_armor() and mech.armor > 1, "机甲满层前仍有外甲")
	mech.take_melee_damage(2, "球棒", pos, Vector3.FORWARD, "bat")
	check(not mech.has_armor() and mech._armor_restore_timer == 12.0, "机甲裂痕满进入原碎甲窗口")
	check(mech.take_melee_damage(10, "球棒", pos, Vector3.FORWARD, "bat") == 20, "机甲碎甲近战两倍")
	var cop := Police.new()
	cop.setup(PoliceTiers.Tier.RIOT, player, [])
	world.add_child(cop)
	cop.global_position = pos
	cop._set_facing_dir(Vector3.BACK)
	for i in 3:
		cop.trigger_shield_block(player.global_position, "bat")
	check(cop.is_blocked_by_shield(player.global_position) and cop.cracks.stacks == 3, "盾能挡前三下")
	cop.trigger_shield_block(player.global_position, "bat")
	check(not cop._has_shield and not cop._shield_pivot.visible and cop.shield_down == 5.0, "第四下盾飞")
	cop.tick_shield(4.99)
	check(not cop._has_shield, "未到五秒不恢复")
	cop.tick_shield(0.02)
	check(cop._has_shield and cop._shield_pivot.visible and cop.cracks.stacks == 0, "五秒后盾满耐久恢复")
	cop.take_weapon_hit(Vector3.FORWARD, player.global_position, 1, -1, -1, -1, "sledgehammer", true)
	check(not cop._has_shield, "原有一击破盾仍生效")
	var prev_wanted_lv := Investigation.wanted_level
	Investigation.wanted_level = 1
	b.set_weapon_loadout(["shotgun"])
	check(not b.can_offer_item("opener"), "无近战不出开罐器")
	b.set_weapon_loadout(["bat"])
	check(not b.can_offer_item("opener"), "开罐器已退出三选一，持有近战也不再提供")
	b.grant_item_directly("protein")
	check(is_equal_approx(b.get_damage_mult(), 1.15), "蛋白粉单层加伤")
	var total := 0
	var legal := true
	for i in 10000:
		var roll := b.compute_attack_damage(3)
		legal = legal and roll in [3, 4]
		total += roll
	var mean := total / 10000.0
	check(legal and absf(mean / 3.45 - 1.0) < 0.02, "概率取整一万次均值 %.4f，误差 %.3f%%" % [mean, absf(mean / 3.45 - 1.0) * 100])
	player.max_hp = 100
	player.hp = 30
	b.grant_item_directly("knee_pads")
	check(player.hp == 50 and player.max_hp == 120, "护膝单层增血并立即回复")
	for id in ["protein", "red_bull", "knee_pads", "opener"]:
		for i in 6:
			b.grant_item_directly(id)
		check(not b.can_offer_item(id) and b.item_count(id) == {"protein":5, "red_bull":4, "knee_pads":3, "opener":2}[id], "%s 叠满退出道具池" % id)
	check(is_equal_approx(b.get_damage_mult(), 1.75), "蛋白粉五层")
	check(is_equal_approx(b.attack_cooldown_mult(), 0.6), "红牛四层冷却缩短四成")
	check(player.max_hp == 160 and player.hp == 90, "护膝三层上限与回复")
	tank.take_chip_damage(2, "bat", "球棒", pos)
	check(tank.break_left > 0 and tank.take_chip_damage(10, "bat", "球棒", pos) == 25, "两层开罐器额外两道裂痕且倍率为 2.5")
	check(is_equal_approx(Investigation.police_follow_mult(9999, 15), 1.0), "玩家变强普通警察不加血")
	var stretcher := MedicStretcher.new()
	stretcher.medic_a = Police.new()
	stretcher.medic_a.free()
	check(not stretcher.is_active_squad(), "医疗兵先释放后担架安全退出")
	stretcher.free()
	Investigation.wanted_level = prev_wanted_lv
	for target in [tank, mech, cop]:
		target.queue_free()


func _run_meme_card_tests(world: Node, player: Player) -> void:
	# 24 张 Joker 梗卡单测（每张至少 1 条 + 抽卡不重复/不占进化保底）
	check(MemeDefs.get_count() == 24, "meme_defs_has_24_cards")
	var all_tex_ok: bool = true
	for m_v: Variant in MemeDefs.get_all():
		var m: Dictionary = m_v as Dictionary
		if not ResourceLoader.exists(String(m.get("tex_path", ""))):
			all_tex_ok = false
	check(all_tex_ok, "meme_defs_all_24_textures_exist")

	# 抽卡概率、一次最多 1 张、已拥有不重复、不占进化保底格
	var b: BuildState = RunState.build
	b.reset_for_run()
	b.add_weapon("sledgehammer", Tuning.WEAPON_MAX_LEVEL)
	b.grant_item_directly("demolition_crew") # 满足大锤进化条件
	var orig_chance: float = Tuning.MEME_OFFER_CHANCE
	Tuning.MEME_OFFER_CHANCE = 1.0
	b.grant_meme_directly("doge")
	var opts_test: Array[Dictionary] = b._generate_choice_options(false)
	var meme_in_opts: int = 0
	var dup_doge: bool = false
	var first_is_evo: bool = (not opts_test.is_empty() and String(opts_test[0].get("choice_type", "")) == "evolution")
	for opt: Dictionary in opts_test:
		if String(opt.get("choice_type", "")) == "meme":
			meme_in_opts += 1
			if String(opt.get("id", "")) == "meme_doge":
				dup_doge = true
	Tuning.MEME_OFFER_CHANCE = orig_chance
	check(first_is_evo and meme_in_opts == 1 and not dup_doge, "meme_offer_respects_evo_and_no_dup")

	b.reset_for_run()
	# 清理前序奶龙测试在 player 上挂载的临时元数据
	player.set_meta("nailong_food_heal", 1.0)
	player.set_meta("nailong_invulnerable_until", 0)
	player.set_meta("nailong_dodge_ready", false)
	player.set_meta("nailong_shield", false)
	player.set_meta("nailong_guard", false)
	var mr: MemeRuntime = player.get_meme_runtime()
	check(mr != null, "meme_runtime_attached_to_player")
	if mr == null:
		return

	# #1 高雅企鹅：连续 2 秒不攻击 -> 必暴击 ×2.5
	b.grant_meme_directly("gaoya_penguin")
	mr._idle_attack_timer = 0.0
	mr._gaoya_ready = false
	mr._process(Tuning.MEME_GAOYA_WAIT_SEC + 0.1)
	check(mr.is_gaoya_ready(), "meme_01_gaoya_penguin_ready_after_2s")
	var gaoya_atk: Dictionary = mr.consume_attack_buffs()
	check(bool(gaoya_atk["gaoya_crit"]) and is_equal_approx(float(gaoya_atk["gaoya_mult"]), 2.5), "meme_01_gaoya_penguin_consumes_2_5x")

	# #2 野生狗奶：回血掉落物永不消失 & 回血 +50%
	b.grant_meme_directly("wild_dog_milk")
	var mk := PickupItem.new()
	world.add_child(mk)
	mk.setup(PickupItem.KIND_MEDKIT, Vector3.ZERO)
	mk._age = 999.0
	mk._physics_process(0.05)
	check(not mk.is_queued_for_deletion(), "meme_02_wild_dog_milk_never_despawns")
	player.max_hp = 100
	player.hp = 40
	mk._collect(player)
	check(player.hp == 40 + roundi(Tuning.MEDKIT_HEAL_AMOUNT * Tuning.MEME_WILD_DOG_MILK_HEAL_MULT), "meme_02_wild_dog_milk_heals_plus_50pct")

	# #3 Doge：暴击率 +15%
	b.grant_meme_directly("doge")
	check(is_equal_approx(mr.get_crit_chance_bonus(), Tuning.MEME_BASE_CRIT_CHANCE + 0.15), "meme_03_doge_adds_15pct_crit")

	# #4 跳舞小浣熊：召唤进入 meme_pedro_decoys 且吸引 6m 内警察
	b.grant_meme_directly("pedro")
	mr.spawn_pedro_now()
	var pedros: Array[Node] = get_tree().get_nodes_in_group(&"meme_pedro_decoys")
	check(not pedros.is_empty(), "meme_04_pedro_decoy_spawned")
	for pd: Node in pedros:
		pd.queue_free()

	# #5 Tung Tung Tung Sahur：近战伤害 +50% & 第 3 下命中计数
	b.grant_meme_directly("tung_sahur")
	check(is_equal_approx(mr.get_melee_damage_mult(), 1.5), "meme_05_tung_sahur_melee_1_5x")
	mr._tung_hit_count = 0
	var tung_before: int = b.get_meme_trigger_count("tung_sahur")
	mr.on_melee_hit_any(player.global_position)
	mr.on_melee_hit_any(player.global_position)
	mr.on_melee_hit_any(player.global_position)
	check(b.get_meme_trigger_count("tung_sahur") == tung_before + 1, "meme_05_tung_sahur_every_3rd_hit")

	# #6 Huh 猫：发呆 2 秒接口
	b.grant_meme_directly("huh_cat")
	var test_cop := Police.new()
	world.add_child(test_cop)
	test_cop.setup(PoliceTiers.Tier.GUARD, player, [player.global_position])
	test_cop.global_position = player.global_position + Vector3(3.0, 0.0, 0.0)
	test_cop.apply_meme_stun(Tuning.MEME_HUH_STUN_SEC, "HUH?", Color.YELLOW)
	check(test_cop.is_stunned() and test_cop._stun_timer >= 1.9, "meme_06_huh_cat_stuns_2s")

	# #7 This is fine：火伤免疫 + 火中加速 +30%
	b.grant_meme_directly("this_is_fine")
	player.hp = 80
	player._hurt_iframe_timer = 0.0
	var fire_hit: bool = player.take_damage(15, player.global_position, 0.0, 0.0, 1.0, false, "swat_molotov")
	check(not fire_hit and player.hp == 80 and is_equal_approx(mr.get_move_speed_mult(), 1.3), "meme_07_this_is_fine_immune_and_fast")
	mr._in_fire_now = false

	# #8 百人打猩猩：12m 内警察 >= 10 时伤害 ×1.5
	b.grant_meme_directly("gorilla")
	b.meme_gorilla_active = false
	var dmg_normal: float = b.get_damage_mult()
	b.meme_gorilla_active = true
	var dmg_gorilla: float = b.get_damage_mult()
	check(is_equal_approx(dmg_gorilla, dmg_normal * 1.5), "meme_08_gorilla_damage_1_5x")
	b.meme_gorilla_active = false

	# #9 我要验牌：3 次重抽 + 3D/2D 按钮均可用
	b.grant_meme_directly("yanpai")
	b.yanpai_rerolls_left = Tuning.MEME_YANPAI_MAX_USES
	ItemChoiceUI.fast_mode = true
	b.request_item_choice("验牌测试")
	var choice_ui: ItemChoiceUI = world.call("get_item_choice_ui") as ItemChoiceUI
	check(choice_ui != null and choice_ui.get_yanpai_button() != null and choice_ui.get_yanpai_button().visible, "meme_09_yanpai_button_visible_3d")
	var reroll_ok_1: bool = choice_ui.trigger_yanpai_reroll()
	check(reroll_ok_1 and b.yanpai_rerolls_left == 2, "meme_09_yanpai_reroll_decrements_3d")
	# 切换 2D 后备版验证按钮仍可用
	var prev_3d: bool = Tuning.CARD_UI_3D
	Tuning.CARD_UI_3D = false
	choice_ui.choose_index(0)
	b.request_item_choice("验牌2D测试")
	var reroll_ok_2: bool = choice_ui.trigger_yanpai_reroll()
	check(reroll_ok_2 and b.yanpai_rerolls_left == 1, "meme_09_yanpai_reroll_works_2d")
	choice_ui.choose_index(0)
	Tuning.CARD_UI_3D = prev_3d

	# #10 大的要来了：触发天降大炸弹预警节点
	b.grant_meme_directly("dade")
	var dade_before: int = b.get_meme_trigger_count("dade")
	mr.trigger_dade_strike_now()
	check(b.get_meme_trigger_count("dade") == dade_before + 1, "meme_10_dade_triggers_strike")

	# #11 阿米嘎蒂朵喵喵：DJ 时间攻速 +30%
	b.grant_meme_directly("amiga_cat")
	mr.trigger_amiga_dj_now()
	check(mr.is_amiga_dj_active() and is_equal_approx(mr.get_attack_speed_mult(), 1.3), "meme_11_amiga_cat_dj_aspd_plus_30pct")

	# #12 电子木鱼 & #13 蚌埠住了：满 100 功德优先用木鱼（回 30% 血并清零），再用蚌壳（回 20% 血 + 60s 冷却）
	b.grant_meme_directly("muyu")
	b.grant_meme_directly("bangbu")
	b.muyu_merit = 0
	b.add_muyu_merit(100)
	check(b.muyu_merit == 100 and b.can_muyu_revive(), "meme_12_muyu_reaches_100_merit")
	mr.bangbu_cooldown_left = 0.0
	var save1: Dictionary = mr.try_prevent_lethal_damage(100)
	check(bool(save1["saved"]) and int(save1["new_hp"]) == 30 and b.muyu_merit == 0 and mr.bangbu_cooldown_left <= 0.0, "meme_12_muyu_priority_before_bangbu")
	var save2: Dictionary = mr.try_prevent_lethal_damage(100)
	check(bool(save2["saved"]) and int(save2["new_hp"]) == 20 and mr.bangbu_cooldown_left >= 59.0, "meme_13_bangbu_revives_20pct_with_60s_cd")
	var save3: Dictionary = mr.try_prevent_lethal_damage(100)
	check(not bool(save3["saved"]), "meme_13_bangbu_blocked_during_cooldown")

	# #14 小丑竟是我自己：选中后立刻再来一次三选一（标题「小丑竟是我自己」）
	b._current_choice_options = [MemeDefs.build_choice_option(MemeDefs.get_def("clown"))]
	b._choice_open = true
	b.choose_item_by_index(0)
	await get_tree().process_frame
	check(b.is_item_choice_open() and b._current_choice_reason == "小丑竟是我自己", "meme_14_clown_reopens_choice_with_title")
	if choice_ui != null and choice_ui.is_open():
		choice_ui.choose_index(0)

	# #15 疯狂星期四：星期四概率翻倍判定
	b.grant_meme_directly("kfc_thursday")
	check(MemeDefs.is_kfc_thursday(Time.WEEKDAY_THURSDAY) and not MemeDefs.is_kfc_thursday(Time.WEEKDAY_MONDAY), "meme_15_kfc_thursday_weekday_check")
	check(is_equal_approx(MemeDefs.get_kfc_drop_chance(Time.WEEKDAY_THURSDAY), 0.10) and is_equal_approx(MemeDefs.get_kfc_drop_chance(Time.WEEKDAY_MONDAY), 0.05), "meme_15_kfc_thursday_double_chance")

	# #16 依托答辩：减速 50%
	b.grant_meme_directly("yituo")
	var base_cop_spd: float = test_cop.get_current_speed()
	test_cop.apply_meme_slow(Tuning.MEME_YITUO_SLOW_MULT, 1.0)
	check(is_equal_approx(test_cop.get_current_speed(), base_cop_spd * 0.5), "meme_16_yituo_slows_police_50pct")
	mr.spawn_yituo_patch(player.global_position)

	# #17 灭建国是谁呀：破防 2s 不动，之后 4s 受伤 ×2
	b.grant_meme_directly("mj_mie_jianguo")
	test_cop.max_hp = 50
	test_cop.hp = 50
	test_cop.apply_doxxed("王建军", 2.0, 4.0)
	check(test_cop.is_stunned() and test_cop._dox_name == "王建军", "meme_17_doxxed_stuns_with_name")
	test_cop._dox_stun_left = 0.0
	test_cop._apply_damage(5, Vector3.RIGHT)
	check(test_cop.hp == 40, "meme_17_doxxed_double_damage_after_stun")

	# #18 灭霸全家福：4 位亲戚均可触发
	b.grant_meme_directly("mj_mie_family")
	var fam_0: String = mr.trigger_mie_family_now(0)
	var fam_1: String = mr.trigger_mie_family_now(1)
	var fam_2: String = mr.trigger_mie_family_now(2)
	var fam_3: String = mr.trigger_mie_family_now(3)
	check(fam_0 == "灭火器" and fam_1 == "灭蚊拍" and fam_2 == "灭鼠器" and fam_3 == "灭国栋", "meme_18_mie_family_all_4_relatives")

	# #19 火箭浣熊：增援预警红圈
	b.grant_meme_directly("mj_rocket")
	var rkt_before: int = b.get_meme_trigger_count("mj_rocket")
	mr.spawn_reinforce_warning(player.global_position + Vector3(4.0, 0.0, 0.0), 3.0)
	check(b.get_meme_trigger_count("mj_rocket") == rkt_before + 1, "meme_19_rocket_reinforce_warning")

	# #20 伤感文案灭霸：停手 3 秒叠 1 层 emo，上限 5 层，下击每层 +40%
	b.grant_meme_directly("mj_sad_thanos")
	mr.emo_stacks = 0
	mr._emo_accum_timer = 0.0
	mr._process(18.5)
	check(mr.emo_stacks == 5, "meme_20_sad_thanos_caps_at_5_emo")
	var emo_atk: Dictionary = mr.consume_attack_buffs()
	check(int(emo_atk["emo_stacks"]) == 5 and is_equal_approx(float(emo_atk["emo_mult"]), 3.0) and bool(emo_atk["emo_shockwave"]), "meme_20_sad_thanos_5_stack_mult_and_wave")

	# #21 我不跟你们玩了：血量 < 25% 移速 ×2 + 60s 冷却
	b.grant_meme_directly("mj_wont_play")
	mr.wont_play_cooldown_left = 0.0
	mr._wont_play_speed_timer = 0.0
	var esc_ok: bool = mr.check_low_hp_escape(20, 100)
	check(esc_ok and is_equal_approx(mr.get_move_speed_mult(), 2.0) and mr.wont_play_cooldown_left >= 59.0, "meme_21_wont_play_triggers_below_25pct")
	mr._wont_play_speed_timer = 0.0

	# #22 蚁人去哪了：锁定装甲车 3s 后扣 25% 最大血量
	b.grant_meme_directly("mj_antman")
	var ant_tank := ArmoredTank.new()
	world.add_child(ant_tank)
	ant_tank.setup(player, Rect2(-50, -50, 100, 100), player.global_position + Vector3(5.0, 0.0, 0.0), 0.0, 1.0)
	var tank_hp_before: int = ant_tank.hp
	var ant_ok: bool = mr.trigger_antman_now()
	check(ant_ok, "meme_22_antman_targets_tank")
	for child_v: Variant in FX.get_vfx_layer().get_children():
		if child_v is MemeRuntime.AntmanTargetEffect:
			(child_v as MemeRuntime.AntmanTargetEffect)._process(Tuning.MEME_ANTMAN_DELAY_SEC + 0.1)
	check(ant_tank.hp == tank_hp_before - roundi(float(ant_tank.max_hp) * 0.25), "meme_22_antman_deals_25pct_boss_hp")
	ant_tank.queue_free()

	# #23 67 餐厅：领域内警察被盒饭定身
	b.grant_meme_directly("mj_restaurant67")
	mr.trigger_restaurant67_now()
	test_cop.apply_bento_lock(1.0)
	check(test_cop.is_bento_locked(), "meme_23_restaurant67_bento_locks_police")

	# #24 贾维斯：自动打最近警察 + 10% 打歪逻辑
	b.grant_meme_directly("mj_jarvis")
	test_cop.hp = 50
	var hp_pre_j: int = test_cop.hp
	var hit_j: bool = mr.trigger_jarvis_shot_now(0)
	var miss_j: bool = mr.trigger_jarvis_shot_now(1)
	check(hit_j and test_cop.hp < hp_pre_j and miss_j, "meme_24_jarvis_hits_and_misses")

	test_cop.queue_free()
	ItemChoiceUI.fast_mode = false

func root_food(pos: Vector3) -> Node3D:
	var food := Node3D.new()
	world.add_child(food)
	food.global_position = pos
	food.add_to_group("food")
	return food


func _check_difficulty_runtime(director: PoliceDirector) -> void:
	# 短局可能见不到后期，直接推进调度器并检查真实生成节点。
	Investigation.wanted_level = 16
	var warnings: Array[String] = []
	director.boss_warning.connect(func(kind: String): warnings.append(kind))
	director._boss_index = 2
	director._first_drop = false
	director._reset_event_clock()
	check(director._boss_wait >= 100 and director._boss_wait <= 140, "事件间隔范围")
	director._tick_boss(director._boss_wait - 4.99)
	director._tick_boss(1.0)
	check(warnings == ["双打"] and director.get_active_tank() == null, "双打只提前预警一次")
	director._tick_boss(4.0)
	var tank := director.get_active_tank()
	var heli := director.get_active_helicopter()
	check(tank != null and heli != null and tank.max_hp == roundi(16.0 * 3.4 * 30.0) and heli.max_hp == 900, "十六级双打血量")
	for i in range(3):
		director._spawn_tank(true)
		director._spawn_helicopter(true)
	for group in ["tanks", "helicopters"]:
		var regular := get_tree().get_nodes_in_group(group).filter(func(unit): return unit.get_meta("reinforcement", false))
		var expected := 650 if group == "tanks" else 450
		check(regular.size() == 2 and regular.all(func(unit): return unit.max_hp == expected), "常规增援半血与上限 " + group)
	check(director._tank_spawn_count == 1 and director._heli_spawn_count == 1, "增援不累计Boss次数")
	Investigation.choice_xp = 0
	Investigation.choice_xp_cost = Tuning.CHOICE_FIRST_XP
	Investigation._earned_xp = Investigation._total_choice_xp()
	RunState.total_kills += 100
	RunState.items_broken += 101
	Investigation._update_choice_xp()
	check(Investigation.choice_xp == 1 and Investigation.choice_xp_cost == 375, "击杀和破坏经验溢出与递增")


func _check_troops1_runtime(w: Node, player: Player, director: PoliceDirector) -> void:
	# 警察兵种第一批（6 种）单测：解锁等级、在场上限、摩托冲锋次数与可骑乘、拦路警车掩体减伤与翻滚、
	# 破门锤卡墙背后×2、狙击手楼塌摔落变特警、医疗兵倒地救援 3 秒与担架受击、拆弹专家成功/被打引爆
	var prev_lv: int = Investigation.wanted_level

	# 1. 解锁等级与在场上限校验
	check(
		Tuning.TROOP_MOTO_UNLOCK_LV == 4
		and Tuning.TROOP_BOMBTECH_UNLOCK_LV == 5
		and Tuning.TROOP_ROADBLOCK_UNLOCK_LV == 6
		and Tuning.TROOP_RAM_UNLOCK_LV == 7
		and Tuning.TROOP_MEDIC_UNLOCK_LV == 8
		and Tuning.TROOP_SNIPER_UNLOCK_LV == 9,
		"troops1_unlock_levels"
	)
	var low_tiers: Array[int] = director._pick_squad_tiers(24, 3)
	var has_new_at_lv3: bool = false
	for t: int in low_tiers:
		if t >= PoliceTiers.Tier.MOTO:
			has_new_at_lv3 = true
			break
	check(not has_new_at_lv3, "troops1_locked_before_lv4")

	Investigation.wanted_level = 10
	var cap_cops: Array[Police] = []
	for _i in range(Tuning.TROOP_MOTO_MAX_COUNT):
		cap_cops.append(director._spawn_unit(PoliceTiers.Tier.MOTO, player.global_position + Vector3(18.0 + float(_i), 0.0, 0.0), true))
	for _i in range(Tuning.TROOP_BOMBTECH_MAX_COUNT):
		cap_cops.append(director._spawn_unit(PoliceTiers.Tier.BOMBTECH, player.global_position + Vector3(14.0 + float(_i), 0.0, 2.0), true))
	for _i in range(Tuning.TROOP_RAM_MAX_COUNT):
		cap_cops.append(director._spawn_unit(PoliceTiers.Tier.RAM, player.global_position + Vector3(12.0 + float(_i), 0.0, -2.0), true))
	var capped_pick: Array[int] = director._pick_squad_tiers(30, 10)
	var overflow_new: bool = false
	for t: int in capped_pick:
		if t in [PoliceTiers.Tier.MOTO, PoliceTiers.Tier.BOMBTECH, PoliceTiers.Tier.RAM]:
			overflow_new = true
			break
	check(not overflow_new, "troops1_ground_tier_caps_enforced")
	for c: Police in cap_cops:
		if is_instance_valid(c):
			c.queue_free()
	await get_tree().process_frame

	# 2. 摩托警：冲锋 3 次后下车变巡警并留下可骑摩托；翻车人车分离；玩家可骑 MOTO 且参数正确
	var moto_cop: Police = director._spawn_unit(PoliceTiers.Tier.MOTO, player.global_position + Vector3(3.0, 0.0, 0.0), true)
	check(moto_cop != null and is_instance_valid(moto_cop.troop_behavior) and moto_cop.troop_behavior.moto_riding, "troops1_moto_spawns_riding")
	moto_cop.troop_behavior._moto_charge_dir = Vector3(1.0, 0.0, 0.0)
	moto_cop.troop_behavior.moto_charges_used = Tuning.TROOP_MOTO_MAX_CHARGES - 1
	moto_cop.troop_behavior.moto_phase = 2
	moto_cop.troop_behavior._moto_charge_dist = Tuning.TROOP_MOTO_CHARGE_DIST + 10.0
	moto_cop.troop_behavior.tick_behavior(0.05)
	check(moto_cop.tier == PoliceTiers.Tier.PATROL and not moto_cop.troop_behavior.moto_riding, "troops1_moto_dismounts_after_3_charges")
	moto_cop.queue_free()

	var moto_crash_cop: Police = director._spawn_unit(PoliceTiers.Tier.MOTO, player.global_position + Vector3(12.0, 0.0, 0.0), true)
	var dropped_moto: Breakable = moto_crash_cop.troop_behavior.crash_moto_now(Vector3(-1.0, 0.0, 0.0))
	check(dropped_moto != null and dropped_moto.mat_type == BreakableMaterials.Type.MOTO and dropped_moto.is_drivable_car() and moto_crash_cop.is_stunned(), "troops1_moto_crash_drops_rideable_moto_and_stuns")
	var vctrl: PlayerVehicle = player.get_vehicle_controller()
	var entered_moto: bool = vctrl.enter_car(dropped_moto)
	check(entered_moto and vctrl.is_riding_moto() and vctrl.get_vehicle_type() == PlayerVehicle.VehicleType.MOTO, "troops1_player_rides_moto_vehicle_type")
	check(Tuning.TROOP_MOTO_MAX_SPEED > Tuning.DRIVE_MAX_SPEED and Tuning.TROOP_MOTO_VEHICLE_HP < Tuning.CAR_MAX_HP and is_equal_approx(Tuning.TROOP_MOTO_RAM_DMG_RATIO, 0.60), "troops1_moto_vehicle_stats")
	vctrl.force_exit_on_run_end()
	if is_instance_valid(dropped_moto):
		dropped_moto.queue_free()
	if is_instance_valid(moto_crash_cop):
		moto_crash_cop.queue_free()

	# 3. 拦路警车：上限 2 辆、车后远程伤害减半、翻滚飞出 4~6m 并压倒警察
	var rb1: RoadblockCar = director.spawn_roadblock_car(false, player.global_position + Vector3(15.0, 0.0, 0.0), Vector3(1.0, 0.0, 0.0))
	var rb2: RoadblockCar = director.spawn_roadblock_car(false, player.global_position + Vector3(-15.0, 0.0, 0.0), Vector3(-1.0, 0.0, 0.0))
	if rb1 != null:
		rb1.mark_arrived()
		rb1.car.set(&"_police_drive_active", false)
	if rb2 != null:
		rb2.mark_arrived()
		rb2.car.set(&"_police_drive_active", false)
	var rb3: RoadblockCar = director.spawn_roadblock_car(false)
	check(rb1 != null and rb2 != null and rb3 == null, "troops1_roadblock_max_2_cap")
	var cover_cop: Police = director._spawn_unit(PoliceTiers.Tier.PATROL, rb1.get_cover_slot_pos(0, 2), true)
	var cover_tb: TroopBehaviors = cover_cop.attach_troop_behavior(w.get("_breakables_layer"), w)
	cover_tb.bind_roadblock(rb1, 0, 2)
	var ranged_mult: float = cover_tb.get_incoming_damage_mult(Vector3(1.0, 0.0, 0.0), player.global_position, true)
	check(is_equal_approx(ranged_mult, Tuning.TROOP_ROADBLOCK_COVER_RANGED_MULT), "troops1_roadblock_cover_halves_ranged_dmg")
	var pre_flip_pos: Vector3 = rb1.car.global_position
	var flip_ok: bool = rb1.trigger_flip(Vector3(1.0, 0.0, 0.0), 5.0)
	for _step in range(24):
		rb1._physics_process(0.03)
	var flip_dist: float = Vector2(rb1.car.global_position.x - pre_flip_pos.x, rb1.car.global_position.z - pre_flip_pos.z).length()
	check(flip_ok and flip_dist >= 3.8 and flip_dist <= 6.2 and (cover_cop.is_downed() or cover_cop.is_dead()), "troops1_roadblock_flip_crushes_police")
	if is_instance_valid(cover_cop):
		cover_cop.queue_free()
	if rb1 != null and is_instance_valid(rb1.car):
		rb1.car.queue_free()
	if rb2 != null and is_instance_valid(rb2.car):
		rb2.car.queue_free()

	# 4. 破门锤特警：卡墙晕 3 秒，背后受伤 ×2
	var ram_cop: Police = director._spawn_unit(PoliceTiers.Tier.RAM, player.global_position + Vector3(6.0, 0.0, 0.0), true)
	ram_cop._set_facing_dir(Vector3(1.0, 0.0, 0.0))
	ram_cop.troop_behavior._enter_ram_stuck()
	var back_m: float = ram_cop.troop_behavior.get_incoming_damage_mult(Vector3(1.0, 0.0, 0.0), ram_cop.global_position - Vector3(2.0, 0.0, 0.0), false)
	var front_m: float = ram_cop.troop_behavior.get_incoming_damage_mult(Vector3(-1.0, 0.0, 0.0), ram_cop.global_position + Vector3(2.0, 0.0, 0.0), false)
	check(ram_cop.troop_behavior.is_ram_stuck() and is_equal_approx(back_m, 2.0) and is_equal_approx(front_m, 1.0), "troops1_ram_stuck_back_double_dmg")
	ram_cop.queue_free()

	# 5. 狙击手：上限 2 个、刷在楼顶、楼塌后摔落晕 2 秒变普通特警
	var sn1: Police = director.spawn_sniper_on_roof(false)
	var sn2: Police = director.spawn_sniper_on_roof(false)
	var sn3: Police = director.spawn_sniper_on_roof(false)
	check(sn1 != null and sn2 != null and sn3 == null, "troops1_sniper_max_2_cap")
	check(sn1.troop_behavior.sniper_on_rooftop and sn1.global_position.y >= Tuning.WALL_HEIGHT, "troops1_sniper_spawns_on_rooftop")
	sn1.on_rooftop_collapsed()
	check(sn1.troop_behavior.sniper_falling and not sn1.troop_behavior.sniper_on_rooftop, "troops1_sniper_falls_when_building_collapses")
	sn1.velocity.y = -4.0
	sn1.global_position.y = FX.sample_ground_y(sn1.global_position, Tuning.BLOCK_ROAD_Y) + 0.05
	sn1.troop_behavior.tick_behavior(0.05)
	check(sn1.is_stunned(), "troops1_sniper_stuns_on_landing")
	sn1._stun_timer = 0.0
	sn1.state = Police.State.CHASE
	sn1.troop_behavior.tick_behavior(0.05)
	check(sn1.tier == PoliceTiers.Tier.SWAT, "troops1_sniper_converts_to_swat_after_fall_stun")
	if is_instance_valid(sn1):
		sn1.queue_free()
	if is_instance_valid(sn2):
		sn2.queue_free()

	# 6. 医疗兵（上限 1 组）+ 警察倒地状态 + 3 秒撤退满血归队 + 打中担架摔落
	var med1: MedicStretcher = director.spawn_medic_squad(false, player.global_position + Vector3(8.0, 0.0, 0.0))
	var med2: MedicStretcher = director.spawn_medic_squad(false, player.global_position + Vector3(-8.0, 0.0, 0.0))
	check(med1 != null and med2 == null, "troops1_medic_max_1_group_cap")
	var patient: Police = director._spawn_unit(PoliceTiers.Tier.PATROL, med1.global_position + Vector3(0.5, 0.0, 0.0), true)
	patient.force_downed_roll = 0.0
	patient._apply_damage(patient.hp, Vector3.RIGHT)
	check(patient.is_downed() and not patient.is_dead(), "troops1_police_enters_downed_state")
	med1.patient = patient
	med1.squad_state = MedicStretcher.SquadState.RETREATING
	patient.set_carried_by_medic(true)
	med1.retreat_timer = Tuning.TROOP_MEDIC_RETREAT_SEC
	med1.take_stretcher_hit(Vector3.RIGHT, 1)
	check(not patient.is_carried_by_medic() and patient.is_downed(), "troops1_stretcher_hit_drops_patient")
	med1.patient = patient
	med1.squad_state = MedicStretcher.SquadState.RETREATING
	patient.set_carried_by_medic(true)
	med1.retreat_timer = 0.05
	med1._physics_process(0.1)
	check(not patient.is_downed() and patient.hp == patient.max_hp, "troops1_medic_retreat_revives_full_hp")
	if is_instance_valid(patient):
		patient.queue_free()
	if is_instance_valid(med1.medic_a):
		med1.medic_a.queue_free()
	if is_instance_valid(med1.medic_b):
		med1.medic_b.queue_free()
	if is_instance_valid(med1):
		med1.queue_free()

	# 7. 拆弹专家：拆成功变哑弹 + 拆中被打立刻引爆
	var bt: Police = director._spawn_unit(PoliceTiers.Tier.BOMBTECH, player.global_position + Vector3(6.0, 0.0, 4.0), true)
	var b1: Bomb = preload("res://bombs/bomb.gd").new() as Bomb
	w.add_child(b1)
	b1.setup_drop(bt.global_position + Vector3(0.4, 0.2, 0.0), 2.5)
	bt.troop_behavior.target_bomb = b1
	bt.troop_behavior.bombtech_phase = 2
	bt.troop_behavior.defuse_elapsed = Tuning.TROOP_BOMBTECH_DEFUSE_SEC - 0.05
	b1.set_defusing(true, bt)
	bt.troop_behavior.tick_behavior(0.1)
	check(bt.troop_behavior.bombtech_phase == 3 and b1.is_detonated(), "troops1_bombtech_defuses_as_dud")

	var b2: Bomb = preload("res://bombs/bomb.gd").new() as Bomb
	w.add_child(b2)
	b2.setup_drop(bt.global_position + Vector3(0.4, 0.2, 0.0), 4.0)
	bt.troop_behavior.target_bomb = b2
	bt.troop_behavior.bombtech_phase = 2
	bt.troop_behavior.defuse_elapsed = 0.4
	b2.set_defusing(true, bt)
	var boom_flag: Array[bool] = [false]
	bt.troop_behavior.bombtech_defuse_interrupted_boom.connect(func(_p: Police): boom_flag[0] = true)
	bt.take_player_hit(Vector3.RIGHT, player.global_position, 1.0, 5.0, 0.1, 1)
	check(boom_flag[0] and b2.is_detonated(), "troops1_bombtech_hit_while_defusing_detonates")
	if is_instance_valid(bt):
		bt.queue_free()

	Investigation.wanted_level = prev_lv


func _check_troops2_runtime(w: Node, player: Player, director: PoliceDirector) -> void:
	# 警察兵种第二批（6 种）单测：
	# 解锁等级和在场上限、便衣 3m 跳出/早发现/砸物件 8%、罚单叠加上限与双倍退款、
	# 毒雾被墙挡住不往该方向扩散、训犬员伴生狗+吹哨加速+倒地狗乱跑 5s、
	# 无人机弹反连锁引爆、湿地降低转向响应到 30% 与水柱浇灭火 & 砸烂水枪车下巡警
	var prev_lv: int = Investigation.wanted_level
	var prev_cash: int = RunState.cash_on_hand

	# 1. 解锁等级与 Lv.3 锁定校验
	check(
		Tuning.TROOP_TICKET_UNLOCK_LV == 4
		and Tuning.TROOP_PLAIN_UNLOCK_LV == 5
		and Tuning.TROOP_HANDLER_UNLOCK_LV == 6
		and Tuning.TROOP_GAS_UNLOCK_LV == 7
		and Tuning.TROOP_DRONE_UNLOCK_LV == 8
		and Tuning.TROOP_WATER_UNLOCK_LV == 10,
		"troops2_unlock_levels"
	)
	var low_tiers2: Array[int] = director._pick_squad_tiers(30, 3)
	var has_t2_at_lv3: bool = false
	for t: int in low_tiers2:
		if t >= PoliceTiers.Tier.PLAIN:
			has_t2_at_lv3 = true
			break
	check(not has_t2_at_lv3, "troops2_locked_before_lv4")

	# 2. 在场上限校验（便衣 3 / 罚单员 2 / 催泪弹兵 2 / 训犬员 1 / 无人机群 1 / 水枪车 1）
	Investigation.wanted_level = 12
	var cap_cops2: Array[Police] = []
	for _i in range(Tuning.TROOP_PLAIN_MAX_COUNT):
		cap_cops2.append(director._spawn_unit(PoliceTiers.Tier.PLAIN, player.global_position + Vector3(16.0 + float(_i), 0.0, 0.0), true))
	for _i in range(Tuning.TROOP_TICKET_MAX_COUNT):
		cap_cops2.append(director._spawn_unit(PoliceTiers.Tier.TICKET, player.global_position + Vector3(14.0 + float(_i), 0.0, 2.0), true))
	for _i in range(Tuning.TROOP_GAS_MAX_COUNT):
		cap_cops2.append(director._spawn_unit(PoliceTiers.Tier.GAS, player.global_position + Vector3(12.0 + float(_i), 0.0, -2.0), true))
	var cap_handler: Police = director._spawn_unit(PoliceTiers.Tier.HANDLER, player.global_position + Vector3(18.0, 0.0, 4.0), true)
	cap_cops2.append(cap_handler)
	var capped_pick2: Array[int] = director._pick_squad_tiers(36, 12)
	var overflow_t2: bool = false
	for t: int in capped_pick2:
		if t in [PoliceTiers.Tier.PLAIN, PoliceTiers.Tier.TICKET, PoliceTiers.Tier.GAS, PoliceTiers.Tier.HANDLER]:
			overflow_t2 = true
			break
	check(not overflow_t2, "troops2_ground_tier_caps_enforced")
	# 便衣在场满 3 个时砸物件不会再突破上限刷第 4 个
	var extra_prop_plain: Police = director.try_spawn_plain_from_prop(player.global_position + Vector3(5.0, 0.0, 0.0), true)
	check(extra_prop_plain == null, "troops2_plain_prop_spawn_respects_cap")

	var sw1: Array[SuicideDrone] = director.spawn_drone_swarm(false, player.global_position + Vector3(20.0, 0.0, 0.0), 5)
	var sw2: Array[SuicideDrone] = director.spawn_drone_swarm(false, player.global_position + Vector3(-20.0, 0.0, 0.0), 5)
	check(sw1.size() == 5 and sw2.is_empty(), "troops2_drone_swarm_max_1_cap")
	for d_c: SuicideDrone in sw1:
		if is_instance_valid(d_c):
			d_c.queue_free()

	var wt1: WaterCannonTruck = director.spawn_water_cannon_truck(false, player.global_position + Vector3(18.0, 0.0, -4.0))
	var wt2: WaterCannonTruck = director.spawn_water_cannon_truck(false, player.global_position + Vector3(-18.0, 0.0, -4.0))
	check(wt1 != null and wt2 == null, "troops2_water_truck_max_1_cap")
	if is_instance_valid(wt1):
		wt1.queue_free()

	for c: Police in cap_cops2:
		if is_instance_valid(c):
			c.queue_free()
	# 清理伴生警犬
	for p_n: Node in get_tree().get_nodes_in_group(&"police").duplicate():
		if is_instance_valid(p_n) and p_n is Police and (p_n as Police).tier == PoliceTiers.Tier.DOG:
			p_n.queue_free()
	await get_tree().process_frame

	# 3. 伪装便衣：大于 3m 保持伪装，走进 3m 内弹开跳出偷袭；伪装中被打提前跳出
	var plain1: Police = director._spawn_unit(PoliceTiers.Tier.PLAIN, player.global_position + Vector3(5.5, 0.0, 0.0), true)
	check(plain1 != null and plain1.troop_behavior.plain_disguised and not plain1._char_sprite.visible, "troops2_plain_starts_disguised")
	plain1.troop_behavior.tick_behavior(0.05)
	check(plain1.troop_behavior.plain_disguised, "troops2_plain_stays_disguised_beyond_3m")
	plain1.global_position = player.global_position + Vector3(2.2, 0.0, 0.0)
	plain1.troop_behavior.tick_behavior(0.05)
	check(not plain1.troop_behavior.plain_disguised and plain1.troop_behavior.plain_phase == 1 and plain1._char_sprite.visible, "troops2_plain_reveals_within_3m")
	plain1.queue_free()

	var plain2: Police = director._spawn_unit(PoliceTiers.Tier.PLAIN, player.global_position + Vector3(6.0, 0.0, 0.0), true)
	plain2.take_player_hit(Vector3.RIGHT, player.global_position, 1.0, 5.0, 0.1, 1)
	check(not plain2.troop_behavior.plain_disguised and plain2.troop_behavior.plain_phase == 2, "troops2_plain_reveals_early_when_hit")
	plain2.queue_free()

	# 4. 罚单员：骑小电驴、最多叠 3 张罚单、每秒扣损失分、打倒双倍退款、被砸下车变巡警
	player.clear_traffic_tickets()
	RunState.cash_on_hand = 20000
	var tk: Police = director._spawn_unit(PoliceTiers.Tier.TICKET, player.global_position + Vector3(4.0, 0.0, 0.0), true)
	check(tk != null and tk.troop_behavior.ticket_riding, "troops2_ticket_spawns_riding_scooter")
	var issuer_id: int = tk.troop_behavior.ticket_issuer_id
	for _k in range(5):
		player.add_traffic_ticket(issuer_id)
	var sum_cap: Dictionary = player.get_traffic_ticket_summary()
	check(int(sum_cap["count"]) == Tuning.TROOP_TICKET_MAX_STACKS, "troops2_ticket_max_3_stacks")
	var spent: int = player.tick_traffic_tickets_step(1.05)
	var cash_after_fine: int = RunState.cash_on_hand
	check(spent > 0 and cash_after_fine == 20000 - spent, "troops2_ticket_deducts_loss_score")
	# 打一下电驴下车变巡警，再打倒触发双倍退款
	tk.take_player_hit(Vector3.RIGHT, player.global_position, 1.0, 4.0, 0.1, 1)
	check(not tk.troop_behavior.ticket_riding and tk.tier == PoliceTiers.Tier.PATROL, "troops2_ticket_dismounts_to_patrol_on_hit")
	tk.force_downed_roll = 1.0
	tk._apply_damage(tk.hp + 10, Vector3.RIGHT)
	var sum_after: Dictionary = player.get_traffic_ticket_summary()
	check(int(sum_after["count"]) == 0 and RunState.cash_on_hand == cash_after_fine + spent * 2, "troops2_ticket_kill_refunds_double")
	if is_instance_valid(tk):
		tk.queue_free()

	# 5. 催泪弹兵与毒雾：被墙体挡住时不往该方向扩散（墙前命中、墙后不命中）
	var test_wall := StaticBody3D.new()
	test_wall.name = "Troops2TestWall"
	test_wall.collision_layer = 1
	test_wall.collision_mask = 0
	var w_col := CollisionShape3D.new()
	var w_box := BoxShape3D.new()
	w_box.size = Vector3(0.4, 3.0, 8.0)
	w_col.shape = w_box
	w_col.position = Vector3(0.0, 1.5, 0.0)
	test_wall.add_child(w_col)
	# 找一块周围 5 米内没有墙的空地再测（玩家当前位置可能紧挨着地图里的真墙，会让测试偶发失败）
	var base_g: Vector3 = player.global_position
	var sp_state: PhysicsDirectSpaceState3D = w.get_world_3d().direct_space_state
	var found_open: bool = false
	for gx: int in range(-6, 7):
		for gz: int in range(-6, 7):
			var cand: Vector3 = Vector3(player.global_position.x + gx * 6.0, player.global_position.y, player.global_position.z + gz * 6.0)
			var clear: bool = true
			for k: int in range(16):
				var a: float = TAU * float(k) / 16.0
				var o: Vector3 = cand + Vector3(0.0, 0.85, 0.0)
				var rq := PhysicsRayQueryParameters3D.create(o, o + Vector3(cos(a), 0.0, sin(a)) * 5.0, 1)
				var rh: Dictionary = sp_state.intersect_ray(rq)
				if not rh.is_empty() and (rh["collider"] as Node).name != "WorldGroundPhysics":
					clear = false
					break
			if clear:
				base_g = cand
				found_open = true
				break
		if found_open:
			break
	w.add_child(test_wall)
	test_wall.global_position = Vector3(base_g.x + 1.0, base_g.y, base_g.z)
	await get_tree().physics_frame
	await get_tree().physics_frame

	var gas_cop: Police = director._spawn_unit(PoliceTiers.Tier.GAS, base_g + Vector3(-12.0, 0.0, 0.0), true)
	var cloud: TearGasCloud = gas_cop.troop_behavior.throw_tear_gas_at(base_g)
	cloud.force_deploy_now()
	# +X 方向（索引 0，角度 0）在 x=+1.0m 处有墙，应该被截断；-X 方向（索引 4，角度 PI）无遮挡应接近满半径
	var r_east: float = cloud.get_sector_radius(0)
	var r_west: float = cloud.get_sector_radius(4)
	var in_front: bool = cloud.contains_point(base_g + Vector3(-2.0, 0.0, 0.0))
	var behind_wall: bool = cloud.contains_point(base_g + Vector3(2.2, 0.0, 0.0))
	check(r_east < 1.2 and r_west >= Tuning.TROOP_GAS_RADIUS - 0.1 and in_front and not behind_wall, "troops2_gas_blocked_by_wall")
	cloud.queue_free()
	gas_cop.queue_free()
	test_wall.queue_free()
	await get_tree().physics_frame

	# 6. 训犬员：出场带 2 只警犬、吹哨使警犬与肌肉狗加速 30%、打倒后狗进入乱跑 5s 状态
	var pre_dogs: int = int(director.get_tier_counts()["dog"])
	var hdl: Police = director._spawn_unit(PoliceTiers.Tier.HANDLER, player.global_position + Vector3(7.0, 0.0, 0.0), true)
	var post_dogs: int = int(director.get_tier_counts()["dog"])
	check(hdl != null and post_dogs >= pre_dogs + Tuning.TROOP_HANDLER_ESCORT_DOGS, "troops2_handler_spawns_2_escort_dogs")
	var sample_dog: Police = null
	for p_n: Node in get_tree().get_nodes_in_group(&"police"):
		if is_instance_valid(p_n) and p_n is Police and (p_n as Police).tier == PoliceTiers.Tier.DOG and not (p_n as Police).is_dead() and not (p_n as Police).is_downed() and not (p_n as Police).is_dog_confused() and (p_n as Police).elite_trait != "冲锋":
			sample_dog = p_n as Police
			break
	var base_dog_spd: float = sample_dog.get_current_speed()
	var buffed_cnt: int = hdl.troop_behavior.trigger_handler_whistle()
	var buffed_dog_spd: float = sample_dog.get_current_speed()
	print("[Dog] 哨声影响 ", buffed_cnt, " 只，速度 ", base_dog_spd, " → ", buffed_dog_spd, "，词条 ", sample_dog.elite_trait)
	check(buffed_cnt >= 2 and sample_dog.is_dog_whistle_buffed() and buffed_dog_spd > base_dog_spd * 1.25, "troops2_handler_whistle_boosts_dogs")
	hdl.force_downed_roll = 1.0
	hdl._apply_damage(hdl.hp + 10, Vector3.RIGHT)
	check(sample_dog.is_dog_confused(), "troops2_handler_defeated_confuses_dogs")
	for p_n: Node in get_tree().get_nodes_in_group(&"police").duplicate():
		if is_instance_valid(p_n) and p_n is Police and ((p_n as Police).tier == PoliceTiers.Tier.DOG or p_n == hdl):
			p_n.queue_free()

	# 7. 自爆无人机群：弹反后飞回撞警察并连锁引爆附近 3m 内其他无人机
	var target_cop: Police = director._spawn_unit(PoliceTiers.Tier.PATROL, player.global_position + Vector3(4.5, 0.0, 0.0), true)
	var cop_hp_before: int = target_cop.hp
	var dr_arr: Array[SuicideDrone] = director.spawn_drone_swarm(true, player.global_position + Vector3(2.2, 0.0, 0.0), 3)
	dr_arr[0].global_position = Vector3(player.global_position.x + 1.4, player.global_position.y + 1.2, player.global_position.z)
	dr_arr[1].global_position = Vector3(player.global_position.x + 4.8, player.global_position.y + 1.8, player.global_position.z + 0.6)
	dr_arr[2].global_position = Vector3(player.global_position.x + 5.6, player.global_position.y + 1.8, player.global_position.z - 0.5)
	var parried_ok: bool = dr_arr[0].parry(Vector3(1.0, 0.0, 0.0), player)
	for _s in range(18):
		if is_instance_valid(dr_arr[0]) and not dr_arr[0].is_dead():
			dr_arr[0]._physics_process(0.03)
	check(
		parried_ok
		and dr_arr[0].is_dead()
		and dr_arr[1].is_dead()
		and dr_arr[2].is_dead()
		and (target_cop.hp < cop_hp_before or target_cop.is_dead() or target_cop.is_downed()),
		"troops2_drone_parry_chain_and_hits_police"
	)
	if is_instance_valid(target_cop):
		target_cop.queue_free()

	# 8. 高压水枪车：湿地将转向/停止响应降到 30%，水柱能浇灭着火家具与燃烧瓶火池，砸烂掉损失分并下巡警
	var truck: WaterCannonTruck = director.spawn_water_cannon_truck(true, player.global_position + Vector3(11.0, 0.0, 0.0))
	var wet_p: WaterCannonTruck.WetFloorPatch = truck.spawn_wet_floor_patch(player.global_position)
	player._on_wet_floor = WaterCannonTruck.WetFloorPatch.is_point_wet(player.global_position)
	check(player.is_on_wet_floor() and is_equal_approx(player.get_wet_floor_response_mult(), Tuning.TROOP_WATER_WET_RESPONSE_MULT), "troops2_wet_floor_reduces_turn_response")

	# 放一个着火家具 + 一个燃烧瓶火池在水柱路径上，验证浇灭
	var burn_prop: Breakable = preload("res://breakables/breakable.gd").new() as Breakable
	burn_prop.name = "Troops2BurnTestProp"
	burn_prop.position = player.global_position + Vector3(5.0, 0.5, 0.0)
	burn_prop.init_material(BreakableMaterials.Type.WOOD)
	w.add_child(burn_prop)
	burn_prop.ignite_fire(6.0, 1, 2.0, false)
	var mol: MolotovHazard = preload("res://police/molotov_hazard.gd").new() as MolotovHazard
	mol.name = "Troops2MolotovTest"
	w.add_child(mol)
	mol.setup(player.global_position + Vector3(6.5, 1.5, 0.0), player.global_position + Vector3(6.5, 0.0, 0.0), player, 1.0)
	var ext_n: int = truck.extinguish_fires_along_beam(truck.global_position, Vector3(-1.0, 0.0, 0.0), Tuning.TROOP_WATER_RANGE)
	check(ext_n >= 2 and not burn_prop.is_on_fire(), "troops2_water_cannon_extinguishes_fire")
	if is_instance_valid(burn_prop):
		burn_prop.queue_free()
	if is_instance_valid(mol):
		mol.queue_free()
	if is_instance_valid(wet_p):
		wet_p.queue_free()
	player._on_wet_floor = false

	# 砸烂高压水枪车：掉损失分且司机下车变巡警
	var pre_patrols: int = int(director.get_tier_counts()["patrol"])
	var cash_pre_wt: int = RunState.cash_on_hand
	truck.take_player_damage(truck.max_hp + 5, truck.global_position, "test")
	var post_patrols: int = int(director.get_tier_counts()["patrol"])
	check(truck.is_destroyed() and RunState.cash_on_hand > cash_pre_wt and post_patrols >= pre_patrols + 1, "troops2_water_truck_destroyed_drops_loss_and_patrol")

	# 清理残留并恢复初始状态
	player.clear_traffic_tickets()
	RunState.cash_on_hand = prev_cash
	Investigation.wanted_level = prev_lv


func _check_skills_and_hero_lines(w: Node, player: Player) -> void:
	var b: BuildState = RunState.build
	var runner: SkillRunner = player.get_skill_runner()
	var hero: HeroLines = player.get_hero_lines()
	var prev_lv: int = Investigation.wanted_level
	var prev_ended: bool = RunState.run_ended
	var prev_inv_paused: bool = bool(Investigation.get("_paused"))
	Investigation.set_paused(true)
	# 清理前面单测残留的警察，并把测试原点放到中央十字路口空地，避免干扰招式索敌和穿墙判定
	for stray_p: Node in get_tree().get_nodes_in_group(&"police").duplicate():
		if is_instance_valid(stray_p):
			stray_p.free()
	var origin := Vector3(0.0, Tuning.BLOCK_ROAD_Y, 0.0)
	player.global_position = origin
	var bounds := Rect2(-50, -50, 100, 100)
	b.reset_for_run()
	player.set_meta("nailong_damage", 1.0)
	player.input_locked = false
	player.set("_is_caught", false)
	RunState.run_ended = false

	# 1. 三选一招式池解锁等级（Lv.1 不出、Lv.2 起出且每次最多 1 个）与槽满替换流程
	Investigation.wanted_level = 1
	var lv1_had_skill: bool = false
	for _i in range(20):
		var opts1: Array[Dictionary] = b._generate_choice_options(false)
		for o: Dictionary in opts1:
			if String(o.get("choice_type", "")) == "skill":
				lv1_had_skill = true
				break
	check(not lv1_had_skill, "skills_locked_at_wanted_lv1")

	Investigation.wanted_level = 4
	var lv4_seen_skill: bool = false
	var lv4_max_per_offer: int = 0
	for _i in range(40):
		var opts4: Array[Dictionary] = b._generate_choice_options(false)
		var cnt_s: int = 0
		for o: Dictionary in opts4:
			if String(o.get("choice_type", "")) == "skill":
				cnt_s += 1
		if cnt_s > 0:
			lv4_seen_skill = true
		lv4_max_per_offer = maxi(lv4_max_per_offer, cnt_s)
	check(lv4_seen_skill and lv4_max_per_offer <= 1, "skills_offer_from_lv2_and_at_most_one")

	# 槽满后选到招式走替换流程（替换槽 0、替换槽 1、放弃保留原招式）
	b.equip_skill("palm")
	b.equip_skill("kick")
	check(b.are_skill_slots_full() and b.get_skill_in_slot(0) == "palm" and b.get_skill_in_slot(1) == "kick", "skills_two_slots_filled")
	var replace_events: Array[String] = []
	var rep_cb := func(new_sid: String, _slots: Array) -> void: replace_events.append(new_sid)
	b.skill_replace_requested.connect(rep_cb)
	b._current_choice_options = [SkillDefs.build_choice_option("roar", true)]
	b._choice_open = true
	b.choose_item_by_index(0)
	check(b.has_pending_skill_replace() and replace_events == ["roar"], "skills_full_triggers_replace_request")
	var kept: bool = b.resolve_skill_replace(-1)
	check(not kept and b.get_skill_in_slot(0) == "palm" and b.get_skill_in_slot(1) == "kick", "skills_replace_abandon_keeps_slots")
	b._current_choice_options = [SkillDefs.build_choice_option("roar", true)]
	b._choice_open = true
	b.choose_item_by_index(0)
	var rep_ok: bool = b.resolve_skill_replace(1)
	check(rep_ok and b.get_skill_in_slot(0) == "palm" and b.get_skill_in_slot(1) == "roar", "skills_replace_slot_1_applies")
	b.skill_replace_requested.disconnect(rep_cb)

	# 2. 禁用条件（开车/被抓/三选一或替换界面打开/暂停/本局结束）不能放也不能进冷却
	runner.reset_cooldowns()
	b._choice_open = true
	check(not runner.try_cast_slot(0) and runner.get_cooldown_remaining(0) == 0.0, "skills_blocked_when_choice_open_no_cd")
	b._choice_open = false
	RunState.run_ended = true
	check(not runner.try_cast_slot(0) and runner.get_cooldown_remaining(0) == 0.0, "skills_blocked_when_run_ended_no_cd")
	RunState.run_ended = false
	player.set("_is_caught", true)
	check(not runner.try_cast_slot(0) and runner.get_cooldown_remaining(0) == 0.0, "skills_blocked_when_caught_no_cd")
	player.set("_is_caught", false)
	get_tree().paused = true
	check(not runner.try_cast_slot(0) and runner.get_cooldown_remaining(0) == 0.0, "skills_blocked_when_paused_no_cd")
	get_tree().paused = false
	var drive_car := Breakable.new()
	drive_car.position = origin + Vector3(1.5, 0.6, 0.0)
	drive_car.init_material(BreakableMaterials.Type.CAR)
	w.add_child(drive_car)
	player.get_vehicle_controller().enter_car(drive_car)
	check(player.is_driving() and not runner.try_cast_slot(0) and runner.get_cooldown_remaining(0) == 0.0, "skills_blocked_when_driving_no_cd")
	player.get_vehicle_controller().force_exit_on_run_end()
	drive_car.queue_free()

	# 3. 冷却计时与就绪信号
	var ready_slots: Array[int] = []
	var rdy_cb := func(slot_i: int, _sid: String) -> void: ready_slots.append(slot_i)
	runner.skill_ready.connect(rdy_cb)
	runner._cooldown_max[0] = 10.0
	runner._cooldowns[0] = 10.0
	runner.tick_cooldowns(4.0)
	check(is_equal_approx(runner.get_cooldown_remaining(0), 6.0) and ready_slots.is_empty(), "skills_cooldown_ticks_down")
	runner.tick_cooldowns(6.5)
	check(runner.get_cooldown_remaining(0) == 0.0 and ready_slots == [0], "skills_cooldown_emits_ready")
	runner.skill_ready.disconnect(rdy_cb)

	# 4. 招式 1：从天而降的掌法（范围伤害 + 3 层裂痕 + 压碎家具）
	b.skill_slots = ["palm", "kick"]
	b.skills_changed.emit()
	runner.reset_cooldowns()
	var t_palm := ArmoredTank.new()
	w.add_child(t_palm)
	t_palm.setup(player, bounds, origin + Vector3(0.0, 0.0, -4.0), 0.0, 1.0)
	t_palm.set_physics_process(false)
	var p_palm := Police.new()
	p_palm.setup(PoliceTiers.Tier.PATROL, player, [], 1.0, 1.0)
	w.add_child(p_palm)
	p_palm.global_position = origin + Vector3(1.0, 0.0, -4.0)
	p_palm.max_hp = 120
	p_palm.hp = 120
	p_palm.set_physics_process(false)
	var hp_t_pre: int = t_palm.hp
	player.set("_aim_world_pos", origin + Vector3(0.0, 0.0, -4.0))
	player.set("_aim_dir", Vector3(0.0, 0.0, -1.0))
	check(runner.try_cast_slot(0), "skill1_palm_casts")
	for _s in range(60):
		if not runner.is_skill_active():
			break
		runner.step_active_for_test(0.03, 0.03)
	check(t_palm.hp < hp_t_pre and t_palm.cracks.stacks == 3 and p_palm.hp < 120, "skill1_palm_aoe_damage_and_3_cracks")
	t_palm.queue_free()
	p_palm.queue_free()

	# 5. 招式 2：佛山无影脚（持续伤害 + 末脚踢飞）
	runner.reset_cooldowns()
	var p_kick := Police.new()
	p_kick.setup(PoliceTiers.Tier.PATROL, player, [], 1.0, 1.0)
	w.add_child(p_kick)
	p_kick.global_position = origin + Vector3(1.8, 0.0, 0.0)
	p_kick.max_hp = 200
	p_kick.hp = 200
	p_kick.set_physics_process(false)
	check(runner.try_cast_slot(1), "skill2_kick_casts")
	for _s in range(80):
		if not runner.is_skill_active():
			break
		runner.step_active_for_test(0.03, 0.03)
	check(p_kick.hp < 150 and runner.get_last_skill_stats().get("hit", 0) >= 2, "skill2_kick_multi_hit_damage")
	p_kick.queue_free()

	# 6. 招式 3：啊打打打打（瞬移 + 1s 延迟巨额爆发 + 无人对空气打）
	b.skill_slots = ["atata", "roar"]
	b.skills_changed.emit()
	runner.reset_cooldowns()
	var p_ata := Police.new()
	p_ata.setup(PoliceTiers.Tier.SWAT, player, [], 1.0, 1.0)
	w.add_child(p_ata)
	p_ata.global_position = origin + Vector3(2.2, 0.0, 0.0)
	p_ata.max_hp = 200
	p_ata.hp = 200
	p_ata.force_downed_roll = 1.0
	p_ata.set_physics_process(false)
	check(runner.try_cast_slot(0), "skill3_atata_casts")
	for _s in range(95):
		if not runner.is_skill_active():
			break
		runner.step_active_for_test(0.03, 0.03)
	check(p_ata.hp <= 115, "skill3_atata_delayed_burst_damage")
	p_ata.queue_free()
	player.global_position = origin

	# 7. 招式 4：龙吼·滚（前方扇形命中、背后不命中）
	runner.reset_cooldowns()
	var p_front := Police.new()
	p_front.setup(PoliceTiers.Tier.PATROL, player, [], 1.0, 1.0)
	w.add_child(p_front)
	p_front.global_position = origin + Vector3(5.0, 0.0, 0.0)
	p_front.max_hp = 80
	p_front.hp = 80
	p_front.set_physics_process(false)
	var p_back := Police.new()
	p_back.setup(PoliceTiers.Tier.PATROL, player, [], 1.0, 1.0)
	w.add_child(p_back)
	p_back.global_position = origin + Vector3(-5.0, 0.0, 0.0)
	p_back.max_hp = 80
	p_back.hp = 80
	p_back.set_physics_process(false)
	player.set("_aim_dir", Vector3(1.0, 0.0, 0.0))
	check(runner.try_cast_slot(1), "skill4_roar_casts")
	for _s in range(25):
		if not runner.is_skill_active():
			break
		runner.step_active_for_test(0.03, 0.03)
	check(p_front.hp < 80 and p_back.hp == 80, "skill4_roar_cone_front_only")
	p_front.queue_free()
	p_back.queue_free()

	# 8. 招式 5：砸地（5m 伤害击晕 + 3 层裂痕）
	b.skill_slots = ["slam", "falcon"]
	b.skills_changed.emit()
	runner.reset_cooldowns()
	var p_slam := Police.new()
	p_slam.setup(PoliceTiers.Tier.RIOT, player, [], 1.0, 1.0)
	w.add_child(p_slam)
	p_slam.global_position = origin + Vector3(2.5, 0.0, 0.0)
	p_slam.max_hp = 80
	p_slam.hp = 80
	p_slam.set_physics_process(false)
	check(runner.try_cast_slot(0), "skill5_slam_casts")
	for _s in range(35):
		if not runner.is_skill_active():
			break
		runner.step_active_for_test(0.03, 0.03)
	check(p_slam.hp < 80 and p_slam.cracks.stacks == 3 and p_slam.is_stunned(), "skill5_slam_damage_stun_and_3_cracks")
	p_slam.queue_free()

	# 9. 招式 6：隼拳（穿最多 3 堵墙，第 4 堵墙不被打穿 + 撞伤沿途警察）
	runner.reset_cooldowns()
	player.global_position = origin
	var p_fal_1 := Police.new()
	p_fal_1.setup(PoliceTiers.Tier.PATROL, player, [], 1.0, 1.0)
	w.add_child(p_fal_1)
	p_fal_1.global_position = origin + Vector3(2.2, 0.0, 0.0)
	p_fal_1.max_hp = 120
	p_fal_1.hp = 120
	p_fal_1.set_physics_process(false)
	var p_fal_2 := Police.new()
	p_fal_2.setup(PoliceTiers.Tier.PATROL, player, [], 1.0, 1.0)
	w.add_child(p_fal_2)
	p_fal_2.global_position = origin + Vector3(8.5, 0.0, 0.0)
	p_fal_2.max_hp = 120
	p_fal_2.hp = 120
	p_fal_2.set_physics_process(false)
	var fal_walls: Array[WallPanel] = []
	for wi: int in range(4):
		var wp := WallPanel.new()
		var wmat := StandardMaterial3D.new()
		var cmat := StandardMaterial3D.new()
		wp.setup_panel({
			"wall_id": "falcon_test_w_%d" % wi,
			"mat_type": BreakableMaterials.Type.WALL_PLASTER,
			"is_horiz": false,
			"span_a": -1.0,
			"span_b": 1.0,
			"thickness": 0.4,
			"full_height": 2.4,
		}, wmat, cmat)
		w.add_child(wp)
		wp.global_position = origin + Vector3(4.5 + float(wi) * 2.2, 0.0, 0.0)
		fal_walls.append(wp)
	player.set("_aim_dir", Vector3(1.0, 0.0, 0.0))
	check(runner.try_cast_slot(1), "skill6_falcon_casts")
	for _s in range(85):
		if not runner.is_skill_active():
			break
		runner.step_active_for_test(0.03, 0.03)
	var broken_w_cnt: int = 0
	for wp: WallPanel in fal_walls:
		if not is_instance_valid(wp) or wp.is_broken():
			broken_w_cnt += 1
		elif is_instance_valid(wp):
			wp.queue_free()
	check(broken_w_cnt == 3 and p_fal_1.hp < 120 and p_fal_2.hp < 120, "skill6_falcon_breaks_max_3_walls_and_hits_path")
	p_fal_1.queue_free()
	p_fal_2.queue_free()

	# 10. 招式 7：收刀·次元斩（Boss 只吃 30%、瞬间破甲、节点上限 <= 120、中断必恢复 time_scale == 1.0）
	b.skill_slots = ["dimension_slash", "dunk"]
	b.skills_changed.emit()
	runner.reset_cooldowns()
	var t_slash := ArmoredTank.new()
	w.add_child(t_slash)
	t_slash.setup(player, bounds, origin + Vector3(0.0, 0.0, -4.0), 0.0, 1.0)
	t_slash.set_physics_process(false)
	var slash_tank_hp_pre: int = t_slash.hp
	var nodes_before: int = get_tree().get_node_count()
	check(runner.try_cast_slot(0), "skill7_slash_casts")
	check(is_equal_approx(Engine.time_scale, Tuning.SKILL_SLASH_TIME_SCALE), "skill7_slash_sets_slowmo_0_05")
	var peak_slash_vfx_nodes: int = 0
	for _s in range(90):
		if not runner.is_skill_active():
			break
		runner.step_active_for_test(0.001, 0.025)
		if is_equal_approx(Engine.time_scale, Tuning.SKILL_SLASH_TIME_SCALE):
			peak_slash_vfx_nodes = maxi(peak_slash_vfx_nodes, get_tree().get_node_count() - nodes_before)
	var expected_boss_dmg: int = roundi(float(Tuning.SKILL_SLASH_DAMAGE) * Tuning.SKILL_SLASH_BOSS_MULT) + roundi(float(t_slash.max_hp) * Tuning.ARMOR_TANK_FRACTURE)
	var actual_tank_dmg: int = slash_tank_hp_pre - t_slash.hp
	check(is_equal_approx(Engine.time_scale, 1.0) and t_slash.break_left > 0.0 and actual_tank_dmg == expected_boss_dmg, "skill7_slash_boss_30pct_and_instant_break")
	check(peak_slash_vfx_nodes <= 120, "skill7_slash_node_cap_under_120")
	t_slash.queue_free()

	# 次元斩中途死亡/重开/切界面均恢复 time_scale == 1.0
	runner.reset_cooldowns()
	runner.try_cast_slot(0)
	check(is_equal_approx(Engine.time_scale, Tuning.SKILL_SLASH_TIME_SCALE), "skill7_abort_enters_slowmo")
	runner._on_player_caught()
	check(is_equal_approx(Engine.time_scale, 1.0) and not runner.is_skill_active(), "skill7_death_restores_time_scale_1")
	runner.reset_cooldowns()
	runner.try_cast_slot(0)
	runner._on_choice_opened([], "test")
	check(is_equal_approx(Engine.time_scale, 1.0) and not runner.is_skill_active(), "skill7_choice_open_restores_time_scale_1")
	runner.reset_cooldowns()
	runner.try_cast_slot(0)
	runner._on_run_finished({})
	check(is_equal_approx(Engine.time_scale, 1.0) and not runner.is_skill_active(), "skill7_run_end_restores_time_scale_1")

	# 11. 招式 8：暴扣（6m 索敌 + 3s 倒地眩晕 + 3 层裂痕）
	runner.reset_cooldowns()
	player.global_position = origin
	var p_dunk := Police.new()
	p_dunk.setup(PoliceTiers.Tier.RIOT, player, [], 1.0, 1.0)
	w.add_child(p_dunk)
	p_dunk.global_position = origin + Vector3(3.0, 0.0, 0.0)
	p_dunk.max_hp = 100
	p_dunk.hp = 100
	p_dunk.set_physics_process(false)
	check(runner.try_cast_slot(1), "skill8_dunk_casts")
	for _s in range(40):
		if not runner.is_skill_active():
			break
		runner.step_active_for_test(0.03, 0.03)
	check(p_dunk.hp < 100 and p_dunk.cracks.stacks == 3 and p_dunk.is_stunned(), "skill8_dunk_hits_stuns_and_3_cracks")
	p_dunk.queue_free()
	player.global_position = origin

	# 12. 招式 9：后仰投篮（空心入网 ×2 伤害 vs 打铁弹 2 下普通伤害）
	b.skill_slots = ["fadeaway", "dunk"]
	b.skills_changed.emit()
	runner.reset_cooldowns()
	var p_swish := Police.new()
	p_swish.setup(PoliceTiers.Tier.PATROL, player, [], 1.0, 1.0)
	w.add_child(p_swish)
	p_swish.global_position = origin + Vector3(5.5, 0.0, 0.0)
	p_swish.max_hp = 120
	p_swish.hp = 120
	p_swish.set_physics_process(false)
	player.set("_aim_world_pos", origin + Vector3(5.5, 0.0, 0.0))
	player.set("_aim_dir", Vector3(1.0, 0.0, 0.0))
	check(runner.try_cast_slot(0), "skill9_fadeaway_swish_casts")
	var swish_flag: bool = false
	for _s in range(60):
		if not runner.is_skill_active():
			break
		var sf: SkillFadeaway = runner._active_skill as SkillFadeaway
		sf.step(0.03, 0.03)
		if is_instance_valid(sf) and sf.is_finished():
			swish_flag = sf.is_swish_result()
			runner._complete_active_skill()
	var swish_dmg: int = 120 - p_swish.hp
	p_swish.queue_free()

	# 打铁测试：目标放在落点外 1.8m（在爆炸半径 3.2m 内，但 >1.0m 空心判定外）
	player.global_position = origin
	runner.reset_cooldowns()
	var p_brick := Police.new()
	p_brick.setup(PoliceTiers.Tier.PATROL, player, [], 1.0, 1.0)
	w.add_child(p_brick)
	p_brick.global_position = origin + Vector3(7.3, 0.0, 0.0)
	p_brick.max_hp = 120
	p_brick.hp = 120
	p_brick.set_physics_process(false)
	player.set("_aim_world_pos", origin + Vector3(5.5, 0.0, 0.0))
	player.set("_aim_dir", Vector3(1.0, 0.0, 0.0))
	check(runner.try_cast_slot(0), "skill9_fadeaway_brick_casts")
	var brick_is_swish: bool = true
	for _s in range(90):
		if not runner.is_skill_active():
			break
		var bf: SkillFadeaway = runner._active_skill as SkillFadeaway
		bf.step(0.03, 0.03)
		if is_instance_valid(bf) and bf.is_finished():
			brick_is_swish = bf.is_swish_result()
			runner._complete_active_skill()
	var brick_dmg: int = 120 - p_brick.hp
	check(swish_flag and not brick_is_swish and swish_dmg == brick_dmg * 2 and brick_dmg > 0, "skill9_fadeaway_swish_2x_vs_brick_1x")
	p_brick.queue_free()

	# 13. 主角台词冷却与防重复规则
	hero.reset_cooldowns()
	var line1: String = hero.try_say("start")
	check(not line1.is_empty() and hero.is_bubble_visible(), "hero_lines_speaks_and_shows_bubble")
	hero.advance_clock(3.0)
	check(hero.try_say("wanted_up").is_empty(), "hero_lines_global_6s_cd_blocks")
	hero.advance_clock(3.5)
	var line2: String = hero.try_say("start")
	check(not line2.is_empty() and line2 != line1, "hero_lines_speaks_after_6s_no_repeat_within_20s")
	# 同一场合连续 5 句均不重复，第 6 句在 20 秒内被过滤（已全部说满 5 句且第 1 句已超 20s 才重新允许）
	var seen_lines: Dictionary = {line1: true, line2: true}
	for _k in range(3):
		hero.advance_clock(6.1)
		var lk: String = hero.try_say("start")
		check(not lk.is_empty() and (not seen_lines.has(lk) or (_k == 2 and lk == line1)), "hero_lines_unique_within_20s_%d" % _k)
		seen_lines[lk] = true
	# 所有 11 种场合均配置了 4~6 句台词
	var all_ev_ok: bool = HeroLines.LINES_BY_EVENT.size() == 11
	for k_ev: String in HeroLines.LINES_BY_EVENT.keys():
		var arr_ev: Array = HeroLines.LINES_BY_EVENT[k_ev] as Array
		if arr_ev.size() < 4 or arr_ev.size() > 6:
			all_ev_ok = false
	check(all_ev_ok, "hero_lines_all_11_events_have_4_to_6_lines")

	# 恢复环境
	player.global_position = origin
	b.reset_for_run()
	Investigation.wanted_level = prev_lv
	Investigation.set_paused(prev_inv_paused)
	RunState.run_ended = prev_ended
	await get_tree().process_frame


func _check_shop67_and_hero_stats(w: Node, player: Player) -> void:
	var b: BuildState = RunState.build
	var prev_lv: int = Investigation.wanted_level
	var prev_inv_paused: bool = Investigation._paused
	var prev_ended: bool = RunState.run_ended
	var prev_maodie_defeated: bool = RunState.maodie_defeated
	var prev_settings_path: String = GameSettings.storage_path

	RunState.start_new_run()
	Investigation.reset_for_run(player.global_position)
	Investigation.set_paused(true)
	player.set_meta("nailong_damage", 1.0)
	player.set_meta("nailong_speed", 1.0)
	player.set_meta("nailong_dash_cooldown", 1.0)
	player.set_meta("nailong_dash_distance", 1.0)
	player.max_hp = 100
	player.hp = 100

	# === A. 基础属性：价格公式、扣款、钱不够、10 级封顶、5/10 级效果、自动练、致命保护、旧卡退池、重开清零 ===
	check(Tuning.PLAYER_MAX_HP_CAP == 300, "stat_max_hp_cap_300")
	var hs: HeroStats = b.hero_stats
	check(hs != null, "hero_stats_initialized")

	# 价格公式：第 n 级 = 67 × 系数 × n²
	var c1: int = HeroStats.calc_level_cost(1)
	var c2: int = HeroStats.calc_level_cost(2)
	var c3: int = HeroStats.calc_level_cost(3)
	check(c1 == maxi(1, int(roundf(67.0 * Tuning.STAT_PRICE_COEFF * 1.0))), "stat_price_lv1")
	check(c2 == maxi(1, int(roundf(67.0 * Tuning.STAT_PRICE_COEFF * 4.0))), "stat_price_lv2")
	check(c3 == maxi(1, int(roundf(67.0 * Tuning.STAT_PRICE_COEFF * 9.0))), "stat_price_lv3")

	# 钱不够不能买且不扣款
	RunState.cash_on_hand = c1 - 1
	var fail_buy: Dictionary = b.buy_hero_stat(HeroStats.STAT_STRENGTH)
	check(not bool(fail_buy.get("ok", false)) and String(fail_buy.get("reason", "")) == "no_cash" and hs.get_level(HeroStats.STAT_STRENGTH) == 0 and RunState.cash_on_hand == c1 - 1, "stat_buy_no_cash_rejected")

	# 正常买 1~10 级与封顶检查（力量：伤害+8%/级、Lv.5 击退+25%、Lv.10 普攻打墙+1）
	var str_total_cost: int = 0
	for n: int in range(1, 11):
		str_total_cost += HeroStats.calc_level_cost(n)
	RunState.cash_on_hand = str_total_cost + 50000
	var before_cash: int = RunState.cash_on_hand
	for n: int in range(1, 11):
		var r_str: Dictionary = b.buy_hero_stat(HeroStats.STAT_STRENGTH)
		check(bool(r_str.get("ok", false)) and int(r_str.get("new_level", 0)) == n, "stat_strength_buy_lv%d" % n)
		if n == 5:
			check(is_equal_approx(b.get_knockback_mult(), 1.25), "stat_strength_lv5_knockback_plus_25pct")
	check(RunState.cash_on_hand == before_cash - str_total_cost, "stat_strength_exact_cash_deducted")
	check(is_equal_approx(b.get_damage_mult(), 1.60), "stat_strength_lv10_damage_plus_60pct")
	check(b.get_wall_damage_bonus() == 1, "stat_strength_lv10_wall_bonus_plus_1")
	var cap_buy: Dictionary = b.buy_hero_stat(HeroStats.STAT_STRENGTH)
	check(not bool(cap_buy.get("ok", false)) and String(cap_buy.get("reason", "")) == "maxed" and hs.get_level(HeroStats.STAT_STRENGTH) == 10, "stat_strength_capped_at_10")

	# 保底成长：通缉每升 1 级自动 +2% 伤害
	for lv_step: int in range(2, 7):
		Investigation.wanted_level = lv_step
		Investigation.wanted_level_up.emit(lv_step)
	check(is_equal_approx(b.get_damage_mult(), 1.70), "stat_wanted_fallback_damage_plus_2pct_per_lv")
	Investigation.wanted_level = 1
	b._wanted_fallback_damage_bonus = 0.0

	# 手速：攻击冷却 -4%/级，Lv.5 招式冷却 -10%，Lv.10 再 -10%
	RunState.cash_on_hand = str_total_cost * 6
	for _i in range(5):
		b.buy_hero_stat(HeroStats.STAT_HASTE)
	check(is_equal_approx(b.attack_cooldown_mult(), 0.80) and is_equal_approx(b.get_skill_cooldown_mult(), 0.90), "stat_haste_lv5_atk_and_skill_cd")
	for _i in range(5):
		b.buy_hero_stat(HeroStats.STAT_HASTE)
	check(is_equal_approx(b.attack_cooldown_mult(), 0.60) and is_equal_approx(b.get_skill_cooldown_mult(), 0.80), "stat_haste_lv10_atk_and_skill_cd")

	# 体格：每级 +8 上限并立即回 8，Lv.5 立即回满，Lv.10 每局一次致命伤留 1 血无敌 1.5s
	player.max_hp = 100
	player.hp = 40
	b.buy_hero_stat(HeroStats.STAT_VITALITY)
	check(player.max_hp == 108 and player.hp == 48, "stat_vitality_lv1_hp_and_heal")
	for _i in range(3):
		b.buy_hero_stat(HeroStats.STAT_VITALITY)
	player.hp = 20
	b.buy_hero_stat(HeroStats.STAT_VITALITY) # Lv.5 回满
	check(player.max_hp == 140 and player.hp == 140, "stat_vitality_lv5_full_heal")
	for _i in range(5):
		b.buy_hero_stat(HeroStats.STAT_VITALITY) # Lv.10
	check(player.max_hp == 180 and b.can_vitality_lethal_save(), "stat_vitality_lv10_lethal_save_ready")
	player._hurt_iframe_timer = 0.0
	player._dash_iframe_timer = 0.0
	player.hp = 5
	player.take_damage(999, player.global_position + Vector3.FORWARD, 0.0, 0.0, 1.0, false, "test_lethal")
	check(player.hp == 1 and not player.is_caught() and player._hurt_iframe_timer >= 1.45 and not b.can_vitality_lethal_save(), "stat_vitality_lv10_lethal_save_triggers_once")
	# 第二次致命伤不再触发体格致命保护
	player._hurt_iframe_timer = 0.0
	check(not player._try_vitality_lethal_save(), "stat_vitality_lv10_lethal_save_only_once_per_run")

	# 腿脚：移速 +2.5%/级，Lv.5 冲撞冷却 -15%，Lv.10 冲撞距离 +25%
	for _i in range(5):
		b.buy_hero_stat(HeroStats.STAT_AGILITY)
	check(is_equal_approx(b.get_move_speed_mult(), 1.125) and is_equal_approx(b.get_dash_cooldown_mult(), 0.85), "stat_agility_lv5")
	for _i in range(5):
		b.buy_hero_stat(HeroStats.STAT_AGILITY)
	check(is_equal_approx(b.get_move_speed_mult(), 1.25) and is_equal_approx(b.get_dash_distance_mult(), 1.25), "stat_agility_lv10")

	# 眼力：暴击率 +2%/级，Lv.5 暴伤 +0.25，Lv.10 再 +0.25
	for _i in range(5):
		b.buy_hero_stat(HeroStats.STAT_KEEN)
	check(is_equal_approx(b.get_crit_chance_bonus(), 0.10) and is_equal_approx(b.get_crit_damage_mult(), 2.25), "stat_keen_lv5")
	for _i in range(5):
		b.buy_hero_stat(HeroStats.STAT_KEEN)
	check(is_equal_approx(b.get_crit_chance_bonus(), 0.20) and is_equal_approx(b.get_crit_damage_mult(), 2.50), "stat_keen_lv10")

	# 破甲：破甲增伤 +8%/级，Lv.5 近战裂痕 +1，Lv.10 再 +1
	var ac_test := ArmorCracks.new()
	for _i in range(5):
		b.buy_hero_stat(HeroStats.STAT_ARMOR_PIERCE)
	check(is_equal_approx(ArmorCracks.break_mult(), 2.0 * 1.40) and b.get_armor_crack_bonus() == 1, "stat_pierce_lv5")
	ac_test.strike(player, 1.0, "bat", 20)
	check(ac_test.stacks == 2, "stat_pierce_lv5_armor_cracks_strike_plus_1")
	for _i in range(5):
		b.buy_hero_stat(HeroStats.STAT_ARMOR_PIERCE)
	check(is_equal_approx(ArmorCracks.break_mult(), 2.0 * 1.80) and b.get_armor_crack_bonus() == 2, "stat_pierce_lv10")
	ac_test.strike(player, 1.0, "bat", 20)
	check(ac_test.stacks == 5, "stat_pierce_lv10_armor_cracks_strike_plus_2")

	# 自动练：默认关闭、单选互斥、钱够自动买
	b.reset_for_run()
	RunState.cash_on_hand = 0
	check(b.hero_stats.auto_train_stat.is_empty(), "stat_auto_train_default_off")
	b.set_auto_train_stat(HeroStats.STAT_STRENGTH)
	check(b.hero_stats.auto_train_stat == HeroStats.STAT_STRENGTH, "stat_auto_train_enable_strength")
	b.set_auto_train_stat(HeroStats.STAT_KEEN)
	check(b.hero_stats.auto_train_stat == HeroStats.STAT_KEEN, "stat_auto_train_mutually_exclusive")
	RunState.add_cash(HeroStats.calc_level_cost(1) + HeroStats.calc_level_cost(2))
	check(b.hero_stats.get_level(HeroStats.STAT_KEEN) == 2 and RunState.cash_on_hand == 0, "stat_auto_train_buys_on_cash_gain")

	# 旧四张数值卡不再出现在三选一
	var old_four: Array[String] = ["protein", "red_bull", "knee_pads", "opener"]
	var old_appeared: bool = false
	for iid: String in old_four:
		if b.can_offer_item(iid):
			old_appeared = true
	for _r in range(30):
		var opts: Array[Dictionary] = b._generate_choice_options(false)
		for o: Dictionary in opts:
			if String(o.get("id", "")) in old_four:
				old_appeared = true
	check(not old_appeared, "old_four_stat_cards_retired_from_choice_pool")

	# 重开清零
	RunState.start_new_run()
	check(b.hero_stats.get_total_levels() == 0 and b.hero_stats.auto_train_stat.is_empty() and not b.hero_stats.vitality_lethal_used and b.trash_cards.is_empty(), "hero_stats_and_trash_cleared_on_restart")

	# === B. 67 商店单测：垃圾桶、补货节奏、限购、¥67 扣款与钱不够、皱卡代价与 60 下限、抽卡、耄耋在场判断 ===
	Investigation.reset_for_run(player.global_position)
	Investigation.set_paused(true)
	player.max_hp = 100
	player.hp = 100

	# 垃圾桶记录：三选一没选的 2 张进 trash_cards（完整选项），招式替换放弃也算
	b.request_item_choice("单测三选一")
	var offered_n: int = b.get_current_choice_options().size()
	b.choose_item_by_index(0)
	check(b.trash_cards.size() == maxi(0, offered_n - 1), "shop67_trash_records_unchosen_cards")
	b.record_skill_replace_abandoned("palm")
	check(b.trash_cards.size() == maxi(0, offered_n - 1) + 1 and String(b.trash_cards[b.trash_cards.size() - 1].get("skill_id", "")) == "palm", "shop67_trash_records_abandoned_skill")

	# 重开清空垃圾桶
	RunState.start_new_run()
	check(b.trash_cards.is_empty(), "shop67_trash_cleared_on_new_run")

	# 准备 3 张有效旧卡，验证补货节奏（通缉每升 2 级补一次货：Lv.2 不补，Lv.3 补）
	b.record_trash_card(ItemDefs.get_def("magnet"))
	b.record_trash_card(ItemDefs.get_def("spring_boots"))
	b.record_trash_card(ItemDefs.get_def("blast_dividend"))
	var shop: Shop67State = b.shop67
	check(not shop.on_wanted_level_up(b, 2), "shop67_no_restock_at_lv2")
	check(shop.on_wanted_level_up(b, 3), "shop67_restocks_at_lv3")
	check(shop.stock_new.size() == 2 and shop.stock_used.size() == 2 and shop.purchases_left == 2, "shop67_restock_2_new_2_used_quota_2")
	var has_skill_in_new: bool = false
	for sn: Dictionary in shop.stock_new:
		if String((sn.get("opt", {}) as Dictionary).get("choice_type", "")) == "skill":
			has_skill_in_new = true
	check(not has_skill_in_new, "shop67_new_cards_exclude_skills")

	# 钱不够拒绝购买
	RunState.cash_on_hand = 66
	var res_poor: Dictionary = shop.buy_shelf_item(b, false, 0, player)
	check(not bool(res_poor.get("ok", false)) and String(res_poor.get("reason", "")) == "no_cash" and String(res_poor.get("line", "")) == Shop67State.NO_CASH_LINE and RunState.cash_on_hand == 66, "shop67_buy_no_cash_rejected")

	# 正常买 1 张新卡 + 1 张皱卡，校验 ¥67 扣款、购买上限 2 件、第 3 件卖光
	RunState.cash_on_hand = 200
	var res_new: Dictionary = shop.buy_shelf_item(b, false, 0, player)
	check(bool(res_new.get("ok", false)) and RunState.cash_on_hand == 133 and shop.purchases_left == 1 and player.max_hp == 100, "shop67_buy_new_card_costs_67_no_hp_penalty")
	var res_used: Dictionary = shop.buy_shelf_item(b, true, 0, player)
	check(bool(res_used.get("ok", false)) and RunState.cash_on_hand == 66 and shop.purchases_left == 0 and player.max_hp == 97, "shop67_buy_used_card_costs_67_and_hp_minus_3")
	RunState.cash_on_hand = 500
	var res_sold: Dictionary = shop.buy_shelf_item(b, false, 1, player)
	check(not bool(res_sold.get("ok", false)) and String(res_sold.get("reason", "")) == "sold_out" and String(res_sold.get("line", "")) == Shop67State.SOLD_OUT_LINE, "shop67_enforces_2_purchase_cap")

	# 皱卡外观开关与血量上限 60 下限保护
	var test_card := PokerCard.new()
	test_card.setup(ItemDefs.get_def("magnet"))
	test_card.set_crumpled_used(true)
	check(test_card.is_crumpled_used(), "poker_card_crumpled_used_flag")
	test_card.free()
	player.max_hp = 61
	player.hp = 61
	player.apply_used_card_hp_penalty(3, 60)
	check(player.max_hp == 60 and player.hp == 60, "shop67_used_card_hp_floor_60")
	player.apply_used_card_hp_penalty(3, 60)
	check(player.max_hp == 60, "shop67_used_card_hp_never_below_60")

	# 抽卡条件：至少需要 3 张有效旧卡
	shop.restock(b, 5)
	b.trash_cards.clear()
	b.record_trash_card(ItemDefs.get_def("eye_for_eye"))
	b.record_trash_card(ItemDefs.get_def("siren_jammer"))
	check(not shop.can_gacha(b), "shop67_gacha_requires_3_trash_cards")
	b.record_trash_card(ItemDefs.get_def("ammo_pouch"))
	check(shop.can_gacha(b), "shop67_gacha_enabled_with_3_trash_cards")

	# 耄耋在场时触发抓老板改给新卡包（无血量代价）
	RunState.maodie_defeated = false
	RunState.cash_on_hand = 500
	player.max_hp = 100
	player.hp = 100
	shop.forced_maodie_roll = 0.05
	var g_maodie: Dictionary = shop.start_gacha(b, w)
	check(bool(g_maodie.get("ok", false)) and bool(g_maodie.get("maodie_triggered", false)) and not bool(g_maodie.get("is_used_result", true)), "shop67_gacha_maodie_triggers_new_pack")
	var pack_opts: Array = g_maodie.get("cards_to_pick", []) as Array
	check(pack_opts.size() >= 1, "shop67_gacha_pack_has_new_cards")
	shop.pick_gacha_card(b, pack_opts[0] as Dictionary, false, player)
	check(player.max_hp == 100, "shop67_gacha_maodie_pack_has_no_hp_penalty")

	# 耄耋被打败离场时不触发抓老板（即使 roll=0.0）
	RunState.maodie_defeated = true
	shop.forced_maodie_roll = 0.0
	var g_absent: Dictionary = shop.start_gacha(b, w)
	check(bool(g_absent.get("ok", false)) and not bool(g_absent.get("maodie_triggered", true)) and bool(g_absent.get("is_used_result", false)), "shop67_gacha_no_maodie_when_defeated")
	RunState.maodie_defeated = false

	# === C. 暂停菜单：暂停/恢复世界、其他菜单打开时 Esc 不响应、设置持久化 ===
	var pm: PauseMenu = w.get_pause_menu() if w.has_method("get_pause_menu") else null
	check(pm != null, "pause_menu_exists_in_block")
	if pm != null:
		# 先确保无遗留的三选一/招式替换/结算/生日首次弹窗或塔罗演播阻塞 Esc
		var ic_pre: ItemChoiceUI = w.get_item_choice_ui() if w.has_method("get_item_choice_ui") else null
		if is_instance_valid(ic_pre):
			if ic_pre.is_skill_replace_open():
				ic_pre.choose_skill_replace(-1)
			if ic_pre.is_open():
				ic_pre.call("_finish_closing_immediately", true)
		var res_pre: Variant = w.get("_result_screen")
		if res_pre is CanvasLayer and is_instance_valid(res_pre):
			(res_pre as CanvasLayer).visible = false
		var bp_node: Variant = w.get("_birthday_prompt")
		if is_instance_valid(bp_node) and bp_node.get("_panel") != null:
			(bp_node.get("_panel") as Control).hide()
		var tarot_ov: Node = w.get_tarot_overlay() if w.has_method("get_tarot_overlay") else null
		if is_instance_valid(tarot_ov):
			tarot_ov.set("_state", 0)
			if tarot_ov.get("_queue") is Array:
				(tarot_ov.get("_queue") as Array).clear()
		get_tree().paused = false
		check(pm.toggle_from_escape() and pm.is_open() and get_tree().paused, "pause_menu_esc_opens_and_pauses_tree")
		pm.switch_tab(PauseMenu.TAB_SHOP)
		check(pm.get_current_tab() == PauseMenu.TAB_SHOP, "pause_menu_switches_to_shop_tab")
		pm.switch_tab(PauseMenu.TAB_SETTINGS)
		check(pm.get_current_tab() == PauseMenu.TAB_SETTINGS, "pause_menu_switches_to_settings_tab")
		check(pm.toggle_from_escape() and not pm.is_open() and not get_tree().paused, "pause_menu_esc_closes_and_resumes_tree")

		# 其他菜单打开时 Esc 不响应：三选一、庞加莱选择、结算界面
		var ic: ItemChoiceUI = w.get_item_choice_ui() if w.has_method("get_item_choice_ui") else null
		if ic != null:
			ic.open_preview_options([ItemDefs.get_def("magnet")])
			check(not pm.toggle_from_escape() and not pm.is_open(), "pause_menu_esc_blocked_during_item_choice")
			ic.choose_index(0)
		var poinc: PoincareChoiceUI = w.get_poincare_ui() if w.has_method("get_poincare_ui") else null
		if poinc != null:
			poinc.open_choice(true)
			check(not pm.toggle_from_escape() and not pm.is_open(), "pause_menu_esc_blocked_during_boss_choice")
			poinc.visible = false
			poinc.set("_is_open", false)
			get_tree().paused = false
		RunState.run_ended = true
		check(not pm.toggle_from_escape() and not pm.is_open(), "pause_menu_esc_blocked_when_run_ended")
		RunState.run_ended = false

	# 设置保存后“重启”重新加载仍有效
	var tmp_cfg: String = "res://_shots/settings_test_%d.cfg" % OS.get_process_id()
	GameSettings.storage_path = tmp_cfg
	GameSettings.set_master_volume(0.65, get_tree(), true)
	GameSettings.set_music_volume(0.40, get_tree(), true)
	GameSettings.set_sfx_volume(0.85, get_tree(), true)
	GameSettings.set_fullscreen(true, true)
	# 模拟重启：重置内存值再 load
	GameSettings.master_volume = 1.0
	GameSettings.music_volume = 1.0
	GameSettings.sfx_volume = 1.0
	GameSettings.fullscreen = false
	GameSettings.loaded = false
	check(GameSettings.load_settings(), "settings_reload_succeeds")
	check(is_equal_approx(GameSettings.master_volume, 0.65) and is_equal_approx(GameSettings.music_volume, 0.40) and is_equal_approx(GameSettings.sfx_volume, 0.85) and GameSettings.fullscreen, "settings_persisted_values_restored")
	var abs_tmp: String = ProjectSettings.globalize_path(tmp_cfg)
	if FileAccess.file_exists(tmp_cfg):
		DirAccess.remove_absolute(abs_tmp)
	GameSettings.storage_path = prev_settings_path
	GameSettings.master_volume = 1.0
	GameSettings.music_volume = 1.0
	GameSettings.sfx_volume = 1.0
	GameSettings.fullscreen = false
	GameSettings.apply_all(get_tree())

	# 恢复环境
	RunState.maodie_defeated = prev_maodie_defeated
	RunState.start_new_run()
	Investigation.wanted_level = prev_lv
	Investigation.set_paused(prev_inv_paused)
	RunState.run_ended = prev_ended
	get_tree().paused = false
	await get_tree().process_frame


func _tarot_cop(w: Node, pos: Vector3, hp_val: int) -> Police:
	var cop := Police.new()
	cop.setup(PoliceTiers.Tier.PATROL, RunState.get_tree().get_first_node_in_group(&"player") as Player, [], 1.0, 1.0)
	w.add_child(cop)
	cop.global_position = pos
	cop.max_hp = hp_val
	cop.hp = hp_val
	cop.set_physics_process(false)
	return cop


func _tarot_points(b: BuildState, id: int, pts: int) -> void:
	b.arcana_points.clear()
	b.add_arcana_points(id, pts)


func _check_tarot(w: Node, player: Player) -> void:
	# 塔罗牌：点数升阶、每张牌的核心效果、诅咒限时、慢动作恢复、不自我循环、重开清零
	var prev_ended: bool = RunState.run_ended
	var prev_lv: int = Investigation.wanted_level
	RunState.start_new_run()
	Investigation.wanted_level = 1
	Investigation.set_paused(true)
	RunState.run_ended = false
	Engine.time_scale = 1.0
	FX._time_scale_override_active = false
	player.max_hp = 100
	player.hp = 100
	var b: BuildState = RunState.build
	var arc: ArcanaRuntime = player.get_arcana_runtime()
	check(arc != null, "tarot_runtime_exists")
	arc.reset()
	arc.set_physics_process(false) # 测试里手动推进时间
	for other: Node in get_tree().get_nodes_in_group(&"police"):
		if other is Police:
			(other as Police).global_position = Vector3(400.0, 0.0, 400.0)
	var at: Vector3 = player.global_position

	# 1. 点数和阶
	check(ArcanaDefs.points_to_tier(0) == 0 and ArcanaDefs.points_to_tier(1) == 1 and ArcanaDefs.points_to_tier(3) == 1, "tarot_tier1_from_1_point")
	check(ArcanaDefs.points_to_tier(5) == 1 and ArcanaDefs.points_to_tier(6) == 2 and ArcanaDefs.points_to_tier(13) == 2 and ArcanaDefs.points_to_tier(14) == 3 and ArcanaDefs.points_to_tier(30) == 3, "tarot_tier2_6_tier3_14")
	var ups: Array[int] = []
	var on_up := func(_id: int, t: int) -> void: ups.append(t)
	b.arcana_tier_up.connect(on_up)
	b.arcana_points.clear()
	for _i: int in range(ArcanaDefs.TIER_POINTS[2] + 1):
		b.add_arcana_points(ArcanaDefs.TOWER, 1)
	b.arcana_tier_up.disconnect(on_up)
	check(ups == [1, 2, 3], "tarot_tier_up_signal_once_per_tier")
	check(b.get_arcana_power(ArcanaDefs.TOWER) > 1.0, "tarot_power_grows_past_tier3")
	b.add_arcana_points(ArcanaDefs.TOWER, 500)
	check(b.get_arcana_power(ArcanaDefs.TOWER) <= Tuning.ARC_POWER_MAX + 0.001, "tarot_power_capped")
	for id: int in range(ArcanaDefs.ARCANA_COUNT):
		var ok: bool = ArcanaDefs.get_art(id) != null
		for t: int in [1, 2, 3]:
			ok = ok and not ArcanaDefs.get_tier_text(id, t).is_empty()
		check(ok, "tarot_card_%d_has_art_and_3_tier_texts" % id)

	# 2. 诅咒限时
	b.active_curses.clear()
	b.curse_counts.clear()
	var curse_id: int = ArcanaDefs.CURSE_POOL[0]
	b.active_curses.append({"id": curse_id, "name": "测试", "short": "测", "left": Tuning.CARD_CURSE_SEC})
	b.curse_counts[curse_id] = 1
	b._tick_curses(Tuning.CARD_CURSE_SEC - 1.0)
	check(b.active_curses.size() == 1 and b.curse_counts.has(curse_id), "tarot_curse_still_active_before_expiry")
	b._tick_curses(1.1)
	check(b.active_curses.is_empty() and not b.curse_counts.has(curse_id), "tarot_curse_expires_after_60s")

	# 3. 塔：砸够墙落雷；伤害不会再触发塔罗
	arc.reset()
	_tarot_points(b, ArcanaDefs.TOWER, 1)
	var cop: Police = _tarot_cop(w, at + Vector3(3.0, 0.0, 0.0), 500)
	await get_tree().physics_frame
	for _i: int in range(Tuning.ARC_TOWER_WALLS):
		arc.on_wall_broken(at)
	arc.step(0.02)
	check(int(arc.stats.get("bolt", 0)) == 1 and cop.hp < 500, "tarot_tower_bolt_after_15_walls")
	check(not arc._busy, "tarot_busy_flag_released")
	_tarot_points(b, ArcanaDefs.TOWER, ArcanaDefs.TIER_POINTS[2])
	arc.on_building_collapsed()
	for _i: int in range(80):
		arc.step(0.1)
	check(int(arc.stats.get("bolt", 0)) >= 8 and arc._storm_left == 0.0, "tarot_tower_storm_after_collapse_then_stops")

	# 4. 正义：挨打记账，反击一次还清，账满免伤
	arc.reset()
	_tarot_points(b, ArcanaDefs.JUSTICE, 1)
	arc._on_player_damaged("police", 10)
	check(arc.ledger == 10, "tarot_justice_ledger_counts_damage")
	arc._on_player_damaged("bomb_self", 10)
	check(arc.ledger == 10, "tarot_justice_ignores_self_bomb")
	var before: int = cop.hp
	arc.on_police_hit(cop, "bat", 1, Vector3.RIGHT)
	check(arc.ledger == 0 and before - cop.hp >= 10, "tarot_justice_repays")
	check(int(arc.stats.get("repay", 0)) == 1, "tarot_justice_repay_no_loop")
	check(not arc.try_absorb(10, cop.global_position), "tarot_justice_no_absorb_below_tier3")
	_tarot_points(b, ArcanaDefs.JUSTICE, ArcanaDefs.TIER_POINTS[2])
	arc._on_player_damaged("police", 999)
	check(arc.ledger == Tuning.ARC_JUSTICE_CAP, "tarot_justice_ledger_capped")
	check(arc.try_absorb(10, cop.global_position) and arc.ledger == 0 and not arc.try_absorb(10, cop.global_position), "tarot_justice_absorbs_once_when_full")

	# 5. 死神：只处决残血
	arc.reset()
	_tarot_points(b, ArcanaDefs.DEATH, 1)
	cop.hp = 250
	check(not arc.try_execute(cop, Vector3.RIGHT) and not cop.is_dead(), "tarot_death_spares_healthy")
	var weak: Police = _tarot_cop(w, at + Vector3(-3.0, 0.0, 0.0), 500)
	weak.hp = 20
	check(arc.try_execute(weak, Vector3.LEFT) and weak.hp <= 0, "tarot_death_executes_low_hp")
	check(not arc.try_execute(weak, Vector3.LEFT), "tarot_death_no_double_execute")

	# 6. 隐士：不出手就隐身，出手必暴击并现身
	arc.reset()
	_tarot_points(b, ArcanaDefs.HERMIT, ArcanaDefs.TIER_POINTS[1])
	arc.step(Tuning.ARC_HERMIT_IDLE + 0.1)
	check(arc.hidden and Investigation.player_hidden, "tarot_hermit_hides_when_idle")
	var first: Dictionary = arc.begin_melee()
	check(float(first["crit"]) >= 1.0 and float(first["mult"]) >= Tuning.ARC_HERMIT_MULT, "tarot_hermit_first_strike")
	check(not arc.hidden and not Investigation.player_hidden, "tarot_hermit_reveals_after_strike")
	check(float(arc.begin_melee()["crit"]) == 0.0, "tarot_hermit_second_strike_normal")

	# 7. 命运之轮：转出效果并按时结束
	arc.reset()
	_tarot_points(b, ArcanaDefs.WHEEL, ArcanaDefs.TIER_POINTS[1])
	arc._wheel_t = Tuning.ARC_WHEEL_INTERVAL
	arc.step(0.02)
	check(arc.wheel_on.size() == 2, "tarot_wheel_tier2_two_effects")
	arc.wheel_on = {"frenzy": 1.0, "crit": 1.0}
	check(ArcanaRuntime.attack_speed_mult() == Tuning.ARC_WHEEL_ASPD and ArcanaRuntime.crit_bonus() == 1.0, "tarot_wheel_buffs_apply")
	arc.step(1.1)
	check(arc.wheel_on.is_empty() and ArcanaRuntime.attack_speed_mult() == 1.0 and ArcanaRuntime.crit_bonus() == 0.0, "tarot_wheel_buffs_end")

	# 8. 审判：爆炸后落一道光柱，只落一道
	arc.reset()
	_tarot_points(b, ArcanaDefs.JUDGEMENT, 1)
	cop.hp = 500
	arc._on_explosion(cop.global_position, 2.0, false)
	check(arc._judges.size() == 1 and cop.hp == 500, "tarot_judgement_waits")
	arc.step(Tuning.ARC_JUDGE_DELAY + 0.05)
	check(int(arc.stats.get("pillar", 0)) == 1 and cop.hp < 500 and arc._judges.is_empty(), "tarot_judgement_pillar_hits_once")

	# 审判Ⅲ：光柱引爆附近的煤气罐
	arc.reset()
	_tarot_points(b, ArcanaDefs.JUDGEMENT, ArcanaDefs.TIER_POINTS[2])
	var can := Breakable.new()
	can.init_material(BreakableMaterials.Type.GAS_CANISTER)
	can.position = cop.global_position + Vector3(0.0, 0.6, 4.5)
	can.freeze = true
	w.add_child(can)
	await get_tree().physics_frame
	await get_tree().physics_frame
	arc._on_explosion(cop.global_position, 2.0, false)
	arc.step(Tuning.ARC_JUDGE_DELAY + 0.05)
	check(int(arc.stats.get("judge_chain", 0)) == 1, "tarot_judgement_tier3_chains_gas_canister")
	for _i: int in range(40):
		await get_tree().physics_frame
	check(not is_instance_valid(can) or can.is_broken(), "tarot_judgement_canister_explodes")
	if is_instance_valid(can):
		can.queue_free()

	# 9. 愚者：炸弹跳落地震开
	arc.reset()
	_tarot_points(b, ArcanaDefs.FOOL, 1)
	cop.global_position = at + Vector3(1.5, 0.0, 0.0)
	cop.hp = 500
	arc._on_bomb_landed({})
	check(cop.hp < 500 and int(arc.stats.get("fool_land", 0)) == 1, "tarot_fool_landing_hits")
	check(not arc.try_air_bomb(Vector3.RIGHT), "tarot_fool_air_bomb_needs_tier2")

	# 10. 太阳：光环灼烧
	arc.reset()
	_tarot_points(b, ArcanaDefs.SUN, 1)
	cop.hp = 500
	for _i: int in range(24):
		arc.step(0.1)
	check(cop.hp < 500, "tarot_sun_burns_nearby")

	# 11. 世界：残血慢动作，时间一定恢复，冷却中不再触发
	arc.reset()
	_tarot_points(b, ArcanaDefs.WORLD, 1)
	player.hp = 80
	arc._try_world()
	check(not arc.world_active, "tarot_world_not_at_high_hp")
	player.hp = 20
	arc._try_world()
	check(arc.world_active and Engine.time_scale < 0.9, "tarot_world_slows_time")
	arc._world_end_msec = Time.get_ticks_msec() - 1
	arc.step(0.02)
	check(not arc.world_active and arc._world_cd > 0.0, "tarot_world_ends_into_cooldown")
	arc._try_world()
	check(not arc.world_active, "tarot_world_respects_cooldown")
	var deadline: int = Time.get_ticks_msec() + 6000
	while not is_equal_approx(Engine.time_scale, 1.0) and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	check(is_equal_approx(Engine.time_scale, 1.0), "tarot_world_time_scale_restored")

	# 12. 魔术师、战车、力量：没有敌人或没有点数时都安静
	arc.reset()
	b.arcana_points.clear()
	arc.step(50.0)
	check(arc.stats.is_empty(), "tarot_no_points_no_effects")

	# 13. 重开清零
	b.add_arcana_points(ArcanaDefs.SUN, 8)
	arc.ledger = 30
	RunState.start_new_run()
	arc.reset()
	check(RunState.build.arcana_points.is_empty() and arc.ledger == 0 and not is_instance_valid(arc._sun_mesh), "tarot_reset_on_new_run")

	cop.queue_free()
	if is_instance_valid(weak):
		weak.queue_free()
	arc.set_physics_process(true)
	player.hp = player.max_hp
	Investigation.wanted_level = prev_lv
	RunState.run_ended = prev_ended
	await get_tree().physics_frame


func _check_town_props(w: Node, player: Player) -> void:
	# 新汽车能凹陷、树能砸断
	var base: Vector3 = player.global_position + Vector3(0.0, 0.0, 9.0)
	var car := Breakable.new()
	car.init_material(BreakableMaterials.Type.CAR, Vector3.ZERO, Color("#c8322e"))
	car.position = base + Vector3(0.0, car.size.y * 0.5, 0.0)
	w.add_child(car)
	var tree_node := Breakable.new()
	tree_node.init_material(BreakableMaterials.Type.FENCE, Vector3(0.44, 3.0, 0.44), Color("#4f8a45"))
	tree_node.setup_as_tree()
	tree_node.position = base + Vector3(5.0, 1.5, 0.0)
	w.add_child(tree_node)
	await get_tree().physics_frame
	check(car._metal_mesh != null and car._metal_mesh.get_surface_count() == 1, "car_body_mesh_ready")
	var aabb: AABB = car._metal_mesh.get_aabb()
	check(aabb.size.x <= car.size.x + 0.05 and aabb.size.z <= car.size.z + 0.05, "car_body_inside_collision_size")
	var old_verts: PackedVector3Array = car._metal_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	car._dent_metal_mesh(Vector3(car.size.x * 0.5, 0.0, 0.0), Vector3.LEFT, 0.25, 0.9)
	var new_verts: PackedVector3Array = car._metal_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	check(old_verts != new_verts, "car_body_can_dent")
	check(tree_node.max_hp == Tuning.TREE_MAX_HP and tree_node.hp == Tuning.TREE_MAX_HP and not tree_node.is_broken(), "tree_has_own_hp")
	tree_node.take_hit(99, Vector3.RIGHT, tree_node.global_position)
	await get_tree().physics_frame
	check(not is_instance_valid(tree_node) or tree_node.is_broken(), "tree_breaks")
	car.queue_free()
	await get_tree().physics_frame


## 每个画风 × 每种楼型都盖一遍屋顶；不在画里时一律用原来的房子
## 近战武器拿在手里要看得见（贴图没导入时会整把消失）
func _check_hand_weapons() -> void:
	for id: String in HeroWeapon.IDS:
		for evo: bool in [false, true]:
			var t: Texture2D = PlayerSprite._get_weapon_texture(id, evo)
			check(t != null and t.resource_path.begins_with("res://ui/kit/weapons_hand/"), "手持武器贴图 %s%s" % [id, "_evo" if evo else ""])


func _check_house_skins() -> void:
	check(StageRun.active or not HouseSkin.active(), "旧模式不换房子")
	var was: bool = StageRun.active
	var old: String = StageRun.world
	StageRun.active = true
	StageRun.world = "real"
	check(not HouseSkin.active(), "现实街区还是原来的房子")
	for w: String in HouseSkin.HOUSES:
		StageRun.world = w
		check(HouseSkin.active() and HouseSkin.tex(w, "wall_b") != null and HouseSkin.tex(w, "wall_up") != null, "房子贴图齐全 " + w)
		var holder := Node3D.new()
		add_child(holder)
		var good: bool = true
		for t: String in ["garage", "convenience_store", "site_shack", "apartment", "gas_station", "warehouse", "library", "school_building"]:
			var sz: Vector2 = BuildingTemplates.get_template_meta(t)["size"]
			var r: Dictionary = HouseSkin.new().build(holder, {"id": "t_" + t, "template": t}, Rect2(Vector2.ZERO, sz), 0.0)
			good = good and (r["meshes"] as Array).size() > 2 and (r["aabb"] as AABB).size.y > Tuning.WALL_HEIGHT and (r["materials"][0] as Material).has_meta("bit")
			for m: Variant in r["meshes"]:
				good = good and is_instance_valid(m) and (m as MeshInstance3D).mesh != null
		check(good, "八种楼都能盖 " + w)
		holder.free()
	for w: String in WorldDefs.all_ids(): # 每幅画的树、草木、街道家具都捏得出来
		StageRun.world = w
		var ok: bool = StreetSkin.active() and NatureSkin.WORLDS.has(String(WorldDefs.get_def(w).get("look", w)))
		for k: String in ["fence", "lamp", "bulb", "bench", "stone", "bed", "trash", "mail", "vend"]:
			ok = ok and StreetSkin.mesh_of(String(WorldDefs.get_def(w).get("look", w)), k).get_surface_count() > 0
		for i: int in range(3):
			ok = ok and NatureSkin.tree_mesh(String(WorldDefs.get_def(w).get("look", w)), i).get_surface_count() > 0
		check(ok, "树和街道家具齐全 " + w)
		var d: Dictionary = WorldDefs.get_def(w)
		check(d.has("rule") and String(d["boss"]) != "" and ResourceLoader.exists("res://ui/kit/worlds/%s.png" % w) or w == "real", "选画资料齐全 " + w)
	StageRun.active = was
	StageRun.world = old


## 打击手感：分级、每个世界都有命中特效、挨完打必须原样归位
func _check_hit_feel(w: Node, player: Player) -> void:
	for id: String in WorldDefs.all_ids():
		check(HitFeel.STYLE.has(String(WorldDefs.get_def(id).get("look", id))), "hit_style_" + id)
	check(HitFeel.tier_of(1, 40, false, false) == HitFeel.LIGHT and HitFeel.tier_of(8, 40, false, false) == HitFeel.MID, "hit_tier_light_mid")
	check(HitFeel.tier_of(1, 40, true, false) == HitFeel.HEAVY and HitFeel.tier_of(1, 40, false, true) == HitFeel.KILL, "hit_tier_heavy_kill")
	var holder := Node3D.new()
	w.add_child(holder)
	holder.global_position = player.global_position + Vector3(3.0, 0.0, 0.0)
	var sp := Sprite3D.new()
	sp.texture = VFX3D.get_p5_texture("slam")
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.position = Vector3(0.1, 1.0, -0.2)
	holder.add_child(sp)
	for i: int in range(4):
		HitReact.of(holder, [sp], sp, 1.7).hit(Vector3(1.0, 0.0, 0.6), i)
		check(sp.material_overlay != null and sp.billboard == BaseMaterial3D.BILLBOARD_DISABLED, "hit_react_on_%d" % i)
		# 有的动画每帧只重摆高度：左右前后照样要还原
		for k: int in range(5):
			await get_tree().process_frame
			sp.position.y = 1.0 + 0.06 * sin(float(Time.get_ticks_msec()) * 0.02) # 像走路那样上下浮动
		# 受击反应按真实时间走，而测试是快进着跑的，所以这里要按真实时间等
		var until: int = Time.get_ticks_msec() + 420
		while Time.get_ticks_msec() < until:
			await get_tree().process_frame
			sp.position.y = 1.0 + 0.06 * sin(float(Time.get_ticks_msec()) * 0.02) # 像走路那样上下浮动
	check(Vector2(sp.position.x, sp.position.z).distance_to(Vector2(0.1, -0.2)) < 0.002, "hit_react_position_restored")
	check(absf(sp.rotation.z) < 0.002 and sp.billboard == BaseMaterial3D.BILLBOARD_FIXED_Y and sp.material_overlay == null, "hit_react_look_restored")
	holder.queue_free()
	# 一秒内连打二十下，定格总时长要封顶，不能把游戏打成幻灯片
	HitFeel._stops.clear()
	for i: int in range(20):
		HitFeel.kick(HitFeel.HEAVY, Vector3.RIGHT)
	var total: float = 0.0
	for st: Array in HitFeel._stops:
		total += float(st[1])
	check(total < 0.75, "hitstop_budget %.2f" % total)
	HitFeel._stops.clear()
	FX.force_restore_time_scale()
	await get_tree().process_frame
