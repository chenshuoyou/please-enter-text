class_name BuildingTemplates
extends RefCounted

# 开放大地图建筑模板库（M4-1）：
# 汇总 7 种建筑模板：
# - 已有 4 种：boss_house（老板的房子，每局只出现 1 次）、convenience_store（便利店）、site_shack（工地板房）、garage（车库）
# - 新增 3 种：apartment（居民公寓）、gas_station（加油站，含可连爆油泵）、warehouse（金属外墙仓库，含大量木箱与货架）
# 注意：本文件所有方法为 static func，不直接按全局名访问 Autoload

const _PAL = preload("res://config/palette.gd")


static func get_template_meta(template_name: String) -> Dictionary:
	match template_name:
		"boss_house":
			return {
				"template": "boss_house",
				"name": "老板的房子",
				"size": Vector2(30.0, 20.0),
				"roof_style": "pitched",
				"roof_color": _PAL.ROOF_BOSS,
				"roof_trim_color": _PAL.ROOF_BOSS_TRIM,
			}
		"convenience_store":
			return {
				"template": "convenience_store",
				"name": "便利店",
				"size": Vector2(15.0, 11.0),
				"roof_style": "flat_store",
				"roof_color": _PAL.ROOF_STORE,
				"roof_trim_color": _PAL.ROOF_STORE_STRIPE,
			}
		"site_shack":
			return {
				"template": "site_shack",
				"name": "工地板房",
				"size": Vector2(18.0, 7.0),
				"roof_style": "flat_shack",
				"roof_color": _PAL.ROOF_SHACK,
				"roof_trim_color": _PAL.ROOF_SHACK_TRIM,
			}
		"garage":
			return {
				"template": "garage",
				"name": "车库",
				"size": Vector2(9.5, 9.5),
				"roof_style": "flat_garage",
				"roof_color": _PAL.ROOF_GARAGE,
				"roof_trim_color": _PAL.ROOF_GARAGE_TRIM,
			}
		"apartment":
			return {
				"template": "apartment",
				"name": "居民公寓",
				"size": Vector2(22.0, 14.0),
				"roof_style": "flat_apartment",
				"roof_color": _PAL.ROOF_APARTMENT,
				"roof_trim_color": _PAL.ROOF_APARTMENT_TRIM,
			}
		"gas_station":
			return {
				"template": "gas_station",
				"name": "加油站",
				"size": Vector2(16.0, 11.0),
				"roof_style": "canopy_gas",
				"roof_color": _PAL.ROOF_GAS_CANOPY,
				"roof_trim_color": _PAL.ROOF_GAS_STRIPE,
			}
		"warehouse":
			return {
				"template": "warehouse",
				"name": "大仓库",
				"size": Vector2(18.0, 12.0),
				"roof_style": "flat_warehouse",
				"roof_color": _PAL.ROOF_WAREHOUSE,
				"roof_trim_color": _PAL.ROOF_WAREHOUSE_TRIM,
			}
		"library":
			return {
				"template": "library",
				"name": "图书馆",
				"size": Vector2(20.0, 13.0),
				"roof_style": "library_classic",
				"roof_color": _PAL.ROOF_LIBRARY,
				"roof_trim_color": _PAL.ROOF_LIBRARY_TRIM,
			}
		"school_building":
			return {
				"template": "school_building",
				"name": "教学楼",
				"size": Vector2(22.0, 14.0),
				"roof_style": "school_multistory",
				"roof_color": _PAL.ROOF_SCHOOL,
				"roof_trim_color": _PAL.ROOF_SCHOOL_TRIM,
			}
		_:
			return get_template_meta("garage")


static func build_building_config(
	template_name: String,
	unique_id: String,
	world_offset: Vector3,
	chunk_idx: int
) -> Dictionary:
	var meta: Dictionary = get_template_meta(template_name)
	return {
		"id": unique_id,
		"template": String(meta["template"]),
		"name": String(meta["name"]),
		"offset": world_offset,
		"chunk_idx": chunk_idx,
		"roof_style": String(meta["roof_style"]),
		"roof_color": meta["roof_color"],
		"roof_trim_color": meta["roof_trim_color"],
		"data": get_template_data(template_name),
	}


static func get_template_data(template_name: String) -> Dictionary:
	match template_name:
		"boss_house":
			return House01.get_data()
		"convenience_store":
			return Block01._get_convenience_store_data()
		"site_shack":
			return Block01._get_site_shack_data()
		"garage":
			return Block01._get_garage_data()
		"apartment":
			return _get_apartment_data()
		"gas_station":
			return _get_gas_station_data()
		"warehouse":
			return _get_warehouse_data()
		"library":
			return _get_library_data()
		"school_building":
			return _get_school_building_data()
		_:
			return Block01._get_garage_data()


