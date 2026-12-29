extends Control
## Strategic clock, player orders and reversible command trials.
const World=preload("world.gd")
const Session=preload("../career/session.gd")
const Atlas=preload("atlas.gd")
const Board=preload("operations_board.gd")
var world=World.new()
var book=preload("dossier.gd").new()
var desk=preload("mission_desk.gd").new()
var atlas=Atlas.new()
var board=Board.new()
var ledger
var sim=world.sim
var speed:=1
var last_speed:=1
var time_left:=0.
var accelerated:=0
var save_timer:=0.
var dirty:=false
var switching:=false
var blocked:=false
var draft:=""
var site:=-1
var unit:=-1
var point:=World.HOME
var picked:=false
var flash:=""
var expires:=0.
var alert:=""
var nearby:Dictionary={}
var tracking:=-1
var follow_check:=0
var audit:="--audit" in OS.get_cmdline_user_args() or "--front-test" in OS.get_cmdline_user_args()

func _ready():
    var win=get_window()
    win.content_scale_size=Vector2i(1440,810)
    DisplayServer.window_set_title("THE THING    /    北河工业区    ·    战区地图    V8")
    if not audit:Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
    ledger=Session.account(win)
    if win.has_meta("campaign_engagement"):win.remove_meta("campaign_engagement")
    if win.has_meta("ledger_blocked"):
        blocked=true
        alert=ledger.error
    elif not ledger.campaign_state.is_empty():
        if not world.restore(ledger.campaign_state):
            blocked=true
            alert="战区存档无法读取，已暂停写入"
        else:speed=0
    else:dirty=true
    if blocked:speed=0
    world.standings[world.side]=ledger.service.reputation
    var bg:=ColorRect.new()
    bg.color=Color("0a1013")
    bg.mouse_filter=MOUSE_FILTER_IGNORE
    add_child(bg)
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(atlas)
    add_child(board)
    desk.setup(self)
    book.setup(self)
    atlas.dispatch=world.dispatch
    board.setup(self)
    atlas.setup(world.sector,sim)
    var saved=win.get_meta("theater_camera",{})
    if not saved.is_empty() and saved.get("ledger")==ledger.get_instance_id():
        atlas.zoom=saved.zoom
        atlas.center=saved.center
        atlas._camera_update()
    if win.has_meta("theater_camera"):win.remove_meta("theater_camera")
    atlas.gui_input.connect(_map_input)
    _sync()
    if win.has_meta("show_telegram"):
        win.remove_meta("show_telegram")
        book.open()
    print("FRONT READY / ",sim.minute," minutes, ",sim.units.size()," groups, ",sim.sites.size()," sites")

func _sync():
    if unit>=0 and (unit>=sim.units.size() or sim.units[unit].hp<=0):unit=-1
    if unit>=0:point=sim.units[unit].pos
    if site>=0:point=sim.sites[site].pos
    if not picked:point=world.player
    nearby=world.encounter()
    if desk.opened:desk._refresh()
    atlas.highlighted_job=desk.highlight()
    atlas.player=world.player
    atlas.route=world.route
    atlas.selected_point=point if picked and unit<0 and site<0 else Vector2.INF
    atlas.selected_site=site
    atlas.selected_unit=unit
    atlas.refresh()
    board.sync()

func notify(text:String):
    flash=text
    expires=5.
    board.queue_redraw()

func _set_speed(factor:int):
    if blocked:return
    accelerated=0
    time_left=0.
    speed=factor
    if speed>0:last_speed=speed
    board.sync()

func _process(dt:float):
    if switching:return
    if expires>0.:
        expires-=dt
        if expires<=0.:
            flash=""
            board.queue_redraw()
    if blocked:return
    var count:=0
    if accelerated>0:count=mini(accelerated,6)
    elif speed>0:
        time_left+=minf(dt,.35)*speed*2.
        count=mini(floori(time_left),8)
        time_left-=count
    if count>0:
        for i in count:
            var stop:String=world.tick()
            dirty=true
            if accelerated>0:accelerated-=1
            if stop!="" and draft.is_empty():
                _set_speed(0)
                if stop.begins_with("第一章"):book.open()
                notify(stop)
                break
            if tracking>=0 and sim.minute>=follow_check:
                if sim.units[tracking].hp>0 and not world.route.is_empty():
                    world.march(sim.units[tracking].pos)
                else:tracking=-1
                follow_check=sim.minute+2
        _sync()
    if dirty and draft.is_empty():
        save_timer+=dt
        if save_timer>15.:save_world()

