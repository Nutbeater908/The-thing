extends Node3D
## R04 side station. All angles use the driver's frame (right and up positive).
## Art is authored +X forward, +Y up, +Z right. Mirror only the physical assembly.
@export var gun_scene:PackedScene
@export var action:StringName
@export var missile_mode:=false
@export var t73_mode:=false
const T73=preload("t73/station.gd")
var t73:T73
const MAT=preload("alloy.gdshader")
const Art=preload("r04/surfaces.gd")
const Stores=preload("ss11/surfaces.gd")
const AZ:=Vector3(.331,.216,1.094)
const EL:=Vector3(.322,.216,1.094)
const M:=Vector3(.348,.337,1.139)
const TIP:=Vector3(3.23572,.302014,0.)
const BORE_OFFSET:=.045
const HEIGHT:=.423014
const SOCKET:=Vector3(.234,.130,.669)
const PIN:=Vector3(.341,.171,1.328)
const CLEAT:=Vector3(.522,.298,1.307)
const BELT_START:=.78943
const BELT_SPAN:=.23956
const EXTENSION:=.040

var side:String="R"
var hand:=1.
var PIVOT:Vector3=AZ
var yaw:Node3D
var pitch:Node3D
var carriage:MeshInstance3D
var receiver:MeshInstance3D
var outlet:MeshInstance3D
var anim:AnimationPlayer
var case_node:MeshInstance3D
var feed:Array=[]
var last_phase:=-1.
var alloy:=ShaderMaterial.new()
var yaw_deg:=0.
var pitch_deg:=0.
var carrier:Node3D
var profile
var stage:Node3D
var rod:MeshInstance3D
var belt:ShaderMaterial
var anchor:=Vector3.ZERO
var stores:Array[MeshInstance3D]=[]
var store_mask:=3

func _handed(p:Vector3)->Vector3:
    return Vector3(p.x,p.y,p.z*hand)

func _set_side(slot:String):
    assert(slot in ["R","L"])
    side=slot
    hand=1. if side=="R" else -1.

func setup(rig,weather:int,config,slot:String="R"):
    carrier=rig
    profile=config
    _set_side(slot)
    rig.cabin.add_child(self)
    anchor=_handed(SOCKET)
    var socket=rig.Catalog.cabin.right_mount if side=="R" else rig.Catalog.cabin.left_mount
    if socket and not rig.has_meta("station_adapter"):anchor=socket.position*rig.model_scale
    position=anchor if rig.has_meta("station_adapter") else anchor-rig.cabin.position
    # Translate the entire local frame, including belt, moving pivots and bore.
    # The adapter operates on the station's runtime profile only.
    var adapter=rig.get_meta("station_adapter") if rig.has_meta("station_adapter") else null
    if adapter:
        position+=adapter.offset(side)
        adapter.tune(config,side)
    build(weather,not rig.is_yard)
    if adapter:adapter.fit(self,side,missile_mode or t73_mode)
    rig.inks.append(alloy)
    if belt:rig.inks.append(belt)

# The bay bakes the neutral pose in frame space. Its own socket transform is
# applied later when the cached group is docked or displayed as a drag ghost.
func preview(host:Node3D,slot:String="R",scale_factor:float=1.):
    _set_side(slot)
    host.add_child(self)
    scale=Vector3.ONE*scale_factor
    build(1,true)
    return self

func _surface(key:String,parent:Node3D)->MeshInstance3D:
    var ob:=MeshInstance3D.new()
    ob.name="R04_"+key
    ob.mesh=Art.meshes()[key]
    parent.add_child(ob)
    return ob

