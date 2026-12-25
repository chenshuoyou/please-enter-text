class_name NaiSkin
extends Node3D
## 奶龙的立体果冻身子。原来的贴纸只管判定和节奏，画面换成这一层：
## 每张贴纸对应一个立体姿势模型 + 一套颜色，动作全靠果冻变形（压扁、甩动、扭 S、鼓肚子、挨打起波纹）。
## 只在立体模式里用；没有模型的贴纸照旧显示贴纸。

const DIR := "res://boss/nailong3d/art/"
const BODY: Shader = preload("res://boss/nailong3d/jelly.gdshader")
const LINE: Shader = preload("res://boss/nailong3d/jelly_line.gdshader")
const GHOST: Shader = preload("res://boss/nailong3d/jelly_ghost.gdshader")

# 姿势 → [模型, 身高占几成, 朝向方式, 站多直(1=跟着贴纸仰，0=平着贴地)]
# 朝向：face 看着主角；dir 图里的右边对准出招方向；ball 打滚；hold 不转
const POSE := {
	"stand": ["nai_doll", 1.04, "face", 1.0], "gold": ["nai_gold_doll", 1.02, "face", 1.0],
	"laugh": ["nl_laugh", 0.98, "face", 1.0], "belly": ["nl_belly", 0.95, "face", 1.0], "think": ["nl_think", 1.0, "face", 1.0],
	"gesture": ["nl_gesture", 1.0, "face", 1.0], "sit": ["nl_sit", 0.86, "face", 0.9], "lotus": ["nl_lotus", 0.92, "face", 1.0],
	"kick": ["nl_kick", 0.98, "dir", 0.75], "run": ["nl_run", 0.84, "dir", 0.7], "snake": ["nl_snake", 1.02, "dir", 0.85],
	"bridge": ["nl_bridge", 0.74, "dir", 0.55], "lie": ["nl_lie", 0.62, "hold", 0.7], "beg": ["nl_beg", 0.44, "face", 0.6],
	"ball": ["nl_ball", 0.80, "ball", 0.0],
	# 奶家人：turn 会真的转过去朝着跑的方向
	"nf_gou": ["nf_gou", 1.0, "turn", 0.7], "nf_tu": ["nf_tu", 1.05, "turn", 0.8], "nf_ji": ["nf_ji", 1.0, "turn", 0.8], "nf_yu": ["nf_yu", 1.0, "turn", 0.8],
	"nf_mao": ["nf_mao", 1.0, "turn", 0.8], "nf_shu": ["nf_shu", 1.0, "turn", 0.8], "nf_fen": ["nf_fen", 1.0, "turn", 0.8], "nf_wa": ["nf_wa", 1.0, "turn", 0.8],
}
# 姿势 → [能弯多少, 能抬手多少, 能扭多少, 一直往后仰多少]。本来就弯着腰的、抱着胳膊的，少动
const LIMB := {"stand": [0.55, 1.0, 0.8], "gold": [0.28, 0.0, 0.45], "laugh": [0.55, 0.0, 0.8], "belly": [0.22, 0.0, 0.8, -0.50], "think": [0.5, 0.0, 0.8], "gesture": [0.5, 0.0, 1.0],
	"sit": [0.45, 0.0, 0.7], "lotus": [0.35, 0.0, 0.6], "kick": [0.6, 0.0, 1.0], "run": [0.4, 0.0, 0.6], "snake": [0.3, 0.0, 0.4], "bridge": [0.0, 0.0, 0.3], "lie": [0.0, 0.0, 0.2], "beg": [0.2, 0.0, 0.5]}
