class_name WeaponDefs
extends RefCounted

# 20 把武器（归成 16 个类型）的纯数据表、1~5 级数值与质变定义、进化配方与 2D 矢量图标绘制（M4-3）
# 注：不使用 get_name 命名静态函数，避免与 Object.get_name 冲突

const _PAL = preload("res://config/palette.gd")

const KIND_MELEE: int = 0
const KIND_AUTO: int = 1

const ALL_WEAPON_IDS: Array[String] = [
	"bat",
	"sledgehammer",
	"chainsaw",
	"katana",
	"flail",
	"pan",
	"nailgun",
	"shotgun",
	"rocket",
	"flamethrower",
	"chair",
	"fish",
	"robot",
	"banana",
	"speaker",
	"swatter",
	"trash_ball",
	"laser_pen",
	"vacuum",
	"plunger",
]

# 武器按类型拿：同一类只占一格，长得像的几把是这一类升级时的分支（Lv.2 换家伙）
# 没写在这里的武器自己就是一类
const TYPES: Dictionary = {
	"swing": {"name": "挥打", "forms": ["bat", "katana", "pan", "fish"]},
	"gun": {"name": "枪", "forms": ["nailgun", "shotgun"]},
}
const FORM_LEVEL: int = 2 # 换家伙发生在升到几级时
const TYPE_NAMES: Dictionary = {
	"sledgehammer": "重砸", "chainsaw": "锯", "flail": "甩圈", "rocket": "炮", "flamethrower": "火",
	"chair": "回旋", "robot": "跟班", "banana": "陷阱", "speaker": "节拍", "swatter": "电",
	"trash_ball": "滚", "laser_pen": "指挥", "vacuum": "吞吐", "plunger": "拉扯",
}

