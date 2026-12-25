class_name NewsDirector
extends Node

# 新闻大屏与重大新闻播报导演（M4-2）：
# - 共享 1 个航拍 SubViewport（320x180，15Hz 节流）跟踪玩家上方实况画面
# - 共享 1 个演播室合成 SubViewport（640x360，15Hz 节流）：左航拍 + LIVE红点、右2D播报员张嘴、底滚动字幕条
# - 内置 35+ 条动态事件与荒诞日常字幕模板，按真实本局数据动态填充
# - 累计损失跨越 10万 / 100万 / 1000万 里程碑时，所有大屏切红 5 秒并触发 HUD 顶部 3 秒“重大新闻”横幅

signal breaking_news_triggered(headline: String, milestone: int)

const AERIAL_SIZE := Vector2i(320, 180)
const STUDIO_SIZE := Vector2i(640, 360)


class NewsStudioCanvas extends Node2D:
	var aerial_tex: Texture2D = null
	var ui_font: Font = null
	var headline_text: String = "城市新闻 24H：今日街区一切正常，暂无拆迁报告……"
	var ticker_x: float = 640.0
	var elapsed_t: float = 0.0
	var breaking_active: bool = false
	var breaking_title: String = "重大新闻"
	var loss_text: String = "损失 ¥0"
	var district_text: String = "中心商业街"
	var wanted_level: int = 1

	func _draw() -> void:
		var w: float = float(STUDIO_SIZE.x)
		var h: float = float(STUDIO_SIZE.y)

		# 1. 演播室底色
		var bg_col: Color = Palette.NEWS_BREAKING_RED.darkened(0.62) if breaking_active else Palette.NEWS_BG
		draw_rect(Rect2(0.0, 0.0, w, h), bg_col, true)

		# 2. 左侧航拍实时画面区域（约占 66% 宽）
		var feed_rect := Rect2(10.0, 12.0, 412.0, 262.0)
		draw_rect(feed_rect, Palette.NEWS_SIGNAL_LOST_BG, true)
		if aerial_tex != null:
			draw_texture_rect(aerial_tex, feed_rect, false)

		# 航拍边框（重大新闻时闪烁红框）
		var border_col: Color = Palette.NEWS_LIVE_RED if (breaking_active and fmod(elapsed_t, 0.4) < 0.25) else Palette.NEWS_TICKER_ACCENT
		draw_rect(feed_rect, border_col, false, 4.0 if breaking_active else 2.5)

		# 左上角 LIVE 红点与街区角标
		var live_pill := Rect2(20.0, 22.0, 96.0, 28.0)
		draw_rect(live_pill, Color(0.06, 0.06, 0.09, 0.85), true)
		var dot_alpha: float = 1.0 if fmod(elapsed_t, 0.85) < 0.55 else 0.28
		draw_circle(Vector2(34.0, 36.0), 6.5, Color(Palette.NEWS_LIVE_RED.r, Palette.NEWS_LIVE_RED.g, Palette.NEWS_LIVE_RED.b, dot_alpha))
		if ui_font != null:
			draw_string(ui_font, Vector2(47.0, 42.0), "LIVE", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18, Palette.UI_TEXT)
			# 右上角通缉与街区
			var loc_pill := Rect2(258.0, 22.0, 154.0, 28.0)
			draw_rect(loc_pill, Color(0.06, 0.06, 0.09, 0.78), true)
			draw_string(ui_font, Vector2(266.0, 42.0), "%s Lv.%d" % [district_text, wanted_level], HORIZONTAL_ALIGNMENT_LEFT, 144.0, 15, Palette.COIN)
			# 航拍左下角实时损失数字
			var loss_pill := Rect2(20.0, 236.0, 220.0, 30.0)
			draw_rect(loss_pill, Color(0.06, 0.06, 0.09, 0.82), true)
			draw_string(ui_font, Vector2(28.0, 257.0), loss_text, HORIZONTAL_ALIGNMENT_LEFT, 208.0, 17, Palette.COIN)

		# 重大新闻红色顶部盖章条
		if breaking_active and ui_font != null:
			var flash_red: Color = Palette.NEWS_BREAKING_RED if fmod(elapsed_t, 0.5) < 0.30 else Palette.NEWS_LIVE_RED
			draw_rect(Rect2(10.0, 12.0, 412.0, 38.0), flash_red, true)
			draw_string(ui_font, Vector2(24.0, 38.0), "★ %s · BREAKING NEWS ★" % breaking_title, HORIZONTAL_ALIGNMENT_LEFT, 390.0, 20, Palette.UI_TEXT)

		# 3. 右侧 2D 纸片人新闻播报员演播室
		var studio_rect := Rect2(432.0, 12.0, 198.0, 262.0)
		var studio_bg: Color = Color(0.32, 0.07, 0.09, 1.0) if breaking_active else Color(0.11, 0.16, 0.28, 1.0)
		draw_rect(studio_rect, studio_bg, true)
		# 演播室斜装饰条
		for si: int in range(3):
			var sy: float = 52.0 + float(si) * 28.0
			draw_line(Vector2(436.0, sy), Vector2(626.0, sy - 14.0), Color(1.0, 1.0, 1.0, 0.08), 5.0)
		draw_rect(studio_rect, border_col, false, 2.5)

		# 演播室右上台标
		var ch_rect := Rect2(440.0, 20.0, 182.0, 26.0)
		draw_rect(ch_rect, Palette.NEWS_BREAKING_RED if breaking_active else Palette.NEWS_TICKER_ACCENT, true)
		if ui_font != null:
			var ch_text: String = "重大新闻直播" if breaking_active else "城市新闻 24H"
			draw_string(ui_font, Vector2(450.0, 39.0), ch_text, HORIZONTAL_ALIGNMENT_LEFT, 168.0, 16, Palette.UI_TEXT)

		_draw_anchor(Vector2(531.0, 224.0))

		# 4. 底部滚动新闻字幕条
		var bar_rect := Rect2(0.0, 286.0, w, h - 286.0)
		var bar_bg: Color = Palette.NEWS_BREAKING_RED if breaking_active else Palette.NEWS_TICKER_BG
		draw_rect(bar_rect, bar_bg, true)
		draw_rect(Rect2(0.0, 286.0, w, 5.0), Palette.COIN if breaking_active else Palette.NEWS_TICKER_ACCENT, true)

		# 左侧固定“快讯/重大”标签块
		var tag_rect := Rect2(0.0, 291.0, 118.0, h - 291.0)
		draw_rect(tag_rect, Palette.STAMP_RED if breaking_active else Palette.NEWS_LIVE_RED, true)
		if ui_font != null:
			draw_string(ui_font, Vector2(14.0, 333.0), "重大新闻" if breaking_active else "突发快讯", HORIZONTAL_ALIGNMENT_LEFT, 98.0, 22, Palette.UI_TEXT)
			# 右侧平滑滚动字幕
			draw_string(ui_font, Vector2(ticker_x, 334.0), headline_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 24, Palette.UI_TEXT)
			# 再盖一层左侧标签遮挡滚到左边的字幕溢出
			draw_rect(tag_rect, Palette.STAMP_RED if breaking_active else Palette.NEWS_LIVE_RED, true)
			draw_string(ui_font, Vector2(14.0, 333.0), "重大新闻" if breaking_active else "突发快讯", HORIZONTAL_ALIGNMENT_LEFT, 98.0, 22, Palette.UI_TEXT)

	func _draw_anchor(base_pos: Vector2) -> void:
		var ow: float = 3.0
		var bob: float = sin(elapsed_t * 6.5) * 2.2
		var p := Vector2(base_pos.x, base_pos.y + bob)

		# 西装身体
		var body := Rect2(p.x - 42.0, p.y - 78.0, 84.0, 72.0)
		draw_rect(body, Palette.NEWS_ANCHOR_SUIT, true)
		draw_rect(body, Palette.OUTLINE, false, ow)
		# 白衬衫领口 + 红领带
		draw_polygon(
			PackedVector2Array([Vector2(p.x - 14.0, p.y - 78.0), Vector2(p.x + 14.0, p.y - 78.0), Vector2(p.x, p.y - 44.0)]),
			PackedColorArray([Palette.UI_TEXT, Palette.UI_TEXT, Palette.UI_TEXT])
		)
		draw_polygon(
			PackedVector2Array([Vector2(p.x - 5.0, p.y - 74.0), Vector2(p.x + 5.0, p.y - 74.0), Vector2(p.x + 7.0, p.y - 46.0), Vector2(p.x, p.y - 36.0), Vector2(p.x - 7.0, p.y - 46.0)]),
			PackedColorArray([Palette.NEWS_ANCHOR_TIE, Palette.NEWS_ANCHOR_TIE, Palette.NEWS_ANCHOR_TIE, Palette.NEWS_ANCHOR_TIE, Palette.NEWS_ANCHOR_TIE])
		)

		# 头部
		var head_c := Vector2(p.x, p.y - 114.0)
		draw_circle(head_c, 34.0, Palette.SKIN)
		draw_arc(head_c, 34.0, 0.0, TAU, 24, Palette.OUTLINE, ow)
		# 播报员发型
		draw_polygon(
			PackedVector2Array([
				head_c + Vector2(-33.0, -8.0),
				head_c + Vector2(-26.0, -33.0),
				head_c + Vector2(6.0, -38.0),
				head_c + Vector2(32.0, -24.0),
				head_c + Vector2(33.0, -6.0),
				head_c + Vector2(12.0, -18.0),
				head_c + Vector2(-14.0, -16.0),
			]),
			PackedColorArray([
				Palette.OUTLINE, Palette.OUTLINE, Palette.OUTLINE, Palette.OUTLINE,
				Palette.OUTLINE, Palette.OUTLINE, Palette.OUTLINE,
			])
		)
		# 眼镜与双眼（重大新闻时瞪大眼）
		var eye_r: float = 5.2 if breaking_active else 3.6
		draw_circle(head_c + Vector2(-12.0, -2.0), eye_r, Palette.OUTLINE)
		draw_circle(head_c + Vector2(12.0, -2.0), eye_r, Palette.OUTLINE)
		draw_rect(Rect2(head_c.x - 22.0, head_c.y - 10.0, 20.0, 14.0), Palette.OUTLINE, false, 2.0)
		draw_rect(Rect2(head_c.x + 2.0, head_c.y - 10.0, 20.0, 14.0), Palette.OUTLINE, false, 2.0)
		draw_line(head_c + Vector2(-2.0, -3.0), head_c + Vector2(2.0, -3.0), Palette.OUTLINE, 2.0)

		# 张嘴播报动画（按正弦波一张一合）
		var talk_wave: float = absf(sin(elapsed_t * (14.0 if breaking_active else 9.5)))
		var mouth_h: float = lerpf(4.0, 15.0 if breaking_active else 11.5, talk_wave)
		var mouth_w: float = 16.0 if breaking_active else 14.0
		var mouth_rect := Rect2(head_c.x - mouth_w * 0.5, head_c.y + 11.0, mouth_w, mouth_h)
		draw_rect(mouth_rect, Palette.STAMP_RED.darkened(0.35), true)
		draw_rect(mouth_rect, Palette.OUTLINE, false, 2.0)

		# 播报台 + 手稿纸 + 话筒
		var desk_rect := Rect2(438.0, 214.0, 186.0, 56.0)
		draw_rect(desk_rect, Palette.NEWS_DESK, true)
		draw_rect(desk_rect, Palette.OUTLINE, false, ow)
		draw_rect(Rect2(448.0, 222.0, 166.0, 6.0), Palette.NEWS_BREAKING_RED if breaking_active else Palette.NEWS_TICKER_ACCENT, true)
		# 手稿
		var paper_x: float = p.x + 24.0 + sin(elapsed_t * 5.0) * 3.0
		draw_rect(Rect2(paper_x, 200.0, 26.0, 18.0), Palette.UI_TEXT, true)
		draw_rect(Rect2(paper_x, 200.0, 26.0, 18.0), Palette.OUTLINE, false, 2.0)
		# 桌面麦克风
		draw_line(Vector2(p.x - 32.0, 214.0), Vector2(p.x - 20.0, 192.0), Palette.OUTLINE, 3.5)
		draw_circle(Vector2(p.x - 19.0, 190.0), 5.5, Palette.METAL_DARK)


