extends Node
## 自检 --counter：压场招来了就按「反制」的办法打，看 Boss 会不会真的中招。只走玩家的正常攻击，不直接改数值。
var _seen: Dictionary = {}


func _ready() -> void:
	process_priority = 500


func _physics_process(_d: float) -> void:
	var p: Player = get_tree().get_first_node_in_group(&"player") as Player
	if p == null:
		p = (get_parent().get("_p") as Player)
	var m: BigMove = null
	for n: Node in get_tree().current_scene.find_children("*", "Node3D", true, false):
		if n is BigMove:
			m = n
			break
	var swing: bool = false
	var aim: Vector3 = p.global_position
	if m != null:
		if not _seen.has(m.get_instance_id()):
			_seen[m.get_instance_id()] = true
			print("[counter] 开始 ", m.get_script().get_global_name(), " t=%.1f" % (Time.get_ticks_msec() * 0.001))
			m.over.connect(func(stun: float) -> void: print("[counter] 结束 晕%.1f秒 历时%.1f秒" % [stun, m.t]))
		if m is CatLaser:
			p.global_position = m.ground(m.boss.global_position + Vector3(0.5, 0, 0.8))
		elif m is BallCourt:
			var b: BigTarget = m.get("_last")
			if is_instance_valid(b) and b.on:
				p.global_position = m.ground(b.global_position + Vector3(0, 0, 2.9))
				swing = true
				aim = b.global_position
		elif m is HalfParade and bool(m.get("_march")):
			swing = true
			var best: float = 99.0
			for u: Dictionary in m.get("_us"):
				var at: Vector3 = (u["body"] as Node3D).global_position
				if BigMove.flat(at, p.global_position) < best:
					best = BigMove.flat(at, p.global_position)
					aim = at
	for n: Node in get_tree().current_scene.find_children("*", "Node3D", true, false):
		if n is ShadowBoss and is_instance_valid((n as ShadowBoss).lamp): # 站到灯背后，把灯往他那边打；照出来了就打他
			var sb := n as ShadowBoss
			var seen: bool = float(sb.get("_seen")) > 0.0
			if seen != bool(_seen.get("lit", false)):
				_seen["lit"] = seen
				print("[counter] %s t=%.1f 血 %d" % ["照出来了" if seen else "又藏起来", sb._t if "_t" in sb else 0.0, sb.hp])
			var tgt: Vector3 = sb.global_position if seen else sb.lamp.global_position
			var back: Vector3 = (sb.lamp.global_position - sb.global_position)
			back.y = 0.0
			back = back.normalized() if back.length() > 0.2 and not seen else Vector3.BACK
			p.global_position = Vector3(tgt.x, p.global_position.y, tgt.z) + back * 1.9
			swing = true
			aim = tgt
			break
		if n is ToyBoss and not (n as ToyBoss).counter_spot().is_empty(): # 新 Boss 自己说该站哪、打哪
			var cs: Array = (n as ToyBoss).counter_spot()
			p.global_position = Vector3((cs[0] as Vector3).x, p.global_position.y, (cs[0] as Vector3).z)
			swing = bool(cs[2])
			aim = cs[1]
			break
		if n is SignSwitch and int((n as SignSwitch).left) > 0: # 招牌精停电：去打电闸
			var ss: Vector3 = (n as Node3D).global_position
			p.global_position = Vector3(ss.x, p.global_position.y, ss.z + 2.2)
			swing = true
			aim = ss
			break
		if n is ClientStamp and int((n as ClientStamp).left) > 0: # 甲方大招：去打桌上的章
			if not _seen.has(n.get_instance_id()):
				_seen[n.get_instance_id()] = true
				(n as ClientStamp).sealed.connect(func() -> void: print("[counter] 定稿了 t=%.1f" % (Time.get_ticks_msec() * 0.001)))
			var st: Vector3 = (n as Node3D).global_position
			p.global_position = Vector3(st.x, p.global_position.y, st.z + 2.2)
			swing = true
			aim = st
			break
	p.external_control = swing
	p.external_attack = swing
	if swing:
		p.external_aim_pos = aim
