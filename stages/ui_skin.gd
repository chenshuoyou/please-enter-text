class_name UiSkin
extends Node
## 界面换皮：给界面上每个没有自己材质的控件挂同一个换色材质。布局、动画、逻辑一概不动。
## 头像、吉祥物、塔罗牌和插画保持原样，不换。

const SHADER: Shader = preload("res://ui/world_skin.gdshader")
## 世界 → [主色, 深色, 纸色, 花纹图]。没写的世界（现实）用原来的红黑白
const SKINS := {
	"pop": ["#e8476f", "#1c2358", "#fff1b8", ""],
	"ink": ["#b23a2a", "#23221f", "#efe7d4", ""],
	"grid": ["#d62f1e", "#141414", "#f6f2e6", ""],
	"star": ["#e0a02c", "#101b46", "#f6e6b2", "res://stages/ground/star_2.png"],
	"chalk": ["#e88f8f", "#1c332b", "#f2f0e2", ""],
	"crayon": ["#ef6f45", "#3b3170", "#fff5d8", ""],
	"monet": ["#cf5f8a", "#2d3a60", "#f8efe0", "res://stages/ground/monet_2.png"],
	"ukiyo": ["#cf4030", "#13304f", "#f3e7c8", "res://stages/ground/ukiyo_2.png"],
	"riso": ["#e8605c", "#23416a", "#f6efe0", ""],
	"infra": ["#d9607e", "#16323c", "#eef2ec", ""],
	"topo": ["#c8603f", "#3d3a38", "#f3eddc", ""],
	"neon": ["#f0468f", "#150f2c", "#e4dcff", ""],
	"micro": ["#b98f55", "#14222a", "#efe8d8", ""],
	"light": ["#f0805f", "#3d3f74", "#fff0e6", ""],
	"op": ["#e8562f", "#1a1f33", "#f3efe5", ""],
	"model": ["#cf6a3e", "#4a443e", "#f6f2e9", ""],
	"comic": ["#f03a6c", "#24143f", "#fff0d8", ""],
	"onebit": ["#8f8b7e", "#14181c", "#ece5cf", ""],
}

static var current: ShaderMaterial = null # 换皮材质；现实世界是 null
var _mat: ShaderMaterial = null


func setup(world_id: String) -> void:
	current = null
	if not SKINS.has(world_id):
		return
	var s: Array = SKINS[world_id]
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("style", WorldStyle.IDS.find(world_id))
	_mat.set_shader_parameter("accent", Color(s[0]))
	_mat.set_shader_parameter("dark", Color(s[1]))
	_mat.set_shader_parameter("paper", Color(s[2]))
	if s[3] != "" and ResourceLoader.exists(s[3]):
		_mat.set_shader_parameter("has_pattern", true)
		_mat.set_shader_parameter("pattern", load(s[3]))
	current = _mat
	for layer: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		_walk(layer)
	get_tree().node_added.connect(_on_node_added)


func _exit_tree() -> void:
	if _mat != null:
		get_tree().node_added.disconnect(_on_node_added)


func _on_node_added(n: Node) -> void:
	if n is CanvasItem:
		_late.call_deferred(n)


func _late(n: Variant) -> void:
	if not is_instance_valid(n) or not (n as Node).is_inside_tree():
		return
	var up: Node = (n as Node).get_parent()
	while up != null and not up is CanvasLayer:
		if _is_art(up):
			return
		up = up.get_parent()
	if up != null:
		_put(n as CanvasItem)


func _walk(n: Node) -> void:
	if _is_art(n):
		return
	if n is CanvasItem:
		_put(n as CanvasItem)
	for c: Node in n.get_children():
		_walk(c)


func _put(ci: CanvasItem) -> void:
	# 裁剪用的父节点靠引擎自己的材质工作，换掉就不裁了
	if ci.clip_children == CanvasItem.CLIP_CHILDREN_AND_DRAW and ci is ConceptHud._Layer:
		# 槽位的深色内底：只能靠自身调色，把近黑提成这幅画的深色
		var d := Color(SKINS[StageRun.skin()][1])
		ci.self_modulate = Color(d.r / 0.105, d.g / 0.10, d.b / 0.105)
	if ci.material == null and ci.clip_children == CanvasItem.CLIP_CHILDREN_DISABLED and not _is_art(ci):
		ci.material = _mat


static func _is_art(n: Node) -> bool:
	return n is SubViewport or n is SubViewportContainer or n is HudPortraitControl or n is MascotAnnouncerHud \
		or n is TarotStrip or n is TarotCardOverlay or n is ItemIconsHud or n is NewsTvHud or n is ItemChoiceUI \
		or n is StageHud.PickPanel or n is StageHud.TitleCard or n.is_in_group(&"no_skin")
