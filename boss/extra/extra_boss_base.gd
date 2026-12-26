class_name ExtraBossBase
extends CharacterBody3D
## 新 Boss 共用底子：血量、受击、预警、飞行物、水洼、冲刺/跳跃、台词气泡。
## 子类只写造型和招式。所有延时都走 _after()，死亡时一次清空，不会有残留招式。

signal battle_started(max_hp: int)
signal hp_changed(cur_hp: int, max_hp: int)
signal phase2_started()
signal defeated(world_pos: Vector3)

enum State { INTRO, CHASE, ATTACK, RECOVER, CUT, DEAD }
enum Shape { CIRCLE, RECT, CONE, RING } # 顺序和 DangerZone.Shape 一致

const ZONE_SHADER: Shader = preload("res://boss/extra/warn_zone.gdshader")
const POOL_SHADER: Shader = preload("res://boss/extra/liquid_pool.gdshader")
const RED := Color("#e0122b")
const INK := Color("#15120f")
const CREAM := Color("#fff3dc")

# --- 子类在 _init 里改 ---
var kind: String = ""
var src_prefix: String = "extra" # 伤害来源名前缀
var art_dir: String = ""
var sprite_height: float = 3.0 # idle 图对应的身高（米）
var pose_scale: Dictionary = {} # 某些姿势图里人画小了，单独放大
var hit_radius: float = 1.1
var move_speed: float = 3.8
var punch: float = 1.0 # 伤害倍率：关底大 Boss 更疼
var tempo: float = 1.0 # 喘息倍率：越小出招越密
var keep_dist: float = 2.6 # 追到这么近就停
var think_min: float = 0.55
var think_max: float = 1.0
var zone_tint: Color = RED
var fallback_color: Color = Color("#c8102e")

var hp: int = 1
var max_hp: int = 1
var phase: int = 1

var _player: Node3D
var _bounds: Rect2
var _world: Node
var _state: int = State.INTRO
var _timer: float = 1.4
var _queue: Array[Dictionary] = [] # {t, cb}
var _zones: Array[Dictionary] = []
var _projs: Array[Dictionary] = []
var _pools: Array[Dictionary] = []
var _motion: Dictionary = {}
var _extras: Array[Node] = [] # 挂在场景里的装饰，自己不在了要收掉
var _pivot: Node3D
var _sprite: Sprite3D
var mad_scale: float = 1.0 # 发狂那套模型比平时高多少
var _rig: BossRig = null # 立体模型（--boss3d 才有），有它时贴图藏起来只当参照
var _last_pos: Vector3 = Vector3.ZERO
var _rig_speed: float = 0.0
var _turn_off: float = 0.0 # 侧着走时下半身朝着走的方向，上半身还盯着人
var _step_sign: float = 1.0 # 倒着退时步子也倒着迈
var _see_through: float = 1.0
var _shadow: MeshInstance3D
var _bubble: Label3D
var _bubble_left: float = 0.0
var _tex: Dictionary = {}
var _pose: String = ""
var _px: float = 0.004
var _flash: float = 0.0
var _hurt_at: Node3D = null # 打中的是分出去的身子：伤害数字从那边冒
var _air: float = 0.0
var _squash: float = 0.0
var _walk: float = 0.0
var _last_attack: String = ""
var _pending_phase2: bool = false
var _forced: PackedStringArray = [] # 启动参数 --boss-move=招式1,招式2：只按顺序出这几招，验收和录像用
var _forced_i: int = 0


# === 子类要写的 ===
func _on_intro() -> void:
	pass


func _choose_attack(_dist: float) -> String:
	return ""


func _start_attack(_id: String) -> void:
	_finish(0.6)


func _on_phase2() -> void:
	pass


func _on_tick(_delta: float) -> void:
	pass


# === 游戏接口 ===
func setup(p_player: Node3D, p_bounds: Rect2, spawn_pos: Vector3, p_world: Node) -> void:
	_player = p_player
	_bounds = p_bounds
	_world = p_world
	global_position = _ground(_clamp_pos(spawn_pos))
	max_hp = Investigation.boss_hp(kind, int(ExtraBosses.get_def(kind)["base_hp"]), 1.0, float(get_meta("boss_multiplier", 1.0)))
	hp = max_hp
	battle_started.emit(max_hp)
	_on_intro()
	_enter_scene()


## 出场：从天上砸下来
func _enter_scene() -> void:
	_air = 9.0
	var tw: Tween = create_tween()
	tw.tween_property(self, "_air", 0.0, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		_impact(global_position, 4.0, 0.5)
		_squash = 1.0)


