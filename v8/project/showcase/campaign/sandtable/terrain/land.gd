extends Node3D

const Sector=preload("res://showcase/campaign/sector.gd")
const N:=768
const W:=769
const L:=30.
const DX:=L/N
const BASE:="res://showcase/campaign/sandtable/terrain/"
var sector=Sector.new()
var highways:Array[PackedVector2Array]=[]
var railways:Array[PackedVector2Array]=[]
var lanes:Array[PackedVector2Array]=[]
var huts:=PackedVector2Array()
var pads:Dictionary={}
var heights:PackedFloat32Array
var cover:ImageTexture
var grit:ImageTexture
var water_mat:ShaderMaterial
var elapsed:=0.
var running:=true

func ground(x:float,z:float)->float:
    var u:=clampf(x/DX,0.,N-.00001)
    var v:=clampf(z/DX,0.,N-.00001)
    var a:=floori(u)+W*floori(v)
    u-=floorf(u)
    v-=floorf(v)
    if u+v<1.:return heights[a]+u*(heights[a+1]-heights[a])+v*(heights[a+W]-heights[a])
    return heights[a+W+1]+(1.-u)*(heights[a+W]-heights[a+W+1])+(1.-v)*(heights[a+1]-heights[a+W+1])

func transit_distance(x:float,z:float)->float:
    var p:=Vector2(x,z)
    var d2:=1.e5
    for line in highways+railways:
        for q in line:d2=minf(d2,p.distance_squared_to(q))
    return sqrt(d2)

func pts(data:Array)->PackedVector2Array:
    var r:=PackedVector2Array()
    for p in data:r.append(Vector2(p[0],p[1]))
    return r

func signal_tex(path:String,res:int,format:Image.Format)->ImageTexture:
    var im:=Image.create_from_data(res,res,false,format,FileAccess.get_file_as_bytes(BASE+path))
    im.generate_mipmaps()
    return ImageTexture.create_from_image(im)

func build():
    var raw:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(BASE+"roads.json"))
    for entry in raw.pads:
        var r=raw.pads[entry]
        pads[int(entry)]=Rect2(r[0],r[1],r[2],r[3])
    for row in raw.highways:highways.append(pts(row))
    for row in raw.railways:railways.append(pts(row))
    for row in raw.lanes:lanes.append(pts(row))
    huts=pts(raw.huts)
    heights=FileAccess.get_file_as_bytes(BASE+"topography.bin").to_float32_array()
    cover=signal_tex("substrate.bin",1537,Image.FORMAT_RGBA8)
    grit=signal_tex("grit.bin",512,Image.FORMAT_RGB8)
    _surface()
    _edge()
    _lanes()

func paint(path:String)->ShaderMaterial:
    var mat:=ShaderMaterial.new()
    mat.shader=load(BASE+path+".gdshader")
    mat.set_shader_parameter("grit",grit)
    if path!="section":mat.set_shader_parameter("cover",cover)
    return mat

func make_mesh(label:String,a:Array,mat:Material)->MeshInstance3D:
    var m:=ArrayMesh.new()
    m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
    var inst:=MeshInstance3D.new()
    inst.name=label
    inst.mesh=m
    inst.material_override=mat
    add_child(inst)
    return inst

func _surface():
    var v:=PackedVector3Array()
    var n:=PackedVector3Array()
    var ids:=PackedInt32Array()
    v.resize(W*W)
    n.resize(W*W)
    ids.resize(6*N*N)
    var k:=0
    for z in W:
        for x in W:
            var i:=z*W+x
            v[i]=Vector3(x*DX,heights[i],z*DX)
            n[i]=Vector3(heights[i-1 if x>0 else i]-heights[i+1 if x<N else i],2.*DX,heights[i-W if z>0 else i]-heights[i+W if z<N else i]).normalized()
            if z==N or x==N:continue
            ids[k]=i
            ids[k+1]=i+1
            ids[k+2]=i+W
            ids[k+3]=i+W
            ids[k+4]=i+1
            ids[k+5]=i+W+1
            k+=6
    var a:=[]
    a.resize(Mesh.ARRAY_MAX)
    a[Mesh.ARRAY_VERTEX]=v
    a[Mesh.ARRAY_NORMAL]=n
    a[Mesh.ARRAY_INDEX]=ids
    make_mesh("Relief",a,paint("soil"))
    var sheet:=MeshInstance3D.new()
    sheet.name="Beihe"
    var water:=PlaneMesh.new()
    water.size=Vector2(L,L)
    sheet.mesh=water
    sheet.position=Vector3(L*.5,0.,L*.5)
    sheet.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    water_mat=paint("resin")
    sheet.material_override=water_mat
    add_child(sheet)

func _edge():
    var v:=PackedVector3Array()
    var n:=PackedVector3Array()
    var tex:=PackedVector2Array()
    var ids:=PackedInt32Array()
    for s in 4:
        var d:Vector2=[Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP][s]
        var org:Vector2=[Vector2.ZERO,Vector2(L,0),Vector2(L,L),Vector2(0,L)][s]
        var norm:=Vector3(d.y,0,-d.x)
        for i in W:
            var q:=org+d*i*DX
            var h:=ground(q.x,q.y)
            var k:=v.size()
            v.append(Vector3(q.x,h,q.y))
            v.append(Vector3(q.x,-.66,q.y))
            tex.append(Vector2(0,0))
            tex.append(Vector2(0,h+.66))
            n.append(norm);n.append(norm)
            if i<N:ids.append_array(PackedInt32Array([k,k+1,k+2,k+2,k+1,k+3]))
    var a:=[]
    a.resize(Mesh.ARRAY_MAX)
    a[Mesh.ARRAY_VERTEX]=v
    a[Mesh.ARRAY_NORMAL]=n
    a[Mesh.ARRAY_TEX_UV]=tex
    a[Mesh.ARRAY_INDEX]=ids
    make_mesh("Strata",a,paint("section"))

func _lanes():
    var v:=PackedVector3Array()
    var n:=PackedVector3Array()
    var u:=PackedVector2Array()
    var ids:=PackedInt32Array()
    for road in highways+lanes:
        var minor:bool=road in lanes
        var width:=.035 if minor else .084
        var dist:=0.
        for i in road.size():
            var point:Vector2=road[i]
            var dir:Vector2=(road[mini(road.size()-1,i+1)]-road[maxi(i-1,0)]).normalized()
            var k:=v.size()
            if i>0:
                var prev:Vector2=road[i-1]
                dist+=point.distance_to(prev)
                var dz:=absf((point.y+prev.y)*.5-15.)
                if dz>.99:
                    ids.append_array(PackedInt32Array([k-2,k-1,k,k,k-1,k+1]))
            for j in [-1.,1.]:
                var p:Vector2=point+dir.orthogonal()*width*j
                var level:=ground(p.x,p.y)
                if not minor:level=.24
                v.append(Vector3(p.x,level+(.009 if minor else .014),p.y))
                n.append(Vector3.UP)
                u.append(Vector2(j,dist+100. if minor else dist))
    var a:=[]
    a.resize(Mesh.ARRAY_MAX)
    a[Mesh.ARRAY_VERTEX]=v;a[Mesh.ARRAY_NORMAL]=n;a[Mesh.ARRAY_TEX_UV]=u;a[Mesh.ARRAY_INDEX]=ids
    var inst:=make_mesh("Macadam",a,paint("roads"))
    inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func set_running(value:bool):
    running=value
    set_process(value)

func _process(dt:float):
    if not running or not water_mat:return
    elapsed+=dt
    water_mat.set_shader_parameter("running_time",elapsed)
