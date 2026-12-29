extends RefCounted
## The carrier provides the bearing. Each installed leg supplies its own
## moving surfaces, linkage lengths, ram travel and footprint. No donor
## walker is spawned. Left and right plugs in leg_pair use UI order.
const M1="generation-i"
const T2="foreman"
const BODY="res://showcase/t2/geometry/body"
const REVISION=preload("geometry/revised_cab.gd")
static var _stock:Dictionary={}

static func _arrays(file:FileAccess,n:int,idx:int)->Array:
    var a:=[]
    a.resize(Mesh.ARRAY_MAX)
    a[Mesh.ARRAY_VERTEX]=file.get_buffer(n*12).to_vector3_array()
    a[Mesh.ARRAY_NORMAL]=file.get_buffer(n*12).to_vector3_array()
    a[Mesh.ARRAY_TEX_UV]=file.get_buffer(n*8).to_vector2_array()
    a[Mesh.ARRAY_COLOR]=file.get_buffer(n*16).to_color_array()
    a[Mesh.ARRAY_INDEX]=file.get_buffer(idx*4).to_int32_array()
    return a

static func _mesh(a:Array,flexible:=false)->ArrayMesh:
    var mesh:=ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],{},Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE if flexible else 0)
    return mesh

static func _m1_data(layout:String)->Dictionary:
    # A patrol may use a mixed player as its cabin source. Read the donor
    # joint table directly, never from the player's resolved rig.
    if _stock.has(layout):return _stock[layout]
    var config:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(layout))
    var f:=FileAccess.open(layout.get_basename()+".bin",FileAccess.READ)
    for key in config.parts:
        var row=config.parts[key]
        var a:=_arrays(f,int(row.count),int(row.indices))
        row.mesh=_mesh(a)
        if key=="R_Foot":
            var pads:=PackedVector3Array()
            var base:float=row.mesh.get_aabb().position.y
            for v in a[Mesh.ARRAY_VERTEX]:
                if v.y<base+.0001 and not pads.has(v):pads.append(v)
            config.pads=pads
    assert(f.get_position()==f.get_length())
    _stock[layout]=config
    return config

static func _joint(w,key:String,parent:Node3D,at:Vector3,base:Vector3)->Node3D:
    var node:=Node3D.new()
    node.name=key
    parent.add_child(node)
    node.position=at-base
    w.pivot[key]=at
    w.members[key]=node
    return node

static func _part(w,key:String,parent:Node3D,geometry:ArrayMesh,sign_z:float)->MeshInstance3D:
    var visual:=MeshInstance3D.new()
    visual.layers=4
    visual.mesh=geometry
    visual.material_override=w.links
    parent.add_child(visual)
    visual.scale=Vector3(1.,1.,sign_z)
    visual.name=key+"Mesh"
    w.pieces[str(parent.name) if parent!=w.frame else "Frame"]=geometry
    return visual

static func _t2_joints(w,side:String,bank:Node3D,bind:Dictionary,bones:Dictionary,delta:Vector3):
    var suffix:="."+side
    var s:=side+"_"
    var parent:=bank
    var origin:Vector3=w.pivot[s+"Bank"]
    for key in ["Thigh","Shin","Slide","Foot"]:
        var old:String=key+suffix
        var alias:String=s+{"Thigh":"Link","Shin":"Case","Slide":"Slide","Foot":"Foot"}[key]
        var next:Vector3=bind[old]+delta
        parent=_joint(w,alias,parent,next,origin)
        origin=next
        bones[old]=parent
    for pair in [["Knee","Thigh","Shin"],["Ankle","Shin","Foot"]]:
        var pins:=[]
        for j in 2:
            var id:String=pair[0]+("Barrel" if j==0 else "Rod")+suffix
            var carrier:String=pair[1+j]+suffix
            var pin:=_joint(w,s+id.get_slice(".",0),bones[carrier],bind[id]+delta,bind[carrier]+delta)
            bones[id]=pin
            pins.append(pin)
        var baseline:Vector3=bind[pair[0]+"Rod"+suffix]-bind[pair[0]+"Barrel"+suffix]
        w._jacks.append([pins[0],pins[1],baseline.normalized()])

