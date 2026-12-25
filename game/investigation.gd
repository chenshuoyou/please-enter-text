extends Node

# 通缉等级中枢（Autoload: Investigation，沿用全局名以兼容所有既有引用）：
# - 通缉等级从 Lv.1 开始无限递增，无上限
# - 进度来源：破坏动静（noise）+ 消灭警察/Boss + 监控/探照灯目击 + 自然增长
# - 砸碎监控摄像头让当前通缉进度倒退一点（不能降级）
# - 前六级每级选卡，之后隔级选卡；击杀和破坏另计经验
# - 记者跟拍 ×1.5 / 新闻采访车 ×2.0（叠加封顶 ×2.5）
# - 支持 --fast-wanted（增速 ×4）

signal progress_changed(wanted_level: int, level_ratio: float, is_filling: bool)
signal wanted_level_up(new_level: int)
signal stage_completed(completed_stage: int)
signal dispatch_countdown_changed(seconds_left: float, active: bool)
signal first_dispatch_ready()
signal location_locked_changed(locked: bool)

var player_hidden: bool = false # 隐士牌：主角隐身，警察看不见也追不到
var wanted_level: int = 1
var max_wanted_level: int = 1
var completed_stages: int = 1
var level_progress: float = 0.0
var location_locked: bool = true
var searchlight_active: bool = false
var fast_wanted: bool = false
var fast_investigation: bool = false

var dispatch_countdown: float = 0.0
var dispatch_countdown_active: bool = false
var first_dispatch_arrived: bool = true

var last_known_player_pos: Vector3 = Vector3.ZERO
var has_known_player_pos: bool = false
var last_noise_pos: Vector3 = Vector3.ZERO
var has_noise_pos: bool = false

var is_filling_recently: bool = false
var media_boost_mult: float = 1.0
var reporter_filming_active: bool = false
var news_van_boost_active: bool = false
var _fill_pulse_timer: float = 0.0
var _passive_emit_timer: float = 0.0
var _sight_pending_amount: float = 0.0
var _sight_budget: float = 0.0
var choice_xp := 0
var choice_xp_cost := Tuning.CHOICE_FIRST_XP
var _earned_xp := 0
var _damage_bins := PackedInt64Array()
var _damage_sum := 0
var _damage_cursor := 0
var _sample_age := 0.0
var _damage_clock := 0.0
var _paused: bool = false


func _ready() -> void:
	if not RunState.noise_made.is_connected(_on_noise_made):
		RunState.noise_made.connect(_on_noise_made)
	if not RunState.camera_destroyed.is_connected(_on_camera_destroyed):
		RunState.camera_destroyed.connect(_on_camera_destroyed)


func _exit_tree() -> void:
	if RunState.noise_made.is_connected(_on_noise_made):
		RunState.noise_made.disconnect(_on_noise_made)
	if RunState.camera_destroyed.is_connected(_on_camera_destroyed):
		RunState.camera_destroyed.disconnect(_on_camera_destroyed)


func reset_for_run(initial_search_pos: Vector3 = Vector3.ZERO) -> void:
	player_hidden = false
	wanted_level = 1
	choice_xp = 0
	choice_xp_cost = Tuning.CHOICE_FIRST_XP
	_earned_xp = 0
	_damage_bins.resize(Tuning.POLICE_DPS_WINDOW)
	_damage_bins.fill(0)
	_damage_sum = 0
	_damage_cursor = 0
	_sample_age = 0.0
	_damage_clock = 0.0
	max_wanted_level = 1
	level_cap = 9999
	completed_stages = 1
	level_progress = 0.0
	location_locked = true
	searchlight_active = false
	fast_wanted = false
	fast_investigation = false
	dispatch_countdown = 0.0
	dispatch_countdown_active = false
	first_dispatch_arrived = true
	last_known_player_pos = initial_search_pos
	has_known_player_pos = true
	last_noise_pos = initial_search_pos
	has_noise_pos = false
	is_filling_recently = false
	media_boost_mult = 1.0
	reporter_filming_active = false
	news_van_boost_active = false
	_fill_pulse_timer = 0.0
	_passive_emit_timer = 0.0
	_sight_pending_amount = 0.0
	_sight_budget = Tuning.WANTED_SIGHT_RATE_CAP * 0.15
	_paused = false
	progress_changed.emit(wanted_level, 0.0, false)
	dispatch_countdown_changed.emit(0.0, false)
	location_locked_changed.emit(true)


