extends "../battle/combatant.gd"

# Decisions use the whole salvo, not just the gun occupying the right mount.
# The pilot is told whether a hit had an effect, never the location of a
# vulnerable internal component. All changes still pass through tracking,
# field of view, weapon traverse and the normal occlusion test.
var mark:=-1
var blanks:=0
var cycle:=0
var avoid:=-1
var avoid_until:=0.
var last_response:=-5.
var maneuvers:=0
var duty

func resume_ai():
    super.resume_ai()
    duty=preload("postings.gd").new() if field.world.nav.tasking else null
    mark=-1
    blanks=0
    cycle=0
    avoid=-1

func _advance(in_zone:bool)->Vector3:
    if duty:return duty.advance(self,in_zone)
    return super._advance(in_zone)

func order():
    super.order()
    if duty and axes.is_zero_approx() and not seeing and clock-remembered>=rules.memory and clock>=noise_until:
        face=duty.watch(self)

func guiding()->bool:
    for round_in_flight in field.guidance.flights:
        if round_in_flight.rig==rig and round_in_flight.guided:return true
    return false

func has_missiles()->bool:
    for station in guns.values():
        if station.cfg.is_missile() and rig.armor.can_fire(station.side):return true
    return false

func _gun_target(station)->Vector3:
    if not duty or not station.cfg.is_pod():return predicted
    # The cannon shell is simulated during flight. Estimate horizontal lead
    # from delayed visible samples only, never the target's current velocity.
    var distance:float=station.mount.muzzle().distance_to(predicted)
    var flight:=minf(1.65,distance/maxf(1.,station.cfg.flight_speed))
    var correction:Vector3=Vector3.UP*(.5*station.cfg.flight_fall*flight*flight)
    if not rig.armor.broken("OPT"):
        for i in range(trail.size()-1,0,-1):
            if clock-trail[i][0]<rules.track_delay:continue
            var velocity:Vector3=(trail[i][1]-trail[i-1][1])/maxf(.001,trail[i][0]-trail[i-1][0])
            velocity.y=0.
            if velocity.length()<7.:correction+=velocity*(flight*.83)
            break
    return predicted+correction

func _hold_fire(station)->bool:
    if not duty:return false
    var distance:float=rig.eyes.distance_to(predicted)
    if distance>station.cfg.maximum_range:return true
    if station.cfg.is_missile():
        # Leave a close threat to the other station if that weapon still works.
        var other:="L" if station.side=="R" else "R"
        return (distance<42. and guns.has(other) and not guns[other].cfg.is_missile() and rig.armor.can_fire(other)) or guiding()
    return distance>(350. if station.cfg.is_pod() else 235.)

func _priority(i:int)->float:
    if duty and guiding():return .01 if i==target_idx else INF
    return super._priority(i)*(2.7 if i==avoid and clock<avoid_until else 1.)

func impact_result(i:int,report:Dictionary):
    if not seeing or target_idx!=i:return
    if mark!=i:
        mark=i
        blanks=0
        cycle=0
    if report.events.any(func(hit):return hit.after>hit.before):
        blanks=0
        return
    blanks+=1
    var burst:int=maxi(2,rules.burst_size)
    if blanks%burst==0:cycle+=1
    if blanks<burst*2 or clock<last_response+3.5:return
    # Failing to penetrate from the same angle twice is a reason to move.
    # Keep the contact if it is the only visible threat.
    blanks=0
    avoid=i
    avoid_until=clock+2.5
    last_response=clock
    if not rig.armor.can_move():return
    maneuvers+=1
    station_id=(station_id+1)%4
    if station_id==0:flank=-flank
    moving_until=clock+3.25
    relocate_at=clock+4.5
    plan_at=0.

func _aim_at(i:int)->Vector3:
    var other=field.walkers[i].node
    var center:Vector3=other.frame.global_position+Vector3.UP*.23
    if duty and (guiding() or rig.position.distance_to(other.position)>88.):return center
    if not rules.aim_for_modules or rig.armor.broken("OPT"):return center
    var count:=0
    for station in guns.values():count+=station.shots
    if count<rules.burst_size:return center
    var pick:int=(floori(float(count)/rules.burst_size)+(cycle if mark==i else 0))%4
    if pick==0:return center
    if pick==1:
        for gun in field.guards[i].guns.values():
            if other.armor.can_fire(gun.side):return gun.mount.breech()
    var side_id:="R" if pick==2 else "L"
    if other.armor.broken(side_id):side_id="L" if side_id=="R" else "R"
    if other.armor.broken(side_id):return center
    if other.has_method("t2_chassis"):
        return other.frame.to_global(Vector3(0.,-.836,.46 if side_id=="R" else -.46))
    return other.members[side_id+"_Mount"].global_position
