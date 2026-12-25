class_name EraserBoss
extends ToyBoss
## 橡皮大王：她小时候画不好就擦，擦到最后，画全没了，只剩这块橡皮。《没画完的画》的关底。
## 招式：砸擦（跳起来砸，最后按住来回擦）/ 涂改液 / 修正带（贴上去，再撕下来）/ 擦掉一块（那块地没了）
##       二阶段：铅笔雨（插在地上，过会儿断）/ 改稿（追着你划叉）。
## 大招：全部擦掉——整张纸擦白，只剩一小块画着的岛，跟着岛走；擦完他自己也磨掉一圈，晕三秒。

const PEEL := Color("#ff9fb8")
const NAVY := Color("#2f3f78")
const EDGE := Color("#221626")
const PAPER := Color("#fbf8f0")

var _voids: Array[Dictionary] = []
var _isle: Dictionary = {}


func _init() -> void:
	kind = "橡皮大王"
	src_prefix = "eraser"
	art_dir = "res://boss/art_boss/eraser"
	sprite_height = 5.6
	hit_radius = 1.7
	move_speed = 3.5
	keep_dist = 5.0
	zone_tint = Color("#e0456e")
	ult_name = "全部擦掉"
	ult_sub = "站在还有颜色的地方"
	last_words = "那这次……别擦了……画完它……"


func _make_body() -> ToyBody:
	return EraserBody.new()


func eb() -> EraserBody:
	return body as EraserBody


func _on_intro() -> void:
	_timer = 2.6
	_after(0.8, func() -> void: _tell("画得不像。擦掉。", 2.2))


func _on_phase2() -> void:
	eb().mad = 1.0
	eb().worn = 0.5
	_tell("手画歪了，腿画短了，全都不像！", 2.4)
	body.pose("raise")
	_after(1.1, func() -> void: body.pose("stand"))


func _choose(dist: float) -> String:
	var w: Dictionary = {"slam": 1.2, "fluid": 1.0, "tape": 1.1}
	if _voids.size() < (1 if phase == 1 else 2):
		w["void"] = 0.9
	if phase == 2:
		w["pencils"] = 1.1
		w["redraw"] = 1.1
	if dist > 9.0:
		w["slam"] = 1.6
	return _pick(w)


func _attack(id: String) -> void:
	match id:
		"slam":
			_slam(3 if phase == 1 else 4)
		"fluid":
			_fluid(4 if phase == 1 else 6)
		"tape":
			_tape(3 if phase == 1 else 4)
		"void":
			_void()
		"pencils":
			_pencils(7)
		"redraw":
			_redraw(6)
		_:
			_finish(0.5)


# --- 砸擦 ---
func _slam(left: int) -> void:
	if left == (3 if phase == 1 else 4):
		_tell(["不像。", "这一笔也不要。", "重来。"].pick_random(), 1.4)
	body.pose("raise")
	var to: Vector3 = _aim(1 if left % 2 == 0 else 0)
	var sec: float = 0.85 if phase == 1 else 0.72
	_zone(Shape.CIRCLE, to, Vector3.FORWARD, {"radius": 3.5}, sec, 18, "slam", func(_l: bool) -> void:
		body.snap("slam")
		_squash = 1.0
		_impact(to, 2.8, 0.5)
		ToyKit.snd("rub", "eraser_rub", 0.0, 0.8)
		_crumbs(to, 10))
	_move_to(to, sec, 5.2, func() -> void:
		if left == 2:
			_box_in(3, 11, 0.0)
		_after(0.30, func() -> void:
			if left > 1:
				_slam(left - 1)
			else:
				_rub()))


