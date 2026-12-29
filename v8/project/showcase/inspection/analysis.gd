extends Control
const Trial=preload("trial.gd")
const Stations=preload("../t2/trial.gd")
const Model=preload("model.gd")
const STATION=preload("res://resources/ui/workstation/workstation_theme.tres")
const PANEL=preload("res://resources/ui/workstation/panel.tres")
const PLATE=preload("res://resources/ui/workstation/nested.tres")
const CARD=preload("res://resources/ui/workstation/tooltip.tres")
const GOLD=Color("edb466")
const WHITE=Color("e3ded2")
const FADE=Color("b9b4a6")
const INK=Color("121416")
const RULE=Color("59564e")
const STOP=Color("ff7756")
const EDGE=Color("ffc34c")
const THROUGH=Color("65d39c")
const BLUE=Color("76bce9")
const NONE=Color("91999c")
const Film=preload("../trace_optics/proof_scope.gd")
const Trail=preload("shot_trail.gd")
const ROW_H=52
const Metal=preload("res://showcase/bay/console/metal.gd")
const Face=preload("res://showcase/bay/console/instruments/key_face.gd")
var caps={}
var housing:Control
var ui
var site
var sim
var controls={}
var configs=[]
var heatmap=true
var trail
var advanced=false
var orbiting=false
var suppress=false
var saved=[]
var left:Rect2
var hint=Rect2()
var key=[]
var offset=0
var capacity=3
const NORMAL=["weapon","ammo","distance","map","multi","clear"]
const DETAILS=["again","back","play","next","seek"]

func setup(parent):
    hide()
    ui=parent
    site=parent.site
    mouse_filter=Control.MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    if site.has_method("active_fit") or site.has_method("refit_station"):
        theme=STATION if site.has_method("refit_station") else site.hud.theme
        housing=Control.new()
        housing.mouse_filter=MOUSE_FILTER_IGNORE
        add_child(housing)
        housing.show_behind_parent=true
        Metal.skin(housing,true)
    for gun in Trial.Catalog.weapons:
        if gun and gun.primary:configs.append(gun)
    # Threat selection is independent of what the inspected hull can carry.
    configs.append(Stations.POD)
    for id in ["weapon","ammo"]:
        var box=OptionButton.new()
        attach(id,box)
        box.fit_to_longest_item=false
        box.get_popup().add_theme_stylebox_override("panel",PLATE)
        if housing:
            var insert:=Metal.box(Color("141e19"),Color("81816e"),2,1)
            insert.content_margin_left=10.
            insert.content_margin_right=6.
            box.add_theme_stylebox_override("normal",insert)
            box.add_theme_color_override("font_color",Color("afe6bf"))
            box.add_theme_color_override("font_hover_color",Color("ffe1af"))
        box.get_popup().add_theme_font_size_override("font_size",16)
        box.get_popup().add_theme_color_override("font_color",WHITE)
    for gun in configs:controls.weapon.add_item(gun.display_name)
    controls.weapon.item_selected.connect(set_weapon)
    controls.ammo.item_selected.connect(set_ammo)
    for id in ["distance","seek"]:
        var slider=HSlider.new()
        attach(id,slider)
        slider.min_value=5 if id=="distance" else 0
        slider.max_value=100 if id=="distance" else 1
        slider.step=1 if id=="distance" else .001
        slider.scrollable=false
        for label in ["slider","grabber_area","grabber_area_highlight"]:
            var style=StyleBoxFlat.new()
            style.bg_color=RULE if label=="slider" else GOLD
            style.content_margin_top=2.
            style.content_margin_bottom=2.
            slider.add_theme_stylebox_override(label,style)
        slider.self_modulate=Color("ffdb9e")
    controls.distance.value_changed.connect(set_meters)
    controls.seek.value_changed.connect(scrub)
    button("body","装甲",set_view.bind(1))
    button("inside","内构",set_view.bind(2))
    button("fit","整机",ui.focus)
    button("clear","重置损伤",reset)
    button("details","详细报告",toggle_details)
    button("exit","返回外观",ui.select_mode.bind(0))
    button("again","回放",replay)
    button("back","上一步",step.bind(-1))
    button("play","暂停",pause_play)
    button("next","下一步",step.bind(1))
    for id in ["map","multi"]:
        var box=Button.new()
        box.toggle_mode=true
        box.alignment=HORIZONTAL_ALIGNMENT_LEFT
        attach(id,box)
        box.text="防护分布图" if id=="map" else "累积毁伤"
        box.add_theme_color_override("font_color",WHITE)
        box.add_theme_color_override("font_pressed_color",GOLD)
        box.add_theme_color_override("font_hover_color",GOLD)
        box.add_theme_color_override("font_hover_pressed_color",GOLD)
        var blank=StyleBoxEmpty.new()
        blank.content_margin_left=28
        for state in ["normal","hover","pressed","hover_pressed"]:
            box.add_theme_stylebox_override(state,blank)
    controls.map.toggled.connect(set_heat)
    controls.multi.toggled.connect(set_mode)
    if housing:
        for id in ["body","inside","fit","clear","details","exit","again","back","play","next"]:
            var cap=Face.new()
            controls[id].add_child(cap)
            cap.attach(controls[id],"b2-1" if id in ["body","inside"] else "b3-1" if id=="exit" else "a1-1",controls[id].text,"")
            caps[id]=cap
    resized.connect(layout)
    layout()

