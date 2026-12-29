extends Node3D
# Closed, faceted tree and rock castings. The scene keeps no per-tree nodes.
const FLORA:=[
    ["213833","253e37","374331","34493a","465138","404934","2a3a2e"],
    ["5d642e","526138","7a723b","81874f","797f40","ae7f41","895533"],
    ["6e7239","6a7438","4a5827","a29046","677532","6f743c","859052"],
    ["726b59","726859","8c8577","796e58","615f55","817c6f","a19680"]]
var clouds:={}
var assets:=[]
var random:=RandomNumberGenerator.new()
var v:=PackedVector3Array()
var n:=PackedVector3Array()
var c:=PackedColorArray()
var mat:=StandardMaterial3D.new()

func face(a:Vector3,b:Vector3,d:Vector3,tone:float,kind:int):
    var norm:Vector3=(d-a).cross(b-a).normalized()
    if norm.length_squared()<.25:return
    for q in [a,b,d]:
        v.append(q)
        var t:float=clampf(tone*(.59+q.y*.46 if kind<3 else .93+q.y*.1),.15,1.45)
        c.append(Color(t,t,t))
        n.append((norm+Vector3.UP*.22).normalized() if kind<3 else norm)

func shell(layers:Array,count:int,kind:int,offset:=Vector3.ZERO):
    var prev:=PackedVector3Array()
    var offsets:=[]
    for i in count:offsets.append(random.randf_range(.82,1.17))
    for ring in layers:
        var row:=PackedVector3Array()
        for i in count:
            var phase:=TAU*(i+float(ring[2]))/count
            var w:float=ring[0]*offsets[i]
            var j:float=random.randf_range(-.054,.051) if w>.22 else 0.
            if kind==0 and w>.16:
                # Low boughs reach out in irregular stars under the top growth.
                w*=.54 if i%2==1 else 1.
                j+=.049 if i%2==1 else -.042
            row.append(offset+Vector3(w*cos(phase),float(ring[1])+j,w*sin(phase)))
        if not prev.is_empty():
            for i in count:
                var u:=(i+1)%count
                var tint:float=random.randf_range(.88,1.18)*ring[3]
                face(prev[i],prev[u],row[u],tint,kind)
                face(prev[i],row[u],row[i],tint,kind)
        prev=row

func casting(kind:int)->ArrayMesh:
    v.clear();c.clear();n.clear()
    if kind==0:
        shell([[.11,-.14,0,.7],[.089,.42,0,.62]],4,0)
        for j in 4:
            var r:=1.-j*.175
            var h:=.236+j*.155
            shell([[0.,h-.08,0,1.],[r,h,j*.51,.60],[0.,.592+j*.153,0,1.31]],12,0)
    elif kind==1:
        shell([[.112,-.17,0,.65],[.089,.53,0,.7]],4,1)
        for k in 5:
            var a:=k*PI*.5+.12
            var cy:=random.randf_range(.47,.636) if k<4 else .768
            var w:=.56 if k<4 else .599
            var org:=Vector3(.47*cos(a),cy,.47*sin(a)) if k<4 else Vector3(0.,cy,.0)
            shell([[0.,-.235,0,.56],[w,-.082,.32,.80],[.90*w,.11,0,1.059],[0.,.253,0,1.179]],6,1,org)
    elif kind==2:
        for k in 2:
            shell([[.25,-.32,.21,.66],[.73,.26,.45,.87],[.48,.59,0,1.2],[0.,.87,.2,1.18]],5,2,Vector3(-.33+.66*k,.128*k,0.))
    else:
        shell([[0.,-1.,0,.6],[.86,-.56,.35,.72],[1.05,.19,.0,.86],[.74,.51,.12,.98],[0.,.56,0,1.01]],6,3)
    var a:=[]
    a.resize(Mesh.ARRAY_MAX)
    a[Mesh.ARRAY_VERTEX]=v
    a[Mesh.ARRAY_NORMAL]=n
    a[Mesh.ARRAY_COLOR]=c
    var m:=ArrayMesh.new()
    m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
    return m

func build():
    random.seed=7293
    mat.vertex_color_use_as_albedo=true
    mat.vertex_color_is_srgb=false
    mat.roughness=.98
    mat.metallic_specular=.115
    var points:=FileAccess.get_file_as_bytes("res://showcase/campaign/sandtable/terrain/scatter.bin").to_float32_array()
    for t in 4:assets.append(casting(t))
    for i in range(0,points.size(),8):
        var key:=floori(points[i]/6.)+5*floori(points[i+2]/6.)+25*int(points[i+5])
        if not clouds.has(key):clouds[key]=[]
        clouds[key].append(i)
    for key in clouds:
        var kind:=int(key/25)
        var batch:=MultiMesh.new()
        batch.transform_format=MultiMesh.TRANSFORM_3D
        batch.use_colors=true
        batch.mesh=assets[kind]
        batch.instance_count=clouds[key].size()
        var j:=0
        for i in clouds[key]:
            var radius:=points[i+4]
            var h:=points[i+3]
            var base:=Vector3(points[i],points[i+1],points[i+2])
            var col:=Color(FLORA[kind][clampi(floori(points[i+6]*6.999),0,6)])
            var axis:=Basis(Vector3.UP,TAU*points[i+7])
            if kind==3:
                axis=axis.rotated(Vector3.RIGHT,random.randf_range(-.29,.29))
                base.y-=h*.22+.004
                h*=.82
            elif kind<2:
                # Extend trunks a little into the surface on rough ridgelines.
                base.y-=.012
            axis=axis.scaled_local(Vector3(radius,h,radius*random.randf_range(.74,1.25)))
            batch.set_instance_transform(j,Transform3D(axis,base))
            var tone:=col.srgb_to_linear()
            batch.set_instance_color(j,tone)
            j+=1
        var clump:=MultiMeshInstance3D.new()
        clump.multimesh=batch
        clump.material_override=mat
        add_child(clump)
    clouds.clear()
