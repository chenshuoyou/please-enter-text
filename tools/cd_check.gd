extends Node
## 冷却数字自检：不管从几秒开始数、帧率多少，冷却好了格子都得归零
func _ready() -> void:
	var hud: GDScript = load("res://ui/hud.gd")
	var bad: int = 0
	var bad_w: int = 0
	for fps: int in [30, 60, 75, 144]:
		for n: int in range(40):
			var s: Control = hud.SkillSlotControl.new()
			var w: Control = hud.WeaponSlotControl.new()
			add_child(s)
			add_child(w)
			var top: float = 5.0 + n * 0.173
			var left: float = top
			while left > 0.0:
				left = maxf(0.0, left - 1.0 / fps)
				s.update_runtime(left, left / top, 1.0 / fps)
				w.update_runtime(left / top, false)
			bad += 1 if s.cd_remaining > 0.0 or s.cd_ratio > 0.0 else 0
			bad_w += 1 if w.cd_ratio > 0.0 else 0
			s.free()
			w.free()
	print("[冷却自检] 160 次里，招式格没归零 %d 次，武器格没归零 %d 次" % [bad, bad_w])
	get_tree().quit()
