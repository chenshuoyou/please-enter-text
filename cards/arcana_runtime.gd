class_name ArcanaRuntime
extends Node

# 12 张塔罗牌的被动效果，挂在玩家身上。点数和阶在 BuildState，数值在 Tuning 的 ARC_ 段，画面在 ArcanaFX。
# 挂钩：警察挨打 on_police_hit、Boss 挨打 on_boss_hit、墙板碎 on_wall_broken、塌楼 on_building_collapsed、
#       爆炸 FX.explosion_occurred、近战起手 begin_melee、受伤 try_absorb / player_hurt、炸弹跳落地。
# _busy 期间（塔罗自己造成的伤害）不再触发任何塔罗效果，避免无限循环。

signal card_triggered(arcana_id: int)

const WHEEL_KINDS: Array[String] = ["frenzy", "crit", "cash", "heal"]
const WHEEL_NAMES: Dictionary = {"frenzy": "狂暴攻速", "crit": "招招暴击", "cash": "钱雨", "heal": "回血"}

static var current: ArcanaRuntime = null

var player: Player = null
var stats: Dictionary = {} # 效果名 -> 触发次数（测试和展示用）
var _hitter: SkillBase = null
var _busy: bool = false
var _icon_t: Dictionary = {} # 牌 -> 上次头顶图标时间
var _icon_slot: int = 0
var _clock: float = 0.0

var _magic_t: float = 0.0
var _flying_props: Array[Dictionary] = []
var _run_t: float = 0.0
var _run_break: float = 0.0
var charging: bool = false
var _charge_hit: Dictionary = {}
var _charge_fx: float = 0.0
var _fire_from: Vector3 = Vector3.ZERO
var _boom_queue: Array[Dictionary] = []
var _knocked: Array[Dictionary] = []
var _knock_count: int = 0
var _idle_t: float = 0.0
var _hide_left: float = 0.0 # >0 是限时隐身（击杀触发）
var hidden: bool = false
var _wheel_t: float = 0.0
var wheel_on: Dictionary = {} # 效果 -> 剩余秒
var _wheel_tick: float = 0.0
var ledger: int = 0
var _exec_n: int = 0
var _exec_t: float = -99.0
var _sickles: Array[Dictionary] = []
var walls: int = 0
var _bolts: int = 0
var _bolt_gap: float = 0.0
var _storm_left: float = 0.0
var _sun_mesh: MeshInstance3D = null
var _sun_t: float = 0.0
var _flare_t: float = 0.0
var _judges: Array[Dictionary] = []
var world_active: bool = false
var _world_end_msec: int = 0
var _world_cd: float = 0.0
var _world_snap: Array[Dictionary] = []
var _world_layer: CanvasLayer = null
var _world_mat: ShaderMaterial = null
var _air_bomb_used: bool = false
var _assassin_t: float = 0.0 # 暗杀名单：隐身第一击的判定窗口
var _lions_due: Array[float] = [] # 百兽之王：时间放慢时排队的狮子（真实毫秒）


func setup(p_player: Player) -> void:
	player = p_player
	current = self
	_hitter = SkillBase.new()
	_hitter.name = "Hitter"
	_hitter.player = p_player
	_hitter.skill_id = "arcana"
	add_child(_hitter)
	player.bomb_jump_landed.connect(_on_bomb_landed)
	player.player_damaged_by.connect(_on_player_damaged)
	player.player_hurt.connect(_on_player_hurt)
	player.bomb_thrown.connect(func(_b: Node3D) -> void: _break_stealth())
	player.bomb_dropped.connect(func(_b: Node3D) -> void: _break_stealth())
	player.get_skill_runner().skill_cast_started.connect(func(_i: int, _s: String, _d: Dictionary) -> void: _break_stealth())
	FX.explosion_occurred.connect(_on_explosion)


func _exit_tree() -> void:
	_end_world(false)
	Investigation.player_hidden = false
	if current == self:
		current = null


func reset() -> void:
	# 重开：全部归零，画面也撤掉
	stats.clear()
	_icon_t.clear()
	_release_props()
	for s: Dictionary in _sickles:
		if is_instance_valid(s["node"]):
			(s["node"] as Node).queue_free()
	_sickles.clear()
	_judges.clear()
	_boom_queue.clear()
	_knocked.clear()
	_charge_hit.clear()
	wheel_on.clear()
	_magic_t = 0.0
	_run_t = 0.0
	charging = false
	_knock_count = 0
	_idle_t = 0.0
	_hide_left = 0.0
	_set_hidden(false)
	_wheel_t = 0.0
	ledger = 0
	_exec_n = 0
	walls = 0
	_bolts = 0
	_storm_left = 0.0
	_flare_t = 0.0
	_world_cd = 0.0
	_air_bomb_used = false
	_assassin_t = 0.0
	_lions_due.clear()
	_end_world(false)
	if is_instance_valid(_sun_mesh):
		_sun_mesh.queue_free()
	_sun_mesh = null


# === 小工具 ===

func tier(id: int) -> int:
	return RunState.build.get_arcana_tier(id) if RunState.build != null else 0


## 这张牌的搭档齐了没有
func duo(id: int) -> bool:
	return RunState.build != null and RunState.build.has_duo(ArcanaDefs.pair_of(id))


func power(id: int) -> float:
	return RunState.build.get_arcana_power(id) if RunState.build != null else 1.0


func dmg(base: int, id: int) -> int:
	var lv: float = 1.0 + Tuning.ARC_LEVEL_SCALE * float(Investigation.wanted_level - 1)
	return maxi(1, RunState.build.compute_attack_damage(maxi(1, roundi(float(base) * power(id) * lv))))


static func attack_speed_mult() -> float:
	return Tuning.ARC_WHEEL_ASPD if is_instance_valid(current) and current.wheel_on.has("frenzy") else 1.0


static func crit_bonus() -> float:
	return 1.0 if is_instance_valid(current) and current.wheel_on.has("crit") else 0.0


static func move_speed_mult() -> float:
	return Tuning.ARC_CHARIOT_SPEED if is_instance_valid(current) and current.charging else 1.0


func get_note(id: int) -> String:
	# 左侧小牌上的一句状态
	match id:
		ArcanaDefs.JUSTICE:
			return "账%d" % ledger if ledger > 0 else ""
		ArcanaDefs.HERMIT:
			return "隐身" if hidden else ""
		ArcanaDefs.CHARIOT:
			return "冲锋" if charging else ""
		ArcanaDefs.TOWER:
			return "雷暴" if _storm_left > 0.0 else "%d/%d" % [walls, _walls_need()]
		ArcanaDefs.WORLD:
			return "%d秒" % ceili(_world_cd) if _world_cd > 0.0 else "就绪"
		ArcanaDefs.WHEEL:
			var names: Array[String] = []
			for k: String in wheel_on.keys():
				names.append(String(WHEEL_NAMES[k]).substr(0, 2))
			if names.size() >= 3:
				return "大奖"
			return "".join(names)
	return ""


func _mark(id: int, stat: String, popup: String = "", force: bool = false) -> void:
	# 一次触发：计数、头顶图标、飘字（同一张牌有最短间隔）、左侧小牌弹一下
	stats[stat] = int(stats.get(stat, 0)) + 1
	card_triggered.emit(id)
	if not force and _clock - float(_icon_t.get(id, -99.0)) < Tuning.ARC_ICON_GAP:
		return
	_icon_t[id] = _clock
	ArcanaFX.card_icon(player, id, _icon_slot)
	_icon_slot += 1
	if not popup.is_empty():
		FX.spawn_popup(player.global_position + Vector3(0.0, 2.0, 0.0), popup, true, ArcanaDefs.get_arcana_color(id))


