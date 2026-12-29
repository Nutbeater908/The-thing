extends "../career/salvage.gd"
## Chart and field scan share the V8 list. Paper and drum are a delayed display only.
const Chart=preload("chart.gd")
const Metal=preload("../bay/console/metal.gd")
const KeyFace=preload("../bay/console/instruments/key_face.gd")
const Housing=preload("../battle/plotting/housing.gdshader")
const PAPER=preload("kit/paper-1/paper_1.png")
const PRINTER=preload("kit/printer-2/printer_2.png")
const IVORY=Color("eee8d2")
const PALE=Color("c9cab2")
const AMBER=Color("ffd07b")
const LIME=Color("b9f594")
const PAGE_SIZE=6
var sound=preload("foley.gd").new()
var ticket=preload("ticket.gd").new()
var counter=preload("kit/counter-0/counter.tscn").instantiate()
var lamp=preload("../bay/console/instruments/library/controls/l1-0/module.tscn").instantiate()
var plates:Array=[]
var covers:Dictionary={}
var printed:Dictionary={}
var pending:Array[int]=[]
var batch_marking:=false
var removing:=false
var report:Dictionary={}
var guns:=0
var credit:=0
var recovery:=0
var last_print:=-1
var pulse:=0.
var impact:=0.
var gap:=0.
var accept_time:=0.
var sealed:=false
var armed:=false
var muted:=false
var notice:=""
var sheet:Rect2
var chute:=Control.new()
var tractor:=Control.new()
var printer:=TextureRect.new()
var feed_time:=.67
var fresh:=true
var survey:=0.
var last_sites:Dictionary={}

func setup(b):
    super(b)
    texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    _face.font_weight=610
    add_child(sound)
    var back=ColorRect.new()
    back.show_behind_parent=true
    back.mouse_filter=MOUSE_FILTER_IGNORE
    back.color=Color("10130f")
    add_child(back)
    back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    plates.append(back)
    for i in 4:
        var plate=ColorRect.new()
        plate.show_behind_parent=true
        plate.mouse_filter=MOUSE_FILTER_IGNORE
        plate.material=ShaderMaterial.new()
        plate.material.shader=Housing
        plate.material.set_shader_parameter("shift",Vector2(47*i,127*i))
        plate.material.set_shader_parameter("side",[.3,.98,.22,.9][i])
        add_child(plate)
        plates.append(plate)
    # Continuous paper travels behind the roller. The whole sheet, including
    # the manifest and the stamp, moves as one piece.
    for part in [chute,tractor,printer]:part.mouse_filter=MOUSE_FILTER_IGNORE
    add_child(chute)
    chute.clip_contents=true
    chute.add_child(tractor)
    tractor.draw.connect(_draw_paper)
    ticket.station=self
    tractor.add_child(ticket)
    printer.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
    printer.texture=PRINTER
    add_child(printer)
    add_child(counter)
    lamp.interactive=false
    lamp.sound_enabled=false
    lamp.initial_value=1.
    lamp.custom_minimum_size=Vector2.ZERO
    add_child(lamp)
    _button("report","战后报告",b.read_report)
    _button("options","设置",b.show_settings)
    buttons.options.tooltip_text="操作台设置   ·   F10"
    for pair in [["all","b2-3"],["drive","b1-1"],["finish","b3-4"],["prev","b1-1"],["next","b1-1"],["report","b3-4"],["options","b1-1"]]:
        var btn:Button=buttons[pair[0]]
        btn.text=""
        var face=KeyFace.new()
        btn.add_child(face)
        face.attach(btn,pair[1],"","")
        covers[pair[0]]=face
    buttons.drive.tooltip_text="现场驾驶  ·  M"
    buttons.report.tooltip_text="查阅本场报告  ·  Enter"
    buttons.prev.tooltip_text="上页  ·  滚轮向上"
    buttons.next.tooltip_text="下页  ·  滚轮向下"
    buttons.all.tooltip_text="补齐尚未登记的残骸。移交前可点击编号取消。"
    buttons.finish.tooltip_text="签收后按联单入账。未标记的残骸将留置。"
    mouse_exited.connect(_leave)
    close_map()

