class_name SkillAtata
extends SkillBase

# 3. 啊打打打打：
# 瞬移到 8m 内最近警察（或地面 Boss）面前打百裂拳 1.2 秒，满屏小拳头特效（对象池上限 16），飘一串“打打打”；
# 打完转身走开，1 秒后目标飞出受巨额伤害并飘大字“你已经被捕了”。
# 附近没有敌人时对着空气打，打完飘“……”。

var _target: Node3D = null
var _has_target: bool = false
var _targets: Array[Node3D] = [] # 三连逮捕：打过的都在这，最后一起结算
var _done_ids: Dictionary = {}
var _flurry_sec: float = 1.2
var _punch_dir: Vector3 = Vector3(0.0, 0.0, -1.0)
var _elapsed: float = 0.0
var _phase: int = 0 # 0=百裂拳 1.2s, 1=转身走开等待 1.0s 延迟引爆
var _popup_timer: float = 0.0
var _tick_timer: float = 0.0
var _fist_pool: Array[MeshInstance3D] = []
var _fist_cursor: int = 0
var _fist_age: Array[float] = []
var _fist_from: Array[Vector3] = []
var _fist_acc: float = 0.0
var _walk_away_dir: Vector3 = Vector3(0.0, 0.0, 1.0)


func locks_player_movement() -> bool:
	return _phase == 0


func start(_aim_pos: Vector3, aim_dir: Vector3) -> void:
	if not is_instance_valid(player):
		finish()
		return
	_punch_dir = get_flat_dir(Vector3.ZERO, aim_dir)
	_flurry_sec = Tuning.SKILL_ATATA_DURATION
	_target = find_nearest_enemy(player.global_position, area(Tuning.SKILL_ATATA_RANGE), true)
	_has_target = is_instance_valid(_target)

	var parent: Node3D = get_vfx_parent()
	if parent != null:
		_build_fist_pool(parent)

	if _has_target:
		_blink_to_target()
	else:
		player.set_facing_from_dir(_punch_dir)
		SFX.play("whoosh", 0.0, 1.2)


func _blink_to_target() -> void:
	_targets.append(_target)
	_done_ids[_target.get_instance_id()] = true
	if is_instance_valid(_target):
		# 原地留残影后瞬移至目标面前 1.25m
		if player._char_sprite != null:
			var g_tex: ImageTexture = player._char_sprite.capture_ghost_texture()
			if g_tex != null:
				FX.spawn_dash_ghost(player._char_sprite.get_sprite_world_position(), g_tex, player._char_sprite.get_sprite_pixel_size(), HeroFx.cols()[0], 0.6, 0.35, 1.4)
		var to_t: Vector3 = get_flat_dir(player.global_position, _target.global_position, _punch_dir)
		_punch_dir = to_t
		var stand_pos: Vector3 = FX.keep_in(_target.global_position - to_t * 1.25)
		stand_pos.y = FX.sample_ground_y(stand_pos, player.global_position.y)
		player.global_position = stand_pos
		player.set_facing_from_dir(to_t)
		if _target is Police:
			(_target as Police).apply_meme_stun(_stun_until_blast(), "", Color.WHITE)
		SFX.play("dash_whoosh", 0.5, 1.35)
		FX.add_camera_push(to_t, 0.25)


func _stun_until_blast() -> float:
	# 连打多人时，先挨打的要一直定到最后一起飞出去
	if branch == "a":
		return Tuning.SKILL_ATATA_DURATION + Tuning.UPT_ATATA_CHAIN_SEC * float(Tuning.UPT_ATATA_CHAIN) + Tuning.SKILL_ATATA_DELAY
	return Tuning.SKILL_ATATA_DURATION + 0.4


func _build_fist_pool(parent: Node3D) -> void:
	_flames = HeroFx.Flames.make(parent, 60)
	_flames.hold = self
	for i: int in range(mini(Tuning.SKILL_VFX_MAX_FISTS, 9)):
		var mi: MeshInstance3D = HeroFx.body(parent, "fist")
		HeroFx.param(mi, "tail_from", 0.30)
		HeroFx.param(mi, "tail_to", 0.78)
		mi.name = "AtataFist_%d" % i
		mi.visible = false
		track_vfx(mi)
		_fist_pool.append(mi)
		_fist_age.append(1.0)
		_fist_from.append(Vector3.ZERO)


