class_name BuildingLifecycle
extends Node

# 建筑生命周期管理器（M4-2 楼塌、瓦砾堆、重建加固、施工工人与建筑守卫）：
# - 追踪每栋楼的承重件（外墙墙板、门窗横梁、转角承重柱）破坏比例
# - 超过 55% 触发倒塌流程：1.2s 预警 -> ~1.0s 屋顶/外墙砸落 + 烟尘 + 慢镜头 -> 瓦砾堆 + 强拆成功盖章
# - 倒塌或承重受损 > 30% 后进入重建等待（60s，--fast-rebuild 为 12s），施工队到场搭脚手架、起墙、盖顶（40s / 8s）
# - 施工工人全被打倒会中断施工，重新等待 60s 后新施工队到场继续未完工程
# - 重建完成后加固等级 +1（最高 Lv.3），墙体升级为混凝土、家具估价 ×1.5/级、外墙挂加固牌子并派驻建筑守卫

signal building_collapse_warning(building_id: String, building_name: String, center_pos: Vector3)
signal building_collapse_impact(building_id: String, building_name: String, info: Dictionary)
signal building_collapsed(info: Dictionary)
signal building_rebuild_started(building_id: String, building_name: String, center_pos: Vector3)
signal building_rebuild_paused(building_id: String, building_name: String)
signal building_rebuilt(building_id: String, building_name: String, reinforce_level: int, guard_count: int)
signal pillar_damaged(building_id: String, panel: WallPanel, remaining_hp: int)

enum State {
	INTACT,
	WARNING,
	COLLAPSING,
	RUBBLE_WAIT,
	DAMAGED_WAIT,
	REBUILDING,
	REBUILD_PAUSED,
}

const _WorkerScript = preload("res://world/construction_worker.gd")

var _fast_rebuild: bool = false
var _fast_mult: float = 1.0
var _player: Node3D = null
var _visuals_layer: Node3D = null
var _workers_layer: Node3D = null
var _cutaway_walls: CutawayWalls = null
var _rebuild_callback: Callable = Callable() # func(building_id: String, next_reinforce_level: int) -> Dictionary { "b_rec", "guard_count" }
var _nav_rebake_callback: Callable = Callable() # func(chunk_idx: int) -> void

var _entries: Dictionary = {} # building_id -> Dictionary
var _entry_order: Array[String] = []
var _news_screens_by_building: Dictionary = {} # building_id -> Node3D (NewsScreen)


func setup(
	player: Node3D,
	visuals_layer: Node3D,
	workers_layer: Node3D,
	cutaway_walls: CutawayWalls,
	rebuild_callback: Callable,
	nav_rebake_callback: Callable,
	fast_rebuild: bool = false
) -> void:
	_player = player
	_visuals_layer = visuals_layer
	_workers_layer = workers_layer
	_cutaway_walls = cutaway_walls
	_rebuild_callback = rebuild_callback
	_nav_rebake_callback = nav_rebake_callback
	_fast_rebuild = fast_rebuild
	_fast_mult = Tuning.REBUILD_FAST_MULT if _fast_rebuild else 1.0


func register_building(b_rec: Dictionary) -> void:
	var b_id: String = String(b_rec.get("id", ""))
	if b_id.is_empty():
		return
	var lb_total: int = maxi(1, int(b_rec.get("load_bearing_total", 1)))
	var wb: Rect2 = b_rec["world_bounds"] as Rect2
	var w_off: Vector3 = b_rec.get("world_offset", Vector3.ZERO) as Vector3
	var center := Vector3(wb.position.x + wb.size.x * 0.5, w_off.y, wb.position.y + wb.size.y * 0.5)

	var entry: Dictionary = {
		"id": b_id,
		"name": String(b_rec.get("name", b_id)),
		"template": String(b_rec.get("template", "")),
		"chunk_idx": int(b_rec.get("chunk_idx", 0)),
		"b_rec": b_rec,
		"world_bounds": wb,
		"world_offset": w_off,
		"center": center,
		"state": State.INTACT,
		"reinforce_level": int(b_rec.get("reinforce_level", 0)),
		"collapse_count": 0,
		"load_bearing_total": lb_total,
		"load_bearing_broken": 0,
		"state_timer": 0.0,
		"rebuild_progress": 0.0,
		"warning_dust_cd": 0.0,
		"hammer_fx_cd": 0.0,
		"rubble_root": null,
		"construction_root": null,
		"scaffold_layers": [],
		"rising_walls_root": null,
		"rising_roof_root": null,
		"roof_target_y": w_off.y + Tuning.WALL_HEIGHT + 0.20,
		"workers": [],
		"pending_collapse_info": {},
	}
	_entries[b_id] = entry
	if not _entry_order.has(b_id):
		_entry_order.append(b_id)


func bind_news_screen(building_id: String, screen_node: Node3D) -> void:
	if not building_id.is_empty() and is_instance_valid(screen_node):
		_news_screens_by_building[building_id] = screen_node


func on_panel_damaged(panel: WallPanel, remaining_hp: int, is_pillar: bool) -> void:
	if not is_instance_valid(panel):
		return
	if is_pillar:
		pillar_damaged.emit(panel.building_id, panel, remaining_hp)


func on_panel_broken(panel: WallPanel) -> void:
	if not is_instance_valid(panel):
		return
	var b_id: String = panel.building_id
	if not _entries.has(b_id):
		return
	var entry: Dictionary = _entries[b_id] as Dictionary
	var st: int = int(entry["state"])
	if st != State.INTACT and st != State.DAMAGED_WAIT:
		return
	if not panel.is_load_bearing:
		return

	entry["load_bearing_broken"] = int(entry["load_bearing_broken"]) + 1
	var total: int = maxi(1, int(entry["load_bearing_total"]))
	var broken: int = int(entry["load_bearing_broken"])
	var ratio: float = float(broken) / float(total)

	if ratio > Tuning.COLLAPSE_THRESHOLD:
		_begin_collapse_warning(entry)
	elif ratio > Tuning.COLLAPSE_SEVERE_DAMAGE_THRESHOLD and st == State.INTACT:
		entry["state"] = State.DAMAGED_WAIT
		entry["state_timer"] = Tuning.REBUILD_WAIT_DURATION * _fast_mult


func is_building_intact(building_id: String) -> bool:
	if not _entries.has(building_id):
		return true
	var st: int = int((_entries[building_id] as Dictionary)["state"])
	return st == State.INTACT or st == State.DAMAGED_WAIT or st == State.WARNING


func get_building_state(building_id: String) -> int:
	if not _entries.has(building_id):
		return State.INTACT
	return int((_entries[building_id] as Dictionary)["state"])


func get_building_entry(building_id: String) -> Dictionary:
	if not _entries.has(building_id):
		return {}
	return _entries[building_id] as Dictionary


func get_building_ids() -> Array[String]:
	return _entry_order.duplicate()


