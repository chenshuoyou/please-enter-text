class_name NegativeBoss
extends GrandBoss
## 底片先生：脑袋是一台老相机，拍谁谁就只剩黑白。
## 招式：闪光 / 快门连拍 / 反相 / 胶片鞭 / 跳切 / 双重曝光 / 别动 / 拉片；大招：曝光过度，只有影子里安全。
## 走位用跳切：原地留一张自己的照片，人从另一个机位冒出来。

const PALE := Color("#efe8d2")
const DARK := Color("#14181c")

var _neg: FilmFx = null # 把画面翻成负片的那一层；--fx-old 时为空，走旧特效
var _finder: FilmFinder = null # 「别动」的取景框
var _ghosts: Array[Node3D] = [] # 双重曝光的分身


func _ready() -> void:
	super._ready()
	if SeaFx.enabled():
		_neg = FilmFx.new()
		add_child(_neg)


## 镜头在哪（本节点坐标）
func _lens() -> Vector3:
	return to_local(_rig.to_global(_rig.bone_at("head", Vector3(0.0, 0.03, 0.12)))) if _rig != null else Vector3(0.35, sprite_height * 0.86, 0.6)


## 手里举着的闪光灯在哪
func _lamp() -> Vector3:
	return to_local(_rig.to_global(_rig.bone_at("handR", Vector3(0.0, 0.10, 0.03)))) if _rig != null else Vector3(-1.5, sprite_height * 0.80, 0.6)


func _init() -> void:
	kind = "底片先生"
	src_prefix = "negative"
	art_dir = "res://boss/art_boss/negative"
	sprite_height = 5.6
	hit_radius = 1.5
	move_speed = 3.9
	keep_dist = 4.4
	rage_walk = true
	pose_scale = {"point": 1.0, "flash": 1.22, "rage": 1.10}
	zone_tint = Color("#ff3b2f")
	ult_name = "曝光过度"
	ult_sub = "躲进影子里"


func _on_intro() -> void:
	_timer = 1.8
	_after(0.6, func() -> void: _say("站好。三、二——", 2.2, PALE))


func _on_phase2() -> void:
	_set_pose("rage")
	_say("这张，重拍！！", 2.0, PALE)
	if _neg != null:
		_neg.negative(2, Vector3.ZERO, Vector3.FORWARD, 0.0, 0.0, 0.05, 0.16, 0.35)
	SFX.play("glass_break", 4.0)


func _choose(dist: float) -> String:
	if dist < 5.0:
		return _pick({"film": 1.2, "cuts": 1.2, "reel": 0.9, "hold": 0.8, "flash": 0.7, "double": 0.7, "shots": 0.5, "invert": 0.5})
	return _pick({"reel": 1.2, "double": 1.1, "shots": 1.0, "cuts": 1.0, "hold": 0.9, "flash": 0.8, "invert": 0.8, "film": 0.2})


func _attack(id: String) -> void:
	match id:
		"flash":
			_flash_cone(2 if phase == 2 else 1)
		"shots":
			_shots()
		"invert":
			_invert()
		"film":
			_film()
		"cuts":
			_cuts(4 if phase == 2 else 3)
		"double":
			_double()
		"hold":
			_hold(2 if phase == 2 else 1)
		"reel":
			_reel(4 if phase == 2 else 3, [])
		_:
			_finish(0.5)


# --- 闪光：正前方一大片，拍到就慢下来 ---
func _flash_cone(left: int) -> void:
	_set_pose("flash")
	_face(_pp())
	SFX.play("enemy_windup", 1.0, 1.5)
	var dir: Vector3 = _dir_to(_pp())
	var from: Vector3 = global_position
	if _neg != null:
		_after(0.45, func() -> void: FilmFx.star(self, _lamp(), 0.52, 2.6))
	_zone(Shape.CONE, from, dir, {"radius": 13.0, "half_angle": 0.62}, 1.0, 18, "flash", func(_l: bool) -> void:
		_pop_flash(from, dir, 13.0, 0.62, to_global(_lamp()))
		if left > 1:
			_after(0.25, func() -> void: _flash_cone(left - 1))
		else:
			_set_pose("idle")
			_finish(1.4), 0.6)


