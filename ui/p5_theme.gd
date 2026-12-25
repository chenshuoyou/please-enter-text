class_name P5Theme
extends RefCounted
## 第一波 UI（红黑白剪报风）的配色与字体。单独放这里，不和 config/palette.gd 混。

const RED := Color(0.78, 0.06, 0.15)
const RED_DARK := Color(0.45, 0.03, 0.08)
const BLACK := Color(0.06, 0.05, 0.06)
const WHITE := Color(0.97, 0.96, 0.93)
const CREAM := Color(0.95, 0.89, 0.74) # 偏黄的米白：描边、标签底
const INK := Color(0.08, 0.07, 0.08)

static var _fonts: Array[Font] = []
static var _heavy: Font = null
static var _serif_heavy: Font = null

const _SANS_FILE: FontFile = preload("res://fonts/NotoSansSC-VF.ttf")
const _SERIF_FILE: FontFile = preload("res://fonts/NotoSerifSC-VF.ttf")


static func _var(base: FontFile, wght: int, italic_skew: float = 0.0) -> FontVariation:
	var fv := FontVariation.new()
	fv.base_font = base
	fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): wght}
	if italic_skew != 0.0:
		fv.variation_transform = Transform2D(Vector2(1, 0), Vector2(italic_skew, 1), Vector2.ZERO)
	return fv


## HUD 主字体：思源黑体最粗档（随游戏打包，开源 OFL）
static func heavy_font() -> Font:
	if _heavy == null:
		_heavy = _var(_SANS_FILE, 900)
	return _heavy


static func serif_heavy_font() -> Font:
	if _serif_heavy == null:
		_serif_heavy = _var(_SERIF_FILE, 900)
	return _serif_heavy


## 剪报字用的几种粗字体，按下标取，保证同一格每次都是同一字体。
static func cutout_fonts() -> Array[Font]:
	if _fonts.is_empty():
		_fonts.append(_var(_SANS_FILE, 900))
		_fonts.append(_var(_SERIF_FILE, 900))
		_fonts.append(_var(_SANS_FILE, 900, -0.22))
		var imp := SystemFont.new()
		imp.font_names = PackedStringArray(["Impact", "Arial Black"])
		imp.fallbacks = [_var(_SANS_FILE, 900)]
		_fonts.append(imp)
		_fonts.append(_var(_SERIF_FILE, 900, -0.18))
		var bahn := SystemFont.new()
		bahn.font_names = PackedStringArray(["Arial Black", "Impact"])
		bahn.fallbacks = [_var(_SERIF_FILE, 900)]
		_fonts.append(bahn)
	return _fonts


## 斜切四边形：上边往右挪 s 像素，下边往左（平行四边形）
static func slant(r: Rect2, s: float) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(r.position.x + s, r.position.y),
		Vector2(r.end.x, r.position.y),
		Vector2(r.end.x - s, r.end.y),
		Vector2(r.position.x, r.end.y),
	])


## 画一个剪报风方块：错位阴影 + 黑边 + 填充
static func draw_box(ci: CanvasItem, r: Rect2, fill: Color, s: float = 8.0, edge: Color = BLACK, edge_w: float = 3.0, shadow: Color = CREAM, shadow_off: Vector2 = Vector2(4.0, 4.0)) -> void:
	if shadow.a > 0.0:
		ci.draw_colored_polygon(slant(Rect2(r.position + shadow_off, r.size), s), shadow)
	ci.draw_colored_polygon(slant(r, s), edge)
	ci.draw_colored_polygon(slant(r.grow(-edge_w), s), fill)


## 网点：在矩形内画错行小圆点
static func draw_halftone(ci: CanvasItem, r: Rect2, col: Color, step_px: float = 7.0, rad: float = 1.6) -> void:
	var y: float = r.position.y + step_px * 0.5
	var row: int = 0
	while y < r.end.y:
		var x: float = r.position.x + step_px * 0.5 + (step_px * 0.5 if row % 2 == 1 else 0.0)
		while x < r.end.x:
			ci.draw_circle(Vector2(x, y), rad, col)
			x += step_px
		y += step_px
		row += 1


## 给 Panel / Label 用的斜切样式
static func style(fill: Color, border: Color = BLACK, border_w: int = 3, skew_x: float = 0.25, shadow: Color = CREAM) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.skew = Vector2(skew_x, 0.0)
	sb.anti_aliasing = true
	if shadow.a > 0.0:
		sb.shadow_color = shadow
		sb.shadow_size = 1
		sb.shadow_offset = Vector2(4.0, 4.0)
	return sb
