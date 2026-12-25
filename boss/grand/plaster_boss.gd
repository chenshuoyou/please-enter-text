class_name PlasterBoss
extends GrandBoss
## 石膏大卫：画室里人人画过的石膏像，抱着一支两米长的铅笔。
## 招式：铅笔突刺 / 橡皮头砸地 / 排线 / 石膏几何体 / 三连跳砸 / 一点透视；大招：全因素素描。
## 走位靠跳：几吨重的石膏像，跳一下地都震。

const GRAPHITE := Color(0.16, 0.16, 0.19, 0.55)


func _init() -> void:
	kind = "石膏大卫"
	src_prefix = "plaster"
	art_dir = "res://boss/art_boss/plaster"
	sprite_height = 5.2
	hit_radius = 1.7
	move_speed = 3.6
	keep_dist = 3.2
	rage_walk = true
	pose_scale = {"thrust": 1.0, "smash": 1.04, "rage": 1.03, "run": 1.0}
	zone_tint = Color("#ff8a1f")
	ult_name = "全因素素描"
	ult_sub = "从左上角开始排线"


func _on_intro() -> void:
	_timer = 1.8
	_after(0.6, func() -> void: _say("别动。画你呢。", 2.2))


func _on_phase2() -> void:
	_set_pose("rage")
	_say("谁把我画歪了！！", 2.0, Color("#ffb08a"))
	SFX.play("wall_concrete_break", 4.0)
	if SeaFx.enabled():
		ChunkBurst.burst(get_parent() as Node3D, _ground(global_position) + Vector3.UP * 2.6, 22, PencilFx.PLASTER, 0.55, 7.0, 7.0, 0.8, 1.2, 0.5)
		return
	for i: int in range(10):
		_shard(global_position + Vector3.UP * randf_range(1.5, 4.0))


func _shard(from: Vector3) -> void:
	var b := BoxMesh.new()
	b.size = Vector3(randf_range(0.2, 0.5), randf_range(0.2, 0.4), randf_range(0.2, 0.4))
	_lob(_mesh(b, Color("#efeae0")), from, _inside(global_position + Vector3(randf_range(-5, 5), 0, randf_range(-4, 4))), randf_range(0.5, 0.9), Callable())


func _choose(dist: float) -> String:
	if dist < 5.0:
		return _pick({"smash": 1.2, "persp": 0.9, "hops": 0.9, "lance": 0.8, "hatch": 0.6, "solids": 0.5})
	return _pick({"hops": 1.3, "lance": 1.2, "hatch": 1.0, "solids": 1.0, "persp": 0.7, "smash": 0.2})


func _attack(id: String) -> void:
	match id:
		"lance":
			_lance(3 if phase == 2 else 2)
		"smash":
			_smash_floor()
		"hatch":
			_hatch(false, 1.05, true)
			_after(2.7, func() -> void: _finish(0.9))
		"hops":
			_hops(0, 4 if phase == 2 else 3)
		"persp":
			_perspective()
		"solids":
			_solids()
		_:
			_finish(0.5)


# --- 铅笔突刺：连着戳，戳过的地方留一道石墨印 ---
func _lance(left: int) -> void:
	_set_pose("thrust")
	_face(_pp())
	SFX.play("enemy_windup", 1.0, 0.9)
	var dir: Vector3 = _dir_to(_pp())
	var from: Vector3 = global_position
	_zone(Shape.RECT, from, dir, {"width": 2.4, "length": 13.0}, 0.8 if left > 1 else 0.95, 20, "lance", func(_l: bool) -> void:
		if SeaFx.enabled():
			PencilFx.lines(get_parent() as Node3D, from, dir, 13.0, 1.7, 5, 0.14, 1.5, 1.25)
			PencilFx.thrust(get_parent() as Node3D, from, dir, 13.0, 1.5)
		else:
			_stroke(from, dir, 13.0, 1.3, GRAPHITE, 3.0)
			_streak(from + dir * 2.0, dir, 13.0, 2.2, Color("#ffe08a"), 0.25, 1.3)
		FX.add_trauma(0.35)
		SFX.play("katana_slash", 2.0, 0.7)
		_move_to(from + dir * 9.0, 0.16, 0.0, func() -> void:
			_impact(global_position, 2.4, 0.3)
			if SeaFx.enabled():
				ChunkBurst.burst(get_parent() as Node3D, _ground(global_position + dir * 2.0), 9, PencilFx.PLASTER, 0.36, 6.0, 7.0, 0.5, 0.8, 0.5, dir * 3.0)
			if left > 1:
				_after(0.18, func() -> void: _lance(left - 1))
			else:
				_set_pose("idle")
				_finish(1.4), Color(1.0, 0.95, 0.85, 0.5)))


