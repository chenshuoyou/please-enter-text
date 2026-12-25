class_name PoliceHelicopter
extends Node3D

# 警用直升机（第 5 格通缉令、装甲车进场 20 秒后到场）：
# - 在玩家头顶约 5m 高处盘旋跟随，带螺旋桨声与地面影子、悬浮血条（100 HP）
# - 探照灯：白色光锥照在地上缓慢追踪玩家；玩家在室外被照到时破案进度暴涨且全员知晓位置；躲进楼里屋顶遮挡则照不到
# - 攻击：每 8 秒一轮 3 发机枪扫射（带红色瞄准线，子弹可被弹反打中直升机 -10）
# - 打地面 Boss 的攻击全都打得到它（近战、枪、招式、卡牌、炸弹），只看水平距离；炸弹跳撞它额外疼
# - 击毁：冒烟打转坠落 -> 砸地大爆炸震碎半径 5m 内所有墙板 -> 慢镜头 -> 破案倒退 2 格 -> 掉 ¥6000

signal searchlight_spotted(heli: PoliceHelicopter, player_pos: Vector3)
signal damaged(heli: PoliceHelicopter, amount: int, source: String)
signal crashed(heli: PoliceHelicopter, crash_pos: Vector3)

const ProjectileScript = preload("res://police/projectile.gd")

const HIT_RADIUS := 2.4

var max_hp: int = 100
var _hurt_fx_cd: float = 0.0
var _recoil: float = 0.0 # 挨打时机身晃一下
var hp: int = 100

var _player: Node3D = null
var _world: Node = null
var _bounds: Rect2 = Rect2(-35.0, -25.0, 70.0, 50.0)

var _crashing: bool = false
var _destroyed: bool = false
var _built: bool = false

var _orbit_angle: float = 0.0
var _rotor_sfx_timer: float = 0.0
var _siren_phase: float = 0.0
var _flash_timer: float = 0.0
var _ram_hit_cd: float = 0.0

# 探照灯状态
var _light_ground_pos: Vector3 = Vector3.ZERO
var _light_lit_player: bool = false
var _spotted_emit_cd: float = 0.0

# 每 8 秒一轮 3 发机枪扫射
var _mg_cd: float = 4.5
var _mg_burst_left: int = 0
var _mg_aim_timer: float = 0.0
var _mg_aim_duration: float = 0.6
var _mg_target_pos: Vector3 = Vector3.ZERO

# 坠落演出
var _crash_vel: Vector3 = Vector3.ZERO
var _crash_fx_timer: float = 0.0
var _wreck_age: float = 0.0

var _visual: HeliVisual = null
var _wash_t: float = 0.0
var _vel: Vector3 = Vector3.ZERO # 上一帧实际飞了多快，拿来压机身
var _body_root: Node3D = null
var _main_rotor: Node3D = null
var _tail_rotor: Node3D = null
var _gun_muzzle: Node3D = null
var _belly_lamp: Node3D = null
var _body_mats: Array[StandardMaterial3D] = []
var _strobe_red_mat: StandardMaterial3D = null
var _strobe_blue_mat: StandardMaterial3D = null

var _ground_shadow: MeshInstance3D = null
var _light_cone: MeshInstance3D = null
var _light_cone_mat: StandardMaterial3D = null
var _light_disc: MeshInstance3D = null
var _light_disc_mat: StandardMaterial3D = null
var _mg_laser: MeshInstance3D = null
var _mg_laser_mat: StandardMaterial3D = null

var _hp_bar_root: Node3D = null
var _hp_bar_sprite: Sprite3D = null
var _hp_bar_img: Image = null
var _hp_bar_tex: ImageTexture = null
var _hp_label: Label3D = null


