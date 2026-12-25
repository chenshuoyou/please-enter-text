class_name ShadowBoss
extends GrandBoss
## 影子先生：看不见人，只看得见地上那条长影子。影子永远朝背着灯的方向倒——
## 所以站到灯那一侧就打不着你；把灯打到他头顶上，影子缩没了，他本人（就那么一丁点大）就露出来了。
## 招式：长影拍 / 转灯 / 手影·狗 / 手影·鸟 / 你的影子 / 弹灯；大招：关灯。

const DEEP := Color("#4a4390")
const PEACH := Color("#ffb27a")
const SEEN_R := 2.7 # 灯离他这么近就照出来

var lamp: ShadowLamp = null
var _long: Shade = null # 他的长影子
var _len: float = 6.0
var _wide: float = 3.4
var _reach: float = 0.0
var _reach_to: float = 0.0
var _sink: float = 1.0 # 1 站着 0 缩成一滩
var _boost: float = 0.0 # 拍下去那一下影子猛地变长
var _seen: float = 0.0 # 还要被照着多久
var _seen_cd: float = 3.0
var _spin: Dictionary = {} # 转灯
var _dark: Dictionary = {} # 关灯
var _mimic: Dictionary = {} # 你的影子
var _told: bool = false


func _init() -> void:
	kind = "影子先生"
	src_prefix = "shadow"
	art_dir = "res://boss/art_boss/shadow"
	sprite_height = 2.9
	hit_radius = 1.3
	move_speed = 4.6
	keep_dist = 4.6
	zone_tint = Color("#8a6cf0")
	ult_name = "关灯"
	ult_sub = "待在亮的地方"


func _ready() -> void:
	super._ready()
	_sprite.visible = false
	_long = Shade.make("man", "man_reach", 3)
	_long.p("flare", 0.55)
	add_child(_long)
	_long.top_level = true
	(_shadow.material_override as StandardMaterial3D).albedo_color = Color(DEEP.darkened(0.25), 0.9)
	(_shadow.material_override as StandardMaterial3D).render_priority = 2 # 压在灯光圈上面


func _exit_tree() -> void:
	WorldRules.lamp_at = null
	if is_instance_valid(lamp):
		lamp.queue_free()
	_drop_mimic()
	super._exit_tree()


