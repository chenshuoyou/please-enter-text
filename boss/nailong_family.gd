class_name NailongFamily
extends CharacterBody3D
## 三阶段奶家连携技“临时演员”节点：加载优先 family_hd/、缺失回退 family/，可选可破坏血条（奶瓶、奶蛋）。
signal destroyed(actor: NailongFamily)

const IDS: Array[String] = [
	"nai_dan", "xiao_nai_wa", "nai_dou", "nai_shu", "nai_fen",
	"nai_gou", "nai_shi", "nai_ji", "nai_mao", "dou_nai",
	"nai_tu", "nai_yu", "nai_cha", "nai_ping", "xigema_nai",
]
const NAMES: Array[String] = [
	"奶蛋", "小奶蛙", "奶豆", "奶鼠", "奶粉",
	"奶狗", "奶屎", "奶鸡", "奶猫", "豆奶",
	"奶兔", "奶鱼", "奶茶", "奶瓶", "西格玛奶",
]

var kind: String = ""
var boss: Node3D = null
var sprite: Sprite3D = null
var label: Label3D = null
var shadow_disc: MeshInstance3D = null
var hp: int = 0
var max_hp: int = 0
var destructible: bool = false
var dead: bool = false
var hit_radius: float = 1.05
var actor_height: float = 1.80
var _flash_timer: float = 0.0
var _base_tint: Color = Color.WHITE
var _despawning: bool = false
var _despawn_t: float = 0.0
var _hp_bar_root: Node3D = null
var _hp_bar_fill: MeshInstance3D = null
var _hp_bar_fill_mat: StandardMaterial3D = null
var _hp_bar_width: float = 1.85


static func display_name(id: String) -> String:
	var idx: int = IDS.find(id)
	return NAMES[idx] if idx >= 0 else id


func setup_cameo(
	id: String,
	owner_boss: Node3D,
	pos: Vector3,
	height: float = -1.0,
	destructible_hp: int = 0,
	show_hp_bar: bool = false,
	show_label: bool = true
) -> void:
	kind = id
	boss = owner_boss
	actor_height = height if height > 0.0 else _default_height_for(id)
	hit_radius = clampf(actor_height * 0.55, 0.85, 1.45)
	global_position = pos
	add_to_group("nailong_family")

	# 接地阴影
	shadow_disc = MeshInstance3D.new()
	shadow_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := PlaneMesh.new()
	pm.size = Vector2(actor_height * 1.15, actor_height * 0.72)
	shadow_disc.mesh = pm
	shadow_disc.position = Vector3(0.0, 0.035, 0.05)
	var smat := StandardMaterial3D.new()
	smat.albedo_texture = MaodieBoss._get_soft_radial_tex()
	smat.albedo_color = Color(0.02, 0.015, 0.03, 0.65)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.cull_mode = BaseMaterial3D.CULL_DISABLED
	smat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	shadow_disc.material_override = smat
	add_child(shadow_disc)

	# 优先加载 family_hd/<id>.png，没有则回退 family/<id>.png
	sprite = NailongVisual.sticker(self, "family/" + id, actor_height, true)
	sprite.render_priority = 7
	NaiSkin.wrap(sprite, self, actor_height, 0.69)

	if show_label:
		label = NailongVisual.label(self, display_name(id), actor_height + 0.42)
		label.font_size = 40
		label.outline_size = 12
		label.modulate = P5Theme.CREAM

	if destructible_hp > 0:
		destructible = true
		max_hp = destructible_hp
		hp = destructible_hp
		add_to_group("maodie_boss")
		collision_layer = 128
		collision_mask = 0
		var col := CollisionShape3D.new()
		var sph := SphereShape3D.new()
		sph.radius = hit_radius
		col.shape = sph
		col.position.y = actor_height * 0.5
		add_child(col)
		if show_hp_bar:
			_build_hp_bar()
			_update_hp_bar()

	# 弹出登场缩放
	scale = Vector3(0.25, 0.25, 0.25)
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_BACK)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", Vector3.ONE, 0.18)


static func _default_height_for(id: String) -> float:
	match id:
		"nai_dou":
			return Tuning.NAILONG_P3_CAMEO_SCALE_MIN
		"xigema_nai":
			return Tuning.NAILONG_P3_CAMEO_SCALE_BIG
		"nai_ping":
			return 1.92
		_:
			return Tuning.NAILONG_P3_CAMEO_SCALE_STD


func _build_hp_bar() -> void:
	_hp_bar_root = Node3D.new()
	_hp_bar_root.position = Vector3(0.0, actor_height + 0.92, 0.0)
	add_child(_hp_bar_root)

	var bg := MeshInstance3D.new()
	bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bg_q := QuadMesh.new()
	bg_q.size = Vector2(_hp_bar_width + 0.14, 0.28)
	bg.mesh = bg_q
	var bg_mat := StandardMaterial3D.new()
	bg_mat.albedo_color = Color(0.06, 0.05, 0.07, 0.95)
	bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	bg_mat.no_depth_test = true
	bg_mat.render_priority = 14
	bg.material_override = bg_mat
	_hp_bar_root.add_child(bg)

	_hp_bar_fill = MeshInstance3D.new()
	_hp_bar_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var f_q := QuadMesh.new()
	f_q.size = Vector2(_hp_bar_width, 0.18)
	_hp_bar_fill.mesh = f_q
	_hp_bar_fill.position = Vector3(0.0, 0.0, 0.01)
	_hp_bar_fill_mat = StandardMaterial3D.new()
	_hp_bar_fill_mat.albedo_color = Color(0.24, 0.94, 0.44)
	_hp_bar_fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hp_bar_fill_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_hp_bar_fill_mat.no_depth_test = true
	_hp_bar_fill_mat.render_priority = 15
	_hp_bar_fill.material_override = _hp_bar_fill_mat
	_hp_bar_root.add_child(_hp_bar_fill)


