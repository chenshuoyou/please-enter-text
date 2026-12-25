class_name LilyBoss
extends GrandBoss
## 莲池夫人：从一池睡莲里站起来的水。裙摆就是池面，荷叶当伞也当刀。
## 招式：荷叶横扫 / 涟漪 / 水柱追人 / 颜料雨 / 花开（花苞一朵接一朵炸开，花瓣是长长的刀）；大招：涨水，只有荷叶上安全。

const WATER := Color("#6fb4cf")
const ROSE := Color("#f59ab8")


func _init() -> void:
	kind = "莲池夫人"
	src_prefix = "lily"
	art_dir = "res://boss/art_boss/lily"
	sprite_height = 5.4
	hit_radius = 1.9
	move_speed = 3.4
	keep_dist = 4.0
	rage_walk = true
	pose_scale = {"sweep": 1.0, "rise": 0.94, "rage": 1.07}
	zone_tint = Color("#c2185b")
	ult_name = "涨水"
	ult_sub = "快踩上荷叶"


func _on_intro() -> void:
	_timer = 1.8
	_after(0.6, func() -> void: _say("嘘……水面要静下来了", 2.2, WATER))


func _on_phase2() -> void:
	_set_pose("rage")
	_say("谁往池子里扔石头！！", 2.0, ROSE)


func _choose(dist: float) -> String:
	if dist < 5.5:
		return _pick({"sweep": 1.4, "ripple": 1.1, "geyser": 0.6, "paint": 0.5, "bloom": 0.9})
	return _pick({"geyser": 1.2, "paint": 1.1, "sweep": 0.8, "ripple": 0.7, "bloom": 1.1})


func _attack(id: String) -> void:
	match id:
		"sweep":
			_sweep()
		"ripple":
			_ripple()
		"geyser":
			_geyser()
		"paint":
			_paint()
		"bloom":
			_bloom(6 if phase == 2 else 4)
		_:
			_finish(0.5)


## 平躺在空中转的荷叶刀
func _leaf(r: float) -> Node3D:
	var root := Node3D.new()
	var sp := Sprite3D.new()
	sp.texture = preload("res://boss/art_boss/fx_leaf.png")
	sp.axis = Vector3.AXIS_Y
	sp.shaded = false
	sp.pixel_size = r * 2.2 / sp.texture.get_width()
	sp.render_priority = 4
	root.add_child(sp)
	return root


# --- 荷叶横扫：先扫一大片扇形，荷叶再脱手转着飞出去拐回来 ---
func _sweep() -> void:
	_set_pose("sweep")
	_face(_pp())
	SFX.play("enemy_windup", 1.0, 0.8)
	var dir: Vector3 = _dir_to(_pp())
	var home: Vector3 = global_position
	_zone(Shape.CONE, home, dir, {"radius": 7.0, "half_angle": 1.05}, 0.9, 20, "sweep", func(_l: bool) -> void:
		_impact(home + dir * 3.5, 3.0, 0.35)
		SFX.play("flail_whirl", 1.0, 0.9)
		var n: int = 3 if phase == 2 else 2
		for i: int in range(n):
			var d: Vector3 = dir.rotated(Vector3.UP, (i - (n - 1) * 0.5) * 0.7)
			_proj(_leaf(1.25), home + d * 2.5 + Vector3.UP * 0.7, {"vel": d * 15.0, "radius": 1.25, "dmg": 13, "key": "leaf", "life": 2.4, "spin": 14.0, "ghost": true, "steer": func(p: Dictionary, delta: float) -> void:
				var node: Node3D = p["node"]
				if float(p["t"]) > 0.7:
					var back := Vector3(home.x - node.global_position.x, 0, home.z - node.global_position.z)
					p["vel"] = (p["vel"] as Vector3).lerp(back.normalized() * 15.0, 1.0 - exp(-3.4 * delta))
				else:
					p["vel"] = (p["vel"] as Vector3) * (1.0 - 1.0 * delta)}))
	_after(3.1, func() -> void:
		_set_pose("idle")
		_finish(1.2))


