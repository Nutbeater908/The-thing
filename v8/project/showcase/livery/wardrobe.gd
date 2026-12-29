extends CanvasLayer
## Local finish preferences are independent of the fleet ledger and work orders.
const Paint=preload("paint.gd")
const Cap=preload("../bay/console/instruments/key_face.gd")
const SAVE="user://v8_finishes.cfg"
const M1="generation-i"
const T2="foreman"
const KEYS=["all","cab","bed","L","R","gun_L","gun_R"]
const CAPTIONS=["整机","机舱","底架","左腿","右腿","左挂","右挂"]
const SWATCH=[["757762","555745","353732"],["d1b17a","ab874f","7d6344"],["c4bfb0","81898c","434a50"],["7d8652","4a563c","564735"]]
var model:=M1
var part:="all"
var refresh:Callable
var sheet:=ColorRect.new()
var dock:=Control.new()
var caps:Dictionary={}
var indicator:=Label.new()
var note:=Label.new()
var stock:=false
# Installed only by the arena workbench. Other hosts keep the live preferences.
var read_draft:=Callable()
var edit_draft:=Callable()

func preview()->Dictionary:
    return read_draft.call(model) if read_draft.is_valid() else read(get_window(),model)

static func read(win:Window,kind:String)->Dictionary:
    if win.has_meta("arena_garage"):
        var paints=win.get_meta("arena_finishes",{})
        if paints.has(kind):return paints[kind].duplicate()
    var tag:="finish_"+kind.replace("-","_")
    if not win.has_meta(tag):
        var args:=OS.get_cmdline_user_args()
        var config:Dictionary={"all":1 if kind==T2 and ("--t73" in args or win.has_meta("arena_garage")) else 0}
        var data:=ConfigFile.new()
        if not "--audit" in args and data.load(SAVE)==OK:
            var stored=data.get_value("livery",kind,{})
            if stored is Dictionary:
                for k in KEYS:
                    if stored.has(k) and stored[k] is int:config[k]=clampi(stored[k],0,3)
        win.set_meta(tag,config)
    return win.get_meta(tag).duplicate()

static func apply_kit(win:Window,nodes:Dictionary):
    var cfg:=read(win,M1)
    for slot in nodes:Paint.paint_part(nodes[slot],slot,cfg)

static func apply_pilot(pilot):
    var cfg:=read(pilot.get_window(),T2 if pilot.rig.has_method("t2_chassis") else M1)
    Paint.paint_walker(pilot.rig,cfg)
    for side in pilot.guns:Paint.paint_gun(pilot.guns[side].mount,cfg,side)

func setup(id:String,callback:Callable,standard:=false):
    layer=26
    stock=standard
    refresh=callback
    add_child(dock)
    dock.mouse_filter=Control.MOUSE_FILTER_IGNORE
    dock.add_child(sheet)
    sheet.size=Vector2(260,460)
    sheet.position.y=50
    var plate:=ShaderMaterial.new()
    plate.shader=preload("res://review/panel.gdshader")
    plate.set_shader_parameter("extent",sheet.size)
    plate.set_shader_parameter("side",.48)
    plate.set_shader_parameter("shift",Vector2(13,67))
    sheet.material=plate
    sheet.hide()
    button(dock,"menu","涂装",0,0,120,48,toggle,"b1-1")
    label(indicator,16,15,18,"f4d298")
    button(sheet,"all","整机",14,48,232,44,focus.bind("all"))
    for i in 6:
        var k=KEYS[i+1]
        button(sheet,k,CAPTIONS[i+1],14+(i%2)*117,93+floori(i/2.)*44,115,43,focus.bind(k))
    label(note,16,236,15,"c3c7af")
    for i in 4:
        var x:=14+(i%2)*117
        var y:=267+floori(i/2.)*63
        button(sheet,str(i),Paint.NAMES[i],x,y+9,115,46,choose.bind(i),"b1-1")
        for j in 3:
            var stripe:=ColorRect.new()
            stripe.mouse_filter=Control.MOUSE_FILTER_IGNORE
            stripe.position=Vector2(x+6+j*34,y)
            stripe.size=Vector2(35,7)
            stripe.color=Color(SWATCH[i][j])
            sheet.add_child(stripe)
    button(sheet,"revert","跟随整机",14,398,232,46,choose.bind(-1))
    get_viewport().size_changed.connect(place)
    place()
    select_model(id)

func place():
    var view:=get_viewport().get_visible_rect().size
    dock.scale=Vector2.ONE*minf(1.,minf(view.y/780.,view.x/1200.))
    dock.position=Vector2(318,90)*dock.scale if stock else Vector2(24,24)*dock.scale

func label(item:Label,x:int,y:int,points:int,colour:String):
    item.position=Vector2(x,y)
    item.mouse_filter=Control.MOUSE_FILTER_IGNORE
    item.add_theme_font_size_override("font_size",points)
    item.add_theme_color_override("font_color",Color(colour))
    sheet.add_child(item)

func button(parent:Node,id:String,caption:String,x:int,y:int,w:int,h:int,click:Callable,style:="b2-3"):
    var btn:=Button.new()
    btn.position=Vector2(x,y)
    btn.size=Vector2(w,h)
    btn.focus_mode=Control.FOCUS_NONE
    btn.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
    parent.add_child(btn)
    var cap:=Cap.new()
    btn.add_child(cap)
    cap.attach(btn,style,caption,"")
    caps[id]=cap
    btn.pressed.connect(click)

func select_model(id:String):
    model=id
    focus("all")

func toggle():
    sheet.visible=not sheet.visible
    if not stock:get_parent().place()
    focus(part)

func focus(k:String):
    part=k
    var cfg:=preview()
    var active:=Paint.scheme(cfg,part)
    var total:=cfg.size()-1
    indicator.text="涂装  /  "+CAPTIONS[KEYS.find(k)]+"   ·   "+Paint.NAMES[active]
    note.text=("选色覆盖全机   ·   单件 %d 处"%total) if k=="all" else ("单件指定" if cfg.has(k) else "跟随整机")+"    /    "+Paint.NAMES[cfg.all]
    caps.revert.host.disabled=k=="all" or not cfg.has(k)
    for id in caps:
        var cap=caps[id]
        var lit:bool=id==part or id==str(active) or (id=="menu" and sheet.visible)
        cap.sync(cap.caption,"",lit,true)

func choose(palette:int):
    var cfg:=preview()
    if part=="all":
        if palette<0:return
        cfg={"all":palette}
    elif palette<0:cfg.erase(part)
    else:cfg[part]=palette
    if edit_draft.is_valid():
        edit_draft.call(cfg)
        focus(part)
        return
    get_window().set_meta("finish_"+model.replace("-","_"),cfg)
    if "--audit" not in OS.get_cmdline_user_args():
        var data:=ConfigFile.new()
        data.load(SAVE)
        data.set_value("livery",model,cfg)
        if data.save(SAVE)!=OK:push_warning("无法保存涂装偏好")
    refresh.call()
    focus(part)

func intercept(event:InputEvent)->bool:
    if not visible:return false
    if event is InputEventKey and event.pressed and not event.echo:
        if event.keycode==KEY_G or (sheet.visible and event.keycode==KEY_ESCAPE):
            toggle()
            get_viewport().set_input_as_handled()
            return true
    if event is InputEventMouse:
        var point:=dock.get_local_mouse_position()
        return (caps.menu.host.visible and caps.menu.host.get_rect().has_point(point)) or (sheet.visible and sheet.get_rect().has_point(point))
    return false
