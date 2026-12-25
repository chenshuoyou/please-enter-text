class_name StageFlow
extends Node
## 一幅画的流程：进画 → 砸场 → 特殊 Boss → 再砸 → 警察收队、画框升起 → 关底 Boss → 奖励 → 挑下一幅画。

signal phase_changed(phase: int)

enum Phase { INTRO, SMASH, MID, FINAL_INTRO, FINAL, REWARD, PICK, DONE }

const MIDS: Array[String] = ["耄耋", "冰茶哥", "浣大侠", "对半哥", "课本物理", "课本数学", "闹钟怪", "贩卖机", "群主"]
const RING_MIDS: Array[String] = ["闹钟怪", "贩卖机", "群主"] # 招式要占满整个擂台，开打前先围场子
const QUOTA := [150.0, 235.0, 290.0, 340.0, 360.0] # 每关要攒的拆迁分
const MID_AT := 0.4 # 攒到几成出特殊 Boss。后半段手里炸弹是满的，所以分给它多一些
const HEAVY_AT := 0.72 # 攒到几成警方重兵到场
const HEAVY_CAP := 0.92 # 重兵没打掉之前，指标最多涨到这里
const GAIN_BURST := 14.0 # 一下子最多涨多少：一颗炸弹炸碎几十件，也只算这么多
const GAIN_RATE := 6.0 # 上面那个余量每秒回多少

var phase: int = Phase.INTRO
var score: float = 0.0
var quota: float = 70.0
var _room: float = GAIN_BURST
var tally: Dictionary = {} # 指标各是从哪来的，自检用

var _world: Node3D
var _player: Player
var _cam: Camera3D
var _style: WorldStyle
var _rules: WorldRules
var _ui: StageHud
var _t: float = 0.0
var _mid_done: bool = false
var _boss_seen: bool = false
var _heavy: int = 0 # 0 还没来，1 在场，2 打完了
var _heavy_t: float = 0.0
var _duel_t: float = 0.0
var _duel_hp: float = 0.0
var _heavy_seen: bool = false
var _ready_k: int = 0 # 指标满了以后：1 正在整备，2 可以开打
var _boss_wait: float = 0.0
var _arena_root: Node3D
var _arena_front: Array[Node3D] = [] # 画框靠镜头这一条，最后一战会被撕掉
var _arena: Rect2 = StageLayout.PLAZA # 现在能站的范围
var _busy: bool = false
var _bounty: Bounty
var _fate_due: bool = false # 开局那次命运牌还没抽
var _fate_open: bool = false # 牌摆出来了，还没选
var _try_hud: BossTryHud # 只有试打老 Boss 时才有
var _win_left: int = 0 # 关底打赢以后还有几份奖励没发
var _win_fate: bool = false # 还有一次命运牌没抽
var _offers: Array[Dictionary] = [] # 已经摆出来的下一幅画
var _save_t: float = 0.0
static var new_best: bool = false # 无尽模式刚破了纪录