## 按住，来回擦：一条道擦三遍，擦的方向冲着人
func _rub() -> void:
	body.pose("rub")
	var dir: Vector3 = _lev(_pp() - global_position)
	body.look = dir
	var from: Vector3 = global_position
	var to: Vector3 = _inside(from + dir * 13.0, 1.8)
	var far: float = maxf(5.0, _flat_dist(from, to))
	_tell("擦、擦、擦！", 1.2)
	_zone(Shape.RECT, from - dir * 1.5, dir, {"width": 4.6, "length": far + 3.0}, 0.80, 0, "rub")
	var n: int = 3 if phase == 1 else 4
	var one: float = 0.42
	_after(0.80, func() -> void:
		body.turn_max = 0.0
		var tw: Tween = _tween_on(self)
		for i: int in range(n):
			var a: Vector3 = from if i % 2 == 0 else to
			var b: Vector3 = to if i % 2 == 0 else from
			tw.tween_callback(func() -> void:
				ToyKit.snd("rub", "eraser_rub", 2.0, 1.0 + 0.08 * i)
				FX.add_trauma(0.22))
			tw.tween_method(func(k: float) -> void:
				global_position = _ground(a.lerp(b, k))
				if randf() < 0.3:
					_crumbs(global_position, 2)
				if _flat_dist(global_position, _pp()) < 2.3:
					_hit(16, a, "rub"), 0.0, 1.0, one).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT))
	_after(0.80 + one * n + 0.1, func() -> void:
		body.turn_max = 0.62
		body.pose("stand")
		_finish(1.5))


## 橡皮屑
func _crumbs(at: Vector3, n: int) -> void:
	for i: int in range(n):
		var a: float = randf() * TAU
		var c: MeshInstance3D = ToyKit.part(ToyKit.lathe(PackedVector2Array([Vector2(0, 0.45), Vector2(0.10, 0.25), Vector2(0.12, 0.0), Vector2(0, -0.35)]), 6), ToyKit.mat(PEEL.lerp(Color("#8a8494"), randf() * 0.6), 0.04, {}, EDGE), Vector3.ZERO, null)
		_place(c, at + Vector3(sin(a), 0.4, cos(a)))
		var to: Vector3 = at + Vector3(sin(a), 0.0, cos(a)) * randf_range(2.0, 4.6) + Vector3.UP * 0.15
		var tw: Tween = c.create_tween()
		tw.set_parallel(true)
		tw.tween_property(c, "global_position:x", to.x, 0.45)
		tw.tween_property(c, "global_position:z", to.z, 0.45)
		tw.tween_property(c, "global_position:y", to.y, 0.45).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
		tw.tween_property(c, "rotation", Vector3(randf() * 6.0, randf() * 6.0, 1.5), 0.45)
		tw.chain().tween_interval(0.5)
		tw.chain().tween_callback(func() -> void: _gone(c, 0.15))


# --- 涂改液：甩一圈，粘脚 ---
func _fluid(n: int) -> void:
	_tell(["涂掉，涂掉。", "错别字真多。"].pick_random(), 1.6)
	body.pose("pour")
	_strafe(2.6, 0.30 * n + 0.6)
	for i: int in range(n):
		_after(0.35 + 0.30 * i, func() -> void:
			body.kick("r", Vector3(-7, 0, 0))
			SFX.play("ink_splash" if SFX.has_sound("ink_splash") else "arm_sweep", -5.0, 1.2)
			var to: Vector3 = _aim([0, 1, 2, 3, 1, 0][i % 6])
			var blob := Node3D.new()
			ToyKit.part(ToyKit.ball(0.7, 1.0, 12), ToyKit.mat(PAPER, 0.08, {}, EDGE), Vector3.ZERO, blob)
			_lob(blob, global_position + Vector3.UP * 3.2, to, 0.85, func(_p: Vector3) -> void: pass, 6.0)
			_zone(Shape.CIRCLE, to, Vector3.FORWARD, {"radius": 2.3}, 0.85, 13, "fluid", func(_l: bool) -> void:
				_impact(to, 1.8, 0.16)
				_pool(to, 2.3, 5.0 if phase == 1 else 6.5, PAPER, 4, "fluid", 0.42)))
	_box_in(2 if phase == 1 else 3, 11, 0.8)
	_after(0.30 * n + 1.8, func() -> void:
		body.pose("stand")
		_finish(1.1))


