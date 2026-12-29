extends Control
## A reader for one already-committed sortie. This node has no settlement or save path.
const Metal=preload("../bay/console/metal.gd")
const KeyFace=preload("../bay/console/instruments/key_face.gd")
const LEDGER=preload("../career/ledger.gd")
const Supply=preload("../career/supply.gd")
const Housing=preload("../battle/plotting/housing.gdshader")
const PAPER=preload("kit/paper-0/paper_0.png")
const PRINTER=preload("kit/printer-0/printer_0.png")
const MAT=preload("kit/mat.png")
const SIDE={"player":"本队","ally":"友军","enemy":"敌军"}
const IV=Color("eee9d1")
const FAINT=Color("c6c7af")
const AMBER=Color("ffd184")
const READY=Color("bff69b")
const SHADE=Color("141913")
const FOLD=preload("kit/audio/leaf.wav")
const CHASSIS=[Rect2(10,10,944,880),Rect2(962,10,628,407),Rect2(962,425,628,208),Rect2(962,641,628,249)]
var battle
var page:=0
var data:Dictionary={}
var muted:=false
var stamped:=false
var printed:=[false,false,false]
var annex:=0
const PER_PAGE:=7
var buttons:Dictionary={}
var caps:Dictionary={}
var drive=preload("paper_drive.gd").new()
var flap=preload("kit/counter-2/counter.tscn").instantiate()
var tube=preload("../bay/console/instruments/library/zs6/display.tscn").instantiate()
var readout=preload("post_signal.gd").new()
var docket=preload("docket.gd").new()
var chute:=Control.new()
var page_stack:=Control.new()
var lamp=preload("../bay/console/instruments/library/controls/l1-0/module.tscn").instantiate()
var leaf:=AudioStreamPlayer.new()
var face=SystemFont.new()
var digits=SystemFont.new()
var skipped:=false
var action:Tween

func _snapshot(receipt:Dictionary)->Dictionary:
    var d:=receipt.duplicate(true)
    var total:=roundi(d.elapsed)
    d.duration="%02d:%02d"%[floori(total/60.),total%60]
    d.deployed=d.get("deployed",{"player":-1,"ally":-1,"enemy":-1})
    d.tagged={"player":0,"ally":0,"enemy":0}
    d.total_lost=d.losses.player+d.losses.ally+d.losses.enemy
    d.location=d.get("campaign",{}).get("name","轧钢区")
    d.operation="BH-%03d"%battle.ledger.sorties
    d.affiliation=["南方","北方"][clampi(int(d.campaign.side),0,1)] if d.get("campaign",{}).has("side") else "北河"
    d.sites=[]
    var markers:Dictionary={}
    var accepted:=[]
    for mark in d.marks:
        if markers.has(mark.uid) or (d.result!="胜利" and not mark.secured):continue
        markers[mark.uid]=true
        d.tagged[mark.owner]+=1
        accepted.append(mark)
    d.marks=accepted
    d.leaves=maxi(1,ceili(float(accepted.size())/PER_PAGE))
    var names:=PackedStringArray()
    for unit in battle.ledger.fleet:
        var status:String=d.get("unit_status",{}).get(str(unit.id),"")
        if not status.is_empty():names.append("%02d %s"%[unit.id+1,"失能" if "失能" in status else "归队"])
    d.roster_note="  /  ".join(names) if not names.is_empty() else "无单机记录"
    for wreck in d.get("wreck_sites",[]):
        d.sites.append({"at":Vector2(wreck.x,wreck.z),"done":markers.has(int(wreck.uid))})
    d.opening=d.balance-d.net
    d.gross_repair=d.losses.player*LEDGER.DISABLED_COST+d.damage*LEDGER.DAMAGE_COST
    d.discount=d.gross_repair-d.repair
    d.paid_repair=d.base+d.bonus+d.salvage-d.net
    d.guns=0
    d.stock_after=0
    d.weapon_label=""
    for id in d.items:
        d.guns+=d.items[id]
        d.stock_after+=int(d.get("stock_at_signing",{}).get(id,0))
        var item=Supply.find(id)
        d.weapon_label=item.display_name if item else id
    d.stock_before=d.stock_after-d.guns
    if d.items.size()>1:d.weapon_label="机炮合计"
    return d

