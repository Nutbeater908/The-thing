extends "interior_art_shapes.gd"
## T2 saddle and split cabin. All detail stays in the same indexed groups
## used for damage and inspection. Gun assemblies live on the moving mounts.
const Sight=preload("geometry/furniture.gd")
const CREW_LAYOUT="res://showcase/inspection/interior_refit"
const PILOT_OFFSET=Vector3(.383,-.062,-.354)
const HIP=Vector3(-.003,-.836,.640)
static var cache:Dictionary={}

const BAKED:="res://showcase/t2/geometry/interior_bank.res"
const AUTHORING_FILES:=[
    "res://showcase/t2/interior_art.gd", "res://showcase/t2/interior_art_shapes.gd",
    "res://showcase/t2/geometry/furniture.gd", CREW_LAYOUT+".json", CREW_LAYOUT+".bin"
]

# Editor/test builds can compare all authoring inputs, even if their timestamps
# changed during a checkout. Exported builds contain compiled scripts only.
static func signature()->PackedStringArray:
    var digests:=PackedStringArray()
    for path in AUTHORING_FILES:digests.append(FileAccess.get_md5(path))
    return digests

static func baked_meshes()->Dictionary:
    if not ResourceLoader.exists(BAKED):return {}
    var bank:=ResourceLoader.load(BAKED)
    if not bank:return {}
    if OS.has_feature("editor") and bank.get_meta("inputs",PackedStringArray())!=signature():
        push_warning("T2 interior changed. Using procedural geometry. Rebuild with tests/bake_t2_interior.gd.")
        return {}
    return bank.get_meta("meshes",{})

static func meshes()->Dictionary:
    if cache.is_empty():cache=baked_meshes()
    if cache.is_empty():cache=new().build()
    return cache

func build()->Dictionary:
    powerpack()
    cooling()
    stores()
    structure()
    station()
    optics()
    driveline()
    harness()
    finish()
    shared_driver()
    return output

# Only the crew figure is shared with the fleet. Keep its face order so a
# recorded face index still resolves to the correct limb in the crew table.
func shared_driver():
    var meta:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(CREW_LAYOUT+".json"))
    var f:=FileAccess.open(CREW_LAYOUT+".bin",FileAccess.READ)
    var cursor:=0
    for key in meta.groups:
        var row:Array=meta.groups[key]
        var n:=int(row[0])
        var ni:=int(row[1])
        if key!="HUMAN":
            cursor+=24*n+4*ni
            continue
        f.seek(cursor)
        var points:=f.get_buffer(12*n).to_vector3_array()
        for i in points.size():
            var v:=points[i]
            # The source has two sub-micron rings at the poles of the eyes.
            # Expand just those rings to ~0.1 mm before translating the pilot:
            # otherwise single-precision frame space collapses adjacent vertices.
            if absf(v.y-1.06878)<.00001:
                var pole:=Vector3(.03748845,1.06878,signf(v.z)*.03347)
                if v.distance_squared_to(pole)<1e-10:v=pole+(v-pole)*145.
            points[i]=v+PILOT_OFFSET
        var arrays:=[]
        arrays.resize(Mesh.ARRAY_MAX)
        arrays[Mesh.ARRAY_VERTEX]=points
        arrays[Mesh.ARRAY_NORMAL]=f.get_buffer(12*n).to_vector3_array()
        arrays[Mesh.ARRAY_INDEX]=f.get_buffer(4*ni).to_int32_array()
        var pilot:=ArrayMesh.new()
        pilot.resource_name="T2_HUMAN"
        pilot.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
        output["HUMAN"]=pilot
        return
    assert(false,"Shared crew figure not found")