func _hit(target: Node3D, dir: Vector3, amount: int, kb: float, stun: float, label: String, col: Color) -> int:
	# 塔罗伤害统一入口：警察和 Boss 都能打
	var was: bool = _busy
	_busy = true
	var dealt: int = 0
	if target is Police:
		dealt = _hitter.hit_police(target as Police, dir, amount, kb, stun, 0, false, "" if label.is_empty() else "%s %d" % [label, amount], col)
	else:
		dealt = _hitter.hit_single_boss(target, dir, amount, label)
	_busy = was
	return dealt


func _hit_area(center: Vector3, radius: float, amount: int, kb: float, stun: float, label: String, col: Color, can_heli: bool = true) -> int:
	var n: int = 0
	for cop: Police in _hitter.police_in_radius(center, radius):
		# 一片人一起挨打时只飘前 3 个字，免得糊满屏幕
		n += int(_hit(cop, _hitter.get_flat_dir(center, cop.global_position), amount, kb, stun, label if n < 3 else "", col) > 0)
	_busy = true
	n += _hitter.hit_all_bosses_in_radius(center, radius, amount, label, 0, false, can_heli)
	_busy = false
	return n


# === 挂钩 ===

func begin_melee() -> Dictionary:
	# 近战起手：隐身状态打出的第一击必暴击，Ⅱ 阶再 ×3
	_idle_t = 0.0
	var out: Dictionary = {"crit": 0.0, "mult": 1.0}
	if hidden:
		out["crit"] = 1.0
		if tier(ArcanaDefs.HERMIT) >= 2:
			out["mult"] = Tuning.ARC_HERMIT_MULT * power(ArcanaDefs.HERMIT)
		if duo(ArcanaDefs.HERMIT):
			out["mult"] = float(out["mult"]) * Tuning.DUO_ASSASSIN_MULT
			_assassin_t = 0.4
		_mark(ArcanaDefs.HERMIT, "backstab")
		_break_stealth()
	return out


func on_police_hit(cop: Police, weapon_id: String, dealt: int, dir: Vector3) -> void:
	if _busy or dealt <= 0 or RunState.build == null or RunState.run_ended:
		return
	if is_instance_valid(FateRuntime.current):
		FateRuntime.current.on_hit(cop)
	if _assassin_t > 0.0 and WeaponDefs.is_melee(weapon_id) and not cop.is_dead() and not cop.is_downed():
		if try_execute(cop, dir, Tuning.DUO_ASSASSIN_RATIO):
			_mark(ArcanaDefs.HERMIT, "assassin", "暗杀!", true)
			_hide_left = Tuning.ARC_HERMIT_KILL_SEC
			_set_hidden(true)
	var dead: bool = cop.is_dead() or cop.is_downed()
	if ledger > 0 and tier(ArcanaDefs.JUSTICE) > 0:
		_repay(cop, dir)
	if tier(ArcanaDefs.STRENGTH) > 0 and cop._knockback_vel.length() > 5.5:
		_track_knock(cop, dir)
	if dead:
		if tier(ArcanaDefs.HERMIT) >= 3 and WeaponDefs.is_melee(weapon_id):
			_hide_left = Tuning.ARC_HERMIT_KILL_SEC
			_set_hidden(true)
	elif tier(ArcanaDefs.DEATH) > 0:
		try_execute(cop, dir)


func on_boss_hit(boss: Node3D, _weapon_id: String, dealt: int, dir: Vector3) -> void:
	if _busy or dealt <= 0 or RunState.build == null or not is_instance_valid(boss):
		return
	if is_instance_valid(FateRuntime.current):
		FateRuntime.current.on_hit(boss)
	if ledger > 0 and tier(ArcanaDefs.JUSTICE) > 0:
		_repay(boss, dir)


func _on_player_damaged(source_key: String, amount: int) -> void:
	if source_key != "bomb_self" and tier(ArcanaDefs.JUSTICE) > 0:
		ledger = mini(ledger + amount, Tuning.ARC_JUSTICE_CAP)
		if duo(ArcanaDefs.JUSTICE):
			_wheel_t += Tuning.DUO_WHEEL_HURRY


func _on_player_hurt(_dmg: int, _pos: Vector3, _para: bool) -> void:
	_try_world()


# === 每帧 ===

func _physics_process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	_clock += delta
	if world_active and (RunState.run_ended or Time.get_ticks_msec() >= _world_end_msec):
		_end_world(true)
	if RunState.build == null or RunState.run_ended or not is_instance_valid(player):
		return
	_assassin_t = maxf(0.0, _assassin_t - delta)
	while not _lions_due.is_empty() and float(Time.get_ticks_msec()) >= _lions_due[0]:
		_lions_due.pop_front()
		_call_lion()
	_step_props(delta)
	_step_booms(delta)
	_step_knocked(delta)
	_step_sickles(delta)
	_step_judges(delta)
	_step_world(delta)
	if RunState.build.arcana_points.is_empty():
		return
	_step_magician(delta)
	_step_chariot(delta)
	_step_hermit(delta)
	_step_wheel(delta)
	_step_tower(delta)
	_step_sun(delta)


# --- 0 愚者 ---

func _on_bomb_landed(_st: Dictionary) -> void:
	_air_bomb_used = false
	var t: int = tier(ArcanaDefs.FOOL)
	if t <= 0:
		return
	var col: Color = ArcanaDefs.get_arcana_color(ArcanaDefs.FOOL)
	var at: Vector3 = player.global_position
	if t >= 3:
		_mark(ArcanaDefs.FOOL, "fool_meteor", "陨石砸!")
		var r: float = Tuning.ARC_FOOL_METEOR_RADIUS
		FX.spawn_explosion_vfx(at, r, false)
		FX.spawn_p5_slam(at, r, true)
		FX.add_trauma(0.8)
		SFX.play("sledge_slam", 2.0, 0.8)
		_hit_area(at, r, dmg(Tuning.ARC_FOOL_METEOR_DMG, ArcanaDefs.FOOL), 4.5, 1.4, "陨石", Palette.EXPLOSION_FIRE)
		_busy = true
		_hitter.hit_breakables_and_walls_in_radius(at, r, dmg(Tuning.ARC_FOOL_METEOR_DMG, ArcanaDefs.FOOL), 999, 3.4)
		_busy = false
		return
	_mark(ArcanaDefs.FOOL, "fool_land")
	FX.spawn_landing_ring(at, Tuning.ARC_FOOL_RADIUS)
	_hit_area(at, Tuning.ARC_FOOL_RADIUS + 0.3, dmg(Tuning.ARC_FOOL_DMG, ArcanaDefs.FOOL), 3.6, 0.9, "震开", col)


func try_air_bomb(move_dir: Vector3) -> bool:
	# Ⅱ 阶：空中按 Q，脚下再炸一颗，接着往前飞
	if tier(ArcanaDefs.FOOL) < 2 or _air_bomb_used or player.bomb_count <= 0 or player._air_time < 0.12:
		return false
	_air_bomb_used = true
	player.bomb_count -= 1
	player.bombs_changed.emit(player.bomb_count, player.max_bombs)
	_mark(ArcanaDefs.FOOL, "fool_air", "空中续跳!", true)
	var fwd: Vector3 = move_dir if move_dir.length_squared() > 0.01 else player.get_aim_dir()
	var at := Vector3(player.global_position.x, FX.sample_ground_y(player.global_position, 0.0) + 0.2, player.global_position.z)
	var r: float = Tuning.BOMB_BLAST_RADIUS * RunState.build.get_bomb_radius_mult()
	ExplosionSystem.detonate(get_tree(), at, r, false, null, true, false)
	player.apply_bomb_blast(player.global_position - fwd.normalized() * 0.5, r, false, true)
	return true


