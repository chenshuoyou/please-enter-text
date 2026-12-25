class_name StageRun
extends RefCounted
## 一局「画中世界」的进度。用静态变量，换关重载场景也不会丢。

const FATE_AFTER: int = 1 # 打完第几幅（0 起）再抽一次命运牌

static var active: bool = false # false = 旧的开放大地图（自检脚本还在用）
static var index: int = 0 # 0 起，第几关
static var world: String = WorldDefs.FIRST
static var cursed: bool = false # 这幅画是「真迹」：更难、奖励翻倍
static var reward: String = "card"
static var visited: Array[String] = []
static var bosses_beaten: Array[String] = []
static var carry: Dictionary = {}
static var won: bool = false
static var duel_dps: float = 0.0 # 最近一场单挑里主角实际每秒打掉多少血，下一只 Boss 按这个定血量
static var duel_power: float = 0.0 # 那一场时主角的强度，和现在一比就知道又强了几倍
static var boss_mult: float = 1.0 # 下一个 Boss 的血量倍率
static var rule_mult: float = 1.0 # 地图规则给主角的伤害倍率（黑板的 ×2 ÷2 圈）
static var first_pick: String = "" # 封面上挑好的第一幅
static var first_reward: String = ""
static var resume: Dictionary = {} # 从存档接着打时才有：{flow 打到哪了, seed 地图种子}
static var _continuing: bool = false

# === 模式：闯关（五幅）、自定义（自己调）、无尽（没有终点，倒下为止） ===
const ENDLESS_N := 21 # 自定义里幅数调过 20 就是不封顶
const RULES := {"n": 5, "hp": 100, "hp_up": 0, "hurt": 100, "hurt_up": 0, "pace": 100, "heal": 100, "police": 100, "gift": 0} # 除了幅数和开局强化，都是百分比；_up 是每过一幅再加多少
static var mode: String = "story" # story / custom / endless。重开一局还是同一个模式
static var rules: Dictionary = RULES.duplicate()


static func set_mode(m: String, r: Dictionary = {}) -> void:
	mode = m
	rules = RULES.duplicate()
	if m == "custom":
		rules.merge(r, true)
		rules["n"] = clampi(int(rules["n"]), 1, ENDLESS_N)


## 一共几幅，0 = 没有终点
static func total() -> int:
	if mode == "custom" and int(rules["n"]) >= ENDLESS_N:
		return 0
	return 0 if mode == "endless" else (int(rules["n"]) if mode == "custom" else WorldDefs.STAGES)


## 自定义调的 Boss 血量、受到的伤害、出招快慢、回血，1.0 = 不变
static func hp_rule() -> float:
	return int(rules["hp"]) * 0.01 * (1.0 + int(rules["hp_up"]) * 0.01 * index) if active else 1.0


static func hurt_rule() -> float:
	return int(rules["hurt"]) * 0.01 * (1.0 + int(rules["hurt_up"]) * 0.01 * index) if active else 1.0


static func pace_rule() -> float:
	return int(rules["pace"]) * 0.01 if active else 1.0


static func heal_rule() -> float:
	return int(rules["heal"]) * 0.01 if active else 1.0


## 过了第五幅以后，又往后走了几幅
static func over() -> int:
	return maxi(0, index - 4)


static func mode_name() -> String:
	return {"custom": "自定义", "endless": "无尽"}.get(mode, "")


static func best_endless() -> int:
	var c := ConfigFile.new()
	return int(c.get_value("endless", "best", 0)) if c.load(TitleScreen.seen_file) == OK else 0


## 无尽模式倒下时记一笔，破了纪录返回 true
static func note_best() -> bool:
	if mode != "endless" or TitleScreen.is_test_run() or index + 1 <= best_endless():
		return false
	var c := ConfigFile.new()
	c.load(TitleScreen.seen_file)
	c.set_value("endless", "best", index + 1)
	c.save(TitleScreen.seen_file)
	return true


## 这一幅打完要不要再抽命运牌
static func fate_after(i: int) -> bool:
	return i % 5 == FATE_AFTER


