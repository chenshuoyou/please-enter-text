class_name DashStyles
extends RefCounted

# 四种冲法：泥头车（顶着人推到墙上）、影子（瞬移 + 换位）、滑板（边滑边打）、钻井盖（钻地再顶出来）。
# 还有挥打 / 大锤 / 枪各自的冲刺招。冲刺的计时、充能、撞墙撞人仍在 Player 里，这里只管「怎么动」。

const SWAP_SEC := 1.1 # 影子留多久可以换回去
const DIG_SPEED := 9.0
const SKATE_SPEED := 10.2
const SKATE_SEC := 0.9

var p: Player
var mode: String = "" # 这一次冲刺怎么动：plain / truck / blink / skate / dig / grapple
var tier: int = 0
var rammed: bool = false
var stats: Dictionary = {}

var _carried: Array[Police] = []
var _shadow_at: Vector3 = Vector3.INF
var _swap_left: float = 0.0
var _drift: float = 0.0
var _was_at: Vector3 = Vector3.INF
var _was_step: float = 0.0
var _dig_t: float = 0.0
var _dig_bump: float = 0.0
var _clear_ids: float = 0.0
var _grab: Node3D = null
var _prop: Sprite3D = null # 车头、滑板这类跟着人走的贴图
var _mound: Node3D = null
var _hop: Dictionary = {} # 跳起来砸地：{t, dur, h, f}
var _move_left: float = 0.0 # 冲刺招还能不能出
var _alt: bool = false
var _shots: Array[Dictionary] = []
static var _tips: Dictionary = {}


func _init(p_player: Player) -> void:
	p = p_player


func reset() -> void:
	_finish_extras()
	_swap_left = 0.0
	_shadow_at = Vector3.INF
	_move_left = 0.0
	_shots.clear()
	_hop = {}
	mode = ""


func _count(k: String) -> void:
	stats[k] = int(stats.get(k, 0)) + 1


func _g() -> GadgetWeapons:
	return p.get_gadgets()


func _dmg(table: Array) -> int:
	var base: int = int(table[clampi(tier - 1, 0, table.size() - 1)])
	return RunState.build.compute_attack_damage(base) if RunState.build != null else base


func _tip(key: String, text: String) -> void:
	# 操作提示只在前三次冒出来
	_tips[key] = int(_tips.get(key, 0)) + 1
	if int(_tips[key]) <= 3:
		FX.spawn_popup(p.global_position + Vector3(0.0, 2.5, 0.0), text, false, Color(1.0, 0.95, 0.8))


# === 打人的公共部分 ===
func hit_area(center: Vector3, r: float, dmg: int, kb: float, stun: float, objs: int = 0) -> int:
	var h: SkillBase = _g()._hitter
	var n: int = 0
	for cop: Police in h.police_in_radius(center, r):
		_hit_cop(cop, h.get_flat_dir(center, cop.global_position, p._dash_dir), dmg, kb, stun)
		n += 1
	for b: Node3D in _g()._bosses_in(center, r):
		h.hit_single_boss(b, h.get_flat_dir(center, b.global_position, p._dash_dir), dmg, "冲刺")
		n += 1
	if objs > 0:
		h.hit_breakables_and_walls_in_radius(center, r, objs, objs, 2.0)
	return n


func hit_line(a: Vector3, b: Vector3, r: float, dmg: int, kb: float, stun: float) -> int:
	var h: SkillBase = _g()._hitter
	var mid: Vector3 = (a + b) * 0.5
	var half: float = GadgetWeapons._flat(a, b) * 0.5
	var dir: Vector3 = h.get_flat_dir(a, b, p._dash_dir)
	var n: int = 0
	for cop: Police in h.police_in_radius(mid, half + r):
		if p._dist_point_to_seg_xz(cop.global_position, a, b) <= r:
			_hit_cop(cop, dir, dmg, kb, stun)
			n += 1
	for bs: Node3D in _g()._bosses_in(mid, half + r):
		var near: Vector2 = Geometry2D.get_closest_point_to_segment(Vector2(bs.global_position.x, bs.global_position.z), Vector2(a.x, a.z), Vector2(b.x, b.z))
		if _g()._bosses_in(Vector3(near.x, bs.global_position.y, near.y), r).has(bs):
			h.hit_single_boss(bs, dir, dmg, "冲刺")
			n += 1
	return n


func _hit_cop(cop: Police, dir: Vector3, dmg: int, kb: float, stun: float) -> void:
	var alive: bool = not cop.is_dead()
	cop.take_player_hit(dir, p.global_position, maxf(kb, 0.04), clampf(sqrt(maxf(kb, 0.2) * 32.0), 3.0, 22.0), maxf(stun, 0.04), dmg)
	if alive and (not is_instance_valid(cop) or cop.is_dead()):
		p.record_dash_kill()


