extends Control
const Film=preload("../trace_optics/proof_scope.gd")
const Model=preload("model.gd")
const Face=preload("../bay/console/instruments/key_face.gd")
const Metal=preload("../bay/console/metal.gd")
const LEGENDS={1:"Z",2:"X",3:"F5",4:"Tab",5:"I",6:"F",7:"I",8:"P",9:"F6",10:"F4"}
const STATION=preload("res://resources/ui/workstation/workstation_theme.tres")
const PLATE=preload("res://resources/ui/workstation/nested.tres")
const CARD=preload("res://resources/ui/workstation/tooltip.tres")
const INK=Color("131313")
const WHITE=Color("e3ded2")
const MUTED=Color("bbb4a6")
const GOLD=Color("edb466")
const DIVIDER=Color("5c5549")
const NAMES=["外观","装甲  Z","内构  X"]
var site
var bay=false
var art={}
var cache={}
var fleet=[]
var mode=0
var inspecting=false
var actor=0
var cursor=Vector2.ZERO
var pick={}
var layers=[]
var depth=0
var target=Vector3.ZERO
var yaw=.72
var elevation=.28
var distance=3.85
var restored={}
var buttons={}
var key_faces:Dictionary={}
var was_open=false
var last_ray=[]
var last_time=0
var saved_bay=[]
var visible_mode=-1
var lock_point=Vector2.ZERO
var hud_layer
var after_inspect=0
var show_path=true
var analysis
var return_mode=0

func setup(owner_node,workshop):
    site=owner_node
    bay=workshop
    theme=STATION
    hud_layer=CanvasLayer.new()
    hud_layer.layer=20
    site.add_child(hud_layer)
    hud_layer.add_child(self)
    mouse_filter=Control.MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    if bay:
        Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
        DisplayServer.window_set_title("THE THING   /   装配台    ·    受弹分析 V8")
    else:
        site.cannon.field.xray=false
        actor=site.cannon.field.sandbox.inspection_index()
    cursor=size*.5
    for i in 3:
        add_button(i,NAMES[i],104,select_mode.bind(i))
    add_button(3,"靶场   F5" if bay else "装配台   F5",120,change_site)
    add_button(4,"换机   Tab",116,next_actor)
    add_button(5,"继续   I",96,toggle_inspect)
    add_button(6,"整机   F",102,focus)
    add_button(7,"暂停检查   I",144,toggle_inspect)
    if bay:
        analysis=preload("analysis.gd").new()
        add_child(analysis)
        analysis.setup(self)
        add_button(9,"独立战斗   F6",149,open_battle)
        add_button(10,"整备基地   F4",140,open_base)
        add_button(8,"受弹分析   P",144,toggle_analysis)
    if bay and not site.has_method("active_fit") and not site.has_method("refit_station") and get_window().has_meta("bay_state"):
        site.fit.state=get_window().get_meta("bay_state").duplicate(true)
        site.fit.reinforced=get_window().get_meta("front_pack",true)
        site.refresh()
        site.home(false)
    layout_bar()
    resized.connect(view_resized)
    if bay and "--analysis" in OS.get_cmdline_user_args() and not get_window().has_meta("direct_analysis"):
        get_window().set_meta("direct_analysis",true)
        toggle_analysis.call_deferred()

func view_resized():
    last_ray.clear()
    if bay or inspecting or not site.captured:
        cursor=get_viewport().get_mouse_position()
    layout_bar()

func add_button(k,caption,w,callback):
    var b=Button.new()
    b.text=caption
    b.custom_minimum_size=Vector2(w,38)
    b.size=b.custom_minimum_size
    b.focus_mode=Control.FOCUS_NONE
    b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
    b.add_theme_font_size_override("font_size",16)
    b.pressed.connect(callback)
    buttons[k]=b
    add_child(b)

