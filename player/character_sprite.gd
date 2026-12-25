class_name CharacterSprite
extends Node3D

# HD-2D 纸片人显示层：
# 外部调用 set_facing(dir: int)、play(anim_name: String) 与 configure_appearance(cfg: Dictionary)
# 支持玩家、保安（灰制服）、巡警（藏青制服带帽）、警犬（侧面四脚小狗）

enum Facing {
	FRONT = 0, # 正面朝向镜头（+Z），可见五官
	BACK = 1, # 背面背向镜头（-Z），仅见后脑勺
	LEFT = 2, # 朝左（-X）
	RIGHT = 3, # 朝右（+X，左侧镜像）
}


# SubViewport 内部 2D 占位小人/警犬绘制节点
class PaperCanvas extends Node2D:
	var facing: int = Facing.FRONT
	var anim_name: String = "idle"
	var run_phase: float = 0.0
	var tilt_rad: float = 0.0
	var squash: Vector2 = Vector2.ONE
	var flash_alpha: float = 0.0
	var flash_color: Color = Palette.UI_TEXT

	# 外观配色参数（默认玩家红衬衫蓝裤子）
	var shirt_color: Color = Palette.SHIRT
	var pants_color: Color = Palette.PANTS
	var skin_color: Color = Palette.SKIN
	var has_hat: bool = false
	var hat_color: Color = Palette.POLICE_PATROL_SHIRT
	var has_badge: bool = false
	var badge_color: Color = Palette.COIN
	var has_helmet: bool = false
	var helmet_color: Color = Palette.POLICE_SWAT_ARMOR
	var visor_color: Color = Color.TRANSPARENT
	var has_vest: bool = false
	var vest_color: Color = Palette.POLICE_SWAT_ARMOR

	# 警犬形态参数
	var is_dog: bool = false
	var dog_fur_color: Color = Palette.POLICE_DOG_FUR
	var dog_dark_color: Color = Palette.POLICE_DOG_DARK
	var dog_vest_color: Color = Palette.POLICE_DOG_VEST
	var dog_red_eyes: bool = false
	var dog_crouch: bool = false
	var is_muscle_dog: bool = false

	# M4-3 玩家手持近战武器 2D 纸片人表现（仅玩家设置，警察默认为空）
	var held_weapon_id: String = ""
	var held_weapon_evolved: bool = false
	var chainsaw_man_mode: bool = false
	var god_pan_shield: bool = false

	# 平衡 1：近战前摇红闪预警与霸体白光描边
	var windup_telegraph: bool = false
	var windup_is_taser: bool = false
	var super_armor: bool = false
	var fx_pulse: float = 0.0

	func _draw() -> void:
		if is_dog:
			_draw_dog()
		else:
			_draw_humanoid()

	func _draw_humanoid() -> void:
		var pivot := Vector2(128.0, 236.0)
		var flip_x: float = -1.0 if facing == Facing.RIGHT else 1.0
		draw_set_transform(pivot, tilt_rad, Vector2(squash.x * flip_x, squash.y))

		var ow: float = Tuning.SPRITE_OUTLINE_WIDTH
		var stride: float = sin(run_phase) * 10.0 if anim_name == "run" else 0.0
		var arm_swing: float = sin(run_phase) * 7.0 if anim_name == "run" else 0.0

		var pulse_w: float = 0.5 + 0.5 * sin(fx_pulse)
		var telegraph_tint: float = (0.36 + 0.42 * pulse_w) if (windup_telegraph and not windup_is_taser) else 0.0
		var shirt_col: Color = shirt_color.lerp(flash_color, flash_alpha)
		var pants_col: Color = pants_color.lerp(flash_color, flash_alpha)
		var skin_col: Color = skin_color.lerp(flash_color, flash_alpha)
		var hat_col: Color = hat_color.lerp(flash_color, flash_alpha)
		if telegraph_tint > 0.01:
			shirt_col = shirt_col.lerp(Palette.TELEGRAPH_RED, telegraph_tint)
			pants_col = pants_col.lerp(Palette.TELEGRAPH_RED, telegraph_tint * 0.85)
			skin_col = skin_col.lerp(Palette.TELEGRAPH_RED, telegraph_tint * 0.72)
			hat_col = hat_col.lerp(Palette.TELEGRAPH_RED, telegraph_tint)

		var is_side: bool = (facing == Facing.LEFT or facing == Facing.RIGHT)

		# 1. 双腿与裤子
		if is_side:
			var back_leg := Rect2(-12.0 - stride * 0.8, -56.0, 22.0, 52.0)
			var front_leg := Rect2(-10.0 + stride * 0.8, -54.0, 22.0, 52.0)
			_draw_rounded_box(back_leg, 8.0, pants_col.darkened(0.14), ow)
			_draw_rounded_box(front_leg, 8.0, pants_col, ow)
		else:
			var left_leg := Rect2(-26.0, -56.0 - maxf(0.0, stride * 0.7), 22.0, 54.0)
			var right_leg := Rect2(4.0, -56.0 - maxf(0.0, -stride * 0.7), 22.0, 54.0)
			_draw_rounded_box(left_leg, 8.0, pants_col, ow)
			_draw_rounded_box(right_leg, 8.0, pants_col, ow)

		# 2. 身体（圆角矩形制服/衬衫 + 可选防弹背心）
		var vest_col: Color = vest_color.lerp(flash_color, flash_alpha)
		if telegraph_tint > 0.01:
			vest_col = vest_col.lerp(Palette.TELEGRAPH_RED, telegraph_tint)
		if is_side:
			var torso := Rect2(-24.0, -124.0, 48.0, 76.0)
			_draw_rounded_box(torso, 18.0, shirt_col, ow)
			if has_vest:
				_draw_rounded_box(Rect2(-26.0, -120.0, 52.0, 56.0), 12.0, vest_col, ow * 0.85)
			if has_badge:
				draw_circle(Vector2(-12.0, -104.0), 5.0, badge_color)
			var hand_pos := Vector2(-10.0 - arm_swing, -74.0)
			draw_circle(hand_pos, 11.0, skin_col)
			draw_arc(hand_pos, 11.0, 0.0, TAU, 16, Palette.OUTLINE, ow)
		else:
			var torso := Rect2(-32.0, -124.0, 64.0, 76.0)
			_draw_rounded_box(torso, 20.0, shirt_col, ow)
			if has_vest:
				_draw_rounded_box(Rect2(-34.0, -120.0, 68.0, 58.0), 13.0, vest_col, ow * 0.85)
			if has_badge and facing == Facing.FRONT:
				draw_circle(Vector2(14.0, -104.0), 5.5, badge_color)
				draw_line(Vector2(-30.0, -68.0), Vector2(30.0, -68.0), Palette.OUTLINE, 4.5)
			var left_hand := Vector2(-38.0, -82.0 + arm_swing)
			var right_hand := Vector2(38.0, -82.0 - arm_swing)
			draw_circle(left_hand, 11.0, skin_col)
			draw_arc(left_hand, 11.0, 0.0, TAU, 16, Palette.OUTLINE, ow)
			draw_circle(right_hand, 11.0, skin_col)
			draw_arc(right_hand, 11.0, 0.0, TAU, 16, Palette.OUTLINE, ow)

		# 3. 圆头（高度到 y ≈ 51，总身高约 185px）
		var head_center := Vector2(0.0, -152.0)
		var head_r: float = 33.0
		draw_circle(head_center, head_r, skin_col)

		if facing == Facing.FRONT:
			draw_arc(head_center, head_r, PI * 1.08, PI * 1.92, 18, Palette.OUTLINE, ow * 1.4)
			if not has_hat:
				var hair_pts := PackedVector2Array([
					head_center + Vector2(-30.0, -10.0),
					head_center + Vector2(-20.0, -30.0),
					head_center + Vector2(0.0, -35.0),
					head_center + Vector2(22.0, -29.0),
					head_center + Vector2(30.0, -10.0),
					head_center + Vector2(14.0, -18.0),
					head_center + Vector2(-6.0, -14.0),
					head_center + Vector2(-18.0, -20.0),
				])
				draw_colored_polygon(hair_pts, Palette.OUTLINE)
			draw_circle(head_center + Vector2(-11.0, 2.0), 4.2, Palette.OUTLINE)
			draw_circle(head_center + Vector2(11.0, 2.0), 4.2, Palette.OUTLINE)
			draw_arc(head_center + Vector2(0.0, 12.0), 7.5, 0.15, PI - 0.15, 10, Palette.OUTLINE, 3.4)
		elif facing == Facing.BACK:
			draw_circle(head_center + Vector2(0.0, -3.0), head_r * 0.96, Palette.OUTLINE)
			draw_rect(Rect2(-14.0, -128.0, 28.0, 10.0), skin_col, true)
		else:
			if not has_hat:
				var side_hair := PackedVector2Array([
					head_center + Vector2(-14.0, -31.0),
					head_center + Vector2(12.0, -33.0),
					head_center + Vector2(31.0, -16.0),
					head_center + Vector2(32.0, 10.0),
					head_center + Vector2(16.0, 20.0),
					head_center + Vector2(8.0, -6.0),
					head_center + Vector2(-18.0, -14.0),
				])
				draw_colored_polygon(side_hair, Palette.OUTLINE)
			draw_circle(head_center + Vector2(-16.0, 2.0), 4.2, Palette.OUTLINE)
			draw_line(head_center + Vector2(-22.0, 14.0), head_center + Vector2(-11.0, 15.0), Palette.OUTLINE, 3.2)

		draw_arc(head_center, head_r, 0.0, TAU, 28, Palette.OUTLINE, ow)

		# 4. 警帽（巡警专属）或战术头盔+护目镜（特警/防暴警）
		if has_helmet:
			var helm_col: Color = helmet_color.lerp(flash_color, flash_alpha)
			var helm_rect := Rect2(-36.0, -190.0, 72.0, 42.0)
			_draw_rounded_box(helm_rect, 20.0, helm_col, ow)
			if visor_color.a > 0.01 and facing != Facing.BACK:
				var v_col: Color = visor_color.lerp(flash_color, flash_alpha * 0.5)
				if is_side:
					_draw_rounded_box(Rect2(-35.0, -162.0, 28.0, 14.0), 5.0, v_col, ow * 0.7)
				else:
					_draw_rounded_box(Rect2(-24.0, -162.0, 48.0, 14.0), 5.0, v_col, ow * 0.7)
		elif has_hat:
			var crown := Rect2(-34.0, -196.0, 68.0, 28.0)
			_draw_rounded_box(crown, 9.0, hat_col, ow)
			if is_side:
				var visor := Rect2(-46.0, -173.0, 48.0, 10.0)
				_draw_rounded_box(visor, 4.0, Palette.POLICE_HAT_VISOR, ow * 0.85)
			else:
				var visor := Rect2(-38.0, -173.0, 76.0, 10.0)
				_draw_rounded_box(visor, 4.0, Palette.POLICE_HAT_VISOR, ow * 0.85)
				if facing == Facing.FRONT:
					draw_circle(Vector2(0.0, -183.0), 5.0, badge_color)

		# 5. M4-3 玩家 2D 手持当前近战武器图形 + 进化“电锯人”头顶锯片 + “神锅”金色护盾圈
		if chainsaw_man_mode:
			var crest := Rect2(-7.0, -214.0, 14.0, 36.0)
			draw_rect(crest, Palette.WEAPON_EVOLVED_GOLD, true)
			draw_rect(crest, Palette.OUTLINE, false, ow * 0.8)
			for ci: int in range(3):
				var cy: float = -208.0 + float(ci) * 10.0
				draw_line(Vector2(-12.0, cy), Vector2(12.0, cy), Palette.WEAPON_EVOLVED_GLOW, 3.0)
		if not held_weapon_id.is_empty():
			var w_anchor := Vector2(-20.0 - arm_swing, -74.0) if is_side else Vector2(40.0, -82.0 - arm_swing)
			_draw_held_melee_weapon(w_anchor, ow)
		if god_pan_shield:
			draw_arc(Vector2(0.0, -104.0), 74.0, 0.0, TAU, 32, Color(Palette.WEAPON_EVOLVED_GOLD.r, Palette.WEAPON_EVOLVED_GOLD.g, Palette.WEAPON_EVOLVED_GOLD.b, 0.82), 5.5)

		# 6. 近战攻击前摇红色预警描边（巡警保留电棍蓝光同时叠加红色预警轮廓）与霸体白色闪烁描边
		if windup_telegraph:
			var red_a: float = 0.65 + 0.35 * pulse_w
			var red_col := Color(Palette.TELEGRAPH_RED.r, Palette.TELEGRAPH_RED.g, Palette.TELEGRAPH_RED.b, red_a)
			draw_arc(head_center, head_r + 5.0, 0.0, TAU, 28, red_col, ow * 1.35)
			var body_r := Rect2(-36.0 if not is_side else -28.0, -128.0, 72.0 if not is_side else 56.0, 84.0)
			_draw_rounded_outline(body_r, 22.0, red_col, ow * 1.35)
			if windup_is_taser:
				draw_arc(Vector2(0.0, -106.0), 72.0 + 4.0 * pulse_w, 0.0, TAU, 32, Color(Palette.TELEGRAPH_RED.r, Palette.TELEGRAPH_RED.g, Palette.TELEGRAPH_RED.b, 0.55 + 0.35 * pulse_w), 5.5)
		if super_armor:
			var sa_a: float = 0.52 + 0.48 * pulse_w
			var sa_col := Color(Palette.SUPER_ARMOR_WHITE.r, Palette.SUPER_ARMOR_WHITE.g, Palette.SUPER_ARMOR_WHITE.b, sa_a)
			draw_arc(head_center, head_r + 6.5, 0.0, TAU, 28, sa_col, ow * 1.55)
			var sa_body := Rect2(-38.0 if not is_side else -30.0, -130.0, 76.0 if not is_side else 60.0, 128.0)
			_draw_rounded_outline(sa_body, 22.0, sa_col, ow * 1.5)
			draw_arc(Vector2(0.0, -104.0), 76.0 + 3.0 * pulse_w, 0.0, TAU, 32, Color(Palette.SUPER_ARMOR_WHITE.r, Palette.SUPER_ARMOR_WHITE.g, Palette.SUPER_ARMOR_WHITE.b, sa_a * 0.72), 4.5)

		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _draw_held_melee_weapon(anchor: Vector2, ow: float) -> void:
		var evo: bool = held_weapon_evolved
		var gold: Color = Palette.WEAPON_EVOLVED_GOLD
		var glow: Color = Palette.WEAPON_EVOLVED_GLOW
		var swing_boost: float = 16.0 if anim_name == "swing" else 0.0
		var p: Vector2 = anchor + Vector2(6.0, -swing_boost * 0.4)
		match held_weapon_id:
			"bat":
				var col: Color = gold if evo else Palette.BAT
				var pts := PackedVector2Array([
					p + Vector2(-4.0, 4.0),
					p + Vector2(4.0, 8.0),
					p + Vector2(36.0, -48.0),
					p + Vector2(22.0, -56.0),
				])
				draw_colored_polygon(pts, col)
				var cl: PackedVector2Array = pts.duplicate()
				cl.append(pts[0])
				draw_polyline(cl, Palette.OUTLINE, ow * 0.8)
				if evo:
					for si: int in range(3):
						var sp: Vector2 = p.lerp(p + Vector2(29.0, -52.0), 0.45 + float(si) * 0.22)
						draw_line(sp + Vector2(-9.0, -5.0), sp + Vector2(9.0, 5.0), glow, 3.5)

			"sledgehammer":
				var head_col: Color = gold if evo else Palette.WEAPON_SLEDGE_HEAD
				draw_line(p + Vector2(-4.0, 8.0), p + Vector2(28.0, -46.0), Palette.WOOD_DARK, 8.0)
				var hrect := Rect2(p.x + 8.0, p.y - 68.0, 40.0, 26.0)
				_draw_rounded_box(hrect, 5.0, head_col, ow * 0.85)
				if evo:
					draw_line(hrect.position + Vector2(6.0, 13.0), hrect.end - Vector2(6.0, 13.0), glow, 3.6)

			"chainsaw":
				var bcol: Color = gold if evo else Palette.WEAPON_CHAINSAW_BODY
				var bl_col: Color = glow if evo else Palette.WEAPON_CHAINSAW_BLADE
				var blade := Rect2(p.x + 12.0, p.y - 16.0, 46.0, 18.0)
				draw_rect(blade, bl_col, true)
				draw_rect(blade, Palette.OUTLINE, false, ow * 0.75)
				for ti: int in range(5):
					var tx: float = blade.position.x + 6.0 + float(ti) * 8.5
					draw_line(Vector2(tx, blade.position.y), Vector2(tx + 3.0, blade.position.y - 6.0), Palette.OUTLINE, 3.0)
					draw_line(Vector2(tx, blade.end.y), Vector2(tx + 3.0, blade.end.y + 6.0), Palette.OUTLINE, 3.0)
				_draw_rounded_box(Rect2(p.x - 10.0, p.y - 22.0, 28.0, 28.0), 6.0, bcol, ow * 0.8)

			"katana":
				var bl_col: Color = glow if evo else Palette.WEAPON_KATANA_BLADE
				var pts := PackedVector2Array([
					p + Vector2(0.0, 0.0),
					p + Vector2(54.0, -56.0),
					p + Vector2(46.0, -38.0),
					p + Vector2(8.0, 6.0),
				])
				draw_colored_polygon(pts, bl_col)
				var cl: PackedVector2Array = pts.duplicate()
				cl.append(pts[0])
				draw_polyline(cl, Palette.OUTLINE, ow * 0.7)
				draw_line(p + Vector2(-4.0, -6.0), p + Vector2(10.0, 8.0), gold, 5.0)
				draw_line(p + Vector2(2.0, 2.0), p + Vector2(-12.0, 18.0), Palette.WEAPON_KATANA_GRIP, 6.5)

			"flail":
				var iron_col: Color = gold if evo else Palette.WEAPON_FLAIL_IRON
				draw_line(p + Vector2(-4.0, 8.0), p + Vector2(10.0, -14.0), Palette.WOOD, 7.0)
				draw_line(p + Vector2(10.0, -14.0), p + Vector2(36.0, -32.0), Palette.METAL, 4.0)
				var bc: Vector2 = p + Vector2(42.0, -34.0)
				for si: int in range(6):
					var ang: float = TAU * float(si) / 6.0
					draw_line(bc + Vector2(cos(ang), sin(ang)) * 12.0, bc + Vector2(cos(ang), sin(ang)) * 22.0, glow if evo else Palette.METAL, 3.5)
				draw_circle(bc, 15.0, iron_col)
				draw_arc(bc, 15.0, 0.0, TAU, 16, Palette.OUTLINE, ow * 0.8)

			"pan":
				var pcol: Color = gold if evo else Palette.WEAPON_PAN_IRON
				draw_line(p + Vector2(-4.0, 6.0), p + Vector2(16.0, -12.0), Palette.OUTLINE, 8.5)
				var pc: Vector2 = p + Vector2(30.0, -24.0)
				draw_circle(pc, 22.0, pcol)
				draw_arc(pc, 14.0, 0.0, TAU, 16, glow if evo else Palette.METAL_DARK, 3.0)
				draw_arc(pc, 22.0, 0.0, TAU, 18, Palette.OUTLINE, ow * 0.85)

			"fish":
				var fcol: Color = gold if evo else Palette.WEAPON_FISH_BODY
				var belly: Color = glow if evo else Palette.WEAPON_FISH_BELLY
				var fpts := PackedVector2Array([
					p + Vector2(-4.0, 4.0),
					p + Vector2(14.0, -24.0),
					p + Vector2(48.0, -48.0),
					p + Vector2(56.0, -32.0),
					p + Vector2(32.0, -4.0),
				])
				draw_colored_polygon(fpts, fcol)
				var cl: PackedVector2Array = fpts.duplicate()
				cl.append(fpts[0])
				draw_polyline(cl, Palette.OUTLINE, ow * 0.8)
				draw_line(p + Vector2(12.0, -4.0), p + Vector2(40.0, -26.0), belly, 4.0)
				draw_circle(p + Vector2(42.0, -36.0), 4.0, Palette.OUTLINE)

	func _draw_dog() -> void:
		# 侧面四脚警犬：默认朝左，facing == RIGHT 时水平镜像朝右
		var pivot := Vector2(128.0, 232.0)
		var flip_x: float = -1.0 if facing == Facing.RIGHT else 1.0
		draw_set_transform(pivot, tilt_rad, Vector2(squash.x * flip_x, squash.y))

		var ow: float = Tuning.SPRITE_OUTLINE_WIDTH
		var pulse_w: float = 0.5 + 0.5 * sin(fx_pulse)
		var telegraph_tint: float = (0.38 + 0.42 * pulse_w) if windup_telegraph else 0.0
		var fur_col: Color = dog_fur_color.lerp(flash_color, flash_alpha)
		var dark_col: Color = dog_dark_color.lerp(flash_color, flash_alpha)
		var vest_col: Color = dog_vest_color.lerp(flash_color, flash_alpha)
		if telegraph_tint > 0.01:
			fur_col = fur_col.lerp(Palette.TELEGRAPH_RED, telegraph_tint)
			dark_col = dark_col.lerp(Palette.TELEGRAPH_RED, telegraph_tint * 0.85)
			vest_col = vest_col.lerp(Palette.TELEGRAPH_RED, telegraph_tint)

		var stride: float = sin(run_phase) * 16.0 if anim_name == "run" else 0.0
		var eat_dip: float = 28.0 + sin(run_phase * 2.2) * 8.0 if anim_name == "eat" else 0.0
		var crouch_y: float = 22.0 if dog_crouch else 0.0
		var tail_wag: float = sin(run_phase * 2.0) * 10.0

		if is_muscle_dog:
			fur_col = Palette.MUSCLE_DOG_FUR.lerp(flash_color, flash_alpha)
			dark_col = Palette.MUSCLE_DOG_DARK.lerp(flash_color, flash_alpha)
			if telegraph_tint > 0.01:
				fur_col = fur_col.lerp(Palette.TELEGRAPH_RED, telegraph_tint)
				dark_col = dark_col.lerp(Palette.TELEGRAPH_RED, telegraph_tint * 0.85)

		# 1. 远侧双腿（暗一点，肌肉狗更粗壮）
		var leg_w: float = 25.0 if is_muscle_dog else 18.0
		_draw_rounded_box(Rect2(-46.0 + stride * 0.65, -62.0 + crouch_y * 0.5, leg_w, 60.0 - crouch_y * 0.4), 7.0, fur_col.darkened(0.18), ow)
		_draw_rounded_box(Rect2(28.0 - stride * 0.65, -62.0 + crouch_y * 0.5, leg_w, 60.0 - crouch_y * 0.4), 7.0, fur_col.darkened(0.18), ow)

		# 2. 翘起的尾巴（右侧）
		var tail_pts := PackedVector2Array([
			Vector2(54.0, -96.0 + crouch_y),
			Vector2(82.0, -124.0 + tail_wag + crouch_y),
			Vector2(90.0, -112.0 + tail_wag + crouch_y),
			Vector2(58.0, -82.0 + crouch_y),
		])
		draw_colored_polygon(tail_pts, dark_col)
		var tail_outline := tail_pts.duplicate()
		tail_outline.append(tail_pts[0])
		draw_polyline(tail_outline, Palette.OUTLINE, ow)

		# 3. 躯干与警用背心（肌肉狗胸肩更膨大 + 粗壮血管脉络）
		var torso_rect := Rect2(-64.0, -132.0 + crouch_y, 130.0, 80.0) if is_muscle_dog else Rect2(-56.0, -116.0 + crouch_y, 114.0, 64.0)
		_draw_rounded_box(torso_rect, 28.0 if is_muscle_dog else 26.0, fur_col, ow)
		# 深色背毛
		_draw_rounded_box(Rect2(-38.0, -128.0 + crouch_y if is_muscle_dog else -116.0 + crouch_y, 82.0 if is_muscle_dog else 74.0, 30.0 if is_muscle_dog else 26.0), 12.0, dark_col, ow * 0.7)
		if is_muscle_dog:
			# 肌肉块轮廓与隆起青筋血管线
			draw_arc(Vector2(-30.0, -94.0 + crouch_y), 24.0, PI * 0.15, PI * 1.15, 12, dark_col, 4.5)
			draw_arc(Vector2(24.0, -92.0 + crouch_y), 22.0, -PI * 0.25, PI * 0.85, 12, dark_col, 4.5)
			var vcol: Color = Palette.MUSCLE_DOG_VEIN
			draw_polyline(PackedVector2Array([
				Vector2(-46.0, -104.0 + crouch_y),
				Vector2(-32.0, -92.0 + crouch_y),
				Vector2(-18.0, -98.0 + crouch_y),
				Vector2(-8.0, -80.0 + crouch_y),
			]), vcol, 4.0)
			draw_polyline(PackedVector2Array([
				Vector2(14.0, -106.0 + crouch_y),
				Vector2(28.0, -92.0 + crouch_y),
				Vector2(42.0, -96.0 + crouch_y),
				Vector2(50.0, -78.0 + crouch_y),
			]), vcol, 4.0)
			draw_line(Vector2(-34.0, -118.0 + crouch_y), Vector2(-22.0, -102.0 + crouch_y), vcol, 3.2)
		# 警犬战术背心 + 徽章（肌肉狗把背心撑紧）
		_draw_rounded_box(Rect2(-24.0, -114.0 + crouch_y, 48.0, 56.0), 10.0, vest_col, ow * 0.85)
		draw_circle(Vector2(-2.0, -86.0 + crouch_y), 6.0, badge_color)

		# 4. 近侧双腿
		var front_leg_w: float = 26.0 if is_muscle_dog else 19.0
		_draw_rounded_box(Rect2(-38.0 - stride * 0.8, -60.0 + crouch_y * 0.5, front_leg_w, 58.0 - crouch_y * 0.4), 7.0, fur_col, ow)
		_draw_rounded_box(Rect2(22.0 + stride * 0.8, -60.0 + crouch_y * 0.5, front_leg_w, 58.0 - crouch_y * 0.4), 7.0, fur_col, ow)

		# 5. 狗头、立耳、口鼻与眼睛（朝左，吃食物或伏低前扑时低头）
		var head_pos := Vector2(-64.0 if is_muscle_dog else -62.0, -124.0 + eat_dip + crouch_y)
		# 后耳
		var ear_back := PackedVector2Array([
			head_pos + Vector2(6.0, -18.0),
			head_pos + Vector2(20.0, -52.0),
			head_pos + Vector2(28.0, -14.0),
		])
		draw_colored_polygon(ear_back, dark_col)
		draw_polyline(PackedVector2Array([ear_back[0], ear_back[1], ear_back[2], ear_back[0]]), Palette.OUTLINE, ow)

		# 头圆与长吻部
		draw_circle(head_pos, 29.0, fur_col)
		_draw_rounded_box(Rect2(head_pos.x - 48.0, head_pos.y - 6.0, 34.0, 22.0), 9.0, fur_col, ow)
		draw_arc(head_pos, 29.0, 0.0, TAU, 24, Palette.OUTLINE, ow)

		# 前耳
		var ear_front := PackedVector2Array([
			head_pos + Vector2(-8.0, -18.0),
			head_pos + Vector2(4.0, -54.0),
			head_pos + Vector2(16.0, -16.0),
		])
		draw_colored_polygon(ear_front, dark_col)
		draw_polyline(PackedVector2Array([ear_front[0], ear_front[1], ear_front[2], ear_front[0]]), Palette.OUTLINE, ow)

		# 鼻头与眼睛（预判扑咬 / 肌肉狗时亮红眼）
		draw_circle(head_pos + Vector2(-46.0, 1.0), 6.5, Palette.OUTLINE)
		if dog_red_eyes or is_muscle_dog:
			var eye_p: Vector2 = head_pos + Vector2(-12.0, -6.0)
			draw_circle(eye_p, 9.5, Color(Palette.DOG_POUNCE_RED_EYE.r, Palette.DOG_POUNCE_RED_EYE.g, Palette.DOG_POUNCE_RED_EYE.b, 0.45))
			draw_circle(eye_p, 6.2, Palette.DOG_POUNCE_RED_EYE)
			draw_circle(eye_p + Vector2(-1.5, -1.5), 2.4, Palette.UI_TEXT)
		else:
			draw_circle(head_pos + Vector2(-12.0, -6.0), 4.5, Palette.OUTLINE)

		if windup_telegraph:
			var red_a: float = 0.65 + 0.35 * pulse_w
			var red_col := Color(Palette.TELEGRAPH_RED.r, Palette.TELEGRAPH_RED.g, Palette.TELEGRAPH_RED.b, red_a)
			_draw_rounded_outline(Rect2(-62.0, -122.0, 126.0, 76.0), 28.0, red_col, ow * 1.35)
			draw_arc(head_pos, 34.0, 0.0, TAU, 24, red_col, ow * 1.35)
		if super_armor:
			var sa_a: float = 0.52 + 0.48 * pulse_w
			var sa_col := Color(Palette.SUPER_ARMOR_WHITE.r, Palette.SUPER_ARMOR_WHITE.g, Palette.SUPER_ARMOR_WHITE.b, sa_a)
			_draw_rounded_outline(Rect2(-64.0, -124.0, 130.0, 82.0), 28.0, sa_col, ow * 1.55)
			draw_arc(head_pos, 36.0, 0.0, TAU, 24, sa_col, ow * 1.55)

		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _draw_rounded_outline(rect: Rect2, radius: float, line_col: Color, ow: float) -> void:
		var r: float = minf(radius, minf(rect.size.x, rect.size.y) * 0.5)
		var pts := PackedVector2Array()
		var corners: Array[Vector2] = [
			Vector2(rect.end.x - r, rect.position.y + r),
			Vector2(rect.end.x - r, rect.end.y - r),
			Vector2(rect.position.x + r, rect.end.y - r),
			Vector2(rect.position.x + r, rect.position.y + r),
		]
		var start_angles: Array[float] = [-PI * 0.5, 0.0, PI * 0.5, PI]
		for c: int in range(4):
			var center: Vector2 = corners[c]
			var a0: float = start_angles[c]
			for s: int in range(4):
				var ang: float = a0 + (PI * 0.5) * (float(s) / 3.0)
				pts.append(center + Vector2(cos(ang) * r, sin(ang) * r))
		var closed := pts.duplicate()
		closed.append(pts[0])
		draw_polyline(closed, line_col, ow)

	func _draw_rounded_box(rect: Rect2, radius: float, fill_col: Color, ow: float) -> void:
		var r: float = minf(radius, minf(rect.size.x, rect.size.y) * 0.5)
		var pts := PackedVector2Array()
		var corners: Array[Vector2] = [
			Vector2(rect.end.x - r, rect.position.y + r),
			Vector2(rect.end.x - r, rect.end.y - r),
			Vector2(rect.position.x + r, rect.end.y - r),
			Vector2(rect.position.x + r, rect.position.y + r),
		]
		var start_angles: Array[float] = [-PI * 0.5, 0.0, PI * 0.5, PI]
		for c: int in range(4):
			var center: Vector2 = corners[c]
			var a0: float = start_angles[c]
			for s: int in range(4):
				var ang: float = a0 + (PI * 0.5) * (float(s) / 3.0)
				pts.append(center + Vector2(cos(ang) * r, sin(ang) * r))
		draw_colored_polygon(pts, fill_col)
		var closed := pts.duplicate()
		closed.append(pts[0])
		draw_polyline(closed, Palette.OUTLINE, ow)


