class_name CraftBoss
extends GrandBoss
## 老 Boss 重做用的底子：走位、换位、大招都借关底 Boss 那一套，
## 但它们是在整个街区里打的（不是擂台），所以场地边界用街区的；血量和伤害倍率不变。

var _hinted: Dictionary = {} # 每种要「反着来」的招，屏幕提示只在第一次出现

# 压场招（boss/extra/big）：先出三个普通招，之后每隔五个来一次，不和大招挨着
const BIG_FIRST := 3
const BIG_GAP := 5
var _big: BigMove = null
var _plain: int = 0
var _big_wait: int = BIG_FIRST


func _ready() -> void:
	super._ready()
	punch = 1.0
	tempo = 0.95
	ult_marks = [0.34]


func _choose_attack(dist: float) -> String:
	var id: String = super._choose_attack(dist)
	if id in ["", "ult"]:
		return id
	if _plain >= _big_wait and _since_ult >= 2 and not _ult_ready:
		return "big"
	return id


func _start_attack(id: String) -> void:
	super._start_attack(id)
	if id == "big":
		_plain = 0
		_big_wait = BIG_GAP
	elif id != "travel":
		_plain += 1


func _attack(id: String) -> void:
	if id == "big":
		_go_big()
	else:
		_finish(0.6)


## 压场招上场时本体摆什么样，子类改
func _big_pose() -> void:
	_strafe(move_speed * 0.8, 30.0)


func _go_big() -> void:
	_face(_pp())
	_big = BigMove.start(kind, self, _player, _bounds, src_prefix, (StageRun.boss_damage_mult() if StageRun.active else 1.0) * punch, zone_tint, phase == 2)
	if _big == null:
		_finish(0.4)
		return
	_big_pose()
	_big.over.connect(func(stun: float) -> void:
		_big = null
		_strafe_left = 0.0
		if _state == State.DEAD:
			return
		if stun > 0.0:
			_stun(stun, "……")
		else:
			_finish(1.0))


func _clear_hazards() -> void:
	super._clear_hazards()
	if is_instance_valid(_big):
		var b: BigMove = _big
		_big = null
		b.cancel()


func is_telegraphing_near(pos: Vector3) -> bool:
	return super.is_telegraphing_near(pos) or (is_instance_valid(_big) and _big.near(pos))


func _inside(p: Vector3, margin: float = 1.0) -> Vector3:
	return _ground(Vector3(clampf(p.x, _bounds.position.x + margin, _bounds.end.x - margin), 0.0, clampf(p.z, _bounds.position.y + margin, _bounds.end.y - margin)))


func _rand_spot(margin: float = 2.0) -> Vector3:
	var a: float = randf() * TAU
	return _inside(_pp() + Vector3(cos(a), 0, sin(a)) * randf_range(3.0, 9.0), margin)


## 贴图和立体版各用各的姿势名
func _act(sprite_pose: String, rig_pose: String) -> void:
	_set_pose(sprite_pose)
	if _rig != null:
		_rig.play(rig_pose)


## 被识破了：招全收掉，站着晕一会儿，随便打
func _stun(sec: float, line: String) -> void:
	_clear_hazards()
	_act("idle", "dizzy")
	_say(line, minf(sec, 2.4))
	SFX.play("item_popup", 2.0, 0.7)
	FX.add_trauma(0.25)
	FX.spawn_sparks(global_position + Vector3.UP * sprite_height, Vector3.UP, 18, Color("#ffe066"))
	_state = State.RECOVER
	_timer = sec


## 要反着来的招：第一次在屏幕上说清楚怎么办
func _hint(id: String, small: String, big: String) -> void:
	if _hinted.has(id):
		return
	_hinted[id] = true
	_banner(small, big)


func _shatter(at: Vector3) -> void:
	super._shatter(at)
	if _rig != null:
		_rig.visible = false
