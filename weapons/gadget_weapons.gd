class_name GadgetWeapons
extends Node

# 四种新类型的武器：跟班（扫地机器人）、陷阱（香蕉皮）、节拍（音响）、电（电蚊拍），
# 外加火箭筒的燃烧弹、咸鱼的下鱼、大锤的余震这些要在场上留一会儿的东西。
# 冷却仍由玩家身上的自动武器循环管，这里只负责「轮到它了」之后发生什么。

const BOSS_GROUPS: Array[StringName] = [&"maodie_boss", &"tanks", &"police_mechs", &"helicopters"]
const HOP: float = 4.6 # 电每跳一次最远多少米

static var current: GadgetWeapons = null

var player: Player = null
var stats: Dictionary = {} # 触发次数（测试和展示用）
var _hitter: SkillBase = null
var _clock: float = 0.0
var _robots: Array[Dictionary] = []
var _peels: Array[Dictionary] = []
var _slides: Array[Dictionary] = [] # 踩了香蕉皮正在滑的人
var _zones: Array[Dictionary] = [] # 水渍、火
var _wires: Array[Dictionary] = [] # 电网
var _later: Array[Dictionary] = [] # 过一会儿再发生的事 {t, f}
var _beat: int = 0
var _tempo: float = 0.0
var _guard_cd: float = 0.0
var _spot_check: float = 0.0
var _host: Node3D = null
var more: GadgetMore = null # 滚、指挥、吞吐、拉扯四种


func setup(p_player: Player) -> void:
	player = p_player
	current = self
	_hitter = SkillBase.new()
	_hitter.name = "Hitter"
	_hitter.player = p_player
	_hitter.skill_id = "gadget"
	add_child(_hitter)
	more = GadgetMore.new(self)
	FX.item_broken.connect(more._on_broken)


func _exit_tree() -> void:
	if current == self:
		current = null
	clear()


func clear() -> void:
	for arr: Array in [_robots, _peels, _zones]:
		for d: Dictionary in arr:
			_drop(d.get("node"))
		arr.clear()
	_slides.clear()
	_wires.clear()
	_later.clear()
	_beat = 0
	_tempo = 0.0
	if more != null:
		more.clear()


func _drop(n: Variant) -> void:
	if is_instance_valid(n):
		(n as Node).queue_free()


func _count(key: String, n: int = 1) -> void:
	stats[key] = int(stats.get(key, 0)) + n


func _world() -> Node3D:
	if not is_instance_valid(_host):
		_host = _hitter.get_vfx_parent()
	return _host


func _entry(wid: String) -> Dictionary:
	return RunState.build.get_weapon_entry(wid) if RunState.build != null else {}


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# === 打人的公共部分 ===
func _bosses_in(center: Vector3, r: float) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for g: StringName in BOSS_GROUPS:
		for v: Variant in get_tree().get_nodes_in_group(g):
			if not is_instance_valid(v) or not (v is Node3D) or (v as Node).is_queued_for_deletion():
				continue
			var b: Node3D = v as Node3D
			if (b.has_method("is_defeated") and bool(b.call("is_defeated"))) or (b.has_method("is_destroyed") and bool(b.call("is_destroyed"))):
				continue
			var hit: bool = false
			if b.has_method("intersects_circle_xz"):
				hit = bool(b.call("intersects_circle_xz", center, r))
			else:
				hit = _flat(b.global_position, center) <= r + (float(b.call("get_hit_radius")) if b.has_method("get_hit_radius") else 1.6)
			if hit:
				out.append(b)
	return out


func _hurt_cop(cop: Police, wid: String, dmg: int, dir: Vector3, kb: float, stun: float, popup: String = "", col: Color = Color.TRANSPARENT, sfx: String = "") -> int:
	# 击退和眩晕填 0 会被当成「用默认值」，还会攒霸体；真要不带控制得给一个很小的正数
	if stun < 0.15:
		stun = 0.04
	kb = maxf(kb, 0.04)
	if popup != "":
		# 同一个词半秒多才冒一次，人多时才看得见人
		var word: String = popup.get_slice(" ", 0)
		if _clock - float(_said.get(word, -9.0)) < 0.7:
			popup = ""
		else:
			_said[word] = _clock
	return cop.take_weapon_hit(dir, player.global_position, maxi(1, dmg), kb, clampf(sqrt(maxf(kb, 0.2) * 32.0), 3.0, 22.0), stun, wid, false, sfx, popup, col, true, true)


func _hurt_boss(b: Node3D, wid: String, dmg: int, dir: Vector3) -> int:
	var d: int = _hitter.hit_single_boss(b, dir, maxi(1, dmg), WeaponDefs.get_weapon_name(wid))
	if d > 0:
		if RunState.build != null:
			RunState.build.record_weapon_damage(wid, d)
		if is_instance_valid(WeaponMods.current):
			WeaponMods.current.on_boss_hit(b, wid, d, dir)
	return d


## 一圈范围伤害，返回打到几个。objs > 0 时顺便砸家具和墙
func _hurt_area(center: Vector3, r: float, wid: String, dmg: int, kb: float, stun: float, popup: String = "", col: Color = Color.TRANSPARENT, objs: int = 0, skip: Node = null) -> int:
	var n: int = 0
	for cop: Police in _hitter.police_in_radius(center, r):
		if cop == skip:
			continue
		_hurt_cop(cop, wid, dmg, _hitter.get_flat_dir(center, cop.global_position), kb, stun, popup, col)
		n += 1
	for b: Node3D in _bosses_in(center, r):
		_hurt_boss(b, wid, dmg, _hitter.get_flat_dir(center, b.global_position))
		n += 1
	if objs > 0:
		_hitter.hit_breakables_and_walls_in_radius(center, r, objs, objs, 1.6)
	return n


