class_name PlayerSprite
extends Node3D

# 主角赤羽专用帧动画与手持武器显示层：
# - 使用 Sprite3D 直接渲染预切帧（零 SubViewport 开销），脚底对齐地面、总高 = Tuning.PLAYER_HEIGHT
# - 手持近战武器挂在 hand_uv.json 标定的前手位置，握点对齐、朝左镜像、挥击随帧旋转
# - 保留地面阴影、遮挡剪影、冲刺就绪光环、受击闪色、挤压回弹、麻痹抖动、进化电锯橙红描边光与神锅护盾

enum Facing {
	FRONT = 0,
	BACK = 1,
	LEFT = 2,
	RIGHT = 3,
}

const _PLAYER_ASSET_ROOT: String = "res://ui/kit/player"
const _WEAPON_ASSET_ROOT: String = "res://ui/kit/weapons"
const _HAND_ROOT: String = "res://ui/kit/weapons_hand" # 拿在手里的近战武器：由立体模型渲出来的（tools/weapon_bake），图标还用原来的
const _HAND_UV_PATH: String = "res://ui/kit/player/hand_uv.json"

const _FRAME_HEIGHT_PX: float = 408.0
const _FOOT_Y_PX: float = 383.0
# 镜头俯视会把立着的人压扁，这里竖向拉回来，再整体放大一点（只改显示，不改碰撞）
const VIEW_SCALE := Vector3(1.12, 1.97, 1.0)
const _CHAR_REF_PX: float = 328.0

const _IDLE_FRAME_COUNT: int = 4
const _RUN_FRAME_COUNT: int = 8
const _SWING_FRAME_COUNT: int = 6
const _DASH_FRAME_COUNT: int = 3
const _HURT_FRAME_COUNT: int = 3

const _DEFAULT_SWING_DURATION: float = 0.24
const _HURT_DURATION: float = 0.30
const _BONK_WOBBLE_DURATION: float = 0.24

# 站立循环节奏：前两帧呼吸交替，周期性眨眼（第 3 帧 02.png）
const _IDLE_SEQ: Array[int] = [0, 1, 0, 1, 0, 1, 2, 3]
const _IDLE_FRAME_DURATIONS: Array[float] = [0.36, 0.36, 0.36, 0.36, 0.34, 0.22, 0.11, 0.14]

# 挥击 6 帧对应的武器倾角（正值=向身后/上方抬起，负值=向前/下方挥出）
const _SWING_ANGLE_KEYS: Array[float] = [32.0, 92.0, 32.0, -94.0, -132.0, -20.0]

# 近战武器尺寸比例（相对人物身高）与握点 UV（左上角 0,0）
const _WEAPON_LENGTH_RATIO: Dictionary = {
	"bat": 0.56,
	"sledgehammer": 0.66,
	"chainsaw": 0.60,
	"katana": 0.70,
	"flail": 0.56,
	"pan": 0.48,
	"fish": 0.60,
}

const _WEAPON_GRIP_UV: Dictionary = {
	"bat": Vector2(0.50, 0.87),
	"sledgehammer": Vector2(0.50, 0.87),
	"chainsaw": Vector2(0.50, 0.88),
	"katana": Vector2(0.50, 0.86),
	"flail": Vector2(0.17, 0.88),
	"pan": Vector2(0.50, 0.86),
	"fish": Vector2(0.50, 0.90),
}

const _SILHOUETTE_SHADER_CODE: String = """
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, blend_mix, cull_disabled;

uniform sampler2D sprite_tex : source_color, filter_linear;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec4 silhouette_color : source_color = vec4(1.0, 0.875, 0.349, 0.45);
uniform float depth_bias = 0.14;
uniform float flip_x = 0.0;

void vertex() {
	vec3 cam_z = normalize(vec3(INV_VIEW_MATRIX[2].x, 0.0, INV_VIEW_MATRIX[2].z));
	vec3 bill_x = normalize(cross(vec3(0.0, 1.0, 0.0), cam_z));
	vec3 bill_y = vec3(0.0, 1.0, 0.0);
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	float sz = length(MODEL_MATRIX[2].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(bill_x * sx, 0.0),
		vec4(bill_y * sy, 0.0),
		vec4(cam_z * sz, 0.0),
		MODEL_MATRIX[3]
	);
}

void fragment() {
	vec2 uv = UV;
	if (flip_x > 0.5) {
		uv.x = 1.0 - uv.x;
	}
	float tex_a = texture(sprite_tex, uv).a;
	if (tex_a < 0.5) {
		discard;
	}
	float raw_depth = texture(depth_tex, SCREEN_UV).x;
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw_depth);
	vec4 view_p = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	float denom = (abs(view_p.w) > 0.0001) ? view_p.w : 1.0;
	view_p.xyz /= denom;
	float scene_dist = -view_p.z;
	float frag_dist = -VERTEX.z;
	if (frag_dist - scene_dist < depth_bias) {
		discard;
	}
	ALBEDO = silhouette_color.rgb;
	ALPHA = silhouette_color.a;
}
"""

static var _silhouette_shader: Shader = null
static var _aura_shader: Shader = null

const _AURA_SHADER_CODE: String = """
shader_type spatial;
render_mode unshaded, depth_draw_never, blend_mix, cull_disabled;

uniform sampler2D sprite_tex : source_color, filter_linear;
uniform vec4 aura_color : source_color = vec4(1.0, 0.36, 0.08, 0.90);
uniform float flip_x = 0.0;

void fragment() {
	vec2 uv = UV;
	if (flip_x > 0.5) {
		uv.x = 1.0 - uv.x;
	}
	float a = texture(sprite_tex, uv).a;
	if (a < 0.25) {
		discard;
	}
	ALBEDO = aura_color.rgb;
	ALPHA = a * aura_color.a;
}
"""
static var _hand_uv_loaded: bool = false
static var _hand_uv_map: Dictionary = {} # "anim/00.png" -> Vector2
static var _frame_tex_cache: Dictionary = {} # "anim/00.png" -> Texture2D
static var _weapon_tex_cache: Dictionary = {} # "id_0" or "id_1" -> Texture2D
static var _ghost_tex_cache: Dictionary = {} # "anim/00.png_L/R" -> ImageTexture
static var _cached_cam_frame: int = -1
static var _cached_cam_yaw: float = 0.0

# —— 三渲二立体人物（重做中，默认关；启动参数 --hero3d 才启用） ——
const _RIG_TILT: float = 0.49 # 人物向后仰的角度：俯视镜头下脸才露得出来
const _RIG_SCALE: float = 1.62
const _RIG_LEAN: float = 0.82 # 深度按直立算时的修正系数，和仰角、镜头俯角配套
static var _use_rig: int = -1
var _rig: HeroRig = null
var _rig_k: float = _RIG_SCALE # 人物放大倍数；AI 模型俯视下显矮，再放大一点
var _rig_root: Node3D = null
var _rig_yaw: float = 0.0
var _rig_yaw_v: float = 0.0
var _rig_back_side: float = 1.0 # 往上跑时身子朝哪边侧
var _rig_carry: float = 0.0
var _rig_last_vel: Vector3 = Vector3.ZERO
var _rig_lean: Vector3 = Vector3.ZERO
var _rig_lean_v: Vector3 = Vector3.ZERO
var _rig_vel: Vector3 = Vector3.ZERO
var _aim_dir: Vector3 = Vector3.BACK
var _rig_weapon: Sprite3D = null
var _w3: HeroWeapon = null # 近战武器有立体模型；枪和投掷物还用贴片
var _w3_key: String = ""
var _w3_tip: Vector3 = Vector3.ZERO

var _billboard_root: Node3D = null
var _anim_pivot: Node3D = null
var _body_sprite: Sprite3D = null
var _chainsaw_aura_sprite: Sprite3D = null
var _chainsaw_aura_mat: ShaderMaterial = null
var _weapon_pivot: Node3D = null
var _weapon_sprite: Sprite3D = null
var _god_pan_ring_mesh: MeshInstance3D = null
var _god_pan_ring_mat: StandardMaterial3D = null
var _silhouette_mesh: MeshInstance3D = null
var _silhouette_mat: ShaderMaterial = null
var _shadow_mesh: MeshInstance3D = null
var _shadow_mat: StandardMaterial3D = null
var _ready_ring_mesh: MeshInstance3D = null
var _ready_ring_mat: StandardMaterial3D = null
var _ready_pulse_timer: float = 0.0

