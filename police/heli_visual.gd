class_name HeliVisual
extends TankVisual
## 警用直升机外观：纯代码低多边形，和装甲车同一套蓝白配色。本地 +Z 为机头，原点在机舱中心。
## transport=true 是吊机甲的运输型：没有武器挂架，肚子下面多一个绞盘。

const BLADES := 4
const DISC := "shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 旋翼转起来的残影：四道淡扇影，边上一圈黄
uniform float fade = 1.0;
void fragment() {
	vec2 q = (UV - 0.5) * 2.0; float r = length(q);
	float a = fract((atan(q.y, q.x) / 6.2832 + 0.5) * 4.0 - TIME * 1.7);
	float k = step(r, 1.0) * step(0.12, r);
	float sweep = step(0.35, a) * 0.10 + step(0.62, a) * 0.12 + step(0.84, a) * 0.16;
	float rim = step(0.955, r) * 0.55;
	ALBEDO = mix(vec3(0.09, 0.10, 0.14), vec3(0.95, 0.76, 0.20), step(0.955, r));
	ALPHA = k * max(sweep, rim) * fade;
}"
static var _disc_shader: Shader = null

var transport: bool = false
var main_rotor: Node3D
var tail_rotor: Node3D
var muzzle: Node3D
var lamp: Node3D # 机腹探照灯座，会自己转向照的地方

var _disc: MeshInstance3D
var _blades: Array[Node3D] = [] # 一片桨一个节点，坠毁时能掉


func build() -> void:
	_mat("navy", NAVY, 0.25, 0.5, true)
	_mat("navy_dark", NAVY_DARK, 0.25, 0.55, true)
	_mat("plate", PLATE, 0.35, 0.42, true)
	_mat("white", WHITE, 0.1, 0.5, true)
	_mat("steel", STEEL, 0.6, 0.35)
	_mat("hazard", HAZARD, 0.1, 0.5, true)
	_mat("dark", DARK, 0.1, 0.8)
	_mat("lamp", Palette.CAR_HEADLIGHT, 0.0, 0.3)
	_glow(_mats["lamp"], Palette.CAR_HEADLIGHT, 2.6)
	_mat("glass", Color("#6fc3e6"), 0.1, 0.15)
	_glow(_mats["glass"], Color("#3f9cc9"), 0.35)
	siren_red = _mat("red", Palette.SIREN_RED, 0.0, 0.3)
	siren_blue = _mat("blue", Palette.SIREN_BLUE, 0.0, 0.3)
	_glow(siren_red, Palette.SIREN_RED, 3.2)
	_glow(siren_blue, Palette.SIREN_BLUE, 3.2)
	_build_cabin()
	_build_tail()
	_build_skids()
	if transport:
		_build_winch()
	else:
		_build_arms()
	_flush(self)
	for s: float in [-1.0, 1.0]:
		_decal("警", self, Vector3(s * 0.90, 0.10, -0.62), Vector3(0, s * PI * 0.5, 0), 92, WHITE)
	_build_rotors()
	_build_lamp()


func _process(_delta: float) -> void:
	pass


## 机身的一圈截面：上窄下宽的八边形
func _ring(w: float, top: float, bottom: float, z: float, cut: float = 0.3, lean: float = 0.72) -> PackedVector3Array:
	var h: float = top - bottom
	return PackedVector3Array([
		Vector3(-w * lean + w * cut, top, z), Vector3(w * lean - w * cut, top, z),
		Vector3(w * lean, top - h * cut * 0.5, z), Vector3(w, bottom + h * 0.45, z),
		Vector3(w * 0.92, bottom + h * 0.18, z), Vector3(w * 0.55, bottom, z),
		Vector3(-w * 0.55, bottom, z), Vector3(-w * 0.92, bottom + h * 0.18, z),
		Vector3(-w, bottom + h * 0.45, z), Vector3(-w * lean, top - h * cut * 0.5, z)])


