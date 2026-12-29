extends RefCounted
## 按战区兵力裁剪本场部署表。首波按所选难度的上限投入，
## 第一批后援按战区 ETA 抵达，其后保留各难度原有的波次间隔。
const Rules=preload("../battle/rules.gd")

static func rules_for(preset:Rules,engagement:Dictionary)->Rules:
    if engagement.is_empty():return preset
    var match_rules:Rules=preset.duplicate()
    match_rules.ally_arrivals=_waves(preset.ally_arrivals,engagement.blue,engagement.blue_eta,preset.duration)
    match_rules.enemy_arrivals=_waves(preset.enemy_arrivals,engagement.red,engagement.red_eta,preset.duration)
    return match_rules

static func _waves(source:PackedFloat32Array,available:int,eta:int,duration:float)->PackedFloat32Array:
    var count:=clampi(available,0,source.size())
    var arrivals:=source.slice(0,count)
    if count==0 or eta<=0 or arrivals[count-1]<=0.:return arrivals
    var first:=0.
    for t in arrivals:
        if t>0.:
            first=t
            break
    var offset:=minf(eta-first,duration-1.-arrivals[count-1])
    for i in count:
        if arrivals[i]>0.:arrivals[i]+=offset
    return arrivals