func _update_hp_bar() -> void:
	if _hp_bar_fill == null or max_hp <= 0:
		return
	var ratio: float = clampf(float(hp) / float(max_hp), 0.0, 1.0)
	_hp_bar_fill.scale = Vector3(maxf(0.01, ratio), 1.0, 1.0)
	if _hp_bar_fill_mat != null:
		_hp_bar_fill_mat.albedo_color = Color(0.95, 0.18, 0.22).lerp(Color(0.26, 0.94, 0.46), ratio)
	if is_instance_valid(label):
		label.text = "%s %d/%d" % [display_name(kind), maxi(hp, 0), max_hp]


func set_tint(col: Color) -> void:
	_base_tint = col
	if is_instance_valid(sprite) and _flash_timer <= 0.0:
		sprite.modulate = _base_tint


func set_sprite_height_offset(y_off: float) -> void:
	if is_instance_valid(sprite):
		sprite.position.y = actor_height * 0.5 + y_off
	if is_instance_valid(shadow_disc):
		var shrink: float = clampf(1.0 - y_off * 0.08, 0.40, 1.0)
		shadow_disc.scale = Vector3(shrink, 1.0, shrink)


func pop_out_and_free() -> void:
	if _despawning:
		return
	_despawning = true
	dead = true
	if is_in_group("maodie_boss"):
		remove_from_group("maodie_boss")
	_despawn_t = 0.0


func is_defeated() -> bool:
	return dead or _despawning


func is_invulnerable() -> bool:
	return not destructible or dead or _despawning


func get_hit_radius() -> float:
	return hit_radius


func intersects_circle_xz(center: Vector3, extra_radius: float) -> bool:
	return Vector2(global_position.x - center.x, global_position.z - center.z).length() <= hit_radius + extra_radius


func intersects_segment_xz(seg_a: Vector3, seg_b: Vector3, extra_radius: float) -> bool:
	return NailongAttacks.dist_point_to_seg_xz(global_position, seg_a, seg_b) <= hit_radius + extra_radius


func intersects_melee_arc(origin: Vector3, aim_dir: Vector3, rng: float, half_arc_rad: float, is_full_circle: bool) -> bool:
	var to_c := Vector3(global_position.x - origin.x, 0.0, global_position.z - origin.z)
	var raw_d: float = to_c.length()
	var dist_edge: float = maxf(0.0, raw_d - hit_radius)
	if dist_edge > rng:
		return false
	if is_full_circle or dist_edge <= Tuning.PLAYER_RADIUS + 0.45 or raw_d <= hit_radius + 0.35:
		return true
	var fwd := Vector3(aim_dir.x, 0.0, aim_dir.z)
	fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.FORWARD
	var ang: float = fwd.angle_to(to_c / raw_d)
	var ang_slack: float = asin(clampf(hit_radius / maxf(raw_d, 0.01), 0.0, 0.98))
	return ang <= half_arc_rad + ang_slack


func take_damage(amount: int, hit_dir := Vector3.ZERO, hit_pos := Vector3.ZERO, _source_label := "", is_crit := false) -> void:
	if is_invulnerable() or amount <= 0:
		return
	hp = maxi(0, hp - amount)
	SFX.boss_hurt("奶龙", amount, is_crit)
	var sp: Vector3 = hit_pos if hit_pos != Vector3.ZERO else global_position + Vector3.UP * (actor_height * 0.5)
	HitFeel.boss_hit(self, [sprite], sprite, actor_height, hit_dir, sp - hit_dir * 0.4, is_crit)
	FX.spawn_popup(sp + Vector3.UP * 0.45, str(amount), is_crit, Color.GOLD)
	_update_hp_bar()
	if hp <= 0:
		dead = true
		if is_in_group("maodie_boss"):
			remove_from_group("maodie_boss")
		FX.spawn_dust(global_position, Vector3.UP, 12, Color.WHITE, Vector3.ONE)
		destroyed.emit(self)
		queue_free()


func _process(delta: float) -> void:
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		if is_instance_valid(sprite):
			sprite.modulate = Color(1.8, 1.7, 1.6, _base_tint.a) if _flash_timer > 0.0 else _base_tint
	if _despawning:
		_despawn_t += delta
		var p: float = clampf(_despawn_t / 0.22, 0.0, 1.0)
		var sc: float = lerpf(1.0, 0.12, p)
		scale = Vector3(sc, sc, sc)
		if is_instance_valid(sprite):
			sprite.modulate.a = _base_tint.a * (1.0 - p)
		if p >= 1.0:
			queue_free()