static func _get_apartment_data() -> Dictionary:
	# 居民公寓（22m × 14m）：砖外墙 + 6 间小房间 + 中央东西向走廊，内墙全为石膏板，可连环撞墙穿房
	return {
		"name": "居民公寓",
		"bounds": Rect2(-11.0, -7.0, 22.0, 14.0),
		"rooms": [
			{"id": "apt_n1", "name": "北101室", "rect": Rect2(-11.0, -7.0, 7.3, 5.4), "floor_type": "wood", "light_shadow": false},
			{"id": "apt_n2", "name": "北102室", "rect": Rect2(-3.7, -7.0, 7.4, 5.4), "floor_type": "carpet_wood", "light_shadow": false},
			{"id": "apt_n3", "name": "北103室", "rect": Rect2(3.7, -7.0, 7.3, 5.4), "floor_type": "wood", "light_shadow": false},
			{"id": "apt_hall", "name": "公寓走廊", "rect": Rect2(-11.0, -1.6, 22.0, 3.2), "floor_type": "tile", "light_shadow": false},
			{"id": "apt_s1", "name": "南201室", "rect": Rect2(-11.0, 1.6, 7.3, 5.4), "floor_type": "wood", "light_shadow": false},
			{"id": "apt_s2", "name": "南202室", "rect": Rect2(-3.7, 1.6, 7.4, 5.4), "floor_type": "carpet_wood", "light_shadow": false},
			{"id": "apt_s3", "name": "南203室", "rect": Rect2(3.7, 1.6, 7.3, 5.4), "floor_type": "wood", "light_shadow": false},
		],
		"walls": [
			{
				"id": "outer_n",
				"is_outer": true,
				"wall_mat": "brick",
				"outward_dir": Vector3(0.0, 0.0, -1.0),
				"orientation": "horizontal",
				"pos": -7.0,
				"from": -11.0,
				"to": 11.0,
				"extend_ends": true,
				"always_low": false,
				"openings": [
					{"id": "win_n1", "kind": "window", "center": -7.3, "width": 2.2, "height": 1.9},
					{"id": "win_n2", "kind": "window", "center": 0.0, "width": 2.2, "height": 1.9},
					{"id": "win_n3", "kind": "window", "center": 7.3, "width": 2.2, "height": 1.9},
				],
			},
			{
				"id": "outer_s",
				"is_outer": true,
				"wall_mat": "brick",
				"outward_dir": Vector3(0.0, 0.0, 1.0),
				"orientation": "horizontal",
				"pos": 7.0,
				"from": -11.0,
				"to": 11.0,
				"extend_ends": true,
				"always_low": true,
				"openings": [
					{"id": "win_s1", "kind": "window", "center": -7.3, "width": 2.2, "height": 1.9},
					{"id": "front_door", "kind": "door", "center": 0.0, "width": 2.0},
					{"id": "win_s3", "kind": "window", "center": 7.3, "width": 2.2, "height": 1.9},
				],
			},
			{
				"id": "outer_w",
				"is_outer": true,
				"wall_mat": "brick",
				"outward_dir": Vector3(-1.0, 0.0, 0.0),
				"orientation": "vertical",
				"pos": -11.0,
				"from": -7.0,
				"to": 7.0,
				"inset_ends": true,
				"always_low": false,
				"openings": [
					{"id": "west_hall_door", "kind": "door", "center": 0.0, "width": 1.8},
				],
			},
			{
				"id": "outer_e",
				"is_outer": true,
				"wall_mat": "brick",
				"outward_dir": Vector3(1.0, 0.0, 0.0),
				"orientation": "vertical",
				"pos": 11.0,
				"from": -7.0,
				"to": 7.0,
				"inset_ends": true,
				"always_low": false,
				"openings": [
					{"id": "east_hall_door", "kind": "door", "center": 0.0, "width": 1.8},
				],
			},
			# 走廊南北石膏内墙
			{
				"id": "inner_hall_n",
				"is_outer": false,
				"wall_mat": "plaster",
				"orientation": "horizontal",
				"pos": -1.6,
				"from": -11.0,
				"to": 11.0,
				"inset_ends": true,
				"always_low": false,
				"openings": [
					{"id": "door_n1", "kind": "door", "center": -7.3, "width": 1.5},
					{"id": "door_n2", "kind": "door", "center": 0.0, "width": 1.5},
					{"id": "door_n3", "kind": "door", "center": 7.3, "width": 1.5},
				],
			},
			{
				"id": "inner_hall_s",
				"is_outer": false,
				"wall_mat": "plaster",
				"orientation": "horizontal",
				"pos": 1.6,
				"from": -11.0,
				"to": 11.0,
				"inset_ends": true,
				"always_low": false,
				"openings": [
					{"id": "door_s1", "kind": "door", "center": -7.3, "width": 1.5},
					{"id": "door_s2", "kind": "door", "center": 0.0, "width": 1.8},
					{"id": "door_s3", "kind": "door", "center": 7.3, "width": 1.5},
				],
			},
			# 房间隔断石膏内墙（横穿 3 间爽撞）
			{
				"id": "inner_div_wn",
				"is_outer": false,
				"wall_mat": "plaster",
				"orientation": "vertical",
				"pos": -3.7,
				"from": -7.0,
				"to": -1.6,
				"inset_ends": true,
				"always_low": false,
				"openings": [],
			},
			{
				"id": "inner_div_en",
				"is_outer": false,
				"wall_mat": "plaster",
				"orientation": "vertical",
				"pos": 3.7,
				"from": -7.0,
				"to": -1.6,
				"inset_ends": true,
				"always_low": false,
				"openings": [],
			},
			{
				"id": "inner_div_ws",
				"is_outer": false,
				"wall_mat": "plaster",
				"orientation": "vertical",
				"pos": -3.7,
				"from": 1.6,
				"to": 7.0,
				"inset_ends": true,
				"always_low": false,
				"openings": [],
			},
			{
				"id": "inner_div_es",
				"is_outer": false,
				"wall_mat": "plaster",
				"orientation": "vertical",
				"pos": 3.7,
				"from": 1.6,
				"to": 7.0,
				"inset_ends": true,
				"always_low": false,
				"openings": [],
			},
		],
		"furniture": [
			# 北101
			{"type": BreakableMaterials.Type.CLOTH, "pos": Vector2(-8.4, -4.6), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.WOOD, "pos": Vector2(-5.4, -5.2), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.ELECTRIC, "pos": Vector2(-9.6, -2.7), "rot_y": 0.0},
			# 北102
			{"type": BreakableMaterials.Type.GLASS, "pos": Vector2(0.0, -4.4), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.CLOTH, "pos": Vector2(-1.8, -5.6), "rot_y": PI * 0.5},
			{"type": BreakableMaterials.Type.METAL, "pos": Vector2(2.4, -5.5), "rot_y": 0.0, "size": Vector3(1.1, 1.75, 0.7)},
			# 北103（含一台保险箱）
			{"type": BreakableMaterials.Type.WOOD, "pos": Vector2(6.4, -4.5), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.SAFE, "pos": Vector2(9.4, -5.4), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.ELECTRIC, "pos": Vector2(5.2, -2.6), "rot_y": 0.0},
			# 南201
			{"type": BreakableMaterials.Type.CLOTH, "pos": Vector2(-8.2, 4.4), "rot_y": PI},
			{"type": BreakableMaterials.Type.GLASS, "pos": Vector2(-5.6, 4.2), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.TRASH_CAN, "pos": Vector2(-9.8, 2.7), "rot_y": 0.0},
			# 南202（门厅）
			{"type": BreakableMaterials.Type.BENCH, "pos": Vector2(-2.2, 4.6), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.VENDING_MACHINE, "pos": Vector2(2.4, 3.0), "rot_y": -PI * 0.5},
			{"type": BreakableMaterials.Type.GLASS, "pos": Vector2(2.4, 5.5), "rot_y": 0.0},
			# 南203
			{"type": BreakableMaterials.Type.WOOD, "pos": Vector2(7.8, 4.8), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.CLOTH, "pos": Vector2(5.6, 5.2), "rot_y": -PI * 0.5},
			{"type": BreakableMaterials.Type.METAL, "pos": Vector2(9.6, 3.2), "rot_y": -PI * 0.5, "size": Vector3(1.1, 1.7, 0.65)},
			# 走廊装饰
			{"type": BreakableMaterials.Type.TRASH_CAN, "pos": Vector2(-4.8, 0.0), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.ELECTRIC, "pos": Vector2(4.8, 0.0), "rot_y": 0.0},
		],
		"cameras": [
			{"id": "cam_hall_w", "pos": Vector3(-5.2, 2.15, -1.2), "rot_y": 0.25},
			{"id": "cam_hall_e", "pos": Vector3(5.2, 2.15, 1.2), "rot_y": PI - 0.25},
		],
	}


