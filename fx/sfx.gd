extends Node

# 启动时程序化合成全部 16-bit 22050Hz 单声道音效，并使用 8 个播放器对象池播放

var _sounds: Dictionary = {} # key: String -> Array[AudioStreamWAV]
var _pool: Array[AudioStreamPlayer] = []
var _pool_cursor: int = 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_build_pool()
	_guard_master()
	_synthesize_all()
	_load_recorded_overrides()
	_load_boss_sounds()
	_keep_old()
	set_fresh(want_fresh())


func _build_pool() -> void:
	for i: int in range(Tuning.SFX_POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.bus = &"Master"
		add_child(player)
		_pool.append(player)


const BANK := "res://audio/sfx_synth.res"
const BANK_USER := "user://sfx_synth.res"


## 有存档就直接读（种子是固定的，和现算的一模一样）；没有或者 sfx.gd 改过，就算一遍存起来
func _synthesize_all() -> void:
	var src: String = (get_script() as GDScript).source_code
	var stamp: int = hash([src, Tuning.SFX_VARIANTS, Tuning.SFX_SAMPLE_RATE])
	for path: String in [BANK, BANK_USER]:
		if not ResourceLoader.exists(path):
			continue
		var bank: SfxBank = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as SfxBank
		if bank == null or bank.data.is_empty() or (src != "" and bank.stamp != stamp):
			continue
		for key: String in bank.data:
			var list: Array[AudioStreamWAV] = []
			for bytes: PackedByteArray in bank.data[key]:
				list.append(_wav(bytes))
			_sounds[key] = list
		return
	_synthesize_now()
	var made := SfxBank.new()
	made.stamp = stamp
	for key: String in _sounds:
		made.data[key] = (_sounds[key] as Array).map(func(w: AudioStreamWAV) -> PackedByteArray: return w.data)
	var to: String = BANK if OS.has_feature("editor") else BANK_USER
	var tmp: String = to.get_basename() + "_%d.res" % OS.get_process_id() # 先写临时名再改名，几个窗口同时开也不会读到半截
	if ResourceSaver.save(made, tmp, ResourceSaver.FLAG_COMPRESS) == OK:
		DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(to))


func _synthesize_now() -> void:
	var builders: Dictionary = {
		"whoosh": _gen_whoosh,
		"glass_hit": _gen_glass_hit,
		"glass_break": _gen_glass_break,
		"wood_hit": _gen_wood_hit,
		"wood_break": _gen_wood_break,
		"metal_hit": _gen_metal_hit,
		"metal_break": _gen_metal_break,
		"cloth_hit": _gen_cloth_hit,
		"cloth_break": _gen_cloth_break,
		"electric_hit": _gen_electric_hit,
		"electric_break": _gen_electric_break,
		"siren": _gen_siren,
		"dog_bark": _gen_dog_bark,
		"taser": _gen_taser,
		"player_hurt": _gen_player_hurt,
		"police_hit": _gen_police_hit,
		"caught_thud": _gen_caught_thud,
		"dash_whoosh": _gen_dash_whoosh,
		"dash_bonk": _gen_dash_bonk,
		"wall_plaster_hit": _gen_wall_plaster_hit,
		"wall_plaster_break": _gen_wall_plaster_break,
		"wall_brick_hit": _gen_wall_brick_hit,
		"wall_brick_break": _gen_wall_brick_break,
		"car_alarm": _gen_car_alarm,
		"police_arrive": _gen_police_arrive,
		"bomb_explode": _gen_bomb_explode,
		"car_explode": _gen_car_explode,
		"bomb_beep": _gen_bomb_beep,
		"bomb_bounce": _gen_bomb_bounce,
		"bomb_throw": _gen_bomb_throw,
		"bomb_jump_whoosh": _gen_bomb_jump_whoosh,
		"air_wind": _gen_air_wind,
		"land_thud": _gen_land_thud,
		"car_fire": _gen_car_fire,
		"bomb_pickup": _gen_bomb_pickup,
		"shard_pickup": _gen_shard_pickup,
		"card_slot_full": _gen_card_slot_full,
		"card_flip": _gen_card_flip,
		"card_shatter": _gen_card_shatter,
		"card_gold": _gen_card_gold,
		"card_reversed": _gen_card_reversed,
		"item_popup": _gen_item_popup,
		"item_select": _gen_item_select,
		"cicada_escape": _gen_cicada_escape,
		"gunshot": _gen_gunshot,
		"bullet_whiz": _gen_bullet_whiz,
		"parry_clang": _gen_parry_clang,
		"parry_perfect": _gen_parry_perfect,
		"shield_block": _gen_shield_block,
		"tank_cannon": _gen_tank_cannon,
		"heli_rotor": _gen_heli_rotor,
		"wall_concrete_hit": _gen_wall_concrete_hit,
		"wall_concrete_break": _gen_wall_concrete_break,
		"building_creak": _gen_building_creak,
		"building_collapse": _gen_building_collapse,
		"stamp_slam": _gen_stamp_slam,
		"breaking_news": _gen_breaking_news,
		"worker_yelp": _gen_worker_yelp,
		"construction_hammer": _gen_construction_hammer,
		"sledge_slam": _gen_sledge_slam,
		"chainsaw_buzz": _gen_chainsaw_buzz,
		"katana_slash": _gen_katana_slash,
		"flail_whirl": _gen_flail_whirl,
		"pan_clang": _gen_pan_clang,
		"beat_kick": _gen_beat_kick,
		"beat_hat": _gen_beat_hat,
		"nailgun_pop": _gen_nailgun_pop,
		"shotgun_blast": _gen_shotgun_blast,
		"rocket_launch": _gen_rocket_launch,
		"flame_whoosh": _gen_flame_whoosh,
		"chair_throw": _gen_chair_throw,
		"fish_slap": _gen_fish_slap,
		"fish_crit": _gen_fish_crit,
		"weapon_evolve": _gen_weapon_evolve,
		"enemy_windup": _gen_enemy_windup,
		"perfect_dodge": _gen_perfect_dodge,
		"net_charge": _gen_net_charge,
		"net_hit": _gen_net_hit,
		"molotov_throw": _gen_molotov_throw,
		"muscle_dog_roar": _gen_muscle_dog_roar,
		"maodie_hiss": _gen_maodie_hiss,
		"maodie_claw": _gen_maodie_claw,
		"maodie_roar": _gen_maodie_roar,
		"moto_rev": _gen_moto_rev,
		"sniper_shot": _gen_sniper_shot,
		"defuse_ok": _gen_defuse_ok,
		"ram_crash": _gen_ram_crash,
	}
	var base_seed: int = 4201
	for key: String in builders.keys():
		var fn: Callable = builders[key]
		var variants: Array[AudioStreamWAV] = []
		for v: int in range(Tuning.SFX_VARIANTS):
			var rng := RandomNumberGenerator.new()
			rng.seed = base_seed + v * 137
			var samples: PackedFloat32Array = fn.call(rng)
			variants.append(_samples_to_wav(samples))
		_sounds[key] = variants
		base_seed += 997


# 真实录音覆盖：同名 key 的合成音会被这里的录音替换（多个文件随机取一个变体）
const RECORDED_SFX: Dictionary = {
	"maodie_hiss": ["res://audio/sfx/maodie_hiss_1.wav", "res://audio/sfx/maodie_hiss_2.wav", "res://audio/sfx/maodie_hiss_3.wav", "res://audio/sfx/maodie_hiss_4.wav"],
	"nailong_laugh_long": ["res://audio/sfx/nailong_laugh_long.wav"],
	"nailong_laugh_short": ["res://audio/sfx/nailong_laugh_short.wav"],
	"police_kill": ["res://audio/sfx/police_kill.wav"], # 击杀奖励音（用户选的 K2，代码合成）
	"police_hit": ["res://audio/sfx/police_hit_P1.wav"], # 打警察（用户选的 P1，照 K2 配方缩短，代码合成）
	# 木头：用户选的 OpenGameArt CC0「35 wooden cracks」里 crack08（砸的每一下）和 impactwood01（碎掉那一下，已加脆并向 crack08 音色靠）
	"wood_hit": ["res://audio/sfx/wood_hit_1.wav", "res://audio/sfx/wood_hit_2.wav", "res://audio/sfx/wood_hit_3.wav"],
	"wood_break": ["res://audio/sfx/wood_break_1.wav"],
	"hit_sub": ["res://audio/sfx/hit_sub_1.wav", "res://audio/sfx/hit_sub_2.wav", "res://audio/sfx/hit_sub_3.wav"], # 重击垫底的一声“咚”（uptree/sfxgen/hit_sub.py）
}


var synth_backup: Dictionary = {} # 被录音替换前的合成音（试听对比用）


func _load_recorded_overrides() -> void:
	for key: String in RECORDED_SFX.keys():
		var variants: Array = []
		for path: String in RECORDED_SFX[key]:
			if ResourceLoader.exists(path):
				var stream: AudioStreamWAV = load(path) as AudioStreamWAV
				if stream != null:
					variants.append(stream)
		if not variants.is_empty():
			synth_backup[key] = _sounds.get(key, [])
			_sounds[key] = variants


# --- Boss 自己的声音（材料是本机模型出的，低频和瞬态是合成的；做法见 claude_work/uptree/sfxgen）---
const BOSS_SFX: Dictionary = { # 名字 → 有几个变体（uptree/sfxgen/reg.py 自动写的）
	"apple_fall": 3, "apple_splat": 2, "arm_sweep": 3, "ball_slam": 4, "bird_flap": 3, "blade_click": 2, "blade_hush": 1,
	"blade_line": 4, "block_drop": 4, "card_slide": 3, "cat_huh": 2, "cat_laser": 2, "cat_paw": 4, "chalk_boom": 3,
	"chalk_draw": 3, "chalk_ok": 1, "crayon_scribble": 3, "crayon_stroke": 3, "dog_bite": 3, "eraser_rub": 3, "flood_rise": 2,
	"giant_growl": 3, "giant_pant": 2, "giant_roar": 2, "giant_windup": 2, "gravity": 2, "lamp_ding": 3, "landslide": 2,
	"laser_rainbow": 2, "light_off": 1, "light_on": 1, "mountain_step": 3, "page_crumple": 2, "page_split": 3, "paper_rip_big": 2,
	"paper_slam": 4, "rock_rise": 2, "shadow_slap": 4, "stamp_big": 3, "stone_hop": 4, "stone_split": 3, "sword_crash": 3,
	"sword_grow": 2, "tape_rewind": 2, "tiny_squeak": 1, "wax_fill": 3, "whistle": 1,
}
const KIT_SFX: Dictionary = { # 新一批 Boss 的专属声音（爽感合成版，uptree/sfxgen/juice_set.py 出的）；kit_new 没开就继续借老声音
	"bubble_pop": 3, "glass_press": 3, "ink_splash": 3, "neon_boom": 2, "neon_on": 3, "neon_surge": 1, "neon_whoosh": 3,
	"page_rip": 3, "page_turn": 2, "slime_flat": 3, "slime_hit": 3, "slime_pop": 3, "slime_split": 3, "slime_whip": 3,
	"word_shout": 3, "word_slam": 3, "zap": 3, "zoom_hit": 3,
}
var kit_new: bool = false
const DUCK: Dictionary = { # 大动静响的时候音乐让一让：[压几 dB, 压多久]
	"giant_roar": [8.0, 1.5], "paper_rip_big": [7.0, 0.7], "sword_crash": [6.0, 0.35], "page_split": [5.0, 0.3],
	"paper_slam": [4.0, 0.15], "chalk_boom": [4.0, 0.2], "stone_split": [3.0, 0.1], "cat_paw": [3.0, 0.08], "gravity": [4.0, 0.6],
	"mountain_step": [4.0, 0.15], "stamp_big": [5.0, 0.25], "shadow_slap": [3.0, 0.1], "light_off": [9.0, 1.0],
}
var grand_new: bool = false # 大魔王用不用新声音
var _last_pick: Dictionary = {}
var _amp: AudioEffectAmplify = null
var _burst: Dictionary = {} # 同名声音挤在一起时用：[上次什么时候放的, 挤了几个]
const BURST_MS: int = 45
const BURST_CUT: float = 3.5 # 挤在一起的每多一个就轻这么多分贝；几个一样的叠在一起只会更爆，不会更有劲
var _duck_tw: Tween = null


