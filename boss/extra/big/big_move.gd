class_name BigMove
extends Node3D
## 特殊 Boss 的压场招：整个屏幕都跟着变的那种。一招一个子类，自己管计时、预警和收场，谁都能用：
## BigMove.start("耄耋", self, player, bounds, 前缀, 伤害倍率, 颜色, 是否二阶段)，等 over 信号。

signal over(stun: float) # 大于 0：被玩家反制了，Boss 该晕这么多秒

const TITLES: Dictionary = { # 横幅：小字怎么躲，大字招名
	"耄耋": ["把红点引到它自己头上", "激光笔"], "冰茶哥": ["看影子走，最后一球打回去", "全场运球"],
	"浣大侠": ["站到线和线中间", "把画切开"], "对半哥": ["从空位钻过去", "四分八"],
	"physics": ["顶着走，从空里穿", "重力横过来"], "math": ["站到没涂的那边", "不等式"]}

var boss: Node3D
var who: Node3D
var area: Rect2
var mult: float = 1.0
var prefix: String = ""
var tint: Color = Color("#ff2f4a")
var rage: bool = false
var t: float = 0.0
var _jobs: Array[Dictionary] = []
var _zs: Array[Dictionary] = []
var _ended: bool = false


static func start(kind: String, b: Node3D, player: Node3D, bounds: Rect2, p_prefix: String, p_mult: float, p_tint: Color, p_rage: bool) -> BigMove:
	var m: BigMove = null
	match kind:
		"耄耋": m = CatLaser.new()
		"冰茶哥": m = BallCourt.new()
		"浣大侠": m = PageCut.new()
		"对半哥": m = HalfParade.new()
		"physics": m = GravityTurn.new()
		"math": m = Inequality.new()
	if m == null:
		return null
	m.boss = b
	m.who = player
	m.area = bounds
	m.prefix = p_prefix
	m.mult = p_mult
	m.tint = p_tint
	m.rage = p_rage
	b.get_parent().add_child(m)
	var ui: StageHud = m._ui()
	if ui != null:
		ui.show_warning(String(TITLES[kind][0]), String(TITLES[kind][1]))
	SFX.play("enemy_windup", 3.0, 0.6)
	FX.add_trauma(0.25)
	m._go()
	return m


# === 子类写这两个 ===
func _go() -> void:
	end()


func _tick(_delta: float) -> void:
	pass


## 收场时把动过的东西还原（镜头、藏起来的 Boss）
func _undo() -> void:
	pass


# === 公用 ===
func after(sec: float, cb: Callable) -> void:
	_jobs.append({"t": sec, "cb": cb})


func end(stun: float = 0.0) -> void:
	if _ended:
		return
	_ended = true
	_undo()
	over.emit(stun)
	queue_free()


## 被 Boss 那边打断（死了、换阶段）
func cancel() -> void:
	if _ended:
		return
	_ended = true
	_undo()
	queue_free()


func pp() -> Vector3:
	return who.global_position


func ground(p: Vector3) -> Vector3:
	return Vector3(p.x, FX.sample_ground_y(p, Tuning.BLOCK_ROAD_Y), p.z)


## 很长的线：起点可能在画外（那边地面更低），高度按主角脚下和起点里高的那个算
func high(p: Vector3) -> float:
	return maxf(FX.sample_ground_y(p, Tuning.BLOCK_ROAD_Y), FX.sample_ground_y(pp(), Tuning.BLOCK_ROAD_Y))


func inside(p: Vector3, m: float = 1.0) -> Vector3:
	return ground(Vector3(clampf(p.x, area.position.x + m, area.end.x - m), 0.0, clampf(p.z, area.position.y + m, area.end.y - m)))


static func flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func snd(id: String, vol: float = 0.0, pitch: float = -1.0) -> void:
	SFX.play(id, vol, pitch)


## 屏幕下方的小纸条
func tell(text: String, sec: float = 1.8) -> void:
	var ui: StageHud = _ui()
	if ui != null:
		ui.caption(text, sec)
	elif boss.has_method("_say"):
		boss.call("_say", text, sec)


func _ui() -> StageHud:
	var w: Node = get_tree().current_scene
	var flow: Variant = w.get("_stage_flow") if w != null else null
	return (flow as StageFlow).get_ui() if is_instance_valid(flow) and flow is StageFlow else null


func hurt(dmg: int, from: Vector3, key: String) -> bool:
	if not is_instance_valid(who) or not who.has_method("take_damage"):
		return false
	return bool(who.call("take_damage", roundi(dmg * mult), from, 0.0, 0.0, 1.0, false, "%s_%s" % [prefix, key]))


