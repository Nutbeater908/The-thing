extends "arena_checks.gd"
## Isolated, deterministic observations run against the actual player, AI,
## deployed weapons and game input handlers. No profile is read or written.
var pilot
var enemy
var start:=Vector3(100.,0.,54.)
var east:=0.
var dt:=1./120.

func key(code:Key,pressed:=true):
    var event:=InputEventKey.new()
    event.keycode=code
    event.pressed=pressed
    w._input(event)

func wheel(button:MouseButton):
    var event:=InputEventMouseButton.new()
    event.button_index=button
    event.pressed=true
    w._input(event)

func drag(x:float):
    var event:=InputEventMouseMotion.new()
    event.screen_relative=Vector2(x,0)
    w._input(event)

func line_up(distance:float,base:float):
    pilot.node.reset(start,base)
    pilot.node.armor.reset()
    pilot.node.refresh_bounds()
    var dst:Vector3=start+Vector3(cos(east),0,sin(east))*distance
    enemy.node.reset(dst,PI+east)
    enemy.node.armor.reset()
    enemy.node.refresh_bounds()
    for g in c.guns.values():Ball.reset(g)
    c.pods.reset(pilot.gun)
    c.scope_power=0
    c.preferred_power=4
    w.view=0
    field.zoom=false
    w.look.reset()
    w.gaze=east
    w.pitch=0.
    var point:=dst+Vector3.UP*3.47
    for i in 7:
        w._frame()
        var v:Vector3=point-w.cam.position
        w.gaze=atan2(v.z,v.x)
        w.pitch=atan2(v.y,Vector2(v.x,v.z).length())
    for i in 105:drive()

func drive(input:=Vector2.ZERO):
    w.look.tick(w,dt,input)
    w.rig.refresh_bounds()
    w._frame()
    w._manual(pilot.gun,dt)
    c.overlay.queue_redraw()

func check_turn(deg:float,motion:=false):
    var rig=w.rig
    rig.reset(start,0.)
    var start_feet=rig.targets.duplicate()
    var aim:=deg_to_rad(deg)
    var lag:=-1.
    var settled:=-1.
    var worst:=0.
    var spin:=0.
    var radius:=0.
    var joint=rig.bearing.PIVOT
    var fastest:=0.
    var t:=0.
    for i in 420:
        t+=dt
        var before:float=rig.cabin_heading()
        rig.simulate(dt,Vector2.UP if motion else Vector2.ZERO,aim,aim)
        var gap:=absf(angle_difference(rig.cabin_heading(),aim))
        if lag<0. and absf(rig.heading)>.001:lag=t
        if settled<0. and gap<deg_to_rad(.1):settled=t
        if settled>=0.:worst=maxf(worst,rad_to_deg(gap))
        spin=maxf(spin,absf(rad_to_deg(angle_difference(before,rig.cabin_heading()))/dt))
        fastest=maxf(fastest,rig.drive.length())
        radius=maxf(radius,rig.cabin.to_global(joint).distance_to(rig.frame.to_global(joint)))
    var base:float=rad_to_deg(rig.heading)
    print("TURN degrees ",deg," motion ",motion," tracked ",settled," leg response ",lag," lower ",base," drift ",worst," peak ",spin," speed ",fastest)
    verify(settled>0. and settled<1.55 and worst<=.1,"stabilized independent yaw")
    verify(spin<165.1 and radius<.0001,"motor cap and centre")
    if motion:
        verify(lag>0. and lag<=2.*dt,"drive command turns the base immediately")
        verify(absf(angle_difference(aim,rig.heading))<deg_to_rad(.01),"moving base converges to sight line")
        verify(fastest>3.8,"preserve drive")
    elif absf(deg)<55.:
        verify(lag<0. and rig.targets==start_feet and rig.step_count==0,"small correction, no footstep")
    else:
        verify(lag>0. and lag<settled and absf(base)>5.,"delayed assist")
        verify(absf(angle_difference(aim,rig.heading))<deg_to_rad(18.),"lower settles")

