class_name AmoebaBoss
extends ToyBoss
## 变形虫：没有骨头，想多长就多长。
## 招式：伪足 / 摊成一滩钻过来吞 / 有丝分裂（分出来的小的全打掉，他就垮了）/ 草履虫过境 / 吐酸 / 噬菌体空降（二阶段）。
## 大招：盖玻片。一整片玻璃压下来，只有气泡底下压不着；玻璃一歪，气泡跟着跑。

const SLIDE := preload("res://boss/grand/amoeba/slide.gdshader")

var _minis: Array[Dictionary] = []
var _mini_n: int = 0
var _mini_dead: int = 0
var _bub: Array[Vector4] = []
var _slide: ShaderMaterial = null


func _init() -> void:
	kind = "变形虫"
	src_prefix = "amoeba"
	art_dir = "res://boss/art_boss/amoeba"
	sprite_height = 4.2
	hit_radius = 1.75
	move_speed = 3.6
	keep_dist = 4.6
	zone_tint = Color("#ff6a5a")
	ult_name = "盖玻片"
	ult_sub = "躲到气泡底下"
	last_words = "咕……啵。"


func _make_body() -> ToyBody:
	return AmoebaBody.new()


func ab() -> AmoebaBody:
	return body as AmoebaBody


func _on_intro() -> void:
	_timer = 2.4
	_after(0.9, func() -> void: _tell("咕噜……你，是，吃的？", 2.0))


func _on_phase2() -> void:
	ab().fat = 0.9
	_tell("饿——更饿了——", 2.0)
	_after(1.4, func() -> void: ab().fat = 0.22)


func _impact_sound(_r: float) -> void:
	ToyKit.snd("slime_hit", "land_thud", 0.0, 0.75 + randf() * 0.1)


func _choose(dist: float) -> String:
	var w: Dictionary = {"pseudo": 1.2, "engulf": 1.0, "split": 0.9, "swarm": 1.0, "acid": 0.9}
	if phase == 2:
		w["phage"] = 1.2
	if dist > 8.0:
		w["engulf"] = 1.5
	return _pick(w)


func _attack(id: String) -> void:
	match id:
		"pseudo":
			_pseudo(4 if phase == 2 else 3)
		"engulf":
			_engulf(3 if phase == 2 else 2)
		"split":
			_split(4 if phase == 2 else 3)
		"swarm":
			_swarm(4 if phase == 2 else 3)
		"acid":
			_acid(8 if phase == 2 else 6)
		"phage":
			_phage(5)
		_:
			_finish(0.5)


# --- 伪足：想伸几条伸几条 ---
func _pseudo(n: int) -> void:
	_tell(["伸——懒腰。", "够得着，够得着。"].pick_random(), 1.5)
	var one: float = 1.05 if phase == 1 else 0.90
	for r: int in range(n):
		_after(0.1 + one * r, func() -> void:
			body.pose("wind")
			ab().shock = 0.6
			var dir: Vector3 = _lev(_pp() - global_position)
			var fan: Array = [-0.42, 0.0, 0.42]
			if r % 2 == 1: # 往四面八方
				fan = []
				for i: int in range(6 if phase == 1 else 8):
					fan.append(TAU * (i + 0.5) / (6 if phase == 1 else 8))
			for a: float in fan:
				_arm(dir.rotated(Vector3.UP, a), 13.0 if r % 2 == 0 else 10.0))
		_after(0.1 + one * r + 0.62, func() -> void:
			body.pose("reach")
			_squash = 0.5
			ab().shock = 0.0
			ToyKit.snd("slime_whip", "arm_sweep", 1.0, 0.75)
			FX.add_trauma(0.28))
	_after(0.1 + one * n + 0.35, func() -> void:
		body.pose("stand")
		_finish(1.2))


