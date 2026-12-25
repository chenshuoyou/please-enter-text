class_name BuildState
extends Node

# 单局构筑状态中枢（挂在 RunState.build 下）：
# 1. 碎卡槽（6 片满）、连续拾取升调、开牌抽奖（5 级稀有度 + 紫/金逆位诅咒 + --force-gold）
# 2. 三选一 Roguelite 混抽池（12 把武器 / 15 节点闪避技能树 / 13 种不重复道具）与触发排队
# 3. 所有属性加成倍率与道具/诅咒运行时查询接口

signal slot_changed(shards: Array, is_full: bool)
signal card_slot_full(winning_arcana: int, shards: Array)
signal card_opened(card_record: Dictionary)
signal arcana_tier_up(arcana_id: int, tier: int)
signal curse_expired(curse_id: int)
signal stats_changed()
signal item_choice_requested(options: Array, reason: String)
signal card_discarded(opt: Dictionary)
signal item_acquired(item_id: String, item_def: Dictionary)
signal item_effect_triggered(item_id: String, world_pos: Vector3)
signal item_pool_exhausted_reward(bonus_cash: int, heal_hp: int, reason: String)
signal cicada_consumed()
signal weapons_changed()
signal weapon_evolved(weapon_id: String, evolved_name: String)
signal weapon_damage_recorded(weapon_id: String, dmg: int, total_dmg: int)
signal dodge_node_acquired(node_id: String, node_def: Dictionary)
signal dodge_node_triggered(node_id: String, world_pos: Vector3)
signal fate_taken(fate_id: String)
signal duo_unlocked(pair_idx: int)
signal skills_changed()
signal skill_acquired(skill_id: String, slot_idx: int)
signal skill_replace_requested(new_skill_id: String, current_slots: Array)
signal meme_triggered(meme_key: String, world_pos: Vector3)
signal muyu_merit_changed(merit: int, max_merit: int)
signal yanpai_rerolls_changed(left: int)

# 命令行 --force-gold：本局第一张牌强制为金卡且逆位
var force_first_gold_reversed: bool = false

# 碎卡槽与连捡升调
var slot_shards: Array[int] = []
var _overflow_shards: Array[int] = []
var slot_part: float = 0.0 # 正在攒的这一格亮了几成
var _slot_full_waiting: bool = false
var _slot_full_timer: float = 0.0
var _pending_winning_arcana: int = ArcanaDefs.TOWER
var _shard_combo_count: int = 0
var _shard_combo_timer: float = 0.0

# 已开塔罗牌、堆叠统计、属性累计与逆位诅咒
var opened_cards: Array[Dictionary] = []
var arcana_points: Dictionary = {} # arcana_id: int -> 点数（1/4/8 升阶）
var arcana_stacks: Dictionary = {} # arcana_id: int -> {"count": int, "max_rarity": int, "has_reversed": bool}
var active_curses: Array[Dictionary] = [] # 每项 {id, name, short, left 剩余秒}
var curse_counts: Dictionary = {} # curse_id: int -> int

# 命运牌（改规则、带代价的那 10 张）和已经合体过的搭档
var fates: Array[String] = []
var duos: Array[int] = []

var _bonus_coins: float = 0.0 # 命运之轮的点数
var _bonus_bomb_radius: float = 0.0 # 审判的点数

# 三选一道具
var acquired_items: Array[String] = []
var _acquired_set: Dictionary = {}
var cicada_used: bool = false
var _choice_open: bool = false
var _pending_choice_reasons: Array[String] = []
var _current_choice_options: Array[Dictionary] = []
var _current_choice_reason: String = ""
var discard_pile: Array[Dictionary] = []
var _passive_effect_notified: Dictionary = {}

# 24 张 Joker 梗卡运行时全局状态
var yanpai_rerolls_left: int = 3
var muyu_merit: int = 0
var meme_gorilla_active: bool = false
var meme_trigger_counts: Dictionary = {} # meme_key -> int

# M4-3 武器栏（最多 4 把，开局只有球棒 Lv.1）与伤害统计
var weapons: Array[Dictionary] = [] # 每项: {"id": String, "level": int, "evolved": bool}
var weapon_history: Dictionary = {} # weapon_id -> {"max_level": int, "evolved": bool}
var weapon_damage_totals: Dictionary = {} # weapon_id -> int
var weapon_history_order: Array[String] = []

# 平衡 2 闪避技能树（15 节点）与三选一累计次数
var acquired_dodge_nodes: Array[String] = []
var _dodge_node_set: Dictionary = {}
var _choice_offer_count: int = 0

# 主角主动招式（2 个槽位：0=F 键，1=C 键）与槽满替换等待状态
var skill_slots: Array[String] = ["", ""]
var skill_levels: Dictionary = {} # 招式 -> 等级 1~3
var skill_branches: Dictionary = {} # 招式 -> Lv.3 选的 "a" / "b"
var free_rerolls_left: int = 0 # 本局剩余免费重随次数
var _paid_rerolls: int = 0 # 本次选卡已花钱重随的次数
var _pending_replace_skill_id: String = ""

# 课本 Boss：智者的馈赠梗卡
var sage_box_available: bool = false
var acquired_sage_gifts: Array[String] = []
var _sage_gift_set: Dictionary = {}
signal sage_gift_acquired(gift_id: String, gift_def: Dictionary)

# 运行时上下文标记（爆炸分红、弹片防递归）
var in_explosion_damage: bool = false
var shrapnel_depth: int = 0

var _last_tick_usec: int = 0


func _ready() -> void:
	_last_tick_usec = Time.get_ticks_usec()
	_init_shop67_and_stats()


func reset_for_run() -> void:
	slot_shards.clear()
	slot_part = 0.0
	_overflow_shards.clear()
	_slot_full_waiting = false
	_slot_full_timer = 0.0
	_pending_winning_arcana = ArcanaDefs.TOWER
	_shard_combo_count = 0
	_shard_combo_timer = 0.0

	opened_cards.clear()
	arcana_points.clear()
	arcana_stacks.clear()
	active_curses.clear()
	curse_counts.clear()
	fates.clear()
	duos.clear()
	if is_instance_valid(ArcanaRuntime.current):
		ArcanaRuntime.current.reset()
	if is_instance_valid(FateRuntime.current):
		FateRuntime.current.reset()

	_bonus_coins = 0.0
	_bonus_bomb_radius = 0.0

	acquired_items.clear()
	_acquired_set.clear()
	cicada_used = false
	_choice_open = false
	_pending_choice_reasons.clear()
	discard_pile.clear()
	_current_choice_options.clear()
	_current_choice_reason = ""
	_passive_effect_notified.clear()

	yanpai_rerolls_left = Tuning.MEME_YANPAI_MAX_USES
	muyu_merit = 0
	meme_gorilla_active = false
	meme_trigger_counts.clear()

	weapons.clear()
	weapon_history.clear()
	weapon_damage_totals.clear()
	weapon_history_order.clear()
	_add_weapon_internal("bat", 1, false)

	acquired_dodge_nodes.clear()
	_dodge_node_set.clear()
	_choice_offer_count = 0
	skill_slots = ["", ""]
	skill_levels.clear()
	skill_branches.clear()
	free_rerolls_left = Tuning.UPT_REROLL_FREE
	_paid_rerolls = 0
	_pending_replace_skill_id = ""
	acquired_sage_gifts.clear()
	sage_box_available = false
	_sage_gift_set.clear()

	in_explosion_damage = false
	shrapnel_depth = 0
	_last_tick_usec = Time.get_ticks_usec()

	slot_changed.emit([], false)
	weapons_changed.emit()
	skills_changed.emit()
	_reset_shop67_and_stats()
	stats_changed.emit()


func _process(delta: float) -> void:
	var now_usec: int = Time.get_ticks_usec()
	var real_dt: float = clampf(float(now_usec - _last_tick_usec) / 1_000_000.0, 0.0, 0.1)
	_last_tick_usec = now_usec

	if _shard_combo_timer > 0.0:
		_shard_combo_timer = maxf(0.0, _shard_combo_timer - delta)
		if _shard_combo_timer <= 0.0:
			_shard_combo_count = 0

	if _slot_full_waiting:
		_slot_full_timer -= real_dt
		if _slot_full_timer <= 0.0:
			_complete_slot_open()

	if not active_curses.is_empty() and not RunState.run_ended:
		_tick_curses(delta)


func _tick_curses(delta: float) -> void:
	# 逆位诅咒倒计时，到点自动解除
	for i: int in range(active_curses.size() - 1, -1, -1):
		var cu: Dictionary = active_curses[i]
		cu["left"] = float(cu.get("left", Tuning.CARD_CURSE_SEC)) - delta
		if float(cu["left"]) > 0.0:
			continue
		var cid: int = int(cu["id"])
		active_curses.remove_at(i)
		curse_counts[cid] = int(curse_counts.get(cid, 1)) - 1
		if int(curse_counts[cid]) <= 0:
			curse_counts.erase(cid)
		curse_expired.emit(cid)
		stats_changed.emit()


# === 碎片拾取与开牌 ===

## 现在一格要几片碎片
func shard_need() -> float:
	if not StageRun.active:
		return 1.0
	return minf(1.0 + float(opened_cards.size()) * Tuning.CARD_COST_GROWTH, Tuning.CARD_COST_MAX)


func collect_shard(arcana_id: int) -> float:
	if RunState.run_ended:
		return 1.0

	if _shard_combo_timer > 0.0:
		_shard_combo_count += 1
	else:
		_shard_combo_count = 0
	_shard_combo_timer = Tuning.SHARD_PICKUP_COMBO_WINDOW
	var pitch: float = clampf(
		1.0 + float(_shard_combo_count) * Tuning.SHARD_PICKUP_PITCH_STEP,
		1.0,
		Tuning.SHARD_PICKUP_PITCH_MAX
	)

	var clamped_id: int = clampi(arcana_id, 0, ArcanaDefs.ARCANA_COUNT - 1)
	var cap: int = maxi(Tuning.CARD_SLOT_CAPACITY, 1)

	if _slot_full_waiting or slot_shards.size() >= cap:
		_overflow_shards.append(clamped_id)
		return pitch

	# 牌开得越多，下一张越贵：一格要攒够好几片才亮
	slot_part += 1.0 / shard_need()
	if slot_part < 0.999:
		return pitch
	slot_part = 0.0
	slot_shards.append(clamped_id)
	var is_now_full: bool = slot_shards.size() >= cap
	slot_changed.emit(slot_shards.duplicate(), is_now_full)

	if is_now_full:
		_trigger_slot_full()
	return pitch


func _trigger_slot_full() -> void:
	_slot_full_waiting = true
	_slot_full_timer = Tuning.CARD_SLOT_FULL_DELAY
	_pending_winning_arcana = _pick_majority_arcana(slot_shards)
	SFX.play("card_slot_full")
	card_slot_full.emit(_pending_winning_arcana, slot_shards.duplicate())


func _complete_slot_open() -> void:
	_slot_full_waiting = false
	var win_arcana: int = _pending_winning_arcana
	slot_shards.clear()

	var record: Dictionary = _roll_and_apply_card(win_arcana)
	card_opened.emit(record)
	stats_changed.emit()

	# 消费溢出碎片，避免连续吸收丢失
	var cap: int = maxi(Tuning.CARD_SLOT_CAPACITY, 1)
	while not _overflow_shards.is_empty() and slot_shards.size() < cap:
		slot_shards.append(_overflow_shards.pop_front())
	var is_full_again: bool = slot_shards.size() >= cap
	slot_changed.emit(slot_shards.duplicate(), is_full_again)
	if is_full_again:
		_trigger_slot_full()


func _pick_majority_arcana(shards: Array[int]) -> int:
	if shards.is_empty():
		return ArcanaDefs.TOWER
	var counts: Dictionary = {}
	var best_cnt: int = 0
	for aid: int in shards:
		var next_c: int = int(counts.get(aid, 0)) + 1
		counts[aid] = next_c
		if next_c > best_cnt:
			best_cnt = next_c
	var tied: Array[int] = []
	for k: Variant in counts.keys():
		if int(counts[k]) == best_cnt:
			tied.append(int(k))
	if tied.is_empty():
		return shards[0]
	return tied[randi() % tied.size()]


