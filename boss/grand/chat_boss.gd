class_name ChatBoss
extends ToyBoss
## 群主：五百人大群的主人，一部戴王冠的手机。
## 招式：刷屏（一排排气泡，钻空行）/ @全体（点名砸、再围一圈）/ 撤回（砸过的地方倒着再来一遍）/ 投票（票多的半场才安全）/ 红包（抢光他就傻眼，抢不完会炸）。
## 大招：踢出群聊——圈子越缩越小还会挪，圈外算退群。

const GREEN := Color("#3dbb68")
const PACK := Color("#e2383f")
const EDGE := Color("#12121c")
const ROW := 3.25
const SPAM := ["收到", "在吗", "+1", "哈哈哈哈", "帮我砍一刀", "？", "谁在", "已读", "1", "转发此条", "不回是吧", "早安"]

var _at_mark: Node3D = null
var _packs: Array[Dictionary] = []
var _pack_got: int = 0
var _pack_all: int = 0
var _kick: Dictionary = {} # 大招的圈


func _init() -> void:
	kind = "群主"
	src_prefix = "chat"
	art_dir = "res://boss/art_boss/chat"
	sprite_height = 5.2
	hit_radius = 1.5
	move_speed = 3.2
	keep_dist = 6.5
	zone_tint = Color("#e2493f")
	ult_marks = [0.55]
	mid_boss = true
	ult_name = "踢出群聊"
	ult_sub = "别出圈"
	last_words = "群主已退出……该群聊……"


func _make_body() -> ToyBody:
	return ChatBody.new()


func hb() -> ChatBody:
	return body as ChatBody


func _say_type(s: String) -> void:
	hb().typing.text = s


func _on_intro() -> void:
	_timer = 2.2
	_after(0.7, func() -> void:
		ToyKit.snd("msg_pop", "bubble_pop", 0.0, 1.0)
		_tell("新人先改备注，再发红包。", 2.0))


func _on_phase2() -> void:
	hb().angry = 1.0
	hb().title.text = "全员禁言中"
	ToyKit.snd("msg_mute", "tv_off", 0.0, 0.9)
	_tell("群主已开启全员禁言。", 2.0)
	body.pose("raise")
	_after(1.0, func() -> void: body.pose("stand"))


func _choose(_dist: float) -> String:
	return _pick({"bubbles": 1.2, "at_all": 1.2, "recall": 1.0, "poll": 1.0, "redpack": 0.8})


func _attack(id: String) -> void:
	match id:
		"bubbles":
			_bubbles(3 if phase == 1 else 4)
		"at_all":
			_at_all(4 if phase == 1 else 6)
		"recall":
			_recall(4 if phase == 1 else 5)
		"poll":
			_poll(1 if phase == 1 else 2)
		"redpack":
			_redpack(4 if phase == 1 else 5)
		_:
			_finish(0.5)


# --- 刷屏 ---
func _msg_box(text: String, right: bool, half: float) -> Node3D:
	var root := Node3D.new()
	var n := Node3D.new() # 整个气泡往后仰，正面冲着镜头，字才读得全
	n.position.y = 0.9
	n.rotation.x = -0.92
	root.add_child(n)
	var col: Color = Color("#8fe07a") if right else Color("#ffffff")
	ToyKit.part(ToyKit.box(half * 2.0, 1.75, 0.60, 0.38), ToyKit.mat(col, 0.09, {}, EDGE), Vector3.ZERO, n)
	var tail: MeshInstance3D = ToyKit.part(ToyKit.extrude(PackedVector2Array([Vector2(-0.4, 0.3), Vector2(0.5, 0.3), Vector2(-0.5, -0.65)]), 0.5), ToyKit.mat(col, 0.07, {}, EDGE), Vector3((half - 0.5) * (-1.0 if right else 1.0), -0.85, -0.02), n)
	tail.scale.x = 1.0 if right else -1.0
	var l: Label3D = ToyKit.text(text, 1.05, EDGE, Color.TRANSPARENT)
	l.position = Vector3(0, 0, 0.36)
	n.add_child(l)
	return root


