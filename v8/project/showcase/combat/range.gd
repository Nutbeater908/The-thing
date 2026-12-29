extends Node3D
var Training:=preload("res://parts/profiles/damage/training_only.tres")
# Static firing surfaces are the rendered triangles, including pipes, roofs and ramps.
var surfaces:Array=[]
var guidance=preload("guidance.gd").new()
const Patrol=preload("patrol.gd")
const Trees=preload("rig_triangles.gd")
const Wreck=preload("wreck.gd")
var hull_shapes:Dictionary={}
const PLAYER:=-2
const CONVOY:=-3
var convoy
const Guard=preload("guard.gd")
const Trace=preload("piece_trace.gd")
const Armor=preload("armor.gd")
const Sandbox=preload("sandbox.gd")
var sandbox
var lab:=false
var proof:=false
var xray:=false
var zoom:=false
var aspect:=0
var sent:Dictionary={}
var sent_at:=-10.
const ASPECTS=["左侧","正面","右侧","背面"]

func add_weapon(mount,parts:Array):
    for entry in mount.ballistic_parts():
        var ob:MeshInstance3D=entry[0]
        if not ob.mesh:continue
        if not geometry.has(ob.mesh):geometry[ob.mesh]=Trees.acquire(ob.mesh)
        parts.append([ob,ob.get_aabb(),geometry[ob.mesh],entry[1]])

func change_test(key:int):
    if not duel:return
    match key:
        KEY_F1:zoom=not zoom
        KEY_X:xray=lab and not xray
        KEY_F2:
            for g in world.cannon.guns.values():
                if g.cfg.calibration:
                    proof=not proof
                    break
        KEY_F3:sandbox.rotate_target()
        KEY_F4:sandbox.toggle_live()

func test_target(op):
    var heading:float=[PI,PI*.5,0.,-PI*.5][aspect]
    op.face=heading
    var station=preload("../t2/trial.gd")
    var on_stand:bool="--ss11" in OS.get_cmdline_user_args() or station.equipped(world.get_window())
    op.rig.reset(station.TARGET if on_stand else Vector3(80.,0.,150.),heading)
    op.rig.refresh_bounds()
    op.phase="靶机"
    op.axes=Vector2.ZERO

var rules=preload("encounter.tres").duplicate()
var duel:=false
var duo:=false
var guards:Array=[]
var incoming:Array=[]
var damage_arcs:Array=[]
var pilot_parts:Array=[]
var pilot_bounds:=AABB()
var outcome:=""
var ended_at:=-1.
var received:=0
var records:Array=[]
var mobile:=true
var plates:Array=[]
var walkers:Array=[]
var targets:Array=[]
var geometry:Dictionary={}
var sight_timer:=0.
const MIN_GAP:=3.22
var yard:=false
var world
var kills:=0
var hits:=0
var feedback:=0.
var last_damage:=0.
var last_dead:=false
var last_hp:=0.
var last_id:=-1
var last_pos:=Vector3.ZERO

func surface(obj:MeshInstance3D):
    surfaces.append([obj,obj.get_aabb(),obj.mesh.generate_triangle_mesh()])

var shared_roster:=false

