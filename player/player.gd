class_name Player
extends CharacterBody3D

# 3D 玩家控制：WASD 相对镜头惯性移动、鼠标射线地面瞄准、3D 球棒挥击、3D 发光弧形挥痕、前冲与命中反推

const PlayerSpriteScript = preload("res://player/player_sprite.gd")
const WallPanelScript = preload("res://world/wall_panel.gd")
const BombScript = preload("res://bombs/bomb.gd")
const WeaponProjectileScript = preload("res://weapons/weapon_projectile.gd")
const DodgeDecoyScript = preload("res://player/dodge_decoy.gd")
const DodgeFirePatchScript = preload("res://player/dodge_fire_patch.gd")
const PlayerVehicleScript = preload("res://player/player_vehicle.gd")
const MemeRuntimeScript = preload("res://game/meme_runtime.gd")
const SkillRunnerScript = preload("res://player/skills/skill_runner.gd")
const WeaponModsScript = preload("res://player/upgrades/weapon_mods.gd")
const GadgetWeaponsScript = preload("res://weapons/gadget_weapons.gd")
const HeroLinesScript = preload("res://player/hero_lines.gd")

signal hp_changed(current_hp: int, max_hp: int)
signal bombs_changed(current_bombs: int, max_bombs_val: int)
signal bomb_thrown(bomb: Node3D)
signal bomb_dropped(bomb: Node3D)
signal bomb_jump_started(start_dist: float, self_damage: int)
signal bomb_jump_apex(apex_pos: Vector3, apex_height: float)
signal bomb_jump_landed(stats: Dictionary)
signal player_hurt(damage: int, source_pos: Vector3, is_paralyzed: bool)
signal player_damaged_by(source_key: String, damage: int)
signal player_netted(duration: float)
signal riot_counter_hit(police: Node3D, damage: int)
signal player_caught()
signal police_hit(police: Node3D)
signal dash_started(dash_dir: Vector3)
signal dash_bonked_wall(wall_pos: Vector3)
signal dash_charges_changed(current_charges: int, max_charges: int)
signal perfect_dodge_triggered(world_pos: Vector3, streak: int)
signal fish_crit_triggered(world_pos: Vector3, dmg: int)
signal projectile_parried(projectile: Node3D, is_perfect: bool)
signal weapon_attacked(weapon_id: String, evolved: bool)
signal attack_deflected()

static var _auto_weapon_tex_cache: Dictionary = {}

# 供 tools/autoplay.gd 接管输入与结算锁定的接口
var external_control: bool = false
var external_move_dir: Vector3 = Vector3.ZERO
var external_aim_pos: Vector3 = Vector3.ZERO
var external_attack: bool = false
var external_dash: bool = false
var external_throw_bomb: bool = false
var external_drop_bomb: bool = false
var external_bomb_target: Vector3 = Vector3.ZERO
var external_interact: bool = false
var external_skill_slot: int = -1
var input_locked: bool = false

# 玩家开车控制器与跳车翻滚状态
var _vehicle_ctrl: PlayerVehicleScript = null
var _e_key_was_down: bool = false
var _bail_roll_timer: float = 0.0
var _bail_roll_dir: Vector3 = Vector3.ZERO
var _bail_roll_ghost_timer: float = 0.0

var max_hp: int = 100
var hp: int = 100
var max_bombs: int = 5
var bomb_count: int = 3
var bomb_self_damage_mult: float = 1.0 # 未来防炸道具免伤接口（0.0 = 完全免疫自伤）
var dash_count: int = 0
var perfect_dodge_count: int = 0
var dash_kill_count: int = 0
var last_damage_source: String = ""

var _aim_dir: Vector3 = Vector3(0.0, 0.0, -1.0)
var _aim_world_pos: Vector3 = Vector3(0.0, 0.0, -2.0)
var _aim_yaw: float = 0.0
var _swing_cooldown: float = 0.0
var _swing_arc_timer: float = 0.0
var _swing_arc_yaw: float = 0.0
var _swing_arc_gold: bool = false
var _bat_anim_timer: float = 0.0
var _swing_dir_sign: float = 1.0 # 每次挥击左右交替

var _lunge_timer: float = 0.0
var _lunge_dir: Vector3 = Vector3(0.0, 0.0, -1.0)
var _recoil_timer: float = 0.0

# 冲撞（空格）状态
var _dash_timer: float = 0.0
var _dash_cooldown: float = 0.0
var _dash_dir: Vector3 = Vector3(0.0, 0.0, -1.0)
var _dash_iframe_timer: float = 0.0
var _dash_ghost_timer: float = 0.0
var _dash_ghosts_left: int = 0
var _dash_hit_ids: Dictionary = {}
var _dash_key_was_down: bool = false
var _dash_buffer_timer: float = 0.0
var _wall_stun_timer: float = 0.0
var _wall_bounce_timer: float = 0.0
var _wall_bounce_dir: Vector3 = Vector3.ZERO

# 平衡 1：完美闪避与反击窗口状态
var _perfect_dodge_window_timer: float = 0.0
var _perfect_dodge_triggered_this_dash: bool = false
var _perfect_dodge_internal_cd: float = 0.0
var _perfect_dodge_streak: int = 0
var _perfect_dodge_streak_timer: float = 0.0
var _counter_buff_timer: float = 0.0
var _dash_start_pos: Vector3 = Vector3.ZERO
var _dash_start_sprite_pos: Vector3 = Vector3.ZERO
var _dash_start_ghost_tex: ImageTexture = null
var _last_real_usec: int = 0

# 平衡 2：闪避技能树运行时状态（充能、铁肩连栈/泥头车、幻影居合/超频、机动火带/空闪）
var _dash_charges: int = 1
var _dash_max_charges: int = 1
var _dash_charge_timer: float = 0.0
var _dash_current_duration: float = 0.22
var _dash_current_distance: float = 4.2
var _dash_chain_count: int = 0
var _dash_chain_window: float = 0.0
var _mobility_speed_buff_timer: float = 0.0
var _dash_fire_dist_accum: float = 0.0
var _last_dash_pos: Vector3 = Vector3.ZERO
var _air_dash_used_this_jump: bool = false
var _air_dash_timer: float = 0.0
var _air_dash_dir: Vector3 = Vector3.ZERO
var _air_dash_ghost_timer: float = 0.0
var _dash_iron_t4_stacks: int = 0
var _dash_iron_t4_refund_accum: float = 0.0
var _iron_t5_dash_counter: int = 0
var _dash_is_truck: bool = false
var _dash_truck_wave_timer: float = 0.0
var _iaido_slash_timer: float = 0.0
var _overclock_timer: float = 0.0
var _overclock_fx_timer: float = 0.0
var _in_overclock_echo: bool = false

var _hurt_iframe_timer: float = 0.0
var _hurt_knock_timer: float = 0.0
var _hurt_knock_dir: Vector3 = Vector3.ZERO
var _ext_knock_timer: float = 0.0
var _ext_knock_speed: float = 0.0
var _ext_knock_dir: Vector3 = Vector3.ZERO
var _paralyze_timer: float = 0.0
var _paralyze_spark_timer: float = 0.0
var _net_lock_timer: float = 0.0
var _net_spark_timer: float = 0.0
var _net_block_popup_cd: float = 0.0
var _net_cage_root: Node3D = null
var _net_cage_label: Label3D = null
var _slow_timer: float = 0.0
var _slow_mult: float = 1.0
var _terrain_slow_mult: float = 1.0
# 警察兵种第二批状态：罚单 debuff、催泪弹毒雾、高压水柱推力与湿地打滑
var _traffic_tickets: Array[Dictionary] = [] # 每项 {"issuer_id": int, "deducted": int}
var _ticket_tick_timer: float = 0.0
var _tear_gas_timer: float = 0.0
var _tear_gas_vignette: float = 0.0
var _water_push_vel: Vector3 = Vector3.ZERO
var _water_push_timer: float = 0.0
var _on_wet_floor: bool = false
var _weapon_silence_timer: float = 0.0
var _weapon_silence_popup_cd: float = 0.0
var _sage_box_key_down: bool = false
var _sage_hit_counter: int = 0
var _sage_euler_cd: float = 0.0
var _sage_schrodinger_cd: float = 0.0
var _is_caught: bool = false

var _char_sprite: PlayerSpriteScript = null
var _slash_arc: SlashArc = null

# M3-2 炸弹与炸弹跳空中状态
var _bomb_throw_cd: float = 0.0
var _bomb_drop_cd: float = 0.0
var _rmb_was_down: bool = false
var _q_was_down: bool = false
var _last_move_dir: Vector3 = Vector3(0.0, 0.0, -1.0)

var _airborne: bool = false
var _air_vel_xz: Vector3 = Vector3.ZERO
var _air_launch_speed: float = 0.0
var _air_time: float = 0.0
var _air_wind_sfx_timer: float = 0.0
var _air_prev_vel_y: float = 0.0
var _air_apex_emitted: bool = false
var _jump_start_pos: Vector3 = Vector3.ZERO
var _jump_start_dist: float = 0.0
var _jump_max_height: float = 0.0
var _jump_self_damage: int = 0
var _landing_marker: MeshInstance3D = null

# M3-3 道具与逆位诅咒运行时冷却
var _eye_for_eye_cd: float = 0.0
var _dash_detonate_cd: float = 0.0
var _police_touch_gold_cd: float = 0.0

# M4-3 多武器系统运行时状态（12 把武器、近战轮换、自动漂浮图标与进化特效）
var _weapon_cooldowns: Dictionary = {} # weapon_id -> float
var _weapon_cd_max: Dictionary = {} # weapon_id -> float
var _melee_cycle_idx: int = 0
var _active_melee_id: String = "bat"
var _active_melee_evolved: bool = false
var _swing_arc_color: Color = Palette.UI_TEXT
var _swing_arc_scale: float = 1.0
var _swing_arc_full_circle: bool = false
var _swing_arc_duration: float = 0.20
var _swing_arc_kind: String = "slash_light"
var _swing_arc_evolved: bool = false
var _swing_arc_dir: Vector3 = Vector3(0.0, 0.0, -1.0)

var _sledge_swing_count: int = 0
var _chainsaw_burst_timer: float = 0.0
var _chainsaw_spin_time: float = 0.0
var _chainsaw_dash_tick: float = 0.0
var _flail_combo_stacks: int = 0
var _flail_combo_timer: float = 0.0
var _shotgun_shot_count: int = 0
var _fish_hit_counter: int = 0
var _god_pan_shield: bool = false
var _guard_label: String = "神锅挡伤! 铛!"

var _auto_orbit_root: Node3D = null
var _auto_orbit_items: Array[Dictionary] = []
var _auto_orbit_phase: float = 0.0
var _meme_runtime: MemeRuntime = null
var _skill_runner: SkillRunner = null
var _weapon_mods: WeaponMods = null
var _gadgets: GadgetWeapons = null
var _dash_styles: DashStyles = null
var _move_dir_now: Vector3 = Vector3.ZERO # 这一帧玩家想往哪走
var _rocket_shots: int = 0
var _arcana: ArcanaRuntime = null
var _arc_hit_mult: float = 1.0 # 这一击的塔罗伤害倍率（隐士背刺）
var _fate: FateRuntime = null
var _hero_lines: HeroLines = null
var _f_key_was_down: bool = false
var _c_key_was_down: bool = false


func _ready() -> void:
	add_to_group(&"player")
	_last_real_usec = Time.get_ticks_usec()
	max_hp = Tuning.PLAYER_MAX_HP
	hp = max_hp
	max_bombs = Tuning.BOMB_MAX_COUNT
	bomb_count = mini(Tuning.BOMB_START_COUNT, max_bombs)
	# 碰撞层：玩家第 2 层（2），与世界（1）、家具（4）、警察（32）碰撞，忽略碎块（8）
	collision_layer = 2
	collision_mask = 1 | 4 | 32

	_char_sprite = PlayerSpriteScript.new()
	_char_sprite.name = "CharacterSprite"
	add_child(_char_sprite)
	_char_sprite.enable_dash_ready_ring()
	_char_sprite.enable_occlusion_silhouette()
	_char_sprite.set_held_weapon(_active_melee_id, _active_melee_evolved)

	_aim_world_pos = global_position + _aim_dir * 2.0
	_build_3d_swing_arc()
	_build_landing_marker()
	_build_net_cage_visuals()
	_build_auto_weapon_orbit_root()
	_vehicle_ctrl = PlayerVehicleScript.new()
	_vehicle_ctrl.name = "PlayerVehicle"
	add_child(_vehicle_ctrl)
	_vehicle_ctrl.setup(self)
	_meme_runtime = MemeRuntimeScript.new()
	_meme_runtime.name = "MemeRuntime"
	add_child(_meme_runtime)
	_meme_runtime.setup(self)
	_skill_runner = SkillRunnerScript.new()
	_skill_runner.name = "SkillRunner"
	_skill_runner.setup(self)
	add_child(_skill_runner)
	_weapon_mods = WeaponModsScript.new()
	_weapon_mods.name = "WeaponMods"
	add_child(_weapon_mods)
	_weapon_mods.setup(self)
	_dash_styles = DashStyles.new(self)
	_gadgets = GadgetWeaponsScript.new()
	_gadgets.name = "GadgetWeapons"
	add_child(_gadgets)
	_gadgets.setup(self)
	_arcana = ArcanaRuntime.new()
	_arcana.name = "ArcanaRuntime"
	add_child(_arcana)
	_arcana.setup(self)
	_fate = FateRuntime.new()
	_fate.name = "FateRuntime"
	add_child(_fate)
	_fate.setup(self)
	_hero_lines = HeroLinesScript.new()
	_hero_lines.name = "HeroLines"
	_hero_lines.setup(self)
	add_child(_hero_lines)
	hp_changed.emit(hp, max_hp)
	bombs_changed.emit(bomb_count, max_bombs)
	if RunState.build != null:
		if not RunState.build.item_acquired.is_connected(_on_item_acquired):
			RunState.build.item_acquired.connect(_on_item_acquired)
		if not RunState.build.weapons_changed.is_connected(_on_weapons_changed):
			RunState.build.weapons_changed.connect(_on_weapons_changed)
		if not RunState.build.weapon_evolved.is_connected(_on_weapon_evolved):
			RunState.build.weapon_evolved.connect(_on_weapon_evolved)
		if not RunState.build.dodge_node_acquired.is_connected(_on_dodge_node_acquired):
			RunState.build.dodge_node_acquired.connect(_on_dodge_node_acquired)
		if not RunState.build.hero_stat_upgraded.is_connected(_on_hero_stat_upgraded):
			RunState.build.hero_stat_upgraded.connect(_on_hero_stat_upgraded)
	if not RunState.kills_changed.is_connected(_on_run_kills_changed):
		RunState.kills_changed.connect(_on_run_kills_changed)
	if not Investigation.wanted_level_up.is_connected(_on_wanted_level_up):
		Investigation.wanted_level_up.connect(_on_wanted_level_up)
	_sync_dash_max_charges(true)
	_sync_weapons_visuals()


func _exit_tree() -> void:
	if Investigation.wanted_level_up.is_connected(_on_wanted_level_up):
		Investigation.wanted_level_up.disconnect(_on_wanted_level_up)
	if RunState.kills_changed.is_connected(_on_run_kills_changed):
		RunState.kills_changed.disconnect(_on_run_kills_changed)
	if RunState.build != null:
		if RunState.build.item_acquired.is_connected(_on_item_acquired):
			RunState.build.item_acquired.disconnect(_on_item_acquired)
		if RunState.build.weapons_changed.is_connected(_on_weapons_changed):
			RunState.build.weapons_changed.disconnect(_on_weapons_changed)
		if RunState.build.weapon_evolved.is_connected(_on_weapon_evolved):
			RunState.build.weapon_evolved.disconnect(_on_weapon_evolved)
		if RunState.build.dodge_node_acquired.is_connected(_on_dodge_node_acquired):
			RunState.build.dodge_node_acquired.disconnect(_on_dodge_node_acquired)
		if RunState.build.hero_stat_upgraded.is_connected(_on_hero_stat_upgraded):
			RunState.build.hero_stat_upgraded.disconnect(_on_hero_stat_upgraded)


func _on_wanted_level_up(_new_level: int) -> void:
	if _is_caught or RunState.run_ended:
		return
	var old_max: int = max_hp
	var old_hp: int = hp
	var factor := RunState.build.hp_bonus_mult() if RunState.build != null else 1.0
	max_hp = roundi(mini(Tuning.PLAYER_MAX_HP_CAP, roundi(max_hp / factor) + Tuning.PLAYER_HP_PER_WANTED_LEVEL) * factor)
	hp = mini(max_hp, hp + Tuning.PLAYER_HEAL_ON_LEVEL_UP)
	hp_changed.emit(hp, max_hp)
	var max_gained: int = max_hp - old_max
	var hp_gained: int = hp - old_hp
	if max_gained > 0 or hp_gained > 0:
		if _char_sprite != null:
			_char_sprite.trigger_flash(Palette.MEDKIT_CROSS, 0.50)
		var txt: String = "HP上限+%d  +%dHP" % [max_gained, hp_gained] if max_gained > 0 else "升级回血 +%dHP" % hp_gained
		FX.spawn_popup(global_position + Vector3(0.0, 1.85, 0.0), txt, false, Palette.MEDKIT_CROSS)


func _on_item_acquired(item_id: String, _item_def: Dictionary) -> void:
	if item_id == "knee_pads":
		var factor := RunState.build.hp_bonus_mult()
		var base_hp := roundi(max_hp / (factor - Tuning.BUFF_HP))
		max_hp = roundi(base_hp * factor)
		hp = mini(max_hp, hp + roundi(base_hp * Tuning.BUFF_HP))
		hp_changed.emit(hp, max_hp)
		RunState.build.notify_item_triggered(item_id, global_position)
	elif item_id == "ammo_pouch":
		increase_max_bombs(Tuning.ITEM_AMMO_POUCH_MAX_ADD, Tuning.ITEM_AMMO_POUCH_IMMEDIATE_ADD)
		RunState.build.notify_item_triggered("ammo_pouch", global_position)


func _on_dodge_node_acquired(node_id: String, _node_def: Dictionary) -> void:
	_sync_dash_max_charges(true)
	if node_id == "mobility_t1" or node_id == "mobility_t5":
		FX.spawn_popup(global_position + Vector3(0.0, 2.0, 0.0), "闪避充能上限 %d!" % _dash_max_charges, false, Palette.DODGE_BRANCH_MOBILITY)


func _on_run_kills_changed(_total_kills: int, _by_type: Dictionary) -> void:
	if _is_caught or RunState.run_ended or RunState.build == null:
		return
	if RunState.build.has_dodge_node("mobility_t5") and _dash_charges < _dash_max_charges:
		if randf() < Tuning.DODGE_MOBILITY_T5_KILL_REFUND_CHANCE:
			if _grant_dash_charge(1):
				FX.spawn_popup(global_position + Vector3(0.0, 2.0, 0.0), "凌波充能 +1!", false, Palette.DODGE_BRANCH_MOBILITY)
				RunState.build.notify_dodge_node_triggered("mobility_t5", global_position)


func record_dash_kill() -> void:
	dash_kill_count += 1


func _has_dodge_node(node_id: String) -> bool:
	return RunState.build != null and RunState.build.has_dodge_node(node_id)


func _get_effective_dash_cooldown() -> float:
	var cd_mult: float = RunState.build.get_dash_cooldown_mult() if RunState.build != null else 1.0
	return maxf(0.15, Tuning.PLAYER_DASH_COOLDOWN * cd_mult)


func _sync_dash_max_charges(grant_delta: bool = false) -> void:
	var new_max: int = 1
	if _has_dodge_node("mobility_t5"):
		new_max = Tuning.DODGE_MOBILITY_T5_MAX_CHARGES
	elif _has_dodge_node("mobility_t1"):
		new_max = Tuning.DODGE_MOBILITY_T1_MAX_CHARGES
	if new_max > _dash_max_charges and grant_delta:
		_dash_charges = mini(new_max, _dash_charges + (new_max - _dash_max_charges))
	_dash_max_charges = new_max
	_dash_charges = clampi(_dash_charges, 0, _dash_max_charges)
	if _dash_charges >= _dash_max_charges:
		_dash_charge_timer = 0.0
	_dash_cooldown = 0.0 if _dash_charges > 0 else _dash_charge_timer
	dash_charges_changed.emit(_dash_charges, _dash_max_charges)


func _grant_dash_charge(amount: int = 1) -> bool:
	if amount <= 0 or _dash_charges >= _dash_max_charges:
		return false
	_dash_charges = mini(_dash_max_charges, _dash_charges + amount)
	if _dash_charges >= _dash_max_charges:
		_dash_charge_timer = 0.0
	_dash_cooldown = 0.0 if _dash_charges > 0 else _dash_charge_timer
	if _char_sprite != null and not _is_caught and not RunState.run_ended:
		_char_sprite.trigger_dash_ready_pulse()
	dash_charges_changed.emit(_dash_charges, _dash_max_charges)
	return true


func _refund_dash_cooldown_ratio(ratio: float) -> void:
	if ratio <= 0.0 or _dash_charges >= _dash_max_charges:
		return
	var eff_cd: float = _get_effective_dash_cooldown()
	var refund_sec: float = eff_cd * ratio
	_dash_charge_timer -= refund_sec
	var granted_any: bool = false
	while _dash_charge_timer <= 0.0 and _dash_charges < _dash_max_charges:
		_dash_charges += 1
		granted_any = true
		if _dash_charges < _dash_max_charges:
			_dash_charge_timer += eff_cd
		else:
			_dash_charge_timer = 0.0
	_dash_cooldown = 0.0 if _dash_charges > 0 else _dash_charge_timer
	if granted_any:
		if _char_sprite != null and not _is_caught and not RunState.run_ended:
			_char_sprite.trigger_dash_ready_pulse()
		dash_charges_changed.emit(_dash_charges, _dash_max_charges)


func get_dash_charges() -> int:
	return _dash_charges


func get_max_dash_charges() -> int:
	return _dash_max_charges


func get_dash_charge_fill_ratio() -> float:
	if _dash_charges >= _dash_max_charges:
		return 1.0
	var eff_cd: float = _get_effective_dash_cooldown()
	return clampf(1.0 - (_dash_charge_timer / maxf(eff_cd, 0.05)), 0.0, 1.0)


func is_overclock_active() -> bool:
	return _overclock_timer > 0.0


func increase_max_bombs(add_max: int, add_now: int) -> void:
	max_bombs += maxi(0, add_max)
	bomb_count = mini(max_bombs, bomb_count + maxi(0, add_now))
	bombs_changed.emit(bomb_count, max_bombs)
	FX.spawn_popup(global_position + Vector3(0.0, 1.85, 0.0), "炸弹上限 +%d  +%d颗" % [add_max, add_now], false, Palette.EXPLOSION_SHOCKWAVE)


func on_police_contact(police_pos: Vector3) -> void:
	if _is_caught or RunState.run_ended or _police_touch_gold_cd > 0.0 or _airborne:
		return
	if RunState.build == null:
		return
	var loss: int = RunState.build.get_police_touch_gold_loss()
	if loss <= 0:
		return
	_police_touch_gold_cd = Tuning.CURSE_POLICE_TOUCH_COOLDOWN
	var spent: int = RunState.spend_cash(loss)
	if spent > 0:
		FX.spawn_popup(global_position + Vector3(0.0, 1.9, 0.0), "-¥%d" % spent, true, Palette.TAROT_REVERSED_RED)
		FX.spawn_sparks((global_position + police_pos) * 0.5 + Vector3(0.0, 0.8, 0.0), Vector3.UP, 10, Palette.COIN)


func is_airborne() -> bool:
	return _airborne


func get_meme_runtime() -> MemeRuntime:
	return _meme_runtime


func get_arcana_runtime() -> ArcanaRuntime:
	return _arcana


func get_weapon_mods() -> WeaponMods:
	return _weapon_mods


## 挡一下的护盾（神锅、马桶搋的「当盾牌」共用，不叠加）
func has_guard_shield() -> bool:
	return _god_pan_shield


func give_guard_shield(label: String) -> void:
	_god_pan_shield = true
	_guard_label = "挡住了! 铛!"
	if _char_sprite != null:
		_char_sprite.set_god_pan_shield(true)
	FX.spawn_popup(global_position + Vector3(0.0, 2.25, 0.0), label, false, Palette.WEAPON_EVOLVED_GOLD)


## 手边有没有能上的车（手机的上车按钮用）
func near_car() -> bool:
	return _vehicle_ctrl != null and _vehicle_ctrl.has_prompt()


func get_dash_styles() -> DashStyles:
	return _dash_styles


func get_gadgets() -> GadgetWeapons:
	return _gadgets


## 椅子飞回手里（岔路「接住」）：马上就能再扔
func catch_weapon(weapon_id: String) -> void:
	_weapon_cooldowns[weapon_id] = minf(float(_weapon_cooldowns.get(weapon_id, 0.0)), 0.05)


func get_skill_runner() -> SkillRunner:
	return _skill_runner


func get_hero_lines() -> HeroLines:
	return _hero_lines


func try_cast_skill(slot_idx: int) -> bool:
	if not is_instance_valid(_skill_runner):
		return false
	return _skill_runner.try_cast_slot(slot_idx)


func grant_meme_invuln(duration: float) -> void:
	_hurt_iframe_timer = maxf(_hurt_iframe_timer, duration)


func _on_hero_stat_upgraded(stat_id: String, new_level: int, _is_auto: bool) -> void:
	if _is_caught or RunState.run_ended:
		return
	if stat_id == HeroStats.STAT_VITALITY:
		var factor: float = RunState.build.hp_bonus_mult() if RunState.build != null else 1.0
		var add_hp: int = Tuning.STAT_VITALITY_HP_PER_LV
		var max_cap: int = roundi(float(Tuning.PLAYER_MAX_HP_CAP) * factor)
		max_hp = mini(max_cap, max_hp + add_hp)
		if new_level == 5:
			hp = max_hp
		else:
			hp = mini(max_hp, hp + add_hp)
		hp_changed.emit(hp, max_hp)
		if _char_sprite != null:
			_char_sprite.trigger_flash(Palette.MEDKIT_CROSS, 0.45)


func apply_used_card_hp_penalty(penalty: int = 3, min_cap: int = 60) -> int:
	if penalty <= 0:
		return 0
	var old_max: int = max_hp
	var floor_cap: int = mini(old_max, min_cap)
	max_hp = maxi(floor_cap, max_hp - penalty)
	hp = mini(hp, max_hp)
	hp_changed.emit(hp, max_hp)
	return old_max - max_hp


func _try_vitality_lethal_save() -> bool:
	if RunState.build == null or not RunState.build.consume_vitality_lethal_save():
		return false
	hp = 1
	_hurt_iframe_timer = maxf(_hurt_iframe_timer, Tuning.STAT_VITALITY_LV10_IFRAME)
	_paralyze_timer = 0.0
	_net_lock_timer = 0.0
	if _net_cage_root != null:
		_net_cage_root.visible = false
	_slow_timer = 0.0
	_slow_mult = 1.0
	_wall_stun_timer = 0.0
	if _char_sprite != null:
		_char_sprite.set_paralyzed(false)
		_char_sprite.trigger_flash(Palette.WEAPON_EVOLVED_GOLD, 0.85)
	SFX.play("card_slot_full", 1.2)
	FX.spawn_landing_ring(global_position, 3.6)
	FX.spawn_popup(global_position + Vector3(0.0, 2.25, 0.0), "体格坚毅! 留1血无敌!", true, Palette.WEAPON_EVOLVED_GOLD)
	return true


func _try_meme_lethal_save() -> bool:
	if not is_instance_valid(_meme_runtime):
		return false
	var res: Dictionary = _meme_runtime.try_prevent_lethal_damage(max_hp)
	if not bool(res.get("saved", false)):
		return false
	hp = mini(max_hp, maxi(1, int(res.get("new_hp", 1))))
	_hurt_iframe_timer = maxf(_hurt_iframe_timer, float(res.get("iframe", 1.5)))
	_paralyze_timer = 0.0
	_net_lock_timer = 0.0
	if _net_cage_root != null:
		_net_cage_root.visible = false
	_slow_timer = 0.0
	_slow_mult = 1.0
	_wall_stun_timer = 0.0
	if _char_sprite != null:
		_char_sprite.set_paralyzed(false)
	return true


func can_heal() -> bool:
	return hp < roundi(float(max_hp) * FateRuntime.heal_cap()) and not _is_caught and not RunState.run_ended


func heal(amount: int) -> int:
	amount = roundi(amount * StageRun.heal_rule())
	var cap: int = roundi(float(max_hp) * FateRuntime.heal_cap())
	if amount <= 0 or _is_caught or RunState.run_ended or hp >= cap:
		return 0
	var before: int = hp
	hp = mini(cap, hp + amount)
	var gained: int = hp - before
	if gained > 0:
		hp_changed.emit(hp, max_hp)
		if _char_sprite != null:
			_char_sprite.trigger_flash(Palette.MEDKIT_CROSS, 0.55)
	return gained


func can_add_bomb() -> bool:
	return bomb_count < max_bombs


func add_bombs(amount: int) -> int:
	if amount <= 0 or bomb_count >= max_bombs:
		return 0
	var before: int = bomb_count
	bomb_count = mini(max_bombs, bomb_count + amount)
	var added: int = bomb_count - before
	if added > 0:
		bombs_changed.emit(bomb_count, max_bombs)
	return added


func set_bomb_self_damage_mult(mult: float) -> void:
	bomb_self_damage_mult = clampf(mult, 0.0, 2.0)


func set_terrain_slow_mult(mult: float) -> void:
	_terrain_slow_mult = clampf(mult, 0.4, 1.0)


func add_traffic_ticket(issuer_id: int) -> int:
	if _traffic_tickets.size() < Tuning.TROOP_TICKET_MAX_STACKS:
		_traffic_tickets.append({"issuer_id": issuer_id, "deducted": 0})
	return _traffic_tickets.size()


func get_traffic_ticket_summary() -> Dictionary:
	var total_ded: int = 0
	for t: Dictionary in _traffic_tickets:
		total_ded += int(t.get("deducted", 0))
	return {
		"count": _traffic_tickets.size(),
		"total_deducted": total_ded,
	}


func clear_traffic_tickets() -> void:
	_traffic_tickets.clear()
	_ticket_tick_timer = 0.0


func tick_traffic_tickets_step(dt: float) -> int:
	if _traffic_tickets.is_empty() or RunState.run_ended:
		return 0
	_ticket_tick_timer += dt
	var total_spent: int = 0
	while _ticket_tick_timer >= 1.0:
		_ticket_tick_timer -= 1.0
		for t: Dictionary in _traffic_tickets:
			if RunState.cash_on_hand <= 0:
				break
			var raw_fine: int = int(roundf(float(RunState.cash_on_hand) * Tuning.TROOP_TICKET_LOSS_RATE_PER_SEC))
			var fine: int = clampi(raw_fine, Tuning.TROOP_TICKET_MIN_DEDUCT_PER_SEC, Tuning.TROOP_TICKET_MAX_DEDUCT_PER_SEC)
			var actual: int = RunState.spend_cash(fine)
			if actual > 0:
				t["deducted"] = int(t.get("deducted", 0)) + actual
				total_spent += actual
	return total_spent


func refund_traffic_tickets_for(issuer_id: int, popup_pos: Vector3 = Vector3.ZERO) -> int:
	var removed_any: bool = false
	var deducted_sum: int = 0
	for i: int in range(_traffic_tickets.size() - 1, -1, -1):
		var t: Dictionary = _traffic_tickets[i]
		if int(t.get("issuer_id", 0)) == issuer_id:
			deducted_sum += int(t.get("deducted", 0))
			_traffic_tickets.remove_at(i)
			removed_any = true
	if not removed_any:
		return 0
	var refund: int = deducted_sum * Tuning.TROOP_TICKET_REFUND_MULT
	if refund > 0:
		RunState.add_cash(refund)
	var pos_pop: Vector3 = popup_pos if popup_pos.length_squared() > 0.01 else global_position
	SFX.play("card_gold", 0.8)
	FX.spawn_popup(pos_pop + Vector3(0.0, 2.25, 0.0), "罚款退回 ×2！", true, Palette.COIN)
	return refund


func apply_tear_gas_effect(damage: int, source_pos: Vector3) -> void:
	_tear_gas_timer = maxf(_tear_gas_timer, 0.25)
	if damage > 0 and not RunState.run_ended:
		take_damage(damage, source_pos, 0.0, 0.0, 1.0, false, "tear_gas")


func is_in_tear_gas() -> bool:
	return _tear_gas_timer > 0.0


func get_tear_gas_vignette() -> float:
	return _tear_gas_vignette


func apply_water_push(push_vel: Vector3, dur: float = 0.14) -> void:
	_water_push_vel = Vector3(push_vel.x, 0.0, push_vel.z)
	_water_push_timer = maxf(_water_push_timer, dur)


func is_on_wet_floor() -> bool:
	return _on_wet_floor


func get_wet_floor_response_mult() -> float:
	return Tuning.TROOP_WATER_WET_RESPONSE_MULT if _on_wet_floor else 1.0


