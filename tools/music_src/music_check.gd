extends Node
## 背景音乐自检：无窗口跑这个场景即可
##   godot --headless --path D:/ai/game_make res://tools/music_src/music_check.tscn
##   后面加 -- --title --stage --world=pop 则只查「封面 → 对局 → 回封面」
## 查换曲、加强层、顿帧、暂停、总线、释放、循环接缝和两层同步。

class FakeBoss:
	extends Node
	var kind: String = ""
	var dead: bool = false

	func is_defeated() -> bool:
		return dead


var _bad: int = 0
var _m: Node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_m = get_node("/root/Music")
	if OS.get_cmdline_user_args().has("--title"): # 单独查「封面 → 对局 → 回封面」，本节点要挂到根上才不会随场景被换掉
		if get_parent() == get_tree().root and get_tree().current_scene == self:
			var keep := Node.new()
			keep.set_script(get_script())
			get_tree().root.add_child.call_deferred(keep)
			return
		_title_trip()
		return
	_run()


func _ok(cond: bool, what: String) -> void:
	print("  [%s] %s" % ["通过" if cond else "失败", what])
	if not cond:
		_bad += 1


func _wait(sec: float) -> void: # 真实时间，不看 time_scale，也不怕暂停
	var t: int = Time.get_ticks_msec() + int(sec * 1000.0)
	while Time.get_ticks_msec() < t:
		await get_tree().process_frame


func _players() -> Array[AudioStreamPlayer]:
	var out: Array[AudioStreamPlayer] = []
	for c: Node in _m.get_children():
		if c is AudioStreamPlayer and not c.is_queued_for_deletion():
			out.append(c)
	return out


func _only(id: String) -> bool:
	var ps: Array[AudioStreamPlayer] = _players()
	return _m.call("current_world") == id and ps.size() == 1 and ps[0].name.begins_with("Bgm_" + id) and ps[0].playing


func _title_trip() -> void:
	var title: GDScript = load("res://title/title.gd")
	await _wait(0.5)
	title.call("back", get_tree())
	await _wait(3.5)
	_ok(get_tree().current_scene.scene_file_path == "res://title/title.tscn" and _only("title"), "真的封面场景在放 title")
	StageRun.start("ink", 0)
	get_tree().change_scene_to_file("res://scenes/main.tscn")
	await _wait(6.0)
	var want: String = StageRun.world if StageRun.active else "real"
	_ok(get_tree().current_scene.scene_file_path == "res://scenes/main.tscn" and _only(want), "进对局后自动松开，改放 %s" % want)
	title.call("back", get_tree())
	await _wait(3.5)
	_ok(_only("title"), "回封面又放 title")
	print("[music_check] 失败 %d 项" % _bad)
	get_tree().quit(1 if _bad > 0 else 0)


var _unit: float = 1.0 # mix_audio 的速度：让一个输出样本正好等于一个曲子样本


func _run() -> void:
	StageRun.stop()
	await _wait(1.9)
	_ok(_only("real"), "没进画时放 real")
	_ok(absf(_players()[0].volume_db - Tuning.MUSIC_VOLUME_DB) < 0.1, "淡入后音量等于 MUSIC_VOLUME_DB")
	_m.call("play_world", "title")
	await _wait(0.8)
	_ok(_players().size() == 2, "切到 title 途中新旧两首同时在响")
	await _wait(1.4)
	_ok(_only("title"), "play_world(title) 换好，旧曲已释放")
	var pos: float = _players()[0].get_playback_position()
	_m.call("play_world", "title")
	await _wait(0.5)
	_ok(_players().size() == 1 and _players()[0].get_playback_position() > pos, "重复调用不会重头放")
	_m.call("play_world", "story")
	await _wait(2.0)
	_ok(_only("story"), "play_world(story)")
	StageRun.start("ink", 0)
	await _wait(1.0)
	_ok(_m.call("current_world") == "story", "指定曲目期间不被关卡抢走")
	_m.call("follow_stage")
	await _wait(2.0)
	_ok(_only("ink"), "follow_stage 后跟随 StageRun.world")

	Engine.time_scale = 0.02
	StageRun.world = "pop"
	await _wait(2.0)
	_ok(_only("pop"), "time_scale=0.02 时照样按真实时间换完曲")
	Engine.time_scale = 1.0
	get_tree().paused = true
	StageRun.world = "op"
	await _wait(2.0)
	_ok(_only("op"), "暂停时照样换曲、播放")
	get_tree().paused = false

	var b := FakeBoss.new()
	add_child(b)
	b.add_to_group(&"maodie_boss")
	await _wait(1.9)
	var s: AudioStreamSynchronized = _players()[0].stream as AudioStreamSynchronized
	_ok(float(_m.call("boss_mix")) >= 0.999 and s != null, "Boss 在场，加强层淡入")
	_ok(absf(_players()[0].volume_db + s.get_sync_stream_volume(1) - Tuning.MUSIC_VOLUME_DB) < 0.1, "加强层满音量 = MUSIC_VOLUME_DB")
	b.dead = true
	await _wait(3.2)
	_ok(float(_m.call("boss_mix")) <= 0.001 and s.get_sync_stream_volume(1) <= -79.0, "Boss 倒下，加强层淡出")

	StageRun.start("crayon", WorldDefs.STAGES - 1)
	await _wait(2.0)
	_ok(_only("crayon"), "最后一关平时放 crayon")
	b.dead = false
	b.kind = "奶龙"
	await _wait(1.0)
	_ok(_m.call("current_world") == "crayon", "最后一关的中段 Boss 不触发终曲")
	b.kind = str(StageRun.def()["boss"])
	await _wait(2.0)
	_ok(_only("finale"), "关底 Boss（%s）触发终曲" % b.kind)
	b.dead = true
	await _wait(1.0)
	_ok(_m.call("current_world") == "finale", "打完关底，终曲放到这一关结束")
	b.queue_free()
	StageRun.start("grid", 1)
	await _wait(0.35)
	StageRun.world = "star" # 读到一半又换
	await _wait(0.35)
	StageRun.world = "monet"
	await _wait(2.2)
	_ok(_only("monet"), "连着快速换三次，只留最后一首")
	StageRun.world = "no_such_world"
	await _wait(2.0)
	_ok(_players().size() == 1 and _players()[0].name.begins_with("Bgm_bgm_main"), "没有曲子的画退回旧曲")

	GameSettings.apply_all(get_tree())
	StageRun.world = "neon"
	await _wait(2.0)
	_ok(_only("neon") and _players()[0].bus == &"Music", "播放器走 Music 总线")
	StageRun.stop()
	_offline()
	print("[music_check] 失败 %d 项" % _bad)
	get_tree().quit(1 if _bad > 0 else 0)


