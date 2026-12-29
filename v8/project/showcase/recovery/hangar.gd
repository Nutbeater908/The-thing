extends Control
## The post-sortie hangar owns no money, equipment or save files.
const Supply=preload("../career/supply.gd")
const Machines=preload("res://parts/machines.tres")
const Face=preload("../bay/console/instruments/key_face.gd")
const Housing=preload("../battle/plotting/housing.gdshader")
const Green=preload("../bay/console/instruments/library/controls/l1-0/module.tscn")
const Amber=preload("../bay/console/instruments/library/controls/l1-1/module.tscn")
const Red=preload("../bay/console/instruments/library/controls/l1-2/module.tscn")
var viewport:=SubViewport.new()
var feed:=TextureRect.new()
var stage=preload("hangar_stage.gd").new()
var desk=preload("hangar_panel.gd").new()
var tube=preload("../bay/console/instruments/library/zs6/display.tscn").instantiate()
var readout=preload("../bay/console/signal.gd").new()
var counter=preload("kit/counter-2/counter.tscn").instantiate()
var room:=AudioStreamPlayer.new()
var selector:=AudioStreamPlayer.new()
var battle
var ledger
var shop
var before_shop:Dictionary={}
var purchases:Dictionary={}
var fit
var selected:=0
var hovered:=-1
var stock_open:=false
var muted:=false
var cards:Array[Button]=[]
var plates:Array[ColorRect]=[]
var lamps:Array=[]
var caps:Dictionary={}
var buttons:Dictionary={}
var arrivals:=0
var installed:Dictionary={}
var total_spares:=0
var ready_count:=0
var last_sortie:Array[String]=[]
var warmup:=0
var iris:Tween

func setup(b):
    battle=b
    ledger=b.ledger
    selected=clampi(int(get_window().get_meta("fleet_index",0)),0,ledger.fleet.size()-1)
    var history:Dictionary=ledger.get_meta("depot_buys",{})
    if history.get("sortie",-1)==ledger.sorties:purchases=history.items
    muted=b.muted
    mouse_filter=MOUSE_FILTER_STOP
    set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    viewport.own_world_3d=true
    viewport.gui_disable_input=true
    viewport.msaa_3d=Viewport.MSAA_2X
    viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
    viewport.size=get_window().size
    add_child(viewport)
    viewport.add_child(stage)
    stage.setup(ledger)
    feed.texture=viewport.get_texture()
    feed.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
    feed.texture_filter=TEXTURE_FILTER_LINEAR
    feed.mouse_filter=MOUSE_FILTER_IGNORE
    add_child(feed)
    feed.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    desk.host=self
    desk.mouse_filter=MOUSE_FILTER_IGNORE
    desk.texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    add_child(desk)
    desk.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    _account()
    _hardware()
    stage.viewpoint_changed.connect(_repaint)
    add_child(room)
    room.stream=preload("../bay/art/idle.ogg").duplicate()
    room.stream.loop=true
    room.volume_db=-26
    add_child(selector)
    selector.stream=preload("../bay/art/select.wav")
    selector.volume_db=-12
    resized.connect(_layout)
    get_window().size_changed.connect(_resize_feed)
    _layout()

func _account():
    total_spares=0
    arrivals=0
    ready_count=0
    last_sortie.clear()
    installed.clear()
    for id in ledger.stock:
        total_spares+=ledger.stock[id]
        arrivals+=ledger.last_report.get("items",{}).get(id,0)
    for unit in ledger.fleet:
        if ledger.ready(unit.id):ready_count+=1
        for id in unit.slots.values():
            if id!="":installed[id]=installed.get(id,0)+1
        var row:="尚未出击" if ledger.last_report.is_empty() else "未留记录"
        if ledger.last_report.has("unit_status"):
            row=ledger.last_report.unit_status.get(str(unit.id),"预备待命")
        last_sortie.append(row)

