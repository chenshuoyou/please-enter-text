class_name NailongAttacks
extends RefCounted
## 奶蛙 Boss 专属地面预警、残影与几何判定组件（预警形状 = 精确伤害判定形状）。

const WARN_RED := Color(0.95, 0.10, 0.16)
const MILK_GOLD := Color(1.0, 0.84, 0.24)
const SHY_PINK := Color(1.0, 0.32, 0.52)
const STAND_TINT := Color(0.55, 0.78, 1.0)


# ===================== 精确几何判定工具（预警 = 判定） =====================

## 点到 XZ 平面线段的最短距离
static func dist_point_to_seg_xz(point: Vector3, seg_a: Vector3, seg_b: Vector3) -> float:
	var a := Vector2(seg_a.x, seg_a.z)
	var b := Vector2(seg_b.x, seg_b.z)
	var p := Vector2(point.x, point.z)
	var ab := b - a
	var len_sq := ab.length_squared()
	if len_sq <= 0.00001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	return p.distance_to(a + ab * t)


## 胶囊体判定（飞踢路径）
static func point_in_capsule_xz(point: Vector3, seg_a: Vector3, seg_b: Vector3, radius: float) -> bool:
	return dist_point_to_seg_xz(point, seg_a, seg_b) <= radius


## 有向长方形判定（下腰倒爬，局部坐标 fwd ∈ [len_start, len_end], |right| <= width * 0.5）
static func point_in_rect_xz(point: Vector3, origin: Vector3, dir_xz: Vector3, width: float, len_start: float, len_end: float) -> bool:
	var fwd := Vector2(dir_xz.x, dir_xz.z)
	if fwd.length_squared() <= 0.0001:
		fwd = Vector2(0.0, 1.0)
	else:
		fwd = fwd.normalized()
	var right := Vector2(fwd.y, -fwd.x)
	var rel := Vector2(point.x - origin.x, point.z - origin.z)
	var proj_f := rel.dot(fwd)
	var proj_r := absf(rel.dot(right))
	return proj_f >= len_start and proj_f <= len_end and proj_r <= width * 0.5


## 蛇形扭动参数化曲线点 P(s)
static func wave_point(origin: Vector3, dir_xz: Vector3, s: float, freq: float, amp: float) -> Vector3:
	var fwd := Vector3(dir_xz.x, 0.0, dir_xz.z)
	fwd = fwd.normalized() if fwd.length_squared() > 0.0001 else Vector3(0.0, 0.0, 1.0)
	var right := Vector3(-fwd.z, 0.0, fwd.x)
	return Vector3(origin.x, origin.y, origin.z) + fwd * s + right * (sin(s * freq) * amp)


## 点是否落在蛇形波浪预警带内（沿 P(s) 离散折线胶囊带精确检测）
static func point_in_wave_xz(point: Vector3, origin: Vector3, dir_xz: Vector3, s_start: float, s_end: float, freq: float, amp: float, half_width: float) -> bool:
	var span := maxf(0.0, s_end - s_start)
	if span <= 0.05:
		var p0 := wave_point(origin, dir_xz, s_start, freq, amp)
		return Vector2(point.x - p0.x, point.z - p0.z).length() <= half_width
	var steps := maxi(4, int(ceilf(span / 0.65)))
	var prev := wave_point(origin, dir_xz, s_start, freq, amp)
	for i: int in range(1, steps + 1):
		var s := lerpf(s_start, s_end, float(i) / float(steps))
		var cur := wave_point(origin, dir_xz, s, freq, amp)
		if dist_point_to_seg_xz(point, prev, cur) <= half_width:
			return true
		prev = cur
	return false


## 圆形判定（就是你、害羞挥手落点）
static func point_in_circle_xz(point: Vector3, center: Vector3, radius: float) -> bool:
	return Vector2(point.x - center.x, point.z - center.z).length() <= radius


## 扇形判定（西格玛冲锋、奶猫暗袭、奶茶泼洒）
static func point_in_cone_xz(point: Vector3, origin: Vector3, dir_xz: Vector3, radius: float, half_deg: float) -> bool:
	var rel := Vector2(point.x - origin.x, point.z - origin.z)
	var dist := rel.length()
	if dist > radius:
		return false
	if dist <= 0.35:
		return true
	var fwd := Vector2(dir_xz.x, dir_xz.z)
	fwd = fwd.normalized() if fwd.length_squared() > 0.0001 else Vector2(0.0, 1.0)
	var ang := absf(fwd.angle_to(rel / dist))
	return ang <= deg_to_rad(half_deg)


