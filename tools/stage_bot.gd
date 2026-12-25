extends Node
## 画中世界的自检：--stage-bot 自动玩；--stage-bot=idle 只站着；--snap=目录 --at=秒,秒 定时截图；--god 不会死
var _flow: StageFlow
var _w: Node3D
var _p: Player
var _t: float = 0.0
var _at: PackedFloat64Array = []
var _dir: String = ""
var _idle: bool = false
var _god: bool = false
var _boost: int = 0
var _crowd: int = 0
var _range: bool = false # --range 靶场：警察站着不动，角色站定，准星来回扫
var _keep: float = 0.0 # --keep=米：跟 Boss 保持这么远，专门看远程招
var _swing: bool = false # --swing 靶场里一直按着攻击
var _casts: Array = [] # --cast=秒:技能[:等级[分支]],… 到点放一招
var _bursts: Array = [] # --burst=秒:张数:隔几帧,… 连拍主角周围，配合 --fixed-fps 60 看特效的每一拍
var _roll: Array = []
var _dash_at: Array[float] = [] # --dash-at=秒,秒 到点朝最近的目标冲一次（用来截冲法）
var _style: String = "" # --dash=phantom:3 直接给冲法
var _show: String = "" # --show=form|fork|new|fate|arcana|duo|tree|banner：6 秒时打开对应的界面，只看不选
var _tag: String = ""
var _last_phase: int = -1
var _phase_t: float = 0.0
var _froze: float = 0.0 # 连着暂停了多久
var _boss_hp: int = 0
var _last_heavy: int = 0
var _picks: int = 0
var _stuck: float = 0.0
var _last_pos: Vector3
var _side: float = 1.0
var _quit_at: float = 0.0
var _heli_at: float = -1.0
var _dash_cd: float = 0.0
var _pf: float = 0.0
var _pt: float = 0.0
var _last_us: int = 0
var _frames: Array[float] = []
var _gpu: Array[float] = [] # 显卡每帧花的毫秒
var _cpu: Array[float] = [] # 处理器准备画面花的毫秒
var _pd: float = 0.0
var _pp: float = 0.0
var _eyes: Array = [] # --eye=秒:x:z:距离,… 到点把镜头架到那里看全景，并藏起界面
var _eye: Array = []
var _visits: Array = [] # --house=秒:第几栋[i|w],… 到点站到那栋楼南边；i 进屋里，w 把它的外墙全砸了
var _nai: PackedStringArray = [] # --nai=招,招  奶龙按这个顺序循环出招（二阶段写形态名）
var _nai_i: int = 0
var _nai_t: float = 0.0
var _train: bool = false # --train 有钱就练属性（谁便宜练谁），测成长曲线用
var _hp_was: int = 0
var _hurt_sum: int = 0 # 这一阶段一共挨了多少血（开 --god 也算）
var _film_on: bool = false # --film 录宣传片：藏掉血条、按键、横幅这些界面，只留画面
var _zoom: float = 0.0 # --zoom=0.45 截图只留 Boss 周围这么大一块（占画面高的几成）
var _cuts: Array[Vector2] = [] # --cut-hp=秒:血量比例,… 到点把关底 Boss 的血压到这个比例，用来看大招和死法


