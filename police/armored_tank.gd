class_name ArmoredTank
extends CharacterBody3D

# 装甲车（坦克）：
# - 大方块装甲车身 + 旋转炮塔 + 顶部血条（100 HP），从马路一端驶入并直接撞穿墙板（石膏/砖/金属）与家具追击玩家
# - 冲撞：撞到玩家扣 25 血并强力击飞
# - 开炮：炮塔转向玩家，地上出现 1.2 秒红色预警圈，发射可见炮弹（半径 2.5m 爆炸，炮弹可被弹反打回装甲车 -35）
# - 近战/冲撞免疫（“当”声 + 火星），仅吃炸弹（-25）、车/煤气罐爆炸（-40）、弹反炮弹（-35）
# - 击毁：慢镜头 + 超大爆炸 + 车身翻起残骸冒火冒烟 + 破案进度倒退 1 格 + 掉落 ¥3000

signal wall_breached(tank: ArmoredTank, pos: Vector3)
signal shell_warning_started(tank: ArmoredTank, target_pos: Vector3)
signal shell_fired(tank: ArmoredTank, shell: Node3D)
signal destroyed(tank: ArmoredTank, pos: Vector3)

const ProjectileScript = preload("res://police/projectile.gd")


class ShellWarningCircle extends DangerZone:
	func setup_warning(p_radius: float, p_duration: float) -> void:
		make(Shape.DISC, {"radius": maxf(p_radius, 0.5)}, maxf(p_duration, 0.2), Palette.TANK_WARNING_RED)


var max_hp: int = 100
var hp: int = 100

var _player: Node3D = null
var _bounds: Rect2 = Rect2(-35.0, -25.0, 70.0, 50.0)
var _destroyed: bool = false
var _built: bool = false

var _hull_yaw: float = 0.0
var _turret_yaw: float = 0.0
var _ram_cd: float = 0.0
var _post_ram_slow_timer: float = 0.0
var _fire_cd: float = 3.2
var _aiming_shell: bool = false
var _warn_timer: float = 0.0
var _warn_target_pos: Vector3 = Vector3.ZERO
var _active_warning: ShellWarningCircle = null
var _barrel_recoil: float = 0.0
var _deflect_popup_cd: float = 0.0
var _breach_signal_cd: float = 0.0
var _flash_timer: float = 0.0
var _siren_phase: float = 0.0

# 击毁后的残骸翻飞与持续冒火冒烟
var _wreck_airborne: bool = false
var _wreck_vel: Vector3 = Vector3.ZERO
var _wreck_rot_vel: Vector3 = Vector3.ZERO
var _wreck_fx_timer: float = 0.0
var _wreck_age: float = 0.0

var _hull_root: Node3D = null
var _visual: TankVisual = null
var _turret_pivot: Node3D = null
var _barrel_mesh: MeshInstance3D = null
var _muzzle_marker: Node3D = null
var _siren_red_mat: StandardMaterial3D = null
var _siren_blue_mat: StandardMaterial3D = null
var _armor_mats: Array[StandardMaterial3D] = []

var _hp_bar_root: Node3D = null
var _hp_bar_sprite: Sprite3D = null
var _hp_bar_img: Image = null
var _hp_bar_tex: ImageTexture = null
var _hp_label: Label3D = null


func setup(p_player: Node3D, p_bounds: Rect2, start_pos: Vector3, initial_yaw: float, hp_mult: float = 1.0) -> void:
	_player = p_player
	_bounds = p_bounds
	max_hp = maxi(Tuning.TANK_MAX_HP, int(roundf(float(Tuning.TANK_MAX_HP) * maxf(hp_mult, 1.0))))
	if get_meta("reinforcement", false):
		max_hp = roundi(max_hp * Tuning.HEAVY_HP)
	hp = max_hp
	_hull_yaw = initial_yaw
	_turret_yaw = initial_yaw
	_fire_cd = 2.6
	global_position = start_pos
	rotation.y = 0.0
	if is_inside_tree() and not _built:
		_build_mesh_and_ui()
	_sync_transforms()
	_refresh_hp_bar()