func eject_from_collapse(damage: int, eject_pos: Vector3, building_center: Vector3) -> void:
	if _is_caught or RunState.run_ended:
		return
	var push := Vector3(eject_pos.x - building_center.x, 0.0, eject_pos.z - building_center.z)
	var push_dir: Vector3 = push.normalized() if push.length_squared() > 0.001 else Vector3(0.0, 0.0, 1.0)
	global_position = Vector3(eject_pos.x, maxf(global_position.y, eject_pos.y), eject_pos.z)
	apply_external_knockback(push_dir, Tuning.COLLAPSE_PLAYER_EJECT_DIST * 0.55, 0.30)

	if damage > 0:
		# 避免在重击无敌帧内被楼塌伤害瞬间叠杀（如装甲车撞穿楼房同时塌房）
		if _hurt_iframe_timer > 0.25:
			return
		hp = maxi(0, hp - damage)
		last_damage_source = "collapse"
		_hurt_iframe_timer = Tuning.PLAYER_HEAVY_HURT_IFRAME
		if _char_sprite != null:
			_char_sprite.play("hurt")
		SFX.play("player_hurt")
		FX.spawn_popup(global_position + Vector3(0.0, 2.1, 0.0), "楼塌砸伤! -%d HP" % damage, true, Palette.STAMP_RED)
		player_damaged_by.emit("collapse", damage)
		if hp <= 0 and (_try_vitality_lethal_save() or _try_meme_lethal_save() or _try_cicada_escape()):
			hp_changed.emit(hp, max_hp)
			player_hurt.emit(damage, building_center, false)
			return
		if hp > 0 and is_instance_valid(_meme_runtime):
			_meme_runtime.check_low_hp_escape(hp, max_hp)
		hp_changed.emit(hp, max_hp)
		player_hurt.emit(damage, building_center, false)
		if hp <= 0:
			if _dash_timer > 0.0:
				_end_dash(false)
			_airborne = false
			if _landing_marker != null:
				_landing_marker.visible = false
			_is_caught = true
			input_locked = true
			_paralyze_timer = 0.0
			_net_lock_timer = 0.0
			if _net_cage_root != null:
				_net_cage_root.visible = false
			_slow_timer = 0.0
			_wall_stun_timer = 0.0
			_wall_bounce_timer = 0.0
			if _char_sprite != null:
				_char_sprite.set_paralyzed(false)
				_char_sprite.set_squashed_flat(true)
			player_caught.emit()


func _build_net_cage_visuals() -> void:
	# 巡警电击网罩身 3D 发光绿色网笼 + 世界空间悬浮提示（不修改 ui/hud.gd）
	_net_cage_root = Node3D.new()
	_net_cage_root.name = "ElectricNetCage"
	_net_cage_root.visible = false
	add_child(_net_cage_root)

	var wire_mat := StandardMaterial3D.new()
	wire_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wire_mat.emission_enabled = true
	wire_mat.albedo_color = Palette.NET_LASER_GREEN
	wire_mat.emission = Palette.NET_LASER_GREEN
	wire_mat.emission_energy_multiplier = 4.2
	wire_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	# 3 圈水平电击环
	for hi: int in range(3):
		var y_h: float = 0.36 + float(hi) * 0.46
		var ring_m := MeshInstance3D.new()
		ring_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.62
		cyl.bottom_radius = 0.62
		cyl.height = 0.045
		cyl.radial_segments = 12
		cyl.cap_top = false
		cyl.cap_bottom = false
		ring_m.mesh = cyl
		ring_m.position = Vector3(0.0, y_h, 0.0)
		ring_m.material_override = wire_mat
		_net_cage_root.add_child(ring_m)

	# 6 条斜向束缚网线
	var bar_box := BoxMesh.new()
	bar_box.size = Vector3(0.04, 1.28, 0.04)
	for bi: int in range(6):
		var ang: float = TAU * float(bi) / 6.0
		var bar := MeshInstance3D.new()
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bar.mesh = bar_box
		bar.position = Vector3(cos(ang) * 0.58, 0.84, sin(ang) * 0.58)
		bar.rotation = Vector3(0.18 if bi % 2 == 0 else -0.18, ang, 0.22)
		bar.material_override = wire_mat
		_net_cage_root.add_child(bar)

	_net_cage_label = Label3D.new()
	_net_cage_label.text = "⚡ 禁闪!"
	_net_cage_label.font = FX.get_ui_font()
	_net_cage_label.font_size = 46
	_net_cage_label.pixel_size = 0.0085
	_net_cage_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_net_cage_label.no_depth_test = true
	_net_cage_label.shaded = false
	_net_cage_label.modulate = Palette.NET_LASER_GREEN
	_net_cage_label.outline_modulate = Palette.OUTLINE
	_net_cage_label.outline_size = 10
	_net_cage_label.position = Vector3(0.0, 2.15, 0.0)
	_net_cage_root.add_child(_net_cage_label)


func apply_net_snare(duration: float, slow_mult: float) -> void:
	if _is_caught or RunState.run_ended or duration <= 0.0:
		return
	_net_lock_timer = maxf(_net_lock_timer, duration)
	_net_spark_timer = 0.0
	_slow_timer = maxf(_slow_timer, duration)
	_slow_mult = minf(_slow_mult, clampf(slow_mult, 0.25, 1.0))
	if _net_cage_root != null:
		_net_cage_root.visible = true
	SFX.play("net_hit", 0.6)
	FX.spawn_sparks(global_position + Vector3(0.0, 0.9, 0.0), Vector3.UP, 14, Palette.NET_LASER_GREEN)
	FX.spawn_popup(global_position + Vector3(0.0, 2.1, 0.0), "电击网! 禁闪 %.1fs" % duration, true, Palette.NET_LASER_GREEN)
	player_netted.emit(duration)


func clear_net_snare(popup_text: String = "") -> bool:
	if _net_lock_timer <= 0.0:
		return false
	_net_lock_timer = 0.0
	if _net_cage_root != null:
		_net_cage_root.visible = false
	FX.spawn_sparks(global_position + Vector3(0.0, 0.9, 0.0), Vector3.UP, 16, Palette.NET_LASER_GREEN)
	if not popup_text.is_empty():
		FX.spawn_popup(global_position + Vector3(0.0, 2.2, 0.0), popup_text, false, Palette.NET_LASER_GREEN)
	return true


func is_net_locked() -> bool:
	return _net_lock_timer > 0.0


func get_current_dash_distance() -> float:
	return _dash_current_distance


func get_last_damage_source() -> String:
	return last_damage_source


func _build_landing_marker() -> void:
	_landing_marker = MeshInstance3D.new()
	_landing_marker.name = "BombJumpLandingMarker"
	_landing_marker.top_level = true
	_landing_marker.visible = false
	_landing_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.65, 1.65)
	_landing_marker.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ProcTextures.get_landing_shadow_texture()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_landing_marker.material_override = mat
	add_child(_landing_marker)


func is_paralyzed() -> bool:
	return _paralyze_timer > 0.0


func is_caught() -> bool:
	return _is_caught


func is_dashing() -> bool:
	return _dash_timer > 0.0


func is_driving() -> bool:
	return is_instance_valid(_vehicle_ctrl) and _vehicle_ctrl.is_driving()


func get_vehicle_controller() -> PlayerVehicleScript:
	return _vehicle_ctrl


func get_driven_vehicle() -> Breakable:
	return _vehicle_ctrl.get_active_car() if is_instance_valid(_vehicle_ctrl) else null


func on_enter_vehicle(_car: Breakable) -> void:
	if _dash_timer > 0.0:
		_end_dash(false)
	_lunge_timer = 0.0
	_recoil_timer = 0.0
	_wall_bounce_timer = 0.0
	_ext_knock_timer = 0.0
	_hurt_knock_timer = 0.0
	_bail_roll_timer = 0.0
	_chainsaw_burst_timer = 0.0
	velocity = Vector3.ZERO
	collision_layer = 0
	collision_mask = 0
	if _char_sprite != null:
		if is_instance_valid(_car) and _car.mat_type == BreakableMaterials.Type.MOTO:
			_char_sprite.visible = true
			_char_sprite.position.y = 0.44
			_char_sprite.play("idle")
		else:
			_char_sprite.visible = false
	if _auto_orbit_root != null:
		_auto_orbit_root.visible = false
	if _slash_arc != null:
		_slash_arc.visible = false
	if _landing_marker != null:
		_landing_marker.visible = false
	if _net_cage_root != null:
		_net_cage_root.visible = false


func on_exit_vehicle(exit_pos: Vector3) -> void:
	global_position = exit_pos
	velocity = Vector3.ZERO
	collision_layer = 2
	collision_mask = 1 | 4 | 32
	if _char_sprite != null:
		_char_sprite.visible = true
		_char_sprite.position.y = 0.0
	if _auto_orbit_root != null:
		_auto_orbit_root.visible = true


func set_facing_from_dir(dir: Vector3) -> void:
	if _char_sprite == null:
		return
	if absf(dir.x) > absf(dir.z):
		_char_sprite.set_facing(CharacterSprite.Facing.RIGHT if dir.x >= 0.0 else CharacterSprite.Facing.LEFT)
	else:
		_char_sprite.set_facing(CharacterSprite.Facing.FRONT if dir.z >= 0.0 else CharacterSprite.Facing.BACK)


func start_bail_roll(roll_dir: Vector3, invuln_sec: float) -> void:
	var flat := Vector3(roll_dir.x, 0.0, roll_dir.z)
	_bail_roll_dir = flat.normalized() if flat.length_squared() > 0.001 else Vector3.RIGHT
	_bail_roll_timer = Tuning.DRIVE_BAIL_ROLL_DURATION
	_bail_roll_ghost_timer = 0.0
	_hurt_iframe_timer = maxf(_hurt_iframe_timer, invuln_sec)
	FX.spawn_dust(global_position + Vector3(0.0, 0.2, 0.0), -_bail_roll_dir, 14, Palette.DASH_DUST, Vector3(0.35, 0.18, 0.35))
	if _char_sprite != null:
		if absf(_bail_roll_dir.x) > absf(_bail_roll_dir.z):
			_char_sprite.set_facing(CharacterSprite.Facing.RIGHT if _bail_roll_dir.x > 0.0 else CharacterSprite.Facing.LEFT)
		else:
			_char_sprite.set_facing(CharacterSprite.Facing.FRONT if _bail_roll_dir.z >= 0.0 else CharacterSprite.Facing.BACK)
		_char_sprite.play("dash")
		_char_sprite.trigger_flash(Palette.COIN, 0.72)


func apply_vehicle_explosion_eject(blast_pos: Vector3, eject_dir: Vector3, dmg: int) -> void:
	if _is_caught or RunState.run_ended:
		return
	var flat := Vector3(eject_dir.x, 0.0, eject_dir.z)
	var dir_n: Vector3 = flat.normalized() if flat.length_squared() > 0.001 else Vector3.RIGHT
	apply_external_knockback(dir_n, Tuning.DRIVE_WRECK_EJECT_DIST, 0.36)
	if dmg <= 0:
		return
	hp = maxi(0, hp - dmg)
	last_damage_source = "car_wreck"
	_hurt_iframe_timer = Tuning.PLAYER_HEAVY_HURT_IFRAME
	if _char_sprite != null:
		_char_sprite.play("hurt")
		_char_sprite.trigger_flash(Palette.EXPLOSION_FIRE, 0.95)
	SFX.play("player_hurt", 1.5)
	FX.spawn_popup(global_position + Vector3(0.0, 2.2, 0.0), "车炸重伤! -%d HP" % dmg, true, Palette.EXPLOSION_FIRE)
	player_damaged_by.emit("car_wreck", dmg)
	if hp <= 0 and (_try_vitality_lethal_save() or _try_meme_lethal_save() or _try_cicada_escape()):
		hp_changed.emit(hp, max_hp)
		player_hurt.emit(dmg, blast_pos, false)
		return
	if hp > 0 and is_instance_valid(_meme_runtime):
		_meme_runtime.check_low_hp_escape(hp, max_hp)
	if hp <= 0 and RunState.makeup_revives_left > 0:
		RunState.makeup_revives_left -= 1
		hp = max_hp
		_hurt_iframe_timer = 1.6
		SFX.play("card_slot_full", 2.0)
		FX.spawn_landing_ring(global_position, 5.5)
		FX.spawn_popup(global_position + Vector3(0.0, 2.3, 0.0), "再读一遍 · 满血复活!", true, Palette.WEAPON_EVOLVED_GOLD)
		hp_changed.emit(hp, max_hp)
		player_hurt.emit(dmg, blast_pos, false)
		return
	hp_changed.emit(hp, max_hp)
	player_hurt.emit(dmg, blast_pos, false)
	if hp <= 0:
		_is_caught = true
		input_locked = true
		if _char_sprite != null:
			_char_sprite.set_squashed_flat(true)
		player_caught.emit()


func is_counter_buff_active() -> bool:
	return _counter_buff_timer > 0.0


func can_dash() -> bool:
	if input_locked or _is_caught:
		return false
	if _airborne:
		return _has_dodge_node("mobility_t5") and (not _air_dash_used_this_jump) and _dash_charges > 0 and _air_dash_timer <= 0.0
	var ignore_cc: bool = _has_dodge_node("mobility_t2")
	return _dash_charges > 0 and _dash_timer <= 0.0 and _wall_stun_timer <= 0.0 and (_paralyze_timer <= 0.0 or ignore_cc) and (_net_lock_timer <= 0.0 or ignore_cc)


func get_aim_world_pos() -> Vector3:
	return _aim_world_pos


func get_aim_dir() -> Vector3:
	return _aim_dir


func apply_external_knockback(dir_xz: Vector3, dist: float, duration: float) -> void:
	dist *= float(get_meta("nailong_knockback", 1.0))
	if _is_caught or RunState.run_ended:
		return
	var flat := Vector3(dir_xz.x, 0.0, dir_xz.z)
	_ext_knock_dir = flat.normalized() if flat.length_squared() > 0.0004 else -_aim_dir
	_ext_knock_timer = maxf(duration, 0.05)
	_ext_knock_speed = maxf(dist, 0.1) / _ext_knock_timer
	_lunge_timer = 0.0
	_recoil_timer = 0.0


func apply_weapon_silence(duration: float) -> void:
	_weapon_silence_timer = maxf(_weapon_silence_timer, duration)


func apply_textbook_slow(duration: float, mult: float) -> void:
	_slow_timer = maxf(_slow_timer, duration)
	_slow_mult = minf(_slow_mult, clampf(mult, 0.30, 1.0))


func force_kill_by_ultimate(source_pos: Vector3, source_key: String = "textbook_nuke") -> void:
	if get_meta("bossrun_invulnerable", false):
		return
	if _is_caught or RunState.run_ended:
		return
	hp = 0
	last_damage_source = source_key
	hp_changed.emit(hp, max_hp)
	player_damaged_by.emit(source_key, max_hp)
	player_hurt.emit(max_hp, source_pos, false)
	if _dash_timer > 0.0:
		_end_dash(false)
	_is_caught = true
	input_locked = true
	if _char_sprite != null:
		_char_sprite.set_squashed_flat(true)
	player_caught.emit()


func reset_for_zeroing() -> void:
	# 归零 B 方案：角色属性回到开局状态
	max_hp = Tuning.PLAYER_MAX_HP
	hp = max_hp
	_sage_hit_counter = 0
	_sage_euler_cd = 0.0
	_sage_schrodinger_cd = 0.0
	max_bombs = Tuning.BOMB_MAX_COUNT
	bomb_count = mini(Tuning.BOMB_START_COUNT, max_bombs)
	_god_pan_shield = false
	_sync_dash_max_charges(false)
	_sync_weapons_visuals()
	hp_changed.emit(hp, max_hp)
	bombs_changed.emit(bomb_count, max_bombs)


func capture_player_snapshot() -> Dictionary:
	return {
		"hp": hp,
		"max_hp": max_hp,
		"bomb_count": bomb_count,
		"max_bombs": max_bombs,
		"pos": global_position,
	}


func restore_player_snapshot(snap: Dictionary) -> void:
	global_position = snap.get("pos", global_position) as Vector3
	velocity = Vector3.ZERO
	max_hp = maxi(FateRuntime.min_max_hp(), int(snap.get("max_hp", Tuning.PLAYER_MAX_HP)))
	hp = clampi(int(snap.get("hp", max_hp)), 1, max_hp)
	max_bombs = maxi(Tuning.BOMB_MAX_COUNT, int(snap.get("max_bombs", Tuning.BOMB_MAX_COUNT)))
	bomb_count = clampi(int(snap.get("bomb_count", Tuning.BOMB_START_COUNT)), 0, max_bombs)
	_sync_dash_max_charges(true)
	_sync_weapons_visuals()
	hp_changed.emit(hp, max_hp)
	bombs_changed.emit(bomb_count, max_bombs)


func trigger_sage_hit_passives(hit_pos: Vector3, is_crit: bool = false, hit_count: int = 1) -> void:
	if RunState.build == null or RunState.run_ended or hit_count <= 0:
		return
	if RunState.build.has_sage_gift("sage_gauss"):
		_sage_hit_counter += hit_count
		if _sage_hit_counter >= Tuning.TEXTBOOK_GIFT_HIT_COUNT:
			_sage_hit_counter -= Tuning.TEXTBOOK_GIFT_HIT_COUNT
			FX.spawn_popup(global_position + Vector3(0.0, 2.3, 0.0), "高斯之力 · 5050 巨弹!", true, Palette.WEAPON_EVOLVED_GOLD)
			var orb := TextbookAttacks.SageGiftOrb.new()
			FX.get_vfx_layer().add_child(orb)
			orb.setup_orb(global_position + Vector3.UP * 1.5, hit_pos, self)

	if is_crit and RunState.build.has_sage_gift("sage_euler") and _sage_euler_cd <= 0.0:
		_sage_euler_cd = 2.4
		FX.spawn_landing_ring(global_position, 4.0)
		var ring := TextbookAttacks.EulerIdentityNode.new()
		FX.get_vfx_layer().add_child(ring)
		ring.setup_euler(global_position, null)
		FX.spawn_popup(global_position + Vector3(0.0, 2.2, 0.0), "欧拉之眼 · e^iπ+1=0!", false, Palette.PERFECT_DODGE_CYAN_GOLD)
		for p_v: Variant in get_tree().get_nodes_in_group(&"police").duplicate():
			if is_instance_valid(p_v) and p_v is Police and not (p_v as Police).is_dead():
				var cop: Police = p_v as Police
				var diff := Vector3(cop.global_position.x - global_position.x, 0.0, cop.global_position.z - global_position.z)
				if diff.length() <= 4.2:
					var d_dir: Vector3 = diff.normalized() if diff.length_squared() > 0.001 else Vector3.RIGHT
					cop.take_weapon_hit(d_dir, global_position, 8, 3.2, 12.0, 0.8, "sage_euler", false, "electric_hit", "", Color.TRANSPARENT, false)
	if RunState.build.has_sage_gift("sage_newton") and randf() < Tuning.TEXTBOOK_GIFT_APPLE_CHANCE:
		var apple := TextbookAttacks.SageHealingApple.new()
		FX.get_vfx_layer().add_child(apple)
		apple.setup_apple(hit_pos, self)


func take_damage(
	amount: int,
	source_pos: Vector3,
	paralyze_sec: float = 0.0,
	slow_sec: float = 0.0,
	slow_mult: float = 1.0,
	from_police: bool = false,
	source_key: String = "unknown"
) -> bool:
	if Time.get_ticks_msec() < int(get_meta("nailong_invulnerable_until", 0)):
		return false
	for protection in ["dodge_ready", "shield", "guard"]:
		if bool(get_meta("nailong_" + protection, false)):
			set_meta("nailong_" + protection, false)
			FX.spawn_popup(global_position + Vector3.UP * 2, "奶蛙守护！", true, Color.GOLD)
			return false
	# 耄耋、课本、奶龙是照原来街区模式的血量写死的伤害，闯关里也要跟着一幅一幅变疼
	if StageRun.active and amount > 0 and (source_key.begins_with("maodie") or source_key.begins_with("textbook") or source_key.begins_with("nailong")):
		amount = roundi(amount * StageRun.boss_damage_mult())
	if StageRun.active: # 自定义模式里调的「受到的伤害」
		amount = maxi(1, roundi(amount * StageRun.hurt_rule())) if amount > 0 else 0
	amount = maxi(1, roundi(amount * float(get_meta("nailong_reduction", 1.0)))) if amount > 0 else 0
	if _is_caught or RunState.run_ended or amount <= 0:
		return false
	# 7 号梗卡『This is fine』：站在火里不掉血，反而移速 +30%
	if (source_key == "swat_molotov" or source_key.find("fire") >= 0 or source_key.find("burn") >= 0) and RunState.build != null and RunState.build.has_item("meme_this_is_fine"):
		if is_instance_valid(_meme_runtime):
			_meme_runtime.on_fire_damage_blocked()
		return false
	# 开车时外部攻击优先打在车身上，扣车血
	if is_driving() and is_instance_valid(_vehicle_ctrl):
		_vehicle_ctrl.absorb_damage_for_player(amount, source_pos)
		return false
	if _hurt_iframe_timer > 0.0 or _dash_iframe_timer > 0.0:
		return false
	# 放招期间受击保护：无敌直接免疫，减半按 0.5 倍计伤
	if is_instance_valid(_skill_runner):
		var skill_prot: float = _skill_runner.get_damage_protection_mult()
		if skill_prot <= 0.001:
			return false
		if skill_prot < 0.999:
			amount = maxi(1, int(roundf(float(amount) * skill_prot)))

	# 进化“神锅”护盾：完美弹反充能后免疫下一次受伤并“铛！”一声弹开周围警察
	if _god_pan_shield:
		_god_pan_shield = false
		_hurt_iframe_timer = 0.55
		if _char_sprite != null:
			_char_sprite.set_god_pan_shield(false)
			_char_sprite.trigger_flash(Palette.WEAPON_EVOLVED_GOLD, 0.95)
		SFX.play("pan_clang", 2.0)
		FX.spawn_sparks(global_position + Vector3(0.0, 1.0, 0.0), Vector3.UP, 24, Palette.WEAPON_EVOLVED_GOLD)
		FX.spawn_landing_ring(global_position, 2.8)
		FX.spawn_popup(global_position + Vector3(0.0, 2.1, 0.0), _guard_label, true, Palette.WEAPON_EVOLVED_GOLD)
		for p_v: Variant in get_tree().get_nodes_in_group(&"police").duplicate():
			if not is_instance_valid(p_v) or not (p_v is Police):
				continue
			var cop: Police = p_v as Police
			if cop.is_dead():
				continue
			var diff := Vector3(cop.global_position.x - global_position.x, 0.0, cop.global_position.z - global_position.z)
			if diff.length() <= 3.2:
				var d_dir: Vector3 = diff.normalized() if diff.length_squared() > 0.001 else Vector3.RIGHT
				cop.take_weapon_hit(d_dir, global_position, 2, 4.5, 16.0, 1.8, "pan", true, "pan_clang", "", Color.TRANSPARENT, true)
		return false

	amount = maxi(1, roundi(float(amount) * FateRuntime.hurt_mult()))
	if _arcana.try_absorb(amount, source_pos):
		_hurt_iframe_timer = Tuning.PLAYER_HEAVY_HURT_IFRAME
		return false

	if from_police:
		on_police_contact(source_pos)
		if RunState.build != null and RunState.build.has_item("eye_for_eye") and _eye_for_eye_cd <= 0.0:
			_trigger_eye_for_eye()

	hp = maxi(0, hp - amount)
	last_damage_source = source_key
	# 重击（≥18 HP，如坦克冲撞/炮弹）给予更长受击无敌帧，防止瞬秒叠伤
	_hurt_iframe_timer = Tuning.PLAYER_HEAVY_HURT_IFRAME if amount >= 18 else Tuning.PLAYER_HURT_IFRAME

	var push := Vector3(global_position.x - source_pos.x, 0.0, global_position.z - source_pos.z)
	_hurt_knock_dir = push.normalized() if push.length_squared() > 0.0004 else -_aim_dir
	_hurt_knock_timer = Tuning.PLAYER_HURT_KNOCKBACK_DURATION

	if paralyze_sec > 0.0:
		_paralyze_timer = maxf(_paralyze_timer, paralyze_sec)
		_paralyze_spark_timer = 0.0
	if slow_sec > 0.0:
		_slow_timer = maxf(_slow_timer, slow_sec)
		_slow_mult = minf(_slow_mult, clampf(slow_mult, 0.25, 1.0))

	if _char_sprite != null:
		_char_sprite.play("hurt")

	SFX.play("player_hurt")
	var hurt_tier: int = HitFeel.HEAVY if amount >= 15 else HitFeel.MID
	if _char_sprite != null:
		_char_sprite.react(_hurt_knock_dir, hurt_tier, Color("#ff2338"))
	HitFeel.burst(global_position + Vector3.UP * 0.95, _hurt_knock_dir, hurt_tier, false, 0.7)
	FX.trigger_hitstop(Tuning.HITSTOP_PLAYER_HURT_DURATION * (1.6 if hurt_tier == HitFeel.HEAVY else 1.0))
	FX.add_trauma(Tuning.SHAKE_TRAUMA_PLAYER_HURT * (1.3 if hurt_tier == HitFeel.HEAVY else 0.8))
	FX.add_camera_push(_hurt_knock_dir, 0.14 if hurt_tier == HitFeel.HEAVY else 0.08)
	player_damaged_by.emit(source_key, amount)

	if hp <= 0 and (_try_vitality_lethal_save() or _try_meme_lethal_save() or _try_cicada_escape()):
		hp_changed.emit(hp, max_hp)
		player_hurt.emit(amount, source_pos, false)
		return true

	# 21 号梗卡『我不跟你们玩了』：血量低于 25% 自动扔手套跑路
	if hp > 0 and is_instance_valid(_meme_runtime):
		_meme_runtime.check_low_hp_escape(hp, max_hp)

	# “再读一遍”：下局开局多 1 次复活
	if hp <= 0 and RunState.makeup_revives_left > 0:
		RunState.makeup_revives_left -= 1
		hp = max_hp
		_hurt_iframe_timer = 1.6
		SFX.play("card_slot_full", 2.0)
		FX.spawn_landing_ring(global_position, 5.5)
		FX.spawn_sparks(global_position + Vector3(0.0, 1.0, 0.0), Vector3.UP, 28, Palette.WEAPON_EVOLVED_GOLD)
		FX.spawn_popup(global_position + Vector3(0.0, 2.3, 0.0), "再读一遍 · 满血复活!", true, Palette.WEAPON_EVOLVED_GOLD)
		hp_changed.emit(hp, max_hp)
		player_hurt.emit(amount, source_pos, false)
		return true


	hp_changed.emit(hp, max_hp)
	player_hurt.emit(amount, source_pos, paralyze_sec > 0.0)

	if hp <= 0:
		if _dash_timer > 0.0:
			_end_dash(false)
		_is_caught = true
		input_locked = true
		_paralyze_timer = 0.0
		_net_lock_timer = 0.0
		if _net_cage_root != null:
			_net_cage_root.visible = false
		_slow_timer = 0.0
		_wall_stun_timer = 0.0
		_wall_bounce_timer = 0.0
		if _char_sprite != null:
			_char_sprite.set_paralyzed(false)
			_char_sprite.set_squashed_flat(true)
		player_caught.emit()
	return true


func _trigger_eye_for_eye(drop_origin: Vector3 = Vector3.ZERO) -> void:
	var target_layer: Node3D = FX.get_bombs_layer()
	if not is_instance_valid(target_layer):
		return
	_eye_for_eye_cd = Tuning.ITEM_EYE_FOR_EYE_COOLDOWN
	var base_pt: Vector3 = global_position if drop_origin == Vector3.ZERO else drop_origin
	var gy: float = FX.sample_ground_y(base_pt, base_pt.y)
	var drop_pos := Vector3(base_pt.x, maxf(base_pt.y, gy) + 0.22, base_pt.z)
	var bomb: Bomb = BombScript.new()
	bomb.name = "Bomb_EyeForEye_%d" % Time.get_ticks_msec()
	bomb.no_self_damage = true
	target_layer.add_child(bomb)
	bomb.setup_drop(drop_pos, Tuning.ITEM_EYE_FOR_EYE_FUSE)
	SFX.play("bomb_bounce", -3.0)
	FX.spawn_popup(base_pt + Vector3(0.0, 1.9, 0.0), "以牙还牙!", true, Palette.EXPLOSION_FIRE)
	if RunState.build != null:
		RunState.build.notify_item_triggered("eye_for_eye", base_pt)


func _try_cicada_escape() -> bool:
	if RunState.build == null or not RunState.build.consume_cicada_shell():
		return false
	hp = mini(max_hp, Tuning.ITEM_CICADA_RESTORE_HP)
	_hurt_iframe_timer = Tuning.ITEM_CICADA_IFRAME
	_paralyze_timer = 0.0
	_net_lock_timer = 0.0
	if _net_cage_root != null:
		_net_cage_root.visible = false
	_slow_timer = 0.0
	_slow_mult = 1.0
	_wall_stun_timer = 0.0
	if _char_sprite != null:
		_char_sprite.set_paralyzed(false)

	# 把周围警察全部掀飞
	var r: float = Tuning.ITEM_CICADA_KNOCKBACK_RADIUS
	var police_snap: Array = get_tree().get_nodes_in_group(&"police").duplicate()
	for p_v: Variant in police_snap:
		if not is_instance_valid(p_v) or not (p_v is Police):
			continue
		var cop: Police = p_v as Police
		if cop.is_dead() or cop.is_in_caught_pile():
			continue
		var d: float = Vector2(cop.global_position.x - global_position.x, cop.global_position.z - global_position.z).length()
		if d <= r:
			cop.take_explosion_hit(global_position, r, true)

	SFX.play("cicada_escape", 1.0)
	FX.spawn_landing_ring(global_position, r)
	FX.spawn_sparks(global_position + Vector3(0.0, 0.9, 0.0), Vector3.UP, 28, Palette.EXIT_GLOW)
	FX.spawn_fluff(global_position + Vector3(0.0, 0.6, 0.0), Vector3.UP, 24, Vector3(0.6, 0.4, 0.6))
	FX.add_trauma(0.75)
	FX.trigger_hitstop(0.06)
	FX.spawn_popup(global_position + Vector3(0.0, 2.0, 0.0), "金蝉脱壳! HP %d" % hp, true, Palette.EXIT_GLOW)
	RunState.build.notify_item_triggered("cicada_shell", global_position)
	return true


static func _get_auto_weapon_texture(weapon_id: String, evolved: bool) -> Texture2D:
	var key: String = "%s_%d" % [weapon_id, 1 if evolved else 0]
	if _auto_weapon_tex_cache.has(key):
		return _auto_weapon_tex_cache[key] as Texture2D
	var suffix: String = "_evo" if evolved else ""
	var path: String = "res://ui/kit/weapons/%s%s.png" % [weapon_id, suffix]
	if not ResourceLoader.exists(path) and evolved:
		path = "res://ui/kit/weapons/%s.png" % weapon_id
	var tex: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	_auto_weapon_tex_cache[key] = tex
	return tex


func _build_auto_weapon_orbit_root() -> void:
	_auto_orbit_root = Node3D.new()
	_auto_orbit_root.name = "AutoWeaponOrbit"
	add_child(_auto_orbit_root)


func _on_weapons_changed() -> void:
	_sync_weapons_visuals()


func _on_weapon_evolved(weapon_id: String, evolved_name: String) -> void:
	_sync_weapons_visuals()
	FX.spawn_sparks(global_position + Vector3(0.0, 1.3, 0.0), Vector3.UP, 34, Palette.WEAPON_EVOLVED_GOLD)
	FX.spawn_landing_ring(global_position, 3.6)
	FX.add_trauma(0.45)
	FX.spawn_popup(global_position + Vector3(0.0, 2.35, 0.0), "★ 进化: %s ★" % evolved_name, true, Palette.WEAPON_EVOLVED_GOLD)
	if WeaponDefs.is_melee(weapon_id):
		_active_melee_id = weapon_id
		_active_melee_evolved = true
		if _char_sprite != null:
			_char_sprite.set_held_weapon(weapon_id, true)


func _sync_weapons_visuals() -> void:
	if RunState.build == null:
		return
	var all_w: Array[Dictionary] = RunState.build.get_weapons()
	var melee_list: Array[Dictionary] = []
	var auto_list: Array[Dictionary] = []
	var has_chainsaw_evo: bool = false
	for w: Dictionary in all_w:
		var wid: String = String(w["id"])
		var evo: bool = bool(w["evolved"])
		if wid == "chainsaw" and evo:
			has_chainsaw_evo = true
		if WeaponDefs.is_melee(wid):
			melee_list.append(w)
		else:
			auto_list.append(w)

	if _char_sprite != null:
		_char_sprite.set_chainsaw_man_mode(has_chainsaw_evo)

	# 同步当前手持近战武器（若当前近战已不在武器栏里则切到第一把近战，若全自动武器则隐藏手持近战）
	if melee_list.is_empty():
		_active_melee_id = ""
		_active_melee_evolved = false
		if _char_sprite != null:
			_char_sprite.set_held_weapon("", false)
	else:
		var found: Dictionary = {}
		for mw: Dictionary in melee_list:
			if String(mw["id"]) == _active_melee_id:
				found = mw
				break
		if found.is_empty():
			found = melee_list[0]
		_active_melee_id = String(found["id"])
		_active_melee_evolved = bool(found["evolved"])
		if _char_sprite != null:
			_char_sprite.set_held_weapon(_active_melee_id, _active_melee_evolved)

	# 重建漂浮自动武器图标（直接使用贴图 Sprite3D，无 SubViewport）
	if _auto_orbit_root != null:
		for item: Dictionary in _auto_orbit_items:
			var holder: Node3D = item.get("holder") as Node3D
			if is_instance_valid(holder):
				holder.queue_free()
		_auto_orbit_items.clear()

		for aw: Dictionary in auto_list:
			var wid: String = String(aw["id"])
			var evo: bool = bool(aw["evolved"])
			if wid == "robot" or wid == "trash_ball":
				continue # 自己在地上跑、在地上滚的，不飘在身边
			var holder := Node3D.new()
			holder.name = "AutoIcon_%s" % wid
			_auto_orbit_root.add_child(holder)

			var tex: Texture2D = _get_auto_weapon_texture(wid, evo)
			var spr := Sprite3D.new()
			spr.texture = tex
			var tw: float = float(tex.get_width()) if tex != null else 256.0
			var th: float = float(tex.get_height()) if tex != null else 256.0
			var max_dim: float = maxf(tw, th)
			var min_dim: float = maxf(minf(tw, th), 1.0)
			var aspect_boost: float = 1.28 if (max_dim / min_dim) > 2.0 else 1.0
			var target_size: float = (0.50 if evo else 0.45) * aspect_boost
			spr.pixel_size = target_size / maxf(max_dim, 1.0)
			spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			spr.shaded = false
			spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
			spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
			spr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			spr.render_priority = 10
			holder.add_child(spr)

			_auto_orbit_items.append({
				"id": wid,
				"evolved": evo,
				"holder": holder,
				"sprite": spr,
				"flash_timer": 0.0,
			})


