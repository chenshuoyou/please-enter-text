class_name Police
extends CharacterBody3D

# 警察实体（保安 / 巡警 / 警犬 / 持枪特警 / 防暴队）：
# CharacterBody3D + NavigationAgent3D（带避让）+ 2D 纸片人外观 + 头顶状态图标
# 完整状态机：巡逻/搜索 -> 追击 -> 攻击前摇 / 特警红线瞄准与换弹 / 防暴队持盾推进 / 眩晕击退 / 警犬吃食物 / 被捕叠罗汉

signal swat_aim_started(police: Police)
signal riot_shield_blocked(police: Police, attacker_pos: Vector3)
signal riot_shield_countered(police: Police, attacker_pos: Vector3, damage: int)
signal patrol_net_aim_started(police: Police)
signal patrol_net_fired(police: Police, projectile: Node3D)
signal swat_molotov_thrown(police: Police, target_pos: Vector3)
signal dog_pounce_telegraphed(police: Police, landing_pos: Vector3)
signal dog_pounce_hit(police: Police)
signal dog_transformed_muscle(police: Police)
signal windup_started(police: Police)
signal super_armor_entered(police: Police, tier: int)
signal hp_lost(amount: int)
signal killed(police: Police, tier: int, world_pos: Vector3)

enum State {
	PATROL = 0,
	SEARCH = 1,
	CHASE = 2,
	WINDUP = 3,
	ATTACK_RECOVER = 4,
	STUNNED = 5,
	EAT_FOOD = 6,
	CAUGHT_PILE = 7,
	SWAT_AIM = 8,
	SWAT_RELOAD = 9,
	DYING = 10,
	PATROL_NET_AIM = 11,
	SWAT_MOLOTOV_WINDUP = 12,
	DOG_POUNCE_WINDUP = 13,
	DOG_POUNCE_LEAP = 14,
	DOG_TRANSFORM = 15,
	DOWNED = 16,
}

const PoliceSpriteScript = preload("res://police/police_sprite.gd")
const VisionConeScript = preload("res://world/vision_cone.gd")
const ProjectileScript = preload("res://police/projectile.gd")
const MolotovHazardScript = preload("res://police/molotov_hazard.gd")
const TroopBehaviorsScript = preload("res://police/units/troop_behaviors.gd")

var tier: int = PoliceTiers.Tier.GUARD
var spec: Dictionary = {}
var state: int = State.SEARCH
var max_hp: int = 4
var hp: int = 4
var _tier_key: String = "guard"
var _kill_cash: int = 45
var _damage_mult: float = 1.0
var _death_elapsed: float = 0.0
var _death_tilt_sign: float = 1.0

var _player: Node3D = null
var _patrol_points: Array[Vector3] = []
var _search_target: Vector3 = Vector3.ZERO
var _patrol_target: Vector3 = Vector3.ZERO
var _patrol_wait_timer: float = 0.0
var _search_pause_timer: float = 0.0

var _base_speed: float = 2.6
var _radius: float = 0.36
var _height: float = 1.7
var _attack_damage: int = 6
var _attack_cooldown_max: float = 1.1
var _attack_windup_max: float = 0.16
var _attack_range: float = 1.1
var _sight_range: float = 7.5
var _sight_half_rad: float = deg_to_rad(30.0)
var _sight_progress_rate: float = 8.0
var _paralyze_duration: float = 0.0
var _slow_duration: float = 0.0
var _slow_mult: float = 1.0
var _has_flashlight: bool = false
var _has_taser: bool = false
var _has_gun: bool = false
var _has_shield: bool = false
var _is_dog: bool = false
var formation_offset: float = 0.0

# M4-2 重建建筑守卫字段（不占通缉上限、只守卫本栋楼范围、离开即回防）
var is_building_guard: bool = false
var guard_building_id: String = ""
var guard_home_center: Vector3 = Vector3.ZERO
var guard_home_pos: Vector3 = Vector3.ZERO
var guard_leash_radius: float = 14.0

var _swat_ammo: int = 3
var _swat_aim_timer: float = 0.0
var _swat_shot_cd: float = 0.0
var _swat_reload_timer: float = 0.0
var _shield_block_recoil: float = 0.0

var _facing_dir: Vector3 = Vector3(0.0, 0.0, 1.0)
var _attack_cooldown: float = 0.0
var _windup_timer: float = 0.0
var _recover_timer: float = 0.0
var _stun_timer: float = 0.0
var _lost_sight_timer: float = 0.0
var _sight_check_timer: float = 0.0
var _cone_rebuild_timer: float = 0.0
var _nav_refresh_timer: float = 0.0
var _last_nav_dest: Vector3 = Vector3(1e9, 0.0, 1e9)
var _furn_hit_cooldown: float = 0.0
var _bark_timer: float = 0.0
var _flank_sign: float = 1.0

var _knockback_vel: Vector3 = Vector3.ZERO
var _knockback_decel: float = 24.0
var _nudge_vel: Vector3 = Vector3.ZERO
var _nudge_decel: float = 24.0
var _spin_fly_timer: float = 0.0
var _spin_fly_angle: float = 0.0
var _spin_fly_speed: float = 0.0

# 平衡 1：硬直递减与霸体状态（6s 窗口内第 1 次 100%、第 2 次 50%、第 3 次触发 2.5s 霸体）
var _alive_time: float = 0.0
var _stun_timestamps: Array[float] = []
var _super_armor_timer: float = 0.0

# 平衡 2：铁肩 T2 保龄球大师连锁击退状态
var _bowling_timer: float = 0.0
var _bowling_hit_ids: Dictionary = {}
var _bowling_source_player: Node3D = null

# M4-3 武器异常状态：流血、燃烧（含烤全街双倍钱）、钉墙定身
var _bleed_timer: float = 0.0
var _bleed_tick_timer: float = 0.0
var _bleed_dmg: int = 1
var _bleed_weapon_id: String = "bat"

var _burn_timer: float = 0.0
var _burn_tick_timer: float = 0.0
var _burn_dmg: int = 1
var _burn_double_cash: bool = false
var _burn_spread_on_death: bool = false
var _burn_weapon_id: String = "flamethrower"

var _pin_timer: float = 0.0

# Joker 梗卡异常状态（减速、开盒破防易伤、67 餐厅盒饭定身、自定义头顶字）
var _meme_slow_timer: float = 0.0
var _meme_slow_mult: float = 1.0
var _meme_label_timer: float = 0.0
var _meme_label_text: String = ""
var _meme_label_color: Color = Color.WHITE
var _dox_name: String = ""
var _dox_stun_left: float = 0.0
var _dox_vuln_left: float = 0.0
var _bento_lock_timer: float = 0.0

var _safe_nav_velocity: Vector3 = Vector3.ZERO
var _has_safe_nav_velocity: bool = false

# 卡顿/推不动家具时的绕路侧移
var _last_pos_check: Vector3 = Vector3.ZERO
var _stuck_timer: float = 0.0
var _strafe_timer: float = 0.0
var _strafe_sign: float = 1.0

# 警犬吃食物/掉落与变身肌肉狗、预判扑咬；巡警电击网；特警燃烧瓶（平衡 3）
var _food_target: Node3D = null
var _food_scan_timer: float = 0.0
var _eat_timer: float = 0.0
var _dog_eaten_count: int = 0
var _is_muscle_dog: bool = false
var _dog_transform_timer: float = 0.0

var _abilities_force_unlocked: bool = false
var _net_cd: float = 2.6
var _net_aim_timer: float = 0.0
var _net_aim_dir: Vector3 = Vector3(0.0, 0.0, 1.0)

var _molotov_cd: float = 4.2
var _molotov_windup_timer: float = 0.0
var _molotov_target_pos: Vector3 = Vector3.ZERO

var _dog_pounce_cd: float = 0.0
var _dog_pounce_windup_timer: float = 0.0
var _dog_pounce_leap_timer: float = 0.0
var _dog_pounce_target: Vector3 = Vector3.ZERO
var _dog_pounce_hit_done: bool = false

var _telegraph_line: MeshInstance3D = null
var _telegraph_line_mat: StandardMaterial3D = null

# 被捕演出叠罗汉（使用真实时间推进，不受慢镜头卡死）
var _pile_start_pos: Vector3 = Vector3.ZERO
var _pile_end_pos: Vector3 = Vector3.ZERO
var _pile_arc_height: float = 1.5
var _pile_tilt_rad: float = 0.0
var _pile_elapsed_real: float = 0.0
var _pile_duration_real: float = 0.48
var _last_real_usec: int = 0

var _char_sprite: PoliceSprite = null
var _just_spotted_timer: float = 0.0
var _textbook_check_timer: float = 0.0
var _textbook_boss_present: bool = false
var _nav_agent: NavigationAgent3D = null
var _flashlight_cone: VisionCone3D = null
var _baton_pivot: Node3D = null
var _baton_tip_mat: StandardMaterial3D = null
var _gun_pivot: Node3D = null
var _gun_muzzle: Node3D = null
var _laser_mesh: MeshInstance3D = null
var _laser_mat: StandardMaterial3D = null
var _shield_pivot: Node3D = null
var _status_root: Node3D = null
var _status_label: Label3D = null
var _stun_stars_root: Node3D = null
var _hp_bar_root: Node3D = null
var _hp_bar_ms: int = 0
var _hp_bar_sprite: Sprite3D = null
var _hp_bar_img: Image = null
var _hp_bar_tex: ImageTexture = null
var _built: bool = false

# 警察兵种第一/二批扩展状态（专属行为组件 + 30% 倒地 6 秒等待医疗兵救援/补刀 + 训犬员吹哨/乱跑）
var troop_behavior: TroopBehaviors = null
var _downed_timer: float = 0.0
var _downed_tilt_sign: float = 1.0
var _carried_by_medic: bool = false
var force_downed_roll: float = -1.0 # <0 正常随机；0.0 必倒地；1.0 必直接死亡（供单测与演示控制）
var _dog_whistle_timer: float = 0.0
var _dog_confused_timer: float = 0.0
var _dog_confused_dir: Vector3 = Vector3.RIGHT
var _dog_confused_turn_cd: float = 0.0


func setup(
	p_tier: int,
	p_player: Node3D,
	p_patrol_points: Array[Vector3],
	p_hp_mult: float = 1.0,
	p_damage_mult: float = 1.0
) -> void:
	tier = p_tier
	spec = PoliceTiers.get_spec(tier)
	_player = p_player
	_patrol_points = p_patrol_points.duplicate()

	_tier_key = String(spec.get("key", "guard"))
	_kill_cash = int(spec.get("kill_cash", 45))
	max_hp = maxi(1, int(roundf(float(spec.get("max_hp", 4)) * maxf(p_hp_mult, 0.5))))
	hp = max_hp
	_damage_mult = maxf(p_damage_mult, 0.5)

	_base_speed = float(spec["speed"])
	_radius = float(spec["radius"])
	_height = float(spec["height"])
	_attack_damage = int(spec["damage"])
	_attack_cooldown_max = float(spec["attack_cooldown"])
	_attack_windup_max = float(spec["attack_windup"])
	_attack_range = float(spec["attack_range"])
	_sight_range = float(spec["sight_range"])
	_sight_half_rad = deg_to_rad(float(spec["sight_half_deg"]))
	_sight_progress_rate = float(spec["sight_progress_rate"])
	_paralyze_duration = float(spec["paralyze_duration"])
	_slow_duration = float(spec["slow_duration"])
	_slow_mult = float(spec["slow_mult"])
	_has_flashlight = bool(spec.get("has_flashlight", false))
	_has_taser = bool(spec.get("has_taser", false))
	_has_gun = bool(spec.get("has_gun", false))
	_has_shield = bool(spec.get("has_shield", false))
	_is_dog = bool(spec.get("is_dog", false))
	_swat_ammo = Tuning.SWAT_MAG_SIZE
	_swat_shot_cd = 0.35
	_net_cd = randf_range(1.6, 3.2)
	_molotov_cd = randf_range(3.2, 5.5)
	_dog_pounce_cd = 0.8
	_food_scan_timer = randf_range(0.05, Tuning.DOG_DROP_SCAN_INTERVAL)
	_nav_refresh_timer = randf_range(0.05, 0.35)

	_flank_sign = -1.0 if randf() < 0.5 else 1.0
	_strafe_sign = -_flank_sign
	_knockback_decel = (Tuning.POLICE_KNOCKBACK_SPEED * Tuning.POLICE_KNOCKBACK_SPEED) / maxf(2.0 * Tuning.POLICE_KNOCKBACK_DIST, 0.2)

	if is_inside_tree() and not _built:
		_build_components()


var elite_trait := ""


static func elite_chance(lv: int) -> float:
	if lv < Tuning.ELITE_LV:
		return 0.0
	return minf(Tuning.ELITE_CAP, Tuning.ELITE_BASE + (lv - Tuning.ELITE_LV) * Tuning.ELITE_STEP)


func roll_elite(lv: int) -> void:
	if lv < Tuning.ELITE_LV or randf() >= elite_chance(lv):
		return
	elite_trait = Tuning.ELITE_TRAITS.pick_random()
	max_hp *= Tuning.ELITE_HP
	hp = max_hp
	_damage_mult *= Tuning.ELITE_DAMAGE
	_radius *= Tuning.ELITE_SIZE
	_height *= Tuning.ELITE_SIZE


func _mark_elite() -> void:
	_char_sprite.scale *= Tuning.ELITE_SIZE
	var ring := TorusMesh.new()
	ring.inner_radius = _radius
	ring.outer_radius = _radius + Tuning.ELITE_RING_WIDTH
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Palette.COIN
	ring.material = mat
	var halo := MeshInstance3D.new()
	halo.mesh = ring
	halo.position.y = Tuning.ELITE_RING_Y
	add_child(halo)
	var tag := Label3D.new()
	tag.text = "精英·" + elite_trait
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = Tuning.ELITE_LABEL_SIZE
	tag.modulate = Palette.COIN
	tag.position.y = _height + Tuning.ELITE_LABEL_Y
	add_child(tag)


func _ready() -> void:
	add_to_group(&"police")
	hp_lost.connect(Investigation.record_police_damage)
	_last_real_usec = Time.get_ticks_usec()
	if spec.is_empty():
		spec = PoliceTiers.get_spec(tier)
	# 第 6 层（32），与世界（1）、玩家（2）、家具（4）、其他警察（32）碰撞
	collision_layer = 32
	collision_mask = 1 | 2 | 4 | 32

	if not _built:
		_build_components()

	if not elite_trait.is_empty():
		_mark_elite()
	_last_pos_check = global_position
	if is_building_guard:
		_search_target = guard_home_pos
		_patrol_target = guard_home_pos
		state = State.PATROL
	else:
		var init_target: Vector3 = Investigation.get_search_target(Vector3(-7.0, 0.0, 5.0))
		_search_target = init_target
		state = State.CHASE if Investigation.is_player_globally_tracked() else State.SEARCH

	if not RunState.noise_made.is_connected(_on_noise_made):
		RunState.noise_made.connect(_on_noise_made)
	if not Investigation.location_locked_changed.is_connected(_on_location_locked_changed):
		Investigation.location_locked_changed.connect(_on_location_locked_changed)
	if _is_dog and is_instance_valid(_player) and _player.has_signal(&"dash_started"):
		if not _player.is_connected(&"dash_started", _on_player_dash_started):
			_player.connect(&"dash_started", _on_player_dash_started)


func _exit_tree() -> void:
	if RunState.noise_made.is_connected(_on_noise_made):
		RunState.noise_made.disconnect(_on_noise_made)
	if Investigation.location_locked_changed.is_connected(_on_location_locked_changed):
		Investigation.location_locked_changed.disconnect(_on_location_locked_changed)
	if is_instance_valid(_player) and _player.has_signal(&"dash_started"):
		if _player.is_connected(&"dash_started", _on_player_dash_started):
			_player.disconnect(&"dash_started", _on_player_dash_started)


func _build_components() -> void:
	_built = true

	# 1. 胶囊体碰撞
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = _radius
	cap.height = _height
	col.shape = cap
	col.position = Vector3(0.0, _height * 0.5, 0.0)
	add_child(col)

	# 2. 三层贴图显示层（身体 + emoji 表情 + 帽子，无 SubViewport 每帧重绘）
	_char_sprite = PoliceSpriteScript.new()
	_char_sprite.name = "CharacterSprite"
	_char_sprite.configure_appearance(spec["appearance"] as Dictionary)
	_char_sprite.set_tier_art(_tier_art_from_tier(tier))
	add_child(_char_sprite)
	_char_sprite.set_redraw_interval(Tuning.POLICE_SPRITE_REDRAW_INTERVAL)
	if _is_dog:
		_char_sprite.set_facing(CharacterSprite.Facing.LEFT)

	# 3. NavigationAgent3D（开启避让并与格子尺寸保持一致）
	_nav_agent = NavigationAgent3D.new()
	_nav_agent.name = "NavAgent"
	_nav_agent.path_desired_distance = 0.45
	_nav_agent.target_desired_distance = 0.65
	_nav_agent.path_max_distance = 2.0
	_nav_agent.radius = _radius
	_nav_agent.height = _height
	_nav_agent.max_speed = _base_speed
	_nav_agent.avoidance_enabled = true
	_nav_agent.neighbor_distance = 2.4
	_nav_agent.max_neighbors = 6
	_nav_agent.time_horizon_agents = 0.6
	_nav_agent.avoidance_layers = 1
	_nav_agent.avoidance_mask = 1
	_nav_agent.velocity_computed.connect(_on_nav_velocity_computed)
	add_child(_nav_agent)

	# 4. 保安手电筒地面光锥
	if _has_flashlight:
		_flashlight_cone = VisionConeScript.new()
		_flashlight_cone.name = "FlashlightCone"
		_flashlight_cone.position = Vector3(0.0, 0.036, 0.0)
		add_child(_flashlight_cone)
		_flashlight_cone.setup(
			_sight_range,
			float(spec["sight_half_deg"]),
			Palette.FLASHLIGHT_CONE,
			Palette.CAMERA_CONE_ALERT,
			0.25,
			0.75,
			14,
			1.0
		)
		_flashlight_cone.visible = not StageRun.active # 画中世界里大家都在明打明，光锥只会让画面乱

	# 5. 巡警电棍 / 特警步枪+瞄准激光 / 防暴队防暴盾 / 地面预警线（电击网 & 警犬扑咬）
	if _has_taser:
		_build_taser_baton()
	if _has_gun:
		_build_swat_rifle()
	if _has_shield:
		_build_riot_shield()
	if tier == PoliceTiers.Tier.PATROL or _is_dog:
		_build_telegraph_line()
	# 贴图版警察的身体帧里已画了盾/枪/警棍：隐藏旧 3D 道具模型，只保留枢轴给逻辑用（枪口、格挡朝向等）
	for pv in [_baton_pivot, _gun_pivot, _shield_pivot]:
		_hide_prop_meshes(pv)

	# 6. 头顶状态图标（？ / ！ / 换弹 / 眩晕旋转星星）与受伤后才显示的小血条
	_build_status_indicator()
	_build_hp_bar()


func _hide_prop_meshes(root: Node) -> void:
	if root == null:
		return
	for c in root.get_children():
		if c is MeshInstance3D and not (c as MeshInstance3D).top_level:
			(c as MeshInstance3D).visible = false
		_hide_prop_meshes(c)


func _build_swat_rifle() -> void:
	_gun_pivot = Node3D.new()
	_gun_pivot.name = "SwatGunPivot"
	_gun_pivot.position = Vector3(0.0, 1.05, 0.0)
	add_child(_gun_pivot)

	var gun_mat := StandardMaterial3D.new()
	gun_mat.albedo_color = Palette.TV_BODY
	gun_mat.metallic = 0.55
	gun_mat.roughness = 0.35
	ProcTextures.apply_outline(gun_mat, true)

	var body := MeshInstance3D.new()
	var b_box := BoxMesh.new()
	b_box.size = Vector3(0.10, 0.14, 0.68)
	body.mesh = b_box
	body.position = Vector3(0.24, 0.0, 0.38)
	body.material_override = gun_mat
	_gun_pivot.add_child(body)

	var barrel := MeshInstance3D.new()
	var bar_cyl := CylinderMesh.new()
	bar_cyl.top_radius = 0.024
	bar_cyl.bottom_radius = 0.028
	bar_cyl.height = 0.42
	bar_cyl.radial_segments = 8
	barrel.mesh = bar_cyl
	barrel.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	barrel.position = Vector3(0.24, 0.02, 0.86)
	barrel.material_override = gun_mat
	_gun_pivot.add_child(barrel)

	_gun_muzzle = Node3D.new()
	_gun_muzzle.position = Vector3(0.24, 0.02, 1.08)
	_gun_pivot.add_child(_gun_muzzle)

	# 0.6 秒红色瞄准线（top_level 独立定位在枪口与玩家之间）
	_laser_mesh = MeshInstance3D.new()
	_laser_mesh.name = "SwatAimLaser"
	_laser_mesh.top_level = true
	_laser_mesh.visible = false
	_laser_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var l_box := BoxMesh.new()
	l_box.size = Vector3(0.045, 0.045, 1.0)
	_laser_mesh.mesh = l_box
	_laser_mat = StandardMaterial3D.new()
	_laser_mat.albedo_color = Color(Palette.SWAT_LASER_RED.r, Palette.SWAT_LASER_RED.g, Palette.SWAT_LASER_RED.b, 0.75)
	_laser_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_laser_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_laser_mat.emission_enabled = true
	_laser_mat.emission = Palette.SWAT_LASER_RED
	_laser_mat.emission_energy_multiplier = 3.2
	_laser_mesh.material_override = _laser_mat
	add_child(_laser_mesh)


