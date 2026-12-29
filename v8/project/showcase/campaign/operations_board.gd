extends Control
## HUD is drawn in logical pixels. The map owns its own native 3D viewport.
const BG=Color("121915")
const EDGE=Color("667063")
const MUTED=Color("c2cab6")
const Face=preload("../bay/console/instruments/key_face.gd")
const Housing=preload("../battle/plotting/housing.gdshader")
const KEYS={"base":"b1-1","fit":"b2-3","shop":"b1-1","move":"b1-1","stop":"a1-1","fight":"b3-4",
    "trial":"a1-1","home":"a1-1","locate":"a1-1","dossier":"b2-3","relief":"a1-1","marks":"a1-1"}
var panels:Array[ColorRect]=[]
var caps:Dictionary={}
const WHITE=Color("f0f0e7")
const GOLD=Color("ffc675")
const BLUE=Color("73d9fb")
const RED=Color("ff8d72")
const TEAM=[BLUE,RED]
const NAMES=["南方","北方"]
const CATEGORY={"hq":"司令部","fort":"要塞","bridge":"桥梁","depot":"仓库","factory":"工厂","rail":"铁路站","town":"城镇"}
const LABELS={"base":"机库","fit":"装配","shop":"采购","relief":"态势图","marks":"收起标绘","trial":"战局测试   F9","pause":"暂停","1":"1×","4":"4×","12":"12×",
    "locate":"定位前线   C","home":"全图   Home","move":"分队前往","stop":"停止行军","fight":"参战部署   F6",
    "undo":"撤销推演","keep":"保留局势","reset":"重置战区","warp":"转移本队",
    "10":"+10 分钟","60":"+1 小时","360":"+6 小时",
    "supply_blue":"南方增援","supply_red":"北方增援","claim_blue":"南方占领","claim_red":"北方占领",
    "win_blue":"判南方胜","win_red":"判北方胜"}
const HELP={"base":"进入分队机库，战区时间暂停    F3","fit":"打开整备间，使用当前生涯的实装和库存","shop":"打开军需采购，采购件进入分队仓库",
    "relief":"在三维沙盘与控制区态势图间切换    V","marks":"暂时隐藏战线与标记，按 Tab 或点击地图恢复","trial":"创建可撤销的推演快照，无需逐场驾驶",
    "pause":"空格暂停或继续","move":"右键地图也可直接行军，接敌时自动暂停",
    "locate":"依次查看正在交战的敌军，没有交战时查看其他敌军",
    "fight":"使用机库编成参加本队附近的战斗，先靠近敌军至 1.95 公里内",
    "warp":"把本队转移到选中位置，保留局势后可亲自参战",
    "undo":"丢弃本次推演的全部变化，恢复打开面板时的快照",
    "keep":"将当前局势写入战役并退出测试，机库库存不变",
    "reset":"仅重置推演中的战区，机库和战报保持不变",
    "win_blue":"裁定选中位置周围 3 公里的战果，北方撤退",
    "win_red":"裁定选中位置周围 3 公里的战果，南方撤退"}
var host
var font:=SystemFont.new()
var digits:=SystemFont.new()
var buttons:Dictionary={}
var styles:Dictionary={}
var right:Rect2
var pad:=18.
var width:=0.
var bottom:=0.
var map_end:=0.
var trial:=false

func _box(fill:Color,line:Color)->StyleBoxFlat:
    var box:=StyleBoxFlat.new()
    box.bg_color=fill
    box.border_color=line
    box.set_border_width_all(1)
    box.set_corner_radius_all(2)
    return box

func setup(owner_node):
    host=owner_node
    mouse_filter=MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    font.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC"])
    font.font_weight=620
    digits.font_names=PackedStringArray(["Bahnschrift","Consolas"])
    digits.font_weight=600
    for i in 3:
        var plate:=ColorRect.new()
        plate.show_behind_parent=true
        plate.mouse_filter=MOUSE_FILTER_IGNORE
        plate.material=ShaderMaterial.new()
        plate.material.shader=Housing
        plate.material.set_shader_parameter("side",.33 if i==1 else .56)
        plate.material.set_shader_parameter("shift",Vector2(153,72)*i)
        add_child(plate)
        panels.append(plate)
    styles={"plain":_box(Color("252f28"),Color("6d7869")),"gold":_box(Color("393125"),Color("c0965e")),
        "active":_box(GOLD,GOLD),"hover":_box(Color("454f41"),Color("a8b29a")),"down":_box(Color("283b34"),GOLD),
        "disabled":_box(Color("10191d"),Color("263439"))}
    var labels:=LABELS.duplicate()
    labels.merge(host.desk.LABELS)
    labels.merge(host.book.LABELS)
    for key in labels:
        var b:=Button.new()
        b.name="Action_"+key
        b.text=labels[key]
        b.tooltip_text=HELP.get(key,"")
        b.focus_mode=FOCUS_NONE
        b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
        b.add_theme_font_override("font",font)
        b.add_theme_font_size_override("font_size",16 if key!="fight" else 18)
        b.add_theme_stylebox_override("hover",styles.hover)
        b.add_theme_stylebox_override("pressed",styles.down)
        b.add_theme_stylebox_override("disabled",styles.disabled)
        b.add_theme_color_override("font_hover_color",WHITE)
        b.add_theme_color_override("font_pressed_color",GOLD)
        b.add_theme_color_override("font_disabled_color",Color("708085"))
        b.pressed.connect(host.action.bind(key))
        add_child(b)
        buttons[key]=b
        if key in KEYS:
            var cap:=Face.new()
            b.add_child(cap)
            cap.attach(b,KEYS[key],labels[key].split("  ")[0],"")
            caps[key]=cap
            if not b.tooltip_text:b.tooltip_text=labels[key]
    resized.connect(_layout)
    _layout()

