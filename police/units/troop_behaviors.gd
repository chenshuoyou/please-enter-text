class_name TroopBehaviors
extends Node

# 警察兵种第一批（6 种）专属行为控制器，作为 Police 的子节点挂载：
# - 摩托警（MOTO）：骑低模摩托 0.6s 轰油门扬尘 -> 直线冲锋（最多 3 次）-> 撞人击飞 / 撞墙撞车人车分离晕 2s 变巡警 -> 原地留可骑摩托
# - 拦路警车掩体巡警（PATROL + roadblock_ctrl）：躲在车后开枪、车后受远程伤害减半、车翻滚或玩家绕后即脱离掩体
# - 破门锤特警（RAM）：举撞门锤蓄力 0.8s + 12m 地面直线预警 -> 直线冲锋 12m 撞穿石膏/木/砖墙 -> 撞混凝土/金属卡墙晕 3s（背伤 ×2）
# - 狙击手（SNIPER）：站楼顶不移动、1.5s 超长细红线 + 屏幕边缘“危”字 -> 高伤慢射速 -> 楼塌摔落晕 2s 变特警
# - 医疗兵（MEDIC）：由 MedicStretcher 驱动，不攻击玩家；单兵失联时慌张避让
# - 拆弹专家（BOMBTECH）：奔向玩家炸弹蹲下拆 1.5s + 头顶进度圈 -> 成功变哑弹飘“搞定 ✌” / 拆中被打立刻引爆飘“专业对口” / 无炸弹慢走无攻击力

signal moto_charge_started(police: Police, charge_idx: int)
signal moto_crashed(police: Police, moto_vehicle: Breakable)
signal moto_dismounted(police: Police, moto_vehicle: Breakable)
signal ram_windup_started(police: Police, dir: Vector3)
signal ram_stuck_in_wall(police: Police)
signal sniper_aim_started(police: Police)
signal sniper_fired(police: Police)
signal sniper_rooftop_fell(police: Police)
signal bombtech_defuse_started(police: Police, bomb: Node3D)
signal bombtech_defuse_succeeded(police: Police)
signal bombtech_defuse_interrupted_boom(police: Police)
# 第二批信号
signal plain_revealed(police: Police, was_hit_early: bool)
signal ticket_applied(police: Police, total_tickets: int)
signal ticket_scooter_dismounted(police: Police)
signal gas_grenade_thrown(police: Police, cloud: TearGasCloud)
signal handler_whistled(police: Police, affected_dogs: int)
signal handler_dogs_confused(police: Police, affected_dogs: int)

const BreakableScript = preload("res://breakables/breakable.gd")
const ProjectileScript = preload("res://police/projectile.gd")
const TearGasCloudScript = preload("res://police/units/tear_gas_cloud.gd")

var cop: Police = null
var player: Node3D = null
var breakables_layer: Node3D = null
var world_ref: Node = null

# --- 摩托警状态 ---
var moto_riding: bool = false
var moto_phase: int = 0 # 0=APPROACH, 1=REV, 2=CHARGE, 3=UTURN
var moto_charges_used: int = 0
var _moto_timer: float = 0.0
var _moto_dust_cd: float = 0.0
var _moto_charge_dir: Vector3 = Vector3(0.0, 0.0, 1.0)
var _moto_charge_dist: float = 0.0
var _moto_hit_player_this_charge: bool = false
var _moto_model_root: Node3D = null
var _moto_siren_phase: float = 0.0
var _moto_siren_red: StandardMaterial3D = null
var _moto_siren_blue: StandardMaterial3D = null
var _moto_pending_convert_patrol: bool = false
var _moto_warn_line: MeshInstance3D = null
var _moto_warn_mat: StandardMaterial3D = null

# --- 拦路警车掩体巡警状态 ---
var roadblock_ctrl: RoadblockCar = null
var roadblock_slot_idx: int = 0
var roadblock_slot_total: int = 2
var _rb_shot_cd: float = 1.0
var _rb_aim_timer: float = 0.0
var _rb_aiming: bool = false

# --- 破门锤特警状态 ---
var ram_phase: int = 0 # 0=CHASE, 1=WINDUP, 2=CHARGE, 3=STUCK, 4=RECOVER
var _ram_cd: float = 1.6
var _ram_timer: float = 0.0
var _ram_dir: Vector3 = Vector3(0.0, 0.0, 1.0)
var _ram_traveled: float = 0.0
var _ram_hit_player: bool = false
var _ram_pivot: Node3D = null
var _ram_warn_mesh: MeshInstance3D = null
var _ram_warn_mat: StandardMaterial3D = null

# --- 狙击手状态 ---
var sniper_building_id: String = ""
var sniper_on_rooftop: bool = false
var sniper_falling: bool = false
var sniper_aiming: bool = false
var sniper_aim_timer: float = 0.0
var _sniper_shot_cd: float = 1.2
var _sniper_locked_target: Vector3 = Vector3.ZERO
var _sniper_rifle_pivot: Node3D = null
var _sniper_muzzle: Node3D = null
var _sniper_laser_mesh: MeshInstance3D = null
var _sniper_laser_mat: StandardMaterial3D = null
var _sniper_pending_convert_swat: bool = false
var _sniper_bldg_check_cd: float = 0.25

# --- 拆弹专家状态 ---
var bombtech_phase: int = 0 # 0=IDLE, 1=RUN_TO_BOMB, 2=DEFUSING, 3=CELEBRATE
var target_bomb: Node3D = null
var defuse_elapsed: float = 0.0
var _celebrate_timer: float = 0.0
var _defuse_ring: Dictionary = {}

# --- 7. 伪装便衣状态 ---
var plain_disguised: bool = false
var plain_disguise_type: int = BreakableMaterials.Type.TRASH_CAN
var plain_phase: int = 0 # 0=DISGUISED, 1=AMBUSH_DASH, 2=NORMAL_MELEE
var _plain_prop_root: Node3D = null
var _plain_ambush_timer: float = 0.0
var _plain_ambush_dir: Vector3 = Vector3.FORWARD
var _plain_ambush_hit_done: bool = false

# --- 8. 罚单员状态 ---
var ticket_riding: bool = false
var ticket_phase: int = 0 # 0=ORBIT_APPROACH, 1=RETREAT_CD
var ticket_issuer_id: int = 0
var _ticket_orbit_angle: float = 0.0
var _ticket_orbit_dir: float = 1.0
var _ticket_orbit_radius: float = 7.5
var _ticket_cd_timer: float = 0.0
var _ticket_scooter_root: Node3D = null
var _ticket_beacon_mat: StandardMaterial3D = null
var _ticket_beacon_phase: float = 0.0
var _ticket_scooter_hits: int = 0
var _ticket_refunded: bool = false

# --- 9. 催泪弹兵状态 ---
var _gas_throw_cd: float = 1.4
var _gas_windup_timer: float = 0.0
var _gas_winding_up: bool = false
var _gas_target_pos: Vector3 = Vector3.ZERO

# --- 10. 训犬员状态 ---
var _handler_whistle_cd: float = 2.0
var _handler_whistle_label_timer: float = 0.0
var _handler_confused_sent: bool = false


func setup(p_cop: Police, p_player: Node3D, p_breakables_layer: Node3D = null, p_world: Node = null) -> void:
	cop = p_cop
	player = p_player
	breakables_layer = p_breakables_layer
	world_ref = p_world
	_init_for_tier(cop.tier)


func bind_roadblock(ctrl: RoadblockCar, slot_idx: int, slot_total: int) -> void:
	roadblock_ctrl = ctrl
	roadblock_slot_idx = slot_idx
	roadblock_slot_total = maxi(1, slot_total)
	_rb_shot_cd = randf_range(0.6, 1.3)
	_rb_aiming = false


func bind_sniper_rooftop(building_id: String) -> void:
	sniper_building_id = building_id
	sniper_on_rooftop = true
	sniper_falling = false
	_sniper_shot_cd = 0.9
	if is_instance_valid(cop) and is_instance_valid(cop._nav_agent):
		cop._nav_agent.avoidance_enabled = false


func _init_for_tier(t: int) -> void:
	match t:
		PoliceTiers.Tier.MOTO:
			moto_riding = true
			moto_phase = 0
			moto_charges_used = 0
			_moto_timer = 0.0
			var m_info: Dictionary = TroopModels.build_moto_mesh(cop, false)
			_moto_model_root = m_info["root"] as Node3D
			_moto_siren_red = m_info["siren_red_mat"] as StandardMaterial3D
			_moto_siren_blue = m_info["siren_blue_mat"] as StandardMaterial3D
			_build_moto_warn_line()
			if is_instance_valid(cop._char_sprite):
				cop._char_sprite.position.y = 0.42
		PoliceTiers.Tier.RAM:
			ram_phase = 0
			_ram_cd = 1.2
			_ram_pivot = TroopModels.build_ram_prop(cop)
			_build_ram_warn_strip()
		PoliceTiers.Tier.SNIPER:
			var r_info: Dictionary = TroopModels.build_sniper_rifle_prop(cop)
			_sniper_rifle_pivot = r_info["pivot"] as Node3D
			_sniper_muzzle = r_info["muzzle"] as Node3D
			_build_sniper_laser()
		PoliceTiers.Tier.BOMBTECH:
			bombtech_phase = 0
			_defuse_ring = TroopModels.build_defuse_progress_ring(cop, cop._height + 0.72)
		PoliceTiers.Tier.PLAIN:
			_init_plain_disguise()
		PoliceTiers.Tier.TICKET:
			ticket_riding = true
			ticket_phase = 0
			ticket_issuer_id = cop.get_instance_id()
			_ticket_orbit_angle = randf() * TAU
			_ticket_orbit_dir = 1.0 if randf() < 0.5 else -1.0
			_ticket_orbit_radius = 6.5
			_ticket_cd_timer = 0.0
			_ticket_scooter_hits = 0
			_ticket_refunded = false
			var sc_info: Dictionary = TroopModels.build_scooter_mesh(cop)
			_ticket_scooter_root = sc_info["root"] as Node3D
			_ticket_beacon_mat = sc_info["beacon_mat"] as StandardMaterial3D
			if is_instance_valid(cop._char_sprite):
				cop._char_sprite.position.y = 0.34
		PoliceTiers.Tier.GAS:
			_gas_throw_cd = randf_range(0.8, 1.8)
			_gas_winding_up = false
			_gas_windup_timer = 0.0
		PoliceTiers.Tier.HANDLER:
			_handler_whistle_cd = 1.6
			_handler_whistle_label_timer = 0.0
			_handler_confused_sent = false


func _build_moto_warn_line() -> void:
	_moto_warn_line = MeshInstance3D.new()
	_moto_warn_line.name = "MotoChargeLine"
	_moto_warn_line.top_level = true
	_moto_warn_line.visible = false
	_moto_warn_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var box := BoxMesh.new()
	box.size = Vector3(0.75, 0.03, 1.0)
	_moto_warn_line.mesh = box
	_moto_warn_mat = StandardMaterial3D.new()
	_moto_warn_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_moto_warn_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_moto_warn_mat.emission_enabled = true
	_moto_warn_mat.albedo_color = Color(0.95, 0.10, 0.16, 0.3)
	_moto_warn_mat.emission = Color(1.0, 0.36, 0.16)
	_moto_warn_mat.emission_energy_multiplier = 0.2
	_moto_warn_line.material_override = _moto_warn_mat
	cop.add_child(_moto_warn_line)