func _build_riot_shield() -> void:
	_shield_pivot = Node3D.new()
	_shield_pivot.name = "RiotShieldPivot"
	_shield_pivot.position = Vector3(0.0, 0.92, 0.0)
	add_child(_shield_pivot)

	var shield_mat := StandardMaterial3D.new()
	shield_mat.albedo_color = Palette.POLICE_RIOT_SHIELD
	shield_mat.metallic = 0.52
	shield_mat.roughness = 0.36
	ProcTextures.apply_outline(shield_mat)

	var plate := MeshInstance3D.new()
	var p_box := BoxMesh.new()
	p_box.size = Vector3(0.88, 1.38, 0.10)
	plate.mesh = p_box
	plate.position = Vector3(0.0, 0.0, 0.52)
	plate.material_override = shield_mat
	_shield_pivot.add_child(plate)

	# 透明观察窗
	var visor := MeshInstance3D.new()
	var v_box := BoxMesh.new()
	v_box.size = Vector3(0.62, 0.24, 0.12)
	visor.mesh = v_box
	visor.position = Vector3(0.0, 0.34, 0.52)
	var v_mat := StandardMaterial3D.new()
	v_mat.albedo_color = Color(Palette.POLICE_RIOT_SHIELD_GLASS.r, Palette.POLICE_RIOT_SHIELD_GLASS.g, Palette.POLICE_RIOT_SHIELD_GLASS.b, 0.84)
	v_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	v_mat.roughness = 0.14
	visor.material_override = v_mat
	_shield_pivot.add_child(visor)

	# 白色警示条
	var stripe := MeshInstance3D.new()
	var s_box := BoxMesh.new()
	s_box.size = Vector3(0.76, 0.14, 0.115)
	stripe.mesh = s_box
	stripe.position = Vector3(0.0, -0.18, 0.52)
	var s_mat := StandardMaterial3D.new()
	s_mat.albedo_color = Palette.POLICE_RIOT_STRIPE
	s_mat.roughness = 0.55
	stripe.material_override = s_mat
	_shield_pivot.add_child(stripe)


func _build_taser_baton() -> void:
	_baton_pivot = Node3D.new()
	_baton_pivot.name = "TaserPivot"
	_baton_pivot.position = Vector3(0.0, 1.0, 0.0)
	add_child(_baton_pivot)

	var handle := MeshInstance3D.new()
	var h_cyl := CylinderMesh.new()
	h_cyl.top_radius = 0.028
	h_cyl.bottom_radius = 0.032
	h_cyl.height = 0.42
	h_cyl.radial_segments = 8
	handle.mesh = h_cyl
	handle.position = Vector3(0.32, 0.05, 0.12)
	handle.rotation = Vector3(0.35, 0.0, -0.25)
	var h_mat := StandardMaterial3D.new()
	h_mat.albedo_color = Palette.TV_BODY
	h_mat.roughness = 0.55
	handle.material_override = h_mat
	_baton_pivot.add_child(handle)

	var tip := MeshInstance3D.new()
	var t_cyl := CylinderMesh.new()
	t_cyl.top_radius = 0.036
	t_cyl.bottom_radius = 0.032
	t_cyl.height = 0.22
	t_cyl.radial_segments = 8
	tip.mesh = t_cyl
	tip.position = Vector3(0.0, 0.28, 0.0)
	_baton_tip_mat = StandardMaterial3D.new()
	_baton_tip_mat.albedo_color = Palette.TASER_GLOW
	_baton_tip_mat.emission_enabled = true
	_baton_tip_mat.emission = Palette.TASER_GLOW
	_baton_tip_mat.emission_energy_multiplier = 0.45
	_baton_tip_mat.roughness = 0.2
	tip.material_override = _baton_tip_mat
	handle.add_child(tip)


func _build_telegraph_line() -> void:
	_telegraph_line = MeshInstance3D.new()
	_telegraph_line.name = "GroundTelegraphLine"
	_telegraph_line.top_level = true
	_telegraph_line.visible = false
	_telegraph_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var box := BoxMesh.new()
	box.size = Vector3(0.16, 0.03, 1.0)
	_telegraph_line.mesh = box
	_telegraph_line_mat = StandardMaterial3D.new()
	_telegraph_line_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_telegraph_line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_telegraph_line_mat.emission_enabled = true
	_telegraph_line_mat.albedo_color = Color(Palette.NET_LASER_GREEN.r, Palette.NET_LASER_GREEN.g, Palette.NET_LASER_GREEN.b, 0.82)
	_telegraph_line_mat.emission = Palette.NET_LASER_GREEN
	_telegraph_line_mat.emission_energy_multiplier = 3.6
	_telegraph_line.material_override = _telegraph_line_mat
	add_child(_telegraph_line)


func _build_status_indicator() -> void:
	_status_root = Node3D.new()
	_status_root.name = "StatusIndicator"
	_status_root.position = Vector3(0.0, _height + 0.36, 0.0)
	add_child(_status_root)

	_status_label = Label3D.new()
	_status_label.name = "StatusLabel"
	_status_label.text = "?"
	_status_label.font = FX.get_ui_font()
	_status_label.font_size = 46
	_status_label.outline_size = 10
	_status_label.pixel_size = 0.011
	_status_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_status_label.no_depth_test = true
	_status_label.shaded = false
	_status_label.render_priority = 22
	_status_label.outline_render_priority = 21
	_status_label.modulate = Palette.COIN
	_status_label.outline_modulate = Palette.OUTLINE
	_status_root.add_child(_status_label)

	_stun_stars_root = Node3D.new()
	_stun_stars_root.name = "StunStars"
	_stun_stars_root.visible = false
	_status_root.add_child(_stun_stars_root)

	for i: int in range(3):
		var ang: float = TAU * float(i) / 3.0
		var star := Label3D.new()
		star.text = "★"
		star.font = FX.get_ui_font()
		star.font_size = 34
		star.outline_size = 6
		star.pixel_size = 0.010
		star.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		star.no_depth_test = true
		star.shaded = false
		star.render_priority = 23
		star.outline_render_priority = 22
		star.modulate = Palette.COIN
		star.outline_modulate = Palette.OUTLINE
		star.position = Vector3(cos(ang) * 0.34, 0.0, sin(ang) * 0.34)
		_stun_stars_root.add_child(star)


func _build_hp_bar() -> void:
	_hp_bar_root = Node3D.new()
	_hp_bar_root.name = "PoliceHPBar"
	_hp_bar_root.position = Vector3(0.0, _height + 0.14, 0.0)
	_hp_bar_root.visible = false
	add_child(_hp_bar_root)

	_hp_bar_img = Image.create_empty(64, 10, false, Image.FORMAT_RGBA8)
	_hp_bar_tex = ImageTexture.create_from_image(_hp_bar_img)
	_hp_bar_sprite = Sprite3D.new()
	_hp_bar_sprite.texture = _hp_bar_tex
	_hp_bar_sprite.pixel_size = 0.015
	_hp_bar_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hp_bar_sprite.no_depth_test = true
	_hp_bar_sprite.shaded = false
	_hp_bar_sprite.render_priority = 23
	_hp_bar_root.add_child(_hp_bar_sprite)


func _refresh_hp_bar() -> void:
	if _hp_bar_root == null or _hp_bar_img == null or _hp_bar_tex == null:
		return
	if state == State.DYING or state == State.CAUGHT_PILE or hp <= 0 or hp >= max_hp:
		_hp_bar_root.visible = false
		return
	if is_instance_valid(troop_behavior) and troop_behavior.is_plain_disguised():
		_hp_bar_root.visible = false
		return
	_hp_bar_root.visible = true
	_hp_bar_ms = Time.get_ticks_msec()
	var ratio: float = clampf(float(hp) / float(maxi(max_hp, 1)), 0.0, 1.0)
	_hp_bar_img.fill(Palette.OUTLINE)
	_hp_bar_img.fill_rect(Rect2i(1, 1, 62, 8), Palette.HP_BAR_BG)
	var fill_w: int = maxi(1, int(roundf(62.0 * ratio)))
	var fill_col: Color = Palette.POLICE_ALERT_RED if ratio <= 0.35 else (Palette.INV_ACTIVE_FILL if ratio <= 0.65 else Palette.HP_BAR_GREEN)
	_hp_bar_img.fill_rect(Rect2i(1, 1, fill_w, 8), fill_col)
	_hp_bar_tex.update(_hp_bar_img)


func get_current_speed() -> float:
	var m: float = _meme_slow_mult if _meme_slow_timer > 0.0 else 1.0
	if _is_dog and _dog_whistle_timer > 0.0:
		m *= (1.0 + Tuning.TROOP_HANDLER_DOG_SPEED_BONUS)
	if elite_trait == "狂暴" and hp < max_hp * Tuning.ELITE_RAGE_THRESHOLD:
		m *= Tuning.ELITE_RAGE_SPEED
	elif elite_trait == "冲锋" and state == State.CHASE and fmod(_alive_time, Tuning.ELITE_RUSH_PERIOD) < Tuning.ELITE_RUSH_TIME:
		m *= Tuning.ELITE_RUSH_SPEED
	return _base_speed * m


func extinguish_burn() -> bool:
	if _burn_timer <= 0.0:
		return false
	_burn_timer = 0.0
	_burn_tick_timer = 0.0
	return true


func is_dog_confused() -> bool:
	return _is_dog and _dog_confused_timer > 0.0


func is_dog_whistle_buffed() -> bool:
	return _is_dog and _dog_whistle_timer > 0.0


func apply_handler_whistle(duration: float) -> void:
	if not _is_dog or is_dead() or is_downed() or state == State.CAUGHT_PILE or duration <= 0.0:
		return
	if _dog_confused_timer > 0.0:
		return
	_dog_whistle_timer = maxf(_dog_whistle_timer, duration)
	if _char_sprite != null:
		_char_sprite.set_dog_red_eyes(true)
		_char_sprite.trigger_flash(Palette.COIN, 0.85)
	if is_instance_valid(_player) and not RunState.run_ended and state in [State.PATROL, State.SEARCH, State.CHASE, State.ATTACK_RECOVER, State.EAT_FOOD]:
		var to_p := Vector3(_player.global_position.x - global_position.x, 0.0, _player.global_position.z - global_position.z)
		var d_xz: float = to_p.length()
		if d_xz <= 12.0 and d_xz >= 1.2:
			var lunge_dir: Vector3 = to_p / d_xz
			var pounce_dist: float = minf(d_xz, 6.2)
			var pred: Vector3 = global_position + lunge_dir * pounce_dist
			pred.x = clampf(pred.x, -Tuning.CITY_HALF_WIDTH + 1.5, Tuning.CITY_HALF_WIDTH - 1.5)
			pred.z = clampf(pred.z, -Tuning.CITY_HALF_DEPTH + 1.5, Tuning.CITY_HALF_DEPTH - 1.5)
			pred.y = FX.sample_ground_y(pred, global_position.y)
			_dog_pounce_target = pred
			_dog_pounce_windup_timer = Tuning.DOG_POUNCE_WINDUP_SEC
			_dog_pounce_leap_timer = 0.0
			_dog_pounce_hit_done = false
			state = State.DOG_POUNCE_WINDUP
			_set_facing_dir(lunge_dir)
			_update_ground_telegraph_line(global_position, _dog_pounce_target, Palette.DOG_POUNCE_RED_EYE, 1.15)
		else:
			state = State.CHASE


func apply_dog_confused(duration: float) -> void:
	if not _is_dog or is_dead() or is_downed() or state == State.CAUGHT_PILE or duration <= 0.0:
		return
	_dog_whistle_timer = 0.0
	_dog_confused_timer = maxf(_dog_confused_timer, duration)
	_dog_confused_turn_cd = 0.0
	var ang: float = randf() * TAU
	_dog_confused_dir = Vector3(cos(ang), 0.0, sin(ang))
	if _telegraph_line != null:
		_telegraph_line.visible = false
	if _char_sprite != null:
		_char_sprite.set_dog_red_eyes(_is_muscle_dog)
		_char_sprite.set_dog_crouch(false)
	state = State.PATROL
	FX.spawn_popup(global_position + Vector3(0.0, _height + 0.45, 0.0), "?", false, Palette.COIN)


func is_doxxed_vulnerable() -> bool:
	return _dox_vuln_left > 0.0


func is_bento_locked() -> bool:
	return _bento_lock_timer > 0.0


func apply_meme_slow(mult: float, duration: float) -> void:
	if is_dead() or state == State.CAUGHT_PILE or duration <= 0.0:
		return
	_meme_slow_timer = maxf(_meme_slow_timer, duration)
	_meme_slow_mult = minf(_meme_slow_mult, clampf(mult, 0.25, 1.0))


func apply_meme_stun(duration: float, label_text: String = "", color: Color = Color.WHITE) -> void:
	if is_dead() or state == State.CAUGHT_PILE or duration <= 0.0:
		return
	state = State.STUNNED
	_stun_timer = maxf(_stun_timer, duration)
	_knockback_vel = Vector3.ZERO
	if _laser_mesh != null:
		_laser_mesh.visible = false
	if _telegraph_line != null:
		_telegraph_line.visible = false
	if _flashlight_cone != null:
		_flashlight_cone.set_alert(false)
	if not label_text.is_empty():
		_meme_label_text = label_text
		_meme_label_color = color
		_meme_label_timer = maxf(_meme_label_timer, duration)


func apply_doxxed(dox_name: String, stun_sec: float, vuln_sec: float) -> void:
	if is_dead() or state == State.CAUGHT_PILE:
		return
	_dox_name = dox_name
	_dox_stun_left = maxf(_dox_stun_left, stun_sec)
	_dox_vuln_left = maxf(_dox_vuln_left, vuln_sec)
	apply_meme_stun(stun_sec, dox_name, Color(1.0, 0.45, 0.25))


func apply_bento_lock(duration: float) -> void:
	if is_dead() or state == State.CAUGHT_PILE or duration <= 0.0:
		return
	_bento_lock_timer = maxf(_bento_lock_timer, duration)
	if _laser_mesh != null:
		_laser_mesh.visible = false
	if _telegraph_line != null:
		_telegraph_line.visible = false
	if state in [State.WINDUP, State.SWAT_AIM, State.PATROL_NET_AIM, State.SWAT_MOLOTOV_WINDUP, State.DOG_POUNCE_WINDUP]:
		state = State.CHASE


func is_dead() -> bool:
	return state == State.DYING


func is_downed() -> bool:
	return state == State.DOWNED


func is_carried_by_medic() -> bool:
	return _carried_by_medic


func set_carried_by_medic(active: bool) -> void:
	_carried_by_medic = active
	if active:
		collision_layer = 0
		collision_mask = 0
	elif state == State.DOWNED:
		collision_layer = 32
		collision_mask = 1


func attach_troop_behavior(breakables_layer: Node3D = null, world_ref: Node = null) -> TroopBehaviors:
	if is_instance_valid(troop_behavior):
		return troop_behavior
	var tb: TroopBehaviors = TroopBehaviorsScript.new() as TroopBehaviors
	tb.name = "TroopBehaviors"
	add_child(tb)
	tb.setup(self, _player, breakables_layer, world_ref)
	troop_behavior = tb
	return tb


func is_sniper_aiming() -> bool:
	return is_instance_valid(troop_behavior) and troop_behavior.is_sniper_aiming()


func on_rooftop_collapsed() -> void:
	if is_instance_valid(troop_behavior):
		troop_behavior.on_rooftop_collapsed()


func revive_full_hp(world_pos: Vector3) -> void:
	_kill_sfx_played = false
	if state == State.DYING:
		return
	_carried_by_medic = false
	_downed_timer = 0.0
	hp = max_hp
	global_position = world_pos
	collision_layer = 32
	collision_mask = 1 | 2 | 4 | 32
	if is_instance_valid(_nav_agent):
		_nav_agent.avoidance_enabled = true
	if _char_sprite != null:
		_char_sprite.set_extra_tilt(0.0)
		_char_sprite.set_squashed_flat(false)
		_char_sprite.set_opacity(1.0)
	_refresh_hp_bar()
	state = State.CHASE


func force_crush_down(push_dir: Vector3) -> void:
	if state == State.DYING or state == State.CAUGHT_PILE:
		return
	FX.spawn_popup(global_position + Vector3(0.0, _height + 0.45, 0.0), "压扁了!", true, Palette.POLICE_ALERT_RED)
	hp = 0
	if state == State.DOWNED:
		_die(push_dir)
	else:
		_enter_downed(push_dir)


func convert_tier_runtime(new_tier: int) -> void:
	if state == State.DYING or tier == new_tier:
		return
	tier = new_tier
	spec = PoliceTiers.get_spec(tier)
	_tier_key = String(spec.get("key", "patrol"))
	_base_speed = float(spec["speed"])
	_attack_damage = int(spec["damage"])
	_attack_cooldown_max = float(spec["attack_cooldown"])
	_attack_windup_max = float(spec["attack_windup"])
	_attack_range = float(spec["attack_range"])
	_sight_range = float(spec["sight_range"])
	_sight_half_rad = deg_to_rad(float(spec["sight_half_deg"]))
	_paralyze_duration = float(spec["paralyze_duration"])
	_has_flashlight = bool(spec.get("has_flashlight", false))
	_has_taser = bool(spec.get("has_taser", false))
	_has_gun = bool(spec.get("has_gun", false))
	_has_shield = bool(spec.get("has_shield", false))
	if _has_taser and _baton_pivot == null:
		_build_taser_baton()
		_hide_prop_meshes(_baton_pivot)
		if _telegraph_line == null:
			_build_telegraph_line()
	if _has_gun and _gun_pivot == null:
		_build_swat_rifle()
		_hide_prop_meshes(_gun_pivot)
	if _char_sprite != null:
		_char_sprite.position.y = 0.0
		_char_sprite.set_tier_art(_tier_art_from_tier(tier))
	state = State.CHASE


func is_stunned() -> bool:
	return state == State.STUNNED


func is_in_caught_pile() -> bool:
	return state == State.CAUGHT_PILE


func is_swat_reloading() -> bool:
	return state == State.SWAT_RELOAD


func is_in_melee_windup() -> bool:
	return (state == State.WINDUP or state == State.DOG_POUNCE_WINDUP) and not _has_gun and not is_dead()


func get_windup_remaining() -> float:
	if state == State.WINDUP:
		return _windup_timer
	if state == State.DOG_POUNCE_WINDUP:
		return _dog_pounce_windup_timer
	return -1.0


func get_attack_hit_reach() -> float:
	if state == State.DOG_POUNCE_WINDUP:
		return Tuning.DOG_POUNCE_TRIGGER_DIST
	return Tuning.POLICE_ATTACK_HIT_REACH


func get_damage_mult() -> float:
	return (RunState.build.get_police_damage_mult() if RunState.build != null else 1.0) * _damage_mult


func is_muscle_dog() -> bool:
	return _is_muscle_dog


func force_unlock_abilities() -> void:
	_abilities_force_unlocked = true
	_net_cd = minf(_net_cd, 0.8)
	_molotov_cd = minf(_molotov_cd, 1.0)
	_dog_pounce_cd = 0.0


func is_super_armored() -> bool:
	return _super_armor_timer > 0.0


func enable_bowling(duration: float, source_player: Node3D, shared_hit_ids: Dictionary = {}) -> void:
	if is_dead() or state == State.CAUGHT_PILE or _super_armor_timer > 0.0:
		return
	_bowling_timer = maxf(_bowling_timer, duration)
	_bowling_source_player = source_player
	if not shared_hit_ids.is_empty():
		_bowling_hit_ids = shared_hit_ids
	else:
		_bowling_hit_ids = {}
	_bowling_hit_ids[get_instance_id()] = true


func take_dash_shield_break(
	hit_dir: Vector3,
	attacker_pos: Vector3,
	damage: int,
	stun_sec: float,
	kb_dist: float,
	kb_speed: float
) -> void:
	if is_dead() or state == State.CAUGHT_PILE:
		return
	_shield_block_recoil = 1.0
	FX.spawn_sparks(global_position + Vector3(0.0, 1.0, 0.0), hit_dir, 22, Palette.DODGE_BRANCH_IRON)
	FX.spawn_popup(global_position + Vector3(0.0, _height + 0.45, 0.0), "破城锤破盾!", true, Palette.DODGE_BRANCH_IRON)
	SFX.play("shield_block", 1.2, 0.72)
	take_player_hit(hit_dir, attacker_pos, kb_dist, kb_speed, stun_sec, damage)


func take_decoy_blind_hit(origin: Vector3, damage: int, blind_sec: float) -> void:
	if is_dead() or state == State.CAUGHT_PILE:
		return
	var diff := Vector3(global_position.x - origin.x, 0.0, global_position.z - origin.z)
	var out_dir: Vector3 = diff.normalized() if diff.length_squared() > 0.001 else Vector3.RIGHT
	var cc_ok: bool = false
	if damage >= hp:
		_knockback_vel = out_dir * 6.5
		_knockback_decel = 18.0
	else:
		cc_ok = _apply_stun_and_knockback(blind_sec, out_dir * 6.5, 18.0)
	if _char_sprite != null:
		_char_sprite.play("hit")
		_char_sprite.trigger_flash(Palette.DODGE_DECOY_CYAN, 0.90)
	if _apply_damage(damage, out_dir):
		return
	if cc_ok:
		FX.spawn_popup(global_position + Vector3(0.0, _height + 0.30, 0.0), "致盲!", false, Palette.DODGE_DECOY_CYAN)