func setup(p_player: Node3D, p_world: Node, p_bounds: Rect2, start_pos: Vector3, hp_mult: float = 1.0) -> void:
	_player = p_player
	_world = p_world
	_bounds = p_bounds
	max_hp = maxi(Tuning.HELI_MAX_HP, int(roundf(float(Tuning.HELI_MAX_HP) * maxf(hp_mult, 1.0))))
	if get_meta("reinforcement", false):
		max_hp = roundi(max_hp * Tuning.HEAVY_HP)
	hp = max_hp
	_mg_cd = 3.8
	global_position = Vector3(start_pos.x, Tuning.HELI_HOVER_HEIGHT, start_pos.z)
	if is_instance_valid(_player):
		_light_ground_pos = Vector3(_player.global_position.x, 0.0, _player.global_position.z)
	else:
		_light_ground_pos = Vector3(start_pos.x, 0.0, start_pos.z)
	if is_inside_tree() and not _built:
		_build_visuals()
	_refresh_hp_bar()


func _ready() -> void:
	add_to_group(&"helicopters")
	if not _built:
		_build_visuals()
	_refresh_hp_bar()


func _exit_tree() -> void:
	Investigation.set_searchlight_active(false)


func is_destroyed() -> bool:
	return _destroyed or _crashing


func is_defeated() -> bool:
	return is_destroyed()


func get_hit_radius() -> float:
	return HIT_RADIUS


func is_crashing() -> bool:
	return _crashing


func get_hp() -> int:
	return hp


func _build_visuals() -> void:
	_built = true
	_body_mats.clear()

	# 外观全部在 heli_visual.gd；这里只接管会动、会闪、会烧焦的部分
	_visual = HeliVisual.new()
	_visual.name = "HeliBodyRoot"
	add_child(_visual)
	_visual.build()
	_body_root = _visual
	_body_mats = _visual.armor_mats
	_strobe_red_mat = _visual.siren_red
	_strobe_blue_mat = _visual.siren_blue
	_main_rotor = _visual.main_rotor
	_tail_rotor = _visual.tail_rotor
	_gun_muzzle = _visual.muzzle
	_belly_lamp = _visual.lamp

	# 地面柔影（top_level 紧贴正下方地面，帮助玩家判断炸弹跳起跳点）
	_ground_shadow = MeshInstance3D.new()
	_ground_shadow.name = "HeliGroundShadow"
	_ground_shadow.top_level = true
	_ground_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sh_plane := PlaneMesh.new()
	sh_plane.size = Vector2(4.4, 4.4)
	_ground_shadow.mesh = sh_plane
	var sh_mat := StandardMaterial3D.new()
	sh_mat.albedo_texture = ProcTextures.get_soft_shadow_texture()
	sh_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.85)
	sh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ground_shadow.material_override = sh_mat
	add_child(_ground_shadow)

	# 白色探照灯光锥 + 地面光圈（top_level 独立定位）
	_light_cone = MeshInstance3D.new()
	_light_cone.name = "SearchlightCone"
	_light_cone.top_level = true
	_light_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cone_cyl := CylinderMesh.new()
	cone_cyl.top_radius = 0.24
	cone_cyl.bottom_radius = Tuning.HELI_LIGHT_RADIUS
	cone_cyl.height = 1.0
	cone_cyl.radial_segments = 20
	cone_cyl.cap_top = false
	cone_cyl.cap_bottom = false
	_light_cone.mesh = cone_cyl
	_light_cone_mat = StandardMaterial3D.new()
	_light_cone_mat.albedo_color = Color(Palette.HELI_SEARCHLIGHT.r, Palette.HELI_SEARCHLIGHT.g, Palette.HELI_SEARCHLIGHT.b, 0.16)
	_light_cone_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_light_cone_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_light_cone_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_light_cone_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_light_cone_mat.emission_enabled = true
	_light_cone_mat.emission = Palette.HELI_SEARCHLIGHT
	_light_cone_mat.emission_energy_multiplier = 0.85
	_light_cone.material_override = _light_cone_mat
	add_child(_light_cone)

	_light_disc = MeshInstance3D.new()
	_light_disc.name = "SearchlightDisc"
	_light_disc.top_level = true
	_light_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var disc_cyl := CylinderMesh.new()
	disc_cyl.top_radius = Tuning.HELI_LIGHT_RADIUS
	disc_cyl.bottom_radius = Tuning.HELI_LIGHT_RADIUS
	disc_cyl.height = 0.025
	disc_cyl.radial_segments = 24
	_light_disc.mesh = disc_cyl
	_light_disc_mat = StandardMaterial3D.new()
	_light_disc_mat.albedo_color = Color(Palette.HELI_SEARCHLIGHT.r, Palette.HELI_SEARCHLIGHT.g, Palette.HELI_SEARCHLIGHT.b, 0.30)
	_light_disc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_light_disc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_light_disc_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_light_disc_mat.emission_enabled = true
	_light_disc_mat.emission = Palette.HELI_SEARCHLIGHT
	_light_disc_mat.emission_energy_multiplier = 1.45
	_light_disc.material_override = _light_disc_mat
	add_child(_light_disc)

	# 机枪扫射红色瞄准线（top_level）
	_mg_laser = MeshInstance3D.new()
	_mg_laser.name = "HeliMGLaser"
	_mg_laser.top_level = true
	_mg_laser.visible = false
	_mg_laser.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var l_box := BoxMesh.new()
	l_box.size = Vector3(0.055, 0.055, 1.0)
	_mg_laser.mesh = l_box
	_mg_laser_mat = StandardMaterial3D.new()
	_mg_laser_mat.albedo_color = Color(Palette.SWAT_LASER_RED.r, Palette.SWAT_LASER_RED.g, Palette.SWAT_LASER_RED.b, 0.85)
	_mg_laser_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mg_laser_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mg_laser_mat.emission_enabled = true
	_mg_laser_mat.emission = Palette.SWAT_LASER_RED
	_mg_laser_mat.emission_energy_multiplier = 4.2
	_mg_laser.material_override = _mg_laser_mat
	add_child(_mg_laser)

	# 头顶血条
	_hp_bar_root = Node3D.new()
	_hp_bar_root.name = "HeliHPBar"
	_hp_bar_root.position = Vector3(0.0, 1.85, 0.0)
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
	_hp_label.text = "直升机 100/100"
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
	if _crashing or _destroyed:
		_hp_bar_root.visible = false
		return
	_hp_bar_root.visible = true
	var ratio: float = clampf(float(hp) / float(maxi(max_hp, 1)), 0.0, 1.0)
	_hp_bar_img.fill(Palette.OUTLINE)
	_hp_bar_img.fill_rect(Rect2i(2, 2, 156, 14), Palette.HP_BAR_BG)
	var fill_w: int = int(roundf(156.0 * ratio))
	if fill_w > 0:
		var fill_col: Color = Palette.POLICE_ALERT_RED if ratio <= 0.35 else (Palette.INV_ACTIVE_FILL if ratio <= 0.65 else Palette.ARCANA_CHARIOT)
		_hp_bar_img.fill_rect(Rect2i(2, 2, fill_w, 14), fill_col)
	_hp_bar_tex.update(_hp_bar_img)
	if _hp_label != null:
		_hp_label.text = "直升机 %d/%d" % [hp, max_hp]


