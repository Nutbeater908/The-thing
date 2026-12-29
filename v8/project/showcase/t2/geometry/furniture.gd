extends RefCounted
## Rigid furniture in the T2 cabin's original coordinates. Build once for all
## instances. No transforms of mounts, rig bones, contacts or view points.
const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK
const PAINT:=Color(.406,.433,.383)
const EDGE:=Color(.468,.49,.435)
const ENAMEL:=Color(.319,.347,.324)
const GUNMETAL:=Color(.233,.245,.249)
const NICKEL:=Color(.426,.423,.375)
const RUBBER:=Color(.118,.131,.14)
const BLACK:=Color(.076,.083,.086)
const BRONZE:=Color(.485,.389,.236)
const OPTIC:=Color(.105,.306,.351)
const RUBY:=Color(.585,.123,.067)
const AMBER:=Color(.76,.539,.22)
const SIGHT=preload("visor.gdshader")
static var _cached:Array[ArrayMesh]=[]
static var _optics:ShaderMaterial
var groups:Array[SurfaceTool]=[]


static func fit(cabin:Node3D,steel:ShaderMaterial):
    if _cached.is_empty():
        _cached=new().compose()
        _optics=ShaderMaterial.new()
        _optics.shader=SIGHT
    for i in 3:
        var part:=MeshInstance3D.new()
        part.name=["T2_Painted","T2_Fittings","T2_Glass"][i]
        part.mesh=_cached[i]
        part.layers=4
        part.set_meta("paint_mask","full" if i==0 else "skip")
        part.material_override=steel if i<2 else _optics
        if i==2:part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        cabin.add_child(part)

func compose()->Array[ArrayMesh]:
    for j in 3:
        var batch:=SurfaceTool.new()
        batch.begin(Mesh.PRIMITIVE_TRIANGLES)
        groups.append(batch)
    optics()
    lights()
    hatch()
    service()
    vents()
    var result:Array[ArrayMesh]=[]
    for batch in groups:
        batch.index()
        result.append(batch.commit())
    return result

func face(a:Vector3,b:Vector3,c:Vector3,col:Color):
    var normal:=(b-a).cross(c-a)
    if normal.length_squared()<1e-18:return
    var m:=.22
    var cut:=0
    if col==PAINT or col==EDGE or col==ENAMEL:cut=0
    elif col==OPTIC or col==RUBY or col==AMBER:cut=2
    else:
        cut=1
        if col==NICKEL or col==BRONZE:m=.785
        elif col==GUNMETAL:m=.54
        else:m=.08
    var st:=groups[cut]
    st.set_normal(normal.normalized())
    st.set_uv(Vector2(.069,m))
    st.set_color(col)
    st.add_vertex(a)
    st.add_vertex(c)
    st.add_vertex(b)

func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,col:Color):
    face(a,b,c,col)
    face(a,c,d,col)

# Local panel tangents, width, height, depth, enamel and corner radius.
func plate(o:Vector3,u:Vector3,v:Vector3,w:float,h:float,t:float,col:Color,clip:=.0):
    var n:=u.cross(v)
    var x:=u*w*.5
    var y:=v*h*.5
    var z:=n*t*.5
    if clip<=.0001:
        quad(o-z-x-y,o-z-x+y,o-z+x+y,o-z+x-y,col)
        quad(o+z-x-y,o+z+x-y,o+z+x+y,o+z-x+y,col)
        quad(o-y-x-z,o-y+x-z,o-y+x+z,o-y-x+z,col)
        quad(o+y-x+z,o+y+x+z,o+y+x-z,o+y-x-z,col)
        quad(o+x-y-z,o+x+y-z,o+x+y+z,o+x-y+z,col)
        quad(o-x+y-z,o-x-y-z,o-x-y+z,o-x+y+z,col)
        return
    var k:=minf(minf(w,h)*.467,clip)
    var a:=[-x-y+u*k,x-y-u*k,x-y+v*k,x+y-v*k,x+y-u*k,-x+y+u*k,-x+y-v*k,-x-y+v*k]
    for j in 8:
        var p:Vector3=a[j]+o
        var q:Vector3=a[(j+1)%8]+o
        quad(p-z,q-z,q+z,p+z,col)
        face(o-z,q-z,p-z,col)
        face(o+z,p+z,q+z,col)

