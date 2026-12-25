extends CanvasLayer
## 二阶段奶月夜：3D 真实月夜打光（冷色月光 + 方向一致阴影 + 战斗中心柔和月光池）+ 四周径向暗角 + 右上角柔和奶月光源与斜向月光束。

const _VIGNETTE_SHADER_CODE := """
shader_type canvas_item;

uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform float max_alpha : hint_range(0.0, 1.0) = 0.46;
uniform vec3 night_color : source_color = vec3(0.04, 0.05, 0.18);
uniform float rage_strength : hint_range(0.0, 1.0) = 0.0;
uniform float time_sec = 0.0;

void fragment() {
	// 画面中心略偏下对准战斗区，中心 50% 保持完全透明，仅四周渐变加深夜色
	vec2 d = (UV - vec2(0.50, 0.48)) * vec2(1.04, 1.16);
	float dist = length(d);
	float edge = smoothstep(0.36, 0.90, dist);
	float night_a = edge * max_alpha * strength;
	vec3 col = night_color;
	float out_a = night_a;
	if (rage_strength > 0.001) {
		float rage_edge = smoothstep(0.46, 0.86, dist);
		float pulse = 0.78 + 0.22 * sin(time_sec * 6.0);
		float rage_a = rage_edge * 0.42 * rage_strength * pulse;
		col = mix(col, vec3(0.86, 0.04, 0.08), clamp(rage_a * 2.1, 0.0, 1.0));
		out_a = max(out_a, rage_a);
	}
	COLOR = vec4(col, out_a);
}
"""

var age := 0.0
var strength := 0.0
var rage := false
var hide_disc := false
var fading := false:
	set(value):
		if fading == value:
			return
		fading = value
		if fading and is_inside_tree():
			_start_fade_to_day()

var world: Node
var boss: Node3D
var player: Node3D

var overlay: Control
var _vignette_rect: ColorRect
var _vignette_mat: ShaderMaterial
var _light_tween: Tween

var _sun: DirectionalLight3D
var _fill: DirectionalLight3D
var _world_env: WorldEnvironment
var _moon_pool: SpotLight3D
var _lights_bound := false
var _lights_restored := false

var _day_sun_color := Color.WHITE
var _day_sun_energy := 1.35
var _day_sun_quat := Quaternion.IDENTITY
var _night_sun_quat := Quaternion.IDENTITY
var _day_fill_color := Color.WHITE
var _day_fill_energy := 0.45
var _day_ambient_color := Color.WHITE
var _day_ambient_energy := 0.48
var _day_fog_color := Color.WHITE
var _day_fog_energy := 0.4
var _day_bg_color := Color.BLACK
var _day_exposure := 1.05
var _pool_focus := Vector3.ZERO


