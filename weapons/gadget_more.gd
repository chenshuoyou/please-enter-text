class_name GadgetMore
extends RefCounted

# 第二批新类型的武器：滚（垃圾球）、指挥（逗猫激光笔）、吞吐（吸尘器）、拉扯（马桶搋）。
# 打人、找目标、延时这些公共部分都用 GadgetWeapons 的，这里只写四种玩法本身。

const IDS: Array[String] = ["trash_ball", "laser_pen", "vacuum", "plunger"]
const BALL_FULL := 10.0 # 垃圾球攒多少算满
const BALL_FULL_BIG := 16.0
const VAC_FULL := 10.0 # 吸尘器吸几口算满
const HOOK_SEC := 2.6 # 马桶搋在 Boss 身上粘多久

static var _cone_shader: Shader = null
static var _beam_mats: Dictionary = {}

var g: GadgetWeapons
var ball: Dictionary = {}
var cats: Array[Dictionary] = []
var vac: Dictionary = {"dust": 0.0, "shots": 0, "puffs": 0}
var darts: Array[Dictionary] = [] # 飞着的、拽着的马桶搋
var hook: Dictionary = {} # 粘在 Boss 身上、可以顺着绳子冲过去的那根
var _dot: Node3D = null
var _dot_at: Vector3 = Vector3.ZERO
var _beam: MeshInstance3D = null
var _burn: float = 0.0
var _cat_nip: float = 0.0
var _cone: MeshInstance3D = null
var _suck: float = 0.0
var _shield_cd: float = 0.0
var _claws: Array[Vector4] = [] # 最近画过的爪痕：位置 + 时刻
var _blobs: Array[Dictionary] = [] # 吸尘器喷出去的灰球
var _holes: Array[Dictionary] = [] # 黑洞


func _init(p_g: GadgetWeapons) -> void:
	g = p_g


func clear() -> void:
	_drop_ball()
	for arr: Array in [cats, darts, _blobs, _holes]:
		for d: Dictionary in arr:
			g._drop(d.get("node"))
			g._drop(d.get("rope"))
		arr.clear()
	hook = {}
	vac = {"dust": 0.0, "shots": 0, "puffs": 0}
	for n: Variant in [_dot, _beam, _cone]:
		g._drop(n)
	_dot = null
	_beam = null
	_cone = null


func fire(wid: String, level: int, evolved: bool, dmg: int, rng: float, kb: float) -> void:
	match wid:
		"trash_ball":
			_sync_ball(evolved)
			if not ball.is_empty():
				ball["dmg"] = dmg
				ball["kb"] = kb
				if WeaponMods.has(wid, "kick") and float(ball["out"]) <= 0.0 and GadgetWeapons._flat((ball["node"] as Node3D).global_position, g.player.global_position) < 3.4:
					_kick_ball(rng)
		"laser_pen":
			_sync_cats(level, evolved)
			for c: Dictionary in cats:
				c["dmg"] = dmg
				c["armed"] = true
		"vacuum":
			_vac_tick(level, evolved, dmg, rng, kb)
		"plunger":
			_shoot_plungers(level, evolved, dmg, rng, kb)


func step(delta: float) -> void:
	_shield_cd = maxf(0.0, _shield_cd - delta)
	_step_ball(delta)
	_step_cats(delta)
	_step_vacuum(delta)
	_step_blobs(delta)
	_step_holes(delta)
	_step_darts(delta)


## 墙挡着就顺着墙滑；返回这一步实际能走的位移，撞上墙时 hit 里有撞点
func _slide(n: Node3D, move: Vector3, r: float, out_hit: Dictionary) -> Vector3:
	if move.length() < 0.001 or not n.is_inside_tree():
		return move
	var from: Vector3 = n.global_position + Vector3(0.0, 0.5, 0.0)
	var q := PhysicsRayQueryParameters3D.create(from, from + move + move.normalized() * r, 1)
	q.exclude = [g.player.get_rid()]
	var hit: Dictionary = n.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or absf((hit["normal"] as Vector3).y) > 0.6:
		return move
	out_hit["at"] = hit["position"]
	var nm: Vector3 = hit["normal"]
	return move.slide(Vector3(nm.x, 0.0, nm.z).normalized())


func _ground(n: Node3D) -> void:
	if g.player.is_on_floor():
		n.global_position.y = lerpf(n.global_position.y, g.player.global_position.y, 0.2)


func _spawn(name: String, at: Vector3) -> Node3D:
	var host: Node3D = g._world()
	if host == null:
		return null
	var n := Node3D.new()
	n.name = name
	host.add_child(n)
	n.global_position = at
	return n


func _shadow(n: Node3D, size: float, a: float = 0.38) -> MeshInstance3D:
	var m: MeshInstance3D = g._disc(size, Color(0.0, 0.0, 0.0, a))
	m.position.y = 0.035
	n.add_child(m)
	return m


# ============================================================ 垃圾球
func _drop_ball() -> void:
	if not ball.is_empty():
		g._drop(ball["node"])
	ball = {}


func ball_full() -> float:
	return BALL_FULL_BIG if WeaponMods.has("trash_ball", "bigger") else BALL_FULL


func ball_radius() -> float:
	return 0.42 + 0.075 * float(ball.get("mass", 0.0))


func _sync_ball(evo: bool) -> void:
	if not ball.is_empty() and (not is_instance_valid(ball["node"]) or bool(ball["evo"]) != evo):
		_drop_ball()
	if not ball.is_empty():
		return
	var at: Vector3 = g.player.global_position + g.player.get_aim_dir() * 1.4
	var n: Node3D = _spawn("TrashBall", at)
	if n == null:
		return
	var sh: MeshInstance3D = _shadow(n, 1.3, 0.42)
	var s: Sprite3D = g._sprite("res://ui/kit/weapons/trash_ball%s.png" % ("_evo" if evo else ""), 1.0)
	s.billboard = BaseMaterial3D.BILLBOARD_DISABLED # 要自己转着滚，不能让引擎摆正
	s.render_priority = 2
	n.add_child(s)
	ball = {"node": n, "spr": s, "sh": sh, "evo": evo, "mass": 0.0, "vel": Vector3.ZERO, "roll": 0.0, "dmg": 3, "kb": 1.0, "hit": {}, "objs": 0.0, "out": 0.0, "dir": Vector3.ZERO, "stuck": [], "dist": 0.0, "pop": 1.0}


func _on_broken(at: Vector3, is_big: bool) -> void:
	if not ball.is_empty() and is_instance_valid(ball["node"]) and GadgetWeapons._flat((ball["node"] as Node3D).global_position, at) < 4.0 + ball_radius():
		_feed(1.6 if is_big else 0.8)


func _feed(n: float) -> void:
	var before: float = float(ball["mass"])
	ball["mass"] = minf(ball_full(), before + n * (1.6 if bool(ball["evo"]) else 1.0))
	if n >= 0.5:
		ball["pop"] = 1.16
	if before < ball_full() and float(ball["mass"]) >= ball_full():
		g._count("ball_full")
		FX.spawn_popup((ball["node"] as Node3D).global_position + Vector3(0.0, ball_radius() * 2.0 + 0.5, 0.0), "滚满了！", false, Color(1.0, 0.82, 0.36))
		SFX.play("sledge_slam", -12.0, 1.5)


func _kick_ball(rng: float) -> void:
	var n: Node3D = ball["node"]
	var t: Node3D = g._nearest(g.player.global_position, rng)
	var dir: Vector3 = g.player.get_aim_dir()
	if t != null: # 离准星不远就往人身上飞
		var to: Vector3 = g._hitter.get_flat_dir(n.global_position, t.global_position, dir)
		if to.dot(dir) > 0.5:
			dir = to
	ball["out"] = 0.62
	ball["dir"] = dir
	(ball["hit"] as Dictionary).clear()
	g._count("kick")
	SFX.play("wood_break", -9.0, 0.8)
	FX.spawn_dust(n.global_position, -dir, 8, Palette.RUBBLE_DUST, Vector3(0.4, 0.2, 0.4))


