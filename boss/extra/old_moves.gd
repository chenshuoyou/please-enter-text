class_name OldMoves
## 三位老 Boss 的动作表：对半哥、浣大侠、冰茶哥。写法和 boss_moves.gd 一样，由它转过来。
## 多出来的键：move 骨头挪开多少（身高算 1）；ball [跟哪只手, 落点, 0 在手上…1 在落点]；dir2 左手道具（浣大侠的刀）朝哪。

const V0 := Vector3.ZERO


static func _r(w: Dictionary, hip: Vector3, fast: float) -> Dictionary:
	return {"w": w, "hip": hip, "fast": fast, "dir": Vector3.UP, "grip": 0.0, "prop": 0.0}


static func _legs(w: Dictionary, gl: Array, gr: Array, go: float) -> void:
	w["leg1L"] = Vector3(gl[0] * go, 0, 0)
	w["leg1R"] = Vector3(gr[0] * go, 0, 0)
	w["leg2L"] = Vector3(gl[1] * go, 0, 0)
	w["leg2R"] = Vector3(gr[1] * go, 0, 0)
	w["footL"] = Vector3(gl[2] * go, 0, 0)
	w["footR"] = Vector3(gr[2] * go, 0, 0)


# ============ 对半哥：石头校霸，重、慢半拍、每一下都像在掰东西 ============
static func half(p: String, t: float, walk: float, go: float) -> Dictionary:
	var b: float = sin(t * 1.9)
	var gl: Array = BossMoves.leg(walk, 0.52, 0.8)
	var gr: Array = BossMoves.leg(walk + 0.5, 0.52, 0.8)
	var st: float = cos(walk * TAU)
	match p:
		"slam": # 双拳举过头 → 0.85 秒砸下
			var k: Array = BossRig._key([[0.0, 0.0, 0.0, 0.0, 0.0], [0.34, -2.5, -0.28, -0.5, 0.0], [0.76, -2.75, -0.38, -0.6, 0.02], [0.87, -0.75, 0.66, -0.15, -0.07], [1.25, -0.7, 0.60, -0.2, -0.06], [1.8, 0.0, 0.0, 0.0, 0.0]], t, "ohihs")
			return _r({"chest": Vector3(k[1], 0, 0), "head": Vector3(-k[1] * 0.7 - 0.15, 0, 0), "arm1L": Vector3(k[0], 0, -0.12), "arm1R": Vector3(k[0], 0, 0.12), "arm2L": Vector3(k[2], 0, -0.25), "arm2R": Vector3(k[2], 0, 0.25), "leg1L": Vector3(-0.25, 0, 0.12), "leg1R": Vector3(0.20, 0, -0.12), "leg2L": Vector3(0.35, 0, 0)}, Vector3(0, k[3], 0), 30.0)
		"rip": # 弯腰抠住地面 → 1.0 秒左右开弓往两边掰
			var k2: Array = BossRig._key([[0.0, 0.0, 0.0, 0.0, 0.0], [0.30, 0.78, -1.15, -0.10, -0.10], [0.90, 0.86, -1.20, -0.16, -0.12], [1.04, 0.10, -0.95, 1.35, 0.0], [1.45, 0.02, -0.80, 1.20, 0.0], [2.0, 0.0, 0.0, 0.0, 0.0]], t, "ohihs")
			var tr: float = sin(t * 46.0) * 0.03 * smoothstep(0.35, 0.9, t) * (1.0 - smoothstep(0.95, 1.05, t))
			return _r({"chest": Vector3(k2[0], tr, 0), "head": Vector3(-k2[0] * 0.75 - 0.1, tr * 2.0, 0), "arm1L": Vector3(k2[1], 0, k2[2]), "arm1R": Vector3(k2[1], 0, -k2[2]), "arm2L": Vector3(-0.25, 0, 0), "arm2R": Vector3(-0.25, 0, 0), "leg1L": Vector3(-0.45, 0, 0.20), "leg1R": Vector3(-0.45, 0, -0.20), "leg2L": Vector3(0.75, 0, 0), "leg2R": Vector3(0.75, 0, 0)}, Vector3(0, k2[3], 0), 30.0)
		"whip": # 拧身往后拉 → 甩出去，每 0.7 秒一下
			var c: float = fmod(t, 0.70)
			var s: float = 1.0 if int(t / 0.70) % 2 == 0 else -1.0
			var k3: Array = BossRig._key([[0.0, 0.0, -0.6], [0.36, 0.95, -1.9], [0.56, 1.05, -2.0], [0.68, -0.85, -1.2], [0.70, -0.85, -1.2]], c, "ohih")
			return _r({"chest": Vector3(0.10, k3[0] * s, 0), "head": Vector3(-0.2, -k3[0] * s * 0.7, 0), "arm1R": Vector3(k3[1] if s > 0.0 else -0.3, 0, -0.35), "arm1L": Vector3(k3[1] if s < 0.0 else -0.3, 0, 0.35), "arm2R": Vector3(-0.3, 0, 0), "arm2L": Vector3(-0.3, 0, 0), "leg1L": Vector3(-0.22, 0, 0.10), "leg1R": Vector3(0.22, 0, -0.10)}, Vector3(0, -0.02, 0), 30.0)
		"chop": # 右手刀举高 → 落下；左手指着要切的那半
			var k4: Array = BossRig._key([[0.0, 0.0, 0.0, 0.0], [0.30, -2.7, 0.55, -0.16], [0.70, -2.85, 0.65, -0.20], [0.80, -0.55, -0.50, 0.42], [1.10, -0.60, -0.42, 0.36], [1.6, 0.0, 0.0, 0.0]], t, "ohihs")
			return _r({"chest": Vector3(k4[2], k4[1], 0), "head": Vector3(-k4[2] * 0.8 - 0.1, -k4[1] * 0.8, 0), "arm1R": Vector3(k4[0], 0, 0.10), "arm2R": Vector3(-0.15, 0, 0), "arm1L": Vector3(-0.9, 0, 0.5), "arm2L": Vector3(-0.2, 0, 0), "leg1L": Vector3(-0.35, 0, 0.08), "leg1R": Vector3(0.30, 0, -0.08), "leg2L": Vector3(0.4, 0, 0)}, Vector3(0, -0.03, 0), 32.0)
		"offer": # 两手一摊：来，分你一半
			var u: float = smoothstep(0.0, 0.35, t)
			return _r({"chest": Vector3(-0.05 + 0.03 * b, 0.10 * sin(t * 1.4), 0), "head": Vector3(-0.22, 0.25 * sin(t * 1.4), 0.10 * sin(t * 2.8)), "arm1L": Vector3(-0.75 * u, 0, 0.85 * u), "arm1R": Vector3(-0.75 * u, 0, -0.85 * u), "arm2L": Vector3(-0.55 * u, 0, 0.35 * u), "arm2R": Vector3(-0.55 * u, 0, -0.35 * u), "handL": Vector3(0, 0, 0.5 * u), "handR": Vector3(0, 0, -0.5 * u)}, Vector3(0, 0.006 * b, 0), 16.0)
		"emo": # 蹲下去低头看手机，肩膀一抽一抽
			var d: float = smoothstep(0.0, 0.4, t)
			var sob: float = absf(sin(t * 5.2)) * 0.10 * d
			return _r({"chest": Vector3(0.55 * d + sob, 0, 0), "head": Vector3(0.30 * d, 0.05 * b, 0), "arm1L": Vector3(-1.05 * d, 0, -0.30 * d), "arm1R": Vector3(-1.05 * d, 0, 0.30 * d), "arm2L": Vector3(-0.85 * d, 0, -0.35 * d), "arm2R": Vector3(-0.85 * d, 0, 0.35 * d), "leg1L": Vector3(-1.05 * d, 0, 0.18), "leg1R": Vector3(-1.05 * d, 0, -0.18), "leg2L": Vector3(1.35 * d, 0, 0), "leg2R": Vector3(1.35 * d, 0, 0)}, Vector3(0, -0.13 * d, 0), 18.0)
		"tear": # 两手抓着自己胸口往两边撕（裂开那一下）
			var k5: Array = BossRig._key([[0.0, -0.4, 0.0, 0.0], [0.35, -1.25, -0.55, 0.22], [0.62, -1.30, -0.60, 0.26], [0.74, -0.70, 1.30, -0.30], [1.4, -0.55, 1.10, -0.22]], t, "ohis")
			return _r({"chest": Vector3(k5[2], sin(t * 50.0) * 0.03, 0), "head": Vector3(-0.35 - k5[2] * 0.4, 0, 0.06 * sin(t * 40.0)), "arm1L": Vector3(k5[0], 0, k5[1]), "arm1R": Vector3(k5[0], 0, -k5[1]), "arm2L": Vector3(-0.8 if t < 0.65 else -0.2, 0, 0), "arm2R": Vector3(-0.8 if t < 0.65 else -0.2, 0, 0), "leg1L": Vector3(-0.1, 0, 0.18), "leg1R": Vector3(-0.1, 0, -0.18)}, Vector3(0, -0.02, 0), 30.0)
		"hop": # 只剩半边：单脚蹦，胳膊甩着找平衡
			var h: float = absf(sin(t * 9.5))
			return _r({"chest": Vector3(0.12, 0.10 * sin(t * 9.5), 0.05 * sin(t * 9.5)), "head": Vector3(-0.25, 0, 0), "arm1L": Vector3(-0.5 - 0.7 * h, 0, 0.75 + 0.4 * h), "arm1R": Vector3(-0.5 - 0.7 * h, 0, -0.75 - 0.4 * h), "arm2L": Vector3(-0.5, 0, 0), "arm2R": Vector3(-0.5, 0, 0), "leg1L": Vector3(-0.35 + 0.35 * h, 0, 0.02), "leg1R": Vector3(-0.35 + 0.35 * h, 0, -0.02), "leg2L": Vector3(0.70 - 0.6 * h, 0, 0), "leg2R": Vector3(0.70 - 0.6 * h, 0, 0)}, Vector3(0, 0.05 * h, 0), 26.0)
		"clap": # 半边身子侧着往中间撞：胳膊伸到底
			return _r({"chest": Vector3(0.30, 0, 0), "head": Vector3(-0.4, 0, 0), "arm1L": Vector3(-1.45, 0, 0.45), "arm1R": Vector3(-1.45, 0, -0.45), "arm2L": Vector3(-0.1, 0, 0), "arm2R": Vector3(-0.1, 0, 0), "leg1L": Vector3(0.45, 0, 0), "leg1R": Vector3(0.45, 0, 0), "leg2L": Vector3(0.35, 0, 0), "leg2R": Vector3(0.35, 0, 0)}, Vector3(0, -0.02, 0), 30.0)
		"dizzy": # 被识破了：晃
			return _r({"chest": Vector3(0.18, 0.12 * sin(t * 3.0), 0.16 * sin(t * 4.1)), "head": Vector3(0.05 + 0.12 * cos(t * 4.1), 0, 0.22 * sin(t * 4.1)), "arm1L": Vector3(0.1, 0, 0.35 + 0.2 * sin(t * 4.1)), "arm1R": Vector3(0.1, 0, -0.35 + 0.2 * sin(t * 4.1)), "leg1L": Vector3(-0.1, 0, 0.12), "leg1R": Vector3(0.1, 0, -0.12)}, Vector3(0.02 * sin(t * 4.1), 0, 0), 16.0)
	# 待机：胸口大起大落、脖子左右拧；走路：一步一顿，肩膀跟着沉
	var crick: float = smoothstep(0.80, 0.98, sin(t * 0.8)) * 0.24 - smoothstep(0.80, 0.98, sin(t * 0.8 + PI)) * 0.24
	var w: Dictionary = {"hips": Vector3(0, -0.16 * st * go, 0.06 * sin(walk * TAU) * go), "chest": Vector3(0.05 + 0.045 * b + 0.12 * go, 0.24 * st * go, -0.05 * sin(walk * TAU) * go), "head": Vector3(-0.22 - 0.03 * b, -0.14 * st * go, crick * (1.0 - go)),
		"arm1L": Vector3(0.05 + 0.05 * b + 0.62 * st * go, 0, 0.10 + 0.05 * b), "arm1R": Vector3(0.05 + 0.05 * b - 0.62 * st * go, 0, -0.10 - 0.05 * b), "arm2L": Vector3(-0.20 - 0.35 * go, 0, 0), "arm2R": Vector3(-0.20 - 0.35 * go, 0, 0)}
	_legs(w, gl, gr, go)
	var dip: float = -0.35 * (1.0 - cos(minf(absf(gl[0]) if gl[3] else 9.0, absf(gr[0]) if gr[3] else 9.0))) * go
	return _r(w, Vector3(0, dip + 0.005 * b, 0), lerpf(12.0, 26.0, go))


