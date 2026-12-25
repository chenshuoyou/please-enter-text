class_name NailongBoss
extends CharacterBody3D
signal battle_started(max_hp: int)
signal hp_changed(cur_hp: int, max_hp: int)
signal defeated(world_pos: Vector3)
signal phase_changed(value: int)
signal evidence(key: String)

var hp := 1
var max_hp := 1
var phase := 1
var form := -1
var player: Node3D
var world: Node
var bounds: Rect2
var sprite_pivot: Node3D
var sprite: Sprite3D
var _body_col_shape: CapsuleShape3D
var _body_anchors: Dictionary = {}
var attacks: NailongStand
var phase2_moves: NailongPhase2
var family_combos: NailongFamilyCombos
var bar: BossBarHud
var age := 0.0
var transition := 0.0
var form_age := 0.0
var rest_damage := 0
var begging := false
var resolved := false
var demo_hp_floor := 0
var _entrance := true
var _tick := 0.0
var _flash_timer := 0.0
var _hit_shake_timer := 0.0
var _base_pitch := 0.0
var wheel: NailongWheel
var moon: CanvasLayer
var _wheel_layer: CanvasLayer
var _wheel_viewport: SubViewport
var _wheel_sprite: Sprite3D
var _rain: Label3D
var _cloud: Array[MeshInstance3D] = []
var last_family_behavior := ""
var family_wave := 0
var _family_delay := 0.0
var choice: PoincareChoiceUI


func _ready() -> void:
	# 复用已有近战、冲刺、投射物、炸弹的 Boss 伤害协议。
	add_to_group("maodie_boss")
	add_to_group("nailong_boss")
	collision_layer = 128
	collision_mask = 0
	var col := CollisionShape3D.new()
	_body_col_shape = CapsuleShape3D.new()
	_body_col_shape.radius = Tuning.NAILONG_HIT_RADIUS_MIN
	_body_col_shape.height = Tuning.NAILONG_HEIGHT
	col.shape = _body_col_shape
	col.position.y = Tuning.NAILONG_HEIGHT * 0.5
	add_child(col)

	_body_anchors = NailongVisual.build_ground_anchors(self, false)
	_base_pitch = -deg_to_rad(Tuning.CAMERA_PITCH_DEG * Tuning.NAILONG_SPRITE_PITCH_RATIO)
	sprite_pivot = Node3D.new()
	sprite_pivot.name = "SpritePivot"
	sprite_pivot.rotation = Vector3(_base_pitch, 0.0, 0.0)
	add_child(sprite_pivot)
	sprite = NailongVisual.sticker(sprite_pivot, "phase1", Tuning.NAILONG_HEIGHT, false)
	NaiSkin.wrap(sprite, self, Tuning.NAILONG_HEIGHT)
	sync_hitbox_to_posture()

	attacks = NailongStand.new()
	add_child(attacks)
	attacks.enabled = false


func setup(p_player: Node3D, p_bounds: Rect2, pos: Vector3, p_world: Node) -> void:
	player = p_player
	world = p_world
	bounds = p_bounds
	global_position = clamp_position(pos)
	max_hp = Investigation.boss_hp("奶龙", Tuning.MAODIE_MAX_HP * Tuning.NAILONG_HP_MULT, 1.0, float(get_meta("boss_multiplier", 1.0)))
	hp = max_hp
	attacks.setup(self, player, self, sprite, false, sprite_pivot, _body_anchors)
	attacks.attack_started.connect(func(id: String): evidence.emit("p%d_%s" % [phase, id]))
	bar = world.get_hud().get("_boss_bar_hud")
	bar.configure_boss_theme({
		"intro_title": "奶家始祖 奶蛙",
		"intro_sub": "NAIWA · PROGENITOR OF THE MILK CLAN",
		"p1_title": "捧腹之蛙 奶蛙",
		"p1_sub": "NAIWA",
		"p2_title": "奶月之主 奶蛙",
		"p2_sub": "LORD OF THE MILK MOON",
		"p2_badge": "奶蛙",
		"defeat_title": "奶蛙已求饶",
		"defeat_sub": "YOUR CHOICE",
	})
	bar.show_boss_intro(max_hp)
	hp_changed.connect(bar.update_hp)
	battle_started.emit(max_hp)
	sprite_pivot.position.y = Tuning.NAILONG_ENTRANCE_HEIGHT
	sprite.modulate = Color.BLACK
	evidence.emit("entrance")


