extends Node

# 全局手感与 3D 画面配置表（长度单位均为米）

# === 通用外观与描边 ===
var ENABLE_OUTLINE: bool = true # 是否启用 3D 家具与碎块的反向外壳描边
var OUTLINE_GROW_AMOUNT: float = 0.02 # 家具反向外壳描边膨胀厚度（米）
var DEBRIS_OUTLINE_GROW_AMOUNT: float = 0.01 # 碎块反向外壳描边膨胀厚度（米）
var SPRITE_OUTLINE_WIDTH: float = 5.0 # 2D 纸片人内部绘制描边线宽（像素）

# === 房间尺寸与剖面墙 ===
var ROOM_WIDTH: float = 18.0 # 房间内部 X 轴总宽度（米）
var ROOM_DEPTH: float = 11.0 # 房间内部 Z 轴总进深（米）
var WALL_HEIGHT: float = 2.6 # 后墙与左右侧墙高度（米）
var FRONT_WALL_HEIGHT: float = 0.3 # 前墙剖面踢脚线可见高度（米）
var WALL_THICKNESS: float = 0.45 # 墙体厚度（米）
var WALL_TOP_THICKNESS: float = 0.08 # 墙顶异色帽檐厚度（米）
var RUG_WIDTH: float = 6.8 # 房间中央地毯宽度（米）
var RUG_DEPTH: float = 4.4 # 房间中央地毯进深（米）
var RUG_CENTER_Z: float = 0.4 # 房间中央地毯 Z 轴中心偏移（米）

# === 光影与后期 ===
var ENV_TONEMAP_EXPOSURE: float = 1.05 # 色调映射曝光度
var ENV_AMBIENT_ENERGY: float = 0.48 # 偏紫环境光强度
var ENV_SSAO_RADIUS: float = 0.85 # SSAO 接触阴影采样半径（米）
var ENV_SSAO_INTENSITY: float = 1.6 # SSAO 接触阴影强度
var ENV_GLOW_THRESHOLD: float = 1.08 # 泛光亮度阈值（仅自发光物体触发）
var ENV_GLOW_INTENSITY: float = 0.65 # 泛光整体强度
var ENV_GLOW_STRENGTH: float = 0.95 # 泛光扩散力度
var ENV_GLOW_BLOOM: float = 0.14 # 泛光漫射光晕比例
var ENV_FOG_ENABLED: bool = true # 是否启用淡薄深度雾营造空气感
var ENV_FOG_DENSITY: float = 0.14 # 深度雾最大浓度（0~1）
var ENV_FOG_BEGIN: float = 16.0 # 深度雾起始距离（米）
var ENV_FOG_END: float = 52.0 # 深度雾完全生效距离（米）
var SUN_LIGHT_ENERGY: float = 1.35 # 窗外斜射阳光强度
var FILL_LIGHT_ENERGY: float = 0.45 # 镜头方向补光强度（越大人物和家具正面越亮，0 为关闭）
var SUN_SHADOW_BLUR: float = 2.0 # 阳光软阴影模糊度
var CEILING_LIGHT_ENERGY: float = 2.3 # 房间中央暖黄顶灯强度
var CEILING_LIGHT_RANGE: float = 16.5 # 顶灯照射范围（米）
var CEILING_LIGHT_HEIGHT: float = 3.6 # 顶灯悬吊高度（米）
var CEILING_SHADOW_BLUR: float = 2.5 # 顶灯软阴影模糊度
var WINDOW_EMISSION_ENERGY: float = 2.2 # 后墙窗玻璃自发光强度

# === 镜头 ===
var CAMERA_FOV: float = 35.0 # 透视相机垂直视场角（度）
var CAMERA_PITCH_DEG: float = 58.0 # 相机俯角（度）；同类俯视角动作游戏大多在 55～60
var CAMERA_DISTANCE: float = 25.5 # 相机到玩家聚焦点的直线距离（米）
var CAMERA_FOCUS_HEIGHT: float = 0.6 # 相机聚焦点的垂直高度（米）
var CAMERA_SMOOTH_SPEED: float = 8.5 # 相机平滑跟随玩家的插值速度
var CAMERA_CLAMP_X: float = 4.6 # 相机聚焦点允许偏移的 X 半宽限制（米）
var CAMERA_CLAMP_Z: float = 2.6 # 相机聚焦点允许偏移的 Z 半深限制（米）
var CAMERA_BOSS_EXTRA_DIST: float = 6.0 # Boss 战里离 Boss 远时镜头最多再拉高多少（米）
var CAMERA_BOSS_LEAN_MAX: float = 1.5 # Boss 战镜头往 Boss 方向最多偏多少（米）
var CAMERA_BOSS_SHIFT_MAX: float = 2.8 # 往 Boss 偏 + 往鼠标偏，加起来的上限（米）
var CAMERA_BOSS_FOCUS_HEIGHT: float = 1.6 # 奶龙、课本个头高，镜头看高一点，免得头顶被血条挡住
var CAMERA_PUSH_DECAY: float = 12.0 # 相机命中冲击推力的回弹衰减速度

# === 玩家移动与纸片人 ===
var PLAYER_MAX_SPEED: float = 6.0 # 玩家最高移动速度（米/秒）
var PLAYER_ACCEL: float = 55.0 # 玩家起步加速度（米/秒²）
var PLAYER_DECEL: float = 45.0 # 玩家松键减速度（米/秒²）
var PLAYER_RADIUS: float = 0.36 # 玩家碰撞胶囊体半径（米）
var PLAYER_HEIGHT: float = 1.7 # 玩家人物与碰撞体总高度（米）
var PLAYER_BAT_HEIGHT: float = 1.0 # 3D 球棒挂在身侧的离地高度（米）
var PLAYER_BAT_LENGTH: float = 1.05 # 3D 球棒长度（米）
var PLAYER_BAT_RADIUS_TIP: float = 0.055 # 3D 球棒前端粗半径（米）
var PLAYER_BAT_RADIUS_GRIP: float = 0.032 # 3D 球棒握把细半径（米）
var PLAYER_RUN_BOB_FREQ: float = 13.0 # 纸片人走路上下颠动频率（弧度/秒）
var PLAYER_RUN_BOB_HEIGHT: float = 0.08 # 纸片人走路上下颠动幅度（米）
var PLAYER_RUN_TILT_DEG: float = 5.5 # 纸片人走路左右轻微倾斜角度（度）
var PLAYER_SWING_SQUASH_X: float = 1.16 # 纸片人挥击瞬间横向拉伸倍率
var PLAYER_SWING_SQUASH_Y: float = 0.88 # 纸片人挥击瞬间纵向挤压倍率
var PLAYER_ANIM_RECOVER_SPEED: float = 16.0 # 纸片人形变回弹速度

# === 玩家挥击 ===
var PLAYER_SWING_COOLDOWN: float = 0.28 # 左键挥击冷却时间（秒）
var PLAYER_SWING_RADIUS: float = 1.7 # 扇形攻击命中半径（米）
var PLAYER_SWING_ARC_DEG: float = 110.0 # 扇形攻击命中角度（度）
var PLAYER_SWING_ARC_DURATION: float = 0.12 # 3D 白色弧形挥痕淡出时间（秒）
var PLAYER_SWING_ARC_SEGMENTS: int = 16 # 3D 挥痕弧面的分段数
var PLAYER_SWING_ARC_THICKNESS: float = 0.36 # 3D 挥痕弧面最宽处宽度（米）
var PLAYER_SWING_ARC_EMISSION: float = 2.6 # 3D 挥痕自发光强度（配合泛光）
var PLAYER_BAT_ANIM_DURATION: float = 0.14 # 3D 球棒挥动甩过去的动画时长（秒）
var PLAYER_SWING_LUNGE_DIST: float = 0.4 # 挥击时玩家向前小冲的总距离（米）
var PLAYER_SWING_LUNGE_DURATION: float = 0.09 # 挥击前冲持续时间（秒）
var PLAYER_HIT_RECOIL_DIST: float = 0.1 # 砸中物体时玩家被轻微反推的距离（米）
var PLAYER_HIT_RECOIL_DURATION: float = 0.06 # 命中反推持续时间（秒）
var PLAYER_SWING_DAMAGE: int = 1 # 单次挥击造成的基础伤害

# === 可破坏物物理与受击反馈 ===
var BREAKABLE_LINEAR_DAMP: float = 3.0 # 家具滑动时的线性阻尼
var BREAKABLE_ANGULAR_DAMP: float = 4.5 # 普通锁轴家具的角阻尼
var BREAKABLE_WOOD_ANGULAR_DAMP: float = 0.9 # 书架不锁轴时的角阻尼（方便被打倒）
var BREAKABLE_BOUNCE: float = 0.22 # 家具碰撞弹性系数
var BREAKABLE_FRICTION: float = 0.35 # 家具表面摩擦系数
var BREAKABLE_HIT_IMPULSE: float = 10.5 # 玩家普通挥击施加给家具的水平基准冲量（按质量缩放，滑出约 0.8~1.5m）
var BREAKABLE_HIT_UP_IMPULSE: float = 1.8 # 受击时附加的轻微向上冲量比例基数
var BREAKABLE_HIT_SPIN: float = 2.8 # 受击时随机施加的绕 Y 轴角速度扰动（弧度/秒）
var BREAKABLE_WOOD_TOPPLE_HEIGHT_RATIO: float = 0.32 # 书架受击施力点高于质心的高度比例（促使其翻倒）
var BREAKABLE_FLASH_DURATION: float = 0.06 # 家具受击整体闪白持续时间（秒）
var BREAKABLE_FLASH_EMISSION: float = 0.42 # 家具受击闪白自发光强度
var BREAKABLE_SQUASH_XZ: float = 1.14 # 受击挤压形变水平倍率
var BREAKABLE_SQUASH_Y: float = 0.86 # 受击挤压形变垂直倍率
var BREAKABLE_SQUASH_RECOVER_SPEED: float = 16.0 # 挤压形变弹回原状的插值速度
var BREAKABLE_COLLISION_SPEED_THRESHOLD: float = 3.0 # 家具互撞/倒地砸中触发掉血的相对速度阈值（米/秒）
var BREAKABLE_COLLISION_DAMAGE_DIVISOR: float = 3.0 # 互撞相对速度换算伤害的除数（米/秒）
var BREAKABLE_COLLISION_COOLDOWN: float = 0.20 # 家具互撞扣血防抖冷却（秒）
var BREAKABLE_JITTER_DURATION: float = 0.15 # 书架木质受击晃动时长（秒）
var BREAKABLE_JITTER_STRENGTH: float = 0.05 # 书架木质受击晃动幅度（米）
var METAL_DENT_DEPTH: float = 0.14 # 冰箱金属受击单次向内凹陷深度（米）
var METAL_DENT_RADIUS: float = 0.42 # 冰箱金属受击凹陷影响的顶点半径（米）
var METAL_SCRAP_SCALE_Y: float = 0.28 # 冰箱打烂后压扁的 Y 轴缩放倍率
var METAL_SCRAP_LAUNCH_SPEED: float = 6.2 # 冰箱压扁后弹飞的水平速度（米/秒）
var ELECTRIC_SCREEN_EMISSION: float = 1.9 # 电视屏幕正常自发光强度
var ELECTRIC_GLITCH_DURATION: float = 0.45 # 电视受击额外剧烈雪花闪烁时长（秒）
var DEBRIS_MARK_ALPHA: float = 0.34 # 家具破碎后地面深色残骸印记透明度

# === M0.2 受损裂纹叠加系统 ===
var CRACK_GROW_DURATION: float = 0.12 # 单次受击后裂纹半径“啪”地长出去的补间时长（秒）
var CRACK_MERGE_DIST: float = 0.28 # 两次命中点合并为同一裂纹中心的局部距离阈值（米）
var CRACK_RADIUS_MIN_RATIO: float = 0.12 # 首次受击裂纹半径占家具最大边长的比例
var CRACK_RADIUS_MAX_RATIO: float = 0.42 # 高损伤时新增裂纹半径占家具最大边长的比例
var CRACK_RADIUS_GROW_STEP: float = 0.1 # 后续受击时已有裂纹中心继续向外扩展的比例增量
var CRACK_RADIUS_CAP_RATIO: float = 0.96 # 单个裂纹中心允许扩展的最大半径比例
var CRACK_FIRST_HIT_DAMAGE: float = 0.24 # 首次受击映射到裂纹着色的最低损伤强度（确保第一下可见一小片）
var CRACK_SURFACE_OFFSET: float = 0.0015 # 裂纹叠加层沿法线外推距离，防 z-fighting（米）
var GLASS_CRACK_WIDTH: float = 0.018 # 玻璃星形裂纹基础线宽（米）
var GLASS_CRACK_EMISSION: float = 1.85 # 玻璃白色裂纹自发光强度（高于泛光阈值以触发泛光）
var WOOD_CRACK_WIDTH: float = 0.075 # 书架木头裂缝基础宽度（Voronoi 边界空间）
var WOOD_CRACK_SCALE: float = 3.0 # 书架木头细胞噪声基础频率
var WOOD_GRAIN_STRETCH: float = 0.33 # 书架木头沿木纹方向的采样压缩比（等效拉长约 3 倍）
var WOOD_HIT_BOOK_DROP_CHANCE: float = 0.65 # 书架每次受击掉落书本的概率（0~1）
var WOOD_HIT_BOOKS_MIN: int = 1 # 书架受击触发掉书时的最少掉落本数
var WOOD_HIT_BOOKS_MAX: int = 2 # 书架受击触发掉书时的最多掉落本数
var CLOTH_CRACK_WIDTH: float = 0.11 # 沙发撕口暗边总宽度（Voronoi 边界空间）
var CLOTH_CRACK_SCALE: float = 2.4 # 沙发撕口细胞噪声基础频率
var CLOTH_FLUFF_INNER_RATIO: float = 0.56 # 沙发撕口内侧露出白色棉絮的宽度占比
var ELECTRIC_BODY_CRACK_WIDTH: float = 0.055 # 电视机身与矮柜细裂纹宽度（Voronoi 边界空间）
var ELECTRIC_BODY_CRACK_SCALE: float = 4.5 # 电视机身与矮柜细裂纹细胞噪声频率
var ELECTRIC_SCREEN_CRACK_WIDTH: float = 0.015 # 电视屏幕白色蛛网裂纹基础线宽（米）
var ELECTRIC_SCREEN_CRACK_EMISSION: float = 1.45 # 电视屏幕白色蛛网裂纹自发光强度
var METAL_SCRATCH_WIDTH: float = 0.016 # 冰箱金属浅色划痕宽度（米）
var METAL_SCRATCH_RADIUS_MIN: float = 0.24 # 冰箱单次受击划痕最小覆盖半径（米）
var METAL_SCRATCH_RADIUS_MAX: float = 0.44 # 冰箱高损伤受击划痕最大覆盖半径（米）

# === M0.2 金属逐步打扁（冰箱） ===
var METAL_DENT_DEPTH_MIN_MULT: float = 0.55 # 冰箱低损伤时单次凹陷深度的最小倍率
var METAL_DENT_DEPTH_MAX_MULT: float = 1.65 # 冰箱濒碎时单次凹陷深度的最大倍率
var METAL_DENT_RADIUS_MAX_MULT: float = 1.35 # 冰箱濒碎时单次凹陷半径的最大倍率
var METAL_MIN_SCALE_Y: float = 0.55 # 冰箱碎之前逐步被压扁到的最低高度缩放倍率
var METAL_MAX_BULGE_XZ: float = 1.14 # 冰箱压扁时水平方向略微鼓出的最大缩放倍率
var METAL_SQUASH_OVERSHOOT_Y: float = 0.055 # 冰箱每次受击先猛压超过目标值的 Y 轴过冲量
var METAL_SQUASH_OVERSHOOT_XZ: float = 0.045 # 冰箱每次受击先猛压时的水平瞬间外扩过冲量
var METAL_SQUASH_PRESS_TIME: float = 0.055 # 冰箱受击猛压到过冲值的补间时长（秒）
var METAL_SQUASH_REBOUND_TIME: float = 0.14 # 冰箱从过冲值回弹到目标扁度的补间时长（秒）
var METAL_TILT_PER_HIT_DEG: float = 2.2 # 冰箱每次受击向挥击方向累加歪斜的角度（度）
var METAL_MAX_TILT_DEG: float = 8.0 # 冰箱绕水平轴歪斜的最大累计角度上限（度）
var METAL_HANDLE_DROP_HIT: int = 4 # 冰箱第几次受击开始脱落门把手变成碎块

# === 打击感：顿帧、慢镜头、镜头震动（沿用旧版规则） ===
var HITSTOP_TIME_SCALE: float = 0.02 # 顿帧期间的引擎时间缩放
var HITSTOP_NORMAL_DURATION: float = 0.055 # 普通命中顿帧真实时长（秒）
var HITSTOP_BREAK_DURATION: float = 0.11 # 家具破碎顿帧真实时长（秒）
var HITSTOP_COLLISION_DURATION: float = 0.03 # 家具互撞小号顿帧真实时长（秒）
var SLOWMO_TIME_SCALE: float = 0.3 # 大件破碎时的慢镜头时间缩放
var SLOWMO_HOLD_DURATION: float = 0.5 # 慢镜头维持真实时长（秒）
var SLOWMO_RECOVER_DURATION: float = 0.15 # 慢镜头渐回 1.0 的真实时长（秒）
var SHAKE_TRAUMA_HIT: float = 0.25 # 普通命中增加的震动 trauma
var SHAKE_TRAUMA_BREAK: float = 0.55 # 家具破碎增加的震动 trauma
var SHAKE_TRAUMA_COLLISION: float = 0.16 # 家具互撞增加的小号震动 trauma
var SHAKE_DECAY_RATE: float = 1.8 # 震动 trauma 每秒衰减速率（真实时间）
var SHAKE_MAX_OFFSET: float = 0.25 # 满 trauma 时镜头 h_offset/v_offset 最大偏移（米）
var SHAKE_MAX_ROTATION_DEG: float = 1.2 # 满 trauma 时镜头最大滚转角度（度）
var SHAKE_NOISE_SPEED: float = 42.0 # 震动噪声采样推进速度
var CAMERA_HIT_PUSH: float = 0.08 # 普通命中沿挥击方向推动镜头的距离（米）
var CAMERA_BREAK_PUSH: float = 0.14 # 破碎时沿挥击方向推动镜头的距离（米）

# === 3D 碎块物理与性能 ===
var DEBRIS_MAX_COUNT: int = 250 # 场上同时存在的最大 3D 碎块数量（超出删最老）
var DEBRIS_SLEEP_FREEZE_TIME: float = 3.0 # 碎块睡眠后自动冻结物理的延迟（秒）
var DEBRIS_GROUND_LIFETIME: float = 20.0 # 碎块留在地上多久后开始下沉消失（秒）
var DEBRIS_SINK_DURATION: float = 1.6 # 碎块慢慢沉入地面消失的时长（秒）
var DEBRIS_SINK_DEPTH: float = 0.45 # 碎块消失时沉入地面的距离（米）
var DEBRIS_SPEED_MIN: float = 2.4 # 碎块喷出最小水平初速度（米/秒）
var DEBRIS_SPEED_MAX: float = 6.2 # 碎块喷出最大水平初速度（米/秒）
var DEBRIS_UP_SPEED_MIN: float = 2.2 # 碎块起跳最小垂直初速度（米/秒）
var DEBRIS_UP_SPEED_MAX: float = 5.4 # 碎块起跳最大垂直初速度（米/秒）
var DEBRIS_SPREAD_DEG: float = 62.0 # 碎块沿挥击方向的随机扩散半角（度）
var DEBRIS_SPIN_MAX: float = 12.0 # 碎块随机翻滚角速度上限（弧度/秒）

# === 各材质生成碎块与粒子数量 ===
var GLASS_HIT_SHARDS: int = 4 # 玻璃受击掉落的小三角碎片数
var GLASS_BREAK_SHARDS: int = 44 # 玻璃破碎喷出的薄三角碎片数（要求 40 片以上）
var GLASS_BREAK_GLINTS: int = 18 # 玻璃破碎自发光闪点粒子数
var WOOD_HIT_CHIPS_MIN: int = 3 # 木头受击掉落木屑最少数量
var WOOD_HIT_CHIPS_MAX: int = 5 # 木头受击掉落木屑最多数量
var WOOD_BREAK_PLANKS_MIN: int = 8 # 书架破碎长木板最少数量
var WOOD_BREAK_PLANKS_MAX: int = 12 # 书架破碎长木板最多数量
var WOOD_BREAK_BOOKS_MIN: int = 7 # 书架破碎彩色书本最少数量
var WOOD_BREAK_BOOKS_MAX: int = 11 # 书架破碎彩色书本最多数量
var METAL_HIT_SPARKS_MIN: int = 10 # 冰箱受击冒火花最少粒子数
var METAL_HIT_SPARKS_MAX: int = 16 # 冰箱受击冒火花最多粒子数
var METAL_BREAK_SCREWS: int = 12 # 冰箱压扁后掉落的小圆柱螺丝数量
var METAL_BREAK_SPARKS: int = 24 # 冰箱破碎喷射的火花粒子数
var CLOTH_HIT_FLUFF_MIN: int = 8 # 沙发受击飘落棉絮最少粒子数
var CLOTH_HIT_FLUFF_MAX: int = 14 # 沙发受击飘落棉絮最多粒子数
var CLOTH_BREAK_PATCHES: int = 6 # 沙发破碎撕开的大块布片数量
var CLOTH_BREAK_FLUFF: int = 42 # 沙发破碎爆开的大量棉絮粒子数
var ELECTRIC_HIT_SPARKS: int = 12 # 电视受击冒出的火花粒子数
var ELECTRIC_BREAK_SPARKS: int = 28 # 电视破碎喷射的火花粒子数
var ELECTRIC_BREAK_SMOKE: int = 16 # 电视破碎冒出上浮烟雾粒子数

# === 3D 金币跳字（Label3D） ===
var POPUP_SCALE_PEAK: float = 1.45 # 跳字弹出瞬间放大的峰值倍率
var POPUP_POP_UP_TIME: float = 0.06 # 跳字放大到峰值的时间（秒）
var POPUP_POP_SETTLE_TIME: float = 0.09 # 跳字从峰值回弹到 1.0 的时间（秒）
var POPUP_FLOAT_DIST: float = 0.95 # 跳字向上飘动的总距离（米）
var POPUP_HOLD_DURATION: float = 0.7 # 跳字保持清晰显示的时间（秒）
var POPUP_FADE_DURATION: float = 0.25 # 跳字淡出消失的时间（秒）
var POPUP_BASE_FONT_SIZE: int = 44 # 普通受击金币跳字基础字号
var POPUP_BREAK_FONT_MULT: float = 1.75 # 破碎大金币跳字的字号放大倍数
var POPUP_OUTLINE_SIZE: int = 10 # 金币跳字深色描边粗细
var POPUP_PIXEL_SIZE: float = 0.011 # Label3D 像素尺寸缩放（米/像素）

# === 连击与 HUD（沿用旧版） ===
var COMBO_WINDOW: float = 1.2 # 持续命中维持连击的时间窗口（秒）
var COMBO_BONUS_THRESHOLD: int = 5 # 触发金币连击加成的最低连击数
var COMBO_BONUS_PER_HIT: float = 0.1 # 达到阈值后每 1 连击增加的金币倍率（1 + 0.1 * 连击）
var HUD_COIN_FONT_SIZE: int = 44 # 左上角金币总数字号
var HUD_COMBO_FONT_SIZE: int = 30 # 左上角连击数字号
var HUD_HINT_FONT_SIZE: int = 18 # 右上角操作提示字号
var HUD_COMBO_POP_SCALE: float = 1.38 # 连击数 +1 时文字跳动的放大倍率
var HUD_COIN_POP_SCALE: float = 1.18 # 金币增加时文字微跳的放大倍率
var HUD_POP_RECOVER_SPEED: float = 12.0 # HUD 文字跳动回弹速度

# === 音效合成（沿用旧版） ===
var SFX_SAMPLE_RATE: int = 48000 # 合成音效采样率（Hz）
var SFX_VARIANTS: int = 3 # 每种音效启动时生成的随机变体数量
var SFX_POOL_SIZE: int = 16 # AudioStreamPlayer 对象池大小（连环爆炸与碎卡连捡不抢占声道）
var SFX_PITCH_VARIATION: float = 0.08 # 每次播放音效的随机音高偏移比例（±8%）
var SFX_MASTER_VOLUME_DB: float = -4.0 # 音效主音量（dB）
var SFX_WHOOSH_OFFSET_DB: float = -7.0 # 挥空嗖声相对主音量的衰减（dB）
var SFX_COLLISION_OFFSET_DB: float = -5.0 # 家具互撞音效相对主音量的衰减（dB）

# === 自动演示自检 ===
var AUTOPLAY_START_SHOT_TIME: float = 1.0 # 自动演示截 01_start.png 的开局等待时间（秒）
var AUTOPLAY_BREAK_SHOT_DELAY: float = 0.15 # 第一件家具碎掉后截 03_break.png 的延迟（秒）
var AUTOPLAY_END_SHOT_DELAY: float = 1.0 # 全部砸完后截 04_end.png 的等待时间（秒）
var AUTOPLAY_MAX_DURATION: float = 60.0 # 自动演示最长运行时间（秒）
var AUTOPLAY_ATTACK_RANGE_RATIO: float = 0.82 # 自动演示进入挥击距离占攻击半径的比例

# === M2-1 整栋房子、剖面墙与灯光 ===
var CUTAWAY_LOW_HEIGHT: float = 0.35 # 剖面墙降下后的踢脚线高度（米）
var CUTAWAY_TRANSITION_TIME: float = 0.25 # 剖面墙平滑升降过渡时长（秒）
var CUTAWAY_VERT_SOUTH_OFFSET: float = 1.0 # 竖墙中心点在玩家南边超过该距离时降矮（米）
var HOUSE_OUTDOOR_MARGIN: float = 4.0 # 房子外围户外地面宽度（米）
var HOUSE_CAMERA_CLAMP_X: float = 17.5 # 房子场景镜头聚焦点 X 半宽限制（米，含外墙破洞视野）
var HOUSE_CAMERA_CLAMP_Z: float = 13.5 # 房子场景镜头聚焦点 Z 半深限制（米，含外墙破洞视野）
var HOUSE_SUN_SHADOW_DISTANCE: float = 58.0 # 房子场景阳光阴影最大覆盖距离（米）
var HOUSE_MAX_SHADOW_LAMPS: int = 3 # 房子场景最多开启阴影的房间顶灯数量
var HOUSE_LAMP_ENERGY: float = 2.0 # 房子单间暖色顶灯强度
var HOUSE_LAMP_RANGE: float = 14.5 # 房子单间暖色顶灯照射半径（米）

# === M2-1 导航网格 ===
var NAV_AGENT_RADIUS: float = 0.30 # 导航网格烘焙代理半径（米，取 cell_size 的整数倍确保约 1m 墙洞可连通）
var NAV_CELL_SIZE: float = 0.15 # 导航网格体素水平单元尺寸（米）
var NAV_CELL_HEIGHT: float = 0.1 # 导航网格体素垂直单元尺寸（米）

# === M2-1 挥击高度容差与新物件 ===
var PLAYER_SWING_HEIGHT_REACH: float = 2.6 # 玩家挥击垂直高度命中上限（米，覆盖墙上监控摄像头）
var SAFE_MAX_HP: int = 24 # 书房保险柜最大血量（挥击次数）
var SAFE_HIT_COINS: int = 12 # 保险柜每次受击掉落的基础现金
var SAFE_BREAK_COINS: int = 2500 # 保险柜砸开掉落的基础大奖现金
var SAFE_MASS: float = 80.0 # 保险柜物理质量（基本推不动）
var SAFE_HIT_IMPULSE_SCALE: float = 0.05 # 保险柜受击水平冲量缩放比例（极难击飞）
var SAFE_BREAK_COIN_DEBRIS: int = 40 # 保险柜砸开喷出的金色圆片碎块数量
var SAFE_BREAK_SPARKS: int = 34 # 保险柜砸开喷出的火花粒子数
var WINDOW_MAX_HP: int = 2 # 外墙玻璃窗最大血量（挥击次数）
var WINDOW_HEIGHT: float = 1.95 # 外墙玻璃窗高度（米）
var CAMERA_MAX_HP: int = 1 # 墙上监控摄像头最大血量
var CAMERA_MOUNT_HEIGHT: float = 2.15 # 监控摄像头墙面悬挂高度（米）
var CAMERA_BREAK_SPARKS: int = 18 # 监控摄像头打碎时的火花粒子数
var FOOD_DROP_COUNT: int = 3 # 冰箱砸碎时额外掉落的食物个数
var FOOD_KICK_IMPULSE: float = 3.8 # 玩家踢动地上食物时的水平冲量
var FOOD_KICK_UP_IMPULSE: float = 1.4 # 玩家踢动地上食物时的向上弹跳冲量
var FOOD_KICK_COOLDOWN: float = 0.18 # 食物连续被踢的防抖冷却（秒）

# === M2-1 钱与结算 ===
var CAUGHT_KEEP_RATIO: float = 0.05 # 被捕时累计造成损失换算为存款的比例（默认 5%）
var EXIT_ZONE_SIZE: Vector2 = Vector2(2.6, 2.6) # 出口触发区域的地面宽高（米）

# === M2-1 界面 ===
var HUD_BANKED_FONT_SIZE: int = 20 # 左上角累计存款小字字号
var HUD_EXIT_PROMPT_FONT_SIZE: int = 28 # 屏幕下方撤离提示字号
var HUD_EXIT_INDICATOR_MARGIN: float = 48.0 # 屏幕边缘出口指示器距边界留白（像素）
var HUD_EXIT_INDICATOR_FONT_SIZE: int = 16 # 屏幕边缘出口距离文字字号

# === M2-1 房子自动演示 ===
var AUTOPLAY_HOUSE_MAX_DURATION: float = 150.0 # 房子自动演示最长运行时间（秒）
var AUTOPLAY_CUTAWAY_SHOT_DELAY: float = 1.0 # 玩家进入北边房间后截 04_cutaway.png 的延迟（秒）
var AUTOPLAY_SAFE_SHOT_DELAY: float = 0.3 # 保险柜砸开后截 05_safe.png 的延迟（秒）
var AUTOPLAY_RESULT_SHOT_DELAY: float = 1.0 # 结算界面出现后截 06_result.png 的延迟（秒）
var AUTOPLAY_PRE_SAFE_SMASH_COUNT: int = 3 # 奔向书房保险柜前先在客厅顺手砸掉的家具件数

# === M2-2 破案进度与监控视野 ===
var INVESTIGATION_STAGE_1_COST: float = 100.0 # 第1阶段（目击报案）填满所需进度值
var INVESTIGATION_STAGE_2_COST: float = 130.0 # 第2阶段（嫌疑人肖像）填满所需进度值
var INVESTIGATION_STAGE_3_COST: float = 150.0 # 第3阶段（锁定位置）填满所需进度值
var INVESTIGATION_NOISE_TO_PROGRESS: float = 0.38 # 动静值换算为破案进度的系数
var INVESTIGATION_PASSIVE_RATE: float = 1.8 # 第1阶段完成后每秒自然增长的破案进度
var INVESTIGATION_CAMERA_SIGHT_RATE: float = 8.0 # 玩家被监控摄像头看到时每秒增加的破案进度
var INVESTIGATION_GUARD_LIGHT_RATE: float = 12.0 # 玩家被保安手电筒照到时每秒增加的破案进度
var INVESTIGATION_POLICE_SIGHT_RATE: float = 5.5 # 玩家被巡警或警犬看到时每秒增加的破案进度
var INVESTIGATION_CAMERA_DESTROY_REDUCE: float = 30.0 # 砸掉一个监控摄像头使当前阶段倒退的进度值
var CAMERA_VISION_RANGE: float = 6.8 # 监控摄像头地面视野锥长度（米）
var CAMERA_VISION_HALF_ANGLE_DEG: float = 36.0 # 监控摄像头视野锥半角（度）

# === M2-2 出警调度与增援 ===
var POLICE_FIRST_DISPATCH_DELAY: float = 8.0 # 目击报案完成后首批保安抵达前的倒计时（秒）
var POLICE_MAX_COUNT: int = 12 # 场上同时存在的最大警察数量上限（兼容特警与防暴队）
var POLICE_REINFORCE_INTERVAL_S1: float = 26.0 # 第1阶段后补派单名增援的间隔（秒）
var POLICE_REINFORCE_INTERVAL_S2: float = 21.0 # 第2阶段后补派单名增援的间隔（秒）
var POLICE_REINFORCE_INTERVAL_S3: float = 16.0 # 第3阶段后补派单名增援的间隔（秒）
var POLICE_REINFORCE_INTERVAL_S4: float = 14.0 # 第4阶段后补派单名增援的间隔（秒）
var POLICE_REINFORCE_INTERVAL_S5: float = 12.0 # 第5阶段后补派单名增援的间隔（秒）

# === M2-2 警察兵种、战斗与家具互动 ===
var POLICE_ATTACK_RANGE: float = 1.1 # 警察进入攻击状态的水平距离（米）
var POLICE_ATTACK_HIT_REACH: float = 1.48 # 警察攻击前摇结束时的有效命中半径（米）
var POLICE_GUARD_SPEED: float = 2.6 # 保安基础移动速度（米/秒）
var POLICE_GUARD_DAMAGE: int = 8 # 保安单次攻击扣除玩家血量
var POLICE_GUARD_ATTACK_CD: float = 1.1 # 保安攻击冷却时长（秒）
var POLICE_GUARD_WINDUP: float = 0.32 # 保安近战出招前摇预警时长（秒）
var POLICE_GUARD_SIGHT_RANGE: float = 7.5 # 保安手电筒光锥照射距离（米）
var POLICE_GUARD_SIGHT_HALF_DEG: float = 30.0 # 保安手电筒光锥半角（度）
var POLICE_PATROL_SPEED: float = 3.6 # 巡警基础移动速度（米/秒）
var POLICE_PATROL_DAMAGE: int = 11 # 巡警电棍单次攻击扣除玩家血量
var POLICE_PATROL_ATTACK_CD: float = 1.25 # 巡警电棍攻击冷却时长（秒）
var POLICE_PATROL_WINDUP: float = 0.35 # 巡警挥电棍前摇举棍闪蓝光时长（秒）
var POLICE_PATROL_SIGHT_RANGE: float = 8.5 # 巡警视觉探测距离（米）
var POLICE_PATROL_SIGHT_HALF_DEG: float = 42.0 # 巡警视野半角（度）
var POLICE_DOG_SPEED: float = 5.5 # 警犬基础移动速度（米/秒）
var POLICE_DOG_DAMAGE: int = 7 # 警犬扑咬单次扣除玩家血量
var POLICE_DOG_ATTACK_CD: float = 0.85 # 警犬扑咬冷却时长（秒）
var POLICE_DOG_WINDUP: float = 0.30 # 警犬扑咬出招前摇预警时长（秒）
var POLICE_DOG_SIGHT_RANGE: float = 9.5 # 警犬感知玩家距离（米）
var POLICE_DOG_SIGHT_HALF_DEG: float = 55.0 # 警犬视野半角（度）
var POLICE_DOG_FOOD_RANGE: float = 8.0 # 警犬发现地上食物并跑去吃的半径（米）
var POLICE_DOG_EAT_DURATION: float = 4.0 # 警犬吃掉地上食物的耗时（秒）
var POLICE_KNOCKBACK_DIST: float = 2.5 # 玩家挥击命中警察后的目标击退距离（米）
var POLICE_KNOCKBACK_SPEED: float = 11.0 # 警察被击退瞬间的初速度（米/秒）
var POLICE_STUN_DURATION: float = 1.5 # 警察被玩家打中后的基础眩晕时长（秒）
var POLICE_ANGER_SPEED_PER_HIT: float = 0.08 # 警察每挨一次打增加的速度倍率增量
var POLICE_ANGER_MAX_MULT: float = 1.6 # 警察愤怒后的移速倍率上限
var POLICE_FURNITURE_STUN_EXTEND: float = 0.8 # 被击退警察撞到家具时延长的眩晕时长（秒）
var POLICE_FURNITURE_SMASH_SPEED: float = 2.4 # 高速家具撞中警察触发砸晕的速度阈值（米/秒）
var POLICE_FURNITURE_SMASH_STUN: float = 2.5 # 警察被高速家具砸中后的眩晕时长（秒）
var POLICE_PUSH_MAX_MASS: float = 4.0 # 警察正常走路能推开的轻家具最大质量
var POLICE_PUSH_IMPULSE: float = 14.0 # 警察正常走路推开挡路轻家具的每秒冲量强度
var POLICE_CLOSE_DETECT_DIST: float = 1.9 # 警察近身 360 度直接察觉玩家的距离（米）
var POLICE_LOST_SIGHT_GRACE: float = 2.0 # 警察丢失玩家视线后继续追向最后位置的宽限时长（秒）

