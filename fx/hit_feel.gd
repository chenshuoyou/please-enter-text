class_name HitFeel
extends RefCounted
## 打击手感总管：这一下算轻、中、重还是打死，该定格多久、镜头推多少、画什么样的命中特效，都在这里定。
## 每个画中世界有自己的命中特效（STYLE），改颜色只动这张表。

enum { LIGHT, MID, HEAVY, KILL }
#                              轻     中     重     打死
const STOP: Array[float] = [0.030, 0.055, 0.090, 0.105] # 定格（真实秒）
const PUSH: Array[float] = [0.05, 0.09, 0.17, 0.20] # 镜头顺着力的方向推
const TRAUMA: Array[float] = [0.0, 0.18, 0.42, 0.46] # 乱震只留给重的
const ZOOM: Array[float] = [0.0, 0.0, 0.7, 1.1] # 镜头猛地凑近（度）
const SIZE: Array[float] = [1.7, 2.4, 3.3, 3.8]
const LIFE: Array[float] = [0.17, 0.22, 0.30, 0.34]

# 图形、芯、主色、描边、剪影颜色（要和主色错开，不然特效会被剪影吃掉）、刀光、刀光亮边
const STYLE := {
	"real": [13, "#fff3d6", "#e0182f", "#0c080a", "#ffffff", "#d3122a", "#fff0d2"],
	"pop": [0, "#fff200", "#ff2f8e", "#0a0a0a", "#ffffff", "#ff2f8e", "#fff200"],
	"ink": [1, "#f2ecdd", "#c4281e", "#17161a", "#c4281e", "#1d1c20", "#8d8a86"],
	"grid": [2, "#f7c900", "#e2231a", "#141414", "#2350a0", "#e2231a", "#f7c900"],
	"star": [3, "#fff0a8", "#f2a52a", "#2a4a86", "#b9dcff", "#2f6fc4", "#ffe680"],
	"monet": [3, "#fff0c4", "#e8749a", "#8a4a72", "#fff0f4", "#e882ac", "#fff4ee"],
	"ukiyo": [4, "#fffaf0", "#6fa3c4", "#1d3a5f", "#fffaf0", "#2f618f", "#fffaf0"],
	"onebit": [5, "#f4ecd6", "#f4ecd6", "#12161a", "#f4ecd6", "#12161a", "#f4ecd6"],
	"chalk": [6, "#ffffff", "#ffe98a", "#1d3a30", "#ff93a8", "#ff93a8", "#ffffff"],
	"crayon": [6, "#e4f1ff", "#2f7ff0", "#3a2a20", "#ff8a3d", "#2f7ff0", "#ffffff"],
	"riso": [7, "#fff7e6", "#f0504c", "#2f6fae", "#2f6fae", "#f0605a", "#fff7e6"],
	"infra": [3, "#fff6d8", "#e83268", "#ff9a1e", "#ffe9ef", "#f2527c", "#ffd98a"],
	"topo": [8, "#ffffff", "#d8502f", "#5a4632", "#fff3df", "#d8502f", "#f6e6cb"],
	"neon": [11, "#ffffff", "#ff4a9e", "#35e0ff", "#ffffff", "#ff2f92", "#a6f5ff"],
	"micro": [10, "#fff0c8", "#e0a03c", "#2a1a10", "#fff0c8", "#e0a03c", "#fff0c8"],
	"light": [12, "#ffffff", "#ff8f6a", "#8f93cf", "#ffffff", "#ff9a78", "#ffffff"],
	"op": [8, "#ffffff", "#ee5c33", "#101010", "#ffffff", "#141414", "#ffffff"],
	"model": [9, "#ffffff", "#e8743c", "#6b5a48", "#e8743c", "#e8743c", "#ffffff"],
	"comic": [0, "#ffe95a", "#ff3d6e", "#160a2c", "#ffffff", "#7a35ff", "#ffe95a"],
}

