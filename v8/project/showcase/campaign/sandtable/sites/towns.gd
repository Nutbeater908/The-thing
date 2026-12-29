extends Node3D
## North River miniature landmarks. A survey pad is a single coloured mesh;
## all dimensions below are local to its centre. No gameplay state or labels.
const BRICK = Color("9b5340")
const STONE = Color("b9a98d")
const CHALK = Color("ddcaae")
const STEEL = Color("646b65")
const TIN = Color("89928c")
const IRON = Color("414945")
const OXIDE = Color("ad5235")
const DARK = Color("2b3432")
const HOLE = Color("1b2727")
const OLIVE = Color("667055")
const BRASS = Color("d69c45")
const ROAD = Color("968772")
const DUST = Color("a79677")
const BARK = Color("635646")
const RED = Color("b6442e")
const VILLAGE = [Color("d0b999"),Color("b2866a"),Color("8b5847"),Color("c7bda7"),Color("aa8a73"),Color("877e6a")]
const TILES = [Color("934329"),Color("bf5e3d"),Color("99523d"),Color("634239"),Color("555953"),Color("686f6b")]
var _dice := RandomNumberGenerator.new()
var _pts := PackedVector3Array()
var _norm := PackedVector3Array()
var _col := PackedColorArray()
var _idx := PackedInt32Array()
var _mat := StandardMaterial3D.new()

func build(land):
    _mat.vertex_color_use_as_albedo = true
    _mat.vertex_color_is_srgb = true
    _mat.roughness = .85
    var total := 0
    for id in [0,1,2,3,5,9,11,12,13,14]:
        var pad:Rect2 = land.pads[id]
        _dice.seed = 331 + 7901*id
        var span:=Vector2(2.2,1.7)
        match id:
            0,14:
                span=Vector2(2.68,1.76)
                _hq(id == 14)
            1,12: _depot(id == 12)
            2,13:
                span=Vector2(2.15,2.74)
                _station(id == 13)
            3,11:
                span=Vector2(2.4,1.94)
                _fort(id == 11)
            5,9:
                span=Vector2(2.7,2.44)
                _town(id == 5)
        var arr:=[]
        arr.resize(Mesh.ARRAY_MAX)
        arr[Mesh.ARRAY_VERTEX]=_pts
        arr[Mesh.ARRAY_INDEX]=_idx
        arr[Mesh.ARRAY_NORMAL]=_norm
        arr[Mesh.ARRAY_COLOR]=_col
        var model:=ArrayMesh.new()
        model.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
        var ob:=MeshInstance3D.new()
        ob.name="District_%02d"%id
        ob.mesh=model
        ob.material_override=_mat
        ob.position=Vector3(pad.get_center().x,.24,pad.get_center().y)
        ob.scale=Vector3(pad.size.x/span.x,1.,pad.size.y/span.y)
        add_child(ob)
        total+=_idx.size()/3
        _pts=PackedVector3Array()
        _norm=PackedVector3Array()
        _col=PackedColorArray()
        _idx=PackedInt32Array()
    print("BEIHE districts=",get_child_count()," triangles=",total)

func _f(a:Vector3,b:Vector3,c:Vector3,d:Vector3,paint:Color):
    var i:=_pts.size()
    var n:=(b-a).cross(c-a).normalized()
    _pts.append(a);_pts.append(b);_pts.append(c)
    _norm.append(n);_norm.append(n);_norm.append(n)
    var lower:=paint.darkened(.16) if c.y-a.y>.04 else paint
    _col.append(lower);_col.append(lower);_col.append(paint)
    _idx.append(i);_idx.append(i+2);_idx.append(i+1)
    if d!=c:
        _pts.append(d);_norm.append(n);_col.append(paint)
        _idx.append(i);_idx.append(i+3);_idx.append(i+2)

func _loft(a:PackedVector3Array,b:PackedVector3Array,paint:Color):
    var count:=a.size()
    for i in count:
        var j:=(i+1)%count
        _f(a[i],a[j],b[j],b[i],paint)
    if count==4:
        _f(b[0],b[1],b[2],b[3],paint)
        _f(a[3],a[2],a[1],a[0],paint.darkened(.25))
    else:
        for i in range(1,count-1):
            _f(b[0],b[i],b[i+1],b[i+1],paint)
            _f(a[0],a[i+1],a[i],a[i],paint.darkened(.25))

func _rect(x:float,z:float,y:float,w:float,d:float)->PackedVector3Array:
    var a:=w*.5
    var b:=d*.5
    return PackedVector3Array([Vector3(x-a,y,z+b),Vector3(x+a,y,z+b),Vector3(x+a,y,z-b),Vector3(x-a,y,z-b)])