func _arm(dir: Vector3, long: float) -> void:
	var from: Vector3 = global_position
	_zone(Shape.RECT, from, dir, {"width": 2.0, "length": long}, 0.62, 16, "pseudo", func(_l: bool) -> void:
		var n := Node3D.new()
		var m: ShaderMaterial = ToyKit.mat(AmoebaBody.LIME, 0.07, {"dark": Color("#7fae2e"), "rim": 0.6, "rim_col": Color("#f4ffc0")}, AmoebaBody.LINE)
		var tube: MeshInstance3D = ToyKit.part(ToyKit.tube(0.55, 0.85, 1.0, 14), m, Vector3.ZERO, n)
		var tip: MeshInstance3D = ToyKit.part(ToyKit.ball(0.82, 1.0, 16), m, Vector3.ZERO, n)
		_place(n, _ground(from) + Vector3.UP * 0.75)
		var tw: Tween = n.create_tween()
		var set_len := func(k: float) -> void:
			var e: Vector3 = dir * maxf(0.4, long * k)
			ToyKit.link(tube, Vector3.ZERO, e, lerpf(1.0, 0.85, k))
			tip.position = e
			tip.scale = Vector3.ONE * (1.0 + 0.25 * sin(k * PI))
		set_len.call(0.05)
		tw.tween_method(set_len, 0.05, 1.0, 0.10).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		tw.tween_interval(0.10)
		tw.tween_method(set_len, 1.0, 0.03, 0.24).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_callback(func() -> void:
			_extras.erase(n)
			n.queue_free()))


# --- 吞：摊成一滩贴着地钻过来，再从你脚底下鼓出来 ---
func _engulf(left: int) -> void:
	if left == (3 if phase == 2 else 2):
		_tell(["啊——呜。", "从下面，吃。"].pick_random(), 1.4)
	ab().flat = 1.0
	ToyKit.snd("slime_flat", "flood_rise", -4.0, 1.3)
	var sec: float = 1.05 if phase == 1 else 0.85
	var tw: Tween = _tween_on(self)
	tw.tween_interval(0.22)
	tw.tween_method(func(_k: float) -> void:
		var v: Vector3 = _pp() - global_position
		v.y = 0.0
		global_position = _ground(_inside(global_position + v.limit_length(11.5 * get_process_delta_time()), 1.0)), 0.0, 1.0, sec)
	tw.tween_callback(func() -> void:
		var last: bool = left == 1
		var r: float = 3.2 if not last else 4.2
		_zone(Shape.CIRCLE, global_position, Vector3.FORWARD, {"radius": r}, 0.62, 18, "engulf", func(_l: bool) -> void:
			ab().flat = 0.0
			ab().fat = 1.0
			_impact(global_position, r, 0.45)
			for i: int in range(8):
				var a: float = TAU * i / 8.0
				FX.spawn_sparks(global_position + Vector3(cos(a), 0.3, sin(a)) * r * 0.7, Vector3.UP, 6, AmoebaBody.LIME)
			if last and phase == 2:
				_spit(8, 1.0))
		_after(0.95, func() -> void:
			ab().fat = 0.22 if phase == 2 else 0.0
			if left > 1:
				_engulf(left - 1)
			else:
				_finish(1.5)))


func _spit(n: int, off: float) -> void:
	for i: int in range(n):
		var a: float = off + TAU * i / n
		var v := Vector3(cos(a), 0, sin(a))
		_proj(ToyKit.part(ToyKit.ball(0.36, 1.0, 12), ToyKit.mat(AmoebaBody.LIME, 0.06, {"dark": Color("#7fae2e")}, AmoebaBody.LINE), Vector3.ZERO, null), global_position + v * 1.6 + Vector3.UP * 0.9, {"vel": v * 8.5, "radius": 0.4, "dmg": 10, "key": "spit", "life": 1.7})