func setup(site,small:bool,integrated:=false):
    yard=small
    world=site
    hull_shapes=Wreck.load_shapes()
    # Use the same steelworks triangles that stop the cannon. Exclude cosmetic paths.
    var level:=StaticBody3D.new()
    level.name="WreckGround"
    level.collision_layer=1
    level.collision_mask=2
    # A solid slab prevents thin feet catching the underside of the 18 cm floor.
    if not yard:
        var floor_shape:=CollisionShape3D.new()
        var floor_box:=BoxShape3D.new()
        var extent:Vector2=site.data.get("arena_extent",Vector2(160.,176.))
        floor_box.size=Vector3(extent.x,4.,extent.y)
        floor_shape.position=Vector3(extent.x*.5,-2.,extent.y*.5)
        floor_shape.shape=floor_box
        level.add_child(floor_shape)
    for s in surfaces:
        if not yard and s[0].name=="Ground":continue
        var shape:=CollisionShape3D.new()
        shape.shape=s[0].mesh.create_trimesh_shape()
        shape.shape.backface_collision=true
        level.add_child(shape)
    add_child(level)
    world.rig.separation=separate
    # In a team battle the driver occupies a normal walker slot, including for ray tests.
    if integrated:
        shared_roster=true
        duel=true
        targets=walkers
        return
    mobile=bool(site.get_window().get_meta("mobile_range",true))
    duel=not yard and not ("--training" in OS.get_cmdline_user_args())
    duo=duel and "--duo" in OS.get_cmdline_user_args()
    if duel:
        lab=not duo and not site.get_window().get_meta("station_hostile","--live" in OS.get_cmdline_user_args())
        zoom=lab
        xray=lab
        site.rig.armor=Armor.new(site.cannon.build)
        sandbox=Sandbox.new(self)
        mobile=true
        sandbox.make_default(0)
        if duo:sandbox.make_default(1)
        # Capture only the base rig before the camera-only shadow proxies and weapon exist.
        for ob in site.rig.find_children("*","MeshInstance3D",true,false):
            if not geometry.has(ob.mesh):geometry[ob.mesh]=Trees.acquire(ob.mesh)
            pilot_parts.append([ob,ob.get_aabb(),geometry[ob.mesh]])
    elif yard:
        patrol([Vector3(8.6,0,2.02),Vector3(8.6,0,-1.52),Vector3(4.5,0,-1.52),Vector3(4.5,0,3.8),Vector3(8.6,0,3.8)],2.35,true,.85)
        target(Vector3(8.6,2.30,2.02),0.)
    else:
        patrol([Vector3(82.44,0,137),Vector3(73,0,137),Vector3(87,0,137)],2.7,true,.85)
        patrol([Vector3(73,0,121),Vector3(87,0,121),Vector3(87,0,126.5),Vector3(73,0,126.5)],4.25,false,.05)
        patrol([Vector3(88.6,0,108.8),Vector3(88.6,0,82),Vector3(91.8,0,82),Vector3(91.8,0,108.8)],3.8,false,.26)
        target(Vector3(82.44,2.30,137.),-PI/2.)
        target(Vector3(72.7,2.30,117.5),-PI/2.)
        target(Vector3(87.8,2.30,100.),-PI/2.)
        target(Vector3(79.7,2.30,86.7),PI/2.)

func patrol(points:Array,speed:float,side:bool,delay:float,outfit:Dictionary={}):
    const Station=preload("../t2/trial.gd")
    var bot:Patrol
    if outfit.get("model")==Station.T2:bot=preload("../t2/patrol.gd").new()
    else:bot=Patrol.new()
    if not outfit.is_empty():Station.prepare(bot,outfit)
    bot.name="Patrol_%02d"%(walkers.size()+1)
    bot.setup(self,PackedVector3Array(points),speed,side,delay,geometry)
    var body={"node":bot,"time":0.,"center":bot.frame.global_position,"seen":false,"wreck":null}
    if not duel:body.hp=Training.target_hp
    walkers.append(body)

func toggle():
    if duel:return
    mobile=not mobile
    world.get_window().set_meta("mobile_range",mobile)
    world.cannon.reset()

func weather_changed(id:int):
    for t in walkers:
        for m in t.node.inks:m.set_shader_parameter("weather",id)

# Keep the unarmed rigs out of the player's hull. Allow sliding tangentially.
func separate(who:Node3D,old:Vector3,dest:Vector3)->Vector3:
    if not mobile:return dest
    var original:=dest
    for i in range(0 if shared_roster else -1,walkers.size()):
        var other:Node3D=world.rig if i<0 else walkers[i].node
        if other==who:continue
        var wreck=walkers[i].wreck if i>=0 else null
        if not other.visible and wreck==null:continue
        var base:Vector3=other.position if not wreck else wreck.hull.global_position
        var gap:=MIN_GAP if not wreck else 2.8
        var d:=dest-base
        d.y=0.
        if d.length_squared()>=gap*gap:continue
        var before:=old-base
        before.y=0.
        if d.length_squared()>=before.length_squared():continue
        var corrected:=base+d.normalized()*minf(gap,before.length())
        dest.x=corrected.x
        dest.z=corrected.z
    if convoy:dest=convoy.separate(old,dest)
    if dest!=original:return world.slide(old,dest)
    return dest

func box(parent:Node3D,pos:Vector3,size:Vector3,tint:String,glow:=.16)->MeshInstance3D:
    var mesh:=BoxMesh.new()
    mesh.size=size
    var m:=StandardMaterial3D.new()
    m.albedo_color=Color(tint)
    m.emission_enabled=true
    m.emission=m.albedo_color
    m.emission_energy_multiplier=glow
    var ob:=MeshInstance3D.new()
    ob.mesh=mesh
    ob.material_override=m
    ob.position=pos
    parent.add_child(ob)
    return ob