func _step_ball(delta: float) -> void:
	if ball.is_empty():
		return
	var w: Dictionary = g._entry("trash_ball")
	if w.is_empty() or not is_instance_valid(ball["node"]):
		_drop_ball()
		return
	var lv: int = int(w["level"])
	var evo: bool = bool(ball["evo"])
	var n: Node3D = ball["node"]
	var pl: Vector3 = g.player.global_position
	var r: float = ball_radius()
	if GadgetWeapons._flat(n.global_position, pl) > 14.0:
		n.global_position = pl + g.player.get_aim_dir() * (r + 1.0)
	# 平时顶在身前推着走；踢出去的那一下自己飞
	var want: Vector3
	if float(ball["out"]) > 0.0:
		ball["out"] = float(ball["out"]) - delta
		want = (ball["dir"] as Vector3) * 19.0
		ball["vel"] = want
	else:
		var goal: Vector3 = pl + g.player.get_aim_dir() * (r + 0.95)
		var to := Vector3(goal.x - n.global_position.x, 0.0, goal.z - n.global_position.z)
		want = to.limit_length(1.0) * (13.0 if lv < 3 else 15.5) if to.length() > 0.08 else Vector3.ZERO
		ball["vel"] = (ball["vel"] as Vector3).lerp(want, minf(1.0, delta * 8.0))
	var v: Vector3 = ball["vel"]
	var hit: Dictionary = {}
	var mv: Vector3 = _slide(n, v * delta, r, hit)
	n.global_position += Vector3(mv.x, 0.0, mv.z)
	_ground(n)
	# 边滚边粘灰：空地上也会慢慢变大，单挑 Boss 时才攒得起来
	ball["dist"] = float(ball["dist"]) + mv.length()
	if float(ball["dist"]) > 1.0:
		ball["dist"] = 0.0
		_feed(0.32)
	var cam: Camera3D = n.get_viewport().get_camera_3d()
	var spr: Sprite3D = ball["spr"]
	ball["roll"] = float(ball["roll"]) - v.length() * delta / maxf(r, 0.2) * (1.0 if v.x >= 0.0 else -1.0)
	ball["pop"] = lerpf(float(ball["pop"]), 1.0, minf(1.0, delta * 9.0))
	var sz: float = r * 2.15 * float(ball["pop"])
	if cam != null:
		spr.global_basis = (cam.global_basis.orthonormalized() * Basis(Vector3.BACK, 0.0 if evo else float(ball["roll"]))).scaled(Vector3.ONE * sz)
	spr.position.y = r
	(ball["sh"] as Node3D).scale = Vector3(r * 2.3, 1.0, r * 2.0)
	_ball_hits(delta, lv, v, r, hit)


func _ball_hits(delta: float, lv: int, v: Vector3, r: float, wall: Dictionary) -> void:
	var n: Node3D = ball["node"]
	var at: Vector3 = n.global_position
	var mass: float = float(ball["mass"])
	var seen: Dictionary = ball["hit"]
	var flying: bool = float(ball["out"]) > 0.0
	var power: float = float(ball["dmg"]) * (1.0 + 0.13 * mass) * (1.5 if flying else 1.0)
	var dir: Vector3 = v.normalized() if v.length() > 0.5 else g.player.get_aim_dir()
	if bool(ball["evo"]): # 垃圾星：自带引力
		g._hitter.pull_police(at, 4.6, 3.0 * delta, r + 0.3)
	for cop: Police in g._hitter.police_in_radius(at, r + 0.45):
		if g._clock - float(seen.get(cop.get_instance_id(), -9.0)) < 0.5:
			continue
		seen[cop.get_instance_id()] = g._clock
		g._count("roll")
		var heavy: bool = mass >= 5.0
		if WeaponMods.has("trash_ball", "sticky") and mass >= 3.0 and (ball["stuck"] as Array).size() < 4 and not cop.is_dead():
			(ball["stuck"] as Array).append({"cop": cop, "t": 1.8, "tick": 0.3, "a": randf() * TAU})
			g._count("sticky")
		g._hurt_cop(cop, "trash_ball", roundi(power), dir, (1.2 + 0.2 * mass) * float(ball["kb"]), 0.9 if heavy and lv >= 3 else (0.5 if heavy else 0.2), "碾过去" if heavy else "", Color(1.0, 0.82, 0.36))
		SFX.play("wood_hit", -9.0, randf_range(0.7, 0.85))
		if mass >= ball_full() and WeaponMods.has("trash_ball", "burst"):
			_burst_ball(at, r)
			return
	for b: Node3D in g._bosses_in(at, r + 0.15):
		if g._clock - float(seen.get(b.get_instance_id(), -9.0)) < 0.7:
			continue
		seen[b.get_instance_id()] = g._clock
		if mass < 4.0:
			g._hurt_boss(b, "trash_ball", roundi(power), dir)
			continue
		# 攒大了一次撞上去：越大越疼，撞完瘪掉一大半
		g._count("crash")
		var big: int = roundi(float(ball["dmg"]) * (1.0 + 1.1 * mass))
		g._hurt_boss(b, "trash_ball", big, dir)
		FX.spawn_p5_slam(at, 1.6 + r, true)
		FX.add_trauma(0.34)
		SFX.play("sledge_slam", -2.0, 0.9)
		FX.spawn_popup(b.global_position + Vector3(0.0, 2.8, 0.0), "撞！ %d" % big, true, Color(1.0, 0.82, 0.36))
		ball["vel"] = -dir * 7.0
		if WeaponMods.has("trash_ball", "sticky"):
			for i: int in range(4):
				g._after(0.3 * float(i + 1), func() -> void:
					if is_instance_valid(b):
						g._hurt_boss(b, "trash_ball", maxi(1, big / 8), dir))
			g._count("sticky")
		if WeaponMods.has("trash_ball", "burst"):
			_burst_ball(at, r)
		else:
			ball["mass"] = mass * 0.3
		return
	# 粘在球上的人跟着滚，松开时甩出去
	var stuck: Array = ball["stuck"]
	for i: int in range(stuck.size() - 1, -1, -1):
		var st: Dictionary = stuck[i]
		st["t"] = float(st["t"]) - delta
		if not is_instance_valid(st["cop"]) or (st["cop"] as Police).is_dead():
			stuck.remove_at(i)
			continue
		var c: Police = st["cop"]
		if float(st["t"]) <= 0.0:
			stuck.remove_at(i)
			g._hurt_cop(c, "trash_ball", roundi(power), dir, 3.4, 0.8, "甩飞", Color(1.0, 0.82, 0.36))
			continue
		var a: float = float(st["a"]) + g._clock * 5.0
		var to: Vector3 = at + Vector3(cos(a), 0.0, sin(a)) * (r + 0.1) - c.global_position
		c.move_and_collide(Vector3(to.x, 0.0, to.z).limit_length(20.0 * delta))
		st["tick"] = float(st["tick"]) - delta
		if float(st["tick"]) <= 0.0:
			st["tick"] = 0.45
			g._hurt_cop(c, "trash_ball", maxi(1, roundi(power * 0.35)), dir, 0.0, 0.3)
	# 家具一路压碎；够大就把墙也撞穿
	ball["objs"] = float(ball["objs"]) - delta
	if float(ball["objs"]) <= 0.0 and v.length() > 2.0:
		ball["objs"] = 0.22
		var through: bool = mass >= 5.0 or flying
		g._hitter.hit_breakables_and_walls_in_radius(at + dir * 0.3, r + 0.2, roundi(power * 1.4), roundi(power) if through else 0, 1.3)
		if through and not wall.is_empty():
			g._count("ball_wall")
			FX.add_trauma(0.12)
	if lv >= 5: # 滚大了能挡子弹，挡下来的也粘上去
		for pv: Variant in g.get_tree().get_nodes_in_group(&"projectiles"):
			if _edible(pv) and GadgetWeapons._flat((pv as Node3D).global_position, at) < r + 0.35:
				FX.spawn_sparks((pv as Node3D).global_position, -dir, 6, Palette.SPARK)
				(pv as Node).queue_free()
				_feed(0.8)
				g._count("ball_block")