func _roll_rarity() -> int:
	var weights: Array[float] = Tuning.CARD_RARITY_WEIGHTS
	var total: float = 0.0
	for w: float in weights:
		total += maxf(w, 0.0)
	if total <= 0.001:
		return ArcanaDefs.RARITY_COMMON
	var roll: float = randf() * total
	var acc: float = 0.0
	for i: int in range(weights.size()):
		acc += maxf(weights[i], 0.0)
		if roll <= acc:
			return i
	return ArcanaDefs.RARITY_COMMON


func grant_guaranteed_card(min_rarity: int = ArcanaDefs.RARITY_EPIC, from_boss: bool = true) -> Dictionary:
	# 保底紫卡以上的塔罗牌（30% 金卡 / 70% 紫卡），直接触发开牌演出并生效；打败 Boss 时有一半概率是「世界」
	var arcana_id: int = randi() % ArcanaDefs.WORLD
	if from_boss and randf() < Tuning.ARC_BOSS_WORLD_CHANCE:
		arcana_id = ArcanaDefs.WORLD
	var rarity: int = ArcanaDefs.RARITY_LEGENDARY if randf() < Tuning.BOSS_TAROT_LEGENDARY_CHANCE else maxi(min_rarity, ArcanaDefs.RARITY_EPIC)
	rarity = clampi(rarity, ArcanaDefs.RARITY_EPIC, ArcanaDefs.RARITY_LEGENDARY)
	var record: Dictionary = _roll_and_apply_card(arcana_id, rarity)
	card_opened.emit(record)
	stats_changed.emit()
	return record


# === 塔罗点数与阶 ===

func get_arcana_points(arcana_id: int) -> int:
	return int(arcana_points.get(arcana_id, 0))


func get_arcana_tier(arcana_id: int) -> int:
	return ArcanaDefs.points_to_tier(get_arcana_points(arcana_id))


func get_arcana_power(arcana_id: int) -> float:
	# 同一阶内每多 1 点，伤害 / 触发频率多一点（ARC_POWER_PER_POINT）
	var pts: int = get_arcana_points(arcana_id)
	var tier: int = ArcanaDefs.points_to_tier(pts)
	if tier <= 0:
		return 1.0
	return minf(1.0 + float(pts - ArcanaDefs.TIER_POINTS[tier - 1]) * Tuning.ARC_POWER_PER_POINT, Tuning.ARC_POWER_MAX)


func add_arcana_points(arcana_id: int, points: int) -> int:
	# 加点并返回新的阶；升阶时发 arcana_tier_up
	var before: int = get_arcana_tier(arcana_id)
	arcana_points[arcana_id] = get_arcana_points(arcana_id) + maxi(points, 0)
	_refresh_arcana_stat_bonus()
	var after: int = get_arcana_tier(arcana_id)
	if after > before:
		arcana_tier_up.emit(arcana_id, after)
	_check_duo(ArcanaDefs.pair_of(arcana_id))
	return after


# === 塔罗搭档 ===

func has_duo(pair_idx: int) -> bool:
	return duos.has(pair_idx)


func _check_duo(pair_idx: int) -> void:
	if pair_idx < 0 or duos.has(pair_idx) or duo_missing(pair_idx) > 0:
		return
	duos.append(pair_idx)
	duo_unlocked.emit(pair_idx)


## 这一对还差几点才合体
func duo_missing(pair_idx: int) -> int:
	var n: int = 0
	for k: int in range(2):
		var id: int = int(ArcanaDefs.PAIRS[pair_idx][k])
		n += maxi(0, ArcanaDefs.pair_need_points(id) - get_arcana_points(id))
	return n


## 离合体最近的一对（至少已经有其中一张）；没有就 -1
func nearest_pair() -> int:
	var best: int = -1
	for i: int in range(ArcanaDefs.PAIRS.size()):
		if duos.has(i) or get_arcana_points(int(ArcanaDefs.PAIRS[i][0])) + get_arcana_points(int(ArcanaDefs.PAIRS[i][1])) <= 0:
			continue
		if best < 0 or duo_missing(i) < duo_missing(best):
			best = i
	return best


## 眼下最值得要的一张牌：离合体最近的那一对里，缺得多的那张。「世界」只由 Boss 给，不算在内；一张都没有就随便给
func wanted_arcana() -> int:
	var best: int = -1
	var best_n: int = 999
	for i: int in range(ArcanaDefs.PAIRS.size()):
		if duos.has(i) or duo_missing(i) >= best_n:
			continue
		var worst: int = 0
		var pick: int = -1
		var owned: int = 0
		for k: int in range(2):
			var id: int = int(ArcanaDefs.PAIRS[i][k])
			owned += get_arcana_points(id)
			var miss: int = ArcanaDefs.pair_need_points(id) - get_arcana_points(id)
			if id != ArcanaDefs.WORLD and miss > worst:
				worst = miss
				pick = id
		if owned > 0 and pick >= 0:
			best = pick
			best_n = duo_missing(i)
	return best if best >= 0 else randi() % ArcanaDefs.WORLD


## 不走开牌演出，直接给一张牌加点（悬赏、自选塔罗用）
func grant_arcana(arcana_id: int, points: int) -> void:
	var rec: Dictionary = arcana_stacks.get(arcana_id, {"count": 0, "max_rarity": 0, "has_reversed": false})
	rec["count"] = int(rec["count"]) + 1
	rec["max_rarity"] = maxi(int(rec["max_rarity"]), ArcanaDefs.RARITY_RARE)
	arcana_stacks[arcana_id] = rec
	add_arcana_points(arcana_id, points)
	stats_changed.emit()


# === 命运牌 ===

func has_fate(fate_id: String) -> bool:
	return fates.has(fate_id)


func take_fate(fate_id: String) -> void:
	if fates.has(fate_id) or FateDefs.get_def(fate_id).is_empty():
		return
	fates.append(fate_id)
	fate_taken.emit(fate_id)
	stats_changed.emit()


## 恋人：手里已经有 6 张时，再开出别的牌，点数归最弱的那张
func _lovers_redirect(arcana_id: int) -> int:
	if not has_fate(FateDefs.LOVERS) or get_arcana_points(arcana_id) > 0 or arcana_points.size() < Tuning.FATE_LOVERS_MAX:
		return arcana_id
	var weak: int = arcana_id
	var low: int = 99999
	for k: Variant in arcana_points.keys():
		if int(arcana_points[k]) < low:
			low = int(arcana_points[k])
			weak = int(k)
	return weak


func _refresh_arcana_stat_bonus() -> void:
	_bonus_coins = float(get_arcana_points(ArcanaDefs.WHEEL)) * Tuning.ARC_WHEEL_COIN_PER_POINT
	_bonus_bomb_radius = float(get_arcana_points(ArcanaDefs.JUDGEMENT)) * Tuning.ARC_JUDGE_RADIUS_PER_POINT


func _roll_and_apply_card(arcana_id: int, forced_rarity: int = -1) -> Dictionary:
	arcana_id = _lovers_redirect(arcana_id)
	var rarity: int = forced_rarity if forced_rarity >= 0 else _roll_rarity()
	var is_reversed: bool = false

	if forced_rarity < 0 and force_first_gold_reversed and opened_cards.is_empty():
		rarity = ArcanaDefs.RARITY_LEGENDARY
		is_reversed = true
		force_first_gold_reversed = false
	elif Tuning.CARD_REVERSED_ENABLED and (rarity == ArcanaDefs.RARITY_EPIC or rarity == ArcanaDefs.RARITY_LEGENDARY):
		if randf() < Tuning.CARD_REVERSED_CHANCE:
			is_reversed = true

	var arc_def: Dictionary = ArcanaDefs.get_arcana_def(arcana_id)
	var rar_def: Dictionary = ArcanaDefs.get_rarity_def(rarity)
	var gain: int = ArcanaDefs.RARITY_POINTS[clampi(rarity, 0, ArcanaDefs.RARITY_COUNT - 1)]
	if is_reversed:
		gain = roundi(float(gain) * Tuning.CARD_REVERSED_EFFECT_MULT)
	var prev_tier: int = get_arcana_tier(arcana_id)
	var tier: int = add_arcana_points(arcana_id, gain)
	var points: int = get_arcana_points(arcana_id)
	var line: String
	if tier > prev_tier:
		line = ArcanaDefs.get_tier_text(arcana_id, tier)
	elif tier >= 3:
		line = "%s +%d 点 · 威力 ×%.2f" % [String(arc_def["name"]), gain, get_arcana_power(arcana_id)]
	else:
		line = "%s +%d 点 · 离%s阶还差 %d" % [String(arc_def["name"]), gain, ArcanaDefs.TIER_ROMAN[tier + 1], ArcanaDefs.TIER_POINTS[tier] - points]
	if has_fate(FateDefs.LOVERS):
		var mate: int = ArcanaDefs.partner_of(arcana_id)
		if get_arcana_points(mate) > 0 or arcana_points.size() < Tuning.FATE_LOVERS_MAX:
			add_arcana_points(mate, 1)
			line += " · 搭档「%s」+1" % ArcanaDefs.get_arcana_def(mate)["name"]

	var curse_id: int = -1
	var curse_name: String = ""
	if is_reversed:
		curse_id = ArcanaDefs.CURSE_POOL[randi() % ArcanaDefs.CURSE_POOL.size()]
		var c_def: Dictionary = ArcanaDefs.get_curse_def(curse_id)
		curse_name = String(c_def["name"])
		active_curses.append({
			"id": curse_id,
			"name": curse_name,
			"short": String(c_def["short"]),
			"left": Tuning.CARD_CURSE_SEC,
		})
		curse_counts[curse_id] = int(curse_counts.get(curse_id, 0)) + 1

	var stack_rec: Dictionary = arcana_stacks.get(arcana_id, {"count": 0, "max_rarity": 0, "has_reversed": false})
	stack_rec["count"] = int(stack_rec["count"]) + 1
	stack_rec["max_rarity"] = maxi(int(stack_rec["max_rarity"]), rarity)
	stack_rec["has_reversed"] = bool(stack_rec["has_reversed"]) or is_reversed
	arcana_stacks[arcana_id] = stack_rec

	var record: Dictionary = {
		"arcana_id": arcana_id,
		"roman": String(arc_def["roman"]),
		"name": String(arc_def["name"]),
		"color": arc_def["color"],
		"rarity": rarity,
		"rarity_name": String(rar_def["name"]),
		"rarity_full_name": String(rar_def["full_name"]),
		"rarity_color": rar_def["color"],
		"is_reversed": is_reversed,
		"points_gain": gain,
		"points": points,
		"tier": tier,
		"tier_up": tier > prev_tier,
		"bonus_text": line,
		"curse_id": curse_id,
		"curse_name": curse_name,
	}
	opened_cards.append(record)
	return record


# === M4-3 武器系统与进化 ===

## 同一类的武器只能有一把（球棒和武士刀是一类）
func owns_weapon_type(weapon_id: String) -> bool:
	var t: String = WeaponDefs.get_type(weapon_id)
	for w: Dictionary in weapons:
		if WeaponDefs.get_type(String(w["id"])) == t:
			return true
	return false


## 这把能不能作为「新武器」给出来：格子没满、这一类还没有、而且是这一类的起手样子
func can_take_weapon(weapon_id: String) -> bool:
	return can_add_weapon() and not owns_weapon_type(weapon_id) and WeaponDefs.get_base_form(weapon_id) == weapon_id


func has_weapon(weapon_id: String) -> bool:
	for w: Dictionary in weapons:
		if String(w["id"]) == weapon_id:
			return true
	return false


func get_weapon_entry(weapon_id: String) -> Dictionary:
	for w: Dictionary in weapons:
		if String(w["id"]) == weapon_id:
			return w
	return {}


func get_weapons() -> Array[Dictionary]:
	return weapons


func get_weapon_count() -> int:
	return weapons.size()


func can_add_weapon() -> bool:
	return weapons.size() < Tuning.WEAPON_MAX_SLOTS


func _record_weapon_history(weapon_id: String, level: int, evolved: bool) -> void:
	if not weapon_history.has(weapon_id):
		weapon_history[weapon_id] = {"max_level": level, "evolved": evolved}
		weapon_history_order.append(weapon_id)
	else:
		var rec: Dictionary = weapon_history[weapon_id] as Dictionary
		rec["max_level"] = maxi(int(rec["max_level"]), level)
		rec["evolved"] = bool(rec["evolved"]) or evolved
		weapon_history[weapon_id] = rec


