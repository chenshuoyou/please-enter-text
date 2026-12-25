class_name MoonBoss
extends GrandBoss
## 疯月亮：从星空里掉下来的月亮，裹着整片夜。
## 招式：月牙回旋 / 吞风 / 流星雨 / 星轨 / 坠月（升到天上，影子追着你，星星先把四周围住）；大招：永夜，只有灯下安全。

const GOLD := Color("#ffcf3f")
const NIGHT := Color("#2f55c8")

var _sucking: float = 0.0


func _init() -> void:
	kind = "疯月亮"
	src_prefix = "moon"
	art_dir = "res://boss/art_boss/moon"
	sprite_height = 5.2
	hit_radius = 1.7
	move_speed = 3.8
	keep_dist = 4.2
	pose_scale = {"slash": 1.0, "inhale": 1.0, "rage": 1.03}
	zone_tint = Color("#ff9a1f")
	ult_name = "永夜"
	ult_sub = "跑进灯光里"


func _on_intro() -> void:
	_timer = 1.8
	_after(0.6, func() -> void: _say("今晚，谁也别睡", 2.2, GOLD))


func _on_phase2() -> void:
	_set_pose("rage")
	_say("哈哈哈哈哈哈哈哈", 2.0, GOLD)


func _tick_visual(delta: float) -> void:
	super._tick_visual(delta)
	_pivot.position.y += 0.5 + sin(float(Time.get_ticks_msec()) * 0.0022) * 0.25


func _choose(dist: float) -> String:
	if dist < 5.0:
		return _pick({"blades": 1.0, "inhale": 1.1, "orbit": 1.1, "rain": 0.7, "fall": 0.8})
	return _pick({"blades": 1.3, "rain": 1.1, "inhale": 0.9, "orbit": 0.6, "fall": 1.1})


func _attack(id: String) -> void:
	match id:
		"blades":
			_blades()
		"inhale":
			_inhale()
		"rain":
			_rain(10 if phase == 1 else 15)
			_after(3.2, func() -> void: _finish(1.0))
		"orbit":
			_orbit()
		"fall":
			_moonfall(2 if phase == 2 else 1)
		_:
			_finish(0.5)