static var _pool: Array = []
static var _cursor: int = 0
static var _stops: Array = [] # 最近一秒的定格：[毫秒, 秒]
static var _frame: int = -1
static var _in_frame: int = 0


static func style() -> Array:
	return STYLE.get(StageRun.skin() if StageRun.active else "real", STYLE["real"])


static func accent() -> Color:
	return Color(String(style()[2]))


## 刀光：[主色, 亮边]
static func slash_colors() -> Array[Color]:
	return [Color(String(style()[5])), Color(String(style()[6]))]


static func flash_color() -> Color:
	return Color(String(style()[4]))


## 打掉的血占多少，决定这一下多重
static func tier_of(dmg: int, max_hp: int, heavy: bool, kill: bool) -> int:
	if kill:
		return KILL
	if heavy or float(dmg) >= float(max_hp) * 0.45:
		return HEAVY
	return MID if float(dmg) >= float(max_hp) * 0.12 else LIGHT


## 定格加镜头。攻速堆高后定格会自动变短，不然全程像卡住
static func kick(tier: int, dir: Vector3, mult: float = 1.0) -> void:
	var now: int = Time.get_ticks_msec()
	while not _stops.is_empty() and now - int(_stops[0][0]) > 1000:
		_stops.pop_front()
	var spent: float = 0.0
	for s: Array in _stops:
		spent += float(s[1])
	var stop: float = STOP[tier] * mult * clampf(1.0 - spent / 0.42, 0.2, 1.0)
	_stops.append([now, stop])
	FX.trigger_hitstop(stop)
	FX.add_trauma(TRAUMA[tier] * mult)
	FX.add_camera_push(dir, PUSH[tier] * mult)
	FX.punch_zoom(ZOOM[tier] * mult)


## 命中特效。dir 为零就朝四面炸
static func burst(pos: Vector3, dir: Vector3, tier: int, gold: bool = false, size_mult: float = 1.0) -> void:
	var f: int = Engine.get_process_frames()
	if f != _frame:
		_frame = f
		_in_frame = 0
	_in_frame += 1
	if _in_frame > 5:
		return
	var n: Burst = _take()
	if n != null:
		n.play(pos, dir, tier, gold, size_mult)


## Boss 挨打：剪影、后仰、顺着力飞的碎屑。定格由近战那边加，自动武器打 Boss 不定格
static func boss_hit(boss: Node, sprites: Array, mover: Node3D, height: float, dir: Vector3, at: Vector3, heavy: bool) -> void:
	var t: int = HEAVY if heavy else MID
	HitReact.of(boss, sprites, mover, height).hit(dir, t, accent(), flash_color())
	burst(at, dir, t, heavy, 1.15)
	FX.spawn_sparks(at, dir if dir.length_squared() > 0.01 else Vector3.UP, 16 if heavy else 9, accent())


static func _take() -> Burst:
	var layer: Node3D = FX.get_vfx_layer()
	if not is_instance_valid(layer):
		return null
	if not _pool.is_empty() and not is_instance_valid(_pool[0]):
		_pool.clear()
	for n: Variant in _pool:
		if is_instance_valid(n) and not (n as Burst).visible:
			return n as Burst
	if _pool.size() < 16:
		var b := Burst.new()
		layer.add_child(b)
		_pool.append(b)
		return b
	_cursor = (_cursor + 1) % _pool.size()
	return _pool[_cursor] as Burst if is_instance_valid(_pool[_cursor]) else null