func attach(id,item):
    add_child(item)
    controls[id]=item
    item.focus_mode=FOCUS_NONE
    item.mouse_default_cursor_shape=CURSOR_POINTING_HAND
    item.add_theme_font_size_override("font_size",16)

func button(id,title,callback):
    var b=Button.new()
    b.text=title
    attach(id,b)
    b.pressed.connect(callback)

func place(id,p,w,h=36):
    var c=controls[id]
    c.position=p.round()
    c.size=Vector2(w,h)

func layout():
    left=Rect2(22,roundf((size.y-694.)*.5),288,694)
    if housing:
        housing.position=left.position
        housing.size=left.size
    var p=left.position+Vector2(22,0)
    for i in 3:place(["body","inside","fit"][i],p+Vector2(i*82,63),80,35)
    place("weapon",p+Vector2(0,135),244,38)
    place("ammo",p+Vector2(0,207),244,38)
    place("distance",p+Vector2(0,285),244,24)
    place("map",p+Vector2(0,371),142,32)
    place("multi",p+Vector2(0,449),127,34)
    place("clear",p+Vector2(133,449),111,34)
    place("details",p+Vector2(0,582),244,38)
    place("exit",p+Vector2(0,630),244,39)
    place("seek",p+Vector2(0,485),244,24)
    for i in 3:place(["back","play","next"][i],p+Vector2(i*82,526),80,35)
    place("again",p+Vector2(147,443),97,34)
    key=[]
    queue_redraw()

func start():
    sim=Trial.new(ui.fleet[0],site)
    trail=Trail.new()
    sim.unit.frame.add_child(trail)
    trail.transform=sim.unit.root.transform
    if not site.has_method("refit_station"):
        saved=[site.yaw,site.elevation,site.pivot,site.distance]
        for drawer in site.hud.drawers:site.hud.slide(drawer,false,false)
    else:
        site.study_frame(true)
        var gun=ui.fleet[0].armor.build.weapon
        if gun:sim.weapon=gun
    if ui.return_mode==0 and not site.has_method("active_fit") and not site.has_method("refit_station"):
        site.yaw=PI-.88
        site.elevation=.25
        site.reframe(Vector3(0,1.19,0),13.5,false)
    show()
    ui.cursor=get_viewport().get_mouse_position()
    key=[]
    offset=0
    advanced=false
    heatmap=true
    orbiting=false
    suppress=false
    controls.map.set_pressed_no_signal(ui.mode==1)
    controls.multi.set_pressed_no_signal(false)
    controls.distance.set_value_no_signal(sim.meters)
    # A loaded HE station is a per-mount copy, not the catalog resource.
    var fitted=sim.weapon
    var index=configs.find_custom(func(gun):return gun.part_id==fitted.part_id)
    set_weapon(maxi(0,index),fitted.primary.high_explosive)

func stop():
    hide()
    trail.free()
    trail=null
    sim.close()
    sim.unit.apply(ui.mode)
    sim=null
    if site.has_method("refit_station"):
        site.study_frame(false)
    elif not site.has_method("active_fit"):
        site.yaw=saved[0]
        site.elevation=saved[1]
        site.reframe(saved[2],saved[3],false)
    ui.last_ray=[]
    ui.queue_redraw()