func _b(x:float,z:float,y:float,w:float,d:float,h:float,paint:Color):
    _loft(_rect(x,z,y,w,d),_rect(x,z,y+h,w,d),paint)

func _slope(x:float,z:float,y:float,w:float,d:float,h:float,top_w:float,top_d:float,paint:Color):
    _loft(_rect(x,z,y,w,d),_rect(x,z,y+h,top_w,top_d),paint)

func _round(x:float,z:float,y:float,r:float,h:float,paint:Color,top:=-1.,facets:=12):
    var a:=PackedVector3Array()
    var b:=PackedVector3Array()
    if top<0.:top=r
    for i in facets:
        var dir:=Vector2.from_angle(-TAU*i/facets)
        a.append(Vector3(x+dir.x*r,y,z+dir.y*r))
        b.append(Vector3(x+dir.x*top,y+h,z+dir.y*top))
    _loft(a,b,paint)

func _beam(a:Vector3,b:Vector3,w:float,paint:Color,h:=-1.):
    var axis:=(b-a).normalized()
    var u:=axis.cross(Vector3.UP if absf(axis.y)<.98 else Vector3.RIGHT).normalized()*.5*w
    var v:=axis.cross(u).normalized()*.5*(h if h>0. else w)
    _loft(PackedVector3Array([a-u-v,a+u-v,a+u+v,a-u+v]),PackedVector3Array([b-u-v,b+u-v,b+u+v,b-u+v]),paint)

func _yard(x:float,z:float,w:float,d:float,col:=DUST,y:=.003):
    _b(x,z,-.02,w,d,y+.02,col)

func _street(x:float,z:float,w:float,d:float):
    _yard(x,z,w,d,DUST,.006)
    _yard(x,z,w-.017,d-.017,ROAD.darkened(.15),.008)

func _window(x:float,z:float,y:float,w:float,d:float,h:float,tone:=HOLE):
    var quad:=_rect(x,z,y,w,d)
    for i in [0,2]:
        var h1:=Vector3.UP*h
        _f(quad[i],quad[i+1],quad[i+1]+h1,quad[i]+h1,tone)

func _windows(x:float,z:float,y:float,w:float,d:float,h:float,cols:int,rows:int):
    for j in rows:
        for i in cols:
            var at:=x+w*((i+.5)/cols-.5)
            _window(at,z,y+h*(j+.32)/rows,w*.52/cols,d+.003,h*.45/rows, Color("d5a962") if _dice.randf()<.063 else DARK)
    for s in [-1,1]:
        for j in rows:
            _b(x+s*w*.5,z,y+h*(j+.32)/rows,.003,d*.63,h*.33/rows,DARK)

func _hall(x:float,z:float,w:float,d:float,h:float,paint:Color,roof:Color,storeys:=1,hip:=false):
    _b(x,z,.008,w+.025,d+.025,.022,IRON)
    _b(x,z,.027,w,d,h-.027,paint)
    _windows(x,z,.025,w,d,h-.035,maxi(2,roundi(w/.066)),storeys)
    _b(x,z,h-.012,w+.017,d+.017,.014,roof.darkened(.42))
    var pitch:=minf(.094,d*.34)
    _slope(x,z,h,w+.022,d+.022,pitch,w*.63 if hip else w+.022,.006,roof)
    _b(x,z,h+pitch-.006,w*.65 if hip else w+.024,.012,.009,roof.lightened(.06))
    _b(x-w*.26,z-d*.16,h+.006,.025,.028,pitch+.038,BRICK)

func _lattice(x:float,z:float,level:float,h:float,a:float,paint:Color):
    var spread:=a*.5
    for s in [-1,1]:
        for t in [-1,1]:
            _beam(Vector3(x+spread*s,level,z+spread*t),Vector3(x+spread*s*.19,level+h,z+spread*t*.19),.012,paint)
    for i in 5:
        var step0:=level+h*i/5.
        var step1:=level+h*(i+1)/5.
        var s0:=spread*(1.-.162*i)
        var s1:=spread*(1.-.162*(i+1))
        var c:=RED if i%2 else paint
        var m:=1 if i%2 else -1
        for side in [-1,1]:
            _beam(Vector3(x+s0*m,step0,z+side*s0),Vector3(x-s1*m,step1,z+side*s1),.007,c)
            _beam(Vector3(x+side*s0,step0,z+s0*m),Vector3(x+side*s1,step1,z-s1*m),.007,c)
        _b(x,z,step1,2*s1+.019,2*s1+.019,.012,c)
    _round(x,z,level+h,.009,.113,IRON,.005,6)
    _round(x,z,level+h+.098,.013,.018,RED,.011,6)


