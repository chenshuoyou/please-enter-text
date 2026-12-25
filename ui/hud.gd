extends CanvasLayer

# 开放大地图生存肉鸽 HUD（M4-1）：
# - 左上：本局 ¥X（大字）、存活时间与消灭数、连击（跳动）
# - 上方中央：通缉等级（星星 + Lv.X + 升级进度条）+ 警力/倍率/下一解锁提示
# - 右下：操作提示（无 E 撤离）
# - 左下：玩家血条、炸弹数、6 格碎卡槽、已获塔罗迷你牌、逆位诅咒、已拿道具列
# - 全屏边缘：低血量与受伤泛红晕影 + 屏幕外警察/Boss 红箭头
# - 屏幕中央：被捕大字“被捕！” + 3D 塔罗牌开牌演出层

const TarotCardOverlayScript = preload("res://cards/tarot_card_3d.gd")

const _VIGNETTE_SHADER_CODE: String = """
shader_type canvas_item;
uniform vec4 edge_color : source_color = vec4(0.91, 0.23, 0.23, 1.0);
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec2 from_dir = vec2(0.0);
uniform float hit = 0.0;
void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float dist = length(uv * vec2(0.84, 1.0));
	float vig = smoothstep(0.56, 1.28, dist);
	// 挨打的那一边红得最重，一眼看出是谁打的
	float side = pow(clamp(dot(normalize(uv + vec2(0.0001)), from_dir), 0.0, 1.0), 2.2) * smoothstep(0.42, 1.05, dist);
	COLOR = vec4(edge_color.rgb, clamp(vig * intensity + side * hit, 0.0, 0.92));
}
"""


class PoliceIndicatorControl extends Control:
	var arrow_angle: float = 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(26.0, 26.0)
		pivot_offset = Vector2(13.0, 13.0)

	func update_indicator(edge_pos: Vector2, dir: Vector2) -> void:
		arrow_angle = dir.angle()
		position = edge_pos - Vector2(13.0, 13.0)
		queue_redraw()

	func _draw() -> void:
		var center := Vector2(13.0, 13.0)
		var fwd := Vector2(cos(arrow_angle), sin(arrow_angle))
		var side := Vector2(-fwd.y, fwd.x)
		var pts := PackedVector2Array([
			center + fwd * 11.0,
			center - fwd * 7.0 + side * 8.0,
			center - fwd * 3.0,
			center - fwd * 7.0 - side * 8.0,
		])
		draw_colored_polygon(pts, Palette.POLICE_ALERT_RED)
		var outline_pts: PackedVector2Array = pts.duplicate()
		outline_pts.append(pts[0])
		draw_polyline(outline_pts, Palette.OUTLINE, 2.2, true)


class SniperDangerControl extends Control:
	# 狙击手开枪前 1.5s 在屏幕边缘对应方向弹出的红色大字“危”
	var arrow_angle: float = 0.0
	var aim_progress: float = 0.0
	var ui_font: Font = null

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(76.0, 76.0)
		pivot_offset = Vector2(38.0, 38.0)

	func update_danger(edge_pos: Vector2, dir: Vector2, progress: float, font: Font) -> void:
		arrow_angle = dir.angle()
		aim_progress = clampf(progress, 0.0, 1.0)
		ui_font = font
		var vp: Vector2 = get_viewport_rect().size
		position = Vector2(
			clampf(edge_pos.x - 38.0, 18.0, maxf(18.0, vp.x - 94.0)),
			clampf(edge_pos.y - 38.0, 118.0, maxf(118.0, vp.y - 96.0))
		)
		var pulse: float = 1.0 + 0.16 * sin(float(Time.get_ticks_msec()) * 0.025)
		scale = Vector2(pulse, pulse)
		queue_redraw()

	func _draw() -> void:
		var center := Vector2(38.0, 38.0)
		var fwd := Vector2(cos(arrow_angle), sin(arrow_angle))
		var side := Vector2(-fwd.y, fwd.x)
		# 菱形黑边红底警戒牌
		var diamond := PackedVector2Array([
			center + Vector2(0.0, -32.0),
			center + Vector2(32.0, 0.0),
			center + Vector2(0.0, 32.0),
			center + Vector2(-32.0, 0.0),
		])
		var bg_col: Color = Color(0.88, 0.06, 0.08, 0.94).lerp(Color(1.0, 0.22, 0.10, 1.0), aim_progress)
		draw_colored_polygon(diamond, bg_col)
		var ol: PackedVector2Array = diamond.duplicate()
		ol.append(diamond[0])
		draw_polyline(ol, Color(0.05, 0.05, 0.06, 1.0), 4.0, true)
		# 外侧指向狙击手的小三角箭头
		var tip_c: Vector2 = center + fwd * 36.0
		var tri := PackedVector2Array([
			tip_c + fwd * 8.0,
			tip_c - fwd * 4.0 + side * 8.0,
			tip_c - fwd * 4.0 - side * 8.0,
		])
		draw_colored_polygon(tri, Color(1.0, 0.12, 0.12, 1.0))
		if ui_font != null:
			var fsz: int = 40
			var sz: Vector2 = ui_font.get_string_size("危", HORIZONTAL_ALIGNMENT_LEFT, -1.0, fsz)
			var text_pos := Vector2(center.x - sz.x * 0.5, center.y + sz.y * 0.34)
			draw_string_outline(ui_font, text_pos, "危", HORIZONTAL_ALIGNMENT_LEFT, -1.0, fsz, 8, Color(0.05, 0.05, 0.06, 1.0))
			draw_string(ui_font, text_pos, "危", HORIZONTAL_ALIGNMENT_LEFT, -1.0, fsz, Color(1.0, 0.96, 0.90, 1.0))


