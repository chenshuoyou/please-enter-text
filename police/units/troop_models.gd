class_name TroopModels
extends RefCounted

# 警察兵种第一批：代码搭建的低模 3D 道具与载具（平涂材质 + 黑色反向外壳描边）
# 风格与现有车辆、三渲二卡牌保持一致。


static func _make_toon_mat(color: Color, roughness: float = 0.72, metallic: float = 0.08, outline: bool = true) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	if outline:
		ProcTextures.apply_outline(mat)
	return mat


static func _make_glow_mat(color: Color, energy: float = 2.4) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.25
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	ProcTextures.apply_outline(mat, true)
	return mat


static func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = sz
	mi.mesh = box
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func _add_cyl(parent: Node3D, r_top: float, r_bot: float, h: float, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO, segs: int = 12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = r_top
	cyl.bottom_radius = r_bot
	cyl.height = h
	cyl.radial_segments = segs
	mi.mesh = cyl
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func build_moto_mesh(parent: Node3D, centered_y: bool = false) -> Dictionary:
	# 警用摩托车低模（车头朝 +Z，总长约 2.15m，宽约 0.86m，高约 1.05m）
	# centered_y=true 用于 Breakable 刚体（以包围盒中心为原点），false 用于摩托警脚底 y=0 挂载
	var root := Node3D.new()
	root.name = "PoliceMotoModel"
	if centered_y:
		root.position = Vector3(0.0, -0.525, 0.0)
	parent.add_child(root)

	var mat_white := _make_toon_mat(Color(0.95, 0.96, 0.98), 0.62, 0.05)
	var mat_blue := _make_toon_mat(Color(0.11, 0.24, 0.56), 0.65, 0.08)
	var mat_dark := _make_toon_mat(Color(0.15, 0.16, 0.20), 0.78, 0.18)
	var mat_tire := _make_toon_mat(Color(0.12, 0.12, 0.14), 0.88, 0.0)
	var mat_chrome := _make_toon_mat(Color(0.76, 0.80, 0.86), 0.35, 0.55)
	var mat_glass := StandardMaterial3D.new()
	mat_glass.albedo_color = Color(0.55, 0.82, 0.98, 0.72)
	mat_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_glass.roughness = 0.16
	var mat_headlight := _make_glow_mat(Palette.CAR_HEADLIGHT, 1.8)
	var mat_taillight := _make_glow_mat(Palette.CAR_TAILLIGHT, 1.4)
	var mat_red_siren := _make_glow_mat(Color(1.0, 0.18, 0.18), 2.8)
	var mat_blue_siren := _make_glow_mat(Color(0.18, 0.52, 1.0), 2.8)

	# 前后轮（沿 X 轴水平躺放的圆柱）
	_add_cyl(root, 0.32, 0.32, 0.19, Vector3(0.0, 0.32, 0.72), mat_tire, Vector3(0.0, 0.0, PI * 0.5), 14)
	_add_cyl(root, 0.17, 0.17, 0.21, Vector3(0.0, 0.32, 0.72), mat_chrome, Vector3(0.0, 0.0, PI * 0.5), 10)
	_add_cyl(root, 0.32, 0.32, 0.22, Vector3(0.0, 0.32, -0.72), mat_tire, Vector3(0.0, 0.0, PI * 0.5), 14)
	_add_cyl(root, 0.17, 0.17, 0.24, Vector3(0.0, 0.32, -0.72), mat_chrome, Vector3(0.0, 0.0, PI * 0.5), 10)

	# 主车架 + 银色引擎
	_add_box(root, Vector3(0.38, 0.32, 1.05), Vector3(0.0, 0.48, -0.02), mat_dark)
	_add_box(root, Vector3(0.46, 0.22, 0.52), Vector3(0.0, 0.42, 0.04), mat_chrome)
	# 双侧排气管
	_add_cyl(root, 0.048, 0.056, 0.85, Vector3(0.24, 0.30, -0.45), mat_chrome, Vector3(PI * 0.5 - 0.14, 0.0, 0.0), 8)
	_add_cyl(root, 0.048, 0.056, 0.85, Vector3(-0.24, 0.30, -0.45), mat_chrome, Vector3(PI * 0.5 - 0.14, 0.0, 0.0), 8)

	# 白蓝警用导流罩与油箱
	_add_box(root, Vector3(0.50, 0.36, 0.66), Vector3(0.0, 0.74, 0.32), mat_white)
	_add_box(root, Vector3(0.52, 0.12, 0.68), Vector3(0.0, 0.68, 0.32), mat_blue)
	# 后座 + 黑色坐垫 + 尾箱
	_add_box(root, Vector3(0.36, 0.14, 0.68), Vector3(0.0, 0.74, -0.24), mat_dark)
	_add_box(root, Vector3(0.48, 0.28, 0.44), Vector3(0.0, 0.78, -0.76), mat_white)
	_add_box(root, Vector3(0.50, 0.09, 0.46), Vector3(0.0, 0.78, -0.76), mat_blue)

	# 前叉、车把与透明挡风玻璃
	_add_cyl(root, 0.036, 0.036, 0.72, Vector3(0.14, 0.64, 0.62), mat_chrome, Vector3(-0.28, 0.0, 0.0), 8)
	_add_cyl(root, 0.036, 0.036, 0.72, Vector3(-0.14, 0.64, 0.62), mat_chrome, Vector3(-0.28, 0.0, 0.0), 8)
	_add_box(root, Vector3(0.76, 0.06, 0.07), Vector3(0.0, 0.98, 0.48), mat_dark)
	_add_box(root, Vector3(0.46, 0.32, 0.04), Vector3(0.0, 1.04, 0.62), mat_glass, Vector3(-0.34, 0.0, 0.0))

	# 大灯 + 尾灯 + 车头/车尾警灯
	_add_box(root, Vector3(0.24, 0.16, 0.08), Vector3(0.0, 0.80, 0.68), mat_headlight)
	_add_box(root, Vector3(0.24, 0.10, 0.07), Vector3(0.0, 0.78, -0.99), mat_taillight)
	_add_box(root, Vector3(0.14, 0.12, 0.12), Vector3(-0.18, 0.96, -0.84), mat_red_siren)
	_add_box(root, Vector3(0.14, 0.12, 0.12), Vector3(0.18, 0.96, -0.84), mat_blue_siren)

	return {
		"root": root,
		"headlight_mat": mat_headlight,
		"taillight_mat": mat_taillight,
		"siren_red_mat": mat_red_siren,
		"siren_blue_mat": mat_blue_siren,
	}


static func build_ram_prop(parent: Node3D) -> Node3D:
	# 破门锤特警双手抬着的重型撞门锤（沿 +Z 指向冲锋方向）
	var pivot := Node3D.new()
	pivot.name = "BatteringRamPivot"
	pivot.position = Vector3(0.0, 0.98, 0.0)
	parent.add_child(pivot)

	var mat_steel := _make_toon_mat(Color(0.22, 0.24, 0.28), 0.55, 0.35)
	var mat_orange := _make_toon_mat(Color(0.98, 0.45, 0.10), 0.55, 0.05)
	var mat_tip := _make_toon_mat(Color(0.14, 0.15, 0.18), 0.48, 0.45)

	# 粗大圆柱撞锤主体
	_add_cyl(pivot, 0.16, 0.16, 1.18, Vector3(0.22, 0.0, 0.38), mat_steel, Vector3(PI * 0.5, 0.0, 0.0), 12)
	# 前端加粗撞击头
	_add_cyl(pivot, 0.21, 0.19, 0.22, Vector3(0.22, 0.0, 0.96), mat_tip, Vector3(PI * 0.5, 0.0, 0.0), 12)
	# 醒目橙色警示条（呼应破门锤特警头盔橙条纹）
	_add_cyl(pivot, 0.172, 0.172, 0.20, Vector3(0.22, 0.0, 0.62), mat_orange, Vector3(PI * 0.5, 0.0, 0.0), 12)
	_add_cyl(pivot, 0.172, 0.172, 0.14, Vector3(0.22, 0.0, 0.14), mat_orange, Vector3(PI * 0.5, 0.0, 0.0), 12)
	# 顶部双把手
	_add_box(pivot, Vector3(0.06, 0.16, 0.26), Vector3(0.22, 0.18, 0.55), mat_tip)
	_add_box(pivot, Vector3(0.06, 0.16, 0.26), Vector3(0.22, 0.18, 0.08), mat_tip)
	return pivot


static func build_sniper_rifle_prop(parent: Node3D) -> Dictionary:
	# 狙击手长管狙击枪（橄榄绿迷彩枪身 + 长细枪管 + 高倍瞄准镜）
	var pivot := Node3D.new()
	pivot.name = "SniperRiflePivot"
	pivot.position = Vector3(0.0, 1.12, 0.0)
	parent.add_child(pivot)

	var mat_olive := _make_toon_mat(Color(0.28, 0.36, 0.22), 0.72, 0.05)
	var mat_metal := _make_toon_mat(Color(0.18, 0.19, 0.22), 0.45, 0.45)
	var mat_lens := _make_glow_mat(Color(1.0, 0.20, 0.20), 2.2)

	# 枪托与机匣
	_add_box(pivot, Vector3(0.11, 0.16, 0.92), Vector3(0.24, 0.0, 0.36), mat_olive)
	# 超长枪管 + 消焰器
	_add_cyl(pivot, 0.028, 0.032, 0.95, Vector3(0.24, 0.04, 1.18), mat_metal, Vector3(PI * 0.5, 0.0, 0.0), 8)
	_add_box(pivot, Vector3(0.08, 0.08, 0.16), Vector3(0.24, 0.04, 1.68), mat_metal)
	# 顶部狙击瞄准镜 + 红光物镜
	_add_cyl(pivot, 0.048, 0.042, 0.44, Vector3(0.24, 0.15, 0.52), mat_metal, Vector3(PI * 0.5, 0.0, 0.0), 10)
	_add_cyl(pivot, 0.038, 0.038, 0.03, Vector3(0.24, 0.15, 0.75), mat_lens, Vector3(PI * 0.5, 0.0, 0.0), 8)

	var muzzle := Node3D.new()
	muzzle.name = "SniperMuzzle"
	muzzle.position = Vector3(0.24, 0.04, 1.78)
	pivot.add_child(muzzle)

	return {"pivot": pivot, "muzzle": muzzle}


static func build_stretcher_mesh(parent: Node3D) -> Node3D:
	# 医疗兵担架（两根长金属杆 + 白色帆布 + 醒目红十字，沿 +Z 方向长 2.2m）
	var root := Node3D.new()
	root.name = "MedicStretcherVisual"
	parent.add_child(root)

	var mat_pole := _make_toon_mat(Color(0.75, 0.78, 0.82), 0.42, 0.45)
	var mat_grip := _make_toon_mat(Color(0.20, 0.22, 0.26), 0.75, 0.05)
	var mat_canvas := _make_toon_mat(Color(0.96, 0.96, 0.94), 0.82, 0.0)
	var mat_cross := _make_toon_mat(Color(0.90, 0.16, 0.18), 0.62, 0.0, false)

	# 左右主纵杆
	_add_cyl(root, 0.032, 0.032, 2.35, Vector3(-0.38, 0.0, 0.0), mat_pole, Vector3(PI * 0.5, 0.0, 0.0), 8)
	_add_cyl(root, 0.032, 0.032, 2.35, Vector3(0.38, 0.0, 0.0), mat_pole, Vector3(PI * 0.5, 0.0, 0.0), 8)
	# 前后 4 个黑色橡胶握把
	for sx: float in [-0.38, 0.38]:
		for sz: float in [-1.14, 1.14]:
			_add_cyl(root, 0.042, 0.042, 0.24, Vector3(sx, 0.0, sz), mat_grip, Vector3(PI * 0.5, 0.0, 0.0), 8)
	# 横撑杆
	_add_box(root, Vector3(0.76, 0.045, 0.06), Vector3(0.0, -0.02, -0.78), mat_pole)
	_add_box(root, Vector3(0.76, 0.045, 0.06), Vector3(0.0, -0.02, 0.78), mat_pole)
	# 白色帆布床面
	_add_box(root, Vector3(0.72, 0.05, 1.66), Vector3(0.0, 0.02, 0.0), mat_canvas)
	# 红十字标记（顶面凸起一点防 z-fighting）
	_add_box(root, Vector3(0.42, 0.018, 0.14), Vector3(0.0, 0.052, 0.0), mat_cross)
	_add_box(root, Vector3(0.14, 0.018, 0.42), Vector3(0.0, 0.052, 0.0), mat_cross)
	return root


static func build_defuse_progress_ring(parent: Node3D, height_y: float = 2.25) -> Dictionary:
	# 拆弹专家头顶进度圈（64x64 动态纹理环形进度条）
	var img := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var tex := ImageTexture.create_from_image(img)
	var sp := Sprite3D.new()
	sp.name = "DefuseProgressRing"
	sp.texture = tex
	sp.pixel_size = 0.0145
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.no_depth_test = true
	sp.shaded = false
	sp.render_priority = 28
	sp.position = Vector3(0.0, height_y, 0.0)
	sp.visible = false
	parent.add_child(sp)
	return {"sprite": sp, "img": img, "tex": tex}


static func update_defuse_progress_ring(ring_dict: Dictionary, progress: float) -> void:
	var img: Image = ring_dict.get("img") as Image
	var tex: ImageTexture = ring_dict.get("tex") as ImageTexture
	if img == null or tex == null:
		return
	var p: float = clampf(progress, 0.0, 1.0)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var cx: float = 31.5
	var cy: float = 31.5
	var r_outer: float = 27.0
	var r_inner: float = 16.5
	var bg_col := Color(0.10, 0.11, 0.14, 0.86)
	var border_col := Color(0.05, 0.05, 0.07, 1.0)
	var fill_col: Color = Color(0.20, 0.92, 0.98, 1.0).lerp(Color(0.35, 1.0, 0.42, 1.0), p)
	for py: int in range(64):
		var dy: float = float(py) - cy
		for px: int in range(64):
			var dx: float = float(px) - cx
			var dist: float = sqrt(dx * dx + dy * dy)
			if dist > r_outer + 2.5 or dist < r_inner - 2.5:
				continue
			if dist > r_outer or dist < r_inner:
				img.set_pixel(px, py, border_col)
				continue
			# 从正上方（-Y）顺时针计算角度 0..1
			var ang: float = atan2(dx, -dy)
			if ang < 0.0:
				ang += TAU
			var frac: float = ang / TAU
			img.set_pixel(px, py, fill_col if frac <= p else bg_col)
	tex.update(img)


static func build_scooter_mesh(parent: Node3D) -> Dictionary:
	# 罚单员骑的警用小电驴低模（比摩托小一圈，总长约 1.55m，宽约 0.68m，高约 0.92m，车头朝 +Z）
	var root := Node3D.new()
	root.name = "TicketScooterModel"
	parent.add_child(root)

	var mat_white := _make_toon_mat(Color(0.95, 0.96, 0.98), 0.60, 0.05)
	var mat_blue := _make_toon_mat(Color(0.16, 0.44, 0.86), 0.62, 0.06)
	var mat_neon := _make_toon_mat(Color(0.76, 0.96, 0.20), 0.55, 0.04) # 呼应交警黄绿反光条
	var mat_dark := _make_toon_mat(Color(0.16, 0.17, 0.21), 0.80, 0.15)
	var mat_tire := _make_toon_mat(Color(0.12, 0.12, 0.14), 0.88, 0.0)
	var mat_chrome := _make_toon_mat(Color(0.76, 0.80, 0.85), 0.38, 0.48)
	var mat_headlight := _make_glow_mat(Palette.CAR_HEADLIGHT, 1.8)
	var mat_taillight := _make_glow_mat(Palette.CAR_TAILLIGHT, 1.4)
	var mat_beacon := _make_glow_mat(Color(0.20, 0.60, 1.0), 2.5)

	# 小尺寸前后轮（r=0.22）
	_add_cyl(root, 0.22, 0.22, 0.14, Vector3(0.0, 0.22, 0.52), mat_tire, Vector3(0.0, 0.0, PI * 0.5), 12)
	_add_cyl(root, 0.11, 0.11, 0.16, Vector3(0.0, 0.22, 0.52), mat_chrome, Vector3(0.0, 0.0, PI * 0.5), 10)
	_add_cyl(root, 0.22, 0.22, 0.15, Vector3(0.0, 0.22, -0.50), mat_tire, Vector3(0.0, 0.0, PI * 0.5), 12)
	_add_cyl(root, 0.11, 0.11, 0.17, Vector3(0.0, 0.22, -0.50), mat_chrome, Vector3(0.0, 0.0, PI * 0.5), 10)

	# 踏板底盘 + 电池箱
	_add_box(root, Vector3(0.42, 0.12, 0.84), Vector3(0.0, 0.28, 0.0), mat_dark)
	# 前护板 + 蓝白车壳 + 反光条
	_add_box(root, Vector3(0.42, 0.52, 0.24), Vector3(0.0, 0.58, 0.44), mat_white, Vector3(-0.18, 0.0, 0.0))
	_add_box(root, Vector3(0.44, 0.11, 0.25), Vector3(0.0, 0.54, 0.45), mat_blue, Vector3(-0.18, 0.0, 0.0))
	_add_box(root, Vector3(0.45, 0.055, 0.26), Vector3(0.0, 0.65, 0.43), mat_neon, Vector3(-0.18, 0.0, 0.0))
	# 前菜篮（放罚单本）
	_add_box(root, Vector3(0.32, 0.20, 0.22), Vector3(0.0, 0.72, 0.62), mat_dark)
	_add_box(root, Vector3(0.24, 0.06, 0.16), Vector3(0.0, 0.80, 0.62), mat_neon)
	# 车把 + 大灯
	_add_box(root, Vector3(0.62, 0.05, 0.06), Vector3(0.0, 0.86, 0.36), mat_dark)
	_add_box(root, Vector3(0.18, 0.12, 0.08), Vector3(0.0, 0.84, 0.46), mat_headlight)
	# 坐垫 + 后车壳 + 尾箱小警灯
	_add_box(root, Vector3(0.34, 0.13, 0.50), Vector3(0.0, 0.62, -0.20), mat_dark)
	_add_box(root, Vector3(0.40, 0.26, 0.48), Vector3(0.0, 0.46, -0.32), mat_white)
	_add_box(root, Vector3(0.42, 0.08, 0.50), Vector3(0.0, 0.48, -0.32), mat_blue)
	_add_box(root, Vector3(0.32, 0.24, 0.30), Vector3(0.0, 0.74, -0.58), mat_white)
	_add_box(root, Vector3(0.34, 0.05, 0.32), Vector3(0.0, 0.76, -0.58), mat_neon)
	_add_box(root, Vector3(0.14, 0.08, 0.06), Vector3(0.0, 0.54, -0.58), mat_taillight)
	_add_cyl(root, 0.055, 0.065, 0.12, Vector3(0.0, 0.92, -0.58), mat_beacon, Vector3.ZERO, 10)

	return {
		"root": root,
		"beacon_mat": mat_beacon,
	}


static func build_tear_gas_canister_mesh(parent: Node3D) -> Node3D:
	# 催泪弹手雷低模（军绿罐体 + 荧光黄毒气条 + 顶部银色拉环）
	var root := Node3D.new()
	root.name = "TearGasCanister"
	parent.add_child(root)

	var mat_olive := _make_toon_mat(Color(0.24, 0.38, 0.20), 0.70, 0.12)
	var mat_stripe := _make_toon_mat(Color(0.84, 0.95, 0.26), 0.50, 0.0)
	var mat_cap := _make_toon_mat(Color(0.72, 0.76, 0.80), 0.40, 0.45)

	_add_cyl(root, 0.10, 0.10, 0.30, Vector3.ZERO, mat_olive, Vector3.ZERO, 10)
	_add_cyl(root, 0.106, 0.106, 0.07, Vector3(0.0, 0.02, 0.0), mat_stripe, Vector3.ZERO, 10)
	_add_cyl(root, 0.06, 0.075, 0.07, Vector3(0.0, 0.18, 0.0), mat_cap, Vector3.ZERO, 10)
	return root


static func build_drone_mesh(parent: Node3D) -> Dictionary:
	# 自爆四旋翼无人机低模（宽约 0.88m，深灰机身 + 4 条 X 机臂 + 4 片旋转桨叶 + 底部红灯爆弹）
	var root := Node3D.new()
	root.name = "SuicideDroneModel"
	parent.add_child(root)

	var mat_body := _make_toon_mat(Color(0.18, 0.20, 0.25), 0.58, 0.30)
	var mat_accent := _make_toon_mat(Color(0.20, 0.46, 0.88), 0.60, 0.10)
	var mat_rotor := _make_toon_mat(Color(0.86, 0.90, 0.95), 0.45, 0.20, false)
	var mat_led := _make_glow_mat(Color(1.0, 0.18, 0.14), 3.2)

	# 中央机身与警徽蓝顶盖
	_add_box(root, Vector3(0.32, 0.14, 0.36), Vector3.ZERO, mat_body)
	_add_box(root, Vector3(0.26, 0.06, 0.28), Vector3(0.0, 0.09, 0.0), mat_accent)
	# 底部炸药包与红色闪烁 LED
	_add_cyl(root, 0.11, 0.09, 0.14, Vector3(0.0, -0.11, 0.0), mat_body, Vector3.ZERO, 10)
	_add_cyl(root, 0.075, 0.075, 0.06, Vector3(0.0, -0.18, 0.0), mat_led, Vector3.ZERO, 10)
	# 前置摄像头红眼
	_add_box(root, Vector3(0.12, 0.07, 0.06), Vector3(0.0, 0.0, 0.19), mat_led)

	# 4 条 X 形机臂 + 电机 + 可旋转桨叶
	var rotors: Array[Node3D] = []
	var arm_offsets: Array[Vector3] = [
		Vector3(0.32, 0.02, 0.32),
		Vector3(-0.32, 0.02, 0.32),
		Vector3(0.32, 0.02, -0.32),
		Vector3(-0.32, 0.02, -0.32),
	]
	for i: int in range(arm_offsets.size()):
		var tip: Vector3 = arm_offsets[i]
		var arm_ang: float = atan2(tip.x, tip.z)
		_add_box(root, Vector3(0.055, 0.04, 0.44), tip * 0.52, mat_body, Vector3(0.0, arm_ang, 0.0))
		_add_cyl(root, 0.055, 0.055, 0.09, tip, mat_body, Vector3.ZERO, 8)
		var rotor_pivot := Node3D.new()
		rotor_pivot.name = "Rotor_%d" % i
		rotor_pivot.position = tip + Vector3(0.0, 0.065, 0.0)
		root.add_child(rotor_pivot)
		_add_box(rotor_pivot, Vector3(0.36, 0.014, 0.045), Vector3.ZERO, mat_rotor)
		_add_box(rotor_pivot, Vector3(0.045, 0.014, 0.36), Vector3.ZERO, mat_rotor)
		rotors.append(rotor_pivot)

	return {
		"root": root,
		"rotors": rotors,
		"led_mat": mat_led,
	}


static func build_water_cannon_truck_mesh(parent: Node3D) -> Dictionary:
	# 高压水枪车低模（重型警用防暴水炮卡车，车头朝 +Z，总长约 5.2m，宽约 2.3m，高约 2.8m）
	var root := Node3D.new()
	root.name = "WaterCannonTruckModel"
	parent.add_child(root)

	var mat_white := _make_toon_mat(Color(0.93, 0.95, 0.98), 0.58, 0.06)
	var mat_blue := _make_toon_mat(Color(0.11, 0.32, 0.72), 0.56, 0.10)
	var mat_cyan := _make_toon_mat(Color(0.24, 0.72, 0.96), 0.48, 0.08)
	var mat_dark := _make_toon_mat(Color(0.17, 0.19, 0.23), 0.75, 0.22)
	var mat_tire := _make_toon_mat(Color(0.11, 0.11, 0.13), 0.90, 0.0)
	var mat_chrome := _make_toon_mat(Color(0.75, 0.80, 0.86), 0.32, 0.55)
	var mat_glass := StandardMaterial3D.new()
	mat_glass.albedo_color = Color(0.45, 0.76, 0.95, 0.78)
	mat_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_glass.roughness = 0.15
	var mat_headlight := _make_glow_mat(Palette.CAR_HEADLIGHT, 2.0)
	var mat_red_siren := _make_glow_mat(Color(1.0, 0.16, 0.16), 3.0)
	var mat_blue_siren := _make_glow_mat(Color(0.18, 0.54, 1.0), 3.0)

	# 6 个重型车轮（前 2 + 后双轴 4）
	for wz: float in [1.62, -0.78, -1.78]:
		for wx: float in [-1.06, 1.06]:
			_add_cyl(root, 0.46, 0.46, 0.32, Vector3(wx, 0.46, wz), mat_tire, Vector3(0.0, 0.0, PI * 0.5), 14)
			_add_cyl(root, 0.24, 0.24, 0.35, Vector3(wx, 0.46, wz), mat_chrome, Vector3(0.0, 0.0, PI * 0.5), 10)

	# 重型底盘与防撞推铲前杠
	_add_box(root, Vector3(2.12, 0.46, 4.95), Vector3(0.0, 0.68, 0.0), mat_dark)
	_add_box(root, Vector3(2.28, 0.56, 0.34), Vector3(0.0, 0.66, 2.58), mat_dark)
	_add_box(root, Vector3(2.30, 0.12, 0.36), Vector3(0.0, 0.80, 2.60), mat_cyan)

	# 前驾驶室（带防暴斜面前挡与大灯）
	_add_box(root, Vector3(2.14, 1.32, 1.65), Vector3(0.0, 1.56, 1.58), mat_white)
	_add_box(root, Vector3(2.18, 0.32, 1.68), Vector3(0.0, 1.28, 1.58), mat_blue)
	_add_box(root, Vector3(1.88, 0.52, 0.10), Vector3(0.0, 1.76, 2.38), mat_glass, Vector3(-0.14, 0.0, 0.0))
	_add_box(root, Vector3(0.32, 0.18, 0.10), Vector3(-0.74, 1.12, 2.42), mat_headlight)
	_add_box(root, Vector3(0.32, 0.18, 0.10), Vector3(0.74, 1.12, 2.42), mat_headlight)

	# 车顶红蓝警灯条
	_add_box(root, Vector3(0.46, 0.16, 0.22), Vector3(-0.42, 2.30, 1.76), mat_red_siren)
	_add_box(root, Vector3(0.46, 0.16, 0.22), Vector3(0.42, 2.30, 1.76), mat_blue_siren)

	# 后部巨型蓝白水罐车厢
	_add_box(root, Vector3(2.16, 1.38, 3.05), Vector3(0.0, 1.60, -0.82), mat_blue)
	_add_box(root, Vector3(2.20, 0.38, 3.08), Vector3(0.0, 1.60, -0.82), mat_white)
	_add_box(root, Vector3(2.22, 0.14, 3.10), Vector3(0.0, 1.60, -0.82), mat_cyan)
	_add_cyl(root, 0.86, 0.86, 2.86, Vector3(0.0, 1.88, -0.82), mat_white, Vector3(PI * 0.5, 0.0, 0.0), 14)

	# 顶部可旋转高压水炮炮塔
	var turret_pivot := Node3D.new()
	turret_pivot.name = "WaterCannonTurret"
	turret_pivot.position = Vector3(0.0, 2.48, 0.85)
	root.add_child(turret_pivot)

	_add_cyl(turret_pivot, 0.42, 0.48, 0.34, Vector3(0.0, 0.10, 0.0), mat_dark, Vector3.ZERO, 12)
	_add_box(turret_pivot, Vector3(0.52, 0.36, 0.62), Vector3(0.0, 0.36, 0.04), mat_blue)
	_add_cyl(turret_pivot, 0.13, 0.16, 1.48, Vector3(0.0, 0.40, 0.86), mat_chrome, Vector3(PI * 0.5, 0.0, 0.0), 12)
	_add_cyl(turret_pivot, 0.18, 0.15, 0.22, Vector3(0.0, 0.40, 1.60), mat_cyan, Vector3(PI * 0.5, 0.0, 0.0), 12)

	var muzzle := Node3D.new()
	muzzle.name = "WaterCannonMuzzle"
	muzzle.position = Vector3(0.0, 0.40, 1.72)
	turret_pivot.add_child(muzzle)

	return {
		"root": root,
		"turret_pivot": turret_pivot,
		"muzzle": muzzle,
		"siren_red_mat": mat_red_siren,
		"siren_blue_mat": mat_blue_siren,
	}
