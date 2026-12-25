class_name PoliceDirector
extends Node

# 开放大地图警方动态调度器（M4-1 + 平衡 3）：
# - 根据无限通缉等级动态控制场上警察上限（min(30, 6+floor((lv-1)*1.5))）与二次血量/线性伤害倍率
# - 兵种按通缉等级逐步解锁：Lv.1 保安 -> Lv.2 巡警 -> Lv.3 警犬/记者/采访车 -> Lv.5 特警 -> Lv.6 防暴队
# - Boss 周期登场：Lv.7 起装甲车、Lv.11 起直升机（重复登场血量 ×1.25^(n-1)）
# - 所有增援在玩家 28~40m 视野外马路刷出（警车开进停靠下车），远处警察与警车自动回收保帧率

signal police_spawned(police: Police, tier: int)
signal police_killed(police: Police, tier: int, world_pos: Vector3)
signal first_police_entered_house(police: Police)
signal police_count_changed(active_count: int)
signal police_car_arrived(car: Breakable, side: String)
signal swat_aim_started(police: Police)
signal riot_shield_blocked(police: Police, attacker_pos: Vector3)
signal riot_shield_countered(police: Police, attacker_pos: Vector3, damage: int)
signal patrol_net_aim_started(police: Police)
signal patrol_net_fired(police: Police, projectile: Node3D)
signal swat_molotov_thrown(police: Police, target_pos: Vector3)
signal dog_pounce_telegraphed(police: Police, landing_pos: Vector3)
signal dog_pounce_hit(police: Police)
signal dog_transformed_muscle(police: Police)
signal reporter_spawned(reporter: Node3D)
signal reporter_knocked_out(reporter: Node3D, world_pos: Vector3)
signal news_van_spawned(van: Breakable)
signal news_van_destroyed(van: Breakable, world_pos: Vector3)
signal police_windup_started(police: Police)
signal police_super_armor_entered(police: Police, tier: int)
signal boss_warning(kind: String)
signal tank_spawned(tank: ArmoredTank)
signal tank_breached_wall(tank: ArmoredTank, pos: Vector3)
signal tank_shell_warning(tank: ArmoredTank, target_pos: Vector3)
signal tank_destroyed(tank: ArmoredTank, pos: Vector3)
signal heli_spawned(heli: PoliceHelicopter)
signal heli_searchlight_spotted(heli: PoliceHelicopter, player_pos: Vector3)
signal heli_damaged(heli: PoliceHelicopter, amount: int, source: String)
signal heli_crashed(heli: PoliceHelicopter, crash_pos: Vector3)
signal mech_drop_started(dropship: MechDropship, mech: PoliceMech, drop_pos: Vector3)
signal mech_spawned(mech: PoliceMech)
signal mech_defeated(mech: PoliceMech, pos: Vector3)

const PoliceScript = preload("res://police/police.gd")
const BreakableScript = preload("res://breakables/breakable.gd")
const ArmoredTankScript = preload("res://police/armored_tank.gd")
const HelicopterScript = preload("res://police/helicopter.gd")
const PoliceMechScript = preload("res://police/police_mech.gd")
const MechDropshipScript = preload("res://police/mech_dropship.gd")
const NewsReporterScript = preload("res://police/news_reporter.gd")
const RoadblockCarScript = preload("res://police/units/roadblock_car.gd")
const MedicStretcherScript = preload("res://police/units/medic_stretcher.gd")
const SuicideDroneScript = preload("res://police/units/drone_swarm.gd")
const WaterCannonTruckScript = preload("res://police/units/water_cannon_truck.gd")

var _police_layer: Node3D = null
var _breakables_layer: Node3D = null
var _player: Node3D = null
var _world: Node = null
var _city_bounds: Rect2 = Rect2(-103.0, -73.0, 206.0, 146.0)
var _patrol_points: Array[Vector3] = []
var _road_spawn_spots: Array[Dictionary] = []
var _active_cars: Array[Breakable] = []

var _active_police: Array[Police] = []
var _building_guards: Array[Police] = [] # M4-2 重建建筑专属守卫（独立于通缉池，不占上限，死后不补）
var _active_reporters: Array[NewsReporter] = []
var _active_news_van: Breakable = null
var _news_director: Node = null
var _active_tank: ArmoredTank = null
var _active_heli: PoliceHelicopter = null
var _active_mech: PoliceMech = null
var _active_mech_dropship: MechDropship = null
var _tank_spawn_count: int = 0
var _heli_spawn_count: int = 0
var _boss_wait := -1.0
var _boss_clock_usec := 0
var _boss_index := 0
var _debuts: Dictionary = {}
var _seen: Dictionary = {}
var _gap := 0.0
var _next_whimsical := false
var _whim_index := 0
var _announced := ""
var _lead := 0.0
var _first_drop := false
var _mech_count := 0
var _mech_spawned_once: bool = false

var _first_wave_sent: bool = false
var _first_wave_timer: float = 3.0
var _reinforce_timer: float = 0.0
var _pending_reinforce_spot: Dictionary = {}
var _pending_reinforce_warned: bool = false
var _media_spawn_timer: float = 5.0
var _media_boost_timer: float = 0.0
var _cull_timer: float = 0.0
var _spawn_seq: int = 0
var _car_seq: int = 0
var _reporter_seq: int = 0
var _van_seq: int = 0
var _drone_swarm_seq: int = 0
var _water_truck_seq: int = 0
var _caught_active: bool = false

var reporter_filming_seconds: float = 0.0
var news_van_boost_seconds: float = 0.0


func setup(
	p_police_layer: Node3D,
	p_player: Node3D,
	p_city_data: Dictionary,
	p_breakables_layer: Node3D = null,
	p_extra_patrol_points: Array = [],
	p_world: Node = null
) -> void:
	_police_layer = p_police_layer
	_breakables_layer = p_breakables_layer
	_player = p_player
	_world = p_world
	_city_bounds = p_city_data.get(
		"bounds",
		Rect2(
			-Tuning.CITY_HALF_WIDTH + 2.0,
			-Tuning.CITY_HALF_DEPTH + 2.0,
			(Tuning.CITY_HALF_WIDTH - 2.0) * 2.0,
			(Tuning.CITY_HALF_DEPTH - 2.0) * 2.0
		)
	)

	_patrol_points.clear()
	for pt_var: Variant in p_extra_patrol_points:
		if pt_var is Vector3:
			_patrol_points.append(pt_var as Vector3)
	var patrol_raw: Array = p_city_data.get("outdoor_patrol_points", [])
	for pt_var: Variant in patrol_raw:
		if pt_var is Vector3:
			_patrol_points.append(pt_var as Vector3)
	if _patrol_points.is_empty():
		_patrol_points.append(Vector3(0.0, Tuning.BLOCK_ROAD_Y, 0.0))

	_road_spawn_spots.clear()
	_active_cars.clear()
	var spots_raw: Array = p_city_data.get("road_spawn_spots", [])
	for spot_var: Variant in spots_raw:
		if spot_var is Dictionary:
			_road_spawn_spots.append(spot_var as Dictionary)
	# 兼容旧 police_entries 格式
	if _road_spawn_spots.is_empty():
		var entries_raw: Array = p_city_data.get("police_entries", [])
		for entry_var: Variant in entries_raw:
			if entry_var is Dictionary:
				_road_spawn_spots.append(entry_var as Dictionary)

	_first_wave_sent = false
	_first_wave_timer = Tuning.POLICE_FIRST_WAVE_DELAY
	_reinforce_timer = Tuning.POLICE_REINFORCE_CHECK_INTERVAL
	_pending_reinforce_spot = {}
	_pending_reinforce_warned = false
	_media_spawn_timer = 5.0
	_media_boost_timer = 0.0
	_active_reporters.clear()
	_active_news_van = null
	reporter_filming_seconds = 0.0
	news_van_boost_seconds = 0.0
	_tank_spawn_count = 0
	_heli_spawn_count = 0
	_active_mech = null
	_active_mech_dropship = null
	_boss_wait = -1.0
	_boss_clock_usec = 0
	_announced = ""
	_gap = 0.0
	_debuts.clear()
	_seen.clear()
	_next_whimsical = false
	_whim_index = 0
	_boss_index = 0
	_first_drop = false
	_mech_count = 0
	_mech_spawned_once = false
	_caught_active = false


func set_news_director(nd: Node) -> void:
	_news_director = nd


func _ready() -> void:
	if not Investigation.wanted_level_up.is_connected(_on_wanted_level_up):
		Investigation.wanted_level_up.connect(_on_wanted_level_up)


func _exit_tree() -> void:
	if Investigation.wanted_level_up.is_connected(_on_wanted_level_up):
		Investigation.wanted_level_up.disconnect(_on_wanted_level_up)


func get_active_police_count() -> int:
	_prune_list()
	return _active_police.size()


func get_active_guard_count() -> int:
	_prune_guards()
	return _building_guards.size()


func spawn_building_guards(b_rec: Dictionary, reinforce_level: int) -> int:
	if _caught_active or RunState.run_ended or not is_instance_valid(_police_layer):
		return 0
	var lv: int = clampi(reinforce_level, 1, Tuning.REBUILD_MAX_REINFORCE_LEVEL)
	var b_id: String = String(b_rec.get("id", "building"))
	var wb: Rect2 = b_rec["world_bounds"] as Rect2
	var w_off: Vector3 = b_rec.get("world_offset", Vector3.ZERO) as Vector3
	var center := Vector3(wb.position.x + wb.size.x * 0.5, w_off.y, wb.position.y + wb.size.y * 0.5)
	var leash_r: float = maxf(wb.size.x, wb.size.y) * 0.5 + Tuning.REBUILD_GUARD_LEASH_RADIUS

	# Lv.1: 2 保安；Lv.2: +2 特警；Lv.3: +2 防暴队
	var tiers: Array[int] = [PoliceTiers.Tier.GUARD, PoliceTiers.Tier.GUARD]
	if lv >= 2:
		tiers.append(PoliceTiers.Tier.SWAT)
		tiers.append(PoliceTiers.Tier.SWAT)
	if lv >= 3:
		tiers.append(PoliceTiers.Tier.RIOT)
		tiers.append(PoliceTiers.Tier.RIOT)

	var posts: Array[Vector3] = [
		Vector3(center.x - 1.4, w_off.y, wb.end.y + 1.25),
		Vector3(center.x + 1.4, w_off.y, wb.end.y + 1.25),
	]
	var room_centers: Array = b_rec.get("room_centers", [])
	for rc_v: Variant in room_centers:
		if rc_v is Vector3:
			posts.append(rc_v as Vector3)
	if posts.size() < tiers.size():
		posts.append(center + Vector3(-1.8, 0.0, 0.0))
		posts.append(center + Vector3(1.8, 0.0, 0.0))
		posts.append(Vector3(center.x, w_off.y, wb.position.y - 1.1))

	var spawned: int = 0
	for i: int in range(tiers.size()):
		var t: int = tiers[i]
		var post_pos: Vector3 = posts[i % posts.size()]
		_spawn_seq += 1
		var unit: Police = PoliceScript.new()
		var spec: Dictionary = PoliceTiers.get_spec(t)
		unit.name = "BuildingGuard_%s_%s_%d" % [b_id, String(spec["name"]), _spawn_seq]
		unit.position = post_pos
		unit.setup(
			t,
			_player,
			[post_pos, center],
			Investigation.get_police_hp_mult(),
			Investigation.get_police_damage_mult()
		)
		unit.configure_as_building_guard(b_id, center, post_pos, leash_r)
		unit.roll_elite(Investigation.wanted_level)
		unit.killed.connect(_on_building_guard_killed)
		unit.windup_started.connect(_on_unit_windup_started)
		unit.super_armor_entered.connect(_on_unit_super_armor_entered)
		_connect_unit_ability_signals(unit, t)
		_police_layer.add_child(unit)
		_building_guards.append(unit)
		spawned += 1
	return spawned


func _on_building_guard_killed(police: Police, tier: int, world_pos: Vector3) -> void:
	var idx: int = _building_guards.find(police)
	if idx != -1:
		_building_guards.remove_at(idx)
	police_killed.emit(police, tier, world_pos)


func _prune_guards() -> void:
	for i: int in range(_building_guards.size() - 1, -1, -1):
		if not is_instance_valid(_building_guards[i]) or _building_guards[i].is_dead():
			_building_guards.remove_at(i)


func get_active_police() -> Array[Police]:
	_prune_list()
	return _active_police


func get_active_tank() -> ArmoredTank:
	if is_instance_valid(_active_tank) and not _active_tank.is_destroyed():
		return _active_tank
	return null


