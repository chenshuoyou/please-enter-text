class_name ClientStamp
extends Node3D
## 桌上那枚「定稿」章：主角打它三下，它就自己盖下去。

signal sealed()
var left: int = 3
var _hit: BigTarget
var _m: Node3D
var _ring: MeshInstance3D
var _t: float = 0.0
var _kick: float = 0.0
var _gone: bool = false


func _ready() -> void:
	_hit = BigTarget.new()
	add_child(_hit)
	_hit.setup(1.15, 3.0, _on_hit)
	_m = Node3D.new()
	add_child(_m)
	var wood := Color("#8a4a2c")
	for d: Array in [[1.9, 1.9, 0.5, Color("#c9402a"), 0.25], [1.7, 1.7, 0.5, wood, 0.75], [0.62, 0.62, 1.0, wood.lightened(0.10), 1.5], [1.05, 1.05, 0.75, wood.lightened(0.18), 2.25]]:
		var mi := MeshInstance3D.new()
		mi.mesh = ClientHand.prism(d[0], d[1], d[2], 0.24)
		mi.material_override = ModelKit.mat(d[3], 0.0, Color("#1f1a1c"), 0.055)
		mi.position.y = d[4]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_m.add_child(mi)
	_ring = seal(2.2, Color("#e0a83a"), "")
	_ring.position.y = 0.09
	add_child(_ring)
	scale = Vector3.ONE * 0.05
	create_tween().tween_property(self, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## 红印泥盖出来的圈；text 空着就只有圈
static func seal(r: float, col: Color, text: String) -> MeshInstance3D:
	var t := TorusMesh.new()
	t.inner_radius = r - 0.16
	t.outer_radius = r
	t.rings = 48
	t.ring_segments = 4
	var mi := MeshInstance3D.new()
	mi.mesh = t
	mi.scale.y = 0.05
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	m.render_priority = 3
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if text != "":
		var l := Label3D.new()
		l.text = text
		l.font = P5Theme.heavy_font()
		l.font_size = 256
		l.pixel_size = r * 0.0030
		l.outline_size = 0
		l.modulate = col
		l.shaded = false
		l.rotation.x = -PI * 0.5
		l.render_priority = 4
		mi.add_child(l)
	return mi


func _process(delta: float) -> void:
	_t += delta
	_kick = move_toward(_kick, 0.0, delta * 4.0)
	_m.rotation.z = sin(_t * 26.0) * 0.16 * _kick
	if not _gone:
		_m.position.y = absf(sin(_t * 2.6)) * 0.22
		_ring.scale = Vector3(1.0 + 0.06 * sin(_t * 5.0), 0.05, 1.0 + 0.06 * sin(_t * 5.0))


func _on_hit(_amount: int, _dir: Vector3) -> void:
	if _gone or _kick > 0.55:
		return
	left -= 1
	_kick = 1.0
	FX.spawn_sparks(global_position + Vector3.UP * 1.6, Vector3.UP, 12, Color("#ffb060"))
	SFX.play("block_drop", 1.0, 1.0 + 0.2 * (3 - left))
	if left > 0:
		return
	_gone = true
	_hit.off()
	_ring.visible = false
	var tw: Tween = create_tween()
	tw.tween_property(_m, "position:y", 4.2, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_m, "scale", Vector3.ONE * 1.7, 0.26)
	tw.tween_property(_m, "position:y", 0.0, 0.12).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void: sealed.emit())
	tw.tween_interval(0.35)
	tw.tween_property(self, "scale", Vector3.ONE * 0.01, 0.2)
	tw.tween_callback(queue_free)


func leave() -> void:
	if _gone:
		return
	_gone = true
	_hit.off()
	var tw: Tween = create_tween()
	tw.tween_property(self, "scale", Vector3.ONE * 0.01, 0.2)
	tw.tween_callback(queue_free)
