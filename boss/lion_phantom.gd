class_name LionPhantom
extends Node3D
## 耄耋身后的武魂真身 / 猩红金色狮子幻影：
## - 一阶段半透明（opacity ~0.62）飘浮在猫身后略高处，随火焰 shader 摇曳，偶尔前倾助力
## - 转阶段咆哮显形，变实放大（opacity ~0.94，rage_level = 1.0）
## - 二阶段可脱离猫身执行“狮魂扑击”与“双王咆哮”

const LION_TEX: Texture2D = preload("res://ui/kit/lion_phantom.png")
const LION_SHADER: Shader = preload("res://boss/lion_phantom.gdshader")

enum Mode {
	HOVER = 0,
	ASSIST_ROAR = 1,
	MANIFEST = 2,
	POUNCE_RISE = 3,
	POUNCE_SLAM = 4,
	POUNCE_RETURN = 5,
	DUAL_ROAR = 6,
	DISSIPATE = 7,
}

var _owner_boss: Node3D = null
var _quad: MeshInstance3D = null
var _body: MeshInstance3D = null
var _fl: HeroFx.Flames = null
var _lean: float = 0.0
var _last: Vector3 = Vector3.ZERO
var _burn: float = 0.0
var _mat: ShaderMaterial = null
var _glow_light: OmniLight3D = null

var _mode: int = Mode.HOVER
var _t: float = 0.0
var _mode_timer: float = 0.0
var _mode_dur: float = 0.5
var _phase2: bool = false

var _opacity: float = 0.68
var _rage: float = 0.0
var _flash: float = 0.0
var _base_scale: float = 0.96

var _pounce_start: Vector3 = Vector3.ZERO
var _pounce_target: Vector3 = Vector3.ZERO
var _pounce_impact_cb: Callable = Callable()
var _pounce_impact_fired: bool = false
var _flame_fx_timer: float = 0.0


func setup(owner_boss: Node3D) -> void:
	_owner_boss = owner_boss
	top_level = true
	if is_instance_valid(_owner_boss):
		global_position = _get_anchor_world_pos()


func _ready() -> void:
	top_level = true
	_build_visuals()


func _build_visuals() -> void:
	_quad = MeshInstance3D.new()
	_quad.name = "LionQuad"
	_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var qm := QuadMesh.new()
	qm.size = Vector2(7.6, 7.6)
	_quad.mesh = qm

	_mat = ShaderMaterial.new()
	_mat.shader = LION_SHADER
	_mat.set_shader_parameter("lion_tex", LION_TEX)
	_mat.set_shader_parameter("opacity", _opacity)
	_mat.set_shader_parameter("rage_level", 0.0)
	_mat.set_shader_parameter("flash_amount", 0.0)
	_mat.set_shader_parameter("wave_strength", 0.022)
	_quad.material_override = _mat
	add_child(_quad)
	if BossRig.enabled() and ResourceLoader.exists("res://fx/hero/lion_p.glb"): # 立体狮子：贴图藏起来，动作照旧
		_quad.visible = false
		_body = HeroFx.body(self, "lion", "fire", 5)
		HeroFx.param(_body, "flow", 0.9)
		_fl = HeroFx.Flames.make(FX.get_vfx_layer(), 60, "fire", 6)
		_fl.hold = self

	_glow_light = OmniLight3D.new()
	_glow_light.name = "LionGlow"
	_glow_light.light_color = Color(1.0, 0.34, 0.14)
	_glow_light.light_energy = 2.4
	_glow_light.omni_range = 10.5
	_glow_light.shadow_enabled = false
	add_child(_glow_light)


func _get_anchor_world_pos() -> Vector3:
	if not is_instance_valid(_owner_boss):
		return global_position
	# 放大至约猫立牌 1.7–2.0 倍，高耸浮在猫身正后上方，狮头鬃毛与双爪一眼清晰可见
	var y_off: float = 5.05 if _phase2 else 4.55
	var z_off: float = -1.45 if _phase2 else -1.35
	return _owner_boss.global_position + Vector3(0.0, y_off, z_off)