func _add_weapon_internal(weapon_id: String, start_level: int = 1, evolved: bool = false) -> bool:
	if WeaponDefs.get_def(weapon_id).is_empty():
		return false
	if has_weapon(weapon_id):
		return false
	if weapons.size() >= Tuning.WEAPON_MAX_SLOTS:
		return false
	var lv: int = clampi(start_level, 1, Tuning.WEAPON_MAX_LEVEL)
	if WeaponDefs.get_base_form(weapon_id) != weapon_id:
		lv = maxi(lv, WeaponDefs.FORM_LEVEL) # 分支武器至少是换过家伙的等级
	# 直接拿到高等级武器时，路过的岔路默认走第一条
	var mods: Array = []
	for flv: int in WeaponModDefs.FORK_LEVELS:
		var fork: Array = WeaponModDefs.get_fork(weapon_id, flv)
		if lv >= flv and not fork.is_empty():
			var own_form: String = WeaponModDefs.FORM_PREFIX + weapon_id
			mods.append(own_form if fork.has(own_form) else String(fork[0]))
	weapons.append({
		"id": weapon_id,
		"level": lv,
		"evolved": evolved,
		"mods": mods,
	})
	_record_weapon_history(weapon_id, lv, evolved)
	return true


func add_weapon(weapon_id: String, start_level: int = 1) -> bool:
	if not _add_weapon_internal(weapon_id, start_level, false):
		return false
	weapons_changed.emit()
	stats_changed.emit()
	return true


func upgrade_weapon(weapon_id: String, mod: String = "") -> int:
	# mod：岔路等级选的词条；不传就走第一条路
	for i: int in range(weapons.size()):
		var w: Dictionary = weapons[i]
		if String(w["id"]) == weapon_id:
			var cur_lv: int = int(w["level"])
			if cur_lv >= Tuning.WEAPON_MAX_LEVEL:
				return cur_lv
			var next_lv: int = cur_lv + 1
			w["level"] = next_lv
			var fork: Array = WeaponModDefs.get_fork(weapon_id, next_lv)
			if not fork.is_empty():
				var mods: Array = (w.get("mods", []) as Array).duplicate()
				var pick: String = mod if fork.has(mod) else (WeaponModDefs.FORM_PREFIX + weapon_id if fork.has(WeaponModDefs.FORM_PREFIX + weapon_id) else String(fork[0]))
				mods.append(pick)
				w["mods"] = mods
				var form: String = WeaponModDefs.form_weapon(pick)
				if not form.is_empty() and form != weapon_id and not has_weapon(form):
					w["id"] = form # 换家伙：还是这一格，换成同类里的另一把
			weapons[i] = w
			_record_weapon_history(String(w["id"]), next_lv, bool(w["evolved"]))
			weapons_changed.emit()
			stats_changed.emit()
			return next_lv
	return 0


func evolve_weapon(weapon_id: String) -> bool:
	for i: int in range(weapons.size()):
		var w: Dictionary = weapons[i]
		if String(w["id"]) == weapon_id:
			if bool(w["evolved"]):
				return false
			w["level"] = Tuning.WEAPON_MAX_LEVEL
			w["evolved"] = true
			weapons[i] = w
			_record_weapon_history(weapon_id, Tuning.WEAPON_MAX_LEVEL, true)
			var evo_name: String = WeaponDefs.get_display_name(weapon_id, true)
			SFX.play("weapon_evolve", 1.5)
			weapons_changed.emit()
			weapon_evolved.emit(weapon_id, evo_name)
			stats_changed.emit()
			return true
	return false


func set_weapon_level_directly(weapon_id: String, level: int) -> void:
	var lv: int = clampi(level, 1, Tuning.WEAPON_MAX_LEVEL)
	for i: int in range(weapons.size()):
		var w: Dictionary = weapons[i]
		if String(w["id"]) == weapon_id:
			w["level"] = lv
			weapons[i] = w
			_record_weapon_history(weapon_id, lv, bool(w["evolved"]))
			weapons_changed.emit()
			stats_changed.emit()
			return


func set_weapon_loadout(weapon_ids: Array[String], default_level: int = 1) -> void:
	# 供 --all-weapons 切换一组武器（保留已有武器的等级和进化状态）
	var prev_state: Dictionary = {}
	for w: Dictionary in weapons:
		prev_state[String(w["id"])] = w.duplicate()
	weapons.clear()
	var lv_def: int = clampi(default_level, 1, Tuning.WEAPON_MAX_LEVEL)
	for wid: String in weapon_ids:
		if weapons.size() >= Tuning.WEAPON_MAX_SLOTS:
			break
		if prev_state.has(wid):
			var old_w: Dictionary = prev_state[wid] as Dictionary
			_add_weapon_internal(wid, maxi(int(old_w["level"]), lv_def), bool(old_w["evolved"]))
		elif weapon_history.has(wid):
			var hist: Dictionary = weapon_history[wid] as Dictionary
			_add_weapon_internal(wid, maxi(int(hist["max_level"]), lv_def), bool(hist["evolved"]))
		else:
			_add_weapon_internal(wid, lv_def, false)
	weapons_changed.emit()
	stats_changed.emit()


func item_count(item_id: String) -> int:
	return acquired_items.count(item_id)


func can_offer_item(item_id: String) -> bool:
	if item_id in ["protein", "red_bull", "knee_pads", "opener"]:
		return false
	if item_count(item_id) >= int(Tuning.BUFF_LIMITS.get(item_id, 1)):
		return false
	return item_id != "opener" or weapons.any(func(w: Dictionary) -> bool: return WeaponDefs.is_melee(w["id"]))


func attack_cooldown_mult() -> float:
	var stat_red: float = hero_stats.get_attack_cooldown_reduce() if hero_stats != null else 0.0
	return maxf(0.20, 1.0 - item_count("red_bull") * Tuning.BUFF_COOLDOWN - stat_red)


func hp_bonus_mult() -> float:
	return 1.0 + item_count("knee_pads") * Tuning.BUFF_HP


func grant_item_directly(item_id: String) -> void:
	if item_count(item_id) >= int(Tuning.BUFF_LIMITS.get(item_id, 1)):
		return
	var def: Dictionary = ItemDefs.get_def(item_id)
	if def.is_empty() and MemeDefs.is_meme_id(item_id):
		grant_meme_directly(item_id)
		return
	if def.is_empty():
		return
	_acquired_set[item_id] = true
	acquired_items.append(item_id)
	item_acquired.emit(item_id, def)
	stats_changed.emit()


func grant_meme_directly(meme_id_or_key: String) -> bool:
	var def: Dictionary = MemeDefs.get_def(meme_id_or_key)
	if def.is_empty():
		return false
	var mid: String = String(def["id"])
	if _acquired_set.has(mid):
		return false
	var opt: Dictionary = MemeDefs.build_choice_option(def)
	_acquired_set[mid] = true
	acquired_items.append(mid)
	item_acquired.emit(mid, opt)
	stats_changed.emit()
	return true


func notify_meme_triggered(meme_key: String, world_pos: Vector3 = Vector3.ZERO) -> void:
	var clean_key: String = meme_key.substr(5) if meme_key.begins_with("meme_") else meme_key
	if clean_key.is_empty():
		return
	meme_trigger_counts[clean_key] = int(meme_trigger_counts.get(clean_key, 0)) + 1
	meme_triggered.emit(clean_key, world_pos)


func get_meme_trigger_count(meme_key: String) -> int:
	var clean_key: String = meme_key.substr(5) if meme_key.begins_with("meme_") else meme_key
	return int(meme_trigger_counts.get(clean_key, 0))


func add_muyu_merit(amount: int = 1) -> int:
	if amount <= 0 or not has_item("meme_muyu"):
		return muyu_merit
	var max_m: int = maxi(1, Tuning.MEME_MUYU_MAX_MERIT)
	var next_m: int = mini(max_m, muyu_merit + amount)
	if next_m != muyu_merit:
		muyu_merit = next_m
		muyu_merit_changed.emit(muyu_merit, max_m)
	return muyu_merit


func can_muyu_revive() -> bool:
	return has_item("meme_muyu") and muyu_merit >= Tuning.MEME_MUYU_MAX_MERIT


func consume_muyu_revive() -> bool:
	if not can_muyu_revive():
		return false
	muyu_merit = 0
	muyu_merit_changed.emit(0, maxi(1, Tuning.MEME_MUYU_MAX_MERIT))
	return true


func can_yanpai_reroll() -> bool:
	if not _choice_open or not has_item("meme_yanpai") or yanpai_rerolls_left <= 0:
		return false
	for opt: Dictionary in _current_choice_options:
		if String(opt.get("choice_type", "")) == "sage_gift":
			return false
	return true


func paid_reroll_cost() -> int:
	return Tuning.UPT_REROLL_BASE * maxi(1, Investigation.wanted_level) * (1 << mini(_paid_rerolls, 8))


func reroll_source() -> String:
	# 这次重随花什么：验牌次数 → 每局免费次数 → 现金；都没有返回空
	if not _choice_open:
		return ""
	for opt: Dictionary in _current_choice_options:
		if String(opt.get("choice_type", "")) == "sage_gift":
			return ""
	if can_yanpai_reroll():
		return "yanpai"
	if free_rerolls_left > 0:
		return "free"
	return "cash" if RunState.cash_on_hand >= paid_reroll_cost() else ""


func reroll_current_choice() -> Array[Dictionary]:
	var source: String = reroll_source()
	if source.is_empty():
		return []
	var prev_ids: Array[String] = []
	for opt: Dictionary in _current_choice_options:
		prev_ids.append(String(opt.get("id", "")))
	var next_picked: Array[Dictionary] = _generate_choice_options(false)
	if next_picked.size() == prev_ids.size():
		var all_same: bool = true
		for i: int in range(next_picked.size()):
			if String(next_picked[i].get("id", "")) != prev_ids[i]:
				all_same = false
				break
		if all_same:
			next_picked = _generate_choice_options(false)
	if next_picked.is_empty():
		return []
	if source == "yanpai":
		yanpai_rerolls_left = maxi(0, yanpai_rerolls_left - 1)
		notify_meme_triggered("yanpai", Vector3.ZERO)
	elif source == "free":
		free_rerolls_left -= 1
	else:
		RunState.cash_on_hand -= paid_reroll_cost()
		_paid_rerolls += 1
		RunState.cash_changed.emit(RunState.cash_on_hand, RunState.banked_total)
	_current_choice_options.clear()
	for p_opt: Dictionary in next_picked:
		_current_choice_options.append(p_opt)
	yanpai_rerolls_changed.emit(yanpai_rerolls_left)
	return _current_choice_options.duplicate(true)


func get_evolvable_weapons() -> Array[String]:
	var result: Array[String] = []
	for w: Dictionary in weapons:
		if bool(w["evolved"]):
			continue
		if int(w["level"]) < Tuning.WEAPON_MAX_LEVEL:
			continue
		var wid: String = String(w["id"])
		var req_branch: String = WeaponDefs.get_evolve_dodge_branch(wid)
		var req_min: int = WeaponDefs.get_evolve_dodge_min(wid)
		if not req_branch.is_empty() and req_min > 0:
			if get_dodge_branch_count(req_branch) >= req_min:
				result.append(wid)
			continue
		var req_item: String = WeaponDefs.get_evolve_item_id(wid)
		if not req_item.is_empty() and has_item(req_item):
			result.append(wid)
	return result


# === 平衡 2 闪避技能树查询与授予 ===

func has_dodge_node(node_id: String) -> bool:
	return _dodge_node_set.has(node_id)


## 现在是哪种冲法（iron / phantom / mobility / manhole），没选过是空
func get_dash_style() -> String:
	if acquired_dodge_nodes.is_empty():
		return ""
	return String(DodgeTreeDefs.get_def(acquired_dodge_nodes[0]).get("branch", ""))


func get_dodge_branch_count(branch_id: String) -> int:
	if branch_id == "any":
		return acquired_dodge_nodes.size()
	var cnt: int = 0
	for nid: String in acquired_dodge_nodes:
		var def: Dictionary = DodgeTreeDefs.get_def(nid)
		if String(def.get("branch", "")) == branch_id:
			cnt += 1
	return cnt


func get_dodge_node_count() -> int:
	return acquired_dodge_nodes.size()


func get_choice_offer_count() -> int:
	return _choice_offer_count


