class_name WorldDefs
extends RefCounted
## 十个画中世界：画风参数、布局、规则、Boss。改颜色和配对只动这里。
## 设计说明见 docs/设计_画中世界肉鸽.md

const DEFS := {
	"real": {
		"name": "现实街区", "sub": "一切从砸开始", "rule": "没有特殊规则，放开砸",
		"mid": "耄耋", "boss": "石膏大卫", "layout": "street",
		"road": Color("#555a66"), "lane": Color("#f4d873"), "walk": Color("#c3c6cc"), "curb": Color("#dcdfe4"),
		"yard": Color("#6fa858"), "dirt": Color("#c2a47c"), "wall": Color(1.18, 1.12, 1.06), "bg": Color("#8fc6e0"),
		"ambient": Color("#a9b4d6"), "ambient_e": 0.75, "sun": Color("#fff0cf"), "sun_e": 1.55, "fill_e": 0.55,
		"accent": Color("#ffd23f"), "roofs": [],
	},
	"pop": {
		"name": "波普街", "sub": "颜色越吵越好", "rule": "砸碎东西会「POW」炸到旁边的敌人，钱翻倍",
		"mid": "冰茶哥", "boss": "波普女王", "layout": "shops",
		"road": Color("#e88a86"), "lane": Color("#fff6e0"), "walk": Color("#f4e4bd"), "curb": Color("#111111"),
		"yard": Color("#7fc0be"), "dirt": Color("#7fc0be"), "wall": Color(1.4, 1.32, 1.25), "bg": Color("#c9566b"),
		"ambient": Color("#ffffff"), "ambient_e": 0.8, "sun": Color("#fff6e0"), "sun_e": 1.3, "fill_e": 0.5,
		"accent": Color("#ff2f8e"), "roofs": [Color("#ff2f6e"), Color("#18b6e6"), Color("#ffd400"), Color("#ffffff"), Color("#7a3cff")],
	},
	"ink": {
		"name": "水墨江湖", "sub": "留白处，皆是杀气", "rule": "冲刺会泼出墨迹，敌人踩进去就走不动",
		"mid": "浣大侠", "boss": "墨龙", "layout": "village",
		"road": Color("#e9e3d3"), "lane": Color("#d8d0bd"), "walk": Color("#d9d2c0"), "curb": Color("#9d978a"),
		"yard": Color("#efe9da"), "dirt": Color("#e0d8c4"), "wall": Color(1.35, 1.35, 1.35), "bg": Color("#f2ecdd"),
		"ambient": Color("#ffffff"), "ambient_e": 0.85, "sun": Color("#ffffff"), "sun_e": 1.1, "fill_e": 0.5,
		"accent": Color("#c4281e"), "roofs": [Color("#4a4a4c"), Color("#5c5c5e"), Color("#38383a")],
	},
	"grid": {
		"name": "三色格子", "sub": "横平竖直，不许出线", "rule": "在色块上砸东西：红格爆炸，黄格撒钱，蓝格冻住敌人",
		"mid": "对半哥", "boss": "格子巨人", "layout": "grid",
		"road": Color("#f4f1e8"), "lane": Color("#f4f1e8"), "walk": Color("#f4f1e8"), "curb": Color("#141414"),
		"yard": Color("#f4f1e8"), "dirt": Color("#f4f1e8"), "wall": Color(1.5, 1.5, 1.5), "bg": Color("#f4f1e8"),
		"ambient": Color("#ffffff"), "ambient_e": 0.95, "sun": Color("#ffffff"), "sun_e": 0.9, "fill_e": 0.4,
		"accent": Color("#e2231a"), "roofs": [Color("#e2231a"), Color("#1f49b6"), Color("#f7c900"), Color("#f4f1e8")],
	},
	"star": {
		"name": "星夜", "sub": "今晚的风会咬人", "rule": "流星会砸下来，把敌人引到圈里去",
		"mid": "课本物理", "boss": "疯月亮", "layout": "village", "ground": true,
		"road": Color("#bdbdbd"), "lane": Color("#bdbdbd"), "walk": Color("#bdbdbd"), "curb": Color("#bdbdbd"),
		"yard": Color("#bdbdbd"), "dirt": Color("#bdbdbd"), "wall": Color(1.1, 1.05, 0.95), "bg": Color("#16275c"),
		"ambient": Color("#a9bdf0"), "ambient_e": 0.95, "sun": Color("#e0e8ff"), "sun_e": 0.9, "fill_e": 0.5,
		"accent": Color("#ffd84a"), "roofs": [Color("#d9862c"), Color("#3d5ca8"), Color("#8c5a3c"), Color("#3f8a8a")],
	},
	"monet": {
		"name": "莲池花园", "sub": "看久了，水会自己动", "rule": "砸碎东西会开出睡莲，踩上去炸开一圈水花，还回一点血",
		"mid": "对半哥", "boss": "莲池夫人", "layout": "village", "ground": true,
		"road": Color("#bdbdbd"), "lane": Color("#bdbdbd"), "walk": Color("#bdbdbd"), "curb": Color("#bdbdbd"),
		"yard": Color("#bdbdbd"), "dirt": Color("#bdbdbd"), "wall": Color(1.35, 1.28, 1.30), "bg": Color("#a9c4c8"),
		"ambient": Color("#e6e2ff"), "ambient_e": 0.85, "sun": Color("#fff0d6"), "sun_e": 1.05, "fill_e": 0.5,
		"accent": Color("#e87fa0"), "roofs": [Color("#7f9fb8"), Color("#c98f8a"), Color("#8fae8c"), Color("#b79cc4")],
	},
	"ukiyo": {
		"name": "浮世町", "sub": "浪比房子还高", "rule": "大浪会从街上扫过去，把敌人引到浪里",
		"mid": "浣大侠", "boss": "浪里恶鬼", "layout": "village", "ground": true,
		"road": Color("#bdbdbd"), "lane": Color("#bdbdbd"), "walk": Color("#bdbdbd"), "curb": Color("#bdbdbd"),
		"yard": Color("#bdbdbd"), "dirt": Color("#bdbdbd"), "wall": Color(1.35, 1.28, 1.12), "bg": Color("#274b73"),
		"ambient": Color("#fff6e4"), "ambient_e": 0.95, "sun": Color("#fff2d8"), "sun_e": 0.95, "fill_e": 0.45,
		"accent": Color("#d8432e"), "roofs": [Color("#35557c"), Color("#4a5f6e"), Color("#8c4a3a"), Color("#2c4668")],
	},
	"onebit": {
		"name": "黑白旧档案", "sub": "只剩两种颜色", "rule": "每隔一会儿闪光灯会亮，拍到的敌人定住，这时打他伤害翻倍",
		"mid": "冰茶哥", "boss": "底片先生", "layout": "street",
		"road": Color("#4a4a4a"), "lane": Color("#a0a0a0"), "walk": Color("#8a8a8a"), "curb": Color("#e0e0e0"),
		"yard": Color("#6a6a6a"), "dirt": Color("#747474"), "wall": Color(1.0, 1.0, 1.0), "bg": Color("#14181c"),
		"ambient": Color("#ffffff"), "ambient_e": 0.5, "sun": Color("#ffffff"), "sun_e": 1.35, "fill_e": 0.25,
		"accent": Color("#efe8d2"), "roofs": [Color("#3a3a3a"), Color("#808080"), Color("#585858")],
	},
	"chalk": {
		"name": "黑板算式", "sub": "老师拖堂拖到了宇宙尽头", "rule": "站进 ×2 圈伤害翻倍，÷2 圈伤害减半",
		"mid": "课本数学", "boss": "圆规死神", "layout": "school",
		"road": Color("#24493c"), "lane": Color("#e8efe8"), "walk": Color("#2c5446"), "curb": Color("#cfe0d4"),
		"yard": Color("#28503f"), "dirt": Color("#305a49"), "wall": Color(1.0, 1.0, 1.0), "bg": Color("#1d3a30"),
		"ambient": Color("#ffffff"), "ambient_e": 0.85, "sun": Color("#ffffff"), "sun_e": 0.8, "fill_e": 0.5,
		"accent": Color("#ffe98a"), "roofs": [Color("#e58ba0"), Color("#8ac6e8"), Color("#efd56a"), Color("#9ad6a4")],
	},
	"crayon": {
		"name": "蜡笔童话", "sub": "最后一幅，是小时候画的", "rule": "砸碎东西会掉爱心，回一点血",
		"mid": "奶龙", "boss": "大魔王", "layout": "toy",
		"road": Color("#c9cfe0"), "lane": Color("#ffffff"), "walk": Color("#ffe39a"), "curb": Color("#ff9a62"),
		"yard": Color("#8fdc6c"), "dirt": Color("#ffc9d8"), "wall": Color(1.45, 1.4, 1.3), "bg": Color("#fffaf0"),
		"ambient": Color("#ffffff"), "ambient_e": 0.95, "sun": Color("#fff7e0"), "sun_e": 1.0, "fill_e": 0.45,
		"accent": Color("#ff6a4d"), "roofs": [Color("#ff5a4f"), Color("#4aa8ff"), Color("#ffb72e"), Color("#a46bff"), Color("#4fc36a")],
	},
	"blank": {
		"look": "real",
		"name": "没画完的画", "sub": "画到一半，就不想画了", "rule": "整条街还是铅笔稿：砸得越多，颜色长得越远，每长一圈回一口血",
		"mid": "闹钟怪", "boss": "橡皮大王", "layout": "street",
		"road": Color("#555a66"), "lane": Color("#f4d873"), "walk": Color("#c3c6cc"), "curb": Color("#dcdfe4"),
		"yard": Color("#6fa858"), "dirt": Color("#c2a47c"), "wall": Color(1.18, 1.12, 1.06), "bg": Color("#e9e4d8"),
		"ambient": Color("#a9b4d6"), "ambient_e": 0.75, "sun": Color("#fff0cf"), "sun_e": 1.55, "fill_e": 0.55,
		"accent": Color("#ff9fb8"), "roofs": [],
	},
}

