class_name VFX3D
extends RefCounted

# 3D 一次性粒子特效生成器（GPUParticles3D）：火花、玻璃闪点、飘落棉絮、上升烟雾

const _PAL = preload("res://config/palette.gd")
const _P5_FX_ROOT: String = "res://ui/kit/fx_p5"
static var _p5_tex_cache: Dictionary = {}
static var _puff_mats: Dictionary = {} # 烟火团共用材质，不必每次爆炸都新建


static func puff_material(kind: String) -> ShaderMaterial:
	# kind：fire 火球 / smoke 黑烟（底部映火光）/ dust 灰尘
	if not _puff_mats.has(kind):
		var m := ShaderMaterial.new()
		m.shader = preload("res://fx/toon_puff.gdshader")
		m.set_shader_parameter("is_fire", kind == "fire")
		m.set_shader_parameter("glow", 1.0 if kind == "smoke" else 0.0)
		_puff_mats[kind] = m
	return _puff_mats[kind] as ShaderMaterial


static func _puff_mesh(radius: float, kind: String) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 14
	m.rings = 8
	m.material = puff_material(kind)
	return m


static func get_p5_texture(fx_name: String) -> Texture2D:
	if _p5_tex_cache.has(fx_name):
		return _p5_tex_cache[fx_name] as Texture2D
	var path: String = "%s/%s.png" % [_P5_FX_ROOT, fx_name]
	var tex: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	_p5_tex_cache[fx_name] = tex
	return tex


class P5SpritePoolNode extends Sprite3D:
	var active: bool = false
	var _age: float = 0.0
	var _duration: float = 0.20
	var _start_scale: Vector3 = Vector3.ONE
	var _end_scale: Vector3 = Vector3.ONE
	var _base_color: Color = Color.WHITE
	var _start_alpha: float = 1.0
	var _hold_ratio: float = 0.0
	var _spin_speed: float = 0.0
	var _drift_vel: Vector3 = Vector3.ZERO

	func _init() -> void:
		centered = true
		shaded = false
		double_sided = true
		alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visible = false
		set_process(false)

	func trigger(
		tex: Texture2D,
		world_pos: Vector3,
		p_pixel_size: float,
		duration: float,
		start_scale: Vector3,
		end_scale: Vector3,
		tint_color: Color,
		start_alpha: float,
		billboard_mode: int,
		sprite_axis: int,
		rot_euler: Vector3,
		p_flip_h: bool,
		priority: int,
		hold_ratio: float = 0.0,
		spin_speed: float = 0.0,
		drift_vel: Vector3 = Vector3.ZERO
	) -> void:
		if tex == null:
			return
		texture = tex
		position = world_pos
		pixel_size = p_pixel_size
		billboard = billboard_mode
		axis = sprite_axis
		rotation = rot_euler
		flip_h = p_flip_h
		flip_v = false
		render_priority = priority
		_age = 0.0
		_duration = maxf(duration, 0.04)
		_start_scale = start_scale
		_end_scale = end_scale
		_base_color = tint_color
		_start_alpha = clampf(start_alpha, 0.05, 1.0)
		_hold_ratio = clampf(hold_ratio, 0.0, 0.75)
		_spin_speed = spin_speed
		_drift_vel = drift_vel
		scale = _start_scale
		modulate = Color(_base_color.r, _base_color.g, _base_color.b, _start_alpha)
		active = true
		visible = true
		set_process(true)

	func deactivate() -> void:
		active = false
		visible = false
		set_process(false)

	func _process(delta: float) -> void:
		_age += delta
		var t: float = clampf(_age / _duration, 0.0, 1.0)
		var ease_t: float = 1.0 - pow(1.0 - t, 2.5)
		scale = _start_scale.lerp(_end_scale, ease_t)
		if _drift_vel != Vector3.ZERO:
			position += _drift_vel * delta
		if absf(_spin_speed) > 0.001:
			if axis == Vector3.AXIS_Y:
				rotation.y += _spin_speed * delta
			else:
				rotation.z += _spin_speed * delta
		var fade_t: float = 0.0 if t <= _hold_ratio else clampf((t - _hold_ratio) / maxf(1.0 - _hold_ratio, 0.01), 0.0, 1.0)
		var alpha: float = _start_alpha * (1.0 - fade_t) * (1.0 - fade_t)
		modulate = Color(_base_color.r, _base_color.g, _base_color.b, alpha)
		if t >= 1.0:
			deactivate()


