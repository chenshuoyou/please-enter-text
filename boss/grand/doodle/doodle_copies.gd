class_name DoodleCopies
extends RefCounted
## 「这个也是我画的！」：大魔王把她画过的关底 Boss 一个个叫出来，每人只上来放一招铺满全场的，放完就走。
## 这一局打过谁就叫谁，所以每一局的最后一战都不一样。

const HW := 18.0
const HD := 13.0
const LIST := {
	"石膏大卫": ["plaster/smash", "美术课画的石膏人！他会推柱子！", 5.0],
	"波普女王": ["pop/scream", "这个阿姨一喊，到处都是点点！", 4.6],
	"墨龙": ["dragon/head_awake", "我还画过一条龙！", 4.0],
	"格子巨人": ["grid/slam", "积木机器人！要站在白格子里！", 4.8],
	"疯月亮": ["moon/rage", "月亮会掉星星！", 5.0],
	"莲池夫人": ["lily/rise", "地板全是水！要站到荷叶上！", 4.8],
	"浪里恶鬼": ["wave/crash", "大浪来啦！快找空的地方！", 5.0],
	"底片先生": ["negative/flash", "他要拍照了！快躲进影子里！", 4.8],
	"圆规死神": ["compass/spin", "圆规画圈圈！", 4.8],
}

var b: Node3D # DoodleBoss


func _init(boss: Node3D) -> void:
	b = boss


## 这一局打过的；一个都没有（比如直接从最后一关开始测）就随便挑四个
static func roster() -> Array[String]:
	var out: Array[String] = []
	for k: String in StageRun.bosses_beaten:
		if LIST.has(k) and not out.has(k):
			out.append(k)
	if out.size() < 2:
		var all: Array = LIST.keys()
		all.shuffle()
		for k: String in all:
			if out.size() < 4 and not out.has(k):
				out.append(k)
	return out


## 叫 who 上场。返回这一招一共多少秒
func call_in(who: String) -> float:
	var q: Array = LIST[who]
	b._tell(q[1], 2.4)
	SFX.grand("", 0.0, 1.0, "beat_hat", 0.0, 0.7)
	match who:
		"石膏大卫": _plaster(q[0])
		"波普女王": _pop(q[0])
		"墨龙": _dragon()
		"格子巨人": _grid(q[0])
		"疯月亮": _moon(q[0])
		"莲池夫人": _cover(q[0], 0)
		"浪里恶鬼": _wave(q[0])
		"底片先生": _cover(q[0], 1)
		"圆规死神": _compass(q[0])
	return float(q[2])


## 一张蜡笔剪纸：先一笔笔涂出来，sec 秒后淡掉
func _guest(art: String, at: Vector3, tall: float, sec: float, flip: bool = false) -> MeshInstance3D:
	var tex: Texture2D = load("res://boss/art_boss/%s.png" % art)
	var w: float = tall * float(tex.get_width()) / float(tex.get_height())
	var mi: MeshInstance3D = DoodleGiant.board(tex, w, 5)
	(mi.mesh as QuadMesh).center_offset = Vector3(0.0, tall * 0.5, 0.0)
	DoodleGiant.put(mi, "hatch", 1.0)
	DoodleGiant.put(mi, "flip", flip)
	DoodleGiant.put(mi, "boil", 0.010)
	DoodleGiant.put(mi, "draw", 0.0)
	b.get_parent().add_child(mi)
	b._extras.append(mi)
	mi.global_position = GrandBoss._ground(at)
	mi.scale.y = PoliceSprite.VIEW_TALL
	var tw: Tween = mi.create_tween()
	tw.tween_method(func(k: float) -> void: DoodleGiant.put(mi, "draw", k), 0.0, 1.1, 0.45)
	tw.tween_interval(maxf(sec - 0.8, 0.1))
	tw.tween_method(func(k: float) -> void: DoodleGiant.put(mi, "fade", k), 1.0, 0.0, 0.3)
	tw.tween_callback(mi.queue_free)
	return mi


func _pop_scale(n: Node3D, big: float = 1.18) -> void:
	var tw: Tween = n.create_tween()
	tw.tween_property(n, "scale", Vector3(big, PoliceSprite.VIEW_TALL * big, 1.0), 0.08)
	tw.tween_property(n, "scale", Vector3(1.0, PoliceSprite.VIEW_TALL, 1.0), 0.18)