func _leave():
    if _hover!=-1:
        _hover=-1
        _refresh()

func _refresh():
    ticket.queue_redraw()
    queue_redraw()

func _show_station(v:bool):
    for x in plates+[lamp,chute,printer,counter]:x.visible=v
    get_viewport().disable_3d=v
    sound.set_active(v)

func open_map():
    _show_station(true)
    super()
    if fresh:
        fresh=false
        _roll()

func close_map():
    super()
    if plates.is_empty():return
    armed=false
    _finish_printing()
    _show_station(false)

func set_mute(v:bool):
    muted=v
    sound.mute(v)
    _sync()

func square(uid:int)->String:
    var point:=_position(uid)
    return String.chr(65+clampi(floori(point.x/20.),0,7))+str(1+clampi(floori(point.z/22.),0,7))

func description(uid:int,entry:Dictionary)->String:
    match entry.owner:
        "player":return "维修抵扣 %d"%entry.credit
        "ally":return "协作回收"
    if entry.item!="":return Catalog.gun(entry.item).short_name+" 机炮 ×1"
    return "结构材料"

func mark_all():
    batch_marking=true
    super()
    batch_marking=false

func mark(uid:int)->bool:
    if not report.is_empty() or not super(uid):return false
    feed_time=0.
    _roll()
    armed=false
    notice=""
    if map_open:
        if not batch_marking:
            sound.selected()
            if pending.is_empty():gap=maxf(gap,.085)
        pending.append(uid)
        _sync()
    else:
        sound.field_mark()
        _print(uid,false)
    return true

func _print(uid:int,echo:bool):
    if printed.has(uid):return
    var row:=_record(uid)
    printed[uid]=true
    recovery+=row.ip
    credit+=row.credit
    if row.item!="":guns+=1
    counter.set_number(recovery,echo)
    if echo:
        pulse=1.
        last_print=uid
        sound.line(not pending.is_empty())
        if row.ip>0:sound.total(counter)
    _refresh()

func _finish_printing():
    for uid in pending:_print(uid,false)
    pending.clear()
    pulse=0.
    gap=0.
    feed_time=0.
    _roll()
    sound.stop_feed()
    counter.set_number(recovery,false)

func confirm_dispatch()->bool:
    if _tags.size()<_manifest.size() and not armed:
        # Present the exact current selection, even if the printer was still feeding.
        _finish_printing()
        armed=true
        _sync()
        return false
    return true

func cancel_confirmation():
    armed=false
    _sync()

# Only the editable paper can withdraw a tag. A second field scan never toggles it.
func withdraw_mark(uid:int)->bool:
    if not map_open or not report.is_empty() or not _tags.has(uid):return false
    armed=false
    notice=""
    _tags.erase(uid)
    pending.erase(uid)
    if printed.erase(uid):
        var entry:=_record(uid)
        recovery-=entry.ip
        credit-=entry.credit
        if entry.item!="":guns-=1
        counter.set_number(recovery,false)
    if last_print==uid:last_print=-1
    if pending.is_empty():sound.stop_feed()
    sound.selected()
    _sync()
    return true

func left_behind()->Dictionary:
    var loss:={"ip":0,"guns":0,"credit":0,"count":0}
    for uid in _manifest:
        if _tags.has(uid):continue
        var entry:=_record(uid)
        loss.count+=1
        loss.ip+=entry.ip
        loss.credit+=entry.credit
        if entry.item!="":loss.guns+=1
    return loss

func ack(receipt:Dictionary):
    _finish_printing()
    report=receipt
    armed=false
    _hover=-1
    mouse_default_cursor_shape=CURSOR_ARROW
    sound.accept()
    accept_time=.26
    _sync()

func remove_sheet():
    removing=true
    buttons.prev.disabled=true
    buttons.next.disabled=true
    buttons.report.disabled=true
    # Finish the stamp before tearing off this copy.
    if not sealed or impact>0.:
        await get_tree().create_timer(maxf(0.,accept_time)+.4).timeout
    sound.tear()
    var t=create_tween()
    t.tween_property(tractor,"position:y",58.,.21).set_trans(Tween.TRANS_SINE)
    t.tween_property(tractor,"position:y",570.,.325).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
    await t.finished

