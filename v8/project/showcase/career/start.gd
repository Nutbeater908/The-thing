extends Control
## A live bay behind two field panels. Career slots and exercise fittings stay independent.
const Session=preload("session.gd")
const Ledger=preload("ledger.gd")
const World=preload("../campaign/world.gd")
const Metal=preload("../bay/console/metal.gd")
const KeyFace=preload("../bay/console/instruments/key_face.gd")
const GOLD=Metal.GOLD
const TEXT=Metal.TEXT
const DIM=Color("b7b8a7")
const PHOSPHOR=Color("a5eea4")
const FAINT=Color("82ad83")
const SIDES=[Color("b5ead4"),Color("ffd498")]
const Exercise=preload("../t2/trial.gd")
const KEYS={"resume":"继续生涯","new":"新建生涯","runs":"选择档案","arena":"战术竞技场","bay":"机体装配","mill":"自由靶场","editor":"内容编辑","quit":"退出游戏",
    "back":"返回","south":"南方","north":"北方","regular":"正规军指挥官","merc":"独立雇佣兵",
    "start":"建立分队并进入战区","load":"载入生涯","prev":"上一份","next":"下一份"}
var buttons:Dictionary={}
var font:=SystemFont.new()
var numeral:=SystemFont.new()
var bay=preload("../bay/bay.tscn").instantiate()
var page:="home"
var side:=0
var role:="regular"
var runs:Array=[]
var selected:=0
var readout:Dictionary={}
var error:=""
var switching:=false
var caps:Dictionary={}
var rack:=Control.new()
var receiver:=Control.new()
var ink:=Control.new()

func _ready():
    var win=get_window()
    if "--audit" not in OS.get_cmdline_user_args():Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
    bay.depot_preview=true
    add_child(bay)
    win.content_scale_size=Vector2i(1440,810)
    win.title="THE THING    /    北河工业区    ·    V8   R6"
    font.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC"])
    font.font_weight=610
    numeral.font_names=PackedStringArray(["Bahnschrift","Consolas"])
    numeral.font_weight=690
    numeral.fallbacks=[font]
    for panel in [rack,receiver]:
        panel.mouse_filter=MOUSE_FILTER_IGNORE
        add_child(panel)
        Metal.skin(panel,false)
    ink.mouse_filter=MOUSE_FILTER_IGNORE
    add_child(ink)
    ink.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    ink.draw.connect(_lettering)
    for key in KEYS:
        var button:=Button.new()
        button.name=key
        button.text=KEYS[key]
        button.clip_text=true
        button.focus_mode=FOCUS_NONE
        button.mouse_default_cursor_shape=CURSOR_POINTING_HAND
        button.pressed.connect(action.bind(key))
        buttons[key]=button
        add_child(button)
        var face:=KeyFace.new()
        button.add_child(face)
        var model:="b1-1"
        if key in ["arena","start","load"]:model="b2-3"
        elif key in ["south","north","regular","merc"]:model="b2-1"
        elif key in ["back","editor","quit","prev","next"]:model="a1-1"
        face.attach(button,model,button.text,"")
        caps[key]=face
    runs=Session.list_runs()
    if win.has_meta(Session.ACCOUNT):
        var current=win.get_meta(Session.ACCOUNT)
        for i in runs.size():
            if runs[i].path==current._path:selected=i
    _inspect()
    resized.connect(_layout)
    _layout()
    print("STORY MENU READY runs=",runs.size())

func _inspect():
    readout={}
    if runs.is_empty():return
    var ledger=Ledger.new()
    var w=World.new()
    var path:String=runs[selected].path
    if not FileAccess.file_exists(path) or not ledger.load_profile(path) or not w.restore(ledger.campaign_state):
        error="档案读取失败，可选择其他档案或新建生涯"
        return
    readout={"side":w.side,"role":w.role,"stage":w.chapter.TITLES[w.chapter.stage],
        "clock":"%02d:%02d"%[floori(w.sim.minute/60.),w.sim.minute%60],"ip":ledger.ip,"sorties":ledger.sorties,
        "rep":ledger.service.reputation,"ledger":ledger}

func _deploy(ledger):
    switching=true
    Session.select_run(get_window(),ledger)
    get_tree().change_scene_to_file(Session.THEATER)