func grant_dodge_node_directly(node_id: String) -> bool:
	if _dodge_node_set.has(node_id):
		return false
	var def: Dictionary = DodgeTreeDefs.get_def(node_id)
	if def.is_empty():
		return false
	_dodge_node_set[node_id] = true
	for f: Variant in def.get("grants", []) as Array:
		_dodge_node_set[String(f)] = true
	acquired_dodge_nodes.append(node_id)
	dodge_node_acquired.emit(node_id, def)
	stats_changed.emit()
	return true


func grant_dodge_branch_full(branch_id: String) -> void:
	for nid: String in DodgeTreeDefs.get_branch_node_ids(branch_id):
		grant_dodge_node_directly(nid)


func notify_dodge_node_triggered(node_id: String, world_pos: Vector3 = Vector3.ZERO) -> void:
	if not _dodge_node_set.has(node_id):
		return
	dodge_node_triggered.emit(node_id, world_pos)


# === 主角主动招式（F / C 两槽）与槽满替换 ===

func get_skill_slots() -> Array[String]:
	return skill_slots.duplicate()


func get_skill_in_slot(slot_idx: int) -> String:
	if slot_idx < 0 or slot_idx >= skill_slots.size():
		return ""
	return skill_slots[slot_idx]


func has_skill(skill_id: String) -> bool:
	return not skill_id.is_empty() and skill_slots.has(skill_id)


func get_skill_count() -> int:
	var cnt: int = 0
	for s: String in skill_slots:
		if not s.is_empty():
			cnt += 1
	return cnt


func are_skill_slots_full() -> bool:
	return get_skill_count() >= Tuning.SKILL_MAX_SLOTS


func get_skill_level(skill_id: String) -> int:
	return int(skill_levels.get(skill_id, 1))


func get_skill_branch(skill_id: String) -> String:
	return String(skill_branches.get(skill_id, ""))


func upgrade_skill(skill_id: String, branch: String = "") -> int:
	# 升到 Lv.3 必须带打法，选定后本局不能改
	var next_lv: int = get_skill_level(skill_id) + 1
	if not has_skill(skill_id) or next_lv > Tuning.UPT_SKILL_MAX_LEVEL:
		return get_skill_level(skill_id)
	if next_lv == Tuning.UPT_SKILL_MAX_LEVEL:
		skill_branches[skill_id] = branch if branch in ["a", "b"] else "a"
	skill_levels[skill_id] = next_lv
	skills_changed.emit()
	stats_changed.emit()
	return next_lv


func grant_starter_skill() -> void:
	# 开局自带一个招式，前 30 秒就有东西可放
	if get_skill_count() == 0:
		equip_skill(Tuning.UPT_SKILL_STARTER)


func equip_skill(skill_id: String, replace_slot: int = -1) -> int:
	if not SkillDefs.is_valid_skill(skill_id):
		return -1
	if has_skill(skill_id):
		return skill_slots.find(skill_id)
	var target_slot: int = replace_slot
	if target_slot < 0:
		for i: int in range(skill_slots.size()):
			if skill_slots[i].is_empty():
				target_slot = i
				break
	if target_slot < 0 or target_slot >= skill_slots.size():
		return -1
	skill_slots[target_slot] = skill_id
	skill_acquired.emit(skill_id, target_slot)
	skills_changed.emit()
	stats_changed.emit()
	return target_slot


func has_pending_skill_replace() -> bool:
	return not _pending_replace_skill_id.is_empty()


func get_pending_replace_skill_id() -> String:
	return _pending_replace_skill_id


func resolve_skill_replace(slot_idx: int) -> bool:
	if _pending_replace_skill_id.is_empty():
		return false
	var new_sid: String = _pending_replace_skill_id
	_pending_replace_skill_id = ""
	var replaced: bool = false
	if slot_idx >= 0 and slot_idx < skill_slots.size():
		skill_levels.erase(skill_slots[slot_idx])
		skill_branches.erase(skill_slots[slot_idx])
		skill_slots[slot_idx] = new_sid
		skill_acquired.emit(new_sid, slot_idx)
		skills_changed.emit()
		stats_changed.emit()
		replaced = true
	if not _pending_choice_reasons.is_empty() and not RunState.run_ended:
		var next_reason: String = _pending_choice_reasons.pop_front()
		call_deferred("_open_next_item_choice", next_reason)
	return replaced


func get_skills_summary() -> String:
	var names: Array[String] = []
	for s: String in skill_slots:
		if not s.is_empty():
			var br_name: String = SkillDefs.get_branch_name(s, get_skill_branch(s))
			names.append("%s Lv.%d%s" % [SkillDefs.get_skill_name(s), get_skill_level(s), "·" + br_name if not br_name.is_empty() else ""])
	return "、".join(names) if not names.is_empty() else "无"


func record_weapon_damage(weapon_id: String, dmg: int) -> void:
	if weapon_id.is_empty() or dmg <= 0:
		return
	var next_total: int = int(weapon_damage_totals.get(weapon_id, 0)) + dmg
	weapon_damage_totals[weapon_id] = next_total
	weapon_damage_recorded.emit(weapon_id, dmg, next_total)


func get_weapon_damage(weapon_id: String) -> int:
	return int(weapon_damage_totals.get(weapon_id, 0))


# === 三选一道具 / 武器 / 升级 / 进化混抽 ===

func has_item(item_id: String) -> bool:
	return _acquired_set.has(item_id)


func is_item_choice_open() -> bool:
	return _choice_open


func get_current_choice_options() -> Array[Dictionary]:
	return _current_choice_options


func is_choice_open() -> bool:
	return _choice_open or has_pending_skill_replace() or not _pending_choice_reasons.is_empty()


func request_item_choice(reason: String) -> void:
	if RunState.run_ended:
		return
	if _choice_open or has_pending_skill_replace() or _is_player_casting():
		_pending_choice_reasons.append(reason)
		return
	_open_next_item_choice(reason)


func _is_player_casting() -> bool:
	# 招式放到一半不弹选卡，等放完再弹
	var m: WeaponMods = WeaponMods.current
	if not is_instance_valid(m) or not is_instance_valid(m.player):
		return false
	var runner: SkillRunner = m.player.get_skill_runner()
	return is_instance_valid(runner) and runner.is_skill_active()


func flush_pending_item_choices() -> void:
	if RunState.run_ended or _choice_open or has_pending_skill_replace() or _pending_choice_reasons.is_empty() or _is_player_casting():
		return
	call_deferred("_open_next_item_choice", _pending_choice_reasons.pop_front())


func _open_next_item_choice(reason: String) -> void:
	if _choice_open:
		_pending_choice_reasons.append(reason)
		return
	_paid_rerolls = 0
	var picked: Array[Dictionary] = _generate_choice_options(true)

	if picked.is_empty():
		_choice_open = false
		_current_choice_reason = ""
		_grant_exhausted_item_fallback(reason)
		if not _pending_choice_reasons.is_empty() and not RunState.run_ended:
			var next_reason: String = _pending_choice_reasons.pop_front()
			call_deferred("_open_next_item_choice", next_reason)
		return

	_current_choice_options.clear()
	for p_opt: Dictionary in picked:
		_current_choice_options.append(p_opt)

	_choice_open = true
	_current_choice_reason = reason
	item_choice_requested.emit(_current_choice_options.duplicate(), reason)


func _generate_choice_options(count_offer: bool) -> Array[Dictionary]:
	if count_offer:
		_choice_offer_count += 1

	var evo_pool: Array[Dictionary] = []
	for wid: String in get_evolvable_weapons():
		var def: Dictionary = WeaponDefs.get_def(wid)
		var req_name: String = WeaponDefs.get_evolve_requirement_text(wid)
		var base_name: String = String(def.get("name", wid))
		var evo_name: String = String(def.get("evolved_name", base_name))
		evo_pool.append({
			"choice_type": "evolution",
			"id": "evo_%s" % wid,
			"weapon_id": wid,
			"code": "EVO",
			"category": "★ 武器进化 ★",
			"name": evo_name,
			"subtitle": "%s Lv.5 + %s" % [base_name, req_name],
			"desc": String(def.get("evolve_desc", "")),
		})
	evo_pool.shuffle()

	var upgrade_pool: Array = [] # 每项是一组牌，岔路等级是两张
	for w: Dictionary in weapons:
		if bool(w["evolved"]):
			continue
		var cur_lv: int = int(w["level"])
		if cur_lv >= StageRun.weapon_cap():
			continue
		var wid: String = String(w["id"])
		var next_lv: int = cur_lv + 1
		var base_name: String = WeaponDefs.get_weapon_name(wid)
		var req_text: String = WeaponDefs.get_evolve_requirement_text(wid)
		var req_hint: String = ""
		if next_lv == Tuning.WEAPON_MAX_LEVEL and not req_text.is_empty():
			req_hint = "（满级后搭配「%s」可进化）" % req_text
		var fork: Array = WeaponModDefs.get_fork(wid, next_lv)
		if not fork.is_empty():
			var pair: Array = []
			var picks: Array = fork.duplicate()
			if picks.size() > Tuning.ITEM_CHOICE_COUNT:
				picks.shuffle() # 四种家伙一次摆三张，重随能看到别的
				picks.resize(Tuning.ITEM_CHOICE_COUNT)
			for mod_v: Variant in picks:
				var mod: String = String(mod_v)
				var form: String = WeaponModDefs.form_weapon(mod)
				if not form.is_empty():
					if form != wid and has_weapon(form):
						continue
					pair.append({
						"choice_type": "weapon_upgrade",
						"id": "upg_%s_%d_%s" % [wid, next_lv, mod],
						"weapon_id": wid,
						"icon_weapon_id": form,
						"weapon_mod": mod,
						"level": next_lv,
						"fork_key": "wpn_%s_%d" % [wid, next_lv],
						"code": "UPG",
						"category": "%s · 换家伙" % WeaponDefs.get_type_name(wid),
						"name": WeaponModDefs.get_mod_name(mod),
						"subtitle": "%s Lv.%d → Lv.%d · 选一把" % [base_name, cur_lv, next_lv],
						"desc": "%s\n满级进化：%s" % [WeaponModDefs.get_mod_desc(mod), WeaponDefs.get_display_name(form, true)],
					})
					continue
				pair.append({
					"choice_type": "weapon_upgrade",
					"id": "upg_%s_%d_%s" % [wid, next_lv, mod],
					"weapon_id": wid,
					"weapon_mod": mod,
					"level": next_lv,
					"fork_key": "wpn_%s_%d" % [wid, next_lv],
					"code": "UPG",
					"category": "武器岔路",
					"name": "%s·%s" % [base_name, WeaponModDefs.get_mod_name(mod)],
					"subtitle": "Lv.%d → Lv.%d · 二选一" % [cur_lv, next_lv],
					"desc": "%s\n%s" % [WeaponModDefs.get_mod_desc(mod), WeaponDefs.get_upgrade_desc(wid, next_lv).get_slice("\n", 0)],
				})
			upgrade_pool.append(pair)
			continue
		upgrade_pool.append([{
			"choice_type": "weapon_upgrade",
			"id": "upg_%s_%d" % [wid, next_lv],
			"weapon_id": wid,
			"code": "UPG",
			"category": "武器升级",
			"name": "%s Lv.%d → Lv.%d" % [base_name, cur_lv, next_lv],
			"subtitle": "质变强化!" if (next_lv == 3 or next_lv == 5) else "属性提升",
			"desc": WeaponDefs.get_upgrade_desc(wid, next_lv) + (("\n" + req_hint) if not req_hint.is_empty() else ""),
		}])
	upgrade_pool.shuffle()

	var new_weapon_pool: Array[Dictionary] = []
	if can_add_weapon():
		for w_v: Variant in WeaponDefs.get_all():
			if not (w_v is Dictionary):
				continue
			var w_def: Dictionary = w_v as Dictionary
			var wid: String = String(w_def["id"])
			if not can_take_weapon(wid):
				continue
			var kind_str: String = "近战" if int(w_def.get("kind", 0)) == WeaponDefs.KIND_MELEE else "自动"
			var parry_str: String = " · 可弹反" if bool(w_def.get("can_parry", false)) else ""
			var req_name: String = WeaponDefs.get_evolve_requirement_text(wid)
			new_weapon_pool.append({
				"choice_type": "new_weapon",
				"id": "wpn_%s" % wid,
				"weapon_id": wid,
				"code": String(w_def.get("code", "WP")),
				"category": "新类型 · %s · %s%s" % [WeaponDefs.get_type_name(wid), kind_str, parry_str],
				"name": String(w_def.get("name", wid)),
				"subtitle": ("★ 已有「%s」，满级可进化" if has_item(WeaponDefs.get_evolve_item_id(wid)) else "进化配方: + %s") % req_name,
				"desc": String(w_def.get("desc", "")),
				"weight": Tuning.UPT_TAG_BIAS if (_shares_weapon_tag(w_def.get("tags", []) as Array) or has_item(WeaponDefs.get_evolve_item_id(wid))) else 1.0,
			})
		new_weapon_pool.shuffle()

	# 闪避池：没选过冲法时是四张起手牌，选过之后只剩下一级那张
	var dodge_pool: Array[Dictionary] = []
	for d_v: Variant in DodgeTreeDefs.get_all_nodes():
		if not (d_v is Dictionary):
			continue
		var d_def: Dictionary = d_v as Dictionary
		var nid: String = String(d_def["id"])
		if _dodge_node_set.has(nid):
			continue
		if not DodgeTreeDefs.are_prereqs_met(nid, _dodge_node_set):
			continue
		var branch_id: String = String(d_def.get("branch", ""))
		var tier_n: int = int(d_def.get("tier", 1))
		var b_name: String = DodgeTreeDefs.get_branch_name(branch_id)
		var b_owned: int = get_dodge_branch_count(branch_id)
		var node_w: float = Tuning.UPT_DODGE_BIAS if b_owned > 0 else 1.0
		dodge_pool.append({
			"choice_type": "dodge_node",
			"id": nid,
			"node_id": nid,
			"branch": branch_id,
			"tier": tier_n,
			"code": "T%d" % tier_n,
			"category": "选一种冲法" if tier_n == 1 else "冲法 · %s Lv.%d" % [b_name, tier_n],
			"name": String(d_def.get("name", nid)),
			"subtitle": "选定了就不能换" if tier_n == 1 else "%s %d/3" % [b_name, b_owned],
			"desc": String(d_def.get("desc", "")),
			"weight": node_w,
		})
	dodge_pool.shuffle()

	var item_pool: Array[Dictionary] = []
	for def_v: Variant in ItemDefs.get_all():
		if not (def_v is Dictionary):
			continue
		var def: Dictionary = def_v as Dictionary
		var iid: String = String(def["id"])
		if can_offer_item(iid):
			var opt: Dictionary = def.duplicate()
			opt["choice_type"] = "item"
			var recipe_for: String = _get_recipe_weapon_name(iid)
			if not recipe_for.is_empty():
				opt["weight"] = Tuning.UPT_TAG_BIAS
				opt["subtitle"] = "★ 「%s」的进化配方" % recipe_for
			item_pool.append(opt)
	item_pool.shuffle()

	var meme_pool: Array[Dictionary] = []
	for m_v: Variant in MemeDefs.get_all():
		if not (m_v is Dictionary):
			continue
		var m_def: Dictionary = m_v as Dictionary
		var mid: String = String(m_def["id"])
		if not _acquired_set.has(mid):
			meme_pool.append(MemeDefs.build_choice_option(m_def))
	meme_pool.shuffle()

	# 主角招式池：通缉 Lv.2 起开始出现，不重复出已装备的招式；每次三选一最多出 1 个招式
	var skill_pool: Array[Dictionary] = []
	if Investigation.wanted_level >= Tuning.SKILL_UNLOCK_WANTED_LEVEL:
		var slots_full: bool = are_skill_slots_full()
		for sid: String in SkillDefs.get_all_ids():
			if has_skill(sid):
				continue
			var s_opt: Dictionary = SkillDefs.build_choice_option(sid, slots_full)
			if not s_opt.is_empty():
				skill_pool.append(s_opt)
		skill_pool.shuffle()
	var skill_up_pool: Array = []
	for sid_up: String in skill_slots:
		if not sid_up.is_empty():
			var ups: Array[Dictionary] = SkillDefs.build_upgrade_options(sid_up, get_skill_level(sid_up))
			if not ups.is_empty():
				skill_up_pool.append(ups)
	skill_up_pool.shuffle()

	var pools: Dictionary = {
		"evo": evo_pool, "upg": upgrade_pool, "new": new_weapon_pool,
		"skill": skill_pool, "skill_up": skill_up_pool, "dodge": dodge_pool,
		"item": item_pool, "meme": meme_pool,
		"used_dodge": false, "used_skill": false, "strict": true,
	}
	return _compose_offer(pools, count_offer)


