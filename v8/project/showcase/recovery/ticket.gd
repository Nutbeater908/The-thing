extends "press_type.gd"
## Printed record on a 660 x 554 perforated continuous sheet. Hit areas share this grid.
const FADED=Color("46595b")
const GREEN=Color("115338")
const SEAL=preload("kit/seal-1/seal_1.png")
const COLS=[46,106,175,251,444,524,614]
const HEAD=129
const ROW=161
const PITCH=42
var station

func row_rect(n:int)->Rect2:
    return Rect2(46,ROW+PITCH*n,568,PITCH)

func _draw():
    if not station or not station.map_open:return
    var s=station
    var done:bool=not s.report.is_empty()
    crest(Vector2(72,60))
    stamp(112,54,"北 河 战 区",17,RED,bold)
    stamp(111,76,"机动分队",16,RED,bold)
    stamp(330,62,"战场回收联单",30,INK,bold,1)
    stamp(330,81,"FIELD RECOVERY MANIFEST",14,INK,digits,1)
    stamp(612,54,"回收登记",16,RED,bold,2)
    stamp(612,76,"№ %04d  %d / %d"%[s.battle.ledger.sorties+(0 if done else 1),s._page+1,s._pages()],16,RED,digits,2)
    line(46,89,568,RED,2.)
    line(46,94,568,RED)
    var site:String=s.battle.campaign.get("name","轧钢区")
    stamp(48,118,"地点  "+site,16 if site.length()>5 else 18)
    stamp(330,118,"接收  战场清扫队",18,INK,serif,1)
    stamp(611,118,"登记  %02d / %02d"%[s.printed.size(),s._manifest.size()],18,INK,digits,2)
    var titles=["编号","方格","归属","预计回收","折算 IP","调度"]
    if done:titles[3]="回收记录"
    draw_rect(Rect2(46,HEAD,568,ROW-HEAD),Color(INK,.09))
    for j in titles.size():stamp(mid(j),152,titles[j],17,INK,bold,1)
    for x in COLS:
        draw_line(Vector2(x,HEAD),Vector2(x,413),Color(INK,.76),1.,true)
    line(46,HEAD,568,INK,1.7)
    line(46,ROW,568)
    for i in range(s._page*s.PAGE_SIZE,mini((s._page+1)*s.PAGE_SIZE,s._manifest.size())):
        var uid:int=s._manifest[i]
        var r=row_rect(i%s.PAGE_SIZE)
        var entry:Dictionary=s._record(uid)
        var active:bool=s.printed.has(uid)
        var own:bool=entry.owner=="player"
        var color=INK if active else FADED
        var y:int=ROW+PITCH*(i%s.PAGE_SIZE)+27
        if uid==s._hover:draw_rect(r,Color("bb8b2947"))
        elif active:draw_rect(r,Color(GREEN,.073))
        if uid==s.last_print and s.pulse>0.:
            draw_rect(r,Color(GREEN,.14*s.pulse))
        stamp(mid(0),y,"%02d"%(i+1),21,color,digits,1)
        stamp(mid(1),y,s.square(uid),19,color,digits,1)
        stamp(mid(2),y,s.SIDE[entry.owner],18,color,serif,1)
        var item:String=s.description(uid,entry)
        stamp(mid(3),y,item,18,color,serif,1)
        stamp(mid(4),y,"—" if own else "+%d"%entry.ip,20,color,digits,1)
        if active:
            var status:="已交" if done else "已标"
            if not done and uid==s.last_print and s.pulse>.56:status="已　"
            stamp(mid(5),y,status,18,GREEN,bold,1)
        elif s._tags.has(uid):
            stamp(mid(5),y,"···",22,INK,digits,1)
        elif done:
            stamp(mid(5),y,"留置",18,FADED,serif,1)
        else:
            draw_rect(Rect2(mid(5)-9,y-15,18,18),RED,false,1.5)
        line(46,r.end.y,568,FADED,.9)
    line(46,413,568,INK,1.6)
    stamp(48,443,"机炮  %02d 门"%s.guns,19,INK,bold)
    stamp(250,443,"维修抵扣  %d IP"%s.credit,18,INK,serif)
    stamp(612,443,"总计  +%d IP"%s.recovery,19,INK,bold,2)
    line(46,457,568,INK)
    if not done:
        stamp(48,488,"经办   机动分队  07",18)
        stamp(48,521,"第 1 联   /   分队存查",16,FADED)
        stamp(413,495,"签收",18,FADED)
        line(465,499,146,FADED)
    else:
        stamp(48,486,"本场净收入   +%d IP"%s.report.net,20,INK,bold)
        stamp(48,518,"战斗 %d  +  回收 %d  −  维修 %d"%[s.report.base+s.report.bonus,s.report.salvage,s.report.repair],17,INK)
        if s.sealed:
            if s.report.marks.is_empty():
                stamp(520,499,"无 回 收",24,RED,bold,1)
            else:
                var k:float=1.+s.impact*.07
                var d:=Vector2(179.,179.*SEAL.get_height()/SEAL.get_width())
                draw_set_transform(Vector2(518,490),-.085,Vector2.ONE*k)
                draw_texture_rect(SEAL,Rect2(-d*.5,d),false,Color(.94,.87,.83,.96))
                draw_set_transform(Vector2.ZERO)

func mid(j):
    return (COLS[j]+COLS[j+1])*.5
