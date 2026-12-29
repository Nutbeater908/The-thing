extends "res://showcase/combat/paired_checks.gd"
const Trial=preload("trial.gd")

func open_lab():
    if world.has_draft():verify(world.apply_draft(),"confirm before range")
    world.hud.controls.range.pressed.emit()
    await get_tree().scene_changed
    world=get_tree().current_scene
    world.set_process(false)
    world.set_process_input(false)
    world.captured=true
    c=world.cannon
    advance(6)

func return_bench():
    world.inspect_ui.change_site()
    await get_tree().scene_changed
    world=get_tree().current_scene
    world.set_process(false)

func fire_once(key):
    c.trigger(true,key)
    c.trigger(false,key)
    advance(1)

func run():
    var win=get_window()
    var ledger_before=win.get_meta("bay_state").duplicate(true) if win.has_meta("bay_state") else null
    var initial=Trial.selection(win)
    verify(Trial.arm(win,initial) and initial.model==Trial.T2,"T2 temporary choice")
    await scene(Trial.BAY)
    verify(world.mounts.size()==2 and world.rig.has_method("t2_chassis"),"T2 real geometry")
    verify(world.rig.get_node_or_null("Traverse")==null and world.rig.members.size()>10,"drivable assembly")
    await picture("11-bench")
    world.detail("R")
    await picture("12-right")
    world.detail("L")
    await picture("13-left")
    world.home()
    world.hud.controls[Trial.M1].pressed.emit()
    await picture("14-m1")
    verify(not world.rig.has_method("t2_chassis"),"M1 same world")
    world.hud.controls[Trial.T2].pressed.emit()
    world.hud.controls.save.pressed.emit()
    verify(world.mounts.L.missile_mode and not world.mounts.R.missile_mode,"swap two mounts")
    world.choose("L","")
    world.choose("R","")
    verify(world.mounts.is_empty() and world.hud.controls.range.disabled,"bare hull / no firing")
    await picture("15-bare")
    for side in ["L","R"]:
        for id in Trial.options():
            if id=="":continue
            world.choose(side,id)
            var m=world.mounts[side]
            verify(m.profile!=Catalog.gun(id) and m.get_node_or_null("T2_Shoe_"+side)!=null,"adapter "+side+" "+id)
            verify(m.to_local(m.muzzle()).is_finite(),"valid origin "+side+" "+id)
    await picture("16-pair")
    world.choose("L",initial.L)
    world.toggle_sweep()
    world._process(1.1)
    verify(world.mounts.L.yaw_deg<0. and world.mounts.R.yaw_deg>0.,"articulation")
    world.toggle_sweep()
    var anchors:Dictionary={}
    for k in world.mounts:anchors[k]=world.mounts[k].position
    await open_lab()
    var f=c.field
    var pilot=world.rig
    verify(pilot.has_method("t2_chassis") and not f.walkers[0].node.has_method("t2_chassis"),"range uses T2 versus M1")
    verify(c.guns.size()==2 and c.guns.R.cfg.is_missile() and not c.guns.L.cfg.is_missile(),"kept mixed loadout")
    for k in c.guns:verify(c.guns[k].mount.position.is_equal_approx(anchors[k]),"bay/range "+k+" parity")
    print("aim ",c.aim.id," at ",c.aim.point," eyes ",pilot.eyes," L/R ",c.guns.L.impact.id," ",c.guns.R.impact.id)
    verify(world.view==0 and c.aim.id==0 and c.guns.L.impact.id==0 and c.guns.R.impact.id==0,"initial convergence")
    await picture("17-chase")
    world._warp(0)
    f.zoom=true
    advance(5)
    verify(c.aim.id==0 and c.guns.L.impact.id==0 and c.guns.R.impact.id==0 and c.aim.distance>45.,"in-cab convergence at 50 m")
    await picture("18-cab")
    fire_once(MOUSE_BUTTON_LEFT)
    verify(c.guns.L.shots==1 and c.guns.R.shots==0 and c.guns.L.last_hit.has("report"),"left B8-B live")
    advance(5)
    fire_once(MOUSE_BUTTON_RIGHT)
    verify(f.guidance.flights.size()==1 and c.guns.R.mount.store_mask==2,"guided round leaves rack")
    advance(55)
    var hit=c.guns.R.last_hit
    print("impact ",hit.get("id")," ",hit.get("report",{}).get("path")," ",hit.get("piece"))
    verify(hit.get("guided",false) and hit.get("report",{}).has("jet"),"HEAT in flight to contact")
    verify(c.overlay.hit_replay!=null and c.overlay.hit_replay.burst>=2,"sustained replay")
    await picture("19-hit")
    world._warp(0)
    var start=pilot.position
    for i in 88:
        world.advance(1./60.,Vector2.UP)
        world._frame()
        c.tick(1./60.)
    print("DRIVE ",pilot.position," steps ",pilot.step_count)
    verify(pilot.position.distance_to(start)>2. and pilot.step_count>1,"T2 driver travels")
    world.inspect_ui.select_mode(2)
    var fleet=world.inspect_ui.fleet
    verify(not fleet[0].inner.is_empty() and not fleet[1].inner.is_empty() and fleet[0].armor.art.meshes.ENG!=fleet[1].armor.art.meshes.ENG,"independent T2 and M1 interiors")
    world.inspect_ui.select_mode(0)
    await return_bench()
    verify(world.selection==initial,"F5 retains selection")
    verify(world.selection.model==Trial.T2,"still T2")
    world.choose("R",initial.L)
    await picture("20-twin")
    await open_lab()
    world._warp(0)
    advance(5)
    both(true)
    advance(3)
    both(false)
    verify(c.guns.L.shots==1 and c.guns.R.shots==1,"dual B8-B triggers")
    verify(c.overlay.hit_replay!=null and c.overlay.hit_replay.burst>=2,"paired fire contacts")
    await return_bench()
    world.choose("R","")
    world.choose("L",initial.R)
    await open_lab()
    world._warp(0)
    advance(5)
    fire_once(MOUSE_BUTTON_LEFT)
    advance(60)
    verify(c.guns.size()==1 and c.side=="L" and c.last_hit.get("guided",false),"single port SS.11")
    verify(ledger_before==(win.get_meta("bay_state") if win.has_meta("bay_state") else null),"campaign bay untouched")
    print("T2 LIVE ",pass_count," passed ",failures," failed")
    get_tree().quit(0 if failures==0 else 1)
