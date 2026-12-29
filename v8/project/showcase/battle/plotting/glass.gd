extends Control
## Printed survey and removable tactical overlays share the same metre-to-pixel transform.
const Chart=preload("survey.gd")
const STOCK=Chart.PAPER
const INK=Color("263b46")
const SEA=Color("1a6250")
const OXIDE=Color("923b31")
const COBALT=Color("255779")
const WHITE=Color("ecead7")
const PAPER=Color("cecbb3")
const GOLD=Color("ffd077")
const DARK=Color("101611")
const SKY=Color("8fdaff")
const RED=Color("ff8968")
const OWN=Color("c5ff9e")
var host
var hits={}
var pilot_signs:Dictionary={}
var font
var nums
var region:Rect2
var ppm:float

func _ready():
    texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    font=host.face
    nums=host.numbers

func pick(at:Vector2)->int:
    var best:=-1
    var distance:=19.
    for id in hits:
        var d=hits[id].distance_to(at)
        if d<distance:
            best=id%100
            distance=d
    if best<0:
        for id in pilot_signs:
            if pilot_signs[id].has_point(at):return id
    return best

func txt(at:Vector2,s:String,px:=15,c:=WHITE,align:=1,numeric:=false):
    var f=nums if numeric else font
    if align:at.x-=f.get_string_size(preload("res://content/words.gd").display(s),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*(.5 if align==1 else 1.)

    draw_string(f,at.round(),preload("res://content/words.gd").display(s),HORIZONTAL_ALIGNMENT_LEFT,-1,px,c)

func line(a,b,tint=WHITE,width:=1.):
    draw_line(a,b,tint,width,true)

func _draw():
    if not host or host.selected<0:return
    region=host.region
    ppm=host.ppm
    hits.clear()
    pilot_signs.clear()
    draw_rect(region.grow(6),Color("777b6a"),false)
    draw_rect(region.grow(5),DARK)
    if host.is_pad():
        preload("../../arena/blockout/print.gd").draw(self,host)
    else:_mill()
    _orders()

func _mill():
    Chart.draw(self,region,host.paper_variant!=0)
    var a=region.position
    var b=region.end
    var alpha=Color("233e4945")
    for i in range(1,9):
        var x=a.x+region.size.x*(i-.5)/8.
        var y=a.y+region.size.y*(i-.5)/8.
        if i<8:
            var p=a+region.size*i/8.
            line(Vector2(p.x,a.y),Vector2(p.x,b.y),alpha)
            line(Vector2(a.x,p.y),Vector2(b.x,p.y),alpha)
            for j in range(1,8):
                var cross=Vector2(p.x,a.y+region.size.y*j/8.)
                line(cross-Vector2(4,0),cross+Vector2(4,0),Color("233e4966"))
                line(cross-Vector2(0,4),cross+Vector2(0,4),Color("233e4966"))
        txt(Vector2(x,a.y-11),String.chr(64+i),15,PAPER,1,true)
        txt(Vector2(a.x-16,y+5),str(i),14,PAPER,1,true)
        txt(Vector2(b.x+16,y+5),str(i),14,PAPER,1,true)
    for i in range(0,161,5):
        var x=a.x+i*ppm
        line(Vector2(x,a.y),Vector2(x,a.y+(9 if i%20==0 else 4)),INK)
    for i in 16:
        draw_rect(region.grow(-i),Color(0,0,0,(16.-i)*.005),false,1.)
    # Register marks sit on the glass, away from movement corridors.
    for i in 4:
        var p=Vector2(a.x+14 if i%2==0 else b.x-14,a.y+14 if i<2 else b.y-14)
        line(p,p+Vector2(20 if i%2==0 else -20,0),INK,1.8)
        line(p,p+Vector2(0,20 if i<2 else -20),INK,1.8)
    var legend=Vector2(a.x,b.y+22)
    txt(legend,"部署图",14,PAPER,0)
    var center=region.get_center().x
    for i in 3:
        var p=Vector2(center-121+i*93,b.y+17)
        var tint=[OWN,SKY,RED][i]
        glyph(p,-PI*.5,tint,.63)
        txt(p+Vector2(16,6),["分队","友军","敌军"][i],14,PAPER,0)
    var start=Vector2(b.x-20*ppm-44,b.y+16)
    line(start,start+Vector2(ppm*20.,0),WHITE,1.5)
    for j in 5:
        var t=start+Vector2(ppm*5.*j,0)
        line(t+Vector2(0,3),t-Vector2(0,4),WHITE)
    txt(Vector2(b.x,b.y+21),"20 m",14,PAPER,2,true)
    var north=host._project(Vector3(147,0,25))
    draw_circle(north,19,Chart.CREAM,true,-1,true)
    draw_circle(north,19,INK,false,1.35,true)
    txt(north+Vector2(0,-22),"N",15,INK,1,true)
    var tip=north+Vector2(0,-14)
    draw_colored_polygon(PackedVector2Array([tip,tip+Vector2(8,24),tip+Vector2(0,20),tip+Vector2(-8,24)]),OXIDE)
    line(tip,tip+Vector2(0,26),INK,1.5)

func _orders():
    var op=host.op
    if host.preparing():draw_band()
    if op.mission and op.mission.truck_team>=0:convoy(op.mission)
    else:zone(op)
    if host.preparing():formation()
    elif op.result=="" and op.roster[host.selected].status=="reserve":entries()
    var contacts=host.scene.contacts()
    for local in [false,true]:
        for item in contacts:
            var own=host.cards.has(item.id)
            if own!=local:continue
            var p=host._project(item.position)
            if not region.has_point(p):continue
            if item.disabled:
                for signum in [-1,1]:
                    var d=Vector2(5,signum*5)
                    line(p-d,p+d,DARK,4)
                    line(p-d,p+d,PAPER,1.5)
                continue
            var tint=OWN if own else SKY if item.team==0 else RED
            if own:
                hits[item.id]=p
                if item.id==host.selected or item.id==host.active_id:
                    ring(p,18.,GOLD)
                var badge=p+Vector2(-24 if p.x<region.get_center().x else 24,12)
                draw_circle(badge,10,DARK,true,-1,true)
                txt(badge+Vector2(0,5),"%02d"%(item.id+1),13,tint,1,true)
                hits[100+item.id]=badge
            glyph(p,item.heading,tint,1.)
            if op.mission and op.mission.kind=="support" and item.id in op.mission.protected:
                ring(p,15,SKY)

func ring(p,r,tint):
    draw_circle(p,r,DARK,false,3.8,true)
    draw_circle(p,r,tint,false,1.9,true)

func glyph(p,heading,tint,scale_factor):
    draw_set_transform(p,heading,Vector2.ONE*scale_factor)
    var outline=PackedVector2Array([Vector2(-8,-8),Vector2(3,-8),Vector2(11,0),Vector2(3,8),Vector2(-8,8),Vector2(-6,0),Vector2(-8,-8)])
    draw_colored_polygon(outline,tint)
    draw_polyline(outline,DARK,2.,true)
    line(Vector2(-4,-3),Vector2(2,-3),DARK,2.)
    line(Vector2(-4,3),Vector2(2,3),DARK,2.)
    draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)

