extends "../combat/guard.gd"

# A pilot can change hands during a fight. The chassis, damage and gun stay put.
# Grant both teams an opening approach. This uses match time so taking over
# an already deployed chassis never grants a second ceasefire.
const OPENING:=6.
var pods=preload("../combat/pod_flight.gd").new()
var target_idx:=-1
var flank:=0
var station_id:=0
var path:=PackedVector3Array()
var cursor:=0
var plan_at:=0.
var last_sample:=Vector3.ZERO
var progress_at:=0.
var relocate_at:=0.
var moving_until:=0.
var observe_at:=0.
var obstruction:=0.
var local_offset:=0.

func resume_ai():
    axes=Vector2.ZERO
    face=rig.cabin_heading()
    target_idx=-1
    confirmed=false
    seeing=false
    ready_at=INF
    remembered=-10.
    noise_until=-1.
    for gun in guns.values():gun.fired=0
    trail.clear()
    path.clear()
    cursor=0
    local_offset=_offset()
    flank=-1 if rig.position.x<field.world.objective.x else 1
    station_id=0
    for i in field.walkers.size():
        if i==idx or field.walkers[i].disabled:continue
        if field.walkers[i].team==field.walkers[idx].team and field.guards[i].flank==flank:
            station_id+=1
    plan_at=0.
    progress_at=0.
    relocate_at=0.
    moving_until=0.
    observe_at=maxf(0.,OPENING-rules.notice)+.06*(idx%5)
    obstruction=0.

func _offset()->float:
    var active:=0
    var lateral:=0.
    for g in guns.values():
        if rig.armor.can_fire(g.side):
            lateral+=rig.armor_frame().to_local(g.mount.to_global(g.mount.PIVOT)).z
            active+=1
    return lateral/active if active>0 else 0.

func _visible(i:int,point:Vector3)->bool:
    var v:Vector3=point-rig.eyes
    if v.length()>cfg.maximum_range:return false
    if absf(angle_difference(rig.cabin_heading(),atan2(v.z,v.x)))>deg_to_rad(rules.vision_deg*.5):return false
    var ray:Dictionary=field.ray(rig.eyes,v.normalized(),v.length(),idx)
    return not ray.hit or ray.id==i

func _aim_at(i:int)->Vector3:
    var other=field.walkers[i].node
    if rules.aim_for_modules and shots>=rules.burst_size and not rig.armor.broken("OPT"):
        # Try the exposed feed, hip drives and cabin across successive bursts.
        var group:=floori(float(shots)/rules.burst_size)%4
        if group==1 and other.armor.can_fire():
            for gun in field.guards[i].guns.values():
                if other.armor.can_fire(gun.side):return gun.mount.breech()
        if group>0:
            var right:=group==2
            if other.armor.broken("R" if right else "L"):right=not right
            return other.members["R_Mount" if right else "L_Mount"].global_position
    return other.frame.global_position+Vector3.UP*.23

func _priority(i:int)->float:
    return .66 if i==target_idx else 1.

func _scan():
    var best:=-1
    var point:=Vector3.ZERO
    var score:=INF
    var side:int=field.walkers[idx].team
    for i in field.walkers.size():
        var t:Dictionary=field.walkers[i]
        if t.team==side or t.disabled:continue
        var distance:float=rig.position.distance_to(t.node.position)
        # Prefer the current threat to avoid resetting sight on every crossing.
        var cost:=distance*_priority(i)
        if cost>=score:continue
        var aim:=_aim_at(i)
        if not _visible(i,aim):continue
        best=i
        point=aim
        score=cost
    var truck=field.convoy
    if truck and truck.team!=side and not truck.destroyed and not truck.arrived:
        var aim:Vector3=truck.aim_point()
        var distance:float=rig.global_position.distance_to(aim)
        # Interdictors prefer the load at comparable range. Nearby hostiles
        # can still draw them away or physically block the line of fire.
        var cost:=distance*(.44 if target_idx==field.CONVOY else .62)
        if cost<score and _visible(field.CONVOY,aim):
            best=field.CONVOY
            point=aim
    if best!=target_idx or best==-1:
        if seeing:interrupt()
        seeing=false
        trail.clear()
        ready_at=INF
    if best==-1:
        if clock-remembered>=rules.memory:
            target_idx=-1
            confirmed=false
        return
    if not seeing:
        contact=clock
        ready_at=clock+(rules.reacquire if best==target_idx and confirmed else rules.notice)
        target_idx=best
        predicted=point
        reported=point
    seeing=true
    remembered=clock
    trail.append([clock,point])
    if trail.size()>8:trail.pop_front()

