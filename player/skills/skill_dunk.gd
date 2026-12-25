class_name SkillDunk
extends SkillBase

# 8. 暴扣：
# 腾空跳向 6m 内最近的警察（或地面 Boss），像扣篮一样砸进地里（受伤 + 3 秒倒地/击晕 + 3 层裂痕）；
# 落地放出半径 3m 的冲击波，地上留一个橙色圆环加网格的篮框坑贴花（持续 20 秒），飘“暴扣！”。

static var _hoop_tex_cache: ImageTexture = null

var _elapsed: float = 0.0
var _start_pos: Vector3 = Vector3.ZERO
var _land_pos: Vector3 = Vector3.ZERO
var _jump_height: float = 3.2
var _target: Node3D = null
var _dunked: bool = false
var _dunk_ids: Dictionary = {}
var _dunk_cnt: int = 0
var _trail_timer: float = 0.0
var _ball: MeshInstance3D = null
var _ball_trail: MeshInstance3D = null
var _flames: HeroFx.Flames = null
var _last_pos: Vector3 = Vector3.ZERO


class HoopCraterNode extends Node3D:
	var _life: float = 20.0
	var _age: float = 0.0
	var _mat: StandardMaterial3D = null

	func setup_hoop(world_pos: Vector3, radius: float, duration: float, tex: Texture2D) -> void:
		_life = minf(duration, 1.6) if StageRun.active else maxf(duration, 1.0)
		global_position = Vector3(world_pos.x, world_pos.y + 0.026, world_pos.z)
		var mi := MeshInstance3D.new()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var plane := PlaneMesh.new()
		plane.size = Vector2(radius * 2.05, radius * 2.05)
		mi.mesh = plane
		_mat = StandardMaterial3D.new()
		_mat.albedo_texture = tex
		_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.96)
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
			_mat.albedo_color.a = clampf(rem / 2.0, 0.0, 1.0) * 0.96