func build(weather:int,proof:bool):
    assert(not stage)
    PIVOT=_handed(AZ)-anchor
    stage=Node3D.new()
    stage.name=("R05_" if t73_mode else "R04_")+side
    add_child(stage)
    stage.transform=Transform3D(Basis.IDENTITY.scaled(Vector3(1.,1.,hand)),-anchor)
    if not t73_mode:_surface("root",stage)
    yaw=_surface("yaw",stage)
    if t73_mode:
        pitch=Node3D.new()
        pitch.name="R05_pitch"
        yaw.add_child(pitch)
    else:
        pitch=_surface("pitch",yaw)
    rod=_surface("link",yaw)
    if t73_mode:
        t73=T73.new()
        t73.install(self)
        alloy.shader=MAT
        alloy.set_shader_parameter("proof",proof)
        alloy.set_shader_parameter("weather",weather)
        for ob in find_children("*","MeshInstance3D",true,false):
            ob.layers=4
            ob.material_override=alloy
        pose(0.,0.,1.)
        return
    if missile_mode:
        _stack(weather,proof)
        return
    outlet=_surface("port",stage)
    var strip:=_surface("strip",stage)
    # Reuse the real bolt, recoil, ejection and belt-cycle keyframes. Replace
    # the rendered geometry with the approved R04 receiver and moving groups.
    var gun=gun_scene.instantiate()
    pitch.add_child(gun)
    gun.position=M
    receiver=gun.find_child("B8B_Root",true,false)
    if gun.name=="B8B_Root":receiver=gun
    receiver.mesh=Art.meshes().receiver
    carriage=gun.find_child("B8B_Carriage",true,false)
    carriage.mesh=Art.meshes().gun
    gun.find_child("B8B_Bolt",true,false).mesh=Art.meshes().bolt
    case_node=gun.find_child("PH_Case",true,false)
    anim=gun.find_child("AnimationPlayer",true,false)
    anim.play(action)
    anim.pause()
    anim.seek(0.,true)
    for i in 7:
        var src=gun.find_child("B8B_Link_0"+str(i),true,false)
        var cartridge=gun.find_child("PH_Round_0"+str(i),true,false)
        src.hide()
        cartridge.hide()
        # The first three links of the original long belt sit behind the
        # cabin wall. A visible cell includes the brass and its clip.
        if i>=3:feed.append([src,_surface("linkcell",stage)])
    alloy.shader=MAT
    alloy.set_shader_parameter("proof",proof)
    alloy.set_shader_parameter("weather",weather)
    for ob in find_children("*","MeshInstance3D",true,false):
        ob.layers=4
        ob.material_override=alloy
    belt=Art.flexible_alloy(alloy)
    strip.material_override=belt
    strip.extra_cull_margin=.6
    pose(0.,0.,0.)

func _stack(weather:int,proof:bool):
    var parts:=Stores.meshes()
    carriage=MeshInstance3D.new()
    carriage.name="SS11_Harness"
    carriage.mesh=parts.Harness
    pitch.add_child(carriage)
    for i in 2:
        var body:=MeshInstance3D.new()
        body.name="SS11_"+Stores.SKINS[i]
        body.mesh=parts[Stores.SKINS[i]]
        body.position=Stores.center(i)
        carriage.add_child(body)
        stores.append(body)
    set_stores(store_mask)
    alloy.shader=MAT
    Stores.paint(alloy)
    alloy.set_shader_parameter("proof",proof)
    alloy.set_shader_parameter("weather",weather)
    for ob in find_children("*","MeshInstance3D",true,false):
        ob.layers=4
        ob.material_override=alloy
    pose(0.,0.,0.)

func set_t73_state(remaining:int,phase:float):
    if t73:t73.sync(remaining,phase)

func set_stores(mask:int):
    store_mask=mask & 3
    for i in stores.size():
        stores[i].visible=(store_mask & (1<<i))!=0

func cockpit_pieces(layer:int)->Array:
    carriage.layers=layer
    var list:=[carriage]
    for ob in stores:
        ob.layers=layer
        list.append(ob)
    return list

func active_store()->int:
    return 1 if store_mask==2 else 0

func missile_origin(index:int)->Vector3:
    return stores[index].global_position

func missile_visual(index:int)->Node3D:
    var part:=MeshInstance3D.new()
    part.name="SS11_Flight"
    part.mesh=stores[index].mesh
    part.material_override=alloy
    return part

# Debris uses one cheap oriented box per remaining mesh, while hits still
# intersect the exact visible triangles via ballistic_parts().
func attach_wreck_shapes(parent:RigidBody3D):
    for pair in ballistic_parts():
        var ob:MeshInstance3D=pair[0]
        if not ob.visible:continue
        var box:=ob.get_aabb()
        var shape:=BoxShape3D.new()
        shape.size=box.size
        var collider:=CollisionShape3D.new()
        collider.shape=shape
        parent.add_child(collider)
        var b:=ob.global_basis.orthonormalized()
        if b.determinant()<0.:b.z=-b.z
        collider.global_transform=Transform3D(b,ob.to_global(box.get_center()))

static func _about(point:Vector3,axis:Vector3,radians:float)->Transform3D:
    var b:=Basis(axis,radians)
    return Transform3D(b,point-b*point)