## 直接让解码器吐样本：循环点接得上不上、两层对不对齐
func _offline() -> void:
	# 按曲子自己的采样率取样本。引擎的变速系数只有 16 位精度，48000 输出时放一分钟会差出十来个样本，
	# 那是取样的误差，循环点本身没动，直接按输出采样率逐样本比会误报。
	var sr: float = 44100.0
	_unit = AudioServer.get_mix_rate() / sr * (1.0 + 1e-9)
	print("  混音采样率 %d，按 %d 比对" % [int(AudioServer.get_mix_rate()), int(sr)])
	for f: String in DirAccess.get_files_at("res://audio/music/worlds"):
		if not f.ends_with("_base.ogg.import"):
			continue
		var id: String = f.trim_suffix("_base.ogg.import")
		var base: AudioStreamOggVorbis = load("res://audio/music/worlds/%s_base.ogg" % id)
		base.loop = true
		var a: Dictionary = _seam(base, roundi(base.get_length() * sr))
		var good: bool = a.err < 0.02 and a.rms > 0.005 and a.wrong > 0.02 and a.jump < 1.5
		var line: String = "%-7s %.3f 秒 能量 %.3f 循环误差 %.4f（故意错 3 个样本 %.3f）接缝跳变/平常最大 %.2f" % [id, base.get_length(), a.rms, a.err, a.wrong, a.jump]
		var bp: String = "res://audio/music/worlds/%s_boss.ogg" % id
		if ResourceLoader.exists(bp):
			var boss: AudioStreamOggVorbis = load(bp)
			boss.loop = true
			var b: Dictionary = _seam(boss, roundi(base.get_length() * sr))
			var y: float = _sync_err(base, boss, roundi(base.get_length() * sr))
			good = good and is_equal_approx(boss.get_length(), base.get_length()) and b.err < 0.02 and b.rms > 0.005 and b.jump < 1.5 and y < 0.001
			line += " | 加强层 误差 %.4f 跳变 %.2f 两层同步误差 %.5f" % [b.err, b.jump, y]
		_ok(good, line)


func _skip(pb: AudioStreamPlayback, left: int) -> void:
	while left > 0:
		var k: int = mini(left, 16384)
		pb.mix_audio(_unit, k)
		left -= k


func _cmp(x: PackedVector2Array, y: PackedVector2Array, lag: int) -> float:
	var e: float = 0.0
	var p: float = 1e-12
	for i: int in range(64, 7000):
		e += (x[i] - y[i + lag]).length_squared()
		p += y[i].length_squared()
	return sqrt(e / p)


## 从头放一整圈再绕回来，和开头逐样本比；接缝处相邻样本的跳变和前后平常的最大跳变比
func _seam(st: AudioStream, n: int) -> Dictionary:
	var a: AudioStreamPlayback = st.instantiate_playback()
	a.start(0.0)
	var head: PackedVector2Array = a.mix_audio(_unit, 8192)
	_skip(a, n - 8192 - 2048)
	var across: PackedVector2Array = a.mix_audio(_unit, 2048 + 8192) # 跨过循环点
	var again: PackedVector2Array = across.slice(2048)
	var e: float = 0.0
	for i: int in range(64, 7000):
		e += head[i].length_squared()
	var usual: float = 1e-9
	var at: float = 0.0
	for i: int in range(1, 4096):
		var d: float = (across[i] - across[i - 1]).length()
		if absi(i - 2048) <= 4:
			at = maxf(at, d)
		else:
			usual = maxf(usual, d)
	return {"err": _cmp(again, head, 0), "wrong": _cmp(again, head, 3), "rms": sqrt(e / 6936.0), "jump": at / usual}


## 两层一起播 = 两层各自播再相加？在第二圈里比，绕过循环点以后还得对得上
func _sync_err(base: AudioStream, boss: AudioStream, n: int) -> float:
	var sync := AudioStreamSynchronized.new()
	sync.stream_count = 2
	sync.set_sync_stream(0, base)
	sync.set_sync_stream(1, boss)
	var ps: Array[AudioStreamPlayback] = [sync.instantiate_playback(), base.instantiate_playback(), boss.instantiate_playback()]
	var out: Array[PackedVector2Array] = []
	for p: AudioStreamPlayback in ps:
		p.start(0.0)
		_skip(p, n + 40000)
		out.append(p.mix_audio(_unit, 8192))
	var both := PackedVector2Array()
	both.resize(8192)
	for i: int in 8192:
		both[i] = out[1][i] + out[2][i]
	return _cmp(out[0], both, 0)
