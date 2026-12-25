class_name TarotFaceDrawer
extends Control

# 塔罗牌面与牌背（渲染到 720×1200 的 SubViewport 当 3D 卡片贴图）：
# - draw_mode = "face" / "face_mask" / "back" / "back_mask"
# - 正面：米色纸底 + 墨线外框 + 稀有度色内框 + 木刻插画 + 顶部罗马数字 + 底部牌名和阶（★）
# - mask：只有边框反光（R 金线、G 箔），插画保持平涂，不闪

const CARD_W: float = 720.0
const CARD_H: float = 1200.0
const ART_RECT := Rect2(42.0, 120.0, 636.0, 930.0)
const BACK_RECT := Rect2(0.0, 60.0, 720.0, 1080.0)
const INK := Color("#201a17")
const PAPER := Color("#f3e7cc")
const BACK_RED := Color("#a8272b")
# 边框颜色：白=墨、绿、蓝、紫、暗金
const FRAME_COLORS: Array[Color] = [Color("#201a17"), Color("#2f7d4f"), Color("#23609c"), Color("#6b3fa0"), Color("#b8862b")]
const BACK_TEX: Texture2D = preload("res://ui/kit/tarot/back.png") # 要常驻：画完就释放会变成白纸

static var _serif: FontVariation = null

var draw_mode: String = "face"
var arcana_id: int = ArcanaDefs.TOWER
var rarity: int = ArcanaDefs.RARITY_COMMON
var tier: int = 1


func _ready() -> void:
	custom_minimum_size = Vector2(CARD_W, CARD_H)
	size = Vector2(CARD_W, CARD_H)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func configure(p_mode: String, p_arcana_id: int, p_rarity: int, p_tier: int) -> void:
	draw_mode = p_mode
	arcana_id = clampi(p_arcana_id, 0, ArcanaDefs.ARCANA_COUNT - 1)
	rarity = clampi(p_rarity, 0, ArcanaDefs.RARITY_COUNT - 1)
	tier = clampi(p_tier, 1, 3)
	queue_redraw()


static func serif() -> FontVariation:
	if _serif == null:
		_serif = FontVariation.new()
		_serif.base_font = load("res://fonts/NotoSerifSC-VF.ttf") as Font
		_serif.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 900}
	return _serif


func _draw() -> void:
	match draw_mode:
		"face":
			_draw_face()
		"face_mask":
			_draw_mask(rarity >= ArcanaDefs.RARITY_EPIC)
		"back":
			draw_rect(Rect2(0.0, 0.0, CARD_W, CARD_H), BACK_RED)
			draw_texture_rect(BACK_TEX, BACK_RECT, false)
			_frame(10.0, 8.0, PAPER)
		"back_mask":
			_draw_mask(false)


func _frame(inset: float, width: float, col: Color) -> void:
	var h: float = inset + width * 0.5
	draw_rect(Rect2(h, h, CARD_W - h * 2.0, CARD_H - h * 2.0), col, false, width)


func _draw_mask(foil: bool) -> void:
	draw_rect(Rect2(0.0, 0.0, CARD_W, CARD_H), Color.BLACK)
	if foil:
		_frame(12.0, 20.0, Color(1.0, 1.0, 0.0))


func _draw_face() -> void:
	var def: Dictionary = ArcanaDefs.get_arcana_def(arcana_id)
	draw_rect(Rect2(0.0, 0.0, CARD_W, CARD_H), PAPER)
	_frame(0.0, 12.0, INK)
	_frame(12.0, 20.0, FRAME_COLORS[rarity])
	draw_texture_rect(ArcanaDefs.get_art(arcana_id), ART_RECT, false)
	draw_rect(ART_RECT, INK, false, 6.0)
	_center_text(String(def["roman"]), 76.0, 62, INK)
	_center_text(String(def["name"]), 1104.0, 66, INK)
	# 牌名两边的星 = 当前阶
	for i: int in range(3):
		_star(Vector2(CARD_W * 0.5 + float(i - 1) * 46.0, 1156.0 - 8.0), 15.0, i < tier)


func _center_text(txt: String, center_y: float, fs: int, col: Color) -> void:
	var f: Font = serif()
	var w: float = f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs).x
	draw_string(f, Vector2((CARD_W - w) * 0.5, center_y + float(fs) * 0.36 - 8.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, col)


func _star(c: Vector2, r: float, lit: bool) -> void:
	var pts := PackedVector2Array()
	for i: int in range(10):
		var a: float = -PI * 0.5 + TAU * float(i) / 10.0
		pts.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.45))
	if lit:
		draw_colored_polygon(pts, BACK_RED)
	pts.append(pts[0])
	draw_polyline(pts, INK, 2.5, true)
