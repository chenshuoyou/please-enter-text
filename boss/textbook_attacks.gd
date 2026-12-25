class_name TextbookAttacks
extends RefCounted
## 课本 Boss《高等数学》《大学物理》全部招式 3D 实体与特效组件：
## - 一阶段 6 招（翻页飞刃、合书拍击、课后习题轰炸、划重点、无穷印章、期末周）
## - 二阶段数学 9 招（高斯×2、欧拉×2、莱布尼茨、黎曼、笛卡尔、傅里叶、费马）
## - 二阶段物理 10 招（牛顿×3、伽利略、阿基米德、爱因斯坦×2、麦克斯韦、薛定谔、海森堡在主体内实现）
## - 终末技视觉（18m 核爆圈+蘑菇云 / 18m 归零“0”形网格圈+布劳威尔不动点+线框擦除）

const P5_RED := Color(0.82, 0.08, 0.16)
const P5_CREAM := Color(0.95, 0.89, 0.74)
const P5_BLACK := Color(0.08, 0.07, 0.09)
const GOLD := Color(1.0, 0.82, 0.24)
const CYAN := Color(0.42, 0.90, 1.0)
const HIGHLIGHT_YELLOW := Color(1.0, 0.95, 0.16)


static func _make_unshaded_mat(col: Color, alpha: float = 1.0, emission_e: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col.r, col.g, col.b, alpha if alpha >= 0.99 else alpha * 0.72)
	if alpha < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if emission_e > 0.01:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emission_e * (1.0 if alpha >= 0.99 else 0.3) # 铺在地上的范围不发光，发光留给真正打人的东西
	return m


static var _ring_tex: ImageTexture = null

## 一道利落的细圈（半径占图的 0.465，对应平面边长 = 半径 × 2.15）
static func thin_ring() -> ImageTexture:
	if _ring_tex == null:
		var img := Image.create(512, 512, false, Image.FORMAT_RGBA8)
		for y: int in range(512):
			for x: int in range(512):
				var r: float = Vector2(x - 255.5, y - 255.5).length() / 512.0
				var a: float = clampf((0.0085 - absf(r - 0.462)) * 512.0, 0.0, 1.0)
				var an: float = fposmod(atan2(float(y) - 255.5, float(x) - 255.5) / TAU * 40.0, 1.0)
				a = maxf(a, clampf((0.0035 - absf(r - 0.442)) * 512.0, 0.0, 1.0) * (1.0 if an < 0.6 else 0.0)) # 里面再来一圈虚线
				img.set_pixel(x, y, Color(1, 1, 1, a))
		_ring_tex = ImageTexture.create_from_image(img)
	return _ring_tex


## 漫画闪电：贴着地往前劈的折线，三层套色（墨、青、白）
static func zigzag(length: float, width: float, bends: int) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var mid: PackedVector2Array = []
	for i: int in range(bends + 1):
		var k: float = float(i) / float(bends)
		mid.append(Vector2(0.0 if i in [0, bends] else (width * 0.75 * (1.0 if i % 2 == 0 else -1.0) * randf_range(0.6, 1.0)), (k - 0.5) * length + (0.0 if i in [0, bends] else randf_range(-0.25, 0.25))))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES) # 三层放同一个面里，先画的在下面，顺序才不会乱
	var at: int = 0
	for layer: Array in [[1.0, Color("#0d1524"), 0.0], [0.66, Color("#35c8f0"), 0.03], [0.26, Color.WHITE, 0.06]]:
		for i: int in range(mid.size()):
			var a: Vector2 = mid[maxi(i - 1, 0)]
			var b: Vector2 = mid[mini(i + 1, mid.size() - 1)]
			var nrm: Vector2 = (b - a).orthogonal().normalized()
			var w: float = width * 0.5 * float(layer[0]) * (0.25 if i in [0, mid.size() - 1] else 1.0)
			for sgn: float in [-1.0, 1.0]:
				var q: Vector2 = mid[i] + nrm * w * sgn
				st.set_color(layer[1])
				st.add_vertex(Vector3(q.x, float(layer[2]), q.y))
			if i > 0:
				for o: int in [-2, -1, 0, 0, -1, 1]:
					st.add_index(at + o)
			at += 2
	st.commit(mesh)
	return mesh


static func _make_label3d(txt: String, col: Color, outline_col: Color, fsize: int = 56, px: float = 0.013) -> Label3D:
	var lbl := Label3D.new()
	lbl.text = txt
	lbl.font = FX.get_ui_font()
	lbl.font_size = fsize
	lbl.outline_size = 10
	lbl.pixel_size = px
	lbl.modulate = col
	lbl.outline_modulate = outline_col
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.shaded = false
	lbl.no_depth_test = false
	return lbl


static func _hit_player(player: Node3D, dmg: int, src_pos: Vector3, src_key: String, stun: float = 0.0, slow_sec: float = 0.0, slow_mult: float = 1.0) -> bool:
	if not is_instance_valid(player):
		return false
	if player.has_method("take_damage"):
		return bool(player.call("take_damage", dmg, src_pos, stun, slow_sec, slow_mult, false, src_key))
	return false


## 1. 通用可弹反课本弹幕（翻页飞刃 / 无穷印章 ∞ / 高斯数字弹 & 5050 巨弹 / 笛卡尔曲线弹 / 傅里叶方波弹）
class TextbookProjectile extends Node3D:
	var _dir: Vector3 = Vector3.FORWARD
	var _speed: float = 12.0
	var _dmg: int = 8
	var _reflect: float = 1.0 # 弹回去打 Boss 时伤害打几折
	var _hit_radius: float = 0.65
	var _life: float = 4.2
	var _age: float = 0.0
	var _owner_boss: Node3D = null
	var _player: Node3D = null
	var _parried: bool = false
	var _homing_turn: float = 0.0
	var _sine_amp: float = 0.0
	var _sine_freq: float = 0.0
	var _sine_phase: float = 0.0
	var _base_origin: Vector3 = Vector3.ZERO
	var _base_perp: Vector3 = Vector3.RIGHT
	var _src_key: String = "textbook_proj"
	var _mesh_root: Node3D = null
	var _spin_speed: float = 0.0
	var _upright: bool = false # 数字弹一直正对镜头，才看得清
	var _block: MeshInstance3D = null

	func setup_proj(cfg: Dictionary) -> void:
		add_to_group(&"projectiles")
		_owner_boss = cfg.get("boss") as Node3D
		_player = cfg.get("player") as Node3D
		var raw_dir: Vector3 = cfg.get("dir", Vector3.FORWARD) as Vector3
		raw_dir.y = 0.0
		_dir = raw_dir.normalized() if raw_dir.length_squared() > 0.001 else Vector3.FORWARD
		_speed = float(cfg.get("speed", 12.0))
		_dmg = int(cfg.get("damage", 8))
		_reflect = float(cfg.get("reflect", 1.0))
		_hit_radius = float(cfg.get("radius", 0.65))
		_life = float(cfg.get("life", 4.2))
		_homing_turn = float(cfg.get("homing_turn", 0.0))
		_sine_amp = float(cfg.get("sine_amp", 0.0))
		_sine_freq = float(cfg.get("sine_freq", 0.0))
		_sine_phase = float(cfg.get("sine_phase", 0.0))
		_src_key = String(cfg.get("src_key", "textbook_proj"))
		_spin_speed = float(cfg.get("spin", 0.0))
		var start_pos: Vector3 = cfg.get("pos", Vector3.ZERO) as Vector3
		global_position = start_pos
		_base_origin = start_pos
		_base_perp = Vector3(-_dir.z, 0.0, _dir.x)

		_mesh_root = Node3D.new()
		add_child(_mesh_root)

		var style: String = String(cfg.get("style", "page"))
		var label_txt: String = String(cfg.get("text", ""))
		var col: Color = cfg.get("color", P5_CREAM) as Color

		if style == "page":
			_mesh_root.add_child(BookRig.blade())
		elif style == "stamp59":
			var s: Node3D = BookRig.stamp(_hit_radius)
			s.basis = Basis(Vector3.RIGHT, 0.5)
			_mesh_root.add_child(s)
		elif style == "orb":
			if label_txt.is_empty() or label_txt == "sin":
				_mesh_root.add_child(SageFx.ball(_hit_radius * 0.72, col))
				_mesh_root.add_child(SageFx.ball(_hit_radius * 0.34, Color.WHITE, 0.5))
				(_mesh_root.get_child(1) as Node3D).position = Vector3(0, _hit_radius * 0.5, _hit_radius * 0.2)
			elif label_txt == "G": # 被引力卷进来的小行星
				_mesh_root.add_child(BookRig.iron(_hit_radius * 0.85))
				_spin_speed = 5.0
			else: # 数字自己就是子弹
				_upright = true
				var g: MeshInstance3D = SageFx.glyph(label_txt, col, _hit_radius * (2.4 if _hit_radius < 1.0 else 2.1), 0.26, 3.4)
				_mesh_root.add_child(g)
				_mesh_root.basis = SageFx.face_cam()
		elif style == "wave_block":
			_block = SageFx.box(Vector3(_hit_radius * 1.9, 1.5, _hit_radius * 1.1), col, 3.0)
			_mesh_root.add_child(_block)

	func is_parryable() -> bool:
		return not _parried

	func is_parried() -> bool:
		return _parried

	func parry(new_dir: Vector3, _aim_world: Vector3 = Vector3.ZERO, is_perfect: bool = false, _parrier: Node = null) -> void:
		if _parried:
			return
		_parried = true
		_homing_turn = 0.0
		_sine_amp = 0.0
		var nd := Vector3(new_dir.x, 0.0, new_dir.z)
		if is_instance_valid(_owner_boss):
			var to_b := Vector3(_owner_boss.global_position.x - global_position.x, 0.0, _owner_boss.global_position.z - global_position.z)
			if to_b.length_squared() > 0.04:
				nd = to_b
		_dir = nd.normalized() if nd.length_squared() > 0.001 else -_dir
		_speed = maxf(_speed * 1.65, 18.0)
		_dmg = maxi(1, roundi((22 if is_perfect else 14) * _reflect))
		_age = 0.0
		_life = 2.8
		FX.spawn_sparks(global_position, Vector3.UP, 14, Palette.PARRY_GOLD)

	func _physics_process(delta: float) -> void:
		if Time.get_ticks_msec() < int(get_meta("sage_slow_until", 0)):
			delta *= Tuning.TEXTBOOK_GIFT_TIME_MULT
		_age += delta
		if _age >= _life:
			queue_free()
			return
		if not _parried and _homing_turn > 0.0 and is_instance_valid(_player):
			var to_p := Vector3(_player.global_position.x - global_position.x, 0.0, _player.global_position.z - global_position.z)
			if to_p.length_squared() > 0.25:
				var desired: Vector3 = to_p.normalized()
				var cur_ang: float = atan2(_dir.x, _dir.z)
				var dst_ang: float = atan2(desired.x, desired.z)
				var diff: float = wrapf(dst_ang - cur_ang, -PI, PI)
				var step: float = clampf(diff, -_homing_turn * delta, _homing_turn * delta)
				var na: float = cur_ang + step
				_dir = Vector3(sin(na), 0.0, cos(na))

		if _sine_amp > 0.01 and not _parried:
			var dist_fwd: float = _speed * _age
			var lat: float = sin(dist_fwd * _sine_freq + _sine_phase) * _sine_amp
			global_position = Vector3(
				_base_origin.x + _dir.x * dist_fwd + _base_perp.x * lat,
				_base_origin.y,
				_base_origin.z + _dir.z * dist_fwd + _base_perp.z * lat
			)
		else:
			global_position += _dir * _speed * delta

		if _block != null: # 方波墙：像均衡器一样一高一低
			_block.scale.y = 1.0 + 0.55 * signf(sin(_age * 9.0 + _sine_phase * 2.6)) * minf(_age * 4.0, 1.0)
		if _mesh_root != null:
			if _upright:
				_mesh_root.rotation.z = 0.22 * sin(_age * 9.0)
			elif _spin_speed != 0.0:
				_mesh_root.rotation.y += _spin_speed * delta
			else:
				_mesh_root.rotation.y = atan2(_dir.x, _dir.z)

		if _parried:
			if is_instance_valid(_owner_boss):
				var db: float = Vector2(global_position.x - _owner_boss.global_position.x, global_position.z - _owner_boss.global_position.z).length()
				if db <= _hit_radius + Tuning.TEXTBOOK_HIT_RADIUS:
					if _owner_boss.has_method("take_damage"):
						_owner_boss.call("take_damage", _dmg, _dir, global_position, "弹反", true)
					FX.spawn_sparks(global_position, Vector3.UP, 16, Palette.PARRY_GOLD)
					queue_free()
		else:
			if is_instance_valid(_player):
				var dp: float = Vector2(global_position.x - _player.global_position.x, global_position.z - _player.global_position.z).length()
				if dp <= _hit_radius + Tuning.PLAYER_RADIUS:
					TextbookAttacks._hit_player(_player, _dmg, global_position, _src_key)
					FX.spawn_sparks(global_position, Vector3.UP, 10, P5_RED)
					queue_free()