func _burst_ball(at: Vector3, r: float) -> void:
	g._count("burst")
	g._boom(at, 2.2 + r, "trash_ball", roundi(float(ball["dmg"]) * (1.2 + 0.2 * float(ball["mass"]))), "爆开！")
	FX.spawn_dust(at + Vector3(0.0, 0.6, 0.0), Vector3.UP, 26, Palette.RUBBLE_DUST, Vector3(1.4, 0.5, 1.4))
	ball["mass"] = 0.0
	ball["out"] = 0.0


## 能被吞掉的子弹：还没被弹回的普通弹丸（炮弹落点那种不算）
func _edible(v: Variant) -> bool:
	if not is_instance_valid(v) or not (v is Node3D) or (v as Node).is_queued_for_deletion():
		return false
	var n: Node = v as Node
	if n.has_method("is_parried") and bool(n.call("is_parried")):
		return false
	return not (n.has_method("get_shell_impact_time_left") and float(n.call("get_shell_impact_time_left")) >= 0.0)


# ============================================================ 逗猫激光笔
func _sync_cats(level: int, evo: bool) -> void:
	var fat: bool = WeaponMods.has("laser_pen", "fat_cat")
	var want: int = 2 + (1 if level >= 3 else 0) + (2 if WeaponMods.has("laser_pen", "more_cats") else 0) + (1 if evo else 0)
	for i: int in range(cats.size() - 1, -1, -1):
		if i >= want or not is_instance_valid(cats[i]["node"]) or (i == 0 and bool(cats[i]["fat"]) != fat):
			g._drop(cats[i]["node"])
			cats.remove_at(i)
	if fat and not cats.is_empty() and not bool(cats[0]["fat"]):
		g._drop(cats[0]["node"])
		cats.remove_at(0)
	while cats.size() < want:
		_add_cat(fat and (cats.is_empty() or not bool(cats[0]["fat"])))


func _add_cat(fat: bool) -> void:
	var a: float = randf() * TAU
	var n: Node3D = _spawn("LaserCat", g.player.global_position + Vector3(cos(a), 0.0, sin(a)) * 1.6)
	if n == null:
		return
	var size: float = 1.75 if fat else 0.95
	_shadow(n, size * 0.85, 0.34)
	var s: Sprite3D = g._sprite("res://ui/kit/weapons/%s.png" % ("cat_fat" if fat else "cat"), size)
	s.position.y = size * 0.42
	s.render_priority = 4
	n.add_child(s)
	var c: Dictionary = {"node": n, "spr": s, "fat": fat, "vel": Vector3.ZERO, "armed": true, "dmg": 2, "tgt": null, "find": 0.0, "leap": 0.0, "from": Vector3.ZERO, "to": Vector3.ZERO, "ride": 0.0, "scr": 0.0, "chain": 0, "off": Vector3(randf_range(-0.8, 0.8), 0.0, randf_range(-0.6, 0.6)), "size": size}
	if fat:
		cats.push_front(c)
	else:
		cats.append(c)
	FX.spawn_dust(n.global_position, Vector3.UP, 6, Color(1.0, 0.82, 0.5), Vector3(0.3, 0.1, 0.3))


func _step_cats(delta: float) -> void:
	var w: Dictionary = g._entry("laser_pen")
	if w.is_empty():
		if _dot != null or not cats.is_empty():
			for c: Dictionary in cats:
				g._drop(c["node"])
			cats.clear()
			g._drop(_dot)
			g._drop(_beam)
			_dot = null
			_beam = null
		return
	var evo: bool = bool(w["evolved"])
	var st: Dictionary = WeaponDefs.get_level_stats("laser_pen", int(w["level"]), evo)
	_step_dot(delta, evo, float(st["range"]))
	if WeaponMods.has("laser_pen", "catnip"):
		_cat_nip = fmod(_cat_nip + delta, 8.0)
		if _cat_nip < delta:
			g._count("catnip")
			FX.spawn_popup(g.player.global_position + Vector3(0.0, 2.3, 0.0), "猫薄荷！", false, Color(0.62, 0.95, 0.5))
	for i: int in range(cats.size()):
		if is_instance_valid(cats[i]["node"]):
			_step_cat(cats[i], i, delta, int(w["level"]), evo)


func nip_on() -> bool:
	return WeaponMods.has("laser_pen", "catnip") and _cat_nip < 3.0


func _step_dot(delta: float, evo: bool, rng: float) -> void:
	var pl: Vector3 = g.player.global_position
	var to: Vector3 = g.player.get_aim_world_pos() - pl
	to.y = 0.0
	_dot_at = pl + to.limit_length(rng)
	if not is_instance_valid(_dot):
		_dot = _spawn("LaserDot", _dot_at)
		if _dot == null:
			return
		var halo: MeshInstance3D = g._disc(0.95, Color(1.0, 0.1, 0.08, 0.34))
		halo.position.y = 0.05
		_dot.add_child(halo)
		var core: MeshInstance3D = g._disc(0.34, Color(1.0, 0.36, 0.3, 1.0))
		core.position.y = 0.06
		_dot.add_child(core)
	_dot.global_position = _dot_at
	(_dot.get_child(0) as Node3D).scale = Vector3.ONE * (0.9 + 0.16 * sin(g._clock * 11.0)) * (1.35 if evo else 1.0)
	_beam = _rope(_beam, pl + Vector3(0.0, 1.05, 0.0) + g.player.get_aim_dir() * 0.4, _dot_at + Vector3(0.0, 0.08, 0.0), 0.085 if evo else 0.035, Color(1.0, 0.16, 0.12, 0.8 if evo else 0.5))
	if not evo:
		return
	_burn -= delta # 猫眼激光：光线扫过的人也挨烫
	if _burn > 0.0:
		return
	_burn = 0.3
	var a := Vector2(pl.x, pl.z)
	var b := Vector2(_dot_at.x, _dot_at.z)
	var d: int = maxi(1, int(cats[0]["dmg"]) if not cats.is_empty() else 2)
	for cop: Police in g._hitter.police_in_radius((pl + _dot_at) * 0.5, a.distance_to(b) * 0.5 + 0.7):
		var c := Vector2(cop.global_position.x, cop.global_position.z)
		if c.distance_to(Geometry2D.get_closest_point_to_segment(c, a, b)) < 0.65:
			g._hurt_cop(cop, "laser_pen", d, g.player.get_aim_dir(), 0.0, 0.0)
			g._count("laser_burn")
	for bs: Node3D in g._bosses_in(_dot_at, 0.6):
		g._hurt_boss(bs, "laser_pen", d, g.player.get_aim_dir())
		g._count("laser_burn")


func _cat_target(idx: int, c: Dictionary) -> Node3D:
	# 光点旁边的人先扑；几只猫尽量分开，不够分就一起上
	var skip: Dictionary = {}
	for j: int in range(cats.size()):
		if j != idx and is_instance_valid(cats[j]["tgt"]):
			skip[(cats[j]["tgt"] as Node).get_instance_id()] = true
	var t: Node3D = g._nearest(_dot_at, 2.8, skip)
	if t == null:
		t = g._nearest(_dot_at, 2.8)
	if t == null:
		t = g._nearest((c["node"] as Node3D).global_position, 1.8)
	return t