func _load_boss_sounds() -> void:
	for key: String in BOSS_SFX:
		var variants: Array = []
		for i: int in range(int(BOSS_SFX[key])):
			var path: String = "res://audio/sfx/boss/%s_%d.wav" % [key, i + 1]
			if ResourceLoader.exists(path):
				variants.append(load(path))
		if not variants.is_empty():
			_sounds[key] = variants
	var kit_dir: String = "kit"
	for arg: String in OS.get_cmdline_user_args(): # 试听用：--kit-sfx 是甲版，--kit-sfx=b 乙版，--kit-sfx=c 丙版
		if arg.begins_with("--kit-sfx"):
			kit_new = true
			kit_dir = "kit_" + arg.get_slice("=", 1) if arg.contains("=") else "kit"
	if kit_new:
		for key: String in KIT_SFX:
			var kit: Array = []
			for i: int in range(int(KIT_SFX[key])):
				var at: String = "res://audio/sfx/%s/%s_%d.wav" % [kit_dir, key, i + 1]
				if ResourceLoader.exists(at):
					kit.append(load(at))
			if not kit.is_empty():
				_sounds[key] = kit
	if "--new-sfx" in OS.get_cmdline_user_args():
		grand_new = true
	elif "--old-sfx" in OS.get_cmdline_user_args():
		grand_new = false


# --- 新版音效（子智能体写的合成音，uptree/sfxgen 出的）：设置里能来回切，默认还是原版 ---
const FRESH_DIR := "res://audio/sfx/fresh/"
## 材料：打在谁身上就是什么声音；没写的按皮肉算
const MAT_OF: Dictionary = {
	"石膏大卫": "stone", "波普女王": "paper", "墨龙": "water", "格子巨人": "stone", "疯月亮": "stone", "莲池夫人": "water",
	"浪里恶鬼": "water", "底片先生": "film", "圆规死神": "metal", "影子先生": "film", "山神": "stone", "甲方": "soft",
	"招牌精": "neon", "主笔": "paper", "错版先生": "paper", "热感猎人": "neon", "变形虫": "jelly", "错觉师": "film",
	"闹钟怪": "metal", "贩卖机": "metal", "群主": "neon", "橡皮大王": "jelly", "大魔王": "paper", "课本": "paper",
}
const BLADES: Array[String] = ["katana", "chainsaw", "scythe", "sword", "axe"]
const FRESH_DB: float = 1.8 # 新版整体录得轻一点，补齐到和原版一样响
var fresh: bool = false
var _old: Dictionary = {}
var _new: Dictionary = {}


static func want_fresh() -> bool:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.has("--fresh-sfx"):
		return true
	if args.has("--old-sfx"):
		return false
	if not GameSettings.loaded:
		GameSettings.load_settings()
	return GameSettings.fresh_sfx


func _keep_old() -> void:
	_old = _sounds.duplicate()


## 换成新版 / 换回原版：新版里没有的名字照旧用原来的
func set_fresh(on: bool) -> void:
	if on == fresh:
		return
	fresh = on
	if on and _new.is_empty():
		_load_fresh()
	_sounds = _old.duplicate()
	if on:
		_sounds.merge(_new, true)
	grand_new = on or OS.get_cmdline_user_args().has("--new-sfx")


func _load_fresh() -> void:
	for file: String in ResourceLoader.list_directory(FRESH_DIR):
		if not file.ends_with(".wav"):
			continue
		var key: String = file.get_basename()
		key = key.substr(0, key.rfind("_"))
		if not _new.has(key):
			_new[key] = []
		(_new[key] as Array).append(load(FRESH_DIR + file))


# === 打击声的轻重：和画面用同一套分级（HitFeel 的 轻 / 中 / 重 / 打死）===
const HIT_VOL: Array[float] = [-5.0, -0.5, 2.0, 2.5] # 轻的要明显小下去，重的才显得重
const HIT_PITCH: Array[float] = [1.17, 1.0, 0.87, 0.84]
const HIT_WOBBLE: Array[float] = [0.06, 0.04, 0.025, 0.02]
## 一口气连着打时每一下的起伏：轻、更轻、回来、重
const BEAT: Array[Array] = [[0.0, 1.0], [-2.2, 1.05], [-1.0, 1.02], [1.5, 0.94]]
const BEAT_GAP: int = 900
var _hit_log: bool = OS.get_cmdline_user_args().has("--hit-log")
var _beat: int = -1
var _beat_ms: int = -10000
var _sub_ms: int = -10000
var _boss_avg: float = 0.0 # Boss 最近挨的伤害平均多少，用来比这一下算轻还是重


## 按轻重放一声打击。tier 用 HitFeel.LIGHT / MID / HEAVY / KILL
func hit(id: String, tier: int, vol: float = 0.0, pitch: float = 1.0) -> void:
	var now: int = Time.get_ticks_msec()
	if now - _beat_ms > BEAT_GAP:
		_beat = 0
	elif now - _beat_ms > 60: # 同一下打中好几个，只算一拍
		_beat = (_beat + 1) % BEAT.size()
	if now - _beat_ms > 60 or _beat_ms < 0:
		_beat_ms = now
	var b: Array = BEAT[_beat]
	if _hit_log:
		print("[打击] %s 档%d 拍%d" % [id, tier, _beat])
	var wob: float = HIT_WOBBLE[tier]
	play(id, vol + HIT_VOL[tier] + float(b[0]), pitch * HIT_PITCH[tier] * float(b[1]) * _rng.randf_range(1.0 - wob, 1.0 + wob))
	if tier >= 2 and now - _sub_ms > 90:
		_sub_ms = now
		play("hit_sub", vol + (0.0 if tier == 2 else 1.0), _rng.randf_range(0.92, 1.04))


## Boss 挨的这一下算轻还是重：和最近几下比，不和血条比（血太厚，比出来全是轻的）
func _boss_tier(dmg: int, crit: bool) -> int:
	var d: float = maxf(float(dmg), 1.0)
	if _boss_avg <= 0.0:
		_boss_avg = d
	var k: float = d / _boss_avg
	_boss_avg = lerpf(_boss_avg, d, 0.12)
	if crit or k > 1.7:
		return 2
	return 0 if k < 0.6 else 1


## Boss 挨打。原版：放原来那一声；新版：武器一层 + 材料一层，打石头像石头、打纸像纸。两版都分轻重
func boss_hurt(who: String, dmg: int, crit: bool, old: String = "police_hit", vol: float = 0.5) -> void:
	var tier: int = _boss_tier(dmg, crit)
	if not fresh:
		hit(old, tier, vol)
		return
	hit("mat_" + String(MAT_OF.get(who, "soft")), tier, 0.0)
	var me: Node = get_tree().get_first_node_in_group(&"player")
	var arm: String = String(me.call("get_active_melee_weapon_id")) if is_instance_valid(me) and me.has_method("get_active_melee_weapon_id") else ""
	play("atk_crit" if crit else ("atk_heavy" if arm == "sledgehammer" or tier >= 2 else ("atk_blade" if BLADES.has(arm) else "atk_blunt")), -3.0 + HIT_VOL[tier] * 0.7, HIT_PITCH[tier])


## 总出口装一个限幅器：十几个声音撞在一起会超过上限，不拦就是硬削平，听着是“爆”
func _guard_master() -> void:
	var idx: int = AudioServer.get_bus_index(&"Master")
	for i: int in range(AudioServer.get_bus_effect_count(idx)):
		if AudioServer.get_bus_effect(idx, i) is AudioEffectHardLimiter:
			return
	var lim := AudioEffectHardLimiter.new()
	lim.ceiling_db = -1.0
	lim.pre_gain_db = 0.0
	lim.release = 0.12
	AudioServer.add_bus_effect(idx, lim)


## 这一声该轻多少；挤得太多就不放了（返回 INF）
func _crowd(sound_name: String) -> float:
	var now: int = Time.get_ticks_msec()
	var b: Array = _burst.get(sound_name, [-1000, 0])
	var n: int = int(b[1]) + 1 if now - int(b[0]) < BURST_MS else 0
	_burst[sound_name] = [now, n]
	return INF if n > 3 else BURST_CUT * n


## 大魔王专用：开了新声音就放 id，没开就放原来借的那个
func grand(id: String, vol: float, pitch: float, old: String, old_vol: float = 0.0, old_pitch: float = -1.0) -> void:
	if grand_new and (id == "" or _sounds.has(id)):
		if id != "":
			play(id, vol, pitch)
	elif old != "":
		play(old, old_vol, old_pitch)


func _duck(db: float, hold: float) -> void:
	var idx: int = AudioServer.get_bus_index(&"Music")
	if idx < 0:
		return
	if _amp == null:
		_amp = AudioEffectAmplify.new()
		AudioServer.add_bus_effect(idx, _amp)
	if _duck_tw != null and _duck_tw.is_valid():
		_duck_tw.kill()
	_duck_tw = create_tween().set_ignore_time_scale(true)
	_duck_tw.tween_property(_amp, "volume_db", minf(-db, _amp.volume_db), 0.04)
	_duck_tw.tween_interval(hold)
	_duck_tw.tween_property(_amp, "volume_db", 0.0, 0.45)


func has_sound(id: String) -> bool:
	return _sounds.has(id)


func play(sound_name: String, volume_offset_db: float = 0.0, pitch_override: float = -1.0) -> void:
	if not _sounds.has(sound_name):
		return
	if DUCK.has(sound_name) and volume_offset_db > -4.0:
		_duck(DUCK[sound_name][0], DUCK[sound_name][1])
	var variants: Array = _sounds[sound_name]
	if variants.is_empty():
		return
	var cut: float = _crowd(sound_name)
	if is_inf(cut):
		return
	var pick: int = _rng.randi_range(0, variants.size() - 1)
	if variants.size() > 1 and pick == int(_last_pick.get(sound_name, -1)): # 同一个变体不连着放
		pick = (pick + 1) % variants.size()
	_last_pick[sound_name] = pick
	var stream: AudioStreamWAV = variants[pick]
	var player: AudioStreamPlayer = _acquire_player()
	player.stream = stream
	if pitch_override > 0.0:
		player.pitch_scale = pitch_override
	else:
		player.pitch_scale = _rng.randf_range(1.0 - Tuning.SFX_PITCH_VARIATION, 1.0 + Tuning.SFX_PITCH_VARIATION)
	player.volume_db = Tuning.SFX_MASTER_VOLUME_DB + volume_offset_db - cut + (FRESH_DB if fresh and _new.has(sound_name) else 0.0)
	player.play()


func _acquire_player() -> AudioStreamPlayer:
	for p: AudioStreamPlayer in _pool:
		if not p.playing:
			return p
	var chosen: AudioStreamPlayer = _pool[_pool_cursor]
	_pool_cursor = (_pool_cursor + 1) % _pool.size()
	return chosen


func _samples_to_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var count: int = samples.size()
	var data := PackedByteArray()
	data.resize(count * 2)
	for i: int in range(count):
		# 柔和限幅，避免破音刺耳
		var v: float = tanh(samples[i] * 1.15)
		var s: int = clampi(int(roundf(v * 30000.0)), -32768, 32767)
		data.encode_s16(i * 2, s)
	return _wav(data)