var _target_height: float = 1.7
var _shadow_scale: float = 1.0
var _facing: int = Facing.FRONT
var _side_flip_left: bool = false
var _swing_flip_left: bool = false
var _aim_dir_x: float = 1.0

var _base_anim: String = "idle"
var _move_speed: float = 0.0
var _idle_seq_idx: int = 0
var _idle_step_timer: float = 0.0
var _run_frame_accum: float = 0.0
var _run_frame_idx: int = 0

var _swing_timer: float = 0.0
var _swing_duration: float = _DEFAULT_SWING_DURATION
var _dash_timer: float = 0.0
var _dash_duration: float = 0.22
var _hurt_timer: float = 0.0
var _bonk_wobble_timer: float = 0.0

var _held_weapon_id: String = ""
var _held_weapon_evolved: bool = false
var _chainsaw_man_mode: bool = false
var _god_pan_shield: bool = false

var _bob_phase: float = 0.0
var _fx_pulse: float = 0.0
var _squash: Vector2 = Vector2.ONE
var _tilt_rad: float = 0.0
var _extra_tilt_rad: float = 0.0
var _squashed_flat: bool = false
var _paralyzed: bool = false
var _paralyze_time: float = 0.0
var _air_height: float = 0.0
var _opacity: float = 1.0
var _flash_alpha: float = 0.0
var _flash_color: Color = Palette.UI_TEXT

# 当前生效帧与脏检查缓存
var _current_frame_key: String = "idle/00.png"
var _current_anim_dir: String = "idle"
var _current_frame_idx: int = 0
var _current_flip_left: bool = false
var _applied_frame_key: String = ""
var _applied_flip_left: bool = false
var _applied_weapon_key: String = ""
var _last_modulate: Color = Color(-1.0, -1.0, -1.0, -1.0)
var _last_alpha_cut_disabled: bool = false


static func _ensure_hand_uv_loaded() -> void:
	if _hand_uv_loaded:
		return
	_hand_uv_loaded = true
	if not FileAccess.file_exists(_HAND_UV_PATH):
		push_warning("[PlayerSprite] 缺少手部锚点配置: %s" % _HAND_UV_PATH)
		return
	var text: String = FileAccess.get_file_as_string(_HAND_UV_PATH)
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		var frames_dict: Dictionary = (parsed as Dictionary).get("frames", {}) as Dictionary
		for key_v: Variant in frames_dict.keys():
			var key_s: String = String(key_v)
			var arr: Variant = frames_dict[key_v]
			if arr is Array and (arr as Array).size() >= 2:
				var a: Array = arr as Array
				_hand_uv_map[key_s] = Vector2(float(a[0]), float(a[1]))


static func reload_hand_uv() -> void:
	_hand_uv_loaded = false
	_hand_uv_map.clear()
	_ensure_hand_uv_loaded()


static func _get_frame_texture(frame_key: String) -> Texture2D:
	if _frame_tex_cache.has(frame_key):
		return _frame_tex_cache[frame_key] as Texture2D
	var path: String = "%s/%s" % [_PLAYER_ASSET_ROOT, frame_key]
	var tex: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	_frame_tex_cache[frame_key] = tex
	return tex


static func _get_weapon_texture(weapon_id: String, evolved: bool) -> Texture2D:
	if weapon_id.is_empty():
		return null
	var cache_key: String = "%s_%d" % [weapon_id, 1 if evolved else 0]
	if _weapon_tex_cache.has(cache_key):
		return _weapon_tex_cache[cache_key] as Texture2D
	var suffix: String = "_evo" if evolved else ""
	var path: String = "%s/%s%s.png" % [_HAND_ROOT if HeroWeapon.has(weapon_id) else _WEAPON_ASSET_ROOT, weapon_id, suffix]
	if not ResourceLoader.exists(path) and evolved:
		path = "%s/%s.png" % [_WEAPON_ASSET_ROOT, weapon_id]
	var tex: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	_weapon_tex_cache[cache_key] = tex
	return tex


## 握把在贴图里的位置
static func _grip_uv(weapon_id: String) -> Vector2:
	if HeroWeapon.has(weapon_id):
		return Vector2(0.5, 1.0 - (0.04 + float(HeroWeapon.GRIP[weapon_id])) / 1.08)
	return _WEAPON_GRIP_UV.get(weapon_id, Vector2(0.50, 0.88)) as Vector2


static func _get_hand_uv(frame_key: String) -> Vector2:
	_ensure_hand_uv_loaded()
	if _hand_uv_map.has(frame_key):
		return _hand_uv_map[frame_key] as Vector2
	return Vector2(0.76, 0.64)


func _ready() -> void:
	_ensure_hand_uv_loaded()
	_target_height = Tuning.PLAYER_HEIGHT
	_build_sprites()
	_build_ground_shadow()
	if use_rig():
		_build_rig()
	_sync_billboard_yaw()
	_apply_visual_layers(true)
	_apply_modulate(true)


func _build_sprites() -> void:
	_billboard_root = Node3D.new()
	_billboard_root.name = "BillboardRoot"
	add_child(_billboard_root)

	_anim_pivot = Node3D.new()
	_anim_pivot.name = "AnimPivot"
	_billboard_root.add_child(_anim_pivot)

	# 进化电锯人橙红描边光层（纯色边缘辉光 Shader，平时隐藏零开销）
	if _aura_shader == null:
		_aura_shader = Shader.new()
		_aura_shader.code = _AURA_SHADER_CODE
	_chainsaw_aura_mat = ShaderMaterial.new()
	_chainsaw_aura_mat.shader = _aura_shader
	_chainsaw_aura_mat.render_priority = -2
	_chainsaw_aura_mat.set_shader_parameter("aura_color", Color(1.35, 0.38, 0.08, 0.92))
	_chainsaw_aura_mat.set_shader_parameter("flip_x", 0.0)

	_chainsaw_aura_sprite = Sprite3D.new()
	_chainsaw_aura_sprite.name = "ChainsawAuraSprite"
	_chainsaw_aura_sprite.centered = true
	_chainsaw_aura_sprite.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	_chainsaw_aura_sprite.double_sided = true
	_chainsaw_aura_sprite.shaded = false
	_chainsaw_aura_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	_chainsaw_aura_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_chainsaw_aura_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_chainsaw_aura_sprite.render_priority = -2
	_chainsaw_aura_sprite.sorting_offset = -0.04
	_chainsaw_aura_sprite.material_override = _chainsaw_aura_mat
	_chainsaw_aura_sprite.visible = false
	_anim_pivot.add_child(_chainsaw_aura_sprite)

	# 主角身体帧 Sprite3D
	_body_sprite = Sprite3D.new()
	_body_sprite.name = "PlayerBodySprite"
	_body_sprite.centered = true
	_body_sprite.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	_body_sprite.double_sided = true
	_body_sprite.shaded = false # 主角不吃阴影，站哪都看得清
	_body_sprite.alpha_cut = StageRun.actor_cut()
	_body_sprite.alpha_scissor_threshold = 0.45
	_body_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_body_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body_sprite.render_priority = 0
	_anim_pivot.add_child(_body_sprite)

	# 手持近战武器节点（挂在当前帧前手坐标，绕握点旋转）
	_weapon_pivot = Node3D.new()
	_weapon_pivot.name = "HeldWeaponPivot"
	_anim_pivot.add_child(_weapon_pivot)

	_weapon_sprite = Sprite3D.new()
	_weapon_sprite.name = "HeldWeaponSprite"
	_weapon_sprite.centered = true
	_weapon_sprite.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	_weapon_sprite.double_sided = true
	_weapon_sprite.shaded = false # 主角不吃阴影，站哪都看得清
	_weapon_sprite.alpha_cut = StageRun.actor_cut()
	_weapon_sprite.alpha_scissor_threshold = 0.45
	_weapon_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_weapon_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_weapon_sprite.render_priority = 1
	_weapon_sprite.sorting_offset = 0.02
	_weapon_sprite.visible = false
	_weapon_pivot.add_child(_weapon_sprite)

	# 进化神锅金色护盾光环
	_god_pan_ring_mesh = MeshInstance3D.new()
	_god_pan_ring_mesh.name = "GodPanShieldRing"
	var shield_quad := QuadMesh.new()
	shield_quad.size = Vector2(1.75, 1.75)
	_god_pan_ring_mesh.mesh = shield_quad
	_god_pan_ring_mesh.position = Vector3(0.0, _target_height * 0.52, 0.028)
	_god_pan_ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_god_pan_ring_mesh.visible = false

	_god_pan_ring_mat = StandardMaterial3D.new()
	_god_pan_ring_mat.albedo_texture = ProcTextures.get_ring_texture()
	_god_pan_ring_mat.albedo_color = Color(Palette.WEAPON_EVOLVED_GOLD.r, Palette.WEAPON_EVOLVED_GOLD.g, Palette.WEAPON_EVOLVED_GOLD.b, 0.85)
	_god_pan_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_god_pan_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_god_pan_ring_mat.emission_enabled = true
	_god_pan_ring_mat.emission = Palette.WEAPON_EVOLVED_GOLD
	_god_pan_ring_mat.emission_energy_multiplier = 2.0
	_god_pan_ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_god_pan_ring_mat.render_priority = 3
	_god_pan_ring_mesh.material_override = _god_pan_ring_mat
	_anim_pivot.add_child(_god_pan_ring_mesh)


