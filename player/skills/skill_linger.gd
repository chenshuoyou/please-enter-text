class_name SkillLinger
extends Node3D

# 招式放完后还留在场上的效果，和招式本体分开活：
# - burn：掌印灼烧，每隔一段时间烧一圈
# - echo：次元余韵，隔一会儿随机斩几个屏幕内的敌人
# - ball：三分雨的侧翼篮球，落地爆炸，砸中人伤害翻倍
# 伤害走一个隐藏的 SkillBase，统计并进对应招式的日志

var _mode: String = ""
var _hitter: SkillBase = null
var _runner: Node = null
var _age: float = 0.0
var _life: float = 1.0
var _tick: float = 0.0
var _radius: float = 1.0
var _mesh: MeshInstance3D = null
var _mat: StandardMaterial3D = null
var _from: Vector3 = Vector3.ZERO
var _to: Vector3 = Vector3.ZERO
var _slashes: Array[Dictionary] = []


func begin(mode: String, src: SkillBase, conf: Dictionary) -> void:
	_mode = mode
	add_to_group(&"skill_lingers")
	_runner = src.runner
	_radius = float(conf.get("radius", 1.0))
	_life = float(conf.get("life", 1.0))
	_hitter = SkillBase.new()
	_hitter.name = "Hitter"
	_hitter.setup(src.skill_id, src.skill_def, src.player, src.runner)
	_hitter.level = src.level
	_hitter.branch = src.branch
	add_child(_hitter)
	match _mode:
		"burn":
			_build_burn()
		"ball":
			_from = conf["from"] as Vector3
			_to = conf["to"] as Vector3
			_build_ball()


func _process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	if RunState.run_ended or not is_instance_valid(_hitter) or not is_instance_valid(_hitter.player):
		queue_free()
		return
	_age += delta
	match _mode:
		"burn":
			_step_burn(delta)
		"echo":
			_step_echo(delta)
		"ball":
			_step_ball()
	if _age >= _life and not is_queued_for_deletion():
		_report()
		queue_free()


func _report() -> void:
	print("[Upt] linger %s/%s hit=%d dmg=%d broke=%d" % [_hitter.skill_id, _mode, _hitter.stat_hit, _hitter.stat_dmg, _hitter.stat_broke])