# 三张牌固定分工：武器 | 招式或闪避 | 道具或梗卡。岔路会一次占两张牌；某一类空了用别的补
func _compose_offer(p: Dictionary, count_offer: bool) -> Array[Dictionary]:
	var target_n: int = maxi(1, Tuning.ITEM_CHOICE_COUNT)
	var picked: Array[Dictionary] = []
	if _choice_offer_count == 1 and (count_offer or _choice_open):
		# 本局第一次选卡固定出 3 个招式，先把核心玩法定下来
		var ids: Array = SkillDefs.get_all_ids().duplicate()
		ids.shuffle()
		for sid_v: Variant in ids:
			if picked.size() < target_n and not has_skill(String(sid_v)):
				picked.append(SkillDefs.build_choice_option(String(sid_v), are_skill_slots_full()))
		return picked

	var force_dodge: bool = Tuning.DODGE_TREE_GUARANTEE_LEVELS.has(_choice_offer_count)
	if force_dodge and get_dash_style().is_empty() and (count_offer or _choice_open):
		# 选冲法这一次整手都是冲法，不跟别的牌抢
		var styles: Array[Dictionary] = p["dodge"]
		picked.append_array(styles.slice(0, target_n))
		if picked.size() == target_n:
			return picked
		picked.clear()

	# 保底那次给冲法留一格，三张一组的「换家伙」放不下就换别的
	picked.append_array(_take_main(p, target_n - (1 if force_dodge and not (p["dodge"] as Array).is_empty() else 0)))
	if force_dodge or picked.size() < 2 or randf() < 0.5:
		picked.append_array(_take_active(p, target_n - picked.size(), force_dodge))
	if picked.size() < target_n:
		picked.append_array(_take_side(p, target_n - picked.size()))
	for pass_i: int in range(2):
		p["strict"] = pass_i == 0
		var guard: int = 0
		while picked.size() < target_n and guard < 6:
			guard += 1
			var before: int = picked.size()
			picked.append_array(_take_main(p, target_n - picked.size()))
			if picked.size() < target_n:
				picked.append_array(_take_active(p, target_n - picked.size(), false))
			if picked.size() < target_n:
				picked.append_array(_take_side(p, target_n - picked.size()))
			if picked.size() == before:
				break
	return picked


func _take_group(pool: Array, room: int) -> Array:
	# 池里每一项是一组牌（岔路是两张），取第一组放得下的
	for i: int in range(pool.size()):
		if (pool[i] as Array).size() <= room:
			var g: Array = pool[i] as Array
			pool.remove_at(i)
			return g
	return []


func _take_main(p: Dictionary, room: int) -> Array:
	if room <= 0:
		return []
	if not (p["evo"] as Array).is_empty():
		return [(p["evo"] as Array).pop_front()]
	var fresh: Array[Dictionary] = p["new"]
	if fresh.is_empty() or randf() < Tuning.UPT_SLOT_UPGRADE:
		var g: Array = _take_group(p["upg"] as Array, room)
		if not g.is_empty():
			return g
	return [] if fresh.is_empty() else [_pop_weighted_dodge_option(fresh)]


func _take_active(p: Dictionary, room: int, force_dodge: bool) -> Array:
	if room <= 0:
		return []
	var strict: bool = bool(p["strict"])
	var dodge: Array[Dictionary] = p["dodge"]
	var fresh: Array = p["skill"] as Array
	var can_dodge: bool = not dodge.is_empty() and (force_dodge or not get_dash_style().is_empty()) and not (strict and bool(p["used_dodge"]))
	var w_d: float = Tuning.UPT_SLOT_DODGE if can_dodge else 0.0
	var w_n: float = (Tuning.UPT_SLOT_SKILL_NEW * (0.5 if are_skill_slots_full() else 1.0)) if not fresh.is_empty() and not (strict and bool(p["used_skill"])) else 0.0
	var w_u: float = Tuning.UPT_SLOT_SKILL_UP if not (p["skill_up"] as Array).is_empty() and not (strict and bool(p["used_skill"])) else 0.0
	var r: float = randf() * (w_d + w_n + w_u)
	if w_d > 0.0 and (force_dodge or r < w_d):
		p["used_dodge"] = true
		return [_pop_weighted_dodge_option(dodge)]
	if w_u > 0.0 and (r < w_d + w_u or w_n <= 0.0):
		var g: Array = _take_group(p["skill_up"] as Array, room)
		if not g.is_empty():
			p["used_skill"] = true
			return g
	if w_n > 0.0:
		p["used_skill"] = true
		return [fresh.pop_front()]
	if w_d > 0.0:
		p["used_dodge"] = true
		return [_pop_weighted_dodge_option(dodge)]
	return []


func _take_side(p: Dictionary, room: int) -> Array:
	if room <= 0:
		return []
	var items: Array[Dictionary] = p["item"]
	var memes: Array = p["meme"] as Array
	if not memes.is_empty() and not bool(p.get("used_meme", false)) and (items.is_empty() or randf() < Tuning.MEME_OFFER_CHANCE):
		p["used_meme"] = true
		return [memes.pop_front()]
	return [] if items.is_empty() else [_pop_weighted_dodge_option(items)]


func _get_recipe_weapon_name(item_id: String) -> String:
	# 这件道具是哪把已有武器的进化配方
	for w: Dictionary in weapons:
		if not bool(w["evolved"]) and WeaponDefs.get_evolve_item_id(String(w["id"])) == item_id:
			return WeaponDefs.get_weapon_name(String(w["id"]))
	return ""


func _shares_weapon_tag(tags: Array) -> bool:
	for w: Dictionary in weapons:
		for t: Variant in WeaponDefs.get_def(String(w["id"])).get("tags", []) as Array:
			if tags.has(t):
				return true
	return false


func _pop_weighted_dodge_option(pool: Array[Dictionary]) -> Dictionary:
	if pool.is_empty():
		return {}
	var total_w: float = 0.0
	for opt: Dictionary in pool:
		total_w += maxf(float(opt.get("weight", 1.0)), 0.01)
	var roll: float = randf() * total_w
	var acc: float = 0.0
	for i: int in range(pool.size()):
		acc += maxf(float(pool[i].get("weight", 1.0)), 0.01)
		if roll <= acc:
			var picked_opt: Dictionary = pool[i]
			pool.remove_at(i)
			return picked_opt
	return pool.pop_back()


func _grant_exhausted_item_fallback(reason: String) -> void:
	# 武器与道具全部拿满后，升级改为发放 ¥500 + 回 30 血
	var bonus_cash: int = Tuning.ITEM_EXHAUSTED_BONUS_CASH
	var heal_hp: int = Tuning.ITEM_EXHAUSTED_HEAL_HP
	RunState.add_cash(bonus_cash)
	var popup_pos := Vector3.ZERO
	var tree: SceneTree = get_tree()
	if tree != null:
		for node: Node in tree.get_nodes_in_group(&"player"):
			if is_instance_valid(node) and node is Node3D:
				popup_pos = (node as Node3D).global_position + Vector3(0.0, 2.2, 0.0)
				if node.has_method("heal"):
					node.call("heal", heal_hp)
				break
	SFX.play("item_select")
	FX.spawn_popup(popup_pos, "构筑全满! +¥%d  HP+%d" % [bonus_cash, heal_hp], true, Palette.COIN)
	item_pool_exhausted_reward.emit(bonus_cash, heal_hp, reason)


