class_name DodgeTreeDefs
extends RefCounted

# 闪避升级：四种冲法选一种，选定后再拿两张就到顶（4 条 × 3 张）
# 每张牌的 grants 是它带来的内部效果开关（旧版 T1~T5 的效果拆进来了），代码里用 has_dodge_node 查
# 注：不使用 get_name 命名静态函数，避免与 Object.get_name 冲突

const _PAL = preload("res://config/palette.gd")

const BRANCH_IRON: String = "iron"
const BRANCH_PHANTOM: String = "phantom"
const BRANCH_MOBILITY: String = "mobility"
const BRANCH_MANHOLE: String = "manhole"

const ALL_BRANCHES: Array[String] = [
	BRANCH_IRON,
	BRANCH_PHANTOM,
	BRANCH_MOBILITY,
	BRANCH_MANHOLE,
]

const BRANCH_META: Dictionary = {
	BRANCH_IRON: {"id": BRANCH_IRON, "name": "泥头车", "short": "车", "tagline": "顶着人推到墙上", "max_nodes": 3},
	BRANCH_PHANTOM: {"id": BRANCH_PHANTOM, "name": "影子", "short": "影", "tagline": "瞬移，再换回来", "max_nodes": 3},
	BRANCH_MOBILITY: {"id": BRANCH_MOBILITY, "name": "滑板", "short": "板", "tagline": "边滑边打", "max_nodes": 3},
	BRANCH_MANHOLE: {"id": BRANCH_MANHOLE, "name": "钻井盖", "short": "盖", "tagline": "钻地，再顶出来", "max_nodes": 3},
}

const ICONS: Dictionary = {
	BRANCH_IRON: "res://ui/kit/weapons/dodge_truck.png",
	BRANCH_PHANTOM: "res://ui/kit/weapons/dodge_shadow.png",
	BRANCH_MOBILITY: "res://ui/kit/weapons/dodge_skate.png",
	BRANCH_MANHOLE: "res://ui/kit/weapons/dodge_manhole.png",
}

static var _icon_cache: Dictionary = {}

# 冲刺招：冲的时候按攻击，拿着什么就出什么（武器类型 → 名字、说明）
const DASH_MOVES: Array = [
	["hammer", "跳砸", "带着大锤：冲刺时按攻击，跳起来砸一大片。"],
	["swing", "冲刺斩", "带着挥打类武器：冲刺时按攻击，一路划过去，顺手弹开子弹。"],
	["gun", "连射", "带着枪：一冲刺就自动连开三枪，往后退着冲开五枪。"],
]

const ALL_NODES: Array = [
	{"id": "iron_1", "branch": BRANCH_IRON, "tier": 1, "name": "泥头车", "prereq": [], "grants": ["iron_t1", "iron_t2"],
		"desc": "冲刺顶着人和家具一路推到墙上拍扁，顶到 Boss 就重重撞一记。"},
	{"id": "iron_2", "branch": BRANCH_IRON, "tier": 2, "name": "不踩刹车", "prereq": ["iron_1"], "grants": ["iron_t3", "iron_t4"],
		"desc": "冲得更远，砖墙也撞得动，撞墙不再头晕。撞得越多越疼。"},
	{"id": "iron_3", "branch": BRANCH_IRON, "tier": 3, "name": "异世界直通车", "prereq": ["iron_2"], "grants": ["iron_t5"],
		"desc": "每两次冲刺就有一次变成红光大车，更宽更远，伤害 ×2.5。"},
	{"id": "phantom_1", "branch": BRANCH_PHANTOM, "tier": 1, "name": "影子", "prereq": [], "grants": ["phantom_t2"],
		"desc": "冲刺变瞬移，能穿墙。原地留个影子，再按一次换回去，换走的地方炸一下。"},
	{"id": "phantom_2", "branch": BRANCH_PHANTOM, "tier": 2, "name": "来回一刀", "prereq": ["phantom_1"], "grants": ["phantom_t1", "phantom_t3"],
		"desc": "换位时一路划过去。闪得准，子弹会自己飞回去。"},
	{"id": "phantom_3", "branch": BRANCH_PHANTOM, "tier": 3, "name": "影分身", "prereq": ["phantom_2"], "grants": ["phantom_t4", "phantom_t5"],
		"desc": "每次瞬移或换位后，下一击多一道居合斩。连着闪准两次就超频。"},
	{"id": "mobility_1", "branch": BRANCH_MOBILITY, "tier": 1, "name": "滑板", "prereq": [], "grants": ["mobility_t1"],
		"desc": "冲刺变成踩滑板，能拐弯，能边滑边打，能存两次。再按一次跳起来砸。"},
	{"id": "mobility_2", "branch": BRANCH_MOBILITY, "tier": 2, "name": "漂移起火", "prereq": ["mobility_1"], "grants": ["mobility_t2", "mobility_t3"],
		"desc": "滑过的地方着火，急转弯甩一圈火星，减速和麻痹也能滑掉。"},
	{"id": "mobility_3", "branch": BRANCH_MOBILITY, "tier": 3, "name": "街头传说", "prereq": ["mobility_2"], "grants": ["mobility_t4", "mobility_t5"],
		"desc": "能存三次。一上板自动武器就快装好，打倒人有机会再送一次。"},
	{"id": "manhole_1", "branch": BRANCH_MANHOLE, "tier": 1, "name": "钻井盖", "prereq": [], "grants": [],
		"desc": "钻到地下最多一秒，谁也打不着。钻出来把周围的人顶飞，再按一次提前出来。"},
	{"id": "manhole_2", "branch": BRANCH_MANHOLE, "tier": 2, "name": "水管爆了", "prereq": ["manhole_1"], "grants": [],
		"desc": "出来时喷一柱水，顶飞的范围更大，井盖飞出去砸最近的人。"},
	{"id": "manhole_3", "branch": BRANCH_MANHOLE, "tier": 3, "name": "地鼠", "prereq": ["manhole_2"], "grants": [],
		"desc": "在地下路过谁就顶谁一下，出来后两秒内打得更疼，也更快能再钻。"},
]


