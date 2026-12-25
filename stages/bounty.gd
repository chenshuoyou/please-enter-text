class_name Bounty
extends Node
## 悬赏：砸场的时候冒出来的小任务，限时，做成了给一张指定的塔罗加点，没做成不罚。
## 每半场一单。Boss 出来就停表，关底 Boss 登场就作废。

signal posted(data: Dictionary)
signal finished(ok: bool, data: Dictionary)

# 名字、说明、要做几个、限时、奖励点数
const KINDS := {
	"walls": ["拆墙竞速", "拆掉 %d 块墙板", 14, 24.0, 2],
	"break": ["打砸抢拍", "砸碎 %d 件东西", 16, 26.0, 2],
	"kills": ["清街", "打倒 %d 个警察", 5, 30.0, 2],
	"untouched": ["别挨打", "不挨打，砸碎 %d 件", 10, 45.0, 2],
	"boom": ["请吃烟花", "炸飞 %d 个警察", 3, 40.0, 2],
	"house": ["强拆令", "把插着旗的那栋楼拆塌", 1, 80.0, 3],
	"wanted": ["金牌警官", "打倒头顶有旗的警察", 1, 40.0, 3],
}

var data: Dictionary = {} # 正在进行的那一单；空 = 没有
var done_n: int = 0
var fail_n: int = 0

var _flow: StageFlow
var _wait: float = 7.0
var _left_in_half: int = 1
var _last_kind: String = ""
var _marker: Node3D = null
var _force: String = ""


func setup(flow: StageFlow) -> void:
	_flow = flow
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--bounty="):
			_force = a.trim_prefix("--bounty=")
			_wait = 1.0
	FX.item_broken.connect(func(_p: Vector3, _b: bool) -> void: _bump(["break", "untouched"]))
	FX.police_blasted.connect(func(_p: Node3D, _o: Vector3) -> void: _bump(["boom"]))
	flow._world.connect("wall_panel_broken", func(_p: Node, _pos: Vector3, _id: String) -> void: _bump(["walls"]))
	flow._director().police_killed.connect(_on_killed)
	(flow._world.call("get_building_lifecycle") as BuildingLifecycle).building_collapsed.connect(func(info: Dictionary) -> void:
		if data.get("kind") == "house" and String(info.get("id", info.get("building_id", ""))) == String(data["target_id"]):
			_bump(["house"]))
	flow._player.player_hurt.connect(func(_d: int, _s: Vector3, _p: bool) -> void:
		if data.get("kind") == "untouched":
			_finish(false))
	flow.phase_changed.connect(_on_phase)


func _on_phase(p: int) -> void:
	match p:
		StageFlow.Phase.SMASH:
			_left_in_half = Tuning.BOUNTY_PER_HALF
			if data.is_empty():
				_wait = maxf(_wait, 4.0) if _flow._mid_done else _wait
		StageFlow.Phase.FINAL_INTRO:
			if not data.is_empty():
				_finish(false)


func _physics_process(delta: float) -> void:
	if RunState.run_ended or _flow.phase != StageFlow.Phase.SMASH:
		return
	if data.is_empty():
		_wait -= delta
		if _wait <= 0.0 and _left_in_half > 0:
			_wait = 2.0
			post(_force if _force != "" else _roll())
		return
	data["left"] = float(data["left"]) - delta
	var foe: Variant = data.get("foe")
	if data["kind"] == "wanted" and (not is_instance_valid(foe) or (foe as Node).is_queued_for_deletion()):
		_finish(false)
		return
	if is_instance_valid(_marker):
		_marker.rotate_y(delta * 1.6)
		if is_instance_valid(foe):
			_marker.global_position = (foe as Node3D).global_position
	if float(data["left"]) <= 0.0:
		_finish(false)


func _roll() -> String:
	var pool: Array[String] = ["walls", "break", "untouched"]
	if _flow._director().get_active_police_count() >= 2:
		pool.append_array(["kills", "wanted"])
		if _flow._player.bomb_count >= 2:
			pool.append("boom")
	if _pick_house() != "" and _flow.score < _flow.quota * 0.3 or _flow._mid_done:
		pool.append("house")
	pool.erase(_last_kind)
	return pool.pick_random()


## 离主角最近、还完好的那栋楼
func _pick_house() -> String:
	var lc := _flow._world.call("get_building_lifecycle") as BuildingLifecycle
	var best: String = ""
	var bd: float = 1e9
	for id: String in lc._entry_order:
		var e: Dictionary = lc._entries[id]
		var d: float = (e["center"] as Vector3).distance_to(_flow._player.global_position)
		if int(e["state"]) == BuildingLifecycle.State.INTACT and d < bd:
			bd = d
			best = id
	return best


