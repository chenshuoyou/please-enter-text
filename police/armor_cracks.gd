class_name ArmorCracks
extends RefCounted

# 每个目标单独累计命中，电锯余数和裂痕一起过期。
var stacks := 0
var hits := 0
var _saw := 0
var _decay := 0.0
var _spark := 0.0
var _mark: MeshInstance3D
var _ink: StandardMaterial3D
var _limit := 1


static var on_armor_broken: Callable = Callable()


static func break_mult() -> float:
	var base: float = Tuning.ARMOR_OPENER_MULT if RunState.build != null and RunState.build.has_item("opener") else Tuning.ARMOR_BREAK_MULT
	var pierce_mult: float = RunState.build.get_armor_break_damage_mult() if RunState.build != null and RunState.build.has_method("get_armor_break_damage_mult") else 1.0
	return base * pierce_mult


static func chip(panel: int) -> int:
	return maxi(1, roundi(panel * Tuning.ARMOR_MELEE_CHIP_MULT))


func strike_stacks(target: Node3D, height: float, amount: int, limit: int) -> bool:
	if amount <= 0:
		return false
	hits += 1
	_limit = maxi(1, limit)
	_decay = Tuning.ARMOR_DECAY_DELAY
	stacks += amount
	if stacks >= _limit:
		return true
	if stacks > 0 and is_instance_valid(target) and not is_instance_valid(_mark):
		_build_mark(target, height)
	_refresh()
	return false


func strike(target: Node3D, height: float, weapon: String, limit: int) -> bool:
	hits += 1
	_limit = limit
	_decay = Tuning.ARMOR_DECAY_DELAY
	var gain := Tuning.ARMOR_HEAVY_STACKS if weapon in ["sledgehammer", "flail"] else 1
	if weapon == "chainsaw":
		_saw += 1
		gain = int(_saw >= Tuning.ARMOR_SAW_INTERVAL)
		_saw %= Tuning.ARMOR_SAW_INTERVAL
	if RunState.build != null:
		gain += RunState.build.item_count("opener")
		if RunState.build.has_method("get_armor_crack_bonus"):
			gain += RunState.build.get_armor_crack_bonus()
	if gain > 0 and WeaponMods.has(weapon, "crack"):
		gain += 1
	stacks += gain
	if stacks >= limit:
		return true
	if stacks > 0 and not is_instance_valid(_mark):
		_build_mark(target, height)
	_refresh()
	return false


func shatter(pos: Vector3, shield := false) -> void:
	stacks = 0
	_saw = 0
	_spark = 0.0
	_refresh()
	SFX.play("glass_break")
	SFX.play("metal_hit")
	FX.add_trauma(Tuning.ARMOR_SHAKE)
	FX.spawn_popup(pos + Tuning.ARMOR_POPUP_OFFSET, "盾飞了!" if shield else "破甲!", true, Palette.EXPLOSION_FIRE)
	if on_armor_broken.is_valid():
		on_armor_broken.call(pos, shield)


func tick(delta: float, target: Node3D, height: float, broken: bool) -> void:
	if broken:
		_spark -= delta
		if _spark <= 0.0:
			_spark = Tuning.ARMOR_SPARK_SEC
			FX.spawn_sparks(target.global_position + Vector3.UP * height, Vector3.UP, Tuning.ARMOR_CHIP_SPARKS, Palette.EXPLOSION_FIRE)
	elif stacks > 0 or _saw > 0:
		_decay -= delta
		while _decay <= 0.0 and (stacks > 0 or _saw > 0):
			_saw = 0
			stacks = maxi(0, stacks - 1)
			_decay += Tuning.ARMOR_DECAY_STEP
			_refresh()


func _refresh() -> void:
	if not is_instance_valid(_mark):
		return
	_mark.visible = stacks > 0
	var ratio := float(stacks) / _limit
	_ink.albedo_color = Color(0.025, 0.01, 0.005, 0.35 + ratio * 0.65)
	_mark.scale = Vector3.ONE * (0.55 + ratio) * _mark.position.y


func _build_mark(target: Node3D, height: float) -> void:
	# 面向镜头的分叉裂纹，沿模型中心叠印，避免多块装甲交界处穿插。
	_mark = MeshInstance3D.new()
	_mark.position.y = height
	_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ink = StandardMaterial3D.new()
	_ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ink.no_depth_test = true
	_ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ink.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_ink.billboard_keep_scale = true
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _ink)
	for path: PackedVector2Array in [
		PackedVector2Array([Vector2(-0.36,0.32), Vector2(-0.08,0.10), Vector2(-0.16,0.06), Vector2(0.03,-0.02), Vector2(-0.04,-0.16), Vector2(0.16,-0.35)]),
		PackedVector2Array([Vector2(0.03,-0.02), Vector2(0.21,0.14), Vector2(0.17,0.16), Vector2(0.36,0.28)]),
		PackedVector2Array([Vector2(-0.04,-0.16), Vector2(-0.22,-0.12), Vector2(-0.33,-0.19)])]:
		for i in range(1, path.size()):
			var a := path[i-1]
			var b := path[i]
			var n := (b-a).orthogonal().normalized() * 0.023
			for p: Vector2 in [a-n, a+n, b+n, b+n, b-n, a-n]:
				mesh.surface_add_vertex(Vector3(p.x, p.y, 0.0))
	mesh.surface_end()
	_mark.mesh = mesh
	target.add_child(_mark)
