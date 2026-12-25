class_name ArcanaDefs
extends RefCounted

# 12 张大阿尔卡那的纯数据表：名字、颜色、插画、每阶效果文字、碎片来源、稀有度、逆位诅咒。
# 塔罗是自动被动：开出一张加点数，点数到 1 / 6 / 14 升到 Ⅰ / Ⅱ / Ⅲ 阶。效果逻辑在 cards/arcana_runtime.gd。
# 注：跨脚本参数一律使用 int，避免 Godot 跨脚本枚举形参类型报错

const TOWER: int = 0 # XVI 塔：金属
const CHARIOT: int = 1 # VII 战车：汽车
const STRENGTH: int = 2 # VIII 力量：木头
const WHEEL: int = 3 # X 命运之轮：玻璃
const HERMIT: int = 4 # IX 隐士：布艺
const JUDGEMENT: int = 5 # XX 审判：可爆物
const FOOL: int = 6 # 0 愚者：墙板
const MAGICIAN: int = 7 # I 魔术师：电器
const JUSTICE: int = 8 # XI 正义：打倒警察
const DEATH: int = 9 # XIII 死神：打倒警察
const SUN: int = 10 # XIX 太阳：路灯、售货机灯箱
const WORLD: int = 11 # XXI 世界：只有打败 Boss 才给
const ARCANA_COUNT: int = 12

const TIER_POINTS: Array[int] = [1, 6, 14] # Ⅰ / Ⅱ / Ⅲ 阶需要的点数
const TIER_ROMAN: Array[String] = ["", "Ⅰ", "Ⅱ", "Ⅲ"]
const RARITY_POINTS: Array[int] = [1, 1, 2, 3, 4] # 白 绿 蓝 紫 金
const ART_DIR: String = "res://ui/kit/tarot/"

# 编号、名字、碎片来源、插画、主题色键、三阶效果
const _TABLE: Array = [
	["XVI", "塔", "金属", "16_tower", ["每砸碎 15 块墙板，天降一道雷劈最近的敌人", "雷会连锁 3 个目标", "每塌一栋楼，雷暴持续 6 秒"]],
	["VII", "战车", "汽车", "07_chariot", ["连续跑 1.2 秒进入冲锋，撞飞警察", "冲锋时撞穿石膏墙和木家具", "冲锋留下火焰，被撞飞的人会爆炸"]],
	["VIII", "力量", "木头", "08_strength", ["被你打飞的人会撞倒沿途的人", "撞墙的人砸坏墙板，并额外受伤", "每 10 次击飞，狮魂扑一次前方"]],
	["X", "命运之轮", "玻璃", "10_wheel", ["每 30 秒转一次：狂暴、暴击、钱雨、回血随机一种", "每次转出两种", "有概率转出大奖：四种一起来"]],
	["IX", "隐士", "布艺", "09_hermit", ["2 秒不出手就隐身，警察会跟丢；隐身后第一击必暴击", "隐身第一击伤害 ×3", "打倒敌人后立刻再隐身 1.5 秒"]],
	["XX", "审判", "可爆物", "20_judgement", ["每次爆炸 1 秒后，原地再落下一道光柱", "光柱更大，还会把人吸进来", "光柱落下时，附近的可爆物全部跟着炸"]],
	["0", "愚者", "墙板", "00_fool", ["炸弹不伤自己；炸弹跳落地震开身边的人", "空中再放一颗脚下雷就能续跳", "落地变成陨石砸：4 米重伤，墙板全碎"]],
	["I", "魔术师", "电器", "01_magician", ["每 8 秒，附近一件杂物飞起来砸最近的敌人", "一次飞 3 件", "汽车也能飞"]],
	["XI", "正义", "打倒警察", "11_justice", ["挨打会记账，下一击把账按 3 倍还给对方", "还账变成一片扇形剑光", "账满 30 时完全抵消一次受伤，并立刻还账"]],
	["XIII", "死神", "打倒警察", "13_death", ["血量低于 12% 的普通敌人直接处决", "处决会放出一把飞镰，追下一个人", "连续处决 5 个，死神之镰横扫半屏"]],
	["XIX", "太阳", "路灯、售货机", "19_sun", ["身边 3 米光环，每秒灼烧敌人", "光环扩大到 4.5 米，点燃家具", "每 20 秒耀斑：全屏敌人致盲 1.5 秒"]],
	["XXI", "世界", "打败 Boss", "21_world", ["血量低于 30% 时，时间放慢 3 秒（冷却 60 秒）", "放慢期间你的攻速不受影响", "结束时，这段时间打出的伤害再结算一次"]],
]