# ============ 浣大侠：两手背在身后，刀拿在尾巴上 ============
static func daxia(p: String, t: float, walk: float, go: float) -> Dictionary:
	var b: float = sin(t * 1.7)
	var gl: Array = BossMoves.leg(walk, 0.75, 0.0)
	var gr: Array = BossMoves.leg(walk + 0.5, 0.75, 0.0)
	var o: Dictionary
	match p:
		"draw": # 压低身子转过半边，尾巴绷紧 → 0.62 秒尾巴横扫
			var k: Array = BossRig._key([[0.0, 0.0, 0.0, 0.0], [0.30, 0.85, 0.30, 0.9], [0.56, 0.95, 0.34, 1.0], [0.66, -0.75, 0.10, -1.1], [1.0, -0.55, 0.05, -0.8], [1.5, 0.0, 0.0, 0.0]], t, "ohihs")
			o = _r({"chest": Vector3(k[1], k[0] * 0.4, 0), "head": Vector3(-k[1] * 0.8 - 0.1, -k[0] * 0.5, 0), "hat": Vector3(0.10, 0, 0), "tail1": Vector3(-0.5, -k[2] * 0.9, 0), "tail2": Vector3(-0.3, -k[2] * 0.5, 0), "tail3": Vector3(0, -k[2] * 0.4, 0), "leg1L": Vector3(-0.4, 0, 0.1), "leg1R": Vector3(0.4, 0, -0.1)}, Vector3(0, -0.035 * absf(k[2]), 0), 30.0)
			o["dir2"] = Vector3(-0.9 * signf(k[2] + 0.01), 0.25, 0.4)
			return o
		"write": # 连着写字：身子一笔一转，尾巴当笔
			var a: float = t * 13.0
			o = _r({"chest": Vector3(0.30, 0.35 * sin(a), 0.10 * cos(a)), "head": Vector3(-0.35, -0.25 * sin(a), 0), "tail1": Vector3(-0.7, 0.7 * sin(a), 0), "tail2": Vector3(-0.4, 0.5 * sin(a - 0.7), 0), "tail3": Vector3(-0.3, 0.4 * sin(a - 1.3), 0), "leg1L": Vector3(-0.6, 0, 0.1), "leg1R": Vector3(0.6, 0, -0.1)}, Vector3(0, -0.02, 0), 26.0)
			o["dir2"] = Vector3(0.5 * sin(a), -0.75, 0.5)
			return o
		"sheathe": # 背过半边身，刀慢慢收回去，头不回
			var s: float = smoothstep(0.0, 0.7, t)
			o = _r({"chest": Vector3(-0.04, 0.10 * s, 0), "head": Vector3(0.12 * s, 0.12 * s, 0), "hat": Vector3(0.20 * s, 0, 0), "tail1": Vector3(0.1, 0.5 * (1.0 - s), 0), "tail2": Vector3(0.1, 0.4 * (1.0 - s), 0), "tail3": Vector3(0.25 * s, 0, 0)}, V0, 16.0)
			o["dir2"] = Vector3(-0.5, lerpf(0.5, -0.9, s), -0.2)
			o["yaw"] = 2.3 * s
			return o
		"wait": # 闭眼让你先出手：一动不动，只有尾巴尖在点地
			o = _r({"chest": Vector3(-0.05, 0, 0), "head": Vector3(0.16, 0, 0), "hat": Vector3(0.24, 0, 0), "tail1": Vector3(0.15, 0, 0), "tail2": Vector3(0.1, 0.10 * b, 0), "tail3": Vector3(0.35 * absf(sin(t * 3.0)), 0, 0)}, Vector3(0, 0.003 * b, 0), 12.0)
			o["dir2"] = Vector3(-0.35, -0.95, 0.0)
			return o
		"talk": # 讲道理：摇头晃脑，斗笠一颠一颠
			o = _r({"chest": Vector3(-0.08, 0.20 * sin(t * 2.4), 0), "head": Vector3(-0.22 + 0.10 * sin(t * 4.8), 0.25 * sin(t * 2.4 + 0.5), 0.10 * sin(t * 2.4)), "hat": Vector3(-0.10 + 0.08 * sin(t * 4.8 - 0.8), 0, 0), "tail1": Vector3(0, 0.35 * sin(t * 2.4 - 0.6), 0), "tail2": Vector3(0, 0.3 * sin(t * 2.4 - 1.2), 0), "tail3": Vector3(0.2, 0.3 * sin(t * 2.4 - 1.8), 0), "leg1R": Vector3(0.10, 0, -0.10)}, Vector3(0, 0.012 * absf(sin(t * 2.4)), 0), 14.0)
			o["dir2"] = Vector3(-0.3, 0.9, 0.2)
			return o
		"throw", "hat": # 低头转一整圈，把斗笠/飞刀甩出去
			var sp: float = smoothstep(0.30, 0.72, t)
			o = _r({"chest": Vector3(0.25 * sin(sp * PI), 0, 0), "head": Vector3(0.25 * smoothstep(0.0, 0.3, t) * (1.0 - sp) - 0.12, 0, 0), "tail1": Vector3(-0.5 * sin(sp * PI), 0, 0), "tail2": Vector3(-0.3 * sin(sp * PI), 0, 0), "leg1L": Vector3(-0.2, 0, 0.12), "leg1R": Vector3(0.2, 0, -0.12)}, Vector3(0, -0.03 * smoothstep(0.0, 0.3, t) * (1.0 - sp) + 0.05 * sin(sp * PI), 0), 28.0)
			o["dir2"] = Vector3(-0.9, 0.2, 0.3)
			o["spin"] = sp * TAU
			return o
		"gourd": # 仰头灌一口 → 0.72 秒往前喷
			var k6: Array = BossRig._key([[0.0, 0.0, 0.0], [0.32, -0.30, -0.45], [0.66, -0.34, -0.52], [0.78, 0.38, 0.05], [1.2, 0.30, 0.0], [1.6, 0.0, 0.0]], t, "ohihs")
			o = _r({"chest": Vector3(k6[0], 0, 0), "head": Vector3(k6[1], 0, 0), "hat": Vector3(-k6[0] * 0.5, 0, 0), "tail1": Vector3(k6[0] * 0.8, 0, 0), "tail2": Vector3(k6[0] * 0.6, 0, 0), "leg1L": Vector3(-0.15, 0, 0.12), "leg1R": Vector3(0.15, 0, -0.12)}, V0, 28.0)
			o["dir2"] = Vector3(-0.6, 0.7, 0.1)
			return o
		"leap": # 轻功：身子放平，衣服往后飘
			o = _r({"chest": Vector3(0.75, 0, 0), "head": Vector3(-0.60, 0, 0), "hat": Vector3(-0.25, 0, 0), "capL": Vector3(0.6, 0, 0.5), "capR": Vector3(0.6, 0, -0.5), "cloL": Vector3(0.5, 0, 0.4), "cloR": Vector3(0.5, 0, -0.4), "cloB1": Vector3(0.7, 0, 0), "tail1": Vector3(0.5, 0, 0), "tail2": Vector3(0.3, 0, 0), "leg1L": Vector3(0.9, 0, 0.05), "leg1R": Vector3(0.3, 0, -0.05)}, V0, 26.0)
			o["dir2"] = Vector3(-0.3, 0.2, -0.95)
			return o
		"dizzy": # 等半天没人打他，自己站不稳了
			o = _r({"chest": Vector3(0.10, 0.10 * sin(t * 3.0), 0.18 * sin(t * 4.3)), "head": Vector3(0.10 * cos(t * 4.3), 0, 0.20 * sin(t * 4.3)), "hat": Vector3(0.30, 0, 0.25 * sin(t * 4.3 - 0.6)), "tail1": Vector3(0.2, 0.3 * sin(t * 4.3), 0), "tail2": Vector3(0.2, 0, 0), "tail3": Vector3(0.3, 0, 0)}, Vector3(0.02 * sin(t * 4.3), 0, 0), 14.0)
			o["dir2"] = Vector3(-0.4, -0.9, 0.0)
			return o
	var mad: float = 1.0 if p == "rage" else 0.0
	var st: float = cos(walk * TAU)
	var hop: float = absf(sin(walk * TAU)) * go # 小短腿碎步，一颠一颠
	var w: Dictionary = {"hips": Vector3(0, -0.12 * st * go, 0.09 * sin(walk * TAU) * go), "chest": Vector3(0.02 * b + 0.20 * go, 0.14 * st * go, -0.05 * sin(walk * TAU) * go), "head": Vector3(-0.14 - 0.10 * go, 0.12 * sin(t * 0.7) - 0.08 * st * go, 0.04 * sin(t * 0.9)), "hat": Vector3(0.03 * b, 0, 0.03 * sin(walk * TAU * 2.0) * go),
		"tail1": Vector3(0.05, 0.18 * sin(t * 1.3) + 0.25 * st * go, 0), "tail2": Vector3(0.05, 0.22 * sin(t * 1.3 - 0.7), 0), "tail3": Vector3(0.10, 0.26 * sin(t * 1.3 - 1.4), 0),
		"leg1L": Vector3(gl[0] * go, 0, 0), "leg1R": Vector3(gr[0] * go, 0, 0), "footL": Vector3(-gl[0] * 0.5 * go, 0, 0), "footR": Vector3(-gr[0] * 0.5 * go, 0, 0)}
	o = _r(w, Vector3(0, 0.022 * hop + 0.004 * b, 0), lerpf(12.0, 28.0, go))
	o["dir2"] = Vector3(-0.45 + 0.1 * b, 0.85, -0.25) if mad < 0.5 else Vector3(-0.9, 0.35, 0.4)
	return o