const _VIEWPORT_SIZE: int = 256
const _CHAR_PIXEL_HEIGHT: float = 185.0
const _DOG_PIXEL_HEIGHT: float = 148.0
const _FEET_Y_IN_VP: float = 236.0

const _SILHOUETTE_SHADER_CODE: String = """
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, blend_mix, cull_disabled;

uniform sampler2D sprite_tex : source_color, filter_linear;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec4 silhouette_color : source_color = vec4(1.0, 0.875, 0.349, 0.45);
uniform float depth_bias = 0.14;

void vertex() {
	vec3 cam_z = normalize(vec3(INV_VIEW_MATRIX[2].x, 0.0, INV_VIEW_MATRIX[2].z));
	vec3 bill_x = normalize(cross(vec3(0.0, 1.0, 0.0), cam_z));
	vec3 bill_y = vec3(0.0, 1.0, 0.0);
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	float sz = length(MODEL_MATRIX[2].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(bill_x * sx, 0.0),
		vec4(bill_y * sy, 0.0),
		vec4(cam_z * sz, 0.0),
		MODEL_MATRIX[3]
	);
}

void fragment() {
	float tex_a = texture(sprite_tex, UV).a;
	if (tex_a < 0.5) {
		discard;
	}
	float raw_depth = texture(depth_tex, SCREEN_UV).x;
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw_depth);
	vec4 view_p = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	float denom = (abs(view_p.w) > 0.0001) ? view_p.w : 1.0;
	view_p.xyz /= denom;
	float scene_dist = -view_p.z;
	float frag_dist = -VERTEX.z;
	// 仅在场景中存在比玩家更靠近镜头的不透明物体（建筑墙体/屋顶）时显示剪影
	if (frag_dist - scene_dist < depth_bias) {
		discard;
	}
	ALBEDO = silhouette_color.rgb;
	ALPHA = silhouette_color.a;
}
"""

