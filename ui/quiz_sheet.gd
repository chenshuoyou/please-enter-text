class_name QuizSheet
extends Control
## 圆规死神「当堂测验」的答题纸：题目、三个选项、倒计时都贴在屏幕上，不用跑去 Boss 旁边看题。
## 每个选项下面有箭头，实时指向场上那个圈；人站进哪个圈，哪个选项就亮起来。

const W: float = 600.0
const H: float = 176.0
const PAPER := Color("#fbf6e4")
const LINE := Color("#a9c7dc")
const INK := Color("#22242c")
const RED := Color("#d3222e")
const BLUE := Color("#2457b8")

static var busy_until: int = 0 # 正在答题（毫秒时刻）：地上的乘除圈先收起来，免得和答案圈搞混

var _q: String = ""
var _no: String = ""
var _opts: Array[int] = []
var _at: Array[Vector3] = []
var _ans: int = 0
var _sec: float = 1.0
var _t: float = 0.0
var _done: float = -1.0 # 交卷以后过了多久
var _ok: bool = false
var _picked: int = -1
var _player: Node3D
var _big: Font
var _small: Font


static func open(host: Node, player: Node3D, no: String, q: String, opts: Array[int], at: Array[Vector3], ans: int, sec: float) -> QuizSheet:
	var layer := CanvasLayer.new()
	layer.layer = 11
	host.add_child(layer)
	var s := QuizSheet.new()
	s._player = player
	s._no = no
	s._q = q
	s._opts = opts
	s._at = at
	s._ans = ans
	s._sec = sec
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s._big = P5Theme.serif_heavy_font()
	s._small = P5Theme.heavy_font()
	layer.add_child(s)
	busy_until = Time.get_ticks_msec() + int(sec * 1000.0) + 1300
	return s


func judge(ok: bool) -> void:
	_ok = ok
	_done = 0.0


func _standing() -> int:
	if is_instance_valid(_player):
		for i: int in range(_at.size()):
			if Vector2(_player.global_position.x - _at[i].x, _player.global_position.z - _at[i].z).length() <= CompassBoss.RING + 0.1:
				return i
	return -1


func _process(delta: float) -> void:
	_t += delta
	if _done >= 0.0:
		_done += delta
	else:
		_picked = _standing()
	if _done > 0.95 or _t > _sec + 2.0:
		get_parent().queue_free()
		return
	queue_redraw()


func _say(s: String, p: Vector2, f: Font, fs: int, col: Color, mid: bool = true) -> void:
	var w: float = f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs).x
	draw_string(f, p - Vector2(w * 0.5 if mid else 0.0, 0.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, col)


func _draw() -> void:
	var vp: Vector2 = get_viewport_rect().size
	var x: float = clampf(_t / 0.22, 0.0, 1.0) - 1.0
	var e: float = 1.0 + 2.4 * x * x * x + 1.4 * x * x # 从上边甩下来，过头一点再弹回
	if _done > 0.7:
		e *= 1.0 - clampf((_done - 0.7) / 0.22, 0.0, 1.0)
	var o := Vector2(vp.x * 0.5, lerpf(-H - 30.0, 16.0, e))
	draw_set_transform(o, -0.012)
	var r := Rect2(-W * 0.5, 0.0, W, H)
	draw_rect(Rect2(r.position + Vector2(6.0, 8.0), r.size), Color(0, 0, 0, 0.35))
	draw_rect(r.grow(3.0), INK)
	draw_rect(r, PAPER)
	for y: int in range(1, 6):
		draw_line(Vector2(-W * 0.5, 30.0 + 29.0 * y), Vector2(W * 0.5, 30.0 + 29.0 * y), Color(LINE, 0.55), 1.5)
	draw_line(Vector2(-W * 0.5 + 40.0, 0.0), Vector2(-W * 0.5 + 40.0, H), Color(RED, 0.45), 2.0)
	# 抬头和倒计时
	_say("当堂测验  %s" % _no, Vector2(-W * 0.5 + 52.0, 24.0), _small, 18, RED, false)
	_say("跑进正确答案的圈里", Vector2(W * 0.5 - 178.0, 24.0), _small, 17, Color(INK, 0.75), false)
	var left: float = clampf(1.0 - _t / _sec, 0.0, 1.0)
	draw_rect(Rect2(-W * 0.5, 30.0, W, 6.0), Color(INK, 0.15))
	draw_rect(Rect2(-W * 0.5, 30.0, W * left, 6.0), RED if left < 0.35 else BLUE)
	_say(_q, Vector2(0.0, 88.0), _big, 50, INK)
	# 三个选项
	var cam: Camera3D = get_viewport().get_camera_3d()
	for i: int in range(_opts.size()):
		var c := Vector2(-190.0 + 190.0 * float(i), 132.0)
		var on: bool = _picked == i
		var b := Rect2(c - Vector2(82.0, 28.0), Vector2(164.0, 56.0))
		draw_rect(b, Color("#ffe27a") if on else Color(1, 1, 1, 0.85))
		draw_rect(b, INK, false, 4.0 if on else 2.5)
		_say(str(_opts[i]), c + Vector2(20.0, 14.0), _small, 38, INK)
		_arrow(c + Vector2(-50.0, 0.0), i, cam, on)
		if _done >= 0.0 and _opts[i] == _ans:
			draw_arc(c + Vector2(20.0, 0.0), 40.0, -0.4, -0.4 + TAU * 1.06 * clampf(_done / 0.22, 0.0, 1.0), 40, RED, 5.0, true)
	if _done >= 0.0: # 批卷：红笔打钩或打叉
		var k: float = clampf(_done / 0.16, 0.0, 1.0)
		var m := Vector2(W * 0.5 - 62.0, 74.0)
		if _ok:
			draw_polyline(PackedVector2Array([m + Vector2(-34.0, 0.0), m + Vector2(-10.0, 24.0), m + Vector2(-10.0, 24.0).lerp(Vector2(40.0, -34.0), k)]), RED, 9.0, true)
		else:
			draw_line(m + Vector2(-28.0, -28.0), m + Vector2(-28.0, -28.0).lerp(Vector2(28.0, 28.0), k), RED, 9.0, true)
			draw_line(m + Vector2(28.0, -28.0), m + Vector2(28.0, -28.0).lerp(Vector2(-28.0, 28.0), k), RED, 9.0, true)
	draw_set_transform(Vector2.ZERO)


## 指向那个圈的箭头；已经站在里面就画个脚下的圆点
func _arrow(p: Vector2, i: int, cam: Camera3D, on: bool) -> void:
	draw_circle(p, 19.0, INK)
	if on or cam == null or not is_instance_valid(_player):
		draw_circle(p, 9.0, Color("#ffe27a"))
		return
	var v: Vector2 = cam.unproject_position(_at[i]) - cam.unproject_position(_player.global_position)
	var a: float = v.angle()
	var tip: Vector2 = p + Vector2(14.0, 0.0).rotated(a)
	draw_colored_polygon(PackedVector2Array([tip, p + Vector2(-2.0, -11.0).rotated(a), p + Vector2(-2.0, 11.0).rotated(a)]), PAPER)
	draw_line(p + Vector2(-12.0, 0.0).rotated(a), p, PAPER, 6.0)
