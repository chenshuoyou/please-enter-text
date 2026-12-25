extends Control
## 新闻采访车劝降喇叭气泡（用户 2026-12-15 要求）：车顶冒 P5 风格气泡，隔几秒换一句劝你投降；
## 通缉越高喊得越急；车被砸烂时喊"信号中断……"后消失。车在屏幕外时贴着屏幕边缘显示，提醒玩家它在哪。

const LINES_CALM: Array[String] = [
	"里面的人听着，你已经被包围了！",
	"放下球棒，争取宽大处理！",
	"现在投降，还能上早间新闻！",
	"观众朋友们，嫌疑人正在破坏公物……",
	"你的妈妈也在看直播！",
	"投降吧，我们准备了热饭！",
]
const LINES_URGENT: Array[String] = [
	"这是最后通牒！立刻投降！",
	"全城直播中！别再砸了！！",
	"收视率爆了……啊不是，快投降！",
	"特警已就位！放下武器！",
	"你已经上热搜第一了！住手吧！",
]
const URGENT_LEVEL := 8 # 通缉达到这个等级后换成急促台词 + 红底
const LINE_INTERVAL := 3.4
const SHOW_RANGE := 30.0 # 玩家离车多近才喊（米）
const FIRST_DELAY := 2.2 # 车开进来后多久开始喊
const SCREEN_MARGIN := 70.0

var van: Node3D = null
var player: Node3D = null
var _age := 0.0
var _line_timer := 0.0
var _line := ""
var _pop := 0.0
var _dead_timer := -1.0
var _last_pos := Vector3.ZERO
var _font: Font = null
var _rng := RandomNumberGenerator.new()


func setup(p_van: Node3D, p_player: Node3D) -> void:
	van = p_van
	player = p_player
	_rng.randomize()
	if van.has_signal("news_van_destroyed"):
		van.connect("news_van_destroyed", func(_v, _p): _on_van_destroyed())


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_font = P5Theme.heavy_font()


func _on_van_destroyed() -> void:
	if is_instance_valid(van):
		_last_pos = van.global_position
	_dead_timer = 2.2
	_line = "信号中断……"
	_pop = 1.0


func _urgent() -> bool:
	return Investigation.wanted_level >= URGENT_LEVEL


func _pick_line() -> void:
	var pool: Array[String] = LINES_URGENT if _urgent() else LINES_CALM
	var next := _line
	while next == _line and pool.size() > 1:
		next = pool[_rng.randi_range(0, pool.size() - 1)]
	_line = next
	_pop = 1.0
	_maybe_capture()


var _captured := false
func _maybe_capture() -> void:
	# 自动测试（--shot=目录）时，第一次喊话后截一张图，方便核对气泡效果
	if _captured:
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			_captured = true
			var dir := a.substr(7)
			get_tree().create_timer(0.35).timeout.connect(func():
				if is_inside_tree():
					get_viewport().get_texture().get_image().save_png(dir.path_join("van_megaphone.png"))
			)


func _process(delta: float) -> void:
	_age += delta
	_pop = maxf(0.0, _pop - delta * 4.0)
	if _dead_timer >= 0.0:
		_dead_timer -= delta
		if _dead_timer < 0.0:
			queue_free()
			return
		queue_redraw()
		return
	if not is_instance_valid(van) or (van.has_method("is_broken") and van.is_broken()):
		if _dead_timer < 0.0:
			_on_van_destroyed()
		return
	_last_pos = van.global_position
	if RunState.run_ended:
		visible = false
		return
	var near: bool = is_instance_valid(player) and player.global_position.distance_to(van.global_position) <= SHOW_RANGE
	visible = near and _age >= FIRST_DELAY
	if not visible:
		return
	_line_timer -= delta * (1.5 if _urgent() else 1.0)
	if _line_timer <= 0.0 or _line.is_empty():
		_line_timer = LINE_INTERVAL
		_pick_line()
	queue_redraw()


func _draw() -> void:
	if _line.is_empty():
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var world_pt: Vector3 = _last_pos + Vector3.UP * 2.6
	var vp: Vector2 = get_viewport_rect().size
	var pt: Vector2
	if cam.is_position_behind(world_pt):
		pt = Vector2(vp.x * 0.5, SCREEN_MARGIN)
	else:
		pt = cam.unproject_position(world_pt)
	var off_screen: bool = pt.x < SCREEN_MARGIN or pt.x > vp.x - SCREEN_MARGIN or pt.y < SCREEN_MARGIN or pt.y > vp.y - SCREEN_MARGIN
	var anchor := pt
	pt = Vector2(clampf(pt.x, 230.0, vp.x - 230.0), clampf(pt.y, 165.0, vp.y - 190.0))

	var urgent := _urgent() and _dead_timer < 0.0
	var fs := 17
	var txt_size: Vector2 = _font.get_string_size(_line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var w: float = txt_size.x + 58.0
	var h: float = 34.0
	var shake: float = sin(_age * 40.0) * 1.6 if urgent else 0.0
	var scale_k: float = 1.0 + 0.18 * _pop
	var box := Rect2(-w * 0.5, -h - 16.0, w, h)

	draw_set_transform(pt + Vector2(shake, 0.0), deg_to_rad(-2.5), Vector2(scale_k, scale_k))
	# 气泡尾巴指向车（屏幕外时指向屏幕边缘方向）
	var tail_dir: Vector2 = (anchor - pt).normalized() if off_screen and anchor.distance_to(pt) > 1.0 else Vector2(0.0, 1.0)
	var tail_base := Vector2(0.0, -16.0) + tail_dir * 4.0
	var tail_tip := tail_dir * 18.0
	var side := Vector2(-tail_dir.y, tail_dir.x) * 9.0
	draw_colored_polygon(PackedVector2Array([tail_base + side, tail_tip, tail_base - side]), P5Theme.BLACK)
	# 错位红影 + 粗黑框 + 米白细框 + 底色
	var fill: Color = P5Theme.RED if urgent else P5Theme.BLACK
	if _dead_timer >= 0.0:
		fill = Color(0.25, 0.25, 0.27)
	draw_colored_polygon(P5Theme.slant(Rect2(box.position + Vector2(4, 4), box.size), 7.0), P5Theme.RED_DARK if urgent else P5Theme.RED)
	draw_colored_polygon(P5Theme.slant(box.grow(3.0), 7.8), P5Theme.BLACK)
	draw_colored_polygon(P5Theme.slant(box.grow(1.4), 7.4), P5Theme.CREAM)
	draw_colored_polygon(P5Theme.slant(box, 7.0), fill)
	# 左侧小喇叭图标
	var ic := Vector2(box.position.x + 20.0, box.position.y + h * 0.5)
	var ic_col: Color = P5Theme.CREAM
	draw_colored_polygon(PackedVector2Array([ic + Vector2(-7, -4), ic + Vector2(-2, -4), ic + Vector2(7, -10), ic + Vector2(7, 10), ic + Vector2(-2, 4), ic + Vector2(-7, 4)]), ic_col)
	if _dead_timer < 0.0:
		var wave_t: float = fmod(_age * 2.0, 1.0)
		draw_arc(ic + Vector2(9, 0), 5.0 + wave_t * 4.0, -0.9, 0.9, 8, Color(ic_col, 1.0 - wave_t), 2.0)
	# 文字
	var tp := Vector2(box.position.x + 36.0, box.position.y + h * 0.5 + fs * 0.36)
	draw_string_outline(_font, tp, _line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, P5Theme.BLACK)
	draw_string(_font, tp, _line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, P5Theme.WHITE if urgent else P5Theme.CREAM)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
