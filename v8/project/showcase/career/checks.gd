extends Node
## Integration tests only. The QA profile lives in a separate career_test directory.
const Session=preload("session.gd")
var folder:=""
var checked:=0
var errors:=0
var tree:SceneTree

func _ready():
    tree=get_tree()
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--shots="):folder=arg.trim_prefix("--shots=")
    run.call_deferred()

func check(ok:bool,what:String):
    checked+=1
    if ok:print("PASS ",what)
    else:
        errors+=1
        push_error("FAIL "+what)

func snap(label:String):
    await tree.process_frame
    if folder=="" or DisplayServer.get_name()=="headless":return
    await RenderingServer.frame_post_draw
    var image=get_viewport().get_texture().get_image()
    check(image.save_png(folder.path_join(label+".png"))==OK,"screen "+label)

func run():
    tree.change_scene_to_file(Session.BASE)
    await tree.scene_changed
    var host=tree.current_scene
    var l=host.ledger
    check(not tree.root.has_meta("ledger_blocked") and l._path.contains("career_test"),"isolated test profile")
    if errors:
        await finish()
        return
    if "--verify-profile" in OS.get_cmdline_user_args():
        if l.last_report.is_empty():
            check(false,"missing report after restart")
            await finish()
            return
        check(l.sorties==1 and l.last_report.result=="胜利","report survived restart")
        check(l.fleet[0].slots.weapon_r=="b8b_ap" and l.fleet[1].slots.weapon_r=="b8b_r02","saved slots")
        check(l.ip==l.last_report.balance-l.price("b8b_ap") and l.stock.b8b_ap==0,"cash and stock persisted")
        await relaunch(host)
        await finish()
        return
    if "--full-match" in OS.get_cmdline_user_args():
        await match_play(host)
        await finish()
        return
    check(l.ip==300 and l.sorties==0 and host.hangar.stage.fits.size()==3,"initial base and preview")
    await snap("01-home")
    host.hangar.buttons.fit.pressed.emit()
    await tree.scene_changed
    var f=tree.current_scene
    f.fit.state.erase("weapon_r")
    f.hud.review()
    f.hud.sign_order()
    check(not l.ready(0) and l.stock.b8b_r02==1 and not f.fit.state.has("weapon_r"),"real part returned")
    f.leave_bench()
    await tree.scene_changed
    tree.change_scene_to_file(Session.FIELD)
    await tree.scene_changed
    var b=tree.current_scene
    b.set_process(false)
    check(not b.op.can_deploy(0) and b.op.roster[0].status=="unavailable" and not b.op.deploy(0,0),"no free replacement weapon")
    b.panel.select_unit(2)
    b.panel.select_lane(1)
    b.panel.buttons.difficulty.pressed.emit()
    check(b.op.dp.player==520 and b.op.roster.size()==20 and b.op.rules.enemy_armor==null and b.op.rules.enemy_pilot==null,"original rules selectable")
    check(b.panel.selected==2 and b.panel.lane==1 and not b.op.can_deploy(0),"changing difficulty preserves deployment and missing equipment")
    b.panel.buttons.difficulty.pressed.emit()
    check(b.op.dp.player==800 and b.op.roster.size()==15 and b.op.rules.enemy_limit==2,"return to easy")
    b.panel.select_unit(0)
    b.panel.buttons.bay.pressed.emit()
    await tree.scene_changed
    f=tree.current_scene
    f.hud.inspect("b8b_r02")
    f.hud.review()
    f.hud.sign_order()
    check(l.ready(0) and l.stock.b8b_r02==0,"reinstalled")
    f.deploy()
    await tree.scene_changed
    b=tree.current_scene
    b.set_process(false)
    solo(b)
    check(b.started and b.current_id==0 and b.units.size()==7 and b.op.dp.player==540,"deployed on easy")
    var battle=b.op
    b._menu(true)
    b.switch_difficulty()
    check(battle==b.op and b.panel.visible and not b.panel.buttons.difficulty.visible,"difficulty locked in tactical map after deployment")
    b.panel.buttons.resume.pressed.emit()
    check(b.current_id==0 and b.captured and not b.paused,"resume after difficulty check")
    check(b.units[4].node.armor.cfg.mm.front==24 and b.units[4].gun.rules.notice>2 and b.units[4].gun.rules.burst_size==2,"easy opposition")
    check(b.units[3].node.armor.cfg.mm.front==60 and b.units[3].gun.rules.notice<1 and b.units[0].node.armor.cfg.mm.front==60,"friendly equipment and AI unchanged")
    # Deterministic casualty fixtures exercise battle scanning and victory logic.
    var foe=b.units[4]
    foe.node.reset(Vector3(74,0,127),PI*.5)
    foe.node.armor.damage.HUMAN=20
    b.units[6].node.armor.damage.GUN=2
    b.units[6].node.armor.damage.HUMAN=2
    b.units[3].node.armor.damage.HUMAN=2
    b.step_battle(.04)
    b.field.pause_wrecks(true)
    b.cam.global_position=b.rig.eyes
    b.cam.look_at(foe.wreck.hull.global_position+Vector3.UP*.6)
    b.salvage.advance_scan(.62,true)
    check(b.salvage.records().size()==1,"marked an actual wreck in battle")
    b.rig.reset(Vector3(68.,0,80.),-PI*.5)
    b.op.progress=1.
    b.op.holder=0
    b.op.score[0]=b.op.goal-.02
    b.op.elapsed=82.
    b.step_battle(.06)
    check(b.op.result=="胜利" and b.salvage.map_open and not b.captured,"capture victory to salvage")
    check(l.sorties==0,"not paid before confirmation")
    b.salvage.buttons.drive.pressed.emit()
    check(b.captured and not b.salvage.map_open,"drive after victory")
    var shots=b.units[0].gun.shots
    b.cannon.trigger(true)
    b._process(.1)
    check(b.units[0].gun.shots==shots,"ceasefire")
    await snap("02-drive-recovery")
    b._map()
    b.salvage.buttons.all.pressed.emit()
    check(b.salvage.records().size()==3 and not b.salvage.mark(4),"unique map marks")
    await snap("03-salvage")
    b.salvage.buttons.finish.pressed.emit()
    b.finish_salvage()
    b.salvage.buttons.report.pressed.emit()
    await tree.scene_changed
    host=tree.current_scene
    check(host.page=="report" and l.sorties==1 and l.last_report.salvage==85,"single credit for three marks")
    check(l.stock.b8b_r02==1 and l.ip==300+l.last_report.net,"intact gun only and IP")
    var balance=l.ip
    await snap("04-report")
    host.archive.buttons.next.pressed.emit()
    host.archive.buttons.prev.pressed.emit()
    check(l.ip==balance and l.sorties==1,"report cannot double pay")
    host.archive.buttons.next.pressed.emit()
    host.archive.buttons.again.pressed.emit()
    host.hangar.open_shop()
    var shop=host.hangar.shop
    shop.choose_unit(0)
    shop.choose("weapon_r","b8b_ap",true)
    await snap("05-procurement")
    shop.buttons.buy.pressed.emit()
    check(l.stock.b8b_ap==1 and l.ip==balance-l.price("b8b_ap"),"purchase")
    shop.buttons.fit.pressed.emit()
    await tree.scene_changed
    f=tree.current_scene
    check(f.order.machine==0 and f.hud.details=="b8b_ap","purchase to refit")
    f.hud.review()
    f.hud.sign_order()
    check(f.fit.state.weapon_r.part=="b8b_ap" and l.stock.b8b_r02==2,"new gun mounted and previous returned")
    await snap("06-refit")
    check(l.equip(0,"weapon_r","") and l.equip(1,"weapon_r","b8b_ap") and not l.ready(0),"transfer between hulls")
    check(l.equip(1,"weapon_r","b8b_r02") and l.equip(0,"weapon_r","b8b_ap") and l.dp_cost(0)==290 and l.ready(0) and l.ready(1),"DP and readiness")
    Session.free_bench(tree.root)
    tree.change_scene_to_file(Session.BAY)
    await tree.scene_changed
    var workshop=tree.current_scene
    check(workshop.fit.state.weapon_r.part=="b8b_r02" and workshop.order.ledger!=l,"sandbox stays separate")
    workshop.leave_bench()
    await tree.scene_changed
    check(tree.current_scene.scene_file_path==Session.MENU and l.fleet[0].slots.weapon_r=="b8b_ap","sandbox leaves company untouched")
    await finish()