var _player: Node3D = null
var _aerial_vp: SubViewport = null
var _aerial_snapped: bool = false # 航拍画面只拍一张静态图（用户要求：不实时播报，做个样子）
var _aerial_cam: Camera3D = null
var _studio_vp: SubViewport = null
var _studio_canvas: NewsStudioCanvas = null

var _refresh_accum: float = 0.0
var _elapsed: float = 0.0
var _reporter_headline_cd: float = 0.0
var _breaking_timer: float = 0.0
var _triggered_milestones: Dictionary = {}
var _car_headline_pushed: bool = false
var _heli_crash_count: int = 0
var _tank_destroy_count: int = 0

var _event_queue: Array[String] = []
var _idle_index: int = 0
var _active_headline: String = ""
var _ticker_x: float = 640.0
var _ticker_speed: float = 115.0

# 18 条荒诞日常字幕模板（与下方 18+ 条事件字幕合计 36+ 条，远超 30 条需求）
const _IDLE_TEMPLATES: Array[String] = [
	"突发快讯：{街区}一名少女持{武器}沿街狂砸，财产损失已攀升至{损失}！",
	"市民热线被打爆：街坊纷纷请求拆迁猛男顺路帮忙把自家违建拆了。",
	"今日天气预报：晴转多云，{街区}局部地区持续降下大块砖头与混凝土雨。",
	"资本市场异动：本地地产股全线跌停，但水泥、红砖与脚手架板块集体涨停！",
	"保险公司紧急发布免责声明：因{武器}或炸弹导致的楼塌概不理赔！",
	"物业群最新通知：本周停水停电计划取消——因为配电房刚被砸没了。",
	"心理专家呼吁：近期多位保安听见球棒破风声就条件反射抱头蹲下，亟需关怀。",
	"施工队队长接受采访：干完这单就退休，前提是拆楼那位大哥别顺手打我们。",
	"财经频道快评：{街区}今日累计损失达{损失}，已突破本市全年维修预算！",
	"路边车主含泪控诉：我就进去买瓶水，出来车连车库一块儿没了！",
	"专家连线：承重柱一旦全碎，大楼真的会塌——感谢现场人士亲自验证物理课本。",
	"广告时间：钢筋混凝土加固服务火热预约中，再也不用怕普通球棒轻轻一敲！",
	"街区保安部紧急招新：月薪翻倍，只要求在楼塌前跑得比屋顶快。",
	"街头民调显示：92% 的路人认为当前通缉 Lv.{等级} 仍然拦不住这位拆迁狂人。",
	"建筑系教授激动落泪：活了六十年，头一回在市中心直播看到标准爆破式倒塌！",
	"本地建材市场公告：红砖断货，全城紧急调拨高标号灰色混凝土驰援{街区}。",
	"交通广播提示：请绕行{街区}主干道，路面散落大量家具碎块与可疑瓦砾堆。",
	"本台记者发回报道：目前现场烟尘弥漫，但收视率创下开台以来历史新高！",
]


