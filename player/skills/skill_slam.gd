class_name SkillSlam
extends SkillBase

# 5. 砸地：
# 跳起 0.4 秒后重砸地面，放出半径 5m 的环形冲击波，地上留裂缝贴花，伤害中等并击晕 1 秒，叠加 3 层裂痕。

static var _crack_tex_cache: ImageTexture = null

var _elapsed: float = 0.0
var _start_y: float = 0.0
var _slammed: bool = false
var _hop: int = 0
var _r: float = 5.0
var _rift_dir: Vector3 = Vector3(0.0, 0.0, -1.0)
var _rift_pos: Vector3 = Vector3.ZERO
var _rift_len: float = -1.0 # <0 没有地裂
var _rift_mark: float = 0.0
var _rift_hit: Dictionary = {}


class SlamCrackDecal extends Node3D:
	var _life: float = 15.0
	var _age: float = 0.0
	var _mat: StandardMaterial3D = null

	func setup_cracks(world_pos: Vector3, radius: float, duration: float, tex: Texture2D) -> void:
		_life = minf(maxf(duration, 1.0), 1.6) if StageRun.active else maxf(duration, 1.0)
		global_position = Vector3(world_pos.x, world_pos.y + 0.022, world_pos.z)
		var mi := MeshInstance3D.new()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var plane := PlaneMesh.new()
		plane.size = Vector2(radius * 2.0, radius * 2.0)
		mi.mesh = plane
		_mat = StandardMaterial3D.new()
		_mat.albedo_texture = tex
		_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.92)
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = _mat
		add_child(mi)

	func _process(delta: float) -> void:
		_age += delta
		if _age >= _life:
			queue_free()
			return
		var rem: float = _life - _age
		if rem < 2.0 and _mat != null:
			_mat.albedo_color.a = clampf(rem / 2.0, 0.0, 1.0) * 0.92