func _truck(x:float,z:float,col:Color):
    _b(x,z,.018,.072,.156,.03,IRON)
    for t in [-1,1]:
        for s in [-1,1]: _b(x+.032*s,z+t*.048,.009,.016,.027,.024,HOLE)
    _b(x,z+.046,.045,.069,.058,.037,col)
    _b(x,z+.074,.056,.058,.005,.017,HOLE)
    _slope(x,z-.029,.044,.072,.094,.052,.062,.084,col.lightened(.08))

func _pylon(x:float,z:float,h:float):
    _b(x,z,.012,.012,.013,h,IRON)
    _b(x,z,h,.105,.016,.014,TIN)
    for s in [-1,1]:
        _b(x+.04*s,z,h+.012,.009,.012,.025,CHALK)
        _b(x+.04*s,z,h-.023,.025,.023,.025,BRASS)

func _treeline(x:float,z:float,n:int,spacing:float):
    for i in n:
        var a:=x+_dice.randf_range(-.014,.014)
        var b:=z+spacing*i
        var h:=_dice.randf_range(.135,.21)
        _round(a,b,.009,.012,h*.33,BARK,.013,5)
        _round(a,b,h*.2,.03,h*.4,Color("425039"),.053,7)
        _round(a,b,h*.6,.054,h*.48,Color("62744a"),.011,7)

func _hq(north:bool):
    var wall:=STONE if north else Color("c5b699")
    var roof:=Color("45645c") if north else OXIDE
    var mode:=IRON if north else BRICK
    _yard(0,-.11,1.65,1.27,ROAD)
    _yard(-1.,-.15,.54,1.06,DUST)
    _yard(1.,-.01,.54,1.26,DUST)
    _street(0,.578,2.35,.104)
    _street(0,.416,.18,.919)
    _street(-.744,-.053,.105,1.27)
    _street(.744,-.053,.105,1.27)
    _street(0,-.636,1.54,.106)
    if north: _street(0,-.705,.174,.336)
    else:
        _street(0,-.719,.174,.31)
        _street(0,-.443,.193,.243)
    # Cour d'honneur with mirror wings and entrance sentries.
    _yard(0,-.284,1.28,.41,IRON,.014)
    _hall(0,-.292,1.22,.32,.288,wall,roof,3,true)
    _b(0,-.292,.145,1.24,.343,.02,wall.lightened(.12))
    for side in [-1,1]:
        var x:float=.509*side
        _b(x,-.025,.003,.301,.618,.019,IRON)
        _b(x,-.02,.021,.272,.603,.194,wall)
        for j in 6:
            for s in [-1,1]:
                _b(x+.136*s,-.247+j*.089,.051,.004,.043,.059,DARK)
                _b(x+.136*s,-.247+j*.089,.143,.004,.043,.048,DARK)
        _windows(x,.003,.027,.282,.564,.185,4,2)
        _slope(x,-.026,.213,.316,.673,.092,.008,.48,roof)
        _b(x,.206,.033,.294,.156,.22,wall)
        _windows(x,.207,.022,.294,.157,.226,3,2)
        _slope(x,.206,.253,.318,.174,.092,.168,.012,roof)
        _yard(.247*side,.234,.196,.309,OLIVE,.014)
        _treeline(.261*side,.157,3,.099)
        _hall(.441*side,.682,.27,.139,.107,mode,roof)
        _b(.161*side,.72,.008,.052,.052,.158,wall)
        _b(.161*side,.72,.162,.064,.064,.021,roof)
        _b(.234*side,.72,.043,.11,.02,.051,IRON)
        _b(.403*side,.769,.012,.62,.027,.045,STONE)
        _pylon(.679*side,.417,.178)
    _b(0,-.225,.014,.381,.323,.402,wall)
    _b(0,-.057,.035,.244,.034,.126,DARK)
    for s in [-2,-1,1,2]:
        _b(s*.069,-.044,.022,.026,.058,.135,CHALK)
    for j in 4:_b(0,.016-.016*j,.009,.324-j*.009,.041,.006+j*.007,CHALK.darkened(.06*j))
    _b(0,-.032,.165,.364,.123,.031,wall.lightened(.12))
    _b(0,-.061,.308,.356,.018,.074,mode)
    for j in range(-2,3):_b(j*.064,-.052,.313,.03,.014,.055,DARK)
    _b(0,-.224,.402,.413,.357,.029,mode)
    _b(0,-.224,.43,.273,.242,.165,wall)
    _windows(0,-.224,.421,.274,.25,.17,4,1)
    _b(0,-.224,.582,.32,.297,.026,roof.darkened(.24))
    if north:
        _slope(0,-.224,.608,.32,.29,.181,.041,.034,roof)
        _round(0,-.224,.784,.01,.095,BRASS)
    else:
        _b(0,-.224,.609,.241,.22,.055,OLIVE)
        _round(0,-.224,.663,.068,.017,IRON)
        _round(0,-.224,.68,.019,.165,IRON,.009)
        _b(0,-.224,.833,.119,.023,.023,BRASS)
    # Signals yard & billeting.
    _yard(-.996,-.271,.379,.554,STEEL,.012)
    _lattice(-1.01,-.296,.012,.75 if north else .655,.231,IRON)
    _hall(-1.,.244,.351,.181,.125,STONE,IRON)
    for j in 3:
        _hall(1.028,-.434+.249*j,.367,.168,.12,wall,roof)
        _truck(.897+.13*j,.355,OLIVE)
    _treeline(-1.216,.258,5,.111)
    _treeline(.805,-.686,4,.097)

