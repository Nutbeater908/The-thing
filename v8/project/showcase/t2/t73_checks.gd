extends "res://showcase/t2/checks.gd"
const Coats=preload("../livery/wardrobe.gd")
const P="t73_c"

func tap_key(code:Key):
    var press:=InputEventKey.new()
    press.pressed=true
    press.keycode=code
    world._input(press)
    world._frame()
    c.tick(0.,true)

func check_optics():
    var initial:Vector3=c.aim.point
    var rig=world.rig
    tap_key(KEY_TAB)
    var lens:Vector3=rig.cabin.to_local(world.cam.global_position)
    print("T2 eye in hull ",lens," world ",world.cam.global_position," point ",c.aim.point)
    verify(world.view==1 and not world.cam.get_cull_mask_value(3),"upper prism cockpit layer")
    verify(world.cam.global_position.distance_to(rig.eyes)<.0001 and lens.distance_to(Vector3(1.365,.986,-.354))<.06,"eye on centre upper prism")
    verify(c.aim.id==0 and initial.distance_to(c.aim.point)<.035,"Tab retains original aim into cockpit")
    verify(rig.cabin.get_node("Hull/CabShadow").visible,"hidden cabin casts shadow")
    for gun in c.guns.values():
        verify(gun.impact.id==0 and not gun.blocked and gun.impact.point.distance_to(c.aim.point)<.05,"paired convergence "+gun.side)
    await picture("16-prism")
    tap_key(KEY_F1)
    verify(is_equal_approx(world.cam.fov,22.) and c.aim.point.distance_to(initial)<.035,"magnification preserves target")
    tap_key(KEY_F1)
    tap_key(KEY_TAB)
    verify(world.view==0 and world.cam.get_cull_mask_value(3) and c.aim.id==0 and c.aim.point.distance_to(initial)<.035,"Tab restores chase aim")
    tap_key(KEY_TAB)
    for pitch in [-.87,.54]:
        world.pitch=pitch
        world._frame()
        c.tick(0.,true)
        verify(world.cam.global_position.is_equal_approx(rig.eyes) and c.aim.point.is_finite() and not world.cam.get_cull_mask_value(3),"no hull clip on pitch "+str(pitch))
    for i in 36:
        world.advance(1./60.,Vector2.UP)
        world._frame()
        c.tick(1./60.)
        if not world.cam.global_position.is_equal_approx(rig.eyes):
            verify(false,"moving eye follows stabilised rig")
            return
    verify(rig.drive.length()>1. and world.cam.global_position.is_equal_approx(rig.eyes),"moving eye follows stabilised rig")