func _crescent(size: float) -> MeshInstance3D:
	var pts := PackedVector2Array()
	for i: int in range(17):
		var a: float = lerpf(-PI * 0.5, PI * 0.5, i / 16.0)
		pts.append(Vector2(cos(a), sin(a)) * size)
	for i: int in range(15, 0, -1):
		var a: float = lerpf(-PI * 0.5, PI * 0.5, i / 16.0)
		pts.append(Vector2(cos(a) * 0.45, sin(a)) * size)
	var tri: PackedInt32Array = Geometry2D.triangulate_polygon(pts)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in tri:
		st.add_vertex(Vector3(pts[k].x, 0, pts[k].y))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _flat(Color(1.0, 0.85, 0.35, 1.0), 1.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


# --- 月牙：扔出去会拐回来 ---
func _blades() -> void:
	_set_pose("slash")
	var waves: int = 3 if phase == 2 else 2
	for w: int in range(waves):
		_after(0.45 + 0.75 * w, func() -> void:
			_face(_pp())
			_squash = 0.7
			SFX.play("flail_whirl", 1.0, 1.2)
			var dir: Vector3 = _dir_to(_pp())
			for i: int in range(3):
				var d: Vector3 = dir.rotated(Vector3.UP, (i - 1) * 0.55)
				var home: Vector3 = global_position
				var bend: float = 0.9 if i == 0 else (-0.9 if i == 2 else (0.5 if w % 2 == 0 else -0.5))
				_proj(_crescent(1.45), global_position + d * 1.5 + Vector3.UP * 0.8, {"vel": d * 13.0, "radius": 1.15, "dmg": 14, "key": "blade", "life": 2.5, "spin": 13.0, "ghost": true, "steer": func(p: Dictionary, delta: float) -> void:
					var n: Node3D = p["node"]
					var back: Vector3 = Vector3(home.x - n.global_position.x, 0, home.z - n.global_position.z)
					var v: Vector3 = p["vel"]
					if float(p["t"]) < 0.75:
						v = v.rotated(Vector3.UP, bend * delta) * (1.0 - 0.9 * delta)
					else:
						v = v.lerp(back.normalized() * 14.0, 1.0 - exp(-3.2 * delta))
					p["vel"] = v}))
	_after(0.45 + 0.75 * waves + 1.5, func() -> void:
		_set_pose("idle")
		_finish(1.1))


# --- 吞风：把人往嘴里吸，最后一口气炸开 ---
func _inhale() -> void:
	_set_pose("inhale")
	_say("呼————", 1.6, GOLD)
	SFX.play("enemy_windup", 2.0, 0.5)
	_sucking = 2.0
	var at: Vector3 = global_position
	_zone(Shape.CIRCLE, at, Vector3.FORWARD, {"radius": 5.2}, 2.1, 24, "gulp", func(_l: bool) -> void:
		_sucking = 0.0
		_impact(at, 5.6, 0.7)
		_set_pose("idle")
		for i: int in range(12 if phase == 2 else 8):
			var d := Vector3(0, 0, 1).rotated(Vector3.UP, TAU * i / (12.0 if phase == 2 else 8.0))
			_proj(_star_node(1.0), at + d * 2.0 + Vector3.UP * 0.9, {"vel": d * 8.0, "radius": 0.6, "dmg": 10, "key": "star", "life": 2.4, "spin": 6.0})
		_finish(1.5))


func _star_node(s: float) -> Node3D:
	var root := Node3D.new()
	var l: Label3D = _label("★", Color(1.0, 0.86, 0.3), Color("#1b2a66"), int(130 * s), 0.0095)
	l.no_depth_test = false
	root.add_child(l)
	return root


func _on_tick(delta: float) -> void:
	_tick_shade(delta)
	if _sucking > 0.0:
		_sucking -= delta
		_pull(global_position, 3.1 if phase == 1 else 3.7, delta)
		if Engine.get_physics_frames() % 5 == 0:
			var a: float = randf() * TAU
			var from: Vector3 = global_position + Vector3(cos(a), 0, sin(a)) * randf_range(7, 10)
			_streak(from, (global_position - from).normalized(), 4.0, 0.35, Color("#9fc4ff"), 0.25, 1.0)


func _begin_phase2() -> void:
	_sucking = 0.0
	super._begin_phase2()


# --- 坠月：升到天上去，影子慢慢追；星星在四周围一圈只留一个口子；影子停住就砸 ---
var _shade: Dictionary = {}


func _moonfall(left: int) -> void:
	_set_pose("rage")
	_say("月亮掉下来，要赔的" if left == 1 else "接住我呀", 1.6, GOLD)
	SFX.play("enemy_windup", 1.0, 0.6)
	var track: float = 1.5 if phase == 1 else 1.25
	create_tween().tween_property(self, "_air", 26.0, 0.45).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_after(0.5, func() -> void:
		_zone(Shape.CIRCLE, _pp(), Vector3.FORWARD, {"radius": 4.6}, track + 0.6, 24, "fall", func(_l: bool) -> void:
			_shade = {}
			_impact(global_position, 5.2, 0.85)
			for i: int in range(8): # 砸碎的光往外溅
				var d := Vector3.BACK.rotated(Vector3.UP, TAU * i / 8.0)
				_proj(_star_node(0.9), global_position + d * 2.0 + Vector3.UP * 0.8, {"vel": d * 9.0, "radius": 0.5, "dmg": 10, "key": "shard", "life": 1.5, "spin": 6.0})
			if left > 1:
				_after(0.5, func() -> void: _moonfall(left - 1))
			else:
				_after(0.5, func() -> void:
					_set_pose("idle")
					_finish(1.7)))
		_shade = _zones[-1]
		_after(0.25, func() -> void: _pen(11, 7.6))
		_after(track, func() -> void: # 影子停住：这时候跑还来得及
			if _shade.is_empty():
				return
			var at: Vector3 = _shade["pos"]
			_shade = {}
			global_position = at
			create_tween().tween_property(self, "_air", 0.0, 0.6).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)))


func _tick_shade(delta: float) -> void:
	if _shade.is_empty() or not is_instance_valid(_shade["node"]):
		return
	var at: Vector3 = (_shade["pos"] as Vector3).move_toward(_ground(_pp()), 5.6 * delta)
	_shade["pos"] = at
	global_position = at
	(_shade["node"] as Node3D).global_position = at + Vector3.UP * 0.07


func _clear_hazards() -> void:
	super._clear_hazards()
	_shade = {}