class MoonCanvas extends Control:
	var state: Node
	var moon: Texture2D = preload("res://ui/kit/nailong/misc/nai_moon.png")

	func _draw() -> void:
		var alpha: float = state.strength
		if alpha <= 0.002:
			return
		var vp: Vector2 = get_viewport_rect().size
		var rise_t: float = clampf(float(state.age) / maxf(Tuning.NAILONG_MOON_RISE_DURATION, 0.01), 0.0, 1.0)
		var ease_t: float = 1.0 - pow(1.0 - rise_t, 3.0)
		var target_center := Vector2(vp.x * Tuning.NAILONG_MOON_SCREEN_X, Tuning.NAILONG_MOON_SCREEN_Y)
		var start_center := Vector2(vp.x + 36.0, Tuning.NAILONG_MOON_SCREEN_Y - 42.0)
		var center: Vector2 = start_center.lerp(target_center, ease_t)

		# 1. 淡淡的斜向月光束（从右上角奶月射向左下方战斗区，方向与 3D 主光一致）
		var ray_dir := Vector2(-0.78, 0.62).normalized()
		var beam_specs: Array = [
			[-0.22, 460.0, 20.0, 125.0, 0.085],
			[-0.08, 660.0, 28.0, 185.0, 0.115],
			[0.04, 600.0, 24.0, 165.0, 0.095],
			[0.16, 440.0, 18.0, 118.0, 0.075],
		]
		for bi: int in range(beam_specs.size()):
			var spec: Array = beam_specs[bi] as Array
			var ang_off: float = float(spec[0])
			var b_len: float = float(spec[1])
			var w_near: float = float(spec[2])
			var w_far: float = float(spec[3])
			var base_a: float = float(spec[4])
			var shimmer: float = 0.88 + 0.12 * sin(float(state.age) * 0.95 + float(bi) * 1.7)
			var dir_i: Vector2 = ray_dir.rotated(ang_off)
			var perp_i := Vector2(-dir_i.y, dir_i.x)
			var p0: Vector2 = center + dir_i * 18.0 - perp_i * w_near
			var p1: Vector2 = center + dir_i * 18.0 + perp_i * w_near
			var p2: Vector2 = center + dir_i * b_len + perp_i * w_far
			var p3: Vector2 = center + dir_i * b_len - perp_i * w_far
			var c_near := Color(0.84, 0.92, 1.0, alpha * base_a * shimmer)
			var c_far := Color(0.68, 0.82, 1.0, 0.0)
			draw_polygon(
				PackedVector2Array([p0, p1, p2, p3]),
				PackedColorArray([c_near, c_near, c_far, c_far])
			)

		# 2. 柔和多层月光光晕（外圈冷蓝白 + 内圈淡奶白，无旋转硬线条）
		for i: int in range(13, 0, -1):
			var frac: float = float(i) / 13.0
			var glow_r: float = lerpf(42.0, 265.0, frac * frac)
			var glow_col: Color = Color(0.96, 0.95, 0.86).lerp(Color(0.58, 0.76, 1.0), frac)
			var glow_a: float = alpha * lerpf(0.068, 0.012, frac)
			draw_circle(center, glow_r, Color(glow_col.r, glow_col.g, glow_col.b, glow_a))

		# 3. 奶月本体（缩小、柔和退居右上角，保留左侧奶蛙眼睛清晰可见）
		if not state.hide_disc:
			var max_dim: float = maxf(float(moon.get_width()), float(moon.get_height()))
			var sz := Vector2(moon.get_size()) * (Tuning.NAILONG_MOON_SIZE / maxf(max_dim, 1.0))
			draw_texture_rect(moon, Rect2(center - sz * 0.5, sz), false, Color(0.92, 0.95, 1.0, alpha * 0.80))
			# 叠一层淡淡冷月光柔化边缘，让月亮像发光光源而非硬贴图
			draw_circle(center, Tuning.NAILONG_MOON_SIZE * 0.58, Color(0.86, 0.93, 1.0, alpha * 0.11))

		# 4. 进夜瞬间"无限奶读"月光涟漪
		if float(state.age) < Tuning.NAILONG_MOON_RISE_DURATION:
			var ripple_p: float = clampf(float(state.age) / Tuning.NAILONG_MOON_RISE_DURATION, 0.0, 1.0)
			var ripple_a: float = alpha * (1.0 - ripple_p) * 0.75
			draw_arc(vp * 0.5, float(state.age) * 460.0, 0.0, TAU, 96, Color(0.86, 0.91, 1.0, ripple_a), 5.0, true)


func setup(p_world: Node, p_boss: Node3D = null, p_player: Node3D = null) -> void:
	world = p_world
	boss = p_boss
	player = p_player


func _ready() -> void:
	layer = 0
	# 1. 全屏径向暗角（中心透明，仅边缘夜色加深；位于 HUD 下方）
	var shader := Shader.new()
	shader.code = _VIGNETTE_SHADER_CODE
	_vignette_mat = ShaderMaterial.new()
	_vignette_mat.shader = shader
	_vignette_mat.set_shader_parameter("max_alpha", Tuning.NAILONG_NIGHT_ALPHA)
	_vignette_mat.set_shader_parameter("strength", 0.0)
	_vignette_rect = ColorRect.new()
	_vignette_rect.name = "NightVignette"
	_vignette_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vignette_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette_rect.material = _vignette_mat
	add_child(_vignette_rect)

	# 2. 奶月光源与斜向光束画布
	overlay = MoonCanvas.new()
	overlay.name = "MoonCanvas"
	overlay.state = self
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)

	_bind_scene_lights()
	_start_enter_night()


