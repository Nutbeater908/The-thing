extends Node
## Drives production controls and AI with a disposable slot namespace.
const Session=preload("session.gd")
var tree:SceneTree
var args=OS.get_cmdline_user_args()
var team:=0
var role:="regular"
var path:=""
var prefix:="south"
var checks:=0
var errors:=0

func _ready():
    tree=get_tree()
    if "--audit" not in args:
        tree.quit(2)
        return
    if "--north" in args:
        team=1
        prefix="north"
    if "--merc" in args:role="merc"
    for a in args:
        if a.begins_with("--shots="):path=a.trim_prefix("--shots=")
    run.call_deferred()

func check(ok:bool,s:String):
    checks+=1
    if ok:print("PASS ",s)
    else:
        errors+=1
        push_error("FAIL "+s)

func shot(tag:String):
    if path.is_empty() or DisplayServer.get_name()=="headless":return
    for i in 3:await tree.process_frame
    await RenderingServer.frame_post_draw
    check(get_viewport().get_texture().get_image().save_png(path.path_join(prefix+"-"+tag+".png"))==OK,"shot "+tag)

func click(buttons,key:String):
    var b:Button=buttons[key]
    if not b.is_visible_in_tree() or b.disabled:
        check(false,"unavailable "+key)
        return
    b.pressed.emit()

func layout(ui):
    var boxes:Array[Rect2]=[]
    var good:=true
    for b in ui.buttons.values():
        if not b.visible:continue
        var r:Rect2=b.get_global_rect()
        for other in boxes:
            if other.intersects(r):good=false
        if not Rect2(Vector2.ZERO,ui.size).encloses(r):good=false
        boxes.append(r)
    check(good,"visible controls do not overlap")

