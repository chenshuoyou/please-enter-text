class_name WaveBoss
extends GrandBoss
## 浪里恶鬼：一整道大浪戴上鬼面具站了起来。
## 招式：浪爪 / 横浪（留一个缺口）/ 拍岸 / 泡沫弹 / 潜水 / 漩涡；大招：千里浪，一道接一道。
## 走位靠潜：整个人化进地里，只剩一团影子和水花，再从别处冒出来。

const SEA := Color("#3f7fc0")
const FOAM := Color("#fbf4e0")

var _sunk: float = 0.0 # 0 在地面上 1 完全沉下去
var _sink_to: float = 0.0
var _hunt: float = 0.0 # 还要在水下追几秒
var _wake_t: float = 0.0
var _pool_left: float = 0.0 # 漩涡还剩几秒
var _pool_at: Vector3 = Vector3.ZERO
var _pool_tick: float = 0.0
var _pool_mat: ShaderMaterial = null
var _pool_ph: float = 0.0


func _init() -> void:
	kind = "浪里恶鬼"
	src_prefix = "wave"
	art_dir = "res://boss/art_boss/wave"
	sprite_height = 5.2
	hit_radius = 1.9
	move_speed = 4.2
	keep_dist = 3.4
	rage_walk = true
	pose_scale = {"claw": 1.0, "crash": 1.0, "rage": 1.02}
	zone_tint = Color("#ff4a2a")
	ult_name = "千里浪"
	ult_sub = "找浪的缺口"


func _on_intro() -> void:
	_timer = 1.8
	_after(0.6, func() -> void: _say("海，来收房租了", 2.2, FOAM))


func _on_phase2() -> void:
	_set_pose("rage")
	_say("面具！我的面具！！", 2.0, Color("#ffd75e"))
	SFX.play("wood_break", 4.0, 0.7)


func _choose(dist: float) -> String:
	if dist < 5.0:
		return _pick({"claw": 1.4, "dive": 1.0, "crash": 0.8, "whirl": 0.8, "surge": 0.7, "foam": 0.3})
	return _pick({"dive": 1.3, "surge": 1.1, "crash": 1.0, "whirl": 1.0, "foam": 0.8, "claw": 0.4})


func _attack(id: String) -> void:
	match id:
		"claw":
			_claw(3 if phase == 2 else 2)
		"surge":
			_set_pose("crash")
			_surge(1.0 if _pp().x < global_position.x else -1.0, _pp().z)
			if phase == 2:
				_after(1.5, func() -> void: _surge(1.0 if randf() < 0.5 else -1.0, _pp().z))
			_after(3.6 if phase == 2 else 2.6, func() -> void:
				_set_pose("idle")
				_finish(1.2))
		"crash":
			_crash(2 if phase == 2 else 1)
		"foam":
			_foam()
		"dive":
			_dive_hunt(3 if phase == 2 else 2)
		"whirl":
			_whirlpool()
		_:
			_finish(0.5)


# --- 浪爪：左一下右一下，边挠边往前扑 ---
func _claw(left: int) -> void:
	_set_pose("claw")
	_face(_pp())
	SFX.play("enemy_windup", 1.0, 1.0)
	var dir: Vector3 = _dir_to(_pp())
	var from: Vector3 = global_position
	_zone(Shape.CONE, from, dir, {"radius": 6.2, "half_angle": 0.85}, 0.75, 18, "claw", func(_l: bool) -> void:
		_impact(from + dir * 3.2, 3.2, 0.35)
		SFX.play("katana_slash", 2.0, 0.6)
		for i: int in range(4):
			_streak(from + dir.rotated(Vector3.UP, -0.55 + i * 0.36) * 1.5, dir.rotated(Vector3.UP, -0.55 + i * 0.36), 5.0, 0.7, FOAM, 0.3, 0.9)
		_move_to(_inside(from + dir * 3.0, 2.5), 0.2, 0.0, func() -> void:
			if left > 1:
				_after(0.12, func() -> void: _claw(left - 1))
			else:
				_set_pose("idle")
				_finish(1.2)))