func is_defeated() -> bool:
	return begging or resolved


# ===================== 动态姿势受击判定（贴纸实际宽高 × pixel_size） =====================

func get_sprite_world_size() -> Vector2:
	return NailongVisual.texture_world_size(sprite, sprite_pivot)


func get_hit_radius() -> float:
	var sz: Vector2 = get_sprite_world_size()
	return clampf(sz.x * Tuning.NAILONG_HIT_RADIUS_WIDTH_RATIO, Tuning.NAILONG_HIT_RADIUS_MIN, Tuning.NAILONG_HIT_RADIUS_MAX)


func _get_screen_right_xz() -> Vector3:
	var vp: Viewport = get_viewport()
	if vp != null:
		var cam: Camera3D = vp.get_camera_3d()
		if is_instance_valid(cam):
			var rx: Vector3 = cam.global_transform.basis.x
			var flat := Vector3(rx.x, 0.0, rx.z)
			if flat.length_squared() > 0.001:
				return flat.normalized()
	return Vector3.RIGHT


## 宽姿势（下腰倒爬/蛇形扭动/躺平等）返回 3 个横向重叠圆覆盖全身，刀光扫到贴纸任意边缘均命中。
func get_hit_circles() -> Array:
	var sz: Vector2 = get_sprite_world_size()
	var half_w: float = sz.x * 0.5
	var base_r: float = get_hit_radius()
	var wide_move: bool = is_instance_valid(attacks) and (attacks.current in ["bridge", "snake", "lie_flat"])
	if wide_move or sz.x >= Tuning.NAILONG_WIDE_POSTURE_WIDTH:
		var right_xz: Vector3 = _get_screen_right_xz()
		var core_r: float = clampf(minf(sz.y * 0.34, half_w * 0.68), 1.15, 1.75)
		var wing_r: float = clampf(core_r * 0.92, 1.05, 1.55)
		var span: float = maxf(0.55, half_w - wing_r * 0.55)
		return [
			{"center": global_position, "radius": core_r},
			{"center": global_position - right_xz * span, "radius": wing_r},
			{"center": global_position + right_xz * span, "radius": wing_r},
		]
	return [{"center": global_position, "radius": base_r}]


func sync_hitbox_to_posture() -> void:
	if _body_col_shape != null:
		_body_col_shape.radius = get_hit_radius()


func intersects_circle_xz(center: Vector3, extra_radius: float) -> bool:
	for c_v: Variant in get_hit_circles():
		var c: Dictionary = c_v as Dictionary
		var cpos: Vector3 = c["center"] as Vector3
		var cr: float = float(c["radius"])
		if Vector2(cpos.x - center.x, cpos.z - center.z).length() <= extra_radius + cr:
			return true
	return false


func intersects_segment_xz(seg_a: Vector3, seg_b: Vector3, extra_radius: float) -> bool:
	for c_v: Variant in get_hit_circles():
		var c: Dictionary = c_v as Dictionary
		var cpos: Vector3 = c["center"] as Vector3
		var cr: float = float(c["radius"])
		if NailongAttacks.dist_point_to_seg_xz(cpos, seg_a, seg_b) <= extra_radius + cr:
			return true
	return false


func intersects_melee_arc(origin: Vector3, aim_dir: Vector3, rng: float, half_arc_rad: float, is_full_circle: bool) -> bool:
	var fwd := Vector3(aim_dir.x, 0.0, aim_dir.z)
	fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.FORWARD
	for c_v: Variant in get_hit_circles():
		var c: Dictionary = c_v as Dictionary
		var cpos: Vector3 = c["center"] as Vector3
		var cr: float = float(c["radius"])
		var to_c := Vector3(cpos.x - origin.x, 0.0, cpos.z - origin.z)
		var raw_d: float = to_c.length()
		var dist_edge: float = maxf(0.0, raw_d - cr)
		if dist_edge > rng:
			continue
		if is_full_circle or dist_edge <= Tuning.PLAYER_RADIUS + 0.45 or raw_d <= cr + 0.35:
			return true
		var ang: float = fwd.angle_to(to_c / raw_d)
		# 允许角度覆盖圆自身所张开的半角，保证刀光擦到贴纸边沿也能命中
		var ang_slack: float = asin(clampf(cr / maxf(raw_d, 0.01), 0.0, 0.98))
		if ang <= half_arc_rad + ang_slack:
			return true
	return false