func _build_cabin() -> void:
	# 机舱：从机头到尾部五段，肚子圆、后背收
	_loft("navy", _ring(0.86, 0.72, -0.56, 0.62), _ring(0.88, 0.76, -0.56, -0.70))
	_loft("navy", _ring(0.88, 0.76, -0.56, -0.70), _ring(0.52, 0.66, -0.16, -1.62))
	# 机头：下半截蓝，上半截是大玻璃
	_loft("navy", _ring(0.86, 0.10, -0.56, 0.62, 0.1, 0.98), _ring(0.66, 0.02, -0.52, 1.36, 0.1, 0.96))
	_loft("navy_dark", _ring(0.66, 0.02, -0.52, 1.36, 0.1, 0.96), _ring(0.30, -0.10, -0.38, 1.86, 0.1, 0.9))
	_loft("glass", _ring(0.83, 0.70, 0.08, 0.64), _ring(0.70, 0.50, 0.0, 1.22))
	_loft("glass", _ring(0.70, 0.50, 0.0, 1.22), _ring(0.44, 0.10, -0.06, 1.72))
	# 玻璃的窗框：正中一根、两侧各一根、顶上一圈
	var tilt := Basis(Vector3.RIGHT, 0.60)
	_box("navy_dark", Vector3(0.09, 0.07, 1.30), Vector3(0, 0.45, 1.17), tilt, 0.02)
	for s: float in [-1.0, 1.0]:
		_box("navy_dark", Vector3(0.07, 0.62, 0.08), Vector3(s * 0.75, 0.32, 0.98), Basis(Vector3.BACK, s * 0.34), 0.0)
		# 舱门：一块浅色板 + 一扇窗 + 把手
		_box("plate", Vector3(0.06, 0.74, 0.86), Vector3(s * 0.855, 0.02, 0.10), Basis(Vector3.BACK, s * 0.10), 0.02)
		_box("glass", Vector3(0.07, 0.34, 0.60), Vector3(s * 0.845, 0.24, 0.10), Basis(Vector3.BACK, s * 0.30), 0.0)
		_box("dark", Vector3(0.05, 0.05, 0.20), Vector3(s * 0.905, -0.14, -0.16), Basis.IDENTITY, 0.0)
		# 白色腰线，一直拉到尾部
		_box("white", Vector3(0.05, 0.13, 1.56), Vector3(s * 0.875, -0.36, 0.0), Basis(Vector3.BACK, s * -0.16), 0.0)
		# 两侧进气口和排气管
		_box("navy_dark", Vector3(0.42, 0.34, 0.92), Vector3(s * 0.40, 0.88, -0.22), Basis(Vector3.BACK, s * -0.14), 0.09)
		_box("dark", Vector3(0.30, 0.22, 0.06), Vector3(s * 0.40, 0.88, 0.25), Basis(Vector3.BACK, s * -0.14), 0.0)
		_cyl("steel", 0.13, 0.15, 0.36, Vector3(s * 0.46, 0.88, -0.82), Basis(Vector3.UP, s * -0.35) * Basis(Vector3.RIGHT, -PI * 0.5), 8)
		_cyl("dark", 0.09, 0.09, 0.03, Vector3(s * 0.52, 0.88, -1.0), Basis(Vector3.UP, s * -0.35) * Basis(Vector3.RIGHT, -PI * 0.5), 8)
	# 主减速箱 + 桨毂座：俯视时正中间最显眼的一块
	_loft("plate", _octa(0.30, 0.52, 0.14, 0.74), _octa(0.22, 0.36, 0.10, 1.06))
	_cyl("dark", 0.10, 0.13, 0.26, Vector3(0, 1.14, 0), Basis.IDENTITY, 8)
	# 后背白板，俯视时看得见「警」
	_box("white", Vector3(0.52, 0.05, 0.60), Vector3(0, 0.77, -0.98), Basis(Vector3.RIGHT, -0.10), 0.0)
	# 警灯：横在后背上
	_box("dark", Vector3(0.96, 0.07, 0.20), Vector3(0, 0.80, 0.50), Basis.IDENTITY, 0.02)
	_box("red", Vector3(0.40, 0.14, 0.17), Vector3(-0.25, 0.88, 0.50), Basis.IDENTITY, 0.04)
	_box("blue", Vector3(0.40, 0.14, 0.17), Vector3(0.25, 0.88, 0.50), Basis.IDENTITY, 0.04)
	_decal("警", self, Vector3(0, 0.845, -0.96), Vector3(-PI * 0.5 - 0.10, 0, 0), 70, NAVY_DARK)


