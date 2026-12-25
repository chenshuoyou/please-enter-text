class_name DoodleBoss
extends GrandBoss
## 大魔王：小时候用蜡笔画的最强大魔王。全程有个小孩在旁边解说，她说什么，纸上就来什么。
## 一幕：纸上的大魔王（大剑、跳踩、乱涂、画圈关人）。
## 二幕：「这个也是我画的！」把这一局打过的关底 Boss 一个个叫出来，各放一招铺满全场的。
## 三幕：打空了还不算——「他有这——么大！」纸撕掉一截，巨人从画框后面探出来，两只手拍、抹、涂、砍。

const CRAYONS := [Color("#ff4b3e"), Color("#ffb72e"), Color("#4fc36a"), Color("#3f9dff"), Color("#a46bff")]
const WAX := Color("#9b27b0")
const TEAR_Z := 0.8 # 撕完以后纸只剩到这里
const SECOND_LIFE := 0.5 # 第二条命有多少血
const DIR := "res://boss/art_boss/doodle/"

var giant: DoodleGiant
var _act: int = 1
var _look: String = "idle"
var _beams: Array[Dictionary] = [] # {from, a, spin, left, tick, node}
var _copies: DoodleCopies
var _guests: Array[String] = []
var _guest_i: int = 0
var _since_guest: int = 9
var _combo: int = 0
var _fence: Dictionary = {} # {mat, node, box, left, tick}
var _wax_now: Array[Node] = []
var _opening: bool = true
var _push_up: bool = false # 撕纸前把主角推到上半张
var _roar_left: float = 0.0
var _gone: bool = false
var _lit_at: int = 0
var _tiny: MeshInstance3D
var _void: MeshInstance3D


func _init() -> void:
	kind = "大魔王"
	src_prefix = "doodle"
	art_dir = "res://boss/art_boss/doodle"
	sprite_height = 4.4
	hit_radius = 1.8
	move_speed = 4.0
	keep_dist = 3.4
	pose_scale = {"sword": 1.0, "wings": 1.0, "rage": 1.06}
	zone_tint = Color("#e0122b")
	ult_name = "他还会这个！"
	ult_sub = "蜡笔还没用完"
	ult_marks = [0.76, 0.20]


## 小孩的画外音：贴在血条上面的一张小纸条，不挡场子也不挡脸
func _tell(text: String, sec: float = 2.0) -> void:
	var flow: Variant = _world.get("_stage_flow") if is_instance_valid(_world) else null
	if flow is StageFlow and is_instance_valid(flow):
		(flow as StageFlow).get_ui().caption(text, sec)
	else:
		_say("“%s”" % text, sec, Color("#fff3a8"))


# === 开场：先画了个小不点，不对，擦掉重画 ===
func _enter_scene() -> void:
	_pivot.visible = false
	_shadow.visible = false
	var at: Vector3 = _ground(global_position)
	var small: MeshInstance3D = _paper(at, 1.3)
	_after(0.1, func() -> void: _tell("这是我画的大魔王！", 1.5))
	_after(1.5, func() -> void:
		_tell("不对不对，他没这么小！", 1.6)
		var er: MeshInstance3D = DoodleGiant.board(load(DIR + "eraser.png"), 3.4, 7, true)
		get_parent().add_child(er)
		_extras.append(er)
		er.global_position = at + Vector3(-3, 0.5, -0.5)
		var tw: Tween = er.create_tween()
		for i: int in range(4):
			tw.tween_property(er, "global_position", at + Vector3(1.6 if i % 2 == 0 else -1.6, 0.5, -1.2 + 0.5 * i), 0.16)
			tw.tween_callback(func() -> void:
				SFX.grand("eraser_rub" if i == 0 else "", 0.0, 1.0, "whoosh", -6.0, 1.5)
				FX.spawn_dust(at + Vector3.UP * 0.3, Vector3.UP, 5, Color("#f7a8c8"), Vector3(0.8, 0.1, 0.8)))
		tw.tween_property(er, "global_position", at + Vector3(12, 0.5, -2), 0.25)
		tw.tween_callback(er.queue_free)
		_fade_board(small, 0.6))
	_after(2.7, func() -> void:
		_tell("他有这么大！", 1.6)
		var big: MeshInstance3D = _paper(at, sprite_height, 0.6)
		var cr: MeshInstance3D = DoodleGiant.board(load(DIR + "crayon.png"), 5.0, 8)
		get_parent().add_child(cr)
		_extras.append(cr)
		var tw: Tween = cr.create_tween()
		tw.tween_method(func(k: float) -> void:
			cr.global_position = at + Vector3(sin(k * 34.0) * 1.9 - 2.0, sprite_height * (1.0 - k) * 1.1 + 0.9, 0.5)
			cr.rotation.z = -0.7 + sin(k * 34.0) * 0.12, 0.0, 1.0, 0.6)
		tw.tween_callback(cr.queue_free)
		for i: int in range(4):
			_after(0.15 * i, func() -> void: SFX.grand("crayon_scribble" if i == 0 else "", 1.0, 1.0, "fish_slap", -6.0, 1.7 + 0.1 * i))
		_after(0.62, func() -> void:
			_extras.erase(big)
			big.queue_free()
			_opening = false
			_pivot.visible = true
			_shadow.visible = true
			_squash = 1.0
			_impact(global_position, 5.0, 0.7)
			SFX.grand("giant_growl", 1.0, 1.0, "moto_rev", 2.0, 0.5)))


func _impact_sound(radius: float) -> void:
	SFX.grand("paper_slam", 0.0, lerpf(1.2, 0.95, clampf((radius - 2.0) / 3.0, 0.0, 1.0)), "sledge_slam", 1.0)


## 立着的一张蜡笔小人，draw 秒里一笔笔涂出来
func _paper(at: Vector3, tall: float, draw: float = 0.5, art: String = "idle") -> MeshInstance3D:
	var tex: Texture2D = load(DIR + art + ".png")
	var mi: MeshInstance3D = DoodleGiant.board(tex, tall * tex.get_width() / tex.get_height(), 6)
	(mi.mesh as QuadMesh).center_offset = Vector3(0.0, tall * 0.5, 0.0)
	DoodleGiant.put(mi, "draw", 0.0)
	get_parent().add_child(mi)
	_extras.append(mi)
	mi.global_position = at
	mi.scale.y = PoliceSprite.VIEW_TALL
	mi.create_tween().tween_method(func(k: float) -> void: DoodleGiant.put(mi, "draw", k), 0.0, 1.1, draw)
	return mi


