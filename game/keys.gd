class_name Keys
extends RefCounted
## 能改的按键全在这张表里。键盘键存物理位置（正数），鼠标键存负数。改动跟着 GameSettings 一起存盘。

const LIST: Array = [
	{"id": "up", "name": "上", "def": KEY_W, "tip": ""},
	{"id": "left", "name": "左", "def": KEY_A, "tip": ""},
	{"id": "down", "name": "下", "def": KEY_S, "tip": ""},
	{"id": "right", "name": "右", "def": KEY_D, "tip": ""},
	{"id": "attack", "name": "攻击", "def": -MOUSE_BUTTON_LEFT, "tip": "朝鼠标方向打，按住连着打"},
	{"id": "dash", "name": "冲刺", "def": KEY_SPACE, "tip": "往前一闪，能躲开攻击"},
	{"id": "throw", "name": "扔炸弹", "def": -MOUSE_BUTTON_RIGHT, "tip": "扔到鼠标指的地方"},
	{"id": "drop", "name": "脚下放雷", "def": KEY_Q, "tip": "把自己炸飞，跳到半空"},
	{"id": "skill1", "name": "招式一", "def": KEY_F, "tip": "升级时学到招式才有"},
	{"id": "skill2", "name": "招式二", "def": KEY_C, "tip": "第二个招式"},
	{"id": "car", "name": "上车 / 跳车", "def": KEY_E, "tip": "站在车旁边按，开着按就跳出去"},
	{"id": "box", "name": "开量子箱", "def": KEY_B, "tip": "拿到薛定谔之箱才用得上"},
	{"id": "restart", "name": "重开一局", "def": KEY_R, "tip": "要按住一秒，不怕误碰"},
]
const MICE: Array[int] = [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2]
const BANNED: Array[int] = [KEY_NONE, KEY_ESCAPE, KEY_META, KEY_PRINT, KEY_MENU]
const NAMES: Dictionary = {
	-MOUSE_BUTTON_LEFT: "左键", -MOUSE_BUTTON_RIGHT: "右键", -MOUSE_BUTTON_MIDDLE: "中键", -MOUSE_BUTTON_XBUTTON1: "侧键1", -MOUSE_BUTTON_XBUTTON2: "侧键2",
	KEY_SPACE: "空格", KEY_ENTER: "回车", KEY_KP_ENTER: "小回车", KEY_BACKSPACE: "退格", KEY_CAPSLOCK: "Caps", KEY_UP: "方向上", KEY_DOWN: "方向下", KEY_LEFT: "方向左", KEY_RIGHT: "方向右",
}

static var _now: Dictionary = {} # 只记改过的

# 手机触屏（ui/touch_pad.gd 往这里写，电脑上永远是空的）
static var touch: bool = OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--touch")
static var held: Dictionary = {} # 按钮编号 -> 正按着
static var stick: Vector2 = Vector2.ZERO # 摇杆，长度 0～1，上是负 y
static var drag: Vector2 = Vector2.ZERO # 手动瞄准的方向，没拖就是零
static var pad: Node = null
const TOUCH_NAMES: Dictionary = {"attack": "砸", "dash": "冲", "throw": "扔弹", "drop": "放雷", "skill1": "一", "skill2": "二", "car": "点", "box": "箱"}


static func let_go() -> void:
	held.clear()
	stick = Vector2.ZERO
	drag = Vector2.ZERO


## 系统返回键、暂停钮：都当成按了一下 Esc
static func press_esc() -> void:
	for on: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = KEY_ESCAPE
		e.physical_keycode = KEY_ESCAPE
		e.pressed = on
		Input.parse_input_event(e)


## 走路方向：手机给摇杆，电脑给四个键拼出来的
static func walk_dir() -> Vector2:
	if touch and stick != Vector2.ZERO:
		return stick
	return Vector2(float(down("right")) - float(down("left")), float(down("down")) - float(down("up")))


