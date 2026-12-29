extends RefCounted
const DARK:=Color("0a1012")
const SHELL:=Color("323c3c")
const LIP:=Color("827f6b")
const FACE:=Color("122322f9")
const SCALE:=Color("f1e3b8")
const NEEDLE:=Color("ff8153")
const GLOW:=Color("abe5be")

static func screw(c:Control,p:Vector2):
    c.draw_circle(p+Vector2.DOWN,3.5,DARK,true,-1,true)
    c.draw_circle(p,3.,LIP,true,-1,true)
    c.draw_line(p+Vector2(-1.9,1.3),p+Vector2(1.9,-1.3),DARK,1.2,true)

static func panel(c:Control,r:Rect2):
    var a:=r.position
    var b:=r.end
    var path:=PackedVector2Array([a+Vector2(5,0),Vector2(b.x-5,a.y),Vector2(b.x,a.y+5),b-Vector2(0,5),b-Vector2(5,0),Vector2(a.x+5,b.y),Vector2(a.x,b.y-5),a+Vector2(0,5),a+Vector2(5,0)])
    c.draw_colored_polygon(path.slice(0,8),SHELL)
    c.draw_polyline(path,DARK,2.7,true)
    c.draw_line(a+Vector2(5,1),Vector2(b.x-5,a.y+1),LIP,1.,true)
    c.draw_rect(r.grow(-5.),DARK)
    c.draw_rect(r.grow(-7.),FACE)
    c.draw_rect(r.grow(-7.),Color("7e877761"),false,1.)

static func trim(c:Control,p:Vector2,r:float):
    c.draw_circle(p+Vector2(1,2),r+3.,DARK,true,-1,true)
    c.draw_circle(p,r,SHELL,true,-1,true)
    c.draw_arc(p,r-1.,-PI*.93,-.21,60,LIP,1.4,true)
    c.draw_circle(p,r-6.,DARK,true,-1.,true)
    c.draw_circle(p,r-9.,FACE,true,-1.,true)
    c.draw_arc(p,r-10.,0.,TAU,96,Color("7c806555"),1.4,true)
    for i in 4:screw(c,p+Vector2.from_angle(PI*.25+i*PI*.5)*(r-4.))

static func speedometer(c,p:Vector2,speed:float):
    trim(c,p,65.)
    var start:=PI*.8
    var span:=PI*1.4
    for i in 31:
        var d:=Vector2.from_angle(start+span*i/30.)
        var col:=NEEDLE if i>=28 else SCALE
        c.draw_line(p+d*49.,p+d*(40. if i%5==0 else 45.),col,2. if i%5==0 else 1.,true)
        if i%5==0:c.text(p+d*33.+Vector2(0,4),str(i/5),12,col,1,true)
    var n:=Vector2.from_angle(start+span*clampf(speed/6.,0.,1.))
    c.draw_line(p-10.*n,p+47.*n,DARK,5.,true)
    c.draw_line(p-10.*n,p+47.*n,NEEDLE,2.8,true)
    c.draw_circle(p,6.,DARK,true,-1,true)
    c.draw_circle(p,4.,LIP,true,-1,true)
    c.draw_rect(Rect2(p+Vector2(-30,15),Vector2(60,23)),DARK)
    c.text(p+Vector2(0,32),"%.1f"%speed,19,GLOW,1,true)
    c.text(p+Vector2(0,48),"m/s",11,SCALE,1,true)

static func tape(c,x:float):
    panel(c,Rect2(x-307,3,614,61))
    for dx in [-296,296]:screw(c,Vector2(x+dx,33))
    c.draw_rect(Rect2(x-28,8,56,28),LIP,false,1.5)

static func map_frame(c,p:Vector2):
    panel(c,Rect2(p-Vector2(11,11),Vector2(182,182)))
    for x in [-5,165]:
        for y in [-5,165]:screw(c,p+Vector2(x,y))
    for r in [29.,58.,78.]:
        c.draw_arc(p+Vector2(80,80),r,0.,TAU,96,Color("87d5a866"),1.05,true)

static func guns(c,p:Vector2):
    panel(c,Rect2(p-Vector2(102,24),Vector2(204,48)))
    for dx in [-94,94]:screw(c,p+Vector2(dx,0))