func action(key:String):
    if switching:return
    error=""
    if key=="editor":
        switching=true
        load("res://content/desk.gd").open(self)
        return
    match key:
        "new":page="new"
        "runs":page="runs"
        "back":page="home"
        "south","north":side=0 if key=="south" else 1
        "regular","merc":role=key
        "prev","next":
            selected=posmod(selected+(-1 if key=="prev" else 1),runs.size())
            _inspect()
        "resume","load":
            _inspect()
            if not readout.is_empty():_deploy(readout.ledger)
        "start":
            var w=World.new()
            w.set_side(side)
            w.role=role
            w.contract_end=World.TERM if role=="merc" else 0
            var ledger=Ledger.new()
            if ledger.enlist(Session.next_run(),w):_deploy(ledger)
            else:error=ledger.error
        "arena","bay","mill":
            var win=get_window()
            if not Exercise.arm(win,Exercise.opening(win)):return
            switching=true
            win.set_meta("station_hostile",false)
            get_tree().change_scene_to_file({"bay":Exercise.BAY,"arena":Exercise.ARENA,"mill":Exercise.RANGE}[key])
        "quit":get_tree().quit()
    if not switching:_layout()

func _input(e):
    if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_ESCAPE and page!="home":action("back")

func _put(key:String,x:float,y:float,w:float,lit:=false,locked:=false):
    var b:Button=buttons[key]
    b.position=Vector2(x,y).round()
    b.size=Vector2(w,56)
    b.disabled=locked
    b.mouse_default_cursor_shape=CURSOR_ARROW if locked else CURSOR_POINTING_HAND
    caps[key].sync(b.text,"",lit,true)
    b.show()

func _layout():
    if buttons.is_empty():return
    for b in buttons.values():b.hide()
    var h:=710. if page=="home" else 562. if page=="new" else 462.
    rack.position=Vector2(36,floorf((size.y-h)*.5))
    rack.size=Vector2(344,h)
    receiver.size=Vector2(340,426 if page=="new" else 390 if not readout.is_empty() else 364)
    receiver.position=(size-Vector2(36,50)-receiver.size).round()
    var x:=rack.position.x+28
    var y:=rack.position.y
    if page=="home":
        for i in 3:
            _put(["arena","bay","mill"][i],x,y+142+i*60,288,i==0)
        _put("resume",x,y+352,288,false,readout.is_empty())
        _put("new",x,y+412,288)
        _put("runs",x,y+472,288,false,runs.is_empty())
        _put("editor",x,y+556,288)
        _put("quit",x,y+616,288)
    elif page=="new":
        _put("south",x,y+148,140,side==0)
        _put("north",x+148,y+148,140,side==1)
        _put("regular",x,y+249,288,role=="regular")
        _put("merc",x,y+309,288,role=="merc")
        _put("start",x,y+410,288,true)
        _put("back",x,y+470,288)
    else:
        _put("prev",x,y+219,140,false,runs.size()<2)
        _put("next",x+148,y+219,140,false,runs.size()<2)
        _put("load",x,y+310,288,true,readout.is_empty())
        _put("back",x,y+370,288)
    ink.queue_redraw()

