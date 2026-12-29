extends RefCounted
## Stereo near-field components are evaluated per event. Distant machines,
## incoming strikes and guns keep their existing 3D localization.
const Bank=preload("bank.gd")
var world
var cfg
var room:StringName
var muzzle_bus:StringName
var panner:=AudioEffectPanner.new()
var delay:=AudioEffectDelay.new()
var hall:=AudioEffectReverb.new()
var exterior:=AudioEffectLowPassFilter.new()
var roofs:Array[AABB]=[]
var wet:=-1.
var mount
var cabin:=0.
var enabled:bool
var shot_gain:=0.
var last_amount:=-5.
var last_cabin:=-5.
var previous_mode:=false

func _init(site,profile):
    world=site
    cfg=profile
    enabled=cfg.spatial_b
    if site.get("ceilings")!=null:
        for roof in site.ceilings:
            if roof.size.z>5.:roofs.append(roof)
    room=add_bus("Factory")
    muzzle_bus=add_bus("Carriage")
    var gun:=AudioServer.get_bus_index(muzzle_bus)
    AudioServer.set_bus_send(gun,room)
    AudioServer.add_bus_effect(gun,panner)
    var idx:=AudioServer.get_bus_index(room)
    delay.dry=1.
    delay.tap1_delay_ms=16.3
    delay.tap2_delay_ms=30.9
    delay.tap1_pan=-.77
    delay.tap2_pan=.85
    delay.feedback_active=false
    hall.dry=1.
    hall.predelay_msec=41.
    hall.room_size=.81
    hall.damping=.63
    hall.spread=1.
    AudioServer.add_bus_effect(idx,delay)
    AudioServer.add_bus_effect(idx,hall)
    AudioServer.add_bus_effect(idx,exterior)
    set_mix(0.,0.)

func add_bus(label:String)->StringName:
    var bus:=StringName(label+"_"+str(get_instance_id()))
    AudioServer.add_bus()
    AudioServer.set_bus_name(AudioServer.bus_count-1,bus)
    return bus

func close():
    for b in [muzzle_bus,room]:
        var idx:=AudioServer.get_bus_index(b)
        if idx>0:AudioServer.remove_bus(idx)

func enclosure(p:Vector3)->float:
    if roofs.is_empty():return 0.
    var depth:=-INF
    for bb in roofs:
        if p.y>bb.end.y:continue
        var x:=minf(p.x-bb.position.x,bb.end.x-p.x)
        var z:=minf(p.z-bb.position.z,bb.end.z-p.z)
        depth=maxf(depth,minf(x,z))
    return smoothstep(-6.,.8,depth)

func set_mix(amount:float,inside:float):
    var send:float=amount*cfg.world_reflections if enabled else 0.
    if absf(send-last_amount)<.001 and absf(inside-last_cabin)<.001 and enabled==previous_mode:return
    last_amount=send
    last_cabin=inside
    previous_mode=enabled
    # Compensate for the centered shot feeding two channels of the panner,
    # and for the reflected energy when crossing the mill threshold.
    AudioServer.set_bus_volume_db(AudioServer.get_bus_index(muzzle_bus),-1.6-.52*send if enabled else 0.)
    hall.wet=clampf(send*.23,0.,.55)
    delay.tap1_level_db=linear_to_db(maxf(.0001,send*.145))
    delay.tap2_level_db=linear_to_db(maxf(.0001,send*.108))
    exterior.cutoff_hz=lerpf(20000.,float(cfg.cabin_cutoff),inside)
    var idx:=AudioServer.get_bus_index(room)
    AudioServer.set_bus_effect_enabled(idx,0,send>.005)
    AudioServer.set_bus_effect_enabled(idx,1,send>.005)
    AudioServer.set_bus_effect_enabled(idx,2,enabled and inside>.015)

func update(dt:float):
    # Use the occupied chassis at the threshold, so orbiting or clipping the
    # chase camera outdoors doesn't change rooms. Spectators use their camera.
    var p:Vector3=world.rig.anchor if world.captured else world.cam.global_position
    var target:=enclosure(p)
    var inside:=float(world.captured and world.view==1)
    if wet<0.:wet=target
    wet=lerpf(wet,target,1.-exp(-dt*6.))
    cabin=lerpf(cabin,inside,1.-exp(-dt*12.))
    set_mix(wet,cabin)
    if is_instance_valid(mount) and mount.is_inside_tree() and mount.carrier==world.rig:
        var d:Vector3=mount.muzzle()-world.rig.anchor
        shot_gain=clampf(.73*d.dot(world.cam.global_basis.x)/maxf(d.length(),.1),-.56,.56)
    else:shot_gain=0.
    panner.pan=shot_gain if enabled else 0.

func gun_bus(gun,remote:bool)->StringName:
    if not enabled:return &"Master"
    if remote:return room
    mount=gun
    update(0.)
    return muzzle_bus

func make_source(clip:AudioStream)->AudioStream:
    var layers:Array=Bank.LAYERS.get(clip.resource_path,[])
    if layers.is_empty():return clip
    var sync:=AudioStreamSynchronized.new()
    sync.stream_count=layers.size()
    for i in layers.size():
        sync.set_sync_stream(i,layers[i])
        sync.set_sync_stream_volume(i,-80.)
    return sync

func project(unit,offset:Vector3,side:int)->float:
    # Camera-right projected onto the actual stance, including staggered steps.
    # Side 0 is starboard. At a frontal view the two ears exchange roles.
    offset.y=0.
    if offset.length_squared()<.04:
        offset=unit.rig.global_basis.z*(1. if side==0 else -1.)
    return clampf(offset.normalized().dot(world.cam.global_basis.x)*1.39,-1.,1.)

func pilot_trim()->float:
    return .70710678*db_to_linear(-.25-.62*maxf(0.,wet)*cfg.hall_return)

func steer(src:AudioStream,pan:float):
    if not src is AudioStreamSynchronized:return
    var room_gain:float=maxf(0.,wet)*cfg.hall_return*lerpf(1.,.38,cabin)
    if src.stream_count==2:
        src.set_sync_stream_volume(0,0.)
        src.set_sync_stream_volume(1,linear_to_db(maxf(.0001,room_gain)))
        return
    var p:=clampf(pan*cfg.foot_width,-1.,1.)
    # Keep a centered path when viewed from the side. Do not cascade an
    # additional Godot 3D panner onto the precomputed far-ear delay.
    src.set_sync_stream_volume(0,linear_to_db(maxf(.0001,1.-absf(p))))
    src.set_sync_stream_volume(1,linear_to_db(maxf(.0001,-p)))
    src.set_sync_stream_volume(2,linear_to_db(maxf(.0001,p)))
    src.set_sync_stream_volume(3,linear_to_db(maxf(.0001,room_gain*(.5-.5*p))))
    src.set_sync_stream_volume(4,linear_to_db(maxf(.0001,room_gain*(.5+.5*p))))
