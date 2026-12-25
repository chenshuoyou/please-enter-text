class_name PoliceSprite
extends Node3D

# 警察 / 警犬 / 肌肉狗 / 记者贴图显示层：
# 使用三层 Sprite3D（身体帧 + 谷歌 emoji_ol 表情 + 帽子/头盔）直接替代 CharacterSprite，
# 彻底移除 SubViewport 每帧重绘，并支持表情随状态实时切换。

const _ASSET_ROOT: String = "res://ui/kit/police"
const _FRAMES_JSON_PATH: String = "res://ui/kit/police/police_frames.json"
const _FRAME_HEIGHT_PX: float = 256.0
const _FOOT_FROM_BOTTOM_PX: float = 12.0
const _FOOT_Y_PX: float = _FRAME_HEIGHT_PX - _FOOT_FROM_BOTTOM_PX # 244.0
const _EMOJI_BASE_PX: float = 256.0
const _EMOJI_TOTAL_PX: float = 292.0
const _HUMAN_REF_PX: float = 158.0
const _DOG_REF_PX: float = 154.0

const _ATTACK_DURATION: float = 0.12
const _RECOVER_DURATION: float = 0.25
const _HURT_DURATION: float = 0.35
const _IDLE_BREATH_INTERVAL: float = 0.50

# 静态共享资源缓存（所有警察实例共享，零重复 IO）
static var _frames_meta: Dictionary = {}
static var _meta_loaded: bool = false
static var _body_tex_cache: Dictionary = {} # "tier/frame" -> Texture2D
static var _hat_tex_cache: Dictionary = {} # "tier" -> Texture2D
static var _emoji_tex_cache: Dictionary = {} # "face" -> Texture2D
static var _cached_cam_frame: int = -1
static var _cached_cam_yaw: float = 0.0

const VIEW_TALL: float = 1.16 # 镜头俯角 52 → 58 度，站着的贴图会显扁，竖直补回来
var _billboard_root: Node3D = null
var _anim_pivot: Node3D = null
var _body_sprite: Sprite3D = null
var _face_sprite: Sprite3D = null
var _hat_sprite: Sprite3D = null
var _shadow_mesh: MeshInstance3D = null
var _shadow_mat: StandardMaterial3D = null

var _appearance_cfg: Dictionary = {}
var _target_height: float = 1.7
var _is_dog: bool = false
var _is_muscle_dog: bool = false
var _tier_art: String = "patrol"
var _base_face: String = "calm"

var _facing: int = CharacterSprite.Facing.RIGHT
var _facing_left: bool = false
var _base_anim: String = "idle"
var _move_speed: float = 0.0
var _run_frame_accum: float = 0.0
var _run_frame_idx: int = 0
var _idle_breath_timer: float = 0.0
var _idle_alt: bool = false

# 动作覆盖计时器：hit (0.35s) 与 swing (attack 0.12s -> recover 0.25s)
var _hurt_timer: float = 0.0
var _attack_phase: int = 0 # 0=无, 1=attack, 2=recover
var _attack_timer: float = 0.0

# 形变 / 倾斜 / 闪色 / 脉冲 / 透明度
var _bob_phase: float = 0.0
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
var _windup_telegraph: bool = false
var _windup_is_taser: bool = false
var _super_armor: bool = false
var _dog_red_eyes: bool = false
var _dog_crouch: bool = false
var _fx_pulse: float = 0.0

# 脏检查缓存，减少每帧无谓的属性写入
var _applied_tier: String = ""
var _applied_frame: String = ""
var _applied_face: String = ""
var _applied_flip_left: bool = false
var _applied_px_size: float = -1.0
var _last_modulate: Color = Color(-1.0, -1.0, -1.0, -1.0)
var _last_alpha_cut_disabled: bool = false


static func _ensure_meta_loaded() -> void:
	if _meta_loaded:
		return
	_meta_loaded = true
	if not FileAccess.file_exists(_FRAMES_JSON_PATH):
		push_error("[PoliceSprite] 缺少帧元数据文件: %s" % _FRAMES_JSON_PATH)
		return
	var text: String = FileAccess.get_file_as_string(_FRAMES_JSON_PATH)
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		_frames_meta = parsed as Dictionary
	else:
		push_error("[PoliceSprite] 解析 %s 失败" % _FRAMES_JSON_PATH)