func is_busy() -> bool:
	return _mode == Mode.POUNCE_RISE or _mode == Mode.POUNCE_SLAM or _mode == Mode.POUNCE_RETURN


func trigger_assist_roar(dur: float = 0.65) -> void:
	if _mode != Mode.HOVER:
		return
	_mode = Mode.ASSIST_ROAR
	_mode_timer = 0.0
	_mode_dur = maxf(dur, 0.25)
	_flash = 0.75


func trigger_manifest(dur: float = 1.5) -> void:
	_phase2 = true
	_mode = Mode.MANIFEST
	_mode_timer = 0.0
	_mode_dur = maxf(dur, 0.5)
	_flash = 1.0
	SFX.play("maodie_roar", 2.0)
	FX.add_trauma(0.85)
	FX.spawn_sparks(global_position, Vector3.UP, 42, Color(1.0, 0.78, 0.22))
	FX.spawn_fire_puff(global_position, 1.8)


func start_pounce(target_pos: Vector3, warn_dur: float, impact_cb: Callable) -> void:
	_mode = Mode.POUNCE_RISE
	_mode_timer = 0.0
	_mode_dur = maxf(warn_dur, 0.35)
	_pounce_start = global_position
	_pounce_target = target_pos
	_pounce_impact_cb = impact_cb
	_pounce_impact_fired = false
	_flash = 0.85
	SFX.play("maodie_roar", 0.6, 1.15)


func start_dual_roar(dur: float = 1.6) -> void:
	_mode = Mode.DUAL_ROAR
	_mode_timer = 0.0
	_mode_dur = maxf(dur, 0.5)
	_flash = 0.9


func trigger_dissipate() -> void:
	_mode = Mode.DISSIPATE
	_mode_timer = 0.0
	_mode_dur = 0.75
	FX.spawn_sparks(global_position, Vector3.UP, 30, Color(1.0, 0.68, 0.20))


