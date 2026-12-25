class_name BossMoves
## 立体关底 Boss 的动作表：石膏大卫、底片先生、圆规死神。海浪鬼的在 boss_rig.gd 里。
## 返回 {w 骨头角度, hip 整体位移, fast 跟手速度, dir 道具朝向, grip 道具沿自身挪多少, prop 道具显示 0..1}
## 角度约定：手臂 x 负 = 往前抬，z 正 = 左臂往外张（右臂取反）；chest.y 负 = 右肩往后拉


## 走完一个循环（左右各一步）身子前进多少米。脚着地那段往后蹬的距离要正好抵掉，才不打滑
static func stride(kind: String, h: float) -> float:
	match kind:
		"plaster":
			return 1.75 # 一跳
		"negative":
			return 2.0 * 0.50 * h * sin(0.46) / 0.56
		"compass":
			return 4.0 * 0.197 * h * sin(0.62)
		"half":
			return 2.0 * 0.35 * h * sin(0.52) / 0.56
		"daxia":
			return 2.0 * 0.21 * h * sin(0.75) / 0.56
		"baller":
			return 2.0 * 0.40 * h * sin(0.60) / 0.56
	return 2.0 * 0.27 * h * sin(0.62) / 0.56


## 一条腿走路：u 是第几圈（小数部分），amp 大腿摆多大，knee 抬脚时膝盖弯多少。返回 [大腿, 膝盖, 脚, 是否着地]
static func leg(u: float, amp: float, knee: float) -> Array:
	u = fposmod(u, 1.0)
	if u < 0.56: # 着地：脚匀速往后，身子从脚上面越过去
		var k: float = u / 0.56
		var a: float = asin(lerpf(-1.0, 1.0, k) * sin(amp))
		var push: float = smoothstep(0.78, 1.0, k)
		return [a, 0.10 * sin(k * PI) + 0.30 * push, -a * 0.9 + 0.30 * push, true]
	var s: float = (u - 0.56) / 0.44 # 离地：先收膝盖，再往前甩，落地前伸直
	var a2: float = lerpf(amp, -amp, s * s * (3.0 - 2.0 * s))
	return [a2 - 0.30 * sin(s * PI), 0.30 * (1.0 - s) + knee * pow(sin(minf(s * 1.15, 1.0) * PI), 1.0), lerpf(0.35, -0.25, s) - a2 * 0.3, false]


## 边出招边走：把腿换成迈步，上半身不动
static func steps(w: Dictionary, gl: Array, gr: Array, go: float) -> void:
	for q: Array in [["leg1L", gl[0]], ["leg1R", gr[0]], ["leg2L", gl[1]], ["leg2R", gr[1]], ["footL", gl[2]], ["footR", gr[2]]]:
		w[q[0]] = (w.get(q[0], Vector3.ZERO) as Vector3).lerp(Vector3(q[1], 0, 0), go)


static func pose(kind: String, p: String, t: float, walk: float, go: float) -> Dictionary:
	match kind:
		"plaster":
			return _plaster(p, t, walk, go)
		"negative":
			return _negative(p, t, walk, go)
		"compass":
			return _compass(p, t, walk, go)
		"half":
			return OldMoves.half(p, t, walk, go)
		"daxia":
			return OldMoves.daxia(p, t, walk, go)
		"baller":
			return OldMoves.baller(p, t, walk, go)
	return {}