## 闪光灯亮的那一下：一扇光射出去，照到的地面翻成负片
func _pop_flash(from: Vector3, dir: Vector3, radius: float, half: float, eye: Vector3, loud: bool = true) -> void:
	if _neg != null:
		_neg.negative(0, from, dir, half, radius, 0.05, 0.12, 0.30)
		FilmFx.beam(get_parent() as Node3D, eye, from, dir, radius, half)
	else:
		for i: int in range(9):
			_streak(from + Vector3.UP * 0.2, dir.rotated(Vector3.UP, lerpf(-half, half, i / 8.0) * 0.9), radius - 0.5, 0.7, Color("#fffbe8"), 0.3, 0.8)
	if loud:
		ArcanaFX.flash_light(get_parent() as Node3D, from + Vector3.UP * 3.0, PALE, 16.0, 16.0, 0.3)
		SFX.play("glass_break", 0.0, 1.6)
		FX.add_trauma(0.35)


# --- 跳切：人一闪没了，原地掉下一张他自己的照片，再从另一个机位冒出来 ---
func _jump_cut(to: Vector3, cb: Callable) -> void:
	var from: Vector3 = global_position
	if _neg == null:
		_move_to(to, 0.2, 0.0, cb, Color(PALE, 0.5))
		return
	FilmFx.photo(get_parent() as Node3D, from, 4.2, sprite_height)
	SFX.play("katana_slash", -3.0, 1.9)
	_after(0.10, func() -> void:
		_neg.negative(3, from, Vector3.FORWARD, 0.0, 2.4, 0.03, 0.05, 0.14)
		_vanish(true))
	_after(0.30, func() -> void:
		global_position = _ground(_clamp_pos(to))
		_last_pos = global_position
		_vanish(false)
		_neg.negative(3, global_position, Vector3.FORWARD, 0.0, 2.8, 0.03, 0.04, 0.14)
		FilmFx.star(self, _lens(), 0.0, 1.8)
		_squash = 0.8
		if cb.is_valid():
			cb.call())


func _vanish(on: bool) -> void:
	if is_instance_valid(_pivot):
		_pivot.visible = not on
	if is_instance_valid(_shadow):
		_shadow.visible = not on


func is_invulnerable() -> bool:
	return super.is_invulnerable() or not _pivot.visible


func _travel(to: Vector3) -> void:
	_jump_cut(to, _arrive)


func _clear_hazards() -> void:
	super._clear_hazards() # 取景框、分身、地上的胶片都登记在 _extras 里，一起收
	_ghosts.clear()
	_finder = null
	_vanish(false)


## 连切三个机位，每个机位闪一张
func _cuts(left: int) -> void:
	_jump_cut(_travel_spot(4.6, 6.2), func() -> void:
		_set_pose("flash")
		if _rig != null:
			_rig.t = 0.30
		_face(_pp())
		var dir: Vector3 = _dir_to(_pp())
		var from: Vector3 = global_position
		if _neg != null:
			FilmFx.star(self, _lamp(), 0.40, 2.0)
		_zone(Shape.CONE, from, dir, {"radius": 8.0, "half_angle": 0.46}, 0.70, 14, "cut", func(_l: bool) -> void:
			_pop_flash(from, dir, 8.0, 0.46, to_global(_lamp()))
			if left > 1:
				_after(0.14, func() -> void: _cuts(left - 1))
				return
			_set_pose("idle")
			_finish(1.5)))