func _process(delta: float) -> void:
	_t += delta
	_flash = maxf(0.0, _flash - delta * 2.4)

	var target_op: float = 0.96 if _phase2 else 0.68
	var target_rage: float = 1.0 if _phase2 else 0.22
	var target_sc: float = 1.12 if _phase2 else 0.96
	var anchor: Vector3 = _get_anchor_world_pos()

	match _mode:
		Mode.HOVER:
			var bob := Vector3(sin(_t * 1.9) * 0.28, sin(_t * 2.8) * 0.24, cos(_t * 1.4) * 0.14)
			global_position = global_position.lerp(anchor + bob, clampf(delta * 7.5, 0.0, 1.0))
			_opacity = move_toward(_opacity, target_op, delta * 1.5)
			_rage = move_toward(_rage, target_rage, delta * 1.5)
			_base_scale = lerpf(_base_scale, target_sc, clampf(delta * 6.0, 0.0, 1.0))

		Mode.ASSIST_ROAR:
			_mode_timer += delta
			var p: float = clampf(_mode_timer / maxf(_mode_dur, 0.01), 0.0, 1.0)
			var lunge: float = sin(p * PI)
			global_position = anchor + Vector3(0.0, 0.25 * lunge, 0.95 * lunge)
			_opacity = lerpf(target_op, 0.88, lunge)
			_base_scale = lerpf(target_sc, target_sc * 1.18, lunge)
			if p >= 1.0:
				_mode = Mode.HOVER

		Mode.MANIFEST:
			_mode_timer += delta
			var p: float = clampf(_mode_timer / maxf(_mode_dur, 0.01), 0.0, 1.0)
			var shake := Vector3(sin(_t * 64.0), cos(_t * 72.0), 0.0) * (0.28 * (1.0 - p))
			global_position = anchor + Vector3(0.0, 0.55 * sin(p * PI), 0.0) + shake
			_opacity = lerpf(0.62, 0.96, p)
			_rage = lerpf(0.15, 1.0, p)
			_base_scale = lerpf(0.95, 1.32, sin(p * PI * 0.7))
			_flame_fx_timer -= delta
			if _flame_fx_timer <= 0.0:
				_flame_fx_timer = 0.12
				FX.spawn_fire_puff(global_position + Vector3(randf_range(-1.2, 1.2), randf_range(-0.6, 0.8), 0.0), 1.35)
			if p >= 1.0:
				_mode = Mode.HOVER

		Mode.POUNCE_RISE:
			# 预警阶段：高高升起并扑向落点上方，爪子蓄势
			_mode_timer += delta
			var p: float = clampf(_mode_timer / maxf(_mode_dur, 0.01), 0.0, 1.0)
			var apex: Vector3 = _pounce_target + Vector3(0.0, 6.2, -0.35)
			if p < 0.72:
				var up_p: float = p / 0.72
				var pos: Vector3 = _pounce_start.lerp(apex, 1.0 - pow(1.0 - up_p, 2.2))
				pos.y += sin(up_p * PI) * 1.2
				global_position = pos
				_base_scale = lerpf(1.18, 1.35, up_p)
			else:
				var slam_p: float = (p - 0.72) / 0.28
				global_position = apex.lerp(_pounce_target + Vector3(0.0, 1.8, 0.0), slam_p * slam_p)
				_base_scale = lerpf(1.35, 1.52, slam_p)
			_opacity = 0.96
			_rage = 1.0
			_flame_fx_timer -= delta
			if _flame_fx_timer <= 0.0:
				_flame_fx_timer = 0.08
				FX.spawn_fire_puff(global_position, 1.1)
			if p >= 1.0:
				_mode = Mode.POUNCE_SLAM
				_mode_timer = 0.0
				_mode_dur = 0.34
				_flash = 1.0
				if not _pounce_impact_fired and _pounce_impact_cb.is_valid():
					_pounce_impact_fired = true
					_pounce_impact_cb.call(_pounce_target)

		Mode.POUNCE_SLAM:
			_mode_timer += delta
			var p: float = clampf(_mode_timer / maxf(_mode_dur, 0.01), 0.0, 1.0)
			global_position = _pounce_target + Vector3(0.0, 1.8 - 0.3 * sin(p * PI), 0.0)
			_base_scale = lerpf(1.52, 1.20, p)
			if p >= 1.0:
				_mode = Mode.POUNCE_RETURN
				_mode_timer = 0.0
				_mode_dur = 0.32
				_pounce_start = global_position

		Mode.POUNCE_RETURN:
			_mode_timer += delta
			var p: float = clampf(_mode_timer / maxf(_mode_dur, 0.01), 0.0, 1.0)
			global_position = _pounce_start.lerp(anchor, 1.0 - pow(1.0 - p, 2.5))
			_opacity = lerpf(0.96, target_op, p)
			_base_scale = lerpf(1.20, target_sc, p)
			if p >= 1.0:
				_mode = Mode.HOVER

		Mode.DUAL_ROAR:
			_mode_timer += delta
			var p: float = clampf(_mode_timer / maxf(_mode_dur, 0.01), 0.0, 1.0)
			var side_pos: Vector3 = anchor + Vector3(1.85, 0.35, 0.45)
			var shake := Vector3(sin(_t * 68.0), cos(_t * 76.0), 0.0) * 0.16
			global_position = global_position.lerp(side_pos + shake, clampf(delta * 10.0, 0.0, 1.0))
			_opacity = 0.96
			_rage = 1.0
			_base_scale = 1.28 + 0.10 * sin(_t * 22.0)
			if p >= 1.0:
				_mode = Mode.HOVER

		Mode.DISSIPATE:
			_mode_timer += delta
			var p: float = clampf(_mode_timer / maxf(_mode_dur, 0.01), 0.0, 1.0)
			global_position.y += delta * 2.8
			_opacity = lerpf(0.9, 0.0, p)
			_base_scale = lerpf(1.2, 1.7, p)
			if p >= 1.0:
				visible = false
				set_process(false)
				return

	# 二阶段常驻火星
	if _phase2 and _mode == Mode.HOVER:
		_flame_fx_timer -= delta
		if _flame_fx_timer <= 0.0:
			_flame_fx_timer = 0.22
			FX.spawn_sparks(global_position + Vector3(randf_range(-1.4, 1.4), randf_range(-0.4, 1.0), 0.0), Vector3.UP, 3, Color(1.0, 0.74, 0.18))

	if _quad != null:
		_quad.scale = Vector3(_base_scale, _base_scale, _base_scale)
	if _body != null:
		_tick_body(delta)
	if _mat != null:
		_mat.set_shader_parameter("opacity", clampf(_opacity, 0.0, 1.0))
		_mat.set_shader_parameter("rage_level", clampf(_rage, 0.0, 1.0))
		_mat.set_shader_parameter("flash_amount", clampf(_flash, 0.0, 1.0))
	if _glow_light != null:
		_glow_light.light_energy = (2.8 if _phase2 else 1.3) + _flash * 3.0


