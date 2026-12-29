extends Node
const Ball=preload("ballistics.gd")
const GunUnit=preload("gun_unit.gd")
var guns:Dictionary={}
var side:="R"
var paired:=false
var obscured:=false
var locked:=false
var impact:Dictionary={}
var last_hit:Dictionary={}
var field
var rig
var build
var cfg
var rules
var idx:=0
var mount
var fx=preload("effects.gd").new()
var socket:Transform3D
var rng:=RandomNumberGenerator.new()
var angle:=Vector2.ZERO
var kick:=Vector2.ZERO
var impulse:=Vector2.ZERO
var cone:=0.
var bloom:=0.
var last:=-10.
var due:=0.
var clock:=0.
var shots:=0
var blocked:=false
var limited:=false
var face:=0.
var axes:=Vector2.ZERO
var confirmed:=false
var seeing:=false
var contact:=-1.
var remembered:=-10.
var ready_at:=INF
var sampled:=-10.
var reported:=Vector3.ZERO
var predicted:=Vector3.ZERO
var trail:Array=[]
var noise_until:=-1.
var bearing:=0.
var fired:=0
var alerted:=false
var phase:="巡逻"
var custom_route:=false
var standby:=0.
var first_seen:=-1.
var shots_at:Array[float]=[]

func setup(f,body,i:int,loadout=null):
    field=f
    idx=i
    rig=body
    rules=f.rules
    var catalog=preload("res://parts/catalog.tres")
    build=loadout if loadout else catalog.machine(catalog.guard_default,f.world.rig.armor.reinforced)
    rig.cfg=build.leg.mobility.duplicate()
    rig.operator=self
    GunUnit.install(self,1,true)

func restore():
    for g in guns.values():
        if g.mount.get_parent()!=rig.cabin:
            g.mount.reparent(rig.cabin,false)
            g.mount.transform=g.socket
        g.fx.clear_all()

func restart():
    for g in guns.values():
        g.clock=0.
        g.fired=0
        Ball.reset(g)
        g.mount.pose(0.,0.,1.)
    face=deg_to_rad(55. if idx==0 else 125.)
    rig.reset(rig.path_points[0],face)
    rig.waypoint=1
    rig.carry=0.
    rig.sample_dt=0.
    rig.previous_pose.clear()
    rig.show()
    rig.refresh_bounds()
    fired=0
    axes=Vector2.ZERO
    phase="巡逻"
    seeing=false
    confirmed=false
    alerted=false
    contact=-1.
    first_seen=-1.
    remembered=-10.
    sampled=-10.
    ready_at=INF
    trail.clear()
    shots_at.clear()
    noise_until=-1.
    reported=Vector3.ZERO
    predicted=Vector3.ZERO

func hear(origin:Vector3):
    var delta:Vector3=origin-rig.global_position
    if delta.length()>rules.hearing:return
    alerted=true
    if seeing:return
    # Hearing supplies a bearing, never a firing solution.
    bearing=snappedf(atan2(delta.z,delta.x),deg_to_rad(15.))
    noise_until=clock+rules.memory

func clear_sight(point:Vector3)->bool:
    var v:Vector3=point-rig.eyes
    if v.length()>cfg.maximum_range:return false
    if absf(angle_difference(rig.cabin_heading(),atan2(v.z,v.x)))>deg_to_rad(rules.vision_deg*.5):return false
    if field.scenery(rig.eyes,v.normalized(),v.length()).hit:return false
    var ray:Dictionary=field.ray(rig.eyes,v.normalized(),v.length(),idx)
    return not ray.hit or ray.id==field.PLAYER

func interrupt_station(g):
    if g.fired>0:g.due=maxf(g.due,g.last+rules.rest)
    g.fired=0

func interrupt():
    for g in guns.values():interrupt_station(g)

func observe(dt:float):
    var pilot=field.world.rig
    var target:Vector3=pilot.frame.global_position+Vector3.UP*.23
    # After the opening burst, cycle visible external assemblies. Keep normal tracking and cover tests.
    if not field.proof and shots>=rules.burst_size and not rig.armor.broken("OPT"):
        var group:=floori(float(shots)/rules.burst_size)%4
        if group==1:
            for g in field.world.cannon.guns.values():
                if pilot.armor.can_fire(g.side):
                    target=g.mount.breech()
                    break
        elif group>1:target=pilot.members["R_Mount" if group==2 else "L_Mount"].global_position
    var visible_now:=clear_sight(target)
    if not visible_now:
        if seeing:
            interrupt()
            trail.clear()
            contact=-1.
            ready_at=INF
        seeing=false
        if clock-remembered>=rules.memory:
            confirmed=false
            reported=Vector3.ZERO
            predicted=Vector3.ZERO
        return
    if not seeing:
        contact=clock
        if first_seen<0.:first_seen=clock
        ready_at=clock+(rules.reacquire if confirmed and clock-remembered<rules.memory else rules.notice)
        sampled=clock-rules.observe_interval
        reported=target
        predicted=target
    seeing=true
    alerted=true
    remembered=clock
    if clock+1e-7>=ready_at:confirmed=true
    if clock+1e-7>=sampled+rules.observe_interval:
        trail.append([clock,target])
        if trail.size()>12:trail.pop_front()
        sampled=maxf(sampled+rules.observe_interval,clock-rules.observe_interval+.00001)
    # Estimate target velocity only from delayed, unobscured samples.
    for i in range(trail.size()-1,-1,-1):
        var age:float=clock-trail[i][0]
        if age+1e-7<rules.track_delay:continue
        reported=trail[i][1]
        var estimate:=reported
        if rig.armor.broken("OPT"):
            predicted=reported
            break
        if i>0:
            var v:Vector3=(reported-trail[i-1][1])/maxf(.001,trail[i][0]-trail[i-1][0])
            estimate+=v.limit_length(6.)*minf(age,rules.extrapolate)
        # Smooth the sampled aim reference; the physical mounting still has its own limits.
        predicted=predicted.lerp(estimate,1.-exp(-dt/maxf(.001,rules.aim_filter)))
        break