func _get_auto_weapon_muzzle_pos(weapon_id: String, fallback_pos: Vector3) -> Vector3:
	for item: Dictionary in _auto_orbit_items:
		if String(item["id"]) == weapon_id:
			var holder: Node3D = item.get("holder") as Node3D
			if is_instance_valid(holder) and holder.is_inside_tree():
				var horiz_sign: float = -1.0 if _aim_dir.x < 0.0 else 1.0
				return holder.global_position + Vector3(horiz_sign * 0.24, 0.02, 0.0) + _aim_dir * 0.16
	return fallback_pos


func get_weapon_cooldown_ratio(weapon_id: String) -> float:
	var rem: float = float(_weapon_cooldowns.get(weapon_id, 0.0))
	if rem <= 0.0:
		return 0.0
	var max_cd: float = maxf(float(_weapon_cd_max.get(weapon_id, 0.3)), 0.05)
	return clampf(rem / max_cd, 0.0, 1.0)


func get_active_melee_weapon_id() -> String:
	return _active_melee_id


func _flash_auto_weapon_icon(weapon_id: String) -> void:
	for i: int in range(_auto_orbit_items.size()):
		if String(_auto_orbit_items[i]["id"]) == weapon_id:
			_auto_orbit_items[i]["flash_timer"] = Tuning.WEAPON_AUTO_FLASH_DURATION
			break


func _build_3d_swing_arc() -> void:
	_slash_arc = SlashArc.new()
	_slash_arc.name = "SlashArc"
	add_child(_slash_arc)


## 兜底：不管是被弹飞、瞬移还是击退，人出了地图就放回边上站得下的地方
func _keep_inside() -> void:
	if is_driving() or not FX.is_out(global_position):
		return
	var at: Vector3 = FX.keep_in(global_position)
	at.y = clampf(at.y, FX.sample_ground_y(Vector3(at.x, 0.5, at.z), Tuning.BLOCK_ROAD_Y) + 0.02, 12.0)
	if not _dash_styles._free_at(at): # 边上正好是房子：往画中间一步步找
		var to_mid: Vector3 = Vector3(-at.x, 0.0, -at.z).normalized()
		var side := Vector3(-to_mid.z, 0.0, to_mid.x)
		for i: int in range(1, 60):
			var near: Vector3 = FX.keep_in(at + to_mid * 0.4 * float(i / 3) + side * 0.8 * float((i % 3) - 1))
			if _dash_styles._free_at(near):
				at = near
				break
	global_position = at
	velocity = Vector3(0.0, velocity.y, 0.0)
	_last_dash_pos = at


func _physics_process(delta: float) -> void:
	_keep_inside()
	RenderingServer.global_shader_parameter_set(&"hero_at", global_position + Vector3(0.0, 0.95, 0.0)) # 大特效在他身边留空当
	var box_down: bool = Keys.down("box")
	if box_down and not _sage_box_key_down and not input_locked and not RunState.run_ended:
		use_sage_box()
	_sage_box_key_down = box_down
	var now_usec: int = Time.get_ticks_usec()
	var real_dt: float = clampf(float(now_usec - _last_real_usec) / 1_000_000.0, 0.0, 0.1)
	_last_real_usec = now_usec
	if _perfect_dodge_internal_cd > 0.0:
		_perfect_dodge_internal_cd = maxf(0.0, _perfect_dodge_internal_cd - real_dt)
	if _perfect_dodge_streak_timer > 0.0:
		_perfect_dodge_streak_timer = maxf(0.0, _perfect_dodge_streak_timer - real_dt)
		if _perfect_dodge_streak_timer <= 0.0:
			_perfect_dodge_streak = 0
	if _counter_buff_timer > 0.0:
		_counter_buff_timer = maxf(0.0, _counter_buff_timer - delta)
	if _dash_chain_window > 0.0:
		_dash_chain_window = maxf(0.0, _dash_chain_window - delta)
		if _dash_chain_window <= 0.0:
			_dash_chain_count = 0
	if _mobility_speed_buff_timer > 0.0:
		_mobility_speed_buff_timer = maxf(0.0, _mobility_speed_buff_timer - delta)
	if _iaido_slash_timer > 0.0:
		_iaido_slash_timer = maxf(0.0, _iaido_slash_timer - delta)
	if _overclock_timer > 0.0:
		_overclock_timer = maxf(0.0, _overclock_timer - delta)
		_overclock_fx_timer -= delta
		if _overclock_fx_timer <= 0.0:
			_overclock_fx_timer = 0.22
			FX.spawn_sparks(global_position + Vector3(0.0, 1.0, 0.0), Vector3.UP, 6, Palette.PERFECT_DODGE_CYAN_GOLD)
			if _char_sprite != null:
				_char_sprite.trigger_flash(Palette.PERFECT_DODGE_CYAN_GOLD, 0.42)

	# 1. 更新瞄准方向（鼠标射线与地面 y=0 平面求交；麻痹、撞墙眩晕或被捕时冻结朝向）
	if not _is_caught and _paralyze_timer <= 0.0 and _wall_stun_timer <= 0.0:
		_update_aim_direction()

	# 2. 更新冷却、状态异常与动画计时
	if _swing_cooldown > 0.0:
		_swing_cooldown = maxf(0.0, _swing_cooldown - delta)
	for wid_k: Variant in _weapon_cooldowns.keys():
		var w_cd: float = float(_weapon_cooldowns[wid_k])
		if w_cd > 0.0:
			_weapon_cooldowns[wid_k] = maxf(0.0, w_cd - delta)
	if _flail_combo_timer > 0.0:
		_flail_combo_timer = maxf(0.0, _flail_combo_timer - delta)
		if _flail_combo_timer <= 0.0:
			_flail_combo_stacks = 0
	if _chainsaw_burst_timer > 0.0:
		_chainsaw_burst_timer = maxf(0.0, _chainsaw_burst_timer - delta)
	_auto_orbit_phase += delta * 2.2
	for ai: int in range(_auto_orbit_items.size()):
		var ft: float = float(_auto_orbit_items[ai]["flash_timer"])
		if ft > 0.0:
			_auto_orbit_items[ai]["flash_timer"] = maxf(0.0, ft - delta)
	if _swing_arc_timer > 0.0:
		_swing_arc_timer = maxf(0.0, _swing_arc_timer - delta)
	if _bat_anim_timer > 0.0:
		_bat_anim_timer = maxf(0.0, _bat_anim_timer - delta)
	if _hurt_iframe_timer > 0.0:
		_hurt_iframe_timer = maxf(0.0, _hurt_iframe_timer - delta)
	if _dash_iframe_timer > 0.0:
		_dash_iframe_timer = maxf(0.0, _dash_iframe_timer - delta)
	if _dash_buffer_timer > 0.0:
		_dash_buffer_timer = maxf(0.0, _dash_buffer_timer - delta)
	if _bomb_throw_cd > 0.0:
		_bomb_throw_cd = maxf(0.0, _bomb_throw_cd - delta)
	if _bomb_drop_cd > 0.0:
		_bomb_drop_cd = maxf(0.0, _bomb_drop_cd - delta)
	if _eye_for_eye_cd > 0.0:
		_eye_for_eye_cd = maxf(0.0, _eye_for_eye_cd - delta)
	if _dash_detonate_cd > 0.0:
		_dash_detonate_cd = maxf(0.0, _dash_detonate_cd - delta)
	if _police_touch_gold_cd > 0.0:
		_police_touch_gold_cd = maxf(0.0, _police_touch_gold_cd - delta)
	if _wall_stun_timer > 0.0:
		_wall_stun_timer = maxf(0.0, _wall_stun_timer - delta)
	if _dash_charges < _dash_max_charges and not _dash_styles.is_digging():
		if _dash_charge_timer <= 0.0:
			_dash_charge_timer = _get_effective_dash_cooldown()
		_dash_charge_timer = maxf(0.0, _dash_charge_timer - delta)
		if _dash_charge_timer <= 0.0:
			_dash_charges = mini(_dash_max_charges, _dash_charges + 1)
			if _dash_charges < _dash_max_charges:
				_dash_charge_timer = _get_effective_dash_cooldown()
			if _char_sprite != null and not _is_caught and not RunState.run_ended:
				_char_sprite.trigger_dash_ready_pulse()
			dash_charges_changed.emit(_dash_charges, _dash_max_charges)
	_dash_cooldown = 0.0 if _dash_charges > 0 else _dash_charge_timer
	if _slow_timer > 0.0:
		_slow_timer = maxf(0.0, _slow_timer - delta)
		if _slow_timer <= 0.0:
			_slow_mult = 1.0
	# 第二批兵种：罚单持续扣损失分、催泪弹毒雾暗角衰减、水柱推力与湿地状态检测
	tick_traffic_tickets_step(delta)
	if _tear_gas_timer > 0.0:
		_tear_gas_timer = maxf(0.0, _tear_gas_timer - delta)
		_tear_gas_vignette = move_toward(_tear_gas_vignette, 1.0, delta * 3.8)
	else:
		_tear_gas_vignette = move_toward(_tear_gas_vignette, 0.0, delta * 2.4)
	if _water_push_timer > 0.0:
		_water_push_timer = maxf(0.0, _water_push_timer - delta)
		if _water_push_timer <= 0.0:
			_water_push_vel = Vector3.ZERO
	_on_wet_floor = WaterCannonTruck.WetFloorPatch.is_point_wet(global_position)
	if _paralyze_timer > 0.0:
		_paralyze_timer = maxf(0.0, _paralyze_timer - delta)
		_paralyze_spark_timer -= delta
		if _paralyze_spark_timer <= 0.0:
			_paralyze_spark_timer = 0.12
			FX.spawn_sparks(global_position + Vector3(0.0, 1.0, 0.0), Vector3.UP, 6, Palette.TASER_GLOW)
	if _net_block_popup_cd > 0.0:
		_net_block_popup_cd = maxf(0.0, _net_block_popup_cd - delta)
	if _net_lock_timer > 0.0:
		_net_lock_timer = maxf(0.0, _net_lock_timer - delta)
		_net_spark_timer -= delta
		if _net_cage_root != null:
			_net_cage_root.visible = true
			_net_cage_root.rotation.y += delta * 2.2
			if _net_cage_label != null:
				_net_cage_label.text = "⚡ 禁闪 %.1fs" % _net_lock_timer
		if _net_spark_timer <= 0.0:
			_net_spark_timer = 0.16
			FX.spawn_sparks(global_position + Vector3(0.0, 0.85, 0.0), Vector3.UP, 5, Palette.NET_LASER_GREEN)
		if _net_lock_timer <= 0.0 and _net_cage_root != null:
			_net_cage_root.visible = false
	elif _net_cage_root != null and _net_cage_root.visible:
		_net_cage_root.visible = false
	if _char_sprite != null:
		_char_sprite.set_paralyzed(_paralyze_timer > 0.0)

	var can_act: bool = (not input_locked) and (not _is_caught) and (_paralyze_timer <= 0.0) and (_wall_stun_timer <= 0.0)
	_dash_styles.tick(delta, can_act and not is_driving() and (external_attack if external_control else Keys.down("attack")))
	can_act = can_act and not _dash_styles.is_digging() # 人在地下，什么也扔不了

	# 2.5 E 键上车 / 跳车交互（边沿触发）
	if is_instance_valid(_vehicle_ctrl) and not _dash_styles.is_digging() and not input_locked and not _is_caught and not RunState.run_ended:
		if external_control:
			if external_interact:
				external_interact = false
				_vehicle_ctrl.try_interact()
		else:
			var e_down: bool = Keys.down("car")
			if e_down and not _e_key_was_down:
				_vehicle_ctrl.try_interact()
			_e_key_was_down = e_down

	# 开车期间：镜头前探朝车头方向，屏蔽原有左键/右键/Q/空格/自动武器/招式防误操作
	if is_driving():
		var car_fwd: Vector3 = _vehicle_ctrl.get_forward_dir()
		_aim_dir = car_fwd
		_aim_world_pos = global_position + car_fwd * clampf(absf(_vehicle_ctrl.get_current_speed()) * 0.32, 1.8, 5.5)
		if not external_control:
			_rmb_was_down = Keys.down("throw")
			_q_was_down = Keys.down("drop")
			_dash_key_was_down = Keys.down("dash")
			_f_key_was_down = Keys.down("skill1")
			_c_key_was_down = Keys.down("skill2")
		else:
			external_attack = false
			external_dash = false
			external_throw_bomb = false
			external_drop_bomb = false
			external_skill_slot = -1
		return

	# 2.8 主动招式按键（F=槽 1，C=槽 2）与招式位移锁定
	if is_instance_valid(_skill_runner) and not _dash_styles.is_digging():
		if external_control:
			if external_skill_slot >= 0:
				var req_slot: int = external_skill_slot
				external_skill_slot = -1
				_skill_runner.try_cast_slot(req_slot)
		else:
			var f_down: bool = Keys.down("skill1")
			var c_down: bool = Keys.down("skill2")
			if f_down and not _f_key_was_down:
				_skill_runner.try_cast_slot(0)
			if c_down and not _c_key_was_down:
				_skill_runner.try_cast_slot(1)
			_f_key_was_down = f_down
			_c_key_was_down = c_down
		if _skill_runner.is_movement_locked_by_skill():
			_update_visuals(0.0)
			return

	# 跳车侧滚演出期间：高速翻滚 + 残影（短暂无敌）
	if _bail_roll_timer > 0.0:
		_bail_roll_timer = maxf(0.0, _bail_roll_timer - delta)
		var roll_spd: float = Tuning.DRIVE_BAIL_ROLL_DIST / maxf(Tuning.DRIVE_BAIL_ROLL_DURATION, 0.08)
		velocity = Vector3(_bail_roll_dir.x * roll_spd, -4.0 if not is_on_floor() else 0.0, _bail_roll_dir.z * roll_spd)
		move_and_slide()
		if global_position.y < -0.35:
			global_position.y = Tuning.BLOCK_ROAD_Y
		_bail_roll_ghost_timer -= delta
		if _bail_roll_ghost_timer <= 0.0 and _char_sprite != null:
			_bail_roll_ghost_timer = 0.055
			var g_tex: ImageTexture = _char_sprite.capture_ghost_texture()
			if g_tex != null:
				FX.spawn_dash_ghost(
					_char_sprite.get_sprite_world_position(),
					g_tex,
					_char_sprite.get_sprite_pixel_size(),
					Palette.DASH_GHOST,
					Tuning.PLAYER_DASH_GHOST_ALPHA,
					Tuning.PLAYER_DASH_GHOST_DURATION
				)
		_update_visuals(roll_spd)
		return

	# 3. 读取 WASD 移动方向（相对镜头：W 往画面上方 -Z）
	var move_dir := Vector3.ZERO
	if can_act:
		if external_control:
			move_dir = Vector3(external_move_dir.x, 0.0, external_move_dir.z)
		else:
			var wd: Vector2 = Keys.walk_dir()
			move_dir = Vector3(wd.x, 0.0, wd.y)
	if move_dir.length_squared() > 1.0:
		move_dir = move_dir.normalized()
	if move_dir.length_squared() > 0.01:
		_last_move_dir = move_dir.normalized()
	_move_dir_now = move_dir

	# 3.5 读取炸弹输入（右键扔炸弹，Q 脚下放炸弹；空中也可投掷）
	if external_control:
		if external_throw_bomb:
			external_throw_bomb = false
			if can_act:
				_try_throw_bomb()
		if external_drop_bomb:
			external_drop_bomb = false
			if can_act:
				_try_drop_bomb(move_dir)
	else:
		var rmb_down: bool = Keys.down("throw")
		if rmb_down and not _rmb_was_down and can_act:
			_try_throw_bomb()
		_rmb_was_down = rmb_down

		var q_down: bool = Keys.down("drop")
		if q_down and not _q_was_down and can_act:
			_try_drop_bomb(move_dir)
		_q_was_down = q_down

	# 3.8 炸弹跳空中物理：重力、30% 空中方向操控、越过 2.6m 墙、落点阴影圈与落地砸地（机动 T5 支持 1 次空中闪避）
	if _airborne:
		var want_air_dash: bool = false
		if external_control:
			if external_dash:
				external_dash = false
				if can_act:
					want_air_dash = true
		else:
			var space_air: bool = Keys.down("dash")
			if space_air and not _dash_key_was_down and can_act:
				want_air_dash = true
			_dash_key_was_down = space_air
		if want_air_dash and can_dash():
			_start_air_dash(move_dir)
		_process_airborne_physics(delta, move_dir)
		_update_visuals(_air_vel_xz.length())
		return

	# 4. 读取空格冲撞输入（边沿检测 + 输入缓冲；机动 T2 脱缰野马允许在麻痹/禁闪时冲刺脱困）
	var ignore_cc_dash: bool = _has_dodge_node("mobility_t2")
	var can_dash_act: bool = (not input_locked) and (not _is_caught) and (_wall_stun_timer <= 0.0) and (_paralyze_timer <= 0.0 or ignore_cc_dash) and (_net_lock_timer <= 0.0 or ignore_cc_dash)
	if external_control:
		if external_dash:
			external_dash = false
			if can_dash_act:
				_dash_buffer_timer = Tuning.PLAYER_DASH_INPUT_BUFFER
			elif _net_lock_timer > 0.0 and _net_block_popup_cd <= 0.0:
				_net_block_popup_cd = 0.65
				FX.spawn_popup(global_position + Vector3(0.0, 2.0, 0.0), "电击网禁闪中!", false, Palette.NET_LASER_GREEN)
	else:
		var space_down: bool = Keys.down("dash")
		if space_down and not _dash_key_was_down:
			if can_dash_act:
				_dash_buffer_timer = Tuning.PLAYER_DASH_INPUT_BUFFER
			elif _net_lock_timer > 0.0 and _net_block_popup_cd <= 0.0:
				_net_block_popup_cd = 0.65
				SFX.play("net_hit", -3.0)
				FX.spawn_popup(global_position + Vector3(0.0, 2.0, 0.0), "电击网禁闪中!", false, Palette.NET_LASER_GREEN)
		_dash_key_was_down = space_down

	if can_dash_act and _dash_buffer_timer > 0.0 and _dash_styles.second_press():
		_dash_buffer_timer = 0.0
	if can_dash_act and _dash_timer <= 0.0 and _dash_charges > 0 and _dash_buffer_timer > 0.0:
		_dash_buffer_timer = 0.0
		_start_dash(move_dir)

	# 5. 冲撞期间专属运动、残影与肩撞判定（冲撞中不触发普通挥击）
	if _dash_timer > 0.0:
		_process_dash_physics(delta)
		if _dash_timer <= 0.0 or not _dash_styles.can_fight(): # 踩着滑板时继续往下走，能边滑边打
			_update_visuals(Tuning.PLAYER_MAX_SPEED)
			return

	if _weapon_silence_timer > 0.0:
		_weapon_silence_timer = maxf(0.0, _weapon_silence_timer - delta)
	if _weapon_silence_popup_cd > 0.0:
		_weapon_silence_popup_cd = maxf(0.0, _weapon_silence_popup_cd - delta)
	if _sage_euler_cd > 0.0:
		_sage_euler_cd = maxf(0.0, _sage_euler_cd - delta)
	if _sage_schrodinger_cd > 0.0:
		_sage_schrodinger_cd = maxf(0.0, _sage_schrodinger_cd - delta)

	# 6. 多武器攻击：左键轮流挥动近战（电锯按住持续转），自动武器各自按冷却自动朝鼠标开火（费马页边空白内暂禁）
	var want_attack: bool = false
	if can_act:
		want_attack = external_attack if external_control else Keys.down("attack")
	if _weapon_silence_timer > 0.0:
		if want_attack and _weapon_silence_popup_cd <= 0.0:
			_weapon_silence_popup_cd = 0.9
			FX.spawn_popup(global_position + Vector3(0.0, 2.0, 0.0), "页边太小写不下 · 禁武!", false, Palette.WARNING_AMBER)
		_chainsaw_burst_timer = 0.0
	else:
		if want_attack:
			_process_melee_attack_input(delta)
		else:
			_chainsaw_burst_timer = 0.0
			_chainsaw_spin_time = maxf(0.0, _chainsaw_spin_time - delta * 2.5)
		if can_act and not RunState.run_ended:
			_process_auto_weapons()
	if _dash_timer > 0.0: # 滑板的位移前面已经走过了
		_update_visuals(Tuning.PLAYER_MAX_SPEED)
		return

	# 7. 水平加速度/减速惯性移动（叠加 VII 战车、贪得无厌与机动 T1 加速，受警犬减速与瓦砾堆减速影响）
	var speed_bonus_mult: float = RunState.build.get_move_speed_mult() if RunState.build != null else 1.0
	if _mobility_speed_buff_timer > 0.0:
		speed_bonus_mult *= (1.0 + Tuning.DODGE_MOBILITY_T1_SPEED_BONUS)
	if is_instance_valid(_meme_runtime):
		speed_bonus_mult *= _meme_runtime.get_move_speed_mult()
	var gas_slow: float = Tuning.TROOP_GAS_SLOW_MULT if _tear_gas_timer > 0.0 else 1.0
	var max_spd: float = Tuning.PLAYER_MAX_SPEED * speed_bonus_mult * (_slow_mult if _slow_timer > 0.0 else 1.0) * _terrain_slow_mult * gas_slow
	var wet_resp: float = get_wet_floor_response_mult()
	var base_vel := Vector3(velocity.x, 0.0, velocity.z)
	if move_dir.length_squared() > 0.001:
		var eff_accel: float = Tuning.PLAYER_ACCEL * wet_resp
		if base_vel.length_squared() > 0.04 and base_vel.normalized().dot(move_dir) < 0.35:
			eff_accel *= Tuning.PLAYER_TURN_ACCEL_MULT
		base_vel = base_vel.move_toward(move_dir * max_spd, eff_accel * delta)
	else:
		base_vel = base_vel.move_toward(Vector3.ZERO, Tuning.PLAYER_DECEL * wet_resp * delta)

	# 8. 叠加撞砖墙弹回、外部强力击退（盾挡/坦克撞击）、受击轻推、挥击前冲或命中反推速度
	var impulse_vel := Vector3.ZERO
	if _wall_bounce_timer > 0.0:
		_wall_bounce_timer = maxf(0.0, _wall_bounce_timer - delta)
		var wb_spd: float = Tuning.PLAYER_DASH_BOUNCE_DIST / maxf(Tuning.PLAYER_DASH_BOUNCE_DURATION, 0.001)
		impulse_vel = _wall_bounce_dir * wb_spd
		base_vel = Vector3.ZERO
	elif _ext_knock_timer > 0.0:
		_ext_knock_timer = maxf(0.0, _ext_knock_timer - delta)
		impulse_vel = _ext_knock_dir * _ext_knock_speed
		base_vel *= 0.25
	elif _hurt_knock_timer > 0.0:
		_hurt_knock_timer = maxf(0.0, _hurt_knock_timer - delta)
		var hk_spd: float = Tuning.PLAYER_HURT_KNOCKBACK_DIST / maxf(Tuning.PLAYER_HURT_KNOCKBACK_DURATION, 0.001)
		impulse_vel = _hurt_knock_dir * hk_spd
	elif _recoil_timer > 0.0:
		_recoil_timer = maxf(0.0, _recoil_timer - delta)
		if move_dir.length_squared() < 0.001:
			var recoil_spd: float = Tuning.PLAYER_HIT_RECOIL_DIST / maxf(Tuning.PLAYER_HIT_RECOIL_DURATION, 0.001)
			impulse_vel = -_lunge_dir * recoil_spd
	elif _lunge_timer > 0.0:
		_lunge_timer = maxf(0.0, _lunge_timer - delta)
		var lunge_spd: float = Tuning.PLAYER_SWING_LUNGE_DIST / maxf(Tuning.PLAYER_SWING_LUNGE_DURATION, 0.001)
		impulse_vel = _lunge_dir * lunge_spd
	if _water_push_timer > 0.0:
		impulse_vel += _water_push_vel

	var vel_y: float = velocity.y
	if not is_on_floor():
		vel_y -= 9.8 * delta
	else:
		vel_y = 0.0

	velocity = Vector3(base_vel.x + impulse_vel.x, vel_y, base_vel.z + impulse_vel.z)
	move_and_slide()
	# 碰到木栅栏（一碰就断）直接撞碎，碰到警察检查逆位诅咒掉钱
	for i: int in range(get_slide_collision_count()):
		var col: KinematicCollision3D = get_slide_collision(i)
		var collider: Object = col.get_collider()
		if collider is Breakable:
			var b: Breakable = collider as Breakable
			if not b.is_broken() and b.mat_type == BreakableMaterials.Type.FENCE:
				var push_dir: Vector3 = base_vel.normalized() if base_vel.length_squared() > 0.04 else _aim_dir
				b.take_hit(b.max_hp, push_dir, col.get_position(), false, 1.3)
		elif collider is Node and (collider as Node).is_in_group(&"police"):
			on_police_contact((collider as Node3D).global_position)
	# 剥离冲刺/反推，避免残留在基础惯性里
	velocity = Vector3(base_vel.x, velocity.y, base_vel.z)
	if global_position.y < -0.35:
		global_position.y = Tuning.BLOCK_ROAD_Y

	# 9. 更新纸片人朝向与动作、3D 球棒与 3D 挥痕
	_update_visuals(base_vel.length())


func _try_throw_bomb() -> void:
	if bomb_count <= 0 or _bomb_throw_cd > 0.0 or _is_caught or RunState.run_ended:
		return
	var target_layer: Node3D = FX.get_bombs_layer()
	if not is_instance_valid(target_layer):
		return

	bomb_count -= 1
	_bomb_throw_cd = Tuning.BOMB_THROW_COOLDOWN
	RunState.set_last_weapon_name("炸弹")
	bombs_changed.emit(bomb_count, max_bombs)

	var target_pt: Vector3 = external_bomb_target if (external_control and external_bomb_target != Vector3.ZERO) else _aim_world_pos
	var flat_to := Vector3(target_pt.x - global_position.x, 0.0, target_pt.z - global_position.z)
	var throw_dir: Vector3 = flat_to.normalized() if flat_to.length_squared() > 0.0025 else _aim_dir
	var ground_y: float = FX.sample_ground_y(target_pt, 0.0)
	var clamped_target := Vector3(target_pt.x, ground_y, target_pt.z)
	var start_pos: Vector3 = global_position + Vector3(0.0, 1.05, 0.0) + throw_dir * 0.45

	# 炸弹跳在空中扔炸弹：若瞄准方向附近有活跃直升机，自动抬高弹道飞向空中直升机
	if _airborne:
		if external_control and external_bomb_target.y >= 2.0:
			clamped_target = external_bomb_target
		else:
			var best_heli: Node3D = null
			var best_score: float = INF
			for h_node: Node in get_tree().get_nodes_in_group(&"helicopters"):
				if not is_instance_valid(h_node) or not (h_node is Node3D):
					continue
				if h_node.has_method("is_destroyed") and bool(h_node.call("is_destroyed")):
					continue
				var h3d: Node3D = h_node as Node3D
				var to_h_xz := Vector3(h3d.global_position.x - global_position.x, 0.0, h3d.global_position.z - global_position.z)
				var d_h: float = to_h_xz.length()
				if d_h > 16.0:
					continue
				var aim_d: float = Vector2(h3d.global_position.x - target_pt.x, h3d.global_position.z - target_pt.z).length()
				var ang_ok: bool = (d_h < 2.5) or (throw_dir.angle_to(to_h_xz / maxf(d_h, 0.01)) <= deg_to_rad(42.0))
				if (aim_d <= 5.0 or ang_ok) and d_h < best_score:
					best_score = d_h
					best_heli = h3d
			if best_heli != null:
				clamped_target = best_heli.global_position

	var bomb: Bomb = BombScript.new()
	bomb.name = "Bomb_Throw_%d" % Time.get_ticks_msec()
	bomb.air_thrown = _airborne
	target_layer.add_child(bomb)
	bomb.setup_throw(start_pos, clamped_target, Tuning.BOMB_THROW_FUSE)

	SFX.play("bomb_throw")
	if _char_sprite != null:
		_char_sprite.play("swing")
	bomb_thrown.emit(bomb)


func _try_drop_bomb(move_dir: Vector3) -> void:
	if _airborne and _arcana.try_air_bomb(move_dir):
		return
	if bomb_count <= 0 or _bomb_drop_cd > 0.0 or _is_caught or RunState.run_ended:
		return
	var target_layer: Node3D = FX.get_bombs_layer()
	if not is_instance_valid(target_layer):
		return

	bomb_count -= 1
	_bomb_drop_cd = Tuning.BOMB_DROP_COOLDOWN
	RunState.set_last_weapon_name("炸弹")
	bombs_changed.emit(bomb_count, max_bombs)

	# 落在移动方向的身后 0.4m（站立时落在瞄准朝向身后 0.4m，方便原地起跳越墙）
	var fwd_ref: Vector3 = move_dir.normalized() if move_dir.length_squared() > 0.01 else _aim_dir
	fwd_ref.y = 0.0
	if fwd_ref.length_squared() < 0.001:
		fwd_ref = Vector3(0.0, 0.0, -1.0)
	else:
		fwd_ref = fwd_ref.normalized()

	var drop_xz: Vector3 = global_position - fwd_ref * Tuning.BOMB_DROP_BACK_OFFSET
	var gy: float = FX.sample_ground_y(drop_xz, global_position.y)
	var drop_pos := Vector3(drop_xz.x, maxf(global_position.y, gy) + 0.22, drop_xz.z)

	var bomb: Bomb = BombScript.new()
	bomb.name = "Bomb_Drop_%d" % Time.get_ticks_msec()
	target_layer.add_child(bomb)
	bomb.setup_drop(drop_pos, Tuning.BOMB_DROP_FUSE)

	SFX.play("bomb_bounce", -4.5)
	bomb_dropped.emit(bomb)


func apply_bomb_blast(blast_origin: Vector3, blast_radius: float, _is_car_blast: bool = false, force_no_self_damage: bool = false) -> void:
	if _is_caught or RunState.run_ended:
		return
	if is_driving():
		return

	var eff_r: float = maxf(blast_radius, 0.5)
	var diff_xz := Vector3(global_position.x - blast_origin.x, 0.0, global_position.z - blast_origin.z)
	var dist: float = diff_xz.length()
	var launch_dir: Vector3
	if dist > 0.08:
		launch_dir = diff_xz / dist
	elif _last_move_dir.length_squared() > 0.01:
		launch_dir = _last_move_dir
	else:
		launch_dir = _aim_dir

	# 离得越近飞得越高越远；叠加 0 愚者跳高加成与弹簧鞋距离 +30%
	var height_mult: float = RunState.build.get_bomb_jump_height_mult() if RunState.build != null else 1.0
	var dist_mult: float = RunState.build.get_bomb_jump_dist_mult() if RunState.build != null else 1.0
	var close_d: float = Tuning.BOMB_JUMP_CLOSE_DIST
	var proximity: float = clampf(1.0 - maxf(0.0, dist - close_d) / maxf(eff_r - close_d, 0.1), 0.0, 1.0)
	var target_h: float = lerpf(Tuning.BOMB_JUMP_HEIGHT_MIN, Tuning.BOMB_JUMP_HEIGHT_MAX, proximity) * height_mult
	var target_d: float = lerpf(Tuning.BOMB_JUMP_DIST_MIN, Tuning.BOMB_JUMP_DIST_MAX, proximity) * dist_mult
	var g: float = maxf(Tuning.PLAYER_AIR_GRAVITY, 5.0)
	var v_up: float = sqrt(2.0 * g * target_h)
	var est_air_t: float = (2.0 * v_up) / g
	var v_horiz: float = target_d / maxf(est_air_t, 0.15)

	# 分档自伤（叠加 0 愚者减自伤、弹簧鞋免自伤、以牙还牙免自伤）
	var norm_d: float = clampf(dist / eff_r, 0.0, 1.0)
	var raw_self_dmg: int = Tuning.BOMB_SELF_DAMAGE_EDGE
	if norm_d <= 0.38:
		raw_self_dmg = Tuning.BOMB_SELF_DAMAGE_CLOSE
	elif norm_d <= 0.72:
		raw_self_dmg = Tuning.BOMB_SELF_DAMAGE_MID
	var build_self_mult: float = RunState.build.get_bomb_self_damage_mult() if RunState.build != null else 1.0
	var total_self_mult: float = 0.0 if force_no_self_damage else clampf(bomb_self_damage_mult * build_self_mult, 0.0, 2.0)
	var self_dmg: int = int(roundf(float(raw_self_dmg) * total_self_mult))

	if RunState.build != null and RunState.build.has_item("spring_boots"):
		FX.spawn_popup(global_position + Vector3(0.0, 1.85, 0.0), "弹簧鞋!", false, Palette.ARCANA_FOOL)
		RunState.build.notify_item_triggered("spring_boots", global_position)

	if self_dmg > 0 and _hurt_iframe_timer <= 0.0:
		hp = maxi(0, hp - self_dmg)
		last_damage_source = "bomb_self"
		_hurt_iframe_timer = Tuning.PLAYER_HURT_IFRAME
		player_damaged_by.emit("bomb_self", self_dmg)
		if hp <= 0 and (_try_vitality_lethal_save() or _try_meme_lethal_save() or _try_cicada_escape()):
			hp_changed.emit(hp, max_hp)
			player_hurt.emit(self_dmg, blast_origin, false)
		else:
			hp_changed.emit(hp, max_hp)
			player_hurt.emit(self_dmg, blast_origin, false)
			if hp <= 0:
				if _dash_timer > 0.0:
					_end_dash(false)
				_airborne = false
				if _landing_marker != null:
					_landing_marker.visible = false
				_is_caught = true
				input_locked = true
				_paralyze_timer = 0.0
				_slow_timer = 0.0
				_wall_stun_timer = 0.0
				_wall_bounce_timer = 0.0
				if _char_sprite != null:
					_char_sprite.set_air_height(0.0)
					_char_sprite.set_paralyzed(false)
					_char_sprite.set_squashed_flat(true)
				player_caught.emit()
				return

	if _dash_timer > 0.0:
		_end_dash(false)
	_lunge_timer = 0.0
	_recoil_timer = 0.0
	_wall_bounce_timer = 0.0
	_hurt_knock_timer = 0.0

	_airborne = true
	_air_dash_used_this_jump = false
	_air_dash_timer = 0.0
	_air_time = 0.0
	_air_wind_sfx_timer = 0.28
	_air_apex_emitted = false
	_air_vel_xz = launch_dir * v_horiz
	_air_launch_speed = v_horiz
	_air_prev_vel_y = v_up
	_jump_start_pos = global_position
	_jump_start_dist = dist
	_jump_max_height = 0.0
	_jump_self_damage = self_dmg

	# 空中屏蔽警察碰撞层（32），避免空中被警察挡住或抓到
	collision_mask = 1 | 4
	global_position.y += 0.08
	velocity = Vector3(_air_vel_xz.x, v_up, _air_vel_xz.z)

	SFX.play("bomb_jump_whoosh")
	FX.spawn_dust(global_position, launch_dir, 14, Palette.DASH_DUST, Vector3(0.42, 0.22, 0.42))
	if _char_sprite != null:
		_char_sprite.play("jump")
	bomb_jump_started.emit(dist, self_dmg)


