class_name SageAct
extends Node3D
## 课本 Boss 的演员：一阶段是大书自己，二阶段书摊在地上，智者像立体贺卡一样从书页里弹起来，
## 捡起这本书，拿着它打人。书永远是同一本，只是在“地上 / 手里 / 飘着”之间换位置和大小。

const BIG := 1.42 # 大书的倍数
const HAND := 0.46 # 拿在手里的倍数
const TALL := 1.12 # 智者再放大一点

var rig: SageRig = null
var book: BookRig
var mount: Node3D
var mode: String = "book" # book 自己飞 / ground 摊在地上 / hand 手里 / float 飘在胸前 / over 举过头顶变大 / smash 砸在前面 / ult 终末技
var face: float = 0.0
var sid: String = ""
var book_type: String = "math"
var lit: float = 0.0

var _t: float = 0.0
var _entered: float = -1.0
var _left: float = -1.0
var _paged: bool = false
var _ring: MeshInstance3D = null
var _spin: float = 0.0
var _tumble: float = 0.0
var _stand: float = 0.0
var _bank: float = 0.0
var _way := Vector3.ZERO # 往哪边滑：身子往那边倾
var _cast: float = 0.0
var ride: bool = false # 二阶段：人站在摊开的书上飘着走，不用自己迈腿
var slam_k: float = -1.0 # 一阶段拍击：0~1 在空中，≥1 拍在地上


func setup(kind: String) -> void:
	book_type = kind
	mount = Node3D.new()
	add_child(mount)
	book = BookRig.new()
	mount.add_child(book)
	book.setup(kind)
	mount.transform = _book_at(0.85)


func has_sage() -> bool:
	return rig != null


func go(to: String) -> void:
	if ride and rig != null and to in ["hand", "float", "over", "smash"]:
		to = "ride"
	if mode != to:
		mode = to
		_t = 0.0


# —— 上场、退场 ——
func enter(p_sid: String) -> void:
	_drop_rig()
	sid = p_sid
	rig = SageRig.new()
	add_child(rig)
	rig.setup(sid)
	rig.pop = 0.0
	rig.visible = false
	rig.scale = Vector3.ONE * TALL
	_entered = 0.0
	_left = -1.0
	_paged = false
	_stand = 0.62
	go("ground")


func leave() -> void:
	if rig == null:
		return
	_left = 0.0
	_paged = false
	rig.pose({"rx": -2.6, "rz": 0.3, "re": 0.2, "lx": -0.2, "b": -0.08, "hx": -0.2}, 16.0)
	go("ground")
	ring_off()


func _drop_rig() -> void:
	ring_off()
	if is_instance_valid(rig):
		rig.queue_free()
	rig = null
	_entered = -1.0
	_left = -1.0


func ring(r: float = 3.0, hold: float = -1.0) -> void:
	ring_off()
	_ring = SageFx.circle(self, sid, r, hold)
	_ring.position.y = 0.09


func ring_off() -> void:
	if is_instance_valid(_ring):
		SageFx.circle_out(_ring, 0.0, 0.2)
	_ring = null


# —— 动作 ——
func act(what: String) -> void:
	if rig == null:
		return
	_cast = 0.0 if what == "idle" else 0.9
	match what:
		"idle":
			rig.pose({"rx": -0.45, "rz": 0.34, "re": 0.55, "hx": -0.28})
			go("hand")
		"wind_r": # 往右后方拧足
			rig.pose({"by": -1.15, "rx": -1.35, "rz": 0.75, "re": 0.35, "lx": -0.9, "lz": 0.5, "le": 0.8, "b": 0.10, "y": -0.10, "hy": 0.5, "hx": -0.2}, 15.0)
			go("hand")
		"hit_r":
			rig.pose({"by": 1.10, "rx": -1.45, "rz": -0.35, "re": 0.05, "lx": 0.5, "lz": 0.7, "b": 0.22, "y": -0.16, "hy": -0.4, "hx": -0.2}, 34.0)
		"wind_l":
			rig.pose({"by": 1.25, "rx": -1.45, "rz": -0.55, "re": 0.35, "lx": 0.4, "lz": 0.6, "b": 0.08, "y": -0.10, "hy": -0.5, "hx": -0.2}, 15.0)
			go("hand")
		"hit_l":
			rig.pose({"by": -1.05, "rx": -1.40, "rz": 0.70, "re": 0.05, "lx": -0.7, "lz": 0.6, "b": 0.20, "y": -0.16, "hy": 0.4, "hx": -0.2}, 34.0)
		"wind_up": # 双手举过头顶，书跟着变大
			rig.pose({"rx": -2.95, "rz": 0.12, "re": 0.12, "lx": -2.95, "lz": 0.12, "le": 0.12, "b": -0.24, "y": 0.06, "hx": -0.45}, 11.0)
			go("over")
		"hit_down":
			rig.pose({"rx": -0.75, "rz": 0.05, "re": 0.1, "lx": -0.75, "lz": 0.05, "le": 0.1, "b": 0.62, "y": -0.24, "hx": -0.65}, 36.0)
			go("smash")
		"read": # 书飘在胸前自己翻，两手念咒
			rig.pose({"rx": -1.05, "rz": 0.55, "re": 0.75, "lx": -1.05, "lz": 0.55, "le": 0.75, "hx": -0.12}, 10.0)
			go("float")
		"raise": # 一手指天
			rig.pose({"rx": -0.95, "rz": 0.45, "re": 0.9, "lx": -2.85, "lz": 0.18, "le": 0.08, "b": -0.14, "hx": -0.45, "by": 0.12}, 11.0)
			go("float")
		"point": # 一手往前一指
			rig.pose({"rx": -0.85, "rz": 0.5, "re": 0.9, "lx": -1.55, "lz": -0.05, "le": 0.0, "by": -0.35, "hy": 0.2, "b": 0.10, "hx": -0.2}, 16.0)
			go("float")