func setup(world: Node3D, player: Player, cam: Camera3D, env_nodes: Dictionary, continuing: bool) -> void:
	_world = world
	_player = player
	_cam = cam
	quota = QUOTA[clampi(StageRun.index, 0, QUOTA.size() - 1)] * (1.15 if StageRun.cursed else 1.0)
	_style = WorldStyle.new()
	add_child(_style)
	_style.setup(cam, env_nodes, StageRun.world)
	_style.set_rooms(world.call("get_buildings"))
	_rules = WorldRules.new()
	add_child(_rules)
	_rules.setup(world, player, StageRun.world)
	_ui = StageHud.new()
	add_child(_ui)
	_ui.setup(self)
	var skin := UiSkin.new()
	add_child(skin)
	skin.setup(StageRun.world)
	if continuing:
		_restore_player()
	FX.item_broken.connect(_on_item_broken)
	_world.connect("wall_panel_broken", func(_p: Node, pos: Vector3, _id: String) -> void: add_score(0.0 if _is_falling(pos) else 1.6, "墙"))
	_world.call("get_building_lifecycle").connect("building_collapsed", func(_i: Dictionary) -> void: add_score(14.0, "楼"))
	_world.call("get_police_director").connect("police_killed", func(_p: Node, _t2: int, _pos: Vector3) -> void: add_score(1.0, "警"))
	_ui.set_quota(0.0)
	_bounty = Bounty.new()
	add_child(_bounty)
	_bounty.setup(self)
	_ui.bind_bounty(_bounty)
	_fate_due = StageRun.index == 0 and not continuing
	HitFeel.warm_up(player.global_position)
	SkillDefs.warm()
	_enter(Phase.INTRO)
	if StageRun.world == "blank":
		_style.set_ink(player.global_position, 6.0)
	else:
		_style.play_reveal(player.global_position, 2.4)
	var back: Dictionary = StageRun.resume.get("flow", {})
	StageRun.resume = {}
	if not back.is_empty():
		_resume(back)
	elif StageRun.index == 0 and not BossTry.active:
		_ui.show_key_hints()
	if StageSave.enabled():
		RunState.run_finished.connect(_on_run_over)
		save_now()
	if BossTry.active: # 试打老 Boss：不攒指标、不抽牌，直接开打
		_fate_due = false
		_mid = String(BossTry.cur()["kind"])
		score = quota * MID_AT
		_try_hud = BossTryHud.new()
		add_child(_try_hud)
		_try_hud.setup(world, player)
	else:
		var def: Dictionary = StageRun.def()
		# 主线：这些画全是主角自己画的，最后一幅是小时候画的
		_ui.show_title(String(def["name"]), "这些画都是我自己画的，今天全拆了" if StageRun.index == 0 else String(def["sub"]), "规则：" + String(def["rule"]), def["accent"], 3.2)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--stage-bot"):
			var bot: Node = load("res://tools/stage_bot.gd").new()
			_world.add_child(bot)
			bot.call("setup", self, _world, _player)
		if arg == "--skip=mid":
			score = quota * MID_AT
		elif arg == "--skip=boss":
			_mid_done = true
			_heavy = 2
			_ready_k = 2
			score = quota
		elif arg == "--heavy": # 自检：直接到警方重兵那一段
			_mid_done = true
			score = quota * HEAVY_AT
		elif arg.begins_with("--cat="): # 自检：第几秒起把猫爹惹毛五次，看它会不会跳出来（不该跳）
			for i: int in range(5):
				_later(float(arg.trim_prefix("--cat=")) + 1.8 * i, func() -> void: _world.call("get_hud").get_mascot_announcer().trigger_stress())
		elif arg == "--no-fate" or arg.begins_with("--hitlab") or arg.begins_with("--hitlag") or arg.begins_with("--eye=") or arg.begins_with("--house="):
			_fate_due = false
		elif arg.begins_with("--fate="):
			_fate_due = false
			for id: String in arg.trim_prefix("--fate=").split(","):
				RunState.build.take_fate(id)
		elif arg.begins_with("--duo="):
			var pr: Array = ArcanaDefs.PAIRS[int(arg.trim_prefix("--duo="))]
			for k: int in range(2):
				RunState.build.grant_arcana(int(pr[k]), ArcanaDefs.pair_need_points(int(pr[k])))


func _restore_player() -> void:
	var c: Dictionary = StageRun.carry.get("player", {})
	if c.is_empty():
		return
	c = c.duplicate()
	c["pos"] = _player.global_position
	_player.restore_player_snapshot(c)


# === 存档 ===

## 打到哪了。警方重兵在场时不细记，回来重新叫一次
func _capture_flow() -> Dictionary:
	return {
		"score": score, "mid": _mid, "mid_done": _mid_done, "heavy_done": _heavy == 2, "ready_k": _ready_k, "fate_due": _fate_due or _fate_open,
		"won": phase in [Phase.REWARD, Phase.PICK], "win_left": _win_left, "win_fate": _win_fate, "offers": _offers.duplicate(true),
	}


func _resume(d: Dictionary) -> void:
	score = clampf(float(d["score"]), 0.0, quota)
	_mid = String(d["mid"])
	_mid_done = bool(d["mid_done"])
	_heavy = 2 if bool(d["heavy_done"]) else 0
	_ready_k = int(d["ready_k"])
	_fate_due = bool(d["fate_due"])
	_ui.set_quota(score / quota)
	_later(1.8, func() -> void:
		for r: String in RunState.build.take_waiting(): # 退出时还没选完的强化，重新弹出来
			RunState.build.request_item_choice(r))
	if bool(d["won"]): # 关底已经打赢，只差领奖和挑画
		_win_left = int(d["win_left"])
		_win_fate = bool(d["win_fate"])
		_offers.assign(d["offers"])
		_enter(Phase.REWARD)
		_busy = true
		_director().set_duel(1)
		_later(2.6, _after_win)
	elif _ready_k == 1:
		_later(2.6, _wait_ready)


