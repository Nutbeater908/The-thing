extends Node
## The company's account is authoritative. The receipt viewer never settles a sortie.
const Session=preload("../career/session.gd")
var ledger
var hangar
var archive
var muted:=false
var busy:=false
var page:="home"
var bank=preload("kit/audio/v2/bank.gd").new()
var surface:=CanvasLayer.new()

func _ready():
    var win=get_window()
    win.content_scale_size=Vector2i(1600,900)
    win.title="THE THING    /    北河 · 分队整备基地"
    if not "--audit" in OS.get_cmdline_user_args():Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
    ledger=Session.account(win)
    add_child(bank)
    add_child(surface)
    if win.has_meta("ledger_blocked"):
        var blocked:=AcceptDialog.new()
        add_child(blocked)
        blocked.title="整备档案无法读取"
        blocked.dialog_text=str(win.get_meta("ledger_blocked"))
        blocked.ok_button_text="返回主菜单"
        blocked.confirmed.connect(back_menu)
        blocked.canceled.connect(back_menu)
        blocked.popup_centered()
        return
    page=win.get_meta("base_page","home")
    win.set_meta("base_page","home")
    if page in ["report","settlement"] and not ledger.last_report.is_empty():
        if win.has_meta("campaign_engagement"):win.remove_meta("campaign_engagement")
        open_record(0 if page=="report" else 1)
    else:
        var order:=page=="shop"
        open_hangar()
        if order:hangar.open_shop()
    print("DEPOT READY ",page," IP=",ledger.ip," sorties=",ledger.sorties)

func open_hangar():
    if busy:return
    if archive:
        archive.skip()
        archive.tube.set_power(false)
        archive.hide()
    if not hangar:
        hangar=preload("hangar.gd").new()
        surface.add_child(hangar)
        hangar.setup(self)
    page="hangar"
    hangar.enter()

func open_record(index:int):
    if busy or ledger.last_report.is_empty():return
    if hangar:hangar.leave()
    if not archive:
        archive=preload("archive.gd").new()
        surface.add_child(archive)
        archive.setup(self,ledger.last_report)
    archive.show_page(index)

func leave_hangar():
    open_record(1)

func toggle_sound():
    get_window().get_node("FieldConsole").open()

func selected_machine()->int:
    if hangar:
        if hangar.shop and hangar.shop.visible:return hangar.shop.unit_index
        return hangar.selected
    return int(get_window().get_meta("fleet_index",0))

func refit():
    if busy or not hangar:return
    busy=true
    var win=get_window()
    var from_shop:bool=hangar.shop!=null and hangar.shop.visible
    win.set_meta("fleet_index",selected_machine())
    win.set_meta("return_to_depot","shop" if from_shop else "hangar")
    if from_shop:
        win.set_meta("fit_candidate",hangar.shop.id)
        win.set_meta("fit_slot",hangar.shop.slot)
        win.set_meta("depot_candidate",[hangar.shop.slot,hangar.shop.id])
    else:
        for key in ["fit_candidate","fit_slot","depot_candidate"]:
            if win.has_meta(key):win.remove_meta(key)
    Session.show_base(get_tree(),"fit")

func theater():
    _depart(Session.THEATER)

func back_menu():
    _depart(Session.MENU)

func _depart(path:String):
    if busy:return
    busy=true
    var win=get_window()
    win.set_meta("fleet_index",selected_machine())
    for key in ["campaign_engagement","field_draft","fit_slot","fit_candidate","return_to_depot","depot_candidate"]:
        if win.has_meta(key):win.remove_meta(key)
    get_tree().change_scene_to_file(path)

func has_local_back()->bool:
    if archive and archive.visible:return true
    return hangar!=null and ((hangar.shop!=null and hangar.shop.visible) or not hangar.desk.visible or hangar.stock_open or not hangar.stage.wide)

func _input(event:InputEvent):
    if busy or not event is InputEventKey or not event.pressed or event.echo:return
    if event.keycode==KEY_ESCAPE and not has_local_back():return
    if event.keycode in [KEY_F11,KEY_F10]:return
    get_viewport().set_input_as_handled()
    if archive and archive.visible:
        archive.handle_key(event.keycode)
    elif hangar and hangar.visible:
        if event.keycode==KEY_F3:theater()
        elif event.keycode==KEY_F5:refit()
        else:hangar.handle_key(event.keycode)

func _exit_tree():
    if bank.is_inside_tree():bank.silence()
