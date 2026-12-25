extends Node

# 全局固定调色板（项目内所有颜色均来源于此）
const OUTLINE := Color("#2a2233")
const FLOOR_A := Color("#d9c7a7")
const FLOOR_B := Color("#cfbb98")
const WALL := Color("#6b5a7a")
const WALL_TOP := Color("#8a789a")
const SKIN := Color("#f2c9a0")
const SHIRT := Color("#e85d4a")
const PANTS := Color("#3d4a6b")
const BAT := Color("#c8a070")
const GLASS := Color("#9fd8e8")
const GLASS_HI := Color("#e8fbff")
const WOOD := Color("#b5733e")
const WOOD_DARK := Color("#7a4a28")
const METAL := Color("#a9b4c2")
const METAL_DARK := Color("#6c7684")
const CLOTH := Color("#4f8f6f")
const CLOTH_LIGHT := Color("#7cc29a")
const FLUFF := Color("#f5f0e6")
const TV_BODY := Color("#3a3a46")
const TV_SCREEN := Color("#4ad0ff")
const COIN := Color("#ffd23f")
const SPARK := Color("#fff1a8")
const SMOKE := Color("#8d8d99")
const UI_TEXT := Color("#fff8e7")
const SHADOW := Color(0.0, 0.0, 0.0, 0.25)

# 3D 场景与光影新增色
const LIGHT_WARM := Color("#ffe2b0") # 顶灯
const SUN := Color("#fff4d6") # 窗外阳光
const AMBIENT := Color("#4a4060") # 环境光
const WINDOW := Color("#cfe9ff") # 窗玻璃发光
const RUG := Color("#a8434f") # 地毯主体
const RUG_EDGE := Color("#e0b04a") # 地毯边缘
const FRAME := Color("#c9a14a") # 挂画画框
const PAINTING_A := Color("#3e6fb0") # 挂画色块 A
const PAINTING_B := Color("#f0c04a") # 挂画色块 B

# M2-1 多房间与新物件新增色
const TILE_A := Color("#cfd6dc") # 瓷砖浅格
const TILE_B := Color("#b6c0c9") # 瓷砖深格
const CARPET_WOOD_A := Color("#9a6d5a") # 卧室/书房地毯色木地板浅条
const CARPET_WOOD_B := Color("#875c4b") # 卧室/书房地毯色木地板深条
const OUTDOOR_A := Color("#2c3832") # 户外深色草地/石板主色
const OUTDOOR_B := Color("#232d28") # 户外深色草地/石板暗色
const VOID_BG := Color("#08070c") # 户外地面之外的黑色背景
const SAFE_BODY := Color("#3d4450") # 保险柜深灰金属主体
const SAFE_TRIM := Color("#5c6575") # 保险柜门板与边框金属
const CAMERA_BODY := Color("#d8dce4") # 监控摄像头外壳
const CAMERA_LED := Color("#ff3b3b") # 监控摄像头红色指示灯
const FOOD_MEAT := Color("#c85a32") # 食物鸡腿肉色
const FOOD_BREAD := Color("#df9d4e") # 食物面包金黄色
const FOOD_BONE := Color("#f2ebd9") # 食物骨头/芝士浅色
const EXIT_GLOW := Color("#4ee38a") # 撤离出口高亮绿色

