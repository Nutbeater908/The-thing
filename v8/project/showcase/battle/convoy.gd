extends Node3D
## A single truck stands for the convoy in the local encounter. It has no
## walker roster index. Its actual moving meshes take part in the range trace.
const Trace=preload("../combat/piece_trace.gd")
const TRAVEL:=52.
const RELEASE:=3.
const TIRE:=.54
var team:=0
var max_hp:=100
var hp:=100
var destroyed:=false
var arrived:=false
var progress:=0.
var destination:=Vector3.ZERO
var path:=Curve3D.new()
var distance:=0.
var elapsed:=0.
var easy:=false
var battle
var body:=MeshInstance3D.new()
var wheels:Array[MeshInstance3D]=[]
var parts:Array=[]
var shell:=StandardMaterial3D.new()
var shape:=SurfaceTool.new()
var cube:=BoxMesh.new().get_mesh_arrays()
var drum:Array

static func course(side:int)->PackedVector3Array:
    # Western aisle, through both open gates. Stay west of the two conveyors.
    var points:=PackedVector3Array()
    for p in [Vector2(80,139),Vector2(80,122),Vector2(75,114),Vector2(71,107),
        Vector2(71,50),Vector2(75,43),Vector2(80,35),Vector2(80,17)]:
        points.append(Vector3(p.x,0,p.y))
    if side==1:points.reverse()
    return points

func setup(site,side:int,training:bool,condition:=100):
    battle=site
    team=side
    easy=training
    hp=clampi(condition,1,max_hp)
    site.field.convoy=self
    var points:=course(team)
    destination=points[-1]
    path.bake_interval=.25
    for i in points.size():
        var tangent:=Vector3.ZERO
        if i>0 and i<points.size()-1:
            tangent=points[i-1].direction_to(points[i+1])*2.3
        path.add_point(points[i],-tangent,tangent)
    distance=path.get_baked_length()
    _truck()
    _pose()

func health_percent()->int:
    return roundi(100.*hp/max_hp)

func aim_point()->Vector3:
    return global_position+Vector3.UP*1.8

func _pose():
    var along:=progress*distance
    position=path.sample_baked(along,true)
    var ahead:=path.sample_baked(minf(distance,along+1.4),true)
    var behind:=path.sample_baked(maxf(0.,along-1.4),true)
    look_at(global_position+(ahead-behind),Vector3.UP)
    for wheel in wheels:wheel.rotation.x=-along/TIRE

func tick(dt:float):
    if dt<=0. or destroyed or arrived:return
    elapsed+=dt
    if elapsed<=RELEASE:return
    var t:=minf(elapsed-RELEASE,TRAVEL)
    # Two-second acceleration and braking ramps with a long cruise between.
    if t<2.:progress=t*t*.25/(TRAVEL-2.)
    elif t>TRAVEL-2.:progress=1.-(TRAVEL-t)**2*.25/(TRAVEL-2.)
    else:progress=(t-1.)/(TRAVEL-2.)
    _pose()
    arrived=t>=TRAVEL
    # A moving truck has priority in its narrow lane. Move obstructing legs
    # gradually to the near side, retaining the mill's wall and ramp solver.
    for t_unit in battle.field.walkers:
        if t_unit.disabled:continue
        var bot=t_unit.node
        var local:=to_local(bot.global_position)
        if local.z>3.8 or local.z< -6.6 or absf(local.x)>2.62:continue
        var dx:=minf(2.62-absf(local.x),dt*2.7)
        var offset:=global_basis.x*dx*(-1. if local.x<0. else 1.)
        bot.position=battle.slide(bot.position,bot.position+offset)

func separate(old:Vector3,dest:Vector3)->Vector3:
    var p:=to_local(dest)
    if absf(p.z)>4.15 or absf(p.x)>2.62:return dest
    var q:=to_local(old)
    if absf(q.z)>=4.15:p.z=signf(q.z)*4.15
    elif absf(q.x)>=absf(p.x):p.x=q.x
    return to_global(p)

func trace(a:Vector3,b:Vector3)->Dictionary:
    var bounds:=AABB(global_position-Vector3(3.8,0,3.8),Vector3(7.6,3.4,7.6))
    return Trace.cast(bounds,parts,a,b)

func impact(hit:Dictionary):
    if destroyed or arrived:return
    var source:Dictionary=battle.field.walkers[hit.source]
    if source.team==team:return
    var loss:=11
    if easy:loss=5 if team==0 else 14
    hp=maxi(0,hp-loss)
    if hp==0:
        destroyed=true
        shell.albedo_color=Color("4a4743")
    if battle.captured and source.uid==battle.current_id:
        battle.field.last_pos=hit.point
        battle.field.last_dead=destroyed
        battle.field.feedback=.54
        battle.hit_label="运输车失能" if destroyed else "运输车受损"