func _find_active_decoy() -> Node3D:
	if not is_inside_tree():
		return null
	# 4 号梗卡『跳舞小浣熊』优先吸引 6 米内警察围观
	var best_pedro: Node3D = null
	var pedro_r2: float = Tuning.MEME_PEDRO_TAUNT_RADIUS * Tuning.MEME_PEDRO_TAUNT_RADIUS
	for pd_v: Variant in get_tree().get_nodes_in_group(&"meme_pedro_decoys"):
		if not is_instance_valid(pd_v) or not (pd_v is Node3D):
			continue
		var p3d: Node3D = pd_v as Node3D
		var dx_p: float = p3d.global_position.x - global_position.x
		var dz_p: float = p3d.global_position.z - global_position.z
		var d2_p: float = dx_p * dx_p + dz_p * dz_p
		if d2_p <= pedro_r2:
			pedro_r2 = d2_p
			best_pedro = p3d
	if best_pedro != null:
		return best_pedro

	var best: Node3D = null
	var best_d2: float = Tuning.DODGE_DECOY_TAUNT_RADIUS * Tuning.DODGE_DECOY_TAUNT_RADIUS
	for dec_v: Variant in get_tree().get_nodes_in_group(&"dodge_decoys"):
		if not is_instance_valid(dec_v) or not (dec_v is Node3D):
			continue
		if dec_v.has_method("is_exploded") and bool(dec_v.call("is_exploded")):
			continue
		var d3d: Node3D = dec_v as Node3D
		var dx: float = d3d.global_position.x - global_position.x
		var dz: float = d3d.global_position.z - global_position.z
		var d2: float = dx * dx + dz * dz
		if d2 <= best_d2:
			best_d2 = d2
			best = d3d
	return best


func _get_combat_target_node() -> Node3D:
	var dec: Node3D = _find_active_decoy()
	if dec != null:
		return dec
	return _player


func apply_soft_nudge(push_dir: Vector3, dist: float, speed: float) -> void:
	# 基础冲刺（无铁山靠）：0 伤害 0 眩晕，仅轻推 0.8m 避免粘连，不打断前摇也不计入硬直递减
	if is_dead() or state == State.CAUGHT_PILE or _super_armor_timer > 0.0:
		return
	var dir_xz := Vector3(push_dir.x, 0.0, push_dir.z)
	if dir_xz.length_squared() < 0.0001:
		dir_xz = Vector3(0.0, 0.0, 1.0)
	else:
		dir_xz = dir_xz.normalized()
	var spd: float = maxf(speed, 1.0)
	_nudge_decel = (spd * spd) / maxf(2.0 * maxf(dist, 0.1), 0.15)
	_nudge_vel = dir_xz * spd


func _apply_stun_and_knockback(
	requested_stun: float,
	kb_vel: Vector3,
	kb_decel: float,
	up_vel: float = 0.0
) -> bool:
	# 返回 true 表示控制生效；false 表示处于霸体、肌肉狗变身咆哮或刚触发霸体（免疫眩晕与击退，仍吃伤害）
	if _super_armor_timer > 0.0 or state == State.DOG_TRANSFORM:
		return false

	var eff_stun: float = requested_stun
	if requested_stun > 0.05:
		var cutoff: float = _alive_time - Tuning.POLICE_STUN_DR_WINDOW
		while not _stun_timestamps.is_empty() and _stun_timestamps[0] < cutoff:
			_stun_timestamps.pop_front()
		_stun_timestamps.append(_alive_time)
		var recent_cnt: int = _stun_timestamps.size()
		if recent_cnt >= Tuning.POLICE_STUN_DR_IMMUNE_COUNT:
			_enter_super_armor()
			return false
		elif recent_cnt == 2:
			eff_stun = requested_stun * Tuning.POLICE_STUN_DR_SECOND_MULT

	if kb_vel.length_squared() > 0.001 and _pin_timer <= 0.0:
		_knockback_decel = maxf(kb_decel, 1.0)
		_knockback_vel = kb_vel
	if up_vel > 0.01:
		velocity.y = maxf(velocity.y, up_vel)
		global_position.y += 0.06

	if eff_stun > 0.05:
		state = State.STUNNED
		_stun_timer = maxf(_stun_timer, eff_stun)
		_windup_timer = 0.0
		_recover_timer = 0.0
		_swat_aim_timer = 0.0
		_swat_reload_timer = 0.0
		_net_aim_timer = 0.0
		_molotov_windup_timer = 0.0
		_dog_pounce_windup_timer = 0.0
		if _laser_mesh != null:
			_laser_mesh.visible = false
		if _telegraph_line != null:
			_telegraph_line.visible = false
		if _char_sprite != null:
			_char_sprite.set_dog_crouch(false)
			_char_sprite.set_dog_red_eyes(_is_muscle_dog)
		_food_target = null
	return true


static var _super_armor_popup_next_ms: int = 0


func _enter_super_armor() -> void:
	_super_armor_timer = Tuning.POLICE_STUN_IMMUNE_DURATION
	_stun_timestamps.clear()
	_stun_timer = 0.0
	_pin_timer = 0.0
	_knockback_vel = Vector3.ZERO
	_nudge_vel = Vector3.ZERO
	if state == State.DOWNED:
		_stun_stars_root.visible = false
		_status_label.visible = true
		_status_label.text = "担架救援中" if _carried_by_medic else ("倒地 %.1fs" % maxf(_downed_timer, 0.0))
		_status_label.modulate = Color(0.45, 1.0, 0.65) if _carried_by_medic else Palette.WARNING_AMBER
		_status_label.scale = Vector3(1.18, 1.18, 1.18)
		return

	if is_instance_valid(troop_behavior):
		var custom_st: Dictionary = troop_behavior.get_custom_status_text()
		if not custom_st.is_empty():
			_stun_stars_root.visible = false
			_status_label.visible = true
			_status_label.text = String(custom_st["text"])
			_status_label.modulate = custom_st["color"] as Color
			_status_label.scale = Vector3(1.32, 1.32, 1.32)
			return

	if state == State.STUNNED:
		state = State.CHASE if (Investigation.is_player_globally_tracked() or _lost_sight_timer > 0.0) else State.SEARCH
	if _char_sprite != null:
		_char_sprite.trigger_flash(Palette.SUPER_ARMOR_WHITE, 0.95)
		_char_sprite.set_super_armor(true)
	FX.spawn_sparks(global_position + Vector3(0.0, _height * 0.65, 0.0), Vector3.UP, 14, Palette.SUPER_ARMOR_WHITE)
	# 一群警察同时霸体时只冒一个字，免得刷屏（白色描边仍各自显示）
	var now_ms: int = Time.get_ticks_msec()
	if now_ms >= _super_armor_popup_next_ms:
		_super_armor_popup_next_ms = now_ms + Tuning.POLICE_SUPER_ARMOR_POPUP_GAP_MS
		FX.spawn_popup(global_position + Vector3(0.0, _height + 0.35, 0.0), "霸体!", true, Palette.SUPER_ARMOR_WHITE)
	super_armor_entered.emit(self, tier)


func configure_as_building_guard(b_id: String, home_center: Vector3, post_pos: Vector3, leash_r: float) -> void:
	is_building_guard = true
	guard_building_id = b_id
	guard_home_center = home_center
	guard_home_pos = post_pos
	guard_leash_radius = maxf(6.0, leash_r)
	_patrol_points = [
		post_pos,
		home_center,
		home_center + Vector3(2.2, 0.0, 2.2),
		home_center + Vector3(-2.2, 0.0, -2.0),
	]
	_patrol_target = post_pos
	_search_target = post_pos
	state = State.PATROL


func _is_within_guard_leash(world_pos: Vector3, extra_margin: float = 0.0) -> bool:
	if not is_building_guard:
		return true
	var d_xz: float = Vector2(world_pos.x - guard_home_center.x, world_pos.z - guard_home_center.z).length()
	return d_xz <= guard_leash_radius + extra_margin


func bury_in_collapse() -> bool:
	if is_dead() or state == State.CAUGHT_PILE:
		return false
	FX.spawn_dust(global_position + Vector3(0.0, 0.8, 0.0), Vector3.UP, 12, Palette.RUBBLE_DUST, Vector3(0.6, 0.6, 0.6))
	FX.spawn_popup(global_position + Vector3(0.0, _height + 0.3, 0.0), "被楼埋了!", true, Palette.STAMP_RED)
	hp = 0
	_die(Vector3.DOWN)
	return true


func is_blocked_by_shield(attacker_pos: Vector3) -> bool:
	if not _has_shield or state == State.STUNNED or state == State.CAUGHT_PILE or state == State.DYING:
		return false
	var to_atk := Vector3(attacker_pos.x - global_position.x, 0.0, attacker_pos.z - global_position.z)
	if to_atk.length_squared() < 0.0004:
		return false
	var fwd := Vector3(_facing_dir.x, 0.0, _facing_dir.z)
	if fwd.length_squared() < 0.0004:
		return false
	var ang: float = fwd.normalized().angle_to(to_atk.normalized())
	return ang <= deg_to_rad(Tuning.RIOT_SHIELD_HALF_ANGLE_DEG)


var cracks := ArmorCracks.new()
var shield_down := 0.0


func _lose_shield() -> void:
	_has_shield = false
	shield_down = Tuning.ARMOR_SHIELD_DOWN_SEC
	if is_instance_valid(_shield_pivot):
		_shield_pivot.hide()
	cracks.shatter(global_position + Vector3.UP * _height, true)


func tick_shield(delta: float) -> void:
	if shield_down > 0.0:
		shield_down = maxf(0.0, shield_down - delta)
		if shield_down <= 0.0:
			_has_shield = true
			if is_instance_valid(_shield_pivot):
				_shield_pivot.show()
	cracks.tick(delta, self, Tuning.ARMOR_SHIELD_HEIGHT, shield_down > 0.0)


func trigger_shield_block(attacker_pos: Vector3, weapon := "") -> Vector3:
	if not weapon.is_empty() and _has_shield and cracks.strike(self, Tuning.ARMOR_SHIELD_HEIGHT, weapon, Tuning.ARMOR_SHIELD_HITS):
		_lose_shield()
		riot_shield_blocked.emit(self, attacker_pos)
		return Vector3.ZERO
	_shield_block_recoil = 1.0
	var to_atk := Vector3(attacker_pos.x - global_position.x, 0.0, attacker_pos.z - global_position.z)
	var bounce_dir: Vector3 = to_atk.normalized() if to_atk.length_squared() > 0.0004 else _facing_dir
	var spark_pos: Vector3 = global_position + bounce_dir * 0.55 + Vector3(0.0, 1.0, 0.0)
	SFX.play("shield_block", 0.5)
	FX.spawn_sparks(spark_pos, bounce_dir, 18, Palette.SPARK)
	FX.trigger_hitstop(Tuning.HITSTOP_NORMAL_DURATION)
	FX.add_trauma(Tuning.SHAKE_TRAUMA_HIT * 1.2)
	FX.spawn_popup(global_position + Vector3(0.0, _height + 0.25, 0.0), "盾挡!", false, Palette.POLICE_RIOT_SHIELD_GLASS)
	riot_shield_blocked.emit(self, attacker_pos)
	return bounce_dir


func trigger_shield_counter(attacker_pos: Vector3, counter_dmg: int) -> Vector3:
	_shield_block_recoil = 1.0
	var to_atk := Vector3(attacker_pos.x - global_position.x, 0.0, attacker_pos.z - global_position.z)
	var bounce_dir: Vector3 = to_atk.normalized() if to_atk.length_squared() > 0.0004 else _facing_dir
	var spark_pos: Vector3 = global_position + bounce_dir * 0.58 + Vector3(0.0, 1.0, 0.0)
	SFX.play("shield_block", 1.8, 0.86)
	SFX.play("dash_bonk", 0.4)
	FX.spawn_sparks(spark_pos, bounce_dir, 26, Palette.RIOT_COUNTER_SPARK)
	FX.trigger_hitstop(Tuning.HITSTOP_DASH_HIT_DURATION)
	FX.add_trauma(Tuning.SHAKE_TRAUMA_DASH_BONK)
	FX.spawn_popup(global_position + Vector3(0.0, _height + 0.42, 0.0), "防暴盾反! -%d" % counter_dmg, true, Palette.RIOT_COUNTER_SPARK)
	riot_shield_countered.emit(self, attacker_pos, counter_dmg)
	return bounce_dir


func take_parried_bullet_hit(hit_dir: Vector3, hit_pos: Vector3) -> void:
	if is_dead() or state == State.CAUGHT_PILE:
		return
	take_player_hit(
		hit_dir,
		hit_pos,
		Tuning.PARRY_POLICE_KNOCKBACK_DIST,
		Tuning.PARRY_POLICE_KNOCKBACK_SPEED,
		Tuning.PARRY_POLICE_STUN,
		Tuning.PARRY_POLICE_DAMAGE
	)
	if not is_dead():
		FX.spawn_popup(global_position + Vector3(0.0, _height + 0.35, 0.0), "弹反击晕!", true, Palette.PARRY_GOLD)


func take_player_hit(
	hit_dir: Vector3,
	_attacker_pos: Vector3,
	knockback_dist: float = -1.0,
	knockback_speed: float = -1.0,
	stun_duration: float = -1.0,
	damage: int = 1
) -> void:
	if is_dead() or state == State.CAUGHT_PILE:
		return

	var dir_xz := Vector3(hit_dir.x, 0.0, hit_dir.z)
	if dir_xz.length_squared() < 0.0001:
		dir_xz = Vector3(0.0, 0.0, 1.0)
	else:
		dir_xz = dir_xz.normalized()

	var kb_mult: float = RunState.build.get_knockback_mult() if RunState.build != null else 1.0
	var eff_dist: float = (Tuning.POLICE_KNOCKBACK_DIST if knockback_dist <= 0.0 else knockback_dist) * kb_mult
	var eff_spd: float = (Tuning.POLICE_KNOCKBACK_SPEED if knockback_speed <= 0.0 else knockback_speed) * sqrt(kb_mult)
	var eff_stun: float = Tuning.POLICE_STUN_DURATION if stun_duration <= 0.0 else stun_duration
	var kb_decel: float = (eff_spd * eff_spd) / maxf(2.0 * eff_dist, 0.2)

	var will_die: bool = damage >= hp
	if will_die:
		_knockback_decel = kb_decel
		_knockback_vel = dir_xz * eff_spd
	else:
		_apply_stun_and_knockback(eff_stun, dir_xz * eff_spd, kb_decel)

	if _char_sprite != null:
		_char_sprite.play("hit")
		_char_sprite.trigger_flash(Palette.UI_TEXT, 0.92)
	if _flashlight_cone != null and state == State.STUNNED:
		_flashlight_cone.set_alert(false)

	SFX.hit("police_hit", HitFeel.tier_of(damage, max_hp, false, will_die))
	_feel_hit(dir_xz, HitFeel.tier_of(damage, max_hp, false, will_die), 1.0)

	if _apply_damage(damage, dir_xz, _attacker_pos, false):
		return

	# 挨打后立刻知道玩家在这附近
	if is_instance_valid(_player):
		_search_target = _player.global_position
		Investigation.report_player_position(_player.global_position)


## 这一下打在身上的全部手感：剪影闪、后仰、命中特效、火花、定格、镜头
func _feel_hit(dir: Vector3, hit_tier: int, kick_mult: float, gold: bool = false) -> void:
	if _char_sprite != null:
		_char_sprite.react(dir, hit_tier)
	var at: Vector3 = global_position + Vector3(0.0, _height * 0.58, 0.0) - dir * 0.12
	HitFeel.burst(at, dir, hit_tier, gold, clampf(_height / 1.7, 0.75, 1.5))
	FX.spawn_sparks(at, dir, [5, 8, 14, 16][hit_tier], HitFeel.accent())
	if kick_mult > 0.0:
		HitFeel.kick(hit_tier, dir, kick_mult)


func take_weapon_hit(
	hit_dir: Vector3,
	_attacker_pos: Vector3,
	damage: int,
	knockback_dist: float = -1.0,
	knockback_speed: float = -1.0,
	stun_duration: float = -1.0,
	weapon_id: String = "",
	break_shield: bool = false,
	custom_sfx: String = "",
	popup_text: String = "",
	popup_color: Color = Color.TRANSPARENT,
	suppress_hitstop: bool = false,
	is_ranged: bool = false
) -> int:
	if is_dead() or state == State.CAUGHT_PILE or damage <= 0:
		return 0

	var dir_xz := Vector3(hit_dir.x, 0.0, hit_dir.z)
	dir_xz = dir_xz.normalized() if dir_xz.length_squared() > 0.0001 else Vector3(0.0, 0.0, 1.0)

	var mods: WeaponMods = WeaponMods.current
	if is_instance_valid(mods):
		var raw_dmg: int = damage
		damage = mods.modify_police_damage(self, weapon_id, damage)
		if damage != raw_dmg and popup_text.ends_with(" %d" % raw_dmg):
			popup_text = popup_text.trim_suffix(str(raw_dmg)) + str(damage)
	if not is_ranged and WeaponDefs.is_melee(weapon_id):
		cracks.hits += 1
	if break_shield and _has_shield and not is_ranged:
		_lose_shield()
	elif shield_down > 0.0 and not is_ranged and WeaponDefs.is_melee(weapon_id):
		var previous := damage
		damage = roundi(damage * ArmorCracks.break_mult())
		if popup_text.ends_with(" %d" % previous):
			popup_text = popup_text.trim_suffix(str(previous)) + str(damage)

	var kb_mult: float = RunState.build.get_knockback_mult() if RunState.build != null else 1.0
	var eff_dist: float = (Tuning.POLICE_KNOCKBACK_DIST if knockback_dist <= 0.0 else knockback_dist) * kb_mult
	var eff_spd: float = (Tuning.POLICE_KNOCKBACK_SPEED if knockback_speed <= 0.0 else knockback_speed) * sqrt(kb_mult)
	var eff_stun: float = Tuning.POLICE_STUN_DURATION if stun_duration <= 0.0 else stun_duration
	var kb_decel: float = (eff_spd * eff_spd) / maxf(2.0 * eff_dist, 0.2)
	var req_kb: Vector3 = dir_xz * eff_spd if (eff_dist > 0.05 and _pin_timer <= 0.0) else Vector3.ZERO

	var will_die: bool = damage >= hp
	if will_die:
		_knockback_decel = kb_decel
		_knockback_vel = req_kb
	else:
		_apply_stun_and_knockback(eff_stun, req_kb, kb_decel)

	if _char_sprite != null:
		_char_sprite.play("hit")
		_char_sprite.trigger_flash(Palette.UI_TEXT, 0.88)
	if _flashlight_cone != null and state == State.STUNNED:
		_flashlight_cone.set_alert(false)

	var crit: bool = popup_text.find("暴击") >= 0
	var tier_hit: int = HitFeel.tier_of(damage, max_hp, crit or weapon_id == "sledgehammer" or weapon_id == "flail", will_die)
	SFX.hit("police_hit" if custom_sfx.is_empty() else custom_sfx, tier_hit, -2.0 if is_ranged else 0.0) # 自动武器小声点，让手上这一下突出来
	_feel_hit(dir_xz, tier_hit, 0.0 if suppress_hitstop else (0.6 if is_ranged else 1.0), crit)
	if will_die and req_kb != Vector3.ZERO:
		# 打死的人是飞出去的，不是原地躺下
		_knockback_vel = req_kb * 1.3
		velocity.y = maxf(velocity.y, 4.2)
		if tier_hit == HitFeel.KILL and (crit or weapon_id in ["sledgehammer", "flail"]):
			_spin_fly_timer = 0.45
			_spin_fly_speed = (1.0 if dir_xz.x >= 0.0 else -1.0) * TAU * 1.8

	if not popup_text.is_empty():
		FX.spawn_popup(global_position + Vector3(0.0, _height + 0.32, 0.0), popup_text, true, popup_color)

	var dealt: int = mini(hp, damage)
	if RunState.build != null and not weapon_id.is_empty() and dealt > 0:
		RunState.build.record_weapon_damage(weapon_id, dealt)

	var died: bool = _apply_damage(damage, dir_xz, _attacker_pos, is_ranged)
	if is_instance_valid(mods):
		mods.on_police_hit(self, weapon_id, dealt, dir_xz)
	if is_instance_valid(ArcanaRuntime.current):
		ArcanaRuntime.current.on_police_hit(self, weapon_id, dealt, dir_xz)
	if died or is_dead():
		return dealt

	if is_instance_valid(_player):
		_search_target = _player.global_position
		Investigation.report_player_position(_player.global_position)
	return dealt


func apply_bleed(dmg_per_tick: int, duration: float, weapon_id: String = "bat") -> void:
	if is_dead() or state == State.CAUGHT_PILE:
		return
	_bleed_dmg = maxi(_bleed_dmg, maxi(1, dmg_per_tick))
	_bleed_timer = maxf(_bleed_timer, duration)
	if _bleed_tick_timer <= 0.0:
		_bleed_tick_timer = Tuning.WEAPON_BAT_BLEED_TICK
	_bleed_weapon_id = weapon_id
	FX.spawn_sparks(global_position + Vector3(0.0, 1.0, 0.0), Vector3.UP, 6, Palette.WEAPON_BLEED_RED)


func apply_burn(dmg_per_tick: int, duration: float, double_cash: bool = false, spread_on_death: bool = false, weapon_id: String = "flamethrower") -> void:
	if is_dead() or state == State.CAUGHT_PILE:
		return
	_burn_dmg = maxi(_burn_dmg, maxi(1, dmg_per_tick))
	_burn_timer = maxf(_burn_timer, duration)
	_burn_double_cash = _burn_double_cash or double_cash
	_burn_spread_on_death = _burn_spread_on_death or spread_on_death
	_burn_weapon_id = weapon_id
	if _burn_tick_timer <= 0.0:
		_burn_tick_timer = Tuning.WEAPON_FLAME_BURN_TICK
	FX.spawn_fire_puff(global_position + Vector3(0.0, 0.9, 0.0), 0.72)