const ALL_WEAPONS: Array = [
	{
		"id": "bat",
		"code": "WP-01",
		"name": "球棒",
		"evolved_name": "钉刺狼牙棒",
		"kind": KIND_MELEE,
		"can_parry": true,
		"is_heavy_wall": false,
		"tags": ["功夫", "弹反"],
		"desc": "均衡趁手的木球棒，左键挥击，可弹反敌方子弹与炮弹。",
		"evolve_item_id": "",
		"evolve_dodge_branch": "any",
		"evolve_dodge_min": 2,
		"evolve_desc": "化为金色钉刺狼牙棒：附带流血持续掉血，弹反判定范围大幅扩大，伤害暴涨！",
		"dmg": [1, 2, 2, 3, 4],
		"cd": [0.28, 0.26, 0.24, 0.22, 0.20],
		"range": [1.70, 1.82, 1.96, 2.08, 2.24],
		"arc_deg": [110.0, 118.0, 126.0, 134.0, 144.0],
		"wall_mult": 1.0,
		"crit_chance": [0.05, 0.08, 0.12, 0.16, 0.22],
		"kb_mult": [1.0, 1.12, 1.45, 1.55, 1.75],
		"evo_dmg_mult": 1.50,
		"evo_cd_mult": 0.85,
		"evo_range_mult": 1.16,
		"level_notes": [
			"初始球棒，攻守均衡，可弹反子弹。",
			"伤害与挥击范围小幅提升，手感更快。",
			"【质变】强力全垒打：击退距离大幅提升，把警察抽飞更远！",
			"挥击更迅猛，范围进一步扩大。",
			"【质变】大满贯：每次挥击附带震荡冲击波，额外扫伤周围目标！",
		],
	},
	{
		"id": "sledgehammer",
		"code": "WP-02",
		"name": "大锤",
		"evolved_name": "拆迁锤",
		"kind": KIND_MELEE,
		"can_parry": false,
		"is_heavy_wall": true,
		"tags": ["拆迁"],
		"desc": "沉重缓慢但扇形极大，打墙与承重柱 ×3 且可砸混凝土，砸地震屏。",
		"evolve_item_id": "demolition_crew",
		"evolve_desc": "化为黄金拆迁锤：每第 3 锤砸出强力地震波，超大范围崩墙掀飞周围警察！",
		"dmg": [3, 4, 5, 6, 8],
		"cd": [0.76, 0.71, 0.66, 0.61, 0.56],
		"range": [2.25, 2.40, 2.58, 2.72, 2.90],
		"arc_deg": [145.0, 152.0, 160.0, 168.0, 178.0],
		"wall_mult": 3.0,
		"crit_chance": [0.05, 0.08, 0.10, 0.14, 0.18],
		"kb_mult": [1.55, 1.65, 1.80, 1.95, 2.15],
		"evo_dmg_mult": 1.45,
		"evo_cd_mult": 0.88,
		"evo_range_mult": 1.15,
		"level_notes": [
			"扇形大，打墙 ×3，重击震屏。",
			"锤击伤害提高，起手略微加快。",
			"【质变】地裂重砸：每次挥锤向前撕裂出一道 3.8m 地面裂缝造成额外伤害！",
			"范围更广，伤害进一步提升。",
			"【质变】重锤破甲：打墙倍率升至 ×4，并可直接砸碎防暴盾格挡！",
		],
	},
	{
		"id": "chainsaw",
		"code": "WP-03",
		"name": "电锯",
		"evolved_name": "电锯人",
		"kind": KIND_MELEE,
		"can_parry": false,
		"is_heavy_wall": true,
		"tags": ["拆迁", "剑"],
		"desc": "按住左键持续高速锯削，锯墙板飞快、火星四溅，伴随轰鸣嗡嗡声。",
		"evolve_item_id": "greedy_speed",
		"evolve_desc": "化为金色电锯人形态：冲撞变为全程高速锯削碾压，平时锯削范围与伤害暴增！",
		"dmg": [1, 2, 2, 3, 4],
		"cd": [0.11, 0.10, 0.09, 0.08, 0.07],
		"range": [1.55, 1.66, 1.78, 1.90, 2.05],
		"arc_deg": [92.0, 98.0, 106.0, 114.0, 124.0],
		"wall_mult": 2.6,
		"crit_chance": [0.06, 0.08, 0.12, 0.16, 0.20],
		"kb_mult": [0.35, 0.35, 0.38, 0.40, 0.45],
		"evo_dmg_mult": 1.50,
		"evo_cd_mult": 0.82,
		"evo_range_mult": 1.22,
		"level_notes": [
			"贴身持续高频锯削，拆墙飞快。",
			"转速加快，锯削范围略增。",
			"【质变】涡轮锯链：持续按住锯削时越转越快（攻速最高 +40%）！",
			"锯齿更深，范围与转速继续提高。",
			"【质变】伐木狂锯：可破防暴盾，命中警察附带撕裂流血！",
		],
	},
	{
		"id": "katana",
		"code": "WP-04",
		"name": "武士刀",
		"evolved_name": "村雨",
		"kind": KIND_MELEE,
		"can_parry": true,
		"is_heavy_wall": false,
		"tags": ["剑"],
		"desc": "出刀极快、暴击率高，划出冷白刀光弧线，能弹反子弹。",
		"evolve_item_id": "eye_for_eye",
		"evolve_desc": "化为名刀村雨：每次挥刀向前斩出高速穿透剑气，劈开沿途警察与建筑！",
		"dmg": [2, 2, 3, 4, 5],
		"cd": [0.22, 0.20, 0.18, 0.17, 0.15],
		"range": [1.95, 2.08, 2.22, 2.36, 2.52],
		"arc_deg": [122.0, 128.0, 136.0, 144.0, 152.0],
		"wall_mult": 1.0,
		"crit_chance": [0.28, 0.34, 0.42, 0.48, 0.56],
		"kb_mult": [0.95, 1.0, 1.08, 1.15, 1.25],
		"evo_dmg_mult": 1.38,
		"evo_cd_mult": 0.88,
		"evo_range_mult": 1.14,
		"level_notes": [
			"极速出刀与高暴击，白色刀光可弹反。",
			"攻速更快，暴击率升至 34%。",
			"【质变】居合二段：暴击率升至 42%，暴击时留下斩痕造成额外追击伤害！",
			"刀光更长，攻速与伤害提升。",
			"【质变】燕返连斩：每次挥刀瞬间斩出双道交叉刀光，伤害提升至 ×1.35！",
		],
	},
	{
		"id": "flail",
		"code": "WP-05",
		"name": "链枷",
		"evolved_name": "流星锤",
		"kind": KIND_MELEE,
		"can_parry": false,
		"is_heavy_wall": false,
		"tags": ["功夫"],
		"desc": "在身边甩出一整圈 360° 环形重击，连续挥动越甩越快（最高 ×2）。",
		"evolve_item_id": "spring_boots",
		"evolve_desc": "化为黄金流星锤：甩圈时自动抛出锁链勾住 6.8m 内警察拽回身边砸晕！",
		"dmg": [2, 3, 3, 4, 5],
		"cd": [0.46, 0.43, 0.40, 0.37, 0.34],
		"range": [2.05, 2.20, 2.45, 2.62, 2.82],
		"arc_deg": [360.0, 360.0, 360.0, 360.0, 360.0],
		"wall_mult": 1.4,
		"crit_chance": [0.08, 0.10, 0.14, 0.18, 0.22],
		"kb_mult": [1.30, 1.40, 1.55, 1.65, 1.80],
		"evo_dmg_mult": 1.40,
		"evo_cd_mult": 0.86,
		"evo_range_mult": 1.15,
		"level_notes": [
			"360° 环形攻击，连续挥动越转越快。",
			"铁球伤害提升，甩动起速更快。",
			"【质变】加长铁链：360° 甩击半径大幅跃升，横扫整群警察！",
			"持续加速更容易叠满，伤害提高。",
			"【质变】旋风链枷：满速挥甩掀起环形气浪，对周围再追加一击！",
		],
	},
	{
		"id": "pan",
		"code": "WP-06",
		"name": "平底锅",
		"evolved_name": "神锅",
		"kind": KIND_MELEE,
		"can_parry": true,
		"is_heavy_wall": false,
		"tags": ["弹反", "功夫"],
		"desc": "伤害偏低但弹反判定范围 ×2，砸中人清脆一声“铛！”。",
		"evolve_item_id": "cicada_shell",
		"evolve_desc": "化为黄金神锅：完美弹反时锅身发光获得 1 层挡伤神锅护盾，下次挨打免疫扣血！",
		"dmg": [1, 2, 2, 3, 4],
		"cd": [0.30, 0.28, 0.26, 0.24, 0.22],
		"range": [1.68, 1.78, 1.92, 2.04, 2.18],
		"arc_deg": [132.0, 140.0, 150.0, 160.0, 172.0],
		"wall_mult": 0.8,
		"crit_chance": [0.10, 0.12, 0.16, 0.20, 0.25],
		"kb_mult": [1.20, 1.32, 1.55, 1.68, 1.85],
		"evo_dmg_mult": 1.45,
		"evo_cd_mult": 0.85,
		"evo_range_mult": 1.15,
		"level_notes": [
			"超大弹反判定范围，打人“铛”一声。",
			"攻速更快，挥锅扇形更宽。",
			"【质变】铁锅颠勺：砸中警察眩晕延长至 2.2 秒，且击飞更远！",
			"挥锅更利落，范围扩大。",
			"【质变】暴击锅盖：完美弹反判定距离翻倍，弹反子弹附带额外威力！",
		],
	},
	{
		"id": "nailgun",
		"code": "WP-07",
		"name": "钉枪",
		"evolved_name": "霰钉",
		"kind": KIND_AUTO,
		"can_parry": false,
		"is_heavy_wall": false,
		"tags": ["剑", "爆破"],
		"desc": "自动朝鼠标方向高速连射钢钉，打中警察有几率把人钉在墙上 1 秒。",
		"evolve_item_id": "shrapnel_glass",
		"evolve_desc": "化为黄金霰钉：钢钉打中墙板或物件后向四周散射 4 枚金钉，疯狂跳弹扫射！",
		"dmg": [1, 2, 2, 3, 4],
		"cd": [0.24, 0.21, 0.19, 0.17, 0.15],
		"range": [14.0, 15.0, 16.0, 17.0, 18.5],
		"arc_deg": [8.0, 8.0, 10.0, 10.0, 12.0],
		"wall_mult": 0.9,
		"crit_chance": [0.10, 0.14, 0.18, 0.22, 0.28],
		"kb_mult": [0.55, 0.60, 0.65, 0.70, 0.75],
		"evo_dmg_mult": 1.35,
		"evo_cd_mult": 0.85,
		"evo_range_mult": 1.15,
		"level_notes": [
			"自动连射钢钉，概率把警察钉在墙上。",
			"射速加快，钉墙几率提升。",
			"【质变】双管连钉：每次自动开火同时射出 2 枚并行钢钉！",
			"射速与射程进一步增强。",
			"【质变】穿甲钢钉：钢钉可穿透 1 名警察，钉墙时间增至 1.5 秒！",
		],
	},
	{
		"id": "shotgun",
		"code": "WP-08",
		"name": "霰弹枪",
		"evolved_name": "一发入魂",
		"kind": KIND_AUTO,
		"can_parry": false,
		"is_heavy_wall": false,
		"tags": ["爆破"],
		"desc": "自动朝鼠标近距离轰出 6 发扇形弹丸，把警察轰退极远。",
		"evolve_item_id": "dash_detonate",
		"evolve_desc": "化为黄金一发入魂：每第 5 次射击轰出一发高爆独头弹，命中原地爆炸！",
		"dmg": [1, 2, 2, 3, 4],
		"cd": [1.18, 1.08, 0.98, 0.90, 0.82],
		"range": [7.5, 8.0, 8.6, 9.2, 10.0],
		"arc_deg": [42.0, 44.0, 46.0, 48.0, 50.0],
		"wall_mult": 1.2,
		"crit_chance": [0.08, 0.10, 0.14, 0.18, 0.22],
		"kb_mult": [2.20, 2.35, 2.55, 2.75, 3.00],
		"evo_dmg_mult": 1.35,
		"evo_cd_mult": 0.88,
		"evo_range_mult": 1.14,
		"level_notes": [
			"自动 6 发扇形霰弹，击退力惊人。",
			"装填更快，击退更猛。",
			"【质变】大口径鹿弹：单发弹丸增至 8 发，近身爆发拉满！",
			"射程更远，射速提升。",
			"【质变】破盾重喷：强力冲击可震开防暴盾正面格挡！",
		],
	},
	{
		"id": "rocket",
		"code": "WP-09",
		"name": "火箭筒",
		"evolved_name": "烟花筒",
		"kind": KIND_AUTO,
		"can_parry": false,
		"is_heavy_wall": true,
		"tags": ["爆破", "拆迁"],
		"desc": "自动缓慢发射重型火箭弹，撞物剧烈爆炸，专炸墙板、车辆与 Boss。",
		"evolve_item_id": "cluster_bomb",
		"evolve_desc": "化为喜庆烟花筒：火箭命中爆裂成 6 发彩色烟花小火箭四散连爆！",
		"dmg": [6, 8, 10, 12, 15],
		"cd": [2.90, 2.65, 2.40, 2.18, 1.95],
		"range": [20.0, 21.5, 23.0, 24.5, 26.0],
		"arc_deg": [6.0, 6.0, 6.0, 6.0, 6.0],
		"wall_mult": 3.0,
		"crit_chance": [0.05, 0.08, 0.10, 0.14, 0.18],
		"kb_mult": [2.0, 2.1, 2.3, 2.4, 2.6],
		"evo_dmg_mult": 1.35,
		"evo_cd_mult": 0.88,
		"evo_range_mult": 1.12,
		"level_notes": [
			"缓慢发射高爆火箭，炸墙炸车复用大爆炸。",
			"装填缩短，直击威力上升。",
			"【质变】高爆弹头：爆炸半径 +25%，火箭飞行更快！",
			"射速继续提升，破坏力增强。",
			"【质变】串联穿甲弹：直击装甲车/车体附加高额穿甲伤！",
		],
	},
	{
		"id": "flamethrower",
		"code": "WP-10",
		"name": "喷火器",
		"evolved_name": "烤全街",
		"kind": KIND_AUTO,
		"can_parry": false,
		"is_heavy_wall": false,
		"tags": ["火"],
		"desc": "自动朝鼠标前方持续喷出锥形烈焰，点燃家具与警察，着火家具互相传火。",
		"evolve_item_id": "blast_dividend",
		"evolve_desc": "化为黄金烤全街：被烧毁的家具与烧倒的警察掉落双倍钱，传火范围大增！",
		"dmg": [1, 2, 2, 3, 4],
		"cd": [0.22, 0.20, 0.18, 0.16, 0.14],
		"range": [4.5, 4.9, 5.5, 5.9, 6.5],
		"arc_deg": [52.0, 56.0, 64.0, 68.0, 76.0],
		"wall_mult": 0.6,
		"crit_chance": [0.0, 0.0, 0.05, 0.08, 0.12],
		"kb_mult": [0.25, 0.25, 0.28, 0.30, 0.32],
		"evo_dmg_mult": 1.40,
		"evo_cd_mult": 0.88,
		"evo_range_mult": 1.18,
		"level_notes": [
			"前方持续喷火，点燃家具并自动传火。",
			"喷火射程更长，频率更快。",
			"【质变】高压助燃：火焰锥明显加宽加长，燃烧跳伤翻倍！",
			"火焰喷射更密，火势蔓延更快。",
			"【质变】凝固汽油：烈焰可炙烤墙板，烧倒的警察炸火传染周围！",
		],
	},
	{
		"id": "chair",
		"code": "WP-11",
		"name": "回旋椅子",
		"evolved_name": "追踪飞椅",
		"kind": KIND_AUTO,
		"can_parry": false,
		"is_heavy_wall": false,
		"tags": ["功夫"],
		"desc": "自动扔出一把高速旋转的椅子飞出再飞回来，去程回程沿路撞人砸家具。",
		"evolve_item_id": "magnet",
		"evolve_desc": "化为黄金追踪飞椅：飞椅自动拐弯索敌最近的警察，连续弹撞最多 4 人再返航！",
		"dmg": [2, 3, 4, 5, 6],
		"cd": [1.38, 1.26, 1.15, 1.04, 0.94],
		"range": [8.0, 8.8, 9.6, 10.4, 11.4],
		"arc_deg": [24.0, 24.0, 28.0, 28.0, 32.0],
		"wall_mult": 1.3,
		"crit_chance": [0.10, 0.14, 0.18, 0.22, 0.28],
		"kb_mult": [1.35, 1.45, 1.65, 1.75, 1.90],
		"evo_dmg_mult": 1.40,
		"evo_cd_mult": 0.88,
		"evo_range_mult": 1.15,
		"level_notes": [
			"扔出旋转回旋椅，去回两段沿路砸人。",
			"飞行更远，冷却缩短，伤害提高。",
			"【质变】重型折凳：椅子体积变大，撞击警察附带强力击飞与长眩晕！",
			"冷却更短，伤害进一步增加。",
			"【质变】双椅连环：每次自动同时甩出两把交叉回旋椅！",
		],
	},
	{
		"id": "fish",
		"code": "WP-12",
		"name": "咸鱼",
		"evolved_name": "咸鱼翻身",
		"kind": KIND_MELEE,
		"can_parry": true,
		"is_heavy_wall": false,
		"tags": ["功夫", "搞笑"],
		"desc": "抡起大咸鱼拍人，平时 2～6 伤害（每升 1 级上下限各 +1），有 5% 概率打出 100 伤暴击咸鱼，可弹反。",
		"evolve_item_id": "cash_shredder",
		"evolve_desc": "化为黄金咸鱼翻身：每累计打中 100 下必出一次秒杀（无视血量直接拍碎）！",
		"dmg": [1, 1, 1, 1, 1],
		"cd": [0.32, 0.29, 0.26, 0.24, 0.21],
		"range": [1.72, 1.84, 1.98, 2.12, 2.28],
		"arc_deg": [116.0, 124.0, 132.0, 140.0, 152.0],
		"wall_mult": 1.0,
		"crit_chance": [0.10, 0.14, 0.18, 0.22, 0.28],
		"kb_mult": [1.15, 1.25, 1.40, 1.50, 1.68],
		"evo_dmg_mult": 1.25,
		"evo_cd_mult": 0.86,
		"evo_range_mult": 1.18,
		"level_notes": [
			"平时 2～6 伤害，5% 概率打出 100 伤暴击咸鱼！",
			"伤害升至 3～7，挥鱼速度加快、鱼身略微变长。",
			"【质变】腌制入味：伤害升至 4～8，且掷两次取更高值！",
			"伤害升至 5～9，攻速与挥击扇形继续提升。",
			"【质变】深海巨鱼：伤害升至 6～10，暴击咸鱼震撼全屏！",
		],
	},
	{
		"id": "robot",
		"code": "WP-13",
		"name": "扫地机器人",
		"evolved_name": "扫地僧",
		"kind": KIND_AUTO,
		"can_parry": false,
		"is_heavy_wall": false,
		"tags": ["跟班", "拆迁"],
		"desc": "放出一台扫地机器人，自己找人撞、自己撞家具，撞完再找下一个。",
		"evolve_item_id": "opener",
		"evolve_desc": "化为扫地僧：跑得更快，每撞 4 下原地使出扫地神功，扫翻身边一圈人！",
		"dmg": [3, 4, 5, 6, 8],
		"cd": [0.90, 0.82, 0.74, 0.67, 0.60],
		"range": [8.00, 8.60, 9.20, 9.80, 10.50],
		"arc_deg": [360.00, 360.00, 360.00, 360.00, 360.00],
		"wall_mult": 2.0,
		"crit_chance": [0.05, 0.08, 0.10, 0.14, 0.18],
		"kb_mult": [1.10, 1.20, 1.35, 1.45, 1.60],
		"evo_dmg_mult": 1.45,
		"evo_cd_mult": 0.85,
		"evo_range_mult": 1.15,
		"level_notes": [
			"自己跑、自己撞，撞到什么砸什么。",
			"跑得更快，撞得更疼。",
			"【质变】大功率电机：撞人附带 0.8 秒眩晕，还能撞穿墙板！",
			"找人的范围更大。",
			"【质变】边刷全开：每次撞击连旁边的人一起扫到！",
		],
	},
	{
		"id": "banana",
		"code": "WP-14",
		"name": "香蕉皮",
		"evolved_name": "连环香蕉",
		"kind": KIND_AUTO,
		"can_parry": false,
		"is_heavy_wall": false,
		"tags": ["陷阱", "搞笑"],
		"desc": "往敌人脚下扔香蕉皮，踩到的人滑出去老远，躺地上起不来。",
		"evolve_item_id": "knee_pads",
		"evolve_desc": "化为连环香蕉：滑倒的人停下时脚边又多出一块香蕉皮，一个接一个地滑！",
		"dmg": [4, 5, 6, 8, 10],
		"cd": [2.40, 2.20, 2.00, 1.82, 1.65],
		"range": [8.00, 8.50, 9.00, 9.50, 10.00],
		"arc_deg": [360.00, 360.00, 360.00, 360.00, 360.00],
		"wall_mult": 1.0,
		"crit_chance": [0.05, 0.08, 0.10, 0.14, 0.18],
		"kb_mult": [1.60, 1.80, 2.00, 2.20, 2.40],
		"evo_dmg_mult": 1.4,
		"evo_cd_mult": 0.85,
		"evo_range_mult": 1.1,
		"level_notes": [
			"在敌人来的路上放香蕉皮，踩到就滑倒。",
			"扔得更勤，滑得更远。",
			"【质变】熟透了：滑倒后眩晕延长到 2 秒，躺着挨打更疼！",
			"扔得更勤，伤害提高。",
			"【质变】整把香蕉：每次多扔一块！",
		],
	},
	{
		"id": "speaker",
		"code": "WP-15",
		"name": "广场舞音响",
		"evolved_name": "动次打次",
		"kind": KIND_AUTO,
		"can_parry": false,
		"is_heavy_wall": false,
		"tags": ["节拍", "搞笑"],
		"desc": "跟着鼓点一圈一圈往外震，第 4 拍是重拍。",
		"evolve_item_id": "siren_jammer",
		"evolve_desc": "化为动次打次：每第 2 拍就是重拍，而且范围再大一圈！",
		"dmg": [1, 2, 2, 3, 4],
		"cd": [0.62, 0.58, 0.54, 0.50, 0.46],
		"range": [2.60, 2.80, 3.10, 3.40, 3.70],
		"arc_deg": [360.00, 360.00, 360.00, 360.00, 360.00],
		"wall_mult": 1.0,
		"crit_chance": [0.05, 0.08, 0.10, 0.14, 0.18],
		"kb_mult": [0.40, 0.40, 0.45, 0.50, 0.55],
		"evo_dmg_mult": 1.4,
		"evo_cd_mult": 0.92,
		"evo_range_mult": 1.2,
		"level_notes": [
			"身边一圈圈地震，第 4 拍是重拍。",
			"节奏更快，震得更远。",
			"【质变】低音炮：重拍把人震飞，还能震裂墙板！",
			"范围更大，伤害提高。",
			"【质变】双声道：重拍会再响一次回声！",
		],
	},
	{
		"id": "swatter",
		"code": "WP-16",
		"name": "电蚊拍",
		"evolved_name": "电母",
		"kind": KIND_AUTO,
		"can_parry": false,
		"is_heavy_wall": false,
		"tags": ["电", "弹反"],
		"desc": "自动拍最近的人，电会在人堆里接着跳 3 个。人越多越划算。",
		"evolve_item_id": "red_bull",
		"evolve_desc": "化为电母：每次同时劈 3 个人，每一道都从天上劈下来再往旁边跳！",
		"dmg": [3, 4, 5, 6, 8],
		"cd": [1.25, 1.15, 1.05, 0.95, 0.86],
		"range": [6.50, 7.00, 7.50, 8.00, 8.60],
		"arc_deg": [360.00, 360.00, 360.00, 360.00, 360.00],
		"wall_mult": 0.8,
		"crit_chance": [0.05, 0.08, 0.10, 0.14, 0.18],
		"kb_mult": [0.40, 0.40, 0.45, 0.50, 0.55],
		"evo_dmg_mult": 1.35,
		"evo_cd_mult": 0.86,
		"evo_range_mult": 1.12,
		"level_notes": [
			"电一个，再跳 3 个。",
			"出手更快，够得更远。",
			"【质变】加了电池：多跳 2 个，跳得也更远！",
			"伤害提高，出手更快。",
			"【质变】高压：电到的人头顶冒烟，短暂动不了！",
		],
	},
	{
		"id": "trash_ball",
		"code": "WP-17",
		"name": "垃圾球",
		"evolved_name": "垃圾星",
		"kind": KIND_AUTO,
		"can_parry": false,
		"is_heavy_wall": false,
		"tags": ["滚", "拆迁"],
		"desc": "推着球滚，碎渣粘上去越滚越大，能撞穿墙。",
		"evolve_item_id": "protein",
		"evolve_desc": "化为垃圾星：自带引力，把周围的人往球上吸，粘东西也快一大截！",
		"dmg": [4, 5, 6, 8, 10],
		"cd": [0.95, 0.88, 0.80, 0.74, 0.68],
		"range": [7.00, 7.50, 8.00, 8.50, 9.00],
		"arc_deg": [360.00, 360.00, 360.00, 360.00, 360.00],
		"wall_mult": 2.0,
		"crit_chance": [0.05, 0.08, 0.10, 0.14, 0.18],
		"kb_mult": [1.00, 1.10, 1.25, 1.40, 1.55],
		"evo_dmg_mult": 1.4,
		"evo_cd_mult": 0.9,
		"evo_range_mult": 1.1,
		"level_notes": [
			"推着球滚，砸碎的东西会粘上去。",
			"滚得更疼，粘得更快。",
			"【质变】实心的：滚大以后碾到人眩晕 0.9 秒，推得也更快！",
			"伤害提高，把人撞得更远。",
			"【质变】铁皮外壳：球能挡子弹，挡下来的也粘上去！",
		],
	},
	{
		"id": "laser_pen",
		"code": "WP-18",
		"name": "逗猫激光笔",
		"evolved_name": "猫眼激光",
		"kind": KIND_AUTO,
		"can_parry": false,
		"is_heavy_wall": false,
		"tags": ["指挥", "搞笑"],
		"desc": "鼠标指哪，猫就扑哪，Boss 也敢挂着挠。",
		"evolve_item_id": "ammo_pouch",
		"evolve_desc": "化为猫眼激光：再多一只猫，激光本身也变烫，扫到谁烫谁！",
		"dmg": [3, 4, 5, 6, 8],
		"cd": [0.85, 0.78, 0.72, 0.66, 0.60],
		"range": [8.00, 8.50, 9.00, 9.50, 10.00],
		"arc_deg": [360.00, 360.00, 360.00, 360.00, 360.00],
		"wall_mult": 1.0,
		"crit_chance": [0.05, 0.08, 0.10, 0.14, 0.18],
		"kb_mult": [0.50, 0.55, 0.60, 0.65, 0.70],
		"evo_dmg_mult": 1.35,
		"evo_cd_mult": 0.9,
		"evo_range_mult": 1.15,
		"level_notes": [
			"两只猫跟着红点跑，见人就扑。",
			"猫更凶，红点够得更远。",
			"【质变】再来一只猫，扑到的人还会僵一下！",
			"伤害提高，扑得更勤。",
			"【质变】抓花脸：每次扑中再多挠两下！",
		],
	},
	{
		"id": "vacuum",
		"code": "WP-19",
		"name": "吸尘器",
		"evolved_name": "黑洞吸尘器",
		"kind": KIND_AUTO,
		"can_parry": false,
		"is_heavy_wall": false,
		"tags": ["吞吐", "弹反"],
		"desc": "把身前的子弹和灰吸进来，满了一口喷出去。",
		"evolve_item_id": "magnet",
		"evolve_desc": "化为黑洞吸尘器：前后左右一起吸，喷出去的灰球落地变成小黑洞！",
		"dmg": [1, 2, 2, 3, 4],
		"cd": [0.42, 0.40, 0.38, 0.36, 0.34],
		"range": [4.20, 4.50, 4.80, 5.10, 5.40],
		"arc_deg": [360.00, 360.00, 360.00, 360.00, 360.00],
		"wall_mult": 1.5,
		"crit_chance": [0.05, 0.08, 0.10, 0.14, 0.18],
		"kb_mult": [1.00, 1.10, 1.20, 1.30, 1.40],
		"evo_dmg_mult": 1.4,
		"evo_cd_mult": 0.92,
		"evo_range_mult": 1.15,
		"level_notes": [
			"身前的子弹吸进来，满了喷出去。",
			"吸得更远，喷得更疼。",
			"【质变】压缩尘袋：喷出去的灰球会炸开一圈！",
			"吸得更快，伤害提高。",
			"【质变】双尘袋：每次喷完马上再补一口！",
		],
	},
	{
		"id": "plunger",
		"code": "WP-20",
		"name": "马桶搋",
		"evolved_name": "夺命连环搋",
		"kind": KIND_AUTO,
		"can_parry": false,
		"is_heavy_wall": false,
		"tags": ["拉扯", "搞笑"],
		"desc": "射出去粘住再拽回来，粘在墙上就拽下整面墙。",
		"evolve_item_id": "spring_boots",
		"evolve_desc": "化为夺命连环搋：一次射三根，拽完一个接着弹向下一个！",
		"dmg": [6, 8, 10, 13, 16],
		"cd": [2.10, 1.95, 1.80, 1.65, 1.50],
		"range": [8.00, 8.60, 9.20, 9.80, 10.50],
		"arc_deg": [360.00, 360.00, 360.00, 360.00, 360.00],
		"wall_mult": 2.0,
		"crit_chance": [0.05, 0.08, 0.10, 0.14, 0.18],
		"kb_mult": [1.00, 1.10, 1.20, 1.30, 1.40],
		"evo_dmg_mult": 1.35,
		"evo_cd_mult": 0.88,
		"evo_range_mult": 1.1,
		"level_notes": [
			"粘人拽人，粘墙拆墙。粘住 Boss 时，冲刺能顺着绳子飞过去踹。",
			"射得更勤，拽得更疼。",
			"【质变】换成钢索：拽到跟前多挨一半伤害，眩晕 1.2 秒！",
			"伤害提高，射得更远。",
			"【质变】两只手：每次射两根！",
		],
	},

]


