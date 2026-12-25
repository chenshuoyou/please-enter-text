extends Node3D
const IDS = ["shu", "niu", "hu", "tu", "long", "she", "ma", "yang", "hou", "ji", "gou", "zhu"]
const NAMES = ["奶鼠 · 机灵聚财", "奶牛 · 勤恳力大", "奶虎 · 虎虎生威", "奶兔 · 灵巧平安", "奶龙 · 祥瑞龙腾", "奶蛇 · 智慧灵性", "奶马 · 马到成功", "奶羊 · 三阳开泰", "奶猴 · 聪敏", "奶鸡 · 金鸡报晓", "奶狗 · 忠诚守护", "奶猪 · 富足有福"]


class PetNameplate extends Control:
	const P5_RED := Color(0.843, 0.078, 0.102)
	const P5_CREAM := Color(0.949, 0.890, 0.741)
	const P5_BLACK := Color(0.055, 0.047, 0.055)
	const P5_WHITE := Color(0.98, 0.97, 0.94)

	var anchor: Node3D
	var fixed_screen := Vector2(-1, -1) # >=0 时固定画在屏幕这个点（右下角生肖奶用）
	var head_title: String = ""
	var sub_title: String = ""
	var _font: Font = null

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_font = P5Theme.heavy_font()

	func set_pet_name(full_name: String) -> void:
		var parts: PackedStringArray = full_name.split(" · ")
		if parts.size() >= 2:
			head_title = parts[0]
			sub_title = parts[1]
		else:
			head_title = full_name
			sub_title = ""
		queue_redraw()

	func _process(_delta: float) -> void:
		if not is_instance_valid(anchor):
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		if not is_instance_valid(anchor) or head_title.is_empty():
			return
		var screen_pt: Vector2
		if fixed_screen.x >= 0.0:
			screen_pt = fixed_screen
		else:
			var cam: Camera3D = get_viewport().get_camera_3d()
			if cam == null:
				return
			var world_pos: Vector3 = anchor.global_position + Vector3.UP * (Tuning.NAILONG_PET_HEIGHT + 0.34)
			if cam.is_position_behind(world_pos):
				return
			screen_pt = cam.unproject_position(world_pos) - Vector2(0.0, 10.0)
			var vp: Vector2 = get_viewport_rect().size
			screen_pt = Vector2(clampf(screen_pt.x, 82.0, vp.x - 82.0), clampf(screen_pt.y, 48.0, vp.y - 36.0))

		var f: Font = _font if _font != null else P5Theme.heavy_font()
		var fs_head: int = 13
		var fs_sub: int = 12
		var h_sz: Vector2 = f.get_string_size(head_title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs_head)
		var s_sz: Vector2 = f.get_string_size(sub_title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs_sub) if not sub_title.is_empty() else Vector2.ZERO
		var left_w: float = h_sz.x + 16.0
		var right_w: float = (s_sz.x + 16.0) if not sub_title.is_empty() else 0.0
		var total_w: float = left_w + right_w
		var h: float = 22.0
		var slant: float = 6.0
		var rect := Rect2(-total_w * 0.5, -h * 0.5, total_w, h)

		draw_set_transform(screen_pt, deg_to_rad(-1.6), Vector2.ONE)
		# 错位阴影 + 粗黑外框 + 米白细框
		draw_colored_polygon(P5Theme.slant(Rect2(rect.position + Vector2(2.5, 2.5), rect.size), slant), Color(P5_RED.r, P5_RED.g, P5_RED.b, 0.88))
		draw_colored_polygon(P5Theme.slant(rect.grow(3.2), slant + 0.8), P5_BLACK)
		draw_colored_polygon(P5Theme.slant(rect.grow(1.4), slant + 0.4), P5_CREAM)
		draw_colored_polygon(P5Theme.slant(rect, slant), P5_BLACK)

		# 左侧猩红名牌小格（如「奶鼠」）
		var left_r := Rect2(rect.position.x, rect.position.y, left_w, h)
		draw_colored_polygon(P5Theme.slant(left_r, slant), P5_RED)
		var head_pos := Vector2(left_r.position.x + (left_w - h_sz.x) * 0.5 + 1.0, 4.5)
		draw_string_outline(f, head_pos, head_title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs_head, 3, P5_BLACK)
		draw_string(f, head_pos, head_title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs_head, P5_WHITE)

		# 右侧黑底米白字特性（如「机灵聚财」）
		if not sub_title.is_empty():
			var sub_pos := Vector2(rect.position.x + left_w + (right_w - s_sz.x) * 0.5 - 1.0, 4.2)
			draw_string_outline(f, sub_pos, sub_title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs_sub, 3, P5_BLACK)
			draw_string(f, sub_pos, sub_title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs_sub, P5_CREAM)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 右下角生肖奶贴纸：坐在耄耋左边，轻轻上下晃；发动能力时弹一下（用户 2026-12-15 要求）