static func use_rig() -> bool:
	if BossTry.active:
		return BossTry.hero
	if _use_rig < 0:
		_use_rig = 1 if OS.has_feature("template") or OS.get_cmdline_user_args().has("--hero3d") else 0
	return _use_rig == 1


func _build_rig() -> void:
	var ai: bool = ResourceLoader.exists("res://player/hero3d/hero_ai.glb") # AI 出的带贴图模型，有就用它
	var scene: PackedScene = load("res://player/hero3d/hero_ai.glb" if ai else "res://player/hero3d/hero.glb") as PackedScene
	if scene == null:
		push_warning("[PlayerSprite] 立体人物没读到，用原来的贴片")
		return
	_rig_root = Node3D.new()
	_rig_root.name = "HeroRigRoot"
	add_child(_rig_root)
	_rig = HeroRig.new()
	_rig_root.add_child(_rig)
	_rig.setup(scene.instantiate() as Node3D, load("res://player/hero3d/toon_tex.gdshader" if ai else "res://player/hero3d/toon.gdshader") as Shader, load("res://player/hero3d/line_tex.gdshader" if ai else "res://player/hero3d/line.gdshader") as Shader, load("res://player/hero3d/face.png") as Texture2D)
	if ai:
		_rig.body.set_shader_parameter("tex", (_rig.mesh.mesh.surface_get_material(0) as BaseMaterial3D).albedo_texture)
		_rig.line.set_shader_parameter("use_width", 0.0)
		_rig.line.set_shader_parameter("px", 1.8)
		_rig.line.set_shader_parameter("push", 0.16) # 只留外轮廓，头发缝里的碎线藏到后面
		if get_viewport().msaa_3d < Viewport.MSAA_4X and not GameSettings.phone:
			get_viewport().msaa_3d = Viewport.MSAA_4X # 模型边缘没有贴图的软边，开抗锯齿
		_rig_k = _RIG_SCALE * 1.34
		_rig.body.set_shader_parameter("gain", 1.6)
		_rig.body.set_shader_parameter("rim_from", 0.50)
		_rig.body.set_shader_parameter("rim_col", Color(0.62, 0.10, 0.12))
	_rig.in_game = true
	_rig.look_up = 0.26
	_rig.mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rig.mesh.extra_cull_margin = 2.0
	_rig.set_param("bias", 0.25)
	_rig.set_param("lean", _RIG_LEAN * _rig_k * _target_height / 1.7)
	_rig_weapon = Sprite3D.new()
	_rig_weapon.name = "RigWeapon"
	_rig_weapon.shaded = false
	_rig_weapon.double_sided = true
	_rig_weapon.alpha_cut = StageRun.actor_cut()
	_rig_weapon.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_rig_weapon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rig_weapon.top_level = true
	add_child(_rig_weapon)
	_body_sprite.visible = false


# 每帧摆立体人物：朝向、动作、武器、闪色
func _update_rig(delta: float) -> void:
	var body: Node = get_parent()
	var vel := Vector3.ZERO
	if body is CharacterBody3D:
		vel = (body as CharacterBody3D).velocity
		vel.y = 0.0
	_rig_vel = _rig_vel.lerp(vel, 1.0 - exp(-10.0 * delta))

	var a: String = "idle"
	if _hurt_timer > 0.0: a = "hurt"
	elif _dash_timer > 0.0: a = "dash"
	elif _swing_timer > 0.0: a = "swing"
	elif _base_anim == "run": a = "run"
	elif _base_anim == "jump": a = "dash"

	# 朝向：挥击朝瞄准，跑动朝速度，站着时转回来让脸朝镜头
	var dir := Vector3.ZERO
	if a == "swing": dir = _aim_dir
	elif vel.length() > 0.6: dir = vel
	else:
		match _facing:
			Facing.LEFT: dir = Basis(Vector3.UP, _cached_cam_yaw) * Vector3(-0.75, 0, 0.66)
			Facing.RIGHT: dir = Basis(Vector3.UP, _cached_cam_yaw) * Vector3(0.75, 0, 0.66)
			Facing.BACK: dir = Basis(Vector3.UP, _cached_cam_yaw) * Vector3(0, 0, -1)
			_: dir = Basis(Vector3.UP, _cached_cam_yaw) * Vector3(0, 0, 1)
	if dir.length_squared() > 0.001:
		var y: float = wrapf(atan2(dir.x, dir.z) - _cached_cam_yaw, -PI, PI)
		# 侧身时偏向镜头一些，脸不会只剩头发
		var ay: float = absf(y)
		# 正背对镜头时动作全被头发挡住，像木偶：往上跑就侧过身来，能看见侧脸和摆臂，腿还是朝着跑的方向
		if ay < 2.5 and ay > 0.35:
			_rig_back_side = signf(y)
		var side: float = _rig_back_side if ay > 2.5 else signf(y)
		var cheat: float = ay * 0.74 if ay < PI * 0.5 else lerpf(PI * 0.37, PI * (0.90 if a == "swing" else 0.69), (ay - PI * 0.5) / (PI * 0.5))
		var goal: float = cheat * side
		_rig.twist = clampf(wrapf(y - _rig_yaw, -PI, PI), -0.95, 0.95) if a == "run" else 0.0
		_rig.away = smoothstep(1.9, 2.7, ay) if a == "run" else 0.0
		if a == "swing":
			_rig_yaw = lerp_angle(_rig_yaw, goal, 1.0 - exp(-30.0 * delta))
			_rig_yaw_v = 0.0
		else: # 转身用弹簧：转过去会稍微过头再回来
			var ys: Array = BossRig.spring(_rig_yaw, _rig_yaw_v, _rig_yaw + wrapf(goal - _rig_yaw, -PI, PI), 17.0, 0.72, maxf(delta, 0.0001))
			_rig_yaw = ys[0]
			_rig_yaw_v = ys[1]
	# 整个人往加速的方向倾：起步前压、转弯压身子、急停后仰，松手后弹回来
	var acc: Vector3 = Basis(Vector3.UP, -_cached_cam_yaw) * ((vel - _rig_last_vel) / maxf(delta, 0.001))
	_rig_last_vel = vel
	var lg: Vector3 = Vector3.ZERO if a in ["dash", "hurt"] else (acc / 55.0).limit_length(1.0) * 0.42 + (Basis(Vector3.UP, -_cached_cam_yaw) * vel / 6.0).limit_length(1.3) * 0.17
	if lg.z > 0.0:
		lg.z *= 0.45 # 朝镜头压太多会缩成一团，只看见头顶
	else:
		lg.z *= 0.6 # 往上跑压太多，人会被拉得又细又长
	var ls: Array = BossRig.spring(_rig_lean, _rig_lean_v, lg, 13.0, 0.42, maxf(minf(delta, 0.05), 0.0001))
	_rig_lean = ls[0]
	_rig_lean_v = ls[1]
	var la: Vector3 = Vector3.UP.cross(_rig_lean)
	_rig.basis = (Basis(la.normalized(), minf(la.length(), 0.6)) if la.length() > 0.002 else Basis.IDENTITY) * Basis(Vector3.UP, _rig_yaw)

	_rig.play(a)
	_rig.swing_p = clampf(1.0 - _swing_timer / maxf(_swing_duration, 0.05), 0.0, 1.0) if a == "swing" else -1.0
	_rig.step_fps = 0.0 # 每帧都摆，动作之间平滑过渡
	_rig.run_rate = clampf(_move_speed * 0.36, 1.3, 2.9)
	var local_v: Vector3 = Basis(Vector3.UP, -(_rig_yaw + _cached_cam_yaw)) * _rig_vel
	var w: Vector3 = -local_v / 6.5
	if a == "swing": w += Vector3(-0.5, 0, -0.5)
	_rig.wind = w.limit_length(1.8)
	var now_v: Vector3 = Basis(Vector3.UP, -(_rig_yaw + _cached_cam_yaw)) * vel
	_rig.speed = vel.length() * (-1.0 if now_v.z < -0.35 * vel.length() and a == "swing" else 1.0)
	_rig.brake = clampf((_rig_vel.length() - vel.length() - 1.6) / 2.5, 0.0, 1.0) if vel.length() < 2.5 and a in ["idle", "run"] else 0.0
	_rig.size_k = _rig_k * _target_height / 1.7
	_rig.tick(minf(delta, 0.05))

	var k: float = _rig_k * _target_height / 1.7
	var ground := Basis(Vector3.UP, _cached_cam_yaw)
	_rig_root.global_basis = ground * Basis(Vector3.BACK, -_tilt_rad) * Basis(Vector3.RIGHT, -_RIG_TILT) * Basis.from_scale(Vector3(_squash.x, _squash.y, 1.0) * k)
	_rig_root.position = Vector3(0.0, _anim_pivot.position.y, 0.0)

	# 颜色：受击闪色、透明度；进化电锯人把外圈描边换成橙红
	var fc: Color = _flash_color
	fc.a = clampf(_flash_alpha * 0.8, 0.0, 0.9)
	_rig.body.set_shader_parameter("flash", fc)
	_rig.face.set_shader_parameter("flash", fc)
	_rig.set_param("alpha", _opacity)
	if _chainsaw_aura_sprite != null:
		_chainsaw_aura_sprite.visible = false
	var aura: bool = _chainsaw_man_mode
	_rig.halo.set_shader_parameter("line_col", Color(1.0, 0.36, 0.08) if aura else Color("#f3e6c8"))
	_rig.halo.set_shader_parameter("px", 8.0 + 2.0 * sin(_fx_pulse * 0.9) if aura else 4.0)
	_place_rig_weapon()


