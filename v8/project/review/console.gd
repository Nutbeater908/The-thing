extends CanvasLayer
## Installed once by the trial boot scene. Scene changes retain the instrument settings.
const Cap = preload("res://showcase/bay/console/instruments/key_face.gd")
const Metal = preload("res://showcase/bay/console/metal.gd")
const FACE = preload("panel.gdshader")
const LEVELS = [.70, .93, 1.12]
const BAY = "res://showcase/bay/bay.tscn"
const INK = Color("f0ecda")
const DIM = Color("c1c7b5")
const GOLD = Color("ffcc78")
const W = 672
const H = 560
const Session = preload("res://showcase/career/session.gd")
var audit := "--audit" in OS.get_cmdline_user_args()
var bank: Dictionary = {}
var main := Control.new()
var board := ColorRect.new()
var print_layer := Control.new()
var face := SystemFont.new()
var code := SystemFont.new()
var style := 2
var level := 1
var cursor := Input.MOUSE_MODE_VISIBLE
var part := ""
var going_out := false
var station
var is_open := false

func _ready():
    style = 1 if "--zs6-b" in OS.get_cmdline_user_args() else 2
    layer = 120
    process_mode = Node.PROCESS_MODE_ALWAYS
    face.font_names = PackedStringArray(["Microsoft YaHei", "SimHei", "Noto Sans CJK SC"])
    face.font_weight = 620
    code.font_names = PackedStringArray(["Bahnschrift", "Consolas"])
    code.font_weight = 650
    add_child(main)
    main.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    main.mouse_filter = Control.MOUSE_FILTER_STOP
    var shade := ColorRect.new()
    shade.color = Color("020705ab")
    shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
    main.add_child(shade)
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    board.size = Vector2(W,H)
    var metal := ShaderMaterial.new()
    metal.shader = FACE
    metal.set_shader_parameter("extent",board.size)
    metal.set_shader_parameter("side",.58)
    metal.set_shader_parameter("shift",Vector2(93,13))
    board.material = metal
    main.add_child(board)
    print_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
    board.add_child(print_layer)
    print_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    print_layer.draw.connect(_letter)
    key("B", 240, 89, 181, "b2-3", _style.bind(1))
    key("C", 432, 89, 191, "b2-3", _style.bind(2))
    key("less", 240, 160, 109, "b1-1", _adjust.bind(-1))
    key("more", 514, 160, 109, "b1-1", _adjust.bind(1))
    key("sound", 240, 231, 181, "b1-1", _mute)
    key("full", 432, 231, 191, "b1-1", _fullscreen)
    key("exit", 39, 465, 169, "a1-1", _request_quit)
    key("menu", 221, 465, 181, "a1-1", _menu)
    key("resume", 416, 464, 210, "b2-3", close)
    main.resized.connect(_center)
    _center()
    hide()
    get_tree().scene_changed.connect(_scene)

func key(id:String, x:int, y:int, w:int, model:String, action:Callable):
    var button := Button.new()
    button.position = Vector2(x,y)
    button.size = Vector2(w,68)
    button.focus_mode = Control.FOCUS_NONE
    button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    board.add_child(button)
    var skin := Cap.new()
    button.add_child(skin)
    skin.attach(button,model,"","")
    button.pressed.connect(action)
    bank[id] = skin

func _center():
    board.position = ((main.size-board.size)*.5).round()
    if is_open:refresh()

func _scene():
    station = get_tree().current_scene
    get_window().move_child(self,-1)
    if not station:return
    match station.scene_file_path:
        BAY:part="bay"
        "res://showcase/t2/bench.tscn":part="refit"
        Session.MENU:part="title"
        Session.THEATER:part="map"
        Session.BASE:part="depot"
        "res://showcase/mill/mill.tscn":part="range"
        _:part="deploy" if station.has_method("step_battle") else "other"
    apply()
    print("V8 UI ",part)

func apply():
    var win := get_window()
    win.set_meta("zs6_look",style)
    win.set_meta("console_look",style)
    win.set_meta("console_step",level)
    win.set_meta("console_brightness",LEVELS[level])
    var displays:=[]
    if part in ["bay","refit"]:displays.append(station.hud.screen)
    elif part=="deploy" and station.panel.get("tube"):displays.append(station.panel.tube)
    elif part=="depot":
        if station.archive:displays.append(station.archive.tube)
        if station.hangar:
            displays.append(station.hangar.tube)
            if station.hangar.shop:displays.append(station.hangar.shop.tube)
    for crt in displays:
        if not is_instance_valid(crt):continue
        if crt.look!=style:crt.look=style
        crt.brightness=LEVELS[level]

