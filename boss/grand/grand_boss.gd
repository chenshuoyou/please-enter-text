class_name GrandBoss
extends ExtraBossBase
## 关底大 Boss 的底子：比普通 Boss 多了「大招」（血量掉到 78%、50%、22% 时各放一次），以及更隆重的死法。
## 子类写 _choose / _attack / _ultimate。

const C := Vector3.ZERO # 擂台中心
const HW := 18.0
const HD := 13.0

var ult_marks: Array[float] = [0.78, 0.50, 0.22]
var ult_name: String = ""
var ult_sub: String = "大招"
var _ult_ready: bool = false
var ult_gap: int = 3 # 两次大招之间至少先出几个普通招：玩家输出高时血掉得快，不隔开就会一场接一场全是大招
var _since_ult: int = 1

# 走位：平时绕着人走，远程招边走边放，每隔一两招换个位置再打；只有打完喘气那一下站住，那是给玩家的破绽
var roams: bool = true
var rage_walk: bool = false # 二阶段连走路都是发怒的样子
var _side: float = 1.0 # 往哪边绕
var _side_left: float = 1.5
var _side_cd: float = 0.0
var _strafe_left: float = 0.0
var _strafe_speed: float = 0.0
var _stay: int = 0 # 连着几招没挪过窝
var _stay_at: Vector3 = Vector3.ZERO
var _real_last: String = ""


func _ready() -> void:
	super._ready()
	punch = 1.3
	tempo = maxf(0.52, 0.72 - 0.05 * StageRun.index) # 招和招之间歇得更短，越往后越紧
	(_shadow.material_override as StandardMaterial3D).albedo_color.a = 0.26


# === 子类要写的 ===
func _choose(_dist_to_player: float) -> String:
	return ""


func _attack(_id: String) -> void:
	_finish(0.6)


func _ultimate() -> void:
	_finish(0.6)


func _choose_attack(dist: float) -> String:
	if _ult_ready and _since_ult >= ult_gap:
		return "ult"
	if _flat_dist(global_position, _stay_at) > 4.0:
		_stay = 0
		_stay_at = global_position
	_stay += 1
	if roams and _stay >= 2 and randf() < 0.75:
		return "travel"
	return _choose(dist)


func _start_attack(id: String) -> void:
	_strafe_left = 0.0
	if OS.get_cmdline_user_args().has("--boss-log"):
		print("[boss-log] %s p%d %s t=%.1f hp=%d 位置=(%.0f,%.0f)" % [src_prefix, phase, id, Time.get_ticks_msec() * 0.001, hp, global_position.x, global_position.z])
	if id == "travel":
		_last_attack = _real_last
		_stay = 0
		_travel(_travel_spot(5.0, 8.0))
		return
	_real_last = id
	_since_ult = 0 if id == "ult" else _since_ult + 1
	if id != "ult":
		_attack(id)
		return
	_ult_ready = false
	_banner(ult_sub, ult_name)
	SFX.play("enemy_windup", 4.0, 0.6)
	FX.add_trauma(0.35)
	for i: int in range(4):
		_after(0.16 * i, func() -> void:
			FX.spawn_landing_ring(global_position, 2.0 + i * 1.5)
			FX.spawn_sparks(global_position + Vector3.UP * 2.0, Vector3.UP, 14, zone_tint))
	_after(1.1, _ultimate)


func take_damage(amount: int, hit_dir: Vector3, hit_pos: Vector3, source_label: String = "", is_heavy: bool = false) -> bool:
	var ok: bool = super.take_damage(amount, hit_dir, hit_pos, source_label, is_heavy)
	if ok and not ult_marks.is_empty() and float(hp) <= float(max_hp) * ult_marks[0]:
		ult_marks.pop_front()
		_ult_ready = true
	return ok


func _banner(small: String, big: String) -> void:
	var flow: Variant = _world.get("_stage_flow") if is_instance_valid(_world) else null
	if flow is StageFlow and is_instance_valid(flow):
		(flow as StageFlow).get_ui().show_warning(small, big)
	else:
		_say(big, 1.6)