func _ready() -> void:
	add_to_group(&"tanks")
	collision_layer = 128
	collision_mask = 0
	if not _built:
		_build_mesh_and_ui()
	_sync_transforms()
	_refresh_hp_bar()


func _exit_tree() -> void:
	if is_instance_valid(_active_warning):
		_active_warning.queue_free()
	_active_warning = null


func is_destroyed() -> bool:
	return _destroyed


func get_hp() -> int:
	return hp


func get_hull_radius() -> float:
	return 2.05


func get_shell_warning_info() -> Dictionary:
	return {
		"active": (not _destroyed) and _aiming_shell,
		"pos": _warn_target_pos,
		"time_left": _warn_timer,
		"radius": Tuning.TANK_SHELL_BLAST_RADIUS,
	}


func _build_mesh_and_ui() -> void:
	_built = true
	_armor_mats.clear()

	# 碰撞盒（第 8 层 128，供外部射线/查询使用）
	var col := CollisionShape3D.new()
	var box_sh := BoxShape3D.new()
	box_sh.size = Vector3(2.55, 1.85, 3.75)
	col.shape = box_sh
	col.position = Vector3(0.0, 0.95, 0.0)
	add_child(col)

	# 外观全部在 tank_visual.gd；这里只接管会动、会闪、会烧焦的部分
	_hull_root = Node3D.new()
	_hull_root.name = "TankHullRoot"
	add_child(_hull_root)
	_visual = TankVisual.new()
	_hull_root.add_child(_visual)
	_visual.build()
	_armor_mats = _visual.armor_mats
	_siren_red_mat = _visual.siren_red
	_siren_blue_mat = _visual.siren_blue
	_turret_pivot = _visual.turret
	_barrel_mesh = _visual.barrel

	_muzzle_marker = Node3D.new()
	_muzzle_marker.name = "MuzzleMarker"
	_muzzle_marker.position = Vector3(0.0, 0.24, 2.80)
	_turret_pivot.add_child(_muzzle_marker)

	# 3. 车身上方悬浮血条（ImageTexture Sprite3D + Label3D）
	_hp_bar_root = Node3D.new()
	_hp_bar_root.name = "TankHPBar"
	_hp_bar_root.position = Vector3(0.0, 3.25, 0.0)
	add_child(_hp_bar_root)

	_hp_bar_img = Image.create_empty(160, 18, false, Image.FORMAT_RGBA8)
	_hp_bar_tex = ImageTexture.create_from_image(_hp_bar_img)
	_hp_bar_sprite = Sprite3D.new()
	_hp_bar_sprite.texture = _hp_bar_tex
	_hp_bar_sprite.pixel_size = 0.016
	_hp_bar_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hp_bar_sprite.no_depth_test = true
	_hp_bar_sprite.shaded = false
	_hp_bar_sprite.render_priority = 24
	_hp_bar_root.add_child(_hp_bar_sprite)

	_hp_label = Label3D.new()
	_hp_label.position = Vector3(0.0, 0.34, 0.0)
	_hp_label.text = "装甲车 100/100"
	_hp_label.font = FX.get_ui_font()
	_hp_label.font_size = 34
	_hp_label.outline_size = 8
	_hp_label.pixel_size = 0.011
	_hp_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hp_label.no_depth_test = true
	_hp_label.shaded = false
	_hp_label.render_priority = 25
	_hp_label.outline_render_priority = 24
	_hp_label.modulate = Palette.UI_TEXT
	_hp_label.outline_modulate = Palette.OUTLINE
	_hp_bar_root.add_child(_hp_label)


func _refresh_hp_bar() -> void:
	if _hp_bar_root == null or _hp_bar_img == null or _hp_bar_tex == null:
		return
	if _destroyed:
		_hp_bar_root.visible = false
		return
	_hp_bar_root.visible = true
	var ratio: float = clampf(float(hp) / float(maxi(max_hp, 1)), 0.0, 1.0)
	_hp_bar_img.fill(Palette.OUTLINE)
	_hp_bar_img.fill_rect(Rect2i(2, 2, 156, 14), Palette.HP_BAR_BG)
	var fill_w: int = int(roundf(156.0 * ratio))
	if fill_w > 0:
		var fill_col: Color = Palette.POLICE_ALERT_RED if ratio <= 0.35 else (Palette.INV_ACTIVE_FILL if ratio <= 0.65 else Palette.SHIRT)
		_hp_bar_img.fill_rect(Rect2i(2, 2, fill_w, 14), fill_col)
	_hp_bar_tex.update(_hp_bar_img)
	if _hp_label != null:
		_hp_label.text = "装甲车 %d/%d" % [hp, max_hp]