func _build_tail() -> void:
	# 尾梁越往后越细，套两道白环
	_loft("navy", _ring(0.42, 0.62, 0.02, -1.55, 0.3, 0.8), _ring(0.17, 0.56, 0.26, -3.60, 0.3, 0.8))
	_loft("white", _ring(0.30, 0.61, 0.12, -2.44, 0.3, 0.84), _ring(0.27, 0.60, 0.145, -2.66, 0.3, 0.84))
	_loft("hazard", _ring(0.205, 0.58, 0.225, -3.28, 0.3, 0.84), _ring(0.19, 0.575, 0.245, -3.42, 0.3, 0.84))
	# 平尾 + 两片小端板
	_loft("navy_dark", _wing(0.92, -2.72, -3.16, 0.40), _wing(0.92, -2.74, -3.13, 0.46))
	for s: float in [-1.0, 1.0]:
		_box("white", Vector3(0.05, 0.42, 0.46), Vector3(s * 0.92, 0.45, -2.96), Basis(Vector3.RIGHT, -0.2), 0.02)
	# 垂尾：后掠的一大片，上白下蓝
	_loft("navy", _fin(0.07, 0.36, -3.30, -3.98), _fin(0.06, 0.92, -3.66, -4.16))
	_loft("white", _fin(0.06, 0.92, -3.66, -4.16), _fin(0.045, 1.34, -3.94, -4.30))
	_loft("navy_dark", _fin(0.05, 0.34, -3.50, -3.94), _fin(0.04, -0.12, -3.80, -4.02))
	# 尾桨护圈
	for i: int in 12:
		var a: float = TAU * i / 12.0
		_box("dark", Vector3(0.09, 0.07, 0.34), Vector3(0.20, 0.66 + sin(a) * 0.62, -3.96 + cos(a) * 0.62), Basis(Vector3.RIGHT, -a + PI * 0.5), 0.0)


func _wing(hx: float, z0: float, z1: float, y: float) -> PackedVector3Array:
	return PackedVector3Array([Vector3(-hx, y, z0 - 0.16), Vector3(0, y, z0), Vector3(hx, y, z0 - 0.16), Vector3(hx, y, z1), Vector3(-hx, y, z1)])


func _fin(hx: float, y: float, z0: float, z1: float) -> PackedVector3Array:
	return PackedVector3Array([Vector3(-hx, y, z0), Vector3(hx, y, z0), Vector3(hx, y, z1), Vector3(-hx, y, z1)])


func _build_skids() -> void:
	var along := Basis(Vector3.RIGHT, PI * 0.5)
	for s: float in [-1.0, 1.0]:
		_cyl("steel", 0.065, 0.065, 2.30, Vector3(s * 0.86, -1.02, 0.02), along, 8)
		_cyl("steel", 0.05, 0.065, 0.46, Vector3(s * 0.86, -0.91, 1.32), Basis(Vector3.RIGHT, PI * 0.5 - 0.52), 8)
		for z: float in [0.72, -0.62]:
			_cyl("dark", 0.05, 0.06, 0.62, Vector3(s * 0.70, -0.76, z), Basis(Vector3.BACK, s * 0.58), 6)
		_box("hazard", Vector3(0.15, 0.03, 0.70), Vector3(s * 0.86, -0.95, 0.05), Basis.IDENTITY, 0.0)


func _build_arms() -> void:
	# 两侧短翼 + 火箭巢，机头下一挺转管机枪
	for s: float in [-1.0, 1.0]:
		_box("navy_dark", Vector3(0.62, 0.08, 0.40), Vector3(s * 1.10, -0.26, -0.26), Basis(Vector3.BACK, s * -0.14), 0.02)
		var along := Basis(Vector3.RIGHT, PI * 0.5)
		_cyl("plate", 0.20, 0.20, 0.86, Vector3(s * 1.36, -0.40, -0.20), along, 10)
		_cyl("white", 0.205, 0.205, 0.10, Vector3(s * 1.36, -0.40, 0.04), along, 10)
		_cyl("dark", 0.17, 0.17, 0.03, Vector3(s * 1.36, -0.40, 0.245), along, 10)
		for k: int in 4:
			var a: float = TAU * k / 4.0 + 0.4
			_cyl("hazard", 0.045, 0.045, 0.05, Vector3(s * 1.36 + cos(a) * 0.09, -0.40 + sin(a) * 0.09, 0.26), along, 6)
	_cyl("dark", 0.20, 0.16, 0.18, Vector3(0, -0.58, 1.22), Basis.IDENTITY, 10)
	for k: int in 3:
		var a: float = TAU * k / 3.0
		_cyl("steel", 0.035, 0.035, 0.80, Vector3(cos(a) * 0.055, -0.66 + sin(a) * 0.055, 1.62), Basis(Vector3.RIGHT, PI * 0.5), 6)
	_cyl("dark", 0.10, 0.10, 0.07, Vector3(0, -0.66, 1.88), Basis(Vector3.RIGHT, PI * 0.5), 8)
	muzzle = Node3D.new()
	muzzle.position = Vector3(0, -0.66, 2.05)
	add_child(muzzle)