func _build_ram_warn_strip() -> void:
	_ram_warn_mesh = MeshInstance3D.new()
	_ram_warn_mesh.name = "RamChargeWarning"
	_ram_warn_mesh.top_level = true
	_ram_warn_mesh.visible = false
	_ram_warn_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var box := BoxMesh.new()
	box.size = Vector3(1.05, 0.035, 1.0)
	_ram_warn_mesh.mesh = box
	_ram_warn_mat = StandardMaterial3D.new()
	_ram_warn_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ram_warn_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ram_warn_mat.emission_enabled = true
	_ram_warn_mat.albedo_color = Color(0.95, 0.10, 0.16, 0.34)
	_ram_warn_mat.emission = Color(1.0, 0.38, 0.06)
	_ram_warn_mat.emission_energy_multiplier = 3.4
	_ram_warn_mesh.material_override = _ram_warn_mat
	cop.add_child(_ram_warn_mesh)


func _build_sniper_laser() -> void:
	_sniper_laser_mesh = MeshInstance3D.new()
	_sniper_laser_mesh.name = "SniperAimLaser"
	_sniper_laser_mesh.top_level = true
	_sniper_laser_mesh.visible = false
	_sniper_laser_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var box := BoxMesh.new()
	# 比普通特警更细长的狙击红线
	box.size = Vector3(0.026, 0.026, 1.0)
	_sniper_laser_mesh.mesh = box
	_sniper_laser_mat = StandardMaterial3D.new()
	_sniper_laser_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_sniper_laser_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_sniper_laser_mat.emission_enabled = true
	_sniper_laser_mat.albedo_color = Color(1.0, 0.08, 0.08, 0.90)
	_sniper_laser_mat.emission = Color(1.0, 0.06, 0.06)
	_sniper_laser_mat.emission_energy_multiplier = 5.2
	_sniper_laser_mesh.material_override = _sniper_laser_mat
	cop.add_child(_sniper_laser_mesh)


func cleanup_visuals() -> void:
	if is_instance_valid(_moto_warn_line):
		_moto_warn_line.visible = false
	if is_instance_valid(_ram_warn_mesh):
		_ram_warn_mesh.visible = false
	if is_instance_valid(_sniper_laser_mesh):
		_sniper_laser_mesh.visible = false
	if _defuse_ring.has("sprite") and is_instance_valid(_defuse_ring["sprite"]):
		(_defuse_ring["sprite"] as Sprite3D).visible = false
	if is_instance_valid(_ram_pivot):
		_ram_pivot.visible = false
	if is_instance_valid(_sniper_rifle_pivot):
		_sniper_rifle_pivot.visible = false
	if is_instance_valid(_plain_prop_root):
		_plain_prop_root.visible = false
	if is_instance_valid(_ticket_scooter_root):
		_ticket_scooter_root.visible = false
	sniper_aiming = false
	_release_defusing_bomb(false)


func on_cop_killed_or_downed() -> void:
	cleanup_visuals()
	if moto_riding:
		_spawn_parked_moto(cop.global_position, cop._facing_dir, Vector3.ZERO)
		_clear_moto_mount()
	if ticket_riding:
		_break_scooter_visual()
	# 打倒罚单员（无论是否已下车变巡警）：作废他贴的罚单并双倍退款
	if ticket_issuer_id != 0 and not _ticket_refunded:
		_ticket_refunded = true
		if is_instance_valid(player) and player.has_method("refund_traffic_tickets_for"):
			player.call("refund_traffic_tickets_for", ticket_issuer_id, cop.global_position)
	# 打倒训犬员：半径 20m 内警犬和肌肉狗乱跑 5 秒
	if cop.tier == PoliceTiers.Tier.HANDLER and not _handler_confused_sent:
		_handler_confused_sent = true
		_confuse_nearby_dogs()


func on_cop_damaged(_hit_dir: Vector3) -> void:
	# 伪装便衣在伪装状态下被打中 -> 提前弹开跳出，飘“被发现了！”
	if cop.tier == PoliceTiers.Tier.PLAIN and plain_disguised:
		reveal_plain_disguise(true)
	# 罚单员骑小电驴被砸或被撞 -> 若未当场阵亡则下车变普通巡警（避免与“罚款退回 ×2！”飘字重叠）
	if cop.tier == PoliceTiers.Tier.TICKET and ticket_riding:
		_ticket_scooter_hits += 1
		if _ticket_scooter_hits >= 1 and cop.hp > 2:
			dismount_scooter_from_hit()
	# 拆弹专家拆弹过程中被打一下 -> 炸弹立刻在他身上炸开，飘“专业对口”
	if cop.tier == PoliceTiers.Tier.BOMBTECH and bombtech_phase == 2 and is_instance_valid(target_bomb):
		var b: Node3D = target_bomb
		target_bomb = null
		bombtech_phase = 0
		defuse_elapsed = 0.0
		if _defuse_ring.has("sprite") and is_instance_valid(_defuse_ring["sprite"]):
			(_defuse_ring["sprite"] as Sprite3D).visible = false
		if is_instance_valid(cop._char_sprite):
			cop._char_sprite.scale = Vector3.ONE * (Tuning.ELITE_SIZE if not cop.elite_trait.is_empty() else 1.0)
		FX.spawn_popup(cop.global_position + Vector3(0.0, cop._height + 0.55, 0.0), "专业对口", true, Palette.EXPLOSION_FIRE)
		bombtech_defuse_interrupted_boom.emit(cop)
		if b.has_method("set_defusing"):
			b.call("set_defusing", false, null)
		b.global_position = cop.global_position + Vector3(0.0, 0.35, 0.0)
		if b.has_method("force_detonate_now"):
			b.call("force_detonate_now")


func get_incoming_damage_mult(hit_dir: Vector3, attacker_pos: Vector3, is_ranged: bool) -> float:
	# 破门锤卡墙晕 3 秒期间背后受伤 ×2
	if cop.tier == PoliceTiers.Tier.RAM and ram_phase == 3:
		var flat_hit := Vector3(hit_dir.x, 0.0, hit_dir.z)
		var flat_face := Vector3(cop._facing_dir.x, 0.0, cop._facing_dir.z)
		if flat_hit.length_squared() > 0.001 and flat_face.length_squared() > 0.001:
			# 攻击飞行方向与警察面朝方向同向（点积 > 0），说明打在背后
			if flat_hit.normalized().dot(flat_face.normalized()) > 0.10:
				FX.spawn_popup(cop.global_position + Vector3(0.0, cop._height + 0.55, 0.0), "背击 ×2!", true, Palette.COIN)
				return Tuning.TROOP_RAM_BACK_DMG_MULT
	# 拦路警车后的巡警受到远程伤害减半
	if is_ranged and is_instance_valid(roadblock_ctrl) and roadblock_ctrl.is_unit_protected_from(cop.global_position, attacker_pos):
		return Tuning.TROOP_ROADBLOCK_COVER_RANGED_MULT
	return 1.0


func is_ram_stuck() -> bool:
	return cop != null and cop.tier == PoliceTiers.Tier.RAM and ram_phase == 3


func is_sniper_aiming() -> bool:
	return cop != null and cop.tier == PoliceTiers.Tier.SNIPER and sniper_aiming and not cop.is_dead() and not cop.is_downed()


func get_sniper_aim_progress() -> float:
	if not is_sniper_aiming():
		return 0.0
	return clampf(1.0 - sniper_aim_timer / maxf(Tuning.TROOP_SNIPER_AIM_SEC, 0.1), 0.0, 1.0)


func is_defusing_bomb() -> bool:
	return cop != null and cop.tier == PoliceTiers.Tier.BOMBTECH and bombtech_phase == 2


func get_custom_status_text() -> Dictionary:
	if cop == null:
		return {}
	if cop.tier == PoliceTiers.Tier.RAM and ram_phase == 3:
		return {"text": "背伤×2", "color": Palette.COIN}
	if cop.tier == PoliceTiers.Tier.RAM and ram_phase == 1:
		return {"text": "! 破门冲锋", "color": Color(1.0, 0.45, 0.10)}
	if cop.tier == PoliceTiers.Tier.MOTO and moto_riding and moto_phase == 1:
		return {"text": "轰油门!!", "color": Color(1.0, 0.40, 0.15)}
	if cop.tier == PoliceTiers.Tier.SNIPER and sniper_aiming:
		return {"text": "危! 瞄准", "color": Palette.POLICE_ALERT_RED}
	if cop.tier == PoliceTiers.Tier.BOMBTECH and bombtech_phase == 2:
		return {"text": "", "color": Color(0.25, 0.95, 1.0)}
	if cop.tier == PoliceTiers.Tier.BOMBTECH and bombtech_phase == 3:
		return {"text": "搞定 ✌", "color": Color(0.35, 1.0, 0.50)}
	if cop.tier == PoliceTiers.Tier.MEDIC:
		return {"text": "+", "color": Color(0.95, 0.22, 0.24)}
	if cop.tier == PoliceTiers.Tier.PLAIN and plain_disguised:
		return {"text": "", "color": Color.TRANSPARENT}
	if cop.tier == PoliceTiers.Tier.TICKET and ticket_riding:
		return {"text": "罚单!", "color": Color(0.96, 0.92, 0.22)}
	if cop.tier == PoliceTiers.Tier.GAS and _gas_winding_up:
		return {"text": "! 毒雾弹", "color": Color(0.62, 0.94, 0.45)}
	if cop.tier == PoliceTiers.Tier.HANDLER and _handler_whistle_label_timer > 0.0:
		return {"text": "♪", "color": Palette.COIN}
	return {}


func on_rooftop_collapsed() -> void:
	if cop == null or cop.tier != PoliceTiers.Tier.SNIPER:
		return
	if not sniper_on_rooftop and not sniper_falling:
		return
	sniper_on_rooftop = false
	sniper_falling = true
	sniper_aiming = false
	if is_instance_valid(_sniper_laser_mesh):
		_sniper_laser_mesh.visible = false
	cop.velocity.y = 2.0
	FX.spawn_popup(cop.global_position + Vector3(0.0, cop._height + 0.45, 0.0), "楼塌了!!", true, Palette.WARNING_AMBER)
	sniper_rooftop_fell.emit(cop)


func tick_behavior(delta: float) -> bool:
	# 返回 true 表示本帧物理行为已完全由本模块接管，跳过 Police 默认状态机
	if not is_instance_valid(cop) or cop.is_dead() or cop.is_downed() or cop.is_in_caught_pile():
		return false

	# 检查待转换兵种（摔晕结束变巡警 / 楼塌摔晕结束变特警）
	if _moto_pending_convert_patrol and not cop.is_stunned():
		_moto_pending_convert_patrol = false
		_convert_moto_to_patrol()
		return false
	if _sniper_pending_convert_swat and not cop.is_stunned():
		_sniper_pending_convert_swat = false
		_convert_sniper_to_swat()
		return false

	match cop.tier:
		PoliceTiers.Tier.MOTO:
			if moto_riding:
				return _tick_moto(delta)
			return false
		PoliceTiers.Tier.RAM:
			return _tick_ram(delta)
		PoliceTiers.Tier.SNIPER:
			return _tick_sniper(delta)
		PoliceTiers.Tier.MEDIC:
			return _tick_medic(delta)
		PoliceTiers.Tier.BOMBTECH:
			return _tick_bombtech(delta)
		PoliceTiers.Tier.PLAIN:
			return _tick_plain(delta)
		PoliceTiers.Tier.TICKET:
			if ticket_riding:
				return _tick_ticket(delta)
			return false
		PoliceTiers.Tier.GAS:
			return _tick_gas(delta)
		PoliceTiers.Tier.HANDLER:
			return _tick_handler(delta)
		PoliceTiers.Tier.PATROL:
			if is_instance_valid(roadblock_ctrl):
				return _tick_roadblock_patrol(delta)
			return false
	return false