func powerpack():
    part("ENG")
    # A tall opposed pair of cylinder banks below the rear cooling deck.
    var shaft:=Vector3(-1.151,.7,0.)
    box(-1.15,.515,0.,.621,.234,.479,.052)
    box(-1.15,.395,0.,.556,.06,.394,.025)
    drum(shaft,X,.673,.206,20,.014)
    box(-1.125,.827,0.,.623,.168,.185,.031)
    for q:float in [-1.,1.]:
        var axis:=Vector3(0.,.899,.438*q).normalized()
        var along:=X.cross(axis)
        for i in 5:
            var p:=Vector3(-1.39+.119*i,.858,.183*q)
            drum(p,axis,.343,.058,10)
            drum(p+axis*.083,axis,.088,.072,10)
            for t in [-.054,-.011,.032]:drum(p+axis*float(t),axis,.017,.069,10,0.)
            var outlet:=p+Vector3(.0,.048,.066*q)
            bar(outlet,outlet+Z*q*.099,.024)
        pad(Vector3(-1.152,1.039,.269*q),X,along,.658,.163,.077,.029)
        pad(Vector3(-1.152,1.073,.286*q),X,along,.587,.125,.027,.022)
        bar(Vector3(-1.437,.906,.35*q),Vector3(-.883,.906,.35*q),.034,12)
        for x:float in [-1.395,-1.15,-.905]:
            drum(Vector3(x,.906,.35*q),X,.024,.041,10)
            stud(Vector3(x,1.092,.295*q),axis,.017)
    drum(shaft-X*.347,X,.035,.177,20)
    drum(shaft-X*.373,X,.03,.101,16)
    bolts(shaft-X*.367,-X,.141,8,.013)
    drum(shaft+X*.334,X,.043,.154,18)
    part("COUPLING")
    var joint:=Vector3(-.766,.7,0.)
    drum(joint,X,.101,.095,16)
    for dx:float in [-.029,.029]:
        drum(joint+X*dx,X,.018,.124,16)
        bolts(joint+X*(dx+.009),X,.112,8,.01)
    part("GEN")
    var p:=Vector3(-.531,.70,0.)
    drum(p,X,.362,.244,24,.017)
    for i in 16:
        var ny:=Y.rotated(X,TAU*i/16.)
        pad(p+ny*.249,X,ny.cross(X),.271,.029,.026,.004)
    for s:float in [-1.,1.]:
        drum(p+X*.138*s,X,.032,.271,24)
        drum(p+X*.179*s,X,.035,.199,20)
        bolts(p+X*.197*s,X*s,.171,8,.012)
    box(-.525,.978,0.,.199,.086,.18,.018)
    for s:float in [-1.,1.]:drum(Vector3(-.525,1.032,.049*s),Y,.042,.027,8)
    for z:float in [-.17,.17]:box(-.511,.434,z,.276,.103,.097)

func cooling():
    part("RAD")
    box(-1.039,1.265,0.,.741,.104,1.203,.025)
    for i in 17:box(-1.376+i*.042,1.322,0.,.015,.038,1.136,0.)
    for s:float in [-1.,1.]:
        var fan:=Vector3(-1.04,1.386,.297*s)
        ring(fan,Y,.092,.274,.016,28)
        drum(fan,Y,.105,.063,18)
        drum(fan+Y*.058,Y,.025,.037,12)
        for j in 9:
            var u:=X.rotated(Y,TAU*j/9.)
            var v:=u.cross(Y).rotated(u,.32)
            pad(fan+u*.149,u,v,.191,.076,.012,.018)
        for j in 3:
            var u:=X.rotated(Y,TAU*j/3.)
            pad(fan+u*.148+Y*.047,u,u.cross(Y),.265,.02,.022,.004)
        for x:float in [-1.358,-.712]:
            box(x,1.35,s*.56,.082,.149,.09)
            stud(Vector3(x,1.427,s*.56),Y,.016)
    part("FUEL")
    for q:float in [-1.,1.]:
        var z:=.647*q
        box(-.998,.697,z,.888,.564,.313,.072)
        for x:float in [-1.331,-.991,-.679]:
            pad(Vector3(x,.699,z),Z,Y,.34,.584,.043,.043)
            stud(Vector3(x,.759,z+q*.172),Z*q,.014)
        box(-1.,.407,z,.813,.037,.255,.015)
        drum(Vector3(-1.222,1.002,z),Y,.06,.061,12)
        drum(Vector3(-1.222,1.041,z),Y,.023,.076,10)
        for y:float in [.55,.829]:box(-.976,y,z+q*.16,.721,.029,.022)
    part("PLUMB")
    for s:float in [-1.,1.]:
        var z:=s*.411
        pipe([Vector3(-1.296,.902,.349*s),Vector3(-1.296,.906,z),Vector3(-1.281,.949,z),
            Vector3(-1.281,1.132,z),Vector3(-1.213,1.166,z),Vector3(-.866,1.166,z),Vector3(-.818,1.209,z),Vector3(-.818,1.24,z)],.026)
        drum(Vector3(-1.281,1.036,z),Y,.042,.034,10)
        pipe([Vector3(-.644,.968,.613*s),Vector3(-.644,1.046,.613*s),Vector3(-.68,1.083,.584*s),
            Vector3(-.777,1.083,.404*s),Vector3(-.838,1.043,.371*s),Vector3(-.887,.929,.35*s)],.017)

