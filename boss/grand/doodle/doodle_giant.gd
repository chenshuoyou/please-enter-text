class_name DoodleGiant
extends Node3D
## 变成巨人以后的大魔王：一张比纸还大的脸从画框后面探上来，两只大手按在纸上。
## 只管长相和动作，什么时候拍、拍哪里由 DoodleBoss 决定。

const CUT: Shader = preload("res://boss/grand/doodle/crayon_cut.gdshader")
const DIR := "res://boss/art_boss/doodle/"
const FACE_W := 12.8
const BACK := Vector3(0.0, 0.62, -14.2) # 脸的下沿：正好被上面那条画框挡住

var hands: Array[Hand] = []
var hx: float = 0.0
var rise: float = 0.0 # 0 藏在画框后面，1 全露出来
var slump: float = 0.0 # 1 = 累趴在纸上
var flash: float = 0.0
var shake: float = 0.0
var watch: bool = true # 脸跟着主角左右挪
var shrink: float = 1.0
var _face: MeshInstance3D
var _face_name: String = ""
var _t: float = 0.0


## 一块贴着蜡笔画的板。flat = 平铺在纸上（图的上边朝画面里面）
static func board(tex: Texture2D, width: float, priority: int, flat: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	var asp: float = float(tex.get_width()) / float(tex.get_height())
	q.size = Vector2(width, width / asp)
	if flat:
		q.orientation = PlaneMesh.FACE_Y
	mi.mesh = q
	var m := ShaderMaterial.new()
	m.shader = CUT
	m.render_priority = priority
	m.set_shader_parameter("tex", tex)
	m.set_shader_parameter("aspect", asp)
	m.set_shader_parameter("fade", 1.0)
	m.set_shader_parameter("draw", 1.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func put(mi: MeshInstance3D, key: String, v: Variant) -> void:
	(mi.material_override as ShaderMaterial).set_shader_parameter(key, v)


func _ready() -> void:
	_face = board(load(DIR + "big_a.png"), FACE_W, -60)
	# 画框外面的房子不许挡脸：不比深度，靠渲染次序压在世界上面、压在人物下面
	var sh: Shader = Shader.new()
	sh.code = CUT.code.replace("depth_draw_never", "depth_draw_never, depth_test_disabled")
	(_face.material_override as ShaderMaterial).shader = sh
	add_child(_face)
	set_face("big_a")
	for s: float in [-1.0, 1.0]:
		var h := Hand.new()
		h.side = s
		h.giant = self
		add_child(h)
		hands.append(h)
	_place()


func set_face(id: String) -> void:
	if id == _face_name:
		return
	_face_name = id
	var tex: Texture2D = load(DIR + id + ".png")
	var asp: float = float(tex.get_width()) / float(tex.get_height())
	var q: QuadMesh = _face.mesh
	q.size = Vector2(FACE_W, FACE_W / asp)
	q.center_offset = Vector3(0.0, FACE_W / asp * 0.5, 0.0)
	put(_face, "tex", tex)
	put(_face, "aspect", asp)
	shake = maxf(shake, 0.5)


## 能打到的地方：脸的下半截，还有按在纸上的手
func circles() -> Array:
	var out: Array = []
	var z: float = lerpf(-12.7, -10.6, slump)
	for dx: float in [-3.6, 0.0, 3.6]:
		out.append({"center": Vector3(hx + dx, 0.0, z), "radius": 2.3})
	for h: Hand in hands:
		if h.h < 1.2:
			out.append({"center": Vector3(h.at.x, 0.0, h.at.z), "radius": 2.4})
	return out


func eye(side: float) -> Vector3:
	return Vector3(hx + side * 2.5, 0.0, -13.0)


func free_hands() -> void:
	for h: Hand in hands:
		h.back()


func _process(delta: float) -> void:
	_t += delta
	flash = move_toward(flash, 0.0, delta * 5.0)
	shake = move_toward(shake, 0.0, delta * 1.8)
	put(_face, "flash", Color(1.0, 0.97, 0.9, flash * 0.16))
	_place()


func _place() -> void:
	var bob: float = sin(_t * 1.7) * 0.10 * (1.0 - slump)
	var j := Vector3(sin(_t * 71.0), cos(_t * 57.0), 0.0) * 0.35 * shake
	_face.position = Vector3(hx, BACK.y + (rise - 1.0) * 11.0 + bob - slump * 0.6, BACK.z + slump * 3.4) + j
	_face.rotation = Vector3(deg_to_rad(lerpf(-20.0, -44.0, slump)), 0.0, sin(_t * 0.9) * 0.02 + slump * 0.07)
	_face.scale = Vector3.ONE * maxf(shrink, 0.01) * Vector3(1.0 + shake * 0.05, 1.0 - shake * 0.06, 1.0)
	_face.visible = rise > 0.02


class Hand extends Node3D:
	var giant: DoodleGiant
	var side: float = 1.0
	var at := Vector3(0.0, 0.0, -30.0)
	var h: float = 0.0
	var free: bool = true # 没活干：搭在纸的上沿
	var out: bool = false # 已经伸出来了
	var see: float = 1.0
	var turn: float = 0.0 # 抹的时候横过来
	var _palm: MeshInstance3D
	var _fist: MeshInstance3D
	var _arm: MeshInstance3D
	var _shade: MeshInstance3D
	var _tw: Tween
	var _t: float = randf() * 9.0

	func _ready() -> void:
		_palm = DoodleGiant.board(load(DIR + "palm.png"), 6.6, -8, true)
		_fist = DoodleGiant.board(load(DIR + "fist.png"), 5.25, -8, true)
		_arm = DoodleGiant.board(load(DIR + "arm.png"), 1.0, -10)
		(_arm.mesh as QuadMesh).size = Vector2.ONE
		DoodleGiant.put(_arm, "tiled", true)
		var disc := CylinderMesh.new()
		disc.top_radius = 2.5
		disc.bottom_radius = 2.5
		disc.height = 0.01
		_shade = MeshInstance3D.new()
		_shade.mesh = disc
		_shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m: StandardMaterial3D = ExtraBossBase._flat(Color(0.12, 0.05, 0.16, 0.30), 1.0)
		m.render_priority = -12
		_shade.material_override = m
		for n: Node3D in [_shade, _arm, _palm, _fist]:
			n.top_level = true
			add_child(n)
		for mi: MeshInstance3D in [_palm, _fist, _arm]:
			DoodleGiant.put(mi, "flip", side < 0.0)
		use_fist(false)
		at = Vector3(side * 8.5, 0.0, -22.0)

	func use_fist(on: bool) -> void:
		_fist.set_meta("on", on)

	func rest() -> Vector3:
		return Vector3(giant.hx + side * 9.4, 0.0, -11.3 + giant.slump * 2.0)

	## 伸到 to、抬到 height 米高，用 sec 秒。slam = 越来越快地砸下去
	func go(to: Vector3, height: float, sec: float, slam: bool = false) -> void:
		free = false
		out = true
		if _tw != null:
			_tw.kill()
		_tw = create_tween().set_parallel(true)
		_tw.tween_property(self, "at", Vector3(to.x, 0.0, to.z), sec).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN if slam else Tween.EASE_OUT)
		_tw.tween_property(self, "h", height, sec).set_trans(Tween.TRANS_QUART if slam else Tween.TRANS_QUAD).set_ease(Tween.EASE_IN if slam else Tween.EASE_OUT)

	func back() -> void:
		if _tw != null:
			_tw.kill()
		free = true
		turn = 0.0
		use_fist(false)

	func _process(delta: float) -> void:
		_t += delta
		visible = out and giant.shrink > 0.5
		var fist: bool = bool(_fist.get_meta("on"))
		if free and out:
			at = at.lerp(rest(), 1.0 - exp(-5.0 * delta))
			h = lerpf(h, 0.35 + maxf(sin(_t * 2.1), 0.0) * 0.25, 1.0 - exp(-6.0 * delta))
		# 举在半空时变淡，别把底下的主角和预警盖住
		see = move_toward(see, 0.42 if h > 1.6 else 1.0, delta * 6.0)
		var shoulder := Vector3(giant.hx + side * 5.4, 1.2, -15.0)
		var p: Vector3 = at + Vector3.UP * (0.30 + h)
		var d := Vector3(shoulder.x - p.x, 0.0, shoulder.z - p.z)
		var a: float = atan2(-d.x, -d.z) * 0.75 + turn
		var mi: MeshInstance3D = _fist if fist else _palm
		_palm.visible = visible and not fist
		_fist.visible = visible and fist
		mi.global_transform = Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, 0.12), p)
		DoodleGiant.put(mi, "fade", see)
		DoodleGiant.put(mi, "flash", Color(1.0, 0.97, 0.9, giant.flash * 0.14))
		# 手臂：从手腕一直连到画框后面的肩膀
		var wrist: Vector3 = p + Basis(Vector3.UP, a) * Vector3(0.0, 0.0, -2.45)
		var v: Vector3 = shoulder - wrist
		var len: float = maxf(v.length(), 0.1)
		var y: Vector3 = v / len
		var x: Vector3 = y.cross(Vector3.UP).normalized()
		_arm.visible = visible
		_arm.global_transform = Transform3D(Basis(x * 2.85, y * len, x.cross(y)), (wrist + shoulder) * 0.5)
		DoodleGiant.put(_arm, "rep", maxf(len / 3.6, 0.05))
		DoodleGiant.put(_arm, "aspect", 0.8)
		DoodleGiant.put(_arm, "fade", see)
		_shade.visible = visible
		_shade.global_position = Vector3(at.x, 0.10, at.z)
		_shade.scale = Vector3.ONE * clampf(1.05 - h * 0.05, 0.6, 1.05)