# ==============================================================================
# 1. 摩托警逻辑
# ==============================================================================
func _tick_moto(delta: float) -> bool:
	if not is_instance_valid(player) or RunState.run_ended:
		return false

	# 警灯闪烁
	_moto_siren_phase += delta * 18.0
	var red_on: bool = sin(_moto_siren_phase) >= 0.0
	if _moto_siren_red != null:
		_moto_siren_red.emission_energy_multiplier = 4.2 if red_on else 0.4
	if _moto_siren_blue != null:
		_moto_siren_blue.emission_energy_multiplier = 0.4 if red_on else 4.2

	# 骑行中若被强控眩晕，保持眩晕推进（或者落马）
	if cop.is_stunned():
		if is_instance_valid(_moto_warn_line):
			_moto_warn_line.visible = false
		return false

	var to_p := Vector3(player.global_position.x - cop.global_position.x, 0.0, player.global_position.z - cop.global_position.z)
	var dist_p: float = to_p.length()
	var dir_to_p: Vector3 = (to_p / dist_p) if dist_p > 0.05 else cop._facing_dir

	var horiz_vel := Vector3.ZERO
	match moto_phase:
		0: # APPROACH：先接近到 ~25m 冲锋距离内
			if is_instance_valid(_moto_warn_line):
				_moto_warn_line.visible = false
			cop._set_facing_dir(dir_to_p)
			if dist_p <= Tuning.TROOP_MOTO_CHARGE_DIST + 2.0:
				_begin_moto_rev(dir_to_p)
			else:
				horiz_vel = dir_to_p * (Tuning.TROOP_MOTO_CHARGE_SPEED * 0.68)

		1: # REV：轰油门 0.6s + 车后扬尘 + 地面方向提示
			_moto_timer -= delta
			# 前半段微微修正朝向，后半段锁定
			if _moto_timer > Tuning.TROOP_MOTO_REV_SEC * 0.45 and dist_p > 0.5:
				_moto_charge_dir = dir_to_p
			cop._set_facing_dir(_moto_charge_dir)
			_update_moto_warn_line()
			_moto_dust_cd -= delta
			if _moto_dust_cd <= 0.0:
				_moto_dust_cd = 0.08
				var tail_pos: Vector3 = cop.global_position - _moto_charge_dir * 1.15 + Vector3(0.0, 0.18, 0.0)
				FX.spawn_dust(tail_pos, -_moto_charge_dir, 5, Palette.DASH_DUST, Vector3(0.35, 0.16, 0.35))
			if _moto_timer <= 0.0:
				moto_phase = 2
				_moto_charge_dist = 0.0
				_moto_hit_player_this_charge = false
				if is_instance_valid(_moto_warn_line):
					_moto_warn_line.visible = false
				moto_charge_started.emit(cop, moto_charges_used + 1)

		2: # CHARGE：直线高速冲锋
			cop._set_facing_dir(_moto_charge_dir)
			horiz_vel = _moto_charge_dir * Tuning.TROOP_MOTO_CHARGE_SPEED
			_moto_charge_dist += Tuning.TROOP_MOTO_CHARGE_SPEED * delta

			_moto_dust_cd -= delta
			if _moto_dust_cd <= 0.0:
				_moto_dust_cd = 0.07
				var tail_c: Vector3 = cop.global_position - _moto_charge_dir * 1.1 + Vector3(0.0, 0.15, 0.0)
				FX.spawn_dust(tail_c, -_moto_charge_dir, 3, Palette.DASH_DUST, Vector3(0.28, 0.12, 0.28))

			# 检测撞玩家
			if not _moto_hit_player_this_charge and is_instance_valid(player):
				var p_air: bool = player.has_method("is_airborne") and bool(player.call("is_airborne"))
				if not p_air:
					var d_hit: float = Vector2(player.global_position.x - cop.global_position.x, player.global_position.z - cop.global_position.z).length()
					if d_hit <= 1.25 and absf(player.global_position.y - cop.global_position.y) <= 1.5:
						_moto_hit_player_this_charge = true
						var dmg: int = maxi(1, int(roundf(float(Tuning.TROOP_MOTO_CHARGE_DAMAGE) * cop.get_damage_mult())))
						if player.has_method("take_damage"):
							var applied: Variant = player.call("take_damage", dmg, cop.global_position, 0.0, 0.0, 1.0, true, "moto_charge")
							if applied is bool and bool(applied) and player.has_method("apply_external_knockback"):
								player.call("apply_external_knockback", _moto_charge_dir, Tuning.TROOP_MOTO_PLAYER_KB_DIST, 0.28)
						SFX.play("caught_thud", 1.2)
						FX.add_trauma(0.42)
						FX.spawn_sparks(player.global_position + Vector3(0.0, 0.9, 0.0), _moto_charge_dir, 14, Palette.COIN)
						FX.spawn_popup(player.global_position + Vector3(0.0, 2.0, 0.0), "摩托撞飞!", true, Palette.POLICE_ALERT_RED)

			# 检测前方是否撞墙或撞车
			if _check_moto_obstacle_crash():
				return true

			# 冲过玩家足够远或达到最大冲锋距离：结束本次冲锋
			var passed_player: float = (cop.global_position - player.global_position).dot(_moto_charge_dir)
			if _moto_charge_dist >= Tuning.TROOP_MOTO_CHARGE_DIST + 8.0 or (_moto_hit_player_this_charge and passed_player > 4.5) or passed_player > 9.0:
				moto_charges_used += 1
				if moto_charges_used >= Tuning.TROOP_MOTO_MAX_CHARGES:
					_dismount_moto_to_patrol()
					return true
				moto_phase = 3
				_moto_timer = Tuning.TROOP_MOTO_UTURN_SEC

		3: # UTURN：减速掉头准备下一次冲锋
			_moto_timer -= delta
			var slow_ratio: float = clampf(_moto_timer / maxf(Tuning.TROOP_MOTO_UTURN_SEC, 0.1), 0.0, 1.0)
			horiz_vel = _moto_charge_dir * (Tuning.TROOP_MOTO_CHARGE_SPEED * 0.28 * slow_ratio)
			cop._set_facing_dir(_moto_charge_dir.lerp(dir_to_p, 1.0 - slow_ratio))
			if _moto_timer <= 0.0:
				_begin_moto_rev(dir_to_p)

	# 移动与摩托朝向同步
	var vel_y: float = cop.velocity.y
	if not cop.is_on_floor():
		vel_y -= 16.0 * delta
	else:
		vel_y = 0.0
	cop.velocity = Vector3(horiz_vel.x, vel_y, horiz_vel.z)
	cop.move_and_slide()
	if cop.global_position.y < -0.35:
		cop.global_position.y = Tuning.BLOCK_ROAD_Y

	if is_instance_valid(_moto_model_root):
		_moto_model_root.rotation.y = atan2(cop._facing_dir.x, cop._facing_dir.z)
	cop._update_sprite_anim(horiz_vel.length() * 0.2)
	if is_instance_valid(cop._char_sprite):
		cop._char_sprite.position.y = 0.42
		cop._char_sprite.play("idle")
	return true


func _begin_moto_rev(dir: Vector3) -> void:
	moto_phase = 1
	_moto_timer = Tuning.TROOP_MOTO_REV_SEC
	_moto_dust_cd = 0.0
	_moto_charge_dir = dir.normalized() if dir.length_squared() > 0.001 else Vector3(0.0, 0.0, 1.0)
	SFX.play("moto_rev", 1.2)
	FX.spawn_popup(cop.global_position + Vector3(0.0, cop._height + 0.55, 0.0), "轰!!", false, Color(1.0, 0.48, 0.18))


func _update_moto_warn_line() -> void:
	if not is_instance_valid(_moto_warn_line) or _moto_warn_mat == null:
		return
	var gy: float = FX.sample_ground_y(cop.global_position, Tuning.BLOCK_ROAD_Y) + 0.07
	var length: float = minf(Tuning.TROOP_MOTO_CHARGE_DIST, 16.0)
	var a := Vector3(cop.global_position.x, gy, cop.global_position.z)
	var b := a + _moto_charge_dir * length
	_moto_warn_line.visible = true
	_moto_warn_line.global_position = (a + b) * 0.5
	_moto_warn_line.look_at(b, Vector3.UP)
	_moto_warn_line.scale = Vector3(1.0, 1.0, length)


func _check_moto_obstacle_crash() -> bool:
	var world: World3D = cop.get_world_3d()
	if world == null:
		return false
	var from_p: Vector3 = cop.global_position + Vector3(0.0, 0.65, 0.0)
	var to_p: Vector3 = from_p + _moto_charge_dir * 1.45
	var q := PhysicsRayQueryParameters3D.create(from_p, to_p, 1 | 4)
	q.collide_with_areas = false
	q.collide_with_bodies = true
	q.exclude = [cop.get_rid()]
	var hit: Dictionary = world.direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return false
	var collider: Object = hit.get("collider")
	if collider == null or not is_instance_valid(collider):
		return false
	if collider is Node:
		var n: Node = collider as Node
		if n.name == "WorldGroundPhysics":
			return false
		var is_wall: bool = n.is_in_group(&"wall_panels") or (n is StaticBody3D)
		var is_car: bool = (n is Breakable) and (
			(n as Breakable).mat_type == BreakableMaterials.Type.CAR
			or (n as Breakable).mat_type == BreakableMaterials.Type.POLICE_CAR
			or (n as Breakable).mat_type == BreakableMaterials.Type.NEWS_VAN
			or (n as Breakable).mat_type == BreakableMaterials.Type.MOTO
		)
		if is_wall or is_car:
			var hit_normal: Vector3 = hit.get("normal", -_moto_charge_dir) as Vector3
			crash_moto_now(hit_normal)
			return true
	return false


func crash_moto_now(bounce_normal: Vector3) -> Breakable:
	if not moto_riding:
		return null
	var crash_pos: Vector3 = cop.global_position
	var flat_n := Vector3(bounce_normal.x, 0.0, bounce_normal.z)
	flat_n = flat_n.normalized() if flat_n.length_squared() > 0.001 else -_moto_charge_dir
	var side := Vector3(-flat_n.z, 0.0, flat_n.x)

	# 摩托朝一侧滑飞出去留在原地，人朝另一侧飞出摔晕 2 秒
	var moto_vel: Vector3 = (flat_n * 3.8 + side * 3.2) + Vector3(0.0, 2.4, 0.0)
	var moto_b: Breakable = _spawn_parked_moto(crash_pos + flat_n * 0.5, _moto_charge_dir, moto_vel)
	_clear_moto_mount()

	var cop_fly_dir: Vector3 = (flat_n * 0.75 - side * 0.65).normalized()
	cop._apply_stun_and_knockback(Tuning.TROOP_MOTO_CRASH_STUN_SEC, cop_fly_dir * 9.5, 16.0, 4.2)
	_moto_pending_convert_patrol = true

	SFX.play("metal_hit", 1.8, 0.78)
	SFX.play("ram_crash", 0.5)
	FX.add_trauma(0.45)
	FX.spawn_sparks(crash_pos + Vector3(0.0, 0.6, 0.0), flat_n, 18, Palette.SPARK)
	FX.spawn_dust(crash_pos, Vector3.UP, 14, Palette.RUBBLE_DUST, Vector3(0.8, 0.3, 0.8))
	FX.spawn_popup(crash_pos + Vector3(0.0, 2.1, 0.0), "翻车!! 人车分离!", true, Palette.COIN)
	moto_crashed.emit(cop, moto_b)
	return moto_b


