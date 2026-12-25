class_name NailongFamilyCombos
extends Node3D
## 三阶段 v3：奶家连携技状态机（13 招，沿用修正 3 三段式出招、预警=判定、距离感知选招、同招不连出）。
## 奶家人均以临时演员（NailongFamily）出场完成连携效果后退场，全程只有奶蛙本体一个 Boss。

signal combo_started(id: String)
signal combo_stage_changed(id: String, stage_name: String)
signal combo_impact(id: String)

enum Stage {
	IDLE = 0,
	WINDUP = 1,
	ACTIVE = 2,
	RECOVERY = 3,
	STAGGER = 4,
}

const ALL_COMBOS: Array[String] = [
	"bean_bomb",
	"egg_boomerang",
	"poop_dog",
	"sigma_charge",
	"chicken_bomb",
	"rabbit_hops",
	"fish_ambush",
	"rivals_orbit",
	"cat_ambush",
	"tea_splash",
	"bottle_feed",
	"dou_nai_echo",
	"family_finale",
]

const REGULAR_COMBOS: Array[String] = [
	"bean_bomb",
	"egg_boomerang",
	"poop_dog",
	"sigma_charge",
	"chicken_bomb",
	"rabbit_hops",
	"fish_ambush",
	"rivals_orbit",
	"cat_ambush",
	"tea_splash",
]

const CLOSE_COMBOS: Array[String] = [
	"sigma_charge",
	"tea_splash",
	"cat_ambush",
	"rivals_orbit",
]

const FAR_COMBOS: Array[String] = [
	"bean_bomb",
	"egg_boomerang",
	"poop_dog",
	"chicken_bomb",
	"rabbit_hops",
	"fish_ambush",
	"rivals_orbit",
]

const COMBO_NAMES: Dictionary = {
	"bean_bomb": "连携 · 奶豆爆弹",
	"egg_boomerang": "连携 · 奶蛋回旋",
	"poop_dog": "连携 · 奶屎奶狗",
	"sigma_charge": "连携 · 西格玛冲锋",
	"chicken_bomb": "连携 · 奶鸡轰炸",
	"rabbit_hops": "连携 · 奶兔三连跳",
	"fish_ambush": "连携 · 奶鱼潜袭",
	"rivals_orbit": "连携 · 冤家绕圈",
	"cat_ambush": "连携 · 奶猫暗袭",
	"tea_splash": "连携 · 奶茶泼洒",
	"bottle_feed": "连携 · 奶瓶喂奶",
	"dou_nai_echo": "连携 · 豆奶复读",
	"family_finale": "终结技 · 全家福！",
}

var boss: Node3D
var player: Node3D
var sprite_pivot: Node3D
var sprite: Sprite3D
var caption: Label3D
var ground_shadow: MeshInstance3D
var ground_shadow_outer: MeshInstance3D
var base_dust_root: Node3D

var enabled: bool = true
var current: String = ""
var _exec_combo: String = "" # 豆奶复读时指向实际执行的上一招
var stage: int = Stage.IDLE
var stage_timer: float = 0.0
var stage_dur: float = 0.0
var cooldown: float = 0.5
var _t: float = 0.0

var last_combo: String = ""
var last_echoable_combo: String = ""
var last_echoed_combo: String = ""
var _combo_staleness: Dictionary = {}
var _bottle_cd: float = 0.0
var _finale_used: bool = false
var _speed_mult: float = 1.0

# 奶瓶打断状态（供测试与演出读取）
var active_bottle: NailongFamily = null
var bottle_interrupted: bool = false
var bottle_heal_count: int = 0

# 运行时演员、预警与临时特效节点管理
var _active_warnings: Array[Node3D] = []
var _cameos: Array[NailongFamily] = []
var _aux_nodes: Array[Node3D] = []
var _shoulder_actor: NailongFamily = null

# 招式状态字段
var _dir: Vector3 = Vector3.FORWARD
var _origin: Vector3 = Vector3.ZERO
var _aim: Vector3 = Vector3.ZERO
var _hit_once: bool = false
var _hit_tick: float = 0.0
var _sub_step: int = 0
var _sub_timer: float = 0.0
var _points: Array[Vector3] = []
var _flags: Array[bool] = []
var _egg_lanes: Array[Dictionary] = []
var _rivals_center: Vector3 = Vector3.ZERO
var _rivals_gap_angle: float = 0.0
var _rivals_ring: NailongAttacks.RingGapWarningNode = null
var _cat_actor: NailongFamily = null
var _cat_origin: Vector3 = Vector3.ZERO
var _cat_dir: Vector3 = Vector3.FORWARD
var _sigma_actor: NailongFamily = null
var _rabbit_actor: NailongFamily = null
var _rabbit_from: Vector3 = Vector3.ZERO
var _rabbit_to: Vector3 = Vector3.ZERO
var _fish_actor: NailongFamily = null
var _chicken_actor: NailongFamily = null
var _dog_actor: NailongFamily = null
var _rivals_shu: NailongFamily = null
var _rivals_fen: NailongFamily = null
var _tea_actor: NailongFamily = null
var _finale_slam_done: bool = false
var _finale_ring_pos: Vector3 = Vector3.ZERO

# 程序化动画
var _base_pitch: float = 0.0
var gait := NaiGait.new()
var _vis_y: float = 0.0
var _vis_scale: Vector3 = Vector3.ONE
var _vis_tilt_z: float = 0.0
var _vis_lean_x: float = 0.0
var _facing_left: bool = false


func setup(p_boss: Node3D, p_player: Node3D, p_sprite: Sprite3D, p_pivot: Node3D, p_anchors: Dictionary = {}) -> void:
	boss = p_boss
	player = p_player
	sprite = p_sprite
	sprite_pivot = p_pivot
	_base_pitch = -deg_to_rad(Tuning.CAMERA_PITCH_DEG * Tuning.NAILONG_SPRITE_PITCH_RATIO)
	for id: String in ALL_COMBOS:
		_combo_staleness[id] = 0
	if not p_anchors.is_empty():
		ground_shadow = p_anchors.get("shadow", null)
		ground_shadow_outer = p_anchors.get("shadow_outer", null)
		base_dust_root = p_anchors.get("dust_root", null)
	caption = NailongVisual.label(boss, "", Tuning.NAILONG_HEIGHT + (2.5 if NaiFx.on() else 1.05)) # 立体金身更高，字别压在脸上
	caption.modulate = P5Theme.CREAM
	cooldown = 0.45


func _exit_tree() -> void:
	clear_warnings()
	clear_actors()


func clear_warnings() -> void:
	for w: Node3D in _active_warnings:
		if is_instance_valid(w):
			w.queue_free()
	_active_warnings.clear()
	_rivals_ring = null


func clear_actors() -> void:
	for c: NailongFamily in _cameos:
		if is_instance_valid(c):
			c.queue_free()
	_cameos.clear()
	for a: Node3D in _aux_nodes:
		if is_instance_valid(a):
			a.queue_free()
	_aux_nodes.clear()
	if is_instance_valid(_shoulder_actor):
		_shoulder_actor.queue_free()
	_shoulder_actor = null
	active_bottle = null
	_cat_actor = null
	_sigma_actor = null
	_rabbit_actor = null
	_fish_actor = null
	_chicken_actor = null
	_dog_actor = null
	_rivals_shu = null
	_rivals_fen = null
	_tea_actor = null


func despawn_cameos_soft() -> void:
	for c: NailongFamily in _cameos:
		if is_instance_valid(c):
			c.pop_out_and_free()
	_cameos.clear()
	for a: Node3D in _aux_nodes:
		if is_instance_valid(a):
			a.queue_free()
	_aux_nodes.clear()
	if is_instance_valid(_shoulder_actor):
		_shoulder_actor.pop_out_and_free()
		_shoulder_actor = null
	active_bottle = null


