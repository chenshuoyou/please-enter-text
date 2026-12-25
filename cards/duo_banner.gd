class_name DuoBanner
extends CanvasLayer
## 两张搭档塔罗凑齐时的横幅：两张牌从两边撞到一起，报出合体名。不暂停。

const DUR: float = 2.9
const HIT_AT: float = 0.26

var _queue: Array[int] = []
var _pair: int = -1
var _t: float = 0.0
var _view: Control
var _build: BuildState = null


func _ready() -> void:
	layer = 9
	process_mode = Node.PROCESS_MODE_ALWAYS
	_view = Control.new()
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.add_to_group(&"no_skin")
	_view.draw.connect(_paint)
	add_child(_view)
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	if RunState.build != _build and RunState.build != null:
		_build = RunState.build
		_build.duo_unlocked.connect(func(i: int) -> void: _queue.append(i))
	if _pair < 0:
		if _queue.is_empty() or _is_covered():
			return
		_pair = _queue.pop_front()
		_t = 0.0
		SFX.play("card_shatter", 0.0, 0.8)
	var rdt: float = delta / maxf(Engine.time_scale, 0.05) if not get_tree().paused else delta
	var before: float = _t
	_t += rdt
	if before < HIT_AT and _t >= HIT_AT:
		SFX.play("card_gold", 2.0)
		FX.add_trauma(0.5)
	if _t > DUR:
		_pair = -1
	_view.queue_redraw()


## 正在选卡、开牌、暂停时先等着，别叠在一起
func _is_covered() -> bool:
	if get_tree().paused or (_build != null and _build.is_choice_open()):
		return true
	if StageRun.active and is_instance_valid(StageHud.current) and StageHud.current.is_toasting():
		return true
	var sc: Node = get_tree().current_scene
	if sc != null and sc.has_method("get_tarot_overlay"):
		var ov: Node = sc.call("get_tarot_overlay")
		return ov != null and bool(ov.call("is_playing"))
	return false


func _paint() -> void:
	if _pair < 0:
		return
	var p: Array = ArcanaDefs.PAIRS[_pair]
	var sz: Vector2 = _view.size
	var c := Vector2(sz.x * 0.5, sz.y * 0.36)
	var inn: float = pow(clampf(_t / HIT_AT, 0.0, 1.0), 2.2)
	var out: float = clampf((DUR - _t) / 0.28, 0.0, 1.0)
	var after: float = maxf(0.0, _t - HIT_AT)
	# 斜条底
	var w: float = sz.x * 0.62 * minf(1.0, after * 6.0)
	if after > 0.0:
		_view.draw_colored_polygon(PackedVector2Array([c + Vector2(-w, -46.0), c + Vector2(w, -82.0), c + Vector2(w, 66.0), c + Vector2(-w, 104.0)]), Color(0.05, 0.04, 0.05, 0.9 * out))
		_view.draw_line(c + Vector2(-w, -46.0), c + Vector2(w, -82.0), Color(Palette.WEAPON_EVOLVED_GOLD, out), 5.0)
		_view.draw_line(c + Vector2(-w, 104.0), c + Vector2(w, 66.0), Color(Palette.WEAPON_EVOLVED_GOLD, out), 5.0)
		# 撞开的金色放射线
		for i: int in range(18):
			var ang: float = TAU * i / 18.0 + 0.1
			var r0: float = 60.0 + 300.0 * minf(1.0, after * 3.0)
			_view.draw_line(c + Vector2.from_angle(ang) * r0 * 0.55, c + Vector2.from_angle(ang) * r0 * (1.0 + 0.25 * float(i % 3)), Color(1.0, 0.86, 0.4, clampf(0.9 - after * 1.6, 0.0, 1.0)), 7.0)
	var shake: float = sin(after * 80.0) * 7.0 * maxf(0.0, 1.0 - after * 3.5) if after > 0.0 else 0.0
	for k: int in range(2):
		var s: float = -1.0 if k == 0 else 1.0
		var x: float = lerpf(sz.x * 0.75, 62.0, inn) - 12.0 * maxf(0.0, 1.0 - after * 6.0) * float(after > 0.0)
		var at := c + Vector2(s * x + shake, 4.0)
		_view.draw_set_transform(at, s * lerpf(1.2, 0.10, inn), Vector2.ONE * lerpf(1.35, 1.0, inn))
		var r := Rect2(-59.0, -86.0, 118.0, 172.0)
		_view.draw_rect(r.grow(6.0), Color(Palette.WEAPON_EVOLVED_GOLD, out))
		_view.draw_rect(r.grow(3.0), Color(TarotFaceDrawer.INK, out))
		_view.draw_texture_rect(ArcanaDefs.get_thumb(int(p[k])), r, false, Color(1, 1, 1, out))
		if after > 0.0:
			_view.draw_rect(r, Color(1.0, 1.0, 1.0, maxf(0.0, 1.0 - after * 4.0)))
	_view.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if after <= 0.0:
		return
	var f: Font = P5Theme.heavy_font()
	var names: String = "%s × %s" % [ArcanaDefs.get_arcana_def(int(p[0]))["name"], ArcanaDefs.get_arcana_def(int(p[1]))["name"]]
	var k2: float = clampf(after / 0.16, 0.0, 1.0)
	_line(f, names, c + Vector2(0.0, -112.0), 24, Color(P5Theme.CREAM, out * k2))
	_line(f, String(p[2]) + "！", c + Vector2(0.0, 134.0), roundi(lerpf(110.0, 60.0, k2)), Color(Palette.WEAPON_EVOLVED_GOLD, out * k2))
	_line(f, String(p[3]), c + Vector2(0.0, 182.0), 20, Color(P5Theme.WHITE, out * k2))


func _line(f: Font, s: String, at: Vector2, fs: int, col: Color) -> void:
	var w: float = f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs).x
	var p := at + Vector2(-w * 0.5, float(fs) * 0.36)
	_view.draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, maxi(6, fs / 5), Color(P5Theme.BLACK, col.a))
	_view.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, col)