func is_pos_in_rubble(world_pos: Vector3) -> bool:
	for b_id: String in _entry_order:
		var entry: Dictionary = _entries[b_id] as Dictionary
		var st: int = int(entry["state"])
		if st == State.RUBBLE_WAIT or st == State.COLLAPSING:
			var wb: Rect2 = entry["world_bounds"] as Rect2
			if wb.has_point(Vector2(world_pos.x, world_pos.z)):
				return true
	return false


func get_rebuilding_buildings() -> Array[Dictionary]:
	var res: Array[Dictionary] = []
	for b_id: String in _entry_order:
		var entry: Dictionary = _entries[b_id] as Dictionary
		var st: int = int(entry["state"])
		if st == State.REBUILDING or st == State.REBUILD_PAUSED:
			res.append({
				"id": b_id,
				"name": String(entry["name"]),
				"world_pos": entry["center"] as Vector3,
				"progress": float(entry["rebuild_progress"]),
				"paused": st == State.REBUILD_PAUSED,
			})
	return res


func get_buildings_status_summary() -> String:
	var parts: Array[String] = []
	for b_id: String in _entry_order:
		var entry: Dictionary = _entries[b_id] as Dictionary
		var b_name: String = String(entry["name"])
		var st: int = int(entry["state"])
		var lv: int = int(entry["reinforce_level"])
		var broken: int = int(entry["load_bearing_broken"])
		var total: int = maxi(1, int(entry["load_bearing_total"]))
		var pct: int = clampi(int(roundf(float(broken) / float(total) * 100.0)), 0, 100)
		var label: String = ""
		match st:
			State.INTACT:
				if pct > 0:
					label = "损坏%d%%" % pct
				elif lv > 0:
					label = "加固Lv.%d" % lv
				else:
					label = "完好"
			State.DAMAGED_WAIT:
				label = "重损%d%%(待修)" % pct
			State.WARNING:
				label = "预警倒塌!"
			State.COLLAPSING:
				label = "倒塌中"
			State.RUBBLE_WAIT:
				label = "瓦砾"
			State.REBUILDING:
				label = "重建%d%%" % int(roundf(float(entry["rebuild_progress"]) * 100.0))
			State.REBUILD_PAUSED:
				label = "停工待补员"
		parts.append("%s:%s" % [b_name, label])
	return " | ".join(parts)


func _process(delta: float) -> void:
	if RunState.run_ended:
		return
	for b_id: String in _entry_order:
		var entry: Dictionary = _entries[b_id] as Dictionary
		var st: int = int(entry["state"])
		match st:
			State.WARNING:
				_tick_warning(entry, delta)
			State.COLLAPSING:
				_tick_collapsing(entry, delta)
			State.RUBBLE_WAIT:
				_tick_rubble_wait(entry, delta)
			State.DAMAGED_WAIT:
				_tick_damaged_wait(entry, delta)
			State.REBUILDING:
				_tick_rebuilding(entry, delta)
			State.REBUILD_PAUSED:
				_tick_rebuild_paused(entry, delta)


func _begin_collapse_warning(entry: Dictionary) -> void:
	entry["state"] = State.WARNING
	entry["state_timer"] = Tuning.COLLAPSE_WARNING_DURATION
	entry["warning_dust_cd"] = 0.0
	var center: Vector3 = entry["center"] as Vector3
	var b_id: String = String(entry["id"])
	var b_name: String = String(entry["name"])

	SFX.play("building_creak", 2.0)
	FX.add_trauma(0.45)
	FX.spawn_popup(center + Vector3(0.0, 3.2, 0.0), "要塌了！快跑！", true, Palette.WARNING_AMBER)
	building_collapse_warning.emit(b_id, b_name, center)


func _tick_warning(entry: Dictionary, delta: float) -> void:
	var rem: float = float(entry["state_timer"]) - delta
	entry["state_timer"] = rem
	var wb: Rect2 = entry["world_bounds"] as Rect2
	var b_rec: Dictionary = entry["b_rec"] as Dictionary

	# 屋顶与残余墙体高频抖动
	var frac: float = 1.0 - clampf(rem / maxf(Tuning.COLLAPSE_WARNING_DURATION, 0.01), 0.0, 1.0)
	var amp: float = lerpf(0.05, 0.16, frac)
	var roof_root: Node3D = b_rec.get("roof_root") as Node3D
	if is_instance_valid(roof_root):
		roof_root.position = Vector3(randf_range(-amp, amp), randf_range(-amp * 0.4, amp * 0.2), randf_range(-amp, amp))

	var panels: Array = b_rec.get("panels", [])
	for p_v: Variant in panels:
		if is_instance_valid(p_v) and p_v is WallPanel:
			var wp: WallPanel = p_v as WallPanel
			if not wp.is_broken():
				var bm: MeshInstance3D = wp.get_body_mesh()
				if is_instance_valid(bm):
					bm.position.x = randf_range(-amp * 0.55, amp * 0.55)
					bm.position.z = randf_range(-amp * 0.55, amp * 0.55)

	# 屋顶持续掉落碎灰和小石块
	var dust_cd: float = float(entry["warning_dust_cd"]) - delta
	if dust_cd <= 0.0:
		dust_cd = 0.14
		var base_y: float = (entry["world_offset"] as Vector3).y
		for _i: int in range(3):
			var drop_pos := Vector3(
				randf_range(wb.position.x + 0.5, wb.end.x - 0.5),
				base_y + Tuning.WALL_HEIGHT - 0.15,
				randf_range(wb.position.y + 0.5, wb.end.y - 0.5)
			)
			FX.spawn_dust(drop_pos, Vector3.DOWN, 4, Palette.RUBBLE_DUST, Vector3(0.45, 0.2, 0.45))
			FX.spawn_debris(
				drop_pos,
				Debris3D.Kind.PLASTER_CHUNK,
				Vector3(randf_range(0.18, 0.32), 0.08, randf_range(0.16, 0.28)),
				Palette.WALL_PLASTER if randf() < 0.5 else Palette.WALL_CONCRETE,
				Vector3(randf_range(-1.2, 1.2), -2.2, randf_range(-1.2, 1.2)),
				Vector3(randf_range(-6.0, 6.0), randf_range(-6.0, 6.0), randf_range(-6.0, 6.0))
			)
	entry["warning_dust_cd"] = dust_cd

	if rem <= 0.0:
		_trigger_collapse_impact(entry)