# --- 修正带：一条条贴上去，贴完一起撕 ---
func _tape(n: int) -> void:
	_tell("贴上，再撕掉。", 1.8)
	body.pose("tape")
	_strafe(2.2, 0.55 * n)
	var strips: Array[Dictionary] = []
	var wide: float = 3.0
	for i: int in range(n):
		_after(0.15 + 0.55 * i, func() -> void:
			var flat: bool = i % 2 == 0 # 一横一竖，正好从人身上过
			var dir: Vector3 = Vector3(1, 0, 0) if flat else Vector3(0, 0, 1)
			if randf() < 0.5:
				dir = -dir
			var len: float = (HW if flat else HD) * 2.0
			var off: float = 0.0 if i < 2 else ([-4.2, 4.2].pick_random() as float)
			var c: Vector3 = Vector3(0, 0, clampf(_pp().z + off, -HD + 1.6, HD - 1.6)) if flat else Vector3(clampf(_pp().x + off, -HW + 1.6, HW - 1.6), 0, 0)
			var from: Vector3 = c - dir * len * 0.5
			_zone(Shape.RECT, from, dir, {"width": wide, "length": len}, 0.80, 15, "tape", func(_l: bool) -> void:
				ToyKit.snd("tape_pull", "tape_rewind", 0.0, 1.0)
				FX.add_trauma(0.2)
				strips.append({"node": _strip(from, dir, len, wide), "from": from, "dir": dir, "len": len})))
	var t0: float = 0.15 + 0.55 * n + 0.75
	_after(t0, func() -> void:
		_tell("撕——！", 1.0)
		body.pose("raise"))
	for i: int in range(n):
		_after(t0 + 0.25 + 0.42 * i, func() -> void:
			if i >= strips.size():
				return
			var d: Dictionary = strips[i]
			_zone(Shape.RECT, d["from"], d["dir"], {"width": wide + 0.6, "length": d["len"]}, 0.70, 17, "tape", func(_l: bool) -> void:
				ToyKit.snd("tape_pull", "paper_rip_big", 2.0, 1.2)
				FX.add_trauma(0.3)
				_peel(d)))
	_after(t0 + 0.25 + 0.42 * n + 0.9, func() -> void:
		body.pose("stand")
		_finish(1.4))


func _strip(from: Vector3, dir: Vector3, len: float, wide: float) -> Node3D:
	var n := Node3D.new()
	var m: MeshInstance3D = ToyKit.part(ToyKit.box(wide - 0.5, 0.10, len, 0.0), ToyKit.mat(PAPER, 0.0), Vector3(0, 0, len * 0.5), n)
	m.name = "s"
	for s: float in [-1.0, 1.0]:
		ToyKit.part(ToyKit.box(0.10, 0.11, len), ToyKit.mat(Color("#9fb2cf"), 0.0), Vector3((wide * 0.5 - 0.28) * s, 0, len * 0.5), n)
	_place(n, _ground(from) + Vector3.UP * (ground_y + 0.02))
	n.rotation.y = atan2(dir.x, dir.z)
	n.scale.z = 0.01
	n.create_tween().tween_property(n, "scale:z", 1.0, 0.16)
	return n


func _peel(d: Dictionary) -> void:
	var n: Node3D = d["node"]
	if not is_instance_valid(n):
		return
	var dir: Vector3 = d["dir"]
	for i: int in range(5):
		FX.spawn_dust(_ground((d["from"] as Vector3) + dir * float(d["len"]) * (i + 0.5) / 5.0), Vector3.UP, 5, PAPER, Vector3(0.6, 0.6, 0.6))
	var tw: Tween = n.create_tween()
	tw.set_parallel(true)
	tw.tween_property(n, "rotation:x", -0.5, 0.22).set_ease(Tween.EASE_IN)
	tw.tween_property(n, "scale:z", 0.02, 0.26).set_ease(Tween.EASE_IN)
	tw.tween_property(n, "position:y", 5.0, 0.26).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func() -> void: _gone(n))


# --- 擦掉一块：这四分之一张纸先没收了 ---
func _void() -> void:
	_tell("这一块不要了。", 1.8)
	body.pose("rub")
	var sx: float = signf(_pp().x) if absf(_pp().x) > 0.5 else 1.0
	var sz: float = signf(_pp().z) if absf(_pp().z) > 0.5 else 1.0
	for d: Dictionary in _voids: # 已经擦过的那块不重复
		if absf((d["c"] as Vector3).x - sx * HW * 0.5) < 1.0 and absf((d["c"] as Vector3).z - sz * HD * 0.5) < 1.0:
			sx = -sx
	var c := Vector3(sx * HW * 0.5, 0, sz * HD * 0.5)
	var size := Vector2(HW, HD) - Vector2(0.6, 0.6)
	var m: ShaderMaterial = ToyHaz.marks(self, 3, size + Vector2(1.0, 1.0), c, Color("#e0456e"), Color.WHITE, 1)
	m.set_shader_parameter("half_box", size * 0.5)
	m.set_shader_parameter("k", 0.0)
	_zone(Shape.RECT, c - Vector3(size.x * 0.5, 0, 0), Vector3(1, 0, 0), {"width": size.y, "length": size.x}, 1.45, 14, "void")
	_after(0.55, func() -> void:
		_ramp(m, "k", 0.0, 1.0, 0.9)
		for i: int in range(3):
			_after(0.28 * i, func() -> void:
				ToyKit.snd("rub", "eraser_rub", 0.0, 0.9 + 0.1 * i)
				FX.add_trauma(0.15)
				_crumbs(_inside(c + Vector3(randf_range(-6, 6), 0, randf_range(-4, 4))), 4)))
	_after(1.5, func() -> void: _voids.append({"m": m, "c": c, "half": size * 0.5, "left": 8.0, "cd": 0.0}))
	_after(1.9, func() -> void:
		body.pose("stand")
		_finish(0.6))


func _tick_voids(delta: float) -> void:
	for i: int in range(_voids.size() - 1, -1, -1):
		var d: Dictionary = _voids[i]
		d["left"] = float(d["left"]) - delta
		d["cd"] = float(d["cd"]) - delta
		var c: Vector3 = d["c"]
		var h: Vector2 = d["half"]
		if float(d["cd"]) <= 0.0 and absf(_pp().x - c.x) < h.x - 0.35 and absf(_pp().z - c.z) < h.y - 0.35:
			if _hit(6, _pp() + _lev(c - _pp()), "void", 0.35):
				d["cd"] = 0.8
		if float(d["left"]) <= 0.0:
			_voids.remove_at(i)
			ToyHaz.fade_out(self, d["m"], 0.6)


# --- 铅笔雨：扎在地上，过一会儿断掉 ---
func _pencil() -> Node3D:
	var n := Node3D.new()
	ToyKit.part(ToyKit.tube(0.42, 0.42, 3.4, 6), ToyKit.mat(Color("#2f8f5a"), 0.08, {}, EDGE), Vector3(0, 2.9, 0), n)
	ToyKit.part(ToyKit.tube(0.42, 0.06, 1.1, 6), ToyKit.mat(Color("#f0cf9a"), 0.07, {}, EDGE), Vector3(0, 0.66, 0), n)
	ToyKit.part(ToyKit.tube(0.16, 0.03, 0.4, 6), ToyKit.mat(EDGE, 0.0), Vector3(0, 0.24, 0), n)
	var l: Label3D = ToyKit.text("2B", 0.5, Color("#ffe9a8"))
	l.position = Vector3(0, 3.4, 0.45)
	n.add_child(l)
	return n


func _pencils(n: int) -> void:
	_tell("请使用 2B 铅笔。", 1.8)
	body.pose("raise")
	_strafe(2.4, 0.24 * n)
	for i: int in range(n):
		_after(0.25 + 0.24 * i, func() -> void:
			var to: Vector3 = _aim([0, 1, 2, 3, 0, 1, 3][i % 7])
			_drop(_pencil(), to, 0.85, 17.0)
			_zone(Shape.CIRCLE, to, Vector3.FORWARD, {"radius": 1.7}, 0.85, 13, "pencil", func(_l: bool) -> void:
				_impact(to, 1.2, 0.12)
				SFX.play("block_drop", -4.0, 1.4)
				var p: Node3D = _pencil()
				p.rotation = Vector3(randf_range(-0.16, 0.16), randf() * 6.0, randf_range(-0.16, 0.16))
				_place(p, to)
				_after(0.7, func() -> void:
					_zone(Shape.CIRCLE, to, Vector3.FORWARD, {"radius": 2.7}, 0.75, 14, "pencil", func(_q: bool) -> void:
						_gone(p)
						SFX.play("sword_crash", -8.0, 1.5)
						_impact(to, 2.0, 0.16)
						FX.spawn_sparks(to + Vector3.UP, Vector3.UP, 12, Color("#f0cf9a"))))))
	_after(0.24 * n + 2.7, func() -> void:
		body.pose("stand")
		_finish(1.2))


