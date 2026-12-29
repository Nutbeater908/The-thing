extends Node
## Drive the shipped controls with an isolated profile, including rollback and re-entry.
const Session=preload("../career/session.gd")
var tree:SceneTree
var folder:=""
var total:=0
var failures:=0
var args:=OS.get_cmdline_user_args()
func _ready():
    tree=get_tree()
    for arg in args:
        if arg.begins_with("--shots="):folder=arg.trim_prefix("--shots=")
    run.call_deferred()

func check(ok:bool,label:String):
    total+=1
    if not ok:
        failures+=1
        push_error("FAIL "+label)
    else:print("PASS ",label)

func snap(tag:String):
    if folder=="" or DisplayServer.get_name()=="headless":return
    await tree.process_frame
    await tree.process_frame
    await RenderingServer.frame_post_draw
    check(get_viewport().get_texture().get_image().save_png(folder.path_join(tag+".png"))==OK,"shot "+tag)

func click(t,key):
    var b:Button=t.board.buttons[key]
    if not b.is_visible_in_tree() or b.disabled:
        check(false,"unavailable action "+key)
        return
    b.pressed.emit()

func at(t,pos:Vector2,btn:=MOUSE_BUTTON_LEFT):
    var e:=InputEventMouseButton.new()
    e.button_index=btn
    e.position=t.atlas.project(pos)
    e.pressed=true
    t.atlas.gui_input.emit(e)

func layout(t):
    var boxes:Array[Rect2]=[]
    var clean:=true
    for b in t.board.buttons.values():
        if not b.visible:continue
        var rect:Rect2=b.get_global_rect()
        for other in boxes:
            if rect.intersects(other):clean=false
        if not Rect2(Vector2.ZERO,t.size).encloses(rect) or rect.intersects(t.atlas.get_global_rect()):clean=false
        boxes.append(rect)
    check(clean,"distinct command controls")

