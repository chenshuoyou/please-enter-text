class_name ItemDefs
extends RefCounted

# 普通道具限一次，通用强化按配置叠加。
const ALL_ITEMS: Array = [
	{
		"id": "shrapnel_glass",
		"code": "EV-01",
		"name": "弹片玻璃",
		"desc": "任何家具砸碎时有 25% 概率迸出弹片，对 3m 内家具和警察造成 2 点伤害并眩晕 0.6 秒。",
		"category": "破坏联动",
	},
	{
		"id": "blast_dividend",
		"code": "EV-02",
		"name": "爆破分红",
		"desc": "被爆炸砸碎的东西，掉落金币 ×2。",
		"category": "爆破收益",
	},
	{
		"id": "eye_for_eye",
		"code": "EV-03",
		"name": "以牙还牙",
		"desc": "被警察打中或触发完美闪避时，脚下自动落一颗 0.5 秒引信的炸弹（不伤自己），冷却 4 秒。",
		"category": "反制爆破",
	},
	{
		"id": "demolition_crew",
		"code": "EV-05",
		"name": "拆迁队",
		"desc": "所有攻击对墙板造成的伤害 ×3。",
		"category": "拆墙专精",
	},
	{
		"id": "dash_detonate",
		"code": "EV-06",
		"name": "冲撞引爆",
		"desc": "冲撞撞到墙板时，原地触发一次半径 2m 的小爆炸（不伤自己）。",
		"category": "冲撞联动",
	},
	{
		"id": "spring_boots",
		"code": "EV-07",
		"name": "弹簧鞋",
		"desc": "炸弹跳不再掉血，且水平飞跃距离 +30%。",
		"category": "机动飞跃",
	},
	{
		"id": "cash_shredder",
		"code": "EV-08",
		"name": "碎钞机",
		"desc": "每砸碎一块墙板，额外获得该墙板损失值 15% 的现金。",
		"category": "拆墙收益",
	},
	{
		"id": "greedy_speed",
		"code": "EV-09",
		"name": "贪得无厌",
		"desc": "身上每携带 ¥10,000，移动速度 +3%（最高 +30%）。",
		"category": "贪婪成长",
	},
	{
		"id": "cluster_bomb",
		"code": "EV-10",
		"name": "集束炸弹",
		"desc": "炸弹爆炸后再分裂出 3 颗小炸弹（半径减半）。",
		"category": "连环爆破",
	},
	{
		"id": "magnet",
		"code": "EV-11",
		"name": "磁铁",
		"desc": "碎片与补给吸附范围 ×2，卡牌碎片掉率 +50%。",
		"category": "碎卡加速",
	},
	{
		"id": "ammo_pouch",
		"code": "EV-12",
		"name": "弹药袋",
		"desc": "炸弹携带上限 +3，并立即补充 2 颗炸弹。",
		"category": "弹药补给",
	},
	{
		"id": "cicada_shell",
		"code": "EV-13",
		"name": "金蝉脱壳",
		"desc": "一次性。被抓时改为挣脱，把周围警察全部掀飞，血量回到 30。",
		"category": "保命底牌",
	},
	{
		"id": "siren_jammer",
		"code": "EV-14",
		"name": "警笛干扰",
		"desc": "警方增援补员间隔 +20%（不影响通缉升级速度）。",
		"category": "反侦查",
	},
	{"id": "protein", "code": "EV-15", "name": "蛋白粉", "desc": "所有武器伤害 +15%，最多 5 层。", "category": "火力强化"},
	{"id": "red_bull", "code": "EV-16", "name": "红牛", "desc": "攻击冷却缩短 10%，最多 4 层。", "category": "攻速强化"},
	{"id": "knee_pads", "code": "EV-17", "name": "护膝", "desc": "血量上限 +20%，立即回 20%，最多 3 层。", "category": "生存强化"},
	{"id": "opener", "code": "EV-18", "name": "开罐器", "desc": "近战每层多打 1 道裂痕，破甲伤害升至 2.5 倍。限 2 层。", "category": "近战破甲"},
]


static func get_all() -> Array:
	return ALL_ITEMS


static func get_def(item_id: String) -> Dictionary:
	for entry_v: Variant in ALL_ITEMS:
		if entry_v is Dictionary:
			var entry: Dictionary = entry_v as Dictionary
			if String(entry["id"]) == item_id:
				return entry
	return {}


static func get_item_name(item_id: String) -> String: # 不能叫 get_name，会和 Object.get_name 冲突
	var def: Dictionary = get_def(item_id)
	return String(def.get("name", item_id))