## 存一次。Boss 打到一半不存（回来从开打前接着），发奖发到一半也不存（免得领两遍）
func save_now() -> bool:
	if not StageSave.enabled() or RunState.run_ended or not StageRun.active or is_duel() or phase == Phase.DONE or _player.hp <= 0 or RunState.build.is_mid_open():
		return false
	var ov: Node = _world.call("get_tarot_overlay")
	if ov != null and bool(ov.call("is_playing")):
		return false
	_save_t = 0.0
	return StageSave.write(_capture_flow(), _player.capture_player_snapshot(), int(_world.call("get_seed")))


## 暂停菜单里要离开时用：先存，再告诉玩家会怎样
static func save_and_say() -> String:
	var flow: StageFlow = StageHud.current._flow if is_instance_valid(StageHud.current) else null
	if flow == null or not is_instance_valid(flow) or not StageSave.enabled():
		return "这一局不会保存。"
	if flow.phase == Phase.MID or flow.phase == Phase.FINAL_INTRO or flow.phase == Phase.FINAL:
		return "进度存好了，封面点“继续游戏”接着打。\n这场 Boss 战要从头打。"
	if flow.phase == Phase.SMASH or flow.phase == Phase.INTRO:
		flow.save_now()
	return "进度存好了，封面点“继续游戏”接着打。"


func _on_run_over(_s: Dictionary) -> void:
	StageSave.wipe()
	new_best = StageRun.note_best()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and phase in [Phase.INTRO, Phase.SMASH]:
		save_now()


func get_ui() -> StageHud:
	return _ui


func is_duel() -> bool:
	return phase in [Phase.MID, Phase.FINAL_INTRO, Phase.FINAL]


func _enter(p: int) -> void:
	phase = p
	_t = 0.0
	phase_changed.emit(p)


func _on_item_broken(pos: Vector3, is_big: bool) -> void:
	if not _is_falling(pos):
		add_score(2.0 if is_big else 1.0, "件")


## 楼塌的时候里面几十样东西一起碎。那些不单算，不然塌一栋楼指标就满了
func _is_falling(pos: Vector3) -> bool:
	var lc := _world.call("get_building_lifecycle") as BuildingLifecycle
	for id: String in lc._entry_order:
		var e: Dictionary = lc._entries[id]
		if int(e["state"]) in [BuildingLifecycle.State.COLLAPSING, BuildingLifecycle.State.RUBBLE_WAIT] and (e["world_bounds"] as Rect2).grow(0.6).has_point(Vector2(pos.x, pos.z)):
			return true
	return false


func add_score(v: float, from: String = "别的") -> void:
	if phase != Phase.SMASH and phase != Phase.INTRO:
		return
	if from == "楼":
		_room += v # 塌一栋楼是大事，不占余量
	v = minf(v, _room)
	_room -= v
	tally[from] = float(tally.get(from, 0.0)) + v
	score = minf(score + v, quota)
	if not _mid_done:
		score = minf(score, quota * MID_AT) # 特殊 Boss 打完才继续涨
	elif _heavy < 2:
		score = minf(score, quota * HEAVY_CAP)
	_ui.set_quota(score / quota)