func get_active_warnings() -> Array[Node3D]:
	var alive: Array[Node3D] = []
	for w: Node3D in _active_warnings:
		if is_instance_valid(w):
			alive.append(w)
	_active_warnings = alive
	return alive


func get_stage_name() -> String:
	match stage:
		Stage.IDLE:
			return "idle"
		Stage.WINDUP:
			return "windup"
		Stage.ACTIVE:
			return "active"
		Stage.RECOVERY:
			return "recovery"
		Stage.STAGGER:
			return "stagger"
	return "idle"


func is_telegraphing_near(pos: Vector3) -> bool:
	if stage == Stage.IDLE or stage == Stage.RECOVERY or stage == Stage.STAGGER:
		return false
	return Vector2(pos.x - _aim.x, pos.z - _aim.z).length() <= 6.5


func reset_to_idle(custom_gap: float = -1.0) -> void:
	clear_warnings()
	despawn_cameos_soft()
	current = ""
	_exec_combo = ""
	_speed_mult = 1.0
	stage = Stage.IDLE
	stage_timer = 0.0
	stage_dur = 0.0
	cooldown = custom_gap if custom_gap >= 0.0 else Tuning.NAILONG_P3_COMBO_GAP
	_vis_y = 0.0
	_vis_scale = Vector3.ONE
	_vis_tilt_z = 0.0
	_vis_lean_x = 0.0
	if is_instance_valid(caption):
		caption.text = ""
	NailongVisual.set_texture(sprite, "phase3", Tuning.NAILONG_HEIGHT)


# ===================== 距离感知选招（同招不连出 + 低血量特殊招） =====================

func choose_next_combo(dist_to_player: float) -> String:
	# 1. 低血量触发一次终结技：全家福
	if not _finale_used and is_instance_valid(boss) and boss.hp <= int(float(boss.max_hp) * Tuning.NAILONG_P3_FINALE_HP_RATIO):
		return "family_finale"
	# 2. 半血以下优先穿插一次奶瓶喂奶（不连出）
	if _bottle_cd <= 0.0 and last_combo != "bottle_feed" and is_instance_valid(boss) and boss.hp <= int(float(boss.max_hp) * Tuning.NAILONG_P3_BOTTLE_HP_RATIO):
		return "bottle_feed"

	var pool: Array[String] = []
	var base_pool: Array[String] = CLOSE_COMBOS if dist_to_player < Tuning.NAILONG_P3_CLOSE_RANGE else FAR_COMBOS
	for id: String in base_pool:
		if id != last_combo:
			pool.append(id)
	# 若已有上一招可复读且上一招不是复读，则按权重加入豆奶复读
	if not last_echoable_combo.is_empty() and last_combo != "dou_nai_echo":
		pool.append("dou_nai_echo")
	if pool.is_empty():
		pool.append("sigma_charge" if last_combo != "sigma_charge" else "bean_bomb")

	var total_w: float = 0.0
	var weights: Array[float] = []
	for id: String in pool:
		var stale: int = int(_combo_staleness.get(id, 0))
		var w: float = 1.0 + float(stale) * 0.55
		if id == "dou_nai_echo":
			w = clampf(0.45 + float(stale) * 0.20, 0.45, 2.2)
		weights.append(w)
		total_w += w
	var roll: float = randf() * total_w
	var acc: float = 0.0
	for i: int in range(pool.size()):
		acc += weights[i]
		if roll <= acc:
			return pool[i]
	return pool[pool.size() - 1]


func _register_warning(node: Node3D) -> Node3D:
	if node != null:
		_active_warnings.append(node)
	return node


func _spawn_cameo(id: String, pos: Vector3, height: float = -1.0, hp_val: int = 0, show_hp_bar: bool = false, show_label: bool = true) -> NailongFamily:
	var c := NailongFamily.new()
	get_tree().current_scene.add_child(c)
	c.setup_cameo(id, boss, _ground_pos(pos), height, hp_val, show_hp_bar, show_label)
	_cameos.append(c)
	return c


func _ground_pos(pos: Vector3) -> Vector3:
	if is_instance_valid(boss) and boss.has_method("clamp_position"):
		return boss.call("clamp_position", pos) as Vector3
	return Vector3(pos.x, FX.sample_ground_y(pos, Tuning.BLOCK_ROAD_Y), pos.z)


func _dir_to_player(from_pos: Vector3) -> Vector3:
	if not is_instance_valid(player):
		return Vector3.FORWARD
	var d := Vector3(player.global_position.x - from_pos.x, 0.0, player.global_position.z - from_pos.z)
	return d.normalized() if d.length_squared() > 0.001 else Vector3.FORWARD


func _scaled(sec: float) -> float:
	return maxf(0.12, sec / maxf(_speed_mult, 0.5))


func _hit_player_damage(dmg: int, from_pos: Vector3, knockback: float = 2.4) -> void:
	if not is_instance_valid(player):
		return
	player.call("take_damage", dmg, from_pos, knockback, 0.0, 1.0, false, "nailong_combo")


# ===================== 启动连携技 =====================

func begin(id: String) -> void:
	clear_warnings()
	clear_actors()
	current = id
	last_combo = id
	for k: String in ALL_COMBOS:
		_combo_staleness[k] = 0 if k == id else (int(_combo_staleness.get(k, 0)) + 1)

	_speed_mult = 1.0
	_exec_combo = id
	_origin = boss.global_position
	_dir = _dir_to_player(_origin)
	_aim = _ground_pos(player.global_position) if is_instance_valid(player) else _origin + Vector3(0.0, 0.0, 4.0)
	_hit_once = false
	_hit_tick = 0.0
	_sub_step = 0
	_sub_timer = 0.0
	_points.clear()
	_flags.clear()
	_egg_lanes.clear()
	bottle_interrupted = false
	bottle_heal_count = 0
	_finale_slam_done = false

	if id == "dou_nai_echo":
		var target_echo: String = last_echoable_combo if not last_echoable_combo.is_empty() else "rabbit_hops"
		last_echoed_combo = target_echo
		_exec_combo = target_echo
		_speed_mult = Tuning.NAILONG_P3_DOU_NAI_SPEED_MULT
		# 豆奶趴在奶蛙肩上同步复读
		_shoulder_actor = NailongFamily.new()
		get_tree().current_scene.add_child(_shoulder_actor)
		_shoulder_actor.setup_cameo("dou_nai", boss, boss.global_position + Vector3(1.15, 2.55, 0.25), 1.45, 0, false, true)
		_shoulder_actor.set_sprite_height_offset(2.2)
		if is_instance_valid(caption):
			caption.text = "豆奶复读：%s！" % String(COMBO_NAMES.get(target_echo, target_echo)).replace("连携 · ", "")
		FX.spawn_popup(boss.global_position + Vector3.UP * (Tuning.NAILONG_HEIGHT + 0.6), "学你！复读加速！", true, Color.GOLD)
	else:
		if id in REGULAR_COMBOS:
			last_echoable_combo = id
		if id == "family_finale":
			_finale_used = true
		if id == "bottle_feed":
			_bottle_cd = Tuning.NAILONG_P3_BOTTLE_COOLDOWN
		if is_instance_valid(caption):
			caption.text = String(COMBO_NAMES.get(id, id))

	_facing_left = _dir.x < -0.1
	if is_instance_valid(sprite):
		sprite.flip_h = _facing_left

	_enter_windup_for(_exec_combo)
	combo_started.emit(current)
	combo_stage_changed.emit(current, "windup")


# ===================== 各招蓄力预警（WINDUP，保证 13 招全部有预警节点） =====================