## 2. 合书拍击：地面书本形状矩形预警框
class BookSlamWarning extends DangerZone:
	func setup_box(hx: float, hz: float, dur: float) -> void:
		make(Shape.RECT, {"width": hx * 2.0, "length": hz * 2.0}, maxf(dur, 0.2), P5_RED)
		(get_child(0) as Node3D).position.z = 0.0 # 拍下来的书以中心为准，不是往前伸
		_dz_center = true


## 3. 课后习题轰炸 / 牛顿苹果雨 / 伽利略铁球 通用高空坠落打击
class FallingStrikeNode extends Node3D:
	var _age: float = 0.0
	var _warn_sec: float = 0.9
	var _radius: float = 2.0
	var _dmg: int = 11
	var _stun: float = 0.0
	var _src_key: String = "textbook_homework"
	var _player: Node3D = null
	var _falling_vis: Node3D = null
	var _warn: DangerZone = null
	var _impacted: bool = false
	var _post_timer: float = 0.45
	var _kind: String = "homework"
	var _from := Vector3(0.0, 13.5, 0.0)
	var _twist := Vector3.ZERO

	func setup_drop(cfg: Dictionary) -> void:
		_player = cfg.get("player") as Node3D
		_warn_sec = float(cfg.get("warn_sec", 0.9))
		_radius = float(cfg.get("radius", 2.0))
		_dmg = int(cfg.get("damage", 11))
		_stun = float(cfg.get("stun", 0.0))
		_src_key = String(cfg.get("src_key", "textbook_homework"))
		var pos: Vector3 = cfg.get("pos", Vector3.ZERO) as Vector3
		var gy: float = FX.sample_ground_y(pos, Tuning.BLOCK_ROAD_Y)
		global_position = Vector3(pos.x, gy + 0.04, pos.z)

		_warn = DangerZone.new()
		add_child(_warn)
		_warn.make(DangerZone.Shape.DISC, {"radius": _radius}, _warn_sec, P5_RED)

		_falling_vis = Node3D.new()
		_falling_vis.position = Vector3(0.0, 14.0, 0.0)
		add_child(_falling_vis)

		_kind = String(cfg.get("kind", "homework"))
		if _kind == "homework":
			_falling_vis.add_child(BookRig.homework())
		elif _kind == "apple":
			var ap: Node3D = BookRig.apple()
			ap.scale = Vector3.ONE * 0.95
			_falling_vis.add_child(ap)
		elif _kind == "iron_ball":
			_falling_vis.add_child(BookRig.iron(float(cfg.get("ball_radius", 0.95))))
		_from = cfg.get("from", Vector3(0.0, 13.5, 0.0)) as Vector3 # 从哪儿掉（相对落点）
		_falling_vis.position = _from
		_twist = Vector3(randf_range(-3, 3), randf_range(-4, 4), randf_range(-3, 3)) if _kind != "iron_ball" else Vector3(4, 0, 2)

	func _process(delta: float) -> void:
		_age += delta
		if not _impacted:
			var p: float = clampf(_age / maxf(_warn_sec, 0.1), 0.0, 1.0)
			if _falling_vis != null:
				# 自由落体二次加速视觉 h = H * (1 - p^2)
				_falling_vis.position = Vector3(_from.x * (1.0 - p), lerpf(_from.y, 0.45, p * p), _from.z * (1.0 - p))
				_falling_vis.rotation = _twist * (1.0 - p)
			if p >= 1.0:
				_do_impact()
		else:
			_post_timer -= delta
			if _post_timer <= 0.0:
				queue_free()

	func _do_impact() -> void:
		_impacted = true
		SFX.play("wood_break" if _src_key == "textbook_homework" else "metal_break", -2.0)
		var layer: Node3D = get_parent() as Node3D
		var up: Vector3 = global_position + Vector3.UP * 0.3
		SageFx.shock(global_position, _radius * 1.15, P5_CREAM if _kind == "homework" else (P5_RED if _kind == "apple" else Color("#8f98a8")), 0.32)
		if _kind == "homework":
			SageFx.pages(up, 9, 5.0, Vector3.ZERO, SageFx.CREAM, 5.0)
		elif _kind == "apple": # 砸开花
			_falling_vis.visible = false
			ChunkBurst.burst(layer, up, 9, [Color("#d61f2c"), Color("#fff1cf"), Color("#fff1cf"), Color("#3fae4a")], 0.30, 5.0, 6.0, 0.35, 0.7)
		else:
			HeroFx.crack(layer, global_position, _radius * 0.9, 4.0)
			ChunkBurst.slabs(layer, global_position, _radius * 0.8, HeroFx.stone(), 1.0)
			ChunkBurst.burst(layer, up, 9, HeroFx.stone(), 0.30, 5.5, 7.0, 0.5, 0.8)
		FX.add_trauma(0.26)
		if is_instance_valid(_player):
			var d: float = Vector2(_player.global_position.x - global_position.x, _player.global_position.z - global_position.z).length()
			if d <= _radius + Tuning.PLAYER_RADIUS * 0.5:
				TextbookAttacks._hit_player(_player, _dmg, global_position, _src_key, _stun)
				if _stun > 0.0:
					FX.spawn_popup(_player.global_position + Vector3(0.0, 2.0, 0.0), "砸中眩晕!", false, GOLD)
		if is_instance_valid(_warn):
			_warn.queue_free()


