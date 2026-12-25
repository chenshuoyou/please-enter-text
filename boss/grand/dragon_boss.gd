class_name DragonBoss
extends GrandBoss
## 墨龙：一条没点眼睛的水墨龙，身子一节一节跟着头走，能钻进墨里再从脚下窜出来。
## 招式：遁墨 / 穿堂 / 喷墨 / 龙爪 / 圈地（绕着你游一圈，圈边和圈心轮着炸）；二阶段「点睛」后变红；大招：盘龙。

const N := 13
const GAP := 1.45
const INK_COL := Color(0.07, 0.07, 0.09, 0.8)

var _head: Sprite3D
var _segs: Array[Sprite3D] = []
var _trail: PackedVector3Array = []
var _awake: bool = false
var _mouth: float = 0.0
var _dive: float = 0.0 # 0 在地面上 1 完全在墨里
var _dive_to: float = 0.0
var _puddle: MeshInstance3D
var _coil: bool = false
var _coil_a: float = 0.0
var _swim: float = 0.0
var _skin: DragonSkin = null # 立体皮（--boss3d）


func _init() -> void:
	kind = "墨龙"
	src_prefix = "dragon"
	art_dir = "res://boss/art_boss/dragon"
	sprite_height = 3.0
	hit_radius = 1.6
	move_speed = 5.0
	keep_dist = 3.4
	roams = false # 龙自己会游
	zone_tint = Color("#c4281e")
	ult_name = "盘龙吞江"
	ult_sub = "看它绕到哪"


func _ready() -> void:
	super._ready()
	_sprite.visible = false
	_head = _part("head", 3.1, 9)
	for i: int in range(N):
		_segs.append(_part("tail" if i == N - 1 else "body", 1.75 if i < N - 1 else 2.0, 7 - (i % 2)))
	for i: int in range(2):
		var claw: Sprite3D = _part("claw", 1.7, 5)
		claw.set_meta(&"at", 3 + i * 4)
		_segs.append(claw)
	if DragonSkin.ready_art():
		_skin = DragonSkin.new()
		add_child(_skin)
		for s: Sprite3D in _segs:
			s.layers = 0
		_head.layers = 0
	_puddle = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE * 7.0
	_puddle.mesh = pm
	var mat := ShaderMaterial.new()
	mat.shader = POOL_SHADER
	mat.render_priority = 1
	mat.set_shader_parameter("tint", INK_COL)
	mat.set_shader_parameter("seed", 3.0)
	_puddle.material_override = mat
	_puddle.position.y = 0.07
	_puddle.visible = false
	add_child(_puddle)


func _part(pose: String, height: float, prio: int) -> Sprite3D:
	var sp := Sprite3D.new()
	sp.texture = _get_tex(pose)
	sp.pixel_size = height / float(sp.texture.get_height())
	sp.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	sp.shaded = false
	sp.double_sided = true
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sp.render_priority = prio
	sp.top_level = true
	add_child(sp)
	return sp


func _on_intro() -> void:
	_timer = 2.0
	_after(0.7, func() -> void:
		_mouth = 1.2
		SFX.play("moto_rev", 3.0, 0.4)
		_say("……", 1.4))


func _on_phase2() -> void:
	_timer = 2.4
	_dive_to = 0.0
	_banner("画龙点睛", "它睁眼了")
	_after(0.9, func() -> void:
		_awake = true
		_mouth = 1.5
		_head.texture = _get_tex("head_awake")
		_head.pixel_size = 3.5 / float(_head.texture.get_height())
		for s: Sprite3D in _segs:
			s.modulate = Color(1.0, 0.80, 0.74)
		ArcanaFX.flash_light(get_parent() as Node3D, global_position + Vector3.UP * 2.0, Color("#ffcf3f"), 18.0, 14.0, 0.7)
		_impact(global_position, 6.0, 0.8)
		SFX.play("moto_rev", 5.0, 0.35))


