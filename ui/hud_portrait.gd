class_name HudPortraitControl
extends Control
## 血条旁的反应式头像（HUD Face）。
## 表情是几张整图直接切换（不做淡入淡出），动感全靠代码：呼吸、眨眼、抖动、闪白、弹跳、挤压。
## 用法：HUD 里 add_child 后，在事件里调 react("hurt") 之类；每次血量变化调 set_hp_ratio()。

const FACES: Dictionary = {
	"base": preload("res://ui/portrait/chiyu_base.png"),
	"blink": preload("res://ui/portrait/chiyu_blink.png"),
	"hurt": preload("res://ui/portrait/chiyu_hurt.png"),
	"smug": preload("res://ui/portrait/chiyu_smug.png"),
	"shock": preload("res://ui/portrait/chiyu_shock.png"),
	"fierce": preload("res://ui/portrait/chiyu_fierce.png"),
	"dizzy": preload("res://ui/portrait/chiyu_dizzy.png"),
}

# 每种反应：停留秒数、抖动像素、闪白强度、泛红强度、上弹像素、挤压比例、优先级（高的能打断低的）
const REACTIONS: Dictionary = {
	"hurt": {"hold": 0.75, "shake": 9.0, "flash": 0.65, "red": 0.35, "bounce": 0.0, "squash": 0.07, "prio": 3},
	"shock": {"hold": 0.85, "shake": 0.0, "flash": 0.0, "red": 0.0, "bounce": 12.0, "squash": 0.10, "prio": 2},
	"fierce": {"hold": 1.1, "shake": 0.0, "flash": 0.25, "red": 0.0, "bounce": 10.0, "squash": 0.08, "prio": 2},
	"smug": {"hold": 1.3, "shake": 0.0, "flash": 0.0, "red": 0.0, "bounce": 6.0, "squash": 0.04, "prio": 1},
}

const _OUTLINE_SHADER: Shader = preload("res://ui/portrait_outline.gdshader")
const SHADES_TEX: Texture2D = preload("res://ui/portrait/chiyu_shades.png") # 开车时戴的墨镜（用户 2026-12-15 要求）
const FACE_SCALE: float = 1.18 # 头像图宽度 / 框宽度（贴满下边，头顶冲出框顶）

## 框是否由自己画（ConceptHud 底图里已有框时设 false）
var show_frame: bool = true
## 框里能露出身体的区域（占本控件的比例）：x 左右边、h 是下边
var inner_frac: Rect2 = Rect2(0.15, 0.0, 0.69, 0.855)
var _face: TextureRect = null
var _face_base_pos: Vector2 = Vector2.ZERO
var _mat: ShaderMaterial = null
var _t: float = 0.0
var _state: String = ""
var _state_age: float = 0.0
var _state_hold: float = 0.0
var _blink_timer: float = 3.0
var _blink_left: float = 0.0
var _hp_ratio: float = 1.0
var _dead: bool = false
var _shades: TextureRect = null
var _shades_on: bool = false
var _shades_t: float = 0.0 # 0=没戴 1=戴好
var _player_src: Node = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = false

	var frame := TextureRect.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.texture = P5Kit.PORTRAIT_FRAME
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.visible = show_frame

	_face = TextureRect.new()
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_face.stretch_mode = TextureRect.STRETCH_SCALE
	_face.texture = FACES["base"]
	_mat = ShaderMaterial.new()
	_mat.shader = _OUTLINE_SHADER
	_face.material = _mat
	add_child(_face)
	# 墨镜：作为头像的子节点，跟着呼吸、抖动、挤压一起动；上车时从上方滑下来戴上（"Deal with it"）
	_shades = TextureRect.new()
	_shades.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shades.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_shades.stretch_mode = TextureRect.STRETCH_SCALE
	_shades.texture = SHADES_TEX
	_shades.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST # 像素墨镜保持方块锐利
	_shades.visible = false
	_face.add_child(_shades)
	resized.connect(_on_resized)
	_on_resized()


func _on_resized() -> void:
	if _face == null:
		return
	var tex: Texture2D = FACES["base"]
	var w: float = size.x * FACE_SCALE
	var h: float = w * float(tex.get_height()) / float(tex.get_width())
	_face.size = Vector2(w, h)
	_face_base_pos = Vector2(size.x * 0.49 - w * 0.5, size.y * 0.99 - h)
	_face.position = _face_base_pos
	_face.pivot_offset = Vector2(w * 0.5, h)
	if _shades != null:
		_shades.size = Vector2(w, h)
	# 框里红底的范围（按框贴图量出来的比例）：身体只露在框里，头可以冲出框顶
	var left_uv: float = (size.x * inner_frac.position.x - _face_base_pos.x) / w
	var right_uv: float = (size.x * inner_frac.end.x - _face_base_pos.x) / w
	_mat.set_shader_parameter("side_clip", Vector2(left_uv, right_uv))
	_mat.set_shader_parameter("side_clip_from_y", 0.56)
	_mat.set_shader_parameter("bottom_clip", (size.y * inner_frac.size.y - _face_base_pos.y) / h)