# --- 横浪：一堵浪从一边推到另一边，中间留一个缺口 ---
func _surge(dir: float, aim_z: float) -> void:
	const SEG := 2.6
	var n: int = 10
	# 缺口不会正好在脚下，但一定跑得到
	var gap: int = clampi(roundi((aim_z + HD) / SEG + (3.0 if randf() < 0.5 else -3.0)), 1, n - 2)
	SFX.play("siren", -8.0, 0.5)
	# 预警只画两大块（缺口上下各一块），不再一段一个框
	for part: Array in [[0, gap - 1], [gap + 1, n]]:
		var cnt: int = int(part[1]) - int(part[0])
		if cnt > 0:
			_zone(Shape.RECT, Vector3(-dir * HW, 0, -HD + SEG * (int(part[0]) + cnt * 0.5)), Vector3(dir, 0, 0), {"width": SEG * cnt, "length": HW * 2.0}, 1.0, 0, "", Callable())
	for i: int in range(n):
		if i == gap or i == gap - 1:
			continue
		var z: float = -HD + SEG * (i + 0.5)
		_after(1.0, func() -> void:
			var sec: float = HW * 2.0 / 21.0
			var wave: Node3D = SeaFx.wall(SEG, 3.0, dir, sec) if SeaFx.enabled() else WorldRules.make_wave(SEG, 2.7, dir)
			_proj(wave, Vector3(-dir * HW, 0.0, z), {"vel": Vector3(dir * 21.0, 0, 0), "radius": 1.15, "dmg": 17, "key": "surge", "life": sec, "ghost": true, "on_end": func(_at: Vector3) -> void:
				if wave is SeaFx: (wave as SeaFx).leave_foam()}))
	_after(1.0, func() -> void:
		SFX.play("sledge_slam", 2.0, 0.6)
		FX.add_trauma(0.4))


# --- 拍岸：跳起来砸到人头上，砸完往外推两圈 ---
func _crash(left: int) -> void:
	_set_pose("crash")
	SFX.play("enemy_windup", 1.0, 0.7)
	var at: Vector3 = _inside(_pp(), 2.0)
	_box_in(4 if phase == 2 else 3, 11, 0.35)
	_zone(Shape.CIRCLE, at, Vector3.FORWARD, {"radius": 4.0}, 1.0, 22, "crash", func(_l: bool) -> void:
		_impact(at, 4.4, 0.7)
		if SeaFx.enabled():
			SeaFx.splash(get_parent() as Node3D, _ground(at), 0.8, 4.6, 3.4, 0.62, 30)
		else:
			FX.spawn_dust(at + Vector3.UP * 0.6, Vector3.UP, 20, FOAM, Vector3(3.0, 0.6, 3.0))
		for i: int in range(2):
			_after(0.3 * i, func() -> void:
				var r: float = 6.6 + 2.8 * i
				_zone(Shape.RING, at, Vector3.FORWARD, {"radius": r, "inner": r - 1.8}, 0.65, 12, "splash", func(_l2: bool) -> void:
					if SeaFx.enabled(): SeaFx.splash(get_parent() as Node3D, _ground(at), r - 2.2, r + 0.4, 1.5, 0.5, 0)
					else: FX.spawn_landing_ring(at, r)))
		if left > 1:
			_after(0.9, func() -> void: _crash(left - 1))
		else:
			_after(1.3, func() -> void:
				_set_pose("idle")
				_finish(1.4)))
	_after(0.45, func() -> void: _move_to(at, 0.55, 6.0, Callable()))


# --- 泡沫弹：一把一把往外撒 ---
func _foam() -> void:
	_set_pose("claw")
	var volleys: int = 4 if phase == 2 else 3
	_strafe(move_speed * 1.1, 0.35 + 0.5 * volleys)
	for v: int in range(volleys):
		_after(0.35 + 0.5 * v, func() -> void:
			_face(_pp())
			_squash = 0.8
			SFX.play("flail_whirl", 0.0, 1.3)
			var dir: Vector3 = _dir_to(_pp())
			for i: int in range(7):
				var d: Vector3 = dir.rotated(Vector3.UP, (i - 3) * 0.24 + (0.12 if v % 2 == 1 else 0.0))
				_proj(SeaFx.foam_ball(0.42) if SeaFx.enabled() else WorldRules.make_wave(0.5, 1.25, signf(d.x) if absf(d.x) > 0.05 else 1.0), global_position + d * 1.8 + Vector3.UP * 0.15, {"vel": d * 11.0, "radius": 0.5, "dmg": 10, "key": "foam", "life": 2.2}))
	_after(0.35 + 0.5 * volleys + 0.9, func() -> void:
		_set_pose("idle")
		_finish(1.1))