func _tank(x:float,z:float,r:float,h:float,col:Color):
    _round(x,z,.009,r*1.1,.026,STEEL)
    _round(x,z,.032,r,h,col)
    for yy in [.03+h*.24,.03+h*.68,.032+h]:
        _round(x,z,yy,r+.005,.009,col.darkened(.34))
    _round(x,z,.039+h,r,.031,col.lightened(.07),r*.72)
    _round(x,z,h+.069,r*.31,.014,IRON)
    _b(x-r*.37,z+r*.93,.025,.017,.017,h+.037,IRON)

func _shed(x:float,z:float,w:float,d:float,h:float,roof:Color):
    _b(x,z,.006,w+.026,d+.019,.034,IRON)
    _b(x,z,.036,w,d,h-.036,BRICK)
    var n:=maxi(2,roundi(w/.15))
    for i in n:
        var px:=x+w*((i+.5)/n-.5)
        _window(px,z,.036,w*.68/n,d+.005,h*.56,DARK)
        _window(px,z,.036,w*.56/n,d+.008,h*.528,STEEL if i%3!=1 else HOLE)
        _window(px,z,h*.84,w*.85/n,d+.004,h*.1,CHALK)
        _b(px-w*.485/n,z,.032,.012,d+.013,h-.032,IRON)
    _b(x,z,h,w+.042,d+.036,.014,DARK)
    var lift:=d*.26
    _slope(x,z,h+.013,w+.055,d+.039,lift,w+.055,.006,roof)
    _b(x,z,h+lift+.01,w+.051,.021,.018,roof.lightened(.14))
    for i in n:
        var px:=x+w*((i+.5)/n-.5)
        _b(px,z,h+lift+.012,.056,.031,.031,IRON)
        _b(px,z,h+lift+.044,.063,.048,.006,TIN)

func _stack(x:float,z:float,n:int,m:int):
    for i in n:
        for j in m:
            var h:=.037*_dice.randi_range(1,3)
            var tone:=BRASS.darkened(.13*_dice.randf()+.19)
            _b(x+i*.113,z+j*.073,.009,.104,.068,h,tone)
            for sx in [-1,1]:_b(x+i*.113+sx*.028,z+j*.073,.009,.006,.071,h+.002,BARK)

func _depot(north:bool):
    _yard(-.45,-.09,1.19,1.233,ROAD)
    _yard(.63,-.12,.83,1.249,DUST)
    _street(.104,-.023,.147,1.46)
    _street(0.,.603,2.03,.155)
    _street(.606,-.041,.96,.139)
    _street(-.456,-.698,1.08,.086)
    _street(1.018,-.093,.154,.298)
    _b(-1.006,-.014,.005,.021,1.488,.06,STONE)
    for j in [-1,1]:
        _b(0,j*.773,.005,2.022,.023,.054,STONE)
        for i in 11:_b(-1.003+.2*i,j*.773,.005,.031,.036,.092,IRON)
    for i in 3:
        var roof:Color=[STEEL,TIN,OXIDE][i if north else 2-i]
        _shed(-.514,-.473+i*.376,.761 if i!=1 else .845,.233,.172,roof)
    _hall(.441,.288,.289,.209,.144,STONE,OXIDE)
    if north:
        for j in 2:
            for i in 2:_tank(.43+i*.32,-.587+j*.296,.121,.278,STONE)
        _lattice(.848,.324,.015,.409,.176,IRON)
    else:
        for i in 3:
            _tank(.357+i*.223,-.529,.094,.205,TIN)
        _stack(.329,-.321,5,2)
        _tank(.818,.288,.129,.388,IRON)
        _round(.818,.288,.3,.134,.084,STONE)
    for i in 4:_truck(-.841+i*.153,.423,OLIVE)
    for i in [-1,1]:
        _pylon(.986,-.013+i*.213,.213)
    _stack(-.228,.381,2,2)
    _treeline(-.944,-.546,8,.135)