func _link():
    # Follow both clevis pins; stretch only along the rod's local axis.
    var from:=Vector2(CLEAT.x-PIN.x,CLEAT.y-PIN.y)
    var moved:Vector3=pitch.transform*CLEAT-PIN
    var to:=Vector2(moved.x,moved.y)
    var b:=Basis(Vector3.BACK,to.angle())*Basis.from_scale(Vector3(to.length()/from.length(),1.,1.))*Basis(Vector3.BACK,-from.angle())
    rod.transform=Transform3D(b,PIN-b*PIN)

func pose(y:float,p:float,phase:float):
    if phase==last_phase and yaw_deg==y and pitch_deg==p:return
    yaw_deg=y
    pitch_deg=p
    yaw.transform=_about(AZ,Vector3.UP,-deg_to_rad(y*hand))
    pitch.transform=_about(EL,Vector3.BACK,deg_to_rad(p))
    _link()
    if missile_mode or t73_mode:
        last_phase=phase
        return
    if phase!=last_phase:
        anim.seek(phase*2.,true)
        last_phase=phase
    var end:=yaw.transform*pitch.transform
    end.origin+=end.basis*carriage.position
    belt.set_shader_parameter("belt_end",end)
    var q:=end.basis.get_rotation_quaternion()
    for pair in feed:
        var src:Node3D=pair[0]
        var cell:MeshInstance3D=pair[1]
        var start:=M+src.position
        start.x=M.x+.16244952
        start.z-=EXTENSION
        var k:=clampf((start.z-BELT_START)/BELT_SPAN,0.,1.)
        var dst:=end*(start+Vector3.BACK*EXTENSION)
        var b:=Basis(Quaternion.IDENTITY.slerp(q,k))*src.basis
        # Keep the incoming round inside the feed port until its predecessor leaves.
        var enter:=smoothstep(.817,.851,start.z)
        cell.transform=Transform3D(b.scaled(Vector3.ONE*maxf(.06,enter)),start.lerp(dst,k))

func muzzle()->Vector3:
    if t73_mode:return carriage.to_global(T73.MUZZLE)
    if missile_mode:return missile_origin(active_store())+line()*Stores.layout.len*.5
    return carriage.to_global(TIP)
func line()->Vector3:return carriage.global_basis.x.normalized()
func breech()->Vector3:
    if t73_mode:return carriage.to_global(T73.BREECH)
    if missile_mode:return missile_origin(active_store())-line()*Stores.layout.len*.5
    return carriage.to_global(Vector3(-.36,TIP.y,0.))

# Solve about the two actual pivots. The bore is offset from both; aiming
# directly from either hinge gives a visible miss on nearby common targets.
func desired(point:Vector3)->Vector2:
    var d:=to_local(point)-PIVOT
    if carrier and profile.stabilization<1.:
        var heading_frame:=Basis(Vector3.UP,carrier.cabin_heading())*(point-to_global(PIVOT))
        d=heading_frame.lerp(d,profile.stabilization)
    var flat:=Vector2(d.x,d.z).length()
    var off:float=(Stores.layout.z-AZ.z if missile_mode else BORE_OFFSET)*hand
    if t73_mode:off=(T73.BORE.z+T73.REACH-AZ.z)*hand
    var need:=wrapf(atan2(d.z,d.x)-asin(clampf(off/maxf(flat,.00001),-1.,1.)),-PI,PI)
    var inward:=10. if not profile else float(profile.inward)
    var outward:=8. if not profile else float(profile.outward)
    var h:=clampf(need*hand,-deg_to_rad(inward),deg_to_rad(outward))*hand
    var run:=AZ.x-EL.x+(d.x+off*sin(h))/cos(h)
    var offset:=Stores.center(active_store()).y-EL.y if missile_mode else HEIGHT
    if t73_mode:offset=T73.BORE.y-EL.y
    var high:=atan2(d.y,run)-asin(clampf(offset/maxf(Vector2(run,d.y).length(),.00001),-1.,1.))
    return Vector2(rad_to_deg(need),rad_to_deg(high))

# The moving shell and stationary receiver are hittable. Structural brackets
# and cosmetic parts keep the pre-existing rule of not intercepting a hit.
func ballistic_parts()->Array:
    var gun:="GUN" if side=="R" else "GUN_L"
    if missile_mode:return [[carriage,gun],[stores[0],gun+"_M0"],[stores[1],gun+"_M1"]]
    var links:="BELT" if side=="R" else "BELT_L"
    if t73:return t73.parts(gun,links)
    var parts:Array=[[carriage,gun],[receiver,gun],[outlet,links]]
    for pair in feed:parts.append([pair[1],links])
    return parts
