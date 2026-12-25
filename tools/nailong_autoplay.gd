extends Node
## 确定性演示：按距离自然驱动奶蛙三段式出招、为每招截取 蓄力/出招/收招 三图，并统计运行 FPS。
var player: Player
var world: Node
var mode := "nailong"
var boss: NailongBoss
var directory := ""
var seen: Dictionary = {}
var shots: Dictionary = {}
var elapsed := 0.0
var phase_age := 0.0
var wave_age := 0.0
var last_wave := 0
var reward_age := -1.0
var started := false
var choosing := false
var selected := false
var _p2_count := 0
var _next_log := 10.0
var _damage_tick := 0.0
var _start_ms := 0
var _frame_count := 0
var _failures := 0
var _stage_shots_done: Dictionary = {}
var _p1_nudge_timer := 0.0
var _p2_form_shots_done: Dictionary = {}
var _p2_form_done_timer := 0.0
var _p3_queue: Array[String] = []
var _p3_combo_shots_done: Dictionary = {}
var _p3_bottle_break_done := false


func setup(p_player: Player, p_shot_dir: String, p_world: Node, p_mode: String) -> void:
	player = p_player
	world = p_world
	mode = p_mode
	directory = p_shot_dir if not p_shot_dir.is_empty() else "res://_shots/nailong_" + mode
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_start_ms = Time.get_ticks_msec()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	player.external_control = true
	player.external_attack = false
	if mode == "birthday":
		# 无磁盘写入；退出测试后真实生日不受影响。
		Birthday.birthday = Time.get_date_dict_from_system()
		Birthday.answered = true
	await get_tree().create_timer(2.0).timeout
	player.global_position = Vector3(0, Tuning.BLOCK_ROAD_Y, 5)
	if mode == "birthday":
		await get_tree().create_timer(0.4).timeout
		_event("birthday")
		await get_tree().create_timer(3.0).timeout
		_check(world.get("_birthday_gift_given"), "birthday_gift")
		_check(RunState.build.opened_cards.size() >= 1, "birthday_card")
		_finish()
		return
	world.get_police_director().set_process(false)
	for cop: Node in get_tree().get_nodes_in_group("police"):
		cop.queue_free()
	await get_tree().process_frame
	boss = world.spawn_nailong_boss()
	_check(is_instance_valid(boss), "spawn")
	if not is_instance_valid(boss):
		get_tree().quit(1)
		return
	boss.bounds = Rect2(-13, -10, 26, 22)
	boss.global_position = Vector3(3, Tuning.BLOCK_ROAD_Y, -3)
	boss.demo_hp_floor = boss.max_hp * 2 / 3 + 1
	boss.evidence.connect(_event)
	boss.attacks.attack_stage_changed.connect(_on_p1_stage_changed)
	boss.attacks.attack_impact.connect(func(id: String):
		if id == "point":
			_capture("p1_point_impact", 0.04)
	)
	boss.phase_changed.connect(_phase)
	_event("entrance")
	for i in 3:
		var cop := Police.new()
		cop.setup(PoliceTiers.Tier.DOG if i == 2 else PoliceTiers.Tier.PATROL, player, [])
		world.get("_police_layer").add_child(cop)
		cop.global_position = Vector3(-3 + i * 2, Tuning.BLOCK_ROAD_Y, -1)
	started = true
	if OS.get_cmdline_user_args().has("--nailong-family-preview"):
		boss._entrance = false
		boss.sprite_pivot.position.y = 0.0
		boss.global_position = Vector3(2, Tuning.BLOCK_ROAD_Y, 1)
		boss.sprite.modulate = Color.WHITE
		boss.enter_phase(3)
	if OS.get_cmdline_user_args().has("--nailong-action-preview"):
		await get_tree().create_timer(37).timeout
		get_tree().quit()
	if OS.get_cmdline_user_args().has("--nailong-preview"):
		boss._entrance = false
		boss.sprite_pivot.position.y = 0.0
		boss.sprite.modulate = Color.WHITE
		boss.global_position = Vector3(2, Tuning.BLOCK_ROAD_Y, 1)
		player.global_position = Vector3(0, Tuning.BLOCK_ROAD_Y, 5)
		await get_tree().create_timer(3.6).timeout
		await _capture("day_same_pos", 0.05)
		boss.enter_phase(2)
		boss.wheel.forced_target = 4 # 恶魔
		await get_tree().create_timer(1.4).timeout
		await _capture("p2_enter_night", 0.05)
		await get_tree().create_timer(1.8).timeout
		await _capture("p2_wheel_stop_emo", 0.05)
		await get_tree().create_timer(1.6).timeout
		await _capture("p2_night_steady", 0.05)
		boss.wheel.forced_target = 6 # 愤怒
		boss.wheel.spin()
		await get_tree().create_timer(2.3).timeout
		await _capture("p2_form_fennu", 0.05)
		boss.enter_phase(3)
		await get_tree().create_timer(3.2).timeout
		await _capture("p3_dawn_restored", 0.05)
		get_tree().quit(0)


