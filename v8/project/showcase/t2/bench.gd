extends Node3D
## Use the same rig and real station scenes as the range. Only the outer
## turntable is scaled, to convert metres to the existing bay's units.
const Trial=preload("trial.gd")
const Stage=preload("../bay/foundry/stage.gd")
const BayFit=preload("../bay/fit.gd")
const Face=preload("res://showcase/bay/console/instruments/arena_panel.gd")
@onready var hall=$Shop.stage
@onready var table:Node3D=$Suspended
@onready var cam:Camera3D=$Camera
@onready var hud=$Layer/HUD
var nodes:Dictionary={}
var marks:Dictionary={}
var preview:Dictionary={}
var parts=preload("bay_parts.gd").new()
# Keep paint in the same undo history as the outfit. No draft metadata goes
# into a combat build or the campaign's equipment ledger.
class WorkPlan:
    var changes=BayFit.new()
    var state:Dictionary:
        get:return changes.state.kit
    var paint:Dictionary:
        get:return changes.state.paint
    var past:Array:
        get:return changes.past
    var future:Array:
        get:return changes.future

    func _init(kit:Dictionary,colours:Dictionary):
        changes.state={"kit":kit.duplicate(true),"paint":colours.duplicate()}

    func record(kit:Dictionary,colours:Dictionary):
        if state!=kit or paint!=colours:changes.record({"kit":kit,"paint":colours})

    func step(back:bool)->bool:
        return changes.step(back)

var fit:WorkPlan
var paints:Dictionary={}
var committed_model:=""
var slot_menu=preload("res://showcase/bay/console/instruments/slot_menu.gd").new()
var pending_action:=""
var pending_callback:=Callable()
var previous_quit:=true
var dragging_camera:=0
var history_by_model:Dictionary={}
var selected:=""
var hovered:=""
var holding:=""
var labels_held:=false
var paired:=false
var pending:Array=[]
var instant:=false
var note:=""
var note_time:=0.
var down:=Vector2.INF
var selection:Dictionary
var mounts:Dictionary={}
var rig
var sweep:=false
var elapsed:=0.
var yaw:=.80
var elevation:=.195
var radius:=12.05
var default_view:=true
var focus:=Vector3(.62,Stage.BED_TOP+2.25,0.)
var leaving:=false
const Wardrobe=preload("../livery/wardrobe.gd")
var finishes=Wardrobe.new()
var outfits:Dictionary={}
var inspect_ui=preload("station_view.gd").new()
var inspecting:=false
var sound:=true
var analysis_active:=false
var outfit_build
const Armor=preload("../combat/armor.gd")

func draft_for(model:String)->Dictionary:
    return history_by_model[model].state.duplicate()

func draft_paint(model:String)->Dictionary:
    return history_by_model[model].paint.duplicate()

func has_draft(model:="")->bool:
    if not model.is_empty():
        var plan:WorkPlan=history_by_model[model]
        return plan.state!=outfits[model] or plan.paint!=paints[model]
    return committed_model!=selection.model or has_draft(Trial.T2) or has_draft(Trial.M1)

func edit_paint(colours:Dictionary):
    if leaving or pending_action!="":return
    fit.record(fit.state,colours)
    recoat()
    refresh()

func recoat():
    var cfg=fit.paint
    Wardrobe.Paint.paint_walker(rig,cfg)
    for side in mounts:Wardrobe.Paint.paint_gun(mounts[side],cfg,side)