static var _silhouette_shader: Shader = null

var _viewport: SubViewport = null
var _canvas: PaperCanvas = null
var _sprite: Sprite3D = null
var _silhouette_mesh: MeshInstance3D = null
var _silhouette_mat: ShaderMaterial = null
var _shadow_mesh: MeshInstance3D = null
var _shadow_mat: StandardMaterial3D = null
var _ready_ring_mesh: MeshInstance3D = null
var _ready_ring_mat: StandardMaterial3D = null
var _ready_pulse_timer: float = 0.0

var _appearance_cfg: Dictionary = {}
var _target_height: float = 1.7
var _is_dog: bool = false

var _facing: int = Facing.FRONT
var _anim_name: String = "idle"
var _base_sprite_y: float = 0.0
var _run_phase: float = 0.0
var _squash: Vector2 = Vector2.ONE
var _tilt_rad: float = 0.0
var _extra_tilt_rad: float = 0.0
var _squashed_flat: bool = false
var _paralyzed: bool = false
var _paralyze_time: float = 0.0
var _flash_alpha: float = 0.0
var _flash_color: Color = Palette.UI_TEXT
var _swing_anim_timer: float = 0.0
var _air_height: float = 0.0
var _opacity: float = 1.0
var _windup_telegraph: bool = false
var _windup_is_taser: bool = false
var _super_armor: bool = false
var _dog_red_eyes: bool = false
var _dog_crouch: bool = false
var _is_muscle_dog: bool = false
var _fx_pulse: float = 0.0
var _redraw_interval: float = 0.0
var _redraw_accum: float = 0.0
var _force_redraw: bool = true