# --- I 魔术师 ---

func _step_magician(delta: float) -> void:
	var t: int = tier(ArcanaDefs.MAGICIAN)
	if t <= 0:
		return
	_magic_t += delta * power(ArcanaDefs.MAGICIAN)
	var every: float = Tuning.DUO_MAGIC_INTERVAL if duo(ArcanaDefs.MAGICIAN) else Tuning.ARC_MAGIC_INTERVAL
	if _magic_t < every:
		return
	_magic_t = every - 0.4 # 没找到目标就 0.4 秒后再看
	if _hitter.find_next_enemy(player.global_position, Tuning.ARC_MAGIC_RANGE, {}) == null:
		return
	var picks: Array[Breakable] = _pick_props(t)
	if picks.is_empty():
		return
	_magic_t = 0.0
	_mark(ArcanaDefs.MAGICIAN, "magic", "走你!")
	SFX.play("card_flip", 1.0, 0.8)
	var used: Dictionary = {}
	for b: Breakable in picks:
		var foe: Node3D = _hitter.find_next_enemy(player.global_position, Tuning.ARC_MAGIC_RANGE, used)
		if foe == null:
			used.clear()
			foe = _hitter.find_next_enemy(player.global_position, Tuning.ARC_MAGIC_RANGE, used)
		used[foe.get_instance_id()] = true
		_launch_prop(b, foe)


static func _is_vehicle(b: Breakable) -> bool:
	return b.mat_type in [BreakableMaterials.Type.CAR, BreakableMaterials.Type.POLICE_CAR, BreakableMaterials.Type.NEWS_VAN, BreakableMaterials.Type.MOTO]


func _pick_props(t: int) -> Array[Breakable]:
	var near: Array = SpatialQuery.nearby_targets(player.get_world_3d(), player.global_position, Tuning.ARC_MAGIC_GRAB, Tuning.ARC_MAGIC_GRAB)["breakables"] as Array
	var small: Array[Breakable] = []
	var cars: Array[Breakable] = []
	for n: Variant in near:
		var b: Breakable = n as Breakable
		if b == null or b.is_broken() or b.has_meta("arc_fly") or b.mat_type in [BreakableMaterials.Type.WINDOW, BreakableMaterials.Type.CAMERA]:
			continue
		if _is_vehicle(b):
			if t >= 3 and not b._driven_by_player and not b._car_burning and not b.has_meta("roadblock_controller"):
				cars.append(b)
		elif maxf(b.size.x, maxf(b.size.y, b.size.z)) <= 3.2:
			small.append(b)
	var by_dist := func(a: Breakable, b: Breakable) -> bool:
		return a.global_position.distance_squared_to(player.global_position) < b.global_position.distance_squared_to(player.global_position)
	small.sort_custom(by_dist)
	cars.sort_custom(by_dist)
	var out: Array[Breakable] = []
	if not cars.is_empty():
		out.append(cars[0])
	for b: Breakable in small:
		if out.size() >= (3 if t >= 2 else 1):
			break
		out.append(b)
	return out


func _launch_prop(b: Breakable, foe: Node3D) -> void:
	b.set_meta("arc_fly", true)
	b.freeze = true
	_flying_props.append({
		"b": b, "foe": foe, "from": b.global_position, "to": foe.global_position, "t": 0.0, "car": _is_vehicle(b),
		"layer": b.collision_layer, "mask": b.collision_mask, "spin": Vector3(randf_range(3.0, 7.0), randf_range(-5.0, 5.0), randf_range(3.0, 7.0)), "fx": 0.0,
	})
	b.collision_layer = 0
	b.collision_mask = 0
	FX.spawn_sparks(b.global_position, Vector3.UP, 14, Palette.ARCANA_MAGICIAN)
	FX.spawn_landing_ring(b.global_position, 1.0)


func _step_props(delta: float) -> void:
	for i: int in range(_flying_props.size() - 1, -1, -1):
		var f: Dictionary = _flying_props[i]
		if not is_instance_valid(f["b"]):
			_flying_props.remove_at(i)
			continue
		var b: Breakable = f["b"] as Breakable
		var is_car: bool = bool(f["car"])
		if is_instance_valid(f["foe"]):
			f["to"] = (f["foe"] as Node3D).global_position
		f["t"] = float(f["t"]) + delta / (Tuning.ARC_MAGIC_FLY_SEC * (1.5 if is_car else 1.0))
		var p: float = clampf(float(f["t"]), 0.0, 1.0)
		# 前 35% 原地浮起蓄力，后 65% 甩过去
		var go: float = clampf((p - 0.35) / 0.65, 0.0, 1.0)
		var pos: Vector3 = (f["from"] as Vector3).lerp(f["to"] as Vector3, go * go)
		pos.y += (2.4 if is_car else 1.7) * sin(clampf(p * 1.35, 0.0, 1.0) * PI * 0.5) * (1.0 - go * go * 0.75)
		b.global_position = pos
		b.rotation += (f["spin"] as Vector3) * delta * (0.35 if is_car else 1.0) * (0.3 + go)
		f["fx"] = float(f["fx"]) - delta
		if float(f["fx"]) <= 0.0:
			f["fx"] = 0.06
			FX.spawn_sparks(pos, Vector3.UP, 3, Palette.ARCANA_MAGICIAN)
		if p >= 1.0:
			_flying_props.remove_at(i)
			_land_prop(b, f)


func _land_prop(b: Breakable, f: Dictionary) -> void:
	var is_car: bool = bool(f["car"])
	var at: Vector3 = f["to"] as Vector3
	var dir: Vector3 = _hitter.get_flat_dir(f["from"] as Vector3, at)
	_restore_prop(b, f)
	var amount: int = dmg(Tuning.ARC_MAGIC_CAR_DMG if is_car else Tuning.ARC_MAGIC_DMG, ArcanaDefs.MAGICIAN)
	_hit_area(at, 2.6 if is_car else 1.5, amount, 2.4, 0.8, "砸中", Palette.ARCANA_MAGICIAN)
	stats["magic_land"] = int(stats.get("magic_land", 0)) + 1
	FX.spawn_p5_slam(at, 2.6 if is_car else 1.4, false)
	FX.add_trauma(0.5 if is_car else 0.2)
	SFX.play("ram_crash" if is_car else "metal_hit", 0.0)
	if is_car:
		b.global_position.y = FX.sample_ground_y(at, 0.0) + b.size.y * 0.5
		b.trigger_chain_explosion(0.12, dir)
	else:
		b.take_hit(b.max_hp + 5, dir, at, false, 2.0, true)
	if duo(ArcanaDefs.MAGICIAN):
		stats["trick_bomb"] = int(stats.get("trick_bomb", 0)) + 1
		ExplosionSystem.detonate(get_tree(), at + Vector3(0.0, 0.4, 0.0), Tuning.DUO_MAGIC_BLAST, false, null, true, false, 0.7)


func _restore_prop(b: Breakable, f: Dictionary) -> void:
	b.remove_meta("arc_fly")
	b.collision_layer = int(f["layer"])
	b.collision_mask = int(f["mask"])
	b.freeze = false


func _release_props() -> void:
	for f: Dictionary in _flying_props:
		if is_instance_valid(f["b"]):
			_restore_prop(f["b"] as Breakable, f)
	_flying_props.clear()


# --- VII 战车 ---

