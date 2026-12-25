class_name HalfBoss
extends CraftBoss
## 对半哥：原创石头巨人校霸，什么都要跟你分一半。手艺是「掰开」：
## 走路掰成两半从你两边绕过去、在你背后合上；地掰开、辣条掰开、到最后把整块屏幕也掰开。
## 一阶段：重拳 / 掰地 / 掰辣条 / 分你一半 / 夹 / 发朋友圈；二阶段：真裂开了，两半各打各的，还会叫他爸。

const STONE := Color("#7fa3a0")
const CHILI := Color("#ff3b1f")
const ROCK: Array[Color] = [Color("#8fb0b4"), Color("#6f9298"), Color("#a9c4c2"), Color("#57777e")]
const MODEL := "res://boss/extra/art/half/model.glb"

const POSTS: Array[String] = [
	"有些人，走着走着就散了\n有些石头，坐着坐着就裂了",
	"没有人问我累不累\n只有人问我重不重",
	"今天也是没人跟我分零食的一天",
	"仅自己可见：我其实很软",
]
const DAD_LINES: Array[String] = ["谁欺负我儿子！", "让开！没刹车！", "作业写完了吗！"]

var twin: HalfTwin
var _apart: bool = false
var _mode: String = "join" # 另一半在干嘛：join 回来合上 / beside 跟在旁边 / free 招式自己管
var _arc: Dictionary = {}
var _hurt_ms: int = 0
var _hurt_who: Node = null
var _dust: float = 0.0


func _init() -> void:
	kind = "对半哥"
	src_prefix = "half"
	art_dir = "res://boss/extra/art/half"
	sprite_height = 4.1
	hit_radius = 1.4
	move_speed = 3.3
	keep_dist = 3.0
	think_min = 0.55
	think_max = 0.9
	zone_tint = Color("#ff2f4a")
	ult_name = "对半，再对半"
	ult_sub = "站到没被分走的那一半"


func _on_intro() -> void:
	SFX.play("card_slot_full", 2.0)
	_after(0.55, func() -> void:
		_say("你的，分我一半", 2.6))
	_timer = 1.8


func _on_phase2() -> void:
	_drop_twin()
	_act("split", "tear")
	_say("气得我裂开了！", 1.8, CHILI)
	_after(0.74, func() -> void:
		_detach()
		_mode = "beside"
		TearFx.screen(self, global_position + Vector3.UP * 2.0, Vector3.UP, 0.05, 0.6)
		SFX.play("wall_concrete_break", 4.0))


# ============ 掰开和合上 ============
func _facing() -> Vector3:
	return _dir_to(_pp())


## 另一半站的位置：本体留左半边，它在右边
func _beside(gap: float) -> Vector3:
	var f: Vector3 = _facing()
	return _ground(global_position + Vector3(-f.z, 0, f.x) * gap)


func _detach() -> void:
	if _apart:
		return
	if not is_instance_valid(twin):
		twin = HalfTwin.new()
		get_parent().add_child(twin)
		twin.setup(self, load(MODEL) as PackedScene if _rig != null else null, _art_sprite("split", sprite_height))
	_apart = true
	_mode = "free"
	if _rig != null:
		_rig.set_param("cut", 1.0)
	twin.show_at(_beside(0.25), _rig.yaw if _rig != null else 0.0)
	SFX.play("wall_concrete_break", 1.0, 1.15)
	ChunkBurst.burst(get_parent() as Node3D, global_position + Vector3.UP * 1.6, 16, ROCK, 0.34, 5.0, 6.0, 0.4, 0.8)
	FX.add_trauma(0.18)


func _rejoin() -> void:
	_mode = "beside" if phase == 2 else "join"


func _drop_twin() -> void:
	_apart = false
	_mode = "join"
	if is_instance_valid(twin):
		twin.hide_()
	if _rig != null:
		_rig.set_param("cut", 0.0)


