extends RefCounted
## Upper structure drive. The actual T2 circular race is offset by 10 mm
## from the saddle origin. No extra transform is inserted in the leg chains.
# Keep the profile live. Constant field reads can be folded before content overrides.
var profile:=preload("res://parts/profiles/mobility/t2_ring.tres")
const PIVOT:=Vector3(.010,-.224,0.)
var azimuth:=0.
var velocity:=0.
var assisting:=false

func reset(yaw:float):
    azimuth=yaw
    velocity=0.
    assisting=false

func place(shell:Node3D,base:float):
    var basis:=Basis(Vector3.UP,-angle_difference(base,azimuth))
    shell.transform=Transform3D(basis,PIVOT-basis*PIVOT)

func guide(rig,dt:float,desired:float,axes:Vector2,held:bool)->float:
    var base:float=rig.heading
    if held or (rig.armor and (not rig.armor.powered() or rig.armor.broken("HUMAN"))):
        velocity=0.
        assisting=false
        rig.turn_rate=0.
        return base
    # The stabilizer commands an absolute azimuth. During a catch-up step
    # the ring counter-rotates, so feet cannot drag the sights past a target.
    var err:=angle_difference(azimuth,desired)
    if absf(absf(err)-PI)<.00001 and absf(velocity)>.001:
        err=signf(velocity)*absf(err)
    var accel:=deg_to_rad(profile.acceleration)
    var safe:=sqrt(2.*accel*absf(err)+.25*accel*accel*dt*dt)-.5*accel*dt
    var can_settle:=absf(velocity)<=accel*dt
    velocity=move_toward(velocity,signf(err)*minf(deg_to_rad(profile.rate),safe),accel*dt)
    if can_settle and absf(err)<.00002:
        azimuth=desired
        velocity=0.
    else:
        azimuth=wrapf(azimuth+velocity*dt,-PI,PI)
    if rig.armor and not rig.armor.can_move():
        assisting=false
        return base
    # Only a drive command couples the base to the pilot's sight line.
    # The pilot can strafe or reverse without steering into the velocity
    # vector. Coasting after key-up returns control to the stationary ring.
    if not axes.is_zero_approx():
        assisting=false
        return desired
    var enter:=deg_to_rad(profile.stationary_start)
    var rest:=minf(enter*.8,deg_to_rad(profile.stationary_rest))
    var gap:=angle_difference(base,azimuth)
    if absf(gap)>=enter:assisting=true
    if absf(gap)<=rest+.001:assisting=false
    if not assisting:return base
    return wrapf(azimuth-signf(gap)*rest,-PI,PI)
