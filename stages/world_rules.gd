class_name WorldRules
extends Node3D
## 每个世界的专属规则。砸场和 Boss 战都生效；Boss 战时会定期送箱子进擂台，让规则有东西可触发。

const POP_WORDS := ["POW!", "BAM!", "ZAP!", "BOOM!", "KA-POW!"]
const POP_COLS := [Color("#ffe000"), Color("#ff3f9a"), Color("#19c8f0")]

var _world: Node3D
var _player: Player
var _id: String = ""
var _t: float = 0.0
var _crate_t: float = 6.0
var _ink: Array[Dictionary] = []
var _ink_step: float = 0.0
var _meteors: Array[Dictionary] = []
var _circles: Array[Dictionary] = []
var _lilies: Array[Dictionary] = []
var _wave: Dictionary = {}
var _frozen: Dictionary = {} # 被闪光拍到的敌人 → 剩余秒数
var _depth: int = 0
static var fired: int = 0 # 规则打出去多少次，自动对局核对用
var _heat: int = 0
var _combo: int = 0
var _combo_t: float = 0.0
var _motes: Array[Dictionary] = [] # 小细胞和纸片刀
var _lamp: Dictionary = {}
static var lamp_at: Variant = null # 影子先生的那盏灯：有它时，那束光就跟着它走
var _was_dash: bool = false
var _rng := RandomNumberGenerator.new()


func setup(world: Node3D, player: Player, id: String) -> void:
	_world = world
	_player = player
	_id = id
	_rng.randomize()
	StageRun.rule_mult = 1.0
	FX.item_broken.connect(_on_broken)
	if id == "chalk":
		_t = 1.5
	elif id == "star":
		_t = 7.0
	elif id == "ukiyo":
		_t = 6.0
	elif id == "onebit":
		_t = 6.0


func _exit_tree() -> void:
	StageRun.rule_mult = 1.0


func _flow() -> StageFlow:
	return get_parent() as StageFlow


func _hit_area(pos: Vector3, r: float, dmg: int, kb: float, stun: float, col: Color) -> void:
	fired += 1
	var arc: Node = _player.get_arcana_runtime()
	if is_instance_valid(arc):
		arc.call("_hit_area", pos, r, dmg, kb, stun, "", col)


## 伤害跟着主角的强度走，后期也有用
func _dmg(base: float) -> int:
	var m: float = RunState.build.get_damage_mult() if RunState.build != null else 1.0
	return maxi(1, roundi(base * m * (1.0 + 0.35 * StageRun.index)))


func _on_broken(pos: Vector3, is_big: bool) -> void:
	if RunState.run_ended or _depth > 0:
		return
	_depth += 1
	match _id:
		"pop":
			_pow(pos, is_big)
		"grid":
			_cell(pos)
		"crayon":
			if randf() < (0.5 if is_big else 0.2):
				_heart(pos)
		"monet":
			if randf() < (0.8 if is_big else 0.3):
				_bloom(pos)
		"riso":
			_reprint(pos, is_big)
		"infra":
			_warm(2 if is_big else 1)
		"topo":
			if is_big or randf() < 0.25:
				_contour(pos)
		"neon":
			_arc(pos)
		"micro":
			for i: int in range(2 if is_big else 1):
				_mote(pos, false, _rng.randf() * TAU)
		"model":
			var a0: float = _rng.randf() * TAU
			for i: int in range(6 if is_big else 3):
				_mote(pos, true, a0 + TAU * i / (6.0 if is_big else 3.0))
		"comic":
			_add_combo(pos)
	_depth -= 1


func _pow(pos: Vector3, is_big: bool) -> void:
	var r: float = 3.6 if is_big else 2.6
	_hit_area(pos, r, _dmg(6.0 if is_big else 3.0), 5.0, 0.35, POP_COLS[0])
	RunState.add_cash(25 if is_big else 10)
	if randf() < 0.45 or is_big:
		var l := ComicWord.new()
		add_child(l)
		l.pop(POP_WORDS.pick_random(), pos + Vector3.UP * 1.4, POP_COLS.pick_random(), 1.25 if is_big else 0.9)


func _cell(pos: Vector3) -> void:
	match WorldDefs.cell_color(pos):
		1:
			ExplosionSystem.detonate(get_tree(), pos + Vector3.UP * 0.4, 2.8, false, null, true, false, 0.8)
			_hit_area(pos, 2.8, _dmg(5.0), 4.0, 0.3, Color("#e2231a"))
		2:
			RunState.add_cash(60)
			FX.spawn_popup(pos + Vector3.UP * 1.2, "+60", false, Color("#f7c900"))
			for i: int in range(6):
				FX.spawn_sparks(pos + Vector3.UP * 0.6, Vector3.UP, 5, Color("#f7c900"))
		3:
			FX.spawn_landing_ring(pos, 4.0)
			FX.spawn_dust(pos + Vector3.UP * 0.4, Vector3.UP, 12, Color("#9fc4ff"), Vector3(1.6, 0.3, 1.6))
			_hit_area(pos, 4.0, _dmg(2.0), 0.0, 1.8, Color("#5a8cff"))