func apply_nail_pin(duration: float, push_dir: Vector3) -> bool:
	if is_dead() or state == State.CAUGHT_PILE or _super_armor_timer > 0.0:
		return false
	var dir_xz := Vector3(push_dir.x, 0.0, push_dir.z)
	dir_xz = dir_xz.normalized() if dir_xz.length_squared() > 0.001 else Vector3.FORWARD
	var pinned_to_wall: bool = false
	var pin_target_pos: Vector3 = global_position
	var world: World3D = get_world_3d()
	if world != null:
		var start_p: Vector3 = global_position + Vector3(0.0, 0.95, 0.0)
		var end_p: Vector3 = start_p + dir_xz * Tuning.WEAPON_NAIL_WALL_CHECK_DIST
		var q := PhysicsRayQueryParameters3D.create(start_p, end_p, 1)
		q.collide_with_areas = false
		q.collide_with_bodies = true
		var hit: Dictionary = world.direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			var hit_p: Vector3 = hit["position"] as Vector3
			var back_pos: Vector3 = hit_p - dir_xz * (_radius + 0.08)
			pin_target_pos = Vector3(back_pos.x, global_position.y, back_pos.z)
			pinned_to_wall = true

	var eff_dur: float = duration if pinned_to_wall else maxf(0.45, duration * 0.55)
	if not _apply_stun_and_knockback(eff_dur, Vector3.ZERO, 24.0):
		return false
	if pinned_to_wall:
		global_position = pin_target_pos
	_pin_timer = maxf(_pin_timer, _stun_timer)
	_knockback_vel = Vector3.ZERO
	FX.spawn_sparks(global_position + Vector3(0.0, 1.0, 0.0), -dir_xz, 10, Palette.WEAPON_NAIL_STEEL)
	FX.spawn_popup(
		global_position + Vector3(0.0, _height + 0.35, 0.0),
		"钉在墙上!" if pinned_to_wall else "钉住!",
		pinned_to_wall,
		Palette.WEAPON_NAILGUN_BODY
	)
	return pinned_to_wall


func pull_towards(target_pos: Vector3, pull_speed: float = 16.0) -> void:
	if is_dead() or state == State.CAUGHT_PILE or _super_armor_timer > 0.0:
		return
	var to_t := Vector3(target_pos.x - global_position.x, 0.0, target_pos.z - global_position.z)
	var dist: float = to_t.length()
	if dist <= 1.2:
		return
	var pull_dir: Vector3 = to_t / dist
	var pull_dist: float = maxf(0.8, dist - 1.35)
	var pull_decel: float = (pull_speed * pull_speed) / maxf(2.0 * pull_dist, 0.3)
	_pin_timer = 0.0
	if not _apply_stun_and_knockback(1.2, pull_dir * pull_speed, pull_decel):
		return
	FX.spawn_sparks(global_position + Vector3(0.0, 1.0, 0.0), pull_dir, 12, Palette.WEAPON_EVOLVED_GOLD)
	FX.spawn_popup(global_position + Vector3(0.0, _height + 0.32, 0.0), "拽回!", false, Palette.WEAPON_EVOLVED_GOLD)


func take_explosion_hit(blast_origin: Vector3, blast_radius: float, is_car_blast: bool = false, bonus_damage: int = 0) -> void:
	if is_dead() or state == State.CAUGHT_PILE:
		return
	var eff_r: float = maxf(blast_radius, 0.5)
	var diff_xz := Vector3(global_position.x - blast_origin.x, 0.0, global_position.z - blast_origin.z)
	var dist: float = diff_xz.length()
	var dir_xz: Vector3 = (diff_xz / dist) if dist > 0.02 else Vector3.RIGHT
	var falloff: float = clampf(1.0 - dist / eff_r, 0.0, 1.0)
	var car_mult: float = 1.25 if is_car_blast else 1.0

	var kb_mult: float = RunState.build.get_knockback_mult() if RunState.build != null else 1.0
	var kb_dist: float = lerpf(Tuning.BOMB_POLICE_KNOCKBACK_MIN, Tuning.BOMB_POLICE_KNOCKBACK_MAX, falloff) * car_mult * lerpf(1.0, kb_mult, 0.65)
	var kb_spd: float = lerpf(Tuning.BOMB_POLICE_KNOCKBACK_SPEED_MIN, Tuning.BOMB_POLICE_KNOCKBACK_SPEED_MAX, falloff) * car_mult * sqrt(lerpf(1.0, kb_mult, 0.65))
	var up_spd: float = lerpf(Tuning.BOMB_POLICE_UP_SPEED_MIN, Tuning.BOMB_POLICE_UP_SPEED_MAX, falloff) * car_mult
	var stun_sec: float = Tuning.CAR_EXPLODE_POLICE_STUN if is_car_blast else Tuning.BOMB_POLICE_STUN
	var kb_decel: float = (kb_spd * kb_spd) / maxf(2.0 * kb_dist, 0.5)

	var exp_dmg: int = maxi(2, int(roundf(lerpf(float(Tuning.BOMB_POLICE_DAMAGE_MIN), float(Tuning.BOMB_POLICE_DAMAGE_MAX), falloff) * (1.35 if is_car_blast else 1.0)))) + maxi(0, bonus_damage)
	var will_die: bool = exp_dmg >= hp
	var cc_applied: bool = false
	if will_die:
		_knockback_decel = kb_decel
		_knockback_vel = dir_xz * kb_spd
		velocity.y = up_spd
		global_position.y += 0.08
	else:
		cc_applied = _apply_stun_and_knockback(stun_sec, dir_xz * kb_spd, kb_decel, up_spd)

	if _char_sprite != null:
		_char_sprite.play("hit")
		_char_sprite.trigger_flash(Palette.EXPLOSION_CORE, 0.95)
	if _flashlight_cone != null and state == State.STUNNED:
		_flashlight_cone.set_alert(false)

	SFX.play("police_hit", -1.5)
	FX.spawn_sparks(global_position + Vector3(0.0, _height * 0.6, 0.0), dir_xz, 14, Palette.EXPLOSION_FIRE)

	if _apply_damage(exp_dmg, dir_xz):
		return

	if cc_applied:
		FX.spawn_popup(global_position + Vector3(0.0, _height + 0.25, 0.0), "炸飞!", true, Palette.EXPLOSION_SHOCKWAVE)

	if is_instance_valid(_player):
		_search_target = _player.global_position
		Investigation.report_player_position(_player.global_position)


func take_landing_slam(slam_origin: Vector3, slam_radius: float) -> void:
	if is_dead() or state == State.CAUGHT_PILE:
		return
	var diff_xz := Vector3(global_position.x - slam_origin.x, 0.0, global_position.z - slam_origin.z)
	var dist: float = diff_xz.length()
	var dir_xz: Vector3 = (diff_xz / dist) if dist > 0.02 else Vector3.RIGHT
	var falloff: float = clampf(1.0 - dist / maxf(slam_radius, 0.5), 0.15, 1.0)
	var kb_spd: float = lerpf(6.5, 11.5, falloff)
	var kb_dist: float = lerpf(1.8, 3.6, falloff)
	var kb_decel: float = (kb_spd * kb_spd) / maxf(2.0 * kb_dist, 0.3)

	var slam_dmg: int = Tuning.BOMB_JUMP_SLAM_POLICE_DAMAGE
	var cc_applied: bool = false
	if slam_dmg >= hp:
		_knockback_decel = kb_decel
		_knockback_vel = dir_xz * kb_spd
		velocity.y = 4.4
		global_position.y += 0.06
	else:
		cc_applied = _apply_stun_and_knockback(Tuning.BOMB_JUMP_SLAM_POLICE_STUN, dir_xz * kb_spd, kb_decel, 4.4)

	if _char_sprite != null:
		_char_sprite.play("hit")
		_char_sprite.trigger_flash(Palette.COIN, 0.92)
	if _flashlight_cone != null and state == State.STUNNED:
		_flashlight_cone.set_alert(false)

	SFX.play("police_hit", -1.5)
	if _apply_damage(slam_dmg, dir_xz):
		return
	if cc_applied:
		FX.spawn_popup(global_position + Vector3(0.0, _height + 0.2, 0.0), "震翻!", false, Palette.COIN)


func on_hit_by_furniture(impact_speed: float, push_dir: Vector3, hit_world_pos: Vector3) -> void:
	if is_dead() or state == State.CAUGHT_PILE or _furn_hit_cooldown > 0.0:
		return
	_furn_hit_cooldown = 0.35

	var dir_xz := Vector3(push_dir.x, 0.0, push_dir.z)
	if dir_xz.length_squared() < 0.0001:
		dir_xz = Vector3(1.0, 0.0, 0.0)
	else:
		dir_xz = dir_xz.normalized()

	var furn_dmg: int = maxi(2, int(roundf(impact_speed * Tuning.POLICE_FURNITURE_DAMAGE_MULT)))
	var kb_v: Vector3 = dir_xz * clampf(impact_speed * 0.72, 3.0, 7.0)
	var cc_applied: bool = false
	if furn_dmg >= hp:
		_knockback_vel = kb_v
	else:
		cc_applied = _apply_stun_and_knockback(Tuning.POLICE_FURNITURE_SMASH_STUN, kb_v, 22.0)

	if _char_sprite != null:
		_char_sprite.play("hit")
		_char_sprite.trigger_flash(Palette.COIN, 0.95)

	SFX.hit("police_hit", HitFeel.HEAVY)
	FX.trigger_hitstop(Tuning.HITSTOP_COLLISION_DURATION)
	FX.add_trauma(Tuning.SHAKE_TRAUMA_COLLISION)
	FX.spawn_sparks(hit_world_pos, dir_xz, 12, Palette.COIN)

	if _apply_damage(furn_dmg, dir_xz):
		return
	if cc_applied:
		FX.spawn_popup(global_position + Vector3(0.0, _height + 0.2, 0.0), "砸晕!", true, Palette.COIN)


func take_vehicle_hit(hit_dir: Vector3, impact_speed: float, damage: int, _vehicle_pos: Vector3) -> void:
	if is_dead() or state == State.CAUGHT_PILE:
		return
	var dir_xz := Vector3(hit_dir.x, 0.0, hit_dir.z)
	dir_xz = dir_xz.normalized() if dir_xz.length_squared() > 0.0001 else Vector3.RIGHT

	var spd_t: float = clampf(
		(impact_speed - Tuning.DRIVE_POLICE_MIN_SPEED) / maxf(Tuning.DRIVE_MAX_SPEED - Tuning.DRIVE_POLICE_MIN_SPEED, 1.0),
		0.0,
		1.0
	)
	var kb_spd: float = lerpf(Tuning.DRIVE_POLICE_KB_SPEED_MIN, Tuning.DRIVE_POLICE_KB_SPEED_MAX, spd_t)
	var up_spd: float = lerpf(Tuning.DRIVE_POLICE_UP_SPEED_MIN, Tuning.DRIVE_POLICE_UP_SPEED_MAX, spd_t)
	var kb_dist: float = lerpf(4.2, 9.5, spd_t)
	var kb_decel: float = (kb_spd * kb_spd) / maxf(2.0 * kb_dist, 0.4)

	# 转着圈撞飞（复用现有击飞 + 纸片人旋转）
	var spin_sign: float = -1.0 if (dir_xz.x < 0.0 or (absf(dir_xz.x) < 0.05 and randf() < 0.5)) else 1.0
	_spin_fly_timer = lerpf(0.65, 1.15, spd_t)
	_spin_fly_angle = 0.0
	_spin_fly_speed = spin_sign * lerpf(TAU * 2.2, TAU * 3.8, spd_t)

	var will_die: bool = damage >= hp
	if will_die:
		_knockback_decel = kb_decel
		_knockback_vel = dir_xz * kb_spd
		velocity.y = up_spd
		global_position.y += 0.10
	else:
		_apply_stun_and_knockback(Tuning.DRIVE_POLICE_STUN, dir_xz * kb_spd, kb_decel, up_spd)

	if _char_sprite != null:
		_char_sprite.play("hit")
		_char_sprite.trigger_flash(Palette.COIN, 0.95)
	if _flashlight_cone != null and state == State.STUNNED:
		_flashlight_cone.set_alert(false)

	SFX.hit("police_hit", HitFeel.HEAVY)
	FX.spawn_sparks(global_position + Vector3(0.0, _height * 0.65, 0.0), dir_xz, 16, Palette.COIN)
	var yelp: String = "哎哟！" if randf() < 0.5 else "卧槽！"
	FX.spawn_popup(global_position + Vector3(0.0, _height + 0.42, 0.0), yelp, true, Palette.COIN)

	if _apply_damage(damage, dir_xz):
		return

	if is_instance_valid(_player):
		_search_target = _player.global_position
		Investigation.report_player_position(_player.global_position)


func _apply_damage(amount: int, hit_dir: Vector3, attacker_pos: Vector3 = Vector3.ZERO, is_ranged: bool = false) -> bool:
	if state == State.DYING or amount <= 0:
		return state == State.DYING
	# 倒地状态下受到任何伤害即刻补刀击杀
	if state == State.DOWNED:
		FX.spawn_popup(global_position + Vector3(0.0, _height + 0.35, 0.0), "补刀!", true, Palette.COIN)
		_die(hit_dir)
		return true
	var final_amt: int = amount
	if _dox_stun_left <= 0.0 and _dox_vuln_left > 0.0:
		final_amt = maxi(1, int(roundf(float(amount) * Tuning.MEME_DOX_DAMAGE_MULT)))
	if _nailong_mode == "milk":
		_nailong_hurt_timer = 0.24
		_set_nailong_sticker_tex("misc/naijing_hurt")
	if elite_trait == "护盾" and hit_dir.dot(_facing_dir) < 0.0:
		final_amt = maxi(1, roundi(final_amt * Tuning.ELITE_BLOCK))
	if is_instance_valid(troop_behavior):
		var tb_mult: float = troop_behavior.get_incoming_damage_mult(hit_dir, attacker_pos, is_ranged)
		if not is_equal_approx(tb_mult, 1.0):
			final_amt = maxi(1, int(roundf(float(final_amt) * tb_mult)))
		troop_behavior.on_cop_damaged(hit_dir)
		if state == State.DYING:
			return true
	hp_lost.emit(mini(hp, final_amt))
	hp = maxi(0, hp - final_amt)
	_refresh_hp_bar()
	if hp <= 0:
		if _should_enter_downed():
			_enter_downed(hit_dir)
			return false
		_die(hit_dir)
		return true
	return false


func _should_enter_downed() -> bool:
	if tier == PoliceTiers.Tier.MEDIC or _is_dog:
		return false
	if is_instance_valid(troop_behavior) and troop_behavior.sniper_on_rooftop:
		return false
	if force_downed_roll >= 0.0:
		return force_downed_roll < Tuning.TROOP_DOWNED_CHANCE
	return randf() < Tuning.TROOP_DOWNED_CHANCE


var _kill_sfx_played: bool = false # 击杀音每个警察只播一次（倒地后补刀不再重复）


func _enter_downed(hit_dir: Vector3) -> void:
	if not _kill_sfx_played:
		SFX.play("police_kill", 0.0, randf_range(0.95, 1.05)) # 倒地也算打倒，播击杀音
	_kill_sfx_played = true
	if state == State.DYING or state == State.DOWNED:
		return
	state = State.DOWNED
	_downed_timer = Tuning.TROOP_DOWNED_DURATION
	_carried_by_medic = false
	_downed_tilt_sign = -1.0 if (hit_dir.x < 0.0 or (absf(hit_dir.x) < 0.05 and randf() < 0.5)) else 1.0
	_knockback_vel = Vector3.ZERO
	_windup_timer = 0.0
	_swat_aim_timer = 0.0
	if is_instance_valid(troop_behavior):
		troop_behavior.on_cop_killed_or_downed()
	if is_instance_valid(_nav_agent):
		_nav_agent.avoidance_enabled = false
	if _flashlight_cone != null:
		_flashlight_cone.visible = false
	if _laser_mesh != null:
		_laser_mesh.visible = false
	if _telegraph_line != null:
		_telegraph_line.visible = false
	if _hp_bar_root != null:
		_hp_bar_root.visible = false
	if _char_sprite != null:
		_char_sprite.set_windup_telegraph(false, false)
		_char_sprite.set_super_armor(false)
		_char_sprite.set_extra_tilt(_downed_tilt_sign * deg_to_rad(82.0))
		_char_sprite.set_squashed_flat(true)
		_char_sprite.set_face("spiral")
		_char_sprite.play("idle")
	FX.spawn_popup(global_position + Vector3(0.0, _height + 0.25, 0.0), "倒地! 可补刀", false, Palette.WARNING_AMBER)


func _die(hit_dir: Vector3) -> void:
	if state == State.DYING:
		return
	state = State.DYING
	_death_elapsed = 0.0
	if not _kill_sfx_played:
		SFX.play("police_kill", 0.0, randf_range(0.95, 1.05)) # 击杀奖励音（用户选的 K2）
	_kill_sfx_played = true
	_death_tilt_sign = -1.0 if (hit_dir.x < 0.0 or (absf(hit_dir.x) < 0.05 and randf() < 0.5)) else 1.0

	if is_instance_valid(troop_behavior):
		troop_behavior.on_cop_killed_or_downed()
	_carried_by_medic = false
	collision_layer = 0
	collision_mask = 0
	if is_instance_valid(_nav_agent):
		_nav_agent.avoidance_enabled = false
	if _flashlight_cone != null:
		_flashlight_cone.visible = false
	if _laser_mesh != null:
		_laser_mesh.visible = false
	if _telegraph_line != null:
		_telegraph_line.visible = false
	if is_in_group(&"muscle_dogs"):
		remove_from_group(&"muscle_dogs")
	if _baton_pivot != null:
		_baton_pivot.visible = false
	if _gun_pivot != null:
		_gun_pivot.visible = false
	if _shield_pivot != null:
		_shield_pivot.visible = false
	if _status_root != null:
		_status_root.visible = false
	if _hp_bar_root != null:
		_hp_bar_root.visible = false
	if _char_sprite != null:
		_char_sprite.set_windup_telegraph(false, false)
		_char_sprite.set_super_armor(false)
		_char_sprite.set_redraw_interval(0.02)
		_char_sprite.play("hit")
		_char_sprite.set_face("melt")
		_char_sprite.trigger_flash(Palette.COIN, 0.85)
	_super_armor_timer = 0.0
	_stun_timestamps.clear()

	var death_pos: Vector3 = global_position
	if _burn_timer > 0.0 and _burn_spread_on_death and is_inside_tree():
		_spread_fire_on_death(death_pos)
	RunState.record_police_kill(_tier_key)
	Investigation.add_kill_progress(_tier_key)
	_spawn_death_drops(death_pos, hit_dir)
	if is_instance_valid(_player) and _player.has_method("get_meme_runtime"):
		var mr: Node = _player.call("get_meme_runtime") as Node
		if is_instance_valid(mr) and mr.has_method("on_police_killed"):
			mr.call("on_police_killed", death_pos)

	FX.spawn_sparks(death_pos + Vector3(0.0, _height * 0.55, 0.0), Vector3.UP, 16, Palette.COIN)
	if _burn_double_cash and _burn_timer > 0.0:
		FX.spawn_popup(death_pos + Vector3(0.0, _height + 0.25, 0.0), "烤全街 ×2!", true, Palette.WEAPON_EVOLVED_GOLD)
	else:
		FX.spawn_popup(death_pos + Vector3(0.0, _height + 0.2, 0.0), "击倒!", false, Palette.COIN)
	killed.emit(self, tier, death_pos)


func _spread_fire_on_death(origin: Vector3) -> void:
	FX.spawn_fire_puff(origin + Vector3(0.0, 0.7, 0.0), 1.4)
	for p_v: Variant in get_tree().get_nodes_in_group(&"police"):
		if not is_instance_valid(p_v) or not (p_v is Police) or p_v == self:
			continue
		var other_cop: Police = p_v as Police
		if other_cop.is_dead():
			continue
		if other_cop.global_position.distance_squared_to(origin) <= 2.8 * 2.8:
			other_cop.apply_burn(_burn_dmg, Tuning.WEAPON_FLAME_BURN_DURATION * 0.85, _burn_double_cash, false, _burn_weapon_id)
	for b_v: Variant in get_tree().get_nodes_in_group(&"breakables"):
		if not is_instance_valid(b_v) or not (b_v is Node3D):
			continue
		var b3d: Node3D = b_v as Node3D
		if b3d.global_position.distance_squared_to(origin) <= 2.8 * 2.8 and b3d.has_method("ignite_fire"):
			b3d.call("ignite_fire", Tuning.WEAPON_FLAME_BURN_DURATION, _burn_dmg, Tuning.WEAPON_FLAME_SPREAD_RADIUS, _burn_double_cash)


