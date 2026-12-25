class_name Block01
extends RefCounted

# 第一张室外街区关卡纯数据（70m × 50m，X ∈ [-35, 35], Z ∈ [-25, 25]）：
# - T 字形柏油马路（东西主干道 + 南边进场支路），人行道高出马路 0.1m
# - 4 栋风格各异的小楼：老板的房子（直接复用 House01）、便利店、工地板房（全石膏墙连撞）、车库（金属卷帘门）
# - 6 辆可砸车辆（5 辆户外 + 1 辆车库内，首击触发 6 秒车辆警报）、木栅栏、路灯、垃圾桶、长椅、邮筒、自动售货机
# - 3 根带街面监控摄像头的电线杆、3 个地图边缘出口、马路东西两端的警车进场点

const _PAL = preload("res://config/palette.gd")


static func get_data() -> Dictionary:
	return {
		"name": "阳光街区 01",
		"bounds": Rect2(-35.0, -25.0, 70.0, 50.0),
		"road_y": -0.10,
		"player_spawn": Vector3(-10.5, -0.10, 19.2),
		# 马路区域（y = -0.10）：东西主干道 + 南边入口支路
		"roads": [
			{"id": "main_road", "rect": Rect2(-35.0, 2.0, 70.0, 8.5), "lane_z": 6.25},
			{"id": "south_road", "rect": Rect2(-15.0, 10.5, 8.0, 14.5), "lane_x": -11.0},
		],
		# 人行道区域（y = 0.0，略高于马路 0.1m）
		"sidewalks": [
			Rect2(-35.0, -0.5, 70.0, 2.5),
			Rect2(-35.0, 10.5, 20.0, 2.5),
			Rect2(-7.0, 10.5, 42.0, 2.5),
			Rect2(-17.5, 13.0, 2.5, 12.0),
			Rect2(-7.0, 13.0, 2.5, 12.0),
			# 便利店门前小广场与车库水泥车道
			Rect2(4.8, -3.2, 15.6, 2.8),
			Rect2(22.6, -3.2, 10.0, 2.8),
		],
		# 草地院子与工地沙土场地（y = 0.0）
		"yards": [
			{"rect": Rect2(-35.0, -25.0, 70.0, 24.5), "kind": "grass"},
			{"rect": Rect2(-35.0, 13.0, 17.5, 12.0), "kind": "grass"},
			{"rect": Rect2(-4.5, 13.0, 39.5, 12.0), "kind": "dirt"},
		],
		# 4 栋建筑（直接复用 House01 + 新增便利店、工地板房、车库）
		"buildings": [
			{
				"id": "boss_house",
				"name": "老板的房子",
				"offset": Vector3(-15.0, 0.0, -12.5),
				"roof_style": "pitched",
				"roof_color": _PAL.ROOF_BOSS,
				"roof_trim_color": _PAL.ROOF_BOSS_TRIM,
				"data": House01.get_data(),
			},
			{
				"id": "convenience_store",
				"name": "便利店",
				"offset": Vector3(12.5, 0.0, -8.5),
				"roof_style": "flat_store",
				"roof_color": _PAL.ROOF_STORE,
				"roof_trim_color": _PAL.ROOF_STORE_STRIPE,
				"data": _get_convenience_store_data(),
			},
			{
				"id": "site_shack",
				"name": "工地板房",
				"offset": Vector3(10.0, 0.0, 18.0),
				"roof_style": "flat_shack",
				"roof_color": _PAL.ROOF_SHACK,
				"roof_trim_color": _PAL.ROOF_SHACK_TRIM,
				"data": _get_site_shack_data(),
			},
			{
				"id": "garage",
				"name": "车库",
				"offset": Vector3(27.5, 0.0, -7.75),
				"roof_style": "flat_garage",
				"roof_color": _PAL.ROOF_GARAGE,
				"roof_trim_color": _PAL.ROOF_GARAGE_TRIM,
				"data": _get_garage_data(),
			},
		],
		# 3 个地图边缘撤离出口
		"exits": [
			{
				"id": "escape_van",
				"label": "逃跑面包车",
				"pos": Vector3(-9.5, -0.10, 22.8),
				"size": Vector2(2.8, 3.0),
				"prop_kind": "van",
				"prop_pos": Vector3(-13.0, -0.10, 22.8),
			},
			{
				"id": "west_alley",
				"label": "西边小巷口",
				"pos": Vector3(-33.0, 0.0, -1.0),
				"size": Vector2(2.8, 2.8),
				"prop_kind": "alley",
			},
			{
				"id": "ne_manhole",
				"label": "东北角井盖",
				"pos": Vector3(32.5, 0.0, -22.5),
				"size": Vector2(2.8, 2.8),
				"prop_kind": "manhole",
			},
		],
		# 马路东西两端警车进场与停靠位（保持主干道两端 X < -16 与 X > 16 无民用车辆遮挡）
		"police_entries": [
			{
				"side": "east",
				"spawn_pos": Vector3(34.2, -0.10, 8.2),
				"stop_pos": Vector3(22.0, -0.10, 8.2),
				"rot_y": -PI * 0.5,
				"exit_offset": Vector3(0.0, 0.0, 2.2),
			},
			{
				"side": "east",
				"spawn_pos": Vector3(34.2, -0.10, 4.4),
				"stop_pos": Vector3(23.5, -0.10, 4.4),
				"rot_y": -PI * 0.5,
				"exit_offset": Vector3(0.0, 0.0, -2.2),
			},
			{
				"side": "east",
				"spawn_pos": Vector3(34.2, -0.10, 8.2),
				"stop_pos": Vector3(28.5, -0.10, 8.2),
				"rot_y": -PI * 0.5,
				"exit_offset": Vector3(0.0, 0.0, 2.2),
			},
			{
				"side": "west",
				"spawn_pos": Vector3(-34.2, -0.10, 4.4),
				"stop_pos": Vector3(-22.0, -0.10, 4.4),
				"rot_y": PI * 0.5,
				"exit_offset": Vector3(0.0, 0.0, -2.2),
			},
			{
				"side": "west",
				"spawn_pos": Vector3(-34.2, -0.10, 8.2),
				"stop_pos": Vector3(-23.5, -0.10, 8.2),
				"rot_y": PI * 0.5,
				"exit_offset": Vector3(0.0, 0.0, 2.2),
			},
			{
				"side": "west",
				"spawn_pos": Vector3(-34.2, -0.10, 4.4),
				"stop_pos": Vector3(-28.5, -0.10, 4.4),
				"rot_y": PI * 0.5,
				"exit_offset": Vector3(0.0, 0.0, -2.2),
			},
		],
		# 街边电线杆与监控摄像头（和室内摄像头一样计入破案进度，可挥击打碎）
		"street_cameras": [
			{
				"id": "street_cam_west",
				"pole_pos": Vector3(-16.5, 0.0, 1.45),
				"cam_pos": Vector3(-16.5, 2.15, 1.75),
				"rot_y": 0.25,
			},
			{
				"id": "street_cam_mid",
				"pole_pos": Vector3(3.6, 0.0, 1.45),
				"cam_pos": Vector3(3.6, 2.15, 1.75),
				"rot_y": -0.20,
			},
			{
				"id": "street_cam_south",
				"pole_pos": Vector3(-5.2, 0.0, 11.45),
				"cam_pos": Vector3(-5.2, 2.15, 11.15),
				"rot_y": PI - 0.30,
			},
		],
		# 室外可破坏道具（pos 为世界坐标 (x, z)，ground_y 决定放置在马路 -0.10 还是人行道/草地 0.0）
		"outdoor_props": [
			# === 停放车辆（南侧路沿停成一排 3 辆便于连环爆炸 + 其余街边车辆，首次被打触发 6 秒车辆警报） ===
			{
				"id": "car_row_west",
				"type": BreakableMaterials.Type.CAR,
				"pos": Vector2(5.8, 9.0),
				"ground_y": -0.10,
				"rot_y": PI * 0.5,
				"color": _PAL.CAR_BLUE,
			},
			{
				"id": "car_shack_front",
				"type": BreakableMaterials.Type.CAR,
				"pos": Vector2(10.5, 9.0),
				"ground_y": -0.10,
				"rot_y": PI * 0.5,
				"color": _PAL.CAR_RED,
			},
			{
				"id": "car_row_east",
				"type": BreakableMaterials.Type.CAR,
				"pos": Vector2(15.2, 9.0),
				"ground_y": -0.10,
				"rot_y": PI * 0.5,
				"color": _PAL.CAR_GREEN,
			},
			{
				"id": "car_store_curb",
				"type": BreakableMaterials.Type.CAR,
				"pos": Vector2(11.0, 3.4),
				"ground_y": -0.10,
				"rot_y": -PI * 0.5,
				"color": _PAL.CAR_BLUE,
			},
			{
				"id": "car_boss_curb",
				"type": BreakableMaterials.Type.CAR,
				"pos": Vector2(-9.5, 3.4),
				"ground_y": -0.10,
				"rot_y": PI * 0.5,
				"color": _PAL.CAR_WHITE,
			},
			{
				"id": "car_south_road",
				"type": BreakableMaterials.Type.CAR,
				"pos": Vector2(-8.3, 15.2),
				"ground_y": -0.10,
				"rot_y": 0.0,
				"color": _PAL.CAR_GREEN,
			},
			{
				"id": "car_back_lot",
				"type": BreakableMaterials.Type.CAR,
				"pos": Vector2(15.0, -18.5),
				"ground_y": 0.0,
				"rot_y": PI * 0.5,
				"color": _PAL.CAR_YELLOW,
			},
			# === 木栅栏（一碰就断） ===
			{"type": BreakableMaterials.Type.FENCE, "pos": Vector2(-27.8, -0.8), "ground_y": 0.0, "rot_y": 0.0},
			{"type": BreakableMaterials.Type.FENCE, "pos": Vector2(-18.2, -0.8), "ground_y": 0.0, "rot_y": 0.0},
			{"type": BreakableMaterials.Type.FENCE, "pos": Vector2(-14.2, -0.8), "ground_y": 0.0, "rot_y": 0.0},
			{"type": BreakableMaterials.Type.FENCE, "pos": Vector2(-6.5, -0.8), "ground_y": 0.0, "rot_y": 0.0},
			{"type": BreakableMaterials.Type.FENCE, "pos": Vector2(-28.5, 13.4), "ground_y": 0.0, "rot_y": 0.0},
			{"type": BreakableMaterials.Type.FENCE, "pos": Vector2(-24.0, 13.4), "ground_y": 0.0, "rot_y": 0.0},
			{"type": BreakableMaterials.Type.FENCE, "pos": Vector2(-19.5, 13.4), "ground_y": 0.0, "rot_y": 0.0},
			{"type": BreakableMaterials.Type.FENCE, "pos": Vector2(-2.2, 15.2), "ground_y": 0.0, "rot_y": PI * 0.5},
			{"type": BreakableMaterials.Type.FENCE, "pos": Vector2(-2.2, 19.6), "ground_y": 0.0, "rot_y": PI * 0.5},
			# === 路灯 ===
			{"type": BreakableMaterials.Type.STREET_LAMP, "pos": Vector2(-26.0, 1.45), "ground_y": 0.0, "rot_y": 0.0},
			{"type": BreakableMaterials.Type.STREET_LAMP, "pos": Vector2(-4.0, 1.45), "ground_y": 0.0, "rot_y": 0.0},
			{"type": BreakableMaterials.Type.STREET_LAMP, "pos": Vector2(18.5, 1.45), "ground_y": 0.0, "rot_y": 0.0},
			{"type": BreakableMaterials.Type.STREET_LAMP, "pos": Vector2(-22.0, 11.45), "ground_y": 0.0, "rot_y": PI},
			{"type": BreakableMaterials.Type.STREET_LAMP, "pos": Vector2(6.0, 11.45), "ground_y": 0.0, "rot_y": PI},
			{"type": BreakableMaterials.Type.STREET_LAMP, "pos": Vector2(24.0, 11.45), "ground_y": 0.0, "rot_y": PI},
			# === 自动售货机（砸开掉钱和饮料罐） ===
			{"type": BreakableMaterials.Type.VENDING_MACHINE, "pos": Vector2(5.8, -1.8), "ground_y": 0.0, "rot_y": 0.0},
			{"type": BreakableMaterials.Type.VENDING_MACHINE, "pos": Vector2(19.2, -1.8), "ground_y": 0.0, "rot_y": 0.0},
			{"type": BreakableMaterials.Type.VENDING_MACHINE, "pos": Vector2(-16.6, 15.2), "ground_y": 0.0, "rot_y": PI * 0.5},
			# === 垃圾桶 ===
			{"type": BreakableMaterials.Type.TRASH_CAN, "pos": Vector2(-20.5, 0.8), "ground_y": 0.0, "rot_y": 0.0},
			{"type": BreakableMaterials.Type.TRASH_CAN, "pos": Vector2(8.0, 0.9), "ground_y": 0.0, "rot_y": 0.0},
			{"type": BreakableMaterials.Type.TRASH_CAN, "pos": Vector2(21.4, 0.8), "ground_y": 0.0, "rot_y": 0.0},
			{"type": BreakableMaterials.Type.TRASH_CAN, "pos": Vector2(-16.2, 12.1), "ground_y": 0.0, "rot_y": 0.0},
			{"type": BreakableMaterials.Type.TRASH_CAN, "pos": Vector2(1.2, 12.1), "ground_y": 0.0, "rot_y": 0.0},
			# === 街边长椅 ===
			{"type": BreakableMaterials.Type.BENCH, "pos": Vector2(-11.0, 0.4), "ground_y": 0.0, "rot_y": 0.0},
			{"type": BreakableMaterials.Type.BENCH, "pos": Vector2(-26.5, 16.5), "ground_y": 0.0, "rot_y": 0.0},
			{"type": BreakableMaterials.Type.BENCH, "pos": Vector2(-21.5, 19.5), "ground_y": 0.0, "rot_y": PI * 0.5},
			# === 邮筒 ===
			{"type": BreakableMaterials.Type.MAILBOX, "pos": Vector2(-24.8, 0.9), "ground_y": 0.0, "rot_y": 0.0},
			{"type": BreakableMaterials.Type.MAILBOX, "pos": Vector2(16.8, 0.9), "ground_y": 0.0, "rot_y": 0.0},
			{"type": BreakableMaterials.Type.MAILBOX, "pos": Vector2(-5.8, 17.0), "ground_y": 0.0, "rot_y": -PI * 0.5},
		],
		# 室外巡逻点（补充进警察全图巡逻列表）
		"outdoor_patrol_points": [
			Vector3(-18.0, -0.10, 6.2),
			Vector3(-2.0, -0.10, 6.2),
			Vector3(14.0, -0.10, 6.2),
			Vector3(-11.0, -0.10, 15.5),
			Vector3(3.0, 0.0, -8.5),
			Vector3(24.0, 0.0, -17.0),
		],
	}