## 预警 sec 秒后打下来；dims 同 DangerZone。cb 收到 bool：有没有打中主角
func zone(shape: int, pos: Vector3, dir: Vector3, dims: Dictionary, sec: float, dmg: int, key: String, cb: Callable = Callable()) -> void:
	var dz := DangerZone.new()
	dz.make(shape, dims, sec, tint)
	add_child(dz)
	dz.global_position = Vector3(pos.x, (high(pos) if shape == DangerZone.Shape.RECT else ground(pos).y) + 0.07, pos.z)
	dz.rotation.y = atan2(dir.x, dir.z)
	_zs.append({"shape": shape, "pos": pos, "dir": Vector2(dir.x, dir.z).normalized(), "dims": dims, "left": sec, "dmg": dmg, "key": key, "cb": cb, "node": dz})


func _in(z: Dictionary, at: Vector3, grow: float = 0.0) -> bool:
	var o: Vector3 = z["pos"]
	var v := Vector2(at.x - o.x, at.z - o.z)
	var d: Dictionary = z["dims"]
	if int(z["shape"]) == DangerZone.Shape.RECT:
		var f: Vector2 = z["dir"]
		var along: float = v.dot(f)
		return along >= -grow and along <= float(d["length"]) + grow and absf(v.x * f.y - v.y * f.x) <= float(d["width"]) * 0.5 + grow
	return v.length() <= float(d["radius"]) + grow


## 完美闪避用：主角身边是不是马上要挨打
func near(pos: Vector3) -> bool:
	for z: Dictionary in _zs:
		if float(z["left"]) <= 0.4 and _in(z, pos, 0.6):
			return true
	return _near_more(pos)


func _near_more(_pos: Vector3) -> bool:
	return false


func _physics_process(delta: float) -> void:
	if _ended:
		return
	if not is_instance_valid(boss) or not is_instance_valid(who) or bool(boss.call("is_defeated")) or RunState.run_ended:
		cancel()
		return
	t += delta
	var due: Array[Callable] = []
	for i: int in range(_jobs.size() - 1, -1, -1):
		_jobs[i]["t"] = float(_jobs[i]["t"]) - delta
		if float(_jobs[i]["t"]) <= 0.0:
			due.push_front(_jobs[i]["cb"] as Callable)
			_jobs.remove_at(i)
	for cb: Callable in due:
		cb.call()
		if _ended:
			return
	for i: int in range(_zs.size() - 1, -1, -1):
		var z: Dictionary = _zs[i]
		z["left"] = float(z["left"]) - delta
		if float(z["left"]) > 0.0:
			continue
		_zs.remove_at(i)
		var dz: DangerZone = z["node"]
		dz.remove_from_group(DangerZone.GROUP)
		dz.mat.set_shader_parameter("tint", Color(1.0, 0.86, 0.66))
		var tw: Tween = dz.create_tween()
		tw.tween_method(func(k: float) -> void: dz.mat.set_shader_parameter("fade", k), 1.0, 0.0, 0.16)
		tw.tween_callback(dz.queue_free)
		var hit: bool = int(z["dmg"]) > 0 and _in(z, pp()) and hurt(int(z["dmg"]), z["pos"], String(z["key"]))
		if (z["cb"] as Callable).is_valid():
			(z["cb"] as Callable).call(hit)
			if _ended:
				return
	_tick(delta)


func long_slash(from: Vector3, d: Vector3, length: float, width: float, y: float, sec: float, dark: Color = InkFx.INK, core: Color = InkFx.PAPER) -> void:
	InkFx.slash(self, from, d, length, width, y + high(from) - FX.sample_ground_y(from, from.y), sec, dark, core)


## 砸碎范围里的摆设（车留给玩家）
func smash(at: Vector3, r: float) -> void:
	for b_v: Variant in (SpatialQuery.nearby_targets(get_world_3d(), at, r, r)["breakables"] as Array):
		if not is_instance_valid(b_v) or not (b_v is Node3D):
			continue
		var b: Node3D = b_v
		if bool(b.call("is_broken")) or int(b.get(&"mat_type")) in [BreakableMaterials.Type.CAR, BreakableMaterials.Type.POLICE_CAR, BreakableMaterials.Type.NEWS_VAN, BreakableMaterials.Type.CAMERA]:
			continue
		var d := Vector3(b.global_position.x - at.x, 0.0, b.global_position.z - at.z)
		b.call("take_hit", maxi(int(b.get(&"max_hp")), 12), d.normalized() if d.length_squared() > 0.01 else Vector3.FORWARD, b.global_position + Vector3.UP * 0.5, false, 2.0, true)


static func flat_mat(col: Color, prio: int = 3, add: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.render_priority = prio
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m


static func thing(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## 地上的圆影子
static func shade(r: float) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = 0.02
	return thing(c, flat_mat(Color(0.05, 0.04, 0.06, 0.30), 1))