func _spawn_death_drops(origin: Vector3, hit_dir: Vector3) -> void:
	var base_ang: float = atan2(hit_dir.z, hit_dir.x)
	var drop_origin: Vector3 = origin + Vector3(0.0, 0.65, 0.0)

	# 1. 掉落现金（肌肉狗掉一堆金币 + 1 个食物；高阶警察掉 2 份，低阶掉 1 份，烤全街进化双倍钱）
	var cash_mult: int = 2 if (_burn_double_cash and _burn_timer > 0.0) else 1
	if not elite_trait.is_empty():
		cash_mult *= Tuning.ELITE_CASH
	if _is_muscle_dog:
		var coin_cnt: int = Tuning.MUSCLE_DOG_CASH_BUNDLES
		var per_c: int = maxi(20, (_kill_cash * cash_mult) / coin_cnt)
		for ci: int in range(coin_cnt):
			var c_ang: float = base_ang + TAU * (float(ci) / float(coin_cnt)) + randf_range(-0.25, 0.25)
			var c_vel := Vector3(cos(c_ang) * randf_range(2.2, 4.4), randf_range(3.6, 5.2), sin(c_ang) * randf_range(2.2, 4.4))
			FX.spawn_pickup_item(drop_origin, PickupItem.KIND_CASH, c_vel, per_c)
		# 肌肉狗额外掉 1 个食物（鸡腿/面包/奶酪）
		var f_ang: float = randf_range(0.0, TAU)
		var f_vel := Vector3(cos(f_ang) * 2.4, 4.2, sin(f_ang) * 2.4)
		FX.spawn_food(drop_origin + Vector3(0.0, 0.2, 0.0), randi() % 3, f_vel, Vector3(randf_range(-5.0, 5.0), randf_range(-5.0, 5.0), randf_range(-5.0, 5.0)))
	else:
		var cash_bundles: int = 2 if tier >= PoliceTiers.Tier.SWAT else 1
		var per_bundle: int = maxi(10, (_kill_cash * cash_mult) / cash_bundles)
		for i: int in range(cash_bundles):
			var ang: float = base_ang + deg_to_rad(randf_range(-135.0, 135.0)) + float(i) * 1.8
			var vel := Vector3(cos(ang) * randf_range(1.8, 3.6), randf_range(3.2, 4.6), sin(ang) * randf_range(1.8, 3.6))
			FX.spawn_pickup_item(drop_origin, PickupItem.KIND_CASH, vel, per_bundle)

	# 2. 卡牌碎片（掉率高于砸家具，吃磁铁掉率倍率）
	var shard_mult: float = RunState.build.get_shard_drop_rate_mult() if RunState.build != null else 1.0
	var shard_eff: float = Tuning.POLICE_SHARD_DROP_CHANCE * shard_mult
	var shard_cnt: int = int(floorf(shard_eff))
	if randf() < (shard_eff - float(shard_cnt)):
		shard_cnt += 1
	for s_i: int in range(shard_cnt):
		var arc_id: int = ArcanaDefs.roll_kill_arcana(Tuning.ARC_KILL_JUSTICE_SHARE)
		var s_ang: float = base_ang + deg_to_rad(randf_range(-140.0, 140.0)) + float(s_i) * 1.3
		var s_vel := Vector3(cos(s_ang) * randf_range(2.2, 4.2), randf_range(3.4, 5.0), sin(s_ang) * randf_range(2.2, 4.2))
		FX.spawn_card_shard(drop_origin, arc_id, s_vel)

	# 3. 小概率掉补给：急救包（回 20 血）或炸弹（+1）
	if randf() < Tuning.POLICE_MEDKIT_DROP_CHANCE:
		var m_ang: float = randf_range(0.0, TAU)
		var m_vel := Vector3(cos(m_ang) * randf_range(1.8, 3.4), randf_range(3.5, 4.8), sin(m_ang) * randf_range(1.8, 3.4))
		FX.spawn_pickup_item(drop_origin, PickupItem.KIND_MEDKIT, m_vel)
	elif randf() < Tuning.POLICE_BOMB_DROP_CHANCE:
		var b_ang: float = randf_range(0.0, TAU)
		var b_vel := Vector3(cos(b_ang) * randf_range(1.8, 3.4), randf_range(3.5, 4.8), sin(b_ang) * randf_range(1.8, 3.4))
		FX.spawn_pickup_item(drop_origin, PickupItem.KIND_BOMB, b_vel)


func enter_caught_pile(target_pos: Vector3, pile_index: int) -> void:
	if state == State.DYING:
		return
	state = State.CAUGHT_PILE
	collision_layer = 0
	collision_mask = 0
	velocity = Vector3.ZERO
	_knockback_vel = Vector3.ZERO
	if _hp_bar_root != null:
		_hp_bar_root.visible = false
	if is_instance_valid(_nav_agent):
		_nav_agent.avoidance_enabled = false
	if _flashlight_cone != null:
		_flashlight_cone.visible = false
	if _laser_mesh != null:
		_laser_mesh.visible = false
	if _telegraph_line != null:
		_telegraph_line.visible = false
	if _stun_stars_root != null:
		_stun_stars_root.visible = false
	if _status_label != null:
		_status_label.text = "!"
		_status_label.visible = true

	_pile_start_pos = global_position
	var angle: float = float(pile_index) * 1.45 + randf_range(-0.25, 0.25)
	var offset_r: float = minf(0.18 + float(pile_index) * 0.08, 0.48)
	_pile_end_pos = Vector3(
		target_pos.x + cos(angle) * offset_r,
		0.14 + float(pile_index) * 0.22,
		target_pos.z + sin(angle) * offset_r
	)
	_pile_arc_height = 1.25 + float(pile_index % 3) * 0.35
	_pile_tilt_rad = deg_to_rad(randf_range(22.0, 54.0) * (-1.0 if pile_index % 2 == 0 else 1.0))
	_pile_elapsed_real = 0.0
	_pile_duration_real = 0.40 + float(mini(pile_index, 4)) * 0.07
	_last_real_usec = Time.get_ticks_usec()


func _on_noise_made(amount: float, world_pos: Vector3) -> void:
	if state == State.DYING or state == State.CAUGHT_PILE or state == State.STUNNED or state == State.EAT_FOOD or state == State.DOG_TRANSFORM:
		return
	if state == State.CHASE or state == State.WINDUP or state == State.ATTACK_RECOVER or state == State.SWAT_AIM or state == State.SWAT_RELOAD or state == State.PATROL_NET_AIM or state == State.SWAT_MOLOTOV_WINDUP or state == State.DOG_POUNCE_WINDUP or state == State.DOG_POUNCE_LEAP:
		return
	if is_building_guard and not _is_within_guard_leash(world_pos, 2.0):
		return
	if amount >= 6.0:
		_search_target = world_pos
		state = State.SEARCH
		_search_pause_timer = 0.0


func _on_location_locked_changed(locked: bool) -> void:
	if is_building_guard:
		return
	if locked and state in [State.PATROL, State.SEARCH]:
		state = State.CHASE


func _on_player_dash_started(dash_dir: Vector3) -> void:
	# 平衡 3：警犬预判扑咬（Lv.5+ 或肌肉狗 / 强制解锁）—— 玩家 6m 内冲刺时 0.30s 红眼伏低后扑向落点
	if not _is_dog or is_dead() or RunState.run_ended:
		return
	if not (state in [State.CHASE, State.SEARCH, State.PATROL, State.ATTACK_RECOVER]):
		return
	if _dog_pounce_cd > 0.0:
		return
	if Investigation.wanted_level < Tuning.DOG_POUNCE_UNLOCK_LV and not _abilities_force_unlocked and not _is_muscle_dog:
		return
	if not is_instance_valid(_player):
		return
	if _player.has_method("is_airborne") and bool(_player.call("is_airborne")):
		return
	var d_xz: float = Vector2(_player.global_position.x - global_position.x, _player.global_position.z - global_position.z).length()
	if d_xz > Tuning.DOG_POUNCE_TRIGGER_DIST:
		return

	var flat_dir := Vector3(dash_dir.x, 0.0, dash_dir.z)
	flat_dir = flat_dir.normalized() if flat_dir.length_squared() > 0.001 else Vector3.FORWARD
	var dash_dist: float = float(_player.call("get_current_dash_distance")) if _player.has_method("get_current_dash_distance") else Tuning.PLAYER_DASH_DISTANCE
	var pred: Vector3 = _player.global_position + flat_dir * (dash_dist * 0.85)
	pred.x = clampf(pred.x, -Tuning.CITY_HALF_WIDTH + 1.5, Tuning.CITY_HALF_WIDTH - 1.5)
	pred.z = clampf(pred.z, -Tuning.CITY_HALF_DEPTH + 1.5, Tuning.CITY_HALF_DEPTH - 1.5)
	pred.y = FX.sample_ground_y(pred, global_position.y)

	_dog_pounce_target = pred
	_dog_pounce_windup_timer = Tuning.DOG_POUNCE_WINDUP_SEC
	_dog_pounce_leap_timer = 0.0
	_dog_pounce_hit_done = false
	state = State.DOG_POUNCE_WINDUP
	_set_facing_dir(_dog_pounce_target - global_position)
	if _char_sprite != null:
		_char_sprite.set_dog_red_eyes(true)
		_char_sprite.set_dog_crouch(true)
		_char_sprite.trigger_flash(Palette.DOG_POUNCE_RED_EYE, 0.85)
	SFX.play("dog_bark", 0.5, 1.16)
	SFX.play("enemy_windup", -1.5)
	_update_ground_telegraph_line(global_position, _dog_pounce_target, Palette.DOG_POUNCE_RED_EYE, 1.15)
	dog_pounce_telegraphed.emit(self, _dog_pounce_target)


func _on_nav_velocity_computed(safe_velocity: Vector3) -> void:
	_safe_nav_velocity = Vector3(safe_velocity.x, 0.0, safe_velocity.z)
	_has_safe_nav_velocity = true


func _process(delta: float) -> void:
	var now_usec: int = Time.get_ticks_usec()
	var real_dt: float = clampf(float(now_usec - _last_real_usec) / 1_000_000.0, 0.0, 0.1)
	_last_real_usec = now_usec

	if state == State.DYING:
		_death_elapsed += delta
		var dur: float = maxf(Tuning.POLICE_DEATH_FADE_DURATION, 0.2)
		var dp: float = clampf(_death_elapsed / dur, 0.0, 1.0)
		_knockback_vel = _knockback_vel.move_toward(Vector3.ZERO, 20.0 * delta)
		global_position += Vector3(_knockback_vel.x, 0.0, _knockback_vel.z) * delta
		if velocity.y > 0.0 or global_position.y > FX.sample_ground_y(global_position, Tuning.BLOCK_ROAD_Y) + 0.04:
			velocity.y -= 16.0 * delta
			global_position.y += velocity.y * delta
			var gy_air: float = FX.sample_ground_y(global_position, Tuning.BLOCK_ROAD_Y)
			if global_position.y <= gy_air:
				global_position.y = gy_air
				velocity.y = 0.0
		else:
			var gy: float = FX.sample_ground_y(global_position, Tuning.BLOCK_ROAD_Y)
			global_position.y = lerpf(global_position.y, gy, clampf(delta * 14.0, 0.0, 1.0))
		if _char_sprite != null:
			if _spin_fly_timer > 0.0:
				_spin_fly_timer = maxf(0.0, _spin_fly_timer - delta)
				_spin_fly_angle += _spin_fly_speed * delta
				_char_sprite.set_extra_tilt(_spin_fly_angle)
			else:
				var fall_p: float = clampf(dp / 0.28, 0.0, 1.0)
				_char_sprite.set_extra_tilt(_death_tilt_sign * deg_to_rad(86.0) * fall_p)
				_char_sprite.set_squashed_flat(fall_p > 0.6)
			var fade_alpha: float = clampf(1.0 - maxf(0.0, (dp - 0.35) / 0.65), 0.0, 1.0)
			_char_sprite.set_opacity(fade_alpha)
			_char_sprite.play("idle")
		if dp >= 1.0:
			queue_free()
		return

	if state == State.CAUGHT_PILE:
		_pile_elapsed_real += real_dt
		var p: float = clampf(_pile_elapsed_real / maxf(_pile_duration_real, 0.05), 0.0, 1.0)
		var pos: Vector3 = _pile_start_pos.lerp(_pile_end_pos, p)
		pos.y += sin(p * PI) * _pile_arc_height
		global_position = pos
		if _char_sprite != null:
			_char_sprite.set_extra_tilt(_pile_tilt_rad * p)
			_char_sprite.set_face("tired")
			_char_sprite.play("run" if p < 1.0 else "idle")
		return

	# 头顶状态图标更新与眩晕星星旋转
	if _spin_fly_timer > 0.0 and _char_sprite != null:
		_spin_fly_timer = maxf(0.0, _spin_fly_timer - delta)
		if _spin_fly_timer > 0.0:
			_spin_fly_angle += _spin_fly_speed * delta
			_char_sprite.set_extra_tilt(_spin_fly_angle)
		else:
			_char_sprite.set_extra_tilt(0.0)
	_update_status_visuals(delta)
	_update_taser_visuals()
	_update_swat_and_shield_visuals(delta)

	# 保安手电筒光锥旋转与墙壁裁剪刷新
	if _flashlight_cone != null:
		var yaw: float = atan2(_facing_dir.x, _facing_dir.z)
		_flashlight_cone.rotation.y = yaw
		_cone_rebuild_timer -= delta
		if _cone_rebuild_timer <= 0.0:
			_cone_rebuild_timer = 0.08
			_flashlight_cone.rebuild_mesh(true)