func bar(a:Vector3,b:Vector3,r:float,col:Color,sides:=8,bottom:=true,top:=true):
    var n:=(b-a).normalized()
    var x:=n.cross(Z if absf(n.z)<.91 else X).normalized()
    var y:=n.cross(x)
    var p:=x*r
    for i in sides:
        var q:=(x*cos(TAU*(i+1)/sides)+y*sin(TAU*(i+1)/sides))*r
        quad(a+p,a+q,b+q,b+p,col)
        if bottom:face(a,a+q,a+p,col)
        if top:face(b,b+p,b+q,col)
        p=q

func pipe(path:Array,r:float,col:Color,sides:=7):
    var n0:Vector3
    var old:=[]
    for k in path.size():
        var p:Vector3=path[k]
        var d:Vector3=(path[mini(k+1,path.size()-1)]-path[maxi(0,k-1)]).normalized()
        if k==0:n0=d.cross(Z if absf(d.z)<.9 else X).normalized()
        var n1:=d.cross(n0).normalized()
        n0=n1.cross(d)
        var row:=[]
        for i in sides:row.append(p+(cos(TAU*i/sides)*n0+sin(TAU*i/sides)*n1)*r)
        if k>0:
            for i in sides:
                var j:=(i+1)%sides
                quad(old[i],old[j],row[j],row[i],col)
        old=row

func stud(p:Vector3,n:Vector3,r:=.012):
    bar(p-n*.004,p+n*.003,r,RUBBER,8,false)
    bar(p+n*.003,p+n*.009,r*.709,NICKEL,6,false)

func handle(p:Vector3,u:Vector3,n:Vector3,w:float,d:float,r:=.012):
    for t in [-.5,.5]:
        var a:Vector3=p+t*w*u
        bar(a-n*.009,a+n*.012,r*1.81,ENAMEL,8,false)
    var dx:=u*w*.5
    var dy:=n*d
    pipe([p-dx,p-dx+dy*.65,p-dx+dy*.94+u*.014,p-dx+dy+u*.032,p+dx+dy-u*.032,p+dx+dy*.94-u*.014,p+dx+dy*.65,p+dx],r,GUNMETAL)

func slit(p:Vector3,u:Vector3,w:float,h:float):
    var n:=u.cross(Y)
    plate(p-n*.004,u,Y,w+.023,h+.023,.015,RUBBER,.009)
    plate(p+n*.004,u,Y,w,h,.008,OPTIC,.005)

# A shallow cast visor belongs to the slope, with a wider central prism and
# two canted cheek facets. The central pane is also the first-person datum.
const MAIN:=Vector3(1.285,.986,-.354)
# Cabin-space glass datums. The near-view port looks down the centreline
# of the nose panel. It has a 28-degree depression and no lateral cant.
const LOW:=Vector3(2.091,.188,-.311)
const LOW_NORMAL:=Vector3(.882947593,-.469471563,0.)
const LOW_SIZE:=Vector2(.248,.078)

func _rim(rear:float,front:float,w:float,rise:float,grade:float)->PackedVector3Array:
    var a:=PackedVector3Array()
    var plan:=[Vector2(rear,-w+.032),Vector2(rear+.032,-w),
        Vector2(front-(w-.132)*.624,-w),Vector2(front,-.132),Vector2(front,.132),
        Vector2(front-(w-.132)*.624,w),Vector2(rear+.032,w),Vector2(rear,w-.032)]
    # Wind upwards at the cap.
    plan.reverse()
    for p:Vector2 in plan:a.append(Vector3(p.x,rise+grade*p.x,MAIN.z+p.y))
    return a

func _taper(a:PackedVector3Array,b:PackedVector3Array,paint:Color,cap:=false):
    for i in a.size():
        var j:=(i+1)%a.size()
        quad(a[i],a[j],b[j],b[i],paint)
        if cap and i>0 and j>0:face(b[0],b[i],b[j],paint)

func _pane(center:Vector3,u:Vector3,v:Vector3,w:float,h:float):
    var n:=u.cross(v)
    plate(center-n*.018,u,v,w+.038,h+.035,.032,GUNMETAL,.012)
    plate(center-n*.004,u,v,w+.019,h+.017,.014,RUBBER,.007)
    plate(center+n*.004,u,v,w,h,.008,OPTIC,.006)
    # Recessed gasket and lower drain channel, kept out of the aperture.
    plate(center-v*(h*.5+.015)+n*.003,u,v,w+.026,.01,.019,ENAMEL,.004)

