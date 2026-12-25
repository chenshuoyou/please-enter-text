class_name SkillFadeaway
extends SkillBase

# 9. 后仰投篮：
# 玩家往后跳 2m，同时朝鼠标位置高抛一颗橙色黑线条篮球炸弹；
# 落点距目标警察（或地面 Boss）1m 内算“空心入网！”，爆炸伤害 ×2；
# 否则算“打铁！”，球在地上弹 2 下后再爆炸，伤害正常。

static var _ball_tex_cache: ImageTexture = null

var _elapsed: float = 0.0
var _jump_dir: Vector3 = Vector3(0.0, 0.0, 1.0)
var _jump_done: bool = false
var _start_y: float = 0.0

var _ball_node: MeshInstance3D = null
var _ball_fire: MeshInstance3D = null
var _ball_start: Vector3 = Vector3.ZERO
var _ball_target: Vector3 = Vector3.ZERO
var _ball_phase: int = 0 # 0=高抛飞行, 1=打铁弹跳 2 下, 2=已爆炸
var _bounce_elapsed: float = 0.0
var _bounce_index: int = 0
var _bounce_origin: Vector3 = Vector3.ZERO
var _bounce_dir: Vector3 = Vector3(0.0, 0.0, -1.0)
var _last_result_is_swish: bool = false


static func get_basketball_texture() -> ImageTexture:
	if _ball_tex_cache != null:
		return _ball_tex_cache
	var w: int = 128
	var h: int = 64
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var orange := Color(0.95, 0.42, 0.08, 1.0)
	var black := Color(0.07, 0.06, 0.07, 1.0)
	img.fill(orange)
	for y: int in range(h):
		for x: int in range(w):
			var u: float = float(x) / float(w)
			var v: float = float(y) / float(h)
			# 赤道黑线 + 两条经线 + 两条弧形篮球肋线
			var on_eq: bool = absf(v - 0.5) < 0.036
			var on_mer: bool = absf(u - 0.25) < 0.022 or absf(u - 0.75) < 0.022
			var curve_v1: float = 0.5 + 0.24 * sin(u * TAU)
			var curve_v2: float = 0.5 - 0.24 * sin(u * TAU)
			var on_rib: bool = absf(v - curve_v1) < 0.028 or absf(v - curve_v2) < 0.028
			if on_eq or on_mer or on_rib:
				img.set_pixel(x, y, black)
	_ball_tex_cache = ImageTexture.create_from_image(img)
	return _ball_tex_cache


func locks_player_movement() -> bool:
	return not _jump_done


func get_protection_override() -> int:
	return Tuning.SKILL_FADEAWAY_PROTECT if not _jump_done else Tuning.SKILL_PROTECT_NONE


func is_swish_result() -> bool:
	return _last_result_is_swish


func start(aim_pos: Vector3, aim_dir: Vector3) -> void:
	if not is_instance_valid(player):
		finish()
		return
	var throw_vec := Vector3(aim_pos.x - player.global_position.x, 0.0, aim_pos.z - player.global_position.z)
	var throw_dir: Vector3 = throw_vec.normalized() if throw_vec.length_squared() > 0.01 else get_flat_dir(Vector3.ZERO, aim_dir)
	var dist: float = clampf(throw_vec.length(), 2.5, Tuning.SKILL_FADEAWAY_RANGE)
	var raw_land: Vector3 = player.global_position + throw_dir * dist
	var gy: float = FX.sample_ground_y(raw_land, player.global_position.y)

	_ball_start = player.global_position + Vector3(0.0, 1.55, 0.0) + throw_dir * 0.4
	_ball_target = Vector3(raw_land.x, gy + 0.28, raw_land.z)
	_bounce_dir = throw_dir
	_jump_dir = -throw_dir
	_start_y = player.global_position.y
	player.set_facing_from_dir(throw_dir)

	var parent: Node3D = get_vfx_parent()
	if parent != null:
		_build_basketball(parent)

	SFX.play("bomb_throw", 0.6, 1.15)
	if branch == "a":
		for sgn: float in [-1.0, 1.0]:
			var side: Vector3 = throw_dir.rotated(Vector3.UP, deg_to_rad(Tuning.UPT_FADE_SIDE_DEG) * sgn)
			var land: Vector3 = player.global_position + side * dist
			land.y = FX.sample_ground_y(land, player.global_position.y) + 0.28
			spawn_linger("ball", _ball_start, {"from": _ball_start, "to": land, "life": Tuning.SKILL_FADEAWAY_FLIGHT_TIME + 0.08, "radius": area(Tuning.SKILL_FADEAWAY_EXPLODE_RADIUS)})


static func make_ball(parent: Node3D, radius: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = radius
	sph.height = radius * 2.0
	sph.radial_segments = 24
	sph.rings = 14
	mi.mesh = sph
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = get_basketball_texture()
	mat.roughness = 0.55
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.38, 0.05)
	mat.emission_energy_multiplier = 0.35
	ProcTextures.apply_outline(mat)
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _build_basketball(parent: Node3D) -> void:
	_ball_node = make_ball(parent, 0.46)
	_ball_node.name = "SkillFadeawayBasketball"
	_ball_node.global_position = _ball_start
	track_vfx(_ball_node)
	_ball_fire = HeroFx.trail(parent)
	track_vfx(_ball_fire)
	HeroFx.Flames.make(parent, 40).follow_ball(_ball_node, 55.0, 1.15, 0.26)


