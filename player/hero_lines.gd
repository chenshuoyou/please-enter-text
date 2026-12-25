class_name HeroLines
extends Node

# 主角赤羽台词系统：
# - 11 种触发场合，每种 5 句随机（嚣张、吐槽、中二的少女语气，无真人梗和过时网络烂梗）
# - 同一句话 20 秒内不重复；任意两句台词之间至少隔 6 秒（招式喊名不受此限制）
# - 头顶白底黑字小号漫画气泡飘字，跟随主角移动，自动淡出并清理

const LINES_BY_EVENT: Dictionary = {
	"start": [
		"今天也来拆点东西吧。",
		"热身结束，这条街先借我练练手。",
		"先从哪面墙开始比较有仪式感呢？",
		"别紧张，我只是路过的热心拆迁少女。",
		"手感正好，今天可不会安静收场。",
	],
	"new_weapon": [
		"新玩具到手！",
		"哦？这家伙看着挺顺手。",
		"不错嘛，赶紧拿来试一下手感！",
		"家伙升级，拆起来更带劲了！",
		"谁说少女不能扛重装备？",
	],
	"weapon_evolve": [
		"这才叫装备！",
		"力量在往外溢啊，这下可收不住了！",
		"进化完成，接下来全都不留情面。",
		"闪闪发光的，果然是最强形态！",
		"哼哼，这下谁也挡不住我了！",
	],
	"kill_streak": [
		"还有谁？",
		"排好队，一个一个来。",
		"才刚热身就倒了一片啊。",
		"别挤别挤，人人都有份。",
		"连招根本停不下来！",
	],
	"low_hp": [
		"……有点痛。",
		"还没完呢！",
		"区区擦伤，少得意忘形了。",
		"啧，稍微认真一点好了。",
		"别以为这样就能抓住我！",
	],
	"armor_break": [
		"铁皮罐头而已！",
		"外壳碎了，里面挺脆嘛。",
		"硬撑也没用，照样给你拆开！",
		"裂开了吧？现在轮到我出牌！",
		"装甲？在我眼里全是纸糊的。",
	],
	"deflected": [
		"硬得离谱……",
		"喂，这玩意是什么材质做的？",
		"手都震麻了，得换个硬核点的办法。",
		"龟壳挺厚嘛，等我砸出缝来。",
		"居然弹开了？有点意思。",
	],
	"wanted_up": [
		"哦？又加人了？",
		"星星越亮，说明我干得越漂亮。",
		"这么大阵仗，真是给足面子。",
		"尽管叫增援吧，来多少都一样。",
		"全城通缉？听起来挺帅的嘛。",
	],
	"boss_spawn": [
		"大家伙来了。",
		"终于派出像样的对手了吗？",
		"块头越大，拆起来越带感！",
		"正主登场，这下有意思了。",
		"别光摆造型，让我看看你的本事！",
	],
	"perfect_dodge": [
		"太慢了。",
		"打不着，略略略。",
		"破绽百出，看得一清二楚。",
		"就这点速度也想碰到我？",
		"差一点哦，可惜差得远呢。",
	],
	"drive_hit": [
		"借过借过！",
		"滴滴！前面让一让！",
		"注意交通安全，别往车头撞啊！",
		"油门踩到底，风景真不错！",
		"这叫合法超车，懂不懂？",
	],
}

static var _bubble_tex_cache: ImageTexture = null

var _player: Player = null
var _clock: float = 0.0
var _last_any_time: float = -999.0
var _line_last_time: Dictionary = {} # text -> float
var _start_timer: float = 1.15
var _start_spoken: bool = false
var _last_weapon_count: int = 1
var _was_low_hp: bool = false
var _last_streak_milestone: int = 0
var _bubble_root: Node3D = null
var _bubble_bg: Sprite3D = null
var _bubble_label: Label3D = null
var _bubble_life: float = 0.0
var _bubble_max_life: float = 2.6
var _last_spoken_text: String = ""
var _armor_cb: Callable = Callable()


static func _get_bubble_texture() -> ImageTexture:
	if _bubble_tex_cache != null:
		return _bubble_tex_cache
	var w: int = 256
	var h: int = 84
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var border := Color(0.08, 0.07, 0.09, 0.98)
	var fill := Color(0.99, 0.99, 0.98, 0.96)
	var body_h: int = 66
	var r: float = 16.0
	for y: int in range(body_h):
		for x: int in range(w):
			var dx: float = 0.0
			var dy: float = 0.0
			if float(x) < r:
				dx = r - float(x)
			elif float(x) > float(w - 1) - r:
				dx = float(x) - (float(w - 1) - r)
			if float(y) < r:
				dy = r - float(y)
			elif float(y) > float(body_h - 1) - r:
				dy = float(y) - (float(body_h - 1) - r)
			var dist: float = sqrt(dx * dx + dy * dy)
			if dist <= r:
				img.set_pixel(x, y, border if dist >= r - 4.0 else fill)
	# 底部小三角尖嘴
	var tx_c: int = w / 2
	for y: int in range(body_h - 4, h - 2):
		var frac: float = float(y - (body_h - 4)) / float(h - 2 - (body_h - 4))
		var half_w: int = int(roundf(lerpf(12.0, 1.0, frac)))
		for x: int in range(tx_c - half_w, tx_c + half_w + 1):
			if x >= 0 and x < w:
				var is_edge: bool = abs(x - tx_c) >= maxi(0, half_w - 3) or y >= h - 5
				img.set_pixel(x, y, border if is_edge else fill)
	_bubble_tex_cache = ImageTexture.create_from_image(img)
	return _bubble_tex_cache