var level_cap: int = 9999


## 画中世界：带着上一幅画的通缉等级进来，太低就抬到这一关的起点，升到封顶就不再涨
func begin_stage(snap: Dictionary, floor_lv: int, cap_lv: int) -> void:
	if not snap.is_empty():
		restore_snapshot(snap)
	else:
		_earned_xp = _total_choice_xp()
	level_cap = maxi(cap_lv, 1)
	wanted_level = clampi(wanted_level, floor_lv, level_cap)
	max_wanted_level = maxi(max_wanted_level, wanted_level)
	completed_stages = wanted_level
	level_progress = 0.0
	progress_changed.emit(wanted_level, 0.0, false)


func set_paused(paused: bool) -> void:
	_paused = paused


func reset_for_zeroing() -> void:
	# 高等数学归零：通缉等级回开局 Lv.1（保留 fast_wanted 调试开关）
	wanted_level = 1
	completed_stages = 1
	level_progress = 0.0
	progress_changed.emit(wanted_level, 0.0, false)


func capture_snapshot() -> Dictionary:
	return {
		"wanted_level": wanted_level,
		"max_wanted_level": max_wanted_level,
		"completed_stages": completed_stages,
		"level_progress": level_progress,
		"choice_xp": choice_xp,
		"choice_xp_cost": choice_xp_cost,
	}


func restore_snapshot(snap: Dictionary) -> void:
	choice_xp = int(snap.get("choice_xp", choice_xp))
	choice_xp_cost = int(snap.get("choice_xp_cost", choice_xp_cost))
	_earned_xp = _total_choice_xp()
	wanted_level = maxi(1, int(snap.get("wanted_level", 1)))
	max_wanted_level = maxi(wanted_level, int(snap.get("max_wanted_level", wanted_level)))
	completed_stages = maxi(1, int(snap.get("completed_stages", wanted_level)))
	level_progress = maxf(0.0, float(snap.get("level_progress", 0.0)))
	progress_changed.emit(wanted_level, get_level_ratio(), false)


func get_level_cost(lv: int = -1) -> float:
	var use_lv: int = wanted_level if lv <= 0 else lv
	var cost: float
	if use_lv < Tuning.WANTED_COST_T2_START_LV:
		cost = Tuning.WANTED_COST_T1_BASE + float(maxi(use_lv - 1, 0)) * Tuning.WANTED_COST_T1_STEP
	elif use_lv < Tuning.WANTED_COST_T3_START_LV:
		cost = Tuning.WANTED_COST_T2_BASE + float(use_lv - Tuning.WANTED_COST_T2_START_LV) * Tuning.WANTED_COST_T2_STEP
	else:
		cost = Tuning.WANTED_COST_T3_BASE + float(use_lv - Tuning.WANTED_COST_T3_START_LV) * Tuning.WANTED_COST_T3_STEP
	return maxf(cost, 10.0)


func get_level_ratio() -> float:
	var cost: float = get_level_cost(wanted_level)
	return clampf(level_progress / cost, 0.0, 1.0)


func get_stage_ratio() -> float:
	return get_level_ratio()


func record_police_damage(amount: int) -> void:
	if not _damage_bins.is_empty():
		_damage_bins[_damage_cursor] += amount
		_damage_sum += amount