## 带安全缺口的圆环判定（冤家绕圈：距中心在 [r_inner, r_outer] 内且不在安全缺口角内）
static func point_in_ring_gap_xz(point: Vector3, center: Vector3, r_inner: float, r_outer: float, gap_angle: float, gap_half_rad: float) -> bool:
	var rel := Vector2(point.x - center.x, point.z - center.z)
	var dist := rel.length()
	if dist < r_inner or dist > r_outer:
		return false
	var ang := atan2(rel.y, rel.x)
	var diff := absf(wrapf(ang - gap_angle, -PI, PI))
	return diff > gap_half_rad


# ===================== 地面预警节点 1：长方形预警（下腰倒爬） =====================

class RectWarningNode extends DangerZone:
	var _duration: float = 0.72
	var _width: float = 4.4
	var _length: float = 13.0

	func setup_rect(p_width: float, p_length: float, p_dir_xz: Vector3, p_dur: float, p_color: Color = WARN_RED) -> void:
		_width = maxf(p_width, 1.0)
		_length = maxf(p_length, 2.0)
		_duration = maxf(p_dur, 0.15)
		rotation = Vector3(0.0, atan2(p_dir_xz.x, p_dir_xz.z), 0.0)
		make(Shape.RECT, {"width": _width, "length": _length}, _duration, p_color)


# ===================== 地面预警节点 2：蛇形波浪带预警（蛇形扭动） =====================

