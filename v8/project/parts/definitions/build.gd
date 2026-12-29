class_name ThingBuild
extends RefCounted
## 一次装配解析结果。保存资源引用与出击配置，不保存伤势、射击计时或存档路径。
var cabin
var frame
var leg
# 左右实装与整机运动解算分开。旧生涯配置只指定一对同型腿。
var legs:Dictionary={}
var leg_protection:Dictionary={}
# weapon 为旧单炮读取接口。每侧运行状态单独持有，其他代码通过 weapons 取实装。
var weapons:Dictionary={}
var weapon:
    get:return weapons.get("R",weapons.get("L"))
    set(value):
        var side="R" if weapons.has("R") or not weapons.has("L") else "L"
        if value:weapons[side]=value
        else:weapons.erase(side)
var armor
var modules: Dictionary = {}
var protection
var quote
var reinforced: bool

func _init(catalog,gun,front_pack:bool,left=null):
    cabin=catalog.cabin
    frame=catalog.frame
    leg=catalog.combat_leg
    if gun:weapons["R"]=gun
    if left:weapons["L"]=left
    reinforced=front_pack
    armor=catalog.reinforced if reinforced else catalog.original
    protection=catalog.protection
    quote=catalog.quote
    var right_feed:bool=gun!=null and not gun.is_missile()
    var left_feed:bool=left!=null and not left.is_missile()
    for part in catalog.internals:
        if part.role in ["GUN","BELT"]:
            if gun and (part.role=="GUN" or right_feed):modules[part.role]=part
            if left and (part.role=="GUN" or left_feed):modules[part.role+"_L"]=part
            continue
        if part.role in ["MAG","FEED"] and not ((left_feed and not left.is_pod()) or (right_feed and not gun.is_pod())):continue
        modules[part.role]=part

func weapon_label(compact:=false) -> String:
    if compact and weapons.size()==2:
        if weapons.L.part_id==weapons.R.part_id:return weapons.R.short_name+" ×2"
        return weapons.L.short_name+" / "+weapons.R.short_name
    var labels:PackedStringArray=[]
    for side in ["L","R"]:
        if weapons.has(side):labels.append(("左 " if side=="L" else "右 ")+weapons[side].short_name)
    return "  ".join(labels) if not labels.is_empty() else "未装"

func subtotal() -> int:
    return quote.subtotal()+armor.cost

func total() -> int:
    var cost:int=subtotal()
    for item in weapons.values():cost+=item.cost
    return cost

func damage_config() -> Dictionary:
    # 每台机体和每个受弹分析副本独享一份。JSON 只含平面几何。
    var geometry=JSON.parse_string(FileAccess.get_file_as_string(cabin.plate_layout))
    var data: Dictionary={}
    for id in modules:
        data[id]=modules[id].damage_data()
        if id in ["GUN","GUN_L","BELT","BELT_L"]:
            var side="左" if id.ends_with("_L") else "右"
            data[id].label=side+data[id].label
            data[id].title=side+data[id].title
    var gauge:Dictionary=protection.thickness(armor)
    gauge.merge(armor.sections,true)
    gauge.merge(leg_protection,true)
    return {"plates":geometry.plates,"mm":gauge,"modules":data,
        "generator":cabin.interior_generator,"ends":geometry.get("ends",[geometry.plates.size()]),
        "emergency_seconds":modules.BAT.emergency_seconds,
        "battery_ratio":modules.BAT.damaged_accel_ratio,"radiator_ratio":modules.RAD.damaged_speed_ratio,
        "limp_speed":leg.mobility.limp_speed,"limp_turn":leg.mobility.limp_turn}