func _trigger_collapse_impact(entry: Dictionary) -> void:
	entry["state"] = State.COLLAPSING
	entry["state_timer"] = Tuning.COLLAPSE_FALL_DURATION

	var b_id: String = String(entry["id"])
	var b_name: String = String(entry["name"])
	var template_name: String = String(entry["template"])
	var wb: Rect2 = entry["world_bounds"] as Rect2
	var w_off: Vector3 = entry["world_offset"] as Vector3
	var center: Vector3 = entry["center"] as Vector3
	var b_rec: Dictionary = entry["b_rec"] as Dictionary
	var lv: int = int(entry["reinforce_level"])
	var lb_total: int = maxi(1, int(entry["load_bearing_total"]))
	var lb_broken: int = int(entry["load_bearing_broken"])
	var lb_ratio: float = clampf(float(lb_broken) / float(lb_total), 0.0, 1.0)

	# 1. 隐藏原屋顶并拆成 4~8 块大型屋顶刚体砸落
	var roof_root: Node3D = b_rec.get("roof_root") as Node3D
	var roof_color: Color = Palette.RUBBLE_MID
	var roof_mats: Array = b_rec.get("roof_materials", [])
	if not roof_mats.is_empty() and roof_mats[0] is StandardMaterial3D:
		roof_color = (roof_mats[0] as StandardMaterial3D).get_meta("bit", (roof_mats[0] as StandardMaterial3D).albedo_color)
	if is_instance_valid(roof_root):
		roof_root.visible = false
	_spawn_falling_roof_slabs(wb, w_off.y, roof_color)

	# 2. 残余外墙/柱子生成向外倒伏的大墙块刚体，并销毁原墙板 & 解绑剖面墙
	_collapse_remaining_panels(b_rec, center)

	# 3. 绑定在该楼外立面的新闻大屏同步损毁
	if _news_screens_by_building.has(b_id):
		var ns: Variant = _news_screens_by_building[b_id]
		if is_instance_valid(ns) and ns is Node3D and (ns as Node3D).has_method("force_break_from_collapse"):
			(ns as Node3D).call("force_break_from_collapse")

	# 4. 清理残余家具、窗户与室内监控，计入损失并掉落部分现金与卡牌碎片
	var total_collapse_loss: int = 0
	var furn_list: Array = b_rec.get("furniture_nodes", [])
	for f_v: Variant in furn_list:
		if is_instance_valid(f_v) and f_v is Breakable:
			var fb: Breakable = f_v as Breakable
			if not fb.is_broken():
				total_collapse_loss += fb.collapse_crush(Tuning.COLLAPSE_FURNITURE_CASH_DROP_RATIO)
	var cam_list: Array = b_rec.get("cameras", [])
	for c_v: Variant in cam_list:
		if is_instance_valid(c_v) and c_v is Breakable:
			var cb: Breakable = c_v as Breakable
			if not cb.is_broken():
				total_collapse_loss += cb.collapse_crush(0.0)

	# 清理窗户导航阻挡体
	var win_recs: Dictionary = b_rec.get("window_records", {})
	for w_key: Variant in win_recs.keys():
		var wr: Dictionary = win_recs[w_key] as Dictionary
		var blocker_v: Variant = wr.get("blocker")
		if is_instance_valid(blocker_v):
			(blocker_v as StaticBody3D).collision_layer = 0
			(blocker_v as StaticBody3D).queue_free()
	win_recs.clear()

	# 熄灭室内顶灯
	var lamps: Array = b_rec.get("lamps", [])
	for l_v: Variant in lamps:
		if is_instance_valid(l_v) and l_v is OmniLight3D:
			(l_v as OmniLight3D).queue_free()
	lamps.clear()

	# 5. 埋葬楼内所有存活警察（通缉警察 + 建筑守卫）
	var buried_police: int = _bury_interior_police(wb)

	# 6. 若玩家仍在室内：扣 40 血并弹出到楼外安全处
	var player_hit: bool = _eject_player_if_inside(wb, center)

	# 7. 整栋楼倒塌额外楼体损失估价（走现有连击倍率）
	var base_b_loss: int = _get_building_collapse_loss(template_name, lv)
	var earned_b_loss: int = FX.register_hit_reward(base_b_loss, center + Vector3(0.0, 2.6, 0.0), true, true)
	total_collapse_loss += earned_b_loss

	# 8. 震撼视听反馈：贴地爆开烟尘、巨响、0.5s 慢镜头、最大震屏、巨大动静
	FX.spawn_collapse_dust_wave(Vector3(center.x, w_off.y + 0.25, center.z), wb.size)
	SFX.play("building_collapse", 2.5)
	FX.trigger_slowmo(Tuning.COLLAPSE_SLOWMO_DURATION)
	FX.add_trauma(1.0)
	RunState.emit_noise(Tuning.COLLAPSE_NOISE, center)

	# 9. 记录倒塌次数并打印任务书要求的单行倒塌日志
	entry["collapse_count"] = int(entry["collapse_count"]) + 1
	var collapse_n: int = RunState.record_building_collapsed(b_id, b_name)

	var info: Dictionary = {
		"building_id": b_id,
		"building_name": b_name,
		"template": template_name,
		"reinforce_level": lv,
		"collapse_count": collapse_n,
		"load_bearing_ratio": lb_ratio,
		"load_bearing_broken": lb_broken,
		"load_bearing_total": lb_total,
		"buried_police": buried_police,
		"player_hit": player_hit,
		"loss_counted": total_collapse_loss,
		"center": center,
	}
	entry["pending_collapse_info"] = info

	print(
		"[M4-2][COLLAPSE] 楼=%s | 承重毁坏=%d%%(%d/%d) | 埋葬警察=%d | 计入损失=%s | 累计第%d次倒塌" % [
			b_name,
			int(roundf(lb_ratio * 100.0)),
			lb_broken,
			lb_total,
			buried_police,
			RunState.format_money(total_collapse_loss),
			collapse_n,
		]
	)
	building_collapse_impact.emit(b_id, b_name, info)


func _tick_collapsing(entry: Dictionary, delta: float) -> void:
	var rem: float = float(entry["state_timer"]) - delta
	entry["state_timer"] = rem
	if rem > 0.0:
		return

	# 倒塌演出结束：清理旧视觉根节点、铺上可行走瓦砾堆、重烘焙导航、发强拆成功信号
	var b_rec: Dictionary = entry["b_rec"] as Dictionary
	var vis_root: Node3D = b_rec.get("visual_root") as Node3D
	if is_instance_valid(vis_root):
		vis_root.queue_free()
	b_rec["visual_root"] = null
	b_rec["roof_root"] = null
	b_rec["roof_meshes"] = []
	b_rec["roof_materials"] = []

	_spawn_rubble_pile(entry)
	if _nav_rebake_callback.is_valid():
		_nav_rebake_callback.call(int(entry["chunk_idx"]))

	entry["state"] = State.RUBBLE_WAIT
	entry["state_timer"] = Tuning.REBUILD_WAIT_DURATION * _fast_mult
	var info: Dictionary = entry.get("pending_collapse_info", {}) as Dictionary
	building_collapsed.emit(info)
	if is_instance_valid(ArcanaRuntime.current):
		ArcanaRuntime.current.on_building_collapsed()


func _tick_rubble_wait(entry: Dictionary, delta: float) -> void:
	var rem: float = float(entry["state_timer"]) - delta
	entry["state_timer"] = rem
	if rem <= 0.0 and not StageRun.active: # 画中世界：拆了就是拆了，不重建
		_start_rebuilding(entry, false)


func _tick_damaged_wait(entry: Dictionary, delta: float) -> void:
	var rem: float = float(entry["state_timer"]) - delta
	entry["state_timer"] = rem
	if rem <= 0.0 and not StageRun.active:
		_cleanup_intact_structure_for_rebuild(entry)
		_start_rebuilding(entry, false)