func is_invulnerable() -> bool:
	if _entrance or transition > 0 or begging:
		return true
	if phase == 2:
		if form == 5 and form_age < Tuning.NAILONG_DIVINE_DURATION:
			return true
		if is_instance_valid(phase2_moves) and phase2_moves.is_move_invulnerable():
			return true
	return false


func is_telegraphing_near(pos: Vector3) -> bool:
	if is_defeated():
		return false
	if phase == 2 and is_instance_valid(phase2_moves):
		return phase2_moves.is_telegraphing_near(pos)
	if phase == 3 and is_instance_valid(family_combos):
		return family_combos.is_telegraphing_near(pos)
	if not is_instance_valid(attacks):
		return false
	return attacks.is_telegraphing_near(pos)


func get_phase() -> int:
	return phase


func get_current_skill_id() -> String:
	if phase == 2 and is_instance_valid(phase2_moves):
		return phase2_moves.current
	if phase == 3 and is_instance_valid(family_combos):
		return family_combos.current
	return attacks.current if is_instance_valid(attacks) else ""


func inside_arena(pos: Vector3) -> bool:
	return bounds.grow(-Tuning.NAILONG_ARENA_MARGIN).has_point(Vector2(pos.x, pos.z))


func clamp_position(pos: Vector3) -> Vector3:
	return Vector3(
		clampf(pos.x, bounds.position.x + Tuning.NAILONG_ARENA_MARGIN, bounds.end.x - Tuning.NAILONG_ARENA_MARGIN),
		FX.sample_ground_y(pos, Tuning.BLOCK_ROAD_Y),
		clampf(pos.z, bounds.position.y + Tuning.NAILONG_ARENA_MARGIN, bounds.end.y - Tuning.NAILONG_ARENA_MARGIN)
	)


func take_damage(amount: int, hit_dir := Vector3.ZERO, hit_pos := Vector3.ZERO, source_label := "", is_crit := false) -> void:
	if is_invulnerable() or amount <= 0:
		return
	var mult := Tuning.NAILONG_REST_DAMAGE_MULT if (is_instance_valid(attacks) and attacks.current == "lie_flat") else 1.0
	if form == 1:
		mult *= Tuning.NAILONG_CALM_MULT
	if form == 2:
		mult *= Tuning.NAILONG_ARMOR_MULT
	var dealt := BossGuard.trim(self, maxi(1, roundi(amount * mult)), max_hp)
	hp = maxi(demo_hp_floor, hp - dealt)
	if phase < 3:
		hp = maxi(hp, max_hp * (3 - phase) / 3)

	SFX.boss_hurt("奶龙", dealt, is_crit)
	var sp_pos: Vector3 = hit_pos if hit_pos != Vector3.ZERO else global_position + Vector3(0.0, 1.8, 0.0)
	HitFeel.boss_hit(self, [sprite], sprite, Tuning.NAILONG_HEIGHT, hit_dir, sp_pos - hit_dir * 0.8, is_crit)

	rest_damage += dealt
	if is_instance_valid(attacks) and attacks.current == "lie_flat" and rest_damage >= Tuning.NAILONG_WAKE_DAMAGE:
		attacks.reset_to_idle(0.15)
		FX.spawn_popup(global_position + Vector3.UP * Tuning.NAILONG_HEIGHT, "被打醒了！", true, Color.GOLD)
	if phase == 2 and is_instance_valid(phase2_moves):
		phase2_moves.on_boss_damaged(dealt)

	var pop_txt: String = "%s -%d!" % [source_label, dealt] if not source_label.is_empty() else str(dealt)
	FX.spawn_popup(sp_pos + Vector3(0.0, 0.8, 0.0), pop_txt, is_crit or dealt >= 15, Color.GOLD)
	hp_changed.emit(hp, max_hp)
	if phase == 1 and hp <= max_hp * 2 / 3:
		enter_phase(2)
	elif phase == 2 and hp <= max_hp / 3:
		enter_phase(3)
	elif hp <= 0:
		beg()