func _step_chariot(delta: float) -> void:
	var t: int = tier(ArcanaDefs.CHARIOT)
	var v := Vector3(player.velocity.x, 0.0, player.velocity.z)
	var running: bool = t > 0 and not player.is_driving() and not player.is_airborne() and v.length() > Tuning.PLAYER_MAX_SPEED * 0.7
	if running:
		_run_t += delta * power(ArcanaDefs.CHARIOT)
		_run_break = 0.0
	else:
		# 挥一下球棒、拐个弯的短暂掉速不打断
		_run_break += delta
		if _run_break > 0.3 or t <= 0:
			_run_t = 0.0
	var was: bool = charging
	charging = _run_t >= Tuning.ARC_CHARIOT_WARM
	if not charging:
		return
	var col: Color = Palette.ARCANA_CHARIOT
	if not was:
		_mark(ArcanaDefs.CHARIOT, "charge", "冲锋!")
		SFX.play("moto_rev", -6.0, 1.3)
		_fire_from = player.global_position
	var dir: Vector3 = v.normalized() if v.length_squared() > 0.5 else player.get_aim_dir()
	_charge_fx -= delta
	if _charge_fx <= 0.0:
		_charge_fx = 0.09
		_spawn_ghost(col, 0.34)
		FX.spawn_sparks(player.global_position + Vector3(0.0, 0.25, 0.0) - dir * 0.3, -dir, 3, col)
		if randf() < 0.35:
			FX.spawn_p5_speed_lines(player.global_position, dir)
	for cop: Police in _hitter.police_in_radius(player.global_position + dir * 0.6, 1.35):
		var id: int = cop.get_instance_id()
		if _clock - float(_charge_hit.get(id, -9.0)) < Tuning.ARC_CHARIOT_HIT_GAP:
			continue
		_charge_hit[id] = _clock
		var side: Vector3 = (_hitter.get_flat_dir(player.global_position, cop.global_position, dir) + dir * 1.2).normalized()
		_hit(cop, side, dmg(Tuning.ARC_CHARIOT_DMG, ArcanaDefs.CHARIOT), 4.6, 1.0, "撞飞", col)
		stats["charge_hit"] = int(stats.get("charge_hit", 0)) + 1
		SFX.play("ram_crash", -4.0, 1.25)
		FX.add_trauma(0.25)
		if tier(ArcanaDefs.STRENGTH) > 0:
			_track_knock(cop, side)
		if t >= 3:
			_boom_queue.append({"cop": cop, "pos": cop.global_position, "t": 0.38})
	if t >= 2:
		_charge_break(dir)
	if t >= 3 and player.global_position.distance_to(_fire_from) > 1.3:
		_fire_from = player.global_position
		player._spawn_fire_trail_patch(player.global_position - dir * 0.7)
	if _charge_hit.size() > 60:
		_charge_hit.clear()


func _charge_break(dir: Vector3) -> void:
	var near: Dictionary = SpatialQuery.nearby_targets(player.get_world_3d(), player.global_position + dir * 0.7, 0.75, 0.75)
	for w: Variant in near["wall_panels"]:
		var wp: WallPanel = w as WallPanel
		if wp == null or wp.is_broken() or wp.mat_type != BreakableMaterials.Type.WALL_PLASTER or wp.is_pillar:
			continue
		if dir.dot(_hitter.get_flat_dir(player.global_position, wp.get_world_center(), dir)) < 0.2:
			continue
		stats["charge_wall"] = int(stats.get("charge_wall", 0)) + 1
		wp.take_hit(wp.max_hp + 5, dir, wp.get_closest_point_to(player.global_position + Vector3.UP), false, true, true)
	for n: Variant in near["breakables"]:
		var b: Breakable = n as Breakable
		if b != null and not b.is_broken() and ArcanaDefs.material_to_arcana(b.mat_type) == ArcanaDefs.STRENGTH:
			b.take_hit(b.max_hp + 5, dir, b.global_position, false, 1.8, true)


func _spawn_ghost(col: Color, alpha: float) -> void:
	if player._char_sprite == null:
		return
	var tex: ImageTexture = player._char_sprite.capture_ghost_texture()
	if tex != null:
		FX.spawn_dash_ghost(player._char_sprite.get_sprite_world_position(), tex, player._char_sprite.get_sprite_pixel_size(), col, alpha, 0.24)


func _step_booms(delta: float) -> void:
	for i: int in range(_boom_queue.size() - 1, -1, -1):
		var q: Dictionary = _boom_queue[i]
		if is_instance_valid(q["cop"]):
			q["pos"] = (q["cop"] as Node3D).global_position
		q["t"] = float(q["t"]) - delta
		if float(q["t"]) > 0.0:
			continue
		_boom_queue.remove_at(i)
		var at: Vector3 = q["pos"] as Vector3
		stats["charge_boom"] = int(stats.get("charge_boom", 0)) + 1
		FX.spawn_explosion_vfx(at, 1.7, false)
		SFX.play("bomb_explode", -7.0, 1.3)
		FX.add_trauma(0.2)
		_hit_area(at, 2.0, dmg(Tuning.ARC_CHARIOT_BLAST_DMG, ArcanaDefs.CHARIOT), 1.6, 0.6, "引爆", Palette.EXPLOSION_FIRE)


# --- VIII 力量 ---

func _track_knock(cop: Police, dir: Vector3) -> void:
	for k: Dictionary in _knocked:
		if k["cop"] == cop:
			k["t"] = 0.55
			k["dir"] = dir
			return
	_knocked.append({"cop": cop, "dir": dir, "t": 0.55, "seen": {cop.get_instance_id(): true}, "wall": false})
	_knock_count += 1
	var king: bool = duo(ArcanaDefs.STRENGTH)
	if (king or tier(ArcanaDefs.STRENGTH) >= 3) and _knock_count >= (Tuning.DUO_LION_EVERY if king else Tuning.ARC_STRENGTH_LION_EVERY):
		_knock_count = 0
		_call_lion()


func _step_knocked(delta: float) -> void:
	var t: int = tier(ArcanaDefs.STRENGTH)
	for i: int in range(_knocked.size() - 1, -1, -1):
		var k: Dictionary = _knocked[i]
		k["t"] = float(k["t"]) - delta
		if float(k["t"]) <= 0.0 or not is_instance_valid(k["cop"]):
			_knocked.remove_at(i)
			continue
		var cop: Police = k["cop"] as Police
		var seen: Dictionary = k["seen"] as Dictionary
		var dir: Vector3 = k["dir"] as Vector3
		for other: Police in _hitter.police_in_radius(cop.global_position, 1.15):
			if seen.has(other.get_instance_id()):
				continue
			seen[other.get_instance_id()] = true
			_mark(ArcanaDefs.STRENGTH, "bowl", "保龄球!")
			var out: Vector3 = (_hitter.get_flat_dir(cop.global_position, other.global_position, dir) + dir).normalized()
			_hit(other, out, dmg(Tuning.ARC_STRENGTH_DMG, ArcanaDefs.STRENGTH), 2.6, 0.9, "撞倒", Palette.ARCANA_STRENGTH)
			FX.spawn_p5_hit((cop.global_position + other.global_position) * 0.5 + Vector3(0.0, 1.0, 0.0), false, true)
		if t >= 2 and not bool(k["wall"]):
			var from: Vector3 = cop.global_position + Vector3(0.0, 0.9, 0.0)
			var q := PhysicsRayQueryParameters3D.create(from, from + dir * 0.95, 1)
			q.exclude = [cop.get_rid(), player.get_rid()]
			var hit: Dictionary = cop.get_world_3d().direct_space_state.intersect_ray(q)
			if hit.is_empty() or absf((hit["normal"] as Vector3).y) > 0.6:
				continue
			k["wall"] = true
			_mark(ArcanaDefs.STRENGTH, "wall_slam", "砸穿!")
			var wn: Node = hit["collider"] as Node
			while wn != null and not (wn is WallPanel):
				wn = wn.get_parent()
			if wn != null:
				(wn as WallPanel).take_hit(dmg(Tuning.ARC_STRENGTH_WALL_DMG, ArcanaDefs.STRENGTH), dir, hit["position"] as Vector3, false, true, true)
			FX.add_trauma(0.25)
			FX.spawn_dust(hit["position"] as Vector3, hit["normal"] as Vector3, 12, Palette.RUBBLE_DUST, Vector3(0.5, 0.6, 0.5))
			_hit(cop, -dir, dmg(Tuning.ARC_STRENGTH_WALL_DMG, ArcanaDefs.STRENGTH), 0.6, 1.0, "撞墙", Palette.ARCANA_STRENGTH)