func _nearest(from: Vector3, r: float, skip: Dictionary = {}) -> Node3D:
	var best: Node3D = null
	var bd: float = r
	for cop: Police in _hitter.police_in_radius(from, r):
		var d: float = _flat(cop.global_position, from)
		if d <= bd and not skip.has(cop.get_instance_id()):
			bd = d
			best = cop
	if best != null:
		return best
	for b: Node3D in _bosses_in(from, r):
		if not skip.has(b.get_instance_id()):
			return b
	return null


func _after(sec: float, f: Callable) -> void:
	_later.append({"t": sec, "f": f})


# === 每次轮到它（由 Player._fire_auto_weapon_payload 调） ===
func fire(wid: String, level: int, evolved: bool, dmg: int, rng: float, kb: float) -> void:
	match wid:
		"robot":
			_sync_robots()
			for r: Dictionary in _robots:
				r["dmg"] = dmg
				r["armed"] = true
		"banana":
			_throw_peels(level, evolved, dmg, rng, kb)
		"speaker":
			_play_beat(level, evolved, dmg, rng, kb)
		"swatter":
			_zap(level, evolved, dmg, rng)
		_:
			more.fire(wid, level, evolved, dmg, rng, kb)
	_count(wid)


func cd_mult(wid: String) -> float:
	if wid == "speaker" and WeaponMods.has(wid, "tempo"):
		return 1.0 / (1.0 + _tempo)
	return 1.0


func _physics_process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	_clock += delta
	if RunState.run_ended or not is_instance_valid(player):
		return
	for i: int in range(_later.size() - 1, -1, -1):
		_later[i]["t"] = float(_later[i]["t"]) - delta
		if float(_later[i]["t"]) <= 0.0:
			var f: Callable = _later[i]["f"]
			_later.remove_at(i)
			f.call()
	_step_robots(delta)
	_step_peels(delta)
	_step_slides(delta)
	_step_zones(delta)
	_step_wires(delta)
	_step_guard(delta)
	more.step(delta)
	_tempo = maxf(0.0, _tempo - delta * 0.18)


# === 贴图小件 ===
func _sprite(path: String, size: float) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = load(path) as Texture2D
	if s.texture != null:
		s.pixel_size = size / float(maxi(s.texture.get_width(), s.texture.get_height()))
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.shaded = false
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return s


static var _disc_mesh: PlaneMesh = null
static var _disc_tex: GradientTexture2D = null


func _disc(size: float, col: Color) -> MeshInstance3D:
	# 贴地的软边圆片：影子、水渍、火都用它
	if _disc_mesh == null:
		_disc_mesh = PlaneMesh.new()
		_disc_mesh.size = Vector2.ONE
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.72, 0.9, 1.0])
		g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.85), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)])
		_disc_tex = GradientTexture2D.new()
		_disc_tex.gradient = g
		_disc_tex.fill = GradientTexture2D.FILL_RADIAL
		_disc_tex.fill_from = Vector2(0.5, 0.5)
		_disc_tex.fill_to = Vector2(1.0, 0.5)
		_disc_tex.width = 128
		_disc_tex.height = 128
	var m := MeshInstance3D.new()
	m.mesh = _disc_mesh
	m.scale = Vector3(size, 1.0, size)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = _disc_tex
	mat.albedo_color = col
	m.material_override = mat
	return m


# === 扫地机器人 ===
func _sync_robots() -> void:
	var w: Dictionary = _entry("robot")
	var want: int = 0 if w.is_empty() else (2 if WeaponMods.has("robot", "twin") else 1)
	var evo: bool = bool(w.get("evolved", false))
	for i: int in range(_robots.size() - 1, -1, -1):
		if i >= want or not is_instance_valid(_robots[i]["node"]) or bool(_robots[i]["evo"]) != evo:
			_drop(_robots[i]["node"])
			_robots.remove_at(i)
	while _robots.size() < want:
		_add_robot(evo)


func _add_robot(evo: bool) -> void:
	var host: Node3D = _world()
	if host == null:
		return
	var n := Node3D.new()
	n.name = "SweepRobot"
	host.add_child(n)
	var side: float = 1.0 if _robots.is_empty() else -1.0
	n.global_position = Vector3(player.global_position.x + side * 1.4, player.global_position.y, player.global_position.z + 0.6)
	n.add_child(_disc(1.75, Color(0.2, 0.85, 1.0, 0.42) if not evo else Color(1.0, 0.8, 0.2, 0.5)))
	n.add_child(_disc(1.15, Color(0, 0, 0, 0.4)))
	(n.get_child(0) as Node3D).position.y = 0.03
	(n.get_child(1) as Node3D).position.y = 0.04
	var s: Sprite3D = _sprite("res://ui/kit/weapons/robot%s.png" % ("_evo" if evo else ""), 1.55 if evo else 1.35)
	s.position.y = 0.62
	s.render_priority = 3
	n.add_child(s)
	_robots.append({"node": n, "spr": s, "evo": evo, "vel": Vector3.ZERO, "armed": false, "dmg": 3, "hits": 0, "target": null, "find": 0.0, "wet": 0.0, "suck": 0.0, "drop": 0.55, "bump": 0.0})
	FX.spawn_dust(n.global_position, Vector3.UP, 8, Palette.RUBBLE_DUST, Vector3(0.4, 0.1, 0.4))


func _step_robots(delta: float) -> void:
	if _robots.is_empty():
		return
	if _entry("robot").is_empty():
		_sync_robots()
		return
	var lv: int = int(_entry("robot")["level"])
	var st: Dictionary = WeaponDefs.get_level_stats("robot", lv, bool(_entry("robot")["evolved"]))
	for r: Dictionary in _robots:
		if is_instance_valid(r["node"]):
			_step_robot(r, delta, lv, float(st["range"]), float(st["kb_mult"]))