# --- 双重曝光：同一张底片拍了好几次，几个他一起按快门 ---
func _double() -> void:
	_say("双重曝光", 1.3, PALE)
	var n: int = 4 if phase == 2 else 3
	var spots: Array[Vector3] = []
	for i: int in range(n): # 从左、上、右围过来，不站到屏幕下面（会被血条盖住）
		var a: float = PI + lerpf(-1.85, 1.85, float(i) / (n - 1)) + randf_range(-0.12, 0.12)
		spots.append(_inside(_pp() + Vector3(sin(a), 0, cos(a)) * 7.2, 1.6))
	spots.shuffle()
	_jump_cut(spots[0], func() -> void:
		_set_pose("flash")
		_face(_pp())
		for i: int in range(n):
			var from: Vector3 = _ground(spots[i])
			var dir: Vector3 = Vector3(_pp().x - from.x, 0, _pp().z - from.z).normalized()
			var eye: Vector3 = from + Vector3.UP * sprite_height * 0.95 + dir * 0.6
			if i > 0:
				_make_ghost(from)
				if _neg != null:
					_neg.negative(3, from, Vector3.FORWARD, 0.0, 2.6, 0.03, 0.04, 0.14)
			if _neg != null:
				FilmFx.star(get_parent() as Node3D, (get_parent() as Node3D).to_local(eye), 0.62, 2.0)
			_zone(Shape.CONE, from, dir, {"radius": 12.5, "half_angle": 0.27}, 1.05, 15, "double", func(_l: bool) -> void:
				_pop_flash(from, dir, 12.5, 0.27, eye, i == 0))
		_after(1.20, _drop_ghosts)
		_after(1.35, func() -> void:
			_set_pose("idle")
			_finish(1.5)))


func _make_ghost(at: Vector3) -> void:
	var g := Node3D.new()
	get_parent().add_child(g)
	g.global_position = at
	if _rig != null:
		var r := BossRig.new()
		g.add_child(r)
		r.setup(load(art_dir + "/model.glb") as PackedScene, sprite_height, 0.0, src_prefix)
		r._nega = 0.0 if phase == 2 else 1.0 # 分身和本尊黑白相反
		r.yaw = atan2(_pp().x - at.x, _pp().z - at.z)
		r.play("flash")
		g.set_meta("rig", r)
	else:
		var s: Sprite3D = _art_sprite("flash", sprite_height)
		s.pixel_size = _px * float(pose_scale["flash"])
		s.scale.y = PoliceSprite.VIEW_TALL
		s.flip_h = _pp().x < at.x
		s.modulate = Color(2.2, 2.1, 1.8, 0.72)
		g.add_child(s)
	_ghosts.append(g)
	_extras.append(g)


func _drop_ghosts() -> void:
	for g: Node3D in _ghosts:
		if is_instance_valid(g):
			if _neg != null:
				_neg.negative(3, g.global_position, Vector3.FORWARD, 0.0, 2.4, 0.03, 0.03, 0.14)
			_extras.erase(g)
			g.queue_free()
	_ghosts.clear()


func _on_tick(delta: float) -> void:
	for g: Node3D in _ghosts:
		if is_instance_valid(g) and g.has_meta("rig"):
			var r: BossRig = g.get_meta("rig")
			r.tick(minf(delta, 0.05), 0.0, atan2(_pp().x - g.global_position.x, _pp().z - g.global_position.z))
			r.place(0.0, Color(1, 1, 1, 0), 1.0, phase != 2)
	if is_instance_valid(_finder):
		_finder.follow(_pp(), delta)


# --- 别动：取景框套住你，数三二一；按快门那一下你在动，照片就糊，糊了就挨打 ---
func _hold(left: int, sec: float = 0.55) -> void:
	_set_pose("point")
	if _rig != null:
		_rig.play("aim")
	_say("笑一个。" if sec > 0.5 else "再来一张。", 1.3, PALE)
	_strafe(move_speed * 0.6, sec * 3.0)
	if not is_instance_valid(_finder):
		_finder = FilmFinder.new()
		get_parent().add_child(_finder)
		_extras.append(_finder)
	for i: int in range(3):
		_after(sec * i, func() -> void:
			if is_instance_valid(_finder):
				_finder.count(str(3 - i), 1.7 - 0.28 * i, i == 2)
			SFX.play("enemy_windup", -6.0, 1.6 + 0.2 * i))
	_after(sec * 3.0, func() -> void:
		var v: Vector3 = (_player as CharacterBody3D).velocity
		var blurred: bool = Vector2(v.x, v.z).length() > 1.2
		SFX.play("katana_slash", 0.0, 2.0)
		_photo(_pp())
		if blurred:
			_hit(17, global_position, "hold")
			FX.add_trauma(0.3)
		if left > 1:
			_after(0.35, func() -> void: _hold(left - 1, 0.42))
			return
		if is_instance_valid(_finder):
			_extras.erase(_finder)
			_finder.queue_free()
		_finder = null
		_set_pose("idle")
		_say("糊了。" if blurred else "……这张不错。", 1.3, PALE)
		_finish(1.0 if blurred else 2.0)) # 站住了，他会愣着欣赏一会儿