# 贴纸路径（去掉编号）→ [姿势, 颜色]
const MAP := {
	"phase1": ["stand", "milk"], "phase3": ["gold", "gold"], "misc/beg": ["beg", "milk"],
	"moves/bridge": ["bridge", "milk"], "moves/gesture": ["gesture", "milk"], "moves/kick": ["kick", "milk"], "moves/lie_flat": ["lie", "milk"],
	"moves/snake": ["snake", "milk"], "moves/think": ["think", "milk"], "moves/thumbs_up": ["stand", "milk"],
	"anim/laugh_up": ["laugh", "milk"], "anim/belly_laugh": ["belly", "milk"], "anim/shy_wave": ["stand", "shy"],
	"forms/cien": ["stand", "cien"], "forms/pingjing": ["lotus", "pingjing"], "forms/bengzhu": ["gold", "bengzhu"], "forms/sikao": ["think", "sikao"],
	"forms/emo": ["stand", "emo"], "forms/shenge": ["lotus", "shenge"], "forms/fennu": ["run", "fennu"], "forms/youyu": ["sit", "youyu"], "forms/gaoxing": ["belly", "gaoxing"],
	"form_moves/cien_0": ["stand", "cien"], "form_moves/cien_1": ["run", "cien"], "form_moves/cien_2": ["belly", "cien"],
	"form_moves/pingjing_0": ["lotus", "pingjing"], "form_moves/pingjing_1": ["gesture", "pingjing"], "form_moves/pingjing_2": ["lotus", "pingjing"],
	"form_moves/bengzhu_0": ["gold", "bengzhu"], "form_moves/bengzhu_1": ["gold", "bengzhu"], "form_moves/bengzhu_2": ["gold", "bengzhu"],
	"form_moves/sikao_0": ["think", "stone"], "form_moves/sikao_1": ["think", "sikao"], "form_moves/sikao_2": ["think", "sikao"],
	"form_moves/emo_0": ["stand", "emo"], "form_moves/emo_1": ["run", "emo"], "form_moves/emo_2": ["laugh", "emo"],
	"form_moves/shenge_0": ["lotus", "shenge"], "form_moves/shenge_1": ["gesture", "shenge"], "form_moves/shenge_2": ["stand", "shenge"],
	"form_moves/fennu_0": ["stand", "fennu"], "form_moves/fennu_1": ["run", "fennu"], "form_moves/fennu_2": ["kick", "fennu"],
	"form_moves/youyu_0": ["sit", "youyu"], "form_moves/youyu_1": ["laugh", "youyu"], "form_moves/youyu_2": ["sit", "youyu"],
	"form_moves/gaoxing_0": ["laugh", "gaoxing"], "form_moves/gaoxing_1": ["ball", "gaoxing"], "form_moves/gaoxing_2": ["belly", "gaoxing"],
}
# 颜色：[皮, 肚皮, 暗部, 描边]
const TINT := {
	"milk": ["#fbc22e", "#fdeac4", "#d9741f", "#3a1c10"], "shy": ["#fbb35a", "#ffdccb", "#e0604e", "#3a1614"], "gold": ["#f6b62a", "#fdeac4", "#b8641a", "#3a1c10"],
	"cien": ["#f48aa6", "#ffe3e0", "#c94a72", "#43121f"], "pingjing": ["#8cc4cf", "#eef6ee", "#3f7f97", "#10303c"], "bengzhu": ["#eda526", "#fde3a8", "#a5501a", "#3a1c10"],
	"sikao": ["#c9b277", "#efe6cf", "#8b6f4a", "#2c241c"], "stone": ["#9a9a96", "#c9c8c2", "#5a5a5c", "#1c1c20"], "emo": ["#b01c22", "#3a1218", "#5a0c1c", "#14060a"],
	"shenge": ["#f7e6b8", "#ffffff", "#a981d6", "#3b2352"], "fennu": ["#e2401f", "#ffb27a", "#8a1420", "#2a080c"], "youyu": ["#5d92d2", "#dcebf7", "#2b4f97", "#111d42"],
	"gaoxing": ["#ffb01f", "#fff0c4", "#e8641a", "#3a1c10"], "own": ["#f3cf5a", "#fdeac4", "#c98a3a", "#33200f"],
}
static var _models: Dictionary = {}

var sp: Sprite3D
var actor: Node3D            # Boss 本体或者家人演员
var full: float = 4.2        # 贴纸满高
var tilt: float = 0.0        # 贴纸朝镜头的演员没有外层仰角，自己仰
var body: ShaderMaterial
var line: ShaderMaterial
var mesh: MeshInstance3D
var acc: Node3D
var pose: String = ""
var skin: String = ""
var _on: bool = true
var _path: String = ""
var _model: String = ""
var _sc: float = 1.0
var _box: AABB
var _t: float = 0.0
var _yaw: float = 0.0
var _yaw_v: float = 0.0
var _sq: float = 0.0
var _sq_v: float = 0.0
var _lag: Vector3 = Vector3.INF
var _lag_v: Vector3 = Vector3.ZERO
var _belly: Vector2 = Vector2.ZERO
var _belly_v: Vector2 = Vector2.ZERO
var _last: Vector3 = Vector3.INF
var _vel: Vector3 = Vector3.ZERO
var _py: float = 0.0
var _vy: float = 0.0
var _rip: float = 0.0
var _rip_t: float = 9.0
var _hot: bool = false
var _roll: float = 0.0
var _arm: Vector2 = Vector2.ZERO
var _lean: float = 0.0
var _puff: float = 0.0
var _wave: float = 0.0
var _twist: float = 0.0
var _leg: float = 0.0
var _params: Dictionary = {}