func _start_rebuilding(entry: Dictionary, is_resume: bool) -> void:
	entry["state"] = State.REBUILDING
	if not is_resume:
		entry["rebuild_progress"] = 0.0
		_build_construction_site(entry)
	_spawn_construction_workers(entry)
	entry["hammer_fx_cd"] = 0.6
	building_rebuild_started.emit(String(entry["id"]), String(entry["name"]), entry["center"] as Vector3)


func _tick_rebuilding(entry: Dictionary, delta: float) -> void:
	var dur: float = maxf(1.0, Tuning.REBUILD_WORK_DURATION * _fast_mult)
	var prog: float = clampf(float(entry["rebuild_progress"]) + delta / dur, 0.0, 1.0)
	entry["rebuild_progress"] = prog
	_update_construction_visuals(entry, prog)

	# 玩家靠近施工现场时播放敲打音效与焊花
	var h_cd: float = float(entry["hammer_fx_cd"]) - delta
	if h_cd <= 0.0:
		h_cd = randf_range(1.3, 2.2)
		var center: Vector3 = entry["center"] as Vector3
		if is_instance_valid(_player) and _player.global_position.distance_to(center) <= 26.0:
			SFX.play("construction_hammer", -4.0)
			var wb: Rect2 = entry["world_bounds"] as Rect2
			var sp_pos := Vector3(
				randf_range(wb.position.x, wb.end.x),
				(entry["world_offset"] as Vector3).y + lerpf(0.8, Tuning.WALL_HEIGHT, prog),
				randf_range(wb.position.y, wb.end.y)
			)
			FX.spawn_sparks(sp_pos, Vector3.UP, 6, Palette.SPARK)
	entry["hammer_fx_cd"] = h_cd

	if prog >= 1.0:
		_finish_rebuilding(entry)


func _tick_rebuild_paused(entry: Dictionary, delta: float) -> void:
	var rem: float = float(entry["state_timer"]) - delta
	entry["state_timer"] = rem
	if rem <= 0.0:
		_start_rebuilding(entry, true)


func _finish_rebuilding(entry: Dictionary) -> void:
	var b_id: String = String(entry["id"])
	var b_name: String = String(entry["name"])

	# 清理瓦砾堆、施工围栏、脚手架、预演墙体并遣散工人
	var rubble: Node3D = entry.get("rubble_root") as Node3D
	if is_instance_valid(rubble):
		rubble.queue_free()
	entry["rubble_root"] = null

	var site: Node3D = entry.get("construction_root") as Node3D
	if is_instance_valid(site):
		site.queue_free()
	entry["construction_root"] = null
	entry["scaffold_layers"] = []
	entry["rising_walls_root"] = null
	entry["rising_roof_root"] = null

	var workers: Array = entry.get("workers", [])
	for w_v: Variant in workers:
		if is_instance_valid(w_v) and w_v is Node:
			if (w_v as Node).has_method("dismiss_after_rebuild"):
				(w_v as Node).call("dismiss_after_rebuild")
			else:
				(w_v as Node).queue_free()
	workers.clear()

	# 加固等级 +1（最高 Lv.3）
	var next_lv: int = mini(int(entry["reinforce_level"]) + 1, Tuning.REBUILD_MAX_REINFORCE_LEVEL)
	entry["reinforce_level"] = next_lv

	# 如果玩家站在建筑内部重建落成瞬间，把玩家推到南门口外避免卡进新墙或新家具
	var wb: Rect2 = entry["world_bounds"] as Rect2
	if is_instance_valid(_player) and wb.grow(0.3).has_point(Vector2(_player.global_position.x, _player.global_position.z)):
		var safe_pos := Vector3(wb.position.x + wb.size.x * 0.5, _player.global_position.y, wb.end.y + 2.2)
		_player.global_position = safe_pos

	var guard_count: int = 0
	if _rebuild_callback.is_valid():
		var res_v: Variant = _rebuild_callback.call(b_id, next_lv)
		if res_v is Dictionary:
			var res: Dictionary = res_v as Dictionary
			if res.has("b_rec") and res["b_rec"] is Dictionary:
				var new_rec: Dictionary = res["b_rec"] as Dictionary
				entry["b_rec"] = new_rec
				entry["load_bearing_total"] = maxi(1, int(new_rec.get("load_bearing_total", 1)))
			guard_count = int(res.get("guard_count", 0))

	entry["load_bearing_broken"] = 0
	entry["rebuild_progress"] = 0.0
	entry["state"] = State.INTACT

	var center: Vector3 = entry["center"] as Vector3
	FX.spawn_dust(center + Vector3(0.0, 1.2, 0.0), Vector3.UP, 18, Palette.WALL_CONCRETE_DUST, Vector3(wb.size.x * 0.45, 1.0, wb.size.y * 0.45))
	FX.spawn_popup(center + Vector3(0.0, 3.3, 0.0), "%s 重建完成！加固 Lv.%d" % [b_name, next_lv], true, Palette.REINFORCE_BADGE_GOLD)
	building_rebuilt.emit(b_id, b_name, next_lv, guard_count)


func _spawn_falling_roof_slabs(wb: Rect2, base_y: float, roof_color: Color) -> void:
	var slab_count: int = randi_range(Tuning.COLLAPSE_ROOF_SLAB_MIN, Tuning.COLLAPSE_ROOF_SLAB_MAX)
	var cols: int = 2 if slab_count <= 4 else (3 if slab_count <= 6 else 4)
	var rows: int = 2
	var cell_w: float = wb.size.x / float(cols)
	var cell_d: float = wb.size.y / float(rows)
	var roof_y: float = base_y + Tuning.WALL_HEIGHT + 0.35
	var cx: float = wb.position.x + wb.size.x * 0.5
	var cz: float = wb.position.y + wb.size.y * 0.5

	var spawned: int = 0
	for r: int in range(rows):
		for c: int in range(cols):
			if spawned >= slab_count:
				break
			spawned += 1
			var sx: float = clampf(cell_w * randf_range(0.78, 0.94), 1.4, 5.2)
			var sz: float = clampf(cell_d * randf_range(0.78, 0.94), 1.4, 5.2)
			var sy: float = randf_range(0.26, 0.42)
			var px: float = wb.position.x + (float(c) + 0.5) * cell_w + randf_range(-0.25, 0.25)
			var pz: float = wb.position.y + (float(r) + 0.5) * cell_d + randf_range(-0.25, 0.25)

			var slab_box := BoxMesh.new()
			slab_box.size = Vector3(sx, sy, sz)
			var slab_mat := StandardMaterial3D.new()
			slab_mat.albedo_color = roof_color.darkened(randf_range(0.0, 0.18))
			slab_mat.roughness = 0.88
			ProcTextures.apply_outline(slab_mat)

			var out_v := Vector3(px - cx, 0.0, pz - cz)
			var out_dir: Vector3 = out_v.normalized() if out_v.length_squared() > 0.05 else Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)).normalized()
			var vel := Vector3(out_dir.x * randf_range(1.6, 3.8), randf_range(-0.6, 1.8), out_dir.z * randf_range(1.6, 3.8))
			var spin := Vector3(randf_range(-3.2, 3.2), randf_range(-1.6, 1.6), randf_range(-3.2, 3.2))
			FX.spawn_debris(
				Vector3(px, roof_y + randf_range(0.0, 0.55), pz),
				Debris3D.Kind.CUSTOM_MESH,
				slab_box.size,
				slab_mat.albedo_color,
				vel,
				spin,
				slab_box,
				slab_mat
			)