# === M2-2 玩家血量、麻痹与被捕演出 ===
var PLAYER_MAX_HP: int = 130 # 玩家单局初始最大血量（不自动回血）
var PLAYER_HP_PER_WANTED_LEVEL: int = 4 # 每升 1 级通缉增加的玩家最大血量
var PLAYER_MAX_HP_CAP: int = 300 # 玩家单局最大血量上限
var PLAYER_HEAL_ON_LEVEL_UP: int = 12 # 通缉升级时自动回复的血量
var PLAYER_HURT_IFRAME: float = 0.35 # 玩家受击后极短的无敌防抖窗口（秒）
var PLAYER_HURT_KNOCKBACK_DIST: float = 0.45 # 玩家挨打被轻推的距离（米）
var PLAYER_HURT_KNOCKBACK_DURATION: float = 0.12 # 玩家挨打被轻推的持续时间（秒）
var PLAYER_PARALYZE_DURATION: float = 0.5 # 被巡警电棍击中后的麻痹时长（秒）
var PLAYER_DOG_SLOW_DURATION: float = 0.65 # 被警犬咬中后的短暂减速时长（秒）
var PLAYER_DOG_SLOW_MULT: float = 0.55 # 被警犬咬中后的移速倍率
var HITSTOP_PLAYER_HURT_DURATION: float = 0.045 # 玩家受伤的小顿帧真实时长（秒）
var SHAKE_TRAUMA_PLAYER_HURT: float = 0.35 # 玩家受伤增加的镜头震动 trauma
var CAUGHT_SLOWMO_SCALE: float = 0.25 # 被捕演出期间的慢镜头时间缩放
var CAUGHT_CAMERA_DISTANCE: float = 10.5 # 被捕演出时镜头推近的目标距离（米）
var CAUGHT_RESULT_DELAY: float = 1.5 # 玩家血量归零后进入结算界面的真实等待时长（秒）

# === M2-2 自动演示 ===
var AUTOPLAY_M22_MAX_DURATION: float = 200.0 # M2-2 自动演示最长运行时间（秒）
var AUTOPLAY_M22_LOG_INTERVAL: float = 10.0 # M2-2 自动演示控制台状态打印间隔（秒）
var AUTOPLAY_M22_FIGHT_DIST: float = 1.75 # 自动演示发现警察靠近时转身挥击的距离（米）

# === M2.5 提速转向与镜头前探 ===
var PLAYER_TURN_ACCEL_MULT: float = 2.2 # 玩家反向或急转向时的额外加速度倍率（消除滑行感）
var CAMERA_LOOKAHEAD_RATIO: float = 0.32 # 镜头焦点朝鼠标指向点偏移的比例（0~1）
var CAMERA_LOOKAHEAD_MAX: float = 2.5 # 镜头前探允许的最大水平偏移距离（米）
var CAMERA_LOOKAHEAD_SMOOTH: float = 7.5 # 镜头前探偏移量平滑跟随的插值速度

# === M2.5 冲撞（空格）与平衡第 1 轮闪避参数 ===
var PLAYER_DASH_DISTANCE: float = 4.2 # 单次空格冲撞的水平总位移距离（米）
var PLAYER_DASH_DURATION: float = 0.22 # 单次空格冲撞的持续时长（秒）
var PLAYER_DASH_COOLDOWN: float = 1.1 # 空格冲撞冷却时间（秒，从冲撞开始时计时）
var PLAYER_DASH_IFRAME: float = 0.15 # 冲撞开始后的无敌时间窗口（秒，用于躲避警察攻击突围）
var PLAYER_DASH_INPUT_BUFFER: float = 0.10 # 提前按空格的输入缓冲窗口（秒）
var PLAYER_DASH_HIT_RADIUS: float = 0.56 # 冲撞肩撞判定的水平接触半径（米）
var PLAYER_DASH_FURNITURE_DAMAGE: int = 2 # 冲撞命中家具造成的伤害
var PLAYER_DASH_FURNITURE_IMPULSE_MULT: float = 2.15 # 冲撞击飞家具相对普通挥击的冲量倍率
var PLAYER_DASH_WALL_DAMAGE: int = 2 # 冲撞命中墙板造成的伤害（石膏板一撞就穿）
var PLAYER_DASH_POLICE_KNOCKBACK_DIST: float = 3.5 # 冲撞撞飞警察的旧基准击退距离（米，保留兼容）
var PLAYER_DASH_POLICE_KNOCKBACK_SPEED: float = 14.5 # 冲撞撞飞警察的旧基准初速度（米/秒，保留兼容）
var PLAYER_DASH_POLICE_STUN: float = 0.0 # 基础冲撞命中警察造成的眩晕时长（秒，无铁肩为 0）
var PLAYER_DASH_POLICE_NUDGE_DIST: float = 0.8 # 基础冲撞轻推开警察的距离（米，防止穿模卡住）
var PLAYER_DASH_POLICE_NUDGE_SPEED: float = 6.0 # 基础冲撞轻推开警察的水平初速度（米/秒）
var PLAYER_PERFECT_DODGE_WINDOW: float = 0.16 # 按空格后判定完美闪避的前置窗口时长（秒）
var PERFECT_DODGE_MELEE_WINDOW: float = 0.20 # 近战警察处于前摇最后多少秒内可触发完美闪避（秒）
var PERFECT_DODGE_MELEE_EXTRA_REACH: float = 0.45 # 完美闪避判定近战威胁时的额外攻击距离宽容（米）
var PERFECT_DODGE_PROJ_RADIUS: float = 1.6 # 敌方子弹或炮弹距玩家多少米内飞来可触发完美闪避（米）
var PERFECT_DODGE_SHELL_TIME_LEFT: float = 0.25 # 装甲车炮击红圈内离落弹多少秒内可触发完美闪避（秒）
var PERFECT_DODGE_INTERNAL_CD: float = 0.60 # 完美闪避触发后的内置防刷冷却（秒）
var PERFECT_DODGE_SLOWMO_SCALE: float = 0.30 # 完美闪避子弹时间的引擎时间缩放
var PERFECT_DODGE_SLOWMO_DURATION: float = 0.25 # 完美闪避子弹时间持续的真实时长（秒）
var PERFECT_DODGE_CD_REFUND: float = 0.50 # 完美闪避立即返还的闪避冷却比例（50%）
var PERFECT_DODGE_COUNTER_DURATION: float = 2.0 # 完美闪避后反击状态的持续时长（秒）
var PERFECT_DODGE_COUNTER_CRIT_MULT: float = 1.75 # 完美闪避反击必暴击的伤害倍率
var PERFECT_DODGE_HEAL: int = 3 # 完美闪避反击命中时回复的血量
var PERFECT_DODGE_GHOST_DURATION: float = 0.55 # 完美闪避原地金青色发光残影持续时长（秒）
var PERFECT_DODGE_STREAK_WINDOW: float = 6.0 # 连续触发完美闪避切换台词的时间窗口（秒）
var PLAYER_DASH_WALL_STUN: float = 0.2 # 撞到未击穿砖墙时玩家的短暂眩晕时长（秒）
var PLAYER_DASH_BOUNCE_DIST: float = 0.65 # 撞到未击穿砖墙时向后弹回的距离（米）
var PLAYER_DASH_BOUNCE_DURATION: float = 0.14 # 撞墙弹回位移的持续时间（秒）
var PLAYER_DASH_GHOST_COUNT: int = 4 # 单次冲撞身后生成的纸片人半透明残影数量
var PLAYER_DASH_GHOST_DURATION: float = 0.24 # 单个冲撞残影淡出消失的时长（秒）
var PLAYER_DASH_GHOST_ALPHA: float = 0.58 # 冲撞残影刚生成时的初始不透明度
var PLAYER_DASH_READY_PULSE_DURATION: float = 0.32 # 冲撞冷却就绪时脚下亮圈闪烁的时长（秒）
var CAMERA_DASH_PUSH: float = 0.26 # 冲撞起步时沿冲刺方向推动镜头的距离（米）
var HITSTOP_DASH_HIT_DURATION: float = 0.045 # 冲撞撞到物体时的顿帧真实时长（秒）
var SHAKE_TRAUMA_DASH_HIT: float = 0.30 # 冲撞撞到物体增加的镜头震动 trauma
var SHAKE_TRAUMA_DASH_BONK: float = 0.44 # 冲撞撞上砖墙没撞穿时增加的震动 trauma

# === M2.5 可破坏墙板与导航节流 ===
var WALL_PANEL_TARGET_WIDTH: float = 1.08 # 单块墙板的目标拆分宽度（米，兼顾约 1m 观感与导航穿行）
var DOOR_HEIGHT: float = 2.05 # 门洞通高高度（米，其上方到墙顶生成可砸横梁墙板）
var WALL_PLASTER_HP: int = 2 # 内墙石膏板墙板血量（挥击 2 下或冲撞 1 下穿）
var WALL_PLASTER_BREAK_COINS: int = 15 # 内墙石膏板碎掉给予的基础现金
var WALL_PLASTER_NOISE_HIT: float = 10.0 # 内墙石膏板受击发出的动静值
var WALL_PLASTER_NOISE_BREAK: float = 32.0 # 内墙石膏板碎掉发出的动静值
var WALL_PLASTER_DEBRIS_MIN: int = 6 # 石膏板碎掉生成的最少大块板片数
var WALL_PLASTER_DEBRIS_MAX: int = 9 # 石膏板碎掉生成的最多大块板片数
var WALL_BRICK_HP: int = 6 # 外墙砖墙墙板血量
var WALL_BRICK_BREAK_COINS: int = 40 # 外墙砖墙碎掉给予的基础现金
var WALL_BRICK_NOISE_HIT: float = 16.0 # 外墙砖墙受击发出的动静值
var WALL_BRICK_NOISE_BREAK: float = 55.0 # 外墙砖墙碎掉发出的动静值
var WALL_BRICK_DEBRIS_MIN: int = 10 # 砖墙碎掉生成的最少红砖块数
var WALL_BRICK_DEBRIS_MAX: int = 14 # 砖墙碎掉生成的最多红砖块数
var WALL_CRACK_WIDTH_PLASTER: float = 0.09 # 石膏板裂纹宽度（Voronoi 边界空间）
var WALL_CRACK_SCALE_PLASTER: float = 2.6 # 石膏板裂纹细胞频率
var WALL_CRACK_WIDTH_BRICK: float = 0.085 # 砖墙沿砖缝裂纹宽度
var WALL_HIT_DUST_COUNT: int = 10 # 墙板受击时冒出的尘土粒子数
var WALL_BREAK_DUST_COUNT: int = 26 # 墙板碎掉时炸开的尘土粒子数
var WALL_OUTER_EXIT_OFFSET: float = 2.0 # 外墙破洞后出口区域相对墙面向外偏移的距离（米）
var WALL_BREACH_MERGE_GAP: float = 0.30 # 同一段外墙相邻墙洞合并为同一出口的最大间距容差（米）
var NAV_REBAKE_THROTTLE: float = 0.5 # 墙板碎裂触发导航重烘焙的节流间隔（秒）

# === M2.5 自动演示 ===
var AUTOPLAY_M25_MAX_DURATION: float = 120.0 # M2.5 自动演示最长运行时间（秒）
var AUTOPLAY_M25_EXTRACT_TIME: float = 40.0 # M2.5 自动演示开始前往外墙洞撤离的用时节点（秒）
var AUTOPLAY_M25_LOG_INTERVAL: float = 10.0 # M2.5 自动演示控制台状态打印间隔（秒）

# === M3-1 室外街区地图、屋顶与剪影 ===
var BLOCK_ROAD_Y: float = -0.10 # 柏油马路表面相对人行道（y=0）下沉的高度（米，形成 0.1m 路沿）
var BLOCK_CAMERA_CLAMP_X: float = 26.5 # 街区场景镜头聚焦点 X 半宽限制（米，不看到地图外太多）
var BLOCK_CAMERA_CLAMP_Z_MIN: float = -18.5 # 街区场景镜头聚焦点北侧 Z 限制（米）
var BLOCK_CAMERA_CLAMP_Z_MAX: float = 19.5 # 街区场景镜头聚焦点南侧 Z 限制（米）
var BLOCK_SUN_SHADOW_DISTANCE: float = 78.0 # 街区场景阳光阴影最大覆盖距离（米）
var BLOCK_MAX_SHADOW_LAMPS: int = 3 # 街区场景室内最多开启阴影的顶灯数量
var ROOF_FADE_DURATION: float = 0.25 # 玩家进出建筑时屋顶淡出与淡回的过渡时长（秒）
var PLAYER_SILHOUETTE_ALPHA: float = 0.62 # 玩家被楼挡住时的剪影不透明度（0~1）
var NAV_BLOCK_REBAKE_THROTTLE: float = 0.6 # 街区大地图碎墙触发异步导航重烘焙的节流间隔（秒）

# === M3-1 金属卷帘门、车辆警报与街区物件 ===
var WALL_METAL_HP: int = 8 # 车库卷帘门金属墙板血量（撞上会凹，多撞几下才破）
var WALL_METAL_BREAK_COINS: int = 60 # 金属墙板碎掉给予的基础现金
var WALL_METAL_NOISE_HIT: float = 20.0 # 金属墙板受击发出的动静值
var WALL_METAL_NOISE_BREAK: float = 65.0 # 金属墙板碎掉发出的动静值
var WALL_METAL_DENT_DEPTH: float = 0.11 # 金属卷帘门单次受击顶点向内凹陷深度（米）
var WALL_METAL_DENT_RADIUS: float = 0.46 # 金属卷帘门单次受击凹陷影响半径（米）
var CAR_MAX_HP: int = 10 # 街边与车库停放车辆最大血量
var CAR_MASS: float = 26.0 # 车辆物理质量（沉重，不易被打飞）
var CAR_HIT_IMPULSE_SCALE: float = 0.12 # 车辆受击水平冲量缩放比例
var CAR_ALARM_DURATION: float = 6.0 # 车辆第一次被打后警报持续响起与车灯闪烁时长（秒）
var CAR_ALARM_PULSE_INTERVAL: float = 1.2 # 车辆警报声与动静脉冲重复间隔（秒）
var CAR_ALARM_NOISE_BURST: float = 45.0 # 车辆警报触发瞬间的巨大动静值
var CAR_ALARM_NOISE_PULSE: float = 14.0 # 车辆警报持续期间每次脉冲附加的动静值
var CAR_ALARM_FLASH_FREQ: float = 4.5 # 车辆警报期间车灯闪烁频率（Hz）
var POLICE_CAR_MAX_HP: int = 12 # 警车最大血量（可砸的金属物件）
var POLICE_CAR_DRIVE_DURATION: float = 1.25 # 警车从马路尽头开到停靠点的进场时长（秒）
var POLICE_CAR_SIREN_FREQ: float = 5.5 # 警车车顶红蓝警灯交替闪烁频率（Hz）
var POLICE_MAX_CARS: int = 6 # 街区同时停放的最大警车数量上限
var SHELF_GOODS_HIT_DROP: int = 3 # 便利店货架每次受击散落的小商品数量
var SHELF_GOODS_BREAK_DROP: int = 16 # 便利店货架砸碎时散落一地的小商品数量
var VENDING_BREAK_CANS: int = 12 # 自动售货机砸开掉出的饮料罐数量
var VENDING_BREAK_COINS_DEBRIS: int = 14 # 自动售货机砸开喷出的金币圆片碎块数量
var REGISTER_BREAK_COINS_DEBRIS: int = 18 # 收银台砸开喷出的金币圆片碎块数量
var FENCE_MAX_HP: int = 1 # 室外木栅栏血量（一碰就断）

# === M3-1 街区自动演示 ===
var AUTOPLAY_BLOCK_MAX_DURATION: float = 150.0 # 街区自动演示最长运行时间（秒）
var AUTOPLAY_BLOCK_LOG_INTERVAL: float = 10.0 # 街区自动演示控制台日志打印间隔（秒）

# === M3-2 炸弹投掷、放置与补给 ===
var BOMB_START_COUNT: int = 3 # 每局开局携带的初始炸弹数量
var BOMB_MAX_COUNT: int = 5 # 玩家最多可携带的炸弹数量上限
var BOMB_THROW_COOLDOWN: float = 0.35 # 右键扔炸弹的冷却时长（秒）
var BOMB_DROP_COOLDOWN: float = 0.30 # Q 键脚下放炸弹的冷却时长（秒）
var BOMB_THROW_MAX_DIST: float = 9.0 # 右键扔炸弹的最大水平射程（米）
var BOMB_THROW_FUSE: float = 1.5 # 右键扔出炸弹的引信时长（秒）
var BOMB_DROP_FUSE: float = 0.7 # Q 键脚下炸弹的引信时长（秒，专用于炸弹跳）
var BOMB_DROP_BACK_OFFSET: float = 0.4 # Q 键脚下炸弹落在移动方向身后的距离（米）
var BOMB_GRAVITY_SCALE: float = 1.6 # 炸弹飞行抛物线重力倍率（比默认重力更干脆）
var BOMB_BOUNCE: float = 0.42 # 炸弹落地弹跳弹性系数
var BOMB_PICKUP_MAGNET_RADIUS: float = 5.0 # 炸弹补给掉落物自动吸附飞向玩家的半径（米）
var VENDING_BOMB_DROP_CHANCE: float = 0.25 # 自动售货机砸开小概率掉落 1 颗炸弹的概率（0~1）

# === M3-2 爆炸、连锁与可爆物 ===
var BOMB_BLAST_RADIUS: float = 3.2 # 普通炸弹、煤气罐与炸药箱的爆炸半径（米）
var BOMB_BRICK_BREAK_RADIUS: float = 2.0 # 普通爆炸能直接炸碎砖墙的中心半径（米，外圈砖墙掉一半血）
var BOMB_FURNITURE_DAMAGE_MAX: int = 12 # 普通爆炸中心对家具造成的最大伤害
var BOMB_FURNITURE_DAMAGE_MIN: int = 4 # 普通爆炸边缘对家具造成的最小伤害
var BOMB_CAR_DAMAGE_MAX: int = 14 # 普通爆炸中心对车辆造成的最大伤害（近距离一炸起火）
var BOMB_CAR_DAMAGE_MIN: int = 6 # 普通爆炸边缘对车辆造成的最小伤害
var BOMB_SHUTTER_DAMAGE_MAX: int = 3 # 普通爆炸中心对金属卷帘门造成的伤害（先凹不秒破）
var BOMB_SHUTTER_DAMAGE_MIN: int = 2 # 普通爆炸边缘对金属卷帘门造成的伤害
var BOMB_SHUTTER_DENT_MULT: float = 2.2 # 爆炸对金属卷帘门造成凹陷深度的倍率
var BOMB_FURNITURE_IMPULSE_MAX: float = 3.8 # 爆炸中心对家具的击飞冲量倍率
var BOMB_FURNITURE_IMPULSE_MIN: float = 1.6 # 爆炸边缘对家具的击飞冲量倍率
var BOMB_POLICE_STUN: float = 2.0 # 普通爆炸炸飞警察造成的眩晕时长（秒）
var BOMB_POLICE_KNOCKBACK_MAX: float = 7.5 # 爆炸中心击飞警察的目标水平距离（米）
var BOMB_POLICE_KNOCKBACK_MIN: float = 3.2 # 爆炸边缘击飞警察的目标水平距离（米）
var BOMB_POLICE_KNOCKBACK_SPEED_MAX: float = 19.0 # 爆炸中心击飞警察的水平初速度（米/秒）
var BOMB_POLICE_KNOCKBACK_SPEED_MIN: float = 10.5 # 爆炸边缘击飞警察的水平初速度（米/秒）
var BOMB_POLICE_UP_SPEED_MAX: float = 7.6 # 爆炸中心把警察掀上天的垂直初速度（米/秒）
var BOMB_POLICE_UP_SPEED_MIN: float = 3.6 # 爆炸边缘把警察掀上天的垂直初速度（米/秒）
var BOMB_CHAIN_DELAY_MIN: float = 0.10 # 连锁引爆其他炸弹或可爆物的最小延迟（秒）
var BOMB_CHAIN_DELAY_MAX: float = 0.20 # 连锁引爆其他炸弹或可爆物的最大延迟（秒）
var BOMB_FLASH_DURATION: float = 0.12 # 爆炸瞬间高亮 OmniLight3D 闪光持续时长（秒）
var BOMB_SMOKE_LIFETIME: float = 2.8 # 爆炸上升黑烟柱粒子持续时长（秒）
var BOMB_SCORCH_MAX_COUNT: int = 40 # 地面同时保留的最大爆炸焦黑印记（Decal）数量
var BOMB_EXPLODE_NOISE: float = 120.0 # 普通炸弹爆炸发出的巨大动静值（显著加快破案进度）
var HITSTOP_BOMB_DURATION: float = 0.06 # 普通炸弹爆炸的顿帧真实时长（秒）
var SHAKE_TRAUMA_BOMB: float = 0.78 # 普通炸弹爆炸增加的镜头震动 trauma
var GAS_CANISTER_MAX_HP: int = 2 # 车库煤气罐架子最大血量
var DYNAMITE_CRATE_MAX_HP: int = 2 # 工地板房炸药箱最大血量
var EXPLOSIVE_MELEE_FUSE: float = 0.45 # 煤气罐/炸药箱被近战砸破后引爆前的短促嘶嘶引信时长（秒）
var CAR_BURN_DURATION: float = 2.0 # 汽车被打到 0 血后冒烟着火到爆炸的等待时长（秒）
var CAR_EXPLODE_RADIUS: float = 4.5 # 汽车大爆炸半径（米）
var CAR_EXPLODE_BRICK_BREAK_RADIUS: float = 2.8 # 汽车大爆炸能直接炸碎砖墙的中心半径（米）
var CAR_EXPLODE_POLICE_STUN: float = 2.5 # 汽车大爆炸炸飞警察造成的眩晕时长（秒）
var CAR_EXPLODE_NOISE: float = 180.0 # 汽车大爆炸发出的超大动静值
var HITSTOP_CAR_EXPLODE_DURATION: float = 0.09 # 汽车大爆炸的顿帧真实时长（秒）
var SHAKE_TRAUMA_CAR_EXPLODE: float = 1.0 # 汽车大爆炸增加的镜头震动 trauma
var CAR_FLIP_UP_SPEED: float = 9.5 # 汽车爆炸时翻飞起来的焦黑车身向上初速度（米/秒）

# === M3-2 炸弹跳、空中移动与落地砸地 ===
var PLAYER_AIR_GRAVITY: float = 22.0 # 玩家炸弹跳腾空期间的重力加速度（米/秒²，干脆不飘）
var PLAYER_AIR_CONTROL_RATIO: float = 0.30 # 玩家在空中用 WASD 微调方向的操控比例（相对地面加速度）
var BOMB_JUMP_CLOSE_DIST: float = 0.55 # 视为贴身最近起跳的距离阈值（米，覆盖 Q 脚下 0.4m）
var BOMB_JUMP_HEIGHT_MAX: float = 5.0 # 贴身炸弹跳的顶点高度（米，轻松越过 2.6m 墙）
var BOMB_JUMP_HEIGHT_MIN: float = 1.5 # 爆炸半径边缘被掀起时的顶点高度（米）
var BOMB_JUMP_DIST_MAX: float = 10.0 # 贴身炸弹跳的水平飞行总距离（米）
var BOMB_JUMP_DIST_MIN: float = 3.0 # 爆炸半径边缘被推飞的水平总距离（米）
var BOMB_SELF_DAMAGE_CLOSE: int = 15 # 爆炸中心近距离对玩家自身造成的自伤血量
var BOMB_SELF_DAMAGE_MID: int = 8 # 爆炸中距离对玩家自身造成的自伤血量
var BOMB_SELF_DAMAGE_EDGE: int = 3 # 爆炸边缘对玩家自身造成的自伤血量
var BOMB_JUMP_SLAM_RADIUS: float = 2.5 # 炸弹跳落地砸地波及家具与警察的半径（米）
var BOMB_JUMP_SLAM_DAMAGE: int = 3 # 炸弹跳落地砸地对半径内家具造成的伤害
var BOMB_JUMP_SLAM_POLICE_STUN: float = 1.0 # 炸弹跳落地掀翻半径内警察的眩晕时长（秒）
var BOMB_JUMP_LAND_IFRAME: float = 0.30 # 炸弹跳落地后给予玩家的短暂无敌时长（秒）
var BOMB_JUMP_LAND_NOISE: float = 38.0 # 炸弹跳重重落地发出的动静值
var HITSTOP_LAND_SLAM_DURATION: float = 0.04 # 炸弹跳落地砸地的顿帧真实时长（秒）
var SHAKE_TRAUMA_LAND_SLAM: float = 0.48 # 炸弹跳落地砸地增加的镜头震动 trauma
var CAMERA_AIR_EXTRA_DIST: float = 4.5 # 玩家炸弹跳腾空时镜头额外拉远的距离（米）
var CAMERA_AIR_SMOOTH_SPEED: float = 4.2 # 玩家腾空时镜头跟得更松的平滑插值速度

# === M3-2 炸弹自动演示（--autoplay=bomb） ===
var AUTOPLAY_BOMB_MAX_DURATION: float = 120.0 # 炸弹自动演示最长运行时间（秒）
var AUTOPLAY_BOMB_LOG_INTERVAL: float = 10.0 # 炸弹自动演示控制台状态打印间隔（秒）

# === M3-3 碎卡掉落、吸附与卡槽 ===
var SHARD_DROP_CHANCE_NORMAL: float = 0.72 # 普通家具/物件砸碎时掉落卡牌碎片的概率（0~1）
var SHARD_DROP_CHANCE_BIG: float = 1.0 # 大件/车辆/可爆物砸碎时掉落卡牌碎片的概率（0~1）
var SHARD_DROP_CHANCE_WALL: float = 0.35 # 墙板砸碎时掉落卡牌碎片的概率（0~1）
var SHARD_SAFE_DROP_COUNT: int = 3 # 砸开老板保险柜必定掉落的卡牌碎片数量
var SHARD_MAGNET_RADIUS: float = 5.5 # 玩家自动吸附卡牌碎片的基础半径（米）
var SHARD_PICKUP_COMBO_WINDOW: float = 0.6 # 连续拾取碎片音调逐级升高的时间窗口（秒）
var SHARD_PICKUP_PITCH_STEP: float = 0.085 # 连续拾取碎片时每次升高的音调步长
var SHARD_PICKUP_PITCH_MAX: float = 1.95 # 连续拾取碎片时的音调上限
var CARD_SLOT_CAPACITY: int = 6 # 攒满多少片碎片后自动合成开一张塔罗牌
var CARD_COST_GROWTH: float = 0.15 # 画中世界：每开过一张牌，下一张要的碎片多这么多倍（开过 20 张时一格要 4 片）
var CARD_COST_MAX: float = 9.0 # 一格最多要几片
var CARD_SLOT_FULL_DELAY: float = 0.28 # 卡槽攒满后原地发光抖动多久再弹出 3D 卡牌（秒）

# === M3-3 塔罗牌稀有度、属性加成与逆位诅咒 ===
var CARD_RARITY_WEIGHTS: Array[float] = [50.0, 25.0, 15.0, 7.0, 3.0] # 白/绿/蓝/紫/金稀有度抽卡权重
var CARD_NORMAL_SLOWMO_DURATION: float = 0.30 # 普通开牌（白/绿/蓝/紫）触发的慢动作真实时长（秒）
var CARD_GOLD_SLOWMO_DURATION: float = 0.80 # 金卡开牌触发的加长慢动作真实时长（秒）
var CARD_REVERSED_ENABLED: bool = true # 是否启用紫卡与金卡的逆位赌博机制
var CARD_REVERSED_CHANCE: float = 0.25 # 紫卡与金卡开出逆位的概率（0~1）
var CARD_REVERSED_EFFECT_MULT: float = 2.0 # 逆位牌的点数倍率（×2）
var CARD_CURSE_SEC: float = 60.0 # 逆位诅咒持续时间（秒），到点自动解除
var CURSE_POLICE_DAMAGE_ADD: float = 0.30 # 逆位诅咒：警察伤害增加比例（+30%）
var CURSE_INVESTIGATION_SPEED_ADD: float = 0.20 # 逆位诅咒：破案进度增速增加比例（+20%）
var CURSE_CONFISCATE_RATIO_ADD: float = 0.15 # 逆位诅咒：被抓时没收比例增加值（+15%）
var CURSE_POLICE_TOUCH_GOLD_LOSS: int = 50 # 逆位诅咒：碰到警察至少掉的现金
var CURSE_POLICE_TOUCH_GOLD_RATIO: float = 0.02 # 逆位诅咒：碰到警察掉身上现金的比例
var CURSE_POLICE_TOUCH_COOLDOWN: float = 1.0 # 逆位诅咒：碰到警察掉钱的防抖冷却（秒）

# === M3-3 三选一 Roguelite 道具数值 ===
var ITEM_CHOICE_COUNT: int = 3 # 每次三选一弹出的候选道具数量
var ITEM_SHRAPNEL_CHANCE: float = 0.25 # 弹片玻璃：任何家具砸碎时迸出弹片的概率（25%）
var ITEM_SHRAPNEL_RADIUS: float = 3.0 # 弹片玻璃：碎片迸射伤害半径（米）
var ITEM_SHRAPNEL_FURNITURE_DAMAGE: int = 2 # 弹片玻璃：碎片对 3m 内家具与警察造成的基础伤害
var ITEM_SHRAPNEL_POLICE_STUN: float = 0.6 # 弹片玻璃：碎片击中警察造成的眩晕时长（秒，受控制递减影响）
var ITEM_BLAST_DIVIDEND_MULT: float = 2.0 # 爆破分红：爆炸砸碎物件的金币倍率（×2）
var ITEM_EYE_FOR_EYE_FUSE: float = 0.5 # 以牙还牙：脚下自动落下的免自伤炸弹引信时长（秒）
var ITEM_EYE_FOR_EYE_COOLDOWN: float = 4.0 # 以牙还牙：受伤或完美闪避触发的冷却时间（秒）
var ITEM_IRON_SHOULDER_CD_MULT: float = 0.80 # 铁肩：冲撞冷却倍率（−20%）
var ITEM_IRON_SHOULDER_DAMAGE_ADD: int = 2 # 铁肩：冲撞对墙与家具伤害固定增加值（+2，不加到警察伤害）
var ITEM_IRON_SHOULDER_POLICE_DAMAGE: int = 2 # 铁肩：冲撞命中警察造成的基础伤害
var ITEM_IRON_SHOULDER_POLICE_STUN: float = 0.8 # 铁肩：冲撞命中警察造成的眩晕时长（秒）
var ITEM_IRON_SHOULDER_POLICE_KNOCKBACK_DIST: float = 2.6 # 铁肩：冲撞撞飞警察的目标距离（米）
var ITEM_IRON_SHOULDER_POLICE_KNOCKBACK_SPEED: float = 12.5 # 铁肩：冲撞撞飞警察的水平初速度（米/秒）
var ITEM_DEMOLITION_WALL_MULT: int = 3 # 拆迁队：对墙板伤害倍率（×3）
var ITEM_DASH_DETONATE_RADIUS: float = 2.0 # 冲撞引爆：冲撞撞墙原地小爆炸的基础半径（米）
var ITEM_SPRING_BOOTS_DIST_MULT: float = 1.30 # 弹簧鞋：炸弹跳水平距离倍率（+30%）
var ITEM_CASH_SHREDDER_BONUS: int = 30 # 碎钞机旧固定加钱字段（保留兼容）
var ITEM_CASH_SHREDDER_RATIO: float = 0.15 # 碎钞机：每碎一块墙板额外获得的损失值比例（+15%）
var ITEM_GREEDY_STEP_CASH: int = 10000 # 贪得无厌：每携带多少现金触发一档移速加成（¥10000，带满 10 万才封顶）
var ITEM_GREEDY_SPEED_PER_STEP: float = 0.03 # 贪得无厌：每档移速加成比例（+3%）
var ITEM_GREEDY_SPEED_MAX: float = 0.30 # 贪得无厌：移速加成上限（+30%）
var ITEM_CLUSTER_COUNT: int = 3 # 集束炸弹：主炸弹爆炸后分裂出的小炸弹数量
var ITEM_CLUSTER_RADIUS_MULT: float = 0.50 # 集束炸弹：分裂小炸弹的爆炸半径比例（减半）
var ITEM_CLUSTER_FUSE: float = 0.55 # 集束炸弹：分裂小炸弹的引信时长（秒）
var ITEM_MAGNET_RANGE_MULT: float = 2.0 # 磁铁：碎片与补给吸附范围倍率（×2）
var ITEM_MAGNET_DROP_RATE_MULT: float = 1.5 # 磁铁：卡牌碎片掉率倍率（+50%）
var ITEM_AMMO_POUCH_MAX_ADD: int = 3 # 弹药袋：炸弹携带上限增加数量（+3）
var ITEM_AMMO_POUCH_IMMEDIATE_ADD: int = 2 # 弹药袋：获得时立即补充的炸弹数量（+2）
var ITEM_CICADA_RESTORE_HP: int = 30 # 金蝉脱壳：一次性挣脱后恢复到的血量
var ITEM_CICADA_KNOCKBACK_RADIUS: float = 7.5 # 金蝉脱壳：挣脱时掀飞周围警察的半径（米）
var ITEM_CICADA_IFRAME: float = 1.2 # 金蝉脱壳：挣脱后给予玩家的短暂无敌时长（秒）
var ITEM_SIREN_JAMMER_REDUCE: float = 0.20 # 警笛干扰旧配置字段（保留兼容）
var ITEM_SIREN_JAMMER_REINFORCE_ADD: float = 0.20 # 警笛干扰：警方增援间隔延长比例（+20%）
var INVESTIGATION_RATE_MIN_MULT: float = 0.25 # 破案进度增速最低倍率下限

# === M3-3 碎卡与道具自动演示（--autoplay=cards） ===
var AUTOPLAY_CARDS_MAX_DURATION: float = 150.0 # 碎卡与道具自动演示最长运行时间（秒）
var AUTOPLAY_CARDS_LOG_INTERVAL: float = 10.0 # 碎卡与道具自动演示控制台日志打印间隔（秒）
var AUTOPLAY_CARDS_TARGET_COUNT: int = 3 # 自动演示至少开出的塔罗牌张数

# === M3-4 破案进度第 4、5 格与没收比例 ===
var INVESTIGATION_STAGE_4_COST: float = 175.0 # 第4阶段（身份确认）填满所需进度值
var INVESTIGATION_STAGE_5_COST: float = 200.0 # 第5阶段（通缉令）填满所需进度值
var INVESTIGATION_FAST_MULT: float = 4.0 # 命令行 --fast-investigation 开启时的破案进度增速倍率
var CAUGHT_KEEP_RATIO_STAGE_4: float = 0.20 # 第4格完成后被抓保留比例（没收80%）
var CAUGHT_KEEP_RATIO_STAGE_5: float = 0.10 # 第5格完成后被抓保留比例（没收90%）