func setup(player: Node3D) -> void:
	_player = player
	_triggered_milestones.clear()
	_event_queue.clear()
	_car_headline_pushed = false
	_heli_crash_count = 0
	_tank_destroy_count = 0
	_breaking_timer = 0.0
	_idle_index = randi() % _IDLE_TEMPLATES.size()

	_build_viewports()
	_advance_headline()

	if not RunState.cash_changed.is_connected(_on_cash_changed):
		RunState.cash_changed.connect(_on_cash_changed)
	if not RunState.car_destroyed_event.is_connected(_on_car_destroyed):
		RunState.car_destroyed_event.connect(_on_car_destroyed)
	if not RunState.safe_cracked_event.is_connected(_on_safe_cracked):
		RunState.safe_cracked_event.connect(_on_safe_cracked)
	if not Investigation.wanted_level_up.is_connected(_on_wanted_level_up):
		Investigation.wanted_level_up.connect(_on_wanted_level_up)


func _exit_tree() -> void:
	if RunState.cash_changed.is_connected(_on_cash_changed):
		RunState.cash_changed.disconnect(_on_cash_changed)
	if RunState.car_destroyed_event.is_connected(_on_car_destroyed):
		RunState.car_destroyed_event.disconnect(_on_car_destroyed)
	if RunState.safe_cracked_event.is_connected(_on_safe_cracked):
		RunState.safe_cracked_event.disconnect(_on_safe_cracked)
	if Investigation.wanted_level_up.is_connected(_on_wanted_level_up):
		Investigation.wanted_level_up.disconnect(_on_wanted_level_up)


