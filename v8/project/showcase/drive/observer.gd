extends RefCounted
## Sample once after both feet have been solved. The driver owns all timing.
var stage
var rig
var cfg
var serial:int
var count:=0
var foot:=-1
var load_level:=0.
var movement:=0.
var joint_side:=0.
var engine:=0.
var mains:=false
var powered:=false
var last_stroke:=Vector2.ZERO
var last_speed:=0.
var brake_lock:=0.
var settling:=0.
var weight:=0.
var side:=0
var distance:=INF
var sampled:=false
var silent_time:=0.
var occluded:=false
var active:=false

func _init(host,body,index:int):
    stage=host
    cfg=host.cfg
    rig=body
    serial=index
    rig.visibility_changed.connect(_visibility)

func reset():
    stage.clear_unit(self)
    count=rig.step_count
    foot=rig.moving
    last_stroke=Vector2(rig.strokes[0],rig.strokes[1])
    last_speed=0.
    joint_side=0.
    silent_time=0.
    load_level=0.
    movement=0.
    brake_lock=0.
    settling=0.
    active=rig.is_visible_in_tree()
    mains=not rig.armor or rig.armor.main_power()
    powered=not rig.armor or rig.armor.powered()
    engine=1. if mains else 0.

func _visibility():
    if not rig.is_inside_tree() or not rig.site.is_inside_tree():return
    if rig.is_visible_in_tree():
        reset()
    elif active:
        active=false
        stage.clear_unit(self)
        if mains and rig.armor and rig.armor.inactive():
            stage.emit_sound(self,cfg.engine_cut,rig.anchor,.85)
        mains=false

func sole(i:int)->Transform3D:
    var pad:Node3D=rig.members["R_Foot" if i==0 else "L_Foot"]
    var point:=pad.to_global(Vector3(.234,-rig.ankle_height(i),0.))
    point.y=rig.site.level(point)
    return Transform3D(pad.global_basis,point)

func healthy(i:int)->bool:
    return not rig.armor or not rig.armor.broken("R" if i==0 else "L")

func power_state(dt:float):
    var main:bool=not rig.armor or rig.armor.main_power()
    powered=not rig.armor or rig.armor.powered()
    if mains and not main:stage.emit_sound(self,cfg.engine_cut,rig.anchor,1.)
    mains=main
    engine=move_toward(engine,float(mains),dt/.05)


# Stationary targets in the range can lose an engine without taking a gait tick.
func idle_tick(dt:float):
    silent_time=0. if sampled else silent_time+dt
    # At high display rates some frames legitimately have no 120 Hz tick.
    if active and silent_time>.025:
        power_state(dt)
        movement=lerpf(movement,0.,1.-exp(-dt/cfg.servo_s))
        load_level=lerpf(load_level,0.,1.-exp(-dt*2.3/cfg.fall_s))
    sampled=false

func sample(dt:float,accel:Vector3,braking:float):
    if not active:return
    sampled=true
    power_state(dt)
    var speed:float=rig.drive.length()
    var pace:=clampf(speed/rig.cfg.forward,0.,1.)
    var turn:=clampf(absf(rig.turn_rate)/deg_to_rad(rig.cfg.yaw_speed_deg),0.,1.)
    var thrust:=clampf(accel.dot(rig.drive.normalized())/rig.cfg.acceleration,0.,1.)
    var target:=minf(1.,maxf(pace+.46*thrust,turn*cfg.pivot_load)+.13*braking)
    var response:float=cfg.rise_s if target>load_level else cfg.fall_s
    load_level=lerpf(load_level,target,1.-exp(-dt*2.3/response))

    var stroke:=Vector2(rig.strokes[0],rig.strokes[1])
    var travel:=((stroke-last_stroke)/dt).abs()
    last_stroke=stroke
    var joint:=0.
    var sides:=Vector2.ZERO
    if powered:
        for i in 2:
            if healthy(i):
                var swing:float=sin(PI*rig.swing)*rig.step_scale if rig.moving==i else 0.
                sides[i]=minf(1.,.5*travel[i]+.58*swing+.29*pace+.65*turn)
                joint=maxf(joint,sides[i])
    var bias:=(sides.x-sides.y)/maxf(.02,sides.x+sides.y)
    joint_side=lerpf(joint_side,bias,1.-exp(-dt*TAU*28.))
    movement=lerpf(movement,joint,1.-exp(-dt/cfg.servo_s))
    brake_lock=maxf(0.,brake_lock-dt)
    if powered and brake_lock<=0. and last_speed>2.55 and braking>.78 and speed<last_speed:
        stage.emit_sound(self,cfg.brake,rig.anchor,.52+.34*pace)
        brake_lock=.55
    last_speed=speed

    if settling>0.:
        settling-=dt
        if settling<=0.:stage.emit_sound(self,cfg.settle,rig.anchor,.65*weight,side)
    if foot!=rig.moving and rig.moving>=0 and powered and healthy(rig.moving):
        var clips:Array=cfg.release
        if not clips.is_empty():
            stage.emit_sound(self,clips[(count+serial)%clips.size()],sole(rig.moving).origin,
                .48+.42*rig.step_scale,rig.moving)
    foot=rig.moving
    if count==rig.step_count:return
    count=rig.step_count
    side=1-rig.next_foot
    var pad:=sole(side)
    weight=clampf(.13+.39*rig.last_power+.4*pace+.15*turn+.21*braking,.15,1.)
    if not healthy(side):weight*=.54
    if not cfg.plant.is_empty():
        var clip:AudioStream=cfg.plant[(count+serial)%cfg.plant.size()]
        stage.emit_sound(self,clip,pad.origin,(.28+.72*weight)*cfg.plant_gain,side)
    stage.touch(self,pad,weight,side)
    settling=cfg.settle_delay if weight>.23 else 0.