class TicketDebuffControl extends Control:
	# 罚单员 debuff 指示器：黄色小罚单图标 + 张数 + 已罚金额
	var ticket_count: int = 0
	var total_deducted: int = 0
	var ui_font: Font = null

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(270.0, 42.0)

	func update_tickets(cnt: int, deducted: int, font: Font) -> void:
		if cnt == ticket_count and deducted == total_deducted and visible == (cnt > 0):
			return
		ticket_count = cnt
		total_deducted = deducted
		ui_font = font
		visible = cnt > 0
		if visible:
			queue_redraw()

	func _draw() -> void:
		if ticket_count <= 0:
			return
		# 外框底板（P5 黑底黄红边风格）
		var bg_rect := Rect2(4.0, 2.0, size.x - 8.0, size.y - 4.0)
		draw_colored_polygon(P5Theme.slant(bg_rect, 6.0), Color(0.08, 0.08, 0.10, 0.90))
		var poly_b: PackedVector2Array = P5Theme.slant(bg_rect, 6.0)
		var border_pts: PackedVector2Array = poly_b.duplicate()
		border_pts.append(poly_b[0])
		draw_polyline(border_pts, Color(1.0, 0.86, 0.22, 1.0), 2.5, true)

		# 左侧黄色罚单图标（略微倾斜的票据 + 红色圆章 + 三条横线）
		var tx: float = 16.0
		var ty: float = 7.0
		var tw: float = 22.0
		var th: float = 27.0
		var t_poly := PackedVector2Array([
			Vector2(tx + 2.0, ty),
			Vector2(tx + tw + 2.0, ty + 2.0),
			Vector2(tx + tw - 1.0, ty + th),
			Vector2(tx - 1.0, ty + th - 2.0),
		])
		draw_colored_polygon(t_poly, Color(0.99, 0.90, 0.24, 1.0))
		var t_ol: PackedVector2Array = t_poly.duplicate()
		t_ol.append(t_poly[0])
		draw_polyline(t_ol, P5Theme.BLACK, 2.2, true)
		# 罚单横线与红印
		draw_line(Vector2(tx + 4.0, ty + 8.0), Vector2(tx + tw - 3.0, ty + 9.0), P5Theme.BLACK, 1.8)
		draw_line(Vector2(tx + 4.0, ty + 14.0), Vector2(tx + tw - 5.0, ty + 15.0), P5Theme.BLACK, 1.8)
		draw_circle(Vector2(tx + tw - 6.0, ty + th - 7.0), 4.2, Color(0.92, 0.14, 0.16, 1.0))

		# 右侧文字：罚单 ×N · 已罚 ¥XXX
		if ui_font != null:
			var lbl: String = "罚单 ×%d  已罚 %s" % [ticket_count, RunState.format_money(total_deducted)]
			draw_string_outline(ui_font, Vector2(46.0, 27.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18, 4, P5Theme.BLACK)
			draw_string(ui_font, Vector2(46.0, 27.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18, Color(1.0, 0.92, 0.35, 1.0))


class RebuildIndicatorControl extends Control:
	var arrow_angle: float = 0.0
	var label_text: String = ""
	var is_paused: bool = false
	var ui_font: Font = null

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(264.0, 32.0)

	func update_indicator(edge_pos: Vector2, dir: Vector2, text: String, paused: bool, font: Font) -> void:
		arrow_angle = dir.angle()
		label_text = text
		is_paused = paused
		ui_font = font
		var px: float = clampf(edge_pos.x - size.x * 0.5, 12.0, maxf(12.0, get_viewport_rect().size.x - size.x - 12.0))
		var py: float = clampf(edge_pos.y - 16.0, 72.0, maxf(72.0, get_viewport_rect().size.y - 46.0))
		position = Vector2(px, py)
		queue_redraw()

	func _draw() -> void:
		var fill_col: Color = Palette.WARNING_AMBER if not is_paused else Palette.STAMP_RED
		var box := Rect2(0.0, 2.0, size.x, 28.0)
		draw_rect(box, Color(Palette.OUTLINE.r, Palette.OUTLINE.g, Palette.OUTLINE.b, 0.82), true)
		draw_rect(box, fill_col, false, 2.2)
		var ac := Vector2(18.0, 16.0)
		var fwd := Vector2(cos(arrow_angle), sin(arrow_angle))
		var side := Vector2(-fwd.y, fwd.x)
		var pts := PackedVector2Array([
			ac + fwd * 9.0,
			ac - fwd * 6.0 + side * 6.5,
			ac - fwd * 2.5,
			ac - fwd * 6.0 - side * 6.5,
		])
		draw_colored_polygon(pts, fill_col)
		if ui_font != null:
			draw_string(ui_font, Vector2(34.0, 21.0), label_text, HORIZONTAL_ALIGNMENT_LEFT, 224.0, 14, Palette.UI_TEXT)


class BombDotsControl extends Control:
	var count: int = 3
	var max_count: int = 5

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_counts(c: int, m: int) -> void:
		count = c
		max_count = maxi(m, 1)
		queue_redraw()

	func _draw() -> void:
		var r: float = 5.5 if max_count > 5 else 6.5
		var gap: float = 12.0 if max_count > 5 else 18.0
		var start_x: float = 8.0
		var cy: float = size.y * 0.5
		for i: int in range(max_count):
			var center := Vector2(start_x + float(i) * gap, cy)
			var fill_col: Color = P5Theme.RED if i < count else Color(0.22, 0.2, 0.22)
			draw_circle(center, r + 1.5, P5Theme.CREAM if i < count else Color(0.35, 0.33, 0.33))
			draw_circle(center, r, fill_col)
			if i < count:
				draw_circle(center + Vector2(-1.8, -1.8), 1.8, P5Theme.WHITE)


class CardSlotBarControl extends Control:
	var shards: Array[int] = []
	var capacity: int = 6
	var is_full: bool = false
	var glow_phase: float = 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_shards(p_shards: Array, p_full: bool) -> void:
		shards.clear()
		for v: Variant in p_shards:
			shards.append(int(v))
		is_full = p_full
		queue_redraw()

	func _draw() -> void:
		var cap: int = maxi(capacity, 1)
		var rect := Rect2(Vector2.ZERO, size)
		var almost_full: bool = (shards.size() >= cap - 2) or is_full
		var pulse: float = 0.5 + 0.5 * sin(glow_phase * (18.0 if is_full else 10.0))

		draw_texture_rect(P5Kit.SHARD_FRAME, rect, false, Color(1.0, 0.75 + 0.25 * pulse, 0.75 + 0.25 * pulse) if is_full else Color.WHITE)
		var inner: Rect2 = P5Kit.SHARD_INNER
		var gap: float = 3.0
		var seg_w: float = (inner.size.x - gap * float(cap - 1)) / float(cap)
		for i: int in range(cap):
			var seg_rect := Rect2(inner.position.x + float(i) * (seg_w + gap), inner.position.y, seg_w, inner.size.y)
			var col: Color = Color(0.2, 0.19, 0.2)
			if i < shards.size():
				col = ArcanaDefs.get_arcana_color(shards[i])
				if is_full:
					col = col.lerp(P5Theme.RED, 0.3 + 0.3 * pulse)
				elif almost_full:
					col = col.lightened(0.16 * pulse)
			draw_colored_polygon(P5Theme.slant(seg_rect, 4.0), col)



class WeaponSlotControl extends Control:
	var weapon_id: String = ""
	var level: int = 0
	var evolved: bool = false
	var cd_ratio: float = 0.0
	var is_active_melee: bool = false
	var ui_font: Font = null

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = P5Kit.WEAPON_SIZE
		size = P5Kit.WEAPON_SIZE

	func set_slot_data(p_weapon_id: String, p_level: int, p_evolved: bool, p_font: Font) -> void:
		weapon_id = p_weapon_id
		level = p_level
		evolved = p_evolved
		ui_font = p_font
		if weapon_id.is_empty():
			cd_ratio = 0.0
			is_active_melee = false
		queue_redraw()

	func update_runtime(p_cd_ratio: float, p_active: bool) -> void:
		var clamped: float = clampf(p_cd_ratio, 0.0, 1.0)
		if absf(clamped - cd_ratio) > 0.015 or (clamped <= 0.0) != (cd_ratio <= 0.0) or p_active != is_active_melee:
			cd_ratio = clamped
			is_active_melee = p_active
			queue_redraw()

	func _draw() -> void:
		var full := Rect2(Vector2.ZERO, size)
		var inner := Rect2(size.x * 0.13, size.y * 0.14, size.x * 0.68, size.y * 0.55)
		if weapon_id.is_empty():
			draw_texture_rect(P5Kit.WEAPON_SLOT, full, false, Color(0.55, 0.52, 0.52, 0.75))
			if ui_font != null:
				var e_sz: Vector2 = ui_font.get_string_size("空", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13)
				draw_string(ui_font, Vector2(inner.get_center().x - e_sz.x * 0.5, inner.get_center().y + 5.0), "空", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13, Color(0.55, 0.52, 0.5))
			return

		var tint: Color = Color(1.0, 0.92, 0.6) if evolved else Color.WHITE
		draw_texture_rect(P5Kit.WEAPON_SLOT, full, false, tint)
		var icon_tex: Texture2D = P5Kit.weapon_icon(weapon_id)
		if icon_tex != null:
			var isz: float = size.x * 0.78
			var icon_rect := Rect2(inner.get_center() - Vector2(isz, isz) * 0.5 + Vector2(0.0, 1.0), Vector2(isz, isz))
			draw_texture_rect(icon_tex, icon_rect, false, Color(1.0, 0.85, 0.35) if evolved else Color.WHITE)
		else:
			WeaponDefs.draw_weapon_icon(self, weapon_id, inner.grow(-1.0), evolved)

		# 冷却遮罩（从上往下收缩）
		if cd_ratio > 0.01:
			var mask_h: float = inner.size.y * cd_ratio
			draw_rect(Rect2(Vector2(inner.position.x, inner.end.y - mask_h), Vector2(inner.size.x, mask_h)), Palette.WEAPON_SLOT_CD_MASK, true)

		# 等级字压在贴图底部的红条上
		if ui_font != null:
			var lv_txt: String = "进化" if evolved else ("Lv.%d" % level)
			var t_sz: Vector2 = ui_font.get_string_size(lv_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12)
			draw_string_outline(ui_font, Vector2(size.x * 0.52 - t_sz.x * 0.5, size.y * 0.84), lv_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, 3, P5Theme.BLACK)
			draw_string(ui_font, Vector2(size.x * 0.52 - t_sz.x * 0.5, size.y * 0.84), lv_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, Palette.WEAPON_EVOLVED_GOLD if evolved else P5Theme.WHITE)

		# 当前使用中的近战：左上角米白小三角
		if is_active_melee:
			draw_colored_polygon(PackedVector2Array([Vector2(2, 2), Vector2(18, 2), Vector2(2, 18)]), P5Theme.CREAM)
			draw_polyline(PackedVector2Array([Vector2(2, 2), Vector2(18, 2), Vector2(2, 18), Vector2(2, 2)]), P5Theme.BLACK, 1.5)


class SkillSlotControl extends Control:
	# 左下角招式格（红黑 P5 风格）：按键字母 F/C、招式简称、转圈冷却遮罩 + 剩余秒数、好了闪一下
	var key_letter: String = "F"
	var skill_id: String = ""
	var short_name: String = ""
	var icon: Texture2D = null
	var cd_remaining: float = 0.0
	var cd_ratio: float = 0.0
	var ready_flash: float = 0.0
	var ui_font: Font = null

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(78.0, 68.0)
		size = Vector2(78.0, 68.0)
		pivot_offset = size * 0.5

	func set_skill_data(p_key: String, p_skill_id: String, p_font: Font) -> void:
		key_letter = p_key
		skill_id = p_skill_id
		short_name = SkillDefs.get_short_name(p_skill_id) if not p_skill_id.is_empty() else ""
		icon = SkillDefs.get_icon(p_skill_id) if not p_skill_id.is_empty() else null
		ui_font = p_font
		if skill_id.is_empty():
			cd_remaining = 0.0
			cd_ratio = 0.0
			ready_flash = 0.0
		queue_redraw()

	func trigger_ready_flash() -> void:
		ready_flash = 1.0
		queue_redraw()

	func update_runtime(p_rem: float, p_ratio: float, dt: float) -> void:
		var dirty: bool = false
		var cl_ratio: float = clampf(p_ratio, 0.0, 1.0)
		# 最后那一点点变化也要收下，不然冷却好了数字还停在 0.1
		if absf(cl_ratio - cd_ratio) > 0.008 or absf(p_rem - cd_remaining) > 0.08 or (p_rem <= 0.0) != (cd_remaining <= 0.0):
			cd_remaining = maxf(0.0, p_rem)
			cd_ratio = cl_ratio
			dirty = true
		if ready_flash > 0.0:
			ready_flash = maxf(0.0, ready_flash - dt * 2.1)
			var sc: float = 1.0 + sin(ready_flash * PI) * 0.14
			scale = Vector2(sc, sc)
			dirty = true
		else:
			scale = Vector2.ONE
		if dirty:
			queue_redraw()

	func _draw() -> void:
		var rect := Rect2(Vector2(2.0, 2.0), size - Vector2(6.0, 6.0))
		var is_empty: bool = skill_id.is_empty()
		var bg_col: Color = Color(0.11, 0.10, 0.12, 0.84) if is_empty else P5Theme.BLACK
		var border_col: Color = Color(0.42, 0.38, 0.38, 0.85) if is_empty else P5Theme.RED
		if ready_flash > 0.01:
			border_col = border_col.lerp(Palette.WEAPON_EVOLVED_GOLD, ready_flash)
			bg_col = bg_col.lerp(Color(0.85, 0.22, 0.18, 0.96), ready_flash * 0.55)
		P5Theme.draw_box(self, rect, bg_col, 6.0, border_col, 3.0 if not is_empty else 2.0, P5Theme.BLACK, Vector2(3.0, 3.0))

		# 招式图铺满格子
		if icon != null:
			var poly_in: PackedVector2Array = P5Theme.slant(rect.grow(-2.5), 5.0)
			var side: float = rect.size.x
			var uvs := PackedVector2Array()
			for pt: Vector2 in poly_in:
				uvs.append(Vector2((pt.x - rect.position.x) / side, 0.5 + (pt.y - rect.get_center().y) / side))
			draw_colored_polygon(poly_in, Color.WHITE if cd_ratio <= 0.005 else Color(0.62, 0.58, 0.58), uvs, icon)

		# 冷却时转圈扇形遮罩（从 12 点钟方向顺时针覆盖剩余冷却比例）
		if not is_empty and cd_ratio > 0.005:
			var c: Vector2 = rect.get_center()
			var r_rad: float = maxf(rect.size.x, rect.size.y) * 0.52
			var segs: int = maxi(6, int(ceilf(cd_ratio * 28.0)))
			var poly := PackedVector2Array([c])
			var start_a: float = -PI * 0.5
			var sweep_a: float = TAU * cd_ratio
			for i: int in range(segs + 1):
				var a: float = start_a + sweep_a * (float(i) / float(segs))
				var pt := c + Vector2(cos(a) * r_rad, sin(a) * r_rad)
				pt.x = clampf(pt.x, rect.position.x + 2.0, rect.end.x - 2.0)
				pt.y = clampf(pt.y, rect.position.y + 2.0, rect.end.y - 2.0)
				poly.append(pt)
			if poly.size() >= 3:
				draw_colored_polygon(poly, Color(0.03, 0.02, 0.04, 0.72))

		# 左上角红色按键标牌（F / C）
		var key_w: float = 22.0 if ui_font == null else maxf(22.0, ui_font.get_string_size(key_letter, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14).x + 10.0)
		var key_rect := Rect2(rect.position.x - 2.0, rect.position.y - 2.0, key_w, 21.0)
		draw_colored_polygon(P5Theme.slant(key_rect, 3.0), P5Theme.RED if not is_empty else Color(0.28, 0.25, 0.26, 0.9))
		var key_ol: PackedVector2Array = P5Theme.slant(key_rect, 3.0)
		key_ol.append(key_ol[0])
		draw_polyline(key_ol, P5Theme.CREAM, 1.6, true)
		if ui_font != null:
			var ksz: Vector2 = ui_font.get_string_size(key_letter, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14)
			draw_string_outline(ui_font, Vector2(key_rect.get_center().x - ksz.x * 0.5, key_rect.get_center().y + 5.0), key_letter, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14, 3, P5Theme.BLACK)
			draw_string(ui_font, Vector2(key_rect.get_center().x - ksz.x * 0.5, key_rect.get_center().y + 5.0), key_letter, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14, P5Theme.WHITE)

			if is_empty:
				var esz: Vector2 = ui_font.get_string_size("招式空", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12)
				draw_string(ui_font, Vector2(rect.get_center().x - esz.x * 0.5, rect.get_center().y + 7.0), "招式空", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, Color(0.55, 0.52, 0.52, 0.85))
			else:
				if cd_ratio > 0.005:
					var cd_txt: String = "%.1f" % cd_remaining if cd_remaining < 10.0 else "%d" % int(ceilf(cd_remaining))
					var csz: Vector2 = ui_font.get_string_size(cd_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 24)
					var cp := Vector2(rect.get_center().x - csz.x * 0.5, rect.get_center().y + 7.0)
					draw_string_outline(ui_font, cp, cd_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 24, 7, P5Theme.BLACK)
					draw_string(ui_font, cp, cd_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 24, Palette.WEAPON_EVOLVED_GOLD)
				# 底部名牌：好了是红的，冷却中是暗的
				var bar := Rect2(rect.position.x + 1.0, rect.end.y - 15.0, rect.size.x - 2.0, 16.0)
				draw_colored_polygon(P5Theme.slant(bar, 3.0), P5Theme.RED if cd_ratio <= 0.005 else Color(0.16, 0.10, 0.12, 0.95))
				var nsz: Vector2 = ui_font.get_string_size(short_name, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13)
				draw_string(ui_font, Vector2(rect.get_center().x - nsz.x * 0.5, rect.end.y - 2.5), short_name, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13, P5Theme.WHITE if cd_ratio <= 0.005 else Color(0.75, 0.72, 0.72))

		# 右上角等级点：1~3 个，Lv.3 变金色
		if not is_empty and RunState.build != null:
			var lv: int = RunState.build.get_skill_level(skill_id)
			for li: int in range(Tuning.UPT_SKILL_MAX_LEVEL):
				var dot := Vector2(rect.end.x - 9.0 - float(Tuning.UPT_SKILL_MAX_LEVEL - 1 - li) * 10.0, rect.position.y + 9.0)
				draw_circle(dot, 4.4, P5Theme.BLACK)
				draw_circle(dot, 3.0, (Palette.WEAPON_EVOLVED_GOLD if lv >= 3 else P5Theme.CREAM) if li < lv else Color(0.35, 0.3, 0.32))

		# 冷却完成瞬间白金闪光边框
		if ready_flash > 0.01:
			var f_poly: PackedVector2Array = P5Theme.slant(rect.grow(2.0), 6.0)
			f_poly.append(f_poly[0])
			draw_polyline(f_poly, Color(1.0, 0.96, 0.72, ready_flash), 4.0, true)


class DodgeBranchBadgeControl extends Control:
	var branch_id: String = ""
	var count: int = 0
	var ui_font: Font = null

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(62.0, 34.0)
		size = Vector2(62.0, 34.0)

	func set_branch_data(p_branch_id: String, p_count: int, p_font: Font) -> void:
		branch_id = p_branch_id
		count = p_count
		visible = count > 0 # 没点过的分支不占位，界面更干净
		ui_font = p_font
		queue_redraw()

	func _draw() -> void:
		var rect := Rect2(Vector2(1.0, 1.0), size - Vector2(4.0, 4.0))
		var bcol: Color = DodgeTreeDefs.get_branch_color(branch_id)
		var active: bool = count > 0
		P5Theme.draw_box(self, rect, P5Theme.BLACK if active else Color(0.14, 0.13, 0.14, 0.85), 5.0, P5Theme.CREAM if active else Color(0.34, 0.32, 0.32), 2.0, Color(0, 0, 0, 0))
		DodgeTreeDefs.draw_branch_icon(self, branch_id, Rect2(Vector2(5.0, 6.0), Vector2(20.0, 20.0)))
		if ui_font != null:
			var short_nm: String = DodgeTreeDefs.get_branch_short(branch_id)
			var txt: String = "%s %d" % [short_nm, count]
			var txt_col: Color = bcol.lightened(0.35) if active else Color(0.5, 0.48, 0.46)
			draw_string(ui_font, Vector2(28.0, 21.0), txt, HORIZONTAL_ALIGNMENT_LEFT, 32.0, 13, txt_col)


class DashChargesBarControl extends Control:
	var cur_charges: int = 1
	var max_charges: int = 1
	var fill_ratio: float = 1.0
	var overclock_active: bool = false
	var ui_font: Font = null

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func update_charges(p_cur: int, p_max: int, p_fill: float, p_overclock: bool) -> void:
		var clamped_fill: float = clampf(p_fill, 0.0, 1.0)
		if p_cur != cur_charges or p_max != max_charges or absf(clamped_fill - fill_ratio) > 0.015 or p_overclock != overclock_active:
			cur_charges = p_cur
			max_charges = maxi(p_max, 1)
			fill_ratio = clamped_fill
			overclock_active = p_overclock
			queue_redraw()

	func _draw() -> void:
		draw_texture_rect(P5Kit.DASH_FRAME, Rect2(Vector2.ZERO, size), false, Color(1.0, 0.9, 0.55) if overclock_active else Color.WHITE)
		var inner: Rect2 = P5Kit.DASH_INNER
		if ui_font != null:
			var lbl: String = "超频" if overclock_active else ("充能" if max_charges > 1 else "冲刺")
			draw_string(ui_font, Vector2(10.0, inner.end.y + 1.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, 34.0, 14, Palette.WEAPON_EVOLVED_GOLD if overclock_active else P5Theme.CREAM)

		# 盖住贴图里的灰格，自己画斜条纹：充满米白，充能中红，空的深灰
		draw_colored_polygon(P5Theme.slant(inner.grow(1.0), 5.0), P5Theme.BLACK)
		var stripes_per: int = maxi(1, 10 / max_charges)
		var total: int = stripes_per * max_charges
		var sw: float = inner.size.x / float(total)
		for k: int in range(total):
			var charge_idx: int = k / stripes_per
			var x: float = inner.position.x + float(k) * sw
			var col: Color = Color(0.27, 0.25, 0.26)
			if charge_idx < cur_charges:
				col = P5Theme.CREAM
			elif charge_idx == cur_charges and float(k % stripes_per) < fill_ratio * float(stripes_per):
				col = P5Theme.RED
			var pts := PackedVector2Array([Vector2(x + 4.0, inner.position.y), Vector2(x + sw - 1.0, inner.position.y), Vector2(x + sw - 5.0, inner.end.y), Vector2(x, inner.end.y)])
			draw_colored_polygon(pts, col)


var _vignette_mat: ShaderMaterial = null
var _dodge_vignette_mat: ShaderMaterial = null
var _gas_vignette_mat: ShaderMaterial = null
var _gas_dim_rect: ColorRect = null
var _ticket_debuff_hud: TicketDebuffControl = null
var _cash_label: Label = null
var _cash_title: CutoutCounter = null
var _concept_hud: ConceptHud = null
var _cash_cutout: CutoutCounter = null
var _combo_burst: StarBurstControl = null
var _survival_label: Label = null
var _combo_label: Label = null
var _hint_label: Label = null
var _police_indicators: Array[PoliceIndicatorControl] = []
var _sniper_dangers: Array[SniperDangerControl] = []
var _rebuild_indicators: Array[RebuildIndicatorControl] = []
var _rocket_indicator: RebuildIndicatorControl = null
var _rocket_notified: bool = false
var _building_lifecycle: BuildingLifecycle = null

# M4-2 楼塌预警、强拆成功红印章与顶部重大新闻快讯横幅
var _collapse_warn_panel: PanelContainer = null
var _collapse_warn_label: Label = null
var _collapse_warn_timer: float = 0.0

var _demolish_contract: DemolishContractControl = null
var _news_tv_hud: NewsTvHud = null
var _mascot_announcer: MascotAnnouncerHud = null
var _boss_bar_hud: BossBarHud = null
var _item_icons_hud: ItemIconsHud = null
var _alert_low_hp_cd: float = 0.0
var _alert_was_low_hp: bool = false
var _alert_paralyze_cd: float = 0.0
var _alert_shell_cd: float = 0.0
var _alert_searchlight_cd: float = 0.0

# 上方中央：无限通缉等级面板
var _wanted_title_label: Label = null
var _wanted_bar_panel: Panel = null
var _wanted_bar_style: StyleBoxFlat = null
var _wanted_bar_fill: ColorRect = null
var _wanted_bar_text: Label = null
var _wanted_info_label: Label = null

# 左下玩家血条与炸弹数
var _hp_fill_rect: ColorRect = null
var _hp_trail_rect: ColorRect = null
var _hp_label: Label = null
var _bomb_label: Label = null
var _bomb_dots: BombDotsControl = null
var _hp_ratio: float = 1.0
var _hp_trail_ratio: float = 1.0
var _hurt_vignette_flash: float = 0.0
var _hurt_side: float = 0.0
var _dodge_vignette_flash: float = 0.0

# 被捕大字
var _caught_banner: Label = null
var _caught_banner_active: bool = false
var _caught_banner_scale: float = 1.0

# 碎卡槽、已获塔罗迷你牌、逆位诅咒、已拿道具小字列、4 格武器栏、闪避分支徽章/充能条与 3D 开牌演出层
var _weapon_slots_box: HBoxContainer = null
var _weapon_slots: Array[WeaponSlotControl] = []
var _skill_slots_box: HBoxContainer = null
var _skill_slots: Array[SkillSlotControl] = []
var _dodge_badges_box: HBoxContainer = null
var _dodge_badges: Dictionary = {} # branch_id -> DodgeBranchBadgeControl
var _dash_charges_bar: DashChargesBarControl = null
var _card_slot_holder: Control = null
var _card_slot_bar: CardSlotBarControl = null
var _card_slot_label: Label = null
var _card_slot_base_offset: Vector2 = Vector2(24.0, -180.0)
var _tarot_strip: TarotStrip = null
var _items_list_label: Label = null
var _tarot_overlay: TarotCardOverlay = null

# 左下角反应式头像；左下那一排（血条、武器栏、碎卡槽等）整体右移给它让位
const PORTRAIT_SIZE: float = 196.0
const PORTRAIT_SPACE: float = 0.0
var _portrait: HudPortraitControl = null
var _portrait_last_combo_tier: int = 0

var _player: Node3D = null
var _camera: Camera3D = null
var _police_director: PoliceDirector = null

var _cash_scale: float = 1.0
var _combo_scale: float = 1.0
var _last_cash: int = 0
var _pulse_time: float = 0.0
var _last_tick_usec: int = 0
var _last_survival_sec: int = -1
var _stat_afford_arrow: Control = null
var _shop_toast_panel: PanelContainer = null
var _shop_toast_label: Label = null
var _shop_toast_timer: float = 0.0
var _auto_train_label: Label = null
var _auto_train_timer: float = 0.0


class StatAffordArrowControl extends Control:
	var phase: float = 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(28.0, 28.0)

	func _draw() -> void:
		var bob: float = sin(phase * 6.5) * 3.0
		var cx: float = size.x * 0.5
		var cy: float = size.y * 0.5 + bob
		var pts := PackedVector2Array([
			Vector2(cx, cy - 10.0),
			Vector2(cx + 10.0, cy + 2.0),
			Vector2(cx + 4.5, cy + 2.0),
			Vector2(cx + 4.5, cy + 10.0),
			Vector2(cx - 4.5, cy + 10.0),
			Vector2(cx - 4.5, cy + 2.0),
			Vector2(cx - 10.0, cy + 2.0),
		])
		draw_colored_polygon(pts, Color(0.32, 0.96, 0.42, 1.0))
		var ol: PackedVector2Array = pts.duplicate()
		ol.append(pts[0])
		draw_polyline(ol, P5Theme.BLACK, 2.4, true)


func _ready() -> void:
	_last_tick_usec = Time.get_ticks_usec()
	_build_ui()

	if not RunState.cash_changed.is_connected(_on_cash_changed):
		RunState.cash_changed.connect(_on_cash_changed)
	if not RunState.kills_changed.is_connected(_on_kills_changed):
		RunState.kills_changed.connect(_on_kills_changed)
	if not FX.combo_changed.is_connected(_on_combo_changed):
		FX.combo_changed.connect(_on_combo_changed)
	if not Investigation.progress_changed.is_connected(_on_wanted_changed):
		Investigation.progress_changed.connect(_on_wanted_changed)
	if not Investigation.wanted_level_up.is_connected(_on_wanted_level_up):
		Investigation.wanted_level_up.connect(_on_wanted_level_up)
	if RunState.build != null:
		if not RunState.build.slot_changed.is_connected(_on_card_slot_changed):
			RunState.build.slot_changed.connect(_on_card_slot_changed)
		if not RunState.build.card_opened.is_connected(_on_card_opened):
			RunState.build.card_opened.connect(_on_card_opened)
		if not RunState.build.stats_changed.is_connected(_on_build_stats_changed):
			RunState.build.stats_changed.connect(_on_build_stats_changed)
		if not RunState.build.item_acquired.is_connected(_on_item_acquired):
			RunState.build.item_acquired.connect(_on_item_acquired)
		if not RunState.build.cicada_consumed.is_connected(_on_cicada_consumed):
			RunState.build.cicada_consumed.connect(_on_cicada_consumed)
		if not RunState.build.weapons_changed.is_connected(_on_weapons_changed):
			RunState.build.weapons_changed.connect(_on_weapons_changed)
		if not RunState.build.skills_changed.is_connected(_on_skills_changed):
			RunState.build.skills_changed.connect(_on_skills_changed)
		if not RunState.build.dodge_node_acquired.is_connected(_on_dodge_node_acquired):
			RunState.build.dodge_node_acquired.connect(_on_dodge_node_acquired)
		if not RunState.build.muyu_merit_changed.is_connected(_on_muyu_merit_changed):
			RunState.build.muyu_merit_changed.connect(_on_muyu_merit_changed)
		if not RunState.build.shop67_restocked.is_connected(_on_shop67_restocked):
			RunState.build.shop67_restocked.connect(_on_shop67_restocked)
		if not RunState.build.hero_stat_upgraded.is_connected(_on_hero_stat_upgraded_hud):
			RunState.build.hero_stat_upgraded.connect(_on_hero_stat_upgraded_hud)

	_last_cash = RunState.cash_on_hand
	_on_cash_changed(RunState.cash_on_hand, RunState.banked_total)
	_refresh_survival_label()
	_on_combo_changed(FX.combo)
	_refresh_wanted_ui()
	_refresh_build_ui()


func _exit_tree() -> void:
	if RunState.cash_changed.is_connected(_on_cash_changed):
		RunState.cash_changed.disconnect(_on_cash_changed)
	if RunState.kills_changed.is_connected(_on_kills_changed):
		RunState.kills_changed.disconnect(_on_kills_changed)
	if FX.combo_changed.is_connected(_on_combo_changed):
		FX.combo_changed.disconnect(_on_combo_changed)
	if Investigation.progress_changed.is_connected(_on_wanted_changed):
		Investigation.progress_changed.disconnect(_on_wanted_changed)
	if Investigation.wanted_level_up.is_connected(_on_wanted_level_up):
		Investigation.wanted_level_up.disconnect(_on_wanted_level_up)
	if RunState.build != null:
		if RunState.build.slot_changed.is_connected(_on_card_slot_changed):
			RunState.build.slot_changed.disconnect(_on_card_slot_changed)
		if RunState.build.card_opened.is_connected(_on_card_opened):
			RunState.build.card_opened.disconnect(_on_card_opened)
		if RunState.build.stats_changed.is_connected(_on_build_stats_changed):
			RunState.build.stats_changed.disconnect(_on_build_stats_changed)
		if RunState.build.item_acquired.is_connected(_on_item_acquired):
			RunState.build.item_acquired.disconnect(_on_item_acquired)
		if RunState.build.cicada_consumed.is_connected(_on_cicada_consumed):
			RunState.build.cicada_consumed.disconnect(_on_cicada_consumed)
		if RunState.build.weapons_changed.is_connected(_on_weapons_changed):
			RunState.build.weapons_changed.disconnect(_on_weapons_changed)
		if RunState.build.skills_changed.is_connected(_on_skills_changed):
			RunState.build.skills_changed.disconnect(_on_skills_changed)
		if RunState.build.dodge_node_acquired.is_connected(_on_dodge_node_acquired):
			RunState.build.dodge_node_acquired.disconnect(_on_dodge_node_acquired)
		if RunState.build.muyu_merit_changed.is_connected(_on_muyu_merit_changed):
			RunState.build.muyu_merit_changed.disconnect(_on_muyu_merit_changed)
		if RunState.build.shop67_restocked.is_connected(_on_shop67_restocked):
			RunState.build.shop67_restocked.disconnect(_on_shop67_restocked)
		if RunState.build.hero_stat_upgraded.is_connected(_on_hero_stat_upgraded_hud):
			RunState.build.hero_stat_upgraded.disconnect(_on_hero_stat_upgraded_hud)
	if is_instance_valid(_player) and _player is Player:
		var p: Player = _player as Player
		if p.hp_changed.is_connected(_on_player_hp_changed):
			p.hp_changed.disconnect(_on_player_hp_changed)
		if p.bombs_changed.is_connected(_on_player_bombs_changed):
			p.bombs_changed.disconnect(_on_player_bombs_changed)
		if p.player_hurt.is_connected(_on_player_hurt):
			p.player_hurt.disconnect(_on_player_hurt)
		if p.player_netted.is_connected(_on_player_netted):
			p.player_netted.disconnect(_on_player_netted)
		if p.perfect_dodge_triggered.is_connected(_on_perfect_dodge_triggered):
			p.perfect_dodge_triggered.disconnect(_on_perfect_dodge_triggered)
		if p.dash_charges_changed.is_connected(_on_player_dash_charges_changed):
			p.dash_charges_changed.disconnect(_on_player_dash_charges_changed)
		var sr_old: SkillRunner = p.get_skill_runner()
		if is_instance_valid(sr_old):
			if sr_old.skill_cast_started.is_connected(_on_skill_cast_started):
				sr_old.skill_cast_started.disconnect(_on_skill_cast_started)
			if sr_old.skill_ready.is_connected(_on_skill_ready):
				sr_old.skill_ready.disconnect(_on_skill_ready)
	if is_instance_valid(_police_director):
		if _police_director.police_count_changed.is_connected(_on_police_count_changed):
			_police_director.police_count_changed.disconnect(_on_police_count_changed)
		if _police_director.boss_warning.is_connected(_on_boss_warning):
			_police_director.boss_warning.disconnect(_on_boss_warning)
		if _police_director.tank_spawned.is_connected(_on_tank_spawned):
			_police_director.tank_spawned.disconnect(_on_tank_spawned)
		if _police_director.tank_shell_warning.is_connected(_on_tank_shell_warning):
			_police_director.tank_shell_warning.disconnect(_on_tank_shell_warning)
		if _police_director.heli_spawned.is_connected(_on_heli_spawned):
			_police_director.heli_spawned.disconnect(_on_heli_spawned)
		if _police_director.heli_searchlight_spotted.is_connected(_on_heli_searchlight_spotted):
			_police_director.heli_searchlight_spotted.disconnect(_on_heli_searchlight_spotted)
		if _police_director.mech_drop_started.is_connected(_on_mech_drop_started):
			_police_director.mech_drop_started.disconnect(_on_mech_drop_started)


func set_tracking_refs(p_player: Node3D, p_camera: Camera3D) -> void:
	_player = p_player
	_camera = p_camera
	if _mascot_announcer != null:
		_mascot_announcer.set_world_projector(_camera, _player)
	if is_instance_valid(_player) and _player is Player:
		var p: Player = _player as Player
		if not p.hp_changed.is_connected(_on_player_hp_changed):
			p.hp_changed.connect(_on_player_hp_changed)
		if not p.bombs_changed.is_connected(_on_player_bombs_changed):
			p.bombs_changed.connect(_on_player_bombs_changed)
		if not p.player_hurt.is_connected(_on_player_hurt):
			p.player_hurt.connect(_on_player_hurt)
		if not p.player_netted.is_connected(_on_player_netted):
			p.player_netted.connect(_on_player_netted)
		if not p.perfect_dodge_triggered.is_connected(_on_perfect_dodge_triggered):
			p.perfect_dodge_triggered.connect(_on_perfect_dodge_triggered)
		if not p.dash_charges_changed.is_connected(_on_player_dash_charges_changed):
			p.dash_charges_changed.connect(_on_player_dash_charges_changed)
		var sr: SkillRunner = p.get_skill_runner()
		if is_instance_valid(sr):
			if not sr.skill_cast_started.is_connected(_on_skill_cast_started):
				sr.skill_cast_started.connect(_on_skill_cast_started)
			if not sr.skill_ready.is_connected(_on_skill_ready):
				sr.skill_ready.connect(_on_skill_ready)
		_on_player_hp_changed(p.hp, p.max_hp)
		_on_player_bombs_changed(p.bomb_count, p.max_bombs)
		_on_player_dash_charges_changed(p.get_dash_charges(), p.get_max_dash_charges())


func set_police_director(director: PoliceDirector) -> void:
	_police_director = director
	if is_instance_valid(_police_director):
		if not _police_director.police_count_changed.is_connected(_on_police_count_changed):
			_police_director.police_count_changed.connect(_on_police_count_changed)
		if not _police_director.boss_warning.is_connected(_on_boss_warning):
			_police_director.boss_warning.connect(_on_boss_warning)
		if not _police_director.tank_spawned.is_connected(_on_tank_spawned):
			_police_director.tank_spawned.connect(_on_tank_spawned)
		if not _police_director.tank_shell_warning.is_connected(_on_tank_shell_warning):
			_police_director.tank_shell_warning.connect(_on_tank_shell_warning)
		if not _police_director.heli_spawned.is_connected(_on_heli_spawned):
			_police_director.heli_spawned.connect(_on_heli_spawned)
		if not _police_director.heli_searchlight_spotted.is_connected(_on_heli_searchlight_spotted):
			_police_director.heli_searchlight_spotted.connect(_on_heli_searchlight_spotted)
		if not _police_director.mech_drop_started.is_connected(_on_mech_drop_started):
			_police_director.mech_drop_started.connect(_on_mech_drop_started)
	_refresh_wanted_ui()


func set_building_lifecycle(lifecycle: BuildingLifecycle) -> void:
	_building_lifecycle = lifecycle


func show_collapse_warning(building_name: String, world_pos: Vector3 = Vector3.ZERO, has_world_pos: bool = false) -> void:
	if _collapse_warn_label != null:
		_collapse_warn_label.text = "⚠  %s 要塌了！快跑！  ⚠" % building_name
	_collapse_warn_timer = Tuning.COLLAPSE_WARNING_DURATION
	if _collapse_warn_panel != null:
		_collapse_warn_panel.visible = false # 改为右下角小吉祥物喊话，不再显示居中预警大框
	if _mascot_announcer != null:
		_mascot_announcer.push_alert(
			"⚠ 要塌了",
			"%s 要塌了！快跑！" % building_name,
			Tuning.COLLAPSE_WARNING_DURATION,
			3,
			true,
			"collapse_" + building_name,
			world_pos if has_world_pos else null,
			null
		)


func show_demolish_stamp(building_name: String, loss_counted: int) -> void:
	if _demolish_contract == null:
		return
	_demolish_contract.show_contract(building_name, loss_counted)
	if _mascot_announcer != null:
		_mascot_announcer.notify_collapse_finished()


func show_breaking_news_banner(headline: String) -> void:
	if _news_tv_hud == null:
		return
	_news_tv_hud.push_news(headline)


func show_caught_banner() -> void:
	if _caught_banner == null:
		return
	_caught_banner_active = true
	_caught_banner_scale = 2.6
	_caught_banner.scale = Vector2(_caught_banner_scale, _caught_banner_scale)
	_caught_banner.visible = true
	if _portrait != null:
		_portrait.set_dead(true)


func hide_caught_banner() -> void:
	_caught_banner_active = false
	if _caught_banner != null:
		_caught_banner.visible = false
	if _portrait != null:
		_portrait.set_dead(false)


func get_tarot_overlay() -> TarotCardOverlay:
	return _tarot_overlay


func get_mascot_announcer() -> MascotAnnouncerHud:
	return _mascot_announcer


func get_boss_bar_hud() -> BossBarHud:
	return _boss_bar_hud


func bind_maodie_boss(boss: Node) -> void:
	if boss == null or _boss_bar_hud == null:
		return
	_boss_bar_hud.reset_theme_to_maodie()
	if boss.has_signal("battle_started"):
		boss.connect("battle_started", Callable(_boss_bar_hud, "show_boss_intro"))
	if boss.has_signal("hp_changed"):
		boss.connect("hp_changed", Callable(_boss_bar_hud, "update_hp"))
	if boss.has_signal("phase2_started"):
		boss.connect("phase2_started", Callable(_boss_bar_hud, "trigger_phase2_rename"))
	if boss.has_signal("claw_screen_fx"):
		boss.connect("claw_screen_fx", Callable(_boss_bar_hud, "trigger_claw_marks"))
	if boss.has_signal("defeated"):
		boss.connect("defeated", Callable(self, "_on_maodie_boss_defeated"))


func bind_textbook_boss(boss: Node, book_def: Dictionary) -> void:
	if boss == null or _boss_bar_hud == null:
		return
	_boss_bar_hud.configure_boss_theme(book_def)
	boss.connect("attack_started", Callable(_boss_bar_hud, "show_sage_cast").bind(book_def))
	if boss.has_signal("battle_started"):
		boss.connect("battle_started", Callable(_boss_bar_hud, "show_boss_intro"))
	if boss.has_signal("hp_changed"):
		boss.connect("hp_changed", Callable(_boss_bar_hud, "update_hp"))
	if boss.has_signal("phase2_started"):
		boss.connect("phase2_started", Callable(_boss_bar_hud, "trigger_phase2_rename"))
	if boss.has_signal("exam_week_changed"):
		boss.connect("exam_week_changed", Callable(_boss_bar_hud, "set_exam_countdown"))
	if boss.has_signal("ultimate_countdown_tick"):
		boss.connect("ultimate_countdown_tick", Callable(_boss_bar_hud, "set_ultimate_countdown"))
	if boss.has_signal("ultimate_started"):
		boss.connect("ultimate_started", Callable(self, "_on_textbook_ultimate_started").bind(book_def))
	if boss.has_signal("defeated"):
		boss.connect("defeated", Callable(self, "_on_textbook_boss_defeated"))


func _on_textbook_ultimate_started(_ult_id: String, _center: Vector3, _radius: float, _fp: Vector3, book_def: Dictionary) -> void:
	if _boss_bar_hud != null:
		_boss_bar_hud.show_custom_banner(String(book_def.get("ult_title", "终末技")), String(book_def.get("ult_sub", "")), 2.5, true)


func _on_textbook_boss_defeated(_book_type: String, _world_pos: Vector3) -> void:
	if _boss_bar_hud != null:
		_boss_bar_hud.hide_boss_bar(true)


func _on_maodie_boss_defeated(_world_pos: Vector3) -> void:
	if _boss_bar_hud != null:
		_boss_bar_hud.hide_boss_bar(true)


func bind_extra_boss(boss: Node, theme_cfg: Dictionary) -> void:
	if boss == null or _boss_bar_hud == null:
		return
	_boss_bar_hud.configure_boss_theme(theme_cfg)
	boss.connect("battle_started", Callable(_boss_bar_hud, "show_boss_intro"))
	boss.connect("hp_changed", Callable(_boss_bar_hud, "update_hp"))
	if boss.has_signal("phase2_started"):
		boss.connect("phase2_started", Callable(_boss_bar_hud, "trigger_phase2_rename"))
	boss.connect("defeated", Callable(self, "_on_maodie_boss_defeated"))


func bind_police_mech(mech: Node) -> void:
	if mech == null or _boss_bar_hud == null:
		return
	_boss_bar_hud.configure_boss_theme({
		"intro_title": "警用机甲 · 铁壁",
		"intro_sub": "POLICE FINAL DEFENSE · IRON WALL",
		"p1_title": "警用机甲 · 铁壁",
		"p1_sub": "IRON WALL MECH",
		"p2_title": "警用机甲 · 铁壁 [狂暴]",
		"p2_sub": "OVERDRIVE PROTOCOL",
		"p2_banner": "警用机甲狂暴！",
		"p2_banner_sub": "警灯超频 · 火力全开",
		"p2_badge": "狂暴",
		"defeat_title": "警方最终防线已击溃",
		"defeat_sub": "POLICE FINAL DEFENSE SHATTERED",
	})
	if mech.has_signal("battle_started"):
		mech.connect("battle_started", Callable(_boss_bar_hud, "show_boss_intro"))
	if mech.has_signal("hp_changed"):
		mech.connect("hp_changed", Callable(_boss_bar_hud, "update_hp"))
	if mech.has_signal("enraged"):
		mech.connect("enraged", Callable(_boss_bar_hud, "trigger_phase2_rename"))
	if mech.has_signal("defeated"):
		mech.connect("defeated", Callable(self, "_on_police_mech_defeated"))


func _on_police_mech_defeated(_mech: Node, _pos: Vector3) -> void:
	if _boss_bar_hud != null:
		_boss_bar_hud.hide_boss_bar(true)
	show_breaking_news_banner("警方最终防线已击溃！「警用机甲 · 铁壁」已被彻底摧毁！")


## 画中世界：警力说明用不上，收起来；右上角的小电视留着，跟四个角一样缩小一圈
func set_stage_mode() -> void:
	if is_instance_valid(_wanted_info_label):
		_wanted_info_label.visible = false
		_wanted_info_label.modulate.a = 0.0
	if is_instance_valid(_news_tv_hud):
		_news_tv_hud.pivot_offset = Vector2(NewsTvHud.PANEL_W, 0.0)
		_news_tv_hud.scale = Vector2.ONE * 0.88
	_calm_corners()


## 画中世界：四个角整体缩小一圈，把画面中间让出来；用不上的收掉
const CORNER_SCALE: float = 0.80
func _calm_corners() -> void:
	if _concept_hud.stage:
		return
	_concept_hud.stage = true
	var root: Control = _concept_hud.get_parent() as Control
	(root.get_node(^"WantedHolder") as Control).visible = false
	var at: int = _concept_hud.get_index() + 1
	var tl: Array = [_concept_hud.group_tl, _cash_title, _cash_cutout, _stat_afford_arrow, _auto_train_label, _combo_burst, _ticket_debuff_hud]
	var bl: Array = [_concept_hud.group_bl, _tarot_strip, _portrait.get_parent(), _dodge_badges_box, _skill_slots_box, _item_icons_hud]
	for g: Array in [[tl, "CornerTL", 0.0], [bl, "CornerBL", 1.0]]:
		var holder := Control.new()
		holder.name = String(g[1])
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(holder)
		root.move_child(holder, at)
		at += 1
		holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var bottom: float = g[2]
		var fit := func() -> void: holder.pivot_offset = Vector2(0.0, holder.size.y * bottom)
		holder.resized.connect(fit)
		fit.call()
		holder.scale = Vector2.ONE * CORNER_SCALE
		for c: Variant in g[0]:
			if is_instance_valid(c):
				(c as Control).reparent(holder, false)
	if is_instance_valid(_mascot_announcer):
		_mascot_announcer.set_calm()
	_hint_label.visible = false # 闯关时换成 KeyHints 那排键帽
	_refresh_skill_slots()


## 换过键以后，写着键名的地方重画
func refresh_key_names() -> void:
	_refresh_skill_slots()


func set_stage_quota(k: float) -> void:
	if is_instance_valid(_concept_hud):
		_concept_hud.stage_k = k


## Boss 单挑时只留主角、Boss 和血条，别的都淡出
func set_duel_mode(on: bool) -> void:
	if is_instance_valid(_concept_hud):
		_concept_hud.duel = on
	var holder: Control = _wanted_info_label.get_parent() as Control if is_instance_valid(_wanted_info_label) else null
	for c: Control in [_hint_label, _collapse_warn_panel, _demolish_contract, holder, _mascot_announcer]:
		if is_instance_valid(c):
			c.create_tween().tween_property(c, "modulate:a", 0.0 if on else 1.0, 0.3)


func _build_ui() -> void:
	var font: Font = P5Theme.heavy_font()

	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# 0. 全屏边缘泛红晕影（低血量 / 受伤）
	var vig := ColorRect.new()
	vig.name = "HurtVignette"
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = _VIGNETTE_SHADER_CODE
	_vignette_mat = ShaderMaterial.new()
	_vignette_mat.shader = sh
	_vignette_mat.set_shader_parameter("edge_color", Palette.POLICE_ALERT_RED)
	_vignette_mat.set_shader_parameter("intensity", 0.0)
	vig.material = _vignette_mat
	root.add_child(vig)
	vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# 0.5 完美闪避青金色边缘闪光晕影
	var dodge_vig := ColorRect.new()
	dodge_vig.name = "DodgeVignette"
	dodge_vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dodge_vignette_mat = ShaderMaterial.new()
	_dodge_vignette_mat.shader = sh
	_dodge_vignette_mat.set_shader_parameter("edge_color", Palette.PERFECT_DODGE_EDGE)
	_dodge_vignette_mat.set_shader_parameter("intensity", 0.0)
	dodge_vig.material = _dodge_vignette_mat
	root.add_child(dodge_vig)
	dodge_vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# 0.6 催泪弹毒雾：屏幕边缘灰绿色暗角 + 视野变暗
	_gas_dim_rect = ColorRect.new()
	_gas_dim_rect.name = "TearGasDimOverlay"
	_gas_dim_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gas_dim_rect.color = Color(0.14, 0.24, 0.14, 0.0)
	root.add_child(_gas_dim_rect)
	_gas_dim_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var gas_vig := ColorRect.new()
	gas_vig.name = "TearGasVignette"
	gas_vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gas_vignette_mat = ShaderMaterial.new()
	_gas_vignette_mat.shader = sh
	_gas_vignette_mat.set_shader_parameter("edge_color", Color(0.30, 0.56, 0.28, 1.0))
	_gas_vignette_mat.set_shader_parameter("intensity", 0.0)
	gas_vig.material = _gas_vignette_mat
	root.add_child(gas_vig)
	gas_vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# 0.8 第一波 UI：按设定图 1:1 还原的底图和各状态格（数据从下面的旧节点读，旧节点隐藏）
	_concept_hud = ConceptHud.new()
	_concept_hud.hud = self
	root.add_child(_concept_hud)
	_tarot_strip = TarotStrip.new()
	_tarot_strip.name = "TarotStrip"
	root.add_child(_tarot_strip)
	add_child(DuoBanner.new())

	# 1. 左上：累计造成损失金额（大字）
	_cash_label = Label.new()
	_cash_label.position = Vector2(24.0, 14.0)
	_cash_label.text = "造成损失 ¥0"
	_cash_label.add_theme_font_override(&"font", font)
	_cash_label.add_theme_font_size_override(&"font_size", Tuning.HUD_COIN_FONT_SIZE)
	_cash_label.add_theme_color_override(&"font_color", Palette.COIN)
	_cash_label.add_theme_color_override(&"font_outline_color", Palette.OUTLINE)
	_cash_label.add_theme_constant_override(&"outline_size", 7)
	root.add_child(_cash_label)
	_cash_label.visible = false # 第一波 UI：改用下面的剪报拼贴分数

	_cash_title = CutoutCounter.new()
	_cash_title.font_size = 36
	_cash_title.idle_wiggle = 0.5
	_cash_title.preset = 1
	_cash_title.max_width = 186.0
	_cash_title.position = Vector2(14.0, 12.0)
	root.add_child(_cash_title)
	_cash_title.set_text("造成损失")
	_cash_cutout = CutoutCounter.new()
	_cash_cutout.font_size = 44
	_cash_cutout.position = Vector2(204.0, 10.0)
	_cash_cutout.max_width = 200.0
	_cash_cutout.preset = 2
	root.add_child(_cash_cutout)
	_cash_cutout.set_value(0, false)

	# 现金旁可买基础属性小箭头（有属性买得起时点亮，不弹窗）
	_stat_afford_arrow = StatAffordArrowControl.new()
	_stat_afford_arrow.name = "StatAffordArrow"
	_stat_afford_arrow.position = Vector2(408.0, 22.0)
	_stat_afford_arrow.visible = false
	root.add_child(_stat_afford_arrow)

	# 角落提示：67 商店到货（右上角紧凑 P5 标签）
	_shop_toast_panel = PanelContainer.new()
	_shop_toast_panel.name = "Shop67RestockToast"
	_shop_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shop_toast_panel.anchor_left = 1.0
	_shop_toast_panel.anchor_right = 1.0
	_shop_toast_panel.anchor_top = 0.0
	_shop_toast_panel.anchor_bottom = 0.0
	_shop_toast_panel.offset_left = -260.0
	_shop_toast_panel.offset_right = -18.0
	_shop_toast_panel.offset_top = 18.0
	_shop_toast_panel.offset_bottom = 58.0
	_shop_toast_panel.visible = false
	var st_sb := P5Theme.style(P5Theme.RED, P5Theme.CREAM, 3, 0.14, P5Theme.BLACK)
	st_sb.content_margin_left = 14.0
	st_sb.content_margin_right = 14.0
	st_sb.content_margin_top = 5.0
	st_sb.content_margin_bottom = 5.0
	_shop_toast_panel.add_theme_stylebox_override(&"panel", st_sb)
	root.add_child(_shop_toast_panel)

	_shop_toast_label = Label.new()
	_shop_toast_label.text = "67 商店到货 · Esc"
	_shop_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_shop_toast_label.add_theme_font_override(&"font", font)
	_shop_toast_label.add_theme_font_size_override(&"font_size", 17)
	_shop_toast_label.add_theme_color_override(&"font_color", P5Theme.WHITE)
	_shop_toast_label.add_theme_color_override(&"font_outline_color", P5Theme.BLACK)
	_shop_toast_label.add_theme_constant_override(&"outline_size", 4)
	_shop_toast_panel.add_child(_shop_toast_label)

	# 自动练属性 HUD 轻量飘字（如“力量 Lv.4”）
	_auto_train_label = Label.new()
	_auto_train_label.name = "AutoTrainToast"
	_auto_train_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_auto_train_label.position = Vector2(204.0, 62.0)
	_auto_train_label.visible = false
	_auto_train_label.add_theme_font_override(&"font", font)
	_auto_train_label.add_theme_font_size_override(&"font_size", 20)
	_auto_train_label.add_theme_color_override(&"font_color", Color(0.38, 1.0, 0.48))
	_auto_train_label.add_theme_color_override(&"font_outline_color", P5Theme.BLACK)
	_auto_train_label.add_theme_constant_override(&"outline_size", 5)
	root.add_child(_auto_train_label)

	# 左上：存活时间 + 消灭数
	_survival_label = Label.new()
	_survival_label.position = Vector2(20.0, 86.0)
	_survival_label.rotation = deg_to_rad(-2.0)
	var tag_style := StyleBoxFlat.new()
	tag_style.bg_color = P5Theme.CREAM
	tag_style.border_color = P5Theme.BLACK
	tag_style.set_border_width_all(2)
	tag_style.content_margin_left = 10.0
	tag_style.content_margin_right = 10.0
	tag_style.content_margin_top = 1.0
	tag_style.content_margin_bottom = 1.0
	tag_style.skew = Vector2(0.18, 0.0)
	_survival_label.add_theme_stylebox_override(&"normal", tag_style)
	_survival_label.text = "存活 00:00   消灭 0"
	_survival_label.add_theme_font_override(&"font", font)
	_survival_label.add_theme_font_size_override(&"font_size", 21)
	_survival_label.add_theme_color_override(&"font_color", P5Theme.INK)
	_survival_label.add_theme_constant_override(&"outline_size", 0)
	root.add_child(_survival_label)

	# 左上：连击数
	_combo_burst = StarBurstControl.new()
	_combo_burst.size = Vector2(135.0, 112.0)
	_combo_burst.pivot_offset = _combo_burst.size * 0.5
	_combo_burst.position = Vector2(232.0, 58.0)
	_combo_burst.visible = false
	root.add_child(_combo_burst)

	_combo_label = Label.new()
	_combo_label.position = Vector2(0.0, 0.0)
	_combo_label.size = _combo_burst.size
	_combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_combo_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_combo_label.rotation = deg_to_rad(-6.0)
	_combo_label.pivot_offset = _combo_burst.size * 0.5
	_combo_label.text = ""
	_combo_label.visible = false
	_combo_label.add_theme_font_override(&"font", font)
	_combo_label.add_theme_font_size_override(&"font_size", 22)
	_combo_label.add_theme_color_override(&"font_color", P5Theme.WHITE)
	_combo_label.add_theme_color_override(&"font_outline_color", P5Theme.BLACK)
	_combo_label.add_theme_constant_override(&"outline_size", 8)
	_combo_burst.add_child(_combo_label)
	_combo_label.modulate = Color(1, 1, 1, 0) # 字改由连击星自己画（大小字）

	# 2. 屏幕上方中央：无限通缉等级与进度条
	_build_wanted_bar(root, font)

	# 3. 底部操作提示（缩成紧凑单行，置于底部道具栏下方并给右下角小吉祥物让位）
	_hint_label = Label.new()
	_hint_label.anchor_left = 0.0
	_hint_label.anchor_right = 0.0
	_hint_label.anchor_top = 1.0
	_hint_label.anchor_bottom = 1.0
	_hint_label.offset_left = 602.0
	_hint_label.offset_right = 1126.0
	_hint_label.offset_top = -18.0
	_hint_label.offset_bottom = -1.0
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_hint_label.text = "%s 移动  %s 砸  %s 炸弹  %s 脚下雷  %s 冲撞  %s/%s 招式  Esc 暂停/商店  %s 重开" % [Keys.walk(), Keys.text("attack"), Keys.text("throw"), Keys.text("drop"), Keys.text("dash"), Keys.text("skill1"), Keys.text("skill2"), Keys.text("restart")]
	_hint_label.add_theme_font_override(&"font", font)
	_hint_label.add_theme_font_size_override(&"font_size", 11)
	_hint_label.add_theme_color_override(&"font_color", Color(P5Theme.CREAM, 0.88))
	_hint_label.add_theme_color_override(&"font_outline_color", P5Theme.BLACK)
	_hint_label.add_theme_constant_override(&"outline_size", 3)
	root.add_child(_hint_label)

	# 4. 左下：玩家血条 + 4 格武器栏 + 闪避分支与冲刺充能条 + 炸弹数 + 碎卡槽 + 迷你牌 + 诅咒 + 道具列
	_card_slot_base_offset.x += PORTRAIT_SPACE
	var bl_first: int = root.get_child_count()
	_build_hp_bar(root, font)
	_build_weapon_slots(root, font)
	_build_dodge_hud(root, font)
	_build_bomb_counter(root, font)
	_build_cards_and_items_hud(root, font)
	for i: int in range(bl_first, root.get_child_count()):
		var c: Control = root.get_child(i) as Control
		if c == null or c == _card_slot_holder or c == _tarot_overlay:
			continue
		if is_equal_approx(c.anchor_left, 0.0) and is_equal_approx(c.anchor_right, 0.0):
			c.offset_left += PORTRAIT_SPACE
			c.offset_right += PORTRAIT_SPACE

	_portrait = HudPortraitControl.new()
	_portrait.name = "Portrait"
	# 设定图里头像框的位置：(20,576) 起 180x129，框由 ConceptHud 底图画，这里只放人
	_portrait.show_frame = false
	_portrait.inner_frac = Rect2(-1.0, 0.0, 3.0, 5.0) # 裁剪交给下面的头像框遮罩
	# 头像框遮罩：精确贴合 frame_bl.png 头像框米白内边；头顶出框，底边贴满无红缝
	var portrait_clip := PolyMask.new()
	portrait_clip.anchor_top = 1.0
	portrait_clip.anchor_bottom = 1.0
	portrait_clip.offset_top = -230.0
	portrait_clip.offset_right = 690.0
	portrait_clip.points = PackedVector2Array([
		Vector2(18.0, 0.0),
		Vector2(186.0, 0.0),
		Vector2(186.0, 152.0),
		Vector2(194.0, 173.0),
		Vector2(188.0, 191.5),
		Vector2(47.5, 209.3),
		Vector2(29.5, 96.0),
		Vector2(18.0, 96.0),
	])
	root.add_child(portrait_clip)
	_portrait.position = Vector2(21.0, 96.0)
	_portrait.size = Vector2(180.0, 129.0)
	portrait_clip.add_child(_portrait)

	# 旧的状态格：数据还在更新，但画面交给 ConceptHud 与底部道具图标栏
	for old: Control in [_survival_label, _hp_label.get_parent() as Control, _weapon_slots_box, _dash_charges_bar, _bomb_label.get_parent() as Control, _card_slot_holder, _wanted_title_label.get_parent() as Control, _items_list_label]:
		if old != null:
			old.modulate = Color(1, 1, 1, 0)
	# 设定图里没有的几项放进空位
	_dodge_badges_box.offset_left = 600.0 # 5、6 号武器格右边，冲刺条正上方
	_dodge_badges_box.offset_right = 814.0
	_dodge_badges_box.offset_top = -126.0
	_dodge_badges_box.offset_bottom = -92.0
	_items_list_label.offset_left = 470.0
	_items_list_label.offset_right = 680.0
	_items_list_label.offset_top = -232.0
	_items_list_label.offset_bottom = -130.0

	# 4.8 底部道具图标栏（位于炸弹计数框右侧，至右下角小吉祥物左侧）
	_item_icons_hud = ItemIconsHud.new()
	_item_icons_hud.name = "ItemIconsHud"
	root.add_child(_item_icons_hud)

	# 4.9 左下角主动招式两格（F / C，置于武器与冲刺条右上方空位，不遮挡现有 HUD）
	_build_skill_slots(root, font)

	# 5. 屏幕边缘指示器：警察与 Boss 小红箭头池（最多显示最近的 14 个）
	_police_indicators.clear()
	for _i: int in range(14):
		var ind := PoliceIndicatorControl.new()
		ind.visible = false
		root.add_child(ind)
		_police_indicators.append(ind)

	# 5.2 狙击手屏幕边缘红色大字“危”池（最多 2 名狙击手）
	_sniper_dangers.clear()
	for _si: int in range(2):
		var sd := SniperDangerControl.new()
		sd.visible = false
		root.add_child(sd)
		_sniper_dangers.append(sd)

	# 5.3 罚单员 debuff 图标（左上造成损失下方）
	_ticket_debuff_hud = TicketDebuffControl.new()
	_ticket_debuff_hud.name = "TicketDebuffHud"
	_ticket_debuff_hud.position = Vector2(18.0, 126.0)
	_ticket_debuff_hud.visible = false
	root.add_child(_ticket_debuff_hud)

	# 5.5 重建中建筑屏幕边缘指示箭头池 + 19 号火箭浣熊最值钱建筑箭头
	_rebuild_indicators.clear()
	for _ri: int in range(4):
		var rind := RebuildIndicatorControl.new()
		rind.visible = false
		root.add_child(rind)
		_rebuild_indicators.append(rind)

	_rocket_indicator = RebuildIndicatorControl.new()
	_rocket_indicator.name = "RocketValuableBuildingIndicator"
	_rocket_indicator.visible = false
	root.add_child(_rocket_indicator)

	# 5.8 M4-2 倒塌预警条、强拆成功红印章与重大新闻滑入横幅
	_build_m42_overlays(root, font)

	# 6. 屏幕中央“被捕！”大字
	_caught_banner = Label.new()
	_caught_banner.anchor_left = 0.5
	_caught_banner.anchor_right = 0.5
	_caught_banner.anchor_top = 0.5
	_caught_banner.anchor_bottom = 0.5
	_caught_banner.offset_left = -260.0
	_caught_banner.offset_right = 260.0
	_caught_banner.offset_top = -90.0
	_caught_banner.offset_bottom = 90.0
	_caught_banner.pivot_offset = Vector2(260.0, 90.0)
	_caught_banner.rotation = deg_to_rad(-6.0)
	_caught_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caught_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caught_banner.text = "被捕！"
	_caught_banner.visible = false
	_caught_banner.add_theme_font_override(&"font", font)
	_caught_banner.add_theme_font_size_override(&"font_size", 118)
	_caught_banner.add_theme_color_override(&"font_color", Palette.POLICE_ALERT_RED)
	_caught_banner.add_theme_color_override(&"font_outline_color", Palette.OUTLINE)
	_caught_banner.add_theme_constant_override(&"outline_size", 14)
	root.add_child(_caught_banner)

	# 7. 3D 全息塔罗牌开牌演出层
	_tarot_overlay = TarotCardOverlayScript.new() as TarotCardOverlay
	_tarot_overlay.name = "TarotCardOverlay"
	root.add_child(_tarot_overlay)


func _build_m42_overlays(root: Control, font: Font) -> void:
	# 1. “要塌了！” 2D 闪烁预警提示
	_collapse_warn_panel = PanelContainer.new()
	_collapse_warn_panel.name = "CollapseWarnPanel"
	_collapse_warn_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_collapse_warn_panel.anchor_left = 0.5
	_collapse_warn_panel.anchor_right = 0.5
	_collapse_warn_panel.anchor_top = 0.22
	_collapse_warn_panel.anchor_bottom = 0.22
	_collapse_warn_panel.offset_left = -280.0
	_collapse_warn_panel.offset_right = 280.0
	_collapse_warn_panel.offset_top = -34.0
	_collapse_warn_panel.offset_bottom = 34.0
	var warn_style := StyleBoxFlat.new()
	warn_style.bg_color = Color(Palette.STAMP_RED.r, Palette.STAMP_RED.g, Palette.STAMP_RED.b, 0.86)
	warn_style.border_color = Palette.WARNING_AMBER
	warn_style.set_border_width_all(4)
	warn_style.set_corner_radius_all(8)
	_collapse_warn_panel.add_theme_stylebox_override(&"panel", warn_style)
	_collapse_warn_panel.visible = false
	root.add_child(_collapse_warn_panel)

	_collapse_warn_label = Label.new()
	_collapse_warn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_collapse_warn_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_collapse_warn_label.text = "⚠ 要塌了！快跑！ ⚠"
	_collapse_warn_label.add_theme_font_override(&"font", font)
	_collapse_warn_label.add_theme_font_size_override(&"font_size", 32)
	_collapse_warn_label.add_theme_color_override(&"font_color", Palette.WARNING_AMBER)
	_collapse_warn_label.add_theme_color_override(&"font_outline_color", Palette.OUTLINE)
	_collapse_warn_label.add_theme_constant_override(&"outline_size", 7)
	_collapse_warn_panel.add_child(_collapse_warn_label)

	# 2. 右侧滑入的"强拆成功"合同通知书
	_demolish_contract = DemolishContractControl.new()
	_demolish_contract.name = "DemolishContract"
	root.add_child(_demolish_contract)

	# 3. 右上角小电视 + P5 对话气泡式新闻播报
	_news_tv_hud = NewsTvHud.new()
	_news_tv_hud.name = "NewsTvHud"
	root.add_child(_news_tv_hud)

	# 4. 右下角小吉祥物（紧急提醒员：替代居中楼塌预警并接管低血/Boss/被网等提醒）
	_mascot_announcer = MascotAnnouncerHud.new()
	_mascot_announcer.name = "MascotAnnouncer"
	root.add_child(_mascot_announcer)
	_mascot_announcer.attach_leap_overlay(root)

	# 5. 耄耋 Boss 底部血条、名号演出与全屏红爪痕层
	_boss_bar_hud = BossBarHud.new()
	_boss_bar_hud.name = "BossBarHud"
	root.add_child(_boss_bar_hud)


func _build_wanted_bar(root: Control, font: Font) -> void:
	var holder := Control.new()
	holder.name = "WantedHolder"
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.anchor_left = 0.5
	holder.anchor_right = 0.5
	holder.anchor_top = 0.0
	holder.anchor_bottom = 0.0
	holder.offset_left = -280.0
	holder.offset_right = 280.0
	holder.offset_top = 10.0
	holder.offset_bottom = 104.0
	root.add_child(holder)

	_wanted_title_label = Label.new()
	_wanted_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wanted_title_label.position = Vector2(0.0, 0.0)
	_wanted_title_label.size = Vector2(560.0, 30.0)
	_wanted_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wanted_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_wanted_title_label.text = "通缉 ★  Lv.1"
	_wanted_title_label.add_theme_font_override(&"font", font)
	P5Kit.add_frame(holder, P5Kit.TITLE_PLATE, P5Kit.TITLE_SIZE, Vector2(175.0, -4.0))
	_wanted_title_label.position = Vector2(180.0, -2.0)
	_wanted_title_label.size = Vector2(250.0, 34.0)
	_wanted_title_label.add_theme_font_size_override(&"font_size", 18)
	_wanted_title_label.add_theme_color_override(&"font_color", P5Theme.CREAM)
	_wanted_title_label.add_theme_constant_override(&"outline_size", 0)
	holder.add_child(_wanted_title_label)

	_wanted_bar_panel = Panel.new()
	_wanted_bar_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	P5Kit.add_frame(holder, P5Kit.WANTED_FRAME, P5Kit.WANTED_SIZE, Vector2(45.0, 34.0))
	_wanted_bar_panel.position = Vector2(45.0, 34.0) + P5Kit.WANTED_INNER.position
	_wanted_bar_panel.size = P5Kit.WANTED_INNER.size
	_wanted_bar_style = StyleBoxFlat.new()
	_wanted_bar_style.bg_color = Color(0, 0, 0, 0)
	_wanted_bar_style.border_color = P5Theme.CREAM
	_wanted_bar_panel.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	_wanted_bar_panel.add_theme_stylebox_override(&"panel", P5Theme.style(Color.WHITE, Color(0, 0, 0, 0), 0, 0.5, Color(0, 0, 0, 0)))
	holder.add_child(_wanted_bar_panel)

	_wanted_bar_fill = ColorRect.new()
	_wanted_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wanted_bar_fill.color = Palette.INV_ACTIVE_FILL
	_wanted_bar_fill.anchor_left = 0.0
	_wanted_bar_fill.anchor_top = 0.0
	_wanted_bar_fill.anchor_bottom = 1.0
	_wanted_bar_fill.anchor_right = 0.0
	_wanted_bar_fill.offset_left = 0.0
	_wanted_bar_fill.offset_top = 0.0
	_wanted_bar_fill.offset_right = 0.0
	_wanted_bar_fill.offset_bottom = 0.0
	_wanted_bar_panel.add_child(_wanted_bar_fill)

	_wanted_bar_text = Label.new()
	_wanted_bar_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wanted_bar_text.anchor_left = 0.0
	_wanted_bar_text.anchor_right = 1.0
	_wanted_bar_text.anchor_top = 0.0
	_wanted_bar_text.anchor_bottom = 1.0
	_wanted_bar_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wanted_bar_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_wanted_bar_text.text = "升级进度 0%"
	_wanted_bar_text.add_theme_font_override(&"font", font)
	_wanted_bar_text.add_theme_font_size_override(&"font_size", 13)
	_wanted_bar_text.add_theme_color_override(&"font_color", Palette.UI_TEXT)
	_wanted_bar_text.add_theme_color_override(&"font_outline_color", Palette.OUTLINE)
	_wanted_bar_text.add_theme_constant_override(&"outline_size", 4)
	holder.add_child(_wanted_bar_text)
	_wanted_bar_text.anchor_right = 0.0
	_wanted_bar_text.anchor_bottom = 0.0
	_wanted_bar_text.position = Vector2(45.0, 34.0)
	_wanted_bar_text.size = P5Kit.WANTED_SIZE

	_wanted_info_label = Label.new()
	_wanted_info_label.visible = not StageRun.active
	_wanted_info_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wanted_info_label.position = Vector2(-30.0, 72.0)
	_wanted_info_label.size = Vector2(620.0, 24.0)
	_wanted_info_label.add_theme_stylebox_override(&"normal", P5Theme.style(Color(P5Theme.BLACK, 0.82), Color(0, 0, 0, 0), 0, 0.3, Color(0, 0, 0, 0)))
	_wanted_info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wanted_info_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_wanted_info_label.text = ""
	_wanted_info_label.add_theme_font_override(&"font", font)
	_wanted_info_label.add_theme_font_size_override(&"font_size", 15)
	_wanted_info_label.add_theme_color_override(&"font_color", Palette.UI_TEXT)
	_wanted_info_label.add_theme_color_override(&"font_outline_color", Palette.OUTLINE)
	_wanted_info_label.add_theme_constant_override(&"outline_size", 4)
	holder.add_child(_wanted_info_label)


func _build_hp_bar(root: Control, font: Font) -> void:
	var panel := Panel.new()
	panel.name = "HPBarPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.anchor_left = 0.0
	panel.anchor_right = 0.0
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 24.0
	panel.offset_top = -70.0
	panel.offset_right = 24.0 + P5Kit.HP_SIZE.x
	panel.offset_bottom = -70.0 + P5Kit.HP_SIZE.y
	panel.add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	root.add_child(panel)
	P5Kit.add_frame(panel, P5Kit.HP_FRAME, P5Kit.HP_SIZE)
	var hp_mask: Control = P5Kit.add_mask(panel, P5Kit.HP_INNER, 7.0)

	_hp_trail_rect = ColorRect.new()
	_hp_trail_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_trail_rect.color = Color(P5Theme.CREAM, 0.7)
	_hp_trail_rect.anchor_left = 0.0
	_hp_trail_rect.anchor_top = 0.0
	_hp_trail_rect.anchor_bottom = 1.0
	_hp_trail_rect.anchor_right = 1.0
	_hp_trail_rect.offset_left = 0.0
	_hp_trail_rect.offset_top = 0.0
	_hp_trail_rect.offset_right = 0.0
	_hp_trail_rect.offset_bottom = 0.0
	hp_mask.add_child(_hp_trail_rect)

	_hp_fill_rect = ColorRect.new()
	_hp_fill_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_fill_rect.color = P5Theme.RED
	_hp_fill_rect.anchor_left = 0.0
	_hp_fill_rect.anchor_top = 0.0
	_hp_fill_rect.anchor_bottom = 1.0
	_hp_fill_rect.anchor_right = 1.0
	_hp_fill_rect.offset_left = 0.0
	_hp_fill_rect.offset_top = 0.0
	_hp_fill_rect.offset_right = 0.0
	_hp_fill_rect.offset_bottom = 0.0
	hp_mask.add_child(_hp_fill_rect)
	var hp_shine := ColorRect.new()
	hp_shine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_shine.color = Color(1.0, 1.0, 1.0, 0.28)
	hp_shine.anchor_right = 1.0
	hp_shine.anchor_bottom = 0.28
	_hp_fill_rect.add_child(hp_shine)

	_hp_label = Label.new()
	_hp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_label.offset_left = P5Kit.HP_INNER.position.x
	_hp_label.offset_right = -(P5Kit.HP_SIZE.x - P5Kit.HP_INNER.end.x)
	_hp_label.anchor_left = 0.0
	_hp_label.anchor_right = 1.0
	_hp_label.anchor_top = 0.0
	_hp_label.anchor_bottom = 1.0
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_label.text = "HP 100 / 100"
	_hp_label.add_theme_font_override(&"font", font)
	_hp_label.add_theme_font_size_override(&"font_size", 22)
	_hp_label.add_theme_color_override(&"font_color", P5Theme.WHITE)
	_hp_label.add_theme_color_override(&"font_outline_color", P5Theme.BLACK)
	_hp_label.add_theme_constant_override(&"outline_size", 6)
	panel.add_child(_hp_label)


func _build_weapon_slots(root: Control, font: Font) -> void:
	_weapon_slots_box = HBoxContainer.new()
	_weapon_slots_box.name = "WeaponSlotsBox"
	_weapon_slots_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_weapon_slots_box.anchor_left = 0.0
	_weapon_slots_box.anchor_right = 0.0
	_weapon_slots_box.anchor_top = 1.0
	_weapon_slots_box.anchor_bottom = 1.0
	_weapon_slots_box.offset_left = 28.0
	_weapon_slots_box.offset_top = -142.0
	_weapon_slots_box.offset_right = 300.0
	_weapon_slots_box.offset_bottom = -74.0
	_weapon_slots_box.add_theme_constant_override(&"separation", 2)
	root.add_child(_weapon_slots_box)

	_weapon_slots.clear()
	for _i: int in range(Tuning.WEAPON_MAX_SLOTS):
		var slot := WeaponSlotControl.new()
		slot.ui_font = font
		_weapon_slots_box.add_child(slot)
		_weapon_slots.append(slot)


func _build_skill_slots(root: Control, font: Font) -> void:
	_skill_slots_box = HBoxContainer.new()
	_skill_slots_box.name = "SkillSlotsBox"
	_skill_slots_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skill_slots_box.anchor_left = 0.0
	_skill_slots_box.anchor_right = 0.0
	_skill_slots_box.anchor_top = 1.0
	_skill_slots_box.anchor_bottom = 1.0
	_skill_slots_box.offset_left = 466.0
	_skill_slots_box.offset_top = -219.0
	_skill_slots_box.offset_right = 634.0
	_skill_slots_box.offset_bottom = -147.0
	_skill_slots_box.add_theme_constant_override(&"separation", 8)
	root.add_child(_skill_slots_box)

	_skill_slots.clear()
	var keys: Array[String] = [Keys.text("skill1"), Keys.text("skill2")]
	for i: int in range(Tuning.SKILL_MAX_SLOTS):
		var sslot := SkillSlotControl.new()
		sslot.name = "SkillSlot_%s" % ["F", "C"][i]
		sslot.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		sslot.set_skill_data(keys[i], "", font)
		_skill_slots_box.add_child(sslot)
		_skill_slots.append(sslot)


func _build_dodge_hud(root: Control, font: Font) -> void:
	_dodge_badges_box = HBoxContainer.new()
	_dodge_badges_box.name = "DodgeBadgesBox"
	_dodge_badges_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dodge_badges_box.anchor_left = 0.0
	_dodge_badges_box.anchor_right = 0.0
	_dodge_badges_box.anchor_top = 1.0
	_dodge_badges_box.anchor_bottom = 1.0
	_dodge_badges_box.offset_left = 322.0
	_dodge_badges_box.offset_top = -142.0
	_dodge_badges_box.offset_right = 522.0
	_dodge_badges_box.offset_bottom = -108.0
	_dodge_badges_box.add_theme_constant_override(&"separation", 5)
	root.add_child(_dodge_badges_box)

	_dodge_badges.clear()
	for branch_id: String in DodgeTreeDefs.ALL_BRANCHES:
		var badge := DodgeBranchBadgeControl.new()
		badge.set_branch_data(branch_id, 0, font)
		_dodge_badges_box.add_child(badge)
		_dodge_badges[branch_id] = badge

	_dash_charges_bar = DashChargesBarControl.new()
	_dash_charges_bar.name = "DashChargesBar"
	_dash_charges_bar.ui_font = font
	_dash_charges_bar.anchor_left = 0.0
	_dash_charges_bar.anchor_right = 0.0
	_dash_charges_bar.anchor_top = 1.0
	_dash_charges_bar.anchor_bottom = 1.0
	_dash_charges_bar.offset_left = 318.0
	_dash_charges_bar.offset_top = -104.0
	_dash_charges_bar.offset_right = 318.0 + P5Kit.DASH_SIZE.x
	_dash_charges_bar.offset_bottom = -104.0 + P5Kit.DASH_SIZE.y
	root.add_child(_dash_charges_bar)


func _build_bomb_counter(root: Control, font: Font) -> void:
	var panel := Panel.new()
	panel.name = "BombCounterPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.anchor_left = 0.0
	panel.anchor_right = 0.0
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 318.0
	panel.offset_top = -66.0
	panel.offset_right = 318.0 + P5Kit.BOMB_SIZE.x
	panel.offset_bottom = -66.0 + P5Kit.BOMB_SIZE.y

	panel.add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	root.add_child(panel)
	P5Kit.add_frame(panel, P5Kit.BOMB_PLATE, P5Kit.BOMB_SIZE)

	_bomb_label = Label.new()
	_bomb_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bomb_label.position = Vector2(16.0, P5Kit.BOMB_INNER.position.y)
	_bomb_label.size = Vector2(84.0, P5Kit.BOMB_INNER.size.y)
	_bomb_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_bomb_label.text = "炸弹 3/5"
	_bomb_label.add_theme_font_override(&"font", font)
	_bomb_label.add_theme_font_size_override(&"font_size", 18)
	_bomb_label.add_theme_color_override(&"font_color", P5Theme.CREAM)
	_bomb_label.add_theme_constant_override(&"outline_size", 0)
	panel.add_child(_bomb_label)

	_bomb_dots = BombDotsControl.new()
	_bomb_dots.position = Vector2(96.0, P5Kit.BOMB_INNER.position.y)
	_bomb_dots.size = Vector2(90.0, P5Kit.BOMB_INNER.size.y)
	_bomb_dots.set_counts(Tuning.BOMB_START_COUNT, Tuning.BOMB_MAX_COUNT)
	panel.add_child(_bomb_dots)


func _build_cards_and_items_hud(root: Control, font: Font) -> void:
	_card_slot_holder = Control.new()
	_card_slot_holder.name = "CardSlotHolder"
	_card_slot_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_slot_holder.anchor_left = 0.0
	_card_slot_holder.anchor_right = 0.0
	_card_slot_holder.anchor_top = 1.0
	_card_slot_holder.anchor_bottom = 1.0
	_card_slot_holder.offset_left = _card_slot_base_offset.x
	_card_slot_holder.offset_top = _card_slot_base_offset.y
	_card_slot_holder.offset_right = _card_slot_base_offset.x + P5Kit.SHARD_SIZE.x
	_card_slot_holder.offset_bottom = _card_slot_base_offset.y + P5Kit.SHARD_SIZE.y
	root.add_child(_card_slot_holder)

	_card_slot_bar = CardSlotBarControl.new()
	_card_slot_bar.capacity = Tuning.CARD_SLOT_CAPACITY
	_card_slot_bar.position = Vector2.ZERO
	_card_slot_bar.size = P5Kit.SHARD_SIZE
	_card_slot_holder.add_child(_card_slot_bar)

	_card_slot_label = Label.new()
	_card_slot_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_slot_label.position = Vector2(P5Kit.SHARD_INNER.position.x + 90.0, 0.0)
	_card_slot_label.size = Vector2(120.0, P5Kit.SHARD_SIZE.y)
	_card_slot_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_slot_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_card_slot_label.text = "碎卡 0/%d" % Tuning.CARD_SLOT_CAPACITY
	_card_slot_label.add_theme_font_override(&"font", font)
	_card_slot_label.add_theme_font_size_override(&"font_size", 14)
	_card_slot_label.add_theme_color_override(&"font_color", P5Theme.WHITE)
	_card_slot_label.add_theme_color_override(&"font_outline_color", Palette.OUTLINE)
	_card_slot_label.add_theme_constant_override(&"outline_size", 4)
	_card_slot_holder.add_child(_card_slot_label)

	_items_list_label = Label.new()
	_items_list_label.name = "AcquiredItemsLabel"
	_items_list_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_items_list_label.anchor_left = 0.0
	_items_list_label.anchor_right = 0.0
	_items_list_label.anchor_top = 1.0
	_items_list_label.anchor_bottom = 1.0
	_items_list_label.offset_left = 330.0
	_items_list_label.offset_top = -360.0
	_items_list_label.offset_right = 510.0
	_items_list_label.offset_bottom = -148.0
	_items_list_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_items_list_label.text = ""
	_items_list_label.visible = false
	_items_list_label.add_theme_font_override(&"font", font)
	_items_list_label.add_theme_font_size_override(&"font_size", 14)
	_items_list_label.add_theme_color_override(&"font_color", Palette.ITEM_TAG_BG_HOVER)
	_items_list_label.add_theme_color_override(&"font_outline_color", Palette.OUTLINE)
	_items_list_label.add_theme_constant_override(&"outline_size", 4)
	root.add_child(_items_list_label)


func _process(_delta: float) -> void:
	var now_usec: int = Time.get_ticks_usec()
	var real_dt: float = clampf(float(now_usec - _last_tick_usec) / 1_000_000.0, 0.0, 0.1)
	_last_tick_usec = now_usec
	_pulse_time += real_dt

	var recover: float = 1.0 - exp(-Tuning.HUD_POP_RECOVER_SPEED * real_dt)
	if _cash_scale > 1.001:
		_cash_scale = lerpf(_cash_scale, 1.0, recover)
		_cash_label.scale = Vector2(_cash_scale, _cash_scale)
	else:
		_cash_scale = 1.0
		_cash_label.scale = Vector2.ONE

	if _combo_scale > 1.001:
		_combo_scale = lerpf(_combo_scale, 1.0, recover)
		_combo_burst.scale = Vector2(_combo_scale, _combo_scale)
	else:
		_combo_scale = 1.0
		_combo_burst.scale = Vector2.ONE

	# 存活时间每秒刷新
	var cur_sec: int = maxi(0, int(floorf(RunState.run_elapsed)))
	if cur_sec != _last_survival_sec:
		_last_survival_sec = cur_sec
		_refresh_survival_label()

	if _hp_trail_rect != null:
		_hp_trail_ratio = move_toward(_hp_trail_ratio, _hp_ratio, real_dt * 0.45)
		_hp_trail_rect.visible = _hp_trail_ratio > 0.005
		_hp_trail_rect.anchor_right = clampf(_hp_trail_ratio, 0.0, 1.0)
	if is_instance_valid(_player) and _player is Player and _hp_label != null:
		var p: Player = _player as Player
		if p.is_paralyzed():
			_hp_label.text = "HP %d / %d  [麻痹!]" % [p.hp, p.max_hp]
		else:
			_hp_label.text = "HP %d / %d" % [p.hp, p.max_hp]

	if _hurt_vignette_flash > 0.0:
		_hurt_vignette_flash = maxf(0.0, _hurt_vignette_flash - real_dt * 1.15)
	if _hurt_side > 0.0 and _vignette_mat != null:
		_hurt_side = maxf(0.0, _hurt_side - real_dt * 1.9)
		_vignette_mat.set_shader_parameter("hit", minf(_hurt_side * 1.3, 0.9))
	if _vignette_mat != null:
		var low_hp_alpha: float = pow(clampf(1.0 - _hp_ratio, 0.0, 1.0), 1.35) * 0.58
		var gorilla_alpha: float = 0.0
		if RunState.build != null and RunState.build.meme_gorilla_active:
			gorilla_alpha = 0.34 + 0.08 * sin(_pulse_time * 5.0)
		_vignette_mat.set_shader_parameter("intensity", clampf(maxf(low_hp_alpha, gorilla_alpha) + _hurt_vignette_flash, 0.0, 0.85))
	if _dodge_vignette_flash > 0.0:
		_dodge_vignette_flash = maxf(0.0, _dodge_vignette_flash - real_dt * 2.4)
	if _dodge_vignette_mat != null:
		_dodge_vignette_mat.set_shader_parameter("intensity", clampf(_dodge_vignette_flash, 0.0, 0.82))
	if is_instance_valid(_player) and _player is Player:
		var p_fx: Player = _player as Player
		var gas_v: float = p_fx.get_tear_gas_vignette()
		if _gas_vignette_mat != null:
			_gas_vignette_mat.set_shader_parameter("intensity", clampf(gas_v * 0.86, 0.0, 0.88))
		if _gas_dim_rect != null:
			_gas_dim_rect.color.a = clampf(gas_v * 0.28, 0.0, 0.30)
		if _ticket_debuff_hud != null:
			var t_sum: Dictionary = p_fx.get_traffic_ticket_summary()
			_ticket_debuff_hud.update_tickets(int(t_sum["count"]), int(t_sum["total_deducted"]), FX.get_ui_font())

	_update_wanted_pulse()

	if _caught_banner_active and _caught_banner != null:
		_caught_banner_scale = lerpf(_caught_banner_scale, 1.0, 1.0 - exp(-18.0 * real_dt))
		_caught_banner.scale = Vector2(_caught_banner_scale, _caught_banner_scale)

	_update_police_indicators()
	_update_sniper_dangers()
	_update_rebuild_indicators()
	_update_rocket_valuable_indicator()
	_update_m42_overlays(real_dt)
	_update_card_slot_fx(real_dt)
	_update_weapon_slots_runtime()
	_update_shop67_hud_fx(real_dt)
	_update_skill_slots_runtime(real_dt)
	_update_dash_charges_bar()


func _on_weapons_changed() -> void:
	_refresh_weapon_slots()


func _on_skills_changed() -> void:
	_refresh_skill_slots()


func _on_skill_cast_started(_slot_idx: int, _skill_id: String, _skill_def: Dictionary) -> void:
	if _portrait != null:
		_portrait.react("fierce")


func _on_skill_ready(slot_idx: int, _skill_id: String) -> void:
	if slot_idx >= 0 and slot_idx < _skill_slots.size():
		_skill_slots[slot_idx].trigger_ready_flash()


func _refresh_skill_slots() -> void:
	if _skill_slots.is_empty() or RunState.build == null:
		return
	var font: Font = P5Theme.heavy_font()
	var keys: Array[String] = [Keys.text("skill1"), Keys.text("skill2")]
	var list: Array[String] = RunState.build.get_skill_slots()
	for i: int in range(_skill_slots.size()):
		var sid: String = list[i] if i < list.size() else ""
		_skill_slots[i].set_skill_data(keys[i], sid, font)
		if StageRun.active: # 没学招式的格子不占地方
			_skill_slots[i].visible = sid != "" and not Keys.touch # 手机上招式就在按钮上


func _update_skill_slots_runtime(dt: float) -> void:
	if _skill_slots.is_empty() or not is_instance_valid(_player) or not (_player is Player):
		return
	var sr: SkillRunner = (_player as Player).get_skill_runner()
	if not is_instance_valid(sr):
		return
	for i: int in range(_skill_slots.size()):
		_skill_slots[i].update_runtime(sr.get_cooldown_remaining(i), sr.get_cooldown_ratio(i), dt)


func _on_dodge_node_acquired(_node_id: String, _node_def: Dictionary) -> void:
	_refresh_dodge_badges()


func _on_muyu_merit_changed(_merit: int, _max_merit: int) -> void:
	if _item_icons_hud != null:
		_item_icons_hud.queue_redraw()


func _refresh_dodge_badges() -> void:
	if _dodge_badges.is_empty() or RunState.build == null:
		return
	var font: Font = P5Theme.heavy_font()
	for branch_id: String in DodgeTreeDefs.ALL_BRANCHES:
		if _dodge_badges.has(branch_id):
			var badge: DodgeBranchBadgeControl = _dodge_badges[branch_id] as DodgeBranchBadgeControl
			badge.set_branch_data(branch_id, RunState.build.get_dodge_branch_count(branch_id), font)


func _on_player_dash_charges_changed(cur_charges: int, max_charges: int) -> void:
	if _dash_charges_bar == null:
		return
	var fill_r: float = 1.0
	var oc: bool = false
	if is_instance_valid(_player) and _player is Player:
		var p: Player = _player as Player
		fill_r = p.get_dash_charge_fill_ratio()
		oc = p.is_overclock_active()
	_dash_charges_bar.update_charges(cur_charges, max_charges, fill_r, oc)


func _update_dash_charges_bar() -> void:
	if _dash_charges_bar == null or not is_instance_valid(_player) or not (_player is Player):
		return
	var p: Player = _player as Player
	_dash_charges_bar.update_charges(p.get_dash_charges(), p.get_max_dash_charges(), p.get_dash_charge_fill_ratio(), p.is_overclock_active())


func _refresh_weapon_slots() -> void:
	if _weapon_slots.is_empty() or RunState.build == null:
		return
	var font: Font = P5Theme.heavy_font()
	var list: Array[Dictionary] = RunState.build.get_weapons()
	for i: int in range(_weapon_slots.size()):
		if i < list.size():
			var w: Dictionary = list[i]
			_weapon_slots[i].set_slot_data(String(w["id"]), int(w["level"]), bool(w["evolved"]), font)
		else:
			_weapon_slots[i].set_slot_data("", 0, false, font)


func _update_weapon_slots_runtime() -> void:
	if _weapon_slots.is_empty() or not is_instance_valid(_player) or not (_player is Player):
		return
	var p: Player = _player as Player
	var active_melee: String = p.get_active_melee_weapon_id()
	for slot: WeaponSlotControl in _weapon_slots:
		if slot.weapon_id.is_empty():
			continue
		var cd_r: float = p.get_weapon_cooldown_ratio(slot.weapon_id)
		slot.update_runtime(cd_r, slot.weapon_id == active_melee)


func _refresh_survival_label() -> void:
	if _survival_label == null:
		return
	var total_sec: int = maxi(0, int(floorf(RunState.run_elapsed)))
	var mins: int = total_sec / 60
	var secs: int = total_sec % 60
	_survival_label.text = "存活 %02d:%02d   消灭 %d" % [mins, secs, RunState.total_kills]


func _update_card_slot_fx(real_dt: float) -> void:
	if _card_slot_bar == null or _card_slot_holder == null:
		return
	var cnt: int = _card_slot_bar.shards.size()
	var cap: int = maxi(_card_slot_bar.capacity, 1)
	var almost_full: bool = (cnt >= cap - 2) or _card_slot_bar.is_full
	if almost_full:
		_card_slot_bar.glow_phase += real_dt
		_card_slot_bar.queue_redraw()
		var amp: float = 3.2 if _card_slot_bar.is_full else (1.8 if cnt >= cap - 1 else 0.8)
		var jx: float = randf_range(-amp, amp)
		var jy: float = randf_range(-amp * 0.65, amp * 0.65)
		_card_slot_holder.offset_left = _card_slot_base_offset.x + jx
		_card_slot_holder.offset_right = _card_slot_base_offset.x + 260.0 + jx
		_card_slot_holder.offset_top = _card_slot_base_offset.y + jy
		_card_slot_holder.offset_bottom = _card_slot_base_offset.y + 26.0 + jy
	else:
		_card_slot_holder.offset_left = _card_slot_base_offset.x
		_card_slot_holder.offset_right = _card_slot_base_offset.x + 260.0
		_card_slot_holder.offset_top = _card_slot_base_offset.y
		_card_slot_holder.offset_bottom = _card_slot_base_offset.y + 26.0


func _on_card_slot_changed(shards: Array, is_full: bool) -> void:
	if _card_slot_bar != null:
		_card_slot_bar.set_shards(shards, is_full)
	if _card_slot_label != null:
		var cap: int = Tuning.CARD_SLOT_CAPACITY
		if is_full:
			_card_slot_label.text = "碎卡 %d/%d  开牌!" % [shards.size(), cap]
			_card_slot_label.add_theme_color_override(&"font_color", Palette.RARITY_LEGENDARY)
		else:
			_card_slot_label.text = "碎卡 %d/%d" % [shards.size(), cap]
			_card_slot_label.add_theme_color_override(&"font_color", P5Theme.WHITE)


func _on_card_opened(card_record: Dictionary) -> void:
	if _tarot_overlay != null:
		_tarot_overlay.enqueue_card(card_record)
	_refresh_build_ui()
	if _portrait != null:
		_portrait.react("fierce")


func _on_build_stats_changed() -> void:
	_refresh_build_ui()


func _on_item_acquired(item_id: String, item_def: Dictionary) -> void:
	_refresh_build_ui()
	if _item_icons_hud != null:
		_item_icons_hud.notify_item_acquired(item_id, item_def)


func _on_cicada_consumed() -> void:
	_refresh_build_ui()
	if _mascot_announcer != null:
		_mascot_announcer.push_alert("★ 保命触发", "金蝉脱壳！死里逃生！", 2.6, 2, false, "cicada")


func _refresh_build_ui() -> void:
	if RunState.build == null:
		return
	_refresh_weapon_slots()
	_refresh_skill_slots()
	_refresh_dodge_badges()
	var font: Font = P5Theme.heavy_font()

	if _items_list_label != null:
		if RunState.build.acquired_items.is_empty():
			_items_list_label.visible = false
			_items_list_label.text = ""
		else:
			var lines: Array[String] = ["道具:"]
			for iid: String in RunState.build.acquired_items:
				var nm: String = MemeDefs.get_meme_name(iid) if MemeDefs.is_meme_id(iid) else ItemDefs.get_item_name(iid)
				if iid == "cicada_shell" and RunState.build.cicada_used:
					nm += "(已用)"
				lines.append("· " + nm)
			_items_list_label.text = "\n".join(lines)
			_items_list_label.visible = true
	if _item_icons_hud != null:
		_item_icons_hud.sync_items(RunState.build.acquired_items, RunState.build.cicada_used)


func _update_wanted_pulse() -> void:
	if _wanted_bar_fill == null or _wanted_bar_style == null:
		return
	var base_fill: Color = P5Theme.RED
	if Investigation.is_filling_recently:
		var wave: float = 0.5 + 0.5 * sin(_pulse_time * 14.0)
		_wanted_bar_fill.color = base_fill.lerp(P5Theme.WHITE, wave * 0.35)
		_wanted_bar_style.border_color = P5Theme.CREAM.lerp(P5Theme.RED, wave * 0.6)
	else:
		_wanted_bar_fill.color = base_fill
		_wanted_bar_style.border_color = P5Theme.CREAM


func _refresh_wanted_ui() -> void:
	var lv: int = Investigation.wanted_level
	var ratio: float = Investigation.get_level_ratio()

	if _wanted_title_label != null:
		var stars_count: int = mini(lv, 5)
		var stars: String = ""
		for _s: int in range(stars_count):
			stars += "★"
		if lv > 5:
			stars += "+"
		_wanted_title_label.text = "通缉 %s  Lv.%d" % [stars, lv]
		var title_col: Color = P5Theme.WHITE if lv >= 6 else P5Theme.CREAM
		_wanted_title_label.add_theme_color_override(&"font_color", title_col)

	if _wanted_bar_fill != null:
		_wanted_bar_fill.visible = ratio > 0.002
		_wanted_bar_fill.anchor_right = clampf(ratio, 0.0, 1.0)
	if _wanted_bar_text != null:
		var pct: int = clampi(int(roundf(ratio * 100.0)), 0, 100)
		_wanted_bar_text.text = "距 Lv.%d  %d%%" % [lv + 1, pct]

	if _wanted_info_label != null:
		var force_txt: String = _police_director.get_force_summary_text() if is_instance_valid(_police_director) else "无"
		var mult: float = Investigation.get_police_hp_mult()
		var next_hint: String = Investigation.get_next_unlock_hint()
		_wanted_info_label.text = "警力: %s  |  强敌 ×%.2f  |  %s" % [force_txt, mult, next_hint]
		_wanted_info_label.add_theme_color_override(&"font_color", P5Theme.CREAM if lv >= 6 else P5Theme.WHITE)


func _project_offscreen_edge(target_world: Vector3, vp_size: Vector2, margin: float, vis_pad: float) -> Dictionary:
	var is_behind: bool = _camera.is_position_behind(target_world)
	var screen_pos: Vector2 = _camera.unproject_position(target_world)
	var on_screen: bool = (not is_behind) \
		and screen_pos.x >= vis_pad and screen_pos.x <= vp_size.x - vis_pad \
		and screen_pos.y >= vis_pad and screen_pos.y <= vp_size.y - vis_pad
	if on_screen:
		return {"visible": false}

	var vp_center: Vector2 = vp_size * 0.5
	var dir := Vector2.ZERO
	if is_behind:
		var cam_local: Vector3 = _camera.global_transform.affine_inverse() * target_world
		dir = Vector2(cam_local.x, -cam_local.y)
		dir = dir.normalized() if dir.length_squared() > 0.0001 else Vector2.DOWN
	else:
		var delta_v: Vector2 = screen_pos - vp_center
		dir = delta_v.normalized() if delta_v.length_squared() > 0.0001 else Vector2.DOWN

	var half_w: float = maxf(vp_size.x * 0.5 - margin, 24.0)
	var half_h: float = maxf(vp_size.y * 0.5 - margin, 24.0)
	var tx: float = half_w / maxf(absf(dir.x), 0.0001)
	var ty: float = half_h / maxf(absf(dir.y), 0.0001)
	var edge_pos: Vector2 = vp_center + dir * minf(tx, ty)
	return {"visible": true, "edge_pos": edge_pos, "dir": dir}


func _update_police_indicators() -> void:
	if _police_indicators.is_empty():
		return
	if RunState.run_ended or _caught_banner_active or not is_instance_valid(_camera):
		for ind: PoliceIndicatorControl in _police_indicators:
			ind.visible = false
		return

	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		return

	var used: int = 0

	# 优先指示 Boss（装甲车 / 直升机 / 耄耋）
	for grp_name: StringName in [&"maodie_boss", &"tanks", &"helicopters"]:
		for heavy_node: Node in get_tree().get_nodes_in_group(grp_name):
			if used >= _police_indicators.size():
				break
			if not is_instance_valid(heavy_node) or not (heavy_node is Node3D):
				continue
			if heavy_node.has_method("is_destroyed") and bool(heavy_node.call("is_destroyed")):
				continue
			if heavy_node.has_method("is_defeated") and bool(heavy_node.call("is_defeated")):
				continue
			var h3d: Node3D = heavy_node as Node3D
			var proj_h: Dictionary = _project_offscreen_edge(h3d.global_position + Vector3(0.0, 1.0, 0.0), vp_size, 28.0, 18.0)
			if bool(proj_h["visible"]):
				var ind_h: PoliceIndicatorControl = _police_indicators[used]
				ind_h.visible = true
				ind_h.update_indicator(proj_h["edge_pos"] as Vector2, proj_h["dir"] as Vector2)
				used += 1

	# 其次按距玩家由近到远指示屏幕外的活警察（避免 30 警满屏红箭头堆叠）
	var p_pos: Vector3 = _player.global_position if is_instance_valid(_player) else Vector3.ZERO
	var police_nodes: Array[Node] = get_tree().get_nodes_in_group(&"police")
	var alive_cops: Array[Node3D] = []
	for node: Node in police_nodes:
		if not is_instance_valid(node) or not (node is Node3D):
			continue
		if node.has_method("is_dead") and bool(node.call("is_dead")):
			continue
		alive_cops.append(node as Node3D)
	alive_cops.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.distance_squared_to(p_pos) < b.global_position.distance_squared_to(p_pos)
	)

	for cop: Node3D in alive_cops:
		if used >= _police_indicators.size():
			break
		var proj: Dictionary = _project_offscreen_edge(cop.global_position + Vector3(0.0, 0.9, 0.0), vp_size, 28.0, 18.0)
		if bool(proj["visible"]):
			var ind: PoliceIndicatorControl = _police_indicators[used]
			ind.visible = true
			ind.update_indicator(proj["edge_pos"] as Vector2, proj["dir"] as Vector2)
			used += 1

	for i: int in range(used, _police_indicators.size()):
		_police_indicators[i].visible = false


func _update_sniper_dangers() -> void:
	if _sniper_dangers.is_empty():
		return
	if RunState.run_ended or _caught_banner_active or not is_instance_valid(_camera):
		for sd: SniperDangerControl in _sniper_dangers:
			sd.visible = false
		return

	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		return

	var font: Font = P5Theme.heavy_font()
	var used: int = 0
	var vp_center: Vector2 = vp_size * 0.5
	for node: Node in get_tree().get_nodes_in_group(&"police"):
		if used >= _sniper_dangers.size():
			break
		if not is_instance_valid(node) or not (node is Police):
			continue
		var cop: Police = node as Police
		if not cop.is_sniper_aiming():
			continue
		var wpos: Vector3 = cop.global_position + Vector3(0.0, 1.4, 0.0)
		var p2: Vector2 = _camera.unproject_position(wpos)
		if _camera.is_position_behind(wpos):
			p2 = vp_size - p2
		var dir: Vector2 = p2 - vp_center
		if dir.length_squared() < 1.0:
			dir = Vector2(0.0, -1.0)
		else:
			dir = dir.normalized()
		# 无论狙击手在屏幕外还是屏幕内，都在其对应屏幕边缘方向弹出红色大字“危”
		var half_w: float = maxf(vp_size.x * 0.5 - 56.0, 40.0)
		var half_h: float = maxf(vp_size.y * 0.5 - 64.0, 40.0)
		var tx: float = half_w / maxf(absf(dir.x), 0.001)
		var ty: float = half_h / maxf(absf(dir.y), 0.001)
		var edge_pos: Vector2 = vp_center + dir * minf(tx, ty)
		var prog: float = cop.troop_behavior.get_sniper_aim_progress() if is_instance_valid(cop.troop_behavior) else 0.5
		var sd: SniperDangerControl = _sniper_dangers[used]
		sd.visible = true
		sd.update_danger(edge_pos, dir, prog, font)
		used += 1

	for i: int in range(used, _sniper_dangers.size()):
		_sniper_dangers[i].visible = false


func _update_rebuild_indicators() -> void:
	if _rebuild_indicators.is_empty():
		return
	if RunState.run_ended or _caught_banner_active or not is_instance_valid(_camera) or not is_instance_valid(_building_lifecycle):
		for rind: RebuildIndicatorControl in _rebuild_indicators:
			rind.visible = false
		return

	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		return

	var list: Array[Dictionary] = _building_lifecycle.get_rebuilding_buildings()
	var font: Font = P5Theme.heavy_font()
	var used: int = 0
	for item: Dictionary in list:
		if used >= _rebuild_indicators.size():
			break
		var w_pos: Vector3 = item["world_pos"] as Vector3
		var proj: Dictionary = _project_offscreen_edge(w_pos + Vector3(0.0, 2.0, 0.0), vp_size, 42.0, 30.0)
		var b_name: String = String(item["name"])
		var pct: int = int(roundf(float(item["progress"]) * 100.0))
		var paused: bool = bool(item["paused"])
		var txt: String = "%s 施工暂停" % b_name if paused else "%s 正在重建 %d%%" % [b_name, pct]
		if bool(proj["visible"]):
			var rind: RebuildIndicatorControl = _rebuild_indicators[used]
			rind.visible = true
			rind.update_indicator(proj["edge_pos"] as Vector2, proj["dir"] as Vector2, txt, paused, font)
			used += 1

	for i: int in range(used, _rebuild_indicators.size()):
		_rebuild_indicators[i].visible = false


func _update_rocket_valuable_indicator() -> void:
	if _rocket_indicator == null:
		return
	if RunState.run_ended or _caught_banner_active or RunState.build == null or not RunState.build.has_item("meme_mj_rocket") or not is_instance_valid(_camera) or not is_instance_valid(_building_lifecycle):
		_rocket_indicator.visible = false
		return

	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		return

	var best_val: int = -1
	var best_name: String = ""
	var best_pos := Vector3.ZERO
	for b_id: String in _building_lifecycle.get_building_ids():
		if not _building_lifecycle.is_building_intact(b_id):
			continue
		var entry: Dictionary = _building_lifecycle.get_building_entry(b_id)
		if entry.is_empty():
			continue
		var tpl: String = String(entry.get("template", ""))
		var lv: int = int(entry.get("reinforce_level", 0))
		var val: int = _estimate_building_value(tpl, lv)
		if val > best_val:
			best_val = val
			best_name = String(entry.get("name", b_id))
			best_pos = entry["center"] as Vector3

	if best_val <= 0:
		_rocket_indicator.visible = false
		return

	var proj: Dictionary = _project_offscreen_edge(best_pos + Vector3(0.0, 2.2, 0.0), vp_size, 44.0, 32.0)
	var font: Font = P5Theme.heavy_font()
	var txt: String = "最值钱:%s %s" % [best_name, RunState.format_money(best_val)]
	if bool(proj["visible"]):
		_rocket_indicator.visible = true
		var r_edge: Vector2 = proj["edge_pos"] as Vector2
		# 避开左下角头像/武器栏/血条与右下角小猫播报员安全区
		r_edge.y = clampf(r_edge.y, 92.0, maxf(92.0, vp_size.y - 240.0))
		_rocket_indicator.update_indicator(r_edge, proj["dir"] as Vector2, txt, false, font)
	else:
		# 建筑就在视野内时也显示一个轻提示标在屏幕右上方边沿，避免丢失信息
		_rocket_indicator.visible = true
		_rocket_indicator.update_indicator(Vector2(vp_size.x - 150.0, 96.0), Vector2.DOWN, txt, false, font)
	if not _rocket_notified:
		_rocket_notified = true
		RunState.build.notify_meme_triggered("mj_rocket", best_pos)


func _estimate_building_value(template_name: String, reinforce_level: int) -> int:
	var base: int = Tuning.BUILDING_LOSS_STORE
	match template_name:
		"garage":
			base = Tuning.BUILDING_LOSS_GARAGE
		"shack", "site_shack":
			base = Tuning.BUILDING_LOSS_SHACK
		"store", "convenience_store":
			base = Tuning.BUILDING_LOSS_STORE
		"gas_station":
			base = Tuning.BUILDING_LOSS_GAS_STATION
		"warehouse":
			base = Tuning.BUILDING_LOSS_WAREHOUSE
		"apartment":
			base = Tuning.BUILDING_LOSS_APARTMENT
		"library":
			base = Tuning.BUILDING_LOSS_LIBRARY
		"school_building":
			base = Tuning.BUILDING_LOSS_SCHOOL
		"boss_house":
			base = Tuning.BUILDING_LOSS_BOSS_HOUSE
	if reinforce_level > 0:
		base = int(roundf(float(base) * pow(Tuning.REBUILD_FURNITURE_VALUE_MULT_PER_LEVEL, float(reinforce_level))))
	return base


func _update_m42_overlays(real_dt: float) -> void:
	if _collapse_warn_timer > 0.0:
		_collapse_warn_timer = maxf(0.0, _collapse_warn_timer - real_dt)
		if _collapse_warn_panel != null:
			_collapse_warn_panel.visible = false
	if _alert_low_hp_cd > 0.0:
		_alert_low_hp_cd = maxf(0.0, _alert_low_hp_cd - real_dt)
	if _alert_paralyze_cd > 0.0:
		_alert_paralyze_cd = maxf(0.0, _alert_paralyze_cd - real_dt)
	if _alert_shell_cd > 0.0:
		_alert_shell_cd = maxf(0.0, _alert_shell_cd - real_dt)
	if _alert_searchlight_cd > 0.0:
		_alert_searchlight_cd = maxf(0.0, _alert_searchlight_cd - real_dt)

	if _demolish_contract != null:
		_demolish_contract.step(real_dt)


func _on_player_hp_changed(cur_hp: int, max_hp_val: int) -> void:
	_hp_ratio = clampf(float(cur_hp) / float(maxi(max_hp_val, 1)), 0.0, 1.0)
	if _hp_fill_rect != null:
		_hp_fill_rect.visible = cur_hp > 0
		_hp_fill_rect.anchor_right = _hp_ratio
		if _hp_ratio > 0.6:
			_hp_fill_rect.color = P5Theme.RED
		elif _hp_ratio > 0.3:
			_hp_fill_rect.color = Color(0.92, 0.32, 0.1)
		else:
			_hp_fill_rect.color = Color(1.0, 0.62, 0.12)
	if _hp_label != null:
		_hp_label.text = "HP %d / %d" % [cur_hp, max_hp_val]
	if _portrait != null:
		_portrait.set_hp_ratio(_hp_ratio)
	var is_low: bool = (cur_hp > 0) and (_hp_ratio <= 0.30)
	if is_low and not _alert_was_low_hp and _alert_low_hp_cd <= 0.0 and _mascot_announcer != null:
		_alert_low_hp_cd = 12.0
		_mascot_announcer.push_alert("⚠ 低血量", "血量见底了！小心被捕！", 2.6, 2, false, "low_hp")
	_alert_was_low_hp = is_low


func _on_player_bombs_changed(cur_bombs: int, max_bombs_val: int) -> void:
	if _bomb_label != null:
		_bomb_label.text = "炸弹 %d/%d" % [cur_bombs, max_bombs_val]
	if _bomb_dots != null:
		_bomb_dots.set_counts(cur_bombs, max_bombs_val)


func _on_player_hurt(_damage: int, source_pos: Vector3, is_paralyzed: bool) -> void:
	_hurt_vignette_flash = 0.16
	_hurt_side = 1.0
	if is_instance_valid(_player) and _vignette_mat != null:
		var cam: Camera3D = get_viewport().get_camera_3d()
		var to: Vector3 = source_pos - (_player as Node3D).global_position
		var v := Vector2.ZERO
		if cam != null and to.length() > 0.05:
			v = Vector2(to.dot(cam.global_basis.x), -to.dot(cam.global_basis.y)).normalized()
		_vignette_mat.set_shader_parameter("from_dir", v)
	if _portrait != null:
		_portrait.react("hurt")
	if _mascot_announcer != null:
		# 哈气提醒后 3 秒内玩家仍受伤 -> 切换应激炸毛态
		_mascot_announcer.notify_player_hurt()
	if is_paralyzed and _alert_paralyze_cd <= 0.0 and _mascot_announcer != null:
		_alert_paralyze_cd = 6.0
		_mascot_announcer.push_alert("⚡ 被麻痹", "被电棍电晕了！小心！", 2.0, 1, false, "paralyze")


func _on_player_netted(duration: float) -> void:
	if _mascot_announcer != null:
		_mascot_announcer.push_alert("⚠ 被网住了", "被电击网罩住了！快冲刺挣脱！", maxf(duration, 2.2), 2, false, "netted")


func _on_tank_spawned(tank: ArmoredTank) -> void:
	if _mascot_announcer != null:
		_mascot_announcer.push_alert("⚠ BOSS 来袭", "装甲车 Boss 杀过来了！", 3.0, 2, false, "boss_tank", null, tank)


func _on_boss_warning(kind: String) -> void:
	if _boss_bar_hud != null:
		_boss_bar_hud.show_custom_banner("Boss 来袭", kind, Tuning.BOSS_WARNING_SEC, false)


func _on_tank_shell_warning(_tank: ArmoredTank, target_pos: Vector3) -> void:
	if _alert_shell_cd <= 0.0 and _mascot_announcer != null:
		_alert_shell_cd = 7.0
		_mascot_announcer.push_alert("⚠ 炮击预警", "装甲车开炮预警！快闪！", 2.2, 2, false, "tank_shell", target_pos, null)


func _on_heli_spawned(heli: PoliceHelicopter) -> void:
	if _mascot_announcer != null:
		_mascot_announcer.push_alert("⚠ BOSS 来袭", "警用直升机压境！小心扫射！", 3.0, 2, false, "boss_heli", null, heli)


func _on_heli_searchlight_spotted(heli: PoliceHelicopter, player_pos: Vector3) -> void:
	if _alert_searchlight_cd <= 0.0 and _mascot_announcer != null:
		_alert_searchlight_cd = 10.0
		_mascot_announcer.push_alert("⚠ 探照灯锁定", "被直升机探照灯照到了！", 2.3, 1, false, "heli_spot", player_pos, heli)


func _on_mech_drop_started(_dropship: Node, mech: Node, drop_pos: Vector3) -> void:
	show_breaking_news_banner("全城广播：重型单位空投中！警用机甲「铁壁」正在空降！")
	if _boss_bar_hud != null:
		_boss_bar_hud.show_custom_banner("重型单位空投中！", "警用机甲 · 铁壁 正在空降 · 打断钢索可提前击落", 2.8, false)
	if _mascot_announcer != null:
		_mascot_announcer.push_alert("⚠ 重型空投", "重型单位空投中！打断钢索可砸晕它！", 3.5, 3, true, "boss_mech_drop", drop_pos, mech)
	bind_police_mech(mech)


func _on_perfect_dodge_triggered(_world_pos: Vector3, _streak: int) -> void:
	_dodge_vignette_flash = 0.78
	if _portrait != null:
		_portrait.react("smug")


func _on_wanted_changed(_level: int, _ratio: float, _is_filling: bool) -> void:
	_refresh_wanted_ui()


func _on_wanted_level_up(_new_level: int) -> void:
	_refresh_wanted_ui()
	if _portrait != null:
		_portrait.react("shock")


func _on_police_count_changed(_count: int) -> void:
	_refresh_wanted_ui()


func _on_kills_changed(_total: int, _by_type: Dictionary) -> void:
	_refresh_survival_label()


func _on_cash_changed(cash_on_hand: int, _banked_total: int) -> void:
	if _cash_label != null:
		_cash_label.text = "造成损失 %s" % RunState.format_money(cash_on_hand)
		if _cash_cutout != null:
			_cash_cutout.set_value(cash_on_hand)
		if cash_on_hand > _last_cash:
			_cash_scale = Tuning.HUD_COIN_POP_SCALE
			_cash_label.scale = Vector2(_cash_scale, _cash_scale)
	_last_cash = cash_on_hand
	_refresh_stat_afford_arrow()


func _refresh_stat_afford_arrow() -> void:
	if _stat_afford_arrow == null:
		return
	var can_buy: bool = RunState.build != null and RunState.build.hero_stats != null and RunState.build.hero_stats.can_afford_any()
	_stat_afford_arrow.visible = can_buy


func _on_shop67_restocked(_wanted_level: int) -> void:
	if _shop_toast_panel == null or _shop_toast_label == null:
		return
	_shop_toast_label.text = "67 商店到货 · Esc"
	_shop_toast_panel.visible = true
	_shop_toast_panel.modulate.a = 1.0
	_shop_toast_timer = Tuning.SHOP_TOAST_DURATION


func _on_hero_stat_upgraded_hud(stat_id: String, new_level: int, is_auto: bool) -> void:
	_refresh_stat_afford_arrow()
	if not is_auto or _auto_train_label == null:
		return
	_auto_train_label.text = "%s Lv.%d" % [HeroStats.get_stat_name(stat_id), new_level]
	_auto_train_label.visible = true
	_auto_train_label.modulate.a = 1.0
	_auto_train_label.position = Vector2(204.0, 62.0)
	_auto_train_timer = 1.8


func _update_shop67_hud_fx(real_dt: float) -> void:
	if _stat_afford_arrow != null and _stat_afford_arrow.visible:
		(_stat_afford_arrow as StatAffordArrowControl).phase += real_dt
		_stat_afford_arrow.queue_redraw()
	if _shop_toast_timer > 0.0 and _shop_toast_panel != null:
		_shop_toast_timer = maxf(0.0, _shop_toast_timer - real_dt)
		if _shop_toast_timer < 0.5:
			_shop_toast_panel.modulate.a = clampf(_shop_toast_timer / 0.5, 0.0, 1.0)
		if _shop_toast_timer <= 0.0:
			_shop_toast_panel.visible = false
	if _auto_train_timer > 0.0 and _auto_train_label != null:
		_auto_train_timer = maxf(0.0, _auto_train_timer - real_dt)
		_auto_train_label.position.y -= 14.0 * real_dt
		if _auto_train_timer < 0.45:
			_auto_train_label.modulate.a = clampf(_auto_train_timer / 0.45, 0.0, 1.0)
		if _auto_train_timer <= 0.0:
			_auto_train_label.visible = false


func _on_combo_changed(combo_val: int) -> void:
	if _combo_label == null:
		return
	# 头像：连击每跨过一档（10/25/50/100…）得意一下
	var tier: int = 0
	for th: int in [10, 25, 50, 100, 200]:
		if combo_val >= th:
			tier += 1
	if tier > _portrait_last_combo_tier and _portrait != null:
		_portrait.react("smug")
	_portrait_last_combo_tier = tier
	if combo_val <= 0:
		_combo_label.visible = false
		if _combo_burst != null:
			_combo_burst.visible = false
		return
	_combo_label.visible = true
	if _combo_burst != null:
		_combo_burst.visible = true
	if combo_val >= Tuning.COMBO_BONUS_THRESHOLD:
		var mult: float = 1.0 + Tuning.COMBO_BONUS_PER_HIT * float(combo_val)
		_combo_label.text = "x%d 连击\n×%.1f" % [combo_val, mult]
		_combo_label.add_theme_color_override(&"font_color", P5Theme.CREAM)
		if _combo_burst != null:
			_combo_burst.sub = "伤害×%.1f" % mult
	else:
		_combo_label.text = "x%d 连击" % combo_val
		_combo_label.add_theme_color_override(&"font_color", P5Theme.WHITE)
		if _combo_burst != null:
			_combo_burst.sub = ""
	if _combo_burst != null:
		_combo_burst.big = "x%d" % combo_val
		_combo_burst.queue_redraw()
	_combo_scale = Tuning.HUD_COMBO_POP_SCALE
	if _combo_burst != null:
		_combo_burst.scale = Vector2(_combo_scale, _combo_scale)