class PetCorner extends Control:
	const HEIGHT_PX := 92.0
	const FOOT_FROM_RIGHT := 196.0 # 脚底中心离屏幕右边的距离（耄耋占右下约 140px）
	const FOOT_FROM_BOTTOM := 8.0
	var tex: Texture2D
	var nameplate: Control
	const NAME_SEC := 6.0 # 名牌只在刚来和发动能力时露一下，不长期挡着
	var _age := 0.0
	var _pulse := 0.0
	var _name_t := NAME_SEC

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func pulse() -> void:
		_pulse = 1.0
		_name_t = maxf(_name_t, 2.0)

	func foot_point() -> Vector2:
		var vp: Vector2 = get_viewport_rect().size
		return Vector2(vp.x - FOOT_FROM_RIGHT, vp.y - FOOT_FROM_BOTTOM)

	func _process(delta: float) -> void:
		_age += delta
		_pulse = maxf(0.0, _pulse - delta * 2.5)
		if nameplate != null:
			nameplate.fixed_screen = foot_point() - Vector2(0.0, HEIGHT_PX + 18.0)
			_name_t = maxf(0.0, _name_t - delta)
			nameplate.modulate.a = minf(_name_t * 2.0, 1.0)
		queue_redraw()

	func _draw() -> void:
		if tex == null:
			return
		var s: float = 1.0 + 0.22 * _pulse
		var h: float = HEIGHT_PX * s
		var w: float = h * float(tex.get_width()) / maxf(1.0, float(tex.get_height()))
		var bob: float = absf(sin(_age * 3.2)) * 4.0 + _pulse * 10.0
		var foot: Vector2 = foot_point()
		draw_set_transform(foot + Vector2(0, -2), 0.0, Vector2(1.0, 0.28))
		draw_circle(Vector2.ZERO, w * 0.36, Color(0, 0, 0, 0.28))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_texture_rect(tex, Rect2(foot.x - w * 0.5, foot.y - h - bob, w, h), false)


var player: Node3D
var zodiac := 0
var corner: PetCorner
var age := 0.0
var tick := 0.0
var ability_cd := 0.0
var last_region := Vector2i(999, 999)
var sprite: Sprite3D
var nameplate: PetNameplate
var _nameplate_layer: CanvasLayer


func setup(p_player: Node3D, value: int) -> void:
	player = p_player
	zodiac = value
	global_position = player.global_position + Vector3(1, 0, 1)
	# 龙年生肖使用专属小龙贴纸 zodiac/long.png
	# 生肖奶不再在地图上跟随，改为坐在右下角耄耋旁边；能力以玩家位置为中心发动
	sprite = NailongVisual.sticker(self, "zodiac/" + IDS[value], Tuning.NAILONG_PET_HEIGHT)
	sprite.visible = false
	_nameplate_layer = CanvasLayer.new()
	_nameplate_layer.layer = 3
	add_child(_nameplate_layer)
	corner = PetCorner.new()
	corner.tex = sprite.texture
	_nameplate_layer.add_child(corner)
	nameplate = PetNameplate.new()
	nameplate.anchor = self
	nameplate.set_pet_name(NAMES[value])
	_nameplate_layer.add_child(nameplate)
	corner.nameplate = nameplate
	add_to_group("nailong_pet")
	var bonuses: Dictionary = Tuning.NAILONG_PET_BONUSES[value]
	for key in bonuses:
		player.set_meta("nailong_" + key, bonuses[key])
	if zodiac in [1, 4]:
		player.max_hp = roundi(player.max_hp * float(bonuses.hp))
		player.heal(player.max_hp)
		player.hp_changed.emit(player.hp, player.max_hp)
	if zodiac == 3:
		player.set_meta("nailong_dodge_ready", true)
	if zodiac == 9:
		player.set_meta("nailong_shield", true)
	if zodiac == 10:
		player.set_meta("nailong_guard", true)


