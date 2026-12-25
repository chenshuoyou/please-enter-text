class_name StageSave
extends RefCounted
## 「继续游戏」的存档。一局只有一份，自动存；死了、通关了就没有了，重开一局会盖掉它。
## 自检和录像带着参数启动，不读也不写玩家的档；要测存档用 --save=路径 另开一份。

const VERSION := 1

static var path: String = "user://run.save"
static var _on: int = -1


static func enabled() -> bool:
	if _on < 0:
		_on = 0 if TitleScreen.is_test_run() else 1
		for a: String in OS.get_cmdline_user_args():
			if a.begins_with("--save="):
				path = a.trim_prefix("--save=")
				_on = 1
	return _on == 1 and not BossTry.active


static func write(flow_state: Dictionary, player_state: Dictionary, map_seed: int) -> bool:
	var d: Dictionary = {
		"v": VERSION,
		"stage": StageRun.capture(),
		"flow": flow_state,
		"player": player_state,
		"investigation": Investigation.capture_snapshot(),
		"run": RunState.capture_run(),
		"build": RunState.build.capture_for_save(),
		"seed": map_seed,
	}
	# 先写到旁边再换过去：写到一半断电，原来那份还在
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("存档写不进去：%s" % error_string(FileAccess.get_open_error()))
		return false
	var ok: bool = f.store_var(d, false)
	f.close()
	return ok and DirAccess.rename_absolute(path + ".tmp", path) == OK


## 没有档、读坏了、是别的版本的，都当没有
static func read() -> Dictionary:
	if not enabled() or not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 64:
		return {}
	var n: int = f.get_32()
	if n != f.get_length() - 4: # store_var 开头写着长度，对不上就是坏档
		return {}
	f.seek(0)
	var v: Variant = f.get_var(false)
	f.close()
	if not v is Dictionary or int((v as Dictionary).get("v", 0)) != VERSION:
		return {}
	var d: Dictionary = v
	for k: String in ["stage", "flow", "player", "investigation", "run", "build"]:
		if not d.get(k) is Dictionary:
			return {}
	return d if WorldDefs.all_ids().has(String(d["stage"].get("world", ""))) else {}


static func wipe() -> void:
	if enabled() and FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


## 给封面看的一行字
static func brief(d: Dictionary) -> String:
	var st: Dictionary = d["stage"]
	var m: String = {"custom": "自定义 · ", "endless": "无尽 · "}.get(String(st.get("mode", "story")), "")
	return m + "第 %d 幅 · %s　血量 %d / %d" % [int(st["index"]) + 1, WorldDefs.get_def(String(st["world"]))["name"], int(d["player"].get("hp", 0)), int(d["player"].get("max_hp", 0))]


## 把档放回各处。之后照常切到主场景，走的是「接着上一幅画」那条路
static func apply(d: Dictionary) -> void:
	RunState.restore_run(d["run"])
	RunState.build.restore_from_save(d["build"])
	StageRun.restore(d["stage"], {"player": d["player"], "investigation": d["investigation"]}, {"flow": d["flow"], "seed": int(d["seed"])})