func _collapse_remaining_panels(b_rec: Dictionary, center: Vector3) -> void:
	var panels: Array = b_rec.get("panels", [])
	var topple_budget: int = 10
	for p_v: Variant in panels:
		if not is_instance_valid(p_v) or not (p_v is WallPanel):
			continue
		var wp: WallPanel = p_v as WallPanel
		if wp.is_broken():
			continue
		if is_instance_valid(_cutaway_walls) and wp.cutaway_seg_id >= 0:
			_cutaway_walls.unregister_segment(wp.cutaway_seg_id)
		# 外墙与承重柱抽样生成向外倒伏的大墙块刚体
		if topple_budget > 0 and wp.is_load_bearing and not wp.is_lintel:
			topple_budget -= 1
			var w_pos: Vector3 = wp.get_world_center()
			var out_d: Vector3 = wp.outward_dir
			if out_d.length_squared() < 0.01:
				out_d = Vector3(w_pos.x - center.x, 0.0, w_pos.z - center.z)
			out_d = out_d.normalized() if out_d.length_squared() > 0.01 else Vector3.BACK
			var w_box := BoxMesh.new()
			w_box.size = Vector3(maxf(wp.panel_size.x, 0.55), minf(wp.panel_size.y * 0.72, 1.9), maxf(wp.panel_size.z, 0.45))
			var w_mat := StandardMaterial3D.new()
			if wp.mat_type == BreakableMaterials.Type.WALL_CONCRETE:
				w_mat.albedo_color = Palette.WALL_CONCRETE
			elif wp.mat_type == BreakableMaterials.Type.WALL_BRICK:
				w_mat.albedo_color = Palette.WALL_BRICK
			elif wp.mat_type == BreakableMaterials.Type.WALL_METAL:
				w_mat.albedo_color = Palette.WALL_METAL
			else:
				w_mat.albedo_color = Palette.WALL_PLASTER
			w_mat.roughness = 0.90
			ProcTextures.apply_outline(w_mat)
			FX.spawn_debris(
				w_pos,
				Debris3D.Kind.CUSTOM_MESH,
				w_box.size,
				w_mat.albedo_color,
				out_d * randf_range(3.0, 5.4) + Vector3(0.0, randf_range(1.2, 2.8), 0.0),
				Vector3(out_d.z * 3.8, randf_range(-1.5, 1.5), -out_d.x * 3.8),
				w_box,
				w_mat
			)
		wp.collapse_remove()
	panels.clear()
	var pillars: Array = b_rec.get("pillars", [])
	pillars.clear()


func _cleanup_intact_structure_for_rebuild(entry: Dictionary) -> void:
	var b_rec: Dictionary = entry["b_rec"] as Dictionary
	var panels: Array = b_rec.get("panels", [])
	for p_v: Variant in panels:
		if is_instance_valid(p_v) and p_v is WallPanel:
			var wp: WallPanel = p_v as WallPanel
			if is_instance_valid(_cutaway_walls) and wp.cutaway_seg_id >= 0:
				_cutaway_walls.unregister_segment(wp.cutaway_seg_id)
			wp.collapse_remove()
	panels.clear()
	var pillars: Array = b_rec.get("pillars", [])
	pillars.clear()

	for f_v: Variant in b_rec.get("furniture_nodes", []):
		if is_instance_valid(f_v) and f_v is Node:
			(f_v as Node).queue_free()
	(b_rec.get("furniture_nodes", []) as Array).clear()

	for c_v: Variant in b_rec.get("cameras", []):
		if is_instance_valid(c_v) and c_v is Node:
			(c_v as Node).queue_free()
	(b_rec.get("cameras", []) as Array).clear()

	var win_recs: Dictionary = b_rec.get("window_records", {})
	for w_key: Variant in win_recs.keys():
		var wr: Dictionary = win_recs[w_key] as Dictionary
		var blocker_v: Variant = wr.get("blocker")
		if is_instance_valid(blocker_v):
			(blocker_v as StaticBody3D).collision_layer = 0
			(blocker_v as StaticBody3D).queue_free()
	win_recs.clear()

	for l_v: Variant in b_rec.get("lamps", []):
		if is_instance_valid(l_v) and l_v is Node:
			(l_v as Node).queue_free()
	(b_rec.get("lamps", []) as Array).clear()

	var vis_root: Node3D = b_rec.get("visual_root") as Node3D
	if is_instance_valid(vis_root):
		vis_root.queue_free()
	b_rec["visual_root"] = null
	b_rec["roof_root"] = null

	if _nav_rebake_callback.is_valid():
		_nav_rebake_callback.call(int(entry["chunk_idx"]))


func _bury_interior_police(wb: Rect2) -> int:
	var buried: int = 0
	var check_rect: Rect2 = wb.grow(0.55)
	var police_snap: Array = get_tree().get_nodes_in_group(&"police").duplicate()
	for p_v: Variant in police_snap:
		if not is_instance_valid(p_v) or not (p_v is Node3D):
			continue
		var p3d: Node3D = p_v as Node3D
		if check_rect.has_point(Vector2(p3d.global_position.x, p3d.global_position.z)):
			# 楼顶狙击手不直接埋死，改为跟着楼塌摔下来晕 2 秒后变普通特警
			if p3d is Police and (p3d as Police).tier == PoliceTiers.Tier.SNIPER and is_instance_valid((p3d as Police).troop_behavior) and (p3d as Police).troop_behavior.sniper_on_rooftop:
				(p3d as Police).on_rooftop_collapsed()
				continue
			if p3d.has_method("bury_in_collapse") and bool(p3d.call("bury_in_collapse")):
				buried += 1
	return buried


func _eject_player_if_inside(wb: Rect2, center: Vector3) -> bool:
	if not is_instance_valid(_player):
		return false
	var px: float = _player.global_position.x
	var pz: float = _player.global_position.z
	if not wb.grow(0.35).has_point(Vector2(px, pz)):
		return false

	# 计算离玩家最近的建筑边缘方向，把玩家弹出到楼外安全距离
	# 靠边的楼外面就是地图边界：弹过去会卡在隐形墙外面，这一侧不算
	var py: float = _player.global_position.y
	var sides: Array = [
		[absf(wb.end.y - pz), Vector3(px, py, wb.end.y + 2.4)],
		[absf(pz - wb.position.y), Vector3(px, py, wb.position.y - 2.4)],
		[absf(px - wb.position.x), Vector3(wb.position.x - 2.4, py, pz)],
		[absf(wb.end.x - px), Vector3(wb.end.x + 2.4, py, pz)],
	]
	var eject_pos: Vector3 = FX.keep_in(sides[0][1])
	var min_d: float = INF
	for s: Array in sides:
		if float(s[0]) < min_d and not FX.is_out(s[1], 0.7):
			min_d = s[0]
			eject_pos = s[1]

	if _player.has_method("eject_from_collapse"):
		_player.call("eject_from_collapse", Tuning.COLLAPSE_PLAYER_DAMAGE, eject_pos, center)
	elif _player.has_method("take_damage"):
		_player.call("take_damage", Tuning.COLLAPSE_PLAYER_DAMAGE, center, 0.0, 0.0, 1.0, true)
		_player.global_position = eject_pos
	return true