func _ready() -> void:
	add_to_group(&"maodie_boss")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--boss-move="):
			_forced = arg.trim_prefix("--boss-move=").split(",", false)
	collision_layer = 128
	collision_mask = 0
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = hit_radius
	cap.height = maxf(3.0, hit_radius * 2.0)
	col.shape = cap
	col.position.y = 1.5
	add_child(col)

	_shadow = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = hit_radius * 1.05
	disc.bottom_radius = hit_radius * 1.05
	disc.height = 0.02
	_shadow.mesh = disc
	_shadow.material_override = _flat(Color(0.05, 0.04, 0.06, 0.45), 1.0)
	_shadow.position.y = 0.05
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow)

	_pivot = Node3D.new()
	_pivot.scale.y = PoliceSprite.VIEW_TALL # 俯角变大后站着的图显扁，补回来
	add_child(_pivot)
	_sprite = Sprite3D.new()
	_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_sprite.shaded = false
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sprite.render_priority = 6
	_pivot.add_child(_sprite)
	var idle: Texture2D = _get_tex("idle")
	if idle != null:
		_px = sprite_height / float(idle.get_height())
	_set_pose("idle")
	var model: String = art_dir + "/model.glb"
	if BossRig.enabled() and ResourceLoader.exists(model):
		_rig = BossRig.new()
		_pivot.add_child(_rig)
		_rig.setup(load(model) as PackedScene, sprite_height, 0.0, src_prefix)
		_sprite.layers = 0
	elif BossRig.enabled() and ResourceLoader.exists(art_dir + "/doll.glb"): # 老 Boss：一整块的模型
		_rig = BossDoll.new()
		_pivot.add_child(_rig)
		_rig.setup(load(art_dir + "/doll.glb") as PackedScene, sprite_height, 0.0, src_prefix)
		_sprite.layers = 0
		if art_dir.contains("art_boss"): # 关底那几位侧面薄，别转太多
			(_rig as BossDoll).turn_lim = 0.42 if src_prefix == "lily" else 0.80 # 夫人的荷叶伞转过来会挡脸
		if ResourceLoader.exists(art_dir + "/doll_mad.glb"): # 发狂是另一套模型
			(_rig as BossDoll).add_mad(load(art_dir + "/doll_mad.glb") as PackedScene, sprite_height * mad_scale)
	elif BossRig.enabled() and _toy_body() != null: # 零件搭的
		_rig = ToyRig.of(_toy_body())
		_pivot.add_child(_rig)
		_rig.setup(null, sprite_height, 0.0, src_prefix)
		_sprite.layers = 0

	_bubble = _label("", CREAM, INK, 60, 0.0105)
	_bubble.position.y = sprite_height + 0.75
	_bubble.visible = false
	add_child(_bubble)


## 贴图 Boss 的立体版如果是用零件搭的，就在这里给出来
func _toy_body() -> ToyBody:
	return null


func _exit_tree() -> void:
	_clear_all()


func is_defeated() -> bool:
	return _state == State.DEAD


func is_invulnerable() -> bool:
	return _state == State.INTRO or _state == State.CUT or _state == State.DEAD


func get_hit_radius() -> float:
	return hit_radius


func is_telegraphing_near(pos: Vector3) -> bool:
	for z: Dictionary in _zones:
		if float(z["dur"]) - float(z["t"]) <= 0.4 and _in_zone(z, pos, 0.6):
			return true
	return false


func take_damage(amount: int, hit_dir: Vector3, hit_pos: Vector3, source_label: String = "", is_heavy: bool = false) -> bool:
	if amount <= 0 or is_invulnerable():
		return false
	amount = BossGuard.trim(self, amount, max_hp)
	hp = maxi(0, hp - amount)
	_squash = maxf(_squash, 0.45 if is_heavy else 0.22)
	HitFeel.boss_hit(self, [_sprite], _sprite, sprite_height, hit_dir, hit_pos - hit_dir * hit_radius * 0.7, is_heavy)
	# 数字往旁边跳，别盖住头顶的台词
	var hurt: Node3D = _hurt_at if is_instance_valid(_hurt_at) else self
	FX.spawn_popup(hurt.global_position + Vector3((hit_radius + 0.9) * (1.0 if randf() < 0.5 else -1.0), sprite_height * 0.45, 0.0), "%s -%d" % [source_label, amount], is_heavy)
	SFX.boss_hurt(kind, amount, is_heavy)
	hp_changed.emit(hp, max_hp)
	if hp <= 0:
		_die()
	elif phase == 1 and hp * 2 <= max_hp:
		phase = 2
		_pending_phase2 = true
	return true


# === 主循环 ===
static var _force_p2: bool = OS.get_cmdline_user_args().has("--boss-p2")


func _physics_process(delta: float) -> void:
	_tick_visual(delta)
	if _state == State.DEAD:
		return
	if not is_instance_valid(_player):
		return
	_tick_queue(delta)
	if _state == State.DEAD:
		return
	_tick_motion(delta)
	_tick_zones(delta)
	_tick_projs(delta)
	_tick_pools(delta)
	_on_tick(delta)
	_timer -= delta
	match _state:
		State.INTRO, State.CUT:
			if _timer <= 0.0:
				_state = State.CHASE
				_timer = 0.4
		State.CHASE:
			if phase == 1 and _force_p2: # 测试用：一上来就是二阶段
				phase = 2
				_pending_phase2 = true
			if _pending_phase2:
				_begin_phase2()
				return
			_chase(delta)
			if _timer <= 0.0:
				var id: String = _choose_attack(_dist(_player.global_position))
				if not _forced.is_empty():
					id = _forced[_forced_i % _forced.size()]
					_forced_i += 1
				if id != "":
					_last_attack = id
					_state = State.ATTACK
					_face(_player.global_position)
					_start_attack(id)
		State.RECOVER:
			if _timer <= 0.0:
				_state = State.CHASE
				_set_pose("idle")
				_timer = randf_range(think_min, think_max) * (0.65 if phase == 2 else 1.0) * tempo / StageRun.pace_rule()