func step(delta: float, _unscaled_dt: float) -> void:
	if not is_instance_valid(player):
		finish()
		return
	_elapsed += delta

	# 1. 玩家向后跳 2m（0.28s）
	if not _jump_done:
		var jt: float = maxf(Tuning.SKILL_FADEAWAY_JUMP_TIME, 0.08)
		var spd: float = Tuning.SKILL_FADEAWAY_JUMP_DIST / jt
		player.velocity = Vector3(_jump_dir.x * spd, 0.0, _jump_dir.z * spd)
		player.move_and_slide()
		var jp: float = clampf(_elapsed / jt, 0.0, 1.0)
		var gy_p: float = FX.sample_ground_y(player.global_position, _start_y)
		player.global_position.y = gy_p + 4.0 * jp * (1.0 - jp) * 0.85
		if _elapsed >= jt:
			_jump_done = true
			player.velocity = Vector3.ZERO
			player.global_position.y = FX.sample_ground_y(player.global_position, _start_y)

	# 2. 篮球高抛飞行（遇空中直升机直接在空中引爆）
	if _ball_phase == 0:
		var ft: float = maxf(Tuning.SKILL_FADEAWAY_FLIGHT_TIME, 0.12)
		var fp: float = clampf(_elapsed / ft, 0.0, 1.0)
		var pos: Vector3 = _ball_start.lerp(_ball_target, fp)
		pos.y += 4.0 * fp * (1.0 - fp) * 4.4
		if is_instance_valid(_ball_node):
			var fly_d: Vector3 = pos - _ball_node.global_position
			if is_instance_valid(_ball_fire) and fly_d.length_squared() > 0.0001:
				HeroFx.place_trail(_ball_fire, pos + fly_d.normalized() * 0.15, fly_d, clampf(_elapsed * 9.0, 0.3, 2.8), 0.95)
			_ball_node.global_position = pos
			_ball_node.rotation.x += delta * 12.0
		var hit_heli: PoliceHelicopter = _find_heli_at_ball(pos)
		if hit_heli != null:
			_last_result_is_swish = true
			if not _jump_done:
				_jump_done = true
				player.velocity = Vector3.ZERO
				player.global_position.y = FX.sample_ground_y(player.global_position, _start_y)
			FX.spawn_popup(pos + Vector3(0.0, 1.2, 0.0), "空中空心入网！", true, Palette.WEAPON_EVOLVED_GOLD)
			SFX.play("card_gold", 1.2)
			_detonate_ball(pos, true, true)
			return
		if _elapsed >= ft:
			_on_ball_landed()
		return

	# 3. 打铁：落地弹 2 下再爆炸
	if _ball_phase == 1:
		var b_dur: float = 0.24 if _bounce_index == 0 else 0.19
		var b_h: float = 1.25 if _bounce_index == 0 else 0.65
		var b_dist: float = 1.15 if _bounce_index == 0 else 0.70
		_bounce_elapsed += delta
		var bp: float = clampf(_bounce_elapsed / b_dur, 0.0, 1.0)
		var next_pos: Vector3 = _bounce_origin + _bounce_dir * (b_dist * bp)
		var gy: float = FX.sample_ground_y(next_pos, _ball_target.y - 0.28)
		next_pos.y = gy + 0.28 + 4.0 * bp * (1.0 - bp) * b_h
		if is_instance_valid(_ball_node):
			_ball_node.global_position = next_pos
			_ball_node.rotation.x += delta * 14.0
		if _bounce_elapsed >= b_dur:
			_bounce_elapsed = 0.0
			_bounce_origin = Vector3(next_pos.x, gy + 0.28, next_pos.z)
			_bounce_index += 1
			SFX.play("bomb_bounce", 0.5, 1.15 - float(_bounce_index) * 0.12)
			FX.spawn_sparks(_bounce_origin, Vector3.UP, 8, Palette.SPARK)
			if _bounce_index >= Tuning.SKILL_FADEAWAY_BOUNCES:
				_detonate_ball(_bounce_origin, false)


