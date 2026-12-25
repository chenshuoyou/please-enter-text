class_name DaxiaBoss
extends CraftBoss
## 浣大侠：原创江湖刀客浣熊，斗笠蓑衣，刀拿在尾巴上，边打边讲人生道理。手艺是「刀光写字」：
## 走位是轻功，原地留一滩墨和一个垃圾桶；一刀一笔在地上写大字，收刀那一下所有笔画一起炸开。
## 一阶段：拔刀斩 / 一字一刀 / 语录 / 泼酒 / 让你先出手；二阶段：写两个字、墨影三连斩、斗笠回旋，酒会着火。

const BLADE := Color("#d8f4ff")
const WINE := Color(0.62, 0.42, 0.16, 0.6)
const MODEL := "res://boss/extra/art/daxia/model.glb"

## 每条拆成一圈字飞出去，标点不飞
const QUOTES: Array[String] = [
	"刀可以慢，饭不能凉",
	"路走窄了，就把墙拆了",
	"人这一辈子，先把班下了",
	"江湖很大，我只占一个垃圾桶",
	"出刀之前，先想想房租",
	"朋友多了路好走，外卖多了要凑单",
	"你看我狠，其实我困",
	"真正的高手，都在等周五",
]
## 字帖：每一笔 [起点 x z, 终点 x z, 收尖?]，格子是 -1~1，z 往下是靠近镜头
const GLYPH: Dictionary = {
	"人": [[0.05, -1.0, -0.90, 1.0, 1], [-0.05, -0.30, 0.95, 1.0, 1]],
	"大": [[-0.95, -0.30, 0.95, -0.38, 0], [0.05, -1.0, -0.85, 1.0, 1], [0.05, -0.20, 0.95, 1.0, 1]],
	"十": [[-1.0, -0.12, 1.0, -0.18, 0], [0.0, -1.0, 0.0, 1.05, 0]],
	"土": [[-0.62, -0.28, 0.62, -0.32, 0], [0.0, -0.95, 0.0, 0.82, 0], [-1.0, 0.85, 1.0, 0.82, 0]],
	"木": [[-0.95, -0.38, 0.95, -0.42, 0], [0.0, -1.0, 0.0, 1.05, 0], [-0.05, -0.30, -0.95, 0.72, 1], [0.05, -0.30, 0.95, 0.72, 1]],
	"王": [[-0.80, -0.85, 0.80, -0.88, 0], [-0.68, 0.0, 0.68, -0.03, 0], [0.0, -0.80, 0.0, 0.82, 0], [-1.0, 0.88, 1.0, 0.85, 0]],
}
const WORDS_1: Array[String] = ["人", "大", "十", "土"]
const WORDS_2: Array[String] = ["土木", "大王", "大人", "人王"]

var _quote_i: int = 0
var _waiting: float = 0.0
var _shades: Array[Dictionary] = [] # 墨影 {rig 或 sprite, at, dir, left}


func _init() -> void:
	kind = "浣大侠"
	src_prefix = "daxia"
	art_dir = "res://boss/extra/art/daxia"
	sprite_height = 2.7
	hit_radius = 0.95
	move_speed = 4.8
	keep_dist = 3.4
	think_min = 0.45
	think_max = 0.8
	zone_tint = Color("#2f6bff")
	ult_name = "墨染江湖"
	ult_sub = "站到留白里"
	_quote_i = randi() % QUOTES.size()


func _on_intro() -> void:
	SFX.play("card_slot_full", 2.0)
	_after(0.55, func() -> void:
		_act("talk", "talk")
		InkFx.blot(_layer(), global_position, 3.2)
		_say("江湖路远，先收过路费", 2.6))
	_timer = 1.8


func _on_phase2() -> void:
	_act("draw", "rage")
	_say("道理讲完了，该讲刀了", 1.8, BLADE)
	SFX.play("katana_slash", 2.0)
	InkFx.wash(self, 0.25, 0.5)
	InkFx.blot(_layer(), global_position, 5.0, 2.0)
	InkFx.drops(_layer(), global_position + Vector3.UP, 22, 8.0)


func _big_pose() -> void:
	_act("idle", "wait")


func _layer() -> Node3D:
	return get_parent() as Node3D


func _choose(dist: float) -> String:
	if phase == 1:
		if dist < 4.5:
			return _pick({"wine": 1.0, "draw": 0.9, "quote": 0.7, "wait": 0.9, "write": 0.8})
		return _pick({"draw": 1.0, "write": 1.3, "quote": 0.7, "wait": 0.5})
	if dist < 4.5:
		return _pick({"clones": 1.1, "wine": 0.9, "hat": 0.7, "wait": 0.8, "write": 0.9, "quote": 0.5})
	return _pick({"clones": 1.1, "hat": 1.0, "write": 1.3, "draw": 0.8, "quote": 0.5})


