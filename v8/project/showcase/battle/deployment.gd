extends Control
## One operational map for the initial deployment, live reinforcement orders and the result.
## Buttons only issue requests; the operation owns all costs, statuses and time.
const STATION=preload("res://resources/ui/workstation/workstation_theme.tres")
const CATALOG=preload("res://parts/catalog.tres")
const INK=Color("0c1316")
const PLATE=Color("182124")
const LINE=Color("415053")
const FG=Color("f0eee4")
const DIM=Color("acbbbc")
const MUTE=Color("819395")
const GOLD=Color("ffca76")
const BLUE=Color("7fd5f6")
const RED=Color("fd886c")
const FILL=Color("202c30")
const MAP_BG=Color("243136")
const UNIT_COLOR=Color("d2f7c0")
const TEAM=[BLUE,RED]
const WEST_EAST=["西侧入口","东侧入口"]
const COMMANDS={"drive":"亲自驾驶","ai":"派遣 AI","take":"接管驾驶","resume":"返回驾驶","watch":"观战","retreat":"撤退","retry":"重新部署","bay":"返回装配台"}
var scene
var op
var campaign:Dictionary={}
var selected:=-1
var lane:=0
var buttons:Dictionary={}
var cards:Dictionary={}
var spawns:Array[Button]=[]
var main:Rect2
var left:Rect2
var right:Rect2
var chart:Rect2
var region:Rect2
var ppm:=1.
var ticker:=0.
var confirming:=false
var face:SystemFont
var numbers:SystemFont
static var _map_fonts:Dictionary={}

func _typeset(weight:int):
    if not _map_fonts.has(weight):
        var main_face:=SystemFont.new()
        main_face.font_weight=weight
        main_face.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC"])
        var digits:=SystemFont.new()
        digits.font_weight=620
        digits.font_names=PackedStringArray(["Bahnschrift","Consolas","Microsoft YaHei"])
        if weight==600:digits.fallbacks=[main_face]
        _map_fonts[weight]=[main_face,digits]
    face=_map_fonts[weight][0]
    numbers=_map_fonts[weight][1]

var _slots:Array=[]
var _sites:Array=[]
var _key=""

func setup(b):
    scene=b
    op=b.op
    mouse_filter=MOUSE_FILTER_STOP
    theme=STATION
    if not face:_typeset(530)
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    for key in COMMANDS:
        var button=_button(COMMANDS[key],_command.bind(key))
        button.name=key
        if key in ["drive","take","retry"]:
            _primary(button)
        buttons[key]=button
    if scene.has_method("switch_difficulty"):
        buttons.difficulty=_button("",_switch_difficulty)
        buttons.difficulty.tooltip_text="点击切换轻松或标准难度。首台机体出击后锁定。"
    for unit in op.roster:
        if unit.owner=="player":
            var card=_hitbox(select_unit.bind(unit.id))
            card.name="Unit%d"%unit.id
            cards[unit.id]=card
    for i in 2:
        var slot=_hitbox(select_lane.bind(i))
        slot.name="Lane%d"%i
        spawns.append(slot)
    _slots=cards.keys()
    # Ignore decorative render geometry; the map shows usable surfaces and actual cover.
    for item in scene.data.objects:
        if item[7] in ["floor","solid","tank","north","south","deck","edge"] and item[6]!="ground":
            _sites.append(item)
    resized.connect(_layout)
    _layout()

func _button(title:String,action:Callable)->Button:
    var button=Button.new()
    button.text=title
    button.focus_mode=FOCUS_NONE
    button.mouse_default_cursor_shape=CURSOR_POINTING_HAND
    button.add_theme_font_size_override("font_size",17)
    button.add_theme_color_override("font_color",FG)
    button.pressed.connect(action)
    add_child(button)
    return button

func _primary(button:Button):
    button.theme_type_variation=&"PrimaryButton"
    button.add_theme_color_override("font_color",GOLD)
    button.add_theme_font_size_override("font_size",19)