func _build_viewports() -> void:
	if _aerial_vp != null:
		return

	# 1. 共享航拍 3D SubViewport（复用主场景 World3D，15Hz 刷新省性能）
	_aerial_vp = SubViewport.new()
	_aerial_vp.name = "NewsAerialViewport"
	_aerial_vp.size = AERIAL_SIZE
	_aerial_vp.own_world_3d = false
	_aerial_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_aerial_vp.msaa_3d = Viewport.MSAA_DISABLED
	_aerial_vp.scaling_3d_scale = 0.8
	add_child(_aerial_vp)

	_aerial_cam = Camera3D.new()
	_aerial_cam.name = "NewsAerialCam"
	_aerial_cam.fov = 46.0
	_aerial_cam.near = 0.5
	_aerial_cam.far = 160.0
	_aerial_cam.current = true
	_aerial_vp.add_child(_aerial_cam)

	# 2. 共享 2D 演播室合成 SubViewport（640x360，15Hz 刷新）
	_studio_vp = SubViewport.new()
	_studio_vp.name = "NewsStudioViewport"
	_studio_vp.size = STUDIO_SIZE
	_studio_vp.disable_3d = true
	_studio_vp.transparent_bg = false
	_studio_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_studio_vp)

	_studio_canvas = NewsStudioCanvas.new()
	_studio_canvas.name = "NewsStudioCanvas"
	_studio_canvas.aerial_tex = _aerial_vp.get_texture()
	_studio_canvas.ui_font = FX.get_ui_font()
	_studio_vp.add_child(_studio_canvas)


