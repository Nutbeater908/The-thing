extends "../t2/checks.gd"
const Glass=preload("../t2/geometry/furniture.gd")

func strike(origin:Vector3,dir:Vector3,gun):
    var sim=world.inspect_ui.analysis.sim
    var f:Transform3D=sim.unit.frame.global_transform
    var h=sim.cast(f*origin,(f.basis*dir).normalized())
    verify(not h.is_empty(),"mesh hit "+str(origin))
    if h.is_empty():return {}
    sim.weapon=gun
    sim.preview(h)
    var r=sim.forecast
    print("PROBE ",origin," ",h.piece," ",gun.short_name," ",r.entry," ",r.zone," ",r.nominal," / ",r.required," ",r.result," ",r.path)
    return r

func run():
    var win=get_window()
    var start=Trial.opening(win)
    verify(Trial.arm(win,start),"default")
    win.set_meta("finish_foreman",{"all":1})
    await scene(Trial.BAY)
    var v=world.inspect_ui
    verify(world.rig.armor.cfg.plates.size()==37,"T2 multi-section shell")
    verify(world.rig.cfg.forward<5. and world.rig.armor.slots.size()==22,"heavy kit")
    await picture("01-bench")
    world.install_from_slot("L",Trial.M1)
    for id in ["ENG","BAT"]:world.install_from_slot(id,Trial.Fit.KITS[id][2].part_id)
    var changed=world.outfit_build
    verify(changed.legs.L!=changed.legs.R and world.rig.cfg.forward>5.,"mixed leg and boost")
    verify(changed.modules.BAT.emergency_seconds<2. and changed.leg_protection.hip_L==24. and changed.leg_protection.hip_R==32.,"socket stats")
    await picture("02-mix")
    world.factory()
    var a=world.rig.armor
    verify(world.selection==start,"reset kit")
    v.select_mode(1)
    verify(v.fleet[0].ext.size()>10 and v.fleet[0].inner.size()==22,"T2 installed in viewer")
    for side in world.mounts:
        for group in world.mounts[side].ballistic_parts():
            verify(group[0].is_visible_in_tree(),"visible mounted "+str(group[0].name))
    await picture("03-armor")
    v.select_mode(2)
    world.yaw=PI-.23
    world.elevation=.16
    world.place()
    await picture("04-interior")
    v.select_mode(1)
    world.yaw=PI*.5+.28
    world.place()
    v.toggle_analysis()
    var sim=v.analysis.sim
    for side in world.mounts:
        for pair in world.mounts[side].ballistic_parts():
            verify(sim.surfaces.any(func(row):return row[0]==pair[0]),"weapon in proof "+str(pair[0].name))
    var ap=Catalog.gun("b8b_ap")
    var b=Catalog.player_default
    var nose=Vector3(4.,.115,-.052)
    var t=strike(nose,Vector3.LEFT,b)
    verify(t.nominal==72. and t.result=="未击穿","B8 nose blocked")
    var p=strike(nose,Vector3.LEFT,Trial.POD)
    verify(p.nominal==72. and p.has("segment_end") and p.has("jet"),"T73 penetrates nose")
    var upper=strike(Vector3(4.,.625,-.302),Vector3.LEFT,Trial.POD)
    verify(upper.required>Trial.POD.primary.penetration(0.) and not upper.has("segment_end"),"slope defeats T73")
    var lower=strike(Glass.LOW+Glass.LOW_NORMAL*2.,-Glass.LOW_NORMAL,Trial.POD)
    verify(lower.get("optic","")=="OPT_LOW","lower optic")
    var top=strike(Glass.MAIN+Vector3.RIGHT*2.,Vector3.LEFT,Trial.POD)
    verify(top.get("optic","")=="OPT_UP","upper optic")
    verify(a.damage.is_empty(),"hover is stateless")
    var port=strike(Vector3(.341,.614,-4.),Vector3.BACK,ap)
    verify(port.events.size()>0 and port.events[0].id=="GUN_L","left mount screens the battery")
    var open_side=strike(Vector3(.317,.715,-4.),Vector3.BACK,ap)
    verify(open_side.nominal==46. and open_side.events.any(func(ev):return ev.id=="BAT"),"side opening exposes the battery")
    var rear_hit=strike(Vector3(-4.,.703,.016),Vector3.RIGHT,b)
    verify(rear_hit.nominal==32. and rear_hit.events.any(func(ev):return ev.id=="ENG"),"rear drive exposure")
    var ray=a.crossings(Vector3(.341,.614,-1.),Vector3(.341,.614,1.))
    var ids=ray.map(func(item):return item.id)
    verify(ids.has("HUMAN") and ids.has("LINL") and ids.has("MAG"),"T2 separated compartments")
    for i in [0,1,4]:
        v.analysis.set_weapon(i)
        await picture("05-map-"+str(i))
    var hit=sim.cast(sim.unit.frame.to_global(Vector3(-4.,.703,.016)),Vector3.RIGHT)
    verify(not hit.is_empty(),"test ray on mesh")
    sim.cumulative=true
    sim.fire(hit)
    sim.seek(.74)
    v.analysis.present()
    verify(sim.shots==1 and sim.last.has("jet") and a.damage.is_empty(),"isolated live HEAT")
    world.yaw=PI+.33
    world.place()
    await picture("06-proof")
    v.select_mode(0)
    verify(v.fleet.is_empty() and world.rig.armor==a and a.damage.is_empty(),"reset after preview")
    world.choose("model",Trial.M1)
    verify(world.rig.armor.cfg.plates.size()==12 and world.rig.cfg.forward==6.,"M1 preserved")
    verify(world.selection==Trial.ESCORT,"same M1 as the second deployment card")
    world.cycle_fit("leg_R",1)
    world.cycle_fit("skin",-1)
    v.select_mode(2)
    await picture("07-m1")
    v.select_mode(0)
    await open_lab()
    verify(c.build.legs.R.part_id=="foreman_drive" and c.rig.armor.cfg.mm.front==62.,"M1 hybrid transferred")
    var menu=world.sandbox_panel
    var sb=c.field.sandbox
    var evt=InputEventKey.new()
    evt.keycode=KEY_F9
    evt.pressed=true
    verify(menu.handle(evt) and menu.models.size()==2,"F9 chassis selector")
    menu.sync_state()
    menu.models[1].pressed.emit()
    menu.slider.value=30
    menu.generate.pressed.emit()
    verify(sb.current().node.has_method("t2_chassis") and sb.current().node.armor.cfg.mm.front==72.,"spawn a real heavy target")
    await picture("08-target")
    menu.resume()
    advance(3)
    world.inspect_ui.select_mode(2)
    verify(world.inspect_ui.fleet.any(func(entry):return entry.armor.cfg.mm.front==72.),"T2 in range inspection")
    world.inspect_ui.select_mode(0)
    await return_bench()
    v=world.inspect_ui
    world.choose("model",Trial.T2)
    verify(world.selection==start,"dual outfit memory")
    world.choose("L","t73_c")
    var before:Dictionary=world.selection.duplicate()
    world.install_from_slot("FEED",Trial.Fit.KITS.FEED[0].part_id)
    verify(not world.rig.armor.cfg.modules.has("MAG") and not world.rig.armor.cfg.modules.has("FEED") and world.selection==before,"external drum pair")
    v.select_mode(2)
    verify(v.fleet[0].inner.size()==19,"no phantom magazine on twin T73")
    v.select_mode(0)
    print("FIT SUITE ",pass_count," passed ",failures," failed")
    get_tree().quit(0 if failures==0 else 1)
