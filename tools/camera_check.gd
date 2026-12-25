extends Node
## 镜头检查：Boss 战里主角离 Boss 多远都得留在画面中间附近。
## 量主角的屏幕位置，横向或纵向偏离中心超过 22% 画面就算失败。
var failures: int = 0
var world: Node3D
var player: Player


func _ready() -> void:
	call_deferred("run_checks")


func run_checks() -> void:
	DirAccess.make_dir_recursive_absolute("res://_shots/camera")
	world = load("res://scenes/main.tscn").instantiate() as Node3D
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	await get_tree().process_frame
	await get_tree().process_frame
	player = world.get_node("Player") as Player
	player.external_control = true
	player.set_meta("nailong_invulnerable_until", 1 << 60)
	world.call("get_police_director").set_process(false)
	Investigation.set_paused(true)
	for cop: Node in get_tree().get_nodes_in_group("police"):
		cop.queue_free()
	# 新存档会弹生日窗口并暂停游戏，关掉它
	var prompt: Node = world.get("_birthday_prompt")
	if is_instance_valid(prompt):
		prompt.queue_free()
	get_tree().paused = false
	for kind: String in ["课本", "奶龙", "浣大侠"]:
		var boss: Node3D
		var home := Vector3(0, 0, 0)
		if kind == "课本":
			boss = world.call("spawn_textbook_boss", "math", home)
		elif kind == "奶龙":
			boss = world.call("spawn_nailong_boss")
		elif ExtraBosses.has(kind):
			boss = world.call("spawn_extra_boss", kind)
		if boss == null:
			print("[CAM] %s 没召唤出来，跳过" % kind)
			continue
		await wait(0.5)
		boss.set_physics_process(false)
		boss.set_process(false)
		boss.global_position = home
		for off: Vector3 in [Vector3(3, 0, 0), Vector3(10, 0, 0), Vector3(20, 0, 0), Vector3(-20, 0, 0), Vector3(0, 0, 14), Vector3(0, 0, -14)]:
			await measure(kind, boss, home, off)
		if kind == "课本":
			boss.set("_ult_center", home)
			boss.set("_state", TextbookBoss.State.ULT_COUNTDOWN)
			for off: Vector3 in [Vector3(16, 0, 0), Vector3(0, 0, -16)]:
				await measure("课本终末技", boss, home, off)
		world.set("_active_nailong_boss", null)
		world.set("_active_textbook_boss", null)
		world.set("_active_extra_boss", null)
		boss.queue_free()
		await wait(0.3)
	print("[CAM] RESULT failures=%d" % failures)
	get_tree().quit()


func measure(kind: String, boss: Node3D, home: Vector3, off: Vector3) -> void:
	var until: int = Time.get_ticks_msec() + 1300
	while Time.get_ticks_msec() < until:
		player.global_position = home + off
		player.velocity = Vector3.ZERO
		if is_instance_valid(boss):
			boss.global_position = home
		await get_tree().process_frame
	var cam: Camera3D = get_viewport().get_camera_3d()
	var size: Vector2 = get_viewport().get_visible_rect().size
	var p: Vector2 = cam.unproject_position(player.global_position + Vector3.UP) / size - Vector2.ONE * 0.5
	var b: Vector2 = cam.unproject_position(home + Vector3.UP) / size
	var ok: bool = absf(p.x) <= 0.22 and absf(p.y) <= 0.22
	if not ok:
		failures += 1
	print("[CAM] %s %s 相对Boss(%d,%d) 主角偏离中心 横%d%% 竖%d%% Boss在画面内=%s" % ["PASS" if ok else "FAIL", kind, off.x, off.z, roundi(p.x * 100), roundi(p.y * 100), Rect2(0, 0, 1, 1).has_point(b)])
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_tree().root.get_texture().get_image().save_png("res://_shots/camera/%s_%d_%d.png" % [kind, off.x, off.z])


func wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout
