class_name MountainBoss
extends GrandBoss
## 山神：他就是地图上那座山。身子是一层层叠起来的等高线模型，挨打会被一层层敲掉；挪地方时整个人摊平成等高线滑过去。
## 招式：等高线（从写海拔数字的断口钻过去）/ 起山 / 点坐标 / 滑坡 / 折图边 / 二阶段喷发；大招：涨潮，往高处跑。

const RUST := Color("#c8452c")
const MAT_CREAM := Color("#f3ead2")

var body: TerrainBody
var _rings: Array[Dictionary] = []
var _tide: Dictionary = {}
var _peel_at: Array[float] = [0.90, 0.80, 0.70, 0.59]
var _cascade_to: float = 0.0
var _flat_to: float = -1.0


func _init() -> void:
	kind = "山神"
	src_prefix = "mountain"
	art_dir = "res://boss/art_boss/mountain"
	sprite_height = 4.6
	hit_radius = 2.0
	move_speed = 2.9
	keep_dist = 5.0
	zone_tint = Color("#e0522f")
	ult_name = "涨潮"
	ult_sub = "海拔五十米以下，全淹"


func _ready() -> void:
	super._ready()
	_sprite.visible = false
	body = TerrainBody.new()
	_pivot.add_child(body)
	(_shadow.material_override as StandardMaterial3D).albedo_color = Color(0.20, 0.13, 0.08, 0.42)
	_shadow.scale = Vector3.ONE * 1.5


## 出场：地图上先冒出几圈等高线，然后整座山拔起来
func _enter_scene() -> void:
	global_position = _ground(Vector3(0, 0, -4.8))
	body.flat = 1.0
	SFX.play("rock_rise", 2.0)
	FX.add_trauma(0.3)
	var tw: Tween = create_tween()
	tw.tween_interval(0.55)
	tw.tween_callback(func() -> void: _stand(0.45))
	tw.tween_interval(0.35)
	tw.tween_callback(func() -> void: _boom(3.6, 0.6))


func _on_intro() -> void:
	_timer = 2.1
	_after(1.0, func() -> void: _tell("谁在地图上乱画？", 1.8))


func _on_phase2() -> void:
	_tell("你以为我是山？我是火山。", 2.2)
	body.rebuild()
	create_tween().tween_property(body, "hot", 1.0, 1.2)
	body.angry = 1.0
	_peel_at = [0.40, 0.30, 0.20, 0.10]
	_roar(1.0)
	_after(0.9, func() -> void: _boom(5.0, 0.9))


func _tell(text: String, sec: float) -> void:
	var flow: Variant = _world.get("_stage_flow") if is_instance_valid(_world) else null
	if flow is StageFlow and is_instance_valid(flow):
		(flow as StageFlow).get_ui().caption(text, sec)
	else:
		_say(text, sec)


func _roar(sec: float) -> void:
	SFX.play("giant_roar", 0.0, 1.05)
	var tw: Tween = create_tween()
	tw.tween_property(body, "open", 1.0, 0.14)
	tw.tween_interval(sec)
	tw.tween_property(body, "open", 0.0, 0.2)


func _boom(r: float, trauma: float) -> void:
	_impact(global_position, r, trauma)
	SFX.play("mountain_step", 2.0, 0.95 + randf() * 0.1)


func _stand(sec: float) -> void:
	create_tween().tween_property(body, "flat", 0.0, sec).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _melt(sec: float) -> void:
	create_tween().tween_property(body, "flat", 1.0, sec).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


# === 出招 ===
func _choose(dist: float) -> String:
	var w: Dictionary = {"rings": 1.2, "peaks": 1.0, "grid": 1.0, "slide": 1.0, "fold": 0.6}
	if dist < 5.0:
		w = {"rings": 1.5, "slide": 0.8, "fold": 0.7, "grid": 0.6, "peaks": 0.6}
	if phase == 2:
		w["erupt"] = 1.3
	return _pick(w)


func _attack(id: String) -> void:
	match id:
		"rings":
			_contour(4 if phase == 2 else 3)
		"peaks":
			_peaks(8 if phase == 2 else 6)
		"grid":
			_grid(3 if phase == 2 else 2)
		"slide":
			_slide(2 if phase == 2 else 1)
		"fold":
			_fold()
		"erupt":
			_erupt()
		_:
			_finish(0.5)


# --- 等高线：跺一脚，一圈线往外扩；线断开的地方写着海拔数字，从那儿钻 ---
func _contour(n: int) -> void:
	body.angry = 0.8
	for i: int in range(n):
		_after(0.25 + 0.86 * i, func() -> void:
			body.hand(0, Vector3(-2.6, 4.6, 0.6), 1.0)
			body.hand(1, Vector3(2.6, 4.6, 0.6), 1.0)
			SFX.play("giant_windup", -6.0, 1.3))
		_after(0.25 + 0.86 * i + 0.42, func() -> void:
			body.hand(0, Vector3(-2.9, 0.4, 1.2), 1.0)
			body.hand(1, Vector3(2.9, 0.4, 1.2), 1.0)
			_boom(3.4, 0.45)
			_ring(i))
	_after(0.25 + 0.86 * n + 0.9, func() -> void:
		_hands_off()
		_finish(1.0))


func _ring(i: int) -> void:
	var size: float = 62.0
	var pm := PlaneMesh.new()
	pm.size = Vector2(size, size)
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = preload("res://boss/grand/topo/ring.gdshader")
	m.render_priority = 3
	m.set_shader_parameter("size", size)
	if phase == 2:
		m.set_shader_parameter("col", Color("#f0641e"))
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(mi)
	mi.global_position = _ground(global_position) + Vector3.UP * 0.10
	_extras.append(mi)
	# 断口开在你旁边一点，得挪两步
	var to: Vector3 = _pp() - global_position
	var a: float = atan2(to.z, to.x) + [-1.0, 1.0].pick_random() * randf_range(2.2, 4.0) / maxf(to.length(), 3.0)
	m.set_shader_parameter("gap_a", a)
	var lab := Label3D.new()
	lab.text = str(800 + 200 * i + randi_range(0, 9) * 10)
	lab.font = _font()
	lab.font_size = 150
	lab.pixel_size = 0.0085
	lab.modulate = RUST if phase == 1 else Color("#ff7a2a")
	lab.outline_modulate = MAT_CREAM
	lab.outline_size = 34
	lab.rotation.x = -PI * 0.5
	lab.render_priority = 6
	lab.outline_render_priority = 5
	lab.shaded = false
	mi.add_child(lab)
	_rings.append({"n": mi, "m": m, "r": 1.6, "a": a, "lab": lab, "hit": false, "c": mi.global_position})


static func _font() -> Font:
	return P5Theme.serif_heavy_font()


func _tick_rings(delta: float) -> void:
	for i: int in range(_rings.size() - 1, -1, -1):
		var q: Dictionary = _rings[i]
		var n: MeshInstance3D = q["n"]
		if not is_instance_valid(n):
			_rings.remove_at(i)
			continue
		var r: float = float(q["r"]) + (8.6 + (1.2 if phase == 2 else 0.0)) * delta
		q["r"] = r
		var m: ShaderMaterial = q["m"]
		var gap: float = minf(1.75, r * 1.1)
		m.set_shader_parameter("r", r)
		m.set_shader_parameter("gap_w", gap)
		m.set_shader_parameter("fade", clampf((29.0 - r) / 4.0, 0.0, 1.0))
		var a: float = q["a"]
		(q["lab"] as Label3D).position = Vector3(cos(a) * r, 0.05, sin(a) * r)
		var v: Vector3 = _pp() - (q["c"] as Vector3)
		v.y = 0.0
		if not bool(q["hit"]) and absf(v.length() - r) < 0.42 and r < 27.0:
			var da: float = absf(wrapf(atan2(v.z, v.x) - a, -PI, PI)) * r
			if da > gap - 0.15 and _hit(14, q["c"], "contour"):
				q["hit"] = true
		if r > 29.0:
			n.queue_free()
			_rings.remove_at(i)


# --- 起山：你脚下的等高线越收越紧，然后顶起一座小山 ---
func _peaks(n: int) -> void:
	_tell("这里，海拔该改改。", 1.6)
	body.hand(0, Vector3(-2.0, 0.6, 1.8), 1.0)
	body.hand(1, Vector3(2.0, 0.6, 1.8), 1.0)
	_strafe(2.2, 0.42 * n + 0.6)
	for i: int in range(n):
		_after(0.35 + 0.42 * i, func() -> void:
			var at: Vector3 = _inside(_aim(i), 1.5)
			_zone(Shape.CIRCLE, at, Vector3.FORWARD, {"radius": 2.0}, 0.82, 14, "peak", func(_l: bool) -> void: _peak(at)))
	_after(0.35 + 0.42 * n + 0.9, func() -> void:
		_hands_off()
		_finish(1.1))