func _step_cat(c: Dictionary, idx: int, delta: float, lv: int, evo: bool) -> void:
	var n: Node3D = c["node"]
	var spr: Sprite3D = c["spr"]
	var fat: bool = bool(c["fat"])
	var base_y: float = float(c["size"]) * 0.42
	var fast: float = (1.5 if nip_on() else 1.0) * (1.2 if evo else 1.0)
	if GadgetWeapons._flat(n.global_position, g.player.global_position) > 16.0:
		n.global_position = g.player.global_position + (c["off"] as Vector3)
		c["ride"] = 0.0
	# 挂在 Boss 身上挠
	if float(c["ride"]) > 0.0:
		c["ride"] = float(c["ride"]) - delta
		if not is_instance_valid(c["tgt"]) or (c["tgt"] as Node).is_queued_for_deletion():
			c["ride"] = 0.0
			spr.position.y = base_y
			return
		var b: Node3D = c["tgt"]
		var a: float = float(idx) * 1.9 + 0.4
		n.global_position = n.global_position.lerp(b.global_position + Vector3(cos(a) * 0.9, 0.0, 0.7 + 0.2 * sin(a)), minf(1.0, delta * 14.0))
		spr.position.y = base_y + 0.9 + 0.5 * absf(sin(a)) + absf(sin(g._clock * 24.0 + a)) * 0.1
		spr.flip_h = b.global_position.x < n.global_position.x
		c["scr"] = float(c["scr"]) - delta * fast
		if float(c["scr"]) <= 0.0:
			c["scr"] = 0.42
			_scratch(c, b, 0.4, lv)
		if float(c["ride"]) <= 0.0:
			c["vel"] = Vector3(cos(a), 0.0, 1.0).normalized() * 6.0
			spr.position.y = base_y
			c["armed"] = false
		return
	# 扑在半空
	if float(c["leap"]) > 0.0:
		c["leap"] = float(c["leap"]) - delta
		var k: float = 1.0 - clampf(float(c["leap"]) / 0.24, 0.0, 1.0)
		if is_instance_valid(c["tgt"]):
			c["to"] = (c["tgt"] as Node3D).global_position
		var p: Vector3 = (c["from"] as Vector3).lerp(c["to"], k)
		n.global_position = Vector3(p.x, n.global_position.y, p.z)
		spr.position.y = base_y + sin(k * PI) * (1.5 if fat else 0.9)
		if float(c["leap"]) <= 0.0:
			spr.position.y = base_y
			_land_cat(c, lv)
		return
	c["find"] = float(c["find"]) - delta
	var bad: bool = not is_instance_valid(c["tgt"]) or (c["tgt"] is Police and (c["tgt"] as Police).is_dead())
	if bad or float(c["find"]) <= 0.0:
		c["find"] = 0.25
		c["tgt"] = _cat_target(idx, c)
	var tgt: Node3D = c["tgt"] if is_instance_valid(c["tgt"]) else null
	var goal: Vector3 = tgt.global_position if tgt != null else _dot_at + (c["off"] as Vector3)
	var to := Vector3(goal.x - n.global_position.x, 0.0, goal.z - n.global_position.z)
	var top: float = (8.5 if fat else 11.0) * fast
	c["vel"] = (c["vel"] as Vector3).lerp(to.limit_length(1.0) * top if to.length() > 0.25 else Vector3.ZERO, minf(1.0, delta * 9.0))
	var v: Vector3 = c["vel"]
	n.global_position += _slide(n, v * delta, 0.35, {})
	_ground(n)
	if absf(v.x) > 0.4:
		spr.flip_h = v.x < 0.0
	spr.position.y = base_y + absf(sin(g._clock * 15.0 + float(idx))) * 0.12 * clampf(v.length() / 6.0, 0.0, 1.0)
	if tgt != null and bool(c["armed"]) and to.length() < 2.4 + (1.2 if not (tgt is Police) else 0.0):
		c["armed"] = false
		c["leap"] = 0.24
		c["from"] = n.global_position
		c["to"] = goal
		c["chain"] = 2 if WeaponMods.has("laser_pen", "again") else 0
	elif tgt == null and bool(c["armed"]) and to.length() < 1.0:
		c["armed"] = false # 光点底下没人就挠家具
		g._hitter.hit_breakables_and_walls_in_radius(n.global_position, 1.0 if fat else 0.7, int(c["dmg"]) * (3 if fat else 1) * 2, int(c["dmg"]) if fat else 0, 1.0)


func _land_cat(c: Dictionary, lv: int) -> void:
	var n: Node3D = c["node"]
	g._count("pounce")
	var t: Node3D = c["tgt"] if is_instance_valid(c["tgt"]) else null
	if bool(c["fat"]): # 大胖猫：落地一屁股
		g._count("fat")
		FX.spawn_landing_ring(n.global_position, 1.9)
		FX.add_trauma(0.12)
		SFX.play("land_thud", -8.0, 1.1)
		g._hurt_area(n.global_position, 1.9, "laser_pen", int(c["dmg"]) * 2, 2.2, 0.8, "一屁股", Color(1.0, 0.72, 0.3), int(c["dmg"]) * 3, t)
	if t == null:
		return
	if not (t is Police):
		c["ride"] = 2.7
		c["scr"] = 0.0
		g._count("ride")
		return
	_scratch(c, t, 1.0, lv)
	if int(c["chain"]) > 0:
		var nx: Node3D = g._nearest(n.global_position, 3.6, {t.get_instance_id(): true})
		if nx != null:
			c["chain"] = int(c["chain"]) - 1
			c["tgt"] = nx
			c["leap"] = 0.24
			c["from"] = n.global_position
			c["to"] = nx.global_position
			g._count("again")
			return
	c["vel"] = Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)).normalized() * 6.0


func _scratch(c: Dictionary, t: Node3D, ratio: float, lv: int) -> void:
	var d: int = maxi(1, roundi(float(c["dmg"]) * (3.0 if bool(c["fat"]) else 1.0) * ratio))
	var at: Vector3 = t.global_position + Vector3(randf_range(-0.4, 0.4), 1.1 + randf() * 0.5, 0.3)
	var dir: Vector3 = g._hitter.get_flat_dir((c["node"] as Node3D).global_position, t.global_position, g.player.get_aim_dir())
	_claw(at)
	g._count("scratch")
	SFX.play("maodie_claw", -15.0, randf_range(1.3, 1.6))
	if t is Police:
		g._hurt_cop(t as Police, "laser_pen", d, dir, 0.5, 0.5 if lv >= 3 else 0.2, "喵！", Color(1.0, 0.72, 0.3))
	else:
		g._hurt_boss(t, "laser_pen", d + (d / 2 if WeaponMods.has("laser_pen", "again") else 0), dir)
	if lv >= 5: # 抓花脸：再挠两下
		for i: int in range(2):
			g._after(0.12 * float(i + 1), func() -> void:
				if is_instance_valid(t):
					_claw(t.global_position + Vector3(randf_range(-0.4, 0.4), 1.1 + randf() * 0.5, 0.3))
					if t is Police and not (t as Police).is_dead():
						g._hurt_cop(t as Police, "laser_pen", maxi(1, d / 3), dir, 0.0, 0.0)
					elif not (t is Police):
						g._hurt_boss(t, "laser_pen", maxi(1, d / 3), dir))


## 三道爪痕
func _claw(at: Vector3) -> void:
	var host: Node3D = g._world()
	var cam: Camera3D = g.get_viewport().get_camera_3d()
	if host == null or cam == null:
		return
	# 猫多的时候别糊成一片：同一块地方一小会儿只画一道
	for i: int in range(_claws.size() - 1, -1, -1):
		if g._clock - _claws[i].w > 0.2:
			_claws.remove_at(i)
		elif Vector2(_claws[i].x - at.x, _claws[i].z - at.z).length() < 1.3:
			return
	_claws.append(Vector4(at.x, at.y, at.z, g._clock))
	var im := ImmediateMesh.new()
	var rx: Vector3 = cam.global_basis.x
	var ry: Vector3 = cam.global_basis.y
	for layer: Array in [[0.1, Color(0.16, 0.04, 0.05), 21], [0.055, Color(1.0, 0.97, 0.9), 22]]:
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _flat_mat(layer[1], int(layer[2])))
		for i: int in range(3):
			var o: Vector3 = rx * (float(i) - 1.0) * 0.34
			var a: Vector3 = o + ry * 0.46 + rx * 0.16
			var b: Vector3 = o - ry * 0.46 - rx * 0.16
			var m: Vector3 = (a + b) * 0.5
			var s: Vector3 = rx * float(layer[0])
			for q: Vector3 in [a, m - s, m + s, m - s, b, m + s]:
				im.surface_add_vertex(q)
		im.surface_end()
	var mi := MeshInstance3D.new()
	mi.mesh = im
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(mi)
	mi.global_position = at
	var tw: Tween = mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE * 1.25, 0.08).from(Vector3.ONE * 0.5)
	tw.tween_interval(0.07)
	tw.tween_callback(mi.queue_free)


