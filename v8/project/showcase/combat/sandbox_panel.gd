extends Control

const THEME=preload("res://resources/ui/workstation/workstation_theme.tres")
const Metal=preload("../bay/console/metal.gd")
const KeyFace=preload("../bay/console/instruments/key_face.gd")
const GOLD=Metal.GOLD
const WHITE=Metal.TEXT
const MUTED=Color("c2c8b9")
const SIGNAL=Color("a4e2be")
const SIZE=Vector2(452,692)
var bench
var world
var heading:Label
var meter:Label
var result:Label
var radio:=AudioStreamPlayer.new()
var faces:Array[Button]=[]
var modes:Array[Button]=[]
var models:Array[Button]=[]
var overlays:Array[Button]=[]
var generate:Button
var slider:HSlider
var caps:Dictionary={}
var shade:ColorRect
var trim:Control
var mode_seen:=-1
var resume_key:Button

func line(text:String,r:Rect2,px:int,tint:Color,align:=HORIZONTAL_ALIGNMENT_LEFT)->Label:
    var node:=Label.new()
    node.position=r.position
    node.size=r.size
    node.text=text
    node.clip_text=true
    node.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
    node.horizontal_alignment=align
    node.add_theme_color_override("font_color",tint)
    node.add_theme_font_size_override("font_size",px)
    node.mouse_filter=MOUSE_FILTER_IGNORE
    add_child(node)
    return node

func action(r:Rect2,caption:String,callback:Callable,variant:="a1-1",legend:="")->Button:
    var b:=Button.new()
    b.focus_mode=FOCUS_NONE
    b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
    b.text=caption
    b.position=r.position
    b.size=r.size
    b.pressed.connect(callback)
    add_child(b)
    var key:=KeyFace.new()
    b.add_child(key)
    key.attach(b,variant,caption,legend)
    caps[b]=key
    return b

func emphasis(btn:Button,selected:bool):
    var key=caps[btn]
    key.sync(btn.text,key.legend,selected,true)

func _readout(r:Rect2):
    trim.draw_rect(r.grow(1.),Color("737763"))
    trim.draw_rect(r,Color("0b0e0c"))
    trim.draw_rect(r.grow(-2.),Color("182720"))
    trim.draw_line(r.position+Vector2(1,2),r.position+Vector2(r.size.x-1,2),Color("080d0b"),2.)
    for y in range(5,int(r.size.y)-2,3):
        trim.draw_line(r.position+Vector2(2,y),r.position+Vector2(r.size.x-2,y),Color(0,0,0,.12))

func _engraving():
    Metal.lamp(trim,Vector2(37,29),SIGNAL)
    _readout(Rect2(241,13,181,32))
    _readout(Rect2(323,226,99,32))
    _readout(Rect2(26,372,400,32))
    for y in [214.,305.,509.,612.]:
        trim.draw_line(Vector2(25,y),Vector2(427,y),Color("23291f"))
        trim.draw_line(Vector2(25,y+1),Vector2(427,y+1),Color("6f7563"))
    var start:=Vector2(39,278)
    var track:=Vector2(374,5)
    var pos:Vector2=start+Vector2(roundf(track.x*slider.ratio),0)
    trim.draw_rect(Rect2(start,track).grow(1),Color("7d806c"))
    trim.draw_rect(Rect2(start,track),Color("111410"))
    trim.draw_rect(Rect2(start,Vector2(pos.x-start.x,3)),GOLD)
    for i in 19:
        var p:=start+Vector2(roundf(track.x*i/18.),-2.)
        trim.draw_line(p,p-Vector2(0,11 if i%3==0 else 5),MUTED)
    for r in [Rect2(-11,-10,22,27),Rect2(-10,-9,20,23),Rect2(-9,-8,18,18)]:
        var color:=Color("141912") if r.size.x==22 else (Color("898978") if r.size.x==20 else Color("595d51"))
        trim.draw_rect(Rect2(pos+r.position,r.size),color)
    trim.draw_rect(Rect2(pos+Vector2(-1,-8),Vector2(2,19)),GOLD)

func refresh():
    for i in models.size():emphasis(models[i],i==int(bench.target_model==bench.Trial.T2))
    for i in modes.size():emphasis(modes[i],i==bench.behavior)
    for i in faces.size():emphasis(faces[i],i==bench.facing)
    mode_seen=world.inspect_ui.mode
    for i in overlays.size():emphasis(overlays[i],mode_seen==i+1)
    meter.text="%03d m"%bench.distance
    var fallen:=0
    for t in bench.field.walkers:
        if t.wreck:fallen+=1
    heading.text="在场 %02d    残骸 %02d"%[bench.field.walkers.size()-fallen,fallen]
    result.text=bench.message if Time.get_ticks_msec()<bench.until else "沿镜头方向投放，落点受阻时向两侧错开"
    trim.queue_redraw()

func choose_model(id:String):
    bench.target_model=id
    refresh()

func set_face(i:int):
    bench.facing=i
    refresh()

func set_mode(i:int):
    bench.behavior=i
    refresh()

func perform(fn:Callable):
    fn.call()
    refresh()

func listen():
    radio.play()
    bench.notice("无线电收发测试")
    refresh()

func show_layer(id:int):
    world.inspect_ui.select_mode(0 if world.inspect_ui.mode==id else id)
    refresh()