static func get_all() -> Array:
	return ALL_WEAPONS


static func get_def(weapon_id: String) -> Dictionary:
	for entry_v: Variant in ALL_WEAPONS:
		if entry_v is Dictionary:
			var entry: Dictionary = entry_v as Dictionary
			if String(entry["id"]) == weapon_id:
				return entry
	return {}


## 武器属于哪一类；单独一把的，类型就是它自己
static func get_type(weapon_id: String) -> String:
	for t: String in TYPES:
		if ((TYPES[t] as Dictionary)["forms"] as Array).has(weapon_id):
			return t
	return weapon_id


static func get_type_name(weapon_id: String) -> String:
	var t: String = get_type(weapon_id)
	return String((TYPES[t] as Dictionary)["name"]) if TYPES.has(t) else String(TYPE_NAMES.get(weapon_id, ""))


static func get_forms(weapon_id: String) -> Array:
	var t: String = get_type(weapon_id)
	return (TYPES[t] as Dictionary)["forms"] as Array if TYPES.has(t) else [weapon_id]


## 这一类拿到手时的样子（分支武器不会直接出现在新武器里）
static func get_base_form(weapon_id: String) -> String:
	return String(get_forms(weapon_id)[0])


static func get_weapon_name(weapon_id: String) -> String:
	var def: Dictionary = get_def(weapon_id)
	return String(def.get("name", weapon_id))


