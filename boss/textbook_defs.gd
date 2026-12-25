class_name TextbookDefs
extends RefCounted
## 课本 Boss《高等数学》《大学物理》的招式表、14 位智者资料与智者的馈赠定义。
## 智者均为受人尊敬的历史科学伟人——被课本召唤来出题的大神，全程采用正面、尊重的头衔与公式。

const BOOK_MATH: String = "math"
const BOOK_PHYSICS: String = "physics"

const TEX_MATH_CLOSED: String = "res://ui/kit/textbook/math_closed.png"
const TEX_MATH_OPEN: String = "res://ui/kit/textbook/math_open.png"
const TEX_PHYSICS_CLOSED: String = "res://ui/kit/textbook/physics_closed.png"
const TEX_PHYSICS_OPEN: String = "res://ui/kit/textbook/physics_open.png"


static func get_book_def(book_type: String) -> Dictionary:
	if book_type == BOOK_PHYSICS:
		return {
			"id": BOOK_PHYSICS,
			"name": "大学物理",
			"edition": "第三版",
			"closed_tex": TEX_PHYSICS_CLOSED,
			"open_tex": TEX_PHYSICS_OPEN,
			"intro_title": "万物之理 大学物理",
			"intro_sub": "UNIVERSITY PHYSICS · 3RD EDITION",
			"p1_title": "万物之理 大学物理",
			"p1_sub": "Laws of All Things · Vol. III",
			"p2_title": "巨人的肩膀 大学物理",
			"p2_sub": "Shoulders of Giants",
			"p2_banner": "巨人的肩膀",
			"p2_banner_sub": "巨人的肩膀 大学物理  ·  ON THE SHOULDERS OF GIANTS",
			"p2_badge": "智者",
			"ult_id": "nuke",
			"ult_title": "终 末 技 · 核 爆",
			"ult_sub": "E = mc² · CRITICAL DETONATION",
			"defeat_title": "大学物理 · 4 学分到手！",
			"defeat_sub": "PHYSICS CREDITS +4",
			"sages": get_physics_sages(),
			"gifts": get_physics_gifts(),
		}
	return {
		"id": BOOK_MATH,
		"name": "高等数学",
		"edition": "第七版",
		"closed_tex": TEX_MATH_CLOSED,
		"open_tex": TEX_MATH_OPEN,
		"intro_title": "无穷之书 高等数学",
		"intro_sub": "ADVANCED MATHEMATICS · 7TH EDITION",
		"p1_title": "无穷之书 高等数学",
		"p1_sub": "Calculus, Book of the Infinite",
		"p2_title": "智者之书 高等数学",
		"p2_sub": "Book of Sages",
		"p2_banner": "巨人的肩膀",
		"p2_banner_sub": "智者之书 高等数学  ·  BOOK OF SAGES",
		"p2_badge": "智者",
		"ult_id": "zero",
		"ult_title": "终 末 技 · 归 零",
		"ult_sub": "MULTIPLY BY ZERO · det(A) = 0",
		"defeat_title": "高等数学 · 4 学分到手！",
		"defeat_sub": "CALCULUS CREDITS +4",
		"sages": get_math_sages(),
		"gifts": get_math_gifts(),
	}