func show_receipt():
    removing=false
    buttons.report.disabled=false
    _roll()
    show()
    _sync()

func _process(dt:float):
    if not map_open:return
    if feed_time>0.:
        if feed_time>=.67:sound.load_sheet()
        feed_time=maxf(0.,feed_time-minf(dt,.05))
        _roll()
    if report.is_empty():
        survey-=dt
        if survey<=0.:
            survey=.16
            for uid in _manifest:
                if last_sites[uid].distance_to(_position(uid))>.16:
                    _survey()
                    _refresh()
                    break
    gap=maxf(0.,gap-dt)
    if not pending.is_empty() and gap<=0.:
        _print(pending.pop_front(),true)
        gap=.16
    if pulse>0.:
        pulse=maxf(0.,pulse-dt*5.5)
        _roll()
        _refresh()
    if accept_time>0.:
        accept_time-=dt
        if accept_time<=0.:
            sealed=true
            if not report.marks.is_empty():
                impact=1.
                sound.seal()
            _refresh()
    if impact>0.:
        impact=maxf(0.,impact-dt*5.)
        _roll()
        _refresh()

func _survey():
    _pins.clear()
    for uid in _manifest:
        last_sites[uid]=_position(uid)
        var p:=_project(_position(uid))
        var pos:Vector2=p.clamp(_region.position+Vector2(30,21),_region.end-Vector2(30,21))
        var placed:=false
        for radius in [52,83,117,152,189,230,274]:
            for n in 16:
                var point:Vector2=(pos+Vector2.from_angle(n*TAU/16.-.6)*radius).round()
                if not _region.grow(-28).has_point(point):continue
                var exclusion:=Rect2(point-Vector2(56,39),Vector2(112,78))
                if _pins.values().any(func(other):return exclusion.has_point(other)):continue
                _pins[uid]=point
                placed=true
                break
            if placed:break
        if not placed:_pins[uid]=pos

func _pick(p:Vector2)->int:
    if feed_time>0. and sheet.has_point(p):return -1
    for uid in _pins:
        if Rect2(_pins[uid]-Vector2(27,20),Vector2(54,40)).has_point(p):return uid
    for uid in _pins:
        var a:=_project(_position(uid))
        if p.distance_to(a)<=14. or p.distance_to(Geometry2D.get_closest_point_to_segment(p,a,_pins[uid]))<=6.:return uid
    return super(p)

func _gui_input(e:InputEvent):
    if not map_open or removing:return
    if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
        _turn(1 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1)
        accept_event()
        return
    if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
        var uid:=_pick(e.position)
        if uid>=0:
            _page=floori(float(_manifest.find(uid))/PAGE_SIZE)
            if report.is_empty() and not withdraw_mark(uid):mark(uid)
            _sync()
        accept_event()
        return
    var last:=_hover
    super(e)
    if last!=_hover:
        mouse_default_cursor_shape=CURSOR_POINTING_HAND if _hover!=-1 else CURSOR_ARROW
        _refresh()

func _pages()->int:
    return maxi(1,ceili(float(_manifest.size())/PAGE_SIZE))

func _layout():
    if not map_open:return
    var top:=((size-Vector2(1600,900))*.5).round()
    _area=Rect2(top,Vector2(1600,900))
    _chart=Rect2(top+Vector2(10,10),Vector2(760,880))
    _table=Rect2(top+Vector2(778,10),Vector2(812,880))
    var d:=_table.position
    _scale=698./160.
    _region=Rect2(_chart.position+Vector2(31,48),Vector2(160,176)*_scale)
    var rects=[_chart,Rect2(d,Vector2(812,70)),Rect2(d+Vector2(0,77),Vector2(812,640)),Rect2(d+Vector2(0,724),Vector2(812,156))]
    for i in rects.size():
        var plate=plates[i+1]
        plate.position=rects[i].position
        plate.size=rects[i].size
        plate.material.set_shader_parameter("extent",plate.size)
    sheet=Rect2(d+Vector2(76,153),Vector2(660,554))
    chute.position=sheet.position-Vector2(5,0)
    chute.size=sheet.size+Vector2(20,9)
    tractor.size=sheet.size
    ticket.size=sheet.size
    printer.position=d+Vector2(12,80)
    printer.size=Vector2(788,106)
    _roll()
    counter.position=d+Vector2(574,6)
    counter.size=Vector2(198,59)
    lamp.position=d+Vector2(256,14)
    lamp.size=Vector2(42,42)
    _place("options",Rect2(d+Vector2(26,782),Vector2(136,80)))
    _place("drive",Rect2(d+Vector2(171,782),Vector2(174,80)))
    _place("all",Rect2(d+Vector2(354,782),Vector2(184,80)))
    _place("finish",Rect2(d+Vector2(547,782),Vector2(235,80)))
    _place("prev",Rect2(d+Vector2(8,408),Vector2(66,54)))
    _place("next",Rect2(d+Vector2(739,408),Vector2(66,54)))
    _place("report",Rect2(d+Vector2(530,782),Vector2(252,80)))
    _survey()
    _sync()