func _build_winch() -> void:
	_box("plate", Vector3(0.70, 0.20, 0.90), Vector3(0, -0.62, 0.0), Basis.IDENTITY, 0.05)
	_cyl("hazard", 0.20, 0.20, 0.56, Vector3(0, -0.74, 0.0), Basis(Vector3.BACK, PI * 0.5), 10)
	_cyl("dark", 0.24, 0.24, 0.08, Vector3(-0.30, -0.74, 0.0), Basis(Vector3.BACK, PI * 0.5), 10)
	_cyl("dark", 0.24, 0.24, 0.08, Vector3(0.30, -0.74, 0.0), Basis(Vector3.BACK, PI * 0.5), 10)


func _build_rotors() -> void:
	main_rotor = Node3D.new()
	main_rotor.position = Vector3(0, 1.24, 0)
	add_child(main_rotor)
	_cyl("steel", 0.13, 0.22, 0.16, Vector3.ZERO, Basis.IDENTITY, 8)
	_flush(main_rotor)
	for i: int in BLADES:
		var holder := Node3D.new()
		holder.rotation.y = TAU * i / BLADES
		main_rotor.add_child(holder)
		_box("steel", Vector3(0.12, 0.08, 0.34), Vector3(0, 0, 0.30), Basis.IDENTITY, 0.0)
		_loft("dark", PackedVector3Array([Vector3(-0.10, -0.02, 0.45), Vector3(0.16, -0.02, 0.45), Vector3(0.12, 0.02, 2.44), Vector3(-0.12, 0.02, 2.44)]), PackedVector3Array([Vector3(-0.10, 0.03, 0.45), Vector3(0.16, 0.03, 0.45), Vector3(0.12, 0.07, 2.44), Vector3(-0.12, 0.07, 2.44)]))
		_box("hazard", Vector3(0.25, 0.07, 0.26), Vector3(0, 0.045, 2.40), Basis.IDENTITY, 0.0)
		_flush(holder)
		_blades.append(holder)
	if _disc_shader == null:
		_disc_shader = Shader.new()
		_disc_shader.code = DISC
	var m := ShaderMaterial.new()
	m.shader = _disc_shader
	m.render_priority = 2
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE * 5.1
	_disc = MeshInstance3D.new()
	_disc.mesh = pm
	_disc.material_override = m
	_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_disc.position = Vector3(0, 1.30, 0)
	add_child(_disc)
	tail_rotor = Node3D.new()
	tail_rotor.position = Vector3(0.20, 0.66, -3.96)
	add_child(tail_rotor)
	_cyl("steel", 0.07, 0.07, 0.10, Vector3.ZERO, Basis(Vector3.BACK, PI * 0.5), 8)
	for i: int in 4:
		var b := Basis(Vector3.RIGHT, TAU * i / 4.0)
		_box("dark", Vector3(0.03, 0.50, 0.10), b * Vector3(0, 0.30, 0), b, 0.0)
	_flush(tail_rotor)


func _build_lamp() -> void:
	lamp = Node3D.new()
	lamp.position = Vector3(0, -0.64, 0.62)
	add_child(lamp)
	_cyl("dark", 0.14, 0.14, 0.12, Vector3(0, 0.05, 0), Basis.IDENTITY, 8)
	_cyl("plate", 0.16, 0.24, 0.30, Vector3(0, 0, 0.12), Basis(Vector3.RIGHT, -PI * 0.5), 10)
	_cyl("lamp", 0.20, 0.20, 0.03, Vector3(0, 0, 0.28), Basis(Vector3.RIGHT, PI * 0.5), 10)
	_flush(lamp)


## 每帧：转桨、转探照灯
func spin(delta: float, speed: float = 1.0) -> void:
	main_rotor.rotation.y += delta * 26.0 * speed
	tail_rotor.rotation.x += delta * 34.0
	(_disc.material_override as ShaderMaterial).set_shader_parameter("fade", clampf(speed, 0.0, 1.0))


func aim_lamp(at: Vector3) -> void:
	if lamp.global_position.distance_to(at) > 0.5:
		lamp.look_at(at, global_basis.z, true)


## 摔成残骸：桨不转了，掉两片
func wreck() -> void:
	_disc.visible = false
	for i: int in [1, 2]:
		_blades[i].visible = false
	_blades[3].rotation.z = 0.5