func _dismount_moto_to_patrol() -> void:
	var drop_pos: Vector3 = cop.global_position
	var moto_b: Breakable = _spawn_parked_moto(drop_pos, _moto_charge_dir, Vector3.ZERO)
	_clear_moto_mount()
	FX.spawn_popup(drop_pos + Vector3(0.0, 2.0, 0.0), "下车追击!", false, Palette.COIN)
	moto_dismounted.emit(cop, moto_b)
	_convert_moto_to_patrol()


func _clear_moto_mount() -> void:
	moto_riding = false
	if is_instance_valid(_moto_model_root):
		_moto_model_root.queue_free()
	_moto_model_root = null
	if is_instance_valid(_moto_warn_line):
		_moto_warn_line.visible = false
	if is_instance_valid(cop._char_sprite):
		cop._char_sprite.position.y = 0.0


func _spawn_parked_moto(pos: Vector3, fwd_dir: Vector3, launch_vel: Vector3) -> Breakable:
	var layer: Node3D = breakables_layer
	if not is_instance_valid(layer) and is_instance_valid(cop) and cop.is_inside_tree():
		layer = cop.get_parent() as Node3D
	if not is_instance_valid(layer):
		return null
	var spec: Dictionary = BreakableMaterials.get_spec(BreakableMaterials.Type.MOTO)
	var sz: Vector3 = spec["size"] as Vector3
	var gy: float = FX.sample_ground_y(pos, Tuning.BLOCK_ROAD_Y)
	var moto: Breakable = BreakableScript.new() as Breakable
	moto.name = "PoliceMoto_%d" % Time.get_ticks_msec()
	moto.position = Vector3(pos.x, gy + sz.y * 0.5 + (0.15 if launch_vel.length_squared() > 0.1 else 0.0), pos.z)
	moto.rotation.y = atan2(fwd_dir.x, fwd_dir.z)
	moto.init_material(BreakableMaterials.Type.MOTO)
	layer.add_child(moto)
	if launch_vel.length_squared() > 0.1:
		moto.sleeping = false
		moto.linear_velocity = launch_vel
		moto.angular_velocity = Vector3(0.0, randf_range(-4.5, 4.5), 0.0)
	return moto


func _convert_moto_to_patrol() -> void:
	if not is_instance_valid(cop) or cop.is_dead():
		return
	cop.convert_tier_runtime(PoliceTiers.Tier.PATROL)


# ==============================================================================
# 2. 拦路警车掩体巡警逻辑
# ==============================================================================
func _tick_roadblock_patrol(delta: float) -> bool:
	if not is_instance_valid(roadblock_ctrl) or not roadblock_ctrl.is_cover_active():
		roadblock_ctrl = null
		return false
	if not is_instance_valid(player) or RunState.run_ended or cop.is_stunned():
		return false

	# 如果玩家已经绕到车后近身（<= 3.2m）或同一侧近身，脱离掩体转正常追击
	var to_p := Vector3(player.global_position.x - cop.global_position.x, 0.0, player.global_position.z - cop.global_position.z)
	var dist_p: float = to_p.length()
	if dist_p <= 3.2 and not roadblock_ctrl.is_unit_protected_from(cop.global_position, player.global_position):
		roadblock_ctrl = null
		return false

	var slot_pos: Vector3 = roadblock_ctrl.get_cover_slot_pos(roadblock_slot_idx, roadblock_slot_total)
	var to_slot := Vector3(slot_pos.x - cop.global_position.x, 0.0, slot_pos.z - cop.global_position.z)
	var horiz_vel := Vector3.ZERO
	if to_slot.length() > 0.45:
		horiz_vel = to_slot.normalized() * cop.get_current_speed()
		cop._set_facing_dir(to_slot)
	else:
		cop._set_facing_dir(to_p)
		if _rb_aiming:
			_rb_aim_timer -= delta
			if _rb_aim_timer <= 0.0:
				_rb_aiming = false
				_rb_shot_cd = Tuning.TROOP_ROADBLOCK_SHOT_CD * randf_range(0.85, 1.15)
				_fire_roadblock_shot(to_p)
		else:
			_rb_shot_cd -= delta
			if _rb_shot_cd <= 0.0 and dist_p <= 18.0:
				_rb_aiming = true
				_rb_aim_timer = Tuning.TROOP_ROADBLOCK_AIM_SEC

	var vel_y: float = cop.velocity.y
	if not cop.is_on_floor():
		vel_y -= 16.0 * delta
	else:
		vel_y = 0.0
	cop.velocity = Vector3(horiz_vel.x, vel_y, horiz_vel.z)
	cop.move_and_slide()
	cop._update_sprite_anim(horiz_vel.length())
	if _rb_aiming and is_instance_valid(cop._char_sprite):
		cop._char_sprite.play("windup")
	return true


func _fire_roadblock_shot(to_p: Vector3) -> void:
	var muzzle: Vector3 = cop.global_position + Vector3(0.0, 1.35, 0.0) + cop._facing_dir * 0.55
	var aim_d: Vector3 = to_p.normalized() if to_p.length_squared() > 0.001 else cop._facing_dir
	var vfx_layer: Node3D = FX.get_vfx_layer()
	var parent_3d: Node3D = vfx_layer if is_instance_valid(vfx_layer) else cop.get_parent() as Node3D
	if is_instance_valid(parent_3d):
		var b: PoliceProjectile = ProjectileScript.new() as PoliceProjectile
		b.name = "RoadblockBullet_%d" % Time.get_ticks_msec()
		parent_3d.add_child(b)
		b.setup_bullet(muzzle, aim_d, Tuning.BULLET_SPEED, cop, false)
	SFX.play("gunshot", -1.5)
	FX.spawn_sparks(muzzle, aim_d, 7, Palette.BULLET_ENEMY_TRAIL)
	if is_instance_valid(cop._char_sprite):
		cop._char_sprite.play("swing")


# ==============================================================================
# 3. 破门锤特警逻辑
# ==============================================================================
func _tick_ram(delta: float) -> bool:
	if not is_instance_valid(player) or RunState.run_ended:
		return false

	if is_instance_valid(_ram_pivot):
		_ram_pivot.rotation.y = atan2(cop._facing_dir.x, cop._facing_dir.z)
		_ram_pivot.rotation.x = 0.25 if ram_phase == 3 else (-0.15 if ram_phase == 1 else 0.0)

	if _ram_cd > 0.0:
		_ram_cd = maxf(0.0, _ram_cd - delta)

	# 处于卡墙眩晕阶段
	if ram_phase == 3:
		if is_instance_valid(_ram_warn_mesh):
			_ram_warn_mesh.visible = false
		_ram_timer -= delta
		cop.velocity = Vector3(0.0, 0.0 if cop.is_on_floor() else cop.velocity.y - 16.0 * delta, 0.0)
		cop.move_and_slide()
		cop._update_sprite_anim(0.0)
		if is_instance_valid(cop._char_sprite):
			cop._char_sprite.play("stunned")
			cop._char_sprite.set_face("spiral")
			cop._char_sprite.set_extra_tilt(deg_to_rad(14.0))
		if _ram_timer <= 0.0:
			ram_phase = 0
			_ram_cd = Tuning.TROOP_RAM_CHARGE_CD
			if is_instance_valid(cop._char_sprite):
				cop._char_sprite.set_extra_tilt(0.0)
		return true

	# 普通外部眩晕时中断蓄力/冲锋
	if cop.is_stunned():
		ram_phase = 0
		if is_instance_valid(_ram_warn_mesh):
			_ram_warn_mesh.visible = false
		return false

	var to_p := Vector3(player.global_position.x - cop.global_position.x, 0.0, player.global_position.z - cop.global_position.z)
	var dist_p: float = to_p.length()

	match ram_phase:
		0: # CHASE：向玩家移动，进入 12m 且冷却就绪则蓄力
			if is_instance_valid(_ram_warn_mesh):
				_ram_warn_mesh.visible = false
			if _ram_cd <= 0.0 and dist_p <= Tuning.TROOP_RAM_CHARGE_DIST + 0.5 and dist_p >= 1.2:
				ram_phase = 1
				_ram_timer = Tuning.TROOP_RAM_WINDUP_SEC
				_ram_dir = to_p.normalized() if dist_p > 0.05 else cop._facing_dir
				cop._set_facing_dir(_ram_dir)
				SFX.play("enemy_windup", 0.5, 0.82)
				if is_instance_valid(cop._char_sprite):
					cop._char_sprite.trigger_flash(Color(1.0, 0.45, 0.10), 0.92)
				_update_ram_warn_strip()
				ram_windup_started.emit(cop, _ram_dir)
				return true
			# 走默认导航追击，但不让默认近战打断破门锤循环
			var nav_d: Vector3 = cop._compute_nav_dir(player.global_position, delta)
			var horiz: Vector3 = nav_d * cop.get_current_speed()
			cop._set_facing_dir(nav_d if nav_d.length_squared() > 0.01 else to_p)
			cop.velocity = Vector3(horiz.x, 0.0 if cop.is_on_floor() else cop.velocity.y - 16.0 * delta, horiz.z)
			cop.move_and_slide()
			cop._update_sprite_anim(horiz.length())
			return true

		1: # WINDUP：锁定方向蓄力 0.8s，地上画 12m 直线预警
			_ram_timer -= delta
			cop._set_facing_dir(_ram_dir)
			_update_ram_warn_strip()
			cop.velocity = Vector3(0.0, 0.0 if cop.is_on_floor() else cop.velocity.y - 16.0 * delta, 0.0)
			cop.move_and_slide()
			cop._update_sprite_anim(0.0)
			if is_instance_valid(cop._char_sprite):
				cop._char_sprite.play("windup")
				cop._char_sprite.set_face("rage")
			if _ram_timer <= 0.0:
				ram_phase = 2
				_ram_traveled = 0.0
				_ram_hit_player = false
				if is_instance_valid(_ram_warn_mesh):
					_ram_warn_mesh.visible = false
				SFX.play("dash_whoosh", 1.2, 0.72)
			return true

		2: # CHARGE：直线冲锋 12 米
			var step_dist: float = Tuning.TROOP_RAM_CHARGE_SPEED * delta
			_ram_traveled += step_dist
			cop._set_facing_dir(_ram_dir)

			# 检测并撞穿沿途石膏墙/木墙/砖墙，或撞到混凝土/金属卡墙
			var hit_hard: bool = _ram_sweep_obstacles()
			if hit_hard:
				_enter_ram_stuck()
				return true

			# 检测撞到玩家
			if not _ram_hit_player and is_instance_valid(player):
				var p_air: bool = player.has_method("is_airborne") and bool(player.call("is_airborne"))
				if not p_air:
					var d_hit: float = Vector2(player.global_position.x - cop.global_position.x, player.global_position.z - cop.global_position.z).length()
					if d_hit <= 1.25 and absf(player.global_position.y - cop.global_position.y) <= 1.5:
						_ram_hit_player = true
						var dmg: int = maxi(1, int(roundf(float(Tuning.TROOP_RAM_CHARGE_DAMAGE) * cop.get_damage_mult())))
						if player.has_method("take_damage"):
							var applied: Variant = player.call("take_damage", dmg, cop.global_position, 0.0, 0.0, 1.0, true, "ram_charge")
							if applied is bool and bool(applied) and player.has_method("apply_external_knockback"):
								player.call("apply_external_knockback", _ram_dir, Tuning.TROOP_RAM_PLAYER_KB_DIST, 0.30)
						SFX.play("ram_crash", 1.5)
						FX.add_trauma(0.55)
						FX.trigger_hitstop(0.05)
						FX.spawn_popup(player.global_position + Vector3(0.0, 2.0, 0.0), "破门重击!!", true, Palette.POLICE_ALERT_RED)

			var horiz_c: Vector3 = _ram_dir * Tuning.TROOP_RAM_CHARGE_SPEED
			cop.velocity = Vector3(horiz_c.x, 0.0 if cop.is_on_floor() else cop.velocity.y - 16.0 * delta, horiz_c.z)
			cop.move_and_slide()
			cop._update_sprite_anim(horiz_c.length())
			if is_instance_valid(cop._char_sprite):
				cop._char_sprite.play("run")
				cop._char_sprite.set_face("rage")

			if _ram_traveled >= Tuning.TROOP_RAM_CHARGE_DIST:
				ram_phase = 4
				_ram_timer = 0.45
			return true

		4: # RECOVER：冲刺结束短收招
			_ram_timer -= delta
			cop.velocity = Vector3(0.0, 0.0 if cop.is_on_floor() else cop.velocity.y - 16.0 * delta, 0.0)
			cop.move_and_slide()
			cop._update_sprite_anim(0.0)
			if _ram_timer <= 0.0:
				ram_phase = 0
				_ram_cd = Tuning.TROOP_RAM_CHARGE_CD
			return true
	return true