func _sync_transforms() -> void:
	if _hull_root != null and not _destroyed:
		_hull_root.rotation = Vector3(0.0, _hull_yaw, 0.0)
	if _turret_pivot != null and not _destroyed:
		_turret_pivot.rotation = Vector3(0.0, wrapf(_turret_yaw - _hull_yaw, -PI, PI), 0.0)
	if _barrel_mesh != null:
		_barrel_mesh.position.z = 1.65 - _barrel_recoil * 0.45


var cracks := ArmorCracks.new()
var break_left := 0.0


func take_chip_damage(panel: int, weapon: String, label: String, pos: Vector3, heavy := false) -> int:
	if _destroyed or panel <= 0:
		return 0
	var damage := panel if heavy else ArmorCracks.chip(panel)
	if break_left > 0.0:
		cracks.hits += 1
		damage = roundi(panel * ArmorCracks.break_mult())
	elif cracks.strike(self, Tuning.ARMOR_TANK_HEIGHT, weapon, Tuning.ARMOR_CRACK_STACKS):
		break_left = Tuning.ARMOR_BREAK_SEC
		cracks.shatter(global_position + Vector3.UP * Tuning.ARMOR_TANK_HEIGHT)
		damage += roundi(max_hp * Tuning.ARMOR_TANK_FRACTURE)
	damage = mini(hp, damage)
	if heavy:
		take_heavy_damage(damage, label, pos)
	else:
		hp -= damage
		SFX.play("metal_hit")
		FX.spawn_sparks(pos, Vector3.UP, Tuning.ARMOR_CHIP_SPARKS, Palette.SPARK)
		FX.spawn_popup(pos, "-%d" % damage, false, Palette.COIN)
		_refresh_hp_bar()
		if hp <= 0:
			_destroy_tank()
	return damage


func on_deflect_melee(hit_pos: Vector3, hit_dir: Vector3) -> void:
	if _destroyed:
		return
	SFX.play("metal_hit", 0.5)
	FX.spawn_sparks(hit_pos, -hit_dir, 14, Palette.SPARK)
	FX.add_trauma(0.14)
	if _deflect_popup_cd <= 0.0:
		_deflect_popup_cd = 0.75
		FX.spawn_popup(hit_pos + Vector3(0.0, 0.85, 0.0), "冲撞弹开!", false, Palette.METAL)


func take_heavy_damage(amount: int, source_label: String, hit_pos: Vector3) -> void:
	if _destroyed or amount <= 0:
		return
	hp = maxi(0, hp - amount)
	_flash_timer = 0.12
	_set_armor_flash(true)
	_refresh_hp_bar()

	SFX.play("metal_break", 0.6)
	FX.spawn_sparks(hit_pos + Vector3(0.0, 0.8, 0.0), Vector3.UP, 22, Palette.EXPLOSION_CORE)
	FX.spawn_popup(
		global_position + Vector3(0.0, 2.75, 0.0),
		"%s -%d" % [source_label, amount],
		true,
		Palette.PARRY_GOLD if source_label == "弹反炮弹" else Palette.EXPLOSION_SHOCKWAVE
	)
	FX.add_trauma(0.45)

	if hp <= 0:
		_destroy_tank()


func _set_armor_flash(active: bool) -> void:
	for mat: StandardMaterial3D in _armor_mats:
		mat.emission_enabled = active
		if active:
			mat.emission = Palette.UI_TEXT
			mat.emission_energy_multiplier = 1.8