# --- 潜：化成一滩水 ---
func _sink(on: bool) -> void:
	_sink_to = 1.0 if on else 0.0
	SFX.play("flail_whirl", 0.0, 0.7 if on else 1.1)
	if SeaFx.enabled():
		SeaFx.splash(get_parent() as Node3D, _ground(global_position), 0.6, 3.0 if on else 3.8, 1.7 if on else 2.8, 0.45, 12 if on else 26)
	else:
		FX.spawn_landing_ring(global_position, 3.0)


func _tick_visual(delta: float) -> void:
	super._tick_visual(delta)
	_sunk = move_toward(_sunk, _sink_to, delta * 5.5)
	_pivot.position.y -= _sunk * sprite_height * 1.35
	_pivot.visible = _sunk < 0.98


func is_invulnerable() -> bool:
	return super.is_invulnerable() or _sunk > 0.6


func _clear_hazards() -> void:
	super._clear_hazards()
	_sink_to = 0.0
	_sunk = 0.0
	_hunt = 0.0
	_pool_left = 0.0


## 换位置：沉下去，从水下游过去
func _travel(to: Vector3) -> void:
	_set_pose("idle")
	_sink(true)
	_after(0.20, func() -> void:
		_move_to(to, 0.50, 0.0, func() -> void:
			_sink(false)
			_after(0.18, _arrive)))


# --- 潜水：影子在脚底下追，停住的那一下就要冲出来了 ---
func _dive_hunt(left: int) -> void:
	_set_pose("idle")
	_sink(true)
	_hunt = 1.35 if left > 1 else 1.1
	_after(_hunt, func() -> void:
		var at: Vector3 = _ground(global_position)
		_zone(Shape.CIRCLE, at, Vector3.FORWARD, {"radius": 3.7}, 0.68, 20, "dive", func(_l: bool) -> void:
			_set_pose("crash")
			if _rig != null:
				_rig.t = 0.62
			_sunk = 0.55
			_sink(false)
			_impact(at, 4.0, 0.55)
			if SeaFx.enabled():
				SeaFx.splash(get_parent() as Node3D, at, 1.0, 5.0, 3.6, 0.6, 34)
			if phase == 2:
				for i: int in range(8):
					var d := Vector3(sin(TAU * i / 8.0), 0, cos(TAU * i / 8.0))
					_proj(SeaFx.foam_ball(0.42) if SeaFx.enabled() else WorldRules.make_wave(0.5, 1.25, 1.0 if d.x >= 0.0 else -1.0), at + d * 2.2 + Vector3.UP * 0.15, {"vel": d * 10.0, "radius": 0.5, "dmg": 10, "key": "foam", "life": 1.6})
			if left > 1:
				_after(0.55, func() -> void: _dive_hunt(left - 1))
			else:
				_after(0.5, func() -> void:
					_set_pose("idle")
					_finish(1.6))))


func _on_tick(delta: float) -> void:
	if _sunk > 0.5: # 水下游的时候，地上一路冒水花
		_wake_t -= delta
		if _wake_t <= 0.0:
			_wake_t = 0.13
			if SeaFx.enabled():
				SeaFx.splash(get_parent() as Node3D, _ground(global_position), 0.35, 1.5, 0.75, 0.36, 0)
			else:
				FX.spawn_dust(global_position + Vector3.UP * 0.2, Vector3.UP, 4, FOAM, Vector3(0.8, 0.1, 0.8))
	if _hunt > 0.0:
		_hunt -= delta
		if _dist(_pp()) > 0.3:
			global_position = _ground(_clamp_pos(global_position + _dir_to(_pp()) * minf(7.4 * delta, _dist(_pp()))))
	if _pool_left > 0.0:
		_tick_whirl(delta)


