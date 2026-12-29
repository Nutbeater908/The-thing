extends "arena_checks.gd"
const InstrumentPanel=preload("res://showcase/bay/console/instruments/instrument_panel.gd")
## Run the actual instrument controls against a disposable arena loadout.
func _click_equipment(bay,slot:String,tap:=false)->bool:
    var center:Vector2=bay.cam.unproject_position(bay.parts.bounds(bay.nodes[slot]).get_center())
    for dx in [0.,-15.,15.,-36.,36.,-66.,66.,-90.,90.]:
        for dy in [0.,-12.,12.,-35.,35.]:
            var point:=center+Vector2(dx,dy)
            if bay.hud.over_panel(point) or bay.parts.pick(bay.nodes,bay.cam,point)!=slot:continue
            for state in [true,false]:
                if tap:
                    var touch:=InputEventScreenTouch.new()
                    touch.position=get_viewport().get_final_transform()*point
                    touch.index=0
                    touch.pressed=state
                    Input.parse_input_event(touch)
                    Input.flush_buffered_events()
                    continue
                var e:=InputEventMouseButton.new()
                e.position=point
                e.global_position=point
                e.button_index=MOUSE_BUTTON_LEFT
                e.button_mask=MOUSE_BUTTON_MASK_LEFT if state else 0
                e.pressed=state
                get_viewport().push_input(e,true)
            return bay.slot_menu.visible and bay.slot_menu.slot==slot
    return false

func _select(bay,slot:String,id:String,he:=false):
    if not bay.slot_menu.visible or bay.slot_menu.slot!=slot:bay.select_slot(slot)
    var menu=bay.slot_menu
    verify(menu.visible and menu.slot==slot,"slot "+slot)
    for tray in menu._content.find_children("*","Control",true,false):
        if tray.get("kind")!=id:continue
        if id==Trial.POD.part_id and tray.caption.contains("高爆")!=he:continue
        tray.details_requested.emit()
        verify(not menu.visible,"preview "+slot+" "+id)
        return
    verify(false,"missing choice "+slot+" "+id)

func _drag(point:Vector2):
    var button:=InputEventMouseButton.new()
    button.position=point
    button.global_position=point
    button.button_index=MOUSE_BUTTON_LEFT
    button.button_mask=MOUSE_BUTTON_MASK_LEFT
    button.pressed=true
    get_viewport().push_input(button,true)
    var motion:=InputEventMouseMotion.new()
    motion.relative=Vector2(26.,8.)
    motion.position=point+motion.relative
    motion.global_position=motion.position
    motion.button_mask=MOUSE_BUTTON_MASK_LEFT
    get_viewport().push_input(motion,true)
    button=button.duplicate()
    button.position=motion.position
    button.global_position=motion.position
    button.button_mask=0
    button.pressed=false
    get_viewport().push_input(button,true)

func _check_frame(bay):
    var min_y:=INF
    var max_y:=-INF
    for mesh:MeshInstance3D in bay.rig.frame.find_children("*","MeshInstance3D",true,false):
        if not mesh.mesh or not mesh.is_visible_in_tree():continue
        var box:=mesh.get_aabb()
        for vertex in 8:
            var pixel:Vector2=bay.cam.unproject_position(mesh.global_transform*box.get_endpoint(vertex))
            min_y=minf(min_y,pixel.y)
            max_y=maxf(max_y,pixel.y)
    print("Frame ",bay.selection.model," bounds ",min_y," .. ",max_y," / ",get_viewport().get_visible_rect().size.y)

func _key(code:Key):
    for down in [true,false]:
        var e:=InputEventKey.new()
        e.keycode=code
        e.pressed=down
        get_viewport().push_input(e,true)