## 死法：连环小爆 → 定格 → 大爆，碎成彩色方片飞走
func _die() -> void:
	if _state == State.DEAD:
		return
	_state = State.DEAD
	_clear_all()
	_air = 0.0
	FX.trigger_hitstop(0.22)
	FX.add_trauma(1.0)
	defeated.emit(global_position)
	var at: Vector3 = global_position
	var tw: Tween = create_tween()
	for i: int in range(6):
		tw.tween_callback(func() -> void:
			var p: Vector3 = at + Vector3(randf_range(-1.8, 1.8), randf_range(0.8, sprite_height * 0.8), 0.4)
			FX.spawn_sparks(p, Vector3.UP, 22, zone_tint)
			FX.spawn_dust(p, Vector3.UP, 8, zone_tint.lightened(0.4), Vector3(0.5, 0.5, 0.5))
			FX.add_trauma(0.35)
			_flash = 0.07
			_squash = 0.7
			SFX.play("sledge_slam", 0.0, 0.8 + 0.12 * i))
		tw.tween_interval(0.13)
	tw.tween_callback(func() -> void:
		FX.trigger_hitstop(0.18)
		FX.spawn_explosion_vfx(at + Vector3.UP * 1.5, 4.6, false)
		FX.spawn_landing_ring(at, 9.0)
		ArcanaFX.flash_light(get_parent() as Node3D, at + Vector3.UP * 2.5, zone_tint, 20.0, 18.0, 0.8)
		SFX.play("bomb_explode", 3.0, 0.8)
		SFX.play("glass_break", 3.0)
		_shatter(at)
		_sprite.visible = false
		if _rig != null: # 立体的身子也一起碎掉
			_pivot.visible = false
		_shadow.visible = false)
	tw.tween_interval(0.4)
	tw.tween_callback(queue_free)


## 整张图裂成三角碎片
func _shatter(at: Vector3) -> void:
	var tex: Texture2D = _sprite.texture
	if tex == null:
		return
	var h: float = float(tex.get_height()) * _sprite.pixel_size
	var w: float = float(tex.get_width()) * _sprite.pixel_size
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.render_priority = 8
	var nx: int = 6
	var ny: int = 5
	for y: int in range(ny):
		for x: int in range(nx):
			for half: int in range(2):
				var u0 := Vector2(float(x) / nx, float(y) / ny)
				var u1 := Vector2(float(x + 1) / nx, float(y + 1) / ny)
				var uv: Array = [u0, Vector2(u1.x, u0.y), u1] if half == 0 else [u0, u1, Vector2(u0.x, u1.y)]
				var mid: Vector2 = ((uv[0] as Vector2) + (uv[1] as Vector2) + (uv[2] as Vector2)) / 3.0
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				for q: Vector2 in uv:
					st.set_uv(q)
					st.add_vertex(Vector3((q.x - mid.x) * w, -(q.y - mid.y) * h, 0.0))
				var mi := MeshInstance3D.new()
				mi.mesh = st.commit()
				mi.material_override = m
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				get_parent().add_child(mi)
				mi.global_position = at + Vector3((mid.x - 0.5) * w, (1.0 - mid.y) * h, 0.0)
				var out := Vector3((mid.x - 0.5) * 9.0, randf_range(2.0, 6.0) + (0.5 - mid.y) * 5.0, randf_range(-3.0, 4.0))
				var to: Vector3 = mi.global_position + out
				var tw: Tween = mi.create_tween().set_parallel(true)
				var sec: float = randf_range(0.8, 1.3)
				tw.tween_property(mi, "global_position:x", to.x, sec).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
				tw.tween_property(mi, "global_position:z", to.z, sec).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
				tw.tween_property(mi, "global_position:y", 0.1, sec).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
				tw.tween_property(mi, "rotation", Vector3(randf() * 9.0, randf() * 9.0, randf() * 9.0), sec)
				tw.tween_property(mi, "scale", Vector3.ONE * 0.1, 0.25).set_delay(sec - 0.25)
				tw.chain().tween_callback(mi.queue_free)


