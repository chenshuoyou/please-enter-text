extends Node

# 全局单局与持久化状态中枢（Autoload: RunState）
# 负责身上现金、累计存款（user://save.json）、单局统计、撤离/被抓结算，以及预留给 M2-2 的动静/摄像头信号

signal cash_changed(cash_on_hand: int, banked_total: int)
signal kills_changed(total_kills: int, kills_by_type: Dictionary)
signal run_finished(summary: Dictionary)
signal noise_made(amount: float, world_pos: Vector3)
signal camera_destroyed(pos: Vector3)
signal safe_cracked_event(pos: Vector3)
signal car_destroyed_event(total_cars: int, is_police: bool)

## 存档要记的单局数字
const RUN_FIELDS: Array[String] = ["cash_on_hand", "run_cash_earned", "run_elapsed", "items_broken", "max_combo", "safe_cracked", "total_kills", "kills_by_type", "buildings_collapsed", "collapse_count_by_building",
	"cars_destroyed", "news_screens_broken", "perfect_dodges", "last_weapon_name", "maodie_defeated", "credits_earned", "math_book_defeated", "physics_book_defeated", "graduated", "makeup_revives_left", "zero_awakening_timer", "poincare_rewind_used_this_run"]
const SAVE_PATH: String = "user://save.json"
const _BUILD_STATE_PATH: String = "res://game/build_state.gd"

var build: BuildState = null

var cash_on_hand: int = 0
var run_cash_earned: int = 0
var banked_total: int = 0

var run_elapsed: float = 0.0
var items_broken: int = 0
var max_combo: int = 0
var safe_cracked: bool = false
var total_kills: int = 0
var kills_by_type: Dictionary = {}
var buildings_collapsed: int = 0
var collapse_count_by_building: Dictionary = {}
var cars_destroyed: int = 0
var news_screens_broken: int = 0
var perfect_dodges: int = 0
var last_weapon_name: String = "球棒"
var killed_by_maodie: bool = false
var maodie_defeated: bool = false

# 课本 Boss 奖励与状态（学分、毕业证书、挂科补考通知、零的觉醒）
var credits_earned: int = 0
var math_book_defeated: bool = false
var physics_book_defeated: bool = false
var graduated: bool = false
var killed_by_textbook: bool = false
var failed_exam_book: String = ""
var makeup_exam_notice_owned: bool = false # 持久化到 save.json：下局多 1 次复活
var makeup_revives_left: int = 0
var zero_awakening_timer: float = 0.0
var poincare_rewind_used_this_run: bool = false

var run_active: bool = false
var run_ended: bool = false
var last_summary: Dictionary = {}

var _last_tick_usec: int = 0


func _ready() -> void:
	_last_tick_usec = Time.get_ticks_usec()
	var build_script: GDScript = load(_BUILD_STATE_PATH) as GDScript
	if build_script != null:
		build = build_script.new() as BuildState
		build.name = "BuildState"
		add_child(build)
	load_data()


func _process(_delta: float) -> void:
	var now_usec: int = Time.get_ticks_usec()
	var real_dt: float = clampf(float(now_usec - _last_tick_usec) / 1_000_000.0, 0.0, 0.1)
	_last_tick_usec = now_usec
	if run_active and not run_ended:
		run_elapsed += real_dt
		if zero_awakening_timer > 0.0:
			zero_awakening_timer = maxf(0.0, zero_awakening_timer - real_dt)


func start_new_run() -> void:
	cash_on_hand = 0
	run_cash_earned = 0
	run_elapsed = 0.0
	items_broken = 0
	max_combo = 0
	safe_cracked = false
	total_kills = 0
	buildings_collapsed = 0
	collapse_count_by_building = {}
	cars_destroyed = 0
	news_screens_broken = 0
	perfect_dodges = 0
	last_weapon_name = "球棒"
	killed_by_maodie = false
	maodie_defeated = false
	credits_earned = 0
	math_book_defeated = false
	physics_book_defeated = false
	graduated = false
	killed_by_textbook = false
	failed_exam_book = ""
	zero_awakening_timer = 0.0
	poincare_rewind_used_this_run = false
	# 若上局挂科获得了补考通知，本局开局自动多 1 次复活机会并消费通知
	if makeup_exam_notice_owned:
		makeup_revives_left = 1
		makeup_exam_notice_owned = false
		save_data()
	else:
		makeup_revives_left = 0
	kills_by_type = {
		"guard": 0,
		"patrol": 0,
		"dog": 0,
		"swat": 0,
		"riot": 0,
		"tank": 0,
		"heli": 0,
		"mech": 0,
	}
	run_active = true
	run_ended = false
	last_summary = {}
	_last_tick_usec = Time.get_ticks_usec()
	if build != null:
		build.reset_for_run()
		build.grant_starter_skill()
	cash_changed.emit(cash_on_hand, banked_total)
	kills_changed.emit(total_kills, kills_by_type.duplicate())


