class_name CutawayWalls
extends Node

# 动态剖面墙控制器（M4-1 按建筑分桶索引优化版）：
# - 东西走向（横墙）：只要位于玩家南边（wall.z > player.z），降到踢脚线高度 0.35m
# - 南北走向（竖墙）：中心点在玩家南边超过 1m（wall.z > player.z + 1.0），降到 0.35m
# - 南外墙 always_low 始终保持矮墙
# - 0.25s 平滑过渡，只改视觉网格高度，绝不修改物理碰撞体
# - 大地图下仅更新当前所在建筑及正在恢复中的建筑，避免每帧遍历上千块远景墙板

enum Orientation {
	HORIZONTAL, # 东西走向（沿 X）
	VERTICAL, # 南北走向（沿 Z）
}

var _target: Node3D = null
var _active_building_id: String = ""
var _building_scoped: bool = false
var _segments: Array[Dictionary] = []
var _seg_by_id: Dictionary = {} # seg_id -> Dictionary
var _segments_by_building: Dictionary = {} # building_id -> Array[Dictionary]
var _transitioning_buildings: Dictionary = {} # building_id -> true
var _next_seg_id: int = 1
var _last_tick_usec: int = 0


func _ready() -> void:
	_last_tick_usec = Time.get_ticks_usec()


func set_target(target_node: Node3D) -> void:
	_target = target_node


func set_building_scoped(enabled: bool) -> void:
	_building_scoped = enabled


func set_active_building(building_id: String) -> void:
	if building_id == _active_building_id:
		return
	if not _active_building_id.is_empty():
		_transitioning_buildings[_active_building_id] = true
	_active_building_id = building_id
	if not _active_building_id.is_empty():
		_transitioning_buildings[_active_building_id] = true


func register_segment(
	orientation: int, # CutawayWalls.Orientation 的值；用 int 避免跨脚本枚举类型识别报错
	center_pos: Vector3,
	body_mesh: MeshInstance3D,
	cap_mesh: MeshInstance3D,
	full_height: float,
	top_thickness: float,
	always_low: bool = false,
	extra_high_nodes: Array = [],
	building_id: String = ""
) -> int:
	var seg_id: int = _next_seg_id
	_next_seg_id += 1
	var init_low: bool = always_low and (not _building_scoped or (not _active_building_id.is_empty() and building_id == _active_building_id))
	var init_progress: float = 0.0 if init_low else 1.0
	var seg: Dictionary = {
		"id": seg_id,
		"building_id": building_id,
		"orientation": orientation,
		"center": center_pos,
		"body_mesh": body_mesh,
		"cap_mesh": cap_mesh,
		"full_height": full_height,
		"top_thickness": top_thickness,
		"always_low": always_low,
		"extra_high_nodes": extra_high_nodes,
		"progress": init_progress,
	}
	_segments.append(seg)
	_seg_by_id[seg_id] = seg
	if not _segments_by_building.has(building_id):
		_segments_by_building[building_id] = []
	(_segments_by_building[building_id] as Array).append(seg)
	_apply_segment_height(seg, init_progress)
	return seg_id


func unregister_segment(seg_id: int) -> void:
	if seg_id < 0 or not _seg_by_id.has(seg_id):
		return
	var seg: Dictionary = _seg_by_id[seg_id] as Dictionary
	_seg_by_id.erase(seg_id)
	var b_id: String = String(seg.get("building_id", ""))
	if _segments_by_building.has(b_id):
		var bucket: Array = _segments_by_building[b_id] as Array
		var b_idx: int = bucket.find(seg)
		if b_idx >= 0:
			bucket.remove_at(b_idx)
	var idx: int = _segments.find(seg)
	if idx >= 0:
		_segments.remove_at(idx)


func snap_to_target() -> void:
	if not is_instance_valid(_target):
		return
	var p: Vector3 = _target.global_position
	for seg: Dictionary in _segments:
		var want_low: bool = _should_be_low(seg, p)
		var target_prog: float = 0.0 if want_low else 1.0
		seg["progress"] = target_prog
		_apply_segment_height(seg, target_prog)
	_transitioning_buildings.clear()


