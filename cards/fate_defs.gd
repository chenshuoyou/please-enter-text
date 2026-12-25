class_name FateDefs
extends RefCounted
## 命运牌：另外 10 张大阿尔卡那。每张改一条规则，也都要付一个代价。
## 开局挑一张（可以不拿），打完第二幅画再挑一张。效果在 cards/fate_runtime.gd，数值在 Tuning 的 FATE_ 段。

const PRIESTESS := "priestess"
const EMPRESS := "empress"
const EMPEROR := "emperor"
const HIEROPHANT := "hierophant"
const LOVERS := "lovers"
const HANGED := "hanged"
const TEMPERANCE := "temperance"
const DEVIL := "devil"
const STAR := "star"
const MOON := "moon"

const ART_DIR := "res://ui/kit/tarot/"

# 编号、牌名、一句话、插画、得到什么、付出什么
const _TABLE := {
	PRIESTESS: ["II", "女祭司", "两张都要", "02_priestess", "选强化时，没选的牌再白送你一张", "升级要多攒 60% 经验"],
	EMPRESS: ["III", "皇后", "砸出果子来", "03_empress", "每砸碎 8 件东西掉一颗石榴：回 7% 血，满血时吃，血量上限 +2", "挨打多疼 30%"],
	EMPEROR: ["IV", "皇帝", "这块地归我", "04_emperor", "身边有敌人时，每 13 秒圈一块地：站在圈里伤害翻倍，挨打减半", "站在圈外，伤害 -20%"],
	HIEROPHANT: ["V", "教皇", "动口不动手", "05_hierophant", "招式冷却减半，招式伤害 +35%", "近战伤害 -35%"],
	LOVERS: ["VI", "恋人", "成双成对", "06_lovers", "每开一张塔罗，它的搭档也跟着加 1 点", "最多养 6 张塔罗，再开出别的，点数归手里最弱的那张"],
	HANGED: ["XII", "倒吊人", "越惨越强", "12_hanged", "血越少伤害越高，最多 +130%", "回血最多回到六成"],
	TEMPERANCE: ["XIV", "节制", "一招一棒", "14_temperance", "放完招式的 6 秒内，近战伤害 +90%；近战每打中一下，招式冷却少 0.35 秒", "其他时候，近战伤害 -15%"],
	DEVIL: ["XV", "恶魔", "先拿后付", "15_devil", "现在就连选三次强化", "血量上限 -35%"],
	STAR: ["XVII", "星星", "对着流星许愿", "17_star", "每打中 10 下，天上掉一颗流星砸向敌人", "近战不会再随机暴击"],
	MOON: ["XVIII", "月亮", "影子也会打", "18_moon", "每次近战，影子会在原地把同一下再打一遍（六成伤害）", "冲刺冷却 +60%"],
}


static func all_ids() -> Array[String]:
	var out: Array[String] = []
	for k: String in _TABLE.keys():
		out.append(k)
	return out


static func get_def(id: String) -> Dictionary:
	if not _TABLE.has(id):
		return {}
	var r: Array = _TABLE[id]
	return {"id": id, "roman": r[0], "name": r[1], "nick": r[2], "art": ART_DIR + String(r[3]) + ".png", "good": r[4], "bad": r[5]}


## 挑 n 张还没拿过的
static func offer(owned: Array[String], n: int = 3) -> Array[String]:
	var pool: Array[String] = []
	for id: String in all_ids():
		if not owned.has(id):
			pool.append(id)
	pool.shuffle()
	return pool.slice(0, mini(n, pool.size()))


static var _thumbs: Dictionary = {}


## 左边栏用的小图
static func get_thumb(id: String) -> Texture2D:
	if not _thumbs.has(id):
		var img: Image = (load(String(get_def(id)["art"])) as Texture2D).get_image()
		if img.is_compressed():
			img.decompress()
		img.resize(212, 310, Image.INTERPOLATE_LANCZOS)
		img.generate_mipmaps()
		_thumbs[id] = ImageTexture.create_from_image(img)
	return _thumbs[id] as Texture2D
