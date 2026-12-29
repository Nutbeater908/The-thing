extends Control
## Per-window preferences for the post-battle drill. Leaves the selected order and page intact.
const Key=preload("../bay/console/instruments/key_face.gd")
const Housing=preload("../battle/plotting/housing.gdshader")
const Metal=preload("../bay/console/metal.gd")
const LEVELS=[.70,.93,1.12]
const DIM=Color("c3c8b7")
const TEXT=Color("efe9d8")
var host
var plate:=ColorRect.new()
var font:=SystemFont.new()
var digit:=SystemFont.new()
var caps:={}
var level:=1
var look:=2

func setup(b):
    host=b
    set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    mouse_filter=MOUSE_FILTER_STOP
    font.font_names=PackedStringArray(["Microsoft YaHei","SimHei","Noto Sans CJK SC"])
    font.font_weight=600
    digit.font_names=PackedStringArray(["Bahnschrift","Consolas","Microsoft YaHei"])
    digit.font_weight=620
    var shade:=ColorRect.new()
    shade.color=Color("040907a0")
    shade.mouse_filter=MOUSE_FILTER_IGNORE
    add_child(shade)
    shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    var stock:=ShaderMaterial.new()
    stock.shader=Housing
    plate.material=stock
    plate.size=Vector2(624,552)
    plate.mouse_filter=MOUSE_FILTER_STOP
    stock.set_shader_parameter("extent",plate.size)
    stock.set_shader_parameter("side",.62)
    stock.set_shader_parameter("shift",Vector2(90,11))
    add_child(plate)
    var labels:=Control.new()
    labels.mouse_filter=MOUSE_FILTER_IGNORE
    plate.add_child(labels)
    labels.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    labels.draw.connect(_letter.bind(labels))
    _key("service",Vector2(220,92),174,"b2-3",set_style.bind(1))
    _key("aged",Vector2(401,92),182,"b2-3",set_style.bind(2))
    _key("dim",Vector2(220,165),108,"b1-1",adjust.bind(-1))
    _key("bright",Vector2(475,165),108,"b1-1",adjust.bind(1))
    _key("sound",Vector2(220,238),174,"b1-1",audio)
    _key("mode",Vector2(401,238),182,"b1-1",fullscreen)
    _key("done",Vector2(349,451),234,"b2-3",hide)
    resized.connect(_position_plate)
    get_window().size_changed.connect(_mode_changed)
    _position_plate()

func _key(id:String,p:Vector2,w:float,model:String,invoke:Callable):
    var button:=Button.new()
    button.focus_mode=FOCUS_NONE
    button.mouse_default_cursor_shape=CURSOR_POINTING_HAND
    button.position=p
    button.size=Vector2(w,69)
    plate.add_child(button)
    button.pressed.connect(invoke)
    var cap=Key.new()
    button.add_child(cap)
    cap.attach(button,model,"","")
    caps[id]=cap

func _position_plate():
    plate.position=((size-plate.size)*.5).round()

func open():
    var win:=get_window()
    look=win.get_meta("console_look",1 if "--zs6-b" in OS.get_cmdline_user_args() else 2)
    level=win.get_meta("console_step",1)
    show()
    _refresh()

func _mode_changed():
    if visible and caps.has("done"):_refresh()

func _refresh():
    var audio_on:bool=not host.muted
    caps.service.sync("军用 B","",look==1,audio_on)
    caps.aged.sync("老式 C","",look==2,audio_on)
    caps.dim.host.disabled=level==0
    caps.bright.host.disabled=level==2
    caps.dim.sync("−","",false,audio_on)
    caps.bright.sync("+","",false,audio_on)
    caps.sound.sync("音效开" if audio_on else "音效关","",false,audio_on)
    caps.mode.sync("切回窗口" if get_window().mode==Window.MODE_FULLSCREEN else "切换全屏","",false,audio_on)
    caps.done.sync("返回工作台","",false,audio_on)
    plate.get_child(0).queue_redraw()

func adjust(n:int):
    level=clampi(level+n,0,2)
    _apply()

func set_style(style:int):
    look=style
    _apply()

func _apply():
    var win:=get_window()
    win.set_meta("console_step",level)
    win.set_meta("console_look",look)
    win.set_meta("console_brightness",LEVELS[level])
    var displays=[host.archive,host.hangar]
    if host.hangar:displays.append(host.hangar.shop)
    for page in displays:
        if page:
            page.tube.look=look
            page.tube.brightness=LEVELS[level]
    _refresh()

func audio():
    host.toggle_sound()
    _refresh()

func fullscreen():
    var win:=get_window()
    win.mode=Window.MODE_WINDOWED if win.mode==Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
    _refresh()

func handle(code:int):
    match code:
        KEY_ESCAPE,KEY_F10,KEY_ENTER,KEY_KP_ENTER:hide()
        KEY_F11:fullscreen()
        KEY_N:audio()

func _letter(c):
    for p in [Vector2(17,17),Vector2(607,17),Vector2(17,535),Vector2(607,535)]:Metal.bolt(c,p,.85)
    for y in [72,320,439]:
        c.draw_line(Vector2(32,y),Vector2(592,y),Color("121812"),1.)
        c.draw_line(Vector2(32,y+1),Vector2(592,y+1),Color("747664"),1.)
    c.draw_string(font,Vector2(47,51),preload("res://content/words.gd").display("操作台设置"),0,-1,26,TEXT)

    c.draw_string(font,Vector2(48,134),preload("res://content/words.gd").display("显示管型"),0,-1,21,TEXT)
    c.draw_string(font,Vector2(48,207),preload("res://content/words.gd").display("屏幕辉度"),0,-1,21,TEXT)
    c.draw_string(font,Vector2(48,280),preload("res://content/words.gd").display("声音与画面"),0,-1,21,TEXT)
    c.draw_style_box(Metal.box(Color("101911"),Color("6a6e61"),3,1),Rect2(337,178,129,44))
    c.draw_string(digit,Vector2(337,209),preload("res://content/words.gd").display(["75%","100%","120%"][level]),1,129,25,Color("b1ed97"))
    c.draw_string(font,Vector2(48,354),preload("res://content/words.gd").display("F10   操作台设置        Esc   关闭当前面板或返回"),0,-1,17,DIM)
    c.draw_string(font,Vector2(48,386),preload("res://content/words.gd").display("Tab   隐藏机库仪表     右键环绕     滚轮缩放"),0,-1,17,DIM)
    c.draw_string(font,Vector2(48,418),preload("res://content/words.gd").display("N   文书与机库音效      F11   全屏"),0,-1,17,DIM)
    c.draw_string(font,Vector2(48,492),preload("res://content/words.gd").display("设置在本次演习中生效"),0,-1,16,DIM)