## 两种叫法都认：(伤害, 来源, 位置) 和打地面 Boss 用的 (伤害, 方向, 位置, 来源, 重击)
func take_damage(amount: int, a: Variant, hit_at: Vector3, label: String = "", _heavy: bool = false) -> void:
	if _crashing or _destroyed or amount <= 0:
		return
	var source_label: String = a if a is String else label
	var hit_pos: Vector3 = Vector3(lerpf(global_position.x, hit_at.x, 0.4), global_position.y - 0.3, lerpf(global_position.z, hit_at.z, 0.4)) # 火花冒在机身上，不在地上
	hp = maxi(0, hp - amount)
	_flash_timer = 0.14
	_set_body_flash(true)
	_refresh_hp_bar()

	var big: bool = amount >= 40 or _hurt_fx_cd <= 0.0 # 连着打的小伤害别每下都震屏
	SFX.play("metal_break" if big else "metal_hit", 0.5 if big else -4.0)
	FX.spawn_sparks(hit_pos, Vector3.UP, 24 if big else 8, Palette.EXPLOSION_CORE)
	_recoil = minf(_recoil + 0.35, 1.0)
	if big:
		_hurt_fx_cd = 0.3
		FX.spawn_smoke(global_position, 6)
		FX.add_trauma(0.3)
		FX.trigger_hitstop(0.04)
	FX.spawn_popup(
		global_position + Vector3(0.0, 1.25, 0.0),
		"%s -%d" % [source_label, amount],
		true,
		Palette.PARRY_GOLD if source_label == "弹反" else Palette.EXPLOSION_SHOCKWAVE
	)
	damaged.emit(self, amount, source_label)

	if hp <= 0:
		_begin_crash()