func _spam_row(row: int, right: bool, speed: float, warn: float) -> void:
	var s: float = -1.0 if right else 1.0 # 右边来的往左飞
	var at := Vector3(-HW * s, 0, -HD + ROW * (row + 0.5))
	var text: String = SPAM.pick_random()
	var half: float = clampf(0.9 + 0.48 * text.length(), 1.4, 3.4)
	_zone(Shape.RECT, at, Vector3(s, 0, 0), {"width": ROW - 0.7, "length": HW * 2.0}, warn, 0, "bubble", func(_l: bool) -> void:
		ToyKit.snd("msg_pop", "bubble_pop", -5.0, randf_range(0.9, 1.2))
		ToyHaz.Mover.go(self, at - Vector3(s * (half + 0.5), 0, 0), Vector3(s * speed, 0, 0), Vector2(half, 0.75), 13, "bubble", _msg_box(text, right, half), (HW * 2.0 + half * 2.0 + 1.0) / speed))


func _bubbles(waves: int) -> void:
	_tell(["刷屏了刷屏了！", "消息太多，看不过来吧？"].pick_random(), 1.6)
	_say_type("群主正在输入…")
	body.pose("point")
	var hole: int = clampi(int((_pp().z + HD) / ROW), 0, 7)
	var one: float = 1.35 if phase == 1 else 1.15
	for w: int in range(waves):
		hole = posmod(hole + ([-3, -2, 2, 3].pick_random() as int), 8)
		var h: int = hole
		_after(0.15 + one * w, func() -> void:
			for r: int in range(8):
				if r != h and r != (h + 1 if h < 7 else h - 1):
					_spam_row(r, r % 2 == 0, 17.0 if phase == 1 else 20.0, 0.92 if phase == 1 else 0.80))
	_after(0.15 + one * waves + 1.9, func() -> void:
		body.pose("stand")
		_finish(1.3))


# --- @全体：头顶挂个 @，走到哪砸到哪，最后围一圈 ---
func _bang() -> Node3D:
	var n := Node3D.new()
	ToyKit.part(ToyKit.tube(1.05, 1.05, 0.5, 20), ToyKit.mat(PACK, 0.09, {}, EDGE), Vector3.ZERO, n)
	var l: Label3D = ToyKit.text("@", 1.5, Color.WHITE)
	l.position.y = 0.30
	l.rotation.x = -PI * 0.5
	n.add_child(l)
	return n


func _at_all(n: int) -> void:
	_tell("@全体成员 都出来！", 1.8)
	_say_type("@全体成员")
	body.pose("raise")
	_at_mark = Node3D.new()
	var l: Label3D = ToyKit.text("@你", 1.1, Color("#ffd23f"), EDGE)
	l.rotation.x = -0.5
	_at_mark.add_child(l)
	_place(_at_mark, _pp() + Vector3.UP * 3.0)
	_strafe(2.4, 0.36 * n + 0.4)
	for i: int in range(n):
		_after(0.35 + 0.36 * i, func() -> void:
			var to: Vector3 = _aim([0, 1, 2, 0, 3, 1][i % 6])
			ToyKit.snd("msg_pop", "bubble_pop", -2.0, 1.0 + 0.06 * i)
			_drop(_bang(), to, 0.88)
			_zone(Shape.CIRCLE, to, Vector3.FORWARD, {"radius": 2.1}, 0.88, 14, "at", func(_q: bool) -> void:
				_impact(to, 1.6, 0.2)))
	_after(0.35 + 0.36 * n + 0.25, func() -> void:
		_tell("一个都别想潜水。", 1.2)
		_pen(12, 6.2, 1.2))
	_after(0.35 + 0.36 * n + 2.4, func() -> void:
		_gone(_at_mark, 0.12)
		body.pose("stand")
		_finish(1.2))