class BurstNode extends GPUParticles3D:
	var _age: float = 0.0
	var _max_age: float = 1.5

	func start_burst(life_sec: float) -> void:
		_max_age = life_sec + 0.5
		one_shot = true
		emitting = true

	func _process(delta: float) -> void:
		_age += delta
		if _age >= _max_age:
			queue_free()


class GhostSpriteNode extends Sprite3D:
	var _age: float = 0.0
	var _duration: float = 0.24
	var _base_color: Color = Color.WHITE
	var _start_alpha: float = 0.58
	var _glow_boost: float = 1.0

	func setup_ghost(tex: Texture2D, p_pixel_size: float, tint_col: Color, start_alpha: float, duration: float, glow_boost: float = 1.0) -> void:
		texture = tex
		pixel_size = p_pixel_size
		centered = true
		billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		shaded = false
		alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		render_priority = 4
		_base_color = tint_col
		_start_alpha = clampf(start_alpha, 0.05, 1.0)
		_duration = maxf(duration, 0.05)
		_glow_boost = maxf(glow_boost, 1.0)
		modulate = Color(_base_color.r * _glow_boost, _base_color.g * _glow_boost, _base_color.b * _glow_boost, _start_alpha)
		scale = Vector3(1.12, 1.70, 1.0)

	func _process(delta: float) -> void:
		_age += delta
		var t: float = clampf(_age / _duration, 0.0, 1.0)
		var alpha: float = _start_alpha * (1.0 - t) * (1.0 - t)
		var g: float = lerpf(_glow_boost, 1.0, t)
		modulate = Color(_base_color.r * g, _base_color.g * g, _base_color.b * g, alpha)
		var sc: float = lerpf(1.0, 0.90, t)
		scale = Vector3(1.12, 1.70, 1.0) * sc # 和 PlayerSprite.VIEW_SCALE 一致
		if t >= 1.0:
			queue_free()


class FlashLightNode extends OmniLight3D:
	var _age: float = 0.0
	var _duration: float = 0.12
	var _start_energy: float = 12.0

	func setup_flash(color: Color, start_energy: float, max_range: float, duration: float) -> void:
		light_color = color
		light_energy = start_energy
		omni_range = max_range
		omni_attenuation = 1.35
		shadow_enabled = false
		_start_energy = start_energy
		_duration = maxf(duration, 0.04)

	func _process(delta: float) -> void:
		_age += delta
		var t: float = clampf(_age / _duration, 0.0, 1.0)
		light_energy = _start_energy * (1.0 - t) * (1.0 - t)
		if t >= 1.0:
			queue_free()


class ExpandingRingNode extends MeshInstance3D:
	# 贴地扩散的一圈：和主角冲击环同一套漫画画法，颜色按传进来的主色挑一组
	var _age: float = 0.0
	var _duration: float = 0.28
	var _start_scale: float = 0.4
	var _end_scale: float = 4.0
	var _mat: ShaderMaterial = null

	func setup_ring(start_diam: float, end_diam: float, duration: float, col: Color, _emission_energy: float) -> void:
		var plane := PlaneMesh.new()
		plane.size = Vector2(1.0, 1.0)
		mesh = plane
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_start_scale = maxf(start_diam, 0.1)
		_end_scale = maxf(end_diam, 0.5)
		_duration = maxf(duration, 0.05)
		var kind: String = "dust" if col.s < 0.35 else ("jade" if col.h > 0.25 and col.h < 0.7 else ("gold" if col.h > 0.09 and col.h <= 0.25 else "fire"))
		_mat = HeroFx.mat(HeroFx.RING, 3, kind)
		_mat.set_shader_parameter("thick", 0.10 if kind == "dust" else 0.20)
		material_override = _mat
		scale = Vector3(_start_scale, 1.0, _start_scale)

	func _process(delta: float) -> void:
		_age += delta
		var t: float = clampf(_age / _duration, 0.0, 1.0)
		var sc: float = lerpf(_start_scale, _end_scale, 1.0 - pow(1.0 - t, 3.0))
		scale = Vector3(sc, 1.0, sc)
		if _mat != null:
			_mat.set_shader_parameter("progress", t)
		if t >= 1.0:
			queue_free()


