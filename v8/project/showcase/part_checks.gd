extends Node
const Catalog=preload("res://parts/catalog.tres")
const Fit=preload("bay/fit.gd")
const Armor=preload("combat/armor.gd")
const Training=preload("res://parts/profiles/damage/training_only.tres")
var checks:=0
var failures:=0

func _ready():
    run.call_deferred()

func check(ok:bool,label:String):
    checks+=1
    if not ok:failures+=1
    print("OK " if ok else "FAIL ",label)

func legacy() -> Dictionary:
    # V7.1 格式的合成样本。使用 JSON 的实际浮点数转换，不读取用户存档。
    return JSON.parse_string('{"format":"assembly-bay3d/1","reinforced":true,"parts":{"cab":{"part":"cab","parent":"","socket":"","pitch":0},"bed":{"part":"frame","parent":"cab","socket":"bed","pitch":0},"L":{"part":"foundry","parent":"bed","socket":"L","pitch":0},"R":{"part":"reverse","parent":"bed","socket":"R","pitch":0},"weapon_r":{"part":"b8b_r02","parent":"cab","socket":"weapon_r","pitch":0}}}')

func registry():
    check(Catalog.validate().is_empty(),"catalog references")
    check(Catalog.parts().size()==26 and Catalog.internals.size()==14,"part definitions and damage roles")
    for part in Catalog.parts():
        check(Catalog.find(part.part_id)==part and part.resource_path.begins_with("res://parts/"),"lookup "+part.part_id)
    check(Catalog.warehouse()==["frame","foundry","reverse","b8b_r02","b8b_ap","b8b_fast","ss11"],"workshop order")
    var guided=Catalog.gun("ss11")
    check(guided.is_missile() and not Catalog.player_default.is_missile() and guided.assembly!=Catalog.player_default.assembly,"independent guided station")
    check(guided.primary.penetration(0.)==guided.primary.penetration(900.) and guided.primary.jet_length>0.,"HEAT profile")
    var mixed=Catalog.pair(Catalog.player_default,guided,true)
    check(mixed.modules.has("BELT_L") and mixed.modules.has("MAG") and not mixed.modules.has("BELT"),"mixed station feed")
    var rockets=Catalog.pair(guided,guided,true)
    check(rockets.modules.has("GUN_L") and rockets.modules.has("GUN") and not rockets.modules.has("MAG") and not rockets.modules.has("FEED"),"external ordnance only")
    var gun=Catalog.player_default
    for field in ["damage","full_range","edge_multiplier","reset_seconds"]:
        check(not field in gun,"removed "+field)
    check(not gun.has_method("power"),"removed old HP formula")
    check(gun.rpm==200. and gun.maximum_range==900.,"V7.1 working copy overrides")
    check(gun.effective_range()==900. and gun.effective_range(true)==900.,"cartridge cutoff")
    check(gun.primary.penetration(225.)==37. and gun.primary.penetration(901.)==0.,"interpolation and endpoint")
    check(gun.primary.full_damage_mm==8. and gun.primary.bounce_deg==70.,"residual threshold and ricochet")
    check(is_equal_approx(gun.primary.penetration(30.),39.6) and gun.primary.penetration(150.)==38.,"near range")
    check(gun.primary.penetration(300.)==36. and gun.primary.penetration(450.)==32. and gun.primary.penetration(600.)==28.,"middle range")
    check(gun.primary.penetration(900.)==20. and gun.calibration.penetration(900.)==62. and gun.calibration.penetration(901.)==0.,"900 m endpoint for both rounds")
    var invalid=Catalog.duplicate()
    invalid.weapons=Catalog.weapons.duplicate()
    var item=gun.runtime_copy()
    invalid.weapons.append(item)
    check(not invalid.validate().is_empty(),"reject duplicate ID")
    item.part_id="qa"
    item.socket_family="bed.1"
    check(not invalid.validate().is_empty() and not invalid.matches("qa","bed"),"reject wrong family and wrong category")
    item.socket_family=gun.socket_family
    item.primary=null
    check(not invalid.validate().is_empty(),"missing primary")
    item.primary=gun.primary.duplicate()
    item.primary.penetration_mm=PackedVector2Array([Vector2(5,1),Vector2(5,2)])
    check(not invalid.validate().is_empty(),"non-increasing curve")
    item.primary=gun.primary
    item.assembly=null
    check(not invalid.validate().is_empty(),"missing visual")
    item.assembly=gun.assembly
    check(invalid.validate().is_empty(),"valid variant")
    invalid.internals=Catalog.internals.duplicate()
    invalid.internals.pop_back()
    check(not invalid.validate().is_empty(),"missing damage role")
    invalid.internals=Catalog.internals.duplicate()
    invalid.original=Catalog.original.duplicate()
    invalid.original.cabin_id="unknown"
    check(not invalid.validate().is_empty(),"wrong armor")
    check(Catalog.validate().is_empty(),"no catalog mutation")