func _attack(id: String) -> void:
	match id:
		"draw": _draw(3 if phase == 2 else 1)
		"write": _write(WORDS_2.pick_random() if phase == 2 else WORDS_1.pick_random(), 0)
		"quote": _quote()
		"wine": _wine()
		"wait": _wait_you()
		"clones": _clones()
		"hat": _hat()
		_: super._attack(id)


# ============ 走位：轻功。原地剩一滩墨和一个垃圾桶 ============
func _travel(to: Vector3) -> void:
	_act("run", "leap")
	SFX.play("bomb_jump_whoosh", 0.0, 1.4)
	InkFx.blot(_layer(), global_position, 1.5, 0.9)
	var can: Node3D = InkFx.trash_can()
	_layer().add_child(can)
	can.global_position = _ground(global_position)
	_extras.append(can)
	can.scale = Vector3(1.3, 0.5, 1.3)
	var tw: Tween = can.create_tween()
	tw.tween_property(can, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.7)
	tw.tween_callback(func() -> void:
		FX.spawn_smoke(can.global_position + Vector3.UP * 0.7, 5)
		_extras.erase(can)
		can.queue_free())
	_move_to(to, 0.46, 3.2, func() -> void:
		InkFx.blot(_layer(), global_position, 1.1, 0.6)
		InkFx.drops(_layer(), global_position, 8, 4.0)
		_arrive())


# ============ 刀 ============
## 沿着一条线闪过去，留一道墨色刀光
func _cut(from: Vector3, dir: Vector3, len: float, on_done: Callable) -> void:
	SFX.play("katana_slash", 1.0)
	FX.trigger_hitstop(0.03)
	FX.add_trauma(0.22)
	InkFx.slash(_layer(), from, dir, len, 1.5)
	InkFx.drops(_layer(), from + dir * len + Vector3.UP * 0.6, 8, 4.0, dir * 5.0)
	for k: int in range(4):
		_smash_props(from + dir * len * (0.15 + 0.24 * k), 1.1)
	if on_done.is_valid():
		_move_to(from + dir * len, 0.09, 0.0, on_done)


# --- 拔刀斩：一条细长线，人从线头闪到线尾 ---
func _draw(left: int) -> void:
	_act("draw", "draw")
	_face(_pp())
	var dir: Vector3 = _dir_to(_pp())
	SFX.play("enemy_windup")
	_zone(Shape.RECT, global_position, dir, {"width": 1.5, "length": 10.0}, 0.72 if left == 1 else 0.62, 14, "draw", func(_l: bool) -> void:
		_cut(global_position, dir, 10.0, func() -> void:
			if left > 1:
				_after(0.1, func() -> void: _draw(left - 1))
			else:
				_act("idle", "sheathe")
				_finish(0.95)))


# --- 一字一刀：一笔一闪，在你脚下写个大字；收刀的时候所有笔画一起炸，站到没写到的空白里 ---
func _write(word: String, i: int) -> void:
	_act("run", "write")
	var glyph: Array = GLYPH[word[i]]
	var c: Vector3 = _inside(_pp(), 5.0)
	var r: float = 4.9
	if i == 0:
		_say("看好了，这一刀叫……", 1.1)
	var marks: Array[MeshInstance3D] = []
	var lines: Array = []
	var t: float = 0.12
	for s: Array in glyph:
		var a: Vector3 = _ground(c + Vector3(s[0], 0, s[1]) * r)
		var b: Vector3 = _ground(c + Vector3(s[2], 0, s[3]) * r)
		var d: Vector3 = Vector3(b.x - a.x, 0, b.z - a.z)
		var len: float = d.length()
		d = d.normalized()
		lines.append([a, d, len])
		_after(t, func() -> void:
			_move_to(a, 0.07, 0.5, func() -> void:
				SFX.play("chair_throw", -2.0, 1.5)
				var m: MeshInstance3D = InkFx.stroke(_layer(), a, d, len, 1.5, 0.12, float(s[4]))
				marks.append(m)
				_extras.append(m)
				_move_to(b, 0.12, 0.0, Callable())))
		t += 0.24
	_after(t, func() -> void:
		_act("idle", "sheathe")
		_say(word.substr(0, i + 1), 1.4, BLADE)
		SFX.play("enemy_windup", 1.0, 1.2)
		for k: int in range(lines.size()):
			var q: Array = lines[k]
			var last: bool = k == lines.size() - 1
			_zone(Shape.RECT, q[0], q[1], {"width": 1.45, "length": q[2]}, 0.85, 16, "write", func(_l: bool) -> void:
				_smash_props((q[0] as Vector3) + (q[1] as Vector3) * float(q[2]) * 0.5, 2.0)
				InkFx.drops(_layer(), (q[0] as Vector3) + (q[1] as Vector3) * float(q[2]) * 0.5, 7, 6.0)
				if last:
					_word_boom(marks, word, i)))