static func _flat_mat(col: Color, prio: int) -> StandardMaterial3D:
	var key: String = "%s_%d" % [col.to_html(), prio]
	if not _beam_mats.has(key):
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = col
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.no_depth_test = true
		mat.render_priority = prio
		_beam_mats[key] = mat
	return _beam_mats[key]


## 灰团：平涂三种灰，外面一圈黑边，跟场景里的烟尘一个画法
static func _puff_mat(k: int) -> StandardMaterial3D:
	var key: String = "puff_%d" % k
	if not _beam_mats.has(key):
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = [Color(0.86, 0.8, 0.71), Color(0.74, 0.67, 0.58), Color(0.94, 0.9, 0.83)][k]
		var line := StandardMaterial3D.new()
		line.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		line.albedo_color = Color(0.2, 0.16, 0.15)
		line.cull_mode = BaseMaterial3D.CULL_FRONT
		line.grow = true
		line.grow_amount = 0.055
		mat.next_pass = line
		_beam_mats[key] = mat
	return _beam_mats[key]


## 两点之间的一根线（激光、绳子），反复用同一个节点
func _rope(m: Variant, a: Vector3, b: Vector3, width: float, col: Color) -> MeshInstance3D:
	var mi: MeshInstance3D = m if is_instance_valid(m) else null
	if mi == null:
		var host: Node3D = g._world()
		if host == null:
			return null
		mi = MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = Vector3.ONE
		mi.mesh = bx
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_override = _flat_mat(col, 5)
		host.add_child(mi)
	var d: Vector3 = b - a
	if d.length() < 0.05:
		mi.visible = false
		return mi
	mi.visible = true
	var up: Vector3 = Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT
	mi.global_transform = Transform3D(Basis.looking_at(d.normalized(), up).scaled_local(Vector3(width, width, d.length())), (a + b) * 0.5)
	return mi


# ============================================================ 吸尘器
func vac_full() -> float:
	return VAC_FULL


func _vac_range(rng: float) -> float:
	return rng * (1.45 if WeaponMods.has("vacuum", "long") else 1.0)


func _in_cone(at: Vector3, r: float, evo: bool) -> bool:
	var pl: Vector3 = g.player.global_position
	if GadgetWeapons._flat(at, pl) > r:
		return false
	return evo or g._hitter.get_flat_dir(pl, at, g.player.get_aim_dir()).dot(g.player.get_aim_dir()) > (0.5 if WeaponMods.has("vacuum", "long") else 0.64)


## 每次轮到它：吸一口，满了就喷
func _vac_tick(level: int, evo: bool, dmg: int, rng: float, kb: float) -> void:
	var r: float = _vac_range(rng)
	var pl: Vector3 = g.player.global_position
	var strong: bool = WeaponMods.has("vacuum", "strong")
	var got: float = 1.0
	g._count("suck")
	for cop: Police in g._hitter.police_in_radius(pl, r):
		if not _in_cone(cop.global_position, r, evo):
			continue
		got += 0.4
		var near: bool = GadgetWeapons._flat(cop.global_position, pl) < 2.0
		g._hurt_cop(cop, "vacuum", dmg * (3 if strong and near else 1), g._hitter.get_flat_dir(cop.global_position, pl), 0.0, 0.3 if strong else 0.0)
	for b: Node3D in g._bosses_in(pl, r):
		if _in_cone(b.global_position, r + 2.0, evo):
			got += 1.4 if strong else 0.7
			g._hurt_boss(b, "vacuum", dmg * (2 if strong else 1), g.player.get_aim_dir())
	g._hitter.hit_breakables_and_walls_in_radius(pl + g.player.get_aim_dir() * r * 0.45, r * 0.4, dmg * 2, 0, 0.8)
	vac["dust"] = float(vac["dust"]) + got
	if float(vac["dust"]) >= vac_full():
		_spit(level, evo, dmg, rng, kb)
		if level >= 5: # 双尘袋：再补一口
			g._after(0.26, func() -> void:
				if is_instance_valid(g.player):
					_spit(level, evo, maxi(1, roundi(float(dmg) * 0.6)), rng, kb))


func _spit(level: int, evo: bool, dmg: int, rng: float, kb: float) -> void:
	var shots: int = int(vac["shots"])
	vac["dust"] = 0.0
	vac["shots"] = 0
	g._count("spit")
	var dir: Vector3 = g.player.get_aim_dir()
	var from: Vector3 = g.player.global_position + dir * 0.9
	var power: float = float(dmg) * (6.5 + 1.2 * float(mini(shots, 12)))
	SFX.play("rocket_launch", -8.0, 1.3)
	FX.add_trauma(0.16)
	FX.spawn_dust(from + Vector3(0.0, 0.9, 0.0), dir, 16, Color(0.72, 0.66, 0.6), Vector3(0.3, 0.3, 0.3))
	if WeaponMods.has("vacuum", "spray"):
		g._count("spray")
		for i: int in range(7):
			_add_blob(from, dir.rotated(Vector3.UP, deg_to_rad((float(i) - 3.0) * 9.0)), power * 0.4, 0.42, rng * 1.7, level, evo and i == 3, kb)
	else:
		_add_blob(from, dir, power, 0.85, rng * 2.6, level, evo, kb)
	if WeaponMods.has("vacuum", "refund"): # 原物奉还：吸来的子弹一颗颗追着人打
		var n: int = clampi(shots, 3, 10)
		for i: int in range(n):
			g._after(0.08 * float(i) + 0.1, _refund.bind(maxi(1, dmg * 2), i))


func _refund(dmg: int, i: int) -> void:
	if not is_instance_valid(g.player):
		return
	var t: Node3D = g._nearest(g.player.global_position, 13.0)
	if t == null:
		return
	g._count("refund")
	var a: Vector3 = g.player.global_position + Vector3(0.0, 1.3, 0.0) + g.player.get_aim_dir().rotated(Vector3.UP, PI * 0.5) * (0.5 if i % 2 == 0 else -0.5)
	var b: Vector3 = t.global_position + Vector3(0.0, 1.0, 0.0)
	var n: Node3D = _spawn("Refund", a)
	if n == null:
		return
	var m := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.16
	sp.height = 0.32
	sp.radial_segments = 10
	sp.rings = 5
	m.mesh = sp
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.material_override = _flat_mat(Color(1.0, 0.74, 0.2), 6)
	n.add_child(m)
	var tw: Tween = n.create_tween()
	tw.tween_property(n, "global_position", b, clampf(a.distance_to(b) / 26.0, 0.08, 0.5))
	tw.tween_callback(func() -> void:
		if is_instance_valid(g) and is_instance_valid(t):
			var dir: Vector3 = g._hitter.get_flat_dir(a, b)
			FX.spawn_sparks(b, dir, 6, Palette.SPARK)
			if t is Police:
				if not (t as Police).is_dead():
					g._hurt_cop(t as Police, "vacuum", dmg, dir, 0.8, 0.3, "还你", Color(1.0, 0.74, 0.2))
			else:
				g._hurt_boss(t, "vacuum", dmg, dir)
		n.queue_free())


