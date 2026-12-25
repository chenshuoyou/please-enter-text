extends Control
# 音效试听：被替换的音效按“旧合成 → 新录音”成对播放，然后播奶家人 13 招连携音效
# 操作：空格 暂停/继续，← → 上一个/下一个，R 重播当前
const NAMES := {
	"maodie_hiss": "耄耋哈气", "nailong_laugh_long": "奶龙捧腹大笑（长）", "nailong_laugh_short": "奶龙笑（短）",
	"police_hit": "警察挨打（新：叠层版）", "sledge_slam": "大锤砸击（新：叠层版）", "katana_slash": "刀砍",
	"bomb_explode": "炸弹爆炸", "car_explode": "车辆爆炸", "tank_cannon": "坦克炮",
	"glass_hit": "敲玻璃", "wood_hit": "砸木头", "metal_hit": "砸金属", "wall_brick_hit": "砸砖墙", "wall_plaster_hit": "砸石膏墙",
	"pan_clang": "平底锅", "land_thud": "落地", "caught_thud": "被抓摔地", "nailong_hit": "奶龙 / 奶家人挨打（新：软弹叠层版）",
}
var items: Array = [] # 每项 {title, key, stream 或 null, pitch, db}
var idx := 0
var paused := false
var timer := 0.0
var player := AudioStreamPlayer.new()
var label := Label.new()
var hint := Label.new()
var burst_players: Array = []
var burst_times: Array = [] # 连击：单响之后再快速连打 3 下，模拟实战
var events: Array = [] # [时间, stream, 音高]
var ev_clock := 0.0
var burst_stream: AudioStream = null

func _build_woodseq() -> void:
	# 砸三下没碎 → 第四下碎掉，模拟实战
	var old_hit: Array = SFX.synth_backup.get("wood_hit", [])
	var old_brk: Array = SFX.synth_backup.get("wood_break", [])
	if not old_hit.is_empty() and not old_brk.is_empty():
		items.append({"title": "砸木头 · 原来的合成音\n砸三下 → 碎", "seq": [[0.0, old_hit[0]], [0.45, old_hit[0]], [0.9, old_hit[0]], [1.4, old_brk[0]]]})
	var nh: Array = SFX._sounds.get("wood_hit", [])
	var nb: Array = SFX._sounds.get("wood_break", [])
	if nh.size() >= 3 and not nb.is_empty():
		items.append({"title": "砸木头 · 新（crack08 三下 + impactwood01 加脆）\n砸三下 → 碎", "seq": [[0.0, nh[0]], [0.45, nh[1]], [0.9, nh[2]], [1.4, nb[0]]]})
		items.append({"title": "新 · 只听碎掉那一下\n响两遍", "stream": nb[0], "combo": 2, "gap": 1.1})


func _build_dir(dir_path: String, title: String) -> void:
	var cur: Array = SFX._sounds.get("wood_break", [])
	if not cur.is_empty():
		items.append({"title": "%s · 现在的（代码合成）\n响两遍" % title, "stream": cur[0], "combo": 2, "gap": 1.0})
	var names: Array = []
	for f: String in DirAccess.get_files_at(dir_path):
		if f.ends_with(".wav"): names.append(f)
	names.sort()
	for f: String in names:
		items.append({"title": "%s · %s\n响两遍" % [title, f.get_basename()], "stream": load(dir_path + "/" + f), "combo": 2, "gap": 1.0})


func _build_candidates3() -> void:
	var k2 = load("res://audio/sfx/police_kill.wav")
	var cur_brk: Array = SFX._sounds.get("wood_break", [])
	if not cur_brk.is_empty():
		items.append({"title": "木头折断 · 现在的（代码合成）\n响两遍", "stream": cur_brk[0], "combo": 2, "gap": 0.9})
	var brk := {"W1": "树枝 / 木棍“咔嚓”（短吱嘎→脆裂→纤维噼啪）", "W2": "木板断裂（吱嘎→带碎感的咔嚓→闷响→木屑落地）", "W3": "粗木梁两段断裂（“咔……咔嚓！”，更重）"}
	for c: String in brk.keys():
		items.append({"title": "木头折断 · 方案 %s\n%s\n响两遍" % [c, brk[c]], "stream": load("res://audio/sfx_cand3/wood_break_%s.wav" % c), "combo": 2, "gap": 1.0})
	var cur_hit: Array = SFX._sounds.get("police_hit", [])
	if not cur_hit.is_empty():
		items.append({"title": "打警察 · 现在的\n连打 6 下（升调）+ 击杀 K2", "stream": cur_hit[0], "combo": 6, "kill": k2})
	var hits := {"P1": "照 K2 缩短：厚、带碎感", "P2": "照 K2 缩短：更亮更脆"}
	for c: String in hits.keys():
		items.append({"title": "打警察 · 方案 %s：%s\n连打 6 下（升调）+ 击杀 K2" % [c, hits[c]], "stream": load("res://audio/sfx_cand3/police_hit_%s.wav" % c), "combo": 6, "kill": k2})