# 武器还是原来的画：长轴跟着手，画面始终转向镜头
func _place_rig_weapon() -> void:
	_weapon_sprite.visible = false
	var tex: Texture2D = _get_weapon_texture(_held_weapon_id, _held_weapon_evolved)
	var solid: bool = HeroWeapon.has(_held_weapon_id)
	_rig_weapon.visible = tex != null and not solid and is_visible_in_tree()
	if _w3 != null:
		_w3.visible = solid and is_visible_in_tree()
	var cam: Camera3D = get_viewport().get_camera_3d()
	if tex == null or cam == null:
		return
	var i: int = _rig.sk.find_bone("handR")
	var g: Transform3D = _rig.sk.global_transform * _rig.sk.get_bone_global_pose(i)
	var rest: Basis = _rig.sk.get_bone_global_rest(i).basis.orthonormalized()
	var hb: Basis = g.basis.orthonormalized() * rest.inverse() # 手相对站立姿势的转动
	var grip: Vector3 = g.origin + hb * Vector3(0, -0.03, 0.01) * _rig_k
	_rig_carry = lerpf(_rig_carry, _rig.carry, 1.0 - exp(-22.0 * get_process_delta_time()))
	var held: Vector3 = _rig.global_basis.orthonormalized() * _rig.carry_dir.normalized()
	var axis: Vector3 = (hb * _rig.weapon_axis).normalized().lerp(held, _rig_carry).normalized()
	var to_cam: Vector3 = (cam.global_position - grip).normalized()
	var x: Vector3 = axis.cross(to_cam)
	if x.length_squared() < 0.01:
		x = cam.global_basis.x
	x = x.normalized()
	var z: Vector3 = x.cross(axis).normalized()
	var wh: float = maxf(float(tex.get_height()), 1.0)
	var ratio: float = float(_WEAPON_LENGTH_RATIO.get(_held_weapon_id, 0.56)) * (1.08 if _held_weapon_evolved else 1.0)
	var uv: Vector2 = _grip_uv(_held_weapon_id)
	var px: float = _target_height * ratio * 1.12 / wh
	if solid:
		_place_solid(grip, axis, x, z, to_cam, _target_height * ratio * 1.32)
		return
	_rig_weapon.texture = tex
	_rig_weapon.pixel_size = px
	_rig_weapon.modulate = Color(1, 1, 1, _opacity)
	_rig_weapon.offset = Vector2((0.5 - uv.x) * float(tex.get_width()), -(0.5 - uv.y) * wh)
	# 往镜头方向挪，和人物的深度修正保持一致
	var lift: float = maxf(grip.y - global_position.y, 0.0) * 0.86 + 0.10
	_rig_weapon.global_transform = Transform3D(Basis(x, axis, z), grip + to_cam * lift)


# 立体武器：握点对准手，挥到最快时略微拉长（只有几帧），刀刃朝挥动方向
func _place_solid(grip: Vector3, axis: Vector3, x: Vector3, z: Vector3, to_cam: Vector3, len: float) -> void:
	var key: String = _held_weapon_id + ("_evo" if _held_weapon_evolved else "")
	if _w3 == null or _w3_key != key:
		if _w3 != null:
			_w3.queue_free()
		_w3 = HeroWeapon.make(key)
		_w3.top_level = true
		add_child(_w3)
		_w3_key = key
		_w3.visible = is_visible_in_tree()
	var fast: float = 0.0
	if _swing_timer > 0.0:
		var p: float = clampf(1.0 - _swing_timer / maxf(_swing_duration, 0.05), 0.0, 1.0)
		fast = smoothstep(0.32, 0.44, p) * (1.0 - smoothstep(0.55, 0.75, p))
	if _held_weapon_id == "katana" and fast > 0.1 and x.dot(_w3.tip() - _w3_tip) > 0.0: # 刃在 -X 一侧
		x = -x
		z = -z
	_w3_tip = _w3.tip()
	if _held_weapon_id == "chainsaw" and _swing_timer > 0.0: # 开锯时机身在抖
		grip += x * sin(_fx_pulse * 9.0) * 0.018
	var turn := Basis(axis, 0.38) # 转过来一点，看得见厚度
	var lift: float = maxf(grip.y - global_position.y, 0.0) * 0.86 + 0.10
	_w3.global_transform = Transform3D(turn * Basis(x * len, axis * len * (1.0 + 0.16 * fast), z * len), grip + to_cam * lift)
	if _held_weapon_id == "flail" and _swing_timer > 0.0:
		var q: float = clampf(1.0 - _swing_timer / maxf(_swing_duration, 0.05), 0.0, 1.0)
		_w3.whip(_aim_dir.rotated(Vector3.UP, PI * 0.98 - TAU * 0.98 * minf(q * 1.6, 1.0)), 1.0 - smoothstep(0.7, 1.0, q))
	var fc: Color = _flash_color
	fc.a = clampf(_flash_alpha * 0.8, 0.0, 0.9)
	_w3.look(_opacity, fc, 0.4 + 1.2 * fast)