func order():
    var watching:bool=seeing or clock-remembered<rules.memory
    if watching:
        var d:Vector3=predicted-rig.global_position
        face=atan2(d.z,d.x)
    elif clock<noise_until:face=bearing
    else:face=standby if custom_route else deg_to_rad(55. if idx==0 else 125.)
    axes=Vector2.ZERO
    if not custom_route and idx>0 and not alerted:return
    var path=rig.path_points
    var delta:Vector3=path[rig.waypoint]-rig.position
    if delta.length()<.46:
        rig.waypoint=(rig.waypoint+1)%path.size()
        delta=path[rig.waypoint]-rig.position
    # Pace along the edges of cover. Keep the legs in the driver's normal gait limits.
    var v:=minf(rules.combat_speed if watching else rules.patrol_speed,sqrt(2.*rig.cfg.brake*delta.length())*.76)
    var fore:Vector3=rig.ahead(face)
    var along:=delta.normalized().dot(fore)
    var side:=delta.normalized().dot(Vector3(-fore.z,0.,fore.x))
    axes=Vector2(side*v/rig.cfg.strafe,-along*v/(rig.cfg.forward if along>=0. else rig.cfg.reverse)).limit_length()

func think(now:float,dt:float):
    clock=now
    observe(dt)
    order()
    Ball.recover(self,dt)
    var need:=Vector2.ZERO
    if seeing or clock-remembered<rules.memory:need=mount.desired(predicted)
    Ball.slew(self,need,dt)
    Ball.pose(self,idx)
    phase="巡视" if idx==0 or alerted else "警戒"
    if not rig.armor.can_fire():
        phase=rig.armor.reason()
        interrupt()
        return
    if not seeing:
        if clock-remembered<rules.memory or clock<noise_until:phase="搜索"
        return
    phase="确认"
    if clock+1e-7<ready_at:return
    phase="转炮"
    if limited or blocked or need.distance_to(angle)>rules.aim_error_deg:
        if fired>0 and clock+1e-7>=due:interrupt()
        return
    phase="点射" if fired else "瞄准"
    if clock+1e-7<due:
        if not fired:phase="换位"
        return
    # Do not deliberately shoot through hard cover, another fighter or a wreck.
    var muzzle:Vector3=mount.muzzle()
    var aimed:Vector3=predicted-muzzle
    var path:Dictionary=field.ray(muzzle,aimed.normalized(),aimed.length(),idx)
    if path.hit and path.id!=field.PLAYER:
        phase="遮挡"
        interrupt()
        return
    # Preserve the ideal point in the burst across render-frame quantisation.
    # If tracking delayed the shot, rebase rather than accumulating missed shots.
    var deadline:=maxf(ready_at,due)
    var scheduled:=deadline if clock-deadline<dt+.000001 else clock
    if cfg.is_missile():
        field.guidance.launch(self,idx,false)
        return
    var h:=Ball.fire(self,idx)
    rig.armor.discharge(side)
    if shots_at.size()>=256:shots_at.pop_front()
    shots_at.append(clock)
    field.incoming.append(h)
    fx.round_out(h)
    fired+=1
    if fired>=rules.burst_size:
        fired=0
        due=scheduled+rules.rest
    else:due=scheduled+60./cfg.rpm

# Keep the whole side mount with the frame at its last yaw and elevation.
func fall(wreck):
    for g in guns.values():
        if g.mount.missile_mode:
            g.mount.set_stores(rig.armor.stores.get(g.side,0))
            g.mount.reparent(wreck.hull,true)
            g.mount.attach_wreck_shapes(wreck.hull)
            continue
        var tip:Vector3=g.mount.muzzle()
        var start:Vector3=g.mount.breech()
        g.mount.reparent(wreck.hull,true)
        var block:=CollisionShape3D.new()
        var shape:=BoxShape3D.new()
        shape.size=Vector3(start.distance_to(tip),.29,.29)
        block.shape=shape
        wreck.hull.add_child(block)
        var basis:Basis=g.mount.carriage.global_basis.orthonormalized()
        if basis.determinant()<0.:basis.z=-basis.z
        block.global_transform=Transform3D(basis,(start+tip)*.5)
    for part in rig.surfaces:
        if part.size()>3 and preload("piece_trace.gd").weapon_part(part[3]) and part[0].visible:wreck.surfaces.append(part)
    wreck.refresh()
    phase="离线"