func _physics_process(delta: float) -> void:
	if FX.is_out(global_position, 0.0): # 被打飞到墙外的也拉回来，不然谁也够不着谁
		global_position = FX.keep_in(global_position, 1.0)
	if (_has_shield or shield_down > 0.0) and not is_dead():
		tick_shield(delta)
	if _nailong_ally_tick(delta):
		return
	var sage_time_scale: float = Tuning.TEXTBOOK_GIFT_TIME_MULT if Time.get_ticks_msec() < int(get_meta("sage_slow_until", 0)) else 1.0
	delta *= sage_time_scale
	if state == State.CAUGHT_PILE or state == State.DYING:
		return
	if state == State.DOWNED:
		if not _carried_by_medic:
			_downed_timer -= delta
			var gy_d: float = FX.sample_ground_y(global_position, Tuning.BLOCK_ROAD_Y)
			global_position.y = lerpf(global_position.y, gy_d, clampf(delta * 14.0, 0.0, 1.0))
			if _downed_timer <= 0.0:
				_die(Vector3.DOWN)
		if _char_sprite != null:
			_char_sprite.set_extra_tilt(_downed_tilt_sign * deg_to_rad(82.0))
			_char_sprite.set_face("spiral")
			_char_sprite.play("idle")
		return
	# 远离玩家的建筑守卫休眠省帧率
	if is_building_guard and is_instance_valid(_player):
		var d_far: float = Vector2(_player.global_position.x - global_position.x, _player.global_position.z - global_position.z).length()
		if d_far > 52.0 and state == State.PATROL:
			return

	_alive_time += delta
	if _just_spotted_timer > 0.0:
		_just_spotted_timer = maxf(0.0, _just_spotted_timer - delta)
	_textbook_check_timer -= delta
	if _textbook_check_timer <= 0.0:
		_textbook_check_timer = 0.5
		_textbook_boss_present = _has_active_textbook_boss()
	if _super_armor_timer > 0.0:
		_super_armor_timer = maxf(0.0, _super_armor_timer - delta)
	if _bowling_timer > 0.0:
		_bowling_timer = maxf(0.0, _bowling_timer - delta)
		if _bowling_timer <= 0.0 or state != State.STUNNED:
			_bowling_timer = 0.0
			_bowling_hit_ids.clear()
	if _attack_cooldown > 0.0:
		_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	if _swat_shot_cd > 0.0:
		_swat_shot_cd = maxf(0.0, _swat_shot_cd - delta)
	if _net_cd > 0.0:
		_net_cd = maxf(0.0, _net_cd - delta)
	if _molotov_cd > 0.0:
		_molotov_cd = maxf(0.0, _molotov_cd - delta)
	if _dog_pounce_cd > 0.0:
		_dog_pounce_cd = maxf(0.0, _dog_pounce_cd - delta)
	if _furn_hit_cooldown > 0.0:
		_furn_hit_cooldown = maxf(0.0, _furn_hit_cooldown - delta)
	if _bark_timer > 0.0:
		_bark_timer = maxf(0.0, _bark_timer - delta)
	if _pin_timer > 0.0:
		_pin_timer = maxf(0.0, _pin_timer - delta)
		_knockback_vel = Vector3.ZERO
	if _meme_slow_timer > 0.0:
		_meme_slow_timer = maxf(0.0, _meme_slow_timer - delta)
		if _meme_slow_timer <= 0.0:
			_meme_slow_mult = 1.0
	if _meme_label_timer > 0.0:
		_meme_label_timer = maxf(0.0, _meme_label_timer - delta)
		if _meme_label_timer <= 0.0:
			_meme_label_text = ""
	if _dox_stun_left > 0.0:
		_dox_stun_left = maxf(0.0, _dox_stun_left - delta)
	elif _dox_vuln_left > 0.0:
		_dox_vuln_left = maxf(0.0, _dox_vuln_left - delta)
		if _dox_vuln_left <= 0.0:
			_dox_name = ""
	if _bento_lock_timer > 0.0:
		_bento_lock_timer = maxf(0.0, _bento_lock_timer - delta)
		velocity = Vector3(0.0, velocity.y if not is_on_floor() else 0.0, 0.0)
		if not is_on_floor():
			velocity.y -= 16.0 * delta
		move_and_slide()
		_update_sprite_anim(0.0)
		if _char_sprite != null:
			_char_sprite.set_windup_telegraph(false, false)
		return

	# M4-3 流血与燃烧持续掉血结算
	if _bleed_timer > 0.0:
		_bleed_timer = maxf(0.0, _bleed_timer - delta)
		_bleed_tick_timer -= delta
		if _bleed_tick_timer <= 0.0:
			_bleed_tick_timer = Tuning.WEAPON_BAT_BLEED_TICK
			FX.spawn_sparks(global_position + Vector3(0.0, 0.95, 0.0), Vector3.UP, 5, Palette.WEAPON_BLEED_RED)
			var b_dealt: int = mini(hp, _bleed_dmg)
			if RunState.build != null and b_dealt > 0:
				RunState.build.record_weapon_damage(_bleed_weapon_id, b_dealt)
			if _apply_damage(_bleed_dmg, Vector3.UP):
				return

	if _burn_timer > 0.0:
		_burn_timer = maxf(0.0, _burn_timer - delta)
		_burn_tick_timer -= delta
		if _burn_tick_timer <= 0.0:
			_burn_tick_timer = Tuning.WEAPON_FLAME_BURN_TICK
			FX.spawn_fire_puff(global_position + Vector3(0.0, 0.85, 0.0), 0.72)
			if _char_sprite != null:
				_char_sprite.trigger_flash(Palette.EXPLOSION_FIRE, 0.65)
			var f_dealt: int = mini(hp, _burn_dmg)
			if RunState.build != null and f_dealt > 0:
				RunState.build.record_weapon_damage(_burn_weapon_id, f_dealt)
			if _apply_damage(_burn_dmg, Vector3.UP):
				return

	# 1. 警察兵种第一/二批专属行为钩子
	if is_instance_valid(troop_behavior) and troop_behavior.tick_behavior(delta):
		return

	# 1.2 训犬员吹哨增益 & 打倒训犬员后警犬/肌肉狗乱跑 5 秒（随机方向乱窜、不攻击、头顶冒“？”）
	if _is_dog:
		if _dog_whistle_timer > 0.0:
			_dog_whistle_timer = maxf(0.0, _dog_whistle_timer - delta)
			if _dog_whistle_timer <= 0.0 and _char_sprite != null and state != State.DOG_POUNCE_WINDUP and state != State.DOG_POUNCE_LEAP:
				_char_sprite.set_dog_red_eyes(_is_muscle_dog)
		if _dog_confused_timer > 0.0:
			_dog_confused_timer = maxf(0.0, _dog_confused_timer - delta)
			_dog_confused_turn_cd -= delta
			if _dog_confused_turn_cd <= 0.0:
				_dog_confused_turn_cd = randf_range(0.55, 1.15)
				var ang_c: float = randf() * TAU
				_dog_confused_dir = Vector3(cos(ang_c), 0.0, sin(ang_c))
			if _telegraph_line != null:
				_telegraph_line.visible = false
			var run_v: Vector3 = _dog_confused_dir * (_base_speed * 0.92)
			_set_facing_dir(_dog_confused_dir)
			var vy_c: float = 0.0 if is_on_floor() else (velocity.y - 16.0 * delta)
			velocity = Vector3(run_v.x, vy_c, run_v.z)
			move_and_slide()
			_update_sprite_anim(run_v.length())
			if _dog_confused_timer <= 0.0:
				state = State.CHASE
			return

	# 1.5 警犬低频嗅探地面未拾取掉落（食物 / 金币 / 卡牌碎片，吃满 3 个变身肌肉狗；变身后不再贪吃）
	if _is_dog and not _is_muscle_dog and state in [State.PATROL, State.SEARCH, State.CHASE]:
		_food_scan_timer -= delta
		if _food_scan_timer <= 0.0:
			_food_scan_timer = Tuning.DOG_DROP_SCAN_INTERVAL
			var found_drop: Node3D = _find_nearby_dog_drop()
			if found_drop != null:
				_food_target = found_drop
				_eat_timer = 0.0
				state = State.EAT_FOOD
				SFX.play("dog_bark", -2.0)

	# 2. 视觉检测（眩晕、吃掉落、变身和扑咬期间不做常规视野刷新）
	var sees_player: bool = false
	if state in [State.PATROL, State.SEARCH, State.CHASE, State.ATTACK_RECOVER] and is_instance_valid(_player) and not RunState.run_ended:
		_sight_check_timer -= delta
		if _sight_check_timer <= 0.0:
			var dt_step: float = 0.08
			_sight_check_timer = dt_step
			sees_player = _check_can_see_player()
			if _flashlight_cone != null:
				_flashlight_cone.set_alert(sees_player)
			if sees_player:
				_lost_sight_timer = Tuning.POLICE_LOST_SIGHT_GRACE
				_search_target = _player.global_position
				Investigation.report_player_seen(_player.global_position, _sight_progress_rate, dt_step)
				if state == State.PATROL or state == State.SEARCH:
					state = State.CHASE
					_just_spotted_timer = 0.6
					if _is_dog and _bark_timer <= 0.0:
						SFX.play("dog_bark")
						_bark_timer = 3.5

	if not is_building_guard and Investigation.is_player_globally_tracked() and state in [State.PATROL, State.SEARCH]:
		state = State.CHASE
	elif is_building_guard and state == State.CHASE and is_instance_valid(_player):
		if not _is_within_guard_leash(global_position, 1.5) or not _is_within_guard_leash(_player.global_position, 3.0):
			state = State.SEARCH
			_search_target = guard_home_pos
			_search_pause_timer = 0.0

	# 3. 状态机驱动移动与动作
	var desired_horiz_vel := Vector3.ZERO
	var using_nav: bool = false

	match state:
		State.STUNNED:
			_stun_timer -= delta
			_knockback_vel = _knockback_vel.move_toward(Vector3.ZERO, _knockback_decel * delta)
			desired_horiz_vel = _knockback_vel
			if _stun_timer <= 0.0:
				_knockback_vel = Vector3.ZERO
				if Investigation.is_player_globally_tracked() or _lost_sight_timer > 0.0:
					state = State.CHASE
				else:
					state = State.SEARCH

		State.SWAT_AIM:
			if not is_instance_valid(_player) or RunState.run_ended:
				if _laser_mesh != null:
					_laser_mesh.visible = false
				state = State.PATROL
			else:
				_face_player()
				_swat_aim_timer -= delta
				_update_swat_laser_beam()
				if _swat_aim_timer <= 0.0:
					_fire_swat_bullet()

		State.SWAT_RELOAD:
			if _laser_mesh != null:
				_laser_mesh.visible = false
			_face_player()
			_swat_reload_timer -= delta
			if _swat_reload_timer <= 0.0:
				_swat_ammo = Tuning.SWAT_MAG_SIZE
				_swat_shot_cd = 0.25
				state = State.CHASE if (Investigation.is_player_globally_tracked() or _lost_sight_timer > 0.0) else State.SEARCH

		State.WINDUP:
			_face_player()
			_windup_timer -= delta
			if _windup_timer <= 0.0:
				_execute_attack()
				state = State.ATTACK_RECOVER
				_recover_timer = 0.18

		State.ATTACK_RECOVER:
			_recover_timer -= delta
			if _recover_timer <= 0.0:
				state = State.CHASE

		State.EAT_FOOD:
			if not is_instance_valid(_food_target) or (_food_target.has_method("is_magnetizing") and bool(_food_target.call("is_magnetizing"))):
				_food_target = null
				state = State.CHASE if Investigation.location_locked else State.SEARCH
			else:
				var f_pos: Vector3 = _food_target.global_position
				var to_food := Vector3(f_pos.x - global_position.x, 0.0, f_pos.z - global_position.z)
				if to_food.length() <= 0.92:
					_set_facing_dir(to_food)
					_eat_timer += delta
					if _eat_timer >= Tuning.DOG_EAT_DROP_DURATION:
						if is_instance_valid(_food_target):
							_food_target.queue_free()
						_food_target = null
						_on_dog_ate_drop()
				else:
					using_nav = true
					var nav_dir: Vector3 = _compute_nav_dir(f_pos, delta)
					desired_horiz_vel = nav_dir * get_current_speed()

		State.PATROL_NET_AIM:
			if not is_instance_valid(_player) or RunState.run_ended:
				if _telegraph_line != null:
					_telegraph_line.visible = false
				state = State.PATROL
			else:
				_net_aim_timer -= delta
				var combat_tn: Node3D = _get_combat_target_node()
				if is_instance_valid(combat_tn) and _net_aim_timer > 0.14:
					var to_n := Vector3(combat_tn.global_position.x - global_position.x, 0.0, combat_tn.global_position.z - global_position.z)
					if to_n.length_squared() > 0.01:
						_net_aim_dir = to_n.normalized()
						_set_facing_dir(_net_aim_dir)
				_update_ground_telegraph_line(global_position, global_position + _net_aim_dir * Tuning.PATROL_NET_MAX_DIST, Palette.NET_LASER_GREEN, 1.35)
				if _net_aim_timer <= 0.0:
					_fire_patrol_net()

		State.SWAT_MOLOTOV_WINDUP:
			if not is_instance_valid(_player) or RunState.run_ended:
				state = State.PATROL
			else:
				_set_facing_dir(_molotov_target_pos - global_position)
				_molotov_windup_timer -= delta
				if _molotov_windup_timer <= 0.0:
					_throw_swat_molotov()

		State.DOG_POUNCE_WINDUP:
			_dog_pounce_windup_timer -= delta
			_set_facing_dir(_dog_pounce_target - global_position)
			_update_ground_telegraph_line(global_position, _dog_pounce_target, Palette.DOG_POUNCE_RED_EYE, 1.15)
			if _dog_pounce_windup_timer <= 0.0:
				if _telegraph_line != null:
					_telegraph_line.visible = false
				if _char_sprite != null:
					_char_sprite.set_dog_crouch(false)
				_dog_pounce_cd = Tuning.DOG_POUNCE_CD
				_dog_pounce_leap_timer = 0.0
				velocity.y = 3.2
				state = State.DOG_POUNCE_LEAP
				SFX.play("dog_bark", 1.0, 1.25)

		State.DOG_POUNCE_LEAP:
			_dog_pounce_leap_timer += delta
			var to_land := Vector3(_dog_pounce_target.x - global_position.x, 0.0, _dog_pounce_target.z - global_position.z)
			var d_land: float = to_land.length()
			var leap_dir: Vector3 = (to_land / d_land) if d_land > 0.05 else _facing_dir
			_set_facing_dir(leap_dir)
			desired_horiz_vel = leap_dir * Tuning.DOG_POUNCE_SPEED
			if not _dog_pounce_hit_done and is_instance_valid(_player) and not RunState.run_ended:
				var p_air: bool = _player.has_method("is_airborne") and bool(_player.call("is_airborne"))
				if not p_air:
					var d_hit_p: float = Vector2(_player.global_position.x - global_position.x, _player.global_position.z - global_position.z).length()
					if d_hit_p <= _radius + Tuning.PLAYER_RADIUS + 0.55 and absf(_player.global_position.y - global_position.y) <= 1.35:
						_dog_pounce_hit_done = true
						var p_dmg: int = maxi(1, int(roundf(float(_attack_damage) * get_damage_mult())))
						var src_k: String = "muscle_dog" if _is_muscle_dog else "dog_pounce"
						var applied_p: bool = false
						if _player.has_method("take_damage"):
							var r_p: Variant = _player.call("take_damage", p_dmg, global_position, 0.0, _slow_duration, _slow_mult, true, src_k)
							applied_p = (r_p is bool and bool(r_p))
						if applied_p:
							SFX.play("dog_bark", 1.2)
							if _is_muscle_dog and _player.has_method("apply_external_knockback"):
								_player.call("apply_external_knockback", leap_dir, Tuning.MUSCLE_DOG_KNOCKBACK_DIST, 0.28)
							dog_pounce_hit.emit(self)
						if _char_sprite != null:
							_char_sprite.set_dog_red_eyes(_is_muscle_dog)
						state = State.ATTACK_RECOVER
						_recover_timer = 0.30
			if state == State.DOG_POUNCE_LEAP and (d_land <= 0.52 or _dog_pounce_leap_timer >= Tuning.DOG_POUNCE_MAX_LEAP_SEC):
				if _char_sprite != null:
					_char_sprite.set_dog_red_eyes(_is_muscle_dog)
				state = State.ATTACK_RECOVER
				_recover_timer = 0.28

		State.DOG_TRANSFORM:
			_dog_transform_timer -= delta
			var tp: float = 1.0 - clampf(_dog_transform_timer / maxf(Tuning.MUSCLE_DOG_TRANSFORM_SEC, 0.1), 0.0, 1.0)
			var cur_sc: float = lerpf(1.0, Tuning.MUSCLE_DOG_SCALE, tp) + sin(tp * PI * 6.0) * 0.08
			scale = Vector3.ONE * cur_sc
			if _char_sprite != null:
				_char_sprite.set_extra_tilt(sin(tp * TAU * 7.0) * deg_to_rad(9.0))
			if _dog_transform_timer <= 0.0:
				_finish_muscle_dog_transform()

		State.CHASE:
			var combat_target: Node3D = _get_combat_target_node()
			if not is_instance_valid(combat_target) or RunState.run_ended:
				state = State.PATROL
			else:
				var targeting_decoy: bool = (combat_target != _player)
				var p_pos: Vector3 = combat_target.global_position
				var to_p := Vector3(p_pos.x - global_position.x, 0.0, p_pos.z - global_position.z)
				var dist_p: float = to_p.length()

				if not targeting_decoy and not Investigation.is_player_globally_tracked():
					_lost_sight_timer -= delta
					if _lost_sight_timer <= 0.0 and dist_p > Tuning.POLICE_CLOSE_DETECT_DIST:
						state = State.SEARCH
						_search_pause_timer = 0.0

				if state == State.CHASE:
					var targeting_pedro: bool = targeting_decoy and combat_target.is_in_group(&"meme_pedro_decoys")
					if targeting_pedro:
						if dist_p > 1.55:
							using_nav = true
							var nav_dir_p: Vector3 = _compute_nav_dir(p_pos, delta)
							desired_horiz_vel = nav_dir_p * get_current_speed()
						else:
							_set_facing_dir(to_p)
					elif _has_gun:
						# 持枪特警：Lv.6+ 每 ~10s 扔燃烧瓶封走位；其余时间保持 6~9m 中距离画 0.6s 红色瞄准线开枪
						var has_los: bool = true if targeting_decoy else _has_clear_shot_los()
						var can_molotov: bool = (Investigation.wanted_level >= Tuning.SWAT_MOLOTOV_UNLOCK_LV or _abilities_force_unlocked) and _molotov_cd <= 0.0 and dist_p >= Tuning.SWAT_MOLOTOV_MIN_DIST and dist_p <= Tuning.SWAT_MOLOTOV_MAX_DIST and has_los
						if can_molotov:
							_start_swat_molotov(combat_target)
						elif _swat_shot_cd <= 0.0 and dist_p <= 12.5 and dist_p >= 1.6 and has_los:
							_start_swat_aim()
						elif dist_p > Tuning.SWAT_PREFERRED_DIST_MAX or not has_los:
							using_nav = true
							var swat_dest: Vector3 = p_pos if (targeting_decoy or Investigation.is_player_globally_tracked() or _lost_sight_timer > 0.0) else _search_target
							var nav_dir: Vector3 = _compute_nav_dir(swat_dest, delta)
							desired_horiz_vel = nav_dir * get_current_speed()
						elif dist_p < Tuning.SWAT_PREFERRED_DIST_MIN - 0.5:
							# 太近时一边面对玩家一边后撤拉回 6~9m 交火距离
							var away_d: Vector3 = (-to_p).normalized() if dist_p > 0.05 else -_facing_dir
							desired_horiz_vel = away_d * (get_current_speed() * 0.72)
							_set_facing_dir(to_p)
						else:
							# 处于 6~9m 理想距离：轻微横向走位并面朝玩家
							var side_s := Vector3(-to_p.z * _flank_sign, 0.0, to_p.x * _flank_sign).normalized()
							desired_horiz_vel = side_s * (get_current_speed() * 0.42)
							_set_facing_dir(to_p)
					else:
						var player_in_air: bool = (not targeting_decoy) and _player.has_method("is_airborne") and bool(_player.call("is_airborne"))
						var player_driving: bool = (not targeting_decoy) and _player.has_method("is_driving") and bool(_player.call("is_driving"))
						var eff_atk_range: float = _attack_range + (1.45 if player_driving else 0.0)
						var atk_los: bool = true if targeting_decoy else _has_clear_attack_los()
						var can_net: bool = (tier == PoliceTiers.Tier.PATROL) and (Investigation.wanted_level >= Tuning.PATROL_NET_UNLOCK_LV or _abilities_force_unlocked) and _net_cd <= 0.0 and not player_in_air and not player_driving and dist_p >= Tuning.PATROL_NET_MIN_DIST and dist_p <= Tuning.PATROL_NET_MAX_DIST and atk_los
						if can_net:
							_start_patrol_net_aim(combat_target)
						elif not player_in_air and dist_p <= eff_atk_range and _attack_cooldown <= 0.0 and atk_los:
							_start_windup()
						else:
							using_nav = true
							var chase_dest: Vector3 = p_pos if (targeting_decoy or Investigation.is_player_globally_tracked() or _lost_sight_timer > 0.0) else _search_target
							# 巡警在中距离略微向玩家侧翼包抄；防暴队排成一排横队压进
							if tier == PoliceTiers.Tier.PATROL and dist_p > 2.3 and dist_p < 9.0:
								var fwd_p: Vector3 = to_p.normalized()
								var side_p := Vector3(-fwd_p.z * _flank_sign, 0.0, fwd_p.x * _flank_sign)
								chase_dest = p_pos + side_p * 1.6
							elif _has_shield and dist_p > 1.8 and dist_p < 14.0:
								var fwd_r: Vector3 = to_p.normalized()
								var right_r := Vector3(-fwd_r.z, 0.0, fwd_r.x)
								chase_dest = p_pos + right_r * (formation_offset * Tuning.RIOT_FORMATION_SPACING) - fwd_r * 0.55
							var nav_dir: Vector3 = _compute_nav_dir(chase_dest, delta)
							desired_horiz_vel = nav_dir * get_current_speed()
							if _has_shield and dist_p <= 6.5:
								# 防暴队靠近时始终举盾正对玩家
								_set_facing_dir(to_p)

		State.SEARCH:
			var to_s := Vector3(_search_target.x - global_position.x, 0.0, _search_target.z - global_position.z)
			if to_s.length() <= 1.15:
				_search_pause_timer += delta
				# 搜索到位后左右张望一下
				var look_ang: float = sin(_search_pause_timer * 3.2) * 0.9
				_facing_dir = Vector3(sin(look_ang), 0.0, cos(look_ang)).normalized()
				if _search_pause_timer >= 1.1:
					_search_pause_timer = 0.0
					_pick_next_patrol_point()
					state = State.PATROL
			else:
				using_nav = true
				var nav_dir: Vector3 = _compute_nav_dir(_search_target, delta)
				desired_horiz_vel = nav_dir * (get_current_speed() * 0.88)

		State.PATROL:
			if _patrol_points.is_empty():
				_patrol_target = Vector3(-5.0, 0.0, 4.0)
			var to_pt := Vector3(_patrol_target.x - global_position.x, 0.0, _patrol_target.z - global_position.z)
			if to_pt.length() <= 1.2:
				_patrol_wait_timer += delta
				if _patrol_wait_timer >= 0.9:
					_patrol_wait_timer = 0.0
					_pick_next_patrol_point()
			else:
				using_nav = true
				var nav_dir: Vector3 = _compute_nav_dir(_patrol_target, delta)
				desired_horiz_vel = nav_dir * (get_current_speed() * 0.72)

	# 4. 避让速度融合（NavigationAgent3D RVO）
	var final_horiz_vel: Vector3 = desired_horiz_vel
	if is_instance_valid(_nav_agent) and _nav_agent.avoidance_enabled:
		_nav_agent.max_speed = get_current_speed()
		if using_nav:
			_nav_agent.set_velocity(desired_horiz_vel)
			if _has_safe_nav_velocity and _safe_nav_velocity.length_squared() > 0.01:
				var blended: Vector3 = desired_horiz_vel * 0.38 + _safe_nav_velocity * 0.62
				var target_spd: float = desired_horiz_vel.length()
				if blended.length_squared() > 0.001:
					final_horiz_vel = blended.normalized() * minf(blended.length(), target_spd)
		else:
			_nav_agent.set_velocity(Vector3.ZERO)

	_nudge_vel = _nudge_vel.move_toward(Vector3.ZERO, _nudge_decel * delta)
	if state != State.STUNNED and _nudge_vel.length_squared() > 0.001:
		final_horiz_vel += _nudge_vel

	var vel_y: float = velocity.y
	if not is_on_floor() or vel_y > 0.0:
		vel_y -= 16.0 * delta
	else:
		vel_y = 0.0

	var pre_move_speed: float = _knockback_vel.length()
	velocity = Vector3(final_horiz_vel.x, vel_y, final_horiz_vel.z)
	velocity *= sage_time_scale
	move_and_slide()
	if global_position.y < -0.35:
		global_position.y = Tuning.BLOCK_ROAD_Y

	# 5. 与家具的物理互动（击退撞碎家具 / 正常走路推开轻家具或绕开重家具）+ 保龄球大师连锁
	_handle_slide_collisions(delta, pre_move_speed)
	if _bowling_timer > 0.0 and state == State.STUNNED and pre_move_speed >= Tuning.DODGE_IRON_T2_MIN_SPEED:
		_check_bowling_police_chain(pre_move_speed)

	# 6. 更新朝向与纸片人动画（防暴队贴近时盾面锁死朝向玩家，特警后撤时同样面朝玩家）
	if using_nav and final_horiz_vel.length_squared() > 0.09:
		var lock_face_player: bool = _has_shield and state == State.CHASE and is_instance_valid(_player) and Vector2(_player.global_position.x - global_position.x, _player.global_position.z - global_position.z).length() <= 6.5
		if not lock_face_player:
			_set_facing_dir(final_horiz_vel)
	_update_sprite_anim(final_horiz_vel.length())
	if _char_sprite != null:
		_char_sprite.set_windup_telegraph((state == State.WINDUP or state == State.DOG_POUNCE_WINDUP) and not _has_gun, _has_taser)
		_char_sprite.set_super_armor(_super_armor_timer > 0.0)
	if _telegraph_line != null and state != State.PATROL_NET_AIM and state != State.DOG_POUNCE_WINDUP:
		_telegraph_line.visible = false


func _handle_slide_collisions(delta: float, knockback_speed: float) -> void:
	var count: int = get_slide_collision_count()
	for i: int in range(count):
		var col: KinematicCollision3D = get_slide_collision(i)
		var collider: Object = col.get_collider()
		if collider == null:
			continue
		if collider is Node and (collider as Node).is_in_group(&"player") and collider.has_method("on_police_contact"):
			collider.call("on_police_contact", global_position)
			continue
		if not (collider is RigidBody3D):
			continue
		var rb: RigidBody3D = collider as RigidBody3D

		# 情况 A：被击退的警察高速撞到家具 -> 家具掉血，警察眩晕延长；铁肩 T2 保龄球大师时家具必碎 + 额外 3 伤 + 0.5s 眩晕
		if state == State.STUNNED and collider is Breakable and _furn_hit_cooldown <= 0.0:
			var b: Breakable = collider as Breakable
			if not b.is_broken() and knockback_speed >= Tuning.BREAKABLE_COLLISION_SPEED_THRESHOLD:
				_furn_hit_cooldown = 0.28
				var is_bowling: bool = _bowling_timer > 0.0 and RunState.build != null and RunState.build.has_dodge_node("iron_t2")
				var dmg: int = b.max_hp if is_bowling else maxi(1, int(floorf(knockback_speed / maxf(Tuning.BREAKABLE_COLLISION_DAMAGE_DIVISOR, 0.5))))
				var knock_dir: Vector3 = _knockback_vel.normalized() if _knockback_vel.length_squared() > 0.01 else -col.get_normal()
				knock_dir.y = 0.0
				if knock_dir.length_squared() > 0.001:
					knock_dir = knock_dir.normalized()
				else:
					knock_dir = Vector3.RIGHT
				b.take_hit(dmg, knock_dir, col.get_position(), true)
				if not b.freeze and b.mass <= Tuning.POLICE_PUSH_MAX_MASS * 2.0:
					b.sleeping = false
					b.apply_central_impulse(knock_dir * (knockback_speed * 0.7))
				if is_bowling:
					var chain_dmg: int = RunState.build.compute_attack_damage(Tuning.DODGE_IRON_T2_CHAIN_DAMAGE)
					if not is_super_armored():
						_stun_timer += Tuning.DODGE_IRON_T2_STUN_EXTEND
					_knockback_vel *= 0.45
					FX.spawn_sparks(col.get_position(), knock_dir, 14, Palette.DODGE_BRANCH_IRON)
					FX.spawn_popup(global_position + Vector3(0.0, _height + 0.25, 0.0), "保龄球撞碎!", true, Palette.DODGE_BRANCH_IRON)
					RunState.build.notify_dodge_node_triggered("iron_t2", global_position)
					if _apply_damage(chain_dmg, knock_dir):
						if is_instance_valid(_bowling_source_player) and _bowling_source_player.has_method("record_dash_kill"):
							_bowling_source_player.call("record_dash_kill")
						return
				elif not is_super_armored():
					_stun_timer += Tuning.POLICE_FURNITURE_STUN_EXTEND
					_knockback_vel *= 0.35
					FX.spawn_popup(global_position + Vector3(0.0, _height + 0.15, 0.0), "撞晕!", false, Palette.COIN)
				continue

		# 情况 B：正常走路碰到轻家具 -> 施力推开；太重推不动（如保险柜）则触发侧移绕开
		if state != State.STUNNED and not rb.freeze:
			if rb.mass <= Tuning.POLICE_PUSH_MAX_MASS:
				var push_dir: Vector3 = -col.get_normal()
				push_dir.y = 0.0
				if push_dir.length_squared() > 0.001:
					push_dir = push_dir.normalized()
					rb.sleeping = false
					rb.apply_central_impulse(push_dir * (Tuning.POLICE_PUSH_IMPULSE * delta))
			else:
				if _strafe_timer <= 0.0:
					_strafe_timer = 0.45
					_strafe_sign = -_strafe_sign