func _ready():
    var win=get_window()
    win.content_scale_size=Vector2i(1440,900)
    if "--audit" not in OS.get_cmdline_user_args():Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
    selection=Trial.selection(win)
    outfits=win.get_meta("trial_outfits",{}).duplicate(true)
    committed_model=selection.model
    outfits[selection.model]=selection.duplicate()
    for model in [Trial.M1,Trial.T2]:
        if not outfits.has(model):outfits[model]=(Trial.PRESS if model==Trial.T2 else Trial.ESCORT).duplicate()
        paints[model]=Wardrobe.read(win,model)
        history_by_model[model]=WorkPlan.new(outfits[model],paints[model])
    fit=history_by_model[committed_model]
    finishes.read_draft=draft_paint
    finishes.edit_draft=edit_paint
    previous_quit=get_tree().auto_accept_quit
    get_tree().auto_accept_quit=false
    hud.set_script(Face)
    # Oblique fill on the operator's right keeps the underside of the
    # experimental side shoe legible against the maintenance trench.
    hall.spot(Vector3(3.8,1.85,4.4),Vector3(.1,2.15,.76),"d5deee",8.,52.,9.)
    cam.current=true
    cam.near=.065
    cam.far=340.
    cam.fov=32.
    add_child(finishes)
    finishes.setup(selection.model,recoat)
    finishes.caps.menu.host.hide()
    finishes.dock.position=Vector2(722,23)
    inspect_ui.setup(self,true)
    inspect_ui.buttons[9].text="竞技场   F8"
    get_viewport().size_changed.connect(place)
    rebuild()
    hud.setup(self)
    hud.add_child(slot_menu)
    slot_menu.setup(self)
    place()

func origin()->String:return "arena"
func field_return()->bool:return false
func strategic()->bool:return false

func level(_point:Vector3)->float:return 0.
func tilt(_point:Vector3)->float:return 0.

func rebuild():
    if inspecting:inspect_ui.select_mode(0)
    if rig:
        table.remove_child(rig)
        # Bench controls are outside the rig. Release its paint slots before
        # rebuilding, even when several loadout changes share a single frame.
        rig.free()
    table.transform=Transform3D.IDENTITY
    mounts.clear()
    hall.slings.visible=selection.model==Trial.M1
    rig=Trial.walker(selection.model,selection)
    outfit_build=Trial.resolve(selection)
    rig.site=self
    table.add_child(rig)
    rig.cfg=outfit_build.leg.mobility.duplicate()
    rig.armor=Armor.new(outfit_build)
    rig.reset(Vector3.ZERO)
    hall.paint(rig.steel,"cab",false)
    hall.paint(rig.links,"bed",false)
    for side in ["L","R"]:
        var src=Trial.loaded(selection,side)
        if not src:continue
        var gun=src.runtime_copy()
        var mount=gun.assembly.instantiate()
        mount.setup(rig,1,gun,side)
        hall.paint(mount.alloy,gun.part_id,true)
        if gun.is_missile():
            preload("../combat/ss11/surfaces.gd").paint(mount.alloy)
        elif mount.belt:
            var end=mount.belt.get_shader_parameter("belt_end")
            hall.paint(mount.belt,gun.part_id,true)
            mount.belt.shader=preload("../combat/r04/surfaces.gd").flexible_shader(mount.belt.shader)
            mount.belt.set_shader_parameter("belt_end",end)
        mounts[side]=mount
    if selection.model!=finishes.model:finishes.select_model(selection.model)
    recoat()
    table.position=hall.world_at(Vector3.UP*Stage.BED_TOP)
    table.scale=Vector3.ONE/Stage.U
    hall.contacts({"L":{"part":"foundry"},"R":{"part":"foundry"}})
    parts.rebuild(self)
    get_window().title="THE THING    /    北河 · 第六整备间    /    "+Trial.Names.display_name(selection.model)
    refresh()
    if default_view:home()
    else:place()

func place():
    if not is_inside_tree():return
    var view=get_viewport().get_visible_rect().size
    var menu:bool=hud.prepared and not hud.hidden_view and not inspecting
    finishes.visible=menu
    finishes.dock.position=Vector2(722,23)
    hud.visible=not inspecting
    var vec:=Vector3(sin(yaw)*cos(elevation),sin(elevation),cos(yaw)*cos(elevation))
    var at:Vector3=hall.world_at(focus)
    var right:=Vector3(-vec.z,0.,vec.x).normalized()
    var buffer:=0.
    var room:float=view.x
    if menu:
        var left:=336. if hud.drawers.Left.open else 0.
        var right_width:=336. if hud.drawers.Right.open else 0.
        buffer=right_width-left
        room-=left+right_width
    if inspecting and analysis_active:buffer=-304.
    var distance:float=radius/Stage.U
    if menu and default_view:distance*=maxf(1.,.90*view.y/maxf(room,220.))
    at-=right*distance*tan(deg_to_rad(cam.fov)*.5)*buffer/view.y
    cam.position=at+vec*distance
    cam.look_at(at)
    hall.camera_height(cam.position.y)
    hud.queue_redraw()