func _update_ram_warn_strip() -> void:
	if not is_instance_valid(_ram_warn_mesh) or _ram_warn_mat == null:
		return
	var gy: float = FX.sample_ground_y(cop.global_position, Tuning.BLOCK_ROAD_Y) + 0.08
	var dist: float = Tuning.TROOP_RAM_CHARGE_DIST
	var a := Vector3(cop.global_position.x, gy, cop.global_position.z)
	var b := a + _ram_dir * dist
	var progress: float = 1.0 - clampf(_ram_timer / maxf(Tuning.TROOP_RAM_WINDUP_SEC, 0.05), 0.0, 1.0)
	var pulse: float = 0.85 + 0.30 * sin(float(Time.get_ticks_msec()) * 0.06)
	_ram_warn_mesh.visible = true
	_ram_warn_mesh.global_position = (a + b) * 0.5
	_ram_warn_mesh.look_at(b, Vector3.UP)
	_ram_warn_mesh.scale = Vector3(lerpf(0.85, 1.2, progress) * pulse, 1.0, dist)
	_ram_warn_mat.emission_energy_multiplier = lerpf(0.0, 0.8, progress)


func _ram_sweep_obstacles() -> bool:
	# 返回 true 表示撞到混凝土/金属/不可破坏硬物，需要卡墙晕 3 秒
	var world: World3D = cop.get_world_3d()
	if world == null:
		return false
	var probe_center: Vector3 = cop.global_position + _ram_dir * 0.95 + Vector3(0.0, 0.95, 0.0)
	var box := BoxShape3D.new()
	box.size = Vector3(1.15, 1.4, 1.15)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.transform = Transform3D(Basis.IDENTITY, probe_center)
	q.collision_mask = 1 | 4
	q.collide_with_bodies = true
	q.collide_with_areas = false
	q.exclude = [cop.get_rid()]
	var hits: Array[Dictionary] = world.direct_space_state.intersect_shape(q, 16)
	for h: Dictionary in hits:
		var col: Object = h.get("collider")
		if col == null or not is_instance_valid(col) or not (col is Node):
			continue
		var n: Node = col as Node
		if n.name == "WorldGroundPhysics":
			continue
		if n.is_in_group(&"wall_panels"):
			if n.has_method("is_broken") and bool(n.call("is_broken")):
				continue
			var mat_t: int = int(n.get(&"mat_type"))
			# 石膏墙、砖墙直接撞穿（走现有墙板破坏接口）
			if mat_t == BreakableMaterials.Type.WALL_PLASTER or mat_t == BreakableMaterials.Type.WALL_BRICK:
				var whp: int = maxi(1, int(n.get(&"max_hp")))
				var hit_pt: Vector3 = n.call("get_closest_point_to", probe_center) as Vector3 if n.has_method("get_closest_point_to") else probe_center
				n.call("take_hit", whp, _ram_dir, hit_pt, true, false, true)
				SFX.play("ram_crash", 0.5)
				FX.add_trauma(0.32)
				continue
			# 混凝土或金属墙：撞上去卡住！
			if mat_t == BreakableMaterials.Type.WALL_CONCRETE or mat_t == BreakableMaterials.Type.WALL_METAL:
				return true
		elif n is Breakable:
			var b: Breakable = n as Breakable
			if b.is_broken() or b.mat_type == BreakableMaterials.Type.CAMERA:
				continue
			if b.mat_type in [
				BreakableMaterials.Type.WOOD, BreakableMaterials.Type.FENCE,
				BreakableMaterials.Type.WOOD_CRATE, BreakableMaterials.Type.SHELF,
				BreakableMaterials.Type.BENCH, BreakableMaterials.Type.BLUEPRINT_TABLE,
				BreakableMaterials.Type.GLASS, BreakableMaterials.Type.WINDOW,
				BreakableMaterials.Type.CLOTH,
			]:
				b.take_hit(maxi(b.max_hp, 8), _ram_dir, probe_center, true, 2.2, true)
				SFX.play("ram_crash", -1.5)
				continue
			if b.mat_type in [
				BreakableMaterials.Type.METAL, BreakableMaterials.Type.SAFE,
				BreakableMaterials.Type.CAR, BreakableMaterials.Type.POLICE_CAR,
				BreakableMaterials.Type.NEWS_VAN,
			]:
				return true
		elif n is StaticBody3D:
			return true
	return false


func _enter_ram_stuck() -> void:
	ram_phase = 3
	_ram_timer = Tuning.TROOP_RAM_STUCK_STUN_SEC
	if is_instance_valid(_ram_warn_mesh):
		_ram_warn_mesh.visible = false
	SFX.play("ram_crash", 1.8, 0.72)
	SFX.play("dash_bonk", 0.8)
	FX.add_trauma(0.45)
	FX.spawn_sparks(cop.global_position + _ram_dir * 0.75 + Vector3(0.0, 1.0, 0.0), -_ram_dir, 20, Palette.SPARK)
	FX.spawn_popup(cop.global_position + Vector3(0.0, cop._height + 0.55, 0.0), "卡住了……", true, Palette.COIN)
	ram_stuck_in_wall.emit(cop)


# ==============================================================================
# 4. 狙击手逻辑
# ==============================================================================
func _tick_sniper(delta: float) -> bool:
	# 1. 如果正在从塌楼摔下来
	if sniper_falling:
		cop.velocity.y -= 18.0 * delta
		cop.velocity.x = 0.0
		cop.velocity.z = 0.0
		cop.move_and_slide()
		var gy: float = FX.sample_ground_y(cop.global_position, Tuning.BLOCK_ROAD_Y)
		if cop.velocity.y <= 0.0 and (cop.is_on_floor() or cop.global_position.y <= gy + 0.14):
			cop.global_position.y = gy
			cop.velocity = Vector3.ZERO
			sniper_falling = false
			_sniper_pending_convert_swat = true
			cop._apply_stun_and_knockback(Tuning.TROOP_SNIPER_FALL_STUN_SEC, Vector3.ZERO, 20.0)
			SFX.play("land_thud", 1.2, 0.85)
			FX.spawn_dust(cop.global_position, Vector3.UP, 14, Palette.RUBBLE_DUST, Vector3(0.6, 0.25, 0.6))
			FX.spawn_popup(cop.global_position + Vector3(0.0, cop._height + 0.4, 0.0), "摔晕了!", true, Palette.COIN)
			if is_instance_valid(_sniper_rifle_pivot):
				_sniper_rifle_pivot.visible = false
		return true

	# 2. 检查脚下的楼是否已塌
	if sniper_on_rooftop and not sniper_building_id.is_empty():
		_sniper_bldg_check_cd -= delta
		if _sniper_bldg_check_cd <= 0.0:
			_sniper_bldg_check_cd = 0.20
			if is_instance_valid(world_ref) and world_ref.has_method("get_building_lifecycle"):
				var bl: Node = world_ref.call("get_building_lifecycle") as Node
				if is_instance_valid(bl) and bl.has_method("is_building_intact"):
					if not bool(bl.call("is_building_intact", sniper_building_id)):
						on_rooftop_collapsed()
						return true

	# 3. 眩晕中中断瞄准
	if cop.is_stunned():
		sniper_aiming = false
		if is_instance_valid(_sniper_laser_mesh):
			_sniper_laser_mesh.visible = false
		return false

	# 4. 楼顶站桩瞄准与射击（不移动、不近身）
	if not is_instance_valid(player) or RunState.run_ended:
		sniper_aiming = false
		if is_instance_valid(_sniper_laser_mesh):
			_sniper_laser_mesh.visible = false
		return true

	var to_p := Vector3(player.global_position.x - cop.global_position.x, 0.0, player.global_position.z - cop.global_position.z)
	var dist_p: float = to_p.length()
	cop._set_facing_dir(to_p)
	if is_instance_valid(_sniper_rifle_pivot):
		_sniper_rifle_pivot.rotation.y = atan2(cop._facing_dir.x, cop._facing_dir.z)

	if sniper_aiming:
		sniper_aim_timer -= delta
		# 前 1.25 秒跟踪玩家，最后 0.25 秒锁定弹道，给玩家闪避窗口
		if sniper_aim_timer > 0.25:
			_sniper_locked_target = player.global_position + Vector3(0.0, 1.0, 0.0)
		_update_sniper_laser_beam()
		if sniper_aim_timer <= 0.0:
			sniper_aiming = false
			if is_instance_valid(_sniper_laser_mesh):
				_sniper_laser_mesh.visible = false
			_fire_sniper_shot()
			_sniper_shot_cd = Tuning.TROOP_SNIPER_SHOT_CD
	else:
		if is_instance_valid(_sniper_laser_mesh):
			_sniper_laser_mesh.visible = false
		_sniper_shot_cd -= delta
		if _sniper_shot_cd <= 0.0 and dist_p <= Tuning.TROOP_SNIPER_RANGE:
			sniper_aiming = true
			sniper_aim_timer = Tuning.TROOP_SNIPER_AIM_SEC
			_sniper_locked_target = player.global_position + Vector3(0.0, 1.0, 0.0)
			_update_sniper_laser_beam()
			SFX.play("enemy_windup", 0.4, 1.35)
			sniper_aim_started.emit(cop)

	cop.velocity = Vector3.ZERO
	cop._update_sprite_anim(0.0)
	if is_instance_valid(cop._char_sprite):
		cop._char_sprite.play("windup" if sniper_aiming else "idle")
		cop._char_sprite.set_face("rage" if sniper_aiming else "suspicious")
	return true


func _update_sniper_laser_beam() -> void:
	if not is_instance_valid(_sniper_laser_mesh) or _sniper_laser_mat == null:
		return
	var muzzle_pos: Vector3 = _sniper_muzzle.global_position if is_instance_valid(_sniper_muzzle) else (cop.global_position + Vector3(0.0, 1.2, 0.0) + cop._facing_dir * 1.2)
	var target_pt: Vector3 = _sniper_locked_target
	var diff: Vector3 = target_pt - muzzle_pos
	var dist: float = diff.length()
	if dist < 0.1:
		_sniper_laser_mesh.visible = false
		return
	var prog: float = get_sniper_aim_progress()
	var mid: Vector3 = (muzzle_pos + target_pt) * 0.5
	var dir: Vector3 = diff / dist
	var up_ref: Vector3 = Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.96 else Vector3.RIGHT
	_sniper_laser_mesh.visible = true
	_sniper_laser_mesh.global_position = mid
	_sniper_laser_mesh.look_at(target_pt, up_ref)
	var blink: float = 1.0 + (0.45 * sin(float(Time.get_ticks_msec()) * 0.11) if prog > 0.65 else 0.0)
	var thick: float = lerpf(0.75, 1.55, prog) * blink
	_sniper_laser_mesh.scale = Vector3(thick, thick, dist)
	_sniper_laser_mat.emission_energy_multiplier = lerpf(0.6, 3.0, prog)