func setup(b,receipt:Dictionary):
    battle=b
    data=_snapshot(receipt)
    muted=b.muted
    texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    mouse_filter=MOUSE_FILTER_STOP
    position=((get_viewport_rect().size-Vector2(1600,900))*.5).round()
    size=Vector2(1600,900)
    get_viewport().size_changed.connect(_center)
    face.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC"])
    face.font_weight=620
    digits.font_names=PackedStringArray(["Bahnschrift","Consolas"])
    digits.font_weight=635
    digits.fallbacks=[face]
    _housing()
    chute.clip_contents=true
    _put(chute,Rect2(83,105,798,777))
    _put(page_stack,Rect2(21,0,756,752),chute)
    page_stack.draw.connect(_stock)
    docket.host=self
    _put(docket,Rect2(0,0,756,752),page_stack)
    var printer:=TextureRect.new()
    printer.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
    printer.texture=PRINTER
    _put(printer,Rect2(32,16,900,135))
    tube.raster=Vector2i(544,302)
    tube.look=b.get_window().get_meta("console_look",1 if "--zs6-b" in OS.get_cmdline_user_args() else 2)
    tube.brightness=b.get_window().get_meta("console_brightness",.94)
    _put(tube,Rect2(1005,84,542,301))
    readout.host=self
    tube.set_content(readout)
    tube.set_static_image(true)
    _put(flap,Rect2(998,488,279,83))
    lamp.sound_enabled=false
    lamp.interactive=false
    lamp.custom_minimum_size=Vector2.ZERO
    _put(lamp,Rect2(1511,22,42,42))
    add_child(leaf)
    leaf.stream=FOLD
    leaf.volume_db=-5.
    add_child(drive)
    drive.configure(b.bank,flap)
    drive.travel.connect(_feed)
    drive.stamped.connect(_seal)
    drive.finished.connect(_done)
    # The same three positions always mean back, printer and continue.
    var back:=Rect2(984,779,174,82)
    var forward:=Rect2(1348,779,219,82)
    _key("review","b1-1",back,review)
    _key("prev","b1-1",back,show_page.bind(0))
    _key("print","b1-1",Rect2(1164,779,174,82),print_key)
    _key("next","b2-3",forward,advance)
    _key("again","b3-4",forward,advance)
    _key("more","b1-1",back,next_leaf)

func advance():
    if page==2:show_page(0)
    elif page==0:show_page(1)
    else:battle.open_hangar()

func _center():
    position=((get_viewport_rect().size-size)*.5).round()
    queue_redraw()

func _put(obj:Control,rect:Rect2,parent:Control=self):
    obj.mouse_filter=MOUSE_FILTER_IGNORE
    parent.add_child(obj)
    obj.position=rect.position
    obj.size=rect.size

func _housing():
    var backing:=ColorRect.new()
    backing.color=Color("101310")
    backing.show_behind_parent=true
    _put(backing,Rect2(-5000,-5000,11600,10900))
    for i in CHASSIS.size():
        var rect:Rect2=CHASSIS[i]
        var part=ColorRect.new()
        part.material=ShaderMaterial.new()
        part.material.shader=Housing
        part.material.set_shader_parameter("extent",rect.size)
        part.material.set_shader_parameter("side",[.45,.94,.75,.88][i])
        part.material.set_shader_parameter("shift",Vector2(374*i,203*i))
        part.show_behind_parent=true
        _put(part,rect)

func _stock():
    for i in [3,7,11,14]:
        page_stack.draw_texture_rect(PAPER,Rect2(Vector2(i*.5,i*.6),page_stack.size),false,Color(0,0,0,.15))
    page_stack.draw_texture_rect(PAPER,Rect2(Vector2.ZERO,page_stack.size),false)

