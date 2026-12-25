class_name GameSettings
extends RefCounted

# 全局设置与持久化（总音量、音乐音量、音效音量、全屏开关）
# - 独立配置文件 user://settings.cfg（单测可重定向 storage_path 到临时目录）
# - 通过 AudioServer 动态创建 Music / SFX 两条总线路由到 Master，不修改 fx/sfx.gd 也能独立调音量

const DEFAULT_PATH: String = "user://settings.cfg"

static var storage_path: String = DEFAULT_PATH
static var loaded: bool = false

static var master_volume: float = 1.0
static var music_volume: float = 1.0
static var sfx_volume: float = 1.0
static var fullscreen: bool = false
static var phone: bool = OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--phone") # 手机画质档：三维画面缩小了画，界面照样清楚
static var sharp: bool = false # 手机上的「画面清晰」开关，默认流畅优先
static var fresh_sfx: bool = true # 音效用原版还是新版


static func ensure_loaded_and_applied(tree: SceneTree = null) -> void:
	if not loaded:
		load_settings()
	apply_all(tree)


static func load_settings(path_override: String = "") -> bool:
	var path: String = storage_path if path_override.is_empty() else path_override
	var cfg := ConfigFile.new()
	var err: Error = cfg.load(path)
	if err != OK:
		master_volume = 1.0
		music_volume = 1.0
		sfx_volume = 1.0
		fullscreen = false
		fresh_sfx = true
		Keys.reset()
		TouchLayout.reset()
		loaded = true
		return false
	master_volume = clampf(float(cfg.get_value("audio", "master_volume", 1.0)), 0.0, 1.0)
	music_volume = clampf(float(cfg.get_value("audio", "music_volume", 1.0)), 0.0, 1.0)
	sfx_volume = clampf(float(cfg.get_value("audio", "sfx_volume", 1.0)), 0.0, 1.0)
	fullscreen = bool(cfg.get_value("video", "fullscreen", false))
	fresh_sfx = bool(cfg.get_value("audio", "sfx_new", true))
	sharp = bool(cfg.get_value("video", "sharp", false))
	Keys.fetch(cfg)
	TouchLayout.fetch(cfg)
	loaded = true
	return true


static func save_settings(path_override: String = "") -> bool:
	var path: String = storage_path if path_override.is_empty() else path_override
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("video", "fullscreen", fullscreen)
	if phone:
		cfg.set_value("video", "sharp", sharp)
	cfg.set_value("audio", "sfx_new", fresh_sfx) # 旧键 fresh_sfx 是默认关时自动存的，不认了
	Keys.store(cfg)
	TouchLayout.store(cfg)
	return cfg.save(path) == OK


static func set_master_volume(val: float, tree: SceneTree = null, persist: bool = true) -> void:
	master_volume = clampf(val, 0.0, 1.0)
	apply_audio(tree)
	if persist:
		save_settings()


static func set_music_volume(val: float, tree: SceneTree = null, persist: bool = true) -> void:
	music_volume = clampf(val, 0.0, 1.0)
	apply_audio(tree)
	if persist:
		save_settings()


static func set_sfx_volume(val: float, tree: SceneTree = null, persist: bool = true) -> void:
	sfx_volume = clampf(val, 0.0, 1.0)
	apply_audio(tree)
	if persist:
		save_settings()


static func set_fullscreen(enabled: bool, persist: bool = true) -> void:
	fullscreen = enabled
	apply_video()
	if persist:
		save_settings()


static func set_sharp(enabled: bool) -> void:
	sharp = enabled
	apply_video()
	save_settings()


static func set_fresh_sfx(on: bool, tree: SceneTree = null, persist: bool = true) -> void:
	fresh_sfx = on
	var node: Node = tree.root.get_node_or_null("SFX") if tree != null and tree.root != null else null
	if node != null:
		node.call("set_fresh", on)
	if persist:
		save_settings()


static func apply_all(tree: SceneTree = null) -> void:
	apply_audio(tree)
	apply_video()


static func _ensure_bus(bus_name: String) -> int:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx >= 0:
		return idx
	var new_idx: int = AudioServer.bus_count
	AudioServer.add_bus(new_idx)
	AudioServer.set_bus_name(new_idx, bus_name)
	AudioServer.set_bus_send(new_idx, &"Master")
	return new_idx


static func _route_autoload_players(tree: SceneTree) -> void:
	if tree == null or tree.root == null:
		return
	var music_node: Node = tree.root.get_node_or_null("Music")
	if is_instance_valid(music_node):
		for ch: Node in music_node.get_children():
			if ch is AudioStreamPlayer:
				(ch as AudioStreamPlayer).bus = &"Music"
	var sfx_node: Node = tree.root.get_node_or_null("SFX")
	if is_instance_valid(sfx_node):
		for ch: Node in sfx_node.get_children():
			if ch is AudioStreamPlayer:
				(ch as AudioStreamPlayer).bus = &"SFX"


static func _apply_bus_linear(bus_idx: int, linear_val: float) -> void:
	if bus_idx < 0 or bus_idx >= AudioServer.bus_count:
		return
	var clamped: float = clampf(linear_val, 0.0, 1.0)
	if clamped <= 0.001:
		AudioServer.set_bus_mute(bus_idx, true)
		AudioServer.set_bus_volume_db(bus_idx, -80.0)
	else:
		AudioServer.set_bus_mute(bus_idx, false)
		AudioServer.set_bus_volume_db(bus_idx, linear_to_db(clamped))


static func apply_audio(tree: SceneTree = null) -> void:
	var master_idx: int = AudioServer.get_bus_index("Master")
	var music_idx: int = _ensure_bus("Music")
	var sfx_idx: int = _ensure_bus("SFX")
	_route_autoload_players(tree)
	_apply_bus_linear(master_idx, master_volume)
	_apply_bus_linear(music_idx, music_volume)
	_apply_bus_linear(sfx_idx, sfx_volume)


static func apply_video() -> void:
	# 无界面模式不调用窗口全屏 API，仅保留配置值
	if DisplayServer.get_name() == "headless":
		return
	if phone:
		var root: Window = (Engine.get_main_loop() as SceneTree).root
		root.scaling_3d_scale = clampf((900.0 if sharp else 680.0) / maxf(float(root.size.y), 1.0), 0.5, 1.0) # 三维画面固定画 680 线（清晰档 900 线）
		root.msaa_3d = Viewport.MSAA_DISABLED
		Engine.max_fps = 60
		Engine.max_physics_steps_per_frame = 4 # 手机一时跟不上就慢一点，别越卡越算、越算越卡
		return
	# 换地图也会走到这里：玩家自己点了最大化的窗口别缩回去，只有从全屏退出来才变回窗口
	var full: bool = DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
	if fullscreen != full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