func _build_candidates2() -> void:
	var cur_hit: Array = SFX._sounds.get("police_hit", [])
	var cur_wood: Array = SFX._sounds.get("wood_hit", [])
	var k1 = load("res://audio/sfx_cand2/kill_K1.wav")
	var k2 = load("res://audio/sfx_cand2/kill_K2.wav")
	var hits := {"E": "拍打（短“啪”+“嗒”）", "F": "街机碎拳（带 8-bit 碎感）", "G": "多汁“噗”（亮、弹）"}
	if not cur_hit.is_empty():
		items.append({"title": "打警察 · 现在的\n连打 6 下（升调）+ 击杀 K1", "stream": cur_hit[0], "combo": 6, "kill": k1})
	for c: String in hits.keys():
		items.append({"title": "打警察 · 方案 %s：%s\n连打 6 下（升调）+ 击杀 K1" % [c, hits[c]], "stream": load("res://audio/sfx_cand2/police_hit_%s.wav" % c), "combo": 6, "kill": k1})
	var e_hit = load("res://audio/sfx_cand2/police_hit_E.wav")
	items.append({"title": "击杀奖励音 K1：轰 + 叮（带上行铃音）\n用方案 E 连打后击杀", "stream": e_hit, "combo": 4, "kill": k1})
	items.append({"title": "击杀奖励音 K2：街机“嘭咔”（更重，无铃音）\n用方案 E 连打后击杀", "stream": e_hit, "combo": 4, "kill": k2})
	var woods := {"E": "木鱼“笃”（高、短、干）", "F": "木板“咔嚓”（开裂+碎屑）", "G": "卡通“哐”（弹一点）"}
	if not cur_wood.is_empty():
		items.append({"title": "砸木头 · 现在的\n连砸 6 下（升调）", "stream": cur_wood[0], "combo": 6})
	for c: String in woods.keys():
		items.append({"title": "砸木头 · 方案 %s：%s\n连砸 6 下（升调）" % [c, woods[c]], "stream": load("res://audio/sfx_cand2/wood_hit_%s.wav" % c), "combo": 6})


func _build_candidates() -> void:
	var desc := {
		"police_hit": ["警察挨打", {"A": "肉感拍击（咔+啪+咚，无滑音）", "B": "重拳（更厚，带碎感）", "C": "卡通嘣（拍击+木鱼弹音）", "D": "脆响巴掌（亮、短）"}],
		"wood_hit": ["砸木头", {"A": "木块敲击（中音，干脆）", "B": "厚木板（低一点，带闷响）", "C": "木头开裂（高、脆，带碎屑噼啪）", "D": "空心木箱 / 木门"}],
	}
	for key: String in desc.keys():
		var nm: String = desc[key][0]
		var cur: Array = SFX._sounds.get(key, [])
		if not cur.is_empty():
			items.append({"title": "%s\n现在的（代码合成）" % nm, "stream": cur[0], "burst": true})
		for c: String in ["A", "B", "C", "D"]:
			var path := "res://audio/sfx_cand/%s_%s.wav" % [key, c]
			if ResourceLoader.exists(path):
				items.append({"title": "%s\n候选 %s：%s" % [nm, c, desc[key][1][c]], "stream": load(path), "burst": true})