func _panorama():
    var sill:=_rim(.784,1.284,.338,1.561,-.607)
    _taper(_rim(.784,1.284,.338,1.517,-.607),sill,ENAMEL)
    var ledge:=_rim(.808,1.262,.318,1.578,-.607)
    _taper(sill,ledge,PAINT)
    var eave:=_rim(.808,1.262,.318,1.156,-.071)
    _taper(ledge,eave,PAINT,true)
    var brow:=_rim(.781,1.321,.335,1.154,-.071)
    _taper(eave,brow,ENAMEL)
    _taper(brow,_rim(.79,1.321,.335,1.173,-.071),PAINT,true)
    _pane(MAIN,-Z,Y,.214,.112)
    for s:float in [-1.,1.]:
        var n:=Vector3(1.,0.,.624*s).normalized()
        var u:=Vector3(n.z,0.,-n.x)
        var offset:=Vector3(-.624,0.,s).normalized()*.106
        var eye:=Vector3(1.262,MAIN.y-.004,MAIN.z+s*.132)+offset+n*.021
        _pane(eye,u,Y,.159,.09)
        var post:=Vector3(1.262,MAIN.y,MAIN.z+.132*s)
        plate(post+X*.013,Z,Y,.021,.171,.058,ENAMEL,.005)
        stud(post+X*.042-Y*.064,X,.008)
        stud(post+X*.042+Y*.058,X,.007)
        var end:=Vector3(1.146,.976,MAIN.z+s*.316)
        plate(end+n*.01,u,Y,.026,.159,.043,PAINT,.006)
        stud(end+n*.031-Y*.041,n,.008)

func _socket(p:Vector3,u:Vector3,v:Vector3,w:float,h:float,clip:float)->PackedVector3Array:
    var x:=u*w*.5
    var y:=v*h*.5
    var r:=u*clip
    var t:=v*clip
    return PackedVector3Array([p-x-y+r,p+x-y-r,p+x-y+t,p+x+y-t,p+x+y-r,p-x+y+r,p-x+y-t,p-x-y+t])

func _near_view():
    var n:=LOW_NORMAL
    var u:=-Z
    var v:=n.cross(u)
    # Recess the lower edge against the vertical nose and feather the upper
    # edge back into the sloping casting. The sill clears the optical path.
    var seat:=_socket(LOW-X*.102,u,Y,.432,.19,.034)
    var shoulder:=_socket(LOW-X*.029,u,Vector3(.177,.984,0.),.376,.158,.026)
    var faceplate:=_socket(LOW-n*.006,u,v,.332,.134,.018)
    _taper(seat,shoulder,PAINT)
    _taper(shoulder,faceplate,PAINT,true)
    _pane(LOW,u,v,LOW_SIZE.x,LOW_SIZE.y)
    plate(LOW+v*.064-n*.011,u,v,.294,.012,.058,ENAMEL,.005)
    for s:float in [-1.,1.]:
        var clamp_point:=LOW+u*.145*s
        plate(clamp_point-n*.003,u,v,.026,.088,.018,ENAMEL,.005)
        stud(clamp_point+n*.006,n,.009)
        plate(LOW+u*.102*s+v*.067-n*.015,u,v,.023,.013,.046,GUNMETAL,.003)

func optics():
    _panorama()
    _near_view()
    slit(Vector3(.516,.768,-1.021),-X,.394,.08)
    # Existing protected signal light on the right cheek.
    slit(Vector3(1.449,.65,.642),-Z,.148,.032)
    var clamp_pos:=Vector3(.792,.777,.849)
    var bank:=Vector3(.51,.86,0.)
    bar(clamp_pos-bank*.011,clamp_pos+bank*.018,.031,ENAMEL,8)
    bar(clamp_pos+bank*.018,clamp_pos+bank*.032,.019,NICKEL,6)
    var keeper:=Vector3(.97,.674,.822)
    pipe([Vector3(1.187,.68,.654),Vector3(1.128,.688,.695),Vector3(1.064,.67,.743),keeper+bank*.027,Vector3(.837,.794,.856),clamp_pos+bank*.026],.011,RUBBER)
    bar(Vector3(1.165,.682,.658),Vector3(1.19,.671,.647),.027,NICKEL,8)
    plate(keeper,Vector3(.86,-.51,0.),Z,.033,.096,.029,ENAMEL,.006)
    pipe([keeper-Z*.029,keeper-Z*.029+bank*.039,keeper-Z*.012+bank*.046,keeper+Z*.019+bank*.043,keeper+Z*.023],.008,GUNMETAL,6)
    for i in [-1.,1.]:
        stud(Vector3(1.201,.783,.642+i*.152),Y)