func boss_dps(kind: String) -> float:
	if StageRun.active and StageRun.duel_dps > 0.0 and not kind in ["装甲车", "直升机", "机甲"]:
		# 打过一场单挑了：按那场的真实输出来，手慢的不会磨到天荒地老，手快的也不会几下秒掉
		var usual: float = maxf(float(ExtraBosses.get_def(kind).get("focus_dps", Tuning.BOSS_FOCUS_DPS_PER_LEVEL.get(kind, 2.0))), 1.5) * maxi(1, wanted_level)
		return clampf(StageRun.duel_dps * StageRun.growth(), usual * 0.5, usual * 9.0)
	var active := 0
	for amount in _damage_bins:
		if amount > 0:
			active += 1
	var sparse := active < Tuning.BOSS_FOCUS_MIN_BINS
	if kind == "耄耋" and _damage_sum < Tuning.MAODIE_MAX_HP * Tuning.BOSS_MIN_SAMPLE_BARS:
		sparse = true
	var focus: float = float(ExtraBosses.get_def(kind).get("focus_dps", Tuning.BOSS_FOCUS_DPS_PER_LEVEL.get(kind, 0.0)))
	if focus > 0.0 and sparse:
		return focus * maxi(1, wanted_level)
	if active < Tuning.BOSS_MIN_DAMAGE_BINS or _sample_age <= 0.0:
		return Tuning.POLICE_EXPECTED_DPS_PER_LEVEL * maxi(1, wanted_level)
	# 打小兵的输出常低于打首领的爆发，所以按等级保底，免得首领几下就没
	return maxf(boss_dps_capped(_damage_sum / _sample_age, wanted_level), focus * maxi(1, wanted_level))


func boss_expected_dps(lv: int) -> float:
	var pts: Array = Tuning.BOSS_EXPECTED_DPS
	for i: int in range(1, pts.size()):
		if lv <= pts[i].x or i == pts.size() - 1:
			var a: Vector2 = pts[i - 1]
			var b: Vector2 = pts[i]
			return maxf(a.y, a.y + (b.y - a.y) * (lv - a.x) / (b.x - a.x))
	return 0.0


## 玩家比同级正常水平强多少，首领就能打得多快；但不会快过目标秒数的下限
func boss_dps_capped(real_dps: float, lv: int) -> float:
	if StageRun.active: # 单挑时没有成群的警察垫伤害，打一群人测出来的输出要打折，不然关底血厚得离谱
		return maxf(minf(real_dps, boss_expected_dps(lv) * 1.15), real_dps * 0.3)
	return maxf(minf(real_dps, boss_expected_dps(lv) * Tuning.BOSS_DPS_FOLLOW_CAP), real_dps * Tuning.BOSS_MIN_TARGET_RATIO)


func boss_hp(kind: String, base: int, level_mult := 1.0, repeat_mult := 1.0, dps := -1.0) -> int:
	var output := boss_dps(kind) if dps < 0 else dps
	var target := output * float(ExtraBosses.get_def(kind).get("target_sec", Tuning.BOSS_TARGET_SEC.get(kind, 45.0)))
	return roundi(minf(base * Tuning.BOSS_HP_CAP * maxf(1.0, StageRun.hp_rule()), maxf(base * level_mult, target) * repeat_mult))


func police_follow_mult(dps: float, lv: int) -> float:
	var expected := Tuning.POLICE_EXPECTED_DPS_PER_LEVEL * maxi(1, lv)
	return minf(Tuning.BUFF_FOLLOW_CAP, pow(clampf(dps / expected, 1.0, Tuning.POLICE_DPS_CAP), Tuning.POLICE_DPS_POWER))


func get_police_hp_mult() -> float:
	var d := float(clampi(wanted_level, 1, Tuning.POLICE_CURVE_END) - 1)
	var base := 1.0 + Tuning.POLICE_HP_LINEAR_PER_LV * d + Tuning.POLICE_HP_QUAD_PER_LV * d * d
	var extra := wanted_level - Tuning.POLICE_CURVE_END
	if wanted_level <= Tuning.UPT_EARLY_HP.size():
		base *= Tuning.UPT_EARLY_HP[maxi(wanted_level, 1) - 1]
	if extra <= 0:
		return base
	var dps := float(_damage_sum) / Tuning.POLICE_DPS_WINDOW
	return base * pow(Tuning.POLICE_LATE_HP, extra) * police_follow_mult(dps, wanted_level)


