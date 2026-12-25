class_name UpgradeTreeView
extends VBoxContainer

# 暂停菜单「状态」页的升级树：每把武器、每个招式、冲刺各一行
# 圆点 = 普通等级；上下两块牌 = 二选一岔路（金色 = 选了，暗色 = 放弃了，描边 = 还没到）

signal node_hovered(title: String, sub: String, desc: String)

const HINT: String = "金色是已经选的路，并排的几块只能选一块，选了就不能换。"


func refresh(build: BuildState) -> void:
	for ch: Node in get_children():
		remove_child(ch)
		ch.queue_free()
	add_theme_constant_override(&"separation", 6)
	if build == null:
		return
	for i: int in range(2):
		var sid: String = build.get_skill_in_slot(i)
		if not sid.is_empty():
			_add_row(build_skill_row(build, sid))
	_add_row(build_dodge_row(build))
	for w: Dictionary in build.get_weapons():
		_add_row(build_weapon_row(w))


func _add_row(data: Dictionary) -> void:
	var row := TreeRow.new()
	row.data = data
	row.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	row.hovered.connect(func(n: Dictionary) -> void: node_hovered.emit(n["title"], n["sub"], n["desc"]))
	add_child(row)


# 一行 = {name, sub, weapon_id, steps: [[node], [node, node], ...]}；node = {text, state, title, sub, desc}
# state: 2 已拿到，1 还没到，0 岔路里被放弃的
static func build_skill_row(build: BuildState, sid: String) -> Dictionary:
	var lv: int = build.get_skill_level(sid)
	var br: String = build.get_skill_branch(sid)
	var d: Dictionary = SkillDefs.get_def(sid)
	var short_name: String = SkillDefs.get_short_name(sid)
	var steps: Array = [[_node("1", 2, String(d["name"]), "%s Lv.1" % short_name, String(d.get("desc", "")))]]
	for next_lv: int in range(2, Tuning.UPT_SKILL_MAX_LEVEL + 1):
		var step: Array = []
		for card: Dictionary in SkillDefs.build_upgrade_options(sid, next_lv - 1):
			var b: String = String(card["skill_branch"])
			var state: int = 1
			if lv >= next_lv:
				state = 2 if b.is_empty() or b == br else 0
			step.append(_node(str(next_lv) if b.is_empty() else SkillDefs.get_branch_name(sid, b), state, String(card["name"]), String(card["subtitle"]), String(card["desc"])))
		steps.append(step)
	return {"name": short_name, "sub": "招式 Lv.%d" % lv, "weapon_id": "", "skill_id": sid, "steps": steps}


static func build_dodge_row(build: BuildState) -> Dictionary:
	var style: String = build.get_dash_style()
	var lv: int = build.get_dodge_node_count()
	var pick: Array = []
	for bid: String in DodgeTreeDefs.ALL_BRANCHES:
		var d: Dictionary = DodgeTreeDefs.get_def(bid + "_1")
		pick.append(_node(DodgeTreeDefs.get_branch_name(bid), 1 if style.is_empty() else (2 if bid == style else 0), String(d["name"]), "冲法 · 四选一", String(d["desc"])))
	var steps: Array = [pick]
	for tier: int in [2, 3]:
		var d2: Dictionary = DodgeTreeDefs.get_def("%s_%d" % [style, tier])
		if d2.is_empty():
			steps.append([_node(str(tier), 1, "冲法 Lv.%d" % tier, "先选一种冲法", "第二次升级时四种里选一种，选定了就不能换。")])
		else:
			steps.append([_node(str(tier), 2 if lv >= tier else 1, String(d2["name"]), "%s Lv.%d" % [DodgeTreeDefs.get_branch_name(style), tier], String(d2["desc"]))])
	var moves: Array = []
	for m: Array in DodgeTreeDefs.DASH_MOVES:
		var have: bool = false
		for w: Dictionary in build.get_weapons():
			var ham: bool = String(w["id"]) == "sledgehammer"
			have = have or (ham if String(m[0]) == "hammer" else (WeaponDefs.get_type(String(w["id"])) == String(m[0]) and not ham))
		moves.append(_node(String(m[1]), 2 if have else 1, "冲刺招 · %s" % m[1], "拿到对应的武器就会", String(m[2])))
	steps.append(moves)
	return {"name": "冲刺" if style.is_empty() else DodgeTreeDefs.get_branch_name(style), "sub": "冲法 Lv.%d" % lv, "weapon_id": "", "branch": style, "steps": steps}