func _unshaded(col: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = Color(col.r, col.g, col.b)
	m.emission_energy_multiplier = energy
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


# --- 掌印灼烧 ---
func _build_burn() -> void:
	_mesh = MeshInstance3D.new()
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var plane := PlaneMesh.new()
	plane.size = Vector2(_radius * 2.1, _radius * 2.1)
	_mesh.mesh = plane
	_mat = _unshaded(Color(HeroFx.cols()[0], 0.8), 1.4)
	_mat.albedo_texture = HeroFx.PALM_PRINT
	_mesh.material_override = _mat
	_mesh.position.y = 0.045
	add_child(_mesh)


func _step_burn(delta: float) -> void:
	_mat.albedo_color.a = (0.62 + 0.2 * sin(_age * 9.0)) * clampf((_life - _age) / 0.8, 0.0, 1.0)
	_tick += delta
	if _tick < Tuning.UPT_PALM_BURN_TICK:
		return
	_tick -= Tuning.UPT_PALM_BURN_TICK
	var dmg: int = _hitter.scaled_damage(Tuning.UPT_PALM_BURN_DMG)
	for cop: Police in _hitter.police_in_radius(global_position, _radius):
		_hitter.hit_police(cop, _hitter.get_flat_dir(global_position, cop.global_position), dmg, 0.0, 0.0, 0, false, "", Color.TRANSPARENT, "", true)
	_hitter.hit_all_bosses_in_radius(global_position, _radius, dmg, "掌印灼烧")
	var a: float = randf() * TAU
	var r: float = sqrt(randf()) * _radius * 0.8
	FX.spawn_fire_puff(global_position + Vector3(cos(a) * r, 0.25, sin(a) * r), 0.8)


# --- 次元余韵 ---
func _step_echo(delta: float) -> void:
	for s: Dictionary in _slashes.duplicate():
		s["age"] = float(s["age"]) + delta
		var t: float = float(s["age"]) / 0.16
		var mi: MeshInstance3D = s["mesh"] as MeshInstance3D
		if t >= 1.0:
			mi.queue_free()
			_slashes.erase(s)
		else:
			mi.scale = Vector3(1.0 + t * 0.5, maxf(1.0 - t, 0.05), 1.0)
	_tick += delta
	if _tick < Tuning.UPT_SLASH_ECHO_TICK:
		return
	_tick -= Tuning.UPT_SLASH_ECHO_TICK
	var foes: Array[Node3D] = []
	for cop: Police in _hitter.police_in_radius(_hitter.player.global_position, 22.0):
		if _hitter.is_point_on_screen(cop.global_position + Vector3(0.0, 0.9, 0.0)):
			foes.append(cop)
	for grp: StringName in [&"maodie_boss", &"tanks", &"police_mechs", &"helicopters"]:
		for b_v: Variant in get_tree().get_nodes_in_group(grp):
			if is_instance_valid(b_v) and b_v is Node3D and _hitter.is_point_on_screen((b_v as Node3D).global_position):
				foes.append(b_v as Node3D)
	if foes.is_empty():
		return
	foes.shuffle()
	var dmg: int = _hitter.scaled_damage(Tuning.UPT_SLASH_ECHO_DMG)
	SFX.play("katana_slash", -5.0, randf_range(1.1, 1.5))
	for i: int in range(mini(Tuning.UPT_SLASH_ECHO_COUNT, foes.size())):
		var foe: Node3D = foes[i]
		var dir: Vector3 = _hitter.get_flat_dir(_hitter.player.global_position, foe.global_position)
		_add_slash_mark(foe.global_position + Vector3(0.0, 1.0, 0.0))
		if foe is Police:
			_hitter.hit_police(foe as Police, dir, dmg, 0.6, 0.25, 0, false, "", Color.TRANSPARENT, "", true)
		else:
			_hitter.hit_single_boss(foe, dir, dmg, "次元余韵")


func _add_slash_mark(pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var q := QuadMesh.new()
	q.size = Vector2(3.4, 0.42)
	mi.mesh = q
	var m: ShaderMaterial = HeroFx.mat(HeroFx.TRAIL, 7)
	m.set_shader_parameter("needle", 1.0)
	mi.material_override = m
	add_child(mi)
	mi.global_position = pos
	var cam: Camera3D = get_viewport().get_camera_3d()
	mi.global_basis = (cam.global_basis if cam != null else Basis.IDENTITY) * Basis(Vector3.BACK, randf() * TAU)
	_slashes.append({"mesh": mi, "age": 0.0})


# --- 侧翼篮球 ---
func _build_ball() -> void:
	_mesh = MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.34
	sph.height = 0.68
	_mesh.mesh = sph
	var m := StandardMaterial3D.new()
	m.albedo_texture = SkillFadeaway.get_basketball_texture()
	m.roughness = 0.55
	ProcTextures.apply_outline(m)
	_mesh.material_override = m
	add_child(_mesh)
	global_position = _from


func _step_ball() -> void:
	var p: float = clampf(_age / _life, 0.0, 1.0)
	global_position = _from.lerp(_to, p) + Vector3(0.0, 4.0 * p * (1.0 - p) * 4.4, 0.0)
	_mesh.rotation.x += 0.2
	if p < 1.0:
		return
	var swish: bool = not _hitter.police_in_radius(_to, Tuning.SKILL_FADEAWAY_SWISH_RADIUS).is_empty()
	var dmg: int = _hitter.scaled_damage(roundi(float(Tuning.SKILL_FADEAWAY_DAMAGE) * (Tuning.SKILL_FADEAWAY_SWISH_MULT if swish else 1.0)))
	for cop: Police in _hitter.police_in_radius(_to, _radius):
		_hitter.hit_police(cop, _hitter.get_flat_dir(_to, cop.global_position), dmg, 4.2, 1.4, 0, false, "", Color.TRANSPARENT, "police_hit", true)
	_hitter.hit_all_bosses_in_radius(_to, _radius, dmg, "三分雨")
	_hitter.hit_breakables_and_walls_in_radius(_to, _radius, maxi(4, dmg / 2), maxi(4, dmg / 3), 2.5)
	SFX.play("bomb_explode", 0.2, 1.1)
	FX.add_trauma(0.35)
	FX.spawn_explosion_vfx(_to, _radius, swish)