static func _get_body_texture(tier_id: String, frame_name: String) -> Texture2D:
	var key: String = "%s/%s" % [tier_id, frame_name]
	if _body_tex_cache.has(key):
		return _body_tex_cache[key] as Texture2D
	var path: String = "%s/%s/%s.png" % [_ASSET_ROOT, tier_id, frame_name]
	var tex: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	_body_tex_cache[key] = tex
	return tex


static func _get_hat_texture(tier_id: String) -> Texture2D:
	if _hat_tex_cache.has(tier_id):
		return _hat_tex_cache[tier_id] as Texture2D
	var path: String = "%s/%s/hat.png" % [_ASSET_ROOT, tier_id]
	var tex: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	_hat_tex_cache[tier_id] = tex
	return tex


static func _get_emoji_texture(face_name: String) -> Texture2D:
	if _emoji_tex_cache.has(face_name):
		return _emoji_tex_cache[face_name] as Texture2D
	var path: String = "%s/emoji_ol/%s.png" % [_ASSET_ROOT, face_name]
	var tex: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	if tex == null and face_name != "calm":
		tex = _get_emoji_texture("calm")
	_emoji_tex_cache[face_name] = tex
	return tex


func _ready() -> void:
	_ensure_meta_loaded()
	_target_height = float(_appearance_cfg.get("height", Tuning.PLAYER_HEIGHT))
	_is_dog = bool(_appearance_cfg.get("is_dog", _tier_art == "dog" or _tier_art == "mdog"))
	_idle_breath_timer = randf_range(0.0, _IDLE_BREATH_INTERVAL)
	_build_sprites()
	_build_ground_shadow()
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

	_body_sprite = _create_layer_sprite("BodySprite", 0, 0.0)
	_face_sprite = _create_layer_sprite("FaceSprite", 1, 0.02)
	_face_sprite.shaded = false  # 表情不吃场景光：奶月夜等暗场也一眼看清
	_hat_sprite = _create_layer_sprite("HatSprite", 2, 0.04)
	_anim_pivot.add_child(_body_sprite)
	_anim_pivot.add_child(_face_sprite)
	_anim_pivot.add_child(_hat_sprite)


func _create_layer_sprite(node_name: String, priority: int, sort_off: float) -> Sprite3D:
	var sp := Sprite3D.new()
	sp.name = node_name
	sp.centered = true
	sp.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	sp.double_sided = true
	sp.shaded = true
	sp.alpha_cut = StageRun.actor_cut()
	sp.alpha_scissor_threshold = 0.5
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sp.render_priority = priority
	sp.sorting_offset = sort_off
	return sp


func _build_ground_shadow() -> void:
	_shadow_mesh = MeshInstance3D.new()
	_shadow_mesh.name = "FootShadow"
	var plane := PlaneMesh.new()
	var s_scale: float = float(_appearance_cfg.get("shadow_scale", 1.0))
	plane.size = Vector2(1.05 * s_scale, 0.92 * s_scale)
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
	_appearance_cfg = cfg.duplicate()
	_target_height = float(_appearance_cfg.get("height", Tuning.PLAYER_HEIGHT))
	_is_dog = bool(_appearance_cfg.get("is_dog", false))
	if _appearance_cfg.has("tier_art"):
		_tier_art = String(_appearance_cfg["tier_art"])
	elif _is_dog:
		_tier_art = "mdog" if _is_muscle_dog else "dog"
	if _shadow_mesh != null:
		var s_scale: float = float(_appearance_cfg.get("shadow_scale", 1.0))
		_shadow_mesh.scale = Vector3(s_scale, 1.0, s_scale)
	if _body_sprite != null:
		_apply_visual_layers(true)


func set_tier_art(id: String) -> void:
	var norm: String = id.strip_edges().to_lower()
	if norm == "muscle_dog":
		norm = "mdog"
	if norm.is_empty():
		return
	if _tier_art == norm:
		return
	_tier_art = norm
	_is_dog = (_tier_art == "dog" or _tier_art == "mdog")
	_is_muscle_dog = (_tier_art == "mdog")
	if _body_sprite != null:
		_apply_visual_layers(true)