func _start_air_dash(move_dir: Vector3) -> void:
	if not _airborne or not _has_dodge_node("mobility_t5") or _air_dash_used_this_jump or _dash_charges <= 0:
		return
	var dir: Vector3 = move_dir if move_dir.length_squared() > 0.001 else (_air_vel_xz if _air_vel_xz.length_squared() > 0.01 else _aim_dir)
	dir.y = 0.0
	_air_dash_dir = dir.normalized() if dir.length_squared() > 0.0001 else Vector3(0.0, 0.0, -1.0)
	_air_dash_used_this_jump = true
	_air_dash_timer = Tuning.DODGE_MOBILITY_T5_AIR_DASH_DUR
	_air_dash_ghost_timer = 0.01
	_dash_iframe_timer = maxf(_dash_iframe_timer, _air_dash_timer + 0.08)
	_dash_charges = maxi(0, _dash_charges - 1)
	if _dash_charge_timer <= 0.0:
		_dash_charge_timer = _get_effective_dash_cooldown()
	_dash_cooldown = 0.0 if _dash_charges > 0 else _dash_charge_timer
	dash_charges_changed.emit(_dash_charges, _dash_max_charges)
	dash_count += 1

	var air_dash_spd: float = Tuning.DODGE_MOBILITY_T5_AIR_DASH_DIST / maxf(Tuning.DODGE_MOBILITY_T5_AIR_DASH_DUR, 0.05)
	_air_vel_xz = _air_dash_dir * air_dash_spd
	velocity = Vector3(_air_vel_xz.x, 0.0, _air_vel_xz.z)
	SFX.play("dash_whoosh", 1.0, 1.22)
	FX.spawn_sparks(global_position + Vector3(0.0, 0.7, 0.0), -_air_dash_dir, 16, Palette.DODGE_BRANCH_MOBILITY)
	FX.spawn_popup(global_position + Vector3(0.0, 1.9, 0.0), "凌波空闪!", true, Palette.DODGE_BRANCH_MOBILITY)
	if RunState.build != null:
		RunState.build.notify_dodge_node_triggered("mobility_t5", global_position)
	dash_started.emit(_air_dash_dir)


func _process_airborne_physics(delta: float, move_dir: Vector3) -> void:
	_air_time += delta
	var g: float = maxf(Tuning.PLAYER_AIR_GRAVITY, 5.0)
	var next_vy: float = velocity.y - g * delta

	if _air_dash_timer > 0.0:
		_air_dash_timer = maxf(0.0, _air_dash_timer - delta)
		var air_dash_spd: float = Tuning.DODGE_MOBILITY_T5_AIR_DASH_DIST / maxf(Tuning.DODGE_MOBILITY_T5_AIR_DASH_DUR, 0.05)
		_air_vel_xz = _air_dash_dir * air_dash_spd
		next_vy = 0.0
		_air_dash_ghost_timer -= delta
		if _air_dash_ghost_timer <= 0.0 and _char_sprite != null:
			_air_dash_ghost_timer = 0.05
			var tex: ImageTexture = _char_sprite.capture_ghost_texture()
			if tex != null:
				FX.spawn_dash_ghost(_char_sprite.get_sprite_world_position(), tex, _char_sprite.get_sprite_pixel_size(), Palette.DODGE_BRANCH_MOBILITY, 0.72, 0.28, 1.5)
	else:
		# 空中允许 WASD 以地面 30% 的加速度小幅操控方向
		if move_dir.length_squared() > 0.001:
			var air_accel: float = Tuning.PLAYER_ACCEL * Tuning.PLAYER_AIR_CONTROL_RATIO
			_air_vel_xz += move_dir * (air_accel * delta)
			var max_air_spd: float = maxf(_air_launch_speed, Tuning.PLAYER_MAX_SPEED) * 1.12
			if _air_vel_xz.length() > max_air_spd:
				_air_vel_xz = _air_vel_xz.normalized() * max_air_spd

	# 检测到达最高点（vy 由正转负），通知外部与自动演示截 06_bomb_jump_air.png
	if _air_prev_vel_y > 0.0 and next_vy <= 0.0 and not _air_apex_emitted:
		_air_apex_emitted = true
		var apex_gy: float = FX.sample_ground_y(global_position, 0.0)
		var apex_h: float = maxf(0.0, global_position.y - apex_gy)
		_jump_max_height = maxf(_jump_max_height, apex_h)
		bomb_jump_apex.emit(global_position, apex_h)
	_air_prev_vel_y = next_vy

	_air_wind_sfx_timer -= delta
	if _air_wind_sfx_timer <= 0.0:
		_air_wind_sfx_timer = 0.44
		SFX.play("air_wind", -6.0)

	velocity = Vector3(_air_vel_xz.x, next_vy, _air_vel_xz.z)
	move_and_slide()

	# 空中撞击直升机检测（玩家在空中离直升机 2m 内算撞上，-50 血）
	for h_node: Node in get_tree().get_nodes_in_group(&"helicopters"):
		if not is_instance_valid(h_node) or not (h_node is Node3D):
			continue
		if h_node.has_method("try_bomb_jump_ram") and bool(h_node.call("try_bomb_jump_ram", global_position)):
			var h3d: Node3D = h_node as Node3D
			var away_h := Vector3(global_position.x - h3d.global_position.x, 0.0, global_position.z - h3d.global_position.z)
			if away_h.length_squared() > 0.01:
				_air_vel_xz = away_h.normalized() * 4.5
			velocity.y = maxf(velocity.y, 2.8)
			break

	# 碰撞处理：越过墙顶时滑离墙沿不站墙头；砸在家具顶上时直接碎掉家具；低空撞墙照常阻挡
	var landed_on_ground: bool = false
	var perched_on_wall: bool = false
	for i: int in range(get_slide_collision_count()):
		var col: KinematicCollision3D = get_slide_collision(i)
		var collider: Object = col.get_collider()
		var n: Vector3 = col.get_normal()

		if collider is Breakable:
			var b: Breakable = collider as Breakable
			if not b.is_broken():
				if b.mat_type == BreakableMaterials.Type.FENCE or n.y > 0.45:
					var crush_dir: Vector3 = _air_vel_xz.normalized() if _air_vel_xz.length_squared() > 0.04 else _aim_dir
					b.take_hit(b.max_hp, crush_dir, col.get_position(), false, 2.2)
					if n.y > 0.45 and global_position.y <= 1.25 and _air_time > 0.12:
						landed_on_ground = true
					continue

		if collider is WallPanelScript and n.y > 0.55:
			# 擦到墙顶边缘：顺着飞行方向推离墙顶，避免站在墙头上
			perched_on_wall = true
			var push_xz: Vector3 = _air_vel_xz.normalized() if _air_vel_xz.length_squared() > 0.04 else _aim_dir
			global_position += push_xz * 0.18
			if _air_vel_xz.length() < 2.2:
				_air_vel_xz = push_xz * 2.5
			continue

		if n.y > 0.65 and not (collider is WallPanelScript) and not (collider is Breakable):
			if _air_time > 0.08:
				landed_on_ground = true

	if not perched_on_wall:
		_air_vel_xz = Vector3(velocity.x, 0.0, velocity.z)

	var cur_gy: float = FX.sample_ground_y(global_position, 0.0)
	var cur_h: float = maxf(0.0, global_position.y - cur_gy)
	_jump_max_height = maxf(_jump_max_height, cur_h)

	if _char_sprite != null:
		_char_sprite.set_air_height(cur_h)
	_update_landing_marker(cur_gy, g)

	if global_position.y < -0.35:
		global_position.y = Tuning.BLOCK_ROAD_Y
		landed_on_ground = true

	if landed_on_ground or (is_on_floor() and not perched_on_wall and _air_time > 0.08 and velocity.y <= 0.1):
		_on_bomb_jump_landed()


func _update_landing_marker(cur_ground_y: float, g: float) -> void:
	if _landing_marker == null:
		return
	if not _airborne:
		_landing_marker.visible = false
		return
	var h_above: float = maxf(0.0, global_position.y - cur_ground_y)
	var vy: float = velocity.y
	var disc: float = maxf(0.0, vy * vy + 2.0 * g * h_above)
	var t_land: float = maxf(0.0, (vy + sqrt(disc)) / maxf(g, 1.0))
	var pred_x: float = clampf(global_position.x + _air_vel_xz.x * t_land, -Tuning.CITY_HALF_WIDTH + 1.0, Tuning.CITY_HALF_WIDTH - 1.0)
	var pred_z: float = clampf(global_position.z + _air_vel_xz.z * t_land, -Tuning.CITY_HALF_DEPTH + 1.0, Tuning.CITY_HALF_DEPTH - 1.0)
	var pred_gy: float = FX.sample_ground_y(Vector3(pred_x, 0.5, pred_z), cur_ground_y)
	_landing_marker.visible = true
	_landing_marker.global_position = Vector3(pred_x, pred_gy + 0.032, pred_z)
	var sc: float = clampf(lerpf(0.85, 1.45, clampf(h_above / 5.0, 0.0, 1.0)), 0.85, 1.45)
	_landing_marker.scale = Vector3(sc, 1.0, sc)


func _on_bomb_jump_landed() -> void:
	_airborne = false
	_air_dash_used_this_jump = false
	_air_dash_timer = 0.0
	collision_mask = 1 | 4 | 32
	if _landing_marker != null:
		_landing_marker.visible = false
	if _char_sprite != null:
		_char_sprite.set_air_height(0.0)
		_char_sprite.play("land")

	# 落地后 0.3 秒无敌
	_hurt_iframe_timer = maxf(_hurt_iframe_timer, Tuning.BOMB_JUMP_LAND_IFRAME)

	var land_pos: Vector3 = global_position
	var slam_r: float = Tuning.BOMB_JUMP_SLAM_RADIUS

	# 落点半径 2.5m 内家具受伤；正好砸在家具上那件直接碎（改用 SpatialQuery）
	var land_near: Dictionary = SpatialQuery.nearby_targets(get_world_3d(), land_pos, slam_r + 0.8, slam_r + 0.8)
	var breakables_snap: Array = land_near["breakables"] as Array
	for node_v: Variant in breakables_snap:
		if not is_instance_valid(node_v) or not (node_v is Breakable):
			continue
		var b: Breakable = node_v as Breakable
		if b.is_broken() or b.mat_type == BreakableMaterials.Type.CAMERA:
			continue
		var closest: Vector3 = b.get_closest_point_to(Vector3(land_pos.x, land_pos.y + 0.6, land_pos.z))
		var d_xz: float = Vector2(closest.x - land_pos.x, closest.z - land_pos.z).length()
		if d_xz > slam_r:
			continue
		var out_dir := Vector3(b.global_position.x - land_pos.x, 0.0, b.global_position.z - land_pos.z)
		out_dir = out_dir.normalized() if out_dir.length_squared() > 0.001 else _aim_dir
		if d_xz <= Tuning.PLAYER_RADIUS + 0.42:
			# 正好砸在家具上：直接砸碎
			b.take_hit(b.max_hp, out_dir, closest, false, 2.4, true)
		else:
			b.take_hit(Tuning.BOMB_JUMP_SLAM_DAMAGE, out_dir, closest, false, 1.85, true)

	# 落点半径 2.5m 内警察被掀翻眩晕 1 秒
	var police_snap: Array = get_tree().get_nodes_in_group(&"police").duplicate()
	for p_var: Variant in police_snap:
		if not is_instance_valid(p_var) or not (p_var is Police):
			continue
		var cop: Police = p_var as Police
		if cop.is_dead() or cop.is_in_caught_pile():
			continue
		var d_cop: float = Vector2(cop.global_position.x - land_pos.x, cop.global_position.z - land_pos.z).length()
		if d_cop <= slam_r:
			cop.take_landing_slam(land_pos, slam_r)

	SFX.play("land_thud")
	FX.spawn_landing_ring(land_pos, slam_r)
	FX.spawn_p5_slam(land_pos, slam_r, false)
	FX.spawn_dust(land_pos + Vector3(0.0, 0.2, 0.0), Vector3.UP, 26, Palette.DASH_DUST, Vector3(1.05, 0.25, 1.05))
	FX.trigger_hitstop(Tuning.HITSTOP_LAND_SLAM_DURATION)
	FX.add_trauma(Tuning.SHAKE_TRAUMA_LAND_SLAM)
	RunState.emit_noise(Tuning.BOMB_JUMP_LAND_NOISE, land_pos)

	# 机动 T3 烈火战车：炸弹跳落地同样撒出火圈
	if _has_dodge_node("mobility_t3"):
		for fi: int in range(6):
			var fang: float = TAU * float(fi) / 6.0
			var fpos: Vector3 = land_pos + Vector3(cos(fang) * 1.55, 0.0, sin(fang) * 1.55)
			_spawn_fire_trail_patch(fpos)
		if RunState.build != null:
			RunState.build.notify_dodge_node_triggered("mobility_t3", land_pos)

	var horiz_dist: float = Vector2(land_pos.x - _jump_start_pos.x, land_pos.z - _jump_start_pos.z).length()
	var stats: Dictionary = {
		"start_dist": _jump_start_dist,
		"apex_height": _jump_max_height,
		"horiz_dist": horiz_dist,
		"self_damage": _jump_self_damage,
	}
	bomb_jump_landed.emit(stats)
	velocity = Vector3(_air_vel_xz.x * 0.45, 0.0, _air_vel_xz.z * 0.45)


func _start_dash(move_dir: Vector3) -> void:
	var dir: Vector3 = move_dir if move_dir.length_squared() > 0.001 else _aim_dir
	dir.y = 0.0
	_dash_dir = dir.normalized() if dir.length_squared() > 0.0001 else Vector3(0.0, 0.0, -1.0)

	# 消耗 1 层充能并启动冷却回复
	_dash_charges = maxi(0, _dash_charges - 1)
	if _dash_charge_timer <= 0.0:
		_dash_charge_timer = _get_effective_dash_cooldown()
	_dash_cooldown = 0.0 if _dash_charges > 0 else _dash_charge_timer
	dash_charges_changed.emit(_dash_charges, _dash_max_charges)

	# 机动 T1：连续两段闪避计数
	if _dash_chain_window > 0.0:
		_dash_chain_count += 1
	else:
		_dash_chain_count = 1
	_dash_chain_window = 1.35

	# 计算本次冲撞距离、时长与铁肩 T4 / T5 形态
	_dash_current_distance = Tuning.PLAYER_DASH_DISTANCE * (RunState.build.get_dash_distance_mult() if RunState.build != null else 1.0) * float(get_meta("nailong_dash_distance", 1.0))
	_dash_current_duration = Tuning.PLAYER_DASH_DURATION
	_dash_iron_t4_stacks = 0
	_dash_iron_t4_refund_accum = 0.0
	_dash_is_truck = false
	_dash_truck_wave_timer = 0.0

	if _has_dodge_node("iron_t4"):
		_dash_current_distance *= (1.0 + Tuning.DODGE_IRON_T4_DIST_ADD)
		_dash_current_duration *= 1.15

	if _has_dodge_node("iron_t5"):
		_iron_t5_dash_counter += 1
		if _iron_t5_dash_counter % maxi(1, Tuning.DODGE_IRON_T5_EVERY_N) == 0:
			_dash_is_truck = true
			_dash_current_duration = Tuning.DODGE_IRON_T5_DURATION
			_dash_current_distance = maxf(_dash_current_distance * 1.55, 8.2)
			_dash_truck_wave_timer = 0.05

	# 爱因斯坦之力：冲刺时周围时间变慢 1 秒
	if RunState.build != null and RunState.build.has_sage_gift("sage_einstein"):
		FX.spawn_landing_ring(global_position, 5.2)
		FX.spawn_popup(global_position + Vector3(0.0, 2.0, 0.0), "相对论缓时 1s!", false, Palette.PERFECT_DODGE_CYAN_GOLD)
		var field := TextbookAttacks.SageTimeField.new()
		FX.get_vfx_layer().add_child(field)
		field.setup_field(global_position)


	_dash_styles.begin(move_dir)
	_dash_timer = _dash_current_duration
	_dash_iframe_timer = maxf(maxf(Tuning.PLAYER_DASH_IFRAME, _dash_current_duration if _dash_is_truck else 0.0), _dash_styles.iframe())
	_dash_hit_ids.clear()
	_lunge_timer = 0.0
	_recoil_timer = 0.0
	_wall_bounce_timer = 0.0
	dash_count += 1
	RunState.set_last_weapon_name("异世界直通车" if _dash_is_truck else "冲刺")

	# 平衡 1 + 幻影 T1：记录冲刺起点快照与完美闪避判定窗口
	_dash_start_pos = global_position
	_dash_start_sprite_pos = _char_sprite.get_sprite_world_position() if _char_sprite != null else (global_position + Vector3(0.0, 0.9, 0.0))
	_dash_start_ghost_tex = _char_sprite.capture_ghost_texture() if _char_sprite != null else null
	var extra_win: float = Tuning.DODGE_PHANTOM_T1_WINDOW_ADD if _has_dodge_node("phantom_t1") else 0.0
	_perfect_dodge_window_timer = Tuning.PLAYER_PERFECT_DODGE_WINDOW + extra_win
	_perfect_dodge_triggered_this_dash = false

	# 冲撞期间临时忽略家具与警察碰撞体，避免被它们挡停（仍碰撞世界墙层 1）
	collision_mask = 1

	# 起步表现：脚下尘土 + 速度线 + 残影计数 + 推镜头 + 破风声
	FX.spawn_dust(global_position + Vector3(0.0, 0.2, 0.0), -_dash_dir, 14, Palette.DASH_DUST, Vector3(0.32, 0.16, 0.32))
	HeroFx.dash(FX.get_vfx_layer(), self, _dash_dir)
	FX.add_camera_push(_dash_dir, Tuning.CAMERA_DASH_PUSH * (1.45 if _dash_is_truck else 1.0))
	SFX.play("dash_whoosh", 2.0 if _dash_is_truck else 0.0, 0.78 if _dash_is_truck else 0.0)
	if _char_sprite != null:
		if absf(_dash_dir.x) > absf(_dash_dir.z):
			_char_sprite.set_facing(CharacterSprite.Facing.RIGHT if _dash_dir.x > 0.0 else CharacterSprite.Facing.LEFT)
		else:
			_char_sprite.set_facing(CharacterSprite.Facing.FRONT if _dash_dir.z >= 0.0 else CharacterSprite.Facing.BACK)
		_char_sprite.play("dash")
		if _dash_is_truck:
			_char_sprite.trigger_flash(Palette.DODGE_IRON_TRUCK_RED, 0.95)

	if _dash_is_truck:
		FX.add_trauma(0.45)
		FX.spawn_popup(global_position + Vector3(0.0, 2.25, 0.0), "异世界直通车!!", true, Palette.DODGE_IRON_TRUCK_RED)
		if RunState.build != null:
			RunState.build.notify_dodge_node_triggered("iron_t5", global_position)

	# 幻影 T2 替身草人：在闪避起点留下 2.5s 纸片人嘲讽残影
	if _has_dodge_node("phantom_t2"):
		_spawn_phantom_decoy(_dash_start_pos)

	# 机动 T3 烈火战车：起步先留一团火并开始按步长撒火带
	_dash_fire_dist_accum = 0.0
	_last_dash_pos = global_position
	if _has_dodge_node("mobility_t3"):
		_spawn_fire_trail_patch(_dash_start_pos)
		if RunState.build != null:
			RunState.build.notify_dodge_node_triggered("mobility_t3", _dash_start_pos)

	# 机动 T4 装填漂移：缩短所有自动武器 45% 剩余冷却 + 顺手射出 50% 伤害迷你齐射
	if _has_dodge_node("mobility_t4"):
		_trigger_mobility_t4_drift()

	_dash_ghosts_left = maxi(1, Tuning.PLAYER_DASH_GHOST_COUNT + (3 if _dash_is_truck else 0))
	# 延迟 1 帧（约 0.02s）拍第一张纸片人快照，确保 SubViewport 已按新冲刺朝向与形变完成重绘
	_dash_ghost_timer = 0.02

	# 幻影 T5 超频态：所有闪避自动视为完美闪避
	if _overclock_timer > 0.0:
		_trigger_perfect_dodge(true)
	else:
		_check_perfect_dodge_trigger()
	_dash_styles.launched()
	dash_started.emit(_dash_dir)


func _check_perfect_dodge_trigger() -> bool:
	if _perfect_dodge_triggered_this_dash or _perfect_dodge_internal_cd > 0.0 or _is_caught or RunState.run_ended:
		return false

	# 条件 a：近战警察处于攻击前摇最后 0.20s（幻影 T1 +0.06s），且玩家在攻击半径 + 0.45m 内
	var melee_win: float = Tuning.PERFECT_DODGE_MELEE_WINDOW + (Tuning.DODGE_PHANTOM_T1_WINDOW_ADD if _has_dodge_node("phantom_t1") else 0.0)
	for p_v: Variant in get_tree().get_nodes_in_group(&"police"):
		if not is_instance_valid(p_v) or not (p_v is Police):
			continue
		var cop: Police = p_v as Police
		if not cop.is_in_melee_windup():
			continue
		var rem: float = cop.get_windup_remaining()
		if rem < 0.0 or rem > melee_win:
			continue
		var reach: float = cop.get_attack_hit_reach() + Tuning.PERFECT_DODGE_MELEE_EXTRA_REACH
		var d_now: float = Vector2(global_position.x - cop.global_position.x, global_position.z - cop.global_position.z).length()
		var d_start: float = Vector2(_dash_start_pos.x - cop.global_position.x, _dash_start_pos.z - cop.global_position.z).length()
		if minf(d_now, d_start) <= reach:
			_trigger_perfect_dodge()
			return true

	# 条件 b：敌方子弹/炮弹距玩家 ≤ 1.6m 且正飞向玩家；或飞来中的坦克炮弹 ≤ 0.25s 落地且玩家在爆炸圈内
	for pr_v: Variant in get_tree().get_nodes_in_group(&"projectiles"):
		if not is_instance_valid(pr_v) or not (pr_v is Node3D):
			continue
		var proj: Node3D = pr_v as Node3D
		if proj.has_method("is_parried") and bool(proj.call("is_parried")):
			continue
		var vel_v: Variant = proj.get(&"velocity")
		var p_vel: Vector3 = vel_v as Vector3 if vel_v is Vector3 else Vector3.ZERO
		var vel_xz := Vector3(p_vel.x, 0.0, p_vel.z)
		var to_cur := Vector3(global_position.x - proj.global_position.x, 0.0, global_position.z - proj.global_position.z)
		var to_start := Vector3(_dash_start_pos.x - proj.global_position.x, 0.0, _dash_start_pos.z - proj.global_position.z)
		var use_vec: Vector3 = to_cur if to_cur.length_squared() <= to_start.length_squared() else to_start
		var dist_pr: float = use_vec.length()
		var pr_is_net: bool = proj.has_method("is_net") and bool(proj.call("is_net"))
		var pd_proj_r: float = Tuning.PERFECT_DODGE_PROJ_RADIUS + (0.45 if pr_is_net else 0.0)
		if dist_pr <= pd_proj_r:
			var heading_toward: bool = dist_pr <= (1.05 if pr_is_net else 0.75)
			if not heading_toward and vel_xz.length_squared() > 0.01 and dist_pr > 0.01:
				heading_toward = vel_xz.normalized().dot(use_vec / dist_pr) > 0.25
			if heading_toward:
				_trigger_perfect_dodge()
				return true
		if proj.has_method("get_shell_impact_time_left"):
			var t_left: float = float(proj.call("get_shell_impact_time_left"))
			if t_left >= 0.0 and t_left <= Tuning.PERFECT_DODGE_SHELL_TIME_LEFT:
				var tp_v: Variant = proj.get(&"target_pos")
				var tp: Vector3 = tp_v as Vector3 if tp_v is Vector3 else proj.global_position
				var d_sh_cur: float = Vector2(global_position.x - tp.x, global_position.z - tp.z).length()
				var d_sh_st: float = Vector2(_dash_start_pos.x - tp.x, _dash_start_pos.z - tp.z).length()
				if minf(d_sh_cur, d_sh_st) <= Tuning.TANK_SHELL_BLAST_RADIUS:
					_trigger_perfect_dodge()
					return true

	# 条件 c：玩家位于装甲车炮弹落地红圈内且距爆炸 ≤ 0.25s
	for t_v: Variant in get_tree().get_nodes_in_group(&"tanks"):
		if not is_instance_valid(t_v) or not t_v.has_method("get_shell_warning_info"):
			continue
		var info: Dictionary = t_v.call("get_shell_warning_info") as Dictionary
		if not bool(info.get("active", false)):
			continue
		var t_warn: float = float(info.get("time_left", 99.0))
		if t_warn < 0.0 or t_warn > Tuning.PERFECT_DODGE_SHELL_TIME_LEFT:
			continue
		var warn_pos: Vector3 = info.get("pos", Vector3.ZERO) as Vector3
		var warn_r: float = float(info.get("radius", Tuning.TANK_SHELL_BLAST_RADIUS))
		var d_w_cur: float = Vector2(global_position.x - warn_pos.x, global_position.z - warn_pos.z).length()
		var d_w_st: float = Vector2(_dash_start_pos.x - warn_pos.x, _dash_start_pos.z - warn_pos.z).length()
		if minf(d_w_cur, d_w_st) <= warn_r:
			_trigger_perfect_dodge()
			return true

	# 条件 e：耄耋 Boss 正在近距离危险出招或冲撞中
	for mb_v: Variant in get_tree().get_nodes_in_group(&"maodie_boss"):
		if is_instance_valid(mb_v) and mb_v.has_method("is_telegraphing_near"):
			if bool(mb_v.call("is_telegraphing_near", global_position)) or bool(mb_v.call("is_telegraphing_near", _dash_start_pos)):
				_trigger_perfect_dodge()
				return true

	# 条件 e2：警用机甲 Boss 危险出招预警区内
	for mc_v: Variant in get_tree().get_nodes_in_group(&"police_mechs"):
		if is_instance_valid(mc_v) and mc_v.has_method("is_telegraphing_near"):
			if bool(mc_v.call("is_telegraphing_near", global_position)) or bool(mc_v.call("is_telegraphing_near", _dash_start_pos)):
				_trigger_perfect_dodge()
				return true

	# 条件 d：玩家位于特警燃烧瓶橙红预警圈内且距炸裂 ≤ 0.25s
	for m_v: Variant in get_tree().get_nodes_in_group(&"molotov_warnings"):
		if not is_instance_valid(m_v) or not m_v.has_method("get_warning_info"):
			continue
		var minfo: Dictionary = m_v.call("get_warning_info") as Dictionary
		if not bool(minfo.get("active", false)):
			continue
		var m_left: float = float(minfo.get("time_left", 99.0))
		if m_left < 0.0 or m_left > Tuning.PERFECT_DODGE_SHELL_TIME_LEFT:
			continue
		var m_pos: Vector3 = minfo.get("pos", Vector3.ZERO) as Vector3
		var m_rad: float = float(minfo.get("radius", Tuning.SWAT_MOLOTOV_RADIUS))
		var d_m_cur: float = Vector2(global_position.x - m_pos.x, global_position.z - m_pos.z).length()
		var d_m_st: float = Vector2(_dash_start_pos.x - m_pos.x, _dash_start_pos.z - m_pos.z).length()
		if minf(d_m_cur, d_m_st) <= m_rad:
			_trigger_perfect_dodge()
			return true

	return false


## 打得动的大家伙：Boss，还有天上的直升机（只看水平距离）
func _boss_targets() -> Array[Node]:
	return get_tree().get_nodes_in_group(&"maodie_boss") + get_tree().get_nodes_in_group(&"helicopters")


func _trigger_perfect_dodge(from_overclock: bool = false) -> void:
	_perfect_dodge_triggered_this_dash = true
	_perfect_dodge_internal_cd = 0.20 if from_overclock else Tuning.PERFECT_DODGE_INTERNAL_CD
	perfect_dodge_count += 1
	_perfect_dodge_streak = (_perfect_dodge_streak + 1) if _perfect_dodge_streak_timer > 0.0 else 1
	_perfect_dodge_streak_timer = Tuning.PERFECT_DODGE_STREAK_WINDOW
	RunState.record_perfect_dodge()
	clear_net_snare("完美闪避解网!")

	var has_p_t1: bool = _has_dodge_node("phantom_t1")
	# 奖励 1：子弹时间（幻影 T1 延长至 0.40s）
	var slow_dur: float = Tuning.DODGE_PHANTOM_T1_SLOWMO if has_p_t1 else Tuning.PERFECT_DODGE_SLOWMO_DURATION
	FX.trigger_perfect_dodge_slowmo(Tuning.PERFECT_DODGE_SLOWMO_SCALE, slow_dur)

	# 奖励 2：返还冲刺 CD（基础 50%，幻影 T1 提至 70%）
	var refund_ratio: float = Tuning.DODGE_PHANTOM_T1_CD_REFUND if has_p_t1 else Tuning.PERFECT_DODGE_CD_REFUND
	_refund_dash_cooldown_ratio(refund_ratio)
	if has_p_t1 and RunState.build != null:
		RunState.build.notify_dodge_node_triggered("phantom_t1", _dash_start_pos)

	# 奖励 3：2s 反击状态（下一次近战或自动武器攻击必暴击 ×1.75 且回 3 HP）
	_counter_buff_timer = Tuning.PERFECT_DODGE_COUNTER_DURATION

	# 幻影 T3 顺手牵弹：自动折射附近敌方弹丸回最近敌人并 +¥120
	if _has_dodge_node("phantom_t3"):
		_try_phantom_t3_reflect_projectiles()

	# 幻影 T4 居合追身：完美闪避后 1.5s 内下一次攻击附加穿透残影斩
	if _has_dodge_node("phantom_t4"):
		_iaido_slash_timer = Tuning.DODGE_PHANTOM_T4_WINDOW

	# 幻影 T5 见闻色霸气：连续 2 次完美闪避进入 4.0s 超频态
	if not from_overclock and _has_dodge_node("phantom_t5") and _perfect_dodge_streak >= Tuning.DODGE_PHANTOM_T5_STREAK and _overclock_timer <= 0.0:
		_overclock_timer = Tuning.DODGE_PHANTOM_T5_DURATION
		_overclock_fx_timer = 0.0
		FX.spawn_perfect_dodge_ring(global_position, 3.4)
		FX.spawn_popup(global_position + Vector3(0.0, 2.55, 0.0), "★ 见闻色超频态! ★", true, Palette.PERFECT_DODGE_CYAN_GOLD)
		if RunState.build != null:
			RunState.build.notify_dodge_node_triggered("phantom_t5", global_position)

	# 道具重做「以牙还牙」：完美闪避时同样在脚下落一颗 0.5s 免自伤炸弹（CD 4s）
	if RunState.build != null and RunState.build.has_item("eye_for_eye") and _eye_for_eye_cd <= 0.0:
		_trigger_eye_for_eye(_dash_start_pos)

	# 反馈：原地青金色发光残影（0.55s）、脚下金色冲击波圆环、火花、大字、专属音效
	var g_tex: ImageTexture = _dash_start_ghost_tex
	if g_tex == null and _char_sprite != null:
		g_tex = _char_sprite.capture_ghost_texture()
	if g_tex != null and _char_sprite != null:
		FX.spawn_dash_ghost(
			_dash_start_sprite_pos,
			g_tex,
			_char_sprite.get_sprite_pixel_size(),
			Palette.PERFECT_DODGE_CYAN_GOLD,
			0.92,
			Tuning.PERFECT_DODGE_GHOST_DURATION,
			1.9
		)
	FX.spawn_perfect_dodge_ring(_dash_start_pos, 2.2)
	FX.spawn_sparks(_dash_start_pos + Vector3(0.0, 0.9, 0.0), _dash_dir, 22, Palette.PERFECT_DODGE_CYAN_GOLD)
	FX.add_trauma(0.24)
	SFX.play("perfect_dodge", 1.5)
	if _char_sprite != null:
		_char_sprite.trigger_flash(Palette.PERFECT_DODGE_CYAN_GOLD, 0.85)

	var dodge_text: String = "超频看破!" if from_overclock else "闪得漂亮！"
	if not from_overclock and _perfect_dodge_streak >= 2:
		dodge_text = "看破！" if randf() < 0.5 else "就这？"
	FX.spawn_popup(_dash_start_pos + Vector3(0.0, 2.25, 0.0), dodge_text, true, Palette.PERFECT_DODGE_GOLD)
	perfect_dodge_triggered.emit(_dash_start_pos, _perfect_dodge_streak)


func _spawn_dash_ghost() -> void:
	if _dash_ghosts_left <= 0 or _char_sprite == null:
		return
	var tex: ImageTexture = _char_sprite.capture_ghost_texture()
	if tex != null:
		var g_col: Color = Palette.DODGE_IRON_TRUCK_RED if _dash_is_truck else (Palette.PERFECT_DODGE_CYAN_GOLD if _overclock_timer > 0.0 else Palette.DASH_GHOST)
		var g_glow: float = 2.0 if _dash_is_truck else (1.5 if _overclock_timer > 0.0 else 1.0)
		FX.spawn_dash_ghost(
			_char_sprite.get_sprite_world_position(),
			tex,
			_char_sprite.get_sprite_pixel_size(),
			g_col,
			0.82 if _dash_is_truck else Tuning.PLAYER_DASH_GHOST_ALPHA,
			Tuning.PLAYER_DASH_GHOST_DURATION,
			g_glow
		)
	_dash_ghosts_left -= 1
	var count_f: float = float(maxi(1, Tuning.PLAYER_DASH_GHOST_COUNT + (3 if _dash_is_truck else 0)))
	_dash_ghost_timer = _dash_current_duration / count_f