func get_police_damage_mult() -> float:
	var d := float(clampi(wanted_level, 1, Tuning.POLICE_CURVE_END) - 1)
	var base := 1.0 + Tuning.POLICE_DMG_LINEAR_PER_LV * d
	return base * pow(Tuning.POLICE_LATE_DAMAGE, maxi(0, wanted_level - Tuning.POLICE_CURVE_END))


func get_police_cap() -> int:
	if StageRun.active:
		return StageRun.police_cap()
	return mini(
		Tuning.POLICE_MAX_COUNT_CAP,
		Tuning.POLICE_BASE_MAX_COUNT + int(floorf(float(maxi(wanted_level - 1, 0)) * Tuning.POLICE_MAX_COUNT_PER_LEVEL_F))
	)


func set_media_boost(reporter_filming: bool, near_news_van: bool) -> float:
	reporter_filming_active = reporter_filming
	news_van_boost_active = near_news_van
	var mult: float = 1.0
	if reporter_filming:
		mult *= Tuning.REPORTER_WANTED_MULT
	if near_news_van:
		mult *= Tuning.NEWS_VAN_WANTED_MULT
	media_boost_mult = minf(mult, Tuning.MEDIA_WANTED_MULT_CAP)
	return media_boost_mult


func get_media_boost_mult() -> float:
	return media_boost_mult


func get_base_caught_keep_ratio() -> float:
	return clampf(Tuning.CAUGHT_KEEP_RATIO, 0.0, 1.0)


func is_player_globally_tracked() -> bool:
	return (location_locked or searchlight_active) and not player_hidden


func set_searchlight_active(active: bool) -> void:
	if searchlight_active == active:
		return
	searchlight_active = active
	location_locked_changed.emit(is_player_globally_tracked())


func regress_stages(_stages_count: int) -> void:
	# M4-1：打掉 Boss 不再倒退等级，保留空接口防旧调用报错
	pass


func get_search_target(fallback: Vector3 = Vector3.ZERO) -> Vector3:
	if has_known_player_pos:
		return last_known_player_pos
	if has_noise_pos:
		return last_noise_pos
	return fallback


func add_kill_progress(kill_key: String) -> void:
	var score: float = 0.0
	match kill_key:
		"guard":
			score = Tuning.WANTED_KILL_SCORE_GUARD
		"patrol":
			score = Tuning.WANTED_KILL_SCORE_PATROL
		"dog":
			score = Tuning.WANTED_KILL_SCORE_DOG
		"muscle_dog":
			score = Tuning.WANTED_KILL_SCORE_SWAT
		"swat":
			score = Tuning.WANTED_KILL_SCORE_SWAT
		"riot":
			score = Tuning.WANTED_KILL_SCORE_RIOT
		"moto":
			score = Tuning.TROOP_MOTO_WANTED_SCORE
		"ram":
			score = Tuning.TROOP_RAM_WANTED_SCORE
		"sniper":
			score = Tuning.TROOP_SNIPER_WANTED_SCORE
		"medic":
			score = Tuning.TROOP_MEDIC_WANTED_SCORE
		"bombtech":
			score = Tuning.TROOP_BOMBTECH_WANTED_SCORE
		"plain":
			score = Tuning.TROOP_PLAIN_WANTED_SCORE
		"ticket":
			score = Tuning.TROOP_TICKET_WANTED_SCORE
		"gas":
			score = Tuning.TROOP_GAS_WANTED_SCORE
		"handler":
			score = Tuning.TROOP_HANDLER_WANTED_SCORE
		"drone":
			score = Tuning.TROOP_DRONE_WANTED_SCORE
		"water_truck":
			score = Tuning.TROOP_WATER_WANTED_SCORE
		"tank":
			score = Tuning.WANTED_KILL_SCORE_TANK
		"heli":
			score = Tuning.WANTED_KILL_SCORE_HELI
		"mech":
			score = Tuning.WANTED_KILL_SCORE_MECH
	if score > 0.0:
		add_progress(score)