# === M3-4 持枪特警、慢速子弹与弹反 ===
var POLICE_SWAT_SPEED: float = 3.5 # 持枪特警移动速度（米/秒）
var POLICE_SWAT_SIGHT_RANGE: float = 13.5 # 特警视觉探测距离（米）
var POLICE_SWAT_SIGHT_HALF_DEG: float = 52.0 # 特警视野半角（度）
var SWAT_PREFERRED_DIST_MIN: float = 6.0 # 特警保持交火的最小理想距离（米）
var SWAT_PREFERRED_DIST_MAX: float = 9.0 # 特警保持交火的最大理想距离（米）
var SWAT_AIM_DURATION: float = 0.6 # 特警开枪前红色瞄准线预警时长（秒）
var SWAT_SHOT_INTERVAL: float = 0.45 # 特警连发单弹之间的间隔（秒）
var SWAT_MAG_SIZE: int = 3 # 特警弹匣容量（每打3发换弹）
var SWAT_RELOAD_DURATION: float = 2.0 # 特警换弹破绽时长（秒）
var SWAT_BULLET_DAMAGE: int = 10 # 敌方子弹命中玩家扣除的血量
var BULLET_SPEED: float = 12.0 # 敌方慢速子弹飞行速度（米/秒）
var BULLET_LIFETIME: float = 3.2 # 子弹最大存在时长（秒）
var BULLET_BREAKABLE_DAMAGE: int = 1 # 敌方子弹打中家具造成的基础伤害
var BULLET_WALL_DAMAGE: int = 1 # 敌方子弹打中墙板造成的基础伤害
var PARRY_SPEED_MULT: float = 1.8 # 弹反后金色子弹的速度倍率
var PARRY_PERFECT_DIST: float = 1.0 # 触发完美弹反的最大弹距阈值（米）
var PARRY_PERFECT_SLOWMO_DURATION: float = 0.4 # 完美弹反触发的慢镜头真实时长（秒）
var PARRY_PERFECT_BONUS_CASH: int = 100 # 完美弹反额外奖励现金（¥100）
var PARRY_POLICE_STUN: float = 2.5 # 弹反金色子弹打中警察造成的眩晕时长（秒）
var PARRY_POLICE_KNOCKBACK_DIST: float = 4.2 # 弹反子弹打中警察的击退距离（米）
var PARRY_POLICE_KNOCKBACK_SPEED: float = 15.0 # 弹反子弹打中警察的击退初速度（米/秒）
var PARRY_BREAKABLE_DAMAGE: int = 5 # 弹反子弹打中家具造成的大伤害
var PARRY_WALL_DAMAGE: int = 4 # 弹反子弹打中墙板造成的大伤害
var HITSTOP_PARRY_DURATION: float = 0.045 # 普通弹反顿帧真实时长（秒）
var HITSTOP_PERFECT_PARRY_DURATION: float = 0.085 # 完美弹反顿帧真实时长（秒）

# === M3-4 防暴队 ===
var POLICE_RIOT_SPEED: float = 2.8 # 防暴队推进移动速度（米/秒，比巡警慢）
var POLICE_RIOT_DAMAGE: int = 12 # 防暴队近战盾击扣除玩家血量
var POLICE_RIOT_ATTACK_CD: float = 1.35 # 防暴队攻击冷却时长（秒）
var POLICE_RIOT_WINDUP: float = 0.32 # 防暴队近战盾击前摇预警时长（秒）
var POLICE_RIOT_SIGHT_RANGE: float = 9.0 # 防暴队视觉探测距离（米）
var POLICE_RIOT_SIGHT_HALF_DEG: float = 45.0 # 防暴队视野半角（度）
var RIOT_SHIELD_HALF_ANGLE_DEG: float = 68.0 # 防暴盾正面格挡覆盖半角（度）
var RIOT_FORMATION_SPACING: float = 1.45 # 防暴队横排推进的间距（米）
var RIOT_BLOCK_BOUNCE_DIST: float = 0.95 # 玩家挥击或冲撞被防暴盾挡住时弹开距离（米）
var RIOT_BLOCK_BOUNCE_DURATION: float = 0.16 # 玩家被防暴盾弹开的持续时长（秒）

# === M3-4 装甲车（坦克） ===
var TANK_MAX_HP: int = 400 # 装甲车最大血量
var TANK_SPEED: float = 4.4 # 装甲车追击移动速度（米/秒）
var TANK_TURN_SPEED: float = 2.4 # 装甲车车身转向速度（弧度/秒）
var TANK_TURRET_TURN_SPEED: float = 4.2 # 装甲车炮塔转向速度（弧度/秒）
var TANK_RAM_DAMAGE: int = 25 # 装甲车冲撞命中玩家基础扣血
var TANK_RAM_DAMAGE_CAP: int = 32 # 装甲车单次冲撞对玩家的最高伤害上限（防止后期倍率叠加秒杀）
var TANK_RAM_COOLDOWN: float = 2.2 # 装甲车连续冲撞玩家的冷却防抖（秒，防止贴身连续碾压）
var TANK_RAM_POST_SLOW_SEC: float = 0.65 # 装甲车撞中玩家后短暂减速时长（秒，给玩家脱身窗口）
var TANK_RAM_KNOCKBACK_DIST: float = 4.2 # 装甲车撞飞玩家的水平推距（米）
var TANK_FIRE_INTERVAL: float = 5.5 # 装甲车开炮冷却间隔（秒）
var TANK_SHELL_WARN_DURATION: float = 1.2 # 装甲车开炮前地上红色预警圈时长（秒）
var TANK_SHELL_SPEED: float = 14.0 # 坦克炮弹可见飞行速度（米/秒，可弹反）
var TANK_SHELL_BLAST_RADIUS: float = 2.5 # 坦克炮弹爆炸半径（米）
var TANK_SHELL_PLAYER_DAMAGE: int = 20 # 坦克炮弹爆炸对玩家造成的基础伤害
var TANK_SHELL_DAMAGE_CAP: int = 30 # 坦克炮弹单发对玩家的最高伤害上限
var PLAYER_HEAVY_HURT_IFRAME: float = 0.6 # 玩家承受重击（≥18 伤）后的保护无敌窗口（秒）
var TANK_BOMB_DAMAGE: int = 25 # 玩家普通炸弹对装甲车造成的伤害
var TANK_CAR_GAS_DAMAGE: int = 40 # 汽车或煤气罐爆炸对装甲车造成的伤害
var TANK_PARRY_SHELL_DAMAGE: int = 35 # 弹反炮弹打回装甲车造成的伤害
var TANK_DESTROY_REWARD: int = 3000 # 打爆装甲车掉落的现金奖励（¥3000）
var TANK_DESTROY_REGRESS_STAGES: int = 1 # 打爆装甲车使破案进度倒退的格数
var TANK_RESPAWN_COOLDOWN: float = 40.0 # 装甲车被打爆后多少秒内不会再来（秒）
var TANK_SPAWN_DELAY_STAGE_5: float = 2.5 # 第5格通缉令完成后装甲车进场延迟（秒）

# === M3-4 直升机 ===
var HELI_MAX_HP: int = 400 # 直升机最大血量
var HELI_SPAWN_DELAY_AFTER_TANK: float = 20.0 # 装甲车进场后多少秒直升机到场（秒）
var HELI_HOVER_HEIGHT: float = 5.0 # 直升机盘旋离地高度（米）
var HELI_FOLLOW_SPEED: float = 5.2 # 直升机空中盘旋跟随速度（米/秒）
var HELI_ORBIT_RADIUS: float = 3.2 # 直升机在玩家头顶盘旋半径（米）
var HELI_LIGHT_RADIUS: float = 2.8 # 直升机探照灯地面光圈半径（米）
var HELI_LIGHT_TRACK_SPEED: float = 3.2 # 探照灯地面光圈缓慢追踪玩家的速度（米/秒）
var HELI_LIGHT_INVESTIGATION_RATE: float = 22.0 # 玩家在探照灯光圈内时每秒增加的破案进度
var HELI_MG_INTERVAL: float = 8.0 # 直升机机枪扫射轮次间隔（秒）
var HELI_MG_BURST_COUNT: int = 3 # 直升机每轮机枪扫射发射的子弹数
var HELI_MG_AIM_FIRST: float = 0.6 # 直升机扫射首发前的红线瞄准时长（秒）
var HELI_MG_AIM_NEXT: float = 0.35 # 直升机扫射后续每发前的红线瞄准时长（秒）
var HELI_RAM_RADIUS: float = 2.0 # 玩家炸弹跳空中撞击直升机的判定半径（米）
var HELI_BOMB_JUMP_RAM_DAMAGE: int = 50 # 炸弹跳飞上去撞直升机造成的伤害
var HELI_AIR_BOMB_DAMAGE: int = 30 # 空中扔炸弹炸中直升机造成的伤害
var HELI_PARRY_BULLET_DAMAGE: int = 10 # 弹反子弹打中直升机造成的伤害
var HELI_CRASH_WALL_RADIUS: float = 5.0 # 直升机坠毁爆炸震碎墙板的半径（米）
var HELI_DESTROY_REWARD: int = 6000 # 打爆直升机掉落的现金奖励（¥6000）
var HELI_DESTROY_REGRESS_STAGES: int = 2 # 打爆直升机使破案进度倒退的格数

# === M3-4 高级警力自动演示（--autoplay=police） ===
var AUTOPLAY_POLICE_MAX_DURATION: float = 200.0 # 高级警力自动演示最长运行时间（秒）
var AUTOPLAY_POLICE_LOG_INTERVAL: float = 10.0 # 高级警力自动演示控制台日志打印间隔（秒）

# === M4-1 开放大地图（210m×150m，3×3 街区）与分块导航性能 ===
var CITY_HALF_WIDTH: float = 105.0 # 开放大地图 X 轴半宽（米，总宽 210m）
var CITY_HALF_DEPTH: float = 75.0 # 开放大地图 Z 轴半深（米，总深 150m）
var CITY_GRID_COLS: int = 3 # 开放大地图横向街区分块列数（3×3）
var CITY_GRID_ROWS: int = 3 # 开放大地图纵向街区分块行数（3×3）
var CITY_CHUNK_WIDTH: float = 70.0 # 单个街区分块宽度（米）
var CITY_CHUNK_DEPTH: float = 50.0 # 单个街区分块进深（米）
var CITY_ROAD_WIDTH: float = 9.0 # 街区之间十字主干道宽度（米）
var CITY_CENTER_ROAD_WIDTH: float = 7.5 # 中央街区十字路口道路宽度（米）
var CITY_CAMERA_CLAMP_X: float = 95.0 # 开放大地图镜头聚焦点 X 半宽限制（米）
var CITY_CAMERA_CLAMP_Z: float = 65.0 # 开放大地图镜头聚焦点 Z 半深限制（米）
var NAV_CHUNK_BORDER_SIZE: float = 0.60 # 分块导航网格边缘解析留边宽度（米，0.15 的整数倍保证边缘无缝贴合）
var NAV_EDGE_CONNECTION_MARGIN: float = 0.50 # NavigationServer3D 自动连接相邻分块边缘的容差（米）
var FAR_CULL_DIST: float = 60.0 # 距玩家超过该距离的楼灯关闭、远距对象降低开销（米）
var POLICE_DESPAWN_DIST: float = 78.0 # 警察距玩家超过该距离时自动回收名额以便在附近重新刷出（米）
var POLICE_CAR_CLEANUP_DIST: float = 68.0 # 警车距玩家超过该距离时自动清理以维持帧率（米）
var POLICE_SPRITE_REDRAW_INTERVAL: float = 0.05 # 警察纸片人 SubViewport 重绘节流间隔（秒，20Hz 保同屏 30 警帧率）
var FUEL_PUMP_MAX_HP: int = 2 # 加油站油泵最大血量
var FUEL_PUMP_EXPLODE_RADIUS: float = 5.6 # 加油站油泵爆炸半径（米，比普通炸弹和汽车更大）
var FUEL_PUMP_FUSE: float = 0.35 # 加油站油泵被打爆后的短促引爆引信时长（秒）
var WOOD_CRATE_MAX_HP: int = 2 # 仓库木箱最大血量

# === M4-1 警察可消灭、血量、掉落与补给 ===
var POLICE_GUARD_HP: int = 4 # 保安基础血量
var POLICE_PATROL_HP: int = 6 # 巡警基础血量
var POLICE_DOG_HP: int = 3 # 警犬基础血量
var POLICE_SWAT_HP: int = 9 # 持枪特警基础血量
var POLICE_RIOT_HP: int = 15 # 防暴警基础血量
var POLICE_STUN_DR_WINDOW: float = 6.0 # 警察控制递减统计时间窗口（秒）
var POLICE_STUN_DR_SECOND_MULT: float = 0.50 # 警察窗口内第 2 次被眩晕时的时长倍率（50%）
var POLICE_STUN_DR_IMMUNE_COUNT: int = 3 # 警察窗口内第几次受控时触发霸体
var POLICE_STUN_IMMUNE_DURATION: float = 2.5 # 警察触发霸体后的免控免击退时长（秒）
const POLICE_SUPER_ARMOR_POPUP_GAP_MS: int = 1200 # “霸体!”飘字全场最短间隔（毫秒）
var PLAYER_DASH_POLICE_DAMAGE: int = 0 # 玩家基础空格冲撞命中警察的伤害（无铁肩为 0）
var BOMB_POLICE_DAMAGE_MAX: int = 10 # 普通爆炸中心对警察造成的最大伤害
var BOMB_POLICE_DAMAGE_MIN: int = 4 # 普通爆炸边缘对警察造成的最小伤害
var BOMB_JUMP_SLAM_POLICE_DAMAGE: int = 3 # 炸弹跳落地砸地对半径内警察造成的伤害
var PARRY_POLICE_DAMAGE: int = 8 # 弹反金色子弹命中警察造成的伤害
var POLICE_FURNITURE_DAMAGE_MULT: float = 1.0 # 撞飞/倒塌家具砸中警察的速度换算伤害系数
var POLICE_DEATH_FADE_DURATION: float = 0.8 # 警察血量归零倒地后淡出消失的总时长（秒）
var POLICE_KILL_CASH_GUARD: int = 45 # 消灭保安掉落基础现金
var POLICE_KILL_CASH_PATROL: int = 70 # 消灭巡警掉落基础现金
var POLICE_KILL_CASH_DOG: int = 60 # 消灭警犬掉落基础现金
var POLICE_KILL_CASH_SWAT: int = 115 # 消灭特警掉落基础现金
var POLICE_KILL_CASH_RIOT: int = 165 # 消灭防暴警掉落基础现金
var POLICE_SHARD_DROP_CHANCE: float = 0.90 # 消灭警察掉落卡牌碎片的概率（高于砸家具）
var POLICE_MEDKIT_DROP_CHANCE: float = 0.14 # 消灭警察掉落急救包补给的概率（0~1）
var POLICE_BOMB_DROP_CHANCE: float = 0.12 # 消灭警察掉落炸弹补给的概率（0~1）
var VENDING_MEDKIT_DROP_CHANCE: float = 0.35 # 自动售货机砸开掉落急救包的概率（0~1）
var FURNITURE_SUPPLY_DROP_CHANCE: float = 0.12 # 部分家具砸碎掉落补给（急救包或炸弹）的概率（0~1）
var MEDKIT_HEAL_AMOUNT: int = 20 # 拾取急救包恢复的血量
var PICKUP_MAGNET_RADIUS: float = 5.5 # 地面钱与补给可拾取物自动吸附的基础半径（米）

# === M4-1 通缉等级无限递增、兵种解锁与 Boss 周期 ===
var WANTED_BASE_COST: float = 120.0 # 通缉升级旧基数（同步为 Lv.1 基础值）
var WANTED_COST_PER_LEVEL: float = 55.0 # 通缉升级旧步长（同步为第一段步长）
var WANTED_COST_T1_BASE: float = 120.0 # 通缉 Lv.1~5 升级所需基础进度值
var WANTED_COST_T1_STEP: float = 55.0 # 通缉 Lv.1~5 每升一级增加的进度值
var WANTED_COST_T2_START_LV: int = 6 # 通缉第二分段起始等级（Lv.6）
var WANTED_COST_T2_BASE: float = 380.0 # 通缉 Lv.6~15 升级所需基础进度值
var WANTED_COST_T2_STEP: float = 85.0 # 通缉 Lv.6~15 每升一级增加的进度值
var WANTED_COST_T3_START_LV: int = 16 # 通缉第三分段起始等级（Lv.16）
var WANTED_COST_T3_BASE: float = 1230.0 # 通缉 Lv.16 起升级所需基础进度值
var WANTED_COST_T3_STEP: float = 110.0 # 通缉 Lv.16 起每升一级增加的进度值
var WANTED_SIGHT_RATE_CAP: float = 6.0 # 所有警察目击叠加带来的通缉增速每秒上限（直升机探照灯另算）
var WANTED_NOISE_TO_PROGRESS: float = 0.06 # 破坏动静换算为通缉进度的系数
var WANTED_PASSIVE_RATE: float = 1.8 # 通缉进度每秒自然增长值
var WANTED_FAST_MULT: float = 4.0 # 命令行 --fast-wanted 开启时的通缉进度增速倍率
var WANTED_CAMERA_DESTROY_REDUCE: float = 28.0 # 砸碎监控摄像头使当前通缉进度倒退的值（不能降级）
var WANTED_STAT_GROWTH_PER_LEVEL: float = 0.08 # 旧复利成长系数（保留兼容，平衡3改用下方分离公式）
var POLICE_HP_LINEAR_PER_LV: float = 0.11 # 警察血量线性成长系数（1 + 0.11*(lv-1) + 0.0115*(lv-1)²）
var POLICE_HP_QUAD_PER_LV: float = 0.0115 # 警察血量二次成长系数（中后期匹配武器进化与塔罗叠伤）
var POLICE_DMG_LINEAR_PER_LV: float = 0.06 # 警察伤害线性成长系数（1 + 0.06*(lv-1)）
var POLICE_BASE_MAX_COUNT: int = 6 # 通缉 Lv.1 时场上警察数量基础上限
var POLICE_MAX_COUNT_PER_LEVEL: int = 1 # 旧整数步长字段（保留兼容，改用下方浮点步长 1.5）
var POLICE_MAX_COUNT_PER_LEVEL_F: float = 1.5 # 通缉每升一级增加的场上警察上限步长（向下取整）
var POLICE_MAX_COUNT_CAP: int = 30 # 场上警察数量的总上限（30）
var WANTED_UNLOCK_GUARD: int = 1 # 保安解锁通缉等级
var WANTED_UNLOCK_PATROL: int = 2 # 巡警解锁通缉等级
var WANTED_UNLOCK_DOG: int = 3 # 警犬解锁通缉等级
var WANTED_UNLOCK_SWAT: int = 5 # 持枪特警解锁通缉等级
var WANTED_UNLOCK_RIOT: int = 6 # 防暴队提前至 Lv.6 解锁
var WANTED_KILL_SCORE_GUARD: float = 6.0 # 消灭保安获得的通缉进度分
var WANTED_KILL_SCORE_PATROL: float = 8.7 # 消灭巡警获得的通缉进度分
var WANTED_KILL_SCORE_DOG: float = 7.3 # 消灭警犬获得的通缉进度分
var WANTED_KILL_SCORE_SWAT: float = 13.3 # 消灭持枪特警获得的通缉进度分
var WANTED_KILL_SCORE_RIOT: float = 18.3 # 消灭防暴警获得的通缉进度分
var WANTED_KILL_SCORE_TANK: float = 120.0 # 击毁装甲车 Boss 获得的通缉进度分
var WANTED_KILL_SCORE_HELI: float = 160.0 # 击落直升机 Boss 获得的通缉进度分
var WANTED_BOSS_TANK_LEVEL: int = 7 # 装甲车 Boss 延后至 Lv.7 解锁
var WANTED_BOSS_TANK_INTERVAL: float = 180.0 # 装甲车 Boss 周期出现间隔（秒，3 分钟）
var WANTED_BOSS_HELI_LEVEL: int = 11 # 直升机 Boss 延后至 Lv.11 解锁
var WANTED_BOSS_HELI_INTERVAL: float = 240.0 # 直升机 Boss 周期出现间隔（秒，4 分钟）
var WANTED_BOSS_MECH_LEVEL: int = 15 # 警用机甲 Boss 解锁通缉等级（首次空投后加入轮换）
var WANTED_KILL_SCORE_MECH: float = 400.0 # 击败警用机甲 Boss 获得的通缉进度分
var BOSS_HP_SCALE_PER_LEVEL: float = 0.25 # Boss 超出解锁等级后每级增加 25%
var BOSS_HP_REPEAT_MULT: float = 1.25 # Boss 每重复出场一次的额外血量倍率（×1.25^(n-1)）
var BOSS_TAROT_LEGENDARY_CHANCE: float = 0.30 # 击杀 Boss 保底紫卡以上塔罗牌中开出金卡的概率（0~1）
var ITEM_EXHAUSTED_BONUS_CASH: int = 500 # 道具全拿满后升级改为给予的现金奖励（¥500）
var ITEM_EXHAUSTED_HEAL_HP: int = 30 # 道具全拿满后升级改为恢复的血量（+30）
var POLICE_SPAWN_DIST_MIN: float = 28.0 # 警察在玩家周围马路生成的最小距离（米）
var POLICE_SPAWN_DIST_MAX: float = 40.0 # 警察在玩家周围马路生成的最大距离（米）
var POLICE_FIRST_WAVE_DELAY: float = 3.0 # 开局后首批保安在附近马路进场的延迟（秒）
var POLICE_REINFORCE_CHECK_INTERVAL: float = 2.4 # 补员巡检间隔（秒，保持场上警察数接近上限）
var AUTOPLAY_SURVIVAL_MAX_DURATION: float = 240.0 # M4-1 自动演示最长时长（秒，超时强制结算）
var AUTOPLAY_SURVIVAL_LOG_INTERVAL: float = 10.0 # M4-1 自动演示控制台日志打印间隔（秒）

# === M4-2 混凝土加固墙、承重柱与楼塌 ===
var WALL_CONCRETE_HP: int = 12 # 混凝土墙板血量（红砖墙 2 倍）
var WALL_CONCRETE_NOISE_HIT: float = 22.0 # 混凝土墙受击动静值
var WALL_CONCRETE_NOISE_BREAK: float = 85.0 # 混凝土墙碎裂动静值
var WALL_CONCRETE_DEBRIS_MIN: int = 10 # 混凝土墙碎裂最少灰石块数
var WALL_CONCRETE_DEBRIS_MAX: int = 15 # 混凝土墙碎裂最多灰石块数
var WALL_CONCRETE_LIGHT_HIT_CAP: int = 1 # 普通挥棒打混凝土墙的单次伤害上限（只掉一点血）
var WALL_CONCRETE_HEAVY_THRESHOLD: int = 4 # 判定为高伤害武器的单次伤害阈值（达到后可正常破混凝土）
var PILLAR_SIZE_XZ: float = 0.58 # 房间转角承重方柱截面边长（米）
var PILLAR_BRICK_HP: int = 10 # 砖质承重柱基础血量（高于普通红砖墙板）
var PILLAR_CONCRETE_HP: int = 20 # 混凝土承重柱基础血量（加固后翻倍）
var COLLAPSE_THRESHOLD: float = 0.55 # 建筑承重件被毁比例超过该阈值（55%）触发倒塌
var COLLAPSE_SEVERE_DAMAGE_THRESHOLD: float = 0.30 # 承重件被毁超过该比例（30%）未塌也进入重建计时
var COLLAPSE_WARNING_DURATION: float = 1.2 # 倒塌前预警嘎吱抖动与“要塌了！”提示时长（秒）
var COLLAPSE_FALL_DURATION: float = 1.0 # 屋顶砸下与外墙倒塌演出的持续时长（秒）
var COLLAPSE_SLOWMO_DURATION: float = 0.5 # 楼塌瞬间触发的慢镜头时长（秒）
var COLLAPSE_PLAYER_DAMAGE: int = 40 # 楼塌时玩家仍留在室内扣除的血量
var COLLAPSE_PLAYER_EJECT_DIST: float = 4.5 # 楼塌时把室内玩家弹出到楼外的推距（米）
var COLLAPSE_NOISE: float = 260.0 # 整栋楼倒塌产生的巨大动静值
var COLLAPSE_ROOF_SLAB_MIN: int = 4 # 倒塌时屋顶拆分成的最少大块刚体数量
var COLLAPSE_ROOF_SLAB_MAX: int = 8 # 倒塌时屋顶拆分成的最多大块刚体数量
var COLLAPSE_RUBBLE_SLOW_MULT: float = 0.72 # 玩家走在瓦砾堆上时的移动速度倍率（轻微减速）
var COLLAPSE_FURNITURE_CASH_DROP_RATIO: float = 0.25 # 楼塌自动砸碎家具时额外掉落地面的钱比例

# === M4-2 重建加固、施工工人与建筑守卫 ===
var REBUILD_WAIT_DURATION: float = 60.0 # 楼倒塌、重损或施工被打断后等待施工队到场的时长（秒）
var REBUILD_WORK_DURATION: float = 40.0 # 施工队搭脚手架、起墙、盖顶的完整重建时长（秒）
var REBUILD_FAST_MULT: float = 0.20 # 命令行 --fast-rebuild 时的重建等待与施工时长倍率
var REBUILD_MAX_REINFORCE_LEVEL: int = 3 # 单栋楼重建后可达到的最高加固等级
var REBUILD_FURNITURE_VALUE_MULT_PER_LEVEL: float = 1.5 # 每级加固提升楼内家具估价的倍率（×1.5/级）
var REBUILD_GUARD_LEASH_RADIUS: float = 14.0 # 建筑守卫离开本栋楼边缘的最大追击距离（米，超出即回防）
var WORKER_MAX_HP: int = 3 # 施工工人血量
var WORKER_SPEED: float = 3.0 # 施工工人平时施工走动速度（米/秒）
var WORKER_FLEE_SPEED: float = 5.4 # 施工工人受惊逃跑速度（米/秒）
var WORKER_KILL_LOSS: int = 800 # 打倒施工工人计入的少量损失/赔款

# === M4-2 造成损失估价体系 ===
var LOSS_FURNITURE_MULT: float = 8.0 # 现有家具基础价值换算为财产损失估价的统一倍率
var WALL_PLASTER_LOSS: int = 800 # 单块石膏墙板被毁的损失估价
var WALL_BRICK_LOSS: int = 1600 # 单块砖墙墙板被毁的损失估价
var WALL_METAL_LOSS: int = 2400 # 单块金属墙板被毁的损失估价
var WALL_CONCRETE_LOSS: int = 3600 # 单块混凝土墙板被毁的损失估价
var PILLAR_BRICK_LOSS: int = 2800 # 单根砖质承重柱被毁的损失估价
var PILLAR_CONCRETE_LOSS: int = 5600 # 单根混凝土承重柱被毁的损失估价
var CAR_LOSS: int = 18000 # 停放民用车辆被毁的损失估价
var POLICE_CAR_LOSS: int = 28000 # 警车被毁的损失估价
var TANK_DESTROY_LOSS: int = 180000 # 装甲车被击毁的损失估价
var HELI_DESTROY_LOSS: int = 320000 # 警用直升机坠毁的损失估价
var BUILDING_LOSS_GARAGE: int = 55000 # 车库整栋倒塌额外计入的楼体价值
var BUILDING_LOSS_SHACK: int = 65000 # 工地板房整栋倒塌额外计入的楼体价值
var BUILDING_LOSS_STORE: int = 95000 # 便利店整栋倒塌额外计入的楼体价值
var BUILDING_LOSS_GAS_STATION: int = 120000 # 加油站整栋倒塌额外计入的楼体价值
var BUILDING_LOSS_WAREHOUSE: int = 150000 # 大仓库整栋倒塌额外计入的楼体价值
var BUILDING_LOSS_APARTMENT: int = 220000 # 居民公寓整栋倒塌额外计入的楼体价值
var BUILDING_LOSS_LIBRARY: int = 195000 # 图书馆整栋倒塌额外计入的楼体价值
var BUILDING_LOSS_SCHOOL: int = 230000 # 教学楼整栋倒塌额外计入的楼体价值
var BUILDING_LOSS_BOSS_HOUSE: int = 360000 # 老板的房子整栋倒塌额外计入的楼体价值

# === M4-2 新闻大屏与重大新闻里程碑 ===
var NEWS_SCREEN_COUNT_MIN: int = 3 # 城区最少挂设的新闻大屏数量
var NEWS_SCREEN_COUNT_MAX: int = 4 # 城区最多挂设的新闻大屏数量
var NEWS_SCREEN_HP: int = 5 # 新闻大屏可被砸毁的血量
var NEWS_SCREEN_LOSS: int = 35000 # 砸毁一块新闻大屏计入的损失估价
var NEWS_SCREEN_REFRESH_HZ: float = 8.0 # 新闻大屏演播室 2D 合成每秒刷新帧率（航拍画面已改为开局静态截图）
var NEWS_BREAKING_DURATION: float = 5.0 # 重大新闻在大屏上切红持续时长（秒）
var NEWS_BANNER_DURATION: float = 3.0 # 屏幕顶部 2D 新闻快讯横幅停留时长（秒）
var NEWS_MILESTONES: Array[int] = [100000, 1000000, 10000000] # 触发重大新闻的累计损失里程碑阈值

# === M4-2 倒塌与重建自动演示（--autoplay=collapse） ===
var AUTOPLAY_COLLAPSE_MAX_DURATION: float = 240.0 # M4-2 倒塌自动演示最长时长（秒）
var AUTOPLAY_COLLAPSE_LOG_INTERVAL: float = 10.0 # M4-2 倒塌自动演示控制台日志打印间隔（秒）

# === M4-3 武器系统总配置 ===
var WEAPON_MAX_SLOTS: int = 6 # 玩家最多同时携带的武器数量上限
var WEAPON_MAX_LEVEL: int = 5 # 单把武器最高升级等级（5 级可进化）
var WEAPON_AUTO_ORBIT_RADIUS: float = 0.82 # 自动武器漂浮图标环绕玩家的水平半径（米）
var WEAPON_AUTO_ORBIT_HEIGHT: float = 1.68 # 自动武器漂浮图标的基础离地高度（米）
var WEAPON_AUTO_FLASH_DURATION: float = 0.22 # 自动武器开火时漂浮图标高亮闪烁时长（秒）
var WEAPON_CHOICE_WEIGHT_UPGRADE: float = 0.30 # 三选一：武器升级权重
var WEAPON_CHOICE_WEIGHT_NEW: float = 0.22 # 三选一：新武器权重（满 4 把后为 0）
var WEAPON_CHOICE_WEIGHT_DODGE: float = 0.26 # 三选一：闪避技能树节点权重
var WEAPON_CHOICE_WEIGHT_ITEM: float = 0.22 # 三选一：常规被动道具权重

# === M4-3 12 把武器专属手感与特效参数 ===
var WEAPON_BAT_BLEED_DMG: int = 1 # 钉刺狼牙棒每次流血跳伤
var WEAPON_BAT_BLEED_DURATION: float = 3.0 # 钉刺狼牙棒流血持续时长（秒）
var WEAPON_BAT_BLEED_TICK: float = 0.60 # 钉刺狼牙棒流血伤害间隔（秒）
var WEAPON_BAT_EVO_PARRY_MULT: float = 1.8 # 钉刺狼牙棒弹反判定范围倍率
var WEAPON_SLEDGE_WALL_MULT: float = 3.0 # 大锤对墙板与承重柱的伤害倍率（×3）
var WEAPON_SLEDGE_LV5_WALL_MULT: float = 4.0 # 大锤 5 级对墙板与承重柱的伤害倍率（×4）
var WEAPON_SLEDGE_FISSURE_LENGTH: float = 3.8 # 大锤 3 级砸地裂缝向前延伸长度（米）
var WEAPON_SLEDGE_QUAKE_RADIUS: float = 5.2 # 拆迁锤每第 3 下地震波半径（米）
var WEAPON_CHAINSAW_BURST_TIME: float = 0.48 # 多近战轮换时电锯每次轮到持续锯削的时间窗口（秒）
var WEAPON_CHAINSAW_WALL_MULT: float = 2.6 # 电锯对墙板与承重柱的伤害倍率
var WEAPON_CHAINSAW_TURBO_MAX_BONUS: float = 0.40 # 电锯 3 级持续锯削最高攻速加成比例
var WEAPON_KATANA_CRIT_MULT: float = 2.0 # 武士刀暴击伤害倍率
var WEAPON_KATANA_LV5_MULT: float = 1.35 # 武士刀 5 级燕返双斩伤害倍率
var WEAPON_KATANA_WAVE_SPEED: float = 20.0 # 村雨进化剑气飞行速度（米/秒）
var WEAPON_KATANA_WAVE_RANGE: float = 11.5 # 村雨进化剑气最大飞行距离（米）
var WEAPON_FLAIL_SPEEDUP_STEP: float = 0.14 # 链枷每次连续甩击缩短冷却的比例步长
var WEAPON_FLAIL_MAX_SPEED_MULT: float = 2.0 # 链枷连续甩击最高攻速倍率（×2）
var WEAPON_FLAIL_COMBO_TIMEOUT: float = 1.35 # 链枷停止甩击后层数重置的超时时长（秒）
var WEAPON_FLAIL_EVO_HOOK_RADIUS: float = 6.8 # 流星锤进化外圈勾拽警察的最大半径（米）
var WEAPON_PAN_PARRY_RANGE_MULT: float = 2.0 # 平底锅弹反判定距离与角度倍率（×2）
var WEAPON_NAIL_SPEED: float = 26.0 # 钉枪钉子飞行速度（米/秒）
var WEAPON_NAIL_RANGE: float = 15.0 # 钉枪最大射程（米）
var WEAPON_NAIL_PIN_CHANCE: float = 0.30 # 钉枪基础把警察钉在墙上的概率（0~1）
var WEAPON_NAIL_PIN_DURATION: float = 1.0 # 钉枪把警察钉在墙上的基础时长（秒）
var WEAPON_NAIL_WALL_CHECK_DIST: float = 2.8 # 钉枪判定警察身后是否有墙的探测距离（米）
var WEAPON_NAIL_SCATTER_COUNT: int = 4 # 霰钉进化撞墙后散射出的小钉子数量
var WEAPON_SHOTGUN_PELLETS: int = 6 # 霰弹枪基础单次发射弹丸数（6 发扇形）
var WEAPON_SHOTGUN_LV3_PELLETS: int = 8 # 霰弹枪 3 级单次发射弹丸数
var WEAPON_SHOTGUN_SPREAD_DEG: float = 42.0 # 霰弹枪扇形总散射角度（度）
var WEAPON_SHOTGUN_SPEED: float = 24.0 # 霰弹枪弹丸飞行速度（米/秒）
var WEAPON_SHOTGUN_RANGE: float = 7.8 # 霰弹枪近距离有效射程（米）
var WEAPON_SHOTGUN_KNOCKBACK_DIST: float = 6.2 # 霰弹枪把警察轰退的目标水平距离（米）
var WEAPON_SHOTGUN_EVO_EXPLODE_RADIUS: float = 2.8 # 一发入魂第 5 发高爆弹的爆炸半径（米）
var WEAPON_ROCKET_SPEED: float = 15.5 # 火箭筒火箭弹飞行速度（米/秒）
var WEAPON_ROCKET_RANGE: float = 22.0 # 火箭筒最大飞行距离（米）
var WEAPON_ROCKET_BLAST_RADIUS: float = 3.2 # 火箭筒基础爆炸半径（米）
var WEAPON_ROCKET_POLICE_DMG_PER_LEVEL: int = 3 # 火箭筒每升一级爆炸对警察额外增加的伤害（(等级-1)×3）
var WEAPON_ROCKET_EVO_SUB_COUNT: int = 6 # 烟花筒进化分裂出的小烟花火箭数量
var WEAPON_ROCKET_EVO_SUB_RADIUS: float = 2.0 # 烟花筒分裂小火箭的爆炸半径（米）
var WEAPON_FLAME_RANGE: float = 4.6 # 喷火器基础前方火焰锥射程（米）
var WEAPON_FLAME_HALF_DEG: float = 26.0 # 喷火器前方火焰锥半角（度）
var WEAPON_FLAME_BURN_DURATION: float = 3.6 # 喷火器点燃家具与警察的燃烧时长（秒）
var WEAPON_FLAME_BURN_TICK: float = 0.60 # 燃烧持续掉血的触发间隔（秒）
var WEAPON_FLAME_SPREAD_RADIUS: float = 2.5 # 着火家具向相邻家具传火的检测半径（米）
var WEAPON_FLAME_SPREAD_INTERVAL: float = 0.72 # 着火家具尝试传火的时间间隔（秒）
var WEAPON_CHAIR_SPEED: float = 15.0 # 回旋椅子飞行速度（米/秒）
var WEAPON_CHAIR_MAX_DIST: float = 8.2 # 回旋椅子飞出折返的基础距离（米）
var WEAPON_CHAIR_EVO_HOMING_HITS: int = 4 # 追踪飞椅最多连续自动索敌撞击的警察数量
var WEAPON_FISH_MIN_DMG: int = 2 # 大咸鱼平时命中随机伤害下限（Lv.1）
var WEAPON_FISH_MAX_DMG: int = 6 # 大咸鱼平时命中随机伤害上限（Lv.1）
var WEAPON_FISH_DMG_PER_LEVEL: int = 1 # 大咸鱼每升一级上下限各自增加的伤害值
var WEAPON_FISH_CRIT_CHANCE: float = 0.05 # 大咸鱼打出 100 伤害暴击咸鱼的概率（5%）
var WEAPON_FISH_CRIT_DMG: int = 100 # 大咸鱼触发暴击咸鱼时造成的固定伤害
var WEAPON_FISH_EVO_INSTAKILL_EVERY: int = 100 # 咸鱼翻身进化每多少次命中触发一次秒杀

