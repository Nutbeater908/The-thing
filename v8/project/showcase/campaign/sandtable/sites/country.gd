extends Node3D
# The last few buildings along the little dirt roads, and the linesmen's poles.
const Metal=preload("res://showcase/campaign/sandtable/transport/casting.gd")
const TIMBER:=Color("574432")
const SHALE:=Color("3c4140")
const CABLE:=Color("282622")
const PORCELAIN:=Color("a9bea9")
const GLAZING:=Color("353e3d")
const LIME:=Color("d2bf97")
const CLAY:=Color("a05839")
var d=Metal.new()

func shed(p:Vector3,u:Vector3,v:Vector3,w:float,l:float,h:float,roof:Color,wall:Color):
    var a:=u*w*.5
    var b:=v*l*.5
    var top:=p+Vector3.UP*h
    d.cuboid(p+Vector3.UP*(h-.058)*.5,a,Vector3.UP*(h+.058)*.5,b,wall)
    var height:=Vector3.UP*l*.33
    var ridge:=top+height
    for side:float in [-1.,1.]:
        d.cap(top+a*side-b*side,top+a*side+b*side,ridge+a*side,wall)
        var eave:Vector3=top+b*side*1.17
        d.beam(eave,ridge,w+.022,.009,roof)
        var lintel:=top-Vector3.UP*h*.42+b*1.018*side
        d.cuboid(lintel+u*w*.184,u*.012,Vector3.UP*.016,v*.003,GLAZING)
        d.cuboid(lintel-u*w*.201-Vector3.UP*.012,u*.016,Vector3.UP*.031,v*.003,TIMBER)
    if w>.17:
        d.cuboid(ridge+u*w*.275,u*.012,Vector3.UP*.039,v*.011,CLAY)

func farm(land,loc:Vector2,i:int):
    var best:=Vector2.INF
    for lane in land.lanes:
        for q in lane:
            if (loc-q).length_squared()<best.length_squared():best=loc-q
    var away:=best.normalized()
    var anchor:=loc+away*(clampf(best.length(),.195,.27)-best.length())
    var v:=Vector3(away.x,0,away.y)
    var u:=Vector3.UP.cross(v)
    var p:=Vector3(anchor.x,land.ground(anchor.x,anchor.y)+.012,anchor.y)
    shed(p,u,v,.188,.121,.081,CLAY if i%3 else SHALE,LIME)
    var side:Vector3=p+u*.206+v*.042
    side.y=land.ground(side.x,side.z)+.009
    shed(side,u,v,.122,.088,.06,SHALE if i%3 else CLAY,TIMBER)
    var a:=p-u*.162-v*.012
    a.y=land.ground(a.x,a.z)
    d.tube(a-Vector3.UP*.022,a+Vector3.UP*.132,.036,Color("a09a80"),10)
    d.tube(a+Vector3.UP*.128,a+Vector3.UP*.137,.042,SHALE,10)
    var prev:=Vector3.ZERO
    for j in range(7):
        var at:=p-v*.095+u*(-.178+.060*j)
        at.y=land.ground(at.x,at.z)
        d.tube(at-Vector3.UP*.009,at+Vector3.UP*.049,.0046,TIMBER,4)
        if j!=0 and j!=3:
            d.beam(prev+Vector3.UP*.03,at+Vector3.UP*.03,.004,.012,TIMBER)
        prev=at

func lines(land,track,start:float,end:float,side:float):
    var m:=ceili((end-start)/.635)
    var prev:=Vector3.ZERO
    var arm:=Vector3.ZERO
    for j in m+1:
        var pose:Transform3D=track.pose(lerpf(start,end,float(j)/m))
        var anchor:Vector3=pose.origin+pose.basis.x*.166*side
        anchor.y=land.ground(anchor.x,anchor.z)
        var top:=anchor+Vector3.UP*.221
        var bar:=pose.basis.x*.065
        d.tube(anchor-Vector3.UP*.028,top,.009,TIMBER,6)
        d.beam(top-bar,top+bar,.012,.012,TIMBER)
        for s:float in [-1.,1.]:
            var t:=top+bar*s*.78
            var cap:=t+Vector3.UP*.018
            d.tube(t,cap,.008,PORCELAIN,6)
            if j==0:continue
            var a:=prev+arm*s*.78+Vector3.UP*.018
            var last:=a
            for n in range(1,7):
                var f:=n/6.
                var b:=a.lerp(cap,f)-Vector3.UP*.15*f*(1.-f)
                d.beam(last,b,.002,.0026,CABLE)
                last=b
        prev=top
        arm=bar

func build(land,network):
    for i in land.huts.size():farm(land,land.huts[i],i)
    for span in [[1.,5.46],[7.45,10.18],[11.56,13.65],[16.32,18.7],[19.85,22.5],[24.99,29.33]]:
        lines(land,network.rail_routes[0],span[0],span[1],-1.)
    for i in [1,2]:
        var branch=network.rail_routes[i]
        lines(land,branch,branch.total-8.66,branch.total-.61,-1. if i==1 else 1.)
    var buffer:Vector3=network.rail_routes[1].at(.036)
    for s:float in [-1.,1.]:
        var p:=buffer+Vector3.BACK*.04*s
        d.beam(p+Vector3.RIGHT*.062,p+Vector3.UP*.066,.014,.015,SHALE)
    d.box(buffer.x,buffer.y+.064,buffer.z,.024,.032,.127,CLAY)
    var cast:=MeshInstance3D.new()
    cast.name="Farmsteads"
    cast.mesh=d.finish(network.material)
    add_child(cast)
    d=null