func set_face(face_name: String) -> void:
	if face_name.is_empty() or _base_face == face_name:
		return
	_base_face = face_name
	if _body_sprite != null:
		_apply_visual_layers(false)


func set_move_speed(speed: float) -> void:
	_move_speed = maxf(0.0, speed)


func set_facing(dir: int) -> void:
	var clamped: int = clampi(dir, CharacterSprite.Facing.FRONT, CharacterSprite.Facing.RIGHT)
	_facing = clamped
	# FRONT / BACK 保持上一次的左右朝向
	if clamped == CharacterSprite.Facing.LEFT:
		_facing_left = true
	elif clamped == CharacterSprite.Facing.RIGHT:
		_facing_left = false
	if _body_sprite != null:
		_apply_visual_layers(false)


func play(anim_name: String) -> void:
	if anim_name == "swing":
		_attack_phase = 1
		_attack_timer = _ATTACK_DURATION
		_squash = Vector2(Tuning.PLAYER_SWING_SQUASH_X, Tuning.PLAYER_SWING_SQUASH_Y)
		_tilt_rad = deg_to_rad(8.0) * (-1.0 if _facing_left else 1.0)
		if _body_sprite != null:
			_apply_visual_layers(false)
		return
	if anim_name == "hit":
		_hurt_timer = _HURT_DURATION
		_squash = Vector2(0.86, 1.16)
		_flash_color = Palette.UI_TEXT
		_flash_alpha = 0.85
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
	if _base_anim != anim_name:
		_base_anim = anim_name
		if anim_name == "idle":
			_idle_breath_timer = 0.0
			_idle_alt = false
		if _body_sprite != null:
			_apply_visual_layers(false)


## 挨打反应：剪影闪、抖、后仰
func react(dir: Vector3, tier: int) -> void:
	HitReact.of(self, [_body_sprite, _face_sprite, _hat_sprite], _anim_pivot, _target_height).hit(dir, tier, HitFeel.accent(), HitFeel.flash_color())


func trigger_flash(color: Color, alpha: float = 0.9) -> void:
	_flash_color = color
	_flash_alpha = clampf(alpha, 0.0, 1.0)


func set_redraw_interval(_interval_sec: float = 0.0) -> void:
	# 现成贴图无 SubViewport 重绘开销，空实现保持签名兼容
	pass


func set_dog_crouch(active: bool) -> void:
	_dog_crouch = active


func set_dog_red_eyes(active: bool) -> void:
	_dog_red_eyes = active


func set_muscle_dog(active: bool) -> void:
	_is_muscle_dog = active
	if _is_dog or _tier_art == "dog" or _tier_art == "mdog":
		set_tier_art("mdog" if active else "dog")


func set_super_armor(active: bool) -> void:
	_super_armor = active


func set_windup_telegraph(active: bool, is_taser: bool = false) -> void:
	_windup_telegraph = active
	_windup_is_taser = is_taser


func set_extra_tilt(rad: float) -> void:
	_extra_tilt_rad = rad


func set_squashed_flat(active: bool) -> void:
	_squashed_flat = active


func set_paralyzed(active: bool) -> void:
	_paralyzed = active


func set_air_height(height_above_ground: float) -> void:
	_air_height = maxf(0.0, height_above_ground)


func set_opacity(alpha: float) -> void:
	_opacity = clampf(alpha, 0.0, 1.0)
	if _shadow_mat != null:
		var c: Color = _shadow_mat.albedo_color
		_shadow_mat.albedo_color = Color(c.r, c.g, c.b, _opacity)
	if _body_sprite != null:
		_apply_modulate(false)


func get_sprite_world_position() -> Vector3:
	if _body_sprite != null and _body_sprite.is_inside_tree():
		return _body_sprite.global_position
	return global_position + Vector3(0.0, _target_height * 0.5, 0.0)


func get_sprite_pixel_size() -> float:
	return _compute_pixel_size()


func _is_human_tier() -> bool:
	return _tier_art != "dog" and _tier_art != "mdog"


func _compute_pixel_size() -> float:
	var ref_px: float = _HUMAN_REF_PX if _is_human_tier() else _DOG_REF_PX
	return _target_height / ref_px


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
	_billboard_root.global_basis = Basis(Vector3.UP, _cached_cam_yaw) * Basis.from_scale(Vector3(1.0, VIEW_TALL, 1.0))