func _hitbox(action:Callable)->Button:
    var button=_button("",action)
    var blank:=StyleBoxEmpty.new()
    for state in ["normal","hover","pressed","disabled","focus"]:
        button.add_theme_stylebox_override(state,blank)
    button.mouse_entered.connect(queue_redraw)
    button.mouse_exited.connect(queue_redraw)
    return button

func open_screen():
    op=scene.op
    confirming=false
    selected=-1
    if scene.current_id>=0 and cards.has(scene.current_id):selected=scene.current_id
    if selected<0:
        for id in _slots:
            if op.roster[id].status=="active":
                selected=id
                break
    if selected<0:_next_reserve()
    show()
    _layout()

func _next_reserve():
    selected=_slots[0] if not _slots.is_empty() else -1
    for id in _slots:
        if op.roster[id].status=="reserve":
            selected=id
            if op.can_deploy(id):return

func select_unit(id:int):
    if not cards.has(id):return
    selected=id
    confirming=false
    _sync()

func select_lane(index:int):
    lane=clampi(index,0,1)
    confirming=false
    if selected>=0 and op.roster[selected].status!="reserve":
        for id in _slots:
            if op.roster[id].status=="reserve":
                _next_reserve()
                break
    _sync()

func _switch_difficulty():
    if not visible or scene.started or op.result!="":return
    scene.switch_difficulty()
    op=scene.op
    _sync()

func _command(action:String):
    if not visible or not buttons[action].visible or buttons[action].disabled:return
    if action=="retreat" and not confirming:
        confirming=true
        _sync()
        return
    confirming=false
    scene.command(action,selected,lane)
    if action=="ai" and visible and op.roster[selected].status=="active":
        _next_reserve()
    if visible and is_inside_tree():_sync()

func _place(button:Button,r:Rect2):
    button.position=r.position.round()
    button.size=r.size.round()

func _layout():
    if not scene or _slots.is_empty():return
    var w:=minf(size.x-48.,1560.)
    var h:=minf(size.y-30.,992.)
    main=Rect2(((size-Vector2(w,h))*.5).round(),Vector2(w,h))
    var side:=clampf((w-618.)*.5,352.,406.)
    left=Rect2(main.position+Vector2(0,80),Vector2(side,h-146))
    right=Rect2(Vector2(main.end.x-side,left.position.y),left.size)
    chart=Rect2(Vector2(left.end.x+16,left.position.y),Vector2(right.position.x-left.end.x-32,left.size.y))
    ppm=minf((chart.size.x-48.)/160.,(chart.size.y-50.)/176.)
    region=Rect2((chart.get_center()-Vector2(80,88)*ppm).round(),Vector2(160,176)*ppm)
    var card_h:=floorf((left.size.y-220.)/maxi(1,_slots.size()))
    for i in _slots.size():
        _place(cards[_slots[i]],Rect2(left.position+Vector2(14,106+i*card_h),Vector2(side-28.,card_h-9.)))
    for i in 2:
        var p:=_project(scene.spawns[i])
        # The two lanes are close together. Keep each callout on its own side of the road.
        var half:=region.get_center().x
        var x0:=minf(p.x-58.,half-121.) if i==0 else maxf(p.x-58.,half+5.)
        var bounds:=Rect2(Vector2(x0,p.y+5.),Vector2(116,46))
        bounds.position.x=clampf(bounds.position.x,chart.position.x+10,chart.end.x-bounds.size.x-10)
        bounds.position.y=minf(bounds.position.y,chart.end.y-bounds.size.y-12)
        _place(spawns[i],bounds)
    var x:=right.position.x+18
    var y:=right.end.y-80
    var width:=right.size.x-36
    _place(buttons.ai,Rect2(x,y,width*.39,57))
    _place(buttons.drive,Rect2(x+width*.39+9,y,width*.61-9,57))
    for action in ["take","retry"]:_place(buttons[action],Rect2(x,y,width,57))
    if buttons.has("difficulty"):
        _place(buttons.difficulty,Rect2(main.end.x-192,main.end.y-48,192,44))
    _place(buttons.bay,Rect2(main.position.x,main.end.y-48,174,44))
    _place(buttons.retreat,Rect2(main.position.x,main.end.y-48,174,44))
    _place(buttons.watch,Rect2(main.end.x-320,main.end.y-48,128,44))
    _sync()