static func _plaster(p: String, t: float, walk: float, go: float) -> Dictionary:
	var b: float = sin(t * 2.0)
	match p:
		"thrust": # 侧身拉满 → 0.78 秒猛地捅出去
			var k: Array = BossRig._key([[0.0, 0.0, -0.3, -1.1, 0.0, 0.0], [0.34, -0.75, 0.75, -1.75, -0.10, -0.05], [0.74, -0.85, 0.85, -1.85, -0.12, -0.06], [0.84, 0.75, -1.45, -0.12, 0.34, 0.16], [1.05, 0.70, -1.38, -0.18, 0.30, 0.13], [1.6, 0.0, -0.3, -1.0, 0.0, 0.0]], t, "ohihs")
			return {"w": {"chest": Vector3(k[3], k[0], 0), "head": Vector3(-k[3] * 0.7, -k[0] * 0.85, 0), "arm1R": Vector3(k[1], 0, 0.10), "arm2R": Vector3(k[2], 0, 0), "arm1L": Vector3(-0.9 + k[1] * 0.35, 0, -0.55), "arm2L": Vector3(-0.8, 0, 0)},
				"hip": Vector3(0, 0, k[4]), "fast": 34.0, "dir": Vector3(0.10, -0.10, 1.0), "grip": 0.20, "prop": 1.0}
		"smash": # 双手举过头顶横着铅笔 → 0.93 秒橡皮头砸下来
			var down: float = smoothstep(0.80, 0.94, t)
			var k2: Array = BossRig._key([[0.0, -0.4, 0.0, -0.9, 0.0], [0.40, -2.65, -0.22, -0.45, 0.02], [0.82, -2.80, -0.30, -0.50, 0.05], [0.95, -0.95, 0.52, -0.25, -0.01], [1.30, -0.85, 0.46, -0.30, 0.0], [1.9, -0.3, 0.0, -0.9, 0.0]], t, "ohihs")
			return {"w": {"chest": Vector3(k2[1], 0, 0), "head": Vector3(-k2[1] * 0.8, 0, 0), "arm1R": Vector3(k2[0], 0, 0.30 + 0.25 * down), "arm1L": Vector3(k2[0], 0, -0.30 - 0.25 * down), "arm2R": Vector3(k2[2], 0, 0.15 + 0.35 * down), "arm2L": Vector3(k2[2], 0, -0.15 - 0.35 * down)},
				"hip": Vector3(0, k2[3], 0), "fast": 34.0, "dir": Vector3(1.0, 0.18, 0.0).lerp(Vector3(-0.15, 0.62, -0.75), down), "grip": lerpf(0.05, -0.16, down), "prop": 1.0, "mid": 1.0 - down * 0.4}
	var mad: float = 1.0 if p == "rage" else 0.0
	var u: float = fposmod(walk, 1.0) # 没有腿，整块底座一跳一跳地走：前 0.34 蹲住不动，后面腾空
	var fly: float = clampf((u - 0.34) / 0.66, 0.0, 1.0)
	var hop: float = 4.0 * fly * (1.0 - fly) * go
	var side: float = cos(walk * PI) * go
	var pin: float = ((0.17 - u) if u < 0.34 else lerpf(-0.17, 0.17, fly)) * stride("plaster", 1.0) / 5.2 * go
	var lean: float = (0.16 * sin(u / 0.34 * PI) if u < 0.34 else -0.10 * sin(fly * PI)) * go
	return {"w": {"hips": Vector3(0, 0, 0.07 * side), "chest": Vector3(0.03 * b + 0.06 * go + lean + 0.08 * mad, 0.10 * side + 0.05 * sin(t * 1.1), -0.05 * side + sin(t * 23.0) * 0.012 * mad), "head": Vector3(-0.10 - 0.03 * b, 0.12 * sin(t * 0.7), 0),
		"arm1R": Vector3(-0.42 - 0.25 * mad, 0, 0.12), "arm2R": Vector3(-1.12 - 0.04 * b, 0, 0), "arm1L": Vector3(0.12 - 0.75 * mad + 0.05 * b - 0.35 * lean * 4.0, 0, 0.05 + 0.40 * mad + 0.35 * hop), "arm2L": Vector3(-0.45 - 0.55 * mad, 0, 0)},
		"hip": Vector3(0, 0.075 * hop, pin), "fast": lerpf(14.0, 34.0, go), "dir": Vector3(-0.12 - 0.10 * side, 1.0, 0.12), "grip": 0.10, "prop": 1.0}


