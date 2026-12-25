class_name ClientBoss
extends GrandBoss
## 甲方：一只伸进沙盘改方案的大手，用两根手指走路。
## 招式：挪一点（整排楼推过来，从缺口钻）/ 加一栋 / 红笔圈改 / 拍桌子 / 退稿；二阶段把领导的手也叫来，多一招鼓掌通过。
## 大招：一版一版换方案，最后「还是用第一版吧」；把桌上的「定稿」章打三下，当场定稿，他愣住。

const RED_PEN := Color("#d1361f")
const BLUE := Color("#3f78b8")

var hand: ClientHand
var mate: ClientHand # 领导的手，二阶段才来
var _mate_at: Vector3 = Vector3.ZERO
var _mate_y: float = 0.0
var _mate_to: Vector3 = Vector3.ZERO
var _mate_up: float = 0.0
var _mate_busy: bool = false
var _row: Dictionary = {}
var _cuts: Array[Dictionary] = []
var _follow: Dictionary = {} # 拍桌子前跟着人
var _hold: Node3D # 手里捏着的楼
var _stamp: ClientStamp
var _ult_on: bool = false
var _prev: Vector3 = Vector3.ZERO
var _hurt_frame: int = -1
var _mate_shade: MeshInstance3D
var _mate_hit: BigTarget


func take_damage(amount: int, hit_dir: Vector3, hit_pos: Vector3, source_label: String = "", is_heavy: bool = false) -> bool:
	if _hurt_frame == Engine.get_physics_frames() and _hurt_at == null and is_instance_valid(mate) and _dist(_mate_at) < 4.0:
		return false
	_hurt_frame = Engine.get_physics_frames()
	return super.take_damage(amount, hit_dir, hit_pos, source_label, is_heavy)


func _init() -> void:
	kind = "甲方"
	src_prefix = "client"
	art_dir = "res://boss/art_boss/client"
	sprite_height = 4.8
	hit_radius = 1.6
	move_speed = 3.4
	keep_dist = 5.0
	zone_tint = Color("#e0522f")
	ult_name = "方案评审会"
	ult_sub = "第几版了都"


func _ready() -> void:
	super._ready()
	_sprite.visible = false
	hand = ClientHand.new()
	_pivot.add_child(hand)
	(_shadow.material_override as StandardMaterial3D).albedo_color = Color(0.20, 0.17, 0.14, 0.34)


## 出场：手从天上伸下来，食指先点一下桌面
func _enter_scene() -> void:
	global_position = _ground(Vector3(0, 0, -4.6))
	_prev = global_position
	_air = 11.0
	hand.snap("claw")
	var tw: Tween = create_tween()
	tw.tween_property(self, "_air", 0.0, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		_impact(global_position, 3.4, 0.5)
		SFX.play("stamp_big", 1.0))
	tw.tween_interval(0.25)
	tw.tween_callback(func() -> void:
		hand.pose("wag")
		hand.sway = 1.0)
	tw.tween_interval(1.0)
	tw.tween_callback(func() -> void:
		hand.sway = 0.0
		hand.pose("stand"))


func _on_intro() -> void:
	_timer = 2.4
	_after(1.0, func() -> void: _tell("整体不错，有几个小意见。", 2.0))


func _on_phase2() -> void:
	_tell("我把领导也叫来看看。", 2.2)
	hand.pose("wag")
	hand.sway = 1.0
	_after(1.2, func() -> void:
		hand.sway = 0.0
		hand.pose("stand"))
	mate = ClientHand.new()
	mate.side = -1.0
	mate.badge = "领导"
	get_parent().add_child(mate)
	_mate_at = _inside(global_position + Vector3(4.5, 0, 0.5), 1.5)
	_mate_to = _mate_at
	_mate_y = 12.0
	_mate_up = 0.0
	mate.snap("claw")
	_mate_shade = MeshInstance3D.new()
	_mate_shade.mesh = _shadow.mesh
	_mate_shade.material_override = _shadow.material_override
	_mate_shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mate.add_child(_mate_shade)
	_mate_hit = BigTarget.new() # 打领导的手也算数
	mate.add_child(_mate_hit)
	_mate_hit.setup(1.4, 3.0, func(amount: int, dir: Vector3) -> void:
		if _hurt_frame == Engine.get_physics_frames():
			return # 一下扫到两只手只算一次
		_hurt_at = mate
		take_damage(amount, dir, mate.global_position)
		_hurt_at = null)
	_after(0.7, func() -> void:
		_impact(_mate_at, 3.2, 0.6)
		SFX.play("stamp_big", 2.0)
		if is_instance_valid(mate):
			mate.pose("stand"))