## 触发一次表情反应。优先级低于当前反应的会被忽略。
func react(kind: String) -> void:
	if _dead or not REACTIONS.has(kind):
		return
	if _state != "" and _state_age < _state_hold:
		var cur_prio: int = int(REACTIONS[_state]["prio"])
		if int(REACTIONS[kind]["prio"]) < cur_prio:
			return
	_state = kind
	_state_age = 0.0
	_state_hold = float(REACTIONS[kind]["hold"])


func set_hp_ratio(ratio: float) -> void:
	_hp_ratio = clampf(ratio, 0.0, 1.0)


## 被捕/死亡：一直保持晕头脸
func set_dead(dead: bool) -> void:
	_dead = dead


func _process(delta: float) -> void:
	if _face == null:
		return
	_t += delta
	_state_age += delta

	var tex_key: String = "base"
	var dx: float = 0.0
	var dy: float = 0.0
	var squash: float = 0.0
	var flash: float = 0.0
	var red: float = 0.0
	var low_hp: bool = _hp_ratio < 0.25

	# 呼吸：上下浮动 + 竖向微伸缩
	var breath: float = sin(_t * TAU / 3.0)
	dy += 2.0 * breath
	var breath_scale: float = 0.008 * breath

	if _dead:
		tex_key = "dizzy"
		dx += 4.0 * sin(_t * 6.0)
	elif _state != "" and _state_age < _state_hold:
		var r: Dictionary = REACTIONS[_state]
		var a: float = _state_age
		tex_key = _state
		dx += float(r["shake"]) * exp(-a * 7.0) * sin(a * 75.0)
		dy += -float(r["bounce"]) * exp(-a * 6.0) * absf(sin(a * 14.0))
		squash = float(r["squash"]) * exp(-a * 8.0) * cos(a * 20.0)
		flash = maxf(0.0, float(r["flash"]) - a * 6.0)
		red = maxf(0.0, float(r["red"]) - a * 0.8)
	else:
		_state = ""
		if low_hp:
			tex_key = "dizzy"
			dx += 3.0 * sin(_t * 5.0)
		else:
			# 随机眨眼：每 2.5～5 秒一次，闭眼 0.12 秒
			_blink_timer -= delta
			if _blink_timer <= 0.0:
				_blink_left = 0.12
				_blink_timer = randf_range(2.5, 5.0)
			if _blink_left > 0.0:
				_blink_left -= delta
				tex_key = "blink"

	_face.texture = FACES[tex_key]
	_face.position = _face_base_pos + Vector2(dx, dy)
	_face.scale = Vector2(1.0 + squash, 1.0 - squash + breath_scale)
	_mat.set_shader_parameter("flash", flash)
	_mat.set_shader_parameter("red", red)
	_update_shades(delta)


## 找到 HUD 上记录的玩家（不改 hud.gd，直接向上找带 _player 的父节点）
func _find_player() -> Node:
	if is_instance_valid(_player_src):
		return _player_src
	var n: Node = get_parent()
	while n != null:
		var v: Variant = n.get("_player")
		if is_instance_valid(v) and v is Node:
			_player_src = v
			return _player_src
		n = n.get_parent()
	return null


func _update_shades(delta: float) -> void:
	if _shades == null:
		return
	var pl: Node = _find_player()
	_shades_on = not _dead and pl != null and pl.has_method("is_driving") and bool(pl.call("is_driving"))
	var target: float = 1.0 if _shades_on else 0.0
	# 戴上慢一点（滑下来有仪式感），摘下快一点
	_shades_t = move_toward(_shades_t, target, delta * (2.6 if _shades_on else 5.0))
	_shades.visible = _shades_t > 0.001
	if not _shades.visible:
		return
	var k: float = _shades_t
	var drop: float = 1.0 - (1.0 - pow(1.0 - k, 3.0)) # 缓出
	# 戴好那一下轻轻回弹
	var settle: float = sin(clampf((k - 0.8) / 0.2, 0.0, 1.0) * PI) * 0.03 if _shades_on else 0.0
	_shades.position = Vector2(0.0, -_shades.size.y * (0.42 * drop - settle))
	_shades.modulate.a = clampf(k * 2.5, 0.0, 1.0)
