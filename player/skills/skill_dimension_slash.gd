class_name SkillDimensionSlash
extends SkillBase

# 7. 收刀·次元斩（大招）：
# 按下后时间缩放到 0.05（复用 FX.set_time_scale_override），1.2 秒真实时间内在屏幕上依次刷出 36 道斩痕；
# 玩家背过身慢慢收刀，“咔”一声（metal_hit + glass_break）恢复时间，所有斩线同时炸开；
# 屏幕内所有警察受巨额伤害，所有 Boss 也生效（仅吃 30%），屏幕内所有带甲目标直接破甲，所有可破坏物受重击。
# 节点预算控制：全屏斩线用单个 CanvasLayer + Control._draw 绘制，辅以少量 3D 斩痕，总新增节点 < 30（远低于 120）。

class SlashOverlayControl extends Control:
	# 四道贯穿画面的大口子 + 每个敌人身上一道短的。刷出来之后只留一根发丝细线，不挡画面
	const BIG := 4
	const GROW_SEC := 0.06
	var lines: Array[Dictionary] = [] # a, b, width, age, big
	var burst_progress: float = -1.0 # <0 蓄积中, >=0 炸开淡出 (0..1)
	var main := Color.RED
	var edge := Color.WHITE
	var screen: ColorRect
	var _cuts: Array[Vector4] = []

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func shade(key: String, v: Variant) -> void:
		if is_instance_valid(screen):
			(screen.material as ShaderMaterial).set_shader_parameter(key, v)

	func add_big(vp: Vector2, focus: Vector2) -> void:
		var i: int = _cuts.size()
		var ang: float = [-0.42, 0.95, 0.16, -1.12][i % 4] + randf_range(-0.08, 0.08)
		var dir := Vector2(cos(ang), sin(ang))
		var mid: Vector2 = focus.lerp(vp * 0.5, 0.35) + dir.orthogonal() * vp.y * float([0.10, -0.12, -0.20, 0.18][i % 4])
		var hl: float = vp.x * 0.75
		_cuts.append(Vector4(mid.x / vp.x, mid.y / vp.y, dir.x, dir.y))
		shade("cuts", _cuts + ([Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO] as Array[Vector4]).slice(_cuts.size()))
		shade("n", _cuts.size())
		shade("aspect", vp.x / maxf(vp.y, 1.0))
		if i % 2 == 1:
			hl = -hl
		lines.append({"a": mid - dir * hl, "b": mid + dir * hl, "width": 15.0, "age": 0.0, "big": true})

	func add_small(at: Vector2, vp: Vector2) -> void:
		var ang: float = float(lines.size()) * 2.39996 + randf_range(-0.25, 0.25)
		var dir := Vector2(cos(ang), sin(ang) * 0.8)
		var hl: float = vp.y * randf_range(0.10, 0.17)
		lines.append({"a": at - dir * hl, "b": at + dir * hl, "width": 8.0, "age": 0.0, "big": false})

	func advance(real_dt: float) -> void:
		for ln: Dictionary in lines:
			ln["age"] = float(ln["age"]) + real_dt
		queue_redraw()

	func _blade(a: Vector2, b: Vector2, half_w: float, col: Color) -> void:
		if half_w < 0.3 or a.distance_squared_to(b) < 4.0:
			return
		var nrm: Vector2 = (b - a).normalized().orthogonal() * half_w
		draw_colored_polygon(PackedVector2Array([a, a.lerp(b, 0.35) + nrm, a.lerp(b, 0.62) + nrm, b, a.lerp(b, 0.62) - nrm, a.lerp(b, 0.35) - nrm]), col)

	func _draw() -> void:
		var is_burst: bool = burst_progress >= 0.0
		var fade: float = 1.0 - clampf(burst_progress, 0.0, 1.0)
		for ln: Dictionary in lines:
			var pa: Vector2 = ln["a"]
			var pb: Vector2 = ln["b"]
			var hw: float = float(ln["width"]) * 0.5
			var g: float = clampf(float(ln["age"]) / GROW_SEC, 0.0, 1.0)
			pb = pa.lerp(pb, g)
			if is_burst:
				var open: float = hw * (0.8 + 2.4 * sin(minf(burst_progress * 3.0, 1.0) * PI * 0.5)) * pow(fade, 1.8)
				_blade(pa, pb, open * 1.9, Color(main, 0.55 * fade))
				_blade(pa, pb, open, Color(edge, minf(1.0, fade * 1.8)))
			else:
				# 划过的一瞬最粗最亮，随后收成一根细线
				var k: float = clampf((float(ln["age"]) - GROW_SEC) / 0.16, 0.0, 1.0)
				_blade(pa, pb, hw * lerpf(1.7, 0.34, k), Color(main, lerpf(0.75, 0.9, k)))
				_blade(pa, pb, maxf(hw * lerpf(1.0, 0.15, k), 0.9), edge)