static func build_weapon_row(w: Dictionary) -> Dictionary:
	var wid: String = String(w["id"])
	var lv: int = int(w["level"])
	var evolved: bool = bool(w.get("evolved", false))
	var mods: Array = w.get("mods", []) as Array
	var wname: String = WeaponDefs.get_weapon_name(wid)
	var steps: Array = [[_node("1", 2, wname, "Lv.1", String(WeaponDefs.get_def(wid).get("desc", "")))]]
	for next_lv: int in range(2, Tuning.WEAPON_MAX_LEVEL + 1):
		var stat: String = WeaponDefs.get_upgrade_desc(wid, next_lv)
		var fork: Array = WeaponModDefs.get_fork(wid, next_lv)
		var step: Array = []
		if fork.size() > 0 and not WeaponModDefs.form_weapon(String(fork[0])).is_empty():
			# 换家伙：没选过就列出能换什么，选过就亮选中的那把
			var names: Array[String] = []
			for f: String in fork:
				names.append(WeaponModDefs.get_mod_name(f))
			var done: bool = lv >= next_lv
			steps.append([
				_node(wname if done else "换家伙", 2 if done else 1, wname if done else "换家伙", "Lv.%d 选一把" % next_lv, "%s\n这一类能换：%s" % [stat if done else "同一格里换一把打法不同的。", "、".join(names)]),
				_node("共 %d 种" % fork.size(), 0 if done else 1, "换家伙", "Lv.%d 选一把" % next_lv, "、".join(names)),
			])
			continue
		for mod: String in fork:
			var state: int = 1
			if lv >= next_lv:
				state = 2 if mods.has(mod) else 0
			step.append(_node(WeaponModDefs.get_mod_name(mod), state, "%s·%s" % [wname, WeaponModDefs.get_mod_name(mod)], "Lv.%d 二选一" % next_lv, "%s\n%s" % [WeaponModDefs.get_mod_desc(mod), stat]))
		if step.is_empty():
			step.append(_node(str(next_lv), 2 if lv >= next_lv else 1, wname, "Lv.%d" % next_lv, stat))
		steps.append(step)
	steps.append([_node("★", 2 if evolved else 1, WeaponDefs.get_display_name(wid, true), "进化", WeaponDefs.get_evolve_requirement_text(wid))])
	return {"name": WeaponDefs.get_display_name(wid, evolved), "sub": "武器 Lv.%d" % lv, "weapon_id": wid, "evolved": evolved, "steps": steps}


static func _node(text: String, state: int, title: String, sub: String, desc: String) -> Dictionary:
	return {"text": text, "state": state, "title": title, "sub": sub, "desc": desc}