func _process_dash_physics(delta: float) -> void:
	var dash_speed: float = _dash_current_distance / maxf(_dash_current_duration, 0.01)
	var step_dist: float = dash_speed * delta

	if _perfect_dodge_window_timer > 0.0:
		_perfect_dodge_window_timer = maxf(0.0, _perfect_dodge_window_timer - delta)
		if not _perfect_dodge_triggered_this_dash:
			_check_perfect_dodge_trigger()
	if _dash_styles.drive(delta):
		return
	if _perfect_dodge_triggered_this_dash and _has_dodge_node("phantom_t3"):
		_try_phantom_t3_reflect_projectiles()

	if _dash_ghosts_left > 0:
		_dash_ghost_timer -= delta
		if _dash_ghost_timer <= 0.0:
			_spawn_dash_ghost()

	# 铁肩 T5 异世界直通车：沿途留下 2.2m 冲击波
	if _dash_is_truck:
		_dash_truck_wave_timer -= delta
		if _dash_truck_wave_timer <= 0.0:
			_dash_truck_wave_timer = Tuning.DODGE_IRON_T5_WAVE_INTERVAL
			_trigger_iron_t5_shockwave()

	# 进化“电锯人”：冲撞变为全程高速锯削，持续锯穿前方墙板、家具与警察并火星四溅
	if _has_evolved_weapon("chainsaw"):
		_chainsaw_dash_tick -= delta
		if _chainsaw_dash_tick <= 0.0:
			_chainsaw_dash_tick = 0.055
			_perform_chainsaw_dash_slice()

	# 先沿本帧冲撞路径扫掠命中：石膏墙会在 move_and_slide 前直接碎掉并关碰撞，让玩家丝滑穿过去
	var bonked: bool = _sweep_dash_hits(step_dist)
	if bonked:
		return

	var vel_y: float = velocity.y
	if not is_on_floor():
		vel_y -= 9.8 * delta
	else:
		vel_y = 0.0

	var pos_before_move: Vector3 = global_position
	velocity = Vector3(_dash_dir.x * dash_speed, vel_y, _dash_dir.z * dash_speed)
	move_and_slide()
	if global_position.y < -0.35:
		global_position.y = Tuning.BLOCK_ROAD_Y

	# 机动 T3 烈火战车：冲刺路径每 0.7m 留下一团燃烧火带
	if _has_dodge_node("mobility_t3"):
		var moved_xz: float = Vector2(global_position.x - pos_before_move.x, global_position.z - pos_before_move.z).length()
		_dash_fire_dist_accum += moved_xz
		if _dash_fire_dist_accum >= Tuning.DODGE_FIRE_TRAIL_STEP:
			_dash_fire_dist_accum = fmod(_dash_fire_dist_accum, Tuning.DODGE_FIRE_TRAIL_STEP)
			_spawn_fire_trail_patch(global_position)
	_last_dash_pos = global_position

	# 兜底检测：若贴角仍撞到了未破砖墙板
	var has_iron_t3: bool = _has_dodge_node("iron_t3")
	for i: int in range(get_slide_collision_count()):
		var col: KinematicCollision3D = get_slide_collision(i)
		var collider: Object = col.get_collider()
		if collider is WallPanelScript:
			var panel: WallPanelScript = collider as WallPanelScript
			if not panel.is_broken():
				var pid: int = panel.get_instance_id()
				var hit_pt: Vector3 = col.get_position()
				if not _dash_hit_ids.has(pid):
					_dash_hit_ids[pid] = true
					var wall_res: Dictionary = _compute_dash_wall_hit_params(panel)
					var wall_dmg: int = int(wall_res["damage"])
					var is_heavy_w: bool = bool(wall_res["is_heavy"])
					var broke: bool = panel.take_hit(wall_dmg, _dash_dir, hit_pt, true, false, is_heavy_w)
					if bool(wall_res["used_t3"]) and RunState.build != null:
						RunState.build.notify_dodge_node_triggered("iron_t3", hit_pt)
					_maybe_trigger_dash_detonate(hit_pt)
					if broke:
						_on_iron_t4_dash_stack(hit_pt)
					else:
						if has_iron_t3 or _dash_is_truck:
							_trigger_wall_no_bonk_stop(hit_pt)
						else:
							_trigger_wall_bonk(hit_pt)
						return
				else:
					if has_iron_t3 or _dash_is_truck:
						_trigger_wall_no_bonk_stop(hit_pt)
					else:
						_trigger_wall_bonk(hit_pt)
					return

	_dash_timer = maxf(0.0, _dash_timer - delta)
	if _dash_timer <= 0.0:
		_end_dash(true)


func _end_dash(keep_momentum: bool) -> void:
	var was_truck: bool = _dash_is_truck
	_dash_timer = 0.0
	_dash_is_truck = false
	collision_mask = 1 | 4 | 32
	if keep_momentum:
		velocity = Vector3(_dash_dir.x * Tuning.PLAYER_MAX_SPEED * 0.72, velocity.y, _dash_dir.z * Tuning.PLAYER_MAX_SPEED * 0.72)
	else:
		velocity = Vector3(0.0, velocity.y, 0.0)

	# 机动 T1：第 2 段连续闪避结束获 1.0s 移速 +25%
	if keep_momentum and _has_dodge_node("mobility_t1") and _dash_chain_count >= 2:
		_mobility_speed_buff_timer = Tuning.DODGE_MOBILITY_T1_SPEED_DUR
		_dash_chain_count = 0
		FX.spawn_sparks(global_position + Vector3(0.0, 0.5, 0.0), -_dash_dir, 14, Palette.DODGE_BRANCH_MOBILITY)
		FX.spawn_popup(global_position + Vector3(0.0, 2.0, 0.0), "二段疾风 +25%速!", false, Palette.DODGE_BRANCH_MOBILITY)
		if RunState.build != null:
			RunState.build.notify_dodge_node_triggered("mobility_t1", global_position)

	# 机动 T2 脱缰野马：落地触发 2.4m 气浪推开警察 1.8m 并清除减速/麻痹
	if keep_momentum and _has_dodge_node("mobility_t2"):
		_trigger_mobility_t2_landing_wave()

	if was_truck:
		FX.spawn_dust(global_position + Vector3(0.0, 0.2, 0.0), Vector3.UP, 16, Palette.DODGE_IRON_TRUCK_RED, Vector3(0.8, 0.25, 0.8))
	_dash_styles.ended()


func _trigger_wall_no_bonk_stop(wall_pos: Vector3) -> void:
	# 撞未破墙不弹回眩晕，只火花刹停；顶着的人正好拍在墙上
	_dash_styles.slam_wall()
	_end_dash(false)
	SFX.play("dash_bonk", -2.5, 0.85)
	FX.add_trauma(Tuning.SHAKE_TRAUMA_DASH_HIT * 0.85)
	FX.spawn_dust(wall_pos, -_dash_dir, 10, Palette.WALL_BRICK_DUST, Vector3(0.32, 0.36, 0.32))
	FX.spawn_sparks(wall_pos + Vector3(0.0, 0.5, 0.0), -_dash_dir, 14, Palette.DODGE_BRANCH_IRON)
	if RunState.build != null:
		RunState.build.notify_dodge_node_triggered("iron_t3", wall_pos)


func _compute_dash_wall_hit_params(panel: WallPanelScript) -> Dictionary:
	var has_t3: bool = _has_dodge_node("iron_t3")
	var is_hard_wall: bool = (panel.mat_type == BreakableMaterials.Type.WALL_BRICK or panel.mat_type == BreakableMaterials.Type.WALL_CONCRETE or panel.mat_type == BreakableMaterials.Type.WALL_METAL)
	var base_w: int = Tuning.DODGE_IRON_T3_HEAVY_WALL_DAMAGE if (has_t3 and is_hard_wall) else Tuning.PLAYER_DASH_WALL_DAMAGE
	base_w += _dash_iron_t4_stacks * Tuning.DODGE_IRON_T4_DMG_PER_STACK
	if _dash_is_truck:
		base_w = maxi(base_w, int(roundf(float(base_w) * Tuning.DODGE_IRON_T5_DMG_MULT)))
	var final_w: int = RunState.build.compute_attack_damage(base_w) if RunState.build != null else base_w
	return {
		"damage": final_w,
		"is_heavy": (has_t3 and is_hard_wall) or _dash_is_truck,
		"used_t3": has_t3 and is_hard_wall,
	}


func _on_iron_t4_dash_stack(world_pos: Vector3) -> void:
	if not _has_dodge_node("iron_t4"):
		return
	_dash_iron_t4_stacks += 1
	var step: float = Tuning.DODGE_IRON_T4_CD_REFUND_STEP
	var cap: float = Tuning.DODGE_IRON_T4_CD_REFUND_MAX
	if _dash_iron_t4_refund_accum < cap:
		var actual_refund: float = minf(step, cap - _dash_iron_t4_refund_accum)
		_dash_iron_t4_refund_accum += actual_refund
		_refund_dash_cooldown_ratio(actual_refund)
	if RunState.build != null:
		RunState.build.notify_dodge_node_triggered("iron_t4", world_pos)


func _trigger_iron_t5_shockwave() -> void:
	var rad: float = Tuning.DODGE_IRON_T5_WAVE_RADIUS
	var center: Vector3 = global_position
	FX.spawn_landing_ring(center, rad)
	FX.spawn_sparks(center + Vector3(0.0, 0.65, 0.0), Vector3.UP, 12, Palette.DODGE_IRON_TRUCK_RED)

	var base_wave: int = maxi(2, int(roundf(float(Tuning.DODGE_IRON_T1_POLICE_DAMAGE + _dash_iron_t4_stacks) * Tuning.DODGE_IRON_T5_DMG_MULT * 0.6)))
	var wave_dmg: int = RunState.build.compute_attack_damage(base_wave) if RunState.build != null else base_wave

	for p_v: Variant in get_tree().get_nodes_in_group(&"police").duplicate():
		if not is_instance_valid(p_v) or not (p_v is Police):
			continue
		var cop: Police = p_v as Police
		if cop.is_dead() or cop.is_in_caught_pile():
			continue
		var diff := Vector3(cop.global_position.x - center.x, 0.0, cop.global_position.z - center.z)
		if diff.length() <= rad:
			var out_d: Vector3 = diff.normalized() if diff.length_squared() > 0.001 else _dash_dir
			var was_alive: bool = not cop.is_dead()
			cop.take_player_hit(out_d, center, 3.0, 14.0, 0.85, wave_dmg)
			if was_alive and (not is_instance_valid(cop) or cop.is_dead()):
				record_dash_kill()
			elif is_instance_valid(cop) and not cop.is_dead() and _has_dodge_node("iron_t2"):
				cop.enable_bowling(Tuning.DODGE_IRON_T2_WINDOW, self)

	# 用 SpatialQuery 震伤周围家具（不遍历全图 breakables）
	var near_t: Dictionary = SpatialQuery.nearby_targets(get_world_3d(), center, rad + 0.6, rad + 0.6)
	for b_v: Variant in (near_t["breakables"] as Array):
		if not is_instance_valid(b_v) or not (b_v is Breakable):
			continue
		var b: Breakable = b_v as Breakable
		if b.is_broken() or b.mat_type == BreakableMaterials.Type.CAMERA:
			continue
		var closest: Vector3 = b.get_closest_point_to(center + Vector3(0.0, 0.8, 0.0))
		if Vector2(closest.x - center.x, closest.z - center.z).length() <= rad:
			var out_b := Vector3(b.global_position.x - center.x, 0.0, b.global_position.z - center.z)
			out_b = out_b.normalized() if out_b.length_squared() > 0.001 else _dash_dir
			b.take_hit(wave_dmg, out_b, closest, false, 1.8, true)


func _spawn_phantom_decoy(origin: Vector3) -> void:
	var vfx_layer: Node3D = FX.get_vfx_layer()
	var parent_3d: Node3D = vfx_layer if is_instance_valid(vfx_layer) else (get_parent() as Node3D)
	if not is_instance_valid(parent_3d):
		return
	var tex: ImageTexture = _dash_start_ghost_tex
	if tex == null and _char_sprite != null:
		tex = _char_sprite.capture_ghost_texture()
	var px_size: float = _char_sprite.get_sprite_pixel_size() if _char_sprite != null else 0.0085
	var decoy: DodgeDecoy = DodgeDecoyScript.new() as DodgeDecoy
	decoy.name = "DodgeDecoy_%d" % Time.get_ticks_msec()
	parent_3d.add_child(decoy)
	decoy.setup_decoy(origin, tex, px_size, Tuning.DODGE_DECOY_DURATION, self)
	if RunState.build != null:
		RunState.build.notify_dodge_node_triggered("phantom_t2", origin)


func _try_phantom_t3_reflect_projectiles() -> void:
	var rad: float = Tuning.DODGE_PHANTOM_T3_REFLECT_RADIUS
	var proj_snap: Array = get_tree().get_nodes_in_group(&"projectiles").duplicate()
	for pr_v: Variant in proj_snap:
		if not is_instance_valid(pr_v) or not (pr_v is Node3D):
			continue
		var proj: Node3D = pr_v as Node3D
		if proj.has_method("is_parried") and bool(proj.call("is_parried")):
			continue
		var d_cur: float = Vector2(proj.global_position.x - global_position.x, proj.global_position.z - global_position.z).length()
		var d_st: float = Vector2(proj.global_position.x - _dash_start_pos.x, proj.global_position.z - _dash_start_pos.z).length()
		if minf(d_cur, d_st) > rad:
			continue

		# 瞄准最近敌人（警察优先，其次坦克/直升机，无敌则原路折射）
		var reflect_target: Vector3 = proj.global_position - _dash_dir * 4.0
		var best_d2: float = 28.0 * 28.0
		for p_v: Variant in get_tree().get_nodes_in_group(&"police"):
			if not is_instance_valid(p_v) or not (p_v is Police):
				continue
			var cop: Police = p_v as Police
			if cop.is_dead() or cop.is_in_caught_pile():
				continue
			var d2: float = cop.global_position.distance_squared_to(proj.global_position)
			if d2 < best_d2:
				best_d2 = d2
				reflect_target = cop.global_position
		if best_d2 >= 28.0 * 28.0 - 0.1:
			for heavy_grp: StringName in [&"tanks", &"helicopters"]:
				for h_v: Variant in get_tree().get_nodes_in_group(heavy_grp):
					if not is_instance_valid(h_v) or not (h_v is Node3D):
						continue
					if h_v.has_method("is_destroyed") and bool(h_v.call("is_destroyed")):
						continue
					var h3d: Node3D = h_v as Node3D
					var d2h: float = h3d.global_position.distance_squared_to(proj.global_position)
					if d2h < best_d2:
						best_d2 = d2h
						reflect_target = h3d.global_position
		var ref_dir := Vector3(reflect_target.x - proj.global_position.x, 0.0, reflect_target.z - proj.global_position.z)
		if ref_dir.length_squared() < 0.001:
			var vel_v: Variant = proj.get(&"velocity")
			if vel_v is Vector3 and (vel_v as Vector3).length_squared() > 0.01:
				var vv: Vector3 = -(vel_v as Vector3)
				ref_dir = Vector3(vv.x, 0.0, vv.z).normalized()
			else:
				ref_dir = _aim_dir
		else:
			ref_dir = ref_dir.normalized()

		if proj.has_method("parry"):
			proj.call("parry", ref_dir, reflect_target, false, self)
		RunState.add_cash(Tuning.DODGE_PHANTOM_T3_BONUS_CASH)
		SFX.play("parry_clang", 1.0, 1.18)
		FX.spawn_sparks(proj.global_position, ref_dir, 20, Palette.DODGE_BRANCH_PHANTOM)
		FX.spawn_popup(proj.global_position + Vector3(0.0, 0.65, 0.0), "顺手牵弹! +¥%d" % Tuning.DODGE_PHANTOM_T3_BONUS_CASH, true, Palette.DODGE_BRANCH_PHANTOM)
		projectile_parried.emit(proj, false)
		if RunState.build != null:
			RunState.build.notify_dodge_node_triggered("phantom_t3", proj.global_position)


func _spawn_phantom_t4_slash(slash_dir: Vector3) -> void:
	var base_d: int = RunState.build.compute_attack_damage(Tuning.DODGE_PHANTOM_T4_DAMAGE) if RunState.build != null else Tuning.DODGE_PHANTOM_T4_DAMAGE
	var crit_d: int = maxi(2, int(roundf(float(base_d) * Tuning.PERFECT_DODGE_COUNTER_CRIT_MULT)))
	_spawn_weapon_projectile({
		"kind": WeaponProjectile.KIND_SWORD_WAVE,
		"weapon_id": _active_melee_id if not _active_melee_id.is_empty() else "katana",
		"level": 5,
		"evolved": true,
		"owner": self,
		"start_pos": global_position + Vector3(0.0, 1.0, 0.0) + slash_dir * 0.70,
		"dir": slash_dir,
		"speed": 22.0,
		"damage": crit_d,
		"wall_mult": 1.5,
		"kb_mult": 1.35,
		"max_range": Tuning.DODGE_PHANTOM_T4_RANGE,
		"is_heavy_wall": true,
		"break_shield": true,
		"custom_wave_color": Palette.DODGE_BRANCH_PHANTOM,
		"custom_hit_popup": "居合暴击! %d" % crit_d,
	})
	SFX.play("katana_slash", 1.2, 1.18)
	FX.spawn_sparks(global_position + Vector3(0.0, 1.0, 0.0) + slash_dir * 0.6, slash_dir, 16, Palette.DODGE_BRANCH_PHANTOM)
	FX.spawn_popup(global_position + Vector3(0.0, 2.15, 0.0), "居合追身!", true, Palette.DODGE_BRANCH_PHANTOM)
	if RunState.build != null:
		RunState.build.notify_dodge_node_triggered("phantom_t4", global_position)


func _trigger_mobility_t2_landing_wave() -> void:
	var cleared_cc: bool = (_slow_timer > 0.0) or (_paralyze_timer > 0.0) or (_net_lock_timer > 0.0)
	_slow_timer = 0.0
	_slow_mult = 1.0
	_paralyze_timer = 0.0
	_net_lock_timer = 0.0
	if _net_cage_root != null:
		_net_cage_root.visible = false
	if _char_sprite != null:
		_char_sprite.set_paralyzed(false)

	var rad: float = Tuning.DODGE_MOBILITY_T2_WAVE_RADIUS
	var push_d: float = Tuning.DODGE_MOBILITY_T2_PUSH_DIST
	var pushed_any: bool = false
	for p_v: Variant in get_tree().get_nodes_in_group(&"police").duplicate():
		if not is_instance_valid(p_v) or not (p_v is Police):
			continue
		var cop: Police = p_v as Police
		if cop.is_dead() or cop.is_in_caught_pile():
			continue
		var diff := Vector3(cop.global_position.x - global_position.x, 0.0, cop.global_position.z - global_position.z)
		if diff.length() <= rad:
			var out_d: Vector3 = diff.normalized() if diff.length_squared() > 0.001 else _dash_dir
			cop.apply_soft_nudge(out_d, push_d, 11.5)
			pushed_any = true

	FX.spawn_landing_ring(global_position, rad)
	FX.spawn_dust(global_position + Vector3(0.0, 0.2, 0.0), Vector3.UP, 14, Palette.DODGE_BRANCH_MOBILITY, Vector3(0.75, 0.2, 0.75))
	if cleared_cc:
		FX.spawn_popup(global_position + Vector3(0.0, 2.05, 0.0), "脱缰解控!", false, Palette.DODGE_BRANCH_MOBILITY)
	elif pushed_any:
		FX.spawn_popup(global_position + Vector3(0.0, 2.05, 0.0), "脱缰气浪!", false, Palette.DODGE_BRANCH_MOBILITY)
	if RunState.build != null:
		RunState.build.notify_dodge_node_triggered("mobility_t2", global_position)


func _spawn_fire_trail_patch(world_pos: Vector3) -> void:
	var vfx_layer: Node3D = FX.get_vfx_layer()
	var parent_3d: Node3D = vfx_layer if is_instance_valid(vfx_layer) else (get_parent() as Node3D)
	if not is_instance_valid(parent_3d):
		return
	var patch: DodgeFirePatch = DodgeFirePatchScript.new() as DodgeFirePatch
	patch.name = "FirePatch_%d" % Time.get_ticks_msec()
	parent_3d.add_child(patch)
	patch.setup_patch(world_pos, Tuning.DODGE_FIRE_TRAIL_DURATION, Tuning.DODGE_FIRE_TRAIL_DPS, Tuning.DODGE_FIRE_TRAIL_RADIUS)


func _trigger_mobility_t4_drift() -> void:
	if RunState.build == null:
		return
	var auto_weapons: Array[Dictionary] = []
	for w: Dictionary in RunState.build.get_weapons():
		var wid: String = String(w["id"])
		if WeaponDefs.is_auto(wid):
			auto_weapons.append(w)
			var rem_cd: float = float(_weapon_cooldowns.get(wid, 0.0))
			if rem_cd > 0.0:
				_weapon_cooldowns[wid] = rem_cd * (1.0 - Tuning.DODGE_DRIFT_AUTO_CD_REFUND)

	if auto_weapons.is_empty():
		return

	# 寻找最近警察（其次附近家具，使用 SpatialQuery）作为漂移齐射方向
	var volley_dir: Vector3 = _aim_dir
	var best_d2: float = 18.0 * 18.0
	var found_target: bool = false
	for p_v: Variant in get_tree().get_nodes_in_group(&"police"):
		if not is_instance_valid(p_v) or not (p_v is Police):
			continue
		var cop: Police = p_v as Police
		if cop.is_dead() or cop.is_in_caught_pile():
			continue
		var d2: float = cop.global_position.distance_squared_to(global_position)
		if d2 < best_d2:
			best_d2 = d2
			var to_c := Vector3(cop.global_position.x - global_position.x, 0.0, cop.global_position.z - global_position.z)
			if to_c.length_squared() > 0.001:
				volley_dir = to_c.normalized()
				found_target = true
	if not found_target:
		var near_t: Dictionary = SpatialQuery.nearby_targets(get_world_3d(), global_position, 12.0, 12.0)
		for b_v: Variant in (near_t["breakables"] as Array):
			if not is_instance_valid(b_v) or not (b_v is Breakable):
				continue
			var b: Breakable = b_v as Breakable
			if b.is_broken() or b.mat_type == BreakableMaterials.Type.CAMERA:
				continue
			var d2b: float = b.global_position.distance_squared_to(global_position)
			if d2b < best_d2:
				best_d2 = d2b
				var to_b := Vector3(b.global_position.x - global_position.x, 0.0, b.global_position.z - global_position.z)
				if to_b.length_squared() > 0.001:
					volley_dir = to_b.normalized()

	var saved_aim: Vector3 = _aim_dir
	_aim_dir = volley_dir
	var first_aw: Dictionary = auto_weapons[0]
	_fire_auto_weapon_payload(
		String(first_aw["id"]),
		int(first_aw["level"]),
		bool(first_aw["evolved"]),
		Tuning.DODGE_DRIFT_VOLLEY_DMG_RATIO,
		false
	)
	_aim_dir = saved_aim
	FX.spawn_popup(global_position + Vector3(0.0, 2.0, 0.0), "装填漂移!", false, Palette.DODGE_BRANCH_MOBILITY)
	RunState.build.notify_dodge_node_triggered("mobility_t4", global_position)


func _trigger_wall_bonk(wall_pos: Vector3) -> void:
	if _dash_styles.on_bonk(wall_pos):
		return
	_end_dash(false)
	_wall_stun_timer = Tuning.PLAYER_DASH_WALL_STUN
	_wall_bounce_timer = Tuning.PLAYER_DASH_BOUNCE_DURATION
	_wall_bounce_dir = -_dash_dir
	if _char_sprite != null:
		_char_sprite.play("bonk")
	SFX.play("dash_bonk")
	FX.trigger_hitstop(Tuning.HITSTOP_DASH_HIT_DURATION)
	FX.add_trauma(Tuning.SHAKE_TRAUMA_DASH_BONK)
	FX.add_camera_push(-_dash_dir, Tuning.CAMERA_HIT_PUSH * 1.4)
	FX.spawn_dust(wall_pos, -_dash_dir, 14, Palette.WALL_BRICK_DUST, Vector3(0.35, 0.42, 0.35))
	FX.spawn_sparks(wall_pos + Vector3(0.0, 0.4, 0.0), -_dash_dir, 8, Palette.COIN)
	dash_bonked_wall.emit(wall_pos)