# --- 涟漪：一圈一圈往外推，圈和圈之间能站人 ---
func _ripple() -> void:
	_set_pose("rise")
	_say("看，起波纹了", 1.2, WATER)
	var at: Vector3 = global_position
	var n: int = 5 if phase == 2 else 4
	for i: int in range(n):
		_after(0.42 * i, func() -> void:
			var r: float = 3.2 + 2.9 * i
			_zone(Shape.RING, at, Vector3.FORWARD, {"radius": r, "inner": maxf(r - 1.9, 0.0)}, 0.8, 15, "ripple", func(_l: bool) -> void:
				FX.spawn_landing_ring(at, r)
				FX.spawn_dust(at + Vector3.UP * 0.4, Vector3.UP, 10, WATER, Vector3(r * 0.6, 0.3, r * 0.6))
				FX.add_trauma(0.16)))
	_after(0.42 * n + 1.0, func() -> void:
		_set_pose("idle")
		_finish(1.4))


# --- 水柱：一根接一根追着人冒出来 ---
func _geyser() -> void:
	_set_pose("rise")
	var n: int = 9 if phase == 2 else 6
	for i: int in range(n):
		_after(0.28 * i, func() -> void:
			var at: Vector3 = _aim(i)
			_zone(Shape.CIRCLE, at, Vector3.FORWARD, {"radius": 1.8}, 0.75, 14, "geyser", func(_l: bool) -> void:
				_column(at)))
	_after(0.28 * n + 0.9, func() -> void:
		_set_pose("idle")
		_finish(1.1))


func _column(at: Vector3) -> void:
	var sp: Sprite3D = _card(preload("res://boss/art_boss/fx_column.png"), 5.4)
	get_parent().add_child(sp)
	sp.global_position = at + Vector3.UP * 0.1
	sp.scale = Vector3(0.7, 0.1, 1.0)
	var tw: Tween = sp.create_tween()
	tw.tween_property(sp, "scale", Vector3(1.0, 1.05, 1.0), 0.12).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.16)
	tw.tween_property(sp, "scale", Vector3(1.25, 0.05, 1.0), 0.24).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(sp, "modulate:a", 0.0, 0.24)
	tw.tween_callback(sp.queue_free)
	_impact(at, 1.8, 0.14)


## 站在地上、微微仰向镜头的画片
func _card(tex: Texture2D, height: float) -> Sprite3D:
	var sp := Sprite3D.new()
	sp.texture = tex
	sp.shaded = false
	sp.pixel_size = height / tex.get_height()
	sp.offset = Vector2(0.0, tex.get_height() * 0.5)
	sp.rotation.x = -0.6
	sp.render_priority = 4
	return sp