func _station(north:bool):
    # West side runs parallel to the sector main line.
    _yard(-.638,0,.85,2.648,ROAD)
    _yard(.386,.067,1.113,2.325,DUST)
    for offset in [-.903,-.719]:
        _yard(offset,0,.144,2.584,BARK,.009)
        for i in 45:
            _b(offset,-1.255+.057*i,.011,.114,.023,.008,IRON)
        for s in [-1,1]:_b(offset+.034*s,0,.021,.011,2.551,.011,TIN)
        for s in [-1,1]:_b(offset,1.277*s,.02,.116,.041,.036,OXIDE)
    for i in 6:
        var z:=-1.078+i*.312
        _b(-.904,z,.03,.115,.303,.036,DARK)
        _b(-.904,z,.066,.114,.281,.079,OXIDE if i%3 else OLIVE)
        _slope(-.904,z,.145,.126,.298,.027,.054,.296,IRON)
        for side in [-1,1]:
            for j in range(-2,3):_b(-.904+.057*side,z+.055*j,.068,.012,.009,.072,IRON)
    _b(-.477,0,.009,.29,2.367,.052,STONE)
    for i in 10:
        var z:=-1.08+.241*i
        _b(-.514,z,.062,.019,.023,.197,IRON)
        _b(-.514,z,.234,.223,.025,.02,STEEL)
    _slope(-.514,0,.259,.255,2.248,.044,.033,2.257,TIN if north else STEEL)
    # Walkway at the west entry. Scissor braces clear the wagon roof and
    # the platform canopy stops short of the parapet.
    for off in [-1.035,-.375]:
        _b(off,0,.01,.024,.113,.318,IRON)
        _b(off,0,.322,.068,.128,.034,STEEL)
        for j in 9:
            _b(off,.084+j*.026,.294-j*.029,.062,.031,.035,STONE)
    _b(-.717,0,.33,.708,.115,.019,STEEL)
    for s in [-1,1]:
        _b(-.717,s*.052,.394,.713,.011,.011,IRON)
        for j in 7:
            _b(-1.021+j*.099,s*.052,.347,.009,.012,.05,IRON)
            _beam(Vector3(-1.021+j*.099,.348,.052*s),Vector3(-.929+j*.099,.394,.052*s),.006,IRON)
    _street(.286,.033,.148,2.412)
    _street(-.304,-1.235,1.484,.113)
    _street(-.304,1.235,1.484,.113)
    _street(.679,.029,.776,.133)
    _yard(-.048,0,.48,1.48,ROAD,.01)
    # Station clock and waiting rooms.
    for s in [-1,1]:
        for j in range(2):
            _hall(-.089,s*(.263+j*.218),.384,.186,.21,BRICK,IRON,2)
        _hall(-.084,s*.715,.325,.177,.177,STONE,OXIDE)
        _pylon(.174,s*.822,.195)
    _hall(-.092,0,.414,.325,.345,STONE,OXIDE if north else IRON,2)
    _b(.013,0,.331,.171,.18,.198,BRICK)
    _b(.013,0,.529,.193,.203,.023,CHALK)
    _slope(.013,0,.552,.215,.223,.17,.022,.02,IRON)
    for s in [-1,1]:
        _b(.013,.093*s,.419,.09,.005,.081,CHALK)
        _b(.013,.097*s,.446,.009,.006,.046,DARK)
        _b(.031,.097*s,.446,.037,.007,.008,DARK)
    _shed(.681,-.757,.467,.322,.22,STEEL)
    _shed(.681,-.367,.467,.22,.16,TIN)
    _stack(.511,.247,4,3)
    _lattice(-.117,-1.011,.012,.36,.201,IRON)
    _tank(.672,.845,.156,.309,STONE)
    _tank(.034,.993,.109,.186,TIN)
    _treeline(.922,.549,5,.12)
    for i in 3:_truck(.428+.13*i,.579,OLIVE)


func _bastion(x:float,z:float,aim:float,high:bool):
    var level:=.32 if high else .25
    _round(x,z,.007,.28,level-.06,Color("7c7667"),.214,8)
    _round(x,z,level-.059,.218,.046,STONE,.222,8)
    _round(x,z,level-.015,.222,.015,Color("737669"),.222,8)
    _round(x,z,level,.175,.027,DARK,.171,16)
    _round(x,z,level+.025,.15,.057,IRON,.139,12)
    _round(x,z,level+.078,.143,.061,OLIVE,.112,12)
    _round(x,z,level+.139,.058,.014,IRON,.058,8)
    var f:=Vector3(cos(aim),.14,sin(aim))
    var r:=Vector3(-f.z,0,f.x)
    for i in [-1,1]:
        var root:Vector3=Vector3(x,level+.055,z)+r*.037*i
        _beam(root+f*.087,root+f*.19,.04,STEEL)
        _beam(root+f*.15,root+f*.325,.024,IRON)
        _beam(root+f*.311,root+f*.354,.03,DARK)