func heal_boss(amount: int) -> void:
	if not begging:
		hp = mini(max_hp, hp + amount)
		hp_changed.emit(hp, max_hp)


func spawn_hazard(pos: Vector3, red := false) -> void:
	var hazard := preload("res://boss/nailong_hazard.gd").new()
	get_tree().current_scene.add_child(hazard)
	hazard.setup(pos, player, Color.RED if red else Color.GOLD, Tuning.NAILONG_HAZARD_RADIUS, Tuning.NAILONG_HAZARD_DAMAGE)


func enter_phase(value: int) -> void:
	phase = value
	transition = Tuning.NAILONG_TRANSITION_DURATION
	if is_instance_valid(attacks):
		attacks.enabled = false
		attacks.reset_to_idle(0.25)
	if value == 2:
		moon = preload("res://boss/nailong_moon.gd").new()
		moon.call("setup", world, self, player)
		add_child(moon)
		bar.trigger_phase2_rename()
		bar.show_custom_banner("无限奶读", "奶月之主 奶蛙  ·  LORD OF THE MILK MOON", Tuning.NAILONG_TRANSITION_DURATION)
		# 二阶段 P5 主角轮盘挂左侧中段，与右上角奶月分居两侧、不抢戏
		var sky_layer := CanvasLayer.new()
		sky_layer.layer = 1 # 夜色暗角(0)之上、HUD 之下
		add_child(sky_layer)
		_wheel_layer = sky_layer
		wheel = NailongWheel.new()
		wheel.anchor = self
		wheel.sky_mode = true
		wheel.interval = Tuning.NAILONG_WHEEL_INTERVAL
		wheel.radius = Tuning.NAILONG_SKY_WHEEL_RADIUS
		sky_layer.add_child(wheel)
		_wheel_viewport = null
		_wheel_sprite = null
		wheel.selected.connect(set_form)
		wheel.spin_started.connect(func(): evidence.emit("wheel_spinning"))
		if is_instance_valid(attacks):
			attacks.queue_free()
		attacks = null

		# 二阶段本体出招：取消替身，本体在场上走动并按轮盘形态打 9 招三段式专属技
		if is_instance_valid(phase2_moves):
			phase2_moves.queue_free()
		phase2_moves = NailongPhase2.new()
		add_child(phase2_moves)
		phase2_moves.setup(self, player, sprite, sprite_pivot, _body_anchors)
		phase2_moves.enabled = false
		phase2_moves.move_started.connect(func(id: String): evidence.emit("p2_" + id))

		_rain = NailongVisual.label(player, "☁\n雨 · 忧郁", 3)
		_rain.visible = false
		for i in 3:
			var puff := MeshInstance3D.new()
			var ball := SphereMesh.new()
			ball.radius = 0.23 if i != 1 else 0.32
			ball.height = ball.radius * 1.2
			puff.mesh = ball
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.25, 0.32, 0.46)
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			puff.material_override = mat
			player.add_child(puff)
			puff.position = Vector3((i - 1) * 0.3, 3.2, 0)
			puff.hide()
			_cloud.append(puff)
		_convert_police(true)
	elif value == 3:
		form = -1
		if is_instance_valid(moon):
			moon.fading = true
		if is_instance_valid(_wheel_layer):
			_wheel_layer.queue_free()
		if is_instance_valid(_wheel_sprite):
			_wheel_sprite.queue_free()
		if is_instance_valid(_wheel_viewport):
			_wheel_viewport.queue_free()
		if is_instance_valid(_rain):
			_rain.hide()
		for puff in _cloud:
			if is_instance_valid(puff):
				puff.hide()
		if is_instance_valid(phase2_moves):
			phase2_moves.clear_warnings()
			phase2_moves.clear_aux()
			phase2_moves.queue_free()
		phase2_moves = null
		attacks = null

		# 三阶段 v3：奶家连携技（仅奶蛙本体一个 Boss，13 招连携，奶家人作为临时演员出场完成效果后退场）
		if is_instance_valid(family_combos):
			family_combos.queue_free()
		family_combos = NailongFamilyCombos.new()
		add_child(family_combos)
		family_combos.setup(self, player, sprite, sprite_pivot, _body_anchors)
		family_combos.enabled = false
		family_combos.combo_started.connect(func(id: String): evidence.emit("combo_" + id))

		NailongVisual.set_texture(sprite, "phase3", Tuning.NAILONG_HEIGHT)
		sync_hitbox_to_posture()
		bar.configure_boss_theme({
			"p1_title": "奶家之主 奶蛙",
			"p1_sub": "HEAD OF THE MILK CLAN",
			"defeat_title": "奶蛙已求饶",
			"defeat_sub": "YOUR CHOICE",
		})
		bar._phase = 1
		bar.show_custom_banner("奶家连携！", "奶家之主 奶蛙  ·  HEAD OF THE MILK CLAN", Tuning.NAILONG_TRANSITION_DURATION)
		var bubble := NailongVisual.label(self, "「奶家连携技！」", Tuning.NAILONG_HEIGHT + 1.2)
		bubble.modulate = P5Theme.CREAM
		get_tree().create_timer(Tuning.NAILONG_BUBBLE_DURATION).timeout.connect(func():
			if is_instance_valid(bubble):
				bubble.queue_free()
		)
		var allies := 0
		for cop: Node in get_tree().get_nodes_in_group("police"):
			if cop.has_method("set_nailong_mode"):
				cop.set_nailong_mode("ally" if allies < Tuning.NAILONG_ALLY_MAX and not cop.is_dead() else "normal", self)
				if not cop.is_dead():
					allies += 1
	phase_changed.emit(phase)
	evidence.emit("phase%d_transition" % phase)


