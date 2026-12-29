extends RefCounted
## T2 range. Only ballistic visuals live here. All damage goes through Range.strike.
const Ball=preload("ballistics.gd")
const CLICK=preload("res://showcase/bay/art/servo.wav")
var flights:Array=[]

var progress:Dictionary={}
var sound:Dictionary={}

func reset(pilot):
    for f in flights:
        if is_instance_valid(f.mesh):f.mesh.queue_free()
    flights.clear()
    reload_all(pilot)

func reload_all(pilot):
    progress.clear()

    for g in pilot.guns.values():
        if not g.cfg.is_pod():continue
        if not is_instance_valid(sound.get(g.side)):
            var cue:=AudioStreamPlayer.new()
            # FX clears temporary children at reset. This player belongs to the station.
            g.add_child(cue)
            cue.stream=CLICK
            cue.volume_db=-16.
            sound[g.side]=cue
        sound[g.side].stop()

        progress[g.side]=1.
        g.due=g.clock
        g.mount.set_t73_state(g.cfg.round_count,1.)

static func rounds(g)->int:
    var a=g.rig.armor
    return int(a.pod_rounds.get(g.side,0)) if a else maxi(0,g.cfg.round_count-g.shots)

static func failed(g)->bool:
    var a=g.rig.armor
    return a!=null and (not a.powered() or a.broken("HUMAN") or a.broken("GUN_L" if g.side=="L" else "GUN"))

func track(g,dt:float):
    var n:=rounds(g)
    var a=g.rig.armor
    var last:float=progress.get(g.side,1.)
    if last>=1.:return
    if n<=0:
        # Let the tube return to battery without indexing an empty drum.
        progress[g.side]=minf(1.,last+dt*g.cfg.rpm/60.)
        g.mount.set_t73_state(0,progress[g.side])
        return
    if failed(g) or (a and not a.feed(g.side)):
        g.due+=dt
        return
    var value:=clampf(1.-maxf(0.,g.due-g.clock)*g.cfg.rpm/60.,0.,1.)
    if g.clock+1e-6>=g.due:
        value=1.
        if a:a.chambers[g.side]=true
    if last<.18 and value>=.18:
        var voice=sound[g.side]
        voice.bus=g.fx.voice.bus
        voice.pitch_scale=.78
        voice.play()
    progress[g.side]=value
    g.mount.set_t73_state(n,value)

func launch(g,shooter:int)->bool:
    if g.blocked or g.clock+1e-6<g.due or rounds(g)<=0:return false
    if g.rig.armor and not g.rig.armor.can_fire(g.side):return false
    var h=Ball.fire(g,shooter,false)
    h.proof=false
    if g.rig.armor:g.rig.armor.discharge(g.side)
    progress[g.side]=0.

    g.due=g.clock+60./maxf(1.,g.cfg.rpm)
    g.mount.set_t73_state(rounds(g),0.)
    g.last_hit={}
    g.fx.round_out(h)
    var mesh:=MeshInstance3D.new()
    var sphere:=SphereMesh.new()
    sphere.radial_segments=10
    sphere.rings=5
    sphere.radius=.049
    sphere.height=.098
    mesh.mesh=sphere
    mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var mat:=StandardMaterial3D.new()
    mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.albedo_color=Color("edc384")
    mesh.material_override=mat
    g.field.add_child(mesh)
    mesh.global_position=h.start
    var launch_velocity:Vector3=h.dir*g.cfg.flight_speed
    flights.append({"station":g,"mesh":mesh,"context":h,"point":h.start,
        "velocity":launch_velocity,"initial":launch_velocity,"path":0.,"age":0.})
    if shooter==-1 and g.field.duel:
        for op in g.field.guards:
            if op.rig.visible and g.field.walkers[op.idx].behavior==2:op.hear(h.start)
    return true

func tick(field,dt:float):
    if dt<=0.:return
    for i in range(flights.size()-1,-1,-1):
        var f:Dictionary=flights[i]
        var ctx:Dictionary=f.context
        var cfg=ctx.weapon_cfg
        var finished:=not is_instance_valid(f.station)
        var count:=maxi(1,ceili(dt*90.))
        var step:=dt/count
        for j in count:
            if finished:break
            # Recompute each endpoint from the launch event. Repeatedly adding
            # small offsets to world coordinates can cross a mesh lip at range.
            var age:float=f.age+step
            var dv:Vector3=Vector3.DOWN*cfg.flight_fall*age
            var next:Vector3=ctx.start+(f.initial+dv*.5)*age
            var delta:Vector3=next-f.point
            var dir:=delta.normalized()
            var length:=minf(delta.length(),maxf(0.,cfg.maximum_range-f.path))
            var h:Dictionary=field.ray(f.point,dir,length,ctx.source)
            f.age=f.age+step*h.distance/maxf(.00001,delta.length()) if h.hit else age
            f.path+=h.distance
            f.point=h.point if h.hit else next
            f.velocity=f.initial+dv
            if h.hit:
                h.merge(ctx,false)
                h.flight_time=f.age
                h.dir=dir
                h.distance=f.path
                f.station.last_hit=h
                f.station.fx.arrival(h)
                field.land_round(h,cfg,dir)
                finished=true
            elif f.path>=cfg.maximum_range-.0001:finished=true
        if finished:
            f.mesh.queue_free()
            flights.remove_at(i)
        else:f.mesh.global_position=f.point
