extends "../battle/plotting/station.gd"

const Session=preload("session.gd")
const Encounter=preload("../campaign/encounter.gd")
const THEATER="res://showcase/campaign/theater.tscn"
var salvage=preload("../recovery/dispatch.gd").new()
var reading:=false
var clearing:=false
var closing:=false
var token:=""
var cleanup_id:=-1
var layer_cleanup:=CanvasLayer.new()
var rejected:ConfirmationDialog

func _ready():
    ledger=Session.account(get_window())
    campaign=get_window().get_meta("campaign_engagement",{}).duplicate(true)
    super()
    layer_cleanup.layer=11
    add_child(layer_cleanup)
    layer_cleanup.add_child(salvage)
    salvage.setup(self)
    if not campaign.is_empty():
        DisplayServer.window_set_title("THE THING    /    %s    ·    %s"%[campaign.name,campaign.type])
    token="%d-%d-%d"%[roundi(Time.get_unix_time_from_system()*1000000.),OS.get_process_id(),ledger.sorties]
    var preferred:int=get_window().get_meta("fleet_index",0)
    if op.can_deploy(preferred):panel.select_unit(preferred)
    if get_window().has_meta("ledger_blocked"):
        closing=true
        _cancel_campaign()
        Session.show_base.call_deferred(get_tree(),"hangar")

func _exit_tree():
    # A paper chart suppresses world drawing, but the next scene needs 3D.
    get_viewport().disable_3d=false

func show_settings():
    var control=get_window().get_node_or_null("FieldConsole")
    if control and not reading:control.open()

func _cancel_campaign():
    for key in ["campaign_engagement","field_draft"]:
        if get_window().has_meta(key):get_window().remove_meta(key)

func cancel_sortie():
    if started or closing or not panel.visible:return
    closing=true
    _cancel_campaign()
    if campaign.is_empty():Session.show_base(get_tree(),"hangar")
    else:get_tree().change_scene_to_file(THEATER)

func switch_difficulty():
    if started or op.result!="" or not panel.visible:return
    # Campaign deployments own a copy of the preset, not its resource identity.
    var win=get_window()
    win.set_meta("easy_battle",_match_rules(win)!=EASY)
    _prepare_roster(win)

func _prepare_roster(win):
    op=Operation.new(true,Encounter.rules_for(_match_rules(win),campaign))
    for m in ledger.fleet:
        var row=op.roster[m.id]
        row.name=m.name
        row.pilot=m.pilot
        row.cost=ledger.dp_cost(m.id)
        row.reinforced=m.slots.armor=="reinforced"
        var loadout=Catalog.from_slots(m.slots)
        if m.id==0 and loadout.weapon:player_weapon=loadout.weapon
        var plate=Supply.find(m.slots.armor)
        row.weapon_name=loadout.weapon_label(true)
        row.armor_name=plate.display_name if plate else "缺少主甲"
        if not ledger.ready(m.id):row.status="unavailable"
    op.assign_mission(campaign.get("mission",{}))

func command(action:String,id:int=-1,lane:int=0):
    if closing or clearing:return
    if action=="bay" and not started and panel.visible:
        closing=true
        stash_draft()
        get_window().set_meta("fleet_index",panel.selected)
        Session.show_base(get_tree(),"fit")
        return
    super(action,id,lane)

func _end():
    if clearing or closing:return
    clearing=true
    if current_id>=0 and captured:_handover()
    _capture(false)
    paused=false
    hidden=false
    panel.hide()
    cannon.overlay.hide()
    cannon.optics.hide()
    if op.result!="胜利":
        finish_salvage()
        return
    # Freeze the battle order. Survivors stop firing and the enemy withdraws.
    # Wreck physics may settle, but no one accrues capture time or more damage.
    for t in field.walkers:
        for gun in t.gun.guns.values():gun.fx.clear_all()
        if t.disabled:continue
        if t.team==1:
            t.node.hide()
            continue
        if not t.node.armor.can_move():continue
        if cleanup_id==-1 or (op.roster[t.uid].owner=="player" and op.roster[cleanup_id].owner!="player") or t.uid==current_id:
            cleanup_id=t.uid
    field.pause_wrecks(false)
    get_window().content_scale_size=Vector2i(1600,900)
    salvage.open_map()
    print("RECOVERY READY  ",token,"   driver=",cleanup_id)

func can_drive_salvage()->bool:
    return clearing and not closing and cleanup_id>=0

func drive_salvage():
    if not can_drive_salvage() or not salvage.map_open:return
    salvage.close_map()
    _prepare_cockpit(units[cleanup_id])
    field.zoom=false
    _drive(cleanup_id)
    cannon.overlay.hide()
    cannon.optics.hide()