func _style(next:int):
    style=next
    apply()
    refresh()

func _adjust(step:int):
    level=clampi(level+step,0,2)
    apply()
    refresh()

func _mute():
    AudioServer.set_bus_mute(0,not AudioServer.is_bus_mute(0))
    refresh()

func _fullscreen():
    var win:=get_window()
    win.mode=Window.MODE_WINDOWED if win.mode in [Window.MODE_FULLSCREEN,Window.MODE_EXCLUSIVE_FULLSCREEN] else Window.MODE_FULLSCREEN
    refresh()

func _menu():
    if not get_window().has_meta("arena_garage"):return
    close()
    if part=="refit" and station.has_method("request_leave"):
        station.request_leave("主菜单",_return_home)
    else:_return_home()

func _return_home():
    var win=get_window()
    for tag in [preload("res://showcase/t2/trial.gd").KEY,"arena_garage","trial_outfits","arena_finishes","arena_site","arena_plans","arena_drums","station_hostile"]:
        if win.has_meta(tag):win.remove_meta(tag)
    get_tree().change_scene_to_file(Session.MENU)

func _request_quit():
    if going_out:
        if part=="map" and station.draft.is_empty() and not station.blocked and not station.save_world():
            close()
            return
        if part=="refit" and station.has_method("request_leave"):
            close()
            station.request_leave("退出",get_tree().quit)
            return
        get_tree().quit()
        return
    going_out=true
    refresh()

func refresh():
    var live:=not AudioServer.is_bus_mute(0)
    bank.B.sync("军用 B","",style==1,live)
    bank.C.sync("老式 C","",style==2,live)
    bank.less.host.disabled=level==0
    bank.more.host.disabled=level==2
    bank.less.sync("−","",false,live)
    bank.more.sync("+","",false,live)
    bank.sound.sync("音效开" if live else "音效关","",false,live)
    bank.full.sync("窗口模式" if get_window().mode==Window.MODE_FULLSCREEN else "全屏模式","",false,live)
    bank.menu.host.visible=get_window().has_meta("arena_garage") and part in ["refit","deploy","range"]
    bank.menu.sync("返回主菜单","",false,live)
    bank.menu.host.tooltip_text="离开整备前会询问如何处理草稿" if part=="refit" else "离开演习，当前对局将结束"
    bank.resume.sync("继续","",false,live)
    bank.exit.sync("确认退出" if going_out else "退出游戏","",going_out,live)
    print_layer.queue_redraw()

func open():
    if is_open or not is_instance_valid(station):return
    cursor=Input.mouse_mode
    if part in ["deploy","range"] and station.get("cannon")!=null:
        station.cannon.release_triggers()
        if station.get("look")!=null:station.look.release(station)
    if not audit:Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
    going_out=false
    is_open=true
    get_tree().paused=true
    show()
    refresh()

func close():
    if not is_open:return
    is_open=false
    hide()
    get_tree().paused=false
    if not audit:
        var active=part!="deploy" or station.captured
        Input.mouse_mode=cursor if active else Input.MOUSE_MODE_VISIBLE

func _input(e:InputEvent):
    if not is_instance_valid(station) or not e is InputEventKey:return
    if is_open:
        get_viewport().set_input_as_handled()
        if e.pressed and not e.echo:
            match e.keycode:
                KEY_F11:_fullscreen()
                KEY_ESCAPE,KEY_F10,KEY_ENTER,KEY_KP_ENTER:close()
        return
    if not e.pressed or e.echo or part=="other":return
    if part=="refit" and station.get("pending_action") and e.keycode!=KEY_F11:return
    match e.keycode:
        KEY_F10:open()
        KEY_F11:_fullscreen()
        KEY_ESCAPE:
            if part in ["title","map"]:return
            if part=="depot" and station.has_local_back():return
            if part=="refit" and station.has_local_back():return
            if part=="bay":
                if station.has_method("has_local_back") and station.has_local_back():return
            elif part=="deploy":
                if station.get("clearing") and (station.captured or station.salvage.armed):return
                if station.panel.visible and station.panel.has_method("cancel_local") and station.panel.cancel_local():
                    get_viewport().set_input_as_handled()
                    return
            elif part=="range":
                if station.get("full_map"):return
                if station.get("sandbox_panel") and station.sandbox_panel.visible:return
                if station.get("inspect_ui") and station.inspect_ui.inspecting:return
            open()
        _:return
    get_viewport().set_input_as_handled()