func setup(p_player: Player) -> void:
	_player = p_player


func _ready() -> void:
	_last_weapon_count = RunState.build.get_weapon_count() if RunState.build != null else 1
	_build_bubble_visual()
	_connect_signals()


func _exit_tree() -> void:
	_disconnect_signals()
	if is_instance_valid(_bubble_root):
		_bubble_root.queue_free()


func _build_bubble_visual() -> void:
	_bubble_root = Node3D.new()
	_bubble_root.name = "HeroSpeechBubble"
	_bubble_root.visible = false
	add_child(_bubble_root)

	_bubble_bg = Sprite3D.new()
	_bubble_bg.texture = _get_bubble_texture()
	_bubble_bg.pixel_size = 0.0082
	_bubble_bg.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble_bg.no_depth_test = true
	_bubble_bg.shaded = false
	_bubble_bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bubble_bg.render_priority = 18
	_bubble_root.add_child(_bubble_bg)

	_bubble_label = Label3D.new()
	_bubble_label.font = FX.get_ui_font()
	_bubble_label.font_size = 30
	_bubble_label.pixel_size = 0.0076
	_bubble_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble_label.no_depth_test = true
	_bubble_label.shaded = false
	_bubble_label.modulate = Color(0.08, 0.07, 0.09, 1.0)
	_bubble_label.outline_size = 0
	_bubble_label.render_priority = 19
	_bubble_label.position = Vector3(0.0, 0.06, 0.0)
	_bubble_root.add_child(_bubble_label)


func _connect_signals() -> void:
	if RunState.build != null:
		if not RunState.build.weapons_changed.is_connected(_on_weapons_changed):
			RunState.build.weapons_changed.connect(_on_weapons_changed)
		if not RunState.build.weapon_evolved.is_connected(_on_weapon_evolved):
			RunState.build.weapon_evolved.connect(_on_weapon_evolved)
	if not RunState.kills_changed.is_connected(_on_kills_changed):
		RunState.kills_changed.connect(_on_kills_changed)
	if not Investigation.wanted_level_up.is_connected(_on_wanted_level_up):
		Investigation.wanted_level_up.connect(_on_wanted_level_up)
	if is_instance_valid(_player):
		if not _player.hp_changed.is_connected(_on_hp_changed):
			_player.hp_changed.connect(_on_hp_changed)
		if not _player.perfect_dodge_triggered.is_connected(_on_perfect_dodge):
			_player.perfect_dodge_triggered.connect(_on_perfect_dodge)
		if _player.has_signal("attack_deflected") and not _player.is_connected("attack_deflected", Callable(self, "_on_attack_deflected")):
			_player.connect("attack_deflected", Callable(self, "_on_attack_deflected"))
		var vc: PlayerVehicle = _player.get_vehicle_controller()
		if is_instance_valid(vc) and not vc.vehicle_hit_police.is_connected(_on_drive_hit_police):
			vc.vehicle_hit_police.connect(_on_drive_hit_police)
	_armor_cb = Callable(self, "_on_armor_broken")
	ArmorCracks.on_armor_broken = _armor_cb


func _disconnect_signals() -> void:
	if ArmorCracks.on_armor_broken == _armor_cb:
		ArmorCracks.on_armor_broken = Callable()
	if RunState.build != null:
		if RunState.build.weapons_changed.is_connected(_on_weapons_changed):
			RunState.build.weapons_changed.disconnect(_on_weapons_changed)
		if RunState.build.weapon_evolved.is_connected(_on_weapon_evolved):
			RunState.build.weapon_evolved.disconnect(_on_weapon_evolved)
	if RunState.kills_changed.is_connected(_on_kills_changed):
		RunState.kills_changed.disconnect(_on_kills_changed)
	if Investigation.wanted_level_up.is_connected(_on_wanted_level_up):
		Investigation.wanted_level_up.disconnect(_on_wanted_level_up)
	if is_instance_valid(_player):
		if _player.hp_changed.is_connected(_on_hp_changed):
			_player.hp_changed.disconnect(_on_hp_changed)
		if _player.perfect_dodge_triggered.is_connected(_on_perfect_dodge):
			_player.perfect_dodge_triggered.disconnect(_on_perfect_dodge)
		if _player.has_signal("attack_deflected") and _player.is_connected("attack_deflected", Callable(self, "_on_attack_deflected")):
			_player.disconnect("attack_deflected", Callable(self, "_on_attack_deflected"))
		var vc: PlayerVehicle = _player.get_vehicle_controller()
		if is_instance_valid(vc) and vc.vehicle_hit_police.is_connected(_on_drive_hit_police):
			vc.vehicle_hit_police.disconnect(_on_drive_hit_police)


