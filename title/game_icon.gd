class_name GameIcon
extends RefCounted
## 窗口和任务栏上的图标：每次打开游戏换一张。
## 没通关时是她怕大魔王（a0～a3），通关以后处境对调，换成大魔王怕她（b0～b3）。
## 桌面上那个 exe 文件自己的图标写死在文件里，换不了，固定用 a1。

const COUNT := 4
static var now: int = -1 # 这次打开用的是第几张
static var flipped: bool = false


static func _open() -> ConfigFile:
	var c := ConfigFile.new()
	c.load(TitleScreen.seen_file)
	return c


## 打败过最后那只 Boss 就算通关（老玩家记的是 met_last）
static func won() -> bool:
	return StageRun.knows("won") or StageRun.knows("met_last")


## 打开游戏时叫一次；从游戏里回封面不会再换，除非这一趟刚通关
static func start() -> void:
	var w: bool = won()
	if now >= 0 and w == flipped:
		return
	if now < 0:
		var c := _open()
		now = posmod(int(c.get_value("icon", "next", 0)), COUNT)
		c.set_value("icon", "next", (now + 1) % COUNT)
		c.save(TitleScreen.seen_file)
	flipped = w
	_apply()


## 点一下贴纸，换下一张
static func turn() -> void:
	now = (now + 1) % COUNT
	_apply()


static func picture() -> Texture2D:
	return load("res://title/icons/%s.png" % key()) as Texture2D


static func key() -> String:
	return "%s%d" % ["b" if flipped else "a", maxi(now, 0)]


static func _apply() -> void:
	if OS.has_feature("windows"):
		DisplayServer.set_native_icon("res://title/icons/%s.ico" % key())
	elif not OS.has_feature("mobile"):
		DisplayServer.set_icon(picture().get_image())