func _pick_logical_frame() -> String:
	if _hurt_timer > 0.0 and _base_face != "melt":
		return "hurt"
	if _attack_phase == 1:
		return "attack"
	if _attack_phase == 2:
		return "recover"
	match _base_anim:
		"run":
			return "run_%02d" % _run_frame_idx
		"windup", "flex":
			return "windup"
		"leap":
			return "leap"
		"stunned":
			return "stunned"
		"alert":
			return "alert"
		"recover":
			return "recover"
		"hurt":
			return "hurt"
		"eat":
			return "idle"
		_:
			return "idle2" if (_idle_alt and _is_human_tier()) else "idle"


func _resolve_frame_name(tier_id: String, logical_frame: String) -> String:
	var tier_dict: Dictionary = _frames_meta.get(tier_id, {}) as Dictionary
	var frames_dict: Dictionary = tier_dict.get("frames", {}) as Dictionary
	if frames_dict.has(logical_frame):
		return logical_frame
	if tier_id == "dog":
		match logical_frame:
			"attack":
				return "leap"
			"hurt":
				return "stunned"
			"recover", "idle2":
				return "idle"
	elif tier_id == "mdog":
		match logical_frame:
			"windup":
				return "flex"
			"attack", "leap":
				return "punch"
			"stunned":
				return "hurt"
			"alert", "idle2":
				return "idle"
	else:
		match logical_frame:
			"leap":
				return "attack"
			"stunned":
				return "hurt"
			"alert":
				return "idle"
	return "idle"


func _pick_effective_face() -> String:
	if _base_face == "melt":
		return "melt"
	if _hurt_timer > 0.0:
		return "hurt"
	if _attack_phase == 1 and _base_face != "salute" and _base_face != "yum" and _base_face != "staring":
		return "rage"
	return _base_face