func _ready() -> void:
	add_child(player)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new(); bg.color = Color(0.08, 0.08, 0.1); bg.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(bg)
	label.position = Vector2(60, 180); label.add_theme_font_size_override("font_size", 42); add_child(label)
	hint.position = Vector2(60, 60); hint.add_theme_font_size_override("font_size", 22); hint.modulate = Color(0.7, 0.7, 0.7)
	hint.text = "音效试听（每个先单响一下，再连打三下）   空格：暂停/继续   ← →：上一个/下一个   R：重播"; add_child(hint)
	await get_tree().process_frame
	for i in 3:
		var bp := AudioStreamPlayer.new(); add_child(bp); burst_players.append(bp)
	if OS.get_cmdline_user_args().has("--woodseq"):
		_build_woodseq()
		_play_current()
		return
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--dir="):
			_build_dir(a.substr(6), "木头碎裂（网上找的）")
			_play_current()
			return
	if OS.get_cmdline_user_args().has("--candidates3"):
		_build_candidates3()
		_play_current()
		return
	if OS.get_cmdline_user_args().has("--candidates2"):
		_build_candidates2()
		_play_current()
		return
	if OS.get_cmdline_user_args().has("--candidates"):
		_build_candidates()
		_play_current()
		return
	var order: Array = []
	var kept: Array = ["maodie_hiss", "nailong_laugh_long", "nailong_laugh_short"] # 已确认保留的放最后
	for k: String in SFX.RECORDED_SFX.keys():
		if not kept.has(k): order.append(k)
	order.append_array(kept)
	for key: String in order:
		var nm: String = NAMES.get(key, key)
		var old: Array = SFX.synth_backup.get(key, [])
		if not old.is_empty():
			items.append({"title": "%s\n旧：代码合成" % nm, "stream": old[0], "db": 0.0})
		for i in SFX._sounds.get(key, []).size():
			items.append({"title": "%s\n新：真实录音 %d" % [nm, i + 1], "stream": SFX._sounds[key][i], "db": 0.0})
	if OS.get_cmdline_user_args().has("--only-recorded"):
		_play_current()
		return
	var fam = load("res://boss/nailong_family_combos.gd")
	var names: Dictionary = {}
	for line: String in FileAccess.get_file_as_string("res://boss/nailong_family_combos.gd").split("\n"):
		var m := RegEx.create_from_string('^\\s*"([a-z_]+)": "(连携 · |终结技 · )(.+)",').search(line)
		if m: names[m.get_string(1)] = m.get_string(3)
	for id: String in fam.COMBO_SFX.keys():
		var e: Array = fam.COMBO_SFX[id]
		items.append({"title": "奶家人 · %s\n起手（%s）" % [names.get(id, id), e[0]], "key": e[0], "db": e[1], "pitch": e[2]})
		items.append({"title": "奶家人 · %s\n出招（%s）" % [names.get(id, id), e[3]], "key": e[3], "db": e[4], "pitch": e[5]})
	_play_current()

func _play_current() -> void:
	if idx >= items.size():
		label.text = "全部播完（%d 个）。按 ← 回看，或关闭窗口。" % items.size(); return
	var it: Dictionary = items[idx]
	var stream: AudioStream = it.get("stream")
	if stream == null:
		var arr: Array = SFX._sounds.get(String(it.get("key", "")), [])
		stream = arr[0] if not arr.is_empty() else null
	label.text = "%d / %d\n%s" % [idx + 1, items.size(), it["title"]]
	player.stream = stream
	player.pitch_scale = float(it.get("pitch", 1.0))
	player.volume_db = Tuning.SFX_MASTER_VOLUME_DB + float(it.get("db", 0.0))
	if stream: player.play()
	timer = (stream.get_length() / player.pitch_scale if stream else 0.5) + 0.9
	burst_times.clear()
	events.clear()
	ev_clock = 0.0
	if it.has("seq"):
		player.stop()
		for ev: Array in it["seq"]:
			events.append([float(ev[0]), ev[1], 1.0])
		timer = float(it["seq"][-1][0]) + 2.0
		return
	if int(it.get("combo", 0)) > 0 and stream:
		player.stop()
		var n: int = int(it["combo"])
		var gap: float = float(it.get("gap", 0.15))
		var rise: float = 0.06 if gap < 0.5 else 0.0
		for i in n:
			events.append([gap * i, stream, 1.0 + rise * i])
		if it.get("kill") != null:
			events.append([gap * n + 0.05, it["kill"], 1.0])
		timer = gap * n + 1.6
		return
	if it.get("burst", false) and stream:
		burst_stream = stream
		burst_times = [0.6, 0.78, 0.96]
		timer = 1.9

func _process(delta: float) -> void:
	if paused or idx >= items.size(): return
	if not events.is_empty():
		ev_clock += delta
		while not events.is_empty() and ev_clock >= float(events[0][0]):
			var ev: Array = events.pop_front()
			var ep: AudioStreamPlayer = burst_players[events.size() % burst_players.size()]
			ep.stream = ev[1]
			ep.pitch_scale = float(ev[2])
			ep.volume_db = Tuning.SFX_MASTER_VOLUME_DB
			ep.play()
	if not burst_times.is_empty():
		var elapsed: float = 1.9 - timer
		while not burst_times.is_empty() and elapsed >= float(burst_times[0]):
			burst_times.pop_front()
			var bp: AudioStreamPlayer = burst_players[burst_times.size() % burst_players.size()]
			bp.stream = burst_stream
			bp.pitch_scale = randf_range(0.92, 1.08)
			bp.volume_db = Tuning.SFX_MASTER_VOLUME_DB
			bp.play()
	timer -= delta
	if timer <= 0.0:
		idx += 1; _play_current()

func _unhandled_input(ev: InputEvent) -> void:
	if not (ev is InputEventKey and ev.pressed and not ev.echo): return
	match ev.keycode:
		KEY_SPACE: paused = not paused; hint.text = ("已暂停" if paused else "音效试听") + "   空格：暂停/继续   ← →：上一个/下一个   R：重播"
		KEY_RIGHT: idx = min(idx + 1, items.size()); _play_current()
		KEY_LEFT: idx = max(idx - 1, 0); _play_current()
		KEY_R: _play_current()
