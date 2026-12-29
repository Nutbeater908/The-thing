extends RefCounted
## The T2's original downward-facing station is not an R04 socket. The shoes
## below are fixed to the T2 side panels. All R04 moving groups stay stock.
const SHIFT:=Vector3(.220,-.105,.455)
const SOCKET:=Vector3(.234,.130,.669)
const CAST:=Color(.107,.119,.095)
const SEAM:=Color(.047,.052,.049)
const EDGE:=Color(.167,.172,.146)
static var shoes:Dictionary={}

static func offset(side:String)->Vector3:
    return SHIFT*Vector3(1.,1.,-1. if side=="L" else 1.)

static func tune(_config,_side:String):
    # The swept check uses the standard station limits without overriding them.
    pass

static func fit(host:Node3D,side:String,missile_mode:bool=false):
    var key:=side+("_dry" if missile_mode else "_belt")
    if not shoes.has(key):
        var st:=SurfaceTool.new()
        st.begin(Mesh.PRIMITIVE_TRIANGLES)
        # X/Y follow the back face of the original seat; Z terminates just
        # inside its rear lip. The left and right cheeks are not symmetric.
        var depth:=.46 if side=="L" else .51
        _pad(st,Vector2(.234,.13),Vector2(.946,.175),depth,.645,.027,CAST)
        _pad(st,Vector2(.234,.13),Vector2(.916,.156),.642,.657,.02,SEAM)
        if not missile_mode:
            # The belt port docks independently above the structural rail.
            _pad(st,Vector2(.483,.864),Vector2(.303,.212),.47,.637,.024,CAST)
            _pad(st,Vector2(.483,.883),Vector2(.309,.16),.634,.66,.018,SEAM)
        st.index()
        shoes[key]=st.commit()
    var bracket:=MeshInstance3D.new()
    bracket.name="T2_Shoe_"+side
    bracket.mesh=shoes[key]
    bracket.layers=4
    bracket.material_override=host.get("alloy")
    host.add_child(bracket)
    bracket.transform=Transform3D(Basis.IDENTITY.scaled(Vector3(1.,1.,-1. if side=="L" else 1.)),-host.get("anchor"))

static func _pad(st:SurfaceTool,c:Vector2,size:Vector2,back:float,front:float,corner:float,color:Color):
    var a:=size.x*.5
    var b:=size.y*.5
    var ring:Array[Vector2]=[Vector2(-a+corner,-b),Vector2(a-corner,-b),Vector2(a,-b+corner),
        Vector2(a,b-corner),Vector2(a-corner,b),Vector2(-a+corner,b),Vector2(-a,b-corner),Vector2(-a,-b+corner)]
    var bevel:=minf(.009,(front-back)*.25)
    var base:=[]
    var rim:=[]
    var face:=[]
    for p in ring:
        var q:Vector2=p+c
        base.append(Vector3(q.x,q.y,back))
        rim.append(Vector3(q.x,q.y,front-bevel))
        q-=p.sign()*bevel
        face.append(Vector3(q.x,q.y,front))
    for i in 8:
        var j:=(i+1)%8
        _tri(st,base[i],base[j],rim[j],color)
        _tri(st,base[i],rim[j],rim[i],color)
        _tri(st,rim[i],rim[j],face[j],EDGE)
        _tri(st,rim[i],face[j],face[i],EDGE)
        if i>0 and i<7:
            _tri(st,face[0],face[i],face[j],color)
            _tri(st,base[0],base[j],base[i],color)

static func _tri(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,color:Color):
    st.set_color(color)
    st.set_normal((b-a).cross(c-a).normalized())
    # Clockwise front faces in Godot.
    st.add_vertex(a)
    st.add_vertex(c)
    st.add_vertex(b)