func update_marks():
    if hud.prepared:place()

func refresh():
    pose_mounts()
    if hud.prepared:
        parts.highlight("" if inspecting else selected)
        hud.sync()

func say(text:String):
    note=text
    note_time=2.2
    hud.sync_hint()

func has_local_back()->bool:
    return inspecting or finishes.sheet.visible or hud.hidden_view or hud.search.has_focus() or selected!="" or slot_menu.visible or pending_action!=""

func show_selection(candidate:Dictionary):
    var old=selection
    selection=candidate.duplicate()
    if old.model!=candidate.model:hud.populate()
    if old.model!=candidate.model or old.L!=candidate.L or old.R!=candidate.R or Trial.Fit.slots(old)!=Trial.Fit.slots(candidate):
        hovered=""
        rebuild()
    else:
        outfit_build=Trial.resolve(selection)
        rig.cfg=outfit_build.leg.mobility.duplicate()
        rig.armor=Armor.new(outfit_build)
        refresh()

func cancel():
    slot_menu.close()
    selected=""
    hovered=""
    holding=""
    note=""
    refresh()

func whole():
    cancel()
    home()

func apply(candidate:Dictionary):
    if inspecting or leaving or pending_action!="":return
    fit.record(candidate,fit.paint)
    holding=""
    note=""
    hovered=""
    show_selection(fit.state)

func install_from_slot(slot:String,id:String,explosive:=false):
    if inspecting or leaving or pending_action!="":return
    var cfg=fit.state.duplicate()
    if slot in BayFit.WEAPON_SLOTS:
        if id not in Trial.options(selection.model==Trial.T2):return
        var side:String=hud.side(slot)
        cfg[side]=id
        Trial.set_explosive(cfg,side,explosive)
        if cfg.L=="" and cfg.R=="":sweep=false
    elif slot in ["L","R"]:
        if id not in [Trial.M1,Trial.T2]:return
        for leg in (["L","R"] if paired else [slot]):Trial.Fit.set_option(cfg,"leg_"+leg,id)
    else:
        if slot not in Trial.Fit.NAMES or slot in Trial.Fit.TRACKS:return
        if slot=="FEED" and not outfit_build.modules.has("FEED"):
            say("当前武器无需舱内供弹机")
            return
        Trial.Fit.set_option(cfg,slot,id)
        if not Trial.Fit.valid(cfg):return
    selected=slot
    apply(cfg)

func propose(kind:String,slot:String):
    var row=hud.catalog.get(kind)
    if not row:return
    install_from_slot(slot if row[4] in ["gun","leg"] else row[4],kind)

func browse(slot:String):select_slot(slot)

func select_slot(slot:String,anchor:=Vector2.INF):
    if inspecting or leaving or pending_action!="":return
    if slot=="":
        cancel()
        return
    if finishes.sheet.visible:finishes.toggle()
    if slot in ["L","R",BayFit.LEFT,BayFit.RIGHT]:
        hud.target_slot=BayFit.LEFT if hud.side(slot)=="L" else BayFit.RIGHT
    selected=slot
    hovered=""
    refresh()
    if not anchor.is_finite():
        anchor=cam.unproject_position(parts.bounds(nodes[slot]).get_center()) if nodes.has(slot) else get_viewport().get_visible_rect().get_center()
    slot_menu.open_slot(slot,anchor)

func change_model():
    switch_model(Trial.M1 if selection.model==Trial.T2 else Trial.T2)

func switch_model(id:String):
    if leaving or pending_action!="" or not history_by_model.has(id):return
    slot_menu.close()
    if id==selection.model:return
    if inspecting:inspect_ui.select_mode(0)
    fit=history_by_model[id]
    selected=""
    hovered=""
    holding=""
    note=""
    default_view=true
    sweep=false
    show_selection(fit.state)

func choose(part:String,id:String):
    if part=="model":
        switch_model(id)
    elif part in ["L","R"]:
        if fit.state[part]==id and id==Trial.POD.part_id:ammo(part)
        else:install_from_slot(BayFit.LEFT if part=="L" else BayFit.RIGHT,id)

