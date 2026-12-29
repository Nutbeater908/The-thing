extends "base_ui.gd"
## Real hardware is transferred only by the ledger. Selection works on the
## mounted 3D meshes as well as the socket list (including empty sockets).
var slot:="weapon_r"
var sockets:Dictionary={}

func setup(owner_node):
    host=owner_node
    ledger=host.ledger
    theme=STATION
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _face.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC"])
    _face.font_weight=530
    _digits.font_names=PackedStringArray(["Bahnschrift","Consolas","Microsoft YaHei"])
    _digits.font_weight=620
    for i in ledger.fleet.size():cards.append(_hit("Hull%d"%i,host.select_machine.bind(i)))
    for key in Supply.SLOTS:sockets[key]=_hit(key,select_slot.bind(key))
    for id in Supply.ids():goods[id]=_hit("item_"+id,choose.bind(id))
    for key in ["home","shop","battle"]:
        buttons[key]=_button(key,ACTIONS[key],host.navigate.bind(key))
    buttons.remove=_button("remove","卸下入库",change.bind(""))
    buttons.mount=_button("mount","安装所选",_install)
    buttons.mount.theme_type_variation=&"PrimaryButton"
    buttons.mount.add_theme_color_override("font_color",GOLD)
    resized.connect(_layout)
    select_slot(slot)

func _install():
    if selected!="":change(selected)

func select_slot(key:String):
    slot=key
    var equipped:String=ledger.fleet[host.index].slots[slot]
    var available:=Supply.slot_ids(slot)
    var candidate:String=equipped if equipped!="" else available[0]
    for id in available:
        if id!=equipped and ledger.stock.get(id,0)>0:
            candidate=id
            break
    _notice=""
    host.bay.selected="cab" if slot=="armor" else slot
    host.bay.update_paint()
    choose(candidate)

func choose(id:String):
    if id not in Supply.slot_ids(slot):return
    _notice=""
    selected=id
    _layout()

func change(id:String):
    if not visible or host.switching:return
    var old:String=ledger.fleet[host.index].slots[slot]
    if id==old:return
    if ledger.equip(host.index,slot,id):
        host.build_preview(slot)
        host.bay.cue("land" if id!="" else "servo")
        select_slot(slot)
        selected=id if id!="" else old
        _notice=(_part(id)+" 已安装" if id!="" else _part(old)+" 已入库")
        if old!="" and id!="":_notice+="    /    "+_part(old)+" 已入库"
        _notice_color=GREEN
    else:
        _notice=ledger.error
        _notice_color=RED
    _layout()

func _layout():
    if not host or cards.is_empty() or selected=="":return
    for child in get_children():child.hide()
    var w:=minf(408.,size.x*.26-18.)
    var h:=minf(725.,size.y-182.)
    var y:=roundf((size.y-h)*.5)
    left=Rect2(22,y,w,h)
    right=Rect2(size.x-w-22,y,w,h)
    var cw:=(w-26.)/3.
    for i in cards.size():_place(cards[i],left.position.x+16+i*cw,y+67,cw-6,47)
    var sh:=floorf((h-220.)/Supply.SLOTS.size())
    for i in Supply.SLOTS.size():_place(sockets[Supply.SLOTS[i]],left.position.x+16,y+135+i*sh,w-32,sh-6)
    var offered:=Supply.slot_ids(slot)
    var rh:=floorf((h-289.)/maxi(4,offered.size()))
    for i in offered.size():_place(goods[offered[i]],right.position.x+16,y+67+i*rh,w-32,rh-7)
    var current:String=ledger.fleet[host.index].slots[slot]
    _place(buttons.remove,right.position.x+16,right.end.y-72,126,52)
    _place(buttons.mount,right.position.x+150,right.end.y-72,w-166.,52)
    buttons.mount.text="已安装" if selected==current else ("替换部件" if current!="" else "安装所选")
    buttons.mount.disabled=selected==current or ledger.stock.get(selected,0)<1
    buttons.remove.disabled=current==""
    _place(buttons.home,22,size.y-70,165,50)
    _place(buttons.shop,right.position.x,size.y-70,141,50)
    _place(buttons.battle,right.position.x+153,size.y-70,w-153,50)
    buttons.battle.disabled=_ready_count()==0 or get_window().has_meta("ledger_blocked")
    queue_redraw()

