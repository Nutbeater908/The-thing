extends Control
## Field supply window. Only the explicit purchase key can commit an order.
const Supply=preload("../career/supply.gd")
const Specs=preload("supply_specs.gd")
const Face=preload("../bay/console/instruments/key_face.gd")
const Housing=preload("../battle/plotting/housing.gdshader")
const GROUPS={"weapon_r":"武器","armor":"装甲","cab":"机舱","bed":"底架","L":"机腿"}
const Green=preload("../bay/console/instruments/library/controls/l1-0/module.tscn")
const Amber=preload("../bay/console/instruments/library/controls/l1-1/module.tscn")
var h
var ledger
var stage
var panel=preload("supply_panel.gd").new()
var tube=preload("../bay/console/instruments/library/zs6/display.tscn").instantiate()
var screen=preload("supply_signal.gd").new()
var counter=preload("kit/counter-2/counter.tscn").instantiate()
var ready_lamp=Green.instantiate()
var trial_lamp=Amber.instantiate()
var caps:Dictionary={}
var buttons:Dictionary={}
var cards:Array[Button]=[]
var plates:Array[ColorRect]=[]
const THUMBS={
    "cab":preload("kit/supply_cast_cab.png"),
    "frame":preload("kit/supply_frame.png"),
    "foundry":preload("kit/supply_foundry.png"),
    "b8b_r02":preload("kit/supply_b8b_r02.png")
}
var bank
var slot:="weapon_r"
var id:=""
var original:=false
var quantity:=1
var unit_index:=0
var rows:Array=[]
var entries:Array=[]
var over:=-1
var receipt:Dictionary={}
var error:=""
var selection:Dictionary={}
var from_stores:=false
var stock_open:=false
var tick_delay:=0.
var ticks:=0

func setup(hangar):
    h=hangar
    stage=h.stage
    ledger=h.ledger
    bank=h.battle.bank
    mouse_filter=MOUSE_FILTER_STOP
    set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    panel.host=self
    panel.mouse_filter=MOUSE_FILTER_IGNORE
    panel.texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    add_child(panel)
    panel.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    for i in 4:
        var plate:=ColorRect.new()
        plate.material=ShaderMaterial.new()
        plate.material.shader=Housing
        plate.material.set_shader_parameter("side",[.22,.82,.94,.31][i])
        plate.material.set_shader_parameter("shift",Vector2(173*i,287*i))
        plate.show_behind_parent=true
        _put(plate)
        plates.append(plate)
    for lamp in [ready_lamp,trial_lamp]:
        lamp.interactive=false
        lamp.sound_enabled=false
        lamp.custom_minimum_size=Vector2.ZERO
        _put(lamp)
    _put(counter)
    counter.settled.connect(_counter_stopped)
    tube.raster=Vector2i(364,202)
    tube.look=h.tube.look
    tube.brightness=h.tube.brightness
    _put(tube)
    screen.shop=self
    tube.set_content(screen)
    tube.set_static_image(true)
    for i in ledger.fleet.size():
        _key("unit%d"%i,"b2-1",choose_unit.bind(i))
    for group in GROUPS:
        _key(group,"b2-1",category.bind(group))
    for i in 4:
        var card:=Button.new()
        card.focus_mode=FOCUS_NONE
        card.self_modulate=Color.TRANSPARENT
        card.mouse_default_cursor_shape=CURSOR_POINTING_HAND
        card.pressed.connect(_choose_card.bind(i))
        card.mouse_entered.connect(_hover.bind(i))
        card.mouse_exited.connect(_hover.bind(-1))
        panel.add_child(card)
        cards.append(card)
    _key("left","b2-1",choose_side.bind("L"))
    _key("right","b2-1",choose_side.bind("R"))
    _key("back","b1-1",close)
    _key("map","b1-1",h.battle.theater)
    _key("fit","b2-3",h.battle.refit)
    buttons.map.tooltip_text="返回战区地图   F3"
    buttons.fit.tooltip_text="带所选部件进入装配，按实装核对扣费   F5"
    _key("stock","b2-3",toggle_stock)
    _key("compare","b2-3",compare)
    _key("less","b1-1",change_quantity.bind(-1))
    _key("more","b1-1",change_quantity.bind(1))
    _key("buy","b3-4",buy)
    _key("reorder","b1-1",_new_order)
    buttons.back.tooltip_text="返回原机库视角   Esc"
    buttons.map.tooltip_text="返回战区地图   F3"
    buttons.fit.tooltip_text="带入当前机体和试装型号，未购备件须另行确认   F5"
    buttons.less.tooltip_text="减少一件   −"
    buttons.more.tooltip_text="增加一件   +"
    buttons.reorder.tooltip_text="为同一型号开新单，确认采购时扣款"
    for i in ledger.fleet.size():
        buttons["unit%d"%i].tooltip_text="改用%s对照   %d"%[ledger.fleet[i].name,i+1]
    set_process(false)
    resized.connect(_layout)
    _layout()

