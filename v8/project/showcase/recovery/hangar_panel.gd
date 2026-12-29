extends Control
## Silk-screen, recesses and unit plaques. All quantities are supplied by the ledger.
const Supply=preload("../career/supply.gd")
const Machines=preload("res://parts/machines.tres")
const Metal=preload("../bay/console/metal.gd")
const Reinforced=preload("../battle/plotting/profile_cast_reinforced.png")
const Original=preload("../battle/plotting/profile_cast_original.png")
const IV=Color("eee9d5")
const PALE=Color("b8c0b0")
const GOLD=Color("ffd082")
const GREEN=Color("b5edac")
const SHADE=Color("131a16")
const BRASS=Color("887b55")
var host
var boxes:Array=[]
var marks:Dictionary={}
var face:=SystemFont.new()
var digits:=SystemFont.new()

func _ready():
    face.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC"])
    face.font_weight=610
    digits.font_names=PackedStringArray(["Bahnschrift","Consolas"])
    digits.font_weight=630
    digits.fallbacks=[face]

func text(x:float,y:float,label:String,px:=18,ink:=IV,align:=0,latin:=false):
    var f:Font=digits if latin else face
    if align:x-=f.get_string_size(preload("res://content/words.gd").display(label),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*.5*align
    var p:=Vector2(x,y).round()
    draw_string(f,p+Vector2(1,1),preload("res://content/words.gd").display(label),HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color("121610"))
    draw_string(f,p,preload("res://content/words.gd").display(label),HORIZONTAL_ALIGNMENT_LEFT,-1,px,ink)

func channel(r:Rect2,edge:=Color("686b5e"),bg:=SHADE):
    draw_style_box(Metal.box(bg,edge,4,1,3),r)

func rule(x,y,w):
    draw_rect(Rect2(x,y,w,1),Color("141b17"))
    draw_rect(Rect2(x,y+1,w,1),Color("7b7c67"))

func _draw():
    if boxes.is_empty():return
    marks.clear()
    if host.stage.wide:_bay_numbers()
    for y in [0.,size.y-6.]:draw_rect(Rect2(0,y,size.x,6),Color("101512"))
    for x in [0.,size.x-6.]:draw_rect(Rect2(x,0,6,size.y),Color("101512"))
    for j in [1,2]:
        var r:Rect2=boxes[j]
        var start:=0. if j==1 else r.position.x
        draw_rect(Rect2(6. if j==1 else size.x-10.,r.position.y,4,r.size.y),SHADE)
        if r.position.y<120:
            draw_rect(Rect2(start,87,r.size.x+10,r.position.y-87),SHADE)
        if r.end.y>size.y-120:
            draw_rect(Rect2(start,r.end.y,r.size.x+10,size.y-87-r.end.y),SHADE)
    for j in 9:
        var ink:=Color(0.,0.,0.,.48*(1.-j/9.))
        for y in [87.+j,size.y-88.-j]:draw_rect(Rect2(6,y,size.x-12,1),ink)
        var left:Rect2=boxes[1]
        var right:Rect2=boxes[2]
        draw_rect(Rect2(left.end.x+j,left.position.y,1,left.size.y),ink)
        draw_rect(Rect2(left.position.x,left.end.y+j,left.size.x,1),ink)
        draw_rect(Rect2(right.position.x-1.-j,right.position.y,1,right.size.y),ink)
    for box in boxes:
        for i in 4:
            var point:Vector2=box.position+Vector2(12 if i%2==0 else box.size.x-12,12 if i<2 else box.size.y-12)
            Metal.bolt(self,point,[-.76,1.1,.92,-.3][i])
    _bar()
    text(36,boxes[1].position.y+40,"分队编成",22)
    text(240,boxes[1].position.y+38,"%d 台"%host.cards.size(),17,PALE,2)
    rule(28,boxes[1].position.y+51,224)
    for i in host.cards.size():_plaque(i)
    draw_set_transform(boxes[2].position)
    if host.stock_open:_store(host)
    else:_service()
    draw_set_transform(Vector2.ZERO)

func _bay_numbers():
    var screen:=Rect2(20,98,size.x-356,size.y-198)
    for i in host.ledger.fleet.size():
        var at:Vector2=(host.stage.bay_mark(i)*size).round()+Vector2(0,55)
        var plate:=Rect2(at-Vector2(48,15),Vector2(96,30))
        if not screen.encloses(plate) or boxes[1].grow(8.).intersects(plate):continue
        var chosen:bool=i==host.selected
        var tint:=GOLD if chosen else PALE
        marks[i]=plate
        draw_style_box(Metal.box(Color("151b17ed"),tint,2,1,3),plate)
        draw_rect(Rect2(plate.position,Vector2(3,30)),tint)
        text(at.x+2,at.y+6,host.ledger.fleet[i].name,16,tint,1)

func _bar():
    var w:=size.x
    var h:=size.y
    var crest:=PackedVector2Array([Vector2(38,25),Vector2(79,25),Vector2(79,56),Vector2(58.5,70),Vector2(38,56),Vector2(38,25)])
    draw_polyline(crest,GOLD,2.2,true)
    for y in [49.,59.]:
        draw_polyline(PackedVector2Array([Vector2(44,y),Vector2(58.5,y-14),Vector2(73,y)]),GOLD,4.,true)
    text(99,44,"分队机库",26)
    text(100,69,"北河  /  第六整备间",16,PALE)
    channel(Rect2(296,21,224,52))
    text(313,55,"可出击",18)
    text(502,56,"%02d   /   %02d"%[host.ready_count,host.ledger.fleet.size()],25,GREEN,2,true)
    channel(Rect2(w-819,21,205,52))
    text(w-755,54,"上场回收",17)
    text(w-632,56,"+%02d"%host.arrivals,24,GOLD if host.arrivals else PALE,2,true)
    channel(Rect2(w-596,21,193,52))
    text(w-576,54,"可用备件",17)
    text(w-424,56,"%02d"%host.total_spares,24,IV,2,true)
    text(w-271,53,"工业点   IP",19,IV,2)
    var hint:="点选机体查看单机" if host.stage.wide else "点选空地返回全景"
    if host.stock_open:hint="仓库由分队共用"
    text((w+135.)*.5,h-40,hint,17,PALE,1)

func _plaque(i:int):
    var unit:Dictionary=host.ledger.fleet[i]
    var r:Rect2=host.cards[i].get_rect()
    var chosen:bool=host.selected==i
    var tint:=GOLD if chosen else IV
    var ready:bool=host.ledger.ready(i)
    var bg:=Color("2d3429") if chosen else Color("171e1a")
    if host.hovered==i:bg=bg.lightened(.076)
    draw_style_box(Metal.box(bg,GOLD if chosen else Color("8c9285") if host.hovered==i else Color("101411"),5,2,4),r)
    draw_set_transform(r.position)
    if chosen:draw_rect(Rect2(2,6,4,r.size.y-12),GOLD)
    var frame:=Rect2(12,11,82,94)
    draw_rect(frame,Color("111713"))
    for j in 5:draw_rect(Rect2(21+j*16,11,1,94),Color("26302a"))
    for j in 6:draw_rect(Rect2(12,18+j*16,82,1),Color("26302a"))
    var icon:Texture2D=Reinforced if unit.slots.armor=="reinforced" else Original
    var extent:=icon.get_size()*minf(78./icon.get_width(),90./icon.get_height())
    draw_texture_rect(icon,Rect2(frame.get_center()-extent*.5,extent),false,Color(1.18,1.18,1.13))
    text(105,29,unit.name,19,tint)
    text(105,55,Supply.Catalog.from_slots(unit.slots).weapon_label(true),16,PALE)
    text(105,78,host.short_label(unit.slots.armor),16,PALE)
    text(105,104,"%d  DP"%host.ledger.dp_cost(i) if ready else "缺件",20,tint if ready else GOLD,0,true)
    draw_set_transform(Vector2.ZERO)

func _service():
    var i:int=host.selected
    var unit:Dictionary=host.ledger.fleet[i]
    var slots:Dictionary=unit.slots
    var plate=Supply.find(slots.armor)
    text(27,39,"检修终端",22)

    rule(20,53,276)
    draw_style_box(Metal.box(Color("090d09"),Color("8b8971"),17,2,5),Rect2(17,63,282,332))
    draw_style_box(Metal.box(Color("132118"),Color("060905"),12,4,2),Rect2(23,69,270,320))
    text(23,435,Machines.display_name(),19)
    text(290,434,"%02d 号机"%(i+1),17,GOLD,2)
    channel(Rect2(19,452,278,169),Color("0e130e"),Color("22291e"))
    var gauge:String="%d / %d / %d"%[plate.front,plate.side,plate.rear] if plate else "缺件"
    var rows=[["驾驶员",unit.pilot],["主甲",host.short_label(slots.armor)],["前 / 侧 / 后",gauge+" mm" if plate else gauge],["上场记录",host.last_sortie[i]]]
    for j in rows.size():
        text(34,484+j*39,rows[j][0],16,PALE)
        text(280,484+j*39,rows[j][1],17,GOLD if j==3 else IV,2)
        if j<3:draw_rect(Rect2(34,495+j*39,244,1),Color("3e4839"))
    var missing:=PackedStringArray()
    for key in Supply.SLOTS:
        if key not in Supply.MOUNTS and slots[key]=="":missing.append(Supply.LABELS[key])
    if not slots.weapon_l and not slots.weapon_r:missing.append("至少一件武器")
    rule(24,639,268)
    if host.ledger.ready(i):
        text(26,678,"当前状态",17,PALE)
        text(288,680,"可出击",21,GREEN,2)
    else:
        text(27,668,"待补齐",17,GOLD)
        text(27,694," / ".join(missing),14,IV)

func _store(inventory,compact:=false):
    text(26,39,"分队仓库",22)

    rule(20,53,276)
    text(30,87,"装备",16,PALE)
    for j in 4:text(137+j*45,87,["在装","回收","购入","现存"][j],16,PALE,1)
    channel(Rect2(17,101,282,435),Color("0d120d"),Color("181f19"))
    var k:=0
    var entries:=Supply.ids()
    entries.sort_custom(func(a,b):return inventory.ledger.stock[a]>inventory.ledger.stock[b])
    for id in entries:
        var gained:int=inventory.ledger.last_report.get("items",{}).get(id,0)
        var spare:int=inventory.ledger.stock.get(id,0)
        var yy:=132+k*43
        var bought:int=inventory.purchases.get(id,0)
        if bought:draw_rect(Rect2(19,yy-29,278,41),Color("263a27"))
        elif gained:draw_rect(Rect2(19,yy-29,278,41),Color("413b25"))
        elif k%2:draw_rect(Rect2(19,yy-29,278,41),Color("212922"))
        text(30,yy,inventory.short_label(id),17,GOLD if gained else IV)
        text(137,yy,str(inventory.installed.get(id,0)),18,PALE,1,true)
        text(182,yy,"+%d"%gained if gained else "—",18,GOLD if gained else PALE,1,true)
        text(227,yy,"+%d"%bought if bought else "—",18,GREEN if bought else PALE,1,true)
        text(272,yy,"%02d"%spare,19,GREEN if spare else PALE,1,true)
        k+=1
    text(26,575,"可用备件",19)
    text(285,575,"%02d  件"%inventory.total_spares,20,GREEN,2)
    rule(22,594,272)
    text(27,620 if compact else 634,"购入只计本轮采购台订单",16,GOLD)
    if compact:return
    text(27,668,"现存只计未安装的备件",16,PALE)