static func get_ground_crack_texture() -> ImageTexture:
	if _crack_tex_cache != null:
		return _crack_tex_cache
	var sz: int = 256
	var img := Image.create_empty(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var c: float = sz * 0.5
	for y: int in range(sz):
		for x: int in range(sz):
			var dx: float = float(x) - c
			var dy: float = float(y) - c
			var r: float = sqrt(dx * dx + dy * dy)
			if r > c - 4.0:
				continue
			var ang: float = atan2(dy, dx)
			# 放射状主裂缝 + 同心碎裂纹
			var jagged: float = sin(r * 0.14) * 0.14
			var ray_val: float = absf(sin((ang + jagged) * 5.0))
			var sub_ray: float = absf(sin((ang - jagged * 0.7) * 9.0 + 0.6))
			var ring1: float = absf(r - 44.0 + sin(ang * 6.0) * 5.0)
			var ring2: float = absf(r - 86.0 + cos(ang * 5.0) * 7.0)
			var alpha: float = 0.0
			if r < 24.0:
				alpha = maxf(alpha, (1.0 - r / 24.0) * 0.90)
			if ray_val < 0.085:
				alpha = maxf(alpha, (1.0 - r / (c - 4.0)) * 0.92)
			if r > 32.0 and sub_ray < 0.05:
				alpha = maxf(alpha, (1.0 - r / (c - 4.0)) * 0.68)
			if ring1 < 2.6 or ring2 < 2.2:
				alpha = maxf(alpha, 0.72)
			if alpha > 0.02:
				img.set_pixel(x, y, Color(0.08, 0.07, 0.06, clampf(alpha, 0.0, 0.95)))
	_crack_tex_cache = ImageTexture.create_from_image(img)
	return _crack_tex_cache


func locks_player_movement() -> bool:
	return not _slammed


func start(_aim_pos: Vector3, aim_dir: Vector3) -> void:
	if not is_instance_valid(player):
		finish()
		return
	_rift_dir = get_flat_dir(Vector3.ZERO, aim_dir)
	_start_y = FX.sample_ground_y(player.global_position, player.global_position.y)
	SFX.play("bomb_jump_whoosh", -2.0, 1.15)
	var parent: Node3D = get_vfx_parent()
	if parent != null: # 蹬地那一下
		HeroFx.ring(parent, Vector3(player.global_position.x, _start_y, player.global_position.z), 1.7, Vector3.RIGHT, 3.2, 0.26, 0.0, 0.3)


func step(delta: float, _unscaled_dt: float) -> void:
	if not is_instance_valid(player):
		finish()
		return
	_elapsed += delta
	var air_t: float = maxf(Tuning.SKILL_SLAM_AIR_TIME if _hop == 0 else Tuning.UPT_SLAM_HOP_AIR, 0.1)

	if not _slammed:
		var p: float = clampf(_elapsed / air_t, 0.0, 1.0)
		var arc_h: float = 4.0 * p * (1.0 - p) * Tuning.SKILL_SLAM_JUMP_HEIGHT * (1.0 if _hop == 0 else 0.7)
		player.global_position.y = _start_y + arc_h
		if _elapsed >= air_t:
			player.global_position.y = _start_y
			_execute_slam()
		return

	var post_t: float = (_elapsed - air_t) / 0.34
	if _rift_len >= 0.0:
		_step_rift(delta)
	if branch == "a" and _hop < Tuning.UPT_SLAM_HOPS - 1 and post_t >= 0.35:
		# 三连砸：落地后马上再起跳
		cleanup_owned_vfx()
		_hop += 1
		_elapsed = 0.0
		_slammed = false
		SFX.play("bomb_jump_whoosh", -2.0, 1.15 + 0.12 * float(_hop))
		return
	if post_t >= 1.0 and _rift_len < 0.0:
		cleanup_owned_vfx()
		finish()


func _step_rift(delta: float) -> void:
	# 地裂：裂缝向前冲，沿途喷石头、砸坏东西
	var step_d: float = minf(Tuning.UPT_SLAM_RIFT_SPEED * delta, Tuning.UPT_SLAM_RIFT_LEN - _rift_len)
	_rift_len += step_d
	_rift_pos += _rift_dir * step_d
	var dmg: int = scaled_damage(Tuning.UPT_SLAM_RIFT_DMG)
	for cop: Police in police_in_radius(_rift_pos, Tuning.UPT_SLAM_RIFT_WIDTH):
		if not _rift_hit.has(cop.get_instance_id()):
			_rift_hit[cop.get_instance_id()] = true
			hit_police(cop, _rift_dir, dmg, 3.0, Tuning.SKILL_SLAM_STUN, 1, false, "", Color.TRANSPARENT, "police_hit", true)
	hit_all_bosses_in_radius(_rift_pos, Tuning.UPT_SLAM_RIFT_WIDTH, dmg, "地裂", 1, false, true, 1.0, _rift_hit)
	_rift_mark -= step_d
	if _rift_mark <= 0.0:
		_rift_mark = 1.5
		var gy: float = FX.sample_ground_y(_rift_pos, _start_y)
		var at := Vector3(_rift_pos.x, gy, _rift_pos.z)
		hit_breakables_and_walls_in_radius(at, Tuning.UPT_SLAM_RIFT_WIDTH, maxi(4, dmg / 2), maxi(4, dmg / 3), 3.0)
		FX.spawn_dust(at + Vector3(0.0, 0.2, 0.0), Vector3.UP, 12, Palette.RUBBLE_DUST, Vector3(0.7, 0.5, 0.7))
		FX.spawn_sparks(at + Vector3(0.0, 0.3, 0.0), Vector3.UP, 8, Color(1.0, 0.6, 0.2))
		_spawn_rift_rock(at)
		FX.add_trauma(0.16)
	if _rift_len >= Tuning.UPT_SLAM_RIFT_LEN - 0.01:
		_rift_len = -1.0


func _spawn_rift_rock(at: Vector3) -> void:
	var parent: Node3D = get_vfx_parent()
	if parent == null:
		return
	HeroFx.crack(parent, at, 1.5, 6.0)
	ChunkBurst.burst(parent, at, 5, HeroFx.stone(), 0.3, 3.0, 7.0, 0.5, 0.7)
	var rock := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(randf_range(0.7, 1.1), randf_range(1.0, 1.7), randf_range(0.5, 0.8))
	rock.mesh = prism
	var tone: Array = HeroFx.stone()
	rock.material_override = ChunkBurst.toon(0.0, 1.8, (tone[randi() % tone.size()] as Color).srgb_to_linear())
	parent.add_child(rock)
	rock.global_position = at + Vector3(randf_range(-0.4, 0.4), -0.9, randf_range(-0.4, 0.4))
	rock.rotation = Vector3(randf_range(-0.3, 0.3), randf() * TAU, randf_range(-0.35, 0.35))
	# 石头顶出地面再沉回去，自己清理
	var tw: Tween = rock.create_tween()
	tw.tween_property(rock, "global_position:y", at.y + 0.35, 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.7)
	tw.tween_property(rock, "global_position:y", at.y - 1.2, 0.35)
	tw.tween_callback(rock.queue_free)


func _execute_slam() -> void:
	_slammed = true
	var center: Vector3 = Vector3(player.global_position.x, _start_y, player.global_position.z)
	var hop_i: int = clampi(_hop, 0, 2)
	_r = area(Tuning.SKILL_SLAM_RADIUS) * (Tuning.UPT_SLAM_HOP_RADIUS[hop_i] if branch == "a" else 1.0)
	var r: float = _r
	var dmg: int = scaled_damage(roundi(float(Tuning.SKILL_SLAM_DAMAGE) * (Tuning.UPT_SLAM_HOP_DMG[hop_i] if branch == "a" else 1.0)))
	if branch == "b":
		_rift_len = 0.0
		_rift_pos = center + _rift_dir * 1.5
	var cracks: int = Tuning.SKILL_CRACK_STACKS

	# 1. 警察：中等伤害 + 击晕 1 秒 + 3 层裂痕
	var tree: SceneTree = get_tree()
	if tree != null:
		for p_v: Variant in tree.get_nodes_in_group(&"police").duplicate():
			if not is_instance_valid(p_v) or not (p_v is Police) or (p_v as Node).is_queued_for_deletion():
				continue
			var cop: Police = p_v as Police
			if cop.is_dead():
				continue
			if Vector2(cop.global_position.x - center.x, cop.global_position.z - center.z).length() <= r:
				var out_d: Vector3 = get_flat_dir(center, cop.global_position)
				hit_police(cop, out_d, dmg, 3.8, Tuning.SKILL_SLAM_STUN, cracks, false, "", Color.TRANSPARENT, "sledge_slam", true)

	# 2. 地面 Boss + 3 层裂痕（无法打中空中直升机）
	hit_all_bosses_in_radius(center, r, dmg, "砸地", cracks, false, true, 1.0)

	# 3. 周边可破坏物与墙板
	hit_breakables_and_walls_in_radius(center, r, maxi(4, dmg / 2), maxi(4, dmg / 3), 3.0, false)

	# 4. 地面裂缝贴花 + 扩散冲击波环
	var parent: Node3D = get_vfx_parent()
	if parent != null:
		HeroFx.crack(parent, center, r * 0.95, Tuning.SKILL_SLAM_CRATER_SEC)
		HeroFx.shock(parent, center, r * 1.2, 0.52, 2.3)
		HeroFx.blaze(parent, center + Vector3.UP * 0.2, 14, r * 0.8, r * 0.42, 0.48)
		HeroFx.rubble(parent, center, r * 0.66, 1.2)
		HeroFx.needles(parent, center + Vector3.UP * 0.3, 12, 0.8, r * 1.15, 0.34, 0.28)
		ArcanaFX.flash_light(parent, center + Vector3(0.0, 1.6, 0.0), HeroFx.cols()[1], 5.0, r * 2.2, 0.25)
	SFX.play("sledge_slam", 1.5)
	SFX.play("land_thud", 1.0)
	FX.add_trauma(Tuning.SKILL_SLAM_SHAKE)
	FX.trigger_hitstop(0.05)
	FX.spawn_dust(center + Vector3(0.0, 0.2, 0.0), Vector3.UP, 22, Palette.RUBBLE_DUST, Vector3(r * 0.5, 0.35, r * 0.5))
	RunState.emit_noise(110.0, center)