func layout_bar():
    var pause=not bay and not site.captured
    var display=bay or inspecting or pause
    var keys=[0,1,2]
    if bay and (analysis.visible or mode==0 or site.has_method("active_fit")):keys=[]
    elif bay:keys.append_array([8,6,3,9])
    elif inspecting:keys.append_array([4,6,3,5])
    # The range controller owns the two mouse-unlocked actions. Keep the
    # original commands here for legacy scenes without a console.
    elif pause and site.sandbox_panel:keys=[]
    else:keys=[7,3]
    var total=-6.
    for i in keys:total+=buttons[i].size.x+6.
    var xx=round((size.x-total)/2.)
    var yy=22
    if not bay and not inspecting:yy=88
    for k in buttons:buttons[k].visible=display and k in keys
    for k in keys:
        var b=buttons[k]
        b.position=Vector2(xx,yy)
        xx+=b.size.x+6.
        var on=k==9 or k==mode or (k==8 and analysis.visible)
        var label:String=b.text.get_slice("  ",0).strip_edges()
        var legend:String=LEGENDS.get(k,"")
        if not key_faces.has(k):
            var key:=Face.new()
            b.add_child(key)
            key.attach(b,"b2-1" if k<3 else "a1-1",label,legend)
            key_faces[k]=key
        key_faces[k].sync(label,legend,on,true)
    was_open=pause
    visible_mode=mode
    queue_redraw()

func open_base():
    if not bay or analysis.visible:return
    if get_window().has_meta("sandbox_from_title"):
        get_window().remove_meta("sandbox_from_title")
        get_tree().change_scene_to_file("res://showcase/career/start.tscn")
        return
    get_window().set_meta("bay_state",site.fit.state.duplicate(true))
    get_window().set_meta("front_pack",site.fit.reinforced)
    get_tree().change_scene_to_file("res://showcase/career/base.tscn")

func open_battle():
    if not bay or analysis.visible:return
    get_window().set_meta("bay_state",site.fit.state.duplicate(true))
    get_window().set_meta("front_pack",site.fit.reinforced)
    get_tree().change_scene_to_file("res://showcase/battle/battle.tscn")

func change_site():
    if bay:
        get_window().set_meta("bay_state",site.fit.state.duplicate(true))
        get_window().set_meta("front_pack",site.fit.reinforced)
        get_tree().change_scene_to_file("res://showcase/mill/mill.tscn")
    else:
        site._capture(false)
        var trial=preload("res://showcase/t2/trial.gd")
        get_tree().change_scene_to_file(trial.BAY if trial.equipped(get_window()) else "res://showcase/bay/bay.tscn")

func invalidate_bay():
    if not bay or fleet.is_empty():return
    drop_fleet()
    if mode!=0:populate.call_deferred()

func toggle_analysis():
    if not bay:return
    if analysis.visible:
        analysis.stop()
        select_mode(return_mode)
    else:
        return_mode=mode
        if not mode:select_mode(1)
        if fleet.is_empty():populate()
        clear_pick()
        analysis.start()
    layout_bar()

func drop_fleet():
    if bay and analysis.visible:
        analysis.stop()
        layout_bar()
    clear_pick()
    for unit in fleet:
        unit.apply(0)
        unit.root.free()
    fleet.clear()
    last_ray.clear()

func populate():
    if not fleet.is_empty():return
    if art.is_empty():art=Model.load_art()
    if bay:
        cache.merge(site.parts.picks)
        var unit=Model.new()
        unit.workshop(site,art,cache)
        fleet.append(unit)
    else:
        var f=site.cannon.field
        var unit=Model.new()
        unit.battle(site.rig,f.pilot_parts,art,cache,"本机",4)
        fleet.append(unit)
        for i in f.walkers.size():
            var t=f.walkers[i]
            var bot=t.wreck if t.wreck else t.node
            var rival=Model.new()
            rival.battle(bot,bot.surfaces,art,cache,f.sandbox.title(t),1)
            fleet.append(rival)
    for machine in fleet:machine.apply(mode)
    queue_redraw()

func select_mode(next):
    if mode==next:return
    if bay and not next and analysis.visible:analysis.stop()
    clear_pick()
    if bay:
        if next!=0 and mode==0:
            if site.holding!="" or not site.pending.is_empty() or site.hud.details!="":site.cancel()
            saved_bay=[site.yaw,site.elevation,site.pivot,site.distance,site.hud.hidden_view]
            if not site.hud.hidden_view:site.hud.toggle_view()
            if not site.has_method("active_fit"):
                site.yaw=.48
                site.elevation=.29
                site.reframe(Vector3(.23,1.26,0),8.95,false)
        elif next==0 and not saved_bay.is_empty():
            if not saved_bay[4] and site.hud.hidden_view:site.hud.toggle_view()
            if not site.has_method("active_fit"):
                site.yaw=saved_bay[0]
                site.elevation=saved_bay[1]
                site.reframe(saved_bay[2],saved_bay[3],false)
            saved_bay.clear()
    else:site.cannon.field.xray=next==2
    mode=next
    if mode:populate()
    for m in fleet:m.apply(mode)
    if bay and analysis.visible:analysis.sync()
    layout_bar()
    queue_redraw()