func stores():
    part("BAT")
    for i in 5:
        var x:float=-.107+i*.15
        for j in 2:
            var y:=.39+j*.217
            box(x,y,-.782,.14,.195,.149,.015)
            box(x,y,-.862,.115,.152,.022,.018)
            box(x,y+.089,-.783,.141,.033,.164,.006)
            for k:float in [-1.,1.]:
                drum(Vector3(x+k*.038,y+.119,-.792),Y,.03,.015,8)
                stud(Vector3(x+k*.032,y+.047,-.874),-Z,.009)
        box(x,.75,-.792,.149,.016,.027,.003)
    part("BUS")
    box(-.026,.625,.181,.304,.531,.194,.031)
    box(-.026,.63,.283,.271,.442,.036,.012)
    for k in 4:
        var y:=.497+.083*k
        for s:float in [-1.,1.]:
            var z:=.176+s*.044
            drum(Vector3(.134,y,z),X,.052,.031,10)
            drum(Vector3(.166,y,z),X,.033,.02,8)
        box(-.025,y,.304,.205,.037,.028,.005)
    for j in 3:drum(Vector3(-.117+.09*j,.91,.179),Y,.065,.028,10)
    part("MAG")
    # Two sealed inboard B8 boxes share the module ID. The T73 drum and
    # guided stores move with their mounts and never enter this assembly.
    for z:float in [.448,.722]:
        box(.264,.445,z,.687,.431,.236,.029)
        box(.264,.663,z,.696,.049,.246,.013)
        for x:float in [-.027,.148,.367,.55]:
            pad(Vector3(x,.446,z),Z,Y,.254,.438,.031,.015)
        for x:float in [.063,.466]:
            box(x,.69,z,.083,.024,.142,.007)
        for i in 7:
            box(.091+i*.055,.461,z+.118,.023,.276,.023,.007)
    part("TRANSFER")
    for p in [Vector3(.067,.713,.448),Vector3(.456,.713,.722)]:
        box(p.x,p.y,p.z,.157,.083,.152,.017)
        box(p.x,p.y+.041,p.z,.162,.014,.162,.005)
    part("FEED")
    chute([Vector3(.456,.756,.722),Vector3(.456,.815,.722),Vector3(.456,.837,.785),Vector3(.456,.831,.956)])
    chute([Vector3(.067,.756,.448),Vector3(.067,.858,.448),Vector3(.033,1.053,.448),
        Vector3(-.082,1.071,.361),Vector3(-.082,1.071,-.711),Vector3(-.054,1.032,-.808),
        Vector3(.032,.853,-.808),Vector3(.111,.837,-.808),Vector3(.421,.837,-.808),
        Vector3(.456,.832,-.842),Vector3(.456,.831,-.956)])

func chute(path:Array):
    pipe(path,.046,8)
    for i in range(1,path.size()):
        var a:Vector3=path[i-1]
        var b:Vector3=path[i]
        var axis:=(b-a).normalized()
        var u:=(X if absf(axis.x)<.85 else Z)
        u=(u-axis*axis.dot(u)).normalized()
        var d:=a.distance_to(b)
        var n:=maxi(1,roundi(d/.064))
        for k in n:
            pad(a.lerp(b,(k+.5)/n),u,axis.cross(u),.116,.082,d*.78/n,.011)

