extends Node3D
const Session=preload("session.gd")
const Supply=preload("supply.gd")
var ledger
var bay=preload("../bay/bay.tscn").instantiate()
var ui=preload("base_ui.gd").new()
var fitting=preload("fitting.gd").new()
var index:=0
var page:="home"
var switching:=false

func _ready():
    var win=get_window()
    if win.has_meta("campaign_engagement"):win.remove_meta("campaign_engagement")
    ledger=Session.account(win)
    index=clampi(int(win.get_meta("fleet_index",0)),0,ledger.fleet.size()-1)
    bay.depot_preview=true
    add_child(bay)
    win.content_scale_size=Vector2i(1440,810)
    DisplayServer.window_set_title("THE THING    /    轧钢区行动    ·    整备基地    V8")
    if "--audit" not in OS.get_cmdline_user_args():Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
    var layer:=CanvasLayer.new()
    layer.layer=30
    add_child(layer)
    layer.add_child(ui)
    ui.setup(self)
    layer.add_child(fitting)
    fitting.setup(self)
    fitting.hide()
    select_machine(index)
    navigate(win.get_meta("base_page","home"))
    win.set_meta("base_page","home")
    print("BASE READY page=",page," IP=",ledger.ip," sorties=",ledger.sorties)

func select_machine(i:int):
    if i<0 or i>=ledger.fleet.size():return
    index=i
    get_window().set_meta("fleet_index",index)
    build_preview()
    bay.home(false)
    if page=="fit":fitting.select_slot(fitting.slot)

func build_preview(animate:=""):
    # Unattached components stay assigned to this hull, but a missing parent
    # cannot supply a 3D socket. Reinstalling the parent restores its branch.
    var slots:Dictionary=ledger.fleet[index].slots
    var fit=bay.fit
    fit.state=fit.START.duplicate(true) if slots.cab!="" else {}
    fit.reinforced=slots.armor=="reinforced"
    for socket in ["bed","L","R","weapon_l","weapon_r"]:
        if slots[socket]=="":continue
        var parent:String=fit.PORTS[socket].parent
        if not fit.state.has(parent):continue
        fit.state[socket]={"part":slots[socket],"parent":parent,"socket":socket,"pitch":0}
    bay.selected=""
    bay.refresh([animate] if animate!="" else [])

func navigate(target:String):
    if switching:return
    if target=="menu":
        switching=true
        get_tree().change_scene_to_file(Session.MENU)
        return
    if target=="theater":
        switching=true
        get_tree().change_scene_to_file(Session.THEATER)
        return
    if target=="sandbox":
        switching=true
        get_tree().change_scene_to_file(Session.BAY)
        return
    if target=="battle":
        if get_window().has_meta("ledger_blocked"):return
        for i in ledger.fleet.size():
            if ledger.ready(i):
                switching=true
                get_tree().change_scene_to_file(Session.FIELD)
                return
        return
    if target=="report" and ledger.last_report.is_empty():target="home"
    if get_window().has_meta("ledger_blocked"):target="home"
    var previous:=page
    page=target
    if target=="fit":
        ui.hide()
        fitting.show()
        var chosen:String=ui.category if previous=="shop" else fitting.slot
        fitting.select_slot(chosen)
        if previous=="shop" and ui.selected in Supply.slot_ids(chosen):
            fitting.choose(ui.selected)
    else:
        if previous=="fit" and target=="shop":
            ui.category="L" if fitting.slot=="R" else fitting.slot
            ui.selected=fitting.selected
        fitting.hide()
        bay.selected=""
        bay.update_paint()
        ui.show_page(target)
        if get_window().has_meta("ledger_blocked"):ui.buttons.battle.disabled=true
    bay.home(false)

func _input(event):
    if not is_node_ready() or switching:return
    if event is InputEventKey and event.pressed and not event.echo:
        match event.keycode:
            KEY_ESCAPE:
                if page!="home":navigate("home")
                else:navigate("menu")
            KEY_F3:navigate("theater")
            KEY_F6:navigate("battle")
            KEY_HOME:bay.home()
            KEY_DELETE:
                if page=="fit":fitting.change("")
        return
    if not (event is InputEventMouseMotion or event is InputEventMouseButton):return
    var screen:=get_viewport().get_visible_rect().size
    if event.position.x<screen.x*.265 or event.position.x>screen.x*.735 or event.position.y<80 or event.position.y>screen.y-88:return
    if event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_RIGHT:
        bay.orbit(event.relative)
    elif event is InputEventMouseButton and event.pressed:
        match event.button_index:
            MOUSE_BUTTON_WHEEL_UP:bay.zoom(1)
            MOUSE_BUTTON_WHEEL_DOWN:bay.zoom(-1)
            MOUSE_BUTTON_LEFT:
                if page=="fit":
                    var slot:String=bay.parts.pick(bay.nodes,bay.cam,event.position)
                    if slot in Supply.SLOTS:fitting.select_slot(slot)