# --- 拉片：压低身子滑过去，身后拖出一条胶片；几条交叉铺好，最后一起剪断 ---
func _reel(left: int, lines: Array) -> void:
	_set_pose("rage")
	if _rig != null:
		_rig.play("glide")
	_face(_pp())
	var from: Vector3 = global_position
	var dir: Vector3 = _dir_to(_pp())
	var len: float = maxf(minf(_dist(_pp()) + 5.0, _edge(from, dir)), 3.0)
	_zone(Shape.RECT, from, dir, {"width": 2.6, "length": len}, 0.62, 15, "reel", func(_l: bool) -> void:
		var strip: MeshInstance3D = FilmFx.whip(get_parent() as Node3D, from, dir, len, 1.9, 0.22, true) if _neg != null else null
		if strip != null:
			_extras.append(strip)
		lines.append([from, dir, len, strip])
		SFX.play("flail_whirl", 1.0, 1.3)
		FX.add_trauma(0.2)
		_move_to(from + dir * len, 0.24, 0.0, func() -> void:
			if left > 1:
				_after(0.10, func() -> void: _reel(left - 1, lines))
			else:
				_after(0.20, func() -> void: _splice(lines)), Color(PALE, 0.5)))


func _splice(lines: Array) -> void:
	_set_pose("flash")
	_say("剪！", 1.0, PALE)
	for i: int in range(lines.size()):
		var q: Array = lines[i]
		_zone(Shape.RECT, q[0], q[1], {"width": 2.4, "length": q[2]}, 0.95, 15, "splice", func(_l: bool) -> void:
			if _neg != null:
				_neg.negative(1, q[0], q[1], 1.2, q[2], 0.05, 0.10, 0.26)
				if is_instance_valid(q[3]):
					_extras.erase(q[3])
					FilmFx.yank(q[3] as MeshInstance3D)
			else:
				_stroke(q[0], q[1], q[2], 1.7, Color(DARK, 0.95), 0.5)
			if i == 0:
				SFX.play("glass_break", 0.0, 1.3)
				FX.add_trauma(0.4))
	_after(1.05, func() -> void:
		_set_pose("idle")
		_finish(1.5))


## 从 from 朝 dir 走多远会碰到画框
func _edge(from: Vector3, dir: Vector3) -> float:
	var tx: float = ((HW - 1.4) * signf(dir.x) - from.x) / dir.x if absf(dir.x) > 0.01 else 999.0
	var tz: float = ((HD - 1.4) * signf(dir.z) - from.z) / dir.z if absf(dir.z) > 0.01 else 999.0
	return minf(tx, tz)


# --- 快门连拍：取景框一个个套到人身上，人绕着你走 ---
func _shots() -> void:
	_set_pose("point")
	_face(_pp())
	var n: int = 9 if phase == 2 else 6
	_strafe(move_speed * 0.9, 0.3 * n + 0.6)
	for i: int in range(n):
		_after(0.3 * i, func() -> void:
			var at: Vector3 = _aim(i)
			_zone(Shape.RECT, at + Vector3(0, 0, 1.7), Vector3(0, 0, -1), {"width": 4.6, "length": 3.4}, 0.8, 13, "shot", func(_l: bool) -> void:
				SFX.play("katana_slash", -4.0, 2.0)
				_photo(at)))
	_after(0.3 * n + 1.0, func() -> void:
		_set_pose("idle")
		_finish(1.1))


## 拍完留一张黑白照片在地上，慢慢淡掉
func _photo(at: Vector3) -> void:
	if _neg != null:
		FilmFx.star(self, _lens(), 0.0, 1.5)
		_neg.negative(1, at + Vector3(0, 0, 1.7), Vector3(0, 0, -1), 2.3, 3.4, 0.03, 0.05, 0.12)
		FilmFx.photo(get_parent() as Node3D, at)
		FX.add_trauma(0.12)
		return
	_stroke(at + Vector3(0, 0, 1.75), Vector3(0, 0, -1), 3.5, 4.7, Color(PALE, 0.95), 1.4)
	_stroke(at + Vector3(0, 0.004, 1.3), Vector3(0, 0, -1), 2.6, 4.0, Color(DARK, 0.95), 1.4)
	FX.add_trauma(0.12)