# ===================== 连携技音效（起手 + 出招，每招一组） =====================
# [起手音效, 音量偏移, 音高, 出招音效, 音量偏移, 音高]
const COMBO_SFX: Dictionary = {
	"bean_bomb": ["bomb_throw", 1.0, 1.25, "bomb_bounce", 0.5, 1.1],
	"egg_boomerang": ["whoosh", 1.0, 0.9, "flail_whirl", 1.0, 1.2],
	"poop_dog": ["dog_bark", 1.5, 1.2, "dog_bark", 1.5, 1.0],
	"sigma_charge": ["enemy_windup", 1.0, 0.8, "dash_whoosh", 2.0, 0.85],
	"chicken_bomb": ["bomb_beep", 1.0, 1.3, "rocket_launch", 0.5, 1.3],
	"rabbit_hops": ["bomb_jump_whoosh", 0.5, 1.3, "land_thud", 1.0, 1.2],
	"fish_ambush": ["cicada_escape", 0.0, 0.7, "fish_slap", 1.5, 1.0],
	"rivals_orbit": ["nailong_laugh_short", 0.5, 1.25, "flail_whirl", 1.0, 0.9],
	"cat_ambush": ["maodie_hiss", 0.5, 1.2, "maodie_claw", 1.5, 1.1],
	"tea_splash": ["molotov_throw", 1.0, 1.1, "glass_break", 0.5, 1.2],
	"bottle_feed": ["item_popup", 1.0, 0.9, "card_gold", 0.0, 1.0],
	"dou_nai_echo": ["nailong_laugh_short", 1.0, 1.4, "nailong_laugh_short", 0.5, 1.6],
	"family_finale": ["nailong_laugh_long", 2.0, 1.0, "siren", -2.0, 1.1],
}


func _play_combo_sfx(exec_id: String, is_windup: bool) -> void:
	var e: Array = COMBO_SFX.get(exec_id, [])
	if e.size() < 6:
		return
	var o: int = 0 if is_windup else 3
	SFX.play(String(e[o]), float(e[o + 1]), float(e[o + 2]))