func _wav(data: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = Tuning.SFX_SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav


const NZ: float = 1.4754 # 白噪声幅度：采样率从 22050 提到 48000 后，要放大这么多，低中频才和原来一样响
const DF: float = 1.55 # 一阶差分高通的补偿，同上


func _gen_whoosh(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.14
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp: float = 0.0
	var hp_prev_in: float = 0.0
	var hp_prev_out: float = 0.0
	var cutoff_start: float = rng.randf_range(650.0, 850.0)
	var cutoff_end: float = rng.randf_range(190.0, 260.0)
	for i: int in range(n):
		var t: float = float(i) / sr
		var p: float = t / dur
		var env: float = sin(p * PI) * pow(1.0 - p, 0.7)
		var noise: float = rng.randf_range(-NZ, NZ)
		# 高通去极低频 + 扫频低通营造风声
		var hp: float = 0.96242 * (hp_prev_out + noise - hp_prev_in)
		hp_prev_in = noise
		hp_prev_out = hp
		var fc: float = lerpf(cutoff_start, cutoff_end, p)
		var alpha: float = clampf((TAU * fc) / (sr + TAU * fc), 0.01, 0.95)
		lp += alpha * (hp - lp)
		out[i] = lp * env * 0.65
	return out


func _gen_glass_hit(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.18
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var f1: float = rng.randf_range(2600.0, 3200.0)
	var f2: float = rng.randf_range(4100.0, 5100.0)
	var prev_n: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / sr
		var noise: float = rng.randf_range(-NZ, NZ)
		var hp: float = (noise - prev_n) * DF
		prev_n = noise
		var click: float = hp * exp(-t * 95.0) * 0.55
		var ting: float = (sin(TAU * f1 * t) * 0.45 + sin(TAU * f2 * t) * 0.35) * exp(-t * 28.0)
		out[i] = (click + ting) * 0.75
	return out


func _gen_glass_break(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.48
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	# 随机高音叮的频点与错开起振时间
	var ding_freqs: Array[float] = []
	var ding_delays: Array[float] = []
	var ding_decays: Array[float] = []
	for k: int in range(7):
		ding_freqs.append(rng.randf_range(2400.0, 6200.0))
		ding_delays.append(rng.randf_range(0.0, 0.14))
		ding_decays.append(rng.randf_range(14.0, 26.0))
	var prev_n: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / sr
		var noise: float = rng.randf_range(-NZ, NZ)
		var hp: float = (noise - prev_n) * DF
		prev_n = noise
		var shatter: float = hp * exp(-t * 14.0) * 0.65
		var dings: float = 0.0
		for k: int in range(ding_freqs.size()):
			var dt: float = t - ding_delays[k]
			if dt >= 0.0:
				dings += sin(TAU * ding_freqs[k] * dt) * exp(-dt * ding_decays[k]) * 0.20
		out[i] = (shatter + dings) * 0.85
	return out


func _gen_wood_hit(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.20
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	var f_start: float = rng.randf_range(165.0, 195.0)
	var f_end: float = rng.randf_range(68.0, 86.0)
	var lp: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / sr
		var freq: float = lerpf(f_start, f_end, clampf(t / 0.09, 0.0, 1.0))
		phase += TAU * freq / sr
		var thud: float = sin(phase) * exp(-t * 22.0) * 0.85
		var noise: float = rng.randf_range(-NZ, NZ)
		lp += 0.10786 * (noise - lp)
		var knock: float = lp * exp(-t * 55.0) * 0.75
		out[i] = (thud + knock) * 0.85
	return out


func _gen_wood_break(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.42
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	var crack_times: Array[float] = [0.0, rng.randf_range(0.045, 0.075), rng.randf_range(0.11, 0.16)]
	var lp: float = 0.0
	var f_wood: float = rng.randf_range(260.0, 340.0)
	for i: int in range(n):
		var t: float = float(i) / sr
		var freq: float = lerpf(150.0, 52.0, clampf(t / 0.14, 0.0, 1.0))
		phase += TAU * freq / sr
		var thud: float = sin(phase) * exp(-t * 14.0) * 0.75
		var noise: float = rng.randf_range(-NZ, NZ)
		lp += 0.17954 * (noise - lp)
		var cracks: float = 0.0
		for ct: float in crack_times:
			var dt: float = t - ct
			if dt >= 0.0:
				var snap: float = (lp * 1.1 + sin(TAU * f_wood * dt) * 0.45) * exp(-dt * 42.0)
				cracks += snap * 0.55
		out[i] = (thud + cracks) * 0.88
	return out


func _gen_metal_hit(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.42
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	# 非整数倍泛音叠加产生金属"当"声与回响
	var base: float = rng.randf_range(340.0, 410.0)
	var ratios: Array[float] = [1.0, 1.618, 2.57, 3.89, 5.43]
	var amps: Array[float] = [0.45, 0.36, 0.28, 0.20, 0.14]
	var decays: Array[float] = [8.5, 11.0, 14.5, 19.0, 25.0]
	for i: int in range(n):
		var t: float = float(i) / sr
		var ring: float = 0.0
		for k: int in range(ratios.size()):
			ring += sin(TAU * base * ratios[k] * t) * amps[k] * exp(-t * decays[k])
		var impact: float = rng.randf_range(-NZ, NZ) * exp(-t * 120.0) * 0.55
		out[i] = (ring + impact) * 0.78
	return out


func _gen_metal_break(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.60
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var base: float = rng.randf_range(210.0, 260.0)
	var ratios: Array[float] = [1.0, 1.54, 2.38, 3.71, 5.19, 6.84]
	var amps: Array[float] = [0.50, 0.40, 0.30, 0.24, 0.18, 0.12]
	var decays: Array[float] = [5.5, 7.2, 9.5, 13.0, 17.5, 22.0]
	var rattle_delay: float = rng.randf_range(0.11, 0.17)
	for i: int in range(n):
		var t: float = float(i) / sr
		var ring: float = 0.0
		for k: int in range(ratios.size()):
			ring += sin(TAU * base * ratios[k] * t) * amps[k] * exp(-t * decays[k])
		var crash: float = rng.randf_range(-NZ, NZ) * exp(-t * 36.0) * 0.55
		var rattle: float = 0.0
		if t > rattle_delay:
			var dt: float = t - rattle_delay
			rattle = sin(TAU * base * 3.1 * dt) * exp(-dt * 24.0) * 0.28
		out[i] = (ring + crash + rattle) * 0.80
	return out


func _gen_cloth_hit(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.18
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp1: float = 0.0
	var lp2: float = 0.0
	var f0: float = rng.randf_range(78.0, 96.0)
	for i: int in range(n):
		var t: float = float(i) / sr
		var noise: float = rng.randf_range(-NZ, NZ)
		lp1 += 0.06694 * (noise - lp1)
		lp2 += 0.06694 * (lp1 - lp2)
		var poof: float = lp2 * exp(-t * 24.0) * 1.4
		var body: float = sin(TAU * f0 * t) * exp(-t * 30.0) * 0.45
		out[i] = (poof + body) * 0.85
	return out


func _gen_cloth_break(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.38
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	# 状态变量带通滤波器，中心频率扫频模拟撕布声 + 软噗声
	var bp_low: float = 0.0
	var bp_band: float = 0.0
	var lp_poof: float = 0.0
	var f_start: float = rng.randf_range(520.0, 720.0)
	var f_end: float = rng.randf_range(1900.0, 2500.0)
	for i: int in range(n):
		var t: float = float(i) / sr
		var p: float = t / dur
		var noise: float = rng.randf_range(-NZ, NZ)
		var fc: float = lerpf(f_start, f_end, p)
		var f: float = clampf(2.0 * sin(PI * fc / sr), 0.02, 0.85)
		var q: float = 0.32
		var bp_high: float = noise - bp_low - q * bp_band
		bp_band += f * bp_high
		bp_low += f * bp_band
		# 撕裂抖动包络
		var rip_env: float = sin(p * PI) * (0.7 + 0.3 * sin(TAU * 28.0 * t))
		lp_poof += 0.05703 * (noise - lp_poof)
		var poof: float = lp_poof * exp(-t * 20.0) * 1.1
		out[i] = (bp_band * rip_env * 0.85 + poof * 0.65) * 0.85
	return out


func _gen_electric_hit(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.22
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var buzz_freq: float = rng.randf_range(105.0, 135.0)
	for i: int in range(n):
		var t: float = float(i) / sr
		# 电流方波/锯齿感滋啦 + 高频噼啪
		var saw: float = fmod(t * buzz_freq, 1.0) * 2.0 - 1.0
		var crackle: float = 0.0
		if rng.randf() < 0.10106:
			crackle = rng.randf_range(-NZ, NZ)
		var env: float = exp(-t * 16.0)
		var mod: float = 0.6 + 0.4 * sin(TAU * 42.0 * t)
		out[i] = (saw * 0.45 + crackle * 0.75) * env * mod * 0.80
	return out


func _gen_electric_break(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.46
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	# 显像管"啵"（快速下扫共鸣正弦）+ 电流滋啦爆发
	var pop_phase: float = 0.0
	var pop_start: float = rng.randf_range(780.0, 960.0)
	var pop_end: float = rng.randf_range(75.0, 105.0)
	var buzz_freq: float = rng.randf_range(110.0, 145.0)
	for i: int in range(n):
		var t: float = float(i) / sr
		var pop_f: float = lerpf(pop_start, pop_end, clampf(t / 0.11, 0.0, 1.0))
		pop_phase += TAU * pop_f / sr
		var pop: float = sin(pop_phase) * exp(-t * 18.0) * 0.85
		var saw: float = fmod(t * buzz_freq, 1.0) * 2.0 - 1.0
		var crackle: float = rng.randf_range(-NZ, NZ) if rng.randf() < 0.13781 else 0.0
		var zap_env: float = exp(-t * 8.0) * (0.55 + 0.45 * sin(TAU * 36.0 * t))
		var zap: float = (saw * 0.35 + crackle * 0.65) * zap_env
		out[i] = (pop + zap) * 0.82
	return out


func _gen_siren(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 两音交替警笛，持续 3 秒
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 3.0
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var f_low: float = rng.randf_range(640.0, 680.0)
	var f_high: float = rng.randf_range(870.0, 920.0)
	var phase: float = 0.0
	var cur_freq: float = f_low
	for i: int in range(n):
		var t: float = float(i) / sr
		var step_idx: int = int(floorf(t / 0.36))
		var target_f: float = f_high if (step_idx % 2 == 0) else f_low
		cur_freq = lerpf(cur_freq, target_f, 0.00553)
		phase += TAU * cur_freq / sr
		var fade_in: float = clampf(t / 0.12, 0.0, 1.0)
		var fade_out: float = clampf((dur - t) / 0.35, 0.0, 1.0)
		var env: float = fade_in * fade_out
		var wave: float = sin(phase) * 0.65 + sin(phase * 2.0) * 0.18 + sin(phase * 3.0) * 0.08
		out[i] = wave * env * 0.42
	return out


func _gen_dog_bark(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 短促两声汪汪叫（下滑共鸣音 + 低吼噪声）
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.36
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var bark_starts: Array[float] = [0.0, rng.randf_range(0.15, 0.19)]
	var f0: float = rng.randf_range(410.0, 470.0)
	var f1: float = rng.randf_range(185.0, 225.0)
	var lp: float = 0.0
	var phase: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / sr
		var noise: float = rng.randf_range(-NZ, NZ)
		lp += 0.12379 * (noise - lp)
		var sum_s: float = 0.0
		for bs: float in bark_starts:
			var dt: float = t - bs
			if dt >= 0.0 and dt < 0.13:
				var p: float = dt / 0.13
				var freq: float = lerpf(f0, f1, p * p)
				phase += TAU * freq / sr
				var env: float = sin(p * PI) * exp(-dt * 8.0)
				var tone: float = sin(phase) * 0.6 + sin(phase * 2.1) * 0.3 + lp * 0.45
				sum_s += tone * env
		out[i] = sum_s * 0.85
	return out


func _gen_taser(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 电棍“滋”声：高频电流弧光 + 125Hz 锯齿嗡鸣
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.34
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var buzz_f: float = rng.randf_range(118.0, 138.0)
	var prev_n: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / sr
		var p: float = t / dur
		var env: float = clampf(t / 0.015, 0.0, 1.0) * pow(1.0 - p, 0.45)
		var saw: float = fmod(t * buzz_f, 1.0) * 2.0 - 1.0
		var sq: float = 1.0 if sin(TAU * buzz_f * 2.0 * t) >= 0.0 else -1.0
		var noise: float = rng.randf_range(-NZ, NZ)
		var hp: float = (noise - prev_n) * DF
		prev_n = noise
		var arc: float = hp * (1.2 if rng.randf() < 0.16078 else 0.35)
		var mod: float = 0.65 + 0.35 * sin(TAU * 54.0 * t)
		out[i] = (saw * 0.38 + sq * 0.22 + arc * 0.65) * env * mod * 0.78
	return out


func _gen_player_hurt(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 玩家受伤的闷哼 + 钝击声
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.22
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var f_start: float = rng.randf_range(195.0, 225.0)
	var f_end: float = rng.randf_range(102.0, 122.0)
	var phase: float = 0.0
	var lp: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / sr
		var p: float = t / dur
		var freq: float = lerpf(f_start, f_end, clampf(p * 1.2, 0.0, 1.0))
		phase += TAU * freq / sr
		var env: float = clampf(t / 0.012, 0.0, 1.0) * exp(-t * 14.0)
		var grunt: float = (sin(phase) * 0.68 + sin(phase * 2.0) * 0.22) * env
		var noise: float = rng.randf_range(-NZ, NZ)
		lp += 0.07697 * (noise - lp)
		var thud: float = lp * exp(-t * 36.0) * 0.95
		out[i] = (grunt + thud) * 0.88
	return out


func _gen_police_hit(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 警察挨打的“砰” + 短促下滑“哎哟”音
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.25
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var f_start: float = rng.randf_range(510.0, 580.0)
	var f_end: float = rng.randf_range(195.0, 240.0)
	var ouch_phase: float = 0.0
	var thud_phase: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / sr
		# 砰（低频冲击）
		var thud_f: float = lerpf(170.0, 58.0, clampf(t / 0.08, 0.0, 1.0))
		thud_phase += TAU * thud_f / sr
		var thud: float = sin(thud_phase) * exp(-t * 28.0) * 0.85
		# 哎哟（略延后 0.02s 的滑落音）
		var ouch: float = 0.0
		var dt: float = t - 0.018
		if dt >= 0.0:
			var p: float = clampf(dt / 0.20, 0.0, 1.0)
			var of: float = lerpf(f_start, f_end, p * p)
			ouch_phase += TAU * of / sr
			var o_env: float = sin(p * PI) * exp(-dt * 6.5)
			ouch = (sin(ouch_phase) * 0.55 + sin(ouch_phase * 2.0) * 0.20) * o_env
		out[i] = (thud + ouch) * 0.86
	return out


func _gen_caught_thud(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 被捕时喜剧感厚重的一声“咚”
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.55
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var f_start: float = rng.randf_range(128.0, 142.0)
	var f_end: float = rng.randf_range(38.0, 46.0)
	var phase: float = 0.0
	var lp: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / sr
		var freq: float = lerpf(f_start, f_end, clampf(t / 0.22, 0.0, 1.0))
		phase += TAU * freq / sr
		var boom: float = (sin(phase) * 0.88 + sin(phase * 1.5) * 0.22) * exp(-t * 5.8)
		var noise: float = rng.randf_range(-NZ, NZ)
		lp += 0.11845 * (noise - lp)
		var slap: float = lp * exp(-t * 48.0) * 0.9
		out[i] = (boom + slap) * 0.95
	return out


func _gen_dash_whoosh(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 冲撞破风“呼！”：低频气浪 + 宽带扫频风声
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.24
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp: float = 0.0
	var hp_prev_in: float = 0.0
	var hp_prev_out: float = 0.0
	var phase: float = 0.0
	var f_cut_start: float = rng.randf_range(1150.0, 1450.0)
	var f_cut_end: float = rng.randf_range(220.0, 310.0)
	for i: int in range(n):
		var t: float = float(i) / sr
		var p: float = t / dur
		var env: float = pow(clampf(p / 0.16, 0.0, 1.0), 0.7) * pow(1.0 - p, 1.15)
		var noise: float = rng.randf_range(-NZ, NZ)
		var hp: float = 0.94297 * (hp_prev_out + noise - hp_prev_in)
		hp_prev_in = noise
		hp_prev_out = hp
		var fc: float = lerpf(f_cut_start, f_cut_end, p)
		var alpha: float = clampf((TAU * fc) / (sr + TAU * fc), 0.01, 0.95)
		lp += alpha * (hp - lp)
		var sub_f: float = lerpf(160.0, 58.0, p)
		phase += TAU * sub_f / sr
		var puff: float = sin(phase) * exp(-t * 18.0) * 0.42
		out[i] = (lp * 1.15 + puff) * env * 0.92
	return out


func _gen_dash_bonk(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 撞砖墙没撞穿的喜剧感闷响“咚！”
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.30
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	var boing_phase: float = 0.0
	var lp: float = 0.0
	var f0: float = rng.randf_range(145.0, 175.0)
	for i: int in range(n):
		var t: float = float(i) / sr
		var f_thud: float = lerpf(f0, 48.0, clampf(t / 0.10, 0.0, 1.0))
		phase += TAU * f_thud / sr
		var thud: float = sin(phase) * exp(-t * 16.0) * 0.85
		var f_boing: float = 210.0 + sin(t * 42.0) * 35.0
		boing_phase += TAU * f_boing / sr
		var boing: float = sin(boing_phase) * exp(-t * 12.0) * 0.32
		var noise: float = rng.randf_range(-NZ, NZ)
		lp += 0.09743 * (noise - lp)
		var slap: float = lp * exp(-t * 42.0) * 0.85
		out[i] = (thud + boing + slap) * 0.92
	return out


func _gen_wall_plaster_hit(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 石膏板空心闷响
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.22
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	var lp: float = 0.0
	var f0: float = rng.randf_range(130.0, 155.0)
	for i: int in range(n):
		var t: float = float(i) / sr
		var freq: float = lerpf(f0, 62.0, clampf(t / 0.09, 0.0, 1.0))
		phase += TAU * freq / sr
		var hollow: float = (sin(phase) * 0.8 + sin(phase * 1.8) * 0.25) * exp(-t * 22.0)
		var noise: float = rng.randf_range(-NZ, NZ)
		lp += 0.16236 * (noise - lp)
		var grit: float = lp * exp(-t * 38.0) * 0.65
		out[i] = (hollow + grit) * 0.86
	return out


func _gen_wall_plaster_break(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 石膏板一撞就穿的脆裂崩塌 + 粉尘沙沙声
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.44
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	var lp: float = 0.0
	var snaps: Array[float] = [0.0, rng.randf_range(0.03, 0.06), rng.randf_range(0.08, 0.13)]
	for i: int in range(n):
		var t: float = float(i) / sr
		var freq: float = lerpf(138.0, 44.0, clampf(t / 0.14, 0.0, 1.0))
		phase += TAU * freq / sr
		var boom: float = sin(phase) * exp(-t * 12.0) * 0.78
		var noise: float = rng.randf_range(-NZ, NZ)
		lp += 0.19716 * (noise - lp)
		var crack_sum: float = 0.0
		for st: float in snaps:
			var dt: float = t - st
			if dt >= 0.0:
				crack_sum += lp * exp(-dt * 28.0) * 0.65
		var dust: float = noise * exp(-t * 7.5) * 0.26
		out[i] = (boom + crack_sum + dust) * 0.90
	return out


func _gen_wall_brick_hit(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 红砖墙沉重硬闷响 + 石屑摩擦
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.20
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	var lp: float = 0.0
	var f0: float = rng.randf_range(195.0, 235.0)
	for i: int in range(n):
		var t: float = float(i) / sr
		var freq: float = lerpf(f0, 74.0, clampf(t / 0.07, 0.0, 1.0))
		phase += TAU * freq / sr
		var impact: float = (sin(phase) * 0.75 + sin(phase * 2.4) * 0.28) * exp(-t * 28.0)
		var noise: float = rng.randf_range(-NZ, NZ)
		lp += 0.24015 * (noise - lp)
		var chip: float = lp * exp(-t * 46.0) * 0.72
		out[i] = (impact + chip) * 0.88
	return out


func _gen_wall_brick_break(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 砖墙碎裂：厚重轰响 + 连续砖块磕碰滚动声
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.62
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	var lp: float = 0.0
	var clacks: Array[float] = [0.02, 0.08, 0.14, 0.22, 0.31, 0.41]
	var clack_freqs: Array[float] = []
	for _k: int in range(clacks.size()):
		clack_freqs.append(rng.randf_range(310.0, 560.0))
	for i: int in range(n):
		var t: float = float(i) / sr
		var freq: float = lerpf(125.0, 38.0, clampf(t / 0.18, 0.0, 1.0))
		phase += TAU * freq / sr
		var crumble: float = sin(phase) * exp(-t * 8.5) * 0.85
		var noise: float = rng.randf_range(-NZ, NZ)
		lp += 0.15113 * (noise - lp)
		var rubble: float = lp * exp(-t * 6.0) * 0.55
		var clack_sum: float = 0.0
		for k: int in range(clacks.size()):
			var dt: float = t - clacks[k]
			if dt >= 0.0 and dt < 0.09:
				clack_sum += (sin(TAU * clack_freqs[k] * dt) * 0.5 + noise * 0.4) * exp(-dt * 48.0) * 0.34
		out[i] = (crumble + rubble + clack_sum) * 0.92
	return out


func _gen_car_alarm(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 经典车辆防盗警报（1.2 秒循环单元：两声尖锐双音喇叭滴滴 + 急促蜂鸣）
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 1.2
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var f_horn_a: float = rng.randf_range(445.0, 470.0)
	var f_horn_b: float = rng.randf_range(560.0, 595.0)
	var f_chirp: float = rng.randf_range(1380.0, 1520.0)
	for i: int in range(n):
		var t: float = float(i) / sr
		var cyc: float = fmod(t, 0.40)
		var env: float = 0.0
		if cyc < 0.22:
			env = clampf(cyc / 0.015, 0.0, 1.0) * clampf((0.22 - cyc) / 0.02, 0.0, 1.0)
		var horn: float = sin(TAU * f_horn_a * t) * 0.45 + sin(TAU * f_horn_b * t) * 0.42 + sin(TAU * f_horn_a * 2.0 * t) * 0.16
		var chirp: float = sin(TAU * (f_chirp + sin(t * 28.0) * 140.0) * t) * 0.24
		out[i] = (horn + chirp) * env * 0.46
	return out


func _gen_police_arrive(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 警车急刹停车 + 短促一声警笛“呜哇”
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.95
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var f_lo: float = rng.randf_range(620.0, 670.0)
	var f_hi: float = rng.randf_range(1080.0, 1180.0)
	var phase: float = 0.0
	var prev_n: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / sr
		var p: float = t / dur
		var freq: float = lerpf(f_lo, f_hi, sin(p * PI))
		phase += TAU * freq / sr
		var siren_env: float = sin(p * PI) * 0.48
		var siren_s: float = (sin(phase) * 0.72 + sin(phase * 2.0) * 0.18) * siren_env
		var noise: float = rng.randf_range(-NZ, NZ)
		var hp: float = (noise - prev_n) * DF
		prev_n = noise
		var screech: float = (sin(TAU * 1850.0 * t) * 0.22 + hp * 0.18) * exp(-t * 5.2) * 0.35
		out[i] = (siren_s + screech) * 0.85
	return out


func _gen_bomb_explode(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 厚重爆炸声：超低频轰鸣 + 冲击波气浪 + 噼啪碎响 + 浑厚尾音
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 1.05
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var sub_phase: float = 0.0
	var punch_phase: float = 0.0
	var lp_rumble: float = 0.0
	var lp_mid: float = 0.0
	var prev_n: float = 0.0
	var crackles: Array[float] = []
	for _k: int in range(10):
		crackles.append(rng.randf_range(0.04, 0.58))
	for i: int in range(n):
		var t: float = float(i) / sr
		# 1. 低频下扫主轰鸣（115Hz -> 24Hz）
		var f_sub: float = lerpf(115.0, 24.0, clampf(t / 0.32, 0.0, 1.0))
		sub_phase += TAU * f_sub / sr
		var boom: float = (sin(sub_phase) * 0.95 + sin(sub_phase * 2.0) * 0.25) * exp(-t * 3.6)
		# 2. 起爆瞬时重击（0~0.08s）
		var f_punch: float = lerpf(240.0, 48.0, clampf(t / 0.06, 0.0, 1.0))
		punch_phase += TAU * f_punch / sr
		var punch: float = sin(punch_phase) * exp(-t * 24.0) * 0.85
		# 3. 滚滚低频轰隆尾音 + 中频气浪噪声
		var noise: float = rng.randf_range(-NZ, NZ)
		lp_rumble += 0.02093 * (noise - lp_rumble)
		lp_mid += 0.10786 * (noise - lp_mid)
		var rumble: float = lp_rumble * 2.4 * exp(-t * 2.6)
		var blast_air: float = lp_mid * 1.15 * exp(-t * 7.2)
		# 4. 噼啪碎块迸裂声
		var hp: float = (noise - prev_n) * DF
		prev_n = noise
		var crack_sum: float = 0.0
		for ct: float in crackles:
			var dt: float = t - ct
			if dt >= 0.0 and dt < 0.045:
				crack_sum += hp * exp(-dt * 75.0) * 0.55
		var raw: float = boom * 0.95 + punch + rumble + blast_air + crack_sum
		out[i] = tanh(raw * 1.25) * 0.96
	return out


func _gen_car_explode(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 汽车大爆炸：更低沉、更持久、带金属撕裂与玻璃爆碎感
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 1.50
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var sub_phase: float = 0.0
	var lp_deep: float = 0.0
	var lp_mid: float = 0.0
	var prev_n: float = 0.0
	var metal_base: float = rng.randf_range(190.0, 240.0)
	var crackles: Array[float] = []
	for _k: int in range(14):
		crackles.append(rng.randf_range(0.03, 0.85))
	for i: int in range(n):
		var t: float = float(i) / sr
		var f_sub: float = lerpf(88.0, 18.0, clampf(t / 0.45, 0.0, 1.0))
		sub_phase += TAU * f_sub / sr
		var boom: float = (sin(sub_phase) * 1.05 + sin(sub_phase * 1.5) * 0.35) * exp(-t * 2.3)
		var noise: float = rng.randf_range(-NZ, NZ)
		lp_deep += 0.01623 * (noise - lp_deep)
		lp_mid += 0.08713 * (noise - lp_mid)
		var rumble: float = lp_deep * 2.9 * exp(-t * 1.75)
		var roar: float = lp_mid * 1.25 * exp(-t * 4.5)
		var metal_crunch: float = (sin(TAU * metal_base * t) * 0.30 + sin(TAU * metal_base * 2.43 * t) * 0.22) * exp(-t * 9.0)
		var hp: float = (noise - prev_n) * DF
		prev_n = noise
		var crack_sum: float = 0.0
		for ct: float in crackles:
			var dt: float = t - ct
			if dt >= 0.0 and dt < 0.055:
				crack_sum += hp * exp(-dt * 60.0) * 0.58
		var raw: float = boom + rumble + roar + metal_crunch + crack_sum
		out[i] = tanh(raw * 1.35) * 0.98
	return out


func _gen_bomb_beep(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 炸弹引信电子滴滴声（短促清脆，调用端随引信逼近提高 pitch）
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.065
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var f0: float = rng.randf_range(1760.0, 1840.0)
	for i: int in range(n):
		var t: float = float(i) / sr
		var env: float = clampf(t / 0.005, 0.0, 1.0) * clampf((dur - t) / 0.015, 0.0, 1.0)
		var tone: float = sin(TAU * f0 * t) * 0.72 + sin(TAU * f0 * 2.0 * t) * 0.18
		out[i] = tone * env * 0.45
	return out


func _gen_bomb_bounce(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 炸弹铁球落地“咚”的一声
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.12
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	var f0: float = rng.randf_range(148.0, 172.0)
	var f1: float = rng.randf_range(54.0, 68.0)
	var lp: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / sr
		var freq: float = lerpf(f0, f1, clampf(t / 0.055, 0.0, 1.0))
		phase += TAU * freq / sr
		var thud: float = sin(phase) * exp(-t * 32.0) * 0.85
		var clink: float = sin(TAU * 620.0 * t) * exp(-t * 58.0) * 0.22
		var noise: float = rng.randf_range(-NZ, NZ)
		lp += 0.11845 * (noise - lp)
		out[i] = (thud + clink + lp * exp(-t * 65.0) * 0.5) * 0.82
	return out


func _gen_bomb_throw(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 扔炸弹短促挥手破风声
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.16
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp: float = 0.0
	var f0: float = rng.randf_range(420.0, 520.0)
	var f1: float = rng.randf_range(980.0, 1180.0)
	for i: int in range(n):
		var t: float = float(i) / sr
		var p: float = t / dur
		var env: float = sin(p * PI) * 0.75
		var fc: float = lerpf(f0, f1, p)
		var alpha: float = clampf((TAU * fc) / (sr + TAU * fc), 0.02, 0.90)
		lp += alpha * (rng.randf_range(-NZ, NZ) - lp)
		out[i] = lp * env * 0.62
	return out


func _gen_bomb_jump_whoosh(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 炸弹跳起飞“呼！”的强力升空风声
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.42
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var bp_low: float = 0.0
	var bp_band: float = 0.0
	var phase: float = 0.0
	var f_start: float = rng.randf_range(240.0, 310.0)
	var f_peak: float = rng.randf_range(1150.0, 1450.0)
	for i: int in range(n):
		var t: float = float(i) / sr
		var p: float = t / dur
		var fc: float = lerpf(f_start, f_peak, sin(p * PI * 0.85))
		var f: float = clampf(2.0 * sin(PI * fc / sr), 0.02, 0.85)
		var noise: float = rng.randf_range(-NZ, NZ)
		var bp_high: float = noise - bp_low - 0.42 * bp_band
		bp_band += f * bp_high
		bp_low += f * bp_band
		var sub_f: float = lerpf(135.0, 260.0, p)
		phase += TAU * sub_f / sr
		var lift: float = sin(phase) * exp(-t * 8.5) * 0.32
		var env: float = clampf(p / 0.12, 0.0, 1.0) * pow(1.0 - p, 0.85)
		out[i] = (bp_band * 1.15 + lift) * env * 0.86
	return out


func _gen_air_wind(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 空中高速滑翔风声
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.48
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var bp_low: float = 0.0
	var bp_band: float = 0.0
	var fc_base: float = rng.randf_range(520.0, 680.0)
	for i: int in range(n):
		var t: float = float(i) / sr
		var p: float = t / dur
		var fc: float = fc_base + sin(p * PI * 2.0) * 140.0
		var f: float = clampf(2.0 * sin(PI * fc / sr), 0.02, 0.85)
		var noise: float = rng.randf_range(-NZ, NZ)
		var bp_high: float = noise - bp_low - 0.55 * bp_band
		bp_band += f * bp_high
		bp_low += f * bp_band
		var env: float = sin(p * PI)
		out[i] = bp_band * env * 0.55
	return out


func _gen_land_thud(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 炸弹跳落地砸地厚重“咚！”
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.38
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	var lp: float = 0.0
	var f0: float = rng.randf_range(155.0, 180.0)
	var f1: float = rng.randf_range(34.0, 44.0)
	for i: int in range(n):
		var t: float = float(i) / sr
		var freq: float = lerpf(f0, f1, clampf(t / 0.14, 0.0, 1.0))
		phase += TAU * freq / sr
		var boom: float = (sin(phase) * 0.92 + sin(phase * 1.5) * 0.24) * exp(-t * 8.5)
		var noise: float = rng.randf_range(-NZ, NZ)
		lp += 0.10786 * (noise - lp)
		var grit: float = lp * exp(-t * 24.0) * 0.95
		out[i] = (boom + grit) * 0.95
	return out


func _gen_car_fire(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 汽车着火冒烟时的噼啪燃烧嘶嘶声
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.55
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp: float = 0.0
	var prev_n: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / sr
		var p: float = t / dur
		var env: float = sin(p * PI)
		var noise: float = rng.randf_range(-NZ, NZ)
		lp += 0.06694 * (noise - lp)
		var hp: float = (noise - prev_n) * DF
		prev_n = noise
		var pop: float = hp * 0.9 if rng.randf() < 0.02067 else 0.0
		out[i] = (lp * 0.72 + pop) * env * 0.62
	return out


func _gen_bomb_pickup(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 拾取炸弹补给的干脆双音提示
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.22
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var f1: float = rng.randf_range(510.0, 545.0)
	var f2: float = f1 * 1.498
	for i: int in range(n):
		var t: float = float(i) / sr
		var s: float = 0.0
		if t < 0.10:
			var env1: float = clampf(t / 0.008, 0.0, 1.0) * exp(-t * 24.0)
			s += sin(TAU * f1 * t) * env1 * 0.6
		var dt2: float = t - 0.075
		if dt2 >= 0.0:
			var env2: float = clampf(dt2 / 0.008, 0.0, 1.0) * exp(-dt2 * 18.0)
			s += (sin(TAU * f2 * dt2) * 0.65 + sin(TAU * f2 * 2.0 * dt2) * 0.18) * env2
		out[i] = s * 0.72
	return out


func _gen_shard_pickup(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 拾取卡牌碎片的清脆水晶叮咚声（配合连续拾取逐级升调）
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.20
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var f0: float = rng.randf_range(760.0, 795.0)
	var f1: float = f0 * 1.50
	var f2: float = f0 * 2.0
	for i: int in range(n):
		var t: float = float(i) / sr
		var env: float = clampf(t / 0.005, 0.0, 1.0) * exp(-t * 17.5)
		var bell: float = sin(TAU * f0 * t) * 0.58 + sin(TAU * f1 * t) * 0.28 + sin(TAU * f2 * t) * 0.14
		var shimmer: float = sin(TAU * f0 * 3.02 * t) * exp(-t * 36.0) * 0.16
		out[i] = (bell + shimmer) * env * 0.68
	return out


func _gen_card_slot_full(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 卡槽攒满 6 片时的能量升调共鸣音
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.30
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var freqs: Array[float] = [523.25, 659.25, 783.99, 1046.5]
	var jitter: float = rng.randf_range(0.99, 1.01)
	for i: int in range(n):
		var t: float = float(i) / sr
		var s: float = 0.0
		for k: int in range(freqs.size()):
			var dt: float = t - float(k) * 0.048
			if dt >= 0.0:
				var e: float = clampf(dt / 0.006, 0.0, 1.0) * exp(-dt * 14.0)
				s += (sin(TAU * freqs[k] * jitter * dt) * 0.42 + sin(TAU * freqs[k] * 2.0 * jitter * dt) * 0.12) * e
		out[i] = s * 0.72
	return out


func _gen_card_flip(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 3D 塔罗牌翻面：纸牌甩动唰声 + 清亮神秘和弦
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.34
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp: float = 0.0
	var prev_n: float = 0.0
	var base_f: float = rng.randf_range(575.0, 600.0)
	for i: int in range(n):
		var t: float = float(i) / sr
		var noise: float = rng.randf_range(-NZ, NZ)
		var hp: float = (noise - prev_n) * DF
		prev_n = noise
		lp += 0.16236 * (hp - lp)
		var swish: float = lp * sin(clampf(t / 0.13, 0.0, 1.0) * PI) * 0.45
		var dt: float = t - 0.06
		var chime: float = 0.0
		if dt >= 0.0:
			var ce: float = clampf(dt / 0.008, 0.0, 1.0) * exp(-dt * 11.0)
			chime = (sin(TAU * base_f * dt) * 0.50 + sin(TAU * base_f * 1.25 * dt) * 0.34 + sin(TAU * base_f * 1.5 * dt) * 0.26) * ce
		out[i] = (swish + chime) * 0.78
	return out


func _gen_card_shatter(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 塔罗牌晶化碎裂 + 属性吸收上扬音
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.36
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var prev_n: float = 0.0
	var phase: float = 0.0
	var freqs: Array[float] = [1480.0, 2120.0, 2960.0, 3840.0]
	for i: int in range(n):
		var t: float = float(i) / sr
		var noise: float = rng.randf_range(-NZ, NZ)
		var hp: float = (noise - prev_n) * DF
		prev_n = noise
		var crack: float = hp * exp(-t * 24.0) * 0.48
		var shards: float = 0.0
		for k: int in range(freqs.size()):
			var dt: float = t - float(k) * 0.018
			if dt >= 0.0:
				shards += sin(TAU * freqs[k] * dt) * exp(-dt * 18.0) * 0.16
		var lift_f: float = lerpf(440.0, 880.0, clampf(t / 0.24, 0.0, 1.0))
		phase += TAU * lift_f / sr
		var absorb: float = sin(phase) * exp(-t * 9.5) * 0.32
		out[i] = (crack + shards + absorb) * 0.78
	return out


func _gen_card_gold(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 金卡开牌华丽竖琴琶音 + 闪耀高频星芒
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.95
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var notes: Array[float] = [523.25, 659.25, 783.99, 987.77, 1046.50, 1318.51, 1567.98]
	var detune: float = rng.randf_range(0.996, 1.004)
	for i: int in range(n):
		var t: float = float(i) / sr
		var s: float = 0.0
		for k: int in range(notes.size()):
			var dt: float = t - float(k) * 0.055
			if dt >= 0.0:
				var f: float = notes[k] * detune
				var env: float = clampf(dt / 0.008, 0.0, 1.0) * exp(-dt * 3.8)
				s += (sin(TAU * f * dt) * 0.38 + sin(TAU * f * 2.0 * dt) * 0.16 + sin(TAU * f * 3.0 * dt) * 0.06) * env
		var sub: float = sin(TAU * 261.63 * t) * exp(-t * 2.8) * 0.30
		var sparkle: float = sin(TAU * 3135.96 * t) * exp(-t * 5.2) * (0.5 + 0.5 * sin(TAU * 16.0 * t)) * 0.14
		out[i] = (s + sub + sparkle) * 0.62
	return out


func _gen_card_reversed(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 逆位诅咒低沉神秘不协和和弦（三全音降调）
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.62
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var f0: float = rng.randf_range(182.0, 192.0)
	var phase_a: float = 0.0
	var phase_b: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / sr
		var p: float = t / dur
		var fa: float = lerpf(f0, f0 * 0.82, p)
		var fb: float = fa * 1.414 # 增四度三全音营造诅咒张力
		phase_a += TAU * fa / sr
		phase_b += TAU * fb / sr
		var env: float = clampf(t / 0.02, 0.0, 1.0) * exp(-t * 3.6)
		var body: float = sin(phase_a) * 0.55 + sin(phase_b) * 0.42 + sin(phase_a * 2.0) * 0.18
		out[i] = body * env * 0.72
	return out


func _gen_item_popup(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 三选一道具卷宗弹出：纸张翻页 + 干脆木桌轻敲双音
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.28
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp: float = 0.0
	var f1: float = rng.randf_range(390.0, 415.0)
	var f2: float = f1 * 1.25
	for i: int in range(n):
		var t: float = float(i) / sr
		var noise: float = rng.randf_range(-NZ, NZ)
		lp += 0.12379 * (noise - lp)
		var rustle: float = lp * exp(-t * 28.0) * 0.45
		var s: float = sin(TAU * f1 * t) * exp(-t * 20.0) * 0.45
		var dt2: float = t - 0.08
		if dt2 >= 0.0:
			s += sin(TAU * f2 * dt2) * exp(-dt2 * 14.0) * 0.52
		out[i] = (rustle + s) * 0.75
	return out


func _gen_item_select(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 选中三选一道具：印章盖章闷响 + 明快确认铃音
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.26
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var f_hi: float = rng.randf_range(680.0, 720.0)
	for i: int in range(n):
		var t: float = float(i) / sr
		var stamp: float = sin(TAU * 135.0 * t) * exp(-t * 32.0) * 0.65
		var ping: float = (sin(TAU * f_hi * t) * 0.45 + sin(TAU * f_hi * 1.5 * t) * 0.30) * exp(-t * 15.0)
		out[i] = (stamp + ping) * 0.80
	return out


func _gen_cicada_escape(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 金蝉脱壳：爆气脉冲 + 金属蝉鸣清脆回响
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.55
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	var f_ring: float = rng.randf_range(1180.0, 1260.0)
	for i: int in range(n):
		var t: float = float(i) / sr
		var p: float = t / dur
		var sweep: float = lerpf(280.0, 62.0, clampf(t / 0.16, 0.0, 1.0))
		phase += TAU * sweep / sr
		var blast: float = sin(phase) * exp(-t * 8.0) * 0.80
		var ring: float = (sin(TAU * f_ring * t) * 0.35 + sin(TAU * f_ring * 1.5 * t) * 0.25) * exp(-t * 6.0) * (1.0 - p * 0.3)
		var noise: float = rng.randf_range(-NZ, NZ) * exp(-t * 22.0) * 0.35
		out[i] = (blast + ring + noise) * 0.88
	return out


func _gen_gunshot(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 短促干脆枪声：高频爆裂击发 + 短低频枪口冲量
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.16
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	var lp: float = 0.0
	var f0: float = rng.randf_range(290.0, 350.0)
	for i: int in range(n):
		var t: float = float(i) / sr
		var freq: float = lerpf(f0, 58.0, clampf(t / 0.045, 0.0, 1.0))
		phase += TAU * freq / sr
		var punch: float = sin(phase) * exp(-t * 44.0) * 0.85
		var noise: float = rng.randf_range(-NZ, NZ)
		lp += 0.30706 * (noise - lp)
		var crack: float = noise * exp(-t * 58.0) * 1.10 + lp * exp(-t * 24.0) * 0.65
		out[i] = tanh((punch + crack) * 1.25) * 0.86
	return out


func _gen_bullet_whiz(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 子弹高速掠过耳边的“嗖”声（多普勒频移扫频带通）
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.18
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var bp_low: float = 0.0
	var bp_band: float = 0.0
	var f_hi: float = rng.randf_range(2100.0, 2600.0)
	var f_lo: float = rng.randf_range(480.0, 620.0)
	var tone_phase: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / sr
		var p: float = t / dur
		var fc: float = lerpf(f_hi, f_lo, p * p)
		var f: float = clampf(2.0 * sin(PI * fc / sr), 0.02, 0.85)
		var noise: float = rng.randf_range(-NZ, NZ)
		var bp_high: float = noise - bp_low - 0.28 * bp_band
		bp_band += f * bp_high
		bp_low += f * bp_band
		tone_phase += TAU * (fc * 0.55) / sr
		var env: float = sin(p * PI) * 0.85
		out[i] = (bp_band * 0.72 + sin(tone_phase) * 0.24) * env * 0.72
	return out


func _gen_parry_clang(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 弹反金属“当！”：明亮清脆的钢棒击打回响
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.36
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var base: float = rng.randf_range(760.0, 860.0)
	var ratios: Array[float] = [1.0, 1.52, 2.31, 3.47, 4.92]
	var amps: Array[float] = [0.55, 0.42, 0.30, 0.22, 0.14]
	var decays: Array[float] = [10.0, 13.0, 17.5, 22.0, 28.0]
	for i: int in range(n):
		var t: float = float(i) / sr
		var ring: float = 0.0
		for k: int in range(ratios.size()):
			ring += sin(TAU * base * ratios[k] * t) * amps[k] * exp(-t * decays[k])
		var snap: float = rng.randf_range(-NZ, NZ) * exp(-t * 140.0) * 0.65
		out[i] = tanh((ring + snap) * 1.1) * 0.88
	return out


func _gen_parry_perfect(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 完美弹反高音清脆“叮——！”：穿透力强的晶亮高音泛音 + 金币和声尾音
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.68
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var f0: float = rng.randf_range(1740.0, 1820.0)
	var freqs: Array[float] = [f0, f0 * 1.50, f0 * 2.0, f0 * 2.756, f0 * 3.5]
	var amps: Array[float] = [0.56, 0.38, 0.28, 0.20, 0.12]
	var decays: Array[float] = [4.5, 6.2, 8.5, 12.5, 18.0]
	for i: int in range(n):
		var t: float = float(i) / sr
		var ding: float = 0.0
		for k: int in range(freqs.size()):
			ding += sin(TAU * freqs[k] * t) * amps[k] * exp(-t * decays[k])
		var sub_hit: float = sin(TAU * 420.0 * t) * exp(-t * 32.0) * 0.35
		var click: float = rng.randf_range(-NZ, NZ) * exp(-t * 180.0) * 0.55
		out[i] = tanh((ding + sub_hit + click) * 1.15) * 0.90
	return out


func _gen_shield_block(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 防暴盾正面格挡厚重“咚！”：沉闷铁板撞击 + 短促金属震颤
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.28
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	var f0: float = rng.randf_range(175.0, 210.0)
	var metal_f: float = rng.randf_range(440.0, 510.0)
	for i: int in range(n):
		var t: float = float(i) / sr
		var f_low: float = lerpf(f0, 58.0, clampf(t / 0.09, 0.0, 1.0))
		phase += TAU * f_low / sr
		var thud: float = sin(phase) * exp(-t * 16.0) * 0.90
		var clang: float = (sin(TAU * metal_f * t) * 0.36 + sin(TAU * metal_f * 1.63 * t) * 0.24) * exp(-t * 22.0)
		var slap: float = rng.randf_range(-NZ, NZ) * exp(-t * 85.0) * 0.60
		out[i] = tanh((thud + clang + slap) * 1.15) * 0.90
	return out


func _gen_tank_cannon(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 装甲车开炮重炮轰鸣
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.65
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	var lp: float = 0.0
	var f0: float = rng.randf_range(135.0, 160.0)
	for i: int in range(n):
		var t: float = float(i) / sr
		var freq: float = lerpf(f0, 28.0, clampf(t / 0.22, 0.0, 1.0))
		phase += TAU * freq / sr
		var boom: float = (sin(phase) * 0.95 + sin(phase * 1.5) * 0.32) * exp(-t * 5.2)
		var noise: float = rng.randf_range(-NZ, NZ)
		lp += 0.06694 * (noise - lp)
		var blast: float = lp * 1.6 * exp(-t * 7.5) + noise * exp(-t * 42.0) * 0.85
		out[i] = tanh((boom + blast) * 1.3) * 0.95
	return out


func _gen_heli_rotor(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 直升机螺旋桨周期切风“噗噗噗”低沉声（单次脉冲约 0.42s 包含 3 拍）
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.42
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp: float = 0.0
	var pulse_f: float = rng.randf_range(11.5, 13.0)
	for i: int in range(n):
		var t: float = float(i) / sr
		var p: float = t / dur
		var win: float = sin(p * PI)
		var chop: float = pow(0.5 + 0.5 * sin(TAU * pulse_f * t), 2.2)
		var noise: float = rng.randf_range(-NZ, NZ)
		lp += 0.03758 * (noise - lp)
		var thump: float = sin(TAU * 62.0 * t) * 0.42 + lp * 1.55
		out[i] = thump * chop * win * 0.48
	return out


func _gen_wall_concrete_hit(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 混凝土加固墙沉闷石铁敲击声（很硬、略带高频石屑脆响）
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.22
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	var f0: float = rng.randf_range(290.0, 340.0)
	var ring_f: float = rng.randf_range(760.0, 920.0)
	for i: int in range(n):
		var t: float = float(i) / sr
		var freq: float = lerpf(f0, 98.0, clampf(t / 0.055, 0.0, 1.0))
		phase += TAU * freq / sr
		var knock: float = (sin(phase) * 0.72 + sin(TAU * ring_f * t) * 0.28) * exp(-t * 32.0)
		var grit: float = rng.randf_range(-NZ, NZ) * exp(-t * 68.0) * 0.62
		out[i] = (knock + grit) * 0.90
	return out


func _gen_wall_concrete_break(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 混凝土碎裂：沉重断裂爆响 + 钢筋弹崩 + 大石块滚落
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.74
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	var lp: float = 0.0
	var rebar_f: float = rng.randf_range(520.0, 680.0)
	for i: int in range(n):
		var t: float = float(i) / sr
		var freq: float = lerpf(118.0, 30.0, clampf(t / 0.22, 0.0, 1.0))
		phase += TAU * freq / sr
		var boom: float = sin(phase) * exp(-t * 6.5) * 0.95
		var noise: float = rng.randf_range(-NZ, NZ)
		lp += 0.11845 * (noise - lp)
		var chunks: float = lp * exp(-t * 4.8) * 0.72
		var rebar: float = sin(TAU * rebar_f * t) * exp(-t * 14.0) * 0.25
		out[i] = (boom + chunks + rebar) * 0.92
	return out


func _gen_building_creak(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 倒塌预警 1.2s：低沉木梁/钢筋嘎吱扭曲呻吟声 + 碎屑掉落脆响
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 1.15
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	var groan_phase: float = 0.0
	var lp: float = 0.0
	var base_f: float = rng.randf_range(76.0, 96.0)
	var snaps: Array[float] = [0.14, 0.38, 0.62, 0.84, 1.00]
	for i: int in range(n):
		var t: float = float(i) / sr
		var p: float = t / dur
		var env: float = sin(p * PI) * (0.55 + 0.45 * p)
		var mod_f: float = base_f * (1.0 - 0.32 * p + 0.14 * sin(TAU * 4.5 * t))
		phase += TAU * mod_f / sr
		groan_phase += TAU * (mod_f * 2.13) / sr
		var groan: float = (sin(phase) * 0.65 + sin(groan_phase) * 0.38) * (0.65 + 0.35 * sin(TAU * 13.0 * t))
		var noise: float = rng.randf_range(-NZ, NZ)
		lp += 0.05703 * (noise - lp)
		var snap_sum: float = 0.0
		for st: float in snaps:
			var dt: float = t - st
			if dt >= 0.0 and dt < 0.07:
				snap_sum += (noise * 0.6 + sin(TAU * 340.0 * dt) * 0.4) * exp(-dt * 45.0) * 0.45
		out[i] = (groan * env * 0.72 + lp * env * 0.48 + snap_sum) * 0.90
	return out


func _gen_building_collapse(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 整栋楼倒塌 1.8s：震撼超低频砸地轰隆 + 滚滚瓦砾雪崩 + 多次砸落余震
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 1.85
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var sub_phase: float = 0.0
	var lp_deep: float = 0.0
	var lp_mid: float = 0.0
	var thuds: Array[float] = [0.0, 0.18, 0.36, 0.58, 0.82]
	for i: int in range(n):
		var t: float = float(i) / sr
		var f_sub: float = lerpf(92.0, 22.0, clampf(t / 0.55, 0.0, 1.0))
		sub_phase += TAU * f_sub / sr
		var sub: float = sin(sub_phase) * exp(-t * 2.1) * 0.95
		var noise: float = rng.randf_range(-NZ, NZ)
		lp_deep += 0.01858 * (noise - lp_deep)
		lp_mid += 0.08713 * (noise - lp_mid)
		var rumble: float = lp_deep * 2.8 * exp(-t * 1.45) + lp_mid * 0.95 * exp(-t * 2.4)
		var impact_sum: float = 0.0
		for td: float in thuds:
			var dt: float = t - td
			if dt >= 0.0 and dt < 0.28:
				impact_sum += (sin(TAU * lerpf(130.0, 36.0, clampf(dt / 0.14, 0.0, 1.0)) * dt) * 0.7 + lp_mid * 0.8) * exp(-dt * 9.5) * 0.52
		out[i] = tanh((sub + rumble + impact_sum) * 1.25) * 0.96
	return out


func _gen_stamp_slam(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# “强拆成功”红色印章重重盖下的“啪咚！”
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.34
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	var f0: float = rng.randf_range(160.0, 185.0)
	for i: int in range(n):
		var t: float = float(i) / sr
		var freq: float = lerpf(f0, 44.0, clampf(t / 0.09, 0.0, 1.0))
		phase += TAU * freq / sr
		var thump: float = sin(phase) * exp(-t * 15.0) * 0.95
		var slap: float = rng.randf_range(-NZ, NZ) * exp(-t * 70.0) * 0.75
		out[i] = (thump + slap) * 0.92
	return out


func _gen_breaking_news(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 新闻快讯经典三连叮当播报音（滴-滴-滴-叮！）
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.72
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var notes: Array[float] = [880.0, 880.0, 880.0, 1318.5]
	var starts: Array[float] = [0.0, 0.12, 0.24, 0.36]
	var decays: Array[float] = [26.0, 26.0, 26.0, 7.5]
	var jitter: float = rng.randf_range(0.99, 1.01)
	for i: int in range(n):
		var t: float = float(i) / sr
		var s: float = 0.0
		for k: int in range(notes.size()):
			var dt: float = t - starts[k]
			if dt >= 0.0:
				var f: float = notes[k] * jitter
				s += (sin(TAU * f * dt) * 0.65 + sin(TAU * f * 2.0 * dt) * 0.22) * exp(-dt * decays[k])
		out[i] = s * 0.72
	return out


func _gen_worker_yelp(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 施工工人受惊短促“哎呀！”上扬滑音
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.24
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	var f0: float = rng.randf_range(340.0, 400.0)
	var f1: float = rng.randf_range(640.0, 760.0)
	for i: int in range(n):
		var t: float = float(i) / sr
		var p: float = t / dur
		var freq: float = lerpf(f0, f1, sin(p * PI * 0.75))
		phase += TAU * freq / sr
		var env: float = sin(p * PI) * exp(-t * 5.0)
		out[i] = (sin(phase) * 0.7 + sin(phase * 2.0) * 0.22) * env * 0.75
	return out


func _gen_construction_hammer(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 施工敲击叮当声
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.22
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var f0: float = rng.randf_range(620.0, 760.0)
	for i: int in range(n):
		var t: float = float(i) / sr
		var clang: float = (sin(TAU * f0 * t) * 0.55 + sin(TAU * f0 * 1.72 * t) * 0.35) * exp(-t * 24.0)
		var tap: float = rng.randf_range(-NZ, NZ) * exp(-t * 110.0) * 0.50
		out[i] = (clang + tap) * 0.65
	return out


func _gen_sledge_slam(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 大锤沉重砸地轰响
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.42
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	var lp: float = 0.0
	var f0: float = rng.randf_range(125.0, 148.0)
	for i: int in range(n):
		var t: float = float(i) / sr
		var freq: float = lerpf(f0, 34.0, clampf(t / 0.16, 0.0, 1.0))
		phase += TAU * freq / sr
		var boom: float = (sin(phase) * 0.90 + sin(phase * 1.5) * 0.28) * exp(-t * 7.8)
		var noise: float = rng.randf_range(-NZ, NZ)
		lp += 0.10786 * (noise - lp)
		var crunch: float = lp * exp(-t * 26.0) * 0.95
		out[i] = (boom + crunch) * 0.94
	return out


func _gen_chainsaw_buzz(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 电锯马达嗡嗡锯齿声（短循环单元）
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.16
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var f_motor: float = rng.randf_range(76.0, 92.0)
	var f_chain: float = rng.randf_range(290.0, 340.0)
	for i: int in range(n):
		var t: float = float(i) / sr
		var p: float = t / dur
		var env: float = clampf(p / 0.12, 0.0, 1.0) * clampf((1.0 - p) / 0.18, 0.0, 1.0)
		var saw_m: float = fmod(t * f_motor, 1.0) * 2.0 - 1.0
		var saw_c: float = fmod(t * f_chain, 1.0) * 2.0 - 1.0
		var grit: float = rng.randf_range(-NZ, NZ) * 0.35
		var sputter: float = 0.72 + 0.28 * sin(TAU * 26.0 * t)
		out[i] = (saw_m * 0.45 + saw_c * 0.32 + grit) * env * sputter * 0.62
	return out


func _gen_katana_slash(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 武士刀锐利冷冽刀风 + 金属微鸣
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.18
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var f_ring: float = rng.randf_range(2100.0, 2650.0)
	var prev_n: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / sr
		var p: float = t / dur
		var noise: float = rng.randf_range(-NZ, NZ)
		var hp: float = (noise - prev_n) * DF
		prev_n = noise
		var swish: float = hp * sin(p * PI) * pow(1.0 - p, 0.8) * 0.58
		var shing: float = (sin(TAU * f_ring * t) * 0.35 + sin(TAU * f_ring * 1.48 * t) * 0.22) * exp(-t * 22.0)
		out[i] = (swish + shing) * 0.82
	return out


func _gen_flail_whirl(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 链枷挥甩破风 + 铁链叮当摩擦
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.24
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp: float = 0.0
	var f_chain: float = rng.randf_range(1250.0, 1600.0)
	for i: int in range(n):
		var t: float = float(i) / sr
		var p: float = t / dur
		var noise: float = rng.randf_range(-NZ, NZ)
		lp += 0.12918 * (noise - lp)
		var whoosh_s: float = lp * sin(p * PI) * 0.72
		var rattle: float = (sin(TAU * f_chain * t) * 0.30 + sin(TAU * f_chain * 1.67 * t) * 0.20) * (0.5 + 0.5 * sin(TAU * 32.0 * t)) * exp(-t * 9.0)
		out[i] = (whoosh_s + rattle) * 0.78
	return out


func _gen_pan_clang(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 平底锅极具喜剧感的清脆大声“铛！！”
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.58
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var base: float = rng.randf_range(490.0, 550.0)
	var ratios: Array[float] = [1.0, 1.49, 2.26, 3.12, 4.45]
	var amps: Array[float] = [0.58, 0.42, 0.32, 0.22, 0.14]
	var decays: Array[float] = [4.6, 6.2, 8.8, 12.0, 18.0]
	for i: int in range(n):
		var t: float = float(i) / sr
		var ring: float = 0.0
		for k: int in range(ratios.size()):
			ring += sin(TAU * base * ratios[k] * t) * amps[k] * exp(-t * decays[k])
		var slap: float = rng.randf_range(-NZ, NZ) * exp(-t * 95.0) * 0.55
		out[i] = (ring + slap) * 0.86
	return out


func _gen_beat_kick(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 音响重拍：低频往下掉的一声「咚」
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var n: int = int(sr * 0.26)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / sr
		phase += TAU * lerpf(150.0, 48.0, clampf(t / 0.07, 0.0, 1.0)) / sr
		out[i] = sin(phase) * exp(-t * 14.0) * 0.86 + rng.randf_range(-NZ, NZ) * exp(-t * 240.0) * 0.18
	return out


func _gen_beat_hat(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 音响轻拍：短促的「嚓」
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var n: int = int(sr * 0.06)
	var out := PackedFloat32Array()
	out.resize(n)
	var prev: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / sr
		var x: float = rng.randf_range(-NZ, NZ)
		out[i] = (x - prev) * 0.32 * exp(-t * 70.0)
		prev = x
	return out


func _gen_nailgun_pop(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 钉枪高速气动短促“嗒!”
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.09
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	var f0: float = rng.randf_range(520.0, 640.0)
	for i: int in range(n):
		var t: float = float(i) / sr
		var freq: float = lerpf(f0, 130.0, clampf(t / 0.035, 0.0, 1.0))
		phase += TAU * freq / sr
		var pop: float = sin(phase) * exp(-t * 58.0) * 0.72
		var hiss: float = rng.randf_range(-NZ, NZ) * exp(-t * 72.0) * 0.52
		out[i] = (pop + hiss) * 0.72
	return out


func _gen_shotgun_blast(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 霰弹枪浑厚轰响
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.36
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	var lp: float = 0.0
	var f0: float = rng.randf_range(160.0, 195.0)
	for i: int in range(n):
		var t: float = float(i) / sr
		var freq: float = lerpf(f0, 38.0, clampf(t / 0.10, 0.0, 1.0))
		phase += TAU * freq / sr
		var punch: float = sin(phase) * exp(-t * 14.0) * 0.92
		var noise: float = rng.randf_range(-NZ, NZ)
		lp += 0.17377 * (noise - lp)
		var blast: float = (noise * 0.55 + lp * 0.75) * exp(-t * 11.0)
		out[i] = (punch + blast) * 0.90
	return out


func _gen_rocket_launch(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 火箭筒点火喷射呼啸声
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.44
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp: float = 0.0
	var phase: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / sr
		var p: float = t / dur
		var noise: float = rng.randf_range(-NZ, NZ)
		var fc: float = lerpf(980.0, 260.0, p)
		var alpha: float = clampf((TAU * fc) / (sr + TAU * fc), 0.02, 0.9)
		lp += alpha * (noise - lp)
		var env: float = clampf(t / 0.025, 0.0, 1.0) * pow(1.0 - p, 0.85)
		phase += TAU * lerpf(190.0, 62.0, p) / sr
		var thump: float = sin(phase) * exp(-t * 18.0) * 0.62
		out[i] = (lp * 1.15 * env + thump) * 0.85
	return out


func _gen_flame_whoosh(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 喷火器火焰喷射呼呼声
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.20
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp1: float = 0.0
	var lp2: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / sr
		var p: float = t / dur
		var env: float = sin(p * PI)
		var noise: float = rng.randf_range(-NZ, NZ)
		lp1 += 0.07697 * (noise - lp1)
		lp2 += 0.03758 * (lp1 - lp2)
		var crackle: float = (noise * 0.35) if rng.randf() < 0.03675 else 0.0
		out[i] = (lp1 * 0.72 + lp2 * 0.95 + crackle) * env * 0.76
	return out


func _gen_chair_throw(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 回旋椅子旋转破风声
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.24
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / sr
		var p: float = t / dur
		var noise: float = rng.randf_range(-NZ, NZ)
		lp += 0.11845 * (noise - lp)
		var spin_mod: float = 0.55 + 0.45 * sin(TAU * 18.0 * t)
		out[i] = lp * sin(p * PI) * spin_mod * 0.80
	return out


func _gen_fish_slap(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 大咸鱼湿润喜剧“啪叽!”一声
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.22
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	var lp: float = 0.0
	var f0: float = rng.randf_range(240.0, 310.0)
	var f1: float = rng.randf_range(520.0, 680.0)
	for i: int in range(n):
		var t: float = float(i) / sr
		var noise: float = rng.randf_range(-NZ, NZ)
		lp += 0.22138 * (noise - lp)
		var slap: float = lp * exp(-t * 54.0) * 1.05
		var squelch_f: float = lerpf(f0, f1, clampf(t / 0.08, 0.0, 1.0)) * (1.0 - clampf((t - 0.06) / 0.14, 0.0, 0.65))
		phase += TAU * squelch_f / sr
		var wet: float = (sin(phase) * 0.62 + sin(phase * 2.1) * 0.24) * exp(-t * 18.0)
		out[i] = (slap + wet) * 0.90
	return out


func _gen_weapon_evolve(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 武器进化金色璀璨上扬和弦音效
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.85
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var freqs: Array[float] = [523.25, 659.25, 783.99, 1046.50, 1318.51]
	var starts: Array[float] = [0.0, 0.07, 0.14, 0.22, 0.30]
	var jitter: float = rng.randf_range(0.995, 1.005)
	for i: int in range(n):
		var t: float = float(i) / sr
		var s: float = 0.0
		for k: int in range(freqs.size()):
			var dt: float = t - starts[k]
			if dt >= 0.0:
				var f: float = freqs[k] * jitter
				s += (sin(TAU * f * dt) * 0.50 + sin(TAU * f * 2.0 * dt) * 0.22) * exp(-dt * 4.5)
		out[i] = s * 0.68
	return out


func _gen_enemy_windup(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 敌人近战攻击前摇短促警示音（清脆高频短鸣）
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.11
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	var f0: float = rng.randf_range(760.0, 840.0)
	var f1: float = rng.randf_range(1260.0, 1400.0)
	for i: int in range(n):
		var t: float = float(i) / sr
		var p: float = t / dur
		var freq: float = lerpf(f0, f1, clampf(p * 1.4, 0.0, 1.0))
		phase += TAU * freq / sr
		var env: float = clampf(t / 0.008, 0.0, 1.0) * exp(-t * 24.0)
		var tone: float = sin(phase) * 0.62 + sin(phase * 1.5) * 0.24
		out[i] = tone * env * 0.56
	return out


func _gen_perfect_dodge(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 完美闪避专属音效：先 45ms 低频闷响抽空感，再接空灵清脆高音“叮！”（明显区别于弹反金属“当!”）
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.44
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var sub_phase: float = 0.0
	var lp: float = 0.0
	var f_ding: float = rng.randf_range(2120.0, 2240.0)
	for i: int in range(n):
		var t: float = float(i) / sr
		# 1. 短促闷响（子弹时间进入抽吸感）
		var muffle: float = 0.0
		if t < 0.09:
			var sub_f: float = lerpf(175.0, 52.0, clampf(t / 0.07, 0.0, 1.0))
			sub_phase += TAU * sub_f / sr
			var noise: float = rng.randf_range(-NZ, NZ)
			lp += 0.02802 * (noise - lp)
			var m_env: float = clampf(t / 0.006, 0.0, 1.0) * exp(-t * 36.0)
			muffle = (sin(sub_phase) * 0.78 + lp * 0.65) * m_env
		# 2. 清脆空灵高音“叮”
		var ding: float = 0.0
		var dt: float = t - 0.032
		if dt >= 0.0:
			var d_env: float = clampf(dt / 0.004, 0.0, 1.0) * exp(-dt * 8.2)
			var shimmer: float = 0.88 + 0.12 * sin(TAU * 14.0 * dt)
			ding = (
				sin(TAU * f_ding * dt) * 0.56
				+ sin(TAU * f_ding * 1.5 * dt) * 0.28
				+ sin(TAU * f_ding * 2.0 * dt) * 0.16
			) * d_env * shimmer
		out[i] = (muffle * 0.85 + ding * 0.92) * 0.88
	return out


func _gen_fish_crit(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 咸鱼 5% 暴击专属“啪叽！！”夸张湿润重拍 + 喜剧上扬啵声
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.36
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	var lp: float = 0.0
	var f_start: float = rng.randf_range(210.0, 260.0)
	var f_peak: float = rng.randf_range(880.0, 1020.0)
	for i: int in range(n):
		var t: float = float(i) / sr
		var noise: float = rng.randf_range(-NZ, NZ)
		lp += 0.28621 * (noise - lp)
		# 重拍“啪！”
		var mega_slap: float = lp * exp(-t * 34.0) * 1.25
		# 夸张弹性“叽！！”
		var p_sq: float = clampf(t / 0.11, 0.0, 1.0)
		var sq_f: float = lerpf(f_start, f_peak, sin(p_sq * PI * 0.5)) * (1.0 - clampf((t - 0.10) / 0.22, 0.0, 0.45))
		phase += TAU * sq_f / sr
		var boing: float = (sin(phase) * 0.68 + sin(phase * 2.05) * 0.30) * exp(-t * 9.5)
		# 高频暴击闪亮星芒
		var ding: float = sin(TAU * 1560.0 * t) * exp(-t * 14.0) * 0.26
		out[i] = clampf((mega_slap + boing + ding) * 0.92, -1.0, 1.0)
	return out


func _gen_net_charge(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 巡警电击网枪蓄力音：逐渐升高频率的电流嗡鸣 + 短促预警嘀声
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.42
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	var f0: float = rng.randf_range(340.0, 390.0)
	var f1: float = rng.randf_range(1180.0, 1320.0)
	for i: int in range(n):
		var t: float = float(i) / sr
		var p: float = t / dur
		var freq: float = lerpf(f0, f1, p * p)
		phase += TAU * freq / sr
		var buzz: float = (sin(phase) * 0.55 + signf(sin(phase * 2.0)) * 0.16)
		var pulse: float = 0.65 + 0.35 * sin(TAU * 28.0 * t)
		var env: float = clampf(t / 0.04, 0.0, 1.0) * (1.0 - clampf((t - dur + 0.04) / 0.04, 0.0, 1.0))
		out[i] = clampf(buzz * pulse * env * 0.52, -1.0, 1.0)
	return out


func _gen_net_hit(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 电击网罩住玩家：电流噼啪 + 低沉锁扣声
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.32
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / sr
		var freq: float = lerpf(620.0, 180.0, clampf(t / 0.22, 0.0, 1.0))
		phase += TAU * freq / sr
		var crackle: float = rng.randf_range(-NZ, NZ) * (1.0 if sin(TAU * 55.0 * t) > 0.15 else 0.15)
		var zap: float = sin(phase) * 0.52 + crackle * 0.48
		var env: float = clampf(t / 0.005, 0.0, 1.0) * exp(-t * 9.5)
		out[i] = clampf(zap * env * 0.78, -1.0, 1.0)
	return out


func _gen_molotov_throw(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 特警投掷燃烧瓶：空气呼啸 + 轻微火焰嘶嘶
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.26
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp: float = 0.0
	var hp_prev: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / sr
		var p: float = t / dur
		var noise: float = rng.randf_range(-NZ, NZ)
		lp += lerpf(0.24, 0.08, p) * (noise - lp)
		var hiss: float = (noise - hp_prev) * 0.28
		hp_prev = noise
		var env: float = sin(p * PI) * 0.85
		out[i] = clampf((lp * 0.85 + hiss * 0.45) * env, -1.0, 1.0)
	return out


func _gen_muscle_dog_roar(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 警犬变身肌肉狗低沉咆哮（厚重低频轰鸣 + 粗糙喉音）
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.68
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	var lp: float = 0.0
	var f0: float = rng.randf_range(125.0, 145.0)
	var f1: float = rng.randf_range(72.0, 86.0)
	for i: int in range(n):
		var t: float = float(i) / sr
		var p: float = t / dur
		var freq: float = lerpf(f0, f1, clampf(p * 1.15, 0.0, 1.0)) + sin(TAU * 22.0 * t) * 14.0
		phase += TAU * freq / sr
		var noise: float = rng.randf_range(-NZ, NZ)
		lp += 0.07697 * (noise - lp)
		var growl: float = tanh((sin(phase) * 0.72 + sin(phase * 1.52) * 0.36 + lp * 0.65) * 2.1)
		var env: float = clampf(t / 0.05, 0.0, 1.0) * (1.0 - clampf((t - dur + 0.16) / 0.16, 0.0, 1.0))
		out[i] = clampf(growl * env * 0.86, -1.0, 1.0)
	return out


func _gen_maodie_hiss(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 猫哈气嘶声：高频气声爆发 + 尖锐猫喉谐波
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.42
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var hp_prev: float = 0.0
	var bp: float = 0.0
	var phase: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / sr
		var p: float = t / dur
		var noise: float = rng.randf_range(-NZ, NZ)
		var hp: float = noise - hp_prev * 0.86
		hp_prev = noise
		bp += 0.18536 * (hp - bp)
		var f: float = lerpf(1350.0, 780.0, p) + sin(TAU * 42.0 * t) * 85.0
		phase += TAU * f / sr
		var env: float = clampf(t / 0.025, 0.0, 1.0) * pow(1.0 - p, 0.75)
		out[i] = clampf((bp * 0.82 + sin(phase) * 0.24) * env * 0.92, -1.0, 1.0)
	return out


func _gen_maodie_claw(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 利爪撕裂风声：短促高频划裂 + 锐利拍击
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.20
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var prev_n: float = 0.0
	var phase: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / sr
		var p: float = t / dur
		var noise: float = rng.randf_range(-NZ, NZ)
		var hp: float = (noise - prev_n) * DF * 0.90
		prev_n = noise
		var f: float = lerpf(2200.0, 460.0, p)
		phase += TAU * f / sr
		var env: float = clampf(t / 0.012, 0.0, 1.0) * exp(-t * 16.0)
		out[i] = clampf((hp * 0.68 + sin(phase) * 0.42) * env * 0.90, -1.0, 1.0)
	return out


func _gen_maodie_roar(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 狮魂咆哮：厚重狮吼低频 + 猛烈气浪轰鸣
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.92
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	var sub_phase: float = 0.0
	var lp: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / sr
		var p: float = t / dur
		var f: float = lerpf(168.0, 74.0, clampf(p * 1.1, 0.0, 1.0)) + sin(TAU * 28.0 * t) * 18.0
		phase += TAU * f / sr
		sub_phase += TAU * (f * 0.5) / sr
		var noise: float = rng.randf_range(-NZ, NZ)
		lp += 0.10786 * (noise - lp)
		var roar: float = tanh((sin(phase) * 0.65 + sin(sub_phase) * 0.55 + lp * 0.85) * 2.4)
		var env: float = clampf(t / 0.06, 0.0, 1.0) * (1.0 - clampf((t - dur + 0.24) / 0.24, 0.0, 1.0))
		out[i] = clampf(roar * env * 0.90, -1.0, 1.0)
	return out


func _gen_moto_rev(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 摩托轰油门声：拉高转速的锯齿双缸轰鸣 + 排气低吼
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.58
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var p1: float = 0.0
	var p2: float = 0.0
	var lp: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / sr
		var u: float = t / dur
		var rpm_f: float = lerpf(62.0, 185.0, clampf(u * 1.15, 0.0, 1.0)) + sin(TAU * 18.0 * t) * 8.0
		p1 += TAU * rpm_f / sr
		p2 += TAU * (rpm_f * 2.0) / sr
		var saw1: float = fmod(p1 / PI, 2.0) - 1.0
		var saw2: float = sin(p2)
		var noise: float = rng.randf_range(-NZ, NZ)
		lp += 0.12379 * (noise - lp)
		var env: float = clampf(t / 0.04, 0.0, 1.0) * (1.0 - clampf((t - dur + 0.10) / 0.10, 0.0, 1.0))
		out[i] = clampf(tanh((saw1 * 0.55 + saw2 * 0.35 + lp * 0.45) * 2.1) * env * 0.85, -1.0, 1.0)
	return out


func _gen_sniper_shot(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 狙击枪重响：干脆爆裂音爆 + 长回响低频
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.48
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp: float = 0.0
	var phase: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / sr
		var noise: float = rng.randf_range(-NZ, NZ)
		lp += 0.08713 * (noise - lp)
		var f: float = lerpf(420.0, 62.0, clampf(t / 0.14, 0.0, 1.0))
		phase += TAU * f / sr
		var crack: float = noise * exp(-t * 42.0) * 1.4
		var boom: float = (sin(phase) * 0.7 + lp * 0.8) * exp(-t * 8.5)
		out[i] = clampf(tanh((crack + boom) * 1.6) * 0.92, -1.0, 1.0)
	return out


func _gen_defuse_ok(_rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 拆弹成功：清脆双音嘀-叮
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.30
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / sr
		var f: float = 880.0 if t < 0.12 else 1320.0
		phase += TAU * f / sr
		var local_t: float = t if t < 0.12 else (t - 0.12)
		var env: float = clampf(local_t / 0.008, 0.0, 1.0) * exp(-local_t * 14.0)
		out[i] = clampf(sin(phase) * env * 0.72, -1.0, 1.0)
	return out


func _gen_ram_crash(rng: RandomNumberGenerator) -> PackedFloat32Array:
	# 破门锤撞墙巨响：沉重低频锤击 + 金属回震
	var sr: float = float(Tuning.SFX_SAMPLE_RATE)
	var dur: float = 0.38
	var n: int = int(sr * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase: float = 0.0
	var ring_p: float = 0.0
	var lp: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / sr
		var noise: float = rng.randf_range(-NZ, NZ)
		lp += 0.09743 * (noise - lp)
		phase += TAU * lerpf(150.0, 46.0, clampf(t / 0.18, 0.0, 1.0)) / sr
		ring_p += TAU * 340.0 / sr
		var thud: float = (sin(phase) * 0.9 + lp * 0.75) * exp(-t * 11.0)
		var clang: float = sin(ring_p) * exp(-t * 16.0) * 0.35
		out[i] = clampf(tanh((thud + clang) * 1.8) * 0.90, -1.0, 1.0)
	return out
