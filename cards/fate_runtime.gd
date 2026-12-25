class_name FateRuntime
extends Node
## 命运牌的效果，挂在主角身上。拿了哪几张记在 BuildState.fates，数值在 Tuning 的 FATE_ 段。
## 倍率类的效果是静态函数，谁要用谁来问；要出手的（皇帝的地盘、流星、影子、石榴）在这里跑。

static var current: FateRuntime = null

var player: Player = null
var stats: Dictionary = {} # 效果名 -> 次数（测试和机器人统计用）
var _hitter: SkillBase = null
var _busy: bool = false

var _zone_cd: float = 3.0
var _zone_left: float = 0.0
var _zone_at: Vector3 = Vector3.ZERO
var _zone_mesh: MeshInstance3D = null
var _weave_left: float = 0.0
var _weave_gap: float = 0.0
var _star_n: int = 0
var _stars: Array[Dictionary] = []
var _echoes: Array[Dictionary] = []
var _echo_gap: float = 0.0
var _broken: int = 0


func setup(p_player: Player) -> void:
	player = p_player
	current = self
	_hitter = SkillBase.new()
	_hitter.name = "FateHitter"
	_hitter.player = p_player
	_hitter.skill_id = "fate"
	add_child(_hitter)
	FX.item_broken.connect(_on_item_broken)
	player.get_skill_runner().skill_cast_started.connect(func(_i: int, _s: String, _d: Dictionary) -> void:
		if has(FateDefs.TEMPERANCE):
			_weave_left = Tuning.FATE_WEAVE_SEC)
	if RunState.build != null:
		RunState.build.fate_taken.connect(_on_fate_taken)


func _exit_tree() -> void:
	if current == self:
		current = null


func reset() -> void:
	stats.clear()
	_zone_cd = 3.0
	_zone_left = 0.0
	_weave_left = 0.0
	_star_n = 0
	_broken = 0
	_echoes.clear()
	for s: Dictionary in _stars:
		if is_instance_valid(s["node"]):
			(s["node"] as Node).queue_free()
	_stars.clear()
	if is_instance_valid(_zone_mesh):
		_zone_mesh.queue_free()
	_zone_mesh = null


# === 倍率 ===

static func has(id: String) -> bool:
	return RunState.build != null and RunState.build.has_fate(id)


static func damage_mult() -> float:
	if RunState.build == null or RunState.build.fates.is_empty() or not is_instance_valid(current):
		return 1.0
	var m: float = 1.0
	if has(FateDefs.EMPEROR):
		m *= Tuning.FATE_ZONE_DMG if current.in_zone() else Tuning.FATE_ZONE_OUT_DMG
	if has(FateDefs.HANGED):
		m *= 1.0 + Tuning.FATE_HANGED_MAX * current.hanged_ratio()
	return m


## 倒吊人：血量九成以上没有加成，掉到一成拿满
func hanged_ratio() -> float:
	return clampf((0.9 - float(player.hp) / maxf(float(player.max_hp), 1.0)) / 0.8, 0.0, 1.0)


static func hurt_mult() -> float:
	var m: float = 1.0
	if has(FateDefs.EMPRESS):
		m *= Tuning.FATE_EMPRESS_HURT
	if has(FateDefs.EMPEROR) and is_instance_valid(current) and current.in_zone():
		m *= Tuning.FATE_ZONE_HURT
	return m


static func heal_cap() -> float:
	return Tuning.FATE_HANGED_HEAL_CAP if has(FateDefs.HANGED) else 1.0


static func skill_cd_mult() -> float:
	return Tuning.FATE_POPE_CD if has(FateDefs.HIEROPHANT) else 1.0


static func skill_dmg_mult() -> float:
	return Tuning.FATE_POPE_SKILL if has(FateDefs.HIEROPHANT) else 1.0


static func dash_cd_mult() -> float:
	return Tuning.FATE_MOON_DASH if has(FateDefs.MOON) else 1.0


static func xp_cost_mult() -> float:
	return Tuning.FATE_PRIESTESS_XP if has(FateDefs.PRIESTESS) else 1.0


## 血量上限的底线：恶魔能把上限压到平时的底线以下，换关时要认这个账
static func min_max_hp() -> int:
	return 40 if has(FateDefs.DEVIL) else Tuning.PLAYER_MAX_HP


func melee_mult() -> float:
	var m: float = 1.0
	if has(FateDefs.HIEROPHANT):
		m *= Tuning.FATE_POPE_MELEE
	if has(FateDefs.TEMPERANCE):
		m *= Tuning.FATE_WEAVE_DMG if _weave_left > 0.0 else Tuning.FATE_WEAVE_IDLE
	return m