func _spawn_rubble_pile(entry: Dictionary) -> void:
	if not is_instance_valid(_visuals_layer):
		return
	var old_rubble: Node3D = entry.get("rubble_root") as Node3D
	if is_instance_valid(old_rubble):
		old_rubble.queue_free()

	var b_id: String = String(entry["id"])
	var wb: Rect2 = entry["world_bounds"] as Rect2
	var base_y: float = (entry["world_offset"] as Vector3).y

	var rubble_root := Node3D.new()
	rubble_root.name = "Rubble_%s" % b_id
	_visuals_layer.add_child(rubble_root)

	# 铺一层微凸的浅灰瓦砾地基（纯视觉无阻挡碰撞，玩家和警察可直接踩过）
	var base_mat := StandardMaterial3D.new()
	base_mat.albedo_color = Palette.RUBBLE_DARK
	base_mat.roughness = 0.96
	var pad := MeshInstance3D.new()
	var pad_box := BoxMesh.new()
	pad_box.size = Vector3(wb.size.x + 0.8, 0.14, wb.size.y + 0.8)
	pad.mesh = pad_box
	pad.material_override = base_mat
	pad.position = Vector3(wb.position.x + wb.size.x * 0.5, base_y + 0.07, wb.position.y + wb.size.y * 0.5)
	rubble_root.add_child(pad)

	var mat_mid := StandardMaterial3D.new()
	mat_mid.albedo_color = Palette.RUBBLE_MID
	mat_mid.roughness = 0.94
	var mat_light := StandardMaterial3D.new()
	mat_light.albedo_color = Palette.RUBBLE_LIGHT
	mat_light.roughness = 0.92
	var mat_brick := StandardMaterial3D.new()
	mat_brick.albedo_color = Palette.WALL_BRICK_DARK
	mat_brick.roughness = 0.92
	var mat_rebar := StandardMaterial3D.new()
	mat_rebar.albedo_color = Palette.RUBBLE_REBAR
	mat_rebar.metallic = 0.55
	mat_rebar.roughness = 0.55

	var area: float = wb.size.x * wb.size.y
	var mound_count: int = clampi(int(area / 5.5), 14, 34)
	for i: int in range(mound_count):
		var rx: float = randf_range(wb.position.x + 0.3, wb.end.x - 0.3)
		var rz: float = randf_range(wb.position.y + 0.3, wb.end.y - 0.3)
		var dist_frac: float = Vector2((rx - (wb.position.x + wb.size.x * 0.5)) / maxf(wb.size.x * 0.5, 1.0), (rz - (wb.position.y + wb.size.y * 0.5)) / maxf(wb.size.y * 0.5, 1.0)).length()
		var h_scale: float = clampf(1.15 - dist_frac * 0.6, 0.35, 1.15)

		var chunk := MeshInstance3D.new()
		var c_box := BoxMesh.new()
		c_box.size = Vector3(randf_range(0.65, 1.95), randf_range(0.18, 0.58) * h_scale, randf_range(0.60, 1.75))
		chunk.mesh = c_box
		chunk.material_override = mat_mid if i % 3 == 0 else (mat_light if i % 3 == 1 else mat_brick)
		chunk.position = Vector3(rx, base_y + c_box.size.y * 0.42, rz)
		chunk.rotation = Vector3(randf_range(-0.22, 0.22), randf_range(0.0, TAU), randf_range(-0.22, 0.22))
		rubble_root.add_child(chunk)

	# 几根斜插出来的弯曲钢筋增强“废墟”辨识度
	for _r: int in range(6):
		var bar := MeshInstance3D.new()
		var b_box := BoxMesh.new()
		b_box.size = Vector3(0.05, randf_range(0.75, 1.35), 0.05)
		bar.mesh = b_box
		bar.material_override = mat_rebar
		bar.position = Vector3(
			randf_range(wb.position.x + 1.0, wb.end.x - 1.0),
			base_y + 0.48,
			randf_range(wb.position.y + 1.0, wb.end.y - 1.0)
		)
		bar.rotation = Vector3(randf_range(-0.55, 0.55), randf_range(0.0, TAU), randf_range(-0.55, 0.55))
		rubble_root.add_child(bar)

	entry["rubble_root"] = rubble_root