class TreeRow extends Control:
	signal hovered(node: Dictionary)

	const LABEL_W: float = 128.0
	const ROW_H: float = 74.0
	const CHIP_H: float = 27.0

	var data: Dictionary = {}
	var hits: Array = [] # [Rect2, node]
	var _hot: int = -1

	func _init() -> void:
		custom_minimum_size = Vector2(0.0, ROW_H)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_PASS
		resized.connect(layout)
		mouse_exited.connect(func() -> void:
			_hot = -1
			queue_redraw())

	func _ready() -> void:
		layout()

	func _units(st: Array) -> float:
		return 1.0 if st.size() == 1 else (2.4 if st.size() == 2 else 3.5)

	func layout() -> void:
		hits.clear()
		var steps: Array = data.get("steps", []) as Array
		if steps.is_empty():
			return
		# 岔路要写字，占的宽度是圆点的 2.4 倍；三四块的排成两列
		var units: float = 0.0
		for st: Array in steps:
			units += _units(st)
		var unit_w: float = maxf(size.x - LABEL_W - 8.0, 60.0) / units
		var x: float = LABEL_W
		for st: Array in steps:
			var w: float = unit_w * _units(st)
			if st.size() > 1:
				var cols: int = ceili(float(st.size()) / 2.0)
				var cw: float = w / float(cols)
				for k: int in range(st.size()):
					hits.append([Rect2(x + cw * float(k / 2) + 4.0, ROW_H * 0.5 + (-CHIP_H - 3.0 if k % 2 == 0 else 3.0), cw - 8.0, CHIP_H), st[k]])
			else:
				var r: float = minf(15.0, w * 0.5 - 2.0)
				hits.append([Rect2(x + w * 0.5 - r, ROW_H * 0.5 - r, r * 2.0, r * 2.0), st[0]])
			x += w
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if not (event is InputEventMouse):
			return
		for i: int in range(hits.size()):
			if (hits[i][0] as Rect2).grow(3.0).has_point((event as InputEventMouse).position):
				if i != _hot:
					_hot = i
					hovered.emit(hits[i][1])
					queue_redraw()
				return

	func _draw() -> void:
		var font: Font = P5Theme.heavy_font()
		var gold: Color = Palette.WEAPON_EVOLVED_GOLD
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.13, 0.09, 0.11, 0.9))
		draw_rect(Rect2(0.0, 0.0, 4.0, size.y), P5Theme.RED if String(data["weapon_id"]).is_empty() else P5Theme.CREAM)
		if not String(data["weapon_id"]).is_empty():
			WeaponDefs.draw_weapon_icon(self, String(data["weapon_id"]), Rect2(LABEL_W - 42.0, 6.0, 30.0, 30.0), bool(data.get("evolved", false)))
		var ic: Texture2D = SkillDefs.get_icon(String(data.get("skill_id", "")))
		if ic != null:
			draw_texture_rect(ic, Rect2(LABEL_W - 44.0, 4.0, 34.0, 34.0), false)
			draw_rect(Rect2(LABEL_W - 44.0, 4.0, 34.0, 34.0), P5Theme.BLACK, false, 2.0)
		DodgeTreeDefs.draw_branch_icon(self, String(data.get("branch", "")), Rect2(LABEL_W - 48.0, 3.0, 38.0, 36.0))
		var name_w: float = LABEL_W - 56.0 if ic != null or not String(data["weapon_id"]).is_empty() or data.has("branch") else LABEL_W - 16.0
		var name_fs: int = 17
		while name_fs > 11 and font.get_string_size(String(data["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, name_fs).x > name_w:
			name_fs -= 1
		draw_string(font, Vector2(12.0, 31.0), String(data["name"]), HORIZONTAL_ALIGNMENT_LEFT, name_w, name_fs, P5Theme.WHITE)
		draw_string(font, Vector2(12.0, 54.0), String(data["sub"]), HORIZONTAL_ALIGNMENT_LEFT, LABEL_W - 16.0, 13, P5Theme.CREAM)
		if hits.is_empty():
			return
		var first: Rect2 = hits[0][0]
		var last: Rect2 = hits[hits.size() - 1][0]
		draw_line(Vector2(first.get_center().x, size.y * 0.5), Vector2(last.get_center().x, size.y * 0.5), Color(0.45, 0.38, 0.36), 2.0)
		for i: int in range(hits.size()):
			var r: Rect2 = hits[i][0]
			var n: Dictionary = hits[i][1]
			var st: int = int(n["state"])
			var fill: Color = gold if st == 2 else (Color(0.20, 0.17, 0.18) if st == 1 else Color(0.11, 0.09, 0.10))
			var ink: Color = P5Theme.INK if st == 2 else (P5Theme.CREAM if st == 1 else Color(0.42, 0.38, 0.38))
			var edge: Color = P5Theme.WHITE if i == _hot else (gold if st == 2 else (P5Theme.CREAM if st == 1 else Color(0.26, 0.22, 0.23)))
			if r.size.x > r.size.y + 1.0:
				var pts: PackedVector2Array = P5Theme.slant(r, 6.0)
				draw_colored_polygon(pts, fill)
				pts.append(pts[0])
				draw_polyline(pts, edge, 2.0, true)
			else:
				draw_circle(r.get_center(), r.size.x * 0.5, fill)
				draw_arc(r.get_center(), r.size.x * 0.5, 0.0, TAU, 24, edge, 2.0, true)
			var fs: int = 14
			while fs > 9 and font.get_string_size(String(n["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > r.size.x - 6.0:
				fs -= 1
			draw_string(font, Vector2(r.position.x, r.get_center().y + fs * 0.38), String(n["text"]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, ink)