func _word_boom(marks: Array[MeshInstance3D], word: String, i: int) -> void:
	SFX.play("katana_slash", 3.0, 0.8)
	SFX.play("sledge_slam", 1.0)
	FX.trigger_hitstop(0.06)
	FX.add_trauma(0.45)
	InkFx.wash(self, 0.09, 0.26)
	for m: MeshInstance3D in marks:
		_extras.erase(m)
		InkFx.detonate(m)
	if i + 1 < word.length():
		_after(0.15, func() -> void: _write(word, i + 1))
	else:
		_finish(1.3)


# --- 让你先出手：闭眼站两秒。这时候挥棒打他就挨一记快刀；忍住不动手，他自己先站不稳 ---
func _wait_you() -> void:
	_act("talk", "wait")
	_hint("wait", "他闭着眼等你出手", "先别打他！")
	_say("让你先出手", 1.8)
	SFX.play("item_popup", 0.0, 0.7)
	InkFx.blot(_layer(), global_position, 2.0, 1.8)
	_waiting = 2.0


func _tick_wait(delta: float) -> void:
	if _waiting <= 0.0:
		return
	_waiting -= delta
	if _waiting <= 0.0:
		_stun(2.4, "……你怎么不动手？")


func _counter() -> void:
	_waiting = 0.0
	_act("draw", "draw")
	_say("你急了。", 1.0, BLADE)
	SFX.play("katana_slash", 2.0, 1.4)
	InkFx.wash(self, 0.04, 0.16)
	var dir: Vector3 = _dir_to(_pp())
	var from: Vector3 = global_position
	_zone(Shape.CONE, from, dir, {"radius": 5.6, "half_angle": 1.15}, 0.62, 18, "counter", func(_l: bool) -> void:
		for a: float in [-0.75, 0.0, 0.75]:
			InkFx.slash(_layer(), from + dir.rotated(Vector3.UP, a) * 0.5, dir.rotated(Vector3.UP, a), 5.2, 1.3, 0.8 + 0.25 * a)
		SFX.play("katana_slash", 2.0)
		FX.add_trauma(0.35)
		_finish(0.9))


func take_damage(amount: int, hit_dir: Vector3, hit_pos: Vector3, source_label: String = "", is_heavy: bool = false) -> bool:
	var ok: bool = super.take_damage(amount, hit_dir, hit_pos, source_label, is_heavy)
	# 只认玩家自己挥出来的那一下；自动开的牌、地上的火不算你先动手
	if ok and _waiting > 0.0 and _waiting < 1.75 and _state == State.ATTACK and float(_player.get("_swing_arc_timer")) > 0.0:
		_waiting = 0.0
		_after(0.02, _counter)
	return ok


# --- 人生语录：站着讲道理，字一圈圈飞出来，圈上留缺口 ---
func _quote() -> void:
	_act("talk", "talk")
	var text: String = QUOTES[_quote_i % QUOTES.size()]
	_quote_i += 1
	_say(text, 2.6)
	SFX.play("item_popup", 2.0)
	_zone(Shape.CIRCLE, global_position, Vector3.FORWARD, {"radius": 2.0}, 0.9, 9, "quote", func(_l: bool) -> void:
		InkFx.blot(_layer(), global_position, 2.2, 1.6)
		FX.spawn_landing_ring(global_position, 2.2))
	var chars: PackedStringArray = []
	for c: String in text:
		if c != "，" and c != "。":
			chars.append(c)
	var rings: int = 3 if phase == 2 else 2
	for r: int in range(rings):
		_after(0.9 + 0.6 * r, func() -> void:
			SFX.play("stamp_slam", -1.0, 1.2)
			_squash = 0.6
			var gap: float = randf() * TAU
			var count: int = 12
			for i: int in range(count):
				var a: float = gap + 0.55 + (TAU - 1.1) * float(i) / float(count - 1)
				var dir := Vector3(cos(a), 0.0, sin(a))
				var l: Label3D = _label(chars[i % chars.size()], InkFx.INK, CREAM, 96, 0.0100) # 墨字白边
				l.outline_size = 22
				l.no_depth_test = false
				_proj(l, global_position + dir * 1.9 + Vector3.UP * 1.1, {"vel": dir * 5.6, "radius": 0.32, "dmg": 8, "key": "quote", "life": 1.75}))
	_after(0.9 + 0.6 * rings + 0.5, func() -> void: _finish(1.2))