func _style(key:String,kind:="plain",color:=WHITE):
    buttons[key].add_theme_stylebox_override("normal",styles[kind])
    buttons[key].add_theme_color_override("font_color",color)

func _put(key:String,x:float,y:float,w:float,h:float):
    var b:Button=buttons[key]
    b.position=Vector2(x,y).round()
    b.size=Vector2(w,h).round()
    b.show()
    var color=RED if key.ends_with("_red") else BLUE if key.ends_with("_blue") else WHITE
    if key in ["trial","fight","keep"]:_style(key,"gold",GOLD)
    else:_style(key,"plain",color)

func _pair(a:String,b:String,y:float,h:=41.):
    var w:=(width-10.)*.5
    _put(a,right.position.x+pad,y,w,h)
    _put(b,right.position.x+pad+w+10.,y,w,h)

func _layout():
    if not host or buttons.is_empty():return
    trial=not host.draft.is_empty()
    for b in buttons.values():b.hide()
    var panelw:=clampf(size.x*.244,354.,404.)
    right=Rect2(size.x-panelw-20,88,panelw,size.y-164)
    width=panelw-2.*pad
    bottom=right.end.y
    map_end=right.position.x-16.
    var plates:=[Rect2(0,0,size.x,77),right,Rect2(0,size.y-68,size.x,68)]
    for i in 3:
        panels[i].position=plates[i].position
        panels[i].size=plates[i].size
        panels[i].material.set_shader_parameter("extent",panels[i].size)
    host.atlas.position=Vector2(20.,88.)
    host.atlas.size=Vector2(map_end-20.,right.size.y)
    var x:=right.position.x+pad
    var y:=right.position.y
    for i in 3:_put(["base","fit","shop"][i],size.x-314.+i*100.,15,94,48)
    _put("pause",size.x-605,17,78,44)
    for i in 3:_put(["1","4","12"][i],size.x-519+i*63.,17,56,44)
    _put("home",20,size.y-59,125,41)
    _put("locate",153,size.y-59,135,41)
    _put("dossier",296,size.y-59,145,41)
    _put("relief",right.position.x,size.y-59,111,41)
    _put("marks",right.position.x+119,size.y-59,108,41)
    _style("dossier","gold",GOLD)
    if host.book.opened:
        host.book.layout(self)
        if trial:_pair("undo","keep",bottom-66,48)
    elif host.desk.opened:
        host.desk.layout(self)
        if trial:_pair("undo","keep",bottom-66,48)
    elif trial:
        _put("orders",x,y+486,width,44)
        _style("orders","gold",GOLD)
        _pair("supply_blue","supply_red",y+155)
        _pair("claim_blue","claim_red",y+205)
        _pair("win_blue","win_red",y+255)
        _pair("warp","reset",y+305)
        for i in 3:_put(["10","60","360"][i],x+i*(width+12.)/3.,y+403,(width-24.)/3.,41)
        _pair("undo","keep",bottom-66,48)
    else:
        _pair("move","stop",y+202)
        _put("fight",x,y+295,width,48)
        _pair("jobs","trial",bottom-66,47)
        _style("jobs","gold",GOLD)
    sync()