## 出场：灯先亮，影子从灯底下长出来
func _enter_scene() -> void:
	lamp = ShadowLamp.new()
	get_parent().add_child(lamp)
	lamp.global_position = _ground(Vector3(-6.5, 0, -5.5))
	lamp.power = 0.0
	WorldRules.lamp_at = lamp.global_position
	global_position = _ground(Vector3(-2.0, 0, -3.6))
	_sink = 0.0
	SFX.play("light_on")
	create_tween().tween_property(lamp, "power", 1.0, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	create_tween().tween_property(self, "_sink", 1.0, 0.9).set_delay(0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_intro() -> void:
	_timer = 2.0
	_after(0.7, func() -> void: _tell("找我？我就在你脚边。", 2.0))


func _on_phase2() -> void:
	_tell("把灯还给我！！", 1.8)
	SFX.play("giant_growl", 1.0, 0.8)
	_reach_to = 1.0
	_after(1.2, func() -> void: _reach_to = 0.0)


## 台词走屏幕下方的小纸条：他没有嘴，头上冒字会让人去找人
func _tell(text: String, sec: float) -> void:
	var flow: Variant = _world.get("_stage_flow") if is_instance_valid(_world) else null
	if flow is StageFlow and is_instance_valid(flow):
		(flow as StageFlow).get_ui().caption(text, sec)
	else:
		_say(text, sec)


## 场外的地面比画纸低，影子会埋进去：高度一律按画纸里最近的点算
func _paper_at(p: Vector3) -> Vector3:
	return Vector3(p.x, _ground(_inside(p, 1.0)).y, p.z)


# === 影子怎么倒 ===
func _away() -> Vector3:
	var v := Vector3(global_position.x - lamp.global_position.x, 0.0, global_position.z - lamp.global_position.z)
	return v.normalized() if v.length_squared() > 0.01 else Vector3.BACK


func _lamp_dist() -> float:
	return _flat_dist(global_position, lamp.global_position)


func _choose(_dist_to: float) -> String:
	if _mimic.is_empty() and _last_attack != "mimic" and randf() < (0.30 if phase == 2 else 0.16):
		return "mimic"
	if _flat_dist(_pp(), lamp.global_position) < 4.2: # 躲在灯底下：长影子够不着，换手影，再把灯弹走
		return _pick({"dog": 1.2, "birds": 1.1, "flick": 1.3, "spin": 0.5})
	return _pick({"slap": 1.7, "spin": 1.0, "dog": 0.9, "birds": 0.9, "flick": 0.25})


func _attack(id: String) -> void:
	match id:
		"slap":
			_slap(4 if phase == 2 else 3)
		"spin":
			_spin_lamp()
		"dog":
			_dogs(5 if phase == 2 else 3)
		"birds":
			_birds()
		"mimic":
			_start_mimic()
		"flick":
			_flick()
		_:
			_finish(0.5)


# --- 长影拍：先溜到你和灯中间，影子正好盖住你，再一巴掌拍下来 ---
func _slap(left: int) -> void:
	var to_lamp: Vector3 = lamp.global_position - _pp()
	to_lamp.y = 0.0
	var gap: float = to_lamp.length()
	var at: Vector3 = _pp() + to_lamp.normalized() * clampf(gap - SEEN_R - 1.6, 1.2, 4.2)
	_slide(at, 0.32, func() -> void:
		var dir: Vector3 = _away()
		if _dir_to(_pp()).dot(dir) < 0.55: # 你已经绕到灯这边了：拍不着，也得拍（这就是破绽）
			_tell("别往灯那边站！", 1.1)
		_reach_to = 1.0
		SFX.play("giant_windup", -3.0, 1.25)
		var long: float = maxf(_len + 2.5, 8.5)
		var from: Vector3 = global_position
		_zone(Shape.RECT, from, dir, {"width": 4.4, "length": long}, 0.86, 17, "slap", func(_l: bool) -> void:
			_boost = 1.0
			_reach_to = 0.0
			FX.add_trauma(0.42)
			SFX.play("arm_sweep", 1.0, 1.3)
			SFX.play("shadow_slap", 2.0)
			for i: int in range(5):
				FX.spawn_dust(from + dir * (long * (0.3 + 0.16 * i)), Vector3.UP, 5, DEEP.lightened(0.35), Vector3(1.6, 0.1, 1.6))
			_after(0.24, func() -> void:
				if left > 1:
					_slap(left - 1)
				else:
					_finish(1.3))))


# --- 转灯：灯绕着他转一圈，他的影子像表针一样扫过全场 ---
func _spin_lamp() -> void:
	_slide(_inside(global_position * 0.45, 5.0), 0.4, func() -> void:
		var a0: float = atan2(lamp.global_position.x - global_position.x, lamp.global_position.z - global_position.z)
		var s: float = 1.0 if randf() < 0.5 else -1.0
		lamp.lock = true
		_reach_to = 1.0
		_tell("跟着我转一圈。", 1.4)
		SFX.play("giant_windup", 0.0, 0.95)
		_zone(Shape.RECT, global_position, Vector3(sin(a0 + PI), 0, cos(a0 + PI)), {"width": 3.2, "length": 17.0}, 1.0, 0, "spin")
		_spin = {"a": a0, "s": s, "t": -0.95, "dur": 3.3, "turns": 2 if phase == 2 else 1, "cd": 0.0, "whoosh": 0.0})


func _tick_spin(delta: float) -> void:
	_spin["t"] = float(_spin["t"]) + delta
	_spin["cd"] = float(_spin["cd"]) - delta
	var t: float = _spin["t"]
	var dur: float = _spin["dur"]
	var a: float = float(_spin["a"])
	if t > 0.0:
		var k: float = clampf(t / dur, 0.0, 1.0)
		a += float(_spin["s"]) * TAU * (k * k * (3.0 - 2.0 * k) * 0.35 + k * 0.65)
	var want: Vector3 = _ground(global_position + Vector3(sin(a), 0, cos(a)) * 5.2)
	lamp.global_position = lamp.global_position.lerp(want, 1.0 - exp(-14.0 * delta))
	if t <= 0.0:
		return
	_spin["whoosh"] = float(_spin["whoosh"]) - delta
	if float(_spin["whoosh"]) <= 0.0:
		_spin["whoosh"] = 0.8
		SFX.play("arm_sweep", -5.0, 0.9)
	# 影子扫到谁打谁：近处窄、远处宽
	var d: Vector3 = _away()
	var v := Vector2(_pp().x - global_position.x, _pp().z - global_position.z)
	var along: float = v.dot(Vector2(d.x, d.z))
	var side: float = absf(v.x * d.z - v.y * d.x)
	if float(_spin["cd"]) <= 0.0 and along > 1.0 and along < 17.0 and side < 0.75 + along * 0.075:
		if _hit(16, global_position, "spin"):
			_spin["cd"] = 0.9
	if t < dur:
		return
	if int(_spin["turns"]) > 1: # 二阶段：转回来
		_spin["turns"] = int(_spin["turns"]) - 1
		_spin["a"] = float(_spin["a"]) + float(_spin["s"]) * TAU
		_spin["s"] = -float(_spin["s"])
		_spin["t"] = -0.35
		_tell("再倒着转一圈。", 1.0)
		return
	_spin = {}
	_reach_to = 0.0
	lamp.lock = false
	_finish(1.5)


# --- 手影·狗：从画框边上探进来，咬一口 ---
func _dogs(n: int) -> void:
	_tell("会这个吗？狗。", 1.4)
	_reach_to = 1.0
	_strafe(3.4, 0.62 * n + 0.8)
	for i: int in range(n):
		_after(0.35 + 0.62 * i, func() -> void:
			var side: float = (1.0 if randf() < 0.5 else -1.0)
			var dir := Vector3(-side, 0, 0)
			var bite: Vector3 = _inside(_pp() + Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6)), 2.0)
			var root := Vector3(bite.x + side * 5.6, 0, bite.z)
			var dog: Shade = Shade.make("dog_open", "dog_shut", 4)
			dog.p("soft", 1.2)
			get_parent().add_child(dog)
			_extras.append(dog)
			var place := func(k: float) -> void:
				if is_instance_valid(dog):
					_put_side(dog, _paper_at(root + Vector3(side * 11.0 * (1.0 - k), 0, 0)) + Vector3.UP * 0.09, dir, 15.0, 4.8)
			place.call(0.0)
			var tw: Tween = dog.create_tween()
			tw.tween_method(place, 0.0, 0.72, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_interval(0.28)
			tw.tween_method(place, 0.72, 1.0, 0.12).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
			_zone(Shape.CIRCLE, bite, Vector3.FORWARD, {"radius": 2.7}, 0.9, 15, "dog", func(_l: bool) -> void:
				if is_instance_valid(dog):
					dog.p("mix_k", 1.0)
					var t2: Tween = dog.create_tween()
					t2.tween_interval(0.16)
					t2.tween_method(func(k: float) -> void: dog.p("alpha", k), 0.86, 0.0, 0.3)
					t2.tween_callback(dog.queue_free)
				FX.add_trauma(0.25)
				FX.spawn_landing_ring(bite, 2.6)
				SFX.play("dog_bite", 1.0, 0.95 + randf() * 0.1)))
	_after(0.35 + 0.62 * n + 0.75, func() -> void:
		_reach_to = 0.0
		_finish(1.0))


## 横着的剪影（图里朝右）摆成朝 dir：长边是图的宽
func _put_side(s: Shade, at: Vector3, dir: Vector3, long: float, wide: float) -> void:
	s.global_position = at
	# 图的 u 轴要对着 dir；四边形的 u 是 -X 方向，所以转过去后 X 轴 = -dir
	var x: Vector3 = -dir.normalized()
	var z: Vector3 = x.cross(Vector3.UP)
	if z.z > 0.0: # 图的上边永远朝画面上方
		z = -z
	s.global_basis = Basis(x * long, Vector3.UP, z * wide)
	s.global_position = at - z * wide * 0.5


# --- 手影·鸟：一群影子鸟贴着地飞过去 ---
func _birds() -> void:
	_tell("还会这个。鸟。", 1.4)
	_reach_to = 1.0
	var waves: int = 3 if phase == 2 else 2
	_strafe(3.2, 1.3 * waves + 0.6)
	for w: int in range(waves):
		_after(0.5 + 1.35 * w, func() -> void:
			var side: float = 1.0 if (w % 2 == 0) == (_pp().x > 0.0) else -1.0
			var hole: int = clampi(roundi((_pp().z + 11.2) / 3.2) + [-2, -1, 1, 2].pick_random(), 0, 7) # 空位离你一两排，跑得到
			SFX.play("bird_flap", 0.0)
			for i: int in range(8):
				if i == hole:
					continue
				var z: float = -11.2 + 3.2 * i
				_bird(Vector3(side * (HW + 1.5 + absf(i - hole) * 1.1), 0, z), Vector3(-side, 0, 0), 9.5 + (1.5 if phase == 2 else 0.0)))
	_after(0.5 + 1.35 * waves + 2.0, func() -> void:
		_reach_to = 0.0
		_finish(1.0))


func _bird(from: Vector3, dir: Vector3, speed: float) -> void:
	var b: Shade = Shade.make("bird_a", "bird_b", 4)
	b.p("soft", 0.8)
	var holder := Node3D.new()
	holder.add_child(b)
	var t0: float = randf() * 2.0
	var pr: Dictionary = _proj(holder, _paper_at(from) + Vector3.UP * 0.10, {"vel": dir * speed, "radius": 1.05, "dmg": 12, "key": "bird", "life": (HW * 2.0 + 14.0) / speed, "ghost": true, "hurt_cd": 0.0})
	_put_side(b, holder.global_position, dir, 4.4, 4.4)
	pr["steer"] = func(p: Dictionary, _dt: float) -> void:
		var t: float = float(p["t"]) + t0
		b.p("mix_k", smoothstep(-0.35, 0.35, sin(t * 13.0)))
		p["vel"] = dir * speed + Vector3(0, 0, cos(t * 2.6) * 0.8)


# --- 你的影子：你自己的影子站起来，踩着你走过的路追你 ---
func _start_mimic() -> void:
	_tell("你的影子，借我用用。", 1.8)
	SFX.play("giant_growl", -3.0, 1.5)
	var s: Shade = Shade.make("man", "man_reach", 4)
	s.p("col", Vector3(0.56, 0.20, 0.42))
	s.p("eye", Vector3(1.0, 0.95, 0.85))
	s.p("flare", 0.35)
	get_parent().add_child(s)
	_mimic = {"node": s, "path": [], "t": 0.0, "dur": 9.0 if phase == 2 else 7.0, "cd": 0.0, "at": _pp()}
	_finish(0.7) # 他自己不等它


func _tick_mimic(delta: float) -> void:
	var s: Shade = _mimic["node"]
	if not is_instance_valid(s):
		_mimic = {}
		return
	_mimic["t"] = float(_mimic["t"]) + delta
	_mimic["cd"] = float(_mimic["cd"]) - delta
	var t: float = _mimic["t"]
	var path: Array = _mimic["path"]
	path.append(_pp())
	var lag: int = int(1.15 / delta)
	var at: Vector3 = _mimic["at"]
	if path.size() > lag:
		at = path[path.size() - lag]
		if path.size() > lag * 3:
			_mimic["path"] = path.slice(path.size() - lag * 2)
	var old: Vector3 = _mimic["at"]
	_mimic["at"] = at
	var k: float = minf(clampf(t / 1.0, 0.0, 1.0), clampf((float(_mimic["dur"]) - t) / 0.4, 0.0, 1.0))
	var d: Vector3 = _ground(at) - lamp.global_position
	d.y = 0.0
	s.p("wob", 0.012 + minf(_flat_dist(at, old) / maxf(delta, 0.001), 8.0) * 0.004)
	s.p("mix_k", 1.0 if t > 1.15 else 0.0)
	s.put(_ground(at) + Vector3.UP * 0.095, d.normalized() if d.length() > 0.1 else Vector3.BACK, 1.9, 3.4 * k)
	if t > 1.3 and float(_mimic["cd"]) <= 0.0 and _flat_dist(at, _pp()) < 0.95:
		if _hit(12, at, "mimic"):
			_mimic["cd"] = 1.1
	if t >= float(_mimic["dur"]):
		_drop_mimic()


func _drop_mimic() -> void:
	if not _mimic.is_empty() and is_instance_valid(_mimic["node"]):
		(_mimic["node"] as Node).queue_free()
	_mimic = {}


# --- 弹灯：地里伸出一只手，把灯弹到远处去 ---
func _flick() -> void:
	_tell("别躲灯底下。", 1.2)
	var at: Vector3 = _ground(lamp.global_position)
	lamp.vel = Vector3.ZERO
	lamp.lock = true
	var h: Shade = Shade.make("hand", "", 4)
	h.p("soft", 1.0)
	get_parent().add_child(h)
	_extras.append(h)
	var from: Vector3 = (at - _inside(-at, 0.0)).normalized() if at.length() > 1.0 else Vector3.BACK
	h.put(at + from * 6.0 + Vector3.UP * 0.09, -from, 4.6, 0.1)
	var tw: Tween = h.create_tween()
	tw.tween_method(func(k: float) -> void: h.put(at + from * 6.0 + Vector3.UP * 0.09, -from, 4.6, 8.4 * k), 0.05, 0.86, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	SFX.play("giant_windup", -3.0, 1.2)
	_zone(Shape.CIRCLE, at, Vector3.FORWARD, {"radius": 3.7}, 0.95, 15, "flick", func(_l: bool) -> void:
		lamp.lock = false
		var to: Vector3 = _travel_far(at)
		var v: Vector3 = to - at
		v.y = 0.0
		lamp.vel = v.normalized() * minf(v.length() * 2.7, 38.0)
		FX.add_trauma(0.35)
		SFX.play("arm_sweep", 1.0, 1.2)
		SFX.play("lamp_ding", 1.0, 0.8)
		if is_instance_valid(h):
			h.put(at + from * 6.0 + Vector3.UP * 0.09, -from, 5.0, 9.6)
			var t2: Tween = h.create_tween()
			t2.tween_method(func(k: float) -> void: h.p("alpha", k), 0.86, 0.0, 0.35)
			t2.tween_callback(h.queue_free)
		_finish(0.9))


## 离玩家、离他自己都远的一个角
func _travel_far(from: Vector3) -> Vector3:
	var best: Vector3 = Vector3.ZERO
	var s: float = -1.0
	for i: int in range(16):
		var p: Vector3 = _rand_spot(3.0)
		var v: float = _flat_dist(p, _pp()) + 0.5 * _flat_dist(p, from) + 0.6 * _flat_dist(p, global_position)
		if v > s:
			s = v
			best = p
	return best


# === 大招：关灯。只剩灯底下亮着，灯还在换地方 ===
func _ultimate() -> void:
	var rounds: int = 4 if phase == 2 else 3
	_drop_mimic()
	lamp.lock = true
	_reach_to = 1.0
	var pm := PlaneMesh.new()
	pm.size = Vector2(HW * 2.0 + 14.0, HD * 2.0 + 14.0)
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = preload("res://boss/grand/shadow/dark.gdshader")
	m.render_priority = 5
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(mi)
	mi.global_position = Vector3(0, 0.13, 0)
	_extras.append(mi)
	_dark = {"node": mi, "m": m}
	SFX.play("light_off", 3.0)
	mi.create_tween().tween_method(func(k: float) -> void: m.set_shader_parameter("k", k), 0.0, 1.0, 0.18)
	_slide(_inside(Vector3(0, 0, -HD + 2.0), 1.0), 0.3, Callable())
	var step: float = 2.05 if phase == 2 else 2.3
	for r: int in range(rounds):
		_after(0.25 + step * r, func() -> void:
			var to: Vector3 = _lamp_spot(7.0, 12.0)
			create_tween().tween_property(lamp, "global_position", to, step * 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			SFX.play("lamp_ding", -3.0, 1.3)
			var tw: Tween = mi.create_tween()
			tw.tween_interval(step * 0.42)
			tw.tween_method(func(k: float) -> void: m.set_shader_parameter("reach", k), 0.0, 1.0, step * 0.42).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD))
		_after(0.25 + step * r + step * 0.86, func() -> void:
			if _flat_dist(_pp(), lamp.global_position) > 4.75:
				_hit(22, global_position, "dark")
			FX.add_trauma(0.6)
			SFX.play("shadow_slap", 3.0, 0.7)
			var tw: Tween = mi.create_tween()
			tw.tween_method(func(k: float) -> void: m.set_shader_parameter("snap", k), 1.0, 0.0, 0.26)
			m.set_shader_parameter("reach", 0.0))
	# 灯重新亮起来，正好照在他头上
	_after(0.25 + step * rounds + 0.2, func() -> void:
		_tell("……谁把灯开了？", 1.6)
		global_position = _ground(_inside(_pp() + Vector3(4.2 if _pp().x < 0.0 else -4.2, 0, -1.6), 2.0)) # 黑着的时候他已经摸到你旁边了
		create_tween().tween_property(lamp, "global_position", global_position, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN))
	_after(0.25 + step * rounds + 0.62, func() -> void:
		SFX.play("light_on", 3.0)
		_end_dark()
		_seen_cd = 0.0
		_reveal(3.6))


## 灯下一站：离玩家 near~far 米，跑得到
func _lamp_spot(near: float, far: float) -> Vector3:
	var best: Vector3 = _rand_spot(4.0)
	for i: int in range(24):
		var p: Vector3 = _rand_spot(4.0)
		var d: float = _flat_dist(p, _pp())
		if d >= near and d <= far and _flat_dist(p, global_position) > 6.0:
			return p
	return best


func _end_dark() -> void:
	if _dark.is_empty():
		return
	var mi: MeshInstance3D = _dark["node"]
	var m: ShaderMaterial = _dark["m"]
	_dark = {}
	if is_instance_valid(mi):
		var tw: Tween = mi.create_tween()
		tw.tween_method(func(k: float) -> void: m.set_shader_parameter("k", k), 1.0, 0.0, 0.2)
		tw.tween_callback(mi.queue_free)


# === 照出来 ===
func _reveal(sec: float) -> void:
	if _state == State.DEAD or _seen > 0.0:
		return
	_clear_hazards()
	_seen = sec
	_state = State.RECOVER
	_timer = sec + 0.2
	_reach_to = 0.0
	lamp.lock = true
	lamp.vel = Vector3.ZERO
	lamp.lift = 3.4
	lamp.global_position = _ground(global_position)
	_sprite.visible = true
	_set_pose("hurt")
	_squash = 1.0
	FX.trigger_hitstop(0.10)
	FX.add_trauma(0.35)
	FX.spawn_landing_ring(global_position, 3.4)
	FX.spawn_sparks(global_position + Vector3.UP * 1.2, Vector3.UP, 26, Color("#ffe6b0"))
	SFX.play("tiny_squeak", 4.0, 1.0)
	_tell(["别照！别照！！", "我平时不长这样！", "……你看够了没有！"].pick_random(), 2.0)
	FX.spawn_popup(global_position + Vector3.UP * 3.2, "照出来了！双倍伤害", true)


func _hide() -> void:
	_seen = 0.0
	_seen_cd = 5.0 if phase == 2 else 6.5
	_sprite.visible = false
	_set_pose("idle")
	FX.spawn_dust(global_position + Vector3.UP * 0.6, Vector3.UP, 14, DEEP.lightened(0.2), Vector3(0.8, 0.4, 0.8))
	lamp.lock = false
	lamp.lift = 0.0
	var v: Vector3 = _travel_far(global_position) - lamp.global_position
	v.y = 0.0
	lamp.vel = v.normalized() * minf(v.length() * 2.7, 34.0)
	SFX.play("arm_sweep", -1.0, 1.4)


func take_damage(amount: int, hit_dir: Vector3, hit_pos: Vector3, source_label: String = "", is_heavy: bool = false) -> bool:
	if _seen > 0.0:
		return super.take_damage(amount * 2, hit_dir, hit_pos, source_label, is_heavy)
	return super.take_damage(maxi(1, roundi(amount * 0.7)), hit_dir, hit_pos, source_label, is_heavy)


# === 走位：贴着地滑，不抬脚 ===
func _slide(to: Vector3, sec: float, cb: Callable) -> void:
	var tw: Tween = create_tween()
	tw.tween_property(self, "_sink", 0.25, sec * 0.4)
	tw.tween_property(self, "_sink", 1.0, sec * 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_move_to(_inside(to, 1.0), sec, 0.0, cb)


func _travel(to: Vector3) -> void:
	_slide(to, 0.42, _arrive)


# === 每帧 ===
func _on_tick(delta: float) -> void:
	if not is_instance_valid(lamp):
		return
	WorldRules.lamp_at = lamp.global_position
	if not _spin.is_empty():
		_tick_spin(delta)
	if not _mimic.is_empty():
		_tick_mimic(delta)
	if not _dark.is_empty():
		(_dark["m"] as ShaderMaterial).set_shader_parameter("lamp", Vector2(lamp.global_position.x, lamp.global_position.z))
	if _seen > 0.0:
		_seen -= delta
		if _seen <= 0.0:
			_hide()
		return
	_seen_cd -= delta
	if _state in [State.INTRO, State.CUT, State.DEAD] or not _spin.is_empty() or not _dark.is_empty():
		return
	if _lamp_dist() < SEEN_R:
		if _seen_cd <= 0.0 and not lamp.lock:
			_reveal(3.2)
		elif not lamp.lock: # 刚被照过：他会用影子把灯顶开
			lamp.vel += -_away() * 60.0 * delta
	elif not _told and _state == State.CHASE and hp < max_hp * 0.93:
		_told = true
		_tell("你可别拿灯照我啊。", 2.4)


func _tick_visual(delta: float) -> void:
	super._tick_visual(delta)
	if not is_instance_valid(lamp) or _long == null:
		return
	_reach = move_toward(_reach, _reach_to, delta * 5.0)
	_boost = move_toward(_boost, 0.0, delta * 3.4)
	var d: float = _lamp_dist()
	var want: float = clampf(1.2 + d * 0.95, 1.4, 12.5)
	if not _spin.is_empty():
		want = 15.0
	_len = lerpf(_len, want, 1.0 - exp(-10.0 * delta))
	_wide = lerpf(_wide, clampf(1.9 + _len * 0.20, 2.0, 4.4), 1.0 - exp(-10.0 * delta))
	var k: float = _sink * (0.0 if _seen > 0.0 else 1.0)
	var brt: float = 1.0 + sin(Time.get_ticks_msec() * 0.003) * 0.025
	_long.visible = k > 0.02 and _state != State.DEAD
	_long.put(global_position + Vector3.UP * 0.085, _away(), _wide * (0.6 + 0.4 * k), _len * k * brt * (1.0 + 0.22 * _boost))
	_long.p("mix_k", _reach)
	_long.p("glow", 1.6 if _flash > 0.0 else 1.0)
	_shadow.scale = Vector3(1.0, 1.0, 1.0) * (0.75 if _seen > 0.0 else 1.0 + 0.08 * sin(Time.get_ticks_msec() * 0.006))


func _clear_hazards() -> void:
	super._clear_hazards()
	_spin = {}
	_dark = {}
	_strafe_left = 0.0
	if is_instance_valid(lamp):
		lamp.lock = false
		lamp.lift = 0.0


func _die() -> void:
	if _state == State.DEAD:
		return
	_drop_mimic()
	_seen = 0.0
	_set_pose("hurt")
	_sprite.visible = true
	_long.visible = false
	if is_instance_valid(lamp):
		var l: ShadowLamp = lamp
		l.lock = true
		l.lift = 3.4
		l._hit.off()
		l.create_tween().tween_property(l, "global_position", global_position + Vector3(0, 0, -0.4), 0.3)
	super._die()