# === 走位 ===
func _move_pose() -> String:
	return "rage" if phase == 2 and rage_walk else "run"


func _chase(delta: float) -> void:
	if not roams or _dist(_pp()) > keep_dist + 3.5:
		super._chase(delta)
		return
	_set_pose(_move_pose())
	_face(_pp())
	_roam(move_speed * (1.0 if phase == 2 else 0.8), keep_dist + 1.0, delta)
	_walk += delta * 9.0


## 绕着玩家走一步：保持 want 米远，顶到画框就换个方向
func _roam(speed: float, want: float, delta: float) -> void:
	_side_left -= delta
	_side_cd -= delta
	if _side_left <= 0.0:
		_side_left = randf_range(1.3, 2.6)
		if randf() < 0.5:
			_side = -_side
	var to: Vector3 = _dir_to(_pp())
	var v: Vector3 = Vector3(-to.z, 0, to.x) * _side + to * clampf((_dist(_pp()) - want) * 0.6, -1.2, 1.2)
	var next: Vector3 = _inside(global_position + v.normalized() * speed * delta, 1.2)
	if _side_cd <= 0.0 and _flat_dist(next, global_position) < speed * delta * 0.45:
		_side = -_side
		_side_cd = 0.8
		_side_left = 1.8
	global_position = next


## 接下来 sec 秒边放招边绕着走
func _strafe(speed: float, sec: float) -> void:
	_strafe_speed = speed
	_strafe_left = sec


func _tick_motion(delta: float) -> void:
	super._tick_motion(delta)
	if _strafe_left > 0.0 and _state == State.ATTACK and _motion.is_empty():
		_strafe_left -= delta
		_face(_pp())
		_roam(_strafe_speed, keep_dist + 2.5, delta)
		_walk += delta * 8.0


## 换到玩家的侧面或背后，离他 near~far 米
func _travel_spot(near: float, far: float) -> Vector3:
	var a0: float = atan2(global_position.x - _pp().x, global_position.z - _pp().z)
	var best: Vector3 = _inside(-_pp().normalized() * 6.0, 2.0)
	var best_d: float = 0.0
	for i: int in range(14):
		var a: float = a0 + (1.0 if randf() < 0.5 else -1.0) * randf_range(1.2, 2.8)
		var p: Vector3 = _inside(_pp() + Vector3(sin(a), 0, cos(a)) * randf_range(near, far), 2.0)
		var d: float = _flat_dist(p, _pp())
		if p.z - _pp().z > 3.0 and i < 11:
			continue # 少往镜头这边站：会挡住人，还会被血条盖住
		if d >= near - 0.3 and _flat_dist(p, global_position) > 4.0:
			return p
		if d > best_d:
			best_d = d
			best = p
	return best


## 换位置：每个 Boss 有自己的走法，默认是一个低低的侧跳
func _travel(to: Vector3) -> void:
	_set_pose(_move_pose())
	_move_to(to, 0.36, 1.3, _arrive, Color(1.0, 1.0, 1.0, 0.35))


## 到位了，马上接下一招
func _arrive() -> void:
	if _state == State.DEAD:
		return
	_set_pose("idle")
	_state = State.CHASE
	_timer = 0.12


# === 共用零件 ===
func _pp() -> Vector3:
	return _player.global_position


func _inside(p: Vector3, margin: float = 1.0) -> Vector3:
	return _ground(Vector3(clampf(p.x, -HW + margin, HW - margin), 0.0, clampf(p.z, -HD + margin, HD - margin)))


func _rand_spot(margin: float = 2.0) -> Vector3:
	return _ground(Vector3(randf_range(-HW + margin, HW - margin), 0.0, randf_range(-HD + margin, HD - margin)))