func _merge() -> void:
	_drop_twin()
	SFX.play("sledge_slam", -4.0, 1.3)
	FX.spawn_dust(global_position + Vector3.UP * 1.2, Vector3.UP, 8, Palette.RUBBLE_DUST, Vector3(0.3, 1.0, 0.3))
	_squash = 0.6


func _both(sprite_pose: String, rig_pose: String) -> void:
	_act(sprite_pose, rig_pose)
	if _apart:
		twin.play(rig_pose)


## 打到哪一半都算；同一下打中两半只算一次
func twin_hit(who: Node3D, amount: int, hit_dir: Vector3, hit_pos: Vector3, label: String, heavy: bool) -> bool:
	_hurt_at = who
	var ok: bool = _hurt(who, amount, hit_dir, hit_pos, label, heavy)
	_hurt_at = null
	return ok


func take_damage(amount: int, hit_dir: Vector3, hit_pos: Vector3, source_label: String = "", is_heavy: bool = false) -> bool:
	return _hurt(self, amount, hit_dir, hit_pos, source_label, is_heavy)


func _hurt(who: Node, amount: int, hit_dir: Vector3, hit_pos: Vector3, label: String, heavy: bool) -> bool:
	var now: int = Time.get_ticks_msec()
	if _apart and _hurt_who != null and _hurt_who != who and now - _hurt_ms < 90:
		return false
	var ok: bool = super.take_damage(amount, hit_dir, hit_pos, label, heavy)
	if ok:
		_hurt_ms = now
		_hurt_who = who
	return ok


func _on_tick(delta: float) -> void:
	if not _arc.is_empty():
		_step_arc(delta)
	if not _apart:
		return
	match _mode:
		"beside":
			twin.global_position = twin.global_position.lerp(_beside(1.5), 1.0 - exp(-7.0 * delta))
			if _state != State.ATTACK and _rig != null and twin.rig.pose != _rig.pose:
				twin.play(_rig.pose)
		"join":
			var to: Vector3 = _beside(0.0)
			twin.global_position = twin.global_position.lerp(to, 1.0 - exp(-16.0 * delta))
			if _flat_dist(twin.global_position, to) < 0.35:
				_merge()
				return
	var ov: ShaderMaterial = _sprite.material_overlay as ShaderMaterial
	twin.tick(delta, _pp(), ov.get_shader_parameter("col") as Color if ov != null else Color(1, 1, 1, 0), _see_through)


func _move_pose() -> String:
	return "hop" if _apart else "run"


## 换位：咔地掰成两半，一人走一边绕过你，在你背后合上
func _travel(to: Vector3) -> void:
	_detach()
	_mode = "free"
	_both("split", "hop")
	var line: Vector3 = _dir_to(to)
	var side := Vector3(-line.z, 0, line.x)
	var mid: Vector3 = (global_position + to) * 0.5
	var wide: float = clampf(_flat_dist(global_position, to) * 0.75, 4.5, 8.0)
	_arc = {"t": 0.0, "dur": 0.68, "a": global_position, "b": twin.global_position, "ca": mid - side * wide, "cb": mid + side * wide, "to": to}


func _step_arc(delta: float) -> void:
	var m: Dictionary = _arc
	m["t"] = float(m["t"]) + delta
	var k: float = clampf(float(m["t"]) / float(m["dur"]), 0.0, 1.0)
	var e: float = k * k * (3.0 - 2.0 * k)
	var to: Vector3 = m["to"]
	global_position = _inside((m["a"] as Vector3).lerp(m["ca"], e).lerp((m["ca"] as Vector3).lerp(to, e), e), 1.0)
	twin.global_position = _inside((m["b"] as Vector3).lerp(m["cb"], e).lerp((m["cb"] as Vector3).lerp(to, e), e), 1.0)
	_air = absf(sin(k * PI * 3.0)) * 0.9 # 单脚蹦三下
	twin.air = _air
	_dust -= delta
	if _dust <= 0.0:
		_dust = 0.09
		for p: Vector3 in [global_position, twin.global_position]:
			FX.spawn_dust(p + Vector3.UP * 0.15, Vector3.UP, 4, Palette.RUBBLE_DUST, Vector3(0.4, 0.1, 0.4))
	if k >= 1.0:
		_arc = {}
		_air = 0.0
		twin.air = 0.0
		FX.add_trauma(0.15)
		_rejoin()
		_arrive()