# === 起步 ===
## 决定这次怎么动，改 Player 上的距离和时长。Player._start_dash 在开始计时前调
func begin(move_dir: Vector3) -> void:
	_finish_extras()
	rammed = false
	var style: String = RunState.build.get_dash_style() if RunState.build != null else ""
	tier = RunState.build.get_dodge_branch_count(style) if style != "" else 0
	mode = "plain"
	_move_left = 0.0
	_grab = _g().more.grapple_target(move_dir)
	if _grab != null: # 马桶搋粘着 Boss：顺着绳子飞过去
		mode = "grapple"
		p._dash_dir = _g()._hitter.get_flat_dir(p.global_position, _grab.global_position, p._dash_dir)
		p._dash_current_distance = maxf(1.0, GadgetWeapons._flat(p.global_position, _grab.global_position) - 1.8)
		p._dash_current_duration = clampf(p._dash_current_distance / 27.0, 0.1, 0.6)
		_count("grapple")
	else:
		match style:
			"iron":
				mode = "truck"
				p._dash_current_distance *= 1.32
				p._dash_current_duration *= 1.45
			"phantom":
				mode = "blink"
				p._dash_current_duration = 0.1
			"mobility":
				mode = "skate"
				p._dash_current_duration = SKATE_SEC
				p._dash_current_distance = SKATE_SPEED * SKATE_SEC * p._dash_current_distance / Tuning.PLAYER_DASH_DISTANCE
			"manhole":
				mode = "dig"
				p._dash_current_duration = 1.0
	if style != "":
		_count(mode)
	_plan_gun_shots()


func iframe() -> float:
	match mode:
		"truck":
			return p._dash_current_duration * 0.8
		"blink":
			return 0.24
		"skate":
			return 0.28
		"dig":
			return p._dash_current_duration + 0.2
		"grapple":
			return p._dash_current_duration + 0.25
	return 0.0


## 起步那一刻：放贴图、瞬移、钻地
func launched() -> void:
	_drift = 0.0
	_clear_ids = 0.4
	_dig_t = 0.0
	_dig_bump = 0.0
	_was_at = p.global_position
	_was_step = 0.0
	if mode != "dig":
		_move_left = p._dash_current_duration + 0.22
	match mode:
		"truck":
			_prop = _attach("dodge_truck", (2.2 if tier < 3 else 2.5) * (1.35 if p._dash_is_truck else 1.0))
			_prop.modulate.a = 0.94
		"skate":
			_prop = _attach("dodge_skate", 1.5)
			_tip("skate", "再按一次：跳起来砸")
		"blink":
			_blink()
		"dig":
			_dive()


func _attach(tex: String, size: float) -> Sprite3D:
	var s: Sprite3D = _g()._sprite("res://ui/kit/weapons/%s.png" % tex, size)
	s.render_priority = 8
	p.add_child(s)
	return s


# === 每帧 ===
## 返回 true 表示这一帧的位移已经由冲法自己处理
func drive(delta: float) -> bool:
	match mode:
		"truck":
			_push_carried(delta)
			if p._dash_timer <= 0.0:
				return true
			# 被不会碎的东西挡死了，也算推到墙上
			var gone: float = GadgetWeapons._flat(p.global_position, _was_at)
			var should: float = _was_step # 上一帧本来该走多远（顿帧时每帧长短不一样）
			_was_at = p.global_position
			_was_step = p._dash_current_distance / p._dash_current_duration * delta
			if not _carried.is_empty() and should > 0.03 and gone < should * 0.3:
				p._trigger_wall_no_bonk_stop(p.global_position + p._dash_dir)
				return true
			if is_instance_valid(_prop):
				_prop.position = Vector3(p._dash_dir.x * 0.75, 0.95, p._dash_dir.z * 0.75 + 0.12)
				_prop.flip_h = p._dash_dir.x < -0.1
		"skate":
			_steer(delta)
		"blink":
			p.velocity = Vector3.ZERO
			p._dash_timer = maxf(0.0, p._dash_timer - delta)
			if p._dash_timer <= 0.0:
				p._end_dash(true)
			return true
		"dig":
			_dig(delta)
			return true
		"grapple":
			if is_instance_valid(_grab) and GadgetWeapons._flat(p.global_position, _grab.global_position) < 2.0:
				p._end_dash(false)
				return true
	return false


## 每个物理帧都会来一次，不管在不在冲刺。wants：正按着攻击
func tick(delta: float, wants: bool) -> void:
	if _swap_left > 0.0:
		_swap_left = maxf(0.0, _swap_left - delta)
	if mode == "dig" and _mound != null and (p._dash_timer <= 0.0 or p._is_caught):
		p._end_dash(false)
	if not _hop.is_empty():
		_hop["t"] = float(_hop["t"]) + delta
		var k: float = clampf(float(_hop["t"]) / float(_hop["dur"]), 0.0, 1.0)
		if p._char_sprite != null:
			p._char_sprite.set_air_height(sin(k * PI) * float(_hop["h"]))
		p._dash_iframe_timer = maxf(p._dash_iframe_timer, 0.06)
		if k >= 1.0:
			var f: Callable = _hop["f"]
			_hop = {}
			if p._char_sprite != null:
				p._char_sprite.set_air_height(0.0)
			f.call()
	for i: int in range(_shots.size() - 1, -1, -1):
		_shots[i]["t"] = float(_shots[i]["t"]) - delta
		if float(_shots[i]["t"]) <= 0.0 and not is_digging():
			var s: Dictionary = _shots[i]
			_shots.remove_at(i)
			p._fire_auto_weapon_payload(String(s["id"]), int(s["lv"]), bool(s["evo"]), 0.65, false)
	if _move_left > 0.0 and not is_digging():
		_move_left -= delta
		if wants and _hop.is_empty() and p._weapon_silence_timer <= 0.0:
			_dash_attack()