func setup(flow: StageFlow, w: Node3D, p: Player) -> void:
	_flow = flow
	_w = w
	_p = p
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.get_cmdline_user_args().has("--hurt-log"):
		_log_hurt.call_deferred()
	for a: String in OS.get_cmdline_user_args():
		if a == "--stage-bot=idle": _idle = true
		elif a == "--counter": add_child(preload("res://tools/big_counter.gd").new())
		elif a == "--god": _god = true
		elif a == "--train": _train = true
		elif a == "--film": _film_on = true
		elif a.begins_with("--act="):
			_idle = true
			var fd: Node = load("res://tools/film_director.gd").new()
			_w.add_child(fd)
			fd.call("setup", _w, _p, a.trim_prefix("--act="))
		elif a == "--range": _range = true
		elif a == "--swing": _swing = true
		elif a.begins_with("--keep="): _keep = float(a.trim_prefix("--keep="))
		elif a.begins_with("--cast="):
			for c: String in a.trim_prefix("--cast=").split(","): _casts.append(Array(c.split(":")))
		elif a.begins_with("--burst="):
			for c: String in a.trim_prefix("--burst=").split(","): _bursts.append(Array(c.split_floats(":")))
		elif a.begins_with("--eye="):
			for c: String in a.trim_prefix("--eye=").split(","): _eyes.append(Array(c.split_floats(":")))
			process_priority = 1000
		elif a.begins_with("--house="):
			for c: String in a.trim_prefix("--house=").split(","): _visits.append([float(c.get_slice(":", 0)), int(c.get_slice(":", 1)), c.right(1)])
		elif a.begins_with("--cut-hp="):
			for c: String in a.trim_prefix("--cut-hp=").split(","): _cuts.append(Vector2(float(c.get_slice(":", 0)), float(c.get_slice(":", 1))))
		elif a.begins_with("--cam="): # --cam=俯角,距离,视场角  临时换镜头做对比
			var cv: PackedFloat64Array = a.trim_prefix("--cam=").split_floats(",")
			_w.set("_cam_pitch_rad", deg_to_rad(cv[0]))
			Tuning.CAMERA_DISTANCE = cv[1]
			Tuning.CAMERA_FOV = cv[2]
			get_viewport().get_camera_3d().rotation.x = -deg_to_rad(cv[0])
		elif a.begins_with("--nai="): _nai = a.trim_prefix("--nai=").split(",", false)
		elif a.begins_with("--zoom="): _zoom = float(a.trim_prefix("--zoom="))
		elif a.begins_with("--snap="): _dir = a.trim_prefix("--snap=")
		elif a.begins_with("--at="):
			for s: String in a.trim_prefix("--at=").split(","): _at.append(float(s))
		elif a.begins_with("--boost="): _boost = int(a.trim_prefix("--boost="))
		elif a.begins_with("--show="): _show = a.trim_prefix("--show=")
		elif a.begins_with("--dash-at="):
			for s: String in a.trim_prefix("--dash-at=").split(","): _dash_at.append(float(s))
		elif a.begins_with("--dash="): _style = a.trim_prefix("--dash=")
		elif a.begins_with("--crowd="): _crowd = int(a.trim_prefix("--crowd="))
		elif a.begins_with("--heli="): _heli_at = float(a.trim_prefix("--heli=")) # 这一秒叫来直升机，四秒后打下来
		elif a.begins_with("--bot-quit="):
			_quit_at = float(a.trim_prefix("--bot-quit="))
			preload("res://tools/cost_probe.gd").put(self)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--hitlag="):
			_idle = true
			var lag: Node = load("res://tools/hit_lag.gd").new()
			_w.add_child(lag)
			lag.call("setup", _w, _p, a.trim_prefix("--hitlag="))
		if a.begins_with("--hitlab="):
			_idle = true
			var lab: Node = load("res://tools/hit_lab.gd").new()
			_w.add_child(lab)
			lab.call("setup", _w, _p, a.trim_prefix("--hitlab="), _dir)
	_tag = StageRun.world
	if _boost > 0 and StageRun.index == 0 or _boost > 0 and StageRun.carry.is_empty():
		for i: int in range(_boost):
			var id: String = ["bat", "katana", "sledge"][0] if i < 5 else "bat"
			RunState.build.add_weapon(id, 1)
			RunState.build.grant_guaranteed_card(ArcanaDefs.RARITY_EPIC, false)
	for a: String in OS.get_cmdline_user_args():
		# --arms=robot:4:twin+wet,banana:5!  指定武器：等级、岔路，感叹号是进化；球棒会先拿掉
		if a.begins_with("--arms=") and StageRun.carry.is_empty():
			RunState.build.weapons.clear()
			for one: String in a.trim_prefix("--arms=").split(","):
				var bits: PackedStringArray = one.trim_suffix("!").split(":")
				RunState.build.add_weapon(bits[0], int(bits[1]) if bits.size() > 1 else 1)
				var e: Dictionary = RunState.build.get_weapon_entry(bits[0])
				if bits.size() > 2:
					e["mods"] = Array(bits[2].split("+"))
				e["evolved"] = one.ends_with("!")
			RunState.build.weapons_changed.emit()
	if _style != "" and RunState.build.get_dash_style().is_empty():
		for i: int in range(int(_style.get_slice(":", 1))):
			RunState.build.grant_dodge_node_directly("%s_%d" % [_style.get_slice(":", 0), i + 1])
	print("[stage-bot] 进入 %d/%s lv=%d hp=%d/%d" % [StageRun.index, StageRun.world, Investigation.wanted_level, _p.hp, _p.max_hp])


