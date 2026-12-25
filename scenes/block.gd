extends Node3D

# 开放大地图生存肉鸽主场景（M4-1）：
# - 按 CityGenerator.generate(seed) 程序化生成 210m × 150m 的 3×3 开放城市（支持 --seed=数字）
# - 玩家出生在中央十字路口 (0, -0.10, 0)，彻底取消撤离出口，血量归零才被捕结算
# - 3×3 = 9 块独立 NavigationRegion3D 分块导航：砸穿墙/窗只异步重烘焙所在分块，边缘自动无缝拼接
# - 距离裁剪：距玩家 >60m 关闭远景楼灯，配合远距警察回收保 30 警同屏 60 FPS

const BreakableScript = preload("res://breakables/breakable.gd")
const BuildingBuilderScript = preload("res://world/building_builder.gd")
const CutawayWallsScript = preload("res://world/cutaway_walls.gd")
const WallPanelScript = preload("res://world/wall_panel.gd")
const ResultScreenScript = preload("res://ui/result_screen.gd")
const ItemChoiceUIScript = preload("res://ui/item_choice_ui.gd")
const AutoplayScript = preload("res://tools/autoplay.gd")
const PoliceDirectorScript = preload("res://police/police_director.gd")
const BuildingLifecycleScript = preload("res://world/building_lifecycle.gd")
const NewsDirectorScript = preload("res://game/news_director.gd")
const NewsScreenScript = preload("res://world/news_screen.gd")
const MaodieBossScript = preload("res://boss/maodie_boss.gd")
const TextbookBossScript = preload("res://boss/textbook_boss.gd")
const PoincareChoiceUIScript = preload("res://ui/poincare_choice_ui.gd")
const PauseMenuScript = preload("res://shop/pause_menu.gd")

signal whimsical_spawned(boss: Node3D, kind: String)
signal wall_panel_broken(panel: WallPanelScript, hole_pos: Vector3, building_id: String)
signal car_alarm_triggered(car: Breakable, world_pos: Vector3)
signal player_building_changed(building_id: String, building_name: String)

@onready var player: Player = $Player
@onready var camera: Camera3D = $Camera3D
@onready var hud: CanvasLayer = $HUD

var _city_seed: int = 0
var _city_data: Dictionary = {}
var _building_builder: BuildingBuilder = null
var _buildings: Array[Dictionary] = []
var _building_chunk_map: Dictionary = {} # building_id -> chunk_idx
var _current_building_id: String = ""
var _current_building_name: String = "街头"

var _marks_layer: Node3D = null
var _debris_layer: Node3D = null
var _vfx_layer: Node3D = null
var _breakables_layer: Node3D = null
var _popup_layer: Node3D = null
var _visuals_layer: Node3D = null
var _police_layer: Node3D = null
var _workers_layer: Node3D = null
var _bombs_layer: Node3D = null
var _world_ground_body: StaticBody3D = null

# 3×3 分块导航状态
var _nav_chunks: Array[Dictionary] = []
var nav_rebake_count: int = 0
var last_nav_bake_ms: float = 0.0
var last_nav_bake_chunk_name: String = "初始全图"

var _cutaway_walls: CutawayWalls = null
var _result_screen: ResultScreen = null
var _item_choice_ui: ItemChoiceUI = null
var _poincare_ui: PoincareChoiceUI = null
var _pause_menu: PauseMenu = null
var _birthday_prompt: Node = null
var _zeroing_snapshot: Dictionary = {}
var _police_director: PoliceDirector = null
var _building_lifecycle: BuildingLifecycle = null
var _news_director: NewsDirector = null
var _news_screens: Array[NewsScreen] = []
var _active_maodie_boss: MaodieBoss = null
var _active_textbook_boss: Node3D = null
var _maodie_pending_spawn_pos: Vector3 = Vector3.ZERO
var _shared_wall_mats: Dictionary = {}

var _wall_panels: Array[WallPanelScript] = []
var _panel_cameras: Dictionary = {} # panel_instance_id -> Array[Breakable]
var _all_cameras: Array[Breakable] = []
var _window_records: Dictionary = {} # unique_window_id -> {"blocker": StaticBody3D, "building_id": String, "chunk_idx": int}
var _all_patrol_points: Array[Vector3] = []
var broken_wall_count: int = 0
var explosion_count: int = 0

var _cull_timer: float = 0.0
var _cam_focus: Vector3 = Vector3.ZERO
var _cam_lookahead: Vector3 = Vector3.ZERO
var _cam_offset: Vector3 = Vector3.ZERO
var _cam_pitch_rad: float = 0.0
var _cam_current_dist: float = 20.5
var _caught_sequence_active: bool = false
var _last_tick_usec: int = 0
var _env_nodes: Dictionary = {}
var _stage_flow: StageFlow = null
var _stage_continuing: bool = false

var _cli_enable_autoplay: bool = false
var _cli_autoplay_mode: String = "survival"
var _cli_fight: String = "" # 试玩：--fight=nailong / maodie
var _cli_fight_phase: int = 1
var _cli_shot_dir: String = ""
var _cli_force_gold: bool = false
var _cli_fast_wanted: bool = false
var _cli_fast_rebuild: bool = false
var _cli_all_weapons: bool = false
var _cli_force_evolve: bool = false
var _cli_give_fish: bool = false
var _restart_hold: float = 0.0
var _cli_dodge_branch: String = ""
var _cli_dodge_pick_test: bool = false
var _cli_force_spawn: Array[String] = []


## 要赶在子节点（主角、界面）准备好之前决定玩哪种模式，它们的贴图画法要看这个
func _enter_tree() -> void:
	_parse_cli_args()
	_stage_continuing = _setup_stage_run()


func _ready() -> void:
	_last_tick_usec = Time.get_ticks_usec()
	GameSettings.ensure_loaded_and_applied(get_tree())
	var continuing: bool = _stage_continuing
	StageLayout.apply_tuning(StageRun.active)
	_city_data = StageLayout.generate(_city_seed, StageRun.skin()) if StageRun.active else CityGenerator.generate(_city_seed)
	_building_builder = BuildingBuilderScript.new()

	FX.reset_state()
	if not continuing:
		RunState.start_new_run()
	else:
		RunState.resume_stage()
	Investigation.reset_for_run(_city_data["player_spawn"])
	if StageRun.active:
		Investigation.begin_stage(StageRun.carry.get("investigation", {}), StageRun.level_floor(), StageRun.level_cap())
	if _cli_fast_wanted:
		Investigation.fast_wanted = true
		Investigation.fast_investigation = true
	if _cli_force_gold and RunState.build != null:
		RunState.build.force_first_gold_reversed = true
	if _cli_give_fish and not _cli_enable_autoplay and RunState.build != null:
		RunState.build.add_weapon("fish", 1)

	print(
		"[City] 生成地图 seed=%d | 建筑=%d 栋 | 室外道具=%d 件 | 刷警点=%d 个" % [
			_city_seed,
			(_city_data["buildings"] as Array).size(),
			(_city_data["outdoor_props"] as Array).size(),
			(_city_data["road_spawn_spots"] as Array).size(),
		]
	)

	_build_layers_and_nav_chunks()
	_build_environment_and_lights()
	_build_street_ground_and_perimeter()
	_build_all_buildings()
	_build_street_cameras()
	_spawn_outdoor_props()
	_bake_navigation_initial()
	_place_player_at_spawn()
	_setup_police_director()
	_setup_building_lifecycle()
	_setup_news_director_and_screens()
	if is_instance_valid(_police_director) and is_instance_valid(_news_director):
		_police_director.set_news_director(_news_director)
	_setup_camera()
	_setup_ui_and_signals()
	_update_distance_culling()

	FX.register_scene_refs(camera, _marks_layer, _debris_layer, _vfx_layer, _popup_layer, _bombs_layer)
	if not FX.explosion_occurred.is_connected(_on_explosion_occurred):
		FX.explosion_occurred.connect(_on_explosion_occurred)
	if _cutaway_walls != null:
		_cutaway_walls.set_building_scoped(true)
		_cutaway_walls.set_active_building(_current_building_id)
		_cutaway_walls.set_target(player)
		_cutaway_walls.snap_to_target()

	if _cli_enable_autoplay:
		var auto_node: Node = preload("res://tools/nailong_autoplay.gd").new() if _cli_autoplay_mode.begins_with("nailong") or _cli_autoplay_mode == "birthday" else AutoplayScript.new()
		auto_node.name = "Autoplay"
		# 先 setup 再 add_child：autoplay 的 _ready 依赖 setup 传入的 player/world
		auto_node.call("setup", player, _cli_shot_dir, self, _cli_autoplay_mode)
		add_child(auto_node)
	if _cli_fight != "" and not _cli_enable_autoplay:
		var fight: Node = preload("res://tools/fight_launcher.gd").new()
		fight.name = "FightLauncher"
		fight.call("setup", self, player, _cli_fight, _cli_fight_phase)
		add_child(fight)
	_setup_birthday()
	if StageRun.active:
		_stage_flow = StageFlow.new()
		_stage_flow.name = "StageFlow"
		add_child(_stage_flow)
		_stage_flow.setup(self, player, camera, _env_nodes, continuing)


## 决定这次是「画中世界」还是旧的大地图，返回是不是接着上一幅画
func _setup_stage_run() -> bool:
	if StageRun.take_continue():
		_city_seed = int(StageRun.resume.get("seed", _city_seed)) # 从存档回来的，还是那张地图
		return true
	if BossTry.active:
		StageRun.set_mode("story")
		StageRun.start(String(BossTry.cur()["world"]))
		return false
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var want: bool = not _cli_enable_autoplay and _cli_fight == ""
	var world_id: String = ""
	var idx: int = 0
	for arg: String in args:
		if arg == "--open":
			want = false
		elif arg == "--stage":
			want = true
		elif arg.begins_with("--world="):
			want = true
			world_id = arg.trim_prefix("--world=")
		elif arg.begins_with("--mode="): # 自检：--mode=endless 或 --mode=custom:n=3,hp=50
			var bits: PackedStringArray = arg.trim_prefix("--mode=").split(":")
			var r: Dictionary = {}
			if bits.size() > 1:
				for kv: String in bits[1].split(","):
					r[kv.get_slice("=", 0)] = int(kv.get_slice("=", 1))
			StageRun.set_mode(bits[0], r)
		elif arg.begins_with("--stage-index="):
			want = true
			idx = clampi(int(arg.trim_prefix("--stage-index=")), 0, 99)
	if want:
		var gift: String = StageRun.first_reward
		StageRun.start(StageRun.take_first() if world_id == "" else world_id, idx)
		if world_id == "" and gift != "":
			StageRun.reward = gift
		StageRun.first_reward = ""
	else:
		StageRun.stop()
	return false


func _exit_tree() -> void:
	if RunState.run_finished.is_connected(_on_run_finished):
		RunState.run_finished.disconnect(_on_run_finished)
	if FX.explosion_occurred.is_connected(_on_explosion_occurred):
		FX.explosion_occurred.disconnect(_on_explosion_occurred)


func _parse_cli_args() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		args = OS.get_cmdline_args()
	var has_seed: bool = false
	for arg: String in args:
		if arg == "--autoplay":
			_cli_enable_autoplay = true
			_cli_autoplay_mode = "survival"
		elif arg.begins_with("--autoplay="):
			_cli_enable_autoplay = true
			_cli_autoplay_mode = arg.substr("--autoplay=".length()).strip_edges().to_lower()
		elif arg.begins_with("--shot="):
			_cli_shot_dir = arg.substr("--shot=".length()).strip_edges()
		elif arg.begins_with("--seed="):
			var raw_seed: String = arg.substr("--seed=".length()).strip_edges()
			if raw_seed.is_valid_int():
				_city_seed = int(raw_seed)
				has_seed = true
			else:
				_city_seed = abs(raw_seed.hash())
				has_seed = true
		elif arg.begins_with("--fight="):
			_cli_fight = arg.substr("--fight=".length()).strip_edges().to_lower()
		elif arg.begins_with("--fight-phase="):
			_cli_fight_phase = int(arg.substr("--fight-phase=".length()))
		elif arg == "--force-gold":
			_cli_force_gold = true
		elif arg == "--fast-wanted" or arg == "--fast-investigation":
			_cli_fast_wanted = true
		elif arg == "--fast-rebuild":
			_cli_fast_rebuild = true
		elif arg == "--all-weapons":
			_cli_all_weapons = true
		elif arg == "--force-evolve":
			_cli_force_evolve = true
		elif arg == "--give-fish":
			_cli_give_fish = true
		elif arg.begins_with("--dodge-branch="):
			_cli_dodge_branch = arg.substr("--dodge-branch=".length()).strip_edges().to_lower()
		elif arg == "--dodge-pick-test":
			_cli_dodge_pick_test = true
		elif arg.begins_with("--force-spawn="):
			var raw_fs: String = arg.substr("--force-spawn=".length()).strip_edges()
			for tok: String in raw_fs.split(",", false):
				var cleaned: String = tok.strip_edges().to_lower()
				if not cleaned.is_empty():
					_cli_force_spawn.append(cleaned)

	if not has_seed:
		randomize()
		_city_seed = randi() & 0x7fffffff