func _heart(pos: Vector3) -> void:
	var l := Label3D.new()
	l.text = "♥"
	l.font = FX.get_ui_font()
	l.font_size = 110
	l.outline_size = 26
	l.pixel_size = 0.0085
	l.modulate = Color("#ff4d6d")
	l.outline_modulate = Color("#5a1020")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.shaded = false
	l.no_depth_test = true
	add_child(l)
	l.global_position = pos + Vector3.UP * 0.8
	var from: Vector3 = l.global_position
	var tw: Tween = l.create_tween()
	tw.tween_property(l, "global_position", from + Vector3(0.0, 1.2, 0.0), 0.25).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(k: float) -> void:
		if is_instance_valid(_player):
			l.global_position = (from + Vector3.UP * 1.2).lerp(_player.global_position + Vector3.UP, k * k), 0.0, 1.0, 0.4)
	tw.tween_callback(func() -> void:
		if is_instance_valid(_player) and _player.can_heal():
			_player.heal(3)
			SFX.play("item_popup", -6.0, 1.4)
		l.queue_free())


func _physics_process(delta: float) -> void:
	if RunState.run_ended or not is_instance_valid(_player):
		return
	match _id:
		"ink":
			_tick_ink(delta)
		"star":
			_tick_star(delta)
		"chalk":
			_tick_chalk(delta)
		"monet":
			_tick_lily(delta)
		"ukiyo":
			_tick_wave(delta)
		"onebit":
			_tick_flash(delta)
		"micro", "model":
			_tick_motes(delta)
		"light":
			_tick_lamp(delta)
		"op":
			_tick_spin(delta)
		"comic":
			_combo_t -= delta
			if _combo > 0 and _combo_t <= 0.0:
				_combo = 0
				StageRun.rule_mult = 1.0
	if _flow().phase == StageFlow.Phase.FINAL:
		_crate_t -= delta
		if _crate_t <= 0.0:
			_crate_t = 8.5
			_drop_crate()


func _arena_point(margin: float) -> Vector3:
	var a: Rect2 = StageLayout.PLAZA.grow(-margin)
	return Vector3(_rng.randf_range(a.position.x, a.end.x), 0.0, _rng.randf_range(a.position.y, a.end.y))


## Boss 战送补给：木箱从天上掉进擂台，砸开能触发这幅画的规则，也可能掉急救包和炸弹
func _drop_crate() -> void:
	var alive: int = 0
	for n: Node in get_tree().get_nodes_in_group(&"stage_crate"):
		alive += 1
	if alive >= 3:
		return
	var p: Vector3 = _arena_point(3.0)
	var spec: Dictionary = BreakableMaterials.get_spec(BreakableMaterials.Type.WOOD_CRATE)
	var sz: Vector3 = spec["size"]
	var b := Breakable.new()
	b.name = "StageCrate"
	b.position = Vector3(p.x, 7.0, p.z)
	b.init_material(BreakableMaterials.Type.WOOD_CRATE)
	b.add_to_group(&"stage_crate")
	_world.get("_breakables_layer").add_child(b)
	FX.spawn_landing_ring(p, sz.x)


# --- 水墨：冲刺泼墨 ---
func _tick_ink(delta: float) -> void:
	if _player.is_dashing():
		_ink_step -= delta
		if _ink_step <= 0.0:
			_ink_step = 0.045
			_add_ink(_player.global_position, _rng.randf_range(1.0, 1.5))
	for i: int in range(_ink.size() - 1, -1, -1):
		var k: Dictionary = _ink[i]
		k["left"] = float(k["left"]) - delta
		k["tick"] = float(k["tick"]) - delta
		if float(k["left"]) <= 0.0:
			_ink.remove_at(i)
			var node: Node3D = k["node"]
			var tw: Tween = node.create_tween()
			(k["mat"] as ShaderMaterial).set_shader_parameter("fade", 1.0) # 没赋过值的参数，渐变会说找不到
			tw.tween_property(k["mat"], "shader_parameter/fade", 0.0, 0.5)
			tw.tween_callback(node.queue_free)
			continue
		if float(k["tick"]) <= 0.0:
			k["tick"] = 0.35
			for cop: Node in get_tree().get_nodes_in_group(&"police"):
				if cop is Police and Vector2(cop.global_position.x - k["pos"].x, cop.global_position.z - k["pos"].z).length() < float(k["r"]) + 0.3:
					(cop as Police).apply_meme_slow(0.35, 0.6)
			for b: Node in get_tree().get_nodes_in_group(&"maodie_boss"):
				if b is Node3D and Vector2(b.global_position.x - k["pos"].x, b.global_position.z - k["pos"].z).length() < float(k["r"]) + 0.8:
					_hit_area(b.global_position, 0.6, _dmg(1.0), 0.0, 0.0, Color("#222222"))
					k["left"] = 0.0
					break


