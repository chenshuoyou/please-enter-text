class_name SlashArc
extends MeshInstance3D
## 主角挥击的刀光。常驻一个节点反复用，每帧只改参数，不新建东西。
## 弧面是立体的：从肩上劈到脚边，中间拱起来。不同武器的粗细、高低、边缘不一样（SHAPE）。

# 高低差、拱起、厚度、外沿抖动、锯齿、风纹密度、发丝线、刀头烫球、半径倍数
const SHAPE := {
	"bat": [0.30, 0.22, 0.95, 0.05, 0.0, 13.0, 0.0, 0.0, 1.0], "sledgehammer": [1.35, 0.42, 1.25, 0.10, 0.0, 8.0, 0.0, 0.0, 1.0],
	"katana": [0.46, 0.08, 0.40, 0.0, 0.0, 30.0, 1.0, 0.0, 1.14], "pan": [0.18, 0.55, 1.10, 0.0, 0.0, 10.0, 0.0, 0.0, 0.96],
	"fish": [0.26, 0.24, 0.90, 0.42, 0.0, 9.0, 0.0, 0.0, 1.0], "flail": [0.08, 0.16, 0.46, 0.04, 0.0, 22.0, 0.0, 1.0, 1.04], "chainsaw": [0.10, 0.10, 0.62, 0.04, 1.0, 16.0, 0.0, 0.0, 1.0],
}
const KEYS: PackedStringArray = ["tilt", "bow", "thick", "rough", "teeth", "lines", "hair", "ball"]

const TINT := {"katana": "storm", "fish": "jade", "flail": "dusk"} # 其余是火；进化武器一律金
const SHADER: Shader = preload("res://fx/slash_arc.gdshader")
const HALF_ANGLE := {"slash_light": 1.22, "slash_heavy": 1.48, "slash_spin": PI * 0.98}
const INNER := 0.34 # 内半径占外半径的比例

static var _mesh_cache: Dictionary = {}

var _mat: ShaderMaterial
var _last_p: float = 1.0
var _wide: float = 1.0
var palette: String = "" # 空 = 看武器


func _init() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.render_priority = 6
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


## p：0→1 的进度；radius：外半径（米）；sweep：+1/-1 左右挥；yaw：瞄准方向
func update_arc(kind: String, p: float, radius: float, yaw: float, sweep: float, gold: bool, weapon: String = "bat") -> void:
	visible = true
	mesh = _get_mesh(kind)
	if p < _last_p: # 新的一挥
		_mat.set_shader_parameter("seed", randf() * 50.0)
		var s: Array = SHAPE.get(weapon, SHAPE["bat"])
		for i: int in range(KEYS.size()):
			_mat.set_shader_parameter(KEYS[i], s[i])
		_wide = float(s[8])
		_mat.set_shader_parameter("mode", HeroFx.mode())
		_mat.set_shader_parameter("heavy", 0.0 if kind == "slash_light" else 1.0)
		_mat.set_shader_parameter("pal", HeroFx.pal("gold" if gold else (palette if not palette.is_empty() else String(TINT.get(weapon, "fire")))))
	_last_p = p
	_mat.set_shader_parameter("progress", p)
	var r: float = radius * _wide * lerpf(0.88, 1.06, 1.0 - pow(1.0 - p, 3.0))
	scale = Vector3(r * (1.0 if sweep >= 0.0 else -1.0), r, r)
	position = Vector3(0.0, 0.76, 0.0)
	rotation = Vector3(0.0, yaw, 0.0)


## 换颜色；chalk = 1 时带粉笔颗粒
func tint(main: Color, edge: Color, chalk: float = 0.0) -> void:
	_mat.set_shader_parameter("pal", PackedColorArray([main.darkened(0.75), main.darkened(0.4), main, main.lerp(edge, 0.45), edge, edge]))
	_mat.set_shader_parameter("chalk", chalk)
	_mat.set_shader_parameter("glow", 1.0 if chalk > 0.0 else 1.15)


static func _get_mesh(kind: String) -> ArrayMesh:
	if _mesh_cache.has(kind):
		return _mesh_cache[kind] as ArrayMesh
	var half: float = float(HALF_ANGLE.get(kind, 1.22))
	var segs: int = 40 if kind == "slash_spin" else 26
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(segs):
		for c: Array in [[0, 0], [1, 0], [1, 1], [1, 1], [0, 1], [0, 0]]:
			var t: float = float(i + int(c[0])) / float(segs)
			var a: float = lerpf(half, -half, t)
			var r: float = lerpf(INNER, 1.0, float(c[1]))
			st.set_uv(Vector2(t, float(c[1])))
			st.add_vertex(Vector3(-sin(a) * r, 0.0, -cos(a) * r))
	var m: ArrayMesh = st.commit()
	_mesh_cache[kind] = m
	return m
