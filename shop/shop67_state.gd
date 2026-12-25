class_name Shop67State
extends RefCounted

# 67 商店单局状态与交易核心逻辑（挂在 BuildState.shop67 下，每局清零）：
# - 全场售价 ¥67（货架新卡、货架旧卡、抽卡均走 RunState.spend_cash）
# - 通缉每升 2 级补一次货：2 张新卡 + 最多 2 张有效旧卡，总共最多买 2 件
# - 新卡从 BuildState._generate_choice_options(false) 取，遵守全部构筑条件，不出招式
# - 旧卡（皱卡）从 BuildState.trash_cards 取，过滤已失效卡；买下效果正常但血量上限 -3（最低 60）
# - 抽卡"老板看你老实"：垃圾桶 >= 3 张旧卡且还有购买次数时可用，35% 触发耄耋抓老板改给新卡包（无代价）
#   耄耋处于叛变 Boss 状态或已被打败离场时不触发抓老板

const ENTER_LINES: Array[String] = [
	"MJ！来啦？全场 67。",
	"67！吃了不烧心！",
]
const BUY_LINE: String = "识货！"
const NO_CASH_LINE: String = "67 都没有？"
const SOLD_OUT_LINE: String = "没货了，明天……不，下一级再来。"
const MAODIE_SCRATCH_LINE: String = "别挠别挠！给你新的！"

var stock_new: Array[Dictionary] = []
var stock_used: Array[Dictionary] = []
var purchases_left: int = 0
var last_restock_level: int = 1
var restock_count: int = 0
var forced_maodie_roll: float = -1.0 # 供单测与 autoplay 精确控制是否触发耄耋抓老板（<0 表示正常随机）


func reset_for_run(build: BuildState) -> void:
	stock_new.clear()
	stock_used.clear()
	purchases_left = Tuning.SHOP_MAX_PURCHASES_PER_RESTOCK
	last_restock_level = 1
	restock_count = 0
	forced_maodie_roll = -1.0
	if build != null:
		_populate_shelf(build)


func on_wanted_level_up(build: BuildState, new_level: int) -> bool:
	var step: int = maxi(1, Tuning.SHOP_RESTOCK_WANTED_STEP)
	if new_level < last_restock_level + step:
		return false
	restock(build, new_level)
	return true


func restock(build: BuildState, current_level: int) -> void:
	last_restock_level = maxi(1, current_level)
	restock_count += 1
	purchases_left = Tuning.SHOP_MAX_PURCHASES_PER_RESTOCK
	_populate_shelf(build)


func _populate_shelf(build: BuildState) -> void:
	stock_new.clear()
	stock_used.clear()
	if build == null:
		return

	var new_opts: Array[Dictionary] = generate_new_cards(build, Tuning.SHOP_NEW_CARD_COUNT)
	for opt: Dictionary in new_opts:
		stock_new.append({
			"opt": opt,
			"sold": false,
			"is_used": false,
		})

	var valid_trash: Array[Dictionary] = get_valid_trash_cards(build)
	valid_trash.shuffle()
	var used_cap: int = mini(Tuning.SHOP_USED_CARD_MAX_COUNT, valid_trash.size())
	var seen_keys: Dictionary = {}
	for entry: Dictionary in valid_trash:
		if stock_used.size() >= used_cap:
			break
		var key: String = _card_identity_key(entry)
		if seen_keys.has(key):
			continue
		seen_keys[key] = true
		var used_opt: Dictionary = _normalize_used_option(build, entry)
		stock_used.append({
			"opt": used_opt,
			"sold": false,
			"is_used": true,
		})


func refresh_shelf_validity(build: BuildState) -> void:
	if build == null:
		return
	for i: int in range(stock_used.size() - 1, -1, -1):
		var item: Dictionary = stock_used[i]
		if bool(item.get("sold", false)):
			continue
		var opt: Dictionary = item.get("opt", {}) as Dictionary
		if not is_card_still_valid(build, opt):
			stock_used.remove_at(i)
		else:
			item["opt"] = _normalize_used_option(build, opt)
			stock_used[i] = item
	for i: int in range(stock_new.size() - 1, -1, -1):
		var item_n: Dictionary = stock_new[i]
		if bool(item_n.get("sold", false)):
			continue
		var opt_n: Dictionary = item_n.get("opt", {}) as Dictionary
		if not is_card_still_valid(build, opt_n):
			stock_new.remove_at(i)
		else:
			item_n["opt"] = _normalize_option_display(build, opt_n, false)
			stock_new[i] = item_n