## 搭档：十二张牌正好六对，两张都养到要求的阶数，就多出一个合体效果（逻辑在 arcana_runtime.gd）
## [牌甲, 牌乙, 合体名, 效果]
const PAIRS: Array = [
	[TOWER, JUDGEMENT, "天谴", "每道落雷后面，再砸下一道光柱"],
	[CHARIOT, SUN, "烈日战车", "冲锋时日轮大一圈，烧得又快又狠"],
	[MAGICIAN, FOOL, "戏法炸弹", "飞过去的杂物落地就炸，而且飞得更勤"],
	[HERMIT, DEATH, "暗杀名单", "隐身第一击，血量过半以下的普通敌人直接带走，然后马上再隐身"],
	[WHEEL, JUSTICE, "清算日", "转盘一转，就向周围所有人一起还账；挨打会让转盘转得更快"],
	[STRENGTH, WORLD, "百兽之王", "每打飞 5 个人就来一头狮子；时间放慢时连来三头"],
]


static func pair_of(arcana_id: int) -> int:
	for i: int in range(PAIRS.size()):
		if int(PAIRS[i][0]) == arcana_id or int(PAIRS[i][1]) == arcana_id:
			return i
	return -1


static func partner_of(arcana_id: int) -> int:
	var p: Array = PAIRS[pair_of(arcana_id)]
	return int(p[1]) if int(p[0]) == arcana_id else int(p[0])


## 合体要这张牌到第几阶。「世界」只有打败 Boss 才给，Ⅰ阶就算
static func pair_need_points(arcana_id: int) -> int:
	return TIER_POINTS[0] if arcana_id == WORLD else TIER_POINTS[Tuning.DUO_NEED_TIER - 1]


const RARITY_COMMON: int = 0 # 白（50%）
const RARITY_UNCOMMON: int = 1 # 绿（25%）
const RARITY_RARE: int = 2 # 蓝（15%）
const RARITY_EPIC: int = 3 # 紫（7%）
const RARITY_LEGENDARY: int = 4 # 金（3%）
const RARITY_COUNT: int = 5

const CURSE_POLICE_DAMAGE: int = 0 # 警察伤害 +30%
const CURSE_INVESTIGATION_SPEED: int = 1 # 破案进度增速 +20%
const CURSE_CONFISCATE_RATIO: int = 2 # 旧诅咒，塔罗重做后不再抽到
const CURSE_POLICE_TOUCH_GOLD: int = 3 # 碰到警察时掉一把现金
const CURSE_COUNT: int = 4
const CURSE_POOL: Array[int] = [CURSE_POLICE_DAMAGE, CURSE_INVESTIGATION_SPEED, CURSE_POLICE_TOUCH_GOLD]

const _PAL = preload("res://config/palette.gd")


static func get_arcana_def(arcana_id: int) -> Dictionary:
	var id: int = clampi(arcana_id, 0, ARCANA_COUNT - 1)
	var row: Array = _TABLE[id]
	return {
		"id": id,
		"roman": row[0],
		"name": row[1],
		"material_label": row[2],
		"art": ART_DIR + String(row[3]) + ".png",
		"color": _get_color(id),
	}


static func _get_color(id: int) -> Color:
	match id:
		CHARIOT:
			return _PAL.ARCANA_CHARIOT
		STRENGTH:
			return _PAL.ARCANA_STRENGTH
		WHEEL:
			return _PAL.ARCANA_WHEEL
		HERMIT:
			return _PAL.ARCANA_HERMIT
		JUDGEMENT:
			return _PAL.ARCANA_JUDGEMENT
		FOOL:
			return _PAL.ARCANA_FOOL
		MAGICIAN:
			return _PAL.ARCANA_MAGICIAN
		JUSTICE:
			return _PAL.ARCANA_JUSTICE
		DEATH:
			return _PAL.ARCANA_DEATH
		SUN:
			return _PAL.ARCANA_SUN
		WORLD:
			return _PAL.ARCANA_WORLD
	return _PAL.ARCANA_TOWER