func _call_lion() -> void:
	var parent: Node3D = ArcanaFX.layer(player)
	if parent == null:
		return
	_mark(ArcanaDefs.STRENGTH, "lion", "狮魂!", true)
	var lion := LionPhantom.new()
	parent.add_child(lion)
	lion.global_position = player.global_position + Vector3(0.0, 3.6, 0.8)
	lion.scale = Vector3.ONE * 0.62
	var target: Vector3 = player.global_position + player.get_aim_dir() * 4.2
	var foe: Node3D = _hitter.find_next_enemy(target, 5.0, {})
	if foe != null:
		target = foe.global_position
	lion.start_pounce(target, 0.62, _lion_land)
	var tw: Tween = lion.create_tween()
	tw.tween_interval(1.1)
	tw.tween_callback(lion.trigger_dissipate)
	tw.tween_interval(0.85)
	tw.tween_callback(lion.queue_free)


func _lion_land(at: Vector3) -> void:
	var r: float = Tuning.ARC_STRENGTH_LION_RADIUS
	FX.spawn_p5_slam(at, r, true)
	FX.spawn_landing_ring(at, r)
	FX.add_trauma(0.7)
	SFX.play("sledge_slam", 1.0)
	_hit_area(at, r, dmg(Tuning.ARC_STRENGTH_LION_DMG, ArcanaDefs.STRENGTH), 4.0, 1.2, "狮扑", Palette.ARCANA_STRENGTH)
	_busy = true
	_hitter.hit_breakables_and_walls_in_radius(at, r * 0.8, 12, 8, 3.0)
	_busy = false


# --- IX 隐士 ---

func _step_hermit(delta: float) -> void:
	var t: int = tier(ArcanaDefs.HERMIT)
	if t <= 0:
		_set_hidden(false)
		return
	_idle_t += delta * power(ArcanaDefs.HERMIT)
	if player.external_attack if player.external_control else (Keys.down("attack") and not player.input_locked):
		_idle_t = 0.0
	_hide_left = maxf(0.0, _hide_left - delta)
	_set_hidden((_idle_t >= Tuning.ARC_HERMIT_IDLE or _hide_left > 0.0) and not player.is_driving())
	if hidden and randf() < delta * 5.0:
		FX.spawn_smoke(player.global_position + Vector3(0.0, 0.4, 0.0), 1)


func _set_hidden(on: bool) -> void:
	if on == hidden:
		return
	hidden = on
	Investigation.player_hidden = on
	if player == null:
		return
	if player._char_sprite != null:
		player._char_sprite.set_opacity(0.34 if on else 1.0)
	if not on:
		return
	_mark(ArcanaDefs.HERMIT, "hide", "隐身")
	FX.spawn_smoke(player.global_position + Vector3(0.0, 0.7, 0.0), 6)
	SFX.play("dash_whoosh", -8.0, 0.6)
	for p: Node in get_tree().get_nodes_in_group(&"police"):
		if p is Police and not (p as Police).is_dead():
			(p as Police).lose_player()


func _break_stealth() -> void:
	_idle_t = 0.0
	_hide_left = 0.0
	_set_hidden(false)


# --- X 命运之轮 ---

func _step_wheel(delta: float) -> void:
	var t: int = tier(ArcanaDefs.WHEEL)
	if t <= 0:
		return
	_wheel_t += delta * power(ArcanaDefs.WHEEL)
	if _wheel_t >= Tuning.ARC_WHEEL_INTERVAL:
		_wheel_t = 0.0
		spin_wheel()
	if wheel_on.is_empty():
		return
	for k: String in wheel_on.keys():
		wheel_on[k] = float(wheel_on[k]) - delta
		if float(wheel_on[k]) <= 0.0:
			wheel_on.erase(k)
	_wheel_tick -= delta
	if _wheel_tick > 0.0:
		return
	_wheel_tick = 0.25
	if wheel_on.has("cash"):
		var a: float = randf() * TAU
		var pos: Vector3 = player.global_position + Vector3(cos(a), 0.0, sin(a)) * randf_range(0.6, 3.2) + Vector3(0.0, 4.5, 0.0)
		FX.spawn_pickup_item(pos, PickupItem.KIND_CASH, Vector3(0.0, -2.0, 0.0), Tuning.ARC_WHEEL_CASH_BASE + Tuning.ARC_WHEEL_CASH_PER_LV * Investigation.wanted_level)
	if wheel_on.has("heal"):
		player.heal(maxi(1, roundi(float(player.max_hp) * Tuning.ARC_WHEEL_HEAL_RATIO * 0.5)))
		FX.spawn_sparks(player.global_position + Vector3(0.0, 0.5, 0.0), Vector3.UP, 3, Palette.ARCANA_WHEEL)
	if wheel_on.has("frenzy"):
		_spawn_ghost(Color(1.0, 0.25, 0.2), 0.3)
	if wheel_on.has("crit"):
		FX.spawn_sparks(player.global_position + Vector3(0.0, 1.2, 0.0), Vector3.UP, 3, Color(1.0, 0.9, 0.2))


func spin_wheel() -> void:
	var t: int = tier(ArcanaDefs.WHEEL)
	var kinds: Array = WHEEL_KINDS.duplicate()
	kinds.shuffle()
	var jackpot: bool = t >= 3 and randf() < Tuning.ARC_WHEEL_JACKPOT
	kinds = kinds.slice(0, 4 if jackpot else (2 if t >= 2 else 1))
	var names: Array[String] = []
	for k: String in kinds:
		wheel_on[k] = Tuning.ARC_WHEEL_SEC
		names.append(WHEEL_NAMES[k])
	_mark(ArcanaDefs.WHEEL, "jackpot" if jackpot else "spin", "大奖! 四种全中!" if jackpot else "转到：" + " + ".join(names), true)
	SFX.play("card_gold" if jackpot else "card_slot_full", 0.0, 1.1)
	if duo(ArcanaDefs.WHEEL):
		_settle_all()
	FX.spawn_landing_ring(player.global_position, 2.2)
	if jackpot:
		FX.add_trauma(0.4)
		FX.spawn_sparks(player.global_position + Vector3(0.0, 1.0, 0.0), Vector3.UP, 40, Palette.WEAPON_EVOLVED_GOLD)


# --- XI 正义 ---