func _cast(c: Array) -> void:
	var b: BuildState = RunState.build
	var id: String = String(c[1])
	b.skill_slots[0] = ""
	b.equip_skill(id, 0)
	if c.size() > 2:
		b.skill_levels[id] = int(String(c[2]).left(1))
		b.skill_branches[id] = String(c[2]).substr(1)
	b.skills_changed.emit()
	_p.get_skill_runner().reset_cooldowns()
	print("[cast] %s %s" % [id, _p.get_skill_runner().try_cast_slot(0)])


func _hide_ui() -> void:
	for n: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		var sc: Script = n.get_script() as Script
		if sc != null and sc.resource_path in (["res://ui/hud.gd", "res://stages/stage_hud.gd", "res://cards/duo_banner.gd", "res://stages/boss_try/boss_try_hud.gd"] if _show == "" else ["res://ui/hud.gd"]):
			(n as CanvasLayer).offset = Vector2(9999.0, 9999.0) # 有的界面会自己再显示出来，直接挪出画面


func _film() -> void:
	# 连拍：存主角周围一块，文件名 b<第几组>_<第几张>
	await RenderingServer.frame_post_draw
	var cam: Camera3D = get_viewport().get_camera_3d()
	var img: Image = get_viewport().get_texture().get_image()
	var c: Vector2 = cam.unproject_position(_p.global_position + Vector3.UP * 0.8) * (float(img.get_width()) / get_viewport().get_visible_rect().size.x)
	var s := Vector2i(int(img.get_height() * 0.80), int(img.get_height() * 0.66))
	var o := Vector2i(clampi(int(c.x) - s.x / 2, 0, img.get_width() - s.x), clampi(int(c.y) - s.y / 2, 0, img.get_height() - s.y))
	_roll.append([img.get_region(Rect2i(o, s)), "b%02d_%02d" % [int(get_meta("roll_id", 0)), int(get_meta("roll_k", 0))]])
	set_meta("roll_k", int(get_meta("roll_k", 0)) + 1)