static func get_display_name(weapon_id: String, evolved: bool) -> String:
	var def: Dictionary = get_def(weapon_id)
	if evolved:
		return String(def.get("evolved_name", def.get("name", weapon_id)))
	return String(def.get("name", weapon_id))


static func is_melee(weapon_id: String) -> bool:
	var def: Dictionary = get_def(weapon_id)
	return int(def.get("kind", KIND_MELEE)) == KIND_MELEE


static func is_auto(weapon_id: String) -> bool:
	var def: Dictionary = get_def(weapon_id)
	return int(def.get("kind", KIND_MELEE)) == KIND_AUTO


static func can_parry(weapon_id: String) -> bool:
	var def: Dictionary = get_def(weapon_id)
	return bool(def.get("can_parry", false))


static func get_evolve_item_id(weapon_id: String) -> String:
	var def: Dictionary = get_def(weapon_id)
	return String(def.get("evolve_item_id", ""))


static func get_evolve_dodge_branch(weapon_id: String) -> String:
	var def: Dictionary = get_def(weapon_id)
	return String(def.get("evolve_dodge_branch", ""))


static func get_evolve_dodge_min(weapon_id: String) -> int:
	var def: Dictionary = get_def(weapon_id)
	return int(def.get("evolve_dodge_min", 0))