func notify_boss_spawned() -> void:
	try_say("boss_spawn")


func get_last_spoken_text() -> String:
	return _last_spoken_text


func is_bubble_visible() -> bool:
	return is_instance_valid(_bubble_root) and _bubble_root.visible


func advance_clock(seconds: float) -> void:
	_clock += maxf(0.0, seconds)


func reset_cooldowns() -> void:
	_last_any_time = -999.0
	_line_last_time.clear()


func try_say(event_key: String, force_ignore_global_cd: bool = false) -> String:
	if RunState.run_ended:
		return ""
	if is_instance_valid(_player) and _player.is_caught():
		return ""
	if not LINES_BY_EVENT.has(event_key):
		return ""
	# 任意两句台词之间至少隔 6 秒
	if not force_ignore_global_cd and (_clock - _last_any_time) < Tuning.HERO_LINE_GLOBAL_COOLDOWN:
		return ""

	var pool: Array = LINES_BY_EVENT[event_key] as Array
	var candidates: Array[String] = []
	for line_v: Variant in pool:
		var s: String = String(line_v)
		var prev_t: float = float(_line_last_time.get(s, -999.0))
		# 同一句话 20 秒内不重复
		if (_clock - prev_t) >= Tuning.HERO_LINE_SAME_COOLDOWN:
			candidates.append(s)

	if candidates.is_empty():
		return ""

	var chosen: String = candidates[randi() % candidates.size()]
	_last_any_time = _clock
	_line_last_time[chosen] = _clock
	_last_spoken_text = chosen
	_show_bubble(chosen)
	return chosen


func _show_bubble(text: String) -> void:
	if not is_instance_valid(_bubble_root) or _bubble_label == null or _bubble_bg == null:
		return
	_bubble_label.text = text
	var units: float = 0.0
	for ch: String in text:
		units += 1.0 if ch.unicode_at(0) > 0x2E80 else 0.55
	var scale_x: float = clampf(units * 0.115 + 0.34, 0.72, 2.35)
	_bubble_bg.scale = Vector3(scale_x, 0.88, 1.0)
	_bubble_root.visible = true
	_bubble_max_life = Tuning.HERO_LINE_BUBBLE_SEC
	_bubble_life = _bubble_max_life
	_bubble_bg.modulate.a = 1.0
	_bubble_label.modulate.a = 1.0
	_bubble_root.position = Vector3(0.0, 3.45, 0.0)


func _process(delta: float) -> void:
	_clock += delta

	if not _start_spoken and not RunState.run_ended:
		_start_timer -= delta
		if _start_timer <= 0.0:
			_start_spoken = true
			try_say("start")

	if _bubble_life > 0.0 and is_instance_valid(_bubble_root):
		_bubble_life -= delta
		var elapsed: float = _bubble_max_life - _bubble_life
		var pop: float = lerpf(0.75, 1.0, clampf(elapsed / 0.12, 0.0, 1.0))
		_bubble_root.scale = Vector3(pop, pop, pop)
		_bubble_root.position = Vector3(0.0, 3.45 + clampf(elapsed * 0.12, 0.0, 0.20), 0.0)
		if _bubble_life < 0.35:
			var a: float = clampf(_bubble_life / 0.35, 0.0, 1.0)
			_bubble_bg.modulate.a = a
			_bubble_label.modulate.a = a
		if _bubble_life <= 0.0:
			_bubble_root.visible = false


func _on_weapons_changed() -> void:
	if RunState.build == null:
		return
	var cnt: int = RunState.build.get_weapon_count()
	if cnt > _last_weapon_count:
		try_say("new_weapon")
	_last_weapon_count = cnt


func _on_weapon_evolved(_weapon_id: String, _evolved_name: String) -> void:
	try_say("weapon_evolve")


func _on_kills_changed(total_kills: int, _by_type: Dictionary) -> void:
	for m: int in [5, 10, 20]:
		if total_kills >= m and _last_streak_milestone < m:
			_last_streak_milestone = m
			try_say("kill_streak")
			return
	if total_kills >= 40 and total_kills - _last_streak_milestone >= 20:
		_last_streak_milestone = total_kills
		try_say("kill_streak")


func _on_hp_changed(cur_hp: int, max_hp_val: int) -> void:
	var ratio: float = float(cur_hp) / float(maxi(max_hp_val, 1))
	var is_low: bool = cur_hp > 0 and ratio < Tuning.HERO_LINE_LOW_HP_RATIO
	if is_low and not _was_low_hp:
		try_say("low_hp")
	_was_low_hp = is_low


func _on_armor_broken(_pos: Vector3, _shield: bool) -> void:
	try_say("armor_break")


func _on_attack_deflected() -> void:
	try_say("deflected")


func _on_wanted_level_up(_new_level: int) -> void:
	try_say("wanted_up")


func _on_perfect_dodge(_world_pos: Vector3, _streak: int) -> void:
	try_say("perfect_dodge")


func _on_drive_hit_police(_car: Breakable, _police: Node3D, _speed: float, _damage: int) -> void:
	try_say("drive_hit")