# Half-open ranges [vertex, end, triangle, end] in geometry/body.bin.
# These are disconnected islands. Keep each piece on its physical bone
# while routing both halves of the drive to the same armor component.
const BRIDGE:=[
    [[0,204,0,184],[3344,4387,2720,4030]], # saddle and central transfer
    [[204,1774,184,1452]],                # right bearing and motor
    [[1774,3344,1452,2720]],             # left bearing and motor
]
const THIGH:=[
    [[480,1544,536,1372],[2384,2988,2072,2594]], # link, knee and pins
    [[0,480,0,536],[1544,2384,1372,2072]],      # hub and outboard cap
]
static var _drives:Dictionary={}

static func _islands(source:Array,spans:Array)->ArrayMesh:
    var a:=[]
    a.resize(Mesh.ARRAY_MAX)
    for key in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_COLOR]:
        var out=source[key].slice(0,0)
        for span in spans:out.append_array(source[key].slice(span[0],span[1]))
        a[key]=out
    var faces:=PackedInt32Array()
    var first:=0
    for span in spans:
        var block:PackedInt32Array=source[Mesh.ARRAY_INDEX].slice(3*span[2],3*span[3])
        for j in block.size():
            assert(block[j]>=span[0] and block[j]<span[1])
            block[j]+=first-span[0]
        faces.append_array(block)
        first+=span[1]-span[0]
    a[Mesh.ARRAY_INDEX]=faces
    return _mesh(a)

static func _drive_parts(w,key:String,bone:Node3D,a:Array)->ArrayMesh:
    var fixed:=key=="Bridge"
    if not _drives.has(key):
        var spans:=BRIDGE if fixed else THIGH
        if a[Mesh.ARRAY_VERTEX].size()!=(4387 if fixed else 2988) or a[Mesh.ARRAY_INDEX].size()!=3*(4030 if fixed else 2594):
            push_error("T2 hip islands need re-export after source mesh change: "+key)
            return _mesh(a)
        _drives[key]=[]
        for section in spans:_drives[key].append(_islands(a,section))
    var meshes:Array=_drives[key]
    for index in range(1,meshes.size()):
        var side:String=("R" if index==1 else "L") if fixed else key.get_slice(".",1)
        var visual:=MeshInstance3D.new()
        visual.name=("Socket_" if fixed else "Hub_")+side+"Mesh"
        visual.mesh=meshes[index]
        visual.layers=4
        visual.material_override=w.links
        visual.set_meta("hit_piece",side+"_Bank")
        bone.add_child(visual)
    return meshes[0]

# Keep only immutable T2 resources in the library. Hoses receive a private
# dynamic mesh on each rig, and every joint is still created by install().
static func _t2_data()->Dictionary:
    if _stock.has(BODY):return _stock[BODY]
    var body:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(BODY+".json"))
    var f:=FileAccess.open(BODY+".bin",FileAccess.READ)
    for key in body.parts:
        var d:Dictionary=body.parts[key]
        var n:=int(d.count)
        var a:=_arrays(f,n,int(d.indices))
        if key=="Cab":a=REVISION.rebuild(a)
        if key.begins_with("Foot."):
            var points:=PackedVector3Array()
            for vertex in a[Mesh.ARRAY_VERTEX]:
                if vertex.y<-.3659 and not points.has(vertex):points.append(vertex)
            assert(points.size()==24)
            d.pads=points
        if d.has("secondary"):
            d.weights=f.get_buffer(n*4).to_float32_array()
            d.source=a
        elif key in ["Bridge","Thigh.L","Thigh.R"]:
            d.source=a
        else:d.mesh=_mesh(a)
    assert(f.get_position()==f.get_length())
    _stock[BODY]=body
    return body

static func _t2_meshes(w,body:Dictionary,bind:Dictionary,bones:Dictionary,t2_host:bool):
    for key in body.parts:
        var d:Dictionary=body.parts[key]
        if (d.owner=="Frame" and not t2_host) or not bones.has(d.owner):continue
        if d.has("pads"):
            w._footprints[0 if key=="Foot.R" else 1]=d.pads
            if w.sole_points.is_empty():w.sole_points=d.pads
        var ob:=MeshInstance3D.new()
        var bone:Node3D=w.cabin if key=="Cab" else bones[d.owner]
        var mesh:ArrayMesh
        var flexible:=d.has("secondary")
        if flexible:mesh=_mesh(d.source,true)
        elif d.has("mesh"):mesh=d.mesh
        else:mesh=_drive_parts(w,key,bone,d.source)
        bone.add_child(ob)
        ob.name="Hull" if key=="Cab" else str(key).replace(".","_")+"Mesh"
        ob.layers=4
        ob.mesh=mesh
        ob.material_override=w.steel if key=="Cab" else w.links
        if flexible:
            ob.extra_cull_margin=.55
            w._hoses.append([mesh,bone,bones[d.secondary],bind[d.owner]-bind[d.secondary],
                d.source[Mesh.ARRAY_VERTEX],d.weights])
        else:
            w.pieces[str(bone.name) if key!="Bridge" else "Frame"]=mesh