func _map():
    _capture(false)
    field.pause_wrecks(false)
    cannon.overlay.hide()
    cannon.optics.hide()
    salvage.open_map()

func _summary()->Dictionary:
    var losses:={"player":0,"ally":0,"enemy":0}
    var deployed:Dictionary=losses.duplicate()
    var status:Dictionary={}
    var wreck_sites:Array=[]
    var damage:=0
    for t in field.walkers:
        var owner_id:String=op.roster[t.uid].owner
        deployed[owner_id]+=1
        if t.disabled:
            losses[owner_id]+=1
            var at:=_position(t)
            wreck_sites.append({"uid":t.uid,"x":at.x,"z":at.z})
        if owner_id=="player":
            status[str(t.uid)]="失能归队" if t.disabled else "出战归队"
            for amount in t.node.armor.damage.values():
                if amount>0:damage+=1
    var summary:={"token":token,"result":op.result,"reason":op.reason,"elapsed":op.elapsed,
        "score":op.score.duplicate(),"losses":losses,"damage":damage,"marks":salvage.records(),
        "deployed":deployed,"unit_status":status,"wreck_sites":wreck_sites}
    if not campaign.is_empty():summary.campaign=campaign.duplicate(true)
    if op.mission:summary.mission_stats=op.mission.stats()
    return summary

func finish_salvage():
    if closing or not clearing or op.result.is_empty():return
    if op.result=="胜利" and (not salvage.map_open or not salvage.confirm_dispatch()):return
    closing=true
    _capture(false)
    var report:Dictionary=ledger.settle(_summary())
    if report.is_empty():
        closing=false
        _retry_save()
        return
    print("SORTIE SETTLED ",report.result," marks=",report.marks.size()," inventory=",report.items," net=",report.net)
    if campaign.get("mission",{}).has("story"):get_window().set_meta("show_telegram",true)
    _cancel_campaign()
    if op.result=="胜利":
        field.pause_wrecks(true)
        salvage.ack(report)
    else:
        Session.show_base.call_deferred(get_tree(),"report")

func read_report():
    if reading or not closing or salvage.report.is_empty():return
    reading=true
    await salvage.remove_sheet()
    Session.show_base(get_tree(),"report")

func _retry_save():
    if not rejected:
        rejected=ConfirmationDialog.new()
        rejected.title="战报尚未入账"
        rejected.ok_button_text="重试结算"
        rejected.cancel_button_text="放弃本次收益并返回"
        rejected.confirmed.connect(finish_salvage)
        rejected.canceled.connect(_discard_unpaid)
        layer_cleanup.add_child(rejected)
    rejected.dialog_text=ledger.error+"\n请确认档案可写后重试。"
    rejected.popup_centered()

func _discard_unpaid():
    closing=true
    _cancel_campaign()
    # The failed transaction kept the last committed company intact. Never
    # switch this commander to the fallback profile by losing the account.
    if campaign.is_empty():Session.show_base.call_deferred(get_tree(),"hangar")
    else:get_tree().change_scene_to_file.call_deferred(THEATER)

func _process(dt:float):
    if closing:return
    if not clearing:
        super(dt)
        if not clearing:salvage.tick(dt)
        return
    for t in field.walkers:
        if t.wreck:t.wreck.refresh()
    if captured:
        advance(dt,look.axes())
        rig.refresh_bounds()
        _frame()
        cannon.sync_visuals(units[current_id].shadows)
        cannon.overlay.queue_redraw()
        field.contact_shadows()
    salvage.tick(dt)

func _input(event:InputEvent):
    if not is_node_ready():return
    if closing:
        if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ENTER,KEY_KP_ENTER]:
            get_viewport().set_input_as_handled()
            read_report()
        return
    if not clearing:
        super(event)
        return
    if event is InputEventKey and event.pressed and not event.echo:
        match event.keycode:
            KEY_M,KEY_ESCAPE:
                if captured:_map()
                elif salvage.armed and event.keycode==KEY_ESCAPE:salvage.cancel_confirmation()
                elif event.keycode==KEY_M:drive_salvage()
                get_viewport().set_input_as_handled()
            KEY_TAB:
                if captured:view=1-view
    if not captured:return
    if event is InputEventMouseMotion:look.mouse(self,event.screen_relative)
    if event is InputEventKey and event.keycode==KEY_C and not event.echo:
        if event.pressed:look.hold(self)
        else:look.release(self)

func _notification(what):
    if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and not audit and clearing and captured:
        _map()