func get_active_helicopter() -> PoliceHelicopter:
	if is_instance_valid(_active_heli) and not _active_heli.is_destroyed():
		return _active_heli
	return null


func get_active_mech() -> PoliceMech:
	if is_instance_valid(_active_mech) and not _active_mech.is_defeated():
		return _active_mech
	return null


func get_active_mech_dropship() -> MechDropship:
	if is_instance_valid(_active_mech_dropship):
		return _active_mech_dropship
	return null


func get_active_news_van() -> Breakable:
	if is_instance_valid(_active_news_van) and not _active_news_van.is_broken():
		return _active_news_van
	return null


func get_active_reporters() -> Array[NewsReporter]:
	_prune_reporters()
	return _active_reporters


func get_tier_counts() -> Dictionary:
	_prune_list()
	_prune_reporters()
	var counts: Dictionary = {
		"guard": 0,
		"patrol": 0,
		"dog": 0,
		"muscle_dog": 0,
		"swat": 0,
		"riot": 0,
		"moto": 0,
		"ram": 0,
		"sniper": 0,
		"medic": 0,
		"bombtech": 0,
		"plain": 0,
		"ticket": 0,
		"gas": 0,
		"handler": 0,
		"drone_swarms": get_active_drone_swarm_count(),
		"drones": get_active_drone_count(),
		"water_truck": get_active_water_truck_count(),
		"roadblock": get_active_roadblock_count(),
		"reporter": _active_reporters.size(),
		"van": 1 if get_active_news_van() != null else 0,
		"mech": 1 if get_active_mech() != null else 0,
	}
	for p: Police in _active_police:
		match p.tier:
			PoliceTiers.Tier.GUARD:
				counts["guard"] = int(counts["guard"]) + 1
			PoliceTiers.Tier.PATROL:
				counts["patrol"] = int(counts["patrol"]) + 1
			PoliceTiers.Tier.DOG:
				if p.is_muscle_dog():
					counts["muscle_dog"] = int(counts["muscle_dog"]) + 1
				else:
					counts["dog"] = int(counts["dog"]) + 1
			PoliceTiers.Tier.SWAT:
				counts["swat"] = int(counts["swat"]) + 1
			PoliceTiers.Tier.RIOT:
				counts["riot"] = int(counts["riot"]) + 1
			PoliceTiers.Tier.MOTO:
				counts["moto"] = int(counts["moto"]) + 1
			PoliceTiers.Tier.RAM:
				counts["ram"] = int(counts["ram"]) + 1
			PoliceTiers.Tier.SNIPER:
				counts["sniper"] = int(counts["sniper"]) + 1
			PoliceTiers.Tier.MEDIC:
				counts["medic"] = int(counts["medic"]) + 1
			PoliceTiers.Tier.BOMBTECH:
				counts["bombtech"] = int(counts["bombtech"]) + 1
			PoliceTiers.Tier.PLAIN:
				counts["plain"] = int(counts["plain"]) + 1
			PoliceTiers.Tier.TICKET:
				counts["ticket"] = int(counts["ticket"]) + 1
			PoliceTiers.Tier.GAS:
				counts["gas"] = int(counts["gas"]) + 1
			PoliceTiers.Tier.HANDLER:
				counts["handler"] = int(counts["handler"]) + 1
	return counts


func get_force_summary_text() -> String:
	var c: Dictionary = get_tier_counts()
	var parts: PackedStringArray = PackedStringArray()
	if int(c["guard"]) > 0:
		parts.append("保安×%d" % int(c["guard"]))
	if int(c["patrol"]) > 0:
		parts.append("巡警×%d" % int(c["patrol"]))
	if int(c["dog"]) > 0:
		parts.append("警犬×%d" % int(c["dog"]))
	if int(c["muscle_dog"]) > 0:
		parts.append("肌肉狗×%d" % int(c["muscle_dog"]))
	if int(c["swat"]) > 0:
		parts.append("特警×%d" % int(c["swat"]))
	if int(c["riot"]) > 0:
		parts.append("防暴×%d" % int(c["riot"]))
	if int(c["moto"]) > 0:
		parts.append("摩托×%d" % int(c["moto"]))
	if int(c["ram"]) > 0:
		parts.append("破门锤×%d" % int(c["ram"]))
	if int(c["sniper"]) > 0:
		parts.append("狙击×%d" % int(c["sniper"]))
	if int(c["medic"]) > 0:
		parts.append("医疗×%d" % int(c["medic"]))
	if int(c["bombtech"]) > 0:
		parts.append("拆弹×%d" % int(c["bombtech"]))
	if int(c["plain"]) > 0:
		parts.append("便衣×%d" % int(c["plain"]))
	if int(c["ticket"]) > 0:
		parts.append("罚单×%d" % int(c["ticket"]))
	if int(c["gas"]) > 0:
		parts.append("催泪×%d" % int(c["gas"]))
	if int(c["handler"]) > 0:
		parts.append("训犬×%d" % int(c["handler"]))
	if int(c["drones"]) > 0:
		parts.append("无人机×%d" % int(c["drones"]))
	if int(c["water_truck"]) > 0:
		parts.append("水枪车×%d" % int(c["water_truck"]))
	if int(c["roadblock"]) > 0:
		parts.append("拦路车×%d" % int(c["roadblock"]))
	if int(c["reporter"]) > 0:
		parts.append("记者×%d" % int(c["reporter"]))
	if int(c["van"]) > 0:
		parts.append("采访车")
	if get_active_tank() != null:
		parts.append("装甲车")
	if get_active_helicopter() != null:
		parts.append("直升机")
	if get_active_mech() != null:
		parts.append("警用机甲")
	if parts.is_empty():
		return "无"
	return " ".join(parts)


func trigger_caught_pile_on(player_pos: Vector3) -> void:
	_caught_active = true
	_prune_list()

	var sorted: Array[Police] = _active_police.duplicate()
	sorted.sort_custom(func(a: Police, b: Police) -> bool:
		return a.global_position.distance_squared_to(player_pos) < b.global_position.distance_squared_to(player_pos)
	)

	var pile_idx: int = 0
	for p: Police in sorted:
		if p.is_dead():
			continue
		var d: float = p.global_position.distance_to(player_pos)
		if d <= 16.0 or pile_idx < 4:
			p.enter_caught_pile(player_pos, pile_idx)
			pile_idx += 1


func _on_wanted_level_up(new_level: int) -> void:
	if _caught_active or RunState.run_ended or duel != 0:
		return

	# 新兵种解锁立刻派出一支对应小队，玩家体感鲜明
	if new_level == Tuning.WANTED_UNLOCK_PATROL:
		_dispatch_road_squad([PoliceTiers.Tier.PATROL, PoliceTiers.Tier.PATROL])
		if is_instance_valid(_player):
			FX.spawn_popup(_player.global_position + Vector3(0.0, 2.3, 0.0), "通缉 Lv.%d! 巡警出动!" % new_level, true, Palette.WANTED_STAR_GOLD)
	elif new_level == Tuning.WANTED_UNLOCK_DOG:
		SFX.play("dog_bark")
		_dispatch_road_squad([PoliceTiers.Tier.DOG, PoliceTiers.Tier.DOG])
		_spawn_reporter()
		if is_instance_valid(_player):
			FX.spawn_popup(_player.global_position + Vector3(0.0, 2.3, 0.0), "通缉 Lv.%d! 警犬与跟拍记者出动!" % new_level, true, Palette.WANTED_STAR_GOLD)
	elif new_level == Tuning.WANTED_UNLOCK_SWAT:
		_dispatch_road_squad([PoliceTiers.Tier.SWAT, PoliceTiers.Tier.SWAT])
		if is_instance_valid(_player):
			FX.spawn_popup(_player.global_position + Vector3(0.0, 2.3, 0.0), "通缉 Lv.%d! 持枪特警出动!" % new_level, true, Palette.POLICE_ALERT_RED)
	elif new_level == Tuning.WANTED_UNLOCK_RIOT:
		_dispatch_road_squad([PoliceTiers.Tier.RIOT, PoliceTiers.Tier.RIOT, PoliceTiers.Tier.RIOT])
		if is_instance_valid(_player):
			FX.spawn_popup(_player.global_position + Vector3(0.0, 2.3, 0.0), "通缉 Lv.%d! 防暴队出动!" % new_level, true, Palette.POLICE_ALERT_RED)
	else:
		# 其他升级也立即补派一小波，拉高节奏感
		var cap: int = Investigation.get_police_cap()
		var missing: int = cap - get_active_police_count()
		if missing > 0:
			var burst: Array[int] = _pick_squad_tiers(mini(missing, 2), new_level)
			_dispatch_road_squad(burst)

	if new_level >= Tuning.WANTED_BOSS_TANK_LEVEL and _boss_wait < 0.0:
		_reset_event_clock()
	if new_level >= Tuning.WANTED_BOSS_MECH_LEVEL and not _mech_spawned_once and not _first_drop:
		_first_drop = true
		_boss_wait = Tuning.BOSS_WARNING_SEC


func _reset_event_clock() -> void:
	_boss_wait = Tuning.BOSS_EVENT_SEC + randf_range(-Tuning.BOSS_JITTER_SEC, Tuning.BOSS_JITTER_SEC)


static func rotation_kind(index: int, mech_ready: bool) -> String:
	var size := Tuning.BOSS_ROTATION.size() if mech_ready else Tuning.BOSS_ROTATION.size() - 1
	return Tuning.BOSS_ROTATION[index % size]


func queue_debut(kind: String, guaranteed: bool, data: Dictionary = {}) -> void:
	if _seen.has(kind) or _debuts.has(kind):
		return
	var request := data.duplicate()
	request["guaranteed"] = guaranteed
	_debuts[kind] = request


func queue_guarantees(lv: int) -> void:
	if lv >= Tuning.BOSS_MAODIE_GUARANTEE_LV:
		queue_debut("耄耋", true)
	if lv >= Tuning.BOSS_TEXTBOOK_GUARANTEE_LV:
		queue_debut("课本", true)
	if lv >= Tuning.BOSS_NAILONG_GUARANTEE_LV:
		queue_debut("奶龙", true)
	for kind: String in ExtraBosses.scheduled():
		if lv >= int(ExtraBosses.get_def(kind)["guarantee_lv"]):
			queue_debut(kind, true)


static func whimsical_kinds() -> Array:
	return Tuning.BOSS_WHIMSICAL_ROTATION + ExtraBosses.scheduled()


func mark_debut(kind: String, boss: Node) -> void:
	boss.set_meta("guaranteed", _debuts.get(kind, {}).get("guaranteed", false))
	boss.set_meta("boss_multiplier", StageRun.boss_mult if StageRun.active else Tuning.BOSS_WHIMSICAL_REPEAT_MULT if _seen.has(kind) else 1.0)
	_debuts.erase(kind)
	_seen[kind] = true
	_next_whimsical = false


func _next_event() -> String:
	if not _debuts.is_empty():
		return _debuts.keys()[0]
	if _next_whimsical:
		var kinds: Array = whimsical_kinds()
		return kinds[_whim_index % kinds.size()]
	return "机甲" if _first_drop else rotation_kind(_boss_index, _mech_spawned_once)


func _advance_rotation(kind: String) -> void:
	if kind in whimsical_kinds():
		if not _debuts.has(kind):
			_whim_index += 1
		_next_whimsical = false
	else:
		_next_whimsical = _seen.size() >= whimsical_kinds().size()
		if kind != "机甲" or not _first_drop:
			_boss_index += 1
		if kind == "机甲":
			_first_drop = false


## 画中世界的 Boss 单挑：0 正常 1 一个警察都不来 2 只来几个（奶龙要用）
var duel: int = 0


func set_duel(mode: int) -> void:
	duel = mode
	if mode == 0:
		_reinforce_timer = 2.0
		return
	if mode == 2:
		_reinforce_timer = 1.0
	_pending_reinforce_spot = {}
	_pending_reinforce_warned = false
	var gone: Array[Node] = []
	for grp: StringName in [&"police", &"reporters", &"suicide_drones", &"medic_squads", &"roadblock_cars", &"water_trucks", &"tanks", &"helicopters", &"police_mechs", &"molotov_warnings", &"molotov_pools", &"tear_gas_clouds", &"projectiles", &"muscle_dogs"]:
		for n: Node in get_tree().get_nodes_in_group(grp):
			if not gone.has(n) and not n.is_in_group(&"maodie_boss"):
				gone.append(n)
	for n: Node in gone:
		if not is_instance_valid(n) or n.is_queued_for_deletion():
			continue
		if n is Node3D and (n as Node3D).is_inside_tree() and n.is_in_group(&"police"):
			FX.spawn_dust((n as Node3D).global_position + Vector3.UP * 0.6, Vector3.UP, 5, Palette.RUBBLE_DUST, Vector3(0.4, 0.5, 0.4))
		n.queue_free()
	_active_police.clear()
	_building_guards.clear()
	_active_reporters.clear()
	_active_tank = null
	_active_heli = null
	_active_mech = null
	_active_mech_dropship = null
	for car: Breakable in _active_cars:
		if is_instance_valid(car):
			car.queue_free()
	_active_cars.clear()
	police_count_changed.emit(0)