func save_world()->bool:
    if blocked or not draft.is_empty():return false
    if not dirty:return true
    save_timer=0.
    if not ledger.save_campaign(world.encode(),world.standings[world.side]):
        _set_speed(0)
        alert=ledger.error
        board.queue_redraw()
        return false
    alert=""
    dirty=false
    return true

func _notification(what):
    if not is_node_ready() or switching:return
    if what==NOTIFICATION_WM_CLOSE_REQUEST or (what==NOTIFICATION_APPLICATION_FOCUS_OUT and not audit):
        if draft.is_empty():save_world()
        _set_speed(0)

func _exit_tree():
    if dirty and not switching and not blocked and draft.is_empty() and ledger:save_world()

func _map_input(e):
    if not e is InputEventMouseButton or not e.pressed or blocked:return
    if e.button_index not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:return
    if not atlas._overlay.visible:
        action("marks")
        return
    var job_id:int=atlas.pick_job(e.position)
    if job_id>=0 and e.button_index==MOUSE_BUTTON_LEFT:
        book.opened=false
        desk.open(job_id)
        return
    var u:int=atlas.pick_unit(e.position)
    var s:int=atlas.pick_site(e.position)
    var destination:Vector2=atlas.unproject(e.position)
    if u>=0:destination=sim.units[u].pos
    elif s>=0:destination=sim.sites[s].pos
    if not Rect2(0,0,30.01,30.01).has_point(destination):return
    if e.button_index==MOUSE_BUTTON_RIGHT:
        if not draft.is_empty() and unit>=0:
            notify("调令已下达，推进时间执行" if sim.order(unit,destination) else "该部队无法接令")
            dirty=true
        else:
            select(u,s,destination)
            move_squad()
    else:
        if u>=0 and s>=0 and unit==u:u=-1
        select(u,s,destination)
    _sync()

func select(u:int,s:int,p:Vector2):
    picked=true
    unit=u
    site=s if u<0 else -1
    point=p
    flash=""
    _sync()

func locate():
    var options:Array[int]=[]
    for t in sim.units:
        if t.team!=world.side and t.hp>0 and t.foe>=0:options.append(t.id)
    if options.is_empty():
        for t in sim.units:
            if t.team!=world.side and t.hp>0:options.append(t.id)
    if options.is_empty():
        notify("当前没有活动敌军")
        return
    options.sort_custom(func(a,b):return sim.units[a].pos.distance_to(world.player)<sim.units[b].pos.distance_to(world.player))
    var idx:=options.find(unit)
    var target:int=options[(idx+1)%options.size()]
    select(target,-1,sim.units[target].pos)
    if atlas.zoom>1.:atlas.focus(point)
    notify("已选中交战部队" if sim.units[unit].foe>=0 else "暂未交火，已选中敌军")

func move_squad():
    if blocked:return
    world.march(point)
    tracking=unit
    follow_check=sim.minute+2
    if not world.route.is_empty():
        dirty=true
        if speed==0:_set_speed(1)
        notify("行军中  /  接敌或抵达时暂停" if draft.is_empty() else "推演中  /  分队行军")
    else:notify("分队已在此处")
    _sync()

func _ready_to_fight()->bool:
    for i in ledger.fleet.size():
        if ledger.ready(i):return true
    return false

func enter_battle():
    if blocked or switching or not draft.is_empty():return
    var entry:Dictionary=world.encounter()
    if entry.is_empty():
        notify("尚未接敌，请靠近一支敌方部队")
        return
    if not _ready_to_fight():
        notify("需要先在整备基地补齐装备")
        return
    _set_speed(0)
    world.route.clear()
    world.pursuing=false
    dirty=true
    if not save_world():return
    switching=true
    _remember_view()
    get_window().set_meta("campaign_engagement",entry)
    get_tree().change_scene_to_file(Session.FIELD)

func _remember_view():
    get_window().set_meta("theater_camera",{"ledger":ledger.get_instance_id(),"center":atlas.center,"zoom":atlas.zoom})