func setup(site):
    world=site
    bench=site.cannon.field.sandbox
    theme=THEME
    var layer:=CanvasLayer.new()
    layer.layer=21
    site.add_child(layer)
    shade=ColorRect.new()
    shade.mouse_filter=MOUSE_FILTER_IGNORE
    shade.color=Color("080e0f58")
    layer.add_child(shade)
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    shade.hide()
    layer.add_child(self)
    hide()
    visibility_changed.connect(func():shade.visible=visible)
    mouse_filter=MOUSE_FILTER_STOP
    size=SIZE
    set_anchors_preset(PRESET_CENTER_RIGHT,true)
    offset_left=-SIZE.x-28.
    offset_right=-28.
    offset_top=-SIZE.y*.5
    offset_bottom=SIZE.y*.5
    Metal.skin(self,true)
    trim=Control.new()
    trim.mouse_filter=MOUSE_FILTER_IGNORE
    trim.draw.connect(_engraving)
    add_child(trim)
    trim.size=size
    line("靶场控制",Rect2(57,11,172,36),22,WHITE)
    heading=line("",Rect2(243,13,177,32),16,SIGNAL,HORIZONTAL_ALIGNMENT_CENTER)
    line("靶型",Rect2(27,65,55,42),16,MUTED)
    if bench.Trial.equipped(get_window()):
        models.append(action(Rect2(87,65,167,42),"M1 通用靶",choose_model.bind(bench.Trial.M1),"b2-1"))
        models.append(action(Rect2(258,65,167,42),"T2 重型靶",choose_model.bind(bench.Trial.T2),"b2-1"))
    else:
        line("M1 通用靶",Rect2(92,65,330,42),17,WHITE)
    line("朝向",Rect2(27,114,55,42),16,MUTED)
    for i in 4:
        faces.append(action(Rect2(87+i*85,114,83,42),bench.field.ASPECTS[i],set_face.bind(i),"b2-1"))
    line("动作",Rect2(27,163,55,42),16,MUTED)
    for i in 3:
        modes.append(action(Rect2(87+i*114,163,110,42),bench.MODES[i],set_mode.bind(i),"b2-1"))
    line("投放距离",Rect2(27,226,139,32),17,WHITE)
    meter=line("",Rect2(324,226,97,32),19,SIGNAL,HORIZONTAL_ALIGNMENT_CENTER)
    slider=HSlider.new()
    slider.min_value=10
    slider.max_value=100
    slider.step=5
    slider.value=bench.distance
    slider.focus_mode=FOCUS_NONE
    slider.self_modulate.a=0.
    slider.mouse_default_cursor_shape=CURSOR_HSIZE
    slider.position=Vector2(30,260)
    slider.size=Vector2(392,40)
    slider.value_changed.connect(func(v):bench.distance=int(v);refresh())
    add_child(slider)
    generate=action(Rect2(24,315,404,48),"生成靶机",perform.bind(bench.spawn),"b2-3","F7")
    result=line("",Rect2(30,372,392,32),15,SIGNAL,HORIZONTAL_ALIGNMENT_CENTER)
    action(Rect2(24,413,200,42),"修复自机",perform.bind(bench.repair))
    action(Rect2(228,413,200,42),"试听无线电",listen)
    action(Rect2(24,458,200,42),"清理残骸",perform.bind(bench.clear.bind(true)))
    action(Rect2(228,458,200,42),"清空靶场",perform.bind(bench.clear.bind(false)),"b3-4")
    overlays.append(action(Rect2(24,519,200,41),"装甲",show_layer.bind(1),"b2-1","Z"))
    overlays.append(action(Rect2(228,519,200,41),"内构",show_layer.bind(2),"b2-1","X"))
    action(Rect2(24,563,200,41),"暂停检查",world.inspect_ui.toggle_inspect,"a1-1","I")
    action(Rect2(228,563,200,41),"返回装配",world.inspect_ui.change_site,"a1-1","F5")
    resume_key=action(Rect2(24,622,404,48),"返回驾驶",resume,"b3-1","Esc")
    add_child(radio)
    radio.stream=preload("res://showcase/combat/radio_squelch_v3.wav")
    radio.volume_db=-9.
    refresh()

func resume():
    world._capture(true)
    hide()

func handle(event)->bool:
    if world.full_map or world.view==2 or (world.inspect_ui and world.inspect_ui.inspecting):return false
    if event is InputEventKey and event.pressed and not event.echo:
        if event.keycode==KEY_F7:
            perform(bench.spawn)
            return true
        if event.keycode==KEY_F9 or (visible and event.keycode in [KEY_SPACE,KEY_ESCAPE]):
            if world.captured:
                world.hidden=false
                world._capture(false)
            else:resume()
            return true
    if visible and (event is InputEventMouseButton or event is InputEventMouseMotion):
        return get_global_rect().has_point(event.position)
    return false

func sync_state():
    var locked=world.inspect_ui and world.inspect_ui.inspecting
    var show_now=not world.captured and not locked and not world.full_map and world.view!=2
    if show_now!=visible:
        visible=show_now
        if visible:refresh()

func _process(_delta:float):
    sync_state()
    if visible and mode_seen!=world.inspect_ui.mode:refresh()
    if visible and bench.until and Time.get_ticks_msec()>=bench.until:
        bench.until=0
        refresh()