func observe(dt:float):
    if clock>=observe_at or (seeing and target_idx>=0 and field.walkers[target_idx].disabled):
        _scan()
        observe_at=clock+rules.observe_interval+.004*(idx%5)
    if not seeing:return
    if clock>=ready_at:confirmed=true
    # Tracking delay and the physical mount's slew are separate.
    for i in range(trail.size()-1,-1,-1):
        var age:float=clock-trail[i][0]
        if age<rules.track_delay:continue
        reported=trail[i][1]
        var estimate:=reported
        if i>0 and not rig.armor.broken("OPT"):
            var v:Vector3=(reported-trail[i-1][1])/maxf(.001,trail[i][0]-trail[i-1][0])
            estimate+=v.limit_length(6.)*minf(age,rules.extrapolate)
        predicted=predicted.lerp(estimate,1.-exp(-dt/maxf(.001,rules.aim_filter)))
        break

func _advance(in_zone:bool)->Vector3:
    var nav=field.world.nav
    var pos:Vector3=rig.position
    var team:int=field.walkers[idx].team
    var stalled:=false
    if clock>=progress_at:
        stalled=axes.length()>.25 and last_sample.distance_to(pos)<.5
        progress_at=clock+.86
        last_sample=pos
    # A visible target can still be below the barrel or behind a wreck.
    # Once committed to changing firing position, allow time to finish the turn.
    var engaged:bool=in_zone and seeing and rig.armor.can_fire()
    var recent:=ready_at
    for station in guns.values():recent=maxf(recent,station.last)
    var no_solution:=engaged and (obstruction>=.65 or clock-recent>3.)
    var settled:=not path.is_empty() and pos.distance_to(path[-1])<.8
    if clock>=moving_until:
        if engaged and not no_solution:
            relocate_at=clock+3.
            if pos.distance_to(predicted)<11.:return Vector3.ZERO
        if in_zone and (no_solution or settled or stalled):
            if relocate_at<=0.:relocate_at=clock+3.+.45*(idx%5)
            if no_solution or clock>=relocate_at:
                station_id=(station_id+1)%4
                if station_id==0 and no_solution:flank=-flank
                moving_until=clock+2.3
                relocate_at=clock+4.
                plan_at=0.
                obstruction=0.
            elif settled:return Vector3.ZERO
    if clock>=plan_at or stalled:
        var goal:Vector3=nav.station(station_id,team,flank)
        path=nav.route(field,idx,goal,stalled)
        cursor=0
        plan_at=clock+1.65+.11*(idx%5)
        if path.is_empty():
            station_id=(station_id+1)%4
            if station_id==0:flank=-flank
            return Vector3.ZERO
    if path.is_empty():return Vector3.ZERO
    while cursor+1<path.size() and pos.distance_to(path[cursor])<1.48:cursor+=1
    var v:=path[cursor]-pos
    v.y=0.
    return v