func ammo(hand:String,explosive=null):
    if hand not in ["L","R"] or fit.state[hand]!=Trial.POD.part_id:return
    var data=fit.state.duplicate()
    Trial.set_explosive(data,hand,not Trial.explosive(data,hand) if explosive==null else explosive)
    apply(data)

func cycle_fit(slot:String,step:int):
    if inspecting or leaving or slot not in Trial.Fit.NAMES:return
    if slot=="FEED" and not outfit_build.modules.has("FEED"):return
    var data=fit.state.duplicate()
    Trial.Fit.cycle(data,slot,step)
    apply(data)

func factory():
    var data=fit.state.duplicate()
    for key in Trial.Fit.NAMES:data.erase(key)
    apply(data)

func action(id:String):
    if pending_action!="" or leaving or inspecting:return
    match id:
        "undo","redo":
            slot_menu.close()
            if fit.step(id=="undo"):
                selected=""
                show_selection(fit.state)
                recoat()
                finishes.focus(finishes.part)
        "mirror":
            paired=not paired
            refresh()
        "save":exchange()
        "load":toggle_sweep()
        "home":whole()

func refit_station(active:bool):
    inspecting=active
    analysis_active=false
    sweep=false
    if active:
        slot_menu.close()
        labels_held=false
        parts.highlight("")
        if finishes.sheet.visible:finishes.toggle()
        elapsed=0.
    refresh()
    place()

func study_frame(active:bool):
    analysis_active=active
    focus=Vector3(.08,Stage.BED_TOP+rig.standing+.48,0.)
    elevation=.16
    radius=7.7 if active else 7.1
    place()

func exchange():
    var data=fit.state.duplicate()
    data.L=fit.state.R
    data.R=fit.state.L
    Trial.set_explosive(data,"L",Trial.explosive(fit.state,"R"))
    Trial.set_explosive(data,"R",Trial.explosive(fit.state,"L"))
    apply(data)

func toggle_sweep():
    sweep=not sweep
    elapsed=0.
    refresh()

func pose_mounts():
    var h:=sin(elapsed*1.47) if sweep else 0.
    var v:=sin(elapsed*2.01) if sweep else 0.
    for side in mounts:
        var m=mounts[side]
        var cfg=m.profile
        var yaw_angle:float=h*(cfg.outward if h>0. else cfg.inward)
        var pitch_angle:float=v*(cfg.elevation if v>0. else cfg.depression)
        m.pose(yaw_angle*m.hand,pitch_angle,0.)

func _process(dt):
    if note_time>0.:
        note_time-=dt
        if note_time<=0.:
            note=""
            hud.sync_hint()
    if sweep:
        elapsed+=dt
        pose_mounts()
        if selected!="":hud.queue_redraw()

func detail(side:String):
    default_view=false
    var sign_z:=1. if side=="R" else -1.
    yaw=.24 if side=="R" else PI-.24
    elevation=.12
    if mounts.has(side) and mounts[side].t73_mode:
        # Show the support and the full width of the drum at the same time.
        focus=Vector3(.18,Stage.BED_TOP+3.75,1.53*sign_z)
        radius=4.95
    else:
        focus=Vector3(.52,Stage.BED_TOP+3.335,1.2*sign_z)
        radius=4.6
    place()

func home():
    default_view=true
    var heavy:bool=selection.model==Trial.T2
    focus=Vector3(.96,Stage.BED_TOP+2.5,0.) if heavy else Vector3(.66,Stage.BED_TOP+2.48,0.)
    yaw=1.02 if heavy else .88
    focus+=Vector3(cos(yaw),0.,-sin(yaw))*(.18 if heavy else .52)
    elevation=.195
    radius=12.05 if heavy else 12.48
    place()

func persist()->bool:return apply_draft()

