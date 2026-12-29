extends Control
## The 3D bay and its selected machine are owned by the host.
## This layer displays the current ledger. Opening a report never books it again.
const Supply=preload("res://showcase/career/supply.gd")
const STATION=preload("res://resources/ui/workstation/workstation_theme.tres")
const INK=Color("0c1316")
const PLATE=Color("182124f7")
const LINE=Color("415053")
const FG=Color("f0eee4")
const DIM=Color("acbbbc")
const MUTE=Color("859799")
const GOLD=Color("ffca76")
const BLUE=Color("7fd5f6")
const RED=Color("fd886c")
const GREEN=Color("c4ecae")
const TABS={"cab":"机舱","bed":"底架","L":"机腿","weapon_r":"武器","armor":"主甲"}
const PAGES={"home":["整备基地","BASE"],"shop":["部件采购","SUPPLY"],"report":["战后报告","AFTER ACTION"]}
const ACTIONS={"menu":"主菜单","theater":"战区地图   F3","home":"返回整备","shop":"部件采购","report":"上次战报","fit":"机库换装","sandbox":"自由试装","battle":"作战部署","buy":"采购 1 件"}
const ROWS=4

var host
var ledger
var page:="home"
var category:="armor"
var selected:=""
var buttons:Dictionary={}
var cards:Array[Button]=[]
var categories:Dictionary={}
var goods:Dictionary={}
var left:Rect2
var right:Rect2
var _face:=SystemFont.new()
var _digits:=SystemFont.new()
var _notice:=""
var _notice_color:=GREEN
var _offset:=0
var _previous:Button
var _next:Button

func setup(owner_node):
    host=owner_node
    ledger=host.ledger
    mouse_filter=MOUSE_FILTER_STOP
    theme=STATION
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _face.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC"])
    _face.font_weight=530
    _digits.font_names=PackedStringArray(["Bahnschrift","Consolas","Microsoft YaHei"])
    _digits.font_weight=620
    for action in ACTIONS:
        var button:=_button(action,ACTIONS[action],_act.bind(action))
        if action in ["battle","buy","theater"]:
            button.theme_type_variation=&"PrimaryButton"
            button.add_theme_font_size_override("font_size",19)
            button.add_theme_color_override("font_color",GOLD)
        buttons[action]=button
    buttons.sandbox.tooltip_text="独立的自由装配与受弹分析"
    buttons.battle.tooltip_text="前往轧钢区战前地图，安排分队出击。"
    for i in ledger.fleet.size():
        cards.append(_hit("Machine%d"%i,_select_machine.bind(i)))
    for slot in TABS:
        categories[slot]=_hit("Category_"+slot,_select_category.bind(slot))
    for key in Supply.ids():
        goods[key]=_hit("Part_"+key,_select_item.bind(key))
        goods[key].tooltip_text=Supply.find(key).description
    _previous=_button("Previous","上页",_turn.bind(-1))
    _next=_button("Next","下页",_turn.bind(1))
    resized.connect(_layout)
    var offered:=_offers()
    if not offered.is_empty():selected=offered[0]
    show_page("home")

func _button(key:String,title:String,callback:Callable)->Button:
    var b:=Button.new()
    b.name=key
    b.text=title
    b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
    b.focus_mode=FOCUS_NONE
    b.add_theme_font_size_override("font_size",17)
    b.add_theme_color_override("font_color",FG)
    b.pressed.connect(callback)
    add_child(b)
    return b

func _hit(key:String,callback:Callable)->Button:
    var b:=_button(key,"",callback)
    var blank:=StyleBoxEmpty.new()
    for state in ["normal","hover","pressed","disabled","focus"]:
        b.add_theme_stylebox_override(state,blank)
    b.mouse_entered.connect(queue_redraw)
    b.mouse_exited.connect(queue_redraw)
    return b

func show_page(target:String):
    ledger=host.ledger
    page=target if target in PAGES else "home"
    if page=="report" and ledger.last_report.is_empty():page="home"
    _offset=0
    _notice=""
    if page=="shop":
        var offers:=_offers()
        if selected not in offers:selected="" if offers.is_empty() else offers[0]
        _offset=maxi(0,floori(offers.find(selected)/float(ROWS))*ROWS)
    show()
    _layout()