static func on() -> bool:
	return BossRig.enabled()


static func wrap(p_sp: Sprite3D, p_actor: Node3D, p_full: float, p_tilt: float = 0.0) -> NaiSkin:
	if not on() or p_sp == null:
		return null
	var s := NaiSkin.new()
	s.sp = p_sp
	s.actor = p_actor
	s.full = p_full
	s.tilt = p_tilt
	s.process_priority = 20 # 等 Boss 自己算完这一帧再摆
	p_sp.get_parent().add_child(s)
	p_sp.set_meta("nai_skin", s)
	return s


static func of(p_sp: Sprite3D) -> NaiSkin:
	if p_sp == null or not p_sp.has_meta("nai_skin"):
		return null
	var s: Variant = p_sp.get_meta("nai_skin")
	return s as NaiSkin if is_instance_valid(s) else null


## 模型只拆一次：[网格, 贴图, 摆正用的变换, 盒子]
static func model(id: String) -> Array:
	if _models.has(id):
		return _models[id]
	var p: String = DIR + id + ".glb"
	if not ResourceLoader.exists(p):
		p = "res://boss/extra/art/" + id + ".glb"
	if not ResourceLoader.exists(p):
		_models[id] = []
		return []
	var root: Node3D = (load(p) as PackedScene).instantiate() as Node3D
	var mi: MeshInstance3D = root.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var m: Mesh = mi.mesh
	_models[id] = [m, (m.surface_get_material(0) as BaseMaterial3D).albedo_texture, m.get_aabb()]
	root.free()
	return _models[id]


static func key_of(tex: Texture2D) -> String:
	if tex == null:
		return ""
	var p: String = tex.resource_path
	var i: int = p.find("nailong/")
	if i < 0:
		return ""
	p = p.substr(i + 8).trim_suffix(".png")
	if p.begins_with("anim/"):
		p = p.substr(0, p.rfind("_"))
	return p


func _ready() -> void:
	body = ShaderMaterial.new()
	body.shader = BODY
	line = ShaderMaterial.new()
	line.shader = LINE
	body.next_pass = line
	mesh = MeshInstance3D.new()
	mesh.material_override = body
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.extra_cull_margin = 6.0
	add_child(mesh)
	acc = Node3D.new()
	add_child(acc)


func setp(k: String, v: Variant) -> void:
	_params[k] = v
	body.set_shader_parameter(k, v)
	line.set_shader_parameter(k, v)


func _switch(path: String) -> bool:
	_path = path
	var want: Array = []
	if path.begins_with("family"):
		var fid: String = path.get_slice("/", 1)
		want = FAMILY.get(fid, [])
	else:
		want = MAP.get(path, [])
	if want.is_empty():
		return false
	var spec: Array = POSE.get(want[0], [want[0], 1.0, "face", 1.0])
	var m: Array = model(spec[0])
	if m.is_empty(): # 模型还没有就先用站着的顶上
		spec = [("nai_doll" if not path.begins_with("family") else ""), spec[1], spec[2], spec[3]]
		m = model(spec[0]) if spec[0] != "" else []
		if m.is_empty():
			return false
	var first: bool = pose == ""
	pose = want[0]
	if _model != spec[0]:
		_model = spec[0]
		mesh.mesh = m[0]
		body.set_shader_parameter("tex", m[1])
		body.set_shader_parameter("hand_top", 0.68 if _model in ["nl_kick", "nl_think"] else 0.48)
		body.set_shader_parameter("clean", 0.62 if _model == "nl_bridge" else 9.0)
		_box = m[2]
		setp("org", Vector3(_box.position.x + _box.size.x * 0.5, _box.position.y, _box.position.z + _box.size.z * 0.5))
		setp("tall", _box.size.y)
		setp("wide", _box.size.x * 0.5)
		setp("arm_free", 1.0 if pose in ["stand", "nf_ji"] else 0.0)
		if not first: # 换姿势不是硬切：果冻弹一下接过去
			_sq_v -= 5.5
			ripple(0.7)
	_sc = full * float(spec[1]) / (_box.size.x if pose == "ball" and _box.size.x > _box.size.y else _box.size.y)
	if skin != want[1]:
		skin = want[1]
		var c: Array = TINT[skin]
		var show_real: bool = path.begins_with("family") and skin == "own"
		body.set_shader_parameter("skin", Color(c[0]))
		body.set_shader_parameter("belly", Color(c[1]))
		body.set_shader_parameter("deep", Color(c[2]))
		body.set_shader_parameter("recol", 0.0 if show_real else 1.0)
		body.set_shader_parameter("stone", 1.0 if skin == "stone" else 0.0)
		body.set_shader_parameter("metal", 1.0 if skin == "bengzhu" else 0.0)
		line.set_shader_parameter("line_col", Color(c[3]))
		_dress()
	return true