func apply_draft()->bool:
    if leaving or pending_action!="":return false
    if not has_draft():return true
    var next:Dictionary={}
    var liveries:Dictionary={}
    for model in history_by_model:
        var data=draft_for(model)
        if not Trial.valid(data):
            say(("M1" if model==Trial.M1 else "T2")+" 至少需要一件武器")
            return false
        next[model]=data
        liveries[model]=draft_paint(model)
    var win=get_window()
    if not Trial.save_outfits(win,next,selection.model,liveries):
        say("写入失败，草稿已保留")
        return false
    # Deployment changes belong to a specific weapon on a specific squad slot.
    # Keep all unaffected overrides and the deployment plan across workshop visits.
    var drums:Dictionary=win.get_meta("arena_drums",{}).duplicate(true)
    for idx in drums.keys():
        var model=selection.model if idx!=1 else (Trial.T2 if selection.model==Trial.M1 else Trial.M1)
        var before:Dictionary=outfits[model]
        var after:Dictionary=next[model]
        for hand in drums[idx].keys():
            if committed_model!=selection.model or before.get(hand)!=after.get(hand) or Trial.explosive(before,hand)!=Trial.explosive(after,hand):
                drums[idx].erase(hand)
        if drums[idx].is_empty():drums.erase(idx)
    committed_model=selection.model
    outfits=next
    paints=liveries
    win.set_meta("arena_drums",drums)
    win.set_meta("trial_outfits",outfits.duplicate(true))
    if win.has_meta("arena_garage"):win.set_meta("arena_finishes",paints.duplicate(true))
    else:
        for model in paints:win.set_meta("finish_"+model.replace("-","_"),paints[model].duplicate())
    Trial.arm(win,selection)
    slot_menu.close()
    refresh()
    say("整套配装已确认")
    return true

func discard_draft():
    if leaving or pending_action!="":return
    slot_menu.close()
    selected=""
    hovered=""
    for model in outfits:history_by_model[model]=WorkPlan.new(outfits[model],paints[model])
    fit=history_by_model[committed_model]
    if selection.model!=committed_model:default_view=true
    show_selection(fit.state)
    recoat()
    finishes.focus(finishes.part)
    say("已恢复最后确认的配装")

func request_leave(destination:String,callback:Callable):
    if leaving or pending_action!="":return
    if inspecting:inspect_ui.select_mode(0)
    if hud.hidden_view:hud.toggle_view()
    if finishes.sheet.visible:finishes.toggle()
    if hud.search.has_focus():hud.search.release_focus()
    slot_menu.close()
    stop_drag()
    if not has_draft():
        leaving=true
        callback.call()
        return
    pending_action=destination
    pending_callback=callback
    hud.show_pending(destination)

func resolve_pending(choice:String):
    if pending_action=="" or choice not in ["apply","discard","cancel"]:return
    var follow=pending_callback
    pending_action=""
    pending_callback=Callable()
    hud.hide_pending()
    if choice=="cancel":return
    if choice=="apply" and not apply_draft():return
    if choice=="discard":discard_draft()
    leaving=true
    follow.call()

func leave_bench():
    var menu=get_window().get_node_or_null("FieldConsole")
    if menu and get_window().has_meta("arena_garage"):menu._menu()
    else:request_leave("主菜单",_return_menu)

func _return_menu():
    var win=get_window()
    for tag in [Trial.KEY,"arena_garage","trial_outfits","arena_finishes","arena_site","arena_plans","arena_drums","station_hostile"]:
        if win.has_meta(tag):win.remove_meta(tag)
    get_tree().change_scene_to_file(preload("../career/session.gd").MENU)

func launch_arena():
    request_leave("部署",get_tree().change_scene_to_file.bind(Trial.ARENA))

func launch(hostile:=false):
    request_leave("单挑" if hostile else "靶场",_go_range.bind(hostile))

func _go_range(hostile:bool):
    get_window().set_meta("station_hostile",hostile)
    get_tree().change_scene_to_file(Trial.RANGE)

func stop_drag():
    down=Vector2.INF
    dragging_camera=0
    labels_held=false
    holding=""