func _destroy_tank() -> void:
	if _destroyed:
		return
	_destroyed = true
	_aiming_shell = false
	if is_instance_valid(_active_warning):
		_active_warning.queue_free()
	_active_warning = null
	_refresh_hp_bar()
	collision_layer = 0

	var death_pos: Vector3 = global_position

	# 炮塔炸飞成独立刚体残骸
	if is_instance_valid(_turret_pivot):
		var t_pos: Vector3 = _turret_pivot.global_position
		_turret_pivot.visible = false
		var t_size := Vector3(1.45, 0.62, 1.72)
		var t_mat := StandardMaterial3D.new()
		t_mat.albedo_color = Palette.TANK_TURRET.lerp(Palette.SCORCH_MARK, 0.65)
		t_mat.roughness = 0.82
		ProcTextures.apply_outline(t_mat)
		FX.spawn_debris(
			t_pos,
			Debris3D.Kind.CUSTOM_MESH,
			t_size,
			t_mat.albedo_color,
			Vector3(randf_range(-3.5, 3.5), 10.5, randf_range(-3.5, 3.5)),
			Vector3(randf_range(-6.0, 6.0), randf_range(-5.0, 5.0), randf_range(-6.0, 6.0)),
			_visual.turret_mesh,
			t_mat
		)

	# 车身焦黑并翻起
	for mat: StandardMaterial3D in _armor_mats:
		mat.emission_enabled = false
		mat.albedo_color = mat.albedo_color.lerp(Palette.SCORCH_MARK, 0.72)
		mat.roughness = 0.88
	_wreck_airborne = true
	_wreck_vel = Vector3(randf_range(-1.6, 1.6), 8.2, randf_range(-1.6, 1.6))
	_wreck_rot_vel = Vector3(randf_range(3.2, 4.8), randf_range(-2.2, 2.2), randf_range(3.6, 5.2))
	_wreck_fx_timer = 0.0
	_wreck_age = 0.0

	# 超大爆炸 + 慢镜头 + 大量奖励（钱 + 保底紫卡以上塔罗牌）
	var tree: SceneTree = get_tree()
	if tree != null:
		ExplosionSystem.detonate(tree, death_pos, 5.0, true, self, true, false)
	FX.trigger_hitstop(0.11)
	FX.trigger_slowmo(0.85)
	FX.add_trauma(1.0)

	RunState.record_police_kill("tank")
	if get_meta("reinforcement", false):
		Investigation.add_kill_progress("swat")
		destroyed.emit(self, death_pos)
		return
	Investigation.add_kill_progress("tank")
	RunState.add_cash(Tuning.TANK_DESTROY_LOSS)
	var card_hint: String = ""
	if RunState.build != null:
		var card_rec: Dictionary = RunState.build.grant_guaranteed_card(ArcanaDefs.RARITY_EPIC)
		card_hint = "  %s[%s]!" % [String(card_rec.get("name", "")), String(card_rec.get("rarity_full_name", "紫卡"))]
	FX.spawn_popup(
		death_pos + Vector3(0.0, 2.6, 0.0),
		"装甲车击毁! 损失+%s%s" % [RunState.format_money(Tuning.TANK_DESTROY_LOSS), card_hint],
		true,
		Palette.COIN
	)

	for i: int in range(36):
		var ang: float = TAU * float(i) / 36.0 + randf_range(-0.12, 0.12)
		var spd: float = randf_range(2.8, 7.2)
		FX.spawn_debris(
			death_pos + Vector3(0.0, 1.1, 0.0),
			Debris3D.Kind.GOLD_COIN,
			Vector3(0.24, 0.05, 0.24),
			Palette.COIN,
			Vector3(cos(ang) * spd, randf_range(4.5, 8.2), sin(ang) * spd),
			Vector3(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0), randf_range(-10.0, 10.0))
		)

	destroyed.emit(self, death_pos)


func _process(delta: float) -> void:
	if _destroyed:
		_process_wreckage(delta)
		return

	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		if _flash_timer <= 0.0:
			_set_armor_flash(false)

	if _barrel_recoil > 0.0:
		_barrel_recoil = maxf(0.0, _barrel_recoil - delta * 3.5)

	# 车顶红蓝警灯闪烁
	_siren_phase += delta * Tuning.POLICE_CAR_SIREN_FREQ * TAU
	var red_on: bool = sin(_siren_phase) >= 0.0
	if _siren_red_mat != null:
		_siren_red_mat.emission_energy_multiplier = 4.0 if red_on else 0.2
	if _siren_blue_mat != null:
		_siren_blue_mat.emission_energy_multiplier = 0.2 if red_on else 4.0

	_sync_transforms()


