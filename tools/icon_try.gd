extends Node
## 试图标：--set=a|b --n=0..3，挂上封面并换好窗口图标，停 --hold 秒


func _ready() -> void:
	var n: int = 0
	var hold: float = 8.0
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--n="):
			n = int(a.trim_prefix("--n="))
		if a.begins_with("--hold="):
			hold = float(a.trim_prefix("--hold="))
	TitleScreen.stay = true
	GameIcon.now = n
	GameIcon.flipped = GameIcon.won()
	GameIcon._apply()
	var t: TitleScreen = load(TitleScreen.SELF).instantiate()
	add_child(t)
	print("[icon_try] ", GameIcon.key(), " 贴纸 ", t._chips.size())
	await get_tree().create_timer(hold).timeout
	get_tree().quit()
