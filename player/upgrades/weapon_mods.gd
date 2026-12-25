class_name WeaponMods
extends Node

# 武器岔路词条的运行时，挂在玩家身上。四种新武器自己的岔路在 weapons/gadget_weapons.gd。
# 警察挨打统一走 Police.take_weapon_hit → on_police_hit；Boss 走 on_boss_hit；爆炸走 on_blast。
# _busy 期间（连锁、回响、撞墙爆、飞砖造成的伤害）不再触发任何词条，避免无限循环。

static var current: WeaponMods = null

var player: Player = null
var stats: Dictionary = {} # 词条 -> 触发次数（测试和展示用）
var _busy: bool = false
var _hitter: SkillBase = null
var _clock: float = 0.0
var _last_attack: Dictionary = {} # 武器 -> 上次攻击时间
var _attack_n: Dictionary = {} # 武器 -> 攻击次数
var _echo_on: Dictionary = {} # 武器 -> 这一击是否要回响
var _frenzy: Dictionary = {} # 武器 -> {n, t}
var _chain_t: Dictionary = {} # 武器 -> 上次电弧时间
var _kills: int = 0
var _echo_queue: Array[Dictionary] = []
var _flying: Array[Dictionary] = []
var _gong: int = 0 # 平底锅开锣：敲中几下了
var _counter: bool = false # 平底锅还手：弹回过子弹
var _fish_dry: int = 0 # 咸鱼保底：多少下没出 100
var _dust_t: float = -9.0
var _drag_t: Dictionary = {} # 电锯咬住：人 -> 上次拽的时间


func setup(p_player: Player) -> void:
	player = p_player
	current = self
	_hitter = SkillBase.new()
	_hitter.name = "Hitter"
	_hitter.player = p_player
	_hitter.skill_id = "upt"
	add_child(_hitter)
	if RunState.build != null and not RunState.build.weapons_changed.is_connected(_on_weapons_changed):
		RunState.build.weapons_changed.connect(_on_weapons_changed)


func _exit_tree() -> void:
	if current == self:
		current = null


static func has(weapon_id: String, mod: String) -> bool:
	if RunState.build == null:
		return false
	return (RunState.build.get_weapon_entry(weapon_id).get("mods", []) as Array).has(mod)


func reset() -> void:
	stats.clear()
	_last_attack.clear()
	_attack_n.clear()
	_echo_on.clear()
	_frenzy.clear()
	_chain_t.clear()
	_echo_queue.clear()
	_flying.clear()
	_kills = 0
	_gong = 0
	_counter = false
	_fish_dry = 0
	_drag_t.clear()


func _on_weapons_changed() -> void:
	# 重开后武器回到初始状态，计数一起清零
	if RunState.build != null and RunState.build.weapon_history.size() <= 1 and int(RunState.build.get_weapon_entry("bat").get("level", 1)) == 1:
		reset()


func _count(mod: String) -> void:
	stats[mod] = int(stats.get(mod, 0)) + 1


# === 攻击开始：返回 {mult 伤害倍率, cd 冷却倍率} ===
func begin_attack(weapon_id: String) -> Dictionary:
	var out: Dictionary = {"mult": 1.0, "cd": 1.0}
	var n: int = int(_attack_n.get(weapon_id, 0)) + 1
	_attack_n[weapon_id] = n
	_echo_on[weapon_id] = has(weapon_id, "echo") and n % Tuning.UPT_ECHO_EVERY == 0
	if has(weapon_id, "charge") and _clock - float(_last_attack.get(weapon_id, -9.0)) >= Tuning.UPT_CHARGE_SEC:
		out["mult"] = Tuning.UPT_CHARGE_MULT
		_count("charge")
		FX.spawn_popup(player.global_position + Vector3(0.0, 2.2, 0.0), "蓄势一击！", false, Palette.WEAPON_EVOLVED_GOLD)
		FX.add_camera_push(player.get_aim_dir(), 0.5)
	if _counter and has(weapon_id, "counter"):
		_counter = false
		out["mult"] = float(out["mult"]) * Tuning.WTYPE_COUNTER_MULT
		_count("counter")
		FX.spawn_popup(player.global_position + Vector3(0.0, 2.2, 0.0), "还手！", false, Palette.PARRY_GOLD)
	_last_attack[weapon_id] = _clock
	if has(weapon_id, "frenzy"):
		out["cd"] = 1.0 / (1.0 + Tuning.UPT_FRENZY_STEP * float(get_frenzy(weapon_id)))
	return out


