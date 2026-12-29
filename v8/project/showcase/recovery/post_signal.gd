extends Control
## ZS-6 readout. Positions are frozen at the handover, including skipped wrecks.
const Dots=preload("../bay/console/instruments/library/zs6/dot_type.gd")
const CANNON=preload("kit/b8b_profile.png")
const LIT=Color.WHITE
const DIM=Color(.66,.66,.66)
const GRID=Color(.23,.23,.23)
var face=Dots.new()
var host
var sites:Array=[]

func _ready():
    sites=JSON.parse_string(FileAccess.get_file_as_string("res://showcase/mill/layout.json")).objects

func put(x,y,text:String,c:=LIT,right:=false,px:=24):
    if right:x-=face.measure(text,px)
    face.write(self,Vector2(x,y),text,px,c)

func crt_diagram():
    return Rect2(24,61,496,166) if host.page==1 else Rect2(24,58,202,222)

func _draw():
    if not host or host.data.is_empty():return
    var d:Dictionary=host.data
    var report:bool=host.page!=1
    draw_rect(Rect2(29,19,62,29),LIT)
    put(40,44,"OPS" if report else "MAT",Color.BLACK)
    put(108,44,"现场记录" if report else "签收入库")
    put(511,44,d.operation+"   /   07" if report else "JS-09   /   07",DIM,true)
    draw_line(Vector2(29,58),Vector2(515,58),DIM,1.45)
    if report:
        diagram(d)
        put(256,99,str(d.location).left(6),LIT)
        put(511,99,d.result,LIT,true)
        scan(115)
        put(256,148,"本队出动",DIM)
        put(511,148,"%02d  台"%d.deployed.player if d.deployed.player>=0 else "未知",LIT,true)
        put(256,186,"本队失能",DIM)
        put(511,186,"%02d  台"%d.losses.player,LIT,true)
        scan(205)
        put(256,241,"已移交",LIT)
        put(511,241,"%02d / %02d"%[d.marks.size(),d.total_lost],LIT,true)
        put(257,273,"实心  已交     空心  留置",DIM,false,16)
    else:
        for i in 13:
            var x:=32+i*40
            draw_line(Vector2(x,76),Vector2(x,202),GRID)
        for y in [79,119,159,199]:
            draw_line(Vector2(32,y),Vector2(512,y),GRID)
        if d.guns>0:
            draw_texture_rect(CANNON,Rect2(55,79,434,117),false)
            put(32,236,d.weapon_label)
            put(510,236,"+ %d 门"%d.guns,LIT,true)
            if d.has("stock_at_signing"):
                put(32,274,"签收前后",DIM)
                put(510,274,"%02d   >   %02d 门"%[d.stock_before,d.stock_after],LIT,true)
            else:put(32,274,"历史档案未记录库存",DIM)
        else:
            for i in 4:
                var p:=Vector2(106 if i%2==0 else 438,97 if i<2 else 181)
                draw_line(p,p+Vector2(19 if i%2==0 else -19,0),DIM,2.)
                draw_line(p,p+Vector2(0,14 if i<2 else -14),DIM,2.)
            put(194,149,"无装备入库",LIT)
            put(32,236,"未回收到完整机炮",DIM)
            put(32,274,"回收折算",DIM)
            put(510,274,"%d IP"%d.salvage,LIT,true)
        draw_line(Vector2(29,250),Vector2(515,250),DIM,1.)

func scan(y):
    draw_line(Vector2(254,y),Vector2(513,y),DIM,1.)

func diagram(d:Dictionary):
    var offset:=Vector2(33,72)
    var factor:=1.15
    var area:=Rect2(offset,Vector2(160,176)*factor)
    draw_rect(area,Color(.4,.4,.4),false,1.)
    for site in sites:
        if site[7] not in ["solid","tank"]:continue
        var span:=Vector2(site[2],site[3])*factor
        var rect:=Rect2(offset+Vector2(site[0],site[1])*factor-span*.5,span).intersection(area)
        if not rect.has_area() or rect.get_area()<19:continue
        if site[7]=="tank":
            draw_circle(rect.get_center(),rect.size.x*.5,DIM,false,1.,true)
        else:
            draw_rect(rect,GRID)
            draw_rect(rect,Color(.44,.44,.44),false)
    for i in range(1,8):
        var a:=area.position+area.size*i/8.
        draw_line(Vector2(a.x,area.position.y),Vector2(a.x,area.end.y),GRID)
        draw_line(Vector2(area.position.x,a.y),Vector2(area.end.x,a.y),GRID)
    for p in d.sites:
        var center:Vector2=(offset+p.at*factor).round()
        draw_circle(center,7.,Color.BLACK)
        draw_circle(center,5.,LIT,p.done,-1. if p.done else 1.7,true)
