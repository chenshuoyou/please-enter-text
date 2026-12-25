extends Node
## 测帧用：一头一尾各插一个探针，量出每帧脚本、每次物理脚本、物理引擎各花多少毫秒。只有 stage_bot 带 --bot-quit 时才加
static var proc := PackedFloat32Array()
static var phys := PackedFloat32Array()
static var step := PackedFloat32Array()
static var _a: int = 0
static var _pa: int = 0
static var _pz: int = 0

static var _new: Dictionary = {} # 这一帧新加进来的节点，按脚本数
static var hitch: Array[String] = []

var tail: bool = false


static func put(host: Node) -> void:
	for t: bool in [false, true]:
		var n := new()
		n.tail = t
		n.process_priority = 100000 if t else -100000
		n.process_physics_priority = n.process_priority
		host.add_child(n)
	host.get_tree().node_added.connect(func(x: Node) -> void:
		var sc: Script = x.get_script() as Script
		var k: String = sc.resource_path.get_file() if sc != null else x.get_class()
		_new[k] = int(_new.get(k, 0)) + 1)


static func _note(what: String, ms: float) -> void:
	if ms > 22.0 and proc.size() > 60:
		hitch.append("[卡顿] %.1f 秒 %s %.0f 毫秒 新节点 %s" % [Time.get_ticks_msec() / 1000.0, what, ms, str(_new).left(260)])
	_new.clear()


func _process(_d: float) -> void:
	if tail:
		proc.append((Time.get_ticks_usec() - _a) / 1000.0)
		_note("脚本", proc[-1])
	else:
		_a = Time.get_ticks_usec()
		if _pz > 0:
			step.append((_a - _pz) / 1000.0) # 物理脚本跑完到这一帧脚本开始之间：物理引擎、导航
			_pz = 0


func _physics_process(_d: float) -> void:
	if tail:
		_pz = Time.get_ticks_usec()
		phys.append((_pz - _pa) / 1000.0)
		_note("物理脚本", phys[-1])
	else:
		_pa = Time.get_ticks_usec()


static func _mid(a: PackedFloat32Array) -> String:
	if a.is_empty():
		return "-"
	var b := a.slice(a.size() / 4)
	b.sort()
	return "%.2f（最慢 5%% %.2f）" % [b[b.size() / 2], b[int(b.size() * 0.95)]]


static func report() -> void:
	for h: String in hitch.slice(0, 14):
		print(h)
	print("[分账] 每帧脚本 %s | 每次物理脚本 %s | 物理引擎 %s | 物理次数 %d / 帧数 %d" % [_mid(proc), _mid(phys), _mid(step), phys.size(), proc.size()])