func _add_ink(pos: Vector3, r: float) -> void:
	if _ink.size() > 26:
		_ink[0]["left"] = 0.0
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * r * 2.3
	mi.mesh = plane
	var m := ShaderMaterial.new()
	m.shader = ExtraBossBase.POOL_SHADER
	m.render_priority = 0
	m.set_shader_parameter("tint", Color(0.06, 0.06, 0.08, 0.72))
	m.set_shader_parameter("seed", randf() * 20.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = Vector3(pos.x, FX.sample_ground_y(pos, Tuning.BLOCK_ROAD_Y) + 0.03 + 0.002 * (_ink.size() % 10), pos.z)
	_ink.append({"node": mi, "mat": m, "pos": pos, "r": r, "left": 5.0, "tick": 0.05})


# --- 星夜：流星 ---
func _tick_star(delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		_t = _rng.randf_range(4.5, 6.5) if _flow().is_duel() else _rng.randf_range(5.5, 8.0)
		var c: Vector3 = _player.global_position + Vector3(_rng.randf_range(-6.0, 6.0), 0.0, _rng.randf_range(-5.0, 5.0))
		if _flow().phase == StageFlow.Phase.FINAL:
			c = _arena_point(3.0)
		_meteor(c)
	for i: int in range(_meteors.size() - 1, -1, -1):
		var m: Dictionary = _meteors[i]
		m["t"] = float(m["t"]) + delta
		var k: float = clampf(float(m["t"]) / 1.6, 0.0, 1.0)
		(m["mat"] as ShaderMaterial).set_shader_parameter("progress", k)
		var rock: Node3D = m["rock"]
		rock.global_position = (m["pos"] as Vector3) + Vector3(9.0, 17.0, -6.0) * (1.0 - k * k)
		rock.rotate_y(delta * 6.0)
		if k >= 1.0:
			_meteors.remove_at(i)
			_land(m)


func _meteor(at: Vector3) -> void:
	var pos := Vector3(at.x, FX.sample_ground_y(at, Tuning.BLOCK_ROAD_Y), at.z)
	var mat := ShaderMaterial.new()
	mat.shader = ExtraBossBase.ZONE_SHADER
	mat.render_priority = 2
	mat.set_shader_parameter("shape", 0)
	mat.set_shader_parameter("plane_size", Vector2.ONE * 6.6)
	mat.set_shader_parameter("radius", 3.2)
	mat.set_shader_parameter("tint", Color("#ffb52e"))
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 6.6
	mi.mesh = plane
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = pos + Vector3.UP * 0.08
	var rock := Label3D.new()
	rock.text = "★"
	rock.font = FX.get_ui_font()
	rock.font_size = 260
	rock.outline_size = 40
	rock.pixel_size = 0.0075
	rock.modulate = Color(1.6, 1.35, 0.5)
	rock.outline_modulate = Color("#20306e")
	rock.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	rock.shaded = false
	rock.render_priority = 9
	add_child(rock)
	rock.global_position = pos + Vector3(9.0, 17.0, -6.0)
	_meteors.append({"pos": pos, "mat": mat, "node": mi, "rock": rock, "t": 0.0})


func _land(m: Dictionary) -> void:
	var pos: Vector3 = m["pos"]
	(m["node"] as Node).queue_free()
	(m["rock"] as Node).queue_free()
	ExplosionSystem.detonate(get_tree(), pos + Vector3.UP * 0.4, 3.0, false, null, true, false, 1.0)
	_hit_area(pos, 3.3, _dmg(16.0), 7.0, 1.2, Color("#ffd84a"))
	for i: int in range(3):
		FX.spawn_sparks(pos + Vector3.UP * 0.5, Vector3.UP, 12, Color("#ffd84a"))
	if Vector2(_player.global_position.x - pos.x, _player.global_position.z - pos.z).length() < 3.2:
		_player.take_damage(9, pos, 0.0, 0.0, 1.0, false, "stage_meteor")


# --- 黑板：×2 圈和 ÷2 圈 ---
func _tick_chalk(delta: float) -> void:
	if Time.get_ticks_msec() < QuizSheet.busy_until:
		for c: Dictionary in _circles:
			(c["node"] as Node).queue_free()
		_circles.clear()
		StageRun.rule_mult = 1.0
		_t = 0.6
		return
	_t -= delta
	if _t <= 0.0:
		_t = 11.0
		_place_circles()
	var mult: float = 1.0
	for c: Dictionary in _circles:
		if Vector2(_player.global_position.x - c["pos"].x, _player.global_position.z - c["pos"].z).length() < 3.0:
			mult = float(c["mult"])
	if not is_equal_approx(mult, StageRun.rule_mult):
		StageRun.rule_mult = mult
		if mult > 1.0:
			FX.spawn_popup(_player.global_position + Vector3.UP * 2.2, "伤害 ×2！", true, Color("#ffe98a"))
			SFX.play("item_popup", 0.0, 1.3)
		elif mult < 1.0:
			FX.spawn_popup(_player.global_position + Vector3.UP * 2.2, "伤害 ÷2……", false, Color("#8ac6e8"))


func _place_circles() -> void:
	for c: Dictionary in _circles:
		(c["node"] as Node).queue_free()
	_circles.clear()
	var specs: Array = [[2.0, "×2", Color("#ffe98a")], [2.0, "×2", Color("#ffe98a")], [0.5, "÷2", Color("#8ac6e8")]]
	for s: Array in specs:
		var pos: Vector3
		for _try: int in range(12):
			pos = _arena_point(4.0) if _flow().phase == StageFlow.Phase.FINAL else _player.global_position + Vector3(_rng.randf_range(-13.0, 13.0), 0.0, _rng.randf_range(-9.0, 9.0))
			pos.x = clampf(pos.x, -StageLayout.HALF_W + 4.0, StageLayout.HALF_W - 4.0)
			pos.z = clampf(pos.z, -StageLayout.HALF_D + 4.0, StageLayout.HALF_D - 4.0)
			var ok: bool = true
			for c: Dictionary in _circles:
				ok = ok and (c["pos"] as Vector3).distance_to(pos) > 6.5
			if ok:
				break
		var root := Node3D.new()
		add_child(root)
		root.global_position = Vector3(pos.x, FX.sample_ground_y(pos, Tuning.BLOCK_ROAD_Y) + 0.06, pos.z)
		var ring := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE * 6.4
		ring.mesh = plane
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://stages/chalk_ring.gdshader")
		mat.set_shader_parameter("tint", s[2])
		mat.render_priority = 1
		ring.material_override = mat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(ring)
		var l := Label3D.new()
		l.text = s[1]
		l.font = FX.get_ui_font()
		l.font_size = 190
		l.pixel_size = 0.011
		l.modulate = Color(s[2], 0.9)
		l.outline_modulate = Color(0.1, 0.2, 0.16, 0.8)
		l.outline_size = 14
		l.rotation.x = -PI * 0.5
		l.position.y = 0.02
		l.shaded = false
		l.render_priority = 1
		l.outline_render_priority = 0
		root.add_child(l)
		root.scale = Vector3(0.1, 1.0, 0.1)
		root.create_tween().tween_property(root, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_circles.append({"pos": pos, "mult": s[0], "node": root})


# --- 莲池：砸碎东西开睡莲，踩上去炸水花 ---
func _bloom(pos: Vector3) -> void:
	if _lilies.size() >= 10:
		var old: Dictionary = _lilies.pop_front()
		(old["node"] as Node).queue_free()
	var root := Node3D.new()
	add_child(root)
	root.global_position = Vector3(pos.x, FX.sample_ground_y(pos, Tuning.BLOCK_ROAD_Y) + 0.05, pos.z)
	StageProps._cyl(root, 0.95, 0.95, 0.06, Vector3.ZERO, "#6fae72", 18)
	for ring: Array in [[8, 0.42, 0.20, "#f59ab8"], [5, 0.2, 0.32, "#ffd3df"]]:
		for i: int in range(ring[0]):
			var a: float = TAU * i / float(ring[0])
			StageProps._ball(root, Vector3(0.16, 0.26, 0.16), Vector3(cos(a) * float(ring[1]), float(ring[2]), sin(a) * float(ring[1])), ring[3])
	StageProps._ball(root, Vector3.ONE * 0.13, Vector3(0, 0.36, 0), "#ffd75e")
	for c: Node in root.get_children():
		var mi := c as MeshInstance3D
		# 走半透明阶段，画在滤镜上面，颜色才不会被抹进地里
		var m: StandardMaterial3D = (mi.material_override as StandardMaterial3D).duplicate()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		mi.material_override = m
	root.scale = Vector3.ONE * 0.1
	root.create_tween().tween_property(root, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_lilies.append({"pos": root.global_position, "node": root, "t": 0.0})


func _tick_lily(delta: float) -> void:
	for i: int in range(_lilies.size() - 1, -1, -1):
		var l: Dictionary = _lilies[i]
		l["t"] = float(l["t"]) + delta
		var pos: Vector3 = l["pos"]
		if float(l["t"]) > 0.6 and Vector2(_player.global_position.x - pos.x, _player.global_position.z - pos.z).length() < 1.25:
			_lilies.remove_at(i)
			(l["node"] as Node).queue_free()
			_splash(pos)
		elif float(l["t"]) > 16.0:
			_lilies.remove_at(i)
			(l["node"] as Node).queue_free()


func _splash(pos: Vector3) -> void:
	FX.spawn_landing_ring(pos, 4.2)
	FX.spawn_dust(pos + Vector3.UP * 0.4, Vector3.UP, 14, Color("#a9dbe6"), Vector3(1.4, 0.5, 1.4))
	FX.spawn_sparks(pos + Vector3.UP * 0.5, Vector3.UP, 14, Color("#f59ab8"))
	_hit_area(pos, 4.2, _dmg(9.0), 8.0, 0.7, Color("#7fc6d6"))
	SFX.play("item_popup", -2.0, 1.2)
	if _player.can_heal():
		_player.heal(2)


# --- 浮世：大浪扫街 ---
func _tick_wave(delta: float) -> void:
	if _wave.is_empty():
		_t -= delta
		if _t <= 0.0:
			_t = _rng.randf_range(8.0, 11.0)
			_start_wave()
		return
	var w: Dictionary = _wave
	w["t"] = float(w["t"]) + delta
	var warn: float = 1.5
	var t: float = w["t"]
	var mat: ShaderMaterial = w["mat"]
	mat.set_shader_parameter("progress", clampf(t / warn, 0.0, 1.0))
	if t < warn:
		return
	var node: Node3D = w["node"]
	var dir: float = w["dir"]
	var z: float = w["z"]
	if not bool(w["on"]):
		w["on"] = true
		node.visible = true
		if node is SeaFx: # 立体浪墙从出发时才开始计时
			add_child(node)
		SFX.play("sledge_slam", 1.0, 0.6)
		FX.add_trauma(0.35)
	var x: float = -dir * 34.0 + dir * 26.0 * (t - warn)
	node.global_position = Vector3(x, 0.0, z)
	node.scale.y = 1.0 + 0.08 * sin(t * 9.0)
	if Engine.get_physics_frames() % 6 == 0:
		_hit_area(Vector3(x, 0.0, z), 2.7, _dmg(5.0), 9.0, 0.8, Color("#5f8fc0"))
		FX.spawn_dust(Vector3(x, 0.5, z + _rng.randf_range(-2.2, 2.2)), Vector3.UP, 6, Color("#f4ecd4"), Vector3(0.6, 0.8, 0.6))
	if not bool(w["hit"]) and absf(_player.global_position.x - x) < 1.5 and absf(_player.global_position.z - z) < 2.6:
		w["hit"] = true
		_player.take_damage(9, Vector3(x, 0.0, z), 0.0, 0.0, 1.0, false, "stage_wave")
	if absf(x) > 36.0 and x * dir > 0.0:
		(w["band"] as Node).queue_free()
		node.queue_free()
		_wave = {}


func _start_wave() -> void:
	var z: float = _player.global_position.z + _rng.randf_range(-3.5, 3.5)
	if _flow().phase == StageFlow.Phase.FINAL:
		z = clampf(z, -10.0, 10.0)
	var dir: float = 1.0 if _rng.randf() < 0.5 else -1.0
	var mat := ShaderMaterial.new()
	mat.shader = ExtraBossBase.ZONE_SHADER
	mat.render_priority = 2
	mat.set_shader_parameter("shape", 1)
	mat.set_shader_parameter("plane_size", Vector2(5.0, 68.0))
	mat.set_shader_parameter("rect_size", Vector2(5.0, 68.0))
	mat.set_shader_parameter("tint", Color("#3f8fd8"))
	var band := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(5.0, 68.0)
	band.mesh = plane
	band.material_override = mat
	band.rotation.y = -PI * 0.5 * dir
	band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(band)
	band.global_position = Vector3(0.0, 0.08, z)
	var solid: bool = SeaFx.enabled()
	var node: Node3D = SeaFx.wall(5.0, 2.8, dir, 2.7) if solid else make_wave(5.0, 2.8, dir)
	node.visible = false
	if not solid:
		add_child(node)
	SFX.play("enemy_windup", 0.0, 0.5)
	_wave = {"t": 0.0, "z": z, "dir": dir, "mat": mat, "band": band, "node": node, "on": false, "hit": false}


## 一道往 x 方向卷过去的木版画大浪：几张画好的浪前后错开站着。Boss 也用它
static func make_wave(width: float, height: float, dir: float) -> Node3D:
	var root := Node3D.new()
	var tex: Texture2D = load("res://boss/art_boss/fx_wave.png")
	var n: int = maxi(1, roundi(width / 1.3))
	for i: int in range(n):
		var sp := Sprite3D.new()
		sp.texture = tex
		sp.shaded = false
		sp.flip_h = dir < 0.0
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		sp.pixel_size = height * (1.0 + 0.12 * (i % 2)) / tex.get_height()
		sp.offset = Vector2(0.0, tex.get_height() * 0.5)
		sp.rotation.x = -0.6 # 朝镜头仰一点，俯视也看得到浪花
		sp.render_priority = 3 + i
		root.add_child(sp)
		sp.position = Vector3(-dir * 0.35 * (i % 2), 0.05, lerpf(-width * 0.42, width * 0.42, float(i) / maxi(n - 1, 1) if n > 1 else 0.5))
	return root


# --- 黑白：闪光灯把敌人定住 ---
func _tick_flash(delta: float) -> void:
	for k: Variant in _frozen.keys():
		_frozen[k] = float(_frozen[k]) - delta
		if float(_frozen[k]) <= 0.0 or not is_instance_valid(k):
			_frozen.erase(k)
	StageRun.rule_mult = 2.0 if not _frozen.is_empty() else 1.0
	if not _flow().phase in [StageFlow.Phase.SMASH, StageFlow.Phase.MID, StageFlow.Phase.FINAL]:
		return # 过场和打完以后不闪
	var before: float = _t
	_t -= delta
	if before > 0.8 and _t <= 0.8:
		_ui_toast("看镜头——")
		SFX.play("enemy_windup", -2.0, 1.6)
	if _t > 0.0:
		return
	_t = 10.0
	var cl := CanvasLayer.new()
	cl.layer = 5
	add_child(cl)
	var cr := ColorRect.new()
	cr.color = Color("#f4efdd")
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(cr)
	cr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cr.modulate.a = 0.5
	var tw: Tween = cr.create_tween()
	tw.tween_property(cr, "modulate:a", 0.0, 0.35)
	tw.tween_callback(cl.queue_free)
	SFX.play("glass_break", -4.0, 1.7)
	var n: int = 0
	for cop: Node in get_tree().get_nodes_in_group(&"police"):
		if cop is Police and (cop as Police).global_position.distance_to(_player.global_position) < 15.0:
			(cop as Police).apply_meme_slow(0.02, 2.6)
			_frozen[cop] = 2.6
			n += 1
	for b: Node in get_tree().get_nodes_in_group(&"maodie_boss"):
		if b is Node3D:
			_frozen[b] = 2.6
			n += 1
	if n > 0:
		FX.spawn_popup(_player.global_position + Vector3.UP * 2.2, "定格！伤害 ×2", true, Color("#efe8d2"))


func _ui_toast(txt: String) -> void:
	_flow().get_ui().toast(txt, 0.7)


## 附近的敌人，近的排前面
func _foes(at: Vector3, r: float) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for g: StringName in [&"police", &"maodie_boss"]:
		for n: Node in get_tree().get_nodes_in_group(g):
			if n is Node3D and (n as Node3D).global_position.distance_to(at) < r and not out.has(n):
				out.append(n as Node3D)
	out.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_squared_to(at) < b.global_position.distance_squared_to(at))
	return out


## 规则用的发光材质：走半透明阶段，画在滤镜上面
func _glow_mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _mesh(mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = pos
	return mi


## 地上一圈往外扩的环
func _ring(pos: Vector3, r: float, col: Color, sec: float, wait: float = 0.0) -> void:
	var t := TorusMesh.new()
	t.inner_radius = 0.93
	t.outer_radius = 1.0
	t.rings = 48
	t.ring_segments = 4
	var mat: StandardMaterial3D = _glow_mat(col)
	var mi: MeshInstance3D = _mesh(t, mat, Vector3(pos.x, FX.sample_ground_y(pos, Tuning.BLOCK_ROAD_Y) + 0.08, pos.z))
	mi.scale = Vector3(0.05, 0.3, 0.05)
	var tw: Tween = mi.create_tween()
	tw.tween_interval(wait)
	tw.tween_property(mi, "scale", Vector3(r, 0.3, r), sec).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, sec).set_ease(Tween.EASE_IN)
	tw.tween_callback(mi.queue_free)


# --- 套色：错位再印一遍 ---
func _reprint(pos: Vector3, is_big: bool) -> void:
	var at: Vector3 = pos + Vector3(_rng.randf_range(-1.6, 1.6), 0.0, _rng.randf_range(-1.6, 1.6))
	var r: float = 3.4 if is_big else 2.4
	_ring(pos, r, Color("#e8605c"), 0.3)
	var tw: Tween = create_tween()
	tw.tween_interval(0.35)
	tw.tween_callback(func() -> void:
		if RunState.run_ended:
			return
		_ring(at, r, Color("#2f5f93"), 0.3)
		_ring(at + Vector3(0.18, 0.0, 0.12), r, Color("#f3c53a"), 0.34)
		_hit_area(at, r, _dmg(6.0 if is_big else 3.5), 4.0, 0.3, Color("#2f5f93")))


# --- 红外：升温喷热浪 ---
func _warm(n: int) -> void:
	_heat += n
	if _heat < 8:
		if _heat % 3 == 0:
			FX.spawn_popup(_player.global_position + Vector3.UP * 2.0, "%d°" % (_heat * 100), false, Color("#ff7a92"))
		return
	_heat = 0
	var p: Vector3 = _player.global_position
	for i: int in range(3):
		_ring(p, 7.0 - i, [Color("#ff4a6e"), Color("#ff9a7a"), Color("#ffe2c0")][i], 0.45, 0.07 * i)
	FX.spawn_dust(p + Vector3.UP * 0.4, Vector3.UP, 16, Color("#f08aa0"), Vector3(2.4, 0.4, 2.4))
	_hit_area(p, 7.0, _dmg(12.0), 9.0, 0.8, Color("#ff5c7c"))
	SFX.play("explosion_bomb", -8.0, 1.3)


# --- 等高线：三圈往外推 ---
func _contour(pos: Vector3) -> void:
	for i: int in range(3):
		_ring(pos, 2.2 + 1.5 * i, Color("#a8593a"), 0.5, 0.12 * i)
	_hit_area(pos, 5.2, _dmg(5.0), 11.0, 0.45, Color("#c8553a"))


# --- 霓虹：电弧 ---
func _arc(pos: Vector3) -> void:
	var from: Vector3 = pos + Vector3.UP * 0.7
	var foes: Array[Node3D] = _foes(pos, 9.0)
	for i: int in range(mini(3, foes.size())):
		var to: Vector3 = foes[i].global_position + Vector3.UP * 0.8
		_bolt(from, to, Color("#38dcff") if i % 2 == 0 else Color("#ff4a9e"))
		_hit_area(foes[i].global_position, 0.7, _dmg(4.5), 1.5, 0.5, Color("#38dcff"))
		from = to


func _bolt(a: Vector3, b: Vector3, col: Color) -> void:
	if a.distance_to(b) < 0.1:
		return
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var side: Vector3 = (b - a).cross(Vector3.UP).normalized() * 0.09
	if side.length() < 0.01:
		side = Vector3.RIGHT * 0.09
	for i: int in range(8):
		var k: float = i / 7.0
		var j := Vector3.ZERO if i == 0 or i == 7 else Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf_range(-0.4, 0.4), _rng.randf_range(-0.4, 0.4))
		im.surface_add_vertex(a.lerp(b, k) + j + side)
		im.surface_add_vertex(a.lerp(b, k) + j - side)
	im.surface_end()
	var mat: StandardMaterial3D = _glow_mat(col)
	var mi: MeshInstance3D = _mesh(im, mat, Vector3.ZERO)
	var tw: Tween = mi.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.25)
	tw.tween_callback(mi.queue_free)


# --- 小细胞（会追人）和纸片刀（直着飞）---
func _mote(pos: Vector3, paper: bool, ang: float) -> void:
	if _motes.size() >= 18:
		(_motes.pop_front()["node"] as Node).queue_free()
	var mesh: Mesh
	if paper:
		var b := BoxMesh.new()
		b.size = Vector3(0.5, 0.03, 0.34)
		mesh = b
	else:
		var s := SphereMesh.new()
		s.radius = 0.24
		s.height = 0.4
		s.radial_segments = 14
		s.rings = 7
		mesh = s
	var mi: MeshInstance3D = _mesh(mesh, _glow_mat(Color("#fffaf0") if paper else Color("#f0a08a")), pos + Vector3.UP * 0.7)
	if not paper:
		var core := MeshInstance3D.new()
		core.mesh = mesh
		core.scale = Vector3.ONE * 0.45
		core.position.y = 0.16
		core.material_override = _glow_mat(Color("#b03c48"))
		mi.add_child(core)
	var sp: float = 15.0 if paper else 4.0
	_motes.append({"node": mi, "vel": Vector3(cos(ang), 0.0, sin(ang)) * sp, "left": 0.9 if paper else 5.0, "paper": paper})


func _tick_motes(delta: float) -> void:
	for i: int in range(_motes.size() - 1, -1, -1):
		var m: Dictionary = _motes[i]
		var mi: MeshInstance3D = m["node"]
		var paper: bool = m["paper"]
		m["left"] = float(m["left"]) - delta
		var p: Vector3 = mi.global_position
		var foes: Array[Node3D] = _foes(p, 7.0 if paper else 12.0)
		if not foes.is_empty():
			var to: Vector3 = foes[0].global_position - p
			to.y = 0.0
			if to.length() < 1.15:
				_hit_area(foes[0].global_position, 0.7, _dmg(4.0 if paper else 5.0), 2.0, 0.25, Color("#fffaf0") if paper else Color("#f0a08a"))
				m["left"] = 0.0
			else: # 细胞慢慢追，纸片拐个弯削过去
				m["vel"] = (m["vel"] as Vector3).move_toward(to.normalized() * (15.0 if paper else 8.5), delta * (70.0 if paper else 26.0))
		if float(m["left"]) <= 0.0:
			_motes.remove_at(i)
			mi.queue_free()
			continue
		mi.global_position = p + (m["vel"] as Vector3) * delta
		if paper:
			mi.rotation += Vector3(3.0, 14.0, 5.0) * delta
		else:
			mi.scale = Vector3.ONE * (1.0 + 0.14 * sin(float(m["left"]) * 11.0))


# --- 光之房间：一束会走的光 ---
func _tick_lamp(delta: float) -> void:
	_t += delta
	if _lamp.is_empty():
		var c := CylinderMesh.new()
		c.top_radius = 1.0
		c.bottom_radius = 3.2
		c.height = 9.0
		c.radial_segments = 40
		c.cap_top = false
		c.cap_bottom = false
		var beam: MeshInstance3D = _mesh(c, _glow_mat(Color(1.0, 0.86, 0.62, 0.10)), Vector3.ZERO)
		var d := CylinderMesh.new()
		d.top_radius = 3.2
		d.bottom_radius = 3.2
		d.height = 0.02
		d.radial_segments = 48
		var spot: MeshInstance3D = _mesh(d, _glow_mat(Color(1.0, 0.90, 0.66, 0.42)), Vector3.ZERO)
		_lamp = {"beam": beam, "spot": spot, "heal": 0.0}
	var p := Vector3(sin(_t * 0.23) * 14.0, 0.0, sin(_t * 0.31 + 1.0) * 9.0)
	if lamp_at != null:
		p = lamp_at
	(_lamp["beam"] as Node3D).visible = lamp_at == null
	(_lamp["spot"] as Node3D).visible = lamp_at == null
	p.y = FX.sample_ground_y(p, Tuning.BLOCK_ROAD_Y)
	(_lamp["spot"] as Node3D).global_position = p + Vector3.UP * 0.07
	(_lamp["beam"] as Node3D).global_position = p + Vector3.UP * 4.5
	var on: bool = Vector2(_player.global_position.x - p.x, _player.global_position.z - p.z).length() < 3.3
	if on and StageRun.rule_mult < 1.2:
		fired += 1 # 踩进光里一次
	StageRun.rule_mult = 1.5 if on else 1.0
	((_lamp["spot"] as MeshInstance3D).material_override as StandardMaterial3D).albedo_color.a = 0.62 if on else 0.42
	if on:
		_lamp["heal"] = float(_lamp["heal"]) + delta
		if float(_lamp["heal"]) > 1.6:
			_lamp["heal"] = 0.0
			if _player.can_heal():
				_player.heal(1)


# --- 晃眼街：冲刺停下转晕敌人 ---
func _tick_spin(delta: float) -> void:
	_t -= delta
	var d: bool = _player.is_dashing()
	if _was_dash and not d and _t <= 0.0:
		_t = 2.2
		var p: Vector3 = _player.global_position
		for i: int in range(4):
			_ring(p, 4.2 - 0.9 * i, Color("#1a1f33") if i % 2 == 0 else Color("#fff8ea"), 0.4, 0.05 * i)
		_hit_area(p, 4.2, _dmg(3.0), 0.0, 1.6, Color("#ee5c33"))
	_was_dash = d


# --- 潮漫：连击 ---
func _add_combo(pos: Vector3) -> void:
	_combo += 1
	_combo_t = 3.0
	StageRun.rule_mult = 1.0 + minf(0.6, 0.04 * _combo)
	if _combo >= 3 and (_combo < 12 or _combo % 4 == 0):
		var l := ComicWord.new()
		add_child(l)
		l.pop("×%d" % _combo, pos + Vector3.UP * 1.4, [Color("#ff3d6e"), Color("#ffd23f"), Color("#38d6c8")][_combo % 3], minf(1.4, 0.75 + 0.05 * _combo))


# --- 漫画拟声字 ---
class ComicWord extends Label3D:
	func pop(txt: String, at: Vector3, col: Color, s: float) -> void:
		text = txt
		font = FX.get_ui_font()
		font_size = 120
		outline_size = 40
		pixel_size = 0.0085 * s
		modulate = col
		outline_modulate = Color("#120a18")
		billboard = BaseMaterial3D.BILLBOARD_ENABLED
		shaded = false
		no_depth_test = true
		render_priority = 14
		outline_render_priority = 13
		global_position = at
		scale = Vector3.ONE * 0.2
		var tw: Tween = create_tween()
		tw.tween_property(self, "scale", Vector3.ONE * 1.15, 0.09)
		tw.tween_property(self, "scale", Vector3.ONE, 0.06)
		tw.tween_interval(0.28)
		tw.tween_property(self, "modulate:a", 0.0, 0.12)
		tw.parallel().tween_property(self, "outline_modulate:a", 0.0, 0.12)
		tw.tween_callback(queue_free)