func _peak(at: Vector3) -> void:
	var p := Node3D.new()
	get_parent().add_child(p)
	_extras.append(p)
	p.global_position = _ground(at)
	var cols: Array = ["#7fa36a", "#c9cf8e", "#ddb478", "#a8694a", "#fffaf0"] if phase == 1 else ["#3b3034", "#544344", "#6b504a", "#c8502c", "#ffb23e"]
	for j: int in range(5):
		var mi := MeshInstance3D.new()
		mi.mesh = TerrainBody.slab(1.75 - 0.34 * j, 0.46, 40 + j)
		mi.material_override = TerrainBody.slab_mat(Color(cols[j]))
		mi.position.y = 0.46 * j
		p.add_child(mi)
	p.rotation.y = randf() * TAU
	p.scale = Vector3(1, 0.02, 1)
	var tw: Tween = p.create_tween()
	tw.tween_property(p, "scale:y", 1.0, 0.13).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.1)
	tw.tween_property(p, "scale:y", 0.02, 0.22).set_ease(Tween.EASE_IN)
	tw.tween_callback(p.queue_free)
	FX.add_trauma(0.22)
	FX.spawn_dust(at + Vector3.UP * 0.4, Vector3.UP, 12, Color("#cdb48a"), Vector3(1.3, 0.3, 1.3))
	SFX.play("rock_rise", -2.0, 1.25 + randf() * 0.2)


# --- 点坐标：地图格子报出来，图钉就扎下来 ---
func _grid(rounds: int) -> void:
	_strafe(2.2, 1.25 * rounds)
	for k: int in range(rounds):
		_after(0.15 + 1.25 * k, func() -> void:
			var cw: float = 4.5
			var ch: float = 26.0 / 6.0
			var pc := Vector2i(clampi(int((_pp().x + HW) / cw), 0, 7), clampi(int((_pp().z + HD) / ch), 0, 5))
			var cells: Array[Vector2i] = []
			if phase == 2 and k % 2 == 1: # 整行整列
				for x: int in range(8):
					cells.append(Vector2i(x, pc.y))
				for y: int in range(6):
					if y != pc.y:
						cells.append(Vector2i(pc.x, y))
				_tell("第%d行，%s列，全部。" % [pc.y + 1, "ABCDEFGH"[pc.x]], 1.5)
			else:
				cells.append(pc)
				var around: Array[Vector2i] = []
				for dx: int in range(-2, 3):
					for dy: int in range(-1, 2):
						var c := Vector2i(pc.x + dx, pc.y + dy)
						if c != pc and c.x >= 0 and c.x < 8 and c.y >= 0 and c.y < 6:
							around.append(c)
				around.shuffle()
				cells.append_array(around.slice(0, 6))
				_tell("%s%d、%s%d、%s%d……" % ["ABCDEFGH"[cells[0].x], cells[0].y + 1, "ABCDEFGH"[cells[1].x], cells[1].y + 1, "ABCDEFGH"[cells[2].x], cells[2].y + 1], 1.4)
			SFX.play("stamp_slam", -4.0, 1.5)
			for c: Vector2i in cells:
				var mid := Vector3(-HW + (c.x + 0.5) * cw, 0, -HD + (c.y + 0.5) * ch)
				var top := mid - Vector3(0, 0, ch * 0.5 - 0.15)
				_zone(Shape.RECT, top, Vector3.BACK, {"width": cw - 0.3, "length": ch - 0.3}, 1.0, 16, "grid", func(_l: bool) -> void: _shake_pin(mid))
				_after(0.62, func() -> void: _pin(mid)))
	_after(0.15 + 1.25 * rounds + 0.3, func() -> void: _finish(1.1))


func _shake_pin(at: Vector3) -> void:
	FX.add_trauma(0.12)
	FX.spawn_dust(at + Vector3.UP * 0.2, Vector3.UP, 6, Color("#e8dcc0"), Vector3(0.6, 0.1, 0.6))