## 整个人原地转一圈（莱布尼茨抡积分号）
func spin(turns: float, sec: float) -> void:
	var tw: Tween = create_tween()
	tw.tween_property(self, "_spin", TAU * turns, sec).from(0.0)
	tw.tween_callback(func() -> void: _spin = 0.0)


# —— 书该在哪 ——
func _book_at(hover: float) -> Transform3D:
	return Transform3D(Basis.from_scale(Vector3.ONE * BIG), Vector3(0, BookRig.H * 0.5 * BIG + hover, 0))


func _hand_tf() -> Transform3D:
	var h: Transform3D = global_transform.affine_inverse() * rig.hand_r.global_transform.orthonormalized()
	# 抓着书脊下角，书顺着小臂伸出去，封面朝外
	return h * Transform3D(Basis(Vector3.RIGHT, PI) * Basis(Vector3.UP, 0.35 + PI) * Basis.from_scale(Vector3.ONE * HAND), Vector3(0, -BookRig.H * 0.44 * HAND, 0.10))


func tick(delta: float, hover: float, speed: float, flash: Color, shake: float, busy: bool) -> void:
	_t += delta
	_cast -= delta
	var yaw := Basis(Vector3.UP, face + _spin)
	if rig != null:
		_run_show(delta)
	if rig != null:
		_stand = move_toward(_stand, 0.62 if mode == "ground" else (1.12 + 0.12 * sin(_t * 2.6) if mode == "ride" else 0.0), delta * 3.4)
		rig.position.y = _stand
		rig.tick(delta, 0.0 if ride else speed)
		var sc: Vector3 = Vector3.ONE * TALL
		_bank = lerpf(_bank, clampf(speed / 9.0, 0.0, 1.0) if ride else 0.0, 1.0 - exp(-delta * 6.0))
		rig.basis = Basis(_way.cross(Vector3.DOWN).normalized() if _way.length_squared() > 0.01 else Vector3.RIGHT, _bank * 0.24) * yaw * rig.lie_basis() * Basis.from_scale(sc) * Basis.from_scale(rig._flat) * Basis(Vector3.BACK, shake)
		var col: float = clampf((_entered - 0.62) / 0.30, 0.0, 1.0) if _entered >= 0.0 else (1.0 if _left < 0.0 else 1.0 - clampf(_left / 0.2, 0.0, 1.0))
		lit = move_toward(lit, 1.0 if mode == "float" or (ride and _cast > 0.0) else 0.0, delta * 4.0)
		rig.set_look(flash, 1.0, lit * 0.55, 1.0 - col)
	var to: Transform3D
	var spd: float = 12.0
	book.want_open = 0.0
	book.want_lie = 0.0
	book.want_flap = 0.0
	book.want_flip = 0.0
	book.want_lean = 0.60
	match mode:
		"ground":
			to = Transform3D(Basis(Vector3.UP, face) * Basis.from_scale(Vector3.ONE * BIG), Vector3(0, 0.34, 0))
			book.want_open = 1.0
			book.want_lie = 1.0
			book.want_flip = 1.2
			spd = 17.0
		"ride":
			to = Transform3D(Basis(_way.cross(Vector3.DOWN).normalized() if _way.length_squared() > 0.01 else Vector3.RIGHT, _bank * 0.30) * Basis(Vector3.UP, face) * Basis.from_scale(Vector3.ONE * BIG), Vector3(0, _stand - 0.28, 0))
			book.want_open = 1.0
			book.want_lie = 1.0
			book.want_flap = 0.25 + 0.5 * _bank
			book.want_flip = 0.5
			spd = 26.0
		"hand":
			if rig == null:
				go("book")
			to = _hand_tf() if rig != null else _book_at(hover)
			book.want_lean = 0.0
			spd = 14.0 + 90.0 * clampf(_t / 0.22, 0.0, 1.0)
		"float":
			if rig != null:
				to = Transform3D(yaw * Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, 0.15) * Basis.from_scale(Vector3.ONE * 0.50), yaw * Vector3(-1.45, 1.35 + 0.12 * sin(_t * 4.0), 1.05))
			book.want_open = 1.0
			book.want_lie = 0.62
			book.want_flip = 0.9
		"over":
			if rig != null:
				to = Transform3D(yaw * Basis(Vector3.RIGHT, -0.35) * Basis.from_scale(Vector3.ONE * lerpf(HAND, BIG, clampf(_t / 0.6, 0.0, 1.0))), yaw * Vector3(0, 5.2, -0.9))
			book.want_lean = 0.0
		"smash":
			to = Transform3D(yaw * Basis.from_scale(Vector3.ONE * BIG), yaw * Vector3(0, 0.45, 3.5))
			book.want_lie = 1.0
			spd = 42.0
		"ult":
			to = Transform3D(Basis(Vector3.UP, sin(_t * 0.6) * 0.35) * Basis.from_scale(Vector3.ONE * 1.85), Vector3(0, 5.6 + hover + 0.4 * sin(_t * 1.8), -3.0))
			book.want_open = 1.0
			book.want_flip = 1.5
			spd = 3.0
		_:
			to = _book_at(hover)
			to.basis = Basis(Vector3.UP, clampf(sin(face) * 0.5, -0.5, 0.5)) * to.basis * Basis(Vector3.BACK, -0.10 * sin(face) * minf(speed / 4.0, 1.0) + shake)
			book.want_flap = clampf(speed / 5.0, 0.0, 1.0) # 扇着封面飞
			book.want_open = 0.30 * book.want_flap
			spd = 16.0
			_tumble = 0.0
			if slam_k >= 0.0: # 翻一个跟头躺平，再整本拍下来
				var l: float = clampf((slam_k - 0.35) / 0.4, 0.0, 1.0)
				_tumble = TAU * smoothstep(0.0, 0.62, slam_k)
				to.origin.y = lerpf(to.origin.y, hover + 0.45, l)
				book.want_lie = l
				book.want_open = 0.0
				book.want_flap = 0.0
				spd = 34.0
	if mode == "book" and busy and slam_k < 0.0:
		book.want_open = 1.0
		book.want_flap = 0.0
		book.want_flip = 1.0
	mount.transform = mount.transform.interpolate_with(to, 1.0 - exp(-delta * spd))
	book.tumble = _tumble
	book.tick(delta, flash)