# M2-2 警察、破案进度与玩家血量新增色
const POLICE_GUARD_SHIRT := Color("#8b95a5") # 保安灰制服上衣
const POLICE_GUARD_PANTS := Color("#4c5360") # 保安深灰裤子
const POLICE_PATROL_SHIRT := Color("#233b6e") # 巡警藏青制服上衣
const POLICE_PATROL_PANTS := Color("#182748") # 巡警深藏青裤子
const POLICE_HAT_VISOR := Color("#161924") # 巡警警帽帽檐
const POLICE_DOG_FUR := Color("#9c6b3e") # 警犬棕色皮毛
const POLICE_DOG_DARK := Color("#4e3422") # 警犬深色背部与耳朵
const POLICE_DOG_VEST := Color("#233b6e") # 警犬背心
const FLASHLIGHT_CONE := Color("#fff3b0") # 保安手电筒地面光锥色
const CAMERA_CONE := Color("#ff6b4a") # 监控摄像头地面视野锥色
const CAMERA_CONE_ALERT := Color("#ff2e2e") # 监控发现玩家时的警示红光锥
const TASER_GLOW := Color("#4ad0ff") # 电棍前摇与麻痹电火花蓝光
const POLICE_ALERT_RED := Color("#e83b3b") # 警察警报/边缘箭头/低血红光
const HP_BAR_GREEN := Color("#4ee38a") # 玩家高血量血条绿
const HP_BAR_WARN := Color("#f5b83d") # 玩家半血量血条黄
const HP_BAR_BG := Color("#1c1724") # 血条与破案格底色
const INV_LOCKED_BG := Color("#2a2535") # 破案进度未开放格子底色
const INV_ACTIVE_FILL := Color("#f09a38") # 破案进度当前格填充橙黄
const INV_DONE_FILL := Color("#e84a4a") # 破案进度已完成格红色

# M2.5 墙板材质与冲撞特效新增色
const WALL_PLASTER := Color("#d8d0c8") # 内墙石膏板主体浅暖灰白
const WALL_PLASTER_DARK := Color("#b6ada4") # 内墙石膏板接缝与暗部
const WALL_PLASTER_TOP := Color("#ebe4dc") # 内墙石膏板顶帽檐
const WALL_PLASTER_DUST := Color("#f2ede6") # 石膏板碎裂白灰尘雾
const WALL_BRICK := Color("#a84a3c") # 外墙红砖主色
const WALL_BRICK_DARK := Color("#7d3328") # 外墙红砖深色块
const WALL_BRICK_MORTAR := Color("#c2b8aa") # 外墙砖缝水泥灰白
const WALL_BRICK_TOP := Color("#6b5968") # 外墙砖墙顶帽檐
const WALL_BRICK_DUST := Color("#caa899") # 砖墙碎裂红灰尘雾
const DASH_GHOST := Color("#ffe9d0") # 冲撞纸片人残影色调
const DASH_DUST := Color("#dfd6c8") # 冲撞起步与撞击尘土色
const DASH_READY_RING := Color("#fff3bd") # 冲撞冷却就绪脚下提示亮圈色

# M3-1 室外街区、屋顶、车辆与剪影新增色
const ROAD_ASPHALT_A := Color("#363a42") # 柏油马路浅灰底色
const ROAD_ASPHALT_B := Color("#2c2f36") # 柏油马路深灰颗粒色
const ROAD_LINE := Color("#e8c85a") # 马路中央虚线暖黄
const ROAD_CROSSWALK := Color("#e4e0d8") # 斑马线与路标浅灰白
const SIDEWALK_A := Color("#9ea4ad") # 人行道水泥浅灰
const SIDEWALK_B := Color("#888e98") # 人行道水泥深灰拼缝
const CURB_STONE := Color("#b4bac4") # 路沿石浅灰
const GRASS_A := Color("#4f7a4b") # 院子草地主绿
const GRASS_B := Color("#3e643c") # 院子草地深绿斑块
const DIRT_A := Color("#9a8466") # 工地泥土砂石浅色
const DIRT_B := Color("#7f6a4f") # 工地泥土砂石深色
const HEDGE_DARK := Color("#2a4a2d") # 边缘绿篱深绿
const HEDGE_LIGHT := Color("#3c683d") # 边缘绿篱亮绿

const ROOF_BOSS := Color("#8e3f36") # 老板的房子陶红屋顶
const ROOF_BOSS_TRIM := Color("#5c2a26") # 老板的房子屋檐边
const ROOF_STORE := Color("#2d7fa3") # 便利店亮蓝平顶与雨棚
const ROOF_STORE_STRIPE := Color("#f2d04e") # 便利店招牌亮黄条纹
const ROOF_SHACK := Color("#b8953e") # 工地板房明黄铁皮顶
const ROOF_SHACK_TRIM := Color("#6b5932") # 工地板房顶边框
const ROOF_GARAGE := Color("#56616e") # 车库冷灰平顶
const ROOF_GARAGE_TRIM := Color("#3b434d") # 车库顶女儿墙边