# === M4-3 武器自动演示（--autoplay=weapons）与平衡第 1 轮自检（--autoplay=balance） ===
var AUTOPLAY_WEAPONS_MAX_DURATION: float = 240.0 # 武器自动演示最长运行时间（秒）
var AUTOPLAY_WEAPONS_LOG_INTERVAL: float = 10.0 # 武器自动演示控制台日志打印间隔（秒）
var AUTOPLAY_WEAPONS_SWAP_INTERVAL: float = 20.0 # --all-weapons 每隔多少秒轮换一组 4 把武器（秒）
var AUTOPLAY_BALANCE_MAX_DURATION: float = 240.0 # 平衡自检自动演示最长运行时间（秒）
var AUTOPLAY_BALANCE_LOG_INTERVAL: float = 10.0 # 平衡自检自动演示控制台日志打印间隔（秒）

# === 平衡第 2 轮：闪避技能树（15 节点）与三选一混抽 ===
var DODGE_TREE_BRANCH_BIAS_MULT: float = 1.8 # 已投入分支后续节点在闪避池中的权重倍率
var DODGE_TREE_GUARANTEE_LEVELS: Array[int] = [2, 5, 9] # 第 2 次升级选冲法，第 5、9 次保底出下一张
# 四种冲法三张牌各自的基础伤害（会再乘角色伤害加成）
var DASH_TRUCK_DMG: Array[int] = [5, 8, 12] # 甩出去；拍墙上 ×2；撞 Boss ×1.5，红光大车 ×2.5
var DASH_SHADOW_DMG: Array[int] = [6, 9, 13]
var DASH_SKATE_DMG: Array[int] = [5, 8, 12]
var DASH_HOLE_DMG: Array[int] = [6, 9, 13]

# 分支 A：铁肩（iron_t1 ~ iron_t5）
var DODGE_IRON_T1_POLICE_DAMAGE: int = 2 # 铁肩T1拆迁证：冲撞命中警察伤害
var DODGE_IRON_T1_POLICE_STUN: float = 0.8 # 铁肩T1拆迁证：冲撞命中警察眩晕时长（秒，受控制递减）
var DODGE_IRON_T1_KNOCKBACK_DIST: float = 2.6 # 铁肩T1拆迁证：冲撞击退警察距离（米）
var DODGE_IRON_T1_KNOCKBACK_SPEED: float = 12.5 # 铁肩T1拆迁证：冲撞击退警察初速度（米/秒）
var DODGE_IRON_T1_CD_REDUCE: float = 0.15 # 铁肩T1拆迁证：冲撞冷却缩减比例（-15%）
var DODGE_IRON_T2_CHAIN_DAMAGE: int = 3 # 铁肩T2保龄球大师：警察相撞或撞家具的连锁额外伤害
var DODGE_IRON_T2_STUN_EXTEND: float = 0.5 # 铁肩T2保龄球大师：连锁撞击延长的眩晕时长（秒）
var DODGE_IRON_T2_MIN_SPEED: float = 3.0 # 铁肩T2保龄球大师：触发连锁撞击所需的最低飞出速度（米/秒）
var DODGE_IRON_T2_WINDOW: float = 1.15 # 铁肩T2保龄球大师：被冲撞击飞后的保龄球判定持续时长（秒）
var DODGE_IRON_T3_SHIELD_STUN: float = 1.2 # 铁肩T3破城锤肩：正面撞碎防暴盾后的反击晕时长（秒）
var DODGE_IRON_T3_HEAVY_WALL_DAMAGE: int = 4 # 铁肩T3破城锤肩：对砖墙与混凝土墙造成的冲撞基础伤害
var DODGE_IRON_T4_DIST_ADD: float = 0.35 # 铁肩T4泥头车起步：冲撞距离增加比例（+35%）
var DODGE_IRON_T4_DMG_PER_STACK: int = 1 # 铁肩T4泥头车起步：每撞破墙或撞飞警察叠加的剩余伤害增量
var DODGE_IRON_T4_CD_REFUND_STEP: float = 0.12 # 铁肩T4泥头车起步：每次穿墙/撞警返还的冷却比例（12%）
var DODGE_IRON_T4_CD_REFUND_MAX: float = 0.48 # 铁肩T4泥头车起步：单次冲撞冷却返还上限（48%）
var DODGE_IRON_T5_EVERY_N: int = 2 # 铁肩T5异世界直通车：每第几次冲撞化为红光泥头车冲锋
var DODGE_IRON_T5_DURATION: float = 0.45 # 铁肩T5异世界直通车：泥头车冲锋持续时长（秒）
var DODGE_IRON_T5_WIDTH_MULT: float = 1.8 # 铁肩T5异世界直通车：冲锋判定宽度倍率（×1.8）
var DODGE_IRON_T5_DMG_MULT: float = 2.5 # 铁肩T5异世界直通车：冲锋伤害倍率（×2.5）
var DODGE_IRON_T5_WAVE_RADIUS: float = 2.2 # 铁肩T5异世界直通车：沿途留下的冲击波半径（米）
var DODGE_IRON_T5_WAVE_INTERVAL: float = 0.11 # 铁肩T5异世界直通车：沿途触发冲击波的间隔（秒）
var DODGE_IRON_T5_TANK_DAMAGE: int = 18 # 铁肩T5异世界直通车：冲锋撞击装甲车造成的重伤

# 分支 B：幻影（phantom_t1 ~ phantom_t5）
var DODGE_PHANTOM_T1_WINDOW_ADD: float = 0.06 # 幻影T1时间管理大师：完美闪避判定窗口延长（秒）
var DODGE_PHANTOM_T1_SLOWMO: float = 0.40 # 幻影T1时间管理大师：完美闪避子弹时间延长至（秒）
var DODGE_PHANTOM_T1_CD_REFUND: float = 0.70 # 幻影T1时间管理大师：完美闪避冷却返还比例（70%）
var DODGE_DECOY_DURATION: float = 2.5 # 幻影T2替身草人：纸片人嘲讽残影持续时长（秒）
var DODGE_DECOY_TAUNT_RADIUS: float = 5.0 # 幻影T2替身草人：吸引警察仇恨的半径（米）
var DODGE_DECOY_HP: int = 18 # 幻影T2替身草人：替身草人耐久血量
var DODGE_DECOY_EXPLODE_RADIUS: float = 3.2 # 幻影T2替身草人：破裂或到期小爆影响半径（米）
var DODGE_DECOY_EXPLODE_DAMAGE: int = 3 # 幻影T2替身草人：破裂或到期小爆造成的伤害
var DODGE_DECOY_BLIND_DURATION: float = 0.8 # 幻影T2替身草人：破裂或到期造成的致盲眩晕时长（秒）
var DODGE_PHANTOM_T3_REFLECT_RADIUS: float = 2.8 # 幻影T3顺手牵弹：完美闪避自动折射子弹的判定半径（米）
var DODGE_PHANTOM_T3_BONUS_CASH: int = 120 # 幻影T3顺手牵弹：每次折射敌方弹丸额外奖励现金（¥120）
var DODGE_PHANTOM_T4_WINDOW: float = 1.5 # 幻影T4居合追身：完美闪避后可释放残影斩的时间窗口（秒）
var DODGE_PHANTOM_T4_DAMAGE: int = 6 # 幻影T4居合追身：穿透残影斩基础伤害（必暴击）
var DODGE_PHANTOM_T4_RANGE: float = 5.5 # 幻影T4居合追身：穿透残影斩飞行距离（米）
var DODGE_PHANTOM_T5_STREAK: int = 2 # 幻影T5见闻色霸气：连续几次完美闪避进入超频态
var DODGE_PHANTOM_T5_DURATION: float = 4.0 # 幻影T5见闻色霸气：超频态持续时长（秒）
var DODGE_PHANTOM_T5_ASPD_BONUS: float = 0.35 # 幻影T5见闻色霸气：超频态攻速加成比例（+35%）
var DODGE_PHANTOM_T5_ECHO_RATIO: float = 0.50 # 幻影T5见闻色霸气：超频态残影复读攻击的伤害比例（50%）

# 分支 C：机动（mobility_t1 ~ mobility_t5）
var DODGE_MOBILITY_T1_MAX_CHARGES: int = 2 # 机动T1二段跳：闪避充能层数上限（2 层）
var DODGE_MOBILITY_T1_CD_REDUCE: float = 0.10 # 机动T1二段跳：单层冷却缩减比例（-10%）
var DODGE_MOBILITY_T1_SPEED_DUR: float = 1.0 # 机动T1二段跳：第 2 段闪避结束获得的加速持续时长（秒）
var DODGE_MOBILITY_T1_SPEED_BONUS: float = 0.25 # 机动T1二段跳：第 2 段闪避结束获得的移速加成比例（+25%）
var DODGE_MOBILITY_T2_WAVE_RADIUS: float = 2.4 # 机动T2脱缰野马：落地气浪影响半径（米）
var DODGE_MOBILITY_T2_PUSH_DIST: float = 1.8 # 机动T2脱缰野马：落地气浪推开警察的距离（米）
var DODGE_FIRE_TRAIL_STEP: float = 0.7 # 机动T3烈火战车：闪避路径每隔多少米留下一团火带（米）
var DODGE_FIRE_TRAIL_DURATION: float = 3.5 # 机动T3烈火战车：地面燃烧火带持续时长（秒）
var DODGE_FIRE_TRAIL_DPS: int = 2 # 机动T3烈火战车：火带每秒燃烧伤害（2/s）
var DODGE_FIRE_TRAIL_RADIUS: float = 0.95 # 机动T3烈火战车：单团火带灼烧与引燃半径（米）
var DODGE_DRIFT_AUTO_CD_REFUND: float = 0.45 # 机动T4装填漂移：每次闪避缩减所有自动武器剩余冷却比例（45%）
var DODGE_DRIFT_VOLLEY_DMG_RATIO: float = 0.50 # 机动T4装填漂移：迷你齐射伤害比例（50%）
var DODGE_MOBILITY_T5_MAX_CHARGES: int = 3 # 机动T5凌波微步：闪避充能上限提升至（3 层）
var DODGE_MOBILITY_T5_KILL_REFUND_CHANCE: float = 0.35 # 机动T5凌波微步：击杀警察立即返还 1 层充能的概率（35%）
var DODGE_MOBILITY_T5_AIR_DASH_DIST: float = 4.5 # 机动T5凌波微步：空中闪避冲刺距离（米）
var DODGE_MOBILITY_T5_AIR_DASH_DUR: float = 0.20 # 机动T5凌波微步：空中闪避冲刺时长（秒）

# 平衡第 2 轮自动演示（--autoplay=dodge）
var AUTOPLAY_DODGE_MAX_DURATION: float = 150.0 # --autoplay=dodge 分支满点模式最长时长（秒）
var AUTOPLAY_DODGE_PICK_TEST_DURATION: float = 180.0 # --dodge-pick-test 抽卡验证模式最长时长（秒）
var AUTOPLAY_DODGE_LOG_INTERVAL: float = 10.0 # --autoplay=dodge 状态日志打印间隔（秒）

# ===== 背景音乐 =====
var MUSIC_VOLUME_DB: float = -9.0 # 背景音乐音量（分贝），比音效小，避免盖住砸东西的声音

# === 平衡第 3 轮：4 种反冲撞敌人行为 ===
var RIOT_COUNTER_DAMAGE: int = 8 # 防暴盾反冲撞对玩家造成的基础反伤（乘伤害倍率）
var RIOT_COUNTER_BOUNCE_DIST: float = 1.4 # 防暴盾反冲撞将玩家弹开的水平距离（米）
var RIOT_COUNTER_BOUNCE_DURATION: float = 0.18 # 防暴盾反冲撞弹开玩家的位移时长（秒）
var RIOT_COUNTER_STUN_SEC: float = 0.35 # 防暴盾反冲撞施加给玩家的硬直时长（秒）

var PATROL_NET_UNLOCK_LV: int = 5 # 巡警解锁电击网枪的通缉等级（Lv.5+，前期放宽一级）
var PATROL_NET_CD: float = 7.5 # 巡警电击网枪冷却时长（秒）
var PATROL_NET_MIN_DIST: float = 3.5 # 巡警触发电击网枪的最小距离（米）
var PATROL_NET_MAX_DIST: float = 8.5 # 巡警触发电击网枪的最大距离（米）
var PATROL_NET_WINDUP_SEC: float = 0.55 # 巡警电击网枪蓄力预警时长（秒，黄叹号+绿线）
var PATROL_NET_SPEED: float = 11.0 # 电击网弹飞行速度（米/秒）
var PATROL_NET_LIFETIME: float = 2.6 # 电击网弹最大飞行存续时长（秒）
var PATROL_NET_WIDTH: float = 1.2 # 电击网弹有效宽度（米）
var PATROL_NET_DAMAGE: int = 6 # 电击网弹命中玩家造成的基础伤害（乘伤害倍率）
var PATROL_NET_ROOT_DASH_SEC: float = 2.0 # 电击网弹命中禁止玩家闪避的持续时长（秒）
var PATROL_NET_SLOW_MULT: float = 0.60 # 电击网弹命中后玩家的移速倍率（40% 减速）

var SWAT_MOLOTOV_UNLOCK_LV: int = 7 # 特警解锁燃烧瓶的通缉等级（Lv.7+，前期放宽一级）
var SWAT_MOLOTOV_CD: float = 10.0 # 特警投掷燃烧瓶的冷却间隔（约 10 秒）
var SWAT_MOLOTOV_MIN_DIST: float = 3.2 # 特警投掷燃烧瓶的最小距离（米）
var SWAT_MOLOTOV_MAX_DIST: float = 13.0 # 特警投掷燃烧瓶的最大距离（米）
var SWAT_MOLOTOV_LEAD_SEC: float = 0.65 # 特警投掷燃烧瓶时预判玩家移速的提前量（秒）
var SWAT_MOLOTOV_THROW_WINDUP: float = 0.36 # 特警投掷燃烧瓶前的起手预警时长（秒）
var SWAT_MOLOTOV_WARN_SEC: float = 1.0 # 燃烧瓶落地前地面橙红预警圈时长（秒）
var SWAT_MOLOTOV_RADIUS: float = 2.6 # 燃烧瓶预警圈与火海影响半径（米）
var SWAT_MOLOTOV_POOL_SEC: float = 4.5 # 燃烧瓶落地后火海持续时长（秒）
var SWAT_MOLOTOV_DPS: float = 6.0 # 燃烧瓶火海每秒灼烧伤害（6 伤/秒）
var SWAT_MOLOTOV_TICK_SEC: float = 0.50 # 燃烧瓶火海灼烧判定间隔（秒）
var SWAT_MOLOTOV_MAX_POOLS: int = 8 # 场上同时存在的最大燃烧瓶火海数量上限（保帧率）

var DOG_POUNCE_UNLOCK_LV: int = 5 # 警犬解锁预判飞扑的通缉等级（Lv.5+）
var DOG_POUNCE_TRIGGER_DIST: float = 6.0 # 玩家在警犬多少米内闪避会触发预判飞扑（米）
var DOG_POUNCE_WINDUP_SEC: float = 0.30 # 警犬低伏预警时长（秒，红眼+地面划线，满足 ≥0.30s）
var DOG_POUNCE_SPEED: float = 13.0 # 警犬预判飞扑朝向闪避落点的扑击速度（米/秒）
var DOG_POUNCE_MAX_LEAP_SEC: float = 0.65 # 警犬预判飞扑单次飞跃的最长持续时间（秒）
var DOG_POUNCE_CD: float = 4.5 # 警犬预判飞扑冷却时长（秒）

# === 平衡第 3 轮：记者与新闻采访车 ===
var WANTED_UNLOCK_REPORTER: int = 3 # 记者与新闻采访车开始出现的通缉等级（Lv.3+）
var REPORTER_MAX_COUNT: int = 2 # 场上同时存在的最大记者数量上限
var NEWS_VAN_MAX_COUNT: int = 1 # 场上同时存在的最大新闻采访车数量上限
var REPORTER_MAX_HP: int = 4 # 记者血量（打倒后掉落摄像机并加损失分）
var REPORTER_SPEED: float = 4.2 # 记者跟拍移动速度（米/秒）
var REPORTER_PREF_DIST_MIN: float = 6.0 # 记者跟拍保持的最小距离（米）
var REPORTER_PREF_DIST_MAX: float = 10.0 # 记者跟拍保持的最大距离（米）
var REPORTER_CAM_RANGE: float = 12.0 # 记者摄像机镜头有效拍摄距离（米）
var REPORTER_CAM_HALF_DEG: float = 30.0 # 记者摄像机镜头扇形半角（度，总计 60°）
var REPORTER_WANTED_MULT: float = 1.5 # 玩家被记者镜头拍到时的通缉进度增速倍率（×1.5）
var REPORTER_KILL_LOSS: int = 6500 # 打倒记者并砸飞摄像机计入的财产损失分
var REPORTER_HEADLINE_COOLDOWN: float = 16.0 # 被记者拍到时新闻大屏推送现场梗标题的冷却（秒）
var NEWS_VAN_MAX_HP: int = 14 # 新闻采访车血量（按车辆处理，可砸烂爆炸）
var NEWS_VAN_LOSS: int = 48000 # 砸烂新闻采访车计入的大额财产损失分
var NEWS_VAN_STOP_DIST_MIN: float = 10.0 # 采访车停靠离玩家的最小距离（米）
var NEWS_VAN_STOP_DIST_MAX: float = 20.0 # 采访车停靠离玩家的最大距离（米）
var NEWS_VAN_BOOST_RADIUS: float = 15.0 # 采访车卫星直播加速通缉的有效半径（米）
var NEWS_VAN_WANTED_MULT: float = 2.0 # 玩家在采访车 15m 内时的通缉进度增速倍率（×2.0）
var MEDIA_WANTED_MULT_CAP: float = 2.5 # 记者与采访车通缉加速叠加后的总倍率上限（×2.5）
var MEDIA_SPAWN_CHECK_INTERVAL: float = 8.0 # 记者与采访车补员巡检间隔（秒）

# === 平衡第 3 轮：肌肉狗（警犬吞吃掉落物进化） ===
var DOG_DROP_SCAN_INTERVAL: float = 0.40 # 警犬低频扫描地上掉落物的间隔（秒，不每帧遍历）
var DOG_EAT_DROP_DURATION: float = 0.90 # 警犬吞吃单个掉落物（食物/金币/碎卡）的耗时（秒）
var MUSCLE_DOG_EAT_THRESHOLD: int = 3 # 警犬吃够多少个掉落物触发变身肌肉狗
var MUSCLE_DOG_MAX_COUNT: int = 2 # 场上同时存在的最大肌肉狗数量上限
var MUSCLE_DOG_TRANSFORM_SEC: float = 0.80 # 肌肉狗变身吼叫定格动画时长（秒，期间不攻击）
var MUSCLE_DOG_SCALE: float = 1.8 # 肌肉狗变身后的体型缩放倍率（×1.8）
var MUSCLE_DOG_HP_MULT: float = 4.0 # 肌肉狗变身后的血量倍率（×4）
var MUSCLE_DOG_DMG_MULT: float = 2.0 # 肌肉狗变身后的伤害倍率（×2）
var MUSCLE_DOG_KNOCKBACK_DIST: float = 3.0 # 肌肉狗扑击将玩家撞飞的击退距离（米）
var MUSCLE_DOG_KILL_CASH: int = 480 # 击杀肌肉狗掉落的大把金币总基础现金
var MUSCLE_DOG_CASH_BUNDLES: int = 6 # 击杀肌肉狗爆出的钞票捆数量

# === 平衡第 3 轮自动演示（--autoplay=enemy3） ===
var AUTOPLAY_ENEMY3_MAX_DURATION: float = 300.0 # --autoplay=enemy3 自动测试最长运行时间（秒）
var AUTOPLAY_ENEMY3_LOG_INTERVAL: float = 10.0 # --autoplay=enemy3 控制台状态打印间隔（秒）

# === 耄耋叛变 Boss 战 ===
var MAODIE_STRESS_TRIGGER_COUNT: int = 3 # 一局应激满几次触发叛变 Boss 战
var MAODIE_HEAT_DECAY_RATES: Array[float] = [0.22, 0.11, 0.05] # 按应激次数递减的红温退散速度（越应激退越慢）
var MAODIE_HEAT_FLOOR_PER_STRESS: float = 0.24 # 每次应激叠加的持久红温底色（越应激底色越红）
var MAODIE_BETRAY_CHARGE_SEC: float = 0.85 # 叛变前红温到顶抖动 + “哈！！！！”时长（秒）
var MAODIE_BETRAY_LEAP_SEC: float = 0.60 # 从右下角 HUD 跳出落进场景的飞跃时长（秒）

var MAODIE_MAX_HP: int = 260 # 耄耋 Boss 基础血量（装甲车 100 HP 的 2.6 倍，适配通缉 Lv.5 左右玩家）
var MAODIE_PHASE2_HP_RATIO: float = 0.50 # 血量跌至 50% 触发转阶段（狮魂显形 + 改名）
var MAODIE_PHASE2_SPEED_MULT: float = 1.20 # 二阶段招式速度倍率（加快 20%）
var MAODIE_VISUAL_HEIGHT: float = 4.2 # Boss 立牌高度（米，约 2.5 倍主角 1.7m 身高）
var MAODIE_HIT_RADIUS: float = 1.55 # Boss 受击碰撞半径（米）
var MAODIE_MOVE_SPEED: float = 5.0 # Boss 一阶段游走追击速度（米/秒）
var MAODIE_ATTACK_IDLE_GAP: float = 0.95 # 一阶段招式间短暂停顿间隔（秒）
var MAODIE_PHASE2_TRANSITION_SEC: float = 1.65 # 转阶段咆哮显形与改名演出时长（秒）

var MAODIE_AMBUSH_CLAW_DAMAGE: int = 6 # 叛变落地扑抓玩家扣除的少量血量
var MAODIE_HISS_WINDUP_SEC: float = 0.60 # 招式1 哈气冲击前摇预警时长（秒）
var MAODIE_HISS_RANGE: float = 7.6 # 招式1 哈气冲击扇形半径（米）
var MAODIE_HISS_HALF_DEG: float = 38.0 # 招式1 哈气冲击扇形半角（度）
var MAODIE_HISS_DAMAGE: int = 9 # 招式1 哈气冲击基础伤害
var MAODIE_HISS_KNOCKBACK_DIST: float = 4.2 # 招式1 哈气冲击击退距离（米）

var MAODIE_CHARGE_WINDUP_SEC: float = 0.72 # 招式2 圆头冲撞低头蓄力预警时长（秒）
var MAODIE_CHARGE_SPEED: float = 18.5 # 招式2 圆头冲撞冲刺速度（米/秒）
var MAODIE_CHARGE_DIST: float = 13.5 # 招式2 圆头冲撞直线冲刺总距离（米）
var MAODIE_CHARGE_WIDTH: float = 2.3 # 招式2 圆头冲撞判定与拆墙宽度（米）
var MAODIE_CHARGE_DAMAGE: int = 15 # 招式2 圆头冲撞撞人伤害
var MAODIE_CHARGE_KNOCKBACK_DIST: float = 4.6 # 招式2 圆头冲撞击飞距离（米）

var MAODIE_CLAW_APPROACH_SPEED: float = 11.5 # 招式3 三连抓贴近突进速度（米/秒）
var MAODIE_CLAW_WINDUP_1: float = 0.34 # 招式3 第一爪前摇（秒）
var MAODIE_CLAW_WINDUP_2: float = 0.28 # 招式3 第二爪前摇（秒）
var MAODIE_CLAW_WINDUP_3: float = 0.44 # 招式3 第三大爪前摇（秒）
var MAODIE_CLAW_RANGE: float = 3.1 # 招式3 前两爪命中半径（米）
var MAODIE_CLAW_RANGE_BIG: float = 3.9 # 招式3 最后一大爪命中半径（米）
var MAODIE_CLAW_DAMAGE_SMALL: int = 7 # 招式3 前两爪单爪伤害
var MAODIE_CLAW_DAMAGE_BIG: int = 12 # 招式3 最后一大爪伤害
var MAODIE_ANIM_FPS: float = 11.0 # Boss 动作帧基础播放帧率（10–12fps 抽帧感）
var MAODIE_CLAW_LOOP_COUNT_P1: int = 3 # 招式3 连抓一阶段循环挥爪次数
var MAODIE_CLAW_LOOP_COUNT_P2: int = 4 # 招式3 连抓二阶段循环挥爪次数

var MAODIE_KUNGFU_WINDUP_SEC: float = 0.42 # 圆头拳法贴近预警时长（秒）
var MAODIE_KUNGFU_RANGE: float = 3.6 # 圆头拳法前方小范围判定半径（米）
var MAODIE_KUNGFU_HALF_DEG: float = 56.0 # 圆头拳法前方判定半角（度）
var MAODIE_KUNGFU_DAMAGE_LIGHT: int = 6 # 圆头拳法前 3 段出拳伤害
var MAODIE_KUNGFU_DAMAGE_FINAL: int = 11 # 圆头拳法终结段伤害
var MAODIE_KUNGFU_KNOCKBACK: float = 3.0 # 圆头拳法终结段击退距离（米）

var MAODIE_FLAME_WINDUP_SEC: float = 0.66 # 二阶段哈气·烈焰前摇扫描预警时长（秒）
var MAODIE_FLAME_DURATION: float = 1.75 # 二阶段哈气·烈焰持续喷火时长（秒）
var MAODIE_FLAME_RANGE: float = 8.4 # 二阶段哈气·烈焰喷火半径（米）
var MAODIE_FLAME_HALF_DEG: float = 22.0 # 二阶段哈气·烈焰单帧火锥半角（度）
var MAODIE_FLAME_SWEEP_DEG: float = 76.0 # 二阶段哈气·烈焰横扫总角度（度）
var MAODIE_FLAME_TICK_SEC: float = 0.36 # 火焰锥灼烧判定间隔（秒）
var MAODIE_FLAME_TICK_DAMAGE: int = 5 # 火焰锥单次灼烧伤害
var MAODIE_FLAME_POOL_DURATION: float = 2.6 # 喷火沿途地面火焰池持续时长（秒）
var MAODIE_FLAME_POOL_RADIUS: float = 1.9 # 喷火沿途地面火焰池半径（米）
var MAODIE_FLAME_POOL_DPS: float = 6.0 # 喷火沿途地面火焰池每秒灼烧伤害

var MAODIE_FUR_WINDUP_SEC: float = 0.68 # 招式4 应激炸毛蓄力预警时长（秒）
var MAODIE_FUR_SPIKE_COUNT: int = 12 # 招式4 射出猫毛刺弹幕数量（一圈）
var MAODIE_FUR_SPIKE_SPEED: float = 11.0 # 招式4 猫毛刺飞行速度（米/秒）
var MAODIE_FUR_SPIKE_DAMAGE: int = 8 # 招式4 单根猫毛刺命中伤害
var MAODIE_FUR_PARRY_DAMAGE: int = 14 # 玩家弹反猫毛刺打回耄耋造成的伤害

var MAODIE_LION_POUNCE_WARN_SEC: float = 0.85 # 招式5 狮魂扑击地面大圆预警时长（秒）
var MAODIE_LION_POUNCE_RADIUS: float = 3.5 # 招式5 狮魂扑击落点冲击波半径（米）
var MAODIE_LION_POUNCE_DAMAGE: int = 16 # 招式5 狮魂扑击命中伤害
var MAODIE_LION_POUNCE_KNOCKBACK: float = 4.4 # 招式5 狮魂扑击击飞距离（米）

var MAODIE_DUAL_ROAR_WINDUP_SEC: float = 0.72 # 招式6 双王咆哮蓄力预警时长（秒）
var MAODIE_DUAL_ROAR_GAP_SEC: float = 0.58 # 招式6 两圈环形冲击波之间的间隔（秒）
var MAODIE_DUAL_ROAR_MAX_RADIUS: float = 12.0 # 招式6 环形冲击波扩散最大半径（米）
var MAODIE_DUAL_ROAR_RING_SPEED: float = 10.5 # 招式6 环形冲击波扩散速度（米/秒）
var MAODIE_DUAL_ROAR_RING_BAND: float = 1.15 # 招式6 环带判定半宽（米，可闪避/跳越）
var MAODIE_DUAL_ROAR_DAMAGE: int = 12 # 招式6 单圈咆哮冲击波伤害

var MAODIE_METEOR_WARN_SEC: float = 0.96 # 招式7 圆头陨落腾空与影子变大预警时长（秒）
var MAODIE_METEOR_RADIUS: float = 3.8 # 招式7 圆头陨落砸地冲击半径（米）
var MAODIE_METEOR_DAMAGE: int = 18 # 招式7 圆头陨落砸地伤害
var MAODIE_METEOR_KNOCKBACK: float = 5.0 # 招式7 圆头陨落砸地击飞距离（米）

var MAODIE_BOMB_DAMAGE: int = 28 # 玩家炸弹/火箭弹对耄耋 Boss 造成的基础爆炸伤害
var MAODIE_CAR_GAS_DAMAGE: int = 42 # 汽车/煤气罐爆炸对耄耋 Boss 造成的重伤
var MAODIE_DEFEAT_LOSS: int = 240000 # 击败耄耋 Boss 奖励的大额造成损失估价
var AUTOPLAY_MAODIE_MAX_DURATION: float = 120.0 # --autoplay=maodie 自动演示最长运行时长（秒）

# === 图书馆/教学楼触发课本 Boss 规则 ===
var TEXTBOOK_BOSS_TRIGGER_CHANCE: float = 0.35 # 摧毁图书馆/教学楼召唤课本 Boss 的基础概率（0~1）
var TEXTBOOK_BOSS_LIBRARY_MATH_WEIGHT: float = 0.70 # 图书馆触发时召唤《高等数学》的权重（其余为《大学物理》）
var TEXTBOOK_BOSS_SCHOOL_PHYSICS_WEIGHT: float = 0.70 # 教学楼触发时召唤《大学物理》的权重（其余为《高等数学》）
var TEXTBOOK_BOSS_REQUIRE_TIMEWARP: bool = false # 预留时空警察阶段开关（默认 false，任何阶段可触发）

# === 课本 Boss《高等数学》《大学物理》核心数值（适配通缉 Lv.7 左右） ===
var TEXTBOOK_MAX_HP: int = 340 # 课本 Boss 基础血量（耄耋 260 的约 1.3 倍，适配 Lv.7 战力）
var TEXTBOOK_PHASE2_HP_RATIO: float = 0.70 # 血量跌至 70% 触发转阶段“巨人的肩膀”（智者早点出场，总血量不变）
var TEXTBOOK_FINAL_WEEK_HP_RATIO: float = 0.84 # 一阶段血量低于 84% 触发“期末周”加速与倒计时气氛
var TEXTBOOK_FINAL_WEEK_SPEED_MULT: float = 1.25 # 期末周招式加速倍率
var TEXTBOOK_PHASE2_SPEED_MULT: float = 1.15 # 二阶段智者轮番出招节奏倍率
var TEXTBOOK_VISUAL_HEIGHT: float = 4.4 # 课本立牌基础高度（米）
var TEXTBOOK_HIT_RADIUS: float = 1.65 # 课本 Boss 受击碰撞半径（米）
var TEXTBOOK_MOVE_SPEED: float = 4.6 # 课本悬浮游走速度（米/秒）
var TEXTBOOK_IDLE_GAP: float = 0.85 # 招式间短暂停顿间隔（秒）
var TEXTBOOK_INTRO_SEC: float = 1.45 # 课本登场浮现演出时长（秒）
var TEXTBOOK_PHASE2_TRANSITION_SEC: float = 2.10 # 转阶段“巨人的肩膀”金光翻页+智者出场时长（秒）

# 一阶段通用 6 招
var TEXTBOOK_PAGE_BLADE_COUNT: int = 7 # 翻页飞刃单波扇形书页数量
var TEXTBOOK_PAGE_BLADE_SPEED: float = 13.5 # 翻页飞刃飞行速度（米/秒）
var TEXTBOOK_PAGE_BLADE_DAMAGE: int = 8 # 翻页飞刃单张命中伤害
var TEXTBOOK_SLAM_WARN_SEC: float = 0.90 # 合书拍击书本预警框时长（秒）
var TEXTBOOK_SLAM_HALF_X: float = 2.4 # 合书拍击预警框半宽（米）
var TEXTBOOK_SLAM_HALF_Z: float = 3.1 # 合书拍击预警框半长（米）
var TEXTBOOK_SLAM_DAMAGE: int = 16 # 合书拍击命中伤害
var TEXTBOOK_SLAM_WAVE_RADIUS: float = 5.4 # 合书拍击落地冲击波半径（米）
var TEXTBOOK_HOMEWORK_COUNT: int = 5 # 课后习题轰炸每次落下试卷数量
var TEXTBOOK_HOMEWORK_WARN_SEC: float = 0.92 # 习题卷落点预警时长（秒）
var TEXTBOOK_HOMEWORK_RADIUS: float = 2.0 # 单张习题卷砸地伤害半径（米）
var TEXTBOOK_HOMEWORK_DAMAGE: int = 11 # 单张习题卷命中伤害
var TEXTBOOK_HIGHLIGHT_LINES: int = 3 # 划重点荧光笔高亮线数量
var TEXTBOOK_HIGHLIGHT_LEN: float = 13.0 # 划重点高亮线长度（米）
var TEXTBOOK_HIGHLIGHT_WIDTH: float = 1.25 # 划重点高亮线宽度（米）
var TEXTBOOK_HIGHLIGHT_DURATION: float = 4.6 # 划重点高亮线地面持续时长（秒）
var TEXTBOOK_HIGHLIGHT_DPS: int = 7 # 划重点高亮线每秒持续伤害
var TEXTBOOK_STAMP_COUNT: int = 4 # 挂科红章追踪弹数量
var TEXTBOOK_STAMP_SPEED: float = 8.4 # 挂科红章飞行速度（米/秒）
var TEXTBOOK_STAMP_TURN_RATE: float = 1.9 # 挂科红章温和追踪转向角速度（弧度/秒，可闪避）
var TEXTBOOK_STAMP_DAMAGE: int = 10 # 挂科红章“59”命中伤害