func _check_bowling_police_chain(cur_kb_speed: float) -> void:
	if is_dead() or RunState.build == null or not RunState.build.has_dodge_node("iron_t2"):
		return
	var chain_dmg: int = RunState.build.compute_attack_damage(Tuning.DODGE_IRON_T2_CHAIN_DAMAGE)
	var kb_dir: Vector3 = _knockback_vel.normalized() if _knockback_vel.length_squared() > 0.01 else Vector3.RIGHT
	for p_v: Variant in get_tree().get_nodes_in_group(&"police").duplicate():
		if is_dead():
			return
		if not is_instance_valid(p_v) or not (p_v is Police) or p_v == self:
			continue
		var other: Police = p_v as Police
		if other.is_dead() or other.is_in_caught_pile():
			continue
		var oid: int = other.get_instance_id()
		if _bowling_hit_ids.has(oid):
			continue
		var d_xz: float = Vector2(other.global_position.x - global_position.x, other.global_position.z - global_position.z).length()
		if d_xz > _radius + other._radius + 0.32:
			continue

		_bowling_hit_ids[oid] = true
		var out_d := Vector3(other.global_position.x - global_position.x, 0.0, other.global_position.z - global_position.z)
		out_d = out_d.normalized() if out_d.length_squared() > 0.001 else kb_dir
		var transfer_spd: float = maxf(cur_kb_speed * 0.82, 7.5)
		var other_was_alive: bool = not other.is_dead()
		other.take_player_hit(out_d, global_position, 2.2, transfer_spd, Tuning.DODGE_IRON_T2_STUN_EXTEND + 0.6, chain_dmg)
		if is_instance_valid(other) and not other.is_dead():
			other.enable_bowling(Tuning.DODGE_IRON_T2_WINDOW * 0.75, _bowling_source_player, _bowling_hit_ids)
		elif other_was_alive and is_instance_valid(_bowling_source_player) and _bowling_source_player.has_method("record_dash_kill"):
			_bowling_source_player.call("record_dash_kill")

		if not is_super_armored():
			_stun_timer += Tuning.DODGE_IRON_T2_STUN_EXTEND
		FX.spawn_sparks((global_position + other.global_position) * 0.5 + Vector3(0.0, 0.9, 0.0), out_d, 16, Palette.DODGE_BRANCH_IRON)
		FX.spawn_popup(other.global_position + Vector3(0.0, other._height + 0.35, 0.0), "保龄球连锁!", true, Palette.DODGE_BRANCH_IRON)
		RunState.build.notify_dodge_node_triggered("iron_t2", other.global_position)

		if _apply_damage(chain_dmg, -out_d):
			if is_instance_valid(_bowling_source_player) and _bowling_source_player.has_method("record_dash_kill"):
				_bowling_source_player.call("record_dash_kill")
			return


func _start_windup() -> void:
	state = State.WINDUP
	_windup_timer = _attack_windup_max
	_face_player()
	SFX.play("enemy_windup", -2.0)
	if _char_sprite != null:
		_char_sprite.set_windup_telegraph(true, _has_taser)
		if _has_taser:
			_char_sprite.trigger_flash(Palette.TASER_GLOW, 0.85)
		else:
			_char_sprite.trigger_flash(Palette.TELEGRAPH_RED, 0.90)
	if _has_taser:
		FX.spawn_sparks(global_position + Vector3(0.0, 1.35, 0.0), _facing_dir, 8, Palette.TASER_GLOW)
	elif _is_dog:
		SFX.play("dog_bark", -1.0)
	windup_started.emit(self)


func _execute_attack() -> void:
	_attack_cooldown = _attack_cooldown_max
	if RunState.run_ended:
		return

	# 幻影 T2：若 5m 内存在替身草人，近战攻击打向替身
	var decoy: Node3D = _find_active_decoy()
	if decoy != null:
		var to_dec := Vector3(decoy.global_position.x - global_position.x, 0.0, decoy.global_position.z - global_position.z)
		if to_dec.length() <= Tuning.POLICE_ATTACK_HIT_REACH + 0.25:
			if _char_sprite != null:
				_char_sprite.play("swing")
			if decoy.has_method("take_damage"):
				var d_dmg: int = maxi(1, int(roundf(float(_attack_damage) * _damage_mult)))
				decoy.call("take_damage", d_dmg)
			return

	if not is_instance_valid(_player):
		return
	# 空中不能被警察抓到或打中
	if _player.has_method("is_airborne") and bool(_player.call("is_airborne")):
		return
	if absf(_player.global_position.y - global_position.y) > 1.35:
		return

	var to_p := Vector3(_player.global_position.x - global_position.x, 0.0, _player.global_position.z - global_position.z)
	var player_driving_hit: bool = _player.has_method("is_driving") and bool(_player.call("is_driving"))
	var eff_hit_reach: float = Tuning.POLICE_ATTACK_HIT_REACH + (1.65 if player_driving_hit else 0.0)
	if to_p.length() > eff_hit_reach:
		# 玩家在前摇期间成功躲开了
		SFX.play("whoosh", Tuning.SFX_WHOOSH_OFFSET_DB)
		return
	if not _has_clear_attack_los():
		return

	if _char_sprite != null:
		_char_sprite.play("swing")

	if _has_taser:
		SFX.play("taser")
		FX.spawn_sparks(_player.global_position + Vector3(0.0, 1.0, 0.0), to_p.normalized(), 14, Palette.TASER_GLOW)
	elif _is_dog:
		SFX.play("dog_bark")

	if _player.has_method("take_damage"):
		var dmg_mult: float = get_damage_mult()
		var final_dmg: int = maxi(1, int(roundf(float(_attack_damage) * dmg_mult)))
		var src_key: String = "muscle_dog" if _is_muscle_dog else _tier_key
		var applied: Variant = _player.call("take_damage", final_dmg, global_position, _paralyze_duration, _slow_duration, _slow_mult, true, src_key)
		if _is_muscle_dog and applied is bool and bool(applied) and _player.has_method("apply_external_knockback"):
			var kb_d: Vector3 = to_p.normalized() if to_p.length_squared() > 0.001 else _facing_dir
			_player.call("apply_external_knockback", kb_d, Tuning.MUSCLE_DOG_KNOCKBACK_DIST, 0.28)


func _check_can_see_player() -> bool:
	if not is_instance_valid(_player) or Investigation.player_hidden:
		return false
	var world: World3D = get_world_3d()
	if world == null:
		return false
	var space_state: PhysicsDirectSpaceState3D = world.direct_space_state
	var eye_pos: Vector3 = global_position + Vector3(0.0, minf(_height * 0.72, 1.25), 0.0)
	var target_pos: Vector3 = _player.global_position + Vector3(0.0, 1.0, 0.0)
	var flat_dist: float = Vector2(target_pos.x - eye_pos.x, target_pos.z - eye_pos.z).length()

	# 近距离 360 度直接察觉（不被墙挡）
	if flat_dist <= Tuning.POLICE_CLOSE_DETECT_DIST:
		return VisionCone3D.has_line_of_sight(space_state, eye_pos, target_pos, 1)

	return VisionCone3D.can_see_target(space_state, eye_pos, _facing_dir, target_pos, _sight_range, _sight_half_rad, 1)


func lose_player() -> void:
	# 隐士：眼睁睁看着人没了，丢下追击回去搜
	_lost_sight_timer = 0.0
	_just_spotted_timer = 0.0
	if state == State.CHASE or state == State.ATTACK_RECOVER:
		state = State.SEARCH
		if _char_sprite != null and randf() < 0.5:
			FX.spawn_popup(global_position + Vector3(0.0, _height + 0.3, 0.0), "人呢？", false, Palette.ARCANA_HERMIT)


func _has_clear_attack_los() -> bool:
	if not is_instance_valid(_player) or Investigation.player_hidden:
		return false
	var world: World3D = get_world_3d()
	if world == null:
		return true
	var from_p: Vector3 = global_position + Vector3(0.0, 0.85, 0.0)
	var to_p: Vector3 = _player.global_position + Vector3(0.0, 0.85, 0.0)
	return VisionCone3D.has_line_of_sight(world.direct_space_state, from_p, to_p, 1)


func _has_clear_shot_los() -> bool:
	if not is_instance_valid(_player) or Investigation.player_hidden:
		return false
	var world: World3D = get_world_3d()
	if world == null:
		return true
	var from_p: Vector3 = global_position + Vector3(0.0, 1.05, 0.0)
	var to_p: Vector3 = _player.global_position + Vector3(0.0, 1.0, 0.0)
	return VisionCone3D.has_line_of_sight(world.direct_space_state, from_p, to_p, 1)


func _start_swat_aim() -> void:
	state = State.SWAT_AIM
	_swat_aim_timer = Tuning.SWAT_AIM_DURATION
	_face_player()
	_update_swat_laser_beam()
	swat_aim_started.emit(self)


func _update_swat_laser_beam() -> void:
	var combat_t: Node3D = _get_combat_target_node()
	if _laser_mesh == null or _laser_mat == null or not _laser_mesh.is_inside_tree() or not is_instance_valid(combat_t):
		return
	var muzzle_pos: Vector3 = _gun_muzzle.global_position if is_instance_valid(_gun_muzzle) else (global_position + Vector3(0.0, 1.05, 0.0) + _facing_dir * 0.55)
	var target_pt: Vector3 = combat_t.global_position + Vector3(0.0, 1.0, 0.0)
	var world: World3D = get_world_3d()
	if world != null and muzzle_pos.distance_squared_to(target_pt) > 0.01:
		var q := PhysicsRayQueryParameters3D.create(muzzle_pos, target_pt, 1)
		q.collide_with_areas = false
		q.collide_with_bodies = true
		var hit: Dictionary = world.direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			target_pt = hit["position"] as Vector3

	var diff: Vector3 = target_pt - muzzle_pos
	var dist: float = diff.length()
	if dist < 0.1:
		_laser_mesh.visible = false
		return

	var progress: float = 1.0 - clampf(_swat_aim_timer / maxf(Tuning.SWAT_AIM_DURATION, 0.05), 0.0, 1.0)
	var mid: Vector3 = (muzzle_pos + target_pt) * 0.5
	var dir: Vector3 = diff / dist
	var up_ref: Vector3 = Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.96 else Vector3.RIGHT
	_laser_mesh.visible = true
	_laser_mesh.global_position = mid
	_laser_mesh.look_at(target_pt, up_ref)
	var pulse: float = 1.0 + (0.35 * sin(float(Time.get_ticks_msec()) * 0.09) if progress > 0.72 else 0.0)
	var thick: float = lerpf(0.65, 1.45, progress) * pulse
	_laser_mesh.scale = Vector3(thick, thick, dist)
	var alpha: float = lerpf(0.35, 0.98, progress)
	_laser_mat.albedo_color = Color(Palette.SWAT_LASER_RED.r, Palette.SWAT_LASER_RED.g, Palette.SWAT_LASER_RED.b, alpha)
	_laser_mat.emission_energy_multiplier = lerpf(1.6, 6.8, progress)


func _fire_swat_bullet() -> void:
	if _laser_mesh != null:
		_laser_mesh.visible = false
	var muzzle_pos: Vector3 = _gun_muzzle.global_position if is_instance_valid(_gun_muzzle) else (global_position + Vector3(0.0, 1.05, 0.0) + _facing_dir * 0.55)
	var aim_dir: Vector3 = _facing_dir
	var combat_t: Node3D = _get_combat_target_node()
	if is_instance_valid(combat_t):
		var to_p: Vector3 = (combat_t.global_position + Vector3(0.0, 1.0, 0.0)) - muzzle_pos
		to_p.y = clampf(to_p.y, -0.35, 0.35)
		if to_p.length_squared() > 0.001:
			aim_dir = to_p.normalized()

	var vfx_layer: Node3D = FX.get_vfx_layer()
	var parent_3d: Node3D = vfx_layer if is_instance_valid(vfx_layer) else get_parent() as Node3D
	if is_instance_valid(parent_3d):
		var bullet: PoliceProjectile = ProjectileScript.new() as PoliceProjectile
		bullet.name = "SwatBullet_%d" % Time.get_ticks_msec()
		parent_3d.add_child(bullet)
		bullet.setup_bullet(muzzle_pos, aim_dir, Tuning.BULLET_SPEED, self, false)

	SFX.play("gunshot")
	FX.spawn_sparks(muzzle_pos, aim_dir, 9, Palette.BULLET_ENEMY_TRAIL)
	if _char_sprite != null:
		_char_sprite.play("swing")

	_swat_ammo -= 1
	if _swat_ammo <= 0:
		state = State.SWAT_RELOAD
		_swat_reload_timer = Tuning.SWAT_RELOAD_DURATION
	else:
		_swat_shot_cd = Tuning.SWAT_SHOT_INTERVAL
		state = State.CHASE


func _update_swat_and_shield_visuals(delta: float) -> void:
	var yaw: float = atan2(_facing_dir.x, _facing_dir.z)
	if _gun_pivot != null:
		_gun_pivot.rotation.y = yaw
		if state == State.SWAT_RELOAD:
			_gun_pivot.rotation.x = 0.55
		elif state == State.SWAT_AIM:
			_gun_pivot.rotation.x = 0.0
		else:
			_gun_pivot.rotation.x = 0.15
	if _laser_mesh != null and state != State.SWAT_AIM:
		_laser_mesh.visible = false

	if _shield_pivot != null:
		if _shield_block_recoil > 0.0:
			_shield_block_recoil = maxf(0.0, _shield_block_recoil - delta * 6.0)
		_shield_pivot.rotation.y = yaw + (0.85 if state == State.STUNNED else 0.0)
		_shield_pivot.rotation.x = -0.25 if state == State.STUNNED else (-0.18 * _shield_block_recoil)
		_shield_pivot.position = Vector3(0.0, 0.92, 0.0) - _facing_dir * (0.14 * _shield_block_recoil)


func _find_nearby_dog_drop() -> Node3D:
	# 警犬低频扫描地上未拾取的食物、金币、卡牌碎片（吃满 3 个变身肌肉狗；场上已有 2 只肌肉狗时仅嗅探普通食物）
	var best: Node3D = null
	var best_d2: float = Tuning.POLICE_DOG_FOOD_RANGE * Tuning.POLICE_DOG_FOOD_RANGE
	var groups: Array[StringName] = [&"food"]
	if not _is_muscle_dog:
		var muscle_cnt: int = get_tree().get_nodes_in_group(&"muscle_dogs").size()
		if muscle_cnt < Tuning.MUSCLE_DOG_MAX_COUNT:
			groups.append(&"cash_pickups")
			groups.append(&"card_shards")
	for grp: StringName in groups:
		for node: Node in get_tree().get_nodes_in_group(grp):
			if not is_instance_valid(node) or not (node is Node3D):
				continue
			if node.has_method("is_magnetizing") and bool(node.call("is_magnetizing")):
				continue
			var fn: Node3D = node as Node3D
			var dx: float = fn.global_position.x - global_position.x
			var dz: float = fn.global_position.z - global_position.z
			var d2: float = dx * dx + dz * dz
			if d2 < best_d2:
				best_d2 = d2
				best = fn
	return best


func _on_dog_ate_drop() -> void:
	_dog_eaten_count += 1
	var muscle_cnt: int = get_tree().get_nodes_in_group(&"muscle_dogs").size()
	if not _is_muscle_dog and _dog_eaten_count >= Tuning.MUSCLE_DOG_EAT_THRESHOLD and muscle_cnt < Tuning.MUSCLE_DOG_MAX_COUNT:
		state = State.DOG_TRANSFORM
		_dog_transform_timer = Tuning.MUSCLE_DOG_TRANSFORM_SEC
		if _char_sprite != null:
			_char_sprite.set_dog_red_eyes(true)
			_char_sprite.trigger_flash(Palette.MUSCLE_DOG_VEIN, 0.95)
		SFX.play("muscle_dog_roar", 1.8)
		FX.add_trauma(0.28)
		FX.spawn_sparks(global_position + Vector3(0.0, 0.65, 0.0), Vector3.UP, 22, Palette.MUSCLE_DOG_VEIN)
		FX.spawn_popup(global_position + Vector3(0.0, _height + 0.45, 0.0), "咆哮变身!!", true, Palette.MUSCLE_DOG_VEIN)
		return
	if not _is_muscle_dog:
		FX.spawn_popup(global_position + Vector3(0.0, _height + 0.25, 0.0), "吃掉了! (%d/%d)" % [_dog_eaten_count, Tuning.MUSCLE_DOG_EAT_THRESHOLD], false, Palette.FOOD_BREAD)
	state = State.CHASE if Investigation.location_locked else State.SEARCH


func _finish_muscle_dog_transform() -> void:
	_is_muscle_dog = true
	_tier_key = "muscle_dog"
	add_to_group(&"muscle_dogs")
	scale = Vector3.ONE * Tuning.MUSCLE_DOG_SCALE
	max_hp = maxi(int(roundf(float(max_hp) * Tuning.MUSCLE_DOG_HP_MULT)), 12)
	hp = max_hp
	_attack_damage = maxi(int(roundf(float(_attack_damage) * Tuning.MUSCLE_DOG_DMG_MULT)), 8)
	_kill_cash = Tuning.MUSCLE_DOG_KILL_CASH
	if _char_sprite != null:
		_char_sprite.set_extra_tilt(0.0)
		_char_sprite.set_muscle_dog(true)
		_char_sprite.set_dog_red_eyes(true)
		_char_sprite.trigger_flash(Palette.MUSCLE_DOG_VEIN, 0.95)
	_refresh_hp_bar()
	FX.spawn_landing_ring(global_position, 2.6)
	FX.spawn_sparks(global_position + Vector3(0.0, 0.9, 0.0), Vector3.UP, 28, Palette.MUSCLE_DOG_VEIN)
	FX.add_trauma(0.36)
	FX.spawn_popup(global_position + Vector3(0.0, _height * Tuning.MUSCLE_DOG_SCALE + 0.35, 0.0), "★ 肌肉狗诞生!! ★", true, Palette.MUSCLE_DOG_VEIN)
	dog_transformed_muscle.emit(self)
	state = State.CHASE


func _start_patrol_net_aim(target_node: Node3D) -> void:
	state = State.PATROL_NET_AIM
	_net_aim_timer = Tuning.PATROL_NET_WINDUP_SEC
	var to_t := Vector3(target_node.global_position.x - global_position.x, 0.0, target_node.global_position.z - global_position.z)
	_net_aim_dir = to_t.normalized() if to_t.length_squared() > 0.001 else _facing_dir
	_set_facing_dir(_net_aim_dir)
	SFX.play("net_charge", -0.5)
	if _char_sprite != null:
		_char_sprite.trigger_flash(Palette.NET_WARN_YELLOW, 0.85)
	_update_ground_telegraph_line(global_position, global_position + _net_aim_dir * Tuning.PATROL_NET_MAX_DIST, Palette.NET_LASER_GREEN, 1.35)
	patrol_net_aim_started.emit(self)


func _fire_patrol_net() -> void:
	if _telegraph_line != null:
		_telegraph_line.visible = false
	var muzzle: Vector3 = global_position + Vector3(0.0, 1.0, 0.0) + _net_aim_dir * 0.55
	var vfx_layer: Node3D = FX.get_vfx_layer()
	var parent_3d: Node3D = vfx_layer if is_instance_valid(vfx_layer) else get_parent() as Node3D
	var net_proj: PoliceProjectile = null
	if is_instance_valid(parent_3d):
		net_proj = ProjectileScript.new() as PoliceProjectile
		net_proj.name = "PatrolNet_%d" % Time.get_ticks_msec()
		parent_3d.add_child(net_proj)
		net_proj.setup_net(muzzle, _net_aim_dir, Tuning.PATROL_NET_SPEED, self)
	SFX.play("taser", -1.5, 1.25)
	FX.spawn_sparks(muzzle, _net_aim_dir, 10, Palette.NET_LASER_GREEN)
	if _char_sprite != null:
		_char_sprite.play("swing")
	_net_cd = Tuning.PATROL_NET_CD
	patrol_net_fired.emit(self, net_proj)
	state = State.CHASE


func _start_swat_molotov(target_node: Node3D) -> void:
	state = State.SWAT_MOLOTOV_WINDUP
	_molotov_windup_timer = Tuning.SWAT_MOLOTOV_THROW_WINDUP
	var target_vel := Vector3.ZERO
	if target_node is CharacterBody3D:
		var cb: CharacterBody3D = target_node as CharacterBody3D
		target_vel = Vector3(cb.velocity.x, 0.0, cb.velocity.z)
	var lead: Vector3 = target_vel * Tuning.SWAT_MOLOTOV_LEAD_SEC
	if lead.length() > 3.8:
		lead = lead.normalized() * 3.8
	var pred: Vector3 = target_node.global_position + lead
	pred.x = clampf(pred.x, -Tuning.CITY_HALF_WIDTH + 1.5, Tuning.CITY_HALF_WIDTH - 1.5)
	pred.z = clampf(pred.z, -Tuning.CITY_HALF_DEPTH + 1.5, Tuning.CITY_HALF_DEPTH - 1.5)
	pred.y = FX.sample_ground_y(pred, 0.0)
	_molotov_target_pos = pred
	_set_facing_dir(_molotov_target_pos - global_position)
	SFX.play("enemy_windup", -1.2)
	if _char_sprite != null:
		_char_sprite.trigger_flash(Palette.MOLOTOV_WARN_ORANGE, 0.90)


