class_name MemeRuntime
extends Node

## 24 张 Joker 梗卡战斗与世界效果运行时控制器（挂在 Player 下）
## 集中管理所有定时触发、召唤物/领域节点、状态计时与触发统计，避免 player.gd/police.gd 臃肿

const _PEDRO_SHADER_CODE: String = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform float spin_angle = 0.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(normalize(cross(vec3(0.0, 1.0, 0.0), MAIN_CAM_INV_VIEW_MATRIX[2].xyz)), 0.0),
		vec4(0.0, 1.0, 0.0, 0.0),
		vec4(normalize(MAIN_CAM_INV_VIEW_MATRIX[2].xyz), 0.0),
		MODEL_MATRIX[3]
	);
}
void fragment() {
	vec2 centered = UV - vec2(0.5);
	float dist = length(centered);
	if (dist > 0.49) {
		discard;
	}
	float c = cos(spin_angle);
	float s = sin(spin_angle);
	vec2 rot_uv = vec2(centered.x * c - centered.y * s, centered.x * s + centered.y * c) + vec2(0.5);
	vec4 tex = texture(albedo_tex, clamp(rot_uv, vec2(0.0), vec2(1.0)));
	if (dist > 0.44) {
		ALBEDO = vec3(1.0, 0.88, 0.25);
	} else {
		ALBEDO = tex.rgb;
	}
	ALPHA = 1.0;
}
"""

static var _pedro_shader: Shader = null
static var _tex_cache: Dictionary = {}


static func _get_cached_tex(path: String) -> Texture2D:
	if not _tex_cache.has(path):
		_tex_cache[path] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _tex_cache[path] as Texture2D


# ============================================================================
# 4 号：跳舞小浣熊（抠圆转圈 + 上下弹 + 6m 嘲讽吸引警察）
# ============================================================================
class PedroDecoyNode extends Node3D:
	var _duration: float = 6.0
	var _age: float = 0.0
	var _quad: MeshInstance3D = null
	var _mat: ShaderMaterial = null
	var _ring: MeshInstance3D = null
	var _label: Label3D = null

	func setup_pedro(world_pos: Vector3, duration: float) -> void:
		var gy: float = FX.sample_ground_y(world_pos, world_pos.y)
		global_position = Vector3(world_pos.x, gy, world_pos.z)
		_duration = maxf(duration, 0.5)
		_age = 0.0

		if MemeRuntime._pedro_shader == null:
			MemeRuntime._pedro_shader = Shader.new()
			MemeRuntime._pedro_shader.code = MemeRuntime._PEDRO_SHADER_CODE

		_quad = MeshInstance3D.new()
		_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var qm := QuadMesh.new()
		qm.size = Vector2(1.25, 1.25)
		_quad.mesh = qm
		_quad.position = Vector3(0.0, 0.85, 0.0)
		_mat = ShaderMaterial.new()
		_mat.shader = MemeRuntime._pedro_shader
		var tex: Texture2D = MemeRuntime._get_cached_tex("res://ui/kit/memes/pedro.png")
		if tex != null:
			_mat.set_shader_parameter("albedo_tex", tex)
		_mat.set_shader_parameter("spin_angle", 0.0)
		_quad.material_override = _mat
		add_child(_quad)

		_ring = MeshInstance3D.new()
		_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var plane := PlaneMesh.new()
		plane.size = Vector2(Tuning.MEME_PEDRO_TAUNT_RADIUS * 2.0, Tuning.MEME_PEDRO_TAUNT_RADIUS * 2.0)
		_ring.mesh = plane
		_ring.position = Vector3(0.0, 0.05, 0.0)
		var rmat := StandardMaterial3D.new()
		rmat.albedo_texture = ProcTextures.get_ring_texture()
		rmat.albedo_color = Color(1.0, 0.84, 0.22, 0.65)
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rmat.emission_enabled = true
		rmat.emission = Color(1.0, 0.78, 0.16)
		rmat.emission_energy_multiplier = 2.4
		rmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_ring.material_override = rmat
		add_child(_ring)

		_label = Label3D.new()
		_label.text = "PEDRO!"
		_label.font = FX.get_ui_font()
		_label.font_size = 44
		_label.outline_size = 10
		_label.pixel_size = 0.011
		_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_label.no_depth_test = true
		_label.shaded = false
		_label.modulate = Color(1.0, 0.90, 0.26)
		_label.outline_modulate = Palette.OUTLINE
		_label.position = Vector3(0.0, 1.95, 0.0)
		add_child(_label)

	func _ready() -> void:
		add_to_group(&"meme_pedro_decoys")

	func _process(delta: float) -> void:
		if RunState.run_ended:
			queue_free()
			return
		_age += delta
		if _age >= _duration:
			queue_free()
			return
		if _mat != null:
			_mat.set_shader_parameter("spin_angle", _age * 6.5)
		if _quad != null:
			_quad.position.y = 0.85 + absf(sin(_age * 9.0)) * 0.36
		if _ring != null:
			_ring.rotation.y += delta * 2.4


# ============================================================================
# 10 号：大的要来了（1.5s 地面 6m 红圈 + 大字 -> 超大炸弹落下爆炸不伤玩家）
# ============================================================================
class DadeStrikeNode extends Node3D:
	var _warn_sec: float = 1.5
	var _radius: float = 6.0
	var _age: float = 0.0
	var _detonated: bool = false
	var _disc: MeshInstance3D = null
	var _disc_mat: StandardMaterial3D = null
	var _ring_mat: StandardMaterial3D = null
	var _bomb_node: Node3D = null

	func setup_strike(target_pos: Vector3, warn_sec: float, radius: float) -> void:
		var gy: float = FX.sample_ground_y(target_pos, target_pos.y)
		global_position = Vector3(target_pos.x, gy + 0.04, target_pos.z)
		_warn_sec = maxf(warn_sec, 0.25)
		_radius = maxf(radius, 1.5)
		_age = 0.0
		_detonated = false

		# 外红环
		var ring_inst := MeshInstance3D.new()
		ring_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var plane := PlaneMesh.new()
		plane.size = Vector2(_radius * 2.08, _radius * 2.08)
		ring_inst.mesh = plane
		_ring_mat = StandardMaterial3D.new()
		_ring_mat.albedo_texture = ProcTextures.get_ring_texture()
		_ring_mat.albedo_color = Color(1.0, 0.14, 0.14, 0.96)
		_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ring_mat.emission_enabled = true
		_ring_mat.emission = Color(1.0, 0.12, 0.12)
		_ring_mat.emission_energy_multiplier = 3.8
		_ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		ring_inst.material_override = _ring_mat
		add_child(ring_inst)

		# 扩张红填充盘
		_disc = MeshInstance3D.new()
		_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cyl := CylinderMesh.new()
		cyl.top_radius = _radius
		cyl.bottom_radius = _radius
		cyl.height = 0.03
		cyl.radial_segments = 28
		_disc.mesh = cyl
		_disc.position = Vector3(0.0, 0.02, 0.0)
		_disc_mat = StandardMaterial3D.new()
		_disc_mat.albedo_color = Color(1.0, 0.12, 0.10, 0.28)
		_disc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_disc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_disc_mat.emission_enabled = true
		_disc_mat.emission = Color(1.0, 0.16, 0.12)
		_disc_mat.emission_energy_multiplier = 2.0
		_disc_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_disc.material_override = _disc_mat
		_disc.scale = Vector3(0.12, 1.0, 0.12)
		add_child(_disc)

		# 巨大警告字
		var lbl := Label3D.new()
		lbl.text = "大的要来了!"
		lbl.font = FX.get_ui_font()
		lbl.font_size = 76
		lbl.outline_size = 16
		lbl.pixel_size = 0.016
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.no_depth_test = true
		lbl.shaded = false
		lbl.modulate = Color(1.0, 0.22, 0.16)
		lbl.outline_modulate = Color(1.0, 0.94, 0.28)
		lbl.position = Vector3(0.0, 2.8, 0.0)
		add_child(lbl)

		# 天降超大炸弹本体
		_bomb_node = Node3D.new()
		_bomb_node.position = Vector3(0.0, 20.0, 0.0)
		add_child(_bomb_node)
		var sph_inst := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 0.85
		sph.height = 1.70
		sph_inst.mesh = sph
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(0.12, 0.11, 0.14)
		bmat.metallic = 0.65
		bmat.roughness = 0.30
		ProcTextures.apply_outline(bmat, true)
		sph_inst.material_override = bmat
		_bomb_node.add_child(sph_inst)

		var led := MeshInstance3D.new()
		var ls := SphereMesh.new()
		ls.radius = 0.28
		ls.height = 0.56
		led.mesh = ls
		led.position = Vector3(0.0, 0.92, 0.0)
		var lmat := StandardMaterial3D.new()
		lmat.albedo_color = Color(1.0, 0.18, 0.12)
		lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lmat.emission_enabled = true
		lmat.emission = Color(1.0, 0.18, 0.12)
		lmat.emission_energy_multiplier = 4.5
		led.material_override = lmat
		_bomb_node.add_child(led)

	func _process(delta: float) -> void:
		if _detonated or RunState.run_ended:
			queue_free()
			return
		_age += delta
		var p: float = clampf(_age / _warn_sec, 0.0, 1.0)
		var pulse: float = 0.5 + 0.5 * sin(_age * (16.0 + p * 26.0))
		if _disc != null:
			var sc: float = lerpf(0.12, 1.0, p)
			_disc.scale = Vector3(sc, 1.0, sc)
		if _disc_mat != null:
			_disc_mat.albedo_color = Color(1.0, 0.14, 0.10, lerpf(0.20, 0.48, p) + pulse * 0.10)
			_disc_mat.emission_energy_multiplier = lerpf(1.6, 3.8, p) + pulse * 1.2
		if _ring_mat != null:
			_ring_mat.emission_energy_multiplier = 2.8 + pulse * 2.6
		if _bomb_node != null:
			# 后半段加速坠落
			var drop_p: float = p * p * p
			_bomb_node.position.y = lerpf(20.0, 0.85, drop_p)
			_bomb_node.rotation.x += delta * 5.5
		if _age >= _warn_sec:
			_detonated = true
			var tree: SceneTree = get_tree()
			if tree != null:
				ExplosionSystem.detonate(tree, global_position, _radius, true, null, true, false, Tuning.MEME_DADE_DAMAGE_MULT)
				FX.spawn_popup(global_position + Vector3(0.0, 2.8, 0.0), "大的来了!!", true, Color(1.0, 0.88, 0.22))
			queue_free()


# ============================================================================
# 11 号：阿米嘎蒂朵喵喵（低模猫跟班 + DJ 时间加速蹦跳）
# ============================================================================
class AmigaCatNode extends Node3D:
	var _owner_player: Node3D = null
	var _sprite: Sprite3D = null
	var _dj_label: Label3D = null
	var _phase: float = 0.0
	var _dj_active: bool = false

	func setup_cat(p_player: Node3D) -> void:
		_owner_player = p_player
		global_position = p_player.global_position + Vector3(-1.2, 0.0, 0.9)

		_sprite = Sprite3D.new()
		_sprite.texture = MemeRuntime._get_cached_tex("res://ui/kit/memes/amiga_cat.png")
		if _sprite.texture != null:
			var h_px: float = maxf(1.0, float(_sprite.texture.get_height()))
			_sprite.pixel_size = 1.05 / h_px
		else:
			_sprite.pixel_size = 0.005
		_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_sprite.shaded = false
		_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_sprite.position = Vector3(0.0, 0.56, 0.0)
		add_child(_sprite)

		_dj_label = Label3D.new()
		_dj_label.text = "🎵 DJ TIME!"
		_dj_label.font = FX.get_ui_font()
		_dj_label.font_size = 38
		_dj_label.outline_size = 8
		_dj_label.pixel_size = 0.010
		_dj_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_dj_label.no_depth_test = true
		_dj_label.shaded = false
		_dj_label.modulate = Color(0.35, 1.0, 0.95)
		_dj_label.outline_modulate = Palette.OUTLINE
		_dj_label.position = Vector3(0.0, 1.55, 0.0)
		_dj_label.visible = false
		add_child(_dj_label)

	func set_dj_active(active: bool) -> void:
		_dj_active = active
		if _dj_label != null:
			_dj_label.visible = active

	func _process(delta: float) -> void:
		if not is_instance_valid(_owner_player) or RunState.run_ended:
			queue_free()
			return
		var target_pos: Vector3 = _owner_player.global_position + Vector3(-1.25, 0.0, 0.95)
		var gy: float = FX.sample_ground_y(target_pos, _owner_player.global_position.y)
		target_pos.y = gy
		global_position = global_position.lerp(target_pos, clampf(delta * 5.8, 0.0, 1.0))

		var hop_freq: float = 15.0 if _dj_active else 6.8
		var hop_amp: float = 0.52 if _dj_active else 0.24
		_phase += delta * hop_freq
		if _sprite != null:
			_sprite.position.y = 0.56 + absf(sin(_phase)) * hop_amp
			if _dj_active:
				var hue: float = fmod(_phase * 0.08, 1.0)
				_sprite.modulate = Color.from_hsv(hue, 0.38, 1.15)
			else:
				_sprite.modulate = Color.WHITE


# ============================================================================
# 16 号：依托答辩（炸弹爆炸留 5s 答辩减速区，警察踩上减速 50%）
# ============================================================================
class YituoPoopPatch extends Node3D:
	var _duration: float = 5.0
	var _radius: float = 2.4
	var _age: float = 0.0
	var _tick_cd: float = 0.0

	func setup_poop(world_pos: Vector3, duration: float, radius: float) -> void:
		var gy: float = FX.sample_ground_y(world_pos, world_pos.y)
		global_position = Vector3(world_pos.x, gy + 0.03, world_pos.z)
		_duration = maxf(duration, 0.5)
		_radius = maxf(radius, 0.8)

		# 棕色地面减速圈
		var disc := MeshInstance3D.new()
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cyl := CylinderMesh.new()
		cyl.top_radius = _radius
		cyl.bottom_radius = _radius
		cyl.height = 0.025
		cyl.radial_segments = 18
		disc.mesh = cyl
		var dmat := StandardMaterial3D.new()
		dmat.albedo_color = Color(0.42, 0.25, 0.10, 0.62)
		dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		disc.material_override = dmat
		add_child(disc)

		# 中央三层小坨答辩模型
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = Color(0.46, 0.27, 0.11)
		pmat.roughness = 0.72
		ProcTextures.apply_outline(pmat, true)
		var tiers: Array = [[0.42, 0.16, 0.12], [0.29, 0.14, 0.26], [0.16, 0.13, 0.39]]
		for t_v: Variant in tiers:
			var t: Array = t_v as Array
			var m := MeshInstance3D.new()
			var c := CylinderMesh.new()
			c.bottom_radius = float(t[0])
			c.top_radius = float(t[0]) * 0.68
			c.height = float(t[1])
			c.radial_segments = 10
			m.mesh = c
			m.position = Vector3(0.0, float(t[2]), 0.0)
			m.material_override = pmat
			add_child(m)

		var lbl := Label3D.new()
		lbl.text = "💩"
		lbl.font = FX.get_ui_font()
		lbl.font_size = 44
		lbl.pixel_size = 0.011
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.no_depth_test = true
		lbl.shaded = false
		lbl.position = Vector3(0.0, 0.95, 0.0)
		add_child(lbl)

	func _process(delta: float) -> void:
		if RunState.run_ended:
			queue_free()
			return
		_age += delta
		if _age >= _duration:
			queue_free()
			return
		_tick_cd -= delta
		if _tick_cd <= 0.0:
			_tick_cd = 0.15
			var r2: float = _radius * _radius
			for p_v: Variant in get_tree().get_nodes_in_group(&"police"):
				if not is_instance_valid(p_v) or not (p_v is Node3D):
					continue
				var cop: Node3D = p_v as Node3D
				var dx: float = cop.global_position.x - global_position.x
				var dz: float = cop.global_position.z - global_position.z
				if dx * dx + dz * dz <= r2 and cop.has_method("apply_meme_slow"):
					cop.call("apply_meme_slow", Tuning.MEME_YITUO_SLOW_MULT, 0.35)


# ============================================================================
# 18 号：灭火器减速白雾区（8m 半径 5s）
# ============================================================================
class MistZoneNode extends Node3D:
	var _duration: float = 5.0
	var _radius: float = 8.0
	var _age: float = 0.0
	var _tick_cd: float = 0.0
	var _mat: StandardMaterial3D = null

	func setup_mist(world_pos: Vector3, duration: float, radius: float) -> void:
		var gy: float = FX.sample_ground_y(world_pos, world_pos.y)
		global_position = Vector3(world_pos.x, gy + 0.05, world_pos.z)
		_duration = maxf(duration, 0.5)
		_radius = maxf(radius, 1.5)

		var disc := MeshInstance3D.new()
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cyl := CylinderMesh.new()
		cyl.top_radius = _radius
		cyl.bottom_radius = _radius
		cyl.height = 0.06
		cyl.radial_segments = 24
		disc.mesh = cyl
		_mat = StandardMaterial3D.new()
		_mat.albedo_color = Color(0.92, 0.96, 1.0, 0.42)
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		disc.material_override = _mat
		add_child(disc)

	func _process(delta: float) -> void:
		if RunState.run_ended:
			queue_free()
			return
		_age += delta
		if _age >= _duration:
			queue_free()
			return
		if _mat != null:
			var fade: float = clampf((_duration - _age) / 0.8, 0.0, 1.0)
			_mat.albedo_color.a = 0.42 * fade
		_tick_cd -= delta
		if _tick_cd <= 0.0:
			_tick_cd = 0.16
			var r2: float = _radius * _radius
			for p_v: Variant in get_tree().get_nodes_in_group(&"police"):
				if not is_instance_valid(p_v) or not (p_v is Node3D):
					continue
				var cop: Node3D = p_v as Node3D
				var dx: float = cop.global_position.x - global_position.x
				var dz: float = cop.global_position.z - global_position.z
				if dx * dx + dz * dz <= r2 and cop.has_method("apply_meme_slow"):
					cop.call("apply_meme_slow", Tuning.MEME_FAMILY_MIST_SLOW_MULT, 0.35)


# ============================================================================
# 19 号：火箭浣熊 增援前 3 秒红圈预警
# ============================================================================
class ReinforceWarningCircle extends Node3D:
	var _duration: float = 3.0
	var _age: float = 0.0
	var _ring_mat: StandardMaterial3D = null

	func setup_warn(world_pos: Vector3, lead_time: float) -> void:
		var gy: float = FX.sample_ground_y(world_pos, world_pos.y)
		global_position = Vector3(world_pos.x, gy + 0.06, world_pos.z)
		_duration = maxf(lead_time, 0.4)

		var ring := MeshInstance3D.new()
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var plane := PlaneMesh.new()
		plane.size = Vector2(4.6, 4.6)
		ring.mesh = plane
		_ring_mat = StandardMaterial3D.new()
		_ring_mat.albedo_texture = ProcTextures.get_ring_texture()
		_ring_mat.albedo_color = Color(1.0, 0.14, 0.14, 0.92)
		_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ring_mat.emission_enabled = true
		_ring_mat.emission = Color(1.0, 0.12, 0.12)
		_ring_mat.emission_energy_multiplier = 3.4
		_ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		ring.material_override = _ring_mat
		add_child(ring)

		var lbl := Label3D.new()
		lbl.text = "⚠ 警察增援!"
		lbl.font = FX.get_ui_font()
		lbl.font_size = 44
		lbl.outline_size = 10
		lbl.pixel_size = 0.012
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.no_depth_test = true
		lbl.shaded = false
		lbl.modulate = Color(1.0, 0.25, 0.22)
		lbl.outline_modulate = Palette.OUTLINE
		lbl.position = Vector3(0.0, 1.85, 0.0)
		add_child(lbl)

	func _process(delta: float) -> void:
		if RunState.run_ended:
			queue_free()
			return
		_age += delta
		if _age >= _duration:
			queue_free()
			return
		if _ring_mat != null:
			var blink: float = 0.45 + 0.55 * absf(sin(_age * 11.0))
			_ring_mat.albedo_color.a = 0.92 * blink
			_ring_mat.emission_energy_multiplier = 2.0 + 3.0 * blink


# ============================================================================
# 22 号：蚁人去哪了（车顶「?」3 秒后从内部撑爆）
# ============================================================================
class AntmanTargetEffect extends Node3D:
	var _target: Node3D = null
	var _is_boss_tank: bool = false
	var _delay: float = 3.0
	var _age: float = 0.0
	var _done: bool = false
	var _label: Label3D = null

	func setup_antman(target_vehicle: Node3D, is_tank: bool, delay_sec: float) -> void:
		_target = target_vehicle
		_is_boss_tank = is_tank
		_delay = maxf(delay_sec, 0.3)
		_age = 0.0
		_done = false
		global_position = target_vehicle.global_position

		_label = Label3D.new()
		_label.text = "?"
		_label.font = FX.get_ui_font()
		_label.font_size = 92
		_label.outline_size = 16
		_label.pixel_size = 0.015
		_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_label.no_depth_test = true
		_label.shaded = false
		_label.modulate = Color(1.0, 0.92, 0.24)
		_label.outline_modulate = Palette.OUTLINE
		_label.position = Vector3(0.0, 2.75 if is_tank else 2.25, 0.0)
		add_child(_label)

	func _process(delta: float) -> void:
		if _done or RunState.run_ended:
			queue_free()
			return
		if not is_instance_valid(_target):
			queue_free()
			return
		if _is_boss_tank and _target.has_method("is_destroyed") and bool(_target.call("is_destroyed")):
			queue_free()
			return
		if not _is_boss_tank and _target.has_method("is_broken") and bool(_target.call("is_broken")):
			queue_free()
			return

		global_position = _target.global_position
		_age += delta
		var p: float = clampf(_age / _delay, 0.0, 1.0)
		if _label != null:
			var sc: float = lerpf(1.0, 1.55, p) + sin(_age * 16.0) * 0.12
			_label.scale = Vector3.ONE * sc
			_label.modulate = Color(1.0, 0.92, 0.24).lerp(Color(1.0, 0.22, 0.16), p)

		if _age >= _delay:
			_done = true
			var burst_pos: Vector3 = _target.global_position
			FX.spawn_explosion_vfx(burst_pos + Vector3(0.0, 0.8, 0.0), 3.6, false)
			FX.spawn_landing_ring(burst_pos, 4.2)
			SFX.play("car_explode", 1.0)
			if _is_boss_tank:
				var max_h: int = int(_target.get(&"max_hp"))
				var dmg: int = maxi(1, int(roundf(float(max_h) * Tuning.MEME_ANTMAN_BOSS_HP_RATIO)))
				if _target.has_method("take_heavy_damage"):
					_target.call("take_heavy_damage", dmg, "蚁人撑爆", burst_pos)
				FX.spawn_popup(burst_pos + Vector3(0.0, 3.0, 0.0), "蚁人撑爆! -25% HP", true, Color(1.0, 0.35, 0.25))
			else:
				if _target.has_method("detonate_custom_car_blast"):
					_target.call("detonate_custom_car_blast", Vector3.UP, Tuning.CAR_EXPLODE_RADIUS, 1.0, false)
				elif _target.has_method("trigger_chain_explosion"):
					_target.call("trigger_chain_explosion", 0.05, Vector3.UP)
				FX.spawn_popup(burst_pos + Vector3(0.0, 2.5, 0.0), "蚁人撑爆!!", true, Color(1.0, 0.88, 0.22))
			queue_free()


# ============================================================================
# 23 号：67 餐厅领域（5m 圆形贴花 5 秒，圈内警察不能移动、不能开枪，头顶盒饭）
# ============================================================================
class Restaurant67Zone extends Node3D:
	var _duration: float = 5.0
	var _radius: float = 5.0
	var _age: float = 0.0
	var _tick_cd: float = 0.0
	var _disc_mat: StandardMaterial3D = null
	var _ring_mat: StandardMaterial3D = null

	func setup_zone(world_pos: Vector3, duration: float, radius: float) -> void:
		var gy: float = FX.sample_ground_y(world_pos, world_pos.y)
		global_position = Vector3(world_pos.x, gy + 0.04, world_pos.z)
		_duration = maxf(duration, 0.5)
		_radius = maxf(radius, 1.0)

		# 亮绿金暖色领域圆盘（与红色爆炸/红圈清晰区分）
		var disc := MeshInstance3D.new()
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cyl := CylinderMesh.new()
		cyl.top_radius = _radius
		cyl.bottom_radius = _radius
		cyl.height = 0.04
		cyl.radial_segments = 28
		disc.mesh = cyl
		_disc_mat = StandardMaterial3D.new()
		_disc_mat.albedo_color = Color(0.22, 0.88, 0.42, 0.34)
		_disc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_disc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_disc_mat.emission_enabled = true
		_disc_mat.emission = Color(0.20, 0.92, 0.45)
		_disc_mat.emission_energy_multiplier = 1.9
		_disc_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		disc.material_override = _disc_mat
		add_child(disc)

		# 外缘金绿大环
		var ring := MeshInstance3D.new()
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var plane := PlaneMesh.new()
		plane.size = Vector2(_radius * 2.08, _radius * 2.08)
		ring.mesh = plane
		ring.position = Vector3(0.0, 0.05, 0.0)
		_ring_mat = StandardMaterial3D.new()
		_ring_mat.albedo_texture = ProcTextures.get_ring_texture()
		_ring_mat.albedo_color = Color(1.0, 0.88, 0.22, 0.96)
		_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ring_mat.emission_enabled = true
		_ring_mat.emission = Color(1.0, 0.88, 0.20)
		_ring_mat.emission_energy_multiplier = 3.2
		_ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		ring.material_override = _ring_mat
		add_child(ring)

		var lbl := Label3D.new()
		lbl.text = "67 餐厅 · 吃盒饭!"
		lbl.font = FX.get_ui_font()
		lbl.font_size = 62
		lbl.outline_size = 14
		lbl.pixel_size = 0.014
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.no_depth_test = true
		lbl.shaded = false
		lbl.modulate = Color(1.0, 0.96, 0.45)
		lbl.outline_modulate = Color(0.08, 0.36, 0.14)
		lbl.position = Vector3(0.0, 2.55, 0.0)
		add_child(lbl)

	func _process(delta: float) -> void:
		if RunState.run_ended:
			queue_free()
			return
		_age += delta
		if _age >= _duration:
			queue_free()
			return
		var fade: float = clampf((_duration - _age) / 0.5, 0.0, 1.0)
		if _disc_mat != null:
			_disc_mat.albedo_color.a = 0.30 * fade
		if _ring_mat != null:
			_ring_mat.albedo_color.a = 0.92 * fade
		_tick_cd -= delta
		if _tick_cd <= 0.0:
			_tick_cd = 0.12
			var r2: float = _radius * _radius
			for p_v: Variant in get_tree().get_nodes_in_group(&"police"):
				if not is_instance_valid(p_v) or not (p_v is Node3D):
					continue
				var cop: Node3D = p_v as Node3D
				var dx: float = cop.global_position.x - global_position.x
				var dz: float = cop.global_position.z - global_position.z
				if dx * dx + dz * dz <= r2 and cop.has_method("apply_bento_lock"):
					cop.call("apply_bento_lock", 0.35)


# ============================================================================
# 24 号：贾维斯 能量射线视觉
# ============================================================================
class JarvisBeamNode extends Node3D:
	var _age: float = 0.0
	var _dur: float = 0.22
	var _mat: StandardMaterial3D = null

	func setup_beam(from_pos: Vector3, to_pos: Vector3, missed: bool) -> void:
		var diff: Vector3 = to_pos - from_pos
		var length: float = maxf(diff.length(), 0.2)
		global_position = (from_pos + to_pos) * 0.5
		var box_inst := MeshInstance3D.new()
		box_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var box := BoxMesh.new()
		box.size = Vector3(0.11, 0.11, length)
		box_inst.mesh = box
		_mat = StandardMaterial3D.new()
		var col: Color = Color(1.0, 0.55, 0.25) if missed else Color(0.32, 0.94, 1.0)
		_mat.albedo_color = col
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.emission_enabled = true
		_mat.emission = col
		_mat.emission_energy_multiplier = 4.6
		box_inst.material_override = _mat
		add_child(box_inst)
		var dir: Vector3 = diff.normalized()
		var up_v: Vector3 = Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.96 else Vector3.FORWARD
		look_at(global_position + dir, up_v)

	func _process(delta: float) -> void:
		_age += delta
		if _age >= _dur:
			queue_free()
			return
		if _mat != null:
			_mat.albedo_color.a = clampf(1.0 - _age / _dur, 0.0, 1.0)


# ============================================================================
# MemeRuntime 主体
# ============================================================================


# Claude 验收补丁：梗卡飘字和伤害飘字会叠在同一点（如“暴击”+“wow”糊成一团），
# 这里统一加随机横向偏移+上移，并对同一句话做 0.45 秒节流，防止刷屏。
var _popup_last_ms: Dictionary = {}
func _meme_popup(world_pos: Vector3, text: String, is_big: bool = false, color: Color = Color.TRANSPARENT) -> void:
	var now: int = Time.get_ticks_msec()
	var key: String = text.substr(0, 6)
	if _popup_last_ms.has(key) and now - int(_popup_last_ms[key]) < 450:
		return
	_popup_last_ms[key] = now
	var jitter := Vector3(randf_range(-0.7, 0.7), randf_range(0.35, 0.75), randf_range(-0.25, 0.25))
	FX.spawn_popup(world_pos + jitter, text, is_big, color)

var _player: Node3D = null

# 1 & 20 号：停手计时与 emo 层数
var _idle_attack_timer: float = 0.0
var _gaoya_ready: bool = false
var _emo_accum_timer: float = 0.0
var emo_stacks: int = 0
var _emo_bubble_label: Label3D = null

# 5 号：Tung 近战命中计数
var _tung_hit_count: int = 0

# 7 号：This is fine 火中状态
var _in_fire_now: bool = false
var _fine_popup_cd: float = 0.0

# 8 号：百人打猩猩巡检
var _gorilla_check_timer: float = 0.0

# 4, 10, 11, 22, 23, 24 号周期计时器
var _pedro_timer: float = 0.0
var _dade_timer: float = 0.0
var _amiga_dj_timer: float = 0.0
var _amiga_dj_left: float = 0.0
var _amiga_cat_node: AmigaCatNode = null
var _antman_timer: float = 0.0
var _rest67_timer: float = 0.0
var _jarvis_timer: float = 0.0

# 12 号：木鱼弹字节流
var _muyu_popup_cd: float = 0.0

# 13 号：蚌埠住了冷却与蚌壳视觉
var bangbu_cooldown_left: float = 0.0
var _clam_shell_root: Node3D = null
var _clam_shell_timer: float = 0.0

# 21 号：我不跟你们玩了冷却与加速时长
var wont_play_cooldown_left: float = 0.0
var _wont_play_speed_timer: float = 0.0


func setup(p_player: Node3D) -> void:
	_player = p_player


func _ready() -> void:
	if _player == null and get_parent() is Node3D:
		_player = get_parent() as Node3D
	_build_player_overlays()
	if not Investigation.wanted_level_up.is_connected(_on_wanted_level_up):
		Investigation.wanted_level_up.connect(_on_wanted_level_up)
	if RunState.build != null and not RunState.build.item_acquired.is_connected(_on_item_acquired):
		RunState.build.item_acquired.connect(_on_item_acquired)


func _exit_tree() -> void:
	if Investigation.wanted_level_up.is_connected(_on_wanted_level_up):
		Investigation.wanted_level_up.disconnect(_on_wanted_level_up)
	if RunState.build != null and RunState.build.item_acquired.is_connected(_on_item_acquired):
		RunState.build.item_acquired.disconnect(_on_item_acquired)


func _has_meme(meme_id: String) -> bool:
	return RunState.build != null and RunState.build.has_item(meme_id)


func _build_player_overlays() -> void:
	if not is_instance_valid(_player):
		return
	# 20 号 emo 气泡（挂在玩家头顶）
	_emo_bubble_label = Label3D.new()
	_emo_bubble_label.name = "MemeEmoBubble"
	_emo_bubble_label.text = ""
	_emo_bubble_label.font = FX.get_ui_font()
	_emo_bubble_label.font_size = 44
	_emo_bubble_label.outline_size = 10
	_emo_bubble_label.pixel_size = 0.011
	_emo_bubble_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_emo_bubble_label.no_depth_test = true
	_emo_bubble_label.shaded = false
	_emo_bubble_label.modulate = Color(0.84, 0.54, 1.0)
	_emo_bubble_label.outline_modulate = Palette.OUTLINE
	_emo_bubble_label.position = Vector3(0.0, 2.45, 0.0)
	_emo_bubble_label.visible = false
	_player.add_child(_emo_bubble_label)

	# 13 号 蚌壳保护视觉
	_clam_shell_root = Node3D.new()
	_clam_shell_root.name = "MemeClamShell"
	_clam_shell_root.visible = false
	_player.add_child(_clam_shell_root)

	var shell_mat := StandardMaterial3D.new()
	shell_mat.albedo_color = Color(0.95, 0.88, 0.78, 0.88)
	shell_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shell_mat.roughness = 0.35
	ProcTextures.apply_outline(shell_mat, true)

	for side_s: float in [-1.0, 1.0]:
		var half_s := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 0.88
		sph.height = 1.65
		half_s.mesh = sph
		half_s.scale = Vector3(0.55, 1.0, 0.95)
		half_s.position = Vector3(side_s * 0.28, 0.90, 0.0)
		half_s.material_override = shell_mat
		_clam_shell_root.add_child(half_s)

	var clam_lbl := Label3D.new()
	clam_lbl.text = "🦪 蚌埠住了!"
	clam_lbl.font = FX.get_ui_font()
	clam_lbl.font_size = 44
	clam_lbl.outline_size = 10
	clam_lbl.pixel_size = 0.011
	clam_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	clam_lbl.no_depth_test = true
	clam_lbl.shaded = false
	clam_lbl.modulate = Color(1.0, 0.96, 0.72)
	clam_lbl.outline_modulate = Palette.OUTLINE
	clam_lbl.position = Vector3(0.0, 2.25, 0.0)
	_clam_shell_root.add_child(clam_lbl)


func _on_item_acquired(item_id: String, _item_def: Dictionary) -> void:
	if item_id == "meme_pedro":
		_pedro_timer = minf(_pedro_timer, 1.2)
	elif item_id == "meme_dade":
		_dade_timer = minf(_dade_timer, 3.0)
	elif item_id == "meme_amiga_cat":
		_ensure_amiga_cat()
		_amiga_dj_timer = minf(_amiga_dj_timer, 2.5)
	elif item_id == "meme_mj_antman":
		_antman_timer = minf(_antman_timer, 2.5)
	elif item_id == "meme_mj_restaurant67":
		_rest67_timer = minf(_rest67_timer, 2.0)
	elif item_id == "meme_mj_jarvis":
		_jarvis_timer = minf(_jarvis_timer, 1.5)


func _ensure_amiga_cat() -> void:
	if not _has_meme("meme_amiga_cat") or not is_instance_valid(_player):
		return
	if is_instance_valid(_amiga_cat_node):
		return
	var vfx_layer: Node3D = FX.get_vfx_layer()
	if not is_instance_valid(vfx_layer):
		return
	_amiga_cat_node = AmigaCatNode.new()
	_amiga_cat_node.name = "MemeAmigaCat"
	vfx_layer.add_child(_amiga_cat_node)
	_amiga_cat_node.setup_cat(_player)


func _process(delta: float) -> void:
	if RunState.run_ended or not is_instance_valid(_player):
		return

	if _muyu_popup_cd > 0.0:
		_muyu_popup_cd = maxf(0.0, _muyu_popup_cd - delta)
	if _fine_popup_cd > 0.0:
		_fine_popup_cd = maxf(0.0, _fine_popup_cd - delta)
	if bangbu_cooldown_left > 0.0:
		bangbu_cooldown_left = maxf(0.0, bangbu_cooldown_left - delta)
	if wont_play_cooldown_left > 0.0:
		wont_play_cooldown_left = maxf(0.0, wont_play_cooldown_left - delta)
	if _wont_play_speed_timer > 0.0:
		_wont_play_speed_timer = maxf(0.0, _wont_play_speed_timer - delta)

	if _clam_shell_timer > 0.0:
		_clam_shell_timer = maxf(0.0, _clam_shell_timer - delta)
		if _clam_shell_root != null:
			_clam_shell_root.visible = true
			_clam_shell_root.rotation.y += delta * 2.0
		if _clam_shell_timer <= 0.0 and _clam_shell_root != null:
			_clam_shell_root.visible = false

	# 1 号 & 20 号：停手计时器（走动不打断）
	_idle_attack_timer += delta
	if _has_meme("meme_gaoya_penguin") and not _gaoya_ready and _idle_attack_timer >= Tuning.MEME_GAOYA_WAIT_SEC:
		_gaoya_ready = true
	if _has_meme("meme_mj_sad_thanos"):
		if emo_stacks < Tuning.MEME_EMO_MAX_STACKS:
			_emo_accum_timer += delta
			while _emo_accum_timer >= Tuning.MEME_EMO_STEP_SEC and emo_stacks < Tuning.MEME_EMO_MAX_STACKS:
				_emo_accum_timer -= Tuning.MEME_EMO_STEP_SEC
				emo_stacks += 1
				var q: String = MemeDefs.SAD_THANOS_QUOTES[randi() % MemeDefs.SAD_THANOS_QUOTES.size()]
				_meme_popup(_player.global_position + Vector3(0.0, 2.35, 0.0), "朋友圈:%s" % q, false, Color(0.84, 0.54, 1.0))
				RunState.build.notify_meme_triggered("mj_sad_thanos", _player.global_position)
		_refresh_emo_bubble()
	elif _emo_bubble_label != null and _emo_bubble_label.visible:
		_emo_bubble_label.visible = false

	# 7 号：This is fine 火中检测
	_update_this_is_fine(delta)

	# 8 号：百人打猩猩（12m 内警察 >= 10）
	_gorilla_check_timer -= delta
	if _gorilla_check_timer <= 0.0:
		_gorilla_check_timer = 0.25
		_update_gorilla_buff()

	# 4 号：跳舞小浣熊（每 20s）
	if _has_meme("meme_pedro"):
		_pedro_timer -= delta
		if _pedro_timer <= 0.0:
			_pedro_timer = Tuning.MEME_PEDRO_INTERVAL
			spawn_pedro_now()

	# 10 号：大的要来了（每 45s）
	if _has_meme("meme_dade"):
		_dade_timer -= delta
		if _dade_timer <= 0.0:
			_dade_timer = Tuning.MEME_DADE_INTERVAL
			trigger_dade_strike_now()

	# 11 号：阿米嘎蒂朵喵喵（常驻跟班 + 每 30s DJ 时间 8s）
	if _has_meme("meme_amiga_cat"):
		_ensure_amiga_cat()
		if _amiga_dj_left > 0.0:
			_amiga_dj_left = maxf(0.0, _amiga_dj_left - delta)
			if _amiga_dj_left <= 0.0 and is_instance_valid(_amiga_cat_node):
				_amiga_cat_node.set_dj_active(false)
		else:
			_amiga_dj_timer -= delta
			if _amiga_dj_timer <= 0.0:
				_amiga_dj_timer = Tuning.MEME_AMIGA_DJ_INTERVAL
				trigger_amiga_dj_now()

	# 22 号：蚁人去哪了（每 15s）
	if _has_meme("meme_mj_antman"):
		_antman_timer -= delta
		if _antman_timer <= 0.0:
			if trigger_antman_now():
				_antman_timer = Tuning.MEME_ANTMAN_INTERVAL
			else:
				_antman_timer = 3.0

	# 23 号：67 餐厅（每 25s）
	if _has_meme("meme_mj_restaurant67"):
		_rest67_timer -= delta
		if _rest67_timer <= 0.0:
			_rest67_timer = Tuning.MEME_REST67_INTERVAL
			trigger_restaurant67_now()

	# 24 号：贾维斯（每 8s）
	if _has_meme("meme_mj_jarvis"):
		_jarvis_timer -= delta
		if _jarvis_timer <= 0.0:
			if trigger_jarvis_shot_now():
				_jarvis_timer = Tuning.MEME_JARVIS_INTERVAL
			else:
				_jarvis_timer = 1.5


func _refresh_emo_bubble() -> void:
	if _emo_bubble_label == null:
		return
	if emo_stacks > 0 and _has_meme("meme_mj_sad_thanos"):
		_emo_bubble_label.visible = true
		_emo_bubble_label.text = "emo ×%d" % emo_stacks
		_emo_bubble_label.modulate = Color(0.95, 0.35, 1.0) if emo_stacks >= Tuning.MEME_EMO_MAX_STACKS else Color(0.84, 0.56, 1.0)
	else:
		_emo_bubble_label.visible = false


# === 属性与加成查询 ===

func get_move_speed_mult() -> float:
	var m: float = 1.0
	if _in_fire_now and _has_meme("meme_this_is_fine"):
		m *= (1.0 + Tuning.MEME_FINE_SPEED_BONUS)
	if _wont_play_speed_timer > 0.0:
		m *= Tuning.MEME_WONT_PLAY_SPEED_MULT
	return m * ArcanaRuntime.move_speed_mult()


func get_attack_speed_mult() -> float:
	var m: float = 1.0
	if _amiga_dj_left > 0.0 and _has_meme("meme_amiga_cat"):
		m *= (1.0 + Tuning.MEME_AMIGA_ASPD_BONUS)
	return m * ArcanaRuntime.attack_speed_mult()


func get_crit_chance_bonus() -> float:
	var base: float = Tuning.MEME_BASE_CRIT_CHANCE
	if _has_meme("meme_doge"):
		base += Tuning.MEME_DOGE_CRIT_ADD
	if RunState.build != null and RunState.build.has_method("get_crit_chance_bonus"):
		base += RunState.build.get_crit_chance_bonus()
	return base + ArcanaRuntime.crit_bonus()


func get_melee_damage_mult() -> float:
	return Tuning.MEME_TUNG_MELEE_MULT if _has_meme("meme_tung_sahur") else 1.0


func is_gaoya_ready() -> bool:
	return _has_meme("meme_gaoya_penguin") and (_gaoya_ready or _idle_attack_timer >= Tuning.MEME_GAOYA_WAIT_SEC)


func is_amiga_dj_active() -> bool:
	return _amiga_dj_left > 0.0


func is_standing_in_fire() -> bool:
	return _in_fire_now


# === 攻击与命中钩子 ===

func consume_attack_buffs() -> Dictionary:
	var gaoya_trig: bool = is_gaoya_ready()
	var consumed_emo: int = emo_stacks if _has_meme("meme_mj_sad_thanos") else 0
	var emo_mult: float = 1.0 + float(consumed_emo) * Tuning.MEME_EMO_DMG_PER_STACK
	var emo_wave: bool = (consumed_emo >= Tuning.MEME_EMO_MAX_STACKS)

	_idle_attack_timer = 0.0
	_gaoya_ready = false
	_emo_accum_timer = 0.0
	emo_stacks = 0
	_refresh_emo_bubble()

	if gaoya_trig and is_instance_valid(_player):
		_meme_popup(_player.global_position + Vector3(0.0, 2.25, 0.0), "高雅", true, Color(1.0, 0.92, 0.25))
		RunState.build.notify_meme_triggered("gaoya_penguin", _player.global_position)

	if consumed_emo > 0 and is_instance_valid(_player):
		_meme_popup(_player.global_position + Vector3(0.0, 2.05, 0.0), "emo爆发 ×%d (+%d%%)" % [consumed_emo, int(roundf(float(consumed_emo) * Tuning.MEME_EMO_DMG_PER_STACK * 100.0))], emo_wave, Color(0.88, 0.45, 1.0))
		RunState.build.notify_meme_triggered("mj_sad_thanos", _player.global_position)
		if emo_wave:
			_trigger_emo_shockwave()

	return {
		"gaoya_crit": gaoya_trig,
		"gaoya_mult": Tuning.MEME_GAOYA_CRIT_MULT if gaoya_trig else 1.0,
		"emo_stacks": consumed_emo,
		"emo_mult": emo_mult,
		"emo_shockwave": emo_wave,
	}


func _trigger_emo_shockwave() -> void:
	if not is_instance_valid(_player):
		return
	var origin: Vector3 = _player.global_position
	var r: float = Tuning.MEME_EMO_WAVE_RADIUS
	FX.spawn_landing_ring(origin, r)
	FX.spawn_sparks(origin + Vector3(0.0, 0.9, 0.0), Vector3.UP, 26, Color(0.85, 0.35, 1.0))
	FX.add_trauma(0.55)
	SFX.play("bomb_explode", -3.0, 1.3)
	var base_dmg: int = RunState.build.compute_attack_damage(Tuning.MEME_EMO_WAVE_DAMAGE) if RunState.build != null else Tuning.MEME_EMO_WAVE_DAMAGE
	var r2: float = r * r
	for p_v: Variant in get_tree().get_nodes_in_group(&"police").duplicate():
		if not is_instance_valid(p_v) or not (p_v is Node3D):
			continue
		var cop: Node3D = p_v as Node3D
		if cop.has_method("is_dead") and bool(cop.call("is_dead")):
			continue
		var diff := Vector3(cop.global_position.x - origin.x, 0.0, cop.global_position.z - origin.z)
		if diff.length_squared() <= r2 and cop.has_method("take_weapon_hit"):
			var d: Vector3 = diff.normalized() if diff.length_squared() > 0.001 else Vector3.RIGHT
			cop.call("take_weapon_hit", d, origin, base_dmg, 4.5, 14.0, 1.2, "", true, "", "破防冲击!", Color(0.88, 0.45, 1.0), true)


func on_crit_triggered(world_pos: Vector3) -> void:
	if not _has_meme("meme_doge"):
		return
	var txt: String = MemeDefs.DOGE_CRIT_TEXTS[randi() % MemeDefs.DOGE_CRIT_TEXTS.size()]
	_meme_popup(world_pos + Vector3(0.0, 0.95, 0.0), txt, true, Color(1.0, 0.92, 0.22))
	RunState.build.notify_meme_triggered("doge", world_pos)


func on_melee_hit_any(world_pos: Vector3) -> void:
	if not _has_meme("meme_tung_sahur"):
		return
	_tung_hit_count += 1
	if _tung_hit_count % maxi(1, Tuning.MEME_TUNG_POPUP_EVERY) == 0:
		_meme_popup(world_pos + Vector3(0.0, 1.25, 0.0), "Tung!", true, Color(1.0, 0.80, 0.24))
		RunState.build.notify_meme_triggered("tung_sahur", world_pos)


func on_enemy_hit(enemy: Node3D, world_pos: Vector3) -> void:
	if not is_instance_valid(enemy) or RunState.build == null:
		return

	# 12 号：电子木鱼（每次打中敌人功德 +1，节流弹字）
	if _has_meme("meme_muyu"):
		RunState.build.add_muyu_merit(1)
		RunState.build.notify_meme_triggered("muyu", world_pos)
		if _muyu_popup_cd <= 0.0:
			_muyu_popup_cd = Tuning.MEME_MUYU_POPUP_CD
			_meme_popup(world_pos + Vector3(0.0, 1.45, 0.0), "功德+1", false, Color(0.98, 0.92, 0.62))

	# 仅对活警察生效的控制类梗卡
	if enemy.is_in_group(&"police"):
		if enemy.has_method("is_dead") and bool(enemy.call("is_dead")):
			return
		# 6 号：Huh 猫（20% 发呆 2 秒，头顶「HUH?」）
		if _has_meme("meme_huh_cat") and randf() < Tuning.MEME_HUH_PROC_CHANCE:
			if enemy.has_method("apply_meme_stun"):
				enemy.call("apply_meme_stun", Tuning.MEME_HUH_STUN_SEC, "HUH?", Color(1.0, 0.95, 0.45))
			_meme_popup(world_pos + Vector3(0.0, 2.05, 0.0), "HUH?", true, Color(1.0, 0.95, 0.45))
			RunState.build.notify_meme_triggered("huh_cat", world_pos)

		# 17 号：灭建国是谁呀（10% 开盒土味名字，破防 2 秒不动，之后 4 秒受伤 ×2）
		if _has_meme("meme_mj_mie_jianguo") and randf() < Tuning.MEME_DOX_PROC_CHANCE:
			var dox_name: String = MemeDefs.DOX_NAMES[randi() % MemeDefs.DOX_NAMES.size()]
			if enemy.has_method("apply_doxxed"):
				enemy.call("apply_doxxed", dox_name, Tuning.MEME_DOX_STUN_SEC, Tuning.MEME_DOX_VULN_SEC)
			_meme_popup(world_pos + Vector3(0.0, 2.25, 0.0), "开盒: %s!" % dox_name, true, Color(1.0, 0.42, 0.25))
			RunState.build.notify_meme_triggered("mj_mie_jianguo", world_pos)


func on_police_killed(death_pos: Vector3) -> void:
	if not _has_meme("meme_kfc_thursday"):
		return
	var chance: float = MemeDefs.get_kfc_drop_chance()
	if randf() < chance:
		var ang: float = randf_range(0.0, TAU)
		var vel := Vector3(cos(ang) * 2.4, 4.2, sin(ang) * 2.4)
		FX.spawn_pickup_item(death_pos + Vector3(0.0, 0.65, 0.0), PickupItem.KIND_CASH, vel, Tuning.MEME_KFC_CASH_AMOUNT)
		_meme_popup(death_pos + Vector3(0.0, 2.15, 0.0), "V我50", true, Color(1.0, 0.85, 0.18))
		RunState.build.notify_meme_triggered("kfc_thursday", death_pos)


# === 火焰免疫与保命效果 ===

func on_fire_damage_blocked() -> void:
	if not _has_meme("meme_this_is_fine") or not is_instance_valid(_player):
		return
	_in_fire_now = true
	RunState.build.notify_meme_triggered("this_is_fine", _player.global_position)
	if _fine_popup_cd <= 0.0:
		_fine_popup_cd = Tuning.MEME_FINE_POPUP_CD
		_meme_popup(_player.global_position + Vector3(0.0, 2.15, 0.0), "This is fine", true, Color(1.0, 0.68, 0.20))


func _update_this_is_fine(_delta: float) -> void:
	if not _has_meme("meme_this_is_fine") or not is_instance_valid(_player):
		_in_fire_now = false
		return
	var ppos: Vector3 = _player.global_position
	var standing: bool = false
	for pool_v: Variant in get_tree().get_nodes_in_group(&"molotov_pools"):
		if not is_instance_valid(pool_v) or not (pool_v is Node3D):
			continue
		var p3d: Node3D = pool_v as Node3D
		var d: float = Vector2(ppos.x - p3d.global_position.x, ppos.z - p3d.global_position.z).length()
		if d <= Tuning.SWAT_MOLOTOV_RADIUS + Tuning.PLAYER_RADIUS * 0.45:
			standing = true
			break
	if not standing:
		for patch_v: Variant in DodgeFirePatch.s_active_patches:
			if not is_instance_valid(patch_v) or not (patch_v is Node3D):
				continue
			var fp: Node3D = patch_v as Node3D
			var d2: float = Vector2(ppos.x - fp.global_position.x, ppos.z - fp.global_position.z).length()
			if d2 <= 1.45:
				standing = true
				break
	_in_fire_now = standing
	if standing:
		if _fine_popup_cd <= 0.0:
			_fine_popup_cd = Tuning.MEME_FINE_POPUP_CD
			_meme_popup(ppos + Vector3(0.0, 2.15, 0.0), "This is fine", true, Color(1.0, 0.68, 0.20))
			RunState.build.notify_meme_triggered("this_is_fine", ppos)


func try_prevent_lethal_damage(max_hp: int) -> Dictionary:
	if not is_instance_valid(_player) or RunState.build == null:
		return {"saved": false}

	# 优先级 1：12 号 电子木鱼（攒满 100 功德先用木鱼！）
	if RunState.build.consume_muyu_revive():
		var new_hp: int = maxi(1, int(roundf(float(max_hp) * Tuning.MEME_MUYU_REVIVE_HP_RATIO)))
		SFX.play("card_slot_full", 1.5)
		FX.spawn_landing_ring(_player.global_position, 4.2)
		FX.spawn_sparks(_player.global_position + Vector3(0.0, 1.0, 0.0), Vector3.UP, 24, Color(1.0, 0.92, 0.40))
		_meme_popup(_player.global_position + Vector3(0.0, 2.35, 0.0), "功德圆满! 抵消致死!", true, Color(1.0, 0.92, 0.35))
		RunState.build.notify_meme_triggered("muyu", _player.global_position)
		return {"saved": true, "new_hp": new_hp, "iframe": Tuning.MEME_MUYU_IFRAME_SEC}

	# 优先级 2：13 号 蚌埠住了（无敌 1.5s + 回 20% 血 + 60s 冷却）
	if _has_meme("meme_bangbu") and bangbu_cooldown_left <= 0.0:
		bangbu_cooldown_left = Tuning.MEME_BANGBU_COOLDOWN
		_clam_shell_timer = Tuning.MEME_BANGBU_IFRAME_SEC
		if _clam_shell_root != null:
			_clam_shell_root.visible = true
		var new_hp_b: int = maxi(1, int(roundf(float(max_hp) * Tuning.MEME_BANGBU_REVIVE_HP_RATIO)))
		SFX.play("pan_clang", 1.5)
		FX.spawn_landing_ring(_player.global_position, 3.4)
		_meme_popup(_player.global_position + Vector3(0.0, 2.35, 0.0), "蚌埠住了! 缩壳回血!", true, Color(0.95, 0.92, 0.78))
		RunState.build.notify_meme_triggered("bangbu", _player.global_position)
		return {"saved": true, "new_hp": new_hp_b, "iframe": Tuning.MEME_BANGBU_IFRAME_SEC}

	return {"saved": false}


func check_low_hp_escape(cur_hp: int, max_hp: int) -> bool:
	if not _has_meme("meme_mj_wont_play") or not is_instance_valid(_player):
		return false
	if wont_play_cooldown_left > 0.0 or cur_hp <= 0 or max_hp <= 0:
		return false
	if float(cur_hp) / float(max_hp) >= Tuning.MEME_WONT_PLAY_HP_RATIO:
		return false

	wont_play_cooldown_left = Tuning.MEME_WONT_PLAY_COOLDOWN
	_wont_play_speed_timer = Tuning.MEME_WONT_PLAY_DURATION
	if _player.has_method("grant_meme_invuln"):
		_player.call("grant_meme_invuln", Tuning.MEME_WONT_PLAY_DURATION)

	# 扔下手套视觉小道具
	_spawn_dropped_glove(_player.global_position)

	# 周围警察懵 1 秒
	var r2: float = Tuning.MEME_WONT_PLAY_CONFUSE_RADIUS * Tuning.MEME_WONT_PLAY_CONFUSE_RADIUS
	for p_v: Variant in get_tree().get_nodes_in_group(&"police"):
		if not is_instance_valid(p_v) or not (p_v is Node3D):
			continue
		var cop: Node3D = p_v as Node3D
		if cop.has_method("is_dead") and bool(cop.call("is_dead")):
			continue
		var dx: float = cop.global_position.x - _player.global_position.x
		var dz: float = cop.global_position.z - _player.global_position.z
		if dx * dx + dz * dz <= r2 and cop.has_method("apply_meme_stun"):
			cop.call("apply_meme_stun", Tuning.MEME_WONT_PLAY_CONFUSE_SEC, "?", Color.WHITE)

	SFX.play("cicada_escape", 0.5, 1.18)
	_meme_popup(_player.global_position + Vector3(0.0, 2.35, 0.0), "我不跟你们玩了！", true, Color(1.0, 0.85, 0.25))
	RunState.build.notify_meme_triggered("mj_wont_play", _player.global_position)
	return true


func _spawn_dropped_glove(pos: Vector3) -> void:
	var layer: Node3D = FX.get_vfx_layer()
	if not is_instance_valid(layer):
		return
	var glove := Label3D.new()
	glove.text = "[手套]"
	glove.font = FX.get_ui_font()
	glove.font_size = 52
	glove.pixel_size = 0.012
	glove.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	glove.shaded = false
	var gy: float = FX.sample_ground_y(pos, pos.y)
	glove.position = Vector3(pos.x, gy + 0.45, pos.z)
	layer.add_child(glove)
	var tw: Tween = glove.create_tween()
	tw.tween_interval(3.0)
	tw.tween_callback(glove.queue_free)


# === 定时与事件触发动作 ===

func _update_gorilla_buff() -> void:
	if RunState.build == null:
		return
	if not _has_meme("meme_gorilla") or not is_instance_valid(_player):
		RunState.build.meme_gorilla_active = false
		return
	var r2: float = Tuning.MEME_GORILLA_RADIUS * Tuning.MEME_GORILLA_RADIUS
	var ppos: Vector3 = _player.global_position
	var cnt: int = 0
	for p_v: Variant in get_tree().get_nodes_in_group(&"police"):
		if not is_instance_valid(p_v) or not (p_v is Node3D):
			continue
		var cop: Node3D = p_v as Node3D
		if cop.has_method("is_dead") and bool(cop.call("is_dead")):
			continue
		var dx: float = cop.global_position.x - ppos.x
		var dz: float = cop.global_position.z - ppos.z
		if dx * dx + dz * dz <= r2:
			cnt += 1
	var active_now: bool = (cnt >= Tuning.MEME_GORILLA_MIN_POLICE)
	var was_active: bool = RunState.build.meme_gorilla_active
	RunState.build.meme_gorilla_active = active_now
	if active_now and not was_active:
		_meme_popup(ppos + Vector3(0.0, 2.25, 0.0), "百人打猩猩! 伤害×1.5!", true, Color(1.0, 0.25, 0.25))
		RunState.build.notify_meme_triggered("gorilla", ppos)


func spawn_pedro_now() -> void:
	var layer: Node3D = FX.get_vfx_layer()
	if not is_instance_valid(layer) or not is_instance_valid(_player):
		return
	var off := Vector3(randf_range(-1.8, 1.8), 0.0, randf_range(-1.8, 1.8))
	if off.length_squared() < 0.6:
		off = Vector3(1.5, 0.0, 0.8)
	var spawn_pos: Vector3 = _player.global_position + off
	var pedro := PedroDecoyNode.new()
	pedro.name = "MemePedro_%d" % Time.get_ticks_msec()
	layer.add_child(pedro)
	pedro.setup_pedro(spawn_pos, Tuning.MEME_PEDRO_DURATION)
	SFX.play("item_select", -1.0, 1.25)
	_meme_popup(spawn_pos + Vector3(0.0, 2.1, 0.0), "Pedro Pedro!", true, Color(1.0, 0.90, 0.25))
	RunState.build.notify_meme_triggered("pedro", spawn_pos)


func trigger_dade_strike_now() -> void:
	var layer: Node3D = FX.get_vfx_layer()
	if not is_instance_valid(layer) or not is_instance_valid(_player):
		return
	var ppos: Vector3 = _player.global_position
	var target_pos: Vector3 = _pick_dade_target_pos(ppos)
	var strike := DadeStrikeNode.new()
	strike.name = "MemeDadeStrike_%d" % Time.get_ticks_msec()
	layer.add_child(strike)
	strike.setup_strike(target_pos, Tuning.MEME_DADE_WARN_SEC, Tuning.MEME_DADE_BLAST_RADIUS)
	SFX.play("siren", -2.0, 0.85)
	RunState.build.notify_meme_triggered("dade", target_pos)


func _pick_dade_target_pos(ppos: Vector3) -> Vector3:
	var min_d: float = Tuning.MEME_DADE_MIN_DIST
	var max_d: float = Tuning.MEME_DADE_MAX_DIST
	# 优先砸向 4~8m 范围内的警察堆
	var sum_p := Vector3.ZERO
	var cnt_p: int = 0
	for p_v: Variant in get_tree().get_nodes_in_group(&"police"):
		if not is_instance_valid(p_v) or not (p_v is Node3D):
			continue
		var cop: Node3D = p_v as Node3D
		if cop.has_method("is_dead") and bool(cop.call("is_dead")):
			continue
		var d: float = Vector2(cop.global_position.x - ppos.x, cop.global_position.z - ppos.z).length()
		if d >= min_d - 1.0 and d <= max_d + 2.0:
			sum_p += cop.global_position
			cnt_p += 1
	if cnt_p > 0:
		var avg: Vector3 = sum_p / float(cnt_p)
		var off := Vector3(avg.x - ppos.x, 0.0, avg.z - ppos.z)
		var dist: float = clampf(off.length(), min_d, max_d)
		var dir: Vector3 = off.normalized() if off.length_squared() > 0.01 else Vector3.RIGHT
		return ppos + dir * dist

	# 其次砸向附近家具/墙板
	for w_v: Variant in get_tree().get_nodes_in_group(&"wall_panels"):
		if not is_instance_valid(w_v) or not (w_v is Node3D):
			continue
		var wp: Node3D = w_v as Node3D
		if wp.has_method("is_broken") and bool(wp.call("is_broken")):
			continue
		var d_w: float = Vector2(wp.global_position.x - ppos.x, wp.global_position.z - ppos.z).length()
		if d_w >= min_d and d_w <= max_d:
			return wp.global_position

	var ang: float = randf_range(0.0, TAU)
	var dist_r: float = randf_range(min_d, max_d)
	return ppos + Vector3(cos(ang) * dist_r, 0.0, sin(ang) * dist_r)


func trigger_amiga_dj_now() -> void:
	_ensure_amiga_cat()
	_amiga_dj_left = Tuning.MEME_AMIGA_DJ_DURATION
	if is_instance_valid(_amiga_cat_node):
		_amiga_cat_node.set_dj_active(true)
	SFX.play("item_select", 0.5, 1.35)
	if is_instance_valid(_player):
		_meme_popup(_player.global_position + Vector3(0.0, 2.25, 0.0), "DJ 时间! 攻速+30%!", true, Color(0.35, 1.0, 0.95))
		RunState.build.notify_meme_triggered("amiga_cat", _player.global_position)


func spawn_yituo_patch(blast_pos: Vector3) -> void:
	if not _has_meme("meme_yituo"):
		return
	var layer: Node3D = FX.get_vfx_layer()
	if not is_instance_valid(layer):
		return
	var patch := YituoPoopPatch.new()
	patch.name = "MemeYituo_%d" % Time.get_ticks_msec()
	layer.add_child(patch)
	patch.setup_poop(blast_pos, Tuning.MEME_YITUO_DURATION, Tuning.MEME_YITUO_RADIUS)
	_meme_popup(blast_pos + Vector3(0.0, 1.6, 0.0), "依托答辩!", false, Color(0.75, 0.48, 0.22))
	RunState.build.notify_meme_triggered("yituo", blast_pos)


func _on_wanted_level_up(_new_level: int) -> void:
	if RunState.run_ended or not is_instance_valid(_player):
		return
	if _has_meme("meme_mj_mie_family"):
		trigger_mie_family_now()


func trigger_mie_family_now(forced_kind: int = -1) -> String:
	if not is_instance_valid(_player):
		return ""
	var origin: Vector3 = _player.global_position
	var kind: int = forced_kind if forced_kind >= 0 else (randi() % 4)
	var chosen_name: String = ""
	match kind:
		0:
			# 灭火器：周围 8m 警察减速白雾 5s
			chosen_name = "灭火器"
			var layer: Node3D = FX.get_vfx_layer()
			if is_instance_valid(layer):
				var mist := MistZoneNode.new()
				mist.name = "MemeFamilyMist_%d" % Time.get_ticks_msec()
				layer.add_child(mist)
				mist.setup_mist(origin, Tuning.MEME_FAMILY_MIST_DURATION, Tuning.MEME_FAMILY_MIST_RADIUS)
			_meme_popup(origin + Vector3(0.0, 2.4, 0.0), "灭霸全家福: 灭火器! 减速白雾!", true, Color(0.88, 0.96, 1.0))
		1:
			# 灭蚊拍：周围 6m 电击伤害
			chosen_name = "灭蚊拍"
			var r2: float = Tuning.MEME_FAMILY_ZAP_RADIUS * Tuning.MEME_FAMILY_ZAP_RADIUS
			FX.spawn_landing_ring(origin, Tuning.MEME_FAMILY_ZAP_RADIUS)
			FX.spawn_sparks(origin + Vector3(0.0, 1.0, 0.0), Vector3.UP, 24, Palette.TASER_GLOW)
			SFX.play("net_hit", 0.5)
			for p_v: Variant in get_tree().get_nodes_in_group(&"police").duplicate():
				if not is_instance_valid(p_v) or not (p_v is Node3D):
					continue
				var cop: Node3D = p_v as Node3D
				if cop.has_method("is_dead") and bool(cop.call("is_dead")):
					continue
				var diff := Vector3(cop.global_position.x - origin.x, 0.0, cop.global_position.z - origin.z)
				if diff.length_squared() <= r2 and cop.has_method("take_weapon_hit"):
					var d: Vector3 = diff.normalized() if diff.length_squared() > 0.001 else Vector3.RIGHT
					cop.call("take_weapon_hit", d, origin, Tuning.MEME_FAMILY_ZAP_DAMAGE, 2.2, 10.0, 1.0, "", true, "", "啪!电击!", Palette.TASER_GLOW, true)
			_meme_popup(origin + Vector3(0.0, 2.4, 0.0), "灭霸全家福: 灭蚊拍! 啪啪电击!", true, Palette.TASER_GLOW)
		2:
			# 灭鼠器：秒杀周围警犬
			chosen_name = "灭鼠器"
			var r2_d: float = Tuning.MEME_FAMILY_DOG_RADIUS * Tuning.MEME_FAMILY_DOG_RADIUS
			var dogs_hit: int = 0
			for p_v: Variant in get_tree().get_nodes_in_group(&"police").duplicate():
				if not is_instance_valid(p_v) or not (p_v is Node3D):
					continue
				var cop: Node3D = p_v as Node3D
				if cop.has_method("is_dead") and bool(cop.call("is_dead")):
					continue
				if int(cop.get(&"tier")) != PoliceTiers.Tier.DOG:
					continue
				var diff := Vector3(cop.global_position.x - origin.x, 0.0, cop.global_position.z - origin.z)
				if diff.length_squared() <= r2_d and cop.has_method("take_weapon_hit"):
					var d: Vector3 = diff.normalized() if diff.length_squared() > 0.001 else Vector3.RIGHT
					cop.call("take_weapon_hit", d, origin, 999, 3.0, 12.0, 1.0, "", true, "", "灭鼠成功!", Palette.COIN, true)
					dogs_hit += 1
			_meme_popup(origin + Vector3(0.0, 2.4, 0.0), "灭霸全家福: 灭鼠器! 秒杀警犬×%d" % dogs_hit, true, Color(1.0, 0.85, 0.25))
		_:
			# 灭国栋：大喇叭震退周围警察
			chosen_name = "灭国栋"
			var r2_h: float = Tuning.MEME_FAMILY_HORN_RADIUS * Tuning.MEME_FAMILY_HORN_RADIUS
			FX.spawn_landing_ring(origin, Tuning.MEME_FAMILY_HORN_RADIUS)
			SFX.play("siren", 1.2, 1.35)
			FX.add_trauma(0.45)
			for p_v: Variant in get_tree().get_nodes_in_group(&"police").duplicate():
				if not is_instance_valid(p_v) or not (p_v is Node3D):
					continue
				var cop: Node3D = p_v as Node3D
				if cop.has_method("is_dead") and bool(cop.call("is_dead")):
					continue
				var diff := Vector3(cop.global_position.x - origin.x, 0.0, cop.global_position.z - origin.z)
				if diff.length_squared() <= r2_h and cop.has_method("take_weapon_hit"):
					var d: Vector3 = diff.normalized() if diff.length_squared() > 0.001 else Vector3.RIGHT
					cop.call("take_weapon_hit", d, origin, 2, Tuning.MEME_FAMILY_HORN_KB_DIST, 18.0, 1.4, "", true, "", "震退!", Color(1.0, 0.65, 0.25), true)
			_meme_popup(origin + Vector3(0.0, 2.4, 0.0), "灭霸全家福: 灭国栋! 大喇叭震退!", true, Color(1.0, 0.65, 0.25))

	RunState.build.notify_meme_triggered("mj_mie_family", origin)
	return chosen_name


func spawn_reinforce_warning(world_pos: Vector3, lead_time: float) -> void:
	if not _has_meme("meme_mj_rocket"):
		return
	var layer: Node3D = FX.get_vfx_layer()
	if not is_instance_valid(layer):
		return
	var warn := ReinforceWarningCircle.new()
	warn.name = "MemeRocketWarn_%d" % Time.get_ticks_msec()
	layer.add_child(warn)
	warn.setup_warn(world_pos, lead_time)
	RunState.build.notify_meme_triggered("mj_rocket", world_pos)


func trigger_antman_now() -> bool:
	var layer: Node3D = FX.get_vfx_layer()
	if not is_instance_valid(layer) or not is_instance_valid(_player):
		return false
	var ppos: Vector3 = _player.global_position
	var best_node: Node3D = null
	var best_is_tank: bool = false
	var best_d2: float = 1e12

	# 1. 查找装甲车（Boss）
	for t_v: Variant in get_tree().get_nodes_in_group(&"tanks"):
		if not is_instance_valid(t_v) or not (t_v is Node3D):
			continue
		var t3d: Node3D = t_v as Node3D
		if t3d.has_method("is_destroyed") and bool(t3d.call("is_destroyed")):
			continue
		if t3d.has_meta(&"antman_marked"):
			continue
		var d2: float = t3d.global_position.distance_squared_to(ppos)
		if d2 < best_d2:
			best_d2 = d2
			best_node = t3d
			best_is_tank = true

	# 2. 查找警车与新闻采访车
	for b_v: Variant in get_tree().get_nodes_in_group(&"breakables"):
		if not is_instance_valid(b_v) or not (b_v is Node3D):
			continue
		var b3d: Node3D = b_v as Node3D
		if b3d.has_method("is_broken") and bool(b3d.call("is_broken")):
			continue
		var mt: int = int(b3d.get(&"mat_type"))
		if mt != BreakableMaterials.Type.POLICE_CAR and mt != BreakableMaterials.Type.NEWS_VAN:
			continue
		if b3d.has_method("is_being_driven") and bool(b3d.call("is_being_driven")):
			continue
		if b3d.has_meta(&"antman_marked"):
			continue
		var d2_b: float = b3d.global_position.distance_squared_to(ppos)
		if d2_b < best_d2:
			best_d2 = d2_b
			best_node = b3d
			best_is_tank = false

	if best_node == null:
		return false

	best_node.set_meta(&"antman_marked", true)
	var eff := AntmanTargetEffect.new()
	eff.name = "MemeAntman_%d" % Time.get_ticks_msec()
	layer.add_child(eff)
	eff.setup_antman(best_node, best_is_tank, Tuning.MEME_ANTMAN_DELAY_SEC)
	RunState.build.notify_meme_triggered("mj_antman", best_node.global_position)
	return true


func trigger_restaurant67_now() -> void:
	var layer: Node3D = FX.get_vfx_layer()
	if not is_instance_valid(layer) or not is_instance_valid(_player):
		return
	var origin: Vector3 = _player.global_position
	var zone := Restaurant67Zone.new()
	zone.name = "MemeRest67_%d" % Time.get_ticks_msec()
	layer.add_child(zone)
	zone.setup_zone(origin, Tuning.MEME_REST67_DURATION, Tuning.MEME_REST67_RADIUS)
	SFX.play("item_select", 0.0, 0.92)
	_meme_popup(origin + Vector3(0.0, 2.35, 0.0), "67 餐厅开张! 按着吃盒饭!", true, Color(1.0, 0.85, 0.30))
	RunState.build.notify_meme_triggered("mj_restaurant67", origin)


func trigger_jarvis_shot_now(force_miss: int = -1) -> bool:
	if not is_instance_valid(_player):
		return false
	var ppos: Vector3 = _player.global_position
	var max_r2: float = Tuning.MEME_JARVIS_RANGE * Tuning.MEME_JARVIS_RANGE
	var best_cop: Node3D = null
	var best_d2: float = max_r2
	for p_v: Variant in get_tree().get_nodes_in_group(&"police"):
		if not is_instance_valid(p_v) or not (p_v is Node3D):
			continue
		var cop: Node3D = p_v as Node3D
		if cop.has_method("is_dead") and bool(cop.call("is_dead")):
			continue
		var dx: float = cop.global_position.x - ppos.x
		var dz: float = cop.global_position.z - ppos.z
		var d2: float = dx * dx + dz * dz
		if d2 <= best_d2:
			best_d2 = d2
			best_cop = cop

	if best_cop == null:
		return false

	var start_pos: Vector3 = ppos + Vector3(0.0, 1.35, 0.0)
	var target_pos: Vector3 = best_cop.global_position + Vector3(0.0, 1.0, 0.0)
	var missed: bool = (force_miss == 1) if force_miss >= 0 else (randf() < Tuning.MEME_JARVIS_MISS_CHANCE)
	var layer: Node3D = FX.get_vfx_layer()

	if missed:
		var dir: Vector3 = (target_pos - start_pos).normalized()
		var miss_dir: Vector3 = dir.rotated(Vector3.UP, deg_to_rad(36.0 if randf() < 0.5 else -36.0))
		var miss_end: Vector3 = start_pos + miss_dir * maxf(6.0, start_pos.distance_to(target_pos))
		if is_instance_valid(layer):
			var beam_m := JarvisBeamNode.new()
			layer.add_child(beam_m)
			beam_m.setup_beam(start_pos, miss_end, true)
		SFX.play("nailgun_pop", -1.0, 0.78)
		_meme_popup(ppos + Vector3(0.0, 2.25, 0.0), "已为您执行", true, Color(1.0, 0.68, 0.25))
		RunState.build.notify_meme_triggered("mj_jarvis", ppos)
		return true

	# 伤害 = 当前近战一击
	var dmg: int = _compute_current_melee_hit_damage()
	if is_instance_valid(layer):
		var beam := JarvisBeamNode.new()
		layer.add_child(beam)
		beam.setup_beam(start_pos, target_pos, false)
	var hit_dir := Vector3(target_pos.x - start_pos.x, 0.0, target_pos.z - start_pos.z)
	hit_dir = hit_dir.normalized() if hit_dir.length_squared() > 0.001 else Vector3.RIGHT
	SFX.play("nailgun_pop", 0.0, 1.35)
	if best_cop.has_method("take_weapon_hit"):
		best_cop.call("take_weapon_hit", hit_dir, ppos, dmg, 1.6, 8.0, 0.6, "", false, "", "贾维斯 %d" % dmg, Color(0.32, 0.94, 1.0), true)
	on_enemy_hit(best_cop, best_cop.global_position)
	RunState.build.notify_meme_triggered("mj_jarvis", best_cop.global_position)
	return true


func _compute_current_melee_hit_damage() -> int:
	var base_raw: int = Tuning.PLAYER_SWING_DAMAGE
	if RunState.build != null:
		var melee_id: String = "bat"
		var melee_lv: int = 1
		var melee_evo: bool = false
		if is_instance_valid(_player) and _player.has_method("get_active_melee_weapon_id"):
			melee_id = String(_player.call("get_active_melee_weapon_id"))
		var entry: Dictionary = RunState.build.get_weapon_entry(melee_id)
		if entry.is_empty():
			for w: Dictionary in RunState.build.get_weapons():
				if WeaponDefs.is_melee(String(w["id"])):
					entry = w
					break
		if not entry.is_empty():
			var stats: Dictionary = WeaponDefs.get_level_stats(String(entry["id"]), int(entry["level"]), bool(entry["evolved"]))
			base_raw = maxi(1, int(stats.get("damage", base_raw)))
		base_raw = RunState.build.compute_attack_damage(base_raw)
	base_raw = maxi(1, int(roundf(float(base_raw) * get_melee_damage_mult())))
	return base_raw
