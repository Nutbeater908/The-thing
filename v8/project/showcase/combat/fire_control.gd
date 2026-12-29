extends Node3D
const Ball=preload("ballistics.gd")
const PodSight=preload("pod_sight.gd")
var pods=preload("pod_flight.gd").new()
const Catalog=preload("res://parts/catalog.tres")
const Profile=preload("res://parts/definitions/weapon_definition.gd")
const Mount=preload("mount.gd")
const GunUnit=preload("gun_unit.gd")
var guns:Dictionary={}
var side:="R"
var paired:=false
var socket:Transform3D
var right_held:=false
var right_tapped:=false
var build
var cfg:Profile
var shadows=preload("cockpit_shadows.gd").new()
var mount:Mount
var field=preload("range.gd").new()
const Effects=preload("effects.gd")
var fx:Effects
var classic:=false
var physical:=true
var optics:=CanvasLayer.new()
var overlay=preload("sight.gd").new()
var site
var cam:Camera3D
var rig
var look
var yard:=false
var rng:=RandomNumberGenerator.new()
var target_point:=Vector3.ZERO
var aim:Dictionary={}
var impact:Dictionary={}
var angle:=Vector2.ZERO
var kick:=Vector2.ZERO
var impulse:=Vector2.ZERO
var held:=false
var tapped:=false
var limited:=false
var blocked:=false
var obscured:=false
var clock:=0.
var due:=0.
var last:=-1.
var cone:=0.
var bloom:=0.
var shots:=0
var last_hit:Dictionary={}
var locked:=false

func setup(w,small:bool):
    site=w
    yard=small
    rig=w.rig
    cam=w.cam
    look=w.look_control if small else w.look
    w.add_child(self)
    var win=w.get_window()
    var pack:bool=win.get_meta("front_pack",true)
    build=Catalog.resolve(win.get_meta("bay_state"),pack) if win.has_meta("bay_state") else Catalog.machine(Catalog.player_default,pack)
    if not win.has_meta("bay_state") and ("--r04" in OS.get_cmdline_user_args() or "--ss11" in OS.get_cmdline_user_args()):
        build=Catalog.drill_pair(pack)
    var trial=preload("res://showcase/t2/trial.gd")
    if not yard and trial.equipped(win):build=trial.build(win)
    rig.cfg=build.leg.mobility.duplicate()
    add_child(field)
    field.setup(w,small)
    GunUnit.install(self,w.weather if small else 1,false)
    preload("../livery/wardrobe.gd").apply_pilot(self)
    if field.duel:
        for g in guns.values():field.add_weapon(g.mount,field.pilot_parts)
    shadows.setup(rig)
    if not fx:
        fx=Effects.new()
        add_child(fx)
        fx.setup(null,null)
    setup_display()
    reset()

func setup_display():
    physical=bool(get_window().get_meta("jy04_enabled",not "--stock" in OS.get_cmdline_user_args()))
    classic=bool(get_window().get_meta("classic_instruments",false))
    optics.layer=7
    optics.visible=false
    add_child(optics)
    var copy:=BackBufferCopy.new()
    copy.copy_mode=BackBufferCopy.COPY_MODE_VIEWPORT
    optics.add_child(copy)
    var screen:=ColorRect.new()
    screen.mouse_filter=Control.MOUSE_FILTER_IGNORE
    var tube:=ShaderMaterial.new()
    tube.shader=preload("display.gdshader")
    screen.material=tube
    optics.add_child(screen)
    screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var layer:=CanvasLayer.new()
    layer.layer=8
    add_child(layer)
    overlay.control=self
    layer.add_child(overlay)
    overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func toggle_instruments():
    if site.view==1:
        physical=not physical
        get_window().set_meta("jy04_enabled",physical)
        return
    classic=not classic
    get_window().set_meta("classic_instruments",classic)

func reset():
    scope_power=0
    prism_settle=0.
    cancel()
    clock=0.
    overlay.clear_hit()
    if guns.is_empty():Ball.reset(self)
    for g in guns.values():
        g.clock=0.
        Ball.reset(g)
        if g.cfg.is_missile():g.mount.set_stores(3)
        g.last_hit={}
        g.fx.clear_all()
    last_hit={}
    field.reset()
    pods.reset(self)
    tick(0.,true)

func enabled()->bool:
    if not site.captured:return false
    if yard:return site.running and not site.defocused
    return not site.full_map and site.view!=2

func cancel():
    if field.is_inside_tree():field.pause_wrecks(true)
    release_triggers()

func release_triggers():
    tapped=false
    held=false
    right_held=false
    right_tapped=false

