extends Node3D
var player: Node3D
var wheel: NailongWheel
var phantom: Sprite3D
var form := -1
var age := 0.0
var tick := 0.0
var layer: CanvasLayer

func setup(p_player: Node3D) -> void:
	player = p_player
	global_position = player.global_position
	phantom = NailongVisual.sticker(self, "forms/cien", Tuning.NAILONG_POWER_PHANTOM_HEIGHT)
	phantom.modulate.a = Tuning.NAILONG_STAND_ALPHA
	phantom.render_priority = -1 # 画在人物后面
	layer = CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	wheel = NailongWheel.new()
	wheel.anchor = player
	wheel.interval = Tuning.NAILONG_POWER_INTERVAL
	wheel.radius = Tuning.NAILONG_POWER_RADIUS
	wheel.offset = Vector2(85, -90)
	wheel.fixed_screen_pos = Tuning.NAILONG_POWER_WHEEL_POS # 用户定：轮盘固定在左上角
	layer.add_child(wheel)
	wheel.selected.connect(_selected)
	add_to_group("nailong_wheel_power")

func _selected(value: int) -> void:
	form = value
	age = 0
	for key in ["damage", "attack_speed", "coins", "reduction"]:
		player.set_meta("nailong_" + key, 1.0)
	player.set_meta("nailong_auto_aim", form == 3)
	if form == 2:
		player.set_meta("nailong_reduction", Tuning.NAILONG_POWER_DAMAGE_REDUCTION)
	elif form == 4:
		player.set_meta("nailong_damage", Tuning.NAILONG_EVIL_MULT)
	elif form == 5:
		player.set_meta("nailong_invulnerable_until", Time.get_ticks_msec() + roundi(Tuning.NAILONG_POWER_INVULNERABLE * 1000))
	elif form == 6:
		player.set_meta("nailong_attack_speed", Tuning.NAILONG_RAGE_MULT)
	elif form == 8:
		player.set_meta("nailong_coins", Tuning.NAILONG_POWER_COIN_MULT)
	NailongVisual.set_texture(phantom, "forms/" + NailongWheel.IDS[form], Tuning.NAILONG_POWER_PHANTOM_HEIGHT)
	FX.spawn_popup(player.global_position + Vector3.UP * 2, "轮盘 · " + NailongWheel.NAMES[form], true, NailongWheel.COLORS[form])

func _process(delta: float) -> void:
	if not is_instance_valid(player):
		queue_free()
		return
	age += delta
	tick -= delta
	# 虚影站在人物正后方（远离镜头一侧）、略高，轻轻摇摆，像替身
	global_position = player.global_position + Vector3(sin(age * 1.6) * 0.12, Tuning.NAILONG_POWER_PHANTOM_LIFT + sin(age * 2.3) * 0.06, -Tuning.NAILONG_POWER_PHANTOM_BACK)
	if tick > 0:
		return
	tick = Tuning.NAILONG_POWER_TICK
	if form == 0:
		player.heal(Tuning.NAILONG_POWER_HEAL)
	if form in [1, 7]:
		for cop: Node in get_tree().get_nodes_in_group("police"):
			cop.set_meta("sage_slow_until", Time.get_ticks_msec() + roundi(Tuning.NAILONG_POWER_TICK * 1500))
			if form == 7 and not cop.is_dead() and cop.global_position.distance_to(global_position) < Tuning.NAILONG_POWER_RAIN_RADIUS:
				FX.spawn_popup(cop.global_position + Vector3.UP * 2, "雨 ↓", false, Color.CYAN)
	if form == 4:
		var hazard := preload("res://boss/nailong_hazard.gd").new()
		get_tree().current_scene.add_child(hazard)
		hazard.setup(player.global_position, player, Color.RED, Tuning.NAILONG_HAZARD_RADIUS, Tuning.NAILONG_POWER_FIRE_DAMAGE, 1.0, true)