func target(p:Vector3,heading:float):
    var root:=Node3D.new()
    root.position=p
    root.rotation.y=-heading
    add_child(root)
    var back:=box(root,Vector3.ZERO,Vector3(.135,2.,1.5),"272f36")
    for s in [-1.,1.]:
        box(root,Vector3(0.,-1.57,s*.39),Vector3(.12,1.38,.11),"424849")
        box(root,Vector3(0.,-2.22,s*.39),Vector3(.92,.16,.3),"242c30")
        box(root,Vector3(s*.071,0.,0.),Vector3(.015,1.8,1.32),"e05a21",.66)
        box(root,Vector3(s*.085,0.,0.),Vector3(.02,.83,.83),"2a3236").rotation.x=PI*.25
        box(root,Vector3(s*.102,0.,0.),Vector3(.02,.585,.585),"ffefc9",.95).rotation.x=PI*.25
        box(root,Vector3(s*.119,0.,0.),Vector3(.02,.28,.28),"24272c").rotation.x=PI*.25
        for j in plates.size()+1:
            box(root,Vector3(s*.102,.746,(j-plates.size()*.5)*.15),Vector3(.02,.124,.073),"fff0d7",.95)
    plates.append({"node":root,"hp":Training.target_hp,"time":0.,"bounds":root.transform*back.get_aabb().grow(.006),"center":p})

func reset():
    guidance.clear()
    sent={}
    sent_at=-10.
    if duel:
        world.rig.armor.reset()
        if world.rig.feedback:world.rig.feedback.stage.impacts.reset()
        sandbox.prepare_reset()
    outcome=""
    ended_at=-1.
    received=0
    incoming.clear()
    records.clear()
    damage_arcs.clear()
    last_damage=0.
    last_hp=0.
    last_dead=false
    last_id=-1
    for op in guards:op.restore()
    kills=0
    hits=0
    feedback=0.
    sight_timer=0.
    targets=walkers if mobile else plates
    for t in plates:t.node.visible=not mobile
    for t in walkers:
        clear_wreck(t)
        t.node.visible=mobile
    for t in targets:
        t.time=0.
        if not duel:t.hp=Training.target_hp
        if mobile:
            t.seen=false
            if duel:
                var op=guards[targets.find(t)]
                op.restart()
                t.node.armor.reset()
                t.disabled=false
                t.behavior=0 if lab else 2
                t.fatal={}
                op.custom_route=false
                if lab:test_target(op)
                t.center=t.node.frame.global_position
            else:respawn(t,true)
    if duel:sandbox.finish_change()

func clear_wreck(t:Dictionary):
    if t.wreck:
        t.wreck.retire()
        t.wreck=null

func pause_wrecks(value:bool):
    guidance.effects.set_paused(value or outcome!="")
    for t in walkers:
        if t.wreck:t.wreck.pause_physics(value)

func respawn(t:Dictionary,initial:bool):
    clear_wreck(t)
    var bot=t.node
    var start:int=0 if initial else bot.waypoint
    for j in bot.path_points.size():
        var i:int=(start+j)%bot.path_points.size()
        if bot.path_points[i].distance_to(world.rig.position)<6.:continue
        bot.spawn(i,initial)
        t.center=bot.frame.global_position
        t.hp=Training.target_hp
        t.time=0.
        return
    bot.hide()
    t.time=.5

func contact_shadows():
    var steps:=PackedVector4Array()
    if mobile:
        for t in walkers:
            if t.wreck:
                for key in ["R_Foot","L_Foot"]:
                    var foot:RigidBody3D=t.wreck.bodies[key]
                    var v:=foot.to_global(Vector3(.235,-.333,0.))
                    var axis:=foot.global_basis.x
                    steps.append(Vector4(v.x,v.z,atan2(axis.z,axis.x),1.-smoothstep(.01,.23,absf(v.y))))
                continue
            if not t.node.visible:continue
            var bot=t.node
            for i in 2:
                steps.append(Vector4(bot.plant[i*2],bot.tracks[i],bot.angles[i],bot.plant[i*2+1]))
    var count:=mini(steps.size(),6)
    steps.resize(6)
    for road in (world.roads if yard else [world.paving]):
        road.set_shader_parameter("patrol_feet",steps)
        road.set_shader_parameter("patrol_count",count)

