extends "../battle.gd"
## Shared formation controller. Only independent exercises may change the objective.
const EXERCISES=["","escort","intercept","support","defense","assault","recover"]
var exercise:=0
var zone_mesh:MeshInstance3D
var case_mesh:MeshInstance3D
var committing:=false
const Supply=preload("../../career/supply.gd")
var ledger
var campaign:Dictionary={}

# Keep player orders separate from the two legacy AI staging lanes. They are
# only consulted while the entire preflighted formation is being materialized.
func _drop(row,lane:int)->Vector3:
    if committing and row.owner=="player":return panel.plan.positions[row.id]
    # At first muster, keep allied traffic behind the player's deployment band.
    # Scripted survivors and vanguards must still spawn at mission coordinates.
    if committing and row.owner=="ally" and (not op.mission or op.mission.drop(row.id,spawns[lane])==spawns[lane]):
        for z in [153.,159.,165.]:
            var p:=Vector3(spawns[lane].x,0,z)
            if field.walkers.any(func(unit):return _position(unit).distance_to(p)<5.5):continue
            if solids.any(func(box):return box.grow(1.8).has_point(p)):continue
            return p
    return super(row,lane)

func _deploy(id:int,lane:int)->bool:
    if not super(id,lane):return false
    if committing and op.roster[id].owner=="player":
        var unit=units[id]
        unit.gun.face=panel.plan.headings[id]
        unit.node.reset(panel.plan.positions[id],unit.gun.face)
        unit.node.refresh_bounds()
        unit.center=unit.node.frame.global_position
    return true

func _deployment_lane(p:Vector3)->int:
    return int(p.x>=80.)

func launch_formation()->bool:
    if committing or started or not panel.visible:return false
    var plan=panel.plan
    message=plan.check(self)
    if message!="":return false
    # All positions and the combined cost were checked before the first debit.
    # Deploy AI wingmen first without ticking the simulation. Hand control to
    # the regular driver command to spawn the convoy and allies exactly once.
    committing=true
    for id in plan.role.size():
        if plan.role[id]==plan.AUTO:
            if not _deploy(id,_deployment_lane(plan.positions[id])):
                committing=false
                push_error("Invalid preflighted formation")
                return false
    var pilot:int=plan.pilot()
    super.command("drive",pilot,_deployment_lane(plan.positions[pilot]))
    committing=false
    if started and not has_method("configure_draft") and get_window().has_meta("field_draft"):get_window().remove_meta("field_draft")
    return started

func _mark_zone():
    super()
    zone_mesh=get_child(-1)

func _mark_case():
    super()
    case_mesh=get_child(-1)

func refresh_landmarks():
    var area:bool=not op.mission or op.mission.truck_team<0
    var sealed:bool=op.mission!=null and op.mission.kind=="recover"
    if area and not zone_mesh:_mark_zone()
    if sealed and not case_mesh:_mark_case()
    if zone_mesh:zone_mesh.visible=area
    if case_mesh:case_mesh.visible=sealed

func _ready():
    panel.free()
    panel=preload("terminal.gd").new()
    panel.campaign=campaign
    var independent:=has_method("configure_draft")
    if independent:call("configure_draft",panel.plan)
    else:exercise=get_window().get_meta("exercise_index",0)
    super()
    if not independent and get_window().has_meta("field_draft"):
        var saved=get_window().get_meta("field_draft")
        get_window().remove_meta("field_draft")
        panel.plan.role=saved.role.duplicate()
        panel.plan.positions=saved.positions.duplicate()
        panel.plan.headings=saved.headings.duplicate()
    # An incomplete walker may sit out without preventing its wingmen deploying.
    for id in panel.plan.role.size():
        if op.roster[id].status!="reserve":panel.plan.role[id]=panel.plan.HOLD
    if panel.plan.pilot()<0:
        for id in panel.plan.role.size():
            if op.can_deploy(id):
                panel.plan.assign(id,panel.plan.PILOT)
                break
    panel._sync()
    if not independent and get_window().has_meta("fleet_index"):
        panel.select_unit(get_window().get_meta("fleet_index"))
    DisplayServer.window_set_title("THE THING   /   07   ·   轧钢区战术标绘台")

func _prepare_roster(win):
    super(win)
    if win.has_meta("company_ledger"):
        ledger=win.get_meta("company_ledger")
        for machine in ledger.fleet:
            var row=op.roster[machine.id]
            row.name=machine.name
            row.pilot=machine.pilot
            row.cost=ledger.dp_cost(machine.id)
            row.reinforced=machine.slots.armor=="reinforced"
            var loadout=Catalog.from_slots(machine.slots)
            var armor=Supply.find(machine.slots.armor)
            if machine.id==0 and loadout.weapon:player_weapon=loadout.weapon
            row.weapon_name=loadout.weapon_label(true)
            row.armor_name=armor.display_name if armor else "缺少主甲"
            if not ledger.ready(machine.id):row.status="unavailable"
    if exercise>0:op.assign_mission({"kind":EXERCISES[exercise]})

func _loadout(row):
    if row.owner!="player" or not ledger:return super(row)
    var slots=ledger.fleet[row.id].slots
    return Catalog.from_slots(slots)

func next_exercise(direction:=1):
    if started or not panel.visible or has_method("cancel_sortie"):return
    exercise=wrapi(exercise+direction,0,EXERCISES.size())
    get_window().set_meta("exercise_index",exercise)
    message=""
    _prepare_roster(get_window())
    refresh_landmarks()
    panel.op=op
    panel._sync()

func command(action:String,id:int=-1,lane:int=0):
    if action=="bay" and panel.visible and (not started or op.result!=""):
        get_window().set_meta("fleet_index",panel.selected)
        if not started:stash_draft()
    if action in ["drive","ai"] and not started and not (audit and has_method("configure_draft")):return
    if action=="retry" and op.result!="" and panel.visible:
        get_tree().change_scene_to_file("res://showcase/battle/plotting/station.tscn")
        return
    super(action,id,lane)

func stash_draft():
    # Plain values only. Do not retain a previous scene, machine or ledger.
    var draft=panel.plan
    get_window().set_meta("field_draft",{"role":draft.role.duplicate(),"positions":draft.positions.duplicate(),"headings":draft.headings.duplicate()})

func _input(e:InputEvent):
    if e is InputEventKey and e.pressed and not e.echo:
        if panel.visible and e.keycode==KEY_ESCAPE and panel.cancel_local():
            get_viewport().set_input_as_handled()
            return
        if panel.visible and e.keycode==KEY_F6:
            panel.change_paper()
            get_viewport().set_input_as_handled()
            return
        if panel.visible and not started and e.keycode in [KEY_ENTER,KEY_KP_ENTER]:
            panel.commit_plan()
            get_viewport().set_input_as_handled()
            return
        if e.keycode==KEY_F11:
            var w=get_window()
            w.mode=Window.MODE_WINDOWED if w.mode==Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
            get_viewport().set_input_as_handled()
            return
        if panel.visible and e.keycode==KEY_T and not started and not has_method("cancel_sortie"):
            next_exercise(-1 if e.shift_pressed else 1)
            get_viewport().set_input_as_handled()
            return
    super(e)