# 二阶段智者招式数值
var TEXTBOOK_SAGE_ORBIT_RADIUS: float = 4.6 # 7 位智者环绕课本的悬浮轨道半径（米）
var TEXTBOOK_SAGE_HEIGHT: float = 2.35 # 智者立牌贴纸基准高度（米，整张等比不裁切）
var TEXTBOOK_SAGE_CAST_SCALE: float = 1.38 # 智者出招时的等比放大倍率（严禁压扁变形）
var TEXTBOOK_GAUSS_SMALL_COUNT: int = 100 # 高斯求和逐个射出 1→100
var TEXTBOOK_GAUSS_SMALL_DAMAGE: int = 5 # 高斯求和单颗小弹伤害
var TEXTBOOK_GAUSS_BIG_DAMAGE: int = 16 # 高斯求和终结“5050”巨弹伤害
var TEXTBOOK_GAUSS_NORMAL_MAX_DMG: int = 18 # 正态分布中心区最高伤害
var TEXTBOOK_GAUSS_NORMAL_MID_DMG: int = 11 # 正态分布中段区伤害
var TEXTBOOK_GAUSS_NORMAL_EDGE_DMG: int = 6 # 正态分布边缘区伤害
var TEXTBOOK_EULER_ID_DAMAGE: int = 15 # 欧拉最美公式相撞爆炸伤害（站中心“0”免疫）
var TEXTBOOK_EULER_SAFE_RADIUS: float = 1.65 # 欧拉最美公式中心“0”安全区半径（米）
var TEXTBOOK_EULER_BRIDGE_DAMAGE: int = 12 # 欧拉七桥重复踩桥电击伤害
var TEXTBOOK_LEIBNIZ_SWEEP_RADIUS: float = 8.2 # 莱布尼茨积分镰刀横扫半径（米）
var TEXTBOOK_LEIBNIZ_DAMAGE: int = 15 # 莱布尼茨积分镰刀命中伤害
var TEXTBOOK_RIEMANN_DAMAGE: int = 13 # 黎曼和升起高柱命中伤害
var TEXTBOOK_DESCARTES_DAMAGE: int = 9 # 笛卡尔坐标系正弦弹幕伤害
var TEXTBOOK_FOURIER_DAMAGE: int = 11 # 傅里叶级数方波墙伤害
var TEXTBOOK_FERMAT_DURATION: float = 4.2 # 费马页边空白持续时长（秒）
var TEXTBOOK_FERMAT_RADIUS: float = 3.2 # 费马页边空白圆半径（米，圈内禁用武器）

var TEXTBOOK_NEWTON_APPLE_COUNT: int = 7 # 牛顿苹果雨掉落数量
var TEXTBOOK_NEWTON_APPLE_DAMAGE: int = 10 # 牛顿苹果砸中伤害
var TEXTBOOK_NEWTON_APPLE_STUN: float = 0.55 # 牛顿苹果砸中眩晕时长（秒）
var TEXTBOOK_NEWTON_GRAVITY_SEC: float = 3.4 # 牛顿万有引力吸引持续时长（秒）
var TEXTBOOK_NEWTON_GRAVITY_PULL: float = 5.2 # 牛顿万有引力吸引速度（米/秒）
var TEXTBOOK_NEWTON_GRAVITY_DEBRIS_DMG: int = 9 # 万有引力吸入碎块撞人伤害
var TEXTBOOK_NEWTON_FMA_DAMAGE: int = 11 # 牛顿 F=ma 冲击命中基础伤害
var TEXTBOOK_GALILEO_DAMAGE: int = 15 # 伽利略比萨斜塔铁球砸地伤害
var TEXTBOOK_ARCHIMEDES_LAUNCH_DIST: float = 8.5 # 阿基米德杠杆撬飞水平距离（米）
var TEXTBOOK_EINSTEIN_BEAM_SEC: float = 3.2 # 爱因斯坦 E=mc² 激光持续旋转时长（秒）
var TEXTBOOK_EINSTEIN_BEAM_LEN: float = 13.5 # 爱因斯坦激光长度（米）
var TEXTBOOK_EINSTEIN_BEAM_DPS: int = 12 # 爱因斯坦激光每秒伤害
var TEXTBOOK_EINSTEIN_SLOW_SEC: float = 4.5 # 爱因斯坦相对论减速区持续时长（秒）
var TEXTBOOK_EINSTEIN_SLOW_RADIUS: float = 4.4 # 相对论减速区半径（米）
var TEXTBOOK_EINSTEIN_SLOW_MULT: float = 0.48 # 相对论区内玩家移速倍率
var TEXTBOOK_MAXWELL_LIGHTNING_DMG: int = 13 # 麦克斯韦方程组单道闪电伤害
var TEXTBOOK_SCHRODINGER_HEAL: int = 20 # 薛定谔的猫开箱回血量
var TEXTBOOK_SCHRODINGER_BOMB_DMG: int = 13 # 薛定谔的猫开箱炸弹伤害
var TEXTBOOK_SCHRODINGER_CAT_DMG: int = 7 # 薛定谔的猫开出耄耋哈气伤害
var TEXTBOOK_HEISENBERG_SEC: float = 4.5 # 海森堡测不准分身跳动持续时长（秒）

# 终末技（核爆 / 归零）与庞加莱回归
var TEXTBOOK_ULT_COUNTDOWN: float = 10.0 # 核爆与归零全屏倒计时（秒）
var TEXTBOOK_ULT_RADIUS: float = 18.0 # 核爆红圈与归零“0”圈影响半径（米）
var TEXTBOOK_ZERO_FIXED_POINT_RADIUS: float = 1.60 # 布劳威尔不动点安全点半径（米）
var TEXTBOOK_ZERO_POINCARE_DELAY: float = 3.0 # 归零后弹出庞加莱回归选项的延迟（秒）
var TEXTBOOK_ZERO_REWIND_TO_SEC: float = 5.0 # 庞加莱“回到过去”倒带回倒计时剩余秒数
var TEXTBOOK_ZERO_AWAKENING_SEC: float = 60.0 # “从零开始”零的觉醒双倍成长持续时长（秒）

# 课本 Boss 奖励与测试参数
var TEXTBOOK_CREDITS_PER_BOOK: int = 4 # 击败一本课本获得的学分
var TEXTBOOK_DEFEAT_LOSS: int = 280000 # 击败课本 Boss 奖励的大额损失估价
var TEXTBOOK_GRADUATION_LOSS_MULT: float = 2.0 # 一局双书全通获得“毕业证书”后的损失奖励倍率
var AUTOPLAY_TEXTBOOK_MAX_DURATION: float = 165.0 # --autoplay=textbook_* 最长运行时长（秒）

# 课本收尾：只用于智者招式及馈赠
var TEXTBOOK_GAUSS_SHOT_INTERVAL: float = 0.035
var TEXTBOOK_GIFT_HIT_COUNT: int = 100
var TEXTBOOK_GIFT_BOX_RADIUS: float = 4.5
var TEXTBOOK_GIFT_SLOW_RADIUS: float = 6.5
var TEXTBOOK_GIFT_SLOW_SEC: float = 1.0

var TEXTBOOK_ULT_CAMERA_DISTANCE: float = 62.0 # 终末技镜头保证范围圈与蘑菇云进入视野

var TEXTBOOK_GIFT_APPLE_CHANCE: float = 0.14
var TEXTBOOK_GIFT_APPLE_HEAL: int = 6
var TEXTBOOK_GIFT_ORB_SPEED: float = 14.0
var TEXTBOOK_GIFT_TIME_MULT: float = 0.25

# === 奶龙 Boss ===
var NAILONG_BIRTHDAY_DURATION: float = 7.0
var NAILONG_LETTER_DELAY: float = 0.12
var NAILONG_REQUIRE_TIMEWARP: bool = false
var NAILONG_MIN_WANTED: int = 12
var NAILONG_REQUIRED_BOSSES: int = 2
var NAILONG_HP_MULT: int = 3
var NAILONG_HEIGHT: float = 4.2
var NAILONG_HIT_RADIUS: float = 1.2
var NAILONG_STAND_ALPHA: float = 0.6 # 二阶段替身透明度（偏蓝紫，和本体区分）
var NAILONG_ANIM_FPS: float = 11.0
var NAILONG_DAMAGE: int = 10
var NAILONG_POINT_DELAY: float = 1.0
var NAILONG_SLAM_RADIUS: float = 3.5
var NAILONG_LAND_RECOVERY: float = 0.65
var NAILONG_JUMP_HEIGHT: float = 5.0
var NAILONG_CHARGE_DELAY: float = 0.6
var NAILONG_KICK_SPEED: float = 15.0
var NAILONG_BRIDGE_SPEED: float = 19.0
var NAILONG_SNAKE_FREQUENCY: float = 8.0
var NAILONG_SNAKE_AMPLITUDE: float = 12.0
var NAILONG_CONTACT_TICK: float = 0.3
var NAILONG_CONTACT_RADIUS: float = 2.0
var NAILONG_LAUGH_PULSE: float = 0.65
var NAILONG_LAUGH_RADIUS: float = 10.0
var NAILONG_PASSIVE_INTERVAL: float = 10.0
var NAILONG_PASSIVE_DURATION: float = 2.0
var NAILONG_MOVE_DURATION: float = 2.2
var NAILONG_MOVE_GAP: float = 0.5
var NAILONG_REST_DURATION: float = 3.0
var NAILONG_REST_HEAL: int = 3
var NAILONG_REST_DAMAGE_MULT: float = 0.5
var NAILONG_WAKE_DAMAGE: int = 30
var NAILONG_HEAL_TICK: float = 1.0
var NAILONG_PREDICTION_TIME: float = 0.65
var NAILONG_THUMBS_MULT: float = 1.5
var NAILONG_TELEPORT_DISTANCE: float = 4.0
var NAILONG_KNOCKBACK: float = 2.0
var NAILONG_KNOCKBACK_DURATION: float = 0.25
var NAILONG_WAVE_SPEED: float = 9.0
var NAILONG_WAVE_BAND: float = 0.6
var NAILONG_BULLET_INTERVAL: float = 0.22
var NAILONG_BULLET_SPEED: float = 15.0
var NAILONG_BULLET_RADIUS: float = 0.18
var NAILONG_BULLET_HIT_RADIUS: float = 0.65
var NAILONG_BULLET_LIFETIME: float = 4.0
var NAILONG_HAZARD_RADIUS: float = 1.1
var NAILONG_HAZARD_DAMAGE: int = 2
var NAILONG_HAZARD_TICK: float = 0.7
var NAILONG_HAZARD_DURATION: float = 4.0
var NAILONG_SLOW_DURATION: float = 0.9
var NAILONG_ENTRANCE_HEIGHT: float = 10.0
var NAILONG_ENTRANCE_DURATION: float = 1.0
var NAILONG_IMPACT_TRAUMA: float = 0.5
var NAILONG_ARENA_MARGIN: float = 3.0
var NAILONG_TRANSITION_DURATION: float = 3.0
var NAILONG_CALM_MULT: float = 0.7
var NAILONG_ARMOR_MULT: float = 0.3
var NAILONG_DIVINE_DURATION: float = 4.0
var NAILONG_WHEEL_INTERVAL: float = 12.0
var NAILONG_SPIN_DURATION: float = 2.0
var NAILONG_SPIN_TURNS: float = 3.0
var NAILONG_FIRST_SPIN_DELAY: float = 0.2
var NAILONG_POINTER_OFFSET: float = 0.42
var NAILONG_WHEEL_RADIUS: float = 145.0
var NAILONG_NIGHT_ALPHA: float = 0.56 # 奶月夜四周径向暗角最大浓度（中心区域完全透明 0.0）
var NAILONG_NIGHT_SUN_COLOR: Color = Color(0.60, 0.76, 1.0) # 奶月夜 3D 主光冷月色
var NAILONG_NIGHT_SUN_ENERGY: float = 0.68 # 奶月夜 3D 主光能量（白天 1.35）
var NAILONG_NIGHT_FILL_COLOR: Color = Color(0.48, 0.62, 0.94) # 奶月夜镜头补光冷月色
var NAILONG_NIGHT_FILL_ENERGY: float = 0.20 # 奶月夜镜头补光能量（白天 0.45）
var NAILONG_NIGHT_AMBIENT_COLOR: Color = Color(0.18, 0.22, 0.48) # 奶月夜蓝紫环境光
var NAILONG_NIGHT_AMBIENT_ENERGY: float = 0.30 # 奶月夜环境光能量（白天 0.48）
var NAILONG_NIGHT_FOG_COLOR: Color = Color(0.12, 0.17, 0.40) # 奶月夜蓝紫雾色
var NAILONG_NIGHT_FOG_ENERGY: float = 0.55 # 奶月夜雾亮度
var NAILONG_NIGHT_BG_COLOR: Color = Color(0.025, 0.032, 0.095) # 奶月夜深蓝夜空背景
var NAILONG_NIGHT_EXPOSURE: float = 1.04 # 奶月夜曝光度
var NAILONG_MOON_POOL_COLOR: Color = Color(0.84, 0.92, 1.0) # 战斗中心月光聚光颜色
var NAILONG_MOON_POOL_ENERGY: float = 6.2 # 战斗中心柔和月光补光能量
var NAILONG_MOON_POOL_RANGE: float = 34.0 # 战斗中心月光聚光照射距离（米）
var NAILONG_MOON_POOL_ANGLE: float = 38.0 # 战斗中心月光聚光锥半角（度）
var NAILONG_MOON_POOL_HEIGHT: float = 14.5 # 战斗中心月光聚光高度（米）
var NAILONG_MOON_SCREEN_X: float = 0.968 # 奶月屏幕横向位置（退居右上角，右侧略出画）
var NAILONG_MOON_SCREEN_Y: float = 152.0 # 奶月屏幕纵向位置（NEWS 电视图标下方，保留奶蛙眼睛）
var NAILONG_MOON_SIZE: float = 104.0 # 奶月柔和尺寸（像素，退为背景光源不抢戏）
var NAILONG_SKY_WHEEL_RADIUS: float = 84.0 # 二阶段 P5 主角轮盘半径（像素）
var NAILONG_SKY_WHEEL_X: float = 0.100 # 二阶段轮盘横向位置（左侧中段，与右上奶月分居两侧）
var NAILONG_SKY_WHEEL_Y: float = 326.0 # 二阶段轮盘纵向位置（左上 HUD 与左下立绘之间的空档）
var NAILONG_BODY_FADE_ALPHA: float = 0.4 # 替身贴近时本体最低不透明度
var NAILONG_MOON_RISE_DURATION: float = 3.0
var NAILONG_MOON_FADE_DURATION: float = 1.5
var NAILONG_LOVE_HEAL: int = 3
var NAILONG_EVIL_MULT: float = 2.0
var NAILONG_RAGE_MULT: float = 1.6
var NAILONG_HAPPY_DURATION: float = 4.0
var NAILONG_RAIN_DAMAGE: int = 1
var NAILONG_DIVINE_RADIUS: float = 1.8
var NAILONG_DIVINE_INTERVAL: float = 1.1
var NAILONG_BEAM_DELAY: float = 0.7
var NAILONG_POLICE_HEIGHT: float = 1.8
var NAILONG_ALLY_SPEED: float = 4.0
var NAILONG_ALLY_REACH: float = 3.0
var NAILONG_ALLY_INTERVAL: float = 1.7
var NAILONG_ALLY_DAMAGE: int = 1
var NAILONG_ALLY_MAX: int = 3
var NAILONG_BUBBLE_DURATION: float = 5.0
var NAILONG_FAMILY_HP: int = 18
var NAILONG_FAMILY_TANK_HP: int = 60
var NAILONG_FAMILY_RADIUS: float = 0.6
var NAILONG_FAMILY_HEIGHT: float = 1.6
var NAILONG_FAMILY_SMALL_HEIGHT: float = 0.7
var NAILONG_FAMILY_SPEED: float = 4.0
var NAILONG_FAMILY_DOU_SPEED_MULT: float = 2.4
var NAILONG_FAMILY_EGG_SPEED_MULT: float = 1.5
var NAILONG_FAMILY_EGG_ROLL_SPEED: float = 5.0
var NAILONG_FAMILY_DAMAGE: int = 4
var NAILONG_FAMILY_FIRST_MIN: float = 0.8
var NAILONG_FAMILY_FIRST_MAX: float = 1.5
var NAILONG_FAMILY_SKILL_INTERVAL: float = 3.2
var NAILONG_FAMILY_JUMP_DURATION: float = 1.0
var NAILONG_FAMILY_JUMP_RADIUS: float = 2.5
var NAILONG_FAMILY_JUMP_HEIGHT: float = 3.5
var NAILONG_FAMILY_CONTACT_RADIUS: float = 1.3
var NAILONG_FAMILY_BITE_INTERVAL: float = 2.0
var NAILONG_FAMILY_STEAL_RADIUS: float = 12.0
var NAILONG_FAMILY_AURA_RADIUS: float = 3.0
var NAILONG_FAMILY_TANK_REDUCTION: float = 0.5
var NAILONG_DOG_SEEK_PERIOD: float = 4.0
var NAILONG_CAT_REVEAL_RADIUS: float = 4.0
var NAILONG_CAT_HIDDEN_ALPHA: float = 0.08
var NAILONG_MEME_HEIGHT: float = 0.7
var NAILONG_CHICKEN_MAX_EGGS: int = 2
var NAILONG_BOTTLE_HEAL: int = 6
var NAILONG_TEA_RADIUS: float = 5.0
var NAILONG_TEA_HALF_ANGLE: float = 45.0
var NAILONG_TEA_DELAY: float = 0.7
var NAILONG_TEA_HEAL: int = 4
var NAILONG_FAMILY_WAVE_SIZE: int = 4
var NAILONG_FAMILY_SPACING: float = 2.5
var NAILONG_FAMILY_WAVE_GAP: float = 2.0
var NAILONG_P3_ATTACK_INTERVAL: float = 8.0
var NAILONG_PET_BONUSES: Array = [
	{"magnet": 1.5, "coins": 1.15}, {"hp": 1.25, "knockback": 0.5},
	{"damage": 1.2}, {"speed": 1.15},
	{"hp": 1.08, "damage": 1.08, "speed": 1.08, "coins": 1.08, "attack_speed": 1.08},
	{"crit": 0.15}, {"dash_cooldown": 0.75, "dash_distance": 1.25}, {},
	{"attack_speed": 1.15}, {}, {}, {"food_heal": 2.0, "drops": 1.3}]
var NAILONG_PET_HEIGHT: float = 1.36 # 主角 1.7m 的 0.8 倍
var NAILONG_PET_FOLLOW_SPEED: float = 5.0
var NAILONG_PET_TICK: float = 3.0
var NAILONG_PET_REGION_SIZE: float = 25.0
var NAILONG_PET_ROAR_RADIUS: float = 8.0
var NAILONG_PET_ROAR_DURATION: float = 2.0
var NAILONG_PET_DODGE_INTERVAL: float = 30.0
var NAILONG_PET_SHIELD_INTERVAL: float = 20.0
var NAILONG_PET_HEAL: int = 2
var NAILONG_PET_BITE_RADIUS: float = 4.0
var NAILONG_PET_ASSIST_RADIUS: float = 8.0
var NAILONG_PET_ASSIST_DAMAGE: int = 5
var NAILONG_PET_STEAL_CASH: int = 12
var NAILONG_PET_PHANTOM_DURATION: float = 0.7
var NAILONG_POWER_INTERVAL: float = 20.0
var NAILONG_POWER_RADIUS: float = 62.0
var NAILONG_POWER_PHANTOM_HEIGHT: float = 2.4
var NAILONG_POWER_WHEEL_POS: Vector2 = Vector2(104.0, 196.0) # 打败奶蛙后玩家轮盘：左上角，存活/消灭栏下方
var NAILONG_POWER_PHANTOM_BACK: float = 0.55 # 虚影在人物身后的距离（米，远离镜头方向）
var NAILONG_POWER_PHANTOM_LIFT: float = 0.25 # 虚影比人物高出的量（米）
var NAILONG_POWER_DAMAGE_REDUCTION: float = 0.5
var NAILONG_POWER_INVULNERABLE: float = 3.0
var NAILONG_POWER_COIN_MULT: float = 2.0
var NAILONG_POWER_TICK: float = 1.0
var NAILONG_POWER_HEAL: int = 2
var NAILONG_POWER_RAIN_RADIUS: float = 12.0
var NAILONG_POWER_FIRE_DAMAGE: int = 5
var NAILONG_AUTOPLAY_TIMEOUT: float = 280.0
var NAILONG_AUTOPLAY_REWARD_DURATION: float = 30.0
var NAILONG_AUTOPLAY_FORM_HOLD: float = 5.0
var NAILONG_AUTOPLAY_WAVE_HOLD: float = 7.0
var NAILONG_AUTOPLAY_DAMAGE: int = 10000
var NAILONG_WHEEL_WORLD_SIZE: float = 6.0
var NAILONG_WHEEL_WORLD_HEIGHT: float = 3.5
var NAILONG_WHEEL_BACK_OFFSET: float = 1.6

var NAILONG_CAMERA_DISTANCE: float = 29.0
var NAILONG_CAMERA_FOCUS_HEIGHT: float = 2.8
var NAILONG_FAMILY_DOU_RADIUS: float = 0.23
var NAILONG_FISH_UNDERGROUND_ALPHA: float = 0.12
var NAILONG_PET_FOOD_RADIUS: float = 1.5
var NAILONG_PET_FOOD_HEAL: int = 5


# --- 奶蛙战斗手感重做参数（修正 3） ---
var NAILONG_CLOSE_RANGE: float = 5.0 # 近身选招判定阈值（米，<5m 优先就是你/飞踢/捧腹大笑）
var NAILONG_HIT_RADIUS_WIDTH_RATIO: float = 0.46 # 受击基础半径相对当前贴纸世界宽度的比例
var NAILONG_HIT_RADIUS_MIN: float = 1.25 # 瘦姿势最小受击半径（米）
var NAILONG_HIT_RADIUS_MAX: float = 3.10 # 宽姿势最大等效受击半径（米）
var NAILONG_WIDE_POSTURE_WIDTH: float = 3.45 # 超过该世界宽度时启用多圆全身受击判定（米）
var NAILONG_SPRITE_PITCH_RATIO: float = 0.68 # 立牌朝向相机的基础倾角比例（保留 3D 前倾/侧倾透视）
var NAILONG_IDLE_CHASE_SPEED: float = 4.6 # 奶蛙招式间隙游走追击速度（米/秒）
var NAILONG_IDLE_KEEP_DIST: float = 3.4 # 游走追击停步距离（米）
var NAILONG_IDLE_GAP: float = 0.55 # 两招之间的基础游走间隔（秒）
var NAILONG_P3_IDLE_GAP_MULT: float = 3.0 # 三阶段本体出招间隔倍率（配合奶家人不抢戏）
var NAILONG_AFTERIMAGE_INTERVAL: float = 0.065 # 出招高速移动时残影生成间隔（秒）
var NAILONG_AFTERIMAGE_LIFETIME: float = 0.28 # 单片残影淡出时长（秒）
var NAILONG_HIT_FLASH_SEC: float = 0.11 # 奶蛙受击闪白时长（秒）
var NAILONG_HIT_SHAKE_SEC: float = 0.16 # 奶蛙受击抖动时长（秒）

# 招式 1：就是你！（point，圆形预警 + 蓄力起跳砸地）
var NAILONG_POINT_WINDUP_SEC: float = 0.96 # 蓄力+起跳总前摇时长（秒）
var NAILONG_POINT_CROUCH_RATIO: float = 0.30 # 前摇中地面压扁蓄力占比
var NAILONG_POINT_TRACK_RATIO: float = 0.42 # 前摇前段轻微跟踪玩家占比，之后锁定红圈
var NAILONG_POINT_ACTIVE_SEC: float = 0.18 # 砸地判定与压扁瞬间时长（秒）
var NAILONG_POINT_RECOVERY_SEC: float = 0.68 # 落地喘气硬直（秒）
var NAILONG_POINT_JUMP_HEIGHT: float = 6.2 # 起跳最高高度（米）
var NAILONG_POINT_DAMAGE: int = 13 # 砸地命中伤害
var NAILONG_POINT_KNOCKBACK: float = 4.0 # 砸地击退距离（米）

# 招式 2：奶蛙飞踢（kick，ChargeLineWarningNode + 胶囊体判定 + 撞墙反弹）
var NAILONG_KICK_WINDUP_SEC: float = 0.68 # 飞踢蓄力预警时长（秒）
var NAILONG_KICK_BOUNCE_WINDUP_SEC: float = 0.22 # 撞墙反弹停顿+二段线预警时长（秒）
var NAILONG_KICK_RECOVERY_SEC: float = 0.58 # 飞踢收招硬直（秒）
var NAILONG_KICK_DIST: float = 13.5 # 飞踢单段最大冲刺距离（米）
var NAILONG_KICK_BOUNCE_DIST: float = 9.5 # 反弹段最大冲刺距离（米）
var NAILONG_KICK_WIDTH: float = 2.4 # 飞踢预警宽度与胶囊体直径（米）
var NAILONG_KICK_DASH_SPEED: float = 19.0 # 飞踢冲刺速度（米/秒）
var NAILONG_KICK_DAMAGE: int = 12 # 飞踢命中伤害（单次）
var NAILONG_KICK_KNOCKBACK: float = 3.8 # 飞踢击退距离（米）

# 招式 3：下腰倒爬（bridge，宽长方形预警 + 长方形判定）
var NAILONG_BRIDGE_WINDUP_SEC: float = 0.72 # 倒爬压低蓄力预警时长（秒）
var NAILONG_BRIDGE_RECOVERY_SEC: float = 0.62 # 倒爬收招硬直（秒）
var NAILONG_BRIDGE_DIST: float = 13.0 # 倒爬直线冲刺总长（米）
var NAILONG_BRIDGE_WIDTH: float = 4.4 # 倒爬长方形预警与判定宽度（米，贴合拱桥宽度）
var NAILONG_BRIDGE_DASH_SPEED: float = 19.5 # 倒爬冲刺速度（米/秒）
var NAILONG_BRIDGE_DAMAGE: int = 12 # 倒爬命中伤害（单次）
var NAILONG_BRIDGE_KNOCKBACK: float = 3.4 # 倒爬击退距离（米）

# 招式 4：蛇形扭动（snake，波浪路径预警 + 沿路径判定 + 黄色/红色地面）
var NAILONG_SNAKE_WINDUP_SEC: float = 0.74 # 蛇形盘身蓄力预警时长（秒）
var NAILONG_SNAKE_RECOVERY_SEC: float = 0.58 # 蛇形收招硬直（秒）
var NAILONG_SNAKE_DIST: float = 13.5 # 蛇形前进主轴长度（米）
var NAILONG_SNAKE_WIDTH: float = 2.6 # 蛇形波浪带宽度（米，半宽 1.3m）
var NAILONG_SNAKE_WAVE_FREQ: float = 0.56 # 蛇形空间角频率（rad/m，平滑大 S 弯且预警带无自交折角）
var NAILONG_SNAKE_WAVE_AMP: float = 1.75 # 蛇形横向摆幅（米）
var NAILONG_SNAKE_DASH_SPEED: float = 14.5 # 蛇形沿主轴推进速度（米/秒）
var NAILONG_SNAKE_HAZARD_STEP: float = 2.5 # 蛇形每推进多少米落一滩地面伤害（米）
var NAILONG_SNAKE_DAMAGE: int = 11 # 蛇形命中伤害（单次）
var NAILONG_SNAKE_KNOCKBACK: float = 2.8 # 蛇形击退距离（米）

# 招式 5：仰天大笑（laugh_up，双圈预警 + 3 圈哈哈哈扩散波环）
var NAILONG_LAUGH_WINDUP_SEC: float = 0.68 # 仰天蓄力预警时长（秒）
var NAILONG_LAUGH_ACTIVE_SEC: float = 1.35 # 连续大笑出波总时长（秒）
var NAILONG_LAUGH_RECOVERY_SEC: float = 0.58 # 大笑收招喘气硬直（秒）
var NAILONG_LAUGH_WAVE_COUNT: int = 3 # 仰天大笑波环总数
var NAILONG_LAUGH_WARN_INNER: float = 4.6 # 预警内圈半径（米）
var NAILONG_LAUGH_WARN_OUTER: float = 9.6 # 预警外圈半径（米）
var NAILONG_LAUGH_DAMAGE: int = 10 # 单圈笑声冲击波伤害

# 招式 6：捧腹大笑（belly_laugh，蓄力震波 + 长喘气输出窗口）
var NAILONG_BELLY_WINDUP_SEC: float = 0.58 # 捧腹蓄力预警时长（秒）
var NAILONG_BELLY_ACTIVE_SEC: float = 0.45 # 爆笑震波瞬间时长（秒）
var NAILONG_BELLY_RECOVERY_SEC: float = 1.55 # 捧腹大笑硬直输出窗口（秒）
var NAILONG_BELLY_WARN_RADIUS: float = 4.6 # 捧腹预警圈半径（米）
var NAILONG_BELLY_WAVE_RADIUS: float = 8.2 # 捧腹扩散波半径（米）
var NAILONG_BELLY_DAMAGE: int = 8 # 捧腹笑声波伤害

# 招式 7：比划比划（gesture，扇形+瞄准线预警 + 两轮可弹反弹幕）
var NAILONG_GESTURE_WINDUP_SEC: float = 0.66 # 比划瞄准线预警时长（秒）
var NAILONG_GESTURE_ACTIVE_SEC: float = 0.72 # 两轮弹幕发射总时长（秒）
var NAILONG_GESTURE_RECOVERY_SEC: float = 0.56 # 比划收招硬直（秒）
var NAILONG_GESTURE_RANGE: float = 13.5 # 扇形与瞄准线预警射程（米）
var NAILONG_GESTURE_HALF_DEG: float = 24.0 # 弹幕扇形半角（度）
var NAILONG_GESTURE_VOLLEY_COUNT: int = 2 # 弹幕齐射波次
var NAILONG_GESTURE_BULLETS_PER_VOLLEY: int = 5 # 每波奶黄色子弹数
var NAILONG_GESTURE_DAMAGE: int = 9 # 单颗奶黄子弹伤害

# 招式 8：害羞挥手（shy_wave，落点红圈预警 + 瞬移现身冲击）
var NAILONG_SHY_WINDUP_SEC: float = 0.68 # 害羞蓄力与落点预警时长（秒）
var NAILONG_SHY_ACTIVE_SEC: float = 0.26 # 瞬移现身瞬间时长（秒）
var NAILONG_SHY_RECOVERY_SEC: float = 0.54 # 现身后害羞硬直（秒）
var NAILONG_SHY_RADIUS: float = 3.2 # 瞬移落点预警与冲击判定半径（米）
var NAILONG_SHY_DAMAGE: int = 10 # 瞬移现身冲击伤害
var NAILONG_SHY_KNOCKBACK: float = 2.8 # 瞬移冲击击退距离（米）

# 穿插小动作（两招之间短暂停顿，不占完整回合）
var NAILONG_INTERLUDE_EVERY: int = 2 # 每隔几招穿插一次小动作（点赞/思考/躺平）
var NAILONG_INTERLUDE_BUFF_SEC: float = 0.78 # 点赞/深度思考穿插动作时长（秒）
var NAILONG_INTERLUDE_REST_SEC: float = 1.65 # 躺平回血穿插动作时长（秒）
var NAILONG_INTERLUDE_REST_TICK: float = 0.55 # 躺平小憩回血间隔（秒）

# --- 三阶段 v3：奶家连携技参数（修正 4B） ---
var NAILONG_P3_COMBO_GAP: float = 0.65 # 三阶段连携技间隙游走时长（秒）
var NAILONG_P3_CLOSE_RANGE: float = 5.5 # 三阶段近身连携选招距离阈值（米）
var NAILONG_P3_BOTTLE_HP_RATIO: float = 0.22 # 触发奶瓶喂奶的 Boss 总血量比例（约三阶段半血以下）
var NAILONG_P3_BOTTLE_HP: int = 24 # 奶瓶血量（玩家打爆即中断回血）
var NAILONG_P3_BOTTLE_HEAL_TICK: float = 0.65 # 奶瓶每次喂奶回血间隔（秒）
var NAILONG_P3_BOTTLE_HEAL_AMT: int = 12 # 奶瓶每次喂奶回血量
var NAILONG_P3_BOTTLE_DURATION: float = 4.2 # 奶瓶最大持续喂奶时长（秒）
var NAILONG_P3_BOTTLE_STAGGER_SEC: float = 2.4 # 打爆奶瓶后奶蛙晕眩硬直时长（秒）
var NAILONG_P3_BOTTLE_COOLDOWN: float = 16.0 # 奶瓶喂奶冷却时长（秒）
var NAILONG_P3_FINALE_HP_RATIO: float = 0.14 # 触发终结技“全家福”的 Boss 总血量比例（低血量一次）
var NAILONG_P3_EGG_HP: int = 10 # 奶蛋回旋中每颗奶蛋可被打碎的血量
var NAILONG_P3_DOU_NAI_SPEED_MULT: float = 1.35 # 豆奶复读加速倍率
var NAILONG_P3_CAMEO_SCALE_MIN: float = 1.45 # 奶家人连携临时演员最小高度（米，约奶蛙 1/3）
var NAILONG_P3_CAMEO_SCALE_STD: float = 1.80 # 奶家人连携临时演员标准高度（米，约奶蛙 0.43 倍）
var NAILONG_P3_CAMEO_SCALE_BIG: float = 2.10 # 西格玛奶连携临时演员高度（米，约奶蛙 1/2）

# --- 二阶段本体形态专属出招参数（修正 5） ---
var NAILONG_P2_POSE_HEIGHT_SCALE: float = 1.12 # form_moves 516px 统一画布高度微调系数（不按单图拉伸）
var NAILONG_P2_MOVE_SPEED: float = 5.0 # 二阶段本体招式间隙移动靠近速度（米/秒）
var NAILONG_P2_KEEP_DIST: float = 3.6 # 二阶段本体移动靠近停步距离（米）
var NAILONG_P2_MOVE_GAP: float = 0.65 # 两招之间的走动间隔（秒）
var NAILONG_P2_FORM_FIRST_GAP: float = 0.35 # 切形态后首次出招前短暂间隔（秒）

# 0. 慈爱 cien —— 爱的抱抱（扇形预警 + 扑出熊抱回血 + 前摇打够伤害可打断）
var NAILONG_P2_CIEN_WINDUP_SEC: float = 0.92 # 张手蓄力飘爱心前摇（秒）
var NAILONG_P2_CIEN_ACTIVE_SEC: float = 0.42 # 扑出熊抱持续时长（秒）
var NAILONG_P2_CIEN_RECOVERY_SEC: float = 1.05 # 抱自己陶醉硬直（秒）
var NAILONG_P2_CIEN_INTERRUPT_RECOVERY_SEC: float = 1.65 # 前摇被打断后的延长硬直（秒）
var NAILONG_P2_CIEN_INTERRUPT_DAMAGE: int = 12 # 前摇累计受此伤害可打断爱的抱抱
var NAILONG_P2_CIEN_RANGE: float = 6.2 # 扇形预警与熊抱判定半径（米）
var NAILONG_P2_CIEN_HALF_DEG: float = 34.0 # 扇形预警与熊抱判定半角（度）
var NAILONG_P2_CIEN_LUNGE_DIST: float = 4.6 # 扑出熊抱位移距离（米）
var NAILONG_P2_CIEN_DAMAGE: int = 11 # 熊抱命中玩家扣血
var NAILONG_P2_CIEN_HEAL: int = 24 # 熊抱命中给奶蛙自身回血量
var NAILONG_P2_CIEN_KNOCKBACK: float = 2.6 # 熊抱命中击退距离（米）