# ============ 冰茶哥：运球不停手，重心一直在左右换 ============
## 球：f 是运了第几下，返回球的位置（身高算 1）
static func _bounce(f: float, x: float, z: float) -> Vector3:
	var u: float = absf(cos(fposmod(f, 1.0) * PI)) # 1 在手里，0 在地上
	return Vector3(x, lerpf(0.105, 0.40, 1.0 - (1.0 - u) * (1.0 - u)), z)


static func baller(p: String, t: float, walk: float, go: float) -> Dictionary:
	var b: float = sin(t * 2.3)
	var gl: Array = BossMoves.leg(walk, 0.60, 1.0)
	var gr: Array = BossMoves.leg(walk + 0.5, 0.60, 1.0)
	var o: Dictionary
	match p:
		"shoot": # 屈膝 → 0.22 秒起跳，后仰压腕
			var k: Array = BossRig._key([[0.0, -0.6, 0.20, -0.06, -1.4], [0.14, -1.7, 0.25, -0.08, -1.6], [0.30, -2.75, -0.22, 0.03, -0.35], [0.70, -2.85, -0.28, 0.02, -0.10], [1.2, -0.4, 0.0, 0.0, -0.6]], t, "sohs")
			o = _r({"chest": Vector3(k[1], 0.10, 0), "head": Vector3(-0.25 - k[1] * 0.5, 0, 0), "arm1R": Vector3(k[0], 0, 0.15), "arm2R": Vector3(k[3], 0, 0), "handR": Vector3(0.7 if t > 0.32 else -0.4, 0, 0), "leg1L": Vector3(-0.45, 0, 0.05), "leg2L": Vector3(0.8, 0, 0), "leg1R": Vector3(0.10, 0, -0.05), "leg2R": Vector3(0.45, 0, 0)}, Vector3(0, k[2], 0), 32.0)
			return o
		"dunk": # 单手举球，身子拉成一张弓 → 砸
			var up: float = smoothstep(0.0, 0.35, t)
			var dn: float = smoothstep(0.80, 0.90, t)
			o = _r({"chest": Vector3(-0.40 * up * (1.0 - dn) + 0.60 * dn, 0.35 * up * (1.0 - dn), 0), "head": Vector3(-0.15 - 0.4 * dn, 0, 0), "arm1R": Vector3(lerpf(-3.0 * up, -1.0, dn), 0, 0.10), "arm2R": Vector3(-0.35 * (1.0 - dn), 0, 0), "arm1L": Vector3(0.45 * up, 0, 0.75 * up), "leg1L": Vector3(-1.05 * up * (1.0 - dn), 0, 0.12), "leg2L": Vector3(1.30 * up * (1.0 - dn) + 0.4 * dn, 0, 0), "leg1R": Vector3(0.45 * up, 0, -0.12), "leg2R": Vector3(0.90 * up, 0, 0)}, Vector3(0, -0.06 * dn, 0), 28.0)
			return o
		"drink", "spray": # 仰头灌 → 0.70 秒前倾喷
			var k2: Array = BossRig._key([[0.0, 0.0, 0.0, 0.0], [0.26, -0.30, -0.95, -0.35], [0.64, -0.34, -1.05, -0.42], [0.78, 0.40, -0.15, -0.25], [1.3, 0.34, -0.10, -0.2], [1.8, 0.0, 0.0, 0.0]], t, "ohihs")
			o = _r({"chest": Vector3(k2[0], 0, 0), "head": Vector3(k2[2], 0, 0), "arm1L": Vector3(k2[1], 0, 0.20), "arm2L": Vector3(k2[1] * 0.35, 0, -0.25 * smoothstep(0.0, 0.3, t)), "handL": Vector3(-0.6 * smoothstep(0.1, 0.3, t), 0, 0), "arm1R": Vector3(0.15, 0, -0.2), "leg1L": Vector3(-0.12, 0, 0.05), "leg1R": Vector3(0.12, 0, -0.05)}, V0, 28.0)
			return o
		"hammer": # 抡篮筐：0.70 秒一扫，左右来回；第三下 0.8 秒竖砸
			var third: bool = t >= 1.55
			if third:
				var u: float = t - 1.55
				var kh: Array = BossRig._key([[0.0, -1.2, 0.0], [0.32, -2.8, -0.32], [0.72, -2.95, -0.38], [0.82, -0.70, 0.60], [1.3, -0.70, 0.52]], u, "ohis")
				o = _r({"chest": Vector3(kh[1], 0, 0), "head": Vector3(-kh[1] * 0.6 - 0.1, 0, 0), "arm1R": Vector3(kh[0], 0, 0.25), "arm1L": Vector3(kh[0], 0, -0.10), "arm2R": Vector3(-0.2, 0, 0), "leg1L": Vector3(-0.4, 0, 0.1), "leg1R": Vector3(0.35, 0, -0.1), "leg2L": Vector3(0.4, 0, 0)}, Vector3(0, -0.02, 0), 30.0)
				o["dir"] = Vector3(0.0, 0.95, -0.55) if u < 0.74 else Vector3(0.0, 0.05, 1.0)
			else:
				var c: float = fmod(t, 0.75)
				var s: float = 1.0 if t < 0.75 else -1.0
				var kk: Array = BossRig._key([[0.0, 0.7], [0.30, 1.05], [0.60, 1.15], [0.72, -1.05], [0.75, -1.05]], c, "ohih")
				o = _r({"chest": Vector3(0.12, kk[0] * s, 0), "head": Vector3(-0.2, -kk[0] * s * 0.75, 0), "arm1R": Vector3(-1.25, 0, -0.15), "arm2R": Vector3(-0.15, 0, 0), "leg1L": Vector3(-0.25, 0, 0.12), "leg1R": Vector3(0.25, 0, -0.12)}, Vector3(0, -0.02, 0), 30.0)
				o["dir"] = Vector3(kk[0] * s * -0.9, 0.18, 0.7)
			o["prop"] = 1.0
			o["grip"] = 0.22
			return o
		"catch": # 胸前传球：两手往前一送
			var k3: Array = BossRig._key([[0.0, -0.6, -1.3, 0.0], [0.30, -0.9, -1.7, -0.22], [0.52, -0.95, -1.8, -0.26], [0.62, -1.55, -0.05, 0.34], [1.0, -1.5, -0.1, 0.28], [1.5, 0.0, -0.4, 0.0]], t, "ohihs")
			return _r({"chest": Vector3(k3[2], 0, 0), "head": Vector3(-k3[2] * 0.7 - 0.1, 0, 0), "arm1R": Vector3(k3[0], 0, 0.30), "arm2R": Vector3(k3[1], 0, 0), "leg1L": Vector3(-0.45, 0, 0.05), "leg2L": Vector3(0.5, 0, 0), "leg1R": Vector3(0.35, 0, -0.05)}, Vector3(0, -0.03, 0), 30.0)
		"clock": # 绝杀读秒：压低重心原地运球，越来越快
			var f: float = t * 1.6 + t * t * 0.22
			var lr: float = sin(t * 2.6)
			o = _r({"hips": Vector3(0, 0, 0.14 * lr), "chest": Vector3(0.42, 0.30 * lr, -0.12 * lr), "head": Vector3(-0.55, -0.2 * lr, 0), "arm1R": Vector3(-0.35 - 0.25 * absf(cos(f * PI)), 0, -0.25), "arm2R": Vector3(-0.35, 0, 0), "arm1L": Vector3(-0.2, 0, 0.45), "leg1L": Vector3(-0.55, 0, 0.32), "leg1R": Vector3(-0.35, 0, -0.32), "leg2L": Vector3(0.75, 0, 0), "leg2R": Vector3(0.65, 0, 0)}, Vector3(0.03 * lr, -0.075, 0), 24.0)
			o["ball"] = ["handR", _bounce(f, -0.24, 0.10), 1.0]
			return o
		"taunt": # 食指转球
			o = _r({"hips": Vector3(0, 0, 0.08), "chest": Vector3(-0.08, 0.15 * b, -0.06), "head": Vector3(-0.20, 0.1, 0.12), "arm1R": Vector3(-2.5, 0, 0.0), "arm2R": Vector3(-0.35, 0, 0), "arm1L": Vector3(0.1, 0, 0.25), "leg1R": Vector3(0.12, 0, -0.10)}, Vector3(0.02, 0, 0), 18.0)
			o["ball"] = ["handR", Vector3(-0.12, 1.12, 0.05), 1.0]
			return o
		"dizzy":
			return _r({"chest": Vector3(0.15, 0.12 * sin(t * 3.0), 0.16 * sin(t * 4.1)), "head": Vector3(0.10 * cos(t * 4.1), 0, 0.22 * sin(t * 4.1)), "arm1L": Vector3(0.1, 0, 0.3), "arm1R": Vector3(0.2, 0, -0.4 + 0.2 * sin(t * 4.1)), "leg1L": Vector3(-0.1, 0, 0.08), "leg1R": Vector3(0.1, 0, -0.08)}, Vector3(0.02 * sin(t * 4.1), 0, 0), 16.0)
	# 待机和跑都在运球：站着时左右晃重心，跑起来球在身侧前面
	var st: float = cos(walk * TAU)
	var sway: float = sin(t * 3.0) * (1.0 - go)
	var f2: float = lerpf(t * 1.7, walk * 2.0, (1.0 if go > 0.5 else 0.0))
	var hand: float = absf(cos(fposmod(f2, 1.0) * PI))
	var w: Dictionary = {"hips": Vector3(0, -0.14 * st * go, 0.10 * sway + 0.05 * sin(walk * TAU) * go), "chest": Vector3(0.16 + 0.16 * go, 0.22 * st * go + 0.14 * sway, -0.08 * sway), "head": Vector3(-0.30 - 0.12 * go, -0.12 * st * go, 0.05 * sway),
		"arm1R": Vector3(-0.15 - 0.30 * hand, 0, -0.12), "arm2R": Vector3(-0.25 - 0.10 * hand, 0, 0), "handR": Vector3(0.35 * (1.0 - hand), 0, 0), "arm1L": Vector3(-0.05 + 0.25 * st * go, 0, 0.06)}
	_legs(w, gl, gr, go)
	if go < 0.5:
		w["leg1L"] = Vector3(-0.22 - 0.12 * sway, 0, 0.08)
		w["leg1R"] = Vector3(-0.10 + 0.12 * sway, 0, -0.08)
		w["leg2L"] = Vector3(0.30 + 0.2 * sway, 0, 0)
		w["leg2R"] = Vector3(0.25 - 0.2 * sway, 0, 0)
	var dip: float = -0.40 * (1.0 - cos(minf(absf(gl[0]) if gl[3] else 9.0, absf(gr[0]) if gr[3] else 9.0))) * go
	o = _r(w, Vector3(0.025 * sway, dip - 0.02 * (1.0 - go), 0), lerpf(16.0, 30.0, go))
	o["ball"] = ["handR", _bounce(f2, -0.27, 0.06 + 0.10 * go), 1.0]
	return o