func _sync():
    if selected<0:return
    var r=op.roster[selected]
    var complete:bool=op.result!=""
    var active:bool=r.status=="active"
    var ready:bool=r.status=="reserve"
    var own:bool=scene.current_id==selected and active
    var free:bool=not complete and ready and op.can_deploy(selected)
    var can_return:bool=scene.current_id>=0
    buttons.ai.visible=ready and not complete
    buttons.drive.visible=buttons.ai.visible
    buttons.ai.disabled=not free
    buttons.drive.disabled=not free
    buttons.take.visible=active and not own and not complete
    buttons.resume.visible=can_return and not complete
    if own:
        _place(buttons.resume,Rect2(right.position.x+18,right.end.y-80,right.size.x-36,57))
        _primary(buttons.resume)
    else:
        _place(buttons.resume,Rect2(main.end.x-180,main.end.y-48,180,44))
    buttons.watch.visible=scene.started and not complete
    _place(buttons.watch,Rect2(main.end.x-(320 if can_return and not own else 128),main.end.y-48,128,44))
    buttons.retry.visible=complete
    buttons.retreat.visible=scene.started and not complete
    buttons.retreat.text="确认撤退" if confirming else "撤退"
    buttons.retreat.add_theme_color_override("font_color",RED if confirming else DIM)
    buttons.bay.visible=complete or not scene.started
    if buttons.has("difficulty"):
        buttons.difficulty.visible=not scene.started and not complete
        var easy:bool=get_window().get_meta("easy_battle",true)
        buttons.difficulty.text="难度    /    %s    ›"%("轻松" if easy else "标准")
        buttons.difficulty.add_theme_color_override("font_color",GOLD if easy else FG)
    for slot in spawns:slot.visible=not complete
    queue_redraw()

func _process(dt:float):
    if not visible or not scene or selected<0:return
    ticker+=dt
    if ticker<.1:return
    ticker=0.
    var key=[op.roster[selected].status,op.dp.player,scene.current_id,scene.started,op.result,scene.paused]
    if str(key)!=_key:
        _key=str(key)
        _sync()
    elif scene.started and not scene.paused and op.result=="":queue_redraw()