func tick(dt:float):
    if duel:
        if outcome=="":
            world.rig.armor.tick(dt)
            for machine in walkers:
                if not machine.disabled:machine.node.armor.tick(dt)
        pilot_bounds=AABB(world.rig.global_position,Vector3.ZERO)
        for part in pilot_parts:
            pilot_bounds=pilot_bounds.merge(part[0].global_transform*part[1])
        for i in range(damage_arcs.size()-1,-1,-1):
            damage_arcs[i].ttl-=dt
            if damage_arcs[i].ttl<=0.:damage_arcs.remove_at(i)
    feedback=maxf(0.,feedback-dt)
    sight_timer-=dt
    var check_sight:=sight_timer<=0.
    if check_sight:sight_timer=.08
    for t in targets:
        if mobile and t.wreck:
            t.wreck.refresh()
            continue
        if duel and outcome!="":continue
        if t.time>0.:
            t.time=maxf(0.,t.time-dt)
            if t.time>0.:continue
            if mobile:
                respawn(t,false)
                if t.time>0.:continue
            else:t.hp=Training.target_hp
        if mobile:
            if not duel or (not t.disabled and t.behavior!=0):
                t.node.move_patrol(dt)
            else:t.node.refresh_bounds()
            t.center=t.node.frame.global_position
            if check_sight:
                var p:Vector3=world.cam.global_position
                var v:Vector3=t.center-p
                t.seen=world.cam.is_position_in_frustum(t.center) and not scenery(p,v.normalized(),v.length()).hit
                if duel and t.seen:
                    t.seen=ray(p,v.normalized(),v.length()).get("debris",-1)<0
        else:
            var near:Vector3=world.rig.position-t.center
            near.y=0.
            t.node.visible=near.length()>4.6
    if duel:
        for op in guards:
            var t:Dictionary=walkers[op.idx]
            if not t.disabled and dt>0.:
                if t.behavior==2 and not world.rig.armor.inactive():
                    op.think(world.cannon.clock,dt)
                elif t.behavior==1:
                    op.order()
                    op.phase="移动靶"
                else:op.axes=Vector2.ZERO
                op.rig.refresh_bounds()
            op.fx.tick(dt)
    contact_shadows()

# Enemy volleys are traced before either side takes damage. Resolve once per frame.
func resolve():
    if not duel or outcome!="":return
    for h in incoming:
        for op in guards:
            if op.idx!=h.source and op.rig.visible:op.alerted=true
        if h.id==PLAYER:
            var source=h.get("weapon_cfg",guards[h.source].cfg)
            var result:=resolve_hit(world.rig,pilot_parts,h,h.dir,h.get("proof",proof),source)
            if result.is_empty():continue
            h.report=result
            guidance.sync_stores(world.cannon)
            if h.report.pen>0.:
                received+=1
                # A straight vertical strike has no horizontal incoming bearing.
                if Vector2(h.dir.x,h.dir.z).length_squared()>.0001:
                    var angle:=atan2(-h.dir.z,-h.dir.x)
                    for j in range(damage_arcs.size()-1,-1,-1):
                        if absf(angle_difference(angle,damage_arcs[j].angle))<.3:damage_arcs.remove_at(j)
                    damage_arcs.append({"angle":angle,"ttl":rules.incoming_duration})
                world.rig.feedback.stage.impacts.accept(world.rig,h.report,h,source.metal_hit)
        elif h.has("debris"):
            walkers[h.debris].wreck.push(h,h.dir)
        record(h)
    incoming.clear()
    var dirty:=false
    for t in walkers:
        if t.disabled or not t.node.armor.inactive():continue
        if not dirty:sandbox.before_change()
        dirty=true
        sandbox.collapse(t)
    if dirty:sandbox.finish_change()
    if world.rig.armor.inactive():
        world.rig.drive=Vector3.ZERO
        world.rig.turn_rate=0.
        world.cannon.release_triggers()

func record(h:Dictionary):
    if records.size()>=256:records.pop_front()
    records.append({"time":world.cannon.clock,"source":h.source,"side":h.get("source_side",""),"from":h.start,"to":h.point,"id":h.id,"report":h.get("report",{})})