func _step_robot(r: Dictionary, delta: float, lv: int, rng: float, kb: float) -> void:
	var n: Node3D = r["node"]
	var spr: Sprite3D = r["spr"]
	var home: Vector3 = player.global_position
	if float(r["drop"]) > 0.0: # 空投落地
		r["drop"] = float(r["drop"]) - delta
		var k: float = clampf(float(r["drop"]) / 0.55, 0.0, 1.0)
		spr.position.y = 0.62 + 7.0 * k * k
		if float(r["drop"]) <= 0.0:
			spr.position.y = 0.62
			FX.spawn_landing_ring(n.global_position, 1.0)
		return
	if _flat(n.global_position, home) > rng + 5.0:
		n.global_position = home + Vector3(1.2, 0.0, 0.4) # 离太远就回到身边
		r["drop"] = 0.3
	r["find"] = float(r["find"]) - delta
	var tgt: Variant = r["target"]
	if not is_instance_valid(tgt) or (tgt is Police and (tgt as Police).is_dead()) or (tgt is Breakable and (tgt as Breakable).is_broken()) or float(r["find"]) <= 0.0:
		r["find"] = 0.45
		tgt = _robot_target(r, home, rng)
		r["target"] = tgt
	var goal: Vector3 = home + Vector3(sin(_clock * 1.1 + float(r["hits"])) * 1.8, 0.0, cos(_clock * 1.1 + float(r["hits"])) * 1.8)
	var reach: float = 0.0
	if is_instance_valid(tgt):
		goal = (tgt as Node3D).global_position
		reach = 0.95
		if tgt is Breakable:
			goal = (tgt as Breakable).get_closest_point_to(n.global_position)
			reach = 0.7
		elif not (tgt is Police):
			reach = 2.0
	var to := Vector3(goal.x - n.global_position.x, 0.0, goal.z - n.global_position.z)
	var d: float = to.length()
	var top: float = (7.0 + 0.6 * float(lv)) * (1.25 if bool(r["evo"]) else 1.0)
	if not is_instance_valid(tgt):
		top *= 0.6
	var want: Vector3 = to / maxf(d, 0.01) * top if d > maxf(reach * 0.7, 0.2) else Vector3.ZERO
	if float(r["bump"]) > 0.0: # 刚撞完弹开一下
		r["bump"] = float(r["bump"]) - delta
	else:
		r["vel"] = (r["vel"] as Vector3).lerp(want, minf(1.0, delta * 9.0))
	var v: Vector3 = r["vel"]
	var step_v: Vector3 = v * delta
	if v.length() > 0.5: # 墙挡着：有劲就撞墙，没劲就顺着墙滑
		var from: Vector3 = n.global_position + Vector3(0.0, 0.4, 0.0)
		var q := PhysicsRayQueryParameters3D.create(from, from + step_v + v.normalized() * 0.5, 1)
		q.exclude = [player.get_rid()]
		var hit: Dictionary = n.get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty() and absf((hit["normal"] as Vector3).y) < 0.6:
			var nm: Vector3 = hit["normal"]
			if bool(r["armed"]):
				_robot_ram(r, null, lv, kb)
			step_v = step_v.slide(Vector3(nm.x, 0.0, nm.z).normalized())
	n.global_position += Vector3(step_v.x, 0.0, step_v.z)
	n.global_position.y = lerpf(n.global_position.y, home.y if player.is_on_floor() else n.global_position.y, 0.2)
	spr.flip_h = v.x < -0.2
	spr.position.y = 0.62 + absf(sin(_clock * 17.0)) * 0.05 * clampf(v.length() / 5.0, 0.0, 1.0)
	if is_instance_valid(tgt) and bool(r["armed"]) and d <= reach + 0.15:
		_robot_ram(r, tgt as Node3D, lv, kb)
	if WeaponMods.has("robot", "vacuum"):
		_hitter.pull_police(n.global_position, 3.6, 2.6 * delta, 0.9)
		r["suck"] = float(r["suck"]) - delta
		if float(r["suck"]) <= 0.0:
			r["suck"] = 0.6
			FX.spawn_dust(n.global_position + Vector3(0.0, 0.2, 0.0), Vector3.UP, 5, Color(0.86, 0.9, 0.95), Vector3(1.6, 0.1, 1.6))
			_count("vacuum")
	if WeaponMods.has("robot", "wet") and v.length() > 2.0:
		r["wet"] = float(r["wet"]) - delta
		if float(r["wet"]) <= 0.0:
			r["wet"] = 0.42
			_add_zone("wet", n.global_position, 0.85, 5.0, int(r["dmg"]), "robot")


func _robot_target(r: Dictionary, home: Vector3, rng: float) -> Node3D:
	var skip: Dictionary = {}
	for o: Dictionary in _robots: # 两台不抢同一个目标
		if o != r and is_instance_valid(o["target"]):
			skip[(o["target"] as Node).get_instance_id()] = true
	var n: Node3D = r["node"]
	var best: Node3D = null
	var bd: float = 999.0
	for cop: Police in _hitter.police_in_radius(home, rng):
		var d: float = _flat(cop.global_position, n.global_position)
		if d < bd and not skip.has(cop.get_instance_id()):
			bd = d
			best = cop
	if best != null:
		return best
	for b: Node3D in _bosses_in(home, rng):
		return b
	for v: Variant in get_tree().get_nodes_in_group(&"breakables"):
		if not is_instance_valid(v) or not (v is Breakable) or (v as Breakable).is_broken() or (v as Breakable).mat_type == BreakableMaterials.Type.CAMERA:
			continue
		var b: Breakable = v as Breakable
		if _flat(b.global_position, home) > rng * 0.75 or absf(b.global_position.y - home.y) > 1.2 or skip.has(b.get_instance_id()):
			continue
		var d: float = _flat(b.global_position, n.global_position)
		if d < bd:
			bd = d
			best = b
	return best