static func get_all_nodes() -> Array:
	return ALL_NODES


static func get_def(node_id: String) -> Dictionary:
	for entry_v: Variant in ALL_NODES:
		if entry_v is Dictionary:
			var entry: Dictionary = entry_v as Dictionary
			if String(entry["id"]) == node_id:
				return entry
	return {}


static func get_node_name(node_id: String) -> String:
	var def: Dictionary = get_def(node_id)
	return String(def.get("name", node_id))


static func get_branch_nodes(branch_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var want: String = BRANCH_IRON if branch_id == "any" else branch_id # any = 随便哪种冲法
	for entry_v: Variant in ALL_NODES:
		if entry_v is Dictionary:
			var entry: Dictionary = entry_v as Dictionary
			if String(entry.get("branch", "")) == want:
				out.append(entry)
	return out


static func get_branch_node_ids(branch_id: String) -> Array[String]:
	var out: Array[String] = []
	for entry: Dictionary in get_branch_nodes(branch_id):
		out.append(String(entry["id"]))
	return out


## 这条冲法带的内部效果开关
static func get_branch_flags(branch_id: String) -> Array[String]:
	var out: Array[String] = []
	for entry: Dictionary in get_branch_nodes(branch_id):
		for f: Variant in entry.get("grants", []) as Array:
			out.append(String(f))
	return out


static func get_branch_name(branch_id: String) -> String:
	if BRANCH_META.has(branch_id):
		return String((BRANCH_META[branch_id] as Dictionary).get("name", branch_id))
	return branch_id


static func get_branch_short(branch_id: String) -> String:
	if BRANCH_META.has(branch_id):
		return String((BRANCH_META[branch_id] as Dictionary).get("short", "?"))
	return "?"


static func get_branch_color(branch_id: String) -> Color:
	match branch_id:
		BRANCH_IRON:
			return _PAL.DODGE_BRANCH_IRON
		BRANCH_PHANTOM:
			return _PAL.DODGE_BRANCH_PHANTOM
		BRANCH_MOBILITY:
			return _PAL.DODGE_BRANCH_MOBILITY
		BRANCH_MANHOLE:
			return _PAL.DODGE_BRANCH_MANHOLE
	return _PAL.CHOICE_DODGE_BORDER


static func are_prereqs_met(node_id: String, owned_set: Dictionary) -> bool:
	var def: Dictionary = get_def(node_id)
	if def.is_empty():
		return false
	var prereq: Array = def.get("prereq", []) as Array
	if prereq.is_empty(): # 冲法只能选一种
		for bid: String in ALL_BRANCHES:
			if owned_set.has(bid + "_1"):
				return false
		return true
	# 前置为 OR 关系（如 T4 要求 T2 或 T3，其余为单前置）
	for req_v: Variant in prereq:
		if owned_set.has(String(req_v)):
			return true
	return false


static func draw_branch_icon(ci: CanvasItem, branch_id: String, rect: Rect2) -> void:
	if not ICONS.has(branch_id):
		return
	if not _icon_cache.has(branch_id): # 得一直拿着，画完就放掉的话显示出来是白块
		_icon_cache[branch_id] = load(String(ICONS[branch_id])) as Texture2D
	var tex: Texture2D = _icon_cache[branch_id]
	if tex == null:
		return
	var sz: Vector2 = tex.get_size()
	sz *= minf(rect.size.x / sz.x, rect.size.y / sz.y)
	ci.draw_texture_rect(tex, Rect2(rect.get_center() - sz * 0.5, sz), false)