func _add_blob(from: Vector3, dir: Vector3, power: float, r: float, far: float, level: int, hole: bool, kb: float) -> void:
	var n: Node3D = _spawn("DustBlob", from)
	if n == null:
		return
	_shadow(n, r * 1.8, 0.3)
	for i: int in range(5): # 一坨灰：几个大小不一的团子叠在一起，外圈深里面浅
		var m := MeshInstance3D.new()
		var sp := SphereMesh.new()
		var br: float = r * (1.0 if i == 0 else randf_range(0.42, 0.62))
		sp.radius = br
		sp.height = br * 2.0
		sp.radial_segments = 14
		sp.rings = 7
		m.mesh = sp
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.material_override = _puff_mat(i % 3)
		m.position = Vector3(0.0, 0.95, 0.0) + (Vector3.ZERO if i == 0 else Vector3(randf_range(-1, 1), randf_range(-0.6, 0.8), randf_range(-1, 1)).normalized() * r * 0.75)
		n.add_child(m)
	_blobs.append({"node": n, "dir": dir, "left": far, "pow": power, "r": r, "lv": level, "hole": hole, "kb": kb, "seen": {}, "puff": 0.0})


func _step_blobs(delta: float) -> void:
	for i: int in range(_blobs.size() - 1, -1, -1):
		var b: Dictionary = _blobs[i]
		if not is_instance_valid(b["node"]):
			_blobs.remove_at(i)
			continue
		var n: Node3D = b["node"]
		var dir: Vector3 = b["dir"]
		var hit: Dictionary = {}
		var mv: float = minf(17.0 * delta, float(b["left"]))
		_slide(n, dir * mv, float(b["r"]) * 0.6, hit)
		n.global_position += dir * mv
		n.rotation.y += delta * 9.0
		b["left"] = float(b["left"]) - mv
		b["puff"] = float(b["puff"]) - delta
		if float(b["puff"]) <= 0.0:
			var small: bool = float(b["r"]) < 0.6 # 霰弹一口七颗，烟少冒点，不然掉帧
			b["puff"] = 0.18 if small else 0.06
			FX.spawn_dust(n.global_position + Vector3(0.0, 0.8, 0.0), -dir, 2 if small else 3, Color(0.7, 0.64, 0.58), Vector3(0.2, 0.2, 0.2))
		var end: bool = float(b["left"]) <= 0.01 or not hit.is_empty()
		var seen: Dictionary = b["seen"]
		for cop: Police in g._hitter.police_in_radius(n.global_position, float(b["r"]) + 0.45):
			if seen.has(cop.get_instance_id()):
				continue
			seen[cop.get_instance_id()] = true
			g._hurt_cop(cop, "vacuum", roundi(float(b["pow"])), dir, 3.0 * float(b["kb"]), 0.7, "糊脸", Color(0.86, 0.78, 0.68))
		for bs: Node3D in g._bosses_in(n.global_position, float(b["r"])):
			if not seen.has(bs.get_instance_id()):
				seen[bs.get_instance_id()] = true
				g._hurt_boss(bs, "vacuum", roundi(float(b["pow"])), dir)
				end = true
		if not end:
			continue
		_blobs.remove_at(i)
		var at: Vector3 = n.global_position
		g._drop(n)
		FX.spawn_dust(at + Vector3(0.0, 0.7, 0.0), Vector3.UP, 18 if float(b["r"]) > 0.6 else 5, Color(0.62, 0.56, 0.5), Vector3(0.9, 0.4, 0.9))
		g._hitter.hit_breakables_and_walls_in_radius(at, float(b["r"]) + 0.6, roundi(float(b["pow"])), roundi(float(b["pow"])), 1.8)
		if int(b["lv"]) >= 3 and float(b["r"]) > 0.6: # 灰球炸开
			g._count("blob_boom")
			g._hurt_area(at, 2.4, "vacuum", roundi(float(b["pow"]) * 0.5), 2.0, 0.5, "", Color.TRANSPARENT, 0)
			FX.spawn_landing_ring(at, 2.4)
		if bool(b["hole"]):
			_add_hole(at, maxi(1, roundi(float(b["pow"]) * 0.14)))


func _add_hole(at: Vector3, dmg: int) -> void:
	var n: Node3D = _spawn("DustHole", at)
	if n == null:
		return
	g._count("hole")
	var m := MeshInstance3D.new()
	m.name = "Swirl"
	var pl := PlaneMesh.new()
	pl.size = Vector2(6.4, 6.4)
	m.mesh = pl
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.material_override = _cone_mat(1.0, Color(0.56, 0.3, 0.95))
	m.position.y = 0.09
	n.add_child(m)
	var core: MeshInstance3D = g._disc(1.5, Color(0.05, 0.02, 0.1, 0.95))
	core.position.y = 0.1
	n.add_child(core)
	_holes.append({"node": n, "t": 1.5, "tick": 0.0, "dmg": dmg})


func _step_holes(delta: float) -> void:
	for i: int in range(_holes.size() - 1, -1, -1):
		var h: Dictionary = _holes[i]
		h["t"] = float(h["t"]) - delta
		if float(h["t"]) <= 0.0 or not is_instance_valid(h["node"]):
			g._drop(h["node"])
			_holes.remove_at(i)
			continue
		var at: Vector3 = (h["node"] as Node3D).global_position
		g._hitter.pull_police(at, 4.2, 6.0 * delta, 0.6)
		h["tick"] = float(h["tick"]) - delta
		if float(h["tick"]) <= 0.0:
			h["tick"] = 0.3
			g._hurt_area(at, 3.0, "vacuum", int(h["dmg"]), 0.0, 0.0)


func _cone_mat(full: float, col: Color) -> ShaderMaterial:
	if _cone_shader == null:
		_cone_shader = load("res://weapons/suck_cone.gdshader") as Shader
	var mat := ShaderMaterial.new()
	mat.shader = _cone_shader
	mat.set_shader_parameter("full", full)
	mat.set_shader_parameter("tint", col)
	mat.set_shader_parameter("fill", 0.0)
	return mat


func _step_vacuum(delta: float) -> void:
	var w: Dictionary = g._entry("vacuum")
	if w.is_empty():
		if _cone != null:
			g._drop(_cone)
			_cone = null
		return
	var evo: bool = bool(w["evolved"])
	var r: float = _vac_range(float(WeaponDefs.get_level_stats("vacuum", int(w["level"]), evo)["range"]))
	var pl: Vector3 = g.player.global_position
	var dir: Vector3 = g.player.get_aim_dir()
	if not is_instance_valid(_cone):
		var host: Node3D = g._world()
		if host == null:
			return
		_cone = MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2.ONE * 2.0
		_cone.mesh = pm
		_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_cone.material_override = _cone_mat(1.0 if evo else 0.0, Color(0.7, 0.5, 1.0) if evo else Color(0.93, 0.95, 1.0))
		_cone.set_meta("evo", evo)
		host.add_child(_cone)
	if bool(_cone.get_meta("evo")) != evo:
		g._drop(_cone)
		_cone = null
		return
	_cone.global_transform = Transform3D(Basis(Vector3.UP, atan2(-dir.x, -dir.z)).scaled(Vector3(r, 1.0, r)), pl + Vector3(0.0, 0.08, 0.0))
	var mat: ShaderMaterial = _cone.material_override
	mat.set_shader_parameter("fill", clampf(float(vac["dust"]) / vac_full(), 0.0, 1.0))
	mat.set_shader_parameter("wide", 0.5 if WeaponMods.has("vacuum", "long") else 0.64)
	var pull: float = 3.6 if WeaponMods.has("vacuum", "strong") else 1.7
	for cop: Police in g._hitter.police_in_radius(pl, r):
		if _in_cone(cop.global_position, r, evo) and GadgetWeapons._flat(cop.global_position, pl) > 1.3:
			cop.move_and_collide(g._hitter.get_flat_dir(cop.global_position, pl) * pull * delta)
	for pv: Variant in g.get_tree().get_nodes_in_group(&"projectiles"): # 子弹吸进来当弹药
		if not _edible(pv) or not _in_cone((pv as Node3D).global_position, r, evo):
			continue
		var pr: Node3D = pv
		g._count("eat")
		vac["shots"] = int(vac["shots"]) + 1
		vac["dust"] = float(vac["dust"]) + 1.0
		FX.spawn_dust(pr.global_position, g._hitter.get_flat_dir(pr.global_position, pl), 5, Color(0.8, 0.86, 0.95), Vector3(0.15, 0.15, 0.15))
		FX.spawn_popup(pr.global_position + Vector3(0.0, 0.5, 0.0), "吸走", false, Color(0.8, 0.88, 1.0))
		SFX.play("dash_whoosh", -12.0, 1.7)
		pr.queue_free()
	_suck -= delta
	if _suck <= 0.0:
		_suck = 0.16
		var a: float = randf_range(-0.8, 0.8) if not evo else randf() * TAU
		var from: Vector3 = pl + dir.rotated(Vector3.UP, a) * r * randf_range(0.6, 1.0)
		FX.spawn_dust(from + Vector3(0.0, 0.3, 0.0), g._hitter.get_flat_dir(from, pl), 2, Palette.RUBBLE_DUST, Vector3(0.3, 0.1, 0.3))