func _robot_ram(r: Dictionary, tgt: Node3D, lv: int, kb: float) -> void:
	r["armed"] = false
	r["hits"] = int(r["hits"]) + 1
	r["bump"] = 0.12
	var n: Node3D = r["node"]
	var at: Vector3 = n.global_position
	var dmg: int = int(r["dmg"])
	var dir: Vector3 = (r["vel"] as Vector3).normalized() if (r["vel"] as Vector3).length() > 0.3 else player.get_aim_dir()
	r["vel"] = -dir * 4.0
	_count("ram")
	SFX.play("metal_hit", -7.0, 1.25)
	FX.spawn_sparks(at + Vector3(0.0, 0.5, 0.0) + dir * 0.4, dir, 8, Palette.SPARK)
	var stun: float = 0.8 if lv >= 3 else 0.35
	if tgt is Police:
		_hurt_cop(tgt as Police, "robot", dmg, _hitter.get_flat_dir(at, tgt.global_position, dir), 1.6 * kb, stun, "扫走 %d" % dmg)
	elif tgt != null and not (tgt is Breakable):
		_hurt_boss(tgt, "robot", dmg, dir)
	_hitter.hit_breakables_and_walls_in_radius(at + dir * 0.5, 0.85, dmg * 2, dmg * 2 if lv >= 3 else 1, 2.0)
	if lv >= 5:
		_hurt_area(at, 1.7, "robot", maxi(1, dmg / 2), 1.2, 0.3, "", Color.TRANSPARENT, 0, tgt)
	var tw: Tween = (r["spr"] as Sprite3D).create_tween()
	tw.tween_property(r["spr"], "scale", Vector3(1.28, 0.76, 1.0), 0.05)
	tw.tween_property(r["spr"], "scale", Vector3.ONE, 0.16)
	if bool(r["evo"]) and int(r["hits"]) % 4 == 0: # 扫地神功
		_count("sweep")
		_hitter.pull_police(at, 4.2, 1.6, 1.0)
		_hurt_area(at, 2.9, "robot", roundi(float(dmg) * 1.6), 3.4, 1.1, "扫地神功", Palette.WEAPON_EVOLVED_GOLD, dmg * 2)
		FX.spawn_p5_slam(at, 2.9, true)
		SFX.play("sledge_slam", -4.0, 1.2)
	if WeaponMods.has("robot", "selfdestruct") and int(r["hits"]) % 6 == 0:
		_count("selfdestruct")
		_boom(at, 2.9, "robot", dmg * 3, "自爆！")
		n.global_position = player.global_position + Vector3(randf_range(-1.5, 1.5), 0.0, randf_range(-1.5, 1.5))
		r["drop"] = 0.55
		r["target"] = null


## 小爆炸：不伤自己，砸人也砸墙
func _boom(at: Vector3, r: float, wid: String, dmg: int, popup: String) -> void:
	FX.spawn_explosion_vfx(at + Vector3(0.0, 0.5, 0.0), r, false)
	FX.add_trauma(0.3)
	SFX.play("bomb_explode", -8.0, 1.25)
	_hurt_area(at, r, wid, dmg, 3.2, 0.7, popup, Palette.EXPLOSION_FIRE, dmg)


# === 香蕉皮 ===
func _throw_peels(level: int, evolved: bool, dmg: int, rng: float, kb: float) -> void:
	var n: int = 1 + (1 if level >= 5 else 0) + (2 if WeaponMods.has("banana", "triple") else 0)
	var skip: Dictionary = {}
	for i: int in range(n):
		var to: Vector3 = player.global_position + player.get_aim_dir().rotated(Vector3.UP, randf_range(-0.9, 0.9)) * randf_range(2.2, 4.0)
		var t: Node3D = _nearest(player.global_position, rng, skip)
		if t != null:
			skip[t.get_instance_id()] = true
			# 扔在它脚前半步：冲过来的踩上，站着不动的也够得着
			var gap: float = _flat(t.global_position, player.global_position)
			to = t.global_position + _hitter.get_flat_dir(t.global_position, player.global_position) * minf(0.65, gap * 0.4)
		_add_peel(player.global_position + Vector3(0.0, 1.0, 0.0), Vector3(to.x, player.global_position.y, to.z), dmg, kb, level, evolved, 0)
	SFX.play("bomb_throw", -9.0, 1.4)


func _add_peel(from: Vector3, to: Vector3, dmg: int, kb: float, level: int, evolved: bool, gen: int) -> void:
	var host: Node3D = _world()
	if host == null:
		return
	while _peels.size() >= (18 if evolved else 12):
		_drop(_peels[0]["node"])
		_peels.remove_at(0)
	var n := Node3D.new()
	n.name = "BananaPeel"
	host.add_child(n)
	n.global_position = from
	var sh: MeshInstance3D = _disc(0.6, Color(0, 0, 0, 0.3))
	sh.position.y = 0.03
	n.add_child(sh)
	var s: Sprite3D = _sprite("res://ui/kit/weapons/banana%s.png" % ("_evo" if evolved else ""), 0.72)
	s.position.y = 0.24
	n.add_child(s)
	_peels.append({"node": n, "spr": s, "from": from, "to": to, "fly": 0.34, "age": 0.0, "dmg": dmg, "kb": kb, "lv": level, "evo": evolved, "gen": gen})


