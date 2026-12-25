class_name SkillDefs
extends RefCounted

# 主角主动招式第一批（9 个招式静态定义与三选一卡面构造）

const ALL_IDS: Array[String] = [
	"palm",
	"kick",
	"atata",
	"roar",
	"slam",
	"falcon",
	"dimension_slash",
	"dunk",
	"fadeaway",
]

const SCRIPT_PATHS: Dictionary = {
	"palm": "res://player/skills/skill_palm.gd",
	"kick": "res://player/skills/skill_kick.gd",
	"atata": "res://player/skills/skill_atata.gd",
	"roar": "res://player/skills/skill_roar.gd",
	"slam": "res://player/skills/skill_slam.gd",
	"falcon": "res://player/skills/skill_falcon.gd",
	"dimension_slash": "res://player/skills/skill_dimension_slash.gd",
	"dunk": "res://player/skills/skill_dunk.gd",
	"fadeaway": "res://player/skills/skill_fadeaway.gd",
}


static func get_all_ids() -> Array[String]:
	return ALL_IDS.duplicate()


static func get_def(skill_id: String) -> Dictionary:
	match skill_id:
		"palm":
			return {
				"id": "palm",
				"name": "从天而降的掌法",
				"short_name": "如来掌",
				"shout": "从天而降的掌法！",
				"cooldown": Tuning.SKILL_PALM_CD,
				"desc": "瞄准处0.8秒后落下巨掌，4米内高伤击晕2秒并压碎墙板与家具，叠加3层裂痕。",
				"is_ultimate": true,
				"protection": Tuning.SKILL_PALM_PROTECT,
				"shake": Tuning.SKILL_PALM_SHAKE,
				"crack_layers": Tuning.SKILL_CRACK_STACKS,
				"color": Color(1.0, 0.82, 0.22),
			}
		"kick":
			return {
				"id": "kick",
				"name": "佛山无影脚",
				"short_name": "无影脚",
				"shout": "佛山无影脚！",
				"cooldown": Tuning.SKILL_KICK_CD,
				"desc": "原地高速连踢2秒并刷满残影，3米内警察每0.2秒受击踢退，末脚踢飞6米。",
				"is_ultimate": false,
				"protection": Tuning.SKILL_KICK_PROTECT,
				"shake": Tuning.SKILL_KICK_SHAKE,
				"crack_layers": 0,
				"color": Color(0.95, 0.36, 0.22),
			}
		"atata":
			return {
				"id": "atata",
				"name": "啊打打打打",
				"short_name": "百裂拳",
				"shout": "啊打打打打！",
				"cooldown": Tuning.SKILL_ATATA_CD,
				"desc": "瞬移至8米内最近敌人面前百裂拳1.2秒，转身走开1秒后巨额伤害击飞。",
				"is_ultimate": false,
				"protection": Tuning.SKILL_ATATA_PROTECT,
				"shake": Tuning.SKILL_ATATA_SHAKE,
				"crack_layers": 0,
				"color": Color(1.0, 0.30, 0.38),
			}
		"roar":
			return {
				"id": "roar",
				"name": "龙吼·滚",
				"short_name": "龙吼滚",
				"shout": "龙吼·滚！",
				"cooldown": Tuning.SKILL_ROAR_CD,
				"desc": "朝瞄准方向60度12米扇形发出冲击波，将敌人、车辆、家具全部按距离吹飞。",
				"is_ultimate": false,
				"protection": Tuning.SKILL_ROAR_PROTECT,
				"shake": Tuning.SKILL_ROAR_SHAKE,
				"crack_layers": 0,
				"color": Color(0.45, 0.90, 1.0),
			}
		"slam":
			return {
				"id": "slam",
				"name": "砸地",
				"short_name": "砸地",
				"shout": "砸地！",
				"cooldown": Tuning.SKILL_SLAM_CD,
				"desc": "腾空0.4秒后重砸地面，释放5米环形冲击波并击晕1秒，叠加3层裂痕。",
				"is_ultimate": false,
				"protection": Tuning.SKILL_SLAM_PROTECT,
				"shake": Tuning.SKILL_SLAM_SHAKE,
				"crack_layers": Tuning.SKILL_CRACK_STACKS,
				"color": Color(1.0, 0.58, 0.18),
			}
		"falcon":
			return {
				"id": "falcon",
				"name": "隼拳",
				"short_name": "隼拳",
				"shout": "隼拳！",
				"cooldown": Tuning.SKILL_FALCON_CD,
				"desc": "蓄力1秒后打出烈焰直拳，将敌人打飞15米并打穿最多3堵墙，叠加3层裂痕。",
				"is_ultimate": false,
				"protection": Tuning.SKILL_FALCON_PROTECT,
				"shake": Tuning.SKILL_FALCON_SHAKE,
				"crack_layers": Tuning.SKILL_CRACK_STACKS,
				"color": Color(1.0, 0.44, 0.14),
			}
		"dimension_slash":
			return {
				"id": "dimension_slash",
				"name": "收刀·次元斩",
				"short_name": "次元斩",
				"shout": "收刀·次元斩！",
				"cooldown": Tuning.SKILL_SLASH_CD,
				"desc": "时间极慢并刷满全屏白色斩线，收刀后全屏巨额伤害且瞬间破甲，Boss吃30%。",
				"is_ultimate": true,
				"protection": Tuning.SKILL_SLASH_PROTECT,
				"shake": Tuning.SKILL_SLASH_SHAKE,
				"crack_layers": 0,
				"instant_break": true,
				"color": Color(0.88, 0.95, 1.0),
			}
		"dunk":
			return {
				"id": "dunk",
				"name": "暴扣",
				"short_name": "暴扣",
				"shout": "暴扣！",
				"cooldown": Tuning.SKILL_DUNK_CD,
				"desc": "腾空扣向6米内最近敌人使其倒地3秒，落地3米冲击波并留篮框坑，叠加3层裂痕。",
				"is_ultimate": false,
				"protection": Tuning.SKILL_DUNK_PROTECT,
				"shake": Tuning.SKILL_DUNK_SHAKE,
				"crack_layers": Tuning.SKILL_CRACK_STACKS,
				"color": Color(1.0, 0.50, 0.10),
			}
		"fadeaway":
			return {
				"id": "fadeaway",
				"name": "后仰投篮",
				"short_name": "后仰投",
				"shout": "后仰投篮！",
				"cooldown": Tuning.SKILL_FADEAWAY_CD,
				"desc": "后跳2米并高抛篮球炸弹，落点1米内命中敌人触发空心入网×2伤害，否则弹2下爆炸。",
				"is_ultimate": false,
				"protection": Tuning.SKILL_FADEAWAY_PROTECT,
				"shake": Tuning.SKILL_FADEAWAY_SHAKE,
				"crack_layers": 0,
				"color": Color(1.0, 0.46, 0.16),
			}
	return {}