# --- 有丝分裂：分出几个小的蹦着追你；全打掉，他就垮了 ---
func _split(n: int) -> void:
	_tell(["一个，变两个，变四个……", "分你一半。"].pick_random(), 1.8)
	body.pose("shake")
	ab().fat = 1.0
	_mini_n = n
	_mini_dead = 0
	ToyKit.snd("slime_split", "page_split", 0.0, 0.7)
	_after(0.5, func() -> void:
		ab().fat = -0.55
		body.pose("stand")
		for i: int in range(n):
			var a: float = TAU * i / n + randf()
			_mini(_inside(global_position + Vector3(cos(a), 0, sin(a)) * 4.5, 1.0), i))
	_strafe(4.2, 7.0)
	var wait: float = 7.2
	_after(wait, func() -> void:
		for d: Dictionary in _minis: # 没打完的回去
			if is_instance_valid(d["n"]):
				(d["hit"] as BigTarget).off()
				_gone(d["n"], 0.25)
		_minis.clear()
		ab().fat = 0.22 if phase == 2 else 0.0
		_finish(1.0))


func _mini(to: Vector3, i: int) -> void:
	var h := Node3D.new()
	var b := AmoebaBody.new()
	b.mini = true
	h.add_child(b)
	_place(h, _ground(global_position))
	b.scale = Vector3.ONE
	h.scale = Vector3.ONE * 0.46
	var hit := BigTarget.new()
	h.add_child(hit)
	var d: Dictionary = {"n": h, "b": b, "hit": hit, "hp": 3, "cd": 0.0}
	hit.setup(2.6, 5.0, func(_amount: int, dir: Vector3) -> void:
		if float(d["cd"]) > 0.0 or int(d["hp"]) <= 0:
			return
		d["cd"] = 0.12
		d["hp"] = int(d["hp"]) - 1
		b.set_flash(true)
		_after(0.08, func() -> void:
			if is_instance_valid(b):
				b.set_flash(false))
		SFX.play("land_thud", -4.0, 1.5)
		if int(d["hp"]) > 0:
			return
		hit.off()
		_mini_dead += 1
		_minis.erase(d)
		ToyKit.snd("slime_pop", "glass_break", -4.0, 1.4)
		FX.spawn_sparks(h.global_position + Vector3.UP * 0.8, dir + Vector3.UP, 20, AmoebaBody.LIME)
		_gone(h, 0.12)
		take_damage(maxi(1, roundi(max_hp * 0.008)), dir, global_position, "分裂体", false)
		if _mini_dead >= _mini_n and _state == State.ATTACK:
			_stunned(3.6, "一个都没剩", "细胞凋亡！", "我的……我的另外那几个我呢？", "凋亡")
			ab().fat = -0.35
			_after(3.4, func() -> void: ab().fat = 0.22 if phase == 2 else 0.0))
	_minis.append(d)
	_hop(d, to, 0.35, 0)
	for q: int in range(5):
		_after(0.75 + 0.12 * i + 1.22 * q, func() -> void:
			if not _minis.has(d) or not is_instance_valid(d["n"]):
				return
			var at: Vector3 = _inside(_pp() + Vector3(randf_range(-1.6, 1.6), 0, randf_range(-1.6, 1.6)), 0.8)
			var from: Vector3 = (d["n"] as Node3D).global_position
			var v: Vector3 = at - from
			v.y = 0.0
			at = from + v.limit_length(6.5)
			_zone(Shape.CIRCLE, at, Vector3.FORWARD, {"radius": 1.75}, 0.78, 12, "mini")
			_after(0.36, func() -> void: _hop(d, at, 0.42, 1)))


func _hop(d: Dictionary, to: Vector3, sec: float, thud: int) -> void:
	if not _minis.has(d) or not is_instance_valid(d["n"]):
		return
	var h: Node3D = d["n"]
	var from: Vector3 = h.global_position
	var end: Vector3 = _ground(to)
	(d["b"] as AmoebaBody).look = _lev(end - from)
	var tw: Tween = _tween_on(h)
	tw.tween_method(func(k: float) -> void: h.global_position = from.lerp(end, k) + Vector3.UP * sin(k * PI) * 2.2, 0.0, 1.0, sec)
	tw.tween_callback(func() -> void:
		(d["b"] as AmoebaBody).kick("core", Vector3(3, 0, 0))
		if thud > 0:
			SFX.play("land_thud", -10.0, 1.6)
			FX.spawn_dust(end, Vector3.UP, 4, AmoebaBody.LIME, Vector3(0.5, 0.2, 0.5)))