# --- 撤回：先砸一串，然后「撤回」，从最后一下倒着再来一遍 ---
func _recall(n: int) -> void:
	_tell("记住我说的每一句。", 1.8)
	_say_type("群主正在输入…")
	body.pose("point")
	var spots: Array[Vector3] = []
	var tags: Array[Node3D] = []
	var one: float = 0.55 if phase == 1 else 0.46
	for i: int in range(n):
		_after(0.2 + one * i, func() -> void:
			var p: Vector3 = _aim(0) if i % 2 == 0 else _aim(1)
			for q: Vector3 in spots:
				if _flat_dist(q, p) < 3.0:
					p = _inside(p + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * 4.0, 1.5)
			spots.append(p)
			var tag := Node3D.new()
			var l: Label3D = ToyKit.text(str(i + 1), 1.7, Color(1, 1, 1, 0.92), EDGE)
			l.rotation.x = -PI * 0.5
			tag.add_child(l)
			_place(tag, p + Vector3.UP * (ground_y + 0.06))
			tags.append(tag)
			ToyKit.snd("msg_pop", "bubble_pop", -2.0, 0.9 + 0.08 * i)
			_zone(Shape.CIRCLE, p, Vector3.FORWARD, {"radius": 3.1}, 0.85, 14, "msg", func(_l: bool) -> void:
				_impact(p, 2.4, 0.22)))
	var t0: float = 0.2 + one * n + 0.75
	_after(t0, func() -> void:
		body.pose("swipe")
		_banner("倒着再来一遍", "群主撤回了一条消息")
		ToyKit.snd("msg_mute", "tape_rewind", 0.0, 1.0))
	for i: int in range(n):
		_after(t0 + 0.55 + one * i, func() -> void:
			var k: int = n - 1 - i
			if k >= spots.size():
				return
			var p: Vector3 = spots[k]
			_zone(Shape.CIRCLE, p, Vector3.FORWARD, {"radius": 3.4}, 0.62, 16, "recall", func(_l: bool) -> void:
				_gone(tags[k], 0.08)
				ToyKit.snd("msg_pop", "bubble_pop", 0.0, 1.3 - 0.08 * i)
				_impact(p, 2.7, 0.26)))
	_after(t0 + 0.55 + one * n + 0.8, func() -> void:
		body.pose("stand")
		_finish(1.3))


# --- 投票：两边票数乱跳，站到票多的那半场 ---
func _poll(rounds: int) -> void:
	_tell("发起投票。少数服从多数。", 2.0)
	_say_type("投票进行中")
	body.pose("raise")
	var one: float = 3.3 if phase == 1 else 2.8
	for r: int in range(rounds):
		_after(0.15 + one * r, func() -> void: _vote(r % 2 == 1, one - 0.35))
	_after(0.15 + one * rounds + 0.2, func() -> void:
		body.pose("stand")
		_finish(1.3))


func _vote(depth: bool, sec: float) -> void:
	var m: ShaderMaterial = ToyHaz.marks(self, 5, Vector2(HW, HD) * 2.0, C, Color("#3f86f0"), Color("#f2b233"), 2)
	m.set_shader_parameter("gap_a", 1.0 if depth else 0.0)
	m.set_shader_parameter("r", -1.0)
	m.set_shader_parameter("k", 0.0)
	var side: Vector3 = Vector3(0, 0, HD * 0.5) if depth else Vector3(HW * 0.5, 0, 0)
	var here: float = _pp().z if depth else _pp().x
	var win: float = 1.0 if (here < 0.0) == (randf() < 0.62) else -1.0 # 多半是你没站的那一边
	var labs: Array[Label3D] = []
	var hold := Node3D.new()
	for s: float in [-1.0, 1.0]:
		var l: Label3D = ToyKit.text(("A" if s < 0.0 else "B") + "\n50%", 2.0, Color.WHITE, EDGE)
		l.position = side * s + Vector3.UP * (ground_y + 0.08)
		l.rotation.x = -PI * 0.5
		hold.add_child(l)
		labs.append(l)
	_place(hold, C)
	var set_on: float = sec * 0.52
	var tw: Tween = _tween_on(hold)
	tw.tween_method(func(k: float) -> void:
		var wob: float = sin(k * 19.0) * 24.0 * (1.0 - k) + 17.0 * k * win
		var b: int = clampi(roundi(50.0 + wob), 3, 97)
		labs[0].text = "A\n%d%%" % (100 - b)
		labs[1].text = "B\n%d%%" % b, 0.0, 1.0, set_on)
	for i: int in range(4):
		_after(set_on * i / 4.0, func() -> void: ToyKit.snd("msg_pop", "bubble_pop", -6.0, 0.9 + 0.1 * i))
	_after(set_on, func() -> void:
		m.set_shader_parameter("r", 0.0 if win > 0.0 else 1.0)
		_ramp(m, "k", 0.0, 1.0, sec - set_on)
		_tell("%s 选项胜出！" % ("B" if win > 0.0 else "A"), 1.2)
		SFX.play("enemy_windup", 0.0, 1.2)
		body.pose("point"))
	_after(sec, func() -> void:
		m.set_shader_parameter("boom", 1.0)
		_ramp(m, "boom", 1.0, 0.0, 0.2)
		ToyKit.snd("msg_mute", "bomb_small", 2.0, 0.8)
		FX.add_trauma(0.5)
		var me: float = _pp().z if depth else _pp().x
		if me * win < 0.0:
			_hit(20, _pp() - side * win, "vote")
		ToyHaz.fade_out(self, m, 0.3)
		_gone(hold, 0.15))