func is_charged(weapon_id: String) -> bool:
	return has(weapon_id, "charge") and _clock - float(_last_attack.get(weapon_id, -9.0)) >= Tuning.UPT_CHARGE_SEC


func get_frenzy(weapon_id: String) -> int:
	var f: Dictionary = _frenzy.get(weapon_id, {}) as Dictionary
	return int(f["n"]) if not f.is_empty() and _clock - float(f["t"]) <= Tuning.UPT_FRENZY_SEC else 0


func on_parry(weapon_id: String) -> void:
	if has(weapon_id, "counter"):
		_counter = true


## 咸鱼这一下要不要保底出 100
func fish_pity(rolled: bool) -> bool:
	_fish_dry = 0 if rolled else _fish_dry + 1
	if not rolled and has("fish", "pity") and _fish_dry >= Tuning.WTYPE_FISH_PITY:
		_fish_dry = 0
		_count("pity")
		return true
	return rolled


## 电锯锯东西时往前崩木屑
func sawdust(dir: Vector3, dmg: int) -> void:
	if not has("chainsaw", "sawdust") or _clock - _dust_t < Tuning.WTYPE_SAWDUST_CD:
		return
	_dust_t = _clock
	_count("sawdust")
	var at: Vector3 = player.global_position
	for i: int in range(5):
		var fly: Vector3 = dir.rotated(Vector3.UP, deg_to_rad(randf_range(-26.0, 26.0)))
		FX.spawn_debris(at + dir * 0.9 + Vector3(0.0, randf_range(0.6, 1.2), 0.0), Debris3D.Kind.WOOD_PLANK, Vector3(0.3, 0.05, 0.06), Color(0.82, 0.6, 0.34), fly * randf_range(11.0, 16.0) + Vector3.UP * 1.6, Vector3(randf_range(-9.0, 9.0), randf_range(-9.0, 9.0), 0.0))
	_busy = true
	for cop: Police in _hitter.police_in_radius(at, Tuning.WTYPE_SAWDUST_RANGE):
		var to: Vector3 = _hitter.get_flat_dir(at, cop.global_position)
		if dir.angle_to(to) <= deg_to_rad(30.0):
			cop.take_weapon_hit(to, at, dmg, 0.6, 4.0, 0.25, "chainsaw", false, "", "木屑 %d" % dmg, Color(0.9, 0.7, 0.42), true, true)
	_busy = false


# === 命中前：碎甲、贴脸加成 ===
func modify_police_damage(cop: Police, weapon_id: String, damage: int) -> int:
	if not _busy and has(weapon_id, "point_blank") and cop.global_position.distance_to(player.global_position) <= Tuning.WTYPE_CLOSE_RANGE:
		_count("point_blank")
		return maxi(damage + 1, roundi(float(damage) * Tuning.WTYPE_CLOSE_MULT))
	if _busy or not has(weapon_id, "crack"):
		return damage
	if cop.shield_down > 0.0:
		_count("crack")
		return maxi(damage + 1, roundi(float(damage) * Tuning.UPT_CRACK_BONUS))
	return damage


# === 命中后 ===
func on_police_hit(cop: Police, weapon_id: String, dealt: int, dir: Vector3) -> void:
	if _busy or dealt <= 0 or RunState.build == null:
		return
	var mods: Array = RunState.build.get_weapon_entry(weapon_id).get("mods", []) as Array
	if mods.is_empty():
		return
	var dead: bool = cop.is_dead()
	_busy = true
	if mods.has("frenzy"):
		_add_frenzy(weapon_id)
	if mods.has("chain"):
		_do_chain(cop.global_position, cop.get_instance_id(), weapon_id, dealt)
	if mods.has("leech") and dead:
		_kills += 1
		if _kills >= Tuning.UPT_LEECH_KILLS:
			_kills = 0
			_count("leech")
			player.heal(Tuning.UPT_LEECH_HEAL)
			FX.spawn_popup(player.global_position + Vector3(0.0, 2.1, 0.0), "吸血 +%d" % Tuning.UPT_LEECH_HEAL, false, Palette.WEAPON_BLEED_RED)
			FX.spawn_sparks(player.global_position + Vector3(0.0, 1.0, 0.0), Vector3.UP, 12, Palette.WEAPON_BLEED_RED)
	if mods.has("gong"):
		_ring_gong(weapon_id, dealt)
	if not dead:
		if mods.has("drag"):
			_drag(cop)
		if mods.has("bleed"):
			_add_bleed(cop, weapon_id, dealt, dir)
		if mods.has("burn"):
			_ignite(cop, weapon_id, dealt)
		if bool(_echo_on.get(weapon_id, false)):
			_echo_queue.append({"node": cop, "wid": weapon_id, "dmg": dealt, "dir": dir, "t": Tuning.UPT_ECHO_DELAY})
	_busy = false
	if mods.has("wall_boom"):
		track_flying(cop, weapon_id, dealt, dir)