class WavePathWarningNode extends Node3D:
	var _age: float = 0.0
	var _duration: float = 0.74
	var _length: float = 13.5
	var _half_w: float = 1.3
	var _freq: float = 0.78
	var _amp: float = 2.15
	var _col: Color = WARN_RED
	var _fill_mesh: MeshInstance3D = null
	var _fill_mat: StandardMaterial3D = null
	var _rail_mat: StandardMaterial3D = null
	var _segs: int = 34

	func setup_wave_path(p_length: float, p_width: float, p_dir_xz: Vector3, p_freq: float, p_amp: float, p_dur: float, p_color: Color = WARN_RED) -> void:
		_length = maxf(p_length, 2.0)
		_half_w = maxf(p_width * 0.5, 0.45)
		_freq = p_freq
		_amp = p_amp
		_duration = maxf(p_dur, 0.15)
		_col = p_color
		var yaw: float = atan2(p_dir_xz.x, p_dir_xz.z)
		rotation = Vector3(0.0, yaw, 0.0)

		# 完整波浪半透明红底带
		var base := MeshInstance3D.new()
		base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		base.mesh = _build_ribbon_mesh(_length, _half_w, _freq, _amp, _segs, 1.0)
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(_col.r, _col.g, _col.b, 0.07)
		bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		bmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		base.material_override = bmat
		add_child(base)

		# 两侧亮红轮廓边轨
		var rails := MeshInstance3D.new()
		rails.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rails.mesh = _build_rails_mesh(_length, _half_w, 0.09, _freq, _amp, _segs)
		rails.position = Vector3(0.0, 0.016, 0.0)
		_rail_mat = StandardMaterial3D.new()
		_rail_mat.albedo_color = Color(_col.r, _col.g, _col.b, 0.9)
		_rail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_rail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_rail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		rails.material_override = _rail_mat
		add_child(rails)

		# 动态充能推进红带（用少量分段按进度更新，帧率友好）
		_fill_mesh = MeshInstance3D.new()
		_fill_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_fill_mesh.position = Vector3(0.0, 0.010, 0.0)
		_fill_mat = StandardMaterial3D.new()
		_fill_mat.albedo_color = Color(_col.r, _col.g, _col.b, 0.50)
		_fill_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_fill_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_fill_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_fill_mesh.material_override = _fill_mat
		_fill_mesh.mesh = _build_ribbon_mesh(_length, _half_w * 0.88, _freq, _amp, _segs, 0.08)
		add_child(_fill_mesh)

	var _last_bucket: int = -1

	func _process(delta: float) -> void:
		_age += delta
		var p: float = clampf(_age / _duration, 0.0, 1.0)
		var bucket := int(floorf(p * 18.0))
		if bucket != _last_bucket and _fill_mesh != null:
			_last_bucket = bucket
			_fill_mesh.mesh = _build_ribbon_mesh(_length, _half_w * 0.88, _freq, _amp, _segs, maxf(0.06, p))
		if _fill_mat != null:
			_fill_mat.albedo_color = Color(_col.r, _col.g, _col.b, lerpf(0.15, 0.34, p))

	# 局部坐标系（+Z 为主方向，+X 为右偏方向；注意 wave_point 在世界空间右偏为 (-fwd.z, 0, fwd.x)，
	# 绕 Y 旋转 atan2(fwd.x, fwd.z) 后局部 +X = (cos(yaw), 0, -sin(yaw)) = (fwd.z, 0, -fwd.x) = -right，
	# 因此局部偏移取 -sin(s*freq)*amp 才能与 wave_point 的世界曲线完全重合！）
	static func _local_wave_pos(s: float, freq: float, amp: float) -> Vector3:
		return Vector3(-sin(s * freq) * amp, 0.0, s)

	static func _local_wave_normal(s: float, freq: float, amp: float) -> Vector3:
		var dx_ds: float = -cos(s * freq) * amp * freq
		var tan_v := Vector3(dx_ds, 0.0, 1.0).normalized()
		return Vector3(tan_v.z, 0.0, -tan_v.x)

	static func _build_ribbon_mesh(length: float, half_w: float, freq: float, amp: float, segs: int, frac: float) -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var max_s: float = length * clampf(frac, 0.02, 1.0)
		var n: int = maxi(2, int(ceilf(float(segs) * frac)))
		for i: int in range(n):
			var s0: float = max_s * float(i) / float(n)
			var s1: float = max_s * float(i + 1) / float(n)
			var c0 := _local_wave_pos(s0, freq, amp)
			var c1 := _local_wave_pos(s1, freq, amp)
			var n0 := _local_wave_normal(s0, freq, amp) * half_w
			var n1 := _local_wave_normal(s1, freq, amp) * half_w
			var l0 := c0 - n0
			var r0 := c0 + n0
			var l1 := c1 - n1
			var r1 := c1 + n1
			st.add_vertex(l0); st.add_vertex(r0); st.add_vertex(r1)
			st.add_vertex(l0); st.add_vertex(r1); st.add_vertex(l1)
		return st.commit()

	static func _build_rails_mesh(length: float, half_w: float, rail_w: float, freq: float, amp: float, segs: int) -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for side_sign: float in [-1.0, 1.0]:
			var inner_off: float = (half_w - rail_w * 0.5) * side_sign
			var outer_off: float = (half_w + rail_w * 0.5) * side_sign
			for i: int in range(segs):
				var s0: float = length * float(i) / float(segs)
				var s1: float = length * float(i + 1) / float(segs)
				var c0 := _local_wave_pos(s0, freq, amp)
				var c1 := _local_wave_pos(s1, freq, amp)
				var n0 := _local_wave_normal(s0, freq, amp)
				var n1 := _local_wave_normal(s1, freq, amp)
				var a0 := c0 + n0 * inner_off
				var b0 := c0 + n0 * outer_off
				var a1 := c1 + n1 * inner_off
				var b1 := c1 + n1 * outer_off
				st.add_vertex(a0); st.add_vertex(b0); st.add_vertex(b1)
				st.add_vertex(a0); st.add_vertex(b1); st.add_vertex(a1)
		return st.commit()


# ===================== 地面预警节点 3：弹幕瞄准扇形 + 激光线（比划比划） =====================

class AimFanWarningNode extends DangerZone:
	# 只画弹幕会扫到的扇形；每颗子弹一根激光线太花，子弹飞出来自己看得见
	var _duration: float = 0.66

	func setup_aim_fan(p_range: float, p_half_deg: float, p_dir_xz: Vector3, _p_bullet_count: int, p_dur: float, p_color: Color = WARN_RED) -> void:
		_duration = maxf(p_dur, 0.15)
		rotation = Vector3(0.0, atan2(p_dir_xz.x, p_dir_xz.z), 0.0)
		make(Shape.CONE, {"radius": p_range, "half_angle": deg_to_rad(p_half_deg)}, _duration, p_color)


# ===================== 地面预警节点 4：带安全缺口的收缩圆环（冤家绕圈） =====================