func try_bomb_jump_ram(player_pos: Vector3) -> bool:
	if _crashing or _destroyed or _ram_hit_cd > 0.0:
		return false
	var p_center: Vector3 = player_pos + Vector3(0.0, 0.9, 0.0)
	var dist_3d: float = p_center.distance_to(global_position)
	var dist_xz: float = Vector2(p_center.x - global_position.x, p_center.z - global_position.z).length()
	var dy: float = absf(p_center.y - global_position.y)
	if dist_3d <= Tuning.HELI_RAM_RADIUS + 0.35 or (dist_xz <= Tuning.HELI_RAM_RADIUS and dy <= 2.35):
		_ram_hit_cd = 0.85
		take_damage(Tuning.HELI_BOMB_JUMP_RAM_DAMAGE, "炸弹跳撞击", p_center)
		return true
	return false


func _set_body_flash(active: bool) -> void:
	for mat: StandardMaterial3D in _body_mats:
		mat.emission_enabled = active
		if active:
			mat.emission = Palette.UI_TEXT
			mat.emission_energy_multiplier = 2.0


func _begin_crash() -> void:
	if _crashing or _destroyed:
		return
	_crashing = true
	_mg_burst_left = 0
	if _mg_laser != null:
		_mg_laser.visible = false
	if _light_cone != null:
		_light_cone.visible = false
	if _light_disc != null:
		_light_disc.visible = false
	Investigation.set_searchlight_active(false)
	_refresh_hp_bar()

	_crash_vel = Vector3(cos(_orbit_angle) * 2.4, -1.6, sin(_orbit_angle) * 2.4)
	_crash_fx_timer = 0.0
	SFX.play("car_explode", 0.5)
	FX.trigger_slowmo(1.35)
	FX.add_trauma(0.68)
	FX.spawn_popup(global_position + Vector3(0.0, 1.4, 0.0), "直升机失控坠落!", true, Palette.EXPLOSION_FIRE)