func _sweep_dash_hits(step_dist: float) -> bool:
	var seg_a := Vector3(global_position.x, 0.0, global_position.z)
	var seg_b := seg_a + _dash_dir * (step_dist + 0.18)
	var hit_r: float = Tuning.PLAYER_DASH_HIT_RADIUS * (Tuning.DODGE_IRON_T5_WIDTH_MULT if _dash_is_truck else 1.0)
	var any_hit: bool = false
	var has_iron_t1: bool = _has_dodge_node("iron_t1")
	var has_iron_t2: bool = _has_dodge_node("iron_t2")
	var has_iron_t3: bool = _has_dodge_node("iron_t3")

	# 用 SpatialQuery.segment_targets 一次查出冲撞走廊附近的墙板与家具（绝不遍历全图 1400 块墙板）
	var near_seg: Dictionary = SpatialQuery.segment_targets(get_world_3d(), seg_a, seg_b, hit_r + 1.0)
	var seg_walls: Array = near_seg["wall_panels"] as Array
	var seg_breakables: Array = near_seg["breakables"] as Array

	# 1. 墙板（优先检测：石膏板一撞就穿；铁肩 T3 对砖/混凝土墙造成 4 伤且撞未破墙不再弹回眩晕）
	var wall_candidates: Array[Dictionary] = []
	for node: Variant in seg_walls:
		if not is_instance_valid(node) or not (node is WallPanelScript):
			continue
		var panel: WallPanelScript = node as WallPanelScript
		if panel.is_broken() or panel.is_lintel:
			continue
		if _dash_hit_ids.has(panel.get_instance_id()):
			continue
		var probe_a: Vector3 = panel.get_closest_point_to(Vector3(seg_a.x, 1.0, seg_a.z))
		var probe_b: Vector3 = panel.get_closest_point_to(Vector3(seg_b.x, 1.0, seg_b.z))
		var d_a: float = _dist_point_to_seg_xz(probe_a, seg_a, seg_b)
		var d_b: float = _dist_point_to_seg_xz(probe_b, seg_a, seg_b)
		var best_pt: Vector3 = probe_a if d_a <= d_b else probe_b
		var dist_xz: float = minf(d_a, d_b)
		if dist_xz > hit_r:
			continue
		var to_pt := Vector3(best_pt.x - seg_a.x, 0.0, best_pt.z - seg_a.z)
		var fwd_proj: float = to_pt.dot(_dash_dir)
		if fwd_proj < -0.20:
			continue
		wall_candidates.append({
			"panel": panel,
			"hit_pt": best_pt,
			"fwd": fwd_proj,
		})

	wall_candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["fwd"]) < float(b["fwd"]))
	for entry: Dictionary in wall_candidates:
		var panel: WallPanelScript = entry["panel"] as WallPanelScript
		if not is_instance_valid(panel) or panel.is_broken():
			continue
		var hit_pt: Vector3 = entry["hit_pt"]
		_dash_hit_ids[panel.get_instance_id()] = true
		var wall_res: Dictionary = _compute_dash_wall_hit_params(panel)
		var wall_dmg: int = int(wall_res["damage"])
		var is_heavy_w: bool = bool(wall_res["is_heavy"])
		var broke: bool = panel.take_hit(wall_dmg, _dash_dir, hit_pt, true, false, is_heavy_w)
		if bool(wall_res["used_t3"]) and RunState.build != null:
			RunState.build.notify_dodge_node_triggered("iron_t3", hit_pt)
		_maybe_trigger_dash_detonate(hit_pt)
		any_hit = true
		if broke:
			_on_iron_t4_dash_stack(hit_pt)
		else:
			if has_iron_t3 or _dash_is_truck:
				_trigger_wall_no_bonk_stop(hit_pt)
			else:
				_trigger_wall_bonk(hit_pt)
			return true

	# 2. 家具与窗户（伤害 2 + 铁肩 T4 叠伤 / T5 倍率 + 强力击飞，冲撞不停）
	for node: Variant in seg_breakables:
		if not is_instance_valid(node) or not (node is Breakable):
			continue
		var b: Breakable = node as Breakable
		if b.is_broken() or b.mat_type == BreakableMaterials.Type.CAMERA:
			continue
		if _dash_hit_ids.has(b.get_instance_id()):
			continue
		var probe_a: Vector3 = b.get_closest_point_to(Vector3(seg_a.x, 0.9, seg_a.z))
		var probe_b: Vector3 = b.get_closest_point_to(Vector3(seg_b.x, 0.9, seg_b.z))
		var d_a: float = _dist_point_to_seg_xz(probe_a, seg_a, seg_b)
		var d_b: float = _dist_point_to_seg_xz(probe_b, seg_a, seg_b)
		var best_pt: Vector3 = probe_a if d_a <= d_b else probe_b
		if minf(d_a, d_b) > hit_r + 0.08:
			continue
		_dash_hit_ids[b.get_instance_id()] = true
		var raw_f: int = Tuning.PLAYER_DASH_FURNITURE_DAMAGE + _dash_iron_t4_stacks * Tuning.DODGE_IRON_T4_DMG_PER_STACK
		if _dash_is_truck:
			raw_f = maxi(raw_f, int(roundf(float(raw_f) * Tuning.DODGE_IRON_T5_DMG_MULT)))
		var furn_dmg: int = RunState.build.compute_attack_damage(raw_f) if RunState.build != null else raw_f
		b.take_hit(furn_dmg, _dash_dir, best_pt, false, Tuning.PLAYER_DASH_FURNITURE_IMPULSE_MULT)
		FX.spawn_dust(best_pt, _dash_dir, 10, Palette.DASH_DUST, Vector3(0.30, 0.30, 0.30))
		any_hit = true

	# 2.5 装甲车（普通冲撞弹开；铁肩 T5 异世界直通车直接造成 18 重伤！）
	for t_node: Node in get_tree().get_nodes_in_group(&"tanks"):
		if not is_instance_valid(t_node) or not (t_node is Node3D):
			continue
		if t_node.has_method("is_destroyed") and bool(t_node.call("is_destroyed")):
			continue
		if _dash_hit_ids.has(t_node.get_instance_id()):
			continue
		var t3d: Node3D = t_node as Node3D
		var dist_t: float = _dist_point_to_seg_xz(t3d.global_position, seg_a, seg_b)
		if dist_t <= hit_r + 1.95:
			var hit_pt_t: Vector3 = (global_position + t3d.global_position) * 0.5 + Vector3(0.0, 1.0, 0.0)
			_dash_hit_ids[t_node.get_instance_id()] = true
			if _dash_is_truck and t_node.has_method("take_heavy_damage"):
				t_node.call("take_heavy_damage", Tuning.DODGE_IRON_T5_TANK_DAMAGE, "异世界直通车", hit_pt_t)
				FX.spawn_sparks(hit_pt_t, -_dash_dir, 26, Palette.DODGE_IRON_TRUCK_RED)
				FX.spawn_popup(hit_pt_t + Vector3(0.0, 1.2, 0.0), "泥头车撞装甲车 -%d!" % Tuning.DODGE_IRON_T5_TANK_DAMAGE, true, Palette.DODGE_IRON_TRUCK_RED)
				if RunState.build != null:
					RunState.build.notify_dodge_node_triggered("iron_t5", hit_pt_t)
				any_hit = true
			else:
				if t_node.has_method("on_deflect_melee"):
					t_node.call("on_deflect_melee", hit_pt_t, _dash_dir)
				attack_deflected.emit()
				_end_dash(false)
				apply_external_knockback(-_dash_dir, Tuning.RIOT_BLOCK_BOUNCE_DIST, Tuning.RIOT_BLOCK_BOUNCE_DURATION)
				return true

	# 2.55 警用机甲 Boss（装甲完好时普通冲撞弹开，泥头车可破甲；装甲碎裂后正常受冲撞伤害）
	for mc_node: Node in get_tree().get_nodes_in_group(&"police_mechs"):
		if not is_instance_valid(mc_node) or not (mc_node is Node3D):
			continue
		if mc_node.has_method("is_defeated") and bool(mc_node.call("is_defeated")):
			continue
		if _dash_hit_ids.has(mc_node.get_instance_id()):
			continue
		var mc3d: Node3D = mc_node as Node3D
		var dist_mc: float = _dist_point_to_seg_xz(mc3d.global_position, seg_a, seg_b)
		if dist_mc <= hit_r + Tuning.MECH_BODY_RADIUS:
			var hit_pt_mc: Vector3 = (global_position + mc3d.global_position) * 0.5 + Vector3(0.0, 1.2, 0.0)
			_dash_hit_ids[mc_node.get_instance_id()] = true
			var armored: bool = mc_node.has_method("has_armor") and bool(mc_node.call("has_armor"))
			if _dash_is_truck and mc_node.has_method("take_heavy_damage"):
				mc_node.call("take_heavy_damage", Tuning.DODGE_IRON_T5_TANK_DAMAGE, "异世界直通车", hit_pt_mc)
				FX.spawn_sparks(hit_pt_mc, -_dash_dir, 26, Palette.DODGE_IRON_TRUCK_RED)
				any_hit = true
			elif not armored and (has_iron_t1 or _dash_is_truck) and mc_node.has_method("take_melee_damage"):
				var raw_mc: int = Tuning.DODGE_IRON_T1_POLICE_DAMAGE + _dash_iron_t4_stacks * Tuning.DODGE_IRON_T4_DMG_PER_STACK
				var mc_dmg: int = RunState.build.compute_attack_damage(raw_mc) if RunState.build != null else raw_mc
				mc_node.call("take_melee_damage", mc_dmg, "冲刺", hit_pt_mc, _dash_dir)
				any_hit = true
			elif armored:
				if mc_node.has_method("on_deflect_melee"):
					mc_node.call("on_deflect_melee", hit_pt_mc, _dash_dir)
				attack_deflected.emit()
				_end_dash(false)
				apply_external_knockback(-_dash_dir, Tuning.RIOT_BLOCK_BOUNCE_DIST, Tuning.RIOT_BLOCK_BOUNCE_DURATION)
				return true

	# 2.6 耄耋 Boss（铁肩 T1/泥头车冲撞造成伤害）
	if has_iron_t1 or _dash_is_truck:
		for mb_node: Node in _boss_targets():
			if not is_instance_valid(mb_node) or not (mb_node is Node3D):
				continue
			if mb_node.has_method("is_defeated") and bool(mb_node.call("is_defeated")):
				continue
			if _dash_hit_ids.has(mb_node.get_instance_id()):
				continue
			var mb3d: Node3D = mb_node as Node3D
			var mb_hit_dash: bool = bool(mb3d.call("intersects_segment_xz", seg_a, seg_b, hit_r)) if mb3d.has_method("intersects_segment_xz") else (_dist_point_to_seg_xz(mb3d.global_position, seg_a, seg_b) <= hit_r + (float(mb3d.call("get_hit_radius")) if mb3d.has_method("get_hit_radius") else Tuning.MAODIE_HIT_RADIUS))
			if mb_hit_dash:
				_dash_hit_ids[mb_node.get_instance_id()] = true
				if _dash_styles.carrying():
					_dash_styles.ram_boss(mb3d)
					return true
				var raw_mb: int = Tuning.DODGE_IRON_T1_POLICE_DAMAGE + _dash_iron_t4_stacks * Tuning.DODGE_IRON_T4_DMG_PER_STACK
				if _dash_is_truck:
					raw_mb = maxi(Tuning.DODGE_IRON_T5_TANK_DAMAGE, int(roundf(float(raw_mb) * Tuning.DODGE_IRON_T5_DMG_MULT)))
				var mb_dmg: int = RunState.build.compute_attack_damage(raw_mb) if RunState.build != null else raw_mb
				if mb_node.has_method("take_damage"):
					mb_node.call("take_damage", mb_dmg, _dash_dir, mb3d.global_position, "冲刺", _dash_is_truck)
				any_hit = true

	# 3. 警察：正面冲撞防暴盾先判盾牌反伤（铁肩 T3 / 泥头车除外可直接破盾）；无铁肩 T1 时 0 伤 0 眩晕仅轻推 0.8m 防粘连
	for p_node: Node in get_tree().get_nodes_in_group(&"police"):
		if not is_instance_valid(p_node) or not (p_node is Police):
			continue
		var cop: Police = p_node as Police
		if cop.is_dead() or cop.is_in_caught_pile():
			continue
		if _dash_hit_ids.has(cop.get_instance_id()):
			continue
		var dist_cop: float = _dist_point_to_seg_xz(cop.global_position, seg_a, seg_b)
		if dist_cop > hit_r + 0.36:
			continue
		_dash_hit_ids[cop.get_instance_id()] = true

		# 正面冲撞防暴盾牌：无铁肩 T3 且非泥头车时触发防暴盾反击（扣血 + 弹回 + 打断冲刺 + 短晕）
		if cop.is_blocked_by_shield(global_position):
			if has_iron_t3 or _dash_is_truck:
				var raw_sh: int = Tuning.DODGE_IRON_T1_POLICE_DAMAGE + _dash_iron_t4_stacks * Tuning.DODGE_IRON_T4_DMG_PER_STACK
				if _dash_is_truck:
					raw_sh = maxi(raw_sh, int(roundf(float(raw_sh) * Tuning.DODGE_IRON_T5_DMG_MULT)))
				var sh_dmg: int = RunState.build.compute_attack_damage(raw_sh) if RunState.build != null else raw_sh
				var sh_kb_d: float = Tuning.DODGE_IRON_T1_KNOCKBACK_DIST * (1.35 if _dash_is_truck else 1.0)
				var sh_kb_s: float = Tuning.DODGE_IRON_T1_KNOCKBACK_SPEED * (1.25 if _dash_is_truck else 1.0)
				var was_alive_sh: bool = not cop.is_dead()
				cop.take_dash_shield_break(_dash_dir, global_position, sh_dmg, Tuning.DODGE_IRON_T3_SHIELD_STUN, sh_kb_d, sh_kb_s)
				if RunState.build != null:
					RunState.build.notify_dodge_node_triggered("iron_t3", cop.global_position)
				if was_alive_sh and (not is_instance_valid(cop) or cop.is_dead()):
					record_dash_kill()
				elif is_instance_valid(cop) and not cop.is_dead() and has_iron_t2:
					cop.enable_bowling(Tuning.DODGE_IRON_T2_WINDOW, self)
				_on_iron_t4_dash_stack(cop.global_position)
				FX.spawn_dust(cop.global_position + Vector3(0.0, 0.6, 0.0), _dash_dir, 10, Palette.DASH_DUST, Vector3(0.28, 0.32, 0.28))
				police_hit.emit(cop)
				any_hit = true
				continue
			else:
				_end_dash(false)
				_dash_iframe_timer = 0.0
				var c_mult: float = cop.get_damage_mult() if cop.has_method("get_damage_mult") else Investigation.get_police_damage_mult()
				var counter_dmg: int = maxi(1, int(roundf(float(Tuning.RIOT_COUNTER_DAMAGE) * c_mult)))
				var bounce_d: Vector3 = cop.trigger_shield_counter(global_position, counter_dmg) if cop.has_method("trigger_shield_counter") else cop.trigger_shield_block(global_position)
				if Investigation.wanted_level >= Tuning.UPT_SHIELD_COUNTER_LV:
					take_damage(counter_dmg, cop.global_position, 0.0, 0.0, 1.0, true, "riot_counter")
				apply_external_knockback(bounce_d, Tuning.RIOT_COUNTER_BOUNCE_DIST * Tuning.ARMOR_BOUNCE_MULT, Tuning.RIOT_COUNTER_BOUNCE_DURATION)
				_wall_stun_timer = maxf(_wall_stun_timer, Tuning.RIOT_COUNTER_STUN_SEC)
				if _char_sprite != null:
					_char_sprite.play("bonk")
				riot_counter_hit.emit(cop, counter_dmg)
				return true

		if has_iron_t1 or _dash_is_truck:
			var raw_p: int = Tuning.DODGE_IRON_T1_POLICE_DAMAGE + _dash_iron_t4_stacks * Tuning.DODGE_IRON_T4_DMG_PER_STACK
			if _dash_is_truck:
				raw_p = maxi(raw_p, int(roundf(float(raw_p) * Tuning.DODGE_IRON_T5_DMG_MULT)))
			var iron_dmg: int = RunState.build.compute_attack_damage(raw_p) if RunState.build != null else raw_p
			var kb_dist: float = Tuning.DODGE_IRON_T1_KNOCKBACK_DIST * (1.35 if _dash_is_truck else 1.0)
			var kb_spd: float = Tuning.DODGE_IRON_T1_KNOCKBACK_SPEED * (1.25 if _dash_is_truck else 1.0)
			var was_alive: bool = not cop.is_dead()
			if _dash_styles.carrying(): # 不撞飞，顶在车头上一起走
				kb_dist = 0.05
				kb_spd = 3.0

			cop.take_player_hit(
				_dash_dir,
				global_position,
				kb_dist,
				kb_spd,
				Tuning.DODGE_IRON_T1_POLICE_STUN,
				iron_dmg
			)
			if RunState.build != null and has_iron_t1:
				RunState.build.notify_dodge_node_triggered("iron_t1", cop.global_position)

			if was_alive and (not is_instance_valid(cop) or cop.is_dead()):
				record_dash_kill()
			elif _dash_styles.carrying():
				_dash_styles.carry(cop)
			elif is_instance_valid(cop) and not cop.is_dead() and has_iron_t2:
				cop.enable_bowling(Tuning.DODGE_IRON_T2_WINDOW, self)
			_on_iron_t4_dash_stack(cop.global_position)
			FX.spawn_dust(cop.global_position + Vector3(0.0, 0.6, 0.0), _dash_dir, 10, Palette.DASH_DUST, Vector3(0.28, 0.32, 0.28))
			police_hit.emit(cop)
			any_hit = true
		else:
			# 没点闪避节点时冲撞也能撞开人
			var base_dash_dmg: int = RunState.build.compute_attack_damage(Tuning.UPT_DASH_DMG) if RunState.build != null else Tuning.UPT_DASH_DMG
			cop.take_player_hit(_dash_dir, global_position, Tuning.UPT_DASH_KB, 8.0, Tuning.UPT_DASH_STUN, base_dash_dmg)
			police_hit.emit(cop)
			any_hit = true

	# 3.5 施工工人、记者与新闻大屏
	for grp_civ: StringName in [&"construction_workers", &"reporters"]:
		for w_node: Node in get_tree().get_nodes_in_group(grp_civ):
			if not is_instance_valid(w_node) or not (w_node is Node3D):
				continue
			if _dash_hit_ids.has(w_node.get_instance_id()):
				continue
			if w_node.has_method("is_dead") and bool(w_node.call("is_dead")):
				continue
			var w3d: Node3D = w_node as Node3D
			if _dist_point_to_seg_xz(w3d.global_position, seg_a, seg_b) <= hit_r + 0.38:
				_dash_hit_ids[w_node.get_instance_id()] = true
				if w_node.has_method("take_player_hit"):
					w_node.call("take_player_hit", _dash_dir, global_position, 2)
				any_hit = true

	for ns_node: Node in get_tree().get_nodes_in_group(&"news_screens"):
		if not is_instance_valid(ns_node) or not (ns_node is Node3D):
			continue
		if _dash_hit_ids.has(ns_node.get_instance_id()):
			continue
		if ns_node.has_method("is_broken") and bool(ns_node.call("is_broken")):
			continue
		var ns3d: Node3D = ns_node as Node3D
		var d_ns: float = _dist_point_to_seg_xz(ns3d.global_position, seg_a, seg_b)
		if d_ns <= hit_r + 2.2:
			_dash_hit_ids[ns_node.get_instance_id()] = true
			if ns_node.has_method("take_hit"):
				ns_node.call("take_hit", 2, _dash_dir, ns3d.global_position)
			any_hit = true

	if any_hit:
		FX.trigger_hitstop(Tuning.HITSTOP_DASH_HIT_DURATION)
		FX.add_trauma(Tuning.SHAKE_TRAUMA_DASH_HIT)

	return false


func _maybe_trigger_dash_detonate(hit_pt: Vector3) -> void:
	if _dash_detonate_cd > 0.0 or RunState.build == null or not RunState.build.has_item("dash_detonate"):
		return
	_dash_detonate_cd = 0.18
	var rad: float = Tuning.ITEM_DASH_DETONATE_RADIUS * RunState.build.get_bomb_radius_mult()
	ExplosionSystem.detonate(get_tree(), hit_pt, rad, false, self, true, false)
	FX.spawn_popup(hit_pt + Vector3(0.0, 1.35, 0.0), "冲撞引爆!", false, Palette.EXPLOSION_FIRE)
	RunState.build.notify_item_triggered("dash_detonate", hit_pt)


func _dist_point_to_seg_xz(pt: Vector3, a: Vector3, b: Vector3) -> float:
	var ab_x: float = b.x - a.x
	var ab_z: float = b.z - a.z
	var len_sq: float = ab_x * ab_x + ab_z * ab_z
	var t: float = 0.0
	if len_sq > 0.000001:
		t = clampf(((pt.x - a.x) * ab_x + (pt.z - a.z) * ab_z) / len_sq, 0.0, 1.0)
	var cx: float = a.x + ab_x * t
	var cz: float = a.z + ab_z * t
	var dx: float = pt.x - cx
	var dz: float = pt.z - cz
	return sqrt(dx * dx + dz * dz)


func _update_aim_direction() -> void:
	var target_pos: Vector3 = global_position + _aim_dir
	if external_control:
		target_pos = external_aim_pos
	elif Keys.touch and is_instance_valid(Keys.pad): # 手机：自动瞄最近的敌人
		target_pos = Keys.pad.call("aim_point", self)
	else:
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam != null:
			var mouse_pos: Vector2 = get_viewport().get_mouse_position()
			var ray_origin: Vector3 = cam.project_ray_origin(mouse_pos)
			var ray_dir: Vector3 = cam.project_ray_normal(mouse_pos)
			var plane_y: float = 0.0 if _airborne else global_position.y
			var ground := Plane(Vector3.UP, plane_y)
			var hit: Variant = ground.intersects_ray(ray_origin, ray_dir)
			if hit is Vector3:
				target_pos = hit as Vector3

	if bool(get_meta("nailong_auto_aim", false)):
		var closest := INF
		for enemy: Node in get_tree().get_nodes_in_group("police"):
			if not enemy.is_dead() and enemy.global_position.distance_to(global_position) < closest:
				closest = enemy.global_position.distance_to(global_position)
				target_pos = enemy.global_position
	_aim_world_pos = Vector3(target_pos.x, 0.0, target_pos.z)
	var flat := Vector3(target_pos.x - global_position.x, 0.0, target_pos.z - global_position.z)
	if flat.length_squared() > 0.0025:
		_aim_dir = flat.normalized()
		_aim_yaw = atan2(-_aim_dir.x, -_aim_dir.z)


func _update_visuals(move_speed: float) -> void:
	if _char_sprite != null:
		_char_sprite.set_move_speed(move_speed)
		_char_sprite.set_aim_dir(_aim_dir)
		if _dash_timer > 0.0:
			if absf(_dash_dir.x) > absf(_dash_dir.z):
				_char_sprite.set_facing(CharacterSprite.Facing.RIGHT if _dash_dir.x > 0.0 else CharacterSprite.Facing.LEFT)
			else:
				_char_sprite.set_facing(CharacterSprite.Facing.FRONT if _dash_dir.z >= 0.0 else CharacterSprite.Facing.BACK)
		elif _wall_stun_timer <= 0.0:
			var face_dir: Vector3 = _aim_dir
			if move_speed > 0.35:
				var vel_xz := Vector3(velocity.x, 0.0, velocity.z)
				if vel_xz.length_squared() > 0.12:
					face_dir = vel_xz
			if absf(face_dir.x) > absf(face_dir.z):
				_char_sprite.set_facing(CharacterSprite.Facing.RIGHT if face_dir.x > 0.0 else CharacterSprite.Facing.LEFT)
			else:
				_char_sprite.set_facing(CharacterSprite.Facing.FRONT if face_dir.z >= 0.0 else CharacterSprite.Facing.BACK)
			if _airborne:
				_char_sprite.play("jump")
			elif _bat_anim_timer <= 0.0:
				_char_sprite.play("run" if move_speed > 0.35 else "idle")

	# 挥击刀光：刀头先扫过去，尾巴撕碎消散（fx/slash_arc.gd）
	_refresh_slash_arc()

	# 漂浮自动武器贴图图标（环绕玩家缓缓上下漂浮，开火时高亮闪烁放大）
	var auto_cnt: int = _auto_orbit_items.size()
	var aim_left: bool = _aim_dir.x < 0.0
	for i: int in range(auto_cnt):
		var item: Dictionary = _auto_orbit_items[i]
		var holder: Node3D = item.get("holder") as Node3D
		var spr: Sprite3D = item.get("sprite") as Sprite3D
		if not is_instance_valid(holder) or not is_instance_valid(spr):
			continue
		var ang: float = _auto_orbit_phase * 0.65 + TAU * float(i) / float(maxi(auto_cnt, 1))
		var bob: float = sin(_auto_orbit_phase * 1.8 + float(i) * 1.6) * 0.11
		var rad: float = Tuning.WEAPON_AUTO_ORBIT_RADIUS
		holder.position = Vector3(cos(ang) * rad, Tuning.WEAPON_AUTO_ORBIT_HEIGHT + bob, sin(ang) * rad)
		if String(item["id"]) != "chair":
			spr.flip_h = aim_left
		var ft: float = float(item["flash_timer"])
		if ft > 0.0:
			var fp: float = clampf(ft / maxf(Tuning.WEAPON_AUTO_FLASH_DURATION, 0.05), 0.0, 1.0)
			var sc_f: float = lerpf(1.0, 1.48, fp)
			spr.scale = Vector3(sc_f, sc_f, sc_f)
			spr.modulate = Color(1.0, 1.0, 1.0, 1.0).lerp(Palette.WEAPON_EVOLVED_GLOW, fp * 0.75) * (1.0 + fp * 0.85)
		else:
			spr.scale = Vector3.ONE
			spr.modulate = Color.WHITE


func _has_evolved_weapon(weapon_id: String) -> bool:
	if RunState.build == null:
		return false
	var entry: Dictionary = RunState.build.get_weapon_entry(weapon_id)
	return not entry.is_empty() and bool(entry.get("evolved", false))


func _perform_chainsaw_dash_slice() -> void:
	var wid: String = "chainsaw"
	var entry: Dictionary = RunState.build.get_weapon_entry(wid) if RunState.build != null else {}
	var lv: int = int(entry.get("level", 5))
	var stats: Dictionary = WeaponDefs.get_level_stats(wid, lv, true)
	var base_dmg: int = RunState.build.compute_attack_damage(int(stats["damage"])) if RunState.build != null else int(stats["damage"])
	var slice_pos: Vector3 = global_position + _dash_dir * 0.95 + Vector3(0.0, 0.9, 0.0)
	FX.spawn_sparks(slice_pos, _dash_dir, 10, Palette.WEAPON_EVOLVED_GOLD)
	SFX.play("chainsaw_buzz", -3.0, 1.25)
	RunState.set_last_weapon_name(WeaponDefs.get_display_name(wid, true))
	var hit_any: bool = false

	for p_v: Variant in get_tree().get_nodes_in_group(&"police").duplicate():
		if not is_instance_valid(p_v) or not (p_v is Police):
			continue
		var cop: Police = p_v as Police
		if cop.is_dead() or cop.is_in_caught_pile():
			continue
		if Vector2(cop.global_position.x - slice_pos.x, cop.global_position.z - slice_pos.z).length() <= 1.75:
			cop.take_weapon_hit(_dash_dir, global_position, base_dmg, 2.2, 11.0, 0.9, wid, true, "", "电锯冲锋!", Palette.WEAPON_EVOLVED_GOLD, true)
			cop.apply_bleed(1, 2.4, wid)
			police_hit.emit(cop)
			hit_any = true

	for mb_v: Variant in _boss_targets():
		if not is_instance_valid(mb_v) or not (mb_v is Node3D):
			continue
		var mb3d: Node3D = mb_v as Node3D
		if mb3d.has_method("is_defeated") and bool(mb3d.call("is_defeated")):
			continue
		var mb_hit_cs: bool = bool(mb3d.call("intersects_circle_xz", slice_pos, 1.75)) if mb3d.has_method("intersects_circle_xz") else (Vector2(mb3d.global_position.x - slice_pos.x, mb3d.global_position.z - slice_pos.z).length() <= 1.75 + (float(mb3d.call("get_hit_radius")) if mb3d.has_method("get_hit_radius") else Tuning.MAODIE_HIT_RADIUS))
		if mb_hit_cs:
			if mb3d.has_method("take_damage"):
				mb3d.call("take_damage", base_dmg, _dash_dir, slice_pos, "电锯冲锋", true)
				if RunState.build != null:
					RunState.build.record_weapon_damage(wid, base_dmg)
			hit_any = true

	var near_cs: Dictionary = SpatialQuery.nearby_targets(get_world_3d(), slice_pos, 2.2, 2.2)
	for w_v: Variant in (near_cs["wall_panels"] as Array):
		if not is_instance_valid(w_v) or not (w_v is WallPanelScript):
			continue
		var wp: WallPanelScript = w_v as WallPanelScript
		if wp.is_broken():
			continue
		var closest_w: Vector3 = wp.get_closest_point_to(slice_pos)
		if Vector2(closest_w.x - slice_pos.x, closest_w.z - slice_pos.z).length() <= 1.55:
			var w_dmg: int = maxi(1, int(roundf(float(base_dmg) * 3.5)))
			wp.take_hit(w_dmg, _dash_dir, closest_w, true, true, true)
			if RunState.build != null:
				RunState.build.record_weapon_damage(wid, w_dmg)
			hit_any = true

	for b_v: Variant in (near_cs["breakables"] as Array):
		if not is_instance_valid(b_v) or not (b_v is Breakable):
			continue
		var b: Breakable = b_v as Breakable
		if b.is_broken() or b.mat_type == BreakableMaterials.Type.CAMERA:
			continue
		var closest_b: Vector3 = b.get_closest_point_to(slice_pos)
		if Vector2(closest_b.x - slice_pos.x, closest_b.z - slice_pos.z).length() <= 1.55:
			b.take_hit(base_dmg, _dash_dir, closest_b, false, 1.5, true)
			if RunState.build != null:
				RunState.build.record_weapon_damage(wid, base_dmg)
			hit_any = true

	if hit_any:
		weapon_attacked.emit(wid, true)


func _refresh_slash_arc() -> void:
	if _slash_arc != null:
		if _swing_arc_timer > 0.0:
			var dur: float = maxf(_swing_arc_duration, 0.05)
			var p: float = clampf(1.0 - (_swing_arc_timer / dur), 0.0, 1.0)
			var reach: float = Tuning.PLAYER_SWING_RADIUS * (1.12 if _swing_arc_kind == "slash_spin" else 1.16) * _swing_arc_scale
			_slash_arc.update_arc(_swing_arc_kind, p, reach, _swing_arc_yaw, _swing_dir_sign, _swing_arc_gold or _swing_arc_evolved, _active_melee_id)
		else:
			_slash_arc.visible = false


func _process_melee_attack_input(delta: float) -> void:
	if RunState.build == null:
		if _swing_cooldown <= 0.0:
			_execute_melee_weapon("bat", 1, false)
		return

	var melee_list: Array[Dictionary] = []
	for w: Dictionary in RunState.build.get_weapons():
		if WeaponDefs.is_melee(String(w["id"])):
			melee_list.append(w)
	if melee_list.is_empty():
		return

	# 如果当前处于电锯持续锯削窗口（或只有电锯这一把近战），按住左键持续按电锯冷却高速运转
	if _chainsaw_burst_timer > 0.0:
		for mw: Dictionary in melee_list:
			if String(mw["id"]) == "chainsaw":
				_chainsaw_spin_time += delta
				if float(_weapon_cooldowns.get("chainsaw", 0.0)) <= 0.0:
					_execute_melee_weapon("chainsaw", int(mw["level"]), bool(mw["evolved"]))
					if melee_list.size() == 1:
						_chainsaw_burst_timer = Tuning.WEAPON_CHAINSAW_BURST_TIME
				return

	var n: int = melee_list.size()
	for step: int in range(n):
		var idx: int = (_melee_cycle_idx + step) % n
		var mw: Dictionary = melee_list[idx]
		var wid: String = String(mw["id"])
		if float(_weapon_cooldowns.get(wid, 0.0)) <= 0.0:
			_melee_cycle_idx = (idx + 1) % n
			if wid == "chainsaw":
				_chainsaw_burst_timer = Tuning.WEAPON_CHAINSAW_BURST_TIME
				_chainsaw_spin_time += delta
			else:
				_chainsaw_spin_time = maxf(0.0, _chainsaw_spin_time - delta * 2.0)
			_execute_melee_weapon(wid, int(mw["level"]), bool(mw["evolved"]))
			return


func _process_auto_weapons() -> void:
	if RunState.build == null:
		return
	for w: Dictionary in RunState.build.get_weapons():
		var wid: String = String(w["id"])
		if not WeaponDefs.is_auto(wid):
			continue
		if float(_weapon_cooldowns.get(wid, 0.0)) > 0.0:
			continue
		_execute_auto_weapon(wid, int(w["level"]), bool(w["evolved"]))


