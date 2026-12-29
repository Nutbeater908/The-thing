extends Node3D
## World-space voices. The pilot stays at a fixed mix level at either camera distance.
# 2.2 s tails at stride C can keep seven impacts, releases and chassis
# resonances alive simultaneously. Keep the previous twelve remote voices.
const RESERVED:=24
const TRANSIENTS:=RESERVED+12
var world
var cfg
var bus:StringName
var low_pass:=AudioEffectLowPassFilter.new()
var banks:Dictionary={}
var shots:Array=[]
var clips:Array=[]
var check_in:=0.
var in_cabin:=false
var suspended:=false
var space
const Acoustics=preload("space/acoustics.gd")
const MillAmbience=preload("space/mill_ambience.gd")
var ambience:MillAmbience

func setup(site,profile):
    world=site
    cfg=profile
    clips=[cfg.engine_idle,cfg.engine_load,cfg.generator,cfg.joint_move]
    bus=StringName("Drive_"+str(get_instance_id()))
    AudioServer.add_bus()
    var idx:=AudioServer.bus_count-1
    AudioServer.set_bus_name(idx,bus)
    low_pass.cutoff_hz=cfg.cabin_cutoff
    AudioServer.add_bus_effect(idx,low_pass)
    AudioServer.set_bus_effect_enabled(idx,0,false)
    space=Acoustics.new(site,cfg)
    if site.get("district_enabled")==true and ResourceLoader.exists(MillAmbience.ROOT+"hall.wav"):
        ambience=MillAmbience.new(self)

func switch_mode(value:bool):
    if space.enabled==value:return
    space.enabled=value
    space.update(0.)
    for slot in shots:
        if slot.pilot:slot.p.stop()
        else:slot.p.bus=space.room if value else bus

func _exit_tree():
    if space:space.close()
    var idx:=AudioServer.get_bus_index(bus)
    if idx>0:AudioServer.remove_bus(idx)

func voice(stereo:bool=false):
    if stereo:
        var output:=AudioStreamPlayer.new()
        output.bus=bus
        output.volume_db=-80.
        add_child(output)
        return output
    var p:=AudioStreamPlayer3D.new()
    p.attenuation_model=AudioStreamPlayer3D.ATTENUATION_DISABLED
    p.bus=bus
    p.volume_db=-80.
    add_child(p)
    return p

func is_pilot(unit)->bool:
    return world.captured and unit.rig==world.rig

func gain(unit,point:Vector3)->float:
    if is_pilot(unit):return db_to_linear(cfg.pilot_db)
    var d:=point.distance_to(world.cam.global_position)
    var drop:=minf(1.,6./maxf(d,.1))*(1.-smoothstep(cfg.sound_radius*.66,cfg.sound_radius,d))
    return db_to_linear(cfg.remote_db)*drop*(.43 if unit.occluded else 1.)

func locate(p:AudioStreamPlayer3D,point:Vector3,pilot:bool,side:int):
    if pilot:
        var lateral:=0. if side<0 else (.26 if side==0 else -.26)
        p.global_position=world.cam.to_global(Vector3(lateral,0.,-1.))
    else:p.global_position=point

func one_shot(unit,clip:AudioStream,point:Vector3,strength:float,side:int):
    if not clip or suspended or not cfg.audio_enabled:return
    var level:=gain(unit,point)*strength
    if level<.001:return
    var pilot:=is_pilot(unit)
    var used:=0
    var slot
    for s in shots:
        if not s.p.playing:
            slot=s
        elif not s.pilot:used+=1
    if not pilot and used>=TRANSIENTS-RESERVED:return
    if not slot:
        if shots.size()>=TRANSIENTS:return
        slot={"p":null}
        shots.append(slot)
    var stereo:bool=pilot and space.enabled
    if not slot.p or (slot.p is AudioStreamPlayer)!=stereo:
        if slot.p:slot.p.queue_free()
        slot.p=voice(stereo)
    slot.clip=clip
    slot.point=point
    slot.offset=point-unit.rig.global_position
    slot.unit=unit
    slot.side=side
    slot.pilot=pilot
    var p=slot.p
    p.bus=space.room if space.enabled and not pilot else bus
    p.stream=space.make_source(clip) if stereo else clip
    p.volume_db=linear_to_db(level*(space.pilot_trim() if stereo else 1.))
    track_event(slot)
    p.play()