func ripple(k: float = 1.0) -> void:
	_rip = k
	_rip_t = 0.0


func bump(v: float) -> void: # 从外面推一下：正数压扁，负数拉长
	_sq_v += v


func _heading() -> Vector3:
	var d := Vector3.ZERO
	if actor is NailongBoss:
		var b: NailongBoss = actor as NailongBoss
		if b.phase == 2 and is_instance_valid(b.phase2_moves):
			d = b.phase2_moves._emo_breath_dir if (b.phase2_moves.current == "emo" and b.phase2_moves._emo_phase > 0) else b.phase2_moves._dir
			if b.phase2_moves.current == "":
				d = Vector3.ZERO
		elif b.phase == 3 and is_instance_valid(b.family_combos):
			d = b.family_combos._dir if b.family_combos.current != "" else Vector3.ZERO
		elif is_instance_valid(b.attacks) and b.attacks.current != "":
			d = b.attacks.direction
	var flat := Vector3(_vel.x, 0, _vel.z)
	if d == Vector3.ZERO and flat.length() > 1.5:
		d = flat
	if d == Vector3.ZERO:
		var pl: Node3D = get_tree().get_first_node_in_group(&"player") as Node3D
		if is_instance_valid(pl):
			d = pl.global_position - actor.global_position
	d.y = 0.0
	return d.normalized() if d.length_squared() > 0.001 else Vector3.BACK