var _real_elapsed: float = 0.0
var _burst_elapsed: float = 0.0
var _detonated: bool = false
var _time_locked: bool = false
var _lines_added: int = 0
var _sfx_accum: float = 0.0
var _overlay_layer: CanvasLayer = null
var _overlay_ctrl: SlashOverlayControl = null
var _sheathe_glint: MeshInstance3D = null
var _gather: Vector3 = Vector3.ZERO


const SCREEN_CUT: Shader = preload("res://fx/hero/screen_cut.gdshader")
var _marks: Array[Vector2] = [] # 屏幕上的敌人，每个挨一道
var _small: int = 0


func _screen_of(at: Vector3, vp: Vector2) -> Vector2:
	var cam: Camera3D = get_viewport().get_camera_3d()
	return cam.unproject_position(at) if cam != null else vp * 0.5


func _pick_marks() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	for g: StringName in [&"maodie_boss", &"tanks", &"police_mechs", &"helicopters", &"police"]:
		for v: Variant in get_tree().get_nodes_in_group(g):
			if _marks.size() >= 10 or not is_instance_valid(v) or not (v is Node3D):
				continue
			var at: Vector3 = (v as Node3D).global_position + Vector3(0.0, 1.0, 0.0)
			if is_point_on_screen(at):
				_marks.append(_screen_of(at, vp))


func locks_player_movement() -> bool:
	return not _detonated


func start(aim_pos: Vector3, _aim_dir: Vector3) -> void:
	if not is_instance_valid(player):
		finish()
		return
	_gather = player.global_position + (aim_pos - player.global_position).limit_length(6.0)
	# 玩家背过身慢慢收刀
	player.set_facing_from_dir(Vector3(0.0, 0.0, -1.0))

	# 使用项目统一的 FX.set_time_scale_override 切到 0.05 极慢时间
	FX.set_time_scale_override(true, Tuning.SKILL_SLASH_TIME_SCALE)
	_time_locked = true

	_overlay_layer = CanvasLayer.new()
	_overlay_layer.name = "SkillDimensionSlashLayer"
	_overlay_layer.layer = 14
	_overlay_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_overlay_layer)
	track_vfx(_overlay_layer)

	_overlay_ctrl = SlashOverlayControl.new()
	_overlay_ctrl.name = "SlashLinesDraw"
	_overlay_ctrl.main = HeroFx.cols("dusk")[0]
	_overlay_ctrl.edge = HeroFx.pal("storm")[4]
	var scr := ColorRect.new()
	scr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = SCREEN_CUT
	scr.material = sm
	_overlay_layer.add_child(scr)
	_overlay_ctrl.screen = scr
	_pick_marks()
	_overlay_layer.add_child(_overlay_ctrl)

	var parent: Node3D = get_vfx_parent()
	if parent != null:
		_sheathe_glint = MeshInstance3D.new()
		_sheathe_glint.name = "SheatheGlint"
		_sheathe_glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var box := BoxMesh.new()
		box.size = Vector3(1.15, 0.08, 0.08)
		_sheathe_glint.mesh = box
		var gmat := StandardMaterial3D.new()
		gmat.albedo_color = Color(0.95, 0.98, 1.0, 0.95)
		gmat.emission_enabled = true
		gmat.emission = Color(0.75, 0.92, 1.0)
		gmat.emission_energy_multiplier = 5.0
		gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_sheathe_glint.material_override = gmat
		parent.add_child(_sheathe_glint)
		_sheathe_glint.global_position = player.global_position + Vector3(0.35, 1.15, 0.0)
		track_vfx(_sheathe_glint)

	SFX.play("katana_slash", 1.2, 1.15)


