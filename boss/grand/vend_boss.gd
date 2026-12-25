class_name VendBoss
extends ToyBoss
## 贩卖机：吞过你多少硬币，今天连本带利吐出来。
## 招式：掉货（砸完还滚一趟）/ 整排滚出来（钻空档）/ 汽水喷枪（转圈扫）/ 找零（出去又回来）/ 热饮冷饮（橙灯离远，蓝灯贴近）。
## 大招：补货——半场格子轮着砸下来，跟着空格跳；补完送你一罐。

const REDD := Color("#d8343c")
const HOT := Color("#ff7a2e")
const COLD := Color("#39a9ea")
const EDGE := Color("#170f1c")
const LANE := 3.25


func _init() -> void:
	kind = "贩卖机"
	src_prefix = "vend"
	art_dir = "res://boss/art_boss/vend"
	sprite_height = 4.8
	hit_radius = 1.6
	move_speed = 2.8
	keep_dist = 6.0
	zone_tint = REDD
	ult_marks = [0.55]
	mid_boss = true
	ult_name = "补货"
	ult_sub = "跟着空格子跳"
	last_words = "请……联系……客服……"


func _make_body() -> ToyBody:
	return VendBody.new()


func vb() -> VendBody:
	return body as VendBody


func _on_intro() -> void:
	_timer = 2.2
	_after(0.7, func() -> void:
		vb().open = 1.0
		_tell("欢迎光临。本机不找零。", 2.0))


func _on_phase2() -> void:
	_tell("谁踹我？！谁踹的我？！", 2.0)
	body.pose("shake")
	vb().shake = 1.0
	_after(1.0, func() -> void:
		vb().shake = 0.0
		body.pose("stand"))


func _choose(dist: float) -> String:
	var w: Dictionary = {"cans": 1.2, "roll": 1.0, "spray": 1.0, "coins": 1.0, "temp": 1.0}
	if dist < 4.0:
		w["spray"] = 1.4
	return _pick(w)


func _attack(id: String) -> void:
	match id:
		"cans":
			_cans(4 if phase == 1 else 6)
		"roll":
			_roll(2 if phase == 1 else 3)
		"spray":
			_spray()
		"coins":
			_coins(2 if phase == 1 else 3)
		"temp":
			_temp(3 if phase == 1 else 4)
		_:
			_finish(0.5)


## 一罐大饮料，圆柱的轴沿 Y
func _can(i: int, k: float = 1.0) -> Node3D:
	var n := Node3D.new()
	var col: Color = VendBody.DRINK[posmod(i, 4)]
	var steel: ShaderMaterial = ToyKit.mat(Color("#dfe4ec"), 0.06, {}, EDGE)
	ToyKit.part(ToyKit.tube(0.85, 0.85, 1.9, 16), ToyKit.mat(col, 0.08, {}, EDGE), Vector3.ZERO, n)
	ToyKit.part(ToyKit.tube(0.875, 0.875, 0.46, 16), ToyKit.mat(Color("#fff7e6"), 0.0), Vector3.ZERO, n)
	for s: float in [-1.0, 1.0]:
		ToyKit.part(ToyKit.tube(0.70 if s > 0 else 0.85, 0.85 if s > 0 else 0.70, 0.22, 16), steel, Vector3(0, 1.04 * s, 0), n)
	n.scale = Vector3.ONE * k
	return n


## 滚过去的罐子：v 只走正东西或正南北
func _rolling(from: Vector3, v: Vector3, i: int, life: float, dmg: int = 14) -> void:
	var n := Node3D.new()
	var c: Node3D = _can(i, 1.05)
	n.add_child(c)
	c.position.y = 0.9
	c.rotation = Vector3(PI * 0.5, 0, 0) if absf(v.x) > absf(v.z) else Vector3(0, 0, PI * 0.5)
	var h: Vector2 = Vector2(0.85, 1.05) if absf(v.x) > absf(v.z) else Vector2(1.05, 0.85)
	var m: ToyHaz.Mover = ToyHaz.Mover.go(self, from, v, h, dmg, "roll", n, life)
	m.roll = c
	m.roll_v = v.length() / 0.9 * signf(v.x + v.z)