# --- 石膏大卫：六根柱子，先倒单数的，再倒双数的 ---
func _plaster(art: String) -> void:
	var g: Node3D = _guest(art, Vector3(0, 0, -11.0), 5.6, 4.2)
	for beat: int in range(2):
		b._after(0.5 + 1.35 * beat, func() -> void:
			if is_instance_valid(g):
				_pop_scale(g)
			for i: int in range(3):
				var x: float = -15.0 + 12.0 * i + 6.0 * beat
				_column(x, 1.25)
				b._zone(ExtraBossBase.Shape.RECT, Vector3(x, 0, -HD), Vector3.BACK, {"width": 4.6, "length": HD * 2.0}, 1.25, 17, "column", func(_l: bool) -> void:
					FX.add_trauma(0.28)
					FX.spawn_dust(Vector3(x, 0.4, 0.0), Vector3.UP, 18, Color("#efe9dc"), Vector3(1.6, 0.2, HD))
					if i == 0:
						SFX.grand("stone_split", 2.0, 0.8, "sledge_slam", 2.0, 0.7)
						SFX.grand("", 0.0, 1.0, "wall_concrete_break", 0.0, 0.8)))


func _column(x: float, sec: float) -> void:
	var root := Node3D.new()
	var shaft := CylinderMesh.new()
	shaft.top_radius = 1.45
	shaft.bottom_radius = 1.7
	shaft.height = HD * 2.0 - 1.6
	shaft.radial_segments = 14
	var body: MeshInstance3D = b._mesh(shaft, Color("#c3bba9"))
	body.position.y = shaft.height * 0.5
	root.add_child(body)
	for q: Array in [[0.4, 2.1], [shaft.height, 2.2]]:
		var cap: MeshInstance3D = b._box(Vector3(float(q[1]) * 2.0, 0.9, float(q[1]) * 2.0), Color("#a89f8c"))
		cap.position.y = float(q[0])
		root.add_child(cap)
	b.get_parent().add_child(root)
	b._extras.append(root)
	root.global_position = Vector3(x, 0.3, -HD - 0.4)
	root.scale = Vector3(1, 0.02, 1)
	var tw: Tween = root.create_tween()
	tw.tween_property(root, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(root, "rotation:x", 0.10, sec * 0.45)
	tw.tween_property(root, "rotation:x", PI * 0.5, sec * 0.55 - 0.3).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	tw.tween_interval(0.25)
	tw.tween_property(root, "position:y", -2.6, 0.35).set_ease(Tween.EASE_IN)
	tw.tween_callback(root.queue_free)


# --- 波普女王：满地网点，单双格轮着爆 ---
func _pop(art: String) -> void:
	var g: Node3D = _guest(art, Vector3(0, 0, -10.6), 5.0, 4.0)
	var cols := [Color("#ff4fa0"), Color("#ffe03a"), Color("#33b6ff")]
	for beat: int in range(3):
		b._after(0.4 + 0.95 * beat, func() -> void:
			if is_instance_valid(g):
				_pop_scale(g)
			for iz: int in range(4):
				for ix: int in range(6):
					if (ix + iz + beat) % 2 == 0:
						continue
					var at := Vector3(-15.0 + 6.0 * ix, 0, -9.75 + 6.5 * iz)
					b._zone(ExtraBossBase.Shape.CIRCLE, at, Vector3.FORWARD, {"radius": 3.0, "tint": Color("#e01f7a")}, 1.0, 15, "dot", func(_l: bool) -> void:
						_disc(at, 2.9, cols[beat]))
			b._after(1.0, func() -> void:
				FX.add_trauma(0.3)
				SFX.play("beat_kick", 3.0, 1.0 + 0.15 * beat)))


func _disc(at: Vector3, r: float, col: Color) -> void:
	var cy := CylinderMesh.new()
	cy.top_radius = r
	cy.bottom_radius = r
	cy.height = 0.05
	var n: MeshInstance3D = b._mesh(cy, col, true)
	b.get_parent().add_child(n)
	b._extras.append(n)
	n.global_position = at + Vector3.UP * 0.16
	n.scale = Vector3(0.6, 1, 0.6)
	var tw: Tween = n.create_tween()
	tw.tween_property(n, "scale", Vector3(1.05, 1, 1.05), 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(n, "scale", Vector3(0.01, 1, 0.01), 0.28).set_ease(Tween.EASE_IN)
	tw.tween_callback(n.queue_free)


# --- 墨龙：横着冲过去，再冲回来，第三次从正中间过 ---
func _dragon() -> void:
	for i: int in range(3):
		b._after(0.35 + 0.85 * i, func() -> void:
			var right: bool = i % 2 == 0
			var z: float = clampf(b._pp().z, -HD + 2.6, HD - 2.6)
			var dir: Vector3 = Vector3.RIGHT if right else Vector3.LEFT
			var from := Vector3(-HW if right else HW, 0, z)
			b._zone(ExtraBossBase.Shape.RECT, from, dir, {"width": 5.2, "length": HW * 2.0}, 1.0, 17, "dragon", func(_l: bool) -> void:
				b._stroke(from, dir, HW * 2.0, 4.0, Color(0.06, 0.06, 0.08, 0.8), 0.9)
				FX.add_trauma(0.35)
				SFX.grand("giant_growl", 2.0, 1.15, "muscle_dog_roar", 1.0, 0.8))
			_dragon_run(z, right, 0.78, 0.5))


func _dragon_run(z: float, right: bool, wait: float, sec: float) -> void:
	var root := Node3D.new()
	b.get_parent().add_child(root)
	b._extras.append(root)
	var s: float = 1.0 if right else -1.0
	for q: Array in [["head_awake", 0.0, 5.4], ["body", -4.4, 3.8], ["body", -8.0, 3.5], ["body", -11.4, 3.1], ["tail", -15.0, 2.7]]:
		var tex: Texture2D = load("res://boss/art_boss/dragon/%s.png" % q[0])
		var mi: MeshInstance3D = DoodleGiant.board(tex, float(q[2]) * tex.get_width() / tex.get_height(), 5)
		DoodleGiant.put(mi, "hatch", 1.0)
		DoodleGiant.put(mi, "boil", 0.012)
		# 头朝右画的；身子和尾巴接在后面
		DoodleGiant.put(mi, "flip", not right)
		root.add_child(mi)
		mi.position = Vector3(float(q[1]) * s, 2.2, -0.02 * float(q[1]))
		mi.scale.y = PoliceSprite.VIEW_TALL
	root.global_position = Vector3(-34.0 * s, 0.2, z)
	var tw: Tween = root.create_tween()
	tw.tween_interval(wait)
	tw.tween_property(root, "global_position:x", 40.0 * s, sec)
	tw.tween_callback(root.queue_free)


# --- 格子巨人：满地彩格子，只有白的能站 ---
func _grid(art: String) -> void:
	var g: Node3D = _guest(art, Vector3(0, 0, -11.2), 5.4, 4.2)
	for beat: int in range(3):
		b._after(0.35 + 1.15 * beat, func() -> void:
			if is_instance_valid(g):
				_pop_scale(g)
			# 每两列必有白格子，走两步就能到
			var safe: Array[int] = []
			for c: int in range(6):
				safe.append(c * 10 + randi() % 4)
				if c % 2 == beat % 2:
					safe.append(c * 10 + randi() % 4)
			for ix: int in range(6):
				for iz: int in range(4):
					if safe.has(ix * 10 + iz):
						continue
					var at := Vector3(-15.0 + 6.0 * ix, 0, -9.75 + 6.5 * iz)
					var col: Color = [Color("#e2231a"), Color("#1f4fd0"), Color("#f7cf1d")][(ix + iz * 2 + beat) % 3]
					b._zone(ExtraBossBase.Shape.RECT, at + Vector3(0, 0, -3.0), Vector3.BACK, {"width": 5.6, "length": 6.0, "tint": col}, 1.1, 16, "cell", func(_l: bool) -> void:
						_tile(at, col))
			b._after(1.1, func() -> void:
				FX.add_trauma(0.3)
				SFX.grand("paper_slam", -2.0, 1.1, "stamp_slam", 1.0, 0.9)))


func _tile(at: Vector3, col: Color) -> void:
	var n: MeshInstance3D = b._box(Vector3(5.5, 0.5, 5.9), col)
	b.get_parent().add_child(n)
	b._extras.append(n)
	n.global_position = at + Vector3.DOWN * 0.3
	var tw: Tween = n.create_tween()
	tw.tween_property(n, "position:y", n.position.y + 0.75, 0.07)
	tw.tween_interval(0.12)
	tw.tween_property(n, "position:y", n.position.y - 0.7, 0.25).set_ease(Tween.EASE_IN)
	tw.tween_callback(n.queue_free)


static var _star_mesh: ArrayMesh


static func _star() -> ArrayMesh:
	if _star_mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i: int in range(10):
			for v: Vector3 in [Vector3.ZERO, _tip(i), _tip(i + 1)]:
				st.set_normal(Vector3.BACK)
				st.add_vertex(v)
		_star_mesh = st.commit()
	return _star_mesh


static func _tip(i: int) -> Vector3:
	var a: float = TAU * i / 10.0
	return Vector3(sin(a), cos(a), 0.0) * (1.25 if i % 2 == 0 else 0.55)


# --- 疯月亮：三条星星旋臂从中间一路转出来 ---
func _moon(art: String) -> void:
	_guest(art, Vector3(0, 0, -10.8), 5.2, 4.4)
	var a0: float = randf() * TAU
	var way: float = 1.0 if randf() < 0.5 else -1.0
	var mid: Vector3 = b._inside(b._pp() * 0.5, 4.0)
	for i: int in range(13):
		b._after(0.4 + 0.17 * i, func() -> void:
			for arm: int in range(3):
				var a: float = a0 + way * 0.42 * i + TAU * arm / 3.0
				var at: Vector3 = mid + Vector3(sin(a), 0, cos(a)) * (1.2 + 1.35 * i)
				if absf(at.x) > HW - 0.5 or absf(at.z) > HD - 0.5:
					continue
				var n: MeshInstance3D = b._mesh(_star(), Color("#ffc21f"), true)
				n.rotation = Vector3(-0.7, 0.0, randf() * TAU)
				b._drop(n, at + Vector3.UP * 0.6, 0.9, 13.0)
				b._zone(ExtraBossBase.Shape.CIRCLE, at, Vector3.FORWARD, {"radius": 1.9, "tint": Color("#ff9a1f")}, 0.9, 14, "star", func(_l: bool) -> void:
					FX.spawn_sparks(at + Vector3.UP * 0.3, Vector3.UP, 8, Color("#ffd23f"))
					if arm == 0:
						SFX.play("glass_hit", -4.0, 1.2 + 0.04 * i)))


# --- 莲池夫人涨水 / 底片先生曝光：全场都打，只有几个圈里安全 ---
func _cover(art: String, kind: int) -> void:
	_guest(art, Vector3(0, 0, -11.0), 5.4, 4.0)
	b._after(0.5, func() -> void:
		b._cover_round(kind, 3, 2.7, 20, "water" if kind == 0 else "photo", "glass_break" if kind == 1 else "land_thud"))


# --- 浪里恶鬼：一排大浪横扫，只留一条空道，来两回 ---
func _wave(art: String) -> void:
	_guest(art, Vector3(-9.0 if b._pp().x > 0.0 else 9.0, 0, -10.8), 5.4, 4.4)
	var last: int = clampi(int((b._pp().z + HD) / 6.5), 0, 3)
	for beat: int in range(2):
		# 空道就在旁边一格，跑得到
		var gap: int = last + (1 if last < 1 or (last < 3 and randf() < 0.5) else -1)
		last = gap
		var right: bool = beat == 0
		b._after(0.45 + 1.75 * beat, func() -> void:
			var s: float = 1.0 if right else -1.0
			for k: int in range(4):
				if k == gap:
					continue
				var z: float = -HD + 3.25 + 6.5 * k
				b._zone(ExtraBossBase.Shape.RECT, Vector3(-HW * s, 0, z), Vector3.RIGHT * s, {"width": 6.3, "length": HW * 2.0, "tint": Color("#1f63c8")}, 1.35, 18, "wave")
				_surf(z, s, 1.05, 0.62)
			b._after(1.2, func() -> void:
				FX.add_trauma(0.45)
				SFX.grand("arm_sweep", 2.0, 0.75, "bomb_jump_whoosh", 3.0, 0.6)))


func _surf(z: float, s: float, wait: float, sec: float) -> void:
	var root := Node3D.new()
	b.get_parent().add_child(root)
	b._extras.append(root)
	var tex: Texture2D = load("res://boss/art_boss/wave/claw.png")
	for i: int in range(2):
		var mi: MeshInstance3D = DoodleGiant.board(tex, 8.4, 5)
		DoodleGiant.put(mi, "hatch", 1.0)
		DoodleGiant.put(mi, "boil", 0.014)
		DoodleGiant.put(mi, "flip", s < 0.0)
		root.add_child(mi)
		mi.position = Vector3(-5.0 * i * s, 2.4, -0.5 + 1.2 * i)
	root.global_position = Vector3(-28.0 * s, 0.0, z)
	var tw: Tween = root.create_tween()
	tw.tween_interval(wait)
	tw.tween_property(root, "global_position:x", 30.0 * s, sec)
	tw.tween_callback(root.queue_free)


# --- 圆规死神：以主角为圆心，里圈、中圈、外圈，再回里圈 ---
func _compass(art: String) -> void:
	_guest(art, Vector3(0, 0, -10.8), 5.0, 4.2)
	var c: Vector3 = b._inside(b._pp(), 5.0)
	var rings := [[0.0, 5.0], [5.0, 10.5], [10.5, 17.0], [0.0, 5.0]]
	for i: int in range(rings.size()):
		var q: Array = rings[i]
		b._after(0.4 + 0.75 * i, func() -> void:
			ChalkFx.circle(b.get_parent() as Node3D, c, float(q[1]), 0.6, 0.4, Color("#3b3170"))
			b._zone(ExtraBossBase.Shape.RING, c, Vector3.FORWARD, {"radius": q[1], "inner": q[0]}, 1.0, 16, "ring", func(_l: bool) -> void:
				FX.spawn_landing_ring(c, float(q[1]))
				FX.add_trauma(0.25)
				SFX.play("katana_slash", 1.0, 0.7 + 0.1 * i)))