func step(delta: float, unscaled_dt: float) -> void:
	if not is_instance_valid(player):
		abort()
		return

	if not _detonated:
		var dt_real: float = maxf(unscaled_dt, 0.001)
		_real_elapsed += dt_real
		_sfx_accum += dt_real

		var dur: float = maxf(Tuning.SKILL_SLASH_DURATION, 0.2)
		if branch == "a":
			pull_police(_gather, 24.0, Tuning.UPT_SLASH_PULL_SPEED * dt_real, 1.6)
		# 越切越快：先是大口子，后面一串落在敌人身上
		var total: int = SlashOverlayControl.BIG + _marks.size()
		var target_lines: int = mini(total, int(ceilf(pow(clampf(_real_elapsed / (dur * 0.82), 0.0, 1.0), 1.5) * float(total))))
		if is_instance_valid(_overlay_ctrl):
			_overlay_ctrl.shade("dark", clampf(_real_elapsed / 0.18, 0.0, 1.0) * 0.72)
		var vp_sz: Vector2 = Vector2(1280.0, 720.0)
		if get_viewport() != null:
			var rsz: Vector2 = get_viewport().get_visible_rect().size
			if rsz.x > 10.0 and rsz.y > 10.0:
				vp_sz = rsz

		while _lines_added < target_lines:
			_lines_added += 1
			if is_instance_valid(_overlay_ctrl):
				if _lines_added <= _marks.size() and _lines_added % 3 != 0 or _lines_added > _marks.size() + SlashOverlayControl.BIG:
					_overlay_ctrl.add_small(_marks[_small % _marks.size()], vp_sz)
					_small += 1
				elif _overlay_ctrl._cuts.size() < SlashOverlayControl.BIG:
					_overlay_ctrl.add_big(vp_sz, _screen_of(player.global_position + Vector3.UP, vp_sz))
				elif not _marks.is_empty():
					_overlay_ctrl.add_small(_marks[_small % _marks.size()], vp_sz)
					_small += 1
			if _sfx_accum >= 0.09:
				_sfx_accum = 0.0
				SFX.play("katana_slash", -4.5, randf_range(0.95, 1.48))

		if is_instance_valid(_overlay_ctrl):
			_overlay_ctrl.advance(dt_real)

		if is_instance_valid(_sheathe_glint):
			var p: float = clampf(_real_elapsed / dur, 0.0, 1.0)
			_sheathe_glint.global_position = player.global_position + Vector3(0.35, 1.15, 0.0)
			_sheathe_glint.rotation.z = lerpf(-0.55, 0.25, p)
			var glint_sc: float = 0.4 + 1.8 * pow(p, 3.0)
			_sheathe_glint.scale = Vector3(glint_sc, 1.0, 1.0)

		if _real_elapsed >= dur:
			_detonate_slashes()
		return

	# 炸开淡出收尾（0.35s）
	_burst_elapsed += maxf(delta, unscaled_dt)
	var bt: float = clampf(_burst_elapsed / 0.35, 0.0, 1.0)
	if is_instance_valid(_overlay_ctrl):
		_overlay_ctrl.burst_progress = bt
		_overlay_ctrl.shade("dark", (1.0 - bt) * 0.5)
		_overlay_ctrl.shade("amp", 0.030 * minf(bt * 9.0, 1.0) * pow(1.0 - bt, 1.6))
		_overlay_ctrl.queue_redraw()
	if bt >= 1.0:
		cleanup_owned_vfx()
		finish()