func structure():
    part("BULK")
    plate(Vector3(-.253,0.,0.),Z,Y,[
        [-.76,.29],[-.711,.142],[.703,.142],[.759,.223],[.759,1.085],
        [.675,1.21],[-.657,1.21],[-.76,1.102]],.037,.007)
    for z:float in [-.607,.011,.578]:
        box(-.274,.692,z,.019,.939,.048)
    for y:float in [.227,1.151]:box(-.231,y,0.,.02,.025,1.3)
    ring(Vector3(-.253,.957,.142),X,.066,.047,.015,12)
    for i in 2:
        part("LINL" if i==0 else "LINR")
        var z:float=-.686 if i==0 else .021
        plate(Vector3(0.,0.,z),X,Y,[[-.179,.206],[.921,.206],[.921,.581],[.642,.941],[-.179,.941]],.015,.003)
        for y:float in [.241,.868]:
            box(.233,y,z,.77,.031,.022,.004)
        for x:float in [-.146,.478]:box(x,.552,z,.034,.641,.023,.004)
        if i==1:
            for y:float in [.683,.726]:ring(Vector3(.787,y,z),Z,.035,.028,.006,12)
    part("RACK")
    for z:float in [-.564,.552]:
        box(-.427,.281,z,1.763,.073,.078,.011)
        box(-1.337,.33,z,.114,.106,.191)
    for x:float in [-1.31,-.673]:
        box(x,.34,0.,.081,.071,1.411,.012)
        for z:float in [-.349,.349]:box(x,.414,z,.068,.155,.049,.009)
    for z:float in [-.639,.01,.744]:
        box(.343,.164,z,1.148,.067,.078,.011)
    for x:float in [-.122,.573]:
        box(x,.19,0.,.073,.055,1.682,.009)
    for z:float in [-.586,-.146]:box(1.099,.189,z,.749,.046,.057,.009)
    for z:float in [-.396,-.226]:box(1.624,.167,z,.526,.042,.034,.008)
    box(1.39,.172,-.354,.072,.04,.454,.007)
    box(1.844,.205,-.311,.115,.056,.226,.013)
    for z:float in [-.782,.717]:
        for x:float in [-.137,.509]:box(x,.227,z,.071,.094,.134,.007)
    for z:float in [-.137,.137]:box(-.517,.322,z,.285,.181,.073,.016)

func station():
    part("CONTROL")
    var z:=PILOT_OFFSET.z
    # Suspended seat and controls meet the shared crew's hips, hands and soles.
    drum(Vector3(.357,.155,z),Y,.151,.148,14)
    pad(Vector3(.383,.238,z),X,Z,.467,.448,.089,.052)
    var up:=Vector3(-.081,.997,0.).normalized()
    pad(Vector3(.135,.584,z),Z,up,.408,.694,.067,.056)
    pad(Vector3(.101,.93,z),Z,Y,.269,.181,.079,.033)
    for s:float in [-1.,1.]:
        var arm:=.24*s+z
        box(.413,.484,arm,.414,.073,.071,.013)
        box(.314,.386,arm,.056,.194,.057,.011)
        var grip:=Vector3(.594,.545,arm)
        drum(grip,Y,.09,.042,12)
        bar(grip,grip+Vector3(.042,.125,0.),.016)
        var ankle:=Vector3(1.253,.223,z+.131*s)
        pad(ankle,X,Z,.25,.151,.038,.016)
        pad(ankle+Vector3(.1,.087,0.),Z,Vector3(.188,.982,0.),.152,.167,.027,.014)
    var dash:=Vector3(.852,.693,z)
    var v:=Vector3(.281,.9597,0.).normalized()
    var n:=Z.cross(v)
    pad(dash,Z,v,.47,.223,.134,.036)
    pad(dash+n*.067,Z,v,.428,.191,.017,.024)
    for i in 4:
        var gauge:=dash+n*.079+Z*(-.153+.102*i)+v*.022
        drum(gauge,n,.017,.042,12)
        ring(gauge+.011*n,n,.013,.039,.008,12)
        for s:float in [-1.,1.]:
            stud(gauge-v*.083+Z*.023*s,n,.011)
    for s:float in [-1.,1.]:
        var p:=dash+Z*.219*s
        pipe([p,p+X*.095,p+Vector3(.216,-.111,0.),p+Vector3(.267,-.413,0.)],.014)
        drum(p+Vector3(.267,-.433,0.),Y,.111,.029,10)

func optics():
    part("OPT_UP")
    var p:Vector3=Sight.MAIN
    ocular(p,X,.214,.112)
    for s:float in [-1.,1.]:
        var axis:=Vector3(1.,0.,.624*s).normalized()
        var offset:=Vector3(-.624,0.,s).normalized()*.106
        var lens:=Vector3(1.262,p.y-.004,p.z+s*.132)+offset+axis*.021
        ocular(lens,axis,.159,.09)
    pad(p-X*.231-Y*.027,Z,Y,.48,.126,.182,.022)
    for s:float in [-1.,1.]:
        var q:=p-X*.397+Z*.083*s-Y*.018
        drum(q,X,.178,.051,14)
        drum(q-X*.102,X,.053,.057,14)
        ring(q-X*.137,X,.028,.054,.011,16)
    part("OPT_LOW")
    var normal:Vector3=Sight.LOW_NORMAL
    var window:Vector3=Sight.LOW
    var size:Vector2=Sight.LOW_SIZE
    ocular(window,normal,size.x,size.y)
    var joint:=window-normal*.214-X*.027-Y*.013
    pad(joint,-Z,Y,.208,.108,.156,.021)
    drum(joint-X*.117,X,.125,.049,14)
    drum(joint-X*.179,X,.042,.058,12)
    ring(joint-X*.208,X,.036,.052,.013,14)