func trigger(pressed:bool,button:int=MOUSE_BUTTON_LEFT):
    var accept:bool=cfg!=null and pressed and enabled() and field.outcome==""
    if button==MOUSE_BUTTON_RIGHT:
        right_held=accept and guns.size()==2
        if right_held:right_tapped=true
    elif button==MOUSE_BUTTON_LEFT:
        held=accept
        if held:tapped=true

# The optical channel has its own zoom. Preserve the underlying view on exit.
var scope_power:=0
var preferred_power:=4
var prism_settle:=0.
var prism_offset:=Vector3.ZERO

# The observation prism moves sideways as the ring catches up. Compensate
# only that brief parallax. There's no actor reference or target tracking.
func settle_scope():
    if prism_settle<=0.:return
    var d:Vector3=prism_offset-(rig.eyes-rig.position)
    site.gaze=atan2(d.z,d.x)
    site.pitch=clampf(atan2(d.y,Vector2(d.x,d.z).length()),-.96,.69)

func scope_fov()->float:
    return rad_to_deg(2.*atan(tan(deg_to_rad(58.)*.5)/float(maxi(1,scope_power))))

func sight_motion(pixels:Vector2)->Vector2:
    if not pixels.is_zero_approx():prism_settle=0.
    return pixels/float(scope_power) if scope_power>0 else pixels

func set_scope(power:int):
    if scope_power==power:return
    var crossing:bool=(scope_power==0)!=(power==0)
    scope_power=power
    if power>0:preferred_power=power
    if crossing:prism_settle=0.
    if crossing and not look.free and not look.returning and not aim.is_empty():
        _hold_point(aim.point)
        if power and rig.bearing and aim.hit and aim.point.distance_to(rig.position)>=5.:
            prism_offset=aim.point-rig.position
            prism_settle=.33
    site._frame()
    overlay.queue_redraw()

func sight_input(event:InputEvent)->bool:
    if not enabled() or yard or field.outcome!="":return false
    if event is InputEventKey and event.pressed and not event.echo:
        if event.keycode==KEY_SHIFT and not event.alt_pressed and not event.ctrl_pressed:
            if not look.free and not look.returning:set_scope(preferred_power if scope_power==0 else 0)
            return true
        if not scope_power:return false
        match event.keycode:
            KEY_F1:
                set_scope(8 if scope_power==4 else 4)
                return true
            KEY_C,KEY_TAB,KEY_O,KEY_M,KEY_R,KEY_HOME:
                set_scope(0)
                return event.keycode==KEY_TAB
    if scope_power and event is InputEventMouseButton and event.pressed:
        if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
            set_scope(8 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 4)
            return true
    return false

var prism_active:=false

func sync_visuals(proxy):
    var pieces:Array=[]
    var layer:=5 if scope_power==0 and site.view==1 and absf(angle_difference(rig.cabin_heading(),site.gaze))<.54 else 4
    var upper:bool=scope_power==0 and site.view==1 and rig.has_method("t2_chassis")
    if prism_active!=upper:
        prism_active=upper
        for g in guns.values():
            if not g.cfg.is_missile():g.mount.alloy.set_shader_parameter("upper_prism",upper)
    for g in guns.values():
        pieces.append_array(g.mount.cockpit_pieces(layer))
    proxy.sync(cam,pieces)


# Reproject the selected point on a view change. Do not turn the rig in free look.
func switch_view(mode:int):
    var previous:int=site.view
    site.view=mode
    if mode==previous or previous==2 or look.free or look.returning or aim.is_empty():return
    _hold_point(aim.point)

func _hold_point(dst:Vector3):
    if (dst-rig.position).length()<5.:return
    for i in 4:
        if yard:site._camera()
        else:site._frame()
        var diff:=dst-cam.global_position
        var flat:=Vector2(diff.x,diff.z).length()
        var dir:=-cam.global_basis.z
        var dx:=angle_difference(atan2(dir.z,dir.x),atan2(diff.z,diff.x))
        site.gaze=wrapf(site.gaze+dx,-PI,PI)
        site.pitch=clampf(site.pitch+atan2(diff.y,flat)-asin(clampf(dir.y,-1.,1.)),-.96,.69)

func limit(v:Vector2)->Vector2:return Ball.limit(cfg,v,side)
func spread()->float:return Ball.spread(self) if cfg else 0.