func _build_ground_shadow() -> void:
	_shadow_mesh = MeshInstance3D.new()
	_shadow_mesh.name = "FootShadow"
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.05 * _shadow_scale, 0.92 * _shadow_scale)
	_shadow_mesh.mesh = plane
	_shadow_mesh.position = Vector3(0.0, 0.016, 0.0)
	_shadow_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_shadow_mat = StandardMaterial3D.new()
	_shadow_mat.albedo_texture = ProcTextures.get_soft_shadow_texture()
	_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_mesh.material_override = _shadow_mat
	add_child(_shadow_mesh)


func configure_appearance(cfg: Dictionary) -> void:
	_target_height = float(cfg.get("height", Tuning.PLAYER_HEIGHT))
	_shadow_scale = float(cfg.get("shadow_scale", 1.0))
	if _shadow_mesh != null:
		_shadow_mesh.scale = Vector3(_shadow_scale, 1.0, _shadow_scale)
	if _body_sprite != null:
		_apply_visual_layers(true)


func enable_occlusion_silhouette() -> void:
	if _silhouette_mesh != null or _body_sprite == null:
		return
	if _silhouette_shader == null:
		_silhouette_shader = Shader.new()
		_silhouette_shader.code = _SILHOUETTE_SHADER_CODE

	var px_size: float = _compute_pixel_size()
	var quad := QuadMesh.new()
	quad.size = Vector2(222.0 * px_size, _FRAME_HEIGHT_PX * px_size)

	_silhouette_mat = ShaderMaterial.new()
	_silhouette_mat.shader = _silhouette_shader
	_silhouette_mat.render_priority = 12
	var cur_tex: Texture2D = _body_sprite.texture if _body_sprite.texture != null else _get_frame_texture("idle/00.png")
	_silhouette_mat.set_shader_parameter("sprite_tex", cur_tex)
	_silhouette_mat.set_shader_parameter(
		"silhouette_color",
		Color(Palette.PLAYER_SILHOUETTE.r, Palette.PLAYER_SILHOUETTE.g, Palette.PLAYER_SILHOUETTE.b, Tuning.PLAYER_SILHOUETTE_ALPHA)
	)
	_silhouette_mat.set_shader_parameter("depth_bias", 0.75 if _rig != null else 0.14)
	_silhouette_mat.set_shader_parameter("flip_x", 1.0 if _current_flip_left else 0.0)

	_silhouette_mesh = MeshInstance3D.new()
	_silhouette_mesh.name = "OcclusionSilhouette"
	_silhouette_mesh.mesh = quad
	_silhouette_mesh.position = Vector3(0.0, (_FOOT_Y_PX - _FRAME_HEIGHT_PX * 0.5) * px_size, 0.0)
	_silhouette_mesh.material_override = _silhouette_mat
	_silhouette_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_silhouette_mesh.scale = VIEW_SCALE
	add_child(_silhouette_mesh)


func enable_dash_ready_ring() -> void:
	if _ready_ring_mesh != null:
		return
	_ready_ring_mesh = MeshInstance3D.new()
	_ready_ring_mesh.name = "DashReadyRing"
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.15, 1.15)
	_ready_ring_mesh.mesh = plane
	_ready_ring_mesh.position = Vector3(0.0, 0.024, 0.0)
	_ready_ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ready_ring_mesh.visible = false

	_ready_ring_mat = StandardMaterial3D.new()
	_ready_ring_mat.albedo_texture = ProcTextures.get_ring_texture()
	_ready_ring_mat.albedo_color = Color(Palette.DASH_READY_RING.r, Palette.DASH_READY_RING.g, Palette.DASH_READY_RING.b, 0.9)
	_ready_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ready_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ready_ring_mat.emission_enabled = true
	_ready_ring_mat.emission = Palette.DASH_READY_RING
	_ready_ring_mat.emission_energy_multiplier = 2.0
	_ready_ring_mesh.material_override = _ready_ring_mat
	add_child(_ready_ring_mesh)


func trigger_dash_ready_pulse() -> void:
	if _ready_ring_mesh == null:
		enable_dash_ready_ring()
	_ready_pulse_timer = Tuning.PLAYER_DASH_READY_PULSE_DURATION


func capture_ghost_texture() -> ImageTexture:
	var cache_key: String = "%s_%s" % [_current_frame_key, "L" if _current_flip_left else "R"]
	if _ghost_tex_cache.has(cache_key):
		return _ghost_tex_cache[cache_key] as ImageTexture
	var tex: Texture2D = _get_frame_texture(_current_frame_key)
	if tex == null:
		return null
	var img: Image = tex.get_image()
	if img == null or img.is_empty():
		return null
	if _current_flip_left:
		img = img.duplicate() as Image
		img.flip_x()
	var itex: ImageTexture = ImageTexture.create_from_image(img)
	_ghost_tex_cache[cache_key] = itex
	return itex


func get_sprite_world_position() -> Vector3:
	if _body_sprite != null and _body_sprite.is_inside_tree():
		return _body_sprite.global_position
	var px_size: float = _compute_pixel_size()
	return global_position + Vector3(0.0, (_FOOT_Y_PX - _FRAME_HEIGHT_PX * 0.5) * px_size * VIEW_SCALE.y, 0.0)


func get_sprite_pixel_size() -> float:
	return _compute_pixel_size()


func get_current_frame_key() -> String:
	return _current_frame_key


func set_facing(dir: int) -> void:
	var clamped: int = clampi(dir, Facing.FRONT, Facing.RIGHT)
	_facing = clamped
	if clamped == Facing.LEFT:
		_side_flip_left = true
	elif clamped == Facing.RIGHT:
		_side_flip_left = false
	if _body_sprite != null:
		_apply_visual_layers(false)


func set_move_speed(speed: float) -> void:
	_move_speed = maxf(0.0, speed)


func set_aim_dir(dir: Vector3) -> void:
	if absf(dir.x) > 0.05:
		_aim_dir_x = dir.x
	if dir.length_squared() > 0.01:
		_aim_dir = dir


func react(dir: Vector3, tier: int, col: Color) -> void:
	HitReact.of(self, [_body_sprite, _weapon_sprite], _anim_pivot, 1.7).hit(dir, tier, col, col)
	if _silhouette_mesh != null:
		_silhouette_mesh.visible = false # 身子在抖，遮挡轮廓对不齐会闪一下青色，先收起来


## 打中的瞬间直接跳到“棒子碰到人”的那一帧，这样定格定住的就是最有力的姿势
func snap_swing_contact() -> void:
	if _swing_timer > _swing_duration * 0.4:
		_swing_timer = _swing_duration * 0.4
		_apply_visual_layers(false)


func trigger_flash(color: Color, alpha: float = 0.9) -> void:
	_flash_color = color
	_flash_alpha = clampf(alpha, 0.0, 1.0)


func set_paralyzed(active: bool) -> void:
	_paralyzed = active


func set_squashed_flat(active: bool) -> void:
	_squashed_flat = active


func set_air_height(height_above_ground: float) -> void:
	_air_height = maxf(0.0, height_above_ground)


func set_extra_tilt(rad: float) -> void:
	_extra_tilt_rad = rad


func set_redraw_interval(_interval_sec: float = 0.0) -> void:
	# 帧贴图无 SubViewport 重绘开销，空实现保持接口兼容
	pass


func set_held_weapon(weapon_id: String, evolved: bool = false) -> void:
	var eff_id: String = weapon_id
	var eff_evo: bool = evolved
	if _chainsaw_man_mode and eff_id == "chainsaw":
		eff_evo = true
	if _held_weapon_id == eff_id and _held_weapon_evolved == eff_evo:
		return
	_held_weapon_id = eff_id
	_held_weapon_evolved = eff_evo
	if _body_sprite != null:
		_apply_weapon_layer(true)