# ============================================================ 马桶搋
func _shoot_plungers(level: int, evo: bool, dmg: int, rng: float, kb: float) -> void:
	var twin: bool = WeaponMods.has("plunger", "clash")
	var n: int = maxi(3 if evo else 1, 2 if twin or level >= 5 else 1)
	var dir: Vector3 = g.player.get_aim_dir()
	var pl: Vector3 = g.player.global_position
	var used: Dictionary = {}
	for i: int in range(n):
		var d: Vector3 = dir.rotated(Vector3.UP, deg_to_rad((float(i) - float(n - 1) * 0.5) * 16.0))
		# 准星附近有人就往人身上射，没人就射墙
		var best: Node3D = null
		var best_dot: float = 0.55
		for cop: Police in g._hitter.police_in_radius(pl, rng):
			var k: float = g._hitter.get_flat_dir(pl, cop.global_position, dir).dot(d)
			if k > best_dot and not used.has(cop.get_instance_id()):
				best_dot = k
				best = cop
		if best == null:
			for b: Node3D in g._bosses_in(pl, rng):
				if g._hitter.get_flat_dir(pl, b.global_position, dir).dot(d) > 0.3:
					best = b
					break
		if best != null:
			used[best.get_instance_id()] = true
			d = g._hitter.get_flat_dir(pl, best.global_position, d)
		_add_dart(pl + d * 0.6, d, dmg, rng, kb, level, evo)
	SFX.play("bomb_throw", -7.0, 1.2)


func _add_dart(from: Vector3, dir: Vector3, dmg: int, rng: float, kb: float, level: int, evo: bool) -> void:
	var n: Node3D = _spawn("Plunger", from)
	if n == null:
		return
	_shadow(n, 0.5, 0.26)
	var s: Sprite3D = g._sprite("res://ui/kit/weapons/plunger.png", 0.95)
	s.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	s.position.y = 1.0
	s.render_priority = 5
	if evo:
		s.modulate = Color(1.0, 0.86, 0.4)
	n.add_child(s)
	darts.append({"node": n, "spr": s, "rope": null, "dir": dir, "left": rng, "dmg": dmg, "kb": kb, "lv": level, "evo": evo, "st": "out", "tgt": null, "t": 0.0, "tick": 0.0, "hops": 1 if evo else 0, "ran": {}})


func _face_dart(d: Dictionary, dir: Vector3) -> void:
	# 图里皮碗朝右上 45 度，转到屏幕上的飞行方向
	var n: Node3D = d["node"]
	var cam: Camera3D = n.get_viewport().get_camera_3d()
	if cam == null:
		return
	var a: float = atan2(dir.dot(cam.global_basis.y), dir.dot(cam.global_basis.x)) - PI * 0.25
	(d["spr"] as Sprite3D).global_basis = cam.global_basis.orthonormalized() * Basis(Vector3.BACK, a)


func _step_darts(delta: float) -> void:
	if not hook.is_empty() and (not is_instance_valid(hook.get("tgt")) or not darts.has(hook)):
		hook = {}
	for i: int in range(darts.size() - 1, -1, -1):
		var d: Dictionary = darts[i]
		var gone: bool = not is_instance_valid(d["node"])
		if not gone:
			gone = _step_dart(d, delta)
		if gone:
			g._drop(d["node"])
			g._drop(d["rope"])
			darts.erase(d)
			continue
		var n: Node3D = d["node"]
		d["rope"] = _rope(d["rope"], g.player.global_position + Vector3(0.0, 0.95, 0.0), n.global_position + Vector3(0.0, 1.0, 0.0), 0.055, Color(1.0, 0.84, 0.35) if bool(d["evo"]) else Color(0.62, 0.42, 0.24))


## 返回 true 表示这根用完了
func _step_dart(d: Dictionary, delta: float) -> bool:
	var n: Node3D = d["node"]
	var pl: Vector3 = g.player.global_position
	match String(d["st"]):
		"out":
			var dir: Vector3 = d["dir"]
			_face_dart(d, dir)
			var hit: Dictionary = {}
			var mv: float = minf(25.0 * delta, float(d["left"]))
			_slide(n, dir * mv, 0.3, hit)
			n.global_position += dir * mv
			d["left"] = float(d["left"]) - mv
			var cops: Array[Police] = g._hitter.police_in_radius(n.global_position, 0.8)
			if not cops.is_empty():
				_stick(d, cops[0])
				return false
			var bs: Array[Node3D] = g._bosses_in(n.global_position, 0.35)
			if not bs.is_empty():
				_stick(d, bs[0])
				return false
			if not hit.is_empty():
				_yank_wall(d, hit["at"])
				return true
			if float(d["left"]) <= 0.01:
				var broke: int = g._hitter.hit_breakables_and_walls_in_radius(n.global_position, 1.0, int(d["dmg"]) * 2, int(d["dmg"]) * 2, 1.0)
				if broke > 0:
					g._count("yank_obj")
				d["st"] = "back"
		"back":
			var to: Vector3 = g._hitter.get_flat_dir(n.global_position, pl)
			_face_dart(d, -to)
			n.global_position += to * minf(30.0 * delta, GadgetWeapons._flat(n.global_position, pl))
			return GadgetWeapons._flat(n.global_position, pl) < 0.9
		"pull":
			return _pull(d, delta)
		"boss":
			return _hold_boss(d, delta)
	return false


func _stick(d: Dictionary, t: Node3D) -> void:
	d["tgt"] = t
	d["t"] = 0.0
	SFX.play("fish_slap", -6.0, 1.4)
	var dir: Vector3 = d["dir"]
	if not (t is Police):
		d["st"] = "boss"
		hook = d
		g._count("hook")
		g._hurt_boss(t, "plunger", int(d["dmg"]), dir)
		FX.spawn_popup(t.global_position + Vector3(0.0, 2.7, 0.0), "粘住！冲刺能飞过去", false, Color(1.0, 0.6, 0.5))
		return
	d["st"] = "pull"
	g._count("stick")
	g._hurt_cop(t as Police, "plunger", int(d["dmg"]), -dir, 0.0, 0.5, "啵", Color(1.0, 0.6, 0.5))