# --- 红包：手慢无 ---
func _redpack(n: int) -> void:
	_tell("发个红包，手慢无。", 2.0)
	_say_type("[红包] 恭喜发财")
	body.pose("raise")
	_packs.clear()
	_pack_got = 0
	_pack_all = n
	var a0: float = randf() * TAU
	for i: int in range(n):
		_after(0.25 + 0.14 * i, func() -> void:
			var a: float = a0 + TAU * i / n
			var at: Vector3 = _inside(_pp() * 0.4 + Vector3(sin(a) * 8.0, 0, cos(a) * 6.5), 2.0)
			var pic := Node3D.new()
			ToyKit.part(ToyKit.box(1.7, 2.3, 0.34, 0.14), ToyKit.mat(PACK, 0.09, {}, EDGE), Vector3(0, 1.35, 0), pic)
			var seal: MeshInstance3D = ToyKit.part(ToyKit.tube(0.42, 0.42, 0.14, 16), ToyKit.mat(Color("#ffd24a"), 0.05, {}, EDGE), Vector3(0, 1.70, 0.20), pic)
			seal.rotation.x = PI * 0.5
			var l: Label3D = ToyKit.text("开", 0.5, Color("#8c1a1f"))
			l.position = Vector3(0, 1.70, 0.30)
			pic.add_child(l)
			_lob(pic, global_position + Vector3.UP * 4.5, at, 0.55, func(_p: Vector3) -> void: _pack_down(at, i), 0.0))
	_after(0.25 + 0.14 * n + 5.4, func() -> void:
		if _state != State.ATTACK:
			return
		body.pose("stand")
		_finish(1.2))


func _pack_down(at: Vector3, i: int) -> void:
	if _state == State.DEAD:
		return
	var t := BigTarget.new()
	var d: Dictionary = {"t": t, "on": true}
	t.setup(1.1, 2.6, func(_a: int, _dir: Vector3) -> void: _open_pack(d))
	_place(t, at)
	var vis := Node3D.new()
	t.add_child(vis)
	ToyKit.part(ToyKit.box(1.7, 2.3, 0.34, 0.14), ToyKit.mat(PACK, 0.09, {}, EDGE), Vector3(0, 1.35, 0), vis)
	var seal: MeshInstance3D = ToyKit.part(ToyKit.tube(0.42, 0.42, 0.14, 16), ToyKit.mat(Color("#ffd24a"), 0.05, {}, EDGE), Vector3(0, 1.70, 0.20), vis)
	seal.rotation.x = PI * 0.5
	var l: Label3D = ToyKit.text("开", 0.5, Color("#8c1a1f"))
	l.position = Vector3(0, 1.70, 0.30)
	vis.add_child(l)
	vis.rotation.x = -0.25
	var tw: Tween = vis.create_tween().set_loops()
	tw.tween_property(vis, "rotation:z", 0.10, 0.18)
	tw.tween_property(vis, "rotation:z", -0.10, 0.18)
	_packs.append(d)
	_impact(at, 1.0, 0.08)
	_after(3.1 + 0.12 * i, func() -> void: # 没抢到的开始鼓，然后炸
		if not bool(d["on"]):
			return
		_zone(Shape.CIRCLE, at, Vector3.FORWARD, {"radius": 3.3}, 1.0, 16, "pack", func(_l: bool) -> void:
			if not bool(d["on"]):
				return
			d["on"] = false
			if is_instance_valid(t):
				t.off()
				_gone(t)
			SFX.play("bomb_small", 0.0, 1.0)
			_impact(at, 2.8, 0.3)))


func _open_pack(d: Dictionary) -> void:
	if not bool(d["on"]):
		return
	d["on"] = false
	var t: BigTarget = d["t"]
	t.off()
	var at: Vector3 = t.global_position
	FX.spawn_sparks(at + Vector3.UP * 1.4, Vector3.UP, 20, Color("#ffd24a"))
	SFX.play("coin_pickup" if SFX.has_sound("coin_pickup") else "lamp_ding", 0.0, 1.0 + 0.1 * _pack_got)
	_gone(t, 0.12)
	for z: Dictionary in _zones: # 抢到的那个不炸了
		if String(z["key"]) == "pack" and _flat_dist(z["pos"], at) < 0.6:
			z["dmg"] = 0
	_pack_got += 1
	_player.call("heal", 3)
	if _pack_got >= _pack_all and _pack_all > 0:
		_pack_all = 0
		_stunned(3.2, "手气最佳", "红包抢光了！", "谁？！谁开的外挂？！", "抢空红包")