# --- 泼酒：扇形；二阶段点着，地上留火 ---
func _wine() -> void:
	_act("gourd", "gourd")
	_face(_pp())
	var dir: Vector3 = _dir_to(_pp())
	var from: Vector3 = global_position
	var fire: bool = phase == 2
	_say("我干了，你随意", 1.2)
	SFX.play("enemy_windup")
	_zone(Shape.CONE, from, dir, {"radius": 5.2, "half_angle": 0.62}, 0.8, 11, "wine", func(_l: bool) -> void:
		SFX.play("flame_whoosh", 1.0, 1.0 if fire else 1.5)
		FX.add_trauma(0.2)
		if fire:
			HeroFx.blaze(_layer(), from + dir * 1.2 + Vector3.UP * 0.5, 16, 1.4, 1.5, 0.45, dir)
		else:
			InkFx.drops(_layer(), from + dir * 1.0 + Vector3.UP * 1.0, 18, 3.0, dir * 8.0, [Color("#e8b45a"), Color("#c98a34"), Color("#ffe3a0")])
		for i: int in range(4):
			var d: Vector3 = dir.rotated(Vector3.UP, lerpf(-0.42, 0.42, float(i) / 3.0))
			var at: Vector3 = from + d * randf_range(2.4, 4.4)
			if fire:
				FX.spawn_fire_puff(at + Vector3.UP * 0.5, 1.3)
				_pool(at, 1.1, 3.6, Color(1.0, 0.36, 0.06, 0.75), 4, "fire", 0.0)
			else:
				_pool(at, 1.0, 3.2, WINE, 2, "puddle", 0.7)
		_finish(1.0), 0.8)


# --- 墨影三连斩：两个墨影加本尊围住你，一条一条斩过来 ---
func _clones() -> void:
	_act("draw", "draw")
	_say("哪个是我？都是我", 1.4, BLADE)
	SFX.play("bomb_jump_whoosh", 1.0, 1.4)
	InkFx.blot(_layer(), global_position, 1.6, 0.8)
	var center: Vector3 = _pp()
	var a0: float = randf() * TAU
	for i: int in range(3):
		var a: float = a0 + TAU * float(i) / 3.0
		var from: Vector3 = _inside(center + Vector3(cos(a), 0.0, sin(a)) * 5.0, 1.0)
		var dir: Vector3 = Vector3(center.x - from.x, 0.0, center.z - from.z).normalized()
		var real: bool = i == 2
		if real:
			_move_to(from, 0.2, 1.4, Callable())
		else:
			_shade(from, dir, 0.3 + 0.45 * i)
		_after(0.3 + 0.45 * i, func() -> void:
			if real:
				_act("draw", "draw")
			_zone(Shape.RECT, from, dir, {"width": 1.6, "length": 10.0}, 0.68, 13, "clone", func(_l: bool) -> void:
				if real:
					_cut(from, dir, 10.0, func() -> void:
						_act("idle", "sheathe")
						_finish(1.2))
				else:
					_cut(from, dir, 10.0, Callable())))


func _shade(at: Vector3, dir: Vector3, wait: float) -> void:
	var g := Node3D.new()
	_layer().add_child(g)
	g.global_position = at
	_extras.append(g)
	InkFx.blot(_layer(), at, 1.3, 1.0)
	var rig: BossRig = null
	if _rig != null:
		rig = BossRig.new()
		g.add_child(rig)
		rig.setup(load(MODEL) as PackedScene, sprite_height, 0.0, src_prefix)
		rig.yaw = atan2(dir.x, dir.z)
		rig.play("idle")
	else:
		var sp: Sprite3D = _art_sprite("draw", sprite_height)
		sp.modulate = Color(0.12, 0.14, 0.22, 0.9)
		sp.flip_h = dir.x < 0.0
		g.add_child(sp)
	_shades.append({"node": g, "rig": rig, "dir": dir, "t": 0.0, "wait": wait, "at": at})