func _ready() -> void:
	_target_height = float(_appearance_cfg.get("height", Tuning.PLAYER_HEIGHT))
	_is_dog = bool(_appearance_cfg.get("is_dog", false))
	_build_viewport_and_sprite()
	_build_ground_shadow()
	_apply_appearance_to_canvas()


func configure_appearance(cfg: Dictionary) -> void:
	_appearance_cfg = cfg.duplicate()
	_target_height = float(_appearance_cfg.get("height", Tuning.PLAYER_HEIGHT))
	_is_dog = bool(_appearance_cfg.get("is_dog", false))
	if _canvas != null:
		_apply_appearance_to_canvas()
	if _sprite != null:
		var ref_px: float = _DOG_PIXEL_HEIGHT if _is_dog else _CHAR_PIXEL_HEIGHT
		var px_size: float = _target_height / ref_px
		_base_sprite_y = (_FEET_Y_IN_VP - float(_VIEWPORT_SIZE) * 0.5) * px_size
		_sprite.pixel_size = px_size
		_sprite.position.y = _base_sprite_y
		if _silhouette_mesh != null and _silhouette_mesh.mesh is QuadMesh:
			var quad_s: float = float(_VIEWPORT_SIZE) * px_size
			(_silhouette_mesh.mesh as QuadMesh).size = Vector2(quad_s, quad_s)
			_silhouette_mesh.position.y = _base_sprite_y
	if _shadow_mesh != null:
		var s_scale: float = float(_appearance_cfg.get("shadow_scale", 1.0))
		_shadow_mesh.scale = Vector3(s_scale, 1.0, s_scale)