func on_boss_hit(boss: Node3D, weapon_id: String, dealt: int, dir: Vector3) -> void:
	if is_instance_valid(ArcanaRuntime.current):
		ArcanaRuntime.current.on_boss_hit(boss, weapon_id, dealt, dir)
	if _busy or dealt <= 0 or RunState.build == null or not is_instance_valid(boss):
		return
	var mods: Array = RunState.build.get_weapon_entry(weapon_id).get("mods", []) as Array
	if mods.is_empty():
		return
	_busy = true
	if mods.has("frenzy"):
		_add_frenzy(weapon_id)
	if mods.has("chain"):
		_do_chain(boss.global_position, boss.get_instance_id(), weapon_id, dealt)
	var ratio: float = 0.0
	for m: String in ["bleed", "burn"]:
		if mods.has(m):
			ratio += Tuning.UPT_BOSS_DOT_RATIO
			_count(m)
	if bool(_echo_on.get(weapon_id, false)):
		ratio += Tuning.UPT_ECHO_RATIO
		_count("echo")
	if mods.has("point_blank") and boss.global_position.distance_to(player.global_position) <= Tuning.WTYPE_CLOSE_RANGE + 1.2:
		ratio += Tuning.WTYPE_CLOSE_MULT - 1.0
	if mods.has("gong"):
		_ring_gong(weapon_id, dealt)
		if _gong == 0:
			ratio += 1.0
	# 小数部分按概率进位，低伤武器也能吃到加成
	var raw: float = float(dealt) * ratio
	var extra: int = floori(raw) + int(randf() < raw - floorf(raw))
	if extra > 0:
		var d: int = _hitter.hit_single_boss(boss, dir, extra, "词条追伤")
		if d > 0:
			RunState.build.record_weapon_damage(weapon_id, d)
	_busy = false


func on_blast(origin: Vector3, radius: float, weapon_id: String, dmg: int, walls_broken: bool) -> void:
	# 火箭筒的伤害走爆炸系统，在这里补上词条
	if _busy:
		return
	for cop: Police in _hitter.police_in_radius(origin, radius):
		var d: Vector3 = _hitter.get_flat_dir(origin, cop.global_position)
		if has(weapon_id, "burn"):
			_ignite(cop, weapon_id, maxi(dmg, 4))
		if has(weapon_id, "wall_boom"):
			track_flying(cop, weapon_id, maxi(dmg, 4), d)
	if walls_broken and has(weapon_id, "demolish"):
		on_wall_broken(weapon_id, origin, Vector3.ZERO)
	if has(weapon_id, "napalm") and is_instance_valid(GadgetWeapons.current):
		GadgetWeapons.current.fire_pool(origin, radius * 0.75, maxi(2, dmg / 3), weapon_id)


# --- 开锣 ---
func _ring_gong(weapon_id: String, dealt: int) -> void:
	_gong += 1
	if _gong < Tuning.WTYPE_GONG_EVERY:
		return
	_gong = 0
	_count("gong")
	var at: Vector3 = player.global_position
	SFX.play("pan_clang", 1.0, 0.72)
	FX.spawn_landing_ring(at, Tuning.WTYPE_GONG_RADIUS)
	FX.spawn_popup(at + Vector3(0.0, 2.3, 0.0), "铛——！", true, Palette.WEAPON_EVOLVED_GOLD)
	FX.add_trauma(0.3)
	for near: Police in _hitter.police_in_radius(at, Tuning.WTYPE_GONG_RADIUS):
		near.take_weapon_hit(_hitter.get_flat_dir(at, near.global_position), at, maxi(1, dealt), 3.0, 12.0, 1.0, weapon_id, false, "", "", Color.TRANSPARENT, true, true)


