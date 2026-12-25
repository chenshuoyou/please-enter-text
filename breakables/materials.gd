class_name BreakableMaterials
extends RefCounted

# 3D 可破坏材质的集中参数表（尺寸单位为米：宽×高×深，含动静值 noise_hit / noise_break）

enum Type {
	GLASS,
	WOOD,
	METAL,
	CLOTH,
	ELECTRIC,
	SAFE,
	WINDOW,
	CAMERA,
	WALL_PLASTER,
	WALL_BRICK,
	WALL_METAL,
	SHELF,
	REGISTER,
	CAR,
	POLICE_CAR,
	FENCE,
	STREET_LAMP,
	TRASH_CAN,
	BENCH,
	MAILBOX,
	VENDING_MACHINE,
	BLUEPRINT_TABLE,
	BUCKET,
	GAS_CANISTER,
	DYNAMITE_CRATE,
	FUEL_PUMP,
	WOOD_CRATE,
	WALL_CONCRETE,
	NEWS_VAN,
	MOTO,
}


static func get_spec(mat_type: int) -> Dictionary:
	match mat_type:
		Type.GLASS:
			return {
				"name": "玻璃柜",
				"size": Vector3(0.9, 1.2, 0.5),
				"max_hp": 3,
				"hit_coins": 5,
				"break_coins": 60,
				"is_big": false,
				"mass": 1.4,
				"lock_tilt": true,
				"hit_sfx": "glass_hit",
				"break_sfx": "glass_break",
				"noise_hit": 14.0,
				"noise_break": 45.0,
			}
		Type.WOOD:
			return {
				"name": "书架",
				"size": Vector3(1.8, 2.0, 0.4),
				"max_hp": 5,
				"hit_coins": 4,
				"break_coins": 90,
				"is_big": true,
				"mass": 2.6,
				"lock_tilt": false, # 书架不锁 X/Z 旋转，被打狠了会倒下砸坏周围家具
				"hit_sfx": "wood_hit",
				"break_sfx": "wood_break",
				"noise_hit": 8.0,
				"noise_break": 26.0,
			}
		Type.METAL:
			return {
				"name": "冰箱",
				"size": Vector3(0.8, 1.8, 0.75),
				"max_hp": 7,
				"hit_coins": 6,
				"break_coins": 150,
				"is_big": true,
				"mass": 3.6,
				"lock_tilt": true,
				"hit_sfx": "metal_hit",
				"break_sfx": "metal_break",
				"noise_hit": 12.0,
				"noise_break": 38.0,
			}
		Type.CLOTH:
			return {
				"name": "沙发",
				"size": Vector3(2.0, 0.8, 0.9),
				"max_hp": 4,
				"hit_coins": 3,
				"break_coins": 70,
				"is_big": false,
				"mass": 2.0,
				"lock_tilt": true,
				"hit_sfx": "cloth_hit",
				"break_sfx": "cloth_break",
				"noise_hit": 3.0,
				"noise_break": 10.0,
			}
		Type.ELECTRIC:
			# 矮柜 1.2×0.5×0.45 + 电视 1.0×0.6×0.12 合并为整体（总高 1.1m）
			return {
				"name": "电视柜",
				"size": Vector3(1.2, 1.1, 0.45),
				"max_hp": 3,
				"hit_coins": 8,
				"break_coins": 100,
				"is_big": false,
				"mass": 1.8,
				"lock_tilt": true,
				"hit_sfx": "electric_hit",
				"break_sfx": "electric_break",
				"noise_hit": 10.0,
				"noise_break": 32.0,
			}
		Type.SAFE:
			return {
				"name": "保险柜",
				"size": Vector3(0.9, 1.1, 0.8),
				"max_hp": 24,
				"hit_coins": 12,
				"break_coins": 2500,
				"is_big": true,
				"mass": 80.0,
				"lock_tilt": true,
				"hit_sfx": "metal_hit",
				"break_sfx": "metal_break",
				"noise_hit": 22.0,
				"noise_break": 80.0,
			}
		Type.WINDOW:
			return {
				"name": "窗户",
				"size": Vector3(1.8, 1.95, 0.14),
				"max_hp": 2,
				"hit_coins": 5,
				"break_coins": 40,
				"is_big": false,
				"mass": 10.0,
				"lock_tilt": true,
				"hit_sfx": "glass_hit",
				"break_sfx": "glass_break",
				"noise_hit": 18.0,
				"noise_break": 55.0,
			}
		Type.CAMERA:
			return {
				"name": "监控摄像头",
				"size": Vector3(0.34, 0.28, 0.42),
				"max_hp": 1,
				"hit_coins": 0,
				"break_coins": 80,
				"is_big": false,
				"mass": 1.0,
				"lock_tilt": true,
				"hit_sfx": "electric_hit",
				"break_sfx": "electric_break",
				"noise_hit": 6.0,
				"noise_break": 15.0,
			}
		Type.WALL_PLASTER:
			return {
				"name": "石膏内墙",
				"size": Vector3(1.08, 2.6, 0.45),
				"max_hp": 2,
				"hit_coins": 0,
				"break_coins": 15,
				"is_big": false,
				"mass": 20.0,
				"lock_tilt": true,
				"hit_sfx": "wall_plaster_hit",
				"break_sfx": "wall_plaster_break",
				"noise_hit": 10.0,
				"noise_break": 32.0,
			}
		Type.WALL_BRICK:
			return {
				"name": "红砖外墙",
				"size": Vector3(1.08, 2.6, 0.45),
				"max_hp": 6,
				"hit_coins": 0,
				"break_coins": 40,
				"is_big": false,
				"mass": 60.0,
				"lock_tilt": true,
				"hit_sfx": "wall_brick_hit",
				"break_sfx": "wall_brick_break",
				"noise_hit": 16.0,
				"noise_break": 55.0,
			}
		Type.WALL_METAL:
			return {
				"name": "金属卷帘门",
				"size": Vector3(1.15, 2.2, 0.35),
				"max_hp": 8,
				"hit_coins": 0,
				"break_coins": 60,
				"is_big": false,
				"mass": 80.0,
				"lock_tilt": true,
				"hit_sfx": "metal_hit",
				"break_sfx": "metal_break",
				"noise_hit": 20.0,
				"noise_break": 65.0,
			}
		Type.SHELF:
			return {
				"name": "便利店货架",
				"size": Vector3(2.2, 1.55, 0.65),
				"max_hp": 3,
				"hit_coins": 8,
				"break_coins": 110,
				"is_big": false,
				"mass": 1.9,
				"lock_tilt": false,
				"hit_sfx": "wood_hit",
				"break_sfx": "wood_break",
				"noise_hit": 10.0,
				"noise_break": 28.0,
			}
		Type.REGISTER:
			return {
				"name": "收银台",
				"size": Vector3(1.6, 1.15, 0.75),
				"max_hp": 4,
				"hit_coins": 18,
				"break_coins": 320,
				"is_big": true,
				"mass": 3.2,
				"lock_tilt": true,
				"hit_sfx": "electric_hit",
				"break_sfx": "metal_break",
				"noise_hit": 12.0,
				"noise_break": 38.0,
			}
		Type.CAR:
			return {
				"name": "停放车辆",
				"size": Vector3(2.0, 1.4, 4.1),
				"max_hp": 10,
				"hit_coins": 12,
				"break_coins": 420,
				"is_big": true,
				"mass": 26.0,
				"lock_tilt": true,
				"hit_sfx": "metal_hit",
				"break_sfx": "metal_break",
				"noise_hit": 18.0,
				"noise_break": 65.0,
			}
		Type.POLICE_CAR:
			return {
				"name": "警车",
				"size": Vector3(2.05, 1.48, 4.25),
				"max_hp": 12,
				"hit_coins": 15,
				"break_coins": 500,
				"is_big": true,
				"mass": 28.0,
				"lock_tilt": true,
				"hit_sfx": "metal_hit",
				"break_sfx": "metal_break",
				"noise_hit": 20.0,
				"noise_break": 75.0,
			}
		Type.NEWS_VAN:
			return {
				"name": "新闻采访车",
				"size": Vector3(2.20, 2.05, 4.70),
				"max_hp": 14,
				"hit_coins": 25,
				"break_coins": 16000,
				"is_big": true,
				"mass": 32.0,
				"lock_tilt": true,
				"hit_sfx": "metal_hit",
				"break_sfx": "metal_break",
				"noise_hit": 22.0,
				"noise_break": 90.0,
			}
		Type.FENCE:
			return {
				"name": "木栅栏",
				"size": Vector3(2.2, 1.05, 0.16),
				"max_hp": 1,
				"hit_coins": 0,
				"break_coins": 12,
				"is_big": false,
				"mass": 0.9,
				"lock_tilt": false,
				"hit_sfx": "wood_hit",
				"break_sfx": "wood_break",
				"noise_hit": 4.0,
				"noise_break": 10.0,
			}
		Type.STREET_LAMP:
			return {
				"name": "路灯",
				"size": Vector3(0.45, 3.6, 0.45),
				"max_hp": 4,
				"hit_coins": 6,
				"break_coins": 85,
				"is_big": false,
				"mass": 3.0,
				"lock_tilt": false,
				"hit_sfx": "metal_hit",
				"break_sfx": "glass_break",
				"noise_hit": 12.0,
				"noise_break": 35.0,
			}
		Type.TRASH_CAN:
			return {
				"name": "垃圾桶",
				"size": Vector3(0.62, 0.95, 0.62),
				"max_hp": 2,
				"hit_coins": 4,
				"break_coins": 30,
				"is_big": false,
				"mass": 1.1,
				"lock_tilt": false,
				"hit_sfx": "metal_hit",
				"break_sfx": "metal_break",
				"noise_hit": 8.0,
				"noise_break": 22.0,
			}
		Type.BENCH:
			return {
				"name": "长椅",
				"size": Vector3(1.85, 0.85, 0.68),
				"max_hp": 3,
				"hit_coins": 4,
				"break_coins": 45,
				"is_big": false,
				"mass": 1.8,
				"lock_tilt": true,
				"hit_sfx": "wood_hit",
				"break_sfx": "wood_break",
				"noise_hit": 7.0,
				"noise_break": 20.0,
			}
		Type.MAILBOX:
			return {
				"name": "邮筒",
				"size": Vector3(0.56, 1.25, 0.56),
				"max_hp": 3,
				"hit_coins": 5,
				"break_coins": 50,
				"is_big": false,
				"mass": 2.2,
				"lock_tilt": false,
				"hit_sfx": "metal_hit",
				"break_sfx": "metal_break",
				"noise_hit": 10.0,
				"noise_break": 26.0,
			}
		Type.VENDING_MACHINE:
			return {
				"name": "自动售货机",
				"size": Vector3(1.15, 1.92, 0.82),
				"max_hp": 6,
				"hit_coins": 10,
				"break_coins": 260,
				"is_big": true,
				"mass": 4.2,
				"lock_tilt": true,
				"hit_sfx": "metal_hit",
				"break_sfx": "metal_break",
				"noise_hit": 14.0,
				"noise_break": 44.0,
			}
		Type.BLUEPRINT_TABLE:
			return {
				"name": "图纸桌",
				"size": Vector3(1.75, 0.92, 0.95),
				"max_hp": 3,
				"hit_coins": 4,
				"break_coins": 55,
				"is_big": false,
				"mass": 1.6,
				"lock_tilt": true,
				"hit_sfx": "wood_hit",
				"break_sfx": "wood_break",
				"noise_hit": 7.0,
				"noise_break": 20.0,
			}
		Type.BUCKET:
			return {
				"name": "工具水桶",
				"size": Vector3(0.65, 0.62, 0.65),
				"max_hp": 2,
				"hit_coins": 3,
				"break_coins": 25,
				"is_big": false,
				"mass": 0.9,
				"lock_tilt": false,
				"hit_sfx": "metal_hit",
				"break_sfx": "metal_break",
				"noise_hit": 6.0,
				"noise_break": 16.0,
			}
		Type.GAS_CANISTER:
			return {
				"name": "煤气罐架",
				"size": Vector3(1.15, 1.05, 0.56),
				"max_hp": 2,
				"hit_coins": 6,
				"break_coins": 120,
				"is_big": false,
				"mass": 3.4,
				"lock_tilt": true,
				"hit_sfx": "metal_hit",
				"break_sfx": "metal_break",
				"noise_hit": 14.0,
				"noise_break": 40.0,
			}
		Type.DYNAMITE_CRATE:
			return {
				"name": "炸药箱",
				"size": Vector3(0.96, 0.74, 0.74),
				"max_hp": 2,
				"hit_coins": 6,
				"break_coins": 120,
				"is_big": false,
				"mass": 2.4,
				"lock_tilt": true,
				"hit_sfx": "wood_hit",
				"break_sfx": "wood_break",
				"noise_hit": 10.0,
				"noise_break": 36.0,
			}
		Type.FUEL_PUMP:
			return {
				"name": "加油机",
				"size": Vector3(0.92, 1.85, 0.68),
				"max_hp": 2,
				"hit_coins": 10,
				"break_coins": 240,
				"is_big": true,
				"mass": 12.0,
				"lock_tilt": true,
				"hit_sfx": "metal_hit",
				"break_sfx": "metal_break",
				"noise_hit": 18.0,
				"noise_break": 85.0,
			}
		Type.WOOD_CRATE:
			return {
				"name": "木箱",
				"size": Vector3(1.05, 1.0, 1.05),
				"max_hp": 2,
				"hit_coins": 4,
				"break_coins": 45,
				"is_big": false,
				"mass": 1.6,
				"lock_tilt": false,
				"hit_sfx": "wood_hit",
				"break_sfx": "wood_break",
				"noise_hit": 7.0,
				"noise_break": 22.0,
			}
		Type.WALL_CONCRETE:
			return {
				"name": "混凝土墙",
				"size": Vector3(1.08, 2.6, 0.45),
				"max_hp": 12,
				"hit_coins": 0,
				"break_coins": 3600,
				"is_big": false,
				"mass": 120.0,
				"lock_tilt": true,
				"hit_sfx": "wall_concrete_hit",
				"break_sfx": "wall_concrete_break",
				"noise_hit": 22.0,
				"noise_break": 85.0,
			}
		Type.MOTO:
			return {
				"name": "警用摩托",
				"size": Vector3(0.86, 1.05, 2.15),
				"max_hp": 6,
				"hit_coins": 12,
				"break_coins": 12000,
				"is_big": false,
				"mass": 9.5,
				"lock_tilt": true,
				"hit_sfx": "metal_hit",
				"break_sfx": "metal_break",
				"noise_hit": 14.0,
				"noise_break": 45.0,
			}
	return {}