func observe():
    var unit=w.rig
    unit.reset(start,deg_to_rad(177.))
    var travel:=0.
    for i in 85:
        var prev:float=unit.cabin_heading()
        unit.simulate(dt,Vector2.ZERO,deg_to_rad(-155.),0.)
        travel+=absf(angle_difference(prev,unit.cabin_heading()))
    verify(absf(rad_to_deg(travel)-28.)<.2 and unit.step_count==0,"short path across north")
    w.gaze=unit.cabin_heading()
    var base:float=unit.heading
    var gaze:float=w.gaze
    key(KEY_C)
    drag(550.)
    for i in 70:w.look.tick(w,dt,Vector2.ZERO)
    verify(absf(angle_difference(gaze,w.gaze))>1. and unit.heading==base and unit.cabin_heading()==gaze,"free look freezes both")
    key(KEY_C,false)
    for i in 72:w.look.tick(w,dt,Vector2.ZERO)
    verify(absf(angle_difference(w.gaze,gaze))<.0001 and unit.heading==base,"return to upper structure")
    unit.reset(start,0.)
    for side in ["L","R"]:unit.armor.damage[side]=unit.armor.cfg.modules[side].points
    for i in 180:unit.simulate(dt,Vector2.UP,1.9,1.9)
    verify(not unit.armor.can_move() and unit.heading==0. and absf(unit.cabin_heading()-1.9)<.001,"stationary after both leg losses, upper remains usable")
    unit.armor.damage.BUS=unit.armor.cfg.modules.BUS.points
    var old:float=unit.cabin_heading()
    for i in 60:unit.simulate(dt,Vector2.ZERO,0.,0.)
    verify(unit.cabin_heading()==old,"power cut stops traverse")
    unit.armor.reset()

func check_optic(distance:float,record:bool):
    var start_yaw:=east-deg_to_rad(38.)
    line_up(distance,start_yaw)
    var aim:Vector3=c.aim.point
    verify(c.aim.id==enemy.gun.idx,"before optics")
    if record:await picture("10-wide")
    key(KEY_SHIFT)
    for i in 54:drive()
    var err:float=(aim-w.cam.global_position).angle_to(-w.cam.global_basis.z)
    print("OPTIC ",distance," entry error deg ",rad_to_deg(err)," source ",w.rig.heading," cabin ",w.rig.cabin_heading()," fov ",w.cam.fov)
    verify(c.scope_power==4 and not w.cam.get_cull_mask_value(3) and w.view==0,"4x independent view")
    verify(err<.00035 and c.aim.id==enemy.gun.idx,"maintain target while entering")
    verify(w.cam.position.distance_to(w.rig.eyes)<.001,"sight at common lens")
    if record:await picture("11-optic4")
    var old:float=w.gaze
    wheel(MOUSE_BUTTON_WHEEL_UP)
    for i in 15:drive()
    verify(c.scope_power==8 and w.cam.fov<8. and w.cam.fov>7.8 and w.gaze==old,"8x fixed centre")
    verify(c.guns.R.impact.id==enemy.gun.idx and c.guns.L.impact.id==enemy.gun.idx,"both weapons converge")
    verify(c.guns.R.impact.get("arc",false) and not c.guns.L.impact.get("arc",false),"live arc and partner")
    if record:
        await picture("12-optic8")
        for i in 28:drive(Vector2.RIGHT)
        verify(w.rig.drive.length()>.5,"moving optics")
        await picture("13-traverse")
        for i in 80:drive()
    var original:float=w.gaze
    drag(16.)
    verify(absf(angle_difference(original,w.gaze)-.0054)<.00001,"scaled mouse")
    drag(-16.)
    wheel(MOUSE_BUTTON_WHEEL_DOWN)
    verify(c.scope_power==4,"4x again")
    key(KEY_F1)
    verify(c.scope_power==8 and not field.zoom,"independent F1 zoom")
    key(KEY_F1)
    var locked:Vector3=c.aim.point
    key(KEY_SHIFT)
    drive()
    verify(w.view==0 and c.scope_power==0 and absf(w.cam.fov-58.)<.01,"return third person")
    var miss:float=(locked-w.cam.position).angle_to(-w.cam.global_basis.z)
    verify(miss<.00025,"preserve third person aim")
    key(KEY_TAB)
    drive()
    key(KEY_SHIFT)
    drag(8.)
    var hand:float=w.gaze
    for i in 6:drive()
    verify(c.prism_settle==0. and absf(angle_difference(w.gaze,hand))<.000001,"gunner overrides parallax correction immediately")
    drag(-8.)
    for i in 6:drive()
    verify(w.view==1 and c.scope_power==4 and not c.overlay.in_cab(),"scope hides cockpit")
    if record:await picture("14-prism-optic")
    key(KEY_SHIFT)
    drive()
    verify(w.view==1 and c.scope_power==0 and w.cam.fov==68.,"return first person")
    if record:await picture("15-prism")
    key(KEY_SHIFT)
    key(KEY_C)
    verify(w.look.free and not c.scope_power,"observation releases scope")
    key(KEY_C,false)
    for i in 46:drive()