func set_chainsaw_man_mode(active: bool) -> void:
	if _chainsaw_man_mode == active:
		return
	_chainsaw_man_mode = active
	if _chainsaw_aura_sprite != null:
		_chainsaw_aura_sprite.visible = active
	if active and _held_weapon_id == "chainsaw" and not _held_weapon_evolved:
		_held_weapon_evolved = true
		_apply_weapon_layer(true)


func set_god_pan_shield(active: bool) -> void:
	if _god_pan_shield == active:
		return
	_god_pan_shield = active
	if _god_pan_ring_mesh != null:
		_god_pan_ring_mesh.visible = active


func set_opacity(alpha: float) -> void:
	_opacity = clampf(alpha, 0.0, 1.0)
	if _shadow_mat != null:
		var c: Color = _shadow_mat.albedo_color
		_shadow_mat.albedo_color = Color(c.r, c.g, c.b, _opacity)
	if _body_sprite != null:
		_apply_modulate(false)


func play(anim_name: String, custom_duration: float = -1.0) -> void:
	if anim_name == "swing":
		_swing_duration = custom_duration if custom_duration > 0.05 else _DEFAULT_SWING_DURATION
		_swing_timer = _swing_duration
		# 挥击时统一侧身朝瞄准方向
		if absf(_aim_dir_x) > 0.05:
			_swing_flip_left = (_aim_dir_x < 0.0)
		else:
			_swing_flip_left = _side_flip_left
		_squash = Vector2(Tuning.PLAYER_SWING_SQUASH_X, Tuning.PLAYER_SWING_SQUASH_Y)
		_tilt_rad = deg_to_rad(7.0) * (-1.0 if _swing_flip_left else 1.0)
		if _body_sprite != null:
			_apply_visual_layers(false)
		return
	if anim_name == "dash":
		_dash_duration = custom_duration if custom_duration > 0.05 else Tuning.PLAYER_DASH_DURATION
		_dash_timer = _dash_duration
		_squash = Vector2(1.24, 0.85)
		_tilt_rad = deg_to_rad(12.0) * (-1.0 if _side_flip_left else 1.0)
		_flash_color = Palette.DASH_GHOST
		_flash_alpha = 0.32
		if _body_sprite != null:
			_apply_visual_layers(false)
		return
	if anim_name == "hurt":
		_hurt_timer = _HURT_DURATION
		_squash = Vector2(1.22, 0.80)
		_flash_color = Palette.POLICE_ALERT_RED
		_flash_alpha = 0.92
		if _body_sprite != null:
			_apply_visual_layers(false)
		return
	if anim_name == "hit":
		_squash = Vector2(0.86, 1.16)
		_flash_color = Palette.UI_TEXT
		_flash_alpha = 0.85
		return
	if anim_name == "bonk":
		_bonk_wobble_timer = _BONK_WOBBLE_DURATION
		_squash = Vector2(1.34, 0.72)
		_tilt_rad = deg_to_rad(-16.0) * (-1.0 if _side_flip_left else 1.0)
		_flash_color = Palette.COIN
		_flash_alpha = 0.78
		return
	if anim_name == "jump":
		_base_anim = "jump"
		_squash = Vector2(0.84, 1.24)
		_tilt_rad = deg_to_rad(10.0) * (-1.0 if _side_flip_left else 1.0)
		return
	if anim_name == "land":
		_base_anim = "idle"
		_squash = Vector2(1.32, 0.72)
		_tilt_rad = 0.0
		return

	if _base_anim != anim_name:
		_base_anim = anim_name
		if anim_name == "idle":
			_idle_seq_idx = 0
			_idle_step_timer = 0.0
		if _body_sprite != null:
			_apply_visual_layers(false)


func _compute_pixel_size() -> float:
	return _target_height / _CHAR_REF_PX


func _sync_billboard_yaw() -> void:
	if _billboard_root == null or not is_inside_tree():
		return
	var frame_id: int = Engine.get_process_frames()
	if _cached_cam_frame != frame_id:
		var vp: Viewport = get_viewport()
		var cam: Camera3D = vp.get_camera_3d() if vp != null else null
		if cam != null:
			var cam_z: Vector3 = cam.global_basis.z
			var flat_len_sq: float = cam_z.x * cam_z.x + cam_z.z * cam_z.z
			if flat_len_sq > 0.0001:
				_cached_cam_yaw = atan2(cam_z.x, cam_z.z)
			_cached_cam_frame = frame_id
	_billboard_root.global_basis = Basis(Vector3.UP, _cached_cam_yaw) * Basis.from_scale(VIEW_SCALE)


func _resolve_active_frame() -> void:
	# 优先级：受击 > 冲刺 > 挥击 > 移动/跳跃/站立
	if _hurt_timer > 0.0:
		var p_h: float = clampf(1.0 - (_hurt_timer / _HURT_DURATION), 0.0, 0.999)
		_current_anim_dir = "hurt"
		_current_frame_idx = clampi(int(floorf(p_h * float(_HURT_FRAME_COUNT))), 0, _HURT_FRAME_COUNT - 1)
		_current_flip_left = _side_flip_left
	elif _dash_timer > 0.0:
		var p_d: float = clampf(1.0 - (_dash_timer / maxf(_dash_duration, 0.05)), 0.0, 0.999)
		_current_anim_dir = "dash"
		_current_frame_idx = clampi(int(floorf(p_d * float(_DASH_FRAME_COUNT))), 0, _DASH_FRAME_COUNT - 1)
		_current_flip_left = _side_flip_left
	elif _swing_timer > 0.0:
		var p_s: float = clampf(1.0 - (_swing_timer / maxf(_swing_duration, 0.05)), 0.0, 0.999)
		_current_anim_dir = "swing"
		_current_frame_idx = clampi(int(floorf(p_s * float(_SWING_FRAME_COUNT))), 0, _SWING_FRAME_COUNT - 1)
		_current_flip_left = _swing_flip_left
	elif _base_anim == "run":
		_current_frame_idx = _run_frame_idx % _RUN_FRAME_COUNT
		if _facing == Facing.BACK:
			_current_anim_dir = "run_back"
			_current_flip_left = false
		elif _facing == Facing.FRONT:
			_current_anim_dir = "run_front"
			_current_flip_left = false
		else:
			_current_anim_dir = "run_side"
			_current_flip_left = (_facing == Facing.LEFT)
	elif _base_anim == "jump":
		# 跳跃无专门帧，叠在朝向对应的冲刺/奔跑帧上配合拉伸表现
		if _facing == Facing.BACK:
			_current_anim_dir = "run_back"
			_current_frame_idx = 2
			_current_flip_left = false
		elif _facing == Facing.FRONT:
			_current_anim_dir = "run_front"
			_current_frame_idx = 2
			_current_flip_left = false
		else:
			_current_anim_dir = "dash"
			_current_frame_idx = 1
			_current_flip_left = _side_flip_left
	else:
		# 站立不动：背对镜头用 run_back 第 0 帧，正面/左右用 idle 4 帧循环
		if _facing == Facing.BACK:
			_current_anim_dir = "run_back"
			_current_frame_idx = 0
			_current_flip_left = false
		else:
			_current_anim_dir = "idle"
			_current_frame_idx = _IDLE_SEQ[_idle_seq_idx % _IDLE_SEQ.size()]
			_current_flip_left = (_facing == Facing.LEFT)

	_current_frame_key = "%s/%02d.png" % [_current_anim_dir, _current_frame_idx]


