class_name SkillKick
extends SkillBase

# 2. 佛山无影脚：
# 原地连踢 2 秒，每 0.1 秒在玩家周围刷一个玩家当前帧的半透明残影（有上限池），
# 半径 3m 内警察每 0.2 秒受一次伤并被踢退，最后一脚将所有人踢飞 6m

var _elapsed: float = 0.0
var _ghost_timer: float = 0.0
var _tick_timer: float = 0.0
var _ghosts_spawned: int = 0
var _kick_angle: float = 0.0
var _spin_holder: Node3D = null
var _arcs: Array[SlashArc] = []
var _swipes: int = 0
var _aerial_mode: bool = false
var _aerial_heli: PoliceHelicopter = null
var _ground_y_backup: float = 0.0


func locks_player_movement() -> bool:
	return branch != "a" # 边走边踢时不锁移动


func start(_aim_pos: Vector3, _aim_dir: Vector3) -> void:
	if not is_instance_valid(player):
		finish()
		return
	_ground_y_backup = FX.sample_ground_y(player.global_position, player.global_position.y)
	var near_heli: PoliceHelicopter = find_nearest_helicopter(player.global_position, Tuning.SKILL_KICK_RADIUS + 3.2)
	if near_heli != null:
		_aerial_mode = true
		_aerial_heli = near_heli
		player.global_position.y = maxf(_ground_y_backup + 2.5, near_heli.global_position.y - 0.65)
	var parent: Node3D = get_vfx_parent()
	if parent != null:
		_build_arcs(parent)
	SFX.play("dash_whoosh", 0.5, 1.25)
	_spawn_afterimage()
	_do_kick_tick(false)


func _restore_ground_pos() -> void:
	if _aerial_mode and is_instance_valid(player):
		player.global_position.y = FX.sample_ground_y(player.global_position, _ground_y_backup)
		_aerial_mode = false


func abort() -> void:
	_restore_ground_pos()
	super.abort()


func _build_arcs(parent: Node3D) -> void:
	# 高低两道腿风，一前一后地转
	_spin_holder = Node3D.new()
	parent.add_child(_spin_holder)
	track_vfx(_spin_holder)
	for i: int in range(2):
		var h := Node3D.new()
		h.position.y = 0.62 * float(i) - 0.25
		_spin_holder.add_child(h)
		var a := SlashArc.new()
		h.add_child(a)
		a.palette = "storm" if i == 0 else "fire" # 一道风一道火
		_arcs.append(a)


func _animate_kicks(_delta: float) -> void:
	if not is_instance_valid(_spin_holder):
		return
	var radius: float = area(Tuning.SKILL_KICK_RADIUS)
	_spin_holder.global_position = player.global_position
	for i: int in range(_arcs.size()):
		var turn: float = _elapsed / 0.34 + 0.5 * float(i)
		_arcs[i].update_arc("slash_heavy", fposmod(turn, 1.0), radius * (1.06 - 0.16 * float(i)), -(_elapsed * 11.0 + PI * float(i)), 1.0 if i == 0 else -1.0, false, "katana" if i == 1 else "bat")


func step(delta: float, _unscaled_dt: float) -> void:
	if not is_instance_valid(player):
		finish()
		return
	_elapsed += delta
	_ghost_timer += delta
	_tick_timer += delta

	_animate_kicks(delta)
	if branch == "b" and _elapsed < Tuning.SKILL_KICK_DURATION:
		pull_police(player.global_position, Tuning.UPT_KICK_PULL_RANGE, Tuning.UPT_KICK_PULL_SPEED * delta)

	while _ghost_timer >= Tuning.SKILL_KICK_GHOST_INTERVAL:
		_ghost_timer -= Tuning.SKILL_KICK_GHOST_INTERVAL
		_spawn_afterimage()

	while _tick_timer >= Tuning.SKILL_KICK_TICK_INTERVAL and _elapsed < Tuning.SKILL_KICK_DURATION:
		_tick_timer -= Tuning.SKILL_KICK_TICK_INTERVAL
		_do_kick_tick(false)

	if _aerial_mode and is_instance_valid(_aerial_heli) and not _aerial_heli.is_destroyed():
		var target_y: float = maxf(_ground_y_backup + 2.5, _aerial_heli.global_position.y - 0.65)
		player.global_position.y = lerpf(player.global_position.y, target_y, clampf(delta * 10.0, 0.0, 1.0))

	if _elapsed >= Tuning.SKILL_KICK_DURATION:
		_do_kick_tick(true)
		_restore_ground_pos()
		cleanup_owned_vfx()
		finish()