func track(dt:float,snap:bool,gun=null,shooter:=-1):
    if prism_settle>0.:prism_settle=maxf(0.,prism_settle-dt)
    if gun==null:gun=self
    field.guidance.sync_stores(self)
    var distance:=Ball.trace_length(gun)
    for g in guns.values():distance=maxf(distance,Ball.trace_length(g))
    aim=field.ray(cam.global_position,-cam.global_basis.z,distance,shooter)
    if field.sandbox:
        var index:int=aim.get("debris",aim.id)
        if index>=0:field.sandbox.focus=index
    if guns.is_empty():
        impact=aim
        return
    var following:bool=not look.free and not look.returning
    if following:target_point=aim.point
    var calibrated:bool=scope_power>0 or (site!=null and site.has_method("is_blockout") and site.is_blockout())
    for g in guns.values():
        g.clock=gun.clock
        if g.cfg.is_pod():pods.track(g,dt)
        Ball.recover(g,dt)
        var arc:bool=calibrated and g.cfg.is_pod()
        if following:
            # Only this station receives elevation. The other gun and any
            # guided round continue to use the original, unmodified sight.
            var sight:=PodSight.elevated(g,target_point) if arc and aim.hit else target_point
            Ball.slew(g,g.mount.desired(sight),dt,snap)
        var plug:=Ball.pose(g,shooter)
        if arc:
            PodSight.project(g,shooter,plug,aim,target_point,following)
            continue
        var d:Vector3=g.mount.line()
        var ref:Vector3=g.mount.muzzle()
        g.impact=plug if g.blocked else field.ray(ref,d,Ball.trace_length(g),shooter)
        var depth:=maxf(0.,(target_point-ref).dot(d))
        var miss:=target_point.distance_to(ref+d*depth)
        g.obscured=not g.blocked and g.impact.hit and g.impact.distance+1.<depth and miss<1.2
        g.locked=not g.blocked and not g.obscured and not g.limited and miss<maxf(.08,depth*.003)
    # Compatibility for the existing scope, camera re-projection and diagnostics.
    impact=gun.impact
    blocked=gun.blocked
    limited=gun.limited
    obscured=gun.obscured
    locked=gun.locked

func manual_fire(dt:float,shooter:int=-1):
    # Sample both triggers before either hit is resolved, including a tap
    # pressed and released within the same frame. No backlog after obstruction.
    var rounds:Array=[]
    for g in guns.values():
        var alt:bool=guns.size()==2 and g.side=="R"
        var down:bool=right_held if alt else held
        var tap:bool=right_tapped if alt else tapped
        if g.cfg.is_pod():
            if tap:pods.launch(g,shooter)
            continue
        if g.cfg.is_missile():
            if tap:field.guidance.launch(g,shooter,true)
            continue
        if (down or tap) and not g.blocked and g.clock+1e-7>=g.due and (not field.duel or rig.armor.can_fire(g.side)):
            var h:=_round(g,shooter)
            rounds.append(h)
            var interval:float=60./g.cfg.rpm
            g.due=(maxf(g.due,g.clock-dt) if down and not tap else g.clock)+interval
            if g.due<=g.clock:g.due=g.clock+interval
    tapped=false
    right_tapped=false
    for h in rounds:
        if shooter>=0:field.incoming.append(h)
        else:_strike(h)

func _round(g,shooter:int)->Dictionary:
    var h:=Ball.fire(g,shooter)
    if field.duel:rig.armor.discharge(g.side)
    g.last_hit=h
    if shooter>=0:last_hit=h
    g.fx.round_out(h)
    return h

func _strike(h:Dictionary):
    field.strike(h,h.weapon_cfg,h.dir)
    if field.duel:
        for bot in field.guards:
            if bot.rig.visible and field.walkers[bot.idx].behavior==2:bot.hear(h.start)

func tick(delta:float,snap:=false):
    sync_visuals(shadows)
    var active:=enabled()
    field.pause_wrecks(not active)
    var dt:=minf(delta,.25) if active else 0.
    overlay.visible=site.interface.visible if yard else not site.hidden and site.view!=2 and not site.full_map
    optics.visible=not scope_power and classic and not physical and overlay.visible and site.view==1
    overlay.queue_redraw()
    if not active:
        cancel()
        if not snap:return
    field.tick(dt)
    if field.outcome!="":
        release_triggers()
        var after:float=clock-field.ended_at
        if after<1.:
            for g in guns.values():g.fx.fade_out(after)
            for op in field.guards:op.fx.fade_out(after)
    else:
        track(dt,snap)
        manual_fire(dt)
        field.guidance.tick(field,dt)
        pods.tick(field,dt)
        field.resolve()
    for g in guns.values():g.fx.tick(dt)
    clock+=dt

func fire():
    if not cfg or blocked:return
    if field.duel and (not rig.armor.can_fire(side) or field.outcome!=""):return
    if cfg.is_pod():
        pods.launch(self,-1)
        return
    if cfg.is_missile():
        field.guidance.launch(self,-1,true)
        return
    _strike(_round(self,-1))