func _build_layers_and_nav_chunks() -> void:
	_visuals_layer = Node3D.new()
	_visuals_layer.name = "CityVisuals"
	add_child(_visuals_layer)

	_marks_layer = Node3D.new()
	_marks_layer.name = "MarksLayer"
	add_child(_marks_layer)

	_debris_layer = Node3D.new()
	_debris_layer.name = "DebrisLayer"
	add_child(_debris_layer)

	_vfx_layer = Node3D.new()
	_vfx_layer.name = "VFXLayer"
	add_child(_vfx_layer)

	_breakables_layer = Node3D.new()
	_breakables_layer.name = "BreakablesLayer"
	add_child(_breakables_layer)

	_police_layer = Node3D.new()
	_police_layer.name = "PoliceLayer"
	add_child(_police_layer)

	_workers_layer = Node3D.new()
	_workers_layer.name = "WorkersLayer"
	add_child(_workers_layer)

	_bombs_layer = Node3D.new()
	_bombs_layer.name = "BombsLayer"
	add_child(_bombs_layer)

	_popup_layer = Node3D.new()
	_popup_layer.name = "PopupLayer"
	add_child(_popup_layer)

	_cutaway_walls = CutawayWallsScript.new()
	_cutaway_walls.name = "CutawayWalls"
	add_child(_cutaway_walls)

	# 整张地图无缝物理基底与隐形外围墙（不挂在任意分块下，避免分块边界出现物理接缝）
	_world_ground_body = StaticBody3D.new()
	_world_ground_body.name = "WorldGroundPhysics"
	_world_ground_body.collision_layer = 1
	_world_ground_body.collision_mask = 0
	var ground_phys := PhysicsMaterial.new()
	ground_phys.friction = 0.60
	ground_phys.bounce = 0.12
	_world_ground_body.physics_material_override = ground_phys
	add_child(_world_ground_body)

	# 3×3 = 9 块独立 NavigationRegion3D
	_nav_chunks.clear()
	var chunks_data: Array = _city_data["chunks"] as Array
	for ch_var: Variant in chunks_data:
		var ch: Dictionary = ch_var as Dictionary
		var idx: int = int(ch["idx"])
		var ch_name: String = String(ch["name"])
		var rect: Rect2 = ch["rect"] as Rect2

		var region := NavigationRegion3D.new()
		region.name = "NavChunk_%d_%d" % [int(ch["cx"]), int(ch["cz"])]
		add_child(region)
		region.bake_finished.connect(_on_chunk_nav_bake_finished.bind(idx))

		var col_body := StaticBody3D.new()
		col_body.name = "ChunkColliders_%d" % idx
		col_body.collision_layer = 1
		col_body.collision_mask = 0
		col_body.physics_material_override = ground_phys
		region.add_child(col_body)

		# 仅用于导航烘焙的延展马路底板（layer 512，不参与玩家/碎块物理碰撞，确保分块边缘向外延伸不被 Recast 侵蚀）
		var nav_floor_body := StaticBody3D.new()
		nav_floor_body.name = "ChunkNavFloor_%d" % idx
		nav_floor_body.collision_layer = 512
		nav_floor_body.collision_mask = 0
		var road_y: float = float(_city_data.get("road_y", Tuning.BLOCK_ROAD_Y))
		var pad: float = 2.0
		_add_collider(
			nav_floor_body,
			Vector3(rect.size.x + pad * 2.0, 1.0, rect.size.y + pad * 2.0),
			Vector3(rect.position.x + rect.size.x * 0.5, road_y - 0.5, rect.position.y + rect.size.y * 0.5)
		)
		region.add_child(nav_floor_body)

		_nav_chunks.append({
			"idx": idx,
			"name": ch_name,
			"rect": rect,
			"region": region,
			"colliders": col_body,
			"dirty": false,
			"cooldown": 0.0,
			"bake_start_usec": 0,
		})


func _build_environment_and_lights() -> void:
	_env_nodes = EnvironmentBuilder.build_base_environment(self, Palette.VOID_BG, Tuning.BLOCK_SUN_SHADOW_DISTANCE)


func _build_street_ground_and_perimeter() -> void:
	var bounds: Rect2 = _city_data["bounds"] as Rect2
	var road_y: float = float(_city_data.get("road_y", Tuning.BLOCK_ROAD_Y))
	var bw: float = bounds.size.x
	var bd: float = bounds.size.y
	var cx: float = bounds.position.x + bw * 0.5
	var cz: float = bounds.position.y + bd * 0.5

	# 1. 整张城市无接缝马路物理底板（y = -0.10）
	_add_collider(_world_ground_body, Vector3(bw + 4.0, 1.0, bd + 4.0), Vector3(cx, road_y - 0.5, cz))

	# 2. 柏油马路视觉 + 黄色车道虚线 + 十字路口斑马线
	var asphalt_mat := StandardMaterial3D.new()
	asphalt_mat.albedo_texture = ProcTextures.get_asphalt_texture()
	asphalt_mat.roughness = 0.90

	var line_mat := StandardMaterial3D.new()
	line_mat.albedo_color = Palette.ROAD_LINE
	line_mat.roughness = 0.72

	var xwalk_mat := StandardMaterial3D.new()
	xwalk_mat.albedo_color = Palette.ROAD_CROSSWALK
	xwalk_mat.roughness = 0.78

	var sdef: Dictionary = StageRun.def() if StageRun.active else {}
	var recolor: bool = StageRun.active and StageRun.skin() != "real"
	if recolor:
		_flat_mat(asphalt_mat, sdef["road"])
		_flat_mat(line_mat, sdef["lane"])
	var roads: Array = _city_data.get("roads", [])
	for r_var: Variant in roads:
		if not (r_var is Dictionary):
			continue
		var r_info: Dictionary = r_var as Dictionary
		var rect: Rect2 = r_info["rect"] as Rect2
		var r_mat: StandardMaterial3D = asphalt_mat.duplicate() as StandardMaterial3D
		r_mat.uv1_scale = Vector3(rect.size.x * 0.25, rect.size.y * 0.25, 1.0)
		var r_inst := MeshInstance3D.new()
		r_inst.name = "Road_%s" % String(r_info.get("id", "road"))
		var plane := PlaneMesh.new()
		plane.size = rect.size
		r_inst.mesh = plane
		r_inst.position = Vector3(rect.position.x + rect.size.x * 0.5, road_y, rect.position.y + rect.size.y * 0.5)
		r_inst.material_override = r_mat
		_visuals_layer.add_child(r_inst)

		if r_info.has("lane_z"):
			var lz: float = float(r_info["lane_z"])
			var x_cur: float = rect.position.x + 3.0
			while x_cur < rect.end.x - 3.0:
				var mid_x: float = x_cur + 1.4
				# 避开十字交叉口中心
				if (absf(mid_x) < rect.size.x * 0.5 - 8.0) if StageRun.active else (absf(mid_x - (-35.0)) > 9.4 and absf(mid_x - 35.0) > 9.4 and absf(mid_x) > 4.2):
					_add_flat_strip(Vector2(2.8, 0.20), Vector3(mid_x, road_y + 0.008, lz), line_mat)
				x_cur += 6.0
		elif r_info.has("lane_x"):
			var lx: float = float(r_info["lane_x"])
			var z_cur: float = rect.position.y + 3.0
			while z_cur < rect.end.y - 3.0:
				var mid_z: float = z_cur + 1.4
				if StageRun.active or (absf(mid_z - (-25.0)) > 9.4 and absf(mid_z - 25.0) > 9.4 and absf(mid_z) > 4.2):
					_add_flat_strip(Vector2(0.20, 2.8), Vector3(lx, road_y + 0.008, mid_z), line_mat)
				z_cur += 6.0

	# 中央十字路口四向斑马线（让出生点一眼就有街头交叉口辨识度）
	var cross: Array = [] if StageRun.active else [-5.4, 5.4]
	for sx: float in cross:
		for s_i: int in range(5):
			var sz: float = -2.6 + float(s_i) * 1.3
			_add_flat_strip(Vector2(2.0, 0.50), Vector3(sx, road_y + 0.009, sz), xwalk_mat)
	for sz: float in cross:
		for s_i: int in range(5):
			var sx: float = -2.6 + float(s_i) * 1.3
			_add_flat_strip(Vector2(0.50, 2.0), Vector3(sx, road_y + 0.009, sz), xwalk_mat)

	# 3. 院子草地与沙土场地（y = 0.0）
	var yards: Array = _city_data.get("yards", [])
	for y_var: Variant in yards:
		if not (y_var is Dictionary):
			continue
		var y_info: Dictionary = y_var as Dictionary
		var rect: Rect2 = y_info["rect"] as Rect2
		var kind: String = String(y_info.get("kind", "grass"))
		var y_inst := MeshInstance3D.new()
		y_inst.name = "Yard_%s" % kind
		var plane := PlaneMesh.new()
		plane.size = rect.size
		y_inst.mesh = plane
		y_inst.position = Vector3(rect.position.x + rect.size.x * 0.5, 0.0, rect.position.y + rect.size.y * 0.5)
		var y_mat := StandardMaterial3D.new()
		y_mat.albedo_texture = ProcTextures.get_dirt_texture() if kind == "dirt" else ProcTextures.get_grass_texture()
		y_mat.uv1_scale = Vector3(rect.size.x * 0.22, rect.size.y * 0.22, 1.0)
		y_mat.roughness = 0.94
		if recolor:
			_flat_mat(y_mat, sdef["dirt"] if kind == "dirt" else sdef["yard"])
		y_inst.material_override = y_mat
		_visuals_layer.add_child(y_inst)

	# 4. 人行道水泥板（y = 0.002）
	var sw_base_mat := StandardMaterial3D.new()
	sw_base_mat.albedo_texture = ProcTextures.get_sidewalk_texture()
	sw_base_mat.roughness = 0.86
	if recolor:
		_flat_mat(sw_base_mat, sdef["walk"])

	var sidewalks: Array = _city_data.get("sidewalks", [])
	for sw_var: Variant in sidewalks:
		if not (sw_var is Rect2):
			continue
		var rect: Rect2 = sw_var as Rect2
		var sw_mat: StandardMaterial3D = sw_base_mat.duplicate() as StandardMaterial3D
		sw_mat.uv1_scale = Vector3(rect.size.x * 0.35, rect.size.y * 0.35, 1.0)
		var sw_inst := MeshInstance3D.new()
		sw_inst.name = "Sidewalk"
		var plane := PlaneMesh.new()
		plane.size = rect.size
		sw_inst.mesh = plane
		sw_inst.position = Vector3(rect.position.x + rect.size.x * 0.5, 0.002, rect.position.y + rect.size.y * 0.5)
		sw_inst.material_override = sw_mat
		_visuals_layer.add_child(sw_inst)

	# 5. 12 块抬高 0.1m 的地块物理碰撞 + 临路边缘路沿石与平缓坡道（挂入各自所属分块）
	var curb_mat := StandardMaterial3D.new()
	curb_mat.albedo_color = Palette.CURB_STONE
	curb_mat.roughness = 0.82
	if recolor:
		_flat_mat(curb_mat, sdef["curb"])
	var step_h: float = absf(road_y)
	var curb_h: float = step_h + 0.01
	var curb_y: float = road_y + curb_h * 0.5

	var slabs: Array = _city_data.get("land_slabs", [])
	for slab_var: Variant in slabs:
		if not (slab_var is Dictionary):
			continue
		var slab: Dictionary = slab_var as Dictionary
		var r: Rect2 = slab["rect"] as Rect2
		var ch_idx: int = int(slab["chunk_idx"])
		var ch_col: StaticBody3D = (_nav_chunks[ch_idx]["colliders"]) as StaticBody3D

		_add_collider(
			ch_col,
			Vector3(r.size.x, step_h, r.size.y),
			Vector3(r.position.x + r.size.x * 0.5, road_y + step_h * 0.5, r.position.y + r.size.y * 0.5)
		)

		var mid_x: float = r.position.x + r.size.x * 0.5
		var mid_z: float = r.position.y + r.size.y * 0.5
		if bool(slab["has_curb_n"]):
			_add_box_mesh(_visuals_layer, Vector3(r.size.x, curb_h, 0.20), Vector3(mid_x, curb_y, r.position.y + 0.08), curb_mat)
			_add_curb_ramp(ch_col, Vector3(mid_x, road_y, r.position.y), Vector3(r.size.x, 0.0, 0.0), Vector3(0.0, 0.0, -1.0), step_h)
		if bool(slab["has_curb_s"]):
			_add_box_mesh(_visuals_layer, Vector3(r.size.x, curb_h, 0.20), Vector3(mid_x, curb_y, r.end.y - 0.08), curb_mat)
			_add_curb_ramp(ch_col, Vector3(mid_x, road_y, r.end.y), Vector3(r.size.x, 0.0, 0.0), Vector3(0.0, 0.0, 1.0), step_h)
		if bool(slab["has_curb_w"]):
			_add_box_mesh(_visuals_layer, Vector3(0.20, curb_h, r.size.y), Vector3(r.position.x + 0.08, curb_y, mid_z), curb_mat)
			_add_curb_ramp(ch_col, Vector3(r.position.x, road_y, mid_z), Vector3(0.0, 0.0, r.size.y), Vector3(-1.0, 0.0, 0.0), step_h)
		if bool(slab["has_curb_e"]):
			_add_box_mesh(_visuals_layer, Vector3(0.20, curb_h, r.size.y), Vector3(r.end.x - 0.08, curb_y, mid_z), curb_mat)
			_add_curb_ramp(ch_col, Vector3(r.end.x, road_y, mid_z), Vector3(0.0, 0.0, r.size.y), Vector3(1.0, 0.0, 0.0), step_h)

	# 6. 四周绿篱围栏 + 12m 高隐形边界墙
	_build_perimeter_hedges_and_walls(bounds)

	# 7. 草丛、野花、灌木、斑马线、停车线、井盖等装饰
	StreetDressing.build(_visuals_layer, _city_data, road_y)