func lights():
    # Recessed service lamp and adjacent black-out aperture.
    var p:=Vector3(1.718,.101,.548)
    plate(p,Z,Y,.399,.175,.025,ENAMEL,.037)
    plate(p+X*.018,Z,Y,.358,.153,.022,RUBBER,.029)
    var a:=p+Z*.079
    bar(a+X*.024,a+X*.053,.076,GUNMETAL,18,false)
    bar(a+X*.053,a+X*.061,.063,NICKEL,18,false)
    bar(a+X*.061,a+X*.066,.055,BLACK,18,false)
    bar(a+X*.065,a+X*.071,.049,AMBER,18,false)
    plate(a+X*.076+Y*.008,Z,Y,.127,.017,.012,GUNMETAL)
    a=p-Z*.084
    plate(a+X*.03,Z,Y,.13,.11,.03,ENAMEL,.018)
    plate(a+X*.05,Z,Y,.108,.059,.012,RUBBER,.008)
    plate(a+X*.057,Z,Y,.081,.026,.007,AMBER)
    plate(a+X*.062+Y*.041,Z,Y,.132,.009,.067,PAINT)
    for i in [-1.,1.]:
        var z:Vector3=p+Z*.185*i
        pipe([z-Y*.086,z+X*.076-Y*.086,z+X*.103-Y*.066,z+X*.103+Y*.065,z+X*.077+Y*.085,z+Y*.085],.009,ENAMEL)
    bar(p+X*.102+Y*.064-Z*.185,p+X*.102+Y*.064+Z*.185,.009,ENAMEL)

    # Pair of protected rear position lights on the engine access sill.
    for s in [-1.,1.]:
        var mark:=Vector3(-1.646,.536,.451*s)
        plate(mark,Z,Y,.225,.119,.052,ENAMEL,.023)
        plate(mark-X*.033,Z,Y,.193,.088,.034,RUBBER,.018)
        plate(mark-X*.053+Z*.019*s,Z,Y,.115,.056,.012,RUBY,.009)
        plate(mark-X*.053-Z*.058*s,Z,Y,.026,.049,.012,AMBER)
        plate(mark-X*.055+Y*.047,Z,Y,.216,.016,.041,PAINT)
        for j in [-1.,1.]:
            plate(mark-X*.058+Z*.084*j,Z,Y,.013,.092,.021,GUNMETAL)
    # Dished electrical connector and removable dust cap.
    var out:=Vector3(-1.654,.528,0.)
    bar(out,out-X*.038,.068,GUNMETAL,12,false)
    bar(out-X*.032,out-X*.061,.052,RUBBER,12,false)
    plate(out-X*.065,Z,Y,.066,.013,.011,NICKEL)
    pipe([out-X*.043+Z*.035,out-X*.051+Z*.061-Y*.03,out-X*.027+Z*.098-Y*.036,out+Z*.118],.006,RUBBER,6)