static func get_tier_text(arcana_id: int, tier: int) -> String:
	return String((_TABLE[clampi(arcana_id, 0, ARCANA_COUNT - 1)][4] as Array)[clampi(tier, 1, 3) - 1])


static func points_to_tier(points: int) -> int:
	var tier: int = 0
	for need: int in TIER_POINTS:
		if points >= need:
			tier += 1
	return tier


static func get_tier_progress(points: int) -> float:
	# 到下一阶的进度，Ⅲ 阶恒为 1
	var tier: int = points_to_tier(points)
	if tier >= 3:
		return 1.0
	var lo: int = TIER_POINTS[tier - 1] if tier > 0 else 0
	return clampf(float(points - lo) / float(TIER_POINTS[tier] - lo), 0.0, 1.0)


static func get_describe_text(arcana_id: int, points: int) -> String:
	# 状态页的完整说明：已有的阶打勾，没到的写差几点
	var tier: int = points_to_tier(points)
	var lines: Array[String] = []
	for t: int in range(1, 4):
		var mark: String = "★" if t <= tier else "差 %d 点" % (TIER_POINTS[t - 1] - points)
		lines.append("%s阶（%s）%s" % [TIER_ROMAN[t], mark, get_tier_text(arcana_id, t)])
	var p: Array = PAIRS[pair_of(arcana_id)]
	lines.append("搭档「%s」→ %s：%s" % [get_arcana_def(partner_of(arcana_id))["name"], p[2], p[3]])
	return "\n".join(lines)


static var _art_cache: Dictionary = {} # 只留最近几张大图，别把 12 张全塞进显存
static var _thumb_cache: Dictionary = {}


static func get_art(arcana_id: int) -> Texture2D:
	if not _art_cache.has(arcana_id):
		if _art_cache.size() >= 3:
			_art_cache.erase(_art_cache.keys()[0])
		_art_cache[arcana_id] = load(String(get_arcana_def(arcana_id)["art"])) as Texture2D
	return _art_cache[arcana_id] as Texture2D


static func get_thumb(arcana_id: int) -> Texture2D:
	# 左侧小牌、头顶图标用的小图（212×310），缩一次后缓存
	if not _thumb_cache.has(arcana_id):
		var img: Image = (load(String(get_arcana_def(arcana_id)["art"])) as Texture2D).get_image()
		if img.is_compressed():
			img.decompress()
		img.resize(212, 310, Image.INTERPOLATE_LANCZOS)
		img.generate_mipmaps()
		_thumb_cache[arcana_id] = ImageTexture.create_from_image(img)
	return _thumb_cache[arcana_id] as Texture2D


static func get_arcana_color(arcana_id: int) -> Color:
	var def: Dictionary = get_arcana_def(arcana_id)
	return def["color"] as Color


static func get_rarity_def(rarity: int) -> Dictionary:
	match rarity:
		RARITY_COMMON:
			return {
				"id": RARITY_COMMON,
				"name": "白",
				"full_name": "白卡",
				"color": _PAL.RARITY_COMMON,
				"holo_strength": 0.0,
				"gold_strength": 0.0,
				"sweep_strength": 0.0,
				"sparkle_strength": 0.0,
			}
		RARITY_UNCOMMON:
			return {
				"id": RARITY_UNCOMMON,
				"name": "绿",
				"full_name": "绿卡",
				"color": _PAL.RARITY_UNCOMMON,
				"holo_strength": 0.08,
				"gold_strength": 0.65,
				"sweep_strength": 0.20,
				"sparkle_strength": 0.15,
			}
		RARITY_RARE:
			return {
				"id": RARITY_RARE,
				"name": "蓝",
				"full_name": "蓝卡",
				"color": _PAL.RARITY_RARE,
				"holo_strength": 0.42,
				"gold_strength": 0.78,
				"sweep_strength": 0.55,
				"sparkle_strength": 0.45,
			}
		RARITY_EPIC:
			return {
				"id": RARITY_EPIC,
				"name": "紫",
				"full_name": "紫卡",
				"color": _PAL.RARITY_EPIC,
				"holo_strength": 0.65,
				"gold_strength": 0.92,
				"sweep_strength": 0.85,
				"sparkle_strength": 0.85,
			}
		RARITY_LEGENDARY:
			return {
				"id": RARITY_LEGENDARY,
				"name": "金",
				"full_name": "金卡",
				"color": _PAL.RARITY_LEGENDARY,
				"holo_strength": 0.7, # 1.0 时牌面过曝看不清字，Claude 调低
				"gold_strength": 0.9,
				"sweep_strength": 0.75,
				"sparkle_strength": 0.8,
			}
	return get_rarity_def(RARITY_COMMON)