## 燕尾和胶片下摆：这里只给大方向，甩动交给弹簧（见 BossRig.SOFT）
static func _coat(t: float, go: float, open: float) -> Dictionary:
	var d: Dictionary = {}
	for s: Array in [["L", 1.0, 0.0], ["R", -1.0, 1.9]]:
		var w1: float = sin(t * 1.9 + float(s[2])) * 0.035
		d["coat1" + String(s[0])] = Vector3(0.05 * go, 0, float(s[1]) * (0.03 + open * 0.45 + w1))
		d["coat2" + String(s[0])] = Vector3(0.06 * go, 0, float(s[1]) * (open * 0.34 + sin(t * 1.9 + float(s[2]) - 0.9) * 0.06))
	d["coatB1"] = Vector3(0.10 * go + 0.03 * sin(t * 1.7) + 0.16 * open, 0, 0)
	d["coatB2"] = Vector3(0.12 * go + 0.05 * sin(t * 1.7 - 0.8) + 0.20 * open, 0, 0.04 * sin(t * 1.4))
	return d


static func _negative(p: String, t: float, walk: float, go: float) -> Dictionary:
	var b: float = sin(t * 1.8)
	var st: float = cos(walk * TAU)
	var gl: Array = leg(walk, 0.46, 0.85)
	var gr: Array = leg(walk + 0.5, 0.46, 0.85)
	var dip: float = -0.50 * (1.0 - cos(minf(absf(gl[0]) if gl[3] else 9.0, absf(gr[0]) if gr[3] else 9.0))) * go
	match p:
		"point": # 指着人，每拍一张身子一顿
			var r: float = pow(1.0 - fmod(t, 0.3) / 0.3, 3.0) * smoothstep(0.0, 0.5, t)
			var up: float = smoothstep(0.0, 0.22, t)
			var w: Dictionary = _coat(t, 0.0, 0.18 + 0.2 * r)
			w.merge({"chest": Vector3(0.10 - 0.12 * r, 0.42 * up, 0), "head": Vector3(-0.32 - 0.10 * r, -0.36 * up, 0.05 * b), "arm1R": Vector3(-1.52 * up + 0.10 * r, 0.12, 0.22), "arm2R": Vector3(-0.05 - 0.35 * r, 0, 0), "arm1L": Vector3(0.45, 0, 0.35), "arm2L": Vector3(-0.35, 0, 0),
				"leg1L": Vector3(-0.30, 0, 0.05), "leg1R": Vector3(0.22, 0, -0.05), "leg2L": Vector3(0.25, 0, 0)})
			steps(w, gl, gr, go)
			return {"w": w, "hip": Vector3(0, -0.012 + dip, 0.0), "fast": 24.0, "dir": Vector3.UP, "grip": 0.0, "prop": 0.0}
		"flash": # 高高举起闪光灯 → 1.0 秒按下
			var k: Array = BossRig._key([[0.0, 0.0, 0.0, 0.0], [0.30, -2.50, -0.18, 0.35], [0.92, -2.78, -0.26, 0.45], [1.02, -2.35, 0.26, 0.95], [1.30, -2.40, 0.18, 0.80], [2.0, -2.45, 0.0, 0.4]], t, "ohios")
			var w2: Dictionary = _coat(t, 0.0, k[2])
			w2.merge({"chest": Vector3(k[1], -0.10, 0.05), "head": Vector3(-0.30 - k[1] * 0.6, 0.10, 0.08), "arm1R": Vector3(k[0], 0, 0.28), "arm2R": Vector3(-0.30, 0, 0), "handR": Vector3(0.5, 0, 0), "arm1L": Vector3(-0.35, 0, 0.75), "arm2L": Vector3(-0.35, 0, 0.35), "leg1L": Vector3(-0.12, 0, 0.14), "leg1R": Vector3(0.10, 0, -0.12)})
			steps(w2, gl, gr, go)
			return {"w": w2, "hip": Vector3(0, -0.006 + dip, 0), "fast": 30.0, "dir": Vector3(0.0, 0.15, 1.0), "grip": 0.0, "prop": 1.0}
		"aim": # 导演取景：两只手在镜头前比一个框，人慢慢绕着走
			var w6: Dictionary = _coat(t, go * 0.5, 0.14)
			w6.merge({"chest": Vector3(0.10 + 0.02 * b, 0, 0), "head": Vector3(-0.30, 0.04 * sin(t * 1.4), 0.10 * sin(t * 0.9)), "arm1L": Vector3(-1.50, 0, 0.16), "arm1R": Vector3(-1.50, 0, -0.16), "arm2L": Vector3(-0.62, 0, -0.72), "arm2R": Vector3(-0.62, 0, 0.72), "handL": Vector3(-0.3, 0, 0.4), "handR": Vector3(-0.3, 0, -0.4),
				"leg1L": Vector3(-0.16, 0, 0.05), "leg1R": Vector3(0.14, 0, -0.05)})
			steps(w6, gl, gr, go)
			return {"w": w6, "hip": Vector3(0, -0.012 + dip, 0), "fast": 22.0, "dir": Vector3.UP, "grip": 0.0, "prop": 0.0}
		"glide": # 压低身子滑出去，两手往后甩，胶片从身后拖出来
			var dn: float = smoothstep(0.0, 0.22, t)
			var w7: Dictionary = _coat(t, 1.0, 0.35 * dn)
			w7.merge({"chest": Vector3(0.62 * dn, 0.10 * b, 0), "head": Vector3(-0.30 - 0.55 * dn, 0, 0), "arm1L": Vector3(0.85 * dn, 0, 0.42 * dn), "arm1R": Vector3(0.85 * dn, 0, -0.42 * dn), "arm2L": Vector3(-0.25, 0, 0), "arm2R": Vector3(-0.25, 0, 0),
				"leg1L": Vector3(-0.85 * dn, 0, 0.04), "leg2L": Vector3(0.95 * dn, 0, 0), "leg1R": Vector3(0.55 * dn, 0, -0.04), "leg2R": Vector3(0.30 * dn, 0, 0)})
			return {"w": w7, "hip": Vector3(0, -0.075 * dn, 0.02), "fast": 30.0, "dir": Vector3.UP, "grip": 0.0, "prop": 0.0}
		"whirl": # 每 0.85 秒：拧身蓄力 → 猛转一整圈，把胶片甩出去
			var c: float = fmod(t, 0.85)
			var turns: float = floorf(t / 0.85)
			var back: float = 0.75 * (1.0 - pow(1.0 - clampf(c / 0.42, 0.0, 1.0), 3.0))
			var go2: float = smoothstep(0.52, 0.86, c)
			var open: float = maxf(go2, 1.0 - smoothstep(0.0, 0.35, c) if turns > 0.0 else 0.0)
			var w5: Dictionary = _coat(t, 0.0, 0.25 + 0.75 * open)
			w5.merge({"chest": Vector3(0.12 - 0.20 * open, -0.35 * back * (1.0 - go2) + 0.30 * go2, 0), "head": Vector3(-0.30, 0.30 * back * (1.0 - go2), 0), "arm1L": Vector3(-0.35, 0, 0.15 + 1.25 * open), "arm1R": Vector3(-0.35, 0, -0.15 - 1.25 * open), "arm2L": Vector3(-0.9 + 0.75 * open, 0, 0), "arm2R": Vector3(-0.9 + 0.75 * open, 0, 0),
				"leg1L": Vector3(-0.10, 0, 0.10), "leg1R": Vector3(0.16, 0, -0.06), "leg2R": Vector3(0.35 * open, 0, 0)})
			return {"w": w5, "hip": Vector3(0, -0.035 * (1.0 - open) + 0.012 * open, 0), "fast": 26.0, "dir": Vector3.UP, "grip": 0.0, "prop": 0.0, "spin": turns * TAU - back + (TAU + back) * go2}
		"rage":
			var w3: Dictionary = _coat(t * 1.5, go * 0.5, 0.85)
			w3.merge({"chest": Vector3(-0.10 + 0.05 * b, 0.10 * st * go, 0), "head": Vector3(-0.28, 0.0, 0.10 * sin(t * 2.7)), "arm1L": Vector3(-0.55, 0, 1.05 + 0.08 * b), "arm1R": Vector3(-0.55, 0, -1.05 - 0.08 * b), "arm2L": Vector3(-0.75, 0, 0.75), "arm2R": Vector3(-0.75, 0, -0.75), "handL": Vector3(0, 0, 0.3), "handR": Vector3(0, 0, -0.3),
				"leg1L": Vector3(gl[0] * go, 0, 0.08 * (1.0 - go)), "leg1R": Vector3(gr[0] * go, 0, -0.08 * (1.0 - go)), "leg2L": Vector3(gl[1] * go, 0, 0), "leg2R": Vector3(gr[1] * go, 0, 0), "footL": Vector3(gl[2] * go, 0, 0), "footR": Vector3(gr[2] * go, 0, 0)})
			return {"w": w3, "hip": Vector3(0, 0.02 * b * (1.0 - go) + dip, 0), "fast": lerpf(14.0, 28.0, go), "dir": Vector3.UP, "grip": 0.0, "prop": 0.0}
	# 待机双手交叠在身前，头时不时歪一下找角度；走路迈长步
	var tilt: float = smoothstep(0.75, 0.95, sin(t * 0.9)) * 0.22 - smoothstep(0.75, 0.95, sin(t * 0.9 + 3.1)) * 0.18
	var w4: Dictionary = _coat(t, go, 0.08)
	var arm: float = 1.0 - go
	w4.merge({"hips": Vector3(0, -0.13 * st * go, 0.035 * sin(walk * TAU) * go), "chest": Vector3(0.02 * b + 0.10 * go, 0.26 * st * go, 0), "head": Vector3(-0.30, 0.10 * sin(t * 0.6) - 0.12 * st * go, tilt),
		"arm1L": Vector3(-0.42 * arm + 0.50 * st * go, 0, -0.10 * arm), "arm1R": Vector3(-0.42 * arm - 0.50 * st * go, 0, 0.10 * arm), "arm2L": Vector3(-0.55 * arm - 0.35 * go, 0, -0.62 * arm), "arm2R": Vector3(-0.55 * arm - 0.35 * go, 0, 0.62 * arm),
		"leg1L": Vector3(gl[0] * go, 0, 0), "leg1R": Vector3(gr[0] * go, 0, 0), "leg2L": Vector3(gl[1] * go, 0, 0), "leg2R": Vector3(gr[1] * go, 0, 0), "footL": Vector3(gl[2] * go, 0, 0), "footR": Vector3(gr[2] * go, 0, 0)})
	return {"w": w4, "hip": Vector3(0.010 * sin(walk * TAU) * go, dip, 0), "fast": lerpf(12.0, 28.0, go), "dir": Vector3.UP, "grip": 0.0, "prop": 0.0}