# --- 身子：头走过的路记下来，每一节踩着同一条路走 ---
func _tick_visual(delta: float) -> void:
	super._tick_visual(delta)
	if _head == null or _state == State.DEAD:
		return
	_swim += delta
	_dive = move_toward(_dive, _dive_to, delta * 4.0)
	_mouth = maxf(0.0, _mouth - delta)
	if _coil:
		_coil_a += delta * 1.55
	var bob: float = 1.7 + sin(_swim * 2.4) * 0.35 + _air
	var hp3: Vector3 = global_position + Vector3.UP * lerpf(bob, -2.6, _dive)
	if _trail.is_empty():
		for i: int in range(N * 12):
			_trail.append(hp3 + Vector3(-0.15 * i, 0, -0.05 * i))
	elif _trail[0].distance_to(hp3) > 0.12:
		_trail.insert(0, hp3)
		if _trail.size() > 260:
			_trail.resize(260)
	else:
		_trail[0] = hp3
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var b: Basis = cam.global_transform.basis.orthonormalized()
	var pts: Array[Vector3] = _along(N + 1)
	# 头
	var look: Vector3 = (hp3 - pts[0])
	if _state == State.CHASE or _state == State.RECOVER or look.length() < 0.05:
		look = _pp() - hp3 if is_instance_valid(_player) else Vector3.RIGHT
	_orient(_head, hp3, look, b, 1.0)
	if not _awake:
		_head.texture = _get_tex("head_open" if _mouth > 0.0 else "head")
	var hot: Color = Color(3.0, 2.6, 2.4) if _flash > 0.0 else Color.WHITE
	_head.modulate = Color(hot, clampf(1.0 - _dive * 1.4, 0.0, 1.0))
	var prev: Vector3 = hp3
	for i: int in range(N):
		var s: Sprite3D = _segs[i]
		var p: Vector3 = pts[i] + Vector3.UP * sin(_swim * 3.2 - i * 0.55) * 0.28
		var taper: float = lerpf(1.0, 0.55, float(i) / float(N))
		_orient(s, p, prev - p, b, taper)
		var a: float = clampf((p.y + 0.9) / 1.0, 0.0, 1.0)
		s.modulate.a = a
		prev = p
	for i: int in range(N, _segs.size()):
		var k: int = int(_segs[i].get_meta(&"at"))
		var at: Vector3 = _segs[k].global_position + Vector3.DOWN * 0.9
		_segs[i].global_transform = Transform3D(b.scaled(Vector3.ONE * 0.9), at)
		_segs[i].flip_h = _head.flip_v
		_segs[i].modulate.a = _segs[k].modulate.a
	if _skin != null:
		var line: Array[Vector3] = [hp3]
		for i: int in range(N):
			line.append(_segs[i].global_position)
		_skin.follow(line, look, _awake, _mouth, _flash, delta)
	_puddle.visible = _dive > 0.05
	_puddle.scale = Vector3(1, 1, 1) * maxf(0.05, _dive)
	_shadow.visible = _dive < 0.5


