extends Node
var fails=0
var count=0
var pictures=false
var folder=""
var ui
var world
func check(value,key):
    count+=1
    if not value:
        fails+=1
        print("FAIL ",key)
func snap(label):
    if not pictures:return
    await get_tree().process_frame
    await RenderingServer.frame_post_draw
    var image=get_viewport().get_texture().get_image()
    var result=image.save_png(folder+"/"+label+".png")
    print("VIEW ",label," ",image.get_size()," ",result)
func start(file):
    world=load("res://showcase/"+file+"/"+file+".tscn").instantiate()
    add_child(world)
    ui=world.inspect_ui
    await get_tree().process_frame
    await get_tree().process_frame
func aim(index,at):
    var module=ui.fleet[index]
    var pos=world.cam.unproject_position(module.root.global_transform*at)
    ui.cursor=pos
    ui.scan(pos)
    print("PICK ",pos," ",ui.layers.map(func(i):return i.id)," ",ui.pick.get("label",""))
    return pos
func _ready():
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--shots="):
            pictures=true
            folder=arg.trim_prefix("--shots=")
    run.call_deferred()
func run():
    await start("bay")
    var original=world.nodes.cab.get_child(0).material_override
    await snap("bay")
    ui.select_mode(2)
    await get_tree().create_timer(.27).timeout
    var m=ui.fleet[0]
    check(m.inner.size()==22 and m.mat.has("OPT_UP") and m.mat.has("OPT_LOW"),"separate optical groups")
    check(m.root.visible,"visible")
    check(m.root.scale.is_equal_approx(Vector3.ONE/.4576043068640646),"assembly units")
    var point=aim(0,Vector3(.012,.63,.432))
    check(not ui.pick.is_empty(),"actual pick")
    await snap("interior")
    # Refresh the same world sample after any viewport change during capture.
    point=aim(0,Vector3(.012,.63,.432))
    check(ui.layers.size()>1,"layers at receiver")
    if ui.layers.size()>1:
        var before=ui.pick.id
        ui.scan(point,true)
        check(ui.pick.id!=before,"depth cycle")
        check(ui.pick.model.mat[ui.pick.id].next_pass!=null,"reveal depth")
        await snap("reveal")
    aim(0,Vector3(-.048,1.084,0))
    check(ui.pick.get("id")=="HUMAN","pilot")
    await snap("pilot")
    ui.select_mode(1)
    var side=aim(0,Vector3(.112,.691,.67))
    check(ui.pick.get("id") in ["BELT","GUN"],"mounted weapon before armor")
    for i in ui.layers.size():
        if ui.pick.get("id")=="Welded":break
        ui.scan(side,true)
    check(ui.pick.get("label")=="右侧甲","side id")
    check(ui.pick.get("mm")==40,"side thickness")
    check(ui.pick.get("los",0)>40,"obliquity")
    await snap("armor")
    world.elevation=1.12
    world.place_camera()
    aim(0,Vector3(-.42,1.32,0))
    check(ui.pick.get("mm")==20,"roof")
    await snap("roof")
    ui.select_mode(0)
    check(world.nodes.cab.get_child(0).material_override==original and not m.root.visible,"restore paint")
    world.refresh()
    ui.select_mode(2)
    check(ui.fleet.size()==1 and is_instance_valid(ui.fleet[0].root),"refresh")
    ui.select_mode(0)
    world.queue_free()
    await get_tree().process_frame
    await start("mill")
    var f=world.cannon.field
    var bot=f.walkers[0].node
    var n=bot.surfaces.size()
    ui.select_mode(2)
    check(ui.fleet.size()==2,"separate rigs")
    check(bot.surfaces.size()==n,"combat traces unchanged")
    check(ui.fleet[1].root.global_transform.is_equal_approx(bot.frame.global_transform),"frame")
    await snap("range")
    var transform=bot.frame.global_transform
    var ray=transform.basis*Vector3.BACK
    var startp=transform*Vector3(0,.74,-1.6)
    var trace=bot.trace(startp,startp+ray*5.)
    trace.distance=30.
    trace.id=0
    f.proof=true
    f.strike(trace,world.cannon.cfg,ray)
    ui.fleet[1].update_damage()
    check(f.sent.zone=="左侧甲" and bot.armor.damage=={"BAT":2,"HUMAN":1},"real hit on ghosted target")
    check(ui.fleet[1].mat.BAT.get_meta("grade")==2,"trace updates color")
    await snap("impact")
    # Sample the transform on entry, after all of the preceding live ticks.
    var camera=world.cam.global_transform
    ui.toggle_inspect()
    ui.yaw=2.3
    ui.elevation=.29
    ui.cursor=Vector2(28,310)
    ui.orbit()
    check(f.sent.contacts.map(func(h):return h.id)==["BAT","LINL","HUMAN"] and f.sent.nominal==40,"cell before liner, 40 mm")
    await snap("hit-cell")
    bot.armor.reset()
    for sample in [[.0415,.64,"gap"],[.605,.47,"leg"],[.605,.36,"empty"]]:
        bot.armor.reset()
        if sample[2]=="leg":
            ui.yaw=1.26
            ui.elevation=.38
            ui.orbit()
        var origin=transform*Vector3(sample[0],sample[1],-1.6)
        var impact=bot.trace(origin,origin+ray*5.)
        impact.distance=30.
        impact.id=0
        f.strike(impact,world.cannon.cfg,ray)
        ui.fleet[1].update_damage()
        if sample[2]=="gap":
            check(f.sent.contacts.size()>1 and f.sent.contacts[0].id=="LINL" and not bot.armor.damage.has("BAT"),"through opening")
        elif sample[2]=="leg":
            check(f.sent.contacts.size()==1 and f.sent.contacts[0].feature=="左小腿","complete figure")
        else:check(f.sent.contacts.is_empty() and f.sent.result=="击穿空舱","clear segment")
        await snap("hit-"+sample[2])
    ui.toggle_inspect()
    bot.armor.reset()
    f.proof=false
    var clock=world.cannon.clock
    ui.toggle_inspect()
    check(not world.captured and ui.inspecting,"inspection mode")
    var a=bot.armor
    var unit=ui.fleet[1]
    check(unit.state("ENG")==0,"normal")
    # Simulate the same module events as a penetrating hit, confined to this test scene.
    for id in ["ENG","GEN","GEN","GEN","GEN","BAT","BAT","BAT","BAT"]:
        a.apply_module(id,{"events":[],"path":[],"left":1.},world.cannon.cfg.primary)
    unit.update_damage()
    check(unit.state("ENG")==1 and unit.state("GEN")==2 and unit.state("BAT")==3,"graded damage")
    check(ui.fleet[0].state("ENG")==0,"independent damage")
    check(unit.mat.ENG.get_meta("grade")==1 and unit.mat.GEN.get_meta("grade")==2 and unit.mat.BAT.get_meta("grade")==3,"display tracks hits")
    aim(1,Vector3(.05,.60,-.44))
    await snap("damage")
    ui.select_mode(1)
    aim(1,Vector3(.1,.74,-.671))
    check(ui.pick.get("mm")==40,"enemy armor")
    check(ui.pick.get("label")=="左侧甲","left plate")
    await snap("enemy-armor")
    check(world.cannon.clock==clock,"frozen simulation")
    ui.next_actor()
    check(ui.actor==0,"switch machine")
    ui.select_mode(2)
    aim(0,Vector3(-.045,1.08,0))
    await snap("self")
    ui.toggle_inspect()
    check(not ui.inspecting and camera.is_equal_approx(world.cam.global_transform),"camera restore")
    f.reset()
    ui.populate()
    unit=ui.fleet[1]
    unit.apply(2)
    unit.update_damage()
    check(unit.state("BAT")==0 and unit.mat.BAT.get_meta("grade")==0,"reset")
    f.change_test(KEY_F4)
    ui.select_mode(1)
    await snap("live")
    ui.toggle_inspect()
    check(ui.actor==1,"live inspects selected target")
    await snap("live-check")
    ui.toggle_inspect()
    ui.select_mode(0)
    check(not unit.root.visible,"off")
    ui.select_mode(2)
    world.captured=true
    world.cannon.rng.seed=343
    for i in 30:
        world.advance(1./60.,Vector2(0,-1))
        world._frame()
        world.cannon.tick(1./60.)
    check(ui.fleet[0].root.global_transform.is_equal_approx(world.rig.frame.global_transform),"walk sync")
    check(bot.surfaces.size()==n,"inspect leaves hit shapes intact")
    ui.select_mode(0)
    world._capture(false)
    world.queue_free()
    await get_tree().process_frame
    await get_tree().create_timer(.25).timeout
    print("INSPECT checked=",count," failed=",fails)
    get_tree().quit(1 if fails else 0)