func _legend()->Array:
    if part=="refit":
        return ["Z 装甲     X 内构     P 受弹分析     G 涂装","点槽换装    Alt 标注    I 整机数据    Ctrl+S 确认","F5 靶场     F6 对抗     F8 竞技场     F11 全屏"]
    if part=="deploy" and station.has_method("arena_order"):
        if station.panel.visible and not station.started:
            return ["T 切换场地    左键布阵    右键指定朝向","点击 T73 弹鼓换弹种，出击后锁定","Enter 确认出击     F6 图纸     F11 全屏"]
        if station.panel.visible:
            return ["选预备机和入口，再亲驾或派出 AI","点选分队中仍可用的机体可以直接接管","M 战术部署     Esc 暂停     F11 全屏"]
        return ["WASD 机动   左右键分侧开火   C 自由观察" if station.cannon.paired else "WASD 机动     左键开火     C 自由观察","Shift 炮镜   滚轮 4× / 8×   Tab 视角","M 战术部署     Esc 暂停     F11 全屏"]
    if part=="map":return ["F3 机库管理      F6 遭遇部署      F9 推演","空格 暂停或恢复       C 定位分队","推演期间先保留或撤销，再返回整备"]
    if part=="title":return ["作战档案按生涯分别保存","自由试装使用独立分队，不写入生涯","F11 全屏      Esc 返回"]
    if part=="depot":return ["查看战报和结算凭证，回看不会再次入账","F3 战区地图      F5 机体装配","采购只入库，装配台确认实装后再出击"]
    if part=="deploy" and station.get("clearing"):
        return ["选择地图编号或联单登记残骸","移交前可撤销，签收后查看战报","回收物和赏金随本次结算入账"]
    if part=="bay":
        return ["点选聚焦     右键环绕     滚轮缩放     Home 复位","Ctrl + Z 撤销     Ctrl + Y 重做     Tab 隐藏面板","F5 靶场试射     F4 返回     Esc 逐层取消"]
    if part=="range":
        return ["WASD 机动   左右键分侧开火   Tab 视角" if station.cannon.paired else "WASD 机动     鼠标左键开火     Tab 切换视角","Shift 炮镜   滚轮 4× / 8×   C 自由观察","F7 靶机   F9 控制   F5 整备   Esc 返回"]
    if station.panel.visible and not station.started:
        return ["点选机体布阵     确认出击后开始计时","F6 切换图纸     Enter 出击     F11 全屏","装配与部署共用分队账本，试装件不会出击"]
    return ["WASD 机动   左右键分侧开火   C 自由观察" if station.cannon.paired else "WASD 机动     左键开火     C 自由观察","Tab 切换视角     F7 对比标记     H 隐藏仪表","M 战术部署     F1 放大     F11 全屏"]

func _letter():
    var c:=print_layer
    for pos in [Vector2(19,19),Vector2(W-19,19),Vector2(19,H-19),Vector2(W-19,H-19)]:
        Metal.bolt(c,pos,.78)
    for y in [73,310,449]:
        c.draw_line(Vector2(34,y),Vector2(W-34,y),Color("121812"),1.)
        c.draw_line(Vector2(34,y+1),Vector2(W-34,y+1),Color("747664"),1.)
    c.draw_string(face,Vector2(46,51),preload("res://content/words.gd").display("系统暂停"),0,-1,27,INK)
    c.draw_string(face,Vector2(483,49),preload("res://content/words.gd").display("系统设置"),0,-1,19,DIM)
    Metal.lamp(c,Vector2(611,41),Metal.MINT,true)
    for i in 3:c.draw_string(face,Vector2(51,131+i*71),preload("res://content/words.gd").display(["操作台管型","操作台辉度","声音与画面"][i]),0,-1,21,INK)
    c.draw_style_box(Metal.box(Color("101911"),Color("6a6e61"),3,1),Rect2(361,169,140,50))
    c.draw_string(code,Vector2(361,203),preload("res://content/words.gd").display(["75%","100%","120%"][level]),1,140,24,Color("a9e696"))
    var lines:=_legend()
    for i in 3:c.draw_string(face,Vector2(52,349+i*34),preload("res://content/words.gd").display(lines[i]),0,-1,18,DIM)
    if going_out:c.draw_string(face,Vector2(210,505),preload("res://content/words.gd").display("退出当前行动"),1,204,17,GOLD)