const WALL_METAL := Color("#7d8998") # 车库卷帘门波纹金属主色
const WALL_METAL_DARK := Color("#525c69") # 车库卷帘门波纹暗槽
const WALL_METAL_TOP := Color("#667280") # 金属墙板顶帽檐

const CAR_RED := Color("#c9463d") # 停放红车车身
const CAR_BLUE := Color("#3b6ea5") # 停放蓝车车身
const CAR_YELLOW := Color("#d9a938") # 停放黄车车身
const CAR_WHITE := Color("#d6dae0") # 停放白/银车车身
const CAR_GREEN := Color("#3d7d5c") # 停放绿车车身
const CAR_TIRE := Color("#1e1f26") # 轮胎深黑
const CAR_GLASS := Color("#304359") # 车窗深蓝灰
const CAR_HEADLIGHT := Color("#fff3b8") # 车前大灯亮黄白
const CAR_TAILLIGHT := Color("#ff3838") # 车尾警示红灯
const POLICE_CAR_WHITE := Color("#eef2f8") # 警车白色车门与车顶
const POLICE_CAR_DARK := Color("#1f2b44") # 警车深藏青车头车尾
const SIREN_RED := Color("#ff2b3a") # 警灯红光
const SIREN_BLUE := Color("#2b8eff") # 警灯蓝光
const VAN_BODY := Color("#dce3eb") # 逃跑面包车灰白车身
const VAN_STRIPE := Color("#4ee38a") # 逃跑面包车绿色饰条

const VENDING_RED := Color("#c83e3b") # 自动售货机机身红
const MAILBOX_BLUE := Color("#2f5f99") # 街边邮筒蓝
const TRASH_GREEN := Color("#3b664b") # 街边垃圾桶暗绿
const POLE_DARK := Color("#4a4852") # 路灯/电线杆深灰金属
const LAMP_GLOW := Color("#ffe9a6") # 路灯暖黄灯泡
const MANHOLE_IRON := Color("#454952") # 下水道井盖深铁灰
const BUCKET_YELLOW := Color("#e6b333") # 工地水桶明黄
const BLUEPRINT_BLUE := Color("#3578b8") # 工地图纸蓝

const PLAYER_SILHOUETTE := Color("#5ee6ff") # 玩家被楼遮挡时的半透明剪影（青色，和黄/棕屋顶区分开）

# M3-2 炸弹、爆炸特效、可爆物与炸弹跳落点新增色
const BOMB_BODY := Color("#23242b") # 炸弹深铁灰球体
const BOMB_CAP := Color("#5b6370") # 炸弹顶部金属帽与引信座
const BOMB_LED_OFF := Color("#521b1b") # 炸弹红灯熄灭暗红
const BOMB_LED_ON := Color("#ff2a2a") # 炸弹红灯闪烁亮红
const EXPLOSION_CORE := Color("#fff5c2") # 爆炸中心白热核心
const EXPLOSION_FIRE := Color("#ff7b1c") # 爆炸橙黄火球主色
const EXPLOSION_FIRE_DEEP := Color("#d93214") # 爆炸火球外缘深赤红
const EXPLOSION_SHOCKWAVE := Color("#ffd479") # 贴地冲击波环亮金橙
const EXPLOSION_SMOKE := Color("#1c1a20") # 爆炸上升黑烟柱浓黑灰
const SCORCH_MARK := Color("#141218") # 地面爆炸焦黑印记 Decal 色
const GAS_TANK_RED := Color("#cf342b") # 煤气罐警示红钢瓶
const GAS_TANK_STRIPE := Color("#f2c94c") # 煤气罐警示黄条纹
const DYNAMITE_CRATE := Color("#9c6334") # 炸药箱深木箱体
const DYNAMITE_RED := Color("#d93829") # 炸药卷与危险标识红
const LANDING_RING := Color("#ffe680") # 炸弹跳空中落点阴影圈高亮边