func toggle_inspect():
    if bay or site.full_map or site.view==2:return
    if inspecting:
        clear_pick()
        inspecting=false
        site.cam.global_transform=restored.cam
        site.cam.set_perspective(restored.fov,restored.near,restored.far)
        site.cam.cull_mask=restored.mask
        site.cannon.overlay.visible=restored.overlay
        site.cannon.optics.visible=restored.optics
        site._capture(restored.capture and (get_window().has_focus() or "--audit" in OS.get_cmdline_user_args()))
        select_mode(after_inspect)
        site._frame()
    else:
        populate()
        after_inspect=mode
        actor=site.cannon.field.sandbox.inspection_index()
        inspecting=true
        restored={"capture":site.captured,"mask":site.cam.cull_mask,"fov":site.cam.fov,"near":site.cam.near,"far":site.cam.far,"cam":site.cam.global_transform,"overlay":site.cannon.overlay.visible,"optics":site.cannon.optics.visible}
        site._capture(false)
        site.cannon.overlay.hide()
        site.cannon.optics.hide()
        site.cannon.field.pause_wrecks(true)
        site.cam.set_cull_mask_value(3,true)
        site.cannon.sync_visuals(site.cannon.shadows)
        select_mode(mode if mode else 2)
        reframe()
    layout_bar()
    queue_redraw()

func next_actor():
    actor=(actor+1)%fleet.size()
    reframe()

func reframe():
    clear_pick()
    distance=3.96
    target=Vector3(.10,.59,0)
    elevation=.27
    yaw=2.72
    orbit()

func focus():
    if bay:
        if site.distance<14.:site.reframe(site.WHOLE,site.WHOLE_DISTANCE,false)
        else:site.reframe(Vector3(.23,1.26,0),8.95,false)
    elif inspecting:
        if distance<6.:
            distance=10.6
            target=Vector3(0,-1.06,0)
            orbit()
        else:reframe()

func orbit():
    var base=fleet[actor].frame.global_transform
    if not bay and actor>0 and site.cannon.field.walkers[actor-1].wreck:
        base=Transform3D(Basis.IDENTITY,base*Vector3(0,.38,0)-Vector3.UP*.59)
    var forward=Vector3(sin(yaw)*cos(elevation),sin(elevation),cos(yaw)*cos(elevation))
    site.cam.set_perspective(36.,.04,420.)
    site.cam.global_position=base*(target+forward*distance)
    site.cam.look_at(base*target,Vector3.UP)
    last_ray=[]

func over_bar(pos):
    for b in buttons.values():
        if b.visible and b.get_global_rect().has_point(pos):return true
    return false