func _pin(at: Vector3) -> void:
	var p := Node3D.new()
	get_parent().add_child(p)
	_extras.append(p)
	var s := SphereMesh.new()
	s.radius = 0.85
	s.height = 1.7
	var red: Color = Color("#d8382c") if phase == 1 else Color("#ff7a1e")
	p.add_child(TerrainBody.piece(s, red, Vector3(0, 3.1, 0)))
	var hi := SphereMesh.new()
	hi.radius = 0.22
	hi.height = 0.44
	p.add_child(TerrainBody.piece(hi, Color(1.15, 1.0, 0.95), Vector3(-0.32, 3.55, 0.62)))
	var c := CylinderMesh.new()
	c.top_radius = 0.11
	c.bottom_radius = 0.02
	c.height = 2.5
	p.add_child(TerrainBody.piece(c, Color("#6d6660"), Vector3(0, 1.25, 0)))
	var g: Vector3 = _ground(at)
	p.global_position = g + Vector3.UP * 15.0
	p.rotation.z = randf_range(-0.16, 0.16)
	var tw: Tween = p.create_tween()
	tw.tween_property(p, "global_position:y", g.y - 0.3, 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void: SFX.play("block_drop", -5.0, 1.1 + randf() * 0.2))
	tw.tween_interval(0.55)
	tw.tween_property(p, "scale", Vector3.ONE * 0.01, 0.18)
	tw.tween_callback(p.queue_free)


# --- 滑坡：身子往前一倒，整座山一层追一层滑过去，再摞起来 ---
func _slide(left: int) -> void:
	var dir: Vector3 = _dir_to(_pp())
	var from: Vector3 = global_position
	var to: Vector3 = _inside(from + dir * 15.0, 2.2)
	var long: float = _flat_dist(from, to)
	if long < 6.0: # 贴着边：先挪到场子里
		_travel_then(_inside(_pp() + Vector3(-signf(_pp().x + 0.01) * 9.0, 0, -signf(_pp().z + 0.01) * 4.0), 3.0), func() -> void: _slide(left))
		return
	body.angry = 1.0
	_tell("要滑坡了。" if left == 1 else "滑坡，两次。", 1.2)
	SFX.play("giant_windup", -1.0, 0.85)
	body.hand(0, Vector3(-2.2, 3.6, -1.0), 1.0)
	body.hand(1, Vector3(2.2, 3.6, -1.0), 1.0)
	_zone(Shape.RECT, from, dir, {"width": 5.4, "length": long + 2.4}, 1.05, 18, "slide", func(_l: bool) -> void:
		SFX.play("landslide", 3.0)
		body.cascade = 0.055
		body.hand(0, Vector3(-2.4, 0.6, 1.8), 1.0)
		body.hand(1, Vector3(2.4, 0.6, 1.8), 1.0)
		_move_to(to, 0.34, 0.0, func() -> void:
			FX.add_trauma(0.7)
			for i: int in range(6):
				var q: Vector3 = from.lerp(to, (i + 0.5) / 6.0)
				FX.spawn_dust(q + Vector3.UP * 0.4, Vector3.UP, 10, Color("#cdb48a"), Vector3(1.6, 0.3, 1.6))
			_after(0.55, func() -> void:
				body.cascade = 0.0
				body.angry = 0.0
				_hands_off()
				SFX.play("mountain_step", 0.0, 1.1)
				if left > 1:
					_after(0.25, func() -> void: _slide(left - 1))
				else:
					_finish(1.7)))) # 刚摞起来站不稳：破绽


func _travel_then(to: Vector3, cb: Callable) -> void:
	_melt(0.22)
	SFX.play("landslide", -6.0, 1.4)
	_after(0.22, func() -> void:
		_move_to(to, 0.45, 0.0, func() -> void:
			_stand(0.32)
			_after(0.16, func() -> void: _boom(2.6, 0.3))
			_after(0.36, cb)))


func _travel(to: Vector3) -> void:
	_travel_then(to, _arrive)