static func get_evolve_requirement_text(weapon_id: String) -> String:
	var req_branch: String = get_evolve_dodge_branch(weapon_id)
	var req_min: int = get_evolve_dodge_min(weapon_id)
	if not req_branch.is_empty() and req_min > 0:
		if req_branch == "any":
			return "冲法 Lv.%d" % req_min
		return "%s Lv.%d" % [DodgeTreeDefs.get_branch_name(req_branch), req_min]
	var req_item: String = get_evolve_item_id(weapon_id)
	if not req_item.is_empty():
		return ItemDefs.get_item_name(req_item)
	return ""


static func get_level_stats(weapon_id: String, level: int, evolved: bool) -> Dictionary:
	var def: Dictionary = get_def(weapon_id)
	if def.is_empty():
		return {
			"damage": 1,
			"cooldown": 0.30,
			"range": 1.7,
			"arc_deg": 110.0,
			"wall_mult": 1.0,
			"crit_chance": 0.05,
			"kb_mult": 1.0,
			"is_heavy_wall": false,
		}
	var idx: int = clampi(level - 1, 0, 4)
	var dmg_arr: Array = def["dmg"] as Array
	var cd_arr: Array = def["cd"] as Array
	var rng_arr: Array = def["range"] as Array
	var arc_arr: Array = def["arc_deg"] as Array
	var crit_arr: Array = def["crit_chance"] as Array
	var kb_arr: Array = def["kb_mult"] as Array

	var base_dmg: float = float(dmg_arr[idx])
	var cd: float = float(cd_arr[idx])
	var rng: float = float(rng_arr[idx])
	var arc: float = float(arc_arr[idx])
	var crit: float = float(crit_arr[idx])
	var kb: float = float(kb_arr[idx])
	var w_mult: float = float(def.get("wall_mult", 1.0))
	if weapon_id == "sledgehammer" and level >= 5:
		w_mult = 4.0

	if evolved:
		base_dmg *= float(def.get("evo_dmg_mult", 1.4))
		cd *= float(def.get("evo_cd_mult", 0.85))
		rng *= float(def.get("evo_range_mult", 1.15))
		crit = minf(0.85, crit + 0.12)
		kb *= 1.18

	return {
		"damage": maxi(1, int(roundf(base_dmg))),
		"cooldown": maxf(0.05, cd),
		"range": rng,
		"arc_deg": arc,
		"wall_mult": w_mult,
		"crit_chance": crit,
		"kb_mult": kb,
		"is_heavy_wall": bool(def.get("is_heavy_wall", false)) or evolved,
	}