# --- 草履虫过境：一群一群扭着游过去 ---
func _swarm(n: int) -> void:
	_tell(["借过借过，迁徙季。", "让它们先走。"].pick_random(), 1.8)
	body.pose("shake")
	_strafe(3.2, 0.95 * n + 1.0)
	for r: int in range(n):
		_after(0.15 + 0.95 * r, func() -> void:
			var across: bool = r % 2 == 0
			var s: float = 1.0 if randf() < 0.5 else -1.0
			var dir: Vector3 = (Vector3.RIGHT if across else Vector3.BACK) * s
			var side := Vector3(-dir.z, 0, dir.x)
			var half_l: float = HW if across else HD
			var half_s: float = HD if across else HW
			var at: float = clampf(_pp().dot(side), -half_s + 3.0, half_s - 3.0)
			_zone(Shape.RECT, side * at - dir * (half_l - 0.2), dir, {"width": 5.6, "length": 6.5}, 0.8, 0, "swarm")
			SFX.play("bird_flap", -4.0, 0.7)
			for i: int in range(9):
				var lane: float = [-1.9, 0.0, 1.9][i % 3]
				var ph: float = i * 0.6
				_after(0.8 + 0.16 * i, func() -> void:
					var p: Node3D = _para()
					var born: Vector3 = _ground(side * (at + lane) - dir * (half_l + 1.2)) + Vector3.UP * 0.7
					_proj(p, born, {"vel": dir * 9.5, "radius": 0.55, "dmg": 11, "key": "swarm", "life": (half_l * 2.0 + 2.0) / 9.5, "ghost": true, "steer": func(d: Dictionary, _dt: float) -> void:
						var v: Vector3 = dir * 9.5 + side * cos(float(d["t"]) * 5.0 + ph) * 4.2
						d["vel"] = v
						(d["node"] as Node3D).rotation.y = atan2(v.x, v.z)})))
	_after(0.15 + 0.95 * n + 1.7, func() -> void:
		body.pose("stand")
		_finish(1.0))


func _para() -> Node3D:
	var n := Node3D.new()
	var m: MeshInstance3D = ToyKit.part(ToyKit.lathe(PackedVector2Array([Vector2(0, 0.80), Vector2(0.20, 0.72), Vector2(0.33, 0.40), Vector2(0.36, 0.0), Vector2(0.27, -0.42), Vector2(0.14, -0.70), Vector2(0, -0.76)]), 12, 60.0), ToyKit.mat(Color("#6fe0d2"), 0.07, {"dark": Color("#2f8f95")}, AmoebaBody.LINE), Vector3.ZERO, n)
	m.rotation.x = PI * 0.5
	ToyKit.part(ToyKit.ball(0.17, 1.0, 10), ToyKit.mat(AmoebaBody.NUC, 0.0, {"order": 5}), Vector3(0.05, 0.30, 0.05), n)
	return n


