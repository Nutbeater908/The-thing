extends Node
## No real saves or keyboard injection. All orders run through the shipped controls.
const Session=preload("../career/session.gd")
var tree:SceneTree
var args:=OS.get_cmdline_user_args()
var folder:=""
var kind:="support"
var checks:=0
var errors:=0
func _ready():
    tree=get_tree()
    for arg in args:
        if arg.begins_with("--shots="):folder=arg.trim_prefix("--shots=")
        if arg.begins_with("--case="):kind=arg.trim_prefix("--case=")
    run.call_deferred()

func check(ok:bool,label:String):
    checks+=1
    if not ok:
        errors+=1
        push_error("FAIL "+label)
    else:print("PASS ",label)

func snap(tag:String):
    if folder=="" or DisplayServer.get_name()=="headless":return
    await tree.process_frame
    await tree.process_frame
    await RenderingServer.frame_post_draw
    check(get_viewport().get_texture().get_image().save_png(folder.path_join(kind+"-"+tag+".png"))==OK,"shot "+tag)

func press(t,key):
    var b:Button=t.board.buttons[key]
    if not b.is_visible_in_tree() or b.disabled:
        check(false,"unavailable action "+key)
        return
    b.pressed.emit()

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
    t._set_speed(0)
    var d=t.world.dispatch
    check(ledger._path.contains("career_test") and not t.blocked,"isolated archive")
    if "--reopen" in args:
        check(ledger.sorties==1 and ledger.service.wins==1 and ledger.service.reputation>0,"paid task on restart")
        check(ledger.last_report.campaign.mission.kind==kind and d.active_id<0,"task completed and removed")
        press(t,"jobs")
        press(t,"journal")
        await snap("log")
        await finish()
        return
    if "--continue" not in args:
        check(d.jobs.size()>=8 and d.convoys.size()>=2,"two armies with moving transports")
        await snap("map")
        var initial=t.world.encode()
        press(t,"trial")
        press(t,"orders")
        layout(t)
        for key in ["crisis","new_truck","gen_support","gen_defense","gen_escort","gen_intercept"]:
            press(t,key)
            check(t.desk.selection>=0,"trial "+key)
        press(t,"gen_"+kind)
        press(t,"jump")
        check(d.active_id==t.desk.selection and t.nearby.has("mission"),"test dispatch to contact")
        await snap("trial")
        press(t,"fail_job")
        check(d.active_id<0,"trial defeat")
        press(t,"gen_"+kind)
        press(t,"pass_job")
        press(t,"undo")
        check(initial==t.world.encode() and ledger.ip==300 and ledger.service.wins==0,"reversible orders, no cash")
        press(t,"jobs")
        layout(t)
        press(t,"north")
        check(not t.board.buttons.accept.visible,"cannot accept enemy contracts")
        press(t,"south")
        var ix:=-1
        for i in t.desk.rows.size():
            if d.find(t.desk.rows[i]).kind==kind:ix=i
        if ix<0:
            check(false,"available contract")
            await finish()
            return
        press(t,"job%d"%ix)
        await snap("orders")
        var id:int=t.desk.selection
        press(t,"accept")
        check(d.active_id==id,"accept "+kind)
        if "--accept-only" in args:
            await finish()
            return
    else:
        check(d.active_id>=0 and d.find(d.active_id).kind==kind,"accepted task restored")
        press(t,"jobs")
        press(t,"accept")
    t.set_process(false)
    for i in 210:
        if not t.world.pursuing:break
        t._process(.3)
    check(t.nearby.has("mission") and t.speed==0,"auto pursuit and pause")
    if errors>0:
        await finish()
        return
    var mission=t.nearby.mission.duplicate(true)
    var min0:int=t.sim.minute
    print("ARRIVED ",kind," ",min0," ",t.nearby.name," forces ",t.nearby.blue," / ",t.nearby.red)
    await snap("arrival")
    press(t,"accept")
    await tree.scene_changed
    var b=tree.current_scene
    check(b.campaign.mission==mission and b.op.mission.kind==kind,"briefing carries target")
    await snap("briefing")
    b.panel.buttons.exercise.pressed.emit()
    await tree.scene_changed
    t=tree.current_scene
    check(t.world.dispatch.active_id==mission.id and t.sim.minute==min0,"back to mission without settling")
    press(t,"fight")
    await tree.scene_changed
    b=tree.current_scene
    b.set_process(false)
    b.panel.select_unit(2)
    b.panel.buttons.wing.pressed.emit()
    check(not b.panel.buttons.commit.disabled,"legal squad orders")
    b.panel.buttons.commit.pressed.emit()
    check(b.started and b.units.has(0) and b.units.has(1) and b.units.has(2),"squad deployed")
    if errors>0:
        await finish()
        return
    # The new terminal launches a piloted formation. Issue watch orders so
    # every pilot fights with the same AI used by a normal field command.
    b._menu(true)
    if "--withdraw" in args:
        b.panel.guard.flip_cover()
        b.panel.guard.user_set(1.)
    else:
        b.panel.buttons.watch.pressed.emit()
        for i in 3000:
            b.step_battle(.05)
            if b.op.result!="":break
            if i%10==0:await tree.process_frame
    var outcome:String=b.op.result
    print("TACTICAL ",kind," ",outcome," duration=",b.op.elapsed," reason=",b.op.reason)
    if outcome=="":
        check(false,"mission reaches result")
        await finish()
        return
    if outcome=="胜利":
        check(b.salvage.map_open,"cleanup phase")
        b.salvage.buttons.all.pressed.emit()
        b.salvage.buttons.finish.pressed.emit()
        check(not b.salvage.report.is_empty() and ledger.sorties==1,"signed salvage receipt")
        b.salvage.buttons.report.pressed.emit()
    await tree.scene_changed
    var base=tree.current_scene
    var r=ledger.last_report
    check(base.page=="report" and ledger.sorties==1 and r.campaign.mission.kind==kind,"mission report")
    check(outcome==("撤退" if "--withdraw" in args else "胜利"),"expected result")
    check(r.task_pay==(mission.pay if outcome=="胜利" else 0) and r.standing==ledger.service.reputation,"exact pay and reputation")
    check(ledger.ip==300+maxi(0,r.base+r.task_pay+r.objective+r.salvage-r.repair),"single reward formula")
    var balance=ledger.ip
    check(ledger.settle(r).is_empty() and ledger.ip==balance,"duplicate blocked")
    ledger.error=""
    await snap("report")
    base.archive.buttons.next.pressed.emit()
    base.archive.buttons.again.pressed.emit()
    for frame in 2:await tree.process_frame
    base.hangar.buttons.map.pressed.emit()
    await tree.scene_changed
    t=tree.current_scene
    check(t.sim.minute>min0 and t.world.dispatch.active_id<0 and t.world.dispatch.find(mission.id).is_empty(),"strategic progress restored")
    if mission.convoy>=0:check(t.world.convoy(mission.convoy).is_empty(),"shared convoy resolved")
    print("PAID ",kind," ",r.task_pay," bonus=",r.objective," rep=",r.standing," balance=",ledger.ip)
    await finish()

func finish():
    if tree.current_scene:tree.current_scene.queue_free()
    for i in 5:await tree.process_frame
    print("MISSION CHECKS ",kind," ",checks-errors,"/",checks)
    tree.quit(1 if errors else 0)