func _add_curb_ramp(
	parent_body: StaticBody3D,
	edge_bottom_center: Vector3,
	span_vec: Vector3,
	into_road_dir: Vector3,
	drop_h: float
) -> void:
	var run_d: float = 0.30
	var ramp_len: float = sqrt(drop_h * drop_h + run_d * run_d)
	var tilt: float = atan2(drop_h, run_d)
	var thick: float = 0.10
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	var is_horiz: bool = absf(span_vec.x) > absf(span_vec.z)
	if is_horiz:
		shape.size = Vector3(absf(span_vec.x), thick, ramp_len)
		col.position = Vector3(
			edge_bottom_center.x,
			edge_bottom_center.y + drop_h * 0.5 - thick * 0.5 * cos(tilt),
			edge_bottom_center.z + into_road_dir.z * (run_d * 0.5)
		)
		col.rotation = Vector3(tilt * into_road_dir.z, 0.0, 0.0)
	else:
		shape.size = Vector3(ramp_len, thick, absf(span_vec.z))
		col.position = Vector3(
			edge_bottom_center.x + into_road_dir.x * (run_d * 0.5),
			edge_bottom_center.y + drop_h * 0.5 - thick * 0.5 * cos(tilt),
			edge_bottom_center.z
		)
		col.rotation = Vector3(0.0, 0.0, -tilt * into_road_dir.x)
	col.shape = shape
	parent_body.add_child(col)


func _build_perimeter_hedges_and_walls(bounds: Rect2) -> void:
	var hedge_mat := StandardMaterial3D.new()
	hedge_mat.albedo_color = Palette.HEDGE_DARK
	hedge_mat.roughness = 0.92
	var hedge_top_mat := StandardMaterial3D.new()
	hedge_top_mat.albedo_color = Palette.HEDGE_LIGHT
	hedge_top_mat.roughness = 0.88

	var bw: float = bounds.size.x
	var bd: float = bounds.size.y
	var cx: float = bounds.position.x + bw * 0.5
	var cz: float = bounds.position.y + bd * 0.5

	if StageRun.active:
		_build_picture_frame(bounds)
	# 沿外圈 8 个街区外缘铺设绿篱（在主干道出口留空，由隐形边界墙拦截）
	var h_segs: Array = [] if StageRun.active else [
		Vector2(-104.5, -40.0),
		Vector2(-30.0, 30.0),
		Vector2(40.0, 104.5),
	]
	for seg: Vector2 in h_segs:
		var seg_len: float = seg.y - seg.x
		var seg_mid: float = (seg.x + seg.y) * 0.5
		_add_hedge_strip(Vector3(seg_len, 1.35, 0.7), Vector3(seg_mid, 0.675, bounds.position.y + 0.35), hedge_mat, hedge_top_mat)
		_add_hedge_strip(Vector3(seg_len, 1.35, 0.7), Vector3(seg_mid, 0.675, bounds.end.y - 0.35), hedge_mat, hedge_top_mat)

	var v_segs: Array = [] if StageRun.active else [
		Vector2(-74.5, -30.0),
		Vector2(-20.0, 20.0),
		Vector2(30.0, 74.5),
	]
	for seg: Vector2 in v_segs:
		var seg_len: float = seg.y - seg.x
		var seg_mid: float = (seg.x + seg.y) * 0.5
		_add_hedge_strip(Vector3(0.7, 1.35, seg_len), Vector3(bounds.position.x + 0.35, 0.675, seg_mid), hedge_mat, hedge_top_mat)
		_add_hedge_strip(Vector3(0.7, 1.35, seg_len), Vector3(bounds.end.x - 0.35, 0.675, seg_mid), hedge_mat, hedge_top_mat)

	# 4 面 12m 高隐形边界墙（防玩家炸弹跳或碎块掉出 210×150 城市）
	var wall_h: float = 12.0
	var wall_t: float = 1.0
	_add_collider(_world_ground_body, Vector3(bw + wall_t * 2.0, wall_h, wall_t), Vector3(cx, wall_h * 0.5 - 0.2, bounds.position.y - wall_t * 0.5))
	_add_collider(_world_ground_body, Vector3(bw + wall_t * 2.0, wall_h, wall_t), Vector3(cx, wall_h * 0.5 - 0.2, bounds.end.y + wall_t * 0.5))
	_add_collider(_world_ground_body, Vector3(wall_t, wall_h, bd), Vector3(bounds.position.x - wall_t * 0.5, wall_h * 0.5 - 0.2, cz))
	_add_collider(_world_ground_body, Vector3(wall_t, wall_h, bd), Vector3(bounds.end.x + wall_t * 0.5, wall_h * 0.5 - 0.2, cz))


func _flat_mat(m: StandardMaterial3D, col: Color) -> void:
	m.albedo_texture = null
	m.albedo_color = col


## 整张地图就是一幅画，边上围一圈金色画框
func _build_picture_frame(bounds: Rect2) -> void:
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color("#c9952f")
	gold.metallic = 0.25
	gold.roughness = 0.45
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("#7a4a1c")
	dark.roughness = 0.6
	var c: Vector2 = bounds.get_center()
	for s: float in [-1.0, 1.0]:
		var z: float = c.y + s * bounds.size.y * 0.5
		var x: float = c.x + s * bounds.size.x * 0.5
		_add_box_mesh(_visuals_layer, Vector3(bounds.size.x + 5.0, 1.5, 2.0), Vector3(c.x, 0.55, z + s * 1.2), gold)
		_add_box_mesh(_visuals_layer, Vector3(bounds.size.x + 1.0, 0.7, 0.5), Vector3(c.x, 0.15, z), dark)
		_add_box_mesh(_visuals_layer, Vector3(bounds.size.x + 6.4, 0.9, 0.8), Vector3(c.x, 0.35, z + s * 2.5), dark)
		_add_box_mesh(_visuals_layer, Vector3(2.0, 1.5, bounds.size.y + 5.0), Vector3(x + s * 1.2, 0.55, c.y), gold)
		_add_box_mesh(_visuals_layer, Vector3(0.5, 0.7, bounds.size.y + 1.0), Vector3(x, 0.15, c.y), dark)
		_add_box_mesh(_visuals_layer, Vector3(0.8, 0.9, bounds.size.y + 6.4), Vector3(x + s * 2.5, 0.35, c.y), dark)
		for t: float in [-1.0, 1.0]:
			var corner: MeshInstance3D = _add_box_mesh(_visuals_layer, Vector3(3.4, 2.0, 3.4), Vector3(x + s * 1.2, 0.7, c.y + t * (bounds.size.y * 0.5 + 1.2)), gold)
			corner.rotation.y = PI * 0.25


func _add_hedge_strip(box_size: Vector3, pos: Vector3, base_mat: Material, top_mat: Material) -> void:
	_add_box_mesh(_visuals_layer, box_size, pos, base_mat)
	_add_box_mesh(
		_visuals_layer,
		Vector3(box_size.x * 0.96, 0.22, box_size.z * 0.92),
		pos + Vector3(0.0, box_size.y * 0.5 + 0.08, 0.0),
		top_mat
	)
	var ch_idx: int = _chunk_idx_at(pos)
	var ch_col: StaticBody3D = (_nav_chunks[ch_idx]["colliders"]) as StaticBody3D
	_add_collider(ch_col, Vector3(box_size.x, 2.2, box_size.z), Vector3(pos.x, 1.1, pos.z))


func _build_all_buildings() -> void:
	_buildings.clear()
	_building_chunk_map.clear()
	_wall_panels.clear()
	_all_cameras.clear()
	_panel_cameras.clear()
	_window_records.clear()
	_all_patrol_points.clear()

	_shared_wall_mats = _building_builder.create_shared_wall_materials()
	var shared_mats: Dictionary = _shared_wall_mats
	if HouseSkin.active():
		HouseSkin.apply_walls(shared_mats)
	elif StageRun.active:
		for k: String in shared_mats:
			var wm: StandardMaterial3D = shared_mats[k] as StandardMaterial3D
			var tint: Color = StageRun.def()["wall"]
			wm.albedo_color = Color(wm.albedo_color.r * tint.r, wm.albedo_color.g * tint.g, wm.albedo_color.b * tint.b)
	var shadow_budget: Array = [Tuning.BLOCK_MAX_SHADOW_LAMPS]

	var b_list: Array = _city_data.get("buildings", [])
	for b_var: Variant in b_list:
		if not (b_var is Dictionary):
			continue
		var b_cfg: Dictionary = b_var as Dictionary
		var b_data: Dictionary = b_cfg["data"] as Dictionary
		var b_offset: Vector3 = b_cfg["offset"]
		var chunk_idx: int = clampi(int(b_cfg.get("chunk_idx", _chunk_idx_at(b_offset))), 0, _nav_chunks.size() - 1)
		var chunk_region: NavigationRegion3D = (_nav_chunks[chunk_idx]["region"]) as NavigationRegion3D

		var context: Dictionary = {
			"visuals_layer": _visuals_layer,
			"breakables_layer": _breakables_layer,
			"nav_region": chunk_region,
			"cutaway_walls": _cutaway_walls,
			"lights_parent": self,
			"shadow_lamps_remaining": shadow_budget,
			"shared_mats": shared_mats,
			"on_panel_broken": Callable(self, "_on_wall_panel_broken"),
			"on_panel_damaged": Callable(self, "_on_wall_panel_damaged"),
			"on_window_broken": Callable(self, "_on_window_broken"),
			"on_car_alarm": Callable(self, "_on_car_alarm_triggered"),
		}
		var rec: Dictionary = _building_builder.build_building(b_cfg, b_data, b_offset, context)
		_buildings.append(rec)
		_building_chunk_map[String(rec["id"])] = chunk_idx

		for p_var: Variant in rec["panels"]:
			if p_var is WallPanelScript:
				_wall_panels.append(p_var as WallPanelScript)
		for cam_var: Variant in rec["cameras"]:
			if cam_var is Breakable:
				_all_cameras.append(cam_var as Breakable)
		var pc: Dictionary = rec["panel_cameras"] as Dictionary
		for pid: Variant in pc.keys():
			_panel_cameras[pid] = pc[pid]
		var wr: Dictionary = rec["window_records"] as Dictionary
		for wid: Variant in wr.keys():
			var w_rec: Dictionary = wr[wid] as Dictionary
			w_rec["chunk_idx"] = chunk_idx
			_window_records[wid] = w_rec
		for rc_var: Variant in rec["room_centers"]:
			if rc_var is Vector3:
				_all_patrol_points.append(rc_var as Vector3)

	var outdoor_pts: Array = _city_data.get("outdoor_patrol_points", [])
	for pt_var: Variant in outdoor_pts:
		if pt_var is Vector3:
			_all_patrol_points.append(pt_var as Vector3)