func _process(delta: float) -> void:
	if not is_instance_valid(sp) or sp.is_queued_for_deletion():
		queue_free()
		return
	var dt: float = clampf(delta, 0.0, 0.05)
	_t += dt
	var path: String = key_of(sp.texture)
	if path != _path:
		_on = _switch(path)
	sp.layers = 0 if _on else 1
	visible = _on and sp.visible
	if not _on or not is_visible_in_tree():
		return
	var par: Node3D = get_parent() as Node3D
	var boss: bool = actor is NailongBoss
	var at: Vector3 = actor.global_position
	if _last == Vector3.INF or at.distance_to(_last) > 3.0:
		_last = at
		_lag = at
		_vel = Vector3.ZERO
	if dt > 0.0001:
		_vel = _vel.lerp((at - _last) / dt, 1.0 - exp(-dt * 18.0))
	_last = at
	# ---- 高度：贴纸外层或者贴纸自己被抬多高 ----
	var psc: Vector3 = par.scale if boss else Vector3.ONE
	var half: float = float(sp.texture.get_height()) * sp.pixel_size * 0.5
	var y: float = par.position.y if boss else maxf(sp.position.y - half, -0.6)
	if dt > 0.0001:
		var vy: float = (y - _py) / dt
		if _vy < -2.0 and vy > -0.6: # 落地：砸扁再弹回来
			_sq_v += clampf(-_vy * 0.95, 2.0, 15.0)
			ripple(clampf(-_vy * 0.12, 0.3, 1.4))
		_vy = vy
	_py = y
	# ---- 压扁弹簧：原来的缩放当目标，欠阻尼，所以会晃 ----
	var goal: float = clampf(1.0 - psc.y, -0.40, 0.46) - clampf(_vy * 0.018, -0.16, 0.20)
	goal += 0.022 * sin(_t * 2.6) # 喘气
	var s: Array = BossRig.spring(_sq, _sq_v, goal, 17.0, 0.30, dt)
	_sq = clampf(s[0], -0.5, 0.60)
	_sq_v = s[1]
	# ---- 上半身和肚子慢半拍 ----
	var acc3: Vector3 = (at - _lag) * 190.0 - _lag_v * 9.5
	_lag_v += acc3 * dt
	_lag += _lag_v * dt
	var off: Vector3 = _lag - at
	off.y = 0.0
	off = off.limit_length(1.5)
	# ---- 朝向 ----
	var spec: Array = POSE.get(pose, ["", 1.0, "face", 1.0])
	var way: String = spec[2]
	var head: Vector3 = _heading()
	var flip: float = 1.0
	var want: float = 0.0
	match way:
		"dir":
			flip = -1.0 if head.x < 0.0 else 1.0
			want = clampf(atan2(-head.z, absf(head.x)), -1.05, 1.05) * flip
		"hold":
			flip = -1.0 if sp.flip_h else 1.0
		"turn":
			var go := Vector3(_vel.x, 0, _vel.z)
			var f: Vector3 = go if go.length() > 1.2 else head
			want = _yaw + wrapf(atan2(f.x, f.z) - _yaw, -PI, PI)
		"face":
			want = clampf(atan2(head.x, maxf(head.z, -0.2) + 0.55), -1.0, 1.0)
	var yq: Array = BossRig.spring(_yaw, _yaw_v, want, 11.0, 0.62, dt)
	_yaw = yq[0]
	_yaw_v = yq[1]
	body.set_shader_parameter("mir", flip)
	_act(dt, boss)
	setp("squash", _sq)
	setp("lean_fwd", _lean)
	setp("twist", _twist + clampf(_yaw_v * -0.05, -0.5, 0.5))
	setp("arm_l", _arm.x)
	setp("arm_r", _arm.y)
	setp("puff", _puff)
	setp("wave_a", _wave)
	setp("wave_p", _t * 15.0)
	setp("leg_a", _leg)
	setp("leg_p", _t * 26.0)
	_rip_t += dt
	setp("rip", _rip)
	setp("rip_t", _rip_t)
	# ---- 摆放 ----
	var keep: float = spec[3]
	var pitch: float = par.rotation.x if boss else -tilt
	var roll: float = par.rotation.z if boss else 0.0
	var b: Basis
	if way == "ball":
		_roll += Vector2(_vel.x, _vel.z).length() * dt / maxf(full * 0.34, 0.2)
		var ax: Vector3 = Vector3(_vel.x, 0, _vel.z).cross(Vector3.UP)
		ax = -ax.normalized() if ax.length() > 0.3 else Vector3.RIGHT
		b = Basis(ax, _roll) * Basis.from_scale(Vector3.ONE * _sc)
		var r: float = _box.size.y * 0.5 * _sc
		global_transform = Transform3D(b, actor.global_position + Vector3.UP * (r * 0.95 + maxf(y, 0.0)) - b * Vector3(0, _box.size.y * 0.5, 0))
	else:
		b = Basis(Vector3.RIGHT, pitch * keep) * Basis(Vector3.BACK, roll) * Basis(Vector3.UP, _yaw) * Basis.from_scale(Vector3(flip, 1.0, 1.0) * _sc)
		var up: float = y if boss else maxf(y, 0.0)
		var shake: Vector3 = Vector3(par.position.x, 0, par.position.z) if boss else Vector3.ZERO
		if boss:
			global_transform = Transform3D(b, actor.global_position + shake + Vector3.UP * up)
		else: # 演员有自己的弹出缩放
			var ps: float = maxf(actor.global_basis.get_scale().y, 0.01)
			var spin: float = sp.rotation.z
			var c := Vector3(0, _box.size.y * 0.5, 0)
			b = b * Basis(Vector3.BACK, spin)
			global_transform = Transform3D(b.scaled(Vector3.ONE * ps), actor.global_position + Vector3.UP * up * ps + (b * -c + Basis(Vector3.RIGHT, pitch * keep) * c * _sc) * ps)
	var inv: Basis = global_basis.inverse()
	var lo: Vector3 = inv * off
	setp("wob", Vector2(lo.x, lo.z) / _box.size.y * (0.0 if way == "ball" else (0.14 if pose == "gold" else 0.30)))
	var bw: Array = BossRig.spring(_belly.x, _belly_v.x, lo.x / _box.size.y * 0.5, 21.0, 0.16, dt)
	var bz: Array = BossRig.spring(_belly.y, _belly_v.y, lo.z / _box.size.y * 0.5 + _sq * 0.10, 21.0, 0.16, dt)
	_belly = Vector2(bw[0], bz[0]).limit_length(0.22)
	_belly_v = Vector2(bw[1], bz[1])
	setp("wob2", _belly)
	acc.position = _top()
	# ---- 光和闪白 ----
	body.set_shader_parameter("key", (get_viewport().get_camera_3d().global_basis.inverse() * Vector3(-0.42, 0.80, 0.42)).normalized() if get_viewport().get_camera_3d() != null else Vector3(-0.45, 0.62, 0.64))
	var ov: ShaderMaterial = sp.material_overlay as ShaderMaterial
	var fl := Color(1, 1, 1, 0)
	if ov != null and ov.get_shader_parameter("col") is Color:
		fl = ov.get_shader_parameter("col")
		if fl.a > 0.35 and not _hot:
			_sq_v += 4.2
			_belly_v += Vector2(randf_range(-2.4, 2.4), -2.8)
			ripple(1.25)
		_hot = fl.a > 0.35
		fl.a *= 0.42
	body.set_shader_parameter("flash", fl)
	var al: float = sp.modulate.a
	if boss and bool(actor.get("_entrance")):
		fl = Color("#2a1408")
		fl.a = 0.75
		body.set_shader_parameter("flash", fl)
	body.set_shader_parameter("alpha", al)
	line.set_shader_parameter("alpha", al)
	var pl: Node3D = get_tree().get_first_node_in_group(&"player") as Node3D
	if is_instance_valid(pl) and boss:
		setp("hole", pl.global_position + Vector3.UP * 0.8)
		setp("hole_k", 1.0 if _covers(pl) else 0.0)


