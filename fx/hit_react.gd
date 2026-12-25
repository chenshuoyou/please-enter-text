class_name HitReact
extends Node
## 挨打的人自己的反应：剪影闪一下、顺着受力方向抖、往后仰再弹回来。
## 全部按真实时间走，所以顿帧把世界定住时他还在抖——“卡肉”就靠这个。

const SHADER: Shader = preload("res://fx/hit_flash.gdshader")
#                 轻    中    重    打死
const HOLD: Array[float] = [0.035, 0.050, 0.075, 0.085] # 剪影全亮多久
const SHAKE: Array[float] = [0.045, 0.085, 0.15, 0.17] # 抖动幅度（米，按 1.7 米高的人算）
const LEAN: Array[float] = [8.0, 15.0, 25.0, 28.0] # 后仰角度
const TIME: Array[float] = [0.16, 0.22, 0.32, 0.34]

var _sprites: Array = []
var _mover: Node3D
var _size: float = 1.0
var _lean_scale: float = 1.0
var _mats: Array[ShaderMaterial] = []
var _t0: int = 0
var _tier: int = 0
var _dir: Vector3 = Vector3.RIGHT
var _lean_sign: float = 1.0
var _col2: Color = Color.WHITE
var _flash_a: float = 1.0
var _last_flash: int = -1000
var _heat: float = 0.0
var _wrote_pos: Vector3 = Vector3.INF
var _wrote_rot: float = INF
var _add_pos: Vector3 = Vector3.ZERO
var _add_rot: float = 0.0
var _boards: Dictionary = {} # 原本自带面向镜头的贴图：后仰期间先关掉，结束还原


## sprites：要一起闪的贴图；mover：要抖、要仰的那个节点；height：身高（米），Boss 高，抖得也大
static func of(owner_node: Node, sprites: Array, mover: Node3D, height: float = 1.7) -> HitReact:
	var r: HitReact = owner_node.get_node_or_null(^"HitReact") as HitReact
	if r == null:
		r = HitReact.new()
		r.name = "HitReact"
		r.process_priority = 900
		r.set_process(false)
		owner_node.add_child(r)
	r._sprites = sprites
	r._mover = mover
	r._size = pow(maxf(height, 0.6) / 1.7, 0.6)
	r._lean_scale = clampf(2.2 / maxf(height, 0.6), 0.32, 1.0)
	return r


func hit(dir: Vector3, tier: int, accent: Color = Color.WHITE, base: Color = Color.WHITE) -> void:
	if not is_instance_valid(_mover) or not _mover.is_inside_tree():
		return
	var now: int = Time.get_ticks_msec()
	var busy: bool = is_processing() and now - _t0 < 90 and tier <= _tier
	_heat = maxf(0.0, _heat - float(now - _last_flash) * 0.0016) + 1.0
	_last_flash = now
	# 被机枪一样连着打时，闪光逐次变淡，免得一直白着看不清人
	_flash_a = clampf(1.15 - _heat * 0.17, 0.35, 0.95) if tier < 2 else 0.96
	if _size > 1.25: # 大块头整个刷白会晃眼，淡一点
		_flash_a *= 0.55 if tier < 2 else 0.8
	_col2 = accent
	if busy:
		return
	_t0 = now
	_tier = clampi(tier, 0, 3)
	_dir = Vector3(dir.x, 0.0, dir.z).normalized() if Vector2(dir.x, dir.z).length_squared() > 0.0001 else Vector3.RIGHT
	var cam: Camera3D = get_viewport().get_camera_3d()
	var sx: float = _dir.dot(cam.global_basis.x) if cam != null else _dir.x
	_lean_sign = signf(sx) * clampf(absf(sx) * 1.5, 0.35, 1.0) if absf(sx) > 0.05 else (0.35 if randf() < 0.5 else -0.35)
	while _mats.size() < _sprites.size():
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.render_priority = 12
		_mats.append(m)
	for i: int in range(_sprites.size()):
		var sp: Sprite3D = _sprites[i] as Sprite3D
		if not is_instance_valid(sp):
			continue
		_mats[i].set_shader_parameter("col", Color(base, _flash_a))
		_mats[i].set_shader_parameter("tex", sp.texture)
		sp.material_overlay = _mats[i]
	set_meta("base", base)
	set_process(true)
	_process(0.0)