func scenery(start:Vector3,dir:Vector3,length:float)->Dictionary:
    var finish:=start+dir*length
    var normal:=-dir
    var found:=false
    for entry in surfaces:
        if not entry[0].visible:continue
        var bounds:AABB=entry[1]
        if not bounds.has_point(start) and bounds.intersects_segment(start,finish)==null:continue
        var mesh:TriangleMesh=entry[2]
        var h:=mesh.intersect_segment(start,finish)
        if h.is_empty():continue
        finish=h.position
        normal=h.normal
        found=true
    return {"point":finish,"distance":finish.distance_to(start),"id":-1,"hit":found,"normal":normal}

func ray(start:Vector3,dir:Vector3,length:float,shooter:=-1)->Dictionary:
    var result:=scenery(start,dir,length)
    for i in targets.size():
        if i==shooter:continue
        var t:Dictionary=targets[i]
        # Most sight and ballistic segments miss every unit. Reject them
        # here without allocating an empty hit Dictionary per candidate.
        # The unchanged mesh trace still resolves all positive broad checks.
        if mobile and t.wreck:
            var debris:AABB=t.wreck.bounds
            if not debris.has_point(start) and debris.intersects_segment(start,result.point)==null:continue
            var metal:Dictionary=t.wreck.trace(start,result.point)
            if not metal.is_empty():
                result.merge(metal,true)
                result.hit=true
                result.id=-1
                result.distance=start.distance_to(result.point)
                result.debris=i
            continue
        if not t.node.visible:continue
        if mobile:
            var bounds:AABB=t.node.bounds
            if not bounds.has_point(start) and bounds.intersects_segment(start,result.point)==null:continue
            var h:Dictionary=t.node.trace(start,result.point)
            if h.is_empty():continue
            result.point=h.point
            result.normal=h.normal
            result.piece=h.piece
        else:
            var contact=t.bounds.intersects_segment(start,result.point)
            if contact==null:continue
            result.point=contact
            result.normal=-dir
        result.erase("debris")
        result.id=i
        result.hit=true
        result.distance=start.distance_to(result.point)
    if duel and shooter>=0 and not shared_roster:
        var body:=Trace.cast(pilot_bounds,pilot_parts,start,result.point)
        if not body.is_empty():
            result.erase("debris")
            result.merge(body,true)
            result.id=PLAYER
            result.hit=true
            result.distance=start.distance_to(result.point)
    # Trace up to the nearest existing hit. A wall, wreck or walker in
    # front of the truck must stop sight, targeting and shells alike.
    if convoy:
        var cargo:Dictionary=convoy.trace(start,result.point)
        if not cargo.is_empty():
            result.erase("debris")
            result.merge(cargo,true)
            result.id=CONVOY
            result.hit=true
            result.convoy=true
            result.distance=start.distance_to(result.point)
    return result

# A single detonation can reach several targets. Share only the selected
# victim's index and score, never a live actor or a parent shot reference.
func land_round(h:Dictionary,cfg,dir:Vector3):
    var ammo=cfg.cartridge(h.get("proof",false))
    if not ammo.high_explosive or not duel or not h.hit:
        if h.source>=0:incoming.append(h)
        else:strike(h,cfg,dir)
        return
    var impacts:=[h]
    h.burst_group={"index":-1,"rank":-1,"count":0}
    var origin:Vector3=h.point
    var normal:Vector3=h.normal
    if normal.dot(dir)>0.:normal=-normal
    origin+=normal.normalized()*.018
    if not shared_roster and h.source>=0:
        if h.id!=PLAYER and pilot_bounds.grow(ammo.blast_radius).has_point(origin):
            impacts.append(_splash(h,origin,PLAYER))
    else:
        for i in walkers.size():
            if i==h.id or i==h.source:continue
            var unit=walkers[i]
            if unit.disabled or not unit.node.visible:continue
            if shared_roster and unit.team==walkers[h.source].team:continue
            if unit.node.bounds.grow(ammo.blast_radius).has_point(origin):
                impacts.append(_splash(h,origin,i))
    if h.source>=0:incoming.append_array(impacts)
    else:
        for item in impacts:strike(item,cfg,dir)
        for item in impacts:
            if item.has("report") and primary_effect(item):_range_result(item)

func _splash(h:Dictionary,origin:Vector3,index:int)->Dictionary:
    var wave=h.duplicate()
    wave.erase("convoy")
    wave.erase("debris")
    wave.id=index
    wave.blast_origin=origin
    return wave