func _draw():
    if not host or not visible or selected=="":return
    var m=ledger.fleet[host.index]
    _panel(Rect2(0,0,size.x,76))
    _line(24,17,5,GOLD,43)
    _txt(42,28,"THE THING    /    REFIT",14,MUTE,0,true)
    _txt(41,59,"机库换装",25)
    _txt(size.x*.5,46,m.name+"    /    "+m.pilot,20,FG,1)
    _txt(size.x-23,49,"%d IP"%ledger.ip,28,GOLD,2,true)
    _panel(left)
    _panel(right)
    _title(left,"装配位置","已自动保存" if ledger.error=="" else "检查档案")
    for i in cards.size():
        var r:=_tile(cards[i],host.index==i)
        _txt(r.get_center().x,r.get_center().y+6,ledger.fleet[i].name,16,GOLD if host.index==i else FG,1)
    for key in sockets:
        var r:=_tile(sockets[key],slot==key)
        var id:String=m.slots[key]
        _txt(r.position.x+14,r.get_center().y+6,Supply.LABELS[key],16,GOLD if slot==key else DIM)
        _txt(r.end.x-14,r.get_center().y+6,_part(id),17,FG if id!="" else RED,2)
    _line(left.position.x+18,left.end.y-70,left.size.x-36)
    var ready:bool=ledger.ready(host.index)
    _row(left,left.end.y-29,"作战部署","%d DP"%ledger.dp_cost(host.index) if ready else "缺件 · 不可部署",GREEN if ready else RED)
    _title(right,"分队仓库",Supply.LABELS[slot])
    for id in Supply.slot_ids(slot):
        var r:=_tile(goods[id],selected==id)
        var p:=r.position.x+14
        var y:=r.get_center().y
        var n:int=ledger.stock.get(id,0)
        _txt(p,y-4,_part(id),17,GOLD if selected==id else FG)
        _txt(r.end.x-14,y-4,"× %d"%n,18,GREEN if n else MUTE,2)
        var part=Supply.find(id)
        var desc:="通用备件"
        if slot in Supply.MOUNTS:
            desc="双联破甲     %d mm 穿深"%part.primary.penetration(0.) if part.is_missile() else "%d 发/分     %d mm 近距穿深"%[part.rpm,part.primary.penetration_mm[0].y]
        if slot=="armor":desc="前 %d    侧 %d    后 %d mm"%[part.front,part.side,part.rear]
        _txt(p,y+20,desc,14,DIM)
        if m.slots[slot]==id:_txt(r.end.x-14,y+20,"当前",14,BLUE,2)
    var held:=[]
    for unit in ledger.fleet:
        if selected in unit.slots.values():held.append(unit.name.left(2))
    var y:=right.end.y-188
    _line(right.position.x+18,y-27,right.size.x-36)
    _row(right,y,"在装机号","  /  ".join(held) if not held.is_empty() else "—")
    _row(right,y+34,"采购单价","%d IP"%ledger.price(selected),GOLD)
    var hint:="替换后，原部件自动归还仓库。"
    if ledger.stock.get(selected,0)==0 and selected!=m.slots[slot]:hint="无库存。可从其他机体卸下或采购。"
    if m.slots.cab=="" or m.slots.bed=="":hint="补齐支撑结构后显示所挂部件。"
    _txt(right.position.x+18,y+76,hint,15,DIM)
    _panel(Rect2(0,size.y-86,size.x,86))
    _txt(size.x*.5,size.y-38,_notice if _notice!="" else "点选机体部件或左侧位置    /    右键环绕    滚轮缩放",16,_notice_color if _notice!="" else DIM,1)
