class_name SkillAim
## 手机上按住招式（扔弹）往外拖的时候，在地上画出松手会打到哪。都是投到屏幕上的线，不进三维场景，松手就没。

const Y := 0.06
const SIDE := deg_to_rad(40.0) # 扑过去的招式：拖的方向左右这么宽里挑敌人


## kind：spot 落点一个圈（far 最远放多远）、fan 扇形、line 一条直线、self 身边一圈不分方向、pick 朝那边挑一个敌人扑过去
static func shape(id: String, sid: String) -> Dictionary:
	if id == "throw":
		return {"kind": "spot", "r": Tuning.BOMB_BLAST_RADIUS, "far": Tuning.BOMB_THROW_MAX_DIST}
	var k: float = Tuning.UPT_SKILL_AREA[clampi(RunState.build.get_skill_level(sid) - 1, 0, 2)]
	var br: String = RunState.build.get_skill_branch(sid)
	match sid:
		"palm":
			return {"kind": "spot", "r": Tuning.SKILL_PALM_RADIUS * k, "far": Tuning.SKILL_PALM_MAX_RANGE}
		"fadeaway":
			return {"kind": "spot", "r": Tuning.SKILL_FADEAWAY_EXPLODE_RADIUS * k, "far": Tuning.SKILL_FADEAWAY_RANGE}
		"roar":
			if br == "b": # 环吼
				return {"kind": "self", "r": Tuning.SKILL_ROAR_RANGE * k * Tuning.UPT_ROAR_RING_RANGE}
			return {"kind": "fan", "r": Tuning.SKILL_ROAR_RANGE * k, "half": deg_to_rad(Tuning.SKILL_ROAR_HALF_DEG)}
		"falcon":
			return {"kind": "line", "r": Tuning.SKILL_FALCON_FLY_DIST, "half": Tuning.SKILL_FALCON_WIDTH * 0.5}
		"atata":
			return {"kind": "pick", "r": Tuning.SKILL_ATATA_RANGE * k, "half": SIDE}
		"dunk":
			return {"kind": "pick", "r": Tuning.SKILL_DUNK_RANGE * k, "half": SIDE}
		"slam":
			if br == "b": # 地裂往前走
				return {"kind": "line", "r": Tuning.UPT_SLAM_RIFT_LEN, "half": Tuning.UPT_SLAM_RIFT_WIDTH}
			return {"kind": "self", "r": Tuning.SKILL_SLAM_RADIUS * k}
		"kick":
			return {"kind": "self", "r": Tuning.SKILL_KICK_RADIUS * k}
		"dimension_slash":
			if br == "a": # 把人吸到一点
				return {"kind": "spot", "r": 1.6, "far": 6.0}
	return {"kind": "self", "r": 3.0}


## 拖了多少（方向 + 0～1 的远近）换成地上的点
static func point(from: Vector3, pull: Vector2, sh: Dictionary) -> Vector3:
	var far: float = float(sh["far"]) * pull.length() if sh["kind"] == "spot" else 7.0
	var d: Vector2 = pull.normalized() * maxf(far, 0.5)
	return from + Vector3(d.x, 0.0, d.y)


static func paint(c: Control, p: Player, sh: Dictionary, to: Vector3, foe: Node3D, col: Color) -> void:
	var cam: Camera3D = p.get_viewport().get_camera_3d()
	if cam == null:
		return
	var o := Vector3(p.global_position.x, Y, p.global_position.z)
	var a: float = atan2(to.z - o.z, to.x - o.x)
	var r: float = sh["r"]
	match String(sh["kind"]):
		"spot":
			c.draw_polyline(_ring(cam, o, sh["far"]), Color(P5Theme.BLACK, 0.3), 5.0, true)
			c.draw_polyline(_ring(cam, o, sh["far"]), Color(col, col.a * 0.6), 2.5, true)
			_area(c, _ring(cam, Vector3(to.x, Y, to.z), r), col)
		"self":
			_area(c, _ring(cam, o, r), col)
		"line":
			var f := Vector3(cos(a), 0.0, sin(a))
			var s := Vector3(-f.z, 0.0, f.x) * float(sh["half"])
			var w: PackedVector3Array = [o + s, o + s + f * (r - 1.4), o + s * 1.9 + f * (r - 1.4), o + f * r, o - s * 1.9 + f * (r - 1.4), o - s + f * (r - 1.4), o - s]
			_area(c, _flat(cam, w), col)
		_:
			var w := PackedVector3Array([o])
			var h: float = sh["half"]
			for i: int in range(19):
				var b: float = a - h + 2.0 * h * i / 18.0
				w.append(o + Vector3(cos(b), 0.0, sin(b)) * r)
			_area(c, _flat(cam, w), col)
	if is_instance_valid(foe): # 会挨打的那个，脚下套个圈
		c.draw_polyline(_ring(cam, Vector3(foe.global_position.x, Y, foe.global_position.z), 0.9), P5Theme.RED, 5.0, true)


static func _area(c: Control, pts: PackedVector2Array, col: Color) -> void:
	c.draw_colored_polygon(pts, Color(col, col.a * 0.34))
	pts.append(pts[0])
	c.draw_polyline(pts, Color(P5Theme.BLACK, col.a * 0.9), 10.0, true)
	c.draw_polyline(pts, col, 4.5, true)


static func _ring(cam: Camera3D, o: Vector3, r: float) -> PackedVector2Array:
	var w := PackedVector3Array()
	for i: int in range(41):
		w.append(o + Vector3(cos(TAU * i / 41.0), 0.0, sin(TAU * i / 41.0)) * r)
	return _flat(cam, w)


static func _flat(cam: Camera3D, w: PackedVector3Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for v: Vector3 in w:
		out.append(cam.unproject_position(v))
	return out