func choose_item_by_index(index: int) -> String:
	if not _choice_open or _current_choice_options.is_empty():
		return ""
	var clamped: int = clampi(index, 0, _current_choice_options.size() - 1)
	var chosen: Dictionary = _current_choice_options[clamped]
	var discarded_list: Array[Dictionary] = []
	for opt_idx: int in range(_current_choice_options.size()):
		if opt_idx == clamped:
			continue
		var disc: Dictionary = _current_choice_options[opt_idx].duplicate(true)
		disc["crumpled"] = true
		discarded_list.append(disc)
	var choice_type: String = String(chosen.get("choice_type", "item"))
	var iid: String = String(chosen.get("id", ""))

	_choice_open = false
	_current_choice_options.clear()

	var bonus: Dictionary = _take_priestess_bonus(discarded_list, chosen)
	for disc_opt: Dictionary in discarded_list:
		discard_pile.append(disc_opt)
		card_discarded.emit(disc_opt)

	if choice_type == "evolution":
		var wid: String = String(chosen.get("weapon_id", ""))
		evolve_weapon(wid)
	elif choice_type == "weapon_upgrade":
		var wid: String = String(chosen.get("weapon_id", ""))
		upgrade_weapon(wid, String(chosen.get("weapon_mod", "")))
	elif choice_type == "new_weapon":
		var wid: String = String(chosen.get("weapon_id", ""))
		add_weapon(wid, 1)
	elif choice_type == "dodge_node":
		var nid: String = String(chosen.get("node_id", iid))
		grant_dodge_node_directly(nid)
	elif choice_type == "skill":
		var sid: String = String(chosen.get("skill_id", ""))
		if are_skill_slots_full() and not has_skill(sid):
			_pending_replace_skill_id = sid
			skill_replace_requested.emit(sid, skill_slots.duplicate())
			return iid
		equip_skill(sid)
	elif choice_type == "skill_up":
		upgrade_skill(String(chosen.get("skill_id", "")), String(chosen.get("skill_branch", "")))
	elif choice_type == "sage_gift":
		acquire_sage_gift(iid, chosen)
	else:
		if item_count(iid) < int(Tuning.BUFF_LIMITS.get(iid, 1)):
			_acquired_set[iid] = true
			acquired_items.append(iid)
			item_acquired.emit(iid, chosen)
			stats_changed.emit()
		# 14 号梗卡『小丑竟是我自己』：选中后立刻再来一次三选一（标题「小丑竟是我自己」）
		if iid == "meme_clown":
			notify_meme_triggered("clown", Vector3.ZERO)
			_pending_choice_reasons.push_front("小丑竟是我自己")
	if not bonus.is_empty():
		_apply_bonus_option(bonus)

	if not _pending_choice_reasons.is_empty() and not RunState.run_ended:
		var next_reason: String = _pending_choice_reasons.pop_front()
		call_deferred("_open_next_item_choice", next_reason)

	return iid


## 女祭司：从没选的牌里再白拿一张。要换招式、要挤武器位的不拿，同一把武器的两条岔路只能走一条
func _take_priestess_bonus(rest: Array[Dictionary], chosen: Dictionary) -> Dictionary:
	if not has_fate(FateDefs.PRIESTESS):
		return {}
	var ok: Array[Dictionary] = []
	for opt: Dictionary in rest:
		var ct: String = String(opt.get("choice_type", "item"))
		if ct == "sage_gift" or ct == "evolution":
			continue
		if opt.has("fork_key") and String(opt["fork_key"]) == String(chosen.get("fork_key", "")):
			continue
		if ct == "skill_up" and String(opt.get("skill_id", "")) == String(chosen.get("skill_id", "")):
			continue
		var free_slots: int = skill_slots.count("") - int(String(chosen.get("choice_type", "")) == "skill")
		if ct == "skill" and free_slots <= 0:
			continue
		if ct == "new_weapon" and weapons.size() + int(String(chosen.get("choice_type", "")) == "new_weapon") >= Tuning.WEAPON_MAX_SLOTS:
			continue
		ok.append(opt)
	if ok.is_empty():
		return {}
	var got: Dictionary = ok.pick_random()
	rest.erase(got)
	return got


func _apply_bonus_option(opt: Dictionary) -> void:
	var iid: String = String(opt.get("id", ""))
	match String(opt.get("choice_type", "item")):
		"weapon_upgrade":
			upgrade_weapon(String(opt.get("weapon_id", "")), String(opt.get("weapon_mod", "")))
		"new_weapon":
			add_weapon(String(opt.get("weapon_id", "")), 1)
		"dodge_node":
			grant_dodge_node_directly(String(opt.get("node_id", iid)))
		"skill":
			equip_skill(String(opt.get("skill_id", "")))
		"skill_up":
			upgrade_skill(String(opt.get("skill_id", "")), String(opt.get("skill_branch", "")))
		_:
			grant_item_directly(iid)
	var p: Node3D = get_tree().get_first_node_in_group("player") as Node3D
	if p != null:
		FX.spawn_popup(p.global_position + Vector3(0.0, 2.5, 0.0), "女祭司：再送「%s」" % String(opt.get("name", "")), true, Color("#e0a92e"))


func notify_item_triggered(item_id: String, world_pos: Vector3 = Vector3.ZERO) -> void:
	if not _acquired_set.has(item_id):
		return
	item_effect_triggered.emit(item_id, world_pos)


func notify_passive_item_once(item_id: String, world_pos: Vector3 = Vector3.ZERO) -> void:
	if not _acquired_set.has(item_id) or _passive_effect_notified.has(item_id):
		return
	_passive_effect_notified[item_id] = true
	item_effect_triggered.emit(item_id, world_pos)


func consume_cicada_shell() -> bool:
	if not has_item("cicada_shell") or cicada_used:
		return false
	cicada_used = true
	cicada_consumed.emit()
	return true


# === 属性加成汇总接口 ===

## 粗估现在每秒能打出多少：只拿来和上一场单挑时比「变强了几倍」，给下一只 Boss 定血
func power_index() -> float:
	var arr: Array[float] = []
	for w: Dictionary in weapons:
		var s: Dictionary = WeaponDefs.get_level_stats(String(w["id"]), int(w["level"]), bool(w["evolved"]))
		arr.append(float(s["damage"]) * (1.0 + float(s["crit_chance"]) + get_crit_chance_bonus()) / maxf(float(s["cooldown"]), 0.12))
	arr.sort()
	arr.reverse()
	var sum: float = 1.0
	for i: int in range(arr.size()):
		sum += arr[i] * (1.0 if i == 0 else 0.35)
	var tiers: float = 0.0
	for id: Variant in arcana_points.keys():
		tiers += float(get_arcana_tier(int(id))) * get_arcana_power(int(id))
	return sum * get_damage_mult() / maxf(attack_cooldown_mult(), 0.3) * (1.0 + 0.05 * tiers + 0.12 * float(duos.size()))


func get_damage_mult() -> float:
	var stat_dmg: float = hero_stats.get_damage_bonus() if hero_stats != null else 0.0
	var m: float = (1.0 + item_count("protein") * Tuning.BUFF_DAMAGE + stat_dmg + _wanted_fallback_damage_bonus) * _nailong_mult("damage") * StageRun.rule_mult * FateRuntime.damage_mult()
	if meme_gorilla_active and has_item("meme_gorilla"):
		m *= Tuning.MEME_GORILLA_DAMAGE_MULT
	return m


func compute_attack_damage(base_damage: int) -> int:
	if base_damage <= 0:
		return 0
	var raw := float(base_damage) * get_damage_mult()
	var whole := floori(raw)
	return whole + int(raw > whole and randf() < raw - whole)


func get_greedy_speed_bonus() -> float:
	if not has_item("greedy_speed"):
		return 0.0
	var step_cash: int = maxi(Tuning.ITEM_GREEDY_STEP_CASH, 1)
	var steps: int = RunState.cash_on_hand / step_cash
	var bonus: float = minf(float(steps) * Tuning.ITEM_GREEDY_SPEED_PER_STEP, Tuning.ITEM_GREEDY_SPEED_MAX)
	if bonus > 0.001:
		notify_passive_item_once("greedy_speed", Vector3.ZERO)
	return bonus


func get_move_speed_mult() -> float:
	var stat_spd: float = hero_stats.get_move_speed_bonus() if hero_stats != null else 0.0
	return (1.0 + get_greedy_speed_bonus() + stat_spd) * _nailong_mult("speed")


func get_knockback_mult() -> float:
	var stat_kb: float = hero_stats.get_knockback_bonus() if hero_stats != null else 0.0
	var m: float = 1.0 + stat_kb
	if has_sage_gift("sage_newton"):
		m *= 2.0
	return m


func get_coin_mult(is_explosion_break: bool = false) -> float:
	var m: float = (1.0 + _bonus_coins) * _nailong_mult("coins")
	if is_explosion_break and has_item("blast_dividend"):
		m *= Tuning.ITEM_BLAST_DIVIDEND_MULT
	return m


func get_investigation_rate_mult() -> float:
	var curse_cnt: int = int(curse_counts.get(ArcanaDefs.CURSE_INVESTIGATION_SPEED, 0))
	var curse_factor: float = 1.0 + float(curse_cnt) * Tuning.CURSE_INVESTIGATION_SPEED_ADD
	return clampf(curse_factor, Tuning.INVESTIGATION_RATE_MIN_MULT, 3.0)


func get_reinforce_interval_mult() -> float:
	var bonus: float = 0.0
	if has_item("siren_jammer"):
		bonus += Tuning.ITEM_SIREN_JAMMER_REINFORCE_ADD
	return clampf(1.0 + bonus, 1.0, 3.0)


func get_bomb_radius_mult() -> float:
	return 1.0 + _bonus_bomb_radius


func get_bomb_jump_height_mult() -> float:
	return 1.0


func get_bomb_jump_dist_mult() -> float:
	return Tuning.ITEM_SPRING_BOOTS_DIST_MULT if has_item("spring_boots") else 1.0


func get_bomb_self_damage_mult() -> float:
	# 愚者Ⅰ阶起炸弹不伤自己
	return 0.0 if has_item("spring_boots") or get_arcana_tier(ArcanaDefs.FOOL) > 0 else 1.0


func get_dash_cooldown_mult() -> float:
	var mult: float = 1.0
	if has_dodge_node("iron_t1"):
		mult *= (1.0 - Tuning.DODGE_IRON_T1_CD_REDUCE)
	if has_dodge_node("mobility_t1"):
		mult *= (1.0 - Tuning.DODGE_MOBILITY_T1_CD_REDUCE)
	if has_dodge_node("manhole_1"): # 钻地一秒谁也打不着，换来的是冷却长；从钻出来开始算
		mult *= 1.5 if has_dodge_node("manhole_3") else 1.9
	if hero_stats != null:
		mult *= hero_stats.get_dash_cooldown_mult()
	mult *= FateRuntime.dash_cd_mult()
	return mult * _nailong_mult("dash_cooldown")


func get_dash_bonus_damage() -> int:
	return 0


func get_wall_damage_mult() -> int:
	return Tuning.ITEM_DEMOLITION_WALL_MULT if has_item("demolition_crew") else 1


func get_magnet_mult() -> float:
	return (Tuning.ITEM_MAGNET_RANGE_MULT if has_item("magnet") else 1.0) * _nailong_mult("magnet")


func get_shard_drop_rate_mult() -> float:
	return (Tuning.ITEM_MAGNET_DROP_RATE_MULT if has_item("magnet") else 1.0) * _nailong_mult("drops")


func get_police_damage_mult() -> float:
	var cnt: int = int(curse_counts.get(ArcanaDefs.CURSE_POLICE_DAMAGE, 0))
	return 1.0 + float(cnt) * Tuning.CURSE_POLICE_DAMAGE_ADD


func get_caught_keep_ratio() -> float:
	var cnt: int = int(curse_counts.get(ArcanaDefs.CURSE_CONFISCATE_RATIO, 0))
	var confiscate_add: float = float(cnt) * Tuning.CURSE_CONFISCATE_RATIO_ADD
	var base_keep: float = Investigation.get_base_caught_keep_ratio()
	return clampf(base_keep - confiscate_add, 0.0, 1.0)


func get_police_touch_gold_loss() -> int:
	var cnt: int = int(curse_counts.get(ArcanaDefs.CURSE_POLICE_TOUCH_GOLD, 0))
	return cnt * maxi(Tuning.CURSE_POLICE_TOUCH_GOLD_LOSS, roundi(float(RunState.cash_on_hand) * Tuning.CURSE_POLICE_TOUCH_GOLD_RATIO))


func is_slot_full_waiting() -> bool:
	return _slot_full_waiting


# === 结算与日志格式化 ===

func get_cards_by_rarity_summary() -> String:
	if opened_cards.is_empty():
		return "无"
	var parts: Array[String] = []
	for r: int in range(ArcanaDefs.RARITY_LEGENDARY, -1, -1):
		var names: Array[String] = []
		for rec: Dictionary in opened_cards:
			if int(rec["rarity"]) == r:
				var nm: String = "%s%s" % [String(rec["name"]), "(逆)" if bool(rec["is_reversed"]) else ""]
				names.append(nm)
		if not names.is_empty():
			var r_def: Dictionary = ArcanaDefs.get_rarity_def(r)
			parts.append("%s: %s" % [String(r_def["name"]), "、".join(names)])
	return " | ".join(parts)


