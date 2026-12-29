extends "paired_checks.gd"
# Playback uses the actual workshop, lab and deployed formation. Never writes a career.
func tap(button:int):
    c.trigger(true,button)
    c.trigger(false,button)

func inspect_hit(g):
    var h:Dictionary=g.last_hit
    var report:Dictionary=h.get("report",{})
    print("CONTACT ",h.get("id")," piece ",h.get("piece")," ",report.get("result")," ",report.get("path")," ",report.get("jet",{}).get("stop")," guided ",h.get("guided")," t ",h.get("flight_time"))
    return report

func run():
    var win=get_window()
    Session.free_bench(win)
    var ledger=Session.account(win)
    verify(ledger._path.is_empty() and ledger.ready(0),"mixed temporary account")
    await scene(Session.BAY)
    print("FIT ",world.active_fit())
    await picture("01-workshop")
    world.launch_trial()
    await get_tree().scene_changed
    world=get_tree().current_scene
    world.set_process(false)
    world.set_process_input(false)
    world.captured=true
    c=world.cannon
    var f=c.field
    var guide=f.guidance
    verify(c.guns.size()==2 and c.guns.R.cfg.is_missile() and c.guns.L.cfg.part_id=="b8b_r02","workshop -> range B8-B + SS.11")
    if failures:get_tree().quit(2);return
    var rack=c.guns.R
    var gun=c.guns.L
    advance(8)
    print("LINE ",world.rig.position," cam ",c.cam.global_position," target ",c.target_point," center ",f.walkers[0].node.frame.global_position," aim ",c.aim.id," bore ",rack.impact.id)
    verify(rack.mount.store_mask==3 and world.rig.armor.stores.R==3,"two loaded")
    verify(c.aim.id==0 and rack.impact.id==0,"initial sight")
    await picture("02-ready")
    c.trigger(true,MOUSE_BUTTON_RIGHT)
    advance(1)
    verify(rack.shots==1 and gun.shots==0 and guide.flights.size()==1 and f.hits==0 and rack.last_hit.is_empty(),"physical flight precedes impact")
    verify(rack.mount.store_mask==2 and world.rig.armor.stores.R==2,"top store released")
    advance(13)
    verify(guide.status(rack)=="制导","guidance and smoke in flight")
    await picture("03-flight")
    advance(52)
    var r:Dictionary=inspect_hit(rack)
    verify(f.hits==1 and r.has("jet") and rack.last_hit.get("guided",false) and r.jet.samples.size()>1,"actual HEAT trace and contact")
    verify(not r.get("events",[]).is_empty(),"interior damage")
    var echo=c.overlay.hit_replay
    verify(echo!=null and echo.visible,"replay in range")
    if echo and echo.visible:
        echo.set_process(false)
        echo._process(.575)
        verify(echo.cutaway and echo.shot.end==r.segment_end and not echo.projectile.visible,"jet replaces projectile")
        await picture("04-jet")
    advance(62)
    verify(rack.shots==1 and guide.flights.is_empty(),"holding does not spend second missile")
    c.trigger(false,MOUSE_BUTTON_RIGHT)
    tap(MOUSE_BUTTON_RIGHT)
    advance(1)
    verify(rack.shots==2 and rack.mount.store_mask==0 and not world.rig.armor.can_fire("R"),"empty on second tap")
    advance(125)
    tap(MOUSE_BUTTON_RIGHT)
    tap(MOUSE_BUTTON_LEFT)
    advance(1)
    verify(rack.shots==2 and gun.shots==1 and not gun.last_hit.weapon_cfg.is_missile(),"dry right / independent left")
    world._warp(0)
    advance(6)
    verify(rack.mount.store_mask==3 and guide.flights.is_empty() and not c.overlay.replaying(),"reset")
    tap(MOUSE_BUTTON_RIGHT)
    advance(5)
    var first:Vector3=guide.flights[0].dir
    world.gaze+=.065
    advance(10)
    verify(guide.flights.size()==1 and first.angle_to(guide.flights[0].dir)>.008 and first.angle_to(guide.flights[0].dir)<.064,"gradual sight steering")
    world.look.hold(world)
    advance(1)
    verify(guide.status(rack)=="失导","free look breaks link")
    world.look.release(world)
    advance(7)
    verify(guide.status(rack)=="失导","no automatic reacquisition")
    world._warp(0)
    verify(guide.flights.is_empty(),"reset removes missile in air")
    # A solid obstruction sweeps into the line of sight after departure.
    tap(MOUSE_BUTTON_RIGHT)
    advance(3)
    var wall:=MeshInstance3D.new()
    var box:=BoxMesh.new()
    box.size=Vector3(6.,9.,.18)
    var mesh:=SurfaceTool.new()
    mesh.append_from(box,0,Transform3D(Basis.IDENTITY,Vector3(80.,3.,145.)))
    wall.mesh=mesh.commit()
    world.add_child(wall)
    f.surface(wall)
    advance(32)
    verify(guide.flights.is_empty() and rack.last_hit.get("id",0)<0 and f.hits==0 and not c.overlay.replaying(),"wall interrupts at first surface")
    f.surfaces.pop_back()
    wall.free()
    for rate in [30,60,120]:
        world._warp(0)
        advance(3)
        tap(MOUSE_BUTTON_RIGHT)
        advance(rate,float(rate))
        var h:Dictionary=inspect_hit(rack)
        verify(h.has("jet") and h.jet.samples.size()>1 and f.hits==1,"contact at "+str(rate)+" FPS")
    win.set_meta("bay_state",{"weapon_l":{"part":"ss11"},"weapon_r":{"part":"ss11"}})
    await scene("res://showcase/mill/mill.tscn")
    world.captured=true
    c=world.cannon
    advance(3)
    tap(MOUSE_BUTTON_LEFT)
    advance(1)
    tap(MOUSE_BUTTON_RIGHT)
    advance(1)
    verify(c.guns.L.shots==1 and c.guns.R.shots==0 and c.field.guidance.status(c.guns.R)=="占用","one channel / opposite rack inhibited")
    c.switch_view(0)
    advance(60)
    verify(c.guns.L.last_hit.get("guided",false) and c.guns.L.last_hit.has("report"),"left store through camera switch")
    win.remove_meta("bay_state")
    await battle(ledger)
    print("SS11 CHECKS ",pass_count," passed, ",failures," failed")
    get_tree().quit(0 if failures==0 else 1)

