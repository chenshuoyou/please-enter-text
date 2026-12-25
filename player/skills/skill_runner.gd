class_name SkillRunner
extends Node

# 主角主动招式管理器（挂在 Player 下）：
# - 管理 2 个招式槽（0=F 键, 1=C 键）的冷却、释放校验与当前激活招式生命周期
# - 统一放招表现：头顶大号金色黑描边招式名、HUD 头像 fierce、按招式大小震屏、大招 0.1s 顿帧
# - 严格拦截开车/被抓/三选一或替换界面打开/暂停/本局结束期间放招且不进冷却
# - 死亡、重开、切界面、暂停时立即中断当前招式并恢复 Engine.time_scale = 1.0，清理全部特效
# - 打印 [Skill] <id> hit=.. dmg=.. broke=.. cd=.. 日志供无头验收核对

signal skill_cast_started(slot_idx: int, skill_id: String, skill_def: Dictionary)
signal skill_cast_finished(slot_idx: int, skill_id: String, stats: Dictionary)
signal skill_ready(slot_idx: int, skill_id: String)

var _player: Player = null
var _equipped_ids: Array[String] = ["", ""]
var _cooldowns: Array[float] = [0.0, 0.0]
var _cooldown_max: Array[float] = [1.0, 1.0]
var _active_skill: SkillBase = null
var _active_slot_idx: int = -1
var _last_skill_stats: Dictionary = {}
var _was_paused: bool = false


func setup(p_player: Player) -> void:
	_player = p_player
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not RunState.run_finished.is_connected(_on_run_finished):
		RunState.run_finished.connect(_on_run_finished)
	if RunState.build != null:
		if not RunState.build.item_choice_requested.is_connected(_on_choice_opened):
			RunState.build.item_choice_requested.connect(_on_choice_opened)
		if not RunState.build.skills_changed.is_connected(_on_skills_changed):
			RunState.build.skills_changed.connect(_on_skills_changed)
	if is_instance_valid(_player) and not _player.player_caught.is_connected(_on_player_caught):
		_player.player_caught.connect(_on_player_caught)


func _exit_tree() -> void:
	abort_active_skill()
	if RunState.run_finished.is_connected(_on_run_finished):
		RunState.run_finished.disconnect(_on_run_finished)
	if RunState.build != null:
		if RunState.build.item_choice_requested.is_connected(_on_choice_opened):
			RunState.build.item_choice_requested.disconnect(_on_choice_opened)
		if RunState.build.skills_changed.is_connected(_on_skills_changed):
			RunState.build.skills_changed.disconnect(_on_skills_changed)
	if is_instance_valid(_player) and _player.player_caught.is_connected(_on_player_caught):
		_player.player_caught.disconnect(_on_player_caught)


func _get_effective_skill_cd(sid: String) -> float:
	var base_cd: float = maxf(0.5, SkillDefs.get_cooldown(sid))
	if RunState.build != null:
		base_cd *= Tuning.UPT_SKILL_CD[clampi(RunState.build.get_skill_level(sid) - 1, 0, 2)]
	var mult: float = RunState.build.get_skill_cooldown_mult() if RunState.build != null and RunState.build.has_method("get_skill_cooldown_mult") else 1.0
	return maxf(0.5, base_cd * mult)


func _on_skills_changed() -> void:
	if RunState.build == null:
		return
	var slots: Array[String] = RunState.build.get_skill_slots()
	for i: int in range(2):
		var sid: String = slots[i] if i < slots.size() else ""
		var prev_sid: String = _equipped_ids[i]
		if sid.is_empty():
			_equipped_ids[i] = ""
			_cooldowns[i] = 0.0
			_cooldown_max[i] = 1.0
		else:
			var max_cd: float = _get_effective_skill_cd(sid)
			if sid != prev_sid:
				# 换掉招式时，新招式一律从冷却好的状态开始（不论两招冷却时长是否相同）
				_equipped_ids[i] = sid
				_cooldown_max[i] = max_cd
				_cooldowns[i] = 0.0
			else:
				_cooldown_max[i] = max_cd


func _on_player_caught() -> void:
	abort_active_skill()


func _on_run_finished(_summary: Dictionary) -> void:
	abort_active_skill()


func _on_choice_opened(_options: Array, _reason: String) -> void:
	# 兜底：若招式进行中三选一实在无法推迟而强制打开，退还当前招式冷却并安全中断
	var refund_slot: int = _active_slot_idx if is_skill_active() else -1
	abort_active_skill()
	if refund_slot >= 0 and refund_slot < _cooldowns.size():
		_cooldowns[refund_slot] = 0.0