func _tick_boss(delta: float) -> void:
	if StageRun.active:
		return # 画中世界的 Boss 由 StageFlow 安排
	if _boss_wait >= 0.0:
		_boss_wait = maxf(0.0, _boss_wait - delta)
	if get_active_tank() or get_active_helicopter() or get_active_mech() or (is_instance_valid(_world) and _world.has_active_whimsical_boss()):
		_gap = Tuning.BOSS_QUEUE_GAP_SEC
		return
	_gap = maxf(0.0, _gap - delta)
	if _announced.is_empty():
		if _gap > Tuning.BOSS_WARNING_SEC:
			return
		if _debuts.is_empty() and (_boss_wait < 0.0 or _boss_wait > Tuning.BOSS_WARNING_SEC):
			return
		_announced = _next_event()
		_lead = Tuning.BOSS_WARNING_SEC
		boss_warning.emit(_announced)
		return
	_lead -= delta
	if _lead > 0.0 or _gap > 0.0:
		return
	var kind := _announced
	_announced = ""
	var debut := _debuts.has(kind)
	_advance_rotation(kind)
	if kind in whimsical_kinds():
		_world.dispatch_whimsical(kind, _debuts.get(kind, {}))
	if kind in ["装甲车", "双打"]:
		_spawn_tank()
	if kind in ["直升机", "双打"]:
		_spawn_helicopter()
	if kind == "机甲":
		_spawn_mech(true)
	if not debut:
		_reset_event_clock()


## 画中世界后半段的压轴：装甲车 / 直升机 / 机甲 / 双打；第一幅画是一队防暴警察
func stage_heavy(kind: String) -> void:
	boss_warning.emit(kind)
	await get_tree().create_timer(2.2, false).timeout
	if duel != 0 or RunState.run_ended:
		return
	match kind:
		"防暴队":
			var before: Array = _active_police.duplicate()
			_dispatch_road_squad([PoliceTiers.Tier.RIOT, PoliceTiers.Tier.RIOT, PoliceTiers.Tier.SWAT, PoliceTiers.Tier.PATROL, PoliceTiers.Tier.PATROL], {})
			_stage_squad = _active_police.filter(func(c: Police) -> bool: return not before.has(c))
		"装甲车": _spawn_tank()
		"直升机": _spawn_helicopter()
		"机甲": _spawn_mech(true)
		"双打":
			_spawn_tank()
			_spawn_helicopter()


var _stage_squad: Array = []
func stage_heavy_alive() -> bool:
	_stage_squad = _stage_squad.filter(func(c: Variant) -> bool: return is_instance_valid(c) and not (c as Police).is_dead())
	return not _stage_squad.is_empty() or get_active_tank() != null or get_active_helicopter() != null or get_active_mech() != null


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_UNPAUSED:
		_boss_clock_usec = 0


func _process(delta: float) -> void:
	var now := Time.get_ticks_usec()
	var elapsed := (now - _boss_clock_usec) / 1000000.0 if _boss_clock_usec else 0.0
	_boss_clock_usec = now
	if _caught_active or RunState.run_ended or not RunState.run_active:
		return

	_prune_list()
	if duel == 1:
		return

	# 首批保安 3 秒后从附近视野外马路进场
	if not _first_wave_sent:
		if not _pending_reinforce_warned and _first_wave_timer <= Tuning.MEME_ROCKET_WARN_LEAD_SEC:
			_prepare_reinforce_warning(_first_wave_timer)
		_first_wave_timer -= delta
		if _first_wave_timer <= 0.0:
			_first_wave_sent = true
			var spot_first: Dictionary = _pending_reinforce_spot
			_pending_reinforce_spot = {}
			_pending_reinforce_warned = false
			_dispatch_road_squad(_pick_squad_tiers(3 + StageRun.index / 2, Investigation.wanted_level + 1) if StageRun.active and StageRun.index > 0 else [PoliceTiers.Tier.GUARD, PoliceTiers.Tier.GUARD, PoliceTiers.Tier.GUARD] as Array[int], spot_first)
			_reinforce_timer = Tuning.POLICE_REINFORCE_CHECK_INTERVAL

	# 远距离警察与警车清理（防止跑到地图另一头后旧警察占着名额或拖累帧率）
	_cull_timer -= delta
	if _cull_timer <= 0.0:
		_cull_timer = 1.2
		_cull_distant_units_and_cars()

	# 平衡 3：记者与新闻采访车动态调度（Lv.3+）及通缉增速倍率汇总
	_update_media_system(delta)

	# 只让轮换按未暂停的真实时间走，连续命中停顿不再拖延出场。
	_tick_boss(elapsed)

	# 持续补员巡检：维持场上活警察数接近当前通缉等级上限
	if _first_wave_sent:
		_reinforce_timer -= delta
		if not _pending_reinforce_warned and _reinforce_timer <= Tuning.MEME_ROCKET_WARN_LEAD_SEC and _active_police.size() < Investigation.get_police_cap():
			_prepare_reinforce_warning(_reinforce_timer)
		if _reinforce_timer <= 0.0:
			var lv: int = Investigation.wanted_level
			var cap: int = 4 if duel == 2 else Investigation.get_police_cap()
			var alive: int = _active_police.size()
			var use_spot: Dictionary = _pending_reinforce_spot
			_pending_reinforce_spot = {}
			_pending_reinforce_warned = false
			if alive < cap:
				var missing: int = cap - alive
				var batch_max: int = 2 if lv <= 2 else (3 if lv <= 6 else 4)
				if StageRun.active:
					batch_max += 1
				var batch: int = mini(missing, batch_max)
				var squad: Array[int] = _pick_squad_tiers(batch, lv + (1 if StageRun.active else 0))
				_dispatch_road_squad(squad, use_spot)
				if duel == 0:
					_roll_tactical_troops(lv)
					_roll_heavy(lv)
			# 高通缉等级缩短补员节奏；隐士牌与警笛干扰器拉长增援间隔
			var speed_factor: float = clampf(1.0 - float(lv - 1) * 0.05, 0.52, 1.0)
			var reinforce_mult: float = 1.0
			if RunState.build != null:
				reinforce_mult = RunState.build.get_reinforce_interval_mult()
				if RunState.build.has_item("siren_jammer"):
					RunState.build.notify_passive_item_once("siren_jammer", Vector3.ZERO)
			_reinforce_timer = Tuning.POLICE_REINFORCE_CHECK_INTERVAL * speed_factor * reinforce_mult * (0.85 if StageRun.active else 1.0)


func _prepare_reinforce_warning(lead_sec: float) -> void:
	_pending_reinforce_warned = true
	_pending_reinforce_spot = _pick_road_spot(Tuning.POLICE_SPAWN_DIST_MIN, Tuning.POLICE_SPAWN_DIST_MAX)
	if _pending_reinforce_spot.is_empty():
		return
	if RunState.build != null and RunState.build.has_item("meme_mj_rocket") and is_instance_valid(_player) and _player.has_method("get_meme_runtime"):
		var mr: Node = _player.call("get_meme_runtime") as Node
		if is_instance_valid(mr) and mr.has_method("spawn_reinforce_warning"):
			var sp: Vector3 = _pending_reinforce_spot["stop_pos"] as Vector3
			mr.call("spawn_reinforce_warning", sp, clampf(lead_sec, 0.6, Tuning.MEME_ROCKET_WARN_LEAD_SEC))


func _pick_squad_tiers(count: int, level: int) -> Array[int]:
	var out: Array[int] = []
	if count <= 0:
		return out

	# 构建已解锁兵种及随等级递增的权重池
	var pool: Array[int] = [PoliceTiers.Tier.GUARD]
	var weights: Array[float] = [maxf(1.0, 5.0 - float(level) * 0.45)]

	if level >= Tuning.WANTED_UNLOCK_PATROL:
		pool.append(PoliceTiers.Tier.PATROL)
		weights.append(maxf(1.5, 4.5 - float(level - 2) * 0.25))
	if level >= Tuning.WANTED_UNLOCK_DOG:
		pool.append(PoliceTiers.Tier.DOG)
		weights.append(3.2)
	if level >= Tuning.WANTED_UNLOCK_SWAT:
		pool.append(PoliceTiers.Tier.SWAT)
		weights.append(3.5 + float(level - Tuning.WANTED_UNLOCK_SWAT) * 0.35)
	if level >= Tuning.WANTED_UNLOCK_RIOT:
		pool.append(PoliceTiers.Tier.RIOT)
		weights.append(3.2 + float(level - Tuning.WANTED_UNLOCK_RIOT) * 0.40)

	# 第一/二批走地面小队通道的特殊兵种（按解锁等级和在场上限控制）
	var counts: Dictionary = get_tier_counts()
	var cap_left: Dictionary = {
		PoliceTiers.Tier.MOTO: maxi(0, Tuning.TROOP_MOTO_MAX_COUNT - int(counts["moto"])),
		PoliceTiers.Tier.BOMBTECH: maxi(0, Tuning.TROOP_BOMBTECH_MAX_COUNT - int(counts["bombtech"])),
		PoliceTiers.Tier.RAM: maxi(0, Tuning.TROOP_RAM_MAX_COUNT - int(counts["ram"])),
		PoliceTiers.Tier.TICKET: maxi(0, Tuning.TROOP_TICKET_MAX_COUNT - int(counts["ticket"])),
		PoliceTiers.Tier.PLAIN: maxi(0, Tuning.TROOP_PLAIN_MAX_COUNT - int(counts["plain"])),
		PoliceTiers.Tier.HANDLER: maxi(0, Tuning.TROOP_HANDLER_MAX_COUNT - int(counts["handler"])),
		PoliceTiers.Tier.GAS: maxi(0, Tuning.TROOP_GAS_MAX_COUNT - int(counts["gas"])),
	}
	if level >= Tuning.TROOP_MOTO_UNLOCK_LV and int(cap_left[PoliceTiers.Tier.MOTO]) > 0:
		pool.append(PoliceTiers.Tier.MOTO)
		weights.append(Tuning.TROOP_MOTO_WEIGHT)
	if level >= Tuning.TROOP_BOMBTECH_UNLOCK_LV and int(cap_left[PoliceTiers.Tier.BOMBTECH]) > 0:
		pool.append(PoliceTiers.Tier.BOMBTECH)
		weights.append(Tuning.TROOP_BOMBTECH_WEIGHT)
	if level >= Tuning.TROOP_RAM_UNLOCK_LV and int(cap_left[PoliceTiers.Tier.RAM]) > 0:
		pool.append(PoliceTiers.Tier.RAM)
		weights.append(Tuning.TROOP_RAM_WEIGHT)
	if level >= Tuning.TROOP_TICKET_UNLOCK_LV and int(cap_left[PoliceTiers.Tier.TICKET]) > 0:
		pool.append(PoliceTiers.Tier.TICKET)
		weights.append(Tuning.TROOP_TICKET_WEIGHT)
	if level >= Tuning.TROOP_PLAIN_UNLOCK_LV and int(cap_left[PoliceTiers.Tier.PLAIN]) > 0:
		pool.append(PoliceTiers.Tier.PLAIN)
		weights.append(Tuning.TROOP_PLAIN_WEIGHT)
	if level >= Tuning.TROOP_HANDLER_UNLOCK_LV and int(cap_left[PoliceTiers.Tier.HANDLER]) > 0:
		pool.append(PoliceTiers.Tier.HANDLER)
		weights.append(Tuning.TROOP_HANDLER_WEIGHT)
	if level >= Tuning.TROOP_GAS_UNLOCK_LV and int(cap_left[PoliceTiers.Tier.GAS]) > 0:
		pool.append(PoliceTiers.Tier.GAS)
		weights.append(Tuning.TROOP_GAS_WEIGHT)

	var total_w: float = 0.0
	for w: float in weights:
		total_w += w

	# 每次小队抽一个主兵种，防暴队倾向 2~3 人编队一起下车；特殊兵种严格不超过在场上限
	var i: int = 0
	while i < count:
		var roll: float = randf() * total_w
		var chosen: int = pool[0]
		var acc: float = 0.0
		for k: int in range(pool.size()):
			acc += weights[k]
			if roll <= acc:
				chosen = pool[k]
				break
		if cap_left.has(chosen):
			if int(cap_left[chosen]) <= 0:
				chosen = PoliceTiers.Tier.PATROL if level >= Tuning.WANTED_UNLOCK_PATROL else PoliceTiers.Tier.GUARD
			else:
				cap_left[chosen] = int(cap_left[chosen]) - 1
		if chosen == PoliceTiers.Tier.RIOT and count - i >= 2:
			var riot_cnt: int = mini(count - i, 3)
			for _r: int in range(riot_cnt):
				out.append(PoliceTiers.Tier.RIOT)
			i += riot_cnt
		else:
			out.append(chosen)
			i += 1
	return out