func _enter_windup_for(exec_id: String) -> void:
	stage = Stage.WINDUP
	stage_timer = 0.0
	var scene: Node = get_tree().current_scene
	_play_combo_sfx(exec_id, true)

	match exec_id:
		"bean_bomb":
			stage_dur = _scaled(0.75)
			# 选 6 个落点（1 个瞄准玩家，其余围绕战斗区散落），先出小红圈预警
			_points.append(_aim)
			for i: int in range(5):
				var ang: float = float(i) * TAU / 5.0 + randf_range(-0.28, 0.28)
				var rad: float = randf_range(3.2, 7.6)
				_points.append(_ground_pos(_aim + Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)))
			for pt: Vector3 in _points:
				_flags.append(false)
				var cw := MaodieAttacks.BossCircleWarningNode.new()
				scene.add_child(cw)
				cw.global_position = Vector3(pt.x, pt.y + 0.06, pt.z)
				cw.setup_circle(2.05, _scaled(1.45), NailongAttacks.WARN_RED, true)
				_register_warning(cw)
			FX.spawn_popup(boss.global_position + Vector3.UP * Tuning.NAILONG_HEIGHT, "嘣——！", false, Color.GOLD)

		"egg_boomerang":
			stage_dur = _scaled(0.72)
			var base_yaw: float = atan2(_dir.x, _dir.z)
			for deg_off: float in [-24.0, 0.0, 24.0]:
				var ang: float = base_yaw + deg_to_rad(deg_off)
				var lane_dir := Vector3(sin(ang), 0.0, cos(ang)).normalized()
				var end_pt: Vector3 = _ground_pos(_origin + lane_dir * 11.2)
				var seg_len: float = maxf(4.0, Vector2(end_pt.x - _origin.x, end_pt.z - _origin.z).length())
				var lw := MaodieAttacks.ChargeLineWarningNode.new()
				scene.add_child(lw)
				lw.global_position = Vector3(_origin.x, _origin.y + 0.06, _origin.z)
				lw.setup_line(1.65, seg_len, lane_dir, _scaled(1.85))
				_register_warning(lw)
				_egg_lanes.append({
					"dir": lane_dir,
					"len": seg_len,
					"actor": null,
					"hit_out": false,
					"hit_back": false,
					"shattered": false,
				})

		"poop_dog":
			stage_dur = _scaled(0.78)
			var perp := Vector3(-_dir.z, 0.0, _dir.x)
			var p1: Vector3 = _ground_pos(_aim + perp * 3.8 - _dir * 1.2)
			var p2: Vector3 = _ground_pos(_aim)
			var p3: Vector3 = _ground_pos(_aim - perp * 4.0 + _dir * 1.5)
			_points = [p1, p2, p3]
			for pt: Vector3 in _points:
				var cw := MaodieAttacks.BossCircleWarningNode.new()
				scene.add_child(cw)
				cw.global_position = Vector3(pt.x, pt.y + 0.06, pt.z)
				cw.setup_circle(1.85, _scaled(1.2), Color(0.96, 0.78, 0.14), false)
				_register_warning(cw)
			# 连线预警（奶狗依次追逐每坨奶屎的冲撞路径）
			var chain_pts: Array[Vector3] = [_origin, p1, p2, p3]
			for i: int in range(chain_pts.size() - 1):
				var a: Vector3 = chain_pts[i]
				var b: Vector3 = chain_pts[i + 1]
				var seg := Vector3(b.x - a.x, 0.0, b.z - a.z)
				var slen: float = maxf(1.2, seg.length())
				var sdir: Vector3 = seg.normalized() if slen > 0.05 else Vector3.FORWARD
				var lw := MaodieAttacks.ChargeLineWarningNode.new()
				scene.add_child(lw)
				lw.global_position = Vector3(a.x, a.y + 0.05, a.z)
				lw.setup_line(1.75, slen, sdir, _scaled(2.1))
				_register_warning(lw)

		"sigma_charge":
			stage_dur = _scaled(0.78)
			var side := Vector3(-_dir.z, 0.0, _dir.x)
			_sigma_actor = _spawn_cameo("xigema_nai", _origin + side * 2.15, Tuning.NAILONG_P3_CAMEO_SCALE_BIG)
			var cone := MaodieAttacks.ConeWarningNode.new()
			scene.add_child(cone)
			cone.global_position = Vector3(_origin.x, _origin.y + 0.06, _origin.z)
			cone.setup_cone(8.6, 34.0, _dir, stage_dur, NailongAttacks.WARN_RED)
			_register_warning(cone)
			var lw := MaodieAttacks.ChargeLineWarningNode.new()
			scene.add_child(lw)
			lw.global_position = Vector3(_origin.x, _origin.y + 0.05, _origin.z)
			lw.setup_line(4.4, 8.6, _dir, stage_dur)
			_register_warning(lw)

		"chicken_bomb":
			stage_dur = _scaled(0.72)
			var line_dir := _dir
			var start_pt := _ground_pos(_aim - line_dir * 5.2)
			for i: int in range(5):
				var pt := _ground_pos(start_pt + line_dir * (float(i) * 2.65))
				_points.append(pt)
				_flags.append(false)
				var cw := MaodieAttacks.BossCircleWarningNode.new()
				scene.add_child(cw)
				cw.global_position = Vector3(pt.x, pt.y + 0.06, pt.z)
				cw.setup_circle(2.1, _scaled(1.5 + float(i) * 0.14), NailongAttacks.WARN_RED, true)
				_register_warning(cw)
			_chicken_actor = _spawn_cameo("nai_ji", _origin + Vector3(0.0, 0.0, 0.0), Tuning.NAILONG_P3_CAMEO_SCALE_STD)
			_chicken_actor.set_sprite_height_offset(2.4)

		"rabbit_hops":
			stage_dur = _scaled(0.68)
			var first_hop := _ground_pos(_origin.lerp(_aim, 0.42))
			var second_hop := _ground_pos(_origin.lerp(_aim, 0.74))
			var third_hop := _ground_pos(_aim)
			_points = [first_hop, second_hop, third_hop]
			_rabbit_actor = _spawn_cameo("nai_tu", _origin + _dir * 1.1, Tuning.NAILONG_P3_CAMEO_SCALE_STD)
			_spawn_rabbit_warning(first_hop, _scaled(0.85))

		"fish_ambush":
			stage_dur = _scaled(0.70)
			var swim_dir := _dir
			var swim_len := maxf(3.0, Vector2(_aim.x - _origin.x, _aim.z - _origin.z).length())
			var lw := MaodieAttacks.ChargeLineWarningNode.new()
			scene.add_child(lw)
			lw.global_position = Vector3(_origin.x, _origin.y + 0.05, _origin.z)
			lw.setup_line(1.5, swim_len, swim_dir, _scaled(1.45))
			_register_warning(lw)
			var cw := MaodieAttacks.BossCircleWarningNode.new()
			scene.add_child(cw)
			cw.global_position = Vector3(_aim.x, _aim.y + 0.06, _aim.z)
			cw.setup_circle(2.65, _scaled(1.55), Color(0.16, 0.78, 1.0), true)
			_register_warning(cw)
			_fish_actor = _spawn_cameo("nai_yu", _origin + _dir * 1.2, Tuning.NAILONG_P3_CAMEO_SCALE_STD)
			_fish_actor.set_tint(Color(0.55, 0.88, 1.0, 0.55))

		"rivals_orbit":
			stage_dur = _scaled(0.75)
			_rivals_center = _aim
			_rivals_gap_angle = atan2(_origin.z - _aim.z, _origin.x - _aim.x) + PI
			_rivals_ring = NailongAttacks.RingGapWarningNode.new()
			scene.add_child(_rivals_ring)
			_rivals_ring.global_position = Vector3(_rivals_center.x, _rivals_center.y + 0.07, _rivals_center.z)
			_rivals_ring.setup_ring_gap(7.0, 1.05, _rivals_gap_angle, deg_to_rad(36.0), _scaled(2.3), NailongAttacks.WARN_RED)
			_register_warning(_rivals_ring)
			_rivals_shu = _spawn_cameo("nai_shu", _rivals_center + Vector3(7.0, 0.0, 0.0), Tuning.NAILONG_P3_CAMEO_SCALE_STD)
			_rivals_fen = _spawn_cameo("nai_fen", _rivals_center + Vector3(-7.0, 0.0, 0.0), Tuning.NAILONG_P3_CAMEO_SCALE_STD)
			FX.spawn_popup(boss.global_position + Vector3.UP * Tuning.NAILONG_HEIGHT, "你俩去！", false, Color.GOLD)

		"cat_ambush":
			stage_dur = _scaled(0.78)
			# 奶猫隐身潜伏在玩家身后，短暂闪现半透明轮廓 + 背后扇形预警
			var behind_dir := -_dir
			_cat_origin = _ground_pos(_aim + behind_dir * 2.2)
			_cat_dir = (_aim - _cat_origin)
			_cat_dir.y = 0.0
			_cat_dir = _cat_dir.normalized() if _cat_dir.length_squared() > 0.001 else _dir
			_cat_actor = _spawn_cameo("nai_mao", _cat_origin, Tuning.NAILONG_P3_CAMEO_SCALE_STD)
			_cat_actor.set_tint(Color(0.75, 0.82, 1.0, 0.36))
			var cone := MaodieAttacks.ConeWarningNode.new()
			scene.add_child(cone)
			cone.global_position = Vector3(_cat_origin.x, _cat_origin.y + 0.06, _cat_origin.z)
			cone.setup_cone(3.9, 52.0, _cat_dir, stage_dur, NailongAttacks.WARN_RED)
			_register_warning(cone)
			FX.spawn_popup(boss.global_position + Vector3.UP * Tuning.NAILONG_HEIGHT, "嘘——", false, Color(0.82, 0.88, 1.0))

		"tea_splash":
			stage_dur = _scaled(0.72)
			_tea_actor = _spawn_cameo("nai_cha", _origin + _dir * 1.35, Tuning.NAILONG_P3_CAMEO_SCALE_STD)
			var cone := MaodieAttacks.ConeWarningNode.new()
			scene.add_child(cone)
			cone.global_position = Vector3(_origin.x, _origin.y + 0.06, _origin.z)
			cone.setup_cone(7.2, 42.0, _dir, stage_dur, Color(0.98, 0.62, 0.16))
			_register_warning(cone)

		"bottle_feed":
			stage_dur = _scaled(0.62)
			var cw := MaodieAttacks.BossCircleWarningNode.new()
			scene.add_child(cw)
			cw.global_position = Vector3(_origin.x, _origin.y + 0.06, _origin.z)
			cw.setup_circle(3.4, _scaled(Tuning.NAILONG_P3_BOTTLE_DURATION + 0.7), Color(0.24, 0.92, 0.44), false)
			_register_warning(cw)
			# 生成带独立血条的可打断奶瓶
			var bottle_pos: Vector3 = _ground_pos(_origin + Vector3(2.35, 0.0, 1.15))
			active_bottle = _spawn_cameo("nai_ping", bottle_pos, 1.92, Tuning.NAILONG_P3_BOTTLE_HP, true, true)
			active_bottle.destroyed.connect(_on_bottle_destroyed)
			_spawn_heal_beam(bottle_pos, _origin)
			FX.spawn_popup(bottle_pos + Vector3.UP * 2.5, "快打掉奶瓶！", true, Color(0.35, 1.0, 0.55))

		"family_finale":
			stage_dur = _scaled(1.10)
			_finale_ring_pos = _aim
			# 四面八方冲场预警线 + 终结大红圈
			for i: int in range(6):
				var ang: float = float(i) * TAU / 6.0
				var edge_p := _ground_pos(_finale_ring_pos + Vector3(cos(ang) * 10.5, 0.0, sin(ang) * 10.5))
				var to_c := Vector3(_finale_ring_pos.x - edge_p.x, 0.0, _finale_ring_pos.z - edge_p.z)
				var slen := maxf(3.0, to_c.length())
				var lw := MaodieAttacks.ChargeLineWarningNode.new()
				scene.add_child(lw)
				lw.global_position = Vector3(edge_p.x, edge_p.y + 0.05, edge_p.z)
				lw.setup_line(1.8, slen, to_c.normalized(), _scaled(2.4))
				_register_warning(lw)
			var big_cw := MaodieAttacks.BossCircleWarningNode.new()
			scene.add_child(big_cw)
			big_cw.global_position = Vector3(_finale_ring_pos.x, _finale_ring_pos.y + 0.07, _finale_ring_pos.z)
			big_cw.setup_circle(4.8, _scaled(3.6), NailongAttacks.WARN_RED, true)
			_register_warning(big_cw)
			FX.spawn_popup(boss.global_position + Vector3.UP * (Tuning.NAILONG_HEIGHT + 0.6), "奶家全员 · 集合！！", true, Color.GOLD)


func _spawn_rabbit_warning(pt: Vector3, dur: float) -> void:
	var cw := MaodieAttacks.BossCircleWarningNode.new()
	get_tree().current_scene.add_child(cw)
	cw.global_position = Vector3(pt.x, pt.y + 0.06, pt.z)
	cw.setup_circle(2.35, dur, NailongAttacks.WARN_RED, true)
	_register_warning(cw)


func _spawn_heal_beam(from_p: Vector3, to_p: Vector3) -> void:
	if NaiFx.on():
		_aux_nodes.append(NaiFx.stream(from_p + Vector3.UP * 1.9, to_p + Vector3(0.3, 2.9, -1.2)))
		return
	var beam := MeshInstance3D.new()
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var diff := Vector3(to_p.x - from_p.x, 0.0, to_p.z - from_p.z)
	var dist := maxf(0.5, diff.length())
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.16
	cyl.bottom_radius = 0.22
	cyl.height = dist
	beam.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.32, 1.0, 0.56, 0.72)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	mat.emission = Color(0.24, 0.96, 0.48)
	mat.emission_energy_multiplier = 3.2
	beam.material_override = mat
	get_tree().current_scene.add_child(beam)
	var mid := from_p.lerp(to_p, 0.5) + Vector3.UP * 1.4
	beam.global_position = mid
	if diff.length_squared() > 0.001:
		beam.look_at(to_p + Vector3.UP * 1.4, Vector3.UP)
		beam.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	_aux_nodes.append(beam)