func get_broadcast_texture() -> Texture2D:
	if _studio_vp != null:
		return _studio_vp.get_texture()
	return null


func is_breaking_active() -> bool:
	return _breaking_timer > 0.0


func get_current_headline() -> String:
	return _active_headline


func get_district_name(world_pos: Vector3) -> String:
	if absf(world_pos.x) <= 32.0 and absf(world_pos.z) <= 24.0:
		return "中心商业街"
	if world_pos.z < -24.0:
		return "城北住宅区" if world_pos.x < 0.0 else "城东商住带"
	if world_pos.z > 24.0:
		return "城南工业园" if world_pos.x < 0.0 else "南门汽修区"
	return "城西老街区" if world_pos.x < 0.0 else "城东广场"


func push_event_headline(text: String, high_priority: bool = false) -> void:
	if text.is_empty():
		return
	if high_priority:
		_active_headline = text
		_ticker_x = float(STUDIO_SIZE.x) - 120.0
	else:
		_event_queue.append(text)
		if _event_queue.size() > 16:
			_event_queue.pop_front()


func on_building_collapsed(info: Dictionary) -> void:
	var b_name: String = String(info.get("building_name", "目标建筑"))
	var n: int = maxi(1, int(info.get("collapse_count", 1)))
	var buried: int = int(info.get("buried_police", 0))
	var loss_str: String = RunState.format_money(int(info.get("loss_counted", 0)))
	var templates: Array[String] = [
		"重大现场：%s 第 %d 次轰然倒塌！单栋损失 %s，烟尘笼罩半个街区！" % [b_name, n, loss_str],
		"突发：%s 承重结构彻底失效，这是该楼本局第 %d 次被夷为平地！" % [b_name, n],
		"实况直击：一名少女仅凭%s就让 %s 第 %d 次倒塌，土木专家当场失语！" % [RunState.last_weapon_name, b_name, n],
	]
	var line: String = templates[randi() % templates.size()]
	if buried > 0:
		line = "惊险现场：%s 第 %d 次倒塌瞬间埋掉 %d 名执勤警员，损失达 %s！" % [b_name, n, buried, loss_str]
	push_event_headline(line, true)


func on_building_rebuilt(b_name: String, reinforce_level: int, guard_count: int) -> void:
	var templates: Array[String] = [
		"神速基建：%s 重建完工并升级加固 Lv.%d，%d 名专职守卫已进驻门口！" % [b_name, reinforce_level, guard_count],
		"工地捷报：%s 换装高标号混凝土墙体（加固 Lv.%d），施工队放话这回绝对敲不倒！" % [b_name, reinforce_level],
	]
	push_event_headline(templates[randi() % templates.size()], false)


func on_building_rebuild_paused(b_name: String) -> void:
	push_event_headline("工地惨案：%s 施工队惨遭全员击倒，工程被迫停工等待新班组进场！" % b_name, false)


