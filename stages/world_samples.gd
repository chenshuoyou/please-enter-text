class_name WorldSamples
extends RefCounted
## 九个现代画风的世界。滤镜在 world_post_modern.gdshader，编号从 20 起。
## 每张画都有自己的关底 Boss（boss/grand）。

const IDS := ["riso", "infra", "topo", "neon", "micro", "light", "op", "model", "comic"]
const DEFS := {
	"riso": {
		"name": "套色印刷厂", "sub": "三块版，从来没对齐过", "rule": "什么都会印两遍：砸碎的东西会在旁边再炸一次",
		"mid": "闹钟怪", "boss": "错版先生", "layout": "shops",
		"road": Color("#6f8fb0"), "lane": Color("#f6efe0"), "walk": Color("#f3ead6"), "curb": Color("#2b4a70"), "yard": Color("#f0a8a0"), "dirt": Color("#f3d27a"), "bg": Color("#f4efe5"), "wall": Color(1.2, 1.2, 1.2),
		"ambient": Color("#ffffff"), "ambient_e": 0.75, "sun": Color("#ffffff"), "sun_e": 1.15, "fill_e": 0.4,
		"accent": Color("#f0605a"), "roofs": [],
	},
	"infra": {
		"name": "红外底片", "sub": "草是粉的，天是青的", "rule": "砸东西会升温，热到顶就喷出一圈热浪",
		"mid": "浣大侠", "boss": "热感猎人", "layout": "village",
		"road": Color("#4c6670"), "lane": Color("#e8efe8"), "walk": Color("#a9bcbb"), "curb": Color("#d2dedb"), "yard": Color("#5fae50"), "dirt": Color("#a89a86"), "bg": Color("#1d3a44"), "wall": Color(1.2, 1.2, 1.2),
		"ambient": Color("#b9d2d8"), "ambient_e": 0.7, "sun": Color("#fff4e0"), "sun_e": 1.5, "fill_e": 0.45,
		"accent": Color("#e0607c"), "roofs": [Color("#5a7078"), Color("#93a4a6"), Color("#3f5660")],
	},
	"topo": {
		"name": "等高线", "sub": "整座城都是一张地图", "rule": "砸碎大件会震出三圈等高线，把敌人往外推",
		"mid": "课本物理", "boss": "山神", "layout": "village",
		"road": Color("#a0a0a0"), "lane": Color("#ffffff"), "walk": Color("#e6e2d2"), "curb": Color("#cfc8b4"), "yard": Color("#bdbdbd"), "dirt": Color("#bdbdbd"), "bg": Color("#eae6d7"), "wall": Color(1.2, 1.2, 1.2),
		"ambient": Color("#ffffff"), "ambient_e": 0.8, "sun": Color("#ffffff"), "sun_e": 1.15, "fill_e": 0.4,
		"accent": Color("#c8553a"), "roofs": [],
	},
	"neon": {
		"name": "霓虹夜", "sub": "雨停了，灯没关", "rule": "砸碎东西会漏电，电弧跳到最近的三个敌人身上",
		"mid": "贩卖机", "boss": "招牌精", "layout": "shops",
		"road": Color("#2a2348"), "lane": Color("#4a3f78"), "walk": Color("#3a3164"), "curb": Color("#8a5ac0"), "yard": Color("#2c2450"), "dirt": Color("#2c2450"), "bg": Color("#0b0818"), "wall": Color(1.2, 1.2, 1.2),
		"ambient": Color("#9a86ff"), "ambient_e": 0.75, "sun": Color("#c9b8ff"), "sun_e": 0.85, "fill_e": 0.35,
		"accent": Color("#ff4a9e"), "roofs": [],
	},
	"micro": {
		"name": "显微切片", "sub": "放大三千倍的街区", "rule": "砸碎东西会分裂出小细胞，自己追着敌人咬",
		"mid": "对半哥", "boss": "变形虫", "layout": "village",
		"road": Color("#7a7a7a"), "lane": Color("#9a9a9a"), "walk": Color("#a0a0a0"), "curb": Color("#d0d0d0"), "yard": Color("#909090"), "dirt": Color("#909090"), "bg": Color("#0e181f"), "wall": Color(1.2, 1.2, 1.2),
		"ambient": Color("#ffffff"), "ambient_e": 0.5, "sun": Color("#ffffff"), "sun_e": 1.3, "fill_e": 0.25,
		"accent": Color("#d8b070"), "roofs": [],
	},
	"light": {
		"name": "光之房间", "sub": "没有线，只有光", "rule": "有一束光在街上慢慢走，站进光里伤害提高一半，还会回血",
		"mid": "课本数学", "boss": "影子先生", "layout": "village",
		"road": Color("#bdbdbd"), "lane": Color("#c8c8c8"), "walk": Color("#cfcfcf"), "curb": Color("#e0e0e0"), "yard": Color("#c0c0c0"), "dirt": Color("#c0c0c0"), "bg": Color("#8f93cf"), "wall": Color(1.2, 1.2, 1.2),
		"ambient": Color("#ffffff"), "ambient_e": 0.85, "sun": Color("#ffffff"), "sun_e": 1.05, "fill_e": 0.5,
		"accent": Color("#ff8f6a"), "roofs": [],
	},
	"op": {
		"name": "晃眼街", "sub": "地是平的，信我", "rule": "冲刺停下的地方会转起来，旁边的敌人全晕",
		"mid": "闹钟怪", "boss": "错觉师", "layout": "grid",
		"road": Color("#8a8a8a"), "lane": Color("#c8c8c8"), "walk": Color("#c8c8c8"), "curb": Color("#404040"), "yard": Color("#c8c8c8"), "dirt": Color("#c8c8c8"), "bg": Color("#e9e5da"), "wall": Color(1.2, 1.2, 1.2),
		"ambient": Color("#ffffff"), "ambient_e": 0.8, "sun": Color("#ffffff"), "sun_e": 1.1, "fill_e": 0.4,
		"accent": Color("#ee5c33"), "roofs": [],
	},
	"model": {
		"name": "建筑沙盘", "sub": "甲方还没签字", "rule": "砸碎的东西会变成纸片刀，朝四面飞出去",
		"mid": "群主", "boss": "甲方", "layout": "grid",
		"road": Color("#bdbdbd"), "lane": Color("#dcdcdc"), "walk": Color("#d8d8d8"), "curb": Color("#e8e8e8"), "yard": Color("#c4c4c4"), "dirt": Color("#c4c4c4"), "bg": Color("#b9a283"), "wall": Color(1.2, 1.2, 1.2),
		"ambient": Color("#ffffff"), "ambient_e": 0.75, "sun": Color("#fffaf0"), "sun_e": 1.2, "fill_e": 0.35,
		"accent": Color("#d8683a"), "roofs": [],
	},
	"comic": {
		"name": "潮漫街", "sub": "每一帧都是封面", "rule": "连着砸会叠连击，最高伤害加六成，停手三秒清零",
		"mid": "群主", "boss": "主笔", "layout": "street",
		"road": Color("#5a4a8c"), "lane": Color("#ffe08a"), "walk": Color("#d8a8c0"), "curb": Color("#2a1a4a"), "yard": Color("#3fa89a"), "dirt": Color("#c87a9a"), "bg": Color("#3a1f5c"), "wall": Color(1.2, 1.2, 1.2),
		"ambient": Color("#b890ff"), "ambient_e": 0.75, "sun": Color("#ffe0c0"), "sun_e": 1.45, "fill_e": 0.45,
		"accent": Color("#ff3d6e"), "roofs": [],
	},
}