func _sync():
    if not map_open:return
    _rows.clear()
    for i in range(_page*PAGE_SIZE,mini((_page+1)*PAGE_SIZE,_manifest.size())):
        var r:Rect2=ticket.row_rect(i%PAGE_SIZE)
        r.position+=sheet.position
        _rows[_manifest[i]]=r
    buttons.prev.visible=_pages()>1
    buttons.next.visible=_pages()>1
    buttons.prev.disabled=removing or _page==0
    buttons.next.disabled=removing or _page==_pages()-1
    covers.prev.sync("‹","",false,not muted)
    covers.next.sync("›","",false,not muted)
    var complete:=not report.is_empty()
    for id in ["drive","all","finish"]:buttons[id].visible=not complete
    buttons.report.visible=complete
    buttons.drive.disabled=not battle.can_drive_salvage()
    buttons.all.disabled=_tags.size()==_manifest.size() or complete
    buttons.finish.disabled=complete
    covers.options.sync("设置","",false,not muted)
    covers.drive.sync("现场驾驶","",false,not muted)
    covers.all.sync("补齐标记" if not _tags.is_empty() and not buttons.all.disabled else "全部标记","",false,not muted)
    var label:="移交清扫队"
    if armed:label="确认移交" if not _tags.is_empty() else "放弃回收"
    # The handover relay already includes both halves of its click.
    covers.finish.sync(label,"",armed,not muted and not armed and _tags.size()<_manifest.size())
    covers.report.sync("战后报告","",false,not muted)
    _refresh()

func _roll():
    var travel:=floorf(542.*pow(feed_time/.67,1.38)/4.)*4.
    tractor.position=Vector2(5,roundf(pulse*1.8+impact*2.)-travel)

func _draw_paper():
    for i in [3,7,10]:
        tractor.draw_texture_rect(PAPER,Rect2(Vector2(i*.48,i*.7),sheet.size),false,Color(0,0,0,.17))
    tractor.draw_texture_rect(PAPER,Rect2(Vector2.ZERO,sheet.size),false)