# --- 流星雨 ---
func _rain(n: int) -> void:
	_set_pose("rage")
	for i: int in range(n):
		_after(0.17 * i, func() -> void:
			var at: Vector3 = _aim(i / 2) if i % 2 == 0 else _rand_spot(1.5)
			_proj(_star_node(1.6), at + Vector3(6.0, 14.0, -4.0), {"vel": Vector3(-6.0, -14.0, 4.0) / 0.95, "life": 0.95})
			_zone(Shape.CIRCLE, at, Vector3.FORWARD, {"radius": 1.9}, 0.95, 13, "meteor", func(_l: bool) -> void:
				_impact(at, 1.9, 0.12)
				FX.spawn_sparks(at + Vector3.UP * 0.4, Vector3.UP, 12, GOLD)))


# --- 星轨：星星绕着它转，圈子一涨一缩 ---
func _orbit() -> void:
	_set_pose("rage")
	_say("转起来！", 1.0, GOLD)
	var n: int = 9 if phase == 2 else 7
	for i: int in range(n):
		var base: float = TAU * i / n
		_proj(_star_node(1.15), global_position + Vector3(cos(base), 0.9, sin(base)) * 1.5, {"vel": Vector3.ZERO, "radius": 0.65, "dmg": 11, "key": "orbit", "life": 4.2, "spin": 5.0, "ghost": true, "steer": func(p: Dictionary, _d: float) -> void:
			var t: float = p["t"]
			var r: float = 1.6 + 6.6 * absf(sin(t * 0.85))
			var a: float = base + t * 2.2
			(p["node"] as Node3D).global_position = global_position + Vector3(cos(a) * r, 0.9, sin(a) * r)})
	_after(1.0, func() -> void:
		_move_to(_inside(_pp(), 3.0), 1.4, 0.0, Callable()))
	_after(4.3, func() -> void:
		_set_pose("idle")
		_finish(1.2))


# --- 大招：天黑，只剩三盏灯；灯会一盏盏灭 ---
func _ultimate() -> void:
	_set_pose("inhale")
	_move_to(Vector3(0, 0, -8.0), 0.4, 3.0, Callable())
	var rounds: int = 3 if phase == 2 else 2
	for r: int in range(rounds):
		_after(0.6 + 2.5 * r, func() -> void:
			var lamps: Array[Vector3] = []
			var count: int = 3 - mini(r, 2)
			for _try: int in range(60):
				var p: Vector3 = _rand_spot(3.6)
				var ok: bool = p.distance_to(global_position) > 4.0
				for q: Vector3 in lamps:
					ok = ok and q.distance_to(p) > 8.0
				if ok:
					lamps.append(p)
				if lamps.size() >= count:
					break
			_night_round(lamps, 2.2 if r == 0 else 2.0))
	_after(0.6 + 2.5 * rounds + 0.3, func() -> void:
		_set_pose("idle")
		_say("天……怎么亮了", 1.6, GOLD)
		_finish(2.4))


func _night_round(lamps: Array[Vector3], sec: float) -> void:
	SFX.play("enemy_windup", 2.0, 0.5)
	# 黑幕：盖住整个擂台，灯下挖洞
	var pm := PlaneMesh.new()
	pm.size = Vector2(HW * 2.0, HD * 2.0)
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = preload("res://boss/grand/night_cover.gdshader")
	m.render_priority = 2
	var arr := PackedVector2Array([Vector2(999, 999), Vector2(999, 999), Vector2(999, 999)])
	for i: int in range(lamps.size()):
		arr[i] = Vector2(lamps[i].x, lamps[i].z)
	m.set_shader_parameter("lamps", arr)
	m.set_shader_parameter("lamp_r", 2.9)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(mi)
	mi.global_position = Vector3(0, 0.12, 0)
	_extras.append(mi)
	mi.create_tween().tween_method(func(k: float) -> void: m.set_shader_parameter("progress", k), 0.0, 1.0, sec)
	_after(sec, func() -> void:
		var safe: bool = false
		for q: Vector3 in lamps:
			safe = safe or _flat_dist(q, _pp()) <= 3.1
		if not safe:
			_hit(26, global_position, "night")
		FX.add_trauma(0.6)
		SFX.play("bomb_explode", 1.0, 0.7)
		m.set_shader_parameter("boom", 1.0)
		var tw: Tween = mi.create_tween()
		tw.tween_method(func(k: float) -> void: m.set_shader_parameter("fade", k), 1.0, 0.0, 0.3)
		tw.tween_callback(mi.queue_free))