func _on_crash_impact(ground_y: float) -> void:
	_crashing = false
	_destroyed = true
	_wreck_age = 0.0
	global_position.y = ground_y + 0.42
	if _ground_shadow != null:
		_ground_shadow.visible = false

	var crash_pos: Vector3 = Vector3(global_position.x, ground_y, global_position.z)

	# 焦黑残骸定格在坠毁点
	_visual.wreck()
	for mat: StandardMaterial3D in _body_mats:
		mat.emission_enabled = false
		mat.albedo_color = mat.albedo_color.lerp(Palette.SCORCH_MARK, 0.78)
		mat.roughness = 0.90
	if _body_root != null:
		_body_root.rotation = Vector3(deg_to_rad(24.0), _body_root.rotation.y, deg_to_rad(-34.0))

	# 坠毁点半径 5m 内所有墙板全碎！
	var crash_r: float = Tuning.HELI_CRASH_WALL_RADIUS
	var walls_snap: Array = get_tree().get_nodes_in_group(&"wall_panels").duplicate()
	for w_v: Variant in walls_snap:
		if not is_instance_valid(w_v) or not (w_v is Node3D):
			continue
		var wp: Node3D = w_v as Node3D
		if wp.has_method("is_broken") and bool(wp.call("is_broken")):
			continue
		if not wp.has_method("get_closest_point_to"):
			continue
		var cw: Vector3 = wp.call("get_closest_point_to", crash_pos + Vector3(0.0, 1.0, 0.0)) as Vector3
		var d_xz: float = Vector2(cw.x - crash_pos.x, cw.z - crash_pos.z).length()
		if d_xz <= crash_r:
			var out_d := Vector3(cw.x - crash_pos.x, 0.0, cw.z - crash_pos.z)
			out_d = out_d.normalized() if out_d.length_squared() > 0.001 else Vector3.RIGHT
			var w_max: int = int(wp.get(&"max_hp"))
			wp.call("take_hit", maxi(w_max, 24), out_d, cw, false, true, true)

	# 大爆炸 + 全屏慢镜头 + 大量奖励（钱 + 保底紫卡以上塔罗牌）
	var tree: SceneTree = get_tree()
	if tree != null:
		ExplosionSystem.detonate(tree, crash_pos, crash_r, true, self, true, false)
	SFX.play("car_explode", 3.0)
	FX.trigger_hitstop(0.12)
	FX.trigger_slowmo(0.85)
	FX.add_trauma(1.0)

	RunState.record_police_kill("heli")
	if get_meta("reinforcement", false):
		Investigation.add_kill_progress("swat")
		crashed.emit(self, crash_pos)
		return
	Investigation.add_kill_progress("heli")
	RunState.add_cash(Tuning.HELI_DESTROY_LOSS)
	var card_hint: String = ""
	if RunState.build != null:
		var card_rec: Dictionary = RunState.build.grant_guaranteed_card(ArcanaDefs.RARITY_EPIC)
		card_hint = "  %s[%s]!" % [String(card_rec.get("name", "")), String(card_rec.get("rarity_full_name", "紫卡"))]
	FX.spawn_popup(
		crash_pos + Vector3(0.0, 2.8, 0.0),
		"直升机坠毁! 损失+%s%s" % [RunState.format_money(Tuning.HELI_DESTROY_LOSS), card_hint],
		true,
		Palette.COIN
	)

	for i: int in range(48):
		var ang: float = TAU * float(i) / 48.0 + randf_range(-0.1, 0.1)
		var spd: float = randf_range(3.0, 8.2)
		FX.spawn_debris(
			crash_pos + Vector3(0.0, 1.0, 0.0),
			Debris3D.Kind.GOLD_COIN,
			Vector3(0.24, 0.05, 0.24),
			Palette.COIN,
			Vector3(cos(ang) * spd, randf_range(5.0, 9.2), sin(ang) * spd),
			Vector3(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0), randf_range(-10.0, 10.0))
		)

	crashed.emit(self, crash_pos)


func _is_player_under_roof() -> bool:
	if not is_instance_valid(_player):
		return false
	if _player.global_position.y >= 2.6:
		return false
	if is_instance_valid(_world) and _world.has_method("get_current_building_id"):
		return not String(_world.call("get_current_building_id")).is_empty()
	return false


func _process(delta: float) -> void:
	if _destroyed:
		_wreck_age += delta
		if _wreck_age <= 35.0:
			_crash_fx_timer -= delta
			if _crash_fx_timer <= 0.0:
				_crash_fx_timer = 0.25
				var fp: Vector3 = global_position + Vector3(randf_range(-1.1, 1.1), 0.55, randf_range(-1.1, 1.1))
				FX.spawn_fire_puff(fp, 1.15)
				FX.spawn_smoke(fp + Vector3(0.0, 0.5, 0.0), 5)
		return

	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		if _flash_timer <= 0.0:
			_set_body_flash(false)

	# 旋翼、探照灯座；旋翼风把地上的灰一圈圈吹开
	_visual.spin(delta, 0.45 if _crashing else 1.0)
	if not _crashing:
		_visual.aim_lamp(_light_ground_pos)
		_wash_t -= delta
		if _wash_t <= 0.0:
			_wash_t = 0.55
			var under: Vector3 = Vector3(global_position.x, FX.sample_ground_y(global_position, 0.0) + 0.1, global_position.z)
			for i: int in range(4):
				var a: float = randf() * TAU
				var d := Vector3(cos(a), 0.0, sin(a))
				FX.spawn_dust(under + d * 2.2, d, 2, Palette.RUBBLE_DUST, Vector3(0.3, 0.1, 0.3))

	# 频闪灯
	_siren_phase += delta * 6.0 * TAU
	var r_on: bool = sin(_siren_phase) >= 0.0
	if _strobe_red_mat != null:
		_strobe_red_mat.emission_energy_multiplier = 4.2 if r_on else 0.15
	if _strobe_blue_mat != null:
		_strobe_blue_mat.emission_energy_multiplier = 0.15 if r_on else 4.2

	# 地面影子更新
	var gy: float = FX.sample_ground_y(global_position, 0.0)
	if _ground_shadow != null:
		_ground_shadow.visible = true
		_ground_shadow.global_position = Vector3(global_position.x, gy + 0.028, global_position.z)
		var h_ratio: float = clampf((global_position.y - gy) / maxf(Tuning.HELI_HOVER_HEIGHT, 1.0), 0.3, 1.2)
		var sc: float = lerpf(1.25, 0.85, clampf(h_ratio, 0.0, 1.0))
		_ground_shadow.scale = Vector3(sc, 1.0, sc)