# M3-3 塔罗加成卡、稀有度、全息箔与牛皮纸三选一道具新增色
const ARCANA_TOWER := Color("#b78cff") # XVI 塔：雷电紫
const ARCANA_CHARIOT := Color("#38c6ff") # VII 战车：冲锋青蓝
const ARCANA_STRENGTH := Color("#e8883c") # VIII 力量：狮鬃橙
const ARCANA_WHEEL := Color("#4fd98c") # X 命运之轮：翡翠绿
const ARCANA_HERMIT := Color("#7c86e8") # IX 隐士：夜雾靛蓝
const ARCANA_JUDGEMENT := Color("#fff0b0") # XX 审判：圣光米金
const ARCANA_FOOL := Color("#b8d8ff") # 0 愚者：浅天青
const ARCANA_MAGICIAN := Color("#f06ad0") # I 魔术师：戏法品红
const ARCANA_JUSTICE := Color("#e9eef7") # XI 正义：剑刃银白
const ARCANA_DEATH := Color("#d11a35") # XIII 死神：血镰红
const ARCANA_SUN := Color("#ffcf3f") # XIX 太阳：日轮金
const ARCANA_WORLD := Color("#3fe0d0") # XXI 世界：时钟青

const RARITY_COMMON := Color("#e6dfd3") # 白卡：素纸米白
const RARITY_UNCOMMON := Color("#5cd685") # 绿卡：细描金翠绿
const RARITY_RARE := Color("#4aa8ff") # 蓝卡：淡全息天蓝
const RARITY_EPIC := Color("#c66bff") # 紫卡：强全息魅紫
const RARITY_LEGENDARY := Color("#ffd954") # 金卡：满金箔璀璨金

const TAROT_PAPER := Color("#1c1729") # 塔罗牌面深邃羊皮纸/夜幕底色
const TAROT_PAPER_WHITE := Color("#ebe3d2") # 白卡素纸浅暖底色
const TAROT_GOLD_LINE := Color("#e8c468") # 塔罗金色细线边框与徽章金
const TAROT_GOLD_BRIGHT := Color("#fff2b2") # 金箔高光亮金
const TAROT_REVERSED_RED := Color("#ff3545") # 逆位泛红光与诅咒警示红
const TAROT_BACK_BG := Color("#161224") # 塔罗牌背深紫夜色底

const ITEM_TAG_BG := Color("#d9bc82") # 三选一道具卡：黄色牛皮纸底色
const ITEM_TAG_BG_HOVER := Color("#ebd099") # 三选一道具卡悬停高亮牛皮纸色
const ITEM_TAG_BORDER := Color("#6b4c26") # 牛皮纸标签深棕描边
const ITEM_TAG_INK := Color("#261b12") # 牛皮纸上深墨水文字色
const ITEM_TAG_STAMP := Color("#b5372b") # 牛皮纸编号红印章色

# M3-4 高级警力（特警、防暴盾、子弹弹反、装甲车、直升机）新增色
const POLICE_SWAT_SUIT := Color("#1e2430") # 特警深炭黑战术服
const POLICE_SWAT_ARMOR := Color("#2f394a") # 特警深灰防弹背心与头盔
const POLICE_SWAT_VISOR := Color("#4ad0ff") # 特警战术护目镜亮青蓝
const SWAT_LASER_RED := Color("#ff2424") # 特警与直升机瞄准红线亮红
const BULLET_ENEMY := Color("#ff5b2e") # 敌方慢速子弹核心橙红
const BULLET_ENEMY_TRAIL := Color("#ff9c47") # 敌方慢速子弹尾迹亮橙
const PARRY_GOLD := Color("#ffe04a") # 弹反金色子弹与火花
const PARRY_PERFECT_GOLD := Color("#fff8b8") # 完美弹反耀眼白金核心

const POLICE_RIOT_SUIT := Color("#232c3d") # 防暴警深蓝灰重甲服
const POLICE_RIOT_SHIELD := Color("#2d3646") # 防暴盾主体暗钢灰
const POLICE_RIOT_SHIELD_GLASS := Color("#8bcce8") # 防暴盾透明观察窗浅蓝
const POLICE_RIOT_STRIPE := Color("#eef2f8") # 防暴盾白色警示条