func hatch():
    # An access rail beside the driver's hatch and serrated tread on the
    # sloped weldment. Keep the two periscope apertures clear.
    var run:=Vector3(.856,-.517,0.).normalized()
    var n:=Z.cross(run)
    var base:=Vector3(1.392,.71,-.325)
    for i in [-1.,1.]:
        var o:Vector3=base+Z*i*.209
        plate(o+n*.008,run,Z,.254,.099,.024,ENAMEL,.016)
        for j in 4:
            plate(o+n*.026+run*(-.089+j*.059),run,Z,.017,.077,.012,GUNMETAL)
    # Retainers for lifting eyes.
    for z in [-.611,-.053]:
        var at:=Vector3(1.643,.557,z)
        for s in [-1.,1.]:
            bar(at+Z*.016*s,at+Z*.035*s,.026,ENAMEL,8)
    var roof:=Vector3(.989,-.152,0.).normalized()
    var normal:=Z.cross(roof)
    var hub:=Vector3(.328,1.405,-.354)
    # Retain the original hinge and lid. Tie the split knuckles to the
    # hinge axle and bolt down a low-profile over-centre latch opposite.
    var axle:=Vector3(-.035,1.419,-.354)
    for s:float in [-1.,1.]:
        bar(axle+Z*s*.157,axle+Z*s*.178,.027,GUNMETAL,10)
        bar(axle+Z*s*.176,axle+Z*s*.185,.018,NICKEL,6)
        stud(axle+roof*.104+normal*.041+Z*.101*s,normal)
    handle(hub+roof*.053+normal*.006,Z,normal,.219,.053,.012)
    var latch:=hub+roof*.281
    plate(latch+normal*.004,roof,-Z,.101,.08,.019,ENAMEL,.011)
    bar(latch-Z*.044+normal*.023,latch+Z*.044+normal*.023,.016,GUNMETAL,8)
    plate(latch-roof*.048+normal*.027,roof,-Z,.117,.037,.019,GUNMETAL,.008)
    pipe([latch+normal*.029,latch+roof*.055+normal*.015,latch+roof*.064-normal*.042,latch+roof*.045-normal*.052],.009,NICKEL,6)
    # Captive grab and breather on the engine cover.
    var hinge:=Vector3(-1.497,1.476,0.)
    var ramp:=Vector3(.63,.777,0.).normalized()
    var nn:=Z.cross(ramp)
    handle(hinge+nn*.003,Z,nn,.327,.084,.014)
    for s in [-1.,1.]:
        var a:Vector3=hinge+Z*.456*s
        plate(a+nn*.006,ramp,Z,.187,.374,.023,ENAMEL,.022)
        plate(a+nn*.023,ramp,Z,.142,.319,.017,BLACK,.01)
        for k in 4:
            plate(a+nn*.033+ramp*(k*.034-.046),ramp,Z,.018,.314,.017,PAINT)
        for t in [-1.,1.]:
            stud(a+nn*.022+Z*.173*t,nn,.01)
    # Insulated collar on the radio whip.
    var aerial:=Vector3(-.585,1.685,-.503)+preload("revised_cab.gd").AERIAL_SHIFT
    bar(aerial-Y*.026,aerial+Y*.048,.056,RUBBER,12)
    bar(aerial+Y*.015,aerial+Y*.028,.06,NICKEL,12)
    bar(aerial+Y*.048,aerial+Y*.061,.031,GUNMETAL,10)
    var wing:=Vector3(-.956,1.652,-.733)
    pipe([aerial-X*.009,aerial+X*.072-Y*.024,aerial+X*.122-Y*.066,wing+Y*.033,wing-Y*.015],.012,RUBBER)
    bar(wing-Y*.045,wing+Y*.017,.026,ENAMEL)

