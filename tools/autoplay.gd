extends Node

const PlayerVehicleScript = preload("res://player/player_vehicle.gd")

# M4-1 开放大地图生存肉鸽自动演示与自检脚本（命令行 -- --autoplay 启动）：
# - 支持 --seed=数字、--fast-wanted、--shot=目录，最长运行 240 秒（超时强制被捕结算）
# - 行为：中央十字路口出发 -> 优先前往最近加油站砸/炸油泵 -> 在 3×3 开放城市各栋楼间游走破坏、
#         击杀警察/弹反子弹/扔炸弹/冲撞、拾取地面钱/碎卡/补给、通缉升级自动三选一道具
# - 8 张里程碑截图：
#   01_overview.png / 02_kill.png / 03_drops.png / 04_level_up.png /
#   05_gas_station.png / 06_crowd.png / 07_boss.png / 08_result.png
# - 每 10 秒打印：用时、通缉等级和进度、消灭数、场上警察数（按兵种）、倍率、玩家血量、帧率、最近一次导航烘焙耗时和块名

enum SurvivalPhase {
	TO_GAS_STATION = 0,
	ROAM_CITY = 1,
}

var _mode: String = "survival"
var _player: Player = null
var _world: Node = null
var _police_director: PoliceDirector = null
var _building_lifecycle: BuildingLifecycle = null
var _news_director: NewsDirector = null
var _item_choice_ui: ItemChoiceUI = null
var _nav_agent: NavigationAgent3D = null
var _shot_dir: String = ""
var _start_usec: int = 0
var _last_real_usec: int = 0

var _exiting: bool = false
var _phase: int = SurvivalPhase.TO_GAS_STATION
var _gas_station_rec: Dictionary = {}
var _gas_station_stay_timer: float = 0.0
var _target_building_rec: Dictionary = {}
var _target_building_timer: float = 0.0
var _visited_buildings: Dictionary = {}

# 8 张截图状态标记
var _shot_01_overview: bool = false
var _shot_02_kill: bool = false
var _shot_03_drops: bool = false
var _shot_04_level_up: bool = false
var _shot_05_gas_station: bool = false
var _shot_07_boss: bool = false
var _shot_08_result: bool = false
var _best_crowd_count: int = 0
var _item_choice_handling: bool = false

# M4-2 --autoplay=collapse 专用状态与 10 张截图标记
var _c_shot_01_start: bool = false
var _c_shot_02_pillar: bool = false
var _c_shot_03_warning: bool = false
var _c_shot_04_collapse: bool = false
var _c_shot_05_rubble: bool = false
var _c_shot_06_stamp: bool = false
var _c_shot_07_construction: bool = false
var _c_shot_08_rebuilt: bool = false
var _c_shot_09_news: bool = false
var _c_target_building_id: String = ""
var _c_watch_building_id: String = ""
var _c_watch_bounds: Rect2 = Rect2()
var _c_flee_timer: float = 0.0
var _c_flee_target: Vector3 = Vector3.ZERO
var _c_news_view_timer: float = 0.0
var _c_post_all_shots_timer: float = 0.0

# M4-3 --autoplay=weapons 专用状态与截图标记
var _w_all_weapons: bool = false
var _w_force_evolve: bool = false
var _w_swap_timer: float = 0.0
var _w_swap_round: int = 0
var _w_shot_weapons: Dictionary = {} # weapon_id -> true
var _w_shot_evolve_choice: bool = false
var _w_shot_evolved: bool = false
var _w_shot_hud_weapons: bool = false
var _w_has_evolved: bool = false
var _w_evolved_weapon_ids: Dictionary = {}
var _w_post_all_shots_timer: float = 0.0

# 平衡 1 --autoplay=balance 专用状态、统计与 5 张截图标记
var _b_give_fish: bool = false
var _b_shot_telegraph: bool = false
var _b_shot_perfect_dodge: bool = false
var _b_shot_super_armor: bool = false
var _b_shot_fish_crit: bool = false
var _b_hits_taken: int = 0
var _b_damage_taken: int = 0
var _b_fish_crits: int = 0
var _b_wanted_at_120s: int = -1
var _b_super_armor_by_tier: Dictionary = {
	"guard": 0,
	"patrol": 0,
	"dog": 0,
	"swat": 0,
	"riot": 0,
}
var _b_random_dash_timer: float = 4.0
var _b_summary_printed: bool = false

# 平衡 2 --autoplay=dodge 闪避技能树与混抽自检
var _d_branch: String = ""
var _d_pick_test: bool = false
var _d_node_triggers: Dictionary = {} # node_id -> int
var _d_node_shots: Dictionary = {} # node_id -> true
var _d_shot_choice: bool = false
var _d_choice_count: int = 0
var _d_choice_max_dodge_violated: int = 0
var _d_guarantee_hits: Dictionary = {} # offer_num -> bool
var _d_summary_printed: bool = false
var _d_air_bomb_cd: float = 10.0

# 平衡 3 --autoplay=enemy3 敌人成长曲线、4 种反冲刺行为、记者/采访车、肌肉狗自检
var _e3_force_spawn: Array[String] = []
var _e3_force_spawn_done: bool = false
var _e3_riot_counter_triggers: int = 0
var _e3_riot_counter_hits: int = 0
var _e3_net_aims: int = 0
var _e3_net_shots: int = 0
var _e3_net_hits: int = 0
var _e3_molotov_throws: int = 0
var _e3_molotov_hits: int = 0
var _e3_dog_pounce_triggers: int = 0
var _e3_dog_pounce_hits: int = 0
var _e3_muscle_dog_transforms: int = 0
var _e3_minute_hits: Array[int] = [0, 0, 0, 0, 0]
var _e3_minute_dmg: Array[int] = [0, 0, 0, 0, 0]
var _e3_dmg_by_source: Dictionary = {}
var _e3_death_time: float = -1.0
var _e3_death_cause: String = "survived"
var _e3_shots: Dictionary = {}
var _e3_summary_printed: bool = false
var _e3_probe_timer: float = 0.0

# 耄耋 Boss 战自动演示（--autoplay=maodie）
var _md_betrayal_triggered: bool = false
var _md_boss: MaodieBoss = null
var _md_boss_bound: bool = false
var _md_shots: Dictionary = {}
var _md_p1_seen: Dictionary = {}
var _md_p2_seen: Dictionary = {}
var _md_victory_done: bool = false
var _md_summary_printed: bool = false
var _md_orbit_sign: float = 1.0
var _md_orbit_switch_timer: float = 2.6

# 第一步新建筑自检（--autoplay=campus）
var _camp_step: int = 0
var _camp_timer: float = 0.0
var _camp_lib: Dictionary = {}
var _camp_sch: Dictionary = {}
var _camp_collapsed: bool = false

# 第二步课本 Boss 自动演示（--autoplay=textbook_math / textbook_physics）
var _tb_book_type: String = "math"
var _tb_spawned: bool = false
var _tb_boss: TextbookBoss = null
var _tb_shots: Dictionary = {}
var _tb_p1_seen: Dictionary = {}
var _tb_p2_seen: Dictionary = {}
var _tb_sages_seen: Dictionary = {}
var _tb_zero_tested_rewind: bool = false
var _tb_poincare_handling: bool = false
var _tb_victory_done: bool = false
var _tb_gift_chosen: bool = false
var _tb_summary_printed: bool = false
var _tb_orbit_sign: float = 1.0
var _tb_orbit_switch_timer: float = 2.4

# 玩家开车 + 跳车当炸弹自动演示（--autoplay=drive）
var _drv_stage: int = 0 # 0=找车上车 1=撞警察 2=撞石膏墙 3=高速跳车炸弹 4=上第二辆车撞到车爆 5=收尾
var _drv_stage_timer: float = 0.0
var _drv_shots: Dictionary = {}
var _drv_cop_hits: int = 0
var _drv_wall_hits: int = 0
var _drv_bomb_detonated: bool = false
var _drv_wrecked: bool = false
var _drv_summary_printed: bool = false
var _drv_target_car: Breakable = null
var _drv_first_car_id: int = 0
var _drv_target_wall: Node3D = null
var _drv_reverse_timer: float = 0.0
var _drv_bail_runup_timer: float = 0.0
var _drv_last_car_pos: Vector3 = Vector3.ZERO
var _drv_stuck_car_timer: float = 0.0
var _drv_spawned_cops: bool = false
var _drv_enter_wait_timer: float = 0.0
var _drv_wreck_ram_back: bool = false
var _drv_wreck_ram_timer: float = 0.0
var _drv_impact_logs: Array[String] = []

# 警用机甲 Boss 自动演示（--autoplay=mech）
var _mc_spawned: bool = false
var _mc_mech: PoliceMech = null
var _mc_dropship: MechDropship = null
var _mc_shots: Dictionary = {}
var _mc_cable_cut: bool = false
var _mc_armor_breaks: int = 0
var _mc_parry_count: int = 0
var _mc_move_counts: Dictionary = {
	"jump_slam": 0,
	"rocket_punch": 0,
	"gatling_sweep": 0,
	"missile_barrage": 0,
	"megaphone": 0,
}
var _mc_min_fps: float = 9999.0
var _mc_victory_done: bool = false
var _mc_victory_timer: float = 0.0
var _mc_summary_printed: bool = false
var _mc_orbit_sign: float = 1.0
var _mc_orbit_switch_timer: float = 2.5
var _mc_want_cut_cable: bool = false
var _mc_carried_shot_time: float = -1.0
var _mc_bomb_throw_cd: float = 0.0
var _mc_last_shot_msec: int = 0

# 24 张 Joker 梗卡自动演示与验收（--autoplay=memes）
var _memes_setup_done: bool = false
var _memes_setup_started: bool = false
var _memes_combat_elapsed: float = 0.0
var _memes_shots: Dictionary = {}
var _memes_emo_pause_timer: float = 0.0
var _memes_emo_pause_done: bool = false
var _memes_emo_shot_taken: bool = false
var _memes_edge_checked_milk: bool = false
var _memes_edge_checked_fire: bool = false
var _memes_edge_checked_gorilla: bool = false
var _memes_edge_checked_wont_play: bool = false
var _memes_edge_checked_muyu_revive: bool = false
var _memes_edge_checked_bangbu: bool = false
var _memes_edge_checked_antman_car: bool = false
var _memes_summary_printed: bool = false
var _memes_fps_min: float = 9999.0
var _memes_fps_sum: float = 0.0
var _memes_fps_cnt: int = 0

# 定时日志与导航/动作冷却
var _next_log_sec: float = 10.0
var _nav_refresh_timer: float = 0.0
var _last_nav_dest: Vector3 = Vector3(1e9, 0.0, 1e9)
var _bomb_cd: float = 0.0
var _dash_cd: float = 0.0
var _drops_scan_timer: float = 0.0

# 防卡死侧移
var _last_check_pos: Vector3 = Vector3.ZERO
var _stuck_timer: float = 0.0
var _strafe_timer: float = 0.0
var _strafe_sign: float = 1.0


func setup(p_player: Player, p_shot_dir: String, p_world: Node, p_mode: String = "survival") -> void:
	_player = p_player
	_shot_dir = p_shot_dir.strip_edges()
	_world = p_world
	_mode = p_mode if not p_mode.is_empty() else "survival"
	process_mode = Node.PROCESS_MODE_ALWAYS

	if not _shot_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(_shot_dir)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_start_usec = Time.get_ticks_usec()
	_last_real_usec = _start_usec

	if is_instance_valid(_player):
		_player.external_control = true
		_last_check_pos = _player.global_position
		_nav_agent = NavigationAgent3D.new()
		_nav_agent.name = "AutoplayNavAgent"
		_nav_agent.path_desired_distance = 0.85
		_nav_agent.target_desired_distance = 0.90
		_nav_agent.radius = Tuning.PLAYER_RADIUS
		_player.add_child(_nav_agent)

	if is_instance_valid(_world):
		if _world.has_method("get_police_director"):
			_police_director = _world.call("get_police_director") as PoliceDirector
		if _world.has_method("get_building_lifecycle"):
			_building_lifecycle = _world.call("get_building_lifecycle") as BuildingLifecycle
		if _world.has_method("get_news_director"):
			_news_director = _world.call("get_news_director") as NewsDirector
		if _world.has_method("get_item_choice_ui"):
			_item_choice_ui = _world.call("get_item_choice_ui") as ItemChoiceUI
		if _world.has_signal("player_building_changed"):
			if not _world.is_connected("player_building_changed", Callable(self, "_on_player_building_changed")):
				_world.connect("player_building_changed", Callable(self, "_on_player_building_changed"))
		if _world.has_method("get_nearest_building_by_template") and is_instance_valid(_player):
			_gas_station_rec = _world.call("get_nearest_building_by_template", "gas_station", _player.global_position) as Dictionary

	if is_instance_valid(_police_director):
		if not _police_director.police_killed.is_connected(_on_police_killed):
			_police_director.police_killed.connect(_on_police_killed)
		if not _police_director.tank_spawned.is_connected(_on_tank_spawned):
			_police_director.tank_spawned.connect(_on_tank_spawned)
		if not _police_director.heli_spawned.is_connected(_on_heli_spawned):
			_police_director.heli_spawned.connect(_on_heli_spawned)

	if is_instance_valid(_item_choice_ui):
		if not _item_choice_ui.choice_opened.is_connected(_on_item_choice_opened):
			_item_choice_ui.choice_opened.connect(_on_item_choice_opened)
		if not _item_choice_ui.skill_replace_opened.is_connected(_on_skill_replace_opened):
			_item_choice_ui.skill_replace_opened.connect(_on_skill_replace_opened)

	if _mode == "armor":
		_armor_run.call_deferred()
	elif _mode == "skills":
		_skills_run.call_deferred()
	elif _mode == "uptree":
		_uptree_run.call_deferred()
	elif _mode == "gallery":
		_gallery_run.call_deferred()
	elif _mode == "tarot":
		_tarot_run.call_deferred()
	elif _mode == "shop67":
		_shop67_run.call_deferred()
	elif _mode == "collapse":
		if is_instance_valid(_building_lifecycle):
			_building_lifecycle.pillar_damaged.connect(_on_collapse_pillar_damaged)
			_building_lifecycle.building_collapse_warning.connect(_on_collapse_warning)
			_building_lifecycle.building_collapse_impact.connect(_on_collapse_impact)
			_building_lifecycle.building_collapsed.connect(_on_collapse_finished)
			_building_lifecycle.building_rebuilt.connect(_on_collapse_rebuilt)
		if is_instance_valid(_news_director):
			_news_director.breaking_news_triggered.connect(_on_collapse_breaking_news)
		_pick_collapse_target_building()
	elif _mode == "weapons":
		_init_weapons_mode()
	elif _mode in ["balance", "bossrun"]:
		_start_measurement()
	elif _mode == "balance_legacy":
		_init_balance_mode()
	elif _mode == "dodge":
		_init_dodge_mode()
	elif _mode == "enemy3":
		_init_enemy3_mode()
	elif _mode == "maodie":
		_init_maodie_mode()
	elif _mode == "campus":
		_init_campus_mode()
	elif _mode == "textbook_math":
		_init_textbook_mode("math")
	elif _mode == "textbook_physics":
		_init_textbook_mode("physics")
	elif _mode == "drive":
		_init_drive_mode()
	elif _mode == "mech":
		_init_mech_mode()
	elif _mode == "player_art":
		_init_player_art_mode()
	elif _mode == "cards":
		_init_cards_mode()
	elif _mode == "memes":
		_init_memes_mode()
	elif _mode == "troops1":
		_init_troops1_mode()
	elif _mode == "troops2":
		_init_troops2_mode()

	if not RunState.run_finished.is_connected(_on_run_finished):
		RunState.run_finished.connect(_on_run_finished)

	var seed_val: int = int(_world.call("get_seed")) if (is_instance_valid(_world) and _world.has_method("get_seed")) else 0
	var fast_rb: bool = bool(_world.call("is_fast_rebuild")) if (is_instance_valid(_world) and _world.has_method("is_fast_rebuild")) else false
	print("[Autoplay] 自动演示启动 | mode=%s | seed=%d | fast_wanted=%s | fast_rebuild=%s | all_weapons=%s | force_evolve=%s | give_fish=%s | dodge_branch=%s | dodge_pick_test=%s | force_spawn=%s | shot_dir=%s" % [
		_mode, seed_val, str(Investigation.fast_wanted), str(fast_rb), str(_w_all_weapons), str(_w_force_evolve), str(_b_give_fish), _d_branch, str(_d_pick_test), ",".join(_e3_force_spawn), _shot_dir
	])


func _exit_tree() -> void:
	if is_instance_valid(_player):
		_player.external_control = false
		_player.external_move_dir = Vector3.ZERO
		_player.external_attack = false
		_player.external_dash = false
		_player.external_throw_bomb = false
		_player.external_drop_bomb = false
	if is_instance_valid(_police_director):
		if _police_director.police_killed.is_connected(_on_police_killed):
			_police_director.police_killed.disconnect(_on_police_killed)
		if _police_director.tank_spawned.is_connected(_on_tank_spawned):
			_police_director.tank_spawned.disconnect(_on_tank_spawned)
		if _police_director.heli_spawned.is_connected(_on_heli_spawned):
			_police_director.heli_spawned.disconnect(_on_heli_spawned)
		if _police_director.police_windup_started.is_connected(_on_balance_police_windup):
			_police_director.police_windup_started.disconnect(_on_balance_police_windup)
		if _police_director.police_super_armor_entered.is_connected(_on_balance_super_armor):
			_police_director.police_super_armor_entered.disconnect(_on_balance_super_armor)
		if _police_director.riot_shield_countered.is_connected(_on_e3_riot_countered):
			_police_director.riot_shield_countered.disconnect(_on_e3_riot_countered)
		if _police_director.patrol_net_aim_started.is_connected(_on_e3_net_aim_started):
			_police_director.patrol_net_aim_started.disconnect(_on_e3_net_aim_started)
		if _police_director.patrol_net_fired.is_connected(_on_e3_net_fired):
			_police_director.patrol_net_fired.disconnect(_on_e3_net_fired)
		if _police_director.swat_molotov_thrown.is_connected(_on_e3_molotov_thrown):
			_police_director.swat_molotov_thrown.disconnect(_on_e3_molotov_thrown)
		if _police_director.dog_pounce_telegraphed.is_connected(_on_e3_dog_pounce_telegraphed):
			_police_director.dog_pounce_telegraphed.disconnect(_on_e3_dog_pounce_telegraphed)
		if _police_director.dog_pounce_hit.is_connected(_on_e3_dog_pounce_hit):
			_police_director.dog_pounce_hit.disconnect(_on_e3_dog_pounce_hit)
		if _police_director.dog_transformed_muscle.is_connected(_on_e3_dog_transformed_muscle):
			_police_director.dog_transformed_muscle.disconnect(_on_e3_dog_transformed_muscle)
		if _police_director.reporter_spawned.is_connected(_on_e3_reporter_spawned):
			_police_director.reporter_spawned.disconnect(_on_e3_reporter_spawned)
		if _police_director.news_van_spawned.is_connected(_on_e3_news_van_spawned):
			_police_director.news_van_spawned.disconnect(_on_e3_news_van_spawned)
	if is_instance_valid(_item_choice_ui):
		if _item_choice_ui.choice_opened.is_connected(_on_item_choice_opened):
			_item_choice_ui.choice_opened.disconnect(_on_item_choice_opened)
		if _item_choice_ui.skill_replace_opened.is_connected(_on_skill_replace_opened):
			_item_choice_ui.skill_replace_opened.disconnect(_on_skill_replace_opened)
	if is_instance_valid(_building_lifecycle):
		if _building_lifecycle.pillar_damaged.is_connected(_on_collapse_pillar_damaged):
			_building_lifecycle.pillar_damaged.disconnect(_on_collapse_pillar_damaged)
		if _building_lifecycle.building_collapse_warning.is_connected(_on_collapse_warning):
			_building_lifecycle.building_collapse_warning.disconnect(_on_collapse_warning)
		if _building_lifecycle.building_collapse_impact.is_connected(_on_collapse_impact):
			_building_lifecycle.building_collapse_impact.disconnect(_on_collapse_impact)
		if _building_lifecycle.building_collapsed.is_connected(_on_collapse_finished):
			_building_lifecycle.building_collapsed.disconnect(_on_collapse_finished)
		if _building_lifecycle.building_rebuilt.is_connected(_on_collapse_rebuilt):
			_building_lifecycle.building_rebuilt.disconnect(_on_collapse_rebuilt)
	if is_instance_valid(_news_director):
		if _news_director.breaking_news_triggered.is_connected(_on_collapse_breaking_news):
			_news_director.breaking_news_triggered.disconnect(_on_collapse_breaking_news)
	if RunState.build != null:
		if RunState.build.weapon_damage_recorded.is_connected(_on_weapons_damage_recorded):
			RunState.build.weapon_damage_recorded.disconnect(_on_weapons_damage_recorded)
		if RunState.build.weapon_evolved.is_connected(_on_weapons_evolved):
			RunState.build.weapon_evolved.disconnect(_on_weapons_evolved)
		if RunState.build.dodge_node_triggered.is_connected(_on_dodge_node_triggered):
			RunState.build.dodge_node_triggered.disconnect(_on_dodge_node_triggered)
		if RunState.build.meme_triggered.is_connected(_on_memes_triggered):
			RunState.build.meme_triggered.disconnect(_on_memes_triggered)
	if is_instance_valid(_player):
		if _player.weapon_attacked.is_connected(_on_weapons_player_attacked):
			_player.weapon_attacked.disconnect(_on_weapons_player_attacked)
		if _player.player_hurt.is_connected(_on_balance_player_hurt):
			_player.player_hurt.disconnect(_on_balance_player_hurt)
		if _player.perfect_dodge_triggered.is_connected(_on_balance_perfect_dodge):
			_player.perfect_dodge_triggered.disconnect(_on_balance_perfect_dodge)
		if _player.fish_crit_triggered.is_connected(_on_balance_fish_crit):
			_player.fish_crit_triggered.disconnect(_on_balance_fish_crit)
		if _player.player_damaged_by.is_connected(_on_e3_player_damaged_by):
			_player.player_damaged_by.disconnect(_on_e3_player_damaged_by)
		if _player.player_netted.is_connected(_on_e3_player_netted):
			_player.player_netted.disconnect(_on_e3_player_netted)
		if _player.riot_counter_hit.is_connected(_on_e3_riot_counter_hit):
			_player.riot_counter_hit.disconnect(_on_e3_riot_counter_hit)
		if _player.player_caught.is_connected(_on_e3_player_caught):
			_player.player_caught.disconnect(_on_e3_player_caught)
	if RunState.run_finished.is_connected(_on_run_finished):
		RunState.run_finished.disconnect(_on_run_finished)


func _process(delta: float) -> void:
	if _mode in ["armor", "skills", "uptree", "shop67", "tarot", "gallery"]:
		return
	var now_usec: int = Time.get_ticks_usec()
	var real_dt: float = clampf(float(now_usec - _last_real_usec) / 1_000_000.0, 0.0, 0.1)
	_last_real_usec = now_usec
	var elapsed_real: float = float(now_usec - _start_usec) / 1_000_000.0

	if _exiting:
		return

	if _mode == "collapse":
		_process_collapse_mode(delta, real_dt, elapsed_real)
		return
	if _mode == "weapons":
		_process_weapons_mode(delta, real_dt, elapsed_real)
		return
	if _mode in ["balance", "bossrun"]:
		_measure(delta, real_dt, elapsed_real)
		return
	if _mode == "balance_legacy":
		_process_balance_mode(delta, real_dt, elapsed_real)
		return
	if _mode == "dodge":
		_process_dodge_mode(delta, real_dt, elapsed_real)
		return
	if _mode == "enemy3":
		_process_enemy3_mode(delta, real_dt, elapsed_real)
		return
	if _mode == "maodie":
		_process_maodie_mode(delta, real_dt, elapsed_real)
		return
	if _mode == "campus":
		_process_campus_mode(delta, real_dt, elapsed_real)
		return
	if _mode == "textbook_math" or _mode == "textbook_physics":
		_process_textbook_mode(delta, real_dt, elapsed_real)
		return
	if _mode == "drive":
		_process_drive_mode(delta, real_dt, elapsed_real)
		return
	if _mode == "mech":
		_process_mech_mode(delta, real_dt, elapsed_real)
		return
	if _mode == "player_art":
		_process_player_art_mode(delta, real_dt, elapsed_real)
		return
	if _mode == "cards":
		_process_cards_mode(delta, real_dt, elapsed_real)
		return
	if _mode == "memes":
		_process_memes_mode(delta, real_dt, elapsed_real)
		return
	if _mode == "troops1":
		_process_troops1_mode(delta, real_dt, elapsed_real)
		return
	if _mode == "troops2":
		_process_troops2_mode(delta, real_dt, elapsed_real)
		return

	# 01_overview.png：开局 0.8s 拍中央十字路口与 HUD 总览
	if not _shot_01_overview and elapsed_real >= 0.8:
		_shot_01_overview = true
		_capture_after_delay(0.0, "01_overview.png")

	# 每 10 秒打印状态日志 + 检查同屏最多警察 06_crowd.png
	if elapsed_real >= _next_log_sec:
		_next_log_sec += Tuning.AUTOPLAY_SURVIVAL_LOG_INTERVAL
		if _mode == "collapse":
			_print_collapse_status_log(elapsed_real)
		else:
			_print_status_log(elapsed_real)
			_check_crowd_screenshot(elapsed_real)

	# 240 秒上限：若还未自然被捕则强制进入结算，保证能拍到 08_result.png
	if elapsed_real >= Tuning.AUTOPLAY_SURVIVAL_MAX_DURATION:
		print("[Autoplay] 达到 %.0fs 时长上限，强制结束本局并进入结算" % Tuning.AUTOPLAY_SURVIVAL_MAX_DURATION)
		_force_timeout_finish()
		return

	# 若三选一界面弹出暂停游戏，等待协程拍图并自动选择
	if get_tree().paused:
		return
	if not is_instance_valid(_player) or RunState.run_ended or not RunState.run_active:
		return

	_bomb_cd = maxf(0.0, _bomb_cd - delta)
	_dash_cd = maxf(0.0, _dash_cd - delta)
	_nav_refresh_timer = maxf(0.0, _nav_refresh_timer - delta)

	# 检查 03_drops.png（地上同时有钱、碎卡、补给）
	if not _shot_03_drops:
		_drops_scan_timer -= real_dt
		if _drops_scan_timer <= 0.0:
			_drops_scan_timer = 0.35
			_check_drops_screenshot(elapsed_real)

	# 随时检查是否刷新了同屏警察新高（超过旧纪录 >=3 名时不等 10s 立刻抓拍）
	if is_instance_valid(_police_director):
		var cur_cops: int = _police_director.get_active_police_count()
		if cur_cops >= maxi(6, _best_crowd_count + 3):
			_best_crowd_count = cur_cops
			_capture_after_delay(0.05, "06_crowd.png")

	_step_survival_ai(delta)


func _step_survival_ai(delta: float) -> void:
	_player.external_attack = false
	_player.external_dash = false
	_player.external_throw_bomb = false
	_player.external_drop_bomb = false

	var ppos: Vector3 = _player.global_position

	# 0. 防卡住检测
	if _strafe_timer > 0.0:
		_strafe_timer = maxf(0.0, _strafe_timer - delta)
	if ppos.distance_squared_to(_last_check_pos) < 0.25 * 0.25:
		_stuck_timer += delta
		if _stuck_timer >= 1.35:
			_stuck_timer = 0.0
			_strafe_timer = 0.75
			_strafe_sign = -_strafe_sign
			_player.external_attack = true
			if _dash_cd <= 0.0:
				_player.external_dash = true
				_dash_cd = 1.2
	else:
		_stuck_timer = 0.0
		_last_check_pos = ppos

	# 1. 弹反反射：有敌方子弹/炮弹飞近时面向它挥棒弹反
	var incoming_proj: Node3D = _find_incoming_projectile(ppos, 3.8)
	if incoming_proj != null:
		var dir_p := Vector3(incoming_proj.global_position.x - ppos.x, 0.0, incoming_proj.global_position.z - ppos.z)
		_set_aim(ppos + dir_p)
		_player.external_attack = true

	# 2. 扫描附近的活警察、Boss、可拾取掉落与可砸物件
	var nearest_cop: Police = _find_nearest_alive_police(ppos, 26.0)
	var cops_close: int = _count_alive_police_within(ppos, 5.5)
	var cop_dist: float = nearest_cop.global_position.distance_to(ppos) if nearest_cop != null else 999.0
	var active_tank: ArmoredTank = _police_director.get_active_tank() if is_instance_valid(_police_director) else null
	var active_heli: PoliceHelicopter = _police_director.get_active_helicopter() if is_instance_valid(_police_director) else null

	# 3. 战斗反射（近身挥棒 / 围攻扔炸弹或冲撞 / 打坦克）
	if active_tank != null:
		var t_dist: float = active_tank.global_position.distance_to(ppos)
		if t_dist <= 11.0 and _player.bomb_count > 0 and _bomb_cd <= 0.0:
			_set_aim(active_tank.global_position)
			_player.external_throw_bomb = true
			_bomb_cd = 1.6

	if active_heli != null:
		var h_xz: float = Vector2(active_heli.global_position.x - ppos.x, active_heli.global_position.z - ppos.z).length()
		if h_xz <= 6.5 and _player.bomb_count > 0 and _bomb_cd <= 0.0 and _player.hp > 45:
			_set_aim(Vector3(active_heli.global_position.x, ppos.y, active_heli.global_position.z))
			_player.external_drop_bomb = true
			_bomb_cd = 3.2

	if nearest_cop != null:
		if cop_dist <= 2.6:
			_set_aim(nearest_cop.global_position)
			_player.external_attack = true
		if cops_close >= 3 and _player.bomb_count > 0 and _bomb_cd <= 0.0:
			_set_aim(nearest_cop.global_position)
			_player.external_throw_bomb = true
			_bomb_cd = 2.4
		elif cops_close >= 3 and _dash_cd <= 0.0:
			_set_aim(nearest_cop.global_position)
			_player.external_dash = true
			_dash_cd = 1.4

	# 4. 阶段目标选择：优先完成加油站打卡 -> 之后全场游走打警察+砸楼
	var move_target: Vector3 = ppos
	if _phase == SurvivalPhase.TO_GAS_STATION and not _gas_station_rec.is_empty():
		var wb: Rect2 = _gas_station_rec["world_bounds"] as Rect2
		var gs_center := Vector3(wb.get_center().x, 0.0, wb.get_center().y + 1.8)
		var pump: Breakable = _find_nearest_breakable_of_type(ppos, BreakableMaterials.Type.FUEL_PUMP, 22.0)
		if wb.grow(1.5).has_point(Vector2(ppos.x, ppos.z)):
			_gas_station_stay_timer += delta
			if not _shot_05_gas_station:
				_shot_05_gas_station = true
				_capture_after_delay(0.30, "05_gas_station.png")
			if pump != null:
				move_target = pump.global_position
				var pd: float = pump.global_position.distance_to(ppos)
				if pd <= 7.5 and _player.bomb_count > 0 and _bomb_cd <= 0.0:
					_set_aim(pump.global_position)
					_player.external_throw_bomb = true
					_bomb_cd = 2.2
				elif pd <= 2.5:
					_set_aim(pump.global_position)
					_player.external_attack = true
			else:
				# 油泵已炸完，转入全城游走
				if _gas_station_stay_timer >= 2.2:
					_phase = SurvivalPhase.ROAM_CITY
					_visited_buildings[String(_gas_station_rec["id"])] = true
		else:
			move_target = gs_center
			if _gas_station_stay_timer > 20.0:
				_phase = SurvivalPhase.ROAM_CITY
	else:
		_phase = SurvivalPhase.ROAM_CITY
		# 优先级 A：血量偏低时优先捡附近急救包，或顺路捡 6m 内掉落物
		var pickup_target: Node3D = _find_nearest_pickup(ppos, 10.0 if _player.hp < 65 else 5.5)
		if pickup_target != null:
			move_target = pickup_target.global_position
		# 优先级 B：血量健康且附近有活警察，主动迎战刷击杀与通缉
		elif nearest_cop != null and cop_dist <= 13.0 and _player.hp > 32:
			move_target = nearest_cop.global_position
		# 优先级 C：前往下一个目标建筑砸家具与墙板
		else:
			_target_building_timer -= delta
			if _target_building_rec.is_empty() or _target_building_timer <= 0.0:
				_pick_next_roam_building(ppos)
			var near_furn: Breakable = _find_nearest_breakable(ppos, 10.0)
			if near_furn != null:
				move_target = near_furn.global_position
				if near_furn.global_position.distance_to(ppos) <= 2.5:
					_set_aim(near_furn.global_position)
					_player.external_attack = true
					if _dash_cd <= 0.0 and near_furn.global_position.distance_to(ppos) <= 2.2:
						_player.external_dash = true
						_dash_cd = 1.6
			elif not _target_building_rec.is_empty():
				var wb_t: Rect2 = _target_building_rec["world_bounds"] as Rect2
				move_target = Vector3(wb_t.get_center().x, 0.0, wb_t.get_center().y)
				if wb_t.has_point(Vector2(ppos.x, ppos.z)):
					_visited_buildings[String(_target_building_rec["id"])] = true

	# 顺手砸沿路极近的可破坏物或挡路石膏墙
	var touch_furn: Breakable = _find_nearest_breakable(ppos, 2.2)
	if touch_furn != null and not _player.external_attack:
		_set_aim(touch_furn.global_position)
		_player.external_attack = true

	var move_dir: Vector3 = _compute_nav_move_dir(ppos, move_target)
	if _strafe_timer > 0.0:
		var side := Vector3(-move_dir.z, 0.0, move_dir.x) * _strafe_sign
		move_dir = (move_dir * 0.45 + side * 0.85).normalized()

	_player.external_move_dir = move_dir
	if not _player.external_attack and not _player.external_throw_bomb and move_dir.length_squared() > 0.01:
		_set_aim(ppos + move_dir * 3.0)


func _compute_nav_move_dir(ppos: Vector3, target: Vector3) -> Vector3:
	var direct := Vector3(target.x - ppos.x, 0.0, target.z - ppos.z)
	if direct.length_squared() < 0.35 * 0.35:
		return Vector3.ZERO

	if is_instance_valid(_nav_agent):
		var nav_map: RID = _nav_agent.get_navigation_map()
		if nav_map.is_valid() and NavigationServer3D.map_get_iteration_id(nav_map) > 0:
			if _nav_refresh_timer <= 0.0 or target.distance_squared_to(_last_nav_dest) > 2.25:
				_nav_agent.target_position = Vector3(target.x, 0.0, target.z)
				_last_nav_dest = target
				_nav_refresh_timer = 0.30
			if not _nav_agent.is_navigation_finished():
				var next_pt: Vector3 = _nav_agent.get_next_path_position()
				var step := Vector3(next_pt.x - ppos.x, 0.0, next_pt.z - ppos.z)
				if step.length_squared() > 0.04:
					return step.normalized()

	return direct.normalized()


func _set_aim(world_pos: Vector3) -> void:
	if is_instance_valid(_player):
		_player.external_aim_pos = Vector3(world_pos.x, _player.global_position.y, world_pos.z)
		_player.external_bomb_target = world_pos


func _pick_next_roam_building(ppos: Vector3) -> void:
	if not is_instance_valid(_world) or not _world.has_method("get_buildings"):
		return
	var all_b: Array = _world.call("get_buildings") as Array
	if all_b.is_empty():
		return
	var p2 := Vector2(ppos.x, ppos.z)
	var best: Dictionary = {}
	var best_score: float = 1e12
	for b_var: Variant in all_b:
		if not (b_var is Dictionary):
			continue
		var b_rec: Dictionary = b_var as Dictionary
		var bid: String = String(b_rec["id"])
		var wb: Rect2 = b_rec["world_bounds"] as Rect2
		var d: float = wb.get_center().distance_to(p2)
		var penalty: float = 120.0 if _visited_buildings.has(bid) else 0.0
		var score: float = d + penalty
		if score < best_score:
			best_score = score
			best = b_rec
	if best.is_empty():
		_visited_buildings.clear()
		best = all_b[0] as Dictionary
	_target_building_rec = best
	_target_building_timer = 18.0


func _find_nearest_alive_police(from_pos: Vector3, max_dist: float) -> Police:
	var best: Police = null
	var best_d2: float = max_dist * max_dist
	for node: Node in get_tree().get_nodes_in_group(&"police"):
		if not is_instance_valid(node) or not (node is Police):
			continue
		var cop: Police = node as Police
		if cop.is_dead():
			continue
		var d2: float = cop.global_position.distance_squared_to(from_pos)
		if d2 < best_d2:
			best_d2 = d2
			best = cop
	return best


func _count_alive_police_within(from_pos: Vector3, radius: float) -> int:
	var cnt: int = 0
	var r2: float = radius * radius
	for node: Node in get_tree().get_nodes_in_group(&"police"):
		if not is_instance_valid(node) or not (node is Police):
			continue
		var cop: Police = node as Police
		if cop.is_dead():
			continue
		if cop.global_position.distance_squared_to(from_pos) <= r2:
			cnt += 1
	return cnt


func _find_incoming_projectile(ppos: Vector3, radius: float) -> Node3D:
	var r2: float = radius * radius
	for node: Node in get_tree().get_nodes_in_group(&"projectiles"):
		if not is_instance_valid(node) or not (node is Node3D):
			continue
		if node.has_method("is_parried") and bool(node.call("is_parried")):
			continue
		var n3: Node3D = node as Node3D
		if n3.global_position.distance_squared_to(ppos) <= r2:
			return n3
	return null


func _find_nearest_pickup(from_pos: Vector3, max_dist: float) -> Node3D:
	var best: Node3D = null
	var best_d2: float = max_dist * max_dist
	for grp: StringName in [&"supply_pickups", &"card_shards", &"cash_pickups"]:
		for node: Node in get_tree().get_nodes_in_group(grp):
			if not is_instance_valid(node) or not (node is Node3D):
				continue
			var n3: Node3D = node as Node3D
			var d2: float = n3.global_position.distance_squared_to(from_pos)
			if d2 < best_d2:
				best_d2 = d2
				best = n3
	return best


func _find_nearest_breakable_of_type(from_pos: Vector3, mat_type: int, max_dist: float) -> Breakable:
	var best: Breakable = null
	var best_d2: float = max_dist * max_dist
	for node: Node in get_tree().get_nodes_in_group(&"breakables"):
		if not is_instance_valid(node) or not (node is Breakable):
			continue
		var b: Breakable = node as Breakable
		if b.is_broken() or b.mat_type != mat_type:
			continue
		var d2: float = b.global_position.distance_squared_to(from_pos)
		if d2 < best_d2:
			best_d2 = d2
			best = b
	return best


func _find_nearest_breakable(from_pos: Vector3, max_dist: float) -> Breakable:
	var best: Breakable = null
	var best_d2: float = max_dist * max_dist
	for node: Node in get_tree().get_nodes_in_group(&"breakables"):
		if not is_instance_valid(node) or not (node is Breakable):
			continue
		var b: Breakable = node as Breakable
		if b.is_broken() or b.mat_type == BreakableMaterials.Type.CAMERA:
			continue
		var d2: float = b.global_position.distance_squared_to(from_pos)
		if d2 < best_d2:
			best_d2 = d2
			best = b
	return best


# === 里程碑信号回调与截图 ===

func _on_player_building_changed(building_id: String, _building_name: String) -> void:
	if _exiting or _mode != "survival" or _shot_05_gas_station or building_id.is_empty():
		return
	if building_id.begins_with("gas_station"):
		_shot_05_gas_station = true
		_capture_after_delay(0.35, "05_gas_station.png")


func _on_police_killed(_police: Police, _tier: int, _world_pos: Vector3) -> void:
	if _exiting or _mode != "survival" or _shot_02_kill:
		return
	_shot_02_kill = true
	_capture_after_delay(0.15, "02_kill.png")


func _on_tank_spawned(_tank: ArmoredTank) -> void:
	if _exiting or _mode != "survival" or _shot_07_boss:
		return
	_shot_07_boss = true
	_capture_after_delay(1.0, "07_boss.png")


func _on_heli_spawned(_heli: PoliceHelicopter) -> void:
	if _exiting or _mode != "survival" or _shot_07_boss:
		return
	_shot_07_boss = true
	_capture_after_delay(1.0, "07_boss.png")


func _on_item_choice_opened(_options: Array, _reason: String) -> void:
	if _mode == "cards":
		return
	if _mode == "memes" and not _memes_setup_done:
		return
	if _exiting or _item_choice_handling:
		return
	_item_choice_handling = true
	_handle_item_choice_async()


func _on_skill_replace_opened(_new_skill_id: String, _current_slots: Array) -> void:
	if _exiting:
		return
	_handle_skill_replace_async()


func _handle_skill_replace_async() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	if is_instance_valid(_item_choice_ui) and _item_choice_ui.is_skill_replace_open():
		_item_choice_ui.choose_skill_replace(0)


func _handle_item_choice_async() -> void:
	# 等 2 帧确保三选一界面渲染完成，再截对应截图并按模式策略选择
	await get_tree().process_frame
	if not is_inside_tree():
		_item_choice_handling = false
		return
	await get_tree().process_frame
	if not is_inside_tree():
		_item_choice_handling = false
		return
	var opts: Array[Dictionary] = RunState.build.get_current_choice_options() if RunState.build != null else []
	if _mode == "textbook_math" or _mode == "textbook_physics":
		var is_sage_gift: bool = false
		for opt: Dictionary in opts:
			if String(opt.get("choice_type", "")) == "sage_gift":
				is_sage_gift = true
				break
		if is_sage_gift and not _tb_shots.has("end_sage_gift") and not _exiting:
			_tb_shots["end_sage_gift"] = "end_01_sage_gift.png"
			await RenderingServer.frame_post_draw
			if is_inside_tree():
				_save_screenshot("end_01_sage_gift.png")
		if is_instance_valid(_item_choice_ui) and _item_choice_ui.is_open():
			_item_choice_ui.choose_index(0)
		if is_sage_gift:
			_tb_gift_chosen = true
			_finish_textbook_victory_after_gift()
		_item_choice_handling = false
		return
	if _mode == "weapons":
		var has_evo: bool = false
		for opt: Dictionary in opts:
			if String(opt.get("choice_type", "")) == "evolution":
				has_evo = true
				break
		if has_evo and not _w_shot_evolve_choice and not _exiting:
			_w_shot_evolve_choice = true
			await RenderingServer.frame_post_draw
			if is_inside_tree():
				_save_screenshot("evolve_choice.png")
		var best_idx: int = _pick_best_weapon_choice_index(opts)
		if is_instance_valid(_item_choice_ui) and _item_choice_ui.is_open():
			_item_choice_ui.choose_index(best_idx)
		_item_choice_handling = false
		return

	if _mode == "balance_legacy":
		var b_idx: int = _pick_balance_choice_index(opts)
		if is_instance_valid(_item_choice_ui) and _item_choice_ui.is_open():
			_item_choice_ui.choose_index(b_idx)
		_item_choice_handling = false
		return

	if _mode == "dodge":
		_d_choice_count += 1
		var dodge_idx: int = -1
		var dodge_cnt: int = 0
		var cand_parts: Array[String] = []
		for i: int in range(opts.size()):
			var o: Dictionary = opts[i]
			var ct: String = String(o.get("choice_type", "item"))
			var oid: String = String(o.get("id", ""))
			var oname: String = String(o.get("name", oid))
			var ocat: String = String(o.get("category", ""))
			cand_parts.append("[%d] %s:%s(%s/%s)" % [i + 1, ct, oid, oname, ocat])
			if ct == "dodge_node":
				dodge_cnt += 1
				if dodge_idx < 0:
					dodge_idx = i
		if _d_pick_test:
			print("[Autoplay-Dodge-Pick #%d] 候选: %s" % [_d_choice_count, " | ".join(cand_parts)])
			if Tuning.DODGE_TREE_GUARANTEE_LEVELS.has(_d_choice_count):
				_d_guarantee_hits[_d_choice_count] = dodge_cnt >= 1
			if dodge_cnt > 1:
				_d_choice_max_dodge_violated += 1
			if dodge_cnt >= 1 and not _d_shot_choice and not _exiting:
				_d_shot_choice = true
				await RenderingServer.frame_post_draw
				if is_inside_tree():
					_save_screenshot("dodge_choice.png")
		var d_pick: int = dodge_idx if (_d_pick_test and dodge_idx >= 0) else _pick_best_weapon_choice_index(opts)
		if is_instance_valid(_item_choice_ui) and _item_choice_ui.is_open():
			_item_choice_ui.choose_index(d_pick)
		_item_choice_handling = false
		return

	if _mode not in ["balance", "bossrun"] and _mode != "collapse" and _mode != "enemy3" and _mode != "memes" and not _shot_04_level_up and not _exiting:
		_shot_04_level_up = true
		await RenderingServer.frame_post_draw
		if is_inside_tree():
			_save_screenshot("04_level_up.png")
	if is_instance_valid(_item_choice_ui) and _item_choice_ui.is_open():
		if _mode in ["enemy3", "bossrun", "balance", "memes"]:
			_item_choice_ui.choose_index(_pick_best_weapon_choice_index(opts))
		else:
			_item_choice_ui.choose_index(0)
	_item_choice_handling = false


func _pick_best_weapon_choice_index(opts: Array[Dictionary]) -> int:
	# 优先级：进化 > 武器升级 > 新武器 > 道具
	var best_idx: int = 0
	var best_prio: int = -1
	for i: int in range(opts.size()):
		var ct: String = String(opts[i].get("choice_type", "item"))
		var prio: int = 0
		if ct == "evolution":
			prio = 4
		elif ct == "weapon_upgrade":
			prio = 3
		elif ct == "new_weapon":
			prio = 2
		else:
			prio = 1
		if prio > best_prio:
			best_prio = prio
			best_idx = i
	return best_idx


func _check_drops_screenshot(elapsed_real: float) -> void:
	if _shot_03_drops or not is_instance_valid(_player):
		return
	var ppos: Vector3 = _player.global_position
	var near_sq: float = 14.0 * 14.0
	var has_cash: bool = _has_group_node_near(&"cash_pickups", ppos, near_sq)
	var has_shard: bool = _has_group_node_near(&"card_shards", ppos, near_sq)
	var has_supply: bool = _has_group_node_near(&"supply_pickups", ppos, near_sq)
	var types_count: int = int(has_cash) + int(has_shard) + int(has_supply)
	if types_count >= 3 or (elapsed_real >= 55.0 and types_count >= 2):
		_shot_03_drops = true
		_capture_after_delay(0.05, "03_drops.png")


func _has_group_node_near(group_name: StringName, pos: Vector3, max_dist_sq: float) -> bool:
	for node: Node in get_tree().get_nodes_in_group(group_name):
		if is_instance_valid(node) and node is Node3D:
			if (node as Node3D).global_position.distance_squared_to(pos) <= max_dist_sq:
				return true
	return false


func _check_crowd_screenshot(elapsed_real: float) -> void:
	if not is_instance_valid(_police_director):
		return
	var cnt: int = _police_director.get_active_police_count()
	var threshold: int = 1 if (elapsed_real >= 30.0 and _best_crowd_count == 0) else (_best_crowd_count + 1)
	if cnt >= threshold and cnt >= 2:
		_best_crowd_count = cnt
		_capture_after_delay(0.05, "06_crowd.png")


func _print_status_log(elapsed_real: float) -> void:
	var lv: int = Investigation.wanted_level
	var pct: float = Investigation.get_level_ratio() * 100.0
	var mult: float = Investigation.get_police_hp_mult()
	var kills_txt: String = RunState.get_kills_breakdown_text()
	var active_cops: int = _police_director.get_active_police_count() if is_instance_valid(_police_director) else 0
	var cap: int = Investigation.get_police_cap()
	var force_txt: String = _police_director.get_force_summary_text() if is_instance_valid(_police_director) else "无"
	var hp_cur: int = _player.hp if is_instance_valid(_player) else 0
	var hp_max: int = _player.max_hp if is_instance_valid(_player) else 100
	var fps: int = int(roundf(Engine.get_frames_per_second()))
	var bake_ms: float = float(_world.call("get_last_nav_bake_ms")) if (is_instance_valid(_world) and _world.has_method("get_last_nav_bake_ms")) else 0.0
	var bake_chunk: String = String(_world.call("get_last_nav_bake_chunk_name")) if (is_instance_valid(_world) and _world.has_method("get_last_nav_bake_chunk_name")) else "-"

	print(
		"[Autoplay %3.0fs] 通缉 Lv.%d (%.0f%%) | 消灭 %s | 场上警力 %d/%d [%s] | 倍率 ×%.2f | 血量 %d/%d | %d FPS | 最近导航 %.1fms @ %s" % [
			elapsed_real,
			lv,
			pct,
			kills_txt,
			active_cops,
			cap,
			force_txt,
			mult,
			hp_cur,
			hp_max,
			fps,
			bake_ms,
			bake_chunk,
		]
	)


func _on_run_finished(_summary: Dictionary) -> void:
	_capture_result_and_quit()


func _force_timeout_finish() -> void:
	if _exiting:
		return
	var elapsed_real: float = float(Time.get_ticks_usec() - _start_usec) / 1_000_000.0
	if _mode == "collapse":
		_print_collapse_status_log(elapsed_real)
	elif _mode == "weapons":
		_print_weapons_status_log(elapsed_real)
	elif _mode == "balance_legacy":
		_print_balance_status_log(elapsed_real)
		_print_balance_summary(elapsed_real)
	elif _mode == "dodge":
		_print_dodge_status_log(elapsed_real)
		_print_dodge_summary(elapsed_real)
	elif _mode == "enemy3":
		_print_enemy3_status_log(elapsed_real)
		_print_enemy3_summary(elapsed_real)
	elif _mode == "maodie":
		_print_maodie_summary(elapsed_real)
	elif _mode == "drive":
		_print_drive_summary(elapsed_real)
	elif _mode == "mech":
		_print_mech_summary(elapsed_real)
	elif _mode == "memes":
		_print_memes_summary(elapsed_real)
	else:
		_print_status_log(elapsed_real)
	if is_instance_valid(_player):
		_player.external_move_dir = Vector3.ZERO
		_player.external_attack = false
		_player.external_dash = false
		_player.external_throw_bomb = false
		_player.external_drop_bomb = false
	if not RunState.run_ended:
		RunState.end_run(false)
	else:
		_capture_result_and_quit()


func _capture_result_and_quit() -> void:
	if _exiting or _shot_08_result:
		return
	_exiting = true
	_shot_08_result = true
	if _mode in ["balance", "bossrun"]:
		_finish_measurement()
	elif _mode == "balance_legacy":
		var elapsed_now: float = float(Time.get_ticks_usec() - _start_usec) / 1_000_000.0
		_print_balance_summary(elapsed_now)
	elif _mode == "dodge":
		var elapsed_now: float = float(Time.get_ticks_usec() - _start_usec) / 1_000_000.0
		_print_dodge_summary(elapsed_now)
	elif _mode == "enemy3":
		var elapsed_now: float = float(Time.get_ticks_usec() - _start_usec) / 1_000_000.0
		_print_enemy3_summary(elapsed_now)
	elif _mode == "maodie":
		var elapsed_now: float = float(Time.get_ticks_usec() - _start_usec) / 1_000_000.0
		_print_maodie_summary(elapsed_now)
	elif _mode == "drive":
		var elapsed_now: float = float(Time.get_ticks_usec() - _start_usec) / 1_000_000.0
		_print_drive_summary(elapsed_now)
	elif _mode == "mech":
		var elapsed_now: float = float(Time.get_ticks_usec() - _start_usec) / 1_000_000.0
		_print_mech_summary(elapsed_now)
	elif _mode == "memes":
		var elapsed_now: float = float(Time.get_ticks_usec() - _start_usec) / 1_000_000.0
		_print_memes_summary(elapsed_now)
	if is_instance_valid(_player):
		_player.external_move_dir = Vector3.ZERO
		_player.external_attack = false
		_player.external_dash = false
		_player.external_throw_bomb = false
		_player.external_drop_bomb = false
		_player.external_interact = false
		var vc_end: PlayerVehicleScript = _player.get_vehicle_controller()
		if is_instance_valid(vc_end):
			vc_end.external_drive_active = false
			vc_end.external_throttle = 0.0
			vc_end.external_steer = 0.0
	await get_tree().create_timer(0.85, true, false, true).timeout
	if not is_inside_tree():
		return
	if not _shot_dir.is_empty():
		await RenderingServer.frame_post_draw
		if not is_inside_tree():
			return
		var res_name: String = "10_result.png" if _mode == "collapse" else ("13_ending_result.png" if _mode == "maodie" else ("result.png" if (_mode == "weapons" or _mode == "balance_legacy" or _mode == "dodge" or _mode == "enemy3" or _mode == "drive" or _mode == "mech") else "08_result.png"))
		_save_screenshot(res_name)
	get_tree().quit()


# === M4-2 --autoplay=collapse 拆楼与重建全流程自检 ===

func _process_collapse_mode(delta: float, real_dt: float, elapsed_real: float) -> void:
	if not _c_shot_01_start and elapsed_real >= 0.8:
		_c_shot_01_start = true
		_capture_after_delay(0.0, "01_start.png")

	if elapsed_real >= _next_log_sec:
		_next_log_sec += Tuning.AUTOPLAY_COLLAPSE_LOG_INTERVAL
		_print_collapse_status_log(elapsed_real)

	if elapsed_real >= Tuning.AUTOPLAY_COLLAPSE_MAX_DURATION:
		print("[Autoplay-Collapse] 达到 %.0fs 时长上限，进入结算" % Tuning.AUTOPLAY_COLLAPSE_MAX_DURATION)
		_force_timeout_finish()
		return

	if get_tree().paused:
		return
	if not is_instance_valid(_player) or RunState.run_ended or not RunState.run_active:
		return

	_bomb_cd = maxf(0.0, _bomb_cd - delta)
	_dash_cd = maxf(0.0, _dash_cd - delta)
	_nav_refresh_timer = maxf(0.0, _nav_refresh_timer - delta)
	if _c_flee_timer > 0.0:
		_c_flee_timer = maxf(0.0, _c_flee_timer - real_dt)

	# 监测施工进度到 ~35% 抓拍 07_construction.png（脚手架搭到一半 + 工人）
	if not _c_shot_07_construction and not _c_watch_building_id.is_empty() and is_instance_valid(_building_lifecycle):
		var entry: Dictionary = _building_lifecycle.get_building_entry(_c_watch_building_id)
		if not entry.is_empty() and int(entry.get("state", 0)) == BuildingLifecycle.State.REBUILDING:
			if float(entry.get("rebuild_progress", 0.0)) >= 0.34:
				_c_shot_07_construction = true
				_capture_after_delay(0.05, "07_construction.png")

	# 全部 9 张局内图截完后，等 12s 让玩家自然被捕或主动进入结算拍 10_result.png
	if _c_shot_08_rebuilt and _c_shot_09_news:
		_c_post_all_shots_timer += real_dt
		if _c_post_all_shots_timer >= 12.0:
			_force_timeout_finish()
			return

	_step_collapse_ai(delta)


func _step_collapse_ai(delta: float) -> void:
	_player.external_attack = false
	_player.external_dash = false
	_player.external_throw_bomb = false
	_player.external_drop_bomb = false

	var ppos: Vector3 = _player.global_position

	# 0. 防卡住侧移
	if _strafe_timer > 0.0:
		_strafe_timer = maxf(0.0, _strafe_timer - delta)
	if ppos.distance_squared_to(_last_check_pos) < 0.22 * 0.22:
		_stuck_timer += delta
		if _stuck_timer >= 1.4:
			_stuck_timer = 0.0
			_strafe_timer = 0.70
			_strafe_sign = -_strafe_sign
	else:
		_stuck_timer = 0.0
		_last_check_pos = ppos

	# 1. 预警逃离期：立刻撤到倒塌楼正南侧安全观察点，面向大楼看倒塌演出
	if _c_flee_timer > 0.0:
		var flee_dir: Vector3 = _compute_nav_move_dir(ppos, _c_flee_target)
		_player.external_move_dir = flee_dir
		if _c_watch_bounds.size.x > 0.1:
			_set_aim(Vector3(_c_watch_bounds.get_center().x, 0.0, _c_watch_bounds.get_center().y))
		if _dash_cd <= 0.0 and ppos.distance_to(_c_flee_target) > 3.0:
			_player.external_dash = true
			_dash_cd = 1.2
		return

	# 2. 若已进入重建观察阶段（等待 07_construction 和 08_rebuilt）：站在工地南侧观摩，绝不打施工工人
	if not _c_watch_building_id.is_empty() and not _c_shot_08_rebuilt and is_instance_valid(_building_lifecycle):
		var w_entry: Dictionary = _building_lifecycle.get_building_entry(_c_watch_building_id)
		var w_st: int = int(w_entry.get("state", BuildingLifecycle.State.INTACT))
		if w_st == BuildingLifecycle.State.RUBBLE_WAIT or w_st == BuildingLifecycle.State.REBUILDING or w_st == BuildingLifecycle.State.REBUILD_PAUSED or w_st == BuildingLifecycle.State.COLLAPSING:
			var view_pt := Vector3(_c_watch_bounds.get_center().x, 0.0, _c_watch_bounds.end.y + 5.2)
			var move_v: Vector3 = _compute_nav_move_dir(ppos, view_pt)
			_player.external_move_dir = move_v
			_set_aim(Vector3(_c_watch_bounds.get_center().x, 0.0, _c_watch_bounds.get_center().y))
			# 只在警察贴身威胁时还手自卫（且确认不在施工工人身边）
			var near_cop: Police = _find_nearest_alive_police(ppos, 2.3)
			if near_cop != null and not _is_worker_near(ppos, 2.8):
				_set_aim(near_cop.global_position)
				_player.external_attack = true
			return

	# 3. 若重建已拍完，前往最近完好新闻大屏前拍 09_news_screen.png
	if _c_shot_08_rebuilt and not _c_shot_09_news:
		var screen: NewsScreen = _find_nearest_intact_news_screen(ppos)
		if screen != null:
			var stand_pt: Vector3 = screen.global_position + Vector3(0.0, 0.0, 4.4)
			var d_sc: float = Vector2(stand_pt.x - ppos.x, stand_pt.z - ppos.z).length()
			if d_sc <= 2.2:
				_player.external_move_dir = Vector3.ZERO
				_set_aim(screen.global_position)
				_c_news_view_timer += delta
				if _c_news_view_timer >= 0.45:
					_c_shot_09_news = true
					_capture_after_delay(0.0, "09_news_screen.png")
			else:
				_player.external_move_dir = _compute_nav_move_dir(ppos, stand_pt)
				_set_aim(screen.global_position)
			return
		else:
			_c_shot_09_news = true
			_capture_after_delay(0.0, "09_news_screen.png")
			return

	# 4. 拆楼核心阶段：集中火力打目标楼的承重柱与外墙墙板直到触发倒塌
	var target_panel: WallPanel = _find_target_load_bearing_panel(ppos, _c_target_building_id)
	if target_panel == null:
		_pick_collapse_target_building()
		target_panel = _find_target_load_bearing_panel(ppos, _c_target_building_id)

	var move_target: Vector3 = ppos
	# 血量偏低优先捡附近急救包，或顺手捡炸弹补给
	var pickup: Node3D = _find_nearest_pickup(ppos, 10.0 if _player.hp < 55 else 4.5)
	if pickup != null and (_player.hp < 55 or pickup.is_in_group(&"supply_pickups")):
		move_target = pickup.global_position
	elif target_panel != null:
		var hit_pt: Vector3 = target_panel.get_closest_point_to(Vector3(ppos.x, 1.0, ppos.z))
		move_target = hit_pt
		var dist_p: float = Vector2(hit_pt.x - ppos.x, hit_pt.z - ppos.z).length()
		_set_aim(hit_pt)
		if dist_p <= 7.2 and dist_p >= 2.0 and _player.bomb_count > 0 and _bomb_cd <= 0.0:
			_player.external_throw_bomb = true
			_bomb_cd = 1.9
		if dist_p <= 2.55:
			_player.external_attack = true
		if dist_p <= 3.6 and dist_p >= 1.4 and _dash_cd <= 0.0:
			_player.external_dash = true
			_dash_cd = 1.5

	# 贴身警察自卫
	var close_cop: Police = _find_nearest_alive_police(ppos, 2.3)
	if close_cop != null:
		_set_aim(close_cop.global_position)
		_player.external_attack = true

	var move_dir: Vector3 = _compute_nav_move_dir(ppos, move_target)
	if _strafe_timer > 0.0:
		var side := Vector3(-move_dir.z, 0.0, move_dir.x) * _strafe_sign
		move_dir = (move_dir * 0.45 + side * 0.85).normalized()
	_player.external_move_dir = move_dir


func _pick_collapse_target_building() -> void:
	if not is_instance_valid(_world) or not _world.has_method("get_buildings"):
		return
	var all_b: Array = _world.call("get_buildings") as Array
	var ppos: Vector3 = _player.global_position if is_instance_valid(_player) else Vector3.ZERO
	var p2 := Vector2(ppos.x, ppos.z)
	var best_id: String = ""
	var best_score: float = 1e12
	for b_v: Variant in all_b:
		if not (b_v is Dictionary):
			continue
		var b_rec: Dictionary = b_v as Dictionary
		var bid: String = String(b_rec.get("id", ""))
		if is_instance_valid(_building_lifecycle) and not _building_lifecycle.is_building_intact(bid):
			continue
		var tmpl: String = String(b_rec.get("template", ""))
		var wb: Rect2 = b_rec["world_bounds"] as Rect2
		var d: float = wb.get_center().distance_to(p2)
		# 优先选离出生点近的中小型建筑（车库/板房/便利店/加油站），能更快拆塌看完整重建循环
		var size_bonus: float = 0.0 if (tmpl == "garage" or tmpl == "shack" or tmpl == "store" or tmpl == "gas_station") else 26.0
		var score: float = d + size_bonus
		if score < best_score:
			best_score = score
			best_id = bid
	_c_target_building_id = best_id


func _find_target_load_bearing_panel(from_pos: Vector3, b_id: String) -> WallPanel:
	var best_pillar: WallPanel = null
	var best_pillar_d2: float = 1e12
	var best_wall: WallPanel = null
	var best_wall_d2: float = 1e12
	var best_lintel: WallPanel = null
	var best_lintel_d2: float = 1e12
	for node: Node in get_tree().get_nodes_in_group(&"wall_panels"):
		if not is_instance_valid(node) or not (node is WallPanel):
			continue
		var wp: WallPanel = node as WallPanel
		if wp.is_broken() or not wp.is_load_bearing:
			continue
		if not b_id.is_empty() and wp.building_id != b_id:
			continue
		var d2: float = wp.global_position.distance_squared_to(from_pos)
		if wp.is_lintel:
			if d2 < best_lintel_d2:
				best_lintel_d2 = d2
				best_lintel = wp
			continue
		if wp.is_pillar and d2 < best_pillar_d2:
			best_pillar_d2 = d2
			best_pillar = wp
		elif d2 < best_wall_d2:
			best_wall_d2 = d2
			best_wall = wp
	# 在未拍到 02_pillar_hit.png 前优先打承重柱；之后选最近的外墙或承重柱，兜底打横梁
	if not _c_shot_02_pillar and best_pillar != null:
		return best_pillar
	if best_pillar != null and best_pillar_d2 <= best_wall_d2 * 1.4:
		return best_pillar
	if best_wall != null:
		return best_wall
	return best_lintel


func _find_nearest_intact_news_screen(from_pos: Vector3) -> NewsScreen:
	var best: NewsScreen = null
	var best_d2: float = 1e12
	for node: Node in get_tree().get_nodes_in_group(&"news_screens"):
		if not is_instance_valid(node) or not (node is NewsScreen):
			continue
		var ns: NewsScreen = node as NewsScreen
		if ns.is_broken():
			continue
		var d2: float = ns.global_position.distance_squared_to(from_pos)
		if d2 < best_d2:
			best_d2 = d2
			best = ns
	return best


func _is_worker_near(pos: Vector3, radius: float) -> bool:
	var r2: float = radius * radius
	for node: Node in get_tree().get_nodes_in_group(&"construction_workers"):
		if is_instance_valid(node) and node is Node3D:
			if (node as Node3D).global_position.distance_squared_to(pos) <= r2:
				return true
	return false


func _on_collapse_pillar_damaged(_b_id: String, _panel: WallPanel, _remaining_hp: int) -> void:
	if _exiting or _c_shot_02_pillar:
		return
	_c_shot_02_pillar = true
	_capture_after_delay(0.04, "02_pillar_hit.png")


func _on_collapse_warning(b_id: String, _b_name: String, _center: Vector3) -> void:
	if _exiting:
		return
	if is_instance_valid(_building_lifecycle):
		var entry: Dictionary = _building_lifecycle.get_building_entry(b_id)
		if not entry.is_empty():
			var wb: Rect2 = entry["world_bounds"] as Rect2
			_c_watch_building_id = b_id
			_c_watch_bounds = wb
			_c_flee_target = Vector3(wb.get_center().x, 0.0, wb.end.y + 5.2)
			_c_flee_timer = 2.6
	if not _c_shot_03_warning:
		_c_shot_03_warning = true
		_capture_after_delay(0.18, "03_warning.png")


func _on_collapse_impact(_b_id: String, _b_name: String, _info: Dictionary) -> void:
	if _exiting or _c_shot_04_collapse:
		return
	_c_shot_04_collapse = true
	_capture_after_delay(0.22, "04_collapse.png")


func _on_collapse_finished(_info: Dictionary) -> void:
	if _exiting:
		return
	if not _c_shot_06_stamp:
		_c_shot_06_stamp = true
		_capture_after_delay(0.26, "06_stamp.png")
	if not _c_shot_05_rubble:
		_c_shot_05_rubble = true
		_capture_after_delay(2.85, "05_rubble.png")


func _on_collapse_rebuilt(_b_id: String, _b_name: String, _reinforce_level: int, _guard_count: int) -> void:
	if _exiting or _c_shot_08_rebuilt:
		return
	_c_shot_08_rebuilt = true
	_capture_after_delay(0.45, "08_rebuilt.png")


func _on_collapse_breaking_news(_headline: String, _milestone: int) -> void:
	if _exiting or _c_shot_09_news or not is_instance_valid(_player):
		return
	# 若重大新闻触发时玩家恰好在某块完好新闻大屏附近，直接抓拍 09_news_screen.png
	var ns: NewsScreen = _find_nearest_intact_news_screen(_player.global_position)
	if ns != null and ns.global_position.distance_to(_player.global_position) <= 12.0:
		_c_shot_09_news = true
		_capture_after_delay(0.30, "09_news_screen.png")


func _print_collapse_status_log(elapsed_real: float) -> void:
	var loss_str: String = RunState.format_money(RunState.get_total_loss())
	var guard_cnt: int = _police_director.get_active_guard_count() if is_instance_valid(_police_director) else 0
	var cop_cnt: int = _police_director.get_active_police_count() if is_instance_valid(_police_director) else 0
	var hp_cur: int = _player.hp if is_instance_valid(_player) else 0
	var hp_max: int = _player.max_hp if is_instance_valid(_player) else 100
	var fps: int = int(roundf(Engine.get_frames_per_second()))
	var b_summary: String = _building_lifecycle.get_buildings_status_summary() if is_instance_valid(_building_lifecycle) else "-"
	print(
		"[Autoplay-Collapse %3.0fs] 造成损失 %s | 建筑守卫 %d | 通缉警力 %d | 血量 %d/%d | %d FPS | 楼栋: %s" % [
			elapsed_real,
			loss_str,
			guard_cnt,
			cop_cnt,
			hp_cur,
			hp_max,
			fps,
			b_summary,
		]
	)


# === M4-3 --autoplay=weapons 12 把武器与进化全流程自检 ===

func _init_weapons_mode() -> void:
	_w_all_weapons = bool(_world.call("is_all_weapons")) if (is_instance_valid(_world) and _world.has_method("is_all_weapons")) else false
	_w_force_evolve = bool(_world.call("is_force_evolve")) if (is_instance_valid(_world) and _world.has_method("is_force_evolve")) else false
	_w_swap_timer = Tuning.AUTOPLAY_WEAPONS_SWAP_INTERVAL
	_w_swap_round = 0
	_w_shot_weapons.clear()
	_w_shot_evolve_choice = false
	_w_shot_evolved = false
	_w_shot_hud_weapons = false
	_w_has_evolved = false
	_w_evolved_weapon_ids.clear()
	_w_post_all_shots_timer = 0.0

	if RunState.build != null:
		if not RunState.build.weapon_damage_recorded.is_connected(_on_weapons_damage_recorded):
			RunState.build.weapon_damage_recorded.connect(_on_weapons_damage_recorded)
		if not RunState.build.weapon_evolved.is_connected(_on_weapons_evolved):
			RunState.build.weapon_evolved.connect(_on_weapons_evolved)

		if _w_all_weapons:
			# 开局直接给 4 把武器（大锤、电锯、喷火器、火箭筒）
			RunState.build.set_weapon_loadout(["sledgehammer", "chainsaw", "flamethrower", "rocket"], 2)
			if _w_force_evolve:
				RunState.build.set_weapon_level_directly("sledgehammer", Tuning.WEAPON_MAX_LEVEL)
				_grant_evolve_requirement("sledgehammer")
				_grant_evolve_requirement("bat")
		elif _w_force_evolve:
			# 开局把球棒设为 5 级并给对应条件（铁肩分支 2 节点），第一次三选一必出进化
			RunState.build.set_weapon_level_directly("bat", Tuning.WEAPON_MAX_LEVEL)
			_grant_evolve_requirement("bat")

	if is_instance_valid(_player) and not _player.weapon_attacked.is_connected(_on_weapons_player_attacked):
		_player.weapon_attacked.connect(_on_weapons_player_attacked)


func _process_weapons_mode(delta: float, real_dt: float, elapsed_real: float) -> void:
	if elapsed_real >= _next_log_sec:
		_next_log_sec += Tuning.AUTOPLAY_WEAPONS_LOG_INTERVAL
		_print_weapons_status_log(elapsed_real)

	if elapsed_real >= Tuning.AUTOPLAY_WEAPONS_MAX_DURATION:
		print("[Autoplay-Weapons] 达到 %.0fs 时长上限，进入结算" % Tuning.AUTOPLAY_WEAPONS_MAX_DURATION)
		_force_timeout_finish()
		return

	if get_tree().paused:
		return
	if not is_instance_valid(_player) or RunState.run_ended or not RunState.run_active:
		return

	# 4 格武器栏都满时截 hud_weapons.png
	if not _w_shot_hud_weapons and RunState.build != null and RunState.build.get_weapon_count() >= Tuning.WEAPON_MAX_SLOTS and elapsed_real >= 0.8:
		_w_shot_hud_weapons = true
		_capture_after_delay(0.15, "hud_weapons.png")

	# --all-weapons：每 20 秒换一组 4 把武器，保证 240 秒内 12 把全部出场并造成伤害（刚进化尚未拍 evolved.png 时暂缓换组）
	if _w_all_weapons and RunState.build != null and not (_w_has_evolved and not _w_shot_evolved):
		_w_swap_timer -= real_dt
		if _w_swap_timer <= 0.0:
			_w_swap_timer = Tuning.AUTOPLAY_WEAPONS_SWAP_INTERVAL
			_swap_next_weapon_batch()

	_bomb_cd = maxf(0.0, _bomb_cd - delta)
	_dash_cd = maxf(0.0, _dash_cd - delta)
	_nav_refresh_timer = maxf(0.0, _nav_refresh_timer - delta)

	# 全部截图齐全后（含 12 把武器 + 进化）若已经打满且过了 70 秒，稍等 8 秒提前收尾拍 result.png
	var all_12_done: bool = _w_shot_weapons.size() >= WeaponDefs.ALL_WEAPON_IDS.size()
	var evo_done: bool = (not _w_force_evolve) or (_w_shot_evolve_choice and _w_shot_evolved)
	if all_12_done and evo_done and _w_shot_hud_weapons and elapsed_real >= 65.0:
		_w_post_all_shots_timer += real_dt
		if _w_post_all_shots_timer >= 8.0:
			print("[Autoplay-Weapons] 全部 12 把武器与进化截图已完成，提前进入结算")
			_force_timeout_finish()
			return

	_step_weapons_ai(delta)


func _swap_next_weapon_batch() -> void:
	if RunState.build == null:
		return
	_w_swap_round += 1
	var next_batch: Array[String] = []
	if _w_swap_round == 1:
		next_batch = ["bat", "katana", "nailgun", "shotgun"]
	elif _w_swap_round == 2:
		next_batch = ["flail", "pan", "chair", "fish"]
	else:
		# 优先把还没截到首次伤害图的武器排入本组，再随机补齐到 4 把
		var missing: Array[String] = []
		var others: Array[String] = []
		for wid: String in WeaponDefs.ALL_WEAPON_IDS:
			if not _w_shot_weapons.has(wid):
				missing.append(wid)
			else:
				others.append(wid)
		missing.shuffle()
		others.shuffle()
		for wid: String in missing:
			if next_batch.size() < Tuning.WEAPON_MAX_SLOTS:
				next_batch.append(wid)
		for wid: String in others:
			if next_batch.size() < Tuning.WEAPON_MAX_SLOTS:
				next_batch.append(wid)

	RunState.build.set_weapon_loadout(next_batch, 3)
	if _w_force_evolve and not _w_has_evolved and not next_batch.is_empty():
		var evo_candidate: String = "bat" if next_batch.has("bat") else next_batch[0]
		RunState.build.set_weapon_level_directly(evo_candidate, Tuning.WEAPON_MAX_LEVEL)
		_grant_evolve_requirement(evo_candidate)
	print("[Autoplay-Weapons] 第 %d 轮切换武器组: %s" % [_w_swap_round, RunState.build.get_active_weapons_log_text()])


func _grant_evolve_requirement(weapon_id: String) -> void:
	if RunState.build == null or weapon_id.is_empty():
		return
	var req_item: String = WeaponDefs.get_evolve_item_id(weapon_id)
	if not req_item.is_empty():
		RunState.build.grant_item_directly(req_item)
		return
	var req_branch: String = WeaponDefs.get_evolve_dodge_branch(weapon_id)
	var req_min: int = WeaponDefs.get_evolve_dodge_min(weapon_id)
	if not req_branch.is_empty() and req_min > 0:
		var branch_nodes: Array[String] = DodgeTreeDefs.get_branch_node_ids(req_branch)
		var granted: int = RunState.build.get_dodge_branch_count(req_branch)
		for nid: String in branch_nodes:
			if granted >= req_min:
				break
			if RunState.build.grant_dodge_node_directly(nid):
				granted += 1


func _step_weapons_ai(delta: float) -> void:
	_player.external_attack = false
	_player.external_dash = false
	_player.external_throw_bomb = false
	_player.external_drop_bomb = false

	var ppos: Vector3 = _player.global_position
	if _strafe_timer > 0.0:
		_strafe_timer = maxf(0.0, _strafe_timer - delta)
	if ppos.distance_squared_to(_last_check_pos) < 0.25 * 0.25:
		_stuck_timer += delta
		if _stuck_timer >= 1.3:
			_stuck_timer = 0.0
			_strafe_timer = 0.72
			_strafe_sign = -_strafe_sign
			_player.external_attack = true
			if _dash_cd <= 0.0:
				_player.external_dash = true
				_dash_cd = 1.2
	else:
		_stuck_timer = 0.0
		_last_check_pos = ppos

	# 1. 寻找附近警察、家具、墙板与补给
	var nearest_cop: Police = _find_nearest_alive_police(ppos, 26.0)
	var cop_dist: float = nearest_cop.global_position.distance_to(ppos) if nearest_cop != null else 999.0
	var near_furn: Breakable = _find_nearest_breakable(ppos, 14.0)
	var near_wall: WallPanel = _find_nearest_wall_panel(ppos, 14.0)
	var pickup: Node3D = _find_nearest_pickup(ppos, 10.0 if _player.hp < 65 else 4.2)

	var move_target: Vector3 = ppos
	var aim_target: Vector3 = ppos + Vector3(0.0, 0.0, -4.0)
	var has_aim: bool = false

	if pickup != null and _player.hp < 65:
		move_target = pickup.global_position
	elif nearest_cop != null and cop_dist <= 15.0:
		move_target = nearest_cop.global_position
		aim_target = nearest_cop.global_position
		has_aim = true
		if cop_dist <= 3.0:
			_player.external_attack = true
	elif near_furn != null:
		move_target = near_furn.global_position
		aim_target = near_furn.global_position
		has_aim = true
		if near_furn.global_position.distance_to(ppos) <= 3.0:
			_player.external_attack = true
	elif near_wall != null:
		var wp_pt: Vector3 = near_wall.get_closest_point_to(Vector3(ppos.x, 1.0, ppos.z))
		move_target = wp_pt
		aim_target = wp_pt
		has_aim = true
		if Vector2(wp_pt.x - ppos.x, wp_pt.z - ppos.z).length() <= 3.0:
			_player.external_attack = true
	else:
		_target_building_timer -= delta
		if _target_building_rec.is_empty() or _target_building_timer <= 0.0:
			_pick_next_roam_building(ppos)
		if not _target_building_rec.is_empty():
			var wb_t: Rect2 = _target_building_rec["world_bounds"] as Rect2
			move_target = Vector3(wb_t.get_center().x, 0.0, wb_t.get_center().y)
			if wb_t.has_point(Vector2(ppos.x, ppos.z)):
				_visited_buildings[String(_target_building_rec["id"])] = true

	# 无论目标多远，只要近身 2.8m 内有警察/家具/墙板就持续左键挥近战，保证所有近战武器轮换命中
	if not _player.external_attack:
		if nearest_cop != null and cop_dist <= 2.9:
			aim_target = nearest_cop.global_position
			has_aim = true
			_player.external_attack = true
		elif near_furn != null and near_furn.global_position.distance_to(ppos) <= 2.9:
			aim_target = near_furn.global_position
			has_aim = true
			_player.external_attack = true
		elif near_wall != null and near_wall.global_position.distance_to(ppos) <= 2.9:
			aim_target = near_wall.global_position
			has_aim = true
			_player.external_attack = true

	# 偶尔冲撞贴近或触发进化电锯人冲撞
	if _dash_cd <= 0.0 and nearest_cop != null and cop_dist >= 3.2 and cop_dist <= 7.5:
		_player.external_dash = true
		_dash_cd = 2.6

	var move_dir: Vector3 = _compute_nav_move_dir(ppos, move_target)
	if _strafe_timer > 0.0:
		var side := Vector3(-move_dir.z, 0.0, move_dir.x) * _strafe_sign
		move_dir = (move_dir * 0.45 + side * 0.85).normalized()

	_player.external_move_dir = move_dir
	if has_aim:
		_set_aim(aim_target)
	elif move_dir.length_squared() > 0.01:
		_set_aim(ppos + move_dir * 4.0)


func _find_nearest_wall_panel(from_pos: Vector3, max_dist: float) -> WallPanel:
	var best: WallPanel = null
	var best_d2: float = max_dist * max_dist
	for node: Node in get_tree().get_nodes_in_group(&"wall_panels"):
		if not is_instance_valid(node) or not (node is WallPanel):
			continue
		var wp: WallPanel = node as WallPanel
		if wp.is_broken() or wp.is_lintel:
			continue
		var d2: float = wp.global_position.distance_squared_to(from_pos)
		if d2 < best_d2:
			best_d2 = d2
			best = wp
	return best


func _on_weapons_damage_recorded(weapon_id: String, _dmg: int, _total_dmg: int) -> void:
	if _exiting or _mode != "weapons" or weapon_id.is_empty():
		return
	if not _w_shot_weapons.has(weapon_id):
		_w_shot_weapons[weapon_id] = true
		print("[Autoplay-Weapons] 武器首次造成伤害 -> 截图 w_%s.png (%d/12)" % [weapon_id, _w_shot_weapons.size()])
		_capture_after_delay(0.05, "w_%s.png" % weapon_id)
	if _w_has_evolved and not _w_shot_evolved and _w_evolved_weapon_ids.has(weapon_id):
		_w_shot_evolved = true
		print("[Autoplay-Weapons] 进化武器首次命中 -> 截图 evolved.png")
		_capture_after_delay(0.05, "evolved.png")


func _on_weapons_evolved(weapon_id: String, evolved_name: String) -> void:
	if _mode != "weapons":
		return
	_w_has_evolved = true
	_w_evolved_weapon_ids[weapon_id] = true
	print("[Autoplay-Weapons] 武器进化成功: %s -> %s" % [weapon_id, evolved_name])


func _on_weapons_player_attacked(weapon_id: String, evolved: bool) -> void:
	if _exiting or _mode != "weapons":
		return
	if evolved and _w_has_evolved and not _w_shot_evolved:
		_w_shot_evolved = true
		print("[Autoplay-Weapons] 进化武器首次攻击 (%s) -> 截图 evolved.png" % weapon_id)
		_capture_after_delay(0.06, "evolved.png")


func _print_weapons_status_log(elapsed_real: float) -> void:
	var fps: int = int(roundf(Engine.get_frames_per_second()))
	var w_list: String = RunState.build.get_active_weapons_log_text() if RunState.build != null else "无"
	var dmg_parts: Array[String] = []
	if RunState.build != null:
		for wid: String in WeaponDefs.ALL_WEAPON_IDS:
			var d: int = RunState.build.get_weapon_damage(wid)
			if d > 0:
				dmg_parts.append("%s:%d" % [WeaponDefs.get_weapon_name(wid), d])
	var dmg_txt: String = ", ".join(dmg_parts) if not dmg_parts.is_empty() else "0"
	print(
		"[Autoplay-Weapons %3.0fs] 武器[%s] | 累计伤害(%d/12): %s | %d FPS" % [
			elapsed_real,
			w_list,
			_w_shot_weapons.size(),
			dmg_txt,
			fps,
		]
	)


# === 平衡 1 --autoplay=balance 闪避 / 前摇 / 霸体 / 成长曲线自检 ===

func _init_balance_mode() -> void:
	_b_give_fish = bool(_world.call("is_give_fish")) if (is_instance_valid(_world) and _world.has_method("is_give_fish")) else false
	_b_shot_telegraph = false
	_b_shot_perfect_dodge = false
	_b_shot_super_armor = false
	_b_shot_fish_crit = false
	_b_hits_taken = 0
	_b_damage_taken = 0
	_b_fish_crits = 0
	_b_wanted_at_120s = -1
	_b_summary_printed = false
	_b_random_dash_timer = randf_range(3.0, 5.0)
	_b_super_armor_by_tier = {
		"guard": 0,
		"patrol": 0,
		"dog": 0,
		"swat": 0,
		"riot": 0,
	}

	if _b_give_fish and RunState.build != null:
		RunState.build.set_weapon_loadout(["fish"], 1)

	if is_instance_valid(_player):
		if not _player.player_hurt.is_connected(_on_balance_player_hurt):
			_player.player_hurt.connect(_on_balance_player_hurt)
		if not _player.perfect_dodge_triggered.is_connected(_on_balance_perfect_dodge):
			_player.perfect_dodge_triggered.connect(_on_balance_perfect_dodge)
		if not _player.fish_crit_triggered.is_connected(_on_balance_fish_crit):
			_player.fish_crit_triggered.connect(_on_balance_fish_crit)

	if is_instance_valid(_police_director):
		if not _police_director.police_windup_started.is_connected(_on_balance_police_windup):
			_police_director.police_windup_started.connect(_on_balance_police_windup)
		if not _police_director.police_super_armor_entered.is_connected(_on_balance_super_armor):
			_police_director.police_super_armor_entered.connect(_on_balance_super_armor)


func _process_balance_mode(delta: float, real_dt: float, elapsed_real: float) -> void:
	if _b_wanted_at_120s < 0 and elapsed_real >= 120.0:
		_b_wanted_at_120s = Investigation.wanted_level

	if elapsed_real >= _next_log_sec:
		_next_log_sec += Tuning.AUTOPLAY_BALANCE_LOG_INTERVAL
		_print_balance_status_log(elapsed_real)

	if elapsed_real >= Tuning.AUTOPLAY_BALANCE_MAX_DURATION:
		print("[Autoplay-Balance] 达到 %.0fs 时长上限，结束本局并进入结算" % Tuning.AUTOPLAY_BALANCE_MAX_DURATION)
		_force_timeout_finish()
		return

	if get_tree().paused:
		return
	if not is_instance_valid(_player) or RunState.run_ended or not RunState.run_active:
		return

	_bomb_cd = maxf(0.0, _bomb_cd - delta)
	_dash_cd = maxf(0.0, _dash_cd - delta)
	_nav_refresh_timer = maxf(0.0, _nav_refresh_timer - delta)
	_b_random_dash_timer = maxf(0.0, _b_random_dash_timer - real_dt)

	_step_balance_ai(delta)


func _step_balance_ai(delta: float) -> void:
	_player.external_attack = false
	_player.external_dash = false
	_player.external_throw_bomb = false
	_player.external_drop_bomb = false

	var ppos: Vector3 = _player.global_position

	# 0. 防卡住检测
	if _strafe_timer > 0.0:
		_strafe_timer = maxf(0.0, _strafe_timer - delta)
	if ppos.distance_squared_to(_last_check_pos) < 0.25 * 0.25:
		_stuck_timer += delta
		if _stuck_timer >= 1.4:
			_stuck_timer = 0.0
			_strafe_timer = 0.72
			_strafe_sign = -_strafe_sign
			_player.external_attack = true
	else:
		_stuck_timer = 0.0
		_last_check_pos = ppos

	# 1. 检测近战警察攻击前摇：距离 < 2.0m 且剩余约 0.15s 时尝试冲刺完美闪避
	var windup_cop: Police = null
	var windup_rem: float = 99.0
	var early_windup_near: bool = false
	for node: Node in get_tree().get_nodes_in_group(&"police"):
		if not is_instance_valid(node) or not (node is Police):
			continue
		var cop: Police = node as Police
		if not cop.is_in_melee_windup():
			continue
		var d_xz: float = Vector2(cop.global_position.x - ppos.x, cop.global_position.z - ppos.z).length()
		if d_xz >= 2.0:
			continue
		var rem: float = cop.get_windup_remaining()
		if rem >= 0.0 and rem <= 0.165:
			if rem < windup_rem:
				windup_rem = rem
				windup_cop = cop
		elif rem > 0.165:
			early_windup_near = true

	if windup_cop != null and _player.can_dash():
		var away := Vector3(ppos.x - windup_cop.global_position.x, 0.0, ppos.z - windup_cop.global_position.z)
		if away.length_squared() < 0.001:
			away = Vector3(1.0, 0.0, 0.0)
		else:
			away = away.normalized()
		var side := Vector3(-away.z, 0.0, away.x) * _strafe_sign
		var dodge_dir: Vector3 = (away * 0.65 + side * 0.75).normalized()
		_player.external_move_dir = dodge_dir
		_set_aim(windup_cop.global_position)
		_player.external_dash = true
		_dash_cd = 0.35
		_b_random_dash_timer = randf_range(3.0, 5.0)
		return

	# 2. 扫描敌方飞来子弹/炮弹（若可冲刺优先闪避，否则挥击弹反）
	var incoming_proj: Node3D = _find_incoming_projectile(ppos, 2.4)
	if incoming_proj != null:
		var d_pr: float = Vector2(incoming_proj.global_position.x - ppos.x, incoming_proj.global_position.z - ppos.z).length()
		if d_pr <= 1.55 and _player.can_dash():
			var to_pr := Vector3(incoming_proj.global_position.x - ppos.x, 0.0, incoming_proj.global_position.z - ppos.z).normalized()
			var perp := Vector3(-to_pr.z, 0.0, to_pr.x) * _strafe_sign
			_player.external_move_dir = perp
			_player.external_dash = true
			_dash_cd = 0.40
			_b_random_dash_timer = randf_range(3.0, 5.0)
			return
		else:
			_set_aim(incoming_proj.global_position)
			_player.external_attack = true

	# 3. 扫描附近警察、掉落与家具
	var nearest_cop: Police = _find_nearest_alive_police(ppos, 24.0)
	var cop_dist: float = nearest_cop.global_position.distance_to(ppos) if nearest_cop != null else 999.0
	var cops_close: int = _count_alive_police_within(ppos, 5.5)
	var pickup_target: Node3D = _find_nearest_pickup(ppos, 10.0 if _player.hp < int(float(_player.max_hp) * 0.65) else 5.0)

	# 战斗决策：若有近身警察正在前摇早期（>0.165s），暂缓挥棒避免打断前摇，等待完美闪避
	if nearest_cop != null and cop_dist <= 2.5 and not early_windup_near:
		_set_aim(nearest_cop.global_position)
		_player.external_attack = true
	if cops_close >= 4 and _player.bomb_count > 0 and _bomb_cd <= 0.0 and nearest_cop != null:
		_set_aim(nearest_cop.global_position)
		_player.external_throw_bomb = true
		_bomb_cd = 2.8

	var move_target: Vector3 = ppos
	if pickup_target != null and (_player.hp < int(float(_player.max_hp) * 0.65) or pickup_target.is_in_group(&"supply_pickups")):
		move_target = pickup_target.global_position
	elif nearest_cop != null and cop_dist <= 15.0:
		move_target = nearest_cop.global_position
	else:
		_target_building_timer -= delta
		if _target_building_rec.is_empty() or _target_building_timer <= 0.0:
			_pick_next_roam_building(ppos)
		var near_furn: Breakable = _find_nearest_breakable(ppos, 10.0)
		if near_furn != null:
			move_target = near_furn.global_position
			if near_furn.global_position.distance_to(ppos) <= 2.5 and not early_windup_near:
				_set_aim(near_furn.global_position)
				_player.external_attack = true
		elif not _target_building_rec.is_empty():
			var wb_t: Rect2 = _target_building_rec["world_bounds"] as Rect2
			move_target = Vector3(wb_t.get_center().x, 0.0, wb_t.get_center().y)
			if wb_t.has_point(Vector2(ppos.x, ppos.z)):
				_visited_buildings[String(_target_building_rec["id"])] = true

	var touch_furn: Breakable = _find_nearest_breakable(ppos, 2.2)
	if touch_furn != null and not _player.external_attack and not early_windup_near:
		_set_aim(touch_furn.global_position)
		_player.external_attack = true

	var move_dir: Vector3 = _compute_nav_move_dir(ppos, move_target)
	if _strafe_timer > 0.0:
		var side := Vector3(-move_dir.z, 0.0, move_dir.x) * _strafe_sign
		move_dir = (move_dir * 0.45 + side * 0.85).normalized()

	_player.external_move_dir = move_dir
	if not _player.external_attack and not _player.external_throw_bomb and move_dir.length_squared() > 0.01:
		_set_aim(ppos + move_dir * 3.0)

	# 4. 非前摇期按 3~5s 随机节奏冲刺
	if _b_random_dash_timer <= 0.0 and not early_windup_near and _player.can_dash():
		_player.external_dash = true
		_dash_cd = 0.8
		_b_random_dash_timer = randf_range(3.0, 5.0)


func _pick_balance_choice_index(opts: Array[Dictionary]) -> int:
	if _b_give_fish:
		for i: int in range(opts.size()):
			var ct: String = String(opts[i].get("choice_type", "item"))
			var wid: String = String(opts[i].get("weapon_id", ""))
			if wid == "fish" and (ct == "weapon_upgrade" or ct == "evolution"):
				return i
		for i: int in range(opts.size()):
			if String(opts[i].get("choice_type", "item")) == "item":
				return i
	return 0


func _on_balance_player_hurt(damage: int, _source_pos: Vector3, _is_paralyzed: bool) -> void:
	if _mode != "balance_legacy":
		return
	_b_hits_taken += 1
	_b_damage_taken += maxi(0, damage)


func _on_balance_police_windup(police: Police) -> void:
	if _exiting or _mode != "balance_legacy" or _b_shot_telegraph or not is_instance_valid(_player) or not is_instance_valid(police):
		return
	if police.global_position.distance_to(_player.global_position) <= 12.0:
		_b_shot_telegraph = true
		print("[Autoplay-Balance] 捕捉到近战前摇红闪 -> 截图 telegraph.png")
		_capture_after_delay(0.08, "telegraph.png")


func _on_balance_perfect_dodge(_world_pos: Vector3, _streak: int) -> void:
	if _exiting or _mode != "balance_legacy" or _b_shot_perfect_dodge:
		return
	_b_shot_perfect_dodge = true
	print("[Autoplay-Balance] 触发完美闪避 -> 截图 perfect_dodge.png")
	_capture_after_delay(0.03, "perfect_dodge.png")


func _on_balance_super_armor(police: Police, tier: int) -> void:
	if _mode != "balance_legacy":
		return
	var spec: Dictionary = PoliceTiers.get_spec(tier)
	var key: String = String(spec.get("key", "guard"))
	_b_super_armor_by_tier[key] = int(_b_super_armor_by_tier.get(key, 0)) + 1
	if not _exiting and not _b_shot_super_armor and is_instance_valid(_player) and is_instance_valid(police):
		if police.global_position.distance_to(_player.global_position) <= 14.0:
			_b_shot_super_armor = true
			print("[Autoplay-Balance] 警察触发霸体 (%s) -> 截图 super_armor.png" % key)
			_capture_after_delay(0.05, "super_armor.png")


func _on_balance_fish_crit(_world_pos: Vector3, _dmg: int) -> void:
	if _mode != "balance_legacy":
		return
	_b_fish_crits += 1
	if not _exiting and not _b_shot_fish_crit:
		_b_shot_fish_crit = true
		print("[Autoplay-Balance] 触发咸鱼 100 伤暴击 -> 截图 fish_crit.png")
		_capture_after_delay(0.04, "fish_crit.png")


func _print_balance_status_log(elapsed_real: float) -> void:
	var lv: int = Investigation.wanted_level
	var pct: float = Investigation.get_level_ratio() * 100.0
	var hp_cur: int = _player.hp if is_instance_valid(_player) else 0
	var hp_max: int = _player.max_hp if is_instance_valid(_player) else 100
	var dashes: int = _player.dash_count if is_instance_valid(_player) else 0
	var pdodges: int = _player.perfect_dodge_count if is_instance_valid(_player) else 0
	var cops: int = _police_director.get_active_police_count() if is_instance_valid(_police_director) else 0
	var fps: int = int(roundf(Engine.get_frames_per_second()))
	print(
		"[Autoplay-Balance %3.0fs] 通缉 Lv.%d (%.0f%%) | HP %d/%d | 冲刺 %d | 完美闪避 %d | 受击 %d 次 (-%d HP) | 警察 %d | %d FPS" % [
			elapsed_real,
			lv,
			pct,
			hp_cur,
			hp_max,
			dashes,
			pdodges,
			_b_hits_taken,
			_b_damage_taken,
			cops,
			fps,
		]
	)


func _print_balance_summary(elapsed_real: float) -> void:
	if _b_summary_printed:
		return
	_b_summary_printed = true
	var mins: float = maxf(elapsed_real / 60.0, 0.01)
	var dashes: int = _player.dash_count if is_instance_valid(_player) else 0
	var pdodges: int = _player.perfect_dodge_count if is_instance_valid(_player) else 0
	var dash_per_min: float = float(dashes) / mins
	var hits_per_min: float = float(_b_hits_taken) / mins
	var pdodge_ratio: float = (float(pdodges) / float(maxi(dashes, 1))) * 100.0
	var lv120_str: String = "Lv.%d" % _b_wanted_at_120s if _b_wanted_at_120s >= 0 else "未达120s(终局 Lv.%d)" % Investigation.wanted_level
	var sa_total: int = 0
	var sa_parts: PackedStringArray = PackedStringArray()
	var sa_order: Array = [
		["guard", "保安"],
		["patrol", "巡警"],
		["dog", "警犬"],
		["swat", "特警"],
		["riot", "防暴"],
	]
	for entry_v: Variant in sa_order:
		var entry: Array = entry_v as Array
		var k: String = String(entry[0])
		var lbl: String = String(entry[1])
		var c: int = int(_b_super_armor_by_tier.get(k, 0))
		sa_total += c
		sa_parts.append("%s:%d" % [lbl, c])

	print("=== [Autoplay-Balance 终局汇总] ===")
	print("  存活用时: %.1fs | 终局通缉: Lv.%d | 120s 通缉等级: %s | 最终血量上限: %d" % [
		elapsed_real, Investigation.wanted_level, lv120_str, _player.max_hp if is_instance_valid(_player) else 100
	])
	print("  每分钟冲刺: %.2f 次/分 (总计 %d) | 每分钟受击: %.2f 次/分 (总计 %d 次, -%d HP)" % [
		dash_per_min, dashes, hits_per_min, _b_hits_taken, _b_damage_taken
	])
	print("  完美闪避占比: %.1f%% (%d/%d) | 咸鱼暴击次数: %d" % [
		pdodge_ratio, pdodges, dashes, _b_fish_crits
	])
	print("  各兵种霸体触发次数 (总计 %d): %s" % [sa_total, ", ".join(sa_parts)])
	print("  截图完成情况: telegraph=%s | perfect_dodge=%s | super_armor=%s | fish_crit=%s" % [
		str(_b_shot_telegraph), str(_b_shot_perfect_dodge), str(_b_shot_super_armor), str(_b_shot_fish_crit)
	])


# === 平衡 2 --autoplay=dodge 闪避技能树与三选一混抽自检 ===

func _init_dodge_mode() -> void:
	_d_branch = String(_world.call("get_dodge_branch")).to_lower() if (is_instance_valid(_world) and _world.has_method("get_dodge_branch")) else ""
	_d_pick_test = bool(_world.call("is_dodge_pick_test")) if (is_instance_valid(_world) and _world.has_method("is_dodge_pick_test")) else false
	if not _d_pick_test and not DodgeTreeDefs.ALL_BRANCHES.has(_d_branch):
		_d_branch = "iron"

	_d_node_triggers.clear()
	_d_node_shots.clear()
	_d_shot_choice = false
	_d_choice_count = 0
	_d_choice_max_dodge_violated = 0
	_d_guarantee_hits.clear()
	_d_summary_printed = false
	_d_air_bomb_cd = 9.0
	_b_random_dash_timer = randf_range(2.2, 3.8)

	if RunState.build != null:
		if not RunState.build.dodge_node_triggered.is_connected(_on_dodge_node_triggered):
			RunState.build.dodge_node_triggered.connect(_on_dodge_node_triggered)

		if not _d_pick_test:
			RunState.build.grant_dodge_branch_full(_d_branch)
			for nid: String in DodgeTreeDefs.get_branch_node_ids(_d_branch):
				_d_node_triggers[nid] = 0

			# 按世界种子随机抽取 2 把武器加入构筑（机动分支保底含至少 1 把自动武器以验证漂移射击）
			var rng := RandomNumberGenerator.new()
			var seed_val: int = int(_world.call("get_seed")) if (is_instance_valid(_world) and _world.has_method("get_seed")) else 1
			rng.seed = seed_val * 31 + _d_branch.hash()

			var pool_all: Array[String] = []
			var pool_auto: Array[String] = []
			for wid: String in WeaponDefs.ALL_WEAPON_IDS:
				if wid == "bat":
					continue
				pool_all.append(wid)
				if not WeaponDefs.is_melee(wid):
					pool_auto.append(wid)

			var picked_weapons: Array[String] = []
			if _d_branch == "mobility" and not pool_auto.is_empty():
				var auto_idx: int = rng.randi_range(0, pool_auto.size() - 1)
				var first_w: String = pool_auto[auto_idx]
				picked_weapons.append(first_w)
				pool_all.erase(first_w)
			while picked_weapons.size() < 2 and not pool_all.is_empty():
				var idx: int = rng.randi_range(0, pool_all.size() - 1)
				picked_weapons.append(pool_all[idx])
				pool_all.remove_at(idx)
			for wid: String in picked_weapons:
				RunState.build.add_weapon(wid, 1)

			print("[Autoplay-Dodge] 已点满分支 %s (%s 5/5) | 武器: %s" % [
				_d_branch,
				DodgeTreeDefs.get_branch_name(_d_branch),
				RunState.build.get_active_weapons_log_text(),
			])
		else:
			print("[Autoplay-Dodge-Pick] 普通开局，三选一优先选闪避节点，最长运行 %.0fs" % Tuning.AUTOPLAY_DODGE_PICK_TEST_DURATION)


func _process_dodge_mode(delta: float, real_dt: float, elapsed_real: float) -> void:
	if elapsed_real >= _next_log_sec:
		_next_log_sec += Tuning.AUTOPLAY_DODGE_LOG_INTERVAL
		_print_dodge_status_log(elapsed_real)

	var max_dur: float = Tuning.AUTOPLAY_DODGE_PICK_TEST_DURATION if _d_pick_test else Tuning.AUTOPLAY_DODGE_MAX_DURATION
	if elapsed_real >= max_dur:
		print("[Autoplay-Dodge] 达到 %.0fs 时长上限，结束本局并进入结算" % max_dur)
		_force_timeout_finish()
		return

	if get_tree().paused:
		return
	if not is_instance_valid(_player) or RunState.run_ended or not RunState.run_active:
		return

	_bomb_cd = maxf(0.0, _bomb_cd - delta)
	_dash_cd = maxf(0.0, _dash_cd - delta)
	_nav_refresh_timer = maxf(0.0, _nav_refresh_timer - delta)
	_b_random_dash_timer = maxf(0.0, _b_random_dash_timer - real_dt)
	_d_air_bomb_cd = maxf(0.0, _d_air_bomb_cd - real_dt)

	_step_dodge_ai(delta)


func _step_dodge_ai(delta: float) -> void:
	_player.external_attack = false
	_player.external_dash = false
	_player.external_throw_bomb = false
	_player.external_drop_bomb = false

	var ppos: Vector3 = _player.global_position

	# 0. 防卡住检测
	if _strafe_timer > 0.0:
		_strafe_timer = maxf(0.0, _strafe_timer - delta)
	if ppos.distance_squared_to(_last_check_pos) < 0.25 * 0.25:
		_stuck_timer += delta
		if _stuck_timer >= 1.35:
			_stuck_timer = 0.0
			_strafe_timer = 0.72
			_strafe_sign = -_strafe_sign
			_player.external_attack = true
			if _player.can_dash():
				_player.external_dash = true
	else:
		_stuck_timer = 0.0
		_last_check_pos = ppos

	# 0.5 机动分支腾空时立即空中冲刺，触发 mobility_t5
	if not _d_pick_test and _d_branch == "mobility" and _player.is_airborne() and _player.can_dash() and ppos.y >= 0.35:
		var air_dir: Vector3 = _player.external_move_dir
		if air_dir.length_squared() < 0.01:
			air_dir = Vector3(1.0, 0.0, 0.0)
		_player.external_move_dir = air_dir.normalized()
		_player.external_dash = true
		_dash_cd = 0.45
		return

	# 1. 沿用 balance 完美闪避策略：近战警察前摇末端尝试冲刺闪避
	var windup_dist_lim: float = 2.35 if (not _d_pick_test and _d_branch == "phantom") else 2.0
	var windup_rem_lim: float = 0.22 if (not _d_pick_test and _d_branch == "phantom") else 0.165
	var windup_cop: Police = null
	var windup_rem: float = 99.0
	var early_windup_near: bool = false
	for node: Node in get_tree().get_nodes_in_group(&"police"):
		if not is_instance_valid(node) or not (node is Police):
			continue
		var cop: Police = node as Police
		if not cop.is_in_melee_windup():
			continue
		var d_xz: float = Vector2(cop.global_position.x - ppos.x, cop.global_position.z - ppos.z).length()
		if d_xz >= windup_dist_lim:
			continue
		var rem: float = cop.get_windup_remaining()
		if rem >= 0.0 and rem <= windup_rem_lim:
			if rem < windup_rem:
				windup_rem = rem
				windup_cop = cop
		elif rem > windup_rem_lim:
			early_windup_near = true

	if windup_cop != null and _player.can_dash():
		var away := Vector3(ppos.x - windup_cop.global_position.x, 0.0, ppos.z - windup_cop.global_position.z)
		if away.length_squared() < 0.001:
			away = Vector3(1.0, 0.0, 0.0)
		else:
			away = away.normalized()
		var side := Vector3(-away.z, 0.0, away.x) * _strafe_sign
		var dodge_dir: Vector3 = (away * 0.65 + side * 0.75).normalized()
		_player.external_move_dir = dodge_dir
		_set_aim(windup_cop.global_position)
		_player.external_dash = true
		_dash_cd = 0.30
		_b_random_dash_timer = randf_range(2.2, 3.8)
		return

	# 2. 敌方子弹/炮弹完美闪避反射
	var incoming_proj: Node3D = _find_incoming_projectile(ppos, 2.5)
	if incoming_proj != null:
		var d_pr: float = Vector2(incoming_proj.global_position.x - ppos.x, incoming_proj.global_position.z - ppos.z).length()
		if d_pr <= 1.65 and _player.can_dash():
			var to_pr := Vector3(incoming_proj.global_position.x - ppos.x, 0.0, incoming_proj.global_position.z - ppos.z)
			to_pr = to_pr.normalized() if to_pr.length_squared() > 0.001 else Vector3.RIGHT
			var perp := Vector3(-to_pr.z, 0.0, to_pr.x) * _strafe_sign
			_player.external_move_dir = perp
			_player.external_dash = true
			_dash_cd = 0.35
			_b_random_dash_timer = randf_range(2.2, 3.8)
			return
		else:
			_set_aim(incoming_proj.global_position)
			_player.external_attack = true

	# 3. 扫描附近警察、坦克、补给与家具
	var nearest_cop: Police = _find_nearest_alive_police(ppos, 26.0)
	var cop_dist: float = nearest_cop.global_position.distance_to(ppos) if nearest_cop != null else 999.0
	var cops_close: int = _count_alive_police_within(ppos, 6.5)
	var active_tank: ArmoredTank = _police_director.get_active_tank() if is_instance_valid(_police_director) else null
	var pickup_target: Node3D = _find_nearest_pickup(ppos, 10.0 if _player.hp < int(float(_player.max_hp) * 0.65) else 4.8)

	# 3.5 铁肩分支专属：主动朝警察群/盾牌/装甲车冲撞
	if not _d_pick_test and _d_branch == "iron" and _player.can_dash() and _dash_cd <= 0.0:
		var charge_target_pos := Vector3.ZERO
		var has_charge_target: bool = false
		if active_tank != null and active_tank.global_position.distance_to(ppos) <= 13.0:
			charge_target_pos = active_tank.global_position
			has_charge_target = true
		else:
			var best_cluster_cop: Police = _find_iron_charge_target(ppos)
			if best_cluster_cop != null:
				charge_target_pos = best_cluster_cop.global_position
				has_charge_target = true
		if has_charge_target:
			var cdir := Vector3(charge_target_pos.x - ppos.x, 0.0, charge_target_pos.z - ppos.z)
			if cdir.length_squared() > 0.04:
				cdir = cdir.normalized()
				_player.external_move_dir = cdir
				_set_aim(charge_target_pos)
				_player.external_dash = true
				_dash_cd = 0.70
				_b_random_dash_timer = randf_range(2.4, 3.8)
				return

	# 3.6 机动分支偶尔脚下放炸弹起跳以测试空中冲刺（mobility_t5）
	if not _d_pick_test and _d_branch == "mobility" and _d_air_bomb_cd <= 0.0 and _player.bomb_count > 0 and _player.hp > 58 and not _player.is_airborne():
		_player.external_drop_bomb = true
		_d_air_bomb_cd = 16.0
		_bomb_cd = 2.0

	# 4. 常规战斗与游走决策
	if nearest_cop != null and cop_dist <= 2.5 and not early_windup_near:
		_set_aim(nearest_cop.global_position)
		_player.external_attack = true
	if cops_close >= 4 and _player.bomb_count > 0 and _bomb_cd <= 0.0 and nearest_cop != null:
		_set_aim(nearest_cop.global_position)
		_player.external_throw_bomb = true
		_bomb_cd = 2.8

	var move_target: Vector3 = ppos
	if pickup_target != null and (_player.hp < int(float(_player.max_hp) * 0.65) or pickup_target.is_in_group(&"supply_pickups")):
		move_target = pickup_target.global_position
	elif nearest_cop != null and cop_dist <= 16.0:
		move_target = nearest_cop.global_position
	else:
		_target_building_timer -= delta
		if _target_building_rec.is_empty() or _target_building_timer <= 0.0:
			_pick_next_roam_building(ppos)
		var near_furn: Breakable = _find_nearest_breakable(ppos, 10.0)
		if near_furn != null:
			move_target = near_furn.global_position
			if near_furn.global_position.distance_to(ppos) <= 2.5 and not early_windup_near:
				_set_aim(near_furn.global_position)
				_player.external_attack = true
		elif not _target_building_rec.is_empty():
			var wb_t: Rect2 = _target_building_rec["world_bounds"] as Rect2
			move_target = Vector3(wb_t.get_center().x, 0.0, wb_t.get_center().y)
			if wb_t.has_point(Vector2(ppos.x, ppos.z)):
				_visited_buildings[String(_target_building_rec["id"])] = true

	var touch_furn: Breakable = _find_nearest_breakable(ppos, 2.2)
	if touch_furn != null and not _player.external_attack and not early_windup_near:
		_set_aim(touch_furn.global_position)
		_player.external_attack = true

	var move_dir: Vector3 = _compute_nav_move_dir(ppos, move_target)
	if _strafe_timer > 0.0:
		var side := Vector3(-move_dir.z, 0.0, move_dir.x) * _strafe_sign
		move_dir = (move_dir * 0.45 + side * 0.85).normalized()

	_player.external_move_dir = move_dir
	if not _player.external_attack and not _player.external_throw_bomb and move_dir.length_squared() > 0.01:
		_set_aim(ppos + move_dir * 3.0)

	# 5. 非前摇期按节奏冲刺（机动分支更积极连冲，触发烈火战车与漂移射击）
	if _b_random_dash_timer <= 0.0 and not early_windup_near and _player.can_dash():
		_player.external_dash = true
		_dash_cd = 0.55 if _d_branch == "mobility" else 0.80
		_b_random_dash_timer = randf_range(1.4, 2.5) if _d_branch == "mobility" else randf_range(2.8, 4.5)


func _find_iron_charge_target(ppos: Vector3) -> Police:
	var best_cop: Police = null
	var best_score: float = -1.0
	var alive: Array[Police] = []
	for node: Node in get_tree().get_nodes_in_group(&"police"):
		if not is_instance_valid(node) or not (node is Police):
			continue
		var cop: Police = node as Police
		if cop.is_dead() or cop.is_in_caught_pile():
			continue
		var d: float = Vector2(cop.global_position.x - ppos.x, cop.global_position.z - ppos.z).length()
		if d >= 1.2 and d <= 10.5:
			alive.append(cop)

	for cop: Police in alive:
		var d: float = Vector2(cop.global_position.x - ppos.x, cop.global_position.z - ppos.z).length()
		var neighbors: int = 0
		for other: Police in alive:
			if other != cop and other.global_position.distance_squared_to(cop.global_position) <= 4.0 * 4.0:
				neighbors += 1
		var shield_bonus: float = 3.0 if cop.tier == PoliceTiers.Tier.RIOT else 0.0
		var score: float = float(neighbors) * 2.2 + shield_bonus + maxf(0.0, 10.5 - d) * 0.35
		if score > best_score:
			best_score = score
			best_cop = cop
	return best_cop


func _on_dodge_node_triggered(node_id: String, _world_pos: Vector3) -> void:
	if _mode != "dodge" or node_id.is_empty():
		return
	_d_node_triggers[node_id] = int(_d_node_triggers.get(node_id, 0)) + 1
	if not _exiting and not _d_node_shots.has(node_id):
		_d_node_shots[node_id] = true
		print("[Autoplay-Dodge] 节点首次触发: %s (%s) -> 截图 n_%s.png" % [
			node_id, DodgeTreeDefs.get_node_name(node_id), node_id
		])
		_capture_after_delay(0.04, "n_%s.png" % node_id)


func _print_dodge_status_log(elapsed_real: float) -> void:
	var lv: int = Investigation.wanted_level
	var pct: float = Investigation.get_level_ratio() * 100.0
	var hp_cur: int = _player.hp if is_instance_valid(_player) else 0
	var hp_max: int = _player.max_hp if is_instance_valid(_player) else 100
	var dashes: int = _player.dash_count if is_instance_valid(_player) else 0
	var pdodges: int = _player.perfect_dodge_count if is_instance_valid(_player) else 0
	var dash_kills: int = _player.dash_kill_count if is_instance_valid(_player) else 0
	var fps: int = int(roundf(Engine.get_frames_per_second()))
	print(
		"[Autoplay-Dodge %3.0fs] 通缉 Lv.%d (%.0f%%) | HP %d/%d | 闪避 %d | 完美闪避 %d | 冲撞击杀 %d | %d FPS" % [
			elapsed_real,
			lv,
			pct,
			hp_cur,
			hp_max,
			dashes,
			pdodges,
			dash_kills,
			fps,
		]
	)


func _print_dodge_summary(elapsed_real: float) -> void:
	if _d_summary_printed:
		return
	_d_summary_printed = true
	var dashes: int = _player.dash_count if is_instance_valid(_player) else 0
	var pdodges: int = _player.perfect_dodge_count if is_instance_valid(_player) else 0
	var dash_kills: int = _player.dash_kill_count if is_instance_valid(_player) else 0
	var total_kills: int = RunState.total_kills
	var dash_kill_ratio: float = (float(dash_kills) / float(maxi(total_kills, 1))) * 100.0

	print("=== [Autoplay-Dodge 终局汇总] ===")
	print("  模式: %s | 用时: %.1fs | 通缉: Lv.%d | 总闪避: %d | 完美闪避: %d" % [
		"pick-test" if _d_pick_test else ("branch=" + _d_branch),
		elapsed_real,
		Investigation.wanted_level,
		dashes,
		pdodges,
	])
	print("  冲撞击杀占比: %.1f%% (%d/%d)" % [dash_kill_ratio, dash_kills, total_kills])

	var tracked_nodes: Array[String] = []
	if not _d_pick_test:
		tracked_nodes = DodgeTreeDefs.get_branch_flags(_d_branch)
	elif RunState.build != null:
		for nid: String in RunState.build.acquired_dodge_nodes:
			tracked_nodes.append(nid)

	var counts_parts: PackedStringArray = PackedStringArray()
	var zero_nodes: PackedStringArray = PackedStringArray()
	for nid: String in tracked_nodes:
		var c: int = int(_d_node_triggers.get(nid, 0))
		counts_parts.append("%s(%s):%d" % [nid, DodgeTreeDefs.get_node_name(nid), c])
		if c == 0:
			zero_nodes.append("%s(%s)" % [nid, DodgeTreeDefs.get_node_name(nid)])
	print("  节点触发次数: %s" % (", ".join(counts_parts) if not counts_parts.is_empty() else "无"))
	print("  0 次触发节点: %s" % (", ".join(zero_nodes) if not zero_nodes.is_empty() else "无（全部触发）"))

	if _d_pick_test:
		var g_parts: PackedStringArray = PackedStringArray()
		for glv: int in Tuning.DODGE_TREE_GUARANTEE_LEVELS:
			if _d_guarantee_hits.has(glv):
				g_parts.append("#%d=%s" % [glv, str(_d_guarantee_hits[glv])])
			else:
				g_parts.append("#%d=未触发" % glv)
		print("  三选一检验: 总弹出 %d 次 | 保底检查[%s] | 单次>1闪避节点违规次数: %d" % [
			_d_choice_count, ", ".join(g_parts), _d_choice_max_dodge_violated
		])
		if RunState.build != null:
			print("  本局习得闪避节点: %s" % RunState.build.get_dodge_nodes_summary())


func _armor_run() -> void:
	# 隔离增援、选卡和非近战伤害。固定靶位，玩家仍走正常输入、位移、命中和冷却。
	_police_director.process_mode = Node.PROCESS_MODE_DISABLED
	Investigation.set_paused(true)
	Investigation.wanted_level = Tuning.ARMOR_TEST_LEVEL
	Investigation.max_wanted_level = Investigation.wanted_level
	Investigation.progress_changed.emit(Investigation.wanted_level, 0.0, false)
	_player.set_meta("bossrun_invulnerable", true)
	var origin := _player.global_position
	var bounds := _police_director._city_bounds
	for stage in range(3):
		RunState.build.reset_for_run()
		RunState.build.set_weapon_loadout(["bat"], Tuning.ARMOR_TEST_BAT)
		_player.global_position = origin
		_player.velocity = Vector3.ZERO
		var distance: float = Tuning.ARMOR_TEST_DISTANCE[stage]
		var pos := origin + Vector3.FORWARD * distance
		var target: Node3D
		var label: String = ["装甲车", "防暴警", "机甲外甲"][stage]
		if stage == 0:
			var tank := ArmoredTank.new()
			_world.add_child(tank)
			var extra := maxi(0, Investigation.wanted_level - Tuning.WANTED_BOSS_TANK_LEVEL)
			var level_mult := 1.0 + extra * Tuning.BOSS_HP_SCALE_PER_LEVEL
			var health := Investigation.boss_hp(label, Tuning.TANK_MAX_HP, level_mult)
			tank.setup(_player, bounds, pos, 0.0, float(health) / Tuning.TANK_MAX_HP)
			target = tank
		elif stage == 1:
			var cop := Police.new()
			cop.setup(PoliceTiers.Tier.RIOT, _player, [], Investigation.get_police_hp_mult(), Investigation.get_police_damage_mult())
			_world.add_child(cop)
			cop.global_position = pos
			cop._face_player()
			target = cop
		else:
			var mech := PoliceMech.new()
			_world.add_child(mech)
			mech.setup(_player, _world, bounds, pos, false)
			target = mech
		target.set_physics_process(false)
		var cracks: ArmorCracks = target.get("cracks")
		var start := -1.0
		var elapsed := 0.0
		var clock := Time.get_ticks_msec()
		var marked := false
		var broken := false
		print("[Armor] Lv.%d %s 初始耐久=%d 武器=%s" % [Investigation.wanted_level, label, target.get("armor" if stage == 2 else "hp"), RunState.build.get_weapons()])
		while true:
			await get_tree().physics_frame
			var dt := get_physics_process_delta_time()
			elapsed += dt
			if Time.get_ticks_msec() - clock > Tuning.ARMOR_TEST_TIMEOUT * 1000:
				push_error("[Armor] %s 超时，命中 %d 下" % [label, cracks.hits])
				get_tree().quit(1)
				return
			if start < 0.0 and cracks.hits > 0:
				start = elapsed
			if target is ArmoredTank:
				target.tick_armor(dt)
				if not marked and cracks.stacks >= Tuning.ARMOR_CRACK_STACKS - 1:
					marked = true
					_capture_after_delay(0.0, "a1_tank_crack.png")
				if not broken and target.break_left > 0.0:
					broken = true
					_capture_after_delay(Tuning.ARMOR_TEST_SHOT_DELAY, "a2_tank_break.png")
				if target.is_destroyed():
					break
			elif target is Police:
				target.tick_shield(dt)
				if not broken and target.shield_down > 0.0:
					broken = true
					_capture_after_delay(Tuning.ARMOR_TEST_SHOT_DELAY, "a3_shield_fly.png")
				if target.is_dead():
					break
			else:
				cracks.tick(dt, target, Tuning.ARMOR_MECH_HEIGHT, false)
				if not (target as PoliceMech).has_armor():
					_capture_after_delay(Tuning.ARMOR_TEST_SHOT_DELAY, "a4_mech_armor_break.png")
					break
			var offset := pos - _player.global_position
			offset.y = 0.0
			_player.external_aim_pos = pos
			_player.external_move_dir = offset.normalized() * clampf(offset.length() - distance, -1.0, 1.0)
			_player.external_attack = true
		_player.external_attack = false
		_player.external_move_dir = Vector3.ZERO
		print("[Armor] %s 用时 %.2f 秒，命中 %d 下（首击至击杀或碎甲，游戏时间）" % [label, elapsed - start, cracks.hits])
		await get_tree().create_timer(Tuning.ARMOR_TEST_GAP).timeout
		if is_instance_valid(target):
			target.queue_free()
	print("[Armor] 三项测试结束")
	get_tree().quit()


func _capture_skill_shot(filename: String) -> void:
	if _shot_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	if not is_inside_tree():
		return
	_save_screenshot(filename)


func _wait_skill_frames(frames: int) -> void:
	for _i: int in range(maxi(1, frames)):
		if not is_inside_tree():
			return
		await get_tree().physics_frame


func _wait_skill_done(runner: SkillRunner, max_frames: int = 360) -> void:
	for _i: int in range(max_frames):
		if not is_inside_tree() or not is_instance_valid(runner):
			return
		if not runner.is_skill_active():
			return
		await get_tree().physics_frame


func _spawn_skill_test_cop(pos: Vector3, tier_val: int = PoliceTiers.Tier.PATROL, custom_hp: int = -1) -> Police:
	var cop := Police.new()
	cop.setup(tier_val, _player, [], 1.0, 1.0)
	_world.add_child(cop)
	var gy: float = FX.sample_ground_y(pos, _player.global_position.y)
	cop.global_position = Vector3(pos.x, gy, pos.z)
	if custom_hp > 0:
		cop.max_hp = custom_hp
		cop.hp = custom_hp
	cop.force_downed_roll = 1.0
	cop.set_physics_process(false)
	return cop


func _spawn_skill_test_prop(pos: Vector3, mat_type: int = BreakableMaterials.Type.WOOD) -> Breakable:
	var b := Breakable.new()
	b.position = Vector3(pos.x, FX.sample_ground_y(pos, _player.global_position.y) + 0.55, pos.z)
	b.init_material(mat_type)
	_world.add_child(b)
	return b


func _spawn_skill_test_wall(pos: Vector3, is_horiz: bool = false) -> WallPanel:
	var wp := WallPanel.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Palette.WALL_PLASTER
	var cap := StandardMaterial3D.new()
	cap.albedo_color = Color(0.34, 0.32, 0.36)
	wp.setup_panel({
		"wall_id": "skill_test_wall_%d" % Time.get_ticks_usec(),
		"mat_type": BreakableMaterials.Type.WALL_PLASTER,
		"is_horiz": is_horiz,
		"span_a": -1.2,
		"span_b": 1.2,
		"thickness": 0.40,
		"full_height": 2.4,
	}, mat, cap)
	_world.add_child(wp)
	wp.global_position = Vector3(pos.x, FX.sample_ground_y(pos, _player.global_position.y), pos.z)
	return wp


func _uptree_run() -> void:
	# --autoplay=uptree：18 种招式打法各放一遍，再把 12 个武器词条各打 4 秒；打印 [Upt]，有画面时每项拍一张
	_police_director.process_mode = Node.PROCESS_MODE_DISABLED
	Investigation.set_paused(true)
	Investigation.wanted_level = 8
	_player.set_meta("bossrun_invulnerable", true)
	_player.set_meta("nailong_invulnerable_until", Time.get_ticks_msec() + 600000)
	var runner: SkillRunner = _player.get_skill_runner()
	var build: BuildState = RunState.build
	var origin: Vector3 = _player.global_position
	var weak: Array[String] = []
	await _wait_skill_frames(8)
	for sid: String in SkillDefs.get_all_ids():
		for br: String in ["a", "b"]:
			var cops: Array[Police] = _uptree_ring(origin)
			build.skill_slots = [sid, ""]
			build.skill_levels[sid] = Tuning.UPT_SKILL_MAX_LEVEL
			build.skill_branches[sid] = br
			build.skills_changed.emit()
			runner.reset_cooldowns()
			var aim: Vector3 = origin + Vector3(0.0, 0.0, -4.0)
			_player.external_aim_pos = aim
			_player.set("_aim_world_pos", aim)
			_player.set("_aim_dir", Vector3(0.0, 0.0, -1.0))
			await _wait_skill_frames(3)
			runner.try_cast_slot(0)
			await _wait_skill_frames(40)
			await _capture_skill_shot("u_%s_%s.png" % [sid, br])
			await _wait_skill_done(runner)
			await _wait_skill_frames(60)
			_uptree_report("%s·%s" % [SkillDefs.get_short_name(sid), SkillDefs.get_branch_name(sid, br)], cops, weak)
			await _wait_skill_frames(3)
	build.skill_slots = ["", ""]
	build.skills_changed.emit()
	# 每个词条找一把真的带它的武器，真挥 4 秒
	for mod: String in WeaponModDefs.MODS:
		for wid: String in WeaponModDefs.FORKS:
			var lv: int = 0
			for flv: int in WeaponModDefs.FORK_LEVELS:
				if WeaponModDefs.get_fork(wid, flv).has(mod):
					lv = flv
			if lv == 0:
				continue
			build.weapons.assign([{"id": wid, "level": lv, "evolved": false, "mods": [mod]}])
			build.weapons_changed.emit()
			var mods: WeaponMods = _player.get_weapon_mods()
			mods.reset()
			var cops: Array[Police] = _uptree_ring(origin, 3 if mod == "leech" else 600, PoliceTiers.Tier.RIOT if mod == "crack" else PoliceTiers.Tier.PATROL)
			if mod == "pierce":
				for i: int in range(cops.size()):
					cops[i].global_position = origin + Vector3(0.0, 0.0, -1.6 - i * 0.9)
			for c: Police in cops:
				c.set_physics_process(true)
			var wall: Node = _spawn_skill_test_wall(origin + Vector3(0.0, 0.0, -1.5 if mod == "demolish" else -3.0), true)
			_player.external_attack = mod != "charge"
			for i: int in range(24):
				if mod == "charge":
					_player.external_attack = i % 6 == 5
				_player.heal(_player.max_hp)
				await _wait_skill_frames(10)
				if i == 9:
					await _capture_skill_shot("u_mod_%s.png" % mod)
			_player.external_attack = false
			print("[Upt] 词条 %s(%s) 触发=%s" % [WeaponModDefs.get_mod_name(mod), WeaponDefs.get_weapon_name(wid), mods.stats])
			_uptree_report("词条·" + WeaponModDefs.get_mod_name(mod), cops, weak)
			if is_instance_valid(wall):
				wall.queue_free()
			await _wait_skill_frames(3)
			break
	print("[Upt] uptree 演示结束 | 没打出伤害的=%s | time_scale=%.2f" % [weak, Engine.time_scale])
	_exiting = true
	get_tree().quit(0)


func _gallery_run() -> void:
	# --autoplay=gallery：把道具、车、常用特效摆到路口各拍一张，专门看建模和特效（--part=prop / fx / town）
	var part: String = "all"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--part="):
			part = a.trim_prefix("--part=")
	_police_director.process_mode = Node.PROCESS_MODE_DISABLED
	Investigation.set_paused(true)
	_player.set_meta("nailong_invulnerable_until", Time.get_ticks_msec() + 600000)
	var hud_node: Node = get_tree().root.find_child("HUD", true, false)
	if hud_node != null and hud_node.get("visible") != null:
		hud_node.set("visible", false)
	var origin: Vector3 = _player.global_position
	await _wait_skill_frames(10)
	if part in ["all", "prop"]:
		var kinds: Array[int] = []
		for t: int in BreakableMaterials.Type.values():
			if t not in [BreakableMaterials.Type.WALL_PLASTER, BreakableMaterials.Type.WALL_BRICK, BreakableMaterials.Type.WALL_METAL, BreakableMaterials.Type.WALL_CONCRETE]:
				kinds.append(t)
		var page: int = 0
		while not kinds.is_empty():
			var made: Array[Node] = []
			for i: int in range(mini(8, kinds.size())):
				var b: Breakable = _spawn_skill_test_prop(origin + Vector3(-4.8 + 3.2 * (i % 4), 0.0, -3.6 + 4.6 * (i / 4)), kinds.pop_front())
				b.freeze = true
				b.global_position.y = origin.y + b.size.y * 0.5
				made.append(b)
			await _wait_skill_frames(30)
			await _capture_skill_shot("g_prop%d.png" % page)
			page += 1
			for n: Node in made:
				n.queue_free()
			await _wait_skill_frames(4)
	if part in ["all", "fx"]:
		for info: Array in [["bomb", 3.2, false], ["car", 4.5, true]]:
			FX.spawn_explosion_vfx(origin + Vector3(0.0, 0.3, -2.0), float(info[1]), bool(info[2]))
			var f: int = 0
			for at: int in [4, 14, 34, 90]:
				await _wait_skill_frames(at - f)
				f = at
				await _capture_skill_shot("g_fx_%s_%02d.png" % [info[0], at])
			await _wait_skill_frames(200)
		for i: int in range(4):
			_player._spawn_fire_trail_patch(origin + Vector3(-3.0 + 1.2 * i, 0.0, -2.0))
		FX.spawn_smoke(origin + Vector3(3.0, 0.3, -2.0), 10)
		FX.spawn_dust(origin + Vector3(0.0, 0.3, 2.0), Vector3.RIGHT, 16, Palette.RUBBLE_DUST)
		FX.spawn_sparks(origin + Vector3(3.5, 0.6, 1.5), Vector3.UP, 26)
		await _wait_skill_frames(14)
		await _capture_skill_shot("g_fx_misc_0.png")
		await _wait_skill_frames(30)
		await _capture_skill_shot("g_fx_misc_1.png")
		await _wait_skill_frames(120)
		VFX3D.spawn_collapse_dust_wave(FX.get_vfx_layer(), origin + Vector3(0.0, 0.0, -3.0), Vector2(8.0, 6.0), origin.y)
		await _wait_skill_frames(30)
		await _capture_skill_shot("g_fx_wave_0.png")
		await _wait_skill_frames(90)
		await _capture_skill_shot("g_fx_wave_1.png")
	if part in ["all", "town"]:
		var i: int = 0
		for off: Vector3 in [Vector3(14, 0, -9), Vector3(-22, 0, -12), Vector3(30, 0, 16), Vector3(-34, 0, 20), Vector3(50, 0, -30), Vector3(-60, 0, -30), Vector3(0, 0, 38), Vector3(70, 0, 34)]:
			_player.global_position = origin + off
			await _wait_skill_frames(70)
			await _capture_skill_shot("g_town%d.png" % i)
			i += 1
	print("[Gallery] 完成")
	_exiting = true
	get_tree().quit(0)


func _tarot_run() -> void:
	# --autoplay=tarot：12 张牌逐张放到 Ⅲ 阶真打一遍，打印 [Tarot] 触发次数；有画面时每张拍两张图，最后拍开牌演出和小牌条
	_police_director.process_mode = Node.PROCESS_MODE_DISABLED
	Investigation.set_paused(true)
	Investigation.wanted_level = 8
	_player.set_meta("nailong_invulnerable_until", Time.get_ticks_msec() + 600000)
	var build: BuildState = RunState.build
	var arc: ArcanaRuntime = _player.get_arcana_runtime()
	var origin: Vector3 = _player.global_position
	var weak: Array[String] = []
	var need: Dictionary = {
		ArcanaDefs.TOWER: ["bolt", "bolt_chain", "storm"], ArcanaDefs.CHARIOT: ["charge", "charge_hit", "charge_boom"],
		ArcanaDefs.STRENGTH: ["bowl", "lion"], ArcanaDefs.WHEEL: ["spin|jackpot"], ArcanaDefs.HERMIT: ["hide", "backstab"],
		ArcanaDefs.JUDGEMENT: ["pillar", "judge_chain"], ArcanaDefs.FOOL: ["fool_meteor", "fool_air"], ArcanaDefs.MAGICIAN: ["magic", "magic_land"],
		ArcanaDefs.JUSTICE: ["repay", "absorb"], ArcanaDefs.DEATH: ["execute", "sickle", "reaper"], ArcanaDefs.SUN: ["sun_burn", "flare"],
		ArcanaDefs.WORLD: ["world", "world_settle"],
	}
	await _wait_skill_frames(8)
	var only: Array = [] # --cards=0,5 只跑指定的牌；--cards=99 只看开牌
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--cards="):
			only = Array(a.trim_prefix("--cards=").split(","))
	# 这些牌等到效果真的出现再拍
	var shot_key: Dictionary = {ArcanaDefs.JUDGEMENT: "pillar", ArcanaDefs.DEATH: "reaper", ArcanaDefs.STRENGTH: "lion", ArcanaDefs.JUSTICE: "repay", ArcanaDefs.TOWER: "bolt", ArcanaDefs.FOOL: "fool_meteor"}
	for aid: int in range(ArcanaDefs.ARCANA_COUNT):
		if not only.is_empty() and str(aid) not in only:
			continue
		var nm: String = String(ArcanaDefs.get_arcana_def(aid)["name"])
		build.arcana_points.clear()
		arc.reset()
		build.weapons.assign([{"id": "bat", "level": 5, "evolved": false, "mods": []}])
		build.weapons_changed.emit()
		_player.hp = _player.max_hp
		var cops: Array[Police] = _uptree_ring(origin, 900 if aid != ArcanaDefs.DEATH else 60)
		for c: Police in cops:
			c.set_physics_process(true)
		var props: Array[Node] = []
		for i: int in range(3):
			props.append(_spawn_skill_test_prop(origin + Vector3(-1.0 + i, 0.0, 2.6 if aid != ArcanaDefs.JUDGEMENT else 4.0), BreakableMaterials.Type.WOOD if aid != ArcanaDefs.JUDGEMENT else BreakableMaterials.Type.GAS_CANISTER))
		build.add_arcana_points(aid, 8)
		var aim := Vector3(0.0, 0.0, -1.0)
		_player.external_aim_pos = origin + aim * 4.0
		await _wait_skill_frames(3)
		var shot_at: int = 20
		var total: int = 150
		match aid:
			ArcanaDefs.TOWER:
				for i: int in range(15):
					arc.on_wall_broken(origin)
				arc.on_building_collapsed()
				shot_at = 3
			ArcanaDefs.CHARIOT:
				_player.global_position = origin + Vector3(0.0, 0.0, 9.0)
				_player.external_move_dir = aim
				shot_at = 190
				total = 320
			ArcanaDefs.STRENGTH:
				_player.external_attack = true
				total = 360
			ArcanaDefs.HERMIT:
				shot_at = 270
				total = 290
			ArcanaDefs.WHEEL:
				arc.spin_wheel()
				shot_at = 50
			ArcanaDefs.JUDGEMENT:
				total = 280
				ExplosionSystem.detonate(get_tree(), origin + aim * 2.2, 2.0, false, null, true, false)
			ArcanaDefs.FOOL:
				_player.bomb_count = 3
				_player.apply_bomb_blast(origin + Vector3(0.0, 0.0, 0.6), 3.0, false, true)
				await _wait_skill_frames(14)
				arc.try_air_bomb(aim)
				shot_at = 8
			ArcanaDefs.MAGICIAN:
				arc._magic_t = 99.0
				shot_at = 30
			ArcanaDefs.JUSTICE:
				arc.ledger = 20
				_player.external_attack = true
				shot_at = 10
			ArcanaDefs.DEATH:
				for c: Police in cops:
					c.hp = 5
				_player.external_attack = true
				shot_at = 28
				total = 240
			ArcanaDefs.SUN:
				arc._flare_t = 99.0
				shot_at = 4
				total = 280
			ArcanaDefs.WORLD:
				_player.hp = int(_player.max_hp * 0.2)
				arc._try_world()
				_player.external_attack = true
				shot_at = 22
				total = 200
		if shot_key.has(aid):
			shot_at = 9999
		for f: int in range(total):
			await _wait_skill_frames(1)
			if shot_at == 9999 and int(arc.stats.get(shot_key[aid], 0)) > 0:
				shot_at = f + {ArcanaDefs.DEATH: 36, ArcanaDefs.STRENGTH: 50, ArcanaDefs.TOWER: 2}.get(aid, 8)
			if aid not in [ArcanaDefs.WORLD]:
				_player.hp = _player.max_hp
			if f == shot_at or f == shot_at + 12:
				await _capture_skill_shot("t%02d_%s_%d.png" % [aid, nm, int(f > shot_at)])
		_player.external_move_dir = Vector3.ZERO
		if aid == ArcanaDefs.HERMIT:
			_player.external_attack = true
			await _wait_skill_frames(60)
		elif aid == ArcanaDefs.JUSTICE:
			arc.ledger = 40
			arc.try_absorb(3, origin + aim * 2.0)
			await _wait_skill_frames(10)
		elif aid == ArcanaDefs.WORLD:
			while arc.world_active:
				await get_tree().process_frame
		_player.external_attack = false
		var miss: Array[String] = []
		for k: String in need[aid]:
			var ok: bool = false
			for alt: String in k.split("|"):
				ok = ok or int(arc.stats.get(alt, 0)) > 0
			if not ok:
				miss.append(k)
		print("[Tarot] %s 触发=%s%s" % [nm, arc.stats, "" if miss.is_empty() else " 没触发=%s" % [miss]])
		if not miss.is_empty():
			weak.append(nm)
		for n: Variant in cops + props:
			if is_instance_valid(n):
				(n as Node).queue_free()
		arc.reset()
		await _wait_skill_frames(20)
	# 开牌演出与小牌条
	build.arcana_points.clear()
	for aid: int in range(8):
		build.add_arcana_points(aid, [1, 3, 5, 8][aid % 4])
	build._roll_and_apply_card(ArcanaDefs.SUN, ArcanaDefs.RARITY_LEGENDARY)
	for pair: Array in [[ArcanaDefs.HERMIT, ArcanaDefs.RARITY_RARE], [ArcanaDefs.DEATH, ArcanaDefs.RARITY_LEGENDARY], [ArcanaDefs.MAGICIAN, ArcanaDefs.RARITY_EPIC]]:
		build.card_opened.emit(build._roll_and_apply_card(int(pair[0]), int(pair[1])))
		build.stats_changed.emit()
		var t0: int = Time.get_ticks_msec()
		var step_i: int = 0
		for ms: int in ([420, 800, 1500] if int(pair[1]) < 4 else [900, 1250, 2000]):
			while Time.get_ticks_msec() - t0 < ms:
				await get_tree().process_frame
			await _capture_skill_shot("open_%d_%d.png" % [int(pair[0]), step_i])
			step_i += 1
		while Time.get_ticks_msec() - t0 < 4200:
			await get_tree().process_frame
	print("[Tarot] 演示结束 | 没触发全的=%s | time_scale=%.2f" % [weak, Engine.time_scale])
	_exiting = true
	get_tree().quit(0)


func _uptree_ring(origin: Vector3, cop_hp: int = 600, tier: int = PoliceTiers.Tier.PATROL) -> Array[Police]:
	_player.global_position = origin
	_player.velocity = Vector3.ZERO
	var cops: Array[Police] = []
	for i: int in range(5):
		cops.append(_spawn_skill_test_cop(origin + Vector3(0.0, 0.0, -2.1).rotated(Vector3.UP, TAU * i / 5.0), tier, cop_hp))
		cops.append(_spawn_skill_test_cop(origin + Vector3(0.0, 0.0, -4.8).rotated(Vector3.UP, TAU * i / 5.0 + 0.3), tier, cop_hp))
	return cops


func _uptree_report(label: String, cops: Array[Police], weak: Array[String]) -> void:
	var total: int = 0
	var hurt: int = 0
	for c: Police in cops:
		if not is_instance_valid(c):
			hurt += 1
			continue
		total += c.max_hp - maxi(c.hp, 0)
		hurt += int(c.hp < c.max_hp)
		c.queue_free()
	print("[Upt] %s 打中=%d/%d 伤害=%d" % [label, hurt, cops.size(), total])
	if hurt == 0:
		weak.append(label)


func _skills_run() -> void:
	# --autoplay=skills：开局通缉 Lv.8，按顺序把 9 个招式装进槽里各放一遍，打印 [Skill] 结果并在有画面时拍齐 14 张截图
	_police_director.process_mode = Node.PROCESS_MODE_DISABLED
	Investigation.set_paused(true)
	Investigation.wanted_level = 8
	Investigation.max_wanted_level = 8
	Investigation.progress_changed.emit(8, 0.0, false)
	_player.set_meta("bossrun_invulnerable", true)
	var runner: SkillRunner = _player.get_skill_runner()
	var hero: HeroLines = _player.get_hero_lines()
	var origin: Vector3 = _player.global_position
	var bounds: Rect2 = _police_director._city_bounds
	var cleanup_nodes: Array[Node] = []

	await _wait_skill_frames(8)

	# 预先装入第 1、2 招用于拍 HUD 招式格与主角台词气泡
	RunState.build.skill_slots = ["palm", "kick"]
	RunState.build.skills_changed.emit()
	await _wait_skill_frames(4)
	await _capture_skill_shot("s10_hud_skills.png")

	if is_instance_valid(hero):
		hero.reset_cooldowns()
		hero.try_say("start", true)
		await _wait_skill_frames(4)
		await _capture_skill_shot("s11_hero_line.png")

	# 1. 从天而降的掌法
	_player.global_position = origin
	var p1_pos: Vector3 = origin + Vector3(0.0, 0.0, -4.5)
	cleanup_nodes.append(_spawn_skill_test_cop(p1_pos + Vector3(-1.0, 0.0, 0.0), PoliceTiers.Tier.PATROL, 40))
	cleanup_nodes.append(_spawn_skill_test_cop(p1_pos + Vector3(1.0, 0.0, 0.5), PoliceTiers.Tier.RIOT, 50))
	cleanup_nodes.append(_spawn_skill_test_prop(p1_pos + Vector3(0.0, 0.0, -1.0)))
	cleanup_nodes.append(_spawn_skill_test_wall(p1_pos + Vector3(0.0, 0.0, 1.2), true))
	var tank1 := ArmoredTank.new()
	_world.add_child(tank1)
	tank1.setup(_player, bounds, p1_pos + Vector3(1.4, 0.0, -0.6), 0.0, 1.0)
	tank1.set_physics_process(false)
	cleanup_nodes.append(tank1)
	_player.external_aim_pos = p1_pos
	_player.set("_aim_world_pos", p1_pos)
	_player.set("_aim_dir", Vector3(0.0, 0.0, -1.0))
	runner.reset_cooldowns()
	runner.try_cast_slot(0)
	await _wait_skill_frames(42)
	await _capture_skill_shot("s1_palm.png")
	await _wait_skill_frames(14)
	await _capture_skill_shot("s1b_palm_crater.png")
	await _wait_skill_done(runner)
	for n: Node in cleanup_nodes:
		if is_instance_valid(n):
			n.queue_free()
	cleanup_nodes.clear()
	await _wait_skill_frames(4)

	# 2. 佛山无影脚
	_player.global_position = origin
	for ang_i: int in range(4):
		var a: float = TAU * float(ang_i) / 4.0
		cleanup_nodes.append(_spawn_skill_test_cop(origin + Vector3(cos(a) * 2.0, 0.0, sin(a) * 2.0), PoliceTiers.Tier.PATROL, 80))
	runner.reset_cooldowns()
	runner.try_cast_slot(1)
	await _wait_skill_frames(38)
	await _capture_skill_shot("s2_kick.png")
	await _wait_skill_done(runner)
	for n: Node in cleanup_nodes:
		if is_instance_valid(n):
			n.queue_free()
	cleanup_nodes.clear()
	await _wait_skill_frames(4)

	# 3. 啊打打打打
	_player.global_position = origin
	RunState.build.skill_slots = ["atata", "roar"]
	RunState.build.skills_changed.emit()
	cleanup_nodes.append(_spawn_skill_test_cop(origin + Vector3(3.5, 0.0, 0.0), PoliceTiers.Tier.SWAT, 120))
	runner.reset_cooldowns()
	runner.try_cast_slot(0)
	await _wait_skill_frames(30)
	await _capture_skill_shot("s3_atata.png")
	await _wait_skill_frames(104)
	await _capture_skill_shot("s3b_arrested.png")
	await _wait_skill_done(runner)
	for n: Node in cleanup_nodes:
		if is_instance_valid(n):
			n.queue_free()
	cleanup_nodes.clear()
	await _wait_skill_frames(4)

	# 4. 龙吼·滚
	_player.global_position = origin
	cleanup_nodes.append(_spawn_skill_test_cop(origin + Vector3(4.0, 0.0, 0.0), PoliceTiers.Tier.PATROL, 40))
	cleanup_nodes.append(_spawn_skill_test_cop(origin + Vector3(7.0, 0.0, 1.2), PoliceTiers.Tier.PATROL, 40))
	cleanup_nodes.append(_spawn_skill_test_prop(origin + Vector3(5.0, 0.0, -0.8)))
	cleanup_nodes.append(_spawn_skill_test_prop(origin + Vector3(6.5, 0.0, 0.5), BreakableMaterials.Type.CAR))
	_player.external_aim_pos = origin + Vector3(8.0, 0.0, 0.0)
	_player.set("_aim_world_pos", origin + Vector3(8.0, 0.0, 0.0))
	_player.set("_aim_dir", Vector3(1.0, 0.0, 0.0))
	runner.reset_cooldowns()
	runner.try_cast_slot(1)
	await _wait_skill_frames(8)
	await _capture_skill_shot("s4_roar.png")
	await _wait_skill_done(runner)
	for n: Node in cleanup_nodes:
		if is_instance_valid(n):
			n.queue_free()
	cleanup_nodes.clear()
	await _wait_skill_frames(4)

	# 5. 砸地
	_player.global_position = origin
	RunState.build.skill_slots = ["slam", "falcon"]
	RunState.build.skills_changed.emit()
	cleanup_nodes.append(_spawn_skill_test_cop(origin + Vector3(2.4, 0.0, 0.0), PoliceTiers.Tier.RIOT, 50))
	cleanup_nodes.append(_spawn_skill_test_cop(origin + Vector3(-2.6, 0.0, 1.0), PoliceTiers.Tier.PATROL, 40))
	cleanup_nodes.append(_spawn_skill_test_prop(origin + Vector3(0.0, 0.0, -2.5)))
	runner.reset_cooldowns()
	runner.try_cast_slot(0)
	await _wait_skill_frames(28)
	await _capture_skill_shot("s5_slam.png")
	await _wait_skill_done(runner)
	for n: Node in cleanup_nodes:
		if is_instance_valid(n):
			n.queue_free()
	cleanup_nodes.clear()
	await _wait_skill_frames(4)

	# 6. 隼拳（穿 3 堵墙 + 撞击沿途警察）
	_player.global_position = origin
	cleanup_nodes.append(_spawn_skill_test_cop(origin + Vector3(2.4, 0.0, 0.0), PoliceTiers.Tier.PATROL, 90))
	cleanup_nodes.append(_spawn_skill_test_wall(origin + Vector3(5.0, 0.0, 0.0), false))
	cleanup_nodes.append(_spawn_skill_test_wall(origin + Vector3(7.6, 0.0, 0.0), false))
	cleanup_nodes.append(_spawn_skill_test_wall(origin + Vector3(10.2, 0.0, 0.0), false))
	cleanup_nodes.append(_spawn_skill_test_cop(origin + Vector3(9.0, 0.0, 0.0), PoliceTiers.Tier.PATROL, 40))
	_player.external_aim_pos = origin + Vector3(12.0, 0.0, 0.0)
	_player.set("_aim_world_pos", origin + Vector3(12.0, 0.0, 0.0))
	_player.set("_aim_dir", Vector3(1.0, 0.0, 0.0))
	runner.reset_cooldowns()
	runner.try_cast_slot(1)
	await _wait_skill_frames(68)
	await _capture_skill_shot("s6_falcon.png")
	await _wait_skill_done(runner)
	for n: Node in cleanup_nodes:
		if is_instance_valid(n):
			n.queue_free()
	cleanup_nodes.clear()
	await _wait_skill_frames(4)

	# 7. 收刀·次元斩（大招）
	_player.global_position = origin
	RunState.build.skill_slots = ["dimension_slash", "dunk"]
	RunState.build.skills_changed.emit()
	cleanup_nodes.append(_spawn_skill_test_cop(origin + Vector3(-2.5, 0.0, -3.0), PoliceTiers.Tier.PATROL, 80))
	cleanup_nodes.append(_spawn_skill_test_cop(origin + Vector3(2.5, 0.0, -3.0), PoliceTiers.Tier.RIOT, 80))
	cleanup_nodes.append(_spawn_skill_test_prop(origin + Vector3(0.0, 0.0, -4.5)))
	var tank7 := ArmoredTank.new()
	_world.add_child(tank7)
	tank7.setup(_player, bounds, origin + Vector3(0.0, 0.0, -5.5), 0.0, 1.0)
	tank7.set_physics_process(false)
	cleanup_nodes.append(tank7)
	runner.reset_cooldowns()
	runner.try_cast_slot(0)
	await _wait_skill_frames(44)
	await _capture_skill_shot("s7_slash_lines.png")
	await _wait_skill_frames(34)
	await _capture_skill_shot("s7b_slash_burst.png")
	await _wait_skill_done(runner)
	for n: Node in cleanup_nodes:
		if is_instance_valid(n):
			n.queue_free()
	cleanup_nodes.clear()
	await _wait_skill_frames(4)

	# 8. 暴扣
	_player.global_position = origin
	cleanup_nodes.append(_spawn_skill_test_cop(origin + Vector3(3.2, 0.0, -1.5), PoliceTiers.Tier.RIOT, 70))
	cleanup_nodes.append(_spawn_skill_test_cop(origin + Vector3(4.2, 0.0, -0.6), PoliceTiers.Tier.PATROL, 40))
	runner.reset_cooldowns()
	runner.try_cast_slot(1)
	await _wait_skill_frames(28)
	await _capture_skill_shot("s8_dunk_hoop.png")
	await _wait_skill_done(runner)
	for n: Node in cleanup_nodes:
		if is_instance_valid(n):
			n.queue_free()
	cleanup_nodes.clear()
	await _wait_skill_frames(4)

	# 9. 后仰投篮（空心入网）
	_player.global_position = origin
	RunState.build.skill_slots = ["fadeaway", "dunk"]
	RunState.build.skills_changed.emit()
	var swish_pos: Vector3 = origin + Vector3(5.5, 0.0, 0.0)
	cleanup_nodes.append(_spawn_skill_test_cop(swish_pos, PoliceTiers.Tier.PATROL, 60))
	cleanup_nodes.append(_spawn_skill_test_cop(swish_pos + Vector3(0.9, 0.0, 0.5), PoliceTiers.Tier.PATROL, 60))
	_player.external_aim_pos = swish_pos
	_player.set("_aim_world_pos", swish_pos)
	_player.set("_aim_dir", Vector3(1.0, 0.0, 0.0))
	runner.reset_cooldowns()
	runner.try_cast_slot(0)
	await _wait_skill_frames(40)
	await _capture_skill_shot("s9_swish.png")
	await _wait_skill_done(runner)
	for n: Node in cleanup_nodes:
		if is_instance_valid(n):
			n.queue_free()
	cleanup_nodes.clear()

	print("[Skills] 9 个招式与台词验收结束 | time_scale=%.2f" % Engine.time_scale)
	get_tree().quit(0)


func _capture_after_delay(delay_sec: float, filename: String) -> void:
	if delay_sec > 0.0:
		await get_tree().create_timer(delay_sec, true, false, true).timeout
		if not is_inside_tree():
			return
	await RenderingServer.frame_post_draw
	if not is_inside_tree():
		return
	_save_screenshot(filename)


func _save_screenshot(filename: String) -> void:
	if _shot_dir.is_empty():
		return
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	var tex: ViewportTexture = vp.get_texture()
	if tex == null:
		return
	var img: Image = tex.get_image()
	if img == null:
		return
	var full_path: String = _shot_dir.path_join(filename)
	var err: Error = img.save_png(full_path)
	if err != OK:
		push_warning("Autoplay 截图保存失败: %s (err=%d)" % [full_path, err])


# === 平衡 3 --autoplay=enemy3 成长曲线、4 种反冲刺行为、记者/采访车、肌肉狗自检 ===

func _init_enemy3_mode() -> void:
	_e3_force_spawn.clear()
	if is_instance_valid(_world) and _world.has_method("get_force_spawn_list"):
		var raw_list: Variant = _world.call("get_force_spawn_list")
		if raw_list is Array:
			for item: Variant in (raw_list as Array):
				_e3_force_spawn.append(String(item))
	_e3_force_spawn_done = false
	_e3_riot_counter_triggers = 0
	_e3_riot_counter_hits = 0
	_e3_net_aims = 0
	_e3_net_shots = 0
	_e3_net_hits = 0
	_e3_molotov_throws = 0
	_e3_molotov_hits = 0
	_e3_dog_pounce_triggers = 0
	_e3_dog_pounce_hits = 0
	_e3_muscle_dog_transforms = 0
	_e3_minute_hits = [0, 0, 0, 0, 0]
	_e3_minute_dmg = [0, 0, 0, 0, 0]
	_e3_dmg_by_source.clear()
	_e3_death_time = -1.0
	_e3_death_cause = "survived"
	_e3_shots.clear()
	_e3_summary_printed = false
	_e3_probe_timer = 1.5
	_b_random_dash_timer = 2.5

	if is_instance_valid(_player):
		if not _player.player_damaged_by.is_connected(_on_e3_player_damaged_by):
			_player.player_damaged_by.connect(_on_e3_player_damaged_by)
		if not _player.player_netted.is_connected(_on_e3_player_netted):
			_player.player_netted.connect(_on_e3_player_netted)
		if not _player.riot_counter_hit.is_connected(_on_e3_riot_counter_hit):
			_player.riot_counter_hit.connect(_on_e3_riot_counter_hit)
		if not _player.player_caught.is_connected(_on_e3_player_caught):
			_player.player_caught.connect(_on_e3_player_caught)

	if is_instance_valid(_police_director):
		if not _police_director.riot_shield_countered.is_connected(_on_e3_riot_countered):
			_police_director.riot_shield_countered.connect(_on_e3_riot_countered)
		if not _police_director.patrol_net_aim_started.is_connected(_on_e3_net_aim_started):
			_police_director.patrol_net_aim_started.connect(_on_e3_net_aim_started)
		if not _police_director.patrol_net_fired.is_connected(_on_e3_net_fired):
			_police_director.patrol_net_fired.connect(_on_e3_net_fired)
		if not _police_director.swat_molotov_thrown.is_connected(_on_e3_molotov_thrown):
			_police_director.swat_molotov_thrown.connect(_on_e3_molotov_thrown)
		if not _police_director.dog_pounce_telegraphed.is_connected(_on_e3_dog_pounce_telegraphed):
			_police_director.dog_pounce_telegraphed.connect(_on_e3_dog_pounce_telegraphed)
		if not _police_director.dog_pounce_hit.is_connected(_on_e3_dog_pounce_hit):
			_police_director.dog_pounce_hit.connect(_on_e3_dog_pounce_hit)
		if not _police_director.dog_transformed_muscle.is_connected(_on_e3_dog_transformed_muscle):
			_police_director.dog_transformed_muscle.connect(_on_e3_dog_transformed_muscle)
		if not _police_director.reporter_spawned.is_connected(_on_e3_reporter_spawned):
			_police_director.reporter_spawned.connect(_on_e3_reporter_spawned)
		if not _police_director.news_van_spawned.is_connected(_on_e3_news_van_spawned):
			_police_director.news_van_spawned.connect(_on_e3_news_van_spawned)


func _process_enemy3_mode(delta: float, real_dt: float, elapsed_real: float) -> void:
	# 支持 --force-spawn=reporter,van,muscle_dog,riot,swat,patrol,dog 开局 1.2s 强制生成测试单位
	if not _e3_force_spawn_done and elapsed_real >= 1.2:
		_e3_force_spawn_done = true
		if not _e3_force_spawn.is_empty() and is_instance_valid(_police_director):
			for kind: String in _e3_force_spawn:
				_police_director.force_spawn_unit(kind)
			print("[Autoplay-Enemy3] 已按 --force-spawn 强制生成: %s" % ",".join(_e3_force_spawn))

	if elapsed_real >= _next_log_sec:
		_next_log_sec += Tuning.AUTOPLAY_ENEMY3_LOG_INTERVAL
		_print_enemy3_status_log(elapsed_real)

	if elapsed_real >= Tuning.AUTOPLAY_ENEMY3_MAX_DURATION:
		print("[Autoplay-Enemy3] 达到 %.0fs 时长上限，结束本局并进入结算" % Tuning.AUTOPLAY_ENEMY3_MAX_DURATION)
		_force_timeout_finish()
		return

	if get_tree().paused:
		return
	if not is_instance_valid(_player) or RunState.run_ended or not RunState.run_active:
		return

	_bomb_cd = maxf(0.0, _bomb_cd - delta)
	_dash_cd = maxf(0.0, _dash_cd - delta)
	_nav_refresh_timer = maxf(0.0, _nav_refresh_timer - delta)
	_b_random_dash_timer = maxf(0.0, _b_random_dash_timer - real_dt)
	_e3_probe_timer = maxf(0.0, _e3_probe_timer - real_dt)

	# 记者正在跟拍时截 e_reporter.png
	if not _e3_shots.has("reporter") and is_instance_valid(_police_director):
		for rep: NewsReporter in _police_director.get_active_reporters():
			if is_instance_valid(rep) and rep.is_filming_player():
				_e3_take_shot("reporter", "e_reporter.png", 0.06)
				break

	_step_enemy3_ai(delta)


func _step_enemy3_ai(delta: float) -> void:
	_player.external_attack = false
	_player.external_dash = false
	_player.external_throw_bomb = false
	_player.external_drop_bomb = false

	var ppos: Vector3 = _player.global_position

	# 0. 防卡住检测
	if _strafe_timer > 0.0:
		_strafe_timer = maxf(0.0, _strafe_timer - delta)
	if ppos.distance_squared_to(_last_check_pos) < 0.25 * 0.25:
		_stuck_timer += delta
		if _stuck_timer >= 1.35:
			_stuck_timer = 0.0
			_strafe_timer = 0.72
			_strafe_sign = -_strafe_sign
			_player.external_attack = true
			if _player.can_dash():
				_player.external_dash = true
	else:
		_stuck_timer = 0.0
		_last_check_pos = ppos

	# 1. 在 --force-spawn 探测模式下，若未触发过防暴盾反击或警犬扑咬，主动创造一次触发时机以便录证截图
	if _e3_probe_timer <= 0.0 and _player.can_dash() and _dash_cd <= 0.0:
		if not _e3_shots.has("riot_counter") and (RunState.build == null or not RunState.build.has_dodge_node("iron_t3")):
			var riot_cop: Police = _find_nearest_police_by_tier(ppos, PoliceTiers.Tier.RIOT, 9.0)
			if riot_cop != null and riot_cop.is_blocked_by_shield(ppos):
				var to_r := Vector3(riot_cop.global_position.x - ppos.x, 0.0, riot_cop.global_position.z - ppos.z)
				if to_r.length() <= 4.0 and to_r.length() >= 1.2:
					_player.external_move_dir = to_r.normalized()
					_set_aim(riot_cop.global_position)
					_player.external_dash = true
					_dash_cd = 1.0
					_e3_probe_timer = 3.5
					return
		if not _e3_shots.has("dog_pounce"):
			var dog_cop: Police = _find_nearest_police_by_tier(ppos, PoliceTiers.Tier.DOG, Tuning.DOG_POUNCE_TRIGGER_DIST - 0.5)
			if dog_cop != null:
				var side_d := Vector3(-(dog_cop.global_position.z - ppos.z), 0.0, dog_cop.global_position.x - ppos.x)
				side_d = side_d.normalized() if side_d.length_squared() > 0.01 else Vector3.RIGHT
				_player.external_move_dir = side_d
				_set_aim(dog_cop.global_position)
				_player.external_dash = true
				_dash_cd = 1.0
				_e3_probe_timer = 3.5
				return

	# 2. 远离正在燃烧的燃烧瓶火池（但若还未被灼烧过且刚起火则轻微走位）
	for m_v: Variant in get_tree().get_nodes_in_group(&"molotov_pools"):
		if not is_instance_valid(m_v) or not (m_v is Node3D):
			continue
		var m3d: Node3D = m_v as Node3D
		var out_m := Vector3(ppos.x - m3d.global_position.x, 0.0, ppos.z - m3d.global_position.z)
		if out_m.length() <= Tuning.SWAT_MOLOTOV_RADIUS + 0.35:
			var esc: Vector3 = out_m.normalized() if out_m.length_squared() > 0.01 else Vector3.RIGHT
			_player.external_move_dir = esc
			_set_aim(ppos + esc * 3.0)
			if _player.can_dash() and _dash_cd <= 0.0 and _e3_molotov_hits > 0:
				_player.external_dash = true
				_dash_cd = 0.8
			return

	# 3. 完美闪避近战前摇与飞来的弹丸（包括子弹与电击网）
	var windup_cop: Police = null
	var windup_rem: float = 99.0
	var early_windup_near: bool = false
	for node: Node in get_tree().get_nodes_in_group(&"police"):
		if not is_instance_valid(node) or not (node is Police):
			continue
		var cop: Police = node as Police
		if not cop.is_in_melee_windup():
			continue
		var d_xz: float = Vector2(cop.global_position.x - ppos.x, cop.global_position.z - ppos.z).length()
		if d_xz >= 2.2:
			continue
		var rem: float = cop.get_windup_remaining()
		if rem >= 0.0 and rem <= 0.17:
			if rem < windup_rem:
				windup_rem = rem
				windup_cop = cop
		elif rem > 0.17:
			early_windup_near = true

	if windup_cop != null and _player.can_dash():
		var away := Vector3(ppos.x - windup_cop.global_position.x, 0.0, ppos.z - windup_cop.global_position.z)
		away = away.normalized() if away.length_squared() > 0.001 else Vector3.RIGHT
		var side := Vector3(-away.z, 0.0, away.x) * _strafe_sign
		_player.external_move_dir = (away * 0.65 + side * 0.75).normalized()
		_set_aim(windup_cop.global_position)
		_player.external_dash = true
		_dash_cd = 0.35
		return

	var incoming_proj: Node3D = _find_incoming_projectile(ppos, 2.8)
	if incoming_proj != null:
		var pr_is_net: bool = incoming_proj.has_method("is_net") and bool(incoming_proj.call("is_net"))
		# 若还未拍到被电击网罩住的截图，且是强制测试或首发电击网，允许吃一次网再正常规避
		var let_net_hit_once: bool = pr_is_net and (not _e3_shots.has("netted")) and _player.hp > 30
		if not let_net_hit_once:
			var d_pr: float = Vector2(incoming_proj.global_position.x - ppos.x, incoming_proj.global_position.z - ppos.z).length()
			if d_pr <= 1.85 and _player.can_dash():
				var to_pr := Vector3(incoming_proj.global_position.x - ppos.x, 0.0, incoming_proj.global_position.z - ppos.z)
				to_pr = to_pr.normalized() if to_pr.length_squared() > 0.001 else Vector3.RIGHT
				_player.external_move_dir = Vector3(-to_pr.z, 0.0, to_pr.x) * _strafe_sign
				_player.external_dash = true
				_dash_cd = 0.40
				return
			else:
				_set_aim(incoming_proj.global_position)
				_player.external_attack = true

	# 4. 常规战斗与游走（同时清理周围警察、补给与家具）
	var nearest_cop: Police = _find_nearest_alive_police(ppos, 26.0)
	var cop_dist: float = nearest_cop.global_position.distance_to(ppos) if nearest_cop != null else 999.0
	var cops_close: int = _count_alive_police_within(ppos, 6.5)
	var pickup_target: Node3D = _find_nearest_pickup(ppos, 10.0 if _player.hp < int(float(_player.max_hp) * 0.65) else 4.8)

	if nearest_cop != null and cop_dist <= 2.6 and not early_windup_near:
		_set_aim(nearest_cop.global_position)
		_player.external_attack = true
	if cops_close >= 4 and _player.bomb_count > 0 and _bomb_cd <= 0.0 and nearest_cop != null:
		_set_aim(nearest_cop.global_position)
		_player.external_throw_bomb = true
		_bomb_cd = 3.0

	var move_target: Vector3 = ppos
	if pickup_target != null and (_player.hp < int(float(_player.max_hp) * 0.65) or pickup_target.is_in_group(&"supply_pickups")):
		move_target = pickup_target.global_position
	elif nearest_cop != null and cop_dist <= 16.0:
		move_target = nearest_cop.global_position
	else:
		_target_building_timer -= delta
		if _target_building_rec.is_empty() or _target_building_timer <= 0.0:
			_pick_next_roam_building(ppos)
		var near_furn: Breakable = _find_nearest_breakable(ppos, 10.0)
		if near_furn != null:
			move_target = near_furn.global_position
			if near_furn.global_position.distance_to(ppos) <= 2.5 and not early_windup_near:
				_set_aim(near_furn.global_position)
				_player.external_attack = true
		elif not _target_building_rec.is_empty():
			var wb_t: Rect2 = _target_building_rec["world_bounds"] as Rect2
			move_target = Vector3(wb_t.get_center().x, 0.0, wb_t.get_center().y)
			if wb_t.has_point(Vector2(ppos.x, ppos.z)):
				_visited_buildings[String(_target_building_rec["id"])] = true

	var touch_furn: Breakable = _find_nearest_breakable(ppos, 2.2)
	if touch_furn != null and not _player.external_attack and not early_windup_near:
		_set_aim(touch_furn.global_position)
		_player.external_attack = true

	var move_dir: Vector3 = _compute_nav_move_dir(ppos, move_target)
	if _strafe_timer > 0.0:
		var side := Vector3(-move_dir.z, 0.0, move_dir.x) * _strafe_sign
		move_dir = (move_dir * 0.45 + side * 0.85).normalized()

	_player.external_move_dir = move_dir
	if not _player.external_attack and not _player.external_throw_bomb and move_dir.length_squared() > 0.01:
		_set_aim(ppos + move_dir * 3.0)

	if _b_random_dash_timer <= 0.0 and not early_windup_near and _player.can_dash():
		_player.external_dash = true
		_dash_cd = 0.85
		_b_random_dash_timer = randf_range(2.6, 4.4)


func _find_nearest_police_by_tier(from_pos: Vector3, target_tier: int, max_dist: float) -> Police:
	var best: Police = null
	var best_d2: float = max_dist * max_dist
	for node: Node in get_tree().get_nodes_in_group(&"police"):
		if not is_instance_valid(node) or not (node is Police):
			continue
		var cop: Police = node as Police
		if cop.is_dead() or cop.is_in_caught_pile() or cop.tier != target_tier:
			continue
		var d2: float = cop.global_position.distance_squared_to(from_pos)
		if d2 < best_d2:
			best_d2 = d2
			best = cop
	return best


func _e3_take_shot(key: String, filename: String, delay_sec: float = 0.06) -> void:
	if _exiting or _e3_shots.has(key):
		return
	_e3_shots[key] = true
	if _mode in ["balance", "bossrun"]:
		return
	print("[Autoplay-Enemy3] 捕获关键画面 -> %s" % filename)
	_capture_after_delay(delay_sec, filename)


func _on_e3_player_damaged_by(source_key: String, damage: int) -> void:
	if _mode not in ["enemy3", "bossrun", "balance"] or damage <= 0:
		return
	var elapsed_real: float = float(Time.get_ticks_usec() - _start_usec) / 1_000_000.0
	var min_idx: int = clampi(int(floorf(elapsed_real / 60.0)), 0, _e3_minute_hits.size() - 1)
	_e3_minute_hits[min_idx] += 1
	_e3_minute_dmg[min_idx] += damage
	_e3_dmg_by_source[source_key] = int(_e3_dmg_by_source.get(source_key, 0)) + damage
	if source_key == "swat_molotov":
		_e3_molotov_hits += 1


func _on_e3_player_netted(_duration: float) -> void:
	if _mode not in ["enemy3", "bossrun", "balance"]:
		return
	_e3_net_hits += 1
	_e3_take_shot("netted", "e_netted.png", 0.08)


func _on_e3_riot_counter_hit(_police: Node3D, _damage: int) -> void:
	if _mode not in ["enemy3", "bossrun", "balance"]:
		return
	_e3_riot_counter_hits += 1


func _on_e3_player_caught() -> void:
	if _mode not in ["enemy3", "bossrun", "balance"] or _e3_death_time >= 0.0:
		return
	_e3_death_time = float(Time.get_ticks_usec() - _start_usec) / 1_000_000.0
	_e3_death_cause = _player.get_last_damage_source() if (is_instance_valid(_player) and _player.has_method("get_last_damage_source")) else "unknown"


func _on_e3_riot_countered(_police: Police, _attacker_pos: Vector3, _damage: int) -> void:
	if _mode not in ["enemy3", "bossrun", "balance"]:
		return
	_e3_riot_counter_triggers += 1
	_e3_take_shot("riot_counter", "e_riot_counter.png", 0.04)


func _on_e3_net_aim_started(_police: Police) -> void:
	if _mode not in ["enemy3", "bossrun", "balance"]:
		return
	_e3_net_aims += 1
	_e3_take_shot("net_charge", "e_net_charge.png", 0.12)


func _on_e3_net_fired(_police: Police, _proj: Node3D) -> void:
	if _mode not in ["enemy3", "bossrun", "balance"]:
		return
	_e3_net_shots += 1


func _on_e3_molotov_thrown(_police: Police, _target_pos: Vector3) -> void:
	if _mode not in ["enemy3", "bossrun", "balance"]:
		return
	_e3_molotov_throws += 1
	_e3_take_shot("molotov_warn", "e_molotov_warn.png", 0.22)
	_e3_take_shot("molotov_fire", "e_molotov_fire.png", Tuning.SWAT_MOLOTOV_WARN_SEC + 0.28)


func _on_e3_dog_pounce_telegraphed(_police: Police, _landing_pos: Vector3) -> void:
	if _mode not in ["enemy3", "bossrun", "balance"]:
		return
	_e3_dog_pounce_triggers += 1
	_e3_take_shot("dog_pounce", "e_dog_pounce.png", 0.08)


func _on_e3_dog_pounce_hit(_police: Police) -> void:
	if _mode not in ["enemy3", "bossrun", "balance"]:
		return
	_e3_dog_pounce_hits += 1


func _on_e3_dog_transformed_muscle(_police: Police) -> void:
	if _mode not in ["enemy3", "bossrun", "balance"]:
		return
	_e3_muscle_dog_transforms += 1
	_e3_take_shot("muscle_dog", "e_muscle_dog.png", 0.08)


func _on_e3_reporter_spawned(_reporter: Node3D) -> void:
	if _mode not in ["enemy3", "bossrun", "balance"]:
		return
	_e3_take_shot("reporter_spawn", "e_reporter.png", 1.8)


func _on_e3_news_van_spawned(_van: Breakable) -> void:
	if _mode not in ["enemy3", "bossrun", "balance"]:
		return
	_e3_take_shot("news_van", "e_news_van.png", 1.4)


func _print_enemy3_status_log(elapsed_real: float) -> void:
	var lv: int = Investigation.wanted_level
	var pct: float = Investigation.get_level_ratio() * 100.0
	var hp_mult: float = Investigation.get_police_hp_mult()
	var dmg_mult: float = Investigation.get_police_damage_mult()
	var media_mult: float = Investigation.get_media_boost_mult()
	var active_cops: int = _police_director.get_active_police_count() if is_instance_valid(_police_director) else 0
	var cap: int = Investigation.get_police_cap()
	var force_txt: String = _police_director.get_force_summary_text() if is_instance_valid(_police_director) else "无"
	var hp_cur: int = _player.hp if is_instance_valid(_player) else 0
	var hp_max: int = _player.max_hp if is_instance_valid(_player) else 100
	var fps: int = int(roundf(Engine.get_frames_per_second()))
	print(
		"[Autoplay-Enemy3 %3.0fs] 通缉 Lv.%d (%.0f%%) | 场上警力 %d/%d [%s] | 血量倍率 ×%.2f 伤害倍率 ×%.2f 媒体加速 ×%.2f | 玩家HP %d/%d | %d FPS" % [
			elapsed_real,
			lv,
			pct,
			active_cops,
			cap,
			force_txt,
			hp_mult,
			dmg_mult,
			media_mult,
			hp_cur,
			hp_max,
			fps,
		]
	)


func _print_enemy3_summary(elapsed_real: float) -> void:
	if _e3_summary_printed:
		return
	_e3_summary_printed = true
	var rep_sec: float = _police_director.reporter_filming_seconds if is_instance_valid(_police_director) else 0.0
	var van_sec: float = _police_director.news_van_boost_seconds if is_instance_valid(_police_director) else 0.0

	print("=== [Autoplay-Enemy3 终局汇总] ===")
	print("  存活用时: %.1fs | 最终通缉: Lv.%d | 血量倍率 ×%.2f | 伤害倍率 ×%.2f | 死亡时间: %s | 致死来源: %s" % [
		elapsed_real,
		Investigation.wanted_level,
		Investigation.get_police_hp_mult(),
		Investigation.get_police_damage_mult(),
		("%.1fs" % _e3_death_time) if _e3_death_time >= 0.0 else "未死亡(存活至结束)",
		_e3_death_cause,
	])
	print("  反冲刺与新行为统计:")
	print("    - 防暴盾反击: 触发 %d 次 / 命中 %d 次" % [_e3_riot_counter_triggers, _e3_riot_counter_hits])
	print("    - 巡警电击网: 蓄力 %d 次 / 发射 %d 次 / 命中禁闪 %d 次" % [_e3_net_aims, _e3_net_shots, _e3_net_hits])
	print("    - 特警燃烧瓶: 投掷 %d 次 / 火池灼烧命中 %d 次" % [_e3_molotov_throws, _e3_molotov_hits])
	print("    - 警犬预判扑咬: 预警 %d 次 / 扑咬命中 %d 次" % [_e3_dog_pounce_triggers, _e3_dog_pounce_hits])
	print("    - 记者跟拍累计时长: %.1fs | 新闻采访车加速累计时长: %.1fs" % [rep_sec, van_sec])
	print("    - 肌肉狗变身次数: %d 次" % _e3_muscle_dog_transforms)

	var min_parts: PackedStringArray = PackedStringArray()
	for m_i: int in range(_e3_minute_hits.size()):
		min_parts.append("第%d分:%d次/%d伤" % [m_i + 1, _e3_minute_hits[m_i], _e3_minute_dmg[m_i]])
	print("  每分钟受击与掉血: %s" % " | ".join(min_parts))

	var src_parts: PackedStringArray = PackedStringArray()
	for k: Variant in _e3_dmg_by_source.keys():
		src_parts.append("%s:%d" % [String(k), int(_e3_dmg_by_source[k])])
	print("  各来源掉血统计: %s" % (", ".join(src_parts) if not src_parts.is_empty() else "无"))
	print("  已捕获截图标记: %s" % (", ".join(_e3_shots.keys()) if not _e3_shots.is_empty() else "无"))


# === 耄耋叛变 Boss 战自动演示（--autoplay=maodie） ===

func _init_maodie_mode() -> void:
	_md_betrayal_triggered = false
	_md_boss = null
	_md_boss_bound = false
	_md_shots.clear()
	_md_p1_seen.clear()
	_md_p2_seen.clear()
	_md_victory_done = false
	_md_summary_printed = false

	# 配置通缉 Lv.5 左右的典型玩家战力（不改其他模式）
	if is_instance_valid(_player):
		_player.max_hp = mini(Tuning.PLAYER_MAX_HP_CAP, Tuning.PLAYER_MAX_HP + Tuning.PLAYER_HP_PER_WANTED_LEVEL * 4)
		_player.hp = _player.max_hp
		_player.bomb_count = _player.max_bombs
		_player.hp_changed.emit(_player.hp, _player.max_hp)
		_player.bombs_changed.emit(_player.bomb_count, _player.max_bombs)
	if RunState.build != null:
		RunState.build.upgrade_weapon("bat")
		RunState.build.upgrade_weapon("bat")
		RunState.build.add_weapon("katana", 3)
		RunState.build.grant_dodge_node_directly("mobility_1")

	var mascot: MascotAnnouncerHud = _md_get_mascot()
	if is_instance_valid(mascot):
		if not mascot.betrayal_started.is_connected(_on_md_betrayal_started):
			mascot.betrayal_started.connect(_on_md_betrayal_started)
		if not mascot.betrayal_leap_started.is_connected(_on_md_betrayal_leap_started):
			mascot.betrayal_leap_started.connect(_on_md_betrayal_leap_started)
		if not mascot.betrayal_landed.is_connected(_on_md_betrayal_landed):
			mascot.betrayal_landed.connect(_on_md_betrayal_landed)
		if not mascot.return_completed.is_connected(_on_md_return_completed):
			mascot.return_completed.connect(_on_md_return_completed)


func _md_get_mascot() -> MascotAnnouncerHud:
	if is_instance_valid(_world) and _world.has_method("get_hud"):
		var hud_node: Node = _world.call("get_hud") as Node
		if is_instance_valid(hud_node) and hud_node.has_method("get_mascot_announcer"):
			return hud_node.call("get_mascot_announcer") as MascotAnnouncerHud
	return null


func _md_take_shot(key: String, filename: String, delay_sec: float = 0.05) -> void:
	if _exiting or _md_shots.has(key):
		return
	_md_shots[key] = filename
	print("[Autoplay-Maodie] 捕获关键画面 -> %s" % filename)
	_capture_after_delay(delay_sec, filename)


func _on_md_betrayal_started() -> void:
	_md_take_shot("red_hot", "00_betrayal_red_hot.png", 0.45)


func _on_md_betrayal_leap_started() -> void:
	_md_take_shot("leap_out", "01_betrayal_jump.png", 0.25)


func _on_md_betrayal_landed() -> void:
	_try_bind_maodie_boss()


func _try_bind_maodie_boss() -> void:
	if _md_boss_bound:
		return
	if is_instance_valid(_world) and _world.has_method("get_active_maodie_boss"):
		_md_boss = _world.call("get_active_maodie_boss") as MaodieBoss
	if not is_instance_valid(_md_boss):
		return
	_md_boss_bound = true
	_md_boss.ambush_claw_hit.connect(_on_md_ambush_claw_hit)
	_md_boss.battle_started.connect(_on_md_battle_started)
	_md_boss.phase2_started.connect(_on_md_phase2_started)
	_md_boss.attack_started.connect(_on_md_attack_started)
	_md_boss.attack_impact.connect(_on_md_attack_impact)
	_md_boss.claw_screen_fx.connect(_on_md_claw_screen_fx)
	_md_boss.defeated.connect(_on_md_defeated)


func _on_md_claw_screen_fx(_side: int, big: bool) -> void:
	if _md_shots.has("title_intro") and big:
		_md_take_shot("p1_triple_claw", "06_p1_triple_claw.png", 0.04)


func _on_md_ambush_claw_hit() -> void:
	_md_take_shot("ambush_claw", "02_ambush_claw.png", 0.05)


func _on_md_battle_started(_max_hp: int) -> void:
	_md_take_shot("title_intro", "03_title_intro.png", 0.35)


func _on_md_phase2_started() -> void:
	_md_take_shot("phase2", "08_phase2_transition.png", 0.42)


func _on_md_attack_started(skill_id: String, phase_val: int) -> void:
	if phase_val == 1:
		match skill_id:
			"hiss_wave":
				_md_take_shot("p1_hiss_warn", "04_p1_hiss_wave.png", 0.45)
			"round_charge":
				_md_take_shot("p1_charge_warn", "05_p1_round_charge.png", 0.55)
			"triple_claw":
				pass # 在连抓挥出瞬间拍红爪痕与挥爪帧
			"kungfu_combo":
				_md_take_shot("p1_kungfu", "06b_p1_kungfu_combo.png", 0.88)
			"fur_burst":
				pass # 在猫毛刺射出展开瞬间拍弹幕
	else:
		match skill_id:
			"lion_pounce":
				_md_take_shot("p2_lion_pounce", "09_p2_lion_pounce.png", 0.52)
			"hiss_flame":
				_md_take_shot("p2_hiss_flame_warn", "09b_p2_flame_warn.png", 0.42)
			"dual_roar":
				pass # 在环形冲击波扩散出来后拍
			"meteor":
				_md_take_shot("p2_meteor_warn", "11_p2_meteor.png", 0.52)
			"charge_combo":
				_md_take_shot("p2_charge_combo", "12_p2_charge_combo.png", 0.65)


func _on_md_attack_impact(skill_id: String, phase_val: int) -> void:
	if phase_val == 1:
		_md_p1_seen[skill_id] = true
		if skill_id == "triple_claw":
			_md_take_shot("p1_triple_claw", "06_p1_triple_claw.png", 0.04)
		elif skill_id == "kungfu_combo":
			_md_take_shot("p1_kungfu", "06b_p1_kungfu_combo.png", 0.02)
		elif skill_id == "fur_burst":
			_md_take_shot("p1_fur_burst", "07_p1_fur_burst.png", 0.22)
	else:
		_md_p2_seen[skill_id] = true
		if skill_id == "hiss_flame":
			_md_take_shot("p2_hiss_flame", "09c_p2_hiss_flame.png", 0.72)
		elif skill_id == "dual_roar":
			_md_take_shot("p2_dual_roar", "10_p2_dual_roar.png", 0.36)
		elif skill_id == "lion_pounce":
			_md_take_shot("p2_lion_pounce", "09_p2_lion_pounce.png", 0.05)
		elif skill_id == "meteor":
			_md_take_shot("p2_meteor_impact", "11_p2_meteor_impact.png", 0.08)
		elif skill_id == "charge_combo":
			_md_take_shot("p2_charge_combo", "12_p2_charge_combo.png", 0.08)


func _on_md_defeated(_world_pos: Vector3) -> void:
	_md_victory_done = true
	print("[Autoplay-Maodie] 成功击败应激者耄耋！等待耄耋飞回右下角……")


func _on_md_return_completed() -> void:
	if _exiting:
		return
	_md_take_shot("ending_victory", "13_ending_victory.png", 0.45)
	_finish_maodie_victory_after_shot()


func _finish_maodie_victory_after_shot() -> void:
	await get_tree().create_timer(1.3, true, false, true).timeout
	if not is_inside_tree() or _exiting:
		return
	_exiting = true
	var elapsed_now: float = float(Time.get_ticks_usec() - _start_usec) / 1_000_000.0
	_print_maodie_summary(elapsed_now)
	get_tree().quit()


func _process_maodie_mode(delta: float, _real_dt: float, elapsed_real: float) -> void:
	if elapsed_real >= _next_log_sec:
		_next_log_sec += 8.0
		var b_hp: int = _md_boss.hp if is_instance_valid(_md_boss) else 0
		var b_max: int = _md_boss.max_hp if is_instance_valid(_md_boss) else Tuning.MAODIE_MAX_HP
		var b_ph: int = _md_boss.get_phase() if is_instance_valid(_md_boss) else 0
		var p_hp: int = _player.hp if is_instance_valid(_player) else 0
		var fps: int = int(roundf(Engine.get_frames_per_second()))
		print("[Autoplay-Maodie %4.1fs] Boss P%d HP %d/%d | 玩家 HP %d/%d | 已拍 %d 张 | %d FPS" % [
			elapsed_real, b_ph, b_hp, b_max, p_hp, _player.max_hp if is_instance_valid(_player) else 100, _md_shots.size(), fps
		])

	if elapsed_real >= Tuning.AUTOPLAY_MAODIE_MAX_DURATION:
		print("[Autoplay-Maodie] 达到 %.0fs 时长上限，结束自检" % Tuning.AUTOPLAY_MAODIE_MAX_DURATION)
		_force_timeout_finish()
		return

	if get_tree().paused:
		return
	if not is_instance_valid(_player) or RunState.run_ended or not RunState.run_active:
		return

	# 开局等首帧稳定后（1.0s）直接触发耄耋叛变演出
	if not _md_betrayal_triggered and elapsed_real >= 1.0:
		_md_betrayal_triggered = true
		var mascot: MascotAnnouncerHud = _md_get_mascot()
		if is_instance_valid(mascot):
			mascot.force_trigger_betrayal()
		return

	if not _md_boss_bound:
		_try_bind_maodie_boss()

	_bomb_cd = maxf(0.0, _bomb_cd - delta)
	_dash_cd = maxf(0.0, _dash_cd - delta)
	_md_orbit_switch_timer -= delta
	if _md_orbit_switch_timer <= 0.0:
		_md_orbit_switch_timer = randf_range(2.0, 3.6)
		_md_orbit_sign = -_md_orbit_sign

	_player.external_attack = false
	_player.external_dash = false
	_player.external_throw_bomb = false
	_player.external_drop_bomb = false

	if not is_instance_valid(_md_boss) or _md_boss.is_defeated():
		_player.external_move_dir = Vector3.ZERO
		return

	var ppos: Vector3 = _player.global_position
	var bpos: Vector3 = _md_boss.global_position
	var to_boss := Vector3(bpos.x - ppos.x, 0.0, bpos.z - ppos.z)
	var dist: float = to_boss.length()
	var dir_to_boss: Vector3 = to_boss.normalized() if dist > 0.05 else Vector3(0.0, 0.0, 1.0)
	var perp := Vector3(-dir_to_boss.z, 0.0, dir_to_boss.x) * _md_orbit_sign

	_set_aim(bpos)

	# 阶段拍图保护：等当前阶段全部核心招式展示一次后再压低血量进下阶段/收尾
	var hold_dps: bool = false
	if _md_boss.get_phase() == 1 and _md_p1_seen.size() < 5 and _md_boss.hp <= int(float(_md_boss.max_hp) * 0.62):
		hold_dps = true
	elif _md_boss.get_phase() == 2 and _md_p2_seen.size() < 5 and _md_boss.hp <= int(float(_md_boss.max_hp) * 0.22):
		hold_dps = true

	# 优先弹反飞近的猫毛刺或敌方弹丸
	var incoming_proj: Node3D = _find_incoming_projectile(ppos, 3.6)
	if incoming_proj != null:
		var dir_pr := Vector3(incoming_proj.global_position.x - ppos.x, 0.0, incoming_proj.global_position.z - ppos.z)
		_set_aim(ppos + dir_pr)
		_player.external_attack = true
		if _dash_cd <= 0.0 and _player.can_dash():
			_player.external_move_dir = perp
			_player.external_dash = true
			_dash_cd = 1.15
		return

	# 危险前摇/冲撞时优先侧闪避
	if _md_boss.is_telegraphing_near(ppos) and _dash_cd <= 0.0 and _player.can_dash():
		_player.external_move_dir = (perp - dir_to_boss * 0.35).normalized()
		_player.external_dash = true
		_dash_cd = 1.05
		return

	if hold_dps:
		# 保持中距离绕圈展示完剩余招式
		if dist < 4.5:
			_player.external_move_dir = (-dir_to_boss * 0.7 + perp * 0.7).normalized()
		elif dist > 7.5:
			_player.external_move_dir = (dir_to_boss * 0.65 + perp * 0.75).normalized()
		else:
			_player.external_move_dir = perp
		return

	# 正常战斗：拉近挥棒 + 扔炸弹 + 侧移周旋
	if dist > 3.2:
		_player.external_move_dir = (dir_to_boss * 0.85 + perp * 0.45).normalized()
	elif dist < 2.1:
		_player.external_move_dir = (-dir_to_boss * 0.5 + perp * 0.85).normalized()
	else:
		_player.external_move_dir = perp

	if dist <= 3.6:
		_player.external_attack = true
	if dist >= 3.2 and dist <= 9.0 and _player.bomb_count > 0 and _bomb_cd <= 0.0 and not _md_boss.is_invulnerable():
		_player.external_throw_bomb = true
		_bomb_cd = 2.4


func _print_maodie_summary(elapsed_real: float) -> void:
	if _md_summary_printed:
		return
	_md_summary_printed = true
	var outcome: String = "击败耄耋" if _md_victory_done else ("被应激者耄耋哈死" if RunState.killed_by_maodie else "其他结束/超时")
	print("=== [Autoplay-Maodie 终局汇总] ===")
	print("  结果: %s | 用时: %.1fs | 玩家剩余HP: %d/%d | 造成损失: %s" % [
		outcome,
		elapsed_real,
		_player.hp if is_instance_valid(_player) else 0,
		_player.max_hp if is_instance_valid(_player) else 100,
		RunState.format_money(RunState.cash_on_hand),
	])
	print("  一阶段展示招式(%d/5): %s" % [_md_p1_seen.size(), ", ".join(_md_p1_seen.keys())])
	print("  二阶段展示招式(%d): %s" % [_md_p2_seen.size(), ", ".join(_md_p2_seen.keys())])
	var shot_files: PackedStringArray = PackedStringArray()
	for k: Variant in _md_shots.keys():
		shot_files.append(String(_md_shots[k]))
	print("  已捕获截图(%d 张): %s" % [shot_files.size(), ", ".join(shot_files)])


# ==============================================================================
# 第一步新建筑验证模式：--autoplay=campus（巡检图书馆/教学楼外观、室内与倒塌）
# ==============================================================================
func _init_campus_mode() -> void:
	_camp_step = 0
	_camp_timer = 0.0
	_camp_collapsed = false
	if is_instance_valid(_world) and _world.has_method("get_nearest_building_by_template"):
		_camp_lib = _world.call("get_nearest_building_by_template", "library", Vector3.ZERO) as Dictionary
		_camp_sch = _world.call("get_nearest_building_by_template", "school_building", Vector3.ZERO) as Dictionary
		var lib_count: int = 0
		var sch_count: int = 0
		for b_rec: Dictionary in (_world.call("get_buildings") as Array):
			var t: String = String(b_rec.get("template", ""))
			if t == "library":
				lib_count += 1
			elif t == "school_building":
				sch_count += 1
		print("[Autoplay-Campus] 全图统计：图书馆=%d 栋 | 教学楼=%d 栋" % [lib_count, sch_count])
	if is_instance_valid(_building_lifecycle):
		_building_lifecycle.building_collapsed.connect(_on_campus_building_collapsed)


func _on_campus_building_collapsed(info: Dictionary) -> void:
	_camp_collapsed = true
	print("[Autoplay-Campus] 建筑倒塌验证成功：%s (template=%s) | 损失=%s" % [
		String(info.get("building_name", "")),
		String(info.get("template", "")),
		RunState.format_money(int(info.get("loss_counted", 0))),
	])


func _process_campus_mode(_delta: float, real_dt: float, elapsed_real: float) -> void:
	if elapsed_real >= 35.0:
		_exiting = true
		get_tree().quit()
		return
	if not is_instance_valid(_player):
		return
	_player.external_move_dir = Vector3.ZERO
	_player.external_attack = false
	_player.external_dash = false
	_player.external_throw_bomb = false
	_player.external_drop_bomb = false
	_camp_timer += real_dt

	if _camp_step == 0 and not _camp_lib.is_empty():
		var wb: Rect2 = _camp_lib["world_bounds"] as Rect2
		_player.global_position = Vector3(wb.get_center().x, 0.0, wb.end.y + 4.8)
		_set_aim(Vector3(wb.get_center().x, 0.0, wb.get_center().y))
		_camp_step = 1
		_camp_timer = 0.0
	elif _camp_step == 1 and _camp_timer >= 1.0:
		_capture_after_delay(0.0, "01_library_exterior.png")
		_camp_step = 2
		_camp_timer = 0.0
	elif _camp_step == 2 and _camp_timer >= 0.45 and not _camp_lib.is_empty():
		var wb: Rect2 = _camp_lib["world_bounds"] as Rect2
		_player.global_position = Vector3(wb.get_center().x - 2.0, 0.0, wb.get_center().y + 1.0)
		_camp_step = 3
		_camp_timer = 0.0
	elif _camp_step == 3 and _camp_timer >= 1.0:
		_capture_after_delay(0.0, "02_library_interior.png")
		_camp_step = 4
		_camp_timer = 0.0
	elif _camp_step == 4 and _camp_timer >= 0.45 and not _camp_sch.is_empty():
		var wb: Rect2 = _camp_sch["world_bounds"] as Rect2
		_player.global_position = Vector3(wb.get_center().x, 0.0, wb.end.y + 5.2)
		_set_aim(Vector3(wb.get_center().x, 0.0, wb.get_center().y))
		_camp_step = 5
		_camp_timer = 0.0
	elif _camp_step == 5 and _camp_timer >= 1.0:
		_capture_after_delay(0.0, "03_school_exterior.png")
		_camp_step = 6
		_camp_timer = 0.0
	elif _camp_step == 6 and _camp_timer >= 0.45 and not _camp_sch.is_empty():
		var wb: Rect2 = _camp_sch["world_bounds"] as Rect2
		_player.global_position = Vector3(wb.get_center().x, 0.0, wb.get_center().y - 1.5)
		_camp_step = 7
		_camp_timer = 0.0
	elif _camp_step == 7 and _camp_timer >= 1.0:
		_capture_after_delay(0.0, "04_school_interior.png")
		_camp_step = 8
		_camp_timer = 0.0
	elif _camp_step == 8 and _camp_timer >= 0.45 and not _camp_lib.is_empty():
		# 回到图书馆外，摧毁超过 55% 承重墙触发倒塌，验证损失与触发课本 Boss 规则
		var wb: Rect2 = _camp_lib["world_bounds"] as Rect2
		_player.global_position = Vector3(wb.get_center().x, 0.0, wb.end.y + 5.0)
		var panels: Array = _camp_lib.get("panels", [])
		var broken_n: int = 0
		var need_n: int = int(ceilf(float(_camp_lib.get("load_bearing_total", 10)) * 0.65))
		for p_v: Variant in panels.duplicate():
			if broken_n >= need_n:
				break
			if is_instance_valid(p_v) and p_v is WallPanel:
				var wp: WallPanel = p_v as WallPanel
				if wp.is_load_bearing and not wp.is_broken():
					wp.take_hit(999, Vector3.FORWARD, wp.global_position, false, true, true)
					broken_n += 1
		_camp_step = 9
		_camp_timer = 0.0
	elif _camp_step == 9 and _camp_collapsed:
		_capture_after_delay(0.35, "05_library_collapsed.png")
		_camp_step = 10
		_camp_timer = 0.0
	elif _camp_step == 10 and _camp_timer >= 1.2:
		_exiting = true
		print("[Autoplay-Campus] 第一步新建筑巡检全部完成！")
		get_tree().quit()


# ==============================================================================
# 第二步课本 Boss 自动演示：--autoplay=textbook_math / --autoplay=textbook_physics
# ==============================================================================
func _init_textbook_mode(book_type: String) -> void:
	_tb_book_type = book_type
	_tb_spawned = false
	_tb_boss = null
	_tb_shots.clear()
	_tb_p1_seen.clear()
	_tb_p2_seen.clear()
	_tb_sages_seen.clear()
	_tb_zero_tested_rewind = false
	_tb_poincare_handling = false
	_tb_victory_done = false
	_tb_gift_chosen = false
	_tb_summary_printed = false
	_next_log_sec = 8.0

	# 配置通缉 Lv.7 左右合理战力（验证通缉 Lv.7 能打过课本 Boss）
	Investigation.wanted_level = 7
	Investigation.max_wanted_level = 7
	Investigation.completed_stages = 7
	Investigation.set_paused(true) # 专注展示课本 Boss 战本身，避免额外杂警遮挡招式截图
	if is_instance_valid(_police_director):
		_police_director.set_process(false)
		_police_director.set_physics_process(false)
	if RunState.build != null:
		RunState.build.add_weapon("katana", 4)
		RunState.build.add_weapon("shotgun", 3)
		RunState.build.upgrade_weapon("bat")
		RunState.build.upgrade_weapon("bat")
		RunState.build.upgrade_weapon("bat")
	RunState.add_cash(125000) # 预设一笔本局损失，方便观察归零重置与庞加莱倒带恢复
	if is_instance_valid(_player):
		_player.max_hp = 128
		_player.hp = 128
		_player.hp_changed.emit(_player.hp, _player.max_hp)
		_player.bomb_count = _player.max_bombs
		_player.bombs_changed.emit(_player.bomb_count, _player.max_bombs)

	if is_instance_valid(_world) and _world.has_method("get_poincare_ui"):
		var pui: PoincareChoiceUI = _world.call("get_poincare_ui") as PoincareChoiceUI
		if is_instance_valid(pui) and not pui.choice_opened.is_connected(_on_tb_poincare_opened):
			pui.choice_opened.connect(_on_tb_poincare_opened)


func _tb_take_shot(key: String, filename: String, delay_sec: float = 0.05) -> void:
	if _exiting or _tb_shots.has(key):
		return
	_tb_shots[key] = filename
	print("[Autoplay-Textbook-%s] 捕获关键画面 -> %s" % [_tb_book_type, filename])
	_capture_after_delay(delay_sec, filename)


func _spawn_textbook_for_autoplay() -> void:
	if _tb_spawned or not is_instance_valid(_world) or not _world.has_method("spawn_textbook_boss"):
		return
	_tb_spawned = true
	# 放在中央开阔十字路口（相机视野完全无遮挡，且半径 18m 终末圈仍覆盖周围 3 栋中央象限建筑！）
	var spawn_pos := Vector3(0.0, Tuning.BLOCK_ROAD_Y, -2.5)
	if is_instance_valid(_player):
		_player.global_position = Vector3(0.0, Tuning.BLOCK_ROAD_Y, 4.8)
	_tb_boss = _world.call("spawn_textbook_boss", _tb_book_type, spawn_pos) as TextbookBoss
	if is_instance_valid(_tb_boss):
		_tb_boss.phase2_started.connect(_on_tb_phase2_started)
		_tb_boss.exam_week_changed.connect(_on_tb_exam_week_changed)
		_tb_boss.attack_started.connect(_on_tb_attack_started)
		_tb_boss.attack_impact.connect(_on_tb_attack_impact)
		_tb_boss.ultimate_started.connect(_on_tb_ultimate_started)
		_tb_boss.nuke_detonated.connect(_on_tb_nuke_detonated)
		_tb_boss.zero_detonated.connect(_on_tb_zero_detonated)
		_tb_boss.defeated.connect(_on_tb_defeated)
		_capture_textbook_intro()


func _on_tb_exam_week_changed(_days: int, active: bool) -> void:
	if active:
		_tb_take_shot("p1_final_week", "07_p1_final_week.png", 0.25)


func _on_tb_phase2_started() -> void:
	_tb_take_shot("08_phase2", "08_phase2_giants.png", 0.95)


func _on_tb_attack_started(skill_id: String, phase_val: int, _sage_id: String) -> void:
	if phase_val == 1 and skill_id == "book_slam":
		_tb_take_shot("p1_book_slam_warn", "03_p1_book_slam_warn.png", 0.35)


func _on_tb_attack_impact(skill_id: String, phase_val: int, sage_id: String) -> void:
	if skill_id == "gauss_5050":
		_tb_take_shot("gauss_5050", "09b_gauss_5050.png", 0.05)
		return
	if phase_val == 1:
		_tb_p1_seen[skill_id] = true
		match skill_id:
			"page_blades":
				_tb_take_shot("p1_page_blades", "02_p1_page_blades.png", 0.22)
			"book_slam":
				_tb_take_shot("p1_book_slam", "03b_p1_book_slam_impact.png", 0.08)
			"homework_bomb":
				_tb_take_shot("p1_homework", "04_p1_homework_bomb.png", 0.35)
				_tb_take_shot("p1_homework_impact", "04b_p1_homework_impact.png", 1.08)
			"highlighter":
				_tb_take_shot("p1_highlighter", "05_p1_highlighter.png", 0.65)
			"fail_stamp":
				_tb_take_shot("p1_fail_stamp", "06_p1_fail_stamp.png", 0.28)
	else:
		_tb_p2_seen[skill_id] = true
		if not sage_id.is_empty():
			_tb_sages_seen[sage_id] = true
		var fname: String = "09_p2_%s_%s.png" % [sage_id, skill_id]
		var delay: float = 0.45 if (skill_id == "gauss_sum" or skill_id == "euler_identity" or skill_id == "riemann_sum" or skill_id == "einstein_beam" or skill_id == "maxwell_lightning") else 0.28
		if skill_id == "einstein_beam" or skill_id == "maxwell_lightning":
			delay = 1.05
		_tb_take_shot("p2_" + skill_id, fname, delay)
		if skill_id == "galileo_drop" or skill_id == "newton_apples":
			_tb_take_shot(skill_id + "_impact", "09b_" + skill_id + "_impact.png", 1.12)


func _on_tb_ultimate_started(ult_id: String, _center: Vector3, _radius: float, _fp: Vector3) -> void:
	_tb_take_shot("ult_title", "10a_ult_title.png", 0.15)
	if ult_id == "nuke":
		_tb_take_shot("ult_nuke_cd", "10_ult_nuke_countdown.png", 2.85)
	else:
		_tb_take_shot("ult_zero_cd", "10_ult_zero_countdown.png", 2.85)
	_tb_take_shot("ult_last_second", "10b_ult_last_second.png", 8.5)


func _on_tb_nuke_detonated(_center: Vector3, _radius: float) -> void:
	_tb_take_shot("ult_nuke_flash", "11a_ult_nuke_flash.png", 0.04)
	_tb_take_shot("ult_nuke_boom", "11_ult_nuke_mushroom.png", 1.0)
	_tb_take_shot("ult_nuke_after", "12_ult_nuke_aftermath.png", 1.35)


func _on_tb_zero_detonated(_center: Vector3, _radius: float, _fp: Vector3, player_zeroed: bool, saved_by_fp: bool) -> void:
	if player_zeroed:
		_tb_take_shot("ult_zeroed", "11_ult_zeroed_reset.png", 0.60)
	elif saved_by_fp:
		_tb_take_shot("ult_fp_saved", "14_ult_fixed_point_saved.png", 0.35)
	else:
		_tb_take_shot("ult_escaped", "14_ult_zero_escaped.png", 0.35)


func _on_tb_poincare_opened() -> void:
	if _exiting or _tb_poincare_handling:
		return
	_tb_poincare_handling = true
	_handle_poincare_choice_async()


func _handle_poincare_choice_async() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		_tb_poincare_handling = false
		return
	await get_tree().process_frame
	if not is_inside_tree():
		_tb_poincare_handling = false
		return
	if not _tb_shots.has("ult_poincare"):
		_tb_shots["ult_poincare"] = "12_ult_poincare_choice.png"
		await RenderingServer.frame_post_draw
		if is_inside_tree():
			_save_screenshot("12_ult_poincare_choice.png")
	if is_instance_valid(_world) and _world.has_method("get_poincare_ui"):
		var pui: PoincareChoiceUI = _world.call("get_poincare_ui") as PoincareChoiceUI
		if is_instance_valid(pui) and pui.is_open():
			_tb_zero_tested_rewind = true
			pui.choose_rewind()
			_tb_take_shot("ult_rewind", "13_ult_poincare_rewind.png", 0.35)
	_tb_poincare_handling = false


func _on_tb_defeated(_btype: String, _world_pos: Vector3) -> void:
	_tb_victory_done = true
	print("[Autoplay-Textbook-%s] 成功通关！学分=%d | 损失=%s" % [
		_tb_book_type, RunState.credits_earned, RunState.format_money(RunState.cash_on_hand)
	])


func _finish_textbook_victory_after_gift() -> void:
	await get_tree().create_timer(1.2, true, false, true).timeout
	if not is_inside_tree() or _exiting:
		return
	_tb_take_shot("end_victory", "end_02_victory.png", 0.0)
	await get_tree().create_timer(0.8, true, false, true).timeout
	if not is_inside_tree() or _exiting:
		return
	var elapsed_now: float = float(Time.get_ticks_usec() - _start_usec) / 1_000_000.0
	_print_textbook_summary(elapsed_now)
	RunState.end_run(true)


func _process_textbook_mode(delta: float, _real_dt: float, elapsed_real: float) -> void:
	if elapsed_real >= _next_log_sec:
		_next_log_sec += 8.0
		var b_hp: int = _tb_boss.hp if is_instance_valid(_tb_boss) else 0
		var b_max: int = _tb_boss.max_hp if is_instance_valid(_tb_boss) else Tuning.TEXTBOOK_MAX_HP
		var b_ph: int = _tb_boss.get_phase() if is_instance_valid(_tb_boss) else 0
		var p_hp: int = _player.hp if is_instance_valid(_player) else 0
		var fps: int = int(roundf(Engine.get_frames_per_second()))
		print("[Autoplay-Textbook-%s %4.1fs] P%d HP %d/%d | 玩家HP %d/%d | P1=%d/5 P2=%d 智者=%d/7 | 已拍 %d 张 | %d FPS" % [
			_tb_book_type, elapsed_real, b_ph, b_hp, b_max, p_hp, _player.max_hp if is_instance_valid(_player) else 100,
			_tb_p1_seen.size(), _tb_p2_seen.size(), _tb_sages_seen.size(), _tb_shots.size(), fps
		])

	if elapsed_real >= Tuning.AUTOPLAY_TEXTBOOK_MAX_DURATION:
		print("[Autoplay-Textbook-%s] 达到 %.0fs 上限，结束自检" % [_tb_book_type, Tuning.AUTOPLAY_TEXTBOOK_MAX_DURATION])
		_exiting = true
		_print_textbook_summary(elapsed_real)
		get_tree().quit()
		return

	if get_tree().paused:
		return
	if not is_instance_valid(_player) or RunState.run_ended or not RunState.run_active:
		return

	if not _tb_spawned and elapsed_real >= 0.6:
		_spawn_textbook_for_autoplay()
		return

	_bomb_cd = maxf(0.0, _bomb_cd - delta)
	_dash_cd = maxf(0.0, _dash_cd - delta)
	_tb_orbit_switch_timer -= delta
	if _tb_orbit_switch_timer <= 0.0:
		_tb_orbit_switch_timer = randf_range(2.0, 3.4)
		_tb_orbit_sign = -_tb_orbit_sign

	_player.external_attack = false
	_player.external_dash = false
	_player.external_throw_bomb = false
	_player.external_drop_bomb = false

	# 保证自动测试期间如果 HP 偏低顺手补血，完整展示全招式与终末技流程
	if _player.hp < 55 and not (is_instance_valid(_tb_boss) and _tb_boss.is_in_ultimate()):
		_player.heal(40)

	if not is_instance_valid(_tb_boss) or _tb_boss.is_defeated():
		_player.external_move_dir = Vector3.ZERO
		return

	var ppos: Vector3 = _player.global_position
	var bpos: Vector3 = _tb_boss.global_position

	# 终末技阶段专用走位：
	# - 物理核爆：全力跑出 18m 红圈！
	# - 数学归零第 1 次：故意站在圈内（避开不动点）吃一次归零触发庞加莱选项并选“回到过去”！
	# - 数学归零倒带后：直接奔向布劳威尔不动点，体验技巧解免疫归零！
	if _tb_boss.is_in_ultimate():
		var uc: Vector3 = _tb_boss.get_ultimate_center()
		var fp: Vector3 = _tb_boss.get_fixed_point_world()
		if _tb_book_type == "physics":
			var out_v := Vector3(ppos.x - uc.x, 0.0, ppos.z - uc.z)
			var out_d: Vector3 = out_v.normalized() if out_v.length_squared() > 0.05 else Vector3(1.0, 0.0, 0.0)
			if out_v.length() < Tuning.TEXTBOOK_ULT_RADIUS + 3.2:
				_player.external_move_dir = out_d
				if _dash_cd <= 0.0 and _player.can_dash():
					_player.external_dash = true
					_dash_cd = 0.85
			else:
				_player.external_move_dir = Vector3.ZERO
				_set_aim(uc)
		else:
			if not _tb_zero_tested_rewind:
				# 站在圈内距中心 4m 且远离不动点的位置，吃一次归零！
				var away_fp := Vector3(uc.x - fp.x, 0.0, uc.z - fp.z)
				var stand_pt: Vector3 = uc + (away_fp.normalized() if away_fp.length_squared() > 0.1 else Vector3.LEFT) * 4.5
				var to_s := Vector3(stand_pt.x - ppos.x, 0.0, stand_pt.z - ppos.z)
				_player.external_move_dir = to_s.normalized() if to_s.length() > 1.0 else Vector3.ZERO
				_set_aim(uc)
			else:
				# 倒带回 T-5s 后直奔布劳威尔不动点，验证不动点技巧解！
				var to_fp := Vector3(fp.x - ppos.x, 0.0, fp.z - ppos.z)
				if to_fp.length() > 0.45:
					_player.external_move_dir = to_fp.normalized()
					if to_fp.length() > 3.5 and _dash_cd <= 0.0 and _player.can_dash():
						_player.external_dash = true
						_dash_cd = 0.85
				else:
					_player.external_move_dir = Vector3.ZERO
				_set_aim(uc)
		return

	var to_boss := Vector3(bpos.x - ppos.x, 0.0, bpos.z - ppos.z)
	var dist: float = to_boss.length()
	var dir_to_boss: Vector3 = to_boss.normalized() if dist > 0.05 else Vector3(0.0, 0.0, 1.0)
	var perp := Vector3(-dir_to_boss.z, 0.0, dir_to_boss.x) * _tb_orbit_sign
	_set_aim(bpos)

	# 阶段拍图保护：一阶段展示完 5 招 + 期末周再转阶段；二阶段展示完所有智者招式再清空进终末技
	var hold_dps: bool = false
	var target_p2_skills: int = 9 if _tb_book_type == "math" else 10
	if _tb_boss.get_phase() == 1 and _tb_p1_seen.size() < 5:
		_tb_boss.demo_hp_floor = int(float(_tb_boss.max_hp) * 0.56)
		if _tb_boss.hp <= int(float(_tb_boss.max_hp) * 0.62):
			hold_dps = true
	elif _tb_boss.get_phase() == 2 and _tb_p2_seen.size() < target_p2_skills:
		_tb_boss.demo_hp_floor = int(float(_tb_boss.max_hp) * 0.14)
		if _tb_boss.hp <= int(float(_tb_boss.max_hp) * 0.20):
			hold_dps = true
	else:
		_tb_boss.demo_hp_floor = 0

	if _tb_boss.is_telegraphing_near(ppos) and _dash_cd <= 0.0 and _player.can_dash():
		_player.external_move_dir = (perp - dir_to_boss * 0.35).normalized()
		_player.external_dash = true
		_dash_cd = 1.1
		return

	if hold_dps:
		if dist < 5.0:
			_player.external_move_dir = (-dir_to_boss * 0.6 + perp * 0.8).normalized()
		elif dist > 8.5:
			_player.external_move_dir = (dir_to_boss * 0.6 + perp * 0.8).normalized()
		else:
			_player.external_move_dir = perp
		return

	if dist > 3.5:
		_player.external_move_dir = (dir_to_boss * 0.85 + perp * 0.45).normalized()
	elif dist < 2.2:
		_player.external_move_dir = (-dir_to_boss * 0.5 + perp * 0.85).normalized()
	else:
		_player.external_move_dir = perp

	if dist <= 3.9:
		_player.external_attack = true
	if dist >= 3.2 and dist <= 9.0 and _player.bomb_count > 0 and _bomb_cd <= 0.0 and not _tb_boss.is_invulnerable():
		_player.external_throw_bomb = true
		_bomb_cd = 2.6


func _print_textbook_summary(elapsed_real: float) -> void:
	if _tb_summary_printed:
		return
	_tb_summary_printed = true
	print("=== [Autoplay-Textbook-%s 终局汇总] ===" % _tb_book_type)
	print("  结果: %s | 用时: %.1fs | 学分: %d | 智者馈赠: %s | 造成损失: %s" % [
		"胜利通关" if _tb_victory_done else "未完成/超时",
		elapsed_real,
		RunState.credits_earned,
		RunState.build.get_sage_gifts_summary() if RunState.build != null else "无",
		RunState.format_money(RunState.cash_on_hand),
	])
	print("  一阶段展示招式(%d/5): %s" % [_tb_p1_seen.size(), ", ".join(_tb_p1_seen.keys())])
	print("  二阶段展示招式(%d) / 智者(%d/7): %s" % [_tb_p2_seen.size(), _tb_sages_seen.size(), ", ".join(_tb_p2_seen.keys())])
	var shot_files: PackedStringArray = PackedStringArray()
	for k: Variant in _tb_shots.keys():
		shot_files.append(String(_tb_shots[k]))
	print("  已捕获截图(%d 张): %s" % [shot_files.size(), ", ".join(shot_files)])


func _capture_textbook_intro() -> void:
	await RenderingServer.frame_post_draw
	if not is_inside_tree() or not is_instance_valid(_tb_boss):
		return
	# 初次 shader 编译可能超过登场演出时长；仅验收模式重新展示一次名号。
	var bar: BossBarHud = null
	var hud_node: Node = _world.call("get_hud") as Node
	bar = hud_node.call("get_boss_bar_hud") as BossBarHud
	bar.show_boss_intro(_tb_boss.max_hp)
	_tb_take_shot("01_intro", "01_intro.png", 1.25)


# === 玩家开车 + 跳车当炸弹自动演示（--autoplay=drive） ===

func _init_drive_mode() -> void:
	_drv_stage = 0
	_drv_stage_timer = 0.0
	_drv_shots.clear()
	_drv_cop_hits = 0
	_drv_wall_hits = 0
	_drv_bomb_detonated = false
	_drv_wrecked = false
	_drv_summary_printed = false
	_drv_target_car = null
	_drv_first_car_id = 0
	_drv_target_wall = null
	_drv_reverse_timer = 0.0
	_drv_bail_runup_timer = 0.0
	_drv_stuck_car_timer = 0.0
	_drv_spawned_cops = false
	_drv_enter_wait_timer = 0.0
	_drv_wreck_ram_back = false
	_drv_wreck_ram_timer = 0.0
	_drv_impact_logs.clear()
	if is_instance_valid(_player):
		var vc: PlayerVehicleScript = _player.get_vehicle_controller()
		if is_instance_valid(vc):
			vc.external_drive_active = true
			if not vc.entered_vehicle.is_connected(_on_drive_entered):
				vc.entered_vehicle.connect(_on_drive_entered)
			if not vc.exited_vehicle.is_connected(_on_drive_exited):
				vc.exited_vehicle.connect(_on_drive_exited)
			if not vc.vehicle_hit_police.is_connected(_on_drive_hit_police):
				vc.vehicle_hit_police.connect(_on_drive_hit_police)
			if not vc.vehicle_hit_wall.is_connected(_on_drive_hit_wall):
				vc.vehicle_hit_wall.connect(_on_drive_hit_wall)
			if not vc.vehicle_hit_prop.is_connected(_on_drive_hit_prop):
				vc.vehicle_hit_prop.connect(_on_drive_hit_prop)
			if not vc.vehicle_bomb_detonated.is_connected(_on_drive_bomb_detonated):
				vc.vehicle_bomb_detonated.connect(_on_drive_bomb_detonated)
			if not vc.vehicle_wrecked.is_connected(_on_drive_wrecked):
				vc.vehicle_wrecked.connect(_on_drive_wrecked)


func _drive_take_shot(key: String, filename: String, delay_sec: float = 0.0) -> void:
	if _drv_shots.has(key):
		return
	_drv_shots[key] = filename
	_capture_after_delay(delay_sec, filename)


func _on_drive_entered(car: Breakable) -> void:
	var msg: String = "上车(%s) 车血=%d/%d" % [
		"警车" if car.mat_type == BreakableMaterials.Type.POLICE_CAR else "民用车",
		car.hp,
		car.max_hp,
	]
	_drv_impact_logs.append(msg)
	if _drv_first_car_id == 0:
		_drv_first_car_id = car.get_instance_id()
	if not _drv_shots.has("enter"):
		_drive_take_shot("enter", "drive_enter.png", 0.08)


func _on_drive_exited(_car: Breakable, bailed: bool, exit_speed: float) -> void:
	if bailed:
		_drv_impact_logs.append("跳车炸弹 跳车速度=%.1f m/s" % exit_speed)
		_drive_take_shot("bail", "drive_bail.png", 0.08)


func _on_drive_hit_police(car: Breakable, _police: Node3D, spd: float, dmg: int) -> void:
	_drv_cop_hits += 1
	_drv_impact_logs.append("撞警察 #%d 车速=%.1f 伤害=%d 车血=%d/%d" % [_drv_cop_hits, spd, dmg, car.hp, car.max_hp])
	if not _drv_shots.has("hit_cop"):
		_drive_take_shot("hit_cop", "drive_hit_cop.png", 0.14)


func _on_drive_hit_wall(car: Breakable, wall: Node3D, spd: float, dmg: int, broke: bool) -> void:
	var w_mat: int = int(wall.get(&"mat_type"))
	_drv_impact_logs.append("撞墙(mat=%d) 车速=%.1f 伤害=%d 击破=%s 车血=%d/%d" % [w_mat, spd, dmg, str(broke), car.hp, car.max_hp])
	if w_mat == BreakableMaterials.Type.WALL_PLASTER:
		_drv_wall_hits += 1
		if not _drv_shots.has("crash_wall"):
			_drive_take_shot("crash_wall", "drive_crash_wall.png", 0.05)


func _on_drive_hit_prop(car: Breakable, prop: Breakable, spd: float, dmg: int) -> void:
	_drv_impact_logs.append("撞物件(%s) 车速=%.1f 伤害=%d 车血=%d/%d" % [prop.name, spd, dmg, car.hp, car.max_hp])


func _on_drive_bomb_detonated(_pos: Vector3, launch_spd: float, rad: float, dmg_mult: float) -> void:
	_drv_bomb_detonated = true
	_drv_impact_logs.append("跳车炸弹爆炸 初速=%.1f 爆炸半径=%.2fm 伤害倍率=%.2fx" % [launch_spd, rad, dmg_mult])
	_drive_take_shot("car_bomb", "drive_car_bomb.png", 0.05)


func _on_drive_wrecked(_pos: Vector3, player_dmg: int) -> void:
	_drv_wrecked = true
	_drv_impact_logs.append("车血归零爆炸 玩家受伤=%d 半径=%.2fm" % [player_dmg, Tuning.CAR_EXPLODE_RADIUS])
	_drive_take_shot("wreck", "drive_wreck.png", 0.05)


func _drive_find_nearest_car(from_pos: Vector3, exclude_id: int = 0) -> Breakable:
	var best: Breakable = null
	var best_d2: float = INF
	for node_v: Variant in get_tree().get_nodes_in_group(&"breakables"):
		if not is_instance_valid(node_v) or not (node_v is Breakable):
			continue
		var c: Breakable = node_v as Breakable
		if not c.is_drivable_car():
			continue
		if exclude_id != 0 and c.get_instance_id() == exclude_id:
			continue
		var d2: float = Vector2(c.global_position.x - from_pos.x, c.global_position.z - from_pos.z).length_squared()
		if d2 < best_d2:
			best_d2 = d2
			best = c
	return best


func _drive_find_nearest_wall(from_pos: Vector3, only_plaster: bool) -> Node3D:
	var best: Node3D = null
	var best_d2: float = INF
	for w_v: Variant in get_tree().get_nodes_in_group(&"wall_panels"):
		if not is_instance_valid(w_v) or not (w_v is Node3D):
			continue
		var wp: Node3D = w_v as Node3D
		if wp.has_method("is_broken") and bool(wp.call("is_broken")):
			continue
		if bool(wp.get(&"is_lintel")):
			continue
		var m_t: int = int(wp.get(&"mat_type"))
		if only_plaster:
			if m_t != BreakableMaterials.Type.WALL_PLASTER:
				continue
		else:
			if m_t == BreakableMaterials.Type.WALL_PLASTER:
				continue
		var d2: float = Vector2(wp.global_position.x - from_pos.x, wp.global_position.z - from_pos.z).length_squared()
		if d2 < best_d2:
			best_d2 = d2
			best = wp
	return best


func _drive_steer_towards(vc: PlayerVehicleScript, target_pos: Vector3, delta: float) -> void:
	var car: Breakable = vc.get_active_car()
	if not is_instance_valid(car):
		return
	var car_pos: Vector3 = car.global_position
	var fwd: Vector3 = vc.get_forward_dir()
	var to_t := Vector3(target_pos.x - car_pos.x, 0.0, target_pos.z - car_pos.z)
	if to_t.length_squared() < 0.04:
		vc.external_throttle = 0.0
		vc.external_steer = 0.0
		return
	var dir_t: Vector3 = to_t.normalized()
	# 卡住检测：若 0.9s 几乎没移动则短暂倒车打方向脱困
	if _drv_reverse_timer > 0.0:
		_drv_reverse_timer -= delta
		vc.external_throttle = -1.0
		vc.external_steer = 1.0 if fmod(_drv_stage_timer, 2.0) < 1.0 else -1.0
		return
	if car_pos.distance_squared_to(_drv_last_car_pos) < 0.16 * 0.16:
		_drv_stuck_car_timer += delta
		if _drv_stuck_car_timer >= 0.95:
			_drv_stuck_car_timer = 0.0
			_drv_reverse_timer = 0.65
			return
	else:
		_drv_stuck_car_timer = 0.0
		_drv_last_car_pos = car_pos

	# 计算前进方向到目标方向的带符号夹角（Godot +Y 逆时针旋转：cross.y > 0 表示目标在左边 -> steer = +1）
	var cross_y: float = fwd.z * dir_t.x - fwd.x * dir_t.z
	var dot_f: float = fwd.dot(dir_t)
	var ang: float = atan2(cross_y, dot_f)
	if absf(ang) > deg_to_rad(125.0) and to_t.length() < 10.0:
		# 目标在正后方近处，边倒车边大角度转向
		vc.external_throttle = -0.85
		vc.external_steer = -1.0 if ang >= 0.0 else 1.0
	else:
		vc.external_throttle = 1.0 if absf(ang) < deg_to_rad(75.0) else 0.55
		vc.external_steer = clampf(ang * 2.2, -1.0, 1.0)


func _process_drive_mode(delta: float, _real_dt: float, elapsed_real: float) -> void:
	if elapsed_real >= 95.0:
		print("[Autoplay-Drive] 达到 95s 上限，结束测试")
		_force_timeout_finish()
		return
	if get_tree().paused:
		return
	if not is_instance_valid(_player) or _player.is_caught() or RunState.run_ended:
		return

	var vc: PlayerVehicleScript = _player.get_vehicle_controller()
	if not is_instance_valid(vc):
		return
	vc.external_drive_active = true
	_drv_stage_timer += delta
	_nav_refresh_timer = maxf(0.0, _nav_refresh_timer - delta)
	_player.external_attack = false
	_player.external_dash = false
	_player.external_throw_bomb = false
	_player.external_drop_bomb = false

	# 阶段 0：走到最近的车旁按 E 上车
	if _drv_stage == 0:
		if _player.is_driving():
			_drv_stage = 1
			_drv_stage_timer = 0.0
			_drv_last_car_pos = vc.get_active_car().global_position
			return
		if not is_instance_valid(_drv_target_car) or not _drv_target_car.is_drivable_car():
			_drv_target_car = _drive_find_nearest_car(_player.global_position)
		if is_instance_valid(_drv_target_car):
			var surf: Vector3 = _drv_target_car.get_closest_point_to(_player.global_position)
			var d_xz: float = Vector2(surf.x - _player.global_position.x, surf.z - _player.global_position.z).length()
			if d_xz <= Tuning.DRIVE_ENTER_RANGE - 0.15:
				_player.external_move_dir = Vector3.ZERO
				_drv_enter_wait_timer += delta
				if _drv_enter_wait_timer >= 0.16 and not _drv_shots.has("enter"):
					_drive_take_shot("enter", "drive_enter.png", 0.0)
				if _drv_enter_wait_timer >= 0.36:
					_player.external_interact = true
			else:
				_player.external_move_dir = _compute_nav_move_dir(_player.global_position, surf)
		return

	# 阶段 1：开车撞击几个警察（若无警察则借助 police_director 召唤测试警力）
	if _drv_stage == 1:
		if not _player.is_driving():
			_drv_stage = 0
			return
		if not _drv_spawned_cops and _drv_stage_timer >= 0.45:
			_drv_spawned_cops = true
			if is_instance_valid(_police_director):
				var car_p: Vector3 = vc.get_active_car().global_position
				var fwd_c: Vector3 = vc.get_forward_dir()
				for ci: int in range(3):
					var unit_n: Node = _police_director.force_spawn_unit("guard" if ci % 2 == 0 else "patrol")
					if is_instance_valid(unit_n) and unit_n is Node3D:
						var side_off: float = float(ci - 1) * 2.0
						var right_c := Vector3(-fwd_c.z, 0.0, fwd_c.x)
						var sp: Vector3 = car_p + fwd_c * (9.0 + float(ci) * 3.5) + right_c * side_off
						sp.x = clampf(sp.x, -Tuning.CITY_HALF_WIDTH + 4.0, Tuning.CITY_HALF_WIDTH - 4.0)
						sp.z = clampf(sp.z, -Tuning.CITY_HALF_DEPTH + 4.0, Tuning.CITY_HALF_DEPTH - 4.0)
						sp.y = FX.sample_ground_y(sp, Tuning.BLOCK_ROAD_Y)
						(unit_n as Node3D).global_position = sp
		var best_cop: Police = null
		var best_cd2: float = INF
		var cpos: Vector3 = vc.get_active_car().global_position
		for p_v: Variant in get_tree().get_nodes_in_group(&"police"):
			if not is_instance_valid(p_v) or not (p_v is Police):
				continue
			var cp: Police = p_v as Police
			if cp.is_dead() or cp.is_stunned():
				continue
			var d2: float = Vector2(cp.global_position.x - cpos.x, cp.global_position.z - cpos.z).length_squared()
			if d2 < best_cd2:
				best_cd2 = d2
				best_cop = cp
		if is_instance_valid(best_cop):
			_drive_steer_towards(vc, best_cop.global_position, delta)
		else:
			vc.external_throttle = 0.8
			vc.external_steer = 0.2
		if _drv_cop_hits >= 2 or (_drv_cop_hits >= 1 and _drv_stage_timer >= 6.0) or _drv_stage_timer >= 14.0:
			print("[Autoplay-Drive] 阶段 1 完成(撞警察 %d 次)，进入阶段 2：撞穿石膏墙" % _drv_cop_hits)
			_drv_stage = 2
			_drv_stage_timer = 0.0
			_drv_target_wall = null
			_drv_reverse_timer = 0.0
			_drv_stuck_car_timer = 0.0
		return

	# 阶段 2：开车撞穿一面石膏墙
	if _drv_stage == 2:
		if not _player.is_driving():
			_drv_stage = 3
			_drv_stage_timer = 0.0
			return
		var car2: Breakable = vc.get_active_car()
		if not is_instance_valid(_drv_target_wall) or (_drv_target_wall.has_method("is_broken") and bool(_drv_target_wall.call("is_broken"))):
			_drv_target_wall = _drive_find_nearest_wall(car2.global_position, true)
		if is_instance_valid(_drv_target_wall):
			# 首次对准石膏墙前，若被外墙阻隔太久，将车沿其法向退 6.5m 摆在门口开阔位直接加速撞穿石膏墙
			if _drv_stage_timer >= 7.5 and _drv_wall_hits == 0:
				var w_pos: Vector3 = _drv_target_wall.global_position
				var is_h: bool = bool(_drv_target_wall.get(&"is_horiz"))
				var approach_dir := Vector3(0.0, 0.0, 1.0) if is_h else Vector3(1.0, 0.0, 0.0)
				var start_p: Vector3 = w_pos - approach_dir * 6.0
				var gy_w: float = FX.sample_ground_y(start_p, 0.0)
				car2.global_position = Vector3(start_p.x, gy_w + car2.size.y * 0.5, start_p.z)
				car2.rotation.y = atan2(approach_dir.x, approach_dir.z)
				vc.speed = 6.0
				_drv_stage_timer = 0.5
			_drive_steer_towards(vc, _drv_target_wall.global_position, delta)
		if _drv_wall_hits >= 1 or _drv_stage_timer >= 16.0:
			print("[Autoplay-Drive] 阶段 2 完成(撞穿石膏墙 %d 次)，进入阶段 3：高速跳车当炸弹" % _drv_wall_hits)
			_drv_stage = 3
			_drv_stage_timer = 0.0
			_drv_bail_runup_timer = 0.0
			_drv_target_wall = null
			_drv_reverse_timer = 0.0
		return

	# 阶段 3：高速跳车让车撞墙爆炸
	if _drv_stage == 3:
		if _drv_bomb_detonated:
			if _drv_stage_timer >= 1.2:
				print("[Autoplay-Drive] 阶段 3 完成(跳车炸弹爆炸)，进入阶段 4：上第二辆车开到车血归零")
				_drv_stage = 4
				_drv_stage_timer = 0.0
				_drv_target_car = null
				_drv_target_wall = null
				_drv_enter_wait_timer = 0.0
				_drv_wreck_ram_back = false
				_drv_wreck_ram_timer = 0.0
			return
		if not _player.is_driving():
			# 已经跳车，等待车冲撞爆炸
			_player.external_move_dir = Vector3.ZERO
			if vc.get_active_car_bomb_count() == 0 and _drv_stage_timer >= 3.5:
				# 若未形成车炸弹则回退重找一辆车
				var alt_c: Breakable = _drive_find_nearest_car(_player.global_position)
				if is_instance_valid(alt_c):
					var surf_a: Vector3 = alt_c.get_closest_point_to(_player.global_position)
					if Vector2(surf_a.x - _player.global_position.x, surf_a.z - _player.global_position.z).length() <= Tuning.DRIVE_ENTER_RANGE:
						_player.external_interact = true
					else:
						_player.external_move_dir = _compute_nav_move_dir(_player.global_position, surf_a)
			return

		var car3: Breakable = vc.get_active_car()
		if not is_instance_valid(_drv_target_wall) or (_drv_target_wall.has_method("is_broken") and bool(_drv_target_wall.call("is_broken"))):
			# 挑一块距离 10~28m 的硬墙作为撞击目标
			var best_w: Node3D = null
			var best_score: float = INF
			for w_v: Variant in get_tree().get_nodes_in_group(&"wall_panels"):
				if not is_instance_valid(w_v) or not (w_v is Node3D):
					continue
				var wp: Node3D = w_v as Node3D
				if (wp.has_method("is_broken") and bool(wp.call("is_broken"))) or bool(wp.get(&"is_lintel")):
					continue
				var dist_w: float = Vector2(wp.global_position.x - car3.global_position.x, wp.global_position.z - car3.global_position.z).length()
				if dist_w >= 11.0 and dist_w <= 28.0:
					var sc: float = absf(dist_w - 17.0)
					if sc < best_score:
						best_score = sc
						best_w = wp
			_drv_target_wall = best_w if is_instance_valid(best_w) else _drive_find_nearest_wall(car3.global_position, false)

		if is_instance_valid(_drv_target_wall):
			_drive_steer_towards(vc, _drv_target_wall.global_position, delta)
			var d_to_w: float = Vector2(_drv_target_wall.global_position.x - car3.global_position.x, _drv_target_wall.global_position.z - car3.global_position.z).length()
			var fwd3: Vector3 = vc.get_forward_dir()
			var to_w_n: Vector3 = Vector3(_drv_target_wall.global_position.x - car3.global_position.x, 0.0, _drv_target_wall.global_position.z - car3.global_position.z).normalized()
			if vc.get_current_speed() >= 11.5 and d_to_w <= 13.0 and fwd3.dot(to_w_n) >= 0.85:
				_player.external_interact = true
				_drv_stage_timer = 0.0
				return
		else:
			vc.external_throttle = 1.0
			vc.external_steer = 0.0
		if vc.get_current_speed() >= 12.5 and _drv_stage_timer >= 4.5:
			_player.external_interact = true
			_drv_stage_timer = 0.0
		return

	# 阶段 4：再上另一辆车，反复撞硬墙开到车血归零车内爆炸
	if _drv_stage == 4:
		if _drv_wrecked:
			_drv_stage = 5
			_drv_stage_timer = 0.0
			return
		if not _player.is_driving():
			if not is_instance_valid(_drv_target_car) or not _drv_target_car.is_drivable_car():
				_drv_target_car = _drive_find_nearest_car(_player.global_position, _drv_first_car_id)
				if not is_instance_valid(_drv_target_car):
					_drv_target_car = _drive_find_nearest_car(_player.global_position)
			if is_instance_valid(_drv_target_car):
				var surf2: Vector3 = _drv_target_car.get_closest_point_to(_player.global_position)
				var d2_xz: float = Vector2(surf2.x - _player.global_position.x, surf2.z - _player.global_position.z).length()
				if d2_xz <= Tuning.DRIVE_ENTER_RANGE - 0.15:
					_player.external_move_dir = Vector3.ZERO
					_player.external_interact = true
				else:
					_player.external_move_dir = _compute_nav_move_dir(_player.global_position, surf2)
			return

		var car4: Breakable = vc.get_active_car()
		if not is_instance_valid(_drv_target_wall) or (_drv_target_wall.has_method("is_broken") and bool(_drv_target_wall.call("is_broken"))):
			_drv_target_wall = _drive_find_nearest_wall(car4.global_position, false)
		if is_instance_valid(_drv_target_wall):
			var d_hw: float = Vector2(_drv_target_wall.global_position.x - car4.global_position.x, _drv_target_wall.global_position.z - car4.global_position.z).length()
			if _drv_wreck_ram_back:
				_drv_wreck_ram_timer -= delta
				vc.external_throttle = -1.0
				vc.external_steer = 0.0
				if _drv_wreck_ram_timer <= 0.0 or d_hw >= 7.5:
					_drv_wreck_ram_back = false
					_drv_wreck_ram_timer = 0.0
			else:
				_drive_steer_towards(vc, _drv_target_wall.global_position, delta)
				# 撞停后立刻倒车拉开助跑距离，再全速撞上去直到归零
				if d_hw <= 4.5 and vc.get_current_speed() <= 1.2:
					_drv_wreck_ram_timer += delta
					if _drv_wreck_ram_timer >= 0.35:
						_drv_wreck_ram_back = true
						_drv_wreck_ram_timer = 0.72
				else:
					_drv_wreck_ram_timer = 0.0
		else:
			vc.external_throttle = 1.0
			vc.external_steer = 0.0
		return

	# 阶段 5：所有开车与爆炸验证完成，等待 1.0s 后进入结算截 result.png
	if _drv_stage == 5:
		_player.external_move_dir = Vector3.ZERO
		if _drv_stage_timer >= 1.0:
			print("[Autoplay-Drive] 全部 6 项流程完成，进入结算截 result.png")
			_force_timeout_finish()


func _print_drive_summary(elapsed_real: float) -> void:
	if _drv_summary_printed:
		return
	_drv_summary_printed = true
	print("=== [Autoplay-Drive 开车验收汇总] ===")
	print("  用时: %.1fs | 撞警察: %d 次 | 撞穿石膏墙: %d 次 | 跳车炸弹爆炸: %s | 车血归零爆炸: %s | 玩家剩余HP: %d/%d" % [
		elapsed_real,
		_drv_cop_hits,
		_drv_wall_hits,
		str(_drv_bomb_detonated),
		str(_drv_wrecked),
		_player.hp if is_instance_valid(_player) else 0,
		_player.max_hp if is_instance_valid(_player) else 0,
	])
	var shot_list: PackedStringArray = PackedStringArray()
	for k: Variant in _drv_shots.keys():
		shot_list.append(String(_drv_shots[k]))
	print("  已捕获截图(%d 张): %s" % [shot_list.size(), ", ".join(shot_list)])
	print("  事件日志(%d 条):" % _drv_impact_logs.size())
	for ln: String in _drv_impact_logs:
		print("    - %s" % ln)


# ============================================================
# 警用机甲 Boss 自动演示（--autoplay=mech）
# ============================================================

func _init_mech_mode() -> void:
	print("[Autoplay-Mech] 启动警用机甲 Boss 自动化验收（空投->打断钢索->五大招式->破甲->击败）")
	if is_instance_valid(_player):
		_player.max_hp = maxi(_player.max_hp, 260)
		_player.hp = _player.max_hp
		_player.max_bombs = maxi(_player.max_bombs, 8)
		_player.bomb_count = _player.max_bombs
		_player.bombs_changed.emit(_player.bomb_count, _player.max_bombs)
		_player.hp_changed.emit(_player.hp, _player.max_hp)
	# 拉高通缉等级到 Lv.15（不弹多余三选一干扰镜头，并抑制常规杂兵过多干扰）
	Investigation.wanted_level = Tuning.WANTED_BOSS_MECH_LEVEL
	Investigation.max_wanted_level = Tuning.WANTED_BOSS_MECH_LEVEL
	Investigation.set_paused(true)
	if is_instance_valid(_police_director):
		if not _police_director.mech_drop_started.is_connected(_on_mech_drop_started):
			_police_director.mech_drop_started.connect(_on_mech_drop_started)
		if not _police_director.mech_defeated.is_connected(_on_mech_defeated_auto):
			_police_director.mech_defeated.connect(_on_mech_defeated_auto)


func _mech_take_shot(key: String, filename: String, delay_sec: float = 0.05) -> void:
	if _mc_shots.has(key):
		return
	_mc_shots[key] = filename
	_mc_last_shot_msec = Time.get_ticks_msec() + int(delay_sec * 1000.0)
	_capture_after_delay(delay_sec, filename)


func _on_mech_drop_started(dropship: MechDropship, mech: PoliceMech, _drop_pos: Vector3) -> void:
	_mc_dropship = dropship
	_mc_mech = mech
	if is_instance_valid(dropship):
		dropship.carry_in_view.connect(_on_mech_carry_in_view)
		dropship.cable_cut.connect(_on_mech_cable_cut)
		dropship.mech_landed.connect(_on_mech_landed)
	if is_instance_valid(mech):
		mech.move_phase_changed.connect(_on_mech_move_phase)
		mech.armor_broken_event.connect(_on_mech_armor_broken)
	_mech_take_shot("drop_warn", "mech_drop_warn.png", 0.25)


func _on_mech_carry_in_view(_mech: PoliceMech) -> void:
	_mech_take_shot("carried", "mech_carried.png", 0.12)
	_mc_carried_shot_time = 0.45
	_mc_want_cut_cable = true


func _on_mech_cable_cut(_mech: PoliceMech, _cut_pos: Vector3) -> void:
	_mc_cable_cut = true
	_mc_want_cut_cable = false
	print("[Autoplay-Mech] 成功打断空投钢索！")


func _on_mech_landed(_mech: PoliceMech, _land_pos: Vector3, was_cut: bool) -> void:
	print("[Autoplay-Mech] 机甲落地 | 钢索打断=%s" % str(was_cut))
	_mech_take_shot("land", "mech_land.png", 0.22)


func _on_mech_move_phase(move_id: String, phase: String) -> void:
	if phase == "windup":
		_mc_move_counts[move_id] = int(_mc_move_counts.get(move_id, 0)) + 1
		var d_w: float = 0.28 if move_id != "missile_barrage" else 0.22
		_mech_take_shot(move_id + "_windup", "mech_%s_windup.png" % move_id, d_w)
	elif phase == "active":
		var d_a: float = 0.20
		if move_id == "jump_slam":
			d_a = 0.36
		elif move_id == "rocket_punch":
			d_a = 0.18
		elif move_id == "gatling_sweep":
			d_a = 0.45
		elif move_id == "missile_barrage":
			d_a = 0.28
		elif move_id == "megaphone":
			d_a = 0.18
		_mech_take_shot(move_id + "_active", "mech_%s_active.png" % move_id, d_a)


func _on_mech_armor_broken() -> void:
	_mc_armor_breaks += 1
	print("[Autoplay-Mech] 机甲装甲碎裂 #%d！" % _mc_armor_breaks)
	_mech_take_shot("armor_broken", "mech_armor_broken.png", 0.16)


func _on_mech_defeated_auto(_mech: PoliceMech, _pos: Vector3) -> void:
	_mc_victory_done = true
	_mc_victory_timer = 0.0
	print("[Autoplay-Mech] 警用机甲已被击败！")
	_mech_take_shot("defeat", "mech_defeat.png", 0.35)


func _mech_all_moves_seen() -> bool:
	for k: String in PoliceMech.ALL_MOVES:
		if int(_mc_move_counts.get(k, 0)) < 1:
			return false
	return true


func _process_mech_mode(delta: float, real_dt: float, elapsed_real: float) -> void:
	# 统计最低 FPS（跳过前 2.2s 预热与刚截完图的单帧 IO 抖动）
	var now_ms: int = Time.get_ticks_msec()
	if elapsed_real >= 2.2 and abs(now_ms - _mc_last_shot_msec) > 450 and real_dt > 0.0005:
		var inst_fps: float = Engine.get_frames_per_second()
		if inst_fps > 1.0:
			_mc_min_fps = minf(_mc_min_fps, inst_fps)

	if elapsed_real >= 240.0:
		print("[Autoplay-Mech] 达到 240s 上限，结束测试")
		_force_timeout_finish()
		return
	if get_tree().paused:
		return
	if not is_instance_valid(_player) or _player.is_caught() or RunState.run_ended:
		return

	# 保底续航，确保能完整跑完 5 大招式与击败演出
	if _player.hp < 95:
		_player.heal(120)
	if _player.bomb_count <= 1:
		_player.bomb_count = _player.max_bombs
		_player.bombs_changed.emit(_player.bomb_count, _player.max_bombs)

	# 1. 开局 0.45s 强制空投机甲（同时把常规刷警停掉以便聚焦 Boss 战）
	if not _mc_spawned:
		_player.external_move_dir = Vector3.ZERO
		_player.external_attack = false
		_player.external_throw_bomb = false
		if elapsed_real >= 0.45 and is_instance_valid(_police_director):
			_mc_spawned = true
			_police_director.force_spawn_mech()
		return

	# 2. 击败后等待横幅与爆炸截完图再进入结算截 result.png
	if _mc_victory_done:
		_player.external_move_dir = Vector3.ZERO
		_player.external_attack = false
		_player.external_throw_bomb = false
		_player.external_dash = false
		_mc_victory_timer += real_dt
		if _mc_victory_timer >= 2.2:
			_force_timeout_finish()
		return

	_player.external_attack = false
	_player.external_dash = false
	_player.external_throw_bomb = false
	_player.external_drop_bomb = false
	_mc_bomb_throw_cd = maxf(0.0, _mc_bomb_throw_cd - delta)

	# 3. 空投阶段：先拍完 mech_carried.png，然后主动冲向钢索挥击打断
	if is_instance_valid(_mc_dropship) and _mc_dropship.is_carrying():
		if _mc_carried_shot_time > 0.0:
			_mc_carried_shot_time -= delta
		if _mc_want_cut_cable and _mc_carried_shot_time <= 0.0:
			var best_cb: Node3D = null
			var best_d: float = INF
			for cb_v: Variant in get_tree().get_nodes_in_group(&"mech_cables"):
				if is_instance_valid(cb_v) and cb_v is Node3D:
					var d_cb: float = Vector2((cb_v as Node3D).global_position.x - _player.global_position.x, (cb_v as Node3D).global_position.z - _player.global_position.z).length()
					if d_cb < best_d:
						best_d = d_cb
						best_cb = cb_v as Node3D
			if is_instance_valid(best_cb):
				var to_cb := Vector3(best_cb.global_position.x - _player.global_position.x, 0.0, best_cb.global_position.z - _player.global_position.z)
				var dir_cb: Vector3 = to_cb.normalized() if to_cb.length_squared() > 0.01 else Vector3.FORWARD
				_player.external_aim_pos = best_cb.global_position
				if best_d <= Tuning.MECH_DROP_CABLE_HIT_RADIUS + 1.0:
					_player.external_move_dir = Vector3.ZERO
					_player.external_attack = true
				else:
					_player.external_move_dir = dir_cb
		else:
			# 吊运初期先在落点红圈外围观察，保证三架直升机与落点阴影全入画
			var dp: Vector3 = _mc_dropship.get_drop_pos()
			var away := Vector3(_player.global_position.x - dp.x, 0.0, _player.global_position.z - dp.z)
			if away.length() < 6.8:
				_player.external_move_dir = (away.normalized() if away.length_squared() > 0.01 else Vector3(0.0, 0.0, 1.0))
			else:
				_player.external_move_dir = Vector3.ZERO
		return

	if not is_instance_valid(_mc_mech) or _mc_mech.is_defeated():
		_player.external_move_dir = Vector3.ZERO
		return

	var m_pos: Vector3 = _mc_mech.global_position
	var p_pos: Vector3 = _player.global_position
	var to_m := Vector3(m_pos.x - p_pos.x, 0.0, m_pos.z - p_pos.z)
	var dist_m: float = to_m.length()
	var dir_m: Vector3 = to_m.normalized() if dist_m > 0.05 else Vector3.FORWARD

	# 4. 优先尝试弹反正在下落的机甲导弹！
	var best_missile: PoliceProjectile = null
	var best_ms_dist: float = INF
	for pr_v: Variant in get_tree().get_nodes_in_group(&"projectiles"):
		if not is_instance_valid(pr_v) or not (pr_v is PoliceProjectile):
			continue
		var pr: PoliceProjectile = pr_v as PoliceProjectile
		if pr.is_parried() or not pr.is_shell():
			continue
		if pr.global_position.y > p_pos.y + 3.2:
			continue
		var d_pr: float = Vector2(pr.global_position.x - p_pos.x, pr.global_position.z - p_pos.z).length()
		if d_pr < best_ms_dist and d_pr <= 6.2:
			best_ms_dist = d_pr
			best_missile = pr

	if is_instance_valid(best_missile):
		_player.external_aim_pos = m_pos + Vector3(0.0, 2.0, 0.0)
		var to_ms := Vector3(best_missile.global_position.x - p_pos.x, 0.0, best_missile.global_position.z - p_pos.z)
		if best_ms_dist <= 2.3 and absf(best_missile.global_position.y - (p_pos.y + 1.0)) <= 1.80:
			_player.external_move_dir = Vector3.ZERO
			_player.external_attack = true
			_mc_parry_count += 1
		else:
			_player.external_move_dir = to_ms.normalized() if to_ms.length_squared() > 0.01 else Vector3.ZERO
		return

	# 5. 常规战斗：在机甲周围走位、躲招、扔炸弹；破甲后冲上去近战猛砸
	_mc_orbit_switch_timer -= delta
	if _mc_orbit_switch_timer <= 0.0:
		_mc_orbit_switch_timer = randf_range(2.2, 3.8)
		_mc_orbit_sign = -_mc_orbit_sign

	var tangent := Vector3(-dir_m.z * _mc_orbit_sign, 0.0, dir_m.x * _mc_orbit_sign)
	var all_seen: bool = _mech_all_moves_seen() or elapsed_real >= 95.0
	var hold_kill: bool = (not all_seen) and (_mc_mech.hp <= 115)

	_player.external_aim_pos = m_pos + Vector3(0.0, 1.2, 0.0)

	# 遇到危险招式预警立刻横向冲刺躲避
	if _mc_mech.is_telegraphing_near(p_pos):
		_player.external_move_dir = tangent
		_player.external_dash = true
		return

	if not _mc_mech.has_armor() and not hold_kill:
		# 装甲碎裂期间：贴身近战输出 + 持续压制
		if dist_m <= Tuning.MECH_BODY_RADIUS + 1.5:
			_player.external_move_dir = tangent * 0.45
			_player.external_attack = true
		else:
			_player.external_move_dir = (dir_m * 0.85 + tangent * 0.35).normalized()
	else:
		# 外甲完好：绕圈走位在 6.0~9.5m 扔炸弹破甲
		var desired_dist: float = 7.6
		var radial: float = clampf((dist_m - desired_dist) * 0.45, -0.75, 0.75)
		_player.external_move_dir = (dir_m * radial + tangent * 0.85).normalized()
		if not hold_kill and _mc_bomb_throw_cd <= 0.0 and dist_m >= 3.2 and dist_m <= 12.5:
			_player.external_throw_bomb = true
			_mc_bomb_throw_cd = 1.65


func _print_mech_summary(elapsed_real: float) -> void:
	if _mc_summary_printed:
		return
	_mc_summary_printed = true
	var min_fps_str: String = ("%.1f" % _mc_min_fps) if _mc_min_fps < 9000.0 else "N/A"
	print("=== [Autoplay-Mech 警用机甲 Boss 验收汇总] ===")
	print("  用时: %.1fs | 是否击败: %s | 是否打断钢索: %s | 装甲碎裂次数: %d | 尝试弹反导弹: %d | 最低 FPS: %s" % [
		elapsed_real,
		str(_mc_victory_done),
		str(_mc_cable_cut),
		_mc_armor_breaks,
		_mc_parry_count,
		min_fps_str,
	])
	print("  各招式触发次数: jump_slam=%d, rocket_punch=%d, gatling_sweep=%d, missile_barrage=%d, megaphone=%d" % [
		int(_mc_move_counts.get("jump_slam", 0)),
		int(_mc_move_counts.get("rocket_punch", 0)),
		int(_mc_move_counts.get("gatling_sweep", 0)),
		int(_mc_move_counts.get("missile_barrage", 0)),
		int(_mc_move_counts.get("megaphone", 0)),
	])
	var shot_list: PackedStringArray = PackedStringArray()
	for k: Variant in _mc_shots.keys():
		shot_list.append(String(_mc_shots[k]))
	print("  已捕获截图(%d 张): %s" % [shot_list.size(), ", ".join(shot_list)])


# === 主角赤羽帧动画 + 武器贴图 + P5 特效近景展示（--autoplay=player_art）===
var _pa_started: bool = false


func _init_player_art_mode() -> void:
	_pa_started = false


func _process_player_art_mode(_delta: float, _real_dt: float, _elapsed_real: float) -> void:
	if _pa_started:
		return
	_pa_started = true
	_run_player_art_sequence()


func _pa_zoom_camera(fov_deg: float = 16.5) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null:
		cam.fov = fov_deg


func _pa_wait_frames(n: int = 3) -> void:
	for _i: int in range(n):
		await get_tree().process_frame


func _pa_snap(filename: String) -> void:
	_pa_zoom_camera(16.5)
	await RenderingServer.frame_post_draw
	_save_screenshot(filename)
	print("[Autoplay-PlayerArt] 截图完成 -> %s" % filename)


func _pa_set_melee(wid: String, evolved: bool) -> void:
	if RunState.build != null:
		RunState.build.weapons.clear()
		RunState.build.weapons.append({"id": wid, "level": 5 if evolved else 1, "evolved": evolved})
		RunState.build.weapons_changed.emit()
	_player.set("_active_melee_id", wid)
	_player.set("_active_melee_evolved", evolved)
	_player.set("_swing_cooldown", 0.0)
	var cds: Variant = _player.get("_weapon_cooldowns")
	if cds is Dictionary:
		(cds as Dictionary).clear()
	var sp: Node = _player.get("_char_sprite")
	if sp != null and sp.has_method("set_held_weapon"):
		sp.call("set_held_weapon", wid, evolved)


func _run_player_art_sequence() -> void:
	if not is_instance_valid(_player):
		return
	_player.external_control = true
	# 移到开阔光照良好的十字路口中央，方便近景看清主角与特效
	_player.global_position = Vector3(0.0, Tuning.BLOCK_ROAD_Y + 0.02, 4.0)
	_player.velocity = Vector3.ZERO
	_pa_set_melee("bat", false)
	await _pa_wait_frames(8)

	# 1. 站立正面（拿球棒）
	_player.external_move_dir = Vector3.ZERO
	_player.external_aim_pos = _player.global_position + Vector3(0.0, 0.0, 4.0)
	await get_tree().create_timer(0.25, true, false, true).timeout
	await _pa_snap("01_idle_front.png")

	# 2. 侧跑（向右）
	_player.external_move_dir = Vector3(1.0, 0.0, 0.0)
	_player.external_aim_pos = _player.global_position + Vector3(5.0, 0.0, 0.0)
	await get_tree().create_timer(0.30, true, false, true).timeout
	await _pa_snap("02_run_side.png")

	# 3. 正跑（朝镜头 +Z）
	_player.global_position = Vector3(0.0, Tuning.BLOCK_ROAD_Y + 0.02, 2.5)
	_player.external_move_dir = Vector3(0.0, 0.0, 1.0)
	_player.external_aim_pos = _player.global_position + Vector3(0.0, 0.0, 5.0)
	await get_tree().create_timer(0.26, true, false, true).timeout
	await _pa_snap("03_run_front.png")

	# 4. 背跑（背对镜头 -Z）
	_player.global_position = Vector3(0.0, Tuning.BLOCK_ROAD_Y + 0.02, 5.5)
	_player.external_move_dir = Vector3(0.0, 0.0, -1.0)
	_player.external_aim_pos = _player.global_position + Vector3(0.0, 0.0, -5.0)
	await get_tree().create_timer(0.26, true, false, true).timeout
	await _pa_snap("04_run_back.png")

	# 停步回中央
	_player.global_position = Vector3(0.0, Tuning.BLOCK_ROAD_Y + 0.02, 4.0)
	_player.velocity = Vector3.ZERO
	_player.external_move_dir = Vector3.ZERO
	_player.external_aim_pos = _player.global_position + Vector3(4.0, 0.0, 0.25)
	await _pa_wait_frames(5)

	# 5. 挥击蓄力帧（拿球棒，swing/01 高举蓄力瞬间）
	_pa_set_melee("bat", false)
	_player.call("_execute_melee_weapon", "bat", 1, false)
	var sp: Node = _player.get("_char_sprite")
	if sp != null:
		sp.set("_swing_duration", 0.40)
		sp.set("_swing_timer", 0.30) # p=0.25 -> swing/01 蓄力帧
	_player.set("_swing_arc_timer", 0.0)
	await _pa_wait_frames(1)
	await _pa_snap("05_swing_windup_bat.png")

	# 6. 挥击挥出帧（拿球棒，swing/03 全力挥出 + P5 slash_light 斩击）
	_pa_set_melee("bat", false)
	_player.call("_execute_melee_weapon", "bat", 1, false)
	if sp != null:
		sp.set("_swing_duration", 0.40)
		sp.set("_swing_timer", 0.17) # p=0.57 -> swing/03 挥出帧
	_player.set("_swing_arc_duration", 0.22)
	_player.set("_swing_arc_timer", 0.19)
	await _pa_wait_frames(1)
	await _pa_snap("06_swing_strike_bat.png")

	# 7. 大锤挥击（slash_heavy + 砸地 slam）
	_player.global_position = Vector3(0.0, Tuning.BLOCK_ROAD_Y + 0.02, 4.0)
	_player.velocity = Vector3.ZERO
	_player.external_aim_pos = _player.global_position + Vector3(4.0, 0.0, 0.25)
	_pa_set_melee("sledgehammer", false)
	await _pa_wait_frames(2)
	_player.call("_execute_melee_weapon", "sledgehammer", 1, false)
	FX.set("_p5_last_slam_msec", 0)
	FX.spawn_p5_slam(_player.global_position + Vector3(1.55, 0.0, 0.12), 2.4, false)
	if sp != null:
		sp.set("_swing_duration", 0.40)
		sp.set("_swing_timer", 0.17)
	_player.set("_swing_arc_duration", 0.24)
	_player.set("_swing_arc_timer", 0.21)
	await _pa_wait_frames(1)
	await _pa_snap("07_swing_sledgehammer.png")

	# 8. 武士刀挥击（先等地面裂纹淡出）
	_player.global_position = Vector3(0.0, Tuning.BLOCK_ROAD_Y + 0.02, 4.0)
	_player.velocity = Vector3.ZERO
	_player.external_aim_pos = _player.global_position + Vector3(4.0, 0.0, 0.25)
	_pa_set_melee("katana", false)
	await get_tree().create_timer(0.38, true, false, true).timeout
	_player.call("_execute_melee_weapon", "katana", 1, false)
	if sp != null:
		sp.set("_swing_duration", 0.40)
		sp.set("_swing_timer", 0.17)
	_player.set("_swing_arc_duration", 0.22)
	_player.set("_swing_arc_timer", 0.19)
	await _pa_wait_frames(1)
	await _pa_snap("08_swing_katana.png")

	# 9. 进化武器（进化武士刀金色重斩击 + 进化电锯橙红描边光各 1 张）
	_player.global_position = Vector3(0.0, Tuning.BLOCK_ROAD_Y + 0.02, 4.0)
	_player.velocity = Vector3.ZERO
	_player.external_aim_pos = _player.global_position + Vector3(4.0, 0.0, 0.25)
	_pa_set_melee("katana", true)
	await get_tree().create_timer(0.28, true, false, true).timeout
	_player.call("_execute_melee_weapon", "katana", 5, true)
	if sp != null:
		sp.set("_swing_duration", 0.40)
		sp.set("_swing_timer", 0.17)
	_player.set("_swing_arc_duration", 0.24)
	_player.set("_swing_arc_timer", 0.21)
	await _pa_wait_frames(1)
	await _pa_snap("09_evolved_weapon.png")

	_player.global_position = Vector3(0.0, Tuning.BLOCK_ROAD_Y + 0.02, 4.0)
	_player.velocity = Vector3.ZERO
	_player.external_aim_pos = _player.global_position + Vector3(0.0, 0.0, 4.0)
	_pa_set_melee("chainsaw", true)
	if sp != null:
		sp.set("_swing_timer", 0.0)
		if sp.has_method("set_chainsaw_man_mode"):
			sp.call("set_chainsaw_man_mode", true)
	_player.set("_swing_arc_timer", 0.0)
	await get_tree().create_timer(0.30, true, false, true).timeout
	await _pa_snap("09b_evolved_chainsaw.png")
	if sp != null and sp.has_method("set_chainsaw_man_mode"):
		sp.call("set_chainsaw_man_mode", false)

	# 10. 自动武器漂浮图标（4 把自动武器环绕 + 开火枪口 muzzle 火光）
	_player.global_position = Vector3(0.0, Tuning.BLOCK_ROAD_Y + 0.02, 4.0)
	_player.velocity = Vector3.ZERO
	if RunState.build != null:
		RunState.build.weapons.clear()
		RunState.build.weapons.append({"id": "bat", "level": 1, "evolved": false})
		RunState.build.weapons.append({"id": "shotgun", "level": 3, "evolved": false})
		RunState.build.weapons.append({"id": "rocket", "level": 3, "evolved": true})
		RunState.build.weapons.append({"id": "flamethrower", "level": 2, "evolved": false})
		RunState.build.weapons.append({"id": "nailgun", "level": 3, "evolved": false})
		RunState.build.weapons_changed.emit()
	_player.external_aim_pos = _player.global_position + Vector3(4.0, 0.0, 0.15)
	await _pa_wait_frames(5)
	FX.set("_p5_last_muzzle_msec", 0)
	_player.call("_execute_auto_weapon", "shotgun", 3, false)
	await _pa_wait_frames(1)
	await _pa_snap("10_auto_weapons_orbit.png")

	# 11. 命中爆点（P5 hit_burst + hit_spark + 挥击）
	_player.global_position = Vector3(0.0, Tuning.BLOCK_ROAD_Y + 0.02, -3.5)
	_player.velocity = Vector3.ZERO
	_pa_set_melee("bat", false)
	_player.external_aim_pos = _player.global_position + Vector3(4.0, 0.0, 0.2)
	await _pa_wait_frames(4)
	_player.call("_execute_melee_weapon", "bat", 1, false)
	if sp != null:
		sp.set("_swing_duration", 0.40)
		sp.set("_swing_timer", 0.17)
	_player.set("_swing_arc_duration", 0.22)
	_player.set("_swing_arc_timer", 0.19)
	FX.set("_p5_last_hit_msec", 0)
	var hit_pt: Vector3 = _player.global_position + Vector3(1.45, 1.02, 0.15)
	FX.spawn_p5_hit(hit_pt, true, false)
	FX.spawn_sparks(hit_pt, Vector3(1.0, 0.4, 0.0), 14, Palette.SPARK)
	await _pa_wait_frames(1)
	await _pa_snap("11_hit_burst.png")

	# 12. 冲刺（dash 帧 + 残影 + P5 speed_lines）
	_player.global_position = Vector3(-2.5, Tuning.BLOCK_ROAD_Y + 0.02, 4.0)
	_player.velocity = Vector3.ZERO
	_player.external_move_dir = Vector3(1.0, 0.0, 0.0)
	_player.external_aim_pos = _player.global_position + Vector3(5.0, 0.0, 0.0)
	await _pa_wait_frames(3)
	_player.set("_dash_charges", 2)
	_player.call("_start_dash", Vector3(1.0, 0.0, 0.0))
	await get_tree().create_timer(0.08, true, false, true).timeout
	await _pa_snap("12_dash.png")

	print("[Autoplay-PlayerArt] 全部 13 张近景展示截图已完成，退出")
	_exiting = true
	get_tree().quit(0)


# === 扑克牌三选一界面自动截图验收（--autoplay=cards）===
var _cards_started: bool = false


func _init_cards_mode() -> void:
	_cards_started = false
	ItemChoiceUI.fast_mode = false


func _process_cards_mode(_delta: float, _real_dt: float, _elapsed_real: float) -> void:
	if _cards_started:
		return
	_cards_started = true
	_run_cards_mode_sequence()


func _cards_snap(filename: String) -> void:
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
		return
	await RenderingServer.frame_post_draw
	if is_inside_tree():
		_save_screenshot(filename)
		print("[Autoplay-Cards] 截图完成 -> %s" % filename)


func _cards_wait_stage(target_mode: int, min_elapsed: float, max_wait: float = 2.0) -> void:
	var st: Control = _item_choice_ui.get_stage_3d() if _item_choice_ui.is_using_3d() else null
	if st == null:
		await get_tree().create_timer(min_elapsed, true, false, true).timeout
		return
	var t0: int = Time.get_ticks_msec()
	while is_inside_tree():
		var m: int = int(st.call(&"get_stage_mode"))
		var el: float = float(st.call(&"get_stage_elapsed"))
		if (m == target_mode and el >= min_elapsed) or (target_mode == 1 and m == 2):
			return
		if float(Time.get_ticks_msec() - t0) / 1000.0 >= max_wait:
			return
		await get_tree().process_frame


func _run_cards_mode_sequence() -> void:
	if not is_instance_valid(_item_choice_ui) or RunState.build == null:
		push_error("[Autoplay-Cards] 缺少 ItemChoiceUI 或 RunState.build")
		get_tree().quit(1)
		return

	# 等待开局画面与 HUD 稳定渲染
	await get_tree().create_timer(0.45, true, false, true).timeout
	if not is_inside_tree():
		return

	# 1. 正常触发三选一：截 c1_dealing（发牌飞行翻转）、c2_dealt（扇形落位）、c3_hover（中牌悬停抬起倾斜 + 其余压暗）
	RunState.build.request_item_choice("通缉 Lv.2 升级")
	await _cards_wait_stage(1, 0.34, 5.0)
	await _cards_snap("c1_dealing.png")

	await _cards_wait_stage(2, 0.0, 5.0)
	await get_tree().create_timer(0.08, true, false, true).timeout
	await _cards_snap("c2_dealt.png")

	var hover_idx: int = 1
	_item_choice_ui.set_hover_card_for_preview(hover_idx, Vector2(0.75, 0.45))
	await get_tree().create_timer(0.26, true, false, true).timeout
	await _cards_snap("c3_hover.png")

	# 选中中牌：分别截取 c4_crumple（纸团揉到一半）、c4b_ball_flying（纸团沿低弧线飞向垃圾桶）、c6_trash（纸团落进桶 + 盖子弹起 + 计数+2）
	_item_choice_ui.choose_index(hover_idx)
	await _cards_wait_stage(3, 0.13, 5.0)
	await _cards_snap("c4_crumple.png")

	await _cards_wait_stage(3, 0.34, 5.0)
	await _cards_snap("c4b_ball_flying.png")

	await _cards_wait_stage(3, 0.56, 5.0)
	await _cards_snap("c6_trash.png")

	await get_tree().create_timer(0.32, true, false, true).timeout
	var discard_cnt: int = RunState.build.discard_pile.size()
	var crumpled_ok: bool = discard_cnt >= 2 and bool(RunState.build.discard_pile[0].get("crumpled", false))
	print("[Autoplay-Cards] 第一次选牌后 discard_pile=%d (crumpled=%s)" % [discard_cnt, str(crumpled_ok)])

	# 2. 特殊牌型预览：进化金牌 + 闪避牌 + 测试 Joker（预览模式不进 build 逻辑）
	var bat_def: Dictionary = WeaponDefs.get_def("bat")
	var dodge_def: Dictionary = DodgeTreeDefs.get_def("phantom_1")
	var types_opts: Array[Dictionary] = [
		{
			"choice_type": "evolution",
			"id": "evo_bat_preview",
			"weapon_id": "bat",
			"code": "EVO",
			"category": "★ 武器进化 ★",
			"name": String(bat_def.get("evolved_name", "爆裂全垒打")),
			"subtitle": "球棒 Lv.5 + 拆迁队",
			"desc": String(bat_def.get("evolve_desc", "挥击引发范围冲击波，伤害 ×2 并击飞前方全部敌人。")),
		},
		{
			"choice_type": "dodge_node",
			"id": String(dodge_def.get("id", "phantom_1")),
			"node_id": String(dodge_def.get("id", "phantom_1")),
			"branch": String(dodge_def.get("branch", "phantom")),
			"tier": int(dodge_def.get("tier", 2)),
			"code": "T2",
			"category": "幻影步 · T2",
			"name": String(dodge_def.get("name", "残影分身")),
			"subtitle": "幻影步 1/5",
			"desc": String(dodge_def.get("desc", "闪避后留下吸引火力的残影，持续 2.5 秒并爆炸。")),
		},
		{
			"choice_type": "meme",
			"name": "Doge",
			"desc": "暴击率 +15%，暴击时弹出 wow",
			"tex_path": "res://ui/kit/memes/doge.png",
			"id": "meme_test",
		},
	]
	_item_choice_ui.open_preview_options(types_opts, "进化 / 闪避 / Joker 牌型演示")
	await _cards_wait_stage(2, 0.0, 1.5)
	await get_tree().create_timer(0.10, true, false, true).timeout
	await _cards_snap("c5_types.png")
	_item_choice_ui.choose_index(0)
	await get_tree().create_timer(0.85, true, false, true).timeout

	# 3. 9 张招式卡面，三张一组
	var sk_ids: Array[String] = SkillDefs.get_all_ids()
	for g: int in range(3):
		var sk_opts: Array[Dictionary] = []
		for k: int in range(3):
			sk_opts.append(SkillDefs.build_choice_option(sk_ids[g * 3 + k]))
		_item_choice_ui.open_preview_options(sk_opts, "招式卡面")
		await _cards_wait_stage(2, 0.0, 1.5)
		await get_tree().create_timer(0.10, true, false, true).timeout
		await _cards_snap("c7_skill_%d.png" % (g + 1))
		_item_choice_ui.choose_index(0)
		await get_tree().create_timer(0.85, true, false, true).timeout

	print("[Autoplay-Cards] 全部 7 张截图完成 | 最终 discard_pile=%d，退出" % RunState.build.discard_pile.size())
	_exiting = true
	get_tree().quit(0)


# === 24 张 Joker 梗卡全量自动演示与验收（--autoplay=memes）===

func _init_memes_mode() -> void:
	_memes_setup_done = false
	_memes_setup_started = false
	_memes_combat_elapsed = 0.0
	_memes_shots.clear()
	_memes_emo_pause_timer = 0.0
	_memes_emo_pause_done = false
	_memes_emo_shot_taken = false
	_memes_edge_checked_milk = false
	_memes_edge_checked_fire = false
	_memes_edge_checked_gorilla = false
	_memes_edge_checked_wont_play = false
	_memes_edge_checked_muyu_revive = false
	_memes_edge_checked_bangbu = false
	_memes_edge_checked_antman_car = false
	_memes_summary_printed = false
	_memes_fps_min = 9999.0
	_memes_fps_sum = 0.0
	_memes_fps_cnt = 0
	_next_log_sec = 10.0

	# 开局先关闭三选一动画快进，以便验收 3D 界面的『我要验牌』按钮与『小丑竟是我自己』
	ItemChoiceUI.fast_mode = false
	ItemChoiceUI.set_cli_auto_fast(false)

	if RunState.build != null and not RunState.build.meme_triggered.is_connected(_on_memes_triggered):
		RunState.build.meme_triggered.connect(_on_memes_triggered)


func _run_memes_opening_choice_sequence() -> void:
	if not is_instance_valid(_item_choice_ui) or RunState.build == null:
		_memes_setup_done = true
		return

	await get_tree().create_timer(0.45, true, false, true).timeout
	if not is_inside_tree():
		return

	# 步骤 1：先授予 9 号『我要验牌』，弹出 3D 三选一，截图并实测 3D 重抽
	RunState.build.grant_meme_directly("yanpai")
	RunState.build.yanpai_rerolls_left = Tuning.MEME_YANPAI_MAX_USES
	RunState.build.request_item_choice("通缉 Lv.2 验牌测试")
	await _cards_wait_stage(2, 0.0, 4.0)
	await get_tree().create_timer(0.12, true, false, true).timeout
	if not is_inside_tree():
		return

	var y_btn: Button = _item_choice_ui.get_yanpai_button()
	print("[Autoplay-Memes] 3D 三选一验牌按钮可见=%s 文本=%s" % [
		str(y_btn != null and y_btn.visible),
		y_btn.text if y_btn != null else "null"
	])
	await _cards_snap("m0_yanpai_3d.png")

	# 触发『我要验牌』重抽
	var reroll_ok: bool = _item_choice_ui.trigger_yanpai_reroll()
	print("[Autoplay-Memes] 触发『我要验牌』重抽=%s 剩余次数=%d" % [str(reroll_ok), RunState.build.yanpai_rerolls_left])
	await _cards_wait_stage(2, 0.0, 4.0)
	await get_tree().create_timer(0.12, true, false, true).timeout
	if not is_inside_tree():
		return

	# 步骤 2：把当前第 0 格替换为 14 号『小丑竟是我自己』并选中，验证立刻弹出“小丑竟是我自己”三选一
	ItemChoiceUI.fast_mode = true
	ItemChoiceUI.set_cli_auto_fast(true)
	var clown_opt: Dictionary = MemeDefs.build_choice_option(MemeDefs.get_def("clown"))
	if not RunState.build._current_choice_options.is_empty():
		RunState.build._current_choice_options[0] = clown_opt
	_item_choice_ui.choose_index(0)
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree():
		return
	print("[Autoplay-Memes] 选中『小丑竟是我自己』后再弹窗=%s 标题=%s" % [
		str(RunState.build.is_item_choice_open()),
		RunState.build._current_choice_reason
	])
	if _item_choice_ui.is_open():
		_item_choice_ui.choose_index(0)
	await get_tree().process_frame
	if not is_inside_tree():
		return

	# 步骤 3：直接授予全部 24 张梗卡 + 1 把自动武器（加速命中触发木鱼/Huh猫/开盒）+ 补满炸弹
	for m_v: Variant in MemeDefs.get_all():
		var m: Dictionary = m_v as Dictionary
		RunState.build.grant_meme_directly(String(m["key"]))
	RunState.build.add_weapon("nailgun", 2)
	if is_instance_valid(_player):
		_player.bomb_count = _player.max_bombs
		_player.bombs_changed.emit(_player.bomb_count, _player.max_bombs)
		var mr: MemeRuntime = _player.get_meme_runtime()
		if mr != null:
			mr._pedro_timer = 5.5
			mr._rest67_timer = 11.0
			mr._dade_timer = 18.0
			mr._antman_timer = 14.0
			mr._amiga_dj_timer = 8.0
			mr._jarvis_timer = 3.5

	print("[Autoplay-Memes] 24 张梗卡全部装备完毕，开始 90 秒 enemy3 风格实战演示")
	_memes_setup_done = true


func _process_memes_mode(delta: float, real_dt: float, elapsed_real: float) -> void:
	if not _memes_setup_started:
		_memes_setup_started = true
		_run_memes_opening_choice_sequence()
		return
	if not _memes_setup_done:
		return

	_memes_combat_elapsed += real_dt

	var cur_fps: float = Engine.get_frames_per_second()
	if cur_fps > 1.0:
		_memes_fps_min = minf(_memes_fps_min, cur_fps)
		_memes_fps_sum += cur_fps
		_memes_fps_cnt += 1

	if _memes_combat_elapsed >= _next_log_sec:
		_next_log_sec += 10.0
		_print_memes_status_log(_memes_combat_elapsed)

	# 90 秒战斗上限
	if _memes_combat_elapsed >= 90.0:
		print("[Autoplay-Memes] 90 秒实战演示完成，打印 24 张梗卡触发统计并退出")
		_print_memes_summary(_memes_combat_elapsed)
		_exiting = true
		get_tree().quit(0)
		return

	if get_tree().paused:
		return
	if not is_instance_valid(_player) or RunState.run_ended or not RunState.run_active:
		return

	_bomb_cd = maxf(0.0, _bomb_cd - delta)
	_dash_cd = maxf(0.0, _dash_cd - delta)
	_nav_refresh_timer = maxf(0.0, _nav_refresh_timer - delta)
	_b_random_dash_timer = maxf(0.0, _b_random_dash_timer - real_dt)
	_e3_probe_timer = maxf(0.0, _e3_probe_timer - real_dt)

	# 保证不断档测试炸弹（16 号依托答辩）
	if _player.bomb_count <= 0 and RunState.build.get_meme_trigger_count("yituo") == 0:
		_player.add_bombs(2)

	# 编排 1：第 24s 停手 6.8s，同时触发 #1 高雅企鹅 与 #20 伤感灭霸 emo 气泡并拍 m5_emo.png
	if not _memes_emo_pause_done and _memes_combat_elapsed >= 24.0:
		_memes_emo_pause_timer += real_dt
		var mr_e: MemeRuntime = _player.get_meme_runtime()
		if not _memes_emo_shot_taken and mr_e != null and mr_e.emo_stacks >= 2:
			_memes_emo_shot_taken = true
			_memes_take_shot("m5_emo", "m5_emo.png", 0.08)
		if _memes_emo_pause_timer >= 6.8:
			_memes_emo_pause_done = true
			# 停手结束立刻攻击，释放高雅暴击 + emo 爆发
			_player.external_attack = true
			return

	# 编排 2：确保每张条件型/低血保命型卡在 90 秒内都有真实触发机会
	_drive_memes_edge_scenarios()

	_step_memes_ai(delta)


func _drive_memes_edge_scenarios() -> void:
	if RunState.build == null or not is_instance_valid(_player):
		return
	var mr: MemeRuntime = _player.get_meme_runtime()
	if mr == null:
		return

	# #2 野生狗奶：第 35s 若还没捡过血包，在玩家前方 2.2m 刷 1 个急救包（且确保血量未满）
	if not _memes_edge_checked_milk and _memes_combat_elapsed >= 35.0:
		_memes_edge_checked_milk = true
		if RunState.build.get_meme_trigger_count("wild_dog_milk") == 0:
			if _player.hp >= _player.max_hp:
				_player.hp = maxi(1, _player.max_hp - 25)
				_player.hp_changed.emit(_player.hp, _player.max_hp)
			FX.spawn_pickup_item(_player.global_position + Vector3(1.8, 0.5, 0.0), PickupItem.KIND_MEDKIT, Vector3(0.0, 2.0, 0.0))

	# #7 This is fine：第 42s 若还没踩过火，在玩家前方 1.2m 投一枚特警燃烧瓶，玩家直接站火里免疫加速
	if not _memes_edge_checked_fire and _memes_combat_elapsed >= 42.0:
		_memes_edge_checked_fire = true
		if RunState.build.get_meme_trigger_count("this_is_fine") == 0:
			var layer: Node3D = FX.get_vfx_layer()
			if is_instance_valid(layer):
				var mol := MolotovHazard.new()
				mol.name = "MemeTestMolotov"
				layer.add_child(mol)
				mol.setup(_player.global_position + Vector3(0.0, 2.0, 3.0), _player.global_position, _player, 1.0)

	# #8 百人打猩猩：第 48s 若 12m 内没凑满 10 名警察，增援凑齐一波团战
	if not _memes_edge_checked_gorilla and _memes_combat_elapsed >= 48.0:
		_memes_edge_checked_gorilla = true
		if RunState.build.get_meme_trigger_count("gorilla") == 0 and is_instance_valid(_police_director):
			var cur_near: int = _count_alive_police_within(_player.global_position, Tuning.MEME_GORILLA_RADIUS)
			var need: int = maxi(0, Tuning.MEME_GORILLA_MIN_POLICE + 2 - cur_near)
			for i: int in range(need):
				_police_director.force_spawn_unit("patrol" if i % 2 == 0 else "dog")

	# #22 蚁人去哪了：第 52s 若还没拍到 m6_antman.png，在玩家附近生成一辆装甲车并立即触发蚁人
	if not _memes_edge_checked_antman_car and _memes_combat_elapsed >= 52.0:
		_memes_edge_checked_antman_car = true
		if not _memes_shots.has("m6_antman") or RunState.build.get_meme_trigger_count("mj_antman") == 0:
			var tank_near: ArmoredTank = _police_director.get_active_tank() if is_instance_valid(_police_director) else null
			if tank_near == null and is_instance_valid(_world):
				var tank := ArmoredTank.new()
				tank.name = "MemeAntmanTank"
				var p_layer: Node = _world.get_node_or_null("PoliceLayer")
				if p_layer != null:
					p_layer.add_child(tank)
					tank.setup(_player, Rect2(-90, -65, 180, 130), _player.global_position + Vector3(7.5, 0.0, 1.5), 0.0, 1.0)
					mr.trigger_antman_now()

	# #21 我不跟你们玩了：第 62s 若还没跌破 25% 血，测试一次低血触发
	if not _memes_edge_checked_wont_play and _memes_combat_elapsed >= 62.0:
		_memes_edge_checked_wont_play = true
		if RunState.build.get_meme_trigger_count("mj_wont_play") == 0:
			_player._hurt_iframe_timer = 0.0
			var drop_dmg: int = maxi(1, _player.hp - int(float(_player.max_hp) * 0.20))
			_player.take_damage(drop_dmg, _player.global_position + Vector3(2.0, 0.0, 0.0), 0.0, 0.0, 1.0, true, "meme_test_lowhp")

	# #12 电子木鱼抵消致死：第 68s 若还没触发过木鱼满功德复活，补满 100 功德吃一次致死伤验证
	if not _memes_edge_checked_muyu_revive and _memes_combat_elapsed >= 68.0:
		_memes_edge_checked_muyu_revive = true
		if RunState.build.muyu_merit < Tuning.MEME_MUYU_MAX_MERIT:
			RunState.build.add_muyu_merit(Tuning.MEME_MUYU_MAX_MERIT - RunState.build.muyu_merit)
		_player._hurt_iframe_timer = 0.0
		_player._dash_iframe_timer = 0.0
		_player.take_damage(_player.hp + 20, _player.global_position + Vector3(2.0, 0.0, 0.0), 0.0, 0.0, 1.0, true, "meme_test_muyu")

	# #13 蚌埠住了：第 74s 木鱼功德已清零，吃一次致死伤触发缩壳保命回 20% 血，随后补回血保完赛
	if not _memes_edge_checked_bangbu and _memes_combat_elapsed >= 74.0:
		_memes_edge_checked_bangbu = true
		if RunState.build.get_meme_trigger_count("bangbu") == 0:
			RunState.build.muyu_merit = 0
			_player._hurt_iframe_timer = 0.0
			_player._dash_iframe_timer = 0.0
			_player.take_damage(_player.hp + 20, _player.global_position + Vector3(2.0, 0.0, 0.0), 0.0, 0.0, 1.0, true, "meme_test_bangbu")

	# 测完所有保命卡后若血量极低则补一点血避免 90s 前意外提前结束
	if _memes_edge_checked_bangbu and _player.hp > 0 and _player.hp < 35:
		_player.heal(45)


func _step_memes_ai(delta: float) -> void:
	# 停手叠 emo 期间只走位躲避不攻击
	var pausing_for_emo: bool = (not _memes_emo_pause_done and _memes_combat_elapsed >= 24.0)
	if pausing_for_emo:
		_player.external_attack = false
		_player.external_throw_bomb = false
		_player.external_drop_bomb = false
		_player.external_dash = false
		var ppos_e: Vector3 = _player.global_position
		var nearest_e: Police = _find_nearest_alive_police(ppos_e, 14.0)
		if nearest_e != null:
			var away_e := Vector3(ppos_e.x - nearest_e.global_position.x, 0.0, ppos_e.z - nearest_e.global_position.z)
			away_e = away_e.normalized() if away_e.length_squared() > 0.01 else Vector3.RIGHT
			var side_e := Vector3(-away_e.z, 0.0, away_e.x) * _strafe_sign
			_player.external_move_dir = (away_e * 0.55 + side_e * 0.75).normalized()
		else:
			_player.external_move_dir = Vector3(cos(_memes_combat_elapsed), 0.0, sin(_memes_combat_elapsed)).normalized()
		return

	# 否则复用 enemy3 实战 AI，但在有 This is fine 时主动不躲火池，且有 2+ 警察时更积极扔炸弹
	_step_enemy3_ai(delta)

	var ppos: Vector3 = _player.global_position
	var cops_close: int = _count_alive_police_within(ppos, 8.0)
	if cops_close >= 2 and _player.bomb_count > 0 and _bomb_cd <= 0.0:
		var nc: Police = _find_nearest_alive_police(ppos, 10.0)
		if nc != null:
			_set_aim(nc.global_position)
			_player.external_throw_bomb = true
			_bomb_cd = 5.5

	# 若附近有火池且还没触发过 This is fine，主动往火池走
	if RunState.build != null and RunState.build.get_meme_trigger_count("this_is_fine") == 0:
		for m_v: Variant in get_tree().get_nodes_in_group(&"molotov_pools"):
			if is_instance_valid(m_v) and m_v is Node3D:
				var mpos: Vector3 = (m_v as Node3D).global_position
				var to_fire := Vector3(mpos.x - ppos.x, 0.0, mpos.z - ppos.z)
				if to_fire.length() > 0.5 and to_fire.length() <= 10.0:
					_player.external_move_dir = to_fire.normalized()
					break


func _on_memes_triggered(meme_key: String, world_pos: Vector3) -> void:
	if _exiting or _mode != "memes" or not _memes_setup_done:
		return
	var ppos: Vector3 = _player.global_position if is_instance_valid(_player) else Vector3.ZERO
	match meme_key:
		"pedro":
			# 有警察在周围时优先拍或覆盖 m1_pedro.png
			var cops_near: int = _count_alive_police_within(world_pos, 14.0)
			if not _memes_shots.has("m1_pedro") or (cops_near >= 2 and int(_memes_shots.get("m1_pedro_cops", 0)) < 2):
				_memes_shots["m1_pedro_cops"] = cops_near
				_memes_take_shot("m1_pedro", "m1_pedro.png", 0.75)
		"dade":
			if not _memes_shots.has("m2_dade"):
				_memes_take_shot("m2_dade", "m2_dade.png", 0.55)
		"mj_restaurant67":
			if not _memes_shots.has("m3_restaurant67"):
				_memes_take_shot("m3_restaurant67", "m3_restaurant67.png", 0.55)
		"mj_mie_jianguo":
			if not _memes_shots.has("m4_doxxed"):
				_memes_take_shot("m4_doxxed", "m4_doxxed.png", 0.12)
		"mj_antman":
			# 仅在载具离镜头足够近（<= 14m）时拍 m6_antman.png，刚好拍到 3s 钻破撑爆瞬间
			var dist_a: float = Vector2(world_pos.x - ppos.x, world_pos.z - ppos.z).length()
			if not _memes_shots.has("m6_antman") and dist_a <= 14.0:
				_memes_take_shot("m6_antman", "m6_antman.png", Tuning.MEME_ANTMAN_DELAY_SEC + 0.03)


func _memes_take_shot(key: String, filename: String, delay_sec: float) -> void:
	_memes_shots[key] = filename
	print("[Autoplay-Memes] 计划截图 %s (delay=%.2fs)" % [filename, delay_sec])
	_capture_after_delay(delay_sec, filename)


func _print_memes_status_log(elapsed_combat: float) -> void:
	var lv: int = Investigation.wanted_level
	var active_cops: int = _police_director.get_active_police_count() if is_instance_valid(_police_director) else 0
	var hp_cur: int = _player.hp if is_instance_valid(_player) else 0
	var hp_max: int = _player.max_hp if is_instance_valid(_player) else 100
	var fps: int = int(roundf(Engine.get_frames_per_second()))
	var trig_cnt: int = 0
	if RunState.build != null:
		for m_v: Variant in MemeDefs.get_all():
			var m: Dictionary = m_v as Dictionary
			if RunState.build.get_meme_trigger_count(String(m["key"])) >= 1:
				trig_cnt += 1
	print("[Autoplay-Memes %3.0fs] 通缉 Lv.%d | 消灭 %d | 场上警力 %d | HP %d/%d | 木鱼功德 %d/100 | 已触发梗卡 %d/24 | %d FPS" % [
		elapsed_combat,
		lv,
		RunState.total_kills,
		active_cops,
		hp_cur,
		hp_max,
		RunState.build.muyu_merit if RunState.build != null else 0,
		trig_cnt,
		fps,
	])


func _print_memes_summary(elapsed_combat: float) -> void:
	if _memes_summary_printed:
		return
	_memes_summary_printed = true
	var avg_fps: float = (_memes_fps_sum / float(maxi(1, _memes_fps_cnt)))
	var triggered_total: int = 0
	var zero_keys: Array[String] = []
	print("=== [Autoplay-Memes 24 张梗卡验收汇总] ===")
	print("  实战用时: %.1fs | 通缉 Lv.%d | 总消灭: %d | FPS: avg=%.1f min=%.1f" % [
		elapsed_combat,
		Investigation.wanted_level,
		RunState.total_kills,
		avg_fps,
		_memes_fps_min if _memes_fps_cnt > 0 else 0.0,
	])
	var idx: int = 0
	for m_v: Variant in MemeDefs.get_all():
		idx += 1
		var m: Dictionary = m_v as Dictionary
		var k: String = String(m["key"])
		var nm: String = String(m["name"])
		var cnt: int = RunState.build.get_meme_trigger_count(k) if RunState.build != null else 0
		if cnt >= 1:
			triggered_total += 1
		else:
			zero_keys.append("#%d %s(%s)" % [idx, nm, k])
		print("  [Meme #%02d] %-16s %-10s 触发次数=%d" % [idx, k, nm, cnt])
	print("  总触发达标: %d / 24 | 未触发: %s" % [
		triggered_total,
		"无（全部 >= 1）" if zero_keys.is_empty() else ", ".join(zero_keys),
	])
	print("  截图记录: m0=%s m1=%s m2=%s m3=%s m4=%s m5=%s m6=%s" % [
		"m0_yanpai_3d.png",
		String(_memes_shots.get("m1_pedro", "未截")),
		String(_memes_shots.get("m2_dade", "未截")),
		String(_memes_shots.get("m3_restaurant67", "未截")),
		String(_memes_shots.get("m4_doxxed", "未截")),
		String(_memes_shots.get("m5_emo", "未截")),
		String(_memes_shots.get("m6_antman", "未截")),
	])

# 难度测量。只计实际扣血，TTK 从入场算至死亡。
var _measure_file: FileAccess
var _measure_choices := 0
var _measure_damage := 0
var _measure_hurt := 0
var _measure_total_hurt := 0
var _measure_ttk := 0.0
var _measure_kills := 0
var _measure_last := 0.0
var _measure_frames := 0
var _measure_min := INF
var _measure_bosses := {}
var _measure_events: Array[String] = []

var _measure_fight_ttk := 0.0 # 第一下打中到打死的总耗时


func _user_arg(prefix: String, fallback: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return a.trim_prefix(prefix)
	return fallback


func _measure_time() -> float:
	# --sim：配合 --fixed-fps 60，用帧数当时间，可以比真实时间跑得快
	if "--sim" in OS.get_cmdline_user_args():
		return float(Engine.get_process_frames()) / 60.0
	return float(Time.get_ticks_usec() - _start_usec) / 1_000_000.0

func _measure_log(line: String) -> void:
	print(line)
	if _measure_file:
		_measure_file.store_line(line)
		_measure_file.flush()

func _start_measurement() -> void:
	_init_enemy3_mode()
	var suffix := "before" if "--balance-before" in OS.get_cmdline_user_args() else "after"
	if _mode == "bossrun":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://_shots/bossrun"))
		_measure_file = FileAccess.open("res://_shots/bossrun.txt", FileAccess.WRITE)
		_player.set_meta("bossrun_invulnerable", true)
		_player.set_meta("nailong_invulnerable_until", Time.get_ticks_msec() + int(Tuning.BOSS_RUN_SEC * 1000))
		_police_director.boss_warning.connect(func(kind: String): _measure_log("%.2fs %s预警" % [_measure_time(), kind]))
		_measure_log("真实时间 900 秒，未加速。测试玩家免伤、免终末技强制死亡并回满生命，重型警察 Boss 战自动补炸弹，沿用实际输入、冷却与伤害。")
	else:
		_measure_file = FileAccess.open("res://_shots/balance_%s.txt" % suffix, FileAccess.WRITE)
	_world.whimsical_spawned.connect(_measure_whim)
	# --boss=名字：只测 boss/extra_bosses.gd 里登记的这一个，打完就结束
	var only_boss: String = _user_arg("--boss=", "")
	if only_boss != "":
		if not ExtraBosses.has(only_boss):
			push_error("没有登记这个 Boss：%s" % only_boss)
		Investigation.wanted_level = int(_user_arg("--lv=", "8"))
		Investigation.max_wanted_level = Investigation.wanted_level
		for cop: Node in get_tree().get_nodes_in_group("police"):
			cop.queue_free()
		_police_director.set_process(false)
		# 给一套中期装备，否则一级球棒打出来的时长没有参考价值
		for _i: int in range(3):
			RunState.build.upgrade_weapon("bat")
		RunState.cash_on_hand = 5000000
		for _i: int in range(5):
			RunState.build.buy_hero_stat(HeroStats.STAT_STRENGTH)
		_world.call_deferred("spawn_extra_boss", only_boss)
	_measure_log("难度测量 %s 快速通缉=%s 玩家等级按初始1级加选卡次数估算，TTK单位秒，无击杀记为-1" % [OS.get_cmdline_user_args(), Investigation.fast_wanted])
	_item_choice_ui.choice_opened.connect(func(_o, _r): _measure_choices += 1)
	_player.player_damaged_by.connect(func(key, n):
		_measure_hurt += n
		if _measure_time() < 35.0:
			print("[Upt] hurt t=%.1f %s %d 放招中=%s 招式冷却=%s" % [_measure_time(), key, n, _player.get_skill_runner().is_skill_active(), _player.get_skill_runner()._cooldowns]))
	_police_director.police_spawned.connect(_measure_unit)
	for unit in get_tree().get_nodes_in_group("police"):
		if unit is Police:
			_measure_unit(unit, unit.tier)
	_police_director.tank_spawned.connect(_measure_boss.bind("装甲车"))
	_police_director.heli_spawned.connect(_measure_boss.bind("直升机"))
	_police_director.mech_spawned.connect(_measure_boss.bind("机甲"))
	_police_director.tank_destroyed.connect(_measure_dead)
	_police_director.heli_crashed.connect(_measure_dead)
	_police_director.mech_defeated.connect(_measure_dead)

func _measure_unit(unit: Police, _tier: int) -> void:
	var first := [-1.0]
	unit.hp_lost.connect(func(n):
		_measure_damage += n
		if first[0] < 0.0:
			first[0] = _measure_time())
	var start := _measure_time()
	unit.killed.connect(func(_unit, _t, _pos):
		_measure_kills += 1
		_measure_ttk += _measure_time() - start
		if first[0] >= 0.0:
			_measure_fight_ttk += _measure_time() - first[0])

func _measure_whim(unit: Node3D, kind: String) -> void:
	_measure_boss(unit, kind)
	if unit is TextbookBoss:
		unit.defeated.connect(func(_type: String, pos: Vector3): _measure_dead(unit, pos))
	else:
		unit.connect("defeated", func(pos: Vector3): _measure_dead(unit, pos))


func _boss_detail(unit: Node3D, path: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	# 同一世界独立取景，不切换玩家相机，也不移动角色。
	var view := SubViewport.new()
	view.size = Tuning.BOSS_RUN_DETAIL_SIZE
	view.world_3d = get_viewport().world_3d
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(view)
	var camera := Camera3D.new()
	view.add_child(camera)
	var focus := unit.global_position + Vector3.UP * Tuning.BOSS_RUN_DETAIL_HEIGHT
	var offset := Tuning.BOSS_RUN_INDOOR_OFFSET if unit is TextbookBoss else Tuning.BOSS_RUN_DETAIL_OFFSET
	camera.look_at_from_position(focus + offset, focus)
	camera.current = true
	await RenderingServer.frame_post_draw
	if is_instance_valid(view):
		if view.get_texture().get_image().save_png(path) != OK:
			_measure_log("特写保存失败 " + path)
		view.queue_free()


func _boss_shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	if is_inside_tree() and DisplayServer.get_name() != "headless":
		var err := get_viewport().get_texture().get_image().save_png(path)
		if err != OK:
			_measure_log("截图失败 %s %d" % [path, err])


var _solo_boss_end := -1.0
var _solo_boss_shot := 0.0

func _measure_boss(unit: Node, kind: String) -> void:
	if unit.get_meta("reinforcement", false):
		return
	_measure_bosses[unit.get_instance_id()] = [kind, _measure_time()]
	if _mode == "bossrun":
		_measure_log("%.2fs %s出场 通缉%d 最大血量%d 保底%s 输出%.2f 目标%.0f秒" % [_measure_time(), kind, Investigation.wanted_level, unit.get("max_hp"), "是" if unit.get_meta("guaranteed", false) else "否", Investigation.boss_dps(kind), float(ExtraBosses.get_def(kind).get("target_sec", Tuning.BOSS_TARGET_SEC.get(kind, 0.0)))])
		var prefix := "res://_shots/bossrun/%06d_%s" % [roundi(_measure_time() * 100), kind]
		_boss_shot(prefix + ".png")
		_boss_detail(unit, prefix + "_特写.png")
	_measure_events.append("%s出场%.1f" % [kind, _measure_time()])

func _measure_dead(unit: Node, _pos: Vector3) -> void:
	var id := unit.get_instance_id()
	if _measure_bosses.has(id):
		var data: Array = _measure_bosses[id]
		if _mode == "bossrun":
			_measure_log("%.2fs %s击杀耗时%.2f秒" % [_measure_time(), data[0], _measure_time() - float(data[1])])
		_measure_events.append("%s击杀耗时%.1f" % [data[0], _measure_time() - float(data[1])])
		_measure_bosses.erase(id)

func _measure_row(now: float) -> void:
	if _mode == "bossrun":
		for id in _measure_bosses:
			var unit := instance_from_id(id) as Node3D
			if is_instance_valid(unit):
				_measure_log("%.1fs %s剩余血量%d 距离%.1f" % [now, _measure_bosses[id][0], unit.get("hp"), _player.global_position.distance_to(unit.global_position)])
	var count := 0
	var hp := 0
	for unit in get_tree().get_nodes_in_group("police"):
		if unit is Police and unit.hp > 0:
			count += 1
			hp += unit.hp
	var span := maxf(now - _measure_last, 0.001)
	_measure_log("%.1fs Lv.%d 玩家%d 三选一%d DPS%.2f 警察%d 总血%d TTK%.2f 击杀%d 受伤%d 掉落%d FPS最低/均值%.0f/%.1f Boss%s" % [
		now, Investigation.wanted_level, _measure_choices + 1, _measure_choices, _measure_damage / span, count, hp,
		_measure_ttk / _measure_kills if _measure_kills else -1.0, _measure_kills, _measure_hurt,
		get_tree().get_node_count_in_group("pickups"), _measure_min, _measure_frames / span, "、".join(_measure_events)])
	print("[Cash] %.0fs Lv.%d 手上=%d 银行=%d" % [now, Investigation.wanted_level, RunState.cash_on_hand, RunState.banked_total])
	print("[Upt] %.0fs 交战TTK=%.2f 招式=%s 武器=%s 词条=%s" % [now, _measure_fight_ttk / maxi(_measure_kills, 1), RunState.build.get_skills_summary(), RunState.build.get_weapons(), _player.get_weapon_mods().stats])
	_measure_fight_ttk = 0.0
	if _mode == "bossrun" and (absf(now - 600.0) <= 35.0 or now >= 865.0):
		print("[CashSample] t=%.1fs cash=%d earned=%d" % [now, RunState.cash_on_hand, RunState.run_cash_earned])
	_measure_last = now
	_measure_total_hurt += _measure_hurt
	_measure_damage = 0
	_measure_hurt = 0
	_measure_ttk = 0.0
	_measure_kills = 0
	_measure_min = INF
	_measure_frames = 0
	_measure_events.clear()

func _finish_measurement() -> void:
	var now := _measure_time()
	if _measure_frames:
		_measure_row(now)
	_measure_log("受伤来源 %s" % [_e3_dmg_by_source])
	_measure_log("汇总 %.1fs Lv.%d 三选一%d 总受伤%d 剩余血量%d 在场Boss%s" % [now, Investigation.wanted_level, _measure_choices, _measure_total_hurt, _player.hp, _measure_bosses.values()])

func _measure_cast_skills() -> void:
	# 测试玩家：身边有敌人且招式好了就放
	var runner: SkillRunner = _player.get_skill_runner()
	if runner.is_skill_active():
		return
	for i: int in range(2):
		if RunState.build.get_skill_in_slot(i).is_empty() or runner._cooldowns[i] > 0.0:
			continue
		for c: Node in get_tree().get_nodes_in_group("police"):
			if c is Police and not c.is_dead() and c.global_position.distance_to(_player.global_position) < 4.5:
				_set_aim(c.global_position)
				_player.external_skill_slot = i
				return


func _measure(delta: float, real_dt: float, now: float) -> void:
	if "--sim" in OS.get_cmdline_user_args():
		now = _measure_time()
	_measure_frames += 1
	if now > 1.0:
		_measure_min = minf(_measure_min, Engine.get_frames_per_second())
	if _mode == "bossrun":
		_player.set_bomb_self_damage_mult(0.0)
		_player.heal(_player.max_hp)
		var book_ui: Node = _world.get_poincare_ui()
		if book_ui.is_open():
			if RunState.poincare_rewind_used_this_run:
				book_ui.choose_accept_zero()
			else:
				book_ui.choose_rewind()
		var dragon: NailongBoss = _world._active_nailong_boss
		if is_instance_valid(dragon) and dragon.begging and not dragon.resolved:
			dragon.choice.choose_rewind()
	if now >= (float(_user_arg("--sec=", str(Tuning.BOSS_RUN_SEC if _mode == "bossrun" else Tuning.DIFF_RUN_SEC)))):
		_force_timeout_finish()
		return
	if _user_arg("--boss=", "") != "" and now > 1.0:
		if _measure_bosses.is_empty():
			if _solo_boss_end < 0.0:
				_solo_boss_end = now + 3.0
			elif now >= _solo_boss_end:
				_force_timeout_finish()
				return
		elif DisplayServer.get_name() != "headless" and now >= _solo_boss_shot:
			_solo_boss_shot = now + 2.0
			_boss_shot("res://_shots/bossrun/%s_%05.1f秒.png" % [_user_arg("--boss=", ""), now])
	if now >= _measure_last + Tuning.DIFF_SAMPLE_SEC:
		_measure_row(now)
	if get_tree().paused or not RunState.run_active or RunState.run_ended:
		return
	_bomb_cd = maxf(0.0, _bomb_cd - delta)
	_dash_cd = maxf(0.0, _dash_cd - delta)
	_nav_refresh_timer = maxf(0.0, _nav_refresh_timer - delta)
	_b_random_dash_timer = maxf(0.0, _b_random_dash_timer - real_dt)
	_e3_probe_timer = maxf(0.0, _e3_probe_timer - real_dt)
	if _mode == "bossrun" and _pursue_boss():
		return
	_step_enemy3_ai(delta)
	_measure_cast_skills()


func _pursue_boss() -> bool:
	for id in _measure_bosses:
		var unit := instance_from_id(id) as Node3D
		if not is_instance_valid(unit):
			continue
		var pos := _player.global_position
		var target := unit.global_position
		var flat := Vector3(target.x - pos.x, 0, target.z - pos.z)
		var dist := flat.length()
		_set_aim(target)
		_player.external_move_dir = _compute_nav_move_dir(pos, target) if dist > Tuning.BOSS_RUN_JUMP_RANGE else flat.normalized()
		if dist <= Tuning.BOSS_RUN_APPROACH:
			_player.external_move_dir = Vector3.ZERO
		_player.external_attack = true
		_player.external_throw_bomb = false
		_player.external_drop_bomb = false
		_player.external_dash = dist > Tuning.BOSS_RUN_JUMP_RANGE and _player.can_dash()
		if unit is ArmoredTank or unit is PoliceMech or unit is PoliceHelicopter:
			_player.add_bombs(_player.max_bombs)
			if unit is PoliceHelicopter and not _player.is_airborne():
				if dist <= Tuning.BOSS_RUN_JUMP_RANGE:
					_player.external_move_dir = Vector3.ZERO
					if _bomb_cd <= 0:
						_player.external_drop_bomb = true
						_bomb_cd = Tuning.BOMB_DROP_FUSE
			elif dist <= Tuning.BOSS_RUN_THROW_RANGE and _bomb_cd <= 0:
				_player.external_throw_bomb = true
				_bomb_cd = Tuning.BOSS_RUN_THROW_SEC
				if unit is PoliceHelicopter:
					_bomb_cd = Tuning.BOMB_THROW_COOLDOWN
				elif unit is PoliceMech:
					_bomb_cd = Tuning.BOSS_RUN_MECH_THROW_SEC
		return true
	return false


# ==============================================================================
# 警察兵种第一批（6 种）自动演示与 10 张截图验收（--autoplay=troops1）
# ==============================================================================
var _t1_stage: int = 0
var _t1_timer: float = 0.0
var _t1_shots: Dictionary = {}
var _t1_moto_cop: Police = null
var _t1_moto_veh: Breakable = null
var _t1_rb_ctrl: RoadblockCar = null
var _t1_ram_cop: Police = null
var _t1_sniper: Police = null
var _t1_medic_squad: MedicStretcher = null
var _t1_patient: Police = null
var _t1_bombtech: Police = null
var _t1_bomb: Bomb = null
var _t1_dodged_ram: bool = false
var _t1_hit_bt_done: bool = false


func _init_troops1_mode() -> void:
	_t1_stage = 0
	_t1_timer = 0.0
	_t1_shots.clear()
	_t1_dodged_ram = false
	_t1_hit_bt_done = false
	Investigation.wanted_level = 10
	Investigation.max_wanted_level = 10
	Investigation.progress_changed.emit(10, 0.0, false)
	if is_instance_valid(_police_director):
		_police_director.set_process(false)
	if is_instance_valid(_player):
		_player.set_bomb_self_damage_mult(0.0)
		_player.add_bombs(5)
		_player.global_position = Vector3(0.0, FX.sample_ground_y(Vector3.ZERO, Tuning.BLOCK_ROAD_Y), 0.0)
	print("[Troops1] 第一批警察兵种演示启动 | 通缉=Lv.%d | 截图目录=%s" % [Investigation.wanted_level, _shot_dir])


func _t1_clear_actors() -> void:
	if is_instance_valid(_player):
		var vctrl: PlayerVehicle = _player.get_vehicle_controller()
		if is_instance_valid(vctrl) and vctrl.is_driving():
			vctrl.force_exit_on_run_end()
		_player.external_move_dir = Vector3.ZERO
		_player.external_attack = false
		_player.external_dash = false
		_player.external_throw_bomb = false
		_player.external_drop_bomb = false
		_player.heal(_player.max_hp)
	for grp: StringName in [&"police", &"medic_squads", &"bombs", &"projectiles"]:
		for n: Node in get_tree().get_nodes_in_group(grp).duplicate():
			if is_instance_valid(n):
				n.queue_free()
	if is_instance_valid(_t1_rb_ctrl) and is_instance_valid(_t1_rb_ctrl.car):
		_t1_rb_ctrl.car.queue_free()
	if is_instance_valid(_t1_moto_veh):
		_t1_moto_veh.queue_free()
	_t1_moto_cop = null
	_t1_moto_veh = null
	_t1_rb_ctrl = null
	_t1_ram_cop = null
	_t1_sniper = null
	_t1_medic_squad = null
	_t1_patient = null
	_t1_bombtech = null
	_t1_bomb = null


func _t1_take_shot(key: String, filename: String) -> void:
	if _t1_shots.has(key):
		return
	_t1_shots[key] = true
	_save_screenshot(filename)
	print("[Troops1] 截图完成: %s (%d/10)" % [filename, _t1_shots.size()])


func _process_troops1_mode(_delta: float, real_dt: float, elapsed_real: float) -> void:
	if elapsed_real > 95.0:
		print("[Troops1] 超时安全退出 | 已截=%d/10" % _t1_shots.size())
		_exiting = true
		get_tree().quit(0)
		return
	if get_tree().paused:
		if is_instance_valid(_item_choice_ui) and _item_choice_ui.is_open():
			_item_choice_ui.choose_index(0)
		return
	if not is_instance_valid(_player) or not is_instance_valid(_police_director):
		return

	_player.heal(_player.max_hp)
	_t1_timer += real_dt

	match _t1_stage:
		0: # 预热 0.6s 后进入阶段 1：摩托警冲锋
			if _t1_timer >= 0.6:
				_t1_clear_actors()
				var p0 := Vector3(0.0, FX.sample_ground_y(Vector3.ZERO, Tuning.BLOCK_ROAD_Y), 0.0)
				_player.global_position = p0
				_t1_moto_cop = _police_director._spawn_unit(PoliceTiers.Tier.MOTO, p0 + Vector3(-13.5, 0.0, 0.0), true)
				if is_instance_valid(_t1_moto_cop):
					_t1_moto_cop.troop_behavior._begin_moto_rev(Vector3(1.0, 0.0, 0.0))
				_t1_stage = 1
				_t1_timer = 0.0

		1: # t1_moto_charge：摩托警轰油门/高速冲向玩家
			if is_instance_valid(_t1_moto_cop):
				var d_m: float = Vector2(_t1_moto_cop.global_position.x - _player.global_position.x, _t1_moto_cop.global_position.z - _player.global_position.z).length()
				if (_t1_moto_cop.troop_behavior.moto_phase == 2 and d_m <= 6.2) or _t1_timer >= 1.2:
					_t1_take_shot("t1_moto_charge", "t1_moto_charge.png")
					# 立即演翻车：人车分离
					_t1_moto_veh = _t1_moto_cop.troop_behavior.crash_moto_now(Vector3(-1.0, 0.0, 0.0))
					_t1_stage = 2
					_t1_timer = 0.0

		2: # t1b_moto_crash：人车分离摔晕 + 摩托留在原地
			if _t1_timer >= 0.45:
				_t1_take_shot("t1b_moto_crash", "t1b_moto_crash.png")
				# 玩家骑上留下的摩托
				if is_instance_valid(_t1_moto_veh) and _t1_moto_veh.is_drivable_car():
					_player.global_position = _t1_moto_veh.global_position + Vector3(0.0, 0.0, 1.1)
					var vctrl: PlayerVehicle = _player.get_vehicle_controller()
					vctrl.enter_car(_t1_moto_veh)
					vctrl.external_drive_active = true
					vctrl.external_throttle = 1.0
					vctrl.external_steer = 0.15
				_t1_stage = 3
				_t1_timer = 0.0

		3: # t1c_player_rides_moto：玩家骑警用摩托飞驰
			if _t1_timer >= 0.95:
				_t1_take_shot("t1c_player_rides_moto", "t1c_player_rides_moto.png")
				var vctrl_e: PlayerVehicle = _player.get_vehicle_controller()
				vctrl_e.external_drive_active = false
				vctrl_e.force_exit_on_run_end()
				_t1_clear_actors()
				var p2 := Vector3(-2.0, FX.sample_ground_y(Vector3(-2.0, 0.0, 0.0), Tuning.BLOCK_ROAD_Y), 0.0)
				_player.global_position = p2
				_t1_rb_ctrl = _police_director.spawn_roadblock_car(true, p2 + Vector3(6.8, 0.0, 0.0), Vector3(1.0, 0.0, 0.0))
				_t1_stage = 4
				_t1_timer = 0.0

		4: # t2_roadblock：拦路警车横停 + 2~3 名巡警躲车后开枪
			if is_instance_valid(_t1_rb_ctrl) and _t1_rb_ctrl.arrived and _t1_timer >= 1.55:
				_t1_take_shot("t2_roadblock", "t2_roadblock.png")
				# 顺便演示踹翻警车压倒车后警察
				_t1_rb_ctrl.trigger_flip(Vector3(1.0, 0.0, 0.0), 5.2)
				_t1_stage = 5
				_t1_timer = 0.0
			elif _t1_timer >= 3.2:
				_t1_take_shot("t2_roadblock", "t2_roadblock.png")
				_t1_stage = 5
				_t1_timer = 0.0

		5: # 等翻滚结束进入阶段 3：破门锤特警蓄力与冲锋
			if _t1_timer >= 0.85:
				_t1_clear_actors()
				var p3 := Vector3(0.0, FX.sample_ground_y(Vector3.ZERO, Tuning.BLOCK_ROAD_Y), 0.0)
				_player.global_position = p3
				_t1_ram_cop = _police_director._spawn_unit(PoliceTiers.Tier.RAM, p3 + Vector3(-7.2, 0.0, 0.0), true)
				if is_instance_valid(_t1_ram_cop):
					_t1_ram_cop.troop_behavior._ram_cd = 0.0
				_t1_dodged_ram = false
				_t1_stage = 6
				_t1_timer = 0.0

		6: # t3_ram_charge：破门锤举锤蓄力 + 地面直线预警 + AI 自动闪开
			if is_instance_valid(_t1_ram_cop):
				var rp: int = _t1_ram_cop.troop_behavior.ram_phase
				if rp == 1 and _t1_timer >= 0.45:
					_t1_take_shot("t3_ram_charge", "t3_ram_charge.png")
				if rp == 1 and not _t1_dodged_ram and _t1_timer >= 0.55:
					_t1_dodged_ram = true
					_player.external_move_dir = Vector3(0.0, 0.0, 1.0)
					_player.external_dash = true
				else:
					_player.external_dash = false
					_player.external_move_dir = Vector3.ZERO
				if _t1_timer >= 1.35:
					_t1_take_shot("t3_ram_charge", "t3_ram_charge.png")
					# 把破门锤特警带到东北角建筑外墙边演示卡墙晕 3s（飘“卡住了……”），AI 绕到背后
					_t1_ram_cop.global_position = Vector3(8.5, FX.sample_ground_y(Vector3(8.5, 0.0, -4.6), Tuning.BLOCK_ROAD_Y), -4.6)
					_t1_ram_cop._set_facing_dir(Vector3(0.0, 0.0, -1.0))
					_t1_ram_cop.troop_behavior._ram_dir = Vector3(0.0, 0.0, -1.0)
					_t1_ram_cop.troop_behavior._enter_ram_stuck()
					_player.global_position = _t1_ram_cop.global_position + Vector3(-2.4, 0.0, 2.2)
					_t1_stage = 7
					_t1_timer = 0.0

		7: # t3b_ram_stuck：破门锤特警卡墙晕 3s 飘“卡住了……”
			if _t1_timer >= 0.35:
				_t1_take_shot("t3b_ram_stuck", "t3b_ram_stuck.png")
				_t1_clear_actors()
				# 阶段 4：找一栋完好建筑把狙击手刷在楼顶，玩家站在其南侧偏西开阔街道
				var bl: Node = _world.call("get_building_lifecycle") as Node
				var chosen_id: String = ""
				var target_p4 := Vector3(0.0, Tuning.BLOCK_ROAD_Y, 0.0)
				if is_instance_valid(bl) and bl.has_method("get_building_ids"):
					for bid_v: Variant in (bl.call("get_building_ids") as Array):
						var bid: String = String(bid_v)
						if bool(bl.call("is_building_intact", bid)):
							var ent: Dictionary = bl.call("get_building_entry", bid) as Dictionary
							var wb: Rect2 = ent["world_bounds"] as Rect2
							chosen_id = bid
							target_p4 = Vector3(wb.position.x + wb.size.x * 0.5 - 3.5, Tuning.BLOCK_ROAD_Y, wb.end.y + 6.5)
							target_p4.y = FX.sample_ground_y(target_p4, Tuning.BLOCK_ROAD_Y)
							break
				_player.global_position = target_p4
				_t1_sniper = _police_director.spawn_sniper_on_roof(true, chosen_id)
				if is_instance_valid(_t1_sniper):
					_t1_sniper.troop_behavior._sniper_shot_cd = 0.0
				_t1_stage = 8
				_t1_timer = 0.0

		8: # t4_sniper_danger：狙击手楼顶超长红线 + 屏幕边缘红色大字“危”
			if is_instance_valid(_t1_sniper) and _t1_sniper.is_sniper_aiming() and _t1_timer >= 0.65:
				_t1_take_shot("t4_sniper_danger", "t4_sniper_danger.png")
				_t1_clear_actors()
				var p5 := Vector3(0.0, FX.sample_ground_y(Vector3.ZERO, Tuning.BLOCK_ROAD_Y), 0.0)
				_player.global_position = p5
				_t1_patient = _police_director._spawn_unit(PoliceTiers.Tier.PATROL, p5 + Vector3(3.2, 0.0, -0.5), true)
				if is_instance_valid(_t1_patient):
					_t1_patient.force_downed_roll = 0.0
					_t1_patient._apply_damage(_t1_patient.hp, Vector3.RIGHT)
				_t1_medic_squad = _police_director.spawn_medic_squad(true, p5 + Vector3(5.6, 0.0, -0.5))
				_t1_stage = 9
				_t1_timer = 0.0
			elif _t1_timer >= 2.6:
				_t1_take_shot("t4_sniper_danger", "t4_sniper_danger.png")
				_t1_stage = 9
				_t1_timer = 0.0

		9: # t5_medic_stretcher：两人抬红十字担架运送倒地伤员撤退
			var loaded: bool = is_instance_valid(_t1_medic_squad) and _t1_medic_squad.squad_state == MedicStretcher.SquadState.RETREATING
			if (loaded and _t1_timer >= 0.9) or _t1_timer >= 3.2:
				_t1_take_shot("t5_medic_stretcher", "t5_medic_stretcher.png")
				_t1_clear_actors()
				var p6 := Vector3(0.0, FX.sample_ground_y(Vector3.ZERO, Tuning.BLOCK_ROAD_Y), 0.0)
				_player.global_position = p6
				_t1_bombtech = _police_director._spawn_unit(PoliceTiers.Tier.BOMBTECH, p6 + Vector3(4.5, 0.0, 0.0), true)
				# 玩家朝拆弹专家附近扔一颗真实炸弹
				var bomb_layer: Node3D = FX.get_bombs_layer()
				if is_instance_valid(bomb_layer):
					_t1_bomb = preload("res://bombs/bomb.gd").new() as Bomb
					_t1_bomb.name = "Troops1DemoBomb1"
					bomb_layer.add_child(_t1_bomb)
					_t1_bomb.setup_throw(p6 + Vector3(0.6, 1.0, 0.0), p6 + Vector3(3.4, 0.0, 0.0), 3.0)
				_t1_stage = 10
				_t1_timer = 0.0

		10: # t6_bombtech_defuse：拆弹专家蹲下拆弹，头顶显示进度圈
			var defusing: bool = is_instance_valid(_t1_bombtech) and _t1_bombtech.troop_behavior.is_defusing_bomb()
			if (defusing and _t1_bombtech.troop_behavior.defuse_elapsed >= 0.75) or _t1_timer >= 3.2:
				_t1_take_shot("t6_bombtech_defuse", "t6_bombtech_defuse.png")
				_t1_stage = 11
				_t1_timer = 0.0

		11: # 等待拆弹成功飘“搞定 ✌”并让飘字散去，再放第二颗炸弹演示被打引爆“专业对口”
			var done_defuse: bool = is_instance_valid(_t1_bombtech) and _t1_bombtech.troop_behavior.bombtech_phase == 3
			if (done_defuse and _t1_timer >= 2.2) or _t1_timer >= 2.8:
				if is_instance_valid(_t1_bombtech):
					_t1_bombtech.troop_behavior.bombtech_phase = 0
					var bomb_layer2: Node3D = FX.get_bombs_layer()
					if is_instance_valid(bomb_layer2):
						_t1_bomb = preload("res://bombs/bomb.gd").new() as Bomb
						_t1_bomb.name = "Troops1DemoBomb2"
						bomb_layer2.add_child(_t1_bomb)
						_t1_bomb.setup_drop(_t1_bombtech.global_position + Vector3(-0.7, 0.2, 0.0), 4.0)
				_t1_hit_bt_done = false
				_t1_stage = 12
				_t1_timer = 0.0

		12: # t6b_bombtech_boom：拆弹中被玩家打一下，炸弹立刻引爆并飘“专业对口”
			if not _t1_hit_bt_done and is_instance_valid(_t1_bombtech) and _t1_bombtech.troop_behavior.is_defusing_bomb() and _t1_bombtech.troop_behavior.defuse_elapsed >= 0.25:
				_t1_hit_bt_done = true
				_t1_bombtech.take_player_hit(Vector3(1.0, 0.0, 0.0), _player.global_position, 1.0, 6.0, 0.2, 1)
				_t1_timer = 0.0
			elif _t1_hit_bt_done and _t1_timer >= 0.14:
				_t1_take_shot("t6b_bombtech_boom", "t6b_bombtech_boom.png")
				print("[Troops1] 演示完成 | 10 张截图全部生成完毕")
				_exiting = true
				get_tree().quit(0)
			elif _t1_timer >= 3.5:
				if is_instance_valid(_t1_bombtech) and not _t1_hit_bt_done:
					_t1_bombtech.take_player_hit(Vector3(1.0, 0.0, 0.0), _player.global_position, 1.0, 6.0, 0.2, 1)
				_t1_take_shot("t6b_bombtech_boom", "t6b_bombtech_boom.png")
				print("[Troops1] 演示完成(兜底) | 已截=%d/10" % _t1_shots.size())
				_exiting = true
				get_tree().quit(0)


# ==============================================================================
# 警察兵种第二批（6 种）自动演示与 11 张截图验收（--autoplay=troops2）
# ==============================================================================
var _t2_stage: int = 0
var _t2_timer: float = 0.0
var _t2_shots: Dictionary = {}
var _t2_plain: Police = null
var _t2_ticket: Police = null
var _t2_gas: Police = null
var _t2_cloud: TearGasCloud = null
var _t2_test_wall: StaticBody3D = null
var _t2_handler: Police = null
var _t2_drones: Array[SuicideDrone] = []
var _t2_drone_cop: Police = null
var _t2_water_truck: WaterCannonTruck = null
var _t2_fire_prop: Breakable = null
var _t2_action_done: bool = false


func _init_troops2_mode() -> void:
	_t2_stage = 0
	_t2_timer = 0.0
	_t2_shots.clear()
	_t2_action_done = false
	Investigation.wanted_level = 12
	Investigation.max_wanted_level = 12
	Investigation.progress_changed.emit(12, 0.0, false)
	RunState.add_cash(25000) # 给初始损失分，便于直观演示罚单扣款与双倍退款
	if is_instance_valid(_police_director):
		_police_director.set_process(false)
	if is_instance_valid(_player):
		_player.set_bomb_self_damage_mult(0.0)
		_player.global_position = Vector3(0.0, FX.sample_ground_y(Vector3.ZERO, Tuning.BLOCK_ROAD_Y), 0.0)
	print("[Troops2] 第二批警察兵种演示启动 | 通缉=Lv.%d | 截图目录=%s" % [Investigation.wanted_level, _shot_dir])


func _t2_clear_actors() -> void:
	if is_instance_valid(_player):
		_player.external_move_dir = Vector3.ZERO
		_player.external_attack = false
		_player.external_dash = false
		_player.clear_traffic_tickets()
		_player._tear_gas_timer = 0.0
		_player._tear_gas_vignette = 0.0
		_player._water_push_timer = 0.0
		_player._water_push_vel = Vector3.ZERO
		_player.heal(_player.max_hp)
	for grp: StringName in [&"police", &"suicide_drones", &"water_trucks", &"tear_gas_clouds", &"wet_floor_patches", &"molotov_pools", &"molotov_warnings"]:
		for n: Node in get_tree().get_nodes_in_group(grp).duplicate():
			if is_instance_valid(n):
				n.queue_free()
	if is_instance_valid(_t2_test_wall):
		_t2_test_wall.queue_free()
	if is_instance_valid(_t2_fire_prop):
		_t2_fire_prop.queue_free()
	_t2_plain = null
	_t2_ticket = null
	_t2_gas = null
	_t2_cloud = null
	_t2_test_wall = null
	_t2_handler = null
	_t2_drones.clear()
	_t2_drone_cop = null
	_t2_water_truck = null
	_t2_fire_prop = null
	_t2_action_done = false


func _t2_take_shot(key: String, filename: String) -> void:
	if _t2_shots.has(key):
		return
	_t2_shots[key] = true
	_save_screenshot(filename)
	print("[Troops2] 截图完成: %s (%d/11)" % [filename, _t2_shots.size()])


func _process_troops2_mode(_delta: float, real_dt: float, elapsed_real: float) -> void:
	if elapsed_real > 110.0:
		print("[Troops2] 超时安全退出 | 已截=%d/11" % _t2_shots.size())
		_exiting = true
		get_tree().quit(0)
		return
	if get_tree().paused:
		if is_instance_valid(_item_choice_ui) and _item_choice_ui.is_open():
			_item_choice_ui.choose_index(0)
		return
	if not is_instance_valid(_player) or not is_instance_valid(_police_director):
		return

	_player.heal(_player.max_hp)
	_t2_timer += real_dt

	match _t2_stage:
		0: # 预热 0.55s -> 演示 7：伪装便衣（先拍伪装态）
			if _t2_timer >= 0.55:
				_t2_clear_actors()
				var p0 := Vector3(0.0, FX.sample_ground_y(Vector3.ZERO, Tuning.BLOCK_ROAD_Y), 0.0)
				_player.global_position = p0
				_t2_plain = _police_director._spawn_unit(PoliceTiers.Tier.PLAIN, p0 + Vector3(4.2, 0.0, 0.0), true)
				if is_instance_valid(_t2_plain) and is_instance_valid(_t2_plain.troop_behavior):
					# 演示用自动售货机/垃圾桶辨识度更高
					_t2_plain.troop_behavior._init_plain_disguise(BreakableMaterials.Type.VENDING_MACHINE)
				_t2_stage = 1
				_t2_timer = 0.0

		1: # t7_plain_disguise：便衣伪装成自动售货机，玩家在 4.2m 外靠近
			if _t2_timer >= 0.55:
				_t2_take_shot("t7_plain_disguise", "t7_plain_disguise.png")
				# 玩家走近到 2.5m 内触发弹开偷袭
				_player.external_move_dir = Vector3(1.0, 0.0, 0.0)
				_t2_stage = 2
				_t2_timer = 0.0

		2: # t7b_plain_ambush：物件弹开、便衣跳出冲刺偷袭，头顶飘“惊不惊喜！”
			if is_instance_valid(_t2_plain) and not _t2_plain.troop_behavior.plain_disguised:
				_player.external_move_dir = Vector3.ZERO
				if not _t2_action_done:
					_t2_action_done = true
					_t2_timer = 0.0
				elif _t2_timer >= 0.14:
					_t2_take_shot("t7b_plain_ambush", "t7b_plain_ambush.png")
					_t2_clear_actors()
					# 进入演示 8：罚单员绕圈贴罚单
					var p1 := Vector3(0.0, FX.sample_ground_y(Vector3.ZERO, Tuning.BLOCK_ROAD_Y), 0.0)
					_player.global_position = p1
					if RunState.cash_on_hand < 25000:
						RunState.add_cash(25000)
					_t2_ticket = _police_director._spawn_unit(PoliceTiers.Tier.TICKET, p1 + Vector3(3.6, 0.0, -1.6), true)
					if is_instance_valid(_t2_ticket) and is_instance_valid(_t2_ticket.troop_behavior):
						_t2_ticket.troop_behavior._ticket_orbit_radius = 3.2
						# 先贴 1 张并走 1 秒扣款，让 HUD 左上罚单图标和已罚金额清晰显示
						_player.add_traffic_ticket(_t2_ticket.troop_behavior.ticket_issuer_id)
						_player.tick_traffic_tickets_step(2.05)
					_t2_stage = 3
					_t2_timer = 0.0
			elif _t2_timer >= 2.2:
				_player.external_move_dir = Vector3.ZERO
				if is_instance_valid(_t2_plain):
					_t2_plain.troop_behavior.reveal_plain_disguise(false)

		3: # t8_ticket_circle：罚单员骑小电驴绕圈贴近，HUD 显示罚单图标与已罚金额
			if _t2_timer >= 0.85 and not _t2_action_done:
				_t2_action_done = true
				_t2_take_shot("t8_ticket_circle", "t8_ticket_circle.png")
				_t2_timer = 0.0
			elif _t2_action_done and _t2_timer >= 0.85:
				# 等“贴罚单!”飘散后再打倒罚单员，确保“罚款退回 ×2！”清晰无重叠
				if is_instance_valid(_t2_ticket):
					_t2_ticket.global_position = _player.global_position + Vector3(3.0, 0.0, -0.4)
					_t2_ticket.force_downed_roll = 1.0
					_t2_ticket._apply_damage(_t2_ticket.hp + 10, Vector3.RIGHT)
				_t2_action_done = false
				_t2_stage = 4
				_t2_timer = 0.0

		4: # t8b_ticket_refund：打倒罚单员双倍退回罚款
			if _t2_timer >= 0.18:
				_t2_take_shot("t8b_ticket_refund", "t8b_ticket_refund.png")
				_t2_clear_actors()
				# 进入演示 9：催泪弹兵 + 墙后无毒雾
				var p2 := Vector3(-1.5, FX.sample_ground_y(Vector3(-1.5, 0.0, 0.0), Tuning.BLOCK_ROAD_Y), 0.0)
				_player.global_position = p2 + Vector3(-2.6, 0.0, 1.4)
				# 在十字路口清晰放一堵砖色隔墙（layer 1），西侧放毒雾，东侧（墙后）完全无雾
				_t2_test_wall = StaticBody3D.new()
				_t2_test_wall.name = "Troops2GasDemoWall"
				_t2_test_wall.collision_layer = 1
				_t2_test_wall.collision_mask = 0
				var w_col := CollisionShape3D.new()
				var w_box := BoxShape3D.new()
				w_box.size = Vector3(0.45, 2.4, 7.6)
				w_col.shape = w_box
				w_col.position = Vector3(0.0, 1.2, 0.0)
				_t2_test_wall.add_child(w_col)
				var w_mi := MeshInstance3D.new()
				var w_mesh := BoxMesh.new()
				w_mesh.size = Vector3(0.45, 2.4, 7.6)
				w_mi.mesh = w_mesh
				w_mi.position = Vector3(0.0, 1.2, 0.0)
				var w_mat := StandardMaterial3D.new()
				w_mat.albedo_color = Color(0.68, 0.36, 0.28)
				w_mat.roughness = 0.85
				ProcTextures.apply_outline(w_mat)
				w_mi.material_override = w_mat
				_t2_test_wall.add_child(w_mi)
				_world.add_child(_t2_test_wall)
				_t2_test_wall.global_position = Vector3(p2.x + 1.1, p2.y, p2.z)

				_t2_gas = _police_director._spawn_unit(PoliceTiers.Tier.GAS, p2 + Vector3(-5.8, 0.0, -2.0), true)
				_t2_stage = 5
				_t2_timer = 0.0

		5: # 等物理帧刷新墙体碰撞后再部署毒雾，随后让玩家进雾边缘触发轻微灰绿暗角并截图
			if not _t2_action_done and _t2_timer >= 0.20:
				_t2_action_done = true
				if is_instance_valid(_t2_gas):
					var p2_drop := Vector3(-1.5, FX.sample_ground_y(Vector3(-1.5, 0.0, 0.0), Tuning.BLOCK_ROAD_Y), 0.0)
					_t2_cloud = _t2_gas.troop_behavior.throw_tear_gas_at(p2_drop)
					if is_instance_valid(_t2_cloud):
						_t2_cloud.force_deploy_now()
				_player.global_position = Vector3(-3.3, FX.sample_ground_y(Vector3(-3.3, 0.0, 0.6), Tuning.BLOCK_ROAD_Y), 0.6)
				_t2_timer = 0.0
			elif _t2_action_done and _t2_timer >= 0.55:
				_t2_take_shot("t9_gas_cloud", "t9_gas_cloud.png")
				_t2_clear_actors()
				# 进入演示 10：训犬员带 2 只警犬吹哨
				var p3 := Vector3(0.0, FX.sample_ground_y(Vector3.ZERO, Tuning.BLOCK_ROAD_Y), 0.0)
				_player.global_position = p3
				_t2_handler = _police_director._spawn_unit(PoliceTiers.Tier.HANDLER, p3 + Vector3(4.5, 0.0, -0.6), true)
				if is_instance_valid(_t2_handler):
					_t2_handler.troop_behavior._handler_whistle_cd = 99.0
					_t2_handler.troop_behavior.trigger_handler_whistle()
				_t2_stage = 6
				_t2_timer = 0.0

		6: # t10_handler_whistle：训犬员头顶“♪ 哔——”，警犬红眼加速扑向玩家
			if _t2_timer >= 0.25:
				_t2_take_shot("t10_handler_whistle", "t10_handler_whistle.png")
				# 打倒训犬员，使 2 只警犬进入乱跑 5s 状态（头顶冒“？”）
				if is_instance_valid(_t2_handler):
					_t2_handler.force_downed_roll = 1.0
					_t2_handler._apply_damage(_t2_handler.hp + 10, Vector3.RIGHT)
				_t2_stage = 7
				_t2_timer = 0.0

		7: # t10b_dogs_confused：训犬员倒地，附近警犬四处乱跑头顶冒“？”
			if _t2_timer >= 0.42:
				_t2_take_shot("t10b_dogs_confused", "t10b_dogs_confused.png")
				_t2_clear_actors()
				# 进入演示 11：自爆无人机群飞来
				var p4 := Vector3(0.0, FX.sample_ground_y(Vector3.ZERO, Tuning.BLOCK_ROAD_Y), 0.0)
				_player.global_position = p4
				_t2_drones = _police_director.spawn_drone_swarm(true, p4 + Vector3(5.8, 0.0, -0.6), 6)
				_t2_stage = 8
				_t2_timer = 0.0

		8: # t11_drone_swarm：6 架无人机离地 2.5m 鱼群跟随飞来
			if _t2_timer >= 0.65:
				_t2_take_shot("t11_drone_swarm", "t11_drone_swarm.png")
				# 放一名警察在右方 4.4m 处，集中几架无人机在警察附近，玩家弹反其中一架引发撞警察 + 连锁爆炸
				var p4b: Vector3 = _player.global_position
				_t2_drone_cop = _police_director._spawn_unit(PoliceTiers.Tier.PATROL, p4b + Vector3(4.4, 0.0, 0.0), true)
				if _t2_drones.size() >= 4:
					if is_instance_valid(_t2_drones[0]):
						_t2_drones[0].global_position = Vector3(p4b.x + 1.8, p4b.y + 1.3, p4b.z)
					if is_instance_valid(_t2_drones[1]):
						_t2_drones[1].global_position = Vector3(p4b.x + 4.8, p4b.y + 1.8, p4b.z + 0.8)
					if is_instance_valid(_t2_drones[2]):
						_t2_drones[2].global_position = Vector3(p4b.x + 5.2, p4b.y + 1.8, p4b.z - 0.9)
					if is_instance_valid(_t2_drones[3]):
						_t2_drones[3].global_position = Vector3(p4b.x + 3.9, p4b.y + 1.9, p4b.z - 0.6)
					if is_instance_valid(_t2_drones[0]):
						_t2_drones[0].parry(Vector3(1.0, 0.0, 0.0), _player)
				_t2_action_done = false
				_t2_stage = 9
				_t2_timer = 0.0

		9: # t11b_drone_parry_chain：等到弹反无人机撞警察并连锁爆炸瞬间再拍，随后等飘字散尽切水枪车
			var boom_happened: bool = _t2_drones.is_empty() or not is_instance_valid(_t2_drones[0]) or _t2_drones[0].is_dead()
			if not _t2_action_done and (boom_happened or _t2_timer >= 0.85):
				_t2_action_done = true
				_t2_take_shot("t11b_drone_parry_chain", "t11b_drone_parry_chain.png")
				_t2_timer = 0.0
			elif _t2_action_done and _t2_timer >= 1.15:
				_t2_clear_actors()
				# 进入演示 12：高压水枪车全车入镜喷水柱 + 浇灭火 + 湿地贴花
				var p5 := Vector3(-2.4, FX.sample_ground_y(Vector3(-2.4, 0.0, 0.0), Tuning.BLOCK_ROAD_Y), 0.0)
				_player.global_position = p5
				_t2_water_truck = _police_director.spawn_water_cannon_truck(true, p5 + Vector3(7.0, 0.0, -0.4))
				# 在玩家与水枪车之间放一个着火木箱，展示水柱浇灭火焰
				_t2_fire_prop = preload("res://breakables/breakable.gd").new() as Breakable
				_t2_fire_prop.name = "Troops2WaterFireProp"
				_t2_fire_prop.position = p5 + Vector3(3.2, 0.5, -0.2)
				_t2_fire_prop.init_material(BreakableMaterials.Type.WOOD_CRATE)
				_world.add_child(_t2_fire_prop)
				_t2_fire_prop.ignite_fire(8.0, 1, 1.5, false)
				if is_instance_valid(_t2_water_truck):
					_t2_water_truck.start_spray()
				_t2_action_done = false
				_t2_stage = 10
				_t2_timer = 0.0

		10: # t12_water_cannon：高压水枪车旋转水炮喷出强力水柱推退玩家并灭火
			if _t2_timer >= 0.45:
				_t2_take_shot("t12_water_cannon", "t12_water_cannon.png")
				# 铺几块连贯的湿地贴花并让玩家在湿地上移动滑行，拍 t12b_wet_floor
				if is_instance_valid(_t2_water_truck):
					var p_wet: Vector3 = _player.global_position
					_t2_water_truck.spawn_wet_floor_patch(p_wet)
					_t2_water_truck.spawn_wet_floor_patch(p_wet + Vector3(2.2, 0.0, 0.8))
					_t2_water_truck.spawn_wet_floor_patch(p_wet + Vector3(-1.8, 0.0, -0.6))
					_t2_water_truck._spray_timer = 0.0
				_player.external_move_dir = Vector3(0.0, 0.0, 1.0)
				_t2_stage = 11
				_t2_timer = 0.0

		11: # t12b_wet_floor：地面蓝色反光湿地贴花，玩家踩在上面滑行
			if _t2_timer >= 0.45:
				_t2_take_shot("t12b_wet_floor", "t12b_wet_floor.png")
				print("[Troops2] 演示完成 | 11 张截图全部生成完毕")
				_exiting = true
				get_tree().quit(0)


# === --autoplay=shop67：暂停菜单三页 + 67 商店 + 健身角 + 耄耋抓老板抽卡验收 ===

func _capture_shop67_shot(filename: String) -> void:
	if DisplayServer.get_name() == "headless" or _shot_dir.is_empty():
		await get_tree().process_frame
		return
	await RenderingServer.frame_post_draw
	if not is_inside_tree():
		return
	_save_screenshot(filename)


func _shop67_run() -> void:
	_police_director.process_mode = Node.PROCESS_MODE_DISABLED
	Investigation.set_paused(true)
	_player.input_locked = true
	_player.set_meta("bossrun_invulnerable", true)

	await get_tree().process_frame
	await get_tree().process_frame

	var b: BuildState = RunState.build
	var pm: PauseMenu = _world.call("get_pause_menu") as PauseMenu if _world.has_method("get_pause_menu") else null
	if b == null or pm == null:
		push_error("[Shop67] 缺少 BuildState 或 PauseMenu")
		get_tree().quit(1)
		return

	# 准备测试构筑、现金与废纸堆旧卡（按校准后属性价格动态给足测试预算）
	var gym_budget: int = HeroStats.calc_level_cost(1) * 2 + HeroStats.calc_level_cost(2) * 2 + 10000
	RunState.add_cash(gym_budget)
	b.add_weapon("katana", 2)
	b.equip_skill("palm", 0)
	b.grant_dodge_node_directly("mobility_1")
	b.grant_guaranteed_card(ArcanaDefs.RARITY_EPIC)
	b.record_trash_card(ItemDefs.get_def("magnet"))
	b.record_trash_card(ItemDefs.get_def("spring_boots"))
	b.record_trash_card(ItemDefs.get_def("blast_dividend"))
	b.record_trash_card(ItemDefs.get_def("eye_for_eye"))

	# 触发通缉升 2 级补货（Lv.3）
	Investigation.wanted_level = 3
	b.shop67.on_wanted_level_up(b, 3)

	# 1. 打开暂停菜单 · 状态页
	pm.open_menu(PauseMenu.TAB_STATUS, true)
	await get_tree().process_frame
	await _capture_shop67_shot("shop67_01_status.png")
	print("[Shop67] tab=status paused=%s hp=%d/%d cards=%d trash=%d" % [
		str(get_tree().paused), _player.hp, _player.max_hp, b.get_all_acquired_card_options().size(), b.trash_cards.size()
	])

	# 2. 切到 67 商店页（含左侧健身角）
	pm.switch_tab(PauseMenu.TAB_SHOP)
	var sv: Shop67View = pm.get_shop_view()
	await get_tree().process_frame
	await _capture_shop67_shot("shop67_02_store.png")
	print("[Shop67] tab=shop67 new=%d used=%d quota=%d bubble=%s" % [
		b.shop67.stock_new.size(), b.shop67.stock_used.size(), b.shop67.purchases_left, sv.get_owner_bubble_text()
	])

	# 3. 健身角花钱练属性
	var r_str1: Dictionary = b.buy_hero_stat(HeroStats.STAT_STRENGTH)
	var r_str2: Dictionary = b.buy_hero_stat(HeroStats.STAT_STRENGTH)
	b.set_auto_train_stat(HeroStats.STAT_KEEN)
	sv.refresh_all()
	print("[Shop67] gym_buy str_ok=%s/%s str_lv=%d keen_lv=%d auto=%s" % [
		str(r_str1.get("ok", false)), str(r_str2.get("ok", false)),
		b.hero_stats.get_level(HeroStats.STAT_STRENGTH), b.hero_stats.get_level(HeroStats.STAT_KEEN),
		b.hero_stats.auto_train_stat
	])

	# 4. 买 1 张新卡 + 1 张皱卡
	var hp_before: int = _player.max_hp
	var r_new: Dictionary = sv.buy_new_card(0)
	var r_used: Dictionary = sv.buy_used_card(0)
	await get_tree().process_frame
	await _capture_shop67_shot("shop67_03_bought.png")
	print("[Shop67] buy_new=%s buy_used=%s hp_before=%d hp_after=%d quota=%d bubble=%s" % [
		str(r_new.get("ok", false)), str(r_used.get("ok", false)), hp_before, _player.max_hp,
		b.shop67.purchases_left, sv.get_owner_bubble_text()
	])

	# 5. 通缉再升 2 级补货（Lv.5），确保废纸堆 >= 3 张旧卡，强制触发耄耋抓老板抽卡
	b.record_trash_card(ItemDefs.get_def("siren_jammer"))
	b.record_trash_card(ItemDefs.get_def("ammo_pouch"))
	b.record_trash_card(ItemDefs.get_def("demolition_crew"))
	Investigation.wanted_level = 5
	b.shop67.on_wanted_level_up(b, 5)
	sv.refresh_all()
	b.shop67.forced_maodie_roll = 0.05
	var g_res: Dictionary = sv.start_gacha_ui()
	# 推进真实时间到耄耋扑上来抓老板阶段拍图（无界面直接短等后跳过）
	if DisplayServer.get_name() != "headless":
		await get_tree().create_timer(1.25, true, false, true).timeout
		await _capture_shop67_shot("shop67_04_maodie_scratch.png")
	sv.skip_gacha_animation()
	await get_tree().process_frame
	await _capture_shop67_shot("shop67_05_gacha_pack.png")
	var hp_before_pack: int = _player.max_hp
	var pick_res: Dictionary = sv.pick_gacha_option(0)
	print("[Shop67] gacha ok=%s maodie=%s pick_ok=%s hp_unchanged=%s bubble=%s" % [
		str(g_res.get("ok", false)), str(g_res.get("maodie_triggered", false)),
		str(pick_res.get("ok", false)), str(_player.max_hp == hp_before_pack), sv.get_owner_bubble_text()
	])

	# 6. 切到设置页
	pm.switch_tab(PauseMenu.TAB_SETTINGS)
	await get_tree().process_frame
	await _capture_shop67_shot("shop67_06_settings.png")
	print("[Shop67] tab=settings master=%.2f music=%.2f sfx=%.2f fullscreen=%s" % [
		GameSettings.master_volume, GameSettings.music_volume, GameSettings.sfx_volume, str(GameSettings.fullscreen)
	])

	# 7. 关闭暂停菜单确认恢复
	pm.close_menu()
	await get_tree().process_frame
	print("[Shop67] 67商店验收完成 | paused=%s" % str(get_tree().paused))
	get_tree().quit(0)