const TANK_HULL := Color("#2c3442") # 装甲车深铁灰蓝车身
const TANK_ARMOR_LIGHT := Color("#465266") # 装甲车装甲板高光灰蓝
const TANK_TRACK := Color("#181a20") # 装甲车履带深黑
const TANK_TURRET := Color("#364154") # 装甲车炮塔与炮管
const TANK_WARNING_RED := Color("#ff2b2b") # 坦克开炮地面红色预警圈
const TANK_SHELL_CORE := Color("#ff7024") # 坦克炮弹炽橙核心

const HELI_BODY := Color("#1f2d47") # 警用直升机深藏青机身
const HELI_STRIPE := Color("#f0f4fa") # 警用直升机白色机身条纹
const HELI_ROTOR := Color("#23252d") # 直升机旋翼深灰黑
const HELI_SEARCHLIGHT := Color("#f7fbff") # 直升机探照灯纯白光锥
const HELI_SEARCHLIGHT_ALERT := Color("#fff0a8") # 探照灯照到玩家时高亮暖白光圈

# M4-1 开放大地图新建筑、可爆油泵、木箱、掉落补给与通缉星星新增色
const ROOF_APARTMENT := Color("#784846") # 公寓楼砖褐平顶
const ROOF_APARTMENT_TRIM := Color("#4e3335") # 公寓楼顶女儿墙与楼梯间
const ROOF_GAS_CANOPY := Color("#d44632") # 加油站亮红橙顶棚
const ROOF_GAS_STRIPE := Color("#f5f0e2") # 加油站白漆顶棚饰条
const ROOF_WAREHOUSE := Color("#495966") # 仓库冷青灰铁皮屋顶
const ROOF_WAREHOUSE_TRIM := Color("#2f3b45") # 仓库屋顶钢梁与肋条
const FUEL_PUMP_RED := Color("#d9362b") # 加油机警示红机身
const FUEL_PUMP_WHITE := Color("#eef1f5") # 加油机白色面板
const FUEL_PUMP_SCREEN := Color("#5ef0a8") # 加油机电子价目屏亮绿发光
const WOOD_CRATE := Color("#c2894b") # 仓库木箱浅松木主色
const WOOD_CRATE_DARK := Color("#8a5b2c") # 仓库木箱斜撑深木色
const MEDKIT_WHITE := Color("#f5f7fa") # 急救包纯白盒身
const MEDKIT_CROSS := Color("#3de078") # 急救包醒目亮绿十字
const CASH_BUNDLE_GREEN := Color("#4ec968") # 掉落钞票捆亮绿色
const WANTED_STAR_GOLD := Color("#ffd84a") # 通缉等级星星亮金
const WANTED_STAR_RED := Color("#ff3d3d") # 高通缉等级星星炽红