func _process(delta: float) -> void:
	_t += delta
	if _film_on:
		get_window().content_scale_size = Vector2i(1280, 720) # 录 1080p 时界面照 720 排，整体放大
		if not OS.get_cmdline_user_args().has("--film-ui"): # 带原版界面的实机镜头
			_hide_ui()
		if not OS.get_cmdline_user_args().has("--show=new") and RunState.build.item_choice_requested.get_connections().size() > 0 and _flow != null:
			for c: Dictionary in RunState.build.item_choice_requested.get_connections():
				RunState.build.item_choice_requested.disconnect(c["callable"])
	if not _nai.is_empty():
		_drive_nai(delta)
	if not _casts.is_empty() and _t >= float(_casts[0][0]):
		_cast(_casts.pop_front())
	if not _bursts.is_empty() and _t >= float(_bursts[0][0]):
		var bf: int = int(get_meta("bf", 0))
		if bf % int(_bursts[0][2]) == 0:
			_film()
		set_meta("bf", bf + 1)
		if bf + 1 >= int(_bursts[0][1]) * int(_bursts[0][2]):
			_bursts.pop_front()
			set_meta("bf", 0)
			(func() -> void:
				for r: Array in _roll: (r[0] as Image).save_jpg("%s/%s.jpg" % [_dir, r[1]], 0.92)
				_roll.clear()
				set_meta("roll_k", 0)
				set_meta("roll_id", int(get_meta("roll_id", 0)) + 1)).call_deferred()
	if _t > 4.0:
		_pf += 1.0
		# 按真实时钟算。以前用游戏时间倒推，定格的那几帧会被放大几十倍，帧率算出来偏低
		var now_us: int = Time.get_ticks_usec()
		if _last_us > 0:
			var fr: float = float(now_us - _last_us) / 1000000.0
			_pt += fr
			_frames.append(fr)
		_last_us = now_us
		if _quit_at > 0.0:
			var vr: RID = get_tree().root.get_viewport_rid()
			RenderingServer.viewport_set_measure_render_time(vr, true)
			_gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vr))
			_cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(vr) + RenderingServer.get_frame_setup_time_cpu())
			Engine.max_fps = 0 # 测的是能跑多快，不封顶
		_pd += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		_pp += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	while not _at.is_empty() and _t >= _at[0]:
		_snap("%s_%05.1f" % [_tag, _at[0]])
		_at.remove_at(0)
	if _heli_at > 0.0 and _t >= _heli_at:
		_heli_at = -1.0
		var pd: Node = get_tree().current_scene.call("get_police_director")
		pd.call("_spawn_helicopter")
		get_tree().create_timer(4.0).timeout.connect(func() -> void:
			var h: Node3D = pd.call("get_active_helicopter") as Node3D
			if h != null:
				h.global_position = Vector3(get_tree().get_first_node_in_group("player").global_position.x + 3.0, h.global_position.y, get_tree().get_first_node_in_group("player").global_position.z - 3.0)
				h.call("take_damage", 9999, "测试", h.global_position))
	if _quit_at > 0.0 and _t >= _quit_at:
		print("[规则] %s 打出 %d 次，伤害倍率 %.2f" % [StageRun.world, WorldRules.fired, StageRun.rule_mult])
		_frames.sort()
		if _frames.size() > 200:
			print("[帧] 中位 %.1f 毫秒，最慢 1%% %.1f 毫秒，超过 50 毫秒的 %d 帧 / 共 %d" % [_frames[_frames.size() / 2] * 1000.0, _frames[int(_frames.size() * 0.99)] * 1000.0, _frames.filter(func(f: float) -> bool: return f > 0.05).size(), _frames.size()])
		print("[perf] 平均帧率 %.1f 绘制 %.0f 三角面 %.0f 物体 %.0f" % [_pf / maxf(_pt, 0.01), _pd / maxf(_pf, 1.0), _pp / maxf(_pf, 1.0), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
		print("[内存] 显存 %.0f MB（贴图 %.0f）内存 %.0f MB | 每帧脚本 %.1f 毫秒 物理 %.1f 毫秒" % [Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0])
		preload("res://tools/cost_probe.gd").report()
		_gpu.sort()
		_cpu.sort()
		if _gpu.size() > 200:
			print("[显卡] 中位 %.1f 毫秒，最慢 5%% %.1f | [画面准备] 中位 %.1f 毫秒，最慢 5%% %.1f" % [_gpu[_gpu.size() / 2], _gpu[int(_gpu.size() * 0.95)], _cpu[_cpu.size() / 2], _cpu[int(_cpu.size() * 0.95)]])
		_print_build()
		print("[stage-bot] 到点退出 phase=%d score=%.0f/%.0f" % [_flow.phase, _flow.score, _flow.quota])
		for bn: Node in get_tree().get_nodes_in_group(&"maodie_boss"):
			if bn.get("max_hp") != null:
				print("[单挑] %.0f 秒打掉 %d / %d" % [_t, int(bn.get("max_hp")) - int(bn.get("hp")), int(bn.get("max_hp"))])
		get_tree().quit()
		return
	if not _eyes.is_empty() and _t >= float(_eyes[0][0]):
		_eye = _eyes.pop_front()
	if not _eye.is_empty():
		var cam: Camera3D = get_viewport().get_camera_3d()
		cam.global_position = Vector3(_eye[1], 0.0, _eye[2]) + cam.global_basis.z * float(_eye[3])
		for n: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
			(n as CanvasLayer).visible = false
	if not _visits.is_empty() and _t >= float(_visits[0][0]):
		_visit(_visits.pop_front())
	if _show != "" and _t >= 6.0:
		if not has_meta("shown"):
			set_meta("shown", true)
			_open_show()
		return
	if _crowd > 0 and _t >= 6.0:
		# --crowd=12：到点在身边围一圈打不死的警察，专门看武器效果
		for i: int in range(_crowd):
			var c := Police.new()
			c.setup(PoliceTiers.Tier.PATROL, _p, [], 1.0, 1.0)
			_w.add_child(c)
			var a: float = TAU * float(i) / float(_crowd)
			c.global_position = _p.global_position + Vector3(cos(a), 0.0, sin(a)) * (4.0 + 1.6 * float(i % 3))
			c.max_hp = 9999 if not _film_on else 26 # 拍片子时要能被打飞
			c.hp = c.max_hp
			if _range:
				c.set_physics_process(false)
				var ra: float = lerpf(-0.7, 0.7, float(i) / maxf(float(_crowd - 1), 1.0))
				c.global_position = _p.global_position + Vector3(cos(ra), 0.0, sin(ra)) * (4.6 + 1.5 * float(i % 2))
		_crowd = 0
	if _flow.phase != _last_phase:
		if _flow.phase == StageFlow.Phase.PICK:
			_print_build()
		print("[stage-bot] t=%.1f 阶段 %d -> %d hp=%d/%d lv=%d kills=%d 损失=%d" % [_t, _last_phase, _flow.phase, _p.hp, _p.max_hp, Investigation.wanted_level, RunState.total_kills, RunState.cash_on_hand])
		if _last_phase == StageFlow.Phase.SMASH:
			print("[节奏] 第%d关 砸了 %.0f 秒，挨打 %d，等级 %d，指标来源 %s，悬赏成%d败%d" % [StageRun.index, _phase_t, _hurt_sum, Investigation.wanted_level, _flow.tally, _flow._bounty.done_n, _flow._bounty.fail_n])
			_flow.tally.clear()
		if _last_phase == StageFlow.Phase.MID or _last_phase == StageFlow.Phase.FINAL:
			print("[节奏] 第%d关 %s 打了 %.0f 秒，血 %d，每秒 %.1f，挨打 %d" % [StageRun.index, "特殊" if _last_phase == StageFlow.Phase.MID else "关底", _phase_t, _boss_hp, _boss_hp / maxf(_phase_t, 1.0), _hurt_sum])
		_hurt_sum = 0
		_last_phase = _flow.phase
		_phase_t = 0.0
	_phase_t += delta
	if _flow.is_duel():
		for b0: Node in get_tree().get_nodes_in_group(&"maodie_boss"):
			if b0.get("max_hp") != null: _boss_hp = int(b0.get("max_hp"))
	if _flow._heavy != _last_heavy:
		_last_heavy = _flow._heavy
		print("[节奏] 第%d关 重兵 %s 状态 %d t=%.0f" % [StageRun.index, StageRun.heavy_kind(), _last_heavy, _t])
	if _flow.phase >= StageFlow.Phase.MID and not _cuts.is_empty() and _t >= _cuts[0].x:
		for b: Node in get_tree().get_nodes_in_group(&"maodie_boss"):
			if b is GrandBoss:
				(b as GrandBoss).hp = maxi(1, int((b as GrandBoss).max_hp * _cuts[0].y))
			elif b.get("hp") != null:
				b.set("hp", maxi(1, int(int(b.get("max_hp")) * _cuts[0].y)))
		_cuts.remove_at(0)
	if RunState.run_ended and _show != "result":
		set_process(false)
		_print_build()
		print("[stage-bot] 结束 won=%s index=%d 用时=%.0f 死于=%s" % [StageRun.won, StageRun.index, RunState.run_elapsed, _p.get_last_damage_source()])
		if _dir != "": await _snap("%s_end" % _tag)
		await get_tree().create_timer(1.0, true).timeout
		get_tree().quit()
		return
	var ui: ItemChoiceUI = _w.call("get_item_choice_ui")
	if ui.is_open() and _phase_t > 0.4:
		ui.choose_index(0)
		_picks += 1
	if RunState.build.has_pending_skill_replace():
		ui.choose_skill_replace(0)
	var pui: PoincareChoiceUI = _w.call("get_poincare_ui") as PoincareChoiceUI
	if is_instance_valid(pui) and pui.is_open():
		print("[stage-bot] 庞加莱归零选择")
		pui.choose_rewind()
		if pui.is_open():
			pui.choose_accept_zero()
	for b: Node in get_tree().get_nodes_in_group(&"maodie_boss"): # 奶龙求饶：随便选一个
		if b is NailongBoss and is_instance_valid(b.get("choice")) and (b.get("choice") as PoincareChoiceUI).is_open() and _phase_t > 1.0:
			var spare: bool = OS.get_cmdline_user_args().has("--spare") or (not OS.get_cmdline_user_args().has("--no-spare") and randf() < 0.5)
			print("[stage-bot] 奶龙求饶：%s" % ("接受" if spare else "拒绝"))
			if spare:
				(b.get("choice") as PoincareChoiceUI).choose_rewind()
			else:
				(b.get("choice") as PoincareChoiceUI).choose_accept_zero()
	_froze = _froze + delta if get_tree().paused else 0.0
	if _froze > 60.0:
		print("[stage-bot] 卡在暂停，退出")
		get_tree().quit(1)
	if get_tree().paused and int(_t * 60.0) % 1200 == 0:
		print("[stage-bot] 还在暂停 t=%.0f phase=%d 三选一=%s(关闭中 %s 可见 %s) 换招=%s 庞加莱=%s 选画=%s 选卡=%s 菜单=%s 快进=%.2f" % [_t, _flow.phase, ui._is_open, ui._is_closing, ui.visible, ui._replace_open, is_instance_valid(pui) and pui.is_open(), _flow._ui.get_pick() != null, _flow._ui.get_card_panel() != null, get_tree().root.find_child("PauseMenu", true, false) != null and get_tree().root.find_child("PauseMenu", true, false).get("_is_open"), Engine.time_scale])
	var pick: Control = _flow._ui.get_pick()
	if pick != null and _phase_t > 2.4:
		if _dir != "" and not has_meta("p%d" % StageRun.index):
			set_meta("p%d" % StageRun.index, true)
			_snap("%s_pick" % _tag)
			return
		pick.call("pick", 0)
	var cards: CardPickPanel = _flow._ui.get_card_panel()
	if cards != null and cards._t > 1.6 and cards._chosen == -99:
		if _dir != "":
			await _snap("%s_cards_%d" % [_tag, Engine.get_process_frames()])
		if is_instance_valid(cards) and cards._chosen == -99:
			var k: int = randi() % cards.get_cards().size()
			print("[stage-bot] 选卡：%s" % cards.get_cards()[k]["name"])
			cards.pick(k)
	if _train and _flow.phase == StageFlow.Phase.SMASH and not get_tree().paused:
		var low: String = ""
		for s: String in HeroStats.ORDER:
			var c: int = RunState.build.hero_stats.get_next_cost(s)
			if c > 0 and (low == "" or c < RunState.build.hero_stats.get_next_cost(low)):
				low = s
		if low != "" and RunState.build.hero_stats.can_afford(low):
			RunState.build.buy_hero_stat(low)
	if _god:
		_hurt_sum += _p.max_hp - _p.hp
		_p.hp = _p.max_hp
	else:
		_hurt_sum += maxi(0, _hp_was - _p.hp)
		_hp_was = _p.hp


func _open_show() -> void:
	var b: BuildState = RunState.build
	match _show:
		"form", "fork", "new":
			var all: Array = []
			for i: int in range(60):
				b._choice_offer_count = 3
				for o: Dictionary in b._generate_choice_options(false):
					var is_form: bool = String(o.get("weapon_mod", "")).begins_with("form_")
					var ok: bool = is_form if _show == "form" else (o["choice_type"] == "weapon_upgrade" and o.has("weapon_mod") and not is_form if _show == "fork" else o["choice_type"] == "new_weapon")
					if ok and all.size() < 3 and not all.any(func(x: Dictionary) -> bool: return x["id"] == o["id"]):
						all.append(o)
			(_w.call("get_item_choice_ui") as ItemChoiceUI).open_preview_options(all, "看一眼")
		"result": # 往死里塞东西，看结算界面会不会撑爆
			for i: int in range(140):
				b.opened_cards.append({"arcana_id": randi() % 12, "rarity": randi() % 4, "name": "愚者", "is_reversed": false})
			for k: int in range(2):
				for it: Dictionary in ItemDefs.ALL_ITEMS:
					b.acquired_items.append(String(it["id"]))
			for w: String in ["katana", "shotgun", "sledge", "chainsaw", "nailgun", "banana"]:
				b.weapons.append({"id": w, "level": 3, "evolved": w == "shotgun", "mods": []})
			b.fates = ["priestess", "hanged", "moon"] as Array[String]
			b.skill_slots = ["slam", "fadeaway"] as Array[String]
			RunState.cash_on_hand = 123456789
			_p.set("hp", 0)
			RunState.end_run(false)
		"style":
			b._choice_offer_count = 2
			b._choice_open = true
			var st: Array[Dictionary] = b._generate_choice_options(false)
			b._choice_open = false
			(_w.call("get_item_choice_ui") as ItemChoiceUI).open_preview_options(st, "选一种冲法")
		"fate":
			_flow._offer_fate("开局先抽一张")
		"arcana":
			_flow._offer_arcana()
		"duo", "banner":
			for k: int in range(2):
				var id: int = int(ArcanaDefs.PAIRS[2][k])
				b.add_arcana_points(id, ArcanaDefs.pair_need_points(id))
		"tree":
			for n: Node in get_tree().root.find_children("*", "", true, false):
				if n.has_method("toggle_from_escape"):
					n.call("open_menu", -1, true)
					n.call("show_status_right", 0)


func _print_build() -> void:
	var b: BuildState = RunState.build
	var pts: Array[String] = []
	for id: Variant in b.arcana_points.keys():
		pts.append("%s%d" % [ArcanaDefs.get_arcana_def(int(id))["name"], b.get_arcana_points(int(id))])
	var ws: Array[String] = []
	for w: Dictionary in b.get_weapons():
		ws.append("%s%d%s:%d" % [w["id"], w["level"], "进" if w["evolved"] else "", b.get_weapon_damage(String(w["id"]))])
	print("[构筑] 第%d关 强化选了 %d 次，抽牌 %d 张" % [StageRun.index, _picks, b.opened_cards.size()])
	print("[构筑] 塔罗 %s 合体 %s 命运 %s 武器 %s 悬赏 成%d 败%d" % [pts, b.duos, b.fates, ws, _flow._bounty.done_n, _flow._bounty.fail_n])
	print("[构筑] 命运效果 %s 塔罗效果 %s" % [FateRuntime.current.stats, ArcanaRuntime.current.stats])
	print("[构筑] 新武器 %s 岔路 %s" % [GadgetWeapons.current.stats, WeaponMods.current.stats])
	print("[防秒] 各 Boss 被削掉的伤害 %s，强度 %.0f" % [BossGuard.trimmed, b.power_index()])
	print("[属性] 总 %d 级 %s 现金 %d 伤害倍率 %.2f 攻击间隔 %.2f 暴击 +%.0f%%" % [b.hero_stats.get_total_levels(), b.hero_stats.levels, RunState.cash_on_hand, b.get_damage_mult(), b.attack_cooldown_mult(), b.get_crit_chance_bonus() * 100.0])
	print("[构筑] 冲法 %s %d 级 %s" % [b.get_dash_style(), b.get_dodge_node_count(), _p.get_dash_styles().stats])


func _visit(v: Array) -> void:
	var bs: Array[Dictionary] = _w.call("get_buildings")
	var rec: Dictionary = bs[int(v[1]) % bs.size()]
	var wb: Rect2 = rec["world_bounds"]
	print("[stage-bot] 看房子 %d/%d %s %s" % [int(v[1]), bs.size(), rec["template"], wb])
	if v[2] == "w":
		for p: Variant in (rec["panels"] as Array).duplicate():
			if is_instance_valid(p) and (p as WallPanel).is_load_bearing:
				(p as WallPanel).take_hit(9999, Vector3(0, 0, -1), (p as WallPanel).get_world_center())
		return
	_p.global_position = Vector3(wb.get_center().x, 0.1, wb.get_center().y if v[2] == "i" else wb.end.y + 3.2)
	_p.velocity = Vector3.ZERO


func _press(k: int) -> void:
	for d: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = k
		e.keycode = k
		e.pressed = d
		Input.parse_input_event(e)


func _physics_process(delta: float) -> void:
	if get_tree().paused or RunState.run_ended or _idle:
		return
	_dash_cd -= delta
	if _range:
		_p.external_control = true
		_p.external_aim_pos = _p.global_position + Vector3(1.0, 0.0, 0.0).rotated(Vector3.UP, 0.5 * sin(_t * 1.3)) * 5.0
		_p.external_move_dir = Vector3.ZERO
		if not _dash_at.is_empty() and _t >= _dash_at[0]:
			_dash_at.remove_at(0)
			_p.external_dash = true
			_p.external_move_dir = Vector3(1.0, 0.0, 0.0)
			_dash_cd = 0.6
		_p.external_attack = _dash_cd > 0.0 or _swing # 冲完按着攻击，看冲刺招
		return
	var target: Node3D = _find()
	if target == null:
		_p.external_attack = false
		_p.external_move_dir = Vector3.ZERO
		return
	var to: Vector3 = target.global_position - _p.global_position
	to.y = 0.0
	var d: float = to.length()
	var dir: Vector3 = to.normalized()
	var boss: bool = target.is_in_group(&"maodie_boss")
	var reach: float = 2.2 if boss else 1.5
	if _keep > 0.0 and boss:
		reach = _keep
		if d < _keep - 1.0:
			dir = -dir
			d = 99.0
	_p.external_control = true
	for b: Node in get_tree().get_nodes_in_group(&"maodie_boss"): # 课本倒计时大招：往圈外跑
		if b is TextbookBoss and (b as TextbookBoss).is_in_ultimate():
			var out: Vector3 = _p.global_position - (b as TextbookBoss).get_ultimate_center()
			out.y = 0.0
			if out.length() < Tuning.TEXTBOOK_ULT_RADIUS + 1.5:
				var go: Vector3 = out.normalized() if out.length() > 0.5 else Vector3.BACK
				_stuck = _stuck + delta if _p.global_position.distance_to(_last_pos) < 0.02 else maxf(0.0, _stuck - delta * 0.5)
				_last_pos = _p.global_position
				if _stuck > 0.4: # 撞墙了就贴着墙绕
					go = go.rotated(Vector3.UP, 1.2 * _side)
				_p.external_aim_pos = _p.global_position + go * 4.0
				_p.external_attack = _stuck > 0.4
				_p.external_move_dir = go
				_p.external_dash = _dash_cd <= 0.0
				if _dash_cd <= 0.0:
					_dash_cd = 1.0
				return
	_p.external_aim_pos = target.global_position
	_p.external_attack = d < reach + 0.8
	var mv: Vector3 = dir if d > reach else dir.rotated(Vector3.UP, PI * 0.5) * _side * 0.7
	# 躲红圈：Boss 说这里要挨打就横着冲
	if boss and target.has_method("is_telegraphing_near") and bool(target.call("is_telegraphing_near", _p.global_position)):
		mv = (dir.rotated(Vector3.UP, PI * 0.6) * _side)
		if _dash_cd <= 0.0:
			_p.external_dash = true
			_dash_cd = 1.0
	if _p.global_position.distance_to(_last_pos) < 0.02:
		_stuck += delta
		if _stuck > 0.6:
			_side = -_side
			mv = dir.rotated(Vector3.UP, PI * 0.5) * _side
			_p.external_attack = true
			if _stuck > 1.2:
				_p.external_dash = true
				_stuck = 0.0
	else:
		_stuck = 0.0
	_last_pos = _p.global_position
	if _style != "" and _dash_at.is_empty() and _dash_cd <= 0.0 and d < 6.0:
		_p.external_dash = true
		_dash_cd = 1.6 + randf()
	if not _dash_at.is_empty() and _t >= _dash_at[0]:
		_dash_at.remove_at(0)
		_p.external_dash = true
		mv = dir
	_p.external_move_dir = mv
	if _dash_at.is_empty() and _p.has_method("try_cast_skill") and Engine.get_physics_frames() % 120 == 0 and d < 5.0:
		_p.try_cast_skill(0)
		_p.try_cast_skill(1)


func _log_hurt() -> void:
	while not is_instance_valid(_p):
		await get_tree().process_frame
	_p.player_damaged_by.connect(func(src: String, dmg: int) -> void: print("[挨打] t=%.1f %s -%d 剩 %d" % [_t, src, dmg, _p.hp]))


func _find() -> Node3D:
	var best: Node3D = null
	var bd: float = 1e9
	for g: StringName in [&"maodie_boss", &"police", &"breakables"]:
		for n: Node in get_tree().get_nodes_in_group(g):
			if not (n is Node3D) or n.is_queued_for_deletion():
				continue
			if g == &"police" and (n as Police).is_dead():
				continue
			if g == &"breakables" and bool(n.call("is_broken")):
				continue
			if g == &"maodie_boss" and n.has_method("is_defeated") and bool(n.call("is_defeated")):
				continue
			var dd: float = (n as Node3D).global_position.distance_to(_p.global_position)
			if g == &"police":
				dd = dd * 0.8 if dd < 6.0 else 1e8
			if dd < bd:
				bd = dd
				best = n
		if g == &"maodie_boss" and best != null:
			return best
	return best


func _snap(n: String) -> void:
	if _dir == "":
		return
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var b: Node3D = _nailong() if _zoom > 0.0 else null
	if b != null:
		var c: Vector2 = get_viewport().get_camera_3d().unproject_position(b.global_position + Vector3.UP * 1.6) * (float(img.get_width()) / get_viewport().get_visible_rect().size.x)
		var s := Vector2i(int(img.get_height() * _zoom * 1.3), int(img.get_height() * _zoom))
		img = img.get_region(Rect2i(Vector2i(clampi(int(c.x) - s.x / 2, 0, img.get_width() - s.x), clampi(int(c.y) - s.y / 2, 0, img.get_height() - s.y)), s))
	img.save_jpg("%s/%s.jpg" % [_dir, n], 0.9)


func _nailong() -> Node3D:
	for n: Node in get_tree().get_nodes_in_group(&"nailong_boss"):
		return n as Node3D
	return null


## 奶龙一招接一招按单子出，看动作用
func _drive_nai(delta: float) -> void:
	var b: NailongBoss = _nailong() as NailongBoss
	if b == null or b.transition > 0 or bool(b.get("_entrance")):
		return
	var src: Node = b.phase2_moves if b.phase == 2 else (b.family_combos if b.phase == 3 else b.attacks)
	if not is_instance_valid(src) or String(src.get("current")) != "":
		_nai_t = 0.0
		return
	_nai_t += delta
	if _nai_t < 0.12:
		return
	var id: String = _nai[_nai_i % _nai.size()]
	_nai_i += 1
	if b.phase == 2:
		b.set_form(NailongWheel.IDS.find(id))
	src.call("begin", id)
	print("[nai] %.1f %s" % [_t, id])