static func start(first_world: String = WorldDefs.FIRST, at_index: int = 0) -> void:
	active = true
	index = at_index
	world = first_world
	cursed = false
	reward = "card"
	visited = [first_world]
	bosses_beaten = []
	carry = {}
	won = false
	rule_mult = 1.0
	duel_dps = 0.0
	duel_power = 0.0
	resume = {}
	_continuing = false


static func stop() -> void:
	active = false
	resume = {}
	_continuing = false


## 走进下一幅画：带走身上的东西，重载场景
static func advance(offer: Dictionary, p_carry: Dictionary) -> void:
	index += 1
	world = String(offer["world"])
	cursed = bool(offer.get("cursed", false))
	reward = String(offer.get("reward", "card"))
	visited.append(world)
	carry = p_carry
	resume = {}
	_continuing = true


static func capture() -> Dictionary:
	return {"index": index, "world": world, "cursed": cursed, "reward": reward, "visited": visited.duplicate(), "bosses_beaten": bosses_beaten.duplicate(), "duel_dps": duel_dps, "duel_power": duel_power, "mode": mode, "rules": rules.duplicate()}


## 从存档接着打
static func restore(d: Dictionary, p_carry: Dictionary, p_resume: Dictionary) -> void:
	set_mode(String(d.get("mode", "story")), d.get("rules", {}))
	start(String(d["world"]), clampi(int(d["index"]), 0, total() - 1 if total() > 0 else 999))
	cursed = bool(d["cursed"])
	reward = String(d["reward"])
	visited.assign(d["visited"])
	bosses_beaten.assign(d["bosses_beaten"])
	duel_dps = float(d["duel_dps"])
	duel_power = float(d.get("duel_power", 0.0))
	carry = p_carry
	resume = p_resume
	_continuing = true


## 长什么样子。没画完的那幅，底子就是现实街区
static func skin() -> String:
	return String(def().get("look", world))


# === 记住打到过哪：第一次玩，头一幅和最后一幅都固定，先把故事讲清楚；以后就会变 ===
static func knows(key: String) -> bool:
	if TitleScreen.is_test_run():
		return OS.get_cmdline_user_args().has("--unlocked")
	var c := ConfigFile.new()
	return c.load(TitleScreen.seen_file) == OK and bool(c.get_value("story", key, false))


static func learn(key: String) -> void:
	if TitleScreen.is_test_run() or knows(key):
		return
	var c := ConfigFile.new()
	c.load(TitleScreen.seen_file)
	c.set_value("story", key, true)
	c.save(TitleScreen.seen_file)


## 第一幅画：封面上挑过就用挑的；拆完过一幅以后，直接重开就随手翻一幅
static func take_first() -> String:
	var w: String = first_pick
	first_pick = ""
	if w != "":
		return w
	if not knows("opened"):
		return WorldDefs.FIRST
	return make_first()[0]["world"]


static func make_first() -> Array[Dictionary]:
	var ids: Array = WorldDefs.all_ids().filter(func(id: String) -> bool: return not WorldDefs.LASTS.has(id))
	ids.shuffle()
	var rewards: Array[String] = ["card", "choice", "cash", "vital", "arcana"]
	rewards.shuffle()
	var out: Array[Dictionary] = []
	for i: int in range(3):
		out.append({"world": ids[i], "cursed": false, "reward": rewards[i]})
	return out


static func take_continue() -> bool:
	var c: bool = _continuing
	_continuing = false
	return c


static func def() -> Dictionary:
	return WorldDefs.get_def(world)


static func is_last() -> bool:
	return total() > 0 and index >= total() - 1