func _execute_melee_weapon(weapon_id: String, level: int, evolved: bool) -> void:
	var stats: Dictionary = WeaponDefs.get_level_stats(weapon_id, level, evolved)
	var cd: float = float(stats["cooldown"]) * (RunState.build.attack_cooldown_mult() if RunState.build != null else 1.0) / float(get_meta("nailong_attack_speed", 1.0))
	var rng: float = float(stats["range"])
	var arc_deg: float = float(stats["arc_deg"])
	var wall_mult: float = float(stats["wall_mult"])
	var crit_chance: float = float(stats["crit_chance"]) + float(get_meta("nailong_crit", 0.0))
	if is_instance_valid(_meme_runtime):
		crit_chance += _meme_runtime.get_crit_chance_bonus()
		cd = maxf(0.045, cd / _meme_runtime.get_attack_speed_mult())
	var arc_atk: Dictionary = _arcana.begin_melee()
	if FateRuntime.has(FateDefs.STAR):
		crit_chance = 0.0 # 星星的代价：只剩隐身第一击这种必定暴击
	crit_chance += float(arc_atk["crit"])
	_arc_hit_mult = float(arc_atk["mult"])
	var meme_atk: Dictionary = _meme_runtime.consume_attack_buffs() if is_instance_valid(_meme_runtime) else {}
	var kb_mult: float = float(stats["kb_mult"])
	var is_heavy_wall: bool = bool(stats["is_heavy_wall"])
	var is_full_circle: bool = arc_deg >= 350.0

	# 链枷越连续挥越快（最多 ×2）
	if weapon_id == "flail":
		var spd_mult: float = minf(1.0 + float(_flail_combo_stacks) * Tuning.WEAPON_FLAIL_SPEEDUP_STEP, Tuning.WEAPON_FLAIL_MAX_SPEED_MULT)
		cd = maxf(0.14, cd / spd_mult)
		if WeaponMods.has("flail", "grow"):
			rng *= 1.0 + minf(Tuning.WTYPE_GROW_MAX, Tuning.WTYPE_GROW_STEP * float(_flail_combo_stacks))
		_flail_combo_stacks = mini(_flail_combo_stacks + 1, 10)
		_flail_combo_timer = Tuning.WEAPON_FLAIL_COMBO_TIMEOUT
	# 电锯 3 级涡轮锯链：持续锯削加速
	elif weapon_id == "chainsaw" and level >= 3:
		var turbo: float = minf(_chainsaw_spin_time * 0.25, Tuning.WEAPON_CHAINSAW_TURBO_MAX_BONUS)
		cd = maxf(0.045, cd / (1.0 + turbo))

	# 幻影 T5 超频态：攻速 +35%
	if _overclock_timer > 0.0:
		cd = maxf(0.045, cd / (1.0 + Tuning.DODGE_PHANTOM_T5_ASPD_BONUS))

	var upt_atk: Dictionary = _weapon_mods.begin_attack(weapon_id)
	cd = maxf(0.045, cd * float(upt_atk["cd"]))
	_weapon_cooldowns[weapon_id] = cd
	_weapon_cd_max[weapon_id] = cd
	_swing_cooldown = cd

	# 切换手持近战武器贴图与 6 帧挥击动画
	_active_melee_id = weapon_id
	_active_melee_evolved = evolved
	var swing_anim_dur: float = 0.16 if weapon_id == "chainsaw" else (0.28 if weapon_id == "sledgehammer" else 0.22)
	if _char_sprite != null:
		_char_sprite.set_aim_dir(_aim_dir)
		_char_sprite.set_held_weapon(weapon_id, evolved)
		_char_sprite.play("swing", swing_anim_dur)

	var disp_name: String = WeaponDefs.get_display_name(weapon_id, evolved)
	RunState.set_last_weapon_name(disp_name)

	_swing_dir_sign = -_swing_dir_sign
	_swing_arc_full_circle = is_full_circle
	if is_full_circle:
		_swing_arc_kind = "slash_spin"
		_swing_arc_duration = 0.24
	elif weapon_id == "sledgehammer" or weapon_id == "flail" or (weapon_id == "katana" and evolved):
		_swing_arc_kind = "slash_heavy"
		_swing_arc_duration = 0.23
	else:
		_swing_arc_kind = "slash_light"
		_swing_arc_duration = 0.15 if weapon_id == "chainsaw" else 0.25
	_swing_arc_timer = _swing_arc_duration
	_swing_arc_yaw = _aim_yaw
	_swing_arc_dir = _aim_dir
	_swing_arc_gold = false
	_swing_arc_evolved = evolved
	_swing_arc_scale = clampf(rng / maxf(Tuning.PLAYER_SWING_RADIUS, 0.5), 0.75, 1.95)
	if evolved:
		_swing_arc_color = Palette.WEAPON_EVOLVED_GOLD
	elif weapon_id == "katana":
		_swing_arc_color = Palette.WEAPON_KATANA_BLADE
	elif weapon_id == "sledgehammer":
		_swing_arc_color = Palette.EXPLOSION_SHOCKWAVE
	elif weapon_id == "chainsaw":
		_swing_arc_color = Palette.EXPLOSION_FIRE
	elif weapon_id == "fish":
		_swing_arc_color = Palette.WEAPON_FISH_BODY
	else:
		_swing_arc_color = Palette.UI_TEXT

	_bat_anim_timer = swing_anim_dur
	_lunge_dir = _aim_dir
	_lunge_timer = Tuning.PLAYER_SWING_LUNGE_DURATION * (0.25 if weapon_id == "chainsaw" else (0.55 if weapon_id == "flail" else 1.0))
	_recoil_timer = 0.0

	var half_arc_rad: float = deg_to_rad(arc_deg * 0.5)
	var parry_count: int = 0

	# 0. 仅标了“能弹反”的近战武器（球棒、平底锅、武士刀、鱼）挥中子弹才算弹反
	if WeaponDefs.can_parry(weapon_id):
		var parry_range_mult: float = 1.0
		if weapon_id == "pan":
			parry_range_mult = Tuning.WEAPON_PAN_PARRY_RANGE_MULT
		elif weapon_id == "bat" and evolved:
			parry_range_mult = Tuning.WEAPON_BAT_EVO_PARRY_MULT
		var parry_dist_lim: float = (rng + 0.45) * parry_range_mult
		var parry_ang_lim: float = minf(PI, (half_arc_rad + deg_to_rad(18.0)) * parry_range_mult)
		var perfect_dist: float = Tuning.PARRY_PERFECT_DIST * (2.0 if (weapon_id == "pan" and level >= 5) else (1.35 if weapon_id == "pan" else 1.0))

		var proj_snap: Array = get_tree().get_nodes_in_group(&"projectiles").duplicate()
		for pr_v: Variant in proj_snap:
			if not is_instance_valid(pr_v) or not (pr_v is Node3D):
				continue
			var proj: Node3D = pr_v as Node3D
			if proj.has_method("is_parried") and bool(proj.call("is_parried")):
				continue
			var p_pos_3d: Vector3 = proj.global_position
			if absf(p_pos_3d.y - (global_position.y + 1.0)) > 1.85:
				continue
			var to_pr_xz := Vector3(p_pos_3d.x - global_position.x, 0.0, p_pos_3d.z - global_position.z)
			var dist_pr: float = to_pr_xz.length()
			var pr_is_net: bool = proj.has_method("is_net") and bool(proj.call("is_net"))
			if dist_pr > parry_dist_lim + (0.45 if pr_is_net else 0.0):
				continue
			var ang_pr: float = _aim_dir.angle_to(to_pr_xz.normalized()) if dist_pr > 0.02 else 0.0
			if ang_pr <= parry_ang_lim or dist_pr <= 1.25 * parry_range_mult:
				var is_perfect: bool = dist_pr <= perfect_dist
				if proj.has_method("parry"):
					proj.call("parry", _aim_dir, _aim_world_pos, is_perfect, self)
				_swing_arc_gold = true
				parry_count += 1
				if is_perfect:
					SFX.play("pan_clang" if weapon_id == "pan" else "parry_perfect", 2.0)
					FX.trigger_hitstop(Tuning.HITSTOP_PERFECT_PARRY_DURATION)
					FX.trigger_slowmo(Tuning.PARRY_PERFECT_SLOWMO_DURATION)
					FX.add_trauma(0.45)
					RunState.add_cash(Tuning.PARRY_PERFECT_BONUS_CASH)
					FX.spawn_sparks(p_pos_3d, _aim_dir, 32, Palette.PARRY_PERFECT_GOLD)
					FX.spawn_p5_hit(p_pos_3d, true, true)
					FX.spawn_landing_ring(Vector3(p_pos_3d.x, global_position.y, p_pos_3d.z), 1.8)
					FX.spawn_popup(p_pos_3d + Vector3(0.0, 0.75, 0.0), "完美弹反! +¥%d" % Tuning.PARRY_PERFECT_BONUS_CASH, true, Palette.PARRY_PERFECT_GOLD)
					# 进化“神锅”：完美弹反时发光获得 1 层免伤护盾
					if weapon_id == "pan" and evolved and not _god_pan_shield:
						_god_pan_shield = true
						_guard_label = "神锅挡伤! 铛!"
						if _char_sprite != null:
							_char_sprite.set_god_pan_shield(true)
						FX.spawn_popup(global_position + Vector3(0.0, 2.25, 0.0), "★ 神锅护盾激活! ★", true, Palette.WEAPON_EVOLVED_GOLD)
				else:
					SFX.play("pan_clang" if weapon_id == "pan" else "parry_clang", 1.0)
					FX.trigger_hitstop(Tuning.HITSTOP_PARRY_DURATION)
					FX.add_trauma(0.28)
					FX.spawn_sparks(p_pos_3d, _aim_dir, 18, Palette.PARRY_GOLD)
					FX.spawn_p5_hit(p_pos_3d, false, true)
					FX.spawn_popup(p_pos_3d + Vector3(0.0, 0.55, 0.0), "弹反!", false, Palette.PARRY_GOLD)
				projectile_parried.emit(proj, is_perfect)

	if parry_count > 0:
		_weapon_mods.on_parry(weapon_id)

	# 1. 收集范围内目标（家具、墙板、警察、装甲车、施工工人、新闻大屏）
	var hits: Array[Dictionary] = []
	for node: Node in get_tree().get_nodes_in_group(&"breakables"):
		if not is_instance_valid(node) or not (node is Breakable):
			continue
		var b: Breakable = node as Breakable
		if b.is_broken():
			continue
		var closest: Vector3 = b.get_closest_point_to(Vector3(global_position.x, Tuning.PLAYER_BAT_HEIGHT, global_position.z))
		if closest.y > global_position.y + Tuning.PLAYER_SWING_HEIGHT_REACH:
			continue
		var to_closest_xz := Vector3(closest.x - global_position.x, 0.0, closest.z - global_position.z)
		var dist: float = to_closest_xz.length()
		if dist > rng:
			continue
		if is_full_circle or dist <= Tuning.PLAYER_RADIUS + 0.28:
			hits.append({"breakable": b, "impact_pos": closest})
		else:
			var ang_c: float = _aim_dir.angle_to(to_closest_xz.normalized()) if dist > 0.02 else 0.0
			var to_ctr := Vector3(b.global_position.x - global_position.x, 0.0, b.global_position.z - global_position.z)
			var ang_ctr: float = _aim_dir.angle_to(to_ctr.normalized()) if to_ctr.length_squared() > 0.001 else 0.0
			if ang_c <= half_arc_rad or ang_ctr <= half_arc_rad:
				hits.append({"breakable": b, "impact_pos": closest})

	var wall_hits: Array[Dictionary] = []
	for w_node: Node in get_tree().get_nodes_in_group(&"wall_panels"):
		if not is_instance_valid(w_node) or not (w_node is WallPanelScript):
			continue
		var wp: WallPanelScript = w_node as WallPanelScript
		if wp.is_broken():
			continue
		var closest_w: Vector3 = wp.get_closest_point_to(Vector3(global_position.x, Tuning.PLAYER_BAT_HEIGHT, global_position.z))
		if closest_w.y > global_position.y + Tuning.PLAYER_SWING_HEIGHT_REACH:
			continue
		var to_w_xz := Vector3(closest_w.x - global_position.x, 0.0, closest_w.z - global_position.z)
		var dist_w: float = to_w_xz.length()
		if dist_w > rng:
			continue
		if is_full_circle or dist_w <= Tuning.PLAYER_RADIUS + 0.28:
			wall_hits.append({"panel": wp, "impact_pos": closest_w})
		else:
			var ang_w: float = _aim_dir.angle_to(to_w_xz.normalized()) if dist_w > 0.02 else 0.0
			var to_wc := Vector3(wp.global_position.x - global_position.x, 0.0, wp.global_position.z - global_position.z)
			var ang_wc: float = _aim_dir.angle_to(to_wc.normalized()) if to_wc.length_squared() > 0.001 else 0.0
			if ang_w <= half_arc_rad or ang_wc <= half_arc_rad:
				wall_hits.append({"panel": wp, "impact_pos": closest_w})

	var police_hits: Array[Police] = []
	for p_node: Node in get_tree().get_nodes_in_group(&"police"):
		if not is_instance_valid(p_node) or not (p_node is Police):
			continue
		var cop: Police = p_node as Police
		if cop.is_dead() or cop.is_in_caught_pile():
			continue
		var to_cop_xz := Vector3(cop.global_position.x - global_position.x, 0.0, cop.global_position.z - global_position.z)
		var dist_cop: float = maxf(0.0, to_cop_xz.length() - 0.34)
		if dist_cop > rng:
			continue
		if is_full_circle or dist_cop <= Tuning.PLAYER_RADIUS + 0.30:
			police_hits.append(cop)
		else:
			var ang_cop: float = _aim_dir.angle_to(to_cop_xz.normalized()) if to_cop_xz.length_squared() > 0.001 else 0.0
			if ang_cop <= half_arc_rad:
				police_hits.append(cop)

	var maodie_hits: Array[Node3D] = []
	for mb_node: Node in _boss_targets():
		if not is_instance_valid(mb_node) or not (mb_node is Node3D):
			continue
		if mb_node.has_method("is_defeated") and bool(mb_node.call("is_defeated")):
			continue
		var mb3d: Node3D = mb_node as Node3D
		if mb3d.has_method("intersects_melee_arc"):
			if bool(mb3d.call("intersects_melee_arc", global_position, _aim_dir, rng, half_arc_rad, is_full_circle)):
				maodie_hits.append(mb3d)
			continue
		var to_mb := Vector3(mb3d.global_position.x - global_position.x, 0.0, mb3d.global_position.z - global_position.z)
		var dist_mb: float = maxf(0.0, to_mb.length() - (float(mb3d.call("get_hit_radius")) if mb3d.has_method("get_hit_radius") else Tuning.MAODIE_HIT_RADIUS))
		if dist_mb > rng:
			continue
		var ang_mb: float = _aim_dir.angle_to(to_mb.normalized()) if to_mb.length_squared() > 0.001 else 0.0
		if is_full_circle or ang_mb <= half_arc_rad or dist_mb <= Tuning.PLAYER_RADIUS + 0.45:
			maodie_hits.append(mb3d)

	var tank_deflected: bool = false
	for t_node: Node in get_tree().get_nodes_in_group(&"tanks"):
		if not is_instance_valid(t_node) or not (t_node is Node3D):
			continue
		if t_node.has_method("is_destroyed") and bool(t_node.call("is_destroyed")):
			continue
		var t3d: Node3D = t_node as Node3D
		var to_t_xz := Vector3(t3d.global_position.x - global_position.x, 0.0, t3d.global_position.z - global_position.z)
		var dist_t: float = maxf(0.0, to_t_xz.length() - 1.95)
		if dist_t > rng:
			continue
		var ang_t: float = _aim_dir.angle_to(to_t_xz.normalized()) if to_t_xz.length_squared() > 0.001 else 0.0
		if is_full_circle or ang_t <= half_arc_rad or dist_t <= Tuning.PLAYER_RADIUS + 0.35:
			var imp_t: Vector3 = global_position + to_t_xz.normalized() * minf(to_t_xz.length(), rng) + Vector3(0.0, 1.0, 0.0)
			var heavy := evolved and weapon_id in ["sledgehammer", "chainsaw"]
			var panel := int(stats["damage"])
			if heavy:
				panel = maxi(8, panel * 2)
			if RunState.build != null:
				panel = RunState.build.compute_attack_damage(panel)
			var dealt: int = t_node.take_chip_damage(panel, weapon_id, disp_name, imp_t, heavy)
			_weapon_mods.on_boss_hit(t3d, weapon_id, dealt, _lunge_dir)
			if RunState.build != null:
				RunState.build.record_weapon_damage(weapon_id, dealt)
			tank_deflected = true

	# 空投钢索（吊运途中近战打中任意一根钢索立即打断）
	for cb_node: Node in get_tree().get_nodes_in_group(&"mech_cables").duplicate():
		if not is_instance_valid(cb_node) or not (cb_node is Node3D):
			continue
		var cb3d: Node3D = cb_node as Node3D
		var to_cb := Vector3(cb3d.global_position.x - global_position.x, 0.0, cb3d.global_position.z - global_position.z)
		if to_cb.length() <= rng + Tuning.MECH_DROP_CABLE_HIT_RADIUS:
			if cb3d.has_method("cut_by_player"):
				cb3d.call("cut_by_player", global_position + Vector3(0.0, 1.2, 0.0), disp_name)
				tank_deflected = true
				break

	# 警用机甲 Boss（近战先削外甲，碎甲后打本体）
	for mc_node: Node in get_tree().get_nodes_in_group(&"police_mechs"):
		if not is_instance_valid(mc_node) or not (mc_node is Node3D):
			continue
		if mc_node.has_method("is_defeated") and bool(mc_node.call("is_defeated")):
			continue
		var mc3d: Node3D = mc_node as Node3D
		var to_mc_xz := Vector3(mc3d.global_position.x - global_position.x, 0.0, mc3d.global_position.z - global_position.z)
		var dist_mc: float = maxf(0.0, to_mc_xz.length() - Tuning.MECH_BODY_RADIUS)
		if dist_mc > rng:
			continue
		var ang_mc: float = _aim_dir.angle_to(to_mc_xz.normalized()) if to_mc_xz.length_squared() > 0.001 else 0.0
		if is_full_circle or ang_mc <= half_arc_rad or dist_mc <= Tuning.PLAYER_RADIUS + 0.45:
			var imp_mc: Vector3 = global_position + (to_mc_xz.normalized() if to_mc_xz.length_squared() > 0.001 else _aim_dir) * minf(to_mc_xz.length(), rng) + Vector3(0.0, 1.15, 0.0)
			var panel := int(stats["damage"])
			if RunState.build != null:
				panel = RunState.build.compute_attack_damage(panel)
			var dealt: int = mc_node.take_melee_damage(panel, disp_name, imp_mc, _lunge_dir, weapon_id, evolved)
			_weapon_mods.on_boss_hit(mc3d, weapon_id, dealt, _lunge_dir)
			if RunState.build != null:
				RunState.build.record_weapon_damage(weapon_id, dealt)
			tank_deflected = true

	var worker_hits: Array[Node3D] = []
	for grp_civ_m: StringName in [&"construction_workers", &"reporters"]:
		for w_node: Node in get_tree().get_nodes_in_group(grp_civ_m):
			if not is_instance_valid(w_node) or not (w_node is Node3D):
				continue
			if w_node.has_method("is_dead") and bool(w_node.call("is_dead")):
				continue
			var w3d: Node3D = w_node as Node3D
			var to_w_xz := Vector3(w3d.global_position.x - global_position.x, 0.0, w3d.global_position.z - global_position.z)
			var dist_w2: float = maxf(0.0, to_w_xz.length() - 0.34)
			if dist_w2 > rng:
				continue
			var ang_w2: float = _aim_dir.angle_to(to_w_xz.normalized()) if to_w_xz.length_squared() > 0.001 else 0.0
			if is_full_circle or ang_w2 <= half_arc_rad or dist_w2 <= Tuning.PLAYER_RADIUS + 0.30:
				worker_hits.append(w3d)

	var screen_hits: Array[Node3D] = []
	for ns_node: Node in get_tree().get_nodes_in_group(&"news_screens"):
		if not is_instance_valid(ns_node) or not (ns_node is Node3D):
			continue
		if ns_node.has_method("is_broken") and bool(ns_node.call("is_broken")):
			continue
		var ns3d: Node3D = ns_node as Node3D
		var hit_pt_ns: Vector3 = ns3d.call("get_closest_point_to", Vector3(global_position.x, Tuning.PLAYER_BAT_HEIGHT, global_position.z)) if ns3d.has_method("get_closest_point_to") else ns3d.global_position
		var to_ns_xz := Vector3(hit_pt_ns.x - global_position.x, 0.0, hit_pt_ns.z - global_position.z)
		var dist_ns: float = to_ns_xz.length()
		if dist_ns > rng + 0.55:
			continue
		var ang_ns: float = _aim_dir.angle_to(to_ns_xz.normalized()) if dist_ns > 0.02 else 0.0
		if is_full_circle or ang_ns <= half_arc_rad + deg_to_rad(15.0) or dist_ns <= Tuning.PLAYER_RADIUS + 0.45:
			screen_hits.append(ns3d)

	# 幻影 T4 居合追身：完美闪避后 1.5s 内，本次攻击额外斩出 1 道穿透残影斩
	if _iaido_slash_timer > 0.0:
		_iaido_slash_timer = 0.0
		_spawn_phantom_t4_slash(_aim_dir)

	# 挥击专属前置特效（无论是否打中都会触发的武器特质：村雨剑气、电锯嗡嗡火星、大锤砸地、流星锤勾拽）
	var special_hit: bool = _trigger_melee_special_effects(weapon_id, level, evolved, stats)
	# 检测医疗兵担架独立受击盒（打中担架使伤员摔下来）
	for st_v: Variant in get_tree().get_nodes_in_group(&"stretcher_hitboxes").duplicate():
		if not is_instance_valid(st_v) or not (st_v is Node3D):
			continue
		var st3d: Node3D = st_v as Node3D
		var to_st := Vector3(st3d.global_position.x - global_position.x, 0.0, st3d.global_position.z - global_position.z)
		if to_st.length() <= rng + 0.95:
			var sq_v: Variant = st3d.get_meta("medic_squad", null)
			if is_instance_valid(sq_v) and sq_v.has_method("take_stretcher_hit"):
				sq_v.call("take_stretcher_hit", _lunge_dir, maxi(1, int(stats["damage"])))
				special_hit = true
	# 检测自爆无人机群：玩家近战攻击命中即触发弹反（沿玩家朝向往回飞 8m 炸警察并连锁引爆）
	for dr_v: Variant in get_tree().get_nodes_in_group(&"suicide_drones").duplicate():
		if not is_instance_valid(dr_v) or not (dr_v is Node3D):
			continue
		var dr3d: Node3D = dr_v as Node3D
		if dr3d.has_method("is_dead") and bool(dr3d.call("is_dead")):
			continue
		if dr3d.has_method("is_parried") and bool(dr3d.call("is_parried")):
			continue
		var to_dr := Vector3(dr3d.global_position.x - global_position.x, 0.0, dr3d.global_position.z - global_position.z)
		var dist_dr: float = to_dr.length()
		if dist_dr <= rng + 1.15 and absf(dr3d.global_position.y - (global_position.y + 1.4)) <= 2.3:
			var ang_dr: float = _aim_dir.angle_to(to_dr.normalized()) if dist_dr > 0.05 else 0.0
			if is_full_circle or ang_dr <= minf(PI, half_arc_rad + deg_to_rad(25.0)) or dist_dr <= 1.6:
				if dr3d.has_method("parry") and bool(dr3d.call("parry", _aim_dir, self)):
					_swing_arc_gold = true
					parry_count += 1
					special_hit = true
	# 检测高压水枪车：近战直接砸伤车体
	for wt_v: Variant in get_tree().get_nodes_in_group(&"water_trucks").duplicate():
		if not is_instance_valid(wt_v) or not (wt_v is Node3D):
			continue
		var wt3d: Node3D = wt_v as Node3D
		if wt3d.has_method("is_destroyed") and bool(wt3d.call("is_destroyed")):
			continue
		var to_wt := Vector3(wt3d.global_position.x - global_position.x, 0.0, wt3d.global_position.z - global_position.z)
		var dist_wt: float = maxf(0.0, to_wt.length() - 2.05)
		if dist_wt <= rng:
			var ang_wt: float = _aim_dir.angle_to(to_wt.normalized()) if to_wt.length_squared() > 0.001 else 0.0
			if is_full_circle or ang_wt <= half_arc_rad or dist_wt <= Tuning.PLAYER_RADIUS + 0.45:
				var wt_dmg: int = maxi(1, int(stats["damage"]))
				if RunState.build != null:
					wt_dmg = RunState.build.compute_attack_damage(wt_dmg)
				var imp_wt: Vector3 = global_position + (to_wt.normalized() if to_wt.length_squared() > 0.001 else _aim_dir) * minf(to_wt.length(), rng) + Vector3(0.0, 1.1, 0.0)
				if wt3d.has_method("take_player_damage"):
					wt3d.call("take_player_damage", wt_dmg, imp_wt, disp_name)
				special_hit = true
	weapon_attacked.emit(weapon_id, evolved)
	_fate.on_melee_swing(_aim_dir, rng, arc_deg, int(stats["damage"]))

	if hits.is_empty() and wall_hits.is_empty() and police_hits.is_empty() and maodie_hits.is_empty() and worker_hits.is_empty() and screen_hits.is_empty() and parry_count == 0 and not tank_deflected and not special_hit:
		_play_melee_miss_sfx(weapon_id)
		return

	# 平衡 1：完美闪避后的 2s 反击状态（本次命中消耗反击，必暴击 ×1.75 且回 3 HP）
	var use_counter_crit: bool = false
	if _counter_buff_timer > 0.0 and (not hits.is_empty() or not wall_hits.is_empty() or not police_hits.is_empty() or not maodie_hits.is_empty() or not worker_hits.is_empty() or not screen_hits.is_empty() or tank_deflected):
		use_counter_crit = true
		_counter_buff_timer = 0.0
		_swing_arc_gold = true
		var healed_c: int = heal(Tuning.PERFECT_DODGE_HEAL)
		var counter_lbl: String = "反击暴击! +%dHP" % healed_c if healed_c > 0 else "反击暴击!"
		FX.spawn_popup(global_position + Vector3(0.0, 2.05, 0.0), counter_lbl, true, Palette.PERFECT_DODGE_CYAN_GOLD)
	trigger_sage_hit_passives(global_position + _aim_dir * 1.4, use_counter_crit, hits.size() + wall_hits.size() + police_hits.size() + maodie_hits.size() + worker_hits.size() + screen_hits.size())

	# 命中反馈与伤害结算
	if weapon_id != "chainsaw":
		if _char_sprite != null:
			_char_sprite.snap_swing_contact()
		_swing_arc_timer = minf(_swing_arc_timer, _swing_arc_duration * 0.64) # 刀光也直接扫到位
		_refresh_slash_arc()
		_lunge_timer = 0.0
		_recoil_timer = Tuning.PLAYER_HIT_RECOIL_DURATION

	var base_raw: int = maxi(1, roundi(float(stats["damage"]) * float(upt_atk["mult"])))
	if weapon_id == "chainsaw" and not (hits.is_empty() and wall_hits.is_empty()):
		_weapon_mods.sawdust(_aim_dir, RunState.build.compute_attack_damage(int(stats["damage"])) if RunState.build != null else int(stats["damage"]))
	var break_shield: bool = (weapon_id == "sledgehammer" and level >= 5) or (weapon_id == "chainsaw" and level >= 5) or (weapon_id == "flail" and evolved)
	var is_katana_double: bool = (weapon_id == "katana" and level >= 5)
	var custom_hit_sfx: String = "pan_clang" if weapon_id == "pan" else ("fish_slap" if weapon_id == "fish" else ("sledge_slam" if weapon_id == "sledgehammer" else ("katana_slash" if weapon_id == "katana" else ("chainsaw_buzz" if weapon_id == "chainsaw" else ""))))

	if weapon_id == "sledgehammer":
		SFX.hit("sledge_slam", HitFeel.HEAVY if use_counter_crit else HitFeel.MID, 2.0)
		FX.add_trauma(0.58)
		FX.spawn_p5_slam(global_position + _aim_dir * 1.4, 2.2, evolved)
		FX.spawn_dust(global_position + _aim_dir * 1.4, Vector3.UP, 14, Palette.RUBBLE_DUST, Vector3(0.8, 0.25, 0.8))
	elif weapon_id == "chainsaw":
		SFX.play("chainsaw_buzz", -2.5)
	elif weapon_id == "katana":
		SFX.hit("katana_slash", HitFeel.MID, 0.5)
	elif weapon_id == "flail":
		SFX.play("flail_whirl", -1.5)

	var any_melee_hit_pos: Vector3 = global_position + _aim_dir * 1.2
	var had_melee_target_hit: bool = false
	for entry: Dictionary in hits:
		var b: Breakable = entry["breakable"]
		var impact_pos: Vector3 = entry["impact_pos"]
		if is_instance_valid(b) and not b.is_broken():
			had_melee_target_hit = true
			any_melee_hit_pos = impact_pos
			var hit_roll: Dictionary = _roll_melee_damage(weapon_id, level, evolved, base_raw, crit_chance, is_katana_double, use_counter_crit, meme_atk)
			var dmg_f: int = int(hit_roll["damage"])
			if bool(hit_roll["instakill"]):
				dmg_f = maxi(dmg_f, b.max_hp)
			b.take_hit(dmg_f, _lunge_dir, impact_pos, false, kb_mult, weapon_id == "chainsaw")
			if bool(hit_roll.get("is_crit", false)) and is_instance_valid(_meme_runtime):
				_meme_runtime.on_crit_triggered(impact_pos)
			var is_heavy_b: bool = weapon_id == "sledgehammer" or use_counter_crit or bool(hit_roll["instakill"]) or bool(hit_roll.get("fish_crit", false)) or b.is_broken()
			FX.spawn_p5_hit(impact_pos + Vector3(0.0, 0.25, 0.0), is_heavy_b, evolved or use_counter_crit, _lunge_dir)
			if RunState.build != null:
				RunState.build.record_weapon_damage(weapon_id, dmg_f)
			if weapon_id == "chainsaw":
				FX.spawn_sparks(impact_pos, -_lunge_dir, 8, Palette.EXPLOSION_CORE)
			elif not String(hit_roll["popup"]).is_empty():
				FX.spawn_popup(impact_pos + Vector3(0.0, 0.65, 0.0), String(hit_roll["popup"]), true, hit_roll["color"] as Color)

	for w_entry: Dictionary in wall_hits:
		var wp: WallPanelScript = w_entry["panel"]
		var w_impact: Vector3 = w_entry["impact_pos"]
		if is_instance_valid(wp) and not wp.is_broken():
			had_melee_target_hit = true
			any_melee_hit_pos = w_impact
			var hit_roll: Dictionary = _roll_melee_damage(weapon_id, level, evolved, base_raw, crit_chance, is_katana_double, use_counter_crit, meme_atk)
			var w_dmg: int = maxi(1, int(roundf(float(int(hit_roll["damage"])) * wall_mult)))
			if RunState.build != null:
				w_dmg += RunState.build.get_wall_damage_bonus()
			if bool(hit_roll["instakill"]):
				w_dmg = maxi(w_dmg, wp.max_hp)
			wp.take_hit(w_dmg, _lunge_dir, w_impact, false, weapon_id == "chainsaw", is_heavy_wall)
			if wp.is_broken():
				_weapon_mods.on_wall_broken(weapon_id, w_impact, _lunge_dir)
			if bool(hit_roll.get("is_crit", false)) and is_instance_valid(_meme_runtime):
				_meme_runtime.on_crit_triggered(w_impact)
			FX.spawn_p5_hit(w_impact + Vector3(0.0, 0.25, 0.0), weapon_id == "sledgehammer" or use_counter_crit or wp.is_broken(), evolved or use_counter_crit, -_lunge_dir)
			if RunState.build != null:
				RunState.build.record_weapon_damage(weapon_id, w_dmg)
			if weapon_id == "chainsaw":
				FX.spawn_sparks(w_impact, -_lunge_dir, 12, Palette.EXPLOSION_FIRE)
			elif not String(hit_roll["popup"]).is_empty():
				FX.spawn_popup(w_impact + Vector3(0.0, 0.55, 0.0), String(hit_roll["popup"]), true, hit_roll["color"] as Color)

	for cop: Police in police_hits:
		if not is_instance_valid(cop) or cop.is_dead():
			continue
		if not break_shield and cop.is_blocked_by_shield(global_position):
			var bounce_d: Vector3 = cop.trigger_shield_block(global_position, weapon_id)
			attack_deflected.emit()
			if not bounce_d.is_zero_approx():
				apply_external_knockback(bounce_d, Tuning.RIOT_BLOCK_BOUNCE_DIST * Tuning.ARMOR_BOUNCE_MULT, Tuning.RIOT_BLOCK_BOUNCE_DURATION)
			continue
		had_melee_target_hit = true
		any_melee_hit_pos = cop.global_position
		var hit_roll: Dictionary = _roll_melee_damage(weapon_id, level, evolved, base_raw, crit_chance, is_katana_double, use_counter_crit, meme_atk)
		var dmg_p: int = int(hit_roll["damage"])
		if bool(hit_roll["instakill"]):
			dmg_p = maxi(999, cop.max_hp)
		var stun_t: float = 2.2 if (weapon_id == "pan" and level >= 3) else (1.8 if weapon_id == "sledgehammer" else (0.35 if weapon_id == "chainsaw" else -1.0))
		var kb_d: float = Tuning.POLICE_KNOCKBACK_DIST * kb_mult
		var kb_s: float = Tuning.POLICE_KNOCKBACK_SPEED * sqrt(maxf(kb_mult, 0.35))
		var hit_dir: Vector3 = (cop.global_position - global_position)
		hit_dir.y = 0.0
		hit_dir = hit_dir.normalized() if (is_full_circle and hit_dir.length_squared() > 0.001) else _lunge_dir
		var eff_sfx: String = "" if bool(hit_roll.get("fish_crit", false)) else custom_hit_sfx
		cop.take_weapon_hit(
			hit_dir,
			global_position,
			dmg_p,
			kb_d,
			kb_s,
			stun_t,
			weapon_id,
			break_shield,
			eff_sfx,
			String(hit_roll["popup"]),
			hit_roll["color"] as Color,
			weapon_id == "chainsaw"
		)
		if is_instance_valid(_meme_runtime):
			if bool(hit_roll.get("is_crit", false)):
				_meme_runtime.on_crit_triggered(cop.global_position)
			_meme_runtime.on_enemy_hit(cop, cop.global_position)
		if is_instance_valid(cop) and not cop.is_dead():
			if (weapon_id == "bat" and evolved) or (weapon_id == "chainsaw" and level >= 5):
				cop.apply_bleed(Tuning.WEAPON_BAT_BLEED_DMG, Tuning.WEAPON_BAT_BLEED_DURATION, weapon_id)
		if weapon_id == "chainsaw":
			FX.spawn_sparks(cop.global_position + Vector3(0.0, 0.9, 0.0), hit_dir, 8, Palette.EXPLOSION_FIRE)
		police_hit.emit(cop)

	for mb3d: Node3D in maodie_hits:
		if not is_instance_valid(mb3d) or (mb3d.has_method("is_defeated") and bool(mb3d.call("is_defeated"))):
			continue
		had_melee_target_hit = true
		any_melee_hit_pos = mb3d.global_position
		var hit_roll_m: Dictionary = _roll_melee_damage(weapon_id, level, evolved, base_raw, crit_chance, is_katana_double, use_counter_crit, meme_atk)
		var dmg_m: int = int(hit_roll_m["damage"])
		if bool(hit_roll_m["instakill"]):
			dmg_m = maxi(dmg_m, 45)
		var mb_dir := Vector3(mb3d.global_position.x - global_position.x, 0.0, mb3d.global_position.z - global_position.z)
		mb_dir = mb_dir.normalized() if mb_dir.length_squared() > 0.001 else _lunge_dir
		if mb3d.has_method("take_damage"):
			var heavy_m: bool = weapon_id == "sledgehammer" or use_counter_crit or bool(hit_roll_m.get("fish_crit", false)) or String(hit_roll_m["popup"]).find("暴击") >= 0
			mb3d.call("take_damage", dmg_m, mb_dir, mb3d.global_position + Vector3(0.0, 1.4, 0.0), String(hit_roll_m["popup"]), heavy_m)
			if weapon_id != "chainsaw":
				HitFeel.kick(HitFeel.HEAVY if heavy_m else HitFeel.MID, mb_dir)
			if is_instance_valid(_meme_runtime):
				if bool(hit_roll_m.get("is_crit", false)):
					_meme_runtime.on_crit_triggered(mb3d.global_position)
				_meme_runtime.on_enemy_hit(mb3d, mb3d.global_position)
			if RunState.build != null:
				RunState.build.record_weapon_damage(weapon_id, dmg_m)
			_weapon_mods.on_boss_hit(mb3d, weapon_id, dmg_m, mb_dir)

	if had_melee_target_hit:
		_fate.on_melee_connect()
	if had_melee_target_hit and is_instance_valid(_meme_runtime):
		_meme_runtime.on_melee_hit_any(any_melee_hit_pos)

	for wk: Node3D in worker_hits:
		if is_instance_valid(wk) and wk.has_method("take_player_hit"):
			var wk_dmg: int = maxi(1, int(roundf(float(maxi(1, base_raw)) * (Tuning.PERFECT_DODGE_COUNTER_CRIT_MULT if use_counter_crit else 1.0))))
			wk.call("take_player_hit", _lunge_dir, global_position, wk_dmg)
			if RunState.build != null:
				RunState.build.record_weapon_damage(weapon_id, wk_dmg)

	for ns: Node3D in screen_hits:
		if is_instance_valid(ns) and ns.has_method("take_hit"):
			var ns_dmg: int = RunState.build.compute_attack_damage(base_raw) if RunState.build != null else base_raw
			if use_counter_crit:
				ns_dmg = maxi(1, int(roundf(float(ns_dmg) * Tuning.PERFECT_DODGE_COUNTER_CRIT_MULT)))
			ns.call("take_hit", ns_dmg, _lunge_dir, ns.global_position)
			if RunState.build != null:
				RunState.build.record_weapon_damage(weapon_id, ns_dmg)

	# 幻影 T5 超频态：每次近战命中带 1 个残影同步复读 50% 伤害
	if _overclock_timer > 0.0 and not _in_overclock_echo:
		_in_overclock_echo = true
		var echo_dmg: int = maxi(1, int(roundf(float(RunState.build.compute_attack_damage(base_raw) if RunState.build != null else base_raw) * Tuning.DODGE_PHANTOM_T5_ECHO_RATIO)))
		if _char_sprite != null:
			var e_tex: ImageTexture = _char_sprite.capture_ghost_texture()
			if e_tex != null:
				FX.spawn_dash_ghost(_char_sprite.get_sprite_world_position() + _aim_dir * 0.45, e_tex, _char_sprite.get_sprite_pixel_size(), Palette.PERFECT_DODGE_CYAN_GOLD, 0.72, 0.25, 1.8)
		for cop_e: Police in police_hits:
			if is_instance_valid(cop_e) and not cop_e.is_dead():
				cop_e.take_weapon_hit(_lunge_dir, global_position, echo_dmg, 0.8, 5.0, 0.04, weapon_id, true, "", "残影 +%d" % echo_dmg, Palette.PERFECT_DODGE_CYAN_GOLD, true)
		for mb_e: Node3D in maodie_hits:
			if is_instance_valid(mb_e) and not (mb_e.has_method("is_defeated") and bool(mb_e.call("is_defeated"))):
				if mb_e.has_method("take_damage"):
					mb_e.call("take_damage", echo_dmg, _lunge_dir, mb_e.global_position + Vector3(0.0, 1.4, 0.0), "残影", true)
		for b_entry: Dictionary in hits:
			var b_e: Breakable = b_entry["breakable"]
			if is_instance_valid(b_e) and not b_e.is_broken():
				b_e.take_hit(echo_dmg, _lunge_dir, b_entry["impact_pos"], true, 0.3, true)
		if RunState.build != null:
			RunState.build.notify_dodge_node_triggered("phantom_t5", global_position)
		_in_overclock_echo = false


func _roll_melee_damage(weapon_id: String, level: int, evolved: bool, base_raw: int, crit_chance: float, is_katana_double: bool, force_counter_crit: bool = false, meme_atk: Dictionary = {}) -> Dictionary:
	var dmg: int = 1
	var popup: String = ""
	var col: Color = Palette.UI_TEXT
	var instakill: bool = false
	var is_fish_crit: bool = false
	var did_crit: bool = false
	var melee_meme_mult: float = _meme_runtime.get_melee_damage_mult() if is_instance_valid(_meme_runtime) else 1.0
	var emo_mult: float = float(meme_atk.get("emo_mult", 1.0))
	var gaoya_crit: bool = bool(meme_atk.get("gaoya_crit", false))

	if weapon_id == "fish":
		_fish_hit_counter += 1
		if evolved and (_fish_hit_counter % Tuning.WEAPON_FISH_EVO_INSTAKILL_EVERY == 0):
			instakill = true
			dmg = 999
			popup = "咸鱼翻身!! 秒杀!"
			col = Palette.WEAPON_EVOLVED_GOLD
			FX.add_trauma(0.65)
		elif _weapon_mods.fish_pity(randf() < Tuning.WEAPON_FISH_CRIT_CHANCE):
			is_fish_crit = true
			if WeaponMods.has("fish", "fish_rain"):
				_gadgets.fish_rain(global_position + _aim_dir * 1.5, Tuning.WTYPE_FISH_RAIN_DMG)
			did_crit = true
			dmg = Tuning.WEAPON_FISH_CRIT_DMG
			popup = "咸鱼暴击！100"
			col = Palette.WEAPON_EVOLVED_GOLD
			SFX.play("fish_crit", 1.8)
			FX.add_trauma(0.48)
			FX.spawn_sparks(global_position + _aim_dir * 1.2 + Vector3(0.0, 0.9, 0.0), _aim_dir, 20, Palette.WEAPON_EVOLVED_GOLD)
			fish_crit_triggered.emit(global_position + _aim_dir * 1.1, dmg)
		else:
			var lv_add: int = maxi(0, level - 1) * Tuning.WEAPON_FISH_DMG_PER_LEVEL
			var min_d: int = Tuning.WEAPON_FISH_MIN_DMG + lv_add
			var max_d: int = Tuning.WEAPON_FISH_MAX_DMG + lv_add
			var r1: int = randi_range(min_d, max_d)
			if level >= 3:
				var r2: int = randi_range(min_d, max_d)
				r1 = maxi(r1, r2)
			if evolved:
				r1 = maxi(1, int(roundf(float(r1) * 1.25)))
			dmg = RunState.build.compute_attack_damage(r1) if RunState.build != null else r1
			dmg = maxi(1, int(roundf(float(dmg) * melee_meme_mult * emo_mult)))
			if gaoya_crit:
				did_crit = true
				dmg = maxi(1, int(roundf(float(dmg) * Tuning.MEME_GAOYA_CRIT_MULT)))
				popup = "高雅暴击! %d" % dmg
				col = Color(1.0, 0.90, 0.18)
			elif force_counter_crit:
				did_crit = true
				dmg = maxi(1, int(roundf(float(dmg) * Tuning.PERFECT_DODGE_COUNTER_CRIT_MULT)))
				popup = "反击啪叽! %d" % dmg
				col = Palette.PERFECT_DODGE_CYAN_GOLD
			elif randf() < crit_chance:
				did_crit = true
				var c_mult_f: float = RunState.build.get_crit_damage_mult() if RunState.build != null else Tuning.MEME_CRIT_MULT
				dmg = maxi(1, int(roundf(float(dmg) * c_mult_f)))
				popup = "暴击! %d" % dmg
				col = Color(1.0, 0.90, 0.18)
			else:
				popup = "啪叽! %d" % dmg
				col = Palette.WEAPON_FISH_BODY
	else:
		dmg = RunState.build.compute_attack_damage(base_raw) if RunState.build != null else base_raw
		dmg = maxi(1, int(roundf(float(dmg) * melee_meme_mult * emo_mult)))
		if is_katana_double:
			dmg = maxi(1, int(roundf(float(dmg) * Tuning.WEAPON_KATANA_LV5_MULT)))
		var is_crit: bool = gaoya_crit or force_counter_crit or (randf() < crit_chance)
		if is_crit:
			did_crit = true
			var c_mult: float = RunState.build.get_crit_damage_mult() if RunState.build != null else Tuning.MEME_CRIT_MULT
			if weapon_id == "katana":
				c_mult = maxf(c_mult, Tuning.WEAPON_KATANA_CRIT_MULT)
			if force_counter_crit:
				c_mult = maxf(c_mult, Tuning.PERFECT_DODGE_COUNTER_CRIT_MULT)
			if gaoya_crit:
				c_mult = maxf(c_mult, Tuning.MEME_GAOYA_CRIT_MULT)
			dmg = maxi(1, int(roundf(float(dmg) * c_mult)))
			if gaoya_crit:
				popup = "高雅暴击! %d" % dmg
				col = Color(1.0, 0.90, 0.18)
			elif force_counter_crit:
				popup = "反击暴击! %d" % dmg
				col = Palette.PERFECT_DODGE_CYAN_GOLD
			else:
				popup = "暴击! %d" % dmg
				col = Color(1.0, 0.90, 0.18)
			if weapon_id == "katana" and level >= 3 and not gaoya_crit:
				dmg += maxi(1, base_raw)
				popup = "居合暴击! %d" % dmg
		elif weapon_id == "pan":
			popup = "铛!"
			col = Palette.WEAPON_EVOLVED_GOLD if evolved else Palette.SPARK

	dmg = maxi(1, roundi(float(dmg) * _fate.melee_mult()))
	if _arc_hit_mult > 1.001:
		dmg = roundi(float(dmg) * _arc_hit_mult)
		popup = "背刺! %d" % dmg
		col = Palette.ARCANA_HERMIT
	return {
		"damage": dmg,
		"popup": popup,
		"color": col,
		"instakill": instakill,
		"fish_crit": is_fish_crit,
		"is_crit": did_crit,
	}