func _repay(first: Node3D, dir: Vector3) -> void:
	var amount: int = maxi(1, roundi(float(ledger) * Tuning.ARC_JUSTICE_MULT * power(ArcanaDefs.JUSTICE)))
	ledger = 0
	var col: Color = Palette.ARCANA_JUSTICE
	_mark(ArcanaDefs.JUSTICE, "repay", "还账 %d!" % amount, true)
	SFX.play("katana_slash", 1.0, 0.85)
	FX.add_trauma(0.35)
	FX.trigger_hitstop(0.05)
	if tier(ArcanaDefs.JUSTICE) < 2:
		_hit(first, dir, amount, 2.4, 0.8, "还账", col)
		FX.spawn_p5_hit(first.global_position + Vector3(0.0, 1.0, 0.0), true, false)
		return
	var half: float = deg_to_rad(Tuning.ARC_JUSTICE_FAN_HALF_DEG)
	var rng: float = Tuning.ARC_JUSTICE_FAN_RANGE
	ArcanaFX.sword_fan(ArcanaFX.layer(player), player.global_position, dir, rng, half, col)
	for cop: Police in _hitter.police_in_radius(player.global_position, rng):
		var d: Vector3 = _hitter.get_flat_dir(player.global_position, cop.global_position, dir)
		if cop == first or dir.angle_to(d) <= half:
			_hit(cop, d, amount, 2.4, 0.8, "还账", col)
	if not (first is Police):
		_hit(first, dir, amount, 0.0, 0.0, "还账", col)


## 清算日：转盘一转，向周围所有人一起还账；账本空着也按最低一笔算
func _settle_all() -> void:
	var amount: int = maxi(1, roundi(float(maxi(ledger, Tuning.DUO_WHEEL_MIN)) * Tuning.ARC_JUSTICE_MULT * power(ArcanaDefs.JUSTICE)))
	ledger = 0
	var at: Vector3 = player.global_position
	stats["settle_all"] = int(stats.get("settle_all", 0)) + 1
	for k: int in range(4):
		ArcanaFX.sword_fan(ArcanaFX.layer(player), at, Vector3.FORWARD.rotated(Vector3.UP, PI * 0.5 * k), Tuning.DUO_WHEEL_RANGE, PI * 0.27, Palette.ARCANA_JUSTICE)
	SFX.play("katana_slash", 2.0, 0.7)
	FX.add_trauma(0.5)
	_hit_area(at, Tuning.DUO_WHEEL_RANGE, amount, 3.2, 1.0, "清算", Palette.ARCANA_JUSTICE)


func try_absorb(amount: int, source_pos: Vector3) -> bool:
	# Ⅲ 阶：账满时整次免伤，并立刻朝打你的方向还账
	if tier(ArcanaDefs.JUSTICE) < 3 or ledger < Tuning.ARC_JUSTICE_FULL or amount <= 0:
		return false
	var dir: Vector3 = _hitter.get_flat_dir(player.global_position, source_pos, player.get_aim_dir())
	stats["absorb"] = int(stats.get("absorb", 0)) + 1
	SFX.play("parry_perfect", 1.0)
	FX.spawn_perfect_dodge_ring(player.global_position, 2.4)
	var foe: Node3D = _hitter.find_next_enemy(source_pos, 3.0, {})
	if foe == null:
		foe = _hitter.find_next_enemy(player.global_position, Tuning.ARC_JUSTICE_FAN_RANGE, {})
	if foe != null:
		_repay(foe, dir)
	else:
		ledger = 0
		_mark(ArcanaDefs.JUSTICE, "repay", "抵消!", true)
	return true


# --- XIII 死神 ---

func try_execute(cop: Police, dir: Vector3, ratio: float = -1.0) -> bool:
	if not is_instance_valid(cop) or cop.is_dead() or cop.is_downed() or not cop.elite_trait.is_empty() or cop._nailong_mode != "normal":
		return false
	if float(cop.hp) > float(cop.max_hp) * (ratio if ratio > 0.0 else Tuning.ARC_DEATH_RATIO * power(ArcanaDefs.DEATH)):
		return false
	var at: Vector3 = cop.global_position
	_mark(ArcanaDefs.DEATH, "execute", "处决")
	FX.spawn_sparks(at + Vector3(0.0, 1.0, 0.0), dir, 20, Palette.ARCANA_DEATH)
	FX.spawn_p5_hit(at + Vector3(0.0, 1.0, 0.0), true, false)
	SFX.play("katana_slash", 0.0, 0.6)
	cop.hp = 0
	cop._die(dir)
	_exec_n = _exec_n + 1 if _clock - _exec_t <= Tuning.ARC_DEATH_CHAIN_SEC else 1
	_exec_t = _clock
	var t: int = tier(ArcanaDefs.DEATH)
	if t >= 2 and _sickles.size() < 6:
		_throw_sickle(at)
	if t >= 3 and _exec_n >= Tuning.ARC_DEATH_REAPER_KILLS:
		_exec_n = 0
		_reaper(dir)
	return true


func _throw_sickle(at: Vector3) -> void:
	var foe: Node3D = _hitter.find_next_enemy(at, Tuning.ARC_DEATH_SICKLE_RANGE, {})
	var parent: Node3D = ArcanaFX.layer(player)
	if foe == null or parent == null:
		return
	var node: Node3D = ArcanaFX.make_scythe(0.85, false)
	parent.add_child(node)
	node.global_position = at + Vector3(0.0, 1.1, 0.0)
	_sickles.append({"node": node, "foe": foe, "life": 1.6})
	stats["sickle"] = int(stats.get("sickle", 0)) + 1


func _step_sickles(delta: float) -> void:
	for i: int in range(_sickles.size() - 1, -1, -1):
		var s: Dictionary = _sickles[i]
		s["life"] = float(s["life"]) - delta
		if not is_instance_valid(s["node"]):
			_sickles.remove_at(i)
			continue
		var node: Node3D = s["node"] as Node3D
		if float(s["life"]) <= 0.0 or not is_instance_valid(s["foe"]) or (s["foe"] is Police and (s["foe"] as Police).is_dead()):
			_sickles.remove_at(i)
			node.queue_free()
			continue
		var foe: Node3D = s["foe"] as Node3D
		var to: Vector3 = foe.global_position + Vector3(0.0, 1.1, 0.0) - node.global_position
		node.rotation.y += delta * 26.0
		var go: float = 17.0 * delta
		if to.length() > go + 0.5:
			node.global_position += to.normalized() * go
			continue
		_sickles.remove_at(i)
		node.queue_free()
		var dir: Vector3 = Vector3(to.x, 0.0, to.z).normalized() if Vector2(to.x, to.z).length() > 0.05 else Vector3.FORWARD
		_hit(foe, dir, dmg(Tuning.ARC_DEATH_SICKLE_DMG, ArcanaDefs.DEATH), 1.2, 0.5, "飞镰", Palette.ARCANA_DEATH)
		SFX.play("katana_slash", -4.0, 1.2)
		if foe is Police:
			try_execute(foe as Police, dir)


func _reaper(dir: Vector3) -> void:
	_mark(ArcanaDefs.DEATH, "reaper", "死神收割!", true)
	SFX.play("maodie_roar", -3.0, 0.6)
	FX.add_trauma(0.5)
	var at: Vector3 = player.global_position
	ArcanaFX.reaper_sweep(ArcanaFX.layer(player), at, atan2(-dir.x, -dir.z) + PI * 0.5, Tuning.ARC_DEATH_REAPER_RADIUS, _reaper_hit.bind(at, dir))