func _physics_process(delta: float) -> void:
	if _destroyed or RunState.run_ended:
		if RunState.run_ended:
			Investigation.set_searchlight_active(false)
			if _mg_laser != null:
				_mg_laser.visible = false
		return

	if _crashing:
		_crash_vel.y -= 11.5 * delta
		global_position += _crash_vel * delta
		global_position.x = clampf(global_position.x, _bounds.position.x + 2.5, _bounds.end.x - 2.5)
		global_position.z = clampf(global_position.z, _bounds.position.y + 2.5, _bounds.end.y - 2.5)
		if _body_root != null:
			_body_root.rotation.y += delta * 12.5
			_body_root.rotation.x = deg_to_rad(28.0) * sin(_wreck_age * 7.0 + 0.8)
			_body_root.rotation.z = deg_to_rad(36.0)
		_wreck_age += delta
		_crash_fx_timer -= delta
		if _crash_fx_timer <= 0.0:
			_crash_fx_timer = 0.075
			FX.spawn_fire_puff(global_position, 1.1)
			FX.spawn_smoke(global_position + Vector3(0.0, 0.3, 0.0), 4)
		var gy: float = FX.sample_ground_y(global_position, 0.0)
		if global_position.y <= gy + 0.58:
			_on_crash_impact(gy)
		return

	if not is_instance_valid(_player):
		return

	_hurt_fx_cd -= delta
	_recoil = move_toward(_recoil, 0.0, delta * 2.2)
	if _ram_hit_cd > 0.0:
		_ram_hit_cd = maxf(0.0, _ram_hit_cd - delta)
	if _spotted_emit_cd > 0.0:
		_spotted_emit_cd = maxf(0.0, _spotted_emit_cd - delta)

	# 螺旋桨循环音效
	_rotor_sfx_timer -= delta
	if _rotor_sfx_timer <= 0.0:
		_rotor_sfx_timer = 0.38
		SFX.play("heli_rotor", -5.5)

	# 1. 在玩家头顶 5m 处缓慢盘旋跟随
	_orbit_angle += delta * 0.72
	var p_pos: Vector3 = _player.global_position
	var desired_x: float = p_pos.x + cos(_orbit_angle) * Tuning.HELI_ORBIT_RADIUS
	var desired_z: float = p_pos.z + sin(_orbit_angle) * Tuning.HELI_ORBIT_RADIUS
	desired_x = clampf(desired_x, _bounds.position.x + 3.0, _bounds.end.x - 3.0)
	desired_z = clampf(desired_z, _bounds.position.y + 3.0, _bounds.end.y - 3.0)
	var desired_pos := Vector3(desired_x, Tuning.HELI_HOVER_HEIGHT, desired_z)

	var to_dest: Vector3 = desired_pos - global_position
	var move_step: Vector3 = to_dest.limit_length(Tuning.HELI_FOLLOW_SPEED * delta)
	global_position += move_step
	_vel = _vel.lerp(move_step / maxf(delta, 0.001), minf(delta * 3.0, 1.0))
	global_position.y = lerpf(global_position.y, Tuning.HELI_HOVER_HEIGHT + 0.16 * sin(_orbit_angle * 5.0), minf(delta * 4.0, 1.0)) # 悬停时轻轻上下浮

	if _body_root != null:
		var look_xz := Vector3(p_pos.x - global_position.x, 0.0, p_pos.z - global_position.z)
		if look_xz.length_squared() > 0.04:
			var target_yaw: float = atan2(look_xz.x, look_xz.z)
			var diff: float = wrapf(target_yaw - _body_root.rotation.y, -PI, PI)
			_body_root.rotation.y += clampf(diff, -delta * 2.8, delta * 2.8)
		# 往哪边飞就往哪边压：前飞低头，侧飞侧倾
		var lv: Vector3 = _vel.rotated(Vector3.UP, -_body_root.rotation.y)
		_body_root.rotation.x = lerpf(_body_root.rotation.x, clampf(0.05 + lv.z * 0.055, -0.22, 0.36), minf(delta * 3.5, 1.0))
		_body_root.rotation.z = lerpf(_body_root.rotation.z, clampf(-lv.x * 0.065, -0.38, 0.38), minf(delta * 3.0, 1.0)) + sin(_orbit_angle * 60.0) * _recoil * 0.05

	# 2. 探照灯缓慢追踪玩家地面位置（玩家进楼被屋顶遮挡则照不到）
	_update_searchlight(delta, p_pos)

	# 3. 每 8 秒一轮 3 发机枪扫射（带红色瞄准线）
	_update_machine_gun(delta, p_pos)


