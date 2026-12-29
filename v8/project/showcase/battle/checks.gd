extends Node
var b
var panel
var failed:=0
var count:=0
var folder:=""
var interval:=1./20.

func _ready():
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--shots="):folder=arg.trim_prefix("--shots=")
        if arg.begins_with("--hz="):interval=1./clampf(float(arg.trim_prefix("--hz=")),10.,144.)
    run.call_deferred()

func check(ok:bool,label:String):
    count+=1
    if ok:print("PASS ",label)
    else:
        failed+=1
        push_error("FAIL "+label)

func photo(key:String):
    if folder=="" or DisplayServer.get_name()=="headless":return
    await get_tree().process_frame
    await RenderingServer.frame_post_draw
    var img=get_viewport().get_texture().get_image()
    var result=img.save_png(folder.path_join("battle-"+key+".png"))
    check(result==OK,"screenshot "+key)

func make():
    b=load("res://showcase/battle/battle.tscn").instantiate()
    get_tree().root.add_child(b)
    b.set_process(false)
    panel=b.panel

func choose(id:int,lane:int,action:String):
    panel.cards[id].pressed.emit()
    if lane>=0:panel.spawns[lane].pressed.emit()
    panel.buttons[action].pressed.emit()

func key(code:Key):
    var e:=InputEventKey.new()
    e.pressed=true
    e.keycode=code
    b._input(e)

func run():
    get_tree().root.set_meta("easy_battle",false)
    make()
    b.step_battle(1.)
    check(not b.started and b.op.elapsed==0. and b.units.is_empty(),"empty before launch")
    check(not panel.spawns[0].get_rect().intersects(panel.spawns[1].get_rect()),"independent lane buttons")
    await photo("deploy")
    choose(1,1,"ai")
    check(b.started and b.units.size()==8 and b.op.dp.player==300 and b.current_id==-1,"first AI dispatch and opening forces")
    choose(0,0,"drive")
    check(b.units.size()==9 and b.current_id==0 and b.captured and b.rig==b.units[0].node,"manual west deployment")
    if not b.units.has(0):
        get_tree().quit(3)
        return
    check(b.units[0].node.position.x<80. and b.units[1].node.position.x>80.,"two spawn lanes")
    check(b.op.dp.player==40 and not b.op.can_deploy(2),"no free third walker")
    check(not b.rig.steel.get_shader_parameter("patrol"),"player does not wear enemy markings")
    var gun=b.units[0].gun
    b.cannon.trigger(true)
    for i in 10:b.step_battle(.05)
    b.cannon.trigger(false)
    check(gun.shots>=1 and gun.fx.flashes==gun.shots,"manual fire")
    await photo("drive")
    key(KEY_TAB)
    b.step_battle(.05)
    check(b.view==1 and not b.cam.get_cull_mask_value(3) and gun.mount.carriage.layers==5,"cockpit")
    await photo("cab")
    key(KEY_TAB)
    b.pitch=-.09
    key(KEY_ESCAPE)
    var time=b.op.elapsed
    b.step_battle(.2)
    check(b.paused and time==b.op.elapsed and panel.visible,"pause")
    key(KEY_ESCAPE)
    check(not b.paused and b.captured and absf(b.pitch+.09)<.0001,"return to battle")
    key(KEY_M)
    b.step_battle(.1)
    check(b.op.elapsed>time and panel.visible and not b.paused,"live deployment clock")
    var old=b.units[0].node
    var dp=b.op.dp.player
    choose(1,-1,"take")
    check(b.current_id==1 and b.op.dp.player==dp and b.units[0].gun.fx.remote,"transfer without respawn")
    for i in 40:b.step_battle(.05)
    check(old.drive.length()>.1,"AI inherited old vehicle")
    key(KEY_M)
    choose(0,-1,"take")
    check(b.rig==old and b.units[0].gun==gun and gun.shots>=1,"retain shot state")
    # Exercise loss/redeployment even when this machine survives a particular run.
    b.rig.armor.damage.HUMAN=100000
    b.step_battle(.05)
    check(panel.visible and b.current_id<0 and b.units[0].wreck!=null and b.units[0].disabled,"driver incapacitated and persistent wreck")
    var wreck=b.units[0].wreck
    var pose:Transform3D=wreck.hull.global_transform
    for i in 15:await get_tree().physics_frame
    check(not wreck.hull.global_transform.is_equal_approx(pose) and wreck.hull.global_transform.is_finite(),"fall under physics")
    key(KEY_ESCAPE)
    check(b.paused and wreck.hull.freeze,"pause during redeployment")
    key(KEY_ESCAPE)
    check(not b.paused and not wreck.hull.freeze,"resume observing")
    key(KEY_M)
    panel.buttons.watch.pressed.emit()
    check(not b.captured and not panel.visible and b.following>=0,"observe ally")
    key(KEY_TAB)
    key(KEY_M)
    panel.buttons.retreat.pressed.emit()
    check(b.op.result=="","requires retreat confirmation")
    panel.buttons.retreat.pressed.emit()
    check(b.op.result=="撤退" and panel.buttons.retry.visible,"withdraw and results")
    b.queue_free()
    await get_tree().process_frame
    await get_tree().process_frame
    make()
    choose(0,0,"ai")
    choose(1,1,"ai")
    panel.buttons.watch.pressed.emit()
    var full_physics:="--sync-physics" in OS.get_cmdline_user_args()
    var contested:=false
    var casualties:=0
    var dispatch:=false
    var steps:=0
    var next_report:=5.
    var best_shots:=0
    while b.op.result=="" and steps<ceili(212./interval):
        b.step_battle(interval)
        steps+=1
        contested=contested or b.op.contested
        if b.op.elapsed>=next_report:
            casualties=0
            best_shots=0
            for t in b.field.walkers:
                if t.disabled:casualties+=1
                best_shots+=t.gun.shots
            print("FRONT t=",int(b.op.elapsed)," units=",b.units.size()," lost=",casualties," shots=",best_shots," in=",b.inside," scores=",b.op.score)
            if next_report==10.:
                await photo("battle")
                key(KEY_M)
                await photo("dispatch")
                key(KEY_M)
            next_report+=5.
        if not dispatch and b.op.can_deploy(2):
            key(KEY_M)
            choose(2,0,"ai")
            dispatch=b.units.has(2)
            panel.buttons.watch.pressed.emit()
        if full_physics or steps%maxi(1,roundi(.5/interval))==0:await get_tree().process_frame
    check(best_shots>10 and casualties>0,"natural combat and damage")
    check(b.units.size()>9,"AI reinforcement")
    check(dispatch,"deployment after resupply")
    check(contested or b.op.score.max()>0.,"capture zone battle")
    check(b.op.result!="" and panel.visible,"natural match end")
    check(b.op.score.max()>0. or b.op.reason.contains("耗尽") or (contested and b.op.elapsed>=b.op.duration-.0001),"battle progression")
    time=b.op.elapsed
    b.step_battle(.2)
    check(time==b.op.elapsed,"clock stopped after results")
    await photo("result")
    b.queue_free()
    for i in 5:await get_tree().process_frame
    print("BATTLE TEST ",count-failed,"/",count,"   ",interval)
    get_tree().quit(1 if failed else 0)