func is_digging() -> bool:
	return mode == "dig" and _mound != null


## 冲刺途中能不能照常攻击（只有滑板可以）
func can_fight() -> bool:
	return mode == "skate"


## 冲刺中或刚冲完再按一次。用掉了就返回 true
func second_press() -> bool:
	if mode == "dig" and p._dash_timer > 0.0:
		if _dig_t < 0.16:
			return false
		p._end_dash(true)
		_count("dig_early")
		return true
	if mode == "skate" and p._dash_timer > 0.0:
		_ollie()
		return true
	if _swap_left > 0.0 and _shadow_at.is_finite() and p._dash_timer <= 0.0:
		_swap()
		return true
	return false


## 冲刺结束（跑完、撞停、提前出来都会来）
func ended() -> void:
	var was: String = mode
	if was == "truck":
		_throw_carried(false)
	elif was == "dig":
		_surface()
	elif was == "grapple":
		if is_instance_valid(_grab) and GadgetWeapons._flat(p.global_position, _grab.global_position) < 3.4:
			_g().more.grapple_hit(_grab)
		_grab = null
	if is_instance_valid(_prop):
		_prop.queue_free()
	_prop = null
	if p._char_sprite != null and _hop.is_empty():
		p._char_sprite.set_extra_tilt(0.0)
		if was == "skate":
			p._char_sprite.set_air_height(0.0)
	mode = ""


func _finish_extras() -> void:
	if is_instance_valid(_prop):
		_prop.queue_free()
	_prop = null
	_carried.clear()
	if _mound != null:
		_surface()


# === 泥头车 ===
func carrying() -> bool:
	return mode == "truck"


func carry(cop: Police) -> void:
	if _carried.size() < 9 and not _carried.has(cop) and is_instance_valid(cop) and not cop.is_dead():
		_carried.append(cop)
		_count("carry")


func _push_carried(delta: float) -> void:
	var side := Vector3(-p._dash_dir.z, 0.0, p._dash_dir.x)
	for i: int in range(_carried.size() - 1, -1, -1):
		var c: Police = _carried[i]
		if not is_instance_valid(c) or c.is_dead():
			_carried.remove_at(i)
			continue
		var at: Vector3 = p.global_position + p._dash_dir * (1.45 + 0.5 * float(i / 3)) + side * (float(i % 3) - 1.0) * 0.62
		var mv := Vector3(at.x - c.global_position.x, 0.0, at.z - c.global_position.z)
		var hit: KinematicCollision3D = c.move_and_collide(mv.limit_length(26.0 * delta))
		if hit == null or hit.get_collider() is Police or hit.get_collider() == p or hit.get_normal().dot(p._dash_dir) > -0.5:
			continue
		# 顶着的人先碰到墙：薄墙拿人撞穿，撞不穿就是拍在墙上
		var panel: WallPanel = hit.get_collider() as WallPanel
		if panel != null and not p._dash_hit_ids.has(panel.get_instance_id()):
			p._dash_hit_ids[panel.get_instance_id()] = true
			var res: Dictionary = p._compute_dash_wall_hit_params(panel)
			if panel.take_hit(int(res["damage"]), p._dash_dir, hit.get_position(), true, false, bool(res["is_heavy"])):
				p._on_iron_t4_dash_stack(hit.get_position())
				continue
		if hit.get_collider() is Breakable:
			(hit.get_collider() as Breakable).take_hit(_dmg(Tuning.DASH_TRUCK_DMG), p._dash_dir, hit.get_position(), false, 1.6)
			continue
		p._trigger_wall_no_bonk_stop(hit.get_position())
		return


func _throw_carried(wall: bool) -> void:
	if _carried.is_empty():
		return
	_count("slam" if wall else "throw")
	var d: int = _dmg(Tuning.DASH_TRUCK_DMG) * (2 if wall else 1)
	var at: Vector3 = p.global_position + p._dash_dir * 1.5
	for c: Police in _carried:
		if is_instance_valid(c) and not c.is_dead():
			_hit_cop(c, p._dash_dir, d, 0.6 if wall else 4.4, 1.3 if wall else 0.9)
			if not wall and is_instance_valid(c) and not c.is_dead() and p._has_dodge_node("iron_t2"):
				c.enable_bowling(Tuning.DODGE_IRON_T2_WINDOW, p)
	if wall:
		FX.spawn_p5_slam(at, 2.0 + 0.15 * float(_carried.size()), false)
		FX.add_trauma(0.4)
		FX.trigger_hitstop(0.06)
		FX.spawn_popup(at + Vector3(0.0, 2.1, 0.0), "拍墙上 ×%d" % _carried.size(), true, Palette.DODGE_BRANCH_IRON)
		SFX.play("ram_crash", -3.0, 1.1)
	else:
		FX.spawn_popup(at + Vector3(0.0, 2.1, 0.0), "甩出去 ×%d" % _carried.size(), false, Palette.DODGE_BRANCH_IRON)
	_carried.clear()


