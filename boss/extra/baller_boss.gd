class_name BallerBoss
extends CraftBoss
## 冰茶哥：原创街头篮球手，招牌道具是冰红茶。手艺是「运球」：球从不离手，走位是左右变向过人，
## 招式按运球的拍子来——拍子落在里圈就往外躲，落在外圈就往里钻。
## 一阶段：变向突破 / 节拍 / 接球 / 跳投 / 扣篮 / 喷茶；二阶段：抡篮筐、加冰，突破带假动作，扣两次。

const TEA := Color(0.55, 0.24, 0.05, 0.72)
const LEMON := Color("#ffd92e")
const GREEN := Color("#63e07a")

const LINES_SHOOT: Array[String] = ["后仰！", "这球有茶味", "空心，不沾边"]
const LINES_DUNK: Array[String] = ["扣！", "让一让，来咯", "地板有点软"]

const CLOCK_SEC := 5.0
const CLOCK_HITS := 8
var _clock: ShotClock = null
var _blocks: int = 0
var _block_ms: int = 0


func _init() -> void:
	kind = "冰茶哥"
	src_prefix = "baller"
	art_dir = "res://boss/extra/art/baller"
	sprite_height = 3.3
	hit_radius = 1.0
	move_speed = 4.6
	keep_dist = 2.8
	think_min = 0.5
	think_max = 0.85
	zone_tint = Color("#ff6a13")
	ult_name = "绝杀"
	ult_sub = "时间到之前封盖他"


func _on_intro() -> void:
	SFX.play("card_slot_full", 2.0)
	_after(0.55, func() -> void:
		_act("drink", "taunt")
		TeaFx.court(_layer(), global_position, 3.4, Vector3.BACK, 1.6)
		_say("先喝口冰红茶", 2.4, LEMON))
	_timer = 1.7


func _on_phase2() -> void:
	_act("hammer", "taunt")
	_say("篮筐我自带！", 1.8, LEMON)
	TeaFx.sheet(_layer(), global_position, Vector3.BACK, PI, 5.0, 2.2, 0.7)
	TeaFx.splash(_layer(), global_position + Vector3.UP * 1.5, 24, 8.0)


func _big_pose() -> void:
	_act("run", "run")
	super._big_pose()


func _layer() -> Node3D:
	return get_parent() as Node3D


func _ball(on: bool) -> void:
	if _rig != null:
		_rig.show_part("ball", on)


func _choose(dist: float) -> String:
	if phase == 1:
		if dist < 4.5:
			return _pick({"beat": 1.1, "dunk": 0.9, "spray": 1.0, "cross": 0.7, "catch": 0.6})
		return _pick({"cross": 1.2, "shoot": 1.0, "catch": 0.9, "dunk": 0.6, "beat": 0.4})
	if dist < 5.0:
		return _pick({"hammer": 1.4, "beat": 0.9, "dunk": 0.8, "spray": 0.6, "catch": 0.6})
	return _pick({"cross": 1.2, "shoot": 0.9, "ice": 0.9, "catch": 0.8, "dunk": 0.7})


func _attack(id: String) -> void:
	match id:
		"cross": _cross()
		"beat": _beat(0)
		"catch": _catch()
		"shoot": _shoot()
		"dunk": _dunk(2 if phase == 2 else 1)
		"spray": _spray()
		"hammer": _hammer()
		"ice": _ice()
		"buzzer": _buzzer() # 只给自检用：直接看没封盖住的后果
		_: super._attack(id)


# ============ 走位：先往一边晃，再从另一边过 ============
func _rush(from: Vector3, to: Vector3) -> void:
	var v := Vector3(to.x - from.x, 0, to.z - from.z)
	InkFx.slash(_layer(), from, v.normalized(), v.length(), 1.0, 0.35, 0.34, TeaFx.ORANGE, TeaFx.CREAM)
	FX.spawn_dust(from + Vector3.UP * 0.1, -v.normalized(), 4, Palette.RUBBLE_DUST, Vector3(0.3, 0.1, 0.3))
	SFX.play("dash_whoosh", -3.0, 1.25)


func _travel(to: Vector3) -> void:
	_act("run", "run")
	var d: Vector3 = _dir_to(to)
	var fake: Vector3 = _inside(global_position + d.rotated(Vector3.UP, 1.25 * (1.0 if randf() < 0.5 else -1.0)) * 2.8, 1.0)
	_rush(global_position, fake)
	_move_to(fake, 0.15, 0.0, func() -> void:
		SFX.play("whoosh", -2.0, 1.3)
		_rush(global_position, to)
		_move_to(to, 0.26, 0.0, _arrive))