func _hardware():
    for i in 4:
        var part:=ColorRect.new()
        part.material=ShaderMaterial.new()
        part.material.shader=Housing
        part.material.set_shader_parameter("side",[.20,.91,.78,.29][i])
        part.material.set_shader_parameter("shift",Vector2(273*i,419*i))
        part.show_behind_parent=true
        _put(part)
        plates.append(part)
    for i in ledger.fleet.size():
        var card:=Button.new()
        card.name="Unit%d"%i
        card.tooltip_text="查看%s的整备记录   %d\n%s"%[ledger.fleet[i].name,i+1,Machines.hangar_note()]
        card.self_modulate=Color.TRANSPARENT
        card.mouse_default_cursor_shape=CURSOR_POINTING_HAND
        card.focus_mode=FOCUS_NONE
        card.pressed.connect(select_unit.bind(i))
        card.mouse_entered.connect(_highlight.bind(i))
        card.mouse_exited.connect(_highlight.bind(-1))
        desk.add_child(card)
        cards.append(card)
        _lamp(Green if ledger.ready(i) else Red,true)
    _lamp(Amber,arrivals>0)
    _lamp(Green,true)
    _put(counter)
    tube.raster=Vector2i(300,358)
    tube.look=battle.get_window().get_meta("console_look",1 if "--zs6-b" in OS.get_cmdline_user_args() else 2)
    tube.brightness=battle.get_window().get_meta("console_brightness",.93)
    _put(tube)
    fit=stage.fits[selected]
    readout.configure(self)
    tube.set_content(readout)
    tube.set_static_image(true)
    _key("back","b1-1",battle.leave_hangar)
    _key("map","b2-3",battle.theater)
    _key("fit","b2-3",battle.refit)
    _key("menu","b1-1",battle.back_menu)
    _key("wide","b2-1",overview)
    _key("inspect","b2-1",_inspect)
    _key("stock","b2-3",toggle_stock)
    _key("shop","b2-1",open_shop)
    _key("sound","b2-1",battle.toggle_sound)
    _key("hide","b1-1",hide_panel)
    # Preserve the original callbacks and key bindings off the instrument rail.
    buttons.sound.hide()
    buttons.hide.hide()
    buttons.back.disabled=ledger.last_report.is_empty()
    buttons.back.tooltip_text="尚未产生战报" if buttons.back.disabled else "查看上次结算凭证和战报"
    buttons.map.tooltip_text="返回战区地图   F3"
    buttons.fit.tooltip_text="整备所选机体   F5"
    buttons.wide.tooltip_text="返回分队全景   H"
    buttons.inspect.tooltip_text="聚焦所选机体   F"
    buttons.stock.tooltip_text="切换仓库与检修终端   I"
    buttons.shop.tooltip_text="用所选机体试装采购   P"

func _put(c:Control):
    c.mouse_filter=MOUSE_FILTER_IGNORE
    desk.add_child(c)

func _lamp(scene:PackedScene,on:bool):
    var lamp=scene.instantiate()
    lamp.sound_enabled=false
    lamp.interactive=false
    lamp.custom_minimum_size=Vector2.ZERO
    _put(lamp)
    lamp.set_value(1. if on else 0.)
    lamp.snap()
    lamps.append(lamp)

func _key(id:String,style:String,callback:Callable):
    var btn:=Button.new()
    btn.focus_mode=FOCUS_NONE
    btn.mouse_default_cursor_shape=CURSOR_POINTING_HAND
    btn.pressed.connect(callback)
    desk.add_child(btn)
    var cap=Face.new()
    btn.add_child(cap)
    cap.attach(btn,style,"","")
    caps[id]=cap
    buttons[id]=btn

func _highlight(i:int):
    hovered=i
    desk.queue_redraw()

func _repaint():
    if not is_visible_in_tree():return
    # A viewport created on the bootstrap frame needs several render passes
    # before its first texture is ready. Retain the last frame when idle.
    viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
    warmup=5
    set_process(true)
    if stage.wide:desk.queue_redraw()

func _process(_dt):
    if warmup>0:
        warmup-=1
        return
    viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
    set_process(false)

func _resize_feed():
    if not is_visible_in_tree():return
    viewport.size=get_window().size
    stage.place()

func _place_control(c:Control,rect:Rect2):
    c.position=rect.position.round()
    c.size=rect.size.round()

func _layout():
    var w:=size.x
    var h:=size.y
    var y:=roundf((h-710.)*.5)
    desk.boxes=[Rect2(6,6,w-12,81),Rect2(10,y,260,454),Rect2(w-326,y,316,710),Rect2(6,h-87,w-12,81)]
    for i in plates.size():
        _place_control(plates[i],desk.boxes[i])
        plates[i].material.set_shader_parameter("extent",plates[i].size)
    for i in cards.size():
        _place_control(cards[i],Rect2(26,y+62+i*126,228,116))
        _place_control(lamps[i],Rect2(213,y+65+i*126,36,36))
    _place_control(lamps[3],Rect2(w-809,23,46,46))
    _place_control(lamps[4],Rect2(w-90,y+10,43,43))
    _place_control(tube,Rect2(w-297,y+75,258,308))
    _place_control(counter,Rect2(w-251,14,217,65))
    _place_control(buttons.menu,Rect2(25,h-79,140,65))
    _place_control(buttons.map,Rect2(172,h-79,177,65))
    _place_control(buttons.back,Rect2(360,h-79,174,65))
    for btn in [buttons.wide,buttons.inspect]:
        _place_control(btn,Rect2(545,h-79,176,65))
    _place_control(buttons.stock,Rect2(w-585,h-79,178,65))
    _place_control(buttons.shop,Rect2(w-400,h-79,178,65))
    _place_control(buttons.fit,Rect2(w-216,h-79,190,65))
    desk.queue_redraw()

func enter():
    show()
    if iris:iris.kill()
    feed.self_modulate=Color.BLACK
    iris=create_tween()
    iris.tween_interval(.07)
    iris.tween_property(feed,"self_modulate",Color.WHITE,.16)
    desk.show()
    stage.unobstructed=false
    _resize_feed()
    counter.set_number(ledger.ip,false)
    set_mute(battle.muted)
    _refresh()