## 顶到 Boss：重重撞一记，自己弹开半步
func ram_boss(b: Node3D) -> void:
	if mode != "truck" or rammed:
		return
	rammed = true
	_count("ram_boss")
	var d: int = roundi(float(_dmg(Tuning.DASH_TRUCK_DMG)) * (2.5 if p._dash_is_truck else 1.5))
	_g()._hitter.hit_single_boss(b, p._dash_dir, d, "冲刺")
	var at: Vector3 = p.global_position + p._dash_dir * 1.1
	FX.spawn_p5_slam(at, 2.4, p._dash_is_truck)
	FX.trigger_hitstop(0.07)
	FX.add_trauma(0.42)
	FX.spawn_popup(b.global_position + Vector3(0.0, 2.8, 0.0), "撞！ %d" % d, true, Palette.DODGE_BRANCH_IRON)
	SFX.play("ram_crash", -1.0, 1.0)
	var back: Vector3 = -p._dash_dir
	p._end_dash(false)
	p._dash_iframe_timer = maxf(p._dash_iframe_timer, 0.35)
	p.apply_external_knockback(back, 1.1, 0.12)


## 撞上打不破的墙。返回 true 表示冲法自己处理了，不用弹回眩晕
func on_bonk(wall_pos: Vector3) -> bool:
	if mode == "truck" and not _carried.is_empty():
		p._trigger_wall_no_bonk_stop(wall_pos) # 里面会把人拍墙上
		return true
	if mode == "grapple":
		p._trigger_wall_no_bonk_stop(wall_pos)
		return true
	if mode == "skate": # 滑板蹬墙：反弹着继续滑
		var n: Vector3 = _wall_normal()
		p._dash_dir = p._dash_dir.bounce(n) if p._dash_dir.dot(n) < 0.0 else n
		p.global_position += n * 0.12
		_count("wall_kick")
		FX.spawn_sparks(wall_pos + Vector3(0.0, 0.3, 0.0), n, 12, Palette.DODGE_BRANCH_MOBILITY)
		SFX.play("dash_bonk", -9.0, 1.5)
		p._dash_timer = maxf(0.0, p._dash_timer - 0.06) # 卡在墙角也总能停下来
		if p._dash_timer <= 0.0:
			p._end_dash(true)
		return true
	return false


## 顶着的人拍到墙上（Player 撞墙刹停时调）
func slam_wall() -> void:
	if mode == "truck":
		_throw_carried(true)


func _wall_normal() -> Vector3:
	var from: Vector3 = p.global_position + Vector3(0.0, 0.5, 0.0)
	var q := PhysicsRayQueryParameters3D.create(from, from + p._dash_dir * 1.4, 1)
	q.exclude = [p.get_rid()]
	var hit: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and absf((hit["normal"] as Vector3).y) < 0.6:
		return Vector3((hit["normal"] as Vector3).x, 0.0, (hit["normal"] as Vector3).z).normalized()
	return -p._dash_dir


# === 影子 ===
func _blink() -> void:
	var from: Vector3 = p.global_position
	var to: Vector3 = _pass_to(from, p._dash_dir, p._dash_current_distance * 1.15)
	_shadow_at = from
	_swap_left = SWAP_SEC
	_jump_to(from, to)
	if tier >= 3: # 每次瞬移后，下一击带一道居合斩
		p._iaido_slash_timer = maxf(p._iaido_slash_timer, 1.0)
	_tip("blink", "再按一次：换回影子那")


func _jump_to(from: Vector3, to: Vector3) -> void:
	p.global_position = to
	p._last_dash_pos = to
	var col := Color(0.6, 0.35, 1.0)
	_cut(from + Vector3(0.0, 0.9, 0.0), to + Vector3(0.0, 0.9, 0.0), 0.2, col)
	FX.spawn_dust(to + Vector3(0.0, 0.7, 0.0), Vector3.UP, 12, Color(0.42, 0.26, 0.62), Vector3(0.35, 0.5, 0.35))
	FX.spawn_dust(from + Vector3(0.0, 0.7, 0.0), Vector3.UP, 12, Color(0.42, 0.26, 0.62), Vector3(0.35, 0.5, 0.35))


func _swap() -> void:
	var from: Vector3 = p.global_position
	var to: Vector3 = _shadow_at
	_count("swap")
	_swap_left = 0.0
	_shadow_at = Vector3.INF
	p._dash_iframe_timer = maxf(p._dash_iframe_timer, 0.26)
	_jump_to(from, to)
	for d: Variant in DodgeDecoy.s_active_decoys.duplicate():
		if is_instance_valid(d) and GadgetWeapons._flat((d as Node3D).global_position, to) < 0.6:
			(d as DodgeDecoy)._explode()
	# 离开的地方炸一下；第二张牌起，中间一路都划一刀
	var d2: int = _dmg(Tuning.DASH_SHADOW_DMG)
	FX.spawn_landing_ring(from, 2.4)
	FX.spawn_p5_hit(from + Vector3(0.0, 0.9, 0.0), true, false)
	hit_area(from, 2.4, d2, 2.4, 0.8, d2)
	if tier >= 2:
		_count("swap_cut")
		hit_line(from, to, 1.1, d2, 1.2, 0.5)
	if tier >= 3:
		p._iaido_slash_timer = maxf(p._iaido_slash_timer, 1.0)
	SFX.play("dash_whoosh", 1.0, 1.35)
	SFX.play("katana_slash", -8.0, 1.3)
	FX.spawn_popup(to + Vector3(0.0, 2.2, 0.0), "换！", true, Color(0.78, 0.6, 1.0))