func handle(e):
    if bay and site.hud.search.has_focus():return false
    if bay and e is InputEventKey and e.pressed and not e.echo and not e.ctrl_pressed and not e.alt_pressed and site.has_method("active_fit") and e.keycode in [KEY_P,KEY_Z,KEY_X]:
        if not mode:site.hud.nav(2 if e.keycode==KEY_X else 1)
        elif e.keycode==KEY_P:select_mode(0)
        else:select_mode(2 if e.keycode==KEY_X else 1)
        return true
    if bay and e is InputEventKey and e.keycode==KEY_P and e.pressed and not e.echo and not e.ctrl_pressed and not e.alt_pressed:
        toggle_analysis()
        return true
    if bay and analysis.visible and analysis.handle(e):return true
    if e is InputEventKey and e.pressed and not e.echo and not e.ctrl_pressed and not e.alt_pressed:
        if bay and e.keycode==KEY_F4:
            open_base()
            return true
        if bay and e.keycode==KEY_F6:
            open_battle()
            return true
        if e.keycode==KEY_F5:
            change_site()
            return true
        if not bay and (site.full_map or site.view==2):return false
        if e.keycode in [KEY_X,KEY_Z] and not e.ctrl_pressed:
            var choice=1 if e.keycode==KEY_Z else 2
            select_mode(0 if mode==choice else choice)
            return true
        if not bay and e.keycode==KEY_I:
            toggle_inspect()
            return true
        if inspecting:
            if e.keycode in [KEY_ESCAPE,KEY_SPACE]:toggle_inspect()
            elif e.keycode==KEY_TAB:next_actor()
            elif e.keycode==KEY_B:show_path=not show_path
            elif e.keycode==KEY_F:focus()
            elif e.keycode==KEY_HOME:reframe()
            return true
        if bay and mode:
            if e.keycode in [KEY_ESCAPE,KEY_TAB]:select_mode(0)
            elif e.keycode==KEY_F:focus()
            elif e.keycode==KEY_HOME:site.reframe(Vector3(.23,1.26,0),8.95,false)
            elif e.keycode==KEY_V:site.study_view(site.view_index+1)
            return true
    if e is InputEventMouseMotion or e is InputEventMouseButton:
        cursor=e.position
        if cursor.distance_to(lock_point)>9.:depth=0
        if over_bar(cursor):return true
        if e is InputEventMouseButton and e.pressed and mode!=0 and (bay or not site.captured):
            if e.button_index==MOUSE_BUTTON_LEFT:
                scan(cursor,true)
                return true
        if inspecting:
            if e is InputEventMouseMotion:
                if e.button_mask&MOUSE_BUTTON_MASK_RIGHT:
                    yaw-=e.relative.x*.008
                    elevation=clampf(elevation+e.relative.y*.007,-1.49,1.49)
                    orbit()
                elif e.button_mask&MOUSE_BUTTON_MASK_MIDDLE:
                    target+=fleet[actor].frame.global_basis.inverse()*site.cam.global_basis*Vector3(-e.relative.x,e.relative.y,0)*distance*.0008
                    orbit()
            if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
                distance=clampf(distance*(.88 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1.13636),1.62,15.)
                orbit()
            return true
        if bay and mode and e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:return true
    return inspecting

func clear_pick():
    if not pick.is_empty() and is_instance_valid(pick.model.frame):pick.model.highlight("",-2)
    depth=0
    layers=[]
    pick={}
    last_ray=[]

func scan(at,cycle=false):
    if not mode or over_bar(at) or (bay and not site.has_method("refit_station") and site.hud.over_panel(at)):
        clear_pick()
        return
    var candidates=[]
    for m in fleet:m.trace(site.cam,at,candidates)
    if candidates.is_empty():
        clear_pick()
        return
    candidates.sort_custom(func(a,b):return a.dist<b.dist)
    if not bay:
        var src=site.cam.project_ray_origin(at)
        var wall=site.cannon.field.scenery(src,site.cam.project_ray_normal(at),candidates[0].dist)
        if wall.hit:
            clear_pick()
            return
    var first=candidates[0].model
    var unique={}
    var main=[]
    var support=[]
    for row in candidates:
        if row.model!=first or unique.has(row.id):continue
        unique[row.id]=true
        if mode==2 and row.id in ["BULK","LINL","LINR","RACK","CONTROL","POWER","CONTROL_LOOM","DRIVE_TERMS","PLUMB"]:support.append(row)
        else:main.append(row)
    var all=main+support
    var which=0
    if not pick.is_empty() and first==pick.model and (cycle or depth>0):
        for i in all.size():
            if all[i].id==pick.id:which=(i+int(cycle))%all.size()
    if not pick.is_empty() and pick.model!=first:pick.model.highlight("",-2)
    layers=all
    depth=which
    pick=layers[depth]
    if cycle:lock_point=at
    first.highlight(pick.id,pick.idx,depth>0)
    queue_redraw()