func abort_active_skill() -> void:
	if is_instance_valid(_active_skill):
		var sid: String = _active_skill.skill_id
		_active_skill.abort()
		_active_skill.queue_free()
		_active_skill = null
		_active_slot_idx = -1
		if sid == "dimension_slash":
			FX.force_restore_time_scale()
		if RunState.build != null:
			RunState.build.call_deferred("flush_pending_item_choices")
	elif not is_equal_approx(Engine.time_scale, 1.0) and RunState.run_ended:
		FX.force_restore_time_scale()


func set_skill_cooldown_left(sid: String, sec: float) -> void:
	# 招式分支用：把某招剩余冷却直接改短（不会改长）
	var i: int = _equipped_ids.find(sid)
	if i >= 0 and i < _cooldowns.size():
		_cooldowns[i] = minf(_cooldowns[i], maxf(sec, 0.0))
		if _cooldowns[i] <= 0.0:
			skill_ready.emit(i, sid)


func reset_cooldowns() -> void:
	for i: int in range(_cooldowns.size()):
		_cooldowns[i] = 0.0


func is_skill_active() -> bool:
	return is_instance_valid(_active_skill) and not _active_skill.is_finished()


func get_active_skill_id() -> String:
	return _active_skill.skill_id if is_skill_active() else ""


func is_movement_locked_by_skill() -> bool:
	return is_skill_active() and _active_skill.locks_player_movement()


func get_damage_protection_mult() -> float:
	if not is_skill_active():
		return 1.0
	var mode: int = _active_skill.get_protection_override()
	if mode == Tuning.SKILL_PROTECT_INVULN:
		return 0.0
	if mode == Tuning.SKILL_PROTECT_HALF:
		return 0.5
	return 1.0


func get_cooldown_remaining(slot_idx: int) -> float:
	if slot_idx < 0 or slot_idx >= _cooldowns.size():
		return 0.0
	return _cooldowns[slot_idx]


func get_cooldown_max(slot_idx: int) -> float:
	if slot_idx < 0 or slot_idx >= _cooldown_max.size():
		return 1.0
	return maxf(_cooldown_max[slot_idx], 0.1)


func get_cooldown_ratio(slot_idx: int) -> float:
	var rem: float = get_cooldown_remaining(slot_idx)
	if rem <= 0.0:
		return 0.0
	return clampf(rem / get_cooldown_max(slot_idx), 0.0, 1.0)


func get_last_skill_stats() -> Dictionary:
	return _last_skill_stats.duplicate()


func can_cast_slot(slot_idx: int) -> bool:
	if slot_idx < 0 or slot_idx >= Tuning.SKILL_MAX_SLOTS:
		return false
	if not is_instance_valid(_player) or RunState.build == null:
		return false
	# 第 5 节硬性禁用条件：开车时、被抓时、三选一/替换界面打开时、暂停时、本局结束时
	if RunState.run_ended:
		return false
	if is_inside_tree() and get_tree().paused:
		return false
	if RunState.build.is_item_choice_open() or RunState.build.has_pending_skill_replace():
		return false
	if _player.is_driving() or _player.is_caught() or _player.input_locked:
		return false
	if is_skill_active():
		return false
	var sid: String = RunState.build.get_skill_in_slot(slot_idx)
	if sid.is_empty() or not SkillDefs.is_valid_skill(sid):
		return false
	if _cooldowns[slot_idx] > 0.0:
		return false
	return true


func try_cast_slot(slot_idx: int) -> bool:
	if not can_cast_slot(slot_idx):
		return false
	var sid: String = RunState.build.get_skill_in_slot(slot_idx)
	var sdef: Dictionary = SkillDefs.get_def(sid)
	var inst: SkillBase = SkillDefs.create_skill_instance(sid)
	if inst == null:
		return false

	var cd_val: float = _get_effective_skill_cd(sid)
	_equipped_ids[slot_idx] = sid
	_cooldown_max[slot_idx] = cd_val
	_cooldowns[slot_idx] = cd_val

	inst.name = "ActiveSkill_%s" % sid
	add_child(inst)
	inst.setup(sid, sdef, _player, self)
	_active_skill = inst
	_active_slot_idx = slot_idx

	_play_cast_presentation(sdef)
	RunState.set_last_weapon_name(String(sdef.get("name", sid)))
	skill_cast_started.emit(slot_idx, sid, sdef)

	var aim_pos: Vector3 = _player.get_aim_world_pos()
	var aim_dir: Vector3 = _player.get_aim_dir()
	inst.start(aim_pos, aim_dir)
	if inst.is_finished():
		_complete_active_skill()
	return true


