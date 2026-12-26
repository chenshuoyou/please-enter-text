class_name DangerZone
extends Node3D
## 全游戏共用的地面预警。只有一种长相：细线圈出范围，淡底色从里往外涨，涨满就打下来。
## 同时有好几块时自动分主次：最先落下、又在主角身边的那块最清楚，其余退成一圈淡线。
## 判定范围不归这里管，画多大由调用的招式给。

enum Shape { DISC, RECT, CONE, RING }
const SHADER: Shader = preload("res://boss/extra/warn_zone.gdshader")
const GROUP: StringName = &"danger_zones"
const NEXT_WINDOW: float = 0.3 # 落地时间差在这以内算同一波
const NEAR: float = 2.6 # 主角离边缘这么近就算跟自己有关

var mat: ShaderMaterial = null
var self_timed: bool = true # false = 进度由外面推（关底 Boss 自己计时）
var _dz_shape: int = Shape.DISC
var _dz_dur: float = 1.0
var _dz_age: float = 0.0
var _dz_radius: float = 1.0
var _dz_inner: float = 0.0
var _dz_half: float = 0.6
var _dz_rect := Vector2.ONE
var _dz_focus: float = 0.0
var _dz_center: bool = false # 长条以节点为中心，而不是从节点往前伸
static var _rank_frame: int = -1
static var _first: float = 0.0
static var _count: int = 0


## 朝向：节点自己的 +Z 是前方（和旧的预警节点一样），长条和扇形从原点往前伸
func make(shape: int, dims: Dictionary, sec: float, tint: Color) -> void:
	_dz_shape = shape
	_dz_dur = maxf(sec, 0.05)
	_dz_radius = float(dims.get("radius", 1.0))
	_dz_inner = float(dims.get("inner", 0.0))
	_dz_half = float(dims.get("half_angle", 0.6))
	var size := Vector2.ONE * _dz_radius * 2.0
	var at := Vector3.ZERO
	if shape == Shape.RECT:
		_dz_rect = Vector2(float(dims["width"]), float(dims["length"]))
		size = _dz_rect
		at.z = _dz_rect.y * 0.5
	size += Vector2.ONE * 0.2
	mat = ShaderMaterial.new()
	mat.shader = SHADER
	mat.render_priority = 2
	mat.set_shader_parameter("fade", 1.0) # 先设一次，后面的补间才找得到这个参数
	mat.set_shader_parameter("shape", shape)
	mat.set_shader_parameter("plane_size", size)
	mat.set_shader_parameter("rect_size", _dz_rect)
	mat.set_shader_parameter("radius", _dz_radius)
	mat.set_shader_parameter("inner", _dz_inner)
	mat.set_shader_parameter("half_angle", _dz_half)
	mat.set_shader_parameter("tint", tint)
	if dims.has("dots"): # 印刷版：给网点颜色就换成实色大色块
		mat.set_shader_parameter("ink", float(dims.get("ink", 1.0)))
		mat.set_shader_parameter("dots", dims["dots"])
	mat.set_shader_parameter("progress", 0.0)
	mat.set_shader_parameter("focus", 0.35)
	_dz_focus = 0.35
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = size
	mi.mesh = plane
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.position = at + Vector3.UP * 0.02
	mi.rotation.y = PI # 着色器里前方是 -Z
	add_to_group(GROUP)


func set_progress(k: float) -> void:
	_dz_age = _dz_dur * k
	mat.set_shader_parameter("progress", clampf(k, 0.0, 1.0))


func _left() -> float:
	return _dz_dur - _dz_age


func _process(delta: float) -> void:
	if mat == null:
		return
	if self_timed:
		set_progress((_dz_age + delta) / _dz_dur)
	var f: int = Engine.get_process_frames()
	if f != _rank_frame:
		_rank_frame = f
		_first = INF
		_count = 0
		for n: Node in get_tree().get_nodes_in_group(GROUP):
			var z: DangerZone = n as DangerZone
			if z != null and z._left() > 0.0:
				_count += 1
				_first = minf(_first, z._left())
	var want: float = 1.0
	if _count > 1:
		var near: bool = _is_near()
		var next: bool = _left() <= _first + NEXT_WINDOW
		want = 1.0 if near and next else (0.5 if near or next else 0.12)
	_dz_focus = move_toward(_dz_focus, want, delta * 5.0)
	mat.set_shader_parameter("focus", _dz_focus)


func _is_near() -> bool:
	var who: Node3D = get_tree().get_first_node_in_group(&"player") as Node3D
	if who == null:
		return true
	var l: Vector3 = to_local(who.global_position)
	var v := Vector2(l.x, l.z)
	match _dz_shape:
		Shape.RECT:
			if _dz_center:
				v.y += _dz_rect.y * 0.5
			return absf(v.x) <= _dz_rect.x * 0.5 + NEAR and v.y >= -NEAR and v.y <= _dz_rect.y + NEAR
		Shape.CONE:
			var r: float = v.length()
			return r <= _dz_radius + NEAR and (r < NEAR or absf(atan2(v.x, v.y)) <= _dz_half + NEAR / r)
		Shape.RING:
			return absf(v.length() - (_dz_radius + _dz_inner) * 0.5) <= (_dz_radius - _dz_inner) * 0.5 + NEAR
	return v.length() <= _dz_radius + NEAR