func _txt(x:float,y:float,text:String,px:=17,tint:=TEXT,en:=false,right:=false):
    var f:Font=numeral if en else font
    if right:x-=f.get_string_size(preload("res://content/words.gd").display(text),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
    ink.draw_string(f,Vector2(x,y).round(),preload("res://content/words.gd").display(text),HORIZONTAL_ALIGNMENT_LEFT,-1,px,tint)

func _row(x:float,y:float,key:String,value:String,col:=PHOSPHOR):
    _txt(x,y,key,16,FAINT)
    _txt(x+262,y,value,17,col,false,true)

func _rule(x:float,y:float,width:float):
    ink.draw_rect(Rect2(x,y,width,1),Color("0e130f"))
    ink.draw_rect(Rect2(x,y+1,width,1),Color("606457"))

func _group(x:float,y:float,caption:String):
    _txt(x,y,caption,16,DIM)
    _rule(x+78,y-7,210)

func _lettering():
    if buttons.is_empty():return
    var x:=rack.position.x+28
    var y:=rack.position.y
    ink.draw_style_box(Metal.box(Color("161c18"),Color("737365"),3,1),Rect2(x,y+24,288,77))
    if page=="home":
        _txt(x+13,y+73,"THE THING",47,TEXT,true)
        _group(x,y+130,"战术演习")
        _group(x,y+341,"分队生涯")
        _rule(x,y+541,288)
    elif page=="new":
        _txt(x+15,y+74,"新建生涯",32)
        _group(x,y+135,"初始势力")
        _group(x,y+236,"分队身份")
        _rule(x,y+386,288)
    else:
        _txt(x+15,y+74,"生涯档案",32)
        _txt(x,y+152,"档案   %03d"%runs[selected].id,24,GOLD)
        _txt(x,y+193,"第 %d 份    /    共 %d 份"%[selected+1,runs.size()],17,DIM)
        _rule(x,y+292,288)
    _txt(x+277,y+54,"V8",15,DIM,true,true)
    _txt(x+277,y+76,"R6",15,GOLD,true,true)
    _brief()

func _brief():
    var x:=receiver.position.x+39
    var y:=receiver.position.y
    var bottom:=receiver.get_rect().end.y
    var heading:="战区简报" if readout.is_empty() else "生涯档案"
    if page=="new":heading="分队编成"
    Metal.lamp(ink,Vector2(x+3,y+34),PHOSPHOR,error.is_empty())
    _txt(x+23,y+41,heading,19)
    _txt(x+262,y+41,"北河工业区",16,DIM,false,true)
    var glass:=Rect2(x-18,y+58,298,receiver.size.y-143)
    ink.draw_style_box(Metal.box(Color("090d09"),Color("53574d"),11,2),glass.grow(4))
    ink.draw_style_box(Metal.box(Color("0c1b13"),Color("020a04"),9,2),glass)
    for i in range(4,int(glass.size.y)-4,3):
        ink.draw_rect(Rect2(glass.position.x+4,glass.position.y+i,290,1),Color(0.16,0.32,0.19,.12))
    if page=="new":
        var south:=side==0
        _txt(x,y+98,"南方    /    均衡编队" if south else "北方    /    重装编队",21,SIDES[side])
        _txt(x,y+132,"保住轧钢厂，维持沿河补给。" if south else "渡过北河，夺取南岸工业区。",17,PHOSPHOR)
        _row(x,y+176,"集结地","轧钢厂后方" if south else "北厂后方")
        _row(x,y+211,"机库","加强 ×2   标准 ×1" if south else "重装 / 加强 / 标准")
        _row(x,y+246,"工业点","500" if role=="merc" else "300")
        _row(x,y+281,"军需备件","无" if role=="merc" else ("加强装甲 ×1" if south else "重型装甲 ×1"))
        _txt(x,y+319,"签约 90 战区分钟，期满可换约。" if role=="merc" else "固定隶属，军方配发备件。",16,PHOSPHOR)
    elif not readout.is_empty():
        var stage:String=readout.stage
        _txt(x,y+99,stage if stage.begins_with("第一章") else "第一章    ·    "+stage,20,PHOSPHOR)
        _row(x,y+137,"档案   %03d"%runs[selected].id,readout.clock)
        _row(x,y+166,"当前势力",World.NAMES[readout.side],SIDES[readout.side])
        _row(x,y+195,"身份","正规军指挥官" if readout.role=="regular" else "独立雇佣兵")
        _row(x,y+224,"信誉",str(readout.rep))
        _row(x,y+253,"出击","%d 次"%readout.sorties)
        _row(x,y+282,"工业点",str(readout.ip))
    else:
        _txt(x,y+99,"第一章    ·    前线",21,PHOSPHOR)
        for i in 5:
            _txt(x,y+135+i*30,["三座桥连接北河两岸。","钢厂、铁路和仓库反复易手。","最新一批军用运输车","正逆着撤退的车流驶向前线。","你将接管一支三机分队。"][i],17,FAINT if i<4 else PHOSPHOR)
    if not error.is_empty():
        _txt(x,bottom-46,error.left(16),16,Color("ffac85"))
        _txt(x,bottom-23,error.substr(16),16,Color("ffac85"))
    elif page=="home":
        _txt(x,bottom-48,"竞技场、装配和靶场共用配装。",16,DIM)
        _txt(x,bottom-23,"生涯保留独立分队和库存。",16,DIM)
    elif page=="new":
        _txt(x,bottom-48,"换约后原势力信誉减 2。" if role=="merc" else "分队受本方司令部指挥。",16,GOLD)
        _txt(x,bottom-23,"新建生涯会保留原档案。",16,DIM)
    else:
        _txt(x,bottom-48,"载入后继续上次的战区进度。",16,DIM)
        _txt(x,bottom-23,"进入战区后按 H 查收电报。",16,DIM)
