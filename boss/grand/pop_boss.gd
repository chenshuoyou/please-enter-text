class_name PopBoss
extends GrandBoss
## 波普女王：说出来的字就是炮弹，一张脸印四遍。
## 招式：拟声字炮弹 / 尖叫 / 印刷分身 / 网点轰炸 / 九宫格（同一张脸印九遍，站到印错的那张上）；大招：四色套印。

const INKS := [Color("#00b7eb"), Color("#ff2f8e"), Color("#ffe100"), Color("#201626")]
const PLATES := [[Color("#19b4ea"), Color("#0a5fae")], [Color("#ff4f93"), Color("#c4124f")], [Color("#ffd21a"), Color("#f0641e")], [Color("#9a6bff"), Color("#4a1fb0")]] # 四色套印：底色、网点色
const WORDS := ["POW!", "BAM!", "ZAP!", "WOW!", "BOOM!"]


func _init() -> void:
	kind = "波普女王"
	src_prefix = "pop"
	art_dir = "res://boss/art_boss/pop"
	sprite_height = 5.0
	hit_radius = 1.5
	move_speed = 4.2
	keep_dist = 5.0
	pose_scale = {"throw": 1.0, "scream": 1.0, "rage": 1.01}
	zone_tint = Color("#ff1f6e")
	ult_name = "四色套印"
	ult_sub = "站到没上色的那一格"


func _on_intro() -> void:
	_timer = 1.8
	_after(0.6, func() -> void: _say("人人都能红十五分钟\n你？十五秒", 2.4))


func _on_phase2() -> void:
	_set_pose("rage")
	_say("谁准你走出画框的！", 2.0, Color("#ffe100"))


func _choose(dist: float) -> String:
	if dist < 5.0:
		return _pick({"scream": 1.4, "clones": 0.8, "words": 0.6, "dots": 0.7, "prints": 0.9})
	return _pick({"words": 1.4, "clones": 1.0, "dots": 1.0, "scream": 0.4, "prints": 1.1})


## 这条街地面是奶白的，普通的细线预警看不清：她的招都用实色网点画（九宫格自己有画，不用）
func _zone(shape: int, pos: Vector3, dir: Vector3, p: Dictionary, sec: float, dmg: int, key: String, on_done: Callable = Callable(), slow: float = 0.0) -> void:
	if key != "print":
		var k: int = maxi(INKS.find(p.get("tint", INKS[1])), 0) if p.get("tint", INKS[1]) != Color("#8a5cff") else 3
		p["tint"] = PLATES[k][0]
		p["dots"] = PLATES[k][1]
		p["ink"] = 0.5
	super(shape, pos, dir, p, sec, dmg, key, on_done, slow)


func _attack(id: String) -> void:
	match id:
		"words":
			_words()
		"scream":
			_scream()
		"clones":
			_clones()
		"dots":
			_dots()
		"prints":
			_prints(3 if phase == 2 else 2)
		_:
			_finish(0.5)


# --- 说话就是开炮 ---
func _words() -> void:
	_set_pose("throw")
	var rounds: int = 4 if phase == 2 else 3
	for i: int in range(rounds):
		_after(0.35 + 0.6 * i, func() -> void:
			_face(_pp())
			_squash = 0.8
			SFX.play("fish_slap", 1.0, 0.8 + 0.1 * i)
			var n: int = (3 if i % 2 == 0 else 2) + (1 if phase == 2 else 0)
			var dir: Vector3 = _dir_to(_pp())
			for k: int in range(n):
				var d: Vector3 = dir.rotated(Vector3.UP, (float(k) - float(n - 1) * 0.5) * 0.42)
				var w: Node3D = _word(WORDS[(i + k) % WORDS.size()], INKS[(i + k) % 3])
				w.scale = Vector3.ONE * 0.4
				w.ready.connect(func() -> void: w.create_tween().tween_property(w, "scale", Vector3.ONE * 1.15, 0.3).set_trans(Tween.TRANS_BACK))
				_proj(w, global_position + d * 1.8 + Vector3.UP * 1.3, {"vel": d * 10.5, "radius": 1.0, "dmg": 13, "key": "word", "life": 2.6}))
	_after(0.35 + 0.6 * rounds + 0.3, func() -> void:
		_set_pose("idle")
		_finish(1.0))


# --- 尖叫：扇形，一层比一层远 ---
func _scream() -> void:
	_set_pose("scream")
	_face(_pp())
	SFX.play("enemy_windup", 2.0, 1.5)
	var dir: Vector3 = _dir_to(_pp())
	var at: Vector3 = global_position
	_say("啊——————", 1.6, Color("#ffe100"))
	for i: int in range(3):
		_after(0.28 * i, func() -> void:
			_zone(Shape.CONE, at, dir, {"radius": 5.0 + 3.0 * i, "half_angle": 0.95 - 0.16 * i}, 0.75, 13, "scream", func(_l: bool) -> void:
				ArcanaFX.sword_fan(get_parent() as Node3D, at + Vector3.UP * 0.6, dir, 5.0 + 3.0 * i, 0.95 - 0.16 * i, INKS[i])
				FX.add_trauma(0.3)))
	_after(1.9, func() -> void:
		_set_pose("idle")
		_finish(1.1))