static func _compass(p: String, t: float, walk: float, go: float) -> Dictionary:
	var b: float = sin(t * 2.0)
	var flare := func(k: float, sway: float) -> Dictionary: # 斗篷下摆：k 张开多少
		return {"cloL": Vector3(0, 0, k * 0.55 + sin(t * 2.3) * sway), "cloR": Vector3(0, 0, -k * 0.55 + sin(t * 2.3 + 1.0) * sway), "cloB1": Vector3(k * 0.40 + sin(t * 2.0) * sway, 0, 0), "cloB2": Vector3(k * 0.45 + sin(t * 2.0 - 0.9) * sway * 1.6, 0, 0)}
	match p:
		"spin": # 蹲一下 → 整个身子以圆规脚为轴飞转，斗篷甩开
			var on: float = smoothstep(0.30, 0.75, t)
			var w: Dictionary = flare.call(on, 0.05)
			w.merge({"chest": Vector3(0.10, 0, 0), "head": Vector3(-0.15, 0, 0), "arm1L": Vector3(-0.35, 0, 0.35 + 0.75 * on), "arm1R": Vector3(-0.35, 0, -0.35 - 0.75 * on), "arm2L": Vector3(-0.2, 0, 0.15), "arm2R": Vector3(-0.2, 0, -0.15)})
			return {"w": w, "hip": Vector3(0, -0.03 * sin(clampf(t / 0.5, 0.0, 1.0) * PI), 0), "fast": 18.0, "dir": Vector3(-0.6, 0.35, 0.3), "dir2": Vector3(1.0, 0.12, 0.0), "grip": 0.0, "prop": 1.0, "spin": on * t * 15.0}
		"erase": # 每 1.35 秒抡一次板擦
			var c: float = fmod(t, 1.35)
			var k: Array = BossRig._key([[0.0, 0.0, -0.5, 0.0], [0.45, -0.7, -1.9, -0.05], [1.02, -0.8, -2.1, -0.08], [1.18, 0.75, -0.9, 0.30], [1.35, 0.4, -0.7, 0.15]], c, "ohis")
			var w2: Dictionary = flare.call(0.25 + 0.4 * absf(k[0]), 0.08)
			w2.merge({"chest": Vector3(k[2], k[0], 0), "head": Vector3(-k[2] * 0.7, -k[0] * 0.8, 0), "arm1R": Vector3(k[1], 0, -0.35), "arm2R": Vector3(-0.35, 0, 0), "arm1L": Vector3(-0.3, 0, 0.25), "arm2L": Vector3(-0.7, 0, 0)})
			return {"w": w2, "hip": Vector3(0, 0, k[2] * 0.3), "fast": 28.0, "dir": Vector3(-0.4, 0.2, 0.9), "dir2": Vector3(0.22, 1.0, 0.0), "grip": 0.0, "prop": 1.0}
		"flick": # 每 0.45 秒弹一颗粉笔头，脚下照走
			var c3: float = fmod(t, 0.45)
			var k3: Array = BossRig._key([[0.0, -0.25, -1.2, -1.5], [0.20, -0.55, -2.3, -1.9], [0.30, 0.45, -1.25, -0.15], [0.45, 0.0, -1.2, -1.2]], c3, "ois")
			var hf: float = fposmod(fposmod(walk, 1.0) * 2.0, 1.0)
			var ft: float = 1.0 if fposmod(walk, 1.0) < 0.5 else -1.0
			var tn: float = lerpf(-1.0, 1.0, hf * hf * (3.0 - 2.0 * hf)) * ft * 0.62
			var w8: Dictionary = flare.call(0.22 + 0.12 * go, 0.08)
			w8.merge({"chest": Vector3(0.05, k3[0] - tn * 0.75 * go, 0), "head": Vector3(-0.12, -k3[0] * 0.8, 0), "arm1R": Vector3(k3[1], 0, -0.15), "arm2R": Vector3(k3[2], 0, 0), "arm1L": Vector3(-0.3, 0, 0.25), "arm2L": Vector3(-0.7, 0, 0)})
			return {"w": w8, "hip": Vector3(0, 0.022 * sin(hf * PI) * go, 0), "fast": 30.0, "dir": Vector3(-0.4, 0.2, 0.9), "dir2": Vector3(0.12, 1.0, 0.05), "grip": 0.0, "prop": 0.0, "yaw": tn * go}
		"scythe": # 0.72 秒第一刀，之后每 0.62 秒反手一刀
			var i: float = floor((t + 0.52) / 0.62)
			var c2: float = fmod(t + 0.52, 0.62)
			var s: float = 1.0 if int(i) % 2 == 0 else -1.0
			var y: float = lerpf(1.0, -1.0, smoothstep(0.0, 0.16, c2)) * s
			var w3: Dictionary = flare.call(0.35, 0.08)
			w3.merge({"chest": Vector3(0.18, y * 0.85, 0), "head": Vector3(-0.15, -y * 0.7, 0), "arm1L": Vector3(-1.15, 0, -0.10), "arm2L": Vector3(-0.30, 0, 0), "arm1R": Vector3(0.25, 0, -0.45), "arm2R": Vector3(-0.4, 0, 0)})
			return {"w": w3, "hip": Vector3.ZERO, "fast": 30.0, "dir": Vector3(-0.8, 0.2, 0.2), "dir2": Vector3(y * 0.9, 0.05, 0.75), "grip": 0.0, "prop": 1.0}
	var mad: float = 1.0 if p == "rage" else 0.0
	var u: float = fposmod(walk, 1.0) # 圆规走路：前半圈钉住左脚、右脚划过去，后半圈反过来
	var half: float = fposmod(u * 2.0, 1.0)
	var foot: float = 1.0 if u < 0.5 else -1.0 # 钉住的是左脚(+x)还是右脚
	var turn: float = lerpf(-1.0, 1.0, half * half * (3.0 - 2.0 * half)) * foot * 0.62
	var st: float = sin(half * PI) * foot
	var w4: Dictionary = flare.call(0.10 + 0.55 * mad + 0.12 * go, 0.05 + 0.05 * mad)
	w4.merge({"hips": Vector3(0, 0, -0.11 * st * go), "chest": Vector3(0.03 * b + 0.08 * go, -turn * 0.75 * go, 0.05 * st * go), "head": Vector3(-0.10, 0.12 * sin(t * 0.8), 0.06 * sin(t * 1.1) + sin(t * 25.0) * 0.02 * mad),
		"arm1L": Vector3(-0.42 - 0.1 * mad, 0, 0.12 + 0.35 * mad), "arm2L": Vector3(-0.62, 0, 0), "arm1R": Vector3(-0.38 - 0.25 * mad + 0.04 * b, 0, -0.08 - 0.35 * mad), "arm2R": Vector3(-0.72, 0, 0)})
	return {"w": w4, "hip": Vector3(0, 0.022 * absf(st) * go + 0.006 * b, 0), "fast": lerpf(13.0, 24.0, go), "dir": Vector3(-0.35, 0.10, 0.9), "dir2": Vector3(0.10 + 0.06 * st * go, 1.0, 0.10), "grip": 0.0, "prop": 1.0, "yaw": turn * go}