func _fade_board(mi: MeshInstance3D, sec: float) -> void:
	var tw: Tween = mi.create_tween()
	tw.tween_method(func(k: float) -> void: DoodleGiant.put(mi, "fade", k), 1.0, 0.0, sec)
	tw.tween_callback(mi.queue_free)


func _on_intro() -> void:
	_timer = 3.7
	_copies = DoodleCopies.new(self)
	_guests = DoodleCopies.roster()
	giant = DoodleGiant.new()
	get_parent().add_child(giant)
	giant.set_process(false)
	giant.visible = false
	if OS.get_cmdline_user_args().has("--boss-act=3"): # 测试用：一上来就是巨人
		_after(3.9, func() -> void: _cheat())


func _on_phase2() -> void:
	_act = 2
	_since_guest = 9
	_look = "wings"
	_set_pose("wings")
	_tell("他还有翅膀！而且他有好多好多朋友！", 2.4)


func _set_pose(p: String) -> void:
	# 加上去的零件不会再消失
	if p in ["idle", "run"]:
		p = _look
	super._set_pose(p)


func _exit_tree() -> void:
	super._exit_tree()
	if is_instance_valid(giant):
		giant.queue_free()


# === 挨打 ===
func take_damage(amount: int, hit_dir: Vector3, hit_pos: Vector3, source_label: String = "", is_heavy: bool = false) -> bool:
	if _act < 3 and amount >= hp and not is_invulnerable():
		_cheat()
		return true
	if _act == 3: # 手和脸都能打：血花和数字从挨打的那一块冒
		var near: Vector3 = global_position
		for c: Dictionary in giant.circles():
			if _flat_dist(c["center"], _pp()) < _flat_dist(near, _pp()):
				near = c["center"]
		hit_pos = near + Vector3.UP * 1.2
		if not is_instance_valid(_hurt_at):
			_hurt_at = Node3D.new()
			_hurt_at.top_level = true
			add_child(_hurt_at)
		_hurt_at.global_position = near
	var ok: bool = super.take_damage(amount, hit_dir, hit_pos, source_label, is_heavy)
	if ok and _act == 3:
		if giant.flash <= 0.0 and Time.get_ticks_msec() - _lit_at > 220: # 连着打的时候别一直白着
			giant.flash = 1.0
			_lit_at = Time.get_ticks_msec()
		giant.shake = maxf(giant.shake, 0.55 if is_heavy else 0.25)
	return ok


func get_hit_circles() -> Array:
	return giant.circles() if _act == 3 else [{"center": global_position, "radius": hit_radius}]


func intersects_circle_xz(center: Vector3, extra: float) -> bool:
	for c: Dictionary in get_hit_circles():
		if _flat_dist(c["center"], center) <= extra + float(c["radius"]):
			return true
	return false


func intersects_segment_xz(a: Vector3, b: Vector3, extra: float) -> bool:
	for c: Dictionary in get_hit_circles():
		if NailongAttacks.dist_point_to_seg_xz(c["center"], a, b) <= extra + float(c["radius"]):
			return true
	return false


func intersects_melee_arc(origin: Vector3, aim_dir: Vector3, rng: float, half_arc_rad: float, is_full_circle: bool) -> bool:
	var fwd := Vector2(aim_dir.x, aim_dir.z)
	for c: Dictionary in get_hit_circles():
		var p: Vector3 = c["center"]
		var r: float = c["radius"]
		var v := Vector2(p.x - origin.x, p.z - origin.z)
		var d: float = v.length()
		if d - r > rng:
			continue
		if is_full_circle or d <= r + 0.6 or fwd.length_squared() < 0.001:
			return true
		if absf(fwd.angle_to(v)) <= half_arc_rad + asin(clampf(r / d, 0.0, 1.0)):
			return true
	return false


# === 不算不算 ===
func _cheat() -> void:
	_act = 3
	_clear_all()
	_stop_beams()
	_drop_fence()
	hp = maxi(1, int(max_hp * SECOND_LIFE))
	phase = 2
	_pending_phase2 = false
	_ult_ready = false
	ult_marks = [SECOND_LIFE * 0.5]
	_state = State.CUT
	_timer = 6.0
	FX.trigger_hitstop(0.25)
	FX.add_trauma(0.8)
	hp_changed.emit(1, max_hp)
	SFX.grand("page_crumple", 3.0, 0.85, "glass_break", 2.0)
	_push_up = true
	# 纸片人啪地倒下
	var tw: Tween = create_tween()
	tw.tween_property(_pivot, "rotation:x", -1.35, 0.35).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	_after(0.7, func() -> void:
		_tell("不算不算！", 1.3)
		SFX.grand("giant_growl", -2.0, 1.35, "beat_hat", 2.0, 0.6))
	_after(1.5, func() -> void: # 从纸上被揭走，飞到画框后面
		SFX.grand("arm_sweep", 0.0, 1.25, "bomb_jump_whoosh", 2.0, 0.9)
		var t2: Tween = create_tween().set_parallel(true)
		t2.tween_property(_pivot, "position:z", -26.0, 0.45).set_ease(Tween.EASE_IN)
		t2.tween_property(_pivot, "rotation:x", -0.2, 0.45))
	_after(2.0, _tear_page)
	_after(2.9, func() -> void:
		_pivot.visible = false
		_shadow.visible = false
		giant.visible = true
		giant.set_process(true)
		_grab(0))
	_after(3.35, func() -> void: _grab(1))
	_after(3.8, func() -> void:
		_tell("他其实有——这——么——大！", 2.4)
		giant.set_face("big_a")
		var t3: Tween = giant.create_tween()
		t3.tween_property(giant, "rise", 1.0, 0.75).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		SFX.grand("arm_sweep", 2.0, 0.65, "building_collapse", 0.0, 0.7)
		for i: int in range(5):
			_after(0.13 * i, func() -> void: FX.add_trauma(0.3)))
	_after(4.9, func() -> void:
		giant.set_face("big_b")
		giant.shake = 1.0
		FX.add_trauma(0.9)
		SFX.grand("giant_roar", 1.0, 0.95, "muscle_dog_roar", 5.0, 0.5)
		_rename_bar("大魔王 · 这——么大", "AS BIG AS I DREW HIM")
		hp_changed.emit(hp, max_hp)
		_push_up = false
		FX.spawn_landing_ring(Vector3(0, 0.1, -10), 16.0))
	_after(5.7, func() -> void: giant.set_face("big_a"))


