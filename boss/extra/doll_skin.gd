class_name DollSkin
extends Node3D
## 给贴图 Boss 套一层立体皮：挂在它的 Sprite3D 下面。贴图换到有模型的那张就显示模型，换到别的表情还用贴图。
## 位置、翻滚、压扁都跟着贴图走，原来的代码一行不用动。

var _sp: Sprite3D
var _map: Dictionary = {} # 贴图路径结尾 → 模型
var _dolls: Dictionary = {}
var _last: Vector3 = Vector3.INF
var _speed: float = 0.0


var _act: String = "" # 一直摆这个姿势；空 = 站着或走
var _tint: float = 0.0 # 按贴图的颜色染多深（分身用）


static func wrap(sp: Sprite3D, map: Dictionary, act: String = "", tint: float = 0.0) -> void:
	if not BossRig.enabled() or sp == null:
		return
	var s := DollSkin.new()
	s._sp = sp
	s._map = map
	s._act = act
	s._tint = tint
	sp.add_child(s)


func _process(delta: float) -> void:
	var on: String = ""
	if _sp.texture != null:
		for k: String in _map:
			if _sp.texture.resource_path.ends_with(k):
				on = _map[k]
	_sp.layers = 0 if on != "" else 1
	for k: String in _dolls:
		(_dolls[k] as Node3D).visible = k == on
	if on == "" or not is_visible_in_tree():
		return
	var h: float = float(_sp.texture.get_height()) * _sp.pixel_size
	if not _dolls.has(on):
		if not ResourceLoader.exists(on):
			_map.clear()
			return
		var d0 := BossDoll.new()
		add_child(d0)
		if on.ends_with("claw.glb"): # 从天上按下来的爪子：多仰一点，不然只看得见断口
			d0.tip = 0.55
		d0.setup(load(on) as PackedScene, h, 0.0)
		_dolls[on] = d0
	var d: BossDoll = _dolls[on]
	position = Vector3(0.0, _sp.offset.y * _sp.pixel_size - (h * 0.5 if _sp.centered else 0.0), 0.0)
	var at: Vector3 = global_position
	var mv: Vector3 = at - _last if _last != Vector3.INF else Vector3.ZERO
	_last = at
	mv.y = 0.0
	_speed = lerpf(_speed, minf(mv.length() / maxf(delta, 0.001), 8.0), 0.2)
	var pl: Node3D = get_tree().get_first_node_in_group(&"player") as Node3D
	var face: float = atan2(pl.global_position.x - at.x, pl.global_position.z - at.z) if is_instance_valid(pl) else 0.0
	d.play(_act if _act != "" else ("run" if _speed > 0.6 else "idle"))
	d.tick(minf(delta, 0.05), _speed, face)
	var ov: ShaderMaterial = _sp.material_overlay as ShaderMaterial
	var fl: Color = Color(1, 1, 1, 0)
	if ov != null and ov.get_shader_parameter("col") is Color:
		fl = ov.get_shader_parameter("col")
	if _tint > 0.0:
		fl = Color(_sp.modulate, _tint * 2.5)
	d.place(0.0, fl, _sp.modulate.a, false, pl.global_position + Vector3.UP * 0.8 if is_instance_valid(pl) else Vector3.ZERO)