func service():
    # Hinged access doors are blank on the donor mesh. Pressed ribs, latch
    # shoes and two glazed inspection tabs belong to the leaves themselves.
    for s in [-1.,1.]:
        var p:=Vector3(-1.674,.87,.334*s)
        for y in [-.175,-.113,.113,.175]:
            plate(p+Y*y-X*.002,Z,Y,.305,.031,.018,PAINT,.014)
            plate(p+Y*(y-.013)-X*.006,Z,Y,.284,.009,.01,ENAMEL)
        plate(p-X*.002,Z,Y,.137,.094,.022,ENAMEL,.007)
        plate(p-X*.014,Z,Y,.119,.07,.007,RUBBER,.004)
        for q in [-.022,.0,.022]:
            plate(p-X*.018+Y*q-Z*.01,Z,Y,.072 if q==0. else .087,.007,.004,NICKEL)
        for h in [.669,1.051]:
            var hinge:=Vector3(-1.698,h,.575*s)
            plate(hinge+X*.015-Z*.071*s,Z,Y,.137,.059,.034,ENAMEL,.013)
            stud(hinge-X*.003-Z*.114*s,-X)
            bar(hinge-Y*.078,hinge-Y*.057,.026,NICKEL,8)
            bar(hinge+Y*.057,hinge+Y*.078,.026,NICKEL,8)
        for h in [.627,1.112]:
            var p0:=Vector3(-1.686,h,.083*s)
            plate(p0,Z,Y,.1,.043,.019,GUNMETAL,.013)
            stud(p0-X*.013,-X,.014)
        for h in [.759,.993]:
            bar(Vector3(-1.666,h,.134*s),Vector3(-1.695,h,.134*s),.025,GUNMETAL,12)
    plate(Vector3(-1.686,1.225,0.),Z,Y,1.167,.023,.085,ENAMEL,.009)
    # A fixed fold-down boarding step below the rear access opening.
    for s in [-1.,1.]:
        var shoe:=Vector3(-1.612,.455,.251*s)
        plate(shoe,Z,Y,.078,.104,.145,ENAMEL,.01)
        bar(shoe-X*.079-Z*.053,shoe-X*.079+Z*.053,.029,GUNMETAL)
        pipe([shoe-X*.079,shoe-X*.125-Y*.068,shoe-X*.165-Y*.235,shoe-X*.158-Y*.271,shoe-X*.135-Y*.282],.018,GUNMETAL)
    plate(Vector3(-1.755,.175,0.),X,Z,.117,.58,.031,ENAMEL,.019)
    for j in 7:
        plate(Vector3(-1.756,.196,-.195+j*.065),X,Z,.087,.027,.012,RUBBER)
    # One external stowage latch per long side, away from both R04 sockets.
    for s in [-1.,1.]:
        var p:=Vector3(-1.075,1.483,.949*s)
        plate(p,X,Y,.421,.085,.057,ENAMEL,.021)
        handle(p+Z*s*.012,X,Z*s,.256,.091)
        for k in [-.181,.181]:
            stud(p+Z*s*.028+X*k,Z*s)
    # Clamps and loom on the external cylinder face.
    var along:=Vector3(.861,-.508,0.).normalized()
    var up:=Z.cross(along)
    var joint:=Vector3(.855,.919,.54)
    bar(joint-along*.045,joint+along*.081,.058,GUNMETAL,12)
    bar(joint+along*.072,joint+along*.095,.046,BRONZE,8)
    var neck:=joint+along*.155-up*.158
    bar(neck-up*.03,neck+up*.018,.037,ENAMEL,8)
    bar(neck+up*.005,neck+up*.024,.027,GUNMETAL,6)
    pipe([joint+along*.079,joint+along*.128,joint+along*.153-up*.046,joint+along*.156-up*.124,neck+up*.019],.014,RUBBER)

func vents():
    # Split the existing side louvers into three serviceable banks and
    # reinforce the two removable radiator covers without masking their fins.
    for i in [-1.,1.]:
        var s:=float(i)
        var z:=1.063*s
        for u in [-1.221,-.906]:
            var p:=Vector3(u,1.006,z)
            plate(p,X,Y,.025,.539,.023,ENAMEL,.006)
            for k in [-.243,.243]:
                stud(p+Y*k+Z*.013*s,Z*s,.012)
        for x in [-1.396,-.727]:
            var p:=Vector3(x,1.006,z)
            plate(p,X,Y,.039,.568,.034,PAINT,.01)
            for k in [-.256,.256]:stud(p+Y*k+Z*.021*s,Z*s)
        for u in [-1.419,-.919]:
            plate(Vector3(u,.56,1.109*s),X,Y,.059,.057,.011,GUNMETAL,.006)
            stud(Vector3(u,.56,1.114*s),Z*s,.014)
        # Hot exhaust ring and a clamp securing the angled termination.
        var p:=Vector3(-1.703,.624,1.001*s)
        var out:=Vector3(-.495,.869,0.).normalized()
        bar(p-out*.018,p+out*.016,.073,GUNMETAL,14)
        bar(p-out*.012,p-out*.004,.075,NICKEL,14)
        for tt in [-.176,.176]:
            var rail:=Vector3(-1.007,1.688,.348*s+tt)
            plate(rail,X,Z,.686,.027,.021,ENAMEL)
            for dx in [-.309,.309]:stud(rail+X*dx+Y*.011,Y,.011)
        for x in [-.66,-1.341]:
            plate(Vector3(x,1.671,.348*s),X,Z,.035,.621,.036,ENAMEL,.006)
        for z0 in [.211,.49]:
            var latch:=Vector3(-1.342,1.695,z0*s)
            plate(latch,X,Z,.089,.05,.019,GUNMETAL,.008)
            stud(latch+Y*.011,Y,.014)