# --- 橡皮头砸地：一个大圈，再往外推两圈波 ---
func _smash_floor() -> void:
	_set_pose("smash")
	SFX.play("enemy_windup", 1.0, 0.7)
	var at: Vector3 = _ground(global_position + _dir_to(_pp()) * 2.0)
	_zone(Shape.CIRCLE, at, Vector3.FORWARD, {"radius": 4.0}, 0.95, 22, "smash", func(_l: bool) -> void:
		_impact(at, 4.4, 0.6)
		if SeaFx.enabled():
			ChunkBurst.burst(get_parent() as Node3D, at, 24, PencilFx.PLASTER, 0.55, 9.0, 11.0, 1.2, 1.15, 0.5)
			ChunkBurst.slabs(get_parent() as Node3D, at, 3.6, PencilFx.PLASTER, 1.0, 0.46, 0.5)
		for i: int in range(3 if phase == 2 else 2):
			_after(0.32 * i, func() -> void:
				var r: float = 6.4 + 2.6 * i
				_zone(Shape.RING, at, Vector3.FORWARD, {"radius": r, "inner": r - 1.7}, 0.62, 12, "wave", func(_l2: bool) -> void:
					if SeaFx.enabled():
						ChunkBurst.slabs(get_parent() as Node3D, at, r - 0.85, PencilFx.PLASTER, 0.95, 0.46, 0.5)
					else:
						FX.spawn_landing_ring(at, r)
					FX.add_trauma(0.15)))
		_after(1.5, func() -> void:
			_set_pose("idle")
			_finish(1.1)))


# --- 排线：整个擂台画满平行线，先单数条再双数条 ---
## sweep：自己也跟着跑，先跳到一边，线排下来的同时一路划到另一边
func _hatch(vertical: bool, sec: float, sweep: bool = false) -> void:
	_set_pose("smash")
	var span: float = HW if vertical else HD
	var len: float = (HD if vertical else HW) * 2.0
	var w: float = 2.9
	var n: int = ceili(span * 2.0 / w)
	for pass_i: int in range(2):
		_after(sec * pass_i, func() -> void:
			SFX.play("katana_slash", 0.0, 0.6)
			if sweep:
				var s: float = -1.0 if (global_position.x < 0.0) else 1.0
				var z: float = clampf(_pp().z - 1.5, -HD + 2.0, HD - 5.0)
				_set_pose("smash")
				_move_to(Vector3(13.5 * s, 0, z), sec * 0.5, 3.2, func() -> void: _face(_pp()))
				_after(sec, func() -> void:
					_set_pose("thrust")
					if _rig != null:
						_rig.t = 0.80
					_move_to(Vector3(-13.5 * s, 0, z), 0.26, 0.0, Callable(), Color(1.0, 0.95, 0.85, 0.5)))
			for i: int in range(n):
				if i % 2 != pass_i:
					continue
				var o: float = -span + w * (float(i) + 0.5)
				var from: Vector3 = Vector3(o, 0.0, HD) if vertical else Vector3(-HW, 0.0, o)
				var dir: Vector3 = Vector3(0, 0, -1) if vertical else Vector3(1, 0, 0)
				_zone(Shape.RECT, from, dir, {"width": w, "length": len}, sec, 14, "hatch", func(_l: bool) -> void:
					if SeaFx.enabled():
						PencilFx.swipe(get_parent() as Node3D, from, dir, len, w * 0.94, 8, 0.16, 0.55)
						FX.add_trauma(0.06)
						return
					for k: int in range(3):
						_stroke(from + Vector3(0.7 * (k - 1) if vertical else 0.0, 0.0, 0.0 if vertical else 0.7 * (k - 1)), dir, len, 0.22, GRAPHITE, 1.6)
					FX.add_trauma(0.06)))