func _dispatch_road_squad(tiers: Array, preselected_spot: Dictionary = {}) -> void:
	if tiers.is_empty():
		return
	_prune_cars()

	var spot: Dictionary = preselected_spot if not preselected_spot.is_empty() else _pick_road_spot(Tuning.POLICE_SPAWN_DIST_MIN, Tuning.POLICE_SPAWN_DIST_MAX)
	if spot.is_empty():
		var fallback_pos: Vector3 = _make_fallback_spawn_pos()
		_spawn_squad_beside_pos(fallback_pos, Tuning.BLOCK_ROAD_Y, tiers)
		return

	var stop_pos: Vector3 = spot["stop_pos"]
	var exit_off: Vector3 = spot.get("exit_offset", Vector3(0.0, 0.0, 2.0))
	var spawn_ground_y: float = stop_pos.y
	var side_label: String = String(spot.get("side", "road"))

	# 如果附近已有警车或场上警车已满，直接从该路口下车，避免警车堆积
	var existing_car: Breakable = _find_car_near(stop_pos, 3.6)
	var max_cars: int = maxi(Tuning.POLICE_MAX_CARS, 8)
	if existing_car != null or _active_cars.size() >= max_cars or not is_instance_valid(_breakables_layer):
		_spawn_squad_beside_pos(stop_pos + exit_off, spawn_ground_y, tiers)
		SFX.play("police_arrive", -4.0)
		if existing_car != null:
			police_car_arrived.emit(existing_car, side_label)
		return

	var car_spec: Dictionary = BreakableMaterials.get_spec(BreakableMaterials.Type.POLICE_CAR)
	var car_size: Vector3 = car_spec["size"] as Vector3
	var start_pt: Vector3 = spot.get("spawn_pos", stop_pos + Vector3(10.0, 0.0, 0.0))
	_car_seq += 1
	var car: Breakable = BreakableScript.new()
	car.name = "PoliceCar_%d" % _car_seq
	car.custom_id = "police_car_%d" % _car_seq
	car.position = Vector3(start_pt.x, spawn_ground_y + car_size.y * 0.5, start_pt.z)
	car.rotation.y = float(spot.get("rot_y", 0.0))
	car.init_material(BreakableMaterials.Type.POLICE_CAR)
	_breakables_layer.add_child(car)
	_active_cars.append(car)

	SFX.play("police_arrive", -3.0)
	var target_car_pos := Vector3(stop_pos.x, spawn_ground_y + car_size.y * 0.5, stop_pos.z)
	var unit_spawn_base := Vector3(stop_pos.x + exit_off.x, spawn_ground_y, stop_pos.z + exit_off.z)
	var tiers_copy: Array = tiers.duplicate()
	car.start_police_drive_in(
		target_car_pos,
		Tuning.POLICE_CAR_DRIVE_DURATION,
		func(arrived_car: Breakable) -> void:
			if _caught_active or RunState.run_ended or duel == 1:
				return
			_spawn_squad_beside_pos(unit_spawn_base, spawn_ground_y, tiers_copy)
			police_car_arrived.emit(arrived_car, side_label)
	)


func _spawn_squad_beside_pos(base_pos: Vector3, ground_y: float, tiers: Array) -> void:
	for i: int in range(tiers.size()):
		var spread_x: float = (float(i) - float(tiers.size() - 1) * 0.5) * 1.15
		var spread_z: float = (float(i % 2) - 0.5) * 0.65
		var sp := Vector3(
			clampf(base_pos.x + spread_x, -Tuning.CITY_HALF_WIDTH + 2.0, Tuning.CITY_HALF_WIDTH - 2.0),
			ground_y,
			clampf(base_pos.z + spread_z, -Tuning.CITY_HALF_DEPTH + 2.0, Tuning.CITY_HALF_DEPTH - 2.0)
		)
		_spawn_unit(int(tiers[i]), sp)


func _pick_road_spot(min_dist: float, max_dist: float) -> Dictionary:
	if _road_spawn_spots.is_empty():
		return {}
	var ppos: Vector3 = _player.global_position if is_instance_valid(_player) else Vector3.ZERO
	var cam: Camera3D = get_viewport().get_camera_3d()
	var vp_size: Vector2 = get_viewport().get_visible_rect().size

	var tier1: Array[Dictionary] = [] # 在 [min, max] 且视野外且无车
	var tier2: Array[Dictionary] = [] # 在 [min, max] 且视野外
	var tier3: Array[Dictionary] = [] # 在 [min-6, max+12] 且视野外
	var best_fallback: Dictionary = {}
	var best_fallback_err: float = 1e9
	var ideal_dist: float = (min_dist + max_dist) * 0.5

	for spot: Dictionary in _road_spawn_spots:
		var sp: Vector3 = spot["stop_pos"]
		var dx: float = sp.x - ppos.x
		var dz: float = sp.z - ppos.z
		var dist: float = sqrt(dx * dx + dz * dz)
		# 不在超过 60m 的远处刷警察
		if dist > Tuning.FAR_CULL_DIST:
			continue

		var err: float = absf(dist - ideal_dist)
		if err < best_fallback_err:
			best_fallback_err = err
			best_fallback = spot

		var off_screen: bool = _is_pos_offscreen(sp, cam, vp_size)
		if dist >= min_dist and dist <= max_dist and off_screen:
			if _find_car_near(sp, 3.6) == null:
				tier1.append(spot)
			else:
				tier2.append(spot)
		elif dist >= maxf(18.0, min_dist - 6.0) and dist <= minf(Tuning.FAR_CULL_DIST, max_dist + 12.0) and off_screen:
			tier3.append(spot)

	if not tier1.is_empty():
		return tier1[randi() % tier1.size()]
	if not tier2.is_empty():
		return tier2[randi() % tier2.size()]
	if not tier3.is_empty():
		return tier3[randi() % tier3.size()]
	return best_fallback


func _is_pos_offscreen(world_pos: Vector3, cam: Camera3D, vp_size: Vector2) -> bool:
	if cam == null:
		return true
	if cam.is_position_behind(world_pos):
		return true
	var p2: Vector2 = cam.unproject_position(world_pos)
	var margin: float = 24.0
	return p2.x < -margin or p2.x > vp_size.x + margin or p2.y < -margin or p2.y > vp_size.y + margin


func _make_fallback_spawn_pos() -> Vector3:
	var ppos: Vector3 = _player.global_position if is_instance_valid(_player) else Vector3.ZERO
	var ang: float = randf() * TAU
	var d: float = randf_range(Tuning.POLICE_SPAWN_DIST_MIN, Tuning.POLICE_SPAWN_DIST_MAX)
	return Vector3(
		clampf(ppos.x + cos(ang) * d, -Tuning.CITY_HALF_WIDTH + 3.0, Tuning.CITY_HALF_WIDTH - 3.0),
		Tuning.BLOCK_ROAD_Y,
		clampf(ppos.z + sin(ang) * d, -Tuning.CITY_HALF_DEPTH + 3.0, Tuning.CITY_HALF_DEPTH - 3.0)
	)


func _find_car_near(pos: Vector3, radius: float) -> Breakable:
	var r2: float = radius * radius
	for car: Breakable in _active_cars:
		if not is_instance_valid(car) or car.is_broken():
			continue
		var dx: float = car.global_position.x - pos.x
		var dz: float = car.global_position.z - pos.z
		if dx * dx + dz * dz <= r2:
			return car
	return null


func _prune_cars() -> void:
	for i: int in range(_active_cars.size() - 1, -1, -1):
		if not is_instance_valid(_active_cars[i]) or _active_cars[i].is_broken():
			_active_cars.remove_at(i)


func _cull_distant_units_and_cars() -> void:
	if not is_instance_valid(_player):
		return
	var ppos: Vector3 = _player.global_position
	var unit_despawn_sq: float = Tuning.POLICE_DESPAWN_DIST * Tuning.POLICE_DESPAWN_DIST
	var removed_any: bool = false
	for i: int in range(_active_police.size() - 1, -1, -1):
		var p: Police = _active_police[i]
		if not is_instance_valid(p) or p.is_dead():
			_active_police.remove_at(i)
			removed_any = true
			continue
		var dx: float = p.global_position.x - ppos.x
		var dz: float = p.global_position.z - ppos.z
		if dx * dx + dz * dz > unit_despawn_sq:
			p.queue_free()
			_active_police.remove_at(i)
			removed_any = true

	var car_cull_sq: float = Tuning.POLICE_CAR_CLEANUP_DIST * Tuning.POLICE_CAR_CLEANUP_DIST
	for i: int in range(_active_cars.size() - 1, -1, -1):
		var car: Breakable = _active_cars[i]
		if not is_instance_valid(car) or car.is_broken():
			_active_cars.remove_at(i)
			continue
		var dx: float = car.global_position.x - ppos.x
		var dz: float = car.global_position.z - ppos.z
		if dx * dx + dz * dz > car_cull_sq:
			car.queue_free()
			_active_cars.remove_at(i)

	if removed_any:
		police_count_changed.emit(_active_police.size())

	# 清理远离玩家的记者与新闻采访车，便于在玩家当前街区重新进场
	_prune_reporters()
	for i: int in range(_active_reporters.size() - 1, -1, -1):
		var rep: NewsReporter = _active_reporters[i]
		var dx_r: float = rep.global_position.x - ppos.x
		var dz_r: float = rep.global_position.z - ppos.z
		if dx_r * dx_r + dz_r * dz_r > unit_despawn_sq:
			rep.queue_free()
			_active_reporters.remove_at(i)

	if is_instance_valid(_active_news_van) and not _active_news_van.is_broken():
		var dx_v: float = _active_news_van.global_position.x - ppos.x
		var dz_v: float = _active_news_van.global_position.z - ppos.z
		if dx_v * dx_v + dz_v * dz_v > car_cull_sq:
			_active_news_van.queue_free()
			_active_news_van = null


func _prune_reporters() -> void:
	for i: int in range(_active_reporters.size() - 1, -1, -1):
		if not is_instance_valid(_active_reporters[i]) or _active_reporters[i].is_dead():
			_active_reporters.remove_at(i)


func _update_media_system(delta: float) -> void:
	_prune_reporters()
	if Investigation.wanted_level >= Tuning.WANTED_UNLOCK_REPORTER:
		_media_spawn_timer -= delta
		if _media_spawn_timer <= 0.0:
			_media_spawn_timer = Tuning.MEDIA_SPAWN_CHECK_INTERVAL
			if _active_reporters.size() < Tuning.REPORTER_MAX_COUNT:
				_spawn_reporter()
			elif get_active_news_van() == null:
				_spawn_news_van()

	# 0.20s 节流计算记者跟拍 ×1.5 与采访车 ×2.0（叠加上限 ×2.5）
	_media_boost_timer += delta
	if _media_boost_timer >= 0.20:
		var dt_m: float = _media_boost_timer
		_media_boost_timer = 0.0
		var any_filming: bool = false
		for rep: NewsReporter in _active_reporters:
			if is_instance_valid(rep) and rep.is_filming_player():
				any_filming = true
				break
		var near_van: bool = false
		var van: Breakable = get_active_news_van()
		if van != null and is_instance_valid(_player):
			var d_van: float = Vector2(van.global_position.x - _player.global_position.x, van.global_position.z - _player.global_position.z).length()
			if d_van <= Tuning.NEWS_VAN_BOOST_RADIUS:
				near_van = true
		if any_filming:
			reporter_filming_seconds += dt_m
		if near_van:
			news_van_boost_seconds += dt_m
		Investigation.set_media_boost(any_filming, near_van)