func _process_wreckage(delta: float) -> void:
	_wreck_age += delta
	if _wreck_airborne:
		_wreck_vel.y -= 19.0 * delta
		global_position += _wreck_vel * delta
		if _hull_root != null:
			_hull_root.rotation += _wreck_rot_vel * delta
		var gy: float = FX.sample_ground_y(global_position, -0.10)
		if global_position.y <= gy + 0.35 and _wreck_vel.y < 0.0:
			global_position.y = gy + 0.35
			_wreck_airborne = false
			FX.add_trauma(0.35)
			FX.spawn_dust(global_position, Vector3.UP, 18, Palette.EXPLOSION_SMOKE, Vector3(1.6, 0.4, 1.6))

	# 残骸持续冒火冒烟
	if _wreck_age <= 35.0:
		_wreck_fx_timer -= delta
		if _wreck_fx_timer <= 0.0:
			_wreck_fx_timer = 0.26
			var fx_pos: Vector3 = global_position + Vector3(randf_range(-0.9, 0.9), 0.75, randf_range(-1.1, 1.1))
			FX.spawn_fire_puff(fx_pos, 1.05)
			FX.spawn_smoke(fx_pos + Vector3(0.0, 0.45, 0.0), 4)


func tick_armor(delta: float) -> void:
	break_left = maxf(0.0, break_left - delta)
	cracks.tick(delta, self, Tuning.ARMOR_TANK_HEIGHT, break_left > 0.0)


func _physics_process(delta: float) -> void:
	if _destroyed or RunState.run_ended or not is_instance_valid(_player):
		return

	tick_armor(delta)
	if _ram_cd > 0.0:
		_ram_cd = maxf(0.0, _ram_cd - delta)
	if _post_ram_slow_timer > 0.0:
		_post_ram_slow_timer = maxf(0.0, _post_ram_slow_timer - delta)
	if _deflect_popup_cd > 0.0:
		_deflect_popup_cd = maxf(0.0, _deflect_popup_cd - delta)
	if _breach_signal_cd > 0.0:
		_breach_signal_cd = maxf(0.0, _breach_signal_cd - delta)

	var p_pos: Vector3 = _player.global_position
	var to_p := Vector3(p_pos.x - global_position.x, 0.0, p_pos.z - global_position.z)
	var dist_p: float = to_p.length()

	# 1. 车身平滑转向并直冲玩家（直接碾墙进屋）
	if dist_p > 0.35:
		var target_yaw: float = atan2(to_p.x, to_p.z)
		_hull_yaw = _move_angle_toward(_hull_yaw, target_yaw, Tuning.TANK_TURN_SPEED * delta)

	var fwd := Vector3(sin(_hull_yaw), 0.0, cos(_hull_yaw))
	var drive_speed: float = Tuning.TANK_SPEED * (0.55 if _aiming_shell else 1.0)
	if _post_ram_slow_timer > 0.0:
		drive_speed *= 0.35
	var next_pos: Vector3 = global_position + fwd * (drive_speed * delta)
	next_pos.x = clampf(next_pos.x, _bounds.position.x + 2.2, _bounds.end.x - 2.2)
	next_pos.z = clampf(next_pos.z, _bounds.position.y + 2.2, _bounds.end.y - 2.2)
	var gy: float = FX.sample_ground_y(next_pos, -0.10)
	next_pos.y = lerpf(global_position.y, gy, clampf(delta * 12.0, 0.0, 1.0))
	global_position = next_pos

	# 2. 碾碎沿途所有墙板（石膏墙、砖墙、卷帘门）和家具/路边车辆
	_crush_obstacles(fwd)

	# 3. 冲撞玩家判定
	_check_ram_player(fwd)

	# 4. 炮塔独立追踪玩家 & 定时预警开炮
	var aim_pos: Vector3 = _warn_target_pos if _aiming_shell else p_pos
	var to_aim := Vector3(aim_pos.x - global_position.x, 0.0, aim_pos.z - global_position.z)
	if to_aim.length_squared() > 0.04:
		var desired_t_yaw: float = atan2(to_aim.x, to_aim.z)
		_turret_yaw = _move_angle_toward(_turret_yaw, desired_t_yaw, Tuning.TANK_TURRET_TURN_SPEED * delta)

	if _aiming_shell:
		_warn_timer -= delta
		if _warn_timer <= 0.0:
			_fire_cannon_shell()
	else:
		_fire_cd -= delta
		if _fire_cd <= 0.0 and dist_p >= 2.8 and dist_p <= 28.0:
			_start_shell_warning(p_pos)