func _apply_visual_layers(force: bool) -> void:
	if _body_sprite == null:
		return
	var logical: String = _pick_logical_frame()
	var frame_name: String = _resolve_frame_name(_tier_art, logical)
	var eff_face: String = _pick_effective_face()
	var px_size: float = _compute_pixel_size()

	if not force and _applied_tier == _tier_art and _applied_frame == frame_name and _applied_face == eff_face and _applied_flip_left == _facing_left and absf(_applied_px_size - px_size) < 0.00001:
		return

	_applied_tier = _tier_art
	_applied_frame = frame_name
	_applied_face = eff_face
	_applied_flip_left = _facing_left
	_applied_px_size = px_size

	var tier_dict: Dictionary = _frames_meta.get(_tier_art, {}) as Dictionary
	var frames_dict: Dictionary = tier_dict.get("frames", {}) as Dictionary
	var fdata: Dictionary = frames_dict.get(frame_name, {}) as Dictionary
	var fsize: Array = fdata.get("size", [165, 256]) as Array
	var fw: float = float(fsize[0])
	var fh: float = float(fsize[1])

	# 1. 身体层
	var body_tex: Texture2D = _get_body_texture(_tier_art, frame_name)
	_body_sprite.texture = body_tex
	_body_sprite.pixel_size = px_size
	_body_sprite.flip_h = _facing_left
	_body_sprite.position = Vector3(0.0, (_FOOT_Y_PX - fh * 0.5) * px_size, 0.0)

	# 2. 人类兵种叠 emoji 脸 + 帽子；狗/肌肉狗隐藏脸和帽子
	var has_head: bool = _is_human_tier() and fdata.has("head")
	if not has_head:
		_face_sprite.visible = false
		_hat_sprite.visible = false
		return

	var head_arr: Array = fdata["head"] as Array
	var cx: float = float(head_arr[0])
	var cy: float = float(head_arr[1])
	var r: float = float(head_arr[2])

	# 2a. emoji 脸：表情本体直径 = 2.1 * r -> 整张 emoji_ol 缩放后宽 = 2.1 * r * 292 / 256，中心对准 (cx, cy)
	var face_tex: Texture2D = _get_emoji_texture(eff_face)
	if face_tex != null:
		var face_tex_w: float = maxf(float(face_tex.get_width()), 1.0)
		var face_w_body_px: float = 2.1 * r * (_EMOJI_TOTAL_PX / _EMOJI_BASE_PX)
		var eff_cx: float = (fw - cx) if _facing_left else cx
		_face_sprite.visible = true
		_face_sprite.texture = face_tex
		_face_sprite.pixel_size = (face_w_body_px * px_size) / face_tex_w
		_face_sprite.flip_h = _facing_left
		_face_sprite.position = Vector3(
			(eff_cx - fw * 0.5) * px_size,
			(_FOOT_Y_PX - cy) * px_size,
			0.005
		)
	else:
		_face_sprite.visible = false

	# 2b. 帽子：宽 hw = width_per_r * r，高按比例；左上角 x = cx + x_per_hat_w * hw，底边 y = cy - lift_per_r * r
	var hat_meta: Dictionary = tier_dict.get("hat", {}) as Dictionary
	var hat_tex: Texture2D = _get_hat_texture(_tier_art)
	if hat_tex != null and not hat_meta.is_empty():
		var h_size: Array = hat_meta.get("size", [hat_tex.get_width(), hat_tex.get_height()]) as Array
		var h_tex_w: float = maxf(float(h_size[0]), 1.0)
		var h_tex_h: float = maxf(float(h_size[1]), 1.0)
		var width_per_r: float = float(hat_meta.get("width_per_r", 2.35))
		var lift_per_r: float = float(hat_meta.get("lift_per_r", 0.42))
		var x_per_hat_w: float = float(hat_meta.get("x_per_hat_w", -0.47))

		var hw: float = width_per_r * r
		var hh: float = hw * (h_tex_h / h_tex_w)
		var hat_x0: float = cx + x_per_hat_w * hw
		var hat_cx_right: float = hat_x0 + hw * 0.5
		var hat_cx: float = (fw - hat_cx_right) if _facing_left else hat_cx_right
		var hat_bottom_y: float = cy - lift_per_r * r
		var hat_cy: float = hat_bottom_y - hh * 0.5

		_hat_sprite.visible = true
		_hat_sprite.texture = hat_tex
		_hat_sprite.pixel_size = (hw * px_size) / maxf(float(hat_tex.get_width()), 1.0)
		_hat_sprite.flip_h = _facing_left
		_hat_sprite.position = Vector3(
			(hat_cx - fw * 0.5) * px_size,
			(_FOOT_Y_PX - hat_cy) * px_size,
			0.010
		)
	else:
		_hat_sprite.visible = false


func _apply_modulate(force: bool) -> void:
	if _body_sprite == null:
		return
	var col := Color(1.0, 1.0, 1.0, _opacity)

	var pulse_w: float = 0.5 + 0.5 * sin(_fx_pulse)
	if _windup_telegraph:
		var red_strength: float = 0.35 + 0.45 * pulse_w
		var target_c: Color = Color(1.65, 0.38, 0.38, _opacity)
		if _windup_is_taser and sin(_fx_pulse * 0.5) > 0.35:
			target_c = Color(0.55, 1.15, 1.75, _opacity)
		col = col.lerp(target_c, red_strength)
	elif _dog_red_eyes and not _is_human_tier() and not _is_muscle_dog:
		col = col.lerp(Color(1.35, 0.72, 0.72, _opacity), 0.35)

	if _super_armor:
		var boost: float = 0.25 + 0.85 * pulse_w
		col = Color(col.r + boost, col.g + boost, col.b + boost, _opacity)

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
		_face_sprite.alpha_cut = cut_mode
		_hat_sprite.alpha_cut = cut_mode

	if force or not col.is_equal_approx(_last_modulate):
		_last_modulate = col
		_body_sprite.modulate = col
		_face_sprite.modulate = col
		_hat_sprite.modulate = col