class FireballCoreNode extends MeshInstance3D:
	# 爆炸中心膨胀的大火球：白热 -> 橙 -> 赤红，最后被啃碎
	var _age: float = 0.0
	var _duration: float = 0.24
	var _start_r: float = 0.4
	var _end_r: float = 2.4
	var _mat: ShaderMaterial = null

	func setup_core(start_r: float, end_r: float, duration: float) -> void:
		var sph := SphereMesh.new()
		sph.radius = 1.0
		sph.height = 2.0
		sph.radial_segments = 28
		sph.rings = 16
		mesh = sph
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_start_r = start_r
		_end_r = end_r
		_duration = maxf(duration, 0.05) * 1.5
		_mat = ShaderMaterial.new()
		_mat.shader = preload("res://fx/fire_core.gdshader")
		_mat.set_shader_parameter("seed", randf() * 40.0)
		_mat.set_shader_parameter("t", 0.0)
		material_override = _mat
		scale = Vector3(start_r, start_r, start_r)

	func _process(delta: float) -> void:
		_age += delta
		var t: float = clampf(_age / _duration, 0.0, 1.0)
		var r: float = lerpf(_start_r, _end_r, 1.0 - pow(1.0 - t, 3.5))
		scale = Vector3(r, r * 0.88, r)
		_mat.set_shader_parameter("t", t)
		if t >= 1.0:
			queue_free()


static func spawn_sparks(parent: Node3D, world_pos: Vector3, hit_dir: Vector3, count: int, primary_color: Color = Color.TRANSPARENT) -> void:
	if not is_instance_valid(parent) or count <= 0:
		return
	var col: Color = _PAL.SPARK if primary_color.a <= 0.0 else primary_color
	var burst := BurstNode.new()
	burst.position = world_pos
	burst.amount = count
	burst.lifetime = 0.34
	burst.explosiveness = 0.95
	burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var pmat := ParticleProcessMaterial.new()
	var dir: Vector3 = hit_dir.normalized() if hit_dir.length_squared() > 0.001 else Vector3.UP
	pmat.direction = (dir + Vector3(0.0, 0.55, 0.0)).normalized()
	pmat.spread = 58.0
	pmat.initial_velocity_min = 4.5
	pmat.initial_velocity_max = 9.5
	pmat.gravity = Vector3(0.0, -14.0, 0.0)
	pmat.damping_min = 2.0
	pmat.damping_max = 4.0
	pmat.scale_min = 0.65
	pmat.scale_max = 1.25
	pmat.particle_flag_align_y = true
	pmat.color_ramp = _make_fade_gradient(col, col.lerp(_PAL.COIN, 0.5))
	pmat.scale_curve = _make_scale_curve(1.0, 0.15)
	burst.process_material = pmat
	_keep("spawn_sparks:burst", pmat)

	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.032, 0.22, 0.032)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(2.4, 2.4, 2.4) # 无光照材质的亮度直接乘进颜色
	mesh.material = mat
	_keep("spawn_sparks:mesh", mat)
	burst.draw_pass_1 = mesh

	parent.add_child(burst)
	burst.start_burst(burst.lifetime)


static func spawn_glass_glints(parent: Node3D, world_pos: Vector3, hit_dir: Vector3, count: int) -> void:
	if not is_instance_valid(parent) or count <= 0:
		return
	var burst := BurstNode.new()
	burst.position = world_pos
	burst.amount = count
	burst.lifetime = 0.45
	burst.explosiveness = 0.92
	burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var pmat := ParticleProcessMaterial.new()
	var dir: Vector3 = hit_dir.normalized() if hit_dir.length_squared() > 0.001 else Vector3.UP
	pmat.direction = (dir + Vector3(0.0, 0.65, 0.0)).normalized()
	pmat.spread = 78.0
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(0.4, 0.45, 0.3)
	pmat.initial_velocity_min = 3.2
	pmat.initial_velocity_max = 7.4
	pmat.gravity = Vector3(0.0, -9.8, 0.0)
	pmat.angular_velocity_min = -320.0
	pmat.angular_velocity_max = 320.0
	pmat.scale_min = 0.6
	pmat.scale_max = 1.3
	pmat.color = _PAL.GLASS_HI
	pmat.color_ramp = _make_fade_gradient(_PAL.GLASS_HI, _PAL.SPARK)
	pmat.scale_curve = _make_scale_curve(1.1, 0.1)
	burst.process_material = pmat
	_keep("spawn_glass_glints:burst", pmat)

	var mesh := PrismMesh.new()
	mesh.size = Vector3(0.09, 0.09, 0.02)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = _PAL.GLASS_HI
	mat.emission_energy_multiplier = 3.8
	mat.roughness = 0.08
	mesh.material = mat
	_keep("spawn_glass_glints:mesh", mat)
	burst.draw_pass_1 = mesh

	parent.add_child(burst)
	burst.start_burst(burst.lifetime)