func _along(count: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var need: float = GAP * 0.85
	var acc: float = 0.0
	for i: int in range(_trail.size() - 1):
		var a: Vector3 = _trail[i]
		var c: Vector3 = _trail[i + 1]
		var d: float = a.distance_to(c)
		while acc + d >= need and out.size() < count:
			out.append(a.lerp(c, (need - acc) / maxf(d, 0.0001)))
			need += GAP * lerpf(1.0, 0.62, float(out.size()) / float(N))
		acc += d
		if out.size() >= count:
			return out
	while out.size() < count:
		out.append(_trail[_trail.size() - 1])
	return out


## 贴图朝右画的：在镜头平面里转到行进方向；朝左时上下翻，保证背鳍朝上
func _orient(sp: Sprite3D, at: Vector3, dir: Vector3, cam_b: Basis, s: float) -> void:
	var x: float = dir.dot(cam_b.x)
	var y: float = dir.dot(cam_b.y)
	var ang: float = atan2(y, x) if absf(x) + absf(y) > 0.001 else 0.0
	sp.flip_v = absf(ang) > PI * 0.5
	sp.global_transform = Transform3D((cam_b * Basis(Vector3(0, 0, 1), ang)).scaled(Vector3.ONE * s), at)


func _chase(delta: float) -> void:
	# 龙不走直线，绕着弧游过来
	var d: float = _dist(_pp())
	var dir: Vector3 = _dir_to(_pp())
	if d > keep_dist:
		dir = dir.rotated(Vector3.UP, sin(_swim * 1.7) * 0.9)
	else:
		dir = dir.rotated(Vector3.UP, PI * 0.55)
	global_position = _ground(_clamp_pos(global_position + dir * move_speed * (1.3 if phase == 2 else 1.0) * delta))


func is_invulnerable() -> bool:
	return super.is_invulnerable() or _dive > 0.6


func _choose(dist: float) -> String:
	if dist < 5.0:
		return _pick({"dive": 1.2, "claw": 1.2, "breath": 0.7, "rush": 0.6, "ring": 1.0})
	return _pick({"rush": 1.3, "breath": 1.1, "dive": 1.0, "claw": 0.5, "ring": 1.0})


func _attack(id: String) -> void:
	match id:
		"dive":
			_dive_strike(3 if phase == 2 else 2)
		"rush":
			_rush(3 if phase == 2 else 2)
		"breath":
			_breath()
		"claw":
			_claw()
		"ring":
			_ring(3 if phase == 2 else 2)
		_:
			_finish(0.5)


# --- 遁墨：沉进墨里，墨迹追着人跑，然后从脚下窜出来 ---
func _dive_strike(left: int) -> void:
	_dive_to = 1.0
	SFX.play("fish_slap", 2.0, 0.6)
	FX.spawn_dust(global_position + Vector3.UP * 0.3, Vector3.UP, 14, Color("#222226"), Vector3(1.2, 0.2, 1.2))
	_after(0.45, func() -> void:
		_move_to(_inside(_pp()), 0.45, 0.0, func() -> void:
			var at: Vector3 = _inside(_pp())
			_move_to(at, 0.25, 0.0, Callable())
			_zone(Shape.CIRCLE, at, Vector3.FORWARD, {"radius": 3.3}, 0.8, 20, "burst", func(_l: bool) -> void:
				global_position = at
				_dive_to = 0.0
				_dive = 0.45
				_mouth = 0.8
				_impact(at, 3.6, 0.5)
				SFX.play("moto_rev", 2.0, 0.5)
				for i: int in range(6):
					_ink_drop(at + Vector3.UP, at + Vector3(cos(TAU * i / 6.0), 0, sin(TAU * i / 6.0)) * 4.4, 0.6)
				_move_to(at + Vector3(randf_range(-6, 6), 0, randf_range(-4, 4)), 0.55, 3.2, func() -> void:
					if left > 1:
						_dive_strike(left - 1)
					else:
						_finish(1.6)))))


func _ink_drop(from: Vector3, to: Vector3, sec: float) -> void:
	var s := SphereMesh.new()
	s.radius = 0.32
	s.height = 0.7
	var land: Vector3 = _inside(to, 0.5)
	_lob(_mesh(s, Color("#17171a"), true), from, land, sec, func(p: Vector3) -> void:
		_pool(p, 1.3, 3.2, INK_COL, 3, "ink", 0.55))


# --- 穿堂：贴着地从擂台一头冲到另一头 ---
func _rush(left: int) -> void:
	var side: float = -1.0 if global_position.x < _pp().x else 1.0
	var start: Vector3 = _inside(Vector3(side * (HW - 1.5), 0, _pp().z + randf_range(-3, 3)), 1.5)
	_move_to(start, 0.4, 2.2, func() -> void:
		var dir: Vector3 = _dir_to(_pp())
		dir = Vector3(-side, 0, clampf(dir.z / maxf(absf(dir.x), 0.3), -0.6, 0.6)).normalized()
		_mouth = 1.4
		SFX.play("enemy_windup", 2.0, 0.6)
		_zone(Shape.RECT, start, dir, {"width": 3.2, "length": 32.0}, 0.8, 20, "rush", func(_l: bool) -> void:
			SFX.play("moto_rev", 4.0, 0.5)
			FX.add_trauma(0.4)
			_stroke(start, dir, 32.0, 2.4, Color(0.08, 0.08, 0.1, 0.5), 2.0)
			_smash_props(start + dir * 10.0, 3.0)
			_move_to(start + dir * 31.0, 0.42, 0.0, func() -> void:
				if left > 1:
					_after(0.15, func() -> void: _rush(left - 1))
				else:
					_finish(1.5))))


# --- 喷墨：一串墨弹追着落，墨洼里走不快 ---
func _breath() -> void:
	var n: int = 12 if phase == 2 else 8
	for i: int in range(n):
		_after(0.3 + 0.13 * i, func() -> void:
			_mouth = 0.4
			var to: Vector3 = _aim(i)
			_zone(Shape.CIRCLE, to, Vector3.FORWARD, {"radius": 1.5, "tint": Color("#5a1512")}, 0.75, 11, "spit", Callable())
			var fire: bool = _awake and i % 2 == 0
			var s := SphereMesh.new()
			s.radius = 0.45
			s.height = 0.9
			_lob(_mesh(s, Color("#e2401f") if fire else Color("#17171a"), true), _head.global_position, to, 0.75, func(p: Vector3) -> void:
				_impact(p, 1.4, 0.08, false)
				_pool(p, 1.4, 4.0, Color(0.9, 0.25, 0.08, 0.7) if fire else INK_COL, 4, "fire" if fire else "ink", 0.5)))
	_after(0.3 + 0.13 * n + 1.0, func() -> void: _finish(1.1))


# --- 圈地：绕着你飞快游一圈，墨线画成一个圆；圆边先炸，圆心后炸，最后圈外再落一层 ---
var _ring_c: Vector3 = Vector3.ZERO
var _ring_left: float = 0.0
var _ring_a: float = 0.0


func _ring(left: int) -> void:
	_ring_c = _inside(_pp(), 6.0)
	_ring_a = atan2(global_position.x - _ring_c.x, global_position.z - _ring_c.z)
	_ring_left = 1.05
	_mouth = 0.6
	SFX.play("moto_rev", 1.0, 0.7)
	_zone(Shape.RING, _ring_c, Vector3.FORWARD, {"radius": 7.4, "inner": 4.6}, 1.1, 16, "ring", func(_l: bool) -> void:
		FX.add_trauma(0.35)
		SFX.play("sledge_slam", 0.0, 0.9)
		for i: int in range(8):
			var d := Vector3.BACK.rotated(Vector3.UP, TAU * i / 8.0)
			FX.spawn_dust(_ring_c + d * 6.0 + Vector3.UP * 0.2, Vector3.UP, 7, Color("#222226"), Vector3(1.0, 0.1, 1.0)))
	_after(0.55, func() -> void:
		_zone(Shape.CIRCLE, _ring_c, Vector3.FORWARD, {"radius": 4.4}, 1.15, 18, "ring_core", func(_l: bool) -> void:
			_impact(_ring_c, 4.4, 0.45)
			for i: int in range(4 if phase == 2 else 0):
				_ink_drop(_ring_c + Vector3.UP, _ring_c + Vector3.BACK.rotated(Vector3.UP, TAU * i / 4.0) * 3.0, 0.5)))
	_after(1.15, func() -> void: _box_in(3))
	_after(2.15, func() -> void:
		if left > 1:
			_ring(left - 1)
		else:
			_finish(1.4))


# --- 龙爪：天上按下来三只大爪子 ---
func _claw() -> void:
	SFX.play("enemy_windup", 1.0, 0.8)
	for i: int in range(4 if phase == 2 else 3):
		_after(0.5 * i, func() -> void:
			var at: Vector3 = _aim(1 if i % 2 == 1 else 0) # 一爪按脚下，一爪按在前头
			if i == 2:
				_box_in(3)
			var sp: Sprite3D = _art_sprite("claw", 4.6)
			sp.render_priority = 10
			DollSkin.wrap(sp, {"claw.png": art_dir + "/claw.glb"}, "idle")
			_drop(sp, at, 0.72, 13.0)
			_zone(Shape.CIRCLE, at, Vector3.FORWARD, {"radius": 2.5}, 0.72, 18, "claw", func(_l: bool) -> void:
				_impact(at, 2.8, 0.35)
				for k: int in range(3):
					var d := Vector3(0.45 * (k - 1), 0, 1).normalized()
					_streak(at - d * 2.4, d, 5.0, 0.8, INK, 0.4, 0.2)
				var stay: Sprite3D = _art_sprite("claw", 4.6)
				get_parent().add_child(stay)
				DollSkin.wrap(stay, {"claw.png": art_dir + "/claw.glb"}, "idle")
				stay.global_position = at
				_extras.append(stay)
				var tw: Tween = stay.create_tween()
				tw.tween_interval(0.25)
				tw.tween_property(stay, "global_position:y", 14.0, 0.35).set_ease(Tween.EASE_IN)
				tw.tween_callback(stay.queue_free)))
	_after(2.7, func() -> void: _finish(1.2))


# --- 大招：绕着擂台盘旋，一口一口往中间咬；最后从中间冲出来 ---
func _ultimate() -> void:
	_coil = true
	_coil_a = atan2(global_position.z, global_position.x)
	var shots: int = 11 if phase == 2 else 8
	for i: int in range(shots):
		_after(0.9 + 0.48 * i, func() -> void:
			_mouth = 0.5
			var from: Vector3 = global_position
			var dir: Vector3 = _dir_to(_pp()) if i % 2 == 0 else _dir_to(C)
			_zone(Shape.RECT, from, dir, {"width": 2.2, "length": 30.0}, 0.75, 15, "beam", func(_l: bool) -> void:
				_stroke(from, dir, 30.0, 1.7, Color(0.08, 0.08, 0.1, 0.65), 0.9)
				_streak(from, dir, 30.0, 2.2, Color("#ff5a2a") if _awake else Color("#2a2a30"), 0.35, 0.9)
				FX.add_trauma(0.2)
				SFX.play("katana_slash", 1.0, 0.6)))
	_after(0.9 + 0.48 * shots + 0.6, func() -> void:
		_coil = false
		_dive_strike(1))


func _on_tick(delta: float) -> void:
	if _ring_left > 0.0 and _state == State.ATTACK:
		_ring_left -= delta
		_ring_a += delta * TAU / 1.0
		global_position = _ground(global_position.lerp(_ring_c + Vector3(sin(_ring_a), 0, cos(_ring_a)) * 6.0, 1.0 - exp(-14.0 * delta)))
	if _coil:
		var to := Vector3(cos(_coil_a) * (HW - 2.0), 0, sin(_coil_a) * (HD - 2.0))
		global_position = _ground(global_position.lerp(to, 1.0 - exp(-5.0 * delta)))


func _begin_phase2() -> void:
	_coil = false
	super._begin_phase2()


func _die() -> void:
	if _state != State.DEAD:
		_sprite.texture = _get_tex("head_awake")
		for s: Sprite3D in _segs:
			var tw: Tween = s.create_tween()
			tw.tween_interval(randf_range(0.0, 0.7))
			tw.tween_callback(func() -> void:
				FX.spawn_dust(s.global_position, Vector3.UP, 10, Color("#202024"), Vector3(0.7, 0.4, 0.7))
				s.visible = false)
		_head.visible = false
		if _skin != null:
			_skin.visible = false
		_sprite.visible = true
		_sprite.pixel_size = 3.4 / float(_sprite.texture.get_height())
	super._die()