## 开车：摇杆指哪儿车头就往哪儿拐。返回 x 转向（+1 左）、y 油门
static func drive_dir(fwd: Vector3) -> Vector2:
	if stick == Vector2.ZERO:
		return Vector2.ZERO
	var a: float = fwd.signed_angle_to(Vector3(stick.x, 0.0, stick.y), Vector3.UP)
	return Vector2(clampf(a * 1.8, -1.0, 1.0), stick.length() if absf(a) < 1.9 else 0.55)


static func _default(id: String) -> int:
	for d: Dictionary in LIST:
		if d["id"] == id:
			return d["def"]
	return KEY_NONE


static func code(id: String) -> int:
	return int(_now[id]) if _now.has(id) else _default(id)


static func down(id: String) -> bool:
	var c: int = code(id)
	if touch and (c < 0 or held.has(id)): # 手指点屏幕会被系统当成左键，不能算攻击
		return held.has(id)
	return Input.is_mouse_button_pressed((-c) as MouseButton) if c < 0 else Input.is_physical_key_pressed(c as Key)


static func hit(e: InputEventKey, id: String) -> bool:
	return e.physical_keycode == code(id)


## 事件换成按键编号；不能用的返回 KEY_NONE
static func from_event(e: InputEvent) -> int:
	if e is InputEventMouseButton:
		return -(e as InputEventMouseButton).button_index if MICE.has((e as InputEventMouseButton).button_index) else KEY_NONE
	if e is InputEventKey:
		var k: int = (e as InputEventKey).physical_keycode
		return KEY_NONE if BANNED.has(k) else k
	return KEY_NONE


## 换键。新键已经被别的功能占了，就和它对调，不会有哪个功能没键可用。返回被对调的那个
static func bind(id: String, c: int) -> String:
	if c == KEY_NONE or BANNED.has(c) or c == code(id):
		return ""
	var old: int = code(id)
	var other: String = ""
	for d: Dictionary in LIST:
		if d["id"] != id and code(d["id"]) == c:
			other = d["id"]
			_now[other] = old
	_now[id] = c
	return other


static func reset() -> void:
	_now.clear()


static func changed() -> bool:
	for d: Dictionary in LIST:
		if code(d["id"]) != int(d["def"]):
			return true
	return false


static func label(c: int) -> String:
	if NAMES.has(c):
		return NAMES[c]
	if c <= 0:
		return "？"
	var real: Key = DisplayServer.keyboard_get_keycode_from_physical(c as Key) if DisplayServer.get_name() != "headless" else (c as Key)
	var s: String = OS.get_keycode_string(real if real != KEY_NONE else (c as Key))
	return s.replace("Kp ", "小") if s != "" else "键%d" % c


static func text(id: String) -> String:
	if touch and TOUCH_NAMES.has(id):
		return TOUCH_NAMES[id]
	return label(code(id))


static func title(id: String) -> String:
	for d: Dictionary in LIST:
		if d["id"] == id:
			return {"up": "往上走", "down": "往下走", "left": "往左走", "right": "往右走"}.get(id, d["name"])
	return ""


## 四个方向键的合称：都是单个字母就连着写
static func walk() -> String:
	return text("up") + text("left") + text("down") + text("right") if ["up", "left", "down", "right"].all(func(i: String) -> bool: return text(i).length() == 1) else "方向键" if code("up") == KEY_UP else "%s/%s/%s/%s" % [text("up"), text("left"), text("down"), text("right")]


static func store(cfg: ConfigFile) -> void:
	for id: String in _now:
		cfg.set_value("keys", id, _now[id])


static func fetch(cfg: ConfigFile) -> void:
	_now.clear()
	if not cfg.has_section("keys"):
		return
	var used: Array[int] = []
	for d: Dictionary in LIST:
		var v: Variant = cfg.get_value("keys", d["id"], d["def"])
		if not v is int or BANNED.has(v) or used.has(v): # 文件被改坏了就整张表回默认
			_now.clear()
			return
		used.append(v)
		if v != d["def"]:
			_now[d["id"]] = v