## 左边栏小牌下面的一句状态
func get_note(id: String) -> String:
	match id:
		FateDefs.EMPEROR:
			return "圈内 ×2" if in_zone() else ("回圈里！" if _zone_left > 0.0 else "")
		FateDefs.HANGED:
			var k: int = roundi(Tuning.FATE_HANGED_MAX * hanged_ratio() * 100.0)
			return "+%d%%" % k if k > 0 else ""
		FateDefs.TEMPERANCE:
			return "近战！%d" % ceili(_weave_left) if _weave_left > 0.0 else ""
		FateDefs.STAR:
			return "%d/%d" % [_star_n, Tuning.FATE_STAR_HITS]
		FateDefs.EMPRESS:
			return "%d/%d" % [_broken, Tuning.FATE_EMPRESS_EVERY]
	return ""


func _count(k: String) -> void:
	stats[k] = int(stats.get(k, 0)) + 1


# === 拿牌的那一下 ===

func _on_fate_taken(id: String) -> void:
	if not is_instance_valid(player):
		return
	match id:
		FateDefs.DEVIL:
			player.max_hp = maxi(40, roundi(float(player.max_hp) * Tuning.FATE_DEVIL_HP))
			player.hp = mini(player.hp, player.max_hp)
			player.hp_changed.emit(player.hp, player.max_hp)
			for i: int in range(Tuning.FATE_DEVIL_PICKS):
				RunState.build.request_item_choice("恶魔的预付款")
		FateDefs.HANGED:
			player.hp = mini(player.hp, roundi(float(player.max_hp) * Tuning.FATE_HANGED_HEAL_CAP))
			player.hp_changed.emit(player.hp, player.max_hp)


# === 每帧 ===

func _physics_process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	if RunState.build == null or RunState.run_ended or not is_instance_valid(player) or RunState.build.fates.is_empty():
		return
	_weave_left = maxf(0.0, _weave_left - delta)
	_weave_gap = maxf(0.0, _weave_gap - delta)
	_echo_gap = maxf(0.0, _echo_gap - delta)
	_step_zone(delta)
	_step_stars(delta)
	_step_echoes(delta)


# --- IV 皇帝：圈地 ---

func in_zone() -> bool:
	return _zone_left > 0.0 and Vector2(player.global_position.x - _zone_at.x, player.global_position.z - _zone_at.z).length() <= Tuning.FATE_ZONE_RADIUS


func _step_zone(delta: float) -> void:
	if not has(FateDefs.EMPEROR):
		return
	if _zone_left > 0.0:
		_zone_left -= delta
		if is_instance_valid(_zone_mesh):
			var m := _zone_mesh.material_override as ShaderMaterial
			m.set_shader_parameter("left", clampf(_zone_left / Tuning.FATE_ZONE_SEC, 0.0, 1.0))
			m.set_shader_parameter("inside", 1.0 if in_zone() else 0.0)
		if _zone_left <= 0.0 and is_instance_valid(_zone_mesh):
			_zone_mesh.queue_free()
			_zone_mesh = null
		return
	_zone_cd -= delta
	if _zone_cd > 0.0 or player.is_airborne() or _hitter.find_next_enemy(player.global_position, 9.0, {}) == null:
		return
	claim_zone()