func _spawn_afterimage() -> void:
	if not is_instance_valid(player):
		return
	_kick_angle += 1.35
	var ang: float = _kick_angle + randf_range(-0.35, 0.35)
	var dist: float = randf_range(0.55, 1.35)
	var off := Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
	if player._char_sprite != null and _ghosts_spawned < Tuning.SKILL_VFX_MAX_GHOSTS:
		var g_tex: ImageTexture = player._char_sprite.capture_ghost_texture()
		if g_tex != null:
			_ghosts_spawned += 1
			FX.spawn_dash_ghost(
				player._char_sprite.get_sprite_world_position() + off,
				g_tex,
				player._char_sprite.get_sprite_pixel_size(),
				HeroFx.cols("storm")[0],
				0.42,
				0.34,
				1.35
			)
	_swipes += 1
	if _swipes % 2 == 0: # 踢出去的脚风
		HeroFx.needles(get_vfx_parent(), player.global_position + Vector3(0.0, randf_range(0.6, 1.3), 0.0), 4, 0.7, area(Tuning.SKILL_KICK_RADIUS) * 1.15, 0.30, 0.17, true, Vector3(cos(ang), 0.0, sin(ang)), 0.16, "storm", 0.1)


func _do_kick_tick(is_final: bool) -> void:
	if not is_instance_valid(player):
		return
	var origin: Vector3 = player.global_position
	var radius: float = area(Tuning.SKILL_KICK_RADIUS) + (0.6 if is_final else 0.0)
	var dmg: int = scaled_damage(Tuning.SKILL_KICK_FINAL_DAMAGE if is_final else Tuning.SKILL_KICK_TICK_DAMAGE)
	var kb: float = Tuning.SKILL_KICK_FINAL_KNOCKBACK if is_final else (0.0 if branch == "b" else Tuning.SKILL_KICK_TICK_KNOCKBACK)
	var stun_s: float = 1.6 if is_final else 0.35

	var tree: SceneTree = get_tree()
	if tree != null:
		for p_v: Variant in tree.get_nodes_in_group(&"police").duplicate():
			if not is_instance_valid(p_v) or not (p_v is Police) or (p_v as Node).is_queued_for_deletion():
				continue
			var cop: Police = p_v as Police
			if cop.is_dead():
				continue
			if Vector2(cop.global_position.x - origin.x, cop.global_position.z - origin.z).length() <= radius:
				var out_d: Vector3 = get_flat_dir(origin, cop.global_position)
				hit_police(cop, out_d, dmg, kb, stun_s, 0, false, "无影飞踢!" if is_final else "", Palette.EXPLOSION_FIRE, "police_hit", true)

	# 地面 Boss 与腾空踢时的空中直升机均可受连踢伤害
	hit_all_bosses_in_radius(origin, radius + (1.0 if _aerial_mode else 0.0), dmg, "无影脚", 0, false, true, 1.0)
	if is_final:
		hit_breakables_and_walls_in_radius(origin, radius, dmg, maxi(4, dmg / 2), 3.6, false)
		SFX.play("sledge_slam", 1.2, 1.15)
		FX.add_trauma(Tuning.SKILL_KICK_SHAKE)
		HeroFx.shock(get_vfx_parent(), origin, radius * 1.3, 0.5, 1.8, "storm")
		HeroFx.needles(get_vfx_parent(), origin + Vector3.UP * 0.9, 14, 0.8, radius * 1.6, 0.34, 0.28)
		HeroFx.blaze(get_vfx_parent(), origin + Vector3.UP * 0.2, 10, radius * 0.9, 1.5, 0.40)
		HeroFx.rubble(get_vfx_parent(), origin, radius * 0.9, 0.8, false)
		FX.spawn_sparks(origin + Vector3(0.0, 0.9, 0.0), Vector3.UP, 26, Palette.EXPLOSION_FIRE)
	else:
		hit_breakables_and_walls_in_radius(origin, radius * 0.85, maxi(2, dmg / 2), 2, 1.6, false)
		SFX.play("whoosh", -3.0, randf_range(1.1, 1.45))
		FX.spawn_sparks(origin + Vector3(0.0, 0.8, 0.0), Vector3.UP, 6, Palette.SPARK)