# --- 反相：左半边、右半边轮着变 ---
func _invert() -> void:
	_set_pose("flash")
	_say("黑的变白，白的变黑", 1.4, PALE)
	var n: int = 4 if phase == 2 else 3
	var side: float = 1.0 if _pp().x > 0.0 else -1.0
	_strafe(move_speed * 0.7, 1.05 * n)
	for i: int in range(n):
		_after(1.05 * i, func() -> void:
			var s: float = side * (1.0 if i % 2 == 0 else -1.0)
			_zone(Shape.RECT, Vector3(s * HW * 0.5, 0, HD), Vector3(0, 0, -1), {"width": HW, "length": HD * 2.0}, 1.0, 19, "invert", func(_l: bool) -> void:
				if _neg != null:
					_neg.negative(1, Vector3(s * HW * 0.5, 0, HD), Vector3(0, 0, -1), HW * 0.5, HD * 2.0, 0.04, 0.26, 0.34)
				else:
					_stroke(Vector3(s * HW * 0.5, 0, HD), Vector3(0, 0, -1), HD * 2.0, HW, Color(PALE, 0.85), 0.5)
				SFX.play("sledge_slam", 0.0, 1.2)
				FX.add_trauma(0.4)))
	_after(1.05 * n + 0.5, func() -> void:
		_set_pose("idle")
		_finish(1.4))


# --- 胶片鞭：身上的胶卷朝四面八方甩出去，转个角度再来一次 ---
func _film() -> void:
	_set_pose("rage")
	if _rig != null:
		_rig.play("whirl")
	var at: Vector3 = global_position
	var arms: int = 6 if phase == 2 else 5
	var base: float = atan2(_dir_to(_pp()).x, _dir_to(_pp()).z)
	for r: int in range(3 if phase == 2 else 2):
		_after(0.85 * r, func() -> void:
			for i: int in range(arms):
				var a: float = base + TAU * (i + 0.5 * r) / arms
				var d := Vector3(sin(a), 0, cos(a))
				_zone(Shape.RECT, at, d, {"width": 2.0, "length": 15.0}, 0.8, 15, "film", func(_l: bool) -> void:
					if _neg != null:
						FilmFx.whip(get_parent() as Node3D, at, d, 15.0, 1.7)
						return
					_stroke(at, d, 15.0, 1.7, Color(DARK, 0.95), 0.9)
					for k: int in range(7):
						_stroke(at + d * (1.2 + 2.0 * k) + Vector3.UP * 0.004, d, 1.3, 1.1, Color(PALE, 0.95), 0.9))
			_after(0.8, func() -> void:
				SFX.play("flail_whirl", 1.0, 1.1)
				FX.add_trauma(0.3)))
	_after((3 if phase == 2 else 2) * 0.85 + 0.6, func() -> void:
		_set_pose("idle")
		_finish(1.3))


# --- 大招：整张底片曝光 ---
func _ultimate() -> void:
	_set_pose("flash")
	_move_to(Vector3(0, 0, -8.0), 0.4, 3.0, Callable())
	var rounds: int = 3 if phase == 2 else 2
	for r: int in range(rounds):
		if r > 0: # 每曝光一次换一个机位
			_after(0.6 + 2.5 * r - 0.34, func() -> void: _jump_cut(Vector3(9.0 if r % 2 == 1 else -9.0, 0, -7.0), func() -> void: _set_pose("flash")))
		_after(0.6 + 2.5 * r, func() -> void: _cover_round(1, 3 - mini(r, 2), 2.2 if r == 0 else 1.9, 26, "expose", "glass_break"))
		if _neg != null: # 曝光那一下整张画面翻负片
			_after(0.6 + 2.5 * r + (2.2 if r == 0 else 1.9), func() -> void: _neg.negative(2, Vector3.ZERO, Vector3.FORWARD, 0.0, 0.0, 0.07, 0.10, 0.40))
	_after(0.6 + 2.5 * rounds + 0.3, func() -> void:
		_set_pose("idle")
		_say("没胶卷了……", 1.6, PALE)
		_finish(2.4))