func _fire_sniper_shot() -> void:
	var muzzle_pos: Vector3 = _sniper_muzzle.global_position if is_instance_valid(_sniper_muzzle) else (cop.global_position + Vector3(0.0, 1.2, 0.0) + cop._facing_dir * 1.2)
	var aim_dir: Vector3 = (_sniper_locked_target - muzzle_pos).normalized()
	var vfx_layer: Node3D = FX.get_vfx_layer()
	var parent_3d: Node3D = vfx_layer if is_instance_valid(vfx_layer) else cop.get_parent() as Node3D
	if is_instance_valid(parent_3d):
		var bullet: PoliceProjectile = ProjectileScript.new() as PoliceProjectile
		bullet.name = "SniperBullet_%d" % Time.get_ticks_msec()
		parent_3d.add_child(bullet)
		bullet.setup_sniper_bullet(muzzle_pos, aim_dir, Tuning.TROOP_SNIPER_BULLET_SPEED, Tuning.TROOP_SNIPER_DAMAGE, cop)
	SFX.play("sniper_shot", 2.0)
	FX.add_trauma(0.28)
	FX.spawn_sparks(muzzle_pos, aim_dir, 14, Palette.POLICE_ALERT_RED)
	if is_instance_valid(cop._char_sprite):
		cop._char_sprite.play("swing")
	sniper_fired.emit(cop)


func _convert_sniper_to_swat() -> void:
	if not is_instance_valid(cop) or cop.is_dead():
		return
	if is_instance_valid(_sniper_rifle_pivot):
		_sniper_rifle_pivot.queue_free()
	_sniper_rifle_pivot = null
	if is_instance_valid(_sniper_laser_mesh):
		_sniper_laser_mesh.visible = false
	if is_instance_valid(cop._nav_agent):
		cop._nav_agent.avoidance_enabled = true
	cop.convert_tier_runtime(PoliceTiers.Tier.SWAT)


# ==============================================================================
# 5. 医疗兵逻辑（双人协同时由 MedicStretcher 驱动；孤身时慌张逃跑且不攻击玩家）
# ==============================================================================
func _tick_medic(delta: float) -> bool:
	var sq_v: Variant = cop.get_meta("medic_squad", null)
	if is_instance_valid(sq_v) and sq_v is MedicStretcher:
		var sq: MedicStretcher = sq_v as MedicStretcher
		if sq.squad_state != MedicStretcher.SquadState.DROPPED:
			# 由 MedicStretcher 协同移动，本帧跳过默认攻击状态机
			return true
	# 若搭档倒下、担架落地，孤身医疗兵远离玩家并喊“医者仁心！”
	if cop.is_stunned():
		return false
	if is_instance_valid(player) and not RunState.run_ended:
		var away := Vector3(cop.global_position.x - player.global_position.x, 0.0, cop.global_position.z - player.global_position.z)
		var dist: float = away.length()
		var horiz := Vector3.ZERO
		if dist < 11.0:
			var d_away: Vector3 = away.normalized() if dist > 0.05 else Vector3.RIGHT
			horiz = d_away * cop.get_current_speed()
			cop._set_facing_dir(d_away)
		cop.velocity = Vector3(horiz.x, 0.0 if cop.is_on_floor() else cop.velocity.y - 16.0 * delta, horiz.z)
		cop.move_and_slide()
		cop._update_sprite_anim(horiz.length())
	return true


# ==============================================================================
# 6. 拆弹专家逻辑
# ==============================================================================
func _tick_bombtech(delta: float) -> bool:
	if cop.is_stunned():
		_release_defusing_bomb(false)
		return false

	# 庆祝比耶阶段
	if bombtech_phase == 3:
		_celebrate_timer -= delta
		cop.velocity = Vector3(0.0, 0.0 if cop.is_on_floor() else cop.velocity.y - 16.0 * delta, 0.0)
		cop.move_and_slide()
		cop._update_sprite_anim(0.0)
		if is_instance_valid(cop._char_sprite):
			cop._char_sprite.play("idle")
			cop._char_sprite.set_face("yum")
		if _celebrate_timer <= 0.0:
			bombtech_phase = 0
		return true

	# 拆弹阶段（1.5 秒蹲下拆 + 头顶进度圈）
	if bombtech_phase == 2:
		if not is_instance_valid(target_bomb) or (target_bomb.has_method("is_detonated") and bool(target_bomb.call("is_detonated"))):
			_release_defusing_bomb(false)
			bombtech_phase = 0
			return true

		var to_b := Vector3(target_bomb.global_position.x - cop.global_position.x, 0.0, target_bomb.global_position.z - cop.global_position.z)
		cop._set_facing_dir(to_b)
		defuse_elapsed += delta
		var prog: float = clampf(defuse_elapsed / maxf(Tuning.TROOP_BOMBTECH_DEFUSE_SEC, 0.1), 0.0, 1.0)
		if _defuse_ring.has("sprite") and is_instance_valid(_defuse_ring["sprite"]):
			(_defuse_ring["sprite"] as Sprite3D).visible = true
			TroopModels.update_defuse_progress_ring(_defuse_ring, prog)

		cop.velocity = Vector3(0.0, 0.0 if cop.is_on_floor() else cop.velocity.y - 16.0 * delta, 0.0)
		cop.move_and_slide()
		cop._update_sprite_anim(0.0)
		if is_instance_valid(cop._char_sprite):
			var base_sc: float = Tuning.ELITE_SIZE if not cop.elite_trait.is_empty() else 1.0
			cop._char_sprite.scale = Vector3(base_sc * 1.08, base_sc * 0.78, base_sc)
			cop._char_sprite.play("windup")

		if defuse_elapsed >= Tuning.TROOP_BOMBTECH_DEFUSE_SEC:
			# 拆成功：炸弹变哑弹消失，比耶飘“搞定 ✌”
			var b_done: Node3D = target_bomb
			target_bomb = null
			defuse_elapsed = 0.0
			if _defuse_ring.has("sprite") and is_instance_valid(_defuse_ring["sprite"]):
				(_defuse_ring["sprite"] as Sprite3D).visible = false
			if is_instance_valid(cop._char_sprite):
				cop._char_sprite.scale = Vector3.ONE * (Tuning.ELITE_SIZE if not cop.elite_trait.is_empty() else 1.0)
			if is_instance_valid(b_done) and b_done.has_method("defuse_as_dud"):
				b_done.call("defuse_as_dud")
			elif is_instance_valid(b_done):
				b_done.queue_free()
			SFX.play("defuse_ok", 1.2)
			FX.spawn_sparks(cop.global_position + Vector3(0.0, 1.2, 0.0), Vector3.UP, 14, Color(0.35, 1.0, 0.55))
			FX.spawn_popup(cop.global_position + Vector3(0.0, cop._height + 0.55, 0.0), "搞定 ✌", true, Color(0.35, 1.0, 0.55))
			bombtech_phase = 3
			_celebrate_timer = Tuning.TROOP_BOMBTECH_CELEBRATE_SEC
			bombtech_defuse_succeeded.emit(cop)
		return true

	# 搜索未爆炸弹
	if not is_instance_valid(target_bomb) or (target_bomb.has_method("is_detonated") and bool(target_bomb.call("is_detonated"))):
		target_bomb = _find_nearest_active_bomb()
		bombtech_phase = 1 if target_bomb != null else 0

	if bombtech_phase == 1 and is_instance_valid(target_bomb):
		var to_b := Vector3(target_bomb.global_position.x - cop.global_position.x, 0.0, target_bomb.global_position.z - cop.global_position.z)
		var d_b: float = to_b.length()
		if d_b <= 1.20:
			# 开始蹲下拆弹，暂停炸弹引信
			bombtech_phase = 2
			defuse_elapsed = 0.0
			if target_bomb.has_method("set_defusing"):
				target_bomb.call("set_defusing", true, cop)
			if _defuse_ring.has("sprite") and is_instance_valid(_defuse_ring["sprite"]):
				(_defuse_ring["sprite"] as Sprite3D).visible = true
				TroopModels.update_defuse_progress_ring(_defuse_ring, 0.0)
			bombtech_defuse_started.emit(cop, target_bomb)
			return true
		var nav_dir: Vector3 = cop._compute_nav_dir(target_bomb.global_position, delta)
		var spd: float = Tuning.TROOP_BOMBTECH_SPEED
		var horiz_b: Vector3 = nav_dir * spd
		cop._set_facing_dir(nav_dir if nav_dir.length_squared() > 0.01 else to_b)
		cop.velocity = Vector3(horiz_b.x, 0.0 if cop.is_on_floor() else cop.velocity.y - 16.0 * delta, horiz_b.z)
		cop.move_and_slide()
		cop._update_sprite_anim(horiz_b.length())
		return true

	# 无炸弹可拆时：像保安一样慢慢靠近玩家，没有攻击力
	var horiz_idle := Vector3.ZERO
	if is_instance_valid(player) and not RunState.run_ended:
		var to_p := Vector3(player.global_position.x - cop.global_position.x, 0.0, player.global_position.z - cop.global_position.z)
		var d_p: float = to_p.length()
		cop._set_facing_dir(to_p)
		if d_p > 2.6:
			var nav_p: Vector3 = cop._compute_nav_dir(player.global_position, delta)
			horiz_idle = nav_p * Tuning.TROOP_BOMBTECH_IDLE_SPEED
	cop.velocity = Vector3(horiz_idle.x, 0.0 if cop.is_on_floor() else cop.velocity.y - 16.0 * delta, horiz_idle.z)
	cop.move_and_slide()
	cop._update_sprite_anim(horiz_idle.length())
	return true


func _find_nearest_active_bomb() -> Node3D:
	if not cop.is_inside_tree():
		return null
	var best: Node3D = null
	var best_d2: float = Tuning.TROOP_BOMBTECH_DETECT_RANGE * Tuning.TROOP_BOMBTECH_DETECT_RANGE
	for b_v: Variant in cop.get_tree().get_nodes_in_group(&"bombs"):
		if not is_instance_valid(b_v) or not (b_v is Node3D):
			continue
		if b_v.has_method("is_detonated") and bool(b_v.call("is_detonated")):
			continue
		if b_v.has_method("get_defuser"):
			var df: Variant = b_v.call("get_defuser")
			if is_instance_valid(df) and df != cop:
				continue
		var b3d: Node3D = b_v as Node3D
		var d2: float = b3d.global_position.distance_squared_to(cop.global_position)
		if d2 < best_d2:
			best_d2 = d2
			best = b3d
	return best


func _release_defusing_bomb(detonate: bool) -> void:
	if is_instance_valid(target_bomb):
		if target_bomb.has_method("set_defusing"):
			target_bomb.call("set_defusing", false, null)
		if detonate and target_bomb.has_method("force_detonate_now"):
			target_bomb.call("force_detonate_now")
	target_bomb = null
	defuse_elapsed = 0.0
	if _defuse_ring.has("sprite") and is_instance_valid(_defuse_ring["sprite"]):
		(_defuse_ring["sprite"] as Sprite3D).visible = false
	if is_instance_valid(cop) and is_instance_valid(cop._char_sprite):
		cop._char_sprite.scale = Vector3.ONE * (Tuning.ELITE_SIZE if not cop.elite_trait.is_empty() else 1.0)