func _crush_obstacles(fwd: Vector3) -> void:
	var probe_center: Vector3 = global_position + fwd * 0.55
	var crush_r_wall: float = 2.15
	var crush_r_prop: float = 2.05

	# 1. 撞穿石膏墙、砖墙与金属卷帘门
	var near_t: Dictionary = SpatialQuery.nearby_targets(get_world_3d(), probe_center, crush_r_wall + 1.2, crush_r_wall + 1.2)
	var walls_snap: Array = near_t["wall_panels"]
	for w_v: Variant in walls_snap:
		if not is_instance_valid(w_v) or not (w_v is Node3D):
			continue
		var wp: Node3D = w_v as Node3D
		if wp.has_method("is_broken") and bool(wp.call("is_broken")):
			continue
		if bool(wp.get(&"is_lintel")):
			continue
		if not wp.has_method("get_closest_point_to"):
			continue
		var closest_w: Vector3 = wp.call("get_closest_point_to", Vector3(probe_center.x, 1.0, probe_center.z)) as Vector3
		var d_w: float = Vector2(closest_w.x - probe_center.x, closest_w.z - probe_center.z).length()
		if d_w <= crush_r_wall:
			var w_max: int = int(wp.get(&"max_hp"))
			wp.call("take_hit", maxi(w_max, 18), fwd, closest_w, true, false, true)
			FX.add_trauma(0.32)
			FX.spawn_dust(closest_w, fwd, 14, Palette.WALL_BRICK_DUST, Vector3(0.6, 0.6, 0.6))
			if _breach_signal_cd <= 0.0:
				_breach_signal_cd = 0.25
				wall_breached.emit(self, closest_w)

	# 2. 碾碎家具与路边停放车辆
	var breakables_snap: Array = near_t["breakables"]
	for b_v: Variant in breakables_snap:
		if not is_instance_valid(b_v) or not (b_v is Node3D):
			continue
		var b3d: Node3D = b_v as Node3D
		if b3d.has_method("is_broken") and bool(b3d.call("is_broken")):
			continue
		var b_type: int = int(b3d.get(&"mat_type"))
		if b_type == BreakableMaterials.Type.CAMERA:
			continue
		if not b3d.has_method("get_closest_point_to"):
			continue
		var closest_b: Vector3 = b3d.call("get_closest_point_to", Vector3(probe_center.x, 0.8, probe_center.z)) as Vector3
		var d_b: float = Vector2(closest_b.x - probe_center.x, closest_b.z - probe_center.z).length()
		if d_b <= crush_r_prop:
			# 已经起火的车辆不再重复撞击，让它顺利爆炸
			if (b_type == BreakableMaterials.Type.CAR or b_type == BreakableMaterials.Type.POLICE_CAR or b_type == BreakableMaterials.Type.NEWS_VAN) and b3d.has_method("is_car_burning") and bool(b3d.call("is_car_burning")):
				continue
			var b_max: int = int(b3d.get(&"max_hp"))
			b3d.call("take_hit", maxi(b_max, 12), fwd, closest_b, false, 2.2, true)