func _covers(pl: Node3D) -> bool: # 主角在它身后、又离得近，才开小窗
	var d: Vector3 = pl.global_position - actor.global_position
	return d.z < -0.3 and d.z > -5.5 and absf(d.x) < 2.6


## 头顶在哪（跟着果冻变形走一个大概），戴角、光环用
func _top() -> Vector3:
	var h: float = _box.size.y * (1.0 - clampf(_sq, -0.6, 0.9))
	var p := Vector3(0, h, 0)
	var w: Vector2 = _params.get("wob", Vector2.ZERO)
	p = Vector3(w.x * _box.size.y, h * cos(_lean), h * sin(_lean) + w.y * _box.size.y)
	return p


## 每个招式让身子怎么动
func _act(dt: float, boss: bool) -> void:
	var arm := Vector2(0.10 * sin(_t * 2.4), 0.10 * sin(_t * 2.4 + 0.7))
	var lean: float = 0.0
	var puff: float = 0.03 * sin(_t * 2.6 + 0.5)
	var wave: float = 0.0
	var tw: float = 0.0
	var leg: float = 0.0
	var cur: String = ""
	var st: String = ""
	var k: float = 0.0
	if boss:
		var b: NailongBoss = actor as NailongBoss
		var src: Node = b.phase2_moves if b.phase == 2 else (b.family_combos if b.phase == 3 else b.attacks)
		if is_instance_valid(src):
			cur = String(src.get("current"))
			st = String(src.call("get_stage_name"))
			k = clampf(float(src.get("stage_timer")) / maxf(float(src.get("stage_dur")), 0.05), 0.0, 1.0)
	else:
		_family_act()
		return
	var sp0: float = Vector2(_vel.x, _vel.z).length()
	var ha: float = absf(sin(_t * 13.0))
	match cur:
		"point":
			lean = -0.30 * k if st == "windup" else 0.35
			arm = Vector2(1.9, 1.9) * (minf(k * 2.2, 1.0) if st == "windup" else 0.2) # 起跳两手高举，砸下去拍地
		"laugh_up":
			puff = 0.30 * k if st == "windup" else 0.10 + 0.16 * ha # 先吸一肚子气，再一抖一抖笑出去
			lean = -0.30 * k if st == "windup" else -0.12 - 0.16 * ha
		"belly_laugh":
			puff = 0.10 + 0.12 * ha
			lean = 0.10 + 0.22 * ha
			tw = 0.16 * sin(_t * 6.0)
		"gesture":
			tw = 0.75 * sin(k * PI * 1.0) if st == "windup" else -0.55 * cos(k * TAU * 2.0)
			lean = 0.10
		"kick":
			lean = -0.42 * k if st == "windup" else (0.05 if st == "active" else 0.15)
			tw = 0.5 * k if st == "windup" else -0.2
		"bridge":
			leg = 1.0 if st == "active" else 0.35 * k
			puff = 0.08 * sin(_t * 30.0)
		"snake":
			wave = (0.13 if st == "active" else 0.10 * k) if st != "recovery" else 0.03
		"shy_wave":
			arm = Vector2(0.4, 2.3 + 0.5 * sin(_t * 19.0)) # 使劲挥手
			tw = 0.30 * sin(_t * 9.5)
			wave = 0.03 * sin(_t * 6.0)
		"thumbs_up":
			arm = Vector2(0.0, 1.75)
			lean = -0.10
			tw = -0.35
		"think", "sikao":
			lean = 0.10 if cur == "think" else (0.0 if st == "windup" else 0.18 * sin(_t * 7.0))
		"lie_flat":
			puff = 0.14 + 0.13 * sin(_t * 3.4)
		"cien":
			arm = Vector2(0.75, 0.75) * minf(k * 1.6, 1.0) if st == "windup" else Vector2(0.6, 0.6) # 再大手就甩到背后去，像条尾巴
			lean = -0.22 * k if st == "windup" else (0.55 if st == "active" else 0.1)
		"pingjing":
			lean = 0.0 if st != "active" else 0.35 * (1.0 - k)
		"bengzhu":
			arm = Vector2(2.4, 2.4) if (st == "windup" or _py > 0.25) else Vector2(0.5, 0.5)
			lean = -0.24 if _py > 0.25 else 0.40 * float(st == "active")
			puff = 0.05
		"emo":
			lean = -0.35 * k if st == "windup" else 0.18
			if pose == "laugh":
				puff = 0.24 * (1.0 - k)
				lean = 0.35
		"shenge":
			arm = Vector2(0.6, 0.6)
			lean = -0.12
		"fennu":
			puff = 0.12 * ha if st == "windup" else 0.0
			lean = 0.30 * k if st == "windup" else 0.15
			arm = Vector2(0.9, 0.9)
			leg = 0.5 if st == "active" and sp0 > 3.0 else 0.0
		"youyu":
			puff = 0.10 * ha
			lean = 0.18 + 0.10 * ha if pose == "sit" else -0.30
		"gaoxing":
			puff = 0.10 + 0.14 * ha if pose != "ball" else 0.05
			lean = -0.15 - 0.15 * ha if pose != "ball" else 0.0
		"family_finale", "sigma_charge", "rabbit_hops", "bean_bomb":
			arm = Vector2(1.9, 1.9) if st == "windup" else Vector2(0.8, 0.8)
			lean = -0.2 if st == "windup" else 0.3
		"bottle_feed":
			lean = -0.35
			puff = 0.16 + 0.12 * sin(_t * 5.0)
		"":
			lean = clampf(sp0 * 0.05, 0.0, 0.22)
			arm = Vector2(-0.25, -0.25) - Vector2.ONE * clampf(_vy * 0.10, -0.6, 0.2) # 腾空时手往上飘
		_:
			arm = Vector2(0.3, 1.7) if st == "windup" else Vector2(0.4, 1.1) # 指挥家人上
	if st == "recovery" and cur != "belly_laugh":
		lean += 0.14 + 0.05 * sin(_t * 9.0) # 喘
		puff += 0.05 * sin(_t * 9.0)
	var lim: Array = LIMB.get(pose, [0.5, 0.0, 0.7])
	lean = lean * float(lim[0]) + (float(lim[3]) if lim.size() > 3 else 0.0)
	arm *= float(lim[1])
	tw *= lim[2]
	var q: float = 1.0 - exp(-dt * 20.0)
	_arm = _arm.lerp(arm, q)
	_lean = lerpf(_lean, lean, q)
	_puff = lerpf(_puff, puff, 1.0 - exp(-dt * 30.0))
	_wave = lerpf(_wave, wave, q)
	_twist = lerpf(_twist, tw, q)
	_leg = lerpf(_leg, leg, q)


