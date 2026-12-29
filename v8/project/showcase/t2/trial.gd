extends RefCounted
## A temporary, two-station proving-ground loadout. No ledger or bay-state writes.
const Catalog=preload("res://parts/catalog.tres")
const Fit=preload("fitting.gd")
const ARENA="res://showcase/arena/arena.tscn"
const Names=preload("res://parts/machines.tres")
const BAY="res://showcase/t2/bench.tscn"
const RANGE="res://showcase/mill/mill.tscn"
const KEY=&"side_station_trial"
const T2="foreman"
const M1="generation-i"
# Steelworks range datum. Used only for the static target and initial
# vertical sight alignment on reset. No live target tracking.
const TARGET:=Vector3(80.,0.,116.)
const SIGHT_HEIGHT:=3.88

# Shared by the bench and deployment. Runtime fields must read the active overrides.
static var POD:=preload("res://parts/weapons/t73_c.tres")
static var HE:=preload("res://parts/ammunition/t73_he.tres")
const PRESS={"model":T2,"L":"b8b_r02","R":"t73_c"}
const ESCORT={"model":M1,"L":"b8b_ap","R":"ss11"}

static func weapon(id:String):
    return POD if id==POD.part_id else Catalog.gun(id)

static func options(include_r05:=false)->Array:
    var ids:Array=[""]
    for gun in Catalog.weapons:
        if gun.socket_family=="cabin.r04" and gun.mount_profile.code=="R04":
            ids.append(gun.part_id)
    if include_r05:ids.append(POD.part_id)
    return ids

static func valid(data:Dictionary)->bool:
    if not Fit.valid(data):return false
    var allowed=options(data.model==T2)
    if data.get("L") not in allowed or data.get("R") not in allowed:return false
    return data.L!="" or data.R!=""

static func opening(win:Window)->Dictionary:
    var file:=ConfigFile.new()
    if "--audit" not in OS.get_cmdline_user_args():file.load("user://arena_outfits.cfg")
    return restore(win,file)

static func restore(win:Window,file:ConfigFile)->Dictionary:
    # An obsolete part in one preset must not invalidate the other machine.
    # Use exactly the same two defaults in the garage and on the unit cards.
    var outfits:Dictionary={T2:PRESS.duplicate(),M1:ESCORT.duplicate()}
    for model in [T2,M1]:
        var record=file.get_value("garage",model,{})
        if record is Dictionary and record.get("model")==model and valid(record):
            outfits[model]=record.duplicate()
    var colours:Dictionary={}
    for model in outfits:
        var palette=file.get_value("livery",model,{})
        if palette is Dictionary and palette.has("all"):
            var safe:Dictionary={}
            for key in ["all","cab","bed","L","R","gun_L","gun_R"]:
                if palette.get(key) is int:safe[key]=clampi(palette[key],0,3)
            if safe.has("all"):colours[model]=safe
    win.set_meta("arena_finishes",colours)
    win.set_meta("trial_outfits",outfits)
    win.set_meta("arena_garage",true)
    return outfits.get(file.get_value("garage","selected",""),outfits[T2]).duplicate()

static func snapshot(outfits:Dictionary,active:String,paints:Dictionary={})->ConfigFile:
    var file:=ConfigFile.new()
    for model in outfits:
        if valid(outfits[model]):file.set_value("garage",model,outfits[model].duplicate())
    for model in paints:file.set_value("livery",model,paints[model].duplicate())
    file.set_value("garage","selected",active)
    return file

static func save_outfits(win:Window,outfits:Dictionary,active:String,paints:Dictionary={})->bool:
    if "--audit" in OS.get_cmdline_user_args() or not win.has_meta("arena_garage"):return true
    # Publish the two loadouts and both finishes as one transaction.
    const PATH="user://arena_outfits.cfg"
    var tmp:=PATH+".tmp"
    if snapshot(outfits,active,paints).save(tmp)!=OK:return false
    var folder=DirAccess.open("user://")
    return folder!=null and folder.rename(tmp.get_file(),PATH.get_file())==OK

static func selection(win:Window)->Dictionary:
    if win.has_meta(KEY):return win.get_meta(KEY).duplicate()
    return {"model":T2,"L":Catalog.player_default.part_id,"R":POD.part_id if "--t73" in OS.get_cmdline_user_args() else "ss11"}

static func equipped(win:Window)->bool:
    return win.has_meta(KEY)

static func arm(win:Window,data:Dictionary)->bool:
    if not valid(data):return false
    win.set_meta(KEY,data.duplicate())
    return true

static func build(win:Window):
    return resolve(selection(win))

static func explosive(pick:Dictionary,side:String)->bool:
    return pick.get(side,"")==POD.part_id and pick.get("he_"+side,false)==true

static func set_explosive(pick:Dictionary,side:String,enabled:bool):
    if enabled and pick.get(side,"")==POD.part_id:pick["he_"+side]=true
    else:pick.erase("he_"+side)

static func loaded(pick:Dictionary,side:String):
    var gun=weapon(pick[side])
    if not explosive(pick,side):return gun
    # Never mutate the catalog or the other station's load.
    var pod=gun.duplicate()
    pod.primary=HE
    pod.short_name=gun.short_name.trim_suffix("-C")+"-"+HE.label
    pod.display_name=gun.display_name+" · 高爆"
    return pod

static func resolve(pick:Dictionary):
    return Fit.fit(Catalog.pair(loaded(pick,"L"),loaded(pick,"R"),true),pick)

static func prepare(rig,data:Dictionary):
    if data.model==T2:rig.set_meta("station_adapter",load("res://showcase/t2/rack.gd"))
    rig.set_meta("leg_pair",Fit.slots(data))

static func walker(id:String,data:Dictionary={}):
    var rig=load("res://showcase/t2/walker.gd").new() if id==T2 else preload("res://showcase/mill/walker.gd").new()
    prepare(rig,{"model":id} if data.is_empty() else data)
    return rig

static func title(data:Dictionary)->String:
    var station:="R04"
    if POD.part_id in [data.L,data.R]:station="R05" if data.L==data.R or "" in [data.L,data.R] else "R04 + R05"
    return Names.display_name(data.model)+"   /   "+station+"    ·    "+("试装" if data.model==T2 else "对照")