func _build_street_cameras() -> void:
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Palette.POLE_DARK
	pole_mat.metallic = 0.35
	pole_mat.roughness = 0.65

	var street_cams: Array = _city_data.get("street_cameras", [])
	for c_var: Variant in street_cams:
		if not (c_var is Dictionary):
			continue
		var c_info: Dictionary = c_var as Dictionary
		var pole_pos: Vector3 = c_info["pole_pos"]
		var cam_pos: Vector3 = c_info["cam_pos"]
		var cid: String = String(c_info.get("id", "street_cam"))

		var pole_mesh := MeshInstance3D.new()
		pole_mesh.name = "UtilityPole_%s" % cid
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.11
		cyl.bottom_radius = 0.14
		cyl.height = 4.4
		cyl.radial_segments = 10
		pole_mesh.mesh = cyl
		pole_mesh.position = pole_pos + Vector3(0.0, 2.2, 0.0)
		pole_mesh.material_override = pole_mat
		_visuals_layer.add_child(pole_mesh)
		_add_box_mesh(_visuals_layer, Vector3(1.4, 0.12, 0.12), pole_pos + Vector3(0.0, 4.15, 0.0), pole_mat)

		var ch_idx: int = _chunk_idx_at(pole_pos)
		var ch_col: StaticBody3D = (_nav_chunks[ch_idx]["colliders"]) as StaticBody3D
		_add_collider(ch_col, Vector3(0.32, 4.4, 0.32), pole_pos + Vector3(0.0, 2.2, 0.0))

		var cam_b: Breakable = BreakableScript.new()
		cam_b.custom_id = cid
		cam_b.name = "Camera_%s" % cid
		cam_b.position = cam_pos
		cam_b.rotation.y = float(c_info.get("rot_y", 0.0))
		cam_b.init_material(BreakableMaterials.Type.CAMERA)
		_breakables_layer.add_child(cam_b)
		_all_cameras.append(cam_b)


func _spawn_outdoor_props() -> void:
	var props: Array = _city_data.get("outdoor_props", [])
	for idx: int in range(props.size()):
		var p_var: Variant = props[idx]
		if not (p_var is Dictionary):
			continue
		var item: Dictionary = p_var as Dictionary
		var mat_type: int = int(item["type"])
		var spec: Dictionary = BreakableMaterials.get_spec(mat_type)
		var size_override: Vector3 = item.get("size", Vector3.ZERO)
		var actual_size: Vector3 = size_override if size_override != Vector3.ZERO else (spec["size"] as Vector3)
		var pos_2d: Vector2 = item["pos"]
		var gy: float = float(item.get("ground_y", 0.0))
		var color_ov: Color = item.get("color", Color.TRANSPARENT)

		var b: Breakable = BreakableScript.new()
		if item.has("id"):
			b.custom_id = String(item["id"])
			b.name = "Prop_%s" % b.custom_id
		else:
			b.name = "Prop_%d" % idx
		b.position = Vector3(pos_2d.x, gy + actual_size.y * 0.5, pos_2d.y)
		b.rotation.y = float(item.get("rot_y", 0.0))
		b.init_material(mat_type, size_override, color_ov)
		if mat_type == BreakableMaterials.Type.CAR:
			b.car_alarm_triggered.connect(_on_car_alarm_triggered)
		if item.has("skin"):
			StageProps.dress(b, String(item["skin"]), idx)
		if bool(item.get("tree", false)):
			b.setup_as_tree()
		elif StageRun.active and mat_type == BreakableMaterials.Type.FENCE:
			b.mass = 26.0 # 围栏立得稳，走路蹭不倒，一砸就碎
		_breakables_layer.add_child(b)


func _bake_navigation_initial() -> void:
	# 调大边缘拼接容差，确保 3×3 相邻分块边界自动无缝联通
	var w3d: World3D = get_world_3d()
	if w3d != null:
		NavigationServer3D.map_set_edge_connection_margin(w3d.navigation_map, Tuning.NAV_EDGE_CONNECTION_MARGIN)

	var total_start_usec: int = Time.get_ticks_usec()
	var border: float = Tuning.NAV_CHUNK_BORDER_SIZE
	for ch: Dictionary in _nav_chunks:
		var rect: Rect2 = ch["rect"] as Rect2
		var region: NavigationRegion3D = ch["region"] as NavigationRegion3D
		var nav_mesh := NavigationMesh.new()
		nav_mesh.agent_radius = Tuning.NAV_AGENT_RADIUS
		nav_mesh.agent_height = Tuning.PLAYER_HEIGHT
		nav_mesh.agent_max_climb = 0.3 # 0.1 的整数倍，兼容 0.1m 路沿
		nav_mesh.agent_max_slope = 45.0
		nav_mesh.cell_size = Tuning.NAV_CELL_SIZE
		nav_mesh.cell_height = Tuning.NAV_CELL_HEIGHT
		nav_mesh.border_size = border
		# 外扩 border_size，经 Recast 边缘缩进后输出网格恰好贴合 rect 精确边界
		nav_mesh.filter_baking_aabb = AABB(
			Vector3(rect.position.x - border, -2.0, rect.position.y - border),
			Vector3(rect.size.x + border * 2.0, 8.0, rect.size.y + border * 2.0)
		)
		nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
		nav_mesh.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
		nav_mesh.geometry_collision_mask = 1 | 512
		region.navigation_mesh = nav_mesh
		region.bake_navigation_mesh(false)

	last_nav_bake_ms = float(Time.get_ticks_usec() - total_start_usec) / 1000.0
	last_nav_bake_chunk_name = "全图9块初始化"
	print("[NavMesh] 3×3 分块导航初始化完成（9块），总耗时 %.1f ms" % last_nav_bake_ms)


func _chunk_idx_at(world_pos: Vector3) -> int:
	var cx: int = clampi(int(floorf((world_pos.x + Tuning.CITY_HALF_WIDTH) / Tuning.CITY_CHUNK_WIDTH)), 0, 2)
	var cz: int = clampi(int(floorf((world_pos.z + Tuning.CITY_HALF_DEPTH) / Tuning.CITY_CHUNK_DEPTH)), 0, 2)
	return cz * 3 + cx


func _request_chunk_nav_rebake(chunk_idx: int) -> void:
	if chunk_idx < 0 or chunk_idx >= _nav_chunks.size():
		return
	var ch: Dictionary = _nav_chunks[chunk_idx]
	var region: NavigationRegion3D = ch["region"] as NavigationRegion3D
	if not is_instance_valid(region):
		return
	if float(ch["cooldown"]) <= 0.0 and not region.is_baking():
		_trigger_chunk_nav_rebake_now(chunk_idx)
	else:
		ch["dirty"] = true


func _trigger_chunk_nav_rebake_now(chunk_idx: int) -> void:
	var ch: Dictionary = _nav_chunks[chunk_idx]
	var region: NavigationRegion3D = ch["region"] as NavigationRegion3D
	if not is_instance_valid(region) or region.is_baking():
		ch["dirty"] = true
		return
	ch["dirty"] = false
	ch["cooldown"] = Tuning.NAV_BLOCK_REBAKE_THROTTLE
	ch["bake_start_usec"] = Time.get_ticks_usec()
	nav_rebake_count += 1
	region.bake_navigation_mesh(true)


func _on_chunk_nav_bake_finished(chunk_idx: int) -> void:
	if chunk_idx < 0 or chunk_idx >= _nav_chunks.size():
		return
	var ch: Dictionary = _nav_chunks[chunk_idx]
	var start_usec: int = int(ch["bake_start_usec"])
	if nav_rebake_count > 0 and start_usec > 0:
		last_nav_bake_ms = float(Time.get_ticks_usec() - start_usec) / 1000.0
		last_nav_bake_chunk_name = String(ch["name"])
		ch["bake_start_usec"] = 0
		print("[NavMesh] 分块 %s 异步重烘焙完成 #%d，耗时 %.1f ms" % [last_nav_bake_chunk_name, nav_rebake_count, last_nav_bake_ms])
	if bool(ch["dirty"]) and float(ch["cooldown"]) <= 0.0:
		_trigger_chunk_nav_rebake_now(chunk_idx)


func _on_wall_panel_damaged(panel: WallPanelScript, remaining_hp: int, is_pillar: bool) -> void:
	if is_instance_valid(_building_lifecycle):
		_building_lifecycle.on_panel_damaged(panel, remaining_hp, is_pillar)


func _on_wall_panel_broken(panel: WallPanelScript, hit_dir: Vector3, _from_dash: bool) -> void:
	if not is_instance_valid(panel):
		return
	var hole_pos: Vector3 = panel.global_position
	var pid: int = panel.get_instance_id()
	var b_id: String = panel.building_id

	if _cutaway_walls != null:
		_cutaway_walls.unregister_segment(panel.cutaway_seg_id)

	var p_idx: int = _wall_panels.find(panel)
	if p_idx >= 0:
		_wall_panels.remove_at(p_idx)

	if _panel_cameras.has(pid):
		var cams: Array = _panel_cameras[pid]
		_panel_cameras.erase(pid)
		for cam_var: Variant in cams:
			if is_instance_valid(cam_var) and cam_var is Breakable:
				var cam_b: Breakable = cam_var as Breakable
				if not cam_b.is_broken():
					cam_b.detach_from_wall_and_break(hit_dir)

	broken_wall_count += 1

	var chunk_idx: int = int(_building_chunk_map.get(b_id, _chunk_idx_at(hole_pos)))
	if panel.get_parent() != null:
		panel.get_parent().remove_child(panel)
	if not panel.is_lintel:
		_request_chunk_nav_rebake(chunk_idx)

	# 仅刷新距离碎墙 24m 以内的摄像头视野锥
	for cam_b: Breakable in _all_cameras:
		if is_instance_valid(cam_b) and not cam_b.is_broken():
			if cam_b.global_position.distance_squared_to(hole_pos) <= 24.0 * 24.0:
				cam_b.call_deferred("refresh_camera_vision_cone")

	if is_instance_valid(_building_lifecycle):
		_building_lifecycle.on_panel_broken(panel)

	wall_panel_broken.emit(panel, hole_pos, b_id)


func _on_window_broken(world_pos: Vector3, window_id: String) -> void:
	if not _window_records.has(window_id):
		return
	var rec: Dictionary = _window_records[window_id]
	_window_records.erase(window_id)

	var blocker: StaticBody3D = rec["blocker"] as StaticBody3D
	if is_instance_valid(blocker):
		if blocker.get_parent() != null:
			blocker.get_parent().remove_child(blocker)
		blocker.queue_free()

	var chunk_idx: int = int(rec.get("chunk_idx", _chunk_idx_at(world_pos)))
	_request_chunk_nav_rebake(chunk_idx)


func _on_car_alarm_triggered(car: Breakable, world_pos: Vector3) -> void:
	car_alarm_triggered.emit(car, world_pos)


func _place_player_at_spawn() -> void:
	if is_instance_valid(player):
		player.global_position = _city_data["player_spawn"]
		player.input_locked = false


func _setup_police_director() -> void:
	_police_director = PoliceDirectorScript.new()
	_police_director.name = "PoliceDirector"
	_police_director.setup(_police_layer, player, _city_data, _breakables_layer, _all_patrol_points, self)
	add_child(_police_director)


func _setup_building_lifecycle() -> void:
	_building_lifecycle = BuildingLifecycleScript.new()
	_building_lifecycle.name = "BuildingLifecycle"
	add_child(_building_lifecycle)
	_building_lifecycle.setup(
		player,
		_visuals_layer,
		_workers_layer,
		_cutaway_walls,
		Callable(self, "_rebuild_building_callback"),
		Callable(self, "_request_chunk_nav_rebake"),
		_cli_fast_rebuild
	)
	for b_rec: Dictionary in _buildings:
		_building_lifecycle.register_building(b_rec)