# Vertex colours keep the temporary vehicle to one cab batch and six wheels.
func _append(form:Array,at:Vector3,size:Vector3,paint:Color,spin:=Basis.IDENTITY):
    var basis3:=spin*Basis.from_scale(size)
    for j in form[Mesh.ARRAY_INDEX]:
        shape.set_color(paint)
        shape.set_normal(spin*form[Mesh.ARRAY_NORMAL][j])
        shape.add_vertex(at+basis3*form[Mesh.ARRAY_VERTEX][j])

func _box(x:float,y:float,z:float,w:float,h:float,d:float,tint:Color):
    _append(cube,Vector3(x,y,z),Vector3(w,h,d),tint)

func _mount(ob:MeshInstance3D,piece:String,tri:TriangleMesh):
    ob.material_override=shell
    add_child(ob)
    parts.append([ob,ob.get_aabb(),tri,piece])

func _truck():
    var metal:=Color("465155")
    var rubber:=Color("202327")
    var paint:=Color("656c4b") if team==0 else Color("766550")
    var canvas:=Color("85815e") if team==0 else Color("887363")
    var band:=Color("66bdde") if team==0 else Color("dc6243")
    var steel:=Color("939997")
    shell.vertex_color_use_as_albedo=true
    shell.vertex_color_is_srgb=true
    shell.roughness=.71
    shape.begin(Mesh.PRIMITIVE_TRIANGLES)
    _box(0,.78,0,1.8,.51,6.1,metal)
    _box(0,1.13,.98,2.36,.24,4.16,paint)
    _box(0,1.95,1.,2.27,1.43,4.,canvas)
    _box(0,2.72,1.,2.12,.18,4.,canvas)
    _box(0,2.81,1.,1.85,.12,4.,canvas)
    _box(0,1.47,-2.09,2.16,.85,1.9,paint)
    _box(0,2.16,-2.04,2.08,.65,1.68,Color("273d45"))
    _box(0,2.54,-2.04,2.25,.16,1.88,paint)
    _box(0,2.16,-2.91,.085,.64,.08,metal)
    _box(0,1.39,-3.07,1.2,.55,.12,rubber)
    _box(0,.91,-3.15,2.45,.22,.25,metal)
    _box(0,.91,3.13,2.45,.22,.25,metal)
    _box(0,1.9,3.02,2.24,.22,.07,band)
    for i in 4:_box(0,1.21+i*.115,-3.14,1.12,.04,.05,steel)
    for s in [-1.,1.]:
        _box(s*.92,1.44,-3.08,.28,.17,.09,Color("fff2c6"))
        _box(s*.94,1.12,3.17,.22,.13,.07,Color("dd583d"))
        _box(s*1.053,2.16,-2.83,.11,.63,.13,paint)
        _box(s*1.053,2.16,-1.25,.11,.63,.13,paint)
        _box(s*1.14,1.19,-2.1,.29,.15,1.76,metal)
        _box(s*1.14,1.89,1.,.07,.24,3.98,band)
        _box(s*1.145,1.26,1.,.16,.09,4.,metal)
        _box(s*1.08,1.59,-2.06,.06,.21,1.89,band)
        _box(s*1.02,.75,-.54,.47,.5,1.25,paint)
        for z in [-.91,.21,1.7,2.88]:
            _box(s*1.165,2.,z,.06,1.55,.105,paint)
            _box(s*1.17,1.36,z,.085,.12,.14,steel)
        for z in [-2.14,1.12,2.34]:
            _box(s*1.06,.54,z,.42,.31,.31,rubber)
    for z in [-.91,.21,1.7,2.88]:_box(0,2.875,z,2.,.04,.10,paint)
    for i in 3:_box(-.55+i*.55,2.62,-2.35,.2,.08,.2,Color("fbb45d"))
    shape.index()
    body.mesh=shape.commit()
    _mount(body,"Cargo",body.mesh.generate_triangle_mesh())
    var cylinder:=CylinderMesh.new()
    cylinder.radial_segments=14
    cylinder.height=1.
    cylinder.rings=0
    drum=cylinder.get_mesh_arrays()
    shape=SurfaceTool.new()
    shape.begin(Mesh.PRIMITIVE_TRIANGLES)
    var spin:=Basis(Vector3.FORWARD,PI*.5)
    _append(drum,Vector3.ZERO,Vector3(2.*TIRE,.44,2.*TIRE),rubber,spin)
    _append(drum,Vector3.ZERO,Vector3(.62,.47,.62),metal,spin)
    _append(drum,Vector3.ZERO,Vector3(.32,.51,.32),paint,spin)
    for s in [-1.,1.]:_box(s*.24,0,.22,.025,.08,.07,steel)
    shape.index()
    var wheel_mesh:=shape.commit()
    var wheel_tri:=wheel_mesh.generate_triangle_mesh()
    for s in [-1.,1.]:
        for z in [-2.14,1.12,2.34]:
            var ob:=MeshInstance3D.new()
            ob.position=Vector3(s*1.053,TIRE,z)
            ob.mesh=wheel_mesh
            _mount(ob,"Wheel",wheel_tri)
            wheels.append(ob)