func rate_effect(h:Dictionary,bot):
    if not h.has("burst_group"):return
    var group:Dictionary=h.burst_group
    group.count+=1
    var rank:=0 if h.has("blast_origin") else 1
    for event in h.report.events:
        if event.after>event.before:rank+=12 if bot.armor.broken(event.id) else 2
    if bot.armor.inactive():rank+=1000
    if rank>group.rank:
        group.rank=rank
        group.index=h.id

func primary_effect(h:Dictionary)->bool:
    return not h.has("burst_group") or h.burst_group.index==h.id

func _clear_for_blast(a:Vector3,b:Vector3,target:int)->bool:
    # The victim's own triangles are tested by Fragments. The shared ray
    # additionally blocks blast behind the world, other walkers and wrecks.
    var length:=a.distance_to(b)
    if length<.005:return true
    return not ray(a,a.direction_to(b),length-.003,target).hit

func resolve_hit(bot,parts:Array,h:Dictionary,dir:Vector3,calibrated:bool,cfg)->Dictionary:
    # Triangles are intersected in world space. Plates, partitions, optics,
    # internal modules and fragments share one local frame at impact.
    var frame:Transform3D=bot.armor_frame().global_transform
    if not cfg.cartridge(calibrated).high_explosive:
        return bot.armor.shoot(frame,h,dir,calibrated,cfg)
    var clear_path:=_clear_for_blast.bind(h.id)
    if h.has("blast_origin"):
        var report:Dictionary=bot.armor.blast(frame,h.blast_origin,parts,cfg,clear_path,h.distance,calibrated)
        if not report.is_empty():
            h.piece=report.events[0].id
            h.point=frame*report.entry
            h.dir=(frame.basis*report.direction).normalized()
            h.normal=-h.dir
            report.source_side=h.get("source_side","")
        return report
    # Never retain a live scene, triangle list or callable on the shot record.
    var direct:=h.duplicate()
    direct.blast_parts=parts
    direct.blast_clear=clear_path
    return bot.armor.shoot(frame,direct,dir,calibrated,cfg)

func _range_result(h:Dictionary):
    var bot=targets[h.id].node
    sent=h.report
    # The range marker for a leg hit must not follow a traversing cabin.
    var piece:String=h.piece
    if piece in ["L","R","Saddle","Frame"] or piece.begins_with("L_") or piece.begins_with("R_"):
        sent.saddle_entry=bot.frame.to_local(h.point)
    sent_at=world.cannon.clock
    if h.get("source",-1)==-1 and world.captured:
        world.cannon.overlay.show_hit(bot,h,sent,sent.number)
    last_pos=h.point
    last_id=h.id
    last_dead=bot.armor.inactive()
    sandbox.focus=h.id
    hits+=1
    feedback=.54

func strike(h:Dictionary,cfg,dir:=Vector3.ZERO):
    if h.has("debris"):
        var wreck=walkers[h.debris].wreck
        if wreck:wreck.push(h,dir)
        if duel:sandbox.focus=h.debris
        return
    if duel:
        if h.id>=0 and not targets[h.id].disabled:
            var bot=targets[h.id].node
            var report:=resolve_hit(bot,bot.surfaces,h,dir,h.get("proof",proof),cfg)
            if report.is_empty():return
            guidance.sync_stores(guards[h.id])
            report.target=h.id
            report.number=targets[h.id].number
            h.report=report
            if bot.armor.inactive():targets[h.id].fatal={"piece":h.piece,"point":h.point,"dir":h.get("dir",dir)}
            if h.has("burst_group"):rate_effect(h,bot)
            else:_range_result(h)
        if h.has("source"):record(h)
        return
    if h.id<0:return
    var n:float=Training.hit_loss(h.distance,cfg.maximum_range)
    if n<=0.:return
    var t:Dictionary=targets[h.id]
    t.hp=maxf(t.hp-n,0.)
    hits+=1
    last_id=h.id
    last_pos=h.point if mobile else t.center
    last_damage=n
    last_hp=t.hp
    last_dead=t.hp<=.0001
    feedback=.54
    if last_dead:
        kills+=1
        if mobile:
            t.seen=false
            t.wreck=Wreck.new()
            add_child(t.wreck)
            t.wreck.setup(t.node,hull_shapes,h,dir)
        t.node.hide()
        t.time=0. if mobile else Training.respawn_seconds
        if mobile:contact_shadows()