static func get_curse_def(curse_id: int) -> Dictionary:
	match curse_id:
		CURSE_POLICE_DAMAGE:
			return {"id": CURSE_POLICE_DAMAGE, "name": "警察伤害 +30%", "short": "警伤+30%"}
		CURSE_INVESTIGATION_SPEED:
			return {"id": CURSE_INVESTIGATION_SPEED, "name": "破案进度增速 +20%", "short": "破案+20%"}
		CURSE_CONFISCATE_RATIO:
			return {"id": CURSE_CONFISCATE_RATIO, "name": "被抓没收比例 +15%", "short": "没收+15%"}
		CURSE_POLICE_TOUCH_GOLD:
			return {"id": CURSE_POLICE_TOUCH_GOLD, "name": "碰到警察掉 2% 现金", "short": "碰警掉钱"}
	return {"id": CURSE_POLICE_DAMAGE, "name": "警察伤害 +30%", "short": "警伤+30%"}


static func material_to_arcana(mat_type: int) -> int:
	# 材质 -> 牌（玩家可以挑着砸来“养”想要的牌）
	match mat_type:
		BreakableMaterials.Type.STREET_LAMP:
			return SUN
		BreakableMaterials.Type.VENDING_MACHINE:
			return SUN if randf() < 0.5 else MAGICIAN
		BreakableMaterials.Type.METAL, \
		BreakableMaterials.Type.SAFE, \
		BreakableMaterials.Type.TRASH_CAN, \
		BreakableMaterials.Type.MAILBOX, \
		BreakableMaterials.Type.BUCKET:
			return TOWER
		BreakableMaterials.Type.ELECTRIC, \
		BreakableMaterials.Type.CAMERA, \
		BreakableMaterials.Type.REGISTER:
			return MAGICIAN
		BreakableMaterials.Type.CAR, \
		BreakableMaterials.Type.POLICE_CAR, \
		BreakableMaterials.Type.NEWS_VAN, \
		BreakableMaterials.Type.MOTO:
			return CHARIOT
		BreakableMaterials.Type.WOOD, \
		BreakableMaterials.Type.SHELF, \
		BreakableMaterials.Type.FENCE, \
		BreakableMaterials.Type.BENCH, \
		BreakableMaterials.Type.BLUEPRINT_TABLE, \
		BreakableMaterials.Type.WOOD_CRATE:
			return STRENGTH
		BreakableMaterials.Type.GLASS, \
		BreakableMaterials.Type.WINDOW:
			return WHEEL
		BreakableMaterials.Type.CLOTH:
			return HERMIT
		BreakableMaterials.Type.GAS_CANISTER, \
		BreakableMaterials.Type.DYNAMITE_CRATE, \
		BreakableMaterials.Type.FUEL_PUMP:
			return JUDGEMENT
		BreakableMaterials.Type.WALL_PLASTER, \
		BreakableMaterials.Type.WALL_BRICK, \
		BreakableMaterials.Type.WALL_METAL, \
		BreakableMaterials.Type.WALL_CONCRETE:
			return FOOL
	return TOWER


static func roll_kill_arcana(justice_share: float) -> int:
	# 打倒警察掉的碎片：一部分固定给正义 / 死神，其余随机（世界只由 Boss 给）
	if randf() < justice_share:
		return JUSTICE if randf() < 0.5 else DEATH
	return randi() % WORLD
