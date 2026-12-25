extends Control
## 只放打击声：同一串连打，先放改之前（每下一样），再放改之后（分轻重）。录像用：--write-movie
const SETS: Array = [["打警察", "police_hit", ""], ["打石头 Boss", "mat_stone", "atk_blunt"], ["打铁皮 Boss", "mat_metal", "atk_blunt"], ["砸木头", "wood_hit", ""]]
const TIERS: Array[int] = [0, 0, 1, 2, 0, 1, 1, 3]
const GAP: float = 0.34
var _t: float = -0.6
var _i: int = 0
var _plan: Array = [] # [时刻, 组, 第几下, 改之后]
var _now: Array = []
var _hot: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	SFX.set_fresh(true)
	Music.process_mode = Node.PROCESS_MODE_DISABLED
	for p: Node in Music.get_children():
		if p is AudioStreamPlayer:
			(p as AudioStreamPlayer).stop()
	var at: float = 0.0
	for s: int in range(SETS.size()):
		for after: int in [0, 1]:
			for k: int in range(TIERS.size()):
				_plan.append([at, s, k, after])
				at += GAP
			at += 0.75


func _process(delta: float) -> void:
	_t += delta
	_hot = maxf(0.0, _hot - delta * 5.0)
	queue_redraw()
	if _i >= _plan.size():
		if _t > float(_plan[-1][0]) + 0.8:
			get_tree().quit()
		return
	if _t < float(_plan[_i][0]):
		return
	_now = _plan[_i]
	_i += 1
	_hot = 1.0
	var d: Array = SETS[_now[1]]
	var tier: int = TIERS[_now[2]]
	if _now[3] == 0:
		SFX.play(d[1])
		if d[2] != "":
			SFX.play(d[2], -3.0)
	else:
		SFX.hit(d[1], tier)
		if d[2] != "":
			SFX.play("atk_heavy" if tier >= 2 else d[2], -3.0 + SFX.HIT_VOL[tier] * 0.7, SFX.HIT_PITCH[tier])


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#141012"))
	if _now.is_empty():
		return
	var f: Font = P5Theme.heavy_font()
	var on: bool = _now[3] == 1
	draw_string(f, Vector2(0, 170), SETS[_now[1]][0], HORIZONTAL_ALIGNMENT_CENTER, size.x, 64, P5Theme.CREAM)
	draw_string(f, Vector2(0, 250), "改之后：分轻重" if on else "改之前：每下一样", HORIZONTAL_ALIGNMENT_CENTER, size.x, 40, Color("#3fc6c0") if on else Color("#ff5a4e"))
	for k: int in range(TIERS.size()):
		var h: float = [70.0, 130.0, 220.0, 250.0][TIERS[k]] if on else 130.0
		var c := Color(0.32, 0.27, 0.28)
		if k < int(_now[2]):
			c = Color(0.55, 0.48, 0.46)
		elif k == int(_now[2]):
			c = P5Theme.RED.lerp(Color.WHITE, _hot * 0.6)
		draw_rect(Rect2(size.x * 0.5 - 380.0 + k * 97.0, 600.0 - h, 70.0, h), c)
