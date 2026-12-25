class_name HeroStats
extends RefCounted

# 单局基础属性：花钱练（挂在 BuildState.hero_stats 下，每局清零）
# 总原则：属性靠花钱，塔罗给特效，三选一给玩法。
# 六项属性，每项 10 级，价格公式：第 n 级 = 67 × 系数 × n²

const STAT_STRENGTH: String = "strength"
const STAT_HASTE: String = "haste"
const STAT_VITALITY: String = "vitality"
const STAT_AGILITY: String = "agility"
const STAT_KEEN: String = "keen"
const STAT_ARMOR_PIERCE: String = "armor_pierce"

const ORDER: Array[String] = [
	STAT_STRENGTH,
	STAT_HASTE,
	STAT_VITALITY,
	STAT_AGILITY,
	STAT_KEEN,
	STAT_ARMOR_PIERCE,
]

const DEFS: Dictionary = {
	STAT_STRENGTH: {
		"id": STAT_STRENGTH,
		"name": "力量",
		"per_lv": "伤害 +6%",
		"lv5": "Lv.5 击退 +25%",
		"lv10": "Lv.10 普攻打墙 +1",
	},
	STAT_HASTE: {
		"id": STAT_HASTE,
		"name": "手速",
		"per_lv": "攻击冷却 -4%",
		"lv5": "Lv.5 招式冷却 -10%",
		"lv10": "Lv.10 招式冷却再 -10%",
	},
	STAT_VITALITY: {
		"id": STAT_VITALITY,
		"name": "体格",
		"per_lv": "血量上限 +8 并回 8",
		"lv5": "Lv.5 立即回满血",
		"lv10": "Lv.10 致命留 1 血无敌 1.5s",
	},
	STAT_AGILITY: {
		"id": STAT_AGILITY,
		"name": "腿脚",
		"per_lv": "移速 +2.5%",
		"lv5": "Lv.5 冲撞冷却 -15%",
		"lv10": "Lv.10 冲撞距离 +25%",
	},
	STAT_KEEN: {
		"id": STAT_KEEN,
		"name": "眼力",
		"per_lv": "暴击率 +2%",
		"lv5": "Lv.5 暴击倍率 +0.25",
		"lv10": "Lv.10 暴击倍率再 +0.25",
	},
	STAT_ARMOR_PIERCE: {
		"id": STAT_ARMOR_PIERCE,
		"name": "破甲",
		"per_lv": "对破甲伤害 +8%",
		"lv5": "Lv.5 近战每击 +1 裂痕",
		"lv10": "Lv.10 近战每击再 +1 裂痕",
	},
}

var levels: Dictionary = {}
var auto_train_stat: String = ""
var vitality_lethal_used: bool = false


func _init() -> void:
	reset_for_run()


func reset_for_run() -> void:
	levels.clear()
	for sid: String in ORDER:
		levels[sid] = 0
	auto_train_stat = ""
	vitality_lethal_used = false


static func is_valid_stat(stat_id: String) -> bool:
	return DEFS.has(stat_id)


static func get_def(stat_id: String) -> Dictionary:
	return DEFS.get(stat_id, {}) as Dictionary


static func get_stat_name(stat_id: String) -> String:
	var d: Dictionary = get_def(stat_id)
	return String(d.get("name", stat_id))


static func calc_level_cost(next_level: int) -> int:
	if next_level < 1 or next_level > Tuning.STAT_MAX_LEVEL:
		return -1
	var raw: float = float(Tuning.STAT_PRICE_BASE) * Tuning.STAT_PRICE_COEFF * float(next_level * next_level)
	return maxi(1, int(roundf(raw)))


func get_level(stat_id: String) -> int:
	return int(levels.get(stat_id, 0))


func get_total_levels() -> int:
	var total: int = 0
	for sid: String in ORDER:
		total += get_level(sid)
	return total


func is_maxed(stat_id: String) -> bool:
	return get_level(stat_id) >= Tuning.STAT_MAX_LEVEL


func get_next_cost(stat_id: String) -> int:
	if not is_valid_stat(stat_id) or is_maxed(stat_id):
		return -1
	return calc_level_cost(get_level(stat_id) + 1)