# --- 咬住 ---
func _drag(cop: Police) -> void:
	var id: int = cop.get_instance_id()
	if _clock - float(_drag_t.get(id, -9.0)) < 0.45:
		return
	_drag_t[id] = _clock
	_count("drag")
	cop.pull_towards(player.global_position + player.get_aim_dir() * 0.4, 9.0)


func _add_frenzy(weapon_id: String) -> void:
	var n: int = mini(get_frenzy(weapon_id) + 1, Tuning.UPT_FRENZY_MAX)
	_frenzy[weapon_id] = {"n": n, "t": _clock}
	_count("frenzy")
	if n >= 5 and player._char_sprite != null and n % 2 == 1:
		var tex: ImageTexture = player._char_sprite.capture_ghost_texture()
		if tex != null:
			FX.spawn_dash_ghost(player._char_sprite.get_sprite_world_position(), tex, player._char_sprite.get_sprite_pixel_size(), Color(1.0, 0.3, 0.2), 0.4, 0.16, 1.2)


# --- 连锁 ---
func _do_chain(from: Vector3, skip_id: int, weapon_id: String, dealt: int) -> void:
	if _clock - float(_chain_t.get(weapon_id, -9.0)) < Tuning.UPT_CHAIN_CD:
		return
	var seen: Dictionary = {skip_id: true}
	var at: Vector3 = from
	for _i: int in range(Tuning.UPT_CHAIN_COUNT):
		var next: Police = null
		var best: float = Tuning.UPT_CHAIN_RANGE
		for cop: Police in _hitter.police_in_radius(at, Tuning.UPT_CHAIN_RANGE):
			var d: float = cop.global_position.distance_to(at)
			if not seen.has(cop.get_instance_id()) and d <= best:
				best = d
				next = cop
		if next == null:
			break
		seen[next.get_instance_id()] = true
		var to: Vector3 = next.global_position
		_spawn_arc(at + Vector3(0.0, 1.0, 0.0), to + Vector3(0.0, 1.0, 0.0))
		next.take_weapon_hit(_hitter.get_flat_dir(at, to), player.global_position, maxi(1, roundi(float(dealt) * Tuning.UPT_CHAIN_RATIO)), 0.4, 4.0, 0.2, weapon_id, false, "electric_hit", "", Color.TRANSPARENT, true, true)
		at = to
		_chain_t[weapon_id] = _clock
		_count("chain")


func _spawn_arc(a: Vector3, b: Vector3) -> void:
	spawn_arc(a, b, 1.0)


func spawn_arc(a: Vector3, b: Vector3, width: float) -> void:
	if is_instance_valid(GadgetWeapons.current):
		GadgetWeapons.current.bolt(a, b, width)


# --- 流血 ---
func _add_bleed(cop: Police, weapon_id: String, dealt: int, dir: Vector3) -> void:
	var info: Dictionary = cop.get_meta("upt_bleed", {"n": 0, "t": -9.0}) as Dictionary
	if _clock - float(info["t"]) < Tuning.UPT_BLEED_GAP:
		return
	var n: int = (int(info["n"]) if _clock - float(info["t"]) <= Tuning.UPT_BLEED_SEC else 0) + 1
	var tick: int = maxi(1, roundi(float(dealt) * Tuning.UPT_BLEED_RATIO))
	_count("bleed")
	if n >= Tuning.UPT_BLEED_STACKS:
		cop.set_meta("upt_bleed", {"n": 0, "t": _clock})
		cop._bleed_timer = 0.0
		cop._bleed_dmg = 0
		var burst: int = maxi(2, roundi(float(tick * n) * Tuning.UPT_BLEED_BURST))
		_count("bleed_burst")
		FX.spawn_sparks(cop.global_position + Vector3(0.0, 1.0, 0.0), dir, 22, Palette.WEAPON_BLEED_RED)
		cop.take_weapon_hit(dir, player.global_position, burst, 0.6, 5.0, 0.3, weapon_id, false, "", "放血 %d" % burst, Palette.WEAPON_BLEED_RED, true, true)
		return
	cop.set_meta("upt_bleed", {"n": n, "t": _clock})
	cop.apply_bleed(tick * n, Tuning.UPT_BLEED_SEC, weapon_id)


