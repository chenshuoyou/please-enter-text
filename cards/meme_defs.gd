class_name MemeDefs
extends RefCounted

## 24 张 Joker 梗卡纯数据定义表与通用工具函数
## 配图位于 res://ui/kit/memes/<key>.png

const ALL_MEMES: Array = [
	{
		"id": "meme_gaoya_penguin",
		"key": "gaoya_penguin",
		"name": "高雅企鹅",
		"desc": "连续 2 秒不攻击（可走动），下一次攻击必定暴击 ×2.5。",
		"tex_path": "res://ui/kit/memes/gaoya_penguin.png",
		"category": "JOKER · 梗卡",
	},
	{
		"id": "meme_wild_dog_milk",
		"key": "wild_dog_milk",
		"name": "野生狗奶",
		"desc": "地上回血掉落物永不消失，回血效果 +50%。",
		"tex_path": "res://ui/kit/memes/wild_dog_milk.png",
		"category": "JOKER · 梗卡",
	},
	{
		"id": "meme_doge",
		"key": "doge",
		"name": "Doge",
		"desc": "暴击率 +15%，暴击时弹出经典 wow 弹幕。",
		"tex_path": "res://ui/kit/memes/doge.png",
		"category": "JOKER · 梗卡",
	},
	{
		"id": "meme_pedro",
		"key": "pedro",
		"name": "跳舞小浣熊",
		"desc": "每 20 秒放出转圈浣熊 6 秒，吸引 6 米内警察围观。",
		"tex_path": "res://ui/kit/memes/pedro.png",
		"category": "JOKER · 梗卡",
	},
	{
		"id": "meme_tung_sahur",
		"key": "tung_sahur",
		"name": "Tung Tung Tung Sahur",
		"desc": "近战武器伤害 +50%，每第 3 下近战命中弹「Tung!」。",
		"tex_path": "res://ui/kit/memes/tung_sahur.png",
		"category": "JOKER · 梗卡",
	},
	{
		"id": "meme_huh_cat",
		"key": "huh_cat",
		"name": "Huh 猫",
		"desc": "打中警察有 20% 几率让他原地发呆 2 秒。",
		"tex_path": "res://ui/kit/memes/huh_cat.png",
		"category": "JOKER · 梗卡",
	},
	{
		"id": "meme_this_is_fine",
		"key": "this_is_fine",
		"name": "This is fine",
		"desc": "站在火里不掉血，反而移速 +30%。",
		"tex_path": "res://ui/kit/memes/this_is_fine.png",
		"category": "JOKER · 梗卡",
	},
	{
		"id": "meme_gorilla",
		"key": "gorilla",
		"name": "百人打猩猩",
		"desc": "12 米内警察 ≥ 10 个时，伤害 ×1.5。",
		"tex_path": "res://ui/kit/memes/gorilla.png",
		"category": "JOKER · 梗卡",
	},
	{
		"id": "meme_yanpai",
		"key": "yanpai",
		"name": "我要验牌",
		"desc": "三选一可按 R 或点按钮重发一次，每局 3 次。",
		"tex_path": "res://ui/kit/memes/yanpai.png",
		"category": "JOKER · 梗卡",
	},
	{
		"id": "meme_dade",
		"key": "dade",
		"name": "大的要来了",
		"desc": "每 45 秒天降超大炸弹（半径 6 米），炸房炸警不伤自己。",
		"tex_path": "res://ui/kit/memes/dade.png",
		"category": "JOKER · 梗卡",
	},
	{
		"id": "meme_amiga_cat",
		"key": "amiga_cat",
		"name": "阿米嘎蒂朵喵喵",
		"desc": "低模猫跟在身后蹦；每 30 秒 DJ 时间 8 秒，攻速 +30%。",
		"tex_path": "res://ui/kit/memes/amiga_cat.png",
		"category": "JOKER · 梗卡",
	},
	{
		"id": "meme_muyu",
		"key": "muyu",
		"name": "电子木鱼",
		"desc": "打中敌人功德 +1，攒满 100 功德抵消一次致死（回 30% 血）。",
		"tex_path": "res://ui/kit/memes/muyu.png",
		"category": "JOKER · 梗卡",
	},
	{
		"id": "meme_bangbu",
		"key": "bangbu",
		"name": "蚌埠住了",
		"desc": "受致死伤时缩进蚌壳无敌 1.5 秒并回 20% 血，冷却 60 秒。",
		"tex_path": "res://ui/kit/memes/bangbu.png",
		"category": "JOKER · 梗卡",
	},
	{
		"id": "meme_clown",
		"key": "clown",
		"name": "小丑竟是我自己",
		"desc": "选中后立刻再来一次三选一。",
		"tex_path": "res://ui/kit/memes/clown.png",
		"category": "JOKER · 梗卡",
	},
	{
		"id": "meme_kfc_thursday",
		"key": "kfc_thursday",
		"name": "疯狂星期四",
		"desc": "打倒警察 5% 掉 ¥50（现实星期四几率翻倍）。",
		"tex_path": "res://ui/kit/memes/kfc_thursday.png",
		"category": "JOKER · 梗卡",
	},
	{
		"id": "meme_yituo",
		"key": "yituo",
		"name": "依托答辩",
		"desc": "玩家炸弹爆炸处留下 5 秒答辩区，警察踩上减速 50%。",
		"tex_path": "res://ui/kit/memes/yituo.png",
		"category": "JOKER · 梗卡",
	},
	{
		"id": "meme_mj_mie_jianguo",
		"key": "mj_mie_jianguo",
		"name": "灭建国是谁呀",
		"desc": "打中警察 10% 开盒喊出土味名：破防 2 秒不动，之后 4 秒受伤 ×2。",
		"tex_path": "res://ui/kit/memes/mj_mie_jianguo.png",
		"category": "JOKER · 梗卡",
	},
	{
		"id": "meme_mj_mie_family",
		"key": "mj_mie_family",
		"name": "灭霸全家福",
		"desc": "每次通缉升级随机喊来灭火器/灭蚊拍/灭鼠器/灭国栋助阵。",
		"tex_path": "res://ui/kit/memes/mj_mie_family.png",
		"category": "JOKER · 梗卡",
	},
	{
		"id": "meme_mj_rocket",
		"key": "mj_rocket",
		"name": "火箭浣熊·最强信息位",
		"desc": "箭头标出最值钱未倒建筑；警察增援刷出前 3 秒闪红圈。",
		"tex_path": "res://ui/kit/memes/mj_rocket.png",
		"category": "JOKER · 梗卡",
	},
	{
		"id": "meme_mj_sad_thanos",
		"key": "mj_sad_thanos",
		"name": "伤感文案灭霸",
		"desc": "停手 3 秒叠 1 层 emo（上限 5 层），下击每层 +40%，满层带冲击波。",
		"tex_path": "res://ui/kit/memes/mj_sad_thanos.png",
		"category": "JOKER · 梗卡",
	},
	{
		"id": "meme_mj_wont_play",
		"key": "mj_wont_play",
		"name": "我不跟你们玩了",
		"desc": "血量 < 25% 自动扔手套跑路：移速 ×2、无敌 2 秒、警察懵 1 秒（冷却 60 秒）。",
		"tex_path": "res://ui/kit/memes/mj_wont_play.png",
		"category": "JOKER · 梗卡",
	},
	{
		"id": "meme_mj_antman",
		"key": "mj_antman",
		"name": "蚁人去哪了",
		"desc": "每 15 秒钻进最近警车/装甲车/新闻车，3 秒后从内部撑爆。",
		"tex_path": "res://ui/kit/memes/mj_antman.png",
		"category": "JOKER · 梗卡",
	},
	{
		"id": "meme_mj_restaurant67",
		"key": "mj_restaurant67",
		"name": "67 餐厅",
		"desc": "每 25 秒展开 5 米领域 5 秒，圈内警察按着吃盒饭不能动也不开枪。",
		"tex_path": "res://ui/kit/memes/mj_restaurant67.png",
		"category": "JOKER · 梗卡",
	},
	{
		"id": "meme_mj_jarvis",
		"key": "mj_jarvis",
		"name": "贾维斯",
		"desc": "每 8 秒自动向最近警察打一发，10% 打歪并弹「已为您执行」。",
		"tex_path": "res://ui/kit/memes/mj_jarvis.png",
		"category": "JOKER · 梗卡",
	},
]