func run():
    if "--audit" not in args:
        get_tree().quit(2)
        return
    var win=get_window()
    var default_quit:=get_tree().auto_accept_quit
    var ledger=win.get_meta("company_ledger",null) if win.has_meta("company_ledger") else null
    await scene(Session.MENU)
    verify(world.buttons.has("arena") and world.buttons.bay.visible,"unified title")
    await picture("00-home")
    world.buttons.bay.pressed.emit()
    await get_tree().scene_changed
    world=get_tree().current_scene
    var bay=world
    var desk=bay.hud
    verify(bay.scene_file_path==Trial.BAY and bay.hall==bay.get_node("Shop").stage,"inherited assembly floor")
    verify(desk is InstrumentPanel and desk.screen.name=="ZS6","original workshop instrument panel")
    verify(bay.selection==Trial.PRESS and desk.catalog.has("t73_c"),"T2 stock")
    for id in desk.catalog:verify(desk.photo(desk.catalog[id][3])!=null,"photo "+id)
    verify(bay.nodes.size()==6 and not bay.has_draft(),"pick surfaces and clean draft")
    verify(desk.drawers.Left.open and desk.controls[Trial.M1].visible,"persistent machine list")
    var committed:Dictionary=win.get_meta("trial_outfits").duplicate(true)
    var paint_before:Dictionary=bay.Wardrobe.read(win,Trial.T2)
    for i in 3:await get_tree().process_frame
    _check_frame(bay)
    await picture("01-workshop")
    bay.labels_held=true
    desk.queue_redraw()
    await picture("02-parts")
    if not out.is_empty() and DisplayServer.get_name()!="headless":verify(desk.badges.size()>=4,"visible slot callouts")
    bay.labels_held=false
    var start=bay.selection.duplicate()
    var eye:Vector3=bay.cam.position
    verify(_click_equipment(bay,bay.BayFit.RIGHT,true),"touch opens the same slot")
    bay.slot_menu.close()
    verify(_click_equipment(bay,bay.BayFit.RIGHT),"one physical click opens right slot")
    await picture("03-station")
    _select(bay,bay.BayFit.RIGHT,"ss11")
    verify(bay.selection.R=="ss11" and bay.fit.state.R=="ss11" and bay.has_draft(),"immediate draft")
    verify(bay.cam.position.is_equal_approx(eye),"slot does not hijack camera")
    desk.controls.undo.pressed.emit()
    verify(bay.selection==start and not bay.has_draft(),"undo")
    desk.controls.redo.pressed.emit()
    verify(bay.selection.R=="ss11","redo")
    desk.controls.revert.pressed.emit()
    verify(bay.selection==start and not bay.has_draft(),"discard draft")
    _select(bay,bay.BayFit.RIGHT,Trial.POD.part_id,true)
    verify(Trial.explosive(bay.selection,"R") and bay.outfit_build.weapons.R.flight_speed==290.,"HE properties")
    _select(bay,"L",Trial.M1)
    verify(bay.selection.leg_L==Trial.M1 and not bay.selection.has("leg_R"),"left only")
    bay.select_slot("ENG")
    await picture("04-engine")
    var key=Trial.Fit.KITS.ENG[2].part_id
    _select(bay,"ENG",key)
    verify(bay.outfit_build.modules.ENG.part_id==key,"real internal kit")
    _select(bay,"skin",Trial.Fit.STOCK[Trial.T2][1].part_id)
    bay.finishes.choose(3)
    desk.controls.undo.pressed.emit()
    verify(bay.draft_paint(Trial.T2)==paint_before,"paint undo")
    desk.controls.redo.pressed.emit()
    verify(bay.draft_paint(Trial.T2).all==3 and bay.Wardrobe.read(win,Trial.T2)==paint_before,"paint isolated")
    var t2:Dictionary=bay.selection.duplicate()
    desk.controls[Trial.M1].pressed.emit()
    verify(bay.selection.model==Trial.M1 and not desk.catalog.has("t73_c"),"M1 compatibility")
    bay.install_from_slot(bay.BayFit.RIGHT,"t73_c")
    verify(bay.selection==committed[Trial.M1],"invalid R05 refused")
    _select(bay,"R",Trial.T2)
    var second:Dictionary=bay.selection.duplicate()
    _check_frame(bay)
    await picture("05-m1")
    desk.controls[Trial.T2].pressed.emit()
    verify(t2==bay.selection and bay.draft_for(Trial.M1)==second,"two drafts")
    verify(win.get_meta("trial_outfits")==committed and Trial.selection(win)==start,"loadouts untouched")
    desk.controls.rack.pressed.emit()
    verify(bay.slot_menu.visible and bay.slot_menu.slot=="stats","complete specifications")
    await picture("06-data")
    _key(KEY_ESCAPE)
    verify(not bay.slot_menu.visible and not win.get_node("FieldConsole").is_open,"escape local only")
    _key(KEY_G)
    _key(KEY_I)
    verify(not bay.finishes.sheet.visible and bay.slot_menu.visible,"paint and statistics are exclusive")
    var heading=bay.yaw
    _drag(bay.slot_menu.get_global_rect().get_center())
    verify(bay.yaw==heading and bay.slot_menu.visible,"modal drag never orbits")
    _key(KEY_ESCAPE)
    _drag(get_viewport().get_visible_rect().get_center())
    verify(bay.yaw!=heading and not bay.slot_menu.visible,"orbit does not open a slot")
    bay.whole()
    _key(KEY_F8)
    verify(bay.pending_action=="部署" and desk.order_panel.visible,"dirty launch prompted")
    await picture("07-pending")
    desk.controls.amend.pressed.emit()
    verify(not bay.leaving and bay.has_draft() and bay.selection==t2,"cancel launch keeps draft")
    desk.controls.base.pressed.emit()
    verify(bay.pending_action=="主菜单" and desk.order_panel.visible,"menu waits for decision")
    _key(KEY_ESCAPE)
    verify(not desk.order_panel.visible and not bay.leaving,"cancel leave")
    _key(KEY_F10)
    var shell=win.get_node("FieldConsole")
    verify(shell.is_open and get_tree().paused,"pause while drafting")
    shell.bank.menu.host.pressed.emit()
    verify(not shell.is_open and not get_tree().paused and bay.pending_action=="主菜单","pause menu checks drafts")
    desk.controls.amend.pressed.emit()
    verify(not get_tree().auto_accept_quit,"window close guarded")
    bay.notification(NOTIFICATION_WM_CLOSE_REQUEST)
    verify(bay.pending_action=="退出" and desk.order_panel.visible,"close waits for decision")
    _key(KEY_ESCAPE)
    verify(bay.has_draft() and bay.selection==t2 and not bay.leaving,"close cancelled; draft intact")
    desk.controls.submit.pressed.emit()
    verify(not bay.has_draft() and Trial.selection(win)==t2 and win.get_meta("trial_outfits")[Trial.M1]==second,"one confirmation commits both")
    verify(bay.Wardrobe.read(win,Trial.T2).all==3,"confirmed livery")
    var saved=Trial.snapshot(bay.outfits,bay.committed_model,bay.paints)
    var parsed:=ConfigFile.new()
    verify(parsed.parse(saved.encode_to_text())==OK and Trial.restore(win,parsed)==t2 and bay.Wardrobe.read(win,Trial.T2).all==3,"serialized snapshot reload")
    desk.controls.undo.pressed.emit()
    verify(bay.has_draft() and Trial.selection(win)==t2,"undo is local after commit")
    desk.controls.redo.pressed.emit()
    verify(not bay.has_draft(),"redo reaches applied state")
    bay.choose("L","")
    bay.choose("R","")
    verify(not bay.apply_draft() and bay.has_draft() and Trial.selection(win)==t2,"unarmed draft cannot replace a complete kit")
    desk.controls[bay.BayFit.LEFT].pressed.emit()
    _select(bay,bay.BayFit.LEFT,"b8b_ap")
    desk.controls[bay.BayFit.RIGHT].pressed.emit()
    _select(bay,bay.BayFit.RIGHT,"ss11")
    verify(bay.mounts.size()==2 and bay.selection.R=="ss11","empty mounts accessible from machine card")
    desk.controls.revert.pressed.emit()
    verify(not bay.has_draft() and bay.selection==t2,"revert restores whole kit")
    await picture("08-confirmed")
    desk.controls.armor.pressed.emit()
    verify(bay.inspecting and not desk.visible and bay.inspect_ui.mode==1,"armor viewer")
    bay.inspect_ui.select_mode(0)
    desk.controls.xray.pressed.emit()
    verify(bay.inspect_ui.mode==2,"internal viewer")
    bay.inspect_ui.select_mode(0)
    bay.finishes.focus("cab")
    bay.finishes.choose(1)
    var expected=bay.selection.duplicate()
    _key(KEY_F8)
    verify(bay.pending_action=="部署" and not bay.Wardrobe.read(win,Trial.T2).has("cab"),"paint-only change requires confirmation")
    desk.controls.seal.pressed.emit()
    await enter()
    verify(preload("../livery/wardrobe.gd").read(win,Trial.T2).get("cab")==1,"confirm and continue carries finish")
    verify(get_tree().auto_accept_quit==default_quit,"restore close policy")
    verify(w.op.roster[0].outfit==expected and w.op.roster[1].outfit.model==Trial.M1,"deploy real build")
    w.panel.plan.positions[0].x+=1.
    var pos=w.panel.plan.positions[0]
    w.choose_drum(0,"R")
    w.command("bay")
    await get_tree().scene_changed
    world=get_tree().current_scene
    verify(world.selection==expected,"per-unit ammo separate")
    world.install_from_slot(world.BayFit.RIGHT,"ss11")
    world.hud.controls.battle.pressed.emit()
    verify(world.pending_action=="部署","pending after return")
    world.hud.controls.discard.pressed.emit()
    await enter()
    verify(w.panel.plan.positions[0]==pos and w.op.roster[0].outfit.R=="t73_c" and not Trial.explosive(w.op.roster[0].outfit,"R"),"discard preserves orders and deployment ammo")
    verify(w.launch_formation(),"launch squad")
    step(12)
    verify(c.guns.R.cfg.flight_speed==400. and w.rig.bearing!=null,"live armament")
    await picture("09-combat")
    var panel=win.get_node("FieldConsole")
    panel.open()
    verify(panel.bank.menu.host.visible,"menu access")
    await picture("10-return")
    panel.bank.menu.host.pressed.emit()
    await get_tree().scene_changed
    verify(get_tree().current_scene.scene_file_path==Session.MENU and not Trial.equipped(win) and not get_tree().paused,"return to main")
    verify((not win.has_meta("company_ledger") and ledger==null) or win.get_meta("company_ledger")==ledger,"ledger untouched")
    get_tree().unload_current_scene()
    for i in 23:await get_tree().process_frame
    print("R6 WORKSHOP ",pass_count," passed ",failures," failed")
    get_tree().quit(0 if failures==0 else 1)