func beg() -> void:
	begging = true
	if is_instance_valid(attacks):
		attacks.enabled = false
		attacks.clear_warnings()
		if is_instance_valid(attacks.caption):
			attacks.caption.text = ""
	if is_instance_valid(phase2_moves):
		phase2_moves.enabled = false
		phase2_moves.clear_warnings()
		phase2_moves.clear_aux()
		if is_instance_valid(phase2_moves.caption):
			phase2_moves.caption.text = ""
	if is_instance_valid(family_combos):
		family_combos.enabled = false
		family_combos.clear_warnings()
		family_combos.clear_actors()
		if is_instance_valid(family_combos.caption):
			family_combos.caption.text = ""
	sprite_pivot.position = Vector3.ZERO
	sprite_pivot.scale = Vector3.ONE
	sprite_pivot.rotation = Vector3(_base_pitch, 0.0, 0.0)
	sprite.rotation = Vector3.ZERO
	sprite.offset = Vector2.ZERO
	sprite.modulate = Color.WHITE
	NailongVisual.set_texture(sprite, "misc/beg", Tuning.NAILONG_HEIGHT)
	NaiFx.crown(global_position, 2.2, 0.9)
	bar.hide_boss_bar(true)
	for relative: Node in get_tree().get_nodes_in_group("nailong_family"):
		relative.queue_free()
	choice = preload("res://ui/nailong_choice_ui.gd").new()
	add_child(choice)
	choice.accepted.connect(resolve.bind(true))
	choice.rejected.connect(resolve.bind(false))
	choice.open_nailong()
	evidence.emit("beg")


func resolve(accept: bool) -> void:
	if resolved:
		return
	resolved = true
	var reward: Node3D
	if accept:
		reward = preload("res://player/zodiac_pet.gd").new()
		world.add_child(reward)
		reward.setup(player, Birthday.zodiac())
	else:
		reward = preload("res://player/nailong_wheel_power.gd").new()
		world.add_child(reward)
		reward.setup(player)
	_convert_police(false)
	defeated.emit(global_position)
	evidence.emit("accepted" if accept else "rejected")
	queue_free()