# === 道具 ===
static func _part(st: SurfaceTool, mesh: Mesh, tf: Transform3D, col: Color) -> void:
	var a: Array = mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	for i: int in (a[Mesh.ARRAY_INDEX] as PackedInt32Array):
		st.set_color(col)
		st.set_normal((tf.basis * n[i]).normalized())
		st.add_vertex(tf * v[i])


static func _solid(st: SurfaceTool, px: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = ChunkBurst.toon(0.0, px)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _cyl(r0: float, r1: float, h: float, seg: int = 14) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.bottom_radius = r0
	c.top_radius = r1
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


static func _bx(s: Vector3) -> BoxMesh:
	var q := BoxMesh.new()
	q.size = s
	return q


## 尾巴上的刀：朝 +Z，长大约 1
static func katana() -> Node3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lie := Basis(Vector3.RIGHT, PI * 0.5) # 圆柱躺下来朝 +Z
	_part(st, _cyl(0.026, 0.024, 0.24, 8), Transform3D(lie, Vector3(0, 0, -0.02)), Color("#7a2a22"))
	_part(st, _cyl(0.062, 0.062, 0.018, 16), Transform3D(lie, Vector3(0, 0, 0.11)), Color("#e3b341"))
	# 刀身：一整条微微上翘的弧，刃口亮、刀背暗
	var n: int = 16
	for i: int in range(n):
		for s: float in [-1.0, 1.0]:
			var q: Array[Vector3] = []
			for j: int in [i, i + 1]:
				var u: float = float(j) / n
				var up: float = 0.11 * u * u
				var tip: float = 1.0 - smoothstep(0.86, 1.0, u)
				q.append(Vector3(0.0, up + 0.034 * tip, 0.12 + u * 0.88)) # 刀背
				q.append(Vector3(0.010 * s * tip, up + 0.004, 0.12 + u * 0.88))
				q.append(Vector3(0.0, up - 0.034 * tip, 0.12 + u * 0.88)) # 刃
			for tri: Array in [[0, 3, 4, 0], [0, 4, 1, 0], [1, 4, 5, 1], [1, 5, 2, 1]]:
				st.set_color(Color("#9fb4c6") if int(tri[3]) == 0 else Color("#f4fbff"))
				st.set_normal(Vector3(s, 0.35 if int(tri[3]) == 0 else -0.35, 0.0).normalized())
				for id: int in ([tri[0], tri[1], tri[2]] if s > 0.0 else [tri[0], tri[2], tri[1]]):
					st.add_vertex(q[id])
	var root := Node3D.new()
	root.add_child(_solid(st, 2.0))
	return root


## 飞出去的斗笠
static func hat(r: float) -> Node3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_part(st, _cyl(r, r * 0.05, r * 0.62, 18), Transform3D(Basis.IDENTITY, V0), Color("#f0b93a"))
	for i: int in range(9):
		var a: float = TAU * i / 9.0
		var d := Vector3(cos(a), 0, sin(a))
		_part(st, _bx(Vector3(0.05, 0.03, r * 1.08)), Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)) * Basis(Vector3.RIGHT, 0.56), d * r * 0.51 + Vector3.UP * r * 0.02), Color("#a8731c"))
	var root := Node3D.new()
	root.add_child(_solid(st, 2.4))
	return root