func _on_p1_stage_changed(move_id: String, stage_name: String) -> void:
	if not is_instance_valid(boss) or boss.phase != 1:
		return
	if move_id not in NailongStand.MOVES:
		return
	if stage_name not in ["windup", "active", "recovery"]:
		return
	var shot_key := "p1_%s_%s" % [move_id, stage_name]
	if _stage_shots_done.has(shot_key):
		return
	_stage_shots_done[shot_key] = true
	shots[shot_key] = true
	var delay := 0.22
	if stage_name == "windup":
		delay = 0.24 if move_id != "point" else 0.16
	elif stage_name == "active":
		if move_id == "point" or move_id == "shy_wave":
			delay = 0.04
		elif move_id == "laugh_up" or move_id == "belly_laugh" or move_id == "gesture":
			delay = 0.14
		else:
			delay = 0.18
	elif stage_name == "recovery":
		delay = 0.20
	_capture(shot_key, delay)


func _phase(value: int) -> void:
	phase_age = 0
	if value == 2:
		boss.demo_hp_floor = boss.max_hp / 3 + 1
		boss.wheel.forced_target = 0
		_p2_form_shots_done.clear()
		_p2_form_done_timer = 0.0
		if is_instance_valid(boss.phase2_moves):
			boss.phase2_moves.move_stage_changed.connect(_on_p2_stage_changed)
	elif value == 3:
		boss.demo_hp_floor = 1
		_p3_queue.clear()
		if mode == "nailong":
			for cid: String in NailongFamilyCombos.ALL_COMBOS:
				_p3_queue.append(cid)
		else:
			_p3_queue = ["bean_bomb", "sigma_charge", "bottle_feed"]
		if is_instance_valid(boss.family_combos):
			boss.family_combos.combo_stage_changed.connect(_on_p3_stage_changed)


func _on_p2_stage_changed(form_id: String, stage_name: String) -> void:
	if not is_instance_valid(boss) or boss.phase != 2:
		return
	if stage_name not in ["windup", "active"]:
		return
	var shot_key := "p2_%s_%s" % [form_id, stage_name]
	if _p2_form_shots_done.has(shot_key):
		return
	_p2_form_shots_done[shot_key] = true
	shots[shot_key] = true
	var delay := 0.22
	if stage_name == "windup":
		delay = 0.24 if form_id != "sikao" else 0.52
	elif stage_name == "active":
		if form_id in ["cien", "pingjing", "bengzhu", "sikao", "youyu"]:
			delay = 0.14
		elif form_id == "shenge":
			delay = 0.20
		else:
			delay = 0.18
	_capture(shot_key, delay)


