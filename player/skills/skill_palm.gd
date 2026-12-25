class_name SkillPalm
extends SkillBase

# 1. 从天而降的掌法：
# 鼠标处（最远 10m）出现巨掌影子，0.8 秒后低模金色巨掌从天拍下，
# 半径 4m 高伤 + 击晕 2s + 压碎墙板与家具 + 叠加 3 层裂痕 + 地上留 20s 掌印贴花

static var _palm_tex_cache: ImageTexture = null

var _target_pos: Vector3 = Vector3.ZERO
var _elapsed: float = 0.0
var _impacted: bool = false
var _palm_idx: int = 0
var _delay: float = 0.8
var _shadow_node: MeshInstance3D = null
var _palm: MeshInstance3D = null
var _yaw: float = 0.0


func start(aim_pos: Vector3, aim_dir: Vector3) -> void:
	if not is_instance_valid(player):
		finish()
		return
	_delay = Tuning.SKILL_PALM_DELAY
	_begin_palm(aim_pos, aim_dir)


func _begin_palm(aim_pos: Vector3, aim_dir: Vector3) -> void:
	var offset := Vector3(aim_pos.x - player.global_position.x, 0.0, aim_pos.z - player.global_position.z)
	if offset.length_squared() < 0.01:
		offset = aim_dir * 4.0
	if offset.length() > Tuning.SKILL_PALM_MAX_RANGE:
		offset = offset.normalized() * Tuning.SKILL_PALM_MAX_RANGE
	var raw_pos: Vector3 = player.global_position + offset
	var gy: float = FX.sample_ground_y(raw_pos, player.global_position.y)
	_target_pos = Vector3(raw_pos.x, gy, raw_pos.z)

	var parent: Node3D = get_vfx_parent()
	if parent != null:
		_build_shadow_and_palm(parent)
	SFX.play("enemy_windup", 1.2, 0.42)


func _build_shadow_and_palm(parent: Node3D) -> void:
	var r: float = area(Tuning.SKILL_PALM_RADIUS)
	_shadow_node = HeroFx.spot(parent, _target_pos, r, "gold")
	track_vfx(_shadow_node)
	_palm = HeroFx.body(parent, "palm")
	HeroFx.param(_palm, "tail_from", 0.72)
	HeroFx.param(_palm, "tail_to", 1.40)
	track_vfx(_palm)
	HeroFx.Flames.make(parent, 70).follow(_palm, "palm", 120.0, 0.36, 0.34, 0.28)
	_yaw = randf_range(-0.16, 0.16)
	_pose_palm(0.0)
	HeroFx.needles(parent, _target_pos + Vector3.UP * 5.6, 12, 0.6, r * 1.3, 0.22, _delay * 0.6, false, Vector3.ZERO, 0.6, "gold")


## t：0 刚出现 → 1 拍到地
func _pose_palm(t: float) -> void:
	if not is_instance_valid(_palm):
		return
	var size: float = area(Tuning.SKILL_PALM_RADIUS) * 1.72
	var up: float = clampf(t / 0.62, 0.0, 1.0) # 前六成：显形、往后扬
	var hit: float = pow(clampf((t - 0.62) / 0.38, 0.0, 1.0), 2.4) # 后四成：猛拍
	var tilt: float = lerpf(lerpf(0.25, 0.80, up), -0.10, hit)
	var y: float = lerpf(lerpf(5.0, 6.4, up), 0.10 * size, hit)
	var b := Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, tilt)
	var sc: float = size * lerpf(0.55, 0.86, up) if hit <= 0.0 else size * lerpf(0.86, 1.0, hit)
	HeroFx.param(_palm, "curl", lerpf(lerpf(0.5, -0.75, up), 0.25, hit)) # 先张开绷紧，拍下去抓地
	var st: float = sin(hit * PI) * 0.30 # 下拍途中竖着拉长
	_palm.global_transform = Transform3D(b.scaled_local(Vector3(sc * (1.0 - st * 0.35), sc * (1.0 + st), sc * (1.0 + st * 0.35))), _target_pos + Vector3(0.0, y, 0.0) + b * Vector3(0.0, 0.0, 0.12 * sc))
	HeroFx.param(_palm, "dissolve", 1.0 - clampf(up * 1.8, 0.0, 1.0))
	HeroFx.param(_palm, "hot", 0.0)


