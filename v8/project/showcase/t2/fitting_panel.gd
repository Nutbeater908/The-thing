extends ColorRect
## The controls live on the same stand as the real rig. Every value in the
## green readout comes from the resolved build that will enter combat.
const Fit=preload("fitting.gd")
const Cap=preload("../bay/console/instruments/key_face.gd")
const INK=Color("e6ddc0")
const GOLD=Color("f7bc70")
const MINT=Color("98e9af")
const SOFT=Color("b4b6aa")
var bench
var caps:Dictionary={}
var status:Label
var sub:Label
var meter:Label
var current:String="skin"
var data
var build

func cell(text:String,x:int,y:int,w:int,pts:int,c:Color)->Label:
    return bench.line_label(self,text,Vector2(x,y),w,pts,c)

func key(code:String,text:String,x:int,y:int,w:int,h:int,fn:Callable):
    var btn:=Button.new()
    btn.position=Vector2(x,y)
    btn.size=Vector2(w,h)
    btn.focus_mode=Control.FOCUS_NONE
    btn.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
    add_child(btn)
    var face=Cap.new()
    btn.add_child(face)
    face.attach(btn,"b2-3" if code in Fit.NAMES else "b1-1",text,"")
    caps[code]=face
    btn.pressed.connect(fn)

func setup(owner_node):
    bench=owner_node
    size=Vector2(292,660)
    var plate:=ShaderMaterial.new()
    plate.shader=preload("res://review/panel.gdshader")
    plate.set_shader_parameter("extent",size)
    plate.set_shader_parameter("side",.46)
    plate.set_shader_parameter("shift",Vector2(121,64))
    material=plate
    cell("总成与防护",23,19,144,19,INK)
    key("factory","恢复原配",164,11,112,37,bench.factory)
    var i:=0
    for id in Fit.NAMES:
        var y:=58+i*41+(18 if i>=3 else 0)
        cell(Fit.NAMES[id],24,y+7,92,16,SOFT)
        key(id,"",109,y,164,39,bench.cycle_fit.bind(id,1))
        var btn:Button=caps[id].host
        btn.mouse_entered.connect(focus_slot.bind(id))
        btn.gui_input.connect(reverse_click.bind(id))
        i+=1
    var rule:=ColorRect.new()
    rule.position=Vector2(23,189)
    rule.size=Vector2(247,1)
    rule.color=Color("817e68")
    add_child(rule)
    status=cell("",23,452,255,15,GOLD)
    sub=cell("",23,477,260,14,INK)
    var screen:=ColorRect.new()
    screen.color=Color("101c17")
    screen.position=Vector2(18,509)
    screen.size=Vector2(256,104)
    add_child(screen)
    meter=cell("",29,517,242,15,MINT)
    meter.add_theme_constant_override("line_spacing",2)
    meter.size.y=90
    cell("左键换装    /    右键回选",27,622,246,14,SOFT)

func reverse_click(event:InputEvent,id:String):
    if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
        if not caps[id].host.disabled:
            bench.cycle_fit(id,-1)
            accept_event()

func focus_slot(id:String):
    current=id
    if not build:return
    var item=Fit.pick(data,id)
    if id in Fit.TRACKS:
        var side:=id.right(1)
        status.text=Fit.LEG_NAMES[item]+"    /    "+Fit.NAMES[id]
        sub.text="髋座 %d mm   ·   腿甲 %d mm   ·   耐久 %d"%[build.leg_protection["hip_"+side],build.leg_protection["leg_"+side],build.modules[side].points]
    elif id=="skin":
        status.text=item.short_name+"    /    正面  ·  侧面  ·  后部"
        sub.text="%d    /    %d    /    %d   mm"%[item.front,item.side,item.rear]
    elif not build.modules.has(id):
        status.text="舱内供弹机已卸下"
        sub.text="独立武器舱和导弹使用各自的弹药。"
    else:
        status.text=item.display_name+"    /    耐久 %d"%item.points
        if id=="BAT":sub.text="主电中断后可维持 %.1f 秒"%item.emergency_seconds
        elif id=="RAD":sub.text="击毁后保留  %d%%  行驶速度"%roundi(item.damaged_speed_ratio*100.)
        elif id=="FEED":sub.text="供弹中断后仍可打出膛内弹。"
        elif id=="BUS":sub.text="失效时全车断电，包括应急电池。"
        elif id=="GEN":sub.text="发电停止后切换为电池供电。"
        else:sub.text="主机停转后切换为应急动力。"

func refresh(selection:Dictionary,resolved):
    data=selection
    build=resolved
    var changed:=false
    for id in Fit.NAMES:
        var item=Fit.pick(data,id)
        var label:String=Fit.LEG_NAMES[item] if id in Fit.TRACKS else item.short_name
        var stock:bool=Fit.part_id(item)==Fit.native(data,id)
        var active:bool=not id in Fit.KITS or build.modules.has(id)
        caps[id].host.disabled=not active
        caps[id].host.tooltip_text="" if not active else ("T2 牺牲换向速度，提高髋部与腿部防护。" if item==Fit.T2 else "M1 换向灵活，髋部防护较弱。") if id in Fit.TRACKS else item.description
        caps[id].sync(label if active else "不需要","",not stock and active,true)
        if not stock:changed=true
    caps.factory.host.disabled=not changed
    caps.factory.sync("恢复原配","",false,true)
    var cfg=build.leg.mobility
    meter.text="前  %.1f    退  %.1f    横  %.1f  m/s\n加速  %.1f m/s²    转向  %d°/s\n应急  %.1f s    散热失效  %d%%\n前  %d   侧  %d   后  %d  mm"%[cfg.forward,cfg.reverse,cfg.strafe,cfg.acceleration,roundi(cfg.yaw_speed_deg),build.modules.BAT.emergency_seconds,roundi(build.modules.RAD.damaged_speed_ratio*100.),build.armor.front,build.armor.side,build.armor.rear]
    focus_slot(current)