func can_afford(stat_id: String, cash_override: int = -1) -> bool:
	var cost: int = get_next_cost(stat_id)
	if cost < 0:
		return false
	var cash: int = RunState.cash_on_hand if cash_override < 0 else cash_override
	return cash >= cost


func can_afford_any(cash_override: int = -1) -> bool:
	var cash: int = RunState.cash_on_hand if cash_override < 0 else cash_override
	for sid: String in ORDER:
		var cost: int = get_next_cost(sid)
		if cost >= 0 and cash >= cost:
			return true
	return false


func buy_level(stat_id: String) -> Dictionary:
	if not is_valid_stat(stat_id):
		return {"ok": false, "reason": "invalid"}
	var cur_lv: int = get_level(stat_id)
	if cur_lv >= Tuning.STAT_MAX_LEVEL:
		return {"ok": false, "reason": "maxed", "level": cur_lv}
	var next_lv: int = cur_lv + 1
	var cost: int = calc_level_cost(next_lv)
	if RunState.cash_on_hand < cost:
		return {"ok": false, "reason": "no_cash", "cost": cost, "level": cur_lv}
	RunState.spend_cash(cost)
	levels[stat_id] = next_lv
	if auto_train_stat == stat_id and next_lv >= Tuning.STAT_MAX_LEVEL:
		auto_train_stat = ""
	return {
		"ok": true,
		"stat_id": stat_id,
		"name": get_stat_name(stat_id),
		"new_level": next_lv,
		"cost": cost,
	}


func set_level_directly(stat_id: String, lv: int) -> void:
	if not is_valid_stat(stat_id):
		return
	levels[stat_id] = clampi(lv, 0, Tuning.STAT_MAX_LEVEL)


func set_auto_train(stat_id: String) -> String:
	if stat_id.is_empty() or not is_valid_stat(stat_id):
		auto_train_stat = ""
		return auto_train_stat
	if auto_train_stat == stat_id:
		auto_train_stat = ""
		return auto_train_stat
	if is_maxed(stat_id):
		auto_train_stat = ""
		return auto_train_stat
	auto_train_stat = stat_id
	return auto_train_stat


func try_auto_train() -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	if auto_train_stat.is_empty():
		return results
	var target: String = auto_train_stat
	var guard: int = 0
	while not target.is_empty() and not is_maxed(target) and can_afford(target) and guard < Tuning.STAT_MAX_LEVEL:
		guard += 1
		var res: Dictionary = buy_level(target)
		if not bool(res.get("ok", false)):
			break
		results.append(res)
	return results


# === 六项属性效果汇总 ===

func get_damage_bonus() -> float:
	return float(get_level(STAT_STRENGTH)) * Tuning.STAT_STRENGTH_DMG_PER_LV


func get_knockback_bonus() -> float:
	return Tuning.STAT_STRENGTH_LV5_KB_BONUS if get_level(STAT_STRENGTH) >= 5 else 0.0


func get_wall_damage_bonus() -> int:
	return Tuning.STAT_STRENGTH_LV10_WALL_BONUS if get_level(STAT_STRENGTH) >= 10 else 0


func get_attack_cooldown_reduce() -> float:
	return float(get_level(STAT_HASTE)) * Tuning.STAT_HASTE_ATK_CD_PER_LV


func get_skill_cooldown_mult() -> float:
	var lv: int = get_level(STAT_HASTE)
	var red: float = 0.0
	if lv >= 5:
		red += Tuning.STAT_HASTE_LV5_SKILL_CD_REDUCE
	if lv >= 10:
		red += Tuning.STAT_HASTE_LV10_SKILL_CD_REDUCE
	return clampf(1.0 - red, 0.2, 1.0)


func get_vitality_hp_bonus() -> int:
	return get_level(STAT_VITALITY) * Tuning.STAT_VITALITY_HP_PER_LV


func can_vitality_lethal_save() -> bool:
	return get_level(STAT_VITALITY) >= 10 and not vitality_lethal_used


func consume_vitality_lethal_save() -> bool:
	if not can_vitality_lethal_save():
		return false
	vitality_lethal_used = true
	return true


func get_move_speed_bonus() -> float:
	return float(get_level(STAT_AGILITY)) * Tuning.STAT_AGILITY_SPEED_PER_LV


