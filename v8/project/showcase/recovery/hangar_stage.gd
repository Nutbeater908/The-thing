extends Node3D
signal viewpoint_changed
## One workshop, one mesh cache, one camera. Assembly coordinates are in bay units.
const Foundry=preload("../bay/foundry/stage.gd")
const Fit=preload("../bay/fit.gd")
const U=Foundry.U
const BEDS=[0.,12.,-12.]
var workshop=Foundry.new()
var parts=preload("../bay/parts.gd").new()
var camera:=Camera3D.new()
var rigs:Array[Node3D]=[]
var fits:Array=[]
var components:Array[Dictionary]=[]
var target:=Vector3.ZERO
var azimuth:=.68
var pitch:=.19
var distance:=10.6
var wide:=true
var unobstructed:=false
var flight:Tween
var destination:Dictionary={}
var trial:Node3D
var trial_parts:Dictionary={}
var trial_index:=-1
var trial_slot:=""
var trial_id:=""
var trial_fit

func setup(ledger):
    camera.far=340.
    camera.near=.08
    camera.fov=35.
    add_child(camera)
    camera.make_current()
    add_child(workshop)
    parts.stage=workshop
    parts.quality=2
    parts.cache_weapons(self)
    for unit in ledger.fleet:
        _mount(unit)
    workshop.contacts(fits[0].state)
    var beds:=Vector2.ZERO
    for i in [1,2]:
        if fits[i].state.has("L") and fits[i].state.has("R"):beds[i-1]=1.
        var z:float=BEDS[i]
        workshop.spot(Vector3(-3.,7.,z-3.),Vector3(0,2.6,z),"b6daff",25.,33.,10.)
        workshop.spot(Vector3(3.,5.7,z+3.4),Vector3(0,2.5,z),"fff1d7",19. if i==1 else 32.,36.,10.)
        if i==2:
            workshop.spot(Vector3(1.6,2.6,z+3.9),Vector3(0,1.3,z),"b4dbff",6.,39.,6.)
    workshop.walls.set_shader_parameter("wing_beds",beds)
    overview(false)

func _mount(unit:Dictionary):
    var rig:=Node3D.new()
    rig.name="Unit_%02d"%(unit.id+1)
    rig.position.z=BEDS[unit.id]/U
    add_child(rig)
    rigs.append(rig)
    var fit=Fit.new()
    components.append(_build(rig,fit,unit.slots))
    fits.append(fit)

func _build(rig:Node3D,fit,slots:Dictionary)->Dictionary:
    fit.state={}
    fit.reinforced=slots.armor=="reinforced"
    var nodes:Dictionary={}
    for slot in ["cab","bed","L","R",Fit.LEFT,Fit.RIGHT]:
        var id:String=slots.get(slot,"")
        if id.is_empty():continue
        var link:String="" if slot=="cab" else Fit.PORTS[slot].parent
        if link!="" and not nodes.has(link):continue
        var part:Node3D=parts.make(id,slot,0)
        part.set_meta("part_id",id)
        if link=="":
            rig.add_child(part)
        else:
            nodes[link].get_node("Socket_"+slot).add_child(part)
            part.transform=Fit.FLIP*Fit.PLUG.affine_inverse()
        nodes[slot]=part
        fit.state[slot]={"part":id,"socket":slot,"parent":link,"pitch":0}
    parts.seat(rig,fit.state)
    preload("../livery/wardrobe.gd").apply_kit(get_window(),nodes)
    return nodes

# Candidate parts live on a disposable rig with the same plug transforms as
# the mounted machine. Its mesh buffers are shared, its paint is private.
func preview(unit:Dictionary,slot:String,id:String,original:bool,reframe:bool):
    clear_preview()
    wide=false
    trial_index=unit.id
    trial_slot=slot
    trial_id=unit.slots[slot] if original else id
    var slots:Dictionary=unit.slots.duplicate()
    slots[slot]=trial_id
    trial=Node3D.new()
    trial.name="SupplyTrial"
    add_child(trial)
    trial.position=rigs[trial_index].position
    trial_fit=Fit.new()
    trial_parts=_build(trial,trial_fit,slots)
    rigs[trial_index].hide()
    var part:Node3D=trial_parts.get("cab" if slot=="armor" else slot)
    if part and slot=="armor" and trial_id!="":
        _paint_armor(part,trial_id)
    elif part and not original:
        part.get_meta("paint").set_shader_parameter("highlight",.62)
    if reframe:inspect_trial()
    else:viewpoint_changed.emit()

func _paint_armor(cabin:Node3D,id:String):
    # The same 12 plate equations and millimetre palette as the inspection UI.
    var resolved=trial_fit.resolve()
    resolved.armor=Fit.Catalog.find(id)
    var analysis=preload("../inspection/model.gd").new()
    analysis.armor=preload("../combat/armor.gd").new(resolved)
    analysis.root=Node3D.new()
    analysis.root.scale=Vector3.ONE/U
    cabin.add_child(analysis.root)
    for body in cabin.get_children():
        if body is MeshInstance3D:
            body.material_override=analysis.plate_material(body,"Welded","main")