func _update_searchlight(delta: float, p_pos: Vector3) -> void:
	var target_xz := Vector3(p_pos.x, 0.0, p_pos.z)
	var diff_l := Vector3(target_xz.x - _light_ground_pos.x, 0.0, target_xz.z - _light_ground_pos.z)
	if diff_l.length_squared() > 0.001:
		var step_l: Vector3 = diff_l.limit_length(Tuning.HELI_LIGHT_TRACK_SPEED * delta)
		_light_ground_pos.x += step_l.x
		_light_ground_pos.z += step_l.z
	_light_ground_pos.y = FX.sample_ground_y(_light_ground_pos, 0.0)

	var under_roof: bool = _is_player_under_roof()
	var dist_to_light: float = Vector2(p_pos.x - _light_ground_pos.x, p_pos.z - _light_ground_pos.z).length()
	var lit_now: bool = (not under_roof) and (dist_to_light <= Tuning.HELI_LIGHT_RADIUS)

	_light_lit_player = lit_now
	Investigation.set_searchlight_active(lit_now)
	if lit_now:
		Investigation.report_player_seen(p_pos, Tuning.HELI_LIGHT_INVESTIGATION_RATE, delta, true)
		if _spotted_emit_cd <= 0.0:
			_spotted_emit_cd = 1.5
			searchlight_spotted.emit(self, p_pos)

	# 视觉更新：光锥从机腹连到地面光圈，照到玩家时变成醒目暖白高亮
	var col: Color = Palette.HELI_SEARCHLIGHT_ALERT if lit_now else Palette.HELI_SEARCHLIGHT
	if _light_disc != null and _light_disc_mat != null:
		_light_disc.visible = true
		_light_disc.global_position = _light_ground_pos + Vector3(0.0, 0.036, 0.0)
		_light_disc_mat.albedo_color = Color(col.r, col.g, col.b, 0.44 if lit_now else 0.26)
		_light_disc_mat.emission = col
		_light_disc_mat.emission_energy_multiplier = 2.6 if lit_now else 1.25

	if _light_cone != null and _light_cone_mat != null and is_instance_valid(_belly_lamp) and _light_cone.is_inside_tree():
		var start_p: Vector3 = _belly_lamp.global_position
		var end_p: Vector3 = _light_ground_pos + Vector3(0.0, 0.04, 0.0)
		var vec: Vector3 = end_p - start_p
		var seg_len: float = maxf(vec.length(), 0.2)
		var dir_down: Vector3 = vec / seg_len
		# CylinderMesh 默认沿 +Y，top 在 +0.5，bottom 在 -0.5；把 +Y 对齐到 -dir_down 即可让小端在机腹、大端在地面
		var y_axis: Vector3 = -dir_down
		var ref_v: Vector3 = Vector3.FORWARD if absf(y_axis.dot(Vector3.FORWARD)) < 0.94 else Vector3.RIGHT
		var x_axis: Vector3 = y_axis.cross(ref_v).normalized()
		var z_axis: Vector3 = x_axis.cross(y_axis).normalized()
		_light_cone.visible = true
		_light_cone.global_transform = Transform3D(Basis(x_axis, y_axis * seg_len, z_axis), (start_p + end_p) * 0.5)
		_light_cone_mat.albedo_color = Color(col.r, col.g, col.b, 0.24 if lit_now else 0.14)
		_light_cone_mat.emission = col
		_light_cone_mat.emission_energy_multiplier = 1.5 if lit_now else 0.75