func _on_bottle_destroyed(_actor: NailongFamily) -> void:
	if current != "bottle_feed" and _exec_combo != "bottle_feed":
		return
	bottle_interrupted = true
	active_bottle = null
	clear_warnings()
	for a: Node3D in _aux_nodes:
		if is_instance_valid(a):
			a.queue_free()
	_aux_nodes.clear()
	stage = Stage.STAGGER
	stage_timer = 0.0
	stage_dur = Tuning.NAILONG_P3_BOTTLE_STAGGER_SEC
	if is_instance_valid(caption):
		caption.text = "喂奶被打断 · 硬直！"
	FX.spawn_popup(boss.global_position + Vector3.UP * (Tuning.NAILONG_HEIGHT + 0.5), "喂奶被打断！！", true, Color.GOLD)
	FX.spawn_sparks(boss.global_position + Vector3.UP * 2.0, Vector3.UP, 18, Palette.PARRY_GOLD)
	FX.add_trauma(0.38)
	SFX.play("glass_break", 1.5, 0.9)
	combo_stage_changed.emit(current, "stagger")


## 蛋壳碎一地、蛋液溅开
func _shells(pos: Vector3) -> void:
	if NaiFx.on():
		ChunkBurst.burst(NaiFx.layer(), NaiFx.ground(pos, 0.4), 12, [Color("#fdeac4"), Color("#fff6de"), Color("#e2b777")], 0.44, 5.0, 6.5, 0.5, 0.8)
		NaiFx.crown(pos, 1.9, 0.8, [Color("#d9741f"), Color("#ffb01f"), Color("#ffd766"), Color("#fff6de")])


func _on_egg_shattered(lane_idx: int, pos: Vector3) -> void:
	if lane_idx >= 0 and lane_idx < _egg_lanes.size():
		_egg_lanes[lane_idx]["shattered"] = true
	if not is_instance_valid(boss) or not is_instance_valid(player):
		return
	var frog := _spawn_cameo("xiao_nai_wa", pos, Tuning.NAILONG_P3_CAMEO_SCALE_MIN)
	FX.spawn_popup(pos + Vector3.UP * 2.0, "蹦出小奶蛙！", false, Color.GOLD)
	_shells(pos)
	var base_dir := _dir_to_player(pos)
	var base_yaw := atan2(base_dir.x, base_dir.z)
	for off_deg: float in [-18.0, 0.0, 18.0]:
		var ang := base_yaw + deg_to_rad(off_deg)
		var shot_dir := Vector3(sin(ang), 0.0, cos(ang)).normalized()
		var bullet := preload("res://boss/nailong_projectile.gd").new()
		get_tree().current_scene.add_child(bullet)
		bullet.setup(pos + Vector3.UP * 0.9, shot_dir, boss, 7)
		if not NaiFx.on():
			var sticker := NailongVisual.sticker(bullet, "family/xiao_nai_wa", 0.85, true)
			sticker.position.y = 0.0
	get_tree().create_timer(0.85).timeout.connect(func():
		if is_instance_valid(frog):
			frog.pop_out_and_free()
	)


# ===================== 进入出招阶段（ACTIVE） =====================

func _enter_active_for(exec_id: String) -> void:
	stage = Stage.ACTIVE
	stage_timer = 0.0
	_hit_once = false
	_hit_tick = 0.0
	_sub_step = 0
	_sub_timer = 0.0
	combo_stage_changed.emit(current, "active")
	_play_combo_sfx(exec_id, false)

	match exec_id:
		"bean_bomb":
			stage_dur = _scaled(1.55)
			for i: int in range(_points.size()):
				var bean := _spawn_cameo("nai_dou", _origin, Tuning.NAILONG_P3_CAMEO_SCALE_MIN, 0, false, i == 0)
				bean.set_meta("target_pt", _points[i])
				bean.set_meta("land_t", _scaled(0.45 + float(i) * 0.08))
				bean.set_meta("explode_t", _scaled(1.05 + float(i) * 0.09))
				bean.set_meta("exploded", false)

		"egg_boomerang":
			stage_dur = _scaled(1.85)
			for i: int in range(_egg_lanes.size()):
				var egg := _spawn_cameo("nai_dan", _origin, Tuning.NAILONG_P3_CAMEO_SCALE_MIN, Tuning.NAILONG_P3_EGG_HP, true, i == 1)
				var idx_cap: int = i
				egg.destroyed.connect(func(act: NailongFamily):
					_on_egg_shattered(idx_cap, act.global_position)
				)
				_egg_lanes[i]["actor"] = egg

		"poop_dog":
			stage_dur = _scaled(2.15)
			# 立刻把 3 坨奶屎放到落点生成黄色减速区，同时放出奶狗按顺序追逐
			for i: int in range(_points.size()):
				var pt: Vector3 = _points[i]
				var poop := _spawn_cameo("nai_shi", pt, Tuning.NAILONG_P3_CAMEO_SCALE_MIN, 0, false, i == 0)
				poop.set_meta("is_poop", true)
				var haz := preload("res://boss/nailong_hazard.gd").new()
				get_tree().current_scene.add_child(haz)
				haz.setup(pt, player, Color(0.95, 0.78, 0.16), 2.1, 0, Tuning.NAILONG_CALM_MULT)
			_dog_actor = _spawn_cameo("nai_gou", _origin, Tuning.NAILONG_P3_CAMEO_SCALE_STD)
			FX.spawn_popup(_origin + Vector3.UP * 2.4, "哈哈哈哈冲啊！", false, Color.GOLD)

		"sigma_charge":
			stage_dur = _scaled(0.62)
			FX.add_trauma(0.32)

		"chicken_bomb":
			stage_dur = _scaled(1.55)

		"rabbit_hops":
			stage_dur = _scaled(1.75)
			_rabbit_from = _origin
			_rabbit_to = _points[0] if not _points.is_empty() else _aim
			_sub_step = 0
			_sub_timer = 0.0

		"fish_ambush":
			stage_dur = _scaled(1.45)

		"rivals_orbit":
			stage_dur = _scaled(2.10)
			if is_instance_valid(_rivals_shu):
				FX.spawn_popup(_rivals_shu.global_position + Vector3.UP * 2.0, "这是我的！", false, Color.GOLD)
			if is_instance_valid(_rivals_fen):
				FX.spawn_popup(_rivals_fen.global_position + Vector3.UP * 2.0, "你又抢！", false, Color.GOLD)

		"cat_ambush":
			stage_dur = _scaled(0.45)
			if is_instance_valid(_cat_actor):
				_cat_actor.set_tint(Color.WHITE)
				_cat_actor.scale = Vector3(1.28, 1.28, 1.28)
			# 精确扇形爪击判定（与预警扇形完全一致）
			if is_instance_valid(player) and NailongAttacks.point_in_cone_xz(player.global_position, _cat_origin, _cat_dir, 3.9, 52.0):
				_hit_player_damage(12, _cat_origin, 3.2)
			FX.spawn_sparks(_cat_origin + _cat_dir * 1.5 + Vector3.UP * 1.0, _cat_dir, 14, NailongAttacks.WARN_RED)
			if NaiFx.on():
				for i: int in range(3): # 三道爪印
					SageFx.swoosh(_cat_origin + _cat_dir * (0.25 * i), _cat_dir, 3.9 - 0.5 * i, deg_to_rad(52.0), 1.0, Color("#e2401f") if i != 1 else Color("#fff1cf"), 0.7 + 0.45 * i, 0.13 + 0.03 * i)
			SFX.play("maodie_hiss", 1.0, 1.1)
			combo_impact.emit(current)
			clear_warnings()

		"tea_splash":
			stage_dur = _scaled(0.55)
			# 扇形滚烫奶茶冲击 + 留下 3 滩热奶茶持续烫伤区
			if is_instance_valid(player) and NailongAttacks.point_in_cone_xz(player.global_position, _origin, _dir, 7.2, 42.0):
				_hit_player_damage(11, _origin, 2.8)
			var base_yaw := atan2(_dir.x, _dir.z)
			for off_deg: float in [-24.0, 0.0, 24.0]:
				var ang := base_yaw + deg_to_rad(off_deg)
				var p_dir := Vector3(sin(ang), 0.0, cos(ang)).normalized()
				var pool_pt := _ground_pos(_origin + p_dir * 4.4)
				var haz := preload("res://boss/nailong_hazard.gd").new()
				get_tree().current_scene.add_child(haz)
				haz.setup(pool_pt, player, Color(0.88, 0.56, 0.22), 1.85, 3, 0.85)
			if NaiFx.on():
				NaiFx.crown(_origin, 7.2, 2.2, NaiFx.TEA, _dir, deg_to_rad(42.0), 0.62)
			else:
				MaodieAttacks.spawn_boss_ring(_origin + _dir * 2.8, 3.8, Color(0.95, 0.62, 0.22))
			combo_impact.emit(current)
			clear_warnings()

		"bottle_feed":
			stage_dur = _scaled(Tuning.NAILONG_P3_BOTTLE_DURATION)
			_sub_timer = 0.0

		"family_finale":
			stage_dur = _scaled(3.35)
			_sub_step = 0
			_sub_timer = 0.0


