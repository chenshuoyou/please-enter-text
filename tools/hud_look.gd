extends Node
## 界面遮挡自检：六把武器、两招、一种冲法、一排道具、生肖奶、耄耋气泡全摆满，截图看有没有互相压住。
## 用法：WIN=1 res://tools/hud_look.tscn -- --stage --world=real --no-fate --god --out=<目录前缀>

var _out: String = "user://hud"


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
	_go.call_deferred()


func _go() -> void:
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.current_scene = null
	tree.root.add_child(self)
	tree.change_scene_to_file("res://scenes/main.tscn")
	await _wait(2.5)
	var w: Node = tree.current_scene
	var p: Player = tree.get_first_node_in_group(&"player") as Player
	var bd: Node = w.get("_birthday_prompt") as Node # 测试里不碰生日存档，直接撤掉弹窗
	if is_instance_valid(bd):
		w.set("_birthday_prompt", null)
		bd.free()
	tree.paused = false
	await _wait(0.5)
	await _shot("a_start")
	var b: BuildState = RunState.build
	for id: String in ["chainsaw", "trash_ball", "plunger", "flail", "robot"]:
		b.add_weapon(id, 3)
	for id: String in ["protein", "red_bull", "knee_pads", "magnet", "spring_boots", "demolition_crew", "siren_jammer"]:
		b.grant_item_directly(id)
	b.grant_dodge_branch_full(DodgeTreeDefs.ALL_BRANCHES[0])
	b.equip_skill("palm")
	b.equip_skill("dimension_slash")
	var pet: Node3D = preload("res://player/zodiac_pet.gd").new()
	w.add_child(pet)
	pet.call("setup", p, 10)
	await _wait(4.0)
	var m: MascotAnnouncerHud = tree.root.find_children("*", "MascotAnnouncerHud", true, false)[0] as MascotAnnouncerHud
	m.push_alert("⚠ BOSS 来袭", "装甲车 Boss 杀过来了！", 4.0, 2, false, "boss_tank", null, null)
	await _wait(1.2)
	await _shot("b_full")
	await _wait(6.0)
	await _shot("c_later")
	(w.call("get_pause_menu") as PauseMenu).open_menu(PauseMenu.TAB_STATUS, true)
	await _wait(0.6)
	await _shot("d_pause")
	tree.quit()


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true).timeout


func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [_out, n])