func _process(_dt):
    if not bay and site.captured==was_open:layout_bar()
    if not bay and (site.hidden or site.full_map or site.view==2) and not inspecting:
        hide()
        return
    show()
    if bay and analysis.visible:return
    if not mode:
        if bay and visible_mode!=mode:layout_bar()
        return
    for unit in fleet:unit.update_damage()
    var live=not bay and not inspecting and site.captured
    var at=size*.5 if live else cursor
    var key=[at,site.cam.global_transform,site.cam.fov]
    if (not live and key!=last_ray) or (live and Time.get_ticks_msec()-last_time>=50):
        last_time=Time.get_ticks_msec()
        scan(at)
        last_ray=key
        queue_redraw()
    if not bay:queue_redraw()

func display_title(unit)->String:
    # The sandbox already prefixes heavy targets. Suppress the model suffix
    # supplied by the shared assembly inspector only in that case.
    var title:String=unit.title
    return title.trim_suffix("   /   T2") if title.begins_with("T2 ") else title

func panel(r):
    draw_style_box(CARD if r.size.y>72 else PLATE,r)
    if r.size.y>72:
        draw_rect(r.grow(-7.),Color("101d19df"))
        draw_rect(r.grow(-7.),Color("59695b"),false)
        draw_line(r.position+Vector2(11,10),r.position+Vector2(32,10),GOLD,1.)

func caption(p,t,sz,col,align=0,width=-1):
    draw_string(STATION.default_font,p.round(),preload("res://content/words.gd").display(t),align,width,sz,col)