func get_items_summary() -> String:
	if acquired_items.is_empty():
		return "无"
	var names: Array[String] = []
	for iid: String in acquired_items:
		var nm: String = MemeDefs.get_meme_name(iid) if MemeDefs.is_meme_id(iid) else ItemDefs.get_item_name(iid)
		if iid == "cicada_shell" and cicada_used:
			nm += "(已用)"
		names.append(nm)
	return "、".join(names)


func get_dodge_nodes_summary() -> String:
	if acquired_dodge_nodes.is_empty():
		return "无"
	var parts: Array[String] = []
	for bid: String in DodgeTreeDefs.ALL_BRANCHES:
		var b_names: Array[String] = []
		for nid: String in acquired_dodge_nodes:
			var def: Dictionary = DodgeTreeDefs.get_def(nid)
			if String(def.get("branch", "")) == bid:
				b_names.append(String(def.get("name", nid)))
		if not b_names.is_empty():
			parts.append("%s: %s" % [DodgeTreeDefs.get_branch_name(bid), "、".join(b_names)])
	return " | ".join(parts) if not parts.is_empty() else "无"


func get_weapons_summary() -> String:
	if weapon_history_order.is_empty():
		return "球棒 Lv.1"
	var parts: Array[String] = []
	for wid: String in weapon_history_order:
		var rec: Dictionary = weapon_history.get(wid, {"max_level": 1, "evolved": false}) as Dictionary
		var lv: int = int(rec.get("max_level", 1))
		var evo: bool = bool(rec.get("evolved", false))
		if evo:
			var evo_nm: String = WeaponDefs.get_display_name(wid, true)
			parts.append("%s(进化)" % evo_nm)
		else:
			parts.append("%s Lv.%d" % [WeaponDefs.get_weapon_name(wid), lv])
	return "、".join(parts)


func get_active_weapons_log_text() -> String:
	if weapons.is_empty():
		return "无"
	var parts: Array[String] = []
	for w: Dictionary in weapons:
		var wid: String = String(w["id"])
		var lv: int = int(w["level"])
		var evo: bool = bool(w["evolved"])
		if evo:
			parts.append("%s[进化]" % WeaponDefs.get_display_name(wid, true))
		else:
			parts.append("%s Lv.%d" % [WeaponDefs.get_weapon_name(wid), lv])
	return " / ".join(parts)


func get_opened_cards_log_text() -> String:
	if opened_cards.is_empty():
		return "无"
	var arr: Array[String] = []
	for rec: Dictionary in opened_cards:
		var rev: String = "逆" if bool(rec["is_reversed"]) else ""
		arr.append("%s[%s%s]" % [String(rec["name"]), String(rec["rarity_name"]), rev])
	return ", ".join(arr)


func get_stats_summary_text() -> String:
	var dmg_p: int = int(roundf((get_damage_mult() - 1.0) * 100.0))
	var spd_p: int = int(roundf((get_move_speed_mult() - 1.0) * 100.0))
	var kb_p: int = int(roundf((get_knockback_mult() - 1.0) * 100.0))
	var coin_p: int = int(roundf(_bonus_coins * 100.0))
	var rein_p: int = int(roundf((get_reinforce_interval_mult() - 1.0) * 100.0))
	var rad_p: int = int(roundf((get_bomb_radius_mult() - 1.0) * 100.0))
	var jmp_p: int = int(roundf((get_bomb_jump_height_mult() - 1.0) * 100.0))
	return "伤害+%d%% 移速+%d%% 击退+%d%% 金币+%d%% 增援间隔+%d%% 爆径+%d%% 跳高+%d%%" % [
		dmg_p, spd_p, kb_p, coin_p, rein_p, rad_p, jmp_p
	]


# === 课本 Boss：智者的馈赠 & 归零快照/恢复 ===

func has_sage_gift(gift_id: String) -> bool:
	return _sage_gift_set.has(gift_id)


func acquire_sage_gift(gift_id: String, gift_def: Dictionary = {}) -> void:
	if gift_id.is_empty():
		return
	if not _sage_gift_set.has(gift_id):
		_sage_gift_set[gift_id] = true
		acquired_sage_gifts.append(gift_id)
		if gift_id == "sage_schrodinger":
			sage_box_available = true
	sage_gift_acquired.emit(gift_id, gift_def)
	stats_changed.emit()


func request_sage_gift_choice(book_type: String) -> void:
	if RunState.run_ended:
		return
	var bdef: Dictionary = TextbookDefs.get_book_def(book_type)
	var gifts: Array = bdef.get("gifts", []) as Array
	if gifts.is_empty():
		return
	_current_choice_options.clear()
	for g_v: Variant in gifts:
		if g_v is Dictionary:
			_current_choice_options.append((g_v as Dictionary).duplicate())
	_choice_open = true
	var bname: String = String(bdef.get("name", "课本"))
	item_choice_requested.emit(_current_choice_options.duplicate(), "击败《%s》· 智者的馈赠三选一" % bname)


func get_sage_gifts_summary() -> String:
	if acquired_sage_gifts.is_empty():
		return "无"
	var names: Array[String] = []
	for gid: String in acquired_sage_gifts:
		names.append(TextbookDefs.get_gift_name(gid))
	return "、".join(names)


func capture_snapshot() -> Dictionary:
	return {
		"slot_shards": slot_shards.duplicate(),
		"slot_part": slot_part,
		"opened_cards": opened_cards.duplicate(true),
		"arcana_stacks": arcana_stacks.duplicate(true),
		"active_curses": active_curses.duplicate(true),
		"curse_counts": curse_counts.duplicate(true),
		"arcana_points": arcana_points.duplicate(),
		"fates": fates.duplicate(),
		"duos": duos.duplicate(),
		"acquired_items": acquired_items.duplicate(),
		"_acquired_set": _acquired_set.duplicate(),
		"cicada_used": cicada_used,
		"yanpai_rerolls_left": yanpai_rerolls_left,
		"muyu_merit": muyu_merit,
		"meme_trigger_counts": meme_trigger_counts.duplicate(true),
		"discard_pile": discard_pile.duplicate(true),
		"weapons": weapons.duplicate(true),
		"weapon_history": weapon_history.duplicate(true),
		"weapon_history_order": weapon_history_order.duplicate(),
		"acquired_dodge_nodes": acquired_dodge_nodes.duplicate(),
		"_dodge_node_set": _dodge_node_set.duplicate(),
		"skill_slots": skill_slots.duplicate(),
		"skill_levels": skill_levels.duplicate(),
		"skill_branches": skill_branches.duplicate(),
		"free_rerolls_left": free_rerolls_left,
		"sage_box_available": sage_box_available,
		"acquired_sage_gifts": acquired_sage_gifts.duplicate(),
		"_sage_gift_set": _sage_gift_set.duplicate(),
		"trash_cards": trash_cards.duplicate(true),
		"hero_stats": hero_stats.capture_snapshot() if hero_stats != null else {},
		"shop67": shop67.capture_snapshot() if shop67 != null else {},
		"_wanted_fallback_damage_bonus": _wanted_fallback_damage_bonus,
	}


func restore_snapshot(snap: Dictionary) -> void:
	sage_box_available = bool(snap.get("sage_box_available", false))
	slot_shards.clear()
	for s_v: Variant in (snap.get("slot_shards", []) as Array):
		slot_shards.append(int(s_v))
	slot_part = float(snap.get("slot_part", 0.0))
	opened_cards.clear()
	for c_v: Variant in (snap.get("opened_cards", []) as Array):
		if c_v is Dictionary:
			opened_cards.append((c_v as Dictionary).duplicate(true))
	arcana_stacks = (snap.get("arcana_stacks", {}) as Dictionary).duplicate(true)
	active_curses.clear()
	for cu_v: Variant in (snap.get("active_curses", []) as Array):
		if cu_v is Dictionary:
			active_curses.append((cu_v as Dictionary).duplicate(true))
	curse_counts = (snap.get("curse_counts", {}) as Dictionary).duplicate(true)
	arcana_points = (snap.get("arcana_points", {}) as Dictionary).duplicate()
	fates.clear()
	for fa_v: Variant in (snap.get("fates", []) as Array):
		fates.append(String(fa_v))
	duos.clear()
	for du_v: Variant in (snap.get("duos", []) as Array):
		duos.append(int(du_v))
	_refresh_arcana_stat_bonus()
	acquired_items.clear()
	for i_v: Variant in (snap.get("acquired_items", []) as Array):
		acquired_items.append(String(i_v))
	_acquired_set = (snap.get("_acquired_set", {}) as Dictionary).duplicate()
	cicada_used = bool(snap.get("cicada_used", false))
	yanpai_rerolls_left = int(snap.get("yanpai_rerolls_left", Tuning.MEME_YANPAI_MAX_USES))
	muyu_merit = int(snap.get("muyu_merit", 0))
	meme_trigger_counts = (snap.get("meme_trigger_counts", {}) as Dictionary).duplicate(true)
	discard_pile.clear()
	for dp_v: Variant in (snap.get("discard_pile", []) as Array):
		if dp_v is Dictionary:
			discard_pile.append((dp_v as Dictionary).duplicate(true))
	weapons.clear()
	for w_v: Variant in (snap.get("weapons", []) as Array):
		if w_v is Dictionary:
			weapons.append((w_v as Dictionary).duplicate(true))
	weapon_history = (snap.get("weapon_history", {}) as Dictionary).duplicate(true)
	weapon_history_order.clear()
	for wo_v: Variant in (snap.get("weapon_history_order", []) as Array):
		weapon_history_order.append(String(wo_v))
	acquired_dodge_nodes.clear()
	for d_v: Variant in (snap.get("acquired_dodge_nodes", []) as Array):
		acquired_dodge_nodes.append(String(d_v))
	_dodge_node_set = (snap.get("_dodge_node_set", {}) as Dictionary).duplicate()
	skill_slots = ["", ""]
	var sk_arr: Array = snap.get("skill_slots", []) as Array
	for si: int in range(mini(sk_arr.size(), skill_slots.size())):
		skill_slots[si] = String(sk_arr[si])
	skill_levels = (snap.get("skill_levels", {}) as Dictionary).duplicate()
	skill_branches = (snap.get("skill_branches", {}) as Dictionary).duplicate()
	free_rerolls_left = int(snap.get("free_rerolls_left", 0))
	_pending_replace_skill_id = ""
	acquired_sage_gifts.clear()
	for g_v: Variant in (snap.get("acquired_sage_gifts", []) as Array):
		acquired_sage_gifts.append(String(g_v))
	_sage_gift_set = (snap.get("_sage_gift_set", {}) as Dictionary).duplicate()
	_restore_shop67_and_stats_snapshot(snap)
	slot_changed.emit(slot_shards.duplicate(), false)
	weapons_changed.emit()
	skills_changed.emit()
	stats_changed.emit()


## 退出游戏时存的：在上面那份快照之外，再记正排着队没选的强化
func capture_for_save() -> Dictionary:
	var d: Dictionary = capture_snapshot()
	var wait: Array[String] = _pending_choice_reasons.duplicate()
	if _choice_open:
		wait.push_front(_current_choice_reason)
	wait.append_array(_waiting)
	d["waiting"] = wait
	d["weapon_damage_totals"] = weapon_damage_totals.duplicate()
	d["_overflow_shards"] = _overflow_shards.duplicate()
	d["_choice_offer_count"] = _choice_offer_count
	return d


func restore_from_save(d: Dictionary) -> void:
	reset_for_run()
	restore_snapshot(d)
	weapon_damage_totals = (d.get("weapon_damage_totals", {}) as Dictionary).duplicate()
	_overflow_shards.assign(d.get("_overflow_shards", []))
	_choice_offer_count = int(d.get("_choice_offer_count", 0))
	_waiting.assign(d.get("waiting", []))


var _waiting: Array[String] = [] # 从存档读回来、还没重新弹出来的选强化


func take_waiting() -> Array[String]:
	var w: Array[String] = _waiting.duplicate()
	_waiting.clear()
	return w


## 正在开牌，数据是半截的，这时候别存
func is_mid_open() -> bool:
	return _slot_full_waiting or has_pending_skill_replace()