func _step_peels(delta: float) -> void:
	for i: int in range(_peels.size() - 1, -1, -1):
		var p: Dictionary = _peels[i]
		if not is_instance_valid(p["node"]):
			_peels.remove_at(i)
			continue
		var n: Node3D = p["node"]
		if float(p["fly"]) > 0.0:
			p["fly"] = float(p["fly"]) - delta
			var k: float = 1.0 - clampf(float(p["fly"]) / 0.34, 0.0, 1.0)
			n.global_position = (p["from"] as Vector3).lerp(p["to"], k) + Vector3(0.0, sin(k * PI) * 1.4, 0.0)
			(p["spr"] as Sprite3D).rotation.z = k * TAU
			continue
		p["age"] = float(p["age"]) + delta
		if float(p["age"]) > 14.0:
			_drop(n)
			_peels.remove_at(i)
			continue
		var cops: Array[Police] = _hitter.police_in_radius(n.global_position, 0.85)
		var victim: Node3D = cops[0] if not cops.is_empty() else null
		if victim == null and i % 3 == Engine.get_physics_frames() % 3:
			var bs: Array[Node3D] = _bosses_in(n.global_position, 0.5)
			victim = bs[0] if not bs.is_empty() else null
		if victim == null:
			continue
		_peels.remove_at(i)
		_slip(victim, p)
		_drop(n)


func _slip(victim: Node3D, p: Dictionary) -> void:
	var at: Vector3 = (p["node"] as Node3D).global_position
	var dmg: int = int(p["dmg"])
	_count("slip")
	SFX.play("dash_whoosh", -6.0, 1.5)
	if WeaponMods.has("banana", "peel_boom"):
		_count("peel_boom")
		_boom(at, 2.3, "banana", dmg, "踩爆！")
	if not (victim is Police):
		_hurt_boss(victim, "banana", dmg * 2, _hitter.get_flat_dir(player.global_position, victim.global_position))
		FX.spawn_popup(victim.global_position + Vector3(0.0, 2.6, 0.0), "踩到香蕉皮", false, Color(1.0, 0.86, 0.3))
		return
	var cop: Police = victim as Police
	if cop.is_dead():
		return
	# 往人多的地方滑；周围没人就往远处滑
	var dir: Vector3 = _hitter.get_flat_dir(player.global_position, cop.global_position)
	if WeaponMods.has("banana", "bowling"):
		var o: Node3D = _nearest(cop.global_position, 6.0, {cop.get_instance_id(): true})
		if o != null:
			dir = _hitter.get_flat_dir(cop.global_position, o.global_position, dir)
	_hurt_cop(cop, "banana", dmg, dir, 2.4 * float(p["kb"]), 2.0 if int(p["lv"]) >= 3 else 1.4, "滑倒！", Color(1.0, 0.86, 0.3))
	_slides.append({"node": cop, "t": 0.6, "dmg": dmg, "dir": dir, "hit": {cop.get_instance_id(): true}, "p": p, "last": cop.global_position})


func _step_slides(delta: float) -> void:
	var bowl: bool = WeaponMods.has("banana", "bowling")
	for i: int in range(_slides.size() - 1, -1, -1):
		var s: Dictionary = _slides[i]
		s["t"] = float(s["t"]) - delta
		var ok: bool = is_instance_valid(s["node"])
		if ok:
			s["last"] = (s["node"] as Node3D).global_position
			if bowl:
				for c: Police in _hitter.police_in_radius(s["last"], 1.25):
					if (s["hit"] as Dictionary).has(c.get_instance_id()):
						continue
					(s["hit"] as Dictionary)[c.get_instance_id()] = true
					_count("bowling")
					_hurt_cop(c, "banana", int(s["dmg"]), (s["dir"] as Vector3).rotated(Vector3.UP, randf_range(-0.5, 0.5)), 2.6, 1.2, "全中！", Color(1.0, 0.86, 0.3))
		if float(s["t"]) > 0.0 and ok:
			continue
		_slides.remove_at(i)
		var p: Dictionary = s["p"]
		if bool(p["evo"]) and int(p["gen"]) < 3: # 连环香蕉：停下的地方再多一块
			_count("again")
			var at: Vector3 = s["last"]
			_add_peel(at + Vector3(0.0, 0.6, 0.0), Vector3(at.x, player.global_position.y, at.z) + Vector3(randf_range(-0.9, 0.9), 0.0, randf_range(-0.9, 0.9)), int(p["dmg"]), float(p["kb"]), int(p["lv"]), true, int(p["gen"]) + 1)


# === 音响 ===
func _play_beat(level: int, evolved: bool, dmg: int, rng: float, kb: float) -> void:
	_beat += 1
	var heavy: bool = _beat % (2 if evolved else 4) == 0
	_do_beat(heavy, level, dmg, rng, kb, false)
	if heavy and level >= 5:
		_after(0.16, _do_beat.bind(true, level, maxi(1, dmg / 2), rng * 1.15, kb * 0.5, true))


