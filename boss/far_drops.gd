class_name FarDrops
extends Node3D
## 卡走位的落点：脚下砸一个，跑的前头、侧面、更远处也砸，几下连起来把路堵窄。
## 关底 Boss 用底子里的 _aim / _box_in / _pen；耄耋、课本、奶龙没有那套底子，直接叫 rain。

static var _mesh: Dictionary = {}

var _boss: Node = null
var _player: Node3D = null
var _fit: Callable
var _look: Array = []
var _tint: Color = Color("#e0122b")
var _r: float = 1.8
var _dmg: int = 11
var _src: String = ""
var _sec: float = 1.0
var _todo: Array[Dictionary] = [] # {t, k}
var _live: Array[Dictionary] = [] # {t, at, n, z}


## 第 i 下落在哪：0 脚下 1 跑的前头 2 侧面 3 斜前方更远。顶到边上就换到另一头，不会挤回脚下
static func spot(i: int, pp: Vector3, vel: Vector3, from: Vector3, fit: Callable) -> Vector3:
	var v := Vector3(vel.x, 0.0, vel.z)
	if posmod(i, 4) == 0:
		return fit.call(pp + v * 0.12)
	var d: Vector3 = v
	if v.length() <= 1.5: # 站着不动，就当他下一步要绕着 Boss 走
		d = Vector3(pp.x - from.x, 0.0, pp.z - from.z)
		d = d.rotated(Vector3.UP, 1.3) if d.length() > 0.1 else Vector3.RIGHT
	d = d.normalized()
	var j: int = posmod(i, 4) - 1
	var turn: float = [0.0, 1.35, -0.75][j] * (1.0 if posmod(i / 4, 2) == 0 else -1.0)
	var far: float = [clampf(v.length() * 0.8, 4.2, 6.4), 5.8, 8.6][j]
	d = d.rotated(Vector3.UP, turn) * far
	var at: Vector3 = fit.call(pp + d)
	if Vector2(at.x - pp.x, at.z - pp.z).length() < 3.4:
		at = fit.call(pp - d)
	return at


## 掉下来的碎块：look = [形状, 颜色, 大小]
static func chunk(look: Array) -> MeshInstance3D:
	if not _mesh.has(look[0]):
		_mesh[look[0]] = {"box": ToyKit.box(1.0, 0.86, 0.92, 0.16), "ball": ToyKit.ball(0.6, 1.0, 14), "tube": ToyKit.tube(0.42, 0.42, 1.0, 14), "cone": ToyKit.tube(0.05, 0.55, 1.2, 10)}[look[0]]
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh[look[0]]
	var col: Color = look[1]
	mi.material_override = ToyKit.mat(col, 0.06, {}, Color("#17131c") if col.get_luminance() > 0.12 else Color("#e9e2d2"))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3.ONE * float(look[2]) * 1.25
	mi.rotation = Vector3(randf_range(-0.5, 0.5), randf() * TAU, randf_range(-0.5, 0.5))
	return mi


static func land_fx(at: Vector3, r: float, col: Color) -> void:
	FX.spawn_dust(at + Vector3.UP * 0.2, Vector3.UP, 6, col.lightened(0.25), Vector3(r * 0.4, 0.1, r * 0.4))
	FX.spawn_landing_ring(at, r)
	FX.add_trauma(0.07)
	SFX.play("sledge_slam", -10.0, 1.35)


static func rain(boss: Node3D, player: Node3D, bounds: Rect2, n: int, dmg: int, src: String, look: Array, wait: float = 0.22, sec: float = 1.0) -> void:
	if not is_instance_valid(player) or not is_instance_valid(boss) or boss.get_parent() == null:
		return
	if StageRun.active and StageRun.index == 0:
		n -= 1 # 第一幅画少一块，给新手留条路
	var f := FarDrops.new()
	f._boss = boss
	f._player = player
	f._look = look
	f._dmg = dmg
	f._src = src
	f._sec = sec
	f._fit = func(p: Vector3) -> Vector3:
		var q := Vector3(clampf(p.x, bounds.position.x + 1.0, bounds.end.x - 1.0), p.y, clampf(p.z, bounds.position.y + 1.0, bounds.end.y - 1.0))
		return Vector3(q.x, FX.sample_ground_y(q, Tuning.BLOCK_ROAD_Y), q.z)
	for i: int in range(n):
		f._todo.append({"t": wait + 0.16 * i, "k": i + 1 if i < 3 else i + 2})
	boss.get_parent().add_child(f)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_boss) or not is_instance_valid(_player) or RunState.run_ended or (_boss.has_method("is_defeated") and bool(_boss.call("is_defeated"))):
		queue_free()
		return
	for q: Dictionary in _todo.duplicate():
		q["t"] = float(q["t"]) - delta
		if float(q["t"]) <= 0.0:
			_todo.erase(q)
			var vel: Vector3 = (_player as CharacterBody3D).velocity if _player is CharacterBody3D else Vector3.ZERO
			_start(spot(int(q["k"]), _player.global_position, vel, (_boss as Node3D).global_position, _fit))
	for d: Dictionary in _live.duplicate():
		d["t"] = float(d["t"]) + delta
		var k: float = float(d["t"]) / _sec
		(d["n"] as Node3D).global_position = (d["at"] as Vector3) + Vector3.UP * 14.0 * (1.0 - k)
		(d["z"] as DangerZone).set_progress(k)
		if k < 1.0:
			continue
		_live.erase(d)
		land_fx(d["at"], _r, _look[1])
		var pp: Vector3 = _player.global_position
		if Vector2(pp.x - (d["at"] as Vector3).x, pp.z - (d["at"] as Vector3).z).length() <= _r:
			_player.call("take_damage", _dmg, d["at"], 0.0, 0.0, 1.0, false, _src)
		(d["n"] as Node).queue_free()
		(d["z"] as Node).queue_free()
	if _todo.is_empty() and _live.is_empty():
		queue_free()


func _start(at: Vector3) -> void:
	var z := DangerZone.new()
	z.self_timed = false
	z.make(DangerZone.Shape.DISC, {"radius": _r}, _sec, _tint)
	add_child(z)
	z.global_position = at + Vector3.UP * 0.07
	var n: MeshInstance3D = chunk(_look)
	add_child(n)
	n.global_position = at + Vector3.UP * 14.0
	_live.append({"t": 0.0, "at": at, "n": n, "z": z})