static func get_math_sages() -> Array[Dictionary]:
	return [
		{
			"id": "gauss",
			"name": "高斯",
			"title": "数学王子",
			"tex_path": "res://ui/kit/sages/gauss.png",
			"skills": [
				{"id": "gauss_sum", "label": "高斯求和", "formula": "1+2+…+100 = 5050"},
				{"id": "gauss_normal", "label": "正态分布", "formula": "f(x) = (1/σ√2π)·e^(-x²/2σ²)"},
			],
		},
		{
			"id": "euler",
			"name": "欧拉",
			"title": "分析之王",
			"tex_path": "res://ui/kit/sages/euler.png",
			"skills": [
				{"id": "euler_identity", "label": "最美公式", "formula": "e^(iπ) + 1 = 0"},
				{"id": "euler_bridges", "label": "七桥问题", "formula": "柯尼斯堡七桥 · 欧拉通路"},
			],
		},
		{
			"id": "leibniz",
			"name": "莱布尼茨",
			"title": "微积分先驱",
			"tex_path": "res://ui/kit/sages/leibniz.png",
			"skills": [
				{"id": "leibniz_integral", "label": "积分镰刀", "formula": "∫ f(x) dx = F(b) - F(a)"},
			],
		},
		{
			"id": "riemann",
			"name": "黎曼",
			"title": "几何与数论宗师",
			"tex_path": "res://ui/kit/sages/riemann.png",
			"skills": [
				{"id": "riemann_sum", "label": "黎曼和", "formula": "lim Σ f(ξ_i) Δx_i"},
			],
		},
		{
			"id": "descartes",
			"name": "笛卡尔",
			"title": "解析几何之父",
			"tex_path": "res://ui/kit/sages/descartes.png",
			"skills": [
				{"id": "descartes_coord", "label": "坐标系", "formula": "y = sin(x) · 笛卡尔坐标"},
			],
		},
		{
			"id": "fourier",
			"name": "傅里叶",
			"title": "谐波分析大师",
			"tex_path": "res://ui/kit/sages/fourier.png",
			"skills": [
				{"id": "fourier_series", "label": "傅里叶级数", "formula": "f(x) = Σ (a_n cos nx + b_n sin nx)"},
			],
		},
		{
			"id": "fermat",
			"name": "费马",
			"title": "业余数学之王",
			"tex_path": "res://ui/kit/sages/fermat.png",
			"skills": [
				{"id": "fermat_margin", "label": "页边空白", "formula": "x^n + y^n = z^n (这里空白太小写不下)"},
			],
		},
	]


static func get_physics_sages() -> Array[Dictionary]:
	return [
		{
			"id": "newton",
			"name": "牛顿",
			"title": "经典力学之父",
			"tex_path": "res://ui/kit/sages/newton.png",
			"skills": [
				{"id": "newton_apples", "label": "苹果雨", "formula": "g = 9.8 m/s² · 自由落体"},
				{"id": "newton_gravity", "label": "万有引力", "formula": "F = G·Mm / r²"},
				{"id": "newton_fma", "label": "第二定律", "formula": "F = m · a"},
			],
		},
		{
			"id": "galileo",
			"name": "伽利略",
			"title": "近代科学之父",
			"tex_path": "res://ui/kit/sages/galileo.png",
			"skills": [
				{"id": "galileo_drop", "label": "比萨斜塔", "formula": "h = ½gt² · 同落同至"},
			],
		},
		{
			"id": "archimedes",
			"name": "阿基米德",
			"title": "力学先哲",
			"tex_path": "res://ui/kit/sages/archimedes.png",
			"skills": [
				{"id": "archimedes_lever", "label": "给我一个支点", "formula": "F₁·L₁ = F₂·L₂"},
			],
		},
		{
			"id": "einstein",
			"name": "爱因斯坦",
			"title": "现代物理宗师",
			"tex_path": "res://ui/kit/sages/einstein.png",
			"skills": [
				{"id": "einstein_beam", "label": "质能方程", "formula": "E = mc²"},
				{"id": "einstein_relativity", "label": "相对论", "formula": "Δt' = Δt / √(1 - v²/c²)"},
			],
		},
		{
			"id": "maxwell",
			"name": "麦克斯韦",
			"title": "电磁学集大成者",
			"tex_path": "res://ui/kit/sages/maxwell.png",
			"skills": [
				{"id": "maxwell_lightning", "label": "麦克斯韦方程组", "formula": "∇×E = -∂B/∂t"},
			],
		},
		{
			"id": "schrodinger",
			"name": "薛定谔",
			"title": "波动力学创始人",
			"tex_path": "res://ui/kit/sages/schrodinger.png",
			"skills": [
				{"id": "schrodinger_box", "label": "薛定谔的猫", "formula": "i(h/2π) ∂Ψ/∂t = HΨ"},
			],
		},
		{
			"id": "heisenberg",
			"name": "海森堡",
			"title": "量子力学奠基人",
			"tex_path": "res://ui/kit/sages/heisenberg.png",
			"skills": [
				{"id": "heisenberg_uncertainty", "label": "测不准原理", "formula": "Δx · Δp ≥ h/4π"},
			],
		},
	]