# --- 石膏几何体：方的砸坑，圆的砸完还会滚过来 ---
func _solids() -> void:
	_set_pose("smash")
	_say("先从几何体画起", 1.4)
	var n: int = 9 if phase == 2 else 6
	_after(0.95, func() -> void: # 指挥完第一块就跟着压过来
		_set_pose(_move_pose())
		_strafe(move_speed, 0.28 * n + 0.2))
	for i: int in range(n):
		_after(0.28 * i, func() -> void:
			var at: Vector3 = _aim(i)
			var round_one: bool = i % 3 == 1
			var node: MeshInstance3D
			if round_one:
				node = _solid_ball()
			elif i % 3 == 0:
				var bx := BoxMesh.new()
				bx.size = Vector3.ONE * 1.8
				node = _solid(bx, Color("#f0ece2"))
			else:
				var c := CylinderMesh.new()
				c.top_radius = 0.02
				c.bottom_radius = 1.2
				c.height = 2.2
				node = _solid(c, Color("#e6e1d5"))
			_drop(node, at, 0.95)
			_zone(Shape.CIRCLE, at, Vector3.FORWARD, {"radius": 1.9}, 0.95, 15, "solid", func(_l: bool) -> void:
				_impact(at, 2.0, 0.22)
				if SeaFx.enabled() and not round_one:
					ChunkBurst.burst(get_parent() as Node3D, at, 13, PencilFx.PLASTER, 0.46, 6.0, 8.0, 0.7, 0.9, 0.6)
				if round_one:
					var dir: Vector3 = Vector3(_pp().x - at.x, 0, _pp().z - at.z).normalized()
					_proj(_solid_ball(), at + Vector3.UP * 0.9, {"vel": dir * 8.5, "radius": 1.0, "dmg": 12, "key": "ball", "life": 2.4, "spin": 7.0})))
	_after(0.28 * n + 1.2, func() -> void:
		_set_pose("idle")
		_finish(1.0))


# --- 换位置：整座石膏像跳过去，落地一声闷响 ---
func _travel(to: Vector3) -> void:
	_set_pose("idle")
	_move_to(to, 0.52, 4.6, func() -> void:
		_land(1.8)
		_arrive())


func _land(size: float) -> void:
	FX.spawn_dust(global_position + Vector3.UP * 0.2, Vector3.UP, 10, Palette.RUBBLE_DUST, Vector3(size, 0.15, size))
	FX.add_trauma(0.22)
	SFX.play("sledge_slam", -3.0, 0.7)
	_squash = 0.8
	if SeaFx.enabled():
		ChunkBurst.burst(get_parent() as Node3D, _ground(global_position), 9, PencilFx.PLASTER, 0.34, 6.0, 5.0, size * 0.6, 0.7, 0.5)


# --- 三连跳砸：大关系、小关系、细节，一下比一下大 ---
func _hops(i: int, n: int) -> void:
	_set_pose("smash")
	if _rig != null:
		_rig.t = 0.10
	_say(["先定大关系！", "再找小关系！", "细节！！", "重画！！！"][mini(i, 3)], 0.8)
	var r: float = 2.8 + 0.8 * i
	var sec: float = 0.86 if i == 0 else 0.78
	var at: Vector3 = _inside(_pp(), 2.0)
	SFX.play("enemy_windup", -2.0, 0.9 + 0.12 * i)
	if i == n - 1:
		_box_in(4 if phase == 2 else 3)
	_zone(Shape.CIRCLE, at, Vector3.FORWARD, {"radius": r}, sec, 14 + 3 * i, "hop", func(_l: bool) -> void:
		_impact(at, r + 0.4, 0.35 + 0.12 * i)
		if SeaFx.enabled():
			ChunkBurst.burst(get_parent() as Node3D, at, 12 + 4 * i, PencilFx.PLASTER, 0.42, 8.0, 9.0, 1.0, 0.9, 0.5)
			ChunkBurst.slabs(get_parent() as Node3D, at, r - 0.3, PencilFx.PLASTER, 0.9, 0.42, 0.5)
		if i + 1 < n:
			_after(0.14, func() -> void: _hops(i + 1, n))
			return
		_after(0.35, func() -> void:
			_set_pose("idle")
			_finish(1.6)))
	_after(sec - 0.50, func() -> void: _move_to(at, 0.50, 5.0, Callable()))


