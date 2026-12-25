class_name FilmDirector
extends Node
## 录宣传片用：--act=open|smash|car|roar[:第几栋]。主角和镜头都由这里按时间摆，游戏规则一条不改，正常玩不会加载它。

const START := 3.4 # 等开场标题走完

var _w: Node = null
var _p: Player = null
var _act: String = ""
var _n: int = 0
var _t: float = 0.0
var _hb: Rect2 = Rect2()
var _hc: Vector3 = Vector3.ZERO
var _car: Breakable = null
var _done: Dictionary = {}
var _look: Vector3 = Vector3.ZERO
var _from: Vector3 = Vector3.ZERO


func setup(w: Node, p: Player, spec: String) -> void:
	_w = w
	_p = p
	_act = spec.get_slice(":", 0)
	_n = int(spec.get_slice(":", 1)) if spec.contains(":") else 0
	process_priority = 1000
	process_physics_priority = -10
	for c: Dictionary in RunState.build.item_choice_requested.get_connections(): # 演到一半不弹升级面板
		RunState.build.item_choice_requested.disconnect(c["callable"])


func _once(k: String) -> bool:
	if _done.has(k):
		return false
	_done[k] = true
	return true


func _pick_house() -> void:
	var bs: Array[Dictionary] = _w.call("get_buildings")
	bs = bs.duplicate()
	bs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["world_bounds"] as Rect2).get_area() > (b["world_bounds"] as Rect2).get_area())
	bs = bs.filter(func(b: Dictionary) -> bool: return (b["world_bounds"] as Rect2).end.y < 4.0) # 靠近画框下沿的不要，镜头会被挡住
	_hb = bs[_n % bs.size()]["world_bounds"]
	_hc = Vector3(_hb.get_center().x, 0.0, _hb.get_center().y)
	print("[导演] %s 用第 %d 栋 %s，共 %d 栋" % [_act, _n, _hb, bs.size()])


## 前景里挡镜头的树、路灯先拿掉，车道也清出来
func _clear(rect: Rect2, keep: Node = null) -> void:
	for b: Node in get_tree().get_nodes_in_group(&"breakables"):
		var n3: Node3D = b as Node3D
		if n3 != null and b != keep and rect.has_point(Vector2(n3.global_position.x, n3.global_position.z)):
			b.queue_free()


func _no_cops() -> void:
	for g: StringName in [&"police", &"reporter", &"bystander"]:
		for n: Node in get_tree().get_nodes_in_group(g):
			n.queue_free()
	for b: Node in get_tree().get_nodes_in_group(&"breakables"): # 开进来的警车、采访车也请出去
		if b is Breakable and b != _car and (b as Breakable).is_drivable_car() and absf((b as Node3D).global_position.x - _hc.x) < 16.0 and absf((b as Node3D).global_position.z - _hb.end.y) < 26.0:
			b.queue_free()
	var pd: Node = _w.call("get_police_director")
	if is_instance_valid(pd):
		pd.process_mode = Node.PROCESS_MODE_DISABLED


func _put(pos: Vector3) -> void:
	_p.global_position = pos
	_p.velocity = Vector3.ZERO


func _bring_down() -> void:
	(_w.call("get_building_lifecycle") as BuildingLifecycle).force_collapse_buildings_in_radius(_hc, 0.5)


func _physics_process(delta: float) -> void:
	if get_tree().paused or RunState.run_ended:
		return
	_t += delta
	var t: float = _t - START
	if t < 0.0:
		return
	if _once("house"):
		_pick_house()
	_p.external_control = true
	_p.external_attack = false
	_p.external_move_dir = Vector3.ZERO
	match _act:
		"open": _open(t)
		"smash": _smash(t)
		"car": _drive(t)


## 开场：没有警察，她一个人慢慢走到房子前面，举起武器
func _open(t: float) -> void:
	_no_cops()
	var stand := Vector3(_hc.x, 0.05, _hb.end.y + 1.5)
	if _once("put"):
		_put(stand + Vector3(0.0, 0.0, 9.0))
		_clear(Rect2(_hc.x - 5.0, _hb.end.y, 10.0, 16.0))
	_p.external_aim_pos = _hc
	var to: Vector3 = stand - _p.global_position
	to.y = 0.0
	if t > 1.0 and to.length() > 0.2:
		_p.external_move_dir = to.normalized() * 0.42
	if t > 9.6 and t < 9.75:
		_p.external_attack = true
	if t > 9.9 and _once("fall"):
		_bring_down()