## 走进下一幅画：身上的东西全留着，只把「进行中」重新打开
func resume_stage() -> void:
	run_active = true
	run_ended = false
	_last_tick_usec = Time.get_ticks_usec()
	cash_changed.emit(cash_on_hand, banked_total)
	kills_changed.emit(total_kills, kills_by_type.duplicate())


func capture_run() -> Dictionary:
	var d: Dictionary = {}
	for k: String in RUN_FIELDS:
		var v: Variant = get(k)
		d[k] = (v as Dictionary).duplicate(true) if v is Dictionary else v
	return d


func restore_run(d: Dictionary) -> void:
	killed_by_maodie = false
	killed_by_textbook = false
	failed_exam_book = ""
	last_summary = {}
	for k: String in RUN_FIELDS:
		if d.has(k) and typeof(d[k]) == typeof(get(k)):
			set(k, d[k])


func add_cash(amount: int) -> void:
	if amount <= 0:
		return
	cash_on_hand += amount
	run_cash_earned += amount
	cash_changed.emit(cash_on_hand, banked_total)


func reset_for_zeroing() -> void:
	# 高等数学终末技“归零”B 方案：本局损失金额与构筑全部回到开局初始状态
	cash_on_hand = 0
	if build != null:
		build.reset_for_run()
		build.grant_starter_skill()
	cash_changed.emit(cash_on_hand, banked_total)


func capture_zeroing_snapshot() -> Dictionary:
	return {
		"cash_on_hand": cash_on_hand,
		"build": build.capture_snapshot() if build != null else {},
	}


func restore_zeroing_snapshot(snap: Dictionary) -> void:
	cash_on_hand = int(snap.get("cash_on_hand", cash_on_hand))
	if build != null and snap.has("build") and snap["build"] is Dictionary:
		build.restore_snapshot(snap["build"] as Dictionary)
	cash_changed.emit(cash_on_hand, banked_total)


func grant_zero_awakening() -> void:
	zero_awakening_timer = Tuning.TEXTBOOK_ZERO_AWAKENING_SEC


func record_textbook_defeated(book_type: String) -> bool:
	credits_earned += Tuning.TEXTBOOK_CREDITS_PER_BOOK
	if book_type == TextbookDefs.BOOK_MATH:
		math_book_defeated = true
	elif book_type == TextbookDefs.BOOK_PHYSICS:
		physics_book_defeated = true
	if math_book_defeated and physics_book_defeated and not graduated:
		graduated = true
		return true
	return false


func record_failed_exam(book_name: String = "课本 Boss") -> void:
	killed_by_textbook = true
	failed_exam_book = book_name
	makeup_exam_notice_owned = true
	save_data()


func get_total_loss() -> int:
	return cash_on_hand


func set_last_weapon_name(w_name: String) -> void:
	if not w_name.is_empty():
		last_weapon_name = w_name


func record_car_destroyed(is_police: bool = false) -> int:
	if run_ended:
		return cars_destroyed
	cars_destroyed += 1
	car_destroyed_event.emit(cars_destroyed, is_police)
	return cars_destroyed


func record_building_collapsed(building_id: String, _building_name: String = "") -> int:
	if run_ended:
		return int(collapse_count_by_building.get(building_id, 0))
	buildings_collapsed += 1
	var next_n: int = int(collapse_count_by_building.get(building_id, 0)) + 1
	collapse_count_by_building[building_id] = next_n
	return next_n


func record_news_screen_broken() -> int:
	if run_ended:
		return news_screens_broken
	news_screens_broken += 1
	return news_screens_broken


func record_perfect_dodge() -> int:
	if run_ended:
		return perfect_dodges
	perfect_dodges += 1
	return perfect_dodges


func spend_cash(amount: int) -> int:
	if amount <= 0 or cash_on_hand <= 0:
		return 0
	var actual: int = mini(cash_on_hand, amount)
	cash_on_hand -= actual
	cash_changed.emit(cash_on_hand, banked_total)
	return actual


func record_combo(combo_val: int) -> void:
	if combo_val > max_combo:
		max_combo = combo_val


func record_item_broken(is_safe: bool = false, world_pos: Vector3 = Vector3.ZERO) -> void:
	items_broken += 1
	if is_safe:
		safe_cracked = true
		safe_cracked_event.emit(world_pos)
		if build != null:
			build.request_item_choice("砸开老板保险柜")


func record_police_kill(type_key: String) -> void:
	if run_ended:
		return
	total_kills += 1
	kills_by_type[type_key] = int(kills_by_type.get(type_key, 0)) + 1
	kills_changed.emit(total_kills, kills_by_type.duplicate())


