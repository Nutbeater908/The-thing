extends "hangar_panel.gd"
## Faces and engraved legends share the hangar's physical console.
const RED=Color("ffa38c")
const Model=preload("../inspection/model.gd")

func _draw():
    if boxes.is_empty() or host.id.is_empty():return
    var w:=size.x
    var h:=size.y
    for y in [0.,h-6.]:draw_rect(Rect2(0,y,w,6),SHADE)
    for x in [0.,w-6.]:draw_rect(Rect2(x,0,6,h),SHADE)
    for i in 4:
        var box:Rect2=boxes[i]
        for j in 4:
            var at:=box.position+Vector2(12 if j%2==0 else box.size.x-12,12 if j<2 else box.size.y-12)
            Metal.bolt(self,at,[-.76,1.1,.92,-.3][j])
    for i in [1,2]:
        var side:Rect2=boxes[i]
        var x:=0. if i==1 else side.position.x
        if side.position.y<120:
            for y in [87.,side.end.y]:draw_rect(Rect2(x,y,side.size.x+10,side.position.y-87),SHADE)
        draw_rect(Rect2(6 if i==1 else w-10,side.position.y,4,710),SHADE)
    for i in 9:
        var ink:=Color(0.,0.,0.,.5*(1.-i/9.))
        for y in [87.+i,h-88.-i]:draw_rect(Rect2(6,y,w-12,1),ink)
        for x in [360.+i,w-387.-i]:draw_rect(Rect2(x,boxes[1].position.y,1,710),ink)
    _rails()
    draw_set_transform(boxes[1].position)
    _catalog()
    if host.stock_open:
        draw_set_transform(boxes[2].position+Vector2(30,0))
        _store(host.h,true)
        channel(Rect2(17,632,282,53),BRASS)
        text(30,665,host.h.short_label(host.id),18,GOLD)
        text(280,665,"可用  %02d  件"%host.ledger.stock[host.id],18,GREEN,2)
    else:
        draw_set_transform(boxes[2].position)
        _order()
    draw_set_transform(Vector2.ZERO)

func _rails():
    var w:=size.x
    var h:=size.y
    # Crate stencil on the stores panel.
    draw_rect(Rect2(39,28,42,36),GOLD,false,2.8)
    draw_line(Vector2(39,28),Vector2(81,64),GOLD,2.4,true)
    draw_line(Vector2(39,64),Vector2(81,28),GOLD,2.4,true)
    for y in [22,70]:draw_rect(Rect2(37,y,46,2),GOLD)
    text(97,45,"军需采购",25)
    text(98,69,"北河  /  第 07 机动分队",15,PALE)
    text(307,54,"对照机",18,IV,2)
    channel(Rect2(w-799,20,208,54))
    var shown:String=host.unit().slots[host.slot] if host.original else host.id
    text(w-742,54,"现装" if host.original else "试装",18,PALE if host.original else GOLD)
    text(w-606,54,host.h.short_label(shown),18,IV,2)
    text(w-270,54,"工业点   IP",19,IV,2)
    if host.stock_open or host.receipt:
        var paid:bool=not host.receipt.is_empty()
        var status:="入库完成" if paid else "待确认"
        var total:int=host.receipt.cost if paid else host.ledger.price(host.id)*host.quantity
        var bill:=Rect2(510,h-74,w-985,55) if paid else Rect2(675,h-74,w-703,55)
        channel(bill)
        text(bill.position.x+24,h-40,status,18,GREEN if paid else GOLD)
        text(bill.position.x+149,h-40,"%s   ×   %02d"%[Supply.find(host.id).display_name,host.quantity],18)
        text(bill.end.x-25,h-40,("已扣   " if paid else "总计   ")+"%d IP"%total,19,IV,2)
        return
    _comparison(Rect2(667,h-74,w-1260,55))
    text(w-511,h-40,"数量",18,IV,2)
    channel(Rect2(w-399,h-71,72,49),BRASS,Color("0d120e"))
    text(w-363,h-37,"%02d"%host.quantity,26,IV,1,true)