static func get_upgrade_desc(weapon_id: String, next_level: int) -> String:
	var def: Dictionary = get_def(weapon_id)
	if def.is_empty():
		return "武器全面强化。"
	var prev_lv: int = clampi(next_level - 1, 1, 5)
	var cur_lv: int = clampi(next_level, 1, 5)
	var s0: Dictionary = get_level_stats(weapon_id, prev_lv, false)
	var s1: Dictionary = get_level_stats(weapon_id, cur_lv, false)
	var notes: Array = def.get("level_notes", []) as Array
	var note_txt: String = String(notes[cur_lv - 1]) if cur_lv - 1 < notes.size() else ""

	var parts: Array[String] = []
	if weapon_id != "fish" and int(s1["damage"]) > int(s0["damage"]):
		parts.append("伤害 %d→%d" % [int(s0["damage"]), int(s1["damage"])])
	if float(s1["cooldown"]) < float(s0["cooldown"]) - 0.005:
		parts.append("冷却 %.2fs→%.2fs" % [float(s0["cooldown"]), float(s1["cooldown"])])
	if float(s1["range"]) > float(s0["range"]) + 0.03:
		parts.append("范围 %.1fm→%.1fm" % [float(s0["range"]), float(s1["range"])])
	var stat_line: String = "  |  ".join(parts)
	if stat_line.is_empty():
		return note_txt
	return "%s\n%s" % [stat_line, note_txt]


static func get_weapon_accent_color(weapon_id: String, evolved: bool) -> Color:
	if evolved:
		return _PAL.WEAPON_EVOLVED_GOLD
	match weapon_id:
		"robot":
			return Color(0.55, 0.78, 0.86)
		"banana":
			return Color(1.0, 0.84, 0.22)
		"speaker":
			return Color(0.95, 0.36, 0.44)
		"swatter":
			return Color(0.58, 0.84, 1.0)
		"trash_ball":
			return Color(0.78, 0.66, 0.5)
		"laser_pen":
			return Color(1.0, 0.42, 0.38)
		"vacuum":
			return Color(0.84, 0.88, 1.0)
		"plunger":
			return Color(1.0, 0.56, 0.46)
		"bat":
			return _PAL.BAT
		"sledgehammer":
			return _PAL.WEAPON_SLEDGE_HEAD
		"chainsaw":
			return _PAL.WEAPON_CHAINSAW_BODY
		"katana":
			return _PAL.WEAPON_KATANA_BLADE
		"flail":
			return _PAL.WEAPON_FLAIL_IRON
		"pan":
			return _PAL.WEAPON_PAN_IRON
		"nailgun":
			return _PAL.WEAPON_NAILGUN_BODY
		"shotgun":
			return _PAL.WEAPON_SHOTGUN_STEEL
		"rocket":
			return _PAL.WEAPON_ROCKET_TUBE
		"flamethrower":
			return _PAL.WEAPON_FLAME_TANK
		"chair":
			return _PAL.WEAPON_CHAIR_WOOD
		"fish":
			return _PAL.WEAPON_FISH_BODY
	return _PAL.UI_TEXT