func inspect_trial():
    if not trial:return
    var focus_slot:="cab" if trial_slot=="armor" else trial_slot
    var part:Node3D=trial_parts.get(focus_slot)
    if not part:
        focus(trial_index)
        return
    var bounds:AABB=parts.bounds(part)
    var at:Vector3=workshop.room.to_local(bounds.get_center())
    var angle:=.62
    var tilt:=.15
    var span:=6.8
    match trial_slot:
        "weapon_l","weapon_r":
            angle=PI-.37 if trial_slot==Fit.LEFT else .37
            tilt=.17
            span=maxf(6.5,bounds.size.x*U*2.04)
        "armor":
            angle=1.04
            tilt=.25
            span=6.5
        "bed":
            tilt=-.095
            span=5.4
        "L","R":
            angle=2.53 if trial_slot=="L" else .60
            span=7.95
    fly(at,angle,tilt,span,true)

func clear_preview():
    if not trial:return
    rigs[trial_index].show()
    trial.free()
    trial=null
    trial_parts.clear()
    trial_fit=null
    trial_index=-1
    trial_slot=""
    trial_id=""
    viewpoint_changed.emit()

func overview(animate:=true):
    wide=true
    fly(Vector3(.1,2.34,2.9),.57,.25,31.5,animate)

func focus(index:int,animate:=true):
    wide=false
    fly(Vector3(.32,2.39,BEDS[index]),.68,.19,11.35,animate)

func save_view()->Dictionary:
    # Entering the shop while the camera is moving should resume that flight.
    var moving:=is_instance_valid(flight) and flight.is_running()
    return {"target":target,"azimuth":azimuth,"pitch":pitch,"distance":distance,
        "wide":wide,"unobstructed":unobstructed,"destination":destination if moving else {}}

func restore_view(state:Dictionary):
    if is_instance_valid(flight):flight.kill()
    target=state.target
    azimuth=state.azimuth
    pitch=state.pitch
    distance=state.distance
    wide=state.wide
    unobstructed=state.unobstructed
    place()
    var pending:Dictionary=state.destination
    if not pending.is_empty():
        fly(pending.center,pending.yaw,pending.tilt,pending.span,true)

func fly(p:Vector3,yaw:float,tilt:float,span:float,animate:bool):
    if flight:flight.kill()
    destination={"center":p,"yaw":yaw,"tilt":tilt,"span":span}
    var start:=target
    var prev:=Vector3(azimuth,pitch,distance)
    var arc:=minf(9.,absf(start.z-p.z)*.45)
    var apply:=func(t:float):
        target=start.lerp(p,t)
        azimuth=lerp_angle(prev.x,yaw,t)
        pitch=lerpf(prev.y,tilt,t)+sin(t*PI)*.075
        distance=lerpf(prev.z,span,t)+sin(t*PI)*arc
        place()
    if animate:
        flight=create_tween().set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
        flight.tween_method(apply,0.,1.,.54+arc*.035)
    else:apply.call(1.)

func orbit(motion:Vector2):
    if flight and flight.is_running():return
    azimuth=wrapf(azimuth-motion.x*.006,-PI,PI)
    if wide:azimuth=clampf(azimuth,.46,.73)
    var low:float=.14 if wide else (-.14 if trial_slot=="bed" else .015)
    pitch=clampf(pitch+motion.y*.005,low,.34 if wide else .79)
    place()

func zoom(direction:int):
    if flight and flight.is_running():return
    distance=clampf(distance*pow(1.12,direction),19. if wide else 4.,31.5 if wide else 13.)
    place()

func place():
    var p:Vector3=workshop.world_at(target)
    # Frame the work floor itself when there are no side cabinets. Prevent
    # oblique inspection views from travelling inside a neighbouring rig.
    var aspect:=float(get_viewport().size.x)/maxf(1.,get_viewport().size.y)
    var long_shot:=smoothstep(12.,27.,distance)
    var lens:=lerpf(35.,23. if unobstructed else 35.,long_shot)
    camera.fov=rad_to_deg(2.*atan(tan(deg_to_rad(lens)*.5)*1.777778/aspect))
    var radius:=distance
    if not wide and absf(sin(azimuth))<.46:
        radius=lerpf(minf(radius,9.1),radius,smoothstep(.25,.46,absf(sin(azimuth))))
    camera.position=p+Vector3(sin(azimuth)*cos(pitch),sin(pitch),cos(azimuth)*cos(pitch))*radius/U
    camera.look_at(p)
    workshop.walls.set_shader_parameter("inspection_z",target.z)
    workshop.walls.set_shader_parameter("eye_position",camera.global_position)
    var axis:Vector3=workshop.room.to_local(camera.global_position)-target
    for item in workshop.signs:
        item.visible=(item.position-target).dot(axis.normalized())<=2.95
    viewpoint_changed.emit()

func bay_mark(i:int)->Vector2:
    var ground:=rigs[i].position+Vector3(.1,-6.53,0)
    if camera.is_position_behind(ground):return Vector2(-1,-1)
    return camera.unproject_position(ground)/Vector2(get_viewport().size)

func pick(screen_uv:Vector2)->int:
    var pixel:Vector2=screen_uv*Vector2(get_viewport().size)
    var order:=range(rigs.size())
    order.sort_custom(func(a,b):return camera.position.distance_squared_to(rigs[a].position)<camera.position.distance_squared_to(rigs[b].position))
    for i in order:
        if parts.pick(components[i],camera,pixel)!="":return i
    return -1