static func _get_gas_station_data() -> Dictionary:
	# 加油站（16m × 11m）：北半小便利亭（石膏墙 + 玻璃窗 + 收银台/货架）+ 南半开放前坪（4 个可连环大爆炸油泵）
	return {
		"name": "加油站",
		"bounds": Rect2(-8.0, -5.5, 16.0, 11.0),
		"rooms": [
			{"id": "gas_kiosk", "name": "加油站便利亭", "rect": Rect2(-7.6, -5.5, 15.2, 4.5), "floor_type": "tile", "light_shadow": false},
			{"id": "gas_forecourt", "name": "加油站前坪", "rect": Rect2(-8.0, -1.0, 16.0, 6.5), "floor_type": "concrete", "light_shadow": false},
		],
		"walls": [
			{
				"id": "outer_n",
				"is_outer": true,
				"wall_mat": "plaster",
				"outward_dir": Vector3(0.0, 0.0, -1.0),
				"orientation": "horizontal",
				"pos": -5.5,
				"from": -7.6,
				"to": 7.6,
				"extend_ends": true,
				"always_low": false,
				"openings": [
					{"id": "kiosk_back_door", "kind": "door", "center": 4.4, "width": 1.6},
				],
			},
			{
				"id": "kiosk_s",
				"is_outer": true,
				"wall_mat": "plaster",
				"outward_dir": Vector3(0.0, 0.0, 1.0),
				"orientation": "horizontal",
				"pos": -1.0,
				"from": -7.6,
				"to": 7.6,
				"extend_ends": true,
				"always_low": true,
				"openings": [
					{"id": "kiosk_win_w", "kind": "window", "center": -4.2, "width": 3.0, "height": 2.0},
					{"id": "kiosk_front_door", "kind": "door", "center": 0.0, "width": 1.8},
					{"id": "kiosk_win_e", "kind": "window", "center": 4.2, "width": 3.0, "height": 2.0},
				],
			},
			{
				"id": "kiosk_w",
				"is_outer": true,
				"wall_mat": "plaster",
				"outward_dir": Vector3(-1.0, 0.0, 0.0),
				"orientation": "vertical",
				"pos": -7.6,
				"from": -5.5,
				"to": -1.0,
				"inset_ends": true,
				"always_low": false,
				"openings": [],
			},
			{
				"id": "kiosk_e",
				"is_outer": true,
				"wall_mat": "plaster",
				"outward_dir": Vector3(1.0, 0.0, 0.0),
				"orientation": "vertical",
				"pos": 7.6,
				"from": -5.5,
				"to": -1.0,
				"inset_ends": true,
				"always_low": false,
				"openings": [],
			},
		],
		"furniture": [
			# 前坪 4 座大爆炸油泵（间距 3.2m < 爆炸半径 5.6m，打爆一座即可连环爆破整座加油站！）
			{"id": "fuel_pump_1", "type": BreakableMaterials.Type.FUEL_PUMP, "pos": Vector2(-4.8, 2.3), "rot_y": 0.0},
			{"id": "fuel_pump_2", "type": BreakableMaterials.Type.FUEL_PUMP, "pos": Vector2(-1.6, 2.3), "rot_y": 0.0},
			{"id": "fuel_pump_3", "type": BreakableMaterials.Type.FUEL_PUMP, "pos": Vector2(1.6, 2.3), "rot_y": 0.0},
			{"id": "fuel_pump_4", "type": BreakableMaterials.Type.FUEL_PUMP, "pos": Vector2(4.8, 2.3), "rot_y": 0.0},
			# 亭前补给与可爆物
			{"type": BreakableMaterials.Type.VENDING_MACHINE, "pos": Vector2(-6.4, -0.1), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.GAS_CANISTER, "pos": Vector2(6.4, -0.1), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.TRASH_CAN, "pos": Vector2(-2.2, -0.2), "rot_y": 0.0},
			# 便利亭内部
			{"id": "gas_register", "type": BreakableMaterials.Type.REGISTER, "pos": Vector2(0.0, -3.6), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.SHELF, "pos": Vector2(-4.4, -3.5), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.SHELF, "pos": Vector2(4.4, -3.5), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.METAL, "pos": Vector2(-6.3, -4.6), "rot_y": 0.0, "size": Vector3(1.3, 1.85, 0.72)},
			{"type": BreakableMaterials.Type.METAL, "pos": Vector2(6.3, -4.6), "rot_y": 0.0, "size": Vector3(1.3, 1.85, 0.72)},
		],
		"cameras": [
			{"id": "cam_gas", "pos": Vector3(0.0, 2.15, -0.65), "rot_y": 0.0},
		],
	}


