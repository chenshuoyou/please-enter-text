extends Node

# 背景音乐总管（autoload「Music」，常驻，重开一局音乐不断）
#
# 每张画一首曲子，曲子由 tools/music_src/ 纯代码合成，放在 audio/music/worlds/：
#   <画id>_base.ogg  平时层
#   <画id>_boss.ogg  打 Boss 时叠上来的加强层（和平时层等长、同起点；可以没有）
# 两层装进同一个 AudioStreamSynchronized 里播，逐样本对齐，只调加强层的音量。
#
# 放哪首：
#   1. 有人调过 Music.play_world("title") → 放指定的，直到那个场景被换掉，或有人调 Music.follow_stage()
#   2. StageRun.active → 放 StageRun.world 那张画的；最后一关打关底 Boss 时换成终曲 "finale"
#   3. 其他情况 → 放 "real"
# 某首的文件不存在时退回旧曲 bgm_main.wav。
#
# 淡入淡出按真实时间走，不受顿帧（Engine.time_scale）和暂停影响；曲子用到才加载，淡出后释放。

const WORLD_DIR := "res://audio/music/worlds/"
const FALLBACK_PATH := "res://audio/music/bgm_main.wav"
const FALLBACK_ID := "bgm_main"
const DEFAULT_WORLD := "real"
const FINALE_ID := "finale"
const LAYERS: Array[String] = ["base", "boss"]

const POLL_SEC: float = 0.3 # 多久看一次该放哪首
const FADE_SEC: float = 1.2 # 换曲交叉淡化
const BOSS_IN_SEC: float = 1.2 # 加强层淡入
const BOSS_OUT_SEC: float = 2.5 # 加强层淡出
const BASE_DUCK_DB: float = -7.0 # 打 Boss 时平时层让一点（和 tools/music_src/zsong.py 的 BASE_DUCK 对应）
const SILENT_DB: float = -80.0


## 一首正在播（或正在淡出）的曲子
class Deck:
	extends RefCounted
	var id: String = ""
	var player: AudioStreamPlayer = null
	var sync: AudioStreamSynchronized = null # 没有加强层时为 null
	var gain: float = 0.0 # 0..1，换曲淡化进度


var _decks: Array[Deck] = []
var _want: String = "" # 现在该放的曲子
var _loading: String = "" # 正在后台读的曲子
var _orphans: Array[String] = [] # 读到一半又不要了的文件，读完要领走，不然一直占内存
var _pinned: String = "" # play_world() 指定的曲子
var _pin_scene: int = 0 # 指定时所在场景的实例号，场景换掉就自动松开
var _finale_index: int = -1 # 终曲在第几关响起的（响了就放到这一关结束）
var _finale_world: String = ""
var _boss_target: float = 0.0
var _boss_mix: float = 0.0
var _poll_left: float = 0.0
var _last_ms: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # 三选一、暂停菜单打开时音乐继续
	_last_ms = Time.get_ticks_msec()
	# 第一次选曲留到第一帧：那时主场景的 _ready 已经跑完，封面可能已经指定了曲子


func _exit_tree() -> void:
	# 曲子读到一半就退出游戏：把没领的领走，免得退出时报泄漏
	if _loading != "":
		for layer: String in LAYERS:
			_orphans.append(_path(_loading, layer))
		_loading = ""
	for p: String in _orphans:
		_take(p)
	_orphans.clear()


# ---------------------------------------------------------------- 对外接口

## 指定放哪首（例如 "title"、"story"、任何一张画的 id），1.2 秒交叉淡入淡出。
## 重复调用同一首不会重头放。调用者所在的场景被换掉后，自动回到「跟着关卡走」。
func play_world(id: String) -> void:
	_pinned = id
	_pin_scene = _scene_id()
	_poll_left = 0.0


## 取消指定，马上回到「跟着关卡走」
func follow_stage() -> void:
	_pinned = ""
	_pin_scene = 0
	_poll_left = 0.0


## 现在在放（或正要放）哪首
func current_world() -> String:
	return _want


