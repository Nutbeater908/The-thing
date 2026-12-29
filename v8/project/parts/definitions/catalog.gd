class_name ThingCatalog
extends Resource
const Part=preload("part_definition.gd")
const Cabin=preload("cabin_definition.gd")
const Frame=preload("frame_definition.gd")
const Leg=preload("leg_definition.gd")
const Weapon=preload("weapon_definition.gd")
const Plating=preload("armor_definition.gd")
const Internal=preload("internal_definition.gd")
const Battery=preload("battery_definition.gd")
const Radiator=preload("radiator_definition.gd")
const Protection=preload("protection_profile.gd")
const Quote=preload("quote_profile.gd")
const Build=preload("build.gd")
const PORT="weapon_r"
const LEFT_PORT="weapon_l"
const WEAPON_SLOTS=[LEFT_PORT, PORT]
const SECOND_MOUNT_DP=60
const VARIANT_DP=30
const ROLES=["ENG","GEN","FUEL","RAD","BAT","MAG","FEED","BUS","OPT","HUMAN","L","R","GUN","BELT"]

@export_group("机体")
@export var cabin: Cabin
@export var frame: Frame
## 未装腿或装配台试装其他腿时，仍用这套双腿出击。
@export var combat_leg: Leg
@export var preview_leg: Leg
@export_group("火力")
## 同接口新武器只在此注册一次。默认武器必须引用列表内的同一资源。
@export var weapons: Array[Weapon] = []
@export var player_default: Weapon
@export var guard_default: Weapon
@export_group("防护与内构")
@export var original: Plating
@export var reinforced: Plating
@export var extra_armor: Array[Plating] = []
@export var protection: Protection
@export var internals: Array[Internal] = []
@export_group("整机")
@export var quote: Quote

func parts() -> Array:
    return [cabin,frame,combat_leg,preview_leg,original,reinforced]+extra_armor+weapons+internals

func find(id:String) -> Part:
    for def in parts():
        if def and def.part_id==id:return def
    return null

func gun(id:String) -> Weapon:
    for item in weapons:
        if item and item.part_id==id:return item
    return null

func weapon_ids(slot:String=PORT) -> Array:
    var result: Array=[]
    for item in weapons:
        if item and matches(item.part_id,slot):result.append(item.part_id)
    return result

func warehouse() -> Array:
    return [frame.part_id,combat_leg.part_id,preview_leg.part_id]+weapon_ids()

func ports() -> Dictionary:
    return {PORT:cabin.right_mount.entry("cab"),LEFT_PORT:cabin.left_mount.entry("cab"),"bed":cabin.frame_mount.entry("cab"),
        "L":frame.left.entry("bed"),"R":frame.right.entry("bed")}

func matches(id:String,slot:String) -> bool:
    var part=find(id)
    var port=ports().get(slot)
    if not part or not port or part.socket_family!=port.family:return false
    if slot in WEAPON_SLOTS:return part is Weapon
    if slot=="bed":return part is Frame
    return part is Leg and (part.sides & (1 if slot=="L" else 2))!=0

func resolve(state:Dictionary,front_pack:bool) -> Build:
    # 空挂位必须保持空，不能回退到默认机炮。
    var build=pair(mounted(state.get(LEFT_PORT,{}).get("part",""),LEFT_PORT),
        mounted(state.get(PORT,{}).get("part",""),PORT),front_pack)
    var plate=find(state.get("cab",{}).get("plate",""))
    if plate is Plating:
        build.armor=plate
        build.reinforced=plate.part_id==reinforced.part_id
    return build

func mounted(id:String,slot:String) -> Weapon:
    return gun(id) if id!="" and matches(id,slot) else null

func from_slots(slots:Dictionary) -> Build:
    var armor_id:String=slots.get("armor","")
    var build=pair(mounted(slots.get(LEFT_PORT,""),LEFT_PORT),
        mounted(slots.get(PORT,""),PORT),armor_id==reinforced.part_id)
    var plate=find(armor_id)
    if plate is Plating:
        build.armor=plate
        build.reinforced=plate.part_id==reinforced.part_id
    return build

func pair(left:Weapon,right:Weapon,front_pack:bool) -> Build:
    return Build.new(self,right,front_pack,left)

func machine(selected:Weapon,front_pack:bool) -> Build:
    return pair(null,selected,front_pack)

func drill_pair(front_pack:bool) -> Build:
    return pair(player_default,gun("ss11") if "--ss11" in OS.get_cmdline_user_args() else player_default,front_pack)

func weapon_dp(left_id:String,right_id:String) -> int:
    var cost:int=SECOND_MOUNT_DP if left_id!="" and right_id!="" else 0
    for id in [left_id,right_id]:
        if id in ["b8b_ap","b8b_fast","ss11"]:cost+=VARIANT_DP
    return cost