func on_tank_destroyed() -> void:
	_tank_destroy_count += 1
	var templates: Array[String] = [
		"震撼全城：警方重型装甲车第 %d 次被拆成焦黑废铁，纳税人心在滴血！" % _tank_destroy_count,
		"突发：装甲车冲楼未果反遭炸飞炮塔，%s累计损失已达 %s！" % [_current_district(), RunState.format_money(RunState.get_total_loss())],
	]
	push_event_headline(templates[randi() % templates.size()], true)


func on_heli_crashed() -> void:
	_heli_crash_count += 1
	var templates: Array[String] = [
		"空中惨剧：警用直升机第 %d 次失控坠毁！飞行员含泪宣布改行开网约车！" % _heli_crash_count,
		"突发：第 %d 架警用直升机坠落%s，落地冲击波顺手带走半排外墙！" % [_heli_crash_count, _current_district()],
	]
	push_event_headline(templates[randi() % templates.size()], true)


func on_mech_drop_started() -> void:
	push_event_headline("全城紧急广播：重型单位空投中！警方王牌「警用机甲 · 铁壁」正由三架运输直升机吊运进场！", true)


func on_mech_defeated() -> void:
	push_event_headline("史诗级头条：警方最终防线已击溃！「警用机甲 · 铁壁」在%s化作漫天烟火！" % _current_district(), true)


func on_news_screen_broken() -> void:
	var templates: Array[String] = [
		"演播室震动：本台一块户外直播大屏刚被当场砸黑，台长表示这钱算谁的？",
		"信号告急：拆迁少女连新闻大屏都不放过！已有 %d 块街头大屏信号中断！" % RunState.news_screens_broken,
	]
	push_event_headline(templates[randi() % templates.size()], true)


func on_reporter_filming() -> void:
	if _reporter_headline_cd > 0.0:
		return
	_reporter_headline_cd = Tuning.REPORTER_HEADLINE_COOLDOWN
	var templates: Array[String] = [
		"独家贴脸直击：本台记者冒着碎砖头近距离跟拍红衣少女，全网通缉热度直线飙升！",
		"前线直播中：记者感叹这名少女的%s挥舞得极具节奏感，警方正循着镜头蜂拥而至！" % RunState.last_weapon_name,
		"爆款现场：我台跟拍摄像机成功锁定拆迁核心区，在线观众突破百万，通缉进度狂飙！",
	]
	push_event_headline(templates[randi() % templates.size()], false)


func on_reporter_knocked_out() -> void:
	var templates: Array[String] = [
		"直播事故：本台记者在%s被一棍放倒，摄像机滚出三米远仍在坚持拍天花板！" % _current_district(),
		"突发：跟拍记者当场挂彩，导播紧急切回演播室并要求公司报销新镜头！",
	]
	push_event_headline(templates[randi() % templates.size()], false)


func on_news_van_destroyed() -> void:
	var templates: Array[String] = [
		"台长当场昏厥：本台百万级卫星新闻采访车在%s被炸成漫天废铁，直播信号中断！" % _current_district(),
		"巨额赔付警告：卫星转播车化作火球！%s累计财产损失飙升至 %s！" % [_current_district(), RunState.format_money(RunState.get_total_loss())],
	]
	push_event_headline(templates[randi() % templates.size()], true)


func _on_car_destroyed(total_cars: int, is_police: bool) -> void:
	if is_police:
		push_event_headline("警局财政告急：又一辆出警警车在%s化作火球，累计毁车 %d 辆！" % [_current_district(), total_cars], false)
	elif total_cars >= 5 and (not _car_headline_pushed or total_cars % 5 == 0):
		_car_headline_pushed = true
		push_event_headline("突发：累计已有 %d 辆停放车辆遭殃！车险理赔中心宣布暂时停业！" % total_cars, true)


func _on_safe_cracked(_pos: Vector3) -> void:
	push_event_headline("豪宅惊魂：老板的保险柜被当场砸穿，%s累计损失飙升至 %s！" % [_current_district(), RunState.format_money(RunState.get_total_loss())], true)


func _on_wanted_level_up(new_level: int) -> void:
	var templates: Array[String] = [
		"通缉升级：%s拆迁嫌疑人升至通缉 Lv.%d，警署宣布全员取消休假！" % [_current_district(), new_level],
		"紧急广播：通缉等级已破 Lv.%d！请市民远离手持%s的红衣少女！" % [new_level, RunState.last_weapon_name],
	]
	push_event_headline(templates[randi() % templates.size()], new_level >= 5)