## 往一个方向穿过去：能穿楼里的墙板，穿不过地图边界；落点得站得下人
func _pass_to(from: Vector3, dir: Vector3, dist: float) -> Vector3:
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var ex: Array[RID] = [p.get_rid()]
	var a: Vector3 = from + Vector3(0.0, 0.6, 0.0)
	for i: int in range(12):
		var q := PhysicsRayQueryParameters3D.create(a, a + dir * (dist + 0.5), 1)
		q.exclude = ex
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty():
			break
		if hit["collider"] is WallPanel:
			ex.append(hit["rid"])
			continue
		dist = clampf(GadgetWeapons._flat(hit["position"], from) - 0.55, 0.0, dist)
		break
	while dist > 0.2:
		var to: Vector3 = from + dir * dist
		if _free_at(to):
			return to
		dist -= 0.25
	return from


func _free_at(at: Vector3) -> bool:
	var sh := CylinderShape3D.new()
	sh.radius = 0.3
	sh.height = 0.9
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sh
	q.transform = Transform3D(Basis.IDENTITY, at + Vector3(0.0, 0.85, 0.0))
	q.collision_mask = 1
	q.exclude = [p.get_rid()]
	return p.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


# === 滑板 ===
func _steer(delta: float) -> void:
	_clear_ids -= delta
	if _clear_ids <= 0.0: # 滑得久，绕回来还能再撞
		_clear_ids = 0.4
		p._dash_hit_ids.clear()
	var want: Vector3 = p._move_dir_now
	var turn: float = 0.0
	if want.length_squared() > 0.05:
		turn = p._dash_dir.signed_angle_to(want.normalized(), Vector3.UP)
		p._dash_dir = p._dash_dir.rotated(Vector3.UP, clampf(turn, -7.5 * delta, 7.5 * delta)).normalized()
	if is_instance_valid(_prop):
		_prop.position = Vector3(0.0, 0.2, 0.16)
		_prop.flip_h = p._dash_dir.x < -0.1
	if p._char_sprite != null:
		p._char_sprite.set_air_height(0.24)
		p._char_sprite.set_extra_tilt(clampf(-turn * 0.4, -0.35, 0.35))
	if absf(turn) > 0.7: # 急转弯就是漂移
		_drift -= delta
		if _drift <= 0.0:
			_drift = 0.16
			_count("drift")
			FX.spawn_sparks(p.global_position + Vector3(0.0, 0.15, 0.0), -p._dash_dir, 10, Color(1.0, 0.62, 0.2))
			SFX.play("dash_whoosh", -13.0, 1.8)
			hit_area(p.global_position, 1.7, maxi(1, _dmg(Tuning.DASH_SKATE_DMG) / 3), 1.6, 0.4)
			if tier >= 2:
				p._spawn_fire_trail_patch(p.global_position - p._dash_dir * 0.4)


func _ollie() -> void:
	_count("ollie")
	var dir: Vector3 = p._dash_dir
	p._end_dash(true)
	p.velocity = Vector3(dir.x, 0.0, dir.z) * 8.0
	_start_hop(0.32, 1.5, func() -> void:
		var d: int = _dmg(Tuning.DASH_SKATE_DMG)
		var at: Vector3 = p.global_position
		FX.spawn_p5_slam(at, 2.3, false)
		FX.spawn_dust(at + Vector3(0.0, 0.2, 0.0), Vector3.UP, 14, Palette.DASH_DUST, Vector3(0.8, 0.2, 0.8))
		FX.add_trauma(0.26)
		SFX.play("land_thud", 0.0, 1.1)
		hit_area(at, 2.3, d, 2.6, 0.8, d))


func _start_hop(dur: float, height: float, f: Callable) -> void:
	_hop = {"t": 0.0, "dur": dur, "h": height, "f": f}
	SFX.play("whoosh", -5.0, 1.2)


# === 钻井盖 ===
func _dive() -> void:
	var at: Vector3 = p.global_position
	_tip("dig", "再按一次：提前钻出来")
	SFX.play("metal_hit", -3.0, 0.8)
	FX.spawn_dust(at, Vector3.UP, 16, Palette.RUBBLE_DUST, Vector3(0.6, 0.2, 0.6))
	_hole(at, 1.3)
	p._char_sprite.visible = false
	if p._auto_orbit_root != null:
		p._auto_orbit_root.visible = false
	p.collision_mask = 0
	_mound = Node3D.new()
	_g()._world().add_child(_mound)
	_mound.global_position = at
	for c: Array in [[1.5, Color(0.16, 0.12, 0.1, 0.55)], [0.95, Color(0.52, 0.42, 0.33, 0.95)], [0.5, Color(0.7, 0.58, 0.45, 1.0)]]:
		var m: MeshInstance3D = _g()._disc(float(c[0]), c[1])
		m.position.y = 0.04 + 0.012 * float(_mound.get_child_count())
		_mound.add_child(m)
	# 井盖贴着地滑，底下露一双眼睛：一眼就知道自己钻到哪了
	var lid: Sprite3D = _g()._sprite("res://ui/kit/weapons/dodge_manhole.png", 1.25)
	lid.position.y = 0.42
	lid.render_priority = 6
	_mound.add_child(lid)


