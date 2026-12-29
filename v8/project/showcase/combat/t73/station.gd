extends RefCounted
## Static T73-C artwork baked by tests/t73_art_bake.gd. The actual ammo clock
## belongs to the gun unit. No animation updates run on independent timers.
const MODEL=preload("model.scn")
# R05 upper saddle clears T2's aft service housings at full outward traverse.
const REACH:=.037
const BORE=Vector3(0.,.825,1.14)
const MUZZLE=BORE+Vector3(3.269,0,0)
const BREECH=BORE+Vector3(-.194,0,0)
const HUB=Vector3(-.794,1.068,1.313)
var tube:MeshInstance3D
var jacket:MeshInstance3D
var drum:MeshInstance3D
var ring:MeshInstance3D
var indicator:MeshInstance3D
var carriage:MeshInstance3D
var last_count:=-1
var last_progress:=-1.

func install(mount):
    var model=MODEL.instantiate()
    mount.pitch.add_child(model)
    model.get_node("Foot").reparent(mount.stage,false)
    # The open side beams form one rocker with the rail around its pitch pin.
    model.get_node("Cheeks").reparent(mount.pitch,false)
    model.get_node("Rail").reparent(mount.pitch,false)
    model.position.z=REACH
    tube=model.get_node("Tube")
    jacket=model.get_node("Jacket")
    carriage=model.get_node("Carrier")
    drum=model.get_node("Drum")
    ring=model.get_node("Rim")
    indicator=model.get_node("Slide")
    model.get_node("Witness").reparent(drum,false)
    drum.position=HUB
    # Expose exactly the same local frame that R04's fire control consumes.
    mount.carriage=tube
    mount.receiver=jacket
    mount.outlet=drum
    sync(8,1.)

func sync(remaining:int,phase:float):
    var t:=clampf(phase,0.,1.)
    if remaining==last_count and is_equal_approx(t,last_progress):return
    last_count=remaining
    last_progress=t
    # Preserve the final empty position. Never wind the drum another notch
    # for an empty chamber, nor rotate it when a fresh round is already ready.
    var fired:=8-clampi(remaining,0,8)
    var rotate:=smoothstep(.1,.4,t)
    var index:=clampf(fired-1.+rotate,0.,7.)
    drum.rotation.x=-TAU*index/8.
    var chamber:=smoothstep(.40,.79,t)-smoothstep(.79,.966,t)
    indicator.position=Vector3(.03+.337*chamber,1.114,1.14)
    indicator.visible=remaining>0
    # Only the straight, unpainted tube moves in the short recoil gesture.
    tube.position.x=-.103*(1.-smoothstep(.009,.073,t)) if fired>0 else 0.

func parts(gun:StringName,feed:StringName)->Array:
    return [[tube,gun],[jacket,gun],[carriage,feed],[drum,feed],[ring,feed]]