func run():
    tree.change_scene_to_file(Session.THEATER)
    await tree.scene_changed
    var t=tree.current_scene
    var ledger=t.ledger
    check(ledger._path.contains("career_test") and not t.blocked,"isolated save")
    if failures:
        await finish()
        return
    if "--resume-front" in args:
        check(ledger.sorties==1 and ledger.last_report.has("campaign") and t.sim.minute>6 and t.speed==0,"report and clock on restart")
        check(ledger.fleet[0].slots.weapon_r=="b8b_ap","fitting survived reboot")
        if ledger.last_report.get("result")=="胜利":check(t.sim.sites[7].owner==0,"held bridge on restart")
        await snap("08-restart")
        await finish()
        return
    t._set_speed(0)
    layout(t)
    check(t.sim.units.size()==24 and t.sim.sites.size()==15 and t.sim.minute==0,"opening order")
    await snap("01-theater")
    var snapshot=t.world.encode()
    click(t,"trial")
    layout(t)
    check(t.draft==snapshot and not t.board.buttons.claim_blue.disabled,"trial snapshot")
    at(t,t.sim.sites[7].pos)
    if t.site!=7:t.select(-1,7,t.sim.sites[7].pos)
    click(t,"claim_blue")
    check(t.sim.sites[7].owner==0,"capture middle bridge")
    click(t,"supply_blue")
    click(t,"supply_red")
    check(t.sim.units.size()==26,"two-sided reserves")
    click(t,"win_red")
    check(t.sim.sites[7].owner==1,"force local result")
    click(t,"warp")
    check(t.world.player.distance_to(t.point)<.6,"move player")
    t.select(0,-1,t.sim.units[0].pos)
    at(t,Vector2(12,20),MOUSE_BUTTON_RIGHT)
    check(t.sim.units[0].issued and t.sim.units[0].goal.distance_to(Vector2(12,20))<1.,"manual order")
    await snap("02-command")
    click(t,"60")
    while t.accelerated>0:await tree.process_frame
    check(t.sim.minute==60 and t.speed==0,"skip an hour")
    await snap("03-changes")
    click(t,"undo")
    check(t.world.encode()==snapshot and ledger.campaign_state==snapshot and t.draft=="","no trial leakage")
    click(t,"trial")
    click(t,"360")
    while t.accelerated>0:await tree.process_frame
    check(t.sim.minute==360 and t.sim.events.size()>8,"long-running fronts")
    click(t,"reset")
    check(t.sim.minute==0 and t.sim.units.size()==24,"local reset")
    t.select(-1,4,t.sim.sites[4].pos)
    click(t,"supply_blue")
    click(t,"keep")
    check(ledger.campaign_state==t.world.encode() and t.sim.units.size()==25 and t.draft=="" and ledger.ip==300,"commit without payment")
    at(t,Vector2(15,12.4),MOUSE_BUTTON_RIGHT)
    check(t.speed>0 and not t.world.route.is_empty(),"right-click march")
    for i in 50:
        if t.speed==0:break
        t._process(.26)
    check(not t.nearby.is_empty() and t.speed==0 and t.world.route.is_empty(),"automatic pause at contact")
    if failures>0 or t.nearby.is_empty() or "--map-only" in args:
        await snap("04-contact")
        await finish()
        return
    var minute=t.sim.minute
    var engagement:Dictionary=t.world.encounter()
    print("ENCOUNTER ",engagement)
    await snap("04-contact")
    click(t,"fight")
    await tree.scene_changed
    var b=tree.current_scene
    check(b.campaign.name==engagement.name and not b.started,"campaign briefing")
    await snap("05-briefing")
    # Cancel returns directly to the map. The bay key now opens live refitting.
    b.panel.buttons.exercise.pressed.emit()
    await tree.scene_changed
    t=tree.current_scene
    check(t.sim.minute==minute and t.world.encounter()==engagement and not tree.root.has_meta("campaign_engagement"),"cancel preserves front")
    click(t,"fight")
    await tree.scene_changed
    b=tree.current_scene
    b.set_process(false)
    b.panel.select_unit(2)
    b.panel.buttons.wing.pressed.emit()
    b.panel.buttons.commit.pressed.emit()
    check(b.started and b.captured and b.units.has(0) and b.units.has(1) and b.units.has(2),"fleet enters battle")
    if failures:
        await finish()
        return
    b._menu(true)
    b.panel.buttons.watch.pressed.emit()
    check(not b.captured and not b.paused and b.current_id<0,"AI command")
    if "--natural" in args:
        for i in 4300:
            b.step_battle(.05)
            if b.op.result!="":break
            if i%10==0:await tree.process_frame
    else:
        var killed:=false
        for bot in b.field.walkers:
            if bot.team==1 and not killed:
                bot.node.armor.damage.HUMAN=1000
                killed=true
        b.op.holder=0
        b.op.progress=1.
        b.op.score[0]=59.97
        b.op.elapsed=55.
        b.units[0].node.reset(Vector3(68,0,80),-PI*.5)
        b.step_battle(.06)
    print("SORTIE RESULT ",b.op.result," ",b.op.elapsed)
    if b.op.result=="胜利":
        check(b.salvage.map_open,"victory opens cleanup")
        if not b.salvage.buttons.all.disabled:b.salvage.buttons.all.pressed.emit()
        b.salvage.buttons.finish.pressed.emit()
        check(b.closing and b.salvage.report.get("token")==b.token,"dispatch signed")
        if failures:
            await finish()
            return
        b.salvage.buttons.report.pressed.emit()
    elif b.op.result=="":
        check(false,"combat incomplete")
        await finish()
        return
    await tree.scene_changed
    var base=tree.current_scene
    check(base.page=="report" and ledger.sorties==1 and ledger.last_report.campaign==engagement,"one report")
    var r:Dictionary=ledger.last_report
    base.archive.skip()
    await snap("06-report")
    base.archive.buttons.next.pressed.emit()
    check(base.page=="settlement" and base.ledger==ledger,"settlement")
    base.archive.buttons.again.pressed.emit()
    for frame in 2:await tree.process_frame
    check(base.page=="hangar" and base.hangar.visible,"company hangar")
    if ledger.ip>=890:
        check(ledger.buy("b8b_ap") and ledger.equip(0,"weapon_r","b8b_ap"),"purchase with campaign income")
    base.hangar.buttons.map.pressed.emit()
    await tree.scene_changed
    t=tree.current_scene
    check(t.sim.minute==minute+ceili(r.elapsed/5.) and t.sim.locked.is_empty(),"other fronts advanced")
    var red:=0
    for id in engagement.ids:
        if t.sim.units[id].team==1:red+=t.sim.units[id].hp
    check(engagement.red-red==r.losses.enemy,"losses propagated once")
    if r.result=="胜利":check(t.sim.sites[7].owner==0,"bridge changed hands")
    await snap("07-return")
    click(t,"base")
    await tree.scene_changed
    base=tree.current_scene
    check(not tree.root.has_meta("campaign_engagement") and base.page=="hangar" and base.ledger==ledger,"base return")
    await snap("09-base")
    base.hangar.buttons.map.pressed.emit()
    await tree.scene_changed
    t=tree.current_scene
    check(t.ledger==ledger and t.speed==0 and t.world.encode()==ledger.campaign_state,"paused return from depot")
    await finish()

func finish():
    if tree.current_scene:tree.current_scene.queue_free()
    for i in 12:await tree.process_frame
    print("FRONT CHECKS ",total-failures,"/",total)
    tree.quit(1 if failures else 0)