func _act(action:String):
    if not visible or not buttons[action].visible or buttons[action].disabled:return
    if action!="buy":
        host.navigate(action)
        return
    if ledger.buy(selected):
        _notice="%s  × 1  已入库"%_part(selected)
        _notice_color=GREEN
    else:
        _notice=ledger.error if not ledger.error.is_empty() else "采购失败，请检查可用工业点。"
        _notice_color=RED
    _layout()

func _select_machine(index:int):
    if not visible or not cards[index].visible:return
    host.select_machine(index)
    _notice=""
    _layout()

func _offers()->Array:
    var offered:=Supply.slot_ids(category)
    if category=="L":
        for key in Supply.slot_ids("R"):
            if key not in offered:offered.append(key)
    return offered

func _select_category(slot:String):
    if page!="shop" or not visible:return
    category=slot
    _offset=0
    var offered:=_offers()
    selected="" if offered.is_empty() else offered[0]
    _notice=""
    _layout()

func _select_item(key:String):
    if not visible or not goods[key].visible:return
    selected=key
    _notice=""
    _layout()

func _page_items()->Array:
    return ledger.last_report.items.keys() if page=="report" else _offers()

func _turn(direction:int):
    var entries:=_page_items()
    var start:=_offset+direction*ROWS
    if start<0 or start>=entries.size():return
    _offset=start
    if page=="shop":selected=entries[start]
    _notice=""
    _layout()

func _ready_count()->int:
    var count:=0
    for i in ledger.fleet.size():
        if ledger.ready(i):count+=1
    return count

func _place(button:Button,x:float,y:float,w:float,h:float):
    button.position=Vector2(x,y).round()
    button.size=Vector2(w,h).round()
    button.show()

func _pager(r:Rect2):
    var count:=_page_items().size()
    if count<=ROWS:return
    _place(_previous,r.position.x+18,r.end.y-52,81,36)
    _place(_next,r.end.x-99,r.end.y-52,81,36)
    _previous.disabled=_offset==0
    _next.disabled=_offset+ROWS>=count

func _layout():
    if not host or cards.is_empty():return
    for child in get_children():child.hide()
    var h:=minf(725.,size.y-182.)
    var width:=minf(408.,size.x*.26-18.)
    var y:=roundf((size.y-h)*.5)
    left=Rect2(22,y,width,h)
    right=Rect2(size.x-width-22,y,width,h)
    var x:=left.position.x+16
    var span:=width-32
    var base:=size.y-70
    if page in ["home","report"]:
        _place(buttons.theater,235,14,180,47)
        _place(buttons.menu,426,14,100,47)
    if page=="home":
        var card_h:=floorf((h-154.)/cards.size())
        for i in cards.size():
            _place(cards[i],x,y+68+i*card_h,span,card_h-10.)
        _place(buttons.sandbox,22,base,146,50)
        _place(buttons.report,180,base,146,50)
        buttons.report.disabled=ledger.last_report.is_empty()
        buttons.report.tooltip_text="首战结算后开放" if buttons.report.disabled else "查看最近一场战斗的清单"
        _place(buttons.shop,right.position.x,base,141,50)
        _place(buttons.battle,right.position.x+153,base,width-153.,50)
        buttons.battle.disabled=_ready_count()==0 or get_window().has_meta("ledger_blocked")
        _place(buttons.fit,right.position.x+16,right.end.y-72,span,54)
    elif page=="shop":
        var tab_w:=span/TABS.size()
        for i in categories.size():
            _place(categories[TABS.keys()[i]],x+i*tab_w,y+65,tab_w-2.,40)
        var offered:=_offers()
        var entry_h:=floorf((h-310.)/ROWS)
        for i in mini(ROWS,offered.size()-_offset):
            _place(goods[offered[i+_offset]],x,y+117+i*entry_h,span,entry_h-7)
        var card_w:=(span+5.)/cards.size()
        for i in cards.size():
            _place(cards[i],x+i*card_w,left.end.y-123,card_w-5,50)
        _pager(left)
        _place(buttons.home,22,base,170,50)
        _place(buttons.fit,right.position.x,base,width,50)
        _place(buttons.buy,right.position.x+16,right.end.y-72,span,54)
        buttons.buy.disabled=selected=="" or ledger.price(selected)<=0 or ledger.price(selected)>ledger.ip or get_window().has_meta("ledger_blocked")
    else:
        _pager(right)
        _place(buttons.home,22,base,170,50)
        _place(buttons.shop,right.position.x,base,width,50)
    queue_redraw()