func _setup_news_director_and_screens() -> void:
	_news_director = NewsDirectorScript.new()
	_news_director.name = "NewsDirector"
	add_child(_news_director)
	_news_director.setup(player)

	_news_screens.clear()
	if _buildings.is_empty() or StageRun.active:
		return

	# 按种子确定性挑选 3~4 栋较显眼/较高建筑挂载新闻大屏（优先保留至少 1 块在中央主街附近）
	var rng := RandomNumberGenerator.new()
	rng.seed = _city_seed ^ 0x4E455753
	var target_count: int = rng.randi_range(Tuning.NEWS_SCREEN_COUNT_MIN, Tuning.NEWS_SCREEN_COUNT_MAX)

	var candidates: Array[Dictionary] = _buildings.duplicate()
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ta: String = String(a.get("template", ""))
		var tb: String = String(b.get("template", ""))
		var wa: Rect2 = a["world_bounds"] as Rect2
		var wb: Rect2 = b["world_bounds"] as Rect2
		var sa: float = (100.0 if (ta == "apartment" or ta == "boss_house") else (50.0 if ta == "store" or ta == "warehouse" else 15.0)) - wa.get_center().length() * 0.45
		var sb: float = (100.0 if (tb == "apartment" or tb == "boss_house") else (50.0 if tb == "store" or tb == "warehouse" else 15.0)) - wb.get_center().length() * 0.45
		return sa > sb
	)

	var chosen: Array[Dictionary] = []
	if not candidates.is_empty():
		chosen.append(candidates[0])
		candidates.remove_at(0)
	while chosen.size() < target_count and not candidates.is_empty():
		var pick_range: int = mini(candidates.size(), 6)
		var idx: int = rng.randi_range(0, pick_range - 1)
		chosen.append(candidates[idx])
		candidates.remove_at(idx)

	var broadcast_tex: Texture2D = _news_director.get_broadcast_texture()
	for i: int in range(chosen.size()):
		var b_rec: Dictionary = chosen[i]
		var b_id: String = String(b_rec["id"])
		var b_name: String = String(b_rec["name"])
		var wb: Rect2 = b_rec["world_bounds"] as Rect2
		var base_y: float = (b_rec.get("world_offset", Vector3.ZERO) as Vector3).y

		var screen: NewsScreen = NewsScreenScript.new() as NewsScreen
		screen.name = "NewsScreen_%d_%s" % [i, b_id]
		# 挂在建筑南立面偏一侧，避免挡正中央门口或加固铭牌
		var mount_x: float = wb.position.x + wb.size.x * (0.28 if wb.size.x >= 10.0 else 0.5)
		screen.position = Vector3(mount_x, base_y, wb.end.y + 0.58)
		screen.setup_screen(b_id, b_name, broadcast_tex)
		screen.screen_broken.connect(_on_news_screen_broken)
		_visuals_layer.add_child(screen)
		_news_screens.append(screen)
		if is_instance_valid(_building_lifecycle):
			_building_lifecycle.bind_news_screen(b_id, screen)


func _on_news_screen_broken(_screen: NewsScreen, _building_id: String) -> void:
	if is_instance_valid(_news_director):
		_news_director.on_news_screen_broken()


func _rebuild_building_callback(building_id: String, next_reinforce_level: int) -> Dictionary:
	var b_idx: int = -1
	for i: int in range(_buildings.size()):
		if String(_buildings[i].get("id", "")) == building_id:
			b_idx = i
			break
	if b_idx < 0:
		return {}

	var old_rec: Dictionary = _buildings[b_idx]
	var b_cfg: Dictionary = (old_rec.get("building_cfg", {}) as Dictionary).duplicate()
	b_cfg["reinforce_level"] = next_reinforce_level
	var b_data: Dictionary = old_rec["data"] as Dictionary
	var b_offset: Vector3 = old_rec["world_offset"] as Vector3
	var chunk_idx: int = clampi(int(old_rec.get("chunk_idx", 0)), 0, _nav_chunks.size() - 1)
	var chunk_region: NavigationRegion3D = (_nav_chunks[chunk_idx]["region"]) as NavigationRegion3D

	var context: Dictionary = {
		"visuals_layer": _visuals_layer,
		"breakables_layer": _breakables_layer,
		"nav_region": chunk_region,
		"cutaway_walls": _cutaway_walls,
		"lights_parent": self,
		"shadow_lamps_remaining": [0],
		"shared_mats": _shared_wall_mats,
		"on_panel_broken": Callable(self, "_on_wall_panel_broken"),
		"on_panel_damaged": Callable(self, "_on_wall_panel_damaged"),
		"on_window_broken": Callable(self, "_on_window_broken"),
		"on_car_alarm": Callable(self, "_on_car_alarm_triggered"),
	}
	var new_rec: Dictionary = _building_builder.build_building(b_cfg, b_data, b_offset, context)
	_buildings[b_idx] = new_rec
	_building_chunk_map[building_id] = chunk_idx

	for p_var: Variant in new_rec["panels"]:
		if p_var is WallPanelScript:
			_wall_panels.append(p_var as WallPanelScript)
	for cam_var: Variant in new_rec["cameras"]:
		if cam_var is Breakable:
			_all_cameras.append(cam_var as Breakable)
	var pc: Dictionary = new_rec["panel_cameras"] as Dictionary
	for pid: Variant in pc.keys():
		_panel_cameras[pid] = pc[pid]
	var wr: Dictionary = new_rec["window_records"] as Dictionary
	for wid: Variant in wr.keys():
		var w_rec: Dictionary = wr[wid] as Dictionary
		w_rec["chunk_idx"] = chunk_idx
		_window_records[wid] = w_rec

	_request_chunk_nav_rebake(chunk_idx)

	var guard_count: int = 0
	if is_instance_valid(_police_director):
		guard_count = _police_director.spawn_building_guards(new_rec, next_reinforce_level)
	return {
		"b_rec": new_rec,
		"guard_count": guard_count,
	}


func _setup_camera() -> void:
	_cam_pitch_rad = deg_to_rad(Tuning.CAMERA_PITCH_DEG)
	_cam_current_dist = Tuning.CAMERA_DISTANCE
	_cam_offset = Vector3(
		0.0,
		sin(_cam_pitch_rad) * _cam_current_dist,
		cos(_cam_pitch_rad) * _cam_current_dist
	)
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = Tuning.CAMERA_FOV
	camera.near = 0.2
	camera.far = 190.0
	camera.rotation = Vector3(-_cam_pitch_rad, 0.0, 0.0)
	_cam_focus = _clamped_focus(player.global_position)
	camera.position = _cam_focus + _cam_offset
	camera.make_current()


func _clamped_focus(target_pos: Vector3) -> Vector3:
	return Vector3(
		clampf(target_pos.x, -Tuning.CITY_CAMERA_CLAMP_X, Tuning.CITY_CAMERA_CLAMP_X),
		Tuning.CAMERA_FOCUS_HEIGHT,
		clampf(target_pos.z, -Tuning.CITY_CAMERA_CLAMP_Z, Tuning.CITY_CAMERA_CLAMP_Z)
	)


func _setup_ui_and_signals() -> void:
	if is_instance_valid(hud) and hud.has_method("set_tracking_refs"):
		hud.call("set_tracking_refs", player, camera)
	if is_instance_valid(hud) and hud.has_method("set_police_director"):
		hud.call("set_police_director", _police_director)
	if is_instance_valid(hud) and hud.has_method("set_building_lifecycle"):
		hud.call("set_building_lifecycle", _building_lifecycle)

	if is_instance_valid(_building_lifecycle):
		_building_lifecycle.building_collapse_warning.connect(_on_building_collapse_warning)
		_building_lifecycle.building_collapsed.connect(_on_building_collapsed)
		_building_lifecycle.building_rebuild_paused.connect(_on_building_rebuild_paused)
		_building_lifecycle.building_rebuilt.connect(_on_building_rebuilt)
	if is_instance_valid(_news_director):
		_news_director.breaking_news_triggered.connect(_on_breaking_news_triggered)
	if is_instance_valid(_police_director):
		_police_director.tank_destroyed.connect(_on_tank_destroyed_news)
		_police_director.heli_crashed.connect(_on_heli_crashed_news)
		_police_director.mech_defeated.connect(_on_mech_defeated_news)
		_police_director.tank_spawned.connect(_on_boss_spawned_hero_line)
		_police_director.heli_spawned.connect(_on_boss_spawned_hero_line)
		_police_director.mech_drop_started.connect(_on_mech_drop_hero_line)
	if not whimsical_spawned.is_connected(_on_whimsical_spawned_hero_line):
		whimsical_spawned.connect(_on_whimsical_spawned_hero_line)

	if Keys.touch:
		var pad := preload("res://ui/touch_pad.gd").new()
		pad.set("player", player)
		add_child(pad)

	_result_screen = ResultScreenScript.new()
	_result_screen.name = "ResultScreen"
	add_child(_result_screen)

	_item_choice_ui = ItemChoiceUIScript.new()
	_item_choice_ui.name = "ItemChoiceUI"
	add_child(_item_choice_ui)

	_poincare_ui = PoincareChoiceUIScript.new()
	_poincare_ui.name = "PoincareChoiceUI"
	_poincare_ui.rewind_chosen.connect(_on_poincare_rewind_chosen)
	_poincare_ui.accept_zero_chosen.connect(_on_poincare_accept_zero_chosen)
	add_child(_poincare_ui)

	_pause_menu = PauseMenuScript.new() as PauseMenu
	_pause_menu.name = "PauseMenu"
	_pause_menu.setup(self, player, _birthday_prompt)
	add_child(_pause_menu)

	if not RunState.run_finished.is_connected(_on_run_finished):
		RunState.run_finished.connect(_on_run_finished)
	if is_instance_valid(player) and not player.player_caught.is_connected(_on_player_caught):
		player.player_caught.connect(_on_player_caught)

	# 接入耄耋吉祥物叛变 Boss 战演出
	if is_instance_valid(hud) and hud.has_method("get_mascot_announcer"):
		var mascot: MascotAnnouncerHud = hud.call("get_mascot_announcer") as MascotAnnouncerHud
		if is_instance_valid(mascot):
			mascot.set_leap_target_provider(Callable(self, "_compute_maodie_leap_screen_target"))
			mascot.set_betrayal_blocked_provider(Callable(self, "_queue_stress_betrayal"))
			if StageRun.active:
				mascot.count_stress = false
			if not mascot.betrayal_landed.is_connected(_spawn_maodie_boss):
				mascot.betrayal_landed.connect(_spawn_maodie_boss)


func _on_player_caught() -> void:
	if _caught_sequence_active or RunState.run_ended:
		return
	_caught_sequence_active = true
	Investigation.set_paused(true)

	SFX.play("caught_thud")
	FX.set_time_scale_override(true, Tuning.CAUGHT_SLOWMO_SCALE)
	FX.add_trauma(0.72)

	if is_instance_valid(player):
		var src: String = player.get_last_damage_source()
		if src.begins_with("maodie"):
			RunState.killed_by_maodie = true
		elif src.begins_with("textbook"):
			var bname: String = "课本 Boss"
			var tb: Node3D = get_active_textbook_boss()
			if tb != null and tb.has_method("get_book_type"):
				var bd: Dictionary = TextbookDefs.get_book_def(String(tb.call("get_book_type")))
				bname = String(bd.get("name", "课本 Boss"))
			RunState.record_failed_exam(bname)
		var p_pos: Vector3 = player.global_position
		FX.spawn_fluff(p_pos + Vector3(0.0, 0.5, 0.0), Vector3.UP, 24, Vector3(0.5, 0.3, 0.5))
		FX.spawn_sparks(p_pos + Vector3(0.0, 0.8, 0.0), Vector3.UP, 18, Palette.COIN)
		if is_instance_valid(_police_director):
			_police_director.trigger_caught_pile_on(p_pos)

	if is_instance_valid(hud) and hud.has_method("show_caught_banner"):
		hud.call("show_caught_banner")

	_finish_caught_after_delay()


func _finish_caught_after_delay() -> void:
	await get_tree().create_timer(Tuning.CAUGHT_RESULT_DELAY, true, false, true).timeout
	if not is_inside_tree():
		return
	FX.force_restore_time_scale()
	if is_instance_valid(hud) and hud.has_method("hide_caught_banner"):
		hud.call("hide_caught_banner")
	if not RunState.run_ended:
		RunState.end_run(false)


func get_police_director() -> PoliceDirector:
	return _police_director


func get_active_maodie_boss() -> MaodieBoss:
	if is_instance_valid(_active_maodie_boss) and not _active_maodie_boss.is_defeated():
		return _active_maodie_boss
	return null


func get_active_textbook_boss() -> Node3D:
	if is_instance_valid(_active_textbook_boss):
		if _active_textbook_boss.has_method("is_defeated") and bool(_active_textbook_boss.call("is_defeated")):
			return null
		return _active_textbook_boss
	return null


func is_timewarp_phase_active() -> bool:
	# 预留接口：完整时空警察阶段尚未接入，默认返回 false；TEXTBOOK_BOSS_REQUIRE_TIMEWARP=false 时不阻塞触发
	return false


func has_active_whimsical_boss() -> bool:
	if is_instance_valid(_active_nailong_boss):
		return true
	if get_active_maodie_boss() != null:
		return true
	if get_active_textbook_boss() != null or get_active_extra_boss() != null:
		return true
	if is_instance_valid(hud) and hud.has_method("get_mascot_announcer"):
		var mascot: MascotAnnouncerHud = hud.call("get_mascot_announcer") as MascotAnnouncerHud
		if is_instance_valid(mascot) and mascot.is_betrayal_in_progress():
			return true
	return false