func _build_construction_site(entry: Dictionary) -> void:
	if not is_instance_valid(_visuals_layer):
		return
	var old_site: Node3D = entry.get("construction_root") as Node3D
	if is_instance_valid(old_site):
		old_site.queue_free()

	var b_id: String = String(entry["id"])
	var wb: Rect2 = entry["world_bounds"] as Rect2
	var base_y: float = (entry["world_offset"] as Vector3).y
	var cx: float = wb.position.x + wb.size.x * 0.5
	var cz: float = wb.position.y + wb.size.y * 0.5

	var site := Node3D.new()
	site.name = "ConstructionSite_%s" % b_id
	_visuals_layer.add_child(site)

	# 1. 四周黄黑警戒线围栏（纯视觉不卡寻路）
	var barrier_mat := StandardMaterial3D.new()
	barrier_mat.albedo_color = Color.WHITE
	barrier_mat.albedo_texture = ProcTextures.get_hazard_stripe_texture()
	barrier_mat.uv1_scale = Vector3(4.0, 1.0, 1.0)
	barrier_mat.roughness = 0.65

	var pad: float = 0.85
	var bx_min: float = wb.position.x - pad
	var bx_max: float = wb.end.x + pad
	var bz_min: float = wb.position.y - pad
	var bz_max: float = wb.end.y + pad
	var bar_w: float = bx_max - bx_min
	var bar_d: float = bz_max - bz_min

	_add_box_mesh(site, Vector3(bar_w, 0.55, 0.14), Vector3(cx, base_y + 0.42, bz_min), barrier_mat)
	_add_box_mesh(site, Vector3(bar_w * 0.36, 0.55, 0.14), Vector3(bx_min + bar_w * 0.18, base_y + 0.42, bz_max), barrier_mat)
	_add_box_mesh(site, Vector3(bar_w * 0.36, 0.55, 0.14), Vector3(bx_max - bar_w * 0.18, base_y + 0.42, bz_max), barrier_mat)
	_add_box_mesh(site, Vector3(0.14, 0.55, bar_d), Vector3(bx_min, base_y + 0.42, cz), barrier_mat)
	_add_box_mesh(site, Vector3(0.14, 0.55, bar_d), Vector3(bx_max, base_y + 0.42, cz), barrier_mat)

	# 2. 南侧显眼的“施工中”牌子
	var sign_root := Node3D.new()
	sign_root.position = Vector3(cx, base_y + 1.55, bz_max + 0.35)
	site.add_child(sign_root)
	var post_mat := StandardMaterial3D.new()
	post_mat.albedo_color = Palette.BARRIER_BLACK
	post_mat.roughness = 0.6
	_add_box_mesh(sign_root, Vector3(0.10, 1.55, 0.10), Vector3(-1.1, -0.78, 0.0), post_mat)
	_add_box_mesh(sign_root, Vector3(0.10, 1.55, 0.10), Vector3(1.1, -0.78, 0.0), post_mat)
	var board_mat := StandardMaterial3D.new()
	board_mat.albedo_color = Palette.BARRIER_YELLOW
	board_mat.roughness = 0.5
	ProcTextures.apply_outline(board_mat)
	_add_box_mesh(sign_root, Vector3(2.8, 0.85, 0.14), Vector3.ZERO, board_mat)

	var lbl := Label3D.new()
	lbl.text = "施工中"
	lbl.font = FX.get_ui_font()
	lbl.font_size = 64
	lbl.outline_size = 10
	lbl.pixel_size = 0.011
	lbl.position = Vector3(0.0, 0.0, 0.10)
	lbl.modulate = Palette.BARRIER_BLACK
	lbl.outline_modulate = Palette.UI_TEXT
	lbl.shaded = false
	sign_root.add_child(lbl)

	# 3. 三层脚手架（0%~30% 阶段逐层搭起）
	var pipe_mat := StandardMaterial3D.new()
	pipe_mat.albedo_color = Palette.SCAFFOLD_PIPE
	pipe_mat.metallic = 0.55
	pipe_mat.roughness = 0.45
	var plank_mat := StandardMaterial3D.new()
	plank_mat.albedo_color = Palette.SCAFFOLD_PLANK
	plank_mat.roughness = 0.82

	var scaffold_layers: Array = []
	var layer_h: float = Tuning.WALL_HEIGHT / 3.0
	for li: int in range(3):
		var l_node := Node3D.new()
		l_node.name = "ScaffoldLayer_%d" % li
		var y0: float = base_y + float(li) * layer_h
		var y_mid: float = y0 + layer_h * 0.5
		var y_top: float = y0 + layer_h
		var sx_min: float = wb.position.x - 0.32
		var sx_max: float = wb.end.x + 0.32
		var sz_min: float = wb.position.y - 0.32
		var sz_max: float = wb.end.y + 0.32
		# 四角与中点立杆
		for pt: Vector2 in [
			Vector2(sx_min, sz_min), Vector2(sx_max, sz_min),
			Vector2(sx_min, sz_max), Vector2(sx_max, sz_max),
			Vector2(cx, sz_min), Vector2(cx, sz_max),
			Vector2(sx_min, cz), Vector2(sx_max, cz),
		]:
			_add_box_mesh(l_node, Vector3(0.09, layer_h, 0.09), Vector3(pt.x, y_mid, pt.y), pipe_mat)
		# 四周横杆与踏板
		_add_box_mesh(l_node, Vector3(wb.size.x + 0.64, 0.08, 0.08), Vector3(cx, y_top, sz_min), pipe_mat)
		_add_box_mesh(l_node, Vector3(wb.size.x + 0.64, 0.08, 0.08), Vector3(cx, y_top, sz_max), pipe_mat)
		_add_box_mesh(l_node, Vector3(0.08, 0.08, wb.size.y + 0.64), Vector3(sx_min, y_top, cz), pipe_mat)
		_add_box_mesh(l_node, Vector3(0.08, 0.08, wb.size.y + 0.64), Vector3(sx_max, y_top, cz), pipe_mat)
		_add_box_mesh(l_node, Vector3(wb.size.x + 0.40, 0.07, 0.42), Vector3(cx, y_top + 0.04, sz_max), plank_mat)
		_add_box_mesh(l_node, Vector3(0.42, 0.07, wb.size.y + 0.40), Vector3(sx_min, y_top + 0.04, cz), plank_mat)
		l_node.visible = false
		site.add_child(l_node)
		scaffold_layers.append(l_node)

	# 4. 逐层生长的新墙体预演（30%~85% 从地基向上生长，加固后呈混凝土灰色）
	var wall_preview_root := Node3D.new()
	wall_preview_root.name = "RisingWalls"
	wall_preview_root.position = Vector3(cx, base_y, cz)
	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color.WHITE
	wall_mat.albedo_texture = ProcTextures.get_concrete_wall_texture()
	wall_mat.roughness = 0.90
	var wh: float = Tuning.WALL_HEIGHT
	var wt: float = Tuning.WALL_THICKNESS
	_add_box_mesh(wall_preview_root, Vector3(wb.size.x, wh, wt), Vector3(0.0, wh * 0.5, -wb.size.y * 0.5), wall_mat)
	_add_box_mesh(wall_preview_root, Vector3(wb.size.x, wh, wt), Vector3(0.0, wh * 0.5, wb.size.y * 0.5), wall_mat)
	_add_box_mesh(wall_preview_root, Vector3(wt, wh, wb.size.y), Vector3(-wb.size.x * 0.5, wh * 0.5, 0.0), wall_mat)
	_add_box_mesh(wall_preview_root, Vector3(wt, wh, wb.size.y), Vector3(wb.size.x * 0.5, wh * 0.5, 0.0), wall_mat)
	wall_preview_root.scale = Vector3(1.0, 0.02, 1.0)
	wall_preview_root.visible = false
	site.add_child(wall_preview_root)

	# 5. 新屋顶预演（85%~100% 从上方缓缓吊装落位）
	var roof_preview_root := Node3D.new()
	roof_preview_root.name = "RisingRoof"
	var roof_mat := StandardMaterial3D.new()
	roof_mat.albedo_color = Palette.WALL_CONCRETE_TOP
	roof_mat.roughness = 0.85
	ProcTextures.apply_outline(roof_mat)
	_add_box_mesh(roof_preview_root, Vector3(wb.size.x + 0.7, 0.34, wb.size.y + 0.7), Vector3.ZERO, roof_mat)
	var target_roof_y: float = base_y + wh + 0.22
	roof_preview_root.position = Vector3(cx, target_roof_y + 3.2, cz)
	roof_preview_root.visible = false
	site.add_child(roof_preview_root)

	entry["construction_root"] = site
	entry["scaffold_layers"] = scaffold_layers
	entry["rising_walls_root"] = wall_preview_root
	entry["rising_roof_root"] = roof_preview_root
	entry["roof_target_y"] = target_roof_y


func _update_construction_visuals(entry: Dictionary, prog: float) -> void:
	var layers: Array = entry.get("scaffold_layers", [])
	for i: int in range(layers.size()):
		var l_node: Node3D = layers[i] as Node3D
		if is_instance_valid(l_node):
			l_node.visible = prog >= (float(i) * 0.10)

	var walls_root: Node3D = entry.get("rising_walls_root") as Node3D
	if is_instance_valid(walls_root):
		if prog >= 0.28:
			walls_root.visible = true
			var wt: float = clampf((prog - 0.28) / 0.57, 0.04, 1.0)
			walls_root.scale = Vector3(1.0, wt, 1.0)
		else:
			walls_root.visible = false

	var roof_root: Node3D = entry.get("rising_roof_root") as Node3D
	if is_instance_valid(roof_root):
		if prog >= 0.84:
			roof_root.visible = true
			var rt: float = clampf((prog - 0.84) / 0.16, 0.0, 1.0)
			var target_y: float = float(entry["roof_target_y"])
			roof_root.position.y = lerpf(target_y + 3.0, target_y, rt * rt)
		else:
			roof_root.visible = false