func _clear_hazards() -> void:
	super._clear_hazards()
	_arc = {}
	if _apart:
		_rejoin()


func _exit_tree() -> void:
	super._exit_tree()
	if is_instance_valid(twin):
		twin.queue_free()


# ============ 压场招「四分八」：本体藏起来，八个小的替它上场 ============
var _away: bool = false


func _big_pose() -> void:
	pass


func set_away(on: bool) -> void:
	_away = on
	if on:
		_drop_twin()
	_pivot.visible = not on
	_shadow.visible = not on
	collision_layer = 0 if on else 128


func away_hit(amount: int, hit_dir: Vector3, at: Vector3) -> void:
	global_position = Vector3(at.x, global_position.y, at.z)
	_away = false
	take_damage(amount, hit_dir, at + Vector3.UP * 1.2, "", false)
	_away = _state != State.DEAD and is_instance_valid(_big)


func is_invulnerable() -> bool:
	return _away or super.is_invulnerable()


func _shatter(at: Vector3) -> void:
	super._shatter(at)
	ChunkBurst.burst(get_parent() as Node3D, at + Vector3.UP * 1.2, 34, ROCK, 0.75, 9.0, 11.0, 1.0, 1.5)
	if is_instance_valid(twin) and twin.shown:
		ChunkBurst.burst(get_parent() as Node3D, twin.global_position + Vector3.UP * 1.2, 24, ROCK, 0.6, 8.0, 10.0, 0.8, 1.4)
		twin.hide_()


# ============ 出招 ============
func _choose(dist: float) -> String:
	if phase == 1:
		if dist < 5.0:
			return _pick({"slam": 1.2, "chop": 1.0, "whip": 0.8, "offer": 0.9, "split": 0.6})
		return _pick({"whip": 1.1, "emo": 0.7, "chop": 0.8, "split": 1.0, "offer": 0.9})
	if dist < 5.0:
		return _pick({"split": 1.1, "slam": 1.1, "chop": 1.0, "offer": 0.8, "dad": 0.6})
	return _pick({"dad": 1.0, "split": 1.2, "whip": 1.0, "offer": 0.7, "emo": 0.6})


func _attack(id: String) -> void:
	match id:
		"slam": _slam()
		"whip": _whip()
		"chop": _chop()
		"offer": _offer()
		"split": _clap(2 if phase == 2 else 1, _facing().rotated(Vector3.UP, PI * 0.5))
		"emo": _emo()
		"dad": _dad()
		_: super._attack(id)


# --- 重拳：砸一个圈，裂缝往外窜；裂开以后另一半跳到你背后补第二拳 ---
func _slam() -> void:
	_both("slam", "slam")
	_face(_pp())
	SFX.play("enemy_windup", 1.0, 0.8)
	_box_in(3, 9)
	var dir: Vector3 = _facing()
	var at: Vector3 = _ground(global_position + dir * minf(_dist(_pp()), 3.4))
	_zone(Shape.CIRCLE, at, Vector3.FORWARD, {"radius": 3.0}, 0.85, 20, "slam", func(_l: bool) -> void:
		_boom(at, 3.0)
		for i: int in range(3):
			var d: Vector3 = dir.rotated(Vector3.UP, (float(i) - 1.0) * 0.60)
			_zone(Shape.RECT, at + d * 1.6, d, {"width": 0.95, "length": 6.0}, 0.65, 10, "crack", func(_l2: bool) -> void:
				RockRise.row(get_parent() as Node3D, at + d * 1.8, d, 5.4, 5, ROCK, 1.0, 0.12)
				FX.add_trauma(0.10)))
	if phase == 1:
		_after(1.7, func() -> void: _finish(1.1))
		return
	_after(0.55, func() -> void:
		_mode = "free"
		var spot: Vector3 = _inside(_pp() + _dir_to(_pp()) * 2.6, 1.5)
		twin.play("slam")
		twin.go(spot, 0.45, 3.4, func() -> void:
			var c: Vector3 = _inside(spot.lerp(_pp(), 0.7), 1.0)
			_zone(Shape.CIRCLE, c, Vector3.FORWARD, {"radius": 3.0}, 0.75, 18, "slam", func(_l: bool) -> void: _boom(c, 3.0))))
	_after(2.2, func() -> void:
		_rejoin()
		_finish(1.2))


