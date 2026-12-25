extends Node
## 模式规则自检
var _bad: int = 0

func _ready() -> void:
	StageRun.set_mode("story")
	StageRun.start("real", 4)
	_ok("闯关五幅，第五幅是最后", StageRun.total() == 5 and StageRun.is_last() and is_equal_approx(StageRun.hp_rule(), 1.0))
	_ok("闯关的倍率没变", is_equal_approx(StageRun.boss_damage_mult(), 1.72) and is_equal_approx(StageRun.final_mult(), 1.15) and StageRun.police_cap() == 16)
	StageRun.set_mode("custom", {"n": 1})
	StageRun.start("ink", 0)
	_ok("一幅的局第一幅就是最后", StageRun.is_last())
	StageRun.set_mode("custom", {"n": 3, "hp": 200, "hp_up": 10, "hurt": 50, "hurt_up": 20, "pace": 150, "heal": 50, "police": 200})
	StageRun.start("ink", 1)
	var ends: Array[Dictionary] = StageRun.make_offers()
	_ok("三幅的局，第二幅后面是压轴", ends.all(func(o: Dictionary) -> bool: return WorldDefs.LASTS.has(o["world"])))
	_ok("血量和每幅再涨", is_equal_approx(StageRun.hp_rule(), 2.2) and is_equal_approx(StageRun.hurt_rule(), 0.6) and StageRun.police_cap() == 20)
	var d: Dictionary = StageRun.capture()
	StageRun.set_mode("story")
	StageRun.restore(d, {}, {})
	_ok("存档带着模式", StageRun.mode == "custom" and StageRun.total() == 3 and int(StageRun.rules["hurt_up"]) == 20)
	StageRun.set_mode("custom", {"n": StageRun.ENDLESS_N})
	_ok("自定义不封顶", StageRun.total() == 0)
	StageRun.set_mode("endless")
	StageRun.start("real", 0)
	var seen_last: int = 0
	var few: int = 0
	for i: int in range(40):
		var o: Array[Dictionary] = StageRun.make_offers()
		few += 1 if o.size() < 2 else 0
		var pick: Dictionary = o.pick_random()
		if WorldDefs.LASTS.has(pick["world"]):
			seen_last += 1
			if (StageRun.index + 1) % 5 != 4: _bad += 1
		StageRun.advance(pick, {})
		if StageRun.is_last(): _bad += 1
	_ok("无尽走四十幅：每次都有得选，压轴八次", few == 0 and seen_last == 8 and StageRun.index == 40)
	_ok("越往后越难", StageRun.boss_damage_mult() > 5.0 and StageRun.police_cap() <= 24 and StageRun.heavy_kind() != "")
	StageRun.restore({"world": "ink", "index": 2, "cursed": false, "reward": "card", "visited": ["ink"], "bosses_beaten": [], "duel_dps": 0.0}, {}, {})
	_ok("旧存档没写模式，当闯关", StageRun.mode == "story" and StageRun.index == 2)
	var p := ModePanel.new()
	TitleScreen.seen_file = "user://mode_check.cfg"
	add_child(p)
	p._set_tab(1)
	p.vals = StageRun.RULES.duplicate()
	p._step(0, 1)
	_ok("难度往右是困难", p._show_of(0) == "困难" and int(p.vals["hp"]) == 150)
	p._step(2, 1)
	_ok("动一项变成自己调", p._show_of(0) == "自己调")
	print("[模式自检] 结束，失败 %d 项" % _bad)
	get_tree().quit()


func _ok(n: String, y: bool) -> void:
	print("[模式自检] %s %s" % ["通过" if y else "失败", n])
	_bad += 0 if y else 1
