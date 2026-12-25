class_name DodgeDecoy
extends Node3D

# 幻影 T2「替身草人」纸片人嘲讽残影：
# - 存在 2.5s，吸引 5m 内警察仇恨（含近战与特警瞄准）
# - 被打破或到期时小爆：3 伤 + 致盲 0.8s（受控制递减影响）

const MAX_ACTIVE_DECOYS: int = 3
static var s_active_decoys: Array = []

var hp: int = 18
var _max_duration: float = 2.5
var _age: float = 0.0
var _exploded: bool = false
var _owner_player: Node3D = null

var _sprite: Sprite3D = null
var _ring_mesh: MeshInstance3D = null
var _ring_mat: StandardMaterial3D = null
var _label: Label3D = null


func setup_decoy(
	world_pos: Vector3,
	sprite_tex: Texture2D,
	pixel_size: float,
	duration: float,
	owner_player: Node3D = null
) -> void:
	global_position = world_pos
	_max_duration = maxf(duration, 0.3)
	hp = Tuning.DODGE_DECOY_HP
	_owner_player = owner_player
	_age = 0.0
	_exploded = false

	# 控制场上同时存在数量上限
	var alive: Array = []
	for d_v: Variant in s_active_decoys:
		if is_instance_valid(d_v) and not (d_v as DodgeDecoy)._exploded:
			alive.append(d_v)
	s_active_decoys = alive
	while s_active_decoys.size() >= MAX_ACTIVE_DECOYS:
		var oldest: DodgeDecoy = s_active_decoys.pop_front() as DodgeDecoy
		if is_instance_valid(oldest):
			oldest.queue_free()
	s_active_decoys.append(self)

	_build_visuals(sprite_tex, pixel_size)


func _ready() -> void:
	add_to_group(&"dodge_decoys")


func _exit_tree() -> void:
	var idx: int = s_active_decoys.find(self)
	if idx >= 0:
		s_active_decoys.remove_at(idx)


func _build_visuals(sprite_tex: Texture2D, pixel_size: float) -> void:
	var gy: float = FX.sample_ground_y(global_position, global_position.y)
	var base_y_off: float = gy - global_position.y

	_sprite = Sprite3D.new()
	_sprite.name = "DecoyPaperSprite"
	_sprite.texture = sprite_tex
	_sprite.pixel_size = maxf(pixel_size, 0.005)
	_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sprite.shaded = false
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sprite.position = Vector3(0.0, 0.92, 0.0)
	_sprite.modulate = Color(Palette.DODGE_DECOY_CYAN.r * 1.45, Palette.DODGE_DECOY_CYAN.g * 1.45, Palette.DODGE_DECOY_CYAN.b * 1.45, 0.88)
	add_child(_sprite)

	# 地面嘲讽光圈
	_ring_mesh = MeshInstance3D.new()
	_ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.4, 2.4)
	_ring_mesh.mesh = plane
	_ring_mesh.position = Vector3(0.0, base_y_off + 0.04, 0.0)
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.albedo_texture = ProcTextures.get_ring_texture()
	_ring_mat.albedo_color = Color(Palette.DODGE_DECOY_CYAN.r, Palette.DODGE_DECOY_CYAN.g, Palette.DODGE_DECOY_CYAN.b, 0.85)
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.emission_enabled = true
	_ring_mat.emission = Palette.DODGE_DECOY_CYAN
	_ring_mat.emission_energy_multiplier = 2.6
	_ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ring_mesh.material_override = _ring_mat
	add_child(_ring_mesh)

	_label = Label3D.new()
	_label.text = "替身"
	_label.font = FX.get_ui_font()
	_label.font_size = 36
	_label.outline_size = 8
	_label.pixel_size = 0.010
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.shaded = false
	_label.modulate = Palette.DODGE_DECOY_CYAN
	_label.outline_modulate = Palette.OUTLINE
	_label.position = Vector3(0.0, 2.05, 0.0)
	add_child(_label)


func is_exploded() -> bool:
	return _exploded


func take_damage(amount: int) -> void:
	if _exploded or amount <= 0:
		return
	hp -= amount
	FX.spawn_sparks(global_position + Vector3(0.0, 0.9, 0.0), Vector3.UP, 6, Palette.DODGE_DECOY_CYAN)
	if hp <= 0:
		_explode()


func _process(delta: float) -> void:
	if _exploded:
		return
	if RunState.run_ended:
		_exploded = true
		queue_free()
		return

	_age += delta
	var pulse: float = 0.5 + 0.5 * sin(_age * 14.0)
	if _sprite != null:
		var remain_ratio: float = clampf(1.0 - _age / _max_duration, 0.0, 1.0)
		var blink: float = 0.45 + 0.55 * pulse if remain_ratio < 0.30 else 1.0
		_sprite.modulate = Color(
			Palette.DODGE_DECOY_CYAN.r * 1.45,
			Palette.DODGE_DECOY_CYAN.g * 1.45,
			Palette.DODGE_DECOY_CYAN.b * 1.45,
			0.86 * blink
		)
	if _ring_mesh != null:
		var sc: float = 0.92 + 0.14 * pulse
		_ring_mesh.scale = Vector3(sc, 1.0, sc)

	if _age >= _max_duration:
		_explode()


func _explode() -> void:
	if _exploded:
		return
	_exploded = true

	var origin: Vector3 = global_position
	var rad: float = Tuning.DODGE_DECOY_EXPLODE_RADIUS
	var base_dmg: int = Tuning.DODGE_DECOY_EXPLODE_DAMAGE
	var dmg: int = RunState.build.compute_attack_damage(base_dmg) if RunState.build != null else base_dmg
	var blind_dur: float = Tuning.DODGE_DECOY_BLIND_DURATION

	var tree: SceneTree = get_tree()
	if tree != null:
		for p_v: Variant in tree.get_nodes_in_group(&"police").duplicate():
			if not is_instance_valid(p_v) or not (p_v is Police):
				continue
			var cop: Police = p_v as Police
			if cop.is_dead() or cop.is_in_caught_pile():
				continue
			var d_xz: float = Vector2(cop.global_position.x - origin.x, cop.global_position.z - origin.z).length()
			if d_xz <= rad:
				cop.take_decoy_blind_hit(origin, dmg, blind_dur)

	FX.spawn_perfect_dodge_ring(origin, rad)
	FX.spawn_sparks(origin + Vector3(0.0, 0.85, 0.0), Vector3.UP, 20, Palette.DODGE_DECOY_CYAN)
	FX.spawn_fluff(origin + Vector3(0.0, 0.65, 0.0), Vector3.UP, 14, Vector3(0.55, 0.40, 0.55))
	FX.spawn_popup(origin + Vector3(0.0, 1.85, 0.0), "替身爆裂!", false, Palette.DODGE_DECOY_CYAN)
	SFX.play("bomb_bounce", -1.5, 1.35)
	if RunState.build != null:
		RunState.build.notify_dodge_node_triggered("phantom_t2", origin)
	queue_free()