func _mesh(mesh: Mesh, col: Color, unshaded: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.85
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# 放进半透明阶段，免得被画风滤镜改色
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _box(size: Vector3, col: Color) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _mesh(b, col)


## 从天上掉一个东西到 at，正好 sec 秒后落地；落地伤害用同时画的预警
func _drop(node: Node3D, at: Vector3, sec: float, height: float = 15.0) -> void:
	_proj(node, at + Vector3.UP * height, {"vel": Vector3.DOWN * height / sec, "life": sec})


## 飞出去的大字
func _word(text: String, col: Color, fs: int = 150) -> Node3D:
	var root := Node3D.new()
	var l: Label3D = _label(text, col, INK, fs, 0.010)
	l.outline_size = 46
	root.add_child(l)
	return root


## 一条贴地的粗线，慢慢淡掉（铅笔印、粉笔印）
func _stroke(from: Vector3, dir: Vector3, length: float, width: float, col: Color, sec: float) -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(width, length)
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	m.render_priority = 0
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(mi)
	mi.global_position = _ground(from + dir * length * 0.5) + Vector3.UP * 0.05
	mi.rotation.y = atan2(-dir.x, -dir.z)
	var tw: Tween = mi.create_tween()
	tw.tween_interval(sec * 0.5)
	tw.tween_property(m, "albedo_color:a", 0.0, sec * 0.5)
	tw.tween_callback(mi.queue_free)


## 把主角往 to 拽
func _pull(to: Vector3, speed: float, delta: float) -> void:
	var v := Vector3(to.x - _pp().x, 0.0, to.z - _pp().z)
	if v.length() > 1.0:
		var p: Vector3 = _pp() + v.normalized() * speed * delta
		_player.global_position = Vector3(clampf(p.x, -HW + 0.8, HW - 0.8), p.y, clampf(p.z, -HD + 0.8, HD - 0.8))


## 全场大招：只有几个圆圈里是安全的（涨水时站荷叶、曝光时躲影子）
func _cover_round(cover_kind: int, count: int, sec: float, dmg: int, key: String, boom_sfx: String) -> void:
	var spots: Array[Vector3] = []
	for _try: int in range(60):
		var p: Vector3 = _rand_spot(3.6)
		var ok: bool = p.distance_to(global_position) > 4.0
		for q: Vector3 in spots:
			ok = ok and q.distance_to(p) > 8.0
		if ok:
			spots.append(p)
		if spots.size() >= count:
			break
	SFX.play("enemy_windup", 2.0, 0.5)
	var pm := PlaneMesh.new()
	pm.size = Vector2(HW * 2.0, HD * 2.0)
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = preload("res://boss/grand/safe_cover.gdshader")
	m.render_priority = 2
	var arr := PackedVector2Array([Vector2(999, 999), Vector2(999, 999), Vector2(999, 999)])
	for i: int in range(spots.size()):
		arr[i] = Vector2(spots[i].x, spots[i].z)
	m.set_shader_parameter("kind", cover_kind)
	m.set_shader_parameter("spots", arr)
	m.set_shader_parameter("spot_r", 2.9)
	if cover_kind == 0:
		m.set_shader_parameter("water_tex", load("res://stages/ground/monet_2.png"))
		m.set_shader_parameter("leaf_tex", load("res://boss/art_boss/fx_leaf.png"))
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(mi)
	mi.global_position = Vector3(0, 0.12, 0)
	_extras.append(mi)
	mi.create_tween().tween_method(func(k: float) -> void: m.set_shader_parameter("progress", k), 0.0, 1.0, sec)
	_after(sec, func() -> void:
		var safe: bool = false
		for q: Vector3 in spots:
			safe = safe or _flat_dist(q, _pp()) <= 3.1
		if not safe:
			_hit(dmg, global_position, key)
		FX.add_trauma(0.6)
		SFX.play(boom_sfx, 1.0, 0.7)
		m.set_shader_parameter("boom", 1.0)
		var tw: Tween = mi.create_tween()
		tw.tween_method(func(k: float) -> void: m.set_shader_parameter("fade", k), 1.0, 0.0, 0.3)
		tw.tween_callback(mi.queue_free))