func _process(delta: float) -> void:
	if not is_instance_valid(player):
		queue_free()
		return
	age += delta
	tick -= delta
	ability_cd -= delta
	global_position = player.global_position
	if zodiac == 2:
		var region := Vector2i(floori(player.global_position.x / Tuning.NAILONG_PET_REGION_SIZE), floori(player.global_position.z / Tuning.NAILONG_PET_REGION_SIZE))
		if region != last_region:
			last_region = region
			for cop: Node in get_tree().get_nodes_in_group("police"):
				if not cop.is_dead() and cop.global_position.distance_to(global_position) < Tuning.NAILONG_PET_ROAR_RADIUS:
					cop.take_decoy_blind_hit(global_position, 0, Tuning.NAILONG_PET_ROAR_DURATION)
			FX.spawn_popup(global_position + Vector3.UP, "虎啸！", true, Color.GOLD)
			corner.pulse()
	if zodiac == 3 and ability_cd <= 0:
		ability_cd = Tuning.NAILONG_PET_DODGE_INTERVAL
		player.set_meta("nailong_dodge_ready", true)
	if zodiac == 9 and ability_cd <= 0:
		ability_cd = Tuning.NAILONG_PET_SHIELD_INTERVAL
		player.set_meta("nailong_shield", true)
	if tick <= 0:
		tick = Tuning.NAILONG_PET_TICK
		if zodiac == 11:
			_eat_food()
		if zodiac == 7:
			player.heal(Tuning.NAILONG_PET_HEAL)
		if zodiac in [4, 8, 10]:
			var nearest: Node3D
			var distance: float = Tuning.NAILONG_PET_BITE_RADIUS if zodiac == 10 else Tuning.NAILONG_PET_ASSIST_RADIUS
			for cop: Node in get_tree().get_nodes_in_group("police"):
				if not cop.is_dead() and cop.global_position.distance_to(global_position) < distance:
					nearest = cop
					distance = cop.global_position.distance_to(global_position)
			if nearest != null:
				corner.pulse()
				if zodiac == 8:
					RunState.add_cash(Tuning.NAILONG_PET_STEAL_CASH)
				else:
					nearest.take_weapon_hit(Vector3.ZERO, global_position, Tuning.NAILONG_PET_ASSIST_DAMAGE)
				if zodiac == 4:
					var phantom := NailongVisual.sticker(self, "zodiac/long", Tuning.NAILONG_HEIGHT)
					phantom.modulate.a = Tuning.NAILONG_STAND_ALPHA
					get_tree().create_timer(Tuning.NAILONG_PET_PHANTOM_DURATION).timeout.connect(phantom.queue_free)
		if zodiac == 10:
			player.set_meta("nailong_guard", true)


func _eat_food() -> void:
	if not player.can_heal():
		return
	for food: Node in get_tree().get_nodes_in_group("food"):
		if food is Node3D and food.global_position.distance_to(player.global_position) <= Tuning.NAILONG_PET_FOOD_RADIUS:
			var healed: int = player.heal(roundi(Tuning.NAILONG_PET_FOOD_HEAL * float(player.get_meta("nailong_food_heal", 1.0))))
			if healed > 0:
				food.queue_free()
				corner.pulse()
				FX.spawn_popup(player.global_position + Vector3.UP, "有福气 +%d HP" % healed, true, Color.GREEN)
			break
