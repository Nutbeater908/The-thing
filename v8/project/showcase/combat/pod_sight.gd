extends RefCounted
## The dial receives a single point from the camera. No target identity,
## movement or damage data enters the elevation calculation. The projectile
## itself is still launched and resolved by pod_flight.gd.
const SAG:=.018

static func elevated(station,point:Vector3)->Vector3:
    var start:Vector3=station.mount.muzzle()
    var speed:float=maxf(1.,station.cfg.flight_speed)
    var drop:float=station.cfg.flight_fall*.5
    var line:=point
    for i in 3:
        var seconds:=start.distance_to(line)/speed
        line=point+Vector3.UP*(drop*seconds*seconds)
    return line

# Follow the live barrel, including recoil and traverse limits. Chords deviate
# from the continuous arc by at most SAG metres for the configured gravity.
# Keep the first collision, never an actor or wall beyond it.
static func _trace(station,shooter:int,plane_time:float)->Dictionary:
    var start:Vector3=station.mount.muzzle()
    var point:=start
    var velocity:Vector3=station.mount.line().normalized()*station.cfg.flight_speed
    var gravity:Vector3=Vector3.DOWN*station.cfg.flight_fall
    var period:=sqrt(8.*SAG/maxf(.001,station.cfg.flight_fall))
    var reach:float=station.cfg.maximum_range
    var elapsed:=0.
    var distance:=0.
    var result:Dictionary
    while distance<reach:
        var dt:=period
        # End a chord exactly at the chosen range when aligning on a small part.
        if elapsed+.0001<plane_time:dt=minf(dt,plane_time-elapsed)
        var end_time:=elapsed+dt
        var next:=start+(velocity+gravity*(.5*end_time))*end_time
        var offset:=next-point
        var length:=offset.length()
        var budget:=reach-distance
        result=station.field.ray(point,offset.normalized(),minf(length,budget),shooter)
        if result.hit or length>=budget or length<.00001:
            result.flight_time=elapsed+dt*result.distance/maxf(.00001,length)
            result.distance+=distance
            return result
        elapsed=end_time
        distance+=length
        point=next
    return result

static func project(station,shooter:int,plug:Dictionary,aim:Dictionary,point:Vector3,following:bool):
    station.locked=false
    station.obscured=false
    if station.blocked:
        station.impact=plug
        station.impact.arc=true
        return
    var muzzle:Vector3=station.mount.muzzle()
    var speed:float=maxf(1.,station.cfg.flight_speed)
    var depth:=muzzle.distance_to(elevated(station,point))
    var t:=depth/speed
    var lead:Vector3=muzzle+station.mount.line()*depth
    var at_range:Vector3=lead+Vector3.DOWN*(.5*station.cfg.flight_fall*t*t)
    var miss:=point.distance_to(at_range)
    var contact:=_trace(station,shooter,t)
    station.impact=contact
    station.impact.arc=true
    if not following or not aim.hit or not contact.hit:return
    var same_body:bool=aim.id>=0 and contact.id==aim.id
    var earlier:bool=contact.flight_time+1./speed<t
    station.obscured=earlier and not same_body and miss<1.2
    var same_surface:bool=aim.id<0 and contact.id<0 and contact.point.distance_to(point)<1.
    station.locked=not station.limited and not station.obscured and miss<maxf(.08,.003*depth) and (same_body or same_surface)
