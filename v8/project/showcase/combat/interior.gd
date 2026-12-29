extends RefCounted
# Mesh and triangle acceleration data are local to Frame, in metres.
# No scene nodes, camera, X-ray switch or per-machine transforms are required.
const Catalog=preload("res://parts/catalog.tres")
const PARTITIONS={"LINL":"左隔板","LINR":"右隔板","BULK":"防火隔板"}
const AUXILIARY={
    "CONTROL":"驾驶操纵总成", "RACK":"机内承架", "POWER":"主线束",
    "COUPLING":"联轴器", "PLUMB":"油水管组", "TRANSFER":"过渡接头",
    "DRIVE_TERMS":"双髋出线", "CONTROL_LOOM":"仪表线束"
}
# The game's base units are metres. Trace in local millimetres to keep
# shallow bevels and very small triangles clear of native triangle tolerances.
const SCALE=1000.
const OPTICS={"OPT_UP":"上潜望镜","OPT_LOW":"下观瞄镜"}
static var visuals:Dictionary={}
static var surfaces:Dictionary={}
static var features:Dictionary={}
static var banks:Dictionary={}

# Cache immutable geometry by cabin, never by the currently controlled actor.
# M1 and T2 frequently exchange shots in the same frame.
static func bank(cfg:Dictionary)->Dictionary:
    var path:String=cfg.get("generator","")
    if banks.has(path):return banks[path]
    load_art()
    if path.is_empty():
        banks[path]={"meshes":visuals,"traces":surfaces}
    else:
        var meshes:Dictionary=load(path).meshes()
        var traces:Dictionary={}
        for key in meshes:traces[key]=_triangles(meshes[key].surface_get_arrays(0))
        banks[path]={"meshes":meshes,"traces":traces}
    return banks[path]

static func component(id:String,face:int)->String:
    if face>=0 and features.has(id):
        for section in features[id]:
            if face<int(section[0]):return section[1]
    return ""

static func load_art()->Dictionary:
    if not visuals.is_empty():return visuals
    var output={}
    var meta=JSON.parse_string(FileAccess.get_file_as_string(Catalog.cabin.interior_layout))
    features=meta.features
    var f=FileAccess.open(Catalog.cabin.interior_layout.get_basename()+".bin",FileAccess.READ)
    for id in meta.groups:
        var row=meta.groups[id]
        var a=[]
        a.resize(Mesh.ARRAY_MAX)
        a[Mesh.ARRAY_VERTEX]=f.get_buffer(int(row[0])*12).to_vector3_array()
        a[Mesh.ARRAY_NORMAL]=f.get_buffer(int(row[0])*12).to_vector3_array()
        a[Mesh.ARRAY_INDEX]=f.get_buffer(int(row[1])*4).to_int32_array()
        if id=="OPT":
            # These disjoint instruments are stored in a single legacy mesh.
            # Split in authoring space, before applying cabin-specific offsets.
            var cabin:=Catalog.cabin
            _instrument(output,a,"OPT_UP",true,cabin.periscope_offset)
            _instrument(output,a,"OPT_LOW",false,cabin.low_viewer_offset)
        else:_register(output,id,a)
    assert(f.get_position()==f.get_length())
    visuals=output
    return visuals

static func _instrument(output:Dictionary,a:Array,id:String,upper:bool,offset:Vector3):
    var source:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
    var normals:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
    var source_indices:PackedInt32Array=a[Mesh.ARRAY_INDEX]
    var mapped:=PackedInt32Array()
    mapped.resize(source.size())
    mapped.fill(-1)
    var verts:=PackedVector3Array()
    var ns:=PackedVector3Array()
    var indices:=PackedInt32Array()
    for i in source.size():
        if (source[i].y>.85)!=upper:continue
        mapped[i]=verts.size()
        verts.append(source[i]+offset)
        ns.append(normals[i])
    for face in range(0,source_indices.size(),3):
        if mapped[source_indices[face]]<0:continue
        for j in 3:
            var dst:=mapped[source_indices[face+j]]
            assert(dst>=0)
            indices.append(dst)
    var part:=[]
    part.resize(Mesh.ARRAY_MAX)
    part[Mesh.ARRAY_VERTEX]=verts
    part[Mesh.ARRAY_NORMAL]=ns
    part[Mesh.ARRAY_INDEX]=indices
    _register(output,id,part)

static func _register(output:Dictionary,id:String,a:Array):
    var mesh:=ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
    surfaces[id]=_triangles(a)
    output[id]=mesh

static func _triangles(a:Array)->TriangleMesh:
    var triangles:=TriangleMesh.new()
    var indices:PackedInt32Array=a[Mesh.ARRAY_INDEX]
    var vertices:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
    var faces:=PackedVector3Array()
    faces.resize(indices.size())
    for i in indices.size():faces[i]=vertices[indices[i]]*SCALE
    triangles.create_from_faces(faces)
    return triangles

static func groups(cfg:Dictionary)->Array:
    var slots=[]
    var collection:=bank(cfg)
    for id in collection.meshes:
        var kind="module"
        var label=""
        if cfg.modules.has(id):
            label=cfg.modules[id].label
        elif PARTITIONS.has(id):
            label=PARTITIONS[id]
            kind="partition"
        else:
            kind="structure"
            label=AUXILIARY.get(id,id)
        var slot={"id":id,"label":label,"kind":kind,"surface":collection.traces[id]}
        # Preserve the existing authored sheet orientation for resistance, even on hems.
        if kind=="partition":slot.axis=Vector3.RIGHT if id=="BULK" else Vector3.BACK
        slots.append(slot)
    return slots

static func nearer(a:Dictionary,b:Dictionary)->bool:
    if a.distance==b.distance:
        if a.kind!=b.kind:return a.kind=="partition" or b.kind=="structure"
        return a.id<b.id
    return a.distance<b.distance

static func trace(slots:Array,entry:Vector3,exit_point:Vector3)->Array:
    var ordered=[]
    if entry.distance_squared_to(exit_point)<1.e-14:return ordered
    # One closest triangle per group. A fin, an end cap and a casing cannot deal
    # three hits to the same unit. A miss in a cutout never becomes a contact.
    for group in slots:
        var mesh:TriangleMesh=group.surface
        var hit:Dictionary=mesh.intersect_segment(entry*SCALE,exit_point*SCALE)
        if hit.is_empty():continue
        var point:Vector3=hit.position/SCALE
        ordered.append({"id":group.id,"label":group.label,"kind":group.kind,
            "point":point,"normal":hit.normal,"axis":group.get("axis",Vector3.ZERO),
            "face":hit.face_index,"feature":component(group.id,hit.face_index),
            "distance":entry.distance_to(point)})
    ordered.sort_custom(nearer)
    return ordered