## 加强层现在有多响，0..1
func boss_mix() -> float:
	return _boss_mix


# ---------------------------------------------------------------- 每帧

func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_msec()
	var dt: float = clampf(float(now - _last_ms) / 1000.0, 0.0, 0.25) # 卡顿一大下也别把淡化一步走完
	_last_ms = now
	_poll_left -= dt
	if _poll_left <= 0.0:
		_poll_left = POLL_SEC
		_poll()
	_check_loading()
	_fade(dt)


func _poll() -> void:
	var boss: Node = _alive_boss()
	var target: float = 1.0 if boss != null else 0.0
	if target != _boss_target:
		_boss_target = target
		print("[Music] 加强层%s | 当前曲目 %s" % ["淡入" if target > 0.0 else "淡出", _want])
	var id: String = _pick(boss)
	if id != _want:
		_want = id
		_request(id)
	_route_bus()


func _pick(boss: Node) -> String:
	if _pinned != "":
		var sid: int = _scene_id()
		if _pin_scene == 0:
			_pin_scene = sid # 指定时场景还没挂好，现在补记
		if sid == 0 or sid == _pin_scene:
			return _pinned
		_pinned = ""
		_pin_scene = 0
	if not StageRun.active:
		_finale_index = -1
		return DEFAULT_WORLD
	if _finale_index >= 0 and (_finale_index != StageRun.index or _finale_world != StageRun.world):
		_finale_index = -1
	if _finale_index < 0 and boss != null and (StageRun.is_last() or WorldDefs.LASTS.has(StageRun.world)) and str(boss.get("kind")) == str(StageRun.def().get("boss", "")):
		_finale_index = StageRun.index
		_finale_world = StageRun.world
	if _finale_index >= 0 and ResourceLoader.exists(_path(FINALE_ID, "base")):
		return FINALE_ID
	return StageRun.skin()


func _scene_id() -> int:
	var cs: Node = get_tree().current_scene
	return cs.get_instance_id() if is_instance_valid(cs) else 0


func _alive_boss() -> Node:
	for b: Node in get_tree().get_nodes_in_group(&"maodie_boss"):
		if not is_instance_valid(b) or b.is_queued_for_deletion():
			continue
		if b.has_method("is_defeated") and bool(b.call("is_defeated")):
			continue
		return b
	return null


# ---------------------------------------------------------------- 加载

func _path(id: String, layer: String) -> String:
	return "%s%s_%s.ogg" % [WORLD_DIR, id, layer]


func _find(id: String) -> Deck:
	for d: Deck in _decks:
		if d.id == id:
			return d
	return null


func _request(id: String) -> void:
	if _loading != "": # 上一首还没读完就又换了
		for layer: String in LAYERS:
			var old: String = _path(_loading, layer)
			if ResourceLoader.exists(old) and not _orphans.has(old):
				_orphans.append(old)
		_loading = ""
	if _find(id) != null:
		return # 还没淡完的旧曲又要用，直接淡回来
	if not ResourceLoader.exists(_path(id, "base")):
		push_warning("[Music] 没有「%s」的曲子，退回旧曲" % id)
		_start_fallback()
		return
	_loading = id
	for layer: String in LAYERS:
		var p: String = _path(id, layer)
		if _orphans.has(p):
			_orphans.erase(p) # 刚才已经在读了，接着用
		elif ResourceLoader.exists(p):
			ResourceLoader.load_threaded_request(p)


func _busy(p: String) -> bool:
	return ResourceLoader.exists(p) and ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_IN_PROGRESS


func _take(p: String) -> AudioStreamOggVorbis:
	if not ResourceLoader.exists(p):
		return null
	return ResourceLoader.load_threaded_get(p) as AudioStreamOggVorbis