func _bind_scene_lights() -> void:
	var scene_root: Node = world if is_instance_valid(world) else get_tree().current_scene
	if not is_instance_valid(scene_root):
		return
	_sun = scene_root.get_node_or_null(NodePath("WindowSunLight")) as DirectionalLight3D
	_fill = scene_root.get_node_or_null(NodePath("CameraFillLight")) as DirectionalLight3D
	_world_env = scene_root.get_node_or_null(NodePath("WorldEnvironment")) as WorldEnvironment

	if is_instance_valid(_sun):
		_day_sun_color = _sun.light_color
		_day_sun_energy = _sun.light_energy
		_day_sun_quat = _sun.global_transform.basis.orthonormalized().get_rotation_quaternion()
		# 月光从右上角（+X, +Y, -Z）斜射向画面左下方，影子朝月亮反方向投射
		var moon_dir := Vector3(-9.0, -8.2, 7.2).normalized()
		_night_sun_quat = Transform3D.IDENTITY.looking_at(moon_dir, Vector3.UP).basis.orthonormalized().get_rotation_quaternion()
	if is_instance_valid(_fill):
		_day_fill_color = _fill.light_color
		_day_fill_energy = _fill.light_energy
	if is_instance_valid(_world_env) and _world_env.environment != null:
		var env: Environment = _world_env.environment
		_day_ambient_color = env.ambient_light_color
		_day_ambient_energy = env.ambient_light_energy
		_day_fog_color = env.fog_light_color
		_day_fog_energy = env.fog_light_energy
		_day_bg_color = env.background_color
		_day_exposure = env.tonemap_exposure

	# 战斗中心月光柔和聚光（不投阴影，避免与主月光双重影子；确保战斗中心清晰明亮）
	_moon_pool = SpotLight3D.new()
	_moon_pool.name = "NailongMoonPoolLight"
	_moon_pool.light_color = Tuning.NAILONG_MOON_POOL_COLOR
	_moon_pool.light_energy = 0.0
	_moon_pool.spot_range = Tuning.NAILONG_MOON_POOL_RANGE
	_moon_pool.spot_angle = Tuning.NAILONG_MOON_POOL_ANGLE
	_moon_pool.spot_angle_attenuation = 1.35
	_moon_pool.spot_attenuation = 0.72
	_moon_pool.light_specular = 0.35
	_moon_pool.shadow_enabled = false
	scene_root.add_child(_moon_pool)
	_pool_focus = _compute_combat_focus()
	_sync_moon_pool_transform()
	_lights_bound = true


func _start_enter_night() -> void:
	if _light_tween != null and _light_tween.is_valid():
		_light_tween.kill()
	_light_tween = create_tween()
	_light_tween.set_trans(Tween.TRANS_SINE)
	_light_tween.set_ease(Tween.EASE_IN_OUT)
	_light_tween.tween_method(_apply_night_strength, strength, 1.0, 1.65)


func _start_fade_to_day() -> void:
	if _light_tween != null and _light_tween.is_valid():
		_light_tween.kill()
	_light_tween = create_tween()
	_light_tween.set_trans(Tween.TRANS_SINE)
	_light_tween.set_ease(Tween.EASE_IN_OUT)
	_light_tween.tween_method(_apply_night_strength, strength, 0.0, maxf(Tuning.NAILONG_MOON_FADE_DURATION, 0.2))
	_light_tween.finished.connect(func():
		restore_daylight_immediately()
		queue_free()
	)