func _fort(east:bool):
    var arr:=[Vector2(-1.,-.347),Vector2(-.69,-.656),Vector2(-.23,-.656),Vector2(0.,-.795),Vector2(.23,-.656),Vector2(.69,-.656),Vector2(1.,-.347),Vector2(1.,.339),Vector2(.711,.65),Vector2(.27,.65),Vector2(.0,.748),Vector2(-.264,.65),Vector2(-.711,.65),Vector2(-1.,.339)]
    var wall:=Color("8d8c77") if east else Color("978376")
    if east:arr=[Vector2(-1.,-.364),Vector2(-.63,-.698),Vector2(.585,-.698),Vector2(.978,-.33),Vector2(.978,.273),Vector2(.51,.72),Vector2(-.63,.72),Vector2(-1.,.364)]
    _yard(0,0,1.835,1.217,ROAD)
    _street(0,.0,2.38,.19)
    _street(0,.0,.16,1.915)
    for i in arr.size():
        var a:Vector2=arr[i]
        var b:Vector2=arr[(i+1)%arr.size()]
        var dir:=a.direction_to(b)
        var cut:=absf(dir.y)>.98 and ((east and a.x<0) or (not east and a.x>0))
        var elements:=[[a,b]]
        if cut:
            var gate:=a.lerp(b,.5)
            elements=[[a,gate-dir*.118],[gate+dir*.118,b]]
            _b(gate.x,gate.y,.196,.161,.279,.045,STONE)
            _b(gate.x,gate.y,.238,.108,.242,.022,wall)
            for j in [-1,1]:
                _b(gate.x,gate.y+j*.146,.018,.155,.066,.208,wall)
                _b(gate.x,gate.y+j*.146,.208,.17,.074,.036,IRON)
        for piece in elements:
            var p:Vector2=piece[0]
            var q:Vector2=piece[1]
            var start:=Vector3(p.x,0.,p.y)
            var end:=Vector3(q.x,0.,q.y)
            var tangent:=Vector3(dir.x,0.,dir.y)
            _beam(start+Vector3.UP*.042-tangent*.022,end+Vector3.UP*.042+tangent*.023,.245,OLIVE,.096)
            _beam(start+Vector3.UP*.093-tangent*.021,end+Vector3.UP*.093+tangent*.022,.195,wall.darkened(.28),.101)
            _beam(start+Vector3.UP*.164-tangent*.012,end+Vector3.UP*.164+tangent*.013,.143,wall,.104)
            _beam(start+Vector3.UP*.228-tangent*.012,end+Vector3.UP*.228+tangent*.012,.162,wall.lightened(.09),.028)
            var lip:=Vector3(dir.y,0.,-dir.x)*.052
            _beam(start+lip+Vector3.UP*.255,end+lip+Vector3.UP*.255,.04,wall,.044)
    var facing:=1. if east else -1.
    for s in [-1,1]:
        _bastion(.657*s,.552*facing,PI*.5*facing-s*.39*facing,true)
        _bastion(.718*s,-.48*facing,PI*.5*facing-s*1.19*facing,false)
    # A tall forward observation post and two buried barracks.
    _slope(-.041,-.037,.007,.514,.41,.363,.432,.339,wall)
    _b(-.041,-.037,.368,.449,.358,.049,STONE)
    _b(-.041,-.037,.417,.322,.285,.049,DARK)
    _b(-.041,-.037,.466,.377,.315,.038,wall)
    _b(-.041,-.037,.5,.211,.202,.041,OLIVE)
    _b(-.041,-.037,.541,.185,.162,.019,DARK)
    _b(-.041,-.037,.558,.212,.203,.021,STONE)
    _lattice(-.103,-.059,.579,.188,.063,IRON)
    for s in [-1,1]:
        _slope(.294*s,-.316*facing,.01,.298,.263,.149,.214,.189,wall)
        _b(.294*s,-.316*facing,.16,.235,.202,.023,OLIVE)
        _b(.294*s,-.207*facing,.032,.13,.026,.075,DARK)
        _truck(.36*s,.239*facing,OLIVE)
    _pylon(.419,.154,.188)
    _pylon(-.442,.154,.188)