func run():
    var win=get_window()
    var initial=Trial.selection(win)
    verify(Trial.arm(win,initial) and initial.R==P and initial.L==Catalog.player_default.part_id,"initial mixed trial")
    verify(not Trial.arm(win,{"model":Trial.M1,"L":P,"R":""}),"R04 cannot host pod")
    await scene(Trial.BAY)
    verify(world.mounts.R.t73_mode and not world.mounts.L.t73_mode,"R05 right")
    verify(not world.hall.slings.visible,"T2 clears M1 slings")
    var ui=world.finishes
    ui.caps.menu.host.pressed.emit()
    verify(ui.sheet.visible,"finish selector")
    for i in [1,2,3]:
        ui.caps[str(i)].host.pressed.emit()
        verify(ui.preview()=={"all":i},"whole hull "+str(i))
        await picture("0"+str(i)+"-t2")
    ui.focus("gun_R")
    ui.choose(1)
    ui.focus("L")
    ui.choose(2)
    ui.focus("cab")
    ui.choose(0)
    verify(ui.preview()=={"all":3,"gun_R":1,"L":2,"cab":0},"independent coats")
    await picture("04-parts")
    ui.choose(-1)
    verify(not ui.preview().has("cab"),"restore inheritance")
    world.choose("model",Trial.M1)
    verify(not world.hud.catalog.has(P) and not world.mounts.R.t73_mode,"M1 fallback")
    verify(world.hall.slings.visible,"M1 retains its lifting tackle")
    ui.choose(2)
    verify(ui.preview()=={"all":2} and world.draft_paint(Trial.T2).size()==3,"model specific")
    await picture("05-city")
    world.choose("model",Trial.T2)
    verify(world.selection==initial,"T2 restore R05")
    ui.choose(1)
    ui.toggle()
    world.detail("R")
    await picture("06-drum")
    world.home()
    world.yaw=2.62
    world.place()
    await picture("07-rear")
    if "--live" in OS.get_cmdline_user_args():
        verify(world.apply_draft(),"apply both coatings")
        world.hud.controls.rotate.pressed.emit()
        await get_tree().scene_changed
        world=get_tree().current_scene
        world.set_process(false)
        world.set_process_input(false)
        world.captured=true
        c=world.cannon
        advance(6)
    else:await open_lab()
    var g=c.guns.R
    var f=c.field
    var a=world.rig.armor
    var s=g.mount.t73
    verify(g.cfg.is_pod() and not g.cfg.is_missile() and a.pod_rounds.R==8,"8 rounds incl chamber")
    verify(g.impact.point.distance_to(c.aim.point)<.05,"initial sight convergence")
    if f.lab:verify(c.aim.id==0 and g.impact.id==0,"static lab target aligned")
    await get_tree().process_frame
    verify(is_instance_valid(c.pods.sound.R) and c.pods.sound.R.get_parent()==g,"reload sound survives FX cleanup")
    print("aim ",c.aim," impact ",g.impact)
    await picture("08-chase")
    if "--live" in OS.get_cmdline_user_args():
        verify(not f.lab and f.walkers[0].behavior==2,"hostile AI")
        fire_once(MOUSE_BUTTON_RIGHT)
        advance(45)
        verify(g.shots==1 and f.guidance.flights.is_empty() and c.pods.flights.is_empty(),"duel firing")
        await return_bench()
        await open_lab()
        verify(c.field.lab and c.field.walkers[0].behavior==0,"F6 to F5 live/static round-trip")
        finish()
        return
    await check_optics()
    world._warp(0)
    f.zoom=true
    advance(5)
    g.rng.seed=723
    await picture("09-optic")
    fire_once(MOUSE_BUTTON_RIGHT)
    verify(c.pods.flights.size()==1 and g.last_hit.is_empty() and f.guidance.flights.is_empty(),"flight not instantaneous")
    verify(a.pod_rounds.R==7 and not a.can_fire("R") and a.can_fire("L") and s.last_count==7,"single consumption")
    fire_once(MOUSE_BUTTON_RIGHT)
    advance(15)
    print("impact ",g.last_hit.get("id")," / ",g.last_hit.get("piece")," / ",g.last_hit.get("flight_time")," / ",g.last_hit.get("report",{}).get("path"))
    verify(g.last_hit.get("report",{}).has("jet") and g.last_hit.get("flight_time",0.)>0.,"HEAT on contact")
    var expected:float=g.last_hit.get("distance",0.)/g.cfg.flight_speed
    verify(expected>0. and absf(g.last_hit.get("flight_time",0.)-expected)<.001,"HEAT flight time matches round")
    verify(g.shots==1 and c.pods.flights.is_empty(),"second shot blocked")
    verify(c.overlay.hit_replay!=null and c.overlay.hit_replay.burst>=1,"hit replay")
    advance(12)
    await picture("10-hit")
    fire_once(MOUSE_BUTTON_LEFT)
    verify(c.guns.L.shots==1 and g.shots==1,"other trigger independent")
    advance(48)
    verify(s.last_progress>.12 and s.last_progress<.4 and not a.can_fire("R"),"moving drum")
    await picture("11-reload")
    var progress=s.last_progress
    a.damage.BELT=10000
    advance(24)
    verify(not a.feed("R") and is_equal_approx(s.last_progress,progress) and a.can_fire("L"),"damaged drum isolated")
    a.damage.BELT=0
    advance(235)
    verify(a.can_fire("R") and s.last_progress==1.,"real time reload")
    a.damage.FEED=10000
    a.damage.MAG=10000
    verify(a.feed("R") and not a.feed("L"),"independent of B8 internal feed")
    f.sandbox.repair()
    verify(a.pod_rounds.R==8 and s.last_count==8 and a.can_fire("R"),"F9 rearm")
    await return_bench()
    verify(world.selection==initial and Coats.read(win,Trial.T2)=={"all":1},"F5 retained selection + finish")
    world.choose("L",P)
    world.finishes.choose(3)
    await picture("12-twins")
    await open_lab()
    a=world.rig.armor
    verify(not a.cfg.modules.has("MAG") and not a.cfg.modules.has("FEED"),"no internal ammunition for twin pods")
    both(true)
    advance(20)
    both(false)
    verify(c.guns.L.shots==1 and c.guns.R.shots==1 and a.pod_rounds=={"L":7,"R":7},"twin fire")
    for i in 7:
        c.clock+=5.1
        advance(2)
        fire_once(MOUSE_BUTTON_LEFT)
        advance(17)
    advance(13)
    verify(a.pod_rounds.L==0 and a.pod_rounds.R==7 and not a.can_fire("L") and a.can_fire("R"),"empty left drum")
    verify(is_zero_approx(c.guns.L.mount.t73.tube.position.x),"final recoil recovered")
    c.clock+=5.1
    fire_once(MOUSE_BUTTON_LEFT)
    verify(c.guns.L.shots==8,"no ninth shot")
    c.reset()
    verify(a.pod_rounds=={"L":8,"R":8} and c.pods.flights.is_empty(),"range reset")
    await return_bench()
    world.choose("R","ss11")
    await open_lab()
    both(true)
    advance(1)
    both(false)
    verify(c.pods.flights.size()==1 and c.field.guidance.flights.size()==1,"guided and ballistic coexist")
    advance(65)
    verify(c.guns.L.shots==1 and c.guns.R.shots==1 and c.field.guidance.flights.is_empty(),"mixed resolve")
    await return_bench()
    world.choose("R","")
    await open_lab()
    fire_once(MOUSE_BUTTON_LEFT)
    advance(20)
    verify(c.side=="L" and c.shots==1 and c.guns.size()==1 and world.rig.armor.pod_rounds.L==7,"single left")
    await return_bench()
    world.exchange()
    await open_lab()
    fire_once(MOUSE_BUTTON_LEFT)
    advance(20)
    verify(c.side=="R" and c.shots==1 and c.guns.size()==1 and world.rig.armor.pod_rounds.R==7,"single right")
    win.remove_meta(Trial.KEY)
    Session.free_bench(win)
    await scene("res://showcase/bay/console/instruments/workshop.tscn")
    verify(world.finishes!=null and world.nodes.has("cab"),"standard bench")
    await picture("13-standard")
    world.finishes.toggle()
    world.finishes.focus("R")
    world.finishes.choose(3)
    world.refresh()
    verify(Coats.read(win,Trial.M1)=={"all":2,"R":3},"ordinary assembly persists")
    await picture("14-standard")
    world.finishes.toggle()
    world.inspect_ui.toggle_analysis()
    var panel=world.inspect_ui.analysis
    var idx=panel.configs.find(Trial.POD)
    verify(idx>=0,"T73 available as threat on standard assembly")
    if idx>=0:
        panel.set_weapon(idx)
        verify(panel.sim.weapon.primary.shaped_charge and panel.controls.ammo.item_count==2 and is_equal_approx(panel.sim.power(),98.) and panel.sim.weapon.flight_speed==400.,"HEAT analysis")
        panel.set_ammo(1)
        verify(panel.sim.weapon.primary==Trial.HE and not panel.sim.proof and is_equal_approx(panel.sim.power(),27.) and panel.sim.weapon.flight_speed==290.,"HE analysis")
        panel.set_ammo(0)
        verify(panel.sim.weapon==Trial.POD and panel.sim.weapon.primary.shaped_charge and not panel.sim.weapon.primary.high_explosive,"restore default HEAT analysis")
        await picture("15-protection")
    finish()

func finish():
    print("T73 LIVE ",pass_count," passed ",failures," failed")
    get_tree().quit(0 if failures==0 else 1)