static func draw_weapon_icon(ci: CanvasItem, weapon_id: String, rect: Rect2, evolved: bool = false) -> void:
	# 统一 2D 矢量武器图标绘制（用于 HUD 武器格、升级卡片、漂浮自动武器图标）
	var c: Vector2 = rect.position + rect.size * 0.5
	var s: float = minf(rect.size.x, rect.size.y) * 0.44
	var ow: float = maxf(1.8, s * 0.11)
	var gold: Color = _PAL.WEAPON_EVOLVED_GOLD
	var glow: Color = _PAL.WEAPON_EVOLVED_GLOW
	var out_col: Color = _PAL.OUTLINE

	if evolved:
		ci.draw_circle(c, s * 0.96, Color(gold.r, gold.g, gold.b, 0.22))

	match weapon_id:
		"robot", "banana", "speaker", "swatter", "trash_ball", "laser_pen", "vacuum", "plunger":
			# 新武器没有矢量图标，直接用贴图
			var tex: Texture2D = load("res://ui/kit/weapons/%s%s.png" % [weapon_id, "_evo" if evolved else ""]) as Texture2D
			if tex != null:
				var side: float = minf(rect.size.x, rect.size.y)
				ci.draw_texture_rect(tex, Rect2(c - Vector2(side, side) * 0.5, Vector2(side, side)), false)
		"bat":
			var body_col: Color = gold if evolved else _PAL.BAT
			var pts := PackedVector2Array([
				c + Vector2(-s * 0.72, s * 0.68),
				c + Vector2(-s * 0.56, s * 0.80),
				c + Vector2(s * 0.82, -s * 0.54),
				c + Vector2(s * 0.54, -s * 0.82),
			])
			ci.draw_colored_polygon(pts, body_col)
			_draw_closed(ci, pts, out_col, ow)
			if evolved:
				# 钉刺狼牙棒尖刺
				for k: int in range(3):
					var t: float = 0.42 + float(k) * 0.22
					var p0: Vector2 = (c + Vector2(-s * 0.64, s * 0.74)).lerp(c + Vector2(s * 0.68, -s * 0.68), t)
					ci.draw_line(p0 + Vector2(-s * 0.22, -s * 0.22), p0 + Vector2(s * 0.22, s * 0.22), glow, ow * 1.1)

		"sledgehammer":
			var handle_col: Color = _PAL.WOOD_DARK if not evolved else _PAL.WOOD
			var head_col: Color = gold if evolved else _PAL.WEAPON_SLEDGE_HEAD
			ci.draw_line(c + Vector2(-s * 0.72, s * 0.72), c + Vector2(s * 0.34, -s * 0.34), handle_col, s * 0.22)
			var head_pts := PackedVector2Array([
				c + Vector2(-s * 0.08, -s * 0.86),
				c + Vector2(s * 0.44, -s * 0.88),
				c + Vector2(s * 0.88, -s * 0.32),
				c + Vector2(s * 0.42, s * 0.14),
				c + Vector2(-s * 0.18, -s * 0.38),
			])
			ci.draw_colored_polygon(head_pts, head_col)
			_draw_closed(ci, head_pts, out_col, ow)
			if evolved:
				ci.draw_line(c + Vector2(s * 0.10, -s * 0.58), c + Vector2(s * 0.54, -s * 0.20), glow, ow * 1.1)

		"chainsaw":
			var body_col: Color = gold if evolved else _PAL.WEAPON_CHAINSAW_BODY
			var blade_col: Color = glow if evolved else _PAL.WEAPON_CHAINSAW_BLADE
			# 长锯条
			var blade_rect := Rect2(c.x - s * 0.12, c.y - s * 0.26, s * 1.02, s * 0.42)
			ci.draw_rect(blade_rect, blade_col, true)
			ci.draw_rect(blade_rect, out_col, false, ow)
			# 锯齿
			for ti: int in range(5):
				var tx: float = blade_rect.position.x + s * 0.12 + float(ti) * s * 0.19
				ci.draw_line(Vector2(tx, blade_rect.position.y), Vector2(tx + s * 0.06, blade_rect.position.y - s * 0.14), out_col, ow)
				ci.draw_line(Vector2(tx, blade_rect.end.y), Vector2(tx + s * 0.06, blade_rect.end.y + s * 0.14), out_col, ow)
			# 机身
			var body_rect := Rect2(c.x - s * 0.84, c.y - s * 0.42, s * 0.80, s * 0.74)
			ci.draw_rect(body_rect, body_col, true)
			ci.draw_rect(body_rect, out_col, false, ow)

		"katana":
			var blade_col: Color = glow if evolved else _PAL.WEAPON_KATANA_BLADE
			var grip_col: Color = gold if evolved else _PAL.WEAPON_KATANA_GRIP
			var blade_pts := PackedVector2Array([
				c + Vector2(-s * 0.28, s * 0.26),
				c + Vector2(s * 0.86, -s * 0.84),
				c + Vector2(s * 0.64, -s * 0.42),
				c + Vector2(-s * 0.14, s * 0.38),
			])
			ci.draw_colored_polygon(blade_pts, blade_col)
			_draw_closed(ci, blade_pts, out_col, ow * 0.9)
			ci.draw_line(c + Vector2(-s * 0.36, s * 0.12), c + Vector2(-s * 0.06, s * 0.44), gold, ow * 1.4)
			ci.draw_line(c + Vector2(-s * 0.24, s * 0.32), c + Vector2(-s * 0.72, s * 0.78), grip_col, s * 0.20)

		"flail":
			var iron_col: Color = gold if evolved else _PAL.WEAPON_FLAIL_IRON
			ci.draw_line(c + Vector2(-s * 0.74, s * 0.72), c + Vector2(-s * 0.22, s * 0.18), _PAL.WOOD, s * 0.20)
			ci.draw_line(c + Vector2(-s * 0.22, s * 0.18), c + Vector2(s * 0.28, -s * 0.28), _PAL.METAL, ow * 1.3)
			var ball_c: Vector2 = c + Vector2(s * 0.38, -s * 0.36)
			var br: float = s * 0.40
			for si: int in range(6):
				var ang: float = TAU * float(si) / 6.0
				ci.draw_line(ball_c + Vector2(cos(ang), sin(ang)) * br * 0.7, ball_c + Vector2(cos(ang), sin(ang)) * br * 1.42, glow if evolved else _PAL.METAL, ow)
			ci.draw_circle(ball_c, br, iron_col)
			ci.draw_arc(ball_c, br, 0.0, TAU, 16, out_col, ow)

		"pan":
			var pan_col: Color = gold if evolved else _PAL.WEAPON_PAN_IRON
			ci.draw_line(c + Vector2(-s * 0.80, s * 0.78), c + Vector2(-s * 0.18, s * 0.18), out_col, s * 0.24)
			var pan_c: Vector2 = c + Vector2(s * 0.24, -s * 0.22)
			ci.draw_circle(pan_c, s * 0.56, pan_col)
			ci.draw_arc(pan_c, s * 0.40, 0.0, TAU, 16, glow if evolved else _PAL.METAL_DARK, ow * 0.9)
			ci.draw_arc(pan_c, s * 0.56, 0.0, TAU, 18, out_col, ow)

		"nailgun":
			var body_col: Color = gold if evolved else _PAL.WEAPON_NAILGUN_BODY
			var top_rect := Rect2(c.x - s * 0.66, c.y - s * 0.48, s * 1.24, s * 0.48)
			ci.draw_rect(top_rect, body_col, true)
			ci.draw_rect(top_rect, out_col, false, ow)
			var grip_rect := Rect2(c.x - s * 0.52, c.y - s * 0.02, s * 0.34, s * 0.68)
			ci.draw_rect(grip_rect, _PAL.METAL_DARK, true)
			ci.draw_rect(grip_rect, out_col, false, ow)
			ci.draw_line(c + Vector2(s * 0.58, -s * 0.24), c + Vector2(s * 0.94, -s * 0.24), glow if evolved else _PAL.WEAPON_NAIL_STEEL, ow * 1.4)

		"shotgun":
			var steel_col: Color = gold if evolved else _PAL.WEAPON_SHOTGUN_STEEL
			var stock_pts := PackedVector2Array([
				c + Vector2(-s * 0.86, s * 0.46),
				c + Vector2(-s * 0.16, s * 0.06),
				c + Vector2(-s * 0.22, -s * 0.18),
				c + Vector2(-s * 0.82, s * 0.12),
			])
			ci.draw_colored_polygon(stock_pts, _PAL.WOOD)
			_draw_closed(ci, stock_pts, out_col, ow)
			var barrel := Rect2(c.x - s * 0.20, c.y - s * 0.32, s * 1.12, s * 0.34)
			ci.draw_rect(barrel, steel_col, true)
			ci.draw_rect(barrel, out_col, false, ow)
			ci.draw_rect(Rect2(c.x + s * 0.12, c.y + s * 0.02, s * 0.46, s * 0.18), _PAL.WOOD_DARK, true)

		"rocket":
			var tube_col: Color = gold if evolved else _PAL.WEAPON_ROCKET_TUBE
			var head_col: Color = _PAL.WEAPON_FIREWORK_A if evolved else _PAL.WEAPON_ROCKET_WARHEAD
			var tube := Rect2(c.x - s * 0.78, c.y - s * 0.24, s * 1.24, s * 0.48)
			ci.draw_rect(tube, tube_col, true)
			ci.draw_rect(tube, out_col, false, ow)
			var cone := PackedVector2Array([
				c + Vector2(s * 0.46, -s * 0.30),
				c + Vector2(s * 0.94, 0.0),
				c + Vector2(s * 0.46, s * 0.30),
			])
			ci.draw_colored_polygon(cone, head_col)
			_draw_closed(ci, cone, out_col, ow)

		"flamethrower":
			var tank_col: Color = gold if evolved else _PAL.WEAPON_FLAME_TANK
			var tank := Rect2(c.x - s * 0.80, c.y - s * 0.44, s * 0.64, s * 0.86)
			ci.draw_rect(tank, tank_col, true)
			ci.draw_rect(tank, out_col, false, ow)
			var pipe := Rect2(c.x - s * 0.16, c.y - s * 0.18, s * 0.70, s * 0.26)
			ci.draw_rect(pipe, _PAL.METAL_DARK, true)
			ci.draw_rect(pipe, out_col, false, ow)
			var flame := PackedVector2Array([
				c + Vector2(s * 0.54, -s * 0.14),
				c + Vector2(s * 0.96, -s * 0.38),
				c + Vector2(s * 0.86, 0.0),
				c + Vector2(s * 0.94, s * 0.28),
				c + Vector2(s * 0.54, s * 0.10),
			])
			ci.draw_colored_polygon(flame, glow if evolved else _PAL.EXPLOSION_FIRE)

		"chair":
			var wood_col: Color = gold if evolved else _PAL.WEAPON_CHAIR_WOOD
			# 靠背与四条腿
			ci.draw_rect(Rect2(c.x - s * 0.46, c.y - s * 0.78, s * 0.22, s * 0.90), wood_col, true)
			ci.draw_rect(Rect2(c.x - s * 0.46, c.y - s * 0.78, s * 0.22, s * 0.90), out_col, false, ow)
			ci.draw_rect(Rect2(c.x - s * 0.46, c.y - s * 0.04, s * 0.98, s * 0.24), wood_col, true)
			ci.draw_rect(Rect2(c.x - s * 0.46, c.y - s * 0.04, s * 0.98, s * 0.24), out_col, false, ow)
			ci.draw_line(c + Vector2(-s * 0.36, s * 0.20), c + Vector2(-s * 0.42, s * 0.82), wood_col, ow * 1.7)
			ci.draw_line(c + Vector2(s * 0.38, s * 0.20), c + Vector2(s * 0.44, s * 0.82), wood_col, ow * 1.7)

		"fish":
			var fish_col: Color = gold if evolved else _PAL.WEAPON_FISH_BODY
			var belly_col: Color = glow if evolved else _PAL.WEAPON_FISH_BELLY
			var body := PackedVector2Array([
				c + Vector2(s * 0.86, -s * 0.10),
				c + Vector2(s * 0.32, -s * 0.50),
				c + Vector2(-s * 0.34, -s * 0.32),
				c + Vector2(-s * 0.62, 0.0),
				c + Vector2(-s * 0.34, s * 0.34),
				c + Vector2(s * 0.32, s * 0.46),
			])
			ci.draw_colored_polygon(body, fish_col)
			var tail := PackedVector2Array([
				c + Vector2(-s * 0.54, 0.0),
				c + Vector2(-s * 0.92, -s * 0.44),
				c + Vector2(-s * 0.86, s * 0.44),
			])
			ci.draw_colored_polygon(tail, fish_col.darkened(0.14))
			_draw_closed(ci, tail, out_col, ow)
			_draw_closed(ci, body, out_col, ow)
			ci.draw_line(c + Vector2(-s * 0.20, s * 0.14), c + Vector2(s * 0.44, s * 0.12), belly_col, ow * 1.2)
			ci.draw_circle(c + Vector2(s * 0.46, -s * 0.12), maxf(2.0, s * 0.11), out_col)


static func _draw_closed(ci: CanvasItem, pts: PackedVector2Array, col: Color, width: float) -> void:
	if pts.size() < 2:
		return
	var closed: PackedVector2Array = pts.duplicate()
	closed.append(pts[0])
	ci.draw_polyline(closed, col, width, true)