const _FIST_LIFE := 0.16
var _flames: HeroFx.Flames = null


func step(delta: float, _unscaled_dt: float) -> void:
	if not is_instance_valid(player):
		finish()
		return
	_elapsed += delta

	if _phase == 0:
		_popup_timer += delta
		_tick_timer += delta
		_animate_fists(delta)

		if _popup_timer >= 0.22:
			_popup_timer -= 0.22
			var center: Vector3 = _get_flurry_center()
			FX.spawn_popup(center + Vector3(randf_range(-0.6, 0.6), randf_range(1.1, 1.7), randf_range(-0.4, 0.4)), "打打打", false, Color(1.0, 0.82, 0.26))
			SFX.play("police_hit" if _has_target else "whoosh", -3.0, randf_range(1.15, 1.55))

		if _has_target and _tick_timer >= 0.20:
			_tick_timer -= 0.20
			_apply_flurry_chip()

		if _elapsed >= _flurry_sec:
			if branch == "a" and _has_target and _targets.size() < Tuning.UPT_ATATA_CHAIN:
				var nxt: Node3D = find_next_enemy(player.global_position, area(Tuning.SKILL_ATATA_RANGE), _done_ids)
				if nxt != null:
					_target = nxt
					_elapsed = 0.0
					_flurry_sec = Tuning.UPT_ATATA_CHAIN_SEC
					_blink_to_target()
					return
			_enter_walk_away_phase()
		return

	# Phase 1: 转身潇洒走开，等待 1.0 秒后引爆“你已经被捕了”
	var delay_elapsed: float = _elapsed - _flurry_sec
	if delay_elapsed <= 0.45:
		player.velocity = Vector3(_walk_away_dir.x * 3.8, 0.0, _walk_away_dir.z * 3.8)
		player.move_and_slide()
		player.set_facing_from_dir(_walk_away_dir)

	if delay_elapsed >= Tuning.SKILL_ATATA_DELAY:
		for t_n: Variant in _targets:
			if is_instance_valid(t_n):
				_target = t_n as Node3D
				_execute_delayed_arrest()
		cleanup_owned_vfx()
		finish()


func _get_flurry_center() -> Vector3:
	if _has_target and is_instance_valid(_target):
		return _target.global_position
	return player.global_position + _punch_dir * 1.45


func _animate_fists(delta: float) -> void:
	# 拳头从身前一片地方冲向目标，像下雨一样
	if _fist_pool.is_empty():
		return
	var center: Vector3 = _get_flurry_center()
	var side := Vector3(-_punch_dir.z, 0.0, _punch_dir.x)
	_fist_acc += delta * 26.0
	while _fist_acc >= 1.0:
		_fist_acc -= 1.0
		var k: int = _fist_cursor % _fist_pool.size()
		_fist_cursor += 1
		_fist_age[k] = 0.0
		# 左右开弓：一边一拳，越打越往外散
		var hand: float = 1.0 if _fist_cursor % 2 == 0 else -1.0
		_fist_from[k] = side * hand * randf_range(0.35, 1.35) + Vector3(0.0, randf_range(0.5, 1.7), 0.0) - _punch_dir * 0.55 # 从主角身前打出去，别盖住人
	for i: int in range(_fist_pool.size()):
		_fist_age[i] += delta
		var fist: MeshInstance3D = _fist_pool[i]
		if not is_instance_valid(fist):
			continue
		var t: float = _fist_age[i] / _FIST_LIFE
		fist.visible = t < 1.0
		if t < 1.0:
			var go: float = 1.0 - pow(1.0 - t, 2.2)
			var at: Vector3 = center + _fist_from[i].lerp(Vector3(0.0, 0.9, 0.0) + _punch_dir * 0.8 + side * _fist_from[i].dot(side) * 0.75, go)
			var sc: float = lerpf(1.3, 2.5, go)
			fist.global_transform = Transform3D(HeroFx.facing(center + Vector3(0.0, 1.0, 0.0) - center - _fist_from[i], 0.3 * signf(_fist_from[i].dot(side))).scaled_local(Vector3.ONE * sc), at)
			if is_instance_valid(_flames) and randf() < delta * 34.0: # 每只拳头后面都甩着火
				_flames.add(at - fist.global_basis.z.normalized() * -0.5 * sc * 0.6, Vector3.UP * 1.6 - _punch_dir * 2.0, sc * 0.44, 0.24)
			HeroFx.param(fist, "dissolve", clampf((t - 0.65) / 0.35, 0.0, 0.9))
			HeroFx.param(fist, "hot", clampf(1.0 - absf(t - 0.6) * 6.0, 0.0, 0.7))