func _apply_visual_layers(force: bool) -> void:
	if _body_sprite == null:
		return
	_resolve_active_frame()

	var frame_changed: bool = force or (_applied_frame_key != _current_frame_key) or (_applied_flip_left != _current_flip_left)
	if frame_changed:
		_applied_frame_key = _current_frame_key
		_applied_flip_left = _current_flip_left

		var tex: Texture2D = _get_frame_texture(_current_frame_key)
		var px_size: float = _compute_pixel_size()
		var fw: float = float(tex.get_width()) if tex != null else 222.0
		var fh: float = float(tex.get_height()) if tex != null else _FRAME_HEIGHT_PX
		var body_y: float = (_FOOT_Y_PX - fh * 0.5) * px_size

		_body_sprite.texture = tex
		_body_sprite.pixel_size = px_size
		_body_sprite.flip_h = _current_flip_left
		_body_sprite.position = Vector3(0.0, body_y, 0.0)

		if _chainsaw_aura_sprite != null:
			_chainsaw_aura_sprite.texture = tex
			_chainsaw_aura_sprite.pixel_size = px_size
			_chainsaw_aura_sprite.flip_h = _current_flip_left
			_chainsaw_aura_sprite.position = Vector3(0.0, body_y, -0.008)
			if _chainsaw_aura_mat != null:
				_chainsaw_aura_mat.set_shader_parameter("sprite_tex", tex)
				_chainsaw_aura_mat.set_shader_parameter("flip_x", 1.0 if _current_flip_left else 0.0)

		if _silhouette_mesh != null and _silhouette_mat != null:
			if _silhouette_mesh.mesh is QuadMesh:
				(_silhouette_mesh.mesh as QuadMesh).size = Vector2(fw * px_size, fh * px_size)
			_silhouette_mat.set_shader_parameter("sprite_tex", tex)
			_silhouette_mat.set_shader_parameter("flip_x", 1.0 if _current_flip_left else 0.0)

	_apply_weapon_layer(frame_changed)


func _apply_weapon_layer(force_tex_update: bool) -> void:
	if _weapon_pivot == null or _weapon_sprite == null:
		return
	if _held_weapon_id.is_empty() or _rig != null:
		_weapon_sprite.visible = false
		return

	var w_key: String = "%s_%d_%d" % [_held_weapon_id, 1 if _held_weapon_evolved else 0, 1 if _current_flip_left else 0]
	var w_tex: Texture2D = _get_weapon_texture(_held_weapon_id, _held_weapon_evolved)
	if w_tex == null:
		_weapon_sprite.visible = false
		return

	_weapon_sprite.visible = true
	var px_size: float = _compute_pixel_size()
	var body_tex: Texture2D = _body_sprite.texture
	var fw: float = float(body_tex.get_width()) if body_tex != null else 222.0
	var fh: float = float(body_tex.get_height()) if body_tex != null else _FRAME_HEIGHT_PX

	# 1. 手部挂点换算成本地坐标（朝左时水平镜像）
	var hand_uv: Vector2 = _get_hand_uv(_current_frame_key)
	var hand_x: float = ((0.5 - hand_uv.x) if _current_flip_left else (hand_uv.x - 0.5)) * fw * px_size
	var hand_y: float = (_FOOT_Y_PX - hand_uv.y * fh) * px_size

	# 武器前后层级：背对镜头时藏在身后，正面/侧身/挥击时在身前
	var behind_body: bool = (_current_anim_dir == "run_back")
	var hand_z: float = -0.012 if behind_body else 0.014
	_weapon_pivot.position = Vector3(hand_x, hand_y, hand_z)
	_weapon_sprite.render_priority = -1 if behind_body else 1
	_weapon_sprite.sorting_offset = -0.02 if behind_body else 0.02

	# 2. 更新贴图、尺寸与握点对齐
	if force_tex_update or _applied_weapon_key != w_key:
		_applied_weapon_key = w_key
		var ww: float = maxf(float(w_tex.get_width()), 1.0)
		var wh: float = maxf(float(w_tex.get_height()), 1.0)
		var len_ratio: float = float(_WEAPON_LENGTH_RATIO.get(_held_weapon_id, 0.56))
		if _held_weapon_evolved:
			len_ratio *= 1.08
		if HeroWeapon.has(_held_weapon_id):
			len_ratio *= 1.22 # 贴图四周留了边，形状也比旧图细长
		var target_w_h: float = _target_height * len_ratio
		var w_px_size: float = target_w_h / wh
		var grip_uv: Vector2 = _grip_uv(_held_weapon_id)
		var eff_grip_u: float = (1.0 - grip_uv.x) if _current_flip_left else grip_uv.x
		var grip_off_x: float = (eff_grip_u - 0.5) * ww * w_px_size
		var grip_off_y: float = (0.5 - grip_uv.y) * wh * w_px_size

		_weapon_sprite.texture = w_tex
		_weapon_sprite.pixel_size = w_px_size
		_weapon_sprite.flip_h = _current_flip_left
		_weapon_sprite.position = Vector3(-grip_off_x, -grip_off_y, 0.0)

	# 3. 武器挥砍 / 平时斜靠角度
	var tilt_back_deg: float = _compute_weapon_tilt_back_deg()
	var dir_sign: float = -1.0 if _current_flip_left else 1.0
	_weapon_pivot.rotation.z = deg_to_rad(tilt_back_deg) * dir_sign


func _compute_weapon_tilt_back_deg() -> float:
	if _current_anim_dir == "swing":
		var p: float = clampf(1.0 - (_swing_timer / maxf(_swing_duration, 0.05)), 0.0, 1.0)
		if _held_weapon_id == "flail":
			# 链枷挥击做 360° 甩动
			return lerpf(60.0, -300.0, p)
		if _held_weapon_id == "chainsaw":
			# 电锯前伸高速锯削振动
			var buzz: float = sin(_fx_pulse * 4.0) * 6.5
			if p < 0.18:
				return lerpf(28.0, -78.0, p / 0.18) + buzz
			elif p < 0.82:
				return -82.0 + buzz
			else:
				return lerpf(-82.0, 20.0, (p - 0.82) / 0.18)
		# 普通近战按 6 帧动作分段插值：蓄力举到身后上方 -> 挥出到前下方 -> 收招回位
		var f_pos: float = p * float(_SWING_ANGLE_KEYS.size() - 1)
		var i0: int = clampi(int(floorf(f_pos)), 0, _SWING_ANGLE_KEYS.size() - 2)
		var frac: float = clampf(f_pos - float(i0), 0.0, 1.0)
		return lerpf(_SWING_ANGLE_KEYS[i0], _SWING_ANGLE_KEYS[i0 + 1], frac)
	if _current_anim_dir == "dash":
		# 冲刺时武器顺势向后下方拖拽，不遮挡人物面部
		return 112.0
	if _current_anim_dir == "hurt":
		return 38.0
	if _current_anim_dir == "idle" or _current_anim_dir == "run_front":
		# 正面持握时武器微向外斜靠，不遮挡人物面部
		return -26.0 + sin(_bob_phase) * 3.0
	if _current_anim_dir == "run_back":
		return -22.0 + sin(_bob_phase) * 4.0
	# 侧跑：武器往前平端，不挡脸
	return -72.0 + sin(_bob_phase) * 5.0


func _apply_modulate(force: bool) -> void:
	if _body_sprite == null:
		return
	# 轻微提亮，让深色大衣与红围巾在暗色柏油路上依然醒目清晰
	var col := Color(1.16, 1.14, 1.14, _opacity)
	if _flash_alpha > 0.01:
		var flash_hdr := Color(
			0.35 + _flash_color.r * 1.55,
			0.35 + _flash_color.g * 1.55,
			0.35 + _flash_color.b * 1.55,
			_opacity
		)
		col = col.lerp(flash_hdr, _flash_alpha)

	var disable_cut: bool = _opacity < 0.995
	if force or disable_cut != _last_alpha_cut_disabled:
		_last_alpha_cut_disabled = disable_cut
		var cut_mode: int = SpriteBase3D.ALPHA_CUT_DISABLED if disable_cut else StageRun.actor_cut()
		_body_sprite.alpha_cut = cut_mode
		if _weapon_sprite != null:
			_weapon_sprite.alpha_cut = cut_mode

	if force or not col.is_equal_approx(_last_modulate):
		_last_modulate = col
		_body_sprite.modulate = col
		if _weapon_sprite != null:
			_weapon_sprite.modulate = col