# --- 变向突破：地上先画出整条折线，再一段一段冲过去；二阶段最后一段是假的，晃你一下重新冲 ---
func _cross() -> void:
	_act("run", "run")
	_face(_pp())
	var f: Vector3 = _dir_to(_pp())
	var s := Vector3(-f.z, 0, f.x) * (1.0 if randf() < 0.5 else -1.0)
	var far: float = clampf(_dist(_pp()), 4.5, 9.0)
	var o: Vector3 = global_position
	var pts: Array[Vector3] = [o, _inside(o + f * far * 0.42 + s * 3.3, 1.0), _inside(o + f * far * 0.80 - s * 3.1, 1.0), _inside(o + f * (far + 3.6) + s * 1.4, 1.0)]
	if phase == 2:
		pts.pop_back()
	SFX.play("enemy_windup")
	_leg(pts, 0)
	for i: int in range(pts.size() - 1):
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var v := Vector3(b.x - a.x, 0, b.z - a.z)
		_zone(Shape.RECT, a, v.normalized(), {"width": 1.9, "length": v.length()}, 0.68 + 0.17 * i, 11, "dash", Callable())


func _leg(pts: Array[Vector3], i: int) -> void:
	_after(0.66 if i == 0 else 0.0, func() -> void:
		_rush(pts[i], pts[i + 1])
		_move_to(pts[i + 1], 0.16, 0.0, func() -> void:
			_smash_props(global_position, 1.8)
			FX.add_trauma(0.12)
			if i + 2 < pts.size():
				_leg(pts, i + 1)
			elif phase == 2:
				_say("晃到你了", 0.9, LEMON)
				_after(0.10, _fake_out)
			else:
				_finish(1.0)))


func _fake_out() -> void:
	var from: Vector3 = global_position
	var d: Vector3 = _dir_to(_pp())
	_zone(Shape.RECT, from, d, {"width": 2.1, "length": 9.0}, 0.62, 13, "dash", func(_l: bool) -> void:
		var to: Vector3 = _inside(from + d * 9.0, 1.0)
		_rush(from, to)
		_move_to(to, 0.16, 0.0, func() -> void:
			_smash_props(global_position, 1.8)
			FX.add_trauma(0.2)
			_finish(1.0)))


# --- 节拍：原地重重运球，一拍砸里圈、一拍砸外圈，越来越快；跟着拍子进进出出 ---
func _beat(i: int) -> void:
	var n: int = 5 if phase == 2 else 4
	if i == 0:
		_act("run", "clock")
		_say("跟上拍子", 1.4, LEMON)
	var at: Vector3 = global_position
	var inner: bool = i % 2 == 0
	var p: Dictionary = {"radius": 3.3} if inner else {"radius": 6.6, "inner": 3.3}
	_zone(Shape.CIRCLE if inner else Shape.RING, at, Vector3.FORWARD, p, maxf(0.95 - 0.09 * i, 0.62), 13, "beat", func(_l: bool) -> void:
		SFX.play("land_thud", 3.0, 1.0 + 0.08 * i)
		FX.add_trauma(0.22)
		_squash = 0.7
		if inner:
			TeaFx.sheet(_layer(), at, Vector3.BACK, PI, 3.4, 1.0, 0.36)
		else:
			ChunkBurst.slabs(_layer(), at, 4.9, TeaFx.DROPS, 0.9, 0.42)
			FX.spawn_landing_ring(at, 6.6)
		if i + 1 < n:
			_beat(i + 1)
		else:
			_finish(1.2))


# --- 接球：他真的把球传给你。站进绿圈接住，球会原路砸回去；没人接，球落地就炸 ---
func _catch() -> void:
	_act("shoot", "catch")
	_face(_pp())
	_hint("catch", "他要传球", "站进绿圈，接住！")
	_say("接球！", 1.3, LEMON)
	SFX.play("item_popup", 2.0, 1.1)
	var a: float = randf() * TAU
	var at: Vector3 = _inside(_pp() + Vector3(cos(a), 0, sin(a)) * randf_range(3.4, 4.6), 2.0)
	var fly: float = 1.45
	_zone(Shape.RING, at, Vector3.FORWARD, {"radius": 1.7, "inner": 1.25, "tint": GREEN}, fly + 0.55, 0, "catch", Callable())
	_after(0.55, func() -> void:
		_ball(false)
		SFX.play("whoosh", 1.0)
		var b: MeshInstance3D = TeaFx.ball(0.42)
		_lob(b, global_position + Vector3.UP * 1.9, at + Vector3.UP * 0.9, fly, func(_p: Vector3) -> void:
			if _flat_dist(_pp(), at) <= 1.95:
				_return_ball(at)
			else:
				_dead_ball(at), 9.0))