func _apply_flurry_chip() -> void:
	if not is_instance_valid(_target):
		return
	var chip_dmg: int = Tuning.SKILL_ATATA_TICK_DAMAGE
	FX.spawn_sparks(_target.global_position + Vector3(0.0, 1.0, 0.0), _punch_dir, 3, HeroFx.cols()[0])
	FX.spawn_p5_hit(_target.global_position + Vector3(0.0, 1.0, 0.0) + _punch_dir * 0.3, false, false)
	if _target is Police:
		var cop: Police = _target as Police
		if not cop.is_dead() and cop.hp > chip_dmg + 1:
			hit_police(cop, _punch_dir, chip_dmg, 0.0, 0.5, 0, false, "", Color.TRANSPARENT, "", true)
	else:
		# 对 Boss 正常累计微弱刮伤，保留爆发演出
		if _target.get("hp") != null and int(_target.get("hp")) > chip_dmg + 1:
			hit_single_boss(_target, _punch_dir, chip_dmg, "百裂拳", 0, false, 1.0)


func _enter_walk_away_phase() -> void:
	for fist: MeshInstance3D in _fist_pool:
		if is_instance_valid(fist):
			fist.visible = false

	if not _has_target:
		# 附近没敌人：对着空气打完，飘“……”
		FX.spawn_popup(player.global_position + Vector3(0.0, 2.25, 0.0), "……", true, Palette.UI_TEXT)
		cleanup_owned_vfx()
		finish()
		return

	_phase = 1
	_walk_away_dir = -_punch_dir
	player.set_facing_from_dir(_walk_away_dir)
	SFX.play("whoosh", -2.0, 0.78)


func _execute_delayed_arrest() -> void:
	if not _has_target or not is_instance_valid(_target):
		return
	var dmg: int = scaled_damage(Tuning.SKILL_ATATA_DAMAGE)
	var t_pos: Vector3 = _target.global_position
	FX.spawn_popup(t_pos + Vector3(0.0, 2.35, 0.0), "你已经被捕了", true, Color(1.0, 0.24, 0.22))
	SFX.play("bomb_explode", 1.2)
	SFX.play("sledge_slam", 1.4)
	FX.add_trauma(Tuning.SKILL_ATATA_SHAKE)
	FX.trigger_hitstop(0.08)
	FX.spawn_p5_hit(t_pos + Vector3(0.0, 1.1, 0.0), true, false, _punch_dir)
	var parent: Node3D = get_vfx_parent()
	if parent != null:
		HeroFx.strike(parent, "fist", t_pos + Vector3(0.0, 1.7, 0.0), _punch_dir, 6.0, 4.5)
		HeroFx.shock(parent, t_pos, 3.4, 0.5, 2.0)
		HeroFx.blaze(parent, t_pos + Vector3.UP * 0.6, 12, 2.2, 1.8, 0.42)
		HeroFx.needles(parent, t_pos + Vector3(0.0, 1.0, 0.0), 12, 0.6, 4.6, 0.40, 0.30, true, _punch_dir, 0.75)
	FX.spawn_sparks(t_pos + Vector3(0.0, 1.0, 0.0), _punch_dir, 18, HeroFx.cols()[0])

	if _target is Police:
		var cop: Police = _target as Police
		if not cop.is_dead():
			hit_police(cop, _punch_dir, dmg, Tuning.SKILL_ATATA_LAUNCH_DIST, 2.5, 0, false, "", Color.TRANSPARENT, "police_hit", true)
		if branch == "b" and (not is_instance_valid(cop) or cop.is_dead()):
			FX.spawn_popup(t_pos + Vector3(0.0, 3.1, 0.0), "下一个！", true, Palette.WEAPON_EVOLVED_GOLD)
			runner.set_skill_cooldown_left(skill_id, 0.0)
	else:
		hit_single_boss(_target, _punch_dir, dmg, "你已经被捕了", 0, false, 1.0)
		if branch == "b":
			runner.set_skill_cooldown_left(skill_id, SkillDefs.get_cooldown_at(skill_id, level) * Tuning.UPT_ATATA_BOSS_REFUND)