static func spawn_fluff(parent: Node3D, world_pos: Vector3, hit_dir: Vector3, count: int, spread_extents: Vector3 = Vector3(0.55, 0.35, 0.35)) -> void:
	if not is_instance_valid(parent) or count <= 0:
		return
	var burst := BurstNode.new()
	burst.position = world_pos
	burst.amount = count
	burst.lifetime = 2.2
	burst.explosiveness = 0.88
	burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var pmat := ParticleProcessMaterial.new()
	var dir: Vector3 = hit_dir.normalized() if hit_dir.length_squared() > 0.001 else Vector3.UP
	pmat.direction = (dir * 0.55 + Vector3(0.0, 0.85, 0.0)).normalized()
	pmat.spread = 85.0
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = spread_extents
	pmat.initial_velocity_min = 1.6
	pmat.initial_velocity_max = 4.2
	# 棉絮很轻：低重力 + 高空气阻力 + 微风湍流，慢慢飘落
	pmat.gravity = Vector3(0.0, -1.15, 0.0)
	pmat.damping_min = 3.4
	pmat.damping_max = 5.4
	pmat.turbulence_enabled = true
	pmat.turbulence_noise_strength = 0.65
	pmat.turbulence_influence_min = 0.25
	pmat.turbulence_influence_max = 0.55
	pmat.scale_min = 0.7
	pmat.scale_max = 1.45
	pmat.color = _PAL.FLUFF
	pmat.color_ramp = _make_fade_gradient(_PAL.FLUFF, _PAL.UI_TEXT)
	burst.process_material = pmat
	_keep("spawn_fluff:burst", pmat)

	var mesh := SphereMesh.new()
	mesh.radius = 0.075
	mesh.height = 0.13
	mesh.radial_segments = 8
	mesh.rings = 4
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.95
	mesh.material = mat
	_keep("spawn_fluff:mesh", mat)
	burst.draw_pass_1 = mesh

	parent.add_child(burst)
	burst.start_burst(burst.lifetime)


static func spawn_smoke(parent: Node3D, world_pos: Vector3, count: int) -> void:
	if not is_instance_valid(parent) or count <= 0:
		return
	var burst := BurstNode.new()
	burst.position = world_pos
	burst.amount = count
	burst.lifetime = 2.4
	burst.explosiveness = 0.25
	burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var pmat := ParticleProcessMaterial.new()
	pmat.direction = Vector3(0.0, 1.0, 0.0)
	pmat.spread = 28.0
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pmat.emission_sphere_radius = 0.25
	pmat.initial_velocity_min = 0.7
	pmat.initial_velocity_max = 1.6
	pmat.gravity = Vector3(0.0, 1.1, 0.0)
	pmat.damping_min = 0.4
	pmat.damping_max = 0.9
	pmat.scale_min = 0.75
	pmat.scale_max = 1.2
	pmat.color_ramp = _make_smoke_gradient()
	pmat.scale_curve = _make_scale_curve(0.55, 2.5)
	burst.process_material = pmat
	_keep("spawn_smoke:burst", pmat)

	burst.draw_pass_1 = _puff_mesh(0.17, "dust")

	parent.add_child(burst)
	burst.start_burst(burst.lifetime)