# --- 吐酸：一口一口往外冒泡，落地是一滩 ---
func _acid(n: int) -> void:
	_tell(["消化……一下……", "嗝。"].pick_random(), 1.4)
	ab().fat = 0.8
	for i: int in range(n):
		_after(0.25 + 0.26 * i, func() -> void:
			var at: Vector3 = _inside(_aim(i), 1.0)
			body.kick("core", Vector3(-5, 0, 0))
			SFX.play("item_popup", -4.0, 0.6 + 0.04 * i)
			var b: MeshInstance3D = ToyKit.part(ToyKit.ball(0.55, 1.0, 14), ToyKit.mat(Color("#e9ff7a"), 0.07, {"dark": Color("#8fc02f")}, AmoebaBody.LINE), Vector3.ZERO, null)
			_zone(Shape.CIRCLE, at, Vector3.FORWARD, {"radius": 1.9}, 0.85, 13, "acid")
			_lob(b, global_position + Vector3.UP * 2.4, _ground(at), 0.85, func(p: Vector3) -> void:
				_impact(p, 1.6, 0.12)
				_pool(p, 1.8, 4.2, Color("#a8dc2e"), 5, "acid", 0.25)))
	_after(0.25 + 0.26 * n + 0.9, func() -> void:
		ab().fat = 0.22 if phase == 2 else 0.0
		_finish(1.1))