static func _get_convenience_store_data() -> Dictionary:
	# 便利店（15m × 11m）：石膏墙、正面一整排大玻璃窗、多排货架、收银台、金属冷柜
	return {
		"name": "便利店",
		"bounds": Rect2(-7.5, -5.5, 15.0, 11.0),
		"rooms": [
			{
				"id": "store_main",
				"name": "便利店卖场",
				"rect": Rect2(-7.5, -2.2, 15.0, 7.7),
				"floor_type": "tile",
				"light_shadow": false,
			},
			{
				"id": "store_back",
				"name": "便利店库房",
				"rect": Rect2(-7.5, -5.5, 15.0, 3.3),
				"floor_type": "concrete",
				"light_shadow": false,
			},
		],
		"walls": [
			{
				"id": "outer_n",
				"is_outer": true,
				"wall_mat": "plaster",
				"outward_dir": Vector3(0.0, 0.0, -1.0),
				"orientation": "horizontal",
				"pos": -5.5,
				"from": -7.5,
				"to": 7.5,
				"extend_ends": true,
				"always_low": false,
				"openings": [
					{"id": "back_door", "kind": "door", "center": 4.2, "width": 1.6},
				],
			},
			{
				"id": "outer_s",
				"is_outer": true,
				"wall_mat": "plaster",
				"outward_dir": Vector3(0.0, 0.0, 1.0),
				"orientation": "horizontal",
				"pos": 5.5,
				"from": -7.5,
				"to": 7.5,
				"extend_ends": true,
				"always_low": true,
				"openings": [
					{"id": "win_front_1", "kind": "window", "center": -5.3, "width": 2.4, "height": 2.1},
					{"id": "win_front_2", "kind": "window", "center": -2.4, "width": 2.4, "height": 2.1},
					{"id": "front_door", "kind": "door", "center": 0.0, "width": 1.8},
					{"id": "win_front_3", "kind": "window", "center": 2.4, "width": 2.4, "height": 2.1},
					{"id": "win_front_4", "kind": "window", "center": 5.3, "width": 2.4, "height": 2.1},
				],
			},
			{
				"id": "outer_w",
				"is_outer": true,
				"wall_mat": "plaster",
				"outward_dir": Vector3(-1.0, 0.0, 0.0),
				"orientation": "vertical",
				"pos": -7.5,
				"from": -5.5,
				"to": 5.5,
				"inset_ends": true,
				"always_low": false,
				"openings": [],
			},
			{
				"id": "outer_e",
				"is_outer": true,
				"wall_mat": "plaster",
				"outward_dir": Vector3(1.0, 0.0, 0.0),
				"orientation": "vertical",
				"pos": 7.5,
				"from": -5.5,
				"to": 5.5,
				"inset_ends": true,
				"always_low": false,
				"openings": [],
			},
			{
				"id": "inner_storage",
				"is_outer": false,
				"wall_mat": "plaster",
				"orientation": "horizontal",
				"pos": -2.2,
				"from": -7.5,
				"to": 7.5,
				"inset_ends": true,
				"always_low": false,
				"openings": [
					{"id": "door_storage", "kind": "door", "center": 0.0, "width": 1.8},
				],
			},
		],
		"furniture": [
			# 4 排商品货架（一撞散一地）
			{"id": "shelf_1", "type": BreakableMaterials.Type.SHELF, "pos": Vector2(-4.4, 2.7), "rot_y": 0.0},
			{"id": "shelf_2", "type": BreakableMaterials.Type.SHELF, "pos": Vector2(-4.4, 0.2), "rot_y": 0.0},
			{"id": "shelf_3", "type": BreakableMaterials.Type.SHELF, "pos": Vector2(4.2, 2.7), "rot_y": 0.0},
			{"id": "shelf_4", "type": BreakableMaterials.Type.SHELF, "pos": Vector2(4.2, 0.2), "rot_y": 0.0},
			# 收银台（砸开喷金币）
			{"id": "register_main", "type": BreakableMaterials.Type.REGISTER, "pos": Vector2(0.0, 2.6), "rot_y": 0.0},
			# 2 台金属冷柜（会凹、砸烂掉食物）
			{
				"id": "cooler_w",
				"type": BreakableMaterials.Type.METAL,
				"pos": Vector2(-5.4, -1.4),
				"rot_y": 0.0,
				"size": Vector3(1.35, 1.85, 0.72),
			},
			{
				"id": "cooler_e",
				"type": BreakableMaterials.Type.METAL,
				"pos": Vector2(5.4, -1.4),
				"rot_y": 0.0,
				"size": Vector3(1.35, 1.85, 0.72),
			},
			# 库房木货架与玻璃箱
			{"type": BreakableMaterials.Type.WOOD, "pos": Vector2(-4.5, -4.5), "rot_y": 0.0, "size": Vector3(1.8, 1.7, 0.5)},
			{"type": BreakableMaterials.Type.GLASS, "pos": Vector2(1.5, -4.4), "rot_y": 0.0},
		],
		"cameras": [
			{"id": "cam_store", "pos": Vector3(0.0, 2.15, -1.8), "rot_y": 0.0},
		],
	}


