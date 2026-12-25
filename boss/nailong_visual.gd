class_name NailongVisual
extends RefCounted
## 与耄耋相同的等比、底边对齐 Sprite3D 播帧、双层软阴影与着地烟尘。

static func sticker(parent: Node3D, path: String, height: float, use_billboard: bool = true) -> Sprite3D:
	var sprite := Sprite3D.new()
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED if use_billboard else BaseMaterial3D.BILLBOARD_DISABLED
	sprite.shaded = false
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	sprite.render_priority = 6
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(sprite)
	set_texture(sprite, path, height)
	return sprite


static func load_family_texture(id: String) -> Texture2D:
	var hd_path := "res://ui/kit/nailong/family_hd/%s.png" % id
	if ResourceLoader.exists(hd_path):
		var hd_tex: Texture2D = load(hd_path)
		if hd_tex != null:
			return hd_tex
	var fallback_path := "res://ui/kit/nailong/family/%s.png" % id
	if ResourceLoader.exists(fallback_path):
		return load(fallback_path)
	return null


static func set_texture(sprite: Sprite3D, path: String, height: float) -> void:
	if sprite == null:
		return
	var tex: Texture2D = null
	if path.begins_with("family/"):
		tex = load_family_texture(path.substr(7))
	else:
		tex = load("res://ui/kit/nailong/" + path + ".png")
	if tex == null:
		return
	sprite.texture = tex
	sprite.pixel_size = height / maxf(float(tex.get_height()), 1.0)
	sprite.position.y = height * 0.5


static func texture_world_size(sprite: Sprite3D, pivot: Node3D = null) -> Vector2:
	if sprite == null or sprite.texture == null:
		return Vector2(Tuning.NAILONG_HEIGHT * 0.85, Tuning.NAILONG_HEIGHT)
	var sx: float = absf(sprite.scale.x) * (absf(pivot.scale.x) if pivot != null else 1.0)
	var sy: float = absf(sprite.scale.y) * (absf(pivot.scale.y) if pivot != null else 1.0)
	var w: float = float(sprite.texture.get_width()) * sprite.pixel_size * sx
	var h: float = float(sprite.texture.get_height()) * sprite.pixel_size * sy
	return Vector2(w, h)


static func build_ground_anchors(parent: Node3D, is_phantom: bool = false) -> Dictionary:
	var soft_tex: ImageTexture = MaodieBoss._get_soft_radial_tex()
	var alpha_mult: float = 0.52 if is_phantom else 1.0

	var shadow_outer := MeshInstance3D.new()
	shadow_outer.name = "GroundShadowOuter"
	shadow_outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sp_out := PlaneMesh.new()
	sp_out.size = Vector2(5.8, 3.8)
	shadow_outer.mesh = sp_out
	shadow_outer.position = Vector3(0.0, 0.032, 0.16)
	var smat_out := StandardMaterial3D.new()
	smat_out.albedo_texture = soft_tex
	smat_out.albedo_color = Color(0.03, 0.02, 0.04, 0.40 * alpha_mult)
	smat_out.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat_out.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat_out.cull_mode = BaseMaterial3D.CULL_DISABLED
	smat_out.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	shadow_outer.material_override = smat_out
	parent.add_child(shadow_outer)

	var shadow := MeshInstance3D.new()
	shadow.name = "GroundShadow"
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sp := PlaneMesh.new()
	sp.size = Vector2(4.4, 2.5)
	shadow.mesh = sp
	shadow.position = Vector3(0.0, 0.044, 0.20)
	var smat := StandardMaterial3D.new()
	smat.albedo_texture = soft_tex
	smat.albedo_color = Color(0.02, 0.015, 0.02, 0.80 * alpha_mult)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.cull_mode = BaseMaterial3D.CULL_DISABLED
	smat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	shadow.material_override = smat
	parent.add_child(shadow)

	var dust_root := Node3D.new()
	dust_root.name = "BaseDustCluster"
	parent.add_child(dust_root)
	var puffs: Array[MeshInstance3D] = []
	var puff_specs: Array = [
		[Vector3(-1.35, 0.22, 0.22), Vector2(1.75, 0.80), 0.36],
		[Vector3(-0.55, 0.19, 0.30), Vector2(2.05, 0.86), 0.42],
		[Vector3(0.55, 0.19, 0.30), Vector2(2.05, 0.86), 0.42],
		[Vector3(1.35, 0.22, 0.22), Vector2(1.75, 0.80), 0.36],
	]
	for i: int in range(puff_specs.size()):
		var spec: Array = puff_specs[i] as Array
		var puff := MeshInstance3D.new()
		puff.name = "BaseDust_%d" % i
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var qm := QuadMesh.new()
		qm.size = spec[1] as Vector2
		puff.mesh = qm
		puff.position = spec[0] as Vector3
		var dmat := StandardMaterial3D.new()
		dmat.albedo_texture = soft_tex
		dmat.albedo_color = Color(0.84, 0.79, 0.72, float(spec[2]) * alpha_mult)
		dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dmat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		dmat.billboard_keep_scale = true
		dmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		dmat.render_priority = 8
		puff.material_override = dmat
		dust_root.add_child(puff)
		puffs.append(puff)

	return {
		"shadow": shadow,
		"shadow_outer": shadow_outer,
		"dust_root": dust_root,
		"dust_puffs": puffs,
	}


static func label(parent: Node3D, text: String, height: float) -> Label3D:
	var lbl := Label3D.new()
	lbl.font = P5Theme.heavy_font()
	lbl.text = text
	lbl.font_size = 54
	lbl.outline_size = 16
	lbl.pixel_size = 0.0095
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.render_priority = 12
	lbl.position.y = height
	parent.add_child(lbl)
	return lbl


static func warning(parent: Node3D, pos: Vector3, radius: float, duration: float, color := Color.RED) -> MaodieAttacks.BossCircleWarningNode:
	var circle := MaodieAttacks.BossCircleWarningNode.new()
	parent.add_child(circle)
	var gy: float = FX.sample_ground_y(pos, Tuning.BLOCK_ROAD_Y)
	circle.global_position = Vector3(pos.x, gy + 0.06, pos.z)
	circle.setup_circle(radius, duration, color, true)
	parent.get_tree().create_timer(duration).timeout.connect(func():
		if is_instance_valid(circle):
			circle.queue_free()
	)
	return circle


static func wave(parent: Node3D, pos: Vector3, radius: float, damage: int, color := Color.GOLD) -> void:
	var ring := MaodieAttacks.RoarShockwaveRing.new()
	parent.add_child(ring)
	var speed: float = Tuning.NAILONG_WAVE_SPEED
	var boss := parent.get_tree().get_first_node_in_group("nailong_boss")
	if is_instance_valid(boss) and boss.get("form") == 1:
		speed *= Tuning.NAILONG_CALM_MULT
	ring.setup_wave(pos, radius, speed, Tuning.NAILONG_WAVE_BAND, damage, color)
	NaiFx.ha_ring(ring, color)


static func hit_player(player: Node3D, pos: Vector3, radius: float, damage: int, slow := 1.0) -> void:
	if is_instance_valid(player) and Vector2(player.global_position.x - pos.x, player.global_position.z - pos.z).length() <= radius:
		player.call("take_damage", damage, pos, 0.0, Tuning.NAILONG_SLOW_DURATION if slow < 1.0 else 0.0, slow, false, "nailong")