func _key(id:String,style:String,r:Rect2,fn:Callable):
    var button:=Button.new()
    button.focus_mode=FOCUS_NONE
    button.mouse_default_cursor_shape=CURSOR_POINTING_HAND
    button.name=id
    button.pressed.connect(fn)
    add_child(button)
    button.position=r.position
    button.size=r.size
    var cap=KeyFace.new()
    button.add_child(cap)
    cap.attach(button,style,"","")
    buttons[id]=button
    caps[id]=cap

func set_mute(state:bool):
    muted=state
    if muted:leaf.stop()
    _sync()

func _sync():
    buttons.review.visible=page==0
    buttons.prev.visible=page==1
    buttons.next.visible=page!=1
    buttons.more.visible=page==2 and data.leaves>1
    caps.more.sync("下页联单","",false,not muted)
    buttons.again.visible=page==1
    caps.prev.sync("回看战报","",false,not muted)
    caps.next.sync("返回战报" if page==2 else "查看结算","",false,not muted)
    caps.review.sync("回看联单","",false,not muted)
    caps.print.sync("快速出纸" if drive.running else "重新打印","",false,not muted)
    caps.again.sync("进入机库","",false,not muted)
    buttons.review.tooltip_text="查看已签收的回收联单  ·  M"
    buttons.more.tooltip_text="查看下一页，末页后返回首页   →"
    buttons.prev.tooltip_text="返回战后报告  ·  1 / Esc\n查看回收联单  ·  M"
    buttons.print.tooltip_text="完成本页打印  ·  空格" if drive.running else "重新打印本页，不重复入账  ·  P"
    buttons.next.tooltip_text="返回战报" if page==2 else "查看结算凭证  ·  Enter / 2"
    buttons.again.tooltip_text="进入分队机库  ·  Enter"
    lamp.set_value(2. if drive.running else 1.)
    queue_redraw()

func _feed(ratio:float):
    page_stack.position.y=roundf(14.-752.*(1.-ratio))

func _seal():
    stamped=true
    printed[page]=true
    if not skipped:
        docket.kick=1.
        if action:action.kill()
        action=create_tween()
        action.tween_method(_pressure,1.,0.,.15)
    docket.queue_redraw()

func _pressure(amount:float):
    docket.kick=amount
    docket.queue_redraw()

func _done():
    _sync()

func skip():
    skipped=true
    drive.finish_now()
    skipped=false
    if action:action.kill()
    _pressure(0.)

func show_page(index:int,reprint:=false):
    if index<0 or index>2:return
    if is_visible_in_tree() and page==index and not reprint and (drive.running or stamped):
        if drive.running:skip()
        return
    skip()
    leaf.stop()
    show()
    page=index
    battle.page=["report","settlement","receipt"][page]
    stamped=printed[page] and not reprint
    # The report counts combat time. Only the voucher rolls the opening balance
    # to the original receipt amount, including when revisited after a purchase.
    var count:int=roundi(data.elapsed) if page!=1 else (data.balance if stamped else data.opening)
    flap.set_number(count,false)
    tube.set_diagram(readout.crt_diagram())
    readout.queue_redraw()
    tube.set_power(true)
    docket.queue_redraw()
    if stamped:
        _feed(1.)
        if not muted:leaf.play()
    else:
        drive.begin(data.balance,page==1)
    _sync()

func print_key():
    if drive.running:skip()
    else:show_page(page,true)

func review():
    if page==2:show_page(0)
    else:
        annex=0
        show_page(2)

func next_leaf():
    annex=wrapi(annex+1,0,data.leaves)
    show_page(2,true)

func handle_key(code:int):
    match code:
        KEY_1:show_page(0)
        KEY_2:show_page(1)
        KEY_SPACE:skip()
        KEY_P:print_key()
        KEY_M:review()
        KEY_ESCAPE,KEY_LEFT:
            if page!=0:show_page(0)
            else:battle.open_hangar()
        KEY_ENTER,KEY_KP_ENTER:advance()
        KEY_RIGHT:
            if page==2:next_leaf()
            elif page==0:show_page(1)
            else:skip()