## 立体狮子：脸朝主角，扑的时候整个身子往前探，鬃毛一直在冒火
func _tick_body(delta: float) -> void:
	var v: Vector3 = (global_position - _last) / maxf(delta, 0.001) if _last != Vector3.ZERO else Vector3.ZERO
	_last = global_position
	var pl: Node3D = get_tree().get_first_node_in_group(&"player") as Node3D
	var want: float = 0.0
	if is_instance_valid(pl):
		var to: Vector3 = pl.global_position - global_position
		want = clampf(atan2(to.x, maxf(absf(to.z), 2.5)), -0.75, 0.75) # 只偏头，不背对镜头
	_body.rotation.y = lerp_angle(_body.rotation.y, want, 1.0 - exp(-5.0 * delta))
	var pounce: bool = _mode in [Mode.POUNCE_RISE, Mode.POUNCE_SLAM]
	_lean = lerpf(_lean, clampf(-v.y * 0.05, -0.45, 0.75) if pounce else -0.42 + 0.05 * sin(_t * 2.2), 1.0 - exp(-9.0 * delta)) # 镜头从上往下看，脸要稍微仰起来
	_body.rotation.x = _lean
	var st: float = clampf(v.length() * 0.012, 0.0, 0.22)
	var s: float = 3.1 * _base_scale
	_body.scale = Vector3(s * (1.0 - st * 0.5), s * (1.0 + st + 0.02 * sin(_t * 3.1)), s * (1.0 - st * 0.5))
	_body.position = _body.basis * Vector3(0.0, -1.0, 0.0)
	HeroFx.param(_body, "alpha", clampf(_opacity + 0.12, 0.0, 1.0))
	HeroFx.param(_body, "hot", clampf(_flash, 0.0, 1.0) * 0.30)
	if _mode == Mode.DISSIPATE:
		HeroFx.param(_body, "dissolve", clampf(_mode_timer / maxf(_mode_dur, 0.01), 0.0, 1.0))
	if not is_instance_valid(_fl):
		return
	_burn += delta * (34.0 if _phase2 else 14.0)
	while _burn >= 1.0:
		_burn -= 1.0
		var a: float = randf_range(-0.35, PI + 0.35) # 鬃毛外圈
		var at: Vector3 = _body.global_transform * Vector3(cos(a) * 0.62, 1.12 + sin(a) * 0.66, -0.12)
		_fl.add(at, Vector3(cos(a) * 0.6, 1.9, 0.0) - v * 0.12, (1.5 if _phase2 else 1.0) * _base_scale, 0.42)