func _tenement(x:float,z:float,w:float,d:float,industrial:bool):
    var floor_count:=_dice.randi_range(1,2) if industrial else _dice.randi_range(1,3)
    var h:=.043+.054*floor_count
    var wall:Color=VILLAGE[_dice.randi_range(0,VILLAGE.size()-1)]
    var roof:Color=TILES[_dice.randi_range(0,TILES.size()-1)]
    if industrial:roof=roof.darkened(.12)
    _b(x,z,.009,w+.008,d+.012,.019,IRON)
    _b(x,z,.024,w,d,h-.024,wall)
    for i in floor_count:
        for s in [-1,1]: _window(x+w*.237*s,z,.05+i*.051,w*.181,d+.004,.023,DARK)
    _b(x,z,h,w+.014,d+.014,.008,roof.darkened(.36))
    var roof_h:=minf(.072,d*.369)
    _slope(x,z,h+.008,w+.019,d+.024,roof_h,w*(.643 if _dice.randf()<.36 else 1.04),.004,roof)
    if _dice.randf()<.73:
        _b(x-w*.264,z-d*.146,h,.024,.023,roof_h+.031,BRICK.darkened(.21))

func _crane(x:float,z:float,side:float):
    for s in [-1,1]:
        _b(x+.071*s,z,.006,.024,.277,.039,IRON)
        for t in [-1,1]:
            _beam(Vector3(x+s*.069,.031,z+t*.082),Vector3(x+s*.047,.319,z+t*.044),.024,BRASS.darkened(.22))
        _beam(Vector3(x+s*.069,.031,z+.082),Vector3(x+s*.046,.318,z-.043),.009,IRON)
    _round(x,z,.311,.131,.055,IRON)
    _round(x,z,.368,.11,.034,BRASS.darkened(.18))
    _b(x-.073,z,.402,.216,.129,.092,BRASS)
    _b(x-.074,z,.448,.215,.133,.024,DARK)
    _b(x-.088,z,.496,.199,.148,.013,IRON)
    var pivot:=Vector3(x+.027,.39,z)
    var tip:=Vector3(x+.411,.706,z+side*.11)
    var back:=Vector3(x-.146,.468,z)
    var top:=Vector3(x-.071,.68,z)
    for s in [-1,1]:
        _beam(pivot+Vector3.BACK*s*.047,tip+Vector3.BACK*s*.017,.019,BRASS)
        _beam(back+Vector3.BACK*.054*s,top,.015,IRON)
    _beam(top,tip,.009,IRON)
    _beam(back,pivot,.018,STEEL)
    _beam(top,pivot,.021,BRASS)
    _beam(tip,tip-Vector3.UP*.239,.007,IRON)
    _b(tip.x,tip.z,tip.y-.267,.032,.032,.052,DARK)
    for i in 5:
        var point:=pivot.lerp(tip,(i+.5)/5.)
        _beam(point+Vector3.BACK*.036,point-Vector3.BACK*.036,.015,BRASS)

func _dock():
    _yard(.985,0,.715,2.322,STEEL)
    _b(1.329,0,-.271,.042,2.375,.297,STONE)
    for i in 17:
        _b(1.356,-1.124+i*.141,-.239,.023,.026,.289,IRON)
    for s in [-1,1]:
        _crane(1.194,s*.738,s)
        _stack(.811,s*.788-.111,2,4)
        _tank(.876,s*.287,.114,.221,TIN)
    _stack(.792,-.042,3,2)
    # Fortified quay is the east edge of this pad. The barge is moored below it.
    var x:=1.674
    for j in 2:
        var y:=-.27+j*.118
        var mat:=BRICK if j==0 else IRON
        var half_width:=.143+j*.009
        _b(x,0,y,half_width*2,1.113,.121 if j==0 else .077,mat)
        for s in [-1,1]:
            _b(x,s*.591,y,half_width*1.62,.094,.107 if j==0 else .082,mat)
            _b(x,s*.653,y,half_width*1.08,.05,.107 if j==0 else .077,mat)
    _b(x,0,-.073,.282,1.05,.027,STEEL)
    for s in [-1,1]:
        _b(x+.141*s,0,-.062,.013,1.114,.029,STONE)
        _b(x,s*.239,-.051,.247,.279,.049,OXIDE if s>0 else TIN)
        for i in 5:_b(x,s*.239-.11+i*.055,-.001,.249,.01,.009,IRON)
    _b(x,.468,-.049,.243,.173,.134,CHALK)
    _b(x,.461,.078,.224,.152,.041,HOLE)
    _b(x,.461,.119,.25,.177,.024,TIN)
    _round(x,.543,.142,.034,.099,OXIDE)
    _round(x,.543,.243,.035,.024,IRON)
    _b(x,-.49,-.045,.026,.025,.242,CHALK)
    _b(x,-.49,.167,.119,.015,.013,DARK)
    _beam(Vector3(x,-.49,.174),Vector3(x,.471,.197),.005,IRON)
    _beam(Vector3(x,-.49,.173),Vector3(x,-.64,-.067),.005,IRON)