func _apply_night_strength(s: float) -> void:
	strength = clampf(s, 0.0, 1.0)
	if _vignette_mat != null:
		_vignette_mat.set_shader_parameter("strength", strength)
	if not _lights_bound:
		return
	if is_instance_valid(_sun):
		_sun.light_color = _day_sun_color.lerp(Tuning.NAILONG_NIGHT_SUN_COLOR, strength)
		_sun.light_energy = lerpf(_day_sun_energy, Tuning.NAILONG_NIGHT_SUN_ENERGY, strength)
		_sun.shadow_enabled = true
		var cur_q: Quaternion = _day_sun_quat.slerp(_night_sun_quat, strength)
		_sun.global_transform.basis = Basis(cur_q)
	if is_instance_valid(_fill):
		_fill.light_color = _day_fill_color.lerp(Tuning.NAILONG_NIGHT_FILL_COLOR, strength)
		_fill.light_energy = lerpf(_day_fill_energy, Tuning.NAILONG_NIGHT_FILL_ENERGY, strength)
	if is_instance_valid(_world_env) and _world_env.environment != null:
		var env: Environment = _world_env.environment
		env.ambient_light_color = _day_ambient_color.lerp(Tuning.NAILONG_NIGHT_AMBIENT_COLOR, strength)
		env.ambient_light_energy = lerpf(_day_ambient_energy, Tuning.NAILONG_NIGHT_AMBIENT_ENERGY, strength)
		env.fog_light_color = _day_fog_color.lerp(Tuning.NAILONG_NIGHT_FOG_COLOR, strength)
		env.fog_light_energy = lerpf(_day_fog_energy, Tuning.NAILONG_NIGHT_FOG_ENERGY, strength)
		env.background_color = _day_bg_color.lerp(Tuning.NAILONG_NIGHT_BG_COLOR, strength)
		env.tonemap_exposure = lerpf(_day_exposure, Tuning.NAILONG_NIGHT_EXPOSURE, strength)
	if is_instance_valid(_moon_pool):
		_moon_pool.light_energy = Tuning.NAILONG_MOON_POOL_ENERGY * strength


func _compute_combat_focus() -> Vector3:
	if is_instance_valid(player) and is_instance_valid(boss):
		var p_pos: Vector3 = player.global_position
		var b_pos: Vector3 = boss.global_position
		return Vector3(
			lerpf(p_pos.x, b_pos.x, 0.42),
			Tuning.BLOCK_ROAD_Y,
			lerpf(p_pos.z, b_pos.z, 0.42)
		)
	if is_instance_valid(player):
		return Vector3(player.global_position.x, Tuning.BLOCK_ROAD_Y, player.global_position.z)
	if is_instance_valid(boss):
		return Vector3(boss.global_position.x, Tuning.BLOCK_ROAD_Y, boss.global_position.z)
	return Vector3(0.0, Tuning.BLOCK_ROAD_Y, 0.0)


func _sync_moon_pool_transform() -> void:
	if not is_instance_valid(_moon_pool):
		return
	var light_pos: Vector3 = _pool_focus + Vector3(3.6, Tuning.NAILONG_MOON_POOL_HEIGHT, -2.8)
	_moon_pool.look_at_from_position(light_pos, _pool_focus + Vector3(0.0, 0.6, 0.0), Vector3.UP)


func restore_daylight_immediately() -> void:
	if _lights_restored:
		return
	_lights_restored = true
	if _light_tween != null and _light_tween.is_valid():
		_light_tween.kill()
	_apply_night_strength(0.0)
	if is_instance_valid(_moon_pool):
		_moon_pool.queue_free()
		_moon_pool = null


func _process(delta: float) -> void:
	age += delta
	if _vignette_mat != null:
		_vignette_mat.set_shader_parameter("rage_strength", 1.0 if rage else 0.0)
		_vignette_mat.set_shader_parameter("time_sec", age)
	if is_instance_valid(_moon_pool):
		var target_focus: Vector3 = _compute_combat_focus()
		_pool_focus = _pool_focus.lerp(target_focus, 1.0 - exp(-6.0 * delta))
		_sync_moon_pool_transform()
	overlay.queue_redraw()


func _exit_tree() -> void:
	restore_daylight_immediately()