static func spawn_dust(
	parent: Node3D,
	world_pos: Vector3,
	hit_dir: Vector3,
	count: int,
	dust_color: Color = Color.TRANSPARENT,
	spread_extents: Vector3 = Vector3(0.45, 0.35, 0.45)
) -> void:
	if not is_instance_valid(parent) or count <= 0:
		return
	var col: Color = _PAL.DASH_DUST if dust_color.a <= 0.0 else dust_color
	var calm: bool = StageRun.active # 烟团少一点、小一点、散得快一点，别把人盖住
	if calm:
		count = maxi(2, roundi(count * 0.55))
		col.a *= 0.72
	var burst := BurstNode.new()
	burst.position = world_pos
	burst.amount = count
	burst.lifetime = 0.5 if calm else 0.72
	burst.explosiveness = 0.92
	burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var pmat := ParticleProcessMaterial.new()
	var dir: Vector3 = hit_dir.normalized() if hit_dir.length_squared() > 0.001 else Vector3.UP
	pmat.direction = (dir * 0.7 + Vector3(0.0, 0.6, 0.0)).normalized()
	pmat.spread = 80.0
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = spread_extents
	pmat.initial_velocity_min = 1.8
	pmat.initial_velocity_max = 5.4
	pmat.gravity = Vector3(0.0, -2.2, 0.0)
	pmat.damping_min = 3.2
	pmat.damping_max = 5.6
	pmat.scale_min = 0.7
	pmat.scale_max = 1.55
	pmat.color_ramp = _make_fade_gradient(col, col.lightened(0.15))
	pmat.scale_curve = _make_scale_curve(0.65, 1.25 if calm else 1.85)
	burst.process_material = pmat
	_keep("spawn_dust:burst", pmat)

	burst.draw_pass_1 = _puff_mesh(0.15, "dust")

	parent.add_child(burst)
	burst.start_burst(burst.lifetime)


static func spawn_dash_ghost(
	parent: Node3D,
	world_pos: Vector3,
	sprite_tex: Texture2D,
	p_pixel_size: float,
	tint_color: Color = Color.TRANSPARENT,
	start_alpha: float = 0.58,
	duration: float = 0.24,
	glow_boost: float = 1.0
) -> void:
	if not is_instance_valid(parent) or sprite_tex == null:
		return
	var col: Color = _PAL.DASH_GHOST if tint_color.a <= 0.0 else tint_color
	var ghost := GhostSpriteNode.new()
	ghost.position = world_pos
	ghost.setup_ghost(sprite_tex, p_pixel_size, col, start_alpha, duration, glow_boost)
	parent.add_child(ghost)