func _apply_appearance_to_canvas() -> void:
	if _canvas == null:
		return
	_canvas.shirt_color = _appearance_cfg.get("shirt_color", Palette.SHIRT)
	_canvas.pants_color = _appearance_cfg.get("pants_color", Palette.PANTS)
	_canvas.skin_color = _appearance_cfg.get("skin_color", Palette.SKIN)
	_canvas.has_hat = bool(_appearance_cfg.get("has_hat", false))
	_canvas.hat_color = _appearance_cfg.get("hat_color", Palette.POLICE_PATROL_SHIRT)
	_canvas.has_badge = bool(_appearance_cfg.get("has_badge", false))
	_canvas.badge_color = _appearance_cfg.get("badge_color", Palette.COIN)
	_canvas.has_helmet = bool(_appearance_cfg.get("has_helmet", false))
	_canvas.helmet_color = _appearance_cfg.get("helmet_color", Palette.POLICE_SWAT_ARMOR)
	_canvas.visor_color = _appearance_cfg.get("visor_color", Color.TRANSPARENT)
	_canvas.has_vest = bool(_appearance_cfg.get("has_vest", false))
	_canvas.vest_color = _appearance_cfg.get("vest_color", Palette.POLICE_SWAT_ARMOR)
	_canvas.is_dog = _is_dog
	_canvas.dog_fur_color = _appearance_cfg.get("dog_fur_color", Palette.POLICE_DOG_FUR)
	_canvas.dog_dark_color = _appearance_cfg.get("dog_dark_color", Palette.POLICE_DOG_DARK)
	_canvas.dog_vest_color = _appearance_cfg.get("dog_vest_color", Palette.POLICE_DOG_VEST)
	_canvas.queue_redraw()