func resolve():
    var doc=legacy()
    var fit=Fit.new()
    fit.state=Fit.validate(doc)
    check(fit.state.size()==5,"V7.1 mixed preview leg save")
    if fit.state.is_empty():return
    var build=fit.resolve()
    check(build.leg==Catalog.combat_leg and fit.state.R.part=="reverse","deploy heavy without changing preview")
    check(build.total()==7007 and build.subtotal()==6338,"armed quote")
    check(build.armor.front==60 and build.armor.side==40 and build.armor.rear==30,"reinforced armor")
    fit.reinforced=false
    var older=fit.resolve()
    check(older.total()==7089 and older.armor.front==45 and older.armor.rear==45,"original armor quote")
    fit.remove("weapon_r")
    var empty=fit.resolve()
    check(empty.weapon==null and empty.total()==6420 and empty.modules.size()==10,"unarmed original quote")
    check(Armor.new(empty).slots.size()==19,"unarmed hitboxes")
    fit.remove("bed")
    check(fit.state.size()==1 and fit.resolve().leg==Catalog.combat_leg,"partial loadout")
    var malformed=legacy()
    malformed.parts.L.pitch=3
    check(Fit.validate(malformed).is_empty(),"bad pitch")
    malformed=legacy()
    malformed.parts.L.part="b8b_r02"
    check(Fit.validate(malformed).is_empty(),"wrong slot")
    malformed=legacy()
    malformed.parts.bed.parent="R"
    check(Fit.validate(malformed).is_empty(),"wrong parent")
    malformed=legacy()
    malformed.reinforced=1.
    check(Fit.validate(malformed).is_empty(),"malformed armor flag")
    var r=fit.plan("frame","bed",false,0)
    fit.state=r.after
    check(fit.plan("foundry","L",true,0).has("after"),"paired legs")
    check(not fit.plan("foundry","L",true,-110).has("after"),"blocked leg pose")
    var a=Armor.new(build)
    var b=a.clean_copy()
    check(a.cfg.modules.size()==16 and a.slots.size()==22 and a.cfg.modules.has("OPT_UP") and a.cfg.modules.has("OPT_LOW"),"armed damage geometry")
    check(a.cfg.modules.BAT.points==4 and a.cfg.modules.BAT.drag==12 and a.reserve==3.,"battery data")
    check(a.cfg.mm.LINL==6 and a.cfg.mm.BULK==10 and a.cfg.mm.hip==24,"common armor")
    check(a.cfg.battery_ratio==.6,"battery acceleration ratio")
    check(a.cfg.radiator_ratio==.7,"radiator speed ratio")
    b.cfg.mm.hip=80.
    b.cfg.modules.BAT.points=1
    b.damage.ENG=6
    b.tick(.5)
    check(a.cfg.mm.hip==24 and a.cfg.modules.BAT.points==4 and a.damage.is_empty(),"independent copies")
    check(b.reserve==2.5 and a.reserve==3.,"emergency supply per actor")
    var alternate=Catalog.duplicate()
    alternate.reinforced=Catalog.reinforced.duplicate()
    alternate.reinforced.front=73.
    alternate.reinforced.cost+=50
    alternate.internals=Catalog.internals.duplicate()
    var i=alternate.internals.find(Catalog.find("BAT"))
    alternate.internals[i]=alternate.internals[i].duplicate()
    alternate.internals[i].emergency_seconds=5.
    alternate.internals[i].points=8
    var test=alternate.resolve(doc.parts,true)
    var fresh=Armor.new(test)
    check(test.total()==7057 and fresh.cfg.mm.front==73. and a.cfg.mm.front==60.,"edited armor and price propagate")
    check(fresh.reserve==5. and fresh.cfg.modules.BAT.points==8,"edited internal propagates")
    var drive=build.leg.mobility
    check(drive.forward==6. and drive.reverse==4. and drive.strafe==3.6 and drive.yaw_speed_deg==135.,"drive fields")
    check(drive.b_rate==3.2 and drive.c_rate==2.8 and not "sensitivity" in drive,"gaits independent of look")
    check(Training.hit_loss(450.,900.)==24. and Training.hit_loss(675.,900.)==18. and Training.hit_loss(900.,900.)==12. and Training.hit_loss(901.,900.)==0.,"training attenuation")
    check(Training.hit_loss(90.,90.)==24. and Training.hit_loss(91.,90.)==0.,"short-range training cutoff")

func training(site:String):
    # 训练靶类型由窗口记忆。每次先明确选择移动靶，再验证切换与跨场景保留。
    if site=="yard":check(not get_window().get_meta("mobile_range",true),"static selection retained after leaving mill")
    get_window().set_meta("mobile_range",true)
    get_tree().change_scene_to_file("res://showcase/%s/%s.tscn"%[site,site])
    await get_tree().scene_changed
    var w=get_tree().current_scene
    w.set_process(false)
    var c=w.cannon
    var f=c.field
    check(not f.duel and f.mobile and f.walkers.size()>0,site+" mobile training")
    var t=f.targets[0]
    f.strike({"id":0,"distance":20.,"point":t.center},c.cfg)
    check(t.hp==76.,site+" mobile damage")
    f.toggle()
    check(not f.mobile and f.targets.size()>0,site+" plate mode")
    t=f.targets[0]
    for i in 5:f.strike({"id":0,"distance":20.,"point":t.center},c.cfg)
    check(t.hp==0 and t.time==2.4 and f.kills==1,site+" static defeat")
    f.tick(2.41)
    check(t.hp==100 and t.time==0,site+" static respawn")
    w.queue_free()
    await get_tree().process_frame
    await get_tree().create_timer(.3).timeout

func run():
    registry()
    resolve()
    if "--training" in OS.get_cmdline_user_args():
        await training("mill")
        await training("yard")
    print("PARTS checks=",checks," failed=",failures)
    get_tree().quit(int(failures>0))