func _reaper_hit(at: Vector3, dir: Vector3) -> void:
	SFX.play("katana_slash", 3.0, 0.5)
	FX.add_trauma(0.8)
	var amount: int = dmg(Tuning.ARC_DEATH_REAPER_DMG, ArcanaDefs.DEATH)
	for cop: Police in _hitter.police_in_radius(at, Tuning.ARC_DEATH_REAPER_RADIUS):
		var d: Vector3 = _hitter.get_flat_dir(at, cop.global_position, dir)
		_hit(cop, d, amount, 3.0, 1.0, "收割", Palette.ARCANA_DEATH)
	_busy = true
	_hitter.hit_all_bosses_in_radius(at, Tuning.ARC_DEATH_REAPER_RADIUS, amount, "死神收割")
	_busy = false


# --- XVI 塔 ---

func _walls_need() -> int:
	return maxi(5, roundi(float(Tuning.ARC_TOWER_WALLS) / power(ArcanaDefs.TOWER)))


func on_wall_broken(_pos: Vector3) -> void:
	if tier(ArcanaDefs.TOWER) <= 0 or RunState.run_ended:
		return
	walls += 1
	if walls >= _walls_need():
		walls = 0
		_bolts = mini(_bolts + 1, 3)


func on_building_collapsed() -> void:
	if tier(ArcanaDefs.TOWER) < 3 or RunState.run_ended:
		return
	_storm_left = Tuning.ARC_TOWER_STORM_SEC
	_mark(ArcanaDefs.TOWER, "storm", "雷暴!", true)


func _step_tower(delta: float) -> void:
	_bolt_gap = maxf(0.0, _bolt_gap - delta)
	if _storm_left > 0.0:
		_storm_left = maxf(0.0, _storm_left - delta)
		if _bolt_gap <= 0.0:
			_bolt_gap = Tuning.ARC_TOWER_STORM_GAP
			strike()
	elif _bolts > 0 and _bolt_gap <= 0.0:
		_bolt_gap = 0.3
		if strike():
			_bolts -= 1


func strike() -> bool:
	# 落一道雷；附近没人就先攒着
	var foe: Node3D = _hitter.find_next_enemy(player.global_position, Tuning.ARC_TOWER_RANGE, {})
	if foe == null:
		return false
	var parent: Node3D = ArcanaFX.layer(player)
	var col: Color = Palette.ARCANA_TOWER
	var amount: int = dmg(Tuning.ARC_TOWER_DMG, ArcanaDefs.TOWER)
	var at: Vector3 = foe.global_position
	_mark(ArcanaDefs.TOWER, "bolt", "天雷!")
	ArcanaFX.lightning(parent, at, col)
	SFX.play("electric_break", 2.0, 0.75)
	SFX.play("bomb_explode", -8.0, 1.5)
	FX.add_trauma(0.35)
	_hit(foe, Vector3.FORWARD, amount, 0.8, 0.7, "雷击", col)
	if duo(ArcanaDefs.TOWER):
		_queue_judge(at)
	if tier(ArcanaDefs.TOWER) < 2:
		return true
	var seen: Dictionary = {foe.get_instance_id(): true}
	var from: Vector3 = at
	for _i: int in range(3):
		var next: Node3D = _hitter.find_next_enemy(from, 5.5, seen)
		if next == null:
			break
		seen[next.get_instance_id()] = true
		var to: Vector3 = next.global_position
		player.get_weapon_mods()._spawn_arc(from + Vector3(0.0, 1.0, 0.0), to + Vector3(0.0, 1.0, 0.0))
		_hit(next, _hitter.get_flat_dir(from, to), maxi(1, amount * 6 / 10), 0.6, 0.5, "", col)
		stats["bolt_chain"] = int(stats.get("bolt_chain", 0)) + 1
		from = to
	return true


# --- XIX 太阳 ---

func _step_sun(delta: float) -> void:
	var t: int = tier(ArcanaDefs.SUN)
	if t <= 0:
		return
	var r: float = Tuning.ARC_SUN_RADIUS_T2 if t >= 2 else Tuning.ARC_SUN_RADIUS
	var blaze: bool = charging and duo(ArcanaDefs.SUN)
	if blaze:
		r *= Tuning.DUO_SUN_RADIUS
	if not is_instance_valid(_sun_mesh):
		var parent: Node3D = ArcanaFX.layer(player)
		if parent == null:
			return
		_sun_mesh = ArcanaFX.make_sun_aura()
		parent.add_child(_sun_mesh)
	var gp: Vector3 = player.global_position
	_sun_mesh.global_position = Vector3(gp.x, FX.sample_ground_y(gp, 0.0) + 0.07, gp.z)
	_sun_mesh.scale = Vector3(r / 0.8, 1.0, r / 0.8)
	_sun_mesh.visible = not player.is_driving() and not hidden
	_sun_t += delta * power(ArcanaDefs.SUN) * (Tuning.DUO_SUN_RATE if blaze else 1.0)
	(_sun_mesh.material_override as ShaderMaterial).set_shader_parameter("pulse", pow(1.0 - clampf(_sun_t, 0.0, 1.0), 3.0))
	if _sun_t >= 1.0 and _sun_mesh.visible:
		_sun_t = 0.0
		_sun_burn(r, t)
	if t >= 3:
		_flare_t += delta * power(ArcanaDefs.SUN)
		if _flare_t >= Tuning.ARC_SUN_FLARE_INTERVAL and _hitter.find_next_enemy(gp, 12.0, {}) != null:
			_flare_t = 0.0
			_flare()


func _sun_burn(r: float, t: int) -> void:
	var amount: int = dmg(Tuning.ARC_SUN_DMG, ArcanaDefs.SUN)
	if charging and duo(ArcanaDefs.SUN):
		amount *= 2
		stats["blaze"] = int(stats.get("blaze", 0)) + 1
	var n: int = 0
	_busy = true
	for cop: Police in _hitter.police_in_radius(player.global_position, r):
		# 灼烧只扣血，不打断、不击退，走流血同款结算
		RunState.build.record_weapon_damage("skill_arcana", mini(cop.hp, amount))
		cop._apply_damage(amount, Vector3.UP)
		FX.spawn_fire_puff(cop.global_position + Vector3(0.0, 0.9, 0.0), 0.5)
		n += 1
	n += _hitter.hit_all_bosses_in_radius(player.global_position, r, amount, "日灼")
	_busy = false
	if n > 0:
		stats["sun_burn"] = int(stats.get("sun_burn", 0)) + n
		card_triggered.emit(ArcanaDefs.SUN)
	if t >= 2:
		for b_v: Variant in SpatialQuery.nearby_targets(player.get_world_3d(), player.global_position, r, r)["breakables"]:
			var b: Breakable = b_v as Breakable
			if b != null and not b.is_broken() and not b.is_on_fire() and not _is_vehicle(b) and b.global_position.distance_to(player.global_position) <= r:
				b.ignite_fire(3.0, 1, 1.2, false)
				stats["sun_ignite"] = int(stats.get("sun_ignite", 0)) + 1
				break


func _flare() -> void:
	_mark(ArcanaDefs.SUN, "flare", "耀斑!", true)
	SFX.play("perfect_dodge", 1.0, 0.7)
	FX.add_trauma(0.3)
	FX.spawn_landing_ring(player.global_position, 9.0)
	ArcanaFX.flash_light(ArcanaFX.layer(player), player.global_position + Vector3(0.0, 3.0, 0.0), Palette.ARCANA_SUN, 16.0, 22.0, 0.7)
	_screen_flash(Color(1.0, 0.95, 0.72, 0.62), 0.45)
	for p: Node in get_tree().get_nodes_in_group(&"police"):
		var cop: Police = p as Police
		if cop != null and not cop.is_dead() and _hitter.is_point_on_screen(cop.global_position):
			cop.apply_meme_stun(Tuning.ARC_SUN_BLIND_SEC, "致盲", Palette.ARCANA_SUN)
			stats["blind"] = int(stats.get("blind", 0)) + 1