func sync():
    if not host or buttons.is_empty():return
    if trial!= (not host.draft.is_empty()):
        _layout()
        return
    host.desk.sync(self)
    host.book.sync(self)
    for key in ["base","fit","shop"]:buttons[key].disabled=trial
    buttons.relief.text="态势图" if host.atlas.modeled else "三维沙盘"
    buttons.marks.text="收起标绘" if host.atlas._overlay.visible else "显示标绘"
    buttons.pause.text="继续" if host.speed==0 and not host.accelerated else "暂停"
    buttons.move.disabled=not host.picked or host.point.distance_to(host.world.player)<.12
    buttons.stop.disabled=host.world.route.is_empty()
    buttons.fight.disabled=host.nearby.is_empty() or not host._ready_to_fight()
    var can_claim:bool=host.site>=0 or host.world.nearest_site(host.point,3.)>=0
    buttons.claim_blue.disabled=not can_claim
    buttons.claim_red.disabled=not can_claim
    for key in ["pause","1","4","12"]:
        var active:bool=host.speed==int(key) and host.accelerated==0
        _style(key,"active" if active else "plain",BG if active else WHITE)
    if host.blocked:
        for key in buttons:buttons[key].disabled=key!="base"
    for key in caps:
        caps[key].sync(buttons[key].text.split("  ")[0],"",key=="dossier" and host.book.opened,true)
    queue_redraw()