func _spawn_reporter(custom_pos: Vector3 = Vector3(1e9, 0.0, 1e9)) -> NewsReporter:
	_prune_reporters()
	if not is_instance_valid(_police_layer) or _active_reporters.size() >= Tuning.REPORTER_MAX_COUNT:
		return null
	var sp: Vector3 = custom_pos
	if sp.x > 1e8:
		var spot: Dictionary = _pick_road_spot(14.0, 28.0)
		sp = (spot["stop_pos"] as Vector3) if not spot.is_empty() else _make_fallback_spawn_pos()
	sp.y = FX.sample_ground_y(sp, Tuning.BLOCK_ROAD_Y)
	_reporter_seq += 1
	var rep: NewsReporter = NewsReporterScript.new() as NewsReporter
	rep.name = "NewsReporter_%d" % _reporter_seq
	rep.position = sp
	rep.setup(_player, _news_director)
	rep.knocked_out.connect(_on_reporter_knocked_out)
	_police_layer.add_child(rep)
	_active_reporters.append(rep)
	reporter_spawned.emit(rep)
	return rep


func _on_reporter_knocked_out(reporter: NewsReporter, world_pos: Vector3) -> void:
	var idx: int = _active_reporters.find(reporter)
	if idx != -1:
		_active_reporters.remove_at(idx)
	reporter_knocked_out.emit(reporter, world_pos)


func _spawn_news_van(near_player_override: bool = false) -> Breakable:
	if get_active_news_van() != null or not is_instance_valid(_breakables_layer):
		return get_active_news_van()
	var van_spec: Dictionary = BreakableMaterials.get_spec(BreakableMaterials.Type.NEWS_VAN)
	var van_size: Vector3 = van_spec["size"] as Vector3
	var stop_pos: Vector3
	var start_pt: Vector3
	var rot_y: float = 0.0
	if near_player_override and is_instance_valid(_player):
		var ppos: Vector3 = _player.global_position
		stop_pos = Vector3(
			clampf(ppos.x + 11.5, -Tuning.CITY_HALF_WIDTH + 5.0, Tuning.CITY_HALF_WIDTH - 5.0),
			FX.sample_ground_y(ppos + Vector3(11.5, 0.0, 0.0), Tuning.BLOCK_ROAD_Y),
			clampf(ppos.z + 3.5, -Tuning.CITY_HALF_DEPTH + 5.0, Tuning.CITY_HALF_DEPTH - 5.0)
		)
		start_pt = stop_pos + Vector3(10.0, 0.0, 0.0)
		rot_y = -PI * 0.5
	else:
		var spot: Dictionary = _pick_road_spot(Tuning.NEWS_VAN_STOP_DIST_MIN, Tuning.NEWS_VAN_STOP_DIST_MAX)
		if spot.is_empty():
			var ppos_f: Vector3 = _player.global_position if is_instance_valid(_player) else Vector3.ZERO
			var ang: float = randf() * TAU
			var d: float = randf_range(Tuning.NEWS_VAN_STOP_DIST_MIN, Tuning.NEWS_VAN_STOP_DIST_MAX)
			stop_pos = Vector3(
				clampf(ppos_f.x + cos(ang) * d, -Tuning.CITY_HALF_WIDTH + 5.0, Tuning.CITY_HALF_WIDTH - 5.0),
				Tuning.BLOCK_ROAD_Y,
				clampf(ppos_f.z + sin(ang) * d, -Tuning.CITY_HALF_DEPTH + 5.0, Tuning.CITY_HALF_DEPTH - 5.0)
			)
			start_pt = stop_pos + Vector3(cos(ang) * 12.0, 0.0, sin(ang) * 12.0)
			rot_y = atan2(-cos(ang), -sin(ang))
		else:
			stop_pos = spot["stop_pos"] as Vector3
			start_pt = spot.get("spawn_pos", stop_pos + Vector3(10.0, 0.0, 0.0)) as Vector3
			rot_y = float(spot.get("rot_y", 0.0))

	var ground_y: float = FX.sample_ground_y(stop_pos, Tuning.BLOCK_ROAD_Y)
	_van_seq += 1
	var van: Breakable = BreakableScript.new() as Breakable
	van.name = "NewsVan_%d" % _van_seq
	van.custom_id = "news_van_%d" % _van_seq
	van.position = Vector3(start_pt.x, ground_y + van_size.y * 0.5, start_pt.z)
	van.rotation.y = rot_y
	van.init_material(BreakableMaterials.Type.NEWS_VAN)
	van.news_van_destroyed.connect(_on_news_van_destroyed)
	_breakables_layer.add_child(van)
	_active_news_van = van

	SFX.play("police_arrive", -3.0, 0.92)
	var target_van_pos := Vector3(stop_pos.x, ground_y + van_size.y * 0.5, stop_pos.z)
	van.start_police_drive_in(
		target_van_pos,
		0.95 if near_player_override else 1.55,
		func(_arrived: Breakable) -> void:
			if is_instance_valid(_player) and not RunState.run_ended:
				FX.spawn_popup(target_van_pos + Vector3(0.0, 2.2, 0.0), "新闻采访车到位! 通缉 ×2!", true, Palette.REPORTER_REC_RED)
	)
	_attach_van_megaphone(van)
	news_van_spawned.emit(van)
	return van


func _attach_van_megaphone(van: Breakable) -> void:
	# 采访车劝降喇叭气泡（Claude 2026-12-15）
	var layer := CanvasLayer.new()
	layer.layer = 2
	layer.name = "VanMegaphoneLayer"
	add_child(layer)
	var mega: Control = preload("res://ui/van_megaphone.gd").new()
	layer.add_child(mega)
	mega.setup(van, _player)
	mega.tree_exited.connect(func():
		if is_instance_valid(layer):
			layer.queue_free()
	)


func _on_news_van_destroyed(van: Breakable, world_pos: Vector3) -> void:
	if _active_news_van == van:
		_active_news_van = null
	if is_instance_valid(_news_director) and _news_director.has_method("on_news_van_destroyed"):
		_news_director.call("on_news_van_destroyed")
	news_van_destroyed.emit(van, world_pos)


func force_spawn_unit(kind: String) -> Node:
	# 供 --force-spawn=reporter,van,muscle_dog,riot,swat,patrol,dog 使用，立即在玩家附近刷出目标单位
	var k: String = kind.strip_edges().to_lower()
	if not is_instance_valid(_player):
		return null
	var ppos: Vector3 = _player.global_position
	var ang: float = randf() * TAU
	match k:
		"reporter":
			var rp := Vector3(
				clampf(ppos.x + cos(ang) * 7.2, -Tuning.CITY_HALF_WIDTH + 3.0, Tuning.CITY_HALF_WIDTH - 3.0),
				Tuning.BLOCK_ROAD_Y,
				clampf(ppos.z + sin(ang) * 7.2, -Tuning.CITY_HALF_DEPTH + 3.0, Tuning.CITY_HALF_DEPTH - 3.0)
			)
			return _spawn_reporter(rp)
		"van", "news_van":
			return _spawn_news_van(true)
		"muscle_dog":
			var mp := Vector3(
				clampf(ppos.x + cos(ang) * 5.8, -Tuning.CITY_HALF_WIDTH + 3.0, Tuning.CITY_HALF_WIDTH - 3.0),
				Tuning.BLOCK_ROAD_Y,
				clampf(ppos.z + sin(ang) * 5.8, -Tuning.CITY_HALF_DEPTH + 3.0, Tuning.CITY_HALF_DEPTH - 3.0)
			)
			mp.y = FX.sample_ground_y(mp, Tuning.BLOCK_ROAD_Y)
			var dog: Police = _spawn_unit(PoliceTiers.Tier.DOG, mp, true)
			if dog != null:
				dog.force_unlock_abilities()
				# 在警犬脚边生成 3 个地面掉落，让它自然吃掉并触发咆哮变身肌肉狗
				FX.spawn_food(mp + Vector3(0.9, 0.35, 0.2), FoodItem.FoodKind.DRUMSTICK, Vector3.ZERO, Vector3.ZERO)
				FX.spawn_pickup_item(mp + Vector3(-0.9, 0.35, 0.4), PickupItem.KIND_CASH, Vector3(0.0, 0.8, 0.0), 50)
				FX.spawn_pickup_item(mp + Vector3(0.2, 0.35, -0.9), PickupItem.KIND_CASH, Vector3(0.0, 0.8, 0.0), 50)
			return dog
		"riot":
			var rtp := Vector3(
				clampf(ppos.x + cos(ang) * 5.2, -Tuning.CITY_HALF_WIDTH + 3.0, Tuning.CITY_HALF_WIDTH - 3.0),
				Tuning.BLOCK_ROAD_Y,
				clampf(ppos.z + sin(ang) * 5.2, -Tuning.CITY_HALF_DEPTH + 3.0, Tuning.CITY_HALF_DEPTH - 3.0)
			)
			rtp.y = FX.sample_ground_y(rtp, Tuning.BLOCK_ROAD_Y)
			var riot: Police = _spawn_unit(PoliceTiers.Tier.RIOT, rtp, true)
			if riot != null:
				riot.force_unlock_abilities()
			return riot
		"swat":
			var swp := Vector3(
				clampf(ppos.x + cos(ang) * 7.5, -Tuning.CITY_HALF_WIDTH + 3.0, Tuning.CITY_HALF_WIDTH - 3.0),
				Tuning.BLOCK_ROAD_Y,
				clampf(ppos.z + sin(ang) * 7.5, -Tuning.CITY_HALF_DEPTH + 3.0, Tuning.CITY_HALF_DEPTH - 3.0)
			)
			swp.y = FX.sample_ground_y(swp, Tuning.BLOCK_ROAD_Y)
			var swat: Police = _spawn_unit(PoliceTiers.Tier.SWAT, swp, true)
			if swat != null:
				swat.force_unlock_abilities()
			return swat
		"patrol":
			var pp := Vector3(
				clampf(ppos.x + cos(ang) * 6.5, -Tuning.CITY_HALF_WIDTH + 3.0, Tuning.CITY_HALF_WIDTH - 3.0),
				Tuning.BLOCK_ROAD_Y,
				clampf(ppos.z + sin(ang) * 6.5, -Tuning.CITY_HALF_DEPTH + 3.0, Tuning.CITY_HALF_DEPTH - 3.0)
			)
			pp.y = FX.sample_ground_y(pp, Tuning.BLOCK_ROAD_Y)
			var patrol: Police = _spawn_unit(PoliceTiers.Tier.PATROL, pp, true)
			if patrol != null:
				patrol.force_unlock_abilities()
			return patrol
		"dog":
			var dp := Vector3(
				clampf(ppos.x + cos(ang) * 4.8, -Tuning.CITY_HALF_WIDTH + 3.0, Tuning.CITY_HALF_WIDTH - 3.0),
				Tuning.BLOCK_ROAD_Y,
				clampf(ppos.z + sin(ang) * 4.8, -Tuning.CITY_HALF_DEPTH + 3.0, Tuning.CITY_HALF_DEPTH - 3.0)
			)
			dp.y = FX.sample_ground_y(dp, Tuning.BLOCK_ROAD_Y)
			var d_unit: Police = _spawn_unit(PoliceTiers.Tier.DOG, dp, true)
			if d_unit != null:
				d_unit.force_unlock_abilities()
			return d_unit
		"mech":
			return force_spawn_mech()
		"moto":
			var mp_m := Vector3(
				clampf(ppos.x + 22.0, -Tuning.CITY_HALF_WIDTH + 4.0, Tuning.CITY_HALF_WIDTH - 4.0),
				Tuning.BLOCK_ROAD_Y,
				clampf(ppos.z, -Tuning.CITY_HALF_DEPTH + 4.0, Tuning.CITY_HALF_DEPTH - 4.0)
			)
			mp_m.y = FX.sample_ground_y(mp_m, Tuning.BLOCK_ROAD_Y)
			return _spawn_unit(PoliceTiers.Tier.MOTO, mp_m, true)
		"roadblock":
			return spawn_roadblock_car(true)
		"ram":
			var rmp := Vector3(
				clampf(ppos.x + 9.0, -Tuning.CITY_HALF_WIDTH + 4.0, Tuning.CITY_HALF_WIDTH - 4.0),
				Tuning.BLOCK_ROAD_Y,
				clampf(ppos.z, -Tuning.CITY_HALF_DEPTH + 4.0, Tuning.CITY_HALF_DEPTH - 4.0)
			)
			rmp.y = FX.sample_ground_y(rmp, Tuning.BLOCK_ROAD_Y)
			return _spawn_unit(PoliceTiers.Tier.RAM, rmp, true)
		"sniper":
			return spawn_sniper_on_roof(true)
		"medic":
			return spawn_medic_squad(true)
		"bombtech":
			var btp := Vector3(
				clampf(ppos.x + 6.5, -Tuning.CITY_HALF_WIDTH + 4.0, Tuning.CITY_HALF_WIDTH - 4.0),
				Tuning.BLOCK_ROAD_Y,
				clampf(ppos.z, -Tuning.CITY_HALF_DEPTH + 4.0, Tuning.CITY_HALF_DEPTH - 4.0)
			)
			btp.y = FX.sample_ground_y(btp, Tuning.BLOCK_ROAD_Y)
			return _spawn_unit(PoliceTiers.Tier.BOMBTECH, btp, true)
		"plain":
			var plp := Vector3(
				clampf(ppos.x + 5.5, -Tuning.CITY_HALF_WIDTH + 4.0, Tuning.CITY_HALF_WIDTH - 4.0),
				Tuning.BLOCK_ROAD_Y,
				clampf(ppos.z, -Tuning.CITY_HALF_DEPTH + 4.0, Tuning.CITY_HALF_DEPTH - 4.0)
			)
			plp.y = FX.sample_ground_y(plp, Tuning.BLOCK_ROAD_Y)
			return _spawn_unit(PoliceTiers.Tier.PLAIN, plp, true)
		"ticket":
			var tkp := Vector3(
				clampf(ppos.x + 7.5, -Tuning.CITY_HALF_WIDTH + 4.0, Tuning.CITY_HALF_WIDTH - 4.0),
				Tuning.BLOCK_ROAD_Y,
				clampf(ppos.z + 2.0, -Tuning.CITY_HALF_DEPTH + 4.0, Tuning.CITY_HALF_DEPTH - 4.0)
			)
			tkp.y = FX.sample_ground_y(tkp, Tuning.BLOCK_ROAD_Y)
			return _spawn_unit(PoliceTiers.Tier.TICKET, tkp, true)
		"gas":
			var gsp := Vector3(
				clampf(ppos.x + 12.0, -Tuning.CITY_HALF_WIDTH + 4.0, Tuning.CITY_HALF_WIDTH - 4.0),
				Tuning.BLOCK_ROAD_Y,
				clampf(ppos.z, -Tuning.CITY_HALF_DEPTH + 4.0, Tuning.CITY_HALF_DEPTH - 4.0)
			)
			gsp.y = FX.sample_ground_y(gsp, Tuning.BLOCK_ROAD_Y)
			return _spawn_unit(PoliceTiers.Tier.GAS, gsp, true)
		"handler":
			var hdp := Vector3(
				clampf(ppos.x + 8.5, -Tuning.CITY_HALF_WIDTH + 4.0, Tuning.CITY_HALF_WIDTH - 4.0),
				Tuning.BLOCK_ROAD_Y,
				clampf(ppos.z, -Tuning.CITY_HALF_DEPTH + 4.0, Tuning.CITY_HALF_DEPTH - 4.0)
			)
			hdp.y = FX.sample_ground_y(hdp, Tuning.BLOCK_ROAD_Y)
			return _spawn_unit(PoliceTiers.Tier.HANDLER, hdp, true)
		"drone", "drones":
			var arr_d: Array[SuicideDrone] = spawn_drone_swarm(true)
			return arr_d[0] if not arr_d.is_empty() else null
		"water_truck", "water":
			return spawn_water_cannon_truck(true)
	return null