func _chase(delta: float) -> void:
	var d: float = _dist(_player.global_position)
	if d > keep_dist:
		_set_pose(_move_pose())
		_face(_player.global_position)
		var spd: float = move_speed * (1.25 if phase == 2 else 1.0) * (1.5 if d > 11.0 else 1.0)
		global_position = _ground(_clamp_pos(global_position + _dir_to(_player.global_position) * spd * delta))
		_walk += delta * 11.0
	else:
		_set_pose("idle")
		_walk = 0.0


## 走路时用哪个姿势
func _move_pose() -> String:
	return "run"


func _begin_phase2() -> void:
	_pending_phase2 = false
	_state = State.CUT
	_timer = 1.9
	_clear_hazards()
	phase2_started.emit()
	FX.trigger_hitstop(0.12)
	_impact(global_position, 5.0, 0.65)
	SFX.play("enemy_windup", 3.0)
	for i: int in range(3):
		_after(0.3 * i, func() -> void:
			FX.spawn_landing_ring(global_position, 3.0 + i * 1.6)
			FX.spawn_sparks(global_position + Vector3.UP * 1.5, Vector3.UP, 16, zone_tint))
	_on_phase2()


## 一招打完，进入破绽
func _finish(recover: float) -> void:
	if _state == State.DEAD:
		return
	_state = State.RECOVER
	_timer = recover * (0.75 if phase == 2 else 1.0) * tempo / StageRun.pace_rule()