func _boom(at: Vector3, r: float) -> void:
	_impact(at, r + 0.3, 0.5)
	SFX.play("wall_concrete_break", 1.0)
	ChunkBurst.slabs(get_parent() as Node3D, at, r * 0.92, ROCK, 0.9, 0.5)
	ChunkBurst.burst(get_parent() as Node3D, at, 12, ROCK, 0.40, 5.0, 8.0, 0.8, 0.9)


# --- 掰地：两手抠进地里往两边掰，这一半归他，那一半也归他 ---
func _chop() -> void:
	_both("chop", "rip")
	_face(_pp())
	SFX.play("enemy_windup", 2.0, 0.8)
	var side: Vector3 = _facing()
	var at: Vector3 = global_position
	_say("这一半，归我", 1.0, CHILI)
	_extras.append(TearFx.fissure(get_parent() as Node3D, at, side.rotated(Vector3.UP, PI * 0.5), 15.0, 1.1, 0.95, 1.4))
	_zone(Shape.CONE, at, side, {"radius": 7.5, "half_angle": PI * 0.5}, 1.1, 20, "chop", func(_l: bool) -> void:
		_half_blast(at, side)
		TearFx.screen(self, at, side.rotated(Vector3.UP, PI * 0.5), 0.02, 0.35)
		_both("chop", "chop")
		var again: bool = phase == 2 and randf() < 0.35 # 裂开以后学坏了，有时还打同一半
		var d: Vector3 = side if again else -side
		_say("不对，还是这一半！" if again else "那一半，也归我", 1.0, CHILI)
		_zone(Shape.CONE, at, d, {"radius": 7.5, "half_angle": PI * 0.5}, 0.95, 20, "chop", func(_l2: bool) -> void:
			_half_blast(at, d)
			_finish(1.25)))


func _half_blast(at: Vector3, side: Vector3) -> void:
	SFX.play("sledge_slam", 2.0)
	SFX.play("wall_concrete_break", 0.0)
	FX.add_trauma(0.4)
	RockRise.fan(get_parent() as Node3D, at, side, PI * 0.47, 1.8, 7.2, 24, ROCK, 1.9)
	_smash_props(at + side * 3.6, 3.2)


# --- 掰辣条：先抽一条直的，再掰成两根从两边夹着抽，中间那条缝是空的 ---
func _whip() -> void:
	_both("whip", "whip")
	_face(_pp())
	_say("吃我一根辣条！", 1.0, CHILI)
	SFX.play("enemy_windup")
	var from: Vector3 = global_position
	var dir: Vector3 = _facing()
	var side := Vector3(-dir.z, 0, dir.x)
	_zone(Shape.RECT, from, dir, {"width": 1.7, "length": 10.0}, 0.70, 12, "whip", func(_l: bool) -> void:
		_whip_mesh(from, dir, 10.0)
		dir = _facing()
		side = Vector3(-dir.z, 0, dir.x)
		_say("掰成两根！", 0.9, CHILI)
		for s: float in [-1.0, 1.0]:
			var d: Vector3 = dir.rotated(Vector3.UP, -0.12 * s)
			_zone(Shape.RECT, from + side * 1.75 * s, d, {"width": 1.8, "length": 10.0}, 0.70, 12, "whip", func(_l2: bool) -> void:
				_whip_mesh(from + side * 1.75 * s, d, 10.0)))
	if phase == 1:
		_after(1.6, func() -> void: _finish(1.2))
		return
	_after(1.42, func() -> void: # 躲中间的人，再吃一根粗的
		_zone(Shape.RECT, from, dir, {"width": 2.6, "length": 10.0}, 0.70, 14, "whip", func(_l: bool) -> void:
			_whip_mesh(from, dir, 10.0, 1.8)
			_finish(1.3)))