func _txt(p:Vector2,s:String,px:=16,c:=FG,align:=0,numeric:=false):
    var font= numbers if numeric else face
    if align:p.x-=font.get_string_size(preload("res://content/words.gd").display(s),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*(.5 if align==1 else 1.)
    draw_string(font,p.round(),preload("res://content/words.gd").display(s),HORIZONTAL_ALIGNMENT_LEFT,-1,px,c)

func _line(a:Vector2,b:Vector2,c:=LINE,w:=1.):
    draw_line(a,b,c,w,true)

func _rule(p:Vector2,w:float):
    _line(p,p+Vector2(w,0))

func _project(position3:Vector3)->Vector2:
    return region.position+Vector2(position3.x,position3.z)*ppm

func _time(seconds:float)->String:
    var s:=maxi(0,ceili(seconds))
    return "%02d:%02d"%[floori(s/60.),s%60]

func _frame(r:Rect2):
    draw_rect(r,PLATE)
    draw_rect(r,LINE,false)
    for p in [r.position,r.end]:
        var d=Vector2.ONE if p==r.position else -Vector2.ONE
        _line(p,p+Vector2(15*d.x,0),MUTE,2)
        _line(p,p+Vector2(0,15*d.y),MUTE,2)

func _bar(p:Vector2,w:float,h:float,f:float,c:Color,reverse:=false):
    draw_rect(Rect2(p,Vector2(w,h)),LINE)
    var filled:=clampf(f,0.,1.)*w
    if filled>0.:
        draw_rect(Rect2(p+Vector2(w-filled if reverse else 0.,0),Vector2(filled,h)),c)


func _draw():
    if not scene or selected<0 or not is_visible_in_tree():return
    draw_rect(Rect2(Vector2.ZERO,size),INK)
    for i in range(0,int(size.x),48):
        _line(Vector2(i,0),Vector2(i,size.y),Color("111b1e"))
    _frame(left)
    _frame(right)
    _frame(chart)
    _draw_header()
    _draw_roster()
    _draw_orders()
    _draw_field()

func _draw_header():
    var p:=main.position
    var c:=main.get_center().x
    var complete:bool=op.result!=""
    var phase:="战前部署"
    if complete:phase="作战结束"
    elif scene.paused:phase="战术暂停"
    elif scene.started:phase="实时调度"
    draw_rect(Rect2(p+Vector2(0,11),Vector2(5,43)),GOLD)
    if campaign.is_empty():
        _txt(p+Vector2(17,22),"ARENA    /    STEELWORKS" if scene.has_method("arena_order") else "01    /    STEELWORKS",14,MUTE,0,true)
        _txt(p+Vector2(15,54),"轧钢区争夺战",26)
    else:
        var prefix:="第一章" if campaign.get("mission",{}).has("story") else "战区行动"
        _txt(p+Vector2(17,22),prefix+"    /    "+campaign.type,14,GOLD)
        _txt(p+Vector2(15,54),campaign.name,26)
    _txt(Vector2(main.end.x,p.y+25),phase,20,GOLD,2)
    var hint:="首台出击后开始计时"
    if complete:hint="交战用时  "+_time(op.elapsed)
    elif scene.paused:hint="Esc  解除暂停"
    elif scene.started:hint="战斗持续中    /    Esc  暂停"
    _txt(Vector2(main.end.x,p.y+52),hint,15,DIM,2)
    _txt(Vector2(c,p.y+45),op.result if complete else _time(op.duration-op.elapsed),31,FG,1,true)
    if op.mission:
        _txt(Vector2(c-80,p.y+43),op.mission.title,19,GOLD,2)
        _txt(Vector2(c+80,p.y+43),op.mission.detail(),16,FG)
    else:
        for i in 2:
            var x:=c-270 if i==0 else c+64
            _bar(Vector2(x,p.y+44),206,5,op.score[i]/op.goal,TEAM[i],i==0)
            _txt(Vector2(c+(-64 if i==0 else 64),p.y+35),"%02d"%op.points(i),28,TEAM[i],2 if i==0 else 0,true)
            _txt(Vector2(c+(-270 if i==0 else 270),p.y+33),"我方" if i==0 else "敌方",16,TEAM[i],0 if i==0 else 2)
    _rule(p+Vector2(0,67),main.size.x)
    var guide:="选择机库中的机体和南侧入口，然后派遣 AI 或亲自驾驶。"
    if buttons.has("difficulty") and get_window().get_meta("easy_battle",true):
        guide="轻松    /    敌方薄甲、反应较慢。可先派两台 AI，再亲自驾驶。"
    if scene.has_method("arena_order"):
        guide=("轻松 · 敌方反应较慢" if get_window().get_meta("easy_battle",true) else "标准 · 双方同等反应")+"    /    先选机体和入口，亲自驾驶或派遣 AI。"
    if op.mission:
        guide=op.mission.objective()+"    /    完成委托  +%d IP"%int(campaign.mission.get("pay",0))
        if op.mission.kind in ["assault","recover"]:guide+="    /    48 秒内完成有额外奖励"
    if scene.started:guide="M  返回战场      /      选择分队机体可随时接管。"
    if scene.message!="":guide=scene.message
    if complete:guide=op.result+"    /    "+op.reason
    elif confirming:guide="再次点击确认撤退，结束本次战斗。选择任意机体可取消。"
    _txt(Vector2(c,main.end.y-21),guide,16,GOLD if confirming else DIM,1)

func _draw_roster():
    var x:=left.position.x+19
    var y:=left.position.y
    var end:=left.end.x-19
    var finished:bool=op.result!=""
    _txt(Vector2(x,y+35),"分队机库",21)
    _txt(Vector2(end,y+35),"%d DP"%op.dp.player,27,GOLD,2,true)
    _rule(Vector2(x,y+51),end-x)
    _txt(Vector2(x,y+82),"部署点补给",16,DIM)
    var eta:float=op.next_support("player")
    _txt(Vector2(end,y+82),"—" if eta<0 else "+%d DP     /     %s"%[op.rules.supply_dp,_time(eta)],17,DIM,2,true)
    var loss:=0
    for id in _slots:
        var r=op.roster[id]
        var slot:Rect2=cards[id].get_rect()
        var on:bool=id==selected
        var dead:bool=r.status=="disabled"
        var live:bool=r.status=="active"
        var seat:bool=id==scene.current_id and live
        if dead:loss+=1
        var shade:=RED if dead else UNIT_COLOR if live else DIM
        var status:="待命"
        if dead:status="失能"
        elif live:
            if finished:status="在场"
            elif scene.paused:status="已暂停"
            else:status="AI 代驾" if seat else "AI 作战"
        elif r.status=="withdrawn":status="撤离"
        elif r.status=="unavailable":status="装配不全"
        elif not finished and not op.can_deploy(id):status="点数不足"
        draw_rect(slot,Color("34352f") if on else FILL if cards[id].is_hovered() else INK)
        draw_rect(slot,GOLD if on else DIM if cards[id].is_hovered() else LINE,false)
        if on:draw_rect(Rect2(slot.position,Vector2(4,slot.size.y)),GOLD)
        var a:=slot.position.x+18
        var b:=slot.end.x-16
        var z:=slot.get_center().y
        _txt(Vector2(a,z-25),r.name,21,GOLD if on else FG)
        _txt(Vector2(b,z-25),status,16,shade,2)
        var armor=CATALOG.reinforced if r.reinforced else CATALOG.original
        _txt(Vector2(a,z+7),r.get("weapon_name",CATALOG.player_default.get("short_name"))+"    /    "+r.get("armor_name",armor.display_name),15,MUTE if dead else DIM)
        var note:String=r.get("fit_note","驾驶员    "+r.pilot)
        if finished and r.has("fit_note"):note="命中 %d   /   失能 %d"%[r.get("hits",0),r.get("stops",0)]
        _txt(Vector2(a,z+39),note,15,DIM)
        _txt(Vector2(b,z+39),"%d DP"%r.cost,19,MUTE if dead else FG,2,true)
    var base:=left.end.y-104
    _rule(Vector2(x,base),end-x)
    if finished:
        _txt(Vector2(x,base+39),"分队战损",18)
        _txt(Vector2(end,base+39),"%d  /  %d"%[loss,_slots.size()],19,RED if loss else DIM,2,true)
        _txt(Vector2(x,base+75),"失能机体本场不可再次部署。",15,DIM)
    else:
        _txt(Vector2(x,base+38),"分队指令",17,GOLD)
        _txt(Vector2(x,base+70),"可同时派出多台机体，换乘后由 AI 接手。",15,DIM)

func _draw_orders():
    var x:=right.position.x+18
    var y:=right.position.y
    var end:=right.end.x-18
    var width:=end-x
    var finished:bool=op.result!=""
    if op.mission:
        var task=op.mission
        _txt(Vector2(x,y+36),task.title,21)
        _txt(Vector2(end,y+36),task.status(),16,GOLD,2)
        _bar(Vector2(x,y+54),width,6,task.progress,GOLD)
        var lines:Array=task.instructions()
        for i in lines.size():_txt(Vector2(x,y+93+i*29),lines[i],15,FG if i==0 else DIM)
    else:
        var hold:="中立"
        if op.holder>=0:hold="我方控制" if op.holder==0 else "敌方控制"
        elif absf(op.progress)>0.:hold="占领中"
        if op.contested:hold="争夺中"
        if op.majority>=0:hold="我方占优" if op.majority==0 else "敌方占优"
        if finished:hold="战斗结束"
        _txt(Vector2(x,y+36),"A    轧制大厅",21)
        _txt(Vector2(end,y+36),hold,16,GOLD,2)
        _bar(Vector2(x,y+54),width*.5,6,-op.progress,RED,true)
        _bar(Vector2(x+width*.5,y+54),width*.5,6,op.progress,BLUE)
        _line(Vector2(x+width*.5,y+50),Vector2(x+width*.5,y+64),FG)
        _txt(Vector2(x,y+93),"独占 %d 秒夺取据点，留守每秒获得 1 分。"%op.rules.capture_time,15,DIM)
        _txt(Vector2(x,y+122),"争夺时多数方半速占领和得分，同数暂停。" if op.rules.majority_capture else "交火双方同在圈内时暂停占领与得分。",15,DIM)
        _txt(Vector2(x,y+151),"先得 %d 分或耗尽对方兵力即胜。"%op.goal,16,FG)
    _rule(Vector2(x,y+173),width)
    var briefing:bool=not scene.started and not finished
    var headers:=["兵力","首批" if briefing else "在场","预备","失能","增援"]
    var places:=[0.,.31,.5,.69,.94]
    for i in headers.size():
        _txt(Vector2(x+width*places[i],y+207),headers[i],15,MUTE,0 if i==0 else 1)
    for i in 3:
        var owner:String=["player","ally","enemy"][i]
        var counts:={"active":0,"reserve":0,"disabled":0,"withdrawn":0,"unavailable":0}
        for unit in op.roster:
            if unit.owner!=owner:continue
            if briefing and i>0 and unit.eta==0:counts.active+=1
            else:counts[unit.status]+=1
        var line_y:=y+246+i*39
        var tint:Color=[UNIT_COLOR,BLUE,RED][i]
        draw_circle(Vector2(x+5,line_y-6),4,tint)
        _txt(Vector2(x+17,line_y),["分队","友军","敌军"][i],16,tint)
        var eta:float=op.next_support(owner)
        var cols:=[counts.active,counts.reserve,counts.disabled,"—" if i==0 or eta<0. else _time(eta)]
        for j in 4:_txt(Vector2(x+width*places[j+1],line_y),str(cols[j]),17,FG,1,true)
    _rule(Vector2(x,y+350),width)
    var detail:="分队单独调度，友军和敌军分批增援。" if briefing else "地图    /    箭头为在场机体，叉号为残骸。"
    if briefing and not campaign.is_empty():
        detail="附近兵力   友 %d / 敌 %d    ·    按难度分批投入"%[campaign.blue,campaign.red]
        if campaign.blue==0:detail="本区暂无友军，本次仅分队参战。"
    _txt(Vector2(x,y+380),detail,15,MUTE)
    var r=op.roster[selected]
    var box:=Rect2(x,right.end.y-218,width,116)
    draw_rect(box,INK)
    var p:=box.position+Vector2(14,30)
    if finished:
        _txt(p,op.result,21,GOLD)
        _txt(p+Vector2(0,34),op.reason,17)
        _txt(p+Vector2(0,66),"控制积分   %d  /  %d"%[op.points(0),op.points(1)],16,DIM)
        return
    _txt(p,r.name,19,FG)
    if r.status=="reserve":
        _txt(Vector2(end-14,p.y),WEST_EAST[lane],17,GOLD,2)
        _txt(p+Vector2(0,34),"点击地图南侧标记切换部署位置。",15,DIM)
        var balance:int=op.dp.player-r.cost
        _txt(p+Vector2(0,66),"出击后剩余   %d DP"%balance if balance>=0 else "还需补给   %d DP"%(-balance),16,FG if balance>=0 else RED)
    elif r.status=="unavailable":
        _txt(Vector2(end-14,p.y),"缺件",16,RED,2)
        _txt(p+Vector2(0,34),"回基地补齐装备后才能部署。",16,DIM)
    elif r.status=="active":
        _txt(Vector2(end-14,p.y),"已部署",16,UNIT_COLOR,2)
        _txt(p+Vector2(0,34),WEST_EAST[r.lane]+"出击",16,DIM)
        _txt(p+Vector2(0,66),("战斗已暂停。" if scene.paused else "调度期间由 AI 代驾。") if scene.current_id==selected else "接管在场机体不消耗部署点。",16)
    else:
        _txt(Vector2(end-14,p.y),"已失能",16,RED,2)
        _txt(p+Vector2(0,34),"选择其他机体或进入观战。",16,DIM)


func _draw_field():
    draw_rect(region,MAP_BG)
    for row in _sites:
        var extent:=Vector2(row[2],row[3])*ppm
        var center:=region.position+Vector2(row[0],row[1])*ppm
        var r:=Rect2(center-extent*.5,extent).intersection(region)
        if not r.has_area():continue
        var kind:String=row[7]
        if kind in ["floor","deck","north","south","edge"]:
            var pavement:=Color("37474c") if row[6]=="road" else Color("2f3f44")
            draw_rect(r,pavement)
            if row[6]=="track":
                for dx in [-2,2]:
                    var a:=Vector2(center.x+dx,r.position.y)
                    _line(a,Vector2(a.x,r.end.y),MUTE)
            continue
        if kind=="tank":
            var d:=minf(r.size.x,r.size.y)*.5
            draw_circle(center+Vector2(2,3),d,INK)
            draw_circle(center,d,Color("566569"))
            draw_circle(center,d,DIM,false,1.,true)
            draw_circle(center,d*.62,MUTE,false,1.,true)
        else:
            draw_rect(Rect2(r.position+Vector2(2,3),r.size),INK)
            draw_rect(r,Color("607175") if row[5]>3. else Color("4c5e63"))
            draw_rect(r,Color("92a5a6"),false)
            if r.size.x>20 and r.size.y>20:
                draw_rect(r.grow(-4),Color("435257"),false)
    var low:=Color(.65,.77,.78,.15)
    for i in 9:
        var x:=region.position.x+region.size.x*i/8.
        var y:=region.position.y+region.size.y*i/8.
        _line(Vector2(x,region.position.y),Vector2(x,region.end.y),low)
        _line(Vector2(region.position.x,y),Vector2(region.end.x,y),low)
        if i==8:continue
        _txt(Vector2(x+region.size.x/16,region.position.y-7),String.chr(65+i),14,MUTE,1,true)
        _txt(Vector2(region.position.x-13,y+region.size.y/16+5),str(i+1),14,MUTE,1,true)
    draw_rect(region,LINE,false)
    if op.mission and op.mission.truck_team>=0:
        var task=op.mission
        var tone:Color=TEAM[task.truck_team]
        var path:=PackedVector2Array()
        for pos in task.course:path.append(_project(pos))
        draw_polyline(path,INK,5.,true)
        draw_polyline(path,tone,2.,true)
        var stop:=path[-1]
        draw_circle(stop,6.,INK)
        draw_circle(stop,6.,tone,false,2.,true)
        _txt(stop+Vector2(12,-12),"接收点" if task.truck_team==0 else "驶离点",14,tone)
        var truck_point:Vector2=_project(scene.convoy.global_position) if scene.convoy else path[0]
        draw_rect(Rect2(truck_point-Vector2(8,11),Vector2(16,22)),INK)
        draw_rect(Rect2(truck_point-Vector2(5,8),Vector2(10,16)),tone)
        _txt(truck_point+Vector2(14,-12 if truck_point.y>region.end.y-46*ppm else 5),"运输车",15,tone)
    else:
        var point:=_project(scene.objective)
        var radius:float=scene.radius*ppm
        var tone:Color=GOLD if op.holder<0 or op.contested else TEAM[op.holder]
        draw_circle(point,radius,Color(tone,.09))
        draw_circle(point,radius,tone,false,1.5,true)
        for i in 4:
            var d:=Vector2.RIGHT.rotated(i*PI*.5)
            _line(point+d*(radius-5),point+d*(radius+5),tone,2)
        if absf(op.progress)>0.01:
            draw_arc(point,radius+5,-PI*.5,-PI*.5+TAU*absf(op.progress),64,BLUE if op.progress>0 else RED,3.,true)
        if op.mission and op.mission.kind=="recover":
            var p:=_project(op.mission.CASE_AT)
            draw_rect(Rect2(p-Vector2(7,4),Vector2(14,8)),INK)
            draw_rect(Rect2(p-Vector2(7,4),Vector2(14,8)),GOLD,false,2.)
            var tag:=p+Vector2(radius+10,0)
            _line(p+Vector2(7,0),tag-Vector2(4,0),GOLD)
            draw_rect(Rect2(tag-Vector2(2,11),Vector2(72,22)),INK)
            _txt(tag+Vector2(3,5),"封存构件",15,GOLD)
        var label:=point+Vector2(0,-radius-19)
        draw_circle(label,12,INK)
        draw_circle(label,12,tone,false,1.5,true)
        _txt(label+Vector2(0,6),"A",18,tone,1,true)
    _txt(Vector2(region.end.x-9,region.position.y+24),"N",16,FG,2,true)
    var origin:=Vector2(region.position.x+8,region.end.y+12)
    _line(origin,origin+Vector2(ppm*20,0),MUTE,2)
    _txt(origin+Vector2(ppm*20+8,5),"20 m",13,MUTE,0,true)
    if op.result=="":
        for i in 2:
            var rect:Rect2=spawns[i].get_rect()
            var active:bool=lane==i and op.roster[selected].status=="reserve"
            var hover:=spawns[i].is_hovered()
            var col:=GOLD if active else FG if hover else BLUE
            var tip:=_project(scene.spawns[i])
            var marker:=rect.get_center()
            var bounds:=Rect2(marker-Vector2(53,14),Vector2(106,28))
            _line(tip+Vector2(0,3),Vector2(marker.x,bounds.position.y),col,1.6)
            draw_rect(bounds,Color("43382a") if active else INK)
            draw_rect(bounds,col,false,2 if active else 1)
            _txt(marker+Vector2(0,6),WEST_EAST[i],16,col,1)
            _line(tip+Vector2(-8,4),tip+Vector2(0,-4),col,3)
            _line(tip+Vector2(0,-4),tip+Vector2(8,4),col,3)
    for contact in scene.contacts():
        var p:=_project(contact.position)
        if contact.disabled:
            _line(p-Vector2(4,4),p+Vector2(4,4),MUTE,2)
            _line(p-Vector2(4,-4),p+Vector2(4,-4),MUTE,2)
            continue
        var fill:Color=UNIT_COLOR if cards.has(contact.id) else TEAM[contact.team]
        var direct:=Vector2.RIGHT.rotated(contact.heading)
        var side:=direct.orthogonal()
        if contact.id==selected:draw_circle(p,13,GOLD,false,1.5,true)
        var arrow:=PackedVector2Array([p+direct*11,p-direct*7+side*7,p-direct*4,p-direct*7-side*7])
        draw_colored_polygon(arrow,fill)
        arrow.append(arrow[0])
        draw_polyline(arrow,INK,1.5,true)