static func get_math_gifts() -> Array[Dictionary]:
	return [
		{
			"choice_type": "sage_gift",
			"id": "sage_gauss",
			"sage_id": "gauss",
			"tex_path": "res://ui/kit/sages/gauss.png",
			"code": "GAUSS",
			"category": "智者的馈赠 · 高斯",
			"name": "高斯之力",
			"subtitle": "1 + 2 + … + 100 = 5050",
			"desc": "每第 100 次命中敌人或家具，自动召唤一颗「5050」巨弹轰击最近目标，造成范围重创！",
		},
		{
			"choice_type": "sage_gift",
			"id": "sage_euler",
			"sage_id": "euler",
			"tex_path": "res://ui/kit/sages/euler.png",
			"code": "EULER",
			"category": "智者的馈赠 · 欧拉",
			"name": "欧拉之眼",
			"subtitle": "e^(iπ) + 1 = 0",
			"desc": "触发暴击或重击时，以自身为中心绽放一圈 e/i/π/1/0 恒等式符号环，震伤周围追兵！",
		},
		{
			"choice_type": "sage_gift",
			"id": "sage_riemann",
			"sage_id": "riemann",
			"tex_path": "res://ui/kit/sages/riemann.png",
			"code": "RIEMANN",
			"category": "智者的馈赠 · 黎曼",
			"name": "黎曼之柱",
			"subtitle": "lim Σ f(ξ_i) Δx_i",
			"desc": "炸弹落点自动升起一排发光黎曼矩形柱，挡住并震飞靠近的追兵！",
		},
	]


static func get_physics_gifts() -> Array[Dictionary]:
	return [
		{
			"choice_type": "sage_gift",
			"id": "sage_newton",
			"sage_id": "newton",
			"tex_path": "res://ui/kit/sages/newton.png",
			"code": "NEWTON",
			"category": "智者的馈赠 · 牛顿",
			"name": "牛顿之力",
			"subtitle": "F = m · a",
			"desc": "所有攻击击退距离翻倍，且命中时有概率掉落回血红苹果（回复生命）！",
		},
		{
			"choice_type": "sage_gift",
			"id": "sage_einstein",
			"sage_id": "einstein",
			"tex_path": "res://ui/kit/sages/einstein.png",
			"code": "EINSTEIN",
			"category": "智者的馈赠 · 爱因斯坦",
			"name": "爱因斯坦之力",
			"subtitle": "E = mc² · 相对论",
			"desc": "每次冲刺时触发 1 秒相对论缓时力场，令周围敌人与弹幕显著减速！",
		},
		{
			"choice_type": "sage_gift",
			"id": "sage_schrodinger",
			"sage_id": "schrodinger",
			"tex_path": "res://ui/kit/sages/schrodinger.png",
			"code": "SCHROD",
			"category": "智者的馈赠 · 薛定谔",
			"name": "薛定谔之箱",
			"subtitle": "能开一次箱 · 50% 满血 / 50% 爆破",
			"desc": "获得一个量子箱，能开启一次：50% 瞬间回满血 / 50% 原地爆炸！",
		},
	]


static func get_all_sage_gifts() -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	all.append_array(get_math_gifts())
	all.append_array(get_physics_gifts())
	return all


static func get_gift_name(gift_id: String) -> String:
	for g: Dictionary in get_all_sage_gifts():
		if String(g["id"]) == gift_id:
			return String(g["name"])
	if gift_id == "zero_awakening":
		return "零的觉醒"
	return gift_id