func _process(_delta: float) -> void:
	if not is_instance_valid(_mover) or not _mover.is_inside_tree():
		_end()
		return
	var t: float = float(Time.get_ticks_msec() - _t0) / 1000.0
	var dur: float = TIME[_tier]
	if t >= dur:
		_end()
		return
	# 1. 剪影
	var hold: float = HOLD[_tier]
	var a: float = 1.0 if t < hold else clampf(1.0 - (t - hold) / 0.07, 0.0, 1.0)
	var c: Color = get_meta("base")
	if _tier >= 2 and t > hold * 0.45:
		c = _col2
	for i: int in range(mini(_sprites.size(), _mats.size())):
		var sp: Sprite3D = _sprites[i] as Sprite3D
		if not is_instance_valid(sp):
			continue
		if a <= 0.0:
			sp.material_overlay = null
		else:
			_mats[i].set_shader_parameter("tex", sp.texture)
			_mats[i].set_shader_parameter("col", Color(c, a * _flash_a * sp.modulate.a))
	# 2. 抖：每 20 毫秒换一次边，第一下就在最远处
	_undo()
	var k: float = 1.0 - t / dur
	var flip: float = 1.0 if int(t * 1000.0 / 20.0) % 2 == 0 else -0.6
	var world_shift: Vector3 = _dir * (SHAKE[_tier] * _size * k * k * flip)
	var parent: Node3D = _mover.get_parent() as Node3D
	_add_pos = parent.global_basis.inverse() * world_shift if parent != null else world_shift
	# 3. 仰：第一帧就仰到底，定格时不动，然后带一点回弹地站直
	var u: float = clampf((t - hold) / maxf(dur - hold, 0.01), 0.0, 1.0)
	var spring: float = (1.0 - u) * cos(u * PI * 1.35)
	_add_rot = -_lean_sign * deg_to_rad(LEAN[_tier]) * _lean_scale * spring
	_face_camera()
	_mover.position += _add_pos
	_mover.rotation.z += _add_rot
	_wrote_pos = _mover.position
	_wrote_rot = _mover.rotation.z


## 上一帧加的量，只有别人没重新摆过位置时才减回来
func _undo() -> void:
	# 要一个轴一个轴地看：有的动画每帧只重摆高度，左右前后还留着我们加的量
	if _wrote_pos != Vector3.INF:
		for i: int in range(3):
			if is_equal_approx(_mover.position[i], _wrote_pos[i]):
				_mover.position[i] -= _add_pos[i]
	if _wrote_rot != INF and is_equal_approx(_mover.rotation.z, _wrote_rot):
		_mover.rotation.z -= _add_rot
	_wrote_pos = Vector3.INF
	_wrote_rot = INF


func _face_camera() -> void:
	if not (_mover is Sprite3D):
		return
	var sp: Sprite3D = _mover as Sprite3D
	if sp.billboard != BaseMaterial3D.BILLBOARD_DISABLED:
		_boards[sp] = [sp.billboard, sp.rotation]
		sp.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	if _boards.has(sp):
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam != null:
			sp.global_rotation = Vector3(0.0, cam.global_rotation.y, 0.0)


func _end() -> void:
	set_process(false)
	if is_instance_valid(_mover):
		_undo()
	for sp_v: Variant in _sprites:
		if is_instance_valid(sp_v):
			(sp_v as Sprite3D).material_overlay = null
	for sp_v: Variant in _boards:
		if is_instance_valid(sp_v):
			(sp_v as Sprite3D).billboard = _boards[sp_v][0]
			(sp_v as Sprite3D).rotation = _boards[sp_v][1]
	_boards.clear()