# M4-2 楼塌、混凝土墙、柱子、施工队、瓦砾与新闻大屏新增色
const WALL_CONCRETE := Color("#889098") # 混凝土加固墙灰主体
const WALL_CONCRETE_DARK := Color("#616870") # 混凝土模板缝与暗部灰
const WALL_CONCRETE_TOP := Color("#a5adb6") # 混凝土墙顶浅灰帽檐
const WALL_CONCRETE_DUST := Color("#c6ccd2") # 混凝土碎裂灰白尘雾
const PILLAR_CAP := Color("#545b64") # 承重柱顶底加固钢箍深灰
const RUBBLE_A := Color("#746b68") # 倒塌瓦砾堆灰褐主色
const RUBBLE_B := Color("#595250") # 倒塌瓦砾堆深石块色
const RUBBLE_DARK := Color("#4f4947") # 倒塌瓦砾地基深灰褐
const RUBBLE_MID := Color("#746b68") # 倒塌瓦砾堆中灰褐石块
const RUBBLE_LIGHT := Color("#99918b") # 倒塌瓦砾堆浅灰碎石
const RUBBLE_REBAR := Color("#5d483e") # 瓦砾堆斜插弯曲锈钢筋色
const RUBBLE_DUST := Color("#b09c84") # 楼塌贴地扩散浓厚烟尘色
const STAMP_RED := Color("#d92929") # “强拆成功”红色印章主色
const WARNING_AMBER := Color("#ffb82e") # “要塌了！”警示橙黄
const BARRIER_YELLOW := Color("#f0be26") # 施工围栏警戒黄
const BARRIER_BLACK := Color("#222026") # 施工围栏斜纹黑
const SCAFFOLD_STEEL := Color("#9ea9b5") # 脚手架钢管浅灰银
const SCAFFOLD_PIPE := Color("#9ea9b5") # 脚手架钢管浅灰银（别称）
const SCAFFOLD_PLANK := Color("#c48f50") # 脚手架木踏板暖木色
const HARDHAT_YELLOW := Color("#ffd438") # 施工工人黄色安全帽
const WORKER_VEST := Color("#ff7b24") # 施工工人橙色反光马甲
const WORKER_SHIRT := Color("#4c749e") # 施工工人蓝色工装衫
const WORKER_PANTS := Color("#364152") # 施工工人深灰工装裤
const REINFORCE_BADGE_BG := Color("#232832") # “加固 Lv.X”外墙金属牌底色
const REINFORCE_BADGE_GOLD := Color("#f5c842") # “加固 Lv.X”金边与等级字色
const NEWS_FRAME := Color("#242833") # 新闻大屏深灰金属外壳边框
const NEWS_STUDIO_BG := Color("#1a2b4c") # 新闻演播室深蓝背景
const NEWS_BG := Color("#101726") # 新闻直播画面深蓝底色
const NEWS_TICKER_BG := Color("#14161e") # 新闻底部滚动字幕黑底
const NEWS_TICKER_ACCENT := Color("#3a86ff") # 新闻直播边框与频道亮蓝装饰色
const NEWS_BREAKING_RED := Color("#d42228") # 重大新闻紧急红底
const NEWS_LIVE_RED := Color("#ff2e2e") # LIVE 左上角直播红点
const NEWS_ANCHOR_SUIT := Color("#263248") # 新闻主持人西装深蓝
const NEWS_ANCHOR_TIE := Color("#e03c3c") # 新闻主持人红领带
const NEWS_DESK := Color("#28344a") # 新闻演播台桌体深蓝灰
const NEWS_BROKEN_BG := Color("#111216") # 砸毁后新闻大屏黑屏底色
const NEWS_SIGNAL_LOST_BG := Color("#111216") # 新闻大屏信号中断黑屏底色
const NEWS_SIGNAL_LOST_TEXT := Color("#d8dde6") # 新闻大屏信号中断白灰字色

# M4-3 武器系统、12把武器外观、进化金光与升级三选一分类配色
const WEAPON_EVOLVED_GOLD := Color("#ffd94a") # 进化武器金色主色
const WEAPON_EVOLVED_GLOW := Color("#fff3a8") # 进化武器耀眼金白高光
const WEAPON_SLEDGE_HEAD := Color("#4f5866") # 大锤重铁锤头暗钢灰
const WEAPON_CHAINSAW_BODY := Color("#e0422d") # 电锯红橙色机身
const WEAPON_CHAINSAW_BLADE := Color("#cdd5df") # 电锯银灰锯条与锯齿
const WEAPON_KATANA_BLADE := Color("#eef7ff") # 武士刀冷白刀刃与刀光
const WEAPON_KATANA_GRIP := Color("#2b2740") # 武士刀深靛缠绳刀柄
const WEAPON_FLAIL_IRON := Color("#3e4552") # 链枷黑铁刺球与铁链
const WEAPON_PAN_IRON := Color("#2c3038") # 平底锅铸铁锅身
const WEAPON_NAILGUN_BODY := Color("#e6a22e") # 钉枪工程黄机身
const WEAPON_NAIL_STEEL := Color("#dce4ee") # 钉枪银亮钢钉
const WEAPON_SHOTGUN_STEEL := Color("#3f4854") # 霰弹枪枪管枪身灰铁
const WEAPON_ROCKET_TUBE := Color("#4e6644") # 火箭筒军绿发射筒
const WEAPON_ROCKET_WARHEAD := Color("#d93d2b") # 火箭弹红色弹头
const WEAPON_FLAME_TANK := Color("#d94c26") # 喷火器红橙燃料罐
const WEAPON_FLAME_CORE := Color("#fff09c") # 喷火器火焰白黄核心
const WEAPON_CHAIR_WOOD := Color("#b87a42") # 回旋椅子木椅主色
const WEAPON_FISH_BODY := Color("#6fa6c8") # 大咸鱼青银鱼身
const WEAPON_FISH_BELLY := Color("#d8eaf2") # 大咸鱼浅银鱼腹
const WEAPON_BLEED_RED := Color("#d62839") # 钉刺狼牙棒流血鲜红
const WEAPON_FIREWORK_A := Color("#ff4d79") # 烟花筒彩花玫红
const WEAPON_FIREWORK_B := Color("#48e5ff") # 烟花筒彩花电青
const WEAPON_FIREWORK_C := Color("#7dff6b") # 烟花筒彩花荧光绿
const WEAPON_FIREWORK_D := Color("#ffd94a") # 烟花筒彩花亮金