func _check_swish_target(land_pos: Vector3) -> bool:
	var tree: SceneTree = get_tree()
	if tree == null:
		return false
	var swish_r: float = Tuning.SKILL_FADEAWAY_SWISH_RADIUS
	for p_v: Variant in tree.get_nodes_in_group(&"police"):
		if not is_instance_valid(p_v) or not (p_v is Police) or (p_v as Node).is_queued_for_deletion():
			continue
		var cop: Police = p_v as Police
		if cop.is_dead():
			continue
		if Vector2(cop.global_position.x - land_pos.x, cop.global_position.z - land_pos.z).length() <= swish_r:
			return true
	# 落点精准砸中地面 Boss 同样判定为空心入网
	for grp: StringName in [&"maodie_boss", &"tanks", &"police_mechs", &"helicopters"]:
		for b_v: Variant in tree.get_nodes_in_group(grp):
			if not is_instance_valid(b_v) or not (b_v is Node3D) or (b_v as Node).is_queued_for_deletion():
				continue
			if b_v.has_method("is_defeated") and bool(b_v.call("is_defeated")):
				continue
			if b_v.has_method("is_destroyed") and bool(b_v.call("is_destroyed")):
				continue
			var b3d: Node3D = b_v as Node3D
			var extra: float = 1.0 if grp == &"tanks" or grp == &"police_mechs" else 0.5
			if Vector2(b3d.global_position.x - land_pos.x, b3d.global_position.z - land_pos.z).length() <= swish_r + extra:
				return true
	return false


func _on_ball_landed() -> void:
	if _check_swish_target(_ball_target):
		_last_result_is_swish = true
		FX.spawn_popup(_ball_target + Vector3(0.0, 2.0, 0.0), "空心入网！", true, Palette.WEAPON_EVOLVED_GOLD)
		SFX.play("card_gold", 1.2)
		_detonate_ball(_ball_target, true)
	else:
		_last_result_is_swish = false
		_ball_phase = 1
		if is_instance_valid(_ball_fire):
			_ball_fire.visible = false
		_bounce_index = 0
		_bounce_elapsed = 0.0
		_bounce_origin = _ball_target
		FX.spawn_popup(_ball_target + Vector3(0.0, 1.85, 0.0), "打铁！", true, Palette.METAL)
		SFX.play("metal_hit", 1.2, 1.35)
		FX.spawn_sparks(_ball_target, Vector3.UP, 14, Palette.SPARK)


func _find_heli_at_ball(ball_pos: Vector3) -> PoliceHelicopter:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	for h_v: Variant in tree.get_nodes_in_group(&"helicopters"):
		if not is_instance_valid(h_v) or not (h_v is PoliceHelicopter) or (h_v as Node).is_queued_for_deletion():
			continue
		var heli: PoliceHelicopter = h_v as PoliceHelicopter
		if heli.is_destroyed():
			continue
		var d_xz: float = Vector2(heli.global_position.x - ball_pos.x, heli.global_position.z - ball_pos.z).length()
		var d_y: float = absf(heli.global_position.y - ball_pos.y)
		if d_xz <= 3.0 and d_y <= 2.6:
			return heli
	return null


func _detonate_ball(pos: Vector3, is_swish: bool, hit_heli: bool = false) -> void:
	_ball_phase = 2
	var r: float = area(Tuning.SKILL_FADEAWAY_EXPLODE_RADIUS)
	if is_swish and branch == "b":
		FX.spawn_popup(player.global_position + Vector3(0.0, 2.6, 0.0), "手感火热！", true, Palette.WEAPON_EVOLVED_GOLD)
		runner.set_skill_cooldown_left(skill_id, Tuning.UPT_FADE_HOT_CD)
	var mult: float = Tuning.SKILL_FADEAWAY_SWISH_MULT if is_swish else 1.0
	var dmg: int = scaled_damage(int(roundf(float(Tuning.SKILL_FADEAWAY_DAMAGE) * mult)))

	var tree: SceneTree = get_tree()
	if tree != null:
		for p_v: Variant in tree.get_nodes_in_group(&"police").duplicate():
			if not is_instance_valid(p_v) or not (p_v is Police) or (p_v as Node).is_queued_for_deletion():
				continue
			var cop: Police = p_v as Police
			if cop.is_dead():
				continue
			if Vector2(cop.global_position.x - pos.x, cop.global_position.z - pos.z).length() <= r:
				var out_d: Vector3 = get_flat_dir(pos, cop.global_position)
				hit_police(cop, out_d, dmg, 6.0 if is_swish else 4.2, 1.8, 0, false, "", Color.TRANSPARENT, "police_hit", true)

	hit_all_bosses_in_radius(pos, r, dmg, "空心入网" if is_swish else "篮球炸弹", 0, false, true, 1.0)
	hit_breakables_and_walls_in_radius(pos, r, maxi(4, dmg / 2), maxi(4, dmg / 3), 3.6 if is_swish else 2.5, false)

	SFX.play("bomb_explode", 1.4 if is_swish else 0.6)
	FX.add_trauma(Tuning.SKILL_FADEAWAY_SHAKE * (1.25 if is_swish else 0.9))
	FX.spawn_explosion_vfx(pos, r, is_swish)
	var ground := Vector3(pos.x, FX.sample_ground_y(pos, pos.y), pos.z)
	HeroFx.shock(get_vfx_parent(), ground, r * (1.35 if is_swish else 1.1), 0.5, 2.2 if is_swish else 1.3, is_swish)
	HeroFx.needles(get_vfx_parent(), ground + Vector3.UP * 0.5, 14 if is_swish else 9, 0.6, r * (1.7 if is_swish else 1.3), 0.34, 0.28, true, Vector3.ZERO, 0.6, is_swish)
	RunState.emit_noise(120.0, pos)

	cleanup_owned_vfx()
	finish()