func _on_p3_stage_changed(combo_id: String, stage_name: String) -> void:
	if not is_instance_valid(boss) or boss.phase != 3:
		return
	if stage_name not in ["windup", "active", "stagger"]:
		return
	var shot_key := "combo_%s_%s" % [combo_id, stage_name]
	if _p3_combo_shots_done.has(shot_key):
		return
	_p3_combo_shots_done[shot_key] = true
	shots[shot_key] = true
	var delay := 0.22
	if stage_name == "windup":
		delay = 0.24
	elif stage_name == "active":
		if combo_id in ["cat_ambush", "tea_splash"]:
			delay = 0.06
		elif combo_id == "family_finale":
			delay = 1.25
		elif combo_id == "bottle_feed":
			delay = 0.35
		else:
			delay = 0.42
	elif stage_name == "stagger":
		delay = 0.20
	_capture(shot_key, delay)


func _event(key: String) -> void:
	seen[key] = true
	print("[Nailong] evidence=", key)
	if not shots.has(key):
		shots[key] = true
		var d: float = 0.1 if key == "birthday" else 0.35
		if not key.begins_with("combo_"):
			_capture(key, d)
	if key.begins_with("form_"):
		_p2_count += 1
		_p2_form_done_timer = 0.0
		if is_instance_valid(boss) and is_instance_valid(boss.wheel):
			_check(boss.wheel.pointer_sector() == boss.form, "pointer_matches_form_" + str(boss.form))
			boss.wheel.forced_target = _p2_count % 9
			# 将 Boss 与玩家复位至开阔十字路口视野中心，保证每招截图清晰完整
			boss.global_position = Vector3(2.0, Tuning.BLOCK_ROAD_Y, -1.5)
			player.global_position = Vector3(0.0, Tuning.BLOCK_ROAD_Y, 4.0)


func _capture(key: String, delay: float) -> void:
	await get_tree().create_timer(delay, true, false, true).timeout
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var path := directory.path_join(key + ".png")
	var error := get_viewport().get_texture().get_image().save_png(path)
	_check(error == OK, "screenshot_" + key)


func _all_p1_moves_captured() -> bool:
	for id: String in NailongStand.MOVES:
		if not seen.has("p1_" + id):
			return false
		if mode == "nailong":
			for st: String in ["windup", "active", "recovery"]:
				if not _stage_shots_done.has("p1_%s_%s" % [id, st]):
					return false
	return true


func _pick_missing_p1_move() -> String:
	for id: String in NailongStand.MOVES:
		if not seen.has("p1_" + id):
			return id
	return ""