# --- 折图边：地图边上的折页翻过来，盖住小半张图 ---
func _fold() -> void:
	var side: float = 1.0 if _pp().x > 0.0 else -1.0
	var w: float = 15.5
	_tell("地图，是要折起来的。", 1.7)
	body.hand(0 if side < 0.0 else 1, Vector3(side * 4.2, 3.4, 0.0), 1.0)
	var hinge := Node3D.new()
	get_parent().add_child(hinge)
	_extras.append(hinge)
	hinge.global_position = Vector3(side * (HW + 0.6), _ground(Vector3.ZERO).y + 0.16, 0)
	var pm := PlaneMesh.new()
	pm.size = Vector2(w, HD * 2.0 + 1.6)
	var page := MeshInstance3D.new()
	page.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = preload("res://boss/grand/topo/flap.gdshader")
	m.render_priority = 5
	page.material_override = m
	page.position = Vector3(side * w * 0.5, 0, 0) # 先躺在图外面
	hinge.add_child(page)
	hinge.rotation.z = 0.0
	SFX.play("page_crumple", 2.0, 0.7)
	_zone(Shape.RECT, Vector3(side * HW, 0, 0), Vector3(-side, 0, 0), {"width": HD * 2.0, "length": w - 0.8}, 1.55, 20, "fold", func(_l: bool) -> void:
		FX.add_trauma(0.8)
		SFX.play("paper_slam", 4.0, 0.7)
		for i: int in range(7):
			FX.spawn_dust(_ground(Vector3(side * (HW - w), 0, -HD + 3.6 * i)) + Vector3.UP * 0.3, Vector3(-side, 0.6, 0), 10, Color("#f3ead2"), Vector3(0.5, 0.2, 1.4)))
	var tw: Tween = hinge.create_tween()
	tw.tween_property(hinge, "rotation:z", side * PI * 0.56, 1.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(hinge, "rotation:z", side * PI, 0.33).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	tw.tween_interval(0.45)
	tw.tween_property(hinge, "rotation:z", 0.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(hinge.queue_free)
	_after(2.0, func() -> void:
		_hands_off()
		_finish(1.2))


# --- 喷发 ---
func _erupt() -> void:
	_tell("往后退，要喷了。", 1.5)
	body.angry = 1.0
	_roar(1.9)
	SFX.play("rock_rise", 2.0, 0.7)
	for i: int in range(14):
		_after(0.45 + 0.13 * i, func() -> void:
			var at: Vector3 = _inside(_aim(i), 1.2)
			var s := SphereMesh.new()
			s.radius = 0.55
			s.height = 1.0
			var b: MeshInstance3D = TerrainBody.piece(s, Color(1.8, 0.75, 0.18))
			var e := ShaderMaterial.new()
			e.shader = preload("res://boss/grand/topo/edge.gdshader")
			e.set_shader_parameter("col", Color("#5a1c10"))
			e.set_shader_parameter("grow", 0.12)
			b.material_override.next_pass = e
			_zone(Shape.CIRCLE, at, Vector3.FORWARD, {"radius": 1.75}, 1.0, 13, "lava")
			SFX.play("arm_sweep", -9.0, 1.5 + randf() * 0.2)
			_lob(b, global_position + Vector3.UP * (body.tall() + 0.4), _ground(at), 1.0, func(p: Vector3) -> void:
				FX.spawn_sparks(p, Vector3.UP, 14, Color("#ff8a2a"))
				FX.spawn_dust(p, Vector3.UP, 5, Color("#5a4640"), Vector3(0.6, 0.2, 0.6))
				FX.add_trauma(0.12)
				SFX.play("stone_split", -7.0, 1.1 + randf() * 0.3)))
	_after(0.45 + 0.13 * 14 + 1.0, func() -> void:
		body.angry = 0.4
		_finish(1.4))


# === 大招：涨潮 ===
func _ultimate() -> void:
	var rounds: int = 3
	_rings.clear()
	var pm := PlaneMesh.new()
	pm.size = Vector2(HW * 2.0 + 14.0, HD * 2.0 + 14.0)
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = preload("res://boss/grand/topo/relief.gdshader")
	m.render_priority = 2
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(mi)
	mi.global_position = Vector3(0, _ground(Vector3.ZERO).y + 0.085, 0)
	_extras.append(mi)
	var hills: Array[Vector4] = [Vector4(0, 0, 0, 1), Vector4(0, 0, 0, 1), Vector4(0, 0, 0, 1), Vector4(0, 0, 0, 1)]
	_tide = {"n": mi, "m": m, "hills": hills, "level": 0.0, "k": 0.0, "grow": 0.0, "labs": []}
	_melt(0.4)
	var step: float = 3.3 if phase == 1 else 2.95
	for r: int in range(rounds):
		_after(0.35 + step * r, func() -> void: _tide_round(r, rounds, step))
	_after(0.35 + step * rounds + 0.1, func() -> void:
		_tide_end()
		_tell("……退潮了。累死我了。", 1.8)
		body.angry = 0.0
		_finish(3.0)) # 你就站在他身边，随便打


func _tide_round(r: int, rounds: int, step: float) -> void:
	if _tide.is_empty():
		return
	for l: Node in _tide["labs"]:
		if is_instance_valid(l):
			l.queue_free()
	_tide["labs"] = []
	var hs: Array[Vector4] = []
	var last: bool = r == rounds - 1
	if last: # 最后一轮：全图最高的地方就是他自己
		var at: Vector3 = _spot_from_player(7.5, 11.0, [])
		global_position = _ground(at)
		hs.append(Vector4(at.x, at.z, 1.0, 4.6))
		_tell("现在，全图最高的地方——是我。", 2.0)
	else:
		_tell(["海拔五十米以下，全淹！", "再淹一次！"][mini(r, 1)], 1.8)
	var good: int = 0 if last else (2 if r == 0 else 1)
	var taken: Array[Vector3] = []
	for i: int in range(good):
		var at: Vector3 = _spot_from_player(5.0, 10.5, taken)
		taken.append(at)
		hs.append(Vector4(at.x, at.z, randf_range(0.86, 0.96), 3.7))
	if last:
		taken.append(global_position)
	while hs.size() < 4 and hs.size() < good + 2 + int(last): # 看着像山，其实不够高
		var at: Vector3 = _spot_from_player(4.0, 11.0, taken)
		taken.append(at)
		hs.append(Vector4(at.x, at.z, randf_range(0.34, 0.44), 3.6))
	while hs.size() < 4:
		hs.append(Vector4(0, 0, 0, 1))
	_tide["hills"] = hs
	(_tide["m"] as ShaderMaterial).set_shader_parameter("boom", 0.0)
	for h: Vector4 in hs:
		if h.z <= 0.01:
			continue
		var lab := Label3D.new()
		lab.text = "%d米" % roundi(h.z * 100.0)
		lab.font = _font()
		lab.font_size = 170
		lab.pixel_size = 0.009
		lab.modulate = RUST if h.z > 0.5 else Color("#6f7d64")
		lab.outline_modulate = MAT_CREAM
		lab.outline_size = 40
		lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lab.no_depth_test = true
		lab.render_priority = 20
		lab.outline_render_priority = 19
		get_parent().add_child(lab)
		lab.global_position = _ground(Vector3(h.x, 0, h.y)) + Vector3.UP * (1.2 if not (last and h.z > 0.9) else 5.2)
		_extras.append(lab)
		(_tide["labs"] as Array).append(lab)
	_tide["grow"] = 0.0
	SFX.play("rock_rise", 0.0, 0.9)
	var t: Dictionary = _tide
	var tw: Tween = create_tween()
	tw.tween_method(func(v: float) -> void: t["grow"] = v, 0.0, 1.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(func(v: float) -> void: t["k"] = v, float(t["k"]), 1.0, 0.25)
	if last:
		_after(0.1, func() -> void:
			_stand(0.4)
			_boom(3.0, 0.4))
	_after(0.45, func() -> void:
		SFX.play("flood_rise", 2.0)
		create_tween().tween_method(func(v: float) -> void: t["level"] = v, 0.0, 0.5, step - 1.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN))
	_after(step - 0.62, func() -> void:
		var p: Vector3 = _pp()
		var h: float = _elev(p)
		if h < 0.5:
			_hit(22, global_position, "tide", 0.6)
		FX.add_trauma(0.6)
		SFX.play("flood_rise", 3.0, 1.35)
		var tw2: Tween = create_tween()
		tw2.tween_method(func(v: float) -> void: (t["m"] as ShaderMaterial).set_shader_parameter("boom", v), 1.0, 0.0, 0.3)
		tw2.parallel().tween_method(func(v: float) -> void: t["level"] = v, 0.5, 0.0, 0.45).set_ease(Tween.EASE_IN))


## 和着色器里一模一样的算法
func _elev(p: Vector3) -> float:
	if _tide.is_empty():
		return 0.0
	var q := Vector2(p.x + sin(p.z * 0.9 + 1.0) * 0.16, p.z + cos(p.x * 0.8) * 0.16)
	var h: float = 0.0
	for c: Vector4 in _tide["hills"]:
		h = maxf(h, c.z * exp(-q.distance_squared_to(Vector2(c.x, c.y)) / maxf(c.w * c.w, 0.01)))
	return h


func _spot_from_player(near: float, far: float, taken: Array[Vector3]) -> Vector3:
	var best: Vector3 = _rand_spot(3.5)
	var score: float = -999.0
	for i: int in range(40):
		var p: Vector3 = _rand_spot(3.5)
		var d: float = _flat_dist(p, _pp())
		var s: float = -absf(d - clampf(d, near, far)) * 3.0
		for t: Vector3 in taken:
			s -= maxf(0.0, 8.0 - _flat_dist(p, t))
		if s > score:
			score = s
			best = p
	return best


func _tide_end() -> void:
	if _tide.is_empty():
		return
	var t: Dictionary = _tide
	_tide = {}
	for l: Node in t["labs"]:
		if is_instance_valid(l):
			l.queue_free()
	if is_instance_valid(t["n"]):
		var m: ShaderMaterial = t["m"]
		var tw: Tween = (t["n"] as Node).create_tween()
		tw.tween_method(func(v: float) -> void: m.set_shader_parameter("k", v), 1.0, 0.0, 0.35)
		tw.tween_callback((t["n"] as Node).queue_free)


func _hands_off() -> void:
	body.hand(0, Vector3.ZERO, 0.0)
	body.hand(1, Vector3.ZERO, 0.0)
	body.angry = 0.0 if phase == 1 else 0.4


# === 挨打：血掉到线上就飞一层 ===
func take_damage(amount: int, hit_dir: Vector3, hit_pos: Vector3, source_label: String = "", is_heavy: bool = false) -> bool:
	var ok: bool = super.take_damage(amount, hit_dir, hit_pos, source_label, is_heavy)
	while ok and _state != State.DEAD and not _peel_at.is_empty() and float(hp) < float(max_hp) * _peel_at[0]:
		_peel_at.pop_front()
		if body.peel(hit_dir):
			SFX.play("stone_split", 3.0, 0.9)
			FX.trigger_hitstop(0.08)
			FX.add_trauma(0.35)
			FX.spawn_dust(global_position + Vector3.UP * 1.4, hit_dir, 18, Color("#cdb48a"), Vector3(1.2, 0.5, 1.2))
	return ok


func _on_tick(delta: float) -> void:
	_tick_rings(delta)
	if not _tide.is_empty():
		var m: ShaderMaterial = _tide["m"]
		var hs: PackedVector4Array = []
		for h: Vector4 in _tide["hills"]:
			hs.append(Vector4(h.x, h.y, h.z * float(_tide["grow"]), h.w))
		m.set_shader_parameter("hills", hs)
		m.set_shader_parameter("level", float(_tide["level"]))
		m.set_shader_parameter("k", float(_tide["k"]))


func _tick_visual(delta: float) -> void:
	super._tick_visual(delta)
	if body == null:
		return
	_pivot.scale = Vector3(1.0 + 0.10 * _squash, 1.0 - 0.10 * _squash, 1.0 + 0.10 * _squash)
	body.look = _dir_to(_pp())
	body.tick(delta, global_position)
	body.set_flash(_flash > 0.0)
	_shadow.scale = Vector3.ONE * (1.5 * clampf(1.0 - _air * 0.07, 0.35, 1.0))
	_shadow.visible = body.flat < 0.5 and _state != State.DEAD


func _clear_hazards() -> void:
	super._clear_hazards()
	_rings.clear()
	_tide = {}
	_strafe_left = 0.0
	if body != null:
		body.cascade = 0.0
		_hands_off()
		if body.flat > 0.0 and _state != State.INTRO:
			_stand(0.25)


## 死法：剩下的层一层层往外飞，只留最下面那张纸
func _die() -> void:
	if _state == State.DEAD:
		return
	super._die()
	_sprite.texture = null
	var tw: Tween = create_tween()
	for i: int in range(4):
		tw.tween_interval(0.16)
		tw.tween_callback(func() -> void:
			body.peel(Vector3.RIGHT.rotated(Vector3.UP, i * 1.7))
			SFX.play("stone_split", 1.0, 0.8 + 0.1 * i))
	_after_dead(0.80, func() -> void: body.visible = false)


func _after_dead(sec: float, cb: Callable) -> void:
	get_tree().create_timer(sec).timeout.connect(func() -> void:
		if is_instance_valid(self):
			cb.call())