# --- 改稿：红笔追着你划，每一笔都从上一笔的尾巴接着走 ---
func _redraw(n: int) -> void:
	_tell("这里不对，这里也不对，这里——", 2.0)
	body.pose("tape")
	_strafe(2.0, 0.42 * n)
	var at: Array[Vector3] = [_inside(_pp() + _run_dir() * -7.0, 1.0)]
	for i: int in range(n):
		_after(0.15 + 0.42 * i, func() -> void:
			var a: Vector3 = at[0]
			var want: Vector3 = _pp() + _run_dir() * (1.5 if i % 2 == 0 else 4.5)
			var dir: Vector3 = _lev(want - a)
			var len: float = clampf(_flat_dist(a, want) + 4.0, 7.0, 15.0)
			var b: Vector3 = _inside(a + dir * len, 0.8)
			dir = _lev(b - a)
			len = maxf(4.0, _flat_dist(a, b))
			at[0] = b
			_zone(Shape.RECT, a, dir, {"width": 2.1, "length": len}, 0.72, 14, "redraw", func(_l: bool) -> void:
				SFX.play("crayon_stroke", 0.0, 1.1 + 0.04 * i)
				FX.add_trauma(0.14)
				_stroke(a, dir, len, 1.0, Color("#e0304a"), 0.9)))
	_after(0.15 + 0.42 * n + 0.5, func() -> void: # 最后打个大叉
		var c: Vector3 = _aim(0)
		for s: float in [-1.0, 1.0]:
			var d: Vector3 = Vector3(s, 0, 1).normalized()
			_zone(Shape.RECT, c - d * 7.0, d, {"width": 2.6, "length": 14.0}, 0.85, 17, "redraw", func(_l: bool) -> void:
				_stroke(c - d * 7.0, d, 14.0, 1.4, Color("#e0304a"), 1.1)
				if s > 0.0:
					_impact(c, 2.4, 0.4)
					SFX.play("crayon_stroke", 2.0, 0.8)))
	_after(0.15 + 0.42 * n + 1.9, func() -> void:
		body.pose("stand")
		_finish(1.4))


# === 大招：全部擦掉 ===
func _ultimate() -> void:
	_tell("全都不像，全部擦掉。", 2.6)
	eb().mad = 1.0
	body.pose("rub")
	for i: int in range(_voids.size()):
		ToyHaz.fade_out(self, _voids[i]["m"], 0.2)
	_voids.clear()
	var m: ShaderMaterial = ToyHaz.marks(self, 6, Vector2(HW, HD) * 2.0, C, Color("#e0456e"), Color.WHITE, 1)
	var at: Vector3 = _inside(_pp() * 0.6, 5.5)
	var sec: float = 9.0 if phase == 1 else 11.0
	m.set_shader_parameter("k", 0.0)
	m.set_shader_parameter("at", Vector2(at.x, at.z))
	m.set_shader_parameter("half_box", Vector2(200, 200))
	m.set_shader_parameter("w", 0.0)
	m.set_shader_parameter("r", 4.8)
	_ramp(m, "k", 0.0, 1.0, 1.5)
	_isle = {"m": m, "at": at, "to": at, "t": -1.6, "sec": sec, "cd": 0.0, "at2": Vector3(200, 0, 200), "r": 4.8, "r2": 0.0, "hop": 3.2, "to2": Vector3.ZERO}
	for i: int in range(4):
		_after(0.3 * i, func() -> void:
			ToyKit.snd("rub", "eraser_rub", 2.0, 0.8 + 0.08 * i)
			FX.add_trauma(0.2)
			_crumbs(_rand_spot(2.0), 6))
	for i: int in range(int(sec / 1.5)): # 岛上也不让你站着不动
		_after(2.4 + 1.5 * i, func() -> void:
			var to: Vector3 = _aim(0)
			_drop(_pencil(), to, 0.95, 17.0)
			_zone(Shape.CIRCLE, to, Vector3.FORWARD, {"radius": 1.6}, 0.95, 13, "pencil", func(_l: bool) -> void:
				_impact(to, 1.2, 0.14)
				SFX.play("block_drop", -4.0, 1.4)))
	_after(1.6 + sec, func() -> void:
		if not _isle.is_empty():
			ToyHaz.fade_out(self, _isle["m"], 0.6)
		_isle = {}
		_bleach(-1.0, C)
		eb().worn = minf(1.0, eb().worn + 0.35)
		body.pose("limp")
		_banner("趁现在！", "橡皮磨秃了")
		_tell("怎么……擦不掉……", 2.2)
		_finish(3.4))


## 岛别跑到屏幕下面：会被血条盖住
func _isle_spot() -> Vector3:
	var p: Vector3 = _rand_spot(4.8)
	p.z = minf(p.z, 4.5)
	return p