func generate_new_cards(build: BuildState, count: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if build == null or count <= 0:
		return result
	var seen: Dictionary = {}
	var guard: int = 0
	while result.size() < count and guard < 18:
		guard += 1
		var batch: Array[Dictionary] = build._generate_choice_options(false)
		if batch.is_empty():
			break
		for raw_opt: Dictionary in batch:
			if result.size() >= count:
				break
			var ctype: String = String(raw_opt.get("choice_type", "item"))
			if ctype == "skill":
				continue
			if not is_card_still_valid(build, raw_opt):
				continue
			var key: String = _card_identity_key(raw_opt)
			if seen.has(key):
				continue
			seen[key] = true
			var clean: Dictionary = raw_opt.duplicate(true)
			clean["crumpled"] = false
			clean["is_used"] = false
			result.append(clean)
	return result


static func _card_identity_key(opt: Dictionary) -> String:
	var ctype: String = String(opt.get("choice_type", "item"))
	if ctype == "weapon_upgrade" and not String(opt.get("weapon_mod", "")).is_empty():
		return "weapon_upgrade:%s:%s" % [String(opt.get("weapon_id", "")), String(opt["weapon_mod"])]
	if ctype == "new_weapon" or ctype == "weapon_upgrade" or ctype == "evolution":
		return "%s:%s" % [ctype, String(opt.get("weapon_id", opt.get("id", "")))]
	if ctype == "skill":
		return "skill:%s" % String(opt.get("skill_id", opt.get("id", "")))
	if ctype == "dodge_node":
		return "dodge:%s" % String(opt.get("node_id", opt.get("id", "")))
	return "%s:%s" % [ctype, String(opt.get("id", ""))]


static func is_card_still_valid(build: BuildState, opt: Dictionary) -> bool:
	if build == null or opt.is_empty():
		return false
	var ctype: String = String(opt.get("choice_type", "item"))
	var iid: String = String(opt.get("id", ""))
	match ctype:
		"new_weapon":
			var wid: String = String(opt.get("weapon_id", ""))
			return not wid.is_empty() and build.can_take_weapon(wid)
		"weapon_upgrade":
			var wid: String = String(opt.get("weapon_id", ""))
			if wid.is_empty() or not build.has_weapon(wid):
				return false
			var entry: Dictionary = build.get_weapon_entry(wid)
			if entry.is_empty() or bool(entry.get("evolved", false)):
				return false
			var cur: int = int(entry.get("level", Tuning.WEAPON_MAX_LEVEL))
			if cur >= Tuning.WEAPON_MAX_LEVEL:
				return false
			# 岔路牌只在正好轮到那一级时有效，选过的路不能靠二手牌反悔
			var fork: Array = WeaponModDefs.get_fork(wid, cur + 1)
			var mod: String = String(opt.get("weapon_mod", ""))
			return mod.is_empty() if fork.is_empty() else fork.has(mod)
		"skill_up":
			var usid: String = String(opt.get("skill_id", ""))
			return build.has_skill(usid) and build.get_skill_level(usid) + 1 == int(opt.get("level", 0))
		"evolution":
			var wid: String = String(opt.get("weapon_id", ""))
			return not wid.is_empty() and build.get_evolvable_weapons().has(wid)
		"dodge_node":
			var nid: String = String(opt.get("node_id", iid))
			return not nid.is_empty() and not build.has_dodge_node(nid) and DodgeTreeDefs.are_prereqs_met(nid, build._dodge_node_set)
		"meme":
			return not iid.is_empty() and not build.has_item(iid)
		"sage_gift":
			return not iid.is_empty() and not build.has_sage_gift(iid)
		"skill":
			var sid: String = String(opt.get("skill_id", ""))
			return not sid.is_empty() and SkillDefs.is_valid_skill(sid) and not build.has_skill(sid)
		_:
			return not iid.is_empty() and build.can_offer_item(iid)


static func _normalize_used_option(build: BuildState, raw_opt: Dictionary) -> Dictionary:
	return _normalize_option_display(build, raw_opt, true)


static func _normalize_option_display(build: BuildState, raw_opt: Dictionary, is_used: bool) -> Dictionary:
	var opt: Dictionary = raw_opt.duplicate(true)
	opt["crumpled"] = is_used
	opt["is_used"] = is_used
	var ctype: String = String(opt.get("choice_type", "item"))
	if ctype == "weapon_upgrade" and build != null and String(opt.get("weapon_mod", "")).is_empty():
		var wid: String = String(opt.get("weapon_id", ""))
		var entry: Dictionary = build.get_weapon_entry(wid)
		if not entry.is_empty():
			var cur_lv: int = int(entry.get("level", 1))
			var next_lv: int = maxi(cur_lv, mini(StageRun.weapon_cap(), cur_lv + 1))
			var base_name: String = WeaponDefs.get_weapon_name(wid)
			opt["id"] = "upg_%s_%d" % [wid, next_lv]
			opt["next_level"] = next_lv
			opt["name"] = "%s Lv.%d → Lv.%d" % [base_name, cur_lv, next_lv]
			opt["desc"] = WeaponDefs.get_upgrade_desc(wid, next_lv)
	return opt


func get_valid_trash_cards(build: BuildState) -> Array[Dictionary]:
	var valid: Array[Dictionary] = []
	if build == null:
		return valid
	for raw: Dictionary in build.trash_cards:
		if is_card_still_valid(build, raw):
			valid.append(raw)
	return valid


func can_gacha(build: BuildState) -> bool:
	if build == null or purchases_left <= 0:
		return false
	return get_valid_trash_cards(build).size() >= Tuning.SHOP_GACHA_MIN_TRASH


func is_sold_out() -> bool:
	return purchases_left <= 0


func pick_enter_line() -> String:
	return ENTER_LINES[randi() % ENTER_LINES.size()]


func buy_shelf_item(build: BuildState, is_used: bool, slot_idx: int, player: Node = null) -> Dictionary:
	if build == null:
		return {"ok": false, "reason": "invalid", "line": SOLD_OUT_LINE}
	if purchases_left <= 0:
		return {"ok": false, "reason": "sold_out", "line": SOLD_OUT_LINE}
	var arr: Array[Dictionary] = stock_used if is_used else stock_new
	if slot_idx < 0 or slot_idx >= arr.size():
		return {"ok": false, "reason": "invalid_slot", "line": SOLD_OUT_LINE}
	var slot: Dictionary = arr[slot_idx]
	if bool(slot.get("sold", false)):
		return {"ok": false, "reason": "already_sold", "line": SOLD_OUT_LINE}
	var opt: Dictionary = slot.get("opt", {}) as Dictionary
	if not is_card_still_valid(build, opt):
		arr.remove_at(slot_idx)
		return {"ok": false, "reason": "expired", "line": SOLD_OUT_LINE}
	if RunState.cash_on_hand < Tuning.SHOP_PRICE:
		return {"ok": false, "reason": "no_cash", "line": NO_CASH_LINE}

	RunState.spend_cash(Tuning.SHOP_PRICE)
	purchases_left = maxi(0, purchases_left - 1)
	slot["sold"] = true
	arr[slot_idx] = slot

	if is_used:
		_remove_matching_trash_card(build, opt)

	var apply_res: Dictionary = build.apply_shop_card_option(opt, is_used, player)
	refresh_shelf_validity(build)
	return {
		"ok": true,
		"is_used": is_used,
		"opt": opt,
		"hp_penalty_applied": int(apply_res.get("hp_penalty", 0)),
		"purchases_left": purchases_left,
		"line": BUY_LINE if purchases_left > 0 else SOLD_OUT_LINE,
	}


func start_gacha(build: BuildState, world: Node = null) -> Dictionary:
	if build == null:
		return {"ok": false, "reason": "invalid", "line": SOLD_OUT_LINE}
	if purchases_left <= 0:
		return {"ok": false, "reason": "sold_out", "line": SOLD_OUT_LINE}
	var valid_trash: Array[Dictionary] = get_valid_trash_cards(build)
	if valid_trash.size() < Tuning.SHOP_GACHA_MIN_TRASH:
		return {"ok": false, "reason": "not_enough_trash", "line": SOLD_OUT_LINE}
	if RunState.cash_on_hand < Tuning.SHOP_PRICE:
		return {"ok": false, "reason": "no_cash", "line": NO_CASH_LINE}

	RunState.spend_cash(Tuning.SHOP_PRICE)
	purchases_left = maxi(0, purchases_left - 1)

	valid_trash.shuffle()
	var rolled_trash: Array[Dictionary] = []
	var seen_keys: Dictionary = {}
	for t_opt: Dictionary in valid_trash:
		if rolled_trash.size() >= Tuning.SHOP_GACHA_CARD_COUNT:
			break
		var k: String = _card_identity_key(t_opt)
		if seen_keys.has(k):
			continue
		seen_keys[k] = true
		rolled_trash.append(_normalize_used_option(build, t_opt))
	# 若去重后不足 3 张但垃圾桶里确实 >=3 张（同类型多张），补齐到 3 张
	for t_opt: Dictionary in valid_trash:
		if rolled_trash.size() >= Tuning.SHOP_GACHA_CARD_COUNT:
			break
		var norm_opt: Dictionary = _normalize_used_option(build, t_opt)
		if not rolled_trash.has(norm_opt):
			rolled_trash.append(norm_opt)

	var maodie_ok: bool = is_maodie_available(world)
	var roll: float = forced_maodie_roll if forced_maodie_roll >= 0.0 else randf()
	forced_maodie_roll = -1.0
	var maodie_triggered: bool = maodie_ok and (roll < Tuning.SHOP_GACHA_MAODIE_CHANCE)

	var pack_cards: Array[Dictionary] = []
	if maodie_triggered:
		pack_cards = generate_new_cards(build, Tuning.SHOP_GACHA_CARD_COUNT)
		if pack_cards.is_empty():
			maodie_triggered = false

	return {
		"ok": true,
		"maodie_triggered": maodie_triggered,
		"trash_cards": rolled_trash,
		"pack_cards": pack_cards,
		"cards_to_pick": pack_cards if maodie_triggered else rolled_trash,
		"is_used_result": not maodie_triggered,
		"purchases_left": purchases_left,
		"line": MAODIE_SCRATCH_LINE if maodie_triggered else BUY_LINE,
	}


func pick_gacha_card(build: BuildState, opt: Dictionary, is_used: bool, player: Node = null) -> Dictionary:
	if build == null or opt.is_empty():
		return {"ok": false}
	if is_used:
		_remove_matching_trash_card(build, opt)
	var apply_res: Dictionary = build.apply_shop_card_option(opt, is_used, player)
	refresh_shelf_validity(build)
	return {
		"ok": true,
		"opt": opt,
		"is_used": is_used,
		"hp_penalty_applied": int(apply_res.get("hp_penalty", 0)),
		"line": BUY_LINE if purchases_left > 0 else SOLD_OUT_LINE,
	}


static func _remove_matching_trash_card(build: BuildState, opt: Dictionary) -> void:
	if build == null:
		return
	var target_key: String = _card_identity_key(opt)
	for i: int in range(build.trash_cards.size()):
		if _card_identity_key(build.trash_cards[i]) == target_key:
			build.trash_cards.remove_at(i)
			build.trash_cards_changed.emit()
			return


static func is_maodie_available(world: Node) -> bool:
	if RunState.maodie_defeated:
		return false
	if is_instance_valid(world):
		if world.has_method("get_active_maodie_boss") and world.call("get_active_maodie_boss") != null:
			return false
		if world.has_method("get_hud"):
			var h: Node = world.call("get_hud") as Node
			if is_instance_valid(h) and h.has_method("get_mascot_announcer"):
				var mascot: Node = h.call("get_mascot_announcer") as Node
				if is_instance_valid(mascot):
					if mascot.has_method("is_boss_absent") and bool(mascot.call("is_boss_absent")):
						return false
					if mascot.has_method("is_betrayal_in_progress") and bool(mascot.call("is_betrayal_in_progress")):
						return false
	return true


func capture_snapshot() -> Dictionary:
	return {
		"stock_new": stock_new.duplicate(true),
		"stock_used": stock_used.duplicate(true),
		"purchases_left": purchases_left,
		"last_restock_level": last_restock_level,
		"restock_count": restock_count,
	}


func restore_snapshot(snap: Dictionary) -> void:
	stock_new.clear()
	for v: Variant in (snap.get("stock_new", []) as Array):
		if v is Dictionary:
			stock_new.append((v as Dictionary).duplicate(true))
	stock_used.clear()
	for v: Variant in (snap.get("stock_used", []) as Array):
		if v is Dictionary:
			stock_used.append((v as Dictionary).duplicate(true))
	purchases_left = int(snap.get("purchases_left", 0))
	last_restock_level = int(snap.get("last_restock_level", 1))
	restock_count = int(snap.get("restock_count", 0))