func run():
    tree.change_scene_to_file(Session.MENU)
    await tree.scene_changed
    var start=tree.current_scene
    check(Session.records().contains("career_test"),"test profile")
    layout(start)
    await shot("title")
    if "--slots" in args:
        await slots(start)
        await finish()
        return
    if "--reopen" in args or "--continue" in args:
        click(start.buttons,"resume")
        await tree.scene_changed
        var restored=tree.current_scene
        if "--reopen" in args:
            var w=restored.world
            check(w.chapter.stage==6 and w.chapter.history.size()==6 and w.chapter.evidence!="","history after restart")
            check(w.side==(1-team if role=="merc" else team) and w.role==role,"side and role restored")
            check(restored.ledger.sorties>0 and restored.ledger.service.reputation==w.standings[w.side],"reward on disk")
            click(restored.board.buttons,"file")
            await shot("archive")
            await finish()
            return
        check(restored.world.chapter.active() and restored.world.chapter.stage==1,"en route order restored")
    else:
        click(start.buttons,"new")
        click(start.buttons,"north" if team==1 else "south")
        click(start.buttons,role)
        layout(start)
        await shot("select")
        click(start.buttons,"start")
        await tree.scene_changed
    var t=tree.current_scene
    var ledger=t.ledger
    var w=t.world
    check(ledger._path.contains("career_test") and not t.blocked,"isolated career loaded")
    check(w.side==team and w.role==role and t.book.opened,"correct telegram")
    if "--continue" not in args:
        check(ledger.ip==(500 if role=="merc" else 300) and ledger.fleet[0].slots.armor==("heavy" if team else "reinforced"),"initial fleet")
        check(ledger.stock["heavy" if team else "reinforced"]==(0 if role=="merc" else 1),"initial issue")
        check(w.contract_block()!="","no early switch")
        layout(t.board)
        await shot("prologue")
        var original:String=w.encode()
        for key in ["close_file","trial","dossier","invert","chapter3","fast"]:click(t.board.buttons,key)
        check(w.side!=team and t.nearby.get("mission",{}).get("story")==3,"F9 side + trigger")
        layout(t.board)
        await shot("trial")
        click(t.board.buttons,"lose_case")
        check(w.chapter.stage==4 and w.chapter.brief(w).pos==w.sim.sites[8].pos,"defeat redirects to east bridge")
        click(t.board.buttons,"win_case")
        check(w.chapter.evidence=="封存构件" and ledger.sorties==0,"F9 simulated recovery, no pay")
        click(t.board.buttons,"undo")
        check(w.encode()==original,"F9 restores original campaign")
        click(t.board.buttons,"dossier")
        click(t.board.buttons,"advance")
        check(w.chapter.stage==1,"reported to HQ")
        click(t.board.buttons,"advance")
        if "--accept-only" in args:
            check(w.chapter.active(),"saved during departure")
            await finish()
            return
    if errors:
        await finish()
        return
    for stage in range(1,5):
        if w.chapter.stage>stage:continue
        check(w.chapter.stage==stage,"section %d"%stage)
        if not t.book.opened:click(t.board.buttons,"dossier")
        if stage==2:await shot("transport")
        if stage==3:
            click(t.board.buttons,"advance")
            click(t.board.buttons,"dossier")
            click(t.board.buttons,"defer")
            check(w.chapter.stage==3 and not w.chapter.active(),"defer and resume")
        if not t.nearby.get("mission",{}).has("story"):click(t.board.buttons,"advance")
        elif t.book.opened:click(t.board.buttons,"close_file")
        t.set_process(false)
        for i in 350:
            if not w.pursuing:break
            t._process(.3)
        if w.chapter.stage>stage:
            print("STORY automatic handover ",stage)
            continue
        check(t.nearby.get("mission",{}).get("story")==stage and t.speed==0,"arrived at order")
        if errors:
            await finish()
            return
        var order:Dictionary=t.nearby.mission
        print("STORY ARRIVED ",stage," ",order.kind," ",order.title," at ",w.sim.minute)
        if t.book.opened:click(t.board.buttons,"close_file")
        if stage==3:await shot("mill")
        click(t.board.buttons,"fight")
        await tree.scene_changed
        var b=tree.current_scene
        check(b.campaign.side==team and b.op.mission.kind==order.kind,"mission carried into briefing")
        if stage==4:await shot("brief")
        b.set_process(false)
        # The launch board requires a driver. Muster the entire company, then
        # hand the driver's seat to the AI through the in-battle watch control.
        var panel=b.panel
        panel.select_unit(2)
        click(panel.buttons,"wing")
        click(panel.buttons,"commit")
        check(b.started and b.captured and b.units.has(0) and b.units.has(1) and b.units.has(2),"formation deployed")
        if errors:
            await finish()
            return
        b._menu(true)
        var retreat:bool="--withdraw" in args and stage in [3,4]
        if retreat:
            panel.guard.activate()
            check(panel.guard.cover_open and b.op.result=="","withdrawal guarded")
            panel.guard.activate()
            check(b.op.result=="撤退","withdrawal confirmed")
        else:
            click(panel.buttons,"watch")
            check(not b.captured and not b.paused and b.current_id<0,"AI takes over")
            for frame in ceili(b.op.rules.duration/.05)+2:
                b.step_battle(.05)
                if b.op.result!="":break
                if frame%40==0:await tree.process_frame
        var result:String=b.op.result
        print("STORY TACTICAL ",order.kind," ",result," ",b.op.reason," ",int(b.op.elapsed))
        check(not result.is_empty(),"battle ended")
        if result.is_empty():
            await finish()
            return
        if result=="胜利":
            var desk=b.salvage
            if not desk.buttons.all.disabled:click(desk.buttons,"all")
            click(desk.buttons,"finish")
            check(b.closing and desk.report.get("token")==b.token,"dispatch signed")
            click(desk.buttons,"report")
        if errors:
            await finish()
            return
        await tree.scene_changed
        var base=tree.current_scene
        var report=ledger.last_report
        check(base.page=="report" and report.campaign.mission.story==stage,"after action")
        check(report.task_pay==(order.pay if result=="胜利" else 0),"pay once")
        base.archive.skip()
        if stage==4:await shot("report")
        click(base.archive.buttons,"next")
        check(base.page=="settlement" and base.ledger==ledger,"receipt uses the same account")
        click(base.archive.buttons,"again")
        for frame in 2:await tree.process_frame
        check(base.page=="hangar" and base.hangar.visible,"return to hangar")
        click(base.hangar.buttons,"map")
        await tree.scene_changed
        t=tree.current_scene
        w=t.world
        check(t.book.opened and w.chapter.stage==stage+1 and not w.chapter.active(),"next message")
        if stage==3 and retreat:check(w.chapter.brief(w).pos==w.sim.sites[8].pos,"retreat branch")
        if stage==4:check(w.chapter.evidence==("封存构件" if result=="胜利" else "现场录音"),"evidence")
    await shot("signal")
    click(t.board.buttons,"advance")
    check(w.chapter.stage==6 and w.chapter.history.size()==6,"chapter complete")
    click(t.board.buttons,"file")
    layout(t.board)
    await shot("file")
    if role=="merc":
        var rep:int=w.standings[team]
        var ip:int=ledger.ip
        click(t.board.buttons,"close_file")
        for k in ["trial","dossier","expire","keep","dossier","file"]:click(t.board.buttons,k)
        check(w.contract_block()=="","contract over")
        click(t.board.buttons,"swap")
        check(w.side==team,"switch requires confirmation")
        click(t.board.buttons,"swap")
        check(w.side==1-team and w.standings[team]==maxi(0,rep-2) and ledger.service.reputation==0,"new employer")
        check(w.contract_end==w.sim.minute+90 and ledger.ip==ip,"contract restarted, assets retained")
    else:check(t.board.buttons.swap.disabled,"regular commission locked")
    print("STORY FINISHED ",w.side," ",w.role," ",w.chapter.history," balance=",ledger.ip)
    click(t.board.buttons,"main_menu")
    await tree.scene_changed
    var menu=tree.current_scene
    check(not menu.readout.is_empty() and menu.readout.stage=="第一章完结","run listed")
    await finish()

func slots(menu):
    var originals:={}
    for side_key in ["south","north"]:
        for role_key in ["merc","regular"]:
            for key in ["new",side_key,role_key,"start"]:click(menu.buttons,key)
            await tree.scene_changed
            var t=tree.current_scene
            var name:String=t.ledger._path
            check(not originals.has(name) and t.world.role==role_key and t.world.side==int(side_key=="north"),"distinct opening "+side_key+role_key)
            check(t.ledger.ready(0) and t.ledger.ready(1) and t.ledger.ready(2),"three ready")
            click(t.board.buttons,"file")
            click(t.board.buttons,"main_menu")
            await tree.scene_changed
            originals[name]=FileAccess.get_file_as_string(name)
            menu=tree.current_scene
    check(menu.runs.size()==4,"four slots listed")
    click(menu.buttons,"runs")
    layout(menu)
    var visited:={}
    for i in 4:
        visited[menu.readout.ledger._path]=true
        click(menu.buttons,"next")
    check(visited.size()==4,"select four runs")
    var selected_path:String=menu.readout.ledger._path
    click(menu.buttons,"load")
    await tree.scene_changed
    var t=tree.current_scene
    check(t.ledger._path==selected_path,"load selected")
    for key in ["close_file","trial","dossier","chapter4","fast","keep"]:click(t.board.buttons,key)
    check(t.nearby.get("mission",{}).get("story")==4,"F9 has recovery order")
    click(t.board.buttons,"fight")
    await tree.scene_changed
    var b=tree.current_scene
    check(b.op.mission.kind=="recover","F9 quick deployment")
    click(b.panel.buttons,"exercise")
    await tree.scene_changed
    t=tree.current_scene
    check(t.world.chapter.stage==4 and t.world.chapter.active(),"F9 preserved")
    for name in originals:
        if name!=selected_path:check(FileAccess.get_file_as_string(name)==originals[name],"other slots untouched")
    click(t.board.buttons,"base")
    await tree.scene_changed
    click(tree.current_scene.hangar.buttons,"menu")
    await tree.scene_changed
    check(tree.current_scene.runs.size()==4,"base menu")

func finish():
    if tree.current_scene:tree.current_scene.queue_free()
    for i in 6:await tree.process_frame
    print("STORY CHECKS ",checks-errors,"/",checks)
    tree.quit(1 if errors else 0)