static func install(w,t2_host:bool):
    var default_id:=T2 if t2_host else M1
    var pair=w.get_meta("leg_pair",[default_id,default_id])
    if not (pair is Array or pair is PackedStringArray) or pair.size()!=2:pair=[default_id,default_id]
    # The solver has historically used index 0 for the starboard foot.
    for i in 2:
        var kind=pair[1-i]
        w._t2_leg[i]=(kind==T2 if kind in [M1,T2] else t2_host)
    var m1:Dictionary={}
    var t2:Dictionary={}
    var bind={"Frame":Vector3.ZERO}
    var bones={"Frame":w.frame,"Cab":w.cabin,"Bridge":w.frame}
    w.members.Frame=w.frame
    w.pivot.Frame=Vector3.ZERO
    if not t2_host or false in w._t2_leg:
        m1=_m1_data(w.Catalog.combat_leg.walker_layout)
        w.axis=w.vec(m1.axis)
    if t2_host or true in w._t2_leg:
        t2=_t2_data()
        for k in t2.pivot:bind[k]=w.vec(t2.pivot[k])
    w.standing=-bind.Root.y if t2_host else -float(m1.ground)
    if not t2_host:_part(w,"Frame",w.frame,m1.parts.Frame.mesh,1.)
    for i in 2:
        var side:="R" if i==0 else "L"
        var s:=side+"_"
        var sign_z:=1. if i==0 else -1.
        var mask:=Vector3(1.,1.,sign_z)
        var t2_leg:bool=w._t2_leg[i]
        var table:Vector3
        if t2_host:
            table=bind["Hip."+side]
            table.z=.640*sign_z
        else:table=w.vec(m1.parts.R_Mount.pivot)*mask
        var swivel:=_joint(w,s+"Mount",w.frame,table,Vector3.ZERO)
        var bank:=_joint(w,s+"Bank",swivel,table,table)
        if not t2_host:_part(w,"Mount",swivel,m1.parts.R_Mount.mesh,sign_z)
        var shift:=Vector3.ZERO
        if t2_leg:
            if not t2_host:
                # The M1 has a separate yaw cup and an extending axle. Keep
                # these with its saddle and place the T2 boss over that axle.
                var center:Vector3=w.vec(m1.parts.R_Link.pivot)*mask
                center.z=.954*sign_z
                shift=center-bind["Thigh."+side]
                _part(w,"Bank",bank,m1.parts.R_Bank.mesh,sign_z)
            _t2_joints(w,side,bank,bind,bones,shift)
            w._ankles[i]=Vector3(-.072,.366,bind["Hip."+side].z)+Vector3(shift.x,0.,shift.z)
        else:
            var axle:=_part(w,"Bank",bank,m1.parts.R_Bank.mesh,sign_z)
            var native:Vector3=w.vec(m1.parts.R_Link.pivot)*mask
            if t2_host:
                # The T2 bridge already carries a full-width upper bearing.
                # Extend just the transverse axle to meet the M1 hip cheek.
                shift=bind["Hip."+side]-native
                axle.scale.z*=1.28
                var offset:Vector3=native-w.vec(m1.parts.R_Bank.pivot)*mask
                axle.position=Vector3(-offset.x,-offset.y,-.155*sign_z)
            for key in ["Link","Case","Slide","Foot"]:
                var spec=m1.parts["R_"+key]
                var parent:String=str(spec.parent).replace("R_",s)
                var anchor:Vector3=w.vec(spec.pivot)*mask+shift
                var joint:=_joint(w,s+key,w.members[parent],anchor,w.pivot[parent])
                _part(w,key,joint,spec.mesh,sign_z)
            var neutral:Vector3=w.vec(m1.parts.R_Foot.pivot)*mask
            neutral.y-=float(m1.ground)
            var pads:=PackedVector3Array()
            for v in m1.pads:pads.append(v*mask)
            w._footprints[i]=pads
            w._ankles[i]=neutral+Vector3(shift.x,0.,shift.z)
    if not t2.is_empty():_t2_meshes(w,t2,bind,bones,t2_host)
    w.neutral_ankle=w._ankles[0]
    w.seat_y=w.neutral_ankle.y