# --- 噬菌体：六条腿的小着陆器空降，站稳了朝你打一针；能打倒 ---
func _phage(n: int) -> void:
	_tell("有客人。它们……不敲门。", 1.8)
	body.pose("shake")
	_strafe(3.0, 4.0)
	for i: int in range(n):
		_after(0.15 + 0.32 * i, func() -> void:
			var at: Vector3 = _inside(_pp() + Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * (0.5 if i == 0 else 5.0), 1.5)
			var p: Node3D = _phage_node()
			_place(p, _ground(at) + Vector3.UP * 14.0)
			var tw: Tween = _tween_on(p)
			tw.tween_interval(0.38)
			tw.tween_property(p, "global_position:y", _ground(at).y, 0.5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
			_zone(Shape.CIRCLE, at, Vector3.FORWARD, {"radius": 1.8}, 0.88, 13, "phage", func(_l: bool) -> void:
				if not is_instance_valid(p):
					return
				SFX.play("metal_hit", -4.0, 1.3)
				_impact(at, 1.4, 0.15)
				var hit := BigTarget.new()
				p.add_child(hit)
				hit.setup(1.1, 2.8, func(_a: int, dir: Vector3) -> void:
					hit.off()
					SFX.play("metal_break", -4.0, 1.4)
					_extras.erase(p)
					var t2: Tween = p.create_tween().set_parallel(true)
					t2.tween_property(p, "global_position", p.global_position + dir * 4.0 + Vector3.UP * 1.0, 0.4)
					t2.tween_property(p, "rotation", Vector3(3.0 * dir.z, 2.0, -3.0 * dir.x), 0.4)
					t2.chain().tween_property(p, "scale", Vector3.ONE * 0.01, 0.15)
					t2.chain().tween_callback(p.queue_free))
				for s: int in range(2):
					_after(0.45 + 0.95 * s, func() -> void:
						if not is_instance_valid(p) or not hit.on:
							return
						var dir: Vector3 = _lev(_pp() - at)
						p.rotation.y = atan2(dir.x, dir.z)
						_zone(Shape.RECT, at, dir, {"width": 1.3, "length": 15.0}, 0.70, 13, "needle", func(_k: bool) -> void:
							if not is_instance_valid(p) or not hit.on:
								return
							SFX.play("bullet_whiz", -2.0, 0.8)
							_needle(at, dir)))
				_after(2.6, func() -> void:
					if is_instance_valid(p) and hit.on:
						hit.off()
						_gone(p, 0.25))))
	_after(0.15 + 0.32 * n + 3.3, func() -> void:
		body.pose("stand")
		_finish(1.0))


func _needle(from: Vector3, dir: Vector3) -> void:
	var mi: MeshInstance3D = ToyKit.part(ToyKit.tube(0.13, 0.13, 1.0, 8), ToyKit.mat(Color("#fff2a0"), 0.09, {"pat": 4}, Color("#ff6a5a")), Vector3.ZERO, null)
	_place(mi, from)
	var a: Vector3 = _ground(from) + Vector3.UP * 0.7
	var tw: Tween = mi.create_tween()
	tw.tween_method(func(k: float) -> void: ToyKit.link(mi, a + dir * 15.0 * maxf(0.0, k * 1.4 - 0.4), a + dir * 15.0 * minf(1.0, k * 2.0), 1.0), 0.05, 0.99, 0.24)
	tw.tween_callback(func() -> void:
		_extras.erase(mi)
		mi.queue_free())


func _phage_node() -> Node3D:
	var n := Node3D.new()
	var m: ShaderMaterial = ToyKit.mat(Color("#ff8a6a"), 0.06, {"dark": Color("#b04a5a")}, AmoebaBody.LINE)
	var g: ShaderMaterial = ToyKit.mat(Color("#e9e3d0"), 0.05, {"dark": Color("#9a94a8")}, AmoebaBody.LINE)
	ToyKit.part(ToyKit.lathe(PackedVector2Array([Vector2(0, 0.85), Vector2(0.62, 0.42), Vector2(0.62, -0.42), Vector2(0, -0.85)]), 6, 10.0), m, Vector3(0, 2.55, 0), n)
	ToyKit.part(ToyKit.tube(0.24, 0.24, 0.12, 10), g, Vector3(0, 1.74, 0), n)
	for i: int in range(4):
		ToyKit.part(ToyKit.tube(0.17, 0.17, 0.17, 10), g, Vector3(0, 1.58 - 0.23 * i, 0), n)
	ToyKit.part(ToyKit.tube(0.32, 0.32, 0.12, 6), g, Vector3(0, 0.70, 0), n)
	for i: int in range(6):
		var a: float = TAU * i / 6.0
		var o := Vector3(cos(a), 0, sin(a))
		ToyKit.link(ToyKit.part(ToyKit.tube(0.05, 0.05, 1.0, 6), g, Vector3.ZERO, n), Vector3(0, 0.72, 0) + o * 0.28, o * 0.95 + Vector3.UP * 1.25)
		ToyKit.link(ToyKit.part(ToyKit.tube(0.05, 0.05, 1.0, 6), g, Vector3.ZERO, n), o * 0.95 + Vector3.UP * 1.25, o * 1.25)
	return n


# === 大招：盖玻片 ===
func _ultimate() -> void:
	var m: ShaderMaterial = _cover(SLIDE, 3, 0.0, 0.03)
	_slide = m
	_ramp(m, "show", 0.0, 1.0, 0.3)
	SFX.play("glass_hit", 2.0, 0.6)
	_tell("盖上了……盖上了！", 2.0)
	ab().shock = 1.0
	var plan: Array = [3, 2, 2, 1] if phase == 1 else [3, 2, 2, 1, 1]
	var one: float = 2.25 if phase == 1 else 1.95
	_bub = [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]
	_push_bub(m)
	for r: int in range(plan.size()):
		_after(0.35 + one * r, func() -> void:
			var cnt: int = plan[r]
			var rad: float = 2.7 if phase == 1 else 2.45
			var from: Array[Vector4] = []
			var to: Array[Vector4] = []
			var used: Array[Vector3] = []
			for i: int in range(4):
				if i >= cnt:
					from.append(Vector4.ZERO)
					to.append(Vector4.ZERO)
					continue
				var a: Vector3 = _far_spot(used, 5.0)
				used.append(a)
				var b: Vector3 = a
				if r > 0: # 滑着跑，但别滑出屏幕
					for q: int in range(12):
						b = _inside(a + Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * randf_range(4.5, 7.0), rad)
						if _seen(b):
							break
				from.append(Vector4(a.x, a.z, rad, 0))
				to.append(Vector4(b.x, b.z, rad, 0))
			SFX.play("item_popup", -2.0, 0.7)
			var tw: Tween = _tween_on(m.get_meta("node"))
			tw.tween_method(func(k: float) -> void: # 泡冒出来，然后顺着玻璃滑
				for i: int in range(4):
					var q: Vector4 = from[i].lerp(to[i], smoothstep(0.15, 1.0, k))
					q.z = from[i].z * minf(1.0, k * 6.0)
					_bub[i] = q
				_push_bub(m), 0.0, 1.0, one * 0.62)
			_ramp(m, "k", 0.0, 1.0, one - 0.32, true))
		_after(0.35 + one * (r + 1) - 0.30, func() -> void:
			var safe: bool = false
			for q: Vector4 in _bub:
				safe = safe or (q.z > 0.1 and Vector2(q.x, q.y).distance_to(Vector2(_pp().x, _pp().z)) < q.z)
			ToyKit.snd("glass_press", "glass_hit", 3.0, 0.5)
			SFX.play("stamp_big", -2.0, 0.8)
			FX.add_trauma(0.5)
			_ramp(m, "hit", 1.0, 0.0, 0.28)
			ab().flat = 0.35 + 0.15 * r # 他自己也被压
			if not safe:
				_hit(22, _pp() + Vector3(0, 0, -1), "slide"))
		_after(0.35 + one * (r + 1) - 0.05, func() -> void:
			for i: int in range(4):
				_bub[i] = Vector4.ZERO
			_push_bub(m)
			m.set_shader_parameter("k", 0.0))
	_after(0.35 + one * plan.size() + 0.05, func() -> void:
		_slide = null
		var node: Node = m.get_meta("node")
		_ramp(m, "show", 1.0, 0.0, 0.2).tween_callback(node.queue_free)
		SFX.play("glass_break", 2.0, 0.8)
		ab().flat = 1.0
		ab().shock = 0.0
		_tell("扁了……我，标本了……", 2.0)
		body.pose("limp")
		_finish(3.0))


func _push_bub(m: ShaderMaterial) -> void:
	m.set_shader_parameter("bub", _bub)
	m.set_shader_parameter("him", Vector2(global_position.x, global_position.z))


## 离大家都远、但主角够得着的地方
func _far_spot(used: Array[Vector3], near: float) -> Vector3:
	var best := Vector3.ZERO
	var bd: float = -99.0
	for i: int in range(24):
		var p: Vector3 = _rand_spot(3.2)
		var d: float = minf(_flat_dist(p, _pp()), 11.0)
		if d < near:
			d -= 6.0
		if not _seen(p):
			d -= 9.0
		for u: Vector3 in used:
			d = minf(d, _flat_dist(p, u))
		if d > bd:
			bd = d
			best = p
	return best


## 在屏幕里、也没被下面的血条挡住
func _seen(p: Vector3) -> bool:
	var v: Vector3 = p - _pp()
	return absf(v.x) < 11.0 and v.z > -9.0 and v.z < 5.0


func counter_spot() -> Array:
	for d: Dictionary in _minis:
		if is_instance_valid(d["n"]):
			var at: Vector3 = (d["n"] as Node3D).global_position
			return [at + Vector3(0, 0, 1.9), at, true]
	return []


# === 每帧 ===
func _tick_visual(delta: float) -> void:
	super._tick_visual(delta)
	for d: Dictionary in _minis:
		d["cd"] = float(d["cd"]) - delta
		if is_instance_valid(d["b"]):
			(d["b"] as AmoebaBody).tick(delta)
	if _state == State.CHASE:
		ab().flat = 0.0
		ab().shock = 0.0


func _travel(to: Vector3) -> void: # 赶路：摊平了溜过去
	ab().flat = 0.9
	ToyKit.snd("slime_flat", "flood_rise", -8.0, 1.7)
	_after(0.14, func() -> void:
		_move_to(to, 0.42, 0.0, func() -> void:
			ab().flat = 0.0
			_squash = 0.8
			_arrive()))


func _clear_hazards() -> void:
	super._clear_hazards()
	_minis.clear()
	_slide = null
	if body != null:
		ab().flat = 0.0
		ab().shock = 0.0
		ab().fat = 0.22 if phase == 2 else 0.0


func _die() -> void:
	if _state == State.DEAD:
		return
	super._die()
	ab().fat = 1.3
	ab().shock = 1.0