func track_event(slot):
    if slot.p is AudioStreamPlayer:
        var pan:=0.
        if slot.side>=0:
            pan=space.project(slot.unit,slot.offset,slot.side)
        space.steer(slot.p.stream,pan)
    else:locate(slot.p,slot.point,slot.pilot,slot.side)

func stop_unit(unit):
    drop_bank(unit)
    for slot in shots:
        if slot.unit==unit:slot.p.stop()

func drop_bank(unit):
    if not banks.has(unit):return
    for p in banks[unit]:
        p.stop()
        p.queue_free()
    banks.erase(unit)

func mix_unit(unit,dt:float):
    var pilot:=is_pilot(unit)
    var stereo:bool=pilot and space.enabled
    var phase:float=unit.serial*.731
    if banks.has(unit) and (banks[unit][0] is AudioStreamPlayer)!=stereo:
        phase=banks[unit][0].get_playback_position()
        drop_bank(unit)
    var fresh:=not banks.has(unit)
    if fresh:banks[unit]=[voice(stereo),voice(stereo),voice(stereo),voice(stereo)]
    var point:Vector3=unit.rig.anchor
    var base:float=gain(unit,point)*(space.pilot_trim() if stereo else 1.)
    var drive:float=unit.engine
    var effort:float=unit.load_level
    var levels:=Vector4(drive,drive*effort,drive*(.5+.5*effort),unit.movement*cfg.joint_gain)
    if space.enabled:
        levels.y=drive*(.02+.98*effort)
        levels.z=drive*(.51+.49*effort)
    for i in 4:
        var p=banks[unit][i]
        if not clips[i]:continue
        if fresh:
            p.stream=space.make_source(clips[i]) if stereo else clips[i]
        if stereo:
            var pan:=0.
            if i==3:
                var axis:Vector3=unit.rig.members["R_Mount"].global_position-unit.rig.members["L_Mount"].global_position
                pan=axis.normalized().dot(world.cam.global_basis.x)*unit.joint_side
            space.steer(p.stream,pan)
        else:
            if i==3 and space.enabled:
                point=unit.rig.members["L_Mount"].global_position.lerp(unit.rig.members["R_Mount"].global_position,.5+.5*unit.joint_side)
            locate(p,point,pilot,-1)
            p.bus=space.room if space.enabled else bus
        var db:=linear_to_db(maxf(.0001,base*levels[i]))
        if fresh:
            p.play(fmod(phase,maxf(.001,p.stream.get_length())))
        p.volume_db=move_toward(p.volume_db,db,dt*(1150. if drive<1. else 650.))

func update(units:Array,dt:float,freeze:bool):
    if suspended!=freeze:
        suspended=freeze
        AudioServer.set_bus_mute(AudioServer.get_bus_index(bus),freeze)
        AudioServer.set_bus_mute(AudioServer.get_bus_index(space.room),freeze)
        for p in get_children():p.stream_paused=freeze
    if freeze:return
    space.update(dt)
    if ambience:ambience.tick(self,dt)
    var cab:bool=world.captured and world.view==1
    if cab!=in_cabin:
        in_cabin=cab
        AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index(bus),0,cab)
    for slot in shots:
        if not slot.p.playing:continue
        if not cfg.audio_enabled or (slot.pilot and not is_pilot(slot.unit)):slot.p.stop()
        elif slot.pilot:track_event(slot)

    var active:=[]
    var near:=[]
    if cfg.audio_enabled:
        for u in units:
            if not u.active or not (u.mains or u.engine>0. or u.powered or u.movement>.001):continue
            if is_pilot(u):
                active.append(u)
            elif u.rig.anchor.distance_to(world.cam.global_position)<cfg.sound_radius:
                u.distance=u.rig.anchor.distance_to(world.cam.global_position)
                # Keep two passing machines from repeatedly swapping a voice.
                if banks.has(u):u.distance*=.92
                near.append(u)
        near.sort_custom(func(a,b):return a.distance<b.distance)
        for i in mini(near.size(),cfg.remote_engines):active.append(near[i])
    for u in banks.keys():
        if u not in active:drop_bank(u)
    check_in-=dt
    if check_in<=0.:
        check_in=.24
        for u in near:
            var offset:Vector3=u.rig.anchor-world.cam.global_position
            u.occluded=world.cannon.field.scenery(world.cam.global_position,offset.normalized(),offset.length()).hit
    for u in active:mix_unit(u,dt)