## 拔下来的篮筐：杆朝 +Z，筐在头上
static func hoop() -> Node3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lie := Basis(Vector3.RIGHT, PI * 0.5)
	_part(st, _cyl(0.045, 0.045, 1.35, 10), Transform3D(lie, Vector3(0, 0, 0.10)), Color("#c9ccd2"))
	_part(st, _bx(Vector3(0.86, 0.07, 0.60)), Transform3D(Basis.IDENTITY, Vector3(0, 0.02, 0.92)), Color("#f6efe0"))
	_part(st, _bx(Vector3(0.36, 0.075, 0.26)), Transform3D(Basis.IDENTITY, Vector3(0, 0.03, 0.86)), Color("#e0412a"))
	_part(st, _bx(Vector3(0.29, 0.08, 0.19)), Transform3D(Basis.IDENTITY, Vector3(0, 0.033, 0.86)), Color("#f6efe0"))
	var tor := TorusMesh.new()
	tor.inner_radius = 0.17
	tor.outer_radius = 0.21
	tor.rings = 18
	tor.ring_segments = 6
	_part(st, tor, Transform3D(lie, Vector3(0, 0.26, 0.74)), Color("#ff6a13"))
	for i: int in range(8): # 网
		var a: float = TAU * i / 8.0
		_part(st, _bx(Vector3(0.016, 0.016, 0.24)), Transform3D(Basis(Vector3.UP, 0.0), Vector3(cos(a) * 0.15, 0.26 + sin(a) * 0.15, 0.62)), Color("#fffaf0"))
	var root := Node3D.new()
	root.add_child(_solid(st, 2.4))
	return root