func order():
    var zone:Vector3=rig.position-field.world.objective
    zone.y=0.
    var in_zone:bool=zone.length()<field.world.radius-.45
    var delta:=_advance(in_zone) if rig.armor.can_move() else Vector3.ZERO
    var watching:bool=seeing or clock-remembered<rules.memory
    if watching:
        # Center the live weapon pair. If one gun is lost, use the surviving pivot.
        local_offset=_offset()
        var d:Vector3=predicted-rig.global_position
        face=atan2(d.z,d.x)-asin(clampf(local_offset/maxf(.1,Vector2(d.x,d.z).length()),-.5,.5))
    elif clock<noise_until:face=bearing
    elif delta.length()>.1:face=atan2(delta.z,delta.x)
    else:
        var north:bool=field.walkers[idx].team==0
        face=(-PI*.5 if north else PI*.5)+flank*(1.1 if north else -1.)*sin(clock*1.1)
    axes=Vector2.ZERO
    if delta.length()<.1:return
    var speed:=minf(rig.cfg.forward*.88,sqrt(2.*rig.cfg.brake*delta.length())*.8)
    if watching:speed=minf(speed,rules.combat_speed)
    var fore:Vector3=rig.ahead(face)
    var along:=delta.normalized().dot(fore)
    var side:=delta.normalized().dot(Vector3(-fore.z,0.,fore.x))
    axes=Vector2(side*speed/rig.cfg.strafe,-along*speed/(rig.cfg.forward if along>=0. else rig.cfg.reverse)).limit_length()

# A pilot may request a different sight picture per mounted station. All
# slewing, safety checks, cooldowns and impacts still use this common path.
func _gun_target(_station)->Vector3:
    return predicted

func _hold_fire(_station)->bool:
    return false

func think(now:float,dt:float):
    clock=now
    observe(dt)
    order()
    var watching:bool=seeing or clock-remembered<rules.memory
    phase="推进" if axes.length()>.1 else "警戒"
    var is_ready:=false
    var obstructed:=false
    var fired_now:=false
    for g in guns.values():
        g.clock=now
        if g.cfg.is_pod():pods.track(g,dt)
        Ball.recover(g,dt)
        var aim:=_gun_target(g) if watching else predicted
        var need:Vector2=g.mount.desired(aim) if watching else Vector2.ZERO
        Ball.slew(g,need,dt)
        var a:=Ball.limit(g.cfg,g.angle+g.kick,g.side)
        g.mount.pose(a.x,a.y,clampf((now-g.last)*g.cfg.rpm/60.,0.,1.))
        if not rig.armor.can_fire(g.side):
            interrupt_station(g)
            continue
        if not seeing or now+1e-7<ready_at or _hold_fire(g):continue
        if g.limited or need.distance_to(g.angle)>rules.aim_error_deg:
            if g.limited:obstructed=true
            interrupt_station(g)
            continue
        if now+1e-7<g.due:
            is_ready=true
            continue
        Ball.pose(g,idx)
        var muzzle:Vector3=g.mount.muzzle()
        var ray:Dictionary=field.ray(muzzle,g.mount.line(),muzzle.distance_to(aim)+.75,idx)
        if g.blocked or (ray.hit and ray.id!=target_idx):
            obstructed=true
            interrupt_station(g)
            continue
        is_ready=true
        if g.cfg.is_pod():
            if pods.launch(g,idx):fired_now=true
            continue
        if g.cfg.is_missile():
            if field.guidance.launch(g,idx,false):fired_now=true
            continue
        fired_now=true
        var deadline:=maxf(ready_at,g.due)
        var scheduled:=deadline if now-deadline<dt+.000001 else now
        var h:=Ball.fire(g,idx)
        g.last_hit=h
        rig.armor.discharge(g.side)
        field.incoming.append(h)
        g.fx.round_out(h)
        g.fired+=1
        if g.fired>=rules.burst_size:
            g.fired=0
            g.due=scheduled+maxf(rules.rest,60./g.cfg.rpm)
        else:g.due=scheduled+60./g.cfg.rpm
    obstruction=obstruction+dt if obstructed and not is_ready else 0.
    if not rig.armor.can_fire():phase=rig.armor.reason()
    elif seeing:phase="点射" if fired_now else ("遮挡" if obstructed and not is_ready else "瞄准")