func _play_melee_miss_sfx(weapon_id: String) -> void:
	match weapon_id:
		"chainsaw":
			SFX.play("chainsaw_buzz", -4.0)
			FX.spawn_sparks(global_position + _aim_dir * 1.0 + Vector3(0.0, 0.9, 0.0), _aim_dir, 3, Palette.EXPLOSION_FIRE)
		"katana":
			SFX.play("katana_slash", -3.0)
		"flail":
			SFX.play("flail_whirl", -3.0)
		"sledgehammer":
			SFX.play("sledge_slam", -4.0)
		_:
			SFX.play("whoosh", Tuning.SFX_WHOOSH_OFFSET_DB)


func _trigger_melee_special_effects(weapon_id: String, level: int, evolved: bool, stats: Dictionary) -> bool:
	var did_hit: bool = false
	var dmg: int = RunState.build.compute_attack_damage(int(stats["damage"])) if RunState.build != null else int(stats["damage"])

	# 1. 球棒 5 级大满贯：附带前方震荡冲击波，额外扫伤周围目标
	if weapon_id == "bat" and level >= 5:
		var shock_center: Vector3 = global_position + _aim_dir * 1.5
		FX.spawn_landing_ring(shock_center, 2.2)
		FX.spawn_p5_slam(shock_center, 2.2, evolved)
		var wave_dmg: int = maxi(1, dmg / 2)
		for p_v: Variant in get_tree().get_nodes_in_group(&"police").duplicate():
			if not is_instance_valid(p_v) or not (p_v is Police):
				continue
			var cop: Police = p_v as Police
			if cop.is_dead() or cop.is_in_caught_pile():
				continue
			var d_sc: float = Vector2(cop.global_position.x - shock_center.x, cop.global_position.z - shock_center.z).length()
			if d_sc <= 2.2:
				cop.take_weapon_hit(_aim_dir, global_position, wave_dmg, 2.6, 12.0, 0.85, "bat", false, "", "大满贯!", Palette.WEAPON_EVOLVED_GOLD if evolved else Palette.COIN, true)
				did_hit = true
		for b_v: Variant in get_tree().get_nodes_in_group(&"breakables").duplicate():
			if not is_instance_valid(b_v) or not (b_v is Breakable):
				continue
			var b: Breakable = b_v as Breakable
			if b.is_broken() or b.mat_type == BreakableMaterials.Type.CAMERA:
				continue
			var d_sb: float = Vector2(b.global_position.x - shock_center.x, b.global_position.z - shock_center.z).length()
			if d_sb <= 2.2:
				b.take_hit(wave_dmg, _aim_dir, b.global_position, false, 1.35, true)
				if RunState.build != null:
					RunState.build.record_weapon_damage("bat", wave_dmg)
				did_hit = true

	# 2. 大锤 3 级地裂重砸 + 进化拆迁锤每第 3 下强力地震波
	if weapon_id == "sledgehammer":
		_sledge_swing_count += 1
		if level >= 3:
			did_hit = _trigger_sledge_fissure(dmg, float(stats["wall_mult"]), evolved) or did_hit
		if evolved and (_sledge_swing_count % 3 == 0):
			did_hit = _trigger_sledge_quake(dmg, float(stats["wall_mult"])) or did_hit
		if WeaponMods.has("sledgehammer", "aftershock"):
			_gadgets.aftershock(global_position + _aim_dir * 1.6, maxi(1, roundi(float(dmg) * 0.6)), float(stats["wall_mult"]), evolved)

	# 3. 进化武士刀“村雨”：每次挥刀发射高速穿透剑气
	if weapon_id == "katana" and evolved:
		_spawn_weapon_projectile({
			"kind": WeaponProjectile.KIND_SWORD_WAVE,
			"weapon_id": "katana",
			"level": level,
			"evolved": true,
			"owner": self,
			"start_pos": global_position + Vector3(0.0, 1.0, 0.0) + _aim_dir * 0.75,
			"dir": _aim_dir,
			"speed": Tuning.WEAPON_KATANA_WAVE_SPEED,
			"damage": maxi(2, dmg),
			"wall_mult": 1.6,
			"kb_mult": 1.4,
			"max_range": Tuning.WEAPON_KATANA_WAVE_RANGE,
			"is_heavy_wall": true,
			"break_shield": true,
		})

	# 4. 链枷 5 级满速旋风气浪 + 进化流星锤勾拽 6.8m 内警察
	if weapon_id == "flail":
		if level >= 5 and _flail_combo_stacks >= 5:
			var gale_r: float = float(stats["range"]) + 0.65
			FX.spawn_landing_ring(global_position, gale_r)
			var gale_dmg: int = maxi(1, dmg / 2)
			for p_v: Variant in get_tree().get_nodes_in_group(&"police").duplicate():
				if not is_instance_valid(p_v) or not (p_v is Police):
					continue
				var cop: Police = p_v as Police
				if cop.is_dead() or cop.is_in_caught_pile():
					continue
				var diff_g := Vector3(cop.global_position.x - global_position.x, 0.0, cop.global_position.z - global_position.z)
				if diff_g.length() <= gale_r:
					var out_g: Vector3 = diff_g.normalized() if diff_g.length_squared() > 0.001 else _aim_dir
					cop.take_weapon_hit(out_g, global_position, gale_dmg, 2.4, 11.0, 0.75, "flail", evolved, "", "旋风!", Palette.WEAPON_EVOLVED_GOLD if evolved else Palette.UI_TEXT, true)
					did_hit = true
		if evolved:
			var hook_r: float = Tuning.WEAPON_FLAIL_EVO_HOOK_RADIUS
			for p_v: Variant in get_tree().get_nodes_in_group(&"police").duplicate():
				if not is_instance_valid(p_v) or not (p_v is Police):
					continue
				var cop: Police = p_v as Police
				if cop.is_dead() or cop.is_in_caught_pile():
					continue
				var d_c: float = Vector2(cop.global_position.x - global_position.x, cop.global_position.z - global_position.z).length()
				if d_c > float(stats["range"]) and d_c <= hook_r:
					cop.pull_towards(global_position, 17.0)
					did_hit = true

	return did_hit


func _trigger_sledge_fissure(dmg: int, wall_mult: float, evolved: bool) -> bool:
	var hit_any: bool = false
	var step_len: float = Tuning.WEAPON_SLEDGE_FISSURE_LENGTH
	FX.spawn_p5_slam(global_position + _aim_dir * (step_len * 0.45), 2.4, evolved)
	for s_i: int in range(1, 4):
		var pt: Vector3 = global_position + _aim_dir * (step_len * float(s_i) / 3.0)
		FX.spawn_dust(pt + Vector3(0.0, 0.15, 0.0), Vector3.UP, 6, Palette.WALL_CONCRETE_DUST if evolved else Palette.RUBBLE_DUST, Vector3(0.35, 0.2, 0.35))
	var seg_a: Vector3 = global_position
	var seg_b: Vector3 = global_position + _aim_dir * step_len
	for p_v: Variant in get_tree().get_nodes_in_group(&"police").duplicate():
		if not is_instance_valid(p_v) or not (p_v is Police):
			continue
		var cop: Police = p_v as Police
		if cop.is_dead() or cop.is_in_caught_pile():
			continue
		if _dist_point_to_seg_xz(cop.global_position, seg_a, seg_b) <= 1.05:
			cop.take_weapon_hit(_aim_dir, global_position, maxi(1, dmg / 2), 2.8, 12.0, 1.3, "sledgehammer", true, "", "地裂!", Palette.EXPLOSION_SHOCKWAVE, true)
			hit_any = true
	for mb_v: Variant in _boss_targets():
		if is_instance_valid(mb_v) and mb_v is Node3D and not bool(mb_v.call("is_defeated")):
			var mb3d: Node3D = mb_v as Node3D
			var mb_hit_fis: bool = bool(mb3d.call("intersects_segment_xz", seg_a, seg_b, 1.05)) if mb3d.has_method("intersects_segment_xz") else (_dist_point_to_seg_xz(mb3d.global_position, seg_a, seg_b) <= 1.05 + (float(mb3d.call("get_hit_radius")) if mb3d.has_method("get_hit_radius") else Tuning.MAODIE_HIT_RADIUS))
			if mb_hit_fis:
				mb3d.call("take_damage", maxi(2, dmg / 2), _aim_dir, mb3d.global_position + Vector3(0.0, 1.2, 0.0), "地裂", false)
				hit_any = true
	for w_v: Variant in get_tree().get_nodes_in_group(&"wall_panels").duplicate():
		if not is_instance_valid(w_v) or not (w_v is WallPanelScript):
			continue
		var wp: WallPanelScript = w_v as WallPanelScript
		if wp.is_broken():
			continue
		if _dist_point_to_seg_xz(wp.global_position, seg_a, seg_b) <= 1.15:
			var wd: int = maxi(2, int(roundf(float(dmg) * wall_mult * 0.55)))
			wp.take_hit(wd, _aim_dir, wp.global_position, false, true, true)
			if RunState.build != null:
				RunState.build.record_weapon_damage("sledgehammer", wd)
			hit_any = true
	return hit_any


func _trigger_sledge_quake(dmg: int, wall_mult: float) -> bool:
	var hit_any: bool = false
	var r: float = Tuning.WEAPON_SLEDGE_QUAKE_RADIUS
	FX.spawn_landing_ring(global_position, r)
	FX.spawn_p5_slam(global_position, r, true)
	FX.spawn_dust(global_position + Vector3(0.0, 0.25, 0.0), Vector3.UP, 28, Palette.RUBBLE_DUST, Vector3(1.6, 0.35, 1.6))
	FX.add_trauma(0.82)
	SFX.play("sledge_slam", 2.4)
	FX.spawn_popup(global_position + Vector3(0.0, 2.2, 0.0), "★ 拆迁地震波! ★", true, Palette.WEAPON_EVOLVED_GOLD)

	for p_v: Variant in get_tree().get_nodes_in_group(&"police").duplicate():
		if not is_instance_valid(p_v) or not (p_v is Police):
			continue
		var cop: Police = p_v as Police
		if cop.is_dead() or cop.is_in_caught_pile():
			continue
		var diff := Vector3(cop.global_position.x - global_position.x, 0.0, cop.global_position.z - global_position.z)
		if diff.length() <= r:
			var out_d: Vector3 = diff.normalized() if diff.length_squared() > 0.001 else _aim_dir
			cop.take_weapon_hit(out_d, global_position, maxi(3, dmg), 5.5, 18.0, 2.2, "sledgehammer", true, "", "震飞!", Palette.WEAPON_EVOLVED_GOLD, true)
			hit_any = true
	for mb_v: Variant in _boss_targets():
		if is_instance_valid(mb_v) and mb_v is Node3D and not bool(mb_v.call("is_defeated")):
			var mb3d: Node3D = mb_v as Node3D
			var diff_m := Vector3(mb3d.global_position.x - global_position.x, 0.0, mb3d.global_position.z - global_position.z)
			var mb_hit_q: bool = bool(mb3d.call("intersects_circle_xz", global_position, r)) if mb3d.has_method("intersects_circle_xz") else (diff_m.length() <= r + (float(mb3d.call("get_hit_radius")) if mb3d.has_method("get_hit_radius") else Tuning.MAODIE_HIT_RADIUS))
			if mb_hit_q:
				var out_m: Vector3 = diff_m.normalized() if diff_m.length_squared() > 0.001 else _aim_dir
				mb3d.call("take_damage", maxi(4, dmg), out_m, mb3d.global_position + Vector3(0.0, 1.2, 0.0), "拆迁地震波", true)
				hit_any = true

	for w_v: Variant in get_tree().get_nodes_in_group(&"wall_panels").duplicate():
		if not is_instance_valid(w_v) or not (w_v is WallPanelScript):
			continue
		var wp: WallPanelScript = w_v as WallPanelScript
		if wp.is_broken():
			continue
		var diff_w := Vector3(wp.global_position.x - global_position.x, 0.0, wp.global_position.z - global_position.z)
		if diff_w.length() <= r:
			var out_w: Vector3 = diff_w.normalized() if diff_w.length_squared() > 0.001 else _aim_dir
			var wd: int = maxi(4, int(roundf(float(dmg) * wall_mult * 0.8)))
			wp.take_hit(wd, out_w, wp.global_position, false, true, true)
			if RunState.build != null:
				RunState.build.record_weapon_damage("sledgehammer", wd)
			hit_any = true

	for b_v: Variant in get_tree().get_nodes_in_group(&"breakables").duplicate():
		if not is_instance_valid(b_v) or not (b_v is Breakable):
			continue
		var b: Breakable = b_v as Breakable
		if b.is_broken() or b.mat_type == BreakableMaterials.Type.CAMERA:
			continue
		var diff_b := Vector3(b.global_position.x - global_position.x, 0.0, b.global_position.z - global_position.z)
		if diff_b.length() <= r:
			var out_b: Vector3 = diff_b.normalized() if diff_b.length_squared() > 0.001 else _aim_dir
			b.take_hit(maxi(3, dmg), out_b, b.global_position, false, 2.2, true)
			if RunState.build != null:
				RunState.build.record_weapon_damage("sledgehammer", maxi(3, dmg))
			hit_any = true
	return hit_any


func _execute_auto_weapon(weapon_id: String, level: int, evolved: bool) -> void:
	var stats: Dictionary = WeaponDefs.get_level_stats(weapon_id, level, evolved)
	var cd: float = float(stats["cooldown"]) * (RunState.build.attack_cooldown_mult() if RunState.build != null else 1.0) / float(get_meta("nailong_attack_speed", 1.0))
	if _overclock_timer > 0.0:
		cd = maxf(0.05, cd / (1.0 + Tuning.DODGE_PHANTOM_T5_ASPD_BONUS))
	if is_instance_valid(_meme_runtime):
		cd = maxf(0.05, cd / _meme_runtime.get_attack_speed_mult())
	cd = maxf(0.05, cd * float(_weapon_mods.begin_attack(weapon_id)["cd"]) * _gadgets.cd_mult(weapon_id))

	_weapon_cooldowns[weapon_id] = cd
	_weapon_cd_max[weapon_id] = cd
	_flash_auto_weapon_icon(weapon_id)

	# 幻影 T4 居合追身：自动武器开火同样附加穿透残影斩
	if _iaido_slash_timer > 0.0:
		_iaido_slash_timer = 0.0
		_spawn_phantom_t4_slash(_aim_dir)

	_fire_auto_weapon_payload(weapon_id, level, evolved, 1.0, true)

	# 幻影 T5 超频态：每次自动武器攻击带 1 个残影同步复读 50% 伤害
	if _overclock_timer > 0.0 and not _in_overclock_echo:
		_in_overclock_echo = true
		if _char_sprite != null:
			var e_tex: ImageTexture = _char_sprite.capture_ghost_texture()
			if e_tex != null:
				FX.spawn_dash_ghost(_char_sprite.get_sprite_world_position() - _aim_dir * 0.35, e_tex, _char_sprite.get_sprite_pixel_size(), Palette.PERFECT_DODGE_CYAN_GOLD, 0.65, 0.22, 1.7)
		_fire_auto_weapon_payload(weapon_id, level, evolved, Tuning.DODGE_PHANTOM_T5_ECHO_RATIO, false)
		if RunState.build != null:
			RunState.build.notify_dodge_node_triggered("phantom_t5", global_position)
		_in_overclock_echo = false


func _fire_auto_weapon_payload(weapon_id: String, level: int, evolved: bool, dmg_scale: float, allow_counter_consume: bool) -> void:
	var stats: Dictionary = WeaponDefs.get_level_stats(weapon_id, level, evolved)
	var rng: float = float(stats["range"])
	var wall_mult: float = float(stats["wall_mult"])
	var kb_mult: float = float(stats["kb_mult"])
	var base_dmg: int = RunState.build.compute_attack_damage(int(stats["damage"])) if RunState.build != null else int(stats["damage"])
	var dmg: int = maxi(1, int(roundf(float(base_dmg) * maxf(dmg_scale, 0.1))))

	var muzzle_pos: Vector3 = global_position + Vector3(0.0, 1.05, 0.0) + _aim_dir * 0.55
	var base_ang: float = atan2(_aim_dir.z, _aim_dir.x)
	if weapon_id == "nailgun" or weapon_id == "shotgun" or weapon_id == "rocket" or weapon_id == "flamethrower":
		var icon_muzzle_pos: Vector3 = _get_auto_weapon_muzzle_pos(weapon_id, muzzle_pos)
		FX.spawn_p5_muzzle(icon_muzzle_pos, _aim_dir, evolved)

	# 平衡 1：自动武器也可触发完美闪避后的反击必暴击 ×1.75 且回 3 HP
	if allow_counter_consume and _counter_buff_timer > 0.0:
		_counter_buff_timer = 0.0
		dmg = maxi(1, int(roundf(float(dmg) * Tuning.PERFECT_DODGE_COUNTER_CRIT_MULT)))
		var healed_a: int = heal(Tuning.PERFECT_DODGE_HEAL)
		var counter_lbl_a: String = "反击暴击! +%dHP" % healed_a if healed_a > 0 else "反击暴击!"
		FX.spawn_popup(global_position + Vector3(0.0, 2.05, 0.0), counter_lbl_a, true, Palette.PERFECT_DODGE_CYAN_GOLD)
		FX.spawn_sparks(muzzle_pos, _aim_dir, 14, Palette.PERFECT_DODGE_CYAN_GOLD)
	elif allow_counter_consume:
		var auto_crit_c: float = _meme_runtime.get_crit_chance_bonus() if is_instance_valid(_meme_runtime) else (RunState.build.get_crit_chance_bonus() if RunState.build != null else 0.0)
		if auto_crit_c > 0.0 and randf() < auto_crit_c:
			var auto_c_mult: float = RunState.build.get_crit_damage_mult() if RunState.build != null else Tuning.MEME_CRIT_MULT
			dmg = maxi(1, int(roundf(float(dmg) * auto_c_mult)))
			FX.spawn_popup(muzzle_pos + Vector3(0.0, 0.85, 0.0), "暴击! %d" % dmg, true, Color(1.0, 0.90, 0.18))
			if is_instance_valid(_meme_runtime):
				_meme_runtime.on_crit_triggered(muzzle_pos)

	match weapon_id:
		"robot", "banana", "speaker", "swatter", "trash_ball", "laser_pen", "vacuum", "plunger":
			_gadgets.fire(weapon_id, level, evolved, dmg, rng, kb_mult)

		"nailgun":
			SFX.play("nailgun_pop", -4.5)
			var count: int = 2 if level >= 3 else 1
			var pierce_n: int = 1 if level >= 5 else 0
			for i: int in range(count):
				var side_off: float = (float(i) - 0.5) * 0.24 if count == 2 else 0.0
				var right_v := Vector3(-_aim_dir.z, 0.0, _aim_dir.x)
				var ang: float = base_ang + randf_range(-0.04, 0.04)
				_spawn_weapon_projectile({
					"kind": WeaponProjectile.KIND_NAIL,
					"weapon_id": "nailgun",
					"level": level,
					"evolved": evolved,
					"owner": self,
					"start_pos": muzzle_pos + right_v * side_off,
					"dir": Vector3(cos(ang), 0.0, sin(ang)),
					"speed": Tuning.WEAPON_NAIL_SPEED,
					"damage": dmg,
					"wall_mult": wall_mult,
					"kb_mult": kb_mult,
					"max_range": rng,
					"pierce": pierce_n,
				})

		"shotgun":
			_shotgun_shot_count += 1
			SFX.play("shotgun_blast", -1.5)
			FX.add_trauma(0.24)
			FX.spawn_sparks(muzzle_pos, _aim_dir, 10, Palette.WEAPON_EVOLVED_GOLD if evolved else Palette.EXPLOSION_CORE)
			var is_evo_boom: bool = evolved and (_shotgun_shot_count % 5 == 0)
			if is_evo_boom:
				_spawn_weapon_projectile({
					"kind": WeaponProjectile.KIND_PELLET,
					"weapon_id": "shotgun",
					"level": level,
					"evolved": true,
					"owner": self,
					"start_pos": muzzle_pos,
					"dir": _aim_dir,
					"speed": Tuning.WEAPON_SHOTGUN_SPEED * 0.92,
					"damage": dmg * 3,
					"wall_mult": 2.2,
					"kb_mult": kb_mult,
					"max_range": rng * 1.15,
					"break_shield": true,
					"is_explosive_slug": true,
					"blast_radius": Tuning.WEAPON_SHOTGUN_EVO_EXPLODE_RADIUS,
				})
				FX.spawn_popup(global_position + Vector3(0.0, 2.0, 0.0), "一发入魂!", false, Palette.WEAPON_EVOLVED_GOLD)
			else:
				var p_cnt: int = Tuning.WEAPON_SHOTGUN_LV3_PELLETS if level >= 3 else Tuning.WEAPON_SHOTGUN_PELLETS
				var half_sp: float = deg_to_rad(float(stats["arc_deg"]) * 0.5)
				for i: int in range(p_cnt):
					var t: float = float(i) / float(maxi(p_cnt - 1, 1))
					var ang: float = base_ang + lerpf(-half_sp, half_sp, t) + randf_range(-0.04, 0.04)
					_spawn_weapon_projectile({
						"kind": WeaponProjectile.KIND_PELLET,
						"weapon_id": "shotgun",
						"level": level,
						"evolved": evolved,
						"owner": self,
						"start_pos": muzzle_pos,
						"dir": Vector3(cos(ang), 0.0, sin(ang)),
						"speed": Tuning.WEAPON_SHOTGUN_SPEED * randf_range(0.92, 1.08),
						"damage": dmg,
						"wall_mult": wall_mult,
						"kb_mult": kb_mult,
						"max_range": rng,
						"break_shield": level >= 5,
					})

		"rocket":
			SFX.play("rocket_launch", -1.0)
			FX.add_trauma(0.28)
			FX.spawn_smoke(muzzle_pos - _aim_dir * 0.35, 3)
			var blast_r: float = Tuning.WEAPON_ROCKET_BLAST_RADIUS * (1.25 if level >= 3 else 1.0)
			_rocket_shots += 1
			var fan: Array[float] = [0.0]
			if WeaponMods.has("rocket", "salvo") and _rocket_shots % 3 == 0:
				fan = [0.0, -0.3, 0.3]
				FX.spawn_popup(global_position + Vector3(0.0, 2.1, 0.0), "三连发！", false, Palette.EXPLOSION_FIRE)
			for off: float in fan:
				_spawn_weapon_projectile({
					"kind": WeaponProjectile.KIND_ROCKET,
					"weapon_id": "rocket",
					"level": level,
					"evolved": evolved,
					"owner": self,
					"start_pos": muzzle_pos,
					"dir": _aim_dir.rotated(Vector3.UP, off),
					"speed": Tuning.WEAPON_ROCKET_SPEED * (1.18 if level >= 3 else 1.0),
					"damage": dmg,
					"wall_mult": wall_mult,
					"kb_mult": kb_mult,
					"max_range": rng,
					"blast_radius": blast_r,
					"is_heavy_wall": true,
					"break_shield": true,
				})

		"flamethrower":
			_fire_flamethrower_cone(level, evolved, dmg, rng, float(stats["arc_deg"]))
			if WeaponMods.has("flamethrower", "backfire"):
				# 身后那道借用同一套判定，转身喷一次再转回来
				var face: Vector3 = _aim_dir
				_aim_dir = -face
				_fire_flamethrower_cone(level, evolved, dmg, rng, float(stats["arc_deg"]))
				_aim_dir = face

		"chair":
			SFX.play("chair_throw", -2.0)
			var c_cnt: int = 2 if level >= 5 else 1
			for ci: int in range(c_cnt):
				var off_ang: float = (0.20 if ci == 0 else -0.20) if c_cnt == 2 else 0.0
				var ang: float = base_ang + off_ang
				_spawn_weapon_projectile({
					"kind": WeaponProjectile.KIND_CHAIR,
					"weapon_id": "chair",
					"level": level,
					"evolved": evolved,
					"owner": self,
					"start_pos": muzzle_pos,
					"dir": Vector3(cos(ang), 0.0, sin(ang)),
					"speed": Tuning.WEAPON_CHAIR_SPEED,
					"damage": dmg,
					"wall_mult": wall_mult,
					"kb_mult": kb_mult,
					"max_range": rng,
				})

	weapon_attacked.emit(weapon_id, evolved)


func _fire_flamethrower_cone(level: int, evolved: bool, dmg: int, rng: float, cone_deg: float) -> void:
	SFX.play("flame_whoosh", -6.0)
	var half_rad: float = deg_to_rad(cone_deg * 0.5)
	var burn_dmg: int = 2 if (level >= 3 or evolved) else 1
	var burn_dur: float = Tuning.WEAPON_FLAME_BURN_DURATION * (1.35 if level >= 5 else 1.0)
	var spread_r: float = Tuning.WEAPON_FLAME_SPREAD_RADIUS * (1.35 if evolved else 1.0)

	# 喷出锥形火焰粒子
	for fi: int in range(3):
		var frac: float = 0.30 + float(fi) * 0.30
		var rand_ang: float = randf_range(-half_rad * 0.7, half_rad * 0.7)
		var fdir := _aim_dir.rotated(Vector3.UP, rand_ang)
		var fpos: Vector3 = global_position + Vector3(0.0, 0.92, 0.0) + fdir * (rng * frac)
		FX.spawn_fire_puff(fpos, 0.95 if evolved else 0.75)

	# 点燃前方锥形内警察
	for p_v: Variant in get_tree().get_nodes_in_group(&"police").duplicate():
		if not is_instance_valid(p_v) or not (p_v is Police):
			continue
		var cop: Police = p_v as Police
		if cop.is_dead() or cop.is_in_caught_pile():
			continue
		var to_c := Vector3(cop.global_position.x - global_position.x, 0.0, cop.global_position.z - global_position.z)
		var d_c: float = to_c.length()
		if d_c > rng:
			continue
		var ang_c: float = _aim_dir.angle_to(to_c.normalized()) if d_c > 0.05 else 0.0
		if ang_c <= half_rad or d_c <= 1.0:
			cop.take_weapon_hit(_aim_dir, global_position, dmg, 0.35, 3.0, 0.0, "flamethrower", true, "", "", Color.TRANSPARENT, true)
			if is_instance_valid(_meme_runtime):
				_meme_runtime.on_enemy_hit(cop, cop.global_position)
			if is_instance_valid(cop) and not cop.is_dead():
				cop.apply_burn(burn_dmg, burn_dur, evolved, level >= 5, "flamethrower")

	for mb_v: Variant in _boss_targets():
		if not is_instance_valid(mb_v) or not (mb_v is Node3D):
			continue
		var mb3d: Node3D = mb_v as Node3D
		if mb3d.has_method("is_defeated") and bool(mb3d.call("is_defeated")):
			continue
		var hit_fl: bool = false
		if mb3d.has_method("intersects_melee_arc"):
			hit_fl = bool(mb3d.call("intersects_melee_arc", global_position, _aim_dir, rng, half_rad, false))
		else:
			var to_mb := Vector3(mb3d.global_position.x - global_position.x, 0.0, mb3d.global_position.z - global_position.z)
			var d_mb: float = maxf(0.0, to_mb.length() - (float(mb3d.call("get_hit_radius")) if mb3d.has_method("get_hit_radius") else Tuning.MAODIE_HIT_RADIUS))
			if d_mb <= rng:
				var ang_mb: float = _aim_dir.angle_to(to_mb.normalized()) if to_mb.length_squared() > 0.001 else 0.0
				hit_fl = ang_mb <= half_rad or d_mb <= 1.2
		if hit_fl:
			mb3d.call("take_damage", dmg, _aim_dir, mb3d.global_position + Vector3(0.0, 1.2, 0.0), "", false)
			if RunState.build != null:
				RunState.build.record_weapon_damage("flamethrower", dmg)
			_weapon_mods.on_boss_hit(mb3d, "flamethrower", dmg, _aim_dir)

	# 点燃前方锥形内家具（着火后持续烧血并传火相邻家具）
	for b_v: Variant in get_tree().get_nodes_in_group(&"breakables").duplicate():
		if not is_instance_valid(b_v) or not (b_v is Breakable):
			continue
		var b: Breakable = b_v as Breakable
		if b.is_broken() or b.mat_type == BreakableMaterials.Type.CAMERA:
			continue
		var closest: Vector3 = b.get_closest_point_to(global_position + Vector3(0.0, 0.8, 0.0))
		var to_b := Vector3(closest.x - global_position.x, 0.0, closest.z - global_position.z)
		var d_b: float = to_b.length()
		if d_b > rng:
			continue
		var ang_b: float = _aim_dir.angle_to(to_b.normalized()) if d_b > 0.05 else 0.0
		if ang_b <= half_rad or d_b <= 1.0:
			b.ignite_fire(burn_dur, burn_dmg, spread_r, evolved)
			b.take_hit(dmg, _aim_dir, closest, true, 0.08, true)
			if RunState.build != null:
				RunState.build.record_weapon_damage("flamethrower", dmg)

	# 5 级凝固汽油：烈焰同时烧伤前方墙板
	if level >= 5:
		for w_v: Variant in get_tree().get_nodes_in_group(&"wall_panels").duplicate():
			if not is_instance_valid(w_v) or not (w_v is WallPanelScript):
				continue
			var wp: WallPanelScript = w_v as WallPanelScript
			if wp.is_broken():
				continue
			var closest_w: Vector3 = wp.get_closest_point_to(global_position + Vector3(0.0, 0.8, 0.0))
			var to_w := Vector3(closest_w.x - global_position.x, 0.0, closest_w.z - global_position.z)
			var d_w: float = to_w.length()
			if d_w > rng:
				continue
			var ang_w: float = _aim_dir.angle_to(to_w.normalized()) if d_w > 0.05 else 0.0
			if ang_w <= half_rad:
				var fw_dmg: int = 1 + (RunState.build.get_wall_damage_bonus() if RunState.build != null else 0)
				wp.take_hit(fw_dmg, _aim_dir, closest_w, false, true, false)
				if RunState.build != null:
					RunState.build.record_weapon_damage("flamethrower", fw_dmg)


func _spawn_weapon_projectile(cfg: Dictionary) -> WeaponProjectile:
	var vfx_layer: Node3D = FX.get_vfx_layer()
	var parent_3d: Node3D = vfx_layer if is_instance_valid(vfx_layer) else (get_parent() as Node3D)
	if not is_instance_valid(parent_3d):
		return null
	var proj: WeaponProjectile = WeaponProjectileScript.new() as WeaponProjectile
	proj.name = "WpnProj_%s_%d" % [String(cfg.get("weapon_id", "wpn")), Time.get_ticks_msec()]
	parent_3d.add_child(proj)
	proj.setup_projectile(cfg)
	return proj


func _perform_swing() -> void:
	_execute_melee_weapon("bat", 1, false)


func use_sage_box() -> void:
	if RunState.build == null or not RunState.build.sage_box_available:
		return
	RunState.build.sage_box_available = false
	if randf() < 0.5:
		heal(max_hp)
		FX.spawn_popup(global_position + Vector3.UP * 2.2, "薛定谔之箱 · 回满生命", true, Palette.MEDKIT_CROSS)
	else:
		ExplosionSystem.detonate(get_tree(), global_position, Tuning.TEXTBOOK_GIFT_BOX_RADIUS, false, self, false, false)
		FX.spawn_popup(global_position + Vector3.UP * 2.2, "薛定谔之箱 · 原地爆炸", true, Palette.EXPLOSION_FIRE)


func detonate_sage_gauss(hit_pos: Vector3) -> void:
	FX.spawn_landing_ring(hit_pos, 4.2)
	FX.spawn_sparks(hit_pos + Vector3(0.0, 0.8, 0.0), Vector3.UP, 24, Palette.WEAPON_EVOLVED_GOLD)
	SFX.play("explosion_bomb", -2.0)
	for p_v: Variant in get_tree().get_nodes_in_group(&"police").duplicate():
		if is_instance_valid(p_v) and p_v is Police and not (p_v as Police).is_dead():
			var cop: Police = p_v as Police
			var diff := Vector3(cop.global_position.x - hit_pos.x, 0.0, cop.global_position.z - hit_pos.z)
			if diff.length() <= 4.6:
				var d_dir: Vector3 = diff.normalized() if diff.length_squared() > 0.001 else Vector3.RIGHT
				cop.take_weapon_hit(d_dir, hit_pos, 18, 5.0, 16.0, 1.4, "sage_gauss", true, "explosion_bomb", "", Color.TRANSPARENT, false)
	for b_v: Variant in _boss_targets():
		if is_instance_valid(b_v) and b_v is Node3D and b_v.has_method("take_damage"):
			if (b_v as Node3D).global_position.distance_to(hit_pos) <= 5.5:
				b_v.call("take_damage", 24, Vector3.FORWARD, hit_pos, "高斯5050", true)