# --- 燃烧 ---
func _ignite(cop: Police, weapon_id: String, dealt: int) -> void:
	var tick: int = maxi(1, roundi(float(dealt) * Tuning.UPT_BURN_RATIO))
	cop.apply_burn(tick, Tuning.UPT_BURN_SEC, false, true, weapon_id)
	_count("burn")
	for near: Police in _hitter.police_in_radius(cop.global_position, Tuning.UPT_BURN_SPREAD):
		if near != cop and near._burn_timer <= 0.0:
			near.apply_burn(tick, Tuning.UPT_BURN_SEC, false, true, weapon_id)
			_count("burn_spread")
			break


# --- 拆迁 ---
func on_wall_broken(weapon_id: String, pos: Vector3, dir: Vector3) -> void:
	if _busy or not has(weapon_id, "demolish"):
		return
	_busy = true
	_count("demolish")
	var ring: bool = dir.length_squared() < 0.01
	var dmg: int = RunState.build.compute_attack_damage(Tuning.UPT_DEMO_DMG)
	for i: int in range(7):
		var fly: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * float(i) / 7.0) if ring else dir.rotated(Vector3.UP, deg_to_rad(randf_range(-30.0, 30.0)))
		FX.spawn_debris(pos + Vector3(0.0, randf_range(0.5, 1.4), 0.0), Debris3D.Kind.BRICK, Vector3(0.26, 0.15, 0.18), Palette.WALL_BRICK, fly * randf_range(10.0, 15.0) + Vector3.UP * 2.0, Vector3(randf_range(-9.0, 9.0), randf_range(-9.0, 9.0), randf_range(-9.0, 9.0)))
	for cop: Police in _hitter.police_in_radius(pos, Tuning.UPT_DEMO_RANGE):
		var to: Vector3 = _hitter.get_flat_dir(pos, cop.global_position)
		if ring or dir.angle_to(to) <= deg_to_rad(Tuning.UPT_DEMO_HALF_DEG):
			cop.take_weapon_hit(to, pos, dmg, 2.0, 8.0, 0.6, weapon_id, false, "", "飞砖 %d" % dmg, Palette.WALL_BRICK, true, true)
			_count("demolish_hit")
	_busy = false


# --- 撞墙爆 ---
func track_flying(cop: Police, weapon_id: String, dealt: int, dir: Vector3) -> void:
	for f: Dictionary in _flying:
		if f["node"] == cop:
			f["t"] = Tuning.UPT_WALLBOOM_TRACK
			f["dmg"] = maxi(int(f["dmg"]), dealt)
			f["dir"] = dir
			return
	_flying.append({"node": cop, "wid": weapon_id, "dmg": dealt, "dir": dir, "t": Tuning.UPT_WALLBOOM_TRACK})


func _step_flying(delta: float) -> void:
	for i: int in range(_flying.size() - 1, -1, -1):
		var f: Dictionary = _flying[i]
		f["t"] = float(f["t"]) - delta
		var node: Variant = f["node"]
		if float(f["t"]) <= 0.0 or not is_instance_valid(node):
			_flying.remove_at(i)
			continue
		var cop: Police = node as Police
		var from: Vector3 = cop.global_position + Vector3(0.0, 0.9, 0.0)
		var q := PhysicsRayQueryParameters3D.create(from, from + (f["dir"] as Vector3) * 0.85, 1)
		q.exclude = [cop.get_rid(), player.get_rid()]
		var hit: Dictionary = cop.get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty() or absf((hit["normal"] as Vector3).y) > 0.6:
			continue
		_flying.remove_at(i)
		_wall_boom(cop, f, hit)