const CHOICE_WEAPON_BG := Color("#1f3554") # 三选一新武器卡片深蓝底
const CHOICE_WEAPON_BG_HOVER := Color("#2a4870") # 三选一新武器卡片悬停蓝
const CHOICE_WEAPON_BORDER := Color("#4ea8ff") # 三选一新武器卡片亮蓝描边与标签
const CHOICE_UPGRADE_BG := Color("#1d3f2f") # 三选一武器升级卡片深绿底
const CHOICE_UPGRADE_BG_HOVER := Color("#285741") # 三选一武器升级卡片悬停绿
const CHOICE_UPGRADE_BORDER := Color("#55e38c") # 三选一武器升级卡片翠绿描边与标签
const CHOICE_EVO_BG := Color("#3b2814") # 三选一武器进化卡片深金棕底
const CHOICE_EVO_BG_HOVER := Color("#523819") # 三选一武器进化卡片悬停金棕
const CHOICE_EVO_BORDER := Color("#ffd94a") # 三选一武器进化卡片璀璨金描边与标签
const WEAPON_SLOT_BG := Color("#191722") # HUD 武器格暗色底
const WEAPON_SLOT_EMPTY := Color("#252232") # HUD 空武器格底色
const WEAPON_SLOT_CD_MASK := Color(0.05, 0.04, 0.08, 0.64) # HUD 武器冷却半透明遮罩

# 平衡第 1 轮：出招预警、完美闪避、霸体描边新增色
const TELEGRAPH_RED := Color("#ff2b2b") # 近战警察出招前摇红光与红边预警色
const PERFECT_DODGE_CYAN_GOLD := Color("#63f2e8") # 完美闪避金青色发光残影与边缘青金闪光色
const PERFECT_DODGE_GOLD := Color("#ffe054") # 完美闪避金色冲击环与提示大字主色
const PERFECT_DODGE_EDGE := Color("#9cf5c8") # 完美闪避屏幕边缘青金色晕影色
const SUPER_ARMOR_WHITE := Color("#f5faff") # 警察霸体白色闪光描边与提示色

# 平衡第 2 轮：闪避技能树卡片、三条分支图标与特效配色
const CHOICE_DODGE_BG := Color("#123942") # 三选一闪避技能卡片深青底
const CHOICE_DODGE_BG_HOVER := Color("#1b515e") # 三选一闪避技能卡片悬停青
const CHOICE_DODGE_BORDER := Color("#3de8e8") # 三选一闪避技能卡片青色描边与标签
const DODGE_BRANCH_IRON := Color("#ff7a45") # 铁肩分支主题橙红
const DODGE_BRANCH_PHANTOM := Color("#b07cff") # 影子：紫
const DODGE_BRANCH_MOBILITY := Color("#7ee868") # 机动分支主题疾风绿
const DODGE_BRANCH_MANHOLE := Color("#6fb7ff") # 钻井盖：蓝
const DODGE_IRON_TRUCK_RED := Color("#ff3038") # 铁肩T5异世界直通车红光冲锋色
const DODGE_DECOY_CYAN := Color("#a678ff") # 幻影T2替身草人纸片残影青光
const DODGE_FIRE_TRAIL := Color("#ff6a1a") # 机动T3烈火战车地面火带烈焰橙

