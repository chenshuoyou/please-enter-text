class_name ToyBoss
extends GrandBoss
## 身子用零件搭的关底 Boss 共用的底子：身体、台词、地上的大块画面、会自动收掉的补间。

var body: ToyBody
var _prev: Vector3 = Vector3.ZERO
var _tw: Array[Tween] = []
var _hurt_frame: int = -1
var ground_y: float = 0.10
var last_words: String = ""
var mid_boss: bool = false # 关中的特殊 Boss：下手比关底轻一点


func _make_body() -> ToyBody:
	return ToyBody.new()


func _ready() -> void:
	super._ready()
	if mid_boss:
		punch = 1.1
		tempo += 0.08
	_sprite.visible = false
	body = _make_body()
	_pivot.add_child(body)
	(_shadow.material_override as StandardMaterial3D).albedo_color = Color(0.08, 0.06, 0.12, 0.34)


func _enter_scene() -> void:
	super._enter_scene()
	_prev = global_position


func _tell(text: String, sec: float = 1.6) -> void:
	var flow: Variant = _world.get("_stage_flow") if is_instance_valid(_world) else null
	if flow is StageFlow and is_instance_valid(flow):
		(flow as StageFlow).get_ui().caption(text, sec)
	else:
		_say(text, sec)


## 压平到地面的方向
static func _lev(v: Vector3) -> Vector3:
	v.y = 0.0
	return v.normalized() if v.length_squared() > 0.0001 else Vector3.BACK


## 会跟着清场一起停掉的补间
func _tween_on(n: Node) -> Tween:
	var tw: Tween = n.create_tween()
	_tw.append(tw)
	if _tw.size() > 40:
		_tw = _tw.filter(func(q: Tween) -> bool: return q != null and q.is_valid())
	return tw


## 整块擂台那么大的贴地画面
func _cover(shader: Shader, order: int = 3, grow: float = 0.0, lift: float = 0.0) -> ShaderMaterial:
	var m: ShaderMaterial = ToyKit.floor_quad(shader, Vector2(HW + grow, HD + grow) * 2.0, order, get_parent(), _ground(C) + Vector3.UP * (ground_y + lift))
	_extras.append(m.get_meta("node") as Node)
	return m


func _decal(shader: Shader, size: Vector2, at: Vector3, order: int = 3, lift: float = 0.0) -> ShaderMaterial:
	var m: ShaderMaterial = ToyKit.floor_quad(shader, size, order, get_parent(), _ground(at) + Vector3.UP * (ground_y + lift))
	_extras.append(m.get_meta("node") as Node)
	return m


## 挂到场上、清场时自动收走的东西
func _place(n: Node3D, at: Vector3) -> Node3D:
	get_parent().add_child(n)
	n.global_position = at
	_extras.append(n)
	return n


func _gone(n: Node, sec: float = 0.0) -> void:
	if not is_instance_valid(n):
		return
	_extras.erase(n)
	if sec <= 0.0:
		n.queue_free()
		return
	var tw: Tween = n.create_tween()
	tw.tween_property(n, "scale", Vector3.ONE * 0.01, sec).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
	tw.tween_callback(n.queue_free)


func _ramp(m: ShaderMaterial, key: String, a: float, b: float, sec: float, ease_in: bool = false) -> Tween:
	var n: Node = m.get_meta("node") if m.has_meta("node") else self
	var tw: Tween = n.create_tween()
	tw.tween_method(func(k: float) -> void: m.set_shader_parameter(key, k), a, b, sec).set_ease(Tween.EASE_IN if ease_in else Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	return tw


## 自检用：现在该站哪、朝哪打、挥不挥。空 = 这会儿没有反制机会
func counter_spot() -> Array:
	return []


## 被反制：清场、扣一点血、愣住
func _stunned(sec: float, small: String, big: String, line: String, src: String) -> void:
	if _state == State.DEAD:
		return
	print("[counter] %s %s 愣 %.1f 秒" % [src_prefix, big, sec])
	_clear_hazards()
	FX.trigger_hitstop(0.12)
	FX.add_trauma(0.7)
	_banner(small, big)
	_tell(line, 2.0)
	body.pose("limp")
	take_damage(maxi(1, roundi(max_hp * 0.03)), Vector3.BACK, global_position, src, true)
	if _state == State.DEAD:
		return
	_state = State.RECOVER
	_timer = sec


func _tick_visual(delta: float) -> void:
	super._tick_visual(delta)
	if body == null:
		return
	var s: float = sin(_squash * PI * 2.0) * 0.12 * _squash
	_pivot.scale = Vector3(1.0 + s, 1.0 - s, 1.0 + s)
	_pivot.position.y = _air
	var v: Vector3 = global_position - _prev
	_prev = global_position
	v.y = 0.0
	body.speed = lerpf(body.speed, minf(v.length() / maxf(delta, 0.001), 14.0), 0.25)
	if _state == State.CHASE:
		if body.now() != "stand":
			body.pose("stand")
		if is_instance_valid(_player):
			body.look = _dir_to(_pp())
	body.tick(delta)
	body.set_flash(_flash > 0.0)
	_shadow.visible = _state != State.DEAD


func _clear_hazards() -> void:
	super._clear_hazards()
	_strafe_left = 0.0
	for tw: Tween in _tw:
		if tw != null and tw.is_valid():
			tw.kill()
	_tw.clear()
	FX.view_roll = 0.0


func _die() -> void:
	if _state == State.DEAD:
		return
	super._die()
	if last_words != "":
		_tell(last_words, 2.2)
	if body != null:
		body.pose("limp")
	_dead_later(0.80, func() -> void:
		if body != null:
			body.visible = false)


func _dead_later(sec: float, cb: Callable) -> void:
	get_tree().create_timer(sec).timeout.connect(func() -> void:
		if is_instance_valid(self):
			cb.call())