func _whip_mesh(from: Vector3, dir: Vector3, len: float, fat: float = 1.0) -> void:
	SFX.play("fish_slap", 1.0)
	FX.add_trauma(0.2)
	_smash_props(from + dir * 6.0, 2.0)
	var side := Vector3(-dir.z, 0.0, dir.x)
	var pts: Array[Vector3] = []
	for i: int in range(29):
		var t: float = i / 28.0
		pts.append(dir * len * t + side * sin(t * TAU * 1.5) * 0.35 + Vector3.UP * (1.7 * (1.0 - t) * (1.0 - t) + 0.20))
	var im := ImmediateMesh.new()
	# 辣条是一根方棍子：四个面，亮面橙、暗面红褐
	for f: Array in [[0.0, Color("#ff7a2e")], [PI * 0.5, Color("#c92a12")], [PI, Color("#8f1a0c")], [PI * 1.5, Color("#e8481c")]]:
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i: int in range(29):
			var r: float = lerpf(0.30, 0.15, i / 28.0) * fat
			for q: float in [-PI * 0.25, PI * 0.25]:
				var a: float = float(f[0]) + PI * 0.5 + q + i * 0.10 # 拧着劲
				im.surface_set_color(f[1])
				im.surface_add_vertex(pts[i] + side * cos(a) * r + Vector3.UP * sin(a) * r)
		im.surface_end()
	var mi := MeshInstance3D.new()
	mi.mesh = im
	var m: StandardMaterial3D = TearFx._paint(5)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(mi)
	mi.global_position = from
	var tw: Tween = mi.create_tween()
	tw.tween_interval(0.16)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.18)
	tw.tween_callback(mi.queue_free)
	ChunkBurst.burst(get_parent() as Node3D, from + dir * len * 0.92, 7, [Color("#ff7a2e"), Color("#c92a12")], 0.22, 3.5, 5.0, 0.4, 0.6)


# --- 分你一半：把你脚下的地分成两半，「给你」的那半是坑；站到「归我」那半，他自己先傻眼 ---
func _offer() -> void:
	_both("idle", "offer")
	_face(_pp())
	_hint("offer", "他说「给你」的那半", "别要！站到「归我」")
	_say("来，分你一半", 1.4)
	SFX.play("item_popup", 2.0, 0.9)
	var at: Vector3 = _ground(_pp())
	var d: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, randf_range(-0.5, 0.5)) * (1.0 if randf() < 0.5 else -1.0)
	var r: float = 6.0
	var board: Node3D = TearFx.deal(get_parent() as Node3D, at, d, r, "给你", "归我", Color("#8be06a"), Color("#ff5a4a"))
	_extras.append(board)
	_extras.append(TearFx.fissure(get_parent() as Node3D, at, d.rotated(Vector3.UP, PI * 0.5), r * 2.0, 0.7, 1.9, 0.5))
	_after(1.35, func() -> void:
		_zone(Shape.CONE, at, d, {"radius": r, "half_angle": PI * 0.5}, 0.70, 22, "offer", func(landed: bool) -> void:
			_half_blast(at, d)
			if is_instance_valid(board):
				_extras.erase(board)
				board.queue_free()
			var v := Vector3(_pp().x - at.x, 0, _pp().z - at.z)
			if landed:
				_say("傻了吧，都是我的", 1.4)
				_finish(0.9)
			elif v.length() < r + 0.4 and v.dot(d) < 0.0:
				_stun(2.4, "你怎么站我这半？！")
			else:
				_say("……不要算了", 1.2)
				_finish(1.0)))