func _pull(d: Dictionary, delta: float) -> bool:
	if not is_instance_valid(d["tgt"]) or (d["tgt"] as Police).is_dead():
		return true
	var c: Police = d["tgt"]
	var n: Node3D = d["node"]
	d["t"] = float(d["t"]) + delta
	var goal: Vector3 = g.player.global_position
	# 两个人对撞：另一根也拽着人，就往对方身上拽
	var mate: Dictionary = {}
	if WeaponMods.has("plunger", "clash"):
		for o: Dictionary in darts:
			if o != d and String(o["st"]) == "pull" and is_instance_valid(o["tgt"]) and o["tgt"] != d["tgt"]:
				mate = o
				goal = (o["tgt"] as Node3D).global_position
				break
	var dir: Vector3 = g._hitter.get_flat_dir(c.global_position, goal)
	var gap: float = GadgetWeapons._flat(c.global_position, goal)
	c.move_and_collide(dir * minf(17.0 * delta, maxf(0.0, gap - 0.9)))
	n.global_position = c.global_position
	_face_dart(d, (c.global_position - g.player.global_position).normalized())
	if WeaponMods.has("plunger", "plow"): # 拖行：撞开一路上的人
		for o: Police in g._hitter.police_in_radius(c.global_position, 1.3):
			if o == c or (d["ran"] as Dictionary).has(o.get_instance_id()):
				continue
			(d["ran"] as Dictionary)[o.get_instance_id()] = true
			g._count("plow")
			g._hurt_cop(o, "plunger", maxi(1, roundi(float(d["dmg"]) * 0.7)), g._hitter.get_flat_dir(c.global_position, o.global_position, dir), 2.4, 0.7, "撞开", Color(1.0, 0.6, 0.5))
	if gap > 1.45 and float(d["t"]) < 0.8:
		return false
	var hard: bool = int(d["lv"]) >= 3
	var dmg: int = roundi(float(d["dmg"]) * (1.5 if hard else 1.0))
	if not mate.is_empty():
		g._count("clash")
		var o: Police = mate["tgt"]
		FX.spawn_p5_hit(c.global_position + Vector3(0.0, 1.0, 0.0), true, true)
		SFX.play("pan_clang", -4.0, 0.9)
		g._hurt_cop(c, "plunger", dmg * 2, -dir, 1.8, 1.4, "对撞！", Palette.WEAPON_EVOLVED_GOLD)
		if not o.is_dead():
			g._hurt_cop(o, "plunger", dmg * 2, dir, 1.8, 1.4)
		mate["st"] = "back"
		_pop(d, c.global_position)
		return true
	g._count("yank")
	g._hurt_cop(c, "plunger", dmg, dir, 0.0, 1.2 if hard else 0.6)
	_pop(d, c.global_position)
	if int(d["hops"]) > 0: # 夺命连环搋：拽完一个接着弹向下一个
		var t: Node3D = g._nearest(c.global_position, 7.0, {c.get_instance_id(): true})
		if t != null:
			d["hops"] = int(d["hops"]) - 1
			d["st"] = "out"
			d["dir"] = g._hitter.get_flat_dir(c.global_position, t.global_position)
			d["left"] = 8.0
			n.global_position += (d["dir"] as Vector3) * 1.2
			g._count("rehop")
			return false
	return true


func _hold_boss(d: Dictionary, delta: float) -> bool:
	if not is_instance_valid(d["tgt"]) or (d["tgt"] as Node).is_queued_for_deletion():
		return true
	var b: Node3D = d["tgt"]
	var n: Node3D = d["node"]
	d["t"] = float(d["t"]) + delta
	var out: Vector3 = g._hitter.get_flat_dir(b.global_position, g.player.global_position)
	n.global_position = b.global_position + out * 0.7 + Vector3(0.0, 0.3, 0.0)
	_face_dart(d, -out)
	if WeaponMods.has("plunger", "plow"): # 单挑时换成一直扯
		d["tick"] = float(d["tick"]) - delta
		if float(d["tick"]) <= 0.0:
			d["tick"] = 0.4
			g._count("plow")
			g._hurt_boss(b, "plunger", maxi(1, roundi(float(d["dmg"]) * 0.16)), out)
	if float(d["t"]) < HOOK_SEC and GadgetWeapons._flat(b.global_position, g.player.global_position) < 17.0:
		return false
	g._count("pop_boss")
	g._hurt_boss(b, "plunger", roundi(float(d["dmg"]) * (1.4 if int(d["lv"]) >= 3 else 1.2) * (1.4 if WeaponMods.has("plunger", "clash") else 1.0)), out)
	FX.spawn_popup(b.global_position + Vector3(0.0, 2.7, 0.0), "啵！", true, Color(1.0, 0.6, 0.5))
	_pop(d, b.global_position)
	return true


## 拔下来那一声：气浪、举盾
func _pop(d: Dictionary, at: Vector3) -> void:
	SFX.play("bomb_bounce", -3.0, 1.5)
	FX.spawn_dust(at + Vector3(0.0, 0.8, 0.0), Vector3.UP, 8, Color(1.0, 0.86, 0.8), Vector3(0.3, 0.3, 0.3))
	if WeaponMods.has("plunger", "airburst"):
		g._count("airburst")
		FX.spawn_landing_ring(at, 2.5)
		g._hurt_area(at, 2.5, "plunger", int(d["dmg"]), 2.6, 0.5, "气浪", Color(1.0, 0.8, 0.7), int(d["dmg"]) * 2)
	_raise_shield()


func _raise_shield() -> void:
	if not WeaponMods.has("plunger", "shield") or _shield_cd > 0.0 or g.player.has_guard_shield():
		return
	_shield_cd = 6.0
	g._count("shield")
	g.player.give_guard_shield("举着当盾")


func _yank_wall(d: Dictionary, at: Vector3) -> void:
	g._count("yank_wall")
	var p := Vector3(at.x, g.player.global_position.y, at.z)
	var power: int = int(d["dmg"]) * (5 if int(d["lv"]) >= 3 else 3)
	g._hitter.hit_breakables_and_walls_in_radius(p, 1.7, power, power, 2.2)
	var back: Vector3 = g._hitter.get_flat_dir(p, g.player.global_position)
	FX.spawn_dust(p + Vector3(0.0, 1.0, 0.0), back, 20, Palette.WALL_BRICK_DUST, Vector3(0.7, 0.7, 0.7))
	FX.add_trauma(0.2)
	SFX.play("wall_brick_break", -5.0, 1.0)
	# 拽下来的碎砖顺着绳子往回砸，砸中路上的人
	for cop: Police in g._hitter.police_in_radius(p + back * 2.0, 2.4):
		g._hurt_cop(cop, "plunger", int(d["dmg"]), back, 2.0, 0.8, "砸到了", Color(0.86, 0.7, 0.6))
	_pop(d, p)


## 顺着绳子冲过去（冲刺时由玩家调）。返回目标，没粘住就是 null
func grapple_target(move_dir: Vector3) -> Node3D:
	if hook.is_empty() or not is_instance_valid(hook.get("tgt")) or not darts.has(hook):
		return null
	var b: Node3D = hook["tgt"]
	var to: Vector3 = g._hitter.get_flat_dir(g.player.global_position, b.global_position)
	if move_dir.length_squared() > 0.01 and move_dir.normalized().dot(to) < 0.35:
		return null # 正往别处躲，别硬拽回去
	return b if GadgetWeapons._flat(g.player.global_position, b.global_position) > 3.2 else null


func grapple_hit(b: Node3D) -> void:
	if hook.is_empty() or not is_instance_valid(b):
		return
	var d: Dictionary = hook
	g._count("grapple")
	var dmg: int = roundi(float(d["dmg"]) * (2.6 if int(d["lv"]) >= 3 else 2.2))
	g._hurt_boss(b, "plunger", dmg, g._hitter.get_flat_dir(g.player.global_position, b.global_position))
	FX.spawn_popup(b.global_position + Vector3(0.0, 2.8, 0.0), "飞踹！ %d" % dmg, true, Color(1.0, 0.6, 0.5))
	FX.spawn_p5_slam(g.player.global_position, 2.2, true)
	FX.add_trauma(0.3)
	_pop(d, b.global_position)
	d["left"] = 0.0
	d["st"] = "back"
	hook = {}