# ===================== 帧步进（WINDUP / ACTIVE / RECOVERY / STAGGER） =====================

func _physics_process(delta: float) -> void:
	if not is_instance_valid(boss) or not is_instance_valid(player) or boss.is_defeated() or RunState.run_ended:
		return
	_t += delta
	if _bottle_cd > 0.0:
		_bottle_cd = maxf(0.0, _bottle_cd - delta)

	if is_instance_valid(_shoulder_actor):
		var side_x: float = -1.15 if _facing_left else 1.15
		_shoulder_actor.global_position = boss.global_position + Vector3(side_x, 0.0, 0.22)
		_shoulder_actor.set_sprite_height_offset(2.45 + sin(_t * 12.0) * 0.16)

	if not enabled:
		_sync_visuals()
		return

	match stage:
		Stage.IDLE:
			_step_idle(delta)
		Stage.WINDUP:
			_step_windup(delta)
		Stage.ACTIVE:
			_step_active(delta)
			if stage == Stage.ACTIVE and _exec_combo in STROLL:
				_stroll(delta)
		Stage.RECOVERY:
			_step_recovery(delta)
		Stage.STAGGER:
			_step_stagger(delta)

	_sync_visuals()


## 家人在外面忙的时候，他自己踱着步指挥，不站桩；走得慢，照样打得着
const STROLL: Array[String] = ["bean_bomb", "egg_boomerang", "poop_dog", "chicken_bomb", "rabbit_hops", "fish_ambush", "cat_ambush", "tea_splash", "rivals_orbit"]
func _stroll(delta: float) -> void:
	var dx: float = player.global_position.x - boss.global_position.x
	if absf(dx) > 0.4:
		_facing_left = dx < 0.0
		if is_instance_valid(sprite):
			sprite.flip_h = _facing_left
	gait.step(boss, player, delta, Tuning.NAILONG_IDLE_CHASE_SPEED * 0.5, Tuning.NAILONG_IDLE_KEEP_DIST, "heavy")
	_vis_y = gait.y
	_vis_scale = gait.scale
	_vis_tilt_z = gait.tilt


func _step_idle(delta: float) -> void:
	cooldown -= delta
	var to_p := Vector3(player.global_position.x - boss.global_position.x, 0.0, player.global_position.z - boss.global_position.z)
	var dist := to_p.length()
	if dist > 0.2:
		_facing_left = to_p.x < -0.15
		if is_instance_valid(sprite):
			sprite.flip_h = _facing_left
	gait.step(boss, player, delta, Tuning.NAILONG_IDLE_CHASE_SPEED * 0.85, Tuning.NAILONG_IDLE_KEEP_DIST, "heavy")
	_vis_y = gait.y
	_vis_scale = gait.scale
	_vis_tilt_z = gait.tilt
	_vis_lean_x = 0.0
	if cooldown <= 0.0:
		var next_id := choose_next_combo(dist)
		begin(next_id)


func _step_windup(delta: float) -> void:
	stage_timer += delta
	var p: float = clampf(stage_timer / maxf(stage_dur, 0.01), 0.0, 1.0)
	if _exec_combo == "bottle_feed":
		_vis_scale = Vector3(lerpf(1.0, 1.18, p), lerpf(1.0, 0.78, p), 1.0)
		_vis_tilt_z = lerpf(0.0, -0.35, p)
	elif _exec_combo == "bean_bomb":
		_vis_scale = Vector3(1.0 + sin(p * PI) * 0.24, 1.0 - sin(p * PI) * 0.16, 1.0)
	else:
		_vis_scale = Vector3(lerpf(1.0, 1.16, p), lerpf(1.0, 0.84, p), 1.0)
		_vis_tilt_z = sin(p * 18.0) * 0.04
	if stage_timer >= stage_dur:
		_enter_active_for(_exec_combo)