# 1. 平静 pingjing —— 禅定一掌（浮空打坐 + 静止领域减速圆 + 直线大掌风）
var NAILONG_P2_PINGJING_WINDUP_SEC: float = 0.90 # 盘腿浮空展开领域与掌风预警（秒）
var NAILONG_P2_PINGJING_ACTIVE_SEC: float = 0.56 # 推出大掌风持续时长（秒）
var NAILONG_P2_PINGJING_RECOVERY_SEC: float = 0.95 # 闭眼收势硬直（秒）
var NAILONG_P2_PINGJING_FLOAT_HEIGHT: float = 1.15 # 盘腿打坐浮空高度（米）
var NAILONG_P2_PINGJING_FIELD_RADIUS: float = 6.2 # 静止领域圆半径（米）
var NAILONG_P2_PINGJING_FIELD_SLOW: float = 0.48 # 静止领域内玩家移速倍率
var NAILONG_P2_PINGJING_WIDTH: float = 3.6 # 大掌风矩形预警与判定宽度（米）
var NAILONG_P2_PINGJING_LENGTH: float = 13.0 # 大掌风矩形预警与判定长度（米）
var NAILONG_P2_PINGJING_DAMAGE: int = 12 # 大掌风命中伤害
var NAILONG_P2_PINGJING_KNOCKBACK: float = 4.5 # 大掌风命中击退距离（米）

# 2. 绷住 bengzhu —— 三连砸地（霸体秀肌肉 + 冲击环递增三砸 + 长硬直）
var NAILONG_P2_BENGZHU_WINDUP_SEC: float = 0.72 # 秀二头肌第一拳前摇（秒）
var NAILONG_P2_BENGZHU_SLAM_GAP_SEC: float = 0.52 # 第二、三拳间隔与预警时长（秒）
var NAILONG_P2_BENGZHU_RECOVERY_SEC: float = 1.75 # 三连砸地完撑膝喘气长硬直（秒）
var NAILONG_P2_BENGZHU_R1: float = 3.8 # 第一拳冲击环预警与判定半径（米）
var NAILONG_P2_BENGZHU_R2: float = 5.6 # 第二拳冲击环预警与判定半径（米）
var NAILONG_P2_BENGZHU_R3: float = 7.4 # 第三拳冲击环预警与判定半径（米）
var NAILONG_P2_BENGZHU_DAMAGE: int = 12 # 单拳砸地伤害
var NAILONG_P2_BENGZHU_KNOCKBACK: float = 3.8 # 砸地击退距离（米）

# 3. 深度思考 sikao —— 思考者石化（石化期间无敌 + 速度预判思想泡泡 + 石像碎裂晃晕）
var NAILONG_P2_SIKAO_WINDUP_SEC: float = 1.85 # 石像无敌飘泡泡与预警总时长（秒）
var NAILONG_P2_SIKAO_ACTIVE_SEC: float = 0.55 # 泡泡炸完石像碎裂掉碎石时长（秒）
var NAILONG_P2_SIKAO_RECOVERY_SEC: float = 1.45 # 石像碎裂后晃晕硬直（秒）
var NAILONG_P2_SIKAO_BUBBLE_COUNT: int = 4 # 依次飘出的思想泡泡数量
var NAILONG_P2_SIKAO_BUBBLE_RADIUS: float = 2.6 # 单个思想泡泡预警与爆炸半径（米）
var NAILONG_P2_SIKAO_PREDICT_SEC: float = 0.65 # 按玩家当前速度预判落点提前量（秒）
var NAILONG_P2_SIKAO_DAMAGE: int = 11 # 思想泡泡爆炸伤害
var NAILONG_P2_SIKAO_KNOCKBACK: float = 2.8 # 泡泡爆炸击退距离（米）

# 4. 恶魔 emo —— 恶魔冲锋 + 喷火（直线预警冲锋留火 + 停下扇形喷火）
var NAILONG_P2_EMO_WINDUP_SEC: float = 0.72 # 低头蓄力直线预警（秒）
var NAILONG_P2_EMO_CHARGE_WIDTH: float = 2.8 # 恶魔冲锋预警与胶囊宽度（米）
var NAILONG_P2_EMO_CHARGE_DIST: float = 12.5 # 恶魔冲锋最大距离（米）
var NAILONG_P2_EMO_CHARGE_SPEED: float = 19.5 # 恶魔冲锋速度（米/秒）
var NAILONG_P2_EMO_FIRE_STEP: float = 2.4 # 冲锋沿途留火间隔（米）
var NAILONG_P2_EMO_CHARGE_DAMAGE: int = 13 # 恶魔冲锋撞击伤害
var NAILONG_P2_EMO_BREATH_WARN_SEC: float = 0.48 # 停下后扇形喷火预警时长（秒）
var NAILONG_P2_EMO_BREATH_ACTIVE_SEC: float = 0.45 # 扇形喷火持续演出时长（秒）
var NAILONG_P2_EMO_BREATH_RADIUS: float = 6.8 # 扇形喷火预警与判定半径（米）
var NAILONG_P2_EMO_BREATH_HALF_DEG: float = 38.0 # 扇形喷火预警与判定半角（度）
var NAILONG_P2_EMO_BREATH_DAMAGE: int = 12 # 扇形喷火伤害
var NAILONG_P2_EMO_RECOVERY_SEC: float = 0.85 # 喷火后收势硬直（秒）
var NAILONG_P2_EMO_KNOCKBACK: float = 3.6 # 冲锋与喷火击退距离（米）

# 5. 神格 shenge —— 神罚（浮空发光无敌 + 追踪紫光柱 + 十字圣光）
var NAILONG_P2_SHENGE_WINDUP_SEC: float = 0.75 # 浮空发光无敌前摇（秒）
var NAILONG_P2_SHENGE_PILLAR_COUNT: int = 3 # 依次追踪玩家的紫色光柱数
var NAILONG_P2_SHENGE_PILLAR_DELAY: float = 0.58 # 每根光柱预警到砸下间隔（秒）
var NAILONG_P2_SHENGE_PILLAR_RADIUS: float = 2.3 # 紫色光柱预警与判定半径（米）
var NAILONG_P2_SHENGE_PILLAR_DAMAGE: int = 11 # 单根紫色光柱伤害
var NAILONG_P2_SHENGE_CROSS_DELAY: float = 0.62 # 十字圣光预警时长（秒）
var NAILONG_P2_SHENGE_CROSS_WIDTH: float = 2.8 # 十字圣光单臂宽度（米）
var NAILONG_P2_SHENGE_CROSS_LEN: float = 12.0 # 十字圣光单侧臂长（米）
var NAILONG_P2_SHENGE_CROSS_DAMAGE: int = 14 # 十字圣光伤害
var NAILONG_P2_SHENGE_FLOAT_HEIGHT: float = 1.45 # 浮空发光抬升高度（米）
var NAILONG_P2_SHENGE_RECOVERY_SEC: float = 1.15 # 神罚结束后硬直（秒）

# 6. 愤怒 fennu —— 暴走三连撞（三次快速冲撞 + 急刹调头 + 屏幕泛红）
var NAILONG_P2_FENNU_WINDUP_SEC: float = 0.62 # 握拳冒气首段预警（秒）
var NAILONG_P2_FENNU_TURN_SEC: float = 0.36 # 每次急刹调头与下段预警（秒）
var NAILONG_P2_FENNU_CHARGES: int = 3 # 连续冲撞次数
var NAILONG_P2_FENNU_WIDTH: float = 2.6 # 直线预警与冲撞胶囊宽度（米）
var NAILONG_P2_FENNU_DIST: float = 11.5 # 单段冲撞距离（米）
var NAILONG_P2_FENNU_SPEED: float = 22.0 # 暴走冲撞速度（米/秒）
var NAILONG_P2_FENNU_DAMAGE: int = 11 # 单段冲撞伤害
var NAILONG_P2_FENNU_KNOCKBACK: float = 3.6 # 冲撞击退距离（米）
var NAILONG_P2_FENNU_RECOVERY_SEC: float = 1.15 # 三连撞完急刹喘气硬直（秒）

# 7. 忧郁 youyu —— 泪如雨下（大哭散射泪弹 + 结束哭出一大滩减速水坑）
var NAILONG_P2_YOUYU_WINDUP_SEC: float = 0.72 # 眼泪喷泉前摇（秒）
var NAILONG_P2_YOUYU_ACTIVE_SEC: float = 1.15 # 抱膝痛哭散射泪弹时长（秒）
var NAILONG_P2_YOUYU_RECOVERY_SEC: float = 1.05 # 抽泣雨云硬直（秒）
var NAILONG_P2_YOUYU_RADIUS: float = 5.4 # 眼泪爆发与水坑预警半径（米）
var NAILONG_P2_YOUYU_WAVES: int = 2 # 四周散射泪弹波次
var NAILONG_P2_YOUYU_BULLETS: int = 8 # 每波四周散射泪弹数
var NAILONG_P2_YOUYU_BULLET_DAMAGE: int = 9 # 单颗泪弹伤害
var NAILONG_P2_YOUYU_SPLASH_DAMAGE: int = 10 # 泪水爆发圈内伤害
var NAILONG_P2_YOUYU_PUDDLE_RADIUS: float = 5.4 # 结束哭出的减速水坑半径（米）
var NAILONG_P2_YOUYU_PUDDLE_SLOW: float = 0.55 # 减速水坑移速倍率
var NAILONG_P2_YOUYU_PUDDLE_DAMAGE: int = 1 # 水坑周期伤害

# 8. 高兴 gaoxing —— 笑到打滚（笑到后仰 + 团球旋转滚撞 + 四脚朝天长硬直）
var NAILONG_P2_GAOXING_WINDUP_SEC: float = 0.78 # 笑到后仰前摇（秒）
var NAILONG_P2_GAOXING_WIDTH: float = 3.0 # 团球直线预警与判定宽度（米）
var NAILONG_P2_GAOXING_DIST: float = 13.0 # 团球滚撞距离（米）
var NAILONG_P2_GAOXING_SPEED: float = 17.5 # 团球滚动速度（米/秒）
var NAILONG_P2_GAOXING_SPIN_SPEED: float = 14.0 # 滚动时贴图自转角速度（弧度/秒）
var NAILONG_P2_GAOXING_DAMAGE: int = 12 # 团球撞击伤害
var NAILONG_P2_GAOXING_KNOCKBACK: float = 4.0 # 团球撞击击退距离（米）
var NAILONG_P2_GAOXING_RECOVERY_SEC: float = 2.25 # 累瘫超长输出窗口（秒）

# === 玩家开车与跳车当炸弹（街机手感） ===
var DRIVE_ENTER_RANGE: float = 2.2 # 玩家走到停放车辆旁可按 E 上车的最大表面距离（米）
var DRIVE_MAX_SPEED: float = 17.5 # 车辆最高前进速度（米/秒）
var DRIVE_REVERSE_MAX_SPEED: float = 7.0 # 车辆最高倒车速度（米/秒）
var DRIVE_ACCEL: float = 15.5 # W 键油门加速度（米/秒²）
var DRIVE_BRAKE_DECEL: float = 24.0 # 刹车/反向减速度（米/秒²）
var DRIVE_COAST_DECEL: float = 6.5 # 松油门自然减速（米/秒²）
var DRIVE_STEER_SPEED_BASE: float = 1.65 # 低速基准转向角速度（弧度/秒）
var DRIVE_STEER_SPEED_MAX: float = 2.95 # 高速转向角速度上限（弧度/秒，速度越快越灵敏但有上限）
var DRIVE_STEER_MIN_SPEED: float = 0.6 # 低于该速度不原地打转（米/秒）
var DRIVE_POLICE_MIN_SPEED: float = 2.2 # 撞击警察生效的最低车速（米/秒）
var DRIVE_POLICE_DMG_MIN: int = 3 # 低速撞警察的基础伤害
var DRIVE_POLICE_DMG_MAX: int = 16 # 满速撞警察的最大伤害
var DRIVE_POLICE_KB_SPEED_MIN: float = 11.0 # 撞飞警察最低水平初速度（米/秒）
var DRIVE_POLICE_KB_SPEED_MAX: float = 24.0 # 撞飞警察最高水平初速度（米/秒）
var DRIVE_POLICE_UP_SPEED_MIN: float = 4.2 # 撞飞警察最低垂直抛起速度（米/秒）
var DRIVE_POLICE_UP_SPEED_MAX: float = 8.8 # 撞飞警察最高垂直抛起速度（米/秒）
var DRIVE_POLICE_STUN: float = 2.4 # 撞飞警察眩晕时长（秒）
var DRIVE_PROP_MIN_SPEED: float = 2.0 # 撞击可破坏物/墙板生效的最低车速（米/秒）
var DRIVE_PROP_DMG_MIN: int = 2 # 低速撞物伤害
var DRIVE_PROP_DMG_MAX: int = 14 # 满速撞物伤害
var DRIVE_SOFT_PASS_SPEED_KEEP: float = 0.86 # 撞穿石膏墙/木头等软障碍保留的车速比例
var DRIVE_HARD_WALL_SELF_DMG_MIN: int = 2 # 撞砖墙/金属/混凝土墙时车自身最低掉血
var DRIVE_HARD_WALL_SELF_DMG_MAX: int = 4 # 满速撞硬墙时车自身最大掉血（确保必经 <=25% 冒烟着火预警期）
var DRIVE_CAR_COLLIDE_SELF_DMG_MIN: int = 2 # 撞到别的车时自身掉血下限
var DRIVE_CAR_COLLIDE_SELF_DMG_MAX: int = 5 # 撞到别的车时自身掉血上限
var DRIVE_CAR_COLLIDE_OTHER_DMG_MIN: int = 3 # 撞到别的车时对方掉血下限
var DRIVE_CAR_COLLIDE_OTHER_DMG_MAX: int = 7 # 撞到别的车时对方掉血上限
var DRIVE_CAR_PUSH_SPEED: float = 11.5 # 撞到别的车时推开对方的冲量基准速度
var DRIVE_LOW_HP_RATIO: float = 0.25 # 车血低于该比例（25%）冒黑烟+着火并提示"快跳车！"
var DRIVE_WRECK_PLAYER_DAMAGE: int = 35 # 车血归零玩家仍在车里爆炸时受到的重伤伤害
var DRIVE_WRECK_EJECT_DIST: float = 4.8 # 车内爆炸将玩家炸飞的水平距离（米）
var DRIVE_BAIL_MIN_SPEED: float = 4.2 # 低于该速度按 E 正常下车不爆炸；高于等于该速度触发跳车当炸弹
var DRIVE_BAIL_ROLL_DIST: float = 3.2 # 跳车时玩家向侧面滚出的距离（米）
var DRIVE_BAIL_ROLL_DURATION: float = 0.24 # 跳车侧滚持续时长（秒）
var DRIVE_BAIL_INVULN_DURATION: float = 0.65 # 跳车侧滚赋予玩家的短暂无敌时长（秒）
var DRIVE_BOMB_DECEL: float = 3.8 # 跳车后无人车往前冲的自然减速度（米/秒²）
var DRIVE_BOMB_STOP_SPEED: float = 1.6 # 无人车炸弹速度降到低于该阈值时自动爆炸（米/秒）
var DRIVE_BOMB_RADIUS_MIN: float = 2.8 # 低速跳车炸弹爆炸半径（米）
var DRIVE_BOMB_RADIUS_MAX: float = 6.2 # 高速跳车炸弹爆炸半径（米）
var DRIVE_BOMB_DMG_MULT_MIN: float = 0.75 # 低速跳车炸弹伤害倍率
var DRIVE_BOMB_DMG_MULT_MAX: float = 1.85 # 高速跳车炸弹伤害倍率
var DRIVE_ENGINE_NOISE_PER_SEC: float = 14.0 # 飙车时每秒产生的引擎动静值

# === 警用机甲 Boss（Lv.15 警方最终防线 · 3D 模型） ===
var MECH_SCALE: float = 1.0 # 机甲 3D 模型整体缩放（原始高度约 5.45m）
var MECH_OUTLINE_WIDTH: float = 0.032 # 机甲不透明材质背面外扩黑色描边宽度（米）
var MECH_MAX_HP: int = 1800 # 机甲最大血量
var MECH_ARMOR_MAX: int = 150 # 机甲外甲耐久值（打空触发装甲碎裂，12 秒后合上）
var MECH_ARMOR_BROKEN_DURATION: float = 12.0 # 装甲碎裂持续时长（秒）
var MECH_ENRAGE_HP_RATIO: float = 0.30 # 血量低于 30% 进入狂暴状态
var MECH_MOVE_SPEED: float = 3.5 # 走路追击基础速度（米/秒）
var MECH_ENRAGE_SPEED_MULT: float = 1.25 # 狂暴追击移速倍率
var MECH_TURN_SPEED: float = 2.4 # 机身平滑转身角速度（弧度/秒）
var MECH_BODY_RADIUS: float = 1.85 # 机甲本体水平受击/碰撞半径（米）
var MECH_ATTACK_COOLDOWN: float = 2.2 # 常规两招之间的间隔（秒）
var MECH_ENRAGE_COOLDOWN_MULT: float = 0.60 # 狂暴状态下招式间隔缩短倍率
var MECH_HURT_STAGGER_SEC: float = 0.40 # 被弹反导弹命中或装甲碎裂时后仰硬直时长（秒）
var MECH_BOMB_DAMAGE: int = 48 # 玩家炸弹/火箭弹对机甲伤害（同时削减外甲）
var MECH_CAR_GAS_DAMAGE: int = 75 # 汽车/煤气罐爆炸对机甲伤害（同时削减外甲）
var MECH_PARRY_MISSILE_DAMAGE: int = 65 # 弹反导弹/炮弹打回机甲的伤害（重创外甲）
var MECH_VEHICLE_RAM_DAMAGE_MIN: int = 36 # 玩家开车低速撞机甲伤害
var MECH_VEHICLE_RAM_DAMAGE_MAX: int = 85 # 玩家开车满速撞机甲伤害
var MECH_DEFEAT_LOSS: int = 30000 # 击败警用机甲掉落损失分/赏金
var MECH_DEFEAT_DELAY: float = 2.0 # 跪地冒黑烟到超大爆炸延迟（秒）

# 空投流程（3 架运输直升机 + 3 根钢索）
var MECH_DROP_APPROACH_SEC: float = 3.0 # 运输直升机从屏幕外飞抵落点上空耗时（秒）
var MECH_DROP_HOVER_SEC: float = 2.5 # 到落点上空悬停时长（秒）
var MECH_DROP_CARRY_HEIGHT: float = 4.0 # 吊运时机甲脚底离地高度（米）
var MECH_DROP_CABLE_HP: int = 1 # 单根钢索血量（1 下即断）
var MECH_DROP_CABLE_HIT_RADIUS: float = 2.8 # 钢索近战/爆炸命中水平判定半径（米）
var MECH_DROP_SLAM_RADIUS: float = 5.2 # 正常空投落地冲击波半径（米）
var MECH_DROP_SLAM_DAMAGE: int = 24 # 正常空投落地冲击波伤害
var MECH_DROP_SLAM_KNOCKBACK: float = 5.2 # 正常空投落地击飞距离（米）
var MECH_DROP_CUT_STUN_SEC: float = 4.0 # 钢索被打断提前摔落后硬直时长（秒）

# 招式 1：跳跃砸地
var MECH_JUMP_WINDUP_SEC: float = 0.72 # 下蹲蓄力与圆形预警时长（秒）
var MECH_JUMP_AIR_SEC: float = 0.86 # 抛物线腾空时长（秒）
var MECH_JUMP_HEIGHT: float = 6.4 # 起跳最高高度（米）
var MECH_JUMP_RADIUS: float = 4.0 # 落点红圈预警与震波判定半径（米）
var MECH_JUMP_DAMAGE: int = 22 # 跳跃砸地伤害
var MECH_JUMP_KNOCKBACK: float = 5.0 # 跳跃砸地击飞距离（米）
var MECH_JUMP_RECOVERY_SEC: float = 0.85 # 落地硬直时长（秒）

# 招式 2：火箭冲拳
var MECH_PUNCH_WINDUP_SEC: float = 0.82 # 右臂后拉蓄力与直线预警时长（秒）
var MECH_PUNCH_RANGE: float = 14.0 # 直线预警与拳头飞行最大距离（米）
var MECH_PUNCH_WIDTH: float = 2.2 # 直线预警与拳头命中宽度（米）
var MECH_PUNCH_SPEED: float = 24.0 # 铁拳飞出速度（米/秒）
var MECH_PUNCH_RETURN_SPEED: float = 22.0 # 铁拳飞回手腕速度（米/秒）
var MECH_PUNCH_DAMAGE: int = 24 # 火箭冲拳命中伤害
var MECH_PUNCH_KNOCKBACK: float = 4.8 # 火箭冲拳击飞距离（米）
var MECH_PUNCH_RECOVERY_SEC: float = 1.50 # 拳头飞回前的输出窗口硬直时长（秒）

# 招式 3：机枪扫射
var MECH_GUN_SPIN_SEC: float = 1.00 # 加特林枪管预热加速旋转+扇形预警时长（秒）
var MECH_GUN_FIRE_SEC: float = 2.00 # 常规扇形扫射时长（秒）
var MECH_GUN_ENRAGE_FIRE_SEC: float = 3.00 # 狂暴扇形扫射时长（秒）
var MECH_GUN_RANGE: float = 16.0 # 扇形预警与机枪有效射程（米）
var MECH_GUN_HALF_ANGLE_DEG: float = 34.0 # 扇形扫射半角（度）
var MECH_GUN_FIRE_INTERVAL: float = 0.12 # 机枪射速间隔（秒）
var MECH_GUN_BULLET_SPEED: float = 16.5 # 机枪子弹速度（米/秒，可见弹道）
var MECH_GUN_BULLET_DAMAGE: int = 4 # 机枪每发小伤害
var MECH_GUN_RECOVERY_SEC: float = 0.75 # 扫射结束硬直时长（秒）

# 招式 4：肩部导弹齐射
var MECH_MISSILE_WINDUP_SEC: float = 0.55 # 翻开导弹盖前摇时长（秒）
var MECH_MISSILE_COUNT_MIN: int = 5 # 齐射最少导弹枚数
var MECH_MISSILE_COUNT_MAX: int = 6 # 齐射最多导弹枚数
var MECH_MISSILE_FLIGHT_SEC: float = 1.20 # 落点小红圈到导弹落下爆炸时长（秒）
var MECH_MISSILE_BLAST_RADIUS: float = 2.2 # 单枚导弹预警圈与爆炸半径（米）
var MECH_MISSILE_DAMAGE: int = 16 # 单枚导弹爆炸伤害
var MECH_MISSILE_RECOVERY_SEC: float = 0.90 # 盖子合上收招硬直时长（秒）

# 招式 5：大喇叭喊话
var MECH_MEGA_WINDUP_SEC: float = 0.65 # 喇叭转向前方与扇形预警时长（秒）
var MECH_MEGA_ACTIVE_SEC: float = 0.55 # 声波扩散演出时长（秒）
var MECH_MEGA_RANGE: float = 11.0 # 声波扇形预警与震退射程（米）
var MECH_MEGA_HALF_ANGLE_DEG: float = 42.0 # 声波扇形半角（度）
var MECH_MEGA_DAMAGE: int = 4 # 声波微弱伤害（主要震退）
var MECH_MEGA_KNOCKBACK: float = 6.2 # 声波强力震退距离（米）
var MECH_MEGA_POLICE_BUFF_RADIUS: float = 18.0 # 激励附近警察范围（米）
var MECH_MEGA_RECOVERY_SEC: float = 0.75 # 喊话收招硬直时长（秒）

# === 三选一卡牌三渲二 3D 界面 ===
var CARD_UI_3D: bool = true # 是否启用三渲二 3D 舞台（关闭时回退原 2D 发牌与揉纸团动画）

# === 24 张 Joker 梗卡配置（前缀 MEME_） ===
var MEME_OFFER_CHANCE: float = 0.12 # 三选一每次出现 1 张未拥有梗卡的概率
var MEME_BASE_CRIT_CHANCE: float = 0.0 # 玩家通用基础暴击率（未拿 Doge 时为 0）
var MEME_CRIT_MULT: float = 2.0 # 通用暴击伤害倍率
var MEME_GAOYA_WAIT_SEC: float = 2.0 # 高雅企鹅：连续不攻击触发必暴击所需秒数
var MEME_GAOYA_CRIT_MULT: float = 2.5 # 高雅企鹅：下一次攻击必暴击倍率
var MEME_WILD_DOG_MILK_HEAL_MULT: float = 1.5 # 野生狗奶：回血掉落物治疗量倍率（+50%）
var MEME_DOGE_CRIT_ADD: float = 0.15 # Doge：暴击率增加值（+15%）
var MEME_PEDRO_INTERVAL: float = 20.0 # 跳舞小浣熊：召唤冷却间隔（秒）
var MEME_PEDRO_DURATION: float = 6.0 # 跳舞小浣熊：场上持续时间（秒）
var MEME_PEDRO_TAUNT_RADIUS: float = 6.0 # 跳舞小浣熊：吸引警察走过来的半径（米）
var MEME_TUNG_MELEE_MULT: float = 1.5 # Tung Tung Tung Sahur：近战武器伤害倍率（+50%）
var MEME_TUNG_POPUP_EVERY: int = 3 # Tung Tung Tung Sahur：每第 N 下近战命中弹出「Tung!」
var MEME_HUH_PROC_CHANCE: float = 0.20 # Huh 猫：打中警察触发原地发呆概率
var MEME_HUH_STUN_SEC: float = 2.0 # Huh 猫：发呆眩晕时长（秒）
var MEME_FINE_SPEED_BONUS: float = 0.30 # This is fine：站在火里获得的移速加成（+30%）
var MEME_FINE_POPUP_CD: float = 1.8 # This is fine：火中头顶弹字冷却（秒）
var MEME_GORILLA_RADIUS: float = 12.0 # 百人打猩猩：检测警察围攻半径（米）
var MEME_GORILLA_MIN_POLICE: int = 10 # 百人打猩猩：触发增伤所需的最少警察数量
var MEME_GORILLA_DAMAGE_MULT: float = 1.5 # 百人打猩猩：满足人数时的伤害倍率
var MEME_YANPAI_MAX_USES: int = 3 # 我要验牌：每局三选一重发次数上限
var MEME_DADE_INTERVAL: float = 45.0 # 大的要来了：天降超大炸弹冷却间隔（秒）
var MEME_DADE_WARN_SEC: float = 1.5 # 大的要来了：地面红圈与大字预警时长（秒）
var MEME_DADE_MIN_DIST: float = 4.0 # 大的要来了：相对玩家最小落点距离（米）
var MEME_DADE_MAX_DIST: float = 8.0 # 大的要来了：相对玩家最大落点距离（米）
var MEME_DADE_BLAST_RADIUS: float = 6.0 # 大的要来了：超大炸弹爆炸半径（米）
var MEME_DADE_DAMAGE_MULT: float = 1.6 # 大的要来了：超大炸弹伤害倍率
var MEME_AMIGA_DJ_INTERVAL: float = 30.0 # 阿米嘎蒂朵喵喵：DJ 时间触发周期（秒）
var MEME_AMIGA_DJ_DURATION: float = 8.0 # 阿米嘎蒂朵喵喵：DJ 时间持续时长（秒）
var MEME_AMIGA_ASPD_BONUS: float = 0.30 # 阿米嘎蒂朵喵喵：DJ 时间攻速加成（+30%）
var MEME_MUYU_MAX_MERIT: int = 100 # 电子木鱼：抵消一次致死伤害所需功德数
var MEME_MUYU_REVIVE_HP_RATIO: float = 0.30 # 电子木鱼：抵消致死后回复的最大血量比例
var MEME_MUYU_IFRAME_SEC: float = 1.5 # 电子木鱼：抵消致死后赋予的无敌时长（秒）
var MEME_MUYU_POPUP_CD: float = 0.32 # 电子木鱼：「功德+1」弹字节流冷却（秒）
var MEME_BANGBU_IFRAME_SEC: float = 1.5 # 蚌埠住了：缩进蚌壳的无敌时长（秒）
var MEME_BANGBU_REVIVE_HP_RATIO: float = 0.20 # 蚌埠住了：缩进蚌壳回复的最大血量比例
var MEME_BANGBU_COOLDOWN: float = 60.0 # 蚌埠住了：触发冷却时长（秒）
var MEME_KFC_DROP_CHANCE: float = 0.05 # 疯狂星期四：非星期四击倒警察掉 ¥50 概率
var MEME_KFC_THURSDAY_MULT: float = 2.0 # 疯狂星期四：现实星期四时的概率翻倍倍率
var MEME_KFC_CASH_AMOUNT: int = 50 # 疯狂星期四：触发时掉落的固定现金额度（¥50）
var MEME_YITUO_DURATION: float = 5.0 # 依托答辩：地面答辩区域持续时长（秒）
var MEME_YITUO_RADIUS: float = 2.4 # 依托答辩：答辩减速区半径（米）
var MEME_YITUO_SLOW_MULT: float = 0.50 # 依托答辩：警察踩上后的移速倍率（减速 50%）
var MEME_DOX_PROC_CHANCE: float = 0.10 # 灭建国是谁呀：打中警察开盒概率
var MEME_DOX_STUN_SEC: float = 2.0 # 灭建国是谁呀：开盒破防不动时长（秒）
var MEME_DOX_VULN_SEC: float = 4.0 # 灭建国是谁呀：破防后受到双倍伤害时长（秒）
var MEME_DOX_DAMAGE_MULT: float = 2.0 # 灭建国是谁呀：破防易伤伤害倍率
var MEME_FAMILY_MIST_RADIUS: float = 8.0 # 灭霸全家福·灭火器：减速白雾半径（米）
var MEME_FAMILY_MIST_DURATION: float = 5.0 # 灭霸全家福·灭火器：减速白雾持续时长（秒）
var MEME_FAMILY_MIST_SLOW_MULT: float = 0.50 # 灭霸全家福·灭火器：白雾内警察移速倍率
var MEME_FAMILY_ZAP_RADIUS: float = 6.0 # 灭霸全家福·灭蚊拍：周围电击伤害半径（米）
var MEME_FAMILY_ZAP_DAMAGE: int = 8 # 灭霸全家福·灭蚊拍：电击伤害值
var MEME_FAMILY_DOG_RADIUS: float = 16.0 # 灭霸全家福·灭鼠器：秒杀周围警犬半径（米）
var MEME_FAMILY_HORN_RADIUS: float = 10.0 # 灭霸全家福·灭国栋：大喇叭震退警察半径（米）
var MEME_FAMILY_HORN_KB_DIST: float = 7.5 # 灭霸全家福·灭国栋：震退警察距离（米）
var MEME_ROCKET_WARN_LEAD_SEC: float = 3.0 # 火箭浣熊：警察增援刷出前红圈预警提前时长（秒）
var MEME_EMO_STEP_SEC: float = 3.0 # 伤感文案灭霸：停手叠 1 层 emo 所需秒数
var MEME_EMO_MAX_STACKS: int = 5 # 伤感文案灭霸：最大 emo 层数
var MEME_EMO_DMG_PER_STACK: float = 0.40 # 伤感文案灭霸：每层 emo 增加的伤害比例（+40%）
var MEME_EMO_WAVE_RADIUS: float = 5.5 # 伤感文案灭霸：满 5 层打出时附带冲击波半径（米）
var MEME_EMO_WAVE_DAMAGE: int = 8 # 伤感文案灭霸：满 5 层冲击波基础伤害
var MEME_WONT_PLAY_HP_RATIO: float = 0.25 # 我不跟你们玩了：自动触发的血量比例阈值（<25%）
var MEME_WONT_PLAY_DURATION: float = 2.0 # 我不跟你们玩了：移速 ×2 与无敌持续时长（秒）
var MEME_WONT_PLAY_SPEED_MULT: float = 2.0 # 我不跟你们玩了：跑路移速倍率
var MEME_WONT_PLAY_CONFUSE_RADIUS: float = 7.0 # 我不跟你们玩了：周围警察懵圈半径（米）
var MEME_WONT_PLAY_CONFUSE_SEC: float = 1.0 # 我不跟你们玩了：周围警察懵圈时长（秒）
var MEME_WONT_PLAY_COOLDOWN: float = 60.0 # 我不跟你们玩了：触发冷却时长（秒）
var MEME_ANTMAN_INTERVAL: float = 15.0 # 蚁人去哪了：自动钻车周期（秒）
var MEME_ANTMAN_DELAY_SEC: float = 3.0 # 蚁人去哪了：车顶冒问号到撑爆的延迟（秒）
var MEME_ANTMAN_BOSS_HP_RATIO: float = 0.25 # 蚁人去哪了：对装甲车等 Boss 扣除的最大血量比例
var MEME_REST67_INTERVAL: float = 25.0 # 67 餐厅：展开领域冷却间隔（秒）
var MEME_REST67_RADIUS: float = 5.0 # 67 餐厅：领域半径（米）
var MEME_REST67_DURATION: float = 5.0 # 67 餐厅：领域持续时长（秒）
var MEME_JARVIS_INTERVAL: float = 8.0 # 贾维斯：自动射击周期（秒）
var MEME_JARVIS_RANGE: float = 18.0 # 贾维斯：自动索敌射程（米）
var MEME_JARVIS_MISS_CHANCE: float = 0.10 # 贾维斯：打歪并弹「已为您执行」的概率

# 难度实测：按真实时间采样，包含选卡用时
const DIFF_SAMPLE_SEC := 30.0
const DIFF_RUN_SEC := 720.0

# 通缉达到装甲车解锁等级后开始事件倒计时
const BOSS_EVENT_SEC := 120.0
const BOSS_JITTER_SEC := 20.0
const BOSS_WARNING_SEC := 5.0
const BOSS_ROTATION := ["装甲车", "直升机", "双打", "机甲"]

# 前十级保持原曲线，之后逐级复利；跟手仅提高新警察血量
const POLICE_CURVE_END := 10
const POLICE_LATE_HP := 1.13
const POLICE_LATE_DAMAGE := 1.06
const POLICE_DPS_WINDOW := 60
const POLICE_DPS_CAP := 1.6
const POLICE_DPS_POWER := 0.5
# 基线 Lv.8 约 6 DPS，按每级 0.8 外推
const POLICE_EXPECTED_DPS_PER_LEVEL := 0.8

# 每波普通增援独立抽取重型单位，分别限制存活数
const HEAVY_TANK_LV := 12
const HEAVY_HELI_LV := 16
const HEAVY_CAP := 2
const HEAVY_CHANCE := 0.08
const HEAVY_HP := 0.5
# 精英出现率、属性和词条
const ELITE_LV := 8
const ELITE_BASE := 0.08
const ELITE_STEP := 0.01
const ELITE_CAP := 0.25
const ELITE_SIZE := 1.25
const ELITE_HP := 3
const ELITE_DAMAGE := 1.5
const ELITE_CASH := 3
const ELITE_TRAITS := ["冲锋", "护盾", "狂暴"]
const ELITE_RUSH_PERIOD := 4.0
const ELITE_RUSH_TIME := 0.55
const ELITE_RUSH_SPEED := 2.3
const ELITE_BLOCK := 0.5
const ELITE_RAGE_THRESHOLD := 0.5
const ELITE_RAGE_SPEED := 1.55
# 精英脚下金圈和头顶标记
const ELITE_RING_WIDTH := 0.055
const ELITE_RING_Y := 0.07
const ELITE_LABEL_Y := 0.68
const ELITE_LABEL_SIZE := 36
const HEAVY_WRECK_SEC := 8.0 # 常规增援残骸保留秒数