# ==============================================================================
# 7. 伪装便衣逻辑（Lv.5 起，同时最多 3 个）
# ==============================================================================
func _init_plain_disguise(forced_type: int = -1) -> void:
	plain_disguised = true
	plain_phase = 0
	_plain_ambush_hit_done = false
	var choices: Array[int] = [
		BreakableMaterials.Type.TRASH_CAN,
		BreakableMaterials.Type.STREET_LAMP,
		BreakableMaterials.Type.VENDING_MACHINE,
	]
	plain_disguise_type = forced_type if forced_type in choices else choices[randi() % choices.size()]
	_build_plain_disguise_prop()
	if is_instance_valid(cop._char_sprite):
		cop._char_sprite.visible = false
	if is_instance_valid(cop._hp_bar_root):
		cop._hp_bar_root.visible = false
	if is_instance_valid(cop._status_root):
		cop._status_root.visible = false
	if is_instance_valid(cop._nav_agent):
		cop._nav_agent.avoidance_enabled = false


func _build_plain_disguise_prop() -> void:
	if is_instance_valid(_plain_prop_root):
		_plain_prop_root.queue_free()
	var spec: Dictionary = BreakableMaterials.get_spec(plain_disguise_type)
	var sz: Vector3 = spec["size"] as Vector3
	_plain_prop_root = Node3D.new()
	_plain_prop_root.name = "PlainDisguiseProp"
	# FurnitureBuilder 以物件包围盒中心为原点，抬高 size.y * 0.5 让底面贴地
	_plain_prop_root.position = Vector3(0.0, sz.y * 0.5, 0.0)
	cop.add_child(_plain_prop_root)
	var built: Dictionary = FurnitureBuilder.build_furniture(plain_disguise_type, sz)
	var vroot: Node3D = built.get("visual_root") as Node3D
	if is_instance_valid(vroot):
		_plain_prop_root.add_child(vroot)


func is_plain_disguised() -> bool:
	return cop != null and cop.tier == PoliceTiers.Tier.PLAIN and plain_disguised


func start_ambush_from_broken_prop() -> void:
	# 砸掉路边物件 8% 概率藏着便衣：直接现身冲刺偷袭
	plain_disguised = false
	if is_instance_valid(_plain_prop_root):
		_plain_prop_root.queue_free()
		_plain_prop_root = null
	if is_instance_valid(cop._char_sprite):
		cop._char_sprite.visible = true
	if is_instance_valid(cop._status_root):
		cop._status_root.visible = true
	if is_instance_valid(cop._nav_agent):
		cop._nav_agent.avoidance_enabled = true
	_begin_plain_ambush_dash("惊不惊喜！")