func _comparison(r:Rect2):
    # Keep the key trade-off visible beside the quantity selector. Use the
    # same values as the full table, including any weapon profile overrides.
    channel(r)
    var y:=r.position.y+34
    var center:=r.get_center().x
    if host.original:
        text(center,y,"现装对照  /  返回试装后可采购",17,PALE,1)
        return
    if host.slot in ["L","R"]:
        text(center,y,"机腿按单条采购  /  左右共用库存",17,IV,1)
        return
    if host.unit().slots[host.slot]==host.id:
        text(center,y,"与现装同型号     /     采购备件",17,IV,1)
        return
    var highlights:Array=[]
    for i in ([2,0] if host.slot in Supply.MOUNTS else [0,1,2]):
        var row:Array=host.rows[i]
        if row[3]==0:continue
        var amount:=float(row[2])-float(row[1])
        var label:String=row[0].replace(" mm","").replace(" 发/分","")
        var suffix:=" 发/分" if row[0].ends_with("发/分") else " mm"
        highlights.append([label+"   "+("+" if amount>0 else "")+String.num(amount,0)+suffix,GREEN if row[3]>0 else RED])
        if highlights.size()==2:break
    if highlights.is_empty():
        text(center,y,"试装预览    /    "+host.unit().name,17,GOLD,1)
    elif highlights.size()==1:
        text(center,y,highlights[0][0],17,highlights[0][1],1)
    else:
        draw_rect(Rect2(center,y-22,1,29),BRASS)
        for i in 2:
            text(r.position.x+r.size.x*(.25+.5*i),y,highlights[i][0],15,highlights[i][1],1)

func _catalog():
    text(26,39,"采购目录",21)
    text(319,38,"%02d  型"%host.entries.size(),17,PALE,2)
    rule(19,49,312)
    rule(19,167,312)
    for i in host.entries.size():
        _offer(i,host.entries[i])
    if host.entries.size()==1:
        _structural()
    elif host.slot in Supply.MOUNTS and host.entries.size()<4:
        text(28,612,"R04    /    按单件采购，左右共用库存",16,GOLD)
    rule(18,633,313)
    text(27,665,"分队在装",16,PALE)
    text(147,666,"%02d"%host.h.installed.get(host.id,0),22,IV,2,true)
    text(184,665,"本台购入",16,PALE)
    text(319,666,"%02d"%host.h.purchases.get(host.id,0),22,GREEN,2,true)
    text(27,693,"在装与仓库余量分开统计",15,PALE)

func _structural():
    var legs:bool=host.slot in ["L","R"]
    text(27,319,"安装位置",18)
    text(316,319,Supply.LABELS[host.slot],18,GOLD,2)
    rule(23,336,303)
    if legs:
        text(26,368,"选择预览侧",16,PALE)
    else:
        text(26,373,"供货单位",17,PALE)
        text(316,373,"整件",18,IV,2)
        text(26,415,"每机用量",17,PALE)
        text(316,415,"01",19,IV,2,true)
    channel(Rect2(18,456,314,158),Color("161915"),Color("242b21"))
    text(35,489,"分队装用记录",17,GOLD)
    for i in host.ledger.fleet.size():
        var member:Dictionary=host.ledger.fleet[i]
        text(35,525+i*33,member.name,17,IV)
        var sides:=PackedStringArray()
        for s in (["L","R"] if legs else [host.slot]):
            if member.slots[s]==host.id:sides.append(Supply.LABELS[s])
        text(307,525+i*33,"  /  ".join(sides) if sides else "未装",16,PALE,2)

func _offer(i:int,key:String):
    var item=Supply.find(key)
    var active:bool=key==host.id
    var mounted:bool=key==host.unit().slots[host.slot]
    var cost:int=host.ledger.price(key)
    var tint:=GOLD if active else IV
    var bg:=Color("2f3528") if active else Color("171e1a")
    if host.over==i:bg=bg.lightened(.08)
    var origin:Vector2=host.cards[i].position
    draw_set_transform(origin)
    var height:float=host.cards[i].size.y
    draw_style_box(Metal.box(bg,GOLD if active else Color("808778") if host.over==i else Color("0b100c"),5,2,4),Rect2(0,0,316,height))
    if active:draw_rect(Rect2(2,6,4,height-12),GOLD)
    draw_set_transform(origin+Vector2(0,roundf((height-105.)*.5)))
    draw_rect(Rect2(12,10,103,85),Color("111713"))
    for j in 6:draw_rect(Rect2(18+j*18,10,1,85),Color("27302a"))
    for j in 5:draw_rect(Rect2(12,16+j*18,103,1),Color("27302a"))
    var art:String=key
    if host.slot in Supply.MOUNTS:art=Supply.Catalog.player_default.part_id
    if host.slot=="armor":art="cab"
    if host.slot in Supply.MOUNTS and item.is_missile():
        preload("../bay/console/rack_diagram.gd").draw(self,Rect2(16,17,95,50),IV)
    elif host.THUMBS.has(art):
        var thumb:Texture2D=host.THUMBS[art]
        var box:=Rect2(13,9,101,88)
        if host.slot=="armor":box=Rect2(18,5,93,77)
        draw_texture_rect(thumb,box,false,Color(1.15,1.14,1.1))
    if host.slot=="armor":
        var mm:=[item.front,item.side,item.rear]
        for j in 3:draw_rect(Rect2(20+j*30,82,25,6),Model.paint(mm[j]))
    if host.slot in Supply.MOUNTS:text(64,88,item.short_name,16,PALE,1,true)
    text(128,31,item.display_name,18,tint)
    text(129,62,"%d  IP"%cost,21,RED if cost>host.ledger.ip else IV,0,true)
    if mounted:text(300,61,"现装",15,GREEN,2)
    text(129,88,"库存  %02d"%host.ledger.stock[key],16,PALE)
    if active:text(299,88,"已选",15,GOLD,2)
    draw_set_transform(boxes[1].position)