func label(p,s,tint):
    var w=font.get_string_size(preload("res://content/words.gd").display(s),HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+16
    var r=Rect2(p-Vector2(w*.5,13),Vector2(w,26))
    draw_rect(r,Chart.CREAM)
    draw_rect(r,tint,false,1.)
    txt(p+Vector2(0,5),s,15,tint)

func zone(op):
    var p=host._project(host.scene.objective)
    var r:float=host.scene.radius*ppm
    var tint=OXIDE if op.contested or op.holder<0 else COBALT if op.holder==0 else OXIDE
    draw_circle(p,r,Color(tint,.13),true,-1,true)
    draw_circle(p,r,Color(Chart.CREAM,.9),false,4.,true)
    draw_circle(p,r,tint,false,1.9,true)
    for i in 4:
        var d=Vector2.RIGHT.rotated(i*PI*.5)
        line(p+d*(r-6),p+d*(r+8),tint,2.5)
    var value=absf(op.progress)
    if op.mission:value=op.mission.progress
    if value>0:draw_arc(p,r+5,-PI*.5,TAU*value-PI*.5,72,COBALT if op.progress>=0 else OXIDE,3.,true)
    var tag=p-Vector2(0,r+26)
    var s="夺取"
    if op.mission:s={"defense":"防守","support":"接应","assault":"突破","recover":"收容"}.get(op.mission.kind,s)
    var seal=tag-Vector2(24,0)
    draw_circle(seal,16,Chart.CREAM,true,-1,true)
    draw_circle(seal,15,tint,false,2.,true)
    txt(seal+Vector2(0,7),"A",20,tint,1,true)
    var strip=Rect2(seal+Vector2(16,-12),Vector2(47,24))
    draw_rect(strip,tint)
    txt(strip.get_center()+Vector2(0,6),s,15,Chart.CREAM)
    if op.mission and op.mission.kind=="recover":
        var box=host._project(op.mission.CASE_AT)
        draw_rect(Rect2(box-Vector2(8,5),Vector2(16,10)),DARK)
        draw_rect(Rect2(box-Vector2(8,5),Vector2(16,10)),GOLD,false,2.)
        line(box+Vector2(8,0),box+Vector2(r+43,0),GOLD)
        label(box+Vector2(r+69,0),"构件",OXIDE)
    if op.mission and op.mission.kind=="support" and not host.scene.started:
        for id in op.mission.protected:
            var spot=host._project(op.mission.drop(id,Vector3.ZERO))
            ring(spot,11,COBALT)
            txt(spot+Vector2(0,6),"+",19,COBALT)

func convoy(mission):
    var path=PackedVector2Array()
    var tint=COBALT if mission.truck_team==0 else OXIDE
    for point in mission.course:path.append(host._project(point))
    draw_polyline(path,Chart.CREAM,5,true)
    draw_polyline(path,tint,2.5,true)
    for i in range(1,path.size()):
        var along=path[i]-path[i-1]
        var d=along.normalized()
        var orth=d.orthogonal()
        for j in ceili(along.length()/65.):
            var p=path[i-1]+d*along.length()*(j+.5)/ceili(along.length()/65.)
            for s in [-1,1]:line(p,p-d*7+orth*s*5,tint,2.4)
    ring(path[-1],7,tint)
    label(path[-1]+Vector2(59,0),"接收点" if mission.truck_team==0 else "驶离点",tint)
    var truck=host.scene.convoy
    var q=host._project(truck.global_position) if truck else path[0]
    draw_rect(Rect2(q-Vector2(8,13),Vector2(16,26)),DARK)
    draw_rect(Rect2(q-Vector2(5,10),Vector2(10,20)),tint)
    line(q-Vector2(5,4),q+Vector2(5,-4),DARK,2.)
    var side=Vector2(88,-45) if q.y>region.get_center().y else Vector2(94,17)
    var name_at=q+side
    line(q+Vector2(9,0),name_at+Vector2(-30,0),tint,1.3)
    label(name_at,"运输车",tint)

func entries():
    for i in 2:
        var r:Rect2=host.spawns[i].get_rect()
        var center=r.get_center()
        var pos=host.ready_drops[i]
        var okay=pos.is_finite()
        var preview=i==(host.hover_lane if host.hover_lane>=0 else host.lane)
        var tint=OXIDE if not okay else SEA if preview else COBALT
        var p=host._project(pos if okay else host.scene.spawns[i])
        var active=host.lane==i
        var d=1 if i else -1
        var lead=PackedVector2Array([p+Vector2(7*d,7),center+Vector2(-30*d,-18),center+Vector2(0,-18)])
        draw_polyline(lead,Chart.CREAM,4.,true)
        draw_polyline(lead,tint,1.7,true)
        if preview and okay:
            ring(p,15,tint)
            glyph(p,host.scene._arrival_heading(0),tint,.94)
        else:
            ring(p,7,tint)
        var body=r.grow(-4)
        draw_rect(body.grow(2),Chart.CREAM)
        draw_rect(body,tint if active else Chart.CREAM)
        draw_rect(body,tint,false,1.5)
        if active:draw_rect(body.grow(-3),Chart.CREAM,false,1.)
        txt(center+Vector2(0,6),host.gate(i) if okay else "入口阻塞",17,Chart.CREAM if active else tint)

func draw_band():
    var band:Rect2=host.plan.band
    var r=Rect2(region.position+band.position*ppm,band.size*ppm)
    draw_rect(r,Color(SEA,.19))
    draw_rect(r,SEA,false,1.7)
    for j in 2:
        var x=r.position.x if j==0 else r.end.x
        for k in 2:
            var p=Vector2(x,r.position.y if k==0 else r.end.y)
            line(p,p+Vector2(15 if j==0 else -15,0),SEA,3.)
            line(p,p+Vector2(0,12 if k==0 else -12),SEA,3.)
    var seal=Rect2(r.position.x,r.end.y+5,105,24)
    draw_rect(seal,SEA)
    txt(seal.get_center()+Vector2(0,5),"西 场 布 阵 区" if host.is_pad() else "南 场 布 阵 区",14,Chart.CREAM)
    if host.is_pad():return
    var allies:=0
    for row in host.op.roster:
        if row.owner=="ally" and row.eta==0.:
            if not host.op.mission or row.id not in host.op.mission.protected:allies+=1
    if allies>0 and (not host.op.mission or host.op.mission.truck_team<0):
        for i in mini(allies,2):
            var x=74 if i==0 else 86
            var a=host._project(Vector3(x,0,127))
            var b=host._project(Vector3(x,0,106))
            draw_dashed_line(a,b,COBALT,2.,7.)
            draw_polyline(PackedVector2Array([b+Vector2(-5,9),b,b+Vector2(5,9)]),COBALT,2.5,true)
        var p=host._project(Vector3(80,0,118))
        draw_rect(Rect2(p-Vector2(35,11),Vector2(70,22)),Chart.CREAM)
        txt(p+Vector2(0,5),"友军轴线",14,COBALT)

func formation():
    var draft=host.plan
    for pass_no in 2:
        for id in draft.role.size():
            if draft.role[id]==draft.HOLD:continue
            var selected=id==host.selected
            if selected!=(pass_no==1):continue
            var p=host._project(draft.positions[id])
            var active=host.dragging==id
            hits[id]=p
            if active and host.ghost.is_finite():
                draw_circle(p,13,Color(SEA,.35),false,1.7,true)
                p=host._project(host.ghost)
                if not region.has_point(p):continue
            var shade=OXIDE if active and host.drag_note!="" else SEA
            var direction=Vector2.RIGHT.rotated(draft.headings[id])
            var lateral=direction.orthogonal()
            var aim=PackedVector2Array([p+direction*31,p+direction*15+lateral*8,p+direction*15-lateral*8])
            draw_colored_polygon(aim,shade)
            draw_polyline(aim,Chart.CREAM,1.,true)
            draw_circle(p,15,Chart.CREAM,true,-1,true)
            draw_circle(p,13,shade,true,-1,true)
            txt(p+Vector2(0,5),"%02d"%(id+1),15,Chart.CREAM,1,true)
            if selected or id==host.active_id:
                for arc in 4:
                    var offset=PI*.5*arc+.22
                    draw_arc(p,18.,offset,offset+1.13,15,INK,2.1,true)
            if draft.role[id]==draft.PILOT:
                var badge=p+Vector2(0,27)
                if draft.headings[id]>0. and draft.headings[id]<PI:badge=p-Vector2(0,27)
                var rect=Rect2(badge-Vector2(20,10),Vector2(40,20))
                pilot_signs[id]=rect
                draw_rect(rect,shade)
                txt(badge+Vector2(0,5),"亲驾",13,Chart.CREAM)