func reveal_plain_disguise(was_hit_early: bool) -> void:
	if not plain_disguised:
		return
	plain_disguised = false
	# 物件“嘭”地向上弹开并快速消失
	if is_instance_valid(_plain_prop_root):
		var prop_ref: Node3D = _plain_prop_root
		_plain_prop_root = null
		var vfx_layer: Node3D = FX.get_vfx_layer()
		if is_instance_valid(vfx_layer):
			var gp: Vector3 = prop_ref.global_position
			prop_ref.get_parent().remove_child(prop_ref)
			vfx_layer.add_child(prop_ref)
			prop_ref.global_position = gp
			var fly_side: Vector3 = Vector3(randf_range(-1.2, 1.2), 2.4, randf_range(-1.2, 1.2))
			var tw: Tween = prop_ref.create_tween()
			tw.set_parallel(true)
			tw.tween_property(prop_ref, "global_position", gp + fly_side, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(prop_ref, "rotation", Vector3(2.8, 3.6, -2.1), 0.34)
			tw.tween_property(prop_ref, "scale", Vector3.ONE * 0.05, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
			tw.chain().tween_callback(prop_ref.queue_free)
		else:
			prop_ref.queue_free()

	if is_instance_valid(cop._char_sprite):
		cop._char_sprite.visible = true
		cop._char_sprite.trigger_flash(Palette.COIN, 0.85)
	if is_instance_valid(cop._status_root):
		cop._status_root.visible = true
	if is_instance_valid(cop._nav_agent):
		cop._nav_agent.avoidance_enabled = true

	SFX.play("wood_break", 0.5, 1.22)
	FX.spawn_dust(cop.global_position + Vector3(0.0, 0.4, 0.0), Vector3.UP, 14, Palette.DASH_DUST, Vector3(0.7, 0.3, 0.7))
	FX.spawn_sparks(cop.global_position + Vector3(0.0, 0.9, 0.0), Vector3.UP, 12, Palette.COIN)
	plain_revealed.emit(cop, was_hit_early)

	if was_hit_early:
		plain_phase = 2
		cop.state = Police.State.CHASE
		FX.spawn_popup(cop.global_position + Vector3(0.0, cop._height + 0.55, 0.0), "被发现了！", true, Palette.WARNING_AMBER)
	else:
		_begin_plain_ambush_dash("惊不惊喜！")


func _begin_plain_ambush_dash(popup_text: String) -> void:
	plain_phase = 1
	_plain_ambush_timer = Tuning.TROOP_PLAIN_AMBUSH_SEC
	_plain_ambush_hit_done = false
	if is_instance_valid(player):
		var to_p := Vector3(player.global_position.x - cop.global_position.x, 0.0, player.global_position.z - cop.global_position.z)
		_plain_ambush_dir = to_p.normalized() if to_p.length_squared() > 0.001 else Vector3.FORWARD
	else:
		_plain_ambush_dir = cop._facing_dir
	cop._set_facing_dir(_plain_ambush_dir)
	SFX.play("dash_whoosh", 0.8, 1.15)
	FX.spawn_popup(cop.global_position + Vector3(0.0, cop._height + 0.55, 0.0), popup_text, true, Palette.POLICE_ALERT_RED)


func _tick_plain(delta: float) -> bool:
	if not is_instance_valid(player) or RunState.run_ended:
		return plain_disguised
	if plain_disguised:
		# 保持静止伪装，玩家进入 3m 内立刻弹开跳出偷袭
		cop.velocity = Vector3(0.0, 0.0 if cop.is_on_floor() else cop.velocity.y - 16.0 * delta, 0.0)
		cop.move_and_slide()
		var d_xz: float = Vector2(player.global_position.x - cop.global_position.x, player.global_position.z - cop.global_position.z).length()
		if d_xz <= Tuning.TROOP_PLAIN_TRIGGER_DIST:
			reveal_plain_disguise(false)
		return true

	if plain_phase == 1:
		# 冲刺偷袭一次（伤害和巡警一样），随后转为普通近战警察
		if cop.is_stunned():
			plain_phase = 2
			return false
		_plain_ambush_timer -= delta
		cop._set_facing_dir(_plain_ambush_dir)
		var hv: Vector3 = _plain_ambush_dir * Tuning.TROOP_PLAIN_AMBUSH_SPEED
		cop.velocity = Vector3(hv.x, 0.0 if cop.is_on_floor() else cop.velocity.y - 16.0 * delta, hv.z)
		cop.move_and_slide()
		cop._update_sprite_anim(hv.length())
		if is_instance_valid(cop._char_sprite):
			cop._char_sprite.play("run")
			cop._char_sprite.set_face("rage")

		if not _plain_ambush_hit_done:
			var d_hit: float = Vector2(player.global_position.x - cop.global_position.x, player.global_position.z - cop.global_position.z).length()
			var p_air: bool = player.has_method("is_airborne") and bool(player.call("is_airborne"))
			if not p_air and d_hit <= 1.25 and absf(player.global_position.y - cop.global_position.y) <= 1.5:
				_plain_ambush_hit_done = true
				var dmg: int = maxi(1, int(roundf(float(Tuning.POLICE_PATROL_DAMAGE) * cop.get_damage_mult())))
				if player.has_method("take_damage"):
					player.call("take_damage", dmg, cop.global_position, 0.0, 0.0, 1.0, true, "plain_ambush")
				SFX.play("police_hit", 0.5)
				if is_instance_valid(cop._char_sprite):
					cop._char_sprite.play("swing")
				plain_phase = 2
				cop.state = Police.State.CHASE
				return true

		if _plain_ambush_timer <= 0.0:
			plain_phase = 2
			cop.state = Police.State.CHASE
		return true

	# plain_phase == 2：普通近战警察行为
	return false


# ==============================================================================
# 8. 罚单员逻辑（Lv.4 起，同时最多 2 个）
# ==============================================================================
func _tick_ticket(delta: float) -> bool:
	if not is_instance_valid(player) or RunState.run_ended:
		return false

	# 车尾蓝色小警示灯闪烁
	_ticket_beacon_phase += delta * 14.0
	if _ticket_beacon_mat != null:
		_ticket_beacon_mat.emission_energy_multiplier = 3.8 if sin(_ticket_beacon_phase) >= 0.0 else 0.5

	if cop.is_stunned():
		return false

	var ppos: Vector3 = player.global_position
	var to_p := Vector3(ppos.x - cop.global_position.x, 0.0, ppos.z - cop.global_position.z)
	var dist_p: float = to_p.length()
	var horiz_vel := Vector3.ZERO

	match ticket_phase:
		0: # ORBIT_APPROACH：绕玩家转圈慢慢螺旋靠近，进到 2m 内贴一张罚单
			_ticket_orbit_angle += _ticket_orbit_dir * delta * 1.65
			_ticket_orbit_radius = maxf(1.35, _ticket_orbit_radius - delta * 1.45)
			var desired_pt := Vector3(
				ppos.x + cos(_ticket_orbit_angle) * _ticket_orbit_radius,
				cop.global_position.y,
				ppos.z + sin(_ticket_orbit_angle) * _ticket_orbit_radius
			)
			var to_target := Vector3(desired_pt.x - cop.global_position.x, 0.0, desired_pt.z - cop.global_position.z)
			var move_d: Vector3 = to_target.normalized() if to_target.length_squared() > 0.04 else (to_p.normalized() if dist_p > 0.05 else Vector3.FORWARD)
			var spd: float = clampf(Tuning.TROOP_TICKET_ORBIT_SPEED, 4.0, Tuning.TROOP_TICKET_SCOOTER_SPEED)
			horiz_vel = move_d * spd
			cop._set_facing_dir(move_d)

			if dist_p <= Tuning.TROOP_TICKET_APPLY_DIST:
				_apply_ticket_to_player()
				ticket_phase = 1
				_ticket_cd_timer = Tuning.TROOP_TICKET_COOLDOWN
				_ticket_orbit_radius = 7.8
				_ticket_orbit_angle = atan2(cop.global_position.z - ppos.z, cop.global_position.x - ppos.x)

		1: # RETREAT_CD：贴完一张立刻骑走，冷却 3 秒后再绕回来贴下一张
			_ticket_cd_timer -= delta
			_ticket_orbit_angle += _ticket_orbit_dir * delta * 1.45
			var away_pt := Vector3(
				ppos.x + cos(_ticket_orbit_angle) * 8.2,
				cop.global_position.y,
				ppos.z + sin(_ticket_orbit_angle) * 8.2
			)
			var to_away := Vector3(away_pt.x - cop.global_position.x, 0.0, away_pt.z - cop.global_position.z)
			var away_d: Vector3 = to_away.normalized() if to_away.length_squared() > 0.04 else (-to_p.normalized() if dist_p > 0.05 else Vector3.RIGHT)
			horiz_vel = away_d * Tuning.TROOP_TICKET_SCOOTER_SPEED
			cop._set_facing_dir(away_d)
			if _ticket_cd_timer <= 0.0:
				ticket_phase = 0
				_ticket_orbit_radius = maxf(4.8, minf(dist_p, 8.0))
				_ticket_orbit_angle = atan2(cop.global_position.z - ppos.z, cop.global_position.x - ppos.x)

	var vel_y: float = cop.velocity.y
	if not cop.is_on_floor():
		vel_y -= 16.0 * delta
	else:
		vel_y = 0.0
	cop.velocity = Vector3(horiz_vel.x, vel_y, horiz_vel.z)
	cop.move_and_slide()
	if cop.global_position.y < -0.35:
		cop.global_position.y = Tuning.BLOCK_ROAD_Y

	if is_instance_valid(_ticket_scooter_root):
		_ticket_scooter_root.rotation.y = atan2(cop._facing_dir.x, cop._facing_dir.z)
	cop._update_sprite_anim(horiz_vel.length() * 0.15)
	if is_instance_valid(cop._char_sprite):
		cop._char_sprite.position.y = 0.34
		cop._char_sprite.play("idle")
	return true


func _apply_ticket_to_player() -> void:
	if not is_instance_valid(player) or not player.has_method("add_traffic_ticket"):
		return
	var total_now: int = int(player.call("add_traffic_ticket", ticket_issuer_id))
	SFX.play("stamp_slam", 0.4, 1.25)
	FX.spawn_sparks(player.global_position + Vector3(0.0, 1.3, 0.0), Vector3.UP, 10, Color(0.98, 0.92, 0.25))
	FX.spawn_popup(player.global_position + Vector3(0.0, 2.05, 0.0), "贴罚单! (%d/%d)" % [total_now, Tuning.TROOP_TICKET_MAX_STACKS], true, Color(1.0, 0.88, 0.18))
	ticket_applied.emit(cop, total_now)


func dismount_scooter_from_hit() -> void:
	if not ticket_riding:
		return
	_break_scooter_visual()
	SFX.play("metal_break", 0.0, 1.15)
	FX.spawn_sparks(cop.global_position + Vector3(0.0, 0.5, 0.0), Vector3.UP, 14, Palette.SPARK)
	FX.spawn_popup(cop.global_position + Vector3(0.0, cop._height + 0.55, 0.0), "电驴砸烂! 下车追击!", false, Palette.WARNING_AMBER)
	ticket_scooter_dismounted.emit(cop)
	if is_instance_valid(cop) and not cop.is_dead():
		cop.convert_tier_runtime(PoliceTiers.Tier.PATROL)


func _break_scooter_visual() -> void:
	ticket_riding = false
	if is_instance_valid(_ticket_scooter_root):
		_ticket_scooter_root.queue_free()
	_ticket_scooter_root = null
	if is_instance_valid(cop) and is_instance_valid(cop._char_sprite):
		cop._char_sprite.position.y = 0.0


# ==============================================================================
# 9. 催泪弹兵逻辑（Lv.7 起，同时最多 2 个）
# ==============================================================================
func _tick_gas(delta: float) -> bool:
	if not is_instance_valid(player) or RunState.run_ended:
		return false
	if cop.is_stunned():
		_gas_winding_up = false
		return false

	if _gas_throw_cd > 0.0:
		_gas_throw_cd = maxf(0.0, _gas_throw_cd - delta)

	var to_p := Vector3(player.global_position.x - cop.global_position.x, 0.0, player.global_position.z - cop.global_position.z)
	var dist_p: float = to_p.length()
	var dir_to_p: Vector3 = (to_p / dist_p) if dist_p > 0.05 else cop._facing_dir
	cop._set_facing_dir(dir_to_p)

	if _gas_winding_up:
		_gas_windup_timer -= delta
		cop.velocity = Vector3(0.0, 0.0 if cop.is_on_floor() else cop.velocity.y - 16.0 * delta, 0.0)
		cop.move_and_slide()
		cop._update_sprite_anim(0.0)
		if is_instance_valid(cop._char_sprite):
			cop._char_sprite.play("windup")
		if _gas_windup_timer <= 0.0:
			_gas_winding_up = false
			_gas_throw_cd = Tuning.TROOP_GAS_THROW_CD
			throw_tear_gas_at(_gas_target_pos)
		return true

	# 保持在 10~16m 距离区间
	var horiz_vel := Vector3.ZERO
	if dist_p > Tuning.TROOP_GAS_MAX_DIST:
		var nav_d: Vector3 = cop._compute_nav_dir(player.global_position, delta)
		horiz_vel = (nav_d if nav_d.length_squared() > 0.01 else dir_to_p) * cop.get_current_speed()
	elif dist_p < Tuning.TROOP_GAS_MIN_DIST - 1.5:
		horiz_vel = -dir_to_p * (cop.get_current_speed() * 0.78)
	elif _gas_throw_cd <= 0.0:
		# 预判玩家位置并进入投掷前摇
		var lead_vel := Vector3.ZERO
		if player is CharacterBody3D:
			var pv: Vector3 = (player as CharacterBody3D).velocity
			lead_vel = Vector3(pv.x, 0.0, pv.z) * 0.55
		_gas_target_pos = player.global_position + lead_vel
		_gas_target_pos.x = clampf(_gas_target_pos.x, -Tuning.CITY_HALF_WIDTH + 2.0, Tuning.CITY_HALF_WIDTH - 2.0)
		_gas_target_pos.z = clampf(_gas_target_pos.z, -Tuning.CITY_HALF_DEPTH + 2.0, Tuning.CITY_HALF_DEPTH - 2.0)
		_gas_winding_up = true
		_gas_windup_timer = 0.42
		SFX.play("enemy_windup", -0.5, 1.1)
		return true

	cop.velocity = Vector3(horiz_vel.x, 0.0 if cop.is_on_floor() else cop.velocity.y - 16.0 * delta, horiz_vel.z)
	cop.move_and_slide()
	cop._update_sprite_anim(horiz_vel.length())
	return true


func throw_tear_gas_at(target_pos: Vector3) -> TearGasCloud:
	var vfx_layer: Node3D = FX.get_vfx_layer()
	var parent_3d: Node3D = vfx_layer if is_instance_valid(vfx_layer) else cop.get_parent() as Node3D
	if not is_instance_valid(parent_3d):
		return null
	var cloud: TearGasCloud = TearGasCloudScript.new() as TearGasCloud
	cloud.name = "TearGasCloud_%d" % Time.get_ticks_msec()
	parent_3d.add_child(cloud)
	var throw_origin: Vector3 = cop.global_position + Vector3(0.0, 1.45, 0.0) + cop._facing_dir * 0.45
	cloud.setup(throw_origin, target_pos, player, world_ref, cop.get_damage_mult())
	SFX.play("molotov_throw", 0.5, 1.15)
	if is_instance_valid(cop._char_sprite):
		cop._char_sprite.play("swing")
	gas_grenade_thrown.emit(cop, cloud)
	return cloud


# ==============================================================================
# 10. 训犬员逻辑（Lv.6 起，同时最多 1 个）
# ==============================================================================
func _tick_handler(delta: float) -> bool:
	if not is_instance_valid(player) or RunState.run_ended:
		return false
	if cop.is_stunned():
		return false

	if _handler_whistle_label_timer > 0.0:
		_handler_whistle_label_timer = maxf(0.0, _handler_whistle_label_timer - delta)

	# 每 8 秒吹一次哨，buff 20m 内所有警犬和肌肉狗
	_handler_whistle_cd -= delta
	if _handler_whistle_cd <= 0.0:
		_handler_whistle_cd = Tuning.TROOP_HANDLER_WHISTLE_CD
		trigger_handler_whistle()

	# 本人很弱、速度慢，总躲在狗后面；只有附近没狗或贴脸时才走默认近战
	var dogs: Array[Police] = _find_nearby_dogs(Tuning.TROOP_HANDLER_WHISTLE_RADIUS)
	var to_p := Vector3(player.global_position.x - cop.global_position.x, 0.0, player.global_position.z - cop.global_position.z)
	var dist_p: float = to_p.length()

	if dogs.is_empty() or dist_p <= Tuning.POLICE_ATTACK_RANGE + 0.35:
		return false

	# 计算狗群平均位置，站到“玩家 -> 狗群”延长线的后方 3.8m 处
	var dog_center := Vector3.ZERO
	for d: Police in dogs:
		dog_center += d.global_position
	dog_center /= float(dogs.size())
	var away_dir := Vector3(dog_center.x - player.global_position.x, 0.0, dog_center.z - player.global_position.z)
	if away_dir.length_squared() < 0.04:
		away_dir = -to_p
	away_dir = away_dir.normalized() if away_dir.length_squared() > 0.001 else Vector3.RIGHT
	var desired_pos: Vector3 = dog_center + away_dir * 3.8
	# 至少离玩家保持 6.5m
	var desired_from_p := Vector3(desired_pos.x - player.global_position.x, 0.0, desired_pos.z - player.global_position.z)
	if desired_from_p.length() < 6.5:
		desired_pos = player.global_position + away_dir * 6.5

	var to_slot := Vector3(desired_pos.x - cop.global_position.x, 0.0, desired_pos.z - cop.global_position.z)
	var horiz_vel := Vector3.ZERO
	if to_slot.length() > 0.65:
		horiz_vel = to_slot.normalized() * cop.get_current_speed()
	cop._set_facing_dir(to_p)
	cop.velocity = Vector3(horiz_vel.x, 0.0 if cop.is_on_floor() else cop.velocity.y - 16.0 * delta, horiz_vel.z)
	cop.move_and_slide()
	cop._update_sprite_anim(horiz_vel.length())
	return true


func trigger_handler_whistle() -> int:
	_handler_whistle_label_timer = 1.6
	SFX.play("net_charge", 1.2, 1.95)
	SFX.play("dog_bark", 0.4, 1.12)
	FX.spawn_popup(cop.global_position + Vector3(0.0, cop._height + 0.55, 0.0), "♪ 哔——", true, Palette.COIN)
	var dogs: Array[Police] = _find_nearby_dogs(Tuning.TROOP_HANDLER_WHISTLE_RADIUS)
	for dog: Police in dogs:
		if dog.has_method("apply_handler_whistle"):
			dog.call("apply_handler_whistle", Tuning.TROOP_HANDLER_BUFF_SEC)
	handler_whistled.emit(cop, dogs.size())
	return dogs.size()


func _confuse_nearby_dogs() -> int:
	var dogs: Array[Police] = _find_nearby_dogs(Tuning.TROOP_HANDLER_WHISTLE_RADIUS)
	for dog: Police in dogs:
		if dog.has_method("apply_dog_confused"):
			dog.call("apply_dog_confused", Tuning.TROOP_HANDLER_CONFUSE_SEC)
	handler_dogs_confused.emit(cop, dogs.size())
	return dogs.size()


func _find_nearby_dogs(radius: float) -> Array[Police]:
	var res: Array[Police] = []
	if not is_instance_valid(cop) or not cop.is_inside_tree():
		return res
	var r2: float = radius * radius
	for p_v: Variant in cop.get_tree().get_nodes_in_group(&"police"):
		if not is_instance_valid(p_v) or not (p_v is Police):
			continue
		var p: Police = p_v as Police
		if p.is_dead() or p.is_downed() or p.is_in_caught_pile():
			continue
		if p.tier == PoliceTiers.Tier.DOG:
			var dx: float = p.global_position.x - cop.global_position.x
			var dz: float = p.global_position.z - cop.global_position.z
			if dx * dx + dz * dz <= r2:
				res.append(p)
	return res