func _throw_swat_molotov() -> void:
	var vfx_layer: Node3D = FX.get_vfx_layer()
	var parent_3d: Node3D = vfx_layer if is_instance_valid(vfx_layer) else get_parent() as Node3D
	if is_instance_valid(parent_3d):
		var haz: MolotovHazard = MolotovHazardScript.new() as MolotovHazard
		haz.name = "SwatMolotov_%d" % Time.get_ticks_msec()
		parent_3d.add_child(haz)
		haz.setup(global_position + Vector3(0.0, 1.35, 0.0), _molotov_target_pos, _player, get_damage_mult())
	SFX.play("molotov_throw", 0.5)
	if _char_sprite != null:
		_char_sprite.play("swing")
	_molotov_cd = Tuning.SWAT_MOLOTOV_CD * randf_range(0.92, 1.08)
	swat_molotov_thrown.emit(self, _molotov_target_pos)
	state = State.CHASE


func _update_ground_telegraph_line(from_pos: Vector3, to_pos: Vector3, col: Color, width_mult: float = 1.0) -> void:
	if _telegraph_line == null or _telegraph_line_mat == null or not _telegraph_line.is_inside_tree():
		return
	var gy: float = FX.sample_ground_y(from_pos, from_pos.y) + 0.06
	var a := Vector3(from_pos.x, gy, from_pos.z)
	var b := Vector3(to_pos.x, gy, to_pos.z)
	var diff: Vector3 = b - a
	var dist: float = diff.length()
	if dist < 0.15:
		_telegraph_line.visible = false
		return
	_telegraph_line.visible = true
	_telegraph_line.global_position = (a + b) * 0.5
	_telegraph_line.look_at(b, Vector3.UP)
	_telegraph_line.scale = Vector3(width_mult * 0.6, 1.0, dist)
	_telegraph_line_mat.albedo_color = Color(col.r, col.g, col.b, 0.55)
	_telegraph_line_mat.emission = col
	_telegraph_line_mat.emission_energy_multiplier = 0.5


func _pick_next_patrol_point() -> void:
	if _patrol_points.is_empty():
		_patrol_target = Vector3(-5.0, 0.0, 4.0)
		return
	_patrol_target = _patrol_points[randi() % _patrol_points.size()]


func _compute_nav_dir(dest: Vector3, delta: float) -> Vector3:
	var desired_dir := Vector3.ZERO
	if is_instance_valid(_nav_agent):
		var nav_map: RID = _nav_agent.get_navigation_map()
		if nav_map.is_valid() and NavigationServer3D.map_get_iteration_id(nav_map) > 0:
			_nav_refresh_timer -= delta
			if _nav_refresh_timer <= 0.0 or dest.distance_squared_to(_last_nav_dest) > 0.30:
				_nav_agent.target_position = dest
				_last_nav_dest = dest
				_nav_refresh_timer = randf_range(0.28, 0.42)
			if not _nav_agent.is_navigation_finished():
				var next_pt: Vector3 = _nav_agent.get_next_path_position()
				var to_next := Vector3(next_pt.x - global_position.x, 0.0, next_pt.z - global_position.z)
				if to_next.length_squared() > 0.0025:
					desired_dir = to_next.normalized()

	if desired_dir.length_squared() < 0.001:
		var fallback := Vector3(dest.x - global_position.x, 0.0, dest.z - global_position.z)
		if fallback.length_squared() > 0.0025:
			desired_dir = fallback.normalized()

	# 卡顿检测（遇到推不动的重物自动侧移绕开）
	_stuck_timer += delta
	if _stuck_timer >= 0.75:
		if global_position.distance_to(_last_pos_check) < 0.22:
			_strafe_timer = 0.48
			_strafe_sign = -_strafe_sign
		_last_pos_check = global_position
		_stuck_timer = 0.0

	if _strafe_timer > 0.0 and desired_dir.length_squared() > 0.001:
		_strafe_timer = maxf(0.0, _strafe_timer - delta)
		var side := Vector3(-desired_dir.z * _strafe_sign, 0.0, desired_dir.x * _strafe_sign)
		desired_dir = (desired_dir * 0.35 + side * 0.92).normalized()

	return desired_dir


func _face_player() -> void:
	var combat_t: Node3D = _get_combat_target_node()
	if not is_instance_valid(combat_t):
		return
	var to_p := Vector3(combat_t.global_position.x - global_position.x, 0.0, combat_t.global_position.z - global_position.z)
	_set_facing_dir(to_p)


func _set_facing_dir(dir_xz: Vector3) -> void:
	var flat := Vector3(dir_xz.x, 0.0, dir_xz.z)
	if flat.length_squared() > 0.0004:
		_facing_dir = flat.normalized()


func _tier_art_from_tier(t: int) -> String:
	match t:
		PoliceTiers.Tier.GUARD:
			return "guard"
		PoliceTiers.Tier.PATROL:
			return "patrol"
		PoliceTiers.Tier.SWAT:
			return "swat"
		PoliceTiers.Tier.RIOT:
			return "riot"
		PoliceTiers.Tier.DOG:
			return "mdog" if _is_muscle_dog else "dog"
		PoliceTiers.Tier.MOTO:
			return "moto"
		PoliceTiers.Tier.RAM:
			return "ram"
		PoliceTiers.Tier.SNIPER:
			return "sniper"
		PoliceTiers.Tier.MEDIC:
			return "medic"
		PoliceTiers.Tier.BOMBTECH:
			return "bombtech"
		PoliceTiers.Tier.PLAIN:
			return "plain"
		PoliceTiers.Tier.TICKET:
			return "ticket"
		PoliceTiers.Tier.GAS:
			return "gas"
		PoliceTiers.Tier.HANDLER:
			return "handler"
	return "guard"


func _has_active_textbook_boss() -> bool:
	if not is_inside_tree():
		return false
	for tb: Node in get_tree().get_nodes_in_group(&"textbook_boss"):
		if is_instance_valid(tb):
			if tb.has_method("is_defeated") and bool(tb.call("is_defeated")):
				continue
			return true
	return false


func _update_sprite_anim(move_speed: float) -> void:
	if _char_sprite == null:
		return
	if _is_dog:
		if absf(_facing_dir.x) > 0.08:
			_char_sprite.set_facing(CharacterSprite.Facing.RIGHT if _facing_dir.x > 0.0 else CharacterSprite.Facing.LEFT)
	else:
		if absf(_facing_dir.x) > absf(_facing_dir.z):
			_char_sprite.set_facing(CharacterSprite.Facing.RIGHT if _facing_dir.x > 0.0 else CharacterSprite.Facing.LEFT)
		else:
			_char_sprite.set_facing(CharacterSprite.Facing.FRONT if _facing_dir.z >= 0.0 else CharacterSprite.Facing.BACK)

	_char_sprite.set_move_speed(move_speed)

	if state == State.EAT_FOOD and move_speed < 0.25:
		_char_sprite.play("eat")
	elif state == State.WINDUP or state == State.SWAT_AIM or state == State.PATROL_NET_AIM or state == State.SWAT_MOLOTOV_WINDUP or state == State.DOG_POUNCE_WINDUP or state == State.DOG_TRANSFORM:
		_char_sprite.play("windup")
	elif state == State.DOG_POUNCE_LEAP:
		_char_sprite.play("leap")
	elif state == State.STUNNED:
		_char_sprite.play("stunned")
	elif state == State.SWAT_RELOAD:
		_char_sprite.play("idle")
	elif _is_dog and not _is_muscle_dog and _just_spotted_timer > 0.0 and move_speed < 0.5:
		_char_sprite.play("alert")
	else:
		_char_sprite.play("run" if move_speed > 0.3 else "idle")

	_update_sprite_face(move_speed)
	if _nailong_mode == "milk" and is_instance_valid(_nailong_sticker):
		_update_nailong_sticker(move_speed)


func _update_sprite_face(move_speed: float) -> void:
	if _char_sprite == null or _is_dog:
		return
	if state == State.DYING:
		_char_sprite.set_face("melt")
	elif has_meta("nailong_milk"):
		_char_sprite.set_face("yum")
	elif _nailong_mode == "ally":
		_char_sprite.set_face("salute")
	elif state == State.CAUGHT_PILE:
		_char_sprite.set_face("tired")
	elif state == State.STUNNED:
		_char_sprite.set_face("tired" if _pin_timer > 0.0 else "spiral")
	elif state == State.EAT_FOOD:
		_char_sprite.set_face("yum")
	elif state == State.WINDUP or state == State.SWAT_AIM or state == State.PATROL_NET_AIM or state == State.SWAT_MOLOTOV_WINDUP or state == State.DOG_POUNCE_WINDUP:
		_char_sprite.set_face("rage")
	elif state == State.ATTACK_RECOVER or state == State.SWAT_RELOAD:
		_char_sprite.set_face("exhale")
	elif _just_spotted_timer > 0.0:
		_char_sprite.set_face("staring")
	elif state == State.CHASE:
		_char_sprite.set_face("huff" if (move_speed >= _base_speed * 0.90 and move_speed >= 3.0) else "angry")
	elif state == State.SEARCH:
		_char_sprite.set_face("nerd" if _textbook_boss_present else "suspicious")
	else:
		_char_sprite.set_face("nerd" if _textbook_boss_present else "calm")


func _update_taser_visuals() -> void:
	if _baton_pivot == null or _baton_tip_mat == null:
		return
	var yaw: float = atan2(_facing_dir.x, _facing_dir.z)
	_baton_pivot.rotation.y = yaw
	if state == State.WINDUP:
		# 高举电棍并剧烈闪蓝光
		var p: float = 1.0 - (_windup_timer / maxf(_attack_windup_max, 0.01))
		_baton_pivot.position.y = lerpf(1.0, 1.55, clampf(p * 1.4, 0.0, 1.0))
		_baton_pivot.rotation.x = -0.75
		var blink: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.055)
		_baton_tip_mat.emission_energy_multiplier = 2.6 + blink * 3.4
	else:
		_baton_pivot.position.y = 1.0
		_baton_pivot.rotation.x = 0.0
		_baton_tip_mat.emission_energy_multiplier = 0.45


func _update_status_visuals(delta: float) -> void:
	if _status_label == null or _stun_stars_root == null:
		return

	# 23 号：67 餐厅领域内头顶显示盒饭图标
	if _bento_lock_timer > 0.0:
		_stun_stars_root.visible = false
		_status_label.visible = true
		_status_label.text = "盒饭!"
		_status_label.modulate = Color(1.0, 0.96, 0.45)
		_status_label.scale = Vector3(1.45, 1.45, 1.45)
		return

	# 6/17/21 号：自定义头顶梗卡提示（HUH? / 土味名字 / ?）
	if _meme_label_timer > 0.0 and not _meme_label_text.is_empty():
		_stun_stars_root.visible = false
		_status_label.visible = true
		_status_label.text = _meme_label_text
		_status_label.modulate = _meme_label_color
		_status_label.scale = Vector3(1.35, 1.35, 1.35)
		return

	# 17 号：开盒破防后 4 秒易伤阶段，头顶持续标出土味名字与 ×2
	if _dox_stun_left <= 0.0 and _dox_vuln_left > 0.0 and not _dox_name.is_empty():
		_stun_stars_root.visible = false
		_status_label.visible = true
		_status_label.text = "%s ×2" % _dox_name
		_status_label.modulate = Color(1.0, 0.35, 0.25)
		_status_label.scale = Vector3(1.22, 1.22, 1.22)
		return

	if StageRun.active and _hp_bar_root != null and _hp_bar_root.visible and Time.get_ticks_msec() - _hp_bar_ms > 1400:
		_hp_bar_root.visible = false # 血条只在刚挨打时露一下

	if state == State.DOWNED:
		_stun_stars_root.visible = false
		_status_label.visible = not StageRun.active or _carried_by_medic # 躺下了看得出来，不用再写倒计时
		_status_label.text = "担架救援中" if _carried_by_medic else ("倒地 %.1fs" % maxf(_downed_timer, 0.0))
		_status_label.modulate = Color(0.45, 1.0, 0.65) if _carried_by_medic else Palette.WARNING_AMBER
		_status_label.scale = Vector3(1.18, 1.18, 1.18)
		return

	if is_instance_valid(troop_behavior) and troop_behavior.is_plain_disguised():
		_stun_stars_root.visible = false
		_status_label.visible = false
		return

	if _is_dog and _dog_confused_timer > 0.0:
		_stun_stars_root.visible = false
		_status_label.visible = true
		_status_label.text = "?"
		_status_label.modulate = Palette.COIN
		var sc_q: float = 1.35 + 0.15 * sin(float(Time.get_ticks_msec()) * 0.015)
		_status_label.scale = Vector3(sc_q, sc_q, sc_q)
		return

	if _is_dog and _dog_whistle_timer > 0.0:
		_stun_stars_root.visible = false
		_status_label.visible = true
		_status_label.text = "!! 加速"
		_status_label.modulate = Palette.POLICE_ALERT_RED
		_status_label.scale = Vector3(1.30, 1.30, 1.30)
		return

	if is_instance_valid(troop_behavior):
		var custom_st: Dictionary = troop_behavior.get_custom_status_text()
		if not custom_st.is_empty():
			_stun_stars_root.visible = false
			_status_label.visible = true
			_status_label.text = String(custom_st["text"])
			_status_label.modulate = custom_st["color"] as Color
			_status_label.scale = Vector3(1.32, 1.32, 1.32)
			return

	if state == State.STUNNED:
		_status_label.visible = false
		_stun_stars_root.visible = true
		_stun_stars_root.rotation.y += delta * 6.5
		for child: Node in _stun_stars_root.get_children():
			if child is Label3D:
				(child as Label3D).modulate = Palette.COIN
		return

	_stun_stars_root.visible = false
	_status_label.scale = Vector3.ONE
	if StageRun.active and state in [State.CHASE, State.ATTACK_RECOVER, State.SWAT_AIM, State.DOG_POUNCE_LEAP, State.SWAT_RELOAD, State.SEARCH, State.PATROL]:
		_status_label.visible = false # 画中世界里人人都在追，头顶的叹号只留给「马上要出手」的那一个
		return
	match state:
		State.WINDUP:
			_status_label.visible = true
			_status_label.text = "!"
			_status_label.modulate = Palette.TELEGRAPH_RED
			var blink_w: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.045)
			var s_w: float = lerpf(1.45, 1.85, blink_w)
			_status_label.scale = Vector3(s_w, s_w, s_w)
		State.PATROL_NET_AIM:
			_status_label.visible = true
			_status_label.text = "! 网"
			_status_label.modulate = Palette.NET_WARN_YELLOW
			var blink_n: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.055)
			var s_n: float = lerpf(1.45, 1.92, blink_n)
			_status_label.scale = Vector3(s_n, s_n, s_n)
		State.SWAT_MOLOTOV_WINDUP:
			_status_label.visible = true
			_status_label.text = "! 火"
			_status_label.modulate = Palette.MOLOTOV_WARN_ORANGE
			var blink_m: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.05)
			var s_m: float = lerpf(1.45, 1.88, blink_m)
			_status_label.scale = Vector3(s_m, s_m, s_m)
		State.DOG_POUNCE_WINDUP:
			_status_label.visible = true
			_status_label.text = "!!"
			_status_label.modulate = Palette.DOG_POUNCE_RED_EYE
			var blink_d: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.065)
			var s_d: float = lerpf(1.50, 1.95, blink_d)
			_status_label.scale = Vector3(s_d, s_d, s_d)
		State.DOG_TRANSFORM:
			_status_label.visible = true
			_status_label.text = "变身!!"
			_status_label.modulate = Palette.MUSCLE_DOG_VEIN
			var blink_t: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.06)
			var s_t: float = lerpf(1.55, 2.05, blink_t)
			_status_label.scale = Vector3(s_t, s_t, s_t)
		State.CHASE, State.ATTACK_RECOVER, State.SWAT_AIM, State.DOG_POUNCE_LEAP:
			_status_label.visible = true
			_status_label.text = "!"
			_status_label.modulate = Palette.POLICE_ALERT_RED
		State.SWAT_RELOAD:
			_status_label.visible = true
			_status_label.text = "↻ 换弹"
			var blink_r: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.015)
			_status_label.modulate = Palette.POLICE_SWAT_VISOR.lerp(Palette.COIN, blink_r)
		State.SEARCH, State.PATROL:
			_status_label.visible = true
			_status_label.text = "?"
			_status_label.modulate = Palette.COIN
		State.EAT_FOOD:
			_status_label.visible = true
			_status_label.text = "吃"
			_status_label.modulate = Palette.FOOD_BREAD
		_:
			_status_label.visible = false

var _nailong_mode := "normal"
var _nailong_sticker: Sprite3D
var _nailong_owner: Node3D
var _nailong_ally_cd := 0.0
var _nailong_anim_t := 0.0
var _nailong_hurt_timer := 0.0
var _nailong_tex_path := ""
func set_nailong_mode(mode: String, owner_boss: Node3D) -> void:
	if mode == _nailong_mode:
		return
	_nailong_mode = mode
	_nailong_owner = owner_boss
	if mode == "milk":
		set_meta("nailong_milk", true)
		# 用户定：奶警用原来的奶警图（不用 yum 表情）
		if _char_sprite != null:
			_char_sprite.hide()
		if not is_instance_valid(_nailong_sticker):
			_nailong_sticker = NailongVisual.sticker(self, "misc/naijing", Tuning.NAILONG_POLICE_HEIGHT)
			_nailong_tex_path = "misc/naijing"
		_nailong_sticker.show()
		FX.spawn_popup(global_position + Vector3.UP * 2, "奶？", false, Color.GOLD)
	else:
		remove_meta("nailong_milk")
		if _char_sprite != null:
			_char_sprite.show()
		if is_instance_valid(_nailong_sticker):
			_nailong_sticker.hide()
		if mode == "ally":
			if _char_sprite != null:
				_char_sprite.set_face("salute")
			FX.spawn_popup(global_position + Vector3.UP * 2, "兄弟我帮你！", true, Color.GOLD)

func _set_nailong_sticker_tex(path: String) -> void:
	if not is_instance_valid(_nailong_sticker) or _nailong_tex_path == path:
		return
	_nailong_tex_path = path
	NailongVisual.set_texture(_nailong_sticker, path, Tuning.NAILONG_POLICE_HEIGHT)

func _update_nailong_sticker(move_speed: float) -> void:
	var dt: float = get_physics_process_delta_time()
	if _nailong_hurt_timer > 0.0:
		_nailong_hurt_timer = maxf(0.0, _nailong_hurt_timer - dt)
	if absf(_facing_dir.x) > 0.08:
		_nailong_sticker.flip_h = _facing_dir.x < 0.0
	if _nailong_hurt_timer > 0.0 or state == State.STUNNED or state == State.DYING:
		_set_nailong_sticker_tex("misc/naijing_hurt")
	elif state == State.WINDUP or state == State.SWAT_AIM or state == State.PATROL_NET_AIM or state == State.SWAT_MOLOTOV_WINDUP or state == State.DOG_POUNCE_WINDUP:
		_set_nailong_sticker_tex("misc/naijing_windup")
	elif move_speed > 0.25:
		_nailong_anim_t += dt * clampf(move_speed * 2.2, 5.0, 11.0)
		_set_nailong_sticker_tex("misc/naijing_run_%d" % (int(_nailong_anim_t) % 4))
	else:
		_set_nailong_sticker_tex("misc/naijing")

func _nailong_ally_tick(delta: float) -> bool:
	if _nailong_mode != "ally" or is_dead():
		return false
	if not is_instance_valid(_nailong_owner) or _nailong_owner.is_defeated():
		set_nailong_mode("normal", null)
		return false
	var target: Node3D = _nailong_owner
	for relative: Node in get_tree().get_nodes_in_group("nailong_family"):
		if not relative.is_defeated() and relative.global_position.distance_to(global_position) < target.global_position.distance_to(global_position):
			target = relative
	var to_target := target.global_position - global_position
	var flat_target := Vector3(to_target.x, 0.0, to_target.z)
	if flat_target.length_squared() > 0.001:
		_set_facing_dir(flat_target)
	velocity = to_target.normalized() * Tuning.NAILONG_ALLY_SPEED if to_target.length() > Tuning.NAILONG_ALLY_REACH else Vector3.ZERO
	move_and_slide()
	if _char_sprite != null:
		var spd: float = Vector2(velocity.x, velocity.z).length()
		if absf(_facing_dir.x) > 0.08:
			_char_sprite.set_facing(CharacterSprite.Facing.RIGHT if _facing_dir.x > 0.0 else CharacterSprite.Facing.LEFT)
		_char_sprite.set_move_speed(spd)
		_char_sprite.play("run" if spd > 0.3 else "idle")
		if not _is_dog:
			_char_sprite.set_face("salute")
	_nailong_ally_cd -= delta
	if _nailong_ally_cd <= 0 and to_target.length() <= Tuning.NAILONG_ALLY_REACH:
		_nailong_ally_cd = Tuning.NAILONG_ALLY_INTERVAL
		if _char_sprite != null:
			_char_sprite.play("swing")
		target.take_damage(Tuning.NAILONG_ALLY_DAMAGE, to_target.normalized(), target.global_position)
	return true