static func spawn_explosion_vfx(
	parent: Node3D,
	world_pos: Vector3,
	radius: float,
	is_car_blast: bool,
	ground_y: float = 0.0,
	flash_duration: float = 0.12,
	smoke_lifetime: float = 2.8
) -> void:
	if not is_instance_valid(parent):
		return
	var scale_mult: float = 1.38 if is_car_blast else 1.0

	# 1. 瞬间很亮的 OmniLight3D 闪光（0.12 秒）
	var flash := FlashLightNode.new()
	flash.position = Vector3(world_pos.x, maxf(world_pos.y, ground_y) + 1.25, world_pos.z)
	flash.setup_flash(_PAL.EXPLOSION_FIRE, 18.0 if is_car_blast else 12.0, 20.0 if is_car_blast else 14.0, flash_duration)
	parent.add_child(flash)

	# 2. 中心白热火球膨胀核
	var core := FireballCoreNode.new()
	core.position = Vector3(world_pos.x, maxf(world_pos.y, ground_y) + 0.55, world_pos.z)
	core.setup_core(0.45 * scale_mult, radius * 0.72, 0.28 if is_car_blast else 0.22)
	parent.add_child(core)

	# 3. 橙黄色发光大颗粒火球爆发
	var fire_burst := BurstNode.new()
	fire_burst.position = Vector3(world_pos.x, maxf(world_pos.y, ground_y) + 0.45, world_pos.z)
	fire_burst.amount = 42 if is_car_blast else 28
	fire_burst.lifetime = 0.52 if is_car_blast else 0.42
	fire_burst.explosiveness = 0.94
	fire_burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var f_pmat := ParticleProcessMaterial.new()
	f_pmat.direction = Vector3(0.0, 1.0, 0.0)
	f_pmat.spread = 115.0
	f_pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	f_pmat.emission_sphere_radius = 0.45 * scale_mult
	f_pmat.initial_velocity_min = 4.2 * scale_mult
	f_pmat.initial_velocity_max = 10.5 * scale_mult
	f_pmat.gravity = Vector3(0.0, 3.2, 0.0)
	f_pmat.damping_min = 3.8
	f_pmat.damping_max = 6.2
	f_pmat.scale_min = 0.85 * scale_mult
	f_pmat.scale_max = 1.75 * scale_mult
	f_pmat.color_ramp = _make_fireball_gradient()
	f_pmat.scale_curve = _make_scale_curve(1.35, 0.25)
	fire_burst.process_material = f_pmat
	_keep("spawn_explosion_vfx:fire_burst", f_pmat)

	fire_burst.draw_pass_1 = _puff_mesh(0.40, "fire")
	parent.add_child(fire_burst)
	fire_burst.start_burst(fire_burst.lifetime)

	# 4. 贴地冲击波环快速向外扩散
	var shock := ExpandingRingNode.new()
	shock.position = Vector3(world_pos.x, ground_y + 0.06, world_pos.z)
	shock.setup_ring(0.55, radius * 2.35, 0.32 if is_car_blast else 0.26, _PAL.EXPLOSION_SHOCKWAVE, 3.8)
	parent.add_child(shock)

	# 5. 浓黑烟柱持续 2.5~3.0 秒缓慢上升
	var smoke_burst := BurstNode.new()
	smoke_burst.position = Vector3(world_pos.x, maxf(world_pos.y, ground_y) + 0.55, world_pos.z)
	smoke_burst.amount = 26 if is_car_blast else 16
	smoke_burst.lifetime = smoke_lifetime * (0.62 if is_car_blast else 0.5)
	smoke_burst.explosiveness = 0.72
	smoke_burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var s_pmat := ParticleProcessMaterial.new()
	s_pmat.direction = Vector3(0.0, 1.0, 0.0)
	s_pmat.spread = 34.0
	s_pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	s_pmat.emission_sphere_radius = 0.72 * scale_mult
	s_pmat.initial_velocity_min = 1.4 * scale_mult
	s_pmat.initial_velocity_max = 3.2 * scale_mult
	s_pmat.gravity = Vector3(0.0, 1.35, 0.0)
	s_pmat.damping_min = 0.55
	s_pmat.damping_max = 1.25
	s_pmat.scale_min = 0.85 * scale_mult
	s_pmat.scale_max = 1.55 * scale_mult
	s_pmat.color_ramp = _make_black_smoke_gradient()
	s_pmat.scale_curve = _make_scale_curve(0.75, 2.1)
	smoke_burst.process_material = s_pmat
	_keep("spawn_explosion_vfx:smoke_burst", s_pmat)

	smoke_burst.draw_pass_1 = _puff_mesh(0.36, "smoke")
	parent.add_child(smoke_burst)
	smoke_burst.start_burst(smoke_burst.lifetime)

	# 6. 伴随大量高能火花四散
	spawn_sparks(parent, Vector3(world_pos.x, maxf(world_pos.y, ground_y) + 0.5, world_pos.z), Vector3.UP, 36 if is_car_blast else 24, _PAL.EXPLOSION_CORE)


static func spawn_fire_puff(parent: Node3D, world_pos: Vector3, scale_mult: float = 1.0) -> void:
	if not is_instance_valid(parent):
		return
	var burst := BurstNode.new()
	burst.position = world_pos
	burst.amount = 8
	burst.lifetime = 0.55
	burst.explosiveness = 0.72
	burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var pmat := ParticleProcessMaterial.new()
	pmat.direction = Vector3(0.0, 1.0, 0.0)
	pmat.spread = 36.0
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pmat.emission_sphere_radius = 0.35 * scale_mult
	pmat.initial_velocity_min = 1.4
	pmat.initial_velocity_max = 3.2
	pmat.gravity = Vector3(0.0, 2.5, 0.0)
	pmat.scale_min = 0.75 * scale_mult
	pmat.scale_max = 1.35 * scale_mult
	pmat.color_ramp = _make_fireball_gradient()
	pmat.scale_curve = _make_scale_curve(1.0, 0.2)
	burst.process_material = pmat
	_keep("spawn_fire_puff:burst", pmat)

	burst.draw_pass_1 = _puff_mesh(0.20, "fire")
	parent.add_child(burst)
	burst.start_burst(burst.lifetime)