func _process(delta: float) -> void:
	if not is_instance_valid(player) or RunState.run_ended or begging:
		return
	age += delta
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
	if _hit_shake_timer > 0.0:
		_hit_shake_timer = maxf(0.0, _hit_shake_timer - delta)

	if _entrance:
		var drop_p: float = clampf(age / Tuning.NAILONG_ENTRANCE_DURATION, 0.0, 1.0)
		sprite_pivot.position.y = (1.0 - drop_p * drop_p) * Tuning.NAILONG_ENTRANCE_HEIGHT
		sprite_pivot.scale = Vector3(lerpf(0.84, 1.0, drop_p), lerpf(1.24, 1.0, drop_p), 1.0)
		if age >= Tuning.NAILONG_ENTRANCE_DURATION:
			_entrance = false
			sprite_pivot.position.y = 0.0
			sprite_pivot.scale = Vector3(1.38, 0.64, 1.0)
			sprite.modulate = Color.WHITE
			attacks.enabled = true
			MaodieAttacks.spawn_boss_ring(global_position, Tuning.NAILONG_SLAM_RADIUS)
			FX.spawn_dust(global_position, Vector3.UP, 24, Palette.RUBBLE_DUST, Vector3.ONE)
			FX.add_trauma(Tuning.NAILONG_IMPACT_TRAUMA)
			NaiFx.slam(global_position, Tuning.NAILONG_SLAM_RADIUS)
			if not NaiFx.on():
				FX.spawn_scorch_decal(global_position, Tuning.NAILONG_SLAM_RADIUS)
		return
	if transition > 0:
		transition -= delta
		if transition <= 0:
			if phase == 2 and is_instance_valid(phase2_moves):
				phase2_moves.enabled = true
			elif phase == 3 and is_instance_valid(family_combos):
				family_combos.enabled = true
			elif is_instance_valid(attacks):
				attacks.enabled = true
	form_age += delta
	if phase == 2:
		_process_form(delta)
	elif phase == 3:
		_process_family(delta)


func _process_family(_delta: float) -> void:
	if is_instance_valid(family_combos):
		family_combos.enabled = transition <= 0


func set_form(value: int) -> void:
	form = value
	form_age = 0
	_tick = 0
	if is_instance_valid(phase2_moves):
		phase2_moves.set_active_form(value)
	else:
		NailongVisual.set_texture(sprite, "forms/" + NailongWheel.IDS[value], Tuning.NAILONG_HEIGHT)
		sync_hitbox_to_posture()
	pass  # "切换××模式"已由轮盘下方的 P5 字条显示，去掉头顶重复弹字（Claude 2026-12-15）
	evidence.emit("form_%s" % NailongWheel.IDS[value])


func _process_form(delta: float) -> void:
	if is_instance_valid(moon):
		moon.rage = form == 6
	if is_instance_valid(phase2_moves):
		phase2_moves.enabled = transition <= 0
	if form == 1 or form == 7:
		player.call("apply_textbook_slow", Tuning.NAILONG_SLOW_DURATION, Tuning.NAILONG_CALM_MULT)
	if is_instance_valid(_rain):
		_rain.visible = form == 7
	for puff in _cloud:
		if is_instance_valid(puff):
			puff.visible = form == 7
	_tick -= delta
	if _tick > 0:
		return
	_tick = Tuning.NAILONG_HEAL_TICK
	_convert_police(true)
	if form == 0:
		heal_boss(Tuning.NAILONG_LOVE_HEAL)
		MaodieAttacks.spawn_boss_ring(global_position, Tuning.NAILONG_SLAM_RADIUS, Color.GREEN)
		for cop: Node in get_tree().get_nodes_in_group("police"):
			if cop.has_meta("nailong_milk") and not cop.is_dead():
				cop.hp = mini(cop.max_hp, cop.hp + Tuning.NAILONG_LOVE_HEAL)
	elif form == 7:
		NailongVisual.hit_player(player, player.global_position, Tuning.NAILONG_CONTACT_RADIUS, Tuning.NAILONG_RAIN_DAMAGE)


func _convert_police(milk: bool) -> void:
	for cop: Node in get_tree().get_nodes_in_group("police"):
		if cop.has_method("set_nailong_mode") and not cop.is_dead():
			cop.call("set_nailong_mode", "milk" if milk else "normal", self)


func _exit_tree() -> void:
	if is_instance_valid(moon) and moon.has_method("restore_daylight_immediately"):
		moon.call("restore_daylight_immediately")
	if is_instance_valid(_wheel_layer):
		_wheel_layer.queue_free()
	if is_instance_valid(attacks):
		attacks.clear_warnings()
	if is_instance_valid(phase2_moves):
		phase2_moves.clear_warnings()
		phase2_moves.clear_aux()
	if is_instance_valid(family_combos):
		family_combos.clear_warnings()
		family_combos.clear_actors()
	if is_instance_valid(_rain):
		_rain.queue_free()
	for puff in _cloud:
		if is_instance_valid(puff):
			puff.queue_free()
	_convert_police(false)