func _order():
    var key:String=host.id
    var item=Supply.find(key)
    var price:int=host.ledger.price(key)
    var due:int=price*host.quantity
    var balance:int=host.ledger.ip-due
    var paid:bool=not host.receipt.is_empty()
    text(27,38,"技术资料",21)

    rule(19,49,338)
    draw_style_box(Metal.box(Color("080b09"),Color("89866f"),16,2,5),Rect2(19,55,338,198))
    draw_style_box(Metal.box(Color("152115"),Color("050704"),12,4,2),Rect2(25,61,326,186))
    var old:String=host.h.short_label(host.unit().slots[host.slot])
    text(29,286,"性能对照",18)
    text(198,285,"现装",15,GOLD if host.original else PALE,1)
    text(306,285,"试装",15,PALE if host.original else GOLD,1)
    channel(Rect2(19,297,338,196),Color("12150f"),Color("1c231a"))
    draw_rect(Rect2(150 if host.original else 258,298,96,3),GOLD)
    text(198,325,old,16,GOLD if host.original else PALE,1)
    text(306,325,item.short_name,16,PALE if host.original else GOLD,1)
    draw_rect(Rect2(30,336,314,1),Color("444d40"))
    var delta:float=148./maxi(1,host.rows.size())
    for j in host.rows.size():
        var row:Array=host.rows[j]
        var y:float=342.+delta*(j+.5)+6.
        var shade:=GREEN if row[3]>0 else (RED if row[3]<0 else IV)
        if j%2:draw_rect(Rect2(23,y-delta*.5-6,330,delta),Color("252d20"))
        text(31,y,row[0],15,PALE)
        text(198,y,row[1],16 if row[1].length()<5 else 14,PALE,1)
        text(306,y,row[2],17 if row[2].length()<5 else 14,shade,1)
        if row[3]!=0:
            var up:bool=float(row[2])>float(row[1])
            var p:=Vector2(259,y-6)
            var d:=1 if up else -1
            draw_colored_polygon(PackedVector2Array([p+Vector2(0,-4*d),p+Vector2(-5,4*d),p+Vector2(5,4*d)]),shade)
    rule(20,508,335)
    text(27,542,"采购单" if not paid else "入库回执",20,GREEN if paid else IV)
    text(345,541,item.display_name,17,IV,2)
    channel(Rect2(19,554,338,96),Color("101411"),Color("191f19"))
    text(33,589,"%d IP  ×  %02d"%( [price,host.quantity] ),19,PALE,0,true)
    text(337,590,("− " if paid else "")+"%d IP"%due,23,IV,2,true)
    if paid:
        text(33,631,"仓库结存",18)
        text(337,631,"%02d    →    %02d"%( [host.receipt.before,host.receipt.after] ),21,GREEN,2)
    else:
        text(33,631,"采购后余额" if balance>=0 else "工业点不足",18,IV if balance>=0 else RED)
        text(337,631,"%d IP"%balance if balance>=0 else "差 %d IP"%(-balance),21,GOLD if balance>=0 else RED,2)
    var msg:="仅入分队仓库，机体保持现装"
    if paid:msg="已入库，机体保持现装"
    elif host.original:msg="上方切换至试装后可采购"
    elif balance<0:msg="可继续试装"
    if not host.error.is_empty():msg=host.error
    text(188,684,msg,17,RED if host.error else (GREEN if paid else PALE),1)