func _wall_boom(cop: Police, f: Dictionary, hit: Dictionary) -> void:
	_busy = true
	_count("wall_boom")
	var wid: String = String(f["wid"])
	var pos: Vector3 = hit["position"] as Vector3
	var ground := Vector3(pos.x, cop.global_position.y, pos.z)
	var dmg: int = maxi(Tuning.UPT_WALLBOOM_MIN, roundi(float(f["dmg"]) * Tuning.UPT_WALLBOOM_RATIO))
	_spawn_body_print(pos, hit["normal"] as Vector3, hit["collider"] as Object)
	for near: Police in _hitter.police_in_radius(ground, Tuning.UPT_WALLBOOM_RADIUS):
		near.take_weapon_hit(_hitter.get_flat_dir(ground, near.global_position, hit["normal"] as Vector3), pos, dmg, 1.4, 7.0, 0.7, wid, false, "", "撞墙 %d" % dmg if near == cop else "", Palette.EXPLOSION_FIRE, true, true)
	_hitter.hit_all_bosses_in_radius(ground, Tuning.UPT_WALLBOOM_RADIUS, dmg, "撞墙爆")
	_hitter.hit_breakables_and_walls_in_radius(ground, 1.6, maxi(3, dmg), maxi(3, dmg), 2.4)
	SFX.play("sledge_slam", -3.0, 1.15)
	FX.add_trauma(0.32)
	FX.spawn_p5_slam(ground, 1.8, false)
	FX.spawn_dust(pos, hit["normal"] as Vector3, 14, Palette.RUBBLE_DUST, Vector3(0.6, 0.7, 0.6))
	_busy = false


static var _print_tex: ImageTexture = null


static func _get_print_texture() -> ImageTexture:
	# 墙上的人形坑：头、身体、张开的手脚
	if _print_tex != null:
		return _print_tex
	var img := Image.create(48, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color.TRANSPARENT)
	var bones: Array = [[Vector2(24, 22), Vector2(24, 40), 8.0], [Vector2(20, 24), Vector2(6, 10), 4.0], [Vector2(28, 24), Vector2(42, 10), 4.0], [Vector2(21, 42), Vector2(11, 60), 4.6], [Vector2(27, 42), Vector2(37, 60), 4.6]]
	for y: int in range(64):
		for x: int in range(48):
			var p := Vector2(x, y)
			var d: float = p.distance_to(Vector2(24, 10)) - 7.0
			for b: Array in bones:
				d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, b[0], b[1])) - float(b[2]))
			if d <= 0.0:
				img.set_pixel(x, y, Color(0.09, 0.07, 0.07, 0.92))
			elif d <= 1.6:
				img.set_pixel(x, y, Color(0.62, 0.56, 0.5, 0.75))
	_print_tex = ImageTexture.create_from_image(img)
	return _print_tex


func _spawn_body_print(pos: Vector3, normal: Vector3, collider: Object) -> void:
	if not (collider is Node3D) or not (collider as Node3D).is_in_group(&"wall_panels"):
		return
	var mi := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.25, 1.66)
	mi.mesh = quad
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _get_print_texture()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mi.material_override = mat
	(collider as Node3D).add_child(mi) # 墙没了坑也跟着没
	mi.global_position = pos + normal * 0.03
	mi.look_at(mi.global_position - normal, Vector3.UP)
	var tw: Tween = mi.create_tween()
	tw.tween_interval(6.0)
	tw.tween_property(mat, "albedo_color:a", 0.0, 1.0)
	tw.tween_callback(mi.queue_free)


# === 每帧 ===
func _physics_process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	_clock += delta
	if RunState.run_ended or not is_instance_valid(player):
		return
	if not _flying.is_empty():
		_step_flying(delta)
	for i: int in range(_echo_queue.size() - 1, -1, -1):
		var e: Dictionary = _echo_queue[i]
		e["t"] = float(e["t"]) - delta
		if float(e["t"]) > 0.0:
			continue
		_echo_queue.remove_at(i)
		var node: Variant = e["node"]
		if not is_instance_valid(node) or (node as Police).is_dead():
			continue
		var cop: Police = node as Police
		var dmg: int = maxi(1, roundi(float(e["dmg"]) * Tuning.UPT_ECHO_RATIO))
		_busy = true
		_count("echo")
		cop.take_weapon_hit(e["dir"] as Vector3, player.global_position, dmg, 0.8, 5.0, 0.15, String(e["wid"]), false, "", "回响 %d" % dmg, Color(0.75, 0.88, 1.0), true, true)
		FX.spawn_p5_hit(cop.global_position + Vector3(0.0, 1.05, 0.0), false, false)
		_busy = false
