extends RefCounted
## Shared mill survey redrawn from the battle's collision and floor footprints.
const PAPER=preload("chart_stock.png")
const BLUE=Color("304658")
const RED=Color("913f2e")
const CREAM=Color("ece2c6")
const LINES=Color("334c54a9")

static func _footprint(o:Array,r:Rect2,k:Vector2)->Rect2:
    var size:=Vector2(o[2],o[3])*k
    return Rect2(r.position+Vector2(o[0],o[1])*k-size*.5,size).intersection(r)

static func _hatch(c,box:Rect2,step:float,ink:Color):
    var w:=box.size.x
    var h:=box.size.y
    var d:=step
    while d<w+h-.5:
        c.draw_line(box.position+Vector2(maxf(0,d-h),minf(d,h)),box.position+Vector2(minf(d,w),maxf(0,d-w)),ink,1.,true)
        d+=step

static func _block(c,box:Rect2,ink:Color):
    if box.size.x<2.8 or box.size.y<2.8:
        c.draw_rect(box,BLUE)
        return
    c.draw_rect(box,ink)
    c.draw_rect(box,BLUE,false,1.15)
    if box.size.x>19. and box.size.y>19.:
        _hatch(c,box,7.,Color("34495275"))
        c.draw_line(Vector2(box.position.x,box.end.y),box.end,BLUE,2.)
        c.draw_line(Vector2(box.end.x,box.position.y),box.end,BLUE,2.)

static func draw(c,r:Rect2,grey:bool):
    var paper_size:=PAPER.get_size()
    c.draw_rect(r,CREAM)
    c.draw_texture_rect_region(PAPER,r,Rect2(paper_size*Vector2(.09,.06),paper_size*Vector2(.82,.87)),Color(.90,.94,.99) if grey else Color(1.,1.,1.))
    var k:=r.size/Vector2(160.,176.)
    # A two-pass road stroke keeps intersections open.
    for outline in [true,false]:
        for o in c.host._sites:
            if o[6]!="road":continue
            var box:=_footprint(o,r,k)
            if outline:c.draw_rect(box.grow(.85),Color("837c68"))
            else:c.draw_rect(box,Color("f4efda"))
    for o in c.host._sites:
        if o[6]=="road":
            var box:=_footprint(o,r,k)
            var delta:=Vector2(box.size.x*.5,0.) if box.size.x>box.size.y else Vector2(0.,box.size.y*.5)
            c.draw_dashed_line(box.get_center()-delta,box.get_center()+delta,Color("8573508c"),.85,6.)
        elif o[6]=="track":
            var rail:=_footprint(o,r,k)
            var x:=rail.get_center().x
            for side in [-4.,4.]:
                c.draw_line(Vector2(x+side,rail.position.y),Vector2(x+side,rail.end.y),BLUE,1.5)
            for y in range(ceili(rail.position.y),floori(rail.end.y),6):
                c.draw_line(Vector2(x-7,y),Vector2(x+7,y),LINES,1.4)
        elif o[6]=="pad" and o[7]=="floor":
            var b:=_footprint(o,r,k)
            c.draw_rect(b,Color("87a2a830"))
            c.draw_rect(b,LINES,false,1.)
            for i in range(1,int(b.size.y/(10*k.y))):
                var p:=b.position+Vector2(0.,k.y*10.*i)
                c.draw_line(p,p+Vector2(b.size.x,0),Color("35485934"),1.)
    for o in c.host._sites:
        var box:=_footprint(o,r,k)
        if not box.has_area():continue
        if o[7]=="tank":
            var mid:=box.get_center()
            var rad:=box.size.x*.5
            c.draw_circle(mid,rad,Color("7b8b8457"))
            c.draw_circle(mid,rad,BLUE,false,1.8,true)
            c.draw_circle(mid,rad*.72,BLUE,false,1.,true)
            c.draw_circle(mid,2.3,BLUE)
        elif o[7]=="solid":
            _block(c,box,Color("51667c5e") if o[6] in ["wall","brick"] else Color("70674f8a"))
        elif o[7]=="deck":
            _block(c,box,Color("bea06266"))
    # Press marks, folds and lettering form a separate print pass under the orders.
    for d in [Vector2.RIGHT,Vector2.DOWN]:
        var v=r.size*d*.5
        var offset=d.orthogonal()
        c.draw_line(r.get_center()-v,r.get_center()+v,Color("48372224"),2.)
        c.draw_line(r.get_center()-v+offset,r.get_center()+v+offset,Color("fffffff0"),.5)
    var paper:=Color("e4e1d1") if grey else CREAM
    for tag in [[80,39,"轧 制 大 厅",17],[132,109,"料  跨",14],[42,106,"堆 场",14],[117,18,"北  场",14],[136,31,"罐 区",14]]:
        if tag[0]==80 and c.host.op.mission and c.host.op.mission.truck_team>=0:tag[0]=92
        var center:=r.position+Vector2(tag[0],tag[1])*k
        var h:int=tag[3]
        var span:float=c.font.get_string_size(preload("res://content/words.gd").display(tag[2]),HORIZONTAL_ALIGNMENT_LEFT,-1,h).x*.5+5.
        var back:=Rect2(center-Vector2(span,h*.78),Vector2(span*2.,h*1.56))
        c.draw_rect(back,Color(paper,.93))
        c.txt(center+Vector2(0.,h*.37),tag[2],h,BLUE,1)
    var title:=Rect2(r.position+Vector2(119.,163.)*k-Vector2(84,17),Vector2(168,34))
    c.draw_rect(title,paper)
    c.draw_rect(title,RED,false,1.5)
    c.draw_rect(title.grow(-3),RED,false,.75)
    c.txt(title.position+Vector2(11,23),"北河  /  轧钢区",15,RED,0)
    c.txt(title.position+Vector2(155,23),"07",18,RED,2,true)
    c.draw_rect(r.grow(-3),Color("354854a9"),false,.9)