# === 大招：踢出群聊 ===
func _ultimate() -> void:
	_tell("圈外的，统统移出群聊。", 2.4)
	hb().angry = 1.0
	body.pose("point")
	_say_type("确定移出该成员？")
	var m: ShaderMaterial = ToyHaz.marks(self, 2, Vector2(HW, HD) * 2.0, C, Color("#e2383f"), Color("#fff3d6"), 2)
	var at: Vector3 = _inside(_pp(), 5.0)
	var sec: float = 9.0 if phase == 1 else 10.5
	_kick = {"m": m, "at": at, "to": at, "r": 11.0, "t": -1.4, "sec": sec, "cd": 0.0, "end": 4.2 if phase == 1 else 3.7}
	for i: int in range(int(sec / 1.7)):
		_after(1.8 + 1.7 * i, func() -> void:
			var row: int = clampi(int((_pp().z + HD) / ROW), 0, 7)
			_spam_row(row, i % 2 == 0, 15.0, 0.95)
			if phase == 2:
				_spam_row(clampi(row + (2 if i % 4 < 2 else -2), 0, 7), i % 2 == 1, 15.0, 0.95))
	_after(1.4 + sec, func() -> void:
		if not _kick.is_empty():
			ToyHaz.fade_out(self, _kick["m"], 0.3)
		_kick = {}
		body.pose("limp")
		_say_type("网络不给力")
		_banner("趁现在！", "网络不给力")
		_tell("正在重新连接……", 2.0)
		_finish(3.2))


func _tick_kick(delta: float) -> void:
	_kick["t"] = float(_kick["t"]) + delta
	var t: float = float(_kick["t"])
	var m: ShaderMaterial = _kick["m"]
	var k: float = clampf(t / float(_kick["sec"]), 0.0, 1.0)
	var at: Vector3 = _kick["at"]
	if t > 0.0:
		if _flat_dist(at, _kick["to"]) < 0.4:
			_kick["to"] = _rand_spot(5.0)
			_kick["to"] = Vector3((_kick["to"] as Vector3).x, (_kick["to"] as Vector3).y, minf((_kick["to"] as Vector3).z, 4.0)) # 别跑到血条底下
		at = at.move_toward(_kick["to"], delta * lerpf(1.6, 2.7, k))
		_kick["at"] = at
	var r: float = lerpf(11.0, float(_kick["end"]), minf(1.0, k * 1.5))
	m.set_shader_parameter("at", Vector2(at.x, at.z))
	m.set_shader_parameter("r", r)
	m.set_shader_parameter("k", clampf((t + 1.4) / 1.4, 0.0, 1.0))
	_kick["cd"] = float(_kick["cd"]) - delta
	if t > 0.0 and float(_kick["cd"]) <= 0.0 and _flat_dist(_pp(), at) > r + 0.2:
		if _hit(9, _pp() + (_pp() - at).normalized(), "kick"):
			_kick["cd"] = 0.8


func _on_tick(delta: float) -> void:
	if is_instance_valid(_at_mark):
		_at_mark.global_position = _at_mark.global_position.lerp(_pp() + Vector3.UP * 3.0, 1.0 - exp(-14.0 * delta))
	if not _kick.is_empty():
		_tick_kick(delta)


func counter_spot() -> Array:
	for d: Dictionary in _packs:
		if bool(d["on"]) and is_instance_valid(d["t"]):
			var p: Vector3 = (d["t"] as Node3D).global_position
			return [p + Vector3(0, 0, 1.6), p, true]
	if not _kick.is_empty():
		return [_kick["at"], _kick["at"], false]
	return []


func _travel(to: Vector3) -> void: # 掉线一下，在别处上线
	SFX.play("tv_off" if SFX.has_sound("tv_off") else "dash_whoosh", -6.0, 1.3)
	_tween_on(body).tween_property(body, "scale", Vector3(1.3, 0.04, 1.3), 0.12)
	_after(0.13, func() -> void:
		_move_to(to, 0.26, 0.0, func() -> void:
			_tween_on(body).tween_property(body, "scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			ToyKit.snd("msg_pop", "bubble_pop", -4.0, 0.8)
			_arrive()))


func _clear_hazards() -> void:
	super._clear_hazards()
	_kick = {}
	_packs.clear()
	_at_mark = null
	if body != null:
		body.scale = Vector3.ONE