func ocular(p:Vector3,n:Vector3,w:float,h:float):
    var u:=Vector3(n.z,0.,-n.x).normalized()
    var v:=n.cross(u)
    pad(p-n*.006,u,v,w,h,.022,.01)
    pad(p-n*.033,u,v,w+.02,h+.022,.037,.011)
    pad(p-n*.097,u,v,w*.82,h*.94,.123,.011)
    pad(p-n*.152,u,v,w*.91,h,.023,.006)
    for s:float in [-1.,1.]:stud(p+u*(w*.5+.005)*s-n*.014,n,.007)

func driveline():
    part("DRIVE_TERMS")
    var axis:=Vector3(HIP.x,HIP.y,0.)
    # The bridge carries a split reduction pack. Its faces terminate at the
    # live yaw pivots of the legs and stay fixed to the frame when walking.
    drum(Vector3(0.,-.182,0.),Y,.426,.151,18)
    for y:float in [-.048,-.139,-.303]:
        drum(Vector3(0.,y,0.),Y,.041,.183,20)
    box(.0,-.397,.0,.384,.142,.891,.039)
    for i in 7:box(-.163+i*.056,-.397,0.,.018,.163,.694,.004)
    for s:float in [-1.,1.]:
        var out:=Z*s
        var hip:=axis+out*HIP.z
        drum(axis+out*.34,out,.532,.116,18)
        drum(axis+out*.303,out,.288,.163,18)
        for j in 5:drum(axis+out*(.193+j*.054),out,.017,.177,16)
        drum(hip-out*.13,out,.066,.184,20)
        drum(hip-out*.076,out,.054,.172,20)
        drum(hip-out*.028,out,.056,.108,18)
        bolts(hip-out*.046,out,.139,8,.012)
        var p:=Vector3(.012,-.553,.465*s)
        drum(p,Y,.261,.079,14)
        drum(p-Y*.144,Y,.167,.071,12)
        for y:float in [-.481,-.561,-.639]:drum(Vector3(.012,y,.465*s),Y,.019,.087,12)
        pipe([Vector3(.222,.173,.196*s),Vector3(.178,.04,.196*s),Vector3(.171,-.109,.193*s),
            Vector3(.147,-.242,.208*s),Vector3(.131,-.346,.398*s)],.028)

func harness():
    part("POWER")
    for s:float in [-1.,1.]:
        pipe([Vector3(-.525,1.036,.049*s),Vector3(-.525,1.117,.049*s),Vector3(-.474,1.157,.062*s),
            Vector3(-.318,1.157,.101*s),Vector3(-.293,1.095,.132*s),Vector3(-.293,1.014,.139*s)],.019)
    pipe([Vector3(-.302,.977,-.131),Vector3(-.326,.977,-.721),Vector3(-.295,.862,-.772),
        Vector3(-.181,.814,-.782),Vector3(-.107,.755,-.792)],.022)
    pipe([Vector3(-.303,.972,.135),Vector3(-.203,.942,.149),Vector3(-.119,.941,.179)],.022)
    pipe([Vector3(-.027,.381,.183),Vector3(-.027,.301,.183),Vector3(.027,.253,.174),
        Vector3(.109,.182,.117),Vector3(.109,.028,.074)],.023)
    for s:float in [-1.,1.]:
        drum(Vector3(-.3,.992,.137*s),Y,.065,.037,10)
    part("CONTROL_LOOM")
    pipe([Vector3(1.693,.287,-.311),Vector3(1.637,.284,-.311),Vector3(1.579,.295,-.359),
        Vector3(1.495,.3,-.604),Vector3(1.337,.3,-.64),Vector3(1.077,.452,-.641),
        Vector3(.922,.563,-.64),Vector3(.886,.636,-.57)],.017)
    pipe([Vector3(.974,.913,-.354),Vector3(.974,.823,-.354),Vector3(.957,.733,-.354),
        Vector3(.923,.733,-.354)],.017)
    for y:float in [.683,.726]:
        pipe([Vector3(.86,y,-.149),Vector3(.86,y,-.049),Vector3(.701,y,.103),
            Vector3(.273,y,.105),Vector3(.178,y,.129)],.013)