func _screen_flash(col: Color, sec: float) -> void:
	var cl := CanvasLayer.new()
	cl.layer = 3
	add_child(cl)
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.color = col
	cl.add_child(r)
	var tw: Tween = r.create_tween()
	tw.tween_property(r, "color:a", 0.0, sec)
	tw.tween_callback(cl.queue_free)


# --- XX 审判 ---

func _on_explosion(pos: Vector3, _radius: float, _car: bool) -> void:
	# 只认真正的爆炸；光柱本身不发爆炸信号，不会自己接自己
	_queue_judge(pos)


func _queue_judge(pos: Vector3) -> void:
	if tier(ArcanaDefs.JUDGEMENT) <= 0 or _judges.size() >= 6 or RunState.run_ended:
		return
	var at := Vector3(pos.x, FX.sample_ground_y(pos, 0.0), pos.z)
	var r: float = Tuning.ARC_JUDGE_RADIUS * (1.5 if tier(ArcanaDefs.JUDGEMENT) >= 2 else 1.0)
	_judges.append({"pos": at, "t": Tuning.ARC_JUDGE_DELAY, "r": r})
	ArcanaFX.judge_mark(ArcanaFX.layer(player), at, r, Tuning.ARC_JUDGE_DELAY, Palette.ARCANA_JUDGEMENT)


func _step_judges(delta: float) -> void:
	for i: int in range(_judges.size() - 1, -1, -1):
		var j: Dictionary = _judges[i]
		var at: Vector3 = j["pos"] as Vector3
		var r: float = float(j["r"])
		j["t"] = float(j["t"]) - delta
		if tier(ArcanaDefs.JUDGEMENT) >= 2 and float(j["t"]) < 0.5:
			_hitter.pull_police(at, r * 1.7, 7.0 * delta, 0.5)
		if float(j["t"]) > 0.0:
			continue
		_judges.remove_at(i)
		_mark(ArcanaDefs.JUDGEMENT, "pillar", "审判!")
		ArcanaFX.pillar(ArcanaFX.layer(player), at, r, Palette.ARCANA_JUDGEMENT)
		SFX.play("bomb_explode", -5.0, 1.45)
		FX.add_trauma(0.35)
		_hit_area(at, r, dmg(Tuning.ARC_JUDGE_DMG, ArcanaDefs.JUDGEMENT), 1.8, 0.9, "圣光", Palette.ARCANA_JUDGEMENT, true)
		if tier(ArcanaDefs.JUDGEMENT) < 3:
			continue
		var cr: float = Tuning.ARC_JUDGE_CHAIN_RADIUS
		for b_v: Variant in SpatialQuery.nearby_targets(player.get_world_3d(), at, cr, cr)["breakables"]:
			var b: Breakable = b_v as Breakable
			if b == null or b.is_broken() or b._driven_by_player:
				continue
			if b.mat_type in [BreakableMaterials.Type.GAS_CANISTER, BreakableMaterials.Type.DYNAMITE_CRATE, BreakableMaterials.Type.FUEL_PUMP]:
				b.trigger_chain_explosion(randf_range(0.1, 0.25), _hitter.get_flat_dir(at, b.global_position))
				stats["judge_chain"] = int(stats.get("judge_chain", 0)) + 1


# --- XXI 世界 ---

func _try_world() -> void:
	if tier(ArcanaDefs.WORLD) <= 0 or world_active or _world_cd > 0.0 or RunState.run_ended:
		return
	if player.hp <= 0 or float(player.hp) >= float(player.max_hp) * Tuning.ARC_WORLD_HP:
		return
	if FX._time_scale_override_active:
		return # 次元斩正在用时间，等它放完；下次受伤再判
	world_active = true
	_world_cd = Tuning.ARC_WORLD_CD / power(ArcanaDefs.WORLD)
	_world_end_msec = Time.get_ticks_msec() + roundi(Tuning.ARC_WORLD_SEC * 1000.0)
	_mark(ArcanaDefs.WORLD, "world", "世界!", true)
	if duo(ArcanaDefs.WORLD):
		for k: int in range(3):
			_lions_due.append(float(Time.get_ticks_msec()) + 300.0 + 700.0 * k)
	SFX.play("perfect_dodge", 2.0, 0.55)
	# 走完美闪避同一套慢动作：按真实时间自动恢复，次元斩、死亡、重开都能随时接管
	FX.trigger_perfect_dodge_slowmo(Tuning.ARC_WORLD_SCALE, Tuning.ARC_WORLD_SEC)
	_world_snap.clear()
	if tier(ArcanaDefs.WORLD) >= 3:
		for grp: StringName in [&"police", &"maodie_boss", &"tanks", &"police_mechs", &"helicopters"]:
			for n: Node in get_tree().get_nodes_in_group(grp):
				if n is Node3D and n.get("hp") != null and int(n.get("hp")) > 0:
					_world_snap.append({"node": n, "hp": int(n.get("hp"))})
	_build_world_overlay()
	var tw: Tween = _world_layer.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_method(_set_world_fx, 0.0, 1.0, 0.45)


func _build_world_overlay() -> void:
	if is_instance_valid(_world_layer):
		_world_layer.queue_free()
	_world_layer = CanvasLayer.new()
	_world_layer.layer = 0
	add_child(_world_layer)
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_world_mat = ShaderMaterial.new()
	_world_mat.shader = preload("res://cards/world_overlay.gdshader")
	r.material = _world_mat
	_world_layer.add_child(r)


func _set_world_fx(p: float) -> void:
	_world_mat.set_shader_parameter("amount", clampf(p * 2.2, 0.0, 1.0))
	_world_mat.set_shader_parameter("ripple", p * 1.6)


func _step_world(delta: float) -> void:
	if not world_active:
		_world_cd = maxf(0.0, _world_cd - delta)
		return
	# Ⅱ 阶：时间慢了，攻速不慢，把少走的冷却补回来
	if tier(ArcanaDefs.WORLD) >= 2 and Engine.time_scale > 0.01 and Engine.time_scale < 0.99:
		var extra: float = delta * (1.0 / Engine.time_scale - 1.0)
		for w: Variant in player._weapon_cooldowns.keys():
			player._weapon_cooldowns[w] = maxf(0.0, float(player._weapon_cooldowns[w]) - extra)


func _end_world(settle: bool) -> void:
	if is_instance_valid(_world_layer):
		_world_layer.queue_free()
	_world_layer = null
	if not world_active:
		return
	world_active = false
	var snap: Array[Dictionary] = _world_snap.duplicate()
	_world_snap.clear()
	if not settle or RunState.run_ended or not is_instance_valid(player):
		return
	var n: int = 0
	for s: Dictionary in snap:
		if not is_instance_valid(s["node"]) or (s["node"] as Node).is_queued_for_deletion():
			continue
		var node: Node3D = s["node"] as Node3D
		var lost: int = int(s["hp"]) - int(node.get("hp"))
		if lost <= 0 or int(node.get("hp")) <= 0:
			continue
		n += 1
		_hit(node, _hitter.get_flat_dir(player.global_position, node.global_position), lost, 2.0, 0.8, "再结算", Palette.ARCANA_WORLD)
		FX.spawn_p5_hit(node.global_position + Vector3(0.0, 1.0, 0.0), true, false)
	if n > 0:
		stats["world_settle"] = int(stats.get("world_settle", 0)) + n
		_mark(ArcanaDefs.WORLD, "world_end", "伤害再来一遍!", true)
		SFX.play("card_shatter", 2.0, 0.8)
		FX.add_trauma(0.5)