func get_active_roadblock_count() -> int:
	if not is_inside_tree():
		return 0
	var cnt: int = 0
	for n: Node in get_tree().get_nodes_in_group(&"roadblock_cars"):
		if is_instance_valid(n) and n is RoadblockCar and (n as RoadblockCar).is_cover_active():
			cnt += 1
	return cnt


func get_active_medic_group_count() -> int:
	if not is_inside_tree():
		return 0
	var cnt: int = 0
	for n: Node in get_tree().get_nodes_in_group(&"medic_squads"):
		if is_instance_valid(n) and n is MedicStretcher and (n as MedicStretcher).is_active_squad():
			cnt += 1
	return cnt


func get_active_drone_count() -> int:
	if not is_inside_tree():
		return 0
	var cnt: int = 0
	for n: Node in get_tree().get_nodes_in_group(&"suicide_drones"):
		if is_instance_valid(n) and n is SuicideDrone and not (n as SuicideDrone).is_dead():
			cnt += 1
	return cnt


func get_active_drone_swarm_count() -> int:
	if not is_inside_tree():
		return 0
	var swarms: Dictionary = {}
	for n: Node in get_tree().get_nodes_in_group(&"suicide_drones"):
		if is_instance_valid(n) and n is SuicideDrone and not (n as SuicideDrone).is_dead():
			swarms[(n as SuicideDrone).swarm_id] = true
	return swarms.size()


func get_active_water_truck_count() -> int:
	if not is_inside_tree():
		return 0
	var cnt: int = 0
	for n: Node in get_tree().get_nodes_in_group(&"water_trucks"):
		if is_instance_valid(n) and n is WaterCannonTruck and not (n as WaterCannonTruck).is_destroyed():
			cnt += 1
	return cnt


func try_spawn_plain_from_prop(prop_pos: Vector3, force_chance: bool = false) -> Police:
	# 砸掉路边物件 8% 几率藏着一个伪装便衣（仅 Lv.5 以后且受在场上限限制）
	if _caught_active or RunState.run_ended or not is_instance_valid(_police_layer):
		return null
	if Investigation.wanted_level < Tuning.TROOP_PLAIN_UNLOCK_LV:
		return null
	if int(get_tier_counts()["plain"]) >= Tuning.TROOP_PLAIN_MAX_COUNT:
		return null
	if not force_chance and randf() >= Tuning.TROOP_PLAIN_PROP_HIDE_CHANCE:
		return null
	var sp := Vector3(prop_pos.x, FX.sample_ground_y(prop_pos, Tuning.BLOCK_ROAD_Y), prop_pos.z)
	var cop: Police = _spawn_unit(PoliceTiers.Tier.PLAIN, sp, true)
	if cop != null and is_instance_valid(cop.troop_behavior):
		cop.troop_behavior.start_ambush_from_broken_prop()
	return cop


func spawn_drone_swarm(ignore_cap: bool = false, custom_origin: Vector3 = Vector3(1e9, 0.0, 1e9), custom_count: int = -1) -> Array[SuicideDrone]:
	var spawned: Array[SuicideDrone] = []
	if _caught_active or RunState.run_ended or not is_instance_valid(_police_layer) or not is_instance_valid(_player):
		return spawned
	if not ignore_cap and get_active_drone_swarm_count() >= Tuning.TROOP_DRONE_MAX_SWARMS:
		return spawned

	var cnt: int = custom_count if custom_count > 0 else randi_range(Tuning.TROOP_DRONE_SWARM_MIN, Tuning.TROOP_DRONE_SWARM_MAX)
	var origin: Vector3 = custom_origin
	if origin.x > 1e8:
		var ang: float = randf() * TAU
		var ppos: Vector3 = _player.global_position
		origin = Vector3(
			clampf(ppos.x + cos(ang) * 24.0, -Tuning.CITY_HALF_WIDTH + 3.0, Tuning.CITY_HALF_WIDTH - 3.0),
			Tuning.BLOCK_ROAD_Y,
			clampf(ppos.z + sin(ang) * 24.0, -Tuning.CITY_HALF_DEPTH + 3.0, Tuning.CITY_HALF_DEPTH - 3.0)
		)

	_drone_swarm_seq += 1
	var sid: int = _drone_swarm_seq
	var dmg_m: float = Investigation.get_police_damage_mult()
	for i: int in range(cnt):
		var a_i: float = TAU * float(i) / float(maxi(cnt, 1))
		var r_i: float = randf_range(0.8, 2.2)
		var sp := Vector3(origin.x + cos(a_i) * r_i, origin.y, origin.z + sin(a_i) * r_i)
		var dr: SuicideDrone = SuicideDroneScript.new() as SuicideDrone
		dr.name = "SuicideDrone_%d_%d" % [sid, i]
		_police_layer.add_child(dr)
		dr.setup(sid, _player, sp, dmg_m)
		spawned.append(dr)

	SFX.play("heli_rotor", -2.5, 1.85)
	if is_instance_valid(_player):
		FX.spawn_popup(_player.global_position + Vector3(0.0, 2.3, 0.0), "警告! 自爆无人机群来袭!", true, Palette.POLICE_ALERT_RED)
	return spawned


func spawn_water_cannon_truck(ignore_cap: bool = false, custom_pos: Vector3 = Vector3(1e9, 0.0, 1e9)) -> WaterCannonTruck:
	if _caught_active or RunState.run_ended or not is_instance_valid(_police_layer) or not is_instance_valid(_player):
		return null
	if not ignore_cap and get_active_water_truck_count() >= Tuning.TROOP_WATER_MAX_COUNT:
		return null

	var sp: Vector3 = custom_pos
	if sp.x > 1e8:
		var spot: Dictionary = _pick_road_spot(18.0, 30.0)
		sp = (spot["stop_pos"] as Vector3) if not spot.is_empty() else _make_fallback_spawn_pos()
	sp.y = FX.sample_ground_y(sp, Tuning.BLOCK_ROAD_Y)

	_water_truck_seq += 1
	var truck: WaterCannonTruck = WaterCannonTruckScript.new() as WaterCannonTruck
	truck.name = "WaterCannonTruck_%d" % _water_truck_seq
	_police_layer.add_child(truck)
	truck.setup(_player, self, sp, Investigation.get_police_hp_mult(), Investigation.get_police_damage_mult())
	SFX.play("police_arrive", -1.0, 0.86)
	FX.spawn_popup(sp + Vector3(0.0, 3.2, 0.0), "高压水枪车到场!", true, Color(0.35, 0.85, 1.0))
	return truck


func _roll_tactical_troops(lv: int) -> void:
	# 1. 拦路警车（Lv.6+，同时最多 2 辆）
	if lv >= Tuning.TROOP_ROADBLOCK_UNLOCK_LV and get_active_roadblock_count() < Tuning.TROOP_ROADBLOCK_MAX_COUNT:
		if randf() < Tuning.TROOP_ROADBLOCK_CHANCE:
			spawn_roadblock_car(false)
	# 2. 医疗兵二人组（Lv.8+，同时最多 1 组）
	if lv >= Tuning.TROOP_MEDIC_UNLOCK_LV and get_active_medic_group_count() < Tuning.TROOP_MEDIC_MAX_GROUPS:
		if randf() < 0.25:
			spawn_medic_squad(false)
	# 3. 狙击手（Lv.9+，同时最多 2 个，刷在 20~35m 外楼顶）
	if lv >= Tuning.TROOP_SNIPER_UNLOCK_LV and int(get_tier_counts()["sniper"]) < Tuning.TROOP_SNIPER_MAX_COUNT:
		if randf() < 0.28:
			spawn_sniper_on_roof(false)
	# 4. 自爆无人机群（Lv.8+，同时最多 1 群）
	if lv >= Tuning.TROOP_DRONE_UNLOCK_LV and get_active_drone_swarm_count() < Tuning.TROOP_DRONE_MAX_SWARMS:
		if randf() < Tuning.TROOP_DRONE_CHANCE:
			spawn_drone_swarm(false)
	# 5. 高压水枪车（Lv.10+，同时最多 1 辆）
	if lv >= Tuning.TROOP_WATER_UNLOCK_LV and get_active_water_truck_count() < Tuning.TROOP_WATER_MAX_COUNT:
		if randf() < Tuning.TROOP_WATER_CHANCE:
			spawn_water_cannon_truck(false)