static func spawn_landing_ring(parent: Node3D, world_pos: Vector3, radius: float, ground_y: float = 0.0) -> void:
	if not is_instance_valid(parent):
		return
	var ring := ExpandingRingNode.new()
	ring.position = Vector3(world_pos.x, ground_y + 0.05, world_pos.z)
	ring.setup_ring(0.55, radius * 2.1, 0.26, _PAL.DASH_DUST, 1.2)
	parent.add_child(ring)


static func spawn_perfect_dodge_ring(parent: Node3D, world_pos: Vector3, radius: float, ground_y: float = 0.0) -> void:
	if not is_instance_valid(parent):
		return
	var ring := ExpandingRingNode.new()
	ring.position = Vector3(world_pos.x, ground_y + 0.06, world_pos.z)
	ring.setup_ring(0.45, radius * 2.2, 0.34, _PAL.PERFECT_DODGE_GOLD, 4.5)
	parent.add_child(ring)


static func spawn_collapse_dust_wave(
	parent: Node3D,
	center_pos: Vector3,
	extents_xz: Vector2,
	ground_y: float = 0.0
) -> void:
	# 楼塌大场面：贴地向四周猛冲的滚滚烟尘浪 + 上升浓厚尘雾柱
	if not is_instance_valid(parent):
		return
	var hx: float = maxf(extents_xz.x * 0.48, 2.5)
	var hz: float = maxf(extents_xz.y * 0.48, 2.5)
	var diag_r: float = maxf(hx, hz)

	# 1. 贴地向外冲出的环状尘雾浪
	var wave := BurstNode.new()
	wave.position = Vector3(center_pos.x, ground_y + 0.55, center_pos.z)
	wave.amount = 72
	if StageRun.active: # 塌楼的烟浪薄一点，别把场子盖住
		wave.amount = maxi(6, wave.amount / 3)
	wave.lifetime = 1.9
	wave.explosiveness = 0.92
	wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var pmat := ParticleProcessMaterial.new()
	pmat.direction = Vector3(0.0, 0.12, 0.0)
	pmat.spread = 180.0
	pmat.flatness = 0.82
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(hx, 0.35, hz)
	pmat.initial_velocity_min = 5.5
	pmat.initial_velocity_max = 12.5
	pmat.gravity = Vector3(0.0, 0.45, 0.0)
	pmat.damping_min = 2.6
	pmat.damping_max = 4.4
	pmat.scale_min = 0.7
	pmat.scale_max = 2.1
	pmat.color_ramp = _make_dissolve_gradient(_PAL.RUBBLE_DUST)
	pmat.scale_curve = _make_scale_curve(0.55, 1.25)
	wave.process_material = pmat
	_keep("spawn_collapse_dust_wave:wave", pmat)

	wave.draw_pass_1 = _puff_mesh(0.26 if StageRun.active else 0.46, "dust")
	parent.add_child(wave)
	wave.start_burst(wave.lifetime)

	# 2. 贴地超大冲击波扩散圈
	var ring := ExpandingRingNode.new()
	ring.position = Vector3(center_pos.x, ground_y + 0.08, center_pos.z)
	ring.setup_ring(diag_r * 1.1, diag_r * 3.8, 0.65, _PAL.RUBBLE_DUST, 1.4)
	parent.add_child(ring)


static func _make_fireball_gradient() -> GradientTexture1D:
	var grad := Gradient.new()
	grad.set_offset(0, 0.0)
	grad.set_color(0, Color(_PAL.EXPLOSION_CORE.r, _PAL.EXPLOSION_CORE.g, _PAL.EXPLOSION_CORE.b, 1.0))
	grad.set_offset(1, 1.0)
	grad.set_color(1, Color(_PAL.EXPLOSION_FIRE_DEEP.r, _PAL.EXPLOSION_FIRE_DEEP.g, _PAL.EXPLOSION_FIRE_DEEP.b, 0.0))
	grad.add_point(0.32, Color(_PAL.EXPLOSION_FIRE.r, _PAL.EXPLOSION_FIRE.g, _PAL.EXPLOSION_FIRE.b, 0.96))
	grad.add_point(0.72, Color(_PAL.EXPLOSION_FIRE_DEEP.r, _PAL.EXPLOSION_FIRE_DEEP.g, _PAL.EXPLOSION_FIRE_DEEP.b, 0.65))
	var tex := GradientTexture1D.new()
	tex.gradient = grad
	return tex