## 《没画完的画》里，整条街跟着一起褪回铅笔稿，只有岛上还有颜色
func _bleach(r: float, at: Vector3) -> void:
	var flow: Variant = _world.get("_stage_flow") if is_instance_valid(_world) else null
	if flow is StageFlow and is_instance_valid(flow) and StageRun.world == "blank":
		(flow as StageFlow).ink_ask = r
		(flow as StageFlow).ink_from = at


func _tick_isle(delta: float) -> void:
	_isle["t"] = float(_isle["t"]) + delta
	var t: float = float(_isle["t"])
	var m: ShaderMaterial = _isle["m"]
	var at: Vector3 = _isle["at"]
	var k: float = clampf(t / float(_isle["sec"]), 0.0, 1.0)
	if phase == 2: # 岛会换地方：新的先画出来，旧的再擦掉
		_isle["hop"] = float(_isle["hop"]) - delta
		var hop: float = float(_isle["hop"])
		if hop <= 0.0:
			_isle["at"] = _isle["at2"]
			at = _isle["at"]
			_isle["at2"] = Vector3(200, 0, 200)
			_isle["r2"] = 0.0
			_isle["hop"] = 3.4
			hop = 3.4
			ToyKit.snd("rub", "eraser_rub", 0.0, 1.1)
		elif hop < 1.7 and (_isle["at2"] as Vector3).x > 100.0 and t < float(_isle["sec"]) - 2.0:
			var p: Vector3 = _isle_spot()
			for q: int in range(16):
				if _flat_dist(p, at) > 7.0 and _flat_dist(p, at) < 11.0:
					break
				p = _isle_spot()
			_isle["at2"] = p
			SFX.play("crayon_stroke", -2.0, 1.2)
			_tell("谁在那边又画了一块？！", 1.0)
		elif (_isle["at2"] as Vector3).x > 100.0:
			_isle["hop"] = maxf(hop, 1.75 if t >= float(_isle["sec"]) - 2.0 else hop)
		if (_isle["at2"] as Vector3).x < 100.0:
			_isle["r2"] = move_toward(float(_isle["r2"]), 4.2, delta * 9.0)
	elif t > 0.0:
		if _flat_dist(at, _isle["to"]) < 0.5:
			_isle["to"] = _isle_spot()
		at = at.move_toward(_isle["to"], delta * lerpf(2.2, 3.4, k))
		_isle["at"] = at
	var r: float = lerpf(4.8, 3.6, k) if phase == 1 else 4.2
	_isle["r"] = r
	var a2: Vector3 = _isle["at2"]
	m.set_shader_parameter("at", Vector2(at.x, at.z))
	m.set_shader_parameter("r", r)
	m.set_shader_parameter("half_box", Vector2(a2.x, a2.z))
	m.set_shader_parameter("w", _isle["r2"])
	_bleach(r + 2.6, at)
	_isle["cd"] = float(_isle["cd"]) - delta
	if t > 0.0 and float(_isle["cd"]) <= 0.0 and _flat_dist(_pp(), at) > r + 0.25 and _flat_dist(_pp(), a2) > float(_isle["r2"]) + 0.25:
		if _hit(8, _pp() + (_pp() - at).normalized(), "blank"):
			_isle["cd"] = 0.75


func _on_tick(delta: float) -> void:
	_tick_voids(delta)
	if not _isle.is_empty():
		_tick_isle(delta)


func counter_spot() -> Array:
	if not _isle.is_empty():
		var a2: Vector3 = _isle["at2"]
		var p: Vector3 = a2 if a2.x < 100.0 else _isle["at"]
		return [p, p, false]
	return []


func _travel(to: Vector3) -> void: # 贴着地滑过去，后面留一道擦痕
	body.pose("rub")
	ToyKit.snd("rub", "eraser_rub", -4.0, 1.2)
	var from: Vector3 = global_position
	_move_to(to, 0.42, 0.0, func() -> void:
		_stroke(from, _lev(to - from), _flat_dist(from, to), 1.6, Color(PAPER, 0.7), 0.7)
		_squash = 0.5
		_arrive())


func _clear_hazards() -> void:
	super._clear_hazards()
	_voids.clear()
	_isle = {}
	_bleach(-1.0, C)
	if body != null:
		body.turn_max = 0.62