func _physics_process(delta: float) -> void:
	if RunState.run_ended or _busy:
		return
	_t += delta
	if StageRun.world == "blank":
		_tick_ink(delta)
	_save_t += delta
	if _save_t > 8.0 and phase == Phase.SMASH:
		_save_t = 5.0 # 这次存不了，三秒后再试
		save_now()
	_room = minf(_room + GAIN_RATE * delta, maxf(_room, GAIN_BURST))
	if _fate_due and phase == Phase.SMASH and _t > 2.0 and not _is_ui_busy():
		_first_fate()
		return
	match phase:
		Phase.INTRO:
			if _t > 1.2:
				_enter(Phase.SMASH)
		Phase.SMASH:
			_ui.set_quota(score / quota)
			if not _mid_done and score >= quota * MID_AT:
				_start_mid()
			elif _mid_done and _heavy < 2:
				_tick_heavy(delta)
			elif _mid_done and score >= quota:
				if _ready_k == 0:
					_get_ready()
				elif _ready_k == 2:
					_start_final()
		Phase.MID:
			_watch_boss(delta, _spawn_mid, _end_mid)
			if _mid_kind() in RING_MIDS:
				_keep_in_arena()
		Phase.FINAL_INTRO:
			if _t > 2.6:
				_spawn_final()
				_enter(Phase.FINAL)
				_boss_seen = false
				_boss_wait = 0.0
		Phase.FINAL:
			_watch_boss(delta, _spawn_final, _end_final)
			_keep_in_arena()


## 没画完的画：砸得越多，颜色从主角脚下长得越远；关底战里由 Boss 说了算
var ink_ask: float = -1.0 # 橡皮大王写进来的：颜色还剩多远
var ink_from: Vector3 = Vector3.ZERO
var _ink: float = 6.0
var _ink_ring: int = 0
func _tick_ink(delta: float) -> void:
	var k: float = clampf(score / quota, 0.0, 1.0)
	var want: float = lerpf(6.0, 62.0, k) if ink_ask < 0.0 else ink_ask
	_ink = lerpf(_ink, want, 1.0 - exp(-1.6 * delta))
	_style.set_ink(_player.global_position if ink_ask < 0.0 else _ink_at(), _ink)
	var ring: int = floori(k * 5.0)
	if ring > _ink_ring and phase == Phase.SMASH:
		_ink_ring = ring
		_player.heal(int(_player.max_hp * 0.06))
		FX.spawn_landing_ring(_player.global_position, 4.0)
		_ui.toast("颜色又长了一圈", 1.2)


func _ink_at() -> Vector3:
	return ink_from


## Boss 出来过、又没了，就算打完；一直没出来就再叫一次
func _watch_boss(delta: float, spawn: Callable, done: Callable) -> void:
	if bool(_world.call("has_active_whimsical_boss")):
		_boss_seen = true
		_boss_wait = 0.0
		_duel_t += delta
		for b: Node in get_tree().get_nodes_in_group(&"maodie_boss"):
			if b.get("max_hp") != null:
				_duel_hp = maxf(_duel_hp, float(b.get("max_hp")))
		return
	_boss_wait += delta
	if _boss_seen and _boss_wait > 1.0:
		if _duel_t > 3.0 and _duel_hp > 0.0:
			var now: float = _duel_hp / _duel_t
			var was: float = StageRun.duel_dps * StageRun.growth()
			StageRun.duel_dps = now if was <= 0.0 else lerpf(was, now, 0.75)
			StageRun.duel_power = RunState.build.power_index()
		_duel_t = 0.0
		_duel_hp = 0.0
		done.call()
	elif not _boss_seen and _boss_wait > 9.0:
		_boss_wait = 0.0
		spawn.call()


# === 后半段：警方重兵 ===
func _tick_heavy(delta: float) -> void:
	if _heavy == 0:
		if score < quota * HEAVY_AT or _is_ui_busy():
			return
		_heavy = 1
		_heavy_t = 0.0
		_director().stage_heavy(StageRun.heavy_kind())
		_tv("警方动真格了！%s正在赶往现场！" % StageRun.heavy_kind().replace("双打", "装甲车和直升机"))
		return
	_heavy_t += delta
	if _director().stage_heavy_alive():
		_heavy_seen = true
		if _heavy_t > 55.0: # 打不下来也别卡住进度，只是没有奖励
			_heavy = 2
	elif (_heavy_seen and _heavy_t > 4.0) or _heavy_t > 14.0:
		_heavy = 2
		if _heavy_seen:
			_tv("%s被拆成了零件，警方请求支援！" % StageRun.heavy_kind().replace("双打", "装甲车和直升机"))
			_player.heal(int(_player.max_hp * Tuning.STAGE_HEAL["heavy"]))
			RunState.build.request_item_choice("打退%s" % StageRun.heavy_kind().replace("双打", "警方重兵"))