static func _make_black_smoke_gradient() -> GradientTexture1D:
	var grad := Gradient.new()
	grad.set_offset(0, 0.0)
	grad.set_color(0, Color(_PAL.EXPLOSION_SMOKE.r, _PAL.EXPLOSION_SMOKE.g, _PAL.EXPLOSION_SMOKE.b, 0.0))
	grad.set_offset(1, 1.0)
	grad.set_color(1, Color(_PAL.SMOKE.r, _PAL.SMOKE.g, _PAL.SMOKE.b, 0.0))
	grad.add_point(0.08, Color(_PAL.EXPLOSION_SMOKE.r * 1.5, _PAL.EXPLOSION_SMOKE.g * 1.5, _PAL.EXPLOSION_SMOKE.b * 1.5, 0.95))
	grad.add_point(0.50, Color(_PAL.EXPLOSION_SMOKE.r * 1.8, _PAL.EXPLOSION_SMOKE.g * 1.8, _PAL.EXPLOSION_SMOKE.b * 1.8, 0.52))
	var tex := GradientTexture1D.new()
	tex.gradient = grad
	return tex


static func _make_fade_gradient(start_col: Color, end_col: Color) -> GradientTexture1D:
	var grad := Gradient.new()
	grad.set_offset(0, 0.0)
	grad.set_color(0, Color(start_col.r, start_col.g, start_col.b, 1.0))
	grad.set_offset(1, 1.0)
	grad.set_color(1, Color(end_col.r, end_col.g, end_col.b, 0.0))
	grad.add_point(0.65, Color(end_col.r, end_col.g, end_col.b, 0.9))
	var tex := GradientTexture1D.new()
	tex.gradient = grad
	return tex


static func _make_dissolve_gradient(col: Color) -> GradientTexture1D:
	# 塌楼烟尘：很快开始被啃碎，别一直糊住画面
	var grad := Gradient.new()
	grad.set_offset(0, 0.0)
	grad.set_color(0, Color(col.r, col.g, col.b, 1.0))
	grad.set_offset(1, 1.0)
	grad.set_color(1, Color(col.r, col.g, col.b, 0.05))
	grad.add_point(0.25, Color(col.r, col.g, col.b, 0.72))
	grad.add_point(0.6, Color(col.r, col.g, col.b, 0.42))
	var tex := GradientTexture1D.new()
	tex.gradient = grad
	return tex


static func _make_smoke_gradient() -> GradientTexture1D:
	var grad := Gradient.new()
	grad.set_offset(0, 0.0)
	grad.set_color(0, Color(_PAL.TV_BODY.r, _PAL.TV_BODY.g, _PAL.TV_BODY.b, 0.0))
	grad.set_offset(1, 1.0)
	grad.set_color(1, Color(_PAL.SMOKE.r, _PAL.SMOKE.g, _PAL.SMOKE.b, 0.0))
	grad.add_point(0.2, Color(_PAL.SMOKE.r, _PAL.SMOKE.g, _PAL.SMOKE.b, 0.75))
	grad.add_point(0.7, Color(_PAL.SMOKE.r, _PAL.SMOKE.g, _PAL.SMOKE.b, 0.42))
	var tex := GradientTexture1D.new()
	tex.gradient = grad
	return tex


static func _make_scale_curve(start_val: float, end_val: float) -> CurveTexture:
	var curve := Curve.new()
	curve.min_value = 0.0
	curve.max_value = maxf(start_val, end_val) + 0.5
	curve.add_point(Vector2(0.0, start_val))
	curve.add_point(Vector2(1.0, end_val))
	var tex := CurveTexture.new()
	tex.curve = curve
	return tex


static var _kept: Dictionary = {}


## 每种粒子材质留住一份。不留的话，特效放完材质全销毁，下次命中又要重新编译着色器，每打一下白卡十几毫秒
static func _keep(key: String, m: Material) -> void:
	if not _kept.has(key):
		_kept[key] = m