func _do_beat(heavy: bool, level: int, dmg: int, rng: float, kb: float, echo: bool) -> void:
	var bass: bool = WeaponMods.has("speaker", "bass")
	var r: float = rng * ((1.65 if bass else 1.4) if heavy else 1.0)
	var out: float = float(dmg) * ((2.5 * (1.7 if bass else 1.0)) if heavy else 1.0)
	var at: Vector3 = player.global_position
	SFX.play("beat_kick" if heavy else "beat_hat", -9.0 if heavy else -15.0, 1.0)
	_beat_ring(at, r, heavy)
	var reso: bool = WeaponMods.has("speaker", "resonance")
	var dance: bool = heavy and WeaponMods.has("speaker", "dance")
	var n: int = 0
	for cop: Police in _hitter.police_in_radius(at, r):
		var k: float = 1.0
		if reso:
			var m: Dictionary = cop.get_meta("beat_stack", {"n": 0, "t": -9.0}) as Dictionary
			var c: int = mini(int(m["n"]) + 1, 6) if _clock - float(m["t"]) < 1.4 else 0
			cop.set_meta("beat_stack", {"n": c, "t": _clock})
			k = 1.0 + 0.25 * float(c)
			if c >= 6:
				_count("resonance")
		n += 1
		var stun: float = 1.2 if dance else (0.5 if heavy and level >= 3 else 0.0) # 轻拍只掉血，不打断
		_hurt_cop(cop, "speaker", roundi(out * k), _hitter.get_flat_dir(at, cop.global_position), (3.2 if level >= 3 else 1.6) if heavy else 0.25 * kb, stun, "♪" if dance else "", Color(1.0, 0.5, 0.62))
		if dance:
			_count("dance")
	for b: Node3D in _bosses_in(at, r):
		n += 1
		_hurt_boss(b, "speaker", roundi(out), _hitter.get_flat_dir(at, b.global_position))
	if heavy and not echo:
		_count("heavy")
		_hitter.hit_breakables_and_walls_in_radius(at, r * 0.9, roundi(out), roundi(out) if level >= 3 else 1, 1.4)
		FX.add_trauma(0.1)
	elif not echo:
		for v: Variant in get_tree().get_nodes_in_group(&"breakables"):
			if is_instance_valid(v) and v is Breakable and not (v as Breakable).is_broken() and _flat((v as Breakable).global_position, at) <= r and (v as Breakable).mat_type != BreakableMaterials.Type.CAMERA:
				(v as Breakable).take_hit(maxi(1, dmg), _hitter.get_flat_dir(at, (v as Breakable).global_position), (v as Breakable).global_position, false, 0.3, true)
				break
	if n > 0 and WeaponMods.has("speaker", "tempo"):
		_tempo = minf(0.6, _tempo + 0.1)
		_count("tempo")


static var _ring_shader: Shader = null


func _beat_ring(at: Vector3, r: float, heavy: bool) -> void:
	var host: Node3D = _world()
	if host == null:
		return
	if _ring_shader == null:
		_ring_shader = load("res://weapons/beat_ring.gdshader") as Shader
	var m := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(r, r) * 2.2
	m.mesh = pl
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = _ring_shader
	mat.set_shader_parameter("k", 0.0)
	mat.set_shader_parameter("heavy", 1.0 if heavy else 0.0)
	mat.set_shader_parameter("spin", randf() * TAU)
	mat.set_shader_parameter("tint", Color(0.96, 0.24, 0.36) if heavy else Color(1.0, 0.95, 0.86))
	m.material_override = mat
	host.add_child(m)
	m.global_position = at + Vector3(0.0, 0.07, 0.0)
	var dur: float = 0.55 if heavy else 0.34
	var tw: Tween = m.create_tween()
	tw.tween_method(func(k: float) -> void: mat.set_shader_parameter("k", k), 0.0, 1.0, dur).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(m.queue_free)


# === 电蚊拍 ===
func _zap(level: int, evolved: bool, dmg: int, rng: float) -> void:
	var used: Dictionary = {}
	var starts: int = 3 if evolved else 1
	var hops: int = 3 + (2 if level >= 3 else 0) + (3 if WeaponMods.has("swatter", "jumps") else 0)
	var any: bool = false
	for i: int in range(starts):
		var t: Node3D = _nearest(player.global_position, rng, used)
		if t == null:
			break
		any = true
		var from: Vector3 = t.global_position + Vector3(randf_range(-1.0, 1.0), 9.0, -2.0) if evolved else player.global_position + Vector3(0.0, 1.7, 0.0)
		_run_chain(from, t, hops, dmg, level, used, evolved)
	if any:
		SFX.play("electric_hit", -8.0, randf_range(1.0, 1.25))
	else:
		_zap_object(dmg, rng)


func _zap_object(dmg: int, rng: float) -> void:
	# 周围没人就拍最近的家具
	var best: Breakable = null
	var bd: float = rng * 0.6
	for v: Variant in get_tree().get_nodes_in_group(&"breakables"):
		if is_instance_valid(v) and v is Breakable and not (v as Breakable).is_broken() and (v as Breakable).mat_type != BreakableMaterials.Type.CAMERA:
			var d: float = _flat((v as Breakable).global_position, player.global_position)
			if d < bd:
				bd = d
				best = v as Breakable
	if best != null:
		_arc(player.global_position + Vector3(0.0, 1.6, 0.0), best.global_position + Vector3(0.0, 0.5, 0.0))
		best.take_hit(dmg * 2, _hitter.get_flat_dir(player.global_position, best.global_position), best.global_position, false, 0.8, true)