static func is_valid_skill(skill_id: String) -> bool:
	return SCRIPT_PATHS.has(skill_id)


static func get_skill_name(skill_id: String) -> String:
	var d: Dictionary = get_def(skill_id)
	return String(d.get("name", skill_id))


static func get_short_name(skill_id: String) -> String:
	var d: Dictionary = get_def(skill_id)
	return String(d.get("short_name", skill_id))


static func get_icon(skill_id: String) -> Texture2D:
	var path: String = "res://ui/kit/skills/%s.png" % skill_id
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


static func get_cooldown(skill_id: String) -> float:
	var d: Dictionary = get_def(skill_id)
	return float(d.get("cooldown", 10.0))


static func build_choice_option(skill_id: String, slots_full: bool = false) -> Dictionary:
	var d: Dictionary = get_def(skill_id)
	if d.is_empty():
		return {}
	var cd_sec: int = int(roundf(float(d["cooldown"])))
	var sub: String = "招式 · 冷却 %d秒%s" % [cd_sec, " · 可替换槽位" if slots_full else ""]
	return {
		"choice_type": "skill",
		"id": "skill_%s" % skill_id,
		"skill_id": skill_id,
		"code": "SK",
		"category": "招式",
		"name": String(d["name"]),
		"subtitle": sub,
		"desc": String(d["desc"]),
		"cooldown": float(d["cooldown"]),
	}


static var _warm: Array = [] # 预热好的东西拿在手里，免得用完就被清掉


## 进图时把招式要用的脚本、现算的贴图先备好，模型丢给后台线程读。整局只做一次，不然第一次放招会卡一下（手机上更明显）
static func warm() -> void:
	if not _warm.is_empty():
		return
	for p: String in SCRIPT_PATHS.values():
		_warm.append(load(p))
	_warm.append_array([SkillSlam.get_ground_crack_texture(), SkillDunk.get_hoop_crater_texture(), SkillFadeaway.get_basketball_texture()])
	for f: String in ResourceLoader.list_directory("res://fx/hero"):
		if f.get_extension() in ["glb", "png"]:
			ResourceLoader.load_threaded_request("res://fx/hero/" + f)


static func create_skill_instance(skill_id: String) -> SkillBase:
	if not SCRIPT_PATHS.has(skill_id):
		return null
	var script: GDScript = load(String(SCRIPT_PATHS[skill_id])) as GDScript
	if script == null:
		return null
	return script.new() as SkillBase