func _text(x:float,y:float,text:String,px:=18,color:=IV,align:=0,latin:=false):
    var f:Font=digits if latin else face
    if align:x-=f.get_string_size(preload("res://content/words.gd").display(text),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*.5*align
    var base:=Vector2(x,y).round()
    draw_string(f,base+Vector2(1,1),preload("res://content/words.gd").display(text),HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color("161912"))
    draw_string(f,base,preload("res://content/words.gd").display(text),HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _draw():
    if data.is_empty():return
    for r in CHASSIS:
        for i in 4:
            var p:Vector2=r.position+Vector2(13 if i%2==0 else r.size.x-13,13 if i<2 else r.size.y-13)
            Metal.bolt(self,p,[.75,-1.18,1.05,-.42][i])
    draw_style_box(Metal.box(Color("161a12"),Color("918a72"),6,2,5),Rect2(26,25,912,849))
    draw_texture_rect(MAT,Rect2(34,34,896,831),false)
    draw_rect(Rect2(40,39,884,820),Color("707666"),false)
    for i in range(110):
        var y:=157+i*6.2
        var length:=17 if i%8==0 else 8
        for x in [53,911]:
            draw_line(Vector2(x,y),Vector2(x+(length if x<400 else -length),y),Color("c0b999"))
        if i%8==0:
            var n:="%02d"%int(i/8.)
            _text(75,y+4,n,12,FAINT,0,true)
            _text(890,y+4,n,12,FAINT,2,true)
    _text(996,51,"第 07 机动分队",24)
    _text(1194,50,["/    战后报告","/    结算凭证","/    回收联单"][page],19,FAINT)
    _text(1506,49,"打印中" if drive.running else "已核验" if page==0 else "已入账",18,AMBER if drive.running else READY,2)
    draw_style_box(Metal.box(Color("080a08"),Color("88866f"),19,2,6),Rect2(989,68,574,333))
    draw_style_box(Metal.box(Color("121c15"),Color("050604"),16,5,2),Rect2(998,77,556,315))
    var report:=page!=1
    _text(1004,469,"交战用时" if report else ("签收余额" if stamped else "余额复核中"),21)
    _text(1270,468,"秒" if report else "IP",18,FAINT,2)
    _text(1324,469,"据点积分" if report else "本场净收入",21)
    _text(1550,468,"我 / 敌" if report else "IP",18,FAINT,2)
    draw_style_box(Metal.box(SHADE,Color("82816b"),4,2,3),Rect2(1315,490,238,78))
    var summary:String="%02d  /  %02d"%data.score if report else docket.signed(data.net)
    _text(1434,544,summary,43,AMBER,1,true)
    for i in [582,704]:
        draw_line(Vector2(995,i),Vector2(1557,i),Color("1d211b"))
        draw_line(Vector2(995,i+1),Vector2(1557,i+1),Color("81826e"))
    if report:
        _text(1005,613,"敌机失能  %d 台"%data.losses.enemy,19)
        _text(1275,613,"残骸留置  %d 处"%maxi(0,data.total_lost-data.marks.size()),19,IV,1)
        _text(1546,613,"机炮入库  %d 门"%data.guns,19,IV,2)
    else:
        _text(1005,613,"战斗  "+docket.signed(data.base+data.bonus),19)
        _text(1275,613,"回收  "+docket.signed(data.salvage),19,IV,1)
        _text(1546,613,"实付维修  "+docket.signed(-data.paid_repair),19,IV,2)
    _text(998,684,data.operation+"    /    "+("HS-17" if page==2 else "%02d  OF  02"%(page+1)),19,FAINT,0,true)
    _text(1551,684,"当前余额    %d IP"%battle.ledger.ip,16,FAINT,2)
    if report:
        _text(998,749,"本队战况",19,FAINT)
        _text(1551,749,data.roster_note,20,IV,2)
    else:
        _text(998,749,"失能 %d 台    受损 %d 处"%[data.losses.player,data.damage],19,FAINT)
        var detail:="原额 %d  −  抵扣 %d  =  %d IP"%[data.gross_repair,data.discount,data.repair]
        if data.paid_repair<data.repair:detail="应付 %d   实扣上限 %d IP"%[data.repair,data.paid_repair]
        _text(1551,749,detail,20,AMBER,2)