static func _get_warehouse_data() -> Dictionary:
	# 大仓库（18m × 12m）：四周全金属外墙（耐砸会凹）+ 宽大卷帘门，内部成排货架与大量可砸木箱+可爆物
	return {
		"name": "大仓库",
		"bounds": Rect2(-9.0, -6.0, 18.0, 12.0),
		"rooms": [
			{"id": "wh_hall", "name": "仓库主厅", "rect": Rect2(-9.0, -6.0, 18.0, 12.0), "floor_type": "concrete", "light_shadow": false},
		],
		"walls": [
			{
				"id": "outer_n",
				"is_outer": true,
				"wall_mat": "metal",
				"outward_dir": Vector3(0.0, 0.0, -1.0),
				"orientation": "horizontal",
				"pos": -6.0,
				"from": -9.0,
				"to": 9.0,
				"extend_ends": true,
				"always_low": false,
				"openings": [],
			},
			{
				"id": "outer_s",
				"is_outer": true,
				"wall_mat": "metal",
				"outward_dir": Vector3(0.0, 0.0, 1.0),
				"orientation": "horizontal",
				"pos": 6.0,
				"from": -9.0,
				"to": 9.0,
				"extend_ends": true,
				"always_low": true,
				"openings": [
					{"id": "wh_shutter", "kind": "shutter", "center": -2.5, "width": 4.4, "height": 2.2},
					{"id": "wh_front_door", "kind": "door", "center": 4.5, "width": 2.0},
				],
			},
			{
				"id": "outer_w",
				"is_outer": true,
				"wall_mat": "metal",
				"outward_dir": Vector3(-1.0, 0.0, 0.0),
				"orientation": "vertical",
				"pos": -9.0,
				"from": -6.0,
				"to": 6.0,
				"inset_ends": true,
				"always_low": false,
				"openings": [
					{"id": "wh_west_door", "kind": "door", "center": 0.0, "width": 1.8},
				],
			},
			{
				"id": "outer_e",
				"is_outer": true,
				"wall_mat": "metal",
				"outward_dir": Vector3(1.0, 0.0, 0.0),
				"orientation": "vertical",
				"pos": 9.0,
				"from": -6.0,
				"to": 6.0,
				"inset_ends": true,
				"always_low": false,
				"openings": [
					{"id": "wh_east_door", "kind": "door", "center": 0.0, "width": 1.8},
				],
			},
		],
		"furniture": [
			# 3 排工业货架
			{"type": BreakableMaterials.Type.SHELF, "pos": Vector2(-5.5, -3.5), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.SHELF, "pos": Vector2(0.0, -3.5), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.SHELF, "pos": Vector2(5.5, -3.5), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.SHELF, "pos": Vector2(-5.5, 2.2), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.SHELF, "pos": Vector2(5.5, 2.2), "rot_y": 0.0},
			# 12 只成堆仓库木箱
			{"type": BreakableMaterials.Type.WOOD_CRATE, "pos": Vector2(-6.8, -0.6), "rot_y": 0.12},
			{"type": BreakableMaterials.Type.WOOD_CRATE, "pos": Vector2(-5.4, -0.5), "rot_y": -0.08},
			{"type": BreakableMaterials.Type.WOOD_CRATE, "pos": Vector2(-4.0, -0.8), "rot_y": 0.05},
			{"type": BreakableMaterials.Type.WOOD_CRATE, "pos": Vector2(-1.6, -0.5), "rot_y": -0.15},
			{"type": BreakableMaterials.Type.WOOD_CRATE, "pos": Vector2(-0.2, -0.6), "rot_y": 0.04},
			{"type": BreakableMaterials.Type.WOOD_CRATE, "pos": Vector2(1.2, -0.4), "rot_y": 0.18},
			{"type": BreakableMaterials.Type.WOOD_CRATE, "pos": Vector2(3.8, -0.7), "rot_y": -0.10},
			{"type": BreakableMaterials.Type.WOOD_CRATE, "pos": Vector2(5.2, -0.5), "rot_y": 0.06},
			{"type": BreakableMaterials.Type.WOOD_CRATE, "pos": Vector2(6.6, -0.8), "rot_y": -0.05},
			{"type": BreakableMaterials.Type.WOOD_CRATE, "pos": Vector2(-1.2, 2.5), "rot_y": 0.10},
			{"type": BreakableMaterials.Type.WOOD_CRATE, "pos": Vector2(0.4, 2.4), "rot_y": -0.12},
			{"type": BreakableMaterials.Type.WOOD_CRATE, "pos": Vector2(1.8, 2.6), "rot_y": 0.02},
			# 仓库危险品与工具柜
			{"type": BreakableMaterials.Type.DYNAMITE_CRATE, "pos": Vector2(-2.6, 3.8), "rot_y": 0.1},
			{"type": BreakableMaterials.Type.GAS_CANISTER, "pos": Vector2(2.8, 3.9), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.GAS_CANISTER, "pos": Vector2(-7.5, -4.6), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.METAL, "pos": Vector2(7.5, -4.5), "rot_y": -PI * 0.5, "size": Vector3(1.4, 1.8, 0.7)},
		],
		"cameras": [
			{"id": "cam_wh", "pos": Vector3(0.0, 2.15, -5.55), "rot_y": 0.0},
		],
	}