func _build_viewport_and_sprite() -> void:
	_viewport = SubViewport.new()
	_viewport.name = "PaperViewport"
	_viewport.size = Vector2i(_VIEWPORT_SIZE, _VIEWPORT_SIZE)
	_viewport.transparent_bg = true
	_viewport.disable_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)

	_canvas = PaperCanvas.new()
	_canvas.name = "PaperCanvas"
	_viewport.add_child(_canvas)

	var ref_px: float = _DOG_PIXEL_HEIGHT if _is_dog else _CHAR_PIXEL_HEIGHT
	var px_size: float = _target_height / ref_px
	_base_sprite_y = (_FEET_Y_IN_VP - float(_VIEWPORT_SIZE) * 0.5) * px_size

	_sprite = Sprite3D.new()
	_sprite.name = "PaperSprite3D"
	_sprite.texture = _viewport.get_texture()
	_sprite.pixel_size = px_size
	_sprite.centered = true
	_sprite.position = Vector3(0.0, _base_sprite_y, 0.0)
	_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_sprite.shaded = true
	_sprite.alpha_cut = StageRun.actor_cut()
	_sprite.alpha_scissor_threshold = 0.5
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_sprite)


func _build_ground_shadow() -> void:
	_shadow_mesh = MeshInstance3D.new()
	_shadow_mesh.name = "FootShadow"
	var plane := PlaneMesh.new()
	var s_scale: float = float(_appearance_cfg.get("shadow_scale", 1.0))
	plane.size = Vector2(1.05 * s_scale, 0.92 * s_scale)
	_shadow_mesh.mesh = plane
	_shadow_mesh.position = Vector3(0.0, 0.016, 0.0)
	_shadow_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_shadow_mat = StandardMaterial3D.new()
	_shadow_mat.albedo_texture = ProcTextures.get_soft_shadow_texture()
	_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_mesh.material_override = _shadow_mat
	add_child(_shadow_mesh)


func enable_occlusion_silhouette() -> void:
	if _silhouette_mesh != null or _viewport == null or _sprite == null:
		return
	if _silhouette_shader == null:
		_silhouette_shader = Shader.new()
		_silhouette_shader.code = _SILHOUETTE_SHADER_CODE

	var quad_w: float = float(_VIEWPORT_SIZE) * _sprite.pixel_size
	var quad := QuadMesh.new()
	quad.size = Vector2(quad_w, quad_w)

	_silhouette_mat = ShaderMaterial.new()
	_silhouette_mat.shader = _silhouette_shader
	_silhouette_mat.render_priority = 12
	_silhouette_mat.set_shader_parameter("sprite_tex", _viewport.get_texture())
	_silhouette_mat.set_shader_parameter(
		"silhouette_color",
		Color(Palette.PLAYER_SILHOUETTE.r, Palette.PLAYER_SILHOUETTE.g, Palette.PLAYER_SILHOUETTE.b, Tuning.PLAYER_SILHOUETTE_ALPHA)
	)
	_silhouette_mat.set_shader_parameter("depth_bias", 0.14)

	_silhouette_mesh = MeshInstance3D.new()
	_silhouette_mesh.name = "OcclusionSilhouette"
	_silhouette_mesh.mesh = quad
	_silhouette_mesh.position = Vector3(0.0, _base_sprite_y, 0.0)
	_silhouette_mesh.material_override = _silhouette_mat
	_silhouette_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_silhouette_mesh)