func _process(delta: float) -> void:
	if _body_sprite == null or _anim_pivot == null:
		return

	_sync_billboard_yaw()

	# 1. 推进一次性动作计时器（受击 0.35s / 出手 0.12s -> 收势 0.25s）
	if _hurt_timer > 0.0:
		_hurt_timer = maxf(0.0, _hurt_timer - delta)
	if _attack_phase == 1:
		_attack_timer -= delta
		if _attack_timer <= 0.0:
			_attack_phase = 2
			_attack_timer = _RECOVER_DURATION
	elif _attack_phase == 2:
		_attack_timer -= delta
		if _attack_timer <= 0.0:
			_attack_phase = 0
			_attack_timer = 0.0

	# 2. 推进循环帧动画（跑步 8~14fps / 待机呼吸 0.5s 交替）
	if _base_anim == "run":
		var fps: float = 10.5
		if _move_speed > 0.05:
			fps = clampf(lerpf(8.0, 14.0, clampf((_move_speed - 1.5) / 4.5, 0.0, 1.0)), 8.0, 14.0)
		_run_frame_accum += delta * fps
		if _run_frame_accum >= 1.0:
			var steps: int = int(floorf(_run_frame_accum))
			_run_frame_accum -= float(steps)
			_run_frame_idx = (_run_frame_idx + steps) % 6
	elif _base_anim == "idle":
		_idle_breath_timer += delta
		if _idle_breath_timer >= _IDLE_BREATH_INTERVAL:
			_idle_breath_timer = fmod(_idle_breath_timer, _IDLE_BREATH_INTERVAL)
			_idle_alt = not _idle_alt

	# 3. 轻度颠动 / 倾斜 / 压扁与受击闪色衰减
	var bob_y: float = 0.0
	var target_tilt: float = _extra_tilt_rad
	if _paralyzed:
		_paralyze_time += delta * 42.0
		bob_y = absf(sin(_paralyze_time)) * 0.03
		target_tilt = _extra_tilt_rad + sin(_paralyze_time) * deg_to_rad(10.0)
		_flash_color = Palette.TASER_GLOW
		_flash_alpha = 0.35 + 0.35 * (0.5 + 0.5 * sin(_paralyze_time * 1.4))
	elif _base_anim == "run" and _attack_phase == 0 and _hurt_timer <= 0.0:
		var freq: float = Tuning.PLAYER_RUN_BOB_FREQ * (1.25 if _is_dog else 1.0)
		_bob_phase += delta * freq
		bob_y = absf(sin(_bob_phase)) * (Tuning.PLAYER_RUN_BOB_HEIGHT * 0.45)
		target_tilt = _extra_tilt_rad + sin(_bob_phase) * deg_to_rad(2.2)
	elif _base_anim == "eat":
		_bob_phase += delta * 7.5
		bob_y = absf(sin(_bob_phase)) * 0.025
		target_tilt = _extra_tilt_rad + deg_to_rad(8.0) * (-1.0 if _facing_left else 1.0)
	else:
		_bob_phase += delta * 2.6
		bob_y = sin(_bob_phase) * 0.008

	var recover: float = 1.0 - exp(-Tuning.PLAYER_ANIM_RECOVER_SPEED * delta)
	var target_squash: Vector2 = Vector2.ONE
	if _squashed_flat:
		target_squash = Vector2(1.38, 0.58)
	elif _dog_crouch and not _is_human_tier():
		target_squash = Vector2(1.15, 0.80)
	_squash = _squash.lerp(target_squash, recover)
	_tilt_rad = lerpf(_tilt_rad, target_tilt, recover)
	if not _paralyzed:
		_flash_alpha = maxf(0.0, _flash_alpha - delta * 6.5)

	if _windup_telegraph or _super_armor:
		_fx_pulse += delta * 26.0

	_anim_pivot.position.y = bob_y
	_anim_pivot.rotation.z = -_tilt_rad
	_anim_pivot.scale = Vector3(_squash.x, _squash.y, 1.0)

	# 4. 地面圆影随高度/起伏微调
	if _shadow_mesh != null:
		var base_s: float = float(_appearance_cfg.get("shadow_scale", 1.0))
		if _air_height > 0.02:
			_shadow_mesh.position.y = -_air_height + 0.02
			var air_s: float = clampf(1.0 - _air_height * 0.075, 0.48, 1.0) * base_s
			_shadow_mesh.scale = Vector3(air_s, 1.0, air_s)
		else:
			_shadow_mesh.position.y = 0.016
			var shadow_s: float = clampf(1.0 - bob_y * 1.4, 0.82, 1.04) * base_s
			_shadow_mesh.scale = Vector3(shadow_s, 1.0, shadow_s)

	_apply_visual_layers(false)
	_apply_modulate(false)