# --- 掉货：砸在脚下和前头，躺下以后朝你滚一趟 ---
func _cans(n: int) -> void:
	_tell(["您的饮料，请取走。", "中奖了，再来一瓶！"].pick_random(), 1.6)
	body.pose("shake")
	vb().shake = 0.7
	_strafe(2.0, 0.34 * n + 0.5)
	for i: int in range(n):
		_after(0.3 + 0.34 * i, func() -> void:
			var to: Vector3 = _aim([0, 1, 2, 3, 0, 1][i % 6])
			var c: Node3D = _can(i, 1.25)
			_drop(c, to, 0.9)
			_zone(Shape.CIRCLE, to, Vector3.FORWARD, {"radius": 2.0}, 0.9, 15, "can", func(_l: bool) -> void:
				ToyKit.snd("can_drop", "metal_hit", 0.0, 0.9 + 0.05 * i)
				_impact(to, 1.6, 0.22)
				var d: Vector3 = _pp() - to
				var v: Vector3 = Vector3(signf(d.x), 0, 0) if absf(d.x) > absf(d.z) else Vector3(0, 0, signf(d.z))
				if v == Vector3.ZERO:
					v = Vector3.RIGHT
				if phase == 2 or i % 2 == 0: # 躺下，先抖一下，再滚
					_zone(Shape.RECT, to, v, {"width": 2.0, "length": 16.0}, 0.62, 0, "roll", func(_q: bool) -> void:
						SFX.play("dash_whoosh", -8.0, 0.8)
						_rolling(to, v * 15.0, i, 1.1))))
	_box_in(2, 11, 0.7)
	_after(0.34 * n + 2.3, func() -> void:
		vb().shake = 0.0
		body.pose("stand")
		_finish(1.2))


# --- 整排滚：八条道，空两条 ---
func _roll(waves: int) -> void:
	_tell("新品上架，整排清仓！", 1.8)
	body.pose("point")
	var side: float = 1.0 if randf() < 0.5 else -1.0
	var hole: int = clampi(int((_pp().z + HD) / LANE), 0, 7)
	for w: int in range(waves):
		var s: float = side * (1.0 if w % 2 == 0 else -1.0)
		hole = clampi(hole + ([-3, -2, 2, 3].pick_random() as int), 0, 7)
		if w == 0 and hole == clampi(int((_pp().z + HD) / LANE), 0, 7):
			hole = posmod(hole + 3, 8)
		var h: int = hole
		_after(0.2 + 1.5 * w, func() -> void:
			vb().open = 1.0
			for l: int in range(8):
				if l == h or l == h + 1 and h < 7 or h == 7 and l == 6:
					continue
				var at := Vector3(-HW * s, 0, -HD + LANE * (l + 0.5))
				_zone(Shape.RECT, at, Vector3(s, 0, 0), {"width": LANE - 0.5, "length": HW * 2.0}, 0.95 if phase == 1 else 0.82, 0, "roll", func(_q: bool) -> void:
					_rolling(at - Vector3(s * 1.5, 0, 0), Vector3(s, 0, 0) * 24.0, l + w, 1.75, 15)))
		_after(0.2 + 1.5 * w + 0.9, func() -> void:
			ToyKit.snd("can_drop", "metal_hit", -2.0, 0.8)
			FX.add_trauma(0.3))
	_after(0.2 + 1.5 * waves + 1.6, func() -> void:
		body.pose("stand")
		_finish(1.3))


# --- 汽水喷枪：转着喷，跟着转就淋不到；喷过的地方黏脚 ---
func _spray() -> void:
	_tell(["摇一摇，更好喝。", "小心，气很足。"].pick_random(), 1.8)
	body.pose("shake")
	vb().shake = 1.0
	var two: bool = phase == 2
	var s: float = 1.0 if randf() < 0.5 else -1.0
	var a: float = atan2(_pp().x - global_position.x, _pp().z - global_position.z) + 1.5 * s
	var list: Array = []
	for i: int in range(2 if two else 1):
		var n := Node3D.new()
		var g: MeshInstance3D = ToyKit.part(ToyKit.extrude(PackedVector2Array([Vector2(-0.30, 0.8), Vector2(0.30, 0.8), Vector2(1.10, 12.4), Vector2(0.6, 13.2), Vector2(0, 12.7), Vector2(-0.6, 13.2), Vector2(-1.10, 12.4)]), 0.5), ToyKit.mat([HOT, COLD][i], 0.09, {}, EDGE), Vector3(0, 0.75, 0), n)
		g.rotation.x = PI * 0.5
		var core: MeshInstance3D = ToyKit.part(ToyKit.extrude(PackedVector2Array([Vector2(-0.12, 0.8), Vector2(0.12, 0.8), Vector2(0.45, 12.0), Vector2(-0.45, 12.0)]), 0.12), ToyKit.mat(Color("#fff6de"), 0.0, {"pat": 4}), Vector3(0, 1.06, 0), n)
		core.rotation.x = PI * 0.5
		list.append({"a": a + PI * i, "spd": -s * (1.45 if two else 1.6), "len": 13.0, "w": 1.7, "node": n})
	var sec: float = 4.6 if phase == 1 else 5.6
	var arm: ToyHaz.Arm = ToyHaz.Arm.go(self, global_position, list, 1.0, sec, 15, "spray")
	arm.inner = 1.2
	var from: Vector3 = global_position
	_after(1.0, func() -> void:
		vb().shake = 0.25
		body.pose("spit")
		body.turn_max = PI
		ToyKit.snd("soda_spray", "extinguisher", 0.0, 1.0))
	for i: int in range(int(sec / 0.45)):
		_after(1.2 + 0.45 * i, func() -> void:
			if not is_instance_valid(arm):
				return
			var ang: float = float(arm.arms[i % arm.arms.size()]["a"])
			var d := Vector3(sin(ang), 0, cos(ang))
			body.look = Vector3(sin(float(arm.arms[0]["a"])), 0, cos(float(arm.arms[0]["a"])))
			vb().open = 0.8
			FX.spawn_sparks(from + d * 12.0 + Vector3.UP * 0.6, d, 6, Color("#fff0c0"))
			if i % 3 == 1:
				ToyKit.snd("soda_spray", "extinguisher", -6.0, 1.1)
			if i % 2 == 0:
				var p: Vector3 = from + d * randf_range(4.5, 11.0)
				if absf(p.x) < HW - 1.0 and absf(p.z) < HD - 1.0:
					_pool(_ground(p), 1.5, 3.2, [HOT, COLD][i / 2 % 2 if two else 0], 4, "soda", 0.35))
	_after(1.0 + sec + 0.2, func() -> void:
		vb().shake = 0.0
		body.turn_max = 0.6
		body.pose("stand")
		_finish(1.4))