# === 升级：Lv.2 数值强化，Lv.3 两种打法二选一 ===
const BRANCHES: Dictionary = {
	"palm": {"a": ["连环掌", "连拍三掌，后两掌跟着瞄准的地方落。"], "b": ["掌印灼烧", "掌印烧 6 秒，踩上去的人持续掉血。"]},
	"kick": {"a": ["边走边踢", "踢的时候可以走动，走到哪踢到哪。"], "b": ["漩涡脚", "把 7 米内的人全吸过来，再一脚踢飞。"]},
	"atata": {"a": ["三连逮捕", "连打 3 个目标，最后一起飞出去。"], "b": ["铁腕", "打死目标立刻冷却完毕，打 Boss 返还一半冷却。"]},
	"roar": {"a": ["保龄球", "吹飞的人撞到别人，撞上的也受伤倒地。"], "b": ["环吼", "改成 360 度，身边一圈全部吹飞。"]},
	"slam": {"a": ["三连砸", "连砸三下，一下比一下大。"], "b": ["地裂", "裂缝朝瞄准方向冲出 12 米，沿途喷碎石。"]},
	"falcon": {"a": ["瞬发", "几乎不用蓄力，抬手就打。"], "b": ["爆裂拳", "飞到终点时炸开，炸伤周围一圈。"]},
	"dimension_slash": {"a": ["次元聚拢", "先把人吸到一起再斩，伤害 +25%。"], "b": ["余韵", "收刀后 5 秒，空中不断落下斩击。"]},
	"dunk": {"a": ["三连扣", "扣完接着跳，连扣 3 个人。"], "b": ["盖帽", "范围更大，眩晕翻倍，落地回 5 血。"]},
	"fadeaway": {"a": ["三分雨", "一次投 3 个球。"], "b": ["手感火热", "空心入网后，1.2 秒就能再投。"]},
}


static func get_branch_name(skill_id: String, branch: String) -> String:
	var b: Dictionary = BRANCHES.get(skill_id, {}) as Dictionary
	return String((b[branch] as Array)[0]) if b.has(branch) else ""


static func get_cooldown_at(skill_id: String, level: int) -> float:
	return get_cooldown(skill_id) * Tuning.UPT_SKILL_CD[clampi(level - 1, 0, 2)]


static func build_upgrade_options(skill_id: String, cur_level: int) -> Array[Dictionary]:
	# Lv.1 → Lv.2 返回一张牌；Lv.2 → Lv.3 返回两张牌（A / B），同时摆出来二选一
	var out: Array[Dictionary] = []
	var d: Dictionary = get_def(skill_id)
	if d.is_empty() or cur_level < 1 or cur_level >= Tuning.UPT_SKILL_MAX_LEVEL:
		return out
	var next_lv: int = cur_level + 1
	var i0: int = cur_level - 1
	var stat: String = "伤害 +%d%%，范围 +%d%%，冷却 %.1f → %.1f 秒。" % [
		roundi((Tuning.UPT_SKILL_DMG[i0 + 1] / Tuning.UPT_SKILL_DMG[i0] - 1.0) * 100.0),
		roundi((Tuning.UPT_SKILL_AREA[i0 + 1] / Tuning.UPT_SKILL_AREA[i0] - 1.0) * 100.0),
		get_cooldown_at(skill_id, cur_level), get_cooldown_at(skill_id, next_lv)]
	if next_lv < Tuning.UPT_SKILL_MAX_LEVEL:
		out.append(_upgrade_card(skill_id, d, next_lv, "", String(d["name"]), stat))
		return out
	for br: String in ["a", "b"]:
		var info: Array = (BRANCHES[skill_id] as Dictionary)[br] as Array
		out.append(_upgrade_card(skill_id, d, next_lv, br, "%s·%s" % [String(d["short_name"]), String(info[0])], "%s\n%s" % [String(info[1]), stat]))
	return out


static func _upgrade_card(skill_id: String, d: Dictionary, next_lv: int, br: String, title: String, text: String) -> Dictionary:
	return {
		"choice_type": "skill_up",
		"id": "skillup_%s_%d%s" % [skill_id, next_lv, br],
		"skill_id": skill_id,
		"skill_branch": br,
		"level": next_lv,
		"fork_key": "skill_%s_%d" % [skill_id, next_lv] if not br.is_empty() else "",
		"code": "SK",
		"category": "招式升级",
		"name": title,
		"subtitle": "%s Lv.%d → Lv.%d%s" % [String(d["short_name"]), next_lv - 1, next_lv, " · 二选一" if not br.is_empty() else ""],
		"desc": text,
	}