## 拆：在墙根抡几下，楼塌，往后冲出来
func _smash(t: float) -> void:
	_no_cops()
	if _once("put"):
		_put(Vector3(_hc.x, 0.05, _hb.end.y + 1.1))
		_clear(Rect2(_hc.x - 6.0, _hb.end.y + 2.0, 12.0, 12.0))
	_p.external_aim_pos = _hc
	_p.external_attack = t > 0.4 and t < 2.4
	if t > 2.2 and _once("fall"):
		_bring_down()
	if t > 2.35 and t < 2.7:
		_p.external_move_dir = Vector3.BACK if _p.global_position.z < _hb.end.y + 3.6 else Vector3.ZERO


## 开车：冲过一排警察，跳车，车自己撞进楼里
func _drive(t: float) -> void:
	var vc: PlayerVehicle = _p.get_vehicle_controller() as PlayerVehicle
	vc.external_drive_active = true
	if _once("car"):
		for b: Node in get_tree().get_nodes_in_group(&"breakables"):
			if b is Breakable and (b as Breakable).is_drivable_car() and (b as Breakable).mat_type != BreakableMaterials.Type.MOTO:
				if _car == null or (b as Node3D).global_position.distance_to(_hc) < _car.global_position.distance_to(_hc):
					_car = b as Breakable
		_clear(Rect2(_hc.x - 5.0, _hb.end.y, 10.0, 30.0), _car)
		_car.global_position = Vector3(_hc.x, _car.global_position.y, _hb.end.y + 24.0)
		_car.rotation.y = PI
		_put(_car.global_position + Vector3(1.6, 0.0, 0.0))
		vc.enter_car(_car)
	if t < 1.2:
		_no_cops()
	if t > 1.2 and _once("row"):
		for i: int in range(9):
			var c := Police.new()
			c.setup([PoliceTiers.Tier.PATROL, PoliceTiers.Tier.PATROL, PoliceTiers.Tier.SWAT][i % 3], _p, [], 1.0, 1.0)
			_w.add_child(c)
			c.global_position = Vector3(_hc.x + (float(i % 3) - 1.0) * 1.7, 0.1, _hb.end.y + 15.0 - 3.2 * floorf(i / 3.0))
	var driving: bool = vc.is_driving()
	if driving and is_instance_valid(_car):
		_car.hp = _car.max_hp
	vc.external_throttle = 1.0 if driving and t > 1.2 else 0.0
	vc.external_steer = clampf((_hc.x - _car.global_position.x) * -0.2, -0.4, 0.4) if driving and is_instance_valid(_car) else 0.0
	if driving and is_instance_valid(_car) and _car.global_position.z < _hb.end.y + 6.0 and _once("bail"):
		vc.try_interact()
		print("[导演] 跳车 t=%.2f 速度 %.1f" % [t, vc.get_current_speed()])
	if _done.has("bail") and not _done.has("fall") and (vc.get_active_car_bomb_count() == 0):
		_done["fall"] = true
		print("[导演] 炸 t=%.2f" % t)
		_bring_down()


func _process(_delta: float) -> void:
	var t: float = _t - START
	if t < 0.0 or _hc == Vector3.ZERO:
		return
	for l: Node in get_tree().root.find_children("*", "Label3D", true, false): # “车爆 R=6.2m”这类字不进片子
		(l as Label3D).visible = false
	var cam: Camera3D = get_viewport().get_camera_3d()
	var from := Vector3.ZERO
	var at := Vector3.ZERO
	match _act:
		"open":
			var k: float = smoothstep(0.0, 9.0, t)
			from = Vector3(_hc.x, lerpf(13.0, 4.6, k), _hb.end.y + lerpf(27.0, 11.5, k))
			at = Vector3(_hc.x, lerpf(0.0, 1.5, k), _hb.end.y + lerpf(4.0, 0.0, k))
			cam.fov = 34.0
		"smash":
			var side: float = 1.0 if _n % 2 == 0 else -1.0
			var k2: float = clampf(t / 6.0, 0.0, 1.0)
			from = Vector3(_hc.x + side * lerpf(6.5, 5.0, k2), lerpf(5.6, 5.0, k2), _hb.end.y + lerpf(13.0, 11.5, k2))
			at = Vector3(_hc.x, 1.4, _hb.end.y - 0.6)
			cam.fov = 38.0
		"car":
			var z: float = _car.global_position.z if is_instance_valid(_car) else _hb.end.y
			z = maxf(z, _hb.end.y + 1.0)
			var want := Vector3(_hc.x + 5.2, 3.4, z + 7.6)
			_look = Vector3(_hc.x, 1.0, z - 3.5) if _look == Vector3.ZERO else _look.lerp(Vector3(_hc.x, 1.0, z - 3.5), 0.12)
			_from = want if _from == Vector3.ZERO else _from.lerp(want, 0.1)
			from = _from
			at = _look
			cam.fov = 42.0
	cam.global_position = from
	cam.look_at(at, Vector3.UP)