func battle(ledger):
    Session.select_run(get_window(),ledger,false)
    await scene(Session.FIELD)
    c=world.cannon
    var plan=world.panel.plan
    plan.assign(0,plan.PILOT)
    plan.assign(1,plan.AUTO)
    plan.assign(2,plan.HOLD)
    await picture("05-deploy")
    verify(world.launch_formation(),"mixed deployment")
    if not world.started:return
    var g=world.units[0].gun
    verify(g.guns.size()==2 and g.guns.R.cfg.is_missile(),"battle loadout")
    var f=world.field
    for t in f.walkers:
        print("BATTLE ",t.uid," ",t.team," ",t.node.position)
    both(true)
    world.step_battle(.016)
    both(false)
    verify(g.shots==1 and g.guns.L.shots==1 and f.guidance.flights.size()==1,"simultaneous battle firing")
    await picture("06-battle")
    world._menu(true)
    world.step_battle(.1)
    verify(f.guidance.flights.size()==1,"paused flight")
    f.guidance.flights[0].manual=false
    world.command("resume")
    verify(f.guidance.flights[0].manual and f.guidance.flights[0].guided,"accept ongoing AI guidance on takeover")
    world._menu(true)
    world.command("take",1)
    world.step_battle(.01)
    verify(world.current_id==1 and f.guidance.status(g)=="失导","handover releases guidance")
    world._menu(false)
    world.command("take",0)
    verify(world.current_id==0 and g.mount.store_mask==2,"stores retained")
    # Bring a real opponent onto the open lane, keeping it stationary during
    # this shot only. Battle simulation, collisions and resolution run normally.
    for i in 130:world.step_battle(1./60.)
    var other=world.units[4]
    var spot:Vector3=world.rig.position+Vector3.FORWARD*32.
    other.node.reset(spot,PI*.5)
    other.node.refresh_bounds()
    other.gun.ready_at=999.
    world.gaze=-PI*.5
    c.switch_view(1)
    world.gaze=-PI*.5
    world.pitch=.010
    for i in 20:
        other.gun.axes=Vector2.ZERO
        other.gun.face=PI*.5
        world.step_battle(1./60.)
    print("BATTLE AIM ",c.aim.id," ",c.aim.point," ",other.node.frame.global_position," ",g.impact.id)
    tap(MOUSE_BUTTON_RIGHT)
    for i in 40:
        other.gun.axes=Vector2.ZERO
        other.gun.face=PI*.5
        world.step_battle(1./60.)
    var rep:Dictionary=inspect_hit(g)
    verify(g.shots==2 and rep.has("jet") and g.last_hit.get("guided",false),"live battle hit")
    verify(c.overlay.replaying() and c.overlay.hit_replay.shot.jet.samples.size()>1,"live battle echo")
    if c.overlay.replaying():
        c.overlay.hit_replay.set_process(false)
        c.overlay.hit_replay._process(.57)
        await picture("07-battle-jet")