func _process(delta: float) -> void:
	_frame_count += 1
	elapsed = (Time.get_ticks_msec() - _start_ms) / 1000.0
	if elapsed > Tuning.NAILONG_AUTOPLAY_TIMEOUT:
		push_error("[Nailong] TIMEOUT " + mode)
		get_tree().quit(1)
		return
	if not started:
		return
	if elapsed >= _next_log:
		_next_log += 10
		var fps: float = float(_frame_count) / maxf(elapsed, 0.1)
		print("[Nailong] %.1fs fps=%.1f phase=%s forms=%d family=%d reward=%.1f" % [elapsed, fps, boss.phase if is_instance_valid(boss) else 0, _p2_count, _family_seen(), reward_age])
	player.set_meta("nailong_invulnerable_until", Time.get_ticks_msec() + 1000)
	if is_instance_valid(world.get_item_choice_ui()) and world.get_item_choice_ui().is_open():
		world.get_item_choice_ui().choose_index(0)
	if is_instance_valid(boss) and boss.begging:
		if not choosing:
			choosing = true
			_finish_choice()
		return
	if reward_age >= 0:
		reward_age += delta
		player.external_move_dir = Vector3(sin(reward_age), 0, cos(reward_age)) * 0.25
		player.external_attack = true
		if reward_age > Tuning.NAILONG_AUTOPLAY_REWARD_DURATION:
			_check(not get_tree().get_nodes_in_group("nailong_pet" if mode != "nailong_reject" else "nailong_wheel_power").is_empty(), "reward_alive_30s")
			_finish()
		return
	if not is_instance_valid(boss) or get_tree().paused:
		return
	phase_age += delta
	_damage_tick -= delta
	player.external_aim_pos = boss.global_position
	player.external_move_dir = Vector3.ZERO
	player.external_attack = false

	if boss.phase == 1:
		# 根据未展示的招式动态调节玩家与 Boss 的距离（近身 <5m / 中距 ~7m / 远距 ~9m），自然触发距离选招！
		var missing := _pick_missing_p1_move()
		if not missing.is_empty():
			var desired_dist := 3.2
			if missing == "laugh_up":
				desired_dist = 6.8
			elif missing in NailongStand.FAR_MOVES:
				desired_dist = 9.0
			var from_b := Vector3(player.global_position.x - boss.global_position.x, 0.0, player.global_position.z - boss.global_position.z)
			var dir_out: Vector3 = from_b.normalized() if from_b.length_squared() > 0.05 else Vector3(0.0, 0.0, 1.0)
			# 尽量把玩家保持在十字路口开阔主干道（避免把 Boss 引到建筑边缘）
			var street_bounds := Rect2(-7.0, -5.0, 11.5, 11.5)
			var raw_tp: Vector3 = boss.global_position + dir_out * desired_dist
			var target_pos := Vector3(clampf(raw_tp.x, street_bounds.position.x, street_bounds.end.x), Tuning.BLOCK_ROAD_Y, clampf(raw_tp.z, street_bounds.position.y, street_bounds.end.y))
			if Vector2(target_pos.x - boss.global_position.x, target_pos.z - boss.global_position.z).length() < desired_dist - 1.5:
				raw_tp = boss.global_position - dir_out * desired_dist
				target_pos = Vector3(clampf(raw_tp.x, street_bounds.position.x, street_bounds.end.x), Tuning.BLOCK_ROAD_Y, clampf(raw_tp.z, street_bounds.position.y, street_bounds.end.y))
			var to_target := Vector3(target_pos.x - player.global_position.x, 0.0, target_pos.z - player.global_position.z)
			var d_now: float = from_b.length()
			var can_kite: bool = boss.attacks.stage == NailongStand.Stage.IDLE or boss.attacks.stage == NailongStand.Stage.RECOVERY or boss.attacks.stage == NailongStand.Stage.INTERLUDE
			if can_kite and absf(d_now - desired_dist) > 1.0 and to_target.length() > 0.5:
				player.external_move_dir = to_target.normalized()
			# 若演示时间较长仍缺个别随机未抽中的招式，提高该招陈旧度权重
			_p1_nudge_timer += delta
			if _p1_nudge_timer > 18.0 and boss.attacks.stage == NailongStand.Stage.IDLE:
				boss.attacks._move_staleness[missing] = 30
		if _all_p1_moves_captured() and boss.attacks.current.is_empty():
			boss.demo_hp_floor = 0
			boss.take_damage(boss.max_hp / 3 + 10)
	elif boss.phase == 2:
		if phase_age > 4 and not seen.has("milk_police"):
			_event("milk_police")
		var target_forms: int = 9 if mode == "nailong" else 4
		if boss.form >= 0 and is_instance_valid(boss.phase2_moves) and is_instance_valid(boss.wheel):
			var cur_id: String = NailongWheel.IDS[boss.form]
			# 深度思考期间轻微侧移，展示速度预判泡泡效果
			if cur_id == "sikao" and boss.phase2_moves.stage == NailongPhase2.Stage.WINDUP:
				player.external_move_dir = Vector3(1.0, 0.0, 0.0)
			var cur_done: bool = _p2_form_shots_done.has("p2_%s_windup" % cur_id) and _p2_form_shots_done.has("p2_%s_active" % cur_id)
			if cur_done and not boss.wheel.spinning:
				_p2_form_done_timer += delta
				if _p2_form_done_timer >= 0.55:
					if _p2_count >= target_forms:
						boss.phase2_moves.reset_to_idle(99.0)
						boss.form_age = 99.0
						boss.demo_hp_floor = 0
						boss.take_damage(boss.max_hp)
					else:
						# 本形态两张图已截完，推进轮盘转到下一个形态（顺序 0..8）
						boss.wheel.forced_target = _p2_count % 9
						boss.wheel.age = boss.wheel.interval
						_p2_form_done_timer = 0.0
		elif _p2_count >= target_forms and boss.form_age > Tuning.NAILONG_AUTOPLAY_FORM_HOLD:
			boss.demo_hp_floor = 0
			boss.take_damage(boss.max_hp)
	elif boss.phase == 3:
		if is_instance_valid(boss.family_combos):
			var fc: NailongFamilyCombos = boss.family_combos
			# 奶瓶喂奶期间等回血一跳后模拟玩家打爆奶瓶以展示打断硬直
			if fc.current == "bottle_feed" and fc.stage == NailongFamilyCombos.Stage.ACTIVE and fc.stage_timer >= 0.95 and not _p3_bottle_break_done and is_instance_valid(fc.active_bottle):
				_p3_bottle_break_done = true
				fc.active_bottle.take_damage(999)
			# 有序驱动三阶段所有待展示的连携技，确保每招截取 蓄力预警 + 出招 两图
			if boss.transition <= 0.0 and fc.stage == NailongFamilyCombos.Stage.IDLE:
				if not _p3_queue.is_empty():
					var next_c: String = _p3_queue.pop_front()
					# 保持战斗在开阔十字路口视野中央
					boss.global_position = Vector3(2.0, Tuning.BLOCK_ROAD_Y, -1.5)
					player.global_position = Vector3(0.0, Tuning.BLOCK_ROAD_Y, 4.5)
					fc.begin(next_c)
				elif _p3_all_combos_done():
					boss.demo_hp_floor = 0
					boss.take_damage(Tuning.NAILONG_AUTOPLAY_DAMAGE)