static func _get_site_shack_data() -> Dictionary:
	# 工地板房（18m × 7m，3 间相连临时板房，内外全石膏墙，沿 Z_local = -0.5 可一路连撞 4 面墙！）
	return {
		"name": "工地板房",
		"bounds": Rect2(-9.0, -3.5, 18.0, 7.0),
		"rooms": [
			{"id": "shack_w", "name": "板房西间", "rect": Rect2(-9.0, -3.5, 6.0, 7.0), "floor_type": "wood", "light_shadow": false},
			{"id": "shack_m", "name": "板房中厅", "rect": Rect2(-3.0, -3.5, 6.0, 7.0), "floor_type": "wood", "light_shadow": false},
			{"id": "shack_e", "name": "板房东间", "rect": Rect2(3.0, -3.5, 6.0, 7.0), "floor_type": "wood", "light_shadow": false},
		],
		"walls": [
			{
				"id": "outer_n",
				"is_outer": true,
				"wall_mat": "plaster",
				"outward_dir": Vector3(0.0, 0.0, -1.0),
				"orientation": "horizontal",
				"pos": -3.5,
				"from": -9.0,
				"to": 9.0,
				"extend_ends": true,
				"always_low": false,
				"openings": [
					{"id": "door_shack_w", "kind": "door", "center": -6.0, "width": 1.6},
					{"id": "door_shack_e", "kind": "door", "center": 6.0, "width": 1.6},
				],
			},
			{
				"id": "outer_s",
				"is_outer": true,
				"wall_mat": "plaster",
				"outward_dir": Vector3(0.0, 0.0, 1.0),
				"orientation": "horizontal",
				"pos": 3.5,
				"from": -9.0,
				"to": 9.0,
				"extend_ends": true,
				"always_low": true,
				"openings": [],
			},
			{
				"id": "outer_w",
				"is_outer": true,
				"wall_mat": "plaster",
				"outward_dir": Vector3(-1.0, 0.0, 0.0),
				"orientation": "vertical",
				"pos": -9.0,
				"from": -3.5,
				"to": 3.5,
				"inset_ends": true,
				"always_low": false,
				"openings": [],
			},
			{
				"id": "outer_e",
				"is_outer": true,
				"wall_mat": "plaster",
				"outward_dir": Vector3(1.0, 0.0, 0.0),
				"orientation": "vertical",
				"pos": 9.0,
				"from": -3.5,
				"to": 3.5,
				"inset_ends": true,
				"always_low": false,
				"openings": [],
			},
			{
				"id": "inner_1",
				"is_outer": false,
				"wall_mat": "plaster",
				"orientation": "vertical",
				"pos": -3.0,
				"from": -3.5,
				"to": 3.5,
				"inset_ends": true,
				"always_low": false,
				"openings": [
					{"id": "door_s1", "kind": "door", "center": 2.1, "width": 1.5},
				],
			},
			{
				"id": "inner_2",
				"is_outer": false,
				"wall_mat": "plaster",
				"orientation": "vertical",
				"pos": 3.0,
				"from": -3.5,
				"to": 3.5,
				"inset_ends": true,
				"always_low": false,
				"openings": [
					{"id": "door_s2", "kind": "door", "center": 2.1, "width": 1.5},
				],
			},
		],
		"furniture": [
			# 摆放在各间南北两侧，中间 Z_local = -0.5 留出畅通连撞石膏墙爽线
			{"type": BreakableMaterials.Type.BLUEPRINT_TABLE, "pos": Vector2(-6.0, 1.8), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.BUCKET, "pos": Vector2(-7.8, -2.1), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.WOOD, "pos": Vector2(-4.2, -2.6), "rot_y": 0.0, "size": Vector3(1.4, 1.5, 0.45)},
			{"type": BreakableMaterials.Type.BLUEPRINT_TABLE, "pos": Vector2(0.0, -2.1), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.BUCKET, "pos": Vector2(-1.4, 1.9), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.BUCKET, "pos": Vector2(1.4, 1.9), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.BLUEPRINT_TABLE, "pos": Vector2(6.0, 1.8), "rot_y": 0.0},
			{"type": BreakableMaterials.Type.WOOD, "pos": Vector2(7.6, -2.3), "rot_y": PI * 0.5, "size": Vector3(1.4, 1.5, 0.45)},
			{"type": BreakableMaterials.Type.BUCKET, "pos": Vector2(4.4, -2.1), "rot_y": 0.0},
			# 工地板房炸药箱（可引爆，砸开给 1~2 颗炸弹补给）
			{"id": "shack_dynamite_w", "type": BreakableMaterials.Type.DYNAMITE_CRATE, "pos": Vector2(-6.0, -2.0), "rot_y": 0.0},
			{"id": "shack_dynamite_e", "type": BreakableMaterials.Type.DYNAMITE_CRATE, "pos": Vector2(5.8, -2.0), "rot_y": 0.15},
		],
		"cameras": [],
	}