# 平衡第 3 轮：4 种反冲撞、记者与采访车、肌肉狗配色
const RIOT_COUNTER_SPARK := Color("#66d9ff") # 防暴盾反震荡电弧亮蓝
const NET_WARN_YELLOW := Color("#ffe247") # 巡警网枪蓄力头顶黄色叹号色
const NET_LASER_GREEN := Color("#45ff7a") # 巡警网枪地面绿线预警与电击网主体绿
const NET_ELECTRIC_CORE := Color("#baffd2") # 电击网核心亮青白电光
const MOLOTOV_WARN_ORANGE := Color("#ff5b1f") # 特警燃烧瓶地面橙红预警圈色
const MOLOTOV_POOL_FIRE := Color("#ff471a") # 特警燃烧瓶地面火海炽橙红
const MOLOTOV_BOTTLE := Color("#d96b27") # 燃烧瓶玻璃瓶琥珀橙
const DOG_POUNCE_RED_EYE := Color("#ff1e2b") # 警犬预判飞扑低伏红眼与地面划线红
const REPORTER_VEST := Color("#d4a44c") # 记者马甲卡其黄
const REPORTER_SHIRT := Color("#e8edf2") # 记者白衬衫
const REPORTER_PANTS := Color("#3a404d") # 记者深灰裤
const REPORTER_CAMERA := Color("#232730") # 记者摄像机机身深黑灰
const REPORTER_REC_RED := Color("#ff2424") # 记者头顶闪烁 REC 红灯
const REPORTER_CONE := Color("#ff5c5c") # 记者摄像镜头范围地面淡红扇形
const NEWS_VAN_BODY := Color("#f0f3f8") # 新闻采访车纯白车身
const NEWS_VAN_STRIPE := Color("#e03838") # 新闻采访车红条纹涂装
const NEWS_VAN_ACCENT := Color("#2a6fd9") # 新闻采访车台标蓝饰条
const NEWS_VAN_DISH := Color("#d4dce6") # 新闻采访车车顶卫星天线锅银白
const MUSCLE_DOG_FUR := Color("#542d1a") # 肌肉狗变身后深棕暗色皮毛
const MUSCLE_DOG_DARK := Color("#2b150c") # 肌肉狗深褐背毛与耳朵
const MUSCLE_DOG_VEIN := Color("#ff3b4a") # 肌肉狗身上暴起的青筋血管红紫线条

# 图书馆与教学楼建筑配色
const ROOF_LIBRARY := Color("#2f4a5c") # 图书馆学院深石板蓝屋顶
const ROOF_LIBRARY_TRIM := Color("#d9c8a2") # 图书馆古典米白石檐与装饰线
const LIBRARY_SIGN_BG := Color("#1c2a3a") # 图书馆招牌深蓝底色
const LIBRARY_STEP_STONE := Color("#cfc6b4") # 图书馆门口浅灰白石阶
const ROOF_SCHOOL := Color("#a64b3a") # 教学楼赭红坡顶/平顶
const ROOF_SCHOOL_TRIM := Color("#e8dec8") # 教学楼米白层间线脚与窗框
const SCHOOL_UPPER_WALL := Color("#c96b54") # 教学楼二层红砖外立面
const SCHOOL_WIN_GLOW := Color("#cde8ff") # 教学楼二层整齐窗户蓝白玻璃
const SCHOOL_CLOCK_FACE := Color("#f7f1e1") # 教学楼屋顶大钟钟面
const SCHOOL_SIGN_BG := Color("#7d1f26") # 教学楼招牌学院深红底色
const SCHOOL_FLAG_RED := Color("#d92b2b") # 教学楼旗杆红旗