func step(delta: float, _unscaled_dt: float) -> void:
	_elapsed += delta
	var delay: float = maxf(_delay, 0.1)

	if not _impacted:
		var t: float = clampf(_elapsed / delay, 0.0, 1.0)
		if is_instance_valid(_shadow_node):
			_shadow_node.scale = Vector3.ONE * area(Tuning.SKILL_PALM_RADIUS) * lerpf(0.55, 1.0, minf(t * 1.6, 1.0))
			HeroFx.param(_shadow_node, "progress", minf(t * 2.0, 1.0))
		_pose_palm(t)
		if _elapsed >= delay:
			_execute_impact()
		return

	# 拍地后手掌缓慢淡出（0.40s）
	var post_t: float = (_elapsed - delay) / 0.40
	if is_instance_valid(_palm):
		HeroFx.param(_palm, "hot", clampf(1.0 - post_t * 6.0, 0.0, 1.0) * 0.45)
		var sq: float = exp(-post_t * 7.0) * cos(post_t * 16.0) # 拍扁再弹回
		_palm.scale = Vector3(1.0 + 0.10 * sq, 1.0 - 0.45 * maxf(sq, -0.3), 1.0 + 0.10 * sq) * area(Tuning.SKILL_PALM_RADIUS) * 1.72
		HeroFx.param(_palm, "dissolve", clampf(post_t * 1.6 - 0.15, 0.0, 1.0))
	if branch == "a" and _palm_idx < Tuning.UPT_PALM_CHAIN - 1 and post_t >= 0.4 and is_instance_valid(player):
		# 连环掌：下一掌跟着鼠标走
		cleanup_owned_vfx()
		_palm_idx += 1
		_elapsed = 0.0
		_impacted = false
		_delay = Tuning.UPT_PALM_CHAIN_DELAY
		_begin_palm(player.get_aim_world_pos(), player.get_aim_dir())
		return
	if post_t >= 1.0:
		cleanup_owned_vfx()
		finish()


func _execute_impact() -> void:
	_impacted = true
	if is_instance_valid(_shadow_node):
		_shadow_node.visible = false
	_pose_palm(1.0)

	var r: float = area(Tuning.SKILL_PALM_RADIUS)
	var dmg: int = scaled_damage(roundi(float(Tuning.SKILL_PALM_DAMAGE) * (Tuning.UPT_PALM_CHAIN_DMG if _palm_idx > 0 else 1.0)))
	if branch == "b":
		spawn_linger("burn", _target_pos, {"radius": r * 0.95, "life": Tuning.UPT_PALM_BURN_SEC})
	var cracks: int = Tuning.SKILL_CRACK_STACKS

	# 1. 警察：高伤 + 击晕 2 秒 + 3 层裂痕
	var tree: SceneTree = get_tree()
	if tree != null:
		for p_v: Variant in tree.get_nodes_in_group(&"police").duplicate():
			if not is_instance_valid(p_v) or not (p_v is Police) or (p_v as Node).is_queued_for_deletion():
				continue
			var cop: Police = p_v as Police
			if cop.is_dead():
				continue
			if Vector2(cop.global_position.x - _target_pos.x, cop.global_position.z - _target_pos.z).length() <= r + 0.4:
				var out_d: Vector3 = get_flat_dir(_target_pos, cop.global_position)
				hit_police(cop, out_d, dmg, 4.5, Tuning.SKILL_PALM_STUN, cracks, false, "", Color.TRANSPARENT, "sledge_slam", true)

	# 2. 全部 Boss（巨掌从天而降，可打中空中直升机！）+ 3 层裂痕
	hit_all_bosses_in_radius(_target_pos, r, dmg, "如来神掌", cracks, false, true, 1.0)

	# 3. 墙板和家具直接压碎
	hit_breakables_and_walls_in_radius(_target_pos, r, dmg, dmg, 4.2, true)

	# 4. 地面掌印贴花持续 20 秒（独立节点，不随招式结束被清理）
	var parent: Node3D = get_vfx_parent()
	if parent != null:
		var size: float = r * 1.72
		HeroFx.crack(parent, _target_pos, r * 1.05, Tuning.SKILL_PALM_CRATER_SEC)
		HeroFx.decal(parent, _target_pos + Vector3(0.0, 0.0, 0.0), HeroFx.PALM_PRINT, size * 1.14, HeroFx.cols()[0], Tuning.SKILL_PALM_CRATER_SEC, 0.75, 0.035, _yaw)
	# 5. 视听冲击
	SFX.play("building_collapse", 1.2)
	SFX.play("sledge_slam", 1.6)
	FX.add_trauma(Tuning.SKILL_PALM_SHAKE)
	FX.trigger_hitstop(Tuning.SKILL_ULT_HITSTOP_SEC)
	HeroFx.shock(parent, _target_pos, r * 1.4, 0.55, 2.6)
	HeroFx.blaze(parent, _target_pos + Vector3.UP * 0.2, 14, r * 0.9, r * 0.55, 0.5)
	HeroFx.rubble(parent, _target_pos, r * 0.98, 1.5)
	HeroFx.needles(parent, _target_pos + Vector3.UP * 0.4, 14, r * 0.7, r * 1.75, 0.34, 0.30, true, Vector3.ZERO, 0.6, "gold")
	if parent != null:
		ArcanaFX.flash_light(parent, _target_pos + Vector3(0.0, 2.0, 0.0), HeroFx.cols()[1], 6.0, r * 3.0, 0.3)
	FX.spawn_dust(_target_pos + Vector3(0.0, 0.3, 0.0), Vector3.UP, 32, Palette.WALL_BRICK_DUST, Vector3(r * 0.65, 0.45, r * 0.65))
	FX.spawn_sparks(_target_pos + Vector3(0.0, 0.6, 0.0), Vector3.UP, 18, HeroFx.cols()[0])
	RunState.emit_noise(160.0, _target_pos)
