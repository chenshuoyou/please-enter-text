extends Node
## 课本 Boss 补充分支验收：实际调用游戏入口并对状态和效果作断言。
var failures: int = 0
var world: Node3D
var player: Player

func _ready() -> void:
	call_deferred("run_checks")

func check(ok: bool, label: String) -> void:
	print("[TB-CHECK] %s %s" % ["PASS" if ok else "FAIL", label])
	if not ok:
		failures += 1

func shot(name: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_tree().root.get_texture().get_image().save_png("res://_shots/tb_checks/" + name + ".png")

func run_checks() -> void:
	DirAccess.make_dir_recursive_absolute("res://_shots/tb_checks")
	world = load("res://scenes/main.tscn").instantiate() as Node3D
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	await get_tree().process_frame
	await get_tree().process_frame
	player = world.get_node("Player") as Player
	player.external_control = true
	world.call("get_police_director").set_process(false)
	world.call("get_police_director").set_physics_process(false)
	Investigation.set_paused(true)
	var build: BuildState = RunState.build
	build.add_weapon("katana", 4)
	build.acquire_sage_gift("sage_schrodinger")
	RunState.cash_on_hand = 123456
	player.global_position = Vector3(0, 0, 4)
	player.hp = 77
	Investigation.wanted_level = 7
	world.call("_on_textbook_zero_snapshot_requested")
	var snapshot_pos: Vector3 = player.global_position
	world.call("_on_textbook_zero_detonated", Vector3.ZERO, 18.0, Vector3.ONE * 9, true, false)
	check(RunState.cash_on_hand == 0 and build.weapons.size() == 1 and build.acquired_sage_gifts.is_empty() and Investigation.wanted_level == 1 and player.hp == Tuning.PLAYER_MAX_HP, "归零 B：损失/武器/馈赠/等级/生命回到开局")
	player.global_position = Vector3(12, 0, 12)
	world.call("_on_poincare_rewind_chosen")
	check(RunState.cash_on_hand == 123456 and build.weapons.size() == 2 and player.hp == 77 and player.global_position.is_equal_approx(snapshot_pos) and build.sage_box_available, "倒带恢复装备/损失/血量/位置/量子箱")
	var pui: PoincareChoiceUI = world.call("get_poincare_ui") as PoincareChoiceUI
	world.call("_on_textbook_poincare_choice_requested")
	check(pui.is_open() and not bool(pui.get("_can_rewind")), "同一局第二次回归按钮禁用")
	pui.choose_rewind()
	check(pui.is_open(), "禁止重复回到过去")
	pui.choose_accept_zero()
	check(not get_tree().paused and RunState.zero_awakening_timer > 0.0, "从零开始授予零的觉醒并解除暂停")
	var before: int = RunState.cash_on_hand
	RunState.add_cash(100)
	check(RunState.cash_on_hand == before + 100, "零的觉醒不翻倍损失金额")
	# 奖励六张卡全部接入，而非仅展示文字。
	for gift: Dictionary in TextbookDefs.get_all_sage_gifts():
		build.acquire_sage_gift(String(gift["id"]))
	check(build.get_knockback_mult() >= 2.0, "牛顿馈赠攻击击退翻倍")
	var columns := TextbookAttacks.RiemannSumNode.new()
	FX.get_vfx_layer().add_child(columns)
	columns.setup_riemann(Vector3(2, 0, 0), 0, player, true)
	var blockers: int = 0
	for child: Node in columns.get_children():
		if child is StaticBody3D:
			blockers += 1
	check(blockers > 0, "黎曼馈赠生成真实阻挡柱")
	columns.queue_free()
	player.set("_sage_hit_counter", 98)
	player.trigger_sage_hit_passives(player.global_position, true)
	check(int(player.get("_sage_hit_counter")) == 99, "高斯第99次命中不提前发射，暴击只计一次")
	player.trigger_sage_hit_passives(player.global_position)
	check(int(player.get("_sage_hit_counter")) == 0, "高斯第100次命中触发5050")
	player.use_sage_box()
	check(not build.sage_box_available, "薛定谔箱主动开启后消耗，不再被动无限触发")
	RunState.record_textbook_defeated("math")
	check(RunState.credits_earned == 4 and not RunState.graduated, "单书4学分")
	RunState.record_textbook_defeated("physics")
	check(RunState.credits_earned == 8 and RunState.graduated, "双书8学分与毕业证书")
	var cash: int = RunState.cash_on_hand
	var bank: int = RunState.banked_total
	var ratio: float = build.get_caught_keep_ratio()
	var summary: Dictionary = RunState.end_run(true)
	check(int(summary["kept_cash"]) == int(floorf(cash * Tuning.TEXTBOOK_GRADUATION_LOSS_MULT * ratio)), "毕业损失奖励乘二结算")
	await shot("01_graduation_result")
	RunState.record_failed_exam("高等数学")
	RunState.start_new_run()
	check(RunState.makeup_revives_left == 1 and not RunState.makeup_exam_notice_owned, "补考通知在下局消费并增加一次复活")
	player.set("_hurt_iframe_timer", 0.0)
	player.hp = 1
	player.take_damage(999, player.global_position, 0, 0, 1, false, "textbook_test")
	check(player.hp == player.max_hp and RunState.makeup_revives_left == 0, "补考通知实际抵消致死伤害")
	var math_boss: TextbookBoss = world.call("spawn_textbook_boss", "math", Vector3.ZERO) as TextbookBoss
	math_boss.set_physics_process(false)
	math_boss.set("_cur_skill", {"id": "gauss_sum", "sage_id": "gauss"})
	math_boss.call("_enter_skill_exec")
	for frame: int in range(240):
		math_boss.call("_step_skill_exec", 1.0 / 60.0)
	check(int(math_boss.get("_skill_sub_count")) == 100, "高斯求和实际逐发100颗小弹后合成5050")
	math_boss.queue_free()
	await get_tree().process_frame
	# 核爆圈内死亡必须走真实的挂科入口，不能只测奖励布尔值。
	player.set("_is_caught", false)
	player.input_locked = false
	world.set("_caught_sequence_active", false)
	var physics: TextbookBoss = world.call("spawn_textbook_boss", "physics", Vector3.ZERO) as TextbookBoss
	physics.set_physics_process(false)
	check(world.call("spawn_textbook_boss", "math", Vector3.ZERO) == null, "奇思妙想 Boss 互斥")
	physics.call("_begin_ultimate")
	player.global_position = physics.get_ultimate_center()
	physics.call("_execute_ultimate_detonation")
	check(player.hp == 0 and RunState.killed_by_textbook and RunState.makeup_exam_notice_owned, "核爆圈内必死并发补考通知")
	RunState.end_run(false)
	await shot("02_failed_exam_result")
	print("[TB-CHECK] TOTAL failures=%d" % failures)
	get_tree().quit(0 if failures == 0 else 1)