func switch_color(id,on):
    var b=controls[id]
    b.theme_type_variation=&"PrimaryButton" if on else &""
    b.add_theme_color_override("font_color",GOLD if on else WHITE)

func present():
    var m=sim.unit
    var mode=2 if sim.showing() or ui.mode==2 else (1 if heatmap else 0)
    if m.mode!=mode:
        m.apply(mode)
        for ob in sim.hidden:ob.visible=mode==0
        if sim.showing():sim.seek(sim.elapsed)
    trail.present(sim)

func sync():
    sim.heat(heatmap and ui.mode==1)
    controls.map.set_pressed_no_signal(heatmap and ui.mode==1)
    controls.multi.set_pressed_no_signal(sim.cumulative)
    for id in NORMAL:controls[id].visible=not advanced
    for id in DETAILS:controls[id].visible=advanced
    switch_color("body",ui.mode==1)
    switch_color("inside",ui.mode==2)
    controls.details.text="返回射击条件" if advanced else "详细报告与回放"
    switch_color("details",advanced)
    present()
    refresh()

func refresh():
    if advanced:
        var empty=sim.last.is_empty()
        for id in ["back","next","again","play"]:controls[id].disabled=empty
        controls.seek.editable=not empty
        controls.seek.set_value_no_signal(0. if empty else sim.elapsed)
        controls.play.text="暂停" if sim.running else ("播放" if sim.elapsed>=1. else "继续")
    controls.clear.disabled=not sim.shots
    for id in caps:
        caps[id].sync(controls[id].text,"",(id=="body" and ui.mode==1) or (id=="inside" and ui.mode==2),site.sound)
    queue_redraw()

func set_view(which):
    if ui.mode!=which:ui.select_mode(which)
    else:sync()

func toggle_details():
    advanced=not advanced
    offset=0
    sync()

func set_weapon(index,loaded_he=false):
    controls.weapon.select(index)
    sim.weapon=configs[index]
    controls.ammo.clear()
    if sim.weapon==Stations.POD:
        controls.ammo.add_item(sim.weapon.primary.label+"    破甲")
        controls.ammo.add_item(Stations.HE.label+"    高爆")
    else:
        controls.ammo.add_item(sim.weapon.primary.label)
        if sim.weapon.calibration:controls.ammo.add_item(sim.weapon.calibration.label)
    set_ammo(1 if loaded_he and sim.weapon==Stations.POD else 0)

func set_ammo(index):
    controls.ammo.select(index)
    sim.weapon=configs[controls.weapon.selected]
    if sim.weapon==Stations.POD and index==1:
        sim.weapon=Stations.loaded({"R":Stations.POD.part_id,"he_R":true},"R")
    sim.proof=index==1 and sim.weapon.calibration!=null
    controls.distance.max_value=maxf(100.,ceilf(sim.weapon.effective_range(sim.proof)+10.))
    sim.meters=controls.distance.value
    recalc()

func set_meters(v):
    sim.meters=v
    recalc()

func recalc():
    # Editing shot conditions never fires or modifies the previous report.
    sim.finish()
    key=[]
    suppress=false
    if not over(ui.cursor):scan(ui.cursor)
    else:sim.preview({})
    sync()

func set_heat(v):
    heatmap=v
    sim.finish()
    set_view(1)

func set_mode(cumulative):
    if cumulative==sim.cumulative:return
    sim.cumulative=cumulative
    reset()

func reset():
    trail.history.clear()
    sim.clear()
    offset=0
    key=[]
    suppress=false
    sync()

func fire(at):
    # Recast on the click, even if the pointer has not moved since the last shot.
    if not sim.fire(sim.at(site.cam,at)):return
    trail.record(sim,verdict(sim.last))
    suppress=true
    offset=0
    present()
    refresh()

func replay():
    if sim.last.is_empty():return
    sim.replay()
    suppress=true
    offset=0
    present()
    refresh()

func pause_play():
    if sim.last.is_empty():return
    if sim.elapsed>=1.:replay()
    else:sim.running=not sim.running
    refresh()

func scrub(value):
    sim.running=false
    sim.seek(value)
    follow()

func step(dir):
    sim.step(dir)
    follow()

func follow():
    offset=clampi(sim.seen-capacity,0,maxi(0,sim.rows.size()-capacity))
    present()
    refresh()

func over(pt):
    return left.has_point(pt)