func _on_tick(delta: float) -> void:
	_tick_wait(delta)
	for i: int in range(_shades.size() - 1, -1, -1):
		var s: Dictionary = _shades[i]
		var g: Variant = s["node"]
		if not is_instance_valid(g):
			_shades.remove_at(i)
			continue
		var t: float = float(s["t"]) + delta
		var w: float = s["wait"]
		var d: Vector3 = s["dir"]
		s["t"] = t
		if s["rig"] != null:
			var r: BossRig = s["rig"]
			if t >= w and t - delta < w:
				r.play("draw")
			r.tick(minf(delta, 0.05), 0.0, atan2(d.x, d.z))
			r.place(0.0, Color(1, 1, 1, 0), 1.0, false)
			r.set_param("flash", Color(0.07, 0.08, 0.13, 0.80)) # 一身墨，只剩一点轮廓
		if t > w + 0.68: # 和自己那一刀一起冲过去，散成墨
			(g as Node3D).global_position = (s["at"] as Vector3) + d * minf((t - w - 0.68) / 0.09, 1.0) * 10.0
		if t > w + 0.80:
			InkFx.drops(_layer(), (g as Node3D).global_position + Vector3.UP, 10, 5.0)
			InkFx.blot(_layer(), (g as Node3D).global_position, 1.0, 0.6)
			_extras.erase(g)
			(g as Node3D).queue_free()
			_shades.remove_at(i)


# --- 斗笠回旋：摘下头上那顶扔出去，再飞回来，来回都能打人 ---
func _hat() -> void:
	_act("throw", "throw")
	_face(_pp())
	var dir: Vector3 = _dir_to(_pp())
	SFX.play("enemy_windup")
	_say("接我斗笠！", 1.1)
	_zone(Shape.RECT, global_position, dir, {"width": 1.9, "length": 9.5}, 0.75, 0, "hat", func(_l: bool) -> void:
		SFX.play("flail_whirl", 1.0, 1.2)
		var hat: Node3D = OldMoves.hat(1.05)
		if _rig != null:
			_rig.show_part("hat", false)
		_proj(hat, global_position + dir * 0.8 + Vector3.UP * 0.9, {"vel": dir * 14.0, "radius": 0.85, "dmg": 12, "key": "hat", "life": 1.42, "spin": 22.0, "ghost": true,
			"steer": func(p: Dictionary, _d: float) -> void:
				# 前半程飞出去，后半程沿原路收回
				p["vel"] = dir * 14.0 * clampf((0.7 - float(p["t"])) * 5.0, -1.0, 1.0)})
		_after(1.45, func() -> void:
			if _rig != null:
				_rig.show_part("hat", true)
			_squash = 0.5
			_finish(0.9)))


func _clear_hazards() -> void:
	super._clear_hazards()
	_waiting = 0.0
	if _rig != null:
		_rig.show_part("hat", true)


# ============ 大招：墨染江湖 ============
func _ultimate() -> void:
	_flood(0)


func _flood(i: int) -> void:
	_act("talk", "write")
	_say(["这江湖，本来就是黑的", "再添一笔"][i], 1.4, BLADE)
	SFX.play("enemy_windup", 2.0, 0.5)
	var c: Vector3 = _inside(_pp(), 2.0)
	var spots: Array[Vector3] = []
	var a0: float = randf() * TAU
	for k: int in range(2 if i == 0 else 1):
		var a: float = a0 + PI * k + randf_range(-0.4, 0.4)
		spots.append(_inside(c + Vector3(cos(a), 0, sin(a)) * randf_range(4.0, 5.5), 3.0))
	var sec: float = 1.9 if i == 0 else 1.6
	var mi: MeshInstance3D = InkFx.flood(_layer(), c, 16.0, spots, 2.8)
	var m: ShaderMaterial = mi.material_override as ShaderMaterial
	_extras.append(mi)
	mi.create_tween().tween_method(func(k: float) -> void: m.set_shader_parameter("progress", k), 0.0, 1.0, sec)
	_after(sec, func() -> void:
		var safe: bool = _flat_dist(c, _pp()) > 15.5
		for q: Vector3 in spots:
			safe = safe or _flat_dist(q, _pp()) <= 3.0
		if not safe:
			_hit(24, global_position, "ult")
		SFX.play("katana_slash", 3.0, 0.7)
		SFX.play("bomb_explode", 0.0, 0.8)
		FX.add_trauma(0.6)
		InkFx.wash(self, 0.14, 0.35)
		m.set_shader_parameter("boom", 1.0)
		var tw: Tween = mi.create_tween()
		tw.tween_method(func(k: float) -> void: m.set_shader_parameter("boom", k), 1.0, 0.0, 0.12)
		tw.tween_method(func(k: float) -> void: m.set_shader_parameter("fade", k), 1.0, 0.0, 0.45)
		tw.tween_callback(mi.queue_free)
		if i == 0:
			_after(0.45, func() -> void: _flood(1))
		else:
			_after(0.3, func() -> void: _stun(2.2, "……墨用完了")))