func _put(c:Control):
    c.mouse_filter=MOUSE_FILTER_IGNORE
    panel.add_child(c)

func _key(key:String,style:String,on_press:Callable):
    var button:=Button.new()
    button.name=key
    button.focus_mode=FOCUS_NONE
    button.mouse_default_cursor_shape=CURSOR_POINTING_HAND
    button.pressed.connect(on_press)
    panel.add_child(button)
    var face=Face.new()
    button.add_child(face)
    face.attach(button,style,"","")
    buttons[key]=button
    caps[key]=face

func _layout():
    var w:=size.x
    var hgt:=size.y
    var y:=roundf((hgt-710.)*.5)
    panel.boxes=[Rect2(6,6,w-12,81),Rect2(10,y,350,710),Rect2(w-386,y,376,710),Rect2(6,hgt-87,w-12,81)]
    for i in plates.size():
        h._place_control(plates[i],panel.boxes[i])
        plates[i].material.set_shader_parameter("extent",plates[i].size)
    for i in ledger.fleet.size():
        h._place_control(buttons["unit%d"%i],Rect2(320+i*147,16,144,61))
    h._place_control(trial_lamp,Rect2(w-794,24,46,46))
    h._place_control(buttons.compare,Rect2(w-582,16,180,61))
    h._place_control(counter,Rect2(w-251,14,217,65))
    for i in GROUPS.size():
        var key:String=GROUPS.keys()[i]
        var pos:=Rect2(26+i*161,y+57,157,52) if i<2 else Rect2(26+(i-2)*107,y+112,104,50)
        h._place_control(buttons[key],pos)
    _place_side_keys()
    h._place_control(ready_lamp,Rect2(w-83,y+9,41,41))
    h._place_control(tube,Rect2(w-355,y+67,314,174))
    h._place_control(buttons.back,Rect2(26,hgt-79,146,65))
    h._place_control(buttons.map,Rect2(178,hgt-79,148,65))
    h._place_control(buttons.fit,Rect2(332,hgt-79,157,65))
    h._place_control(buttons.less,Rect2(w-495,hgt-74,92,55))
    h._place_control(buttons.more,Rect2(w-323,hgt-74,92,55))
    h._place_control(buttons.buy,Rect2(w-224,hgt-79,198,65))
    h._place_control(buttons.reorder,Rect2(w-449,hgt-76,210,59))
    _place_store_key()
    panel.queue_redraw()

func _place_side_keys():
    var y:=roundf((size.y-710.)*.5)
    var compact:=slot in Supply.MOUNTS and entries.size()>=4
    for i in cards.size():
        h._place_control(cards[i],Rect2(27,y+177+i*(99 if compact else 113),316,94 if compact else 105))
    var top:=y+(575 if compact else 528 if slot in Supply.MOUNTS else 385)
    h._place_control(buttons.left,Rect2(28,top,152,52))
    h._place_control(buttons.right,Rect2(188,top,152,52))

func _place_store_key():
    # Keep the return key under the same pointer. A double click on "return"
    # must never land on a newly uncovered purchase key.
    var primary:=not receipt.is_empty()
    h._place_control(buttons.stock,Rect2(size.x-224 if primary else 495,size.y-79,198 if primary else 154,65))

func open():
    show()
    stock_open=false
    from_stores=h.stock_open
    unit_index=h.selected
    panel.show()
    counter.set_number(ledger.ip,false)
    if id.is_empty():id=_first(slot)
    choose(slot,id,true)
    print("SUPPLY READY  items=",Supply.ids().size(),"  IP=",ledger.ip,"  candidate=",id)