func handle(e):
    if e is InputEventKey:
        if not e.pressed or e.echo or e.ctrl_pressed or e.alt_pressed:return true
        match e.keycode:
            KEY_X:set_view(2)
            KEY_Z:set_view(1)
            KEY_ESCAPE:
                if advanced:toggle_details()
                else:ui.select_mode(0)
            KEY_B:replay()
            KEY_SPACE:pause_play()
            KEY_LEFT:step(-1)
            KEY_RIGHT:step(1)
            KEY_F,KEY_HOME,KEY_V,KEY_F5:return false
        return true
    if e is InputEventMouseMotion or e is InputEventMouseButton:
        ui.cursor=e.position
        if e is InputEventMouseMotion:
            orbiting=bool(e.button_mask & (MOUSE_BUTTON_MASK_RIGHT|MOUSE_BUTTON_MASK_MIDDLE))
            if not orbiting and not e.relative.is_zero_approx():suppress=false
        elif e.button_index in [MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_MIDDLE]:
            orbiting=e.pressed and not over(e.position)
        if over(e.position):
            if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
                if advanced:
                    offset=clampi(offset+(1 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1),0,maxi(0,sim.rows.size()-capacity))
                    queue_redraw()
                get_viewport().set_input_as_handled()
            return true
        if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
            if e.pressed and not orbiting:fire(e.position)
            return true
    return false

func scan(at):
    sim.preview(sim.at(site.cam,at))
    queue_redraw()

func _process(dt):
    if not visible:return
    var was=sim.showing()
    if sim.tick(dt):
        if was:
            if not sim.showing():suppress=false
            follow()
        else:queue_redraw()
    var ray=[ui.cursor,site.cam.global_transform,site.cam.fov,size,orbiting,suppress,sim.showing()]
    if ray==key:return
    key=ray
    if over(ui.cursor) or orbiting or suppress:
        sim.preview({})
        queue_redraw()
    else:scan(ui.cursor)

func instrument_font()->Font:
    return site.hud.font if housing and not site.has_method("refit_station") else STATION.default_font

func label(p,text,h=16,c=WHITE,w=-1,alignment=0):
    draw_string(instrument_font(),p.round(),preload("res://content/words.gd").display(text),alignment,w,h,c)

func display(r:Rect2):
    draw_rect(r.grow(1.),Color("797d69"))
    draw_rect(r,Color("0c110f"))
    draw_rect(r.grow(-2.),Color("16231e"))
    draw_line(r.position+Vector2(2,2),r.position+Vector2(r.size.x-2,2),Color("0a0e0c"),2.)
    draw_line(r.end-Vector2(2,2),r.end-Vector2(r.size.x-2,2),Color("44554a"))

func line(a,b,col,width=1.):
    draw_line(a,b,col,width,true)

func bar(p,w):
    line(p,p+Vector2(w,0),RULE)
    line(p+Vector2.DOWN,p+Vector2(w,1),INK)

func pair(p,w,title:String,value:String,color=WHITE,caption_color=FADE):
    var font:=instrument_font()
    var right_size:=17
    var left_size:=16
    var limit:float=w-9.-font.get_string_size(preload("res://content/words.gd").display(value),0,-1,right_size).x
    while left_size>13 and font.get_string_size(preload("res://content/words.gd").display(title),0,-1,left_size).x>limit:left_size-=1
    while right_size>13 and font.get_string_size(preload("res://content/words.gd").display(title),0,-1,left_size).x>limit:
        right_size-=1
        limit=w-9.-font.get_string_size(preload("res://content/words.gd").display(value),0,-1,right_size).x
    label(p,title,left_size,caption_color,maxf(1.,limit))
    label(p,value,right_size,color,w,2)

func stripe(p,w,col):
    draw_rect(Rect2(p,Vector2(w,4)),col)
    for i in range(0,int(w)-3,7):line(p+Vector2(i,4),p+Vector2(i+3,0),INK,2.)

func header(r,title,code):
    if not housing:draw_style_box(PANEL,r)
    var p=r.position+Vector2(23,40)
    label(p,title,19,WHITE)
    label(p,code,14,GOLD,r.size.x-46,2)
    bar(p+Vector2(0,10),r.size.x-46)

