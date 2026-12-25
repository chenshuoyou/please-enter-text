extends Node
## 独立设置文件，避免覆盖存款/补考存档。自动演示使用内存覆盖。
const PATH = "user://birthday.cfg"
var storage_path := PATH # 测试可指向项目临时目录，正常始终使用 user://。
const NEW_YEARS = preload("res://config/spring_festival.gd")
var answered := false
var birthday: Dictionary = {}

func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		answered = bool(cfg.get_value("birthday", "answered", false))
		birthday = cfg.get_value("birthday", "date", {})

func valid_date(y: int, m: int, d: int) -> bool:
	if y < 1920 or y > 2050 or m < 1 or m > 12 or d < 1:
		return false
	var days := [31, 29 if y % 4 == 0 and (y % 100 != 0 or y % 400 == 0) else 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
	return d <= days[m - 1]

func save_birthday(y: int, m: int, d: int, skip := false) -> bool:
	if not skip and not valid_date(y, m, d):
		return false
	birthday = {} if skip else {"year": y, "month": m, "day": d}
	answered = true
	var cfg := ConfigFile.new()
	cfg.set_value("birthday", "answered", true)
	cfg.set_value("birthday", "date", birthday)
	return cfg.save(storage_path) == OK

func is_today() -> bool:
	var today := Time.get_date_dict_from_system()
	return not birthday.is_empty() and birthday.month == today.month and birthday.day == today.day

func zodiac() -> int:
	if birthday.is_empty():
		return randi_range(0, 11)
	var y: int = birthday.year
	if int(birthday.month) * 100 + int(birthday.day) < NEW_YEARS.DATES[y - 1920]:
		y -= 1
	return posmod(y - 2020, 12)