func _tell(text: String, sec: float) -> void:
	var flow: Variant = _world.get("_stage_flow") if is_instance_valid(_world) else null
	if flow is StageFlow and is_instance_valid(flow):
		(flow as StageFlow).get_ui().caption(text, sec)
	else:
		_say(text, sec)


func _impact_sound(_radius: float) -> void:
	SFX.play("stamp_big", 0.0, 1.0 + randf() * 0.12)


# === 出招 ===
func _choose(dist: float) -> String:
	var w: Dictionary = {"shift": 1.2, "add": 1.0, "cut": 1.0, "slap": 1.1, "flick": 0.8}
	if dist < 4.0:
		w = {"shift": 0.8, "add": 0.7, "cut": 1.1, "slap": 1.6, "flick": 0.4}
	if phase == 2:
		w["clap"] = 1.2
	return _pick(w)


func _attack(id: String) -> void:
	match id:
		"shift":
			_shift()
		"add":
			_add(8 if phase == 2 else 6)
		"cut":
			_cut(4 if phase == 2 else 3)
		"slap":
			_slap(4 if phase == 2 else 2)
		"flick":
			_flick(4 if phase == 2 else 3)
		"clap":
			_clap(2)
		_:
			_finish(0.5)


# --- 挪一点：桌边立起一整排楼，朝他说的方向推过来；唯一的缺口后面就是他的手 ---
func _shift() -> void:
	var pick: int = [0, 0, 1, 1, 2, 3].pick_random()
	# 从离人远的那边推过来
	if pick < 2:
		pick = 0 if _pp().x < 0.0 else 1
	else:
		pick = 2 if _pp().z < 0.0 else 3
	var dir: Vector3 = [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK][pick]
	var word: String = ["左", "右", "上", "下"][pick]
	_tell("这一排，往%s挪一点。" % word, 1.8)
	var cross: Vector3 = Vector3.BACK if pick < 2 else Vector3.RIGHT
	var half: float = HD if pick < 2 else HW
	var reach: float = HW if pick < 2 else HD
	var gw: float = 4.4 if phase == 1 else 4.0
	var pc: float = _pp().dot(cross)
	var g: float = pc + [-1.0, 1.0].pick_random() * randf_range(3.0, 5.5)
	if absf(g) > half - gw * 0.5 - 0.8:
		g = pc - signf(g) * randf_range(3.0, 5.0)
	g = clampf(g, -half + gw * 0.5 + 0.8, half - gw * 0.5 - 0.8)
	var root := Node3D.new()
	get_parent().add_child(root)
	_extras.append(root)
	var start: float = -(reach - 1.6)
	root.global_position = _ground(dir * start)
	var spans: Array[Vector2] = [Vector2(-half + 0.1, g - gw * 0.5), Vector2(g + gw * 0.5, half - 0.1)]
	for s: Vector2 in spans:
		var long: float = s.y - s.x
		if long < 0.9:
			continue
		var n: int = maxi(1, roundi(long / 3.1))
		for i: int in range(n):
			var w: float = long / n
			var b: Node3D = ModelKit.house(w - 0.2 if pick >= 2 else 2.3, 2.3 if pick >= 2 else w - 0.2, randf_range(1.3, 2.3), randi_range(0, 3), randf() < 0.16)
			root.add_child(b)
			b.position = cross * (s.x + (i + 0.5) * w)
			b.scale.y = 0.02
			b.create_tween().tween_property(b, "scale:y", 1.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.45 + 0.03 * i)
		_zone(Shape.RECT, dir * start + cross * s.x, cross, {"width": 2.8, "length": long}, 0.75, 12, "shift")
	_row = {"n": root, "dir": dir, "cross": cross, "g": g, "gw": gw, "s": start, "end": reach - 1.4, "v": 0.0, "hit": false, "back": phase == 2, "half": half, "go": false}
	SFX.play("card_slide", 0.0, 0.8)
	hand.pose("push")
	hand.look = dir
	_travel_flat(_row_seat(), 0.5)
	_after(1.05, func() -> void:
		if _row.is_empty():
			return
		_row["go"] = true
		SFX.play("card_slide", 4.0, 0.75))


func _row_seat() -> Vector3:
	var d: Vector3 = _row["dir"]
	return _ground(d * (float(_row["s"]) - 2.5) + (_row["cross"] as Vector3) * float(_row["g"]))