func enable_dash_ready_ring() -> void:
	if _ready_ring_mesh != null:
		return
	_ready_ring_mesh = MeshInstance3D.new()
	_ready_ring_mesh.name = "DashReadyRing"
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.15, 1.15)
	_ready_ring_mesh.mesh = plane
	_ready_ring_mesh.position = Vector3(0.0, 0.024, 0.0)
	_ready_ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ready_ring_mesh.visible = false

	_ready_ring_mat = StandardMaterial3D.new()
	_ready_ring_mat.albedo_texture = ProcTextures.get_ring_texture()
	_ready_ring_mat.albedo_color = Color(Palette.DASH_READY_RING.r, Palette.DASH_READY_RING.g, Palette.DASH_READY_RING.b, 0.9)
	_ready_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ready_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ready_ring_mat.emission_enabled = true
	_ready_ring_mat.emission = Palette.DASH_READY_RING
	_ready_ring_mat.emission_energy_multiplier = 2.0
	_ready_ring_mesh.material_override = _ready_ring_mat
	add_child(_ready_ring_mesh)


func trigger_dash_ready_pulse() -> void:
	if _ready_ring_mesh == null:
		enable_dash_ready_ring()
	_ready_pulse_timer = Tuning.PLAYER_DASH_READY_PULSE_DURATION


func capture_ghost_texture() -> ImageTexture:
	if _viewport == null:
		return null
	var vtex: ViewportTexture = _viewport.get_texture()
	if vtex == null:
		return null
	var img: Image = vtex.get_image()
	if img == null or img.is_empty():
		return null
	return ImageTexture.create_from_image(img)


func get_sprite_world_position() -> Vector3:
	if _sprite != null and _sprite.is_inside_tree():
		return _sprite.global_position
	return global_position + Vector3(0.0, _base_sprite_y, 0.0)


func get_sprite_pixel_size() -> float:
	if _sprite != null:
		return _sprite.pixel_size
	return _target_height / _CHAR_PIXEL_HEIGHT


func set_facing(dir: int) -> void:
	var clamped: int = clampi(dir, Facing.FRONT, Facing.RIGHT)
	if _is_dog:
		# 警犬保持侧面朝左或朝右
		if clamped != Facing.LEFT and clamped != Facing.RIGHT:
			return
	if _facing == clamped:
		return
	_facing = clamped
	if _canvas != null:
		_canvas.facing = _facing
		_force_redraw = true
		if _redraw_interval <= 0.0:
			_canvas.queue_redraw()


func trigger_flash(color: Color, alpha: float = 0.9) -> void:
	_flash_color = color
	_flash_alpha = clampf(alpha, 0.0, 1.0)


func set_paralyzed(active: bool) -> void:
	_paralyzed = active


func set_windup_telegraph(active: bool, is_taser: bool = false) -> void:
	if _windup_telegraph == active and _windup_is_taser == is_taser:
		return
	_windup_telegraph = active
	_windup_is_taser = is_taser
	_force_redraw = true


func set_super_armor(active: bool) -> void:
	if _super_armor == active:
		return
	_super_armor = active
	_force_redraw = true


func set_dog_red_eyes(active: bool) -> void:
	if _dog_red_eyes == active:
		return
	_dog_red_eyes = active
	_force_redraw = true


func set_dog_crouch(active: bool) -> void:
	if _dog_crouch == active:
		return
	_dog_crouch = active
	_force_redraw = true


func set_muscle_dog(active: bool) -> void:
	if _is_muscle_dog == active:
		return
	_is_muscle_dog = active
	_force_redraw = true


func set_extra_tilt(rad: float) -> void:
	_extra_tilt_rad = rad


func set_squashed_flat(active: bool) -> void:
	_squashed_flat = active


func set_air_height(height_above_ground: float) -> void:
	_air_height = maxf(0.0, height_above_ground)


func set_held_weapon(weapon_id: String, evolved: bool = false) -> void:
	if _canvas == null:
		return
	if _canvas.held_weapon_id == weapon_id and _canvas.held_weapon_evolved == evolved:
		return
	_canvas.held_weapon_id = weapon_id
	_canvas.held_weapon_evolved = evolved
	_force_redraw = true
	if _redraw_interval <= 0.0:
		_canvas.queue_redraw()


func set_chainsaw_man_mode(active: bool) -> void:
	if _canvas == null or _canvas.chainsaw_man_mode == active:
		return
	_canvas.chainsaw_man_mode = active
	_force_redraw = true
	if _redraw_interval <= 0.0:
		_canvas.queue_redraw()


func set_god_pan_shield(active: bool) -> void:
	if _canvas == null or _canvas.god_pan_shield == active:
		return
	_canvas.god_pan_shield = active
	_force_redraw = true
	if _redraw_interval <= 0.0:
		_canvas.queue_redraw()


func set_opacity(alpha: float) -> void:
	_opacity = clampf(alpha, 0.0, 1.0)
	if _sprite != null:
		if _opacity < 0.995:
			_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		else:
			_sprite.alpha_cut = StageRun.actor_cut()
		_sprite.modulate = Color(1.0, 1.0, 1.0, _opacity)
	if _shadow_mat != null:
		var c: Color = _shadow_mat.albedo_color
		_shadow_mat.albedo_color = Color(c.r, c.g, c.b, _opacity)


func set_redraw_interval(interval_sec: float) -> void:
	_redraw_interval = maxf(0.0, interval_sec)
	_redraw_accum = randf_range(0.0, _redraw_interval)
	_force_redraw = true
	if _viewport != null:
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE if _redraw_interval > 0.0 else SubViewport.UPDATE_ALWAYS


