class_name WeaponModDefs
extends RefCounted

# 武器岔路：Lv.2 / Lv.4 各选一次。挥打和枪的 Lv.2 是「换家伙」，其余每一类的两次岔路都是自己的打法

const FORK_LEVELS: Array[int] = [2, 4]

const MODS: Dictionary = {
	"wall_boom": ["撞墙爆", "打飞的人撞到墙会炸开，炸伤周围并砸坏墙。"],
	"chain": ["连锁", "命中后电弧跳向旁边 2 个人，50% 伤害。"],
	"echo": ["回响", "每第 3 次攻击自动再打一遍，60% 伤害。"],
	"bleed": ["流血", "命中叠流血，叠满 5 层一次爆开。"],
	"split": ["分裂", "子弹命中或飞到头后，分成几枚小的。"],
	"pierce": ["穿透", "多穿 2 个目标，每穿一个伤害 +20%。"],
	"charge": ["蓄势", "停手 0.8 秒，下一击伤害 ×2.5。"],
	"crack": ["碎甲", "每次多砸 1 层裂痕，打破甲目标伤害 +40%。"],
	"demolish": ["拆迁", "打碎墙时碎砖向前飞，砸伤前面的人。"],
	"leech": ["吸血", "用它每打倒 6 个人，回 2 血。"],
	"burn": ["燃烧", "命中点火，火会传给旁边的人。"],
	"frenzy": ["狂热", "连续命中越打越快，最多 +40% 攻速。"],
	# 换家伙：同一类里换一把，占的还是同一格
	"form_bat": ["球棒", "接着用球棒：打飞最远，Lv.5 每一挥都带震荡波。"],
	"form_katana": ["武士刀", "换成武士刀：出刀最快，暴击最多。"],
	"form_pan": ["平底锅", "换成平底锅：弹子弹的范围翻倍，敲人带眩晕。"],
	"form_fish": ["咸鱼", "换成咸鱼：平时伤害随缘，5% 概率一下打 100。"],
	"form_nailgun": ["钉枪", "接着用钉枪：射得快、打得远，能把人钉墙上。"],
	"form_shotgun": ["霰弹枪", "换成霰弹枪：一次 6 发，贴近了一枪轰飞。"],
	# 各类自己的打法
	"gong": ["开锣", "每敲中 5 下，“铛——”一声震开身边所有人。"],
	"counter": ["还手", "弹回子弹后，下一锅伤害 ×3。"],
	"pity": ["保底", "连着 12 下没出 100，下一下必出。"],
	"fish_rain": ["下鱼", "打出 100 时，天上再掉 3 条鱼砸旁边的人。"],
	"aftershock": ["余震", "砸过的地方过半秒再震一次，60% 伤害。"],
	"drag": ["咬住", "锯到的人被拽在身前，跑不掉。"],
	"sawdust": ["木屑横飞", "锯东西时木屑往前崩，扎伤前面的人。"],
	"grow": ["放长线", "越甩圈越大，最多大一半，停手才缩回来。"],
	"point_blank": ["贴脸", "3 米以内的人，伤害 ×1.8。"],
	"napalm": ["燃烧弹", "炸过的地方烧 3 秒，踩进去就掉血。"],
	"salvo": ["三连发", "每第 3 发，一次打出三枚。"],
	"backfire": ["前后夹击", "身后也喷一道火。"],
	"catch": ["接住", "椅子飞回手里，马上就能再扔。"],
	"hover": ["原地打转", "飞到头先停下转 0.8 秒，反复打附近的人。"],
	"twin": ["双机", "再来一台，两台一起撞。"],
	"vacuum": ["大吸力", "一路把附近的人往自己身上吸。"],
	"selfdestruct": ["自爆", "每撞 6 下就炸一次，马上再空投一台。"],
	"wet": ["拖地", "跑过的地方留水渍，踩到的人脚底打滑。"],
	"triple": ["一地皮", "每次多扔 2 块。"],
	"bowling": ["保龄球", "滑出去的人会撞倒一路上的人。"],
	"peel_boom": ["踩爆", "踩到的瞬间炸开，旁边的人一起遭殃。"],
	"bass": ["重低音", "重拍伤害再 +70%，范围再大一圈。"],
	"tempo": ["越跳越快", "每一拍震到人就提速，最多快 60%。"],
	"resonance": ["共振", "连着被震到的人越来越疼，最多 ×2.5。"],
	"dance": ["全场蹦迪", "被重拍震到的人停下来跳 1.2 秒舞。"],
	"jumps": ["多跳", "多跳 3 个人。"],
	"guard": ["拍子弹", "飞到身边的子弹自动拍回去。"],
	"paralyze": ["麻痹", "电到的人僵住 0.8 秒。"],
	"net": ["电网", "跳过的路线留下电网 1.5 秒，穿过去就挨电。"],
	"bigger": ["越滚越大", "能滚到原来的一倍半大，撞得也更疼。"],
	"kick": ["一脚踢飞", "隔一会儿自动把球踢出去，飞着的时候更疼。"],
	"sticky": ["粘人", "人也会粘在球上跟着滚，最后甩出去。"],
	"burst": ["爆开", "滚满后撞到人就炸开一大圈，再从头攒。"],
	"more_cats": ["猫更多", "再来两只猫。"],
	"fat_cat": ["大胖猫", "换一只大胖猫带队，3 倍疼，落地一屁股震一圈。"],
	"again": ["连环扑", "扑中一个马上再扑旁边两个；只有 Boss 时多挠一半。"],
	"catnip": ["猫薄荷", "每 8 秒猫集体发疯 3 秒，跑得快挠得也快。"],
	"long": ["加长管", "吸得更远，口子也更宽。"],
	"spray": ["喷成霰弹", "满了一次喷 7 团，扇形铺开。"],
	"refund": ["原物奉还", "喷的时候，吸来的子弹一颗颗追着人打。"],
	"strong": ["强力档", "吸力翻倍，被吸到嘴边的人伤害 ×3。"],
	"clash": ["对撞", "一次射两根，粘住两个人就让他俩撞在一起。"],
	"shield": ["当盾牌", "拽回来的东西举着当盾，替你挡一下，6 秒一次。"],
	"plow": ["拖行", "拽人的时候撞开一路；粘在 Boss 身上就一直扯。"],
	"airburst": ["气浪", "每次拔下来“啵”一声，震开旁边一圈。"],
}