func _dig(delta: float) -> void:
	_dig_t += delta
	p._dash_iframe_timer = maxf(p._dash_iframe_timer, 0.15)
	p._hurt_iframe_timer = maxf(p._hurt_iframe_timer, 0.05)
	if p._move_dir_now.length_squared() > 0.05:
		p._dash_dir = p._dash_dir.slerp(p._move_dir_now.normalized(), minf(1.0, delta * 9.0)).normalized() if p._dash_dir.dot(p._move_dir_now) > -0.95 else p._move_dir_now.normalized()
	var at: Vector3 = p.global_position
	var step_len: float = DIG_SPEED * delta
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var ex: Array[RID] = [p.get_rid()]
	for i: int in range(8): # 墙板、家具都从底下过，只有地图边界挡得住
		var q := PhysicsRayQueryParameters3D.create(at + Vector3(0.0, 0.6, 0.0), at + Vector3(0.0, 0.6, 0.0) + p._dash_dir * (step_len + 0.5), 1)
		q.exclude = ex
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty():
			break
		if hit["collider"] is WallPanel:
			ex.append(hit["rid"])
			continue
		step_len = 0.0
		break
	p.velocity = Vector3.ZERO
	p.global_position = at + p._dash_dir * step_len
	p._last_dash_pos = p.global_position
	if is_instance_valid(_mound):
		_mound.global_position = p.global_position
		_mound.scale = Vector3.ONE * (1.0 + 0.07 * sin(_dig_t * 40.0))
	_drift -= delta
	if _drift <= 0.0:
		_drift = 0.07
		FX.spawn_dust(p.global_position + Vector3(0.0, 0.1, 0.0), Vector3.UP, 4, Palette.RUBBLE_DUST, Vector3(0.35, 0.05, 0.35))
	if tier >= 3: # 跑过谁脚底就顶谁一下
		_dig_bump -= delta
		if _dig_bump <= 0.0:
			_dig_bump = 0.26
			if hit_area(p.global_position, 1.5, maxi(1, _dmg(Tuning.DASH_HOLE_DMG) / 3), 1.2, 0.6) > 0:
				_count("bump")
				FX.spawn_landing_ring(p.global_position, 1.3)
	p._dash_timer = maxf(0.0, p._dash_timer - delta)
	if p._dash_timer <= 0.0:
		p._end_dash(true)


func _surface() -> void:
	if _mound == null:
		return
	if is_instance_valid(_mound):
		_mound.queue_free()
	_mound = null
	_count("surface")
	var at: Vector3 = p.global_position
	if not _free_at(at): # 正好在墙里：就近找个站得下的地方，墙顺便拆了
		for r: int in range(1, 9):
			var found: bool = false
			for i: int in range(12):
				var q: Vector3 = at + Vector3(cos(TAU * float(i) / 12.0), 0.0, sin(TAU * float(i) / 12.0)) * 0.3 * float(r)
				if _free_at(q):
					at = q
					found = true
					break
			if found:
				break
		p.global_position = at
	p.global_position.y = maxf(FX.sample_ground_y(at, at.y), Tuning.BLOCK_ROAD_Y) + 0.02
	at = p.global_position
	if p._char_sprite != null:
		p._char_sprite.visible = true
	if p._auto_orbit_root != null:
		p._auto_orbit_root.visible = true
	p._dash_iframe_timer = maxf(p._dash_iframe_timer, 0.3)
	_move_left = 0.4
	var d: int = _dmg(Tuning.DASH_HOLE_DMG)
	var r2: float = 3.5 if tier >= 2 else 2.4
	hit_area(at, r2, d, 3.2, 1.1, d * 2)
	_hole(at, 1.5)
	FX.spawn_p5_slam(at, r2, false)
	FX.spawn_dust(at + Vector3(0.0, 0.3, 0.0), Vector3.UP, 24, Palette.RUBBLE_DUST, Vector3(0.9, 0.3, 0.9))
	FX.add_trauma(0.36)
	SFX.play("sledge_slam", -2.0, 1.15)
	SFX.play("metal_break", -6.0, 1.1)
	FX.spawn_popup(at + Vector3(0.0, 2.3, 0.0), "出来了！", true, Palette.DODGE_BRANCH_MANHOLE)
	_start_hop(0.26, 1.1, func() -> void: pass)
	_fly_cover(at, d)
	if tier >= 2:
		_geyser(at, r2)
	if tier >= 3:
		p._counter_buff_timer = maxf(p._counter_buff_timer, 2.0)


func _hole(at: Vector3, size: float) -> void:
	var host: Node3D = _g()._world()
	var m: MeshInstance3D = _g()._disc(size, Color(0.05, 0.04, 0.05, 0.96))
	host.add_child(m)
	m.global_position = at + Vector3(0.0, 0.05, 0.0)
	var tw: Tween = m.create_tween()
	tw.tween_interval(0.9)
	tw.tween_property(m, "scale", Vector3(0.01, 1.0, 0.01), 0.25)
	tw.tween_callback(m.queue_free)