func _play_cast_presentation(sdef: Dictionary) -> void:
	if not is_instance_valid(_player):
		return
	var shout: String = String(sdef.get("shout", ""))
	if not shout.is_empty():
		FX.spawn_popup(_player.global_position + Vector3(0.0, 0.3, 1.5), shout, true, Palette.WEAPON_EVOLVED_GOLD) # 喊招放在脚下方，不挡特效
	var shake: float = float(sdef.get("shake", 0.45))
	if shake > 0.0:
		FX.add_trauma(shake * 0.45)
	if bool(sdef.get("is_ultimate", false)) and String(sdef.get("id", "")) != "dimension_slash":
		FX.trigger_hitstop(Tuning.SKILL_ULT_HITSTOP_SEC)
	if _player._char_sprite != null:
		_player._char_sprite.trigger_flash(sdef.get("color", Palette.WEAPON_EVOLVED_GOLD) as Color, 0.75)


func _complete_active_skill() -> void:
	if not is_instance_valid(_active_skill):
		_active_skill = null
		_active_slot_idx = -1
		return
	var sid: String = _active_skill.skill_id
	var slot_i: int = _active_slot_idx
	var cd_val: float = _cooldown_max[slot_i] if (slot_i >= 0 and slot_i < _cooldown_max.size()) else SkillDefs.get_cooldown(sid)
	var stats: Dictionary = {
		"id": sid,
		"hit": _active_skill.stat_hit,
		"dmg": _active_skill.stat_dmg,
		"broke": _active_skill.stat_broke,
		"cd": cd_val,
	}
	_last_skill_stats = stats
	print("[Skill] %s hit=%d dmg=%d broke=%d cd=%.1f" % [sid, int(stats["hit"]), int(stats["dmg"]), int(stats["broke"]), float(stats["cd"])])
	if _active_skill.level > 1:
		print("[Upt] %s Lv.%d%s hit=%d dmg=%d" % [sid, _active_skill.level, _active_skill.branch, int(stats["hit"]), int(stats["dmg"])])
	_active_skill.queue_free()
	_active_skill = null
	_active_slot_idx = -1
	skill_cast_finished.emit(slot_i, sid, stats)
	if RunState.build != null and RunState.build.has_method("flush_pending_item_choices"):
		RunState.build.flush_pending_item_choices()


func report_delayed_skill_result(sid: String, hit_add: int, dmg_add: int, broke_add: int, cd_val: float) -> void:
	_last_skill_stats = {
		"id": sid,
		"hit": hit_add,
		"dmg": dmg_add,
		"broke": broke_add,
		"cd": cd_val,
	}
	print("[Skill] %s hit=%d dmg=%d broke=%d cd=%.1f" % [sid, hit_add, dmg_add, broke_add, cd_val])


func tick_cooldowns(dt: float) -> void:
	for i: int in range(_cooldowns.size()):
		if _cooldowns[i] > 0.0:
			_cooldowns[i] = maxf(0.0, _cooldowns[i] - dt)
			if _cooldowns[i] <= 0.0:
				var sid: String = RunState.build.get_skill_in_slot(i) if RunState.build != null else ""
				if not sid.is_empty():
					skill_ready.emit(i, sid)


func step_active_for_test(dt: float, unscaled_dt: float = -1.0) -> void:
	if not is_instance_valid(_active_skill):
		return
	var u_dt: float = dt if unscaled_dt < 0.0 else unscaled_dt
	_active_skill.step(dt, u_dt)
	if is_instance_valid(_active_skill) and _active_skill.is_finished():
		_complete_active_skill()


func _process(delta: float) -> void:
	var paused_now: bool = is_inside_tree() and get_tree().paused
	if paused_now:
		if not _was_paused and is_skill_active() and _active_skill.skill_id == "dimension_slash":
			abort_active_skill()
		_was_paused = true
		return
	_was_paused = false

	if RunState.run_ended:
		if is_skill_active():
			abort_active_skill()
		return

	tick_cooldowns(delta)

	if is_instance_valid(_active_skill):
		var unscaled_dt: float = clampf(delta / maxf(Engine.time_scale, 0.01), 0.0, 0.1)
		_active_skill.step(delta, unscaled_dt)
		if is_instance_valid(_active_skill) and _active_skill.is_finished():
			_complete_active_skill()