func _update_machine_gun(delta: float, p_pos: Vector3) -> void:
	if _mg_burst_left > 0:
		_mg_aim_timer -= delta
		var muzzle_pos: Vector3 = _gun_muzzle.global_position if is_instance_valid(_gun_muzzle) else (global_position + Vector3(0.0, -0.5, 0.0))
		_mg_target_pos = p_pos + Vector3(0.0, 1.0, 0.0)
		_update_laser_mesh(muzzle_pos, _mg_target_pos, 1.0 - clampf(_mg_aim_timer / maxf(_mg_aim_duration, 0.05), 0.0, 1.0))

		if _mg_aim_timer <= 0.0:
			_fire_mg_bullet(muzzle_pos, _mg_target_pos)
			_mg_burst_left -= 1
			if _mg_burst_left > 0:
				_mg_aim_duration = Tuning.HELI_MG_AIM_NEXT
				_mg_aim_timer = _mg_aim_duration
			else:
				if _mg_laser != null:
					_mg_laser.visible = false
				_mg_cd = Tuning.HELI_MG_INTERVAL
		return

	if _mg_laser != null:
		_mg_laser.visible = false

	_mg_cd -= delta
	if _mg_cd <= 0.0:
		if _is_player_under_roof():
			# 玩家躲在室内时暂缓扫射，出楼即刻压制
			_mg_cd = 0.6
			return
		_mg_burst_left = Tuning.HELI_MG_BURST_COUNT
		_mg_aim_duration = Tuning.HELI_MG_AIM_FIRST
		_mg_aim_timer = _mg_aim_duration


func _update_laser_mesh(from_p: Vector3, to_p: Vector3, progress: float) -> void:
	if _mg_laser == null or _mg_laser_mat == null or not _mg_laser.is_inside_tree():
		return
	var diff: Vector3 = to_p - from_p
	var dist: float = diff.length()
	if dist < 0.1:
		_mg_laser.visible = false
		return
	_mg_laser.visible = true
	var mid: Vector3 = (from_p + to_p) * 0.5
	var dir: Vector3 = diff / dist
	var up_ref: Vector3 = Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.96 else Vector3.RIGHT
	_mg_laser.global_position = mid
	_mg_laser.look_at(to_p, up_ref)
	var thick: float = lerpf(0.7, 1.45, progress)
	_mg_laser.scale = Vector3(thick, thick, dist)
	var alpha: float = lerpf(0.35, 0.96, progress)
	_mg_laser_mat.albedo_color = Color(Palette.SWAT_LASER_RED.r, Palette.SWAT_LASER_RED.g, Palette.SWAT_LASER_RED.b, alpha)
	_mg_laser_mat.emission_energy_multiplier = lerpf(1.6, 6.4, progress)


func _fire_mg_bullet(muzzle_pos: Vector3, aim_pt: Vector3) -> void:
	var vfx_layer: Node3D = FX.get_vfx_layer()
	var parent_3d: Node3D = vfx_layer if is_instance_valid(vfx_layer) else get_parent() as Node3D
	if not is_instance_valid(parent_3d):
		return
	var dir_3d: Vector3 = (aim_pt - muzzle_pos).normalized()
	var bullet: PoliceProjectile = ProjectileScript.new() as PoliceProjectile
	bullet.name = "HeliBullet_%d" % Time.get_ticks_msec()
	parent_3d.add_child(bullet)
	bullet.setup_bullet(muzzle_pos, dir_3d, Tuning.BULLET_SPEED, self, true)
	SFX.play("gunshot", 0.4)
	FX.spawn_sparks(muzzle_pos, dir_3d, 8, Palette.BULLET_ENEMY_TRAIL)