func _run_show(delta: float) -> void:
	if _entered >= 0.0:
		_entered += delta
		if _entered >= 0.16 and not _paged:
			_paged = true
			rig.visible = true
			SageFx.pages(global_position + Vector3.UP * 0.6, 26, 5.5, Vector3.ZERO, SageFx.CREAM, 7.0)
			SageFx.shock(global_position, 5.0, rig.accent)
			SFX.play("card_slot_full", 0.0, 1.2)
			ring(3.4)
		rig.pop = clampf((_entered - 0.16) / 0.55, 0.0, 1.0)
		if _entered < 0.72:
			rig.pose({"rx": -0.3, "lx": -0.3}, 20.0)
		elif mode == "ground": # 书缩小，自己飞到手里
			rig.pose({"rx": -2.7, "rz": 0.35, "re": 0.1, "lx": -0.3, "lz": 0.4, "b": -0.12, "hx": -0.4}, 14.0)
			SFX.play("item_popup", 1.0)
			go("hand")
		if _entered > 1.10:
			_entered = -1.0
			ring_off()
			act("idle")
	elif _left >= 0.0:
		_left += delta
		rig.pop = 1.0 - clampf((_left - 0.16) / 0.34, 0.0, 1.0)
		if _left > 0.42 and not _paged:
			_paged = true
			SageFx.pages(global_position + Vector3.UP * 0.8, 14, 4.0)
		if _left > 0.52:
			_drop_rig()