func verdict(r):
    if r.result=="超出射程":return NONE
    if r.result=="跳弹" or plate_glance(r):return BLUE
    if r.result=="射流耗尽":return STOP
    if absf(r.pen-r.required)<=Trial.BAND:return EDGE
    return STOP if r.pen<=r.required else THROUGH

func plate_glance(r):
    return r.get("shell_stop",false) and not r.has("jet") and r.shell_angle>=r.bounce_deg

func optic_state(r):
    for e in r.events:
        if e.id!=r.optic:continue
        if e.before==e.after:return "残镜"
        return "镜碎" if e.after>=sim.current.cfg.modules[e.id].points else "镜损"
    return "镜体完好"

func plate_state(r):
    if r.result=="射流耗尽":return r.result
    if plate_glance(r):return "主甲弹开"
    return "主甲截停" if r.get("shell_stop",false) else "主甲击穿"

func stroke(a,b,c,width=2.):
    if a.distance_squared_to(b)<1.:return
    line(a,b,Color("0b1118de"),width+2.)
    line(a,b,c,width)

func reticle(at,c):
    Film.print_at(self,Film.RETICLE,at,Vector2.ONE*38.,c)

func _draw():
    if not visible or not sim:return
    header(left,"防护分析" if not advanced else "命中报告","ARMOR" if not advanced else "SHOT LOG")
    var p=left.position+Vector2(24,0)
    if advanced:draw_details(p)
    else:draw_controls(p)
    bar(p+Vector2(0,570),240)
    hint=Rect2()
    if sim.forecast.is_empty() or over(ui.cursor) or orbiting or suppress:return
    var r=sim.forecast
    var c=verdict(r)
    var at=ui.cursor
    reticle(at,c)
    # While a shell moves, leave room to see it. The next click still fires.
    if sim.showing():return
    var q=at+Vector2(27.,19.)
    var dim=Vector2(209.,182.)
    if q.x+dim.x>size.x-16.:q.x=at.x-dim.x-26.
    if q.y+dim.y>size.y-16.:q.y=at.y-dim.y-18.
    hint=Rect2(q,dim)
    if left.intersects(hint):
        hint.position.x=left.end.x+12.
        if hint.has_point(at):
            hint.position.y=at.y-dim.y-20. if at.y>size.y*.5 else at.y+20.
    draw_style_box(CARD,hint)
    display(hint.grow(-7.))
    p=hint.position+Vector2(17,0)
    label(p+Vector2(0,30),r.zone,17,GOLD,153)
    Metal.lamp(self,p+Vector2(167,24),c)
    bar(p+Vector2(0,40),175)
    if r.has("blast"):
        pair(p+Vector2(0,63),175,"爆风半径","%.1f m"%r.blast.radius)
        pair(p+Vector2(0,86),175,"高爆破板","%.1f mm"%r.pen)
        pair(p+Vector2(0,109),175,"等效阻力","%.1f mm"%r.required)
    elif r.has("optic"):
        pair(p+Vector2(0,63),175,"镜体阻力","%s mm"%String.num(r.nominal,1))
        pair(p+Vector2(0,86),175,"后方装甲",r.get("shell_zone","无"))
        pair(p+Vector2(0,109),175,"总等效","%.1f mm"%r.required)
    else:
        pair(p+Vector2(0,63),175,"名义厚度","%s mm"%String.num(r.nominal,1))
        pair(p+Vector2(0,86),175,"入射角","%.1f°"%r.angle)
        pair(p+Vector2(0,109),175,"等效厚度","%.1f mm"%r.required)
    if r.has("blast"):
        var outer=r.events.filter(func(e):return e.get("kind","")=="blast").size()
        pair(p+Vector2(0,132),175,"外件 / 舱内","%d / %d 件"%[outer,r.events.size()-outer])
    else:pair(p+Vector2(0,132),175,"破甲穿深" if r.has("jet") else "弹丸穿深","%.1f mm"%r.pen)
    bar(p+Vector2(0,141),175)
    draw_rect(Rect2(p+Vector2(0,151),Vector2(4,16)),c)
    var forecast:String=result_text(r)
    var px:=17
    while px>12 and instrument_font().get_string_size(preload("res://content/words.gd").display(forecast),0,-1,px).x>165.:px-=1
    label(p+Vector2(11,166),forecast,px,c,165)