static func _get_library_data() -> Dictionary:
	# 图书馆（20m × 13m）：砖外墙 + 整齐大窗 + 成排书架（砸碎漫天飞书）+ 阅览大厅 + 典藏书库
	return {
		"name": "图书馆",
		"bounds": Rect2(-10.0, -6.5, 20.0, 13.0),
		"rooms": [
			{"id": "lib_hall", "name": "阅览大厅", "rect": Rect2(-10.0, -6.5, 13.5, 13.0), "floor_type": "wood", "light_shadow": false},
			{"id": "lib_archive", "name": "典藏书库", "rect": Rect2(3.5, -6.5, 6.5, 13.0), "floor_type": "carpet_wood", "light_shadow": false},
		],
		"rugs": [
			{"center": Vector3(-3.2, 0.0, 2.2), "size": Vector2(6.4, 3.6)},
		],
		"walls": [
			{
				"id": "outer_n",
				"is_outer": true,
				"wall_mat": "brick",
				"outward_dir": Vector3(0.0, 0.0, -1.0),
				"orientation": "horizontal",
				"pos": -6.5,
				"from": -10.0,
				"to": 10.0,
				"extend_ends": true,
				"always_low": false,
				"openings": [
					{"id": "lib_win_n1", "kind": "window", "center": -6.4, "width": 2.4, "height": 2.0},
					{"id": "lib_win_n2", "kind": "window", "center": -0.2, "width": 2.4, "height": 2.0},
					{"id": "lib_win_n3", "kind": "window", "center": 6.6, "width": 2.4, "height": 2.0},
				],
			},
			{
				"id": "outer_s",
				"is_outer": true,
				"wall_mat": "brick",
				"outward_dir": Vector3(0.0, 0.0, 1.0),
				"orientation": "horizontal",
				"pos": 6.5,
				"from": -10.0,
				"to": 10.0,
				"extend_ends": true,
				"always_low": true,
				"openings": [
					{"id": "lib_win_s1", "kind": "window", "center": -6.0, "width": 2.6, "height": 2.0},
					{"id": "lib_front_door", "kind": "door", "center": 0.0, "width": 2.8},
					{"id": "lib_win_s2", "kind": "window", "center": 6.2, "width": 2.6, "height": 2.0},
				],
			},
			{
				"id": "outer_w",
				"is_outer": true,
				"wall_mat": "brick",
				"outward_dir": Vector3(-1.0, 0.0, 0.0),
				"orientation": "vertical",
				"pos": -10.0,
				"from": -6.5,
				"to": 6.5,
				"inset_ends": true,
				"always_low": false,
				"openings": [
					{"id": "lib_win_w1", "kind": "window", "center": -2.8, "width": 2.2, "height": 1.95},
					{"id": "lib_win_w2", "kind": "window", "center": 2.8, "width": 2.2, "height": 1.95},
				],
			},
			{
				"id": "outer_e",
				"is_outer": true,
				"wall_mat": "brick",
				"outward_dir": Vector3(1.0, 0.0, 0.0),
				"orientation": "vertical",
				"pos": 10.0,
				"from": -6.5,
				"to": 6.5,
				"inset_ends": true,
				"always_low": false,
				"openings": [
					{"id": "lib_win_e1", "kind": "window", "center": -3.2, "width": 2.2, "height": 1.95},
					{"id": "lib_side_door", "kind": "door", "center": 2.2, "width": 1.8},
				],
			},
			{
				"id": "inner_lib_div",
				"is_outer": false,
				"wall_mat": "plaster",
				"orientation": "vertical",
				"pos": 3.5,
				"from": -6.5,
				"to": 6.5,
				"inset_ends": true,
				"always_low": false,
				"openings": [
					{"id": "lib_arch_door", "kind": "door", "center": 0.6, "width": 2.2},
				],
			},
		],
		"furniture": [
			# 阅览大厅成排木质书架（打碎掉满地书本）
			{"type": BreakableMaterials.Type.WOOD, "pos": Vector2(-7.8, -4.6), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.WOOD, "pos": Vector2(-4.4, -4.6), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.WOOD, "pos": Vector2(-1.0, -4.6), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.WOOD, "pos": Vector2(-7.8, -1.5), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.WOOD, "pos": Vector2(-4.4, -1.5), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.WOOD, "pos": Vector2(-1.0, -1.5), "rot_y": 0.0},
			# 借还书前台 + 自助检索机 + 阅览区长椅与展柜
			{"id": "lib_desk", "type": BreakableMaterials.Type.REGISTER, "pos": Vector2(1.4, 3.6), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.BENCH, "pos": Vector2(-6.4, 2.2), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.BENCH, "pos": Vector2(-2.8, 2.2), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.GLASS, "pos": Vector2(-7.8, 4.4), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.ELECTRIC, "pos": Vector2(-4.4, 4.6), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.TRASH_CAN, "pos": Vector2(2.4, 5.2), "rot_y": 0.0},
			# 典藏书库密集书架 + 古籍展柜 + 镇馆保险箱
			{"type": BreakableMaterials.Type.WOOD, "pos": Vector2(6.6, -4.8), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.WOOD, "pos": Vector2(6.6, -2.2), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.WOOD, "pos": Vector2(6.6, 3.6), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.WOOD, "pos": Vector2(8.6, -0.5), "rot_y": PI * 0.5},
			{"type": BreakableMaterials.Type.GLASS, "pos": Vector2(5.2, 4.8), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.SAFE, "pos": Vector2(8.4, -4.8), "rot_y": 0.0},
		],
		"cameras": [
			{"id": "cam_lib_hall", "pos": Vector3(-3.0, 2.15, -6.05), "rot_y": 0.0},
			{"id": "cam_lib_arch", "pos": Vector3(6.6, 2.15, -6.05), "rot_y": 0.0},
		],
	}