func _return_ball(at: Vector3) -> void:
	FX.spawn_popup(_pp() + Vector3.UP * 2.4, "接住了！", true, Color("#b8ffc4"))
	SFX.play("item_popup", 3.0, 1.4)
	FX.trigger_hitstop(0.05)
	_lob(TeaFx.ball(0.42), at + Vector3.UP * 1.2, global_position + Vector3.UP * 1.9, 0.34, func(_p: Vector3) -> void:
		_ball(true)
		TeaFx.splash(_layer(), global_position + Vector3.UP * 1.8, 16, 6.0)
		FX.add_trauma(0.35)
		var back: int = maxi(1, int(max_hp * 0.03))
		if hp > back + 1:
			take_damage(back, Vector3.UP, global_position + Vector3.UP * 2.0, "回传", true)
		if _state != State.DEAD:
			_stun(2.3, "……你还真接啊"), 16.0)


func _dead_ball(at: Vector3) -> void:
	SFX.play("land_thud", 2.0, 1.2)
	var b: MeshInstance3D = TeaFx.ball(0.42)
	_proj(b, at + Vector3.UP * 0.5, {"vel": Vector3.UP * 7.0, "gravity": 18.0, "life": 0.75, "spin": 14.0})
	_zone(Shape.CIRCLE, at, Vector3.FORWARD, {"radius": 4.2}, 0.75, 18, "deadball", func(_l: bool) -> void:
		_impact(at, 4.2, 0.45)
		TeaFx.sheet(_layer(), at, Vector3.BACK, PI, 4.6, 2.0, 0.55)
		TeaFx.splash(_layer(), at + Vector3.UP * 0.4, 18, 7.0)
		_ball(true)
		_say("没人接，浪费", 1.0, LEMON)
		_finish(0.9))


# --- 后仰跳投：往后跳，球一颗颗砸下来，落地再往你这边弹一下 ---
func _shoot() -> void:
	_act("shoot", "shoot")
	_say(LINES_SHOOT.pick_random(), 1.2, LEMON)
	SFX.play("bomb_jump_whoosh")
	var n: int = 4 if phase == 2 else 3
	_move_to(global_position - _dir_to(_pp()) * 3.0, 0.45, 2.0, Callable())
	_after(0.02, func() -> void: _face(_pp()))
	for i: int in range(n):
		_after(0.25 + 0.42 * i, func() -> void:
			if i > 0:
				_act("shoot", "shoot")
			var aim: Vector3 = _pp()
			if i > 0:
				aim += Vector3(randf_range(-2.0, 2.0), 0.0, randf_range(-1.8, 1.8))
			_throw_ball(_inside(aim, 1.0)))
	_after(0.25 + 0.42 * n + 1.2, func() -> void:
		_ball(true)
		_finish(0.8))


func _throw_ball(at: Vector3) -> void:
	SFX.play("whoosh", 1.0)
	_ball(false)
	_after(0.24, func() -> void: _ball(true))
	_lob(TeaFx.ball(0.46), global_position + Vector3.UP * 3.0, at + Vector3.UP * 0.4, 0.85, Callable(), 12.0)
	_zone(Shape.CIRCLE, at, Vector3.FORWARD, {"radius": 1.6}, 0.85, 11, "shoot", func(_l: bool) -> void:
		_impact(at, 1.7, 0.18)
		TeaFx.splash(_layer(), at + Vector3.UP * 0.3, 9)
		var v := Vector3(_pp().x - at.x, 0, _pp().z - at.z).limit_length(2.8)
		var to: Vector3 = _inside(at + v, 1.0)
		_lob(TeaFx.ball(0.46), at + Vector3.UP * 0.4, to + Vector3.UP * 0.4, 0.62, Callable(), 12.0)
		_zone(Shape.CIRCLE, to, Vector3.FORWARD, {"radius": 1.2}, 0.62, 8, "bounce", func(_l2: bool) -> void:
			FX.spawn_landing_ring(to, 1.3)
			TeaFx.splash(_layer(), to + Vector3.UP * 0.3, 6)))