const FORKS: Dictionary = {
	"bat": {2: SWING_FORMS, 4: ["wall_boom", "frenzy"]},
	"katana": {2: SWING_FORMS, 4: ["bleed", "echo"]},
	"pan": {2: SWING_FORMS, 4: ["gong", "counter"]},
	"fish": {2: SWING_FORMS, 4: ["pity", "fish_rain"]},
	"nailgun": {2: GUN_FORMS, 4: ["pierce", "split"]},
	"shotgun": {2: GUN_FORMS, 4: ["point_blank", "burn"]},
	"sledgehammer": {2: ["crack", "demolish"], 4: ["aftershock", "charge"]},
	"chainsaw": {2: ["leech", "burn"], 4: ["drag", "sawdust"]},
	"flail": {2: ["grow", "wall_boom"], 4: ["echo", "crack"]},
	"rocket": {2: ["demolish", "split"], 4: ["napalm", "salvo"]},
	"flamethrower": {2: ["backfire", "burn"], 4: ["crack", "frenzy"]},
	"chair": {2: ["catch", "frenzy"], 4: ["hover", "chain"]},
	"robot": {2: ["twin", "vacuum"], 4: ["selfdestruct", "wet"]},
	"banana": {2: ["triple", "bowling"], 4: ["peel_boom", "wall_boom"]},
	"speaker": {2: ["bass", "tempo"], 4: ["resonance", "dance"]},
	"swatter": {2: ["jumps", "guard"], 4: ["paralyze", "net"]},
	"trash_ball": {2: ["bigger", "kick"], 4: ["sticky", "burst"]},
	"laser_pen": {2: ["more_cats", "fat_cat"], 4: ["again", "catnip"]},
	"vacuum": {2: ["long", "spray"], 4: ["refund", "strong"]},
	"plunger": {2: ["clash", "shield"], 4: ["plow", "airburst"]},
}
const SWING_FORMS: Array = ["form_katana", "form_pan", "form_fish", "form_bat"]
const GUN_FORMS: Array = ["form_nailgun", "form_shotgun"]
const FORM_PREFIX := "form_"


## 换家伙的选项对应哪把武器；普通词条返回空
static func form_weapon(mod: String) -> String:
	return mod.trim_prefix(FORM_PREFIX) if mod.begins_with(FORM_PREFIX) else ""


static func get_fork(weapon_id: String, level: int) -> Array:
	return (FORKS.get(weapon_id, {}) as Dictionary).get(level, []) as Array


static func get_mod_name(mod: String) -> String:
	return String((MODS[mod] as Array)[0]) if MODS.has(mod) else ""


static func get_mod_desc(mod: String) -> String:
	return String((MODS[mod] as Array)[1]) if MODS.has(mod) else ""