# --- 九宫格：同一张脸往地上印九遍，只有一张是灰的；下一版盖下来之前站到灰的那张上 ---
func _prints(left: int, last: int = -1) -> void:
	_set_pose("throw")
	if last < 0:
		_say("同一张脸，印九遍\n总有一张印坏的", 2.0, Color("#ffe100"))
	var w: float = HW * 2.0 / 3.0
	var h: float = HD * 2.0 / 3.0
	var cx: int = clampi(int((_pp().x + HW) / w), 0, 2)
	var cz: int = clampi(int((_pp().z + HD) / h), 0, 2)
	var near: Array[int] = [] # 灰的那张总在隔壁，跑得到
	for i: int in range(9):
		var gap: int = absi(i % 3 - cx) + absi(i / 3 - cz)
		if gap == 1 and i != last:
			near.append(i)
	var safe: int = near.pick_random()
	var sec: float = 1.35 if phase == 1 else 1.18
	SFX.play("card_slot_full", 0.0, 0.9)
	for i: int in range(9):
		var at := Vector3(-HW + w * (i % 3 + 0.5), 0, -HD + h * (i / 3 + 0.5))
		var col: Color = [INKS[0], INKS[1], INKS[2], Color("#8a5cff")][(i + left) % 4]
		_after(0.03 * i, func() -> void:
			_face_print(at, w - 0.5, h - 0.5, Color("#d9d5ca") if i == safe else col, i == safe, sec + 0.35))
		if i != safe:
			_zone(Shape.RECT, at - Vector3(0, 0, h * 0.5), Vector3.BACK, {"width": w - 0.3, "length": h - 0.3, "tint": col}, sec, 17, "print")
	_after(sec, func() -> void:
		FX.add_trauma(0.5)
		_squash = 0.8
		SFX.play("sledge_slam", 1.0, 1.2)
		SFX.play("card_flip", 2.0, 0.7))
	_after(sec + 0.3, func() -> void:
		if left > 1:
			_prints(left - 1, safe)
			return
		_box_in(3)
		_after(1.0, func() -> void:
			_set_pose("idle")
			_finish(1.3)))