func _process(delta: float) -> void:
	if _body_sprite == null or _anim_pivot == null:
		return

	_sync_billboard_yaw()
	_fx_pulse += delta * 24.0

	# 1. 推进一次性动作计时
	if _swing_timer > 0.0:
		_swing_timer = maxf(0.0, _swing_timer - delta)
	if _dash_timer > 0.0:
		_dash_timer = maxf(0.0, _dash_timer - delta)
	if _hurt_timer > 0.0:
		_hurt_timer = maxf(0.0, _hurt_timer - delta)
	if _bonk_wobble_timer > 0.0:
		_bonk_wobble_timer = maxf(0.0, _bonk_wobble_timer - delta)

	# 2. 推进循环帧动画（跑步帧率随速度变化；站立呼吸+眨眼）
	if _base_anim == "run":
		var fps: float = 11.5
		if _move_speed > 0.05:
			fps = clampf(lerpf(8.5, 16.5, clampf((_move_speed - 1.2) / 6.5, 0.0, 1.0)), 8.0, 18.0)
		_run_frame_accum += delta * fps
		if _run_frame_accum >= 1.0:
			var steps: int = int(floorf(_run_frame_accum))
			_run_frame_accum -= float(steps)
			_run_frame_idx = (_run_frame_idx + steps) % _RUN_FRAME_COUNT
	elif _base_anim == "idle":
		_idle_step_timer += delta
		var cur_dur: float = _IDLE_FRAME_DURATIONS[_idle_seq_idx % _IDLE_FRAME_DURATIONS.size()]
		if _idle_step_timer >= cur_dur:
			_idle_step_timer -= cur_dur
			_idle_seq_idx = (_idle_seq_idx + 1) % _IDLE_SEQ.size()

	# 3. 手感层：颠动、倾斜、挤压回弹、晕眩抖动、麻痹闪烁
	var bob_y: float = 0.0
	var target_tilt: float = _extra_tilt_rad
	if _paralyzed:
		_paralyze_time += delta * 42.0
		bob_y = absf(sin(_paralyze_time)) * 0.03
		target_tilt = _extra_tilt_rad + sin(_paralyze_time) * deg_to_rad(10.0)
		_flash_color = Palette.TASER_GLOW
		_flash_alpha = 0.35 + 0.35 * (0.5 + 0.5 * sin(_paralyze_time * 1.4))
	elif _bonk_wobble_timer > 0.0:
		var bw: float = _bonk_wobble_timer / _BONK_WOBBLE_DURATION
		target_tilt = _extra_tilt_rad + sin(_fx_pulse * 2.2) * deg_to_rad(14.0) * bw
		bob_y = absf(sin(_fx_pulse * 1.6)) * 0.025 * bw
	elif _base_anim == "run" and _swing_timer <= 0.0 and _dash_timer <= 0.0 and _hurt_timer <= 0.0:
		_bob_phase += delta * Tuning.PLAYER_RUN_BOB_FREQ
		bob_y = absf(sin(_bob_phase)) * (Tuning.PLAYER_RUN_BOB_HEIGHT * 0.42)
		target_tilt = _extra_tilt_rad + sin(_bob_phase) * deg_to_rad(2.2)
	elif _base_anim == "jump":
		bob_y = 0.0
		target_tilt = _extra_tilt_rad + deg_to_rad(10.0) * (-1.0 if _side_flip_left else 1.0)
	elif _swing_timer <= 0.0 and _dash_timer <= 0.0:
		_bob_phase += delta * 2.6
		bob_y = sin(_bob_phase) * 0.008
		target_tilt = _extra_tilt_rad

	var recover: float = 1.0 - exp(-Tuning.PLAYER_ANIM_RECOVER_SPEED * delta)
	var target_squash: Vector2 = Vector2(1.38, 0.58) if _squashed_flat else Vector2.ONE
	_squash = _squash.lerp(target_squash, recover)
	_tilt_rad = lerpf(_tilt_rad, target_tilt, recover)
	if not _paralyzed:
		_flash_alpha = maxf(0.0, _flash_alpha - delta * 6.5)

	if _rig != null and _base_anim in ["run", "idle"] and not _paralyzed and _bonk_wobble_timer <= 0.0:
		bob_y = 0.0 # 立体人物自己会颠
		_tilt_rad = lerpf(_tilt_rad, _extra_tilt_rad, recover)
	_anim_pivot.position.y = bob_y
	_anim_pivot.rotation.z = -_tilt_rad
	_anim_pivot.scale = Vector3(_squash.x, _squash.y, 1.0)

	if _silhouette_mesh != null:
		var hr: Node = get_node_or_null(^"HitReact")
		_silhouette_mesh.visible = hr == null or not hr.is_processing()
		var px_size: float = _compute_pixel_size()
		_silhouette_mesh.position.y = ((_FOOT_Y_PX - _FRAME_HEIGHT_PX * 0.5) * px_size + bob_y) * VIEW_SCALE.y

	# 4. 进化电锯人橙红描边光脉冲 + 神锅金色护盾脉冲
	if _chainsaw_man_mode and _chainsaw_aura_sprite != null:
		_chainsaw_aura_sprite.visible = true
		var cp: float = 0.5 + 0.5 * sin(_fx_pulse * 0.9)
		var cs: float = lerpf(1.07, 1.12, cp)
		_chainsaw_aura_sprite.scale = Vector3(cs, cs, 1.0)
		if _chainsaw_aura_mat != null:
			_chainsaw_aura_mat.set_shader_parameter(
				"aura_color",
				Color(1.45 + 0.35 * cp, 0.36 + 0.14 * cp, 0.07, (0.80 + 0.16 * cp) * _opacity)
			)

	if _god_pan_shield and _god_pan_ring_mesh != null and _god_pan_ring_mat != null:
		_god_pan_ring_mesh.visible = true
		var gp: float = 0.5 + 0.5 * sin(_fx_pulse * 0.45)
		var gs: float = lerpf(0.96, 1.05, gp)
		_god_pan_ring_mesh.scale = Vector3(gs, gs, 1.0)
		_god_pan_ring_mat.albedo_color = Color(Palette.WEAPON_EVOLVED_GOLD.r, Palette.WEAPON_EVOLVED_GOLD.g, Palette.WEAPON_EVOLVED_GOLD.b, (0.72 + 0.22 * gp) * _opacity)

	# 5. 地面阴影随高度微调
	if _shadow_mesh != null:
		if _air_height > 0.02:
			_shadow_mesh.position.y = -_air_height + 0.02
			var air_s: float = clampf(1.0 - _air_height * 0.075, 0.48, 1.0) * _shadow_scale
			_shadow_mesh.scale = Vector3(air_s, 1.0, air_s)
		else:
			_shadow_mesh.position.y = 0.016
			var shadow_s: float = clampf(1.0 - bob_y * 1.4, 0.82, 1.04) * _shadow_scale
			_shadow_mesh.scale = Vector3(shadow_s, 1.0, shadow_s)

	# 6. 冲刺冷却就绪脚下脉冲环
	if _ready_pulse_timer > 0.0:
		_ready_pulse_timer = maxf(0.0, _ready_pulse_timer - delta)
		var p_dur: float = maxf(Tuning.PLAYER_DASH_READY_PULSE_DURATION, 0.05)
		var p: float = 1.0 - (_ready_pulse_timer / p_dur)
		var fade: float = (1.0 - p) * (1.0 - p)
		if _ready_ring_mesh != null and _ready_ring_mat != null:
			_ready_ring_mesh.visible = _ready_pulse_timer > 0.0
			var ring_s: float = lerpf(0.65, 1.32, p)
			_ready_ring_mesh.scale = Vector3(ring_s, 1.0, ring_s)
			_ready_ring_mat.albedo_color = Color(Palette.DASH_READY_RING.r, Palette.DASH_READY_RING.g, Palette.DASH_READY_RING.b, fade * 0.92)
			_ready_ring_mat.emission_energy_multiplier = 2.2 * fade
		if _shadow_mat != null:
			_shadow_mat.albedo_color = Color.WHITE.lerp(Palette.DASH_READY_RING, fade * 0.75)
	elif _ready_ring_mesh != null and _ready_ring_mesh.visible:
		_ready_ring_mesh.visible = false
		if _shadow_mat != null:
			_shadow_mat.albedo_color = Color(1.0, 1.0, 1.0, _opacity)

	if _rig != null:
		_update_rig(delta)
	_apply_visual_layers(false)
	_apply_modulate(false)