static func _get_school_building_data() -> Dictionary:
	# 教学楼（22m × 14m）：多层外观（屋顶含二层整齐窗户与钟楼/旗杆）+ 3 间阶梯/理化教室 + 宽敞南走廊
	return {
		"name": "教学楼",
		"bounds": Rect2(-11.0, -7.0, 22.0, 14.0),
		"rooms": [
			{"id": "cls_101", "name": "101高数教室", "rect": Rect2(-11.0, -7.0, 7.3, 9.2), "floor_type": "wood", "light_shadow": false},
			{"id": "cls_102", "name": "102大物教室", "rect": Rect2(-3.7, -7.0, 7.4, 9.2), "floor_type": "wood", "light_shadow": false},
			{"id": "cls_103", "name": "103实验教室", "rect": Rect2(3.7, -7.0, 7.3, 9.2), "floor_type": "wood", "light_shadow": false},
			{"id": "cls_corridor", "name": "教学楼走廊", "rect": Rect2(-11.0, 2.2, 22.0, 4.8), "floor_type": "tile", "light_shadow": false},
		],
		"walls": [
			{
				"id": "outer_n",
				"is_outer": true,
				"wall_mat": "brick",
				"outward_dir": Vector3(0.0, 0.0, -1.0),
				"orientation": "horizontal",
				"pos": -7.0,
				"from": -11.0,
				"to": 11.0,
				"extend_ends": true,
				"always_low": false,
				"openings": [
					{"id": "sch_win_n1", "kind": "window", "center": -8.2, "width": 2.2, "height": 1.95},
					{"id": "sch_win_n2", "kind": "window", "center": -2.8, "width": 2.2, "height": 1.95},
					{"id": "sch_win_n3", "kind": "window", "center": 2.8, "width": 2.2, "height": 1.95},
					{"id": "sch_win_n4", "kind": "window", "center": 8.2, "width": 2.2, "height": 1.95},
				],
			},
			{
				"id": "outer_s",
				"is_outer": true,
				"wall_mat": "brick",
				"outward_dir": Vector3(0.0, 0.0, 1.0),
				"orientation": "horizontal",
				"pos": 7.0,
				"from": -11.0,
				"to": 11.0,
				"extend_ends": true,
				"always_low": true,
				"openings": [
					{"id": "sch_win_s1", "kind": "window", "center": -8.2, "width": 2.1, "height": 1.95},
					{"id": "sch_win_s2", "kind": "window", "center": -4.2, "width": 2.1, "height": 1.95},
					{"id": "sch_front_door", "kind": "door", "center": 0.0, "width": 2.8},
					{"id": "sch_win_s3", "kind": "window", "center": 4.2, "width": 2.1, "height": 1.95},
					{"id": "sch_win_s4", "kind": "window", "center": 8.2, "width": 2.1, "height": 1.95},
				],
			},
			{
				"id": "outer_w",
				"is_outer": true,
				"wall_mat": "brick",
				"outward_dir": Vector3(-1.0, 0.0, 0.0),
				"orientation": "vertical",
				"pos": -11.0,
				"from": -7.0,
				"to": 7.0,
				"inset_ends": true,
				"always_low": false,
				"openings": [
					{"id": "sch_win_w", "kind": "window", "center": -2.4, "width": 2.2, "height": 1.95},
					{"id": "sch_door_w", "kind": "door", "center": 4.6, "width": 1.8},
				],
			},
			{
				"id": "outer_e",
				"is_outer": true,
				"wall_mat": "brick",
				"outward_dir": Vector3(1.0, 0.0, 0.0),
				"orientation": "vertical",
				"pos": 11.0,
				"from": -7.0,
				"to": 7.0,
				"inset_ends": true,
				"always_low": false,
				"openings": [
					{"id": "sch_win_e", "kind": "window", "center": -2.4, "width": 2.2, "height": 1.95},
					{"id": "sch_door_e", "kind": "door", "center": 4.6, "width": 1.8},
				],
			},
			# 教室与走廊隔墙（石膏板，可一键冲穿）
			{
				"id": "inner_corridor",
				"is_outer": false,
				"wall_mat": "plaster",
				"orientation": "horizontal",
				"pos": 2.2,
				"from": -11.0,
				"to": 11.0,
				"inset_ends": true,
				"always_low": false,
				"openings": [
					{"id": "door_101", "kind": "door", "center": -7.3, "width": 1.8},
					{"id": "door_102", "kind": "door", "center": 0.0, "width": 1.8},
					{"id": "door_103", "kind": "door", "center": 7.3, "width": 1.8},
				],
			},
			{
				"id": "inner_cls_w",
				"is_outer": false,
				"wall_mat": "plaster",
				"orientation": "vertical",
				"pos": -3.7,
				"from": -7.0,
				"to": 2.2,
				"inset_ends": true,
				"always_low": false,
				"openings": [],
			},
			{
				"id": "inner_cls_e",
				"is_outer": false,
				"wall_mat": "plaster",
				"orientation": "vertical",
				"pos": 3.7,
				"from": -7.0,
				"to": 2.2,
				"inset_ends": true,
				"always_low": false,
				"openings": [],
			},
		],
		"furniture": [
			# 101 高数教室
			{"type": BreakableMaterials.Type.ELECTRIC, "pos": Vector2(-7.4, -5.6), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.BENCH, "pos": Vector2(-8.4, -2.6), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.BENCH, "pos": Vector2(-6.0, -2.6), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.BENCH, "pos": Vector2(-7.3, -0.4), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.WOOD, "pos": Vector2(-9.6, -4.4), "rot_y": PI * 0.5},
			# 102 大物教室
			{"type": BreakableMaterials.Type.ELECTRIC, "pos": Vector2(0.0, -5.6), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.BENCH, "pos": Vector2(-1.4, -2.6), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.BENCH, "pos": Vector2(1.4, -2.6), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.BENCH, "pos": Vector2(0.0, -0.4), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.WOOD, "pos": Vector2(2.4, -4.4), "rot_y": -PI * 0.5},
			# 103 实验教室（玻璃器材柜 + 铁柜 + 书架）
			{"type": BreakableMaterials.Type.GLASS, "pos": Vector2(5.6, -5.0), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.GLASS, "pos": Vector2(8.8, -5.0), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.WOOD, "pos": Vector2(9.6, -1.6), "rot_y": -PI * 0.5},
			{"type": BreakableMaterials.Type.METAL, "pos": Vector2(5.4, -1.4), "rot_y": 0.0, "size": Vector3(1.2, 1.8, 0.7)},
			{"type": BreakableMaterials.Type.BENCH, "pos": Vector2(7.4, -0.2), "rot_y": 0.0},
			# 南走廊（售货机、垃圾桶、长椅）
			{"type": BreakableMaterials.Type.VENDING_MACHINE, "pos": Vector2(-8.8, 3.6), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.VENDING_MACHINE, "pos": Vector2(8.8, 3.6), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.BENCH, "pos": Vector2(-4.0, 4.8), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.BENCH, "pos": Vector2(4.0, 4.8), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.TRASH_CAN, "pos": Vector2(-2.2, 3.2), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.TRASH_CAN, "pos": Vector2(2.2, 3.2), "rot_y": 0.0},
		],
		"cameras": [
			{"id": "cam_sch_w", "pos": Vector3(-5.0, 2.15, 2.55), "rot_y": 0.0},
			{"id": "cam_sch_e", "pos": Vector3(5.0, 2.15, 2.55), "rot_y": 0.0},
		],
	}
