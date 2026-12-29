extends RefCounted
## Three different fabrication eras, all sharing the same abutment datum.
const Draft=preload("casting.gd")
const SAND:=Color("beac85")
const MORTAR:=Color("8b836d")
const PIER:=Color("8e8c7b")
const SEAL:=Color("58584c")
const IRON:=Color("474b42")
const RED:=Color("ab472b")
const ENAMEL:=Color("d26236")
const PRIMER:=Color("70321e")
const RIVET:=Color("da9360")
const GREEN:=Color("49615b")
const SLATE:=Color("61766b")
const LINEN:=Color("d4c69d")
const YELLOW:=Color("dc9c38")
const DECK:=Color("766f5e")
const PATH:=.254

static func cast(i:int,mat:Material)->ArrayMesh:
    var d:=Draft.new()
    roadway(d)
    match i:
        0:viaduct(d)
        1:bowstring(d)
        2:east(d)
    return d.finish(mat)

static func roadway(d):
    d.box(0.,PATH-.012,0.,.198,.024,2.0,DECK)
    d.box(0.,.2195,0.,.216,.021,2.0,SEAL)
    for s:float in [-1.,1.]:
        d.box(s*.097,.256,0.,.024,.016,2.,PIER)
        d.box(s*.078,.255,0.,.005,.002,2.,LINEN)
        for f in [-1.,1.]:
            d.box(s*.115,.113,f*.944,.052,.273,.117,MORTAR)
            d.box(s*.115,.256,f*.944,.061,.027,.129,SAND)
            d.box(s*.115,.306,f*.947,.041,.078,.064,IRON)
            d.box(s*.115,.346,f*.947,.05,.008,.071,YELLOW)
            d.box(s*.115,.317,f*.947,.043,.018,.066,YELLOW)
    for f in [-1.,1.]:
        d.box(0.,.091,f*.927,.235,.237,.146,MORTAR)
        d.box(0.,.207,f*.925,.251,.022,.149,SAND)
        for i in 2:d.box(0.,.255,f*(.868+.016*i),.166,.002,.005,IRON)

static func pier(d,x:float,z:float,w:float,l:float,h:float):
    d.box(x,.015,z,w+.025,.060,l+.025,SEAL)
    d.box(x,h*.5,z,w,h,l,PIER)
    d.box(x,h-.012,z,w+.016,.026,l+.015,SAND)
    for s:float in [-1.,1.]:
        var p:=Vector3(x+w*.5*s,-.015,z)
        d.tube(p,p+Vector3.UP*(h-.004),l*.49,MORTAR,8)
        d.tube(p+Vector3.UP*(h-.003),p+Vector3.UP*(h+.016),l*.53,SAND,8)

static func viaduct(d):
    # Four segmental stone arches. Each voussoir has a separate face and soffit.
    for j in range(-1,2):pier(d,0.,j*.466,.254,.078,.214)
    for j in 4:
        var center:=(j-1.5)*.466
        var slices:=15
        for k in slices:
            var a:=PI*k/slices
            var b:=PI*(k+1)/slices
            var key:=k==7
            var u:=Vector3(0,.039+.130*sin(a),center-.200*cos(a))
            var v:=Vector3(0,.039+.130*sin(b),center-.200*cos(b))
            var U:=Vector3(0,.039+.168*sin(a),center-.233*cos(a))
            var V:=Vector3(0,.039+.168*sin(b),center-.233*cos(b))
            var stone:=SAND.lightened(.11) if key else SAND.darkened(.04*((j*5+k*3)%4))
            var r:=Vector3.RIGHT*.119
            d.quad(u+r,v+r,v-r,u-r,SEAL)
            for s:float in [-1.,1.]:
                var q:=Vector3.RIGHT*s*(.120 if not key else .125)
                var side:=Vector3.RIGHT*s*.113
                var A:=Vector3(0.,.231,U.z)
                var B:=Vector3(0.,.231,V.z)
                if s>0:
                    d.quad(U+q,V+q,v+q,u+q,stone)
                    d.quad(A+side,B+side,V+side,U+side,MORTAR)
                    d.quad(U+q,U+side,V+side,V+q,PIER)
                else:
                    d.quad(U+q,u+q,v+q,V+q,stone)
                    d.quad(A+side,U+side,V+side,B+side,MORTAR)
                    d.quad(V+q,V+side,U+side,U+q,PIER)
    for s:float in [-1.,1.]:
        d.box(s*.11,.235,.0,.031,.023,2.,SAND)
        d.box(s*.103,.281,.0,.024,.048,2.,MORTAR)
        for i in 23:
            d.box(s*.104,.307,(i-11)*.086,.034,.012,.084,SAND.darkened(.04*(i%3)))
        for i in range(-2,3):
            var z:=i*.466
            d.box(s*.111,.267,z,.048,.129,.062,PIER)
            d.box(s*.111,.335,z,.056,.02,.074,SAND)

static func arcpoint(x:float,i:int)->Vector3:
    var t:=(i-6)/6.
    return Vector3(x,.292+.415*(1.-t*t),.886*t)