func _run_chain(from: Vector3, first: Node3D, hops: int, dmg: int, level: int, used: Dictionary, sky: bool) -> void:
	var at: Vector3 = from
	var t: Node3D = first
	var power: float = float(dmg)
	var stun: float = 0.8 if WeaponMods.has("swatter", "paralyze") else (0.45 if level >= 5 else 0.12)
	var reach: float = HOP * (1.25 if level >= 3 else 1.0)
	for h: int in range(hops + 1):
		if t == null:
			break
		used[t.get_instance_id()] = true
		var to: Vector3 = t.global_position + Vector3(0.0, 1.0, 0.0)
		_arc(at, to, 2.4 if sky and h == 0 else 1.5)
		if h > 0 and WeaponMods.has("swatter", "net"):
			_wires.append({"a": at, "b": to, "t": 1.5, "tick": 0.0, "arc": 0.12, "dmg": maxi(1, roundi(power * 0.5))})
			_count("net")
		var dir: Vector3 = _hitter.get_flat_dir(at, to, player.get_aim_dir())
		var d: int = maxi(1, roundi(power))
		if t is Police:
			_hurt_cop(t as Police, "swatter", d, dir, 0.3, stun, "", Color.TRANSPARENT, "electric_hit" if h == 0 else "")
			if stun >= 0.8:
				_count("paralyze")
		else:
			_hurt_boss(t, "swatter", d, dir)
		FX.spawn_sparks(to, dir, 6, Color(0.7, 0.9, 1.0))
		_count("hop")
		power *= 0.88
		at = to
		var last: Node3D = t
		t = _nearest(Vector3(at.x, player.global_position.y, at.z), reach, used)
		if t == null and h < hops and not (last is Police):
			# 旁边没人可跳，剩下的电全回到 Boss 身上
			_count("back")
			_arc(at + Vector3(randf_range(-1.6, 1.6), 2.6, 0.0), at, 1.9)
			_hurt_boss(last, "swatter", maxi(1, roundi(power * 0.4 * float(hops - h))), dir)


func _arc(a: Vector3, b: Vector3, width: float = 1.5) -> void:
	bolt(a, b, width)


## 一道电：深蓝描边 + 黄白芯，画在人前面，停两拍再消失
func bolt(a: Vector3, b: Vector3, width: float = 1.0) -> void:
	var host: Node3D = _world()
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if host == null or a.distance_to(b) < 0.05:
		return
	var toward: Vector3 = cam.global_basis.z if cam != null else Vector3.UP
	var side: Vector3 = (b - a).cross(toward).normalized()
	var segs: int = clampi(ceili(a.distance_to(b) / 0.55), 3, 14)
	var pts: Array[Vector3] = [a]
	for i: int in range(1, segs):
		pts.append(a.lerp(b, float(i) / float(segs)) + side * (0.3 if i % 2 == 0 else -0.3) * randf_range(0.35, 1.0))
	pts.append(b)
	var im := ImmediateMesh.new()
	for layer: Array in [[0.15, Color(0.08, 0.16, 0.5), 18], [0.095, Color(0.42, 0.82, 1.0), 19], [0.04, Color(1.0, 1.0, 0.86), 20]]:
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _bolt_mat(layer[1], int(layer[2])))
		for i: int in range(pts.size()):
			var taper: float = 0.45 if i == 0 or i == pts.size() - 1 else 1.0
			var w: Vector3 = side * float(layer[0]) * width * taper
			im.surface_add_vertex(pts[i] - w)
			im.surface_add_vertex(pts[i] + w)
		im.surface_end()
	var m := MeshInstance3D.new()
	m.mesh = im
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(m)
	m.global_transform = Transform3D.IDENTITY
	var tw: Tween = m.create_tween()
	tw.tween_interval(0.1)
	tw.tween_callback(m.hide)
	tw.tween_interval(0.035)
	tw.tween_callback(m.show)
	tw.tween_interval(0.08)
	tw.tween_callback(m.queue_free)


static var _bolt_mats: Dictionary = {}


static func _bolt_mat(col: Color, prio: int) -> StandardMaterial3D:
	if not _bolt_mats.has(prio):
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = col
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.no_depth_test = true
		mat.render_priority = prio
		_bolt_mats[prio] = mat
	return _bolt_mats[prio]


func _step_guard(delta: float) -> void:
	_guard_cd = maxf(0.0, _guard_cd - delta)
	if _guard_cd > 0.0 or not WeaponMods.has("swatter", "guard"):
		return
	for v: Variant in get_tree().get_nodes_in_group(&"projectiles"):
		if not is_instance_valid(v) or not (v is Node3D) or not (v as Node).has_method("parry") or bool((v as Node).call("is_parried")):
			continue
		var pr: Node3D = v as Node3D
		if _flat(pr.global_position, player.global_position) > 2.6 or absf(pr.global_position.y - player.global_position.y - 1.0) > 1.9:
			continue
		_guard_cd = 0.7
		_count("guard")
		var t: Node3D = _nearest(player.global_position, 12.0)
		var aim: Vector3 = t.global_position if t != null else player.global_position + player.get_aim_dir() * 6.0
		_arc(player.global_position + Vector3(0.0, 1.6, 0.0), pr.global_position)
		FX.spawn_sparks(pr.global_position, Vector3.UP, 12, Color(0.7, 0.9, 1.0))
		FX.spawn_popup(pr.global_position + Vector3(0.0, 0.5, 0.0), "拍回去！", false, Color(0.62, 0.86, 1.0))
		SFX.play("parry_clang", -3.0, 1.35)
		pr.call("parry", _hitter.get_flat_dir(player.global_position, aim, player.get_aim_dir()), aim, false, player)
		return


func _step_wires(delta: float) -> void:
	for i: int in range(_wires.size() - 1, -1, -1):
		var w: Dictionary = _wires[i]
		w["t"] = float(w["t"]) - delta
		if float(w["t"]) <= 0.0:
			_wires.remove_at(i)
			continue
		w["arc"] = float(w["arc"]) - delta
		if float(w["arc"]) <= 0.0:
			w["arc"] = 0.17
			_arc(w["a"], w["b"], 0.8)
		w["tick"] = float(w["tick"]) - delta
		if float(w["tick"]) > 0.0:
			continue
		w["tick"] = 0.4
		var a := Vector2((w["a"] as Vector3).x, (w["a"] as Vector3).z)
		var b := Vector2((w["b"] as Vector3).x, (w["b"] as Vector3).z)
		for cop: Police in _hitter.police_in_radius(((w["a"] as Vector3) + (w["b"] as Vector3)) * 0.5, a.distance_to(b) * 0.5 + 0.8):
			var c := Vector2(cop.global_position.x, cop.global_position.z)
			if c.distance_to(Geometry2D.get_closest_point_to_segment(c, a, b)) <= 0.7:
				_hurt_cop(cop, "swatter", int(w["dmg"]), _hitter.get_flat_dir(w["a"], cop.global_position), 0.1, 0.2)
				_count("net_hit")


