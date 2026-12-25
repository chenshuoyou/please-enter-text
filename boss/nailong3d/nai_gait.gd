class_name NaiGait
extends RefCounted
## 两招之间怎么走。以前是平着滑过去、到跟前站住；现在每种样子有自己的走法，到跟前也绕着主角动。
## 平均速度和原来一样，只是把速度集中在腾空那一下。贴纸模式也用这一套。

# 走法：周期、腾空占几成、蹦多高、到跟前绕圈的速度（占追人速度几成）
const KIND := {
	"hop": [0.62, 0.62, 1.05, 0.62],    # 平时：果冻蹦
	"heavy": [0.92, 0.55, 0.85, 0.45],  # 金身：一步一震
	"rage": [0.40, 0.66, 0.75, 0.85],   # 暴怒：碎步冲
	"stone": [1.10, 0.35, 0.30, 0.30],  # 石像：一点一点挪
	"float": [0.0, 1.0, 0.55, 0.55],    # 打坐：飘着绕
	"slide": [0.95, 0.75, 0.12, 0.40],  # 难过：趴着蹭，留一道泪
	"roll": [0.0, 1.0, 0.0, 0.75],      # 高兴：滚着走
}
const OF := {"cien": "hop", "pingjing": "float", "bengzhu": "heavy", "sikao": "stone", "emo": "rage", "shenge": "float", "fennu": "rage", "youyu": "slide", "gaoxing": "hop"}

var y: float = 0.0
var scale: Vector3 = Vector3.ONE
var tilt: float = 0.0
var _t: float = 0.0
var _side: float = 1.0
var _dir: Vector3 = Vector3.ZERO
var _air: bool = false
var _steps: int = 0


func reset() -> void:
	_t = 0.0
	_air = false


## 返回离主角多远
func step(boss: Node3D, player: Node3D, dt: float, speed: float, keep: float, kind: String, cols: Array = NaiFx.MILK) -> float:
	var g: Array = KIND[kind]
	var to := Vector3(player.global_position.x - boss.global_position.x, 0.0, player.global_position.z - boss.global_position.z)
	var d: float = to.length()
	var fwd: Vector3 = to / d if d > 0.05 else Vector3.BACK
	var sec: float = g[0]
	_t += dt
	var go: float = 1.0
	if sec > 0.0:
		var rest: float = sec * (1.0 - float(g[1]))
		if not _air and _t >= rest: # 蹬地
			_air = true
			_t = 0.0
			_steps += 1
			if _steps % 3 == 0 or randf() < 0.2:
				_side = -_side
			_dir = _aim(boss, fwd, d, keep)
		elif _air and _t >= sec * float(g[1]): # 落地
			_air = false
			_t = 0.0
			_land(boss, kind, cols)
		if _air:
			var k: float = clampf(_t / (sec * float(g[1])), 0.0, 1.0)
			y = 4.0 * k * (1.0 - k) * float(g[2])
			scale = Vector3(1.0 - 0.10 * sin(k * PI), 1.0 + 0.14 * sin(k * PI), 1.0)
			go = 1.0 / float(g[1])
		else:
			y = 0.0
			go = 0.0
			var q: float = sin(clampf(_t / maxf(rest, 0.01), 0.0, 1.0) * PI)
			scale = Vector3(1.0 + 0.20 * q, 1.0 - 0.22 * q, 1.0)
	else:
		if fposmod(_t, 1.7) < dt:
			_side = -_side if randf() < 0.5 else _side
		_dir = _dir.lerp(_aim(boss, fwd, d, keep), 1.0 - exp(-dt * 4.0))
		y = float(g[2]) * (1.0 + 0.35 * sin(_t * 3.0))
		scale = Vector3.ONE
	var v: float = speed * (1.0 if d > keep else float(g[3])) * go
	var mv: Vector3 = _dir * v * dt
	tilt = lerpf(tilt, -_dir.x * 0.10 if go > 0.0 else 0.0, 1.0 - exp(-dt * 10.0))
	if d <= keep and _dir.dot(fwd) > 0.0: # 不往主角身上挤
		mv -= fwd * mv.dot(fwd)
	var next: Vector3 = boss.call("clamp_position", boss.global_position + mv) as Vector3
	if mv.length_squared() > 0.0000001:
		var w: World3D = boss.get_world_3d()
		var q := PhysicsRayQueryParameters3D.create(boss.global_position + Vector3.UP, next + mv.normalized() * 0.9 + Vector3.UP, 1)
		if w.direct_space_state.intersect_ray(q).is_empty():
			boss.global_position = next
		else:
			_side = -_side
	return d


func _aim(boss: Node3D, fwd: Vector3, d: float, keep: float) -> Vector3:
	var side: Vector3 = fwd.cross(Vector3.UP) * _side
	var a: Vector3
	if d > keep * 1.35:
		a = fwd + side * 0.32 # 不走直线
	elif d > keep:
		a = fwd * 0.6 + side
	else:
		a = side - fwd * clampf((keep - d) * 0.9, 0.0, 0.8)
	a = a.normalized()
	if boss.has_method("inside_arena") and not bool(boss.call("inside_arena", boss.global_position + a * 1.6)):
		_side = -_side
		a = (fwd * 0.8 - side).normalized()
	return a


## 落地压碎脚下的小东西，不然会和玩具城堡、长椅叠在一起
static func crush(boss: Node3D, r: float = 1.9) -> void:
	for v: Variant in (SpatialQuery.nearby_targets(boss.get_world_3d(), boss.global_position, r, r)["breakables"] as Array):
		if not is_instance_valid(v) or not (v is Node3D):
			continue
		var b: Node3D = v
		if bool(b.call("is_broken")) or int(b.get(&"mat_type")) in [BreakableMaterials.Type.CAR, BreakableMaterials.Type.POLICE_CAR, BreakableMaterials.Type.NEWS_VAN, BreakableMaterials.Type.CAMERA]:
			continue
		var d := Vector3(b.global_position.x - boss.global_position.x, 0.0, b.global_position.z - boss.global_position.z)
		b.call("take_hit", maxi(int(b.get(&"max_hp")), 12), d.normalized() if d.length_squared() > 0.01 else Vector3.FORWARD, b.global_position + Vector3.UP * 0.5, false, 2.0, true)


func _land(boss: Node3D, kind: String, cols: Array) -> void:
	if kind in ["hop", "heavy", "rage"]:
		crush(boss)
	if not NaiFx.on():
		return
	match kind:
		"heavy":
			ChunkBurst.slabs(NaiFx.layer(), NaiFx.ground(boss.global_position, 0.0), 1.9, HeroFx.stone(), 0.4, 0.34)
			SFX.play("land_thud", -3.0, 0.7)
			FX.add_trauma(0.10)
		"stone":
			ChunkBurst.burst(NaiFx.layer(), NaiFx.ground(boss.global_position, 0.1), 4, [Color("#9a9a96"), Color("#5a5a5c")], 0.2, 2.2, 2.6, 1.0, 0.4)
			SFX.play("land_thud", -6.0, 0.85)
		"slide":
			NaiFx.plop(boss.global_position, 0.8, NaiFx.TEAR)
		"rage":
			if _steps % 2 == 0:
				FX.spawn_dust(boss.global_position, Vector3.UP, 5, Palette.RUBBLE_DUST, Vector3(0.9, 0.2, 0.9))
		_:
			NaiFx.plop(boss.global_position, 0.9, cols)
			SFX.play("land_thud", -9.0, 1.35)