## 奶家人各有各的动法
func _family_act() -> void:
	var sp0: float = Vector2(_vel.x, _vel.z).length()
	var run: float = clampf(sp0 / 7.0, 0.0, 1.0)
	var st: String = ""
	var b: NailongBoss = get_tree().get_first_node_in_group(&"nailong_boss") as NailongBoss
	if is_instance_valid(b) and is_instance_valid(b.family_combos):
		st = b.family_combos.get_stage_name()
	_lean = 0.28 * run
	_puff = 0.04 * sin(_t * 5.0)
	_leg = 0.0
	_wave = 0.0
	_twist = 0.0
	_arm = Vector2.ZERO
	match pose:
		"nf_ji": # 扑翅膀，飞得越快扑得越急
			_arm = Vector2.ONE * (0.25 + 1.15 * sin(_t * lerpf(12.0, 30.0, run)))
			_lean = 0.12 * sin(_t * 15.0)
		"nf_yu": # 甩尾
			_wave = lerpf(0.05, 0.13, run)
			_twist = 0.45 * sin(_t * 13.0)
		"nf_gou": # 蹬腿跑，一颠一颠
			_leg = 0.75 * run
			_lean = 0.22 * run * sin(_t * 26.0) + 0.10
		"nf_mao", "nf_shu", "nf_fen":
			_leg = 0.55 * run
			_twist = 0.18 * sin(_t * 24.0) * run + 0.10 * sin(_t * 3.0)
		"nf_tu": # 蹦的时候拉长，长度由升降速度管，这里只管耳朵往后
			_lean = -0.25 * run
		"nf_cha": # 先仰，再一弯腰整杯泼出去
			_lean = -0.35 if st == "windup" else (0.75 if st == "active" else 0.15)
			_puff = 0.10 * absf(sin(_t * 16.0)) if st == "windup" else 0.0
		"nf_ping": # 一挤一挤往外喂
			_puff = 0.16 * sin(_t * 8.0)
			_lean = 0.22
		"nf_dou":
			_twist = 0.5 * sin(_t * 9.0)
			_puff = 0.10 * sin(_t * 18.0)
		"nf_shi":
			_wave = 0.025
			_puff = 0.07 * sin(_t * 4.0)