## 三维拖拉机：车头朝 +Z
static func tractor() -> Node3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side := Basis(Vector3.BACK, PI * 0.5) # 轮子侧躺
	var red := Color("#d8392b")
	_part(st, _bx(Vector3(1.05, 0.85, 1.7)), Transform3D(Basis.IDENTITY, Vector3(0, 1.15, 0.75)), red)
	_part(st, _bx(Vector3(0.85, 0.62, 0.10)), Transform3D(Basis.IDENTITY, Vector3(0, 1.12, 1.62)), Color("#2b2320"))
	_part(st, _bx(Vector3(1.35, 0.35, 1.5)), Transform3D(Basis.IDENTITY, Vector3(0, 0.95, -0.75)), red.darkened(0.2))
	_part(st, _bx(Vector3(1.55, 0.14, 1.55)), Transform3D(Basis.IDENTITY, Vector3(0, 2.75, -0.70)), Color("#f0c23a"))
	for q: Vector2 in [Vector2(0.65, -0.05), Vector2(-0.65, -0.05), Vector2(0.65, -1.35), Vector2(-0.65, -1.35)]:
		_part(st, _bx(Vector3(0.09, 1.65, 0.09)), Transform3D(Basis.IDENTITY, Vector3(q.x, 1.95, q.y)), Color("#3a3230"))
	_part(st, _cyl(0.09, 0.09, 1.0, 10), Transform3D(Basis.IDENTITY, Vector3(0.35, 2.0, 0.95)), Color("#3a3230"))
	for s: float in [-1.0, 1.0]:
		_part(st, _cyl(0.95, 0.95, 0.46, 18), Transform3D(side, Vector3(0.95 * s, 0.95, -0.75)), Color("#2b2624"))
		_part(st, _cyl(0.48, 0.48, 0.50, 14), Transform3D(side, Vector3(0.96 * s, 0.95, -0.75)), Color("#f0c23a"))
		_part(st, _cyl(0.52, 0.52, 0.34, 16), Transform3D(side, Vector3(0.78 * s, 0.52, 1.15)), Color("#2b2624"))
		_part(st, _cyl(0.24, 0.24, 0.38, 12), Transform3D(side, Vector3(0.79 * s, 0.52, 1.15)), Color("#f0c23a"))
		_part(st, _cyl(0.13, 0.13, 0.12, 12), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.32 * s, 1.35, 1.66)), Color("#fff2b8"))
	# 他爸：石头方脑袋
	_part(st, _bx(Vector3(0.70, 0.75, 0.50)), Transform3D(Basis.IDENTITY, Vector3(0, 1.45, -0.75)), Color("#5a4636"))
	_part(st, _bx(Vector3(0.62, 0.56, 0.52)), Transform3D(Basis.IDENTITY, Vector3(0, 2.12, -0.72)), Color("#8a9da3"))
	_part(st, _bx(Vector3(0.62, 0.10, 0.06)), Transform3D(Basis.IDENTITY, Vector3(0, 2.24, -0.44)), Color("#3a4448"))
	var root := Node3D.new()
	root.add_child(_solid(st, 2.6))
	return root