func play(anim_name: String) -> void:
	if anim_name == "swing":
		_anim_name = "swing"
		_swing_anim_timer = Tuning.PLAYER_BAT_ANIM_DURATION
		_squash = Vector2(Tuning.PLAYER_SWING_SQUASH_X, Tuning.PLAYER_SWING_SQUASH_Y)
		_tilt_rad = deg_to_rad(8.0) * (-1.0 if _facing == Facing.LEFT else 1.0)
	elif anim_name == "hit":
		_anim_name = "hit"
		_squash = Vector2(0.86, 1.16)
		_flash_color = Palette.UI_TEXT
		_flash_alpha = 0.85
	elif anim_name == "hurt":
		_anim_name = "hurt"
		_squash = Vector2(1.22, 0.80)
		_flash_color = Palette.POLICE_ALERT_RED
		_flash_alpha = 0.92
	elif anim_name == "dash":
		_anim_name = "run"
		_squash = Vector2(1.26, 0.84)
		_tilt_rad = deg_to_rad(13.0) * (-1.0 if _facing == Facing.LEFT else 1.0)
		_flash_color = Palette.DASH_GHOST
		_flash_alpha = 0.35
	elif anim_name == "bonk":
		_anim_name = "hit"
		_squash = Vector2(1.34, 0.72)
		_tilt_rad = deg_to_rad(-16.0) * (-1.0 if _facing == Facing.LEFT else 1.0)
		_flash_color = Palette.COIN
		_flash_alpha = 0.75
	elif anim_name == "jump":
		_anim_name = "jump"
		_squash = Vector2(0.84, 1.24)
		_tilt_rad = deg_to_rad(10.0) * (-1.0 if _facing == Facing.LEFT else 1.0)
	elif anim_name == "land":
		_anim_name = "idle"
		_squash = Vector2(1.32, 0.72)
		_tilt_rad = 0.0
	else:
		if _swing_anim_timer <= 0.0:
			_anim_name = anim_name
	if _canvas != null:
		_canvas.anim_name = _anim_name
		_force_redraw = true
		if _redraw_interval <= 0.0:
			_canvas.queue_redraw()


func _process(delta: float) -> void:
	if _canvas == null or _sprite == null:
		return

	if _swing_anim_timer > 0.0:
		_swing_anim_timer = maxf(0.0, _swing_anim_timer - delta)

	var bob_y: float = 0.0
	var target_tilt: float = _extra_tilt_rad
	if _paralyzed:
		_paralyze_time += delta * 42.0
		bob_y = absf(sin(_paralyze_time)) * 0.03
		target_tilt = _extra_tilt_rad + sin(_paralyze_time) * deg_to_rad(10.0)
		_flash_color = Palette.TASER_GLOW
		_flash_alpha = 0.35 + 0.35 * (0.5 + 0.5 * sin(_paralyze_time * 1.4))
	elif _anim_name == "run" and _swing_anim_timer <= 0.0:
		var freq: float = Tuning.PLAYER_RUN_BOB_FREQ * (1.35 if _is_dog else 1.0)
		_run_phase += delta * freq
		bob_y = absf(sin(_run_phase)) * Tuning.PLAYER_RUN_BOB_HEIGHT
		target_tilt = _extra_tilt_rad + sin(_run_phase) * deg_to_rad(Tuning.PLAYER_RUN_TILT_DEG)
	elif _anim_name == "eat":
		_run_phase += delta * 6.0
		bob_y = absf(sin(_run_phase)) * 0.02
		target_tilt = _extra_tilt_rad
	elif _anim_name == "jump":
		bob_y = 0.0
		target_tilt = _extra_tilt_rad + deg_to_rad(10.0) * (-1.0 if _facing == Facing.LEFT else 1.0)
	elif _swing_anim_timer <= 0.0:
		_run_phase += delta * 2.6
		bob_y = sin(_run_phase) * 0.012
		target_tilt = _extra_tilt_rad

	var recover: float = 1.0 - exp(-Tuning.PLAYER_ANIM_RECOVER_SPEED * delta)
	var target_squash: Vector2 = Vector2(1.38, 0.58) if _squashed_flat else Vector2.ONE
	_squash = _squash.lerp(target_squash, recover)
	_tilt_rad = lerpf(_tilt_rad, target_tilt, recover)
	if not _paralyzed:
		_flash_alpha = maxf(0.0, _flash_alpha - delta * 6.5)

	_sprite.position.y = _base_sprite_y + bob_y
	if _silhouette_mesh != null:
		_silhouette_mesh.position.y = _base_sprite_y + bob_y

	if _shadow_mesh != null:
		var base_s: float = float(_appearance_cfg.get("shadow_scale", 1.0))
		if _air_height > 0.02:
			_shadow_mesh.position.y = -_air_height + 0.02
			var air_s: float = clampf(1.0 - _air_height * 0.075, 0.48, 1.0) * base_s
			_shadow_mesh.scale = Vector3(air_s, 1.0, air_s)
		else:
			_shadow_mesh.position.y = 0.016
			var shadow_s: float = clampf(1.0 - bob_y * 1.4, 0.82, 1.04) * base_s
			_shadow_mesh.scale = Vector3(shadow_s, 1.0, shadow_s)

	if _ready_pulse_timer > 0.0:
		_ready_pulse_timer = maxf(0.0, _ready_pulse_timer - delta)
		var p_dur: float = maxf(Tuning.PLAYER_DASH_READY_PULSE_DURATION, 0.05)
		var p: float = 1.0 - (_ready_pulse_timer / p_dur)
		var fade: float = (1.0 - p) * (1.0 - p)
		if _ready_ring_mesh != null and _ready_ring_mat != null:
			_ready_ring_mesh.visible = _ready_pulse_timer > 0.0
			var ring_s: float = lerpf(0.65, 1.32, p)
			_ready_ring_mesh.scale = Vector3(ring_s, 1.0, ring_s)
			_ready_ring_mat.albedo_color = Color(Palette.DASH_READY_RING.r, Palette.DASH_READY_RING.g, Palette.DASH_READY_RING.b, fade * 0.92)
			_ready_ring_mat.emission_energy_multiplier = 2.2 * fade
		if _shadow_mat != null:
			_shadow_mat.albedo_color = Color.WHITE.lerp(Palette.DASH_READY_RING, fade * 0.75)
	elif _ready_ring_mesh != null and _ready_ring_mesh.visible:
		_ready_ring_mesh.visible = false
		if _shadow_mat != null:
			_shadow_mat.albedo_color = Color.WHITE

	if _windup_telegraph or _super_armor:
		_fx_pulse += delta * 26.0

	var should_redraw: bool = true
	if _redraw_interval > 0.0:
		var eff_interval: float = minf(_redraw_interval, 0.035) if (_windup_telegraph or _super_armor) else _redraw_interval
		_redraw_accum += delta
		if _force_redraw or _redraw_accum >= eff_interval:
			_redraw_accum = 0.0
			_force_redraw = false
			should_redraw = true
		else:
			should_redraw = false

	if should_redraw:
		_canvas.facing = _facing
		_canvas.anim_name = _anim_name
		_canvas.run_phase = _run_phase
		_canvas.tilt_rad = _tilt_rad
		_canvas.squash = _squash
		_canvas.flash_alpha = _flash_alpha
		_canvas.flash_color = _flash_color
		_canvas.windup_telegraph = _windup_telegraph
		_canvas.windup_is_taser = _windup_is_taser
		_canvas.super_armor = _super_armor
		_canvas.dog_red_eyes = _dog_red_eyes
		_canvas.dog_crouch = _dog_crouch
		_canvas.is_muscle_dog = _is_muscle_dog
		_canvas.fx_pulse = _fx_pulse
		_canvas.queue_redraw()
		if _redraw_interval > 0.0 and _viewport != null:
			_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