func _return_base(page:="hangar"):
    if switching:return
    if not draft.is_empty():
        notify("先保留或撤销推演")
        return
    if not blocked and not save_world():return
    switching=true
    _remember_view()
    Session.show_base(get_tree(),page)

func start_trial():
    if not draft.is_empty() or blocked:return
    if not save_world():return
    desk.opened=false
    book.opened=false
    draft=world.encode()
    _set_speed(0)
    notify("推演已暂停，可改变任意一方的战局")
    _sync()

func finish_trial(keep:bool):
    if draft.is_empty():return
    _set_speed(0)
    desk.opened=false
    book.opened=false
    var previous:=draft
    if keep:
        draft=""
        dirty=true
        if not save_world():
            draft=previous
            _sync()
            return
    else:
        if not world.restore(previous):
            alert="推演前快照损坏，请重新打开地图"
            return
        draft=""
        dirty=false
    picked=false
    tracking=-1
    site=-1
    unit=-1
    notify("局势已保存，接敌后按 F6 参战" if keep else "已恢复推演前的局势")
    _sync()

func _intervene(action:String):
    if draft.is_empty():return
    var ok:=false
    var side:=1 if action.ends_with("_red") else 0
    var affected:=site if site>=0 else world.nearest_site(point,3.)
    match action:
        "supply_blue","supply_red":
            ok=sim.reinforce(side,point)
            notify("已投放一支增援部队" if ok else "该方已达编制上限")
        "claim_blue","claim_red":
            ok=sim.capture(affected,side)
            notify("已改变据点归属" if ok else "请选择据点或附近 3 公里内的位置")
        "win_blue","win_red":
            ok=sim.resolve(point,side,1 if side==0 else 7,7 if side==0 else 1)
            notify("已裁定局部战果，推进时间观察撤退")
        "warp":
            world.pursuing=false
            world.player=world.sector.nearest(point)
            world.route.clear()
            world.held_minutes=0
            tracking=-1
            ok=true
            notify("分队已转移，保留局势后可参战")
        "reset":
            world.reset()
            atlas.reset_view()
            tracking=-1
            picked=false
            unit=-1
            site=-1
            _set_speed(0)
            ok=true
            notify("已从开局重新推演，机库与资产不变")
    if ok:dirty=true
    _sync()

func action(key:String):
    if switching:return
    if key in ["base","hangar","fit","shop"]:
        _return_base("hangar" if key=="base" else key)
        return
    if blocked:return
    if book.LABELS.has(key):
        book.action(key)
        return
    if desk.LABELS.has(key):
        if key in ["jobs","orders"]:book.opened=false
        desk.action(key)
        return
    match key:
        "relief":atlas.toggle_relief()
        "marks":atlas._overlay.visible=not atlas._overlay.visible
        "pause":_set_speed(0 if speed>0 or accelerated>0 else last_speed)
        "1","4","12":_set_speed(int(key))
        "home":
            atlas.reset_view()
            picked=false
            site=-1
            unit=-1
        "stop":
            world.route.clear()
            world.pursuing=false
            tracking=-1
            dirty=true
            _set_speed(0)
            notify("本队停止行军")
        "locate":locate()
        "move":move_squad()
        "fight":enter_battle()
        "trial":start_trial()
        "undo","keep":finish_trial(key=="keep")
        "10","60","360":
            if draft.is_empty():return
            _set_speed(0)
            accelerated=int(key)
            flash=""
        _: _intervene(key)
    if not switching:_sync()

func _input(e):
    if not e is InputEventKey or not e.pressed or e.echo or switching:return
    var screen=get_viewport()
    match e.keycode:
        KEY_SPACE:action("pause")
        KEY_1:action("1")
        KEY_2:action("4")
        KEY_3:action("12")
        KEY_HOME:action("home")
        KEY_H:action("dossier")
        KEY_J:action("back" if desk.opened else "jobs")
        KEY_F9:action("trial" if draft.is_empty() else "undo")
        KEY_ESCAPE:
            if book.opened:book.close()
            elif desk.opened:desk.close()
            elif not draft.is_empty():action("undo")
            else:action("base")
        KEY_F3:action("base")
        KEY_V:action("relief")
        KEY_TAB:action("marks")
        KEY_F6:action("fight")
        KEY_C:action("locate")
        _:return
    screen.set_input_as_handled()