func _process(_delta: float) -> void:
	var now_usec: int = Time.get_ticks_usec()
	var real_dt: float = clampf(float(now_usec - _last_tick_usec) / 1_000_000.0, 0.0, 0.1)
	_last_tick_usec = now_usec

	if not is_instance_valid(_target):
		return

	var p: Vector3 = _target.global_position
	var step: float = real_dt / maxf(Tuning.CUTAWAY_TRANSITION_TIME, 0.01)

	if not _building_scoped:
		for seg: Dictionary in _segments:
			_step_segment(seg, p, step)
		return

	# 大地图分楼模式：仅更新当前所在建筑 + 尚未完全升回高墙的过渡建筑
	if not _active_building_id.is_empty() and _segments_by_building.has(_active_building_id):
		var active_list: Array = _segments_by_building[_active_building_id] as Array
		for seg_var: Variant in active_list:
			_step_segment(seg_var as Dictionary, p, step)

	if not _transitioning_buildings.is_empty():
		var finished_keys: Array[String] = []
		for b_key_var: Variant in _transitioning_buildings.keys():
			var b_key: String = String(b_key_var)
			if b_key == _active_building_id:
				continue
			if not _segments_by_building.has(b_key):
				finished_keys.append(b_key)
				continue
			var list: Array = _segments_by_building[b_key] as Array
			var still_moving: bool = false
			for seg_var: Variant in list:
				if _step_segment(seg_var as Dictionary, p, step):
					still_moving = true
			if not still_moving:
				finished_keys.append(b_key)
		for fk: String in finished_keys:
			_transitioning_buildings.erase(fk)


func _step_segment(seg: Dictionary, player_pos: Vector3, step: float) -> bool:
	var want_low: bool = _should_be_low(seg, player_pos)
	var target_prog: float = 0.0 if want_low else 1.0
	var cur_prog: float = float(seg["progress"])
	if is_equal_approx(cur_prog, target_prog):
		return false
	var next_prog: float = move_toward(cur_prog, target_prog, step)
	seg["progress"] = next_prog
	_apply_segment_height(seg, next_prog)
	return not is_equal_approx(next_prog, target_prog)


func _should_be_low(seg: Dictionary, player_pos: Vector3) -> bool:
	if _building_scoped:
		if _active_building_id.is_empty():
			return false
		if String(seg.get("building_id", "")) != _active_building_id:
			return false
	if bool(seg["always_low"]):
		return true
	var center: Vector3 = seg["center"]
	var orient: int = int(seg["orientation"])
	if orient == Orientation.HORIZONTAL:
		return center.z > player_pos.z
	else:
		return center.z > player_pos.z + Tuning.CUTAWAY_VERT_SOUTH_OFFSET


func _apply_segment_height(seg: Dictionary, progress: float) -> void:
	# Smoothstep 缓动让升降起止都柔和不突兀
	var eased: float = progress * progress * (3.0 - 2.0 * progress)
	var full_h: float = float(seg["full_height"])
	var top_t: float = float(seg["top_thickness"])
	var low_h: float = Tuning.CUTAWAY_LOW_HEIGHT

	var cur_h: float = lerpf(low_h, full_h, eased)
	var full_body_h: float = maxf(full_h - top_t, 0.05)
	var cur_body_h: float = maxf(cur_h - top_t, 0.02)

	var body_mesh: MeshInstance3D = seg["body_mesh"] as MeshInstance3D
	if is_instance_valid(body_mesh):
		body_mesh.scale.y = cur_body_h / full_body_h
		body_mesh.position.y = cur_body_h * 0.5

	var cap_mesh: MeshInstance3D = seg["cap_mesh"] as MeshInstance3D
	if is_instance_valid(cap_mesh):
		cap_mesh.position.y = cur_body_h + top_t * 0.5

	var extras: Array = seg["extra_high_nodes"]
	for node: Variant in extras:
		if is_instance_valid(node) and node is Node3D:
			(node as Node3D).visible = eased > 0.65