## 下一关给几幅画挑。最后一关只有一幅
static func make_offers() -> Array[Dictionary]:
	var end: bool = total() > 0 and index + 1 >= total() - 1
	if end or (total() == 0 and index % 5 == 3): # 无尽里每五幅碰上一次压轴的画
		var ends: Array[Dictionary] = [{"world": WorldDefs.LAST, "cursed": false, "reward": "none" if end else "choice"}]
		if mode != "story":
			ends.append({"world": "blank", "cursed": false, "reward": "none" if end else "arcana"})
		elif knows("met_last"):
			ends.append({"world": "blank", "cursed": false, "reward": "none"})
		return ends
	var pool: Array[String] = []
	var ids: Array = WorldDefs.all_ids()
	ids.shuffle()
	# 有几个世界共用关底 Boss：打过的不再出，三幅画的 Boss 也不重样
	var used: Array[String] = []
	var seen: Array[String] = visited.slice(maxi(0, visited.size() - 8)) # 走得远了，很早拆过的可以再来
	for v: String in seen:
		used.append(String(WorldDefs.get_def(v)["boss"]))
	for id: String in ids:
		var b: String = WorldDefs.get_def(id)["boss"]
		if not WorldDefs.LASTS.has(id) and not seen.has(id) and not used.has(b):
			pool.append(id)
			used.append(b)
	var rewards: Array[String] = ["card", "choice", "cash", "vital", "arcana"]
	if not fate_after(index + 1): # 那一关打完本来就要抽命运牌，别撞在一起
		rewards.append("fate")
	rewards.shuffle()
	var out: Array[Dictionary] = []
	for i: int in range(mini(3, pool.size())):
		out.append({"world": pool[i], "cursed": false, "reward": rewards[i]})
	if out.size() >= 2:
		out[randi() % out.size()]["cursed"] = true
	return out


static func reward_name(id: String) -> String:
	match id:
		"card": return "一张紫卡以上的塔罗牌"
		"choice": return "多选两次强化"
		"cash": return "一大笔钱"
		"vital": return "血量上限 +25，并回满"
		"arcana": return "自己挑一张塔罗，+3 点"
		"fate": return "再抽一张命运牌"
	return "通关"


## 关卡强度：决定警察种类、数量和 Boss 血量
static func level_floor() -> int:
	return 1 + index * 4


static func level_cap() -> int:
	return 4 + index * 4


static func police_cap() -> int:
	return maxi(3, roundi(([7, 10, 12, 14, 16][clampi(index, 0, 4)] + mini(over(), 6) + (2 if cursed else 0)) * int(rules["police"]) * 0.01))


## 关中特殊 Boss 的血量倍率：以前太脆，几下就没了
static func mid_mult() -> float:
	return (0.85 + 0.05 * float(index)) * (1.15 if cursed else 1.0) * hp_rule()


## 关底 Boss 的血量倍率。血量本身已经跟着通缉等级涨，这里只微调，别涨两遍
static func final_mult() -> float:
	return ([1.2, 1.05, 1.0, 1.05, 1.15][clampi(index, 0, 4)] + 0.06 * over()) * (1.15 if cursed else 1.0) * hp_rule()


## 后半段压轴的警方重兵
static func heavy_kind() -> String:
	if over() > 0:
		return ["机甲", "直升机", "双打"][index % 3]
	return ["防暴队", "装甲车", "机甲", "直升机", "双打"][clampi(index, 0, 4)]


static func boss_damage_mult() -> float:
	return ([0.8, 1.1, 1.36, 1.54, 1.72][clampi(index, 0, 4)] + 0.12 * over()) * (1.2 if cursed else 1.0) # 第一幅留点余地学招，后面一幅比一幅疼


## 武器这一幅画最高升到几级：进化留到第三幅以后，别第一幅就毕业
static func weapon_cap() -> int:
	return Tuning.WEAPON_MAX_LEVEL if not active else mini([3, 4, 5, 5, 5][clampi(index, 0, 4)], Tuning.WEAPON_MAX_LEVEL)


## 从上一场单挑到现在，主角又强了几倍
static func growth() -> float:
	if duel_power <= 0.0 or RunState.build == null:
		return 1.25
	return clampf(RunState.build.power_index() / duel_power, 1.0, 5.0)


## 画风滤镜贴在半透明阶段最前面：人物走「先写深度、再按半透明画」，就能画在滤镜上面，颜色不被改掉
static func actor_cut() -> int:
	return SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS if active else SpriteBase3D.ALPHA_CUT_DISCARD
