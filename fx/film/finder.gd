class_name FilmFinder
extends Node3D
## 「别动」的取景框：四个直角一直跟着主角，越数越往里收，按下快门时合上

const PALE := Color("#efe8d2")
const DARK := Color("#14181c")
const HOT := Color("#ff3b2f")
var _c: Array[Node3D] = []
var _num: Label3D
var _word: Label3D
var _mats: Array[StandardMaterial3D] = []
var _open: float = 1.7
var _want: float = 1.7


func _init() -> void:
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var n := Node3D.new()
			add_child(n)
			n.set_meta("s", Vector2(sx, sz))
			_c.append(n)
			for pass_i: int in range(2): # 先垫一层深色，浅地图上也看得清
				var m := StandardMaterial3D.new()
				m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				m.albedo_color = DARK if pass_i == 0 else PALE
				m.render_priority = 4 + pass_i
				if pass_i == 1:
					_mats.append(m)
				var g: float = 0.10 if pass_i == 0 else 0.0
				for q: Array in [[Vector2(0.95 + g, 0.16 + g), Vector2(-sx * 0.395, 0.0)], [Vector2(0.16 + g, 0.95 + g), Vector2(0.0, -sz * 0.395)]]:
					var pm := PlaneMesh.new()
					pm.size = q[0]
					var mi := MeshInstance3D.new()
					mi.mesh = pm
					mi.material_override = m
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					mi.position = Vector3((q[1] as Vector2).x, 0.012 * pass_i, (q[1] as Vector2).y)
					n.add_child(mi)
	_num = ExtraBossBase._label("", PALE, DARK, 150, 0.0095)
	_num.outline_size = 34
	_num.position = Vector3(0, 0.6, 3.1)
	add_child(_num)
	_word = ExtraBossBase._label("别动", PALE, DARK, 110, 0.0095)
	_word.outline_size = 30
	_word.position = Vector3(0, 3.4, 0)
	add_child(_word)


## 数到几、框收多紧（1.7 松 → 1.0 正好框住人）
func count(text: String, size: float, hot: bool = false) -> void:
	_num.text = text
	_want = size
	_num.modulate = HOT if hot else PALE
	_word.modulate = HOT if hot else PALE
	for m: StandardMaterial3D in _mats:
		m.albedo_color = HOT if hot else PALE
	_num.scale = Vector3.ONE * 1.7
	var tw: Tween = _num.create_tween()
	tw.tween_property(_num, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func follow(at: Vector3, delta: float) -> void:
	global_position = Vector3(at.x, 0.11, at.z)
	_open = lerpf(_open, _want, 1.0 - exp(-16.0 * delta))
	for n: Node3D in _c:
		var s: Vector2 = n.get_meta("s")
		n.position = Vector3(s.x * 1.75 * _open, 0.0, s.y * 1.55 * _open)