func _mine():
    _yard(-.929,-.13,.723,1.266,ROAD)
    _shed(-.946,-.485,.508,.337,.222,IRON)
    _b(-.97,.039,.012,.264,.218,.177,BRICK)
    _b(-.97,.039,.186,.295,.231,.029,TIN)
    for side in [-1,1]:
        var z:float=.039+.08*side
        var apex:=Vector3(-.939,.663,z)
        _beam(Vector3(-1.086,.048,z),apex,.034,IRON)
        _beam(Vector3(-.647,.043,z),apex,.04,OXIDE)
        for i in 4:
            var h:=.287+i*.09
            _beam(Vector3(-1.086,.048,z).lerp(apex,h/.663),Vector3(-.647,.043,z).lerp(apex,h/.663),.018,IRON)
    _b(-.939,.039,.65,.315,.219,.034,OXIDE)
    _b(-.939,.039,.775,.356,.245,.02,IRON)
    for side in [-1,1]:
        var z:float=.039+.071*side
        for i in 14:
            var a:=TAU*i/14.
            var b:=TAU*(i+1)/14.
            var centre:=Vector3(-.939,.714,z)
            var p:=centre+Vector3(cos(a),sin(a),0.)*.083
            var q:=centre+Vector3(cos(b),sin(b),0.)*.083
            _beam(p,q,.015,STEEL)
            if i%2==0:_beam(centre,p,.008,IRON)
    _beam(Vector3(-.946,.31,-.409),Vector3(-.939,.731,.039),.012,IRON)
    _beam(Vector3(-1.194,.071,.628),Vector3(-.971,.173,.135),.082,STEEL,.041)
    for i in 7:
        _round(-.998+_dice.randf_range(-.172,.172),.756+_dice.randf_range(-.168,.168),.002,.154,_dice.randf_range(.09,.176),DARK,.031,7)

func _civic(x:float,z:float):
    _yard(x,z,.39,.422,ROAD,.01)
    _b(x,z,.021,.199,.364,.202,STONE)
    _windows(x,z,.036,.204,.367,.165,3,2)
    _slope(x,z,.223,.256,.405,.115,.003,.403,OXIDE)
    _b(x,z+.122,.056,.132,.139,.342,CHALK)
    _b(x,z+.122,.394,.151,.159,.02,BRICK)
    _windows(x,z+.122,.414,.105,.105,.077,2,1)
    _b(x,z+.122,.41,.103,.103,.088,STONE)
    _b(x,z+.122,.492,.143,.143,.022,IRON)
    _slope(x,z+.122,.514,.166,.166,.215,.022,.022,IRON)
    _round(x,z+.122,.717,.012,.075,BRASS)

func _town(port:bool):
    var sign_x:=1. if port else -1.
    # Handed blocks keep taller warehouses by the waterfront, with a narrow civic square.
    for i in 4:
        var x:=(-1.015+i*.447)*sign_x
        var w:=.407 if i<3 else .34
        for j in 5:
            var z:=-.942+j*.468
            if i==2 and j==2:
                _civic(x,z)
                continue
            _yard(x,z,w-.012,.375+_dice.randf_range(-.023,.034),DUST.darkened(_dice.randf_range(.006,.19)))
            if j==0 and i==3:
                _hall(x,z,.294,.144,.172,STONE,IRON,2,true)
                _pylon(x+.051,z+.139,.212)
                continue
            if i==0 and (j==0 or j==4):
                _treeline(x-.103,z-.138,4,.091)
                _treeline(x+.103,z-.123,4,.087)
                continue
            for k in 2:
                var whole:=_dice.randf()<.211
                for m in (1 if whole else 2):
                    var px:=x if whole else x+(m-.5)*w*.492
                    var pz:=z+(k-.5)*.186+_dice.randf_range(-.014,.014)
                    var dx:=(.86 if whole else .375)*w+_dice.randf_range(-.023,.008)
                    _tenement(px,pz,dx,_dice.randf_range(.111,.147),not port)
    for i in 5:
        _street(sign_x*(-1.237+.445*i),0,.074 if i!=4 else .111,2.333)
    for j in 6:
        var z:=-1.176+j*.47
        _street(sign_x*-.314,z,1.952,.08)
        if j in [1,4]:
            _truck(sign_x*(-.341 if j==1 else -.788),z+.036,OLIVE)
        if j in [2,3]:
            _pylon(sign_x*.478,z+.06,.207)
    if port:
        _street(-1.283,0,.133,.106)
        _dock()
    else:
        _street(1.261,0,.176,.102)
        _street(1.214,.137,.086,.328)
        _street(.937,.237,.542,.07)
        _mine()