# 通缉选卡与独立经验进度，经验只统计击杀和实际破坏
const CHOICE_EARLY_END := 6
const CHOICE_LEVEL_STEP := 2
const CHOICE_KILL_XP := 2
const CHOICE_BREAK_XP := 1
const CHOICE_FIRST_XP := 300
const CHOICE_XP_GROWTH := 1.25

# 地面可拾取物预算，超量的旧物件飞向玩家
const DROP_LIMIT := 120
const DROP_FLY_SEC := 0.35
const CASH_MERGE_RADIUS := 1.5
const CASH_MERGED_SCALE := 1.55
const CASH_BAG_RADIUS := 0.19
const CASH_BAG_HEIGHT := 0.40

const BOSS_MAODIE_GUARANTEE_LV := 6 # 耄耋首次叛变保底等级
const BOSS_TEXTBOOK_GUARANTEE_LV := 10 # 课本首次出场保底等级
const BOSS_NAILONG_GUARANTEE_LV := 14 # 奶龙首次出场保底等级
const BOSS_QUEUE_GAP_SEC := 20.0 # 前一场结束到下一场的最短间隔
const BOSS_WHIMSICAL_REPEAT_MULT := 1.3 # 奇思妙想再次登场的血量倍率
const BOSS_WHIMSICAL_ROTATION := ["耄耋", "课本", "奶龙"] # 奇思妙想轮换顺序

const BOSS_TARGET_SEC := {
	"装甲车": 30.0, # 装甲车目标击杀秒数
	"直升机": 30.0, # 直升机目标击杀秒数
	"机甲": 60.0, # 机甲目标击杀秒数
	"耄耋": 45.0, # 耄耋目标击杀秒数
	"课本": 50.0, # 课本目标击杀秒数
	"奶龙": 90.0, # 奶龙三个阶段合计目标秒数
}
const BOSS_HP_CAP := 60 # 血量不超过基础值的倍数
const BOSS_MIN_SEC := 34.0 # 防秒杀：按这么多秒打空一管血来放行伤害
const BOSS_BURST_SEC := 7.0 # 攒着的爆发最多顶几秒
const BOSS_OVER_KEEP := 0.25 # 超出的部分还算几成
const STAGE_HEAL := {"heavy": 0.10, "ready": 0.20, "mid": 0.15, "final": 0.35} # 打退重兵 / 决战前 / 打赢特殊 Boss / 打赢关底，回最大血量的几成
const BOSS_EXPECTED_DPS := [ # 各通缉等级的正常输出（等级, 每秒伤害），中间按直线插值
	Vector2(1, 3), Vector2(6, 16), Vector2(10, 18), Vector2(14, 32), Vector2(18, 55), Vector2(22, 95), Vector2(26, 160),
]
const BOSS_DPS_FOLLOW_CAP := 1.5 # 首领血量最多按正常输出的几倍来算
const BOSS_MIN_TARGET_RATIO := 0.45 # 再强也至少打满目标秒数的这个比例
const BOSS_MIN_DAMAGE_BINS := 5 # 有效伤害不足五个秒桶时使用期望输出

const BOSS_RUN_SEC := 900.0 # 长局实测时长，按真实秒计
const BOSS_RUN_APPROACH := 1.6 # 自动战斗近身距离
const BOSS_RUN_THROW_RANGE := 14.0 # 自动战斗投掷距离
const BOSS_RUN_THROW_SEC := 0.55 # 重型目标投掷间隔
const BOSS_RUN_JUMP_RANGE := 9.0 # 对空起跳距离

const BOSS_FOCUS_MIN_BINS := 30 # 近战首领需至少半个窗口的有效交战样本
const BOSS_FOCUS_DPS_PER_LEVEL := {
	"耄耋": 2.6, # 六级首战实测每秒约十七点，略留走位余量
	"课本": 1.4, # 十级首战约二十四秒打空三百四十点，另有终末演出
	"奶龙": 3.0, # 实测打首领的爆发明显高于打小兵，留足余量
	"机甲": 4.0, # 塔罗重做后十五级实测每秒约九十点，原血量二十秒就没了
	"装甲车": 3.4, # 九级实测每秒约三十三点，按二十八秒左右给血
}
const BOSS_RUN_MECH_THROW_SEC := 1.15 # 机甲战留出躲避和近战时间
const BOSS_RUN_DETAIL_SIZE := Vector2i(960, 540) # 出场特写分辨率
const BOSS_RUN_DETAIL_OFFSET := Vector3(0, 8, 11) # 独立取景机相对首领的位置
const BOSS_RUN_DETAIL_HEIGHT := 1.5 # 出场特写对准身躯

const BOSS_MIN_SAMPLE_BARS := 2 # 耄耋早期样本累计不足两条基础血量时回退到拟合值
const BOSS_RUN_INDOOR_OFFSET := Vector3(0, 0.45, 3.8) # 课本特写取景机置于屋顶下方

# === 警察兵种第一批（6 种，前缀 TROOP_） ===
# 1. 摩托警（Lv.4 起，同时最多 3 个）
var TROOP_MOTO_UNLOCK_LV: int = 4 # 摩托警解锁通缉等级
var TROOP_MOTO_MAX_COUNT: int = 3 # 场上同时存在的最大摩托警数量上限
var TROOP_MOTO_WEIGHT: float = 2.6 # 摩托警在补员池中的出现权重
var TROOP_MOTO_HP: int = 7 # 摩托警基础血量（参照巡警~特警档）
var TROOP_MOTO_SPEED: float = 3.6 # 摩托警下车后步行基础速度（米/秒）
var TROOP_MOTO_KILL_CASH: int = 95 # 消灭摩托警掉落基础现金
var TROOP_MOTO_WANTED_SCORE: float = 11.0 # 消灭摩托警获得的通缉进度分
var TROOP_MOTO_CHARGE_DIST: float = 25.0 # 摩托警从多远发起直线冲锋（米）
var TROOP_MOTO_REV_SEC: float = 0.6 # 摩托警冲锋前轰油门与扬尘蓄力时长（秒）
var TROOP_MOTO_CHARGE_SPEED: float = 16.5 # 摩托警直线冲锋速度（米/秒）
var TROOP_MOTO_CHARGE_DAMAGE: int = 14 # 摩托警撞中玩家的基础伤害
var TROOP_MOTO_PLAYER_KB_DIST: float = 4.2 # 摩托警把玩家撞飞的水平距离（米）
var TROOP_MOTO_MAX_CHARGES: int = 3 # 摩托警最多直线冲锋次数，用完后下车步行
var TROOP_MOTO_CRASH_STUN_SEC: float = 2.0 # 摩托警撞墙或撞车人车分离后的摔晕时长（秒）
var TROOP_MOTO_UTURN_SEC: float = 0.65 # 摩托警冲空或撞完后掉头准备再次冲锋的间隔（秒）
var TROOP_MOTO_VEHICLE_HP: int = 6 # 留在原地的可骑摩托基础血量（低于普通汽车）
var TROOP_MOTO_VEHICLE_LOSS: int = 12000 # 砸烂警用摩托计入的财产损失分
var TROOP_MOTO_MAX_SPEED: float = 22.0 # 玩家骑摩托最高前进速度（米/秒，快于汽车）
var TROOP_MOTO_REVERSE_SPEED: float = 6.5 # 玩家骑摩托最高倒车速度（米/秒）
var TROOP_MOTO_ACCEL: float = 22.0 # 玩家骑摩托油门加速度（米/秒²）
var TROOP_MOTO_STEER_BASE: float = 2.65 # 玩家骑摩托低速转向角速度（弧度/秒，更灵活）
var TROOP_MOTO_STEER_MAX: float = 4.35 # 玩家骑摩托高速转向角速度上限（弧度/秒）
var TROOP_MOTO_RAM_DMG_RATIO: float = 0.60 # 玩家骑摩托撞人伤害占汽车的比例（60%）
var TROOP_MOTO_BAIL_RADIUS_RATIO: float = 0.65 # 玩家骑摩托跳车爆炸半径占汽车的比例
var TROOP_MOTO_BAIL_DMG_RATIO: float = 0.65 # 玩家骑摩托跳车爆炸伤害占汽车的比例

# 2. 拦路警车（Lv.6 起，同时最多 2 辆）
var TROOP_ROADBLOCK_UNLOCK_LV: int = 6 # 拦路警车解锁通缉等级
var TROOP_ROADBLOCK_MAX_COUNT: int = 2 # 场上同时存在的最大拦路警车数量上限
var TROOP_ROADBLOCK_WEIGHT: float = 2.0 # 拦路警车调度权重
var TROOP_ROADBLOCK_CHANCE: float = 0.24 # 补员巡检时额外调度拦路警车的概率
var TROOP_ROADBLOCK_AHEAD_DIST: float = 15.0 # 预判玩家移动方向在前方横停的距离（米）
var TROOP_ROADBLOCK_DRIVE_SEC: float = 0.95 # 拦路警车横切进场急刹时长（秒）
var TROOP_ROADBLOCK_CREW_MIN: int = 2 # 拦路警车下来掩体开枪的最少巡警人数
var TROOP_ROADBLOCK_CREW_MAX: int = 3 # 拦路警车下来掩体开枪的最多巡警人数
var TROOP_ROADBLOCK_COVER_RADIUS: float = 4.5 # 巡警在拦路警车后方享受掩体的有效半径（米）
var TROOP_ROADBLOCK_COVER_RANGED_MULT: float = 0.50 # 警察在拦路警车后受到远程伤害的倍率（减半）
var TROOP_ROADBLOCK_SHOT_CD: float = 1.65 # 拦路巡警在车后探头开枪的射击间隔（秒）
var TROOP_ROADBLOCK_AIM_SEC: float = 0.42 # 拦路巡警探头开枪的短暂瞄准前摇（秒）
var TROOP_ROADBLOCK_FLIP_DIST_MIN: float = 4.0 # 拦路警车被踹/撞/炸后翻滚飞出的最小距离（米）
var TROOP_ROADBLOCK_FLIP_DIST_MAX: float = 6.0 # 拦路警车被踹/撞/炸后翻滚飞出的最大距离（米）
var TROOP_ROADBLOCK_FLIP_SEC: float = 0.58 # 拦路警车翻滚飞出的飞行时长（秒）

# 3. 破门锤特警（Lv.7 起，同时最多 2 个）
var TROOP_RAM_UNLOCK_LV: int = 7 # 破门锤特警解锁通缉等级
var TROOP_RAM_MAX_COUNT: int = 2 # 场上同时存在的最大破门锤特警数量上限
var TROOP_RAM_WEIGHT: float = 2.2 # 破门锤特警在补员池中的出现权重
var TROOP_RAM_HP: int = 14 # 破门锤特警基础血量（参照防暴警档）
var TROOP_RAM_SPEED: float = 3.2 # 破门锤特警常规移动速度（米/秒）
var TROOP_RAM_KILL_CASH: int = 155 # 消灭破门锤特警掉落基础现金
var TROOP_RAM_WANTED_SCORE: float = 17.0 # 消灭破门锤特警获得的通缉进度分
var TROOP_RAM_WINDUP_SEC: float = 0.8 # 破门锤特警锁定玩家后蓄力与地面直线预警时长（秒）
var TROOP_RAM_CHARGE_DIST: float = 12.0 # 破门锤特警直线冲锋距离（米）
var TROOP_RAM_CHARGE_SPEED: float = 16.0 # 破门锤特警直线冲锋速度（米/秒）
var TROOP_RAM_CHARGE_DAMAGE: int = 22 # 破门锤特警冲锋撞中玩家的基础大伤害
var TROOP_RAM_PLAYER_KB_DIST: float = 4.6 # 破门锤特警撞飞玩家的水平击退距离（米）
var TROOP_RAM_STUCK_STUN_SEC: float = 3.0 # 破门锤特警撞到混凝土或金属卡墙后的眩晕时长（秒）
var TROOP_RAM_BACK_DMG_MULT: float = 2.0 # 破门锤特警卡墙晕眩期间背后受伤倍率（×2）
var TROOP_RAM_CHARGE_CD: float = 3.8 # 破门锤特警两次冲锋之间的冷却时长（秒）

# 4. 狙击手（Lv.9 起，同时最多 2 个）
var TROOP_SNIPER_UNLOCK_LV: int = 9 # 狙击手解锁通缉等级
var TROOP_SNIPER_MAX_COUNT: int = 2 # 场上同时存在的最大狙击手数量上限
var TROOP_SNIPER_WEIGHT: float = 2.0 # 狙击手在补员池中的出现权重
var TROOP_SNIPER_HP: int = 7 # 狙击手基础血量
var TROOP_SNIPER_SPEED: float = 3.0 # 狙击手楼塌后转特警的基础移速（米/秒）
var TROOP_SNIPER_KILL_CASH: int = 140 # 消灭狙击手掉落基础现金
var TROOP_SNIPER_WANTED_SCORE: float = 15.0 # 消灭狙击手获得的通缉进度分
var TROOP_SNIPER_SPAWN_MIN_DIST: float = 20.0 # 狙击手楼顶刷新距玩家的最小距离（米）
var TROOP_SNIPER_SPAWN_MAX_DIST: float = 35.0 # 狙击手楼顶刷新距玩家的最大距离（米）
var TROOP_SNIPER_AIM_SEC: float = 1.5 # 狙击手开枪前细红线瞄准与屏幕边缘“危”字预警时长（秒）
var TROOP_SNIPER_SHOT_CD: float = 3.2 # 狙击手两次射击之间的冷却时长（秒，射速慢）
var TROOP_SNIPER_RANGE: float = 46.0 # 狙击手超远射程（米）
var TROOP_SNIPER_DAMAGE: int = 26 # 狙击手高额单发基础伤害
var TROOP_SNIPER_BULLET_SPEED: float = 34.0 # 狙击弹飞行速度（米/秒）
var TROOP_SNIPER_FALL_STUN_SEC: float = 2.0 # 狙击手所在楼塌后摔落眩晕时长（秒，之后变普通特警）

# 5. 医疗兵（Lv.8 起，两人一组，同时最多 1 组） & 警察倒地状态
var TROOP_MEDIC_UNLOCK_LV: int = 8 # 医疗兵组解锁通缉等级
var TROOP_MEDIC_MAX_GROUPS: int = 1 # 场上同时存在的最大医疗兵组数量上限（每组 2 人）
var TROOP_MEDIC_WEIGHT: float = 1.8 # 医疗兵组调度权重
var TROOP_MEDIC_HP: int = 8 # 单个医疗兵基础血量
var TROOP_MEDIC_SPEED: float = 4.3 # 医疗兵抬担架奔跑速度（米/秒）
var TROOP_MEDIC_KILL_CASH: int = 90 # 消灭单个医疗兵掉落基础现金
var TROOP_MEDIC_WANTED_SCORE: float = 10.0 # 消灭单个医疗兵获得的通缉进度分
var TROOP_DOWNED_CHANCE: float = 0.30 # 警察血量归零后进入倒地状态的概率（30%）
var TROOP_DOWNED_DURATION: float = 6.0 # 警察倒地等待救援或补刀的持续时长（秒）
var TROOP_MEDIC_RETREAT_SEC: float = 3.0 # 医疗兵将伤员抬上担架后远离玩家撤退的耗时（秒）
var TROOP_MEDIC_STRETCHER_HP: int = 2 # 担架独立受击盒承受次数（被打中伤员摔落）
var TROOP_MEDIC_SHOUT_DIST: float = 3.5 # 玩家追近医疗兵触发“医者仁心！”喊话的距离（米）

# 6. 拆弹专家（Lv.5 起，同时最多 2 个）
var TROOP_BOMBTECH_UNLOCK_LV: int = 5 # 拆弹专家解锁通缉等级
var TROOP_BOMBTECH_MAX_COUNT: int = 2 # 场上同时存在的最大拆弹专家数量上限
var TROOP_BOMBTECH_WEIGHT: float = 2.2 # 拆弹专家在补员池中的出现权重
var TROOP_BOMBTECH_HP: int = 10 # 拆弹专家基础血量（穿防爆服偏肉）
var TROOP_BOMBTECH_SPEED: float = 5.6 # 拆弹专家冲向玩家炸弹时的奔跑速度（米/秒）
var TROOP_BOMBTECH_IDLE_SPEED: float = 2.4 # 拆弹专家无炸弹可拆时缓慢靠近玩家的移速（米/秒）
var TROOP_BOMBTECH_KILL_CASH: int = 110 # 消灭拆弹专家掉落基础现金
var TROOP_BOMBTECH_WANTED_SCORE: float = 12.0 # 消灭拆弹专家获得的通缉进度分
var TROOP_BOMBTECH_DEFUSE_SEC: float = 1.5 # 拆弹专家蹲下拆弹所需时长（秒）
var TROOP_BOMBTECH_DETECT_RANGE: float = 24.0 # 拆弹专家发现未爆炸弹的探测半径（米）
var TROOP_BOMBTECH_CELEBRATE_SEC: float = 0.9 # 拆弹成功后比耶庆祝时长（秒）

# === 警察兵种第二批（6 种，前缀 TROOP_） ===
# 7. 伪装便衣（Lv.5 起，同时最多 3 个）
var TROOP_PLAIN_UNLOCK_LV: int = 5 # 伪装便衣解锁通缉等级
var TROOP_PLAIN_MAX_COUNT: int = 3 # 场上同时存在的最大伪装便衣数量上限
var TROOP_PLAIN_WEIGHT: float = 2.4 # 伪装便衣在补员池中的出现权重
var TROOP_PLAIN_HP: int = 6 # 伪装便衣基础血量（参照巡警档）
var TROOP_PLAIN_SPEED: float = 3.5 # 伪装便衣显形后的基础追击速度（米/秒）
var TROOP_PLAIN_KILL_CASH: int = 90 # 消灭伪装便衣掉落基础现金
var TROOP_PLAIN_WANTED_SCORE: float = 10.0 # 消灭伪装便衣获得的通缉进度分
var TROOP_PLAIN_TRIGGER_DIST: float = 3.0 # 玩家走近多远时便衣弹开物件跳出偷袭（米）
var TROOP_PLAIN_AMBUSH_SPEED: float = 11.5 # 伪装便衣跳出冲刺偷袭的速度（米/秒）
var TROOP_PLAIN_AMBUSH_SEC: float = 0.45 # 伪装便衣跳出冲刺偷袭的持续时长（秒）
var TROOP_PLAIN_PROP_HIDE_CHANCE: float = 0.08 # Lv.5 起砸掉路边物件时里面藏着便衣的概率（8%）

# 8. 罚单员（Lv.4 起，同时最多 2 个）
var TROOP_TICKET_UNLOCK_LV: int = 4 # 罚单员解锁通缉等级
var TROOP_TICKET_MAX_COUNT: int = 2 # 场上同时存在的最大罚单员数量上限
var TROOP_TICKET_WEIGHT: float = 2.4 # 罚单员在补员池中的出现权重
var TROOP_TICKET_HP: int = 7 # 罚单员基础血量
var TROOP_TICKET_SCOOTER_SPEED: float = 11.55 # 罚单员骑小电驴的最高速度（约为摩托警 16.5 的 70%）
var TROOP_TICKET_ORBIT_SPEED: float = 9.2 # 罚单员绕圈接近玩家时的骑行速度（米/秒）
var TROOP_TICKET_FOOT_SPEED: float = 3.3 # 罚单员下车变巡警前的步行速度（米/秒）
var TROOP_TICKET_KILL_CASH: int = 105 # 消灭罚单员掉落基础现金
var TROOP_TICKET_WANTED_SCORE: float = 11.0 # 消灭罚单员获得的通缉进度分
var TROOP_TICKET_APPLY_DIST: float = 2.0 # 罚单员绕圈贴近到多远贴出一张罚单（米）
var TROOP_TICKET_COOLDOWN: float = 3.0 # 贴完一张罚单骑走后再次靠近贴单的冷却（秒）
var TROOP_TICKET_MAX_STACKS: int = 3 # 玩家身上最多叠加的罚单张数
var TROOP_TICKET_LOSS_RATE_PER_SEC: float = 0.002 # 每张罚单每秒扣除当前造成损失的比例（0.2%）
var TROOP_TICKET_MIN_DEDUCT_PER_SEC: int = 15 # 每张罚单每秒最低扣款（只要玩家有损失分）
var TROOP_TICKET_MAX_DEDUCT_PER_SEC: int = 800 # 每张罚单每秒扣款上限，防止大后期瞬间清零
var TROOP_TICKET_REFUND_MULT: int = 2 # 打倒罚单员后退回已扣罚款的倍率（双倍退回）

# 9. 催泪弹兵（Lv.7 起，同时最多 2 个）
var TROOP_GAS_UNLOCK_LV: int = 7 # 催泪弹兵解锁通缉等级
var TROOP_GAS_MAX_COUNT: int = 2 # 场上同时存在的最大催泪弹兵数量上限
var TROOP_GAS_WEIGHT: float = 2.2 # 催泪弹兵在补员池中的出现权重
var TROOP_GAS_HP: int = 8 # 催泪弹兵基础血量
var TROOP_GAS_SPEED: float = 3.0 # 催泪弹兵移动速度（米/秒）
var TROOP_GAS_KILL_CASH: int = 125 # 消灭催泪弹兵掉落基础现金
var TROOP_GAS_WANTED_SCORE: float = 13.0 # 消灭催泪弹兵获得的通缉进度分
var TROOP_GAS_MIN_DIST: float = 10.0 # 催泪弹兵投掷保持的最小站位距离（米）
var TROOP_GAS_MAX_DIST: float = 16.0 # 催泪弹兵投掷保持的最大站位距离（米）
var TROOP_GAS_THROW_CD: float = 6.0 # 催泪弹兵投掷催泪弹的冷却时长（秒）
var TROOP_GAS_FLIGHT_SEC: float = 0.78 # 催泪弹抛物线飞行时长（秒）
var TROOP_GAS_RADIUS: float = 3.5 # 催泪弹落地毒雾扩散半径（米）
var TROOP_GAS_DURATION: float = 6.0 # 毒雾在场上持续时长（秒）
var TROOP_GAS_DPS: float = 3.0 # 玩家在毒雾中每秒掉血量
var TROOP_GAS_SLOW_MULT: float = 0.70 # 玩家在毒雾中的移速倍率（×0.7）
var TROOP_GAS_RAY_DIRS: int = 8 # 毒雾生成时检测墙体与废墟遮挡的方向数（8 方向）

# 10. 训犬员（Lv.6 起，同时最多 1 个）
var TROOP_HANDLER_UNLOCK_LV: int = 6 # 训犬员解锁通缉等级
var TROOP_HANDLER_MAX_COUNT: int = 1 # 场上同时存在的最大训犬员数量上限
var TROOP_HANDLER_WEIGHT: float = 2.0 # 训犬员在补员池中的出现权重
var TROOP_HANDLER_HP: int = 5 # 训犬员基础血量（本人很弱）
var TROOP_HANDLER_SPEED: float = 2.4 # 训犬员移速（偏慢，躲在狗后面）
var TROOP_HANDLER_DAMAGE: int = 4 # 训犬员近战基础伤害（较弱）
var TROOP_HANDLER_KILL_CASH: int = 115 # 消灭训犬员掉落基础现金
var TROOP_HANDLER_WANTED_SCORE: float = 12.0 # 消灭训犬员获得的通缉进度分
var TROOP_HANDLER_ESCORT_DOGS: int = 2 # 训犬员出场自带的警犬数量
var TROOP_HANDLER_WHISTLE_CD: float = 8.0 # 训犬员吹哨指令冷却时长（秒）
var TROOP_HANDLER_WHISTLE_RADIUS: float = 20.0 # 吹哨与被打倒影响警犬/肌肉狗的半径（米）
var TROOP_HANDLER_BUFF_SEC: float = 4.0 # 吹哨后警犬与肌肉狗加速扑击的持续时长（秒）
var TROOP_HANDLER_DOG_SPEED_BONUS: float = 0.30 # 吹哨后警犬与肌肉狗的移速加成（+30%）
var TROOP_HANDLER_CONFUSE_SEC: float = 5.0 # 训犬员被打倒后附近警犬乱跑的时长（秒）

# 11. 自爆无人机群（Lv.8 起，同时最多 1 群）
var TROOP_DRONE_UNLOCK_LV: int = 8 # 自爆无人机群解锁通缉等级
var TROOP_DRONE_MAX_SWARMS: int = 1 # 场上同时存在的最大无人机群数量上限
var TROOP_DRONE_WEIGHT: float = 2.0 # 无人机群调度权重
var TROOP_DRONE_CHANCE: float = 0.28 # 补员巡检时额外刷出无人机群的概率
var TROOP_DRONE_SWARM_MIN: int = 5 # 单群无人机最少数量
var TROOP_DRONE_SWARM_MAX: int = 8 # 单群无人机最多数量
var TROOP_DRONE_HOVER_Y: float = 2.5 # 无人机正常巡航离地高度（米）
var TROOP_DRONE_SPEED: float = 8.2 # 无人机群追随玩家的基础飞行速度（米/秒）
var TROOP_DRONE_TRIGGER_DIST: float = 1.5 # 无人机接近玩家多少米内下降准备自爆（米）
var TROOP_DRONE_FUSE_SEC: float = 0.5 # 无人机触发俯冲到自爆的延迟时长（秒）
var TROOP_DRONE_EXPLODE_RADIUS: float = 2.2 # 无人机自爆小范围爆炸半径（米）
var TROOP_DRONE_EXPLODE_DAMAGE: int = 12 # 无人机自爆对玩家的中等伤害
var TROOP_DRONE_PARRY_DIST: float = 8.0 # 玩家弹反无人机后往回飞行的最大距离（米）
var TROOP_DRONE_PARRY_SPEED: float = 18.0 # 被弹反无人机往回飞行的速度（米/秒）
var TROOP_DRONE_PARRY_POLICE_DMG: int = 14 # 弹反爆炸对警察造成的伤害
var TROOP_DRONE_CHAIN_RADIUS: float = 3.0 # 弹反撞击引爆附近其他无人机的连锁半径（米）
var TROOP_DRONE_KILL_CASH: int = 45 # 击毁单架无人机奖励现金
var TROOP_DRONE_WANTED_SCORE: float = 4.0 # 击毁单架无人机通缉进度分

# 12. 高压水枪车（Lv.10 起，同时最多 1 辆）
var TROOP_WATER_UNLOCK_LV: int = 10 # 高压水枪车解锁通缉等级
var TROOP_WATER_MAX_COUNT: int = 1 # 场上同时存在的最大高压水枪车数量上限
var TROOP_WATER_WEIGHT: float = 1.8 # 高压水枪车调度权重
var TROOP_WATER_CHANCE: float = 0.25 # 补员巡检时额外调度高压水枪车的概率
var TROOP_WATER_HP: int = 24 # 高压水枪车基础血量（可被砸烂）
var TROOP_WATER_MOVE_SPEED: float = 7.4 # 高压水枪车行驶接近速度（米/秒）
var TROOP_WATER_STOP_DIST_MIN: float = 10.0 # 高压水枪车停下喷水的最小距离（米）
var TROOP_WATER_STOP_DIST_MAX: float = 14.0 # 高压水枪车停下喷水的最大距离（米）
var TROOP_WATER_SPRAY_SEC: float = 2.5 # 高压水枪车单次喷水持续时长（秒）
var TROOP_WATER_SPRAY_CD: float = 5.0 # 高压水枪车喷水冷却时长（秒）
var TROOP_WATER_RANGE: float = 15.5 # 高压水柱射程（米）
var TROOP_WATER_BEAM_HALF_WIDTH: float = 1.05 # 高压水柱命中半宽（米）
var TROOP_WATER_PUSH_SPEED: float = 6.0 # 水柱每秒往后推动玩家的速度（6 米/秒）
var TROOP_WATER_DPS: float = 4.0 # 水柱对玩家每秒造成的少量伤害
var TROOP_WATER_WET_DURATION: float = 10.0 # 被浇过地面湿地贴花持续时长（秒）
var TROOP_WATER_WET_RADIUS: float = 2.1 # 单块湿地贴花影响半径（米）
var TROOP_WATER_WET_RESPONSE_MULT: float = 0.30 # 玩家在湿地上转向与停止响应倍率（降到 30%）
var TROOP_WATER_WET_MAX_PATCHES: int = 24 # 全图同时存在的最大湿地贴花数量上限
var TROOP_WATER_KILL_LOSS: int = 32000 # 砸烂高压水枪车奖励的损失分
var TROOP_WATER_WANTED_SCORE: float = 22.0 # 砸烂高压水枪车获得的通缉进度分

# 玩家通用强化与近战破甲
const BUFF_DAMAGE := 0.15 # 每层蛋白粉加伤比例
const BUFF_COOLDOWN := 0.10 # 每层红牛减少的基础冷却比例
const BUFF_HP := 0.20 # 每层护膝增加的基础血量及即时回复比例
const BUFF_LIMITS := {"protein": 5, "red_bull": 4, "knee_pads": 3, "opener": 2} # 强化道具各自的叠加上限
const BUFF_FOLLOW_CAP := 1.0 # 玩家变强，普通警察不再跟着加血
const ARMOR_MELEE_CHIP_MULT := 0.35 # 普通近战穿过完整装甲的伤害比例
const ARMOR_CRACK_STACKS := 8 # 装甲车破甲所需裂痕
const ARMOR_MECH_STACKS := 48 # 机甲厚甲破裂所需裂痕
const ARMOR_BREAK_SEC := 6.0 # 装甲车破甲窗口秒数
const ARMOR_BREAK_MULT := 2.0 # 破甲期间近战面板倍率
const ARMOR_OPENER_MULT := 2.5 # 有开罐器时破甲倍率
const ARMOR_HEAVY_STACKS := 2 # 大锤、链枷每击裂痕
const ARMOR_SAW_INTERVAL := 3 # 电锯累计这些命中才加一层
const ARMOR_DECAY_DELAY := 3.0 # 脱战几秒后首次掉层
const ARMOR_DECAY_STEP := 1.0 # 后续每掉一层间隔秒数
const ARMOR_SHIELD_HITS := 4 # 盾牌耐久
const ARMOR_SHIELD_DOWN_SEC := 5.0 # 盾牌恢复时间
const ARMOR_BOUNCE_MULT := 0.5 # 盾牌反弹距离系数
const ARMOR_TANK_FRACTURE := 0.15 # 车甲崩裂时额外损失的最大生命比例
const ARMOR_SPARK_SEC := 0.32 # 破甲火花间隔
const ARMOR_SHAKE := 0.18 # 破甲轻震强度
const ARMOR_POPUP_OFFSET := Vector3(2.65, 0.0, 0.85) # 破甲提示侧移，避开连续伤害数字和血条
const ARMOR_TANK_HEIGHT := 1.8 # 车身裂纹高度
const ARMOR_MECH_HEIGHT := 3.2 # 机甲胸前裂纹高度
const ARMOR_SHIELD_HEIGHT := 1.0 # 盾面裂纹高度
const ARMOR_CHIP_SPARKS := 12 # 碰甲火花数量
const ARMOR_TEST_LEVEL := 15 # 破甲对局的通缉等级
const ARMOR_TEST_BAT := 3 # 破甲对局的未进化球棒等级
const ARMOR_TEST_TIMEOUT := 90.0 # 每个目标最多等待的真实秒数
const ARMOR_TEST_GAP := 1.5 # 两次测试间等待掉落与慢镜头结束的秒数
const ARMOR_TEST_DISTANCE := [3.1, 1.5, 2.8] # 车、盾、机甲的起始测试距离
const ARMOR_TEST_SHOT_DELAY := 0.12 # 等待破甲文字放大后截图的秒数

# === 主角招式第一批（9 个主动招式与公共框架，前缀 SKILL_） ===
var SKILL_MAX_SLOTS: int = 2 # 玩家同时可装备的招式槽位上限（F 槽与 C 槽）
var SKILL_UNLOCK_WANTED_LEVEL: int = 2 # 三选一中招式开始出现的通缉等级（Lv.2 起）
var SKILL_CHOICE_WEIGHT: float = 0.24 # 招式在三选一混抽池中的基础权重
var SKILL_ULT_HITSTOP_SEC: float = 0.10 # 大招释放瞬间触发的顿帧真实时长（秒）
var SKILL_CRACK_STACKS: int = 3 # 掌法/砸地/隼拳/暴扣命中带甲目标一次叠加的裂痕层数
var SKILL_PROTECT_NONE: int = 0 # 放招受击保护：无减伤
var SKILL_PROTECT_HALF: int = 1 # 放招受击保护：受伤减半（×0.5）
var SKILL_PROTECT_INVULN: int = 2 # 放招受击保护：完全无敌（×0.0）
var SKILL_VFX_MAX_FISTS: int = 16 # 百裂拳同时复用的小拳头特效节点池上限
var SKILL_VFX_MAX_GHOSTS: int = 24 # 无影脚等招式残影特效上限
var SKILL_VFX_MAX_SLASH_3D: int = 24 # 次元斩 3D 空间斩线特效节点上限（整招新增节点远低于 120）

# 1. 从天而降的掌法
var SKILL_PALM_CD: float = 40.0 # 从天而降的掌法冷却时长（秒）
var SKILL_PALM_MAX_RANGE: float = 10.0 # 从天而降的掌法鼠标指向最远施放距离（米）
var SKILL_PALM_DELAY: float = 0.8 # 巨掌影子预警到拍下的延迟时长（秒）
var SKILL_PALM_RADIUS: float = 4.0 # 巨掌拍地有效伤害与压碎半径（米）
var SKILL_PALM_DAMAGE: int = 62 # 巨掌拍地基础伤害
var SKILL_PALM_STUN: float = 2.0 # 巨掌拍地击晕警察时长（秒）
var SKILL_PALM_CRATER_SEC: float = 20.0 # 地面巨掌印贴花持续时长（秒）
var SKILL_PALM_PROTECT: int = 1 # 从天而降的掌法施放期间受击保护（受伤减半）
var SKILL_PALM_SHAKE: float = 0.92 # 从天而降的掌法屏幕震动强度

# 2. 佛山无影脚
var SKILL_KICK_CD: float = 20.0 # 佛山无影脚冷却时长（秒）
var SKILL_KICK_DURATION: float = 2.0 # 原地连踢持续总时长（秒）
var SKILL_KICK_GHOST_INTERVAL: float = 0.1 # 连踢期间刷新半透明残影的时间间隔（秒）
var SKILL_KICK_TICK_INTERVAL: float = 0.2 # 连踢期间每次造成伤害与击退的时间间隔（秒）
var SKILL_KICK_RADIUS: float = 3.0 # 连踢命中半径（米）
var SKILL_KICK_TICK_DAMAGE: int = 6 # 连踢单次命中基础伤害
var SKILL_KICK_TICK_KNOCKBACK: float = 1.2 # 连踢单次踢退距离（米）
var SKILL_KICK_FINAL_DAMAGE: int = 20 # 最后一脚终结基础伤害
var SKILL_KICK_FINAL_KNOCKBACK: float = 6.0 # 最后一脚把周围敌人踢飞的距离（米）
var SKILL_KICK_PROTECT: int = 1 # 佛山无影脚施放期间受击保护（受伤减半）
var SKILL_KICK_SHAKE: float = 0.55 # 佛山无影脚屏幕震动强度

# 3. 啊打打打打
var SKILL_ATATA_CD: float = 25.0 # 啊打打打打冷却时长（秒）
var SKILL_ATATA_RANGE: float = 8.0 # 瞬移索敌最近警察的最大距离（米）
var SKILL_ATATA_DURATION: float = 1.2 # 百裂拳连续出拳持续时长（秒）
var SKILL_ATATA_DELAY: float = 1.0 # 打完转身走开到敌人延迟飞出爆炸的时长（秒）
var SKILL_ATATA_TICK_DAMAGE: int = 2 # 百裂拳出拳期间的轻微刮伤（保留目标至延迟爆发）
var SKILL_ATATA_DAMAGE: int = 92 # 延迟爆发"你已经被捕了"的巨额基础伤害
var SKILL_ATATA_LAUNCH_DIST: float = 10.0 # 延迟爆发把目标打飞的距离（米）
var SKILL_ATATA_PROTECT: int = 2 # 啊打打打打施放期间受击保护（无敌）
var SKILL_ATATA_SHAKE: float = 0.68 # 啊打打打打屏幕震动强度

