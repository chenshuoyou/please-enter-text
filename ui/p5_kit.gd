class_name P5Kit
extends RefCounted
## 第一波 UI 的贴图素材（以设定图为参考生成、九宫格缩放到游戏尺寸，2 倍分辨率）。
## INNER_* 是各框"里面能放内容"的区域，单位是游戏里的像素（1280x720 基准）。

const HP_FRAME: Texture2D = preload("res://ui/kit/hp_frame.png") # 290x50
const WANTED_FRAME: Texture2D = preload("res://ui/kit/wanted_frame.png") # 470x34
const SHARD_FRAME: Texture2D = preload("res://ui/kit/shard_frame.png") # 276x32
const HP_FILL: Texture2D = preload("res://ui/kit/hp_fill.png")
const DASH_FRAME: Texture2D = preload("res://ui/kit/dash_frame.png") # 214x36
const BOMB_PLATE: Texture2D = preload("res://ui/kit/bomb_plate.png") # 196x44
const TITLE_PLATE: Texture2D = preload("res://ui/kit/title_plate.png") # 270x40
const WEAPON_SLOT: Texture2D = preload("res://ui/kit/weapon_slot.png") # 64x68
const TAROT_CARD: Texture2D = preload("res://ui/kit/tarot_card.png") # 36x47
const BURST: Texture2D = preload("res://ui/kit/burst.png") # 210x175
const PORTRAIT_FRAME: Texture2D = preload("res://ui/kit/portrait_frame.png") # 200x205
const BANNER: Texture2D = preload("res://ui/kit/banner.png") # 620x273

const HP_SIZE := Vector2(290, 50)
const HP_INNER := Rect2(20.9, 11.8, 247.5, 22.9)
const WANTED_SIZE := Vector2(470, 34)
const WANTED_INNER := Rect2(14.2, 8.0, 441.2, 15.5)
const SHARD_SIZE := Vector2(276, 32)
const SHARD_INNER := Rect2(13.4, 7.6, 248.8, 14.6)
const DASH_SIZE := Vector2(214, 36)
const DASH_INNER := Rect2(44.2, 11.5, 152.8, 13.0)
const BOMB_SIZE := Vector2(196, 44)
const BOMB_INNER := Rect2(7.4, 7.0, 176.0, 27.3)
const TITLE_SIZE := Vector2(270, 40)
const WEAPON_SIZE := Vector2(64, 68)


## 往 parent 里放一张铺满的框贴图
static func add_frame(parent: Control, tex: Texture2D, sz: Vector2, pos: Vector2 = Vector2.ZERO) -> TextureRect:
	var tr := TextureRect.new()
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.position = pos
	tr.size = sz
	parent.add_child(tr)
	return tr


## 斜切遮罩：子节点只显示在平行四边形里（用来装血条、进度条的填充）
static func add_mask(parent: Control, inner: Rect2, slant_px: float) -> Control:
	var m := SlantMask.new()
	m.slant_px = slant_px
	m.position = inner.position
	m.size = inner.size
	parent.add_child(m)
	return m


static var _weapon_icons: Dictionary = {}


## 武器图标贴图（红白粗线风格）；没有对应贴图时返回 null，调用方退回旧的矢量图标
static func weapon_icon(weapon_id: String) -> Texture2D:
	if not _weapon_icons.has(weapon_id):
		var path: String = "res://ui/kit/weapons/%s.png" % weapon_id
		_weapon_icons[weapon_id] = load(path) if ResourceLoader.exists(path) else null
	return _weapon_icons[weapon_id]