# --- 花开：先种下几朵花苞，再按种下的顺序一朵朵开；六片花瓣又长又直，站在两片中间就没事 ---
func _bloom(n: int) -> void:
	_set_pose("rise")
	_say("都别急，一朵一朵来", 1.8, ROSE)
	var buds: Array[Dictionary] = []
	for i: int in range(n):
		_after(0.2 * i, func() -> void:
			var at: Vector3 = _inside(_aim(i + 1), 2.0)
			var b: Node3D = _lotus()
			get_parent().add_child(b)
			_extras.append(b)
			b.global_position = _ground(at)
			b.rotation.y = randf() * PI
			b.scale = Vector3.ONE * 0.1
			b.create_tween().tween_property(b, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			SFX.play("item_popup", -5.0, 0.8 + 0.06 * i)
			buds.append({"n": b, "at": at}))
	var t0: float = 0.2 * n + 0.35
	var step: float = 0.62 if phase == 1 else 0.48
	for i: int in range(n):
		_after(t0 + step * i, func() -> void:
			if i >= buds.size() or not is_instance_valid(buds[i]["n"]):
				return
			var b: Node3D = buds[i]["n"]
			var at: Vector3 = buds[i]["at"]
			for k: int in range(6):
				var d: Vector3 = Vector3.BACK.rotated(Vector3.UP, b.rotation.y + TAU * k / 6.0)
				_zone(Shape.RECT, at, d, {"width": 1.5, "length": 9.5, "tint": ROSE.darkened(0.25)}, 0.85, 13, "petal")
			for p: Node3D in b.get_children():
				if p.has_meta(&"petal"):
					p.create_tween().tween_property(p, "rotation:x", 0.35, 0.8).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
			_after(0.85, func() -> void:
				if not is_instance_valid(b):
					return
				FX.add_trauma(0.25)
				SFX.play("arm_sweep", -1.0, 1.5)
				FX.spawn_dust(at + Vector3.UP * 0.4, Vector3.UP, 14, ROSE.lightened(0.3), Vector3(1.6, 0.3, 1.6))
				for p: Node3D in b.get_children():
					if p.has_meta(&"petal"):
						var out: Tween = p.create_tween().set_parallel(true)
						out.tween_property(p, "scale", Vector3(1.0, 5.2, 0.6), 0.1).set_ease(Tween.EASE_OUT)
						out.tween_property(p, "rotation:x", 1.45, 0.1)
						out.chain().tween_property(p, "scale", Vector3(0.1, 5.6, 0.1), 0.3).set_ease(Tween.EASE_IN)
				b.create_tween().tween_property(b, "scale", Vector3.ONE, 0.45).finished.connect(b.queue_free)))
	_after(t0 + step * n + 1.1, func() -> void:
		_set_pose("idle")
		_finish(1.3))


func _lotus() -> Node3D:
	var root := Node3D.new()
	ToyKit.part(ToyKit.tube(0.75, 0.9, 0.12, 18), ToyKit.mat(Color("#4d8a62"), 0.05), Vector3(0, 0.08, 0), root)
	ToyKit.part(ToyKit.ball(0.26, 1.0, 12), ToyKit.mat(Color("#f3c64a"), 0.05), Vector3(0, 0.45, 0), root)
	var m: ShaderMaterial = ToyKit.mat(ROSE, 0.05, {}, Color("#8a2f52"))
	for k: int in range(6):
		var arm := Node3D.new()
		arm.rotation = Vector3(-0.12, TAU * k / 6.0, 0)
		arm.rotation_order = EULER_ORDER_YXZ
		arm.position = Vector3(0, 0.2, 0)
		arm.set_meta(&"petal", true)
		root.add_child(arm)
		var p: MeshInstance3D = ToyKit.part(ToyKit.ball(0.5, 1.7, 12), m, Vector3(0, 0.8, 0.22), arm)
		p.scale = Vector3(0.75, 1.0, 0.34)
	return root


# --- 颜料雨：掉下来的颜料会留一会儿，踩着变慢 ---
func _paint() -> void:
	_set_pose("rise")
	var cols: Array = [Color("#e87fa0"), Color("#8f86d0"), Color("#5fa3b8"), Color("#e9b46a")]
	var n: int = 14 if phase == 2 else 10
	for i: int in range(n):
		_after(0.16 * i, func() -> void:
			var at: Vector3 = _aim(i / 2) if i % 2 == 0 else _rand_spot(1.5)
			var col: Color = cols[i % cols.size()]
			var blob: Sprite3D = _card(preload("res://boss/art_boss/fx_paint.png"), 1.6)
			blob.modulate = col.lightened(0.35)
			_drop(blob, at, 0.9)
			_zone(Shape.CIRCLE, at, Vector3.FORWARD, {"radius": 1.7}, 0.9, 11, "paint", func(_l: bool) -> void:
				_impact(at, 1.7, 0.08)
				_pool(at, 1.7, 5.0, Color(col, 0.8), 3, "paint_pool", 0.35)))
	_after(0.16 * n + 1.1, func() -> void:
		_set_pose("idle")
		_finish(1.2))


# --- 大招：整个擂台被水淹掉 ---
func _ultimate() -> void:
	_set_pose("rise")
	_move_to(Vector3(0, 0, -8.0), 0.4, 3.0, Callable())
	var rounds: int = 3 if phase == 2 else 2
	for r: int in range(rounds):
		_after(0.6 + 2.6 * r, func() -> void: _cover_round(0, 3 - mini(r, 2), 2.3 if r == 0 else 2.0, 26, "flood", "bomb_explode"))
	_after(0.6 + 2.6 * rounds + 0.3, func() -> void:
		_set_pose("idle")
		_say("水……退了", 1.6, WATER)
		_finish(2.4))