func _first(key:String)->String:
    var choices:=Supply.slot_ids(key)
    var mounted:String=unit().slots[key]
    for code in choices:
        if code!=mounted and ledger.price(code)<=ledger.ip:return code
    return choices[0]

func close(stores:=false):
    if not visible:return
    if stores:
        toggle_stock()
        return
    stock_open=false
    hide()
    tube.set_power(false)
    ticks=0
    set_process(false)
    stage.clear_preview()
    h.resume_hangar(from_stores)

func toggle_stock():
    # Temporarily exchange the technical panel for a ledger. Never rebuild the
    # trial or call choose() here: that would erase the order and reset the lens.
    stock_open=not stock_open
    panel.show()
    tube.visible=not stock_open
    tube.set_power(not stock_open)
    sync_keys()

func unit()->Dictionary:
    return ledger.fleet[unit_index]

func group()->String:
    return "weapon_r" if slot in Supply.MOUNTS else "L" if slot=="R" else slot

func choose_unit(index:int):
    if index<0 or index>=ledger.fleet.size():return
    unit_index=index
    choose(slot,id,true)

func choose_side(side:String):
    if slot in Supply.MOUNTS:
        choose("weapon_l" if side=="L" else "weapon_r",id,true)
    else:choose(side,Supply.Catalog.combat_leg.part_id,true)

func category(key:String):
    if key==group():
        stage.inspect_trial()
        return
    var next:String=selection.get(key,_first(key))
    if key=="weapon_r":key=selection.get("mount",key)
    choose("R" if key=="L" and selection.get("side","L")=="R" else key,next,true)

func _choose_card(index:int):
    if stock_open or index>=entries.size():return
    if entries[index]==id:
        if original:compare()
        return
    if not h.muted:h.selector.play()
    choose(slot,entries[index])

func _hover(index:int):
    over=index
    panel.queue_redraw()

func choose(key:String,part_id:String,force_view:=false):
    if key not in Supply.SLOTS or part_id not in Supply.slot_ids(key):return
    var move:bool=force_view or slot!=key or not stage.trial
    slot=key
    var changed:=id!=part_id
    id=part_id
    selection[group()]=id
    if slot in ["L","R"]:selection.side=slot
    if slot in Supply.MOUNTS:selection.mount=slot
    original=false
    entries=Supply.slot_ids(slot)
    rows=Specs.rows(ledger,unit_index,slot,id)
    if changed or not stage.trial:
        receipt.clear()
        error=""
        quantity=1
    for i in cards.size():cards[i].visible=i<entries.size()
    buttons.left.visible=group() in ["L","weapon_r"]
    buttons.right.visible=buttons.left.visible
    _place_side_keys()
    _preview(move)

func compare():
    original=not original
    _preview(false)

func _preview(reframe:bool):
    stage.preview(unit(),slot,id,original,reframe)
    screen.queue_redraw()
    tube.visible=not stock_open
    tube.set_power(panel.visible and not stock_open)
    sync_keys()

func available()->int:
    var price:int=ledger.price(id)
    if price<=0:return 0
    @warning_ignore("integer_division")
    return mini(ledger.ip/price,ledger.MAX_COUNT-ledger.stock[id])

func change_quantity(step:int):
    if stock_open or receipt or original:return
    quantity=clampi(quantity+step,1,maxi(1,available()))
    error=""
    sync_keys()

func _new_order():
    if stock_open or receipt.is_empty() or counter.moving or available()<1:return
    receipt.clear()
    quantity=1
    if original:compare()
    else:sync_keys()

func buy():
    if stock_open or not visible or not panel.visible or original or buttons.buy.disabled:return
    if receipt:
        _new_order()
        return
    var cost:int=ledger.price(id)*quantity
    var before:int=ledger.stock[id]
    if not ledger.buy(id,quantity):
        error=ledger.error
        sync_keys()
        return
    receipt={"amount":quantity,"cost":cost,"before":before,"after":ledger.stock[id]}
    print("SUPPLY POSTED  item=",id,"  quantity=",quantity,"  cost=",cost,"  IP=",ledger.ip,"  stock=",ledger.stock[id])
    h.purchase_posted(id,quantity)
    counter.set_number(ledger.ip,true)
    if not h.muted:bank.cue("relay_ack")
    tick_delay=.04
    ticks=5
    set_process(true)
    sync_keys()