# 4. 龙吼·滚
var SKILL_ROAR_CD: float = 18.0 # 龙吼·滚冷却时长（秒）
var SKILL_ROAR_HALF_DEG: float = 30.0 # 龙吼扇形半角（总计 60°）
var SKILL_ROAR_RANGE: float = 12.0 # 龙吼冲击波最远吹飞距离（米）
var SKILL_ROAR_DMG_MAX: int = 24 # 龙吼近距离最大基础伤害
var SKILL_ROAR_DMG_MIN: int = 6 # 龙吼远距离最小基础伤害
var SKILL_ROAR_KB_MAX: float = 13.5 # 龙吼近距离最大吹飞距离（米）
var SKILL_ROAR_KB_MIN: float = 4.5 # 龙吼远距离最小吹飞距离（米）
var SKILL_ROAR_STUN: float = 1.5 # 龙吼吹飞警察造成的眩晕时长（秒）
var SKILL_ROAR_PROTECT: int = 1 # 龙吼·滚施放期间受击保护（受伤减半）
var SKILL_ROAR_SHAKE: float = 0.74 # 龙吼·滚屏幕震动强度

# 5. 砸地
var SKILL_SLAM_CD: float = 10.0 # 砸地冷却时长（秒）
var SKILL_SLAM_AIR_TIME: float = 0.4 # 砸地起跳滞空时长（秒）
var SKILL_SLAM_JUMP_HEIGHT: float = 2.6 # 砸地起跳最高高度（米）
var SKILL_SLAM_RADIUS: float = 5.0 # 砸地环形冲击波伤害半径（米）
var SKILL_SLAM_DAMAGE: int = 24 # 砸地基础中等伤害
var SKILL_SLAM_STUN: float = 1.0 # 砸地击晕警察时长（秒）
var SKILL_SLAM_CRATER_SEC: float = 15.0 # 砸地地面裂缝贴花持续时长（秒）
var SKILL_SLAM_PROTECT: int = 2 # 砸地腾空与落地期间受击保护（无敌）
var SKILL_SLAM_SHAKE: float = 0.68 # 砸地屏幕震动强度

# 6. 隼拳
var SKILL_FALCON_CD: float = 15.0 # 隼拳冷却时长（秒）
var SKILL_FALCON_CHARGE_TIME: float = 1.0 # 隼拳蓄力时长（秒，期间可转向）
var SKILL_FALCON_REACH: float = 4.2 # 隼拳出拳直接命中的前方直线长度（米）
var SKILL_FALCON_WIDTH: float = 1.5 # 隼拳直线判定宽度（米）
var SKILL_FALCON_DAMAGE: int = 44 # 隼拳主目标重拳基础伤害
var SKILL_FALCON_COLLIDE_DAMAGE: int = 20 # 飞行目标沿途撞到其他警察造成的伤害
var SKILL_FALCON_FLY_DIST: float = 15.0 # 隼拳把主目标直线打飞的距离（米）
var SKILL_FALCON_MAX_WALLS: int = 3 # 隼拳沿途最多打穿的墙板数量
var SKILL_FALCON_PROTECT: int = 1 # 隼拳蓄力期间受击保护（受伤减半）
var SKILL_FALCON_SHAKE: float = 0.84 # 隼拳屏幕震动强度

# 7. 收刀·次元斩（大招）
var SKILL_SLASH_CD: float = 50.0 # 收刀·次元斩冷却时长（秒）
var SKILL_SLASH_TIME_SCALE: float = 0.05 # 次元斩期间的引擎时间缩放倍率
var SKILL_SLASH_DURATION: float = 1.2 # 次元斩刷斩线到收刀炸开的真实时间时长（秒）
var SKILL_SLASH_LINE_COUNT: int = 36 # 次元斩屏幕上依次刷出的白色斩线数量（30~40 道）
var SKILL_SLASH_DAMAGE: int = 120 # 次元斩对屏幕内普通警察的巨额基础伤害
var SKILL_SLASH_BOSS_MULT: float = 0.30 # 次元斩对所有 Boss 生效时的伤害倍率（仅吃 30%）
var SKILL_SLASH_PROP_DAMAGE: int = 16 # 次元斩对屏幕内所有可破坏物与墙板的重击伤害
var SKILL_SLASH_FALLBACK_RADIUS: float = 18.0 # 无相机时（单测）判定屏幕内目标的兜底半径（米）
var SKILL_SLASH_PROTECT: int = 2 # 收刀·次元斩期间受击保护（无敌）
var SKILL_SLASH_SHAKE: float = 1.0 # 收刀·次元斩炸开时的屏幕震动强度

# 8. 暴扣
var SKILL_DUNK_CD: float = 12.0 # 暴扣冷却时长（秒）
var SKILL_DUNK_RANGE: float = 6.0 # 暴扣腾空索敌最近警察的最大距离（米）
var SKILL_DUNK_AIR_TIME: float = 0.38 # 暴扣腾空飞跃到扣下的时长（秒）
var SKILL_DUNK_JUMP_HEIGHT: float = 3.2 # 暴扣起跳最高高度（米）
var SKILL_DUNK_DAMAGE: int = 36 # 暴扣主目标砸进地里的基础伤害
var SKILL_DUNK_WAVE_DAMAGE: int = 16 # 暴扣落地冲击波对周围目标的基础伤害
var SKILL_DUNK_STUN: float = 3.0 # 暴扣主目标倒地/击晕时长（秒）
var SKILL_DUNK_RADIUS: float = 3.0 # 暴扣落地冲击波半径（米）
var SKILL_DUNK_HOOP_SEC: float = 4.0 # 地面橙色篮框网格坑贴花持续时长（秒）
var SKILL_DUNK_PROTECT: int = 2 # 暴扣期间受击保护（无敌）
var SKILL_DUNK_SHAKE: float = 0.76 # 暴扣屏幕震动强度

# 9. 后仰投篮
var SKILL_FADEAWAY_CD: float = 8.0 # 后仰投篮冷却时长（秒）
var SKILL_FADEAWAY_JUMP_DIST: float = 2.0 # 后仰向后跳出的距离（米）
var SKILL_FADEAWAY_JUMP_TIME: float = 0.28 # 后仰跳持续时长（秒）
var SKILL_FADEAWAY_RANGE: float = 11.0 # 篮球炸弹高抛最远距离（米）
var SKILL_FADEAWAY_FLIGHT_TIME: float = 0.64 # 篮球炸弹空中抛物线飞行时长（秒）
var SKILL_FADEAWAY_SWISH_RADIUS: float = 1.0 # 落点距目标警察多少米内判定为"空心入网"（米）
var SKILL_FADEAWAY_EXPLODE_RADIUS: float = 3.2 # 篮球炸弹爆炸半径（米）
var SKILL_FADEAWAY_DAMAGE: int = 24 # 篮球炸弹普通（打铁）爆炸基础伤害
var SKILL_FADEAWAY_SWISH_MULT: float = 2.0 # 空心入网爆炸伤害倍率（×2）
var SKILL_FADEAWAY_BOUNCES: int = 2 # 打铁时篮球落地弹跳次数
var SKILL_FADEAWAY_PROTECT: int = 2 # 后仰跳起期间受击保护（无敌）
var SKILL_FADEAWAY_SHAKE: float = 0.60 # 后仰投篮爆炸屏幕震动强度

# === 主角台词气泡（赤羽会说话） ===
var HERO_LINE_GLOBAL_COOLDOWN: float = 6.0 # 任意两句主角台词之间的最短间隔（秒）
var HERO_LINE_SAME_COOLDOWN: float = 20.0 # 同一句台词的防重复冷却时长（秒）
var HERO_LINE_BUBBLE_SEC: float = 2.6 # 头顶白底黑字小气泡停留时长（秒）
var HERO_LINE_LOW_HP_RATIO: float = 0.30 # 触发残血台词的血量比例阈值（低于 30%）


# === 升级树：招式三级与 Lv.3 二选一（前缀 UPT_，Claude） ===
const UPT_SKILL_MAX_LEVEL := 3 # 招式最高等级，Lv.3 必须在两种打法里选一种
const UPT_SKILL_DMG: Array[float] = [1.0, 1.35, 1.7] # 各级伤害倍率
const UPT_SKILL_CD: Array[float] = [1.0, 0.85, 0.75] # 各级冷却倍率
const UPT_SKILL_AREA: Array[float] = [1.0, 1.15, 1.25] # 各级范围倍率
const UPT_SKILL_STARTER := "slam" # 开局自带招式
const UPT_PALM_CHAIN := 3 # 连环掌：总掌数
const UPT_PALM_CHAIN_DELAY := 0.42 # 连环掌：后续每掌落下时间（秒）
const UPT_PALM_CHAIN_DMG := 0.65 # 连环掌：后续每掌伤害倍率
const UPT_PALM_BURN_SEC := 6.0 # 掌印灼烧：持续时间（秒）
const UPT_PALM_BURN_TICK := 0.5 # 掌印灼烧：每次伤害间隔（秒）
const UPT_PALM_BURN_DMG := 6 # 掌印灼烧：每次基础伤害
const UPT_KICK_PULL_RANGE := 7.0 # 漩涡脚：吸人范围（米）
const UPT_KICK_PULL_SPEED := 9.0 # 漩涡脚：吸人速度（米/秒）
const UPT_ATATA_CHAIN := 3 # 三连逮捕：最多目标数
const UPT_ATATA_CHAIN_SEC := 0.55 # 三连逮捕：后续目标的出拳时长（秒）
const UPT_ATATA_BOSS_REFUND := 0.5 # 铁腕：打 Boss 没打死时返还的冷却比例
const UPT_ROAR_BOWL_DMG := 14 # 保龄球：被吹飞的人撞到别人的基础伤害
const UPT_ROAR_BOWL_RADIUS := 1.4 # 保龄球：撞人判定半径（米）
const UPT_ROAR_BOWL_MAX := 10 # 保龄球：最多跟踪多少个飞人
const UPT_ROAR_RING_RANGE := 0.8 # 环吼：距离倍率
const UPT_SLAM_HOPS := 3 # 三连砸：总次数
const UPT_SLAM_HOP_AIR := 0.28 # 三连砸：后续起跳滞空（秒）
const UPT_SLAM_HOP_RADIUS: Array[float] = [1.0, 1.2, 1.45] # 三连砸：每次半径倍率
const UPT_SLAM_HOP_DMG: Array[float] = [0.5, 0.6, 0.9] # 三连砸：每次伤害倍率
const UPT_SLAM_RIFT_LEN := 12.0 # 地裂：向前延伸长度（米）
const UPT_SLAM_RIFT_WIDTH := 2.0 # 地裂：两侧判定半径（米）
const UPT_SLAM_RIFT_SPEED := 26.0 # 地裂：推进速度（米/秒）
const UPT_SLAM_RIFT_DMG := 34 # 地裂：碎石基础伤害
const UPT_FALCON_QUICK_CHARGE := 0.15 # 瞬发隼拳：蓄力时间（秒）
const UPT_FALCON_BLAST_RADIUS := 3.6 # 爆裂隼拳：落点爆炸半径（米）
const UPT_FALCON_BLAST_DMG := 34 # 爆裂隼拳：落点爆炸基础伤害
const UPT_SLASH_PULL_SPEED := 16.0 # 次元聚拢：吸人速度（米/秒，真实时间）
const UPT_SLASH_PULL_DMG := 1.25 # 次元聚拢：伤害倍率
const UPT_SLASH_ECHO_SEC := 5.0 # 次元余韵：持续时间（秒）
const UPT_SLASH_ECHO_TICK := 0.35 # 次元余韵：每次出斩间隔（秒）
const UPT_SLASH_ECHO_COUNT := 3 # 次元余韵：每次斩几个人
const UPT_SLASH_ECHO_DMG := 14 # 次元余韵：每道斩击基础伤害
const UPT_DUNK_CHAIN := 3 # 三连扣：最多扣几个人
const UPT_DUNK_CHAIN_RANGE := 8.0 # 三连扣：找下一个人的距离（米）
const UPT_DUNK_BLOCK_STUN := 2.0 # 盖帽：眩晕倍率
const UPT_DUNK_BLOCK_AREA := 1.3 # 盖帽：范围倍率
const UPT_DUNK_BLOCK_HEAL := 5 # 盖帽：落地回血
const UPT_FADE_SIDE_DEG := 20.0 # 三分雨：两侧篮球的偏角（度）
const UPT_FADE_HOT_CD := 1.2 # 手感火热：空心入网后剩余冷却（秒）

# === 升级树：武器岔路词条（Lv.2 和 Lv.4 二选一） ===
const UPT_WALLBOOM_TRACK := 0.6 # 撞墙爆：打飞后多少秒内撞墙算数
const UPT_WALLBOOM_RADIUS := 2.4 # 撞墙爆：爆炸半径（米）
const UPT_WALLBOOM_RATIO := 0.8 # 撞墙爆：伤害占原伤害比例
const UPT_WALLBOOM_MIN := 3 # 撞墙爆：最低伤害
const UPT_CHAIN_RANGE := 4.5 # 连锁：电弧跳跃距离（米）
const UPT_CHAIN_COUNT := 2 # 连锁：跳几个人
const UPT_CHAIN_RATIO := 0.5 # 连锁：伤害比例
const UPT_CHAIN_CD := 0.12 # 连锁：同一把武器两次电弧的最短间隔（秒）
const UPT_ECHO_EVERY := 3 # 回响：每几次攻击重复一次
const UPT_ECHO_RATIO := 0.6 # 回响：伤害比例
const UPT_ECHO_DELAY := 0.14 # 回响：重复前的延迟（秒）
const UPT_BLEED_STACKS := 5 # 流血：叠满层数
const UPT_BLEED_GAP := 0.2 # 流血：同一目标两层之间的最短间隔（秒）
const UPT_BLEED_SEC := 3.0 # 流血：持续时间（秒）
const UPT_BLEED_RATIO := 0.2 # 流血：每层每跳伤害占原伤害比例（至少 1）
const UPT_BLEED_BURST := 1.5 # 流血：叠满时爆出几跳的伤害
const UPT_SPLIT_COUNT := 3 # 分裂：分成几枚
const UPT_SPLIT_PELLETS := 2 # 分裂：霰弹每粒分成几枚
const UPT_SPLIT_RATIO := 0.45 # 分裂：每枚伤害比例
const UPT_SPLIT_RANGE := 4.5 # 分裂：小弹飞行距离（米）
const UPT_PIERCE_ADD := 2 # 穿透：多穿几个目标
const UPT_PIERCE_GAIN := 1.2 # 穿透：每穿一个的伤害倍率
const UPT_CHARGE_SEC := 0.8 # 蓄势：停手多久攒满（秒）
const UPT_CHARGE_MULT := 2.5 # 蓄势：下一击伤害倍率
const UPT_CRACK_BONUS := 1.4 # 碎甲：对破甲目标伤害倍率
const UPT_DEMO_DMG := 8 # 拆迁：飞砖基础伤害
const UPT_DEMO_RANGE := 6.0 # 拆迁：飞砖距离（米）
const UPT_DEMO_HALF_DEG := 40.0 # 拆迁：飞砖半角（度）
const UPT_LEECH_KILLS := 6 # 吸血：每几个击杀回一次
const UPT_LEECH_HEAL := 2 # 吸血：回多少血
const UPT_BURN_SEC := 3.0 # 燃烧：持续时间（秒）
const UPT_BURN_RATIO := 0.25 # 燃烧：每跳伤害占原伤害比例（至少 1）
const UPT_BURN_SPREAD := 2.2 # 燃烧：传给多远以内的人（米）
const UPT_FRENZY_STEP := 0.04 # 狂热：每次命中加的攻速
const UPT_FRENZY_MAX := 10 # 狂热：最多叠几次
const UPT_FRENZY_SEC := 2.0 # 狂热：停手多久清零（秒）
const UPT_BOSS_DOT_RATIO := 0.3 # 流血/燃烧打 Boss 时，每个词条折算成的附加伤害比例

# === 升级树：三选一分工与重随 ===
# === 武器类型：各类自己的岔路（前缀 WTYPE_，Claude） ===
const WTYPE_COUNTER_MULT := 3.0 # 平底锅还手：弹回子弹后下一锅的倍率
const WTYPE_GONG_EVERY := 5 # 平底锅开锣：敲中几下响一次
const WTYPE_GONG_RADIUS := 3.4 # 平底锅开锣：震开多大一圈（米）
const WTYPE_FISH_PITY := 12 # 咸鱼保底：几下没出 100 就必出
const WTYPE_FISH_RAIN_DMG := 24 # 咸鱼下鱼：每条鱼的伤害
const WTYPE_SAWDUST_CD := 0.35 # 电锯木屑横飞：最短间隔（秒）
const WTYPE_SAWDUST_RANGE := 6.0 # 电锯木屑横飞：能崩多远（米）
const WTYPE_GROW_STEP := 0.07 # 链枷放长线：每圈变大多少
const WTYPE_GROW_MAX := 0.5 # 链枷放长线：最多变大多少
const WTYPE_CLOSE_RANGE := 3.0 # 霰弹枪贴脸：多近算贴脸（米）
const WTYPE_CLOSE_MULT := 1.8 # 霰弹枪贴脸：伤害倍率
const WTYPE_HOVER_SEC := 0.8 # 回旋椅子原地打转多久（秒）
const UPT_TAG_BIAS := 1.8 # 同标签武器、进化配方道具的权重
const UPT_DODGE_BIAS := 2.0 # 已投入的闪避分支权重
const UPT_SLOT_UPGRADE := 0.6 # 第 1 张牌出武器升级（而不是新武器）的概率
const UPT_SLOT_SKILL_UP := 0.40 # 第 2 张牌：招式升级权重
const UPT_SLOT_SKILL_NEW := 0.32 # 第 2 张牌：新招式权重（两格都满时减半）
const UPT_SLOT_DODGE := 0.36 # 第 2 张牌：闪避节点权重
const UPT_REROLL_FREE := 2 # 每局送几次免费重随
const UPT_REROLL_BASE := 100000 # 花钱重随的起步价 × 通缉等级，同一次选卡里每次翻倍

# === 升级树：前 3 分钟手感 ===
const UPT_EARLY_HP: Array[float] = [0.7, 0.7, 0.7, 0.85] # 通缉 1~4 级的警察血量倍率
const UPT_DASH_DMG := 1 # 没点闪避节点时冲撞的伤害
const UPT_DASH_STUN := 0.4 # 没点闪避节点时冲撞的眩晕（秒）
const UPT_DASH_KB := 1.8 # 没点闪避节点时冲撞的击退（米）
const UPT_SHIELD_COUNTER_LV := 7 # 防暴盾反击开始扣血的通缉等级
# === 67 商店配置（前缀 SHOP_） ===
var SHOP_PRICE: int = 67 # 67 商店货架卡牌与抽卡统一售价（元）
var SHOP_RESTOCK_WANTED_STEP: int = 2 # 通缉每升 2 级自动补一次货
var SHOP_NEW_CARD_COUNT: int = 2 # 每次补货上架的新卡数量
var SHOP_USED_CARD_MAX_COUNT: int = 2 # 每次补货上架的旧卡（皱卡）上限
var SHOP_MAX_PURCHASES_PER_RESTOCK: int = 2 # 每次补货总共最多购买件数（含抽卡）
var SHOP_USED_CARD_HP_PENALTY: int = 3 # 买下旧卡（皱卡）的统一血量上限代价
var SHOP_USED_CARD_MIN_MAX_HP: int = 60 # 旧卡扣减血量上限的最低保底下限
var SHOP_GACHA_MIN_TRASH: int = 3 # 触发“老板看你老实”抽卡所需垃圾桶最少旧卡数
var SHOP_GACHA_CARD_COUNT: int = 3 # 抽卡展开供挑选的卡牌数量
var SHOP_GACHA_MAODIE_CHANCE: float = 0.35 # 抽卡触发耄耋扑上来抓老板改给新卡包的概率
var SHOP_GACHA_ANIM_MAX_SEC: float = 4.2 # 抽卡演出总时长上限（要求 5 秒以内）
var SHOP_COUNTER_CUT_Y: int = 668 # shop_bg.png（1536x1024）切割柜台前景层遮住老板下半身的 Y 像素
var SHOP_TOAST_DURATION: float = 3.2 # 补货时 HUD 角落“67 商店到货”提示停留时长（秒）

# === 基础属性：花钱练配置（前缀 STAT_） ===
var STAT_MAX_LEVEL: int = 10 # 每项基础属性最大等级
var STAT_PRICE_BASE: int = 67 # 基础属性升级公式基准：67 × 系数 × n²
var STAT_PRICE_COEFF: float = 1600.0 # 价格系数：一局五幅画下来大约练 30～35 级；第一级 ¥107,200
var STAT_STRENGTH_DMG_PER_LV: float = 0.06 # 力量：每级增加伤害比例（+6%）
var STAT_STRENGTH_LV5_KB_BONUS: float = 0.25 # 力量第 5 级额外：击退 +25%
var STAT_STRENGTH_LV10_WALL_BONUS: int = 1 # 力量第 10 级额外：普通攻击对墙板伤害 +1
var STAT_HASTE_ATK_CD_PER_LV: float = 0.04 # 手速：每级减少攻击冷却比例（-4%）
var STAT_HASTE_LV5_SKILL_CD_REDUCE: float = 0.10 # 手速第 5 级额外：招式冷却 -10%
var STAT_HASTE_LV10_SKILL_CD_REDUCE: float = 0.10 # 手速第 10 级额外：招式冷却再 -10%
var STAT_VITALITY_HP_PER_LV: int = 8 # 体格：每级增加血量上限并立即回复的血量
var STAT_VITALITY_LV10_IFRAME: float = 1.5 # 体格第 10 级额外：每局一次致命伤留 1 血的无敌时长（秒）
var STAT_AGILITY_SPEED_PER_LV: float = 0.025 # 腿脚：每级增加移速比例（+2.5%）
var STAT_AGILITY_LV5_DASH_CD_REDUCE: float = 0.15 # 腿脚第 5 级额外：冲撞冷却 -15%
var STAT_AGILITY_LV10_DASH_DIST_BONUS: float = 0.25 # 腿脚第 10 级额外：冲撞距离 +25%
var STAT_KEEN_CRIT_CHANCE_PER_LV: float = 0.02 # 眼力：每级增加暴击率（+2%）
var STAT_KEEN_LV5_CRIT_MULT_ADD: float = 0.25 # 眼力第 5 级额外：暴击倍率 +0.25
var STAT_KEEN_LV10_CRIT_MULT_ADD: float = 0.25 # 眼力第 10 级额外：暴击倍率再 +0.25
var STAT_PIERCE_BROKEN_DMG_PER_LV: float = 0.08 # 破甲：每级对破甲目标伤害 +8%
var STAT_PIERCE_LV5_EXTRA_CRACKS: int = 1 # 破甲第 5 级额外：近战每击多 1 道裂痕
var STAT_PIERCE_LV10_EXTRA_CRACKS: int = 1 # 破甲第 10 级额外：近战每击再多 1 道裂痕
var STAT_WANTED_DMG_PER_LV: float = 0.02 # 保底成长：通缉每升 1 级自动增加伤害（+2%）

# === 塔罗牌效果（前缀 ARC_，逻辑在 cards/arcana_runtime.gd） ===
var ARC_POWER_PER_POINT: float = 0.04 # 同一阶内每多 1 点，伤害 / 触发频率增加的比例
var ARC_POWER_MAX: float = 1.6 # 上面这项加成的总上限倍率
var ARC_LEVEL_SCALE: float = 0.08 # 通缉每高 1 级，塔罗伤害增加的比例（跟上敌人血量）
var ARC_ICON_GAP: float = 3.0 # 同一张牌头顶图标 / 飘字的最短间隔（秒）
var ARC_WHEEL_COIN_PER_POINT: float = 0.02 # 命运之轮每点额外金币比例
var ARC_JUDGE_RADIUS_PER_POINT: float = 0.02 # 审判每点额外炸弹半径比例
var ARC_KILL_JUSTICE_SHARE: float = 0.35 # 打倒警察掉的碎片里，正义 / 死神占的比例
var ARC_BOSS_WORLD_CHANCE: float = 0.5 # 打败 Boss 的保底牌开出「世界」的概率

var ARC_FOOL_RADIUS: float = 2.5 # 愚者Ⅰ：落地震开半径（米）
var ARC_FOOL_DMG: int = 4 # 愚者Ⅰ：落地震开伤害
var ARC_FOOL_METEOR_RADIUS: float = 4.0 # 愚者Ⅲ：陨石砸半径（米）
var ARC_FOOL_METEOR_DMG: int = 14 # 愚者Ⅲ：陨石砸伤害
var ARC_MAGIC_INTERVAL: float = 8.0 # 魔术师：每隔多少秒飞一次
var ARC_MAGIC_GRAB: float = 11.0 # 魔术师：能抓起多远的杂物（米）
var ARC_MAGIC_RANGE: float = 15.0 # 魔术师：能砸多远的敌人（米）
var ARC_MAGIC_FLY_SEC: float = 0.62 # 魔术师：杂物飞行时间（秒）
var ARC_MAGIC_DMG: int = 6 # 魔术师：杂物砸中伤害
var ARC_MAGIC_CAR_DMG: int = 14 # 魔术师Ⅲ：汽车砸中伤害
var ARC_CHARIOT_WARM: float = 1.2 # 战车：连续跑多少秒进入冲锋
var ARC_CHARIOT_SPEED: float = 1.18 # 战车：冲锋时的移速倍率
var ARC_CHARIOT_DMG: int = 4 # 战车：冲锋撞人伤害
var ARC_CHARIOT_HIT_GAP: float = 0.9 # 战车：同一个人两次被撞的间隔（秒）
var ARC_CHARIOT_BLAST_DMG: int = 6 # 战车Ⅲ：被撞飞的人爆炸伤害
var ARC_STRENGTH_DMG: int = 3 # 力量Ⅰ：人撞人伤害
var ARC_STRENGTH_WALL_DMG: int = 6 # 力量Ⅱ：撞墙额外伤害
var ARC_STRENGTH_LION_EVERY: int = 10 # 力量Ⅲ：每多少次击飞召一次狮魂
var ARC_STRENGTH_LION_DMG: int = 16 # 力量Ⅲ：狮魂扑击伤害
var ARC_STRENGTH_LION_RADIUS: float = 3.4 # 力量Ⅲ：狮魂扑击半径（米）
var ARC_HERMIT_IDLE: float = 2.0 # 隐士：多少秒不出手后隐身
var ARC_HERMIT_MULT: float = 3.0 # 隐士Ⅱ：隐身第一击伤害倍率
var ARC_HERMIT_KILL_SEC: float = 1.5 # 隐士Ⅲ：击杀后再次隐身的时长（秒）
var ARC_WHEEL_INTERVAL: float = 30.0 # 命运之轮：每隔多少秒转一次
var ARC_WHEEL_SEC: float = 8.0 # 命运之轮：每种效果持续时间（秒）
var ARC_WHEEL_JACKPOT: float = 0.25 # 命运之轮Ⅲ：转出大奖的概率
var ARC_WHEEL_ASPD: float = 1.6 # 命运之轮：狂暴攻速倍率
var ARC_WHEEL_HEAL_RATIO: float = 0.02 # 命运之轮：回血每 0.5 秒回复的血量上限比例
var ARC_WHEEL_CASH_BASE: int = 2000 # 命运之轮：钱雨每捆现金基础面额
var ARC_WHEEL_CASH_PER_LV: int = 1500 # 命运之轮：钱雨每捆现金随通缉等级增加的面额
var ARC_JUSTICE_MULT: float = 3.0 # 正义：还账倍率
var ARC_JUSTICE_FULL: int = 30 # 正义Ⅲ：账满多少时抵消一次受伤
var ARC_JUSTICE_CAP: int = 60 # 正义：账本上限
var ARC_JUSTICE_FAN_RANGE: float = 5.5 # 正义Ⅱ：扇形剑光长度（米）
var ARC_JUSTICE_FAN_HALF_DEG: float = 55.0 # 正义Ⅱ：扇形剑光半角（度）
var ARC_DEATH_RATIO: float = 0.12 # 死神：处决血量线
var ARC_DEATH_SICKLE_DMG: int = 6 # 死神Ⅱ：飞镰伤害
var ARC_DEATH_SICKLE_RANGE: float = 14.0 # 死神Ⅱ：飞镰索敌距离（米）
var ARC_DEATH_REAPER_KILLS: int = 5 # 死神Ⅲ：连续处决多少个召出巨镰
var ARC_DEATH_CHAIN_SEC: float = 6.0 # 死神Ⅲ：两次处决间隔超过多少秒就重新计数
var ARC_DEATH_REAPER_DMG: int = 22 # 死神Ⅲ：巨镰横扫伤害
var ARC_DEATH_REAPER_RADIUS: float = 8.5 # 死神Ⅲ：巨镰横扫半径（米）
var ARC_TOWER_WALLS: int = 15 # 塔：每砸碎多少块墙板落一道雷
var ARC_TOWER_DMG: int = 10 # 塔：落雷伤害
var ARC_TOWER_RANGE: float = 20.0 # 塔：落雷索敌距离（米）
var ARC_TOWER_STORM_SEC: float = 6.0 # 塔Ⅲ：塌楼后雷暴持续时间（秒）
var ARC_TOWER_STORM_GAP: float = 0.45 # 塔Ⅲ：雷暴每道雷的间隔（秒）
var ARC_SUN_RADIUS: float = 3.0 # 太阳Ⅰ：光环半径（米）
var ARC_SUN_RADIUS_T2: float = 4.5 # 太阳Ⅱ：光环半径（米）
var ARC_SUN_DMG: int = 1 # 太阳：每秒灼烧伤害
var ARC_SUN_FLARE_INTERVAL: float = 20.0 # 太阳Ⅲ：耀斑间隔（秒）
var ARC_SUN_BLIND_SEC: float = 1.5 # 太阳Ⅲ：致盲时长（秒）
var ARC_JUDGE_DELAY: float = 1.0 # 审判：爆炸后多久落光柱（秒）
var ARC_JUDGE_RADIUS: float = 2.4 # 审判Ⅰ：光柱半径（米）
var ARC_JUDGE_DMG: int = 7 # 审判：光柱伤害
var ARC_JUDGE_CHAIN_RADIUS: float = 7.0 # 审判Ⅲ：引爆多远内的可爆物（米）
var ARC_WORLD_HP: float = 0.3 # 世界：触发血量线
var ARC_WORLD_SCALE: float = 0.35 # 世界：时间倍率
var ARC_WORLD_SEC: float = 3.0 # 世界：持续的真实时间（秒）
var ARC_WORLD_CD: float = 60.0 # 世界：冷却（秒）

# === 街景 ===
var TREE_MAX_HP: int = 4 # 树的耐久
var TREE_LOSS: int = 60 # 砸断一棵树的损失金额

# === 命运牌（前缀 FATE_，逻辑在 cards/fate_runtime.gd） ===
var FATE_PRIESTESS_XP: float = 1.6 # 女祭司：升级要多攒的经验倍率
var FATE_EMPRESS_EVERY: int = 8 # 皇后：砸碎多少件掉一颗石榴
var FATE_EMPRESS_HEAL: float = 0.07 # 皇后：石榴回血比例
var FATE_EMPRESS_GROW: int = 2 # 皇后：满血时吃，血量上限加多少
var FATE_EMPRESS_HURT: float = 1.3 # 皇后：挨打倍率
var FATE_ZONE_EVERY: float = 7.0 # 皇帝：一块地用完后多久能再圈（秒），加上持续时间约 13 秒一轮
var FATE_ZONE_SEC: float = 6.0 # 皇帝：地盘持续（秒）
var FATE_ZONE_RADIUS: float = 4.2 # 皇帝：地盘半径（米）
var FATE_ZONE_DMG: float = 2.0 # 皇帝：圈内伤害倍率
var FATE_ZONE_OUT_DMG: float = 0.8 # 皇帝：圈外伤害倍率
var FATE_ZONE_HURT: float = 0.5 # 皇帝：圈内挨打倍率
var FATE_POPE_CD: float = 0.5 # 教皇：招式冷却倍率
var FATE_POPE_SKILL: float = 1.35 # 教皇：招式伤害倍率
var FATE_POPE_MELEE: float = 0.65 # 教皇：近战伤害倍率
var FATE_LOVERS_MAX: int = 6 # 恋人：最多养几张塔罗
var FATE_HANGED_MAX: float = 1.3 # 倒吊人：最多加多少伤害
var FATE_HANGED_HEAL_CAP: float = 0.6 # 倒吊人：回血最多回到几成
var FATE_WEAVE_SEC: float = 6.0 # 节制：放完招式后近战强化几秒
var FATE_WEAVE_DMG: float = 1.9 # 节制：强化期间近战倍率
var FATE_WEAVE_IDLE: float = 0.85 # 节制：平时近战倍率
var FATE_WEAVE_REFUND: float = 0.35 # 节制：近战每打中一下，招式冷却少几秒
var FATE_DEVIL_HP: float = 0.65 # 恶魔：血量上限剩几成
var FATE_DEVIL_PICKS: int = 3 # 恶魔：立刻连选几次强化
var FATE_STAR_HITS: int = 10 # 星星：打中多少下掉一颗流星
var FATE_STAR_DMG: int = 9 # 星星：流星伤害
var FATE_STAR_RADIUS: float = 2.4 # 星星：流星半径（米）
var FATE_MOON_DMG: float = 0.6 # 月亮：影子伤害比例
var FATE_MOON_DELAY: float = 0.32 # 月亮：影子晚多久出手（秒）
var FATE_MOON_DASH: float = 1.6 # 月亮：冲刺冷却倍率
var FATE_SKIP_HP: int = 10 # 不抽命运牌时给的血量上限

# === 塔罗搭档合体（前缀 DUO_，逻辑在 cards/arcana_runtime.gd） ===
var DUO_NEED_TIER: int = 2 # 两张牌都要到第几阶才合体
var DUO_ASSASSIN_MULT: float = 1.5 # 暗杀名单：隐身第一击再乘
var DUO_ASSASSIN_RATIO: float = 0.55 # 暗杀名单：处决血量线
var DUO_MAGIC_INTERVAL: float = 5.0 # 戏法炸弹：杂物飞的间隔（秒）
var DUO_MAGIC_BLAST: float = 2.2 # 戏法炸弹：爆炸半径（米）
var DUO_LION_EVERY: int = 5 # 百兽之王：打飞几个人来一头狮子
var DUO_WHEEL_HURRY: float = 6.0 # 清算日：每挨一次打，转盘提前几秒
var DUO_WHEEL_MIN: int = 8 # 清算日：账本最少按多少算
var DUO_WHEEL_RANGE: float = 7.0 # 清算日：范围（米）
var DUO_SUN_RADIUS: float = 1.5 # 烈日战车：冲锋时日轮半径倍率
var DUO_SUN_RATE: float = 3.0 # 烈日战车：冲锋时灼烧频率倍率

# === 悬赏与自选塔罗（逻辑在 stages/bounty.gd、stages/stage_flow.gd） ===
var BOUNTY_PER_HALF: int = 1 # 每半场几单悬赏
var BOUNTY_GAP: float = 10.0 # 两单之间至少隔几秒
var BOUNTY_WANTED_HP: float = 2.5 # 金牌警官的血量倍率
var PICK_ARCANA_POINTS: int = 3 # 自选塔罗给几点