func post(kind: String) -> void:
	var k: Array = KINDS.get(kind, [])
	if k.is_empty():
		return
	var d: Dictionary = {"kind": kind, "name": k[0], "text": String(k[1]) % int(k[2]) if String(k[1]).contains("%d") else k[1], "n": 0, "need": int(k[2]),
		"left": float(k[3]), "sec": float(k[3]), "points": int(k[4]), "arcana": RunState.build.wanted_arcana(), "pos": null}
	if kind == "house":
		var id: String = _pick_house()
		if id == "":
			return
		var e: Dictionary = (_flow._world.call("get_building_lifecycle") as BuildingLifecycle)._entries[id]
		d["target_id"] = id
		d["pos"] = e["center"]
		_marker = _make_flag((e["center"] as Vector3) + Vector3(0.0, Tuning.WALL_HEIGHT + 0.4, 0.0), 2.0)
	elif kind == "wanted":
		var foe: Police = _pick_cop()
		if foe == null:
			return
		foe.max_hp = roundi(float(foe.max_hp) * Tuning.BOUNTY_WANTED_HP)
		foe.hp = foe.max_hp
		d["foe"] = foe
		_marker = _make_flag(foe.global_position, 0.75, true)
	data = d
	_last_kind = kind
	_left_in_half -= 1
	SFX.play("item_popup", 0.0)
	posted.emit(data)


func _pick_cop() -> Police:
	var best: Police = null
	var bd: float = 1e9
	for c: Police in _flow._director().get_active_police():
		if not is_instance_valid(c) or c.is_dead() or c.is_in_caught_pile():
			continue
		var dd: float = c.global_position.distance_to(_flow._player.global_position)
		if dd < bd:
			bd = dd
			best = c
	return best


## 目标在哪（给界面画箭头用）；没有目标的返回 null
func target_pos() -> Variant:
	if data.get("foe") != null and is_instance_valid(data["foe"]):
		return (data["foe"] as Node3D).global_position
	return data.get("pos")


func _on_killed(p: Police, _t: int, _pos: Vector3) -> void:
	if data.get("kind") == "wanted" and p == data.get("foe"):
		_bump(["wanted"])
	else:
		_bump(["kills"])


func _bump(kinds: Array) -> void:
	if data.is_empty() or not kinds.has(data["kind"]) or _flow.phase != StageFlow.Phase.SMASH:
		return
	data["n"] = int(data["n"]) + 1
	if int(data["n"]) >= int(data["need"]):
		_finish(true)


func _finish(ok: bool) -> void:
	var d: Dictionary = data
	data = {}
	_wait = Tuning.BOUNTY_GAP
	if is_instance_valid(_marker):
		_marker.queue_free()
	_marker = null
	if ok:
		done_n += 1
		SFX.play("card_gold", 0.0, 1.1)
		FX.add_trauma(0.25)
		RunState.build.grant_arcana(int(d["arcana"]), int(d["points"]))
	else:
		fail_n += 1
	finished.emit(ok, d)


## 一面小红旗：楼顶插大的，人头上顶小的（脚下再加一个金圈）
func _make_flag(at: Vector3, k: float, ring: bool = false) -> Node3D:
	var root := Node3D.new()
	_flow._world.add_child(root)
	root.global_position = at
	var h: float = 0.0 if not ring else 1.9
	_part(root, _cyl(0.05 * k, 1.7 * k), Vector3(0.0, h + 0.85 * k, 0.0), Color("#2a2024"))
	var flag := PrismMesh.new()
	flag.left_to_right = 0.5
	flag.size = Vector3(0.9 * k, 1.1 * k, 0.05)
	var f: MeshInstance3D = _part(root, flag, Vector3(0.55 * k, h + 1.32 * k, 0.0), Color("#e8323c"))
	f.rotation.z = -PI * 0.5
	if ring:
		var t := TorusMesh.new()
		t.inner_radius = 0.62
		t.outer_radius = 0.78
		_part(root, t, Vector3(0.0, 0.08, 0.0), Color("#ffc933"))
	return root


func _cyl(r: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 6
	return c


func _part(root: Node3D, mesh: Mesh, at: Vector3, col: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position = at
	m.material_override = ArcanaFX._flat_mat(col, 1.0)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(m)
	return m