func get_kills_breakdown_text() -> String:
	if total_kills <= 0:
		return "0 名"
	var label_order: Array = [
		["guard", "保安"],
		["patrol", "巡警"],
		["dog", "警犬"],
		["swat", "特警"],
		["riot", "防暴"],
		["moto", "摩托警"],
		["ram", "破门锤"],
		["sniper", "狙击手"],
		["medic", "医疗兵"],
		["bombtech", "拆弹专家"],
		["plain", "伪装便衣"],
		["ticket", "罚单员"],
		["gas", "催泪弹兵"],
		["handler", "训犬员"],
		["drone", "自爆无人机"],
		["water_truck", "高压水枪车"],
		["tank", "装甲车"],
		["heli", "直升机"],
	]
	var parts: PackedStringArray = PackedStringArray()
	for entry_v: Variant in label_order:
		var entry: Array = entry_v as Array
		var key: String = String(entry[0])
		var lbl: String = String(entry[1])
		var cnt: int = int(kills_by_type.get(key, 0))
		if cnt > 0:
			parts.append("%s×%d" % [lbl, cnt])
	if parts.is_empty():
		return "%d 名" % total_kills
	return "%d 名（%s）" % [total_kills, " ".join(parts)]


func emit_noise(amount: float, world_pos: Vector3) -> void:
	if amount <= 0.0:
		return
	noise_made.emit(amount, world_pos)


func notify_camera_destroyed(pos: Vector3) -> void:
	camera_destroyed.emit(pos)


func end_run(_escaped: bool = false) -> Dictionary:
	if run_ended:
		return last_summary

	run_active = false
	run_ended = true
	FX.force_restore_time_scale()

	var keep_ratio: float = build.get_caught_keep_ratio() if build != null else Investigation.get_base_caught_keep_ratio()
	var effective_loss: int = int(roundf(float(cash_on_hand) * Tuning.TEXTBOOK_GRADUATION_LOSS_MULT)) if graduated else cash_on_hand
	if StageRun.active and StageRun.won:
		keep_ratio = 1.0
	if BossTry.active:
		keep_ratio = 0.0 # 试打不进存款
	var kept: int = int(floorf(float(effective_loss) * keep_ratio))

	banked_total += kept
	save_data()

	last_summary = {
		"escaped": _escaped,
		"stage_mode": StageRun.active,
		"stage_won": StageRun.active and StageRun.won,
		"stage_index": StageRun.index,
		"stage_name": String(StageRun.def()["name"]) if StageRun.active else "",
		"stage_bosses": StageRun.bosses_beaten.duplicate(),
		"cash_on_hand": effective_loss,
		"total_loss": effective_loss,
		"kept_cash": kept,
		"caught_keep_ratio": keep_ratio,
		"banked_total": banked_total,
		"elapsed": run_elapsed,
		"items_broken": items_broken,
		"buildings_collapsed": buildings_collapsed,
		"cars_destroyed": cars_destroyed,
		"news_screens_broken": news_screens_broken,
		"perfect_dodges": perfect_dodges,
		"max_combo": max_combo,
		"safe_cracked": safe_cracked,
		"max_wanted_level": Investigation.max_wanted_level,
		"total_kills": total_kills,
		"kills_by_type": kills_by_type.duplicate(),
		"kills_summary": get_kills_breakdown_text(),
		"cards_summary": build.get_cards_by_rarity_summary() if build != null else "无",
		"items_summary": build.get_items_summary() if build != null else "无",
		"weapons_summary": build.get_weapons_summary() if build != null else "球棒 Lv.1",
		"dodge_nodes_summary": build.get_dodge_nodes_summary() if build != null else "无",
		"sage_gifts_summary": build.get_sage_gifts_summary() if build != null else "无",
		"credits_earned": credits_earned,
		"graduated": graduated,
		"killed_by_textbook": killed_by_textbook,
		"failed_exam_book": failed_exam_book,
		"killed_by_maodie": killed_by_maodie,
		"maodie_defeated": maodie_defeated,
	}

	cash_changed.emit(cash_on_hand, banked_total)
	run_finished.emit(last_summary)
	return last_summary


func load_data() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		banked_total = 0
		return
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		push_warning("RunState 无法读取存档 %s (err=%d)" % [SAVE_PATH, FileAccess.get_open_error()])
		return
	var text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		var dict: Dictionary = parsed as Dictionary
		banked_total = maxi(0, int(dict.get("banked_total", 0)))
		makeup_exam_notice_owned = bool(dict.get("makeup_exam_notice_owned", false))


func save_data() -> void:
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("RunState 无法写入存档 %s (err=%d)" % [SAVE_PATH, FileAccess.get_open_error()])
		return
	var payload: Dictionary = {
		"banked_total": banked_total,
		"makeup_exam_notice_owned": makeup_exam_notice_owned,
	}
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()


func format_money(amount: int) -> String:
	var sign_str: String = "-" if amount < 0 else ""
	var digits: String = str(absi(amount))
	var out: String = ""
	var n: int = digits.length()
	for i: int in range(n):
		if i > 0 and (n - i) % 3 == 0:
			out += ","
		out += digits[i]
	return "%s¥%s" % [sign_str, out]