## 4. 划重点：地面荧光笔黄色高亮带（踩上持续扣血）
class HighlighterLineNode extends Node3D:
	var _age: float = 0.0
	var _warn_sec: float = 0.55
	var _dur: float = 4.6
	var _len: float = 13.0
	var _width: float = 1.25
	var _dps: int = 7
	var _player: Node3D = null
	var _dir: Vector3 = Vector3.FORWARD
	var _mat: ShaderMaterial = null
	var _tick_cd: float = 0.0

	func setup_line(start_pos: Vector3, dir_xz: Vector3, length: float, width: float, dur: float, dps: int, player: Node3D) -> void:
		_player = player
		_len = length
		_width = width
		_dur = dur
		_dps = dps
		var d := Vector3(dir_xz.x, 0.0, dir_xz.z)
		_dir = d.normalized() if d.length_squared() > 0.001 else Vector3.FORWARD
		var gy: float = FX.sample_ground_y(start_pos, Tuning.BLOCK_ROAD_Y)
		global_position = Vector3(start_pos.x, gy + 0.05, start_pos.z)
		rotation.y = atan2(_dir.x, _dir.z)

		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(_width, _len)
		mi.mesh = pm
		mi.position = Vector3(0.0, 0.0, _len * 0.5)
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://boss/highlighter.gdshader") as Shader
		_mat.render_priority = 2
		_mat.set_shader_parameter("len", _len)
		_mat.set_shader_parameter("seed", randf() * 50.0)
		mi.material_override = _mat
		add_child(mi)
		_pen = BookRig.marker() # 一支大荧光笔拖着划过去
		_pen.scale = Vector3.ONE * 1.25
		add_child(_pen)

	var _pen: Node3D = null

	func _process(delta: float) -> void:
		_age += delta
		if is_instance_valid(_pen):
			var k: float = clampf(_age / _warn_sec, 0.0, 1.0)
			_pen.position = Vector3(0.12 * sin(_age * 60.0) * (1.0 - k), 0.05 + 3.5 * clampf((_age - _warn_sec) / 0.3, 0.0, 1.0), _len * k)
			_pen.rotation = Vector3(0.75, 0.0, 0.3)
			if _age > _warn_sec + 0.3:
				_pen.queue_free()
		if _age >= _warn_sec + _dur:
			queue_free()
			return
		var active: bool = _age >= _warn_sec
		_mat.set_shader_parameter("progress", clampf(_age / _warn_sec, 0.0, 1.0)) # 刷完那一下开始算伤害
		_mat.set_shader_parameter("alpha", 0.36 if not active else 0.66 * clampf((_warn_sec + _dur - _age) / 0.8, 0.0, 1.0))
		if active and is_instance_valid(_player):
			_tick_cd -= delta
			if _tick_cd <= 0.0:
				var local_p: Vector3 = to_local(_player.global_position)
				if absf(local_p.x) <= _width * 0.5 + 0.25 and local_p.z >= -0.2 and local_p.z <= _len + 0.2:
					_tick_cd = 0.50
					TextbookAttacks._hit_player(_player, maxi(1, int(roundf(float(_dps) * 0.5))), global_position, "textbook_highlighter")


## 5. 高斯 · 正态分布：地面钟形曲线范围（中间最高伤、两边递减）
class NormalDistributionZone extends Node3D:
	var _age: float = 0.0
	var _warn_sec: float = 1.05
	var _player: Node3D = null
	var _impacted: bool = false
	var _half_span: float = 8.0
	var _depth: float = 4.2
	var _cols: Array[MeshInstance3D] = []
	var _bell: MeshInstance3D = null
	var _warn: DangerZone = null

	func setup_zone(center_pos: Vector3, yaw: float, player: Node3D) -> void:
		_player = player
		global_position = SageFx.ground(center_pos)
		rotation.y = yaw
		_warn = DangerZone.new()
		add_child(_warn)
		_warn.make(DangerZone.Shape.RECT, {"width": _half_span * 2.0, "length": _depth * 1.44}, _warn_sec, P5_RED)
		(_warn.get_child(0) as Node3D).position.z = 0.0
		_warn._dz_center = true
		var segs: int = 15
		var w: float = _half_span * 2.0 / segs
		for i: int in range(segs):
			var u: float = ((float(i) + 0.5) / float(segs)) * 2.0 - 1.0
			var bell: float = exp(-u * u * 4.2)
			var c: Color = P5_RED if absf(u) < 0.28 else (Color("#ffb52e") if absf(u) < 0.62 else Color("#3f9fd8"))
			var b: MeshInstance3D = SageFx.box(Vector3(w * 0.86, 0.35 + 5.2 * bell, _depth * 0.62), c, 2.6)
			b.position = Vector3(u * _half_span, 0.0, 0.0)
			b.set_meta("h", 0.35 + 5.2 * bell)
			b.set_meta("u", absf(u))
			b.scale.y = 0.01
			b.visible = false
			add_child(b)
			_cols.append(b)

	func _process(delta: float) -> void:
		_age += delta
		if not _impacted:
			var p: float = clampf(_age / _warn_sec, 0.0, 1.0)
			if p >= 1.0:
				_impacted = true
				_warn.queue_free()
				SageFx.shock(global_position, _half_span, GOLD)
				HeroFx.crack(get_parent() as Node3D, global_position, 3.4, 4.0)
				ChunkBurst.burst(get_parent() as Node3D, global_position + Vector3.UP * 0.4, 16, HeroFx.stone(), 0.34, 7.0, 8.0, 0.5, 0.9)
				SFX.play("explosion_bomb", -3.0)
				FX.add_trauma(0.45)
				if is_instance_valid(_player):
					var lp: Vector3 = to_local(_player.global_position)
					if absf(lp.x) <= _half_span and absf(lp.z) <= _depth * 0.72:
						var u: float = absf(lp.x) / _half_span
						var dmg: int = Tuning.TEXTBOOK_GAUSS_NORMAL_MAX_DMG if u < 0.28 else (Tuning.TEXTBOOK_GAUSS_NORMAL_MID_DMG if u < 0.62 else Tuning.TEXTBOOK_GAUSS_NORMAL_EDGE_DMG)
						TextbookAttacks._hit_player(_player, dmg, global_position, "textbook_gauss_normal")
		else:
			var t: float = _age - _warn_sec
			for b: MeshInstance3D in _cols: # 从中间往两边一根根窜起来，再从两边往中间落回去
				var lag: float = float(b.get_meta("u")) * 0.16
				var up: float = 1.0 - pow(1.0 - clampf((t - lag) / 0.14, 0.0, 1.0), 3.0)
				var dn: float = clampf((t - 0.62 + lag) / 0.26, 0.0, 1.0)
				var k: float = maxf(0.01, up * (1.0 - dn * dn) * (1.0 + 0.10 * sin(clampf((t - lag) * 9.0, 0.0, PI))))
				b.visible = t > lag
				b.scale.y = k
				b.position.y = float(b.get_meta("h")) * k * 0.5
			if t >= 0.95:
				queue_free()


## 6. 欧拉 · 最美公式 e^iπ+1=0：五个符号绕玩家旋转收缩爆炸，站在中心“0”不受伤
class EulerIdentityNode extends Node3D:
	var _age: float = 0.0
	var _dur: float = 2.0
	var _player: Node3D = null
	var _syms: Array[Node3D] = []
	var _exploded: bool = false
	var _safe_r: float = 1.65
	var _warn: DangerZone = null

	func setup_euler(center_pos: Vector3, player: Node3D) -> void:
		_player = player
		_safe_r = Tuning.TEXTBOOK_EULER_SAFE_RADIUS
		var gy: float = FX.sample_ground_y(center_pos, Tuning.BLOCK_ROAD_Y)
		global_position = Vector3(center_pos.x, gy + 0.06, center_pos.z)

		# 外爆炸预警大圈（半径 5.8m）
		_warn = DangerZone.new()
		add_child(_warn)
		_warn.make(DangerZone.Shape.RING, {"radius": 6.0, "inner": _safe_r}, _dur, P5_RED)

		# 中心“0”是安全点：地上一个绿圈，里面立着个 0
		var safe := MeshInstance3D.new()
		var scyl := CylinderMesh.new()
		scyl.top_radius = _safe_r
		scyl.bottom_radius = _safe_r
		scyl.height = 0.04
		safe.mesh = scyl
		safe.material_override = TextbookAttacks._make_unshaded_mat(Color(0.32, 0.96, 0.62), 0.62, 2.8)
		add_child(safe)
		_ring = SageFx.circle(self, "euler", 6.0, _dur - 0.1, _dur * 0.8)
		_ring.position.y = 0.02
		SageFx.setp(_ring, "body", 0.12)

		var labels: Array[String] = ["e", "i", "π", "1", "0"]
		var cols: Array[Color] = [Color("#ff5a4a"), Color("#ffc833"), Color("#4fc3ff"), Color("#c78bff"), Color("#7dffb0")]
		for i: int in range(5):
			var holder := Node3D.new()
			var g: MeshInstance3D = SageFx.glyph(labels[i], cols[i], 2.5, 0.35, 3.6)
			g.position = Vector3(0.0, 1.5, 0.0)
			g.basis = SageFx.face_cam() * Basis.from_scale(Vector3.ONE * 2.5)
			holder.add_child(g)
			add_child(holder)
			_syms.append(holder)

	var _ring: MeshInstance3D = null

	func _process(delta: float) -> void:
		_age += delta
		if not _exploded:
			var p: float = clampf(_age / _dur, 0.0, 1.0)
			var r: float = lerpf(5.8, 0.45, p * p)
			var base_ang: float = _age * 3.4
			for i: int in range(_syms.size()):
				var a: float = base_ang + float(i) * (TAU / 5.0)
				_syms[i].position = Vector3(cos(a) * r, 1.6 * p * p + 0.25 * sin(_age * 6.0 + i), sin(a) * r)
			if p >= 1.0:
				_exploded = true
				_warn.queue_free()
				SFX.play("explosion_bomb", -1.0)
				SageFx.shock(global_position, 7.0, GOLD, 0.5)
				ChunkBurst.burst(get_parent() as Node3D, global_position + Vector3.UP * 2.6, 26, [Color("#ff5a4a"), Color("#ffc833"), Color("#4fc3ff"), Color("#c78bff"), Color("#7dffb0")], 0.42, 8.0, 7.0, 0.5, 0.9)
				HeroFx.crack(get_parent() as Node3D, global_position, 5.0, 4.0)
				for s: Node3D in _syms:
					s.visible = false
				FX.add_trauma(0.55)
				if is_instance_valid(_player):
					var d: float = Vector2(_player.global_position.x - global_position.x, _player.global_position.z - global_position.z).length()
					if d > _safe_r and d <= 6.0:
						TextbookAttacks._hit_player(_player, Tuning.TEXTBOOK_EULER_ID_DAMAGE, global_position, "textbook_euler_identity")
					elif d <= _safe_r:
						FX.spawn_popup(_player.global_position + Vector3(0.0, 2.2, 0.0), "站在 0 点免疫!", false, Color(0.45, 1.0, 0.72))
		elif _age >= _dur + 0.55:
			queue_free()


