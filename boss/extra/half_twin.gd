class_name HalfTwin
extends CharacterBody3D
## 对半哥掰下来的另一半：自己会蹦、能挨打（伤害算在本体头上）、和本体夹击。

var boss: ExtraBossBase
var rig: BossRig
var spr: Sprite3D
var air: float = 0.0
var shown: bool = false
var _shadow: MeshInstance3D
var _mo: Dictionary = {}
var _last: Vector3
var _speed: float = 0.0


func setup(b: ExtraBossBase, model: PackedScene, art: Sprite3D) -> void:
	boss = b
	collision_mask = 0
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.95
	cap.height = 3.0
	col.shape = cap
	col.position.y = 1.5
	add_child(col)
	_shadow = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.02
	_shadow.mesh = disc
	_shadow.material_override = ExtraBossBase._flat(Color(0.05, 0.04, 0.06, 0.26), 1.0)
	_shadow.position.y = 0.05
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow)
	if model != null:
		rig = BossRig.new()
		add_child(rig)
		rig.setup(model, b.sprite_height, 0.0, "half")
		rig.set_param("cut", -1.0)
	else:
		spr = art
		add_child(art)
	hide_()


func show_at(p: Vector3, yaw: float) -> void:
	global_position = p
	_last = p
	visible = true
	shown = true
	collision_layer = 128
	add_to_group(&"maodie_boss")
	if rig != null:
		rig.yaw = yaw


func hide_() -> void:
	visible = false
	shown = false
	collision_layer = 0
	_mo = {}
	if is_in_group(&"maodie_boss"):
		remove_from_group(&"maodie_boss")


func is_defeated() -> bool:
	return not shown or not is_instance_valid(boss) or boss.is_defeated()


func is_invulnerable() -> bool:
	return not shown or not is_instance_valid(boss) or boss.is_invulnerable()


func get_hit_radius() -> float:
	return 1.0


func is_telegraphing_near(_pos: Vector3) -> bool:
	return false # 本体已经替它报过了


func take_damage(amount: int, hit_dir: Vector3, hit_pos: Vector3, label: String = "", heavy: bool = false) -> bool:
	if is_defeated():
		return false
	return bool(boss.call("twin_hit", self, amount, hit_dir, hit_pos, label, heavy))


func play(p: String) -> void:
	if rig != null:
		rig.play(p)


func go(to: Vector3, sec: float, h: float, cb: Callable = Callable()) -> void:
	_mo = {"from": global_position, "to": to, "t": 0.0, "dur": maxf(sec, 0.01), "h": h, "cb": cb}


func busy() -> bool:
	return not _mo.is_empty()


func tick(delta: float, look: Vector3, flash: Color, alpha: float) -> void:
	if not _mo.is_empty():
		_mo["t"] = float(_mo["t"]) + delta
		var k: float = clampf(float(_mo["t"]) / float(_mo["dur"]), 0.0, 1.0)
		global_position = (_mo["from"] as Vector3).lerp(_mo["to"], k)
		air = sin(k * PI) * float(_mo["h"])
		if k >= 1.0:
			var cb: Callable = _mo["cb"]
			_mo = {}
			air = 0.0
			if cb.is_valid():
				cb.call()
	var mv: Vector3 = global_position - _last
	_last = global_position
	mv.y = 0.0
	_speed = lerpf(_speed, minf(mv.length() / maxf(delta, 0.001), 8.0), 0.2)
	_shadow.scale = Vector3.ONE * clampf(1.0 - air * 0.07, 0.35, 1.0)
	if rig != null:
		rig.position.y = air
		rig.tick(minf(delta, 0.05), _speed if air < 0.1 else 0.0, atan2(look.x - global_position.x, look.z - global_position.z))
		rig.place(0.0, flash, alpha, true)
	elif spr != null:
		spr.position.y = air
		spr.flip_h = look.x < global_position.x