func claim_zone() -> void:
	_zone_cd = Tuning.FATE_ZONE_EVERY
	_zone_left = Tuning.FATE_ZONE_SEC
	_zone_at = player.global_position
	_count("zone")
	var parent: Node3D = ArcanaFX.layer(player)
	if parent != null:
		var q := QuadMesh.new()
		q.size = Vector2(2.0, 2.0)
		q.orientation = PlaneMesh.FACE_Y
		var m := ShaderMaterial.new()
		m.shader = preload("res://cards/fate_zone.gdshader")
		_zone_mesh = MeshInstance3D.new()
		_zone_mesh.mesh = q
		_zone_mesh.material_override = m
		_zone_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(_zone_mesh)
		_zone_mesh.global_position = Vector3(_zone_at.x, FX.sample_ground_y(_zone_at, 0.0) + 0.08, _zone_at.z)
		var r: float = Tuning.FATE_ZONE_RADIUS / 0.86
		_zone_mesh.scale = Vector3(0.2, 1.0, 0.2)
		_zone_mesh.create_tween().tween_property(_zone_mesh, "scale", Vector3(r, 1.0, r), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	FX.spawn_popup(player.global_position + Vector3(0.0, 2.2, 0.0), "这块地归我！", true, Color("#e0a92e"))
	SFX.play("sledge_slam", -3.0, 1.2)
	FX.add_trauma(0.2)


# --- XIV 节制 ---

## 近战打中了（一次挥击只算一下）
func on_melee_connect() -> void:
	if not has(FateDefs.TEMPERANCE) or _weave_gap > 0.0:
		return
	_weave_gap = 0.2 # 电锯一秒二十下，不能让它把冷却刷没
	_count("weave")
	var run: SkillRunner = player.get_skill_runner()
	if is_instance_valid(run):
		run.tick_cooldowns(Tuning.FATE_WEAVE_REFUND)


# --- XVII 星星 ---

## 主角自己打中敌人（塔罗自动打的不算）
func on_hit(target: Node3D) -> void:
	if _busy or not has(FateDefs.STAR) or not is_instance_valid(target):
		return
	_star_n += 1
	if _star_n < Tuning.FATE_STAR_HITS:
		return
	_star_n = 0
	_drop_star(target)


func _drop_star(target: Node3D) -> void:
	var parent: Node3D = ArcanaFX.layer(player)
	if parent == null or _stars.size() >= 6:
		return
	_count("star")
	var node := Node3D.new()
	parent.add_child(node)
	var head := MeshInstance3D.new()
	head.mesh = _star_mesh()
	head.material_override = ArcanaFX._flat_mat(Color("#ffd65c"), 2.0)
	head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head.rotation_degrees.x = -40.0
	node.add_child(head)
	var tail := MeshInstance3D.new()
	tail.mesh = ArcanaFX._ribbon([Vector3.ZERO, Vector3(1.5, 3.6, -0.6)], 0.26)
	tail.material_override = ArcanaFX._flat_mat(Color(1.0, 0.92, 0.66, 0.6), 1.6)
	tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(tail)
	node.global_position = target.global_position + Vector3(5.0, 12.0, -2.0)
	_stars.append({"node": node, "foe": target, "to": target.global_position, "from": node.global_position, "t": 0.0})
	SFX.play("perfect_dodge", -6.0, 1.6)


static var _star_cache: ArrayMesh = null


static func _star_mesh() -> ArrayMesh:
	if _star_cache != null:
		return _star_cache
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(16):
		var a0: float = TAU * float(i) / 16.0
		var a1: float = TAU * float(i + 1) / 16.0
		var r0: float = [0.85, 0.24, 0.5, 0.24][i % 4]
		var r1: float = [0.85, 0.24, 0.5, 0.24][(i + 1) % 4]
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(Vector3(sin(a0) * r0, cos(a0) * r0, 0.0))
		st.add_vertex(Vector3(sin(a1) * r1, cos(a1) * r1, 0.0))
	_star_cache = st.commit()
	return _star_cache


func _step_stars(delta: float) -> void:
	for i: int in range(_stars.size() - 1, -1, -1):
		var s: Dictionary = _stars[i]
		if not is_instance_valid(s["node"]):
			_stars.remove_at(i)
			continue
		if is_instance_valid(s["foe"]):
			s["to"] = (s["foe"] as Node3D).global_position
		s["t"] = float(s["t"]) + delta / 0.42
		var p: float = clampf(float(s["t"]), 0.0, 1.0)
		var node: Node3D = s["node"] as Node3D
		node.global_position = (s["from"] as Vector3).lerp((s["to"] as Vector3) + Vector3(0.0, 0.5, 0.0), p * p)
		(node.get_child(0) as Node3D).rotate_object_local(Vector3.BACK, delta * 14.0)
		if p < 1.0:
			continue
		_stars.remove_at(i)
		node.queue_free()
		var at: Vector3 = s["to"] as Vector3
		var r: float = Tuning.FATE_STAR_RADIUS
		FX.spawn_landing_ring(at, r)
		FX.spawn_p5_slam(at, r, true)
		FX.spawn_sparks(at + Vector3(0.0, 0.4, 0.0), Vector3.UP, 30, Color("#ffd65c"))
		FX.add_trauma(0.35)
		SFX.play("bomb_explode", -6.0, 1.5)
		_area(at, r, _dmg(Tuning.FATE_STAR_DMG), 2.6, 0.8, "流星", Color("#ffb21e"))
		_busy = true
		_hitter.hit_breakables_and_walls_in_radius(at, r * 0.8, 10, 3, 2.4)
		_busy = false


# --- XVIII 月亮 ---

func on_melee_swing(dir: Vector3, rng: float, arc_deg: float, base_dmg: int) -> void:
	if not has(FateDefs.MOON) or _echo_gap > 0.0:
		return
	_echo_gap = 0.18
	var tex: Texture2D = null
	if player._char_sprite != null:
		tex = player._char_sprite.capture_ghost_texture()
	_echoes.append({"at": player.global_position, "dir": dir, "rng": rng, "arc": arc_deg, "dmg": base_dmg, "t": Tuning.FATE_MOON_DELAY, "tex": tex,
		"sp": player._char_sprite.get_sprite_world_position() if player._char_sprite != null else player.global_position})


func _step_echoes(delta: float) -> void:
	for i: int in range(_echoes.size() - 1, -1, -1):
		var e: Dictionary = _echoes[i]
		e["t"] = float(e["t"]) - delta
		if float(e["t"]) > 0.0:
			continue
		_echoes.remove_at(i)
		_play_echo(e)


func _play_echo(e: Dictionary) -> void:
	_count("echo")
	var col := Color("#8fb6ff")
	var at: Vector3 = e["at"] as Vector3
	var dir: Vector3 = e["dir"] as Vector3
	var rng: float = float(e["rng"])
	var half: float = deg_to_rad(clampf(float(e["arc"]) * 0.5, 30.0, 180.0))
	if e["tex"] != null:
		FX.spawn_dash_ghost(e["sp"] as Vector3, e["tex"] as Texture2D, player._char_sprite.get_sprite_pixel_size(), col, 0.75, 0.34)
	ArcanaFX.sword_fan(ArcanaFX.layer(player), at, dir, rng, minf(half, PI * 0.6), col)
	var amount: int = maxi(1, roundi(float(_scaled(int(e["dmg"]))) * Tuning.FATE_MOON_DMG * melee_mult()))
	_busy = true
	for cop: Police in _hitter.police_in_radius(at, rng + 0.4):
		var d: Vector3 = _hitter.get_flat_dir(at, cop.global_position, dir)
		if dir.angle_to(d) <= half + 0.2:
			_hitter.hit_police(cop, d, amount, 1.4, 0.35, 0, false, "影 %d" % amount, col)
	_hitter.hit_all_bosses_in_radius(at + dir * rng * 0.5, rng * 0.75, amount, "影")
	_hitter.hit_breakables_and_walls_in_radius(at + dir * rng * 0.6, rng * 0.5, amount, 1, 1.6)
	_busy = false


# --- III 皇后 ---

func _on_item_broken(pos: Vector3, _big: bool) -> void:
	if not has(FateDefs.EMPRESS) or RunState.run_ended:
		return
	_broken += 1
	if _broken < Tuning.FATE_EMPRESS_EVERY:
		return
	_broken = 0
	_count("fruit")
	FX.spawn_pickup_item(pos + Vector3(0.0, 0.7, 0.0), PickupItem.KIND_FRUIT, Vector3(randf_range(-1.5, 1.5), 4.0, randf_range(-1.5, 1.5)))


func eat_fruit() -> void:
	_count("eat")
	if player.can_heal():
		var got: int = player.heal(maxi(1, roundi(float(player.max_hp) * Tuning.FATE_EMPRESS_HEAL)))
		FX.spawn_popup(player.global_position + Vector3(0.0, 1.9, 0.0), "+%d HP" % got, false, Color("#e2434b"))
	else:
		player.max_hp += Tuning.FATE_EMPRESS_GROW
		player.hp += Tuning.FATE_EMPRESS_GROW
		player.hp_changed.emit(player.hp, player.max_hp)
		FX.spawn_popup(player.global_position + Vector3(0.0, 1.9, 0.0), "血量上限 +%d" % Tuning.FATE_EMPRESS_GROW, false, Color("#e2434b"))
	SFX.play("item_select", -6.0, 1.2)


# === 伤害 ===

func _scaled(base: int) -> int:
	return maxi(1, RunState.build.compute_attack_damage(base))


func _dmg(base: int) -> int:
	return _scaled(maxi(1, roundi(float(base) * (1.0 + Tuning.ARC_LEVEL_SCALE * float(Investigation.wanted_level - 1)))))


func _area(at: Vector3, r: float, amount: int, kb: float, stun: float, label: String, col: Color) -> void:
	_busy = true
	var n: int = 0
	for cop: Police in _hitter.police_in_radius(at, r):
		_hitter.hit_police(cop, _hitter.get_flat_dir(at, cop.global_position), amount, kb, stun, 0, false, "%s %d" % [label, amount] if n < 3 else "", col)
		n += 1
	_hitter.hit_all_bosses_in_radius(at, r, amount, label)
	_busy = false


func is_busy() -> bool:
	return _busy