func _tick_row(delta: float) -> void:
	if _row.is_empty() or not bool(_row["go"]):
		return
	var n: Node3D = _row["n"]
	if not is_instance_valid(n):
		_row = {}
		return
	var dir: Vector3 = _row["dir"]
	var way: float = 1.0 if float(_row["end"]) > 0.0 else -1.0
	var top: float = (10.0 if phase == 1 else 11.0)
	_row["v"] = move_toward(float(_row["v"]), top * way, delta * 26.0)
	var was: float = _row["s"]
	_row["s"] = was + float(_row["v"]) * delta
	n.global_position = _ground(dir * float(_row["s"]))
	n.rotation = Vector3(dir.z, 0, -dir.x) * (0.045 * sin(float(_row["s"]) * 2.2))
	var p: Vector3 = _pp()
	var along: float = p.dot(dir) - float(_row["s"])
	var side: float = absf(p.dot(_row["cross"]) - float(_row["g"]))
	if not bool(_row["hit"]) and absf(along) < 1.35 and side > float(_row["gw"]) * 0.5 + 0.05:
		if _hit(17, n.global_position, "shift"):
			_row["hit"] = true
	global_position = _inside(_row_seat(), 0.8)
	if randf() < delta * 26.0:
		FX.spawn_dust(n.global_position + (_row["cross"] as Vector3) * randf_range(-10.0, 10.0) + Vector3.UP * 0.2, -dir, 2, Color("#d8d2c4"), Vector3(0.6, 0.1, 0.6))
	var done: bool = (float(_row["s"]) - float(_row["end"])) * way >= 0.0
	if not done:
		return
	FX.add_trauma(0.4)
	SFX.play("block_drop", 2.0, 0.8)
	if bool(_row["back"]): # 不对，再挪回来
		_row["back"] = false
		_row["go"] = false
		_row["v"] = 0.0
		_row["hit"] = false
		_row["end"] = -float(_row["end"])
		_tell("不对，还是挪回来。", 1.5)
		hand.pose("wag")
		hand.sway = 1.0
		_after(0.75, func() -> void:
			hand.sway = 0.0
			hand.pose("claw")
			if not _row.is_empty():
				_row["go"] = true
				SFX.play("card_slide", 4.0, 0.7))
		return
	var root: Node3D = n
	_row = {}
	_fold_all(root)
	hand.pose("stand")
	_finish(1.3)


