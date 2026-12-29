extends Node
var count:=0
var fails:=0
var folder:=""
var w
var f
var b
var ui

func _ready():
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--shots="):folder=arg.trim_prefix("--shots=")
    run.call_deferred()

func check(ok:bool,label:String):
    count+=1
    if not ok:
        fails+=1
        print("FAIL ",label)

func snap(label:String):
    if folder.is_empty():return
    await get_tree().process_frame
    await RenderingServer.frame_post_draw
    var img=get_viewport().get_texture().get_image()
    print("SNAP ",label," ",img.get_size()," ",img.save_png(folder+"/"+label+".png"))

func fatal(i:int):
    var bot=f.walkers[i].node
    var xf:Transform3D=bot.frame.global_transform
    var src:=xf*Vector3(0,.88,-1.6)
    var dir:=xf.basis.z
    var h:Dictionary=f.ray(src,dir,4.)
    check(h.id==i,"individual trace")
    h.dir=dir
    h.source=-1
    h.start=src
    f.proof=true
    f.strike(h,w.cannon.cfg,dir)
    f.resolve()
    print("FATAL ",i," ",bot.armor.damage," ",f.sent.get("zone")," ",f.kills)
    check(f.walkers[i].wreck!=null and not bot.visible,"wreck transition")

func run():
    get_tree().change_scene_to_file("res://showcase/bay/bay.tscn")
    await get_tree().scene_changed
    var bay=get_tree().current_scene
    if "--read-check" in OS.get_cmdline_user_args():
        var ok:bool=bay.fit.restore(true) and bay.fit.resolve().armor.part_id=="original"
        print("REOPEN original profile ",ok)
        get_tree().quit(0 if ok else 1)
        return
    check(bay.hud.quote.text.contains("7007"),"reinforced quote")
    bay.hud.select_plate("original")
    check(bay.fit.resolve().armor.part_id=="original" and bay.hud.quote.text.contains("7089"),"original quote")
    check(bay.fit.save(true),"save")
    bay.hud.select_plate("reinforced")
    check(bay.fit.save(true),"replace original with reinforced")
    bay.hud.select_plate("original")
    check(bay.fit.restore(true) and bay.fit.resolve().armor.part_id=="reinforced","reload reinforced")
    bay.hud.select_plate("original")
    check(bay.fit.save(true),"replace reinforced with original")
    bay.hud.select_plate("reinforced")
    check(bay.fit.restore(true) and bay.fit.resolve().armor.part_id=="original","load original profile")
    bay.refresh()
    bay.inspect_ui.select_mode(1)
    check(bay.inspect_ui.fleet[0].armor.cfg.mm.front==45,"bay standard")
    bay.inspect_ui.select_mode(0)
    bay.launch_trial()
    await get_tree().scene_changed
    var first=get_tree().current_scene
    check(first.rig.armor.cfg.mm.rear==45 and first.cannon.field.walkers[0].node.armor.cfg.mm.side==45,"original carried")
    first.inspect_ui.change_site()
    await get_tree().scene_changed
    bay=get_tree().current_scene
    check(bay.fit.resolve().armor.part_id=="original","back to bay")
    bay.hud.select_plate("reinforced")
    bay.launch_trial()
    await get_tree().scene_changed
    w=get_tree().current_scene
    f=w.cannon.field
    b=f.sandbox
    ui=w.inspect_ui
    var a=w.rig.armor
    check(a.cfg.mm.side==40 and a.cfg.mm.rear==30 and a.cfg.mm.front==60,"front pack")
    for plate in a.cfg.plates:
        var mm:int=a.cfg.mm[plate.zone]
        var correct={"上斜板":45,"顶甲":20,"底甲":20,"后上折板":30,"后甲":30,"左前颊甲":60,"右前颊甲":60,"正面主甲":60}
        check(mm==correct.get(plate.name,40),str(plate.name))
    w._capture(false)
    await get_tree().process_frame
    var panel=w.sandbox_panel
    check(panel.visible,"visible panel")
    panel.slider.value=35
    check(b.distance==35,"slider")
    panel.slider.value=30
    panel.faces[0].pressed.emit()
    panel.modes[0].pressed.emit()
    panel.generate.pressed.emit()
    check(f.walkers.size()==2,"button spawns")
    if f.walkers.size()<2:
        print("BLOCK ",b.message)
        get_tree().quit(2)
        return
    var toward:Vector3=f.walkers[1].node.frame.global_position-w.cam.global_position
    check(f.ray(w.cam.global_position,toward.normalized(),toward.length()+1.).id==1,"visible past nearer bot")
    check(absf(Vector2(w.cam.global_position.x,w.cam.global_position.z).distance_to(Vector2(f.walkers[1].node.position.x,f.walkers[1].node.position.z))-30.)<.01,"camera distance")
    panel.listen()
    check(panel.radio.playing,"preview")
    await snap("panel")
    panel.modes[1].pressed.emit()
    panel.generate.pressed.emit()
    check(f.walkers.size()==3 and f.guards.size()==3,"adjacent moving spawn")
    panel.resume()
    if f.walkers.size()<3:get_tree().quit(2);return
    var mover=f.walkers[2].node
    var start:Vector3=mover.position
    w.cannon.field.zoom=false
    for i in 32:
        w._frame()
        w.cannon.tick(1./60.)
    check(mover.position.distance_to(start)>.2,"patrol moves")
    check(f.walkers[0].node.armor!=f.walkers[1].node.armor,"independent")
    await snap("multiple")
    ui.select_mode(2)
    fatal(0)
    var dead=f.walkers[0].wreck
    if dead==null:get_tree().quit(2);return
    check(f.outcome=="" and f.kills==1 and ui.fleet.size()==4,"no automatic end")
    check(ui.fleet[1].frame==dead.hull and ui.fleet[1].armor.last.has("segment_end"),"inspection follows wreck")
    check(dead.bodies.size()==7 and dead.joints.size()==6 and f.guards[0].mount.get_parent()==dead.hull,"joint chain and gun")
    check(dead.surfaces.any(func(s):return s[3]=="BELT"),"belt stays with weapon")
    check(f.walkers[1].node.armor.damage.is_empty(),"no shared damage")
    var initial:float=dead.hull.global_position.y
    ui.select_mode(0)
    var mark:float=w.cannon.clock
    await get_tree().create_timer(1.35).timeout
    await snap("fall")
    await get_tree().create_timer(4.25).timeout
    await snap("settled")
    var dropped:float=dead.hull.global_position.y
    print("LEAN ",dead.hull.global_basis.y," speed ",dead.hull.linear_velocity)
    print("FALL ",initial," -> ",dropped," elapsed ",w.cannon.clock-mark," seconds, pos ",dead.hull.global_position)
    check(is_instance_valid(dead) and dead.visible and dropped<initial-.55 and dropped>.05,"persistent, on ground")
    check(w.cannon.clock>mark+4. and f.outcome=="","active beyond legacy timeout")
    b.focus=0
    ui.toggle_inspect()
    await get_tree().process_frame
    check(ui.actor==1 and ui.inspecting and dead.held.size()==7,"pause fallen machine")
    await snap("wreck-inspect")
    ui.next_actor()
    check(ui.actor==2 and ui.fleet[2].armor.last.is_empty(),"switch to undamaged machine")
    ui.toggle_inspect()
    w._capture(true)
    await get_tree().process_frame
    var q:Vector3=dead.hull.to_global(Vector3(0,.62,0))
    var hit:Dictionary=f.ray(q+Vector3.UP*5.,Vector3.DOWN,10.)
    check(hit.get("debris",-1)==0,"physical wreck stops ray")
    if hit.has("debris"):
        f.strike(hit,w.cannon.cfg,Vector3.DOWN)
        check(f.kills==1,"no second kill")
    var serial:int=f.walkers[1].number
    b.clear(true)
    check(f.walkers.size()==2 and f.walkers[0].number==serial and f.guards[1].idx==1,"selective cleanup")
    await get_tree().process_frame
    a.damage.HUMAN=2
    f.resolve()
    check(a.inactive() and f.outcome=="","pilot inactive without forced restart")
    b.repair()
    check(a.can_move() and a.can_fire() and f.walkers.size()==2,"repair in place")
    b.clear(false)
    await get_tree().process_frame
    check(f.targets.is_empty() and f.guards.is_empty(),"empty field")
    ui.select_mode(2)
    ui.toggle_inspect()
    check(ui.actor==0 and ui.fleet.size()==1,"empty field inspection")
    ui.toggle_inspect()
    ui.select_mode(0)
    w._capture(true)
    b.facing=1
    check(b.spawn(2),"live spawn")
    if not f.walkers.is_empty():
        for i in 180:
            w._frame()
            w.cannon.tick(1./60.)
        print("AI ",f.guards[0].shots," shots, pilot ",a.reason())
        check(f.guards[0].shots>0,"generated guard shoots")
        b.focus=0
        b.toggle_live()
        check(f.walkers[0].behavior==0,"stop selected guard")
        b.toggle_live()
        check(f.walkers[0].behavior==2,"resume selected guard")
        fatal(0)
        check(f.outcome=="" and f.walkers[0].wreck!=null,"last target persists")
        check(b.spawn(0) and f.walkers[0].wreck!=null,"spawn beside wreck")
    w._warp(0)
    check(f.targets.size()==1 and f.walkers[0].wreck==null and f.guards.size()==1 and f.kills==0 and a.damage.is_empty(),"reset after clearing")
    ui.select_mode(2)
    var victim=f.walkers[0].node
    victim.armor.damage.GUN=6
    f.resolve()
    check(not f.walkers[0].wreck and victim.armor.can_move(),"gun loss is not fatal")
    victim.armor.reset()
    victim.armor.damage.L=6
    victim.armor.damage.R=6
    f.resolve()
    check(not f.walkers[0].wreck and victim.armor.can_fire(),"both hips disabled but armed")
    victim.armor.damage.GUN=6
    f.resolve()
    check(f.walkers[0].wreck!=null,"late double disable")
    w._capture(false)
    check(panel.visible and f.walkers[0].wreck.held.size()==7,"panel freezes physics")
    w._warp(0)
    check(victim.visible and victim.armor.can_fire() and f.guards[0].mount.get_parent()==victim.cabin,"restore gun after collapse")
    var saved_gaze=w.gaze
    w.gaze=PI*.5
    b.distance=100
    check(not b.spawn(0) and f.walkers.size()==1,"no spawn beyond site")
    w.gaze=saved_gaze
    b.distance=30
    for cycle in 3:
        b.clear(false)
        await get_tree().process_frame
        check(b.spawn(0) and ui.fleet.size()==2 and f.guards.size()==1,"repeat paused placement")
        check(b.current().node.armor.damage.is_empty(),"new armor on repeated placement")
    panel.resume()
    await get_tree().process_frame
    check(not panel.visible and not w.cannon.aim.is_empty(),"resume from panel")
    w._capture(false)
    w.queue_free()
    await get_tree().process_frame
    await get_tree().create_timer(.3).timeout
    print("SANDBOX checks=",count," failed=",fails)
    get_tree().quit(int(fails>0))