func get_dash_cooldown_mult() -> float:
	return (1.0 - Tuning.STAT_AGILITY_LV5_DASH_CD_REDUCE) if get_level(STAT_AGILITY) >= 5 else 1.0


func get_dash_distance_mult() -> float:
	return (1.0 + Tuning.STAT_AGILITY_LV10_DASH_DIST_BONUS) if get_level(STAT_AGILITY) >= 10 else 1.0


func get_crit_chance_bonus() -> float:
	return float(get_level(STAT_KEEN)) * Tuning.STAT_KEEN_CRIT_CHANCE_PER_LV


func get_crit_damage_mult_add() -> float:
	var lv: int = get_level(STAT_KEEN)
	var add: float = 0.0
	if lv >= 5:
		add += Tuning.STAT_KEEN_LV5_CRIT_MULT_ADD
	if lv >= 10:
		add += Tuning.STAT_KEEN_LV10_CRIT_MULT_ADD
	return add


func get_armor_break_damage_mult() -> float:
	return 1.0 + float(get_level(STAT_ARMOR_PIERCE)) * Tuning.STAT_PIERCE_BROKEN_DMG_PER_LV


func get_armor_crack_bonus() -> int:
	var lv: int = get_level(STAT_ARMOR_PIERCE)
	var add: int = 0
	if lv >= 5:
		add += Tuning.STAT_PIERCE_LV5_EXTRA_CRACKS
	if lv >= 10:
		add += Tuning.STAT_PIERCE_LV10_EXTRA_CRACKS
	return add


func get_stat_effect_text(stat_id: String) -> String:
	var lv: int = get_level(stat_id)
	match stat_id:
		STAT_STRENGTH:
			var s: String = "伤害 +%d%%" % int(roundf(get_damage_bonus() * 100.0))
			if lv >= 5:
				s += " · 击退+25%"
			if lv >= 10:
				s += " · 普攻打墙+1"
			return s
		STAT_HASTE:
			var s: String = "攻速冷却 -%d%%" % int(roundf(get_attack_cooldown_reduce() * 100.0))
			var sk_red: int = int(roundf((1.0 - get_skill_cooldown_mult()) * 100.0))
			if sk_red > 0:
				s += " · 招式冷却-%d%%" % sk_red
			return s
		STAT_VITALITY:
			var s: String = "血量上限 +%d" % get_vitality_hp_bonus()
			if lv >= 5:
				s += " · Lv.5回满"
			if lv >= 10:
				s += " · 致命留1血(%s)" % ("已用" if vitality_lethal_used else "可用")
			return s
		STAT_AGILITY:
			var s: String = "移速 +%.1f%%" % (get_move_speed_bonus() * 100.0)
			if lv >= 5:
				s += " · 冲撞冷却-15%"
			if lv >= 10:
				s += " · 冲撞距离+25%"
			return s
		STAT_KEEN:
			var s: String = "暴击率 +%d%%" % int(roundf(get_crit_chance_bonus() * 100.0))
			var cm: float = get_crit_damage_mult_add()
			if cm > 0.001:
				s += " · 暴伤+%.2f" % cm
			return s
		STAT_ARMOR_PIERCE:
			var s: String = "破甲增伤 +%d%%" % int(roundf((get_armor_break_damage_mult() - 1.0) * 100.0))
			var cr: int = get_armor_crack_bonus()
			if cr > 0:
				s += " · 近战裂痕+%d" % cr
			return s
	return ""


func capture_snapshot() -> Dictionary:
	return {
		"levels": levels.duplicate(true),
		"auto_train_stat": auto_train_stat,
		"vitality_lethal_used": vitality_lethal_used,
	}


func restore_snapshot(snap: Dictionary) -> void:
	reset_for_run()
	var saved_lv: Dictionary = snap.get("levels", {}) as Dictionary
	for sid: String in ORDER:
		levels[sid] = clampi(int(saved_lv.get(sid, 0)), 0, Tuning.STAT_MAX_LEVEL)
	auto_train_stat = String(snap.get("auto_train_stat", ""))
	vitality_lethal_used = bool(snap.get("vitality_lethal_used", false))