static func bowstring(d):
    for s:float in [-1.,1.]:
        pier(d,0.,s*.818,.32,.083,.208)
        d.box(.0,.217,s*.82,.355,.025,.126,PRIMER)
        var x:=s*.135
        d.box(x,.241,0.,.042,.057,1.832,RED)
        d.box(x,.266,0.,.051,.012,1.835,ENAMEL)
        d.box(x,.215,0.,.05,.013,1.84,PRIMER)
        d.box(x,.290,0.,.008,.013,1.86,IRON)
        # Main arch, inner chord and Warren lattice.
        for i in 12:
            var a:=arcpoint(x,i)
            var b:=arcpoint(x,i+1)
            var v:=Vector3.DOWN*.075
            d.beam(a,b,.043,.033,RED)
            d.beam(a+Vector3.UP*.018,b+Vector3.UP*.018,.052,.009,ENAMEL)
            d.beam(a+v,b+v,.026,.019,PRIMER)
            if i>0:
                d.beam(a,Vector3(x,.266,a.z),.018,.015,RED)
                d.beam(a+Vector3(s*.010,0,0),Vector3(x+s*.010,.266,a.z),.005,.018,ENAMEL)
                d.box(x,a.y,a.z,.055,.048,.034,RED)
                d.box(x+s*.027,a.y,a.z,.004,.018,.016,RIVET)
                d.box(x,.278,a.z,.046,.031,.041,RED)
            d.beam(a+v*(i%2),b+v*((i+1)%2),.015,.013,ENAMEL)
            if i>0 and i<11:
                var low:=Vector3(x,.27,b.z if i<6 else a.z)
                d.beam(low,(a if i<6 else b)+v,.012,.012,RED)
        for j in [-1.,1.]:
            d.box(x,.255,j*.865,.077,.105,.084,RED)
            d.box(x,.307,j*.865,.082,.013,.086,ENAMEL)
            d.box(x,.360,j*.866,.051,.114,.063,PRIMER)
            d.box(x,.419,j*.866,.059,.012,.082,ENAMEL)
            d.box(x,.444,j*.866,.022,.032,.025,YELLOW)
        # Continuous steel roadside rail and posts.
        for j in 25:
            d.box(s*.094,.289,(j-12)*.072,.006,.052,.006,IRON)
        d.box(s*.094,.316,0.,.009,.006,1.78,LINEN)
    for i in range(2,11):
        var a:=arcpoint(-.135,i)
        var b:=arcpoint(.135,i)
        d.beam(a,b,.021,.014,RED)
        d.box(.0,.223,a.z,.286,.019,.023,PRIMER)
        if i==2 or i==10:
            d.beam(a-Vector3.UP*.068,b-Vector3.UP*.068,.017,.019,ENAMEL)
            for j in 6:
                d.beam(a+Vector3(j*.045,-.068*(j%2),0.),a+Vector3((j+1)*.045,-.068*((j+1)%2),0.),.009,.010,RED)
        if i<10:
            d.beam(a,arcpoint(.135,i+1),.008,.009,PRIMER)
            d.beam(b,arcpoint(-.135,i+1),.008,.009,PRIMER)

static func east(d):
    # Road and railway share concrete footings, but use independent spans.
    const TRACK:=.27
    for t in [-.875,0.,.875]:pier(d,.132,t,.565,.113,.199)
    d.box(TRACK,.220,0.,.215,.036,2.0,IRON)
    d.box(TRACK,.239,0.,.197,.01,2.0,SEAL)
    for s:float in [-1.,1.]:
        d.box(TRACK,.106,s*.94,.25,.223,.118,PIER)
        for x in [s*.115,TRACK+s*.113]:
            d.box(x,.224,0.,.034,.044,1.92,GREEN)
            d.box(x,.205,0.,.044,.013,1.93,SLATE)
            d.box(x,.261,0.,.014,.030,1.93,SLATE)
        for i in 17:
            var z:=(i-8)*.11
            d.box(s*.101,.293,z,.010,.090,.012,GREEN)
            if i<16:d.beam(Vector3(s*.101,.276,z),Vector3(s*.101,.333,z+.11),.009,.009,GREEN)
        d.box(s*.101,.334,0.,.017,.017,1.78,SLATE)
        var x:=TRACK+s*.106
        for i in 13:
            var z:=(i-6)*.15
            d.box(x,.365,z,.025,.264,.024,GREEN)
            d.box(x,.499,z,.033,.028,.044,SLATE)
            d.box(x,.265,z,.037,.046,.041,IRON)
            if i<12:
                d.beam(Vector3(x,.27,z),Vector3(x,.49,z+.15),.016,.017,SLATE)
                d.beam(Vector3(x,.49,z),Vector3(x,.27,z+.15),.011,.012,GREEN)
        d.box(x,.495,0.,.031,.026,1.834,GREEN)
        d.box(x,.513,0.,.036,.009,1.837,SLATE)
    for i in 13:
        var z:=(i-6)*.15
        d.box(TRACK,.487,z,.218,.019,.019,GREEN)
        if i<12:
            d.beam(Vector3(TRACK-.104,.499,z),Vector3(TRACK+.104,.499,z+.15),.010,.012,SLATE)
        if i%6==0:
            d.box(TRACK,.46,z,.211,.022,.019,YELLOW)
            for j in 7:d.box(TRACK-.09+j*.030,.46,z,.013,.0225,.021,IRON)