func _check_ram_player(fwd: Vector3) -> void:
	if _ram_cd > 0.0 or not is_instance_valid(_player):
		return
	if _player.has_method("is_airborne") and bool(_player.call("is_airborne")):
		return
	var to_p := Vector3(_player.global_position.x - global_position.x, 0.0, _player.global_position.z - global_position.z)
	if to_p.length() > 2.25:
		return
	_ram_cd = Tuning.TANK_RAM_COOLDOWN
	_post_ram_slow_timer = Tuning.TANK_RAM_POST_SLOW_SEC
	var push_dir: Vector3 = to_p.normalized() if to_p.length_squared() > 0.001 else fwd
	if _player.has_method("take_damage"):
		var dmg_mult: float = (RunState.build.get_police_damage_mult() if RunState.build != null else 1.0) * Investigation.get_police_damage_mult()
		var final_dmg: int = mini(Tuning.TANK_RAM_DAMAGE_CAP, maxi(1, int(roundf(float(Tuning.TANK_RAM_DAMAGE) * dmg_mult))))
		_player.call("take_damage", final_dmg, global_position, 0.0, 0.0, 1.0, true, "tank_ram")
	if _player.has_method("apply_external_knockback"):
		_player.call("apply_external_knockback", push_dir, Tuning.TANK_RAM_KNOCKBACK_DIST, 0.30)
	SFX.play("dash_bonk", 1.2)
	FX.add_trauma(0.55)
	FX.spawn_sparks(_player.global_position + Vector3(0.0, 0.9, 0.0), push_dir, 14, Palette.EXPLOSION_SHOCKWAVE)


func _start_shell_warning(player_pos: Vector3) -> void:
	_aiming_shell = true
	_warn_timer = Tuning.TANK_SHELL_WARN_DURATION
	var gy: float = FX.sample_ground_y(player_pos, 0.0)
	_warn_target_pos = Vector3(player_pos.x, gy + 0.04, player_pos.z)

	if is_instance_valid(_active_warning):
		_active_warning.queue_free()
	var vfx_layer: Node3D = FX.get_vfx_layer()
	if is_instance_valid(vfx_layer):
		_active_warning = ShellWarningCircle.new()
		_active_warning.name = "TankShellWarning"
		_active_warning.position = _warn_target_pos
		_active_warning.setup_warning(Tuning.TANK_SHELL_BLAST_RADIUS, Tuning.TANK_SHELL_WARN_DURATION)
		vfx_layer.add_child(_active_warning)

	shell_warning_started.emit(self, _warn_target_pos)


func _fire_cannon_shell() -> void:
	_aiming_shell = false
	_fire_cd = Tuning.TANK_FIRE_INTERVAL
	_barrel_recoil = 1.0

	var muzzle_pos: Vector3 = _muzzle_marker.global_position if is_instance_valid(_muzzle_marker) else (global_position + Vector3(0.0, 1.9, 0.0))
	var vfx_layer: Node3D = FX.get_vfx_layer()
	var shell_parent: Node3D = vfx_layer if is_instance_valid(vfx_layer) else get_parent() as Node3D

	SFX.play("tank_cannon", 1.5)
	FX.add_trauma(0.36)
	FX.spawn_sparks(muzzle_pos, Vector3(sin(_turret_yaw), 0.15, cos(_turret_yaw)), 18, Palette.EXPLOSION_CORE)
	FX.spawn_smoke(muzzle_pos, 8)

	if is_instance_valid(shell_parent):
		var shell: PoliceProjectile = ProjectileScript.new() as PoliceProjectile
		shell.name = "TankShell_%d" % Time.get_ticks_msec()
		var warn_ref: Node3D = _active_warning
		_active_warning = null
		shell_parent.add_child(shell)
		shell.setup_shell(muzzle_pos, _warn_target_pos + Vector3(0.0, 0.35, 0.0), Tuning.TANK_SHELL_SPEED, self, warn_ref)
		shell_fired.emit(self, shell)
	else:
		if is_instance_valid(_active_warning):
			_active_warning.queue_free()
		_active_warning = null


static func _move_angle_toward(cur_ang: float, target_ang: float, max_step: float) -> float:
	var diff: float = wrapf(target_ang - cur_ang, -PI, PI)
	if absf(diff) <= max_step:
		return target_ang
	return cur_ang + signf(diff) * max_step