func _detonate_slashes() -> void:
	_detonated = true
	if _time_locked:
		_time_locked = false
		FX.force_restore_time_scale()

	# “咔”一声：metal_hit + glass_break
	SFX.play("metal_hit", 2.0, 1.25)
	SFX.play("glass_break", 2.0, 1.05)
	FX.add_trauma(Tuning.SKILL_SLASH_SHAKE)
	RunState.emit_noise(220.0, player.global_position)

	if is_instance_valid(_sheathe_glint):
		_sheathe_glint.visible = false
	if is_instance_valid(_overlay_ctrl):
		_overlay_ctrl.burst_progress = 0.0
		_overlay_ctrl.queue_redraw()

	var full_dmg: int = scaled_damage(roundi(float(Tuning.SKILL_SLASH_DAMAGE) * (Tuning.UPT_SLASH_PULL_DMG if branch == "a" else 1.0)))
	if branch == "b":
		spawn_linger("echo", player.global_position, {"life": Tuning.UPT_SLASH_ECHO_SEC})
	var boss_mult: float = Tuning.SKILL_SLASH_BOSS_MULT
	var prop_dmg: int = Tuning.SKILL_SLASH_PROP_DAMAGE
	var tree: SceneTree = get_tree()
	if tree == null:
		return

	# 1. 屏幕内所有警察：巨额伤害 + 直接破盾
	for p_v: Variant in tree.get_nodes_in_group(&"police").duplicate():
		if not is_instance_valid(p_v) or not (p_v is Police) or (p_v as Node).is_queued_for_deletion():
			continue
		var cop: Police = p_v as Police
		if cop.is_dead():
			continue
		if not is_point_on_screen(cop.global_position + Vector3(0.0, 0.9, 0.0)):
			continue
		var out_d: Vector3 = get_flat_dir(player.global_position, cop.global_position)
		hit_police(cop, out_d, full_dmg, 6.5, 2.0, 0, true, "次元斩!", Color(0.88, 0.96, 1.0), "katana_slash", true)

	# 2. 屏幕内所有 Boss（耄耋/课本/奶蛙/装甲车/直升机/机甲）：仅吃 30% 伤害 + 所有带甲目标直接破甲！
	for grp: StringName in [&"maodie_boss", &"tanks", &"police_mechs", &"helicopters"]:
		for b_v: Variant in tree.get_nodes_in_group(grp).duplicate():
			if not is_instance_valid(b_v) or not (b_v is Node3D) or (b_v as Node).is_queued_for_deletion():
				continue
			var b3d: Node3D = b_v as Node3D
			if not is_point_on_screen(b3d.global_position + Vector3(0.0, 1.2, 0.0)):
				continue
			var out_b: Vector3 = get_flat_dir(player.global_position, b3d.global_position)
			hit_single_boss(b3d, out_b, full_dmg, "次元斩", 0, true, boss_mult)

	# 3. 屏幕内所有可破坏物与墙板受重击
	for node_v: Variant in tree.get_nodes_in_group(&"breakables").duplicate():
		if not is_instance_valid(node_v) or not (node_v is Breakable):
			continue
		var b: Breakable = node_v as Breakable
		if b.is_broken() or not is_point_on_screen(b.global_position):
			continue
		var was_b: bool = b.is_broken()
		var out_p: Vector3 = get_flat_dir(player.global_position, b.global_position)
		b.take_hit(prop_dmg, out_p, b.global_position, false, 3.2, true)
		if not was_b and b.is_broken():
			stat_broke += 1

	for w_v: Variant in tree.get_nodes_in_group(&"wall_panels").duplicate():
		if not is_instance_valid(w_v) or not (w_v is Node3D):
			continue
		var wp: Node3D = w_v as Node3D
		if not wp.has_method("is_broken") or bool(wp.call("is_broken")):
			continue
		var wc: Vector3 = wp.call("get_world_center") as Vector3
		if not is_point_on_screen(wc):
			continue
		var out_w: Vector3 = get_flat_dir(player.global_position, wc)
		if bool(wp.call("take_hit", prop_dmg, out_w, wc, false, true, true)):
			stat_broke += 1

	# 顺带清理屏幕内无人机与重创水枪车
	for dr_v: Variant in tree.get_nodes_in_group(&"suicide_drones").duplicate():
		if is_instance_valid(dr_v) and dr_v is Node3D and is_point_on_screen((dr_v as Node3D).global_position):
			if dr_v.has_method("crash_destroy"):
				dr_v.call("crash_destroy")
				stat_hit += 1
	for wt_v: Variant in tree.get_nodes_in_group(&"water_trucks").duplicate():
		if is_instance_valid(wt_v) and wt_v is Node3D and is_point_on_screen((wt_v as Node3D).global_position):
			if wt_v.has_method("take_player_damage"):
				wt_v.call("take_player_damage", maxi(10, int(roundf(float(full_dmg) * 0.30))), (wt_v as Node3D).global_position + Vector3(0.0, 1.2, 0.0), "skill_dimension_slash")
				stat_hit += 1


func abort() -> void:
	if _time_locked:
		_time_locked = false
		FX.force_restore_time_scale()
	super.abort()