# --- 扣篮：跳到你头上砸下去，溅起一圈茶；贴身反而安全 ---
func _dunk(left: int) -> void:
	_act("dunk", "dunk")
	_say(LINES_DUNK.pick_random(), 1.0, LEMON)
	SFX.play("bomb_jump_whoosh", 2.0)
	var at: Vector3 = _inside(_pp(), 1.0)
	TeaFx.court(_layer(), at, 2.9, Vector3(global_position.x - at.x, 0, global_position.z - at.z).normalized(), 1.2)
	_zone(Shape.CIRCLE, at, Vector3.FORWARD, {"radius": 2.9}, 0.9, 22 if left == 1 else 16, "dunk", func(_l: bool) -> void:
		_impact(at, 3.2, 0.55)
		TeaFx.sheet(_layer(), at, Vector3.BACK, PI, 3.6, 2.6, 0.6)
		TeaFx.splash(_layer(), at + Vector3.UP * 0.5, 18, 6.0)
		_squash = 1.0
		if left > 1:
			_after(0.22, func() -> void: _dunk(left - 1))
			return
		_zone(Shape.RING, at, Vector3.FORWARD, {"radius": 5.8, "inner": 3.0}, 0.7, 10, "wave", func(_l2: bool) -> void:
			ChunkBurst.slabs(_layer(), at, 4.6, TeaFx.DROPS, 0.8, 0.42)
			FX.spawn_landing_ring(at, 5.8)
			FX.add_trauma(0.25)
			SFX.play("land_thud", 1.0)
			_finish(1.0)))
	_move_to(at, 0.88, 4.6, Callable())


# --- 喷冰红茶：扇形，喷过的地方黏脚 ---
func _spray() -> void:
	_act("drink", "drink")
	_face(_pp())
	var dir: Vector3 = _dir_to(_pp())
	var from: Vector3 = global_position
	_say("透心凉！", 1.1, LEMON)
	SFX.play("enemy_windup")
	_zone(Shape.CONE, from, dir, {"radius": 6.0, "half_angle": 0.55}, 0.8, 10, "spray", func(_l: bool) -> void:
		SFX.play("flame_whoosh", 1.0, 1.5)
		FX.add_trauma(0.2)
		TeaFx.sheet(_layer(), from + dir * 0.5, dir, 0.55, 6.2, 1.7, 0.6)
		TeaFx.splash(_layer(), from + dir * 2.0 + Vector3.UP, 12, 3.0, dir * 7.0)
		for i: int in range(3):
			var d: Vector3 = dir.rotated(Vector3.UP, lerpf(-0.36, 0.36, float(i) / 2.0))
			_pool(from + d * randf_range(2.8, 4.8), 1.15, 4.5, TEA, 2, "puddle", 0.8)
		_finish(1.0), 1.0)


# --- 抡篮筐：左右两下横扫，再竖着砸一条线 ---
func _hammer() -> void:
	_act("hammer", "hammer")
	_ball(false)
	_say("看我篮筐大锤！", 1.4, LEMON)
	SFX.play("enemy_windup", 2.0)
	for i: int in range(2):
		_after(0.75 * i, func() -> void:
			_face(_pp())
			var dir: Vector3 = _dir_to(_pp())
			_zone(Shape.CONE, global_position, dir, {"radius": 4.8, "half_angle": 1.25}, 0.7, 14, "sweep", func(_l: bool) -> void:
				SFX.play("flail_whirl", 2.0)
				for r: float in [2.6, 4.0]:
					InkFx.slash(_layer(), global_position + dir.rotated(Vector3.UP, 1.1 if i == 0 else -1.1) * r, dir.rotated(Vector3.UP, -PI * 0.5 if i == 0 else PI * 0.5), r * 1.9, 1.5, 1.1, 0.3, TeaFx.ORANGE, TeaFx.CREAM)
				_smash_props(global_position + dir * 2.2, 2.4)
				FX.add_trauma(0.25)))
	_after(1.55, func() -> void:
		_face(_pp())
		var dir: Vector3 = _dir_to(_pp())
		_zone(Shape.RECT, global_position, dir, {"width": 2.4, "length": 8.0}, 0.8, 24, "smash", func(_l: bool) -> void:
			for k: int in range(3):
				_impact(global_position + dir * (2.0 + 2.6 * k), 1.8, 0.2)
			ChunkBurst.burst(_layer(), global_position + dir * 4.0, 16, [Color("#f6efe0"), Color("#ff6a13"), Color("#c9ccd2")], 0.4, 6.0, 8.0, 1.6, 0.9)
			_after(0.4, func() -> void: _ball(true))
			_finish(1.3)))


