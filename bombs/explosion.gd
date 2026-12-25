class_name ExplosionSystem
extends RefCounted

# 统一爆炸结算器（炸弹、煤气罐、炸药箱、汽车大爆炸共用）：
# - 视觉：0.12s 高亮 OmniLight3D、火球爆发、贴地冲击波环、2.5~3s 上升黑烟柱、地面焦黑 Decal
# - 音效 + 顿帧 + 大震屏 + 巨大动静（RunState.emit_noise）
# - 半径衰减伤害：家具强力击飞碎裂 / 石膏墙全碎 / 砖墙 2m 内碎外圈掉半血 / 卷帘门深凹 / 警察击飞眩晕 2s / 玩家炸弹跳与分档自伤 / 连锁引爆（0.1~0.2s 延迟）
# - 注：本类不直接引用 Breakable/WallPanel 的 class_name，避免脚本循环依赖


static func detonate(
	tree: SceneTree,
	origin: Vector3,
	radius: float,
	is_car_blast: bool = false,
	source_node: Node = null,
	no_self_damage: bool = false,
	allow_bomb_jump: bool = true,
	damage_mult: float = 1.0
) -> void:
	if tree == null or tree.root == null:
		return

	var dmg_scale: float = maxf(damage_mult, 0.25)

	var tuning: Node = tree.root.get_node_or_null(NodePath("Tuning"))
	var fx: Node = tree.root.get_node_or_null(NodePath("FX"))
	var sfx: Node = tree.root.get_node_or_null(NodePath("SFX"))
	var run_state: Node = tree.root.get_node_or_null(NodePath("RunState"))
	var build: Node = run_state.get(&"build") as Node if run_state != null else null

	var eff_radius: float = maxf(radius, 0.5)
	var chain_min: float = float(tuning.get(&"BOMB_CHAIN_DELAY_MIN")) if tuning != null else 0.10
	var chain_max: float = float(tuning.get(&"BOMB_CHAIN_DELAY_MAX")) if tuning != null else 0.20
	var furn_dmg_max: float = float(tuning.get(&"BOMB_FURNITURE_DAMAGE_MAX")) if tuning != null else 12.0
	var furn_dmg_min: float = float(tuning.get(&"BOMB_FURNITURE_DAMAGE_MIN")) if tuning != null else 4.0
	var car_dmg_max: float = float(tuning.get(&"BOMB_CAR_DAMAGE_MAX")) if tuning != null else 14.0
	var car_dmg_min: float = float(tuning.get(&"BOMB_CAR_DAMAGE_MIN")) if tuning != null else 6.0
	var shutter_dmg_max: float = float(tuning.get(&"BOMB_SHUTTER_DAMAGE_MAX")) if tuning != null else 3.0
	var shutter_dmg_min: float = float(tuning.get(&"BOMB_SHUTTER_DAMAGE_MIN")) if tuning != null else 2.0
	var shutter_dent_mult: float = float(tuning.get(&"BOMB_SHUTTER_DENT_MULT")) if tuning != null else 2.2
	var imp_max: float = float(tuning.get(&"BOMB_FURNITURE_IMPULSE_MAX")) if tuning != null else 3.8
	var imp_min: float = float(tuning.get(&"BOMB_FURNITURE_IMPULSE_MIN")) if tuning != null else 1.6
	var brick_core: float = (
		float(tuning.get(&"CAR_EXPLODE_BRICK_BREAK_RADIUS")) if is_car_blast else float(tuning.get(&"BOMB_BRICK_BREAK_RADIUS"))
	) if tuning != null else (2.8 if is_car_blast else 2.0)

	# 1. 视听表现、顿帧、震屏与巨大动静
	if fx != null:
		fx.call("spawn_explosion_vfx", origin, eff_radius, is_car_blast)
		var hs_dur: float = (
			float(tuning.get(&"HITSTOP_CAR_EXPLODE_DURATION")) if is_car_blast else float(tuning.get(&"HITSTOP_BOMB_DURATION"))
		) if tuning != null else (0.09 if is_car_blast else 0.06)
		var trauma_val: float = (
			float(tuning.get(&"SHAKE_TRAUMA_CAR_EXPLODE")) if is_car_blast else float(tuning.get(&"SHAKE_TRAUMA_BOMB"))
		) if tuning != null else (1.0 if is_car_blast else 0.78)
		fx.call("trigger_hitstop", hs_dur)
		fx.call("add_trauma", trauma_val)
		if is_car_blast and not bool(fx.call("is_slowmo_active")):
			fx.call("trigger_slowmo")

	if sfx != null:
		sfx.call("play", "car_explode" if is_car_blast else "bomb_explode", 1.8 if is_car_blast else 0.6)

	if run_state != null:
		var noise_val: float = (
			float(tuning.get(&"CAR_EXPLODE_NOISE")) if is_car_blast else float(tuning.get(&"BOMB_EXPLODE_NOISE"))
		) if tuning != null else (180.0 if is_car_blast else 120.0)
		run_state.call("emit_noise", noise_val, origin)

	# 2. 家具、车辆与可爆物（先拍快照防止迭代时释放；标记爆炸伤害上下文供爆破分红道具判定）
	var prev_exp_flag: bool = bool(build.get(&"in_explosion_damage")) if build != null else false
	if build != null:
		build.set(&"in_explosion_damage", true)
	var breakables_snap: Array = tree.get_nodes_in_group(&"breakables").duplicate()
	var origin_mid := Vector3(origin.x, origin.y + 0.55, origin.z)
	for node_v: Variant in breakables_snap:
		if not (node_v is Node3D) or not is_instance_valid(node_v) or node_v == source_node:
			continue
		var b_node: Node3D = node_v as Node3D
		if not b_node.has_method("is_broken") or bool(b_node.call("is_broken")):
			continue
		var closest: Vector3 = b_node.call("get_closest_point_to", origin_mid) as Vector3
		var dist_xz: float = Vector2(closest.x - origin.x, closest.z - origin.z).length()
		if dist_xz > eff_radius or absf(closest.y - origin.y) > eff_radius * 1.25:
			continue

		var falloff: float = clampf(1.0 - dist_xz / eff_radius, 0.0, 1.0)
		var out_dir := Vector3(b_node.global_position.x - origin.x, 0.0, b_node.global_position.z - origin.z)
		if out_dir.length_squared() < 0.0004:
			out_dir = Vector3(closest.x - origin.x, 0.0, closest.z - origin.z)
		out_dir = out_dir.normalized() if out_dir.length_squared() > 0.0004 else Vector3.RIGHT

		var b_mat_type: int = int(b_node.get(&"mat_type"))
		# 煤气罐、炸药箱与加油机：0.1~0.2s 连锁引爆
		if b_mat_type == BreakableMaterials.Type.GAS_CANISTER or b_mat_type == BreakableMaterials.Type.DYNAMITE_CRATE or b_mat_type == BreakableMaterials.Type.FUEL_PUMP:
			b_node.call("trigger_chain_explosion", randf_range(chain_min, chain_max), out_dir)
			continue

		# 汽车、警车、警用摩托与新闻采访车：如果已在燃烧或被另一辆车炸到，0.1~0.2s 连锁起爆；否则按爆炸大伤打掉血（归零后冒烟着火 2s）
		if b_mat_type == BreakableMaterials.Type.CAR or b_mat_type == BreakableMaterials.Type.POLICE_CAR or b_mat_type == BreakableMaterials.Type.NEWS_VAN or b_mat_type == BreakableMaterials.Type.MOTO:
			if b_node.has_meta("roadblock_controller"):
				var rb_e: Variant = b_node.get_meta("roadblock_controller")
				if is_instance_valid(rb_e) and rb_e.has_method("trigger_flip"):
					rb_e.call("trigger_flip", out_dir)
			var burning: bool = b_node.has_method("is_car_burning") and bool(b_node.call("is_car_burning"))
			if burning or is_car_blast:
				b_node.call("trigger_chain_explosion", randf_range(chain_min, chain_max), out_dir)
			else:
				var c_dmg: int = maxi(4, int(roundf(lerpf(car_dmg_min, car_dmg_max, falloff))))
				b_node.call("take_hit", c_dmg, out_dir, closest, false, lerpf(1.4, 2.8, falloff), true)
			continue

		# 普通家具：高额衰减伤害 + 强力击飞
		var mult_car: float = (1.35 if is_car_blast else 1.0) * dmg_scale
		var dmg: int = maxi(2, int(roundf(lerpf(furn_dmg_min, furn_dmg_max, falloff) * mult_car)))
		var imp_mult: float = lerpf(imp_min, imp_max, falloff) * (1.28 if is_car_blast else 1.0) * sqrt(dmg_scale)
		b_node.call("take_hit", dmg, out_dir, closest, false, imp_mult, true)

	# 3. 墙板：石膏墙半径内全碎；砖墙中心 2m 内碎，外圈掉一半血；卷帘门深凹
	var walls_snap: Array = tree.get_nodes_in_group(&"wall_panels").duplicate()
	var origin_wall := Vector3(origin.x, origin.y + 0.85, origin.z)
	for w_var: Variant in walls_snap:
		if not (w_var is Node3D) or not is_instance_valid(w_var):
			continue
		var wp: Node3D = w_var as Node3D
		if not wp.has_method("is_broken") or bool(wp.call("is_broken")):
			continue
		var closest_w: Vector3 = wp.call("get_closest_point_to", origin_wall) as Vector3
		var dist_w: float = Vector2(closest_w.x - origin.x, closest_w.z - origin.z).length()
		if dist_w > eff_radius:
			continue

		var w_center: Vector3 = wp.call("get_world_center") as Vector3
		var out_w := Vector3(w_center.x - origin.x, 0.0, w_center.z - origin.z)
		out_w = out_w.normalized() if out_w.length_squared() > 0.0004 else Vector3.RIGHT

		var w_mat_type: int = int(wp.get(&"mat_type"))
		var w_max_hp: int = int(wp.get(&"max_hp"))
		if w_mat_type == BreakableMaterials.Type.WALL_PLASTER:
			wp.call("take_hit", w_max_hp, out_w, closest_w, false, true, true)
		elif w_mat_type == BreakableMaterials.Type.WALL_BRICK:
			if dist_w <= brick_core:
				var brick_core_dmg: int = maxi(1, int(roundf(float(w_max_hp) * dmg_scale)))
				wp.call("take_hit", brick_core_dmg, out_w, closest_w, false, true, true)
			else:
				var half_dmg: int = maxi(1, int(ceilf(float(w_max_hp) * 0.5 * dmg_scale)))
				wp.call("take_hit", half_dmg, out_w, closest_w, false, true, true)
		elif w_mat_type == BreakableMaterials.Type.WALL_CONCRETE:
			# 混凝土墙/柱最怕炸弹：中心造成重伤（贴脸或汽车大爆直接破），外圈削掉约一半血
			var conc_dmg: int
			if dist_w <= 1.55 or (is_car_blast and dist_w <= brick_core):
				conc_dmg = maxi(1, int(roundf(float(w_max_hp) * dmg_scale)))
			elif dist_w <= brick_core:
				conc_dmg = maxi(6, int(ceilf(float(w_max_hp) * 0.65 * dmg_scale)))
			else:
				conc_dmg = maxi(4, int(ceilf(float(w_max_hp) * 0.42 * dmg_scale)))
			wp.call("take_hit", conc_dmg, out_w, closest_w, false, true, true)
		elif w_mat_type == BreakableMaterials.Type.WALL_METAL:
			var falloff_w: float = clampf(1.0 - dist_w / eff_radius, 0.0, 1.0)
			var s_dmg: int = maxi(1, int(roundf(lerpf(shutter_dmg_min, shutter_dmg_max, falloff_w) * dmg_scale)))
			if is_car_blast:
				s_dmg += 2
			var broke_shutter: bool = bool(wp.call("take_hit", s_dmg, out_w, closest_w, false, true, true))
			if not broke_shutter and is_instance_valid(wp) and wp.has_method("dent_from_explosion"):
				wp.call("dent_from_explosion", closest_w, out_w, shutter_dent_mult * (1.25 if is_car_blast else 1.0))

	# 3.5 新闻大屏与施工工人受爆炸波及
	for ns_v: Variant in tree.get_nodes_in_group(&"news_screens").duplicate():
		if not (ns_v is Node3D) or not is_instance_valid(ns_v):
			continue
		var ns3d: Node3D = ns_v as Node3D
		if ns3d.has_method("is_broken") and bool(ns3d.call("is_broken")):
			continue
		var d_ns: float = Vector2(ns3d.global_position.x - origin.x, ns3d.global_position.z - origin.z).length()
		if d_ns <= eff_radius + 1.4 and ns3d.has_method("take_hit"):
			var out_ns := Vector3(ns3d.global_position.x - origin.x, 0.0, ns3d.global_position.z - origin.z)
			out_ns = out_ns.normalized() if out_ns.length_squared() > 0.001 else Vector3.RIGHT
			ns3d.call("take_hit", 4, out_ns, ns3d.global_position)

	for grp_civ_e: StringName in [&"construction_workers", &"reporters"]:
		for wk_v: Variant in tree.get_nodes_in_group(grp_civ_e).duplicate():
			if not (wk_v is Node3D) or not is_instance_valid(wk_v):
				continue
			var wk3d: Node3D = wk_v as Node3D
			var d_wk: float = Vector2(wk3d.global_position.x - origin.x, wk3d.global_position.z - origin.z).length()
			if d_wk <= eff_radius + 0.8:
				var out_wk := Vector3(wk3d.global_position.x - origin.x, 0.0, wk3d.global_position.z - origin.z)
				out_wk = out_wk.normalized() if out_wk.length_squared() > 0.001 else Vector3.RIGHT
				if wk3d.has_method("take_explosion_hit"):
					wk3d.call("take_explosion_hit", origin, eff_radius, is_car_blast)
				elif wk3d.has_method("take_player_hit"):
					wk3d.call("take_player_hit", out_wk, origin, 4)

	if build != null:
		build.set(&"in_explosion_damage", prev_exp_flag)

	# 4. 警察：击飞上天 + 眩晕 2 秒（火箭弹按等级附带额外爆炸伤害）
	var src_is_proj: bool = source_node != null and is_instance_valid(source_node) and source_node.is_in_group(&"projectiles")
	var src_is_rocket: bool = source_node != null and is_instance_valid(source_node) and source_node.is_in_group(&"player_rockets")
	var src_is_bomb: bool = (source_node != null and is_instance_valid(source_node) and source_node.is_in_group(&"bombs")) or src_is_rocket
	var src_is_prop: bool = source_node != null and is_instance_valid(source_node) and source_node.is_in_group(&"breakables")

	var rocket_bonus_dmg: int = 0
	if src_is_rocket:
		var r_lv: int = maxi(1, int(source_node.get(&"weapon_level")))
		var per_lv: int = int(tuning.get(&"WEAPON_ROCKET_POLICE_DMG_PER_LEVEL")) if tuning != null else 3
		rocket_bonus_dmg = maxi(0, r_lv - 1) * per_lv
		if bool(source_node.get(&"is_firework_child")):
			rocket_bonus_dmg = int(roundf(float(rocket_bonus_dmg) * 0.5))

	var police_snap: Array = tree.get_nodes_in_group(&"police").duplicate()
	var extra_scale_bonus: int = 0
	if not is_equal_approx(dmg_scale, 1.0):
		var base_pol_ref: float = float(tuning.get(&"BOMB_POLICE_DAMAGE_MAX")) if tuning != null else 10.0
		extra_scale_bonus = int(roundf(base_pol_ref * (dmg_scale - 1.0)))
	for p_var: Variant in police_snap:
		if not (p_var is Node3D) or not is_instance_valid(p_var):
			continue
		var cop_3d: Node3D = p_var as Node3D
		var dist_p: float = Vector2(cop_3d.global_position.x - origin.x, cop_3d.global_position.z - origin.z).length()
		if dist_p <= eff_radius and cop_3d.has_method("take_explosion_hit"):
			cop_3d.call("take_explosion_hit", origin, eff_radius, is_car_blast, maxi(0, rocket_bonus_dmg + extra_scale_bonus))
			if fx != null:
				fx.call("notify_police_blasted", cop_3d, origin)

	# 4.1 医疗兵担架独立受击盒受爆炸波及
	for st_v: Variant in tree.get_nodes_in_group(&"stretcher_hitboxes").duplicate():
		if not is_instance_valid(st_v) or not (st_v is Node3D):
			continue
		var st3d: Node3D = st_v as Node3D
		if Vector2(st3d.global_position.x - origin.x, st3d.global_position.z - origin.z).length() <= eff_radius + 0.8:
			var sq_v: Variant = st3d.get_meta("medic_squad", null)
			if is_instance_valid(sq_v) and sq_v.has_method("take_stretcher_hit"):
				var out_st := Vector3(st3d.global_position.x - origin.x, 0.0, st3d.global_position.z - origin.z).normalized()
				sq_v.call("take_stretcher_hit", out_st, 2)

	# 4.2 自爆无人机群（受爆炸波及坠毁小爆）与高压水枪车（受爆炸重伤）
	for dr_v: Variant in tree.get_nodes_in_group(&"suicide_drones").duplicate():
		if not is_instance_valid(dr_v) or not (dr_v is Node3D):
			continue
		var dr3d: Node3D = dr_v as Node3D
		if Vector2(dr3d.global_position.x - origin.x, dr3d.global_position.z - origin.z).length() <= eff_radius + 0.8:
			if dr3d.has_method("crash_destroy"):
				dr3d.call("crash_destroy")
	for wt_v: Variant in tree.get_nodes_in_group(&"water_trucks").duplicate():
		if not is_instance_valid(wt_v) or not (wt_v is Node3D):
			continue
		var wt3d: Node3D = wt_v as Node3D
		if Vector2(wt3d.global_position.x - origin.x, wt3d.global_position.z - origin.z).length() <= eff_radius + 2.0:
			if wt3d.has_method("take_player_damage"):
				var wt_exp_dmg: int = 16 if is_car_blast else 10
				wt3d.call("take_player_damage", wt_exp_dmg, wt3d.global_position + Vector3(0.0, 1.2, 0.0), "explosion")

	# 4.5 装甲车（坦克）：吃炸弹/火箭弹（-25）或汽车/煤气罐爆炸（-40）
	if not src_is_proj:
		var tank_dmg: int = 0
		var tank_src_label: String = ""
		if is_car_blast and (source_node == null or not source_node.is_in_group(&"tanks")):
			tank_dmg = int(tuning.get(&"TANK_CAR_GAS_DAMAGE")) if tuning != null else 40
			tank_src_label = "汽车爆炸"
		elif src_is_prop:
			tank_dmg = int(tuning.get(&"TANK_CAR_GAS_DAMAGE")) if tuning != null else 40
			tank_src_label = "油泵/煤气爆炸"
		elif src_is_rocket:
			tank_dmg = int(tuning.get(&"TANK_BOMB_DAMAGE")) if tuning != null else 25
			tank_src_label = "火箭弹"
		elif src_is_bomb:
			tank_dmg = int(tuning.get(&"TANK_BOMB_DAMAGE")) if tuning != null else 25
			tank_src_label = "炸弹"
		if tank_dmg > 0:
			var tanks_snap: Array = tree.get_nodes_in_group(&"tanks").duplicate()
			for t_var: Variant in tanks_snap:
				if not (t_var is Node3D) or not is_instance_valid(t_var) or t_var == source_node:
					continue
				var t3d: Node3D = t_var as Node3D
				if t3d.has_method("is_destroyed") and bool(t3d.call("is_destroyed")):
					continue
				var dist_t: float = Vector2(t3d.global_position.x - origin.x, t3d.global_position.z - origin.z).length()
				if dist_t <= eff_radius + 1.95 and t3d.has_method("take_heavy_damage"):
					t3d.call("take_heavy_damage", tank_dmg, tank_src_label, origin)

		# 4.55 警用机甲 Boss 与空投钢索：吃炸弹/火箭弹或汽车/煤气罐爆炸
		var mech_dmg: int = 0
		var mech_src_label: String = ""
		if is_car_blast and (source_node == null or not source_node.is_in_group(&"police_mechs")):
			mech_dmg = int(tuning.get(&"MECH_CAR_GAS_DAMAGE")) if tuning != null else 75
			mech_src_label = "汽车爆炸"
		elif src_is_prop:
			mech_dmg = int(tuning.get(&"MECH_CAR_GAS_DAMAGE")) if tuning != null else 75
			mech_src_label = "油泵/煤气爆炸"
		elif src_is_rocket:
			mech_dmg = (int(tuning.get(&"MECH_BOMB_DAMAGE")) if tuning != null else 48) + rocket_bonus_dmg
			mech_src_label = "火箭弹"
		elif src_is_bomb:
			mech_dmg = int(tuning.get(&"MECH_BOMB_DAMAGE")) if tuning != null else 48
			mech_src_label = "炸弹"
		if mech_dmg > 0:
			var mech_r: float = float(tuning.get(&"MECH_BODY_RADIUS")) if tuning != null else 1.85
			for mc_var: Variant in tree.get_nodes_in_group(&"police_mechs").duplicate():
				if not (mc_var is Node3D) or not is_instance_valid(mc_var) or mc_var == source_node:
					continue
				var mc3d: Node3D = mc_var as Node3D
				if mc3d.has_method("is_defeated") and bool(mc3d.call("is_defeated")):
					continue
				var dist_mc: float = Vector2(mc3d.global_position.x - origin.x, mc3d.global_position.z - origin.z).length()
				if dist_mc <= eff_radius + mech_r and mc3d.has_method("take_heavy_damage"):
					mc3d.call("take_heavy_damage", mech_dmg, mech_src_label, origin)

			var cable_r: float = float(tuning.get(&"MECH_DROP_CABLE_HIT_RADIUS")) if tuning != null else 2.8
			for cb_var: Variant in tree.get_nodes_in_group(&"mech_cables").duplicate():
				if not (cb_var is Node3D) or not is_instance_valid(cb_var):
					continue
				var cb3d: Node3D = cb_var as Node3D
				var dist_cb: float = Vector2(cb3d.global_position.x - origin.x, cb3d.global_position.z - origin.z).length()
				if dist_cb <= eff_radius + cable_r and cb3d.has_method("cut_by_player"):
					cb3d.call("cut_by_player", origin, mech_src_label)
					break

	# 4.7 各种 Boss 和直升机：吃玩家炸弹/火箭弹或汽车/煤气罐爆炸
	if not src_is_proj:
		var md_dmg: int = 0
		var md_label: String = ""
		if is_car_blast or src_is_prop:
			md_dmg = int(tuning.get(&"MAODIE_CAR_GAS_DAMAGE")) if tuning != null else 42
			md_label = "大爆炸"
		elif src_is_rocket:
			md_dmg = (int(tuning.get(&"MAODIE_BOMB_DAMAGE")) if tuning != null else 28) + rocket_bonus_dmg
			md_label = "火箭弹"
		elif src_is_bomb:
			md_dmg = int(tuning.get(&"MAODIE_BOMB_DAMAGE")) if tuning != null else 28
			md_label = "炸弹"
		if md_dmg > 0:
			var md_hit_r: float = float(tuning.get(&"MAODIE_HIT_RADIUS")) if tuning != null else 1.55
			for m_var: Variant in tree.get_nodes_in_group(&"maodie_boss") + tree.get_nodes_in_group(&"helicopters"):
				if not (m_var is Node3D) or not is_instance_valid(m_var) or m_var == source_node:
					continue
				var m3d: Node3D = m_var as Node3D
				if m3d.has_method("is_defeated") and bool(m3d.call("is_defeated")):
					continue
				var hit_m: bool = bool(m3d.call("intersects_circle_xz", origin, eff_radius)) if m3d.has_method("intersects_circle_xz") else (Vector2(m3d.global_position.x - origin.x, m3d.global_position.z - origin.z).length() <= eff_radius + (float(m3d.call("get_hit_radius")) if m3d.has_method("get_hit_radius") else md_hit_r))
				if hit_m and m3d.has_method("take_damage"):
					var m_dir := Vector3(m3d.global_position.x - origin.x, 0.0, m3d.global_position.z - origin.z)
					m_dir = m_dir.normalized() if m_dir.length_squared() > 0.001 else Vector3.RIGHT
					m3d.call("take_damage", md_dmg, m_dir, origin, md_label, true)

	# 5. 其他未炸的炸弹：0.1~0.2s 连锁引爆
	var bombs_snap: Array = tree.get_nodes_in_group(&"bombs").duplicate()
	for bm_var: Variant in bombs_snap:
		if not (bm_var is Node3D) or not is_instance_valid(bm_var) or bm_var == source_node:
			continue
		var b3d: Node3D = bm_var as Node3D
		if b3d.global_position.distance_to(origin) <= eff_radius and b3d.has_method("trigger_chain_detonate"):
			b3d.call("trigger_chain_detonate", randf_range(chain_min, chain_max))

	# 6. 玩家：在半径内触发炸弹跳 + 按距离分档自伤（冲撞引爆等特殊小爆炸可关闭炸弹跳与自伤）
	if allow_bomb_jump:
		var players_snap: Array = tree.get_nodes_in_group(&"player").duplicate()
		for pl_var: Variant in players_snap:
			if not (pl_var is Node3D) or not is_instance_valid(pl_var):
				continue
			var pl3d: Node3D = pl_var as Node3D
			var dist_pl: float = Vector2(pl3d.global_position.x - origin.x, pl3d.global_position.z - origin.z).length()
			var dy_pl: float = absf(pl3d.global_position.y - origin.y)
			if dist_pl <= eff_radius and dy_pl <= eff_radius * 1.25 and pl3d.has_method("apply_bomb_blast"):
				pl3d.call("apply_bomb_blast", origin, eff_radius, is_car_blast, no_self_damage)

	# 7. 把爆炸半径内已有的食物和刚体碎块一起掀飞
	for group_name: StringName in [&"food", &"debris"]:
		for r_node: Node in tree.get_nodes_in_group(group_name):
			if not is_instance_valid(r_node) or not (r_node is RigidBody3D):
				continue
			var rb: RigidBody3D = r_node as RigidBody3D
			if rb.freeze:
				continue
			var d_rb: float = rb.global_position.distance_to(origin)
			if d_rb <= eff_radius:
				var f_fall: float = clampf(1.0 - d_rb / eff_radius, 0.2, 1.0)
				var push: Vector3 = rb.global_position - origin
				push.y = 0.0
				var dir_rb: Vector3 = push.normalized() if push.length_squared() > 0.001 else Vector3.RIGHT
				rb.sleeping = false
				rb.apply_central_impulse((dir_rb * 7.5 + Vector3(0.0, 5.5, 0.0)) * f_fall * minf(rb.mass, 1.6))

	if fx != null:
		fx.call("notify_explosion", origin, eff_radius, is_car_blast)