func result_text(r):
    if r.has("blast"):
        if r.blast.breach:return "薄甲击穿 · %d 件"%r.events.size()
        if not r.events.is_empty():return "外件受损 · %d 件"%r.events.size()
        return "爆风受阻"
    if r.has("optic") and not r.events.is_empty():
        return optic_state(r)+" · "+(plate_state(r) if r.has("shell_zone") else "仅命中镜体")
    if r.result=="未击穿":return "无法击穿"
    if r.result in ["构件贯穿","击穿","击穿空舱"]:return "可以击穿"
    return r.result

func lamp(p,on):
    Metal.lamp(self,p+Vector2(8,8),GOLD,on)

func draw_controls(p):
    var w=240.
    label(p+Vector2(0,126),"攻击武器",15,FADE)
    label(p+Vector2(0,198),"弹药类型",15,FADE)
    var ammo=sim.weapon.cartridge(sim.proof)
    var jet=ammo.shaped_charge
    var rule="破甲 / 金属射流" if jet else "跳弹  ≥ %.0f°"%ammo.bounce_deg
    if ammo.high_explosive:rule="爆风半径  %.1f m"%ammo.blast_radius
    label(p+Vector2(0,198),rule,14,FADE,w,2)
    pair(p+Vector2(0,277),w,"射击距离","%d  m"%int(sim.meters),GOLD)
    for i in 21:
        var x=6+i*11.4
        line(p+Vector2(x,310),p+Vector2(x,310+(8 if i%5==0 else 4)),FADE)
    pair(p+Vector2(0,346),w,"高爆破板" if ammo.high_explosive else ("破甲穿深" if jet else "弹丸穿深"),"%.1f  mm"%sim.power(),GOLD)
    bar(p+Vector2(0,359),w)
    lamp(p+Vector2(0,379),heatmap and ui.mode==1)
    lamp(p+Vector2(0,457),sim.cumulative)
    if sim.unit.mode==2:
        label(p+Vector2(0,393),"回放中" if sim.running else "内构",14,FADE,w,2)
        for i in 4:
            var q=p+Vector2(i*61,425)
            draw_rect(Rect2(q-Vector2(0,11),Vector2(11,11)),Color(Model.SWATCH[i]))
            draw_rect(Rect2(q-Vector2(0,11),Vector2(11,11)),FADE,false)
            label(q+Vector2(16,0),Model.STATES[i],14)
    elif heatmap:
        label(p+Vector2(0,393),"临界 ±%.0f mm"%Trial.BAND,14,FADE,w,2)
        for i in range(3 if jet or ammo.high_explosive else 4):
            var q=p+Vector2(i*61,425)
            draw_rect(Rect2(q-Vector2(0,11),Vector2(11,11)),[THROUGH,EDGE,STOP,BLUE][i])
            label(q+Vector2(16,0),["击穿","临界","阻挡","跳弹"][i],14)
    else:label(p+Vector2(0,424),"原始涂装    /    指向装甲查看预判",15,FADE)
    bar(p+Vector2(0,439),w)
    display(Rect2(p+Vector2(-3,496),Vector2(w+6,65)))
    if sim.last.is_empty():
        label(p+Vector2(0,522),"左键试射   ·   右键旋转",15,Color("a4e2be"),w,1)
        label(p+Vector2(0,546),"切换视图保留射击记录",14,FADE,w,1)
    else:
        var r=sim.last
        var a=sim.display
        var t=p+Vector2(13,521)
        var note=r.result
        if r.has("blast"):note="薄甲击穿" if r.blast.breach else ("外件受损" if not r.events.is_empty() else r.result)
        elif r.has("optic") and not r.events.is_empty():
            note=plate_state(r) if r.has("shell_zone") else "仅命中镜体"
        pair(t,w-26,r.zone,note,verdict(r),WHITE)
        pair(t+Vector2(0,24),w-26,a.reason(),"%d 发"%sim.shots if sim.cumulative else "单发",FADE,THROUGH if a.damage.is_empty() else (STOP if a.inactive() else GOLD))