# --- 一点透视：他自己就是灭点，线全朝他收；一片一片隔着打，站到没线的那片里 ---
func _perspective() -> void:
	var to: Vector3 = _inside(_pp() + Vector3(0, 0, -5.5), 2.5)
	_say("所有的线，都往我这儿收。", 1.6)
	_set_pose("idle")
	_move_to(to, 0.45, 4.0, func() -> void:
		_land(2.2)
		_set_pose("rage")
		var at: Vector3 = _ground(global_position)
		var a0: float = randf() * TAU
		const WEDGE := 12
		for pass_i: int in range(3 if phase == 2 else 2):
			_after(1.05 * pass_i, func() -> void:
				SFX.play("katana_slash", 0.0, 0.7)
				for i: int in range(pass_i % 2, WEDGE, 2):
					var a: float = a0 + TAU * i / WEDGE
					var d := Vector3(sin(a), 0, cos(a))
					var far: float = maxf(_edge_len(at, d), maxf(_edge_len(at, d.rotated(Vector3.UP, 0.2)), _edge_len(at, d.rotated(Vector3.UP, -0.2))))
					_zone(Shape.CONE, at, d, {"radius": far + 0.4, "half_angle": PI / WEDGE * 0.94}, 1.0, 15, "persp", func(_l: bool) -> void:
						for k: int in range(3):
							var dk: Vector3 = d.rotated(Vector3.UP, (k - 1) * PI / WEDGE * 0.62)
							if SeaFx.enabled():
								PencilFx.lines(get_parent() as Node3D, at + dk * 1.6, dk, _edge_len(at, dk) - 1.6, 0.55, 2, 0.12, 0.30, 1.2)
							else:
								_stroke(at + dk * 1.6, dk, 13.0, 0.25, GRAPHITE, 0.8)
						if i < 2:
							FX.add_trauma(0.28)
							SFX.play("sledge_slam", -2.0, 1.1)))
		_after(1.05 * (3 if phase == 2 else 2) + 0.25, func() -> void:
			_set_pose("idle")
			_finish(1.4)))


## 线画到画框为止
func _edge_len(from: Vector3, dir: Vector3) -> float:
	var tx: float = (HW * signf(dir.x) - from.x) / dir.x if absf(dir.x) > 0.01 else 999.0
	var tz: float = (HD * signf(dir.z) - from.z) / dir.z if absf(dir.z) > 0.01 else 999.0
	return clampf(minf(tx, tz), 3.0, 17.0)


func _solid(mesh_: Mesh, col: Color) -> MeshInstance3D:
	return PencilFx.solid(mesh_, col) if SeaFx.enabled() else _mesh(mesh_, col)


func _solid_ball() -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = 0.95
	s.height = 1.9
	return _solid(s, Color("#f4f0e6"))


# --- 大招：横排、竖排交叉，边排边戳 ---
func _ultimate() -> void:
	_say("明暗交界线！", 1.4)
	_move_to(Vector3(0, 0, -7.0), 0.4, 3.0, func() -> void: _impact(global_position, 4.0, 0.5))
	var sec: float = 0.95
	_after(0.6, func() -> void: _hatch(false, sec))
	_after(0.6 + sec * 2.1, func() -> void: _hatch(true, sec))
	if phase == 2:
		_after(0.6 + sec * 4.2, func() -> void: _hatch(false, sec * 0.85))
	_after(0.6 + sec * (6.2 if phase == 2 else 4.3), func() -> void:
		_say("交卷！", 1.0)
		_lance(2))