class RingGapWarningNode extends Node3D:
	var _age: float = 0.0
	var _duration: float = 1.0
	var _radius: float = 6.8
	var _band_half: float = 0.9
	var _gap_angle: float = 0.0
	var _gap_half_rad: float = 0.62
	var _col: Color = WARN_RED
	var _mesh_inst: MeshInstance3D = null
	var _mat: StandardMaterial3D = null
	var _gap_inst: MeshInstance3D = null
	var _gap_mat: StandardMaterial3D = null

	func setup_ring_gap(p_radius: float, p_band_half: float, p_gap_angle: float, p_gap_half_rad: float, p_dur: float, p_color: Color = WARN_RED) -> void:
		_radius = maxf(p_radius, 1.2)
		_band_half = maxf(p_band_half, 0.35)
		_gap_angle = p_gap_angle
		_gap_half_rad = clampf(p_gap_half_rad, 0.2, 1.4)
		_duration = maxf(p_dur, 0.15)
		_col = p_color

		_mesh_inst = MeshInstance3D.new()
		_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mat = StandardMaterial3D.new()
		_mat.albedo_color = Color(_col.r, _col.g, _col.b, 0.34)
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_mesh_inst.material_override = _mat
		add_child(_mesh_inst)

		# 安全缺口提示绿色高亮弧段
		_gap_inst = MeshInstance3D.new()
		_gap_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_gap_mat = StandardMaterial3D.new()
		_gap_mat.albedo_color = Color(0.24, 0.96, 0.56, 0.42)
		_gap_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_gap_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_gap_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_gap_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_gap_inst.material_override = _gap_mat
		add_child(_gap_inst)
		_rebuild_meshes()

	func set_ring_radius(new_r: float) -> void:
		_radius = maxf(new_r, 1.0)
		_rebuild_meshes()

	func _rebuild_meshes() -> void:
		if _mesh_inst != null:
			var r_in := maxf(0.35, _radius - _band_half)
			var r_out := _radius + _band_half
			_mesh_inst.mesh = _build_arc_mesh(r_in, r_out, _gap_angle + _gap_half_rad, _gap_angle + TAU - _gap_half_rad, 36)
		if _gap_inst != null:
			var r_in2 := maxf(0.35, _radius - _band_half * 0.45)
			var r_out2 := _radius + _band_half * 0.45
			_gap_inst.mesh = _build_arc_mesh(r_in2, r_out2, _gap_angle - _gap_half_rad, _gap_angle + _gap_half_rad, 10)

	static func _build_arc_mesh(r_in: float, r_out: float, a_start: float, a_end: float, segs: int) -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i: int in range(segs):
			var a0 := lerpf(a_start, a_end, float(i) / float(segs))
			var a1 := lerpf(a_start, a_end, float(i + 1) / float(segs))
			var i0 := Vector3(cos(a0) * r_in, 0.0, sin(a0) * r_in)
			var o0 := Vector3(cos(a0) * r_out, 0.0, sin(a0) * r_out)
			var i1 := Vector3(cos(a1) * r_in, 0.0, sin(a1) * r_in)
			var o1 := Vector3(cos(a1) * r_out, 0.0, sin(a1) * r_out)
			st.add_vertex(i0); st.add_vertex(o0); st.add_vertex(o1)
			st.add_vertex(i0); st.add_vertex(o1); st.add_vertex(i1)
		return st.commit()


# ===================== 高速出招残影（一/二/三阶段通用） =====================

class AfterimageGhost extends Node3D:
	var _age: float = 0.0
	var _lifetime: float = 0.28
	var _base_alpha: float = 0.42
	var _sprite: Sprite3D = null
	var _tint: Color = MILK_GOLD

	func setup_ghost(src_pivot: Node3D, src_sprite: Sprite3D, tint: Color, alpha: float, lifetime: float) -> void:
		_tint = tint
		_base_alpha = alpha
		_lifetime = maxf(lifetime, 0.08)
		if NaiSkin.ghost(src_sprite, get_parent() as Node3D, tint, _lifetime):
			queue_free()
			return
		global_transform = src_pivot.global_transform
		_sprite = Sprite3D.new()
		_sprite.texture = src_sprite.texture
		_sprite.pixel_size = src_sprite.pixel_size
		_sprite.flip_h = src_sprite.flip_h
		_sprite.centered = true
		_sprite.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		_sprite.shaded = false
		_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_sprite.render_priority = 4
		_sprite.position = src_sprite.position
		_sprite.modulate = Color(_tint.r, _tint.g, _tint.b, _base_alpha)
		add_child(_sprite)

	func _process(delta: float) -> void:
		_age += delta
		var t: float = clampf(_age / _lifetime, 0.0, 1.0)
		if _sprite != null:
			var fade: float = (1.0 - t) * (1.0 - t)
			_sprite.modulate = Color(_tint.r, _tint.g, _tint.b, _base_alpha * fade)
		if t >= 1.0:
			queue_free()