# --- 找零：硬币一圈撒出去，停一下，又被吸回来 ---
func _coins(waves: int) -> void:
	_tell(["找您……五毛。", "零钱，自己捡。"].pick_random(), 1.6)
	body.pose("wide" if body.poses.has("wide") else "spit")
	for w: int in range(waves):
		_after(0.5 + 1.0 * w, func() -> void:
			vb().open = 1.0
			body.kick("waist", Vector3(5, 0, 0))
			SFX.play("coin_pickup" if SFX.has_sound("coin_pickup") else "lamp_ding", 0.0, 0.9)
			var n: int = 12 if phase == 1 else 14
			var home: Vector3 = global_position
			for i: int in range(n):
				var a: float = TAU * (i + 0.5 * (w % 2)) / n
				var d := Vector3(sin(a), 0, cos(a))
				var c := Node3D.new()
				var g: MeshInstance3D = ToyKit.part(ToyKit.tube(0.52, 0.52, 0.18, 16), ToyKit.mat(Color("#ffd24a"), 0.07, {}, EDGE), Vector3.ZERO, c)
				g.rotation.x = PI * 0.5
				var out: float = 1.15
				_proj(c, home + Vector3.UP * 0.9 + d * 1.4, {"vel": d * 9.5, "radius": 0.5, "dmg": 11, "key": "coin", "life": 3.1, "spin": 9.0, "ghost": true, "steer": func(p: Dictionary, _dt: float) -> void:
					var t: float = float(p["t"])
					var sp: float = 9.5 if t < out else (0.0 if t < out + 0.45 else -minf(15.0, 26.0 * (t - out - 0.45)))
					p["vel"] = d * sp
					if sp < 0.0 and _flat_dist((p["node"] as Node3D).global_position, home) < 1.0:
						p["life"] = 0.0}))
	_after(0.5 + 1.0 * waves + 2.2, func() -> void:
		body.pose("stand")
		_finish(1.2))


# --- 热饮冷饮：橙灯是热的，离远点；蓝灯是冷的，贴上来 ---
func _temp(n: int) -> void:
	_tell("橙灯烫手，蓝灯冻脚。", 2.2)
	body.pose("point")
	var one: float = 1.35 if phase == 1 else 1.12
	var was: bool = randf() < 0.5
	for i: int in range(n):
		var hot: bool = not was if randf() < 0.7 else was
		was = hot
		_after(0.3 + one * i, func() -> void:
			vb().mood = HOT if hot else COLD
			vb().price.text = "热" if hot else "冷"
			vb().price.modulate = HOT if hot else COLD
			SFX.play("lamp_ding", -4.0, 0.85 if hot else 1.35)
			var from: Vector3 = global_position
			if hot:
				_zone(Shape.CIRCLE, from, Vector3.FORWARD, {"radius": 7.0, "tint": HOT}, one - 0.15, 17, "hot", func(_l: bool) -> void:
					_impact(from, 4.6, 0.4)
					SFX.play("flame_whoosh", 0.0, 1.0))
			else:
				_zone(Shape.RING, from, Vector3.FORWARD, {"radius": 24.0, "inner": 4.6, "tint": COLD}, one - 0.15, 17, "cold", func(_l: bool) -> void:
					FX.add_trauma(0.35)
					SFX.play("glass_break", -3.0, 1.2)
					for q: int in range(10):
						FX.spawn_sparks(from + Vector3(sin(q * 0.63), 0.05, cos(q * 0.63)) * 7.0, Vector3.UP, 6, Color("#dff6ff"))))
	_after(0.3 + one * n + 0.2, func() -> void:
		vb().mood = Color("#fff2c8")
		vb().price.text = "¥3"
		vb().price.modulate = Color("#7dff9a")
		body.pose("stand")
		_finish(1.3))