func _on_cash_changed(loss_val: int, _banked: int) -> void:
	if RunState.run_ended:
		return
	for m: int in Tuning.NEWS_MILESTONES:
		if loss_val >= m and not _triggered_milestones.has(m):
			_triggered_milestones[m] = true
			_trigger_breaking_milestone(m)


func _trigger_breaking_milestone(milestone: int) -> void:
	var m_label: String = RunState.format_money(milestone)
	var dist: String = _current_district()
	var headline: String = ""
	if milestone >= 10000000:
		headline = "史诗级灾害！%s财产损失突破 %s，市长连夜启动紧急重建法案！" % [dist, m_label]
	elif milestone >= 1000000:
		headline = "特大新闻！%s累计损失突破 %s，保险业宣布全城暂停营业！" % [dist, m_label]
	else:
		headline = "重大新闻！%s一名持%s少女造成损失突破 %s！" % [dist, RunState.last_weapon_name, m_label]

	_breaking_timer = Tuning.NEWS_BREAKING_DURATION
	push_event_headline(headline, true)
	SFX.play("breaking_news", 1.5)
	breaking_news_triggered.emit(headline, milestone)


func _process(delta: float) -> void:
	_elapsed += delta
	if _reporter_headline_cd > 0.0:
		_reporter_headline_cd = maxf(0.0, _reporter_headline_cd - delta)
	if _breaking_timer > 0.0:
		_breaking_timer = maxf(0.0, _breaking_timer - delta)

	# 滚动字幕位置更新
	_ticker_x -= _ticker_speed * delta
	var est_width: float = maxf(320.0, float(_active_headline.length()) * 23.0)
	if _ticker_x < 120.0 - est_width:
		_advance_headline()

	# 按 15Hz 刷新航拍 SubViewport 与演播室合成 SubViewport
	_refresh_accum += delta
	var interval: float = 1.0 / maxf(Tuning.NEWS_SCREEN_REFRESH_HZ, 1.0)
	if _refresh_accum < interval:
		return
	_refresh_accum = fmod(_refresh_accum, interval)

	if _studio_canvas != null:
		_studio_canvas.elapsed_t = _elapsed
		_studio_canvas.breaking_active = _breaking_timer > 0.0
		_studio_canvas.headline_text = _active_headline
		_studio_canvas.ticker_x = _ticker_x
		_studio_canvas.loss_text = "造成损失 %s" % RunState.format_money(RunState.get_total_loss())
		_studio_canvas.district_text = _current_district()
		_studio_canvas.wanted_level = Investigation.wanted_level
		_studio_canvas.queue_redraw()
	# 航拍画面不再实时渲染整个 3D 场景：开局拍一张静态图之后一直复用
	if _aerial_vp != null and not _aerial_snapped and is_instance_valid(_player):
		_update_aerial_camera()
		_aerial_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		_aerial_snapped = true
	if _studio_vp != null:
		_studio_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _update_aerial_camera() -> void:
	if not is_instance_valid(_aerial_cam) or not _aerial_cam.is_inside_tree():
		return
	var target: Vector3 = _player.global_position if is_instance_valid(_player) else Vector3.ZERO
	var cam_pos := Vector3(target.x + sin(_elapsed * 0.45) * 1.4, target.y + 15.5, target.z + 9.2)
	_aerial_cam.global_position = cam_pos
	var look_pt := Vector3(target.x, target.y + 0.8, target.z)
	if cam_pos.distance_squared_to(look_pt) > 0.05:
		_aerial_cam.look_at(look_pt, Vector3.UP)


func _advance_headline() -> void:
	if not _event_queue.is_empty():
		_active_headline = String(_event_queue.pop_front())
	else:
		var tmpl: String = _IDLE_TEMPLATES[_idle_index % _IDLE_TEMPLATES.size()]
		_idle_index += 1
		_active_headline = _fill_template(tmpl)
	_ticker_x = float(STUDIO_SIZE.x) + 12.0


func _fill_template(tmpl: String) -> String:
	var s: String = tmpl
	s = s.replace("{街区}", _current_district())
	s = s.replace("{损失}", RunState.format_money(RunState.get_total_loss()))
	s = s.replace("{武器}", RunState.last_weapon_name)
	s = s.replace("{等级}", str(Investigation.wanted_level))
	return s


func _current_district() -> String:
	if is_instance_valid(_player):
		return get_district_name(_player.global_position)
	return "中心商业街"