# ---- 角、光环、怒气筋 ----

func _dress() -> void:
	for c: Node in acc.get_children():
		c.queue_free()
	var u: float = _box.size.y # 模型自己的单位
	match skin:
		"emo":
			for side: float in [-1.0, 1.0]:
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				var p := Vector3(side * 0.055, -0.085, 0.02) * u
				var ang: float = 1.05
				for i: int in range(6): # 一节一节弯上去的角，每节从上一节的头上接着长
					var ln: float = (0.062 - 0.004 * i) * u
					var d := Vector3(side * sin(ang), cos(ang), 0.0)
					OldMoves._part(st, OldMoves._cyl(lerpf(0.046, 0.0, (i + 1) / 6.0) * u, lerpf(0.046, 0.0, i / 6.0) * u, ln * 1.25, 10), Transform3D(Basis(Vector3.BACK, -side * ang), p + d * ln * 0.5), Color("#2a0d14") if i % 2 == 0 else Color("#e8482a"))
					p += d * ln
					ang -= 0.30
				acc.add_child(OldMoves._solid(st, 2.4))
		"shenge":
			var tm := TorusMesh.new()
			tm.inner_radius = 0.165 * u
			tm.outer_radius = 0.205 * u
			tm.rings = 28
			tm.ring_segments = 8
			var h: MeshInstance3D = SageFx.toon_mesh(tm, Color("#ffcf4a"), 2.2)
			h.position.y = 0.10 * u
			acc.add_child(h)
		"fennu":
			for q: Array in [[0.05, 0.02, 0.6], [0.05, -0.02, -0.6], [0.11, 0.02, -0.6], [0.11, -0.02, 0.6]]: # 井字青筋
				var b: MeshInstance3D = SageFx.box(Vector3(0.062, 0.017, 0.02) * u, Color("#8a0f1c"), 1.6)
				b.position = Vector3(float(q[0]), -0.06 + float(q[1]) * 1.2, 0.13) * u
				b.rotation.z = q[2]
				acc.add_child(b)


# ---- 残影 ----

## 冲过去留个果冻影子。没有立体皮就返回 false，让外面照旧用贴纸残影
static func ghost(src: Sprite3D, parent: Node3D, tint: Color, sec: float) -> bool:
	var s: NaiSkin = of(src)
	if s == null or not s._on or s.mesh.mesh == null:
		return false
	var m := ShaderMaterial.new()
	m.shader = GHOST
	for k: String in s._params:
		if k not in ["hole", "hole_k"]:
			m.set_shader_parameter(k, s._params[k])
	m.set_shader_parameter("col", tint)
	m.set_shader_parameter("inflate", -0.012)
	m.set_shader_parameter("alpha", 0.62)
	m.render_priority = -1
	var g := MeshInstance3D.new()
	g.mesh = s.mesh.mesh
	g.material_override = m
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.extra_cull_margin = 6.0
	parent.add_child(g)
	g.global_transform = s.global_transform
	var tw: Tween = g.create_tween()
	tw.tween_method(func(k: float) -> void: m.set_shader_parameter("alpha", k), 0.62, 0.0, sec * 1.25)
	tw.tween_callback(g.queue_free)
	return true


# 家人：名字 → [模型, 颜色]。own = 用贴图原色
const FAMILY := {
	"nai_cha": ["nf_cha", "own"], "nai_dan": ["nf_dan", "own"], "nai_dou": ["nf_dou", "own"], "nai_fen": ["nf_fen", "own"], "nai_gou": ["nf_gou", "own"],
	"nai_ji": ["nf_ji", "own"], "nai_mao": ["nf_mao", "own"], "nai_ping": ["nf_ping", "own"], "nai_shi": ["nf_shi", "own"], "nai_shu": ["nf_shu", "own"],
	"nai_tu": ["nf_tu", "own"], "nai_yu": ["nf_yu", "own"], "xiao_nai_wa": ["nf_wa", "own"], "dou_nai": ["nf_dounai", "own"], "xigema_nai": ["gold", "bengzhu"],
}