func solo(b,observer:=false):
    for uid in [1,2]:
        b.panel.select_unit(uid)
        b.panel.buttons.hold.pressed.emit()
    b.panel.select_unit(0)
    b.panel.buttons.pilot.pressed.emit()
    b.panel.buttons.commit.pressed.emit()
    if observer:
        b._menu(true)
        b.panel.buttons.watch.pressed.emit()

func relaunch(host):
    tree.change_scene_to_file(Session.FIELD)
    await tree.scene_changed
    var b=tree.current_scene
    b.set_process(false)
    await snap("07-second-sortie")
    solo(b,true)
    check(b.units[0].gun.cfg.rpm==145 and b.units[0].gun.cfg.primary.penetration(0.)==54 and b.op.dp.player==510,"AI deployed new weapon")
    b._menu(true)
    b.panel.select_unit(0)
    b.panel.buttons.take.pressed.emit()
    check(b.cannon.cfg.part_id=="b8b_ap" and b.captured,"human takeover same kit")
    b.cannon.trigger(true)
    for i in 20:b.step_battle(.05)
    check(b.cannon.shots==3,"live 145 rpm")
    b._menu(false)
    b.panel.guard.flip_cover()
    b.panel.guard.user_set(1.)
    await tree.scene_changed
    host=tree.current_scene
    check(host.page=="report" and host.ledger.last_report.result=="撤退" and host.ledger.last_report.base==0,"retreat without win payout")
    # Free test stock only in the QA account to verify non-default armor in a real AI loadout.
    var l=host.ledger
    l.stock.heavy=1
    check(l.equip(0,"armor","heavy"),"fit heavy")
    tree.change_scene_to_file(Session.FIELD)
    await tree.scene_changed
    b=tree.current_scene
    b.set_process(false)
    solo(b,true)
    var plate=b.units[0].node.armor.cfg.mm
    check(plate.front==62 and plate.side==50 and b.op.dp.player==470,"actual heavy protection and combined DP")
    b.op.score[1]=59.99
    b.op.holder=1
    b.op.progress=-1.
    b.units[4].node.reset(Vector3(68,0,80),PI*.5)
    b.step_battle(.05)
    await tree.scene_changed
    check(tree.current_scene.page=="report" and l.last_report.result=="失利","defeat skips salvage")

