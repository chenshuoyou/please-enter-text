class_name House01
extends RefCounted

# 第一栋房子纯数据布局（约 30m × 20m，一层 6 区域：卧室/浴室/书房 + 走廊 + 客厅/厨房）
# 北边为 -Z（画面上方），南边为 +Z（前门靠镜头一侧）；以后随机拼房间只需替换本数据表

static func get_data() -> Dictionary:
	return {
		"name": "老板的豪宅 01",
		"bounds": Rect2(-15.0, -10.0, 30.0, 20.0),
		"outdoor_margin": 4.0,
		"player_spawn": Vector3(-8.0, 0.0, 8.2),
		"north_zone_z": -2.0, # Z 小于该值视为进入北排房间（卧室/浴室/书房）
		"rooms": [
			{
				"id": "bedroom",
				"name": "卧室",
				"rect": Rect2(-15.0, -10.0, 11.5, 8.0),
				"floor_type": "carpet_wood",
				"light_shadow": false,
				"is_north": true,
			},
			{
				"id": "bathroom",
				"name": "浴室",
				"rect": Rect2(-3.5, -10.0, 7.0, 8.0),
				"floor_type": "tile",
				"light_shadow": false,
				"is_north": true,
			},
			{
				"id": "study",
				"name": "书房",
				"rect": Rect2(3.5, -10.0, 11.5, 8.0),
				"floor_type": "carpet_wood",
				"light_shadow": true,
				"is_north": true,
			},
			{
				"id": "hallway",
				"name": "走廊",
				"rect": Rect2(-15.0, -2.0, 30.0, 3.0),
				"floor_type": "wood",
				"light_shadow": false,
				"is_north": false,
			},
			{
				"id": "living_room",
				"name": "客厅",
				"rect": Rect2(-15.0, 1.0, 14.0, 9.0),
				"floor_type": "wood",
				"light_shadow": true,
				"is_north": false,
			},
			{
				"id": "kitchen",
				"name": "厨房",
				"rect": Rect2(-1.0, 1.0, 16.0, 9.0),
				"floor_type": "tile",
				"light_shadow": true,
				"is_north": false,
			},
		],
		# 地毯装饰（客厅中央铺一块经典地毯）
		"rugs": [
			{
				"center": Vector3(-7.6, 0.0, 5.5),
				"size": Vector2(5.6, 3.8),
			},
		],
		# 墙体线段（horizontal 表示东西横墙，vertical 表示南北竖墙）
		# extend_ends: 外横墙两端向外多延半个墙厚封角；inset_ends: 其余墙两端向内缩半个墙厚避免重叠闪烁
		"walls": [
			{
				"id": "outer_n",
				"is_outer": true,
				"outward_dir": Vector3(0.0, 0.0, -1.0),
				"orientation": "horizontal",
				"pos": -10.0,
				"from": -15.0,
				"to": 15.0,
				"extend_ends": true,
				"always_low": false,
				"openings": [
					{
						"id": "win_bedroom_n",
						"kind": "window",
						"center": -9.5,
						"width": 1.8,
						"exit_pos": Vector3(-9.5, 0.0, -12.0),
						"exit_label": "卧室窗出口",
					},
					{
						"id": "win_study_n",
						"kind": "window",
						"center": 9.5,
						"width": 1.8,
						"exit_pos": Vector3(9.5, 0.0, -12.0),
						"exit_label": "书房窗出口",
					},
				],
			},
			{
				"id": "outer_s",
				"is_outer": true,
				"outward_dir": Vector3(0.0, 0.0, 1.0),
				"orientation": "horizontal",
				"pos": 10.0,
				"from": -15.0,
				"to": 15.0,
				"extend_ends": true,
				"always_low": true,
				"openings": [
					{
						"id": "front_door",
						"kind": "door",
						"center": -8.0,
						"width": 1.8,
						"has_exit": true,
						"exit_pos": Vector3(-8.0, 0.0, 12.0),
						"exit_label": "前门出口",
					},
				],
			},
			{
				"id": "outer_w",
				"is_outer": true,
				"outward_dir": Vector3(-1.0, 0.0, 0.0),
				"orientation": "vertical",
				"pos": -15.0,
				"from": -10.0,
				"to": 10.0,
				"inset_ends": true,
				"always_low": false,
				"openings": [
					{
						"id": "win_living_w",
						"kind": "window",
						"center": 5.5,
						"width": 1.8,
						"exit_pos": Vector3(-17.0, 0.0, 5.5),
						"exit_label": "客厅窗出口",
					},
				],
			},
			{
				"id": "outer_e",
				"is_outer": true,
				"outward_dir": Vector3(1.0, 0.0, 0.0),
				"orientation": "vertical",
				"pos": 15.0,
				"from": -10.0,
				"to": 10.0,
				"inset_ends": true,
				"always_low": false,
				"openings": [
					{
						"id": "win_study_e",
						"kind": "window",
						"center": -6.0,
						"width": 1.8,
						"exit_pos": Vector3(17.0, 0.0, -6.0),
						"exit_label": "书房东窗出口",
					},
					{
						"id": "back_door",
						"kind": "door",
						"center": 3.2,
						"width": 1.8,
						"has_exit": true,
						"exit_pos": Vector3(17.0, 0.0, 3.2),
						"exit_label": "后门出口",
					},
					{
						"id": "win_kitchen_e",
						"kind": "window",
						"center": 7.6,
						"width": 1.8,
						"exit_pos": Vector3(17.0, 0.0, 7.6),
						"exit_label": "厨房窗出口",
					},
				],
			},
			{
				"id": "inner_hall_n",
				"orientation": "horizontal",
				"pos": -2.0,
				"from": -15.0,
				"to": 15.0,
				"inset_ends": true,
				"always_low": false,
				"openings": [
					{"id": "door_bedroom", "kind": "door", "center": -9.5, "width": 1.6},
					{"id": "door_bathroom", "kind": "door", "center": 0.0, "width": 1.6},
					{"id": "door_study", "kind": "door", "center": 9.5, "width": 1.6},
				],
			},
			{
				"id": "inner_hall_s",
				"orientation": "horizontal",
				"pos": 1.0,
				"from": -15.0,
				"to": 15.0,
				"inset_ends": true,
				"always_low": false,
				"openings": [
					{"id": "door_living", "kind": "door", "center": -8.0, "width": 1.6},
					{"id": "door_kitchen", "kind": "door", "center": 7.0, "width": 1.6},
				],
			},
			{
				"id": "inner_bed_bath",
				"orientation": "vertical",
				"pos": -3.5,
				"from": -10.0,
				"to": -2.0,
				"inset_ends": true,
				"always_low": false,
				"openings": [],
			},
			{
				"id": "inner_bath_study",
				"orientation": "vertical",
				"pos": 3.5,
				"from": -10.0,
				"to": -2.0,
				"inset_ends": true,
				"always_low": false,
				"openings": [],
			},
			{
				"id": "inner_living_kitchen",
				"orientation": "vertical",
				"pos": -1.0,
				"from": 1.0,
				"to": 10.0,
				"inset_ends": true,
				"always_low": false,
				"openings": [],
			},
		],
		# 15 件常规家具（每间 2~4 件）+ 1 个书房大奖保险柜
		# pos 为地面坐标 (x, z)，Y 高度由家具自身高度的一半自动抬起
		"furniture": [
			# === 客厅（4 件） ===
			{
				"room": "living_room",
				"type": BreakableMaterials.Type.CLOTH,
				"pos": Vector2(-5.4, 5.5),
				"rot_y": PI * 0.5,
			},
			{
				"room": "living_room",
				"type": BreakableMaterials.Type.ELECTRIC,
				"pos": Vector2(-2.1, 5.5),
				"rot_y": -PI * 0.5,
			},
			{
				"room": "living_room",
				"type": BreakableMaterials.Type.GLASS,
				"pos": Vector2(-12.2, 2.3),
				"rot_y": 0.0,
			},
			{
				"room": "living_room",
				"type": BreakableMaterials.Type.WOOD,
				"pos": Vector2(-12.4, 8.6),
				"rot_y": 0.0,
				"size": Vector3(1.6, 1.4, 0.45), # 矮宽客厅边柜变体
			},
			# === 厨房（4 件） ===
			{
				"room": "kitchen",
				"type": BreakableMaterials.Type.METAL,
				"pos": Vector2(1.2, 2.2),
				"rot_y": 0.0,
			},
			{
				"room": "kitchen",
				"type": BreakableMaterials.Type.GLASS,
				"pos": Vector2(11.0, 2.2),
				"rot_y": 0.0,
				"size": Vector3(1.3, 1.1, 0.5), # 橱柜变体
			},
			{
				"room": "kitchen",
				"type": BreakableMaterials.Type.GLASS,
				"pos": Vector2(6.5, 8.6),
				"rot_y": PI,
				"size": Vector3(1.2, 1.0, 0.5),
			},
			{
				"room": "kitchen",
				"type": BreakableMaterials.Type.WOOD,
				"pos": Vector2(0.7, 6.8),
				"rot_y": PI * 0.5,
				"size": Vector3(1.5, 1.5, 0.45), # 厨房储物架变体
			},
			# === 卧室（3 件） ===
			{
				"room": "bedroom",
				"type": BreakableMaterials.Type.WOOD,
				"pos": Vector2(-13.7, -6.5),
				"rot_y": PI * 0.5,
				"size": Vector3(1.9, 1.6, 0.55), # 衣柜变体
			},
			{
				"room": "bedroom",
				"type": BreakableMaterials.Type.CLOTH,
				"pos": Vector2(-5.8, -7.8),
				"rot_y": 0.0,
				"size": Vector3(2.2, 0.75, 1.25), # 大床软榻变体
			},
			{
				"room": "bedroom",
				"type": BreakableMaterials.Type.ELECTRIC,
				"pos": Vector2(-5.8, -3.2),
				"rot_y": PI,
			},
			# === 浴室（2 件） ===
			{
				"room": "bathroom",
				"type": BreakableMaterials.Type.GLASS,
				"pos": Vector2(-2.0, -8.4),
				"rot_y": 0.0,
				"size": Vector3(1.0, 1.4, 0.5), # 淋浴玻璃柜
			},
			{
				"room": "bathroom",
				"type": BreakableMaterials.Type.GLASS,
				"pos": Vector2(1.9, -8.4),
				"rot_y": 0.0,
				"size": Vector3(1.1, 1.0, 0.5), # 洗漱玻璃柜
			},
			# === 书房（2 件常规家具 + 1 个老板的保险柜 ★） ===
			{
				"room": "study",
				"type": BreakableMaterials.Type.WOOD,
				"pos": Vector2(5.6, -8.8),
				"rot_y": 0.0,
			},
			{
				"room": "study",
				"type": BreakableMaterials.Type.CLOTH,
				"pos": Vector2(5.1, -4.6),
				"rot_y": PI * 0.5,
				"size": Vector3(1.6, 0.8, 0.85),
			},
			{
				"id": "boss_safe",
				"room": "study",
				"type": BreakableMaterials.Type.SAFE,
				"pos": Vector2(12.8, -8.4),
				"rot_y": 0.0,
			},
		],
		# 墙上监控摄像头（客厅、走廊、书房各一个）
		"cameras": [
			{
				"id": "cam_living",
				"room": "living_room",
				"pos": Vector3(-4.0, 2.15, 1.42),
				"rot_y": 0.0,
			},
			{
				"id": "cam_hallway",
				"room": "hallway",
				"pos": Vector3(3.2, 2.15, -1.58),
				"rot_y": 0.0,
			},
			{
				"id": "cam_study",
				"room": "study",
				"pos": Vector3(7.4, 2.15, -9.58),
				"rot_y": 0.0,
			},
		],
	}