func validate() -> PackedStringArray:
    var errors:=PackedStringArray()
    var seen: Dictionary={}
    for part in parts():
        if not part:
            errors.append("目录存在空部件引用")
            continue
        var id:String=part.part_id
        if id.strip_edges()=="" or seen.has(id):errors.append("部件 ID 为空或重复 "+id)
        if part.display_name.strip_edges()=="":errors.append(id+" 缺显示名")
        seen[id]=true
    if not quote or not protection:errors.append("缺整机报价或共用防护资源")
    if not cabin or not frame or not combat_leg or not preview_leg or not original or not reinforced:
        errors.append("缺机体或装甲引用")
        return errors
    if not cabin.left_mount or not cabin.right_mount or not cabin.frame_mount or not frame.left or not frame.right:
        errors.append("机舱或底架缺少接口")
        return errors
    if cabin.part_id!="cab":errors.append("当前装配格式的根机舱 ID 须为 cab")
    for p in [cabin.hull_layout,cabin.interior_layout,cabin.plate_layout,combat_leg.walker_layout]:
        if p.is_empty() or not FileAccess.file_exists(p):errors.append("缺模型或布局 "+p)
    for port in [[cabin.left_mount,LEFT_PORT],[cabin.right_mount,PORT],[cabin.frame_mount,"bed"],[frame.left,"L"],[frame.right,"R"]]:
        if port[0].slot!=port[1] or port[0].family.is_empty():errors.append("接口 ID 或系列错误 "+port[1])
    if not matches(frame.part_id,"bed"):errors.append("底架不兼容机舱")
    for leg in [combat_leg,preview_leg]:
        if not leg.pitch_degrees.has(0) or leg.sides==0:errors.append("机腿安装角或侧别无效 "+leg.part_id)
        for slot in ["L","R"]:
            if (leg==combat_leg or leg.sides & (1 if slot=="L" else 2)) and not matches(leg.part_id,slot):
                errors.append("机腿不兼容 "+leg.part_id+" "+slot)
    var drive=combat_leg.mobility
    if not drive or minf(drive.forward,minf(drive.reverse,drive.strafe))<=0 or drive.brake<=0 or drive.yaw_speed_deg<=0 or drive.transfer*drive.c_rate>=1.:
        errors.append("机腿缺可用的机动参数")
    for kit in [original,reinforced]+extra_armor:
        if kit.cabin_id!=cabin.part_id:errors.append(kit.part_id+" 不兼容当前机舱")
    for selected in [player_default,guard_default]:
        if not selected or not weapons.has(selected):errors.append("默认武器未注册")
    for item in weapons:
        if not item:continue
        var id:String=item.part_id
        if not matches(id,PORT) or not matches(id,LEFT_PORT):errors.append(id+" 与 R04 接口不兼容")
        if not item.mount_profile or item.mount_profile.code!="R04":errors.append(id+" 缺配套 R04 挂架")
        if not item.assembly or not item.primary:errors.append(id+" 缺模型或主弹药")
        if item.is_missile() and (item.missile_speed<=0. or item.guidance_response<=0. or not item.primary or item.primary.jet_length<=0. or item.primary.jet_falloff<0. or item.primary.jet_falloff>1.):
            errors.append(id+" 制导或破甲配置无效")
        if not item.shot or not item.metal_hit or not item.ground_hit:errors.append(id+" 缺射击或命中音效")
        if item.rpm<=0 or item.maximum_range<=0 or item.recovery_time<=0 or item.impulse_tau<=0 or item.recenter_tau<=0:
            errors.append(id+" 射速、射程与恢复时间须大于零")
        for ammo in [item.primary,item.calibration]:
            if not ammo:continue
            var previous:float=-1.
            if ammo.penetration_mm.is_empty():errors.append(id+" 穿深曲线为空")
            for pt in ammo.penetration_mm:
                if not pt.is_finite() or pt.x<0 or pt.x<=previous or pt.y<0:
                    errors.append(id+" 穿深曲线需按距离递增，数值非负")
                    break
                previous=pt.x
    var roles: Dictionary={}
    for part in internals:
        if not part:continue
        if roles.has(part.role) or part.role not in ROLES:errors.append("内构功能位未知或重复 "+part.role)
        if part.role=="BAT" and not part is Battery:errors.append("电池缺应急供电配置")
        if part.role=="RAD" and not part is Radiator:errors.append("散热器缺降额配置")
        roles[part.role]=true
    for role in ROLES:
        if not roles.has(role):errors.append("缺内构功能位 "+role)
    return errors