func _try_trigger_textbook_boss_from_collapse(info: Dictionary) -> void:
	var tmpl: String = String(info.get("template", ""))
	if tmpl != "library" and tmpl != "school_building":
		return
	if Tuning.TEXTBOOK_BOSS_REQUIRE_TIMEWARP and not is_timewarp_phase_active():
		return
	if has_active_whimsical_boss():
		print("[TextbookBoss] 场上已有奇思妙想 Boss，跳过本次召唤（建筑=%s）" % String(info.get("building_name", tmpl)))
		return
	if randf() >= Tuning.TEXTBOOK_BOSS_TRIGGER_CHANCE:
		return
	var book_type: String = "math"
	if tmpl == "library":
		book_type = "math" if randf() < Tuning.TEXTBOOK_BOSS_LIBRARY_MATH_WEIGHT else "physics"
	else:
		book_type = "physics" if randf() < Tuning.TEXTBOOK_BOSS_SCHOOL_PHYSICS_WEIGHT else "math"
	var center: Vector3 = info.get("center", Vector3.ZERO) as Vector3
	if _uses_boss_queue():
		_police_director.queue_debut("课本", false, {"type": book_type, "center": center})
	else:
		spawn_textbook_boss(book_type, center)


func spawn_textbook_boss(book_type: String, spawn_pos: Vector3) -> Node3D:
	if RunState.run_ended or not is_instance_valid(_police_layer) or not is_instance_valid(player):
		return null
	if has_active_whimsical_boss():
		return null
	var bounds: Rect2 = _city_data.get(
		"bounds",
		Rect2(-Tuning.CITY_HALF_WIDTH + 2.0, -Tuning.CITY_HALF_DEPTH + 2.0, (Tuning.CITY_HALF_WIDTH - 2.0) * 2.0, (Tuning.CITY_HALF_DEPTH - 2.0) * 2.0)
	)
	var bdef: Dictionary = TextbookDefs.get_book_def(book_type)
	var boss: TextbookBoss = TextbookBossScript.new() as TextbookBoss
	boss.name = "TextbookBoss_%s_%d" % [book_type, Time.get_ticks_msec()]
	_police_layer.add_child(boss)
	if is_instance_valid(hud) and hud.has_method("bind_textbook_boss"):
		hud.call("bind_textbook_boss", boss, bdef)
	boss.nuke_detonated.connect(_on_textbook_nuke_detonated)
	boss.zero_snapshot_requested.connect(_on_textbook_zero_snapshot_requested)
	boss.zero_detonated.connect(_on_textbook_zero_detonated)
	boss.poincare_choice_requested.connect(_on_textbook_poincare_choice_requested)
	boss.defeated.connect(_on_textbook_boss_defeated)
	_active_textbook_boss = boss
	_police_director.mark_debut("课本", boss)
	boss.setup(book_type, player, bounds, spawn_pos, self)
	whimsical_spawned.emit(boss, "课本")
	print("[TextbookBoss] 已召唤课本 Boss：《%s》pos=%s" % [String(bdef.get("name", book_type)), str(spawn_pos)])
	return boss


func get_poincare_ui() -> PoincareChoiceUI:
	return _poincare_ui


func _on_textbook_nuke_detonated(center: Vector3, radius: float) -> void:
	# 核爆白屏闪光 + 圈内建筑全部强制倒塌并计入大额损失！
	if is_instance_valid(hud) and hud.has_method("get_boss_bar_hud"):
		var bbh: BossBarHud = hud.call("get_boss_bar_hud") as BossBarHud
		if is_instance_valid(bbh):
			bbh.trigger_screen_flash(Color(1.0, 0.98, 0.92, 0.96), 1.45)
	var collapsed_cnt: int = 0
	if is_instance_valid(_building_lifecycle):
		collapsed_cnt = _building_lifecycle.force_collapse_buildings_in_radius(center, radius)
	print("[TextbookBoss][NUKE] 核爆引爆！中心=%s 半径=%.1fm | 圈内炸平建筑=%d 栋 | 当前总损失=%s" % [
		str(center), radius, collapsed_cnt, RunState.format_money(RunState.cash_on_hand)
	])


func _on_textbook_zero_snapshot_requested() -> void:
	_zeroing_snapshot = {
		"run_state": RunState.capture_zeroing_snapshot(),
		"investigation": Investigation.capture_snapshot(),
		"player": player.capture_player_snapshot() if is_instance_valid(player) else {},
	}
	print("[TextbookBoss][ZERO] 已保存 T-5s 庞加莱倒带快照 | 损失=%s Lv.%d" % [
		RunState.format_money(RunState.cash_on_hand), Investigation.wanted_level
	])


func _on_textbook_zero_detonated(center: Vector3, radius: float, _fixed_point: Vector3, player_zeroed: bool, saved_by_fixed_point: bool) -> void:
	if is_instance_valid(hud) and hud.has_method("get_boss_bar_hud"):
		var bbh: BossBarHud = hud.call("get_boss_bar_hud") as BossBarHud
		if is_instance_valid(bbh):
			bbh.trigger_screen_flash(Color(0.65, 0.96, 1.0, 0.85), 0.95)
	var erase_fx := TextbookAttacks.ZeroEraseFx.new()
	FX.get_vfx_layer().add_child(erase_fx)
	erase_fx.setup_erase(center, radius)
	# 1. 擦除圈内建筑（不计损失）
	var erased_b: int = 0
	if is_instance_valid(_building_lifecycle):
		erased_b = _building_lifecycle.erase_buildings_in_radius(center, radius)
	# 2. 擦除圈内室外家具/车辆、碎块、警察、掉落物（全部不计损失，直接变空地）
	var r2: float = radius * radius
	var c2 := Vector2(center.x, center.z)
	for layer_node: Node3D in [_breakables_layer, _debris_layer, _marks_layer]:
		if not is_instance_valid(layer_node):
			continue
		for ch: Node in layer_node.get_children():
			if ch is Node3D:
				var p3: Vector3 = (ch as Node3D).global_position
				if Vector2(p3.x, p3.z).distance_squared_to(c2) <= r2:
					ch.queue_free()
	for grp: StringName in [&"police", &"pickups", &"card_shards"]:
		for nd: Node in get_tree().get_nodes_in_group(grp).duplicate():
			if is_instance_valid(nd) and nd is Node3D:
				var p3: Vector3 = (nd as Node3D).global_position
				if Vector2(p3.x, p3.z).distance_squared_to(c2) <= r2:
					nd.queue_free()

	# 3. 若玩家在圈内且未站上布劳威尔不动点：执行归零 B 方案（整局初始化）
	if player_zeroed and StageRun.active:
		# 画中世界里一局攒起来的东西不能一下清光，改成重伤（不致死）
		player.hp = maxi(1, roundi(player.hp * 0.35))
		player.hp_changed.emit(player.hp, player.max_hp)
		FX.spawn_popup(player.global_position + Vector3(0.0, 2.3, 0.0), "×0.35！", true, TextbookAttacks.CYAN)
	elif player_zeroed:
		RunState.reset_for_zeroing()
		Investigation.reset_for_zeroing()
		if is_instance_valid(player):
			player.reset_for_zeroing()
			FX.spawn_popup(player.global_position + Vector3(0.0, 2.3, 0.0), "×0 已归零！全部初始化！", true, TextbookAttacks.CYAN)
	print("[TextbookBoss][ZERO] 归零发动！擦除建筑=%d 栋 | 玩家被归零=%s | 不动点免疫=%s" % [
		erased_b, str(player_zeroed), str(saved_by_fixed_point)
	])


func _on_textbook_poincare_choice_requested() -> void:
	if StageRun.active:
		var tb0: TextbookBoss = get_active_textbook_boss() as TextbookBoss
		if is_instance_valid(tb0):
			tb0.apply_poincare_accept_zero.call_deferred()
		return
	if is_instance_valid(_poincare_ui) and not RunState.run_ended:
		var can_rw: bool = not RunState.poincare_rewind_used_this_run
		_poincare_ui.open_choice(can_rw)


func _on_poincare_rewind_chosen() -> void:
	if RunState.poincare_rewind_used_this_run:
		return
	RunState.poincare_rewind_used_this_run = true
	if not _zeroing_snapshot.is_empty():
		RunState.restore_zeroing_snapshot(_zeroing_snapshot.get("run_state", {}) as Dictionary)
		Investigation.restore_snapshot(_zeroing_snapshot.get("investigation", {}) as Dictionary)
		if is_instance_valid(player):
			player.restore_player_snapshot(_zeroing_snapshot.get("player", {}) as Dictionary)
	if is_instance_valid(hud) and hud.has_method("get_boss_bar_hud"):
		var bbh: BossBarHud = hud.call("get_boss_bar_hud") as BossBarHud
		if is_instance_valid(bbh):
			bbh.trigger_rewind_overlay(1.4)
	SFX.play("card_slot_full", 2.0)
	var tb: TextbookBoss = get_active_textbook_boss() as TextbookBoss
	if is_instance_valid(tb):
		tb.apply_poincare_rewind()
	print("[TextbookBoss][POINCARE] 庞加莱回归：倒带回 T-5s，装备/等级/损失全部恢复！")


func _on_poincare_accept_zero_chosen() -> void:
	RunState.grant_zero_awakening()
	if is_instance_valid(player):
		FX.spawn_popup(player.global_position + Vector3(0.0, 2.3, 0.0), "获得稀有卡「零的觉醒」· 成长翻倍!", true, Palette.WEAPON_EVOLVED_GOLD)
	var tb: TextbookBoss = get_active_textbook_boss() as TextbookBoss
	if is_instance_valid(tb):
		tb.apply_poincare_accept_zero()
	print("[TextbookBoss][POINCARE] 接受从零开始，获得「零的觉醒」双倍成长！")


func _on_textbook_boss_defeated(btype: String, world_pos: Vector3) -> void:
	_whimsical_wins += 1
	_active_textbook_boss = null
	if RunState.run_ended:
		return
	var just_graduated: bool = RunState.record_textbook_defeated(btype)
	FX.register_hit_reward(Tuning.TEXTBOOK_DEFEAT_LOSS, world_pos + Vector3(0.0, 2.5, 0.0), true, true)
	if just_graduated:
		if is_instance_valid(hud) and hud.has_method("get_boss_bar_hud"):
			var bbh: BossBarHud = hud.call("get_boss_bar_hud") as BossBarHud
			if is_instance_valid(bbh):
				bbh.show_custom_banner("★ 恭喜毕业 · 金色毕业证书 ★", "双书全通 · 最终损失奖励 ×2！", 3.0, true)
	# 弹出智者的馈赠三选一！
	if RunState.build != null and not BossTry.active:
		RunState.build.request_sage_gift_choice(btype)


func get_hud() -> CanvasLayer:
	return hud


func _compute_maodie_leap_screen_target() -> Vector2:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if not is_instance_valid(player) or not is_instance_valid(camera):
		return Vector2(vp.x * 0.58, vp.y * 0.45)
	var ppos: Vector3 = player.global_position
	var spawn_x: float = clampf(ppos.x + 4.4, -Tuning.CITY_HALF_WIDTH + 4.0, Tuning.CITY_HALF_WIDTH - 4.0)
	var spawn_z: float = clampf(ppos.z + 1.2, -Tuning.CITY_HALF_DEPTH + 4.0, Tuning.CITY_HALF_DEPTH - 4.0)
	var gy: float = FX.sample_ground_y(Vector3(spawn_x, ppos.y, spawn_z), Tuning.BLOCK_ROAD_Y)
	_maodie_pending_spawn_pos = Vector3(spawn_x, gy, spawn_z)
	if camera.is_position_behind(_maodie_pending_spawn_pos):
		return Vector2(vp.x * 0.58, vp.y * 0.45)
	return camera.unproject_position(_maodie_pending_spawn_pos + Vector3(0.0, 1.8, 0.0))


func _spawn_maodie_boss() -> void:
	if RunState.run_ended or not is_instance_valid(_police_layer) or not is_instance_valid(player):
		return
	if get_active_maodie_boss() != null or get_active_textbook_boss() != null or is_instance_valid(_active_nailong_boss) or get_active_extra_boss() != null:
		return
	var spawn_pos: Vector3 = _maodie_pending_spawn_pos
	if spawn_pos == Vector3.ZERO:
		var ppos: Vector3 = player.global_position
		spawn_pos = Vector3(
			clampf(ppos.x + 4.4, -Tuning.CITY_HALF_WIDTH + 4.0, Tuning.CITY_HALF_WIDTH - 4.0),
			FX.sample_ground_y(ppos + Vector3(4.4, 0.0, 1.2), Tuning.BLOCK_ROAD_Y),
			clampf(ppos.z + 1.2, -Tuning.CITY_HALF_DEPTH + 4.0, Tuning.CITY_HALF_DEPTH - 4.0)
		)
	var bounds: Rect2 = _city_data.get(
		"bounds",
		Rect2(-Tuning.CITY_HALF_WIDTH + 2.0, -Tuning.CITY_HALF_DEPTH + 2.0, (Tuning.CITY_HALF_WIDTH - 2.0) * 2.0, (Tuning.CITY_HALF_DEPTH - 2.0) * 2.0)
	)
	var boss: MaodieBoss = MaodieBossScript.new() as MaodieBoss
	boss.name = "MaodieBoss_%d" % Time.get_ticks_msec()
	_police_layer.add_child(boss)
	_police_director.mark_debut("耄耋", boss)
	boss.setup(player, bounds, spawn_pos)
	boss.defeated.connect(_on_maodie_boss_defeated)
	_active_maodie_boss = boss
	whimsical_spawned.emit(boss, "耄耋")
	if is_instance_valid(hud) and hud.has_method("bind_maodie_boss"):
		hud.call("bind_maodie_boss", boss)