func _rename_bar(big: String, small: String) -> void:
	var hud: Node = _world.call("get_hud") if is_instance_valid(_world) and _world.has_method("get_hud") else null
	var bar: BossBarHud = hud.call("get_boss_bar_hud") as BossBarHud if hud != null else null
	if bar != null:
		bar.rename_boss(big, small)


func _grab(i: int) -> void:
	var h: DoodleGiant.Hand = giant.hands[i]
	h.at = Vector3(h.side * 9.0, 0.0, -20.0)
	h.h = 7.0
	h.go(Vector3(h.side * 9.4, 0, -11.3), 0.3, 0.28, true)
	_after(0.28, func() -> void:
		_impact(Vector3(h.side * 9.4, 0, -11.0), 3.6, 0.7, false)
		giant.shake = 0.4)


## 纸从中间被撕开，下半截带着画框一起掉下去
func _tear_page() -> void:
	SFX.grand("paper_rip_big", 1.0, 1.0, "cloth_break", 5.0, 0.6)
	SFX.grand("", 0.0, 1.0, "card_shatter", 3.0, 0.7)
	FX.add_trauma(0.8)
	var pm := PlaneMesh.new()
	pm.size = Vector2(130.0, 60.0)
	pm.center_offset = Vector3(0, 0, 28.0)
	_void = MeshInstance3D.new()
	_void.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = preload("res://boss/grand/doodle/page_tear.gdshader")
	m.render_priority = -70
	m.set_shader_parameter("line_z", TEAR_Z)
	m.set_shader_parameter("open", 0.0)
	_void.material_override = m
	_void.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(_void)
	_void.global_position = Vector3(0, 1.0, 0)
	_void.create_tween().tween_method(func(k: float) -> void: m.set_shader_parameter("open", k), 0.35, 0.65, 0.4)
	# 掉下去的那一截
	var sp := PlaneMesh.new()
	sp.size = Vector2(HW * 2.0 + 1.0, 14.0)
	sp.center_offset = Vector3(0, 0, 7.0 + TEAR_Z - 1.0)
	var strip := MeshInstance3D.new()
	strip.mesh = sp
	var sm: ShaderMaterial = m.duplicate()
	sm.render_priority = -66
	sm.set_shader_parameter("strip", true)
	strip.material_override = sm
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(strip)
	strip.global_position = Vector3(0, 1.05, 0)
	var tw: Tween = strip.create_tween()
	tw.tween_interval(0.3)
	tw.tween_property(strip, "rotation:z", 0.10, 0.25)
	tw.set_parallel(true)
	tw.tween_property(strip, "global_position", Vector3(3.0, -16.0, 16.0), 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(strip, "rotation:x", 0.7, 0.9).set_ease(Tween.EASE_IN)
	tw.tween_method(func(k: float) -> void: sm.set_shader_parameter("fade", k), 1.0, 0.0, 0.35).set_delay(0.55)
	tw.chain().tween_callback(strip.queue_free)
	var flow: Variant = _world.get("_stage_flow") if is_instance_valid(_world) else null
	if flow is StageFlow and is_instance_valid(flow):
		(flow as StageFlow).tear_arena(TEAR_Z)


## 第三幕镜头拉高、往上看，让那张大脸留在画面里；主角仍在画面中间偏下
func camera_ask(hero: Vector3) -> Dictionary:
	if _opening: # 开场那几秒看清他是怎么被画出来的
		return {"dist": Tuning.CAMERA_DISTANCE - 2.0, "focus": Vector3(lerpf(hero.x, global_position.x, 0.6), Tuning.CAMERA_FOCUS_HEIGHT, lerpf(hero.z, global_position.z, 0.6))}
	if _act < 3 or not is_instance_valid(giant) or not giant.visible:
		return {}
	return {"dist": Tuning.CAMERA_DISTANCE + 10.0, "focus": Vector3(clampf(hero.x * 0.8, -8.0, 8.0), Tuning.CAMERA_FOCUS_HEIGHT, clampf(hero.z * 0.6 - 5.4, -12.5, -4.0))}


func _inside(p: Vector3, margin: float = 1.0) -> Vector3:
	var q: Vector3 = super._inside(p, margin)
	if _act == 3:
		q.z = minf(q.z, TEAR_Z - margin)
	return q


# === 出招 ===
func _choose_attack(dist: float) -> String:
	if _act == 3:
		if _ult_ready:
			return "ult"
		if _combo >= 3:
			_combo = 0
			return "tired"
		_combo += 1
		return _pick({"slam": 1.0, "sweep": 1.0, "color": 1.0, "cut": 0.9, "beams": 0.9, "roar": 0.8})
	return super._choose_attack(dist)


func _choose(dist: float) -> String:
	if _act == 2:
		_since_guest += 1
		if _since_guest >= 2 and not _guests.is_empty():
			_since_guest = 0
			return "guest"
	if dist < 5.0:
		return _pick({"sword": 1.3, "stomp": 1.0, "scribble": 0.7, "fence": 0.8, "laser": 0.7 if phase == 2 else 0.0})
	return _pick({"stomp": 1.0, "scribble": 1.0, "sword": 0.7, "fence": 0.9, "laser": 1.0 if phase == 2 else 0.0})


func _attack(id: String) -> void:
	match id:
		"sword": _sword()
		"stomp": _stomp(3 if phase == 2 else 2)
		"scribble": _scribble()
		"fence": _fence_in()
		"laser": _laser()
		"guest": _guest_turn()
		"slam": _g_slam()
		"sweep": _g_sweep()
		"color": _g_color(2, false)
		"cut": _g_cut()
		"beams": _g_beams()
		"roar": _g_roar()
		"tired": _g_tired()
		_:
			if id.begins_with("guest"): # 测试用：guest0～guest8 指定叫谁
				_guests = [DoodleCopies.LIST.keys()[int(id.trim_prefix("guest"))]]
				_guest_turn()
			else:
				_finish(0.5)


# --- 超级大剑：一刀劈到底，剑越变越长 ---
func _sword() -> void:
	super._set_pose("sword")
	_tell("他有一把超级大的剑！还会变长！", 1.6)
	SFX.grand("sword_grow", 0.0, 1.25, "enemy_windup", 1.0, 0.8)
	var n: int = 3 if phase == 2 else 2
	for i: int in range(n):
		_after(0.78 * i, func() -> void:
			_face(_pp())
			var len: float = [9.0, 15.0, 27.0][i]
			_chop(global_position, _dir_to(_pp()), len, [2.8, 3.6, 5.2][i], 0.8, 19, "sword"))
	_after(0.78 * n + 0.5, func() -> void:
		_set_pose("idle")
		_finish(1.3))


## 一把蜡笔大剑从 from 朝 dir 劈下去，正好 sec 秒后落地
func _chop(from: Vector3, dir: Vector3, len: float, width: float, sec: float, dmg: int, key: String) -> void:
	_zone(Shape.RECT, from, dir, {"width": width, "length": len}, sec, dmg, key, func(_l: bool) -> void:
		_impact(from + dir * len * 0.6, minf(width, 4.0), 0.45, false)
		for k: int in range(int(len / 2.5)):
			FX.spawn_sparks(from + dir * (2.5 * k + 1.0) + Vector3.UP * 0.4, Vector3.UP, 5, CRAYONS[k % 5])
		SFX.grand("sword_crash", 0.0, lerpf(1.2, 0.85, clampf((len - 9.0) / 18.0, 0.0, 1.0)), "katana_slash", 3.0, 0.6))
	var root := Node3D.new()
	get_parent().add_child(root)
	_extras.append(root)
	root.global_position = _ground(from) + Vector3.UP * 0.4
	root.rotation.y = atan2(-dir.z, dir.x) # 剑尖朝 +X
	var arm := Node3D.new()
	root.add_child(arm)
	var tex: Texture2D = load(DIR + "blade.png")
	var bl: MeshInstance3D = DoodleGiant.board(tex, len * 1.12, 6, true)
	var fat: float = clampf(width * 1.35 / (len * 1.12 * tex.get_height() / tex.get_width()), 0.6, 2.4)
	bl.scale = Vector3(1, 1, fat)
	bl.position.x = len * 0.46
	arm.add_child(bl)
	DoodleGiant.put(bl, "draw", 1.0)
	arm.rotation.z = 1.35
	arm.scale = Vector3.ONE * 0.2
	var tw: Tween = arm.create_tween()
	tw.tween_property(arm, "scale", Vector3.ONE, sec * 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(arm, "rotation:z", 1.55, sec * 0.35)
	tw.tween_property(arm, "rotation:z", 0.0, sec * 0.20).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	tw.tween_interval(0.16)
	tw.tween_method(func(k: float) -> void: DoodleGiant.put(bl, "fade", k), 1.0, 0.0, 0.22)
	tw.tween_callback(root.queue_free)


# --- 飞起来踩 ---
func _stomp(left: int, then: Callable = Callable()) -> void:
	var at: Vector3 = _inside(_pp())
	SFX.grand("giant_windup", -1.0, 1.15, "enemy_windup", 0.0, 1.2)
	_box_in(3 if left > 1 else 2)
	_zone(Shape.CIRCLE, at, Vector3.FORWARD, {"radius": 3.4}, 0.85, 18, "stomp", func(_l: bool) -> void:
		_impact(at, 3.8, 0.55)
		if left == 1 and not then.is_valid(): # 最后一脚：再荡出去一圈
			_zone(Shape.RING, at, Vector3.FORWARD, {"radius": 7.4, "inner": 3.4}, 0.6, 12, "shock", func(_l2: bool) -> void:
				FX.spawn_landing_ring(at, 7.4))
		for i: int in range(5):
			var a: float = TAU * i / 5.0 + left
			_wax(at + Vector3(cos(a), 0, sin(a)) * 3.4, CRAYONS[i % 5])
		if left > 1:
			_after(0.2, func() -> void: _stomp(left - 1, then))
		elif then.is_valid():
			then.call()
		else:
			_after(0.6, func() -> void: _finish(1.2)))
	_move_to(at, 0.85, 7.5, Callable(), Color(0.7, 0.4, 1.0, 0.4))


func _wax(at: Vector3, col: Color) -> void:
	_pool(_inside(at, 0.4), 1.1, 3.0, Color(col, 0.75), 3, "wax", 0.4)


# --- 乱涂：蜡笔从天上按下来，追着人一路涂 ---
func _scribble() -> void:
	_tell("他会乱涂！涂涂涂涂！", 1.8)
	var col: Color = CRAYONS[randi() % 5]
	var steps: int = 20 if phase == 2 else 15
	var st: Dictionary = {"p": global_position}
	for i: int in range(steps):
		_after(0.25 + 0.15 * i, func() -> void:
			var want: Vector3 = _pp() + Vector3(sin(i * 2.4) * 2.4, 0, cos(i * 1.9) * 1.8)
			var v: Vector3 = want - (st["p"] as Vector3)
			v.y = 0.0
			st["p"] = (st["p"] as Vector3) + v.limit_length(2.0)
			var at: Vector3 = _inside(st["p"], 0.8)
			var cr := CylinderMesh.new()
			cr.top_radius = 0.42
			cr.bottom_radius = 0.08
			cr.height = 2.6
			var n: MeshInstance3D = _mesh(cr, col, true)
			n.rotation.z = 0.35
			_drop(n, at + Vector3.UP * 1.2, 0.6, 7.0)
			_zone(Shape.CIRCLE, at, Vector3.FORWARD, {"radius": 1.25, "tint": col}, 0.6, 10, "scribble", func(_l: bool) -> void:
				if i % 2 == 0:
					_wax(at, col)
				FX.add_trauma(0.05)
				SFX.grand("crayon_stroke", -7.0, 1.1 + randf() * 0.2, "fish_slap", -8.0, 1.5)))
	_after(0.25 + 0.15 * steps + 0.8, func() -> void: _finish(1.0))


# --- 关小黑屋：四边往里涂满，场子越来越小，他在里面跳着踩 ---
func _fence_in() -> void:
	_tell("外面不许去！都涂掉！", 1.8)
	var c: Vector3 = _inside(_pp() * 0.6, 9.0)
	var pm := PlaneMesh.new()
	pm.size = Vector2(HW * 2.0, HD * 2.0)
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = preload("res://boss/grand/doodle/wax_area.gdshader")
	m.render_priority = 1
	m.set_shader_parameter("kind", 1)
	m.set_shader_parameter("col", WAX)
	m.set_shader_parameter("fade", 1.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(mi)
	mi.global_position = Vector3(0, 0.10, 0)
	_fence = {"mat": m, "node": mi, "box": Vector4(0, 0, HW, HD), "tick": 0.6}
	var goal := Vector4(clampf(c.x, -9.0, 9.0), clampf(c.z, -5.0, 5.0), 8.6, 7.0)
	mi.create_tween().tween_method(func(k: float) -> void:
		var bx: Vector4 = Vector4(0, 0, HW, HD).lerp(goal, k)
		if not _fence.is_empty():
			_fence["box"] = bx
		m.set_shader_parameter("box", bx), 0.0, 1.0, 1.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for i: int in range(6):
		_after(0.28 * i, func() -> void: SFX.grand("crayon_stroke", -2.0, 0.85 + 0.05 * i, "fish_slap", -7.0, 1.2 + 0.08 * i))
	_after(1.5, func() -> void: _stomp(4 if phase == 2 else 3, func() -> void:
		_after(0.35, func() -> void:
			_drop_fence()
			_finish(1.5))))


func _drop_fence() -> void:
	if _fence.is_empty():
		return
	var mi: MeshInstance3D = _fence["node"]
	var m: ShaderMaterial = _fence["mat"]
	_fence = {}
	if is_instance_valid(mi):
		var tw: Tween = mi.create_tween()
		tw.tween_method(func(k: float) -> void: m.set_shader_parameter("fade", k), 1.0, 0.0, 0.35)
		tw.tween_callback(mi.queue_free)


# --- 激光眼 ---
func _laser() -> void:
	super._set_pose("wings")
	_tell("他的眼睛会发激光！", 1.6)
	var d: Vector3 = _dir_to(_pp())
	var way: float = 1.0 if randf() < 0.5 else -1.0
	_beam(func() -> Vector3: return global_position, atan2(d.x, d.z) - 0.9 * way, 0.95 * way, 3.2)
	_after(0.9 + 3.3, func() -> void:
		_set_pose("idle")
		_finish(1.4))


## 一道彩虹激光：先亮 0.9 秒的线，再从 a 开始每秒转 spin
func _beam(from: Callable, a: float, spin: float, sec: float) -> void:
	_zone(Shape.RECT, from.call(), Vector3(sin(a), 0, cos(a)), {"width": 1.8, "length": 34.0}, 0.9, 12, "laser", func(_l: bool) -> void:
		var pm := PlaneMesh.new()
		pm.size = Vector2(1.8, 34.0)
		var mi := MeshInstance3D.new()
		mi.mesh = pm
		var m := ShaderMaterial.new()
		m.shader = preload("res://boss/grand/rainbow_beam.gdshader")
		m.render_priority = 7
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		get_parent().add_child(mi)
		_beams.append({"from": from, "a": a, "spin": spin, "left": sec, "tick": 0.3, "node": mi})
		SFX.grand("laser_rainbow", 0.0, 1.0, "moto_rev", 1.0, 1.6))


func _stop_beams() -> void:
	for q: Dictionary in _beams:
		if is_instance_valid(q["node"]):
			(q["node"] as Node).queue_free()
	_beams.clear()


func _on_tick(delta: float) -> void:
	for i: int in range(_beams.size() - 1, -1, -1):
		var q: Dictionary = _beams[i]
		q["left"] = float(q["left"]) - delta
		q["a"] = float(q["a"]) + float(q["spin"]) * delta
		q["tick"] = float(q["tick"]) - delta
		var node: Node3D = q["node"]
		if float(q["left"]) <= 0.0:
			node.queue_free()
			_beams.remove_at(i)
			continue
		var o: Vector3 = (q["from"] as Callable).call()
		var dir := Vector3(sin(float(q["a"])), 0, cos(float(q["a"])))
		node.global_position = o + dir * 17.0 + Vector3.UP * 0.9
		node.rotation.y = atan2(-dir.x, -dir.z)
		if _act < 3:
			_face(global_position + dir * 5.0)
		if float(q["tick"]) <= 0.0 and _in_zone({"shape": Shape.RECT, "pos": o, "dir": dir, "width": 1.8, "length": 34.0}, _pp(), 0.2):
			q["tick"] = 0.6
			_hit(14, o, "laser")
		if Engine.get_physics_frames() % 4 == 0:
			FX.spawn_sparks(_ground(o + dir * randf_range(3, 16)) + Vector3.UP * 0.3, Vector3.UP, 4, CRAYONS[randi() % 5])
	if not _fence.is_empty():
		_fence["tick"] = float(_fence["tick"]) - delta
		var bx: Vector4 = _fence["box"]
		if float(_fence["tick"]) <= 0.0 and (absf(_pp().x - bx.x) > bx.z + 0.1 or absf(_pp().z - bx.y) > bx.w + 0.1):
			_fence["tick"] = 0.7
			_hit(6, _pp(), "fence", 0.35)
	if _push_up and _pp().z > -1.4:
		_player.global_position.z = move_toward(_pp().z, -1.4, delta * 26.0)
	if _roar_left > 0.0:
		_roar_left -= delta
		_player.global_position.z = minf(_pp().z + 2.4 * delta, TEAR_Z - 0.9)
	if _act == 3 and giant.visible:
		if giant.watch:
			giant.hx = lerpf(giant.hx, clampf(_pp().x * 0.6, -7.5, 7.5), 1.0 - exp(-1.6 * delta))
		global_position = _ground(Vector3(giant.hx, 0.0, -11.9))


# === 二幕：把以前画的都叫出来 ===
func _guest_turn() -> void:
	var who: String = _guests[_guest_i % _guests.size()]
	_guest_i += 1
	SFX.grand("page_crumple", -3.0, 1.3, "card_flip", 2.0)
	_travel_quiet()
	var sec: float = _copies.call_in(who)
	_after(sec, func() -> void: _finish(1.0))


## 朋友表演时他自己让到一边，别挤在正中间
func _travel_quiet() -> void:
	_set_pose("idle")
	var x: float = -13.0 if _pp().x > 0.0 else 13.0
	_move_to(Vector3(x, 0, -8.0), 0.5, 2.5, Callable(), Color(0.7, 0.4, 1.0, 0.3))


# === 三幕：巨人 ===
func _g_done(recover: float) -> void:
	giant.free_hands()
	giant.set_face("big_a")
	giant.watch = true
	_finish(recover)


# --- 拍：两只手轮流追着拍，拍完荡出去一圈 ---
func _g_slam() -> void:
	_tell("拍扁你！", 1.2)
	var n: int = 4
	for i: int in range(n):
		_after(0.72 * i, func() -> void:
			var h: DoodleGiant.Hand = giant.hands[i % 2]
			var at: Vector3 = _inside(_pp(), 2.0)
			h.use_fist(i == n - 1)
			h.go(at, 6.5, 0.42)
			_after(0.72, func() -> void: h.go(at, 0.0, 0.16, true))
			_zone(Shape.CIRCLE, at, Vector3.FORWARD, {"radius": 3.5}, 0.88, 19, "slam", func(_l: bool) -> void:
				_impact(at, 4.0, 0.6)
				giant.shake = 0.3
				if i == n - 1:
					_zone(Shape.RING, at, Vector3.FORWARD, {"radius": 8.2, "inner": 3.5}, 0.6, 13, "shock", func(_l2: bool) -> void:
						FX.spawn_landing_ring(at, 8.2)
						FX.add_trauma(0.4))
				_after(0.95, h.back)))
	_after(0.72 * n + 1.3, func() -> void: _g_done(1.6))


# --- 抹：手臂横着扫过半张纸，两只手一上一下 ---
func _g_sweep() -> void:
	_tell("都扫下去！", 1.2)
	var mid: float = (-HD + TEAR_Z) * 0.5
	var deep: float = (TEAR_Z + HD) * 0.5
	var low: bool = _pp().z > mid
	for i: int in range(3):
		_after(0.95 * i, func() -> void:
			var h: DoodleGiant.Hand = giant.hands[i % 2]
			var s: float = h.side
			var z: float = mid + (deep * 0.5 if low == (i % 2 == 0) else -deep * 0.5)
			h.use_fist(true)
			h.go(Vector3(s * 17.0, 0, z), 0.2, 0.5)
			_zone(Shape.RECT, Vector3(s * HW, 0, z), Vector3(-s, 0, 0), {"width": deep - 0.3, "length": HW * 2.0}, 1.05, 18, "sweep", func(_l: bool) -> void:
				FX.add_trauma(0.5)
				_stroke(Vector3(s * HW, 0, z), Vector3(-s, 0, 0), HW * 2.0, 5.4, Color(WAX, 0.45), 1.1))
			_after(0.88, func() -> void:
				SFX.grand("arm_sweep", 1.5, 0.95 + randf() * 0.1, "bomb_jump_whoosh", 3.0, 0.7)
				h.go(Vector3(-s * 16.0, 0, z), 0.2, 0.30, true))
			_after(1.45, h.back))
	_after(0.95 * 3 + 0.8, func() -> void: _g_done(1.7))


# --- 涂满：抓着蜡笔把纸一条条涂掉，只能站在没涂的白条里，马上又反过来 ---
func _g_color(rounds: int, big: bool) -> void:
	_tell("涂满！全都涂满！" if not big else "整张纸都是他的！", 1.8)
	var safe: Array = [[1, 4], [0, 3], [2, 5]]
	safe.shuffle()
	var pm := PlaneMesh.new()
	pm.size = Vector2(HW * 2.0, TEAR_Z + HD)
	pm.center_offset = Vector3(0, 0, (TEAR_Z - HD) * 0.5)
	var h: DoodleGiant.Hand = giant.hands[0]
	var cr: MeshInstance3D = DoodleGiant.board(load(DIR + "crayon.png"), 6.0, -6, true)
	h.add_child(cr)
	cr.top_level = true
	cr.rotation.y = -2.1
	_extras.append(cr)
	h.use_fist(true)
	h.go(Vector3(-15, 0, -11), 0.4, 0.4)
	var gap: float = 1.75
	for r: int in range(rounds):
		_after(0.35 + gap * r, func() -> void:
			var ok: Array = safe[r % 3]
			var mi := MeshInstance3D.new()
			mi.mesh = pm
			var m := ShaderMaterial.new()
			m.shader = preload("res://boss/grand/doodle/wax_area.gdshader")
			m.render_priority = 1
			m.set_shader_parameter("kind", 0)
			m.set_shader_parameter("zr", Vector2(-HD, TEAR_Z))
			m.set_shader_parameter("col", CRAYONS[(r * 2 + 4) % 5] if big else WAX)
			mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			get_parent().add_child(mi)
			mi.global_position = Vector3(0, 0.10 + 0.004 * r, 0)
			_extras.append(mi)
			var bands: Array[int] = []
			for b: int in range(6):
				if not ok.has(b):
					bands.append(b)
					_zone(Shape.RECT, Vector3(-15.0 + 6.0 * b, 0, -HD), Vector3.BACK, {"width": 5.8, "length": HD + TEAR_Z}, 1.55, 19, "color")
			mi.create_tween().tween_method(func(k: float) -> void:
				var f := PackedFloat32Array([0, 0, 0, 0, 0, 0])
				for j: int in range(bands.size()):
					f[bands[j]] = clampf(k * bands.size() - j, 0.0, 1.0)
				m.set_shader_parameter("fill", f)
				if is_instance_valid(h) and is_instance_valid(cr):
					var j2: int = mini(int(k * bands.size()), bands.size() - 1)
					var u: float = fposmod(k * bands.size(), 1.0)
					var tip := Vector3(-15.0 + 6.0 * bands[j2] + sin(u * 28.0) * 2.4, 0, lerpf(-HD, TEAR_Z, u))
					h.at = h.at.lerp(tip + Vector3(-1.6, 0, -3.6), 0.35)
					h.free = false
					cr.global_position = h.at + Vector3(1.0, 1.0 + h.h, 2.2), 0.0, 1.0, 1.35)
			for q: int in range(5):
				_after(0.27 * q, func() -> void: SFX.grand("wax_fill" if q == 0 or q == 3 else "", 0.0, 0.95 + 0.04 * q, "fish_slap", -5.0, 0.9 + 0.12 * q))
			_after(1.55, func() -> void:
				FX.add_trauma(0.45)
				SFX.grand("paper_slam", -2.0, 0.85, "stamp_slam", 1.0, 0.7)
				_fade_area(mi, m)))
	_after(0.35 + gap * rounds + 0.25, func() -> void:
		if is_instance_valid(cr):
			_extras.erase(cr)
			cr.queue_free()
		if big:
			giant.free_hands()
			_after(0.2, func() -> void: _g_cut())
		else:
			_g_done(1.6))


func _fade_area(mi: MeshInstance3D, m: ShaderMaterial) -> void:
	var tw: Tween = mi.create_tween()
	tw.tween_method(func(k: float) -> void: m.set_shader_parameter("fade", k), 1.0, 0.0, 0.45)
	tw.tween_callback(func() -> void:
		_extras.erase(mi)
		mi.queue_free())


# --- 砍：和纸一样长的大剑，两刀追人，第三下左右各一刀，中间反而安全 ---
func _g_cut() -> void:
	_tell("超——级——大——剑！", 1.5)
	giant.set_face("big_b")
	var top: float = -HD
	for i: int in range(3):
		_after(0.85 * i, func() -> void:
			var x: float = clampf(_pp().x, -HW + 2.0, HW - 2.0)
			var xs: Array = [x] if i < 2 else [x - 5.6, x + 5.6]
			for k: int in range(xs.size()):
				var h: DoodleGiant.Hand = giant.hands[k if xs.size() > 1 else i % 2]
				h.use_fist(true)
				h.go(Vector3(xs[k], 0, top - 0.6), 1.0, 0.3)
				_chop(Vector3(xs[k], 0, top), Vector3.BACK, HD + TEAR_Z, 5.0, 0.95, 20, "cut")
			_after(0.95, func() -> void:
				giant.shake = 0.35
				FX.add_trauma(0.3)))
	_after(0.85 * 3 + 0.8, func() -> void: _g_done(1.6))


# --- 激光眼：两只眼各射一道，一左一右对着扫 ---
func _g_beams() -> void:
	_tell("两只眼睛都会发激光！", 1.6)
	giant.watch = false
	giant.set_face("big_a")
	var s: float = 1.0 if randf() < 0.5 else -1.0
	_beam(func() -> Vector3: return giant.eye(-s), -1.25 * s, 0.72 * s, 3.4)
	_after(1.3, func() -> void:
		_beam(func() -> Vector3: return giant.eye(s), 1.25 * s, -0.72 * s, 3.4))
	_after(1.3 + 0.9 + 3.5, func() -> void: _g_done(1.7))


# --- 吼：大风往纸外面吹，一排排「啊」飞过来，钻空子 ---
func _g_roar() -> void:
	giant.set_face("big_b")
	giant.shake = 1.0
	giant.watch = false
	_tell("他会大喊大叫！啊啊啊啊！", 1.6)
	SFX.grand("giant_roar", 1.0, 1.05, "muscle_dog_roar", 5.0, 0.55)
	_after(0.7, func() -> void: _roar_left = 3.6)
	var gap: int = clampi(int((_pp().x + 18.0) / 4.0), 1, 7)
	for row: int in range(6):
		gap = clampi(gap + [-2, -1, 1, 2][randi() % 4], 1, 7)
		var hole: int = gap
		_after(0.75 + 0.62 * row, func() -> void:
			giant.shake = 0.6
			SFX.grand("giant_growl", -1.0, 1.1 + 0.05 * row, "maodie_roar", -2.0, 0.8 + 0.05 * row)
			for i: int in range(9):
				if i == hole or i == hole - 1 or i == hole + 1 and row < 3:
					continue
				var w: Node3D = _word("啊", CRAYONS[(i + row) % 5], 170)
				_proj(w, Vector3(-16.0 + 4.0 * i, 1.1, -HD + 0.6), {"vel": Vector3(0, 0, 7.4), "radius": 1.0, "dmg": 11, "key": "shout", "life": 2.0}))
	_after(0.75 + 0.62 * 6 + 1.2, func() -> void: _g_done(1.4))


# --- 累了：趴在纸上喘气，这几秒随便打 ---
func _g_tired() -> void:
	giant.set_face("big_c")
	giant.watch = false
	giant.free_hands()
	_tell("他有点累了……", 1.8)
	SFX.grand("paper_slam", -3.0, 0.75, "land_thud", 3.0, 0.6)
	_after(0.5, func() -> void: SFX.grand("giant_pant", 2.0, 1.0, ""))
	giant.create_tween().tween_property(giant, "slump", 1.0, 0.35).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	FX.add_trauma(0.4)
	_after(3.6, func() -> void:
		giant.create_tween().tween_property(giant, "slump", 0.0, 0.3)
		giant.set_face("big_a")
		giant.watch = true
		giant.shake = 0.5
		_state = State.CHASE
		_timer = 0.35)


# === 大招：小朋友越说越离谱，说什么来什么 ===
func _ultimate() -> void:
	if _act == 3:
		_g_color(4, true)
		return
	if _act == 2 and _guests.size() >= 2: # 朋友们接着上，一个还没走下一个就来
		_tell("大家一起上！", 1.2)
		_travel_quiet()
		var t: float = 0.5
		for i: int in range(mini(3, _guests.size())):
			var who: String = _guests[(_guest_i + i) % _guests.size()]
			_after(t, func() -> void: _copies.call_in(who))
			t += float(DoodleCopies.LIST[who][2]) - 0.9
		_after(t + 0.9, func() -> void: _finish(2.6))
		return
	var beats: Array = [["他还有一百把剑！", _swords_rain], ["还会放烟花！", _fireworks], ["还有……还有彩虹！", _rainbow_rings]]
	beats.shuffle()
	for i: int in range(2):
		_after(0.2 + 3.0 * i, func() -> void:
			_tell(beats[i][0], 1.7)
			(beats[i][1] as Callable).call())
	_after(6.5, func() -> void: _finish(2.2))


func _swords_rain() -> void:
	for row: int in range(4):
		_after(0.5 * row, func() -> void:
			var x0: float = -HW + 1.8 + (row % 2) * 2.0
			var z: float = -HD + 3.4 + 6.4 * row
			for i: int in range(9):
				var at: Vector3 = _ground(Vector3(x0 + 4.0 * i, 0, z))
				if absf(at.x) > HW:
					continue
				var n: MeshInstance3D = DoodleGiant.board(load(DIR + "blade.png"), 4.4, 6)
				n.rotation.z = -PI * 0.5
				_drop(n, at + Vector3.UP * 2.0, 0.95, 14.0)
				_zone(Shape.CIRCLE, at, Vector3.FORWARD, {"radius": 1.8, "tint": CRAYONS[row]}, 0.95, 15, "blade", func(_l: bool) -> void:
					FX.spawn_sparks(at + Vector3.UP * 0.3, Vector3.UP, 7, CRAYONS[row]))
			_after(0.95, func() -> void:
				FX.add_trauma(0.3)
				SFX.grand("sword_crash", -4.0, 1.2, "katana_slash", 1.0, 0.8)))


func _fireworks() -> void:
	for i: int in range(6):
		_after(0.36 * i, func() -> void:
			var at: Vector3 = _inside(_aim(i), 2.0)
			var col: Color = CRAYONS[i % 5]
			_zone(Shape.CIRCLE, at, Vector3.FORWARD, {"radius": 2.2, "tint": col}, 0.85, 14, "firework", func(_l: bool) -> void:
				_impact(at, 2.2, 0.25)
				for k: int in range(8):
					var d := Vector3(0, 0, 1).rotated(Vector3.UP, TAU * k / 8.0 + i)
					_proj(_ball_unshaded(0.34, CRAYONS[(i + k) % 5]), at + d + Vector3.UP * 0.9, {"vel": d * 7.0, "radius": 0.4, "dmg": 8, "key": "spark", "life": 1.1})))


func _ball_unshaded(r: float, col: Color) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	return _mesh(s, col, true)


func _rainbow_rings() -> void:
	var at: Vector3 = global_position
	for i: int in range(5):
		_after(0.34 * i, func() -> void:
			var r: float = 4.2 + 3.2 * i
			_zone(Shape.RING, at, Vector3.FORWARD, {"radius": r, "inner": r - 1.7, "tint": CRAYONS[i]}, 0.8, 14, "rainbow", func(_l: bool) -> void:
				FX.spawn_landing_ring(at, r)
				FX.add_trauma(0.16)))


func _begin_phase2() -> void:
	_stop_beams()
	_drop_fence()
	super._begin_phase2()


func _clear_hazards() -> void:
	super._clear_hazards()
	_roar_left = 0.0


# === 收场：缩回纸上那个小不点，认输 ===
func is_defeated() -> bool:
	return _gone


func _die() -> void:
	if _state == State.DEAD:
		return
	if _act < 3:
		super._die()
		_gone = true
		return
	_state = State.DEAD
	_clear_all()
	_stop_beams()
	giant.set_face("big_c")
	giant.watch = false
	giant.shake = 1.0
	giant.free_hands()
	FX.trigger_hitstop(0.28)
	FX.add_trauma(1.0)
	SFX.grand("paper_slam", 3.0, 0.7, "sledge_slam", 3.0, 0.6)
	var home := Vector3(0, 0, -6.0)
	var tw: Tween = create_tween()
	for i: int in range(5):
		tw.tween_callback(func() -> void:
			var p := Vector3(giant.hx + randf_range(-6, 6), randf_range(1, 6), -12.5)
			FX.spawn_sparks(p, Vector3.UP, 20, CRAYONS[i])
			giant.shake = 0.8
			giant.flash = 1.0
			FX.add_trauma(0.35)
			SFX.grand("paper_slam", -2.0, 0.85 + 0.12 * i, "sledge_slam", 0.0, 0.8 + 0.12 * i))
		tw.tween_interval(0.15)
	tw.tween_callback(func() -> void: SFX.grand("arm_sweep", 0.0, 1.7, "bomb_jump_whoosh", 3.0, 1.4))
	tw.tween_property(giant, "shrink", 0.02, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		giant.visible = false
		giant.set_process(false)
		for i: int in range(5):
			FX.spawn_sparks(home + Vector3.UP, Vector3.UP, 14, CRAYONS[i])
		FX.spawn_landing_ring(home, 3.0)
		SFX.play("card_gold", 2.0)
		_tiny = _paper(home, 1.5, 0.35)
		_extras.erase(_tiny)
		global_position = home)
	tw.tween_interval(0.7)
	tw.tween_callback(func() -> void:
		_bubble.position.y = 2.6
		_bubble.global_position = home + Vector3.UP * 2.6
		_bubble.text = "……好吧，你赢了。"
		_bubble.modulate = CREAM
		_bubble.scale = Vector3.ONE
		_bubble.visible = true
		_bubble_left = 0.0)
	tw.tween_interval(1.9)
	tw.tween_callback(func() -> void:
		_gone = true
		defeated.emit(home))
	tw.tween_interval(5.0)
	tw.tween_callback(func() -> void:
		if is_instance_valid(_tiny):
			_tiny.queue_free()
		queue_free())