func _face_print(at: Vector3, w: float, h: float, col: Color, dull: bool, sec: float) -> void:
	var root := Node3D.new()
	get_parent().add_child(root)
	_extras.append(root)
	root.global_position = _ground(at) + Vector3.UP * 0.04
	var pm := PlaneMesh.new()
	pm.size = Vector2(w, h)
	var bg: MeshInstance3D = _mesh(pm, Color(col, 0.62 if not dull else 0.9), true)
	(bg.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	(bg.material_override as StandardMaterial3D).render_priority = 0
	root.add_child(bg)
	var sp := Sprite3D.new()
	sp.texture = _get_tex("scream" if dull else "idle")
	sp.axis = Vector3.AXIS_Y
	sp.shaded = false
	sp.pixel_size = h * 0.92 / sp.texture.get_height()
	sp.rotation.y = 0.0
	sp.modulate = Color(0.55, 0.53, 0.50, 0.9) if dull else Color(1, 1, 1, 0.9)
	sp.flip_h = dull
	sp.render_priority = 1
	sp.position.y = 0.02
	root.add_child(sp)
	root.scale = Vector3(1.0, 1.0, 0.02)
	var tw: Tween = root.create_tween()
	tw.tween_property(root, "scale:z", 1.0, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(sec - 0.3)
	tw.tween_property(root, "scale:z", 0.02, 0.12)
	tw.tween_callback(root.queue_free)


# --- 印刷分身：四个颜色从四角轮流冲过来，只有一个是真的（真的不褪色） ---
func _clones() -> void:
	_say("猜猜哪个是正版？", 1.6, Color("#ffe100"))
	SFX.play("card_slot_full", 1.0)
	var c: Vector3 = _inside(_pp(), 6.5)
	var spots: Array[Vector3] = []
	for i: int in range(4):
		var a: float = PI * 0.25 + PI * 0.5 * i
		spots.append(_inside(c + Vector3(cos(a) * 8.0, 0.0, sin(a) * 6.5)))
	var real: int = randi() % 4
	_move_to(spots[real], 0.35, 2.5, func() -> void: _set_pose("throw"), Color(1, 0.4, 0.7, 0.5))
	for i: int in range(4):
		var twin: Sprite3D = null
		if i != real:
			twin = _art_sprite("throw", sprite_height)
			twin.modulate = Color(INKS[i] if i < 3 else Color("#8a5cff"), 0.92)
			get_parent().add_child(twin)
			DollSkin.wrap(twin, {"throw.png": art_dir + "/doll.glb"}, "throw", 0.55)
			twin.global_position = spots[i]
			twin.flip_h = spots[i].x > _pp().x
			twin.scale = Vector3.ONE * 0.1
			twin.create_tween().tween_property(twin, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_extras.append(twin)
			FX.spawn_sparks(spots[i] + Vector3.UP * 2.0, Vector3.UP, 18, INKS[i])
		_after(0.7 + 0.42 * i, func() -> void:
			var from: Vector3 = spots[i]
			var dir: Vector3 = Vector3(_pp().x - from.x, 0, _pp().z - from.z).normalized()
			_zone(Shape.RECT, from, dir, {"width": 2.6, "length": 15.0, "tint": INKS[i] if i < 3 else Color("#8a5cff")}, 0.75, 17, "clone", func(_l: bool) -> void:
				_streak(from, dir, 15.0, 2.6, INKS[i] if i < 3 else Color("#8a5cff"), 0.3, 1.2)
				FX.add_trauma(0.22)
				SFX.play("katana_slash", 1.0)
				if i == real:
					_move_to(from + dir * 11.0, 0.18, 0.0, Callable(), Color(1, 0.4, 0.7, 0.5))
				elif is_instance_valid(twin):
					var tw: Tween = twin.create_tween()
					tw.tween_property(twin, "global_position", from + dir * 14.0, 0.2)
					tw.tween_property(twin, "modulate:a", 0.0, 0.18)
					tw.tween_callback(twin.queue_free)))
	_after(0.7 + 0.42 * 3 + 1.3, func() -> void:
		_set_pose("idle")
		_finish(1.3))


# --- 网点：一格一格的圆点，先亮一半再亮另一半 ---
func _dots() -> void:
	_set_pose("scream")
	_say("放大看，你也只是个点", 1.6)
	var c: Vector3 = _pp()
	var step: float = 3.5
	for pass_i: int in range(3 if phase == 2 else 2):
		_after(0.85 * pass_i, func() -> void:
			for x: int in range(-3, 4):
				for z: int in range(-2, 3):
					if absi(x + z) % 2 != pass_i % 2:
						continue
					var at := Vector3(c.x + x * step, 0.0, c.z + z * step)
					if absf(at.x) > HW or absf(at.z) > HD:
						continue
					_zone(Shape.CIRCLE, at, Vector3.FORWARD, {"radius": 1.95, "tint": INKS[pass_i % 3]}, 0.85, 14, "dot", func(_l: bool) -> void:
						FX.spawn_sparks(_ground(at) + Vector3.UP * 0.3, Vector3.UP, 6, INKS[pass_i % 3])))
		_after(0.85 * (pass_i + 1), func() -> void:
			FX.add_trauma(0.3)
			SFX.play("sledge_slam", 0.0, 1.3))
	_after(0.85 * (3 if phase == 2 else 2) + 0.5, func() -> void:
		_set_pose("idle")
		_finish(1.0))


# --- 大招：把擂台当成四格版画，一版一个颜色，每版只剩一格能站 ---
func _ultimate() -> void:
	_set_pose("scream")
	_move_to(C, 0.4, 4.0, func() -> void: _impact(global_position, 4.0, 0.5))
	var last: int = -1
	var rounds: int = 5 if phase == 2 else 4
	for r: int in range(rounds):
		var safe: int = randi() % 4
		if safe == last:
			safe = (safe + 1 + randi() % 3) % 4
		last = safe
		_after(0.7 + 1.45 * r, func() -> void:
			var col: Color = PLATES[r % 4][0]
			_say(["蓝版！", "红版！", "黄版！", "紫版！"][r % 4], 1.0, col.lightened(0.3))
			SFX.play("enemy_windup", 1.0, 1.0 + 0.1 * r)
			for q: int in range(4):
				if q == safe:
					continue
				var x: float = -HW * 0.5 if q % 2 == 0 else HW * 0.5
				var from := Vector3(x, 0.0, 0.0 if q < 2 else HD)
				_zone(Shape.RECT, from, Vector3(0, 0, -1), {"width": HW, "length": HD, "tint": col, "dots": PLATES[r % 4][1]}, 1.25, 18, "print", func(_l: bool) -> void:
					for k: int in range(5):
						FX.spawn_sparks(from + Vector3(randf_range(-7, 7), 0.4, -randf_range(1, 12)), Vector3.UP, 10, col)
					FX.add_trauma(0.2)
					SFX.play("sledge_slam", 0.0)))
	_after(0.7 + 1.45 * rounds + 0.4, func() -> void:
		_set_pose("idle")
		_say("印……印多了，头晕", 1.6)
		_finish(2.4))