static func _get_garage_data() -> Dictionary:
	# 车库（9.5m × 9.5m）：红砖墙 + 正面大金属卷帘门（HP 8，撞上会凹），里面一辆车 + 工具架
	return {
		"name": "车库",
		"bounds": Rect2(-4.75, -4.75, 9.5, 9.5),
		"rooms": [
			{"id": "garage_bay", "name": "车库主间", "rect": Rect2(-4.75, -4.75, 9.5, 9.5), "floor_type": "concrete", "light_shadow": false},
		],
		"walls": [
			{
				"id": "outer_n",
				"is_outer": true,
				"wall_mat": "brick",
				"outward_dir": Vector3(0.0, 0.0, -1.0),
				"orientation": "horizontal",
				"pos": -4.75,
				"from": -4.75,
				"to": 4.75,
				"extend_ends": true,
				"always_low": false,
				"openings": [],
			},
			{
				"id": "outer_s",
				"is_outer": true,
				"wall_mat": "brick",
				"outward_dir": Vector3(0.0, 0.0, 1.0),
				"orientation": "horizontal",
				"pos": 4.75,
				"from": -4.75,
				"to": 4.75,
				"extend_ends": true,
				"always_low": true,
				"openings": [
					{"id": "garage_shutter", "kind": "shutter", "center": 0.0, "width": 4.6, "height": 2.2},
				],
			},
			{
				"id": "outer_w",
				"is_outer": true,
				"wall_mat": "brick",
				"outward_dir": Vector3(-1.0, 0.0, 0.0),
				"orientation": "vertical",
				"pos": -4.75,
				"from": -4.75,
				"to": 4.75,
				"inset_ends": true,
				"always_low": false,
				"openings": [
					{"id": "garage_side_door", "kind": "door", "center": -2.2, "width": 1.6},
				],
			},
			{
				"id": "outer_e",
				"is_outer": true,
				"wall_mat": "brick",
				"outward_dir": Vector3(1.0, 0.0, 0.0),
				"orientation": "vertical",
				"pos": 4.75,
				"from": -4.75,
				"to": 4.75,
				"inset_ends": true,
				"always_low": false,
				"openings": [],
			},
		],
		"furniture": [
			{
				"id": "garage_car",
				"type": BreakableMaterials.Type.CAR,
				"pos": Vector2(0.0, 0.2),
				"rot_y": 0.0,
				"color": _PAL.CAR_YELLOW,
			},
			{
				"type": BreakableMaterials.Type.WOOD,
				"pos": Vector2(3.6, -2.5),
				"rot_y": -PI * 0.5,
				"size": Vector3(1.8, 1.8, 0.5),
			},
			{
				"type": BreakableMaterials.Type.METAL,
				"pos": Vector2(-3.2, -3.6),
				"rot_y": 0.0,
				"size": Vector3(1.1, 1.5, 0.6),
			},
			{"type": BreakableMaterials.Type.BUCKET, "pos": Vector2(-3.4, 2.6), "rot_y": 0.0},
			# 车库煤气罐架子（可引爆，砸开给 1~2 颗炸弹补给）
			{"id": "garage_gas_e", "type": BreakableMaterials.Type.GAS_CANISTER, "pos": Vector2(3.4, 0.2), "rot_y": -PI * 0.5},
			{"id": "garage_gas_se", "type": BreakableMaterials.Type.GAS_CANISTER, "pos": Vector2(3.4, 3.1), "rot_y": -PI * 0.5},
		],
		"cameras": [],
	}