## 开局先画一个看不见的，免得第一下命中时编译着色器卡一下
static func warm_up(at: Vector3) -> void:
	# 灰尘、火花、砸地裂纹、地印第一次用要现编译，合起来会让整局第一锤卡一下，所以进关时先各放一个小的
	FX.spawn_dust(at + Vector3.UP * 0.3, Vector3.RIGHT, 1)
	FX.spawn_sparks(at + Vector3.UP * 0.3, Vector3.RIGHT, 1)
	FX.spawn_p5_slam(at, 0.02)
	FX.spawn_debris_mark(at, Vector2(0.02, 0.02))
	for k: int in Debris3D.Kind.values(): # 每种碎块第一次出现也要现编译，先各撒一个米粒大的
		if k != Debris3D.Kind.CUSTOM_MESH:
			FX.spawn_debris(at + Vector3.UP * 0.1, k, Vector3.ONE * 0.012, Color("#8a5a34"), Vector3.ZERO, Vector3.ZERO)
	FX.spawn_glass_glints(at, Vector3.RIGHT, 1)
	FX.spawn_smoke(at + Vector3.DOWN, 1)
	FX.spawn_fluff(at + Vector3.DOWN, Vector3.RIGHT, 1)
	FX.spawn_card_shard(at + Vector3.DOWN * 3.0, 0, Vector3.ZERO).queue_free()
	burst(at + Vector3.UP * 0.3, Vector3.RIGHT, LIGHT, false, 0.004)
	var sp := Sprite3D.new()
	sp.texture = VFX3D.get_p5_texture("slam")
	sp.pixel_size = 0.00002
	sp.alpha_cut = StageRun.actor_cut()
	var m := ShaderMaterial.new()
	m.shader = HitReact.SHADER
	m.set_shader_parameter("tex", sp.texture)
	sp.material_overlay = m
	FX.get_vfx_layer().add_child(sp)
	sp.global_position = at + Vector3.UP * 0.3
	sp.get_tree().create_timer(0.5).timeout.connect(sp.queue_free)


class Burst extends MeshInstance3D:
	const SHADER: Shader = preload("res://fx/hit_burst.gdshader")
	static var _quad: QuadMesh
	var _mat := ShaderMaterial.new()
	var _t0: int = 0
	var _life: float = 0.2

	func _init() -> void:
		if _quad == null:
			_quad = QuadMesh.new()
			_quad.size = Vector2.ONE
		mesh = _quad
		_mat.shader = SHADER
		_mat.render_priority = 13
		material_override = _mat
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visible = false
		set_process(false)

	func play(pos: Vector3, dir: Vector3, tier: int, gold: bool, size_mult: float) -> void:
		var s: Array = HitFeel.style()
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam == null:
			return
		var cb: Basis = cam.global_basis.orthonormalized()
		var flat := Vector2(dir.dot(cb.x), dir.dot(cb.y))
		var ang: float = flat.angle() if flat.length_squared() > 0.001 else randf() * TAU
		ang += randf_range(-0.12, 0.12)
		var sz: float = HitFeel.SIZE[tier] * size_mult
		var fwd: Vector3 = cb.x * cos(ang) + cb.y * sin(ang)
		var b := Basis(fwd, cb.z.cross(fwd), cb.z).scaled(Vector3.ONE * sz)
		global_transform = Transform3D(b, pos + fwd * sz * 0.16 + cb.z * 0.4)
		_mat.set_shader_parameter("style", int(s[0]))
		_mat.set_shader_parameter("seed", randf() * 60.0)
		_mat.set_shader_parameter("heavy", clampf(float(tier) * 0.5, 0.0, 1.0))
		_mat.set_shader_parameter("c1", Color("#fff6c8") if gold else Color(String(s[1])))
		_mat.set_shader_parameter("c2", Color("#ffae14") if gold else Color(String(s[2])))
		_mat.set_shader_parameter("c3", Color(String(s[3])))
		_mat.set_shader_parameter("p", 0.0)
		_life = HitFeel.LIFE[tier]
		_t0 = Time.get_ticks_msec()
		visible = true
		set_process(true)

	func _process(_d: float) -> void:
		var p: float = float(Time.get_ticks_msec() - _t0) / 1000.0 / _life
		if p >= 1.0:
			visible = false
			set_process(false)
			return
		_mat.set_shader_parameter("p", p)