# --- 加冰 ---
func _ice() -> void:
	_act("drink", "drink")
	_say("多加冰！", 1.2, Color("#bfeaff"))
	SFX.play("glass_hit", 2.0)
	for i: int in range(7):
		_after(0.19 * i, func() -> void:
			var aim: Vector3 = _pp()
			if i % 3 != 0:
				aim += Vector3(randf_range(-4.0, 4.0), 0.0, randf_range(-3.2, 3.2))
			_drop_ice(_inside(aim, 1.0)))
	_after(2.4, func() -> void: _finish(0.9))


func _drop_ice(at: Vector3) -> void:
	_proj(TeaFx.ice(1.0), at + Vector3(0.0, 10.0, 0.0), {"vel": Vector3.DOWN * 11.0, "life": 0.86, "spin": 5.0})
	_zone(Shape.CIRCLE, at, Vector3.FORWARD, {"radius": 1.35, "tint": Color("#3fb8ff")}, 0.85, 10, "ice", func(_l: bool) -> void:
		ChunkBurst.burst(_layer(), at, 9, [Color("#a9e2ff"), Color("#f2fcff"), Color("#6cc3ef")], 0.30, 5.0, 6.0, 0.3, 0.7)
		FX.spawn_landing_ring(at, 1.4)
		FX.add_trauma(0.1)
		SFX.play("glass_break", -2.0), 0.7)


# ============ 大招：绝杀 ============
## 五秒读秒，他站着运球，越运越快。这段时间打中他八下就是封盖；没盖住，一颗大球从天上下来
func _ultimate() -> void:
	_act("run", "clock")
	_blocks = 0
	_clock = ShotClock.open(get_parent(), CLOCK_SEC, CLOCK_HITS)
	TeaFx.court(_layer(), global_position, 4.2, _dir_to(_pp()), CLOCK_SEC - 0.4)
	_say("最后五秒！", 1.2, LEMON)
	for i: int in range(5):
		_after(float(i), func() -> void: SFX.play("item_popup", 0.0, 1.0 + 0.12 * i))
		if i > 0:
			_after(i - 0.3, func() -> void: _drop_ice(_inside(_pp(), 1.0)))
	_after(CLOCK_SEC, _buzzer)


func _buzzer() -> void:
	if is_instance_valid(_clock):
		_clock.finish("时间到")
	_clock = null
	SFX.play("siren", 0.0, 1.6)
	_act("shoot", "shoot")
	_ball(false)
	_say("绝杀！", 1.2, LEMON)
	_big_ball(_inside(_pp(), 2.0), 6.0, 1.45, 26, 9.0, func(at: Vector3) -> void:
		var v := Vector3(_pp().x - at.x, 0, _pp().z - at.z).limit_length(6.0)
		_big_ball(_inside(at + v, 2.0), 4.4, 0.95, 18, 3.0, func(_a: Vector3) -> void:
			_ball(true)
			_say("……投偏了一点", 1.4)
			_finish(1.8)))


func _big_ball(at: Vector3, r: float, sec: float, dmg: int, fall: float, next: Callable) -> void:
	var b: MeshInstance3D = TeaFx.ball(r * 0.42)
	_proj(b, at + Vector3.UP * (fall * 2.2 + r * 0.4), {"vel": Vector3.DOWN * fall * 2.2 / sec, "life": sec, "spin": 5.0})
	_zone(Shape.CIRCLE, at, Vector3.FORWARD, {"radius": r}, sec, dmg, "ult", func(_l: bool) -> void:
		_impact(at, r, 0.8)
		SFX.play("bomb_explode", 2.0, 0.9)
		TeaFx.sheet(_layer(), at, Vector3.BACK, PI, r * 1.15, 3.4, 0.7)
		TeaFx.splash(_layer(), at + Vector3.UP * 0.6, 26, 9.0)
		next.call(at))


func take_damage(amount: int, hit_dir: Vector3, hit_pos: Vector3, source_label: String = "", is_heavy: bool = false) -> bool:
	var ok: bool = super.take_damage(amount, hit_dir, hit_pos, source_label, is_heavy)
	var now: int = Time.get_ticks_msec()
	if ok and is_instance_valid(_clock) and _state == State.ATTACK and now - _block_ms > 140:
		_block_ms = now
		_blocks += 1
		_clock.hit(_blocks)
		if _blocks >= CLOCK_HITS:
			_clock.finish("盖帽！")
			_clock = null
			FX.trigger_hitstop(0.10)
			_after(0.01, func() -> void:
				_ball(true)
				TeaFx.splash(_layer(), global_position + Vector3.UP * 2.0, 24, 8.0)
				_stun(2.8, "……我球呢？"))
	return ok


func _clear_hazards() -> void:
	super._clear_hazards()
	if is_instance_valid(_clock):
		_clock.close()
	_clock = null
	_ball(true)