# === 地上的水渍和火 ===
var _said: Dictionary = {} # 每个词上次冒出来的时间
static var _zone_shader: Shader = null


func _add_zone(kind: String, at: Vector3, r: float, life: float, dmg: int, wid: String) -> void:
	var host: Node3D = _world()
	if host == null:
		return
	var same: int = 0
	for i: int in range(_zones.size() - 1, -1, -1):
		if String(_zones[i]["kind"]) == kind:
			same += 1
			if same >= 12:
				_drop(_zones[i]["node"])
				_zones.remove_at(i)
	var m := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(r, r) * 2.4
	m.mesh = pl
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _zone_shader == null:
		_zone_shader = load("res://weapons/ground_zone.gdshader") as Shader
	var mat := ShaderMaterial.new()
	mat.shader = _zone_shader
	mat.set_shader_parameter("fire", 1.0 if kind == "fire" else 0.0)
	mat.set_shader_parameter("seed", randf() * 50.0)
	mat.set_shader_parameter("life", 1.0)
	m.material_override = mat
	host.add_child(m)
	m.global_position = at + Vector3(0.0, 0.05, 0.0)
	_zones.append({"kind": kind, "node": m, "pos": at, "r": r, "t": life, "life": life, "tick": 0.0, "dmg": dmg, "wid": wid, "seen": {}})


func _step_zones(delta: float) -> void:
	for i: int in range(_zones.size() - 1, -1, -1):
		var z: Dictionary = _zones[i]
		z["t"] = float(z["t"]) - delta
		if float(z["t"]) <= 0.0 or not is_instance_valid(z["node"]):
			_drop(z["node"])
			_zones.remove_at(i)
			continue
		var fire: bool = String(z["kind"]) == "fire"
		if float(z["t"]) < 0.5:
			((z["node"] as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("life", float(z["t"]) * 0.5)
		z["tick"] = float(z["tick"]) - delta
		if float(z["tick"]) > 0.0:
			continue
		z["tick"] = 0.5 if fire else 0.2
		var at: Vector3 = z["pos"]
		if fire:
			_hurt_area(at, float(z["r"]), String(z["wid"]), int(z["dmg"]), 0.0, 0.0)
			var a: float = randf() * TAU
			FX.spawn_fire_puff(at + Vector3(cos(a), 0.0, sin(a)) * randf() * float(z["r"]) * 0.8 + Vector3(0.0, 0.3, 0.0), 0.8)
			continue
		for cop: Police in _hitter.police_in_radius(at, float(z["r"])):
			if (z["seen"] as Dictionary).has(cop.get_instance_id()) or _clock - float(cop.get_meta("wet_t", -9.0)) < 2.2:
				continue
			(z["seen"] as Dictionary)[cop.get_instance_id()] = true
			cop.set_meta("wet_t", _clock)
			_count("wet")
			_hurt_cop(cop, String(z["wid"]), maxi(1, int(z["dmg"]) / 2), _hitter.get_flat_dir(player.global_position, cop.global_position), 1.8, 0.9, "打滑", Color(0.5, 0.8, 1.0))


# === 给老武器岔路用的 ===
func fire_pool(at: Vector3, r: float, dmg: int, wid: String) -> void:
	_count("napalm")
	_add_zone("fire", Vector3(at.x, player.global_position.y, at.z), r, 3.0, dmg, wid)


func aftershock(at: Vector3, dmg: int, wall_mult: float, evolved: bool) -> void:
	_after(0.5, func() -> void:
		_count("aftershock")
		FX.spawn_p5_slam(at, 2.6, evolved)
		FX.spawn_dust(at, Vector3.UP, 12, Palette.RUBBLE_DUST, Vector3(1.2, 0.2, 1.2))
		FX.add_trauma(0.28)
		SFX.play("sledge_slam", -4.0, 0.88)
		_hurt_area(at, 2.6, "sledgehammer", dmg, 1.6, 0.6, "余震 %d" % dmg, Palette.RUBBLE_DUST, roundi(float(dmg) * wall_mult)))


func fish_rain(at: Vector3, dmg: int) -> void:
	var host: Node3D = _world()
	if host == null:
		return
	_count("fish_rain")
	var skip: Dictionary = {}
	for i: int in range(3):
		var t: Node3D = _nearest(at, 6.0, skip)
		var to: Vector3 = at + Vector3(randf_range(-2.0, 2.0), 0.0, randf_range(-2.0, 2.0))
		if t != null:
			skip[t.get_instance_id()] = true
			to = t.global_position
		var s: Sprite3D = _sprite("res://ui/kit/weapons/fish.png", 1.5)
		host.add_child(s)
		s.global_position = to + Vector3(0.0, 9.0, 0.0)
		var tw: Tween = s.create_tween()
		tw.tween_interval(0.12 * float(i))
		tw.tween_property(s, "global_position", to + Vector3(0.0, 0.5, 0.0), 0.3).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_callback(func() -> void:
			if is_instance_valid(self) and is_instance_valid(player):
				_hurt_area(to, 1.5, "fish", dmg, 2.0, 0.8, "下鱼 %d" % dmg, Palette.WEAPON_EVOLVED_GOLD, dmg)
				FX.spawn_landing_ring(to, 1.5)
				SFX.play("fish_slap", -2.0, 0.85))
		tw.tween_interval(0.25)
		tw.tween_callback(s.queue_free)