const DOGE_CRIT_TEXTS: Array[String] = ["wow", "much damage", "so crit"]

const DOX_NAMES: Array[String] = [
	"王建军",
	"李桂芬",
	"张国栋",
	"刘翠花",
	"赵铁柱",
	"孙二狗",
	"周大强",
	"吴秀英",
	"郑富贵",
	"马冬梅",
	"陈爱国",
	"杨淑芬",
]

const SAD_THANOS_QUOTES: Array[String] = [
	"深夜的雨，像极了我的心",
	"终究是一个人扛下了所有",
	"爱会消失对吗",
	"删了吧，我怕我忍不住",
	"如果当时…算了",
	"响指一打，连你也消失了",
]


static func get_all() -> Array:
	return ALL_MEMES


static func get_count() -> int:
	return ALL_MEMES.size()


static func is_meme_id(item_id: String) -> bool:
	return item_id.begins_with("meme_") and not get_def(item_id).is_empty()


static func get_def(meme_id: String) -> Dictionary:
	for entry_v: Variant in ALL_MEMES:
		if entry_v is Dictionary:
			var entry: Dictionary = entry_v as Dictionary
			if String(entry["id"]) == meme_id or String(entry["key"]) == meme_id:
				return entry
	return {}


static func get_meme_name(meme_id: String) -> String:
	var def: Dictionary = get_def(meme_id)
	return String(def.get("name", meme_id))


static func get_tex_path(meme_id: String) -> String:
	var def: Dictionary = get_def(meme_id)
	return String(def.get("tex_path", ""))


static func build_choice_option(meme_def: Dictionary) -> Dictionary:
	var opt: Dictionary = meme_def.duplicate(true)
	opt["choice_type"] = "meme"
	opt["category"] = "JOKER · 梗卡"
	opt["code"] = "JOKER"
	return opt


static func is_kfc_thursday(weekday_override: int = -1) -> bool:
	var wd: int = weekday_override if weekday_override >= 0 else int(Time.get_date_dict_from_system().get("weekday", -1))
	return wd == Time.WEEKDAY_THURSDAY


static func get_kfc_drop_chance(weekday_override: int = -1) -> float:
	var base: float = Tuning.MEME_KFC_DROP_CHANCE
	return base * Tuning.MEME_KFC_THURSDAY_MULT if is_kfc_thursday(weekday_override) else base