func _on_maodie_boss_defeated(world_pos: Vector3) -> void:
	_whimsical_wins += 1
	_active_maodie_boss = null
	var screen_pos := Vector2(640.0, 360.0)
	if is_instance_valid(camera) and not camera.is_position_behind(world_pos):
		screen_pos = camera.unproject_position(world_pos + Vector3(0.0, 1.6, 0.0))
	if is_instance_valid(hud) and hud.has_method("get_mascot_announcer"):
		var mascot: MascotAnnouncerHud = hud.call("get_mascot_announcer") as MascotAnnouncerHud
		if is_instance_valid(mascot):
			mascot.play_return_from_boss(screen_pos)


func get_building_lifecycle() -> BuildingLifecycle:
	return _building_lifecycle


func get_news_director() -> NewsDirector:
	return _news_director


func get_news_screens() -> Array[NewsScreen]:
	return _news_screens


func is_fast_rebuild() -> bool:
	return _cli_fast_rebuild


func is_all_weapons() -> bool:
	return _cli_all_weapons


func is_force_evolve() -> bool:
	return _cli_force_evolve


func is_give_fish() -> bool:
	return _cli_give_fish


func get_dodge_branch() -> String:
	return _cli_dodge_branch


func is_dodge_pick_test() -> bool:
	return _cli_dodge_pick_test


func get_force_spawn_list() -> Array[String]:
	return _cli_force_spawn


func _on_building_collapse_warning(_b_id: String, b_name: String, center: Vector3) -> void:
	if is_instance_valid(hud) and hud.has_method("show_collapse_warning"):
		hud.call("show_collapse_warning", b_name, center, true)


func _on_building_collapsed(info: Dictionary) -> void:
	var b_name: String = String(info.get("building_name", "建筑"))
	var loss_val: int = int(info.get("loss_counted", 0))
	if is_instance_valid(hud) and hud.has_method("show_demolish_stamp"):
		hud.call("show_demolish_stamp", b_name, loss_val)
	if is_instance_valid(_news_director):
		_news_director.on_building_collapsed(info)
	_try_trigger_textbook_boss_from_collapse(info)


func _on_building_rebuild_paused(_b_id: String, b_name: String) -> void:
	if is_instance_valid(_news_director):
		_news_director.on_building_rebuild_paused(b_name)


func _on_building_rebuilt(_b_id: String, b_name: String, reinforce_level: int, guard_count: int) -> void:
	if is_instance_valid(_news_director):
		_news_director.on_building_rebuilt(b_name, reinforce_level, guard_count)


func _on_breaking_news_triggered(headline: String, _milestone: int) -> void:
	if is_instance_valid(hud) and hud.has_method("show_breaking_news_banner"):
		hud.call("show_breaking_news_banner", headline)


func _on_tank_destroyed_news(_tank: ArmoredTank, _pos: Vector3) -> void:
	if is_instance_valid(_news_director):
		_news_director.on_tank_destroyed()


func _on_heli_crashed_news(_heli: PoliceHelicopter, _pos: Vector3) -> void:
	if is_instance_valid(_news_director):
		_news_director.on_heli_crashed()


func _on_mech_defeated_news(_mech: PoliceMech, _pos: Vector3) -> void:
	if is_instance_valid(_news_director):
		_news_director.on_mech_defeated()


func _on_boss_spawned_hero_line(_boss: Node) -> void:
	if is_instance_valid(player) and is_instance_valid(player.get_hero_lines()):
		player.get_hero_lines().notify_boss_spawned()


func _on_mech_drop_hero_line(_dropship: Node, _mech: Node, _drop_pos: Vector3) -> void:
	if is_instance_valid(player) and is_instance_valid(player.get_hero_lines()):
		player.get_hero_lines().notify_boss_spawned()


func _on_whimsical_spawned_hero_line(_boss: Node3D, _kind: String) -> void:
	if is_instance_valid(player) and is_instance_valid(player.get_hero_lines()):
		player.get_hero_lines().notify_boss_spawned()


func get_item_choice_ui() -> ItemChoiceUI:
	return _item_choice_ui


func get_pause_menu() -> PauseMenu:
	return _pause_menu


func is_birthday_prompt_open() -> bool:
	return is_instance_valid(_birthday_prompt) and _birthday_prompt.has_method("is_open") and bool(_birthday_prompt.call("is_open"))


func get_tarot_overlay() -> Node:
	if is_instance_valid(hud) and hud.has_method("get_tarot_overlay"):
		return hud.call("get_tarot_overlay") as Node
	return null


func get_broken_wall_count() -> int:
	return broken_wall_count


func get_explosion_count() -> int:
	return explosion_count


func get_debris_count() -> int:
	return FX.get_debris_count()


var _riemann_ms: int = -9999


func _on_explosion_occurred(_world_pos: Vector3, _radius: float, _is_car_blast: bool) -> void:
	explosion_count += 1
	# 智者的馈赠 · 黎曼之柱：爆炸落点升起一排发光矩形柱挡住追兵
	if RunState.build != null and RunState.build.has_sage_gift("sage_riemann") and is_instance_valid(_vfx_layer):
		var now: int = Time.get_ticks_msec()
		if now - _riemann_ms < 350:
			return # 连环爆炸只起一排，别把街道堵死
		_riemann_ms = now
		var rm := TextbookAttacks.RiemannSumNode.new()
		_vfx_layer.add_child(rm)
		rm.setup_riemann(_world_pos, randf() * PI, player, true)


func get_nav_rebake_count() -> int:
	return nav_rebake_count


func get_last_nav_bake_ms() -> float:
	return last_nav_bake_ms


func get_last_nav_bake_chunk_name() -> String:
	return last_nav_bake_chunk_name


func get_seed() -> int:
	return _city_seed


func get_buildings() -> Array[Dictionary]:
	return _buildings