func _input(e:InputEvent):
    if leaving or not is_node_ready():return
    # A release over a GUI control never reaches _unhandled_input. Cancel
    # any stale drag before the next press is routed by the viewport.
    if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_MIDDLE,MOUSE_BUTTON_RIGHT]:
        dragging_camera=0
        down=Vector2.INF
    if pending_action!="":
        if e is InputEventKey:
            get_viewport().set_input_as_handled()
            if e.pressed and not e.echo:
                match e.keycode:
                    KEY_ESCAPE:resolve_pending("cancel")
                    KEY_ENTER,KEY_KP_ENTER:resolve_pending("apply")
        return
    if inspecting:return
    if slot_menu.visible and slot_menu.intercept(e):return
    if hud.search.has_focus():
        if e is InputEventKey and e.pressed and e.keycode==KEY_ESCAPE:
            hud.search.release_focus()
            get_viewport().set_input_as_handled()
        return
    if finishes.intercept(e):return
    if e is InputEventKey and not e.echo:
        if e.keycode==KEY_ALT:
            labels_held=e.pressed
            hud.queue_redraw()
        if e.pressed:
            if e.keycode==KEY_ESCAPE:
                if hud.hidden_view:hud.toggle_view()
                elif selected!="":cancel()
                else:return
                get_viewport().set_input_as_handled()
                return
            if e.ctrl_pressed:
                match e.keycode:
                    KEY_Z:action("undo")
                    KEY_Y:action("redo")
                    KEY_S:apply_draft()
                    _:return
                get_viewport().set_input_as_handled()
                return
            if hud.command(e):return
    if e is InputEventMouseMotion and not e.button_mask and not hud.hidden_view:
        var slot=parts.pick(nodes,cam,e.position) if not hud.over_panel(e.position) and not slot_menu.visible else ""
        if slot!=hovered:
            hovered=slot
            parts.highlight(hovered if hovered!="" else selected)
            hud.queue_redraw()

func _unhandled_input(e:InputEvent):
    if leaving or not is_node_ready() or pending_action!="" or hud.search.has_focus() or slot_menu.visible:return
    if inspecting:
        if inspect_ui.handle(e):return
        if e is InputEventKey:return
    if e is InputEventKey and e.pressed and not e.echo:
        var viewport:=get_viewport()
        match e.keycode:
            KEY_F5:launch()
            KEY_F6:launch(true)
            KEY_F8:launch_arena()
            KEY_ENTER,KEY_KP_ENTER:apply_draft()
            KEY_Z:inspect_ui.select_mode(1)
            KEY_X:inspect_ui.select_mode(2)
            KEY_P:inspect_ui.toggle_analysis()
            KEY_HOME:whole()
            KEY_H,KEY_TAB:hud.toggle_view()
            KEY_SPACE:if not mounts.is_empty():toggle_sweep()
            KEY_M:action("mirror")
            KEY_DELETE:
                if selected in BayFit.WEAPON_SLOTS:choose(hud.side(selected),"")
            _:return
        viewport.set_input_as_handled()
        return
    if not e is InputEventMouse:return
    if not inspecting and not hud.hidden_view and hud.over_panel(e.position):
        down=Vector2.INF
        dragging_camera=0
        return
    if e is InputEventMouseButton:
        if e.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_MIDDLE,MOUSE_BUTTON_RIGHT]:
            if e.pressed:
                down=e.position
                dragging_camera=e.button_index
            else:
                var click:bool=dragging_camera==MOUSE_BUTTON_LEFT and e.button_index==dragging_camera and down.distance_to(e.position)<6.
                dragging_camera=0
                down=Vector2.INF
                if click and not hud.hidden_view and not inspecting:
                    var slot=parts.pick(nodes,cam,e.position)
                    for key in hud.badges:
                        if hud.badges[key].has_point(e.position):slot=key
                    select_slot(slot,e.position)
        elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
            if not inspecting:default_view=false
            radius=clampf(radius*(.885 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1.13),1.65,16.8)
            place()
    elif e is InputEventMouseMotion and dragging_camera:
        if not e.button_mask:
            dragging_camera=0
            down=Vector2.INF
            return
        if down.distance_to(e.position)<=6.:return
        down=Vector2.INF
        if dragging_camera==MOUSE_BUTTON_MIDDLE:
            focus+=cam.basis*Vector3(-e.relative.x,e.relative.y,0.)*radius*.00078
        else:
            yaw-=e.relative.x*.007
            elevation=clampf(elevation+e.relative.y*.006,-.4,1.39)
        if not inspecting:default_view=false
        place()

func _exit_tree():
    get_tree().auto_accept_quit=previous_quit

func _notification(what):
    if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:
        stop_drag()
        if is_node_ready():hud.queue_redraw()
    elif what==NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready() and not leaving:
        var console=get_window().get_node_or_null("FieldConsole")
        if console and console.is_open:console.close()
        request_leave("退出",get_tree().quit)
