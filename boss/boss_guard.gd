class_name BossGuard
extends RefCounted
## 防秒杀：Boss 身上有一只「能吃多少伤害」的桶，按目标时长匀速回满，攒着的那份随便爆发；
## 桶空了，多出来的伤害只算一小半。正常打根本碰不到，只拦住几下就没的情况。

static var trimmed: Dictionary = {} # 测试看的：每只 Boss 总共被削掉多少


static func trim(boss: Node, amount: int, max_hp: int) -> int:
	if not StageRun.active or amount <= 0 or max_hp <= 0:
		return amount
	var now: float = float(Engine.get_physics_frames()) / float(Engine.physics_ticks_per_second)
	var rate: float = float(max_hp) / (Tuning.BOSS_MIN_SEC * clampf(StageRun.hp_rule(), 0.4, 1.0)) # 自定义把血调低了，防秒杀也跟着放宽
	var cap: float = rate * Tuning.BOSS_BURST_SEC
	var left: float = float(boss.get_meta(&"guard_left", cap))
	left = minf(cap, left + (now - float(boss.get_meta(&"guard_t", now))) * rate)
	var out: float = float(amount)
	if out > left:
		out = maxf(left, 0.0) + (out - maxf(left, 0.0)) * Tuning.BOSS_OVER_KEEP
	boss.set_meta(&"guard_left", left - minf(out, maxf(left, 0.0)))
	boss.set_meta(&"guard_t", now)
	var real: int = maxi(1, roundi(out))
	trimmed[boss.name] = int(trimmed.get(boss.name, 0)) + amount - real
	return real