func get_nearest_building_by_template(template_name: String, from_pos: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var best_d2: float = 1e12
	var from_2d := Vector2(from_pos.x, from_pos.z)
	for b_rec: Dictionary in _buildings:
		if String(b_rec.get("template", "")) != template_name:
			continue
		var wb: Rect2 = b_rec["world_bounds"] as Rect2
		var d2: float = wb.get_center().distance_squared_to(from_2d)
		if d2 < best_d2:
			best_d2 = d2
			best = b_rec
	return best


func get_current_building_id() -> String:
	return _current_building_id


func get_current_location_name() -> String:
	return _current_building_name


func get_building_bounds(building_id: String) -> Rect2:
	for b_rec: Dictionary in _buildings:
		if String(b_rec["id"]) == building_id:
			return b_rec["world_bounds"] as Rect2
	return Rect2()


func is_player_occluded_by_building() -> bool:
	if not is_instance_valid(player) or not is_instance_valid(camera):
		return false
	if not _current_building_id.is_empty():
		return false
	var cam_pos: Vector3 = camera.global_position
	var target_pos: Vector3 = player.global_position + Vector3(0.0, 0.95, 0.0)
	var ray_vec: Vector3 = target_pos - cam_pos
	var ray_len: float = ray_vec.length()
	if ray_len < 0.2:
		return false
	var ray_dir: Vector3 = ray_vec / ray_len
	var p2 := Vector2(player.global_position.x, player.global_position.z)

	for b_rec: Dictionary in _buildings:
		var roof_root: Node3D = b_rec.get("roof_root") as Node3D
		if not is_instance_valid(roof_root):
			continue
		if float(b_rec.get("roof_alpha", 1.0)) < 0.5:
			continue
		var wb: Rect2 = b_rec["world_bounds"] as Rect2
		if wb.get_center().distance_squared_to(p2) > 40.0 * 40.0:
			continue
		var aabb: AABB = b_rec["roof_aabb"] as AABB
		var hit_v: Variant = aabb.intersects_ray(cam_pos, ray_dir)
		if hit_v is Vector3:
			var dist_hit: float = cam_pos.distance_to(hit_v as Vector3)
			if dist_hit > 0.2 and dist_hit < ray_len - 0.35:
				return true

	var w3d: World3D = get_world_3d()
	if w3d != null:
		var q := PhysicsRayQueryParameters3D.create(cam_pos, target_pos, 1)
		q.collide_with_areas = false
		q.collide_with_bodies = true
		var hit: Dictionary = w3d.direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			var hp: Vector3 = hit["position"] as Vector3
			if hp.distance_to(target_pos) > 0.35:
				return true
	return false


func _on_run_finished(summary: Dictionary) -> void:
	if is_instance_valid(player):
		player.input_locked = true
		player.external_move_dir = Vector3.ZERO
		player.external_attack = false
		player.external_dash = false
		player.external_throw_bomb = false
		player.external_drop_bomb = false
	if is_instance_valid(_result_screen) and not BossTry.active: # 试打有自己的小面板
		_result_screen.show_summary(summary)


func _update_building_occupancy_and_roofs(real_dt: float) -> void:
	if not is_instance_valid(player):
		return
	var p2 := Vector2(player.global_position.x, player.global_position.z)
	var new_id: String = ""
	var new_name: String = "街头"
	for b_rec: Dictionary in _buildings:
		var b_id: String = String(b_rec["id"])
		if is_instance_valid(_building_lifecycle) and not _building_lifecycle.is_building_intact(b_id):
			continue
		var wb: Rect2 = b_rec["world_bounds"] as Rect2
		if wb.has_point(p2):
			new_id = b_id
			new_name = String(b_rec["name"])
			break

	if new_id != _current_building_id:
		_current_building_id = new_id
		_current_building_name = new_name
		if _cutaway_walls != null:
			_cutaway_walls.set_active_building(_current_building_id)
		player_building_changed.emit(_current_building_id, _current_building_name)

	for b_rec: Dictionary in _buildings:
		var target_alpha: float = 0.0 if String(b_rec["id"]) == _current_building_id else 1.0
		_building_builder.update_roof_fade(b_rec, target_alpha, real_dt)


func _update_distance_culling() -> void:
	if not is_instance_valid(player):
		return
	var p2 := Vector2(player.global_position.x, player.global_position.z)
	var cull_sq: float = Tuning.FAR_CULL_DIST * Tuning.FAR_CULL_DIST
	for b_rec: Dictionary in _buildings:
		var wb: Rect2 = b_rec["world_bounds"] as Rect2
		var near_enough: bool = wb.get_center().distance_squared_to(p2) <= cull_sq
		var lamps: Array = b_rec.get("lamps", [])
		for l_var: Variant in lamps:
			if is_instance_valid(l_var) and l_var is OmniLight3D:
				(l_var as OmniLight3D).visible = near_enough


func _add_flat_strip(sz: Vector2, pos: Vector3, mat: Material) -> void:
	var inst := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = sz
	inst.mesh = plane
	inst.position = pos
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visuals_layer.add_child(inst)


func _add_box_mesh(parent: Node3D, box_size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = box_size
	inst.mesh = box
	inst.position = pos
	inst.material_override = mat
	parent.add_child(inst)
	return inst


func _add_collider(parent: StaticBody3D, box_size: Vector3, pos: Vector3) -> void:
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box_size
	col.shape = shape
	col.position = pos
	parent.add_child(col)


func _process(_delta: float) -> void:
	_check_boss_debuts()
	var now_usec: int = Time.get_ticks_usec()
	var real_dt: float = clampf(float(now_usec - _last_tick_usec) / 1_000_000.0, 0.0, 0.1)
	_last_tick_usec = now_usec
	_tick_restart(real_dt)

	# 1. 玩家所在建筑判定 + 屋顶淡出 + 剖面墙作用域切换 + 瓦砾堆轻微减速
	_update_building_occupancy_and_roofs(real_dt)
	if is_instance_valid(player) and is_instance_valid(_building_lifecycle):
		var on_rubble: bool = _building_lifecycle.is_pos_in_rubble(player.global_position)
		player.set_terrain_slow_mult(Tuning.COLLAPSE_RUBBLE_SLOW_MULT if on_rubble else 1.0)

	# 2. 距离裁剪（每 0.25s 更新一次远景楼灯开关）
	_cull_timer -= real_dt
	if _cull_timer <= 0.0:
		_cull_timer = 0.25
		_update_distance_culling()

	# 3. 9 块分块导航各自独立节流异步重烘焙
	for i: int in range(_nav_chunks.size()):
		var ch: Dictionary = _nav_chunks[i]
		var cd: float = float(ch["cooldown"])
		if cd > 0.0:
			cd = maxf(0.0, cd - real_dt)
			ch["cooldown"] = cd
		if bool(ch["dirty"]) and cd <= 0.0:
			var region: NavigationRegion3D = ch["region"] as NavigationRegion3D
			if is_instance_valid(region) and not region.is_baking():
				_trigger_chunk_nav_rebake_now(i)

	# 4. 镜头平滑跟随 + 鼠标前探 + 大地图边界限制
	if is_instance_valid(player) and is_instance_valid(camera):
		var is_air: bool = player.is_airborne()
		var target_dist: float = Tuning.NAILONG_CAMERA_DISTANCE if is_instance_valid(_active_nailong_boss) else Tuning.CAMERA_DISTANCE
		var textbook: TextbookBoss = get_active_textbook_boss() as TextbookBoss
		var textbook_ultimate: bool = is_instance_valid(textbook) and textbook.is_in_ultimate()
		if is_instance_valid(textbook):
			target_dist = Tuning.CAMERA_DISTANCE + 3.0
		# 离 Boss 远了就把镜头拉高一点，让 Boss 尽量还在画面里
		var focus_boss: Node3D = _active_nailong_boss if is_instance_valid(_active_nailong_boss) else (textbook as Node3D if is_instance_valid(textbook) else get_active_extra_boss())
		if is_instance_valid(focus_boss):
			var gap: float = Vector2(focus_boss.global_position.x - player.global_position.x, focus_boss.global_position.z - player.global_position.z).length()
			target_dist += clampf((gap - 6.5) * 0.8, 0.0, Tuning.CAMERA_BOSS_EXTRA_DIST)
		if is_instance_valid(_stage_flow) and _stage_flow.phase == StageFlow.Phase.FINAL:
			target_dist += 1.5 # 关底 Boss 个头大、招式范围大，看全一点
		if textbook_ultimate:
			target_dist = Tuning.TEXTBOOK_ULT_CAMERA_DISTANCE
		# 有的 Boss 自己要求镜头怎么摆（最后的巨人比整张纸还大）
		var ask: Dictionary = focus_boss.call("camera_ask", player.global_position) if is_instance_valid(focus_boss) and focus_boss.has_method("camera_ask") else {}
		if not ask.is_empty():
			target_dist = float(ask["dist"])
		if _caught_sequence_active:
			target_dist = Tuning.CAUGHT_CAMERA_DISTANCE
		elif is_air:
			target_dist = Tuning.CAMERA_DISTANCE + Tuning.CAMERA_AIR_EXTRA_DIST
		var dist_t: float = 1.0 - exp(-5.0 * real_dt)
		_cam_current_dist = lerpf(_cam_current_dist, target_dist, dist_t)
		_cam_offset = Vector3(
			0.0,
			sin(_cam_pitch_rad) * _cam_current_dist,
			cos(_cam_pitch_rad) * _cam_current_dist
		)

		var target_focus: Vector3
		if _caught_sequence_active:
			_cam_lookahead = _cam_lookahead.lerp(Vector3.ZERO, 1.0 - exp(-8.0 * real_dt))
			target_focus = Vector3(player.global_position.x, Tuning.CAMERA_FOCUS_HEIGHT, player.global_position.z)
		else:
			var aim_p: Vector3 = player.get_aim_world_pos()
			var to_aim := Vector3(aim_p.x - player.global_position.x, 0.0, aim_p.z - player.global_position.z)
			var desired_la: Vector3 = to_aim * Tuning.CAMERA_LOOKAHEAD_RATIO
			var max_la: float = Tuning.CAMERA_LOOKAHEAD_MAX
			if desired_la.length() > max_la:
				desired_la = desired_la.normalized() * max_la
			_cam_lookahead = _cam_lookahead.lerp(desired_la, 1.0 - exp(-Tuning.CAMERA_LOOKAHEAD_SMOOTH * real_dt))
			target_focus = _clamped_focus(player.global_position + _cam_lookahead)
			if is_air:
				target_focus.y = Tuning.CAMERA_FOCUS_HEIGHT + maxf(0.0, player.global_position.y) * 0.35

		# Boss 战镜头以主角为准，只往 Boss 那边轻轻偏一点（有上限），主角始终在画面中间附近
		if is_instance_valid(focus_boss) and not _caught_sequence_active:
			var lean := Vector3(focus_boss.global_position.x - player.global_position.x, 0.0, focus_boss.global_position.z - player.global_position.z) * 0.15
			lean = lean.limit_length(Tuning.CAMERA_BOSS_LEAN_MAX)
			var shift: Vector3 = (_cam_lookahead + lean).limit_length(Tuning.CAMERA_BOSS_SHIFT_MAX)
			var locked: Vector3 = _clamped_focus(player.global_position + shift)
			target_focus = Vector3(locked.x, target_focus.y, locked.z)
		if not ask.is_empty() and not _caught_sequence_active:
			target_focus = ask["focus"]
		if is_instance_valid(_active_nailong_boss):
			target_focus.y = maxf(target_focus.y, Tuning.CAMERA_BOSS_FOCUS_HEIGHT)
		elif is_instance_valid(textbook):
			target_focus.y = maxf(target_focus.y, Tuning.CAMERA_BOSS_FOCUS_HEIGHT)
		var follow_spd: float = Tuning.CAMERA_AIR_SMOOTH_SPEED if (is_air and not _caught_sequence_active) else Tuning.CAMERA_SMOOTH_SPEED
		var t: float = 1.0 - exp(-follow_spd * real_dt)
		_cam_focus = _cam_focus.lerp(target_focus, t)
		camera.position = _cam_focus + _cam_offset


func _restart_run() -> void:
	get_tree().paused = false
	FX.reset_state()
	get_tree().reload_current_scene()


## 打到一半误碰一下重开键就全没了，所以要按住一秒
func _tick_restart(real_dt: float) -> void:
	if not StageRun.active or RunState.run_ended or BossTry.active or not is_instance_valid(StageHud.current):
		return
	_restart_hold = _restart_hold + real_dt if Keys.down("restart") else 0.0
	StageHud.current.set_restart_hold(clampf((_restart_hold - 0.15) / 0.95, 0.0, 1.0))
	if _restart_hold >= 1.1:
		_restart_hold = -999.0
		_restart_run()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_event: InputEventKey = event as InputEventKey
		if key_event.pressed and not key_event.echo:
			if Keys.hit(key_event, "restart") and (not StageRun.active or RunState.run_ended or BossTry.active): # 闯关途中要按住，见 _tick_restart
				_restart_run()
			elif key_event.physical_keycode == KEY_ESCAPE:
				if is_instance_valid(_pause_menu):
					_pause_menu.toggle_from_escape()

var _birthday_gift_given := false
func _setup_birthday() -> void:
	var prompt := preload("res://ui/birthday_prompt.gd").new()
	_birthday_prompt = prompt
	add_child(prompt)
	# 生日入口已搬进暂停菜单设置页，隐藏右上角悬浮按钮
	if prompt.has_method("set_floating_button_visible"):
		prompt.call("set_floating_button_visible", false)
	if is_instance_valid(_pause_menu):
		_pause_menu.set_birthday_prompt(prompt)
	prompt.finished.connect(_check_birthday_gift)
	var bot: bool = not Array(OS.get_cmdline_user_args()).filter(func(a: String) -> bool: return a.begins_with("--stage-bot")).is_empty()
	if not _cli_enable_autoplay and not bot and not BossTry.active and not Birthday.answered and not (StageRun.active and StageRun.index > 0):
		prompt.open()
	else:
		_check_birthday_gift()

func _check_birthday_gift() -> void:
	if _birthday_gift_given or not Birthday.is_today():
		return
	_birthday_gift_given = true
	RunState.build.grant_guaranteed_card(ArcanaDefs.RARITY_LEGENDARY, false)
	hud.add_child(preload("res://ui/birthday_banner.gd").new())
	hud.get_mascot_announcer().trigger_wow("生日快乐！金卡送给你！", Tuning.NAILONG_BIRTHDAY_DURATION)
var _active_nailong_boss: Node3D
var _active_extra_boss: Node3D # boss/extra_bosses.gd 里登记的新 Boss
var _whimsical_wins := 0

func _uses_boss_queue() -> bool:
	return _cli_fight.is_empty() and (not _cli_enable_autoplay or _cli_autoplay_mode in ["balance", "bossrun"])


func _queue_stress_betrayal() -> bool:
	if StageRun.active: # 画中世界的 Boss 都由关卡流程安排，旧的排队在这里不走
		return true
	if not _uses_boss_queue():
		return has_active_whimsical_boss()
	if hud.get_mascot_announcer().get_stress_count() >= Tuning.MAODIE_STRESS_TRIGGER_COUNT:
		_police_director.queue_debut("耄耋", false)
	return true


func _check_boss_debuts() -> void:
	if not _police_director.is_processing() or not _uses_boss_queue() or RunState.run_ended or not RunState.run_active:
		return
	_check_nailong_spawn()
	_police_director.queue_guarantees(Investigation.wanted_level)


func _check_nailong_spawn() -> void:
	if Investigation.wanted_level >= Tuning.NAILONG_MIN_WANTED and _whimsical_wins >= Tuning.NAILONG_REQUIRED_BOSSES:
		if not Tuning.NAILONG_REQUIRE_TIMEWARP or is_timewarp_phase_active():
			_police_director.queue_debut("奶龙", false)


func _nearest_standing_center() -> Vector3:
	var best := INF
	var result := player.global_position
	for id in _building_lifecycle.get_building_ids():
		if not _building_lifecycle.is_building_intact(id):
			continue
		var center: Vector3 = _building_lifecycle.get_building_entry(id)["center"]
		var distance := center.distance_squared_to(player.global_position)
		if distance < best:
			best = distance
			result = center
	return result


func dispatch_whimsical(kind: String, data: Dictionary) -> void:
	match kind:
		"耄耋":
			hud.get_mascot_announcer().force_trigger_betrayal(true)
		"课本":
			var center: Vector3 = data["center"] if data.has("center") else _nearest_standing_center()
			spawn_textbook_boss(data.get("type", "math" if randf() < Tuning.TEXTBOOK_BOSS_LIBRARY_MATH_WEIGHT else "physics"), center)
		"奶龙":
			spawn_nailong_boss()
		_:
			spawn_extra_boss(kind)


func get_active_extra_boss() -> Node3D:
	if is_instance_valid(_active_extra_boss) and not bool(_active_extra_boss.call("is_defeated")):
		return _active_extra_boss
	return null


func spawn_extra_boss(kind: String) -> Node3D:
	if not ExtraBosses.has(kind) or has_active_whimsical_boss() or RunState.run_ended or not is_instance_valid(player):
		return null
	var def: Dictionary = ExtraBosses.get_def(kind)
	var script: GDScript = load(String(def["script"])) as GDScript
	if script == null:
		return null
	var boss: Node3D = script.new()
	_police_layer.add_child(boss)
	_active_extra_boss = boss
	_police_director.mark_debut(kind, boss)
	hud.call("bind_extra_boss", boss, def.get("theme", {}))
	boss.connect("defeated", func(_pos: Vector3) -> void:
		_whimsical_wins += 1
		_active_extra_boss = null
		# 画中世界的奖励由关卡流程发，这里不重复给
		if RunState.build != null and not RunState.run_ended and not StageRun.active:
			RunState.build.grant_guaranteed_card(ArcanaDefs.RARITY_EPIC))
	var final_boss: bool = StageRun.active and kind == String(StageRun.def()["boss"])
	if StageRun.active and kind in StageFlow.RING_MIDS: # 这几位特殊 Boss 也在擂台里打
		final_boss = true
	var area: Rect2 = StageLayout.PLAZA if final_boss else _city_data["bounds"]
	var at: Vector3 = Vector3(0.0, 0.0, -5.5) if final_boss else player.global_position + Vector3(5, 0, -3)
	boss.call("setup", player, area, at, self)
	whimsical_spawned.emit(boss, kind)
	return boss


func spawn_nailong_boss() -> Node3D:
	if has_active_whimsical_boss() or RunState.run_ended:
		return null
	var script: GDScript = load("res://boss/nailong_boss.gd")
	if script == null:
		return null
	var boss: Node3D = script.new()
	_police_layer.add_child(boss)
	_active_nailong_boss = boss
	_police_director.mark_debut("奶龙", boss)
	boss.call("setup", player, _city_data["bounds"], player.global_position + Vector3(5, 0, -3), self)
	boss.connect("defeated", func(_pos: Vector3): _active_nailong_boss = null)
	whimsical_spawned.emit(boss, "奶龙")
	return boss