func _step_active(delta: float) -> void:
	stage_timer += delta
	var p: float = clampf(stage_timer / maxf(stage_dur, 0.01), 0.0, 1.0)

	match _exec_combo:
		"bean_bomb":
			for c: NailongFamily in _cameos:
				if not is_instance_valid(c) or not c.has_meta("target_pt"):
					continue
				var pt: Vector3 = c.get_meta("target_pt") as Vector3
				var land_t: float = float(c.get_meta("land_t"))
				var exp_t: float = float(c.get_meta("explode_t"))
				if stage_timer <= land_t:
					var fp: float = clampf(stage_timer / maxf(land_t, 0.05), 0.0, 1.0)
					c.global_position = _origin.lerp(pt, fp)
					c.set_sprite_height_offset(sin(fp * PI) * 3.8)
				elif not bool(c.get_meta("exploded")):
					c.global_position = pt
					c.set_sprite_height_offset(0.0)
					var pulse: float = 1.0 + sin(stage_timer * 32.0) * 0.16
					c.scale = Vector3(pulse, pulse, pulse)
					if stage_timer >= exp_t:
						c.set_meta("exploded", true)
						if NailongAttacks.point_in_circle_xz(player.global_position, pt, 2.05):
							_hit_player_damage(9, pt, 2.6)
						MaodieAttacks.spawn_boss_ring(pt, 2.1, NailongAttacks.WARN_RED)
						NaiFx.crown(pt, 2.0, 1.4, [Color("#8a6a1c"), Color("#e8b62a"), Color("#ffe27a"), Color("#fffbe0")])
						FX.spawn_sparks(pt + Vector3.UP * 0.6, Vector3.UP, 10, Color.GOLD)
						SFX.play("bomb_explode", -3.0, 1.35)
						c.pop_out_and_free()
						combo_impact.emit(current)
			_vis_scale = Vector3(1.05, 0.96, 1.0)

		"egg_boomerang":
			var half_t: float = stage_dur * 0.5
			for lane: Dictionary in _egg_lanes:
				if bool(lane["shattered"]):
					continue
				var egg: NailongFamily = lane["actor"] as NailongFamily
				if not is_instance_valid(egg):
					continue
				var ldir: Vector3 = lane["dir"] as Vector3
				var llen: float = float(lane["len"])
				var going_out: bool = stage_timer <= half_t
				var frac: float = (stage_timer / maxf(half_t, 0.05)) if going_out else (1.0 - (stage_timer - half_t) / maxf(half_t, 0.05))
				frac = clampf(frac, 0.0, 1.0)
				egg.global_position = _ground_pos(_origin + ldir * (llen * frac))
				if is_instance_valid(egg.sprite):
					egg.sprite.rotation.z += delta * (9.0 if going_out else -9.0)
				var hit_key: String = "hit_out" if going_out else "hit_back"
				if not bool(lane[hit_key]) and Vector2(player.global_position.x - egg.global_position.x, player.global_position.z - egg.global_position.z).length() <= 1.25:
					lane[hit_key] = true
					_hit_player_damage(9, egg.global_position, 2.6)
					combo_impact.emit(current)

		"poop_dog":
			if is_instance_valid(_dog_actor) and _points.size() >= 3:
				var chain: Array[Vector3] = [_origin, _points[0], _points[1], _points[2]]
				var seg_f: float = p * 3.0
				var seg_idx: int = clampi(int(floorf(seg_f)), 0, 2)
				var seg_t: float = clampf(seg_f - float(seg_idx), 0.0, 1.0)
				var prev_p: Vector3 = _dog_actor.global_position
				_dog_actor.global_position = chain[seg_idx].lerp(chain[seg_idx + 1], seg_t)
				_dog_actor.set_sprite_height_offset(absf(sin(stage_timer * 18.0)) * 0.45)
				if not _hit_once and NailongAttacks.point_in_capsule_xz(player.global_position, prev_p, _dog_actor.global_position, 1.15):
					_hit_once = true
					_hit_player_damage(11, _dog_actor.global_position, 3.2)
					combo_impact.emit(current)

		"sigma_charge":
			var prev_b: Vector3 = boss.global_position
			var next_b: Vector3 = _ground_pos(_origin + _dir * (8.6 * p))
			boss.global_position = next_b
			var side := Vector3(-_dir.z, 0.0, _dir.x)
			if is_instance_valid(_sigma_actor):
				_sigma_actor.global_position = _ground_pos(next_b + side * 2.15)
				_sigma_actor.scale = Vector3(1.12, 0.94, 1.0)
			_vis_scale = Vector3(1.22, 0.88, 1.0)
			_vis_lean_x = 0.24
			_sub_timer += delta
			if _sub_timer > 0.12: # 两个壮汉并排冲，脚下地砖一路掀
				_sub_timer = 0.0
				if NaiFx.on():
					ChunkBurst.slabs(NaiFx.layer(), NaiFx.ground(next_b, 0.0), 1.8, HeroFx.stone(), 0.6, 0.3)
			if not _hit_once:
				var hit_cone := NailongAttacks.point_in_cone_xz(player.global_position, _origin, _dir, 8.6, 34.0)
				var hit_lane := NailongAttacks.point_in_capsule_xz(player.global_position, prev_b, next_b, 2.3)
				if hit_cone and hit_lane:
					_hit_once = true
					_hit_player_damage(14, next_b, 5.2)
					FX.add_trauma(0.45)
					NaiFx.crown(player.global_position, 2.4, 1.6, NaiFx.MILK, _dir, 1.2)
					SFX.play("dash_bonk", 2.0, 0.85)
					combo_impact.emit(current)

		"chicken_bomb":
			if _points.size() >= 2:
				var fly_start: Vector3 = _points[0] - _dir * 3.0
				var fly_end: Vector3 = _points[_points.size() - 1] + _dir * 3.5
				if is_instance_valid(_chicken_actor):
					_chicken_actor.global_position = fly_start.lerp(fly_end, p)
					_chicken_actor.set_sprite_height_offset(3.2 + sin(stage_timer * 20.0) * 0.35)
				for i: int in range(_points.size()):
					var trigger_p: float = 0.14 + float(i) * 0.17
					if not _flags[i] and p >= trigger_p:
						_flags[i] = true
						var pt: Vector3 = _points[i]
						var drop_egg := _spawn_cameo("nai_dan", pt, 1.25, 0, false, false)
						drop_egg.set_sprite_height_offset(2.4)
						var tw := drop_egg.create_tween()
						tw.tween_method(drop_egg.set_sprite_height_offset, 2.4, 0.0, 0.18)
						tw.finished.connect(func():
							if is_instance_valid(drop_egg):
								if is_instance_valid(player) and NailongAttacks.point_in_circle_xz(player.global_position, pt, 2.1):
									_hit_player_damage(10, pt, 2.8)
								MaodieAttacks.spawn_boss_ring(pt, 2.1, NailongAttacks.WARN_RED)
								FX.spawn_dust(pt, Vector3.UP, 8, Palette.RUBBLE_DUST, Vector3.ONE)
								_shells(pt)
								SFX.play("land_thud", 0.5, 1.15)
								drop_egg.pop_out_and_free()
								combo_impact.emit(current)
						)

		"rabbit_hops":
			var hop_dur: float = stage_dur / 3.0
			_sub_timer += delta
			var hp_p: float = clampf(_sub_timer / maxf(hop_dur, 0.05), 0.0, 1.0)
			if is_instance_valid(_rabbit_actor):
				_rabbit_actor.global_position = _rabbit_from.lerp(_rabbit_to, hp_p)
				_rabbit_actor.set_sprite_height_offset(sin(hp_p * PI) * 3.8)
			if _sub_timer >= hop_dur:
				_sub_timer -= hop_dur
				if NailongAttacks.point_in_circle_xz(player.global_position, _rabbit_to, 2.35):
					_hit_player_damage(10, _rabbit_to, 2.8)
				MaodieAttacks.spawn_boss_ring(_rabbit_to, 2.35, NailongAttacks.WARN_RED)
				NaiFx.slam(_rabbit_to, 2.35)
				combo_impact.emit(current)
				_sub_step += 1
				if _sub_step < 3:
					_rabbit_from = _rabbit_to
					var next_t := _ground_pos(player.global_position) if _sub_step == 2 else _ground_pos(_rabbit_from.lerp(player.global_position, 0.72))
					_rabbit_to = next_t
					_spawn_rabbit_warning(_rabbit_to, hop_dur)

		"fish_ambush":
			var swim_end: float = stage_dur * 0.68
			if stage_timer <= swim_end:
				var sp: float = clampf(stage_timer / maxf(swim_end, 0.05), 0.0, 1.0)
				if is_instance_valid(_fish_actor):
					_fish_actor.global_position = _origin.lerp(_aim, sp)
					_fish_actor.set_sprite_height_offset(-0.35 + sin(stage_timer * 24.0) * 0.12)
				_sub_timer += delta
				if _sub_timer >= 0.16:
					_sub_timer = 0.0
					if is_instance_valid(_fish_actor):
						if NaiFx.on():
							NaiFx.crown(_fish_actor.global_position, 1.2, 0.7, NaiFx.TEAR, _dir, 1.3, 0.4)
						else:
							MaodieAttacks.spawn_boss_ring(_fish_actor.global_position, 0.95, Color(0.22, 0.82, 1.0))
			elif not _hit_once:
				_hit_once = true
				if is_instance_valid(_fish_actor):
					_fish_actor.global_position = _aim
					_fish_actor.set_tint(Color.WHITE)
					_fish_actor.set_sprite_height_offset(1.45)
				if NailongAttacks.point_in_circle_xz(player.global_position, _aim, 2.65):
					_hit_player_damage(12, _aim, 3.2)
				MaodieAttacks.spawn_boss_ring(_aim, 2.65, Color(0.18, 0.84, 1.0))
				NaiFx.crown(_aim, 2.65, 2.8, NaiFx.TEAR)
				FX.spawn_dust(_aim, Vector3.UP, 14, Color(0.75, 0.92, 1.0), Vector3.ONE)
				SFX.play("fish_crit", 1.0, 1.0)
				combo_impact.emit(current)

		"rivals_orbit":
			var cur_r: float = lerpf(7.0, 2.25, p)
			if is_instance_valid(_rivals_ring):
				_rivals_ring.set_ring_radius(cur_r)
			var spin_a: float = stage_timer * 5.2
			if is_instance_valid(_rivals_shu):
				_rivals_shu.global_position = _ground_pos(_rivals_center + Vector3(cos(spin_a) * cur_r, 0.0, sin(spin_a) * cur_r))
			if is_instance_valid(_rivals_fen):
				_rivals_fen.global_position = _ground_pos(_rivals_center + Vector3(cos(spin_a + PI) * cur_r, 0.0, sin(spin_a + PI) * cur_r))
			_hit_tick -= delta
			if _hit_tick <= 0.0:
				var in_ring := NailongAttacks.point_in_ring_gap_xz(player.global_position, _rivals_center, maxf(0.4, cur_r - 1.05), cur_r + 1.05, _rivals_gap_angle, deg_to_rad(36.0))
				if in_ring:
					_hit_tick = 0.55
					_hit_player_damage(8, _rivals_center, 1.8)
					combo_impact.emit(current)

		"cat_ambush", "tea_splash":
			_vis_scale = Vector3(1.12, 0.92, 1.0)

		"bottle_feed":
			_vis_scale = Vector3(1.14 + sin(stage_timer * 8.0) * 0.04, 0.80, 1.0)
			_vis_tilt_z = -0.35
			if is_instance_valid(active_bottle) and not active_bottle.is_defeated():
				active_bottle.set_sprite_height_offset(0.45 + sin(stage_timer * 7.0) * 0.18)
				_sub_timer += delta
				if _sub_timer >= Tuning.NAILONG_P3_BOTTLE_HEAL_TICK:
					_sub_timer -= Tuning.NAILONG_P3_BOTTLE_HEAL_TICK
					bottle_heal_count += 1
					boss.call("heal_boss", Tuning.NAILONG_P3_BOTTLE_HEAL_AMT)
					MaodieAttacks.spawn_boss_ring(boss.global_position, 3.2, Color(0.24, 0.94, 0.46))
					FX.spawn_popup(boss.global_position + Vector3.UP * (Tuning.NAILONG_HEIGHT + 0.3), "喝奶 +%d" % Tuning.NAILONG_P3_BOTTLE_HEAL_AMT, false, Color(0.32, 1.0, 0.52))
					combo_impact.emit(current)

		"family_finale":
			var parade_ids: Array[String] = ["nai_dou", "nai_dan", "nai_gou", "xigema_nai", "nai_ji", "nai_tu", "nai_yu", "nai_shu", "nai_mao", "nai_cha"]
			var parade_end: float = stage_dur * 0.72
			if stage_timer <= parade_end:
				_sub_timer += delta
				var step_gap: float = parade_end / float(parade_ids.size())
				while _sub_step < parade_ids.size() and _sub_timer >= step_gap:
					_sub_timer -= step_gap
					var fid: String = parade_ids[_sub_step]
					var ang: float = float(_sub_step) * TAU / float(parade_ids.size())
					var start_p := _ground_pos(_finale_ring_pos + Vector3(cos(ang) * 9.5, 0.0, sin(ang) * 9.5))
					var end_p := _ground_pos(_finale_ring_pos - Vector3(cos(ang) * 5.0, 0.0, sin(ang) * 5.0))
					var cameo := _spawn_cameo(fid, start_p, Tuning.NAILONG_P3_CAMEO_SCALE_STD, 0, false, false)
					var tw := cameo.create_tween()
					tw.tween_property(cameo, "global_position", end_p, 0.42)
					tw.finished.connect(func():
						if is_instance_valid(cameo):
							cameo.pop_out_and_free()
					)
					if NailongAttacks.point_in_capsule_xz(player.global_position, start_p, end_p, 1.5):
						_hit_player_damage(7, start_p, 2.0)
					_sub_step += 1
				_vis_y = 0.0
			else:
				# 压轴：奶蛙高空跃起砸地！
				var slam_p: float = clampf((stage_timer - parade_end) / maxf(stage_dur - parade_end, 0.1), 0.0, 1.0)
				boss.global_position = _origin.lerp(_finale_ring_pos, slam_p)
				_vis_y = sin(slam_p * PI) * 7.2
				if slam_p >= 0.94 and not _finale_slam_done:
					_finale_slam_done = true
					_vis_y = 0.0
					if NailongAttacks.point_in_circle_xz(player.global_position, _finale_ring_pos, 4.8):
						_hit_player_damage(16, _finale_ring_pos, 5.0)
					MaodieAttacks.spawn_boss_ring(_finale_ring_pos, 4.8, NailongAttacks.WARN_RED)
					NailongVisual.wave(get_tree().current_scene, _finale_ring_pos, 10.0, 10, Color.GOLD)
					NaiFx.slam(_finale_ring_pos, 4.8)
					FX.spawn_dust(_finale_ring_pos, Vector3.UP, 22, Palette.RUBBLE_DUST, Vector3.ONE)
					FX.add_trauma(0.55)
					SFX.play("building_collapse", 0.0, 1.2)
					SFX.play("bomb_explode", 1.0, 0.9)
					combo_impact.emit(current)

	if stage_timer >= stage_dur:
		_enter_recovery()


func _enter_recovery() -> void:
	clear_warnings()
	despawn_cameos_soft()
	stage = Stage.RECOVERY
	stage_timer = 0.0
	stage_dur = _scaled(0.55)
	_vis_y = 0.0
	_vis_tilt_z = 0.0
	_vis_lean_x = 0.0
	combo_stage_changed.emit(current, "recovery")


func _step_recovery(delta: float) -> void:
	stage_timer += delta
	var p: float = clampf(stage_timer / maxf(stage_dur, 0.01), 0.0, 1.0)
	_vis_scale = Vector3(lerpf(1.10, 1.0, p), lerpf(0.92, 1.0, p), 1.0)
	if stage_timer >= stage_dur:
		reset_to_idle()


func _step_stagger(delta: float) -> void:
	stage_timer += delta
	_vis_y = 0.0
	_vis_tilt_z = sin(stage_timer * 14.0) * 0.22
	_vis_scale = Vector3(1.12, 0.86, 1.0)
	if stage_timer >= stage_dur:
		reset_to_idle(0.35)


func _sync_visuals() -> void:
	if not is_instance_valid(sprite_pivot) or not is_instance_valid(sprite):
		return
	var shake_v := Vector3.ZERO
	if is_instance_valid(boss) and float(boss.get("_hit_shake_timer")) > 0.0:
		shake_v = Vector3(sin(_t * 78.0) * 0.16, cos(_t * 86.0) * 0.08, 0.0)
	sprite_pivot.position = Vector3(shake_v.x, _vis_y + shake_v.y, shake_v.z)
	sprite_pivot.scale = _vis_scale
	sprite_pivot.rotation = Vector3(_base_pitch + _vis_lean_x, 0.0, _vis_tilt_z)
	if is_instance_valid(boss) and float(boss.get("_flash_timer")) > 0.0:
		sprite.modulate = Color(1.6, 1.5, 1.45, 1.0)
	elif stage == Stage.STAGGER:
		sprite.modulate = Color(1.0, 0.85, 0.55, 1.0)
	else:
		sprite.modulate = Color.WHITE
	var s_shrink: float = clampf(1.0 - _vis_y * 0.06, 0.45, 1.0)
	if is_instance_valid(ground_shadow):
		ground_shadow.scale = Vector3(s_shrink, 1.0, s_shrink)
	if is_instance_valid(ground_shadow_outer):
		ground_shadow_outer.scale = Vector3(s_shrink, 1.0, s_shrink)
	if is_instance_valid(base_dust_root):
		base_dust_root.visible = _vis_y <= 0.35