func _nailong_mult(key: String) -> float:
	var player := get_tree().get_first_node_in_group("player")
	return float(player.get_meta("nailong_" + key, 1.0)) if is_instance_valid(player) else 1.0


# === 67 商店、垃圾桶弃牌与基础属性扩展 ===

signal hero_stat_upgraded(stat_id: String, new_level: int, is_auto: bool)
signal hero_auto_train_changed(stat_id: String)
signal shop67_restocked(wanted_level: int)
signal trash_cards_changed()

var hero_stats: HeroStats = null
var shop67: Shop67State = null
var trash_cards: Array[Dictionary] = []
var _wanted_fallback_damage_bonus: float = 0.0
var _auto_train_busy: bool = false


func _init_shop67_and_stats() -> void:
	if hero_stats == null:
		hero_stats = HeroStats.new()
	if shop67 == null:
		shop67 = Shop67State.new()
	if not card_discarded.is_connected(_on_card_discarded_for_trash):
		card_discarded.connect(_on_card_discarded_for_trash)
	if not RunState.cash_changed.is_connected(_on_cash_changed_auto_train):
		RunState.cash_changed.connect(_on_cash_changed_auto_train)
	if not Investigation.wanted_level_up.is_connected(_on_wanted_level_up_shop67):
		Investigation.wanted_level_up.connect(_on_wanted_level_up_shop67)


func _reset_shop67_and_stats() -> void:
	if hero_stats == null:
		hero_stats = HeroStats.new()
	else:
		hero_stats.reset_for_run()
	if shop67 == null:
		shop67 = Shop67State.new()
	trash_cards.clear()
	_wanted_fallback_damage_bonus = 0.0
	shop67.reset_for_run(self)
	trash_cards_changed.emit()
	hero_auto_train_changed.emit("")


func _restore_shop67_and_stats_snapshot(snap: Dictionary) -> void:
	trash_cards.clear()
	for tc_v: Variant in (snap.get("trash_cards", []) as Array):
		if tc_v is Dictionary:
			trash_cards.append((tc_v as Dictionary).duplicate(true))
	if hero_stats == null:
		hero_stats = HeroStats.new()
	if snap.has("hero_stats") and snap["hero_stats"] is Dictionary:
		hero_stats.restore_snapshot(snap["hero_stats"] as Dictionary)
	if shop67 == null:
		shop67 = Shop67State.new()
	if snap.has("shop67") and snap["shop67"] is Dictionary:
		shop67.restore_snapshot(snap["shop67"] as Dictionary)
	_wanted_fallback_damage_bonus = float(snap.get("_wanted_fallback_damage_bonus", 0.0))
	trash_cards_changed.emit()


func _on_card_discarded_for_trash(opt: Dictionary) -> void:
	record_trash_card(opt)


func record_trash_card(opt: Dictionary) -> void:
	if opt.is_empty():
		return
	var copy: Dictionary = opt.duplicate(true)
	copy["crumpled"] = true
	trash_cards.append(copy)
	trash_cards_changed.emit()


func record_skill_replace_abandoned(skill_id: String) -> void:
	if skill_id.is_empty() or not SkillDefs.is_valid_skill(skill_id):
		return
	var opt: Dictionary = SkillDefs.build_choice_option(skill_id, false)
	if not opt.is_empty():
		record_trash_card(opt)


func _on_wanted_level_up_shop67(new_level: int) -> void:
	_wanted_fallback_damage_bonus += Tuning.STAT_WANTED_DMG_PER_LV
	if shop67 != null and shop67.on_wanted_level_up(self, new_level):
		shop67_restocked.emit(new_level)
	stats_changed.emit()


func _on_cash_changed_auto_train(_cash_on_hand: int, _banked_total: int) -> void:
	if _auto_train_busy or hero_stats == null or RunState.run_ended:
		return
	if hero_stats.auto_train_stat.is_empty():
		return
	_run_auto_train()


func _run_auto_train() -> void:
	if _auto_train_busy or hero_stats == null:
		return
	_auto_train_busy = true
	var prev_auto: String = hero_stats.auto_train_stat
	var upgrades: Array[Dictionary] = hero_stats.try_auto_train()
	_auto_train_busy = false
	for res: Dictionary in upgrades:
		var sid: String = String(res.get("stat_id", ""))
		var lv: int = int(res.get("new_level", 0))
		hero_stat_upgraded.emit(sid, lv, true)
		stats_changed.emit()
	if hero_stats.auto_train_stat != prev_auto:
		hero_auto_train_changed.emit(hero_stats.auto_train_stat)


func buy_hero_stat(stat_id: String) -> Dictionary:
	if hero_stats == null:
		hero_stats = HeroStats.new()
	var prev_auto: String = hero_stats.auto_train_stat
	_auto_train_busy = true
	var res: Dictionary = hero_stats.buy_level(stat_id)
	_auto_train_busy = false
	if bool(res.get("ok", false)):
		var lv: int = int(res.get("new_level", 0))
		hero_stat_upgraded.emit(stat_id, lv, false)
		stats_changed.emit()
		if hero_stats.auto_train_stat != prev_auto:
			hero_auto_train_changed.emit(hero_stats.auto_train_stat)
	return res


func set_auto_train_stat(stat_id: String) -> String:
	if hero_stats == null:
		hero_stats = HeroStats.new()
	var next_stat: String = hero_stats.set_auto_train(stat_id)
	hero_auto_train_changed.emit(next_stat)
	if not next_stat.is_empty():
		_run_auto_train()
	return hero_stats.auto_train_stat


func get_skill_cooldown_mult() -> float:
	return (hero_stats.get_skill_cooldown_mult() if hero_stats != null else 1.0) * FateRuntime.skill_cd_mult()


func get_dash_distance_mult() -> float:
	return hero_stats.get_dash_distance_mult() if hero_stats != null else 1.0


func get_wall_damage_bonus() -> int:
	return hero_stats.get_wall_damage_bonus() if hero_stats != null else 0


func get_crit_chance_bonus() -> float:
	return hero_stats.get_crit_chance_bonus() if hero_stats != null else 0.0


func get_crit_damage_mult() -> float:
	var add: float = hero_stats.get_crit_damage_mult_add() if hero_stats != null else 0.0
	return Tuning.MEME_CRIT_MULT + add


func get_armor_break_damage_mult() -> float:
	return hero_stats.get_armor_break_damage_mult() if hero_stats != null else 1.0


func get_armor_crack_bonus() -> int:
	return hero_stats.get_armor_crack_bonus() if hero_stats != null else 0


func can_vitality_lethal_save() -> bool:
	return hero_stats != null and hero_stats.can_vitality_lethal_save()


func consume_vitality_lethal_save() -> bool:
	return hero_stats != null and hero_stats.consume_vitality_lethal_save()


func apply_shop_card_option(opt: Dictionary, is_used: bool, player: Node = null) -> Dictionary:
	var choice_type: String = String(opt.get("choice_type", "item"))
	var iid: String = String(opt.get("id", ""))
	if choice_type == "evolution":
		evolve_weapon(String(opt.get("weapon_id", "")))
	elif choice_type == "weapon_upgrade":
		upgrade_weapon(String(opt.get("weapon_id", "")), String(opt.get("weapon_mod", "")))
	elif choice_type == "skill_up":
		upgrade_skill(String(opt.get("skill_id", "")), String(opt.get("skill_branch", "")))
	elif choice_type == "new_weapon":
		add_weapon(String(opt.get("weapon_id", "")), 1)
	elif choice_type == "dodge_node":
		grant_dodge_node_directly(String(opt.get("node_id", iid)))
	elif choice_type == "skill":
		var sid: String = String(opt.get("skill_id", ""))
		if are_skill_slots_full() and not has_skill(sid):
			equip_skill(sid, 0)
		else:
			equip_skill(sid)
	elif choice_type == "sage_gift":
		acquire_sage_gift(iid, opt)
	elif choice_type == "meme" or MemeDefs.is_meme_id(iid):
		grant_meme_directly(iid)
	else:
		grant_item_directly(iid)

	var hp_penalty: int = 0
	if is_used:
		var target_player: Node = player
		if not is_instance_valid(target_player) and get_tree() != null:
			target_player = get_tree().get_first_node_in_group(&"player")
		if is_instance_valid(target_player) and target_player.has_method("apply_used_card_hp_penalty"):
			hp_penalty = int(target_player.call("apply_used_card_hp_penalty", Tuning.SHOP_USED_CARD_HP_PENALTY, Tuning.SHOP_USED_CARD_MIN_MAX_HP))
	return {"id": iid, "hp_penalty": hp_penalty}


func get_all_acquired_card_options() -> Array[Dictionary]:
	var cards: Array[Dictionary] = []
	for w: Dictionary in weapons:
		var wid: String = String(w.get("id", ""))
		var lv: int = int(w.get("level", 1))
		var evo: bool = bool(w.get("evolved", false))
		var wdef: Dictionary = WeaponDefs.get_def(wid)
		if wdef.is_empty():
			continue
		cards.append({
			"choice_type": "evolution" if evo else ("weapon_upgrade" if lv > 1 else "new_weapon"),
			"id": "evo_%s" % wid if evo else "wpn_%s" % wid,
			"weapon_id": wid,
			"next_level": lv,
			"name": WeaponDefs.get_display_name(wid, evo),
			"subtitle": "已进化" if evo else ("武器 · Lv.%d" % lv),
			"desc": String(wdef.get("evolve_desc", "")) if evo else String(wdef.get("desc", "")),
		})
	for sid: String in skill_slots:
		if sid.is_empty():
			continue
		var sopt: Dictionary = SkillDefs.build_choice_option(sid, false)
		if not sopt.is_empty():
			sopt["subtitle"] = "招式 · Lv.%d%s" % [get_skill_level(sid), " · " + SkillDefs.get_branch_name(sid, get_skill_branch(sid)) if not get_skill_branch(sid).is_empty() else ""]
			cards.append(sopt)
	for nid: String in acquired_dodge_nodes:
		var ddef: Dictionary = DodgeTreeDefs.get_def(nid)
		if ddef.is_empty():
			continue
		var bname: String = DodgeTreeDefs.get_branch_name(String(ddef.get("branch", "")))
		cards.append({
			"choice_type": "dodge_node",
			"id": nid,
			"node_id": nid,
			"branch": String(ddef.get("branch", "")),
			"tier": int(ddef.get("tier", 1)),
			"name": String(ddef.get("name", nid)),
			"subtitle": "%s · Lv.%d" % [bname, int(ddef.get("tier", 1))],
			"desc": String(ddef.get("desc", "")),
		})
	var seen_items: Dictionary = {}
	for iid: String in acquired_items:
		if seen_items.has(iid):
			continue
		seen_items[iid] = true
		if MemeDefs.is_meme_id(iid):
			var mdef: Dictionary = MemeDefs.get_def(iid)
			if not mdef.is_empty():
				cards.append(MemeDefs.build_choice_option(mdef))
		else:
			var idef: Dictionary = ItemDefs.get_def(iid)
			if not idef.is_empty():
				var iopt: Dictionary = idef.duplicate(true)
				iopt["choice_type"] = "item"
				var cnt: int = item_count(iid)
				if cnt > 1:
					iopt["subtitle"] = "道具 ×%d" % cnt
				cards.append(iopt)
	for gid: String in acquired_sage_gifts:
		var gname: String = TextbookDefs.get_gift_name(gid)
		cards.append({
			"choice_type": "sage_gift",
			"id": gid,
			"name": gname,
			"subtitle": "智者的馈赠",
			"desc": gname,
		})
	for aid: int in range(ArcanaDefs.ARCANA_COUNT):
		var pts: int = get_arcana_points(aid)
		if pts <= 0:
			continue
		var a_def: Dictionary = ArcanaDefs.get_arcana_def(aid)
		var st: Dictionary = arcana_stacks.get(aid, {}) as Dictionary
		cards.append({
			"choice_type": "tarot",
			"id": "tarot_%d" % aid,
			"arcana_id": aid,
			"name": "%s · %s" % [a_def["name"], ArcanaDefs.TIER_ROMAN[get_arcana_tier(aid)] + "阶"],
			"subtitle": "塔罗 · %d 点" % pts,
			"desc": ArcanaDefs.get_describe_text(aid, pts),
			"rarity_color": ArcanaDefs.get_rarity_def(int(st.get("max_rarity", 0)))["color"],
		})
	return cards