# === 大招：补货 ===
func _ultimate() -> void:
	_tell("补货中，请勿靠近。", 2.2)
	body.pose("shake")
	vb().shake = 1.0
	var grid: ShaderMaterial = ToyHaz.marks(self, 4, Vector2(HW, HD) * 2.0, C, REDD, Color("#ffe08a"), 2)
	var cell := Vector2(6.0, 6.5)
	grid.set_shader_parameter("half_box", cell)
	var beats: int = 6 if phase == 1 else 8
	var beat: float = 1.25 if phase == 1 else 1.05
	for i: int in range(beats):
		_after(beat * i, func() -> void:
			grid.set_shader_parameter("gap_a", float(i % 2))
			grid.set_shader_parameter("boom", 0.0)
			_ramp(grid, "k", 0.0, 1.0, beat - 0.12, false)
			SFX.play("lamp_ding", -6.0, 1.0 + 0.06 * i)
			for x: int in range(6):
				for z: int in range(4):
					if (x + z) % 2 == i % 2:
						_drop(_can(x + z * 2 + i, 1.1), _ground(Vector3(-HW + cell.x * (x + 0.5), 0, -HD + cell.y * (z + 0.5))), beat - 0.05, 18.0))
		_after(beat * (i + 1) - 0.05, func() -> void:
			grid.set_shader_parameter("boom", 1.0)
			_ramp(grid, "boom", 1.0, 0.0, 0.2)
			ToyKit.snd("can_drop", "metal_hit", 2.0, 0.75)
			FX.add_trauma(0.45)
			var c := Vector2i(floori((_pp().x + HW) / cell.x), floori((_pp().z + HD) / cell.y))
			if posmod(c.x + c.y, 2) == i % 2:
				_hit(17, _pp() + Vector3(0, 0, -1), "stock"))
	_after(beat * beats + 0.15, func() -> void:
		ToyHaz.fade_out(self, grid, 0.2)
		vb().shake = 0.0
		body.pose("limp")
		_banner("趁现在！", "卡货了")
		_tell("卡……卡住了……这罐送你……", 2.2)
		_gift()
		_finish(3.2))


## 掉一罐能喝的
func _gift() -> void:
	var to: Vector3 = _inside(global_position.lerp(_pp(), 0.5), 2.0)
	var c: Node3D = _can(3, 0.8)
	var glow: MeshInstance3D = ToyKit.part(ToyKit.lathe(PackedVector2Array([Vector2(1.3, 0.02), Vector2(1.55, 0.02), Vector2(1.55, 0.0), Vector2(1.3, 0.0)]), 24), ToyKit.mat(Color("#7dff9a"), 0.0, {"pat": 4, "order": 5}), Vector3(0, -1.0, 0), c)
	glow.scale = Vector3.ONE * 1.1
	_lob(c, global_position + Vector3.UP * 2.0, to + Vector3.UP * 0.9, 0.6, func(_p: Vector3) -> void:
		var d: Node3D = _can(3, 0.8)
		_place(d, to + Vector3.UP * 0.9)
		d.add_child(glow.duplicate())
		var t: Array[float] = [0.0]
		var tm := Timer.new()
		tm.wait_time = 0.05
		tm.autostart = true
		d.add_child(tm)
		tm.timeout.connect(func() -> void:
			t[0] += 0.05
			d.rotation.y += 0.12
			if _flat_dist(_pp(), d.global_position) < 1.7:
				tm.stop()
				_player.call("heal", 15)
				SFX.play("card_gold" if SFX.has_sound("card_gold") else "lamp_ding", -4.0, 1.2)
				_gone(d, 0.12)
			elif t[0] > 7.0:
				tm.stop()
				_gone(d, 0.2)))


func _travel(to: Vector3) -> void: # 左右摇晃着挪过去，像有人在搬它
	body.pose("spit")
	SFX.play("card_slide", -2.0, 0.6)
	_move_to(to, 0.5, 0.8, func() -> void:
		_squash = 0.6
		FX.add_trauma(0.2)
		ToyKit.snd("can_drop", "metal_hit", -6.0, 0.7)
		_arrive())


func _clear_hazards() -> void:
	super._clear_hazards()
	if body != null:
		vb().shake = 0.0
		vb().mood = Color("#fff2c8")
		vb().price.text = "¥3"
		vb().price.modulate = Color("#7dff9a")
		body.turn_max = 0.6
