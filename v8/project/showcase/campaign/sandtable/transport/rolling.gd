extends RefCounted
## All vehicles face local -Z. The origin is at the middle of the wheelbase,
## on the road or rail plane. Reuse one mesh per livery throughout the map.
const Draft=preload("casting.gd")
const GLASS:=Color("1b3439")
const TYRE:=Color("262929")
const CHARCOAL:=Color("343732")
const PLATE:=Color("48463c")
const RIM:=Color("838771")
const DULL:=Color("6e644d")
const LINEN:=Color("dfd3ac")
const BAND:=Color("efc35a")
const ORANGE:=Color("b94626")
const RED:=Color("933426")
const PINE:=Color("35645b")

static func truck(mat:Material,n:int)->ArrayMesh:
    var d:=Draft.new()
    var body:Color=[Color("737149"),Color("ae9663"),Color("78503b"),Color("59604a")][n%4]
    d.box(0.,.013,0.,.052,.014,.133,CHARCOAL)
    for z in [-.047,.020,.047]:
        d.tube(Vector3(-.032,.011,z),Vector3(.032,.011,z),.0115,TYRE,8)
        for s:float in [-1.,1.]:
            d.tube(Vector3(.032*s,.011,z),Vector3(.034*s,.011,z),.006,body,8)
    # Bonnet, split windscreen, roof, bumper, mudguards and headlamps.
    d.box(.0,.024,-.044,.062,.017,.051,body)
    d.box(.0,.034,-.037,.058,.022,.031,GLASS)
    d.box(.0,.049,-.037,.062,.008,.034,body.lightened(.08))
    d.box(.0,.032,-.060,.045,.009,.023,body)
    d.box(.0,.025,-.071,.037,.014,.003,CHARCOAL)
    d.box(.0,.015,-.073,.065,.005,.005,RIM)
    d.box(.0,.039,-.053,.003,.015,.003,body)
    d.box(.0,.017,.071,.06,.005,.005,PLATE)
    for s:float in [-1.,1.]:
        d.box(.024*s,.026,-.071,.008,.006,.004,LINEN)
        d.box(.029*s,.039,-.051,.003,.015,.004,body)
        d.box(.029*s,.039,-.023,.004,.015,.008,body)
        d.box(.031*s,.015,.067,.006,.005,.008,ORANGE)
    d.box(.0,.022,.027,.066,.008,.09,body)
    if n%4==1:
        d.tube(Vector3(0.,.041,-.014),Vector3(0.,.041,.065),.0225,Color("ba8940"),12)
        for z in [-.004,.052]:
            d.tube(Vector3(0.,.041,z),Vector3(0.,.041,z+.006),.024,PLATE)
        d.box(.0,.065,.024,.023,.006,.014,RIM)
    elif n%4==2:
        for s:float in [-1.,1.]:
            d.box(.03*s,.035,.027,.006,.023,.087,body)
            for z in [-.009,.027,.057]:
                d.box(.013*s,.037,z,.025,.025,.026,Color("a99665"))
                d.box(.013*s,.049,z,.004,.003,.028,DULL)
    else:
        var cloth:Color=Color("928667") if n==0 else Color("6e715b")
        d.box(.0,.036,.027,.064,.021,.088,body)
        d.box(.0,.043,.027,.058,.027,.086,cloth)
        d.box(.0,.057,.027,.047,.009,.086,cloth)
        for z in [-.008,.024,.057]:
            d.box(.0,.061,z,.049,.003,.003,DULL)
            for s:float in [-1.,1.]:d.box(.029*s,.05,z,.003,.018,.003,DULL)
    return d.finish(mat)

static func wagon(mat:Material,n:int)->ArrayMesh:
    var d:=Draft.new()
    var engine:=n==0
    var length:=.316 if engine else .241
    var l:=length*.5
    d.box(0.,.039,0.,.110,.018,length,CHARCOAL)
    d.box(0.,.027,0.,.062,.012,length+.019,PLATE)
    for s:float in [-1.,1.]:
        var z:=s*(l-.044)
        d.box(0.,.022,z,.099,.019,.065,PLATE)
        for f:float in [-1.,1.]:
            var p:=Vector3(0,.015,z+.018*f)
            d.tube(p-Vector3.RIGHT*.048,p+Vector3.RIGHT*.048,.015,TYRE,10)
            for side:float in [-1.,1.]:
                d.tube(p+Vector3.RIGHT*.048*side,p+Vector3.RIGHT*.051*side,.009,RIM,8)
        d.box(s*.054,.045,.0,.006,.011,length,RED if engine else DULL)
    if engine:
        d.box(.0,.078,.0,.104,.061,.313,PINE)
        d.box(.0,.076,.0,.106,.01,.315,LINEN)
        d.box(.0,.114,-.001,.102,.02,.256,PINE)
        d.box(.0,.126,-.001,.095,.009,.244,Color("747d74"))
        d.box(.0,.137,.0,.043,.015,.038,CHARCOAL)
        for s:float in [-1.,1.]:
            # Two-ended diesel cab.
            d.box(.0,.114,s*.132,.10,.031,.049,GLASS)
            d.box(.0,.101,s*.154,.103,.010,.010,BAND)
            d.box(.0,.115,s*.155,.005,.038,.005,PINE)
            d.box(.0,.134,s*.128,.110,.01,.060,Color("abc1ac"))
            d.box(.0,.059,s*.158,.096,.022,.012,RED)
            d.box(.0,.123,s*.160,.015,.012,.006,LINEN)
            d.box(.0,.044,s*.164,.114,.009,.012,PLATE)
            for k in 7:
                d.box(s*.053,.100,(k-3)*.027,.007,.028,.020,CHARCOAL)
            d.tube(Vector3(0.,.131,s*.063),Vector3(0.,.137,s*.063),.026,DULL,12)
            d.tube(Vector3(0.,.137,s*.063),Vector3(0.,.14,s*.063),.020,CHARCOAL,12)
            for f:float in [-1.,1.]:
                d.box(s*.046,.114,.154*f,.009,.036,.006,PINE)
                d.box(s*.03,.062,.164*f,.011,.009,.006,LINEN)
    elif n==1:
        d.tube(Vector3(.0,.087,-.111),Vector3(.0,.087,.111),.049,Color("c6b892"),16)
        for j in [-.08,-.03,.03,.08]:
            d.tube(Vector3(.0,.087,j),Vector3(.0,.087,j+.008),.05,PLATE,16)
        d.tube(Vector3(.0,.126,.0),Vector3(.0,.144,.0),.016,DULL)
        d.box(.034,.133,.0,.016,.005,.197,PLATE)
    else:
        var col:=RED if n==2 else Color("825439")
        if n==2:
            d.box(.0,.086,.0,.099,.075,.224,col)
            d.box(.0,.125,.0,.110,.014,.230,RIM)
            d.box(.0,.135,.0,.086,.010,.230,Color("97988c"))
        else:
            d.box(.0,.071,.0,.098,.043,.221,CHARCOAL)
            d.box(.0,.09,.0,.082,.016,.20,Color("41443e"))
        for s:float in [-1.,1.]:
            d.box(s*.051,.074,.0,.009,.058,.222,col)
            d.box(.0,.074,s*.111,.110,.058,.009,col)
            d.box(s*.051,.104,.0,.011,.007,.227,col.lightened(.15))
            for k in range(-3,4):
                d.box(s*.056,.082,.034*k,.006,.074 if n==2 else .055,.008,col.lightened(.065))
    return d.finish(mat)