func _p3_all_combos_done() -> bool:
	if mode != "nailong":
		return _p3_queue.is_empty()
	for cid: String in NailongFamilyCombos.ALL_COMBOS:
		if not _p3_combo_shots_done.has("combo_%s_windup" % cid) or not _p3_combo_shots_done.has("combo_%s_active" % cid):
			return false
	return true


func _family_seen() -> int:
	var count := 0
	for id: String in NailongFamilyCombos.ALL_COMBOS:
		if seen.has("combo_" + id):
			count += 1
	return count


func _finish_choice() -> void:
	await get_tree().create_timer(2, true, false, true).timeout
	if mode == "nailong_reject":
		boss.choice.choose_accept_zero()
	else:
		boss.choice.choose_rewind()
	selected = true
	reward_age = 0
	await get_tree().create_timer(4).timeout
	_event("player_wheel" if mode == "nailong_reject" else "zodiac_pet")
	if mode == "nailong_reject":
		await get_tree().create_timer(19).timeout
		_event("player_wheel_second_spin")


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures += 1
		push_error("[Nailong] FAIL " + label)
		get_tree().quit(1)
	else:
		print("[Nailong] PASS ", label)


func _finish() -> void:
	if _failures > 0:
		push_error("[Nailong] FAILED checks=" + str(_failures))
		get_tree().quit(1)
		return
	var avg_fps: float = float(_frame_count) / maxf(elapsed, 0.1)
	print("[Nailong] COMPLETE mode=%s elapsed=%.1f fps=%.1f evidence=%d shots=%d" % [mode, elapsed, avg_fps, seen.size(), shots.size()])
	var report := {
		"mode": mode,
		"elapsed": elapsed,
		"avg_fps": snappedf(avg_fps, 0.1),
		"evidence": seen.keys(),
		"screenshots": shots.keys(),
		"complete": true,
	}
	var file := FileAccess.open(directory.path_join("results.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	get_tree().quit(0)