## 楼一栋栋折平，收走
func _fold_all(root: Node3D) -> void:
	var tw: Tween = root.create_tween()
	tw.tween_property(root, "scale:y", 0.02, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(root.queue_free)


func _travel_flat(to: Vector3, sec: float) -> void:
	_move_to(_inside(to, 0.8), sec, 2.4, Callable())


# --- 加一栋：手捏着楼，一栋一栋往你脚下摆 ---
func _add(n: int) -> void:
	_tell(["这里，加一栋。", "这边空着难看，加一栋。"].pick_random(), 1.8)
	hand.pose("claw")
	hand.look = Vector3.BACK
	var step: float = 0.66 if phase == 1 else 0.56
	for i: int in range(n):
		_after(0.15 + step * i, func() -> void:
			var at: Vector3 = _inside(_aim(i), 2.2)
			var w: float = randf_range(3.2, 4.2)
			var d: float = randf_range(3.0, 3.8)
			var b: Node3D = ModelKit.house(w - 0.3, d - 0.3, randf_range(0.9, 1.4), randi_range(0, 2), i % 4 == 1)
			var by_mate: bool = phase == 2 and i % 2 == 1 and is_instance_valid(mate)
			get_parent().add_child(b)
			_extras.append(b)
			b.global_position = _ground(at) + Vector3.UP * 13.0
			_zone(Shape.RECT, at - Vector3(0, 0, d * 0.5), Vector3.BACK, {"width": w, "length": d}, 0.92, 15, "add", func(_l: bool) -> void:
				FX.add_trauma(0.22)
				FX.spawn_dust(at + Vector3.UP * 0.2, Vector3.UP, 10, Color("#dcd6c8"), Vector3(w * 0.4, 0.1, d * 0.4)))
			var seat: Vector3 = at + Vector3(0, 0, -0.4)
			_after(0.30, func() -> void:
				if by_mate:
					_mate_go(seat, 3.6, "claw")
				else:
					_glide(seat, 0.36))
			var g: Vector3 = _ground(at)
			var tw: Tween = b.create_tween()
			tw.tween_property(b, "global_position:y", g.y + 2.6, 0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(b, "global_position:y", g.y, 0.17).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_callback(func() -> void: SFX.play("block_drop", 0.0, 0.9 + randf() * 0.25))
			tw.tween_interval(0.42)
			tw.tween_property(b, "scale:y", 0.02, 0.2).set_ease(Tween.EASE_IN)
			tw.tween_callback(b.queue_free))
	_after(0.15 + step * n + 0.95, func() -> void:
		_drop_air(0.25)
		_mate_free()
		hand.pose("stand")
		_tell("嗯……有点挤了。", 1.4)
		_finish(1.4))


## 悬着手滑过去
func _glide(to: Vector3, sec: float) -> void:
	_motion = {}
	var tw: Tween = create_tween()
	tw.tween_property(self, "global_position", _inside(to, 0.8), sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(self, "_air", 2.2, sec * 0.6)
	_tweens.append(tw)


var _tweens: Array[Tween] = []


func _drop_air(sec: float) -> void:
	var tw: Tween = create_tween()
	tw.tween_property(self, "_air", 0.0, sec).set_ease(Tween.EASE_IN)
	_tweens.append(tw)


# --- 红笔圈改：绕着你画圈，圈里的地「不要了」 ---
func _cut(n: int) -> void:
	hand.pose("pen")
	var step: float = 1.18 if phase == 1 else 1.0
	for i: int in range(n):
		_after(0.35 + step * i, func() -> void:
			_tell(["这里，不要。", "这里也不要。", "还有这里。", "全都不要。"][mini(i, 3)], 1.0)
			_circle(_inside(_pp(), 1.0), 3.0 if i % 2 == 0 else 2.6, step * 0.86))
	_after(0.35 + step * n + 0.45, func() -> void:
		hand.pose("stand")
		_finish(1.5))


func _circle(at: Vector3, r: float, sec: float) -> void:
	var size: float = r * 2.0 + 1.6
	var pm := PlaneMesh.new()
	pm.size = Vector2(size, size)
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = preload("res://boss/grand/client/hole.gdshader")
	m.render_priority = 3
	m.set_shader_parameter("r", r)
	m.set_shader_parameter("size", size)
	var a0: float = atan2(global_position.z - at.z, global_position.x - at.x)
	m.set_shader_parameter("a0", a0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(mi)
	mi.global_position = _ground(at) + Vector3.UP * (0.085 + 0.004 * _cuts.size())
	_extras.append(mi)
	SFX.play("chalk_draw", -2.0, 1.35)
	_cuts.append({"at": at, "r": r, "a0": a0, "t": 0.0, "sec": sec * 0.72, "m": m, "from": global_position})
	_zone(Shape.CIRCLE, at, Vector3.FORWARD, {"radius": r - 0.05}, sec, 17, "cut", func(_l: bool) -> void:
		# 抠掉的那块纸往下掉
		m.set_shader_parameter("cut", 1.0)
		var disc := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = r - 0.12
		c.bottom_radius = r - 0.12
		c.height = 0.06
		disc.mesh = c
		var dm := StandardMaterial3D.new()
		dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		dm.albedo_color = Color("#f4f1ea")
		dm.render_priority = 4
		disc.material_override = dm
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.add_child(disc)
		disc.position.y = 0.03
		var tw: Tween = disc.create_tween().set_parallel(true)
		tw.tween_property(disc, "scale", Vector3(0.62, 1, 0.62), 0.4).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(disc, "position", Vector3(0.1, 0.03, 0.35), 0.4)
		tw.tween_property(dm, "albedo_color", Color(0.35, 0.29, 0.24, 0.0), 0.4).set_ease(Tween.EASE_IN)
		FX.add_trauma(0.3)
		SFX.play("page_crumple", 2.0, 1.1)
		SFX.play("block_drop", -3.0, 0.7)
		var tw2: Tween = mi.create_tween()
		tw2.tween_interval(0.95)
		tw2.tween_method(func(v: float) -> void: m.set_shader_parameter("fade", v), 1.0, 0.0, 0.3)
		tw2.tween_callback(mi.queue_free))


func _tick_cuts(delta: float) -> void:
	for i: int in range(_cuts.size() - 1, -1, -1):
		var q: Dictionary = _cuts[i]
		q["t"] = float(q["t"]) + delta
		var k: float = clampf(float(q["t"]) / float(q["sec"]), 0.0, 1.0)
		var e: float = k * k * (3.0 - 2.0 * k)
		(q["m"] as ShaderMaterial).set_shader_parameter("k", e)
		if i == _cuts.size() - 1:
			var a: float = float(q["a0"]) + e * TAU
			var tip: Vector3 = (q["at"] as Vector3) + Vector3(cos(a), 0, sin(a)) * float(q["r"])
			var seat: Vector3 = _inside(tip + Vector3(0.3, 0, -1.3), 0.5) # 笔尖在圈上，手在笔后面
			global_position = global_position.lerp(seat, 1.0 - exp(-22.0 * delta))
			hand.look = Vector3(0.25 * cos(a), 0, 1.0)
		if k >= 1.0:
			_cuts.remove_at(i)


# --- 拍桌子：巴掌悬在头顶跟着你，停一下就拍 ---
func _slap(n: int) -> void:
	_tell(["我说了算！", "重点是什么？重点！"].pick_random(), 1.5)
	var step: float = 1.12 if phase == 1 else 0.92
	for i: int in range(n):
		_after(step * i, func() -> void:
			var by_mate: bool = phase == 2 and i % 2 == 1 and is_instance_valid(mate)
			var last: bool = i == n - 1
			var r: float = 2.9 if not last else 3.5
			if by_mate:
				mate.look = Vector3(-0.3, 0, 1)
				_mate_go(_pp(), 5.0, "raise")
			else:
				hand.pose("raise")
				hand.look = Vector3(0.3, 0, 1)
				_follow = {"up": 5.0}
			SFX.play("arm_sweep", -5.0, 0.8)
			_after(0.36, func() -> void:
				var at: Vector3 = _inside(_pp(), 1.4)
				var seat: Vector3 = _inside(at + Vector3(0, 0, -1.1), 0.5) # 掌心对着圈心
				if by_mate:
					_mate_to = seat
				else:
					_follow = {"up": 5.6, "at": seat}
				_zone(Shape.CIRCLE, at, Vector3.FORWARD, {"radius": r}, 0.66, 19, "slap", func(_l: bool) -> void:
					if by_mate:
						_mate_up = 0.0
						_mate_y = 0.0
						mate.snap("flat")
					else:
						_follow = {}
						_air = 0.0
						global_position = seat
						hand.snap("flat")
					_squash = 1.0
					_impact(at, r, 0.5 if not last else 0.8)
					SFX.play("shadow_slap", 3.0, 0.85)
					if last:
						for k: int in range(2):
							_after(0.02 + 0.16 * k, func() -> void: FX.spawn_landing_ring(at, r + 1.4 * k)))))
	_after(step * n + 0.55, func() -> void:
		_mate_free()
		_finish(1.8)) # 手拍麻了，趴在桌上：破绽


# --- 退稿：把方案揉成团弹回来 ---
func _flick(n: int) -> void:
	_tell(["重做。", "这版不行，拿回去。"].pick_random(), 1.4)
	var step: float = 0.62 if phase == 1 else 0.54
	for i: int in range(n):
		_after(step * i, func() -> void:
			hand.pose("flick0")
			hand.look = _dir_to(_pp()))
		_after(step * i + 0.36, func() -> void:
			hand.snap("flick1")
			var d: Vector3 = _dir_to(_pp())
			var m: int = 3 if i % 2 == 0 else 4
			SFX.play("page_crumple", -1.0, 1.3)
			SFX.play("arm_sweep", -6.0, 1.7)
			for j: int in range(m):
				var v: Vector3 = d.rotated(Vector3.UP, (j - (m - 1) * 0.5) * 0.27)
				_proj(ModelKit.paper_ball(0.46), _ground(global_position) + d * 2.4 + Vector3.UP * 1.0, {"vel": v * (13.0 if phase == 1 else 14.5), "radius": 0.45, "dmg": 12, "key": "flick", "life": 2.4, "spin": 14.0, "on_end": func(p: Vector3) -> void: FX.spawn_dust(p, Vector3.UP, 5, Color("#efeadd"), Vector3(0.2, 0.2, 0.2))}))
	_after(step * n + 0.45, func() -> void:
		hand.pose("stand")
		_finish(1.0))


# --- 鼓掌通过：两只手从两头合过来 ---
func _clap(n: int) -> void:
	if not is_instance_valid(mate):
		_finish(0.3)
		return
	_tell("大家鼓掌，通过！", 1.8)
	for i: int in range(n):
		_after(1.5 * i, func() -> void:
			var c: Vector3 = _inside(_pp(), 3.0)
			var ax: Vector3 = Vector3.RIGHT if i % 2 == 0 else Vector3.BACK
			var arm: float = 7.0
			hand.pose("clap")
			mate.pose("clap")
			hand.look = ax
			mate.look = -ax
			_glide_low(c - ax * arm, 0.45)
			_mate_go(c + ax * arm, 0.0, "clap")
			SFX.play("arm_sweep", -2.0, 0.7)
			_zone(Shape.RECT, c - ax * arm, ax, {"width": 4.6, "length": arm * 2.0}, 1.05, 20, "clap", func(_l: bool) -> void:
				_impact(c, 3.4, 0.7)
				SFX.play("shadow_slap", 4.0, 1.15)
				_squash = 0.8)
			_after(0.86, func() -> void:
				_glide_low(c - ax * 0.75, 0.17)
				_mate_to = c + ax * 0.75
				_mate_fast = true))
	_after(1.5 * n + 0.1, func() -> void:
		_mate_free()
		hand.pose("stand")
		_finish(1.4))


var _mate_fast: bool = false


func _glide_low(to: Vector3, sec: float) -> void:
	_motion = {}
	var tw: Tween = create_tween()
	tw.tween_property(self, "global_position", _inside(to, 0.4), sec).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN if sec < 0.3 else Tween.EASE_IN_OUT)
	tw.parallel().tween_property(self, "_air", 0.0, sec)
	_tweens.append(tw)


# === 领导的手 ===
func _mate_go(at: Vector3, up: float, how: String) -> void:
	if not is_instance_valid(mate):
		return
	_mate_busy = true
	_mate_fast = false
	_mate_to = _inside(at, 0.4)
	_mate_up = up
	mate.pose(how)


func _mate_free() -> void:
	_mate_busy = false
	_mate_fast = false
	_mate_up = 0.0
	if is_instance_valid(mate):
		mate.pose("stand")


func _tick_mate(delta: float) -> void:
	if not is_instance_valid(mate):
		return
	var was: Vector3 = _mate_at
	if _mate_busy:
		_mate_at = _mate_at.lerp(_mate_to, 1.0 - exp(-(26.0 if _mate_fast else 9.0) * delta))
	else: # 没事就跟在旁边溜达，别挡着主角
		var s: float = 1.0 if global_position.x < _pp().x else -1.0
		var want: Vector3 = _inside(global_position + Vector3(-s * 4.4, 0, -1.6), 1.2)
		var v: Vector3 = want - _mate_at
		v.y = 0.0
		if v.length() > 0.5:
			_mate_at += v.normalized() * minf(v.length() * 2.0, 6.0) * delta
		mate.look = _dir_to(_pp())
	_mate_y = lerpf(_mate_y, _mate_up, 1.0 - exp(-9.0 * delta))
	mate.global_position = _ground(_mate_at) + Vector3.UP * _mate_y
	_mate_shade.global_position = _ground(_mate_at) + Vector3.UP * 0.05
	_mate_hit.position.y = -_mate_y # 手抬起来时也打得着
	mate.speed = lerpf(mate.speed, (_mate_at - was).length() / maxf(delta, 0.001), 0.2)
	mate.tick(delta)


# === 大招：方案评审会 ===
func _plans() -> Array:
	var a: Array[Rect2] = [] # 棋盘：隔一块空一块
	var off: int = randi() % 2
	for x: int in range(6):
		for z: int in range(4):
			if (x + z) % 2 == off:
				a.append(Rect2(-HW + 6.0 * x + 0.2, -HD + 6.5 * z + 0.2, 5.6, 6.1))
	var b: Array[Rect2] = [] # 四排长楼：横着的巷子能站人
	var mid: float = randf_range(-6.0, 6.0)
	for z: int in range(4):
		var z0: float = -HD + 0.2 + z * 7.13
		b.append(Rect2(-HW + 0.2, z0, HW + mid - 1.8, 4.2))
		b.append(Rect2(mid + 1.6, z0, HW - mid - 1.8, 4.2))
	var c: Array[Rect2] = [] # 围一圈：中间一大块，外面一圈，两者之间是环路
	c.append(Rect2(-HW + 0.2, -HD + 0.2, HW * 2.0 - 0.4, 4.0))
	c.append(Rect2(-HW + 0.2, HD - 4.2, HW * 2.0 - 0.4, 4.0))
	c.append(Rect2(-HW + 0.2, -HD + 4.4, 4.6, HD * 2.0 - 8.8))
	c.append(Rect2(HW - 4.8, -HD + 4.4, 4.6, HD * 2.0 - 8.8))
	c.append(Rect2(-9.6, -5.2, 19.2, 10.4))
	var out: Array = [a, b, c]
	out.shuffle()
	return out


func _ultimate() -> void:
	_ult_on = true
	hand.pose("point")
	hand.look = Vector3.BACK
	_follow = {"up": 1.5, "ult": true} # 悬在你前上方指指点点，够得着
	if is_instance_valid(mate):
		_mate_go(_pp() + Vector3(5.2, 0, -5.4), 1.2, "wag")
		mate.look = Vector3.BACK
		mate.sway = 1.0
	var plans: Array = _plans()
	var builds: Array[Node3D] = []
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i: int in range(3): # 分几帧搭好，别卡
		_after(0.05 + 0.12 * i, func() -> void:
			var root := Node3D.new()
			for r: Rect2 in plans[i]:
				root.add_child(ModelKit.fill(r, rng))
			root.visible = false
			get_parent().add_child(root)
			root.global_position = _ground(Vector3.ZERO)
			_extras.append(root)
			builds.append(root))
	_after(0.45, _put_stamp)
	# 第几版、给多久、说什么
	var show: Array = [[0, 1.55, "第一版。"], [1, 1.40, "第一版太土。第二版。"], [2, 1.30, "第二版太满。第三版。"]]
	var t: float = 0.6
	for q: Array in show:
		_after(t, func() -> void: _version(plans[q[0]], builds, q[0], q[1], q[2]))
		t += float(q[1]) + 0.62
	_after(t, func() -> void: _rewind(plans, builds))
	t += 1.0
	_after(t, func() -> void: _version(plans[0], builds, 0, 1.0, "就第一版，挺好。"))
	t += 1.62
	if phase == 2:
		_after(t, func() -> void: _version(plans[1], builds, 1, 0.95, "……要不第二版？"))
		t += 1.57
	_after(t, func() -> void:
		_ult_end()
		_tell("先这样吧，下周再改。", 1.8)
		_finish(2.6))


func _put_stamp() -> void:
	if is_instance_valid(_stamp):
		_stamp.queue_free()
	_stamp = ClientStamp.new()
	get_parent().add_child(_stamp)
	_extras.append(_stamp)
	var best: Vector3 = Vector3.ZERO
	for i: int in range(30):
		best = _rand_spot(4.0)
		if _flat_dist(best, _pp()) > 6.0 and _flat_dist(best, global_position) > 7.0 and best.z < 8.0:
			break
	_stamp.global_position = _ground(best)
	_stamp.sealed.connect(_sealed)


func _version(rects: Array, builds: Array[Node3D], i: int, sec: float, line: String) -> void:
	_tell(line, minf(sec + 0.3, 1.8))
	SFX.play("page_crumple", -2.0, 1.2)
	for r: Rect2 in rects:
		_zone(Shape.RECT, Vector3(r.position.x + r.size.x * 0.5, 0, r.position.y), Vector3.BACK, {"width": r.size.x, "length": r.size.y}, sec, 20, "plan")
	_after(sec, func() -> void:
		if i >= builds.size() or not is_instance_valid(builds[i]):
			return
		var b: Node3D = builds[i]
		b.visible = true
		b.scale.y = 0.02
		FX.add_trauma(0.55)
		SFX.play("block_drop", 4.0, 0.7)
		SFX.play("card_slide", 2.0, 1.1)
		var tw: Tween = b.create_tween()
		tw.tween_property(b, "scale:y", 1.0, 0.13).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.26)
		tw.tween_property(b, "scale:y", 0.02, 0.14).set_ease(Tween.EASE_IN)
		tw.tween_callback(func() -> void: b.visible = false))


## 倒带：前面几版的平面图一闪一闪倒着放回去
func _rewind(plans: Array, _builds: Array[Node3D]) -> void:
	_banner("◀◀ 倒带", "还是用第一版吧")
	SFX.play("tape_rewind", 4.0)
	hand.pose("wag")
	hand.sway = 1.0
	var order: Array = [2, 1, 2, 1, 0]
	for j: int in range(order.size()):
		_after(0.12 + 0.15 * j, func() -> void: _ghost_plan(plans[order[j]], 0.15 if j < order.size() - 1 else 0.35))
	_after(0.95, func() -> void:
		hand.sway = 0.0
		hand.pose("point"))


func _ghost_plan(rects: Array, sec: float) -> void:
	var root := Node3D.new()
	get_parent().add_child(root)
	_extras.append(root)
	root.global_position = _ground(Vector3.ZERO) + Vector3.UP * 0.10
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(BLUE, 0.42)
	m.render_priority = 3
	for r: Rect2 in rects:
		var pm := PlaneMesh.new()
		pm.size = r.size
		var mi := MeshInstance3D.new()
		mi.mesh = pm
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		mi.position = Vector3(r.position.x + r.size.x * 0.5, 0, r.position.y + r.size.y * 0.5)
	var tw: Tween = root.create_tween()
	tw.tween_property(m, "albedo_color:a", 0.0, sec).set_ease(Tween.EASE_IN)
	tw.tween_callback(root.queue_free)


## 主角把章盖了：定稿，全停，他愣在那儿
func _sealed() -> void:
	if not _ult_on or _state == State.DEAD:
		return
	var at: Vector3 = _stamp.global_position
	_clear_hazards_keep(_stamp)
	_ult_end(false)
	var s: MeshInstance3D = ClientStamp.seal(3.6, RED_PEN, "定稿")
	get_parent().add_child(s)
	s.global_position = _ground(at) + Vector3.UP * 0.09
	s.rotation.y = 0.16
	_extras.append(s)
	var tw: Tween = s.create_tween()
	tw.tween_interval(3.6)
	tw.tween_property(s, "scale", Vector3(0.01, 0.05, 0.01), 0.3)
	tw.tween_callback(s.queue_free)
	_impact(at, 5.0, 1.0)
	FX.trigger_hitstop(0.12)
	SFX.play("stamp_big", 6.0, 0.8)
	_banner("章都盖了", "定稿！")
	_tell("……啊？这就定了？", 2.2)
	hand.pose("limp")
	take_damage(maxi(1, roundi(max_hp * 0.03)), Vector3.BACK, global_position, "定稿", true)
	if _state == State.DEAD:
		return
	_state = State.RECOVER
	_timer = 5.0


func _ult_end(with_stamp: bool = true) -> void:
	_ult_on = false
	_follow = {}
	_drop_air(0.25)
	hand.sway = 0.0
	if is_instance_valid(mate):
		mate.sway = 0.0
	if with_stamp and is_instance_valid(_stamp):
		_stamp.leave()
	_mate_free()
	if with_stamp:
		hand.pose("limp")


func _clear_hazards_keep(keep: Node) -> void:
	_extras.erase(keep)
	_clear_hazards()
	_extras.append(keep)


# === 每帧 ===
func _on_tick(delta: float) -> void:
	_tick_row(delta)
	_tick_cuts(delta)
	if not _follow.is_empty():
		var to: Vector3 = _follow.get("at", _inside(_pp() + Vector3(0, 0, -1.1), 0.5))
		var pull: float = 13.0
		if _follow.has("ult"):
			to = _inside(_pp() + Vector3(-1.5, 0, -6.0), 1.0)
			pull = 2.2
			if _mate_busy:
				_mate_to = _inside(_pp() + Vector3(5.2, 0, -5.2), 0.8)
		global_position = global_position.lerp(to, 1.0 - exp(-pull * delta))
		_air = lerpf(_air, float(_follow["up"]), 1.0 - exp(-12.0 * delta))
	if _state == State.CHASE and hand._pose != "stand":
		hand.pose("stand")
	if _state == State.CHASE:
		hand.look = _dir_to(_pp())


func _travel(to: Vector3) -> void:
	hand.pose("stand")
	hand.look = to - global_position
	_move_to(to, 0.55, 0.0, _arrive) # 两根手指小跑过去
	SFX.play("block_drop", -9.0, 1.7)
	for i: int in range(3):
		_after(0.13 * (i + 1), func() -> void: SFX.play("block_drop", -10.0, 1.6 + 0.1 * (i % 2)))


func _tick_visual(delta: float) -> void:
	super._tick_visual(delta)
	if hand == null:
		return
	var s: float = sin(_squash * PI * 2.0) * 0.10 * _squash
	_pivot.scale = Vector3(1.0 + s, 1.0 - s, 1.0 + s)
	_pivot.position.y = _air
	var v: Vector3 = global_position - _prev
	_prev = global_position
	v.y = 0.0
	hand.speed = lerpf(hand.speed, minf(v.length() / maxf(delta, 0.001), 14.0), 0.25)
	hand.tick(delta)
	hand.set_flash(_flash > 0.0)
	_shadow.visible = _state != State.DEAD
	if _state != State.DEAD and is_instance_valid(_player):
		_tick_mate(delta)


func _clear_hazards() -> void:
	super._clear_hazards()
	_row = {}
	_cuts.clear()
	_follow = {}
	_strafe_left = 0.0
	for tw: Tween in _tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_tweens.clear()
	_ult_on = false
	_mate_free()
	if hand != null:
		hand.sway = 0.0


## 死法：比个赞，说一句「辛苦了」，然后整只手沉进桌子里
func _die() -> void:
	if _state == State.DEAD:
		return
	super._die()
	_sprite.texture = null
	_tell("……行，就这版。", 2.0)
	hand.snap("good")
	hand.face_now(Vector3(0.35, 0, 1.0))
	if is_instance_valid(mate):
		var m: ClientHand = mate
		_mate_hit.off()
		_mate_shade.visible = false
		var tw: Tween = m.create_tween()
		tw.tween_property(m, "scale", Vector3.ONE * 0.02, 0.5).set_delay(0.3)
		tw.tween_callback(m.queue_free)
	_after_dead(0.80, func() -> void: hand.visible = false)


func _exit_tree() -> void:
	super._exit_tree()
	if is_instance_valid(mate):
		mate.queue_free()


func _after_dead(sec: float, cb: Callable) -> void:
	get_tree().create_timer(sec).timeout.connect(func() -> void:
		if is_instance_valid(self):
			cb.call())
