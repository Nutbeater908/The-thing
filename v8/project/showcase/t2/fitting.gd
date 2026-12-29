extends RefCounted
## The bench, shooting range and arena all resolve a machine from this same
## small value dictionary. No writes to the company account or source resources.
const M1="generation-i"
const T2="foreman"
const Catalog=preload("res://parts/catalog.tres")
const Cab=preload("res://parts/cabins/t2.tres")
const Bed=preload("res://parts/frames/t2.tres")
const Carrier=preload("res://parts/legs/t2.tres")
const Heavy=preload("res://parts/profiles/damage/t2.tres")
const HIPS={"L":preload("res://parts/internals/refit/t2_hip_l.tres"),"R":preload("res://parts/internals/refit/t2_hip_r.tres")}
const STOCK={
    M1:[preload("res://parts/armor/reinforced.tres"),preload("res://parts/armor/original.tres"),preload("res://parts/armor/flank.tres"),preload("res://parts/armor/heavy.tres")],
    T2:[preload("res://parts/armor/t2.tres"),preload("res://parts/armor/t2_lite.tres"),preload("res://parts/armor/t2_guard.tres")]}
const KITS={
    "ENG":[preload("res://parts/internals/engine.tres"),preload("res://parts/internals/refit/diesel_h.tres"),preload("res://parts/internals/refit/diesel_s.tres")],
    "GEN":[preload("res://parts/internals/generator.tres"),preload("res://parts/internals/refit/generator_h.tres"),preload("res://parts/internals/refit/generator_s.tres")],
    "BAT":[preload("res://parts/internals/battery.tres"),preload("res://parts/internals/refit/battery_h.tres"),preload("res://parts/internals/refit/battery_s.tres")],
    "RAD":[preload("res://parts/internals/radiator.tres"),preload("res://parts/internals/refit/radiator_h.tres"),preload("res://parts/internals/refit/radiator_s.tres")],
    "BUS":[preload("res://parts/internals/bus.tres"),preload("res://parts/internals/refit/bus_h.tres")],
    "FEED":[preload("res://parts/internals/feeder.tres"),preload("res://parts/internals/refit/feeder_h.tres")]}
const NAMES={"skin":"主装甲","leg_L":"左腿","leg_R":"右腿","ENG":"发动机","GEN":"发电机","BAT":"蓄电池","RAD":"散热器","BUS":"配电板","FEED":"供弹机"}
const LEG_NAMES={M1:"M1 机动腿",T2:"T2 承载腿"}
const TRACKS=["leg_L","leg_R"]

static func choices(data:Dictionary,key:String)->Array:
    if key in TRACKS:return [M1,T2]
    if key=="skin":return STOCK[data.model]
    return KITS[key]

static func native(data:Dictionary,key:String)->String:
    if key in TRACKS:return data.model
    if key=="skin":return STOCK[data.model][0].part_id
    return KITS[key][1 if data.model==T2 else 0].part_id

static func slots(data:Dictionary)->Array:
    return [data.get("leg_L",data.model),data.get("leg_R",data.model)]

static func part_id(item)->String:
    return item if item is String else item.part_id

static func pick(data:Dictionary,key:String):
    var id=data.get(key,native(data,key))
    for option in choices(data,key):
        if id==part_id(option):return option
    return null

static func valid(data:Dictionary)->bool:
    if data.get("model","") not in [M1,T2]:return false
    for key in NAMES:
        if pick(data,key)==null:return false
    return true

static func set_option(data:Dictionary,key:String,id:String):
    if id==native(data,key):data.erase(key)
    else:data[key]=id

static func cycle(data:Dictionary,key:String,step:int):
    var options=choices(data,key)
    var i=options.find(pick(data,key))
    set_option(data,key,part_id(options[posmod(i+step,options.size())]))

static func fit(build,data:Dictionary):
    var heavy:bool=data.model==T2
    if heavy:
        build.cabin=Cab
        build.frame=Bed
        build.protection=Heavy
    build.armor=pick(data,"skin")
    build.reinforced=build.armor.part_id not in ["original","t2_lite"]
    for key in KITS:
        if build.modules.has(key):build.modules[key]=pick(data,key)
    var carriers:=0
    for side in ["L","R"]:
        var carrier:bool=pick(data,"leg_"+side)==T2
        build.legs[side]=Carrier if carrier else Catalog.combat_leg
        var plate=Heavy if carrier else Catalog.protection
        build.leg_protection["leg_"+side]=plate.leg
        build.leg_protection["hip_"+side]=plate.hip
        if carrier:
            build.modules[side]=HIPS[side]
            carriers+=1
    # Mix actual legs at the common saddle. Half the handling difference
    # comes from the inertia of the carrier, the rest from both drives.
    var base=Carrier if heavy else Catalog.combat_leg
    build.leg=base.duplicate()
    var drive=base.mobility.duplicate()
    var mix:=.5*float(heavy)+.25*carriers
    for k in ["forward","reverse","strafe","acceleration","brake","yaw_speed_deg","yaw_accel_deg","reversal_accel_deg","fine_accel_deg","limp_speed","limp_turn","c_rate","c_lift_m"]:
        drive[k]=lerpf(Catalog.combat_leg.mobility[k],Carrier.mobility[k],mix)
    var scale:float={"heavy":.91,"flank":.97,"t2_lite":1.105,"t2_guard":.95}.get(build.armor.part_id,1.)
    var thrust:float=scale
    var steer:float=scale
    for key in KITS:
        if not build.modules.has(key):continue
        var unit=build.modules[key]
        scale*=unit.speed_factor
        thrust*=unit.thrust_factor
        steer*=unit.traverse_factor
    # The existing C gait limits cadence. Do not advertise speed beyond
    # what it can achieve or accelerate the animation to satisfy a stat.
    drive.forward=minf(drive.forward*scale,drive.c_rate*drive.c_forward_m)
    drive.reverse*=scale
    drive.strafe=minf(drive.strafe*scale,drive.c_rate*drive.c_side_m)
    drive.acceleration*=thrust
    drive.yaw_speed_deg*=steer
    drive.yaw_accel_deg*=steer
    build.leg.mobility=drive
    return build