func _counter_stopped(_amount:int):
    if not visible:return
    if ticks>0 and not h.muted:bank.cue("flap_stop")
    ticks=0
    set_process(false)
    sync_keys()

func _process(dt:float):
    tick_delay-=dt
    if ticks>1 and tick_delay<=0.:
        if not h.muted:bank.cue("flap_tick")
        ticks-=1
        tick_delay=.105

func sync_keys():
    if id.is_empty():return
    var audio:bool=not h.muted
    var paid:=not receipt.is_empty()
    var editing:=not paid and not stock_open
    for i in ledger.fleet.size():
        buttons["unit%d"%i].disabled=stock_open
        caps["unit%d"%i].sync(ledger.fleet[i].name,"",i==unit_index,audio)
    for key in GROUPS:
        buttons[key].disabled=stock_open
        caps[key].sync(GROUPS[key],"",key==group(),audio)
    for c in cards:c.disabled=stock_open
    buttons.left.disabled=stock_open
    buttons.right.disabled=stock_open
    caps.left.sync("左挂" if slot in Supply.MOUNTS else "左腿","",slot in ["L","weapon_l"],audio)
    caps.right.sync("右挂" if slot in Supply.MOUNTS else "右腿","",slot in ["R","weapon_r"],audio)
    caps.back.sync("返回机库","",false,audio)
    caps.map.sync("战区地图","",false,audio)
    caps.fit.sync("机体装配","",false,audio)
    buttons.back.tooltip_text="返回机库" if stock_open else "返回原机库视角   Esc"
    buttons.stock.tooltip_text="返回采购   I / Esc" if stock_open else "暂查分队库存，保留当前订单   I"
    caps.stock.sync("返回采购" if stock_open else ("查看入库" if paid else "分队仓库"),"",stock_open or paid,audio)
    buttons.compare.disabled=stock_open
    buttons.compare.tooltip_text="在现装与试装之间切换   V"
    caps.compare.sync("返回试装" if original else "查看现装","",original,audio)
    var cap:=available()
    for key in ["less","more","buy"]:buttons[key].visible=editing
    buttons.less.disabled=quantity<=1 or original or not editing
    buttons.more.disabled=quantity>=cap or original or not editing
    buttons.buy.disabled=stock_open or original or cap<1 or (counter.moving if paid else quantity>cap)
    buttons.reorder.visible=paid and not stock_open and cap>0
    buttons.reorder.disabled=not paid or stock_open or counter.moving or cap<1
    caps.less.sync("−","",false,audio)
    caps.more.sync("＋","",false,audio)
    caps.reorder.sync("再开一单","",false,audio)
    caps.buy.sync("确认采购","",false,audio)
    _place_store_key()
    ready_lamp.visible=not stock_open
    trial_lamp.set_value(0. if original else 1.)
    ready_lamp.set_value(1. if paid or cap>0 else 0.)
    panel.queue_redraw()

func handle_key(code:int):
    if stock_open:
        if code in [KEY_I,KEY_ESCAPE]:toggle_stock()
        return
    match code:
        KEY_ESCAPE:
            if panel.visible:close()
            else:_toggle_ui()
        KEY_I:toggle_stock()
        KEY_TAB:_toggle_ui()
        KEY_1,KEY_2,KEY_3:choose_unit(code-KEY_1)
        KEY_V:compare()
        KEY_F,KEY_HOME:stage.inspect_trial()
        KEY_UP,KEY_DOWN:
            var offset:=1 if code==KEY_DOWN else -1
            _choose_card(wrapi(entries.find(id)+offset,0,entries.size()))
        KEY_MINUS,KEY_KP_SUBTRACT:change_quantity(-1)
        KEY_EQUAL,KEY_PLUS,KEY_KP_ADD:change_quantity(1)

func _toggle_ui():
    panel.visible=not panel.visible
    tube.set_power(panel.visible)

func _gui_input(e:InputEvent):
    if stock_open:return
    if e is InputEventMouseMotion and (e.button_mask & MOUSE_BUTTON_MASK_RIGHT):
        stage.orbit(e.relative)
    if e is InputEventMouseButton and e.pressed:
        if panel.visible:
            for r in panel.boxes:
                if r.has_point(e.position):return
        if e.button_index==MOUSE_BUTTON_WHEEL_UP:stage.zoom(-1)
        elif e.button_index==MOUSE_BUTTON_WHEEL_DOWN:stage.zoom(1)