const FIRST := "real"
const LAST := "crayon"
const LASTS := ["crayon", "blank"] # 最后一幅的两条路：小时候画的 / 还没画完的
const STAGES := 5


static func all_ids() -> Array:
	return DEFS.keys() + WorldSamples.DEFS.keys()


static func get_def(id: String) -> Dictionary:
	return DEFS.get(id, WorldSamples.DEFS.get(id, DEFS[FIRST])) as Dictionary


static func cover_path(id: String) -> String:
	return "res://ui/kit/worlds/%s.png" % id


static func cover(id: String) -> Texture2D:
	return load(cover_path(id)) as Texture2D if ResourceLoader.exists(cover_path(id)) else null


## 三色格子的地面色块。画面和规则共用这一个函数，看到什么颜色就是什么效果。0 白 1 红 2 黄 3 蓝
const CELL := 4.0

static func cell_color(p: Vector3) -> int:
	var ix: int = floori(p.x / CELL)
	var iz: int = floori(p.z / CELL)
	var h: int = absi((ix * 73856093) ^ (iz * 19349663)) % 100
	return 1 if h < 13 else (2 if h < 26 else (3 if h < 39 else 0))


## 这幅画的手绘地面：广场、院子、马路、点缀 四张可拼接的贴图
static func ground_tex(id: String, i: int) -> Texture2D:
	var p: String = "res://stages/ground/%s_%d.png" % [id, i]
	return load(p) as Texture2D if ResourceLoader.exists(p) else null
