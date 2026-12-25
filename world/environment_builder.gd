class_name EnvironmentBuilder
extends RefCounted

# 公共环境与灯光搭建器（由 room.gd 与 house.gd 共用）：
# 负责 WorldEnvironment、斜射阳光、镜头方向补光，以及房间暖色顶灯
# 注意：static func 不能直接按全局名访问 Autoload，必须通过预加载常量与 SceneTree 获取 Tuning

const _PAL = preload("res://config/palette.gd")


static func _get_tuning_val(parent: Node, prop: StringName, fallback: Variant) -> Variant:
	if is_instance_valid(parent) and parent.is_inside_tree():
		var t_node: Node = parent.get_tree().root.get_node_or_null(NodePath("Tuning"))
		if t_node != null:
			var val: Variant = t_node.get(prop)
			if val != null:
				return val
	return fallback


static func build_base_environment(
	parent: Node3D,
	background_color: Color = Color.TRANSPARENT,
	sun_shadow_max_dist: float = 38.0
) -> Dictionary:
	# 1. WorldEnvironment：AgX 色调映射 + SSAO 接触阴影 + 选择性泛光 + 偏紫环境光 + 淡薄深度雾
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = _PAL.AMBIENT.darkened(0.68) if background_color.a <= 0.0 else background_color

	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = _PAL.AMBIENT
	env.ambient_light_energy = float(_get_tuning_val(parent, &"ENV_AMBIENT_ENERGY", 0.48))
	env.ambient_light_sky_contribution = 0.0

	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = float(_get_tuning_val(parent, &"ENV_TONEMAP_EXPOSURE", 1.05))

	env.ssao_enabled = not GameSettings.phone
	env.ssao_radius = float(_get_tuning_val(parent, &"ENV_SSAO_RADIUS", 0.85))
	env.ssao_intensity = float(_get_tuning_val(parent, &"ENV_SSAO_INTENSITY", 1.6))
	env.ssao_power = 1.5
	env.ssao_detail = 0.5

	env.glow_enabled = true
	env.glow_hdr_threshold = float(_get_tuning_val(parent, &"ENV_GLOW_THRESHOLD", 1.08))
	env.glow_hdr_scale = 2.0
	env.glow_intensity = float(_get_tuning_val(parent, &"ENV_GLOW_INTENSITY", 0.65))
	env.glow_strength = float(_get_tuning_val(parent, &"ENV_GLOW_STRENGTH", 0.95))
	env.glow_bloom = float(_get_tuning_val(parent, &"ENV_GLOW_BLOOM", 0.14))
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN

	if bool(_get_tuning_val(parent, &"ENV_FOG_ENABLED", true)):
		env.fog_enabled = true
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_light_color = _PAL.LIGHT_WARM.lerp(_PAL.AMBIENT, 0.55)
		env.fog_light_energy = 0.4
		env.fog_density = float(_get_tuning_val(parent, &"ENV_FOG_DENSITY", 0.14))
		env.fog_depth_begin = float(_get_tuning_val(parent, &"ENV_FOG_BEGIN", 16.0))
		env.fog_depth_end = float(_get_tuning_val(parent, &"ENV_FOG_END", 52.0))
		env.fog_depth_curve = 1.0
		env.fog_sky_affect = 0.0 # 雾不染背景，房间外保持深色

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	parent.add_child(world_env)

	# 2. 窗外阳光（DirectionalLight3D，从北侧斜射进屋，软阴影）
	var sun := DirectionalLight3D.new()
	sun.name = "WindowSunLight"
	sun.light_color = _PAL.SUN
	sun.light_energy = float(_get_tuning_val(parent, &"SUN_LIGHT_ENERGY", 1.35))
	sun.shadow_enabled = true
	sun.shadow_blur = float(_get_tuning_val(parent, &"SUN_SHADOW_BLUR", 2.0))
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if GameSettings.phone else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS # 手机上阴影只画一层，省一半绘制
	sun.directional_shadow_max_distance = sun_shadow_max_dist
	parent.add_child(sun)
	sun.look_at_from_position(Vector3(-3.2, 5.2, -9.2), Vector3(0.4, 0.0, 0.8), Vector3.UP)

	# 3. 镜头方向的弱补光：补亮朝向镜头的人物与家具正面（不投阴影）
	var fill := DirectionalLight3D.new()
	fill.name = "CameraFillLight"
	fill.light_color = _PAL.LIGHT_WARM
	fill.light_energy = float(_get_tuning_val(parent, &"FILL_LIGHT_ENERGY", 0.45))
	fill.shadow_enabled = false
	fill.light_specular = 0.2
	parent.add_child(fill)
	fill.look_at_from_position(Vector3(0.0, 10.0, 12.0), Vector3.ZERO, Vector3.UP)

	return {
		"world_env": world_env,
		"sun": sun,
		"fill": fill,
	}


static func add_room_lamp(
	parent: Node3D,
	lamp_name: String,
	pos: Vector3,
	enable_shadow: bool,
	energy: float = -1.0,
	omni_range: float = -1.0
) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.name = lamp_name
	lamp.position = pos
	lamp.light_color = _PAL.LIGHT_WARM
	var default_energy: float = float(_get_tuning_val(parent, &"CEILING_LIGHT_ENERGY", 2.3))
	var default_range: float = float(_get_tuning_val(parent, &"CEILING_LIGHT_RANGE", 16.5))
	lamp.light_energy = default_energy if energy < 0.0 else energy
	lamp.omni_range = default_range if omni_range < 0.0 else omni_range
	lamp.omni_attenuation = 1.15
	lamp.shadow_enabled = enable_shadow
	if enable_shadow:
		lamp.shadow_blur = float(_get_tuning_val(parent, &"CEILING_SHADOW_BLUR", 2.5))
		lamp.shadow_bias = 0.06
	parent.add_child(lamp)
	return lamp