# --- 夹：两半跳到你左右，对着撞过来；裂开以后换个方向再夹一次 ---
func _clap(left: int, axis: Vector3) -> void:
	_detach()
	_mode = "free"
	if left == (2 if phase == 2 else 1):
		_say("左右为难吧！", 1.2, CHILI)
	_both("split", "hop")
	var c: Vector3 = _inside(_pp(), 2.0)
	var a: Vector3 = _inside(c + axis * 6.2, 1.0)
	var b: Vector3 = _inside(c - axis * 6.2, 1.0)
	twin.go(b, 0.32, 1.8)
	_move_to(a, 0.32, 1.8, func() -> void:
		FX.add_trauma(0.15)
		_both("split", "clap")
		var dir := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
		var len: float = _flat_dist(a, b)
		_zone(Shape.RECT, a, dir, {"width": 3.0, "length": len}, 0.80, 18, "split", func(_l: bool) -> void:
			var m: Vector3 = a.lerp(b, 0.5)
			twin.go(m + dir * 0.7, 0.10, 0.0)
			_move_to(m - dir * 0.7, 0.10, 0.0, func() -> void:
				_boom(m, 2.4)
				TearFx.screen(self, m, dir.rotated(Vector3.UP, PI * 0.5), 0.022, 0.35)
				if left > 1:
					_after(0.18, func() -> void: _clap(left - 1, axis.rotated(Vector3.UP, PI * 0.5)))
				else:
					_rejoin()
					_finish(1.4))))


# --- 发朋友圈：蹲下看手机，石头眼泪往下砸；这段时间他不动，过去打 ---
func _emo() -> void:
	_both("emo", "emo")
	_say(POSTS.pick_random(), 2.8, Color("#bfe6ff"))
	SFX.play("item_popup", 1.0, 0.8)
	var n: int = 8 if phase == 2 else 6
	for i: int in range(n):
		_after(0.35 + 0.24 * i, func() -> void:
			var aim: Vector3 = _pp()
			if i % 2 == 1:
				aim += Vector3(randf_range(-3.4, 3.4), 0.0, randf_range(-2.8, 2.8))
			var at: Vector3 = _inside(aim, 1.0)
			var tear: MeshInstance3D = _ball_mesh(0.5, Color("#6fc4ff"))
			tear.material_override = ChunkBurst.toon(0.0, 2.0, Color("#6fc4ff"))
			tear.scale = Vector3(0.8, 1.5, 0.8)
			_proj(tear, at + Vector3(0.0, 11.0, 0.0), {"vel": Vector3.DOWN * 12.0, "life": 0.88})
			_zone(Shape.CIRCLE, at, Vector3.FORWARD, {"radius": 1.5, "tint": Color("#3f9dff")}, 0.9, 10, "tear", func(_l: bool) -> void:
				_impact(at, 1.5, 0.12, false)
				ChunkBurst.burst(get_parent() as Node3D, at, 6, [Color("#6fc4ff"), Color("#cdeeff")], 0.24, 3.5, 5.0, 0.3, 0.6)
				_pool(at, 0.9, 2.4, Color(0.35, 0.68, 1.0, 0.55), 1, "puddle", 0.6)))
	_after(0.35 + 0.24 * n + 0.9, func() -> void: _finish(1.0))


