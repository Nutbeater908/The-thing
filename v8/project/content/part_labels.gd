extends RefCounted
# Labels remain in the editor. Field identifiers are never translated on disk.
const FIELDS={
    "part_id":"部件编号", "display_name":"全称", "short_name":"简称",
    "description":"简介", "icon":"图标资源", "socket_family":"接口系列",
    "cost":"采购价（工业点）", "mass_kg":"质量（kg）", "assembly":"装配场景",
    "rig_key":"骨架标识", "label":"弹种标记", "flight_speed":"弹丸初速",
    "penetration_mm":"穿深曲线", "bounce_deg":"跳弹角（°）", "full_damage_mm":"完整伤害所需余穿",
    "shaped_charge":"破甲射流", "jet_length":"射流长度（m）", "jet_falloff":"射流衰减",
    "high_explosive":"高爆范围伤害", "blast_radius":"爆风半径", "blast_damage":"爆风单件伤害",
    "blast_limit":"爆风影响件数", "fragment_count":"穿后破片数", "fragment_spread_deg":"破片扩散角（°）",
    "fragment_reach":"破片距离（m）", "fragment_damage":"破片单件伤害", "fragment_limit":"破片影响件数",
    "cabin_id":"关联机舱", "front":"正面装甲", "side":"侧面装甲",
    "rear":"背面装甲", "sections":"分区装甲（mm）", "emergency_seconds":"应急供电时间",
    "damaged_accel_ratio":"受损加速保留率", "left_mount":"左侧挂点", "right_mount":"右侧挂点",
    "frame_mount":"底架挂点", "hull_layout":"机舱几何布局", "interior_layout":"内构布局",
    "interior_generator":"内构生成器", "plate_layout":"装甲布局", "use_welded_atlas":"使用焊接贴图",
    "periscope_offset":"潜望镜偏移（m）", "low_viewer_offset":"下视镜偏移（m）", "surface_entry":"采用外壳入射点",
    "front_bounds":"前舱包围盒", "rear_bounds":"后舱包围盒", "sensitivity":"水平与垂直灵敏度",
    "return_time":"观察回正时间", "cabin":"默认机舱", "frame":"默认底架",
    "combat_leg":"战斗腿部", "preview_leg":"展示腿部", "weapons":"武器列表",
    "player_default":"玩家默认武器", "guard_default":"守卫默认武器", "original":"原装防护",
    "reinforced":"加强防护", "extra_armor":"其他防护", "protection":"通用装甲配置",
    "internals":"内构列表", "quote":"整机报价", "left":"左髋插槽",
    "right":"右髋插槽", "bounds":"底架包围盒", "role":"功能位",
    "points":"失效耐久", "drag_mm":"穿透阻力", "speed_factor":"速度倍率",
    "thrust_factor":"推力倍率", "traverse_factor":"转向倍率", "mobility":"机动配置",
    "walker_layout":"行走结构", "sides":"可用侧别", "pitch_degrees":"可选安装角（°）",
    "hip":"髋部位置", "knee":"膝部位置", "ankle":"踝部位置",
    "radii":"关节碰撞半径", "heel":"脚跟位置", "toe":"脚尖位置",
    "model_id":"机型编号", "origin_side":"所属阵营", "number":"型号序号",
    "experimental":"试验型号", "vehicle_class":"用途分类", "aliases":"机型别名",
    "in_service":"列装状态", "series":"阵营名称", "patterns":"量产编号格式",
    "trial_patterns":"试验编号格式", "models":"已登记机型", "forward":"前进速度（m/s）",
    "reverse":"后退速度（m/s）", "strafe":"横移速度（m/s）", "acceleration":"加速度（m/s²）",
    "brake":"制动减速度（m/s²）", "yaw_speed_deg":"最大转速（°/s）", "yaw_accel_deg":"转向角加速度（°/s²）",
    "reversal_accel_deg":"反转角加速度（°/s²）", "fine_accel_deg":"微调角加速度（°/s²）", "fine_angle_deg":"微调角度（°）",
    "walk_time":"A 行走步时（s）", "stride_time":"A 前进步时（s）", "side_time":"A 横移步时（s）",
    "spin_time":"A 转身步时（s）", "minimum_time":"A 最短步时（s）", "transfer":"换脚支撑时间（s）",
    "lead":"落脚预判系数", "hip_limit_deg":"髋关节限角（°）", "lean":"机舱前倾",
    "roll":"机舱侧倾", "impact":"落脚冲击", "lift_height":"A 抬脚高度",
    "b_rate":"B 最高步频", "b_lift_m":"B 抬脚高度（m）", "b_rest_deg":"B 静止髋角（°）",
    "b_side_seconds":"B 横移步时（s）", "b_turn_seconds":"B 转身步时（s）", "b_slow_seconds":"B 慢行步时（s）",
    "c_rate":"C 最高步频", "c_lift_m":"C 抬脚高度（m）", "c_rest_deg":"C 静止髋角（°）",
    "c_forward_m":"C 最大前进步长（m）", "c_side_m":"C 最大横移步长（m）", "c_reach_m":"C 最大触地跨度（m）",
    "limp_speed":"受损移速（m/s）", "limp_turn":"受损转速（°/s）", "code":"挂架型号",
    "inward":"向内射界（°）", "outward":"向外射界（°）", "depression":"俯角（°）",
    "elevation":"仰角（°）", "yaw_rate":"水平转速（°/s）", "pitch_rate":"俯仰转速（°/s）",
    "stabilization":"稳定系数", "spent_drag_mm":"失效后残余阻力", "main":"主装甲",
    "deck":"顶部装甲", "leg":"腿部装甲", "gun":"武器装甲",
    "feed":"供弹装甲", "base":"底板", "linr":"右侧内衬",
    "linl":"左侧内衬", "bulk":"内部隔板", "frame_and_legs":"底架与双腿（工业点）",
    "power":"动力系统（工业点）", "optics":"观瞄系统（工业点）", "damaged_speed_ratio":"受损移速保留率",
    "rate":"机舱最大转速", "stationary_start":"静止跟转起始角", "stationary_rest":"静止跟转停止角",
    "moving_start":"移动跟转起始角", "moving_rest":"移动跟转停止角", "slot":"接口代号",
    "title":"插槽名称", "family":"兼容系列", "position":"安装位置",
    "target_hp":"训练靶耐久", "hit_points":"命中扣减", "falloff_start_m":"衰减起始距离",
    "end_ratio":"末端保留比例", "respawn_seconds":"重置时间", "primary":"主弹种",
    "calibration":"测试弹种", "guidance_mode":"武器类型", "missile_speed":"导弹速度",
    "guidance_response":"制导响应系数", "round_count":"弹鼓容量（发）", "flight_fall":"重力加速度",
    "shot":"开火声音", "flight_loop":"飞行声音", "metal_hit":"金属命中声",
    "ground_hit":"地面命中声", "shot_pitch":"开火音调倍率", "flash_seconds":"炮口闪光时长",
    "flash_color":"炮口闪光颜色", "rpm":"射速", "maximum_range":"最大射程",
    "mount_profile":"配套挂架", "base_cone":"静止散布半角（°）", "move_cone":"满速附加散布（°）",
    "bloom_per_round":"单发散布增量（°）", "max_bloom":"附加散布上限（°）", "recovery_delay":"散布恢复延迟（s）",
    "recovery_time":"散布恢复时间（s）", "max_kick":"后坐偏角上限（°）", "kick_up":"垂直后坐冲量",
    "kick_right":"水平后坐冲量", "upward_chance":"上扬概率", "impulse_tau":"后坐衰减时间（s）",
    "recenter_tau":"回正时间（s）"
}
const GROUPS={
    "weapons":"武器", "ammunition":"弹药", "armor":"装甲", "cabins":"机舱",
    "frames":"底架", "legs":"机械腿", "internals":"内构", "profiles/mobility":"机动",
    "profiles/damage":"防护", "profiles/sockets":"接口", "profiles/mounts":"挂架",
    "profiles/quote":"报价", "machines.tres":"机型", "catalog.tres":"目录"
}
const TITLES={
    "catalog.tres":"装配目录", "machines.tres":"机型命名", "generation-i":"M1 通用步行战车", "foreman":"T2 重型步行战车",
    "profiles/mobility/camera.tres":"观察控制", "profiles/mobility/heavy.tres":"M1 重型腿机动",
    "profiles/mobility/t2.tres":"T2 承载腿机动", "profiles/mobility/t2_ring.tres":"T2 机舱回转",
    "profiles/damage/common.tres":"M1 共用防护", "profiles/damage/t2.tres":"T2 共用防护",
    "profiles/damage/training_only.tres":"训练靶", "profiles/quote/standard.tres":"整机基础报价",
    "ammunition/t73_heat.tres":"T73-C 破甲弹", "ammunition/t73_he.tres":"T73-C 高爆弹",
    "ammunition/ss11.tres":"SS.11 战斗部", "ammunition/b8b_ap.tres":"B8-B 穿甲弹",
    "ammunition/b8b_fast.tres":"B8-B 速射弹", "ammunition/ap_t.tres":"B8-B 标准弹",
    "ammunition/calibration.tres":"校验弹"
}
const DETAILS={
    "mass_kg":"部件登记质量，0 表示未称重。当前不参与机动计算。",
    "penetration_mm":"每项为 [距离 m, 穿深 mm]。距离严格递增，末点以外穿深归零。",
    "flight_speed":"弹鼓内该弹种的初速，瞄具、实弹和 AI 共用。",
    "maximum_range":"还受当前弹药曲线末点限制。", "round_count":"包括已经入膛的弹药。",
    "flash_color":"[红, 绿, 蓝, 不透明度]，各通道范围 0 至 1。",
    "sections":"局部厚度覆盖。main 主甲，cheek 颊甲，lower 下折板，belly 腹板，cooler 散热器，sponson 侧舱。",
    "sensitivity":"[水平, 垂直]，每个像素对应的弧度。", "pitch_degrees":"安装角列表，必须保留 0°。",
    "transfer":"与步频共同决定双脚接地的时间。", "patterns":"每个阵营一项，保留 {number} 占位符。",
    "trial_patterns":"每个阵营一项，留空沿用量产格式。", "cost":"自由装配中部分组件计入整机报价。",
    "fragment_count":"设为 0 时仅保留主弹道。", "full_damage_mm":"内构命中时，余穿达到该值会增加损伤。",
    "stabilization":"0 至 1，越大越稳定。", "upward_chance":"0 至 1，越大越倾向上扬。",
    "b_rate":"重型跨步的落脚频率上限。", "c_rate":"大步奔跑的落脚频率上限。"
}

static func group(path:String)->String:
    for prefix in GROUPS:
        if path==prefix or path.begins_with(prefix+"/"):return GROUPS[prefix]
    return "其他"

static func section(r:Resource,path:String)->String:
    if "model_id" in r:return TITLES.get(r.model_id,r.model_id)
    if TITLES.has(path):return TITLES[path]
    for key in ["display_name","title","code","label"]:
        if key in r and str(r.get(key)).strip_edges()!="":return str(r.get(key))
    return path.get_file().get_basename()

static func label(path:String,field:String)->String:
    if field=="acceleration" and path.ends_with("_ring.tres"):return "回转角加速度"
    if field=="assembly" and path.begins_with("profiles/quote/"):return "装配费（工业点）"
    if field=="hip" and path.begins_with("profiles/damage/"):return "髋部装甲"
    return FIELDS.get(field,field)