## 指标满了：先回口血、挑一张强化，再进擂台
func _get_ready() -> void:
	_ready_k = 1
	_player.heal(int(_player.max_hp * Tuning.STAGE_HEAL["ready"]))
	RunState.build.request_item_choice("决战前的准备")
	_wait_ready()


func _wait_ready() -> void:
	await _wait_quiet()
	_ready_k = 2


func _director() -> PoliceDirector:
	return _world.call("get_police_director") as PoliceDirector


# === 关中特殊 Boss ===
var _mid: String = ""
## 这幅画配的特殊 Boss；这一轮已经打过的就换一个没打过的
func _mid_kind() -> String:
	if _mid == "":
		_mid = String(StageRun.def()["mid"])
		for a: String in OS.get_cmdline_user_args():
			if a.begins_with("--mid="): # 测试用：指定特殊 Boss
				_mid = a.trim_prefix("--mid=")
				return _mid
		# 新手第一幅、蜡笔童话的特殊 Boss 是固定的；别的画从没打过的里面随便来一只，画自己配的那只机会大一点
		var fixed: bool = StageRun.world == WorldDefs.LAST or (StageRun.index == 0 and StageRun.world == WorldDefs.FIRST and not StageRun.knows("opened"))
		if not fixed or StageRun.bosses_beaten.has(_mid):
			var rest: Array = MIDS.filter(func(k: String) -> bool: return not StageRun.bosses_beaten.has(k) and (k in ["耄耋", "课本物理", "课本数学"] or not ExtraBosses.get_def(k).is_empty()))
			if rest.has(_mid):
				rest.append_array([_mid, _mid])
			if rest.is_empty(): # 走得远了，全打过一遍：再来一轮
				rest = MIDS.filter(func(k: String) -> bool: return k in ["耄耋", "课本物理", "课本数学"] or not ExtraBosses.get_def(k).is_empty())
			if not rest.is_empty():
				_mid = rest.pick_random()
	return _mid


func _start_mid() -> void:
	var kind: String = _mid_kind()
	save_now()
	_enter(Phase.MID)
	_boss_seen = false
	_boss_wait = 0.0
	_director().set_duel(1) # 特殊 Boss 都是单挑，杂兵清场
	_ui.set_duel(true)
	_ui.show_warning("特殊 Boss", kind.replace("课本", "课本 · "))
	if kind in RING_MIDS:
		_leave_car()
		_open_ring()
	SFX.play("siren", -2.0)
	_later(1.6, _spawn_mid)
	_later(3.4, _tv.bind("突发：%s闯进画里了，围观群众请后退！" % kind.replace("课本", "课本·")))


## 右上角小电视播一条
func _tv(line: String) -> void:
	var hud: Node = _world.call("get_hud") if is_instance_valid(_world) and _world.has_method("get_hud") else null
	if hud != null and not RunState.run_ended:
		hud.call("show_breaking_news_banner", line)


func _spawn_mid() -> void:
	if phase != Phase.MID or RunState.run_ended:
		return
	StageRun.boss_mult = StageRun.mid_mult()
	var kind: String = _mid_kind()
	match kind:
		"课本数学":
			_world.call("dispatch_whimsical", "课本", {"type": "math", "center": Vector3(0.0, 0.0, -4.0)})
		"课本物理":
			_world.call("dispatch_whimsical", "课本", {"type": "physics", "center": Vector3(0.0, 0.0, -4.0)})
		_:
			_world.call("dispatch_whimsical", kind, {})