func one_shot(distance:float):
    line_up(distance,east-deg_to_rad(40.))
    key(KEY_SHIFT)
    wheel(MOUSE_BUTTON_WHEEL_UP)
    for i in 60:drive()
    var g=c.guns.R
    var predicted:Vector3=g.impact.point
    g.cone=0.
    c.trigger(true,MOUSE_BUTTON_RIGHT)
    c.trigger(false,MOUSE_BUTTON_RIGHT)
    c.manual_fire(dt,pilot.gun.idx)
    verify(c.pods.flights.size()==1,"actual right shot")
    for i in 220:
        c.pods.tick(field,dt)
        if c.pods.flights.is_empty():break
    var hit=g.last_hit
    verify(hit.get("id",-1)==enemy.gun.idx,"live shot from rotating cabin")
    if hit.has("point"):
        var miss:=predicted.distance_to(hit.point)
        print("IMPACT ",distance," miss m ",miss)
        verify(miss<.055,"predicted impact")
    w._resolve()
    verify(c.overlay.replaying(),"scope replay")
    c.overlay.queue_redraw()
    await picture("16-replay")
    c.overlay.clear_hit()

func rig_shot():
    line_up(220.,east-deg_to_rad(46.))
    for g in c.guns.values():g.fx.clear_all()
    c.overlay.hide()
    var origin:Vector3=w.rig.position+Vector3.UP*2.26
    w.cam.position=origin+Vector3(6.5,1.55,9.6)
    w.cam.set_perspective(29.,.12,820.)
    w.cam.look_at(origin)
    await picture("17-ring")
    c.overlay.show()
    w._frame()

func run():
    if not "--audit" in args:
        get_tree().quit(2)
        return
    var win:=get_window()
    var kit=Trial.opening(win)
    if "--mix" in args:kit.leg_L=Trial.M1
    verify(Trial.arm(win,kit),"armed")
    await scene(Trial.ARENA)
    w=world
    field=w.field
    c=w.cannon
    verify(w.launch_formation(),"formation")
    pilot=w.units[0]
    enemy=field.walkers.filter(func(t):return t.team==1 and not t.node.has_method("t2_chassis"))[0]
    for d in [15.,-45.,90.,-90.,180.]:check_turn(d)
    check_turn(42.,true)
    check_turn(-9.,true)
    observe()
    if not w.is_blockout():
        start=Vector3(80.,0.,166.)
        east=-PI*.5
        await check_optic(50.,false)
        await one_shot(50.)
    else:
        for dist in [100.,200.,300.]:await check_optic(dist,dist==200.)
        await one_shot(250.)
        await rig_shot()
    w._menu(false)
    verify(not c.scope_power,"stow on transfer")
    w.command("drive",1,1)
    verify(w.current_id==1 and not w.rig.bearing,"M1 unchanged")
    key(KEY_SHIFT)
    for i in 12:drive()
    verify(c.scope_power>0 and w.rig.cabin_heading()==w.rig.heading and w.rig.armor_frame()==w.rig.frame,"M1 sight and fixed hull")
    await picture("18-m1-optic")
    get_tree().unload_current_scene()
    for i in 24:await get_tree().process_frame
    print("R4 GUNNERY ",pass_count," passed ",failures," failed")
    get_tree().quit(0 if failures==0 else 1)