func leave():
    if shop and shop.visible:shop.close()
    if stock_open:stock_open=false
    set_process(false)
    tube.set_power(false)
    viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
    room.stop()
    selector.stop()
    hide()

func set_mute(v:bool):
    muted=v
    if shop and shop.visible:shop.sync_keys()
    if muted:
        room.stop()
        selector.stop()
    elif visible and not room.playing:room.play()
    _keys()

func _keys():
    buttons.wide.visible=not stage.wide
    buttons.inspect.visible=stage.wide
    caps.back.sync("结算凭证","",false,not muted)
    caps.map.sync("战区地图","",false,not muted)
    caps.fit.sync("机体装配","",false,not muted)
    caps.menu.sync("主菜单","",false,not muted)
    caps.wide.sync("分队全景","",false,not muted)
    caps.inspect.sync("查看单机","",false,not muted)
    caps.stock.sync("返回检修" if stock_open else "分队仓库","",stock_open,not muted)
    caps.shop.sync("军需采购","",false,not muted)

func _refresh():
    _keys()
    tube.visible=not stock_open
    if not stock_open:
        fit=stage.fits[selected]
        readout.sync("cab","","whole")
        var slots:Dictionary=ledger.fleet[selected].slots
        readout.title=ledger.fleet[selected].name
        readout.rows[1][1]=short_label(slots.armor)
        readout.rows[3]=["状态","可出击" if ledger.ready(selected) else "缺件"]
        readout.queue_redraw()
    tube.set_power(not stock_open and desk.visible)
    desk.queue_redraw()

func short_label(id:String)->String:
    var item=Supply.find(id)
    return item.short_name if item else "缺件"

func open_shop():
    if shop and shop.visible:return
    before_shop=stage.save_view()
    before_shop.selected=selected
    if not shop:
        shop=preload("supply_desk.gd").new()
        add_child(shop)
        shop.setup(self)
    desk.hide()
    tube.set_power(false)
    stage.unobstructed=false
    shop.open()
    battle.page="shop"
    if get_window().has_meta("depot_candidate"):
        var selection=get_window().get_meta("depot_candidate")
        get_window().remove_meta("depot_candidate")
        shop.choose(selection[0],selection[1],true)

func purchase_posted(id:String,quantity:int):
    purchases[id]=purchases.get(id,0)+quantity
    ledger.set_meta("depot_buys",{"sortie":ledger.sorties,"items":purchases})
    _account()
    counter.set_number(ledger.ip,false)

func resume_hangar(stores:bool):
    battle.page="hangar"
    stock_open=stores
    if not before_shop.is_empty():
        selected=shop.unit_index
        stage.restore_view(before_shop)
        if not stage.wide and selected!=before_shop.selected:stage.focus(selected)
        before_shop.clear()
    desk.visible=not stage.unobstructed
    _refresh()

func _inspect():
    select_unit(selected)

func select_unit(index:int):
    if index<0 or index>=cards.size():return
    selected=index
    if not muted:selector.play()
    stage.focus(index)
    _refresh()

func overview():
    stage.overview()
    _keys()
    desk.queue_redraw()

func toggle_stock():
    if not desk.visible:hide_panel()
    stock_open=not stock_open
    _refresh()

func hide_panel():
    desk.visible=not desk.visible
    stage.unobstructed=not desk.visible
    stage.place()
    if desk.visible:_refresh()
    else:tube.set_power(false)

func handle_key(code:int):
    if shop and shop.visible:
        shop.handle_key(code)
        return
    match code:
        KEY_P:open_shop()
        KEY_1,KEY_2,KEY_3:select_unit(code-KEY_1)
        KEY_LEFT:select_unit(wrapi(selected-1,0,cards.size()))
        KEY_RIGHT:select_unit((selected+1)%cards.size())
        KEY_H,KEY_HOME:overview()
        KEY_F:_inspect()
        KEY_I:toggle_stock()
        KEY_TAB:hide_panel()
        KEY_ESCAPE:
            if not desk.visible:hide_panel()
            elif stock_open:toggle_stock()
            elif not stage.wide:overview()

func _gui_input(e:InputEvent):
    if shop and shop.visible:return
    if e is InputEventMouseMotion and (e.button_mask & MOUSE_BUTTON_MASK_RIGHT):
        stage.orbit(e.relative)
        return
    if not e is InputEventMouseButton or not e.pressed:return
    if desk.visible:
        for box in desk.boxes:
            if box.has_point(e.position):return
    match e.button_index:
        MOUSE_BUTTON_LEFT:
            if desk.visible:
                for id in desk.marks:
                    if desk.marks[id].has_point(e.position):
                        select_unit(id)
                        return
            var hit:int=stage.pick(e.position/size)
            if hit>=0:select_unit(hit)
            elif not stage.wide:overview()
        MOUSE_BUTTON_WHEEL_UP:stage.zoom(-1)
        MOUSE_BUTTON_WHEEL_DOWN:stage.zoom(1)