func match_play(host):
    tree.change_scene_to_file(Session.FIELD)
    await tree.scene_changed
    var b=tree.current_scene
    b.set_process(false)
    var args=OS.get_cmdline_user_args()
    var idle="--idle-pilot" in args
    var hz:=20
    for arg in args:
        if arg.begins_with("--hz="):hz=clampi(int(arg.trim_prefix("--hz=")),15,90)
    if idle:
        if "--east" in args:b.panel.plan.positions[0]=Vector3(94,0,139)
        solo(b)
    else:
        b.panel.buttons.commit.pressed.emit()
        b._menu(true)
        b.panel.buttons.watch.pressed.emit()
    var ticks:=0
    while b.op.result=="" and ticks<215*hz:
        if not idle and b.op.can_deploy(2):
            b._menu(true)
            b.panel.select_unit(2)
            b.panel.buttons.ai.pressed.emit()
            b.panel.buttons.watch.pressed.emit()
        b.step_battle(1./hz)
        ticks+=1
        if ticks%maxi(1,hz/2)==0 and b.op.result=="":await tree.process_frame
    if idle:
        check(b.units[0].gun.shots==0 and not b.units.has(1) and not b.units.has(2),"only one inactive player, no player shots or support")
        check(b.op.result=="胜利","allies secure salvage without player damage")
    if is_instance_valid(b) and b.op.result=="胜利":
        b.salvage.mark_all()
        print("LIVE RECOVERY ",b.salvage.records().size()," wrecks")
        b.finish_salvage()
        b.salvage.buttons.report.pressed.emit()
    if tree.current_scene==b or not tree.current_scene:await tree.scene_changed
    var l=tree.current_scene.ledger
    check(l.sorties==1 and tree.current_scene.page=="report","unmodified combat reaches paid report")
    print("LIVE REPORT ",l.last_report.result," ",l.last_report.elapsed,"s losses=",l.last_report.losses," net=",l.last_report.net)

func finish():
    for frame in 2:await tree.process_frame
    if tree.current_scene:tree.current_scene.queue_free()
    for i in 20:await tree.process_frame
    print("CAREER CHECKS ",checked-errors,"/",checked)
    tree.quit(1 if errors else 0)