## 井盖：第一张牌只是掀飞，第二张牌起会砸向最近的人
func _fly_cover(at: Vector3, dmg: int) -> void:
	var s: Sprite3D = _g()._sprite("res://ui/kit/weapons/dodge_manhole.png", 1.5)
	_g()._world().add_child(s)
	s.global_position = at + Vector3(0.0, 0.8, 0.0)
	var t: Node3D = _g()._nearest(at, 9.0) if tier >= 2 else null
	var to: Vector3 = t.global_position if t != null else at + p._dash_dir * 2.0
	var tw: Tween = s.create_tween()
	tw.tween_property(s, "global_position", (at + to) * 0.5 + Vector3(0.0, 3.6, 0.0), 0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(s, "global_position", to + Vector3(0.0, 0.5, 0.0), 0.2).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(func() -> void:
		if tier >= 2 and is_instance_valid(p):
			_count("cover")
			hit_area(to, 1.5, dmg, 1.8, 0.9, dmg)
			FX.spawn_landing_ring(to, 1.5)
		SFX.play("pan_clang", -6.0, 0.8))
	tw.tween_interval(0.12)
	tw.tween_callback(s.queue_free)


func _geyser(at: Vector3, r: float) -> void:
	_count("geyser")
	var n := Node3D.new()
	_g()._world().add_child(n)
	n.global_position = at
	for i: int in range(3):
		var m := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.62 - 0.16 * float(i)
		c.bottom_radius = 0.42 - 0.1 * float(i)
		c.height = 1.0
		c.radial_segments = 14
		m.mesh = c
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.material_override = GadgetMore._flat_mat([Color(0.14, 0.42, 0.78, 0.8), Color(0.4, 0.74, 1.0, 0.85), Color(0.94, 0.99, 1.0, 0.95)][i], 3 + i)
		m.position.y = 0.5
		n.add_child(m)
	var tw: Tween = n.create_tween()
	tw.tween_property(n, "scale", Vector3(1.0, 4.6, 1.0), 0.13).from(Vector3(1.3, 0.2, 1.3)).set_ease(Tween.EASE_OUT)
	tw.tween_property(n, "scale", Vector3(0.75, 4.0, 0.75), 0.2)
	tw.tween_property(n, "scale", Vector3(0.05, 3.0, 0.05), 0.14)
	tw.tween_callback(n.queue_free)
	_g()._add_zone("wet", at, r * 0.55, 3.0, 2, "speaker")
	SFX.play("flame_whoosh", -5.0, 1.5)


# === 冲刺招：挥打 / 大锤 / 枪 ===
func _plan_gun_shots() -> void:
	_shots.clear()
	if RunState.build == null:
		return
	for w: Dictionary in RunState.build.get_weapons():
		if WeaponDefs.get_type(String(w["id"])) != "gun":
			continue
		var back: bool = p._dash_dir.dot(p.get_aim_dir()) < -0.2 # 往后退着打，多打两枪
		var n: int = 5 if back else 3
		for i: int in range(n):
			_shots.append({"id": w["id"], "lv": w["level"], "evo": w["evolved"], "t": 0.05 + 0.08 * float(i)})
		_count("gun_back" if back else "gun")
		if back:
			FX.spawn_popup(p.global_position + Vector3(0.0, 2.2, 0.0), "后滑射击", false, WeaponDefs.get_weapon_accent_color(String(w["id"]), false))


func _dash_attack() -> void:
	if RunState.build == null:
		return
	var ham: Dictionary = {}
	var swing: Dictionary = {}
	for w: Dictionary in RunState.build.get_weapons():
		if String(w["id"]) == "sledgehammer":
			ham = w
		elif WeaponDefs.get_type(String(w["id"])) == "swing":
			swing = w
	if ham.is_empty() and swing.is_empty():
		_move_left = 0.0
		return
	if mode == "skate" and p._dash_timer > p._dash_current_duration - 0.12:
		return # 滑板先滑起来再出招
	if ham.is_empty() and mode in ["plain", "truck", "grapple"] and p._dash_timer > p._dash_current_duration * 0.3:
		return # 冲刺斩等冲到头再划，一刀划满整段路
	_move_left = 0.0
	_alt = not _alt
	if not ham.is_empty() and (swing.is_empty() or _alt):
		_jump_slam(ham)
	else:
		_dash_slash(swing)


func _weapon_dmg(w: Dictionary, mult: float) -> int:
	var st: Dictionary = WeaponDefs.get_level_stats(String(w["id"]), int(w["level"]), bool(w["evolved"]))
	var d: int = RunState.build.compute_attack_damage(int(st["damage"]))
	return maxi(1, roundi(float(d) * mult))


func _jump_slam(w: Dictionary) -> void:
	_count("jump_slam")
	var wid: String = String(w["id"])
	var evo: bool = bool(w["evolved"])
	var d: int = _weapon_dmg(w, 2.0)
	_swing_pose(w, 0.34, "")
	_start_hop(0.27, 1.7, func() -> void:
		var at: Vector3 = p.global_position + p.get_aim_dir() * 1.0
		FX.spawn_p5_slam(at, 2.9, evo)
		FX.spawn_dust(at + Vector3(0.0, 0.2, 0.0), Vector3.UP, 20, Palette.RUBBLE_DUST, Vector3(1.0, 0.25, 1.0))
		FX.trigger_hitstop(0.06)
		FX.add_trauma(0.42)
		SFX.play("sledge_slam", 1.0, 0.92)
		FX.spawn_popup(at + Vector3(0.0, 2.2, 0.0), "跳砸 %d" % d, true, Color(1.0, 0.78, 0.34))
		_g()._hurt_area(at, 2.9, wid, d, 3.4, 1.2, "", Color.TRANSPARENT, d * 3)
		if WeaponMods.has(wid, "aftershock"):
			_g().aftershock(at, maxi(1, roundi(float(d) * 0.4)), 3.0, evo))


func _dash_slash(w: Dictionary) -> void:
	_count("dash_slash")
	var wid: String = String(w["id"])
	var evo: bool = bool(w["evolved"])
	var d: int = _weapon_dmg(w, 2.6)
	var aim: Vector3 = p.get_aim_dir()
	var a: Vector3 = p._dash_start_pos if GadgetWeapons._flat(p._dash_start_pos, p.global_position) < 9.0 else p.global_position - p._dash_dir * 3.0
	var b: Vector3 = p.global_position + aim * 1.6
	_swing_pose(w, 0.26, "slash_spin")
	var gold: Color = Palette.WEAPON_EVOLVED_GOLD if evo else HitFeel.slash_colors()[0]
	_cut(a + Vector3(0.0, 0.95, 0.0), b + Vector3(0.0, 0.95, 0.0), 0.34, gold)
	SFX.play("katana_slash", -1.0, 1.05)
	var g: GadgetWeapons = _g()
	var h: SkillBase = g._hitter
	var dir: Vector3 = h.get_flat_dir(a, b, aim)
	var half: float = GadgetWeapons._flat(a, b) * 0.5
	var mid: Vector3 = (a + b) * 0.5
	var n: int = 0
	for cop: Police in h.police_in_radius(mid, half + 1.4):
		if p._dist_point_to_seg_xz(cop.global_position, a, b) <= 1.4:
			g._hurt_cop(cop, wid, d, dir, 2.0, 0.6, "冲刺斩 %d" % d, gold)
			n += 1
	for bs: Node3D in g._bosses_in(mid, half + 1.0):
		var near: Vector2 = Geometry2D.get_closest_point_to_segment(Vector2(bs.global_position.x, bs.global_position.z), Vector2(a.x, a.z), Vector2(b.x, b.z))
		if g._bosses_in(Vector3(near.x, bs.global_position.y, near.y), 1.3).has(bs):
			g._hurt_boss(bs, wid, d, dir)
			FX.spawn_popup(bs.global_position + Vector3(0.0, 2.7, 0.0), "冲刺斩 %d" % d, true, gold)
			n += 1
	h.hit_breakables_and_walls_in_radius(p.global_position + aim * 0.8, 1.5, d * 2, d, 1.6)
	for pv: Variant in p.get_tree().get_nodes_in_group(&"projectiles"): # 路上的子弹一并弹回去
		if g.more._edible(pv) and p._dist_point_to_seg_xz((pv as Node3D).global_position, a, b) < 1.5 and (pv as Node).has_method("parry"):
			(pv as Node).call("parry", aim, p.get_aim_world_pos(), false, p)
			_count("slash_parry")
	if n > 0:
		FX.trigger_hitstop(0.05)
		FX.add_trauma(0.24)


func _swing_pose(w: Dictionary, dur: float, arc: String) -> void:
	var wid: String = String(w["id"])
	p._active_melee_id = wid
	p._active_melee_evolved = bool(w["evolved"])
	p._bat_anim_timer = dur
	p._weapon_cooldowns[wid] = maxf(float(p._weapon_cooldowns.get(wid, 0.0)), 0.18)
	if p._char_sprite != null:
		p._char_sprite.set_aim_dir(p.get_aim_dir())
		p._char_sprite.set_held_weapon(wid, bool(w["evolved"]))
		p._char_sprite.play("swing", dur)
	if arc != "":
		p._swing_arc_kind = arc
		p._swing_arc_duration = dur
		p._swing_arc_timer = dur
		p._swing_arc_yaw = p._aim_yaw
		p._swing_arc_dir = p.get_aim_dir()
		p._swing_arc_gold = false
		p._swing_arc_evolved = bool(w["evolved"])
		p._swing_arc_scale = 1.25


## 一道划过去的口子：两头尖中间粗，黑边 + 颜色 + 白芯
func _cut(a: Vector3, b: Vector3, width: float, col: Color) -> void:
	var host: Node3D = _g()._world()
	var cam: Camera3D = p.get_viewport().get_camera_3d()
	if host == null or cam == null or a.distance_to(b) < 0.3:
		return
	var side: Vector3 = (b - a).cross(cam.global_basis.z).normalized()
	var im := ImmediateMesh.new()
	for layer: Array in [[1.35, Color(0.1, 0.06, 0.1, 0.95), 14], [1.0, col, 15], [0.42, Color(1.0, 1.0, 0.96), 16]]:
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, GadgetMore._flat_mat(layer[1], int(layer[2])))
		for i: int in range(13):
			var k: float = float(i) / 12.0
			var w: float = width * float(layer[0]) * pow(sin(k * PI), 0.6) * lerpf(0.45, 1.0, k)
			var c: Vector3 = a.lerp(b, k)
			im.surface_add_vertex(c - side * w)
			im.surface_add_vertex(c + side * w)
		im.surface_end()
	var m := MeshInstance3D.new()
	m.mesh = im
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(m)
	m.global_transform = Transform3D.IDENTITY
	var tw: Tween = m.create_tween()
	tw.tween_interval(0.11)
	tw.tween_callback(m.hide)
	tw.tween_interval(0.03)
	tw.tween_callback(m.show)
	tw.tween_interval(0.05)
	tw.tween_callback(m.queue_free)