func add_progress(amount: float, trigger_pulse: bool = true, emit_signal: bool = true) -> void:
	if amount <= 0.0 or _paused:
		return
	if not RunState.run_active or RunState.run_ended:
		return

	var rate_mult: float = 1.0
	if RunState.build != null:
		rate_mult = RunState.build.get_investigation_rate_mult()

	if fast_wanted or fast_investigation:
		rate_mult *= Tuning.WANTED_FAST_MULT

	if media_boost_mult > 1.001:
		rate_mult *= media_boost_mult

	if RunState.zero_awakening_timer > 0.0:
		rate_mult *= 2.0

	level_progress += amount * rate_mult
	if wanted_level >= level_cap:
		level_progress = minf(level_progress, get_level_cost(wanted_level) * 0.999)
	if trigger_pulse:
		_fill_pulse_timer = 0.35
		is_filling_recently = true

	var leveled_up: bool = false
	var safety: int = 0
	while level_progress >= get_level_cost(wanted_level) and wanted_level < level_cap and safety < 20:
		level_progress -= get_level_cost(wanted_level)
		wanted_level += 1
		max_wanted_level = maxi(max_wanted_level, wanted_level)
		completed_stages = wanted_level
		safety += 1
		leveled_up = true
		_handle_level_up(wanted_level)

	if emit_signal or leveled_up:
		progress_changed.emit(wanted_level, get_level_ratio(), is_filling_recently)


func report_player_seen(player_pos: Vector3, rate_per_sec: float, delta: float, bypass_sight_cap: bool = false) -> void:
	if _paused or not RunState.run_active or RunState.run_ended:
		return
	last_known_player_pos = player_pos
	has_known_player_pos = true
	if rate_per_sec > 0.0 and delta > 0.0:
		if bypass_sight_cap:
			add_progress(rate_per_sec * delta)
		else:
			_sight_pending_amount += rate_per_sec * delta


func report_player_position(player_pos: Vector3) -> void:
	last_known_player_pos = player_pos
	has_known_player_pos = true


func get_next_unlock_hint() -> String:
	if wanted_level > Tuning.CHOICE_EARLY_END:
		return "经验 %d%% · %s" % [int(100.0 * choice_xp / xp_need()), _unlock_hint()]
	return _unlock_hint()


func _unlock_hint() -> String:
	if wanted_level < Tuning.WANTED_UNLOCK_PATROL:
		return "Lv.%d 解锁巡警" % Tuning.WANTED_UNLOCK_PATROL
	if wanted_level < Tuning.WANTED_UNLOCK_DOG:
		return "Lv.%d 解锁警犬/记者" % Tuning.WANTED_UNLOCK_DOG
	if wanted_level < Tuning.WANTED_UNLOCK_SWAT:
		return "Lv.%d 解锁特警" % Tuning.WANTED_UNLOCK_SWAT
	if wanted_level < Tuning.WANTED_UNLOCK_RIOT:
		return "Lv.%d 解锁防暴队" % Tuning.WANTED_UNLOCK_RIOT
	if wanted_level < Tuning.WANTED_BOSS_TANK_LEVEL:
		return "Lv.%d 装甲车 Boss" % Tuning.WANTED_BOSS_TANK_LEVEL
	if wanted_level < Tuning.WANTED_BOSS_HELI_LEVEL:
		return "Lv.%d 直升机 Boss" % Tuning.WANTED_BOSS_HELI_LEVEL
	if wanted_level < Tuning.WANTED_BOSS_MECH_LEVEL:
		return "Lv.%d 警用机甲 Boss" % Tuning.WANTED_BOSS_MECH_LEVEL
	return "全兵种已出动 · 无限递增中"