## 7. 欧拉 · 七桥问题：地上 7 座发光桥，每座只能走一次，重走被电
class EulerSevenBridgesNode extends Node3D:
	var _age: float = 0.0
	var _dur: float = 7.5
	var _player: Node3D = null
	var _bridges: Array[Dictionary] = []

	func setup_bridges(center_pos: Vector3, player: Node3D) -> void:
		_player = player
		var gy: float = FX.sample_ground_y(center_pos, Tuning.BLOCK_ROAD_Y)
		global_position = Vector3(center_pos.x, gy + 0.06, center_pos.z)

		# 围绕中心布置 7 座发光石桥
		for i: int in range(7):
			var ang: float = float(i) * (TAU / 7.0)
			var dist: float = 4.2 if i % 2 == 0 else 5.8
			var bpos := Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
			var root := Node3D.new()
			root.position = bpos
			root.rotation.y = ang + PI * 0.5
			add_child(root)

			var br: Node3D = SageFx.bridge(Color("#4fc3ff"))
			br.scale = Vector3(1, 0.05, 1)
			root.add_child(br)
			var tw: Tween = br.create_tween()
			tw.tween_interval(0.05 * i)
			tw.tween_property(br, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_bridges.append({
				"root": root,
				"mat": (br.get_child(0) as MeshInstance3D).material_override,
				"state": 0, # 0=未走, 1=正在首踏, 2=已走过(再踩触电)
				"zap_cd": 0.0,
			})
		var river: MeshInstance3D = SageFx.circle(self, "euler", 3.0, _dur - 0.4)
		river.position.y = 0.02

	func _process(delta: float) -> void:
		_age += delta
		if _age >= _dur:
			queue_free()
			return
		if not is_instance_valid(_player):
			return
		for b: Dictionary in _bridges:
			var rnode: Node3D = b["root"] as Node3D
			var lp: Vector3 = rnode.to_local(_player.global_position)
			var inside: bool = absf(lp.x) <= 0.95 and absf(lp.z) <= 1.65
			var st: int = int(b["state"])
			b["zap_cd"] = maxf(0.0, float(b["zap_cd"]) - delta)
			if inside:
				if st == 0:
					b["state"] = 1
					(b["mat"] as ShaderMaterial).set_shader_parameter("tint", Color(1.0, 0.80, 0.28))
				elif st == 2 and float(b["zap_cd"]) <= 0.0:
					b["zap_cd"] = 0.85
					SFX.play("electric_break", -1.0)
					SageFx.bolt(_player.global_position, Color("#46b4ff"), 6.0)
					FX.spawn_popup(_player.global_position + Vector3(0.0, 2.1, 0.0), "七桥重走·触电!", false, CYAN)
					TextbookAttacks._hit_player(_player, Tuning.TEXTBOOK_EULER_BRIDGE_DAMAGE, rnode.global_position, "textbook_euler_bridge", 0.25)
			else:
				if st == 1:
					b["state"] = 2
					(b["mat"] as ShaderMaterial).set_shader_parameter("tint", Color(0.95, 0.20, 0.24)) # 红了就别再踩


## 8. 莱布尼茨 · 积分镰刀：巨大“∫”横扫，扫过面积发光并造成伤害
class LeibnizIntegralScytheNode extends Node3D:
	var _age: float = 0.0
	var _warn_sec: float = 0.65
	var _sweep_sec: float = 0.75
	var _radius: float = 8.2
	var _start_yaw: float = 0.0
	var _sweep_arc: float = deg_to_rad(140.0)
	var _player: Node3D = null
	var _scythe_pivot: Node3D = null
	var _hit_done: bool = false

	func setup_scythe(origin: Vector3, aim_dir: Vector3, player: Node3D) -> void:
		_player = player
		_radius = Tuning.TEXTBOOK_LEIBNIZ_SWEEP_RADIUS
		var gy: float = FX.sample_ground_y(origin, Tuning.BLOCK_ROAD_Y)
		global_position = Vector3(origin.x, gy + 0.08, origin.z)
		var base_yaw: float = atan2(aim_dir.x, aim_dir.z)
		_start_yaw = base_yaw - _sweep_arc * 0.5

		var cone := DangerZone.new()
		cone.rotation.y = base_yaw
		add_child(cone)
		cone.make(DangerZone.Shape.CONE, {"radius": _radius, "half_angle": _sweep_arc * 0.5}, _warn_sec, P5_RED)
		_cone = cone
		_area = SageFx.spell(self, 0, _radius, Color("#ffc833"), Color("#5a1624"), 3) # 扫过的面积一条条填上
		_area.rotation.y = base_yaw
		SageFx.setp(_area, "half_ang", _sweep_arc * 0.5)
		SageFx.setp(_area, "inner", 0.12)

		_scythe_pivot = Node3D.new()
		_scythe_pivot.rotation.y = _start_yaw
		add_child(_scythe_pivot)
		# 一个跟半条街一样长的“∫”，躺着当镰刀抡
		_blade = SageFx.integral(_radius * 0.92, Color("#ffc833"))
		_blade.position = Vector3(0.0, 1.1, _radius * 0.07)
		_scythe_pivot.add_child(_blade)
		_blade.scale = Vector3.ONE * 0.01

	var _cone: DangerZone = null
	var _area: MeshInstance3D = null
	var _blade: MeshInstance3D = null

	func _process(delta: float) -> void:
		_age += delta
		if _blade != null: # 蓄力时从手里长出来，往后拧
			var g: float = clampf(_age / (_warn_sec * 0.7), 0.0, 1.0)
			g = 1.0 - pow(1.0 - g, 3.0)
			if _age > _warn_sec + _sweep_sec:
				g = clampf(1.0 - (_age - _warn_sec - _sweep_sec) / 0.22, 0.01, 1.0)
			_blade.scale = Vector3.ONE * maxf(g, 0.01)
		if _age < _warn_sec:
			_scythe_pivot.rotation.y = _start_yaw - 0.45 * sin(clampf(_age / _warn_sec, 0.0, 1.0) * PI)
			return
		if is_instance_valid(_cone):
			_cone.queue_free()
			SFX.play("whoosh", 3.0, 0.6)
		var t: float = clampf((_age - _warn_sec) / maxf(_sweep_sec, 0.1), 0.0, 1.0)
		var cur_yaw: float = _start_yaw + _sweep_arc * t
		SageFx.setp(_area, "k", t)
		SageFx.setp(_area, "fade", clampf(1.0 - (_age - _warn_sec - _sweep_sec) / 0.28, 0.0, 1.0))
		if _scythe_pivot != null:
			_scythe_pivot.rotation.y = cur_yaw
		if not _hit_done and is_instance_valid(_player):
			var to_p := Vector3(_player.global_position.x - global_position.x, 0.0, _player.global_position.z - global_position.z)
			var dist: float = to_p.length()
			if dist <= _radius + 0.35 and dist >= 0.6:
				var p_yaw: float = atan2(to_p.x, to_p.z)
				if absf(wrapf(p_yaw - cur_yaw, -PI, PI)) <= 0.26:
					_hit_done = true
					SFX.play("katana_slash", 1.5)
					TextbookAttacks._hit_player(_player, Tuning.TEXTBOOK_LEIBNIZ_DAMAGE, global_position, "textbook_leibniz_integral")
		if _age >= _warn_sec + _sweep_sec + 0.30:
			queue_free()


## 9. 黎曼 · 黎曼和：地面一排排矩形柱子按函数曲线高低依次升起（矮处可穿行）
class RiemannSumNode extends Node3D:
	var _age: float = 0.0
	var _warn_sec: float = 0.85
	var _hold_sec: float = 2.4
	var _player: Node3D = null
	var _cols: Array[Dictionary] = []
	var _hit_cd: float = 0.0

	func setup_riemann(center_pos: Vector3, yaw: float, player: Node3D, friendly_for_player: bool = false) -> void:
		_player = player if not friendly_for_player else null
		var gy: float = FX.sample_ground_y(center_pos, Tuning.BLOCK_ROAD_Y)
		global_position = Vector3(center_pos.x, gy, center_pos.z)
		rotation.y = yaw

		var n_cols: int = 9
		var col_w: float = 1.45
		var gap: float = 0.25
		var total_w: float = float(n_cols) * (col_w + gap)
		for i: int in range(n_cols):
			var u: float = float(i) / float(n_cols - 1)
			# 函数曲线高度：中间与两端错落，留出 2 个低矮可通行区间
			var h_val: float = 0.35 + 2.85 * absf(sin(u * PI * 2.0 + 0.45))
			var is_low_safe: bool = h_val < 1.15
			var x: float = -total_w * 0.5 + (float(i) + 0.5) * (col_w + gap)
			var col_c: Color = Color(0.35, 0.88, 0.55) if is_low_safe else (CYAN if friendly_for_player else P5_RED)
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(col_w, h_val, 1.35)
			mi.mesh = bm
			mi.position = Vector3(x, 0.06, 0.0)
			mi.scale = Vector3(1.0, 0.05, 1.0)
			mi.material_override = ChunkBurst.toon(0.0, 2.6, Color("#46d982") if is_low_safe else (Color("#4fc3ff") if friendly_for_player else (Color("#e0203a") if i % 2 == 0 else Color("#ff6a3c"))))
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			if friendly_for_player and not is_low_safe:
				# 只挡敌人：警察的碰撞认第 2 层，主角和他开的车不认，所以自己人穿得过去
				var blocker := StaticBody3D.new()
				blocker.collision_layer = 2
				blocker.collision_mask = 0
				var shape := CollisionShape3D.new()
				var box := BoxShape3D.new()
				box.size = Vector3(col_w, h_val, 1.35)
				shape.shape = box
				blocker.position = Vector3(x, h_val * 0.5, 0.0)
				blocker.add_child(shape)
				add_child(blocker)
			_cols.append({
				"mesh": mi,
				"x": x,
				"w": col_w,
				"h": h_val,
				"safe": is_low_safe,
				"delay": float(i) * 0.06,
				"up": false,
			})
		if not friendly_for_player: # 升起来之前先看得见要占哪一排
			_warn = DangerZone.new()
			add_child(_warn)
			_warn.make(DangerZone.Shape.RECT, {"width": total_w, "length": 1.7}, _warn_sec, P5_RED)
			(_warn.get_child(0) as Node3D).position = Vector3(0, 0.05, 0)
			_warn._dz_center = true

	var _warn: DangerZone = null

	func _process(delta: float) -> void:
		_age += delta
		if _age >= _warn_sec + _hold_sec:
			queue_free()
			return
		_hit_cd = maxf(0.0, _hit_cd - delta)
		for c: Dictionary in _cols:
			var dly: float = float(c["delay"])
			var mi: MeshInstance3D = c["mesh"] as MeshInstance3D
			var target_h: float = float(c["h"])
			var rise_t: float = clampf((_age - _warn_sec - dly) / 0.24, 0.0, 1.0)
			var sc_y: float = lerpf(0.05, 1.0, rise_t)
			if rise_t > 0.0 and not bool(c["up"]):
				c["up"] = true
				if is_instance_valid(_warn):
					_warn.queue_free()
				ChunkBurst.burst(get_parent() as Node3D, mi.global_position + Vector3.UP * 0.2, 3, HeroFx.stone(), 0.26, 3.0, 6.0, 0.5, 0.6)
			sc_y *= 1.0 + 0.16 * sin(clampf((_age - _warn_sec - dly) * 11.0, 0.0, PI)) # 冲过头再缩回来
			sc_y = maxf(0.02, sc_y * clampf((_warn_sec + _hold_sec - _age) / 0.25, 0.0, 1.0))
			mi.scale.y = sc_y
			mi.position.y = target_h * sc_y * 0.5
			if rise_t >= 0.75 and not bool(c["safe"]) and is_instance_valid(_player) and _hit_cd <= 0.0:
				var lp: Vector3 = to_local(_player.global_position)
				if absf(lp.x - float(c["x"])) <= float(c["w"]) * 0.55 and absf(lp.z) <= 0.85:
					_hit_cd = 0.70
					TextbookAttacks._hit_player(_player, Tuning.TEXTBOOK_RIEMANN_DAMAGE, mi.global_position, "textbook_riemann_sum")


## 10. 笛卡尔坐标系网格地面装饰（配合正弦弹幕）
class DescartesGridVisual extends Node3D:
	var _age: float = 0.0
	var _dur: float = 4.2

	func setup_grid(center_pos: Vector3, yaw: float) -> void:
		var gy: float = FX.sample_ground_y(center_pos, Tuning.BLOCK_ROAD_Y)
		global_position = Vector3(center_pos.x, gy + 0.04, center_pos.z)
		rotation.y = yaw
		var g: MeshInstance3D = SageFx.spell(self, 3, 11.0, CYAN, Color("#0e2a34"), 1)
		SageFx.run(g, "k", 0.0, 1.0, 0.45)
		SageFx.run(g, "fade", 1.0, 0.0, 0.5, false, _dur - 0.5)

	func _process(delta: float) -> void:
		_age += delta
		if _age >= _dur:
			queue_free()


## 11. 费马 · 页边太小写不下：玩家脚下米白页边空白区，圈内禁用武器
class FermatMarginZone extends Node3D:
	var _age: float = 0.0
	var _dur: float = 4.2
	var _radius: float = 3.2
	var _player: Node3D = null

	func setup_margin(center_pos: Vector3, player: Node3D) -> void:
		_player = player
		_dur = Tuning.TEXTBOOK_FERMAT_DURATION
		_radius = Tuning.TEXTBOOK_FERMAT_RADIUS
		var gy: float = FX.sample_ground_y(center_pos, Tuning.BLOCK_ROAD_Y)
		global_position = Vector3(center_pos.x, gy + 0.05, center_pos.z)

		var pad: MeshInstance3D = SageFx.spell(self, 6, _radius, SageFx.CREAM, Color.WHITE, 1)
		pad.scale = Vector3(0.2, 1, 0.2)
		pad.create_tween().tween_property(pad, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var ring: MeshInstance3D = SageFx.circle(self, "fermat", _radius * 1.12, _dur - 0.3, 0.5)
		SageFx.setp(ring, "body", 0.0)
		SageFx.setp(ring, "tint", Color("#5a2a8a"))
		SageFx.setp(ring, "ink", Color("#5a2a8a"))
		var lbl := Label3D.new() # 字写在纸上，不飘在头顶
		lbl.text = "这里太小\n写不下"
		lbl.font = P5Theme.serif_heavy_font()
		lbl.font_size = 96
		lbl.pixel_size = 0.0105
		lbl.outline_size = 14
		lbl.outline_modulate = SageFx.CREAM
		lbl.modulate = Color("#c61024")
		lbl.shaded = false
		lbl.render_priority = 3
		lbl.rotation.x = -PI * 0.5
		lbl.position.y = 0.04
		add_child(lbl)
		_pen = SageFx.quill(Color("#c78bff"))
		add_child(_pen)

	var _pen: Node3D = null

	func _process(delta: float) -> void:
		_age += delta
		if _age >= _dur:
			queue_free()
			return
		if _pen != null: # 羽毛笔沿着边一直写
			var a: float = _age * 2.6
			_pen.position = Vector3(cos(a) * _radius * 0.92, 0.1 + 0.12 * absf(sin(_age * 22.0)), sin(a) * _radius * 0.92)
			_pen.rotation = Vector3(-0.35, 0.0, -0.45 + 0.12 * sin(_age * 22.0))
		if is_instance_valid(_player):
			var d: float = Vector2(_player.global_position.x - global_position.x, _player.global_position.z - global_position.z).length()
			if d <= _radius and _player.has_method("apply_weapon_silence"):
				_player.call("apply_weapon_silence", 0.25)


## 12. 阿基米德 · 给我一个支点：地上杠杆，踩一头被撬飞到另一边
class ArchimedesLeverNode extends Node3D:
	var _age: float = 0.0
	var _dur: float = 6.5
	var _player: Node3D = null
	var _beam: MeshInstance3D = null
	var _launch_cd: float = 0.0
	var _tilt: float = 0.0

	func setup_lever(center_pos: Vector3, yaw: float, player: Node3D) -> void:
		_player = player
		var gy: float = FX.sample_ground_y(center_pos, Tuning.BLOCK_ROAD_Y)
		global_position = Vector3(center_pos.x, gy + 0.05, center_pos.z)
		rotation.y = yaw

		var prism := PrismMesh.new()
		prism.size = Vector3(1.5, 0.9, 1.5)
		var fulc: MeshInstance3D = SageFx.toon_mesh(prism, Color("#e0483a"), 3.0)
		fulc.position.y = 0.42
		add_child(fulc)
		_beam = SageFx.box(Vector3(8.2, 0.24, 1.3), Color("#e8c890"), 3.0)
		_beam.position.y = 0.95
		add_child(_beam)
		for s: float in [-1.0, 1.0]: # 两头各一块踏板，踩上去就飞
			var pad: MeshInstance3D = SageFx.box(Vector3(1.3, 0.16, 1.7), Color("#ff8a3a"), 2.6)
			pad.position = Vector3(s * 3.4, 0.18, 0)
			_beam.add_child(pad)
		var c: MeshInstance3D = SageFx.circle(self, "archimedes", 4.6, _dur - 0.4)
		c.position.y = 0.01

	func _process(delta: float) -> void:
		_age += delta
		if _age >= _dur:
			queue_free()
			return
		_launch_cd = maxf(0.0, _launch_cd - delta)
		_tilt = move_toward(_tilt, 0.0, delta * 2.5)
		if _beam != null:
			_beam.rotation.z = _tilt
		if _launch_cd <= 0.0 and is_instance_valid(_player):
			var lp: Vector3 = to_local(_player.global_position)
			if absf(lp.z) <= 1.1 and absf(lp.x) >= 1.1 and absf(lp.x) <= 4.1:
				_launch_cd = 1.4
				var side_sign: float = 1.0 if lp.x > 0.0 else -1.0
				_tilt = -side_sign * 0.42
				var launch_local := Vector3(-side_sign * Tuning.TEXTBOOK_ARCHIMEDES_LAUNCH_DIST, 0.0, 0.0)
				var launch_dir_world: Vector3 = (to_global(launch_local) - global_position).normalized()
				launch_dir_world.y = 0.0
				SFX.play("bomb_jump", 0.5)
				FX.spawn_popup(_player.global_position + Vector3(0.0, 2.2, 0.0), "杠杆撬飞!", true, GOLD)
				if _player.has_method("apply_external_knockback"):
					_player.call("apply_external_knockback", launch_dir_world, Tuning.TEXTBOOK_ARCHIMEDES_LAUNCH_DIST, 0.42)


## 13. 爱因斯坦 · E=mc² 粗激光束（缓慢转向追踪玩家）
class EinsteinLaserNode extends Node3D:
	var _age: float = 0.0
	var _warn_sec: float = 0.72
	var _beam_sec: float = 3.2
	var _len: float = 13.5
	var _owner_boss: Node3D = null
	var _player: Node3D = null
	var _yaw: float = 0.0
	var _beams: Array[MeshInstance3D] = []
	var _warn: DangerZone = null
	var _fl: HeroFx.Flames = null
	var _tick_cd: float = 0.0

	func setup_laser(boss: Node3D, player: Node3D, init_dir: Vector3) -> void:
		_owner_boss = boss
		_player = player
		_beam_sec = Tuning.TEXTBOOK_EINSTEIN_BEAM_SEC
		_len = Tuning.TEXTBOOK_EINSTEIN_BEAM_LEN
		_yaw = atan2(init_dir.x, init_dir.z)
		rotation.y = _yaw

		_warn = DangerZone.new()
		add_child(_warn)
		_warn.make(DangerZone.Shape.RECT, {"width": 1.7, "length": _len}, _warn_sec, P5_RED)
		var layer: Node3D = FX.get_vfx_layer()
		for i: int in range(2): # 光柱：外面一层撕开的火，里面一根白芯
			var b: MeshInstance3D = HeroFx.trail(layer, "gold", 6 + i)
			b.visible = false
			_beams.append(b)
		_fl = HeroFx.Flames.make(layer, 40, "gold", 7)
		_fl.hold = self
		for i: int in range(3): # E=mc² 顺着光柱一个个射出去
			var g: MeshInstance3D = SageFx.glyph("E=mc²", Color("#fff6d8"), 1.15, 0.25, 3.2)
			g.visible = false
			layer.add_child(g)
			_words.append(g)

	var _words: Array[MeshInstance3D] = []

	func _exit_tree() -> void:
		for g: MeshInstance3D in _words:
			if is_instance_valid(g):
				g.queue_free()
		for b: MeshInstance3D in _beams:
			if is_instance_valid(b):
				b.queue_free()

	func _process(delta: float) -> void:
		_age += delta
		if is_instance_valid(_owner_boss):
			global_position = _owner_boss.global_position
		if _age >= _warn_sec + _beam_sec:
			queue_free()
			return
		var firing: bool = _age >= _warn_sec
		if firing:
			if is_instance_valid(_warn):
				_warn.queue_free()
			var d: Vector3 = global_basis.z
			var out: float = clampf((_age - _warn_sec) / 0.12, 0.05, 1.0)
			for i: int in range(_beams.size()):
				if is_instance_valid(_beams[i]):
					_beams[i].visible = true
					# 一道头在远处（看得出打多远），一道头在 Boss 这边（根部粗），叠成一根光柱
					var far: bool = i == 0
					HeroFx.place_trail(_beams[i], global_position + Vector3.UP * 1.2 + (d * _len * out if far else d * 0.3), d if far else -d, _len * out, 2.4 * (1.0 + 0.08 * sin(_age * 40.0 + i)))
			for i: int in range(_words.size()):
				if is_instance_valid(_words[i]):
					var wk: float = fposmod(_age * 0.9 + i / 3.0, 1.0)
					_words[i].visible = out > 0.9
					_words[i].global_position = global_position + d * lerpf(1.5, _len, wk) + Vector3.UP * (2.2 + 0.4 * sin(wk * PI))
					_words[i].basis = SageFx.face_cam() * Basis.from_scale(Vector3.ONE * (0.45 + 0.8 * sin(wk * PI)))
			if is_instance_valid(_fl) and randf() < 0.7:
				_fl.add(global_position + d * _len * out * randf_range(0.75, 1.0) + Vector3(randf_range(-0.5, 0.5), 0.6, randf_range(-0.5, 0.5)), Vector3.UP * 1.6 + d * 2.0, randf_range(0.8, 1.5), 0.32)
		if firing and is_instance_valid(_player):
			var to_p := Vector3(_player.global_position.x - global_position.x, 0.0, _player.global_position.z - global_position.z)
			if to_p.length_squared() > 0.2:
				var dst: float = atan2(to_p.x, to_p.z)
				var diff: float = wrapf(dst - _yaw, -PI, PI)
				_yaw += clampf(diff, -0.78 * delta, 0.78 * delta)
				rotation.y = _yaw
			_tick_cd -= delta
			if _tick_cd <= 0.0:
				var lp: Vector3 = to_local(_player.global_position)
				if absf(lp.x) <= 0.85 and lp.z >= 0.4 and lp.z <= _len:
					_tick_cd = 0.45
					TextbookAttacks._hit_player(_player, maxi(1, int(roundf(float(Tuning.TEXTBOOK_EINSTEIN_BEAM_DPS) * 0.45))), global_position, "textbook_einstein_beam")


## 14. 爱因斯坦 · 相对论时间膨胀区（玩家变慢，敌人照常）
class RelativitySlowZone extends Node3D:
	var _age: float = 0.0
	var _dur: float = 4.5
	var _radius: float = 4.4
	var _player: Node3D = null

	func setup_zone(center_pos: Vector3, player: Node3D) -> void:
		_player = player
		_dur = Tuning.TEXTBOOK_EINSTEIN_SLOW_SEC
		_radius = Tuning.TEXTBOOK_EINSTEIN_SLOW_RADIUS
		var gy: float = FX.sample_ground_y(center_pos, Tuning.BLOCK_ROAD_Y)
		global_position = Vector3(center_pos.x, gy + 0.05, center_pos.z)

		var clock: MeshInstance3D = SageFx.spell(self, 2, _radius, Color("#c9b2ff"), Color("#33215e"), 1)
		SageFx.run(clock, "k", 0.0, _dur, _dur)
		clock.scale = Vector3(0.1, 1, 0.1)
		clock.create_tween().tween_property(clock, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		SageFx.run(clock, "fade", 1.0, 0.0, 0.4, false, _dur - 0.4)

	func _process(delta: float) -> void:
		_age += delta
		if _age >= _dur:
			queue_free()
			return
		if is_instance_valid(_player):
			var d: float = Vector2(_player.global_position.x - global_position.x, _player.global_position.z - global_position.z).length()
			if d <= _radius and _player.has_method("apply_textbook_slow"):
				_player.call("apply_textbook_slow", 0.25, Tuning.TEXTBOOK_EINSTEIN_SLOW_MULT)


## 15. 麦克斯韦 · 方程组：四道闪电依次劈下
class MaxwellLightningBolt extends Node3D:
	var _age: float = 0.0
	var _warn_sec: float = 0.65
	var _len: float = 14.0
	var _player: Node3D = null
	var _struck: bool = false
	var _bolt_mesh: MeshInstance3D = null
	var _warn: DangerZone = null

	func setup_bolt(center_pos: Vector3, yaw: float, delay: float, player: Node3D) -> void:
		_player = player
		_warn_sec = 0.65 + delay
		var gy: float = FX.sample_ground_y(center_pos, Tuning.BLOCK_ROAD_Y)
		global_position = Vector3(center_pos.x, gy + 0.06, center_pos.z)
		rotation.y = yaw

		_warn = DangerZone.new()
		add_child(_warn)
		_warn.make(DangerZone.Shape.RECT, {"width": 1.9, "length": _len}, _warn_sec, CYAN)
		_warn.position.z = -_len * 0.5

		_bolt_mesh = MeshInstance3D.new()
		_bolt_mesh.mesh = TextbookAttacks.zigzag(_len, 1.9, 9)
		_bolt_mesh.position.y = 0.7
		var bmat := StandardMaterial3D.new()
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bmat.vertex_color_use_as_albedo = true
		bmat.vertex_color_is_srgb = true
		bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA # 画在画风滤镜上面，颜色不被染掉
		_bolt_mesh.material_override = bmat
		_bolt_mesh.visible = false
		add_child(_bolt_mesh)

	func _process(delta: float) -> void:
		_age += delta
		if not _struck and _age >= _warn_sec:
			_struck = true
			_warn.queue_free()
			_bolt_mesh.visible = true
			SFX.play("electric_break", 1.5)
			FX.add_trauma(0.32)
			for s: float in [-0.42, 0.0, 0.42]: # 天上同时劈下来三根
				SageFx.bolt(to_global(Vector3(0, 0, s * _len)), Color("#46b4ff"), 8.0)
			if is_instance_valid(_player):
				var lp: Vector3 = to_local(_player.global_position)
				if absf(lp.x) <= 0.95 and absf(lp.z) <= _len * 0.5 + 0.3:
					TextbookAttacks._hit_player(_player, Tuning.TEXTBOOK_MAXWELL_LIGHTNING_DMG, global_position, "textbook_maxwell_lightning")
		elif _struck:
			_bolt_mesh.visible = int((_age - _warn_sec) * 24.0) % 3 != 1 # 闪两下
			if _age >= _warn_sec + 0.35:
				queue_free()


## 16. 薛定谔的猫：地上神秘箱子（回血 / 炸弹 / 偶尔开出耄耋哈气）
class SchrodingerBoxNode extends Node3D:
	var _age: float = 0.0
	var _dur: float = 8.0
	var _player: Node3D = null
	var _opened: bool = false
	var _outcome: String = "heal" # "heal" | "bomb" | "maodie"

	func setup_box(pos: Vector3, outcome: String, player: Node3D) -> void:
		_player = player
		_outcome = outcome
		var gy: float = FX.sample_ground_y(pos, Tuning.BLOCK_ROAD_Y)
		global_position = Vector3(pos.x, gy + 0.55, pos.z)

		add_child(SageFx.crate())
		var q: MeshInstance3D = SageFx.glyph("?", Color("#d9a0ff"), 1.3, 0.25, 3.2)
		q.position = Vector3(0, 1.65, 0)
		q.basis = Basis(Vector3.RIGHT, -0.7) * Basis.from_scale(Vector3.ONE * 1.3)
		add_child(q)
		var c: MeshInstance3D = SageFx.circle(self, "schrodinger", 1.7, _dur)
		c.position.y = -0.50

	func _process(delta: float) -> void:
		_age += delta
		rotation.y = 0.35 * sin(_age * 1.6)
		rotation.z = 0.10 * sin(_age * 21.0) * maxf(0.0, sin(_age * 2.4)) # 里面有东西在动
		if _opened or _age >= _dur:
			queue_free()
			return
		if is_instance_valid(_player):
			var d: float = Vector2(_player.global_position.x - global_position.x, _player.global_position.z - global_position.z).length()
			if d <= 1.35:
				_open_box()

	func _open_box() -> void:
		_opened = true
		ChunkBurst.burst(get_parent() as Node3D, global_position + Vector3.UP * 0.3, 10, [Color("#b07a44"), Color("#d9a868"), Color("#d9a0ff")], 0.30, 5.0, 6.0, 0.4, 0.7)
		SageFx.shock(global_position, 3.0, Color("#b86bff"), 0.35)
		if _outcome == "heal":
			SFX.play("pickup_coin", 1.0)
			if _player.has_method("heal"):
				_player.call("heal", Tuning.TEXTBOOK_SCHRODINGER_HEAL)
			FX.spawn_popup(global_position + Vector3(0.0, 1.4, 0.0), "薛定谔之箱: 活猫回血 +%d!" % Tuning.TEXTBOOK_SCHRODINGER_HEAL, true, Palette.MEDKIT_CROSS)
		elif _outcome == "maodie":
			SFX.play("cat_hiss", 2.0)
			FX.spawn_popup(global_position + Vector3(0.0, 1.5, 0.0), "开出耄耋 😼 哈你一口!!", true, P5_RED)
			TextbookAttacks._hit_player(_player, Tuning.TEXTBOOK_SCHRODINGER_CAT_DMG, global_position, "textbook_schrodinger_cat")
			if _player.has_method("apply_external_knockback"):
				var away := Vector3(_player.global_position.x - global_position.x, 0.0, _player.global_position.z - global_position.z)
				_player.call("apply_external_knockback", away.normalized() if away.length_squared() > 0.01 else Vector3.BACK, 4.2, 0.25)
		else:
			SFX.play("explosion_bomb", 0.0)
			FX.spawn_landing_ring(global_position, 2.8)
			FX.spawn_sparks(global_position, Vector3.UP, 20, Palette.EXPLOSION_FIRE)
			FX.spawn_popup(global_position + Vector3(0.0, 1.4, 0.0), "薛定谔之箱: 毒气炸弹!", true, P5_RED)
			TextbookAttacks._hit_player(_player, Tuning.TEXTBOOK_SCHRODINGER_BOMB_DMG, global_position, "textbook_schrodinger_bomb")
		queue_free()


## 17. 终末技超大范围圈（核爆红圈 / 归零蓝白“0”形网格圈 + 布劳威尔不动点）
class UltimateZoneNode extends Node3D:
	var _is_zero: bool = false
	var _radius: float = 18.0
	var _age: float = 0.0
	var _ring_mat: StandardMaterial3D = null
	var _fixed_pt_node: Node3D = null
	var fixed_point_world: Vector3 = Vector3.ZERO

	func setup_ultimate_zone(center_pos: Vector3, radius: float, is_zero: bool, fixed_pt_offset: Vector3 = Vector3.ZERO) -> void:
		_is_zero = is_zero
		_radius = radius
		var gy: float = FX.sample_ground_y(center_pos, Tuning.BLOCK_ROAD_Y)
		global_position = Vector3(center_pos.x, gy + 0.07, center_pos.z)

		var col: Color = CYAN if is_zero else P5_RED
		var ring := MeshInstance3D.new()
		var rp := PlaneMesh.new()
		rp.size = Vector2(radius * 2.08, radius * 2.08)
		ring.mesh = rp
		_ring_mat = TextbookAttacks._make_unshaded_mat(col, 0.96, 3.6)
		_ring_mat.albedo_texture = TextbookAttacks.thin_ring()
		ring.material_override = _ring_mat
		add_child(ring)

		var disc := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = radius
		cyl.bottom_radius = radius
		cyl.height = 0.03
		disc.mesh = cyl
		disc.material_override = TextbookAttacks._make_unshaded_mat(col, 0.16, 1.4)
		add_child(disc)

		if is_zero:
			# 蓝白线框坐标网格 + 巨大“0”字样
			var grid_mat := TextbookAttacks._make_unshaded_mat(Color(0.75, 0.96, 1.0), 0.36, 1.8)
			for i: int in range(-4, 5):
				var off: float = float(i) * (radius * 0.22)
				var span: float = sqrt(maxf(1.0, radius * radius - off * off)) * 1.92
				var ln_x := MeshInstance3D.new()
				var px := PlaneMesh.new()
				px.size = Vector2(span, 0.12)
				ln_x.mesh = px
				ln_x.position = Vector3(0.0, 0.02, off)
				ln_x.material_override = grid_mat
				add_child(ln_x)
				var ln_z := MeshInstance3D.new()
				var pz := PlaneMesh.new()
				pz.size = Vector2(0.12, span)
				ln_z.mesh = pz
				ln_z.position = Vector3(off, 0.02, 0.0)
				ln_z.material_override = grid_mat
				add_child(ln_z)

			# 布劳威尔不动点发光安全点
			_fixed_pt_node = Node3D.new()
			_fixed_pt_node.position = Vector3(fixed_pt_offset.x, 0.03, fixed_pt_offset.z)
			add_child(_fixed_pt_node)
			fixed_point_world = global_position + Vector3(fixed_pt_offset.x, 0.0, fixed_pt_offset.z)

			var fp_r: float = Tuning.TEXTBOOK_ZERO_FIXED_POINT_RADIUS
			var fp_disc := MeshInstance3D.new()
			var fpc := CylinderMesh.new()
			fpc.top_radius = fp_r
			fpc.bottom_radius = fp_r
			fpc.height = 0.06
			fp_disc.mesh = fpc
			fp_disc.material_override = TextbookAttacks._make_unshaded_mat(GOLD, 0.72, 3.6)
			_fixed_pt_node.add_child(fp_disc)

			var beam := MeshInstance3D.new()
			var bcy := CylinderMesh.new()
			bcy.top_radius = 0.22
			bcy.bottom_radius = 0.45
			bcy.height = 6.5
			beam.mesh = bcy
			beam.position = Vector3(0.0, 3.25, 0.0)
			beam.material_override = TextbookAttacks._make_unshaded_mat(Color(1.0, 0.96, 0.72), 0.55, 3.8)
			_fixed_pt_node.add_child(beam)

			var fp_lbl := TextbookAttacks._make_label3d("★ 站这里", GOLD, P5_BLACK, 54, 0.014)
			fp_lbl.position = Vector3(0.0, 2.2, 0.0)
			_fixed_pt_node.add_child(fp_lbl)

	func _process(delta: float) -> void:
		_age += delta
		var pulse: float = 0.5 + 0.5 * sin(_age * 10.0)
		if _ring_mat != null:
			_ring_mat.emission_energy_multiplier = 2.8 + pulse * 2.2
		if _fixed_pt_node != null:
			_fixed_pt_node.rotation.y += delta * 1.8


## 18. 核爆 3D 冲天蘑菇云特效
class MushroomCloudFx extends Node3D:
	# 一圈圈的球并成一个网格：外沿亮黄，往里橙红，底下带烟灰
	func _puffs(rows: Array, size: float) -> MeshInstance3D:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var ball := SphereMesh.new()
		ball.radius = 1.0
		ball.height = 2.0
		ball.radial_segments = 12
		ball.rings = 7
		var cols: Array[Color] = [Color("#ffd23c"), Color("#ff8a2a"), Color("#e0402a"), Color("#fff0b8")]
		for r: Array in rows:
			for i: int in range(int(r[2])):
				var a: float = TAU * i / float(r[2]) + randf() * 0.3
				OldMoves._part(st, ball, Transform3D(Basis.from_scale(Vector3.ONE * size * randf_range(0.75, 1.15)), (r[0] as Vector3) + Vector3(cos(a), randf_range(-0.12, 0.12), sin(a)) * float(r[1])), cols[i % 4])
		var mi: MeshInstance3D = OldMoves._solid(st, 3.4)
		return mi

	var _age: float = 0.0
	var _dur: float = 4.2
	var _stem: MeshInstance3D = null
	var _cap: MeshInstance3D = null
	var _ring: MeshInstance3D = null

	func setup_cloud(center_pos: Vector3) -> void:
		var gy: float = FX.sample_ground_y(center_pos, Tuning.BLOCK_ROAD_Y)
		global_position = Vector3(center_pos.x, gy, center_pos.z)

		_stem = _puffs([[Vector3(0, 0.6, 0), 3.4, 9], [Vector3(0, 3.5, 0), 1.9, 7], [Vector3(0, 6.5, 0), 1.7, 7], [Vector3(0, 9.5, 0), 2.0, 7], [Vector3(0, 12.0, 0), 2.6, 7]], 2.0)
		add_child(_stem)
		_cap = _puffs([[Vector3(0, -1.2, 0), 5.6, 14], [Vector3(0, 0.9, 0), 6.4, 16], [Vector3(0, 3.0, 0), 4.2, 11], [Vector3(0, 4.4, 0), 1.6, 5]], 2.9)
		_cap.position = Vector3(0.0, 14.2, 0.0)
		add_child(_cap)
		SageFx.shock(center_pos, 24.0, Color("#ff8a2a"), 0.9)

		_ring = MeshInstance3D.new()
		var rp := PlaneMesh.new()
		rp.size = Vector2(36.0, 36.0)
		_ring.mesh = rp
		_ring.position = Vector3(0.0, 0.25, 0.0)
		var rmat := TextbookAttacks._make_unshaded_mat(Color(1.0, 0.72, 0.30), 0.90, 3.5)
		rmat.albedo_texture = ProcTextures.get_ring_texture()
		_ring.material_override = rmat
		add_child(_ring)

	func _process(delta: float) -> void:
		_age += delta
		var p: float = clampf(_age / _dur, 0.0, 1.0)
		var grow: float = clampf(_age / 0.65, 0.15, 1.0)
		var fade: float = clampf((_dur - _age) / 1.4, 0.0, 1.0)
		if _stem != null:
			_stem.scale = Vector3(grow, grow, grow)
			_stem.scale *= maxf(fade, 0.01)
		if _cap != null:
			_cap.position.y = lerpf(4.0, 16.5, grow)
			_cap.scale = Vector3(grow * 1.15, grow, grow * 1.15)
			_cap.scale *= maxf(fade, 0.01)
			_cap.rotation.y += delta * 0.5
		if _ring != null:
			var rsc: float = lerpf(0.2, 1.35, p)
			_ring.scale = Vector3(rsc, 1.0, rsc)
			(_ring.material_override as StandardMaterial3D).albedo_color.a = 0.85 * fade
		if _age >= _dur:
			queue_free()


# 智者馈赠的局部时间场：敌人计时、移动及敌方弹幕均减速，玩家照常。
class SageTimeField extends Node3D:
	var remaining: float = 0.0
	func setup_field(pos: Vector3) -> void:
		global_position = pos
		remaining = Tuning.TEXTBOOK_GIFT_SLOW_SEC
	func _physics_process(delta: float) -> void:
		remaining -= delta
		if remaining <= 0.0:
			queue_free()
			return
		for group: StringName in [&"police", &"maodie_boss", &"projectiles"]:
			for node: Node in get_tree().get_nodes_in_group(group):
				if node is Node3D and (node as Node3D).global_position.distance_to(global_position) <= Tuning.TEXTBOOK_GIFT_SLOW_RADIUS:
					node.set_meta("sage_slow_until", Time.get_ticks_msec() + 80)


class ZeroEraseFx extends Node3D:
	var age: float = 0.0
	var tiles: Array[MeshInstance3D] = []
	func setup_erase(center: Vector3, radius: float) -> void:
		global_position = center + Vector3.UP * 0.15
		for x: int in range(-6, 7):
			for z: int in range(-6, 7):
				var offset := Vector3(x * 3.0, 0.0, z * 3.0)
				if Vector2(offset.x, offset.z).length() > radius:
					continue
				var tile := MeshInstance3D.new()
				var plane := PlaneMesh.new()
				plane.size = Vector2(2.85, 2.85)
				tile.mesh = plane
				tile.position = offset
				tile.material_override = TextbookAttacks._make_unshaded_mat(CYAN, 0.65, 1.8)
				add_child(tile)
				tiles.append(tile)
	func _process(delta: float) -> void:
		age += delta
		for tile: MeshInstance3D in tiles:
			var progress: float = clampf((age - (tile.position.x + 18.0) * 0.02) / 0.45, 0.0, 1.0)
			tile.scale = Vector3(1.0 - progress, 1.0, 1.0 - progress)
		if age > 1.4:
			queue_free()


class SageGiftOrb extends Node3D:
	var target: Vector3
	var player: Node3D
	func setup_orb(origin: Vector3, hit_pos: Vector3, owner_player: Node3D) -> void:
		global_position = origin
		target = hit_pos + Vector3.UP
		player = owner_player
		var mesh := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.85
		ball.height = 1.7
		mesh.mesh = ball
		mesh.material_override = TextbookAttacks._make_unshaded_mat(GOLD, 0.95, 3.0)
		add_child(mesh)
		var label := TextbookAttacks._make_label3d("5050", GOLD, P5_BLACK, 58, 0.009)
		label.position.y = 1.1
		add_child(label)
	func _physics_process(delta: float) -> void:
		global_position = global_position.move_toward(target, delta * Tuning.TEXTBOOK_GIFT_ORB_SPEED)
		if global_position.distance_to(target) < 0.3:
			if is_instance_valid(player):
				player.call("detonate_sage_gauss", target)
			queue_free()


class SageHealingApple extends Node3D:
	var player: Node3D
	var age: float = 0.0
	func setup_apple(pos: Vector3, owner_player: Node3D) -> void:
		player = owner_player
		add_to_group(&"pickups")
		global_position = Vector3(pos.x, FX.sample_ground_y(pos, Tuning.BLOCK_ROAD_Y) + 0.5, pos.z)
		var mesh := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.35
		ball.height = 0.65
		mesh.mesh = ball
		mesh.material_override = TextbookAttacks._make_unshaded_mat(P5_RED, 1, 0.6)
		add_child(mesh)
		var label := TextbookAttacks._make_label3d("苹果 +%dHP" % Tuning.TEXTBOOK_GIFT_APPLE_HEAL, GOLD, P5_BLACK, 28, 0.008)
		label.position.y = 0.7
		add_child(label)
	func _process(delta: float) -> void:
		age += delta
		if age > 12:
			queue_free()
		elif is_instance_valid(player) and player.global_position.distance_to(global_position) < 1.8:
			player.call("heal", Tuning.TEXTBOOK_GIFT_APPLE_HEAL)
			queue_free()