# --- 漩涡：把人往中间拽，它自己绕着边上撒泡沫；转到最后整个炸开 ---
func _whirlpool() -> void:
	_set_pose("claw")
	_say("都下来吧", 1.3, FOAM)
	const R := 7.6
	const SEC := 4.0
	_pool_at = _inside(_pp() * 0.75, 6.0)
	_pool_left = SEC
	_pool_tick = 0.9
	_pool_ph = randf() * 5.0
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE * R * 2.0
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	_pool_mat = ShaderMaterial.new()
	_pool_mat.shader = preload("res://fx/sea/whirl.gdshader")
	_pool_mat.render_priority = 1
	mi.material_override = _pool_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(mi)
	mi.global_position = _ground(_pool_at) + Vector3.UP * 0.06
	_extras.append(mi)
	var m: ShaderMaterial = _pool_mat
	mi.create_tween().tween_method(func(k: float) -> void: m.set_shader_parameter("grow", k), 0.0, 1.0, 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	SFX.play("siren", -9.0, 0.45)
	_strafe(move_speed * 1.2, SEC)
	for v: int in range(3 if phase == 2 else 2):
		_after(0.9 + 0.9 * v, func() -> void:
			_set_pose("claw")
			var dir: Vector3 = _dir_to(_pp())
			for i: int in range(5):
				var d: Vector3 = dir.rotated(Vector3.UP, (i - 2) * 0.30)
				_proj(SeaFx.foam_ball(0.42) if SeaFx.enabled() else WorldRules.make_wave(0.5, 1.25, 1.0 if d.x >= 0.0 else -1.0), global_position + d * 1.8 + Vector3.UP * 0.15, {"vel": d * 9.0, "radius": 0.5, "dmg": 9, "key": "foam", "life": 1.8}))
	_after(SEC - 1.05, func() -> void:
		_zone(Shape.CIRCLE, _pool_at, Vector3.FORWARD, {"radius": 5.2}, 1.05, 21, "whirl", func(_l: bool) -> void:
			_pool_left = 0.0
			_impact(_pool_at, 5.0, 0.6)
			if SeaFx.enabled():
				SeaFx.splash(get_parent() as Node3D, _ground(_pool_at), 1.2, 6.2, 4.2, 0.7, 40)
			if is_instance_valid(mi):
				var tw: Tween = mi.create_tween()
				tw.tween_method(func(k: float) -> void: m.set_shader_parameter("gone", k), 0.0, 1.0, 0.45)
				tw.tween_callback(func() -> void:
					_extras.erase(mi)
					mi.queue_free())))
	_after(SEC + 0.3, func() -> void:
		_set_pose("idle")
		_finish(1.5))


func _tick_whirl(delta: float) -> void:
	_pool_left -= delta
	var late: float = 1.0 - clampf(_pool_left / 1.4, 0.0, 1.0)
	_pool_ph += delta * (0.55 + 0.9 * late)
	if _pool_mat != null:
		_pool_mat.set_shader_parameter("phase", _pool_ph)
	var d: float = _flat_dist(_pool_at, _pp())
	if d < 7.4:
		_pull(_pool_at, lerpf(3.6, 1.8, d / 7.4) * (0.75 if _pool_left < 1.05 else 1.0), delta) # 要炸的时候松一点，跑得出去
	_pool_tick -= delta
	if d < 1.5 and _pool_tick <= 0.0:
		_pool_tick = 0.7
		_hit(9, _pool_at, "whirl")


# --- 大招：左右左右，浪一道接一道，缺口每次都换地方 ---
func _ultimate() -> void:
	_set_pose("crash")
	_move_to(Vector3(0, 0, -9.0), 0.4, 4.0, Callable())
	var n: int = 6 if phase == 2 else 4
	for i: int in range(n):
		_after(0.7 + 1.45 * i, func() -> void: _surge(1.0 if i % 2 == 0 else -1.0, _pp().z))
	_after(0.7 + 1.45 * n + 1.7, func() -> void:
		_set_pose("idle")
		_say("呼……退潮了", 1.6, FOAM)
		_finish(2.4))