func _die() -> void:
	if _state == State.DEAD:
		return
	_state = State.DEAD
	_clear_all()
	_set_pose("idle")
	_air = 0.0
	FX.trigger_hitstop(0.16)
	FX.add_trauma(0.8)
	FX.spawn_explosion_vfx(global_position + Vector3.UP, 3.4, false)
	ArcanaFX.flash_light(get_parent() as Node3D, global_position + Vector3.UP * 2.0, zone_tint, 14.0, 12.0, 0.6)
	SFX.play("bomb_explode", 1.0)
	defeated.emit(global_position)
	var tw: Tween = create_tween()
	tw.tween_property(_pivot, "rotation:z", 1.35, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_interval(0.5)
	tw.tween_property(self, "scale", Vector3.ONE * 0.05, 0.3)
	tw.tween_callback(queue_free)


# === 延时 ===
func _after(sec: float, cb: Callable) -> void:
	_queue.append({"t": sec, "cb": cb})


func _tick_queue(delta: float) -> void:
	var due: Array[Callable] = []
	for i: int in range(_queue.size() - 1, -1, -1):
		_queue[i]["t"] = float(_queue[i]["t"]) - delta
		if float(_queue[i]["t"]) <= 0.0:
			due.push_front(_queue[i]["cb"] as Callable)
			_queue.remove_at(i)
	for cb: Callable in due:
		if _state == State.DEAD:
			return
		cb.call()


# === 预警区：画在哪就打在哪 ===
## p 用到的键：radius / inner / half_angle / width / length。长条和扇形从 pos 朝 dir 伸出去。
func _zone(shape: int, pos: Vector3, dir: Vector3, p: Dictionary, sec: float, dmg: int, key: String, on_done: Callable = Callable(), slow: float = 0.0) -> void:
	var z: Dictionary = p.duplicate()
	var flat_dir := Vector3(dir.x, 0.0, dir.z)
	z["shape"] = shape
	z["dir"] = flat_dir.normalized() if flat_dir.length_squared() > 0.0001 else Vector3.FORWARD
	z["pos"] = _ground(pos)
	z["t"] = 0.0
	z["dur"] = maxf(sec, 0.6) # 任何招都至少给 0.6 秒
	z["dmg"] = dmg
	z["key"] = key
	z["cb"] = on_done
	z["slow"] = slow

	var dz := DangerZone.new()
	dz.self_timed = false
	dz.make(shape, p, float(z["dur"]), p.get("tint", zone_tint))
	get_parent().add_child(dz)
	dz.global_position = (z["pos"] as Vector3) + Vector3.UP * 0.07
	var d: Vector3 = z["dir"]
	dz.rotation.y = atan2(d.x, d.z)
	z["node"] = dz
	z["mat"] = dz.mat
	_zones.append(z)


func _in_zone(z: Dictionary, at: Vector3, grow: float = 0.0) -> bool:
	var o: Vector3 = z["pos"]
	var v := Vector2(at.x - o.x, at.z - o.z)
	var d3: Vector3 = z["dir"]
	var fwd := Vector2(d3.x, d3.z)
	match int(z["shape"]):
		Shape.RECT:
			var along: float = v.dot(fwd)
			var side: float = absf(v.x * fwd.y - v.y * fwd.x)
			return along >= -grow and along <= float(z["length"]) + grow and side <= float(z["width"]) * 0.5 + grow
		Shape.CONE:
			var r: float = v.length()
			if r > float(z["radius"]) + grow:
				return false
			return r < 0.4 + grow or absf(fwd.angle_to(v)) <= float(z["half_angle"]) + grow / maxf(r, 0.5)
		Shape.RING:
			return v.length() <= float(z["radius"]) + grow and v.length() >= float(z.get("inner", 0.0)) - grow
	return v.length() <= float(z["radius"]) + grow


func _tick_zones(delta: float) -> void:
	for i: int in range(_zones.size() - 1, -1, -1):
		if i >= _zones.size():
			continue
		var z: Dictionary = _zones[i]
		z["t"] = float(z["t"]) + delta
		(z["node"] as DangerZone).set_progress(float(z["t"]) / float(z["dur"]))
		if float(z["t"]) < float(z["dur"]):
			continue
		_zones.remove_at(i)
		_fade_zone(z)
		var landed: bool = false
		if int(z["dmg"]) > 0 and _in_zone(z, _player.global_position):
			landed = _hit(int(z["dmg"]), z["pos"], String(z["key"]), float(z["slow"]))
		var cb: Callable = z["cb"]
		if cb.is_valid():
			cb.call(landed)
		if _state == State.DEAD:
			return


## 打出去的一瞬间整块亮一下再消失，玩家能看清刚才打到哪
func _fade_zone(z: Dictionary) -> void:
	var node: Node3D = z["node"]
	var mat: ShaderMaterial = z["mat"]
	if not is_instance_valid(node):
		return
	node.remove_from_group(DangerZone.GROUP)
	mat.set_shader_parameter("tint", Color(1.0, 0.86, 0.66))
	mat.set_shader_parameter("dots", Color(1.0, 0.86, 0.66))
	var tw: Tween = node.create_tween()
	tw.tween_method(func(k: float) -> void: mat.set_shader_parameter("fade", k), 1.0, 0.0, 0.16)
	tw.tween_callback(node.queue_free)


func _hit(dmg: int, from: Vector3, key: String, slow: float = 0.0) -> bool:
	if StageRun.active:
		dmg = roundi(dmg * StageRun.boss_damage_mult() * punch)
	return bool(_player.call("take_damage", dmg, from, 0.0, slow, 0.6 if slow > 0.0 else 1.0, false, "%s_%s" % [src_prefix, key]))


# === 飞行物 ===
## p：vel radius dmg key life，可选 spin(转速) gravity(竖直速度 vy 一起用) on_end(落地/到时) ghost(穿过玩家不消失) slow
func _proj(node: Node3D, pos: Vector3, p: Dictionary) -> Dictionary:
	get_parent().add_child(node)
	node.global_position = pos
	var d: Dictionary = p.duplicate()
	d["node"] = node
	d["t"] = 0.0
	_projs.append(d)
	return d


func _tick_projs(delta: float) -> void:
	for i: int in range(_projs.size() - 1, -1, -1):
		if i >= _projs.size():
			continue
		var p: Dictionary = _projs[i]
		var n: Node3D = p["node"]
		if not is_instance_valid(n):
			_projs.remove_at(i)
			continue
		p["t"] = float(p["t"]) + delta
		if p.has("steer"):
			(p["steer"] as Callable).call(p, delta)
		if p.has("gravity"):
			p["vel"] = (p["vel"] as Vector3) + Vector3.DOWN * float(p["gravity"]) * delta
		n.global_position += (p["vel"] as Vector3) * delta
		if p.has("spin"):
			n.rotate_y(float(p["spin"]) * delta)
		var gone: bool = float(p["t"]) >= float(p["life"])
		if int(p.get("dmg", 0)) > 0 and absf(n.global_position.y - _player.global_position.y - 0.9) < 1.6 and _flat_dist(n.global_position, _player.global_position) <= float(p["radius"]) + 0.35:
			if _hit(int(p["dmg"]), n.global_position, String(p["key"]), float(p.get("slow", 0.0))):
				gone = gone or not bool(p.get("ghost", false))
		if _state == State.DEAD:
			return
		if gone:
			_projs.erase(p)
			var on_end: Callable = p.get("on_end", Callable())
			if on_end.is_valid():
				on_end.call(n.global_position)
			if is_instance_valid(n):
				n.queue_free()


## 抛物线扔东西：正好 sec 秒后落到 to
func _lob(node: Node3D, from: Vector3, to: Vector3, sec: float, on_land: Callable, spin: float = 9.0) -> void:
	var g: float = 26.0
	var vel := (to - from) / sec
	vel.y = (to.y - from.y) / sec + 0.5 * g * sec
	_proj(node, from, {"vel": vel, "gravity": g, "life": sec, "spin": spin, "on_end": on_land})


# === 地上的水洼 ===
func _pool(pos: Vector3, radius: float, life: float, col: Color, dmg: int, key: String, slow: float) -> void:
	if _pools.size() >= 14:
		_drop_pool(0)
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * radius * 2.3
	mi.mesh = plane
	var mat := ShaderMaterial.new()
	mat.shader = POOL_SHADER
	mat.render_priority = 1
	mat.set_shader_parameter("fade", 1.0)
	mat.set_shader_parameter("tint", col)
	mat.set_shader_parameter("seed", randf() * 20.0)
	mat.set_shader_parameter("burn", 1.0 if key.contains("fire") else 0.0)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(mi)
	mi.global_position = _ground(pos) + Vector3.UP * (0.055 + 0.002 * float(_pools.size()))
	mi.scale = Vector3(0.2, 1.0, 0.2)
	var tw: Tween = mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pools.append({"node": mi, "mat": mat, "pos": pos, "r": radius, "left": life, "tick": 0.35, "dmg": dmg, "key": key, "slow": slow})


func _tick_pools(delta: float) -> void:
	for i: int in range(_pools.size() - 1, -1, -1):
		var p: Dictionary = _pools[i]
		p["left"] = float(p["left"]) - delta
		p["tick"] = float(p["tick"]) - delta
		if float(p["left"]) <= 0.0:
			_drop_pool(i)
			continue
		if float(p["tick"]) <= 0.0 and _flat_dist(p["pos"], _player.global_position) <= float(p["r"]):
			p["tick"] = 0.7
			_hit(int(p["dmg"]), p["pos"], String(p["key"]), float(p["slow"]))
			if _state == State.DEAD:
				return


func _drop_pool(i: int) -> void:
	var p: Dictionary = _pools[i]
	_pools.remove_at(i)
	var node: Node3D = p["node"]
	if is_instance_valid(node):
		var tw: Tween = node.create_tween()
		var pm: ShaderMaterial = p["mat"]
		tw.tween_method(func(k: float) -> void: pm.set_shader_parameter("fade", k), 1.0, 0.0, 0.3)
		tw.tween_callback(node.queue_free)


# === 卡走位：脚下砸一个，跑的前头、侧面、更远处也砸，几下连起来把路堵窄 ===
## 掉下来的碎块长什么样：前缀 → [形状, 颜色, 大小]
const RUBBLE := {
	"plaster": ["cone", Color("#f0ece2"), 1.0], "pop": ["ball", Color("#ff4f9a"), 0.75], "dragon": ["ball", Color("#17171a"), 0.65],
	"gridman": ["box", Color("#d9261c"), 1.3], "moon": ["ball", Color("#ffd24a"), 0.65], "lily": ["ball", Color("#e87fa0"), 0.75],
	"wave": ["ball", Color("#2f6fa8"), 0.85], "negative": ["tube", Color("#1b1b1f"), 0.9], "compass": ["cone", Color("#f3f0e4"), 0.8],
	"doodle": ["cone", Color("#ff6a4d"), 0.9], "misprint": ["box", Color("#f0605a"), 1.1], "heat": ["ball", Color("#ff7a2e"), 0.75],
	"mountain": ["box", Color("#a8694a"), 1.25], "sign": ["ball", Color("#fff0a0"), 0.6], "amoeba": ["ball", Color("#c9f06a"), 0.75],
	"shadow": ["ball", Color("#1c1826"), 0.8], "illusion": ["ball", Color("#f4f4f4"), 0.8], "client": ["box", Color("#ffe36e"), 1.1],
	"inker": ["cone", Color("#16130f"), 0.9], "half": ["box", Color("#8d8478"), 1.2], "daxia": ["tube", Color("#7a4a2a"), 0.8],
	"baller": ["box", Color("#bfe9ff"), 1.0],
	"clock": ["ball", Color("#f6b92e"), 0.8], "vend": ["tube", Color("#3fb6e8"), 1.0], "chat": ["box", Color("#ffffff"), 1.0], "eraser": ["box", Color("#ff9fb8"), 1.1],
}

func _vel() -> Vector3:
	var v: Vector3 = (_player as CharacterBody3D).velocity if _player is CharacterBody3D else Vector3.ZERO
	return Vector3(v.x, 0.0, v.z)


## 玩家正往哪跑；站着不动就当他下一步要绕着我走
func _run_dir() -> Vector3:
	var v: Vector3 = _vel()
	return v.normalized() if v.length() > 1.5 else _dir_to(_player.global_position).rotated(Vector3.UP, 1.3 if posmod(_last_attack.length(), 2) == 0 else -1.3)


func _fit(p: Vector3) -> Vector3:
	return _ground(_clamp_pos(p))


## 第 i 下落在哪：0 脚下 1 跑的前头 2 侧面 3 斜前方更远
func _aim(i: int) -> Vector3:
	return FarDrops.spot(i, _player.global_position, _vel(), global_position, _fit)


func _rubble_look() -> Array:
	return RUBBLE.get(src_prefix, ["box", zone_tint, 1.1])


## 掉一块下来砸 at
func _rubble(at: Vector3, r: float, dmg: int, key: String, sec: float = 1.0) -> void:
	_proj(FarDrops.chunk(_rubble_look()), at + Vector3.UP * 14.0, {"vel": Vector3.DOWN * 14.0 / sec, "life": sec, "spin": 3.0})
	_zone(Shape.CIRCLE, at, Vector3.FORWARD, {"radius": r}, sec, dmg, key, func(_l: bool) -> void:
		FarDrops.land_fx(at, r, _rubble_look()[1]))


## 主招砸脚下的同时，前头、侧面、更远处再落 n 块。第一幅画的一阶段少一块，给新手留条路
func _box_in(n: int, dmg: int = 11, wait: float = 0.22, r: float = 1.8) -> void:
	if StageRun.active and StageRun.index == 0 and phase == 1:
		n -= 1
	for i: int in range(n):
		_after(wait + 0.16 * i, func() -> void:
			var k: int = i + 1 if i < 3 else i + 2
			_rubble(_aim(k), r, dmg, "rubble"))


## 围一圈落下来，朝场子中间那边留个口子；圈里头晚半拍再砸圈心，逼着从口子出去
func _pen(dmg: int = 12, reach: float = 6.2, sec: float = 1.15, r: float = 1.8) -> void:
	var c: Vector3 = _fit(_player.global_position)
	var mid: Vector2 = _bounds.get_center()
	var hole := Vector3(mid.x - c.x, 0.0, mid.y - c.z)
	hole = hole.normalized().rotated(Vector3.UP, randf_range(-0.7, 0.7)) if hole.length() > 5.0 else _run_dir().rotated(Vector3.UP, PI * 0.5 if randf() < 0.5 else -PI * 0.5)
	var n: int = roundi(TAU * reach / (r * 1.75))
	var a0: float = atan2(hole.x, hole.z)
	for i: int in range(n):
		var a: float = a0 + TAU * (i + 0.5) / n
		if absf(wrapf(a - a0, -PI, PI)) < 0.52:
			continue
		var p: Vector3 = c + Vector3(sin(a), 0, cos(a)) * reach
		if not _bounds.grow(-0.4).has_point(Vector2(p.x, p.z)):
			continue
		_after(0.025 * i, _rubble.bind(_ground(p), r, dmg, "pen", sec))
	_after(0.55, func() -> void: _rubble(_fit(_player.global_position), r + 0.5, dmg + 2, "pen", sec - 0.15))


# === 位移 ===
func _move_to(to: Vector3, sec: float, height: float, on_done: Callable, ghost_col: Color = Color.TRANSPARENT) -> void:
	_face(to)
	_motion = {"from": global_position, "to": _ground(_clamp_pos(to)), "t": 0.0, "dur": maxf(sec, 0.01), "h": height, "cb": on_done, "ghost": ghost_col, "gt": 0.0}


func _tick_motion(delta: float) -> void:
	if _motion.is_empty():
		return
	var m: Dictionary = _motion
	m["t"] = float(m["t"]) + delta
	var k: float = clampf(float(m["t"]) / float(m["dur"]), 0.0, 1.0)
	global_position = (m["from"] as Vector3).lerp(m["to"], k)
	_air = sin(k * PI) * float(m["h"])
	m["gt"] = float(m["gt"]) - delta
	if (m["ghost"] as Color).a > 0.0 and float(m["gt"]) <= 0.0:
		m["gt"] = 0.035
		_ghost(m["ghost"])
	if k >= 1.0:
		_motion = {}
		_air = 0.0
		var cb: Callable = m["cb"]
		if cb.is_valid():
			cb.call()


func _ghost(col: Color) -> void:
	if _rig != null:
		return # 残影用的是旧贴图，立体版不放
	if _sprite.texture == null:
		return
	var g := Sprite3D.new()
	g.texture = _sprite.texture
	g.pixel_size = _sprite.pixel_size
	g.flip_h = _sprite.flip_h
	g.offset = _sprite.offset
	g.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	g.shaded = false
	g.modulate = col
	g.render_priority = 4
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(g)
	g.global_position = _sprite.global_position
	var tw: Tween = g.create_tween()
	tw.tween_property(g, "modulate:a", 0.0, 0.26)
	tw.tween_callback(g.queue_free)


# === 画面 ===
func _get_tex(pose: String) -> Texture2D:
	if not _tex.has(pose):
		var path: String = "%s/%s.png" % [art_dir, pose]
		_tex[pose] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _tex[pose] as Texture2D


func _set_pose(pose: String) -> void:
	if _rig != null:
		_rig.play(pose)
	if pose == _pose:
		return
	var tex: Texture2D = _get_tex(pose)
	if tex == null:
		tex = _get_tex("idle")
	_pose = pose
	if tex == null:
		return
	_sprite.texture = tex
	_sprite.pixel_size = _px * float(pose_scale.get(pose, 1.0))
	_sprite.offset = Vector2(0.0, float(tex.get_height()) * 0.5) # 脚底对齐地面
	_squash = maxf(_squash, 0.3)


func _face(at: Vector3) -> void:
	var dx: float = at.x - global_position.x
	if absf(dx) > 0.15:
		_sprite.flip_h = dx < 0.0


func _tick_visual(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta)
	_squash = move_toward(_squash, 0.0, delta * 3.2)
	var s: float = sin(_squash * PI * 2.0) * 0.12 * _squash
	var breathe: float = sin(float(Time.get_ticks_msec()) * 0.004) * 0.012
	_pivot.scale = Vector3(1.0 + s, (1.0 - s + breathe) * PoliceSprite.VIEW_TALL, 1.0) # 以前这里把补高冲掉了，贴图 Boss 看着像被压扁
	_pivot.position.y = _air + absf(sin(_walk)) * 0.16
	if _rig != null: # 颠步和呼吸是给贴图用的，立体版有自己的骨骼动作
		_pivot.scale = Vector3.ONE
		_pivot.position.y = _air
	_sprite.modulate = Color(3.0, 2.6, 2.4) if _flash > 0.0 else (Color(1.0, 0.9, 0.88) if phase == 2 else Color.WHITE)
	# 主角走到身后被挡住时，Boss 变半透明
	var rel: Vector3 = _player.global_position - global_position if is_instance_valid(_player) else Vector3.ZERO
	var hidden: bool = StageRun.active and rel.z < -0.2 and rel.z > -sprite_height * 0.9 and absf(rel.x) < sprite_height * 0.38
	_see_through = move_toward(_see_through, 0.5 if hidden else 1.0, 0.06)
	_sprite.modulate.a = _see_through
	if _rig != null:
		var mv: Vector3 = global_position - _last_pos
		_last_pos = global_position
		mv.y = 0.0
		_rig_speed = lerpf(_rig_speed, minf(mv.length() / maxf(delta, 0.001), 8.0), 0.2)
		var face: float = atan2(rel.x, rel.z)
		var off: float = 0.0
		if mv.length() > 0.004 and _air < 0.1:
			off = wrapf(atan2(mv.x, mv.z) - face, -PI, PI)
			_step_sign = -1.0 if absf(off) > 1.95 else 1.0
			if _step_sign < 0.0:
				off = wrapf(off + PI, -PI, PI)
			off = clampf(off, -1.05, 1.05) * clampf(_rig_speed / 2.0, 0.0, 1.0)
		_turn_off = lerpf(_turn_off, off, 1.0 - exp(-9.0 * delta))
		_rig.tick(minf(delta, 0.05), _rig_speed * _step_sign if _air < 0.1 else 0.0, face + _turn_off, -_turn_off)
		_rig.position = _sprite.position
		# 受击的闪色和后仰写在贴图上，照抄过来
		var ov: ShaderMaterial = _sprite.material_overlay as ShaderMaterial
		_rig.place(_sprite.rotation.z, ov.get_shader_parameter("col") as Color if ov != null else Color(1, 1, 1, 0), _see_through, phase == 2, _player.global_position + Vector3.UP * 0.8 if is_instance_valid(_player) else Vector3.ZERO)
	_shadow.scale = Vector3.ONE * clampf(1.0 - _air * 0.07, 0.35, 1.0)
	if _bubble_left > 0.0:
		_bubble_left -= delta
		_bubble.position.y = sprite_height + 0.75 + _air
		if _bubble_left <= 0.0:
			_bubble.visible = false


func _say(text: String, sec: float = 1.8, col: Color = CREAM) -> void:
	if StageRun.active and is_instance_valid(_world):
		# 顶上横幅正在喊同一句话时，头上就不再重复一遍
		var hud: Node = _world.call("get_hud") if _world.has_method("get_hud") else null
		var bar: BossBarHud = hud.call("get_boss_bar_hud") as BossBarHud if hud != null else null
		if bar != null and bar.is_banner_active():
			return
		var cam: Camera3D = get_viewport().get_camera_3d()
		var flow: Variant = _world.get("_stage_flow")
		if cam != null and flow is StageFlow and is_instance_valid(flow) and not cam.is_position_in_frustum(_bubble.global_position):
			(flow as StageFlow).get_ui().toast("%s：%s" % [kind, text.replace("\n", " ")], minf(sec, 2.0)) # 人不在画面里，喊的话放到屏幕上
			return
	_bubble.text = text
	_bubble.modulate = col
	_bubble.visible = true
	_bubble_left = sec
	_bubble.scale = Vector3.ONE * 0.4
	var tw: Tween = _bubble.create_tween()
	tw.tween_property(_bubble, "scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## 砸地：气浪、碎石、震屏，顺手砸坏附近的东西
func _impact(pos: Vector3, radius: float, trauma: float, smash: bool = true) -> void:
	FX.spawn_p5_slam(pos, radius)
	FX.spawn_landing_ring(pos, radius)
	FX.spawn_dust(pos + Vector3.UP * 0.2, Vector3.UP, 14, Palette.RUBBLE_DUST, Vector3(radius * 0.45, 0.15, radius * 0.45))
	FX.add_trauma(trauma)
	_impact_sound(radius)
	if smash:
		_smash_props(pos, radius * 0.8)


func _impact_sound(_radius: float) -> void:
	SFX.play("sledge_slam", 1.0)


func _smash_props(pos: Vector3, radius: float) -> void:
	var near: Dictionary = SpatialQuery.nearby_targets(get_world_3d(), pos, radius, radius)
	for b_v: Variant in (near["breakables"] as Array):
		if not is_instance_valid(b_v) or not (b_v is Node3D):
			continue
		var b: Node3D = b_v
		if bool(b.call("is_broken")) or int(b.get(&"mat_type")) in [BreakableMaterials.Type.CAR, BreakableMaterials.Type.POLICE_CAR, BreakableMaterials.Type.NEWS_VAN, BreakableMaterials.Type.CAMERA]:
			continue # 车留给玩家砸，免得 Boss 自己把街炸了
		var dir: Vector3 = b.global_position - pos
		dir.y = 0.0
		b.call("take_hit", maxi(int(b.get(&"max_hp")), 12), dir.normalized() if dir.length_squared() > 0.01 else Vector3.FORWARD, b.global_position + Vector3.UP * 0.5, false, 2.0, true)


func _ball_mesh(radius: float, col: Color, tex: Texture2D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = 18
	s.rings = 10
	mi.mesh = s
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.albedo_texture = tex
	m.roughness = 0.7
	mi.material_override = m
	return mi


func _art_sprite(pose: String, height: float) -> Sprite3D:
	var sp := Sprite3D.new()
	var tex: Texture2D = _get_tex(pose)
	sp.texture = tex
	if tex != null:
		sp.pixel_size = height / float(tex.get_height())
		sp.offset = Vector2(0.0, float(tex.get_height()) * 0.5)
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.shaded = false
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sp.render_priority = 6
	return sp


## 贴地的一道亮痕（刀光、鞭痕），很快淡掉
func _streak(from: Vector3, dir: Vector3, length: float, width: float, col: Color, sec: float = 0.24, y: float = 0.6) -> void:
	var mi := MeshInstance3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side: Vector3 = Vector3(-dir.z, 0.0, dir.x) * width * 0.5
	for quad: Array in [[Vector3.ZERO, dir * length * 0.55 + side, dir * length], [Vector3.ZERO, dir * length, dir * length * 0.55 - side]]:
		for v: Vector3 in quad:
			st.add_vertex(v)
	mi.mesh = st.commit()
	var m: StandardMaterial3D = _flat(col, 2.2)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(mi)
	mi.global_position = _ground(from) + Vector3.UP * y
	var tw: Tween = mi.create_tween()
	tw.tween_property(m, "albedo_color:a", 0.0, sec).set_ease(Tween.EASE_IN)
	tw.tween_callback(mi.queue_free)


static func _flat(col: Color, energy: float) -> StandardMaterial3D:
	return ArcanaFX._flat_mat(col, energy)


static func _label(txt: String, col: Color, outline: Color, fsize: int, px: float) -> Label3D:
	var l := Label3D.new()
	l.text = txt
	l.font = FX.get_ui_font()
	l.font_size = fsize
	l.outline_size = 16
	l.pixel_size = px
	l.modulate = col
	l.outline_modulate = outline
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.shaded = false
	l.no_depth_test = true
	l.render_priority = 12
	l.outline_render_priority = 11
	return l


# === 收尾 ===
func _clear_hazards() -> void:
	_queue.clear()
	_motion = {}
	_air = 0.0
	for z: Dictionary in _zones:
		if is_instance_valid(z["node"]):
			(z["node"] as Node).queue_free()
	_zones.clear()
	for p: Dictionary in _projs:
		if is_instance_valid(p["node"]):
			(p["node"] as Node).queue_free()
	_projs.clear()
	for e: Node in _extras:
		if is_instance_valid(e):
			e.queue_free()
	_extras.clear()


func _clear_all() -> void:
	_clear_hazards()
	for p: Dictionary in _pools:
		if is_instance_valid(p["node"]):
			(p["node"] as Node).queue_free()
	_pools.clear()


# === 小工具 ===
func _pick(options: Dictionary) -> String:
	# 按权重抽，尽量不连着出同一招
	var total: float = 0.0
	for k: String in options:
		total += float(options[k]) * (0.15 if k == _last_attack else 1.0)
	var roll: float = randf() * total
	for k: String in options:
		roll -= float(options[k]) * (0.15 if k == _last_attack else 1.0)
		if roll <= 0.0:
			return k
	return String(options.keys()[0])


func _dir_to(at: Vector3) -> Vector3:
	var v := Vector3(at.x - global_position.x, 0.0, at.z - global_position.z)
	return v.normalized() if v.length_squared() > 0.0001 else Vector3.RIGHT


func _dist(at: Vector3) -> float:
	return _flat_dist(global_position, at)


static func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _clamp_pos(p: Vector3) -> Vector3:
	return Vector3(clampf(p.x, _bounds.position.x + 1.0, _bounds.end.x - 1.0), p.y, clampf(p.z, _bounds.position.y + 1.0, _bounds.end.y - 1.0))


static func _ground(p: Vector3) -> Vector3:
	return Vector3(p.x, FX.sample_ground_y(p, Tuning.BLOCK_ROAD_Y), p.z)