func _txt(x:float,y:float,s:String,px:=16,c:=FG,align:=0,number:=false):
    var font:=_digits if number else _face
    if align:x-=font.get_string_size(preload("res://content/words.gd").display(s),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*(.5 if align==1 else 1.)
    draw_string(font,Vector2(x,y).round(),preload("res://content/words.gd").display(s),HORIZONTAL_ALIGNMENT_LEFT,-1,px,c)

func _span(x:float,y:float,text:String,w:float,px:=16,tint:=DIM,lines:=2):
    draw_multiline_string(_face,Vector2(x,y).round(),preload("res://content/words.gd").display(text),HORIZONTAL_ALIGNMENT_LEFT,w,px,lines,tint)

func _line(x:float,y:float,w:float,c:=LINE,h:=1.):
    draw_rect(Rect2(x,y,w,h),c)

func _panel(r:Rect2):
    draw_rect(r,PLATE)
    draw_rect(r,LINE,false)
    for p in [r.position,r.end]:
        var d:=1. if p==r.position else -1.
        draw_line(p,p+Vector2(d*16,0),MUTE,2)
        draw_line(p,p+Vector2(0,d*16),MUTE,2)

func _row(r:Rect2,y:float,key:String,value:String,c:=FG,px:=17):
    _txt(r.position.x+19,y,key,16,DIM)
    _txt(r.end.x-19,y,value,px,c,2)

func _title(r:Rect2,title:String,sub:String,tone:=GOLD):
    _txt(r.position.x+18,r.position.y+37,title,21)
    _txt(r.end.x-18,r.position.y+36,sub,16,tone,2)
    _line(r.position.x+18,r.position.y+52,r.size.x-36)

func _tile(button:Button,selected_tile:bool)->Rect2:
    var r:=button.get_rect()
    var hover:=button.is_hovered()
    draw_rect(r,Color("35342b") if selected_tile else Color("253338") if hover else INK)
    draw_rect(r,GOLD if selected_tile else DIM if hover else LINE,false)
    if selected_tile:_line(r.position.x,r.position.y,3,GOLD,r.size.y)
    return r

func _part(key:String,brief:=false)->String:
    var item=Supply.find(key)
    if item:return item.short_name if brief else item.display_name
    return "空置" if key.is_empty() else key

func _signed(value:int)->String:
    return "+%d"%value if value>0 else str(value)

func _draw():
    if not host or cards.is_empty() or not visible:return
    draw_rect(Rect2(0,0,size.x,76),Color("0c1316f7"))
    _line(0,75,size.x,LINE)
    _line(24,17,5,GOLD,43)
    _txt(42,28,"THE THING    /    "+PAGES[page][1],14,MUTE,0,true)
    _txt(41,59,PAGES[page][0],25)
    _txt(size.x-301,46,"出击    %03d"%ledger.sorties,16,DIM,2)
    _line(size.x-270,19,1,LINE,38)
    _txt(size.x-244,46,"工业点",17,DIM)
    _txt(size.x-23,49,"%d IP"%ledger.ip,28,GOLD,2,true)
    _panel(left)
    _panel(right)
    draw_rect(Rect2(0,size.y-86,size.x,86),Color("0c1316f7"))
    _line(0,size.y-86,size.x,LINE)
    var center:=size.x*.5
    var m=ledger.fleet[host.index]
    if page!="report":
        _txt(center,34,m.name+"    /    "+m.pilot,19,FG,1)
        _txt(center,59,"右键环视    ·    滚轮缩放    ·    Home 复位",14,DIM,1)
    var hint:=""
    var color:=DIM
    match page:
        "home":
            _home(m)
            hint="F3  战区地图      /      F6  直接部署轧钢区"
            if _ready_count()==0:
                hint="没有可部署机体。请先采购缺件并在机库完成换装。"
                color=RED
        "shop":
            _shop(m)
            hint="购买的部件存入分队仓库，在机库换装后生效。"
            if _notice!="":
                hint=_notice
                color=_notice_color
        "report":
            _report(ledger.last_report)
            hint="战后物资清单    /    返回整备可查看分队当前配置。"
            if ledger.last_report.has("campaign"):
                hint="战果已写入战区    /    按 F3 查看新战线"
                if ledger.last_report.campaign.get("mission",{}).has("story"):hint="已收到后续电报    /    按 F3 返回战区"
    if ledger.error!="":
        hint=ledger.error
        color=RED
    if _face.get_string_size(preload("res://content/words.gd").display(hint),HORIZONTAL_ALIGNMENT_LEFT,-1,16).x<size.x*.43:
        _txt(center,size.y-38,hint,16,color,1)
    else:
        _span(center-size.x*.21,size.y-51,hint,size.x*.42,15,color,2)
    if _previous.visible:
        var bounds:Rect2=left if page=="shop" else right
        _txt(bounds.get_center().x,bounds.end.y-27,"%d / %d"%[floori(_offset/float(ROWS))+1,ceili(_page_items().size()/float(ROWS))],16,DIM,1,true)

func _armor_rows(y:float,plate,compare=null):
    var x:=right.position.x+19
    var end:=right.end.x-19
    for i in 3:
        var attr:String=["front","side","rear"][i]
        var value:float=plate.get(attr) if plate else 0.
        var diff:=roundi(value-float(compare.get(attr))) if compare else 0
        var width:=right.size.x-(223. if compare else 175.)
        var z:=y+i*32.
        _txt(x,z,["正面","侧面","后部"][i],15,DIM)
        _line(x+57,z-9,width,LINE,5)
        if value>0.:_line(x+57,z-9,width*minf(1.,value/75.),BLUE,5)
        _txt(x+width+133,z,"%.0f mm"%value if plate else "—",16,FG,2,true)
        if compare:
            _txt(end,z,_signed(diff) if diff else "—",16,GREEN if diff>0 else RED if diff<0 else MUTE,2,true)

func _home(m:Dictionary):
    var ready_count:=_ready_count()
    _title(left,"分队机库","%d / %d   可出击"%[ready_count,cards.size()],GREEN if ready_count else RED)
    for i in cards.size():
        var unit=ledger.fleet[i]
        var r:=_tile(cards[i],host.index==i)
        var x:=r.position.x+17
        var end:=r.end.x-15
        var y:=r.get_center().y
        var ok:bool=ledger.ready(i)
        _txt(x,y-29,unit.name,21,GOLD if host.index==i else FG)
        _txt(end,y-30,"可出击" if ok else "待整备",16,GREEN if ok else RED,2)
        _txt(x,y+6,"驾驶员    "+unit.pilot,15,DIM)
        var amount:=0
        for slot in Supply.SLOTS:
            if unit.slots.get(slot,"")!="":amount+=1
        _txt(end,y+6,"%d DP"%ledger.dp_cost(i) if ok else "%d / %d"%[amount,Supply.SLOTS.size()],17,DIM,2,true)
        _txt(x,y+40,Supply.Catalog.from_slots(unit.slots).weapon_label()+"    /    "+_part(unit.slots.get("armor","")),16,FG)
    var reserve:=0
    for quantity in ledger.stock.values():reserve+=quantity
    _line(left.position.x+17,left.end.y-76,left.size.x-34)
    _row(left,left.end.y-34,"分队仓库","%d 件可用"%reserve)
    var slots:Dictionary=m.slots
    var x:=right.position.x+18
    var y:=right.position.y
    _title(right,m.name,"当前配置")
    for i in Supply.SLOTS.size():
        var slot:String=Supply.SLOTS[i]
        var key:String=slots.get(slot,"")
        _row(right,y+91+i*43,Supply.LABELS[slot],_part(key),FG if key!="" else RED)
    _line(x,y+337,right.size.x-36)
    var plate=Supply.find(slots.get("armor",""))
    _txt(x,y+375,"主甲厚度",18)
    _armor_rows(y+412,plate)
    var ready:bool=ledger.ready(host.index)
    _txt(x,right.end.y-101,"本机可参加部署" if ready else "请在机库补齐出击所需部件。",16,GREEN if ready else RED)


func _shop(m:Dictionary):
    _title(left,"采购目录","%d 种部件"%goods.size())
    for slot in categories:
        var tile:=_tile(categories[slot],slot==category)
        _txt(tile.get_center().x,tile.get_center().y+6,TABS[slot],16,GOLD if category==slot else DIM,1)
    for key in goods:
        if not goods[key].visible:continue
        var tile:=_tile(goods[key],selected==key)
        var center:=tile.get_center()
        var x:=tile.position.x+14
        var end:=tile.end.x-13
        _txt(x,center.y-6,_part(key),17,GOLD if selected==key else FG)
        _txt(end,center.y-6,"%d IP"%ledger.price(key),18,FG,2,true)
        _txt(x,center.y+18,"库存   %d"%ledger.stock.get(key,0),15,DIM)
        if key in m.slots.values():_txt(end,center.y+18,"本机已装",15,GREEN,2)
    _line(left.position.x+16,left.end.y-176,left.size.x-32)
    _txt(left.position.x+16,left.end.y-144,"对照机体",17)
    for i in cards.size():
        var tile:=_tile(cards[i],host.index==i)
        _txt(tile.get_center().x,tile.get_center().y+6,ledger.fleet[i].name,16,GOLD if host.index==i else DIM,1)
    if not _previous.visible:
        _txt(left.position.x+16,left.end.y-33,"切换机体查看现有装备。",15,MUTE)
    if selected=="":return
    var item=Supply.find(selected)
    var price:int=ledger.price(selected)
    var x:=right.position.x+18
    var y:=right.position.y
    var w:=right.size.x-36
    _title(right,item.display_name,"%d IP"%price)
    _span(x,y+83,item.description,w,16,DIM,3)
    _line(x,y+154,w)
    var installed:String=m.slots.get(category,"")
    var current:=_part(installed,true)
    if category=="L":current+="  /  "+_part(m.slots.get("R",""),true)
    _row(right,y+190,m.name+"  现装",current,BLUE)
    match category:
        "armor":
            _txt(x,y+232,"采购厚度",16)
            if installed!="":_txt(right.end.x-18,y+232,"相对现装",15,DIM,2)
            _armor_rows(y+268,item,Supply.find(installed))
        "weapon_l","weapon_r":
            if item.is_missile():_row(right,y+235,"制导","视线指令 / 双联")
            else:_row(right,y+235,"射速","%.0f 发/分"%item.rpm)
            _row(right,y+270,"最大射程","%.0f m"%item.maximum_range)
            if item.primary:
                _row(right,y+305,"破甲穿深" if item.is_missile() else "炮口穿深","%.0f mm"%item.primary.penetration(0.))
                _row(right,y+340,"300 m 穿深","%.0f mm"%item.primary.penetration(300.))
        "L":
            _row(right,y+235,"采购单位","单条机腿")
            if item.mobility:
                _row(right,y+270,"最高前进速度","%.1f m/s"%item.mobility.forward)
                _row(right,y+305,"最高倒车速度","%.1f m/s"%item.mobility.reverse)
                _row(right,y+340,"最高横移速度","%.1f m/s"%item.mobility.strafe)
        _:
            _row(right,y+235,"安装位置",Supply.LABELS[category])
            _row(right,y+270,"每机用量","1 件")
            _span(x,y+314,"拆下的部件可供分队其他机体使用。",w,16)
    var count:=0
    for machine in ledger.fleet:
        count+=machine.slots.values().count(selected)
    var bottom:=right.end.y
    _line(x,bottom-242,w)
    _row(right,bottom-202,"分队已装","%d 件"%count,DIM)
    _row(right,bottom-167,"可用库存","%d 件"%ledger.stock.get(selected,0))
    if price<=0:
        _txt(x,bottom-112,"暂不可采购",16,RED)
    elif ledger.ip>=price:
        _row(right,bottom-112,"采购后余额","%d IP"%(ledger.ip-price),GOLD,20)
    else:
        _row(right,bottom-112,"工业点不足","还差 %d IP"%(price-ledger.ip),RED)

func _report(r:Dictionary):
    var tint:=GREEN if r.result=="胜利" else RED if r.result=="失利" else GOLD
    var x:=left.position.x+18
    var y:=left.position.y
    var w:=left.size.x-36
    var sec:=floori(r.elapsed)
    var job:Dictionary=r.get("campaign",{}).get("mission",{})
    _title(left,job.get("title",r.get("campaign",{}).get("name","轧钢区争夺战")),"%02d:%02d"%[floori(sec/60.),sec%60],DIM)
    _txt(x,y+106,r.result,32,tint)
    _span(x,y+144,r.reason,w,16,DIM,2)
    if job.is_empty():
        _txt(x,y+210,"我方",16,BLUE)
        _txt(left.end.x-18,y+210,"敌方",16,RED,2)
        _txt(left.get_center().x,y+216,"%02d   /   %02d"%[floori(r.score[0]),floori(r.score[1])],28,FG,1,true)
        var total:float=r.score[0]+r.score[1]
        var fraction:float=.5 if total<=0 else r.score[0]/total
        _line(x,y+231,w,RED if total>0 else LINE,4)
        if total>0:_line(x,y+231,w*fraction,BLUE,4)
    else:
        var stats:Dictionary=r.get("mission_stats",{})
        var metric:String={"support":"待援友军存活率","defense":"防线完整度","escort":"运输车剩余耐久","intercept":"敌运输车剩余耐久","assault":"行动时限余量","recover":"行动时限余量"}.get(job.kind,"目标状态")
        var value:float=stats.get("integrity",0.)
        _row(left,y+208,metric,"%d%%"%roundi(100.*value),tint,20)
        _line(x,y+230,w,LINE,4)
        _line(x,y+230,w*value,tint,4)
    _txt(x,y+290,"战损统计",19)
    _row(left,y+332,"本分队失能","%d 台"%r.losses.player)
    _row(left,y+368,"本分队受损模块","%d 个"%r.damage)
    _row(left,y+404,"友军失能","%d 台"%r.losses.ally)
    _row(left,y+440,"敌军失能","%d 台"%r.losses.enemy)
    _line(x,y+468,w)
    _row(left,y+506,"清扫标记","%d 处"%r.marks.size(),GOLD)
    if job.is_empty():
        _span(x,y+553,"胜利后可清扫全部标记，其余情况只结算已确保的残骸。回收己方机体可抵扣维修费。",w,15,DIM,3)
    else:
        _row(left,y+549,("南方" if r.campaign.get("side",0)==0 else "北方")+"信誉","+%d   /   累计 %d"%[r.get("standing",0),int(r.get("standing_total",ledger.service.reputation))],GOLD)
        _span(x,y+581,r.get("mission_stats",{}).get("objective","任务已结算"),w,15,DIM,2)
    _title(right,"工业点结算","IP")
    var entries:=[["参战报酬",r.base],["战果奖励",r.bonus-r.get("objective",0)],["据点积分",r.get("objective",0)],["战场清扫",r.salvage],["维修扣款",-r.repair]]
    if not job.is_empty():
        entries[1][0]="委托报酬"
        entries[2][0]="额外奖励"
    for i in entries.size():
        var entry=entries[i]
        _row(right,y+88+i*33,entry[0],_signed(entry[1]),RED if entry[1]<0 else FG)
    _line(right.position.x+18,y+243,right.size.x-36)
    var capped:bool=r.base+r.bonus+r.salvage<r.repair
    _row(right,y+285,"净收入（最低 0）" if capped else "净收入",_signed(r.net)+" IP",GOLD,23)
    _row(right,y+326,"结算时余额","%d IP"%r.balance,DIM)
    _line(right.position.x+18,y+351,right.size.x-36)
    var received:=0
    for qty in r.items.values():received+=qty
    _txt(right.position.x+18,y+391,"回收入库",19)
    _txt(right.end.x-18,y+391,"%d 件"%received,16,GREEN if received else DIM,2)
    var items:=_page_items()
    if items.is_empty():
        _txt(right.position.x+18,y+435,"本场未回收到部件。",16,MUTE)
    for i in mini(ROWS,items.size()-_offset):
        var key:String=items[_offset+i]
        _row(right,y+430+i*36,_part(key),"× %d"%r.items[key],GREEN)