func _check_loading() -> void:
	for i: int in range(_orphans.size() - 1, -1, -1):
		if not _busy(_orphans[i]):
			_take(_orphans[i])
			_orphans.remove_at(i)
	if _loading == "" or _busy(_path(_loading, "base")) or _busy(_path(_loading, "boss")):
		return
	var id: String = _loading
	_loading = ""
	var base: AudioStreamOggVorbis = _take(_path(id, "base"))
	var boss: AudioStreamOggVorbis = _take(_path(id, "boss"))
	if base == null:
		push_warning("[Music] 「%s」读取失败，退回旧曲" % id)
		_start_fallback()
		return
	base.loop = true
	base.loop_offset = 0.0
	if boss == null:
		_start(id, base, null)
		return
	boss.loop = true
	boss.loop_offset = 0.0
	var sync := AudioStreamSynchronized.new()
	sync.stream_count = 2
	sync.set_sync_stream(0, base)
	sync.set_sync_stream(1, boss)
	sync.set_sync_stream_volume(0, 0.0)
	sync.set_sync_stream_volume(1, SILENT_DB)
	_start(id, sync, sync)


func _start_fallback() -> void:
	if _find(FALLBACK_ID) != null:
		return
	var wav: AudioStreamWAV = load(FALLBACK_PATH) as AudioStreamWAV
	if wav == null:
		push_warning("[Music] 找不到背景音乐：" + FALLBACK_PATH)
		return
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = int(wav.get_length() * float(wav.mix_rate))
	_start(FALLBACK_ID, wav, null)


func _start(id: String, stream: AudioStream, sync: AudioStreamSynchronized) -> void:
	var d := Deck.new()
	d.id = id
	d.sync = sync
	d.player = AudioStreamPlayer.new()
	d.player.name = "Bgm_%s" % id
	d.player.bus = _bus()
	d.player.volume_db = SILENT_DB
	d.player.stream = stream
	add_child(d.player) # 必须是直接子节点：GameSettings 按这个找播放器挂总线
	d.player.play()
	_decks.append(d)
	print("[Music] 换曲 → %s | 加强层 %s | 总线 %s | 音量 %.1f dB" % [id, "有" if sync != null else "无", d.player.bus, Tuning.MUSIC_VOLUME_DB])


# ---------------------------------------------------------------- 总线与淡化

## 「Music」总线由 GameSettings 运行中才建，建好以后跟过去，音乐音量滑条才管用
func _bus() -> StringName:
	return &"Music" if AudioServer.get_bus_index(&"Music") >= 0 else &"Master"


func _route_bus() -> void:
	var b: StringName = _bus()
	for d: Deck in _decks:
		if d.player.bus != b:
			d.player.bus = b


func _fade(dt: float) -> void:
	_boss_mix = move_toward(_boss_mix, _boss_target, dt / (BOSS_IN_SEC if _boss_target > _boss_mix else BOSS_OUT_SEC))
	# 该放的那首还在读时 active 是 null：旧的先别淡，免得中间空一截
	var active: Deck = _find(_want)
	if active == null and _loading == "":
		active = _find(FALLBACK_ID)
	for i: int in range(_decks.size() - 1, -1, -1):
		var d: Deck = _decks[i]
		if active != null:
			d.gain = move_toward(d.gain, 1.0 if d == active else 0.0, dt / FADE_SEC)
			if d != active and d.gain <= 0.0:
				d.player.stop()
				d.player.stream = null
				d.player.queue_free()
				_decks.remove_at(i)
				print("[Music] 释放 %s" % d.id)
				continue
		var db: float = Tuning.MUSIC_VOLUME_DB + _curve_db(d.gain)
		if d.sync != null:
			db += BASE_DUCK_DB * _boss_mix
			d.sync.set_sync_stream_volume(1, _curve_db(_boss_mix) - BASE_DUCK_DB * _boss_mix) # 让的只是平时层，这里补回来
		d.player.volume_db = maxf(db, SILENT_DB)


## 等功率淡化曲线：两首交叉时总响度不塌
func _curve_db(g: float) -> float:
	return maxf(linear_to_db(maxf(sin(clampf(g, 0.0, 1.0) * PI * 0.5), 0.0001)), SILENT_DB)
