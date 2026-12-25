extends Node
## 试玩用：启动参数 `-- --fight=nailong`（或 maodie / mech / boss/extra_bosses.gd 里登记的名字）开局几秒后直接召唤 Boss，玩家手动操作。
## 可选 `--fight-phase=2/3` 直接跳到奶蛙二/三阶段；`--all-weapons` 给全武器。
var world: Node
var player: Node3D
var which := "nailong"
var phase := 1

func setup(p_world: Node, p_player: Node3D, p_which: String, p_phase: int) -> void:
	world = p_world
	player = p_player
	which = p_which
	phase = p_phase

func _ready() -> void:
	await get_tree().create_timer(3.0).timeout
	if not is_instance_valid(player):
		return
	# 先清掉开局警察，专心打 Boss（Boss 自己召唤的奶警/警察不受影响）
	world.get_police_director().set_process(false)
	for cop: Node in get_tree().get_nodes_in_group("police"):
		cop.queue_free()
	await get_tree().process_frame
	if which == "mech":
		# 警用机甲：通缉拉到 15，恢复警察调度，直接走钢索空投（Claude 2026-12-15）
		Investigation.wanted_level = Tuning.WANTED_BOSS_MECH_LEVEL
		Investigation.max_wanted_level = Tuning.WANTED_BOSS_MECH_LEVEL
		world.get_police_director().set_process(true)
		world.get_police_director().call("force_spawn_mech")
		return
	if ExtraBosses.has(which):
		print("[Fight] 召唤 %s：%s" % [which, world.call("spawn_extra_boss", which) != null])
		return
	if which == "maodie":
		world.call("_spawn_maodie_boss")
		return
	var boss: Node3D = world.call("spawn_nailong_boss")
	print("[Fight] 奶蛙召唤：", boss != null)
	if boss != null and phase > 1:
		await get_tree().create_timer(4.0).timeout
		if is_instance_valid(boss):
			boss.set("_entrance", false)
			boss.call("enter_phase", phase)