func _end_mid() -> void:
	if BossTry.active:
		_enter(Phase.DONE)
		_try_hud.finish(true)
		return
	var kind: String = _mid_kind()
	StageRun.bosses_beaten.append(kind)
	_later(1.0, _tv.bind("现场：%s被当场打跑，红衣少女继续开拆！" % kind.replace("课本", "课本·")))
	_mid_done = true
	score = maxf(score, quota * MID_AT)
	_player.heal(int(_player.max_hp * Tuning.STAGE_HEAL["mid"]))
	_director().set_duel(0)
	_ui.set_duel(false)
	_enter(Phase.SMASH)
	if kind in RING_MIDS: # 画框沉回地里，接着拆
		_style.set_arena(StageLayout.PLAZA, false)
		if is_instance_valid(_arena_root):
			var root: Node3D = _arena_root
			_arena_front.clear()
			var tw: Tween = root.create_tween()
			tw.tween_property(root, "position:y", -9.0, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
			tw.tween_callback(root.queue_free)
	RunState.build.request_item_choice("打赢特殊 Boss")
	save_now()


# === 关底大 Boss ===
func _start_final() -> void:
	save_now()
	_enter(Phase.FINAL_INTRO)
	_ui.set_quota(1.0)
	_director().set_duel(1)
	_ui.set_duel(true)
	_leave_car()
	_open_ring()
	var kind: String = StageRun.def()["boss"]
	_ui.show_boss_card(kind, ExtraBosses.get_def(kind).get("theme", {}), StageRun.def()["accent"])
	SFX.play("sledge_slam", 2.0)
	FX.add_trauma(0.7)


## 广场清空、升起画框，人站进来
func _open_ring() -> void:
	var a: Rect2 = StageLayout.PLAZA
	_style.set_arena(a, true)
	_clear_arena(a)
	_raise_frame(a)
	if not a.grow(-1.5).has_point(Vector2(_player.global_position.x, _player.global_position.z)):
		FX.spawn_dust(_player.global_position, Vector3.UP, 14, StageRun.def()["accent"], Vector3(0.5, 0.8, 0.5))
		_player.global_position = Vector3(0.0, 0.1, 8.0)
		_player.velocity = Vector3.ZERO
		FX.spawn_landing_ring(_player.global_position, 3.0)


func _spawn_final() -> void:
	StageRun.boss_mult = StageRun.final_mult()
	_world.call("spawn_extra_boss", StageRun.def()["boss"])


func _end_final() -> void:
	StageRun.bosses_beaten.append(StageRun.def()["boss"])
	StageRun.learn("opened")
	if StageRun.is_last() and WorldDefs.LASTS.has(StageRun.world):
		StageRun.learn("met_last")
	_tv(("特大新闻！她小时候画得最厉害的大魔王，输给了长大的她！" if StageRun.world == WorldDefs.LAST else "特大新闻！橡皮擦完了，那幅画她今天画完了！") if StageRun.is_last() and WorldDefs.LASTS.has(StageRun.world) else "特大新闻！%s被画它的人亲手打倒了，这幅画拆得一干二净！" % StageRun.def()["boss"])
	_enter(Phase.REWARD)
	_busy = true
	_style.set_arena(StageLayout.PLAZA, false)
	_ui.set_duel(false)
	if StageRun.is_last():
		StageRun.won = true
		if StageRun.mode == "story":
			StageRun.learn("won") # 通关以后，图标里两个人的处境对调
		_ui.show_title("通关！", "“长大的我，还挺厉害的嘛。”" if StageRun.world == WorldDefs.LAST else ("“早该画完的。”" if StageRun.world == "blank" else "“拆得干干净净。”"), "", Color("#ffd23f"), 3.6)
		await get_tree().create_timer(3.8).timeout
		if is_inside_tree() and not RunState.run_ended:
			_enter(Phase.DONE)
			RunState.end_run(true)
		return
	_ui.toast("这幅画，拆完了！")
	_player.heal(int(_player.max_hp * Tuning.STAGE_HEAL["final"]))
	_win_left = 2 if StageRun.cursed else 1
	_win_fate = StageRun.fate_after(StageRun.index)
	save_now()
	await get_tree().create_timer(1.4).timeout
	_after_win()


## 领奖、抽命运牌、挑下一幅画。每领完一样存一次，中途退出回来接着领
func _after_win() -> void:
	while _win_left > 0:
		await _grant_reward()
		await _wait_quiet()
		if not is_inside_tree() or RunState.run_ended:
			return
		_win_left -= 1
		save_now()
	if _win_fate:
		await _offer_fate("再改一条规矩")
		await _wait_quiet()
		if not is_inside_tree() or RunState.run_ended:
			return
		_win_fate = false
	_enter(Phase.PICK)
	if _offers.is_empty():
		_offers = StageRun.make_offers()
	save_now()
	_ui.open_pick(_offers, _on_picked)


## 等开牌、选卡都放完
func _wait_quiet() -> void:
	var quiet: float = 0.0
	var guard: float = 0.0
	while quiet < 1.0 and guard < 40.0:
		await get_tree().create_timer(0.2).timeout
		if not is_inside_tree() or RunState.run_ended:
			return
		guard += 0.2
		quiet = 0.0 if _is_ui_busy() else quiet + 0.2


# === 选塔罗卡 ===
func _first_fate() -> void:
	_fate_due = false
	_fate_open = true
	await _offer_fate("开局先定一条规矩：有得，也有失")
	for i: int in range(int(StageRun.rules["gift"])): # 自定义模式：开局白送的强化
		RunState.build.request_item_choice("开局强化")
	_fate_open = false


func _offer_fate(sub: String) -> void:
	var ids: Array[String] = FateDefs.offer(RunState.build.fates)
	if ids.is_empty():
		return
	var cards: Array[Dictionary] = []
	for id: String in ids:
		cards.append(CardPickPanel.fate_card(id))
	var i: int = await _ui.ask_cards("命 运 牌", sub, cards, "不抽，血量上限 +%d" % Tuning.FATE_SKIP_HP)
	if RunState.run_ended:
		return
	if i >= 0:
		RunState.build.take_fate(ids[i])
	else:
		_player.max_hp += Tuning.FATE_SKIP_HP
		_player.heal(Tuning.FATE_SKIP_HP)
		_player.hp_changed.emit(_player.hp, _player.max_hp)


## 自选塔罗：一张是离合体最近的，另外两张随机
func _offer_arcana() -> void:
	var ids: Array[int] = [RunState.build.wanted_arcana()]
	var rest: Array = range(ArcanaDefs.WORLD)
	rest.shuffle()
	for r: int in rest:
		if ids.size() < 3 and not ids.has(r):
			ids.append(r)
	ids.shuffle()
	var cards: Array[Dictionary] = []
	for id: int in ids:
		cards.append(CardPickPanel.arcana_card(id, Tuning.PICK_ARCANA_POINTS))
	var i: int = await _ui.ask_cards("自选塔罗", "挑一张，+%d 点。两张搭档都养到要求，就能合体" % Tuning.PICK_ARCANA_POINTS, cards, "")
	if i >= 0 and not RunState.run_ended:
		RunState.build.grant_arcana(ids[i], Tuning.PICK_ARCANA_POINTS)


func _is_ui_busy() -> bool:
	var ov: Node = _world.call("get_tarot_overlay")
	if ov != null and bool(ov.call("is_playing")):
		return true
	return RunState.build != null and bool(RunState.build.call("is_choice_open"))


func _grant_reward() -> void:
	match StageRun.reward:
		"choice":
			RunState.build.request_item_choice("通关奖励")
			RunState.build.request_item_choice("通关奖励")
		"cash":
			RunState.add_cash(3000 + 2500 * StageRun.index)
			_ui.toast("到手 %s" % RunState.format_money(3000 + 2500 * StageRun.index))
		"vital":
			_player.max_hp += 25
			_player.heal(_player.max_hp)
			_player.hp_changed.emit(_player.hp, _player.max_hp)
			_ui.toast("血量上限 +25")
		"arcana":
			await _offer_arcana()
		"fate":
			await _offer_fate("上一幅画的奖励")
		"none":
			pass
		_:
			RunState.build.grant_guaranteed_card(ArcanaDefs.RARITY_EPIC, true)


func _on_picked(offer: Dictionary) -> void:
	if phase != Phase.PICK:
		return
	_enter(Phase.DONE)
	var snap: Dictionary = _player.capture_player_snapshot()
	snap["hp"] = _player.hp
	StageRun.advance(offer, {"player": snap, "investigation": Investigation.capture_snapshot()})
	FX.force_restore_time_scale()
	_ui.fade_out(StageRun.def()["bg"])
	var tw: Tween = _style.play_erase(_player.global_position, 0.8)
	await tw.finished
	await get_tree().create_timer(0.25).timeout
	if not is_inside_tree():
		return
	get_tree().paused = false
	FX.reset_state()
	get_tree().reload_current_scene()


# === 擂台 ===
func _leave_car() -> void:
	var vc: Node = _player.get_vehicle_controller()
	if _player.is_driving() and vc != null:
		vc.call("_exit_car_normal")


func _clear_arena(a: Rect2) -> void:
	var zone: Rect2 = a.grow(1.2)
	for grp: StringName in [&"breakables", &"debris", &"bombs"]:
		for n: Node in get_tree().get_nodes_in_group(grp):
			if n is Node3D and zone.has_point(Vector2((n as Node3D).global_position.x, (n as Node3D).global_position.z)):
				if grp == &"breakables" and bool(n.call("is_being_driven")):
					continue
				n.queue_free()


## 四条镀金画框从地里升起来，把主角和 Boss 围在中间
func _raise_frame(a: Rect2) -> void:
	_arena = a
	_arena_front.clear()
	_arena_root = Node3D.new()
	_world.add_child(_arena_root)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	_arena_root.add_child(body)
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color("#d8a43a")
	gold.metallic = 0.3
	gold.roughness = 0.4
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("#6d3f16")
	var c: Vector2 = a.get_center()
	var vis := Node3D.new()
	_arena_root.add_child(vis)
	for s: float in [-1.0, 1.0]:
		_bar(vis, body, Vector3(a.size.x + 2.4, 0.9, 1.0), Vector3(c.x, 0.35, c.y + s * (a.size.y * 0.5 + 0.7)), gold)
		_bar(vis, body, Vector3(1.0, 0.9, a.size.y + 2.4), Vector3(c.x + s * (a.size.x * 0.5 + 0.7), 0.35, c.y), gold)
		_bar(vis, null, Vector3(a.size.x + 0.6, 0.45, 0.35), Vector3(c.x, 0.2, c.y + s * (a.size.y * 0.5 + 0.1)), dark)
		_bar(vis, null, Vector3(0.35, 0.45, a.size.y + 0.6), Vector3(c.x + s * (a.size.x * 0.5 + 0.1), 0.2, c.y), dark)
		for t: float in [-1.0, 1.0]:
			_bar(vis, null, Vector3(2.0, 1.5, 2.0), Vector3(c.x + s * (a.size.x * 0.5 + 0.7), 0.6, c.y + t * (a.size.y * 0.5 + 0.7)), gold)
	for n: Node in vis.get_children():
		if (n as Node3D).position.z > c.y + a.size.y * 0.45:
			_arena_front.append(n)
	vis.position.y = -2.2
	var tw: Tween = vis.create_tween()
	tw.tween_property(vis, "position:y", 0.0, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _bar(vis: Node3D, body: StaticBody3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.position = pos
	mi.material_override = mat
	vis.add_child(mi)
	if body != null:
		var col := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(size.x, 8.0, size.z)
		col.shape = sh
		col.position = Vector3(pos.x, 4.0, pos.z)
		body.add_child(col)


## 最后一战：纸从 z 这里被撕开，靠镜头这一截连画框一起掉下去，场子变小
func tear_arena(z: float) -> void:
	_arena = Rect2(_arena.position, Vector2(_arena.size.x, z - _arena.position.y))
	for n: Node3D in _arena_front:
		if is_instance_valid(n):
			var tw: Tween = n.create_tween().set_parallel(true)
			tw.tween_property(n, "position", n.position + Vector3(randf_range(-2, 2), -16.0, 8.0), 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_property(n, "rotation", Vector3(1.2, 0.2, randf_range(-0.3, 0.3)), 0.9)
			tw.chain().tween_callback(n.queue_free)
	_arena_front.clear()
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	_arena_root.add_child(body)
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(_arena.size.x + 6.0, 8.0, 1.0)
	col.shape = sh
	col.position = Vector3(_arena.get_center().x, 4.0, z + 0.5)
	body.add_child(col)


## 击飞、冲刺穿墙都可能出圈，兜底拉回来
func _keep_in_arena() -> void:
	var a: Rect2 = _arena
	var p: Vector3 = _player.global_position
	if not a.grow(0.8).has_point(Vector2(p.x, p.z)):
		_player.global_position = Vector3(clampf(p.x, a.position.x + 0.8, a.end.x - 0.8), p.y, clampf(p.z, a.position.y + 0.8, a.end.y - 0.8))


func _later(sec: float, cb: Callable) -> void:
	get_tree().create_timer(sec, false).timeout.connect(func() -> void:
		if is_inside_tree():
			cb.call())