func spawn_roadblock_car(ignore_cap: bool = false, custom_stop: Vector3 = Vector3(1e9, 0.0, 1e9), custom_dir: Vector3 = Vector3.ZERO) -> RoadblockCar:
	if _caught_active or RunState.run_ended or not is_instance_valid(_breakables_layer) or not is_instance_valid(_player):
		return null
	if not ignore_cap and get_active_roadblock_count() >= Tuning.TROOP_ROADBLOCK_MAX_COUNT:
		return null

	var ppos: Vector3 = _player.global_position
	var move_dir: Vector3 = custom_dir
	if move_dir.length_squared() < 0.01:
		if _player is CharacterBody3D and (_player as CharacterBody3D).velocity.length_squared() > 0.25:
			var pv: Vector3 = (_player as CharacterBody3D).velocity
			move_dir = Vector3(pv.x, 0.0, pv.z).normalized()
		else:
			move_dir = Vector3(1.0, 0.0, 0.0)
	else:
		move_dir = Vector3(move_dir.x, 0.0, move_dir.z).normalized()

	var stop_pos: Vector3 = custom_stop
	if stop_pos.x > 1e8:
		stop_pos = ppos + move_dir * Tuning.TROOP_ROADBLOCK_AHEAD_DIST
		stop_pos.x = clampf(stop_pos.x, -Tuning.CITY_HALF_WIDTH + 6.0, Tuning.CITY_HALF_WIDTH - 6.0)
		stop_pos.z = clampf(stop_pos.z, -Tuning.CITY_HALF_DEPTH + 6.0, Tuning.CITY_HALF_DEPTH - 6.0)
		stop_pos.y = FX.sample_ground_y(stop_pos, Tuning.BLOCK_ROAD_Y)

	# 车身横向停放（垂直于玩家移动方向），从侧面驶入
	var side_dir := Vector3(-move_dir.z, 0.0, move_dir.x).normalized()
	var start_pt: Vector3 = stop_pos - side_dir * 12.0
	var car_spec: Dictionary = BreakableMaterials.get_spec(BreakableMaterials.Type.POLICE_CAR)
	var car_size: Vector3 = car_spec["size"] as Vector3

	_car_seq += 1
	var car: Breakable = BreakableScript.new() as Breakable
	car.name = "RoadblockPoliceCar_%d" % _car_seq
	car.custom_id = "roadblock_car_%d" % _car_seq
	car.position = Vector3(start_pt.x, stop_pos.y + car_size.y * 0.5, start_pt.z)
	car.rotation.y = atan2(side_dir.x, side_dir.z)
	car.init_material(BreakableMaterials.Type.POLICE_CAR)
	_breakables_layer.add_child(car)
	_active_cars.append(car)

	var rb: RoadblockCar = RoadblockCarScript.new() as RoadblockCar
	rb.name = "RoadblockController"
	car.add_child(rb)
	rb.setup(car, _player, move_dir)

	SFX.play("police_arrive", -1.5)
	var target_car_pos := Vector3(stop_pos.x, stop_pos.y + car_size.y * 0.5, stop_pos.z)
	var crew_cnt: int = randi_range(Tuning.TROOP_ROADBLOCK_CREW_MIN, Tuning.TROOP_ROADBLOCK_CREW_MAX)
	car.start_police_drive_in(
		target_car_pos,
		Tuning.TROOP_ROADBLOCK_DRIVE_SEC,
		func(_arrived_car: Breakable) -> void:
			if _caught_active or RunState.run_ended or not is_instance_valid(rb):
				return
			rb.mark_arrived()
			var spawned_crew: Array[Police] = []
			for idx: int in range(crew_cnt):
				var slot_pos: Vector3 = rb.get_cover_slot_pos(idx, crew_cnt)
				var cop: Police = _spawn_unit(PoliceTiers.Tier.PATROL, slot_pos, true)
				if cop != null:
					var tb: TroopBehaviors = cop.attach_troop_behavior(_breakables_layer, _world)
					tb.bind_roadblock(rb, idx, crew_cnt)
					spawned_crew.append(cop)
			rb.register_crew(spawned_crew)
			FX.spawn_popup(target_car_pos + Vector3(0.0, 2.2, 0.0), "警车拦路!!", true, Palette.POLICE_ALERT_RED)
	)
	return rb


func spawn_sniper_on_roof(ignore_cap: bool = false, custom_building_id: String = "") -> Police:
	if _caught_active or RunState.run_ended or not is_instance_valid(_police_layer) or not is_instance_valid(_player):
		return null
	if not ignore_cap and int(get_tier_counts()["sniper"]) >= Tuning.TROOP_SNIPER_MAX_COUNT:
		return null

	var chosen_entry: Dictionary = _pick_rooftop_building_for_sniper(custom_building_id)
	if chosen_entry.is_empty():
		return null

	var b_id: String = String(chosen_entry["id"])
	var wb: Rect2 = chosen_entry["world_bounds"] as Rect2
	var w_off: Vector3 = chosen_entry.get("world_offset", Vector3.ZERO) as Vector3
	var roof_y: float = w_off.y + Tuning.WALL_HEIGHT + 0.14
	var ppos: Vector3 = _player.global_position
	var cx: float = wb.position.x + wb.size.x * 0.5
	var cz: float = wb.position.y + wb.size.y * 0.5
	# 尽量站在靠近玩家那一侧的屋顶边缘，既看得清人又视野开阔
	var edge_x: float = clampf(lerpf(cx, ppos.x, 0.35), wb.position.x + 1.0, wb.end.x - 1.0)
	var edge_z: float = clampf(lerpf(cz, ppos.z, 0.35), wb.position.y + 1.0, wb.end.y - 1.0)
	var roof_pos := Vector3(edge_x, roof_y, edge_z)

	var sniper: Police = _spawn_unit(PoliceTiers.Tier.SNIPER, roof_pos, ignore_cap)
	if sniper != null and is_instance_valid(sniper.troop_behavior):
		sniper.troop_behavior.bind_sniper_rooftop(b_id)
	return sniper


func _pick_rooftop_building_for_sniper(custom_building_id: String = "") -> Dictionary:
	if not is_instance_valid(_world) or not _world.has_method("get_building_lifecycle"):
		return {}
	var bl: Node = _world.call("get_building_lifecycle") as Node
	if not is_instance_valid(bl) or not bl.has_method("get_building_ids"):
		return {}
	var ids: Array = bl.call("get_building_ids") as Array
	var ppos: Vector3 = _player.global_position if is_instance_valid(_player) else Vector3.ZERO

	if not custom_building_id.is_empty() and bool(bl.call("is_building_intact", custom_building_id)):
		return bl.call("get_building_entry", custom_building_id) as Dictionary

	var ideal: Array[Dictionary] = []
	var fallback: Dictionary = {}
	var fallback_err: float = 1e9
	var target_d: float = (Tuning.TROOP_SNIPER_SPAWN_MIN_DIST + Tuning.TROOP_SNIPER_SPAWN_MAX_DIST) * 0.5

	for b_id_v: Variant in ids:
		var b_id: String = String(b_id_v)
		if not bool(bl.call("is_building_intact", b_id)):
			continue
		var entry: Dictionary = bl.call("get_building_entry", b_id) as Dictionary
		if entry.is_empty():
			continue
		var center: Vector3 = entry["center"] as Vector3
		var d: float = Vector2(center.x - ppos.x, center.z - ppos.z).length()
		if d >= Tuning.TROOP_SNIPER_SPAWN_MIN_DIST and d <= Tuning.TROOP_SNIPER_SPAWN_MAX_DIST:
			ideal.append(entry)
		var err: float = absf(d - target_d)
		if err < fallback_err:
			fallback_err = err
			fallback = entry

	if not ideal.is_empty():
		return ideal[randi() % ideal.size()]
	return fallback


func spawn_medic_squad(ignore_cap: bool = false, custom_pos: Vector3 = Vector3(1e9, 0.0, 1e9)) -> MedicStretcher:
	if _caught_active or RunState.run_ended or not is_instance_valid(_police_layer) or not is_instance_valid(_player):
		return null
	if not ignore_cap and get_active_medic_group_count() >= Tuning.TROOP_MEDIC_MAX_GROUPS:
		return null

	var base_p: Vector3 = custom_pos
	if base_p.x > 1e8:
		var spot: Dictionary = _pick_road_spot(16.0, 30.0)
		base_p = (spot["stop_pos"] as Vector3) if not spot.is_empty() else _make_fallback_spawn_pos()
	base_p.y = FX.sample_ground_y(base_p, Tuning.BLOCK_ROAD_Y)

	var pos_a: Vector3 = base_p + Vector3(0.0, 0.0, 1.05)
	var pos_b: Vector3 = base_p + Vector3(0.0, 0.0, -1.05)
	var ma: Police = _spawn_unit(PoliceTiers.Tier.MEDIC, pos_a, true)
	var mb: Police = _spawn_unit(PoliceTiers.Tier.MEDIC, pos_b, true)
	if ma == null or mb == null:
		return null

	var squad: MedicStretcher = MedicStretcherScript.new() as MedicStretcher
	squad.name = "MedicStretcherSquad_%d" % Time.get_ticks_msec()
	_police_layer.add_child(squad)
	squad.setup(ma, mb, _player)
	return squad


func _spawn_unit(tier: int, spawn_pos: Vector3, ignore_cap: bool = false) -> Police:
	_prune_list()
	if not is_instance_valid(_police_layer):
		return null
	if not ignore_cap and _active_police.size() >= Investigation.get_police_cap():
		return null

	_spawn_seq += 1
	var unit: Police = PoliceScript.new()
	var spec: Dictionary = PoliceTiers.get_spec(tier)
	unit.name = "Police_%s_%d" % [String(spec["name"]), _spawn_seq]
	unit.position = spawn_pos
	unit.setup(
		tier,
		_player,
		_patrol_points,
		Investigation.get_police_hp_mult(),
		Investigation.get_police_damage_mult()
	)
	unit.roll_elite(Investigation.wanted_level)
	unit.killed.connect(_on_unit_killed)
	unit.windup_started.connect(_on_unit_windup_started)
	unit.super_armor_entered.connect(_on_unit_super_armor_entered)
	_connect_unit_ability_signals(unit, tier)
	_police_layer.add_child(unit)
	if tier in [
		PoliceTiers.Tier.MOTO,
		PoliceTiers.Tier.RAM,
		PoliceTiers.Tier.SNIPER,
		PoliceTiers.Tier.MEDIC,
		PoliceTiers.Tier.BOMBTECH,
		PoliceTiers.Tier.PLAIN,
		PoliceTiers.Tier.TICKET,
		PoliceTiers.Tier.GAS,
		PoliceTiers.Tier.HANDLER,
	]:
		unit.attach_troop_behavior(_breakables_layer, _world)
	_active_police.append(unit)
	if tier == PoliceTiers.Tier.HANDLER:
		# 训犬员出场自带 2 只警犬
		for di: int in range(Tuning.TROOP_HANDLER_ESCORT_DOGS):
			var d_off := Vector3(-1.3 if di == 0 else 1.3, 0.0, 1.1)
			var dog_pos := Vector3(
				clampf(spawn_pos.x + d_off.x, -Tuning.CITY_HALF_WIDTH + 2.0, Tuning.CITY_HALF_WIDTH - 2.0),
				spawn_pos.y,
				clampf(spawn_pos.z + d_off.z, -Tuning.CITY_HALF_DEPTH + 2.0, Tuning.CITY_HALF_DEPTH - 2.0)
			)
			dog_pos.y = FX.sample_ground_y(dog_pos, Tuning.BLOCK_ROAD_Y)
			_spawn_unit(PoliceTiers.Tier.DOG, dog_pos, true)
	if tier == PoliceTiers.Tier.RIOT:
		_rebalance_riot_formation()

	police_spawned.emit(unit, tier)
	police_count_changed.emit(_active_police.size())
	return unit


func _on_unit_killed(police: Police, tier: int, world_pos: Vector3) -> void:
	var idx: int = _active_police.find(police)
	if idx != -1:
		_active_police.remove_at(idx)
	if tier == PoliceTiers.Tier.RIOT:
		_rebalance_riot_formation()
	police_killed.emit(police, tier, world_pos)
	police_count_changed.emit(_active_police.size())


func _rebalance_riot_formation() -> void:
	var riots: Array[Police] = []
	for p: Police in _active_police:
		if is_instance_valid(p) and not p.is_dead() and p.tier == PoliceTiers.Tier.RIOT:
			riots.append(p)
	var n: int = riots.size()
	for i: int in range(n):
		riots[i].formation_offset = float(i) - float(n - 1) * 0.5


func _connect_unit_ability_signals(unit: Police, t: int) -> void:
	if t == PoliceTiers.Tier.PATROL:
		unit.patrol_net_aim_started.connect(_on_unit_patrol_net_aim_started)
		unit.patrol_net_fired.connect(_on_unit_patrol_net_fired)
	elif t == PoliceTiers.Tier.SWAT:
		unit.swat_aim_started.connect(_on_unit_swat_aim_started)
		unit.swat_molotov_thrown.connect(_on_unit_swat_molotov_thrown)
	elif t == PoliceTiers.Tier.RIOT:
		unit.riot_shield_blocked.connect(_on_unit_riot_shield_blocked)
		unit.riot_shield_countered.connect(_on_unit_riot_shield_countered)
	elif t == PoliceTiers.Tier.DOG:
		unit.dog_pounce_telegraphed.connect(_on_unit_dog_pounce_telegraphed)
		unit.dog_pounce_hit.connect(_on_unit_dog_pounce_hit)
		unit.dog_transformed_muscle.connect(_on_unit_dog_transformed_muscle)


func _on_unit_swat_aim_started(police: Police) -> void:
	swat_aim_started.emit(police)


func _on_unit_riot_shield_blocked(police: Police, attacker_pos: Vector3) -> void:
	riot_shield_blocked.emit(police, attacker_pos)