func grants_choice(lv: int) -> bool:
	return lv <= Tuning.CHOICE_EARLY_END or (lv - Tuning.CHOICE_EARLY_END) % Tuning.CHOICE_LEVEL_STEP == 0


func _total_choice_xp() -> int:
	return RunState.total_kills * Tuning.CHOICE_KILL_XP + RunState.items_broken * Tuning.CHOICE_BREAK_XP


## 下一次选强化要攒多少（女祭司会让它变贵）
func xp_need() -> int:
	return ceili(float(choice_xp_cost) * FateRuntime.xp_cost_mult())


func _update_choice_xp() -> void:
	var total := _total_choice_xp()
	choice_xp += maxi(0, total - _earned_xp)
	_earned_xp = total
	while choice_xp >= xp_need() and RunState.build != null:
		choice_xp -= xp_need()
		choice_xp_cost = ceili(choice_xp_cost * Tuning.CHOICE_XP_GROWTH)
		RunState.build.request_item_choice("击杀与破坏 · 经验升级")


func _handle_level_up(new_lv: int) -> void:
	SFX.play("siren")
	wanted_level_up.emit(new_lv)
	stage_completed.emit(new_lv)
	if RunState.build != null and grants_choice(new_lv):
		RunState.build.request_item_choice("通缉升级 · Lv.%d" % new_lv)


func _on_noise_made(amount: float, world_pos: Vector3) -> void:
	if _paused or not RunState.run_active or RunState.run_ended:
		return
	last_noise_pos = world_pos
	has_noise_pos = true
	add_progress(amount * Tuning.WANTED_NOISE_TO_PROGRESS)


func _on_camera_destroyed(pos: Vector3) -> void:
	if _paused or not RunState.run_active or RunState.run_ended:
		return
	var prev: float = level_progress
	level_progress = maxf(0.0, level_progress - Tuning.WANTED_CAMERA_DESTROY_REDUCE)
	if not is_equal_approx(prev, level_progress):
		progress_changed.emit(wanted_level, get_level_ratio(), false)
	FX.spawn_popup(pos + Vector3(0.0, 0.25, 0.0), "通缉进度倒退!", true, Palette.EXIT_GLOW)


func _process(delta: float) -> void:
	if _paused or not RunState.run_active or RunState.run_ended:
		return

	_update_choice_xp()
	_sample_age = minf(Tuning.POLICE_DPS_WINDOW, _sample_age + delta)
	_damage_clock += delta
	while _damage_clock >= 1.0 and not _damage_bins.is_empty():
		_damage_clock -= 1.0
		_damage_cursor = (_damage_cursor + 1) % _damage_bins.size()
		_damage_sum -= _damage_bins[_damage_cursor]
		_damage_bins[_damage_cursor] = 0

	if _fill_pulse_timer > 0.0:
		_fill_pulse_timer = maxf(0.0, _fill_pulse_timer - delta)
		if _fill_pulse_timer <= 0.0:
			is_filling_recently = false
			progress_changed.emit(wanted_level, get_level_ratio(), false)

	_sight_budget = minf(_sight_budget + Tuning.WANTED_SIGHT_RATE_CAP * delta, Tuning.WANTED_SIGHT_RATE_CAP * 0.20)
	if _sight_pending_amount > 0.0:
		var sight_grant: float = minf(_sight_pending_amount, _sight_budget)
		_sight_budget = maxf(0.0, _sight_budget - sight_grant)
		_sight_pending_amount = 0.0
		if sight_grant > 0.0:
			add_progress(sight_grant)

	_passive_emit_timer += delta
	var should_emit: bool = _passive_emit_timer >= 0.20
	if should_emit:
		_passive_emit_timer = 0.0
	add_progress(Tuning.WANTED_PASSIVE_RATE * delta, false, should_emit)