## 左手的道具：只有圆规死神有（镰刀）
static func make_prop2(kind: String) -> Node3D:
	if kind == "daxia":
		return OldMoves.katana()
	return ChalkFx.scythe() if kind == "compass" else null


## 道具：plaster 铅笔 / negative 闪光灯 / compass 板擦
static func make_prop(kind: String, h: float) -> Node3D:
	match kind:
		"plaster":
			return PencilFx.pencil(h * 0.86)
		"compass":
			return ChalkFx.eraser(Vector3(1.05, 0.62, 0.55))
		"baller":
			return OldMoves.hoop()
		"negative":
			var root := Node3D.new()
			for q: Array in [[0.10, 0.10, 1.15, Vector3(0, -0.35, -0.05), Vector3.ZERO, Color("#14181c")], [0.46, 0.14, 0.28, Vector3(0, 0.40, 0.10), Vector3(PI * 0.5, 0, 0), Color("#efe8d2")], [0.15, 0.15, 0.10, Vector3(0, 0.40, 0.22), Vector3(PI * 0.5, 0, 0), Color("#14181c")]]:
				var c := CylinderMesh.new()
				c.top_radius = q[0]
				c.bottom_radius = q[1]
				c.height = q[2]
				c.radial_segments = 20
				var mi := MeshInstance3D.new()
				mi.mesh = c
				mi.position = q[3]
				mi.rotation = q[4]
				var m: ShaderMaterial = ChunkBurst.toon(0.0, 2.6, q[5])
				mi.material_override = m
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				root.add_child(mi)
			return root
	return null