func _txt(x:float,y:float,s:String,px:=16,c:=WHITE,align:=0,mono:=false,limit:=-1.):
    var f:Font=digits if mono else font
    if limit>0 and f.get_string_size(preload("res://content/words.gd").display(s),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>limit:
        while s.length()>1 and f.get_string_size(preload("res://content/words.gd").display(s+"…"),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>limit:s=s.left(-1)
        s+="…"
    if align:x-=f.get_string_size(preload("res://content/words.gd").display(s),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*(.5 if align==1 else 1.)
    draw_string(f,Vector2(roundf(x),roundf(y)),preload("res://content/words.gd").display(s),HORIZONTAL_ALIGNMENT_LEFT,-1,px,c)

func _line(x:float,y:float,w:float,color:=EDGE,h:=1.):
    draw_rect(Rect2(x,y,w,h),color)

func _stat(y:float,label:String,value:String,tint:=WHITE):
    _txt(right.position.x+pad,y,label,15,MUTED)
    _txt(right.end.x-pad,y,value,16,tint,2)

func _draw():
    if not host or buttons.is_empty():return
    var sim=host.sim
    var clock:int=sim.minute
    var stats:=[0,0]
    var vehicles:=[0,0]
    var alive:=[0,0]
    for site in sim.sites:stats[site.owner]+=1
    for u in sim.units:
        if u.hp>0:
            alive[u.team]+=1
            vehicles[u.team]+=u.hp
    _line(21,17,4,GOLD,43)
    _txt(40,29,"THE THING    /    OPERATIONS",13,MUTED,0,true)
    _txt(39,60,"北河工业区",25)
    _txt(237,57,NAMES[host.world.side],16,TEAM[host.world.side],2)
    _line(260,17,1,EDGE,43)
    _txt(283,30,"战区时间" if not trial else "临时推演",14,GOLD if trial else MUTED)
    _txt(282,59,"%02d:%02d"%[floori(clock/60.),clock%60],26,WHITE,0,true)
    var state:="暂停" if host.speed==0 else "%d×"%host.speed
    if host.accelerated>0:state="+%d 分"%host.accelerated
    _txt(391,56,state,16,GOLD,0)
    var mid:=476.
    var w:=minf(552.,size.x-1110.)
    var bar:float=w*stats[0]/maxi(1,stats[0]+stats[1])
    _line(mid,38,bar,BLUE,4)
    _line(mid+bar,38,w-bar,RED,4)
    _line(mid+bar-1,36,2,BG,8)
    for t in 2:
        var x:=mid+w*t
        _txt(x,29,"%s    %d 处"%( [NAMES[t],stats[t]] ),16,TEAM[t],t*2)
        _txt(x,62,"%d 支部队   /   %d 台"%[alive[t],vehicles[t]],14,MUTED,t*2)
    _txt(mid+w*.5,28,"据点控制",14,MUTED,1)
    draw_rect(Rect2(host.atlas.position,host.atlas.size),EDGE,false)
    if trial:draw_rect(right,GOLD,false)
    _line(right.position.x,right.position.y,4,GOLD if trial else BLUE,51)
    if host.book.opened:host.book.draw(self)
    elif host.desk.opened:host.desk.draw(self)
    else:_panel()
    var y:=size.y-37
    var c=host.world.chapter
    var help:String="第一章   /   "+c.TITLES[c.stage]+"      ·      右键行军    滚轮缩放    空格暂停"
    if host.atlas._overlay.visible and (c.active() or host.book.opened and c.stage in [1,2,3,4]):
        var p:Vector2=host.atlas.position+host.atlas.project(c.brief(host.world).pos)
        if Rect2(host.atlas.position,host.atlas.size).grow(-24.).has_point(p):
            for i in 4:
                draw_arc(p,21.,i*PI*.5+.15,i*PI*.5+1.42,14,Color("1a1712"),5,true)
                draw_arc(p,21.,i*PI*.5+.15,i*PI*.5+1.42,14,GOLD,2.5,true)
            if p.y>host.atlas.position.y+49:
                draw_rect(Rect2(p.x-21,p.y-47,42,21),GOLD)
                _txt(p.x,p.y-31,"主线",14,BG,1)
    if trial:help="选中部队后右键调动   /   选中据点或空地后使用测试面板"
    if not trial and host.world.dispatch.active_id>=0:
        var active:Dictionary=host.world.dispatch.find(host.world.dispatch.active_id)
        help="执行中    /    %s    ·    剩余 %d 分钟    /    J 查看"%[active.title,active.expires-sim.minute]
    if host.flash!="":help=host.flash
    if host.alert!="":help=host.alert
    _txt(461,y+5,help,16,RED if host.alert!="" else GOLD if host.flash!="" else MUTED,0,false,map_end-580)
    var status:="推演未保存" if trial else ("自动存档" if not host.dirty else "战局推演中")
    if host.alert!="":status="档案异常"
    _txt(map_end-5,y+5,status,15,GOLD if trial else MUTED,2)
    _txt(right.end.x,y+5,"%d IP"%host.ledger.ip,21,GOLD,2,true)

func _panel():
    var sim=host.sim
    var x:=right.position.x+pad
    var y:=right.position.y
    var end:=right.end.x-pad
    var title:="本队位置"
    var caption:="雇佣分队" if host.world.role=="merc" else "机动分队"
    var color:=GOLD
    var p:Vector2=host.point
    var range_text:="%.1f km"%p.distance_to(host.world.player)
    var status:="驻留" if host.world.route.is_empty() else "行军    %.1f km"%host.world.distance_left()
    var label:="分队状态"
    var info:="沿公路行军较快，过河需要桥梁"
    if host.unit>=0:
        var u:Dictionary=sim.units[host.unit]
        title=u.name+"  /  "+u.state
        caption=NAMES[u.team]+"部队"
        color=TEAM[u.team]
        label="现有兵力"
        status="%d 台    /    补给 %d%%"%[u.hp,roundi(u.supply)]
        info="正在交战    /    "+sim.units[u.foe].name if u.foe>=0 else "行动方向    /    "+sim.sites[host.world.nearest_site(u.goal)].name
    elif host.site>=0:
        var s:Dictionary=sim.sites[host.site]
        title=s.name
        caption=NAMES[s.owner]+"  /  "+CATEGORY[s.kind]
        color=TEAM[s.owner]
        label="补给线"
        status="连通" if s.linked else "中断"
        info="对方占领进度    %d%%"%roundi(s.progress*100.)
    elif host.picked:
        title="野外坐标"
        caption="地形"
        info="右键行军至目标位置"
    _txt(x,y+34,"战局测试" if trial else "战区情报",21)
    _txt(end,y+33,"临时推演" if trial else caption,15,GOLD if trial else color,2)
    _line(x,y+51,width)
    _txt(x,y+85,title,20,color,0,false,width-90)
    _txt(end,y+85,range_text,17,WHITE,2,true)
    if trial:
        _txt(x,y+116,"坐标    %05.2f   /   %05.2f km"%[p.x,p.y],15,MUTED)
        _line(x,y+136,width)
        _txt(x,y+386,"跳过时间",17,WHITE)
        _line(x,y+468,width)
        _txt(x,y+559,"测试操作不会发放工业点或装备。",15,GOLD)
        return
    _stat(y+121,label,status,color)
    _txt(x,y+151,info,15,MUTED,0,false,width)
    _txt(x,y+181,"位置     %.1f  /  %.1f km"%[p.x,p.y],15,MUTED)
    var contact:Dictionary=host.nearby
    var desc:="靠近敌军至 1.95 km 内可参战"
    if not contact.is_empty():desc="%s  ·  %s    /    友 %d   敌 %d"%[contact.name,contact.type,contact.blue,contact.red]
    if contact.has("mission"):desc=("主线就绪    /    " if contact.mission.has("story") else "委托就绪    /    ")+contact.mission.title
    if not host._ready_to_fight():desc="请先回基地补齐分队装备"
    _txt(x,y+279,desc,15,GOLD if not contact.is_empty() else MUTED,0,false,width)
    _line(x,y+366,width)
    _txt(x,y+398,"前线通报",18)
    _txt(end,y+398,"最新在前",14,MUTED,2)
    var n:=mini(sim.events.size(),floori((right.size.y-494.)/28.))
    for i in n:
        var text:String=sim.events[-1-i]
        _txt(x,y+432+i*28.,text,15,WHITE if i==0 else MUTED,0,false,width)