# --- 叫爸：他爸开拖拉机横着冲三趟，车道先画出来 ---
func _dad() -> void:
	_both("emo", "emo")
	_say("爸！有人打我！", 1.5, Color("#bfe6ff"))
	SFX.play("siren", -4.0, 0.7)
	for i: int in range(3):
		_after(0.5 + 0.8 * i, func() -> void:
			var left: bool = i % 2 == 0
			var from: Vector3 = _ground(Vector3(_pp().x + (-11.0 if left else 11.0), 0.0, _pp().z))
			var dir := Vector3.RIGHT if left else Vector3.LEFT
			_zone(Shape.RECT, from, dir, {"width": 2.6, "length": 22.0}, 0.95, 0, "tractor", func(_l: bool) -> void:
				_send_tractor(from, dir, DAD_LINES[i % DAD_LINES.size()])))
	_after(0.5 + 0.8 * 2 + 2.0, func() -> void: _finish(0.9))


func _send_tractor(from: Vector3, dir: Vector3, cry_text: String) -> void:
	var root := Node3D.new()
	if _rig != null:
		var body: Node3D = OldMoves.tractor()
		body.rotation.y = atan2(dir.x, dir.z)
		body.scale = Vector3.ONE * 1.15
		root.add_child(body)
	else:
		var sp: Sprite3D = _art_sprite("tractor", 3.4)
		sp.flip_h = dir.x < 0.0
		root.add_child(sp)
	var cry: Label3D = _label(cry_text, CREAM, INK, 60, 0.0105)
	cry.position.y = 4.1
	root.add_child(cry)
	SFX.play("moto_rev", 2.0, 0.7)
	_proj(root, from, {"vel": dir * 24.0, "radius": 1.3, "dmg": 18, "key": "tractor", "life": 0.92, "ghost": true, "puff": 0.0,
		"steer": func(p: Dictionary, d: float) -> void:
			(p["node"] as Node3D).position.y += sin(float(p["t"]) * 60.0) * 0.05 # 颠
			p["puff"] = float(p["puff"]) - d
			if float(p["puff"]) <= 0.0:
				p["puff"] = 0.08
				var here: Vector3 = (p["node"] as Node3D).global_position
				FX.spawn_dust(here + Vector3.UP * 0.2, -dir, 5, Palette.RUBBLE_DUST, Vector3(0.5, 0.1, 0.8))
				_smash_props(here, 1.6)})


# ============ 大招：对半，再对半 ============
## 一整圈地分走一半；剩下的再分走一半；再分走一半。留给你的那一份总在上一份里面
func _ultimate() -> void:
	_detach()
	_mode = "beside"
	_cut(0, atan2(_facing().x, _facing().z), PI * 0.5)


func _cut(i: int, ang: float, half: float) -> void:
	_both("slam", "slam")
	_say(["一半归我", "剩下的，再一半", "再来一半！"][i], 1.0, CHILI)
	SFX.play("enemy_windup", 2.0, 0.75 + 0.12 * i)
	var at: Vector3 = global_position
	var keep := Vector3(sin(ang), 0, cos(ang))
	var sec: float = [1.35, 1.10, 1.10][i]
	for s: float in [-1.0, 1.0]: # 两道缝，框出留给你的那一份
		var e: Vector3 = keep.rotated(Vector3.UP, half * s)
		_extras.append(TearFx.fissure(get_parent() as Node3D, at + e * 7.5, e, 15.0, 0.9, sec - 0.1, 0.4))
	_zone(Shape.CONE, at, -keep, {"radius": 15.0, "half_angle": PI - half}, sec, 24, "ult", func(_l: bool) -> void:
		RockRise.fan(get_parent() as Node3D, at, -keep, (PI - half) * 0.96, 2.4, 12.0, 46, ROCK, 2.5, 0.35)
		SFX.play("wall_concrete_break", 3.0, 0.9)
		SFX.play("sledge_slam", 3.0, 0.8)
		FX.add_trauma(0.55)
		TearFx.screen(self, at, keep.rotated(Vector3.UP, half), 0.030 + 0.012 * i, 0.5)
		if i < 2:
			var side: float = 1.0 if randf() < 0.5 else -1.0
			_after(0.12, func() -> void: _cut(i + 1, ang + side * half * 0.5, half * 0.5))
		else:
			_after(0.2, func() -> void: _stun(2.4, "……分没了")))