func draw_details(p):
    var w=240.
    if sim.last.is_empty():
        label(p+Vector2(0,158),"等待试射",19,GOLD,w,1)
        label(p+Vector2(0,190),"左键点击任意机体表面",16,FADE,w,1)
        return
    var r=sim.last
    var c=verdict(r)
    display(Rect2(p+Vector2(-7,108),Vector2(w+14,138)))
    pair(p+Vector2(0,130),w,r.source+"   /   "+r.ammo,"%d m"%r.distance,FADE,WHITE)
    if r.has("blast"):
        pair(p+Vector2(0,158),w,r.zone,"薄甲击穿" if r.blast.breach else r.result,c)
        pair(p+Vector2(0,185),w,"爆风半径","%.1f m"%r.blast.radius)
        pair(p+Vector2(0,211),w,"破板  /  等效","%.1f / %.1f mm"%[r.pen,r.required])
    elif r.has("optic"):
        pair(p+Vector2(0,158),w,r.zone,optic_state(r),GOLD)
        var outcome=plate_state(r) if r.has("shell_zone") and not r.events.is_empty() else "未命中"
        pair(p+Vector2(0,185),w,r.get("shell_zone","后方装甲"),outcome if r.has("shell_zone") else "无",c)
        pair(p+Vector2(0,211),w,"镜阻  /  总等效","%s / %.1f mm"%[String.num(r.nominal,1),r.required])
    else:
        pair(p+Vector2(0,158),w,r.zone,r.result,c)
        if r.has("jet"):
            pair(p+Vector2(0,185),w,"入射角 / 射流","%.1f° / %.1f mm"%[r.angle,r.jet.strength])
        else:
            pair(p+Vector2(0,185),w,"入射角  /  跳弹角","%.1f° / %.1f°"%[r.angle,r.bounce_deg])
        pair(p+Vector2(0,211),w,"板厚  /  等效","%s / %.1f mm"%[String.num(r.nominal,1),r.required])
    if r.has("blast"):
        var exterior=r.events.filter(func(e):return e.get("kind","")=="blast").size()
        pair(p+Vector2(0,237),w,"外件  /  舱内","%d / %d 件"%[exterior,r.events.size()-exterior],GOLD)
    else:pair(p+Vector2(0,237),w,"穿深  /  剩余","%.1f / %.1f mm"%[r.pen,r.left],GOLD)
    bar(p+Vector2(0,250),w)
    var n=sim.rows.size()
    label(p+Vector2(0,274),"接触顺序",15,GOLD)
    var legend="余量 mm / 来源" if not sim.arrivals.is_empty() else "剩余穿深  mm"
    label(p+Vector2(0,274),legend if n<=capacity else "滚轮翻阅   %d / %d"%[offset+1,n],14,FADE,w,2)
    if n==0:label(p+Vector2(0,310),"未接触内构",16,FADE)
    for i in range(offset,mini(n,offset+capacity)):
        var row=sim.rows[i]
        var q=p+Vector2(0,300+(i-offset)*ROW_H)
        draw_rect(Rect2(q-Vector2(5,16),Vector2(w+10,46)),Color("151f1bb0"))
        var tint=GOLD if row.kind in ["partition","plate"] else (STOP if row.kind=="module" else WHITE)
        var past=i<sim.seen
        var feature=" · "+row.feature if not row.feature.is_empty() else ""
        if i==sim.seen-1 and sim.showing():draw_rect(Rect2(q-Vector2(4,17),Vector2(248,45)),Color("bd923627"))
        
        var value="%.1f → %.1f"%[row.before,row.after]
        if row.kind in ["fragment","blast"]:
            value="破片" if row.kind=="fragment" else "爆风"
            tint=EDGE
        pair(q,w,row.label+feature,value,tint if past else NONE,WHITE if past else NONE)
        var desc="结构接触"
        if row.kind=="plate":desc=plate_state(r)+"   ·   等效 %.1f mm"%r.shell_required
        if row.kind=="partition":desc="隔板截停" if row.after<=0. else "穿过隔板"
        for event in r.events:
            if event.id!=row.id:continue
            var limit=int(sim.current.cfg.modules[event.id].points)
            desc="完好度   %d → %d / %d"%[limit-event.before,limit-event.after,limit]
            if event.after>=limit:desc+="    "+("失能" if event.id=="HUMAN" else "失效")
        label(q+Vector2(0,21),desc,14,FADE if past else NONE)
    bar(p+Vector2(0,437),w)
    label(p+Vector2(0,466),sim.display.reason(),15,GOLD)
    for i in sim.marks.size():
        var q=p+Vector2(6+228*sim.marks[i],510)
        line(q,q+Vector2(0,6),GOLD if sim.elapsed>=sim.marks[i] else RULE,2.)