func _draw():
    if bay and (analysis.visible or (mode and fleet.is_empty())):return
    var active=bay or inspecting
    if active and mode:
        var y=size.y-63.
        var xx=size.x*.5
        panel(Rect2(xx-338,y,676,45))
        if mode==1:
            caption(Vector2(xx-320,y+29),"板厚  mm",16,GOLD)
            var values=[]
            var armor=fleet[actor if inspecting else 0].armor
            for id in Model.Interior.OPTICS:
                var cost=armor.optic_mm(id)
                if not values.has(cost):values.append(cost)
            var zones=["gun","feed","base"]
            for plate in armor.cfg.plates:
                if not zones.has(plate.zone):zones.append(plate.zone)
            for part in ["hip","leg"]:
                for side in ["L","R"]:zones.append(armor.leg_zone(part,side))
            for zone in zones:
                if zone in ["gun","feed"] and not armor.equipped:continue
                var mm=armor.cfg.mm[zone]
                if not values.has(mm):values.append(mm)
            values.sort()
            # Measure the real plate labels, including any fractional thicknesses.
            var widths=[]
            var labels=[]
            var total=0.
            for mm in values:
                var item=String.num(mm,1)
                var width=STATION.default_font.get_string_size(preload("res://content/words.gd").display(item),HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+26.
                widths.append(width)
                labels.append(item)
                total+=width
            var scale_factor=minf(1.,(373. if values.size()<=10 else 538.)/total)
            var x=xx-222.
            for i in values.size():
                draw_rect(Rect2(x,y+22.-7.*scale_factor,14.*scale_factor,14.*scale_factor),Model.paint(values[i]))
                caption(Vector2(x+19.*scale_factor,y+28),labels[i],floori(16*scale_factor),WHITE)
                x+=scale_factor*widths[i]
            if values.size()<=10:caption(Vector2(xx+164,y+29),"左键切换遮挡层",16,MUTED)
        else:
            for i in 4:
                var x=xx-315+i*92
                draw_rect(Rect2(x,y+15,16,16),Color(Model.SWATCH[i]))
                draw_rect(Rect2(x,y+15,16,16),Color("839ca1"),false)
                caption(Vector2(x+24,y+29),Model.STATES[i],16,WHITE)
            caption(Vector2(xx+70,y+29),"悬停查看   ·   左键切换遮挡层",16,MUTED)
    if inspecting:
        panel(Rect2(22,22,269,40))
        Metal.lamp(self,Vector2(43,42),GOLD)
        caption(Vector2(61,48),"暂停检查",16,MUTED)
        caption(Vector2(132,48),display_title(fleet[actor]),17,GOLD,2,142)
        panel(Rect2(size.x-305,22,282,40))
        caption(Vector2(size.x-290,48),"右键旋转   中键平移   滚轮缩放",16,WHITE)
    if inspecting and mode==2:
        draw_trace()
    if not pick.is_empty() and mode and (active or site.captured):
        tooltip()

# Replay only the part of the shot actually traversed. All contacts follow the
# neutral Frame while orbiting or switching between inspected machines.
func draw_trace():
    var unit=fleet[actor]
    var r:Dictionary=unit.armor.last
    if not r.has("segment_end"):return
    var p=Vector2(22,73)
    var rows=r.contacts.size()
    panel(Rect2(p,Vector2(212,42+(34*maxi(rows,1) if show_path else 0))))
    caption(p+Vector2(15,27),"命中路径",16,GOLD)
    caption(p+Vector2(12,26),"B  收起" if show_path else "B  展开",14,MUTED,2,184)
    if not show_path:return
    if not rows:caption(p+Vector2(14,60),"未接触内构",16,WHITE)
    var points=[r.entry]
    for i in rows:
        var hit=r.contacts[i]
        var color=RED_HIT if hit.kind=="module" else (GOLD if hit.kind in ["partition","plate"] else MUTED)
        var label=hit.label
        if hit.kind=="plate":label+=" · "+("截停" if hit.after<=0. else "穿透")
        if hit.feature!="":label+=" · "+hit.feature
        var pos=p+Vector2(26,54+i*34)
        draw_rect(Rect2(pos+Vector2(-13,-8),Vector2(2,16)),color)
        caption(pos+Vector2(-9,5),"%02d"%(i+1),13,color,1,22)
        var font_size:=16
        while font_size>12 and STATION.default_font.get_string_size(preload("res://content/words.gd").display(label),0,-1,font_size).x>151.:font_size-=1
        caption(pos+Vector2(19,6),label,font_size,WHITE,0,151)
        points.append(hit.point)
    points.append(r.segment_end)
    var projected=[]
    for q in points:
        var w=unit.frame.to_global(q)
        if site.cam.is_position_behind(w):return
        projected.append(site.cam.unproject_position(w))
    var source=projected.front()
    var dest=projected.back()
    if r.has("jet"):
        var prev:Vector2=source
        var intensity:=1.
        for mark in r.jet.samples:
            var next:Vector2=site.cam.unproject_position(unit.frame.to_global(mark.point))
            Film.streak(self,Film.JET,prev,next,10.+10.*intensity,.9)
            prev=next
            intensity=mark.remaining
    else:Film.streak(self,Film.TRACER,source,dest,11.,.94)
    Film.print_at(self,Film.SCAR,source,Vector2.ONE*26.,Color.WHITE)
    var used=[]
    var side=(dest-source).normalized().orthogonal()
    if side.is_zero_approx():side=Vector2.UP
    for i in rows:
        var hit=r.contacts[i]
        var color=RED_HIT if hit.kind=="module" else (GOLD if hit.kind in ["partition","plate"] else MUTED)
        var pos=projected[i+1]
        var badge=pos+side*(1 if i%2==0 else -1)*26.
        # Keep actual contact points fixed even in an end-on view.
        for j in 2*rows+1:
            var overlap=false
            for mark in used:
                if badge.distance_to(mark)<28:
                    overlap=true
                    break
            if not overlap:break
            badge=pos+side*(1 if j%2==0 else -1)*(26.+ceilf((j+1)*.5)*28.)
        used.append(badge)
        var stalk=badge+(pos-badge).normalized()*10.
        draw_line(pos,stalk,Color(INK,.77),2.5,true)
        draw_line(pos,stalk,Color(color,.92),1.,true)
        Film.print_at(self,Film.INDEX,pos,Vector2.ONE*13.,color)
        var cell:=Rect2(badge-Vector2(12,9),Vector2(24,18))
        draw_rect(cell,Color(INK,.84))
        draw_rect(Rect2(cell.position,Vector2(2,18)),color)
        caption(badge+Vector2(-10,5),"%02d"%(i+1),13,color,1,21)

const RED_HIT=Color("ff896c")

func tooltip():
    var inspectable=bay or not site.captured
    var pt=cursor+Vector2(22,22) if inspectable else size*.5+Vector2(88,50)
    var wide=302
    var high=148 if mode==1 else 154
    if pt.x+wide>size.x-12:pt.x-=wide+44
    if pt.y+high>size.y-74:pt.y-=high+46
    pt=pt.clamp(Vector2(10,72),size-Vector2(wide+10,high+72)).round()
    if inspecting and mode==2 and fleet[actor].armor.last.has("segment_end") and pt.x<242:
        pt.x=242
    var id=pick.id
    var a=pick.model.armor
    var offset=pt+Vector2(16,3)
    var tag=display_title(pick.model)
    if mode==1:
        panel(Rect2(pt,Vector2(wide,high)))
        var title_limit:=260.-STATION.default_font.get_string_size(preload("res://content/words.gd").display(tag),0,-1,14).x
        var title_size:=19
        while title_size>12 and STATION.default_font.get_string_size(preload("res://content/words.gd").display(pick.label),0,-1,title_size).x>title_limit:title_size-=1
        caption(offset+Vector2(0,28),pick.label,title_size,GOLD,0,title_limit)
        caption(offset+Vector2(0,28),tag,14,MUTED,2,270)
        draw_line(offset+Vector2(0,39),offset+Vector2(270,39),DIVIDER)
        for i in 3:
            var val=[("%s mm"%String.num(pick.mm,1)),("%.1f°   /   %.1f°"%[pick.slope,pick.angle]),("%.1f mm"%pick.los)][i]
            var p=offset+Vector2(0,66+i*29)
            var title=["名义板厚","倾角  /  入射角","视线等效厚度"][i]
            if pick.has("optic"):
                title=["残镜阻力" if a.broken(pick.optic) else "镜体阻力","后方装甲","合计等效厚度"][i]
                if i==1:val="无" if pick.shell=="" else pick.shell
            caption(p,title,16,MUTED)
            caption(p,val,17,GOLD if i==2 else WHITE,2,270)
    else:
        var grade=pick.model.state(id)
        var col=Color(Model.SWATCH[grade]) if grade in [0,1,2] else MUTED
        var title=Model.LABELS.get(id,[id,""])
        if a.cfg.modules.has(id):
            var module=a.cfg.modules[id]
            title=[module.title,module.description]
        if id in ["GUN","GUN_L"]:
            var gun=a.build.weapons.get("L" if id=="GUN_L" else "R")
            if gun:title=[("左挂 " if id=="GUN_L" else "右挂 ")+gun.short_name,gun.description]
        panel(Rect2(pt,Vector2(wide,high)))
        var label=title[0]
        if pick.get("feature","")!="":label+=" · "+pick.feature
        var counter=tag+"   ·   "+str(depth+1)+"/"+str(layers.size())
        var font=STATION.default_font
        var available=262.-font.get_string_size(preload("res://content/words.gd").display(counter),0,-1,14).x
        var point_size=19
        while point_size>12 and font.get_string_size(preload("res://content/words.gd").display(label),0,-1,point_size).x>available:point_size-=1
        caption(offset+Vector2(0,28),label,point_size,GOLD,0,available)
        caption(offset+Vector2(0,28),counter,14,MUTED,2,270)
        var body_size=15
        while body_size>12 and font.get_multiline_string_size(preload("res://content/words.gd").display(title[1]),0,270,body_size).y>46.:body_size-=1
        draw_multiline_string(font,(offset+Vector2(0,54)).round(),preload("res://content/words.gd").display(title[1]),0,270,body_size,2,WHITE)
        offset.y+=24.
        draw_line(offset+Vector2(0,68),offset+Vector2(270,68),DIVIDER)
        if grade>=0:
            var limit=int(a.cfg.modules[id].points)
            var remaining=limit-int(a.damage.get(id,0))
            var status=Model.STATES[grade]
            if grade==3 and id=="HUMAN":status="失能"
            caption(offset+Vector2(0,96),status+"   ·   完好度",16,col)
            caption(offset+Vector2(0,96),str(roundi(remaining*100./limit))+" %",17,WHITE,2,270)
            draw_rect(Rect2(offset+Vector2(0,106),Vector2(270,4)),DIVIDER)
            draw_rect(Rect2(offset+Vector2(0,106),Vector2(270.*remaining/limit,4)),col)
        else:
            caption(offset+Vector2(0,99),("隔板阻力   %s mm"%String.num(a.cfg.mm[id],1)) if a.cfg.mm.has(id) else "结构件   ·   无独立损伤",16,MUTED)
            caption(offset+Vector2(0,99),id,14,MUTED,2,270)