func _on_unit_riot_shield_countered(police: Police, attacker_pos: Vector3, damage: int) -> void:
	riot_shield_countered.emit(police, attacker_pos, damage)


func _on_unit_patrol_net_aim_started(police: Police) -> void:
	patrol_net_aim_started.emit(police)


func _on_unit_patrol_net_fired(police: Police, projectile: Node3D) -> void:
	patrol_net_fired.emit(police, projectile)


func _on_unit_swat_molotov_thrown(police: Police, target_pos: Vector3) -> void:
	swat_molotov_thrown.emit(police, target_pos)


func _on_unit_dog_pounce_telegraphed(police: Police, landing_pos: Vector3) -> void:
	dog_pounce_telegraphed.emit(police, landing_pos)


func _on_unit_dog_pounce_hit(police: Police) -> void:
	dog_pounce_hit.emit(police)


func _on_unit_dog_transformed_muscle(police: Police) -> void:
	dog_transformed_muscle.emit(police)


func _on_unit_windup_started(police: Police) -> void:
	police_windup_started.emit(police)


func _on_unit_super_armor_entered(police: Police, tier: int) -> void:
	police_super_armor_entered.emit(police, tier)


func _roll_heavy(lv: int) -> void:
	if lv >= Tuning.HEAVY_TANK_LV and randf() < Tuning.HEAVY_CHANCE:
		_spawn_tank(true)
	if lv >= Tuning.HEAVY_HELI_LV and randf() < Tuning.HEAVY_CHANCE:
		_spawn_helicopter(true)


func _heavy_full(group: StringName) -> bool:
	var alive := 0
	for unit in get_tree().get_nodes_in_group(group):
		if unit.get_meta("reinforcement", false) and not unit.is_destroyed():
			alive += 1
	return alive >= Tuning.HEAVY_CAP


func _spawn_tank(regular: bool = false) -> void:
	if _caught_active or RunState.run_ended or not is_instance_valid(_police_layer):
		return
	if (regular and _heavy_full("tanks")) or (not regular and get_active_tank() != null):
		return

	var spot: Dictionary = _pick_road_spot(30.0, 44.0)
	var start_pos: Vector3 = spot["stop_pos"] if not spot.is_empty() else _make_fallback_spawn_pos()
	start_pos.y = Tuning.BLOCK_ROAD_Y
	var ppos: Vector3 = _player.global_position if is_instance_valid(_player) else Vector3.ZERO
	var to_player := Vector3(ppos.x - start_pos.x, 0.0, ppos.z - start_pos.z)
	var init_yaw: float = atan2(to_player.x, to_player.z) if to_player.length_squared() > 0.01 else 0.0
	if not regular:
		_tank_spawn_count += 1
	var extra_lv: int = maxi(0, Investigation.wanted_level - Tuning.WANTED_BOSS_TANK_LEVEL)
	var level_mult := (1.0 + float(extra_lv) * Tuning.BOSS_HP_SCALE_PER_LEVEL)
	var repeat_mult := pow(Tuning.BOSS_HP_REPEAT_MULT, float(maxi(0, _tank_spawn_count - 1)))
	var hp_mult := level_mult * repeat_mult
	if not regular:
		hp_mult = float(Investigation.boss_hp("装甲车", Tuning.TANK_MAX_HP, level_mult, repeat_mult)) / Tuning.TANK_MAX_HP

	var tank: ArmoredTank = ArmoredTankScript.new() as ArmoredTank
	tank.set_meta("reinforcement", regular)
	tank.name = "ArmoredTank_%d" % Time.get_ticks_msec()
	_police_layer.add_child(tank)
	tank.setup(_player, _city_bounds, start_pos, init_yaw, hp_mult)
	tank.wall_breached.connect(_on_tank_breached_wall)
	tank.shell_warning_started.connect(_on_tank_shell_warning)
	tank.destroyed.connect(_on_tank_destroyed)
	if regular:
		return
	_active_tank = tank

	SFX.play("siren")
	FX.add_trauma(0.45)
	if is_instance_valid(_player):
		FX.spawn_popup(_player.global_position + Vector3(0.0, 2.35, 0.0), "BOSS 警告! 装甲车进场!", true, Palette.TANK_WARNING_RED)
	tank_spawned.emit(tank)
	police_count_changed.emit(_active_police.size())


func _on_tank_breached_wall(tank: ArmoredTank, pos: Vector3) -> void:
	tank_breached_wall.emit(tank, pos)


func _on_tank_shell_warning(tank: ArmoredTank, target_pos: Vector3) -> void:
	tank_shell_warning.emit(tank, target_pos)


func _on_tank_destroyed(tank: ArmoredTank, pos: Vector3) -> void:
	if tank.get_meta("reinforcement", false):
		get_tree().create_timer(Tuning.HEAVY_WRECK_SEC, false).timeout.connect(tank.queue_free)
		return
	tank_destroyed.emit(tank, pos)
	police_count_changed.emit(_active_police.size())


func _spawn_helicopter(regular: bool = false) -> void:
	if _caught_active or RunState.run_ended or not is_instance_valid(_police_layer):
		return
	if (regular and _heavy_full("helicopters")) or (not regular and get_active_helicopter() != null):
		return

	var spot: Dictionary = _pick_road_spot(32.0, 44.0)
	var ground_pt: Vector3 = spot["stop_pos"] if not spot.is_empty() else _make_fallback_spawn_pos()
	var start_pos := Vector3(ground_pt.x, Tuning.HELI_HOVER_HEIGHT, ground_pt.z)
	if not regular:
		_heli_spawn_count += 1
	var extra_lv: int = maxi(0, Investigation.wanted_level - Tuning.WANTED_BOSS_HELI_LEVEL)
	var level_mult := (1.0 + float(extra_lv) * Tuning.BOSS_HP_SCALE_PER_LEVEL)
	var repeat_mult := pow(Tuning.BOSS_HP_REPEAT_MULT, float(maxi(0, _heli_spawn_count - 1)))
	var hp_mult := level_mult * repeat_mult
	if not regular:
		hp_mult = float(Investigation.boss_hp("直升机", Tuning.HELI_MAX_HP, level_mult, repeat_mult)) / Tuning.HELI_MAX_HP
		if StageRun.active:
			hp_mult *= 0.5 # 飞在天上近战够不着，血别太厚

	var heli: PoliceHelicopter = HelicopterScript.new() as PoliceHelicopter
	heli.set_meta("reinforcement", regular)
	heli.name = "PoliceHelicopter_%d" % Time.get_ticks_msec()
	_police_layer.add_child(heli)
	heli.setup(_player, _world, _city_bounds, start_pos, hp_mult)
	heli.searchlight_spotted.connect(_on_heli_searchlight_spotted)
	heli.damaged.connect(_on_heli_damaged)
	heli.crashed.connect(_on_heli_crashed)
	if regular:
		return
	_active_heli = heli

	SFX.play("siren")
	if is_instance_valid(_player):
		FX.spawn_popup(_player.global_position + Vector3(0.0, 2.4, 0.0), "BOSS 警告! 警用直升机到场!", true, Palette.HELI_SEARCHLIGHT_ALERT)
	heli_spawned.emit(heli)
	police_count_changed.emit(_active_police.size())


func _on_heli_searchlight_spotted(heli: PoliceHelicopter, player_pos: Vector3) -> void:
	heli_searchlight_spotted.emit(heli, player_pos)


func _on_heli_damaged(heli: PoliceHelicopter, amount: int, source: String) -> void:
	heli_damaged.emit(heli, amount, source)


func _on_heli_crashed(heli: PoliceHelicopter, crash_pos: Vector3) -> void:
	if heli.get_meta("reinforcement", false):
		get_tree().create_timer(Tuning.HEAVY_WRECK_SEC, false).timeout.connect(heli.queue_free)
		return
	heli_crashed.emit(heli, crash_pos)
	police_count_changed.emit(_active_police.size())


func force_spawn_mech() -> PoliceMech:
	return _spawn_mech(true)


func _pick_mech_drop_pos() -> Vector3:
	var ppos: Vector3 = _player.global_position if is_instance_valid(_player) else Vector3.ZERO
	var buildings: Array = []
	if is_instance_valid(_world) and _world.has_method("get_buildings_info"):
		buildings = _world.call("get_buildings_info") as Array
	elif is_instance_valid(_world):
		var b_v: Variant = _world.get(&"_buildings")
		if b_v is Array:
			buildings = b_v as Array

	# 在玩家附近 5.5~8.5m 挑一个开阔、避开建筑中心的落点（优先偏前方/街道）
	var candidate_offsets: Array[Vector3] = [
		Vector3(0.0, 0.0, -6.5),
		Vector3(6.5, 0.0, -3.0),
		Vector3(-6.5, 0.0, -3.0),
		Vector3(0.0, 0.0, 6.5),
		Vector3(7.0, 0.0, 0.0),
		Vector3(-7.0, 0.0, 0.0),
		Vector3(4.5, 0.0, 4.5),
		Vector3(-4.5, 0.0, -4.5),
	]
	for off: Vector3 in candidate_offsets:
		var cand := Vector3(
			clampf(ppos.x + off.x, _city_bounds.position.x + 6.0, _city_bounds.end.x - 6.0),
			Tuning.BLOCK_ROAD_Y,
			clampf(ppos.z + off.z, _city_bounds.position.y + 6.0, _city_bounds.end.y - 6.0)
		)
		var inside_building: bool = false
		for b_var: Variant in buildings:
			if b_var is Dictionary:
				var wb_v: Variant = (b_var as Dictionary).get("world_bounds")
				if wb_v is Rect2:
					var wb: Rect2 = (wb_v as Rect2).grow(2.2)
					if wb.has_point(Vector2(cand.x, cand.z)):
						inside_building = true
						break
		if not inside_building:
			cand.y = FX.sample_ground_y(cand, Tuning.BLOCK_ROAD_Y)
			return cand

	var fallback := Vector3(
		clampf(ppos.x, _city_bounds.position.x + 6.0, _city_bounds.end.x - 6.0),
		Tuning.BLOCK_ROAD_Y,
		clampf(ppos.z - 5.5, _city_bounds.position.y + 6.0, _city_bounds.end.y - 6.0)
	)
	fallback.y = FX.sample_ground_y(fallback, Tuning.BLOCK_ROAD_Y)
	return fallback


func _spawn_mech(force_override: bool = false) -> PoliceMech:
	if _caught_active or RunState.run_ended or not is_instance_valid(_police_layer):
		return null
	if get_active_mech() != null:
		return get_active_mech()
	if _mech_spawned_once and not force_override:
		return null

	_mech_spawned_once = true
	var drop_pos: Vector3 = _pick_mech_drop_pos()

	var mech: PoliceMech = PoliceMechScript.new() as PoliceMech
	mech.name = "PoliceMech_%d" % Time.get_ticks_msec()
	_police_layer.add_child(mech)
	mech.setup(_player, _world, _city_bounds, drop_pos + Vector3(0.0, Tuning.MECH_DROP_CARRY_HEIGHT + 4.0, 0.0), true)
	mech.max_hp = Investigation.boss_hp("机甲", Tuning.MECH_MAX_HP, 1.0, pow(Tuning.BOSS_HP_REPEAT_MULT, _mech_count))
	mech.hp = mech.max_hp
	_mech_count += 1
	mech.defeated.connect(_on_mech_defeated)
	_active_mech = mech

	var dropship: MechDropship = MechDropshipScript.new() as MechDropship
	dropship.name = "MechDropship_%d" % Time.get_ticks_msec()
	_police_layer.add_child(dropship)
	dropship.setup(mech, drop_pos)
	_active_mech_dropship = dropship

	SFX.play("siren", 2.0)
	FX.add_trauma(0.45)
	if is_instance_valid(_news_director) and _news_director.has_method("on_mech_drop_started"):
		_news_director.call("on_mech_drop_started")
	mech_drop_started.emit(dropship, mech, drop_pos)
	mech_spawned.emit(mech)
	police_count_changed.emit(_active_police.size())
	print("[PoliceDirector] 警用机甲空投启动 | 落点=%s" % str(drop_pos.snapped(Vector3(0.1, 0.1, 0.1))))
	return mech


func _on_mech_defeated(mech: PoliceMech, pos: Vector3) -> void:
	if _active_mech == mech:
		_active_mech = null
	mech_defeated.emit(mech, pos)
	police_count_changed.emit(_active_police.size())


func _prune_list() -> void:
	for i: int in range(_active_police.size() - 1, -1, -1):
		if not is_instance_valid(_active_police[i]) or _active_police[i].is_dead():
			_active_police.remove_at(i)