func _spawn_construction_workers(entry: Dictionary) -> void:
	if not is_instance_valid(_workers_layer):
		return
	var b_id: String = String(entry["id"])
	var wb: Rect2 = entry["world_bounds"] as Rect2
	var base_y: float = (entry["world_offset"] as Vector3).y
	var workers: Array = entry.get("workers", [])
	# 清理已失效工人引用
	var kept: Array = []
	for w_v: Variant in workers:
		if is_instance_valid(w_v):
			kept.append(w_v)
	workers = kept
	entry["workers"] = workers

	var desired_count: int = randi_range(2, 3)
	var offsets: Array[Vector3] = [
		Vector3(wb.position.x + wb.size.x * 0.28, base_y, wb.end.y + 1.45),
		Vector3(wb.position.x + wb.size.x * 0.72, base_y, wb.end.y + 1.45),
		Vector3(wb.position.x - 1.35, base_y, wb.position.y + wb.size.y * 0.55),
	]
	for i: int in range(desired_count):
		var worker: Node3D = _WorkerScript.new() as Node3D
		worker.name = "Worker_%s_%d" % [b_id, i]
		_workers_layer.add_child(worker)
		worker.global_position = offsets[i % offsets.size()]
		worker.call("setup_worker", b_id, wb, _player)
		if worker.has_signal("knocked_out"):
			worker.connect("knocked_out", _on_worker_knocked_out.bind(b_id))
		workers.append(worker)


func _on_worker_knocked_out(worker: Node, building_id: String) -> void:
	if not _entries.has(building_id):
		return
	var entry: Dictionary = _entries[building_id] as Dictionary
	var workers: Array = entry.get("workers", [])
	var idx: int = workers.find(worker)
	if idx >= 0:
		workers.remove_at(idx)

	# 其余同工地工人短暂受惊四散
	for other_v: Variant in workers:
		if is_instance_valid(other_v) and (other_v as Node).has_method("trigger_panic"):
			var threat_pos: Vector3 = _player.global_position if is_instance_valid(_player) else (entry["center"] as Vector3)
			(other_v as Node).call("trigger_panic", threat_pos)

	# 若施工队全被打倒：暂停施工，重新进入 60s（或快速重建 12s）等待新施工队
	if workers.is_empty() and int(entry["state"]) == State.REBUILDING:
		entry["state"] = State.REBUILD_PAUSED
		entry["state_timer"] = Tuning.REBUILD_WAIT_DURATION * _fast_mult
		var center: Vector3 = entry["center"] as Vector3
		FX.spawn_popup(center + Vector3(0.0, 2.8, 0.0), "施工队全倒！重建暂停", true, Palette.WARNING_AMBER)
		building_rebuild_paused.emit(building_id, String(entry["name"]))


func _add_box_mesh(parent: Node3D, sz: Vector3, pos: Vector3, mat: StandardMaterial3D) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = sz
	inst.mesh = box
	inst.material_override = mat
	inst.position = pos
	parent.add_child(inst)
	return inst


func _get_building_collapse_loss(template_name: String, reinforce_level: int) -> int:
	var base: int = Tuning.BUILDING_LOSS_STORE
	match template_name:
		"garage":
			base = Tuning.BUILDING_LOSS_GARAGE
		"shack", "site_shack":
			base = Tuning.BUILDING_LOSS_SHACK
		"store", "convenience_store":
			base = Tuning.BUILDING_LOSS_STORE
		"gas_station":
			base = Tuning.BUILDING_LOSS_GAS_STATION
		"warehouse":
			base = Tuning.BUILDING_LOSS_WAREHOUSE
		"apartment":
			base = Tuning.BUILDING_LOSS_APARTMENT
		"library":
			base = Tuning.BUILDING_LOSS_LIBRARY
		"school_building":
			base = Tuning.BUILDING_LOSS_SCHOOL
		"boss_house":
			base = Tuning.BUILDING_LOSS_BOSS_HOUSE
	if reinforce_level > 0:
		base = int(roundf(float(base) * pow(Tuning.REBUILD_FURNITURE_VALUE_MULT_PER_LEVEL, float(reinforce_level))))
	return base


## 核爆终末技：半径内所有完整/受损建筑立即强制倒塌并全额计入损失！
func force_collapse_buildings_in_radius(center: Vector3, radius: float) -> int:
	var collapsed_n: int = 0
	var c2 := Vector2(center.x, center.z)
	for b_id: String in _entry_order:
		var entry: Dictionary = _entries[b_id] as Dictionary
		var st: int = int(entry["state"])
		if st != State.INTACT and st != State.DAMAGED_WAIT and st != State.WARNING:
			continue
		var wb: Rect2 = entry["world_bounds"] as Rect2
		var closest := Vector2(clampf(c2.x, wb.position.x, wb.end.x), clampf(c2.y, wb.position.y, wb.end.y))
		if closest.distance_to(c2) <= radius:
			entry["load_bearing_broken"] = int(entry["load_bearing_total"])
			_trigger_collapse_impact(entry)
			collapsed_n += 1
	return collapsed_n


## 归零终末技：半径内所有建筑（含瓦砾堆、施工现场）被线框擦除成平坦空地，不计损失！
func erase_buildings_in_radius(center: Vector3, radius: float) -> int:
	var erased_n: int = 0
	var c2 := Vector2(center.x, center.z)
	for b_id: String in _entry_order:
		var entry: Dictionary = _entries[b_id] as Dictionary
		var wb: Rect2 = entry["world_bounds"] as Rect2
		var closest := Vector2(clampf(c2.x, wb.position.x, wb.end.x), clampf(c2.y, wb.position.y, wb.end.y))
		if closest.distance_to(c2) > radius:
			continue
		var st: int = int(entry["state"])
		if st == State.RUBBLE_WAIT and entry.get("rubble_root") == null:
			continue
		_cleanup_intact_structure_for_rebuild(entry)
		var rubble: Node3D = entry.get("rubble_root") as Node3D
		if is_instance_valid(rubble):
			rubble.queue_free()
		entry["rubble_root"] = null
		var site: Node3D = entry.get("construction_root") as Node3D
		if is_instance_valid(site):
			site.queue_free()
		entry["construction_root"] = null
		for w_v: Variant in (entry.get("workers", []) as Array):
			if is_instance_valid(w_v) and w_v is Node:
				(w_v as Node).queue_free()
		(entry.get("workers", []) as Array).clear()
		entry["state"] = State.RUBBLE_WAIT
		entry["state_timer"] = Tuning.REBUILD_WAIT_DURATION * _fast_mult
		erased_n += 1
	return erased_n