func _draw():
    if not battle:return
    if not map_open:
        _driver_screen()
        return
    for i in range(1,plates.size()):
        var plate=plates[i]
        for j in 4:
            var a:Vector2=plate.position+Vector2(13 if j%2==0 else plate.size.x-13,13 if j<2 else plate.size.y-13)
            Metal.bolt(self,a,[.8,-.75,-1.02,.41][(i+j)%4])
    Chart.paint(self)
    var d:=_table.position
    _txt(d+Vector2(36,45),"战场清扫",26,IVORY)
    _txt(d+Vector2(163,44),"联单",21,PALE)
    _txt(d+Vector2(303,43),"已入账" if not report.is_empty() else "已停火",19,LIME)
    _txt(d+Vector2(558,43),"回收款   IP",18,IVORY,2)
    var well=Rect2(d+Vector2(22,88),Vector2(768,618))
    draw_style_box(Metal.box(Color("1c2720"),Color("858572"),5,2,3),well)
    draw_rect(well.grow(-7),Color("535a49"),false,1.)
    for j in range(85):
        var p=d+Vector2(40,205+5.7*j)
        var q=d+Vector2(772,205+5.7*j)
        var l=17 if j%7==0 else 7
        draw_line(p,p+Vector2(l,0),PALE)
        draw_line(q,q-Vector2(l,0),PALE)
    var hint="点击地图编号或联单行登记，再点可撤销"
    var color=IVORY
    if not report.is_empty():
        hint="签收 %d 处     机炮 %d 门     抵扣 %d IP     签收余额 %d IP"%[report.marks.size(),guns,credit,report.balance]
        color=LIME
    elif notice!="":
        hint=notice
        color=AMBER
    elif armed:
        var loss:=left_behind()
        hint="将留置 %d 处     放弃 %d IP、机炮 %d 门、维修抵扣 %d IP"%[loss.count,loss.ip,loss.guns,loss.credit]
        color=AMBER
    elif _hover>=0:
        var damage:Dictionary=battle.units[_hover].node.armor.damage
        var entry:=_record(_hover)
        var reason:String=description(_hover,entry)
        if entry.owner=="enemy" and entry.item=="":
            reason="炮体受损，回收材料" if maxi(damage.get("GUN",0),damage.get("GUN_L",0))>0 else "供弹受损，回收材料"
        hint="%02d   %s残骸   /   %s   ·   %s"%[_manifest.find(_hover)+1,SIDE[entry.owner],reason,"点击撤销" if _tags.has(_hover) else "点击标记"]
    elif _manifest.size()==_tags.size():
        hint="全部残骸已标记，可移交清扫队"
        color=LIME
    _txt(d+Vector2(37,763),hint,18,color)
    if armed:
        _txt(d+Vector2(774,763),"Esc 取消",16,PALE,2)
    elif report.is_empty():
        _txt(d+Vector2(774,763),"机炮 %d 门    抵扣 %d IP"%[guns,credit],16,LIME if guns+credit>0 else PALE,2)
    draw_line(d+Vector2(34,775),d+Vector2(778,775),Color("1e221c"),1.)
    draw_line(d+Vector2(34,776),d+Vector2(778,776),Color("828367"),1.)
    if not report.is_empty():
        _txt(d+Vector2(178,817),"移交回执",18,IVORY)
        _txt(d+Vector2(178,840),"回收",16,PALE,0)

func _driver_screen():
    var p:=(size*.5).round()
    var has:=_target>=0
    var marked:=_tags.has(_target)
    var color=LIME if marked else (AMBER if has else IVORY)
    for a in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
        draw_line(p+a*5,p+a*17,Color.BLACK,4.,true)
        draw_line(p+a*5,p+a*16,color,2.,true)
    draw_circle(p,1.7,color)
    if has:
        draw_arc(p,30,0,TAU,64,Color("151c18bc"),5.,true)
        draw_arc(p,30,0,TAU,64,Color(color,.72),1.2,true)
        if _held>0:draw_arc(p,30,-PI*.5,-PI*.5+TAU*_held/HOLD,64,AMBER,4.,true)
    var a:=(Vector2(p.x-359,size.y-138)).round()
    draw_style_box(Metal.box(Color("141b17ef"),Color("939581"),6,2,5),Rect2(a,Vector2(718,110)))
    for x in [12,706]:
        for y in [12,98]:Metal.bolt(self,a+Vector2(x,y),x*.05+y*.02)
    _txt(a+Vector2(34,39),"清扫   %02d / %02d"%[_tags.size(),_manifest.size()],20,LIME)
    if has:
        var rec:=_record(_target)
        _txt(a+Vector2(358,39),"%02d  %s    %s"%[_manifest.find(_target)+1,SIDE[rec.owner],description(_target,rec)],18,IVORY,1)
        _txt(a+Vector2(683,39),"%.1f m"%_distance,20,IVORY,2,true)
    else:
        _txt(a+Vector2(683,39),"将准星对准 22 m 内的残骸",18,IVORY,2)
    draw_line(a+Vector2(32,55),a+Vector2(686,55),Color("7d8774"))
    var action="已标记" if marked else (_hint if has and _hint!="" else "按住 E 标记")
    _txt(a+Vector2(34,87),action,20,color)
    _txt(a+Vector2(683,87),"WASD 移动      Tab 视角      M 返回调度台" if battle.clearing else "战斗中    /    仅限安全区域",17,IVORY,2)