static func get_hoop_crater_texture() -> ImageTexture:
	if _hoop_tex_cache != null:
		return _hoop_tex_cache
	var sz: int = 256
	var img := Image.create_empty(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var c: float = sz * 0.5
	var rim_r: float = 96.0
	for y: int in range(sz):
		for x: int in range(sz):
			var dx: float = float(x) - c
			var dy: float = float(y) - c
			var r: float = sqrt(dx * dx + dy * dy)
			var ang: float = atan2(dy, dx)
			var col := Color(0.0, 0.0, 0.0, 0.0)

			# 深色砸坑底
			if r < rim_r:
				var pit_a: float = clampf((1.0 - r / rim_r) * 0.72 + 0.16, 0.0, 0.85)
				col = Color(0.08, 0.07, 0.09, pit_a)

			# 篮网斜向菱形网格线（在橙色圆环内部）
			if r < rim_r - 5.0 and r > 16.0:
				var net_a: float = absf(sin((dx + dy) * 0.16))
				var net_b: float = absf(sin((dx - dy) * 0.16))
				if net_a < 0.13 or net_b < 0.13:
					col = Color(0.96, 0.95, 0.92, 0.92)

			# 橙色粗篮框圆环 + 黑描边
			var d_rim: float = absf(r - rim_r)
			if d_rim < 11.0:
				if d_rim > 8.2:
					col = Color(0.06, 0.05, 0.06, 0.98)
				else:
					col = Color(1.0, 0.44, 0.08, 0.98)
			# 外围几道冲击裂缝
			elif r > rim_r + 11.0 and r < c - 3.0:
				var crack: float = absf(sin(ang * 8.0 + r * 0.05))
				if crack < 0.06:
					var ca: float = clampf(1.0 - (r - rim_r - 11.0) / (c - rim_r - 14.0), 0.0, 1.0) * 0.72
					col = Color(0.10, 0.08, 0.07, ca)

			if col.a > 0.01:
				img.set_pixel(x, y, col)
	_hoop_tex_cache = ImageTexture.create_from_image(img)
	return _hoop_tex_cache


func locks_player_movement() -> bool:
	return not _dunked


func start(_aim_pos: Vector3, aim_dir: Vector3) -> void:
	if not is_instance_valid(player):
		finish()
		return
	_start_pos = player.global_position
	_leap_to(find_nearest_enemy(_start_pos, area(Tuning.SKILL_DUNK_RANGE), true, true), aim_dir)


func _leap_to(foe: Node3D, aim_dir: Vector3) -> void:
	_start_pos = player.global_position
	_target = foe
	_jump_height = Tuning.SKILL_DUNK_JUMP_HEIGHT
	if is_instance_valid(_target):
		var gy: float = FX.sample_ground_y(_target.global_position, _start_pos.y)
		_land_pos = Vector3(_target.global_position.x, gy, _target.global_position.z)
		if _target is PoliceHelicopter:
			# 锁定空中直升机：腾空跳到直升机高度上方再狠狠扣下去
			_jump_height = maxf(Tuning.SKILL_DUNK_JUMP_HEIGHT, (_target.global_position.y - _start_pos.y) + 1.1)
	else:
		var flat: Vector3 = get_flat_dir(Vector3.ZERO, aim_dir)
		var fallback: Vector3 = _start_pos + flat * 4.0
		var gy2: float = FX.sample_ground_y(fallback, _start_pos.y)
		_land_pos = Vector3(fallback.x, gy2, fallback.z)

	_land_pos = FX.keep_in(_land_pos)
	player.set_facing_from_dir(get_flat_dir(_start_pos, _land_pos, aim_dir))
	SFX.play("bomb_jump_whoosh", 0.5, 1.25)


func step(delta: float, _unscaled_dt: float) -> void:
	if not is_instance_valid(player):
		finish()
		return
	_elapsed += delta
	var air_t: float = maxf(Tuning.SKILL_DUNK_AIR_TIME, 0.1)

	if not _dunked:
		var p: float = clampf(_elapsed / air_t, 0.0, 1.0)
		var cur_xz: Vector3 = _start_pos.lerp(_land_pos, p)
		var arc_h: float = 4.0 * p * (1.0 - p) * _jump_height
		player.global_position = Vector3(cur_xz.x, lerpf(_start_pos.y, _land_pos.y, p) + arc_h, cur_xz.z)
		if not is_instance_valid(_ball) and get_vfx_parent() != null:
			_ball = SkillFadeaway.make_ball(get_vfx_parent(), 0.62)
			track_vfx(_ball)
			_ball_trail = HeroFx.trail(get_vfx_parent())
			track_vfx(_ball_trail)
			_flames = HeroFx.Flames.make(get_vfx_parent(), 40)
			_flames.hold = _ball
			_last_pos = _start_pos
		if is_instance_valid(_ball):
			# 手里的火球：贴着飞行方向，往下扣的时候越来越大
			var fly_d: Vector3 = player.global_position - _last_pos
			_last_pos = player.global_position
			var at: Vector3 = player.global_position + Vector3(0.0, 2.7, -1.1) + get_flat_dir(_start_pos, _land_pos) * 0.3 # 举在头顶靠后，不挡住人
			_ball.global_position = at
			_ball.scale = Vector3.ONE * lerpf(0.7, 1.35, p)
			_ball.rotation.x -= delta * 14.0
			if is_instance_valid(_flames) and randf() < delta * 40.0:
				_flames.add(at + Vector3(randf_range(-0.4, 0.4), 0.1, randf_range(-0.3, 0.3)), Vector3.UP * 1.8, 1.5 * _ball.scale.x, 0.28)
			HeroFx.place_trail(_ball_trail, at, fly_d, clampf(p * 5.0, 0.3, 3.2), 1.25)
		_trail_timer += delta
		if _trail_timer >= 0.08 and player._char_sprite != null:
			_trail_timer = 0.0
			var g_tex: ImageTexture = player._char_sprite.capture_ghost_texture()
			if g_tex != null:
				FX.spawn_dash_ghost(player._char_sprite.get_sprite_world_position(), g_tex, player._char_sprite.get_sprite_pixel_size(), HeroFx.cols()[0], 0.42, 0.22, 1.2)
		if _elapsed >= air_t:
			player.global_position = _land_pos
			_execute_dunk()
		return

	if branch == "a" and _dunk_cnt < Tuning.UPT_DUNK_CHAIN and _elapsed >= air_t + 0.1:
		var nxt: Node3D = find_next_enemy(player.global_position, Tuning.UPT_DUNK_CHAIN_RANGE, _dunk_ids)
		if nxt != null:
			_dunked = false
			_elapsed = 0.0
			_leap_to(nxt, player.get_aim_dir())
			return
	if _elapsed >= air_t + 0.16:
		cleanup_owned_vfx()
		finish()


func abort() -> void:
	if is_instance_valid(player):
		var gy: float = FX.sample_ground_y(player.global_position, _start_pos.y)
		player.global_position.y = gy
	super.abort()


func _execute_dunk() -> void:
	_dunked = true
	var center: Vector3 = _land_pos
	var stun_sec: float = Tuning.SKILL_DUNK_STUN * (Tuning.UPT_DUNK_BLOCK_STUN if branch == "b" else 1.0)
	var r: float = area(Tuning.SKILL_DUNK_RADIUS) * (Tuning.UPT_DUNK_BLOCK_AREA if branch == "b" else 1.0)
	_dunk_cnt += 1
	if branch == "b":
		player.heal(Tuning.UPT_DUNK_BLOCK_HEAL)
	var main_dmg: int = scaled_damage(Tuning.SKILL_DUNK_DAMAGE)
	var wave_dmg: int = scaled_damage(Tuning.SKILL_DUNK_WAVE_DAMAGE)
	var cracks: int = Tuning.SKILL_CRACK_STACKS
	var hit_ids: Dictionary = {}

	# 1. 主目标：砸进地里（高伤 + 3 秒倒地/眩晕 + 3 层裂痕）
	if is_instance_valid(_target):
		hit_ids[_target.get_instance_id()] = true
		_dunk_ids[_target.get_instance_id()] = true
		var dir_t: Vector3 = get_flat_dir(_start_pos, center)
		if _target is Police:
			var cop: Police = _target as Police
			if not cop.is_dead():
				hit_police(cop, dir_t, main_dmg, 0.3, stun_sec, cracks, false, "砸地倒下!", Color(1.0, 0.55, 0.12), "sledge_slam", true)
				if is_instance_valid(cop) and not cop.is_dead():
					cop.apply_meme_stun(stun_sec, "倒地 %ds" % roundi(stun_sec), Color(1.0, 0.62, 0.16))
		else:
			hit_single_boss(_target, dir_t, main_dmg, "暴扣", cracks, false, 1.0)

	# 2. 落地半径 3m 冲击波
	var tree: SceneTree = get_tree()
	if tree != null:
		for p_v: Variant in tree.get_nodes_in_group(&"police").duplicate():
			if not is_instance_valid(p_v) or not (p_v is Police) or (p_v as Node).is_queued_for_deletion():
				continue
			var cop: Police = p_v as Police
			if cop.is_dead() or hit_ids.has(cop.get_instance_id()):
				continue
			if Vector2(cop.global_position.x - center.x, cop.global_position.z - center.z).length() <= r:
				hit_ids[cop.get_instance_id()] = true
				var out_d: Vector3 = get_flat_dir(center, cop.global_position)
				hit_police(cop, out_d, wave_dmg, 3.6, 1.4, cracks, false, "", Color.TRANSPARENT, "police_hit", true)

	hit_all_bosses_in_radius(center, r, wave_dmg, "暴扣冲击波", cracks, false, true, 1.0, hit_ids)
	hit_breakables_and_walls_in_radius(center, r, maxi(4, wave_dmg / 2), maxi(4, wave_dmg / 2), 3.4, false)

	# 3. 橙色圆环 + 白色网格篮框坑贴花（持续 20 秒）
	var parent: Node3D = get_vfx_parent()
	if parent != null:
		var hoop := HoopCraterNode.new()
		hoop.name = "SkillDunkHoopCrater"
		parent.add_child(hoop)
		hoop.setup_hoop(center, r, Tuning.SKILL_DUNK_HOOP_SEC, get_hoop_crater_texture())

	SFX.play("sledge_slam", 1.8)
	SFX.play("metal_hit", 1.2, 0.92)
	FX.add_trauma(Tuning.SKILL_DUNK_SHAKE)
	FX.trigger_hitstop(0.06)
	if is_instance_valid(_ball):
		_ball.queue_free()
		_ball = null
	if is_instance_valid(_ball_trail):
		HeroFx.fade_trail(_ball_trail, 0.14)
		_ball_trail = null
	HeroFx.shock(parent, center, r * 1.5, 0.52, 2.4)
	HeroFx.blaze(parent, center + Vector3.UP * 0.2, 12, r * 0.9, r * 0.6, 0.45)
	HeroFx.rubble(parent, center, r * 1.02, 1.2)
	HeroFx.needles(parent, center + Vector3.UP * 0.3, 12, r * 0.4, r * 1.7, 0.34, 0.28, true, Vector3.ZERO, 0.6, "gold")
	if parent != null:
		ArcanaFX.flash_light(parent, center + Vector3(0.0, 1.6, 0.0), HeroFx.cols()[1], 6.0, r * 3.0, 0.3)
	FX.spawn_sparks(center + Vector3(0.0, 0.5, 0.0), Vector3.UP, 16, HeroFx.cols()[0])
	FX.spawn_dust(center + Vector3(0.0, 0.2, 0.0), Vector3.UP, 20, Palette.RUBBLE_DUST, Vector3(r * 0.55, 0.35, r * 0.55))
	RunState.emit_noise(120.0, center)
