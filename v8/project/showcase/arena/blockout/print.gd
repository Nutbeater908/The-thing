extends RefCounted
## The printed overlay is projected from the same metric rectangles as collision.
const Survey=preload("../../battle/plotting/survey.gd")
const RUST=Color("8c4934")
const DARK=Color("19231f")
const INK=Color("304653")
const PARCHMENT=Color("e0d8b9")

static func draw(c,desk):
    var r:Rect2=c.region
    var k:float=c.ppm
    var a=r.position
    var b=r.end
    var mid=r.get_center().x
    var y:float=(desk.chart.position.y+a.y)*.5
    c.txt(Vector2(a.x,y-13),"调  车  场     /     对 抗 演 练",24,c.WHITE,0)
    c.txt(Vector2(b.x,y-13),"FIELD    12     •     560 × 360 m",18,PARCHMENT,2,true)
    c.line(Vector2(a.x,y+2),Vector2(b.x,y+2),Color("b4b293aa"))
    c.txt(Vector2(a.x,y+30),"西场出发     ·     协同友军控制中央 A 区",17,c.PAPER,0)
    c.txt(Vector2(b.x,y+30),"北  ↑       每格 40 m",16,c.PAPER,2)
    var img=Survey.PAPER
    c.draw_rect(r,Survey.CREAM)
    c.draw_texture_rect_region(img,r,Rect2(img.get_size()*.08,img.get_size()*.84),Color(.88,.94,.99) if desk.paper_variant else Color.WHITE)
    var items=desk.scene.data.objects
    for row in items:
        if row[6]!="road":continue
        var lane=Survey._footprint(row,r,Vector2.ONE*k)
        c.draw_rect(lane,Color("8a958e55"))
    for i in 15:
        var x=a.x+i*k*40.
        c.line(Vector2(x,a.y),Vector2(x,b.y),Color("30485355"))
        if i<14:c.txt(Vector2(x+20.*k,a.y-12),String.chr(65+i),14,c.PAPER,1,true)
    for i in 10:
        var z=a.y+i*k*40.
        c.line(Vector2(a.x,z),Vector2(b.x,z),Color("30485355"))
        if i<9:
            for x in [a.x-16,b.x+16]:c.txt(Vector2(x,z+20.*k+5),str(i+1),14,c.PAPER,1,true)
    for row in items:
        var rect=Survey._footprint(row,r,Vector2.ONE*k)
        if row[6]=="track":
            for edge in [rect.position.y+.7,rect.end.y-.7]:
                c.line(Vector2(rect.position.x,edge),Vector2(rect.end.x,edge),INK,1.1)
            for tx in range(int(rect.position.x),int(rect.end.x),6):
                c.line(Vector2(tx,rect.position.y-.7),Vector2(tx,rect.end.y+.7),INK,.9)
        elif row[7]=="solid":
            var tall:bool=row[5]>=6.
            Survey._block(c,rect,Color("758789bb") if tall else Color("ad917997"))
            if rect.size.x>31. and rect.size.y>23. and row[8]!="":
                c.txt(rect.get_center()+Vector2(0,5),str(row[8]),14,Survey.CREAM,1,true)
    for marker in [[280,92,"铁 路 侧 线"],[280,314,"短 厂 房"]]:
        var p=a+Vector2(marker[0],marker[1])*k
        c.draw_rect(Rect2(p-Vector2(50,11),Vector2(100,22)),Survey.CREAM)
        c.txt(p+Vector2(0,5),marker[2],15,INK)
    var east=a+Vector2(454,180)*k
    c.draw_circle(east,17,Survey.CREAM,true,-1,true)
    c.draw_circle(east,16,RUST,false,1.6,true)
    c.glyph(east,PI,RUST,1.)
    c.txt(east+Vector2(0,35),"敌出发区",14,RUST)
    for i in 10:c.draw_rect(r.grow(-i),Color(0,0,0,(10.-i)*.009),false,1.)
    var line_y=b.y+29
    for i in 3:
        var p=Vector2(a.x+11.+90.*i,line_y)
        c.glyph(p,PI if i==2 else 0.,[c.OWN,c.SKY,c.RED][i],.75)
        c.txt(p+Vector2(17,6),["分队","友军","敌军"][i],15,c.PAPER,0)
    for i in 4:c.draw_rect(Rect2(b.x-121.+i*20.*k,line_y-3.,20.*k,6.),PARCHMENT if i%2==0 else DARK)
    c.txt(Vector2(b.x,line_y+6),"80 m",15,c.PAPER,2,true)
    if not desk.preparing() and desk.op.result=="" and desk.op.roster[desk.selected].status=="reserve":return
    var box=Rect2(a.x,b.y+54,r.size.x,desk.chart.end.y-b.y-76)
    if box.size.y<44.:return
    c.draw_rect(box,DARK)
    c.draw_rect(box,Color("9e9f8688"),false)
    var done:bool=desk.op.result!=""
    for i in 3:
        var x=box.position.x+box.size.x*(i+.5)/3.
        if i>0:c.line(Vector2(x-box.size.x/6.,box.position.y+9),Vector2(x-box.size.x/6.,box.end.y-9),Color("7a7c6999"))
        var first=["北线   /   铁路","中路   /   A 区","南线   /   厂房"][i]
        var second=["长视距  ·  远射","争夺  ·  交叉火力","遮蔽  ·  侧击"][i]
        if done:
            var unit=desk.op.roster[i]
            first=unit.name
            second="命中 %d    击毁 %d"%[unit.hits,unit.stops]
        c.txt(Vector2(x,box.get_center().y-5),first,16,c.GOLD if i==1 else c.WHITE)
        c.txt(Vector2(x,box.get_center().y+18),second,15,c.PAPER)
