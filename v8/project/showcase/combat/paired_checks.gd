extends Node
# Called only by the temporary --audit --r04-check test. Uses actual scenes and
# game methods. No device input, career files or external save paths.
const Session=preload("res://showcase/career/session.gd")
const Catalog=preload("res://parts/catalog.tres")
const Ball=preload("ballistics.gd")
var pass_count:=0
var failures:=0
var out:=""
var world
var c

func _ready():
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--shots="):out=arg.trim_prefix("--shots=")
    run.call_deferred()

func verify(ok:bool,what:String):
    if ok:
        pass_count+=1
        print("OK ",what)
    else:
        failures+=1
        push_error("FAIL "+what)

func picture(label:String):
    if out.is_empty() or DisplayServer.get_name()=="headless":return
    for i in 3:
        await get_tree().process_frame
        await RenderingServer.frame_post_draw
    var img=get_viewport().get_texture().get_image()
    verify(img.save_png(out.path_join(label+".png"))==OK,"image "+label)

func scene(path:String):
    get_tree().change_scene_to_file(path)
    await get_tree().scene_changed
    world=get_tree().current_scene
    world.set_process(false)
    world.set_process_input(false)

func advance(n:int,hz:=60.):
    for i in n:
        world.advance(1./hz,Vector2.ZERO)
        world._frame()
        c.tick(1./hz)

func both(down:bool):
    c.trigger(down,MOUSE_BUTTON_LEFT)
    c.trigger(down,MOUSE_BUTTON_RIGHT)


# A temporary steel block intersects one physical barrel at a time. Target
# selection is held steady so this isolates the decision for each station.
func check_cover(pilot):
    var f=pilot.field
    pilot.rig.armor.reset()
    var t:float=world.op.elapsed+1.
    for side in ["L","R","clear"]:
        var v:=Vector3.ZERO
        var ahead:=Vector3.ZERO
        for g in pilot.guns.values():
            g.mount.pose(0.,0.,1.)
            v+=g.mount.muzzle()*.5
            ahead+=g.mount.line()*.5
            g.kick=Vector2.ZERO
            g.impulse=Vector2.ZERO
            g.fired=0
            g.due=0.
        pilot.trail.clear()
        pilot.predicted=v+ahead*8.
        pilot.reported=pilot.predicted
        pilot.observe_at=INF
        pilot.target_idx=-1
        pilot.seeing=true
        pilot.ready_at=t
        var block:=MeshInstance3D.new()
        if side!="clear":
            var br=pilot.guns[side].mount
            var center:Vector3=br.breech().lerp(br.muzzle(),.65)
            var st:=SurfaceTool.new()
            var cube:=BoxMesh.new()
            cube.size=Vector3.ONE*.64
            st.append_from(cube,0,Transform3D(Basis.IDENTITY,center))
            block.mesh=st.commit()
            world.add_child(block)
            f.surface(block)
        for g in pilot.guns.values():
            g.angle=g.mount.desired(pilot.predicted)
        f.incoming.clear()
        pilot.think(t,.025)
        var sides:=[]
        for h in f.incoming:sides.append(h.source_side)
        var allowed:=["L","R"] if side=="clear" else (["R"] if side=="L" else ["L"])
        verify(allowed.size()==sides.size() and sides.all(func(k):return k in allowed),"AI cover "+side+" fired "+str(sides))
        f.incoming.clear()
        if side!="clear":f.surfaces.pop_back()
        block.free()
        t+=1.
    pilot.resume_ai()

func run():
    var win=get_window()
    Session.free_bench(win)
    var ledger=Session.account(win)
    ledger.fleet[0].slots.weapon_l="b8b_r02"
    ledger.fleet[1].slots.weapon_l="b8b_r02"
    ledger.fleet[1].slots.weapon_r=""
    verify(ledger._path.is_empty(),"training ledger in memory")
    var cost:int=ledger.dp_cost(0)
    verify(ledger.ready(0) and ledger.ready(1) and ledger.ready(2) and cost==ledger.dp_cost(2)+60,"two, left, right ready with second mount cost")
    await scene(Session.BAY)
    verify(world.active_fit().has("weapon_l") and world.active_fit().has("weapon_r"),"actual dual workshop")
    await picture("01-workshop")
    world.launch_trial()
    await get_tree().scene_changed
    world=get_tree().current_scene
    world.set_process(false)
    world.set_process_input(false)
    world.captured=true
    c=world.cannon
    verify(c.guns.size()==2,"workshop to live range")
    if c.guns.size()!=2:
        get_tree().quit(2)
        return
    var a=c.guns.L
    var b=c.guns.R
    advance(10)
    verify(a.mount!=b.mount and a.cfg!=b.cfg and a.cfg.primary!=b.cfg.primary and a.cfg.mount_profile!=b.cfg.mount_profile,"two independently mutable weapons")
    verify(a.mount.muzzle().distance_to(b.mount.muzzle())>1. and a.mount.muzzle().distance_to(b.mount.muzzle())<2.5,"two different muzzle positions")
    print("R04 target ",c.target_point," L ",a.angle," ",a.impact.get("id")," R ",b.angle," ",b.impact.get("id"))
    verify(a.impact.id==0 and b.impact.id==0,"both bores reach the same target")
    verify(a.angle.x>b.angle.x,"opposed convergence")
    verify(Ball.limit(a.cfg,Vector2(-50,-50),"L")==Vector2(-8,-15) and Ball.limit(b.cfg,Vector2(50,50),"R")==Vector2(8,20),"mirrored mechanical stops")
    verify(Ball.limit(a.cfg,Vector2(20,0),"L").x==10 and Ball.limit(b.cfg,Vector2(-20,0),"R").x==-10,"inward 10 degrees")
    await picture("02-aim")
    c.switch_view(0)
    advance(10)
    await picture("03-pair")
    c.trigger(true)
    advance(3)
    verify(a.shots==1 and b.shots==0 and a.bloom>0. and b.bloom==0.,"left only and independent kick")
    c.trigger(true,MOUSE_BUTTON_RIGHT)
    c.trigger(false,MOUSE_BUTTON_RIGHT)
    advance(1)
    verify(a.shots==1 and b.shots==1 and b.last_hit.source_side=="R","right tap between frames")
    c.trigger(true,MOUSE_BUTTON_RIGHT)
    advance(19)
    verify(a.shots==2 and b.shots==2,"simultaneous hold")
    c.trigger(false)
    advance(18)
    verify(a.shots==2 and b.shots==3,"release left independently")
    both(false)
    for rate in [30,60,120]:
        world._warp(0)
        both(true)
        advance(int(rate),float(rate))
        verify(a.shots==4 and b.shots==4,"200 rpm for 1s at "+str(rate)+" fps")
        both(false)
    world._warp(0)
    world.rig.armor.damage.BELT_L=99
    both(true)
    advance(30)
    verify(a.shots==1 and b.shots==2 and not world.rig.armor.can_fire("L") and world.rig.armor.can_fire("R"),"broken left belt leaves one chambered")
    world._warp(0)
    both(true)
    c.cancel()
    advance(4)
    verify(a.shots+b.shots==0,"no pending shot after cancellation")
    c.switch_view(1)
    advance(3)
    verify(a.mount.carriage.layers==5 and b.mount.carriage.layers==5,"cockpit both weapons")
    world.look.hold(world)
    var previous:Vector2=a.angle
    world.gaze+=.25
    advance(2)
    verify(a.angle==previous,"free look holds aim")
    world.look.release(world)
    world._warp(0)
    world.sandbox_panel.resume()
    c.switch_view(0)
    advance(5)
    both(true)
    advance(1)
    both(false)
    verify(a.shots==1 and b.shots==1 and a.last_hit.source_side=="L" and b.last_hit.source_side=="R","salvo retains both shot origins")
    await picture("04-salvo")
    c.field.sandbox.clear(false)
    advance(2)
    verify(c.field.sandbox.spawn(0),"spawn after clearing")
    world.inspect_ui.change_site()
    await get_tree().scene_changed
    world=get_tree().current_scene
    verify(world.active_fit().has("weapon_l") and world.active_fit().has("weapon_r"),"return from range to dual bench")
    for side in ["L","R"]:
        var slot:="weapon_l" if side=="L" else "weapon_r"
        win.set_meta("bay_state",{slot:{"part":"b8b_r02"}})
        await scene("res://showcase/mill/mill.tscn")
        c=world.cannon
        world.captured=true
        advance(3)
        c.trigger(true,MOUSE_BUTTON_RIGHT)
        advance(2)
        verify(c.guns.size()==1 and c.guns.has(side) and c.shots==0,"no phantom trigger "+side)
        c.trigger(true)
        advance(2)
        verify(c.shots==1 and c.last_hit.source_side==side,"single LMB "+side)
        both(false)
    Session.select_run(win,ledger,false)
    await scene(Session.FIELD)
    c=world.cannon
    var plan=world.panel.plan
    plan.assign(0,plan.PILOT)
    plan.assign(1,plan.AUTO)
    plan.assign(2,plan.HOLD)
    await picture("05-deploy")
    verify(world.launch_formation(),"real deployment from drill ledger")
    if not world.started:
        print("FORMATION ",world.message)
        get_tree().quit(3)
        return
    var main=world.units[0].gun
    var wing=world.units[1].gun
    verify(c.guns.size()==2 and wing.guns.size()==1 and wing.guns.has("L"),"pair and one-sided wing")
    var credits=world.op.dp.player
    both(true)
    world.step_battle(.025)
    verify(main.shots==1 and main.guns.L.shots==1 and main.fx.flashes==1 and main.guns.L.fx.flashes==1,"two simultaneous battle shots")
    await picture("06-battle")
    world._menu(false)
    world.command("take",1)
    verify(world.current_id==1 and not c.held and not c.right_held and not c.tapped and not c.right_tapped,"drop both triggers when transferring")
    world.step_battle(.02)
    verify(wing.shots==0,"no accidental shot on takeover")
    c.trigger(true)
    world.step_battle(.025)
    verify(wing.shots==1 and wing.last_hit.source_side=="L","pilot left-only ally")
    world._menu(false)
    world.command("take",0)
    verify(world.current_id==0 and world.op.dp.player==credits and main.guns.L.due>world.op.elapsed and main.due>world.op.elapsed,"switch back preserves cost and cooldowns")
    c.switch_view(1)
    for i in 12:world.step_battle(.025)
    await picture("07-cab")
    main.rig.armor.damage.GUN=99
    both(true)
    for i in 22:world.step_battle(.025)
    verify(main.shots==1 and main.guns.L.shots>1 and main.rig.armor.can_fire(),"right destroyed, left remains live")
    both(false)
    main.rig.armor.reset()
    main.rig.armor.damage.MAG=99
    for i in 14:world.step_battle(.025)
    c.trigger(true)
    world.step_battle(.025)
    both(false)
    verify(not main.rig.armor.can_fire("L") and main.rig.armor.can_fire("R"),"shared magazine has 2 separate chamber states")
    world._menu(false)
    world.command("take",1)
    verify(main.fx.remote and main.guns.L.fx.remote,"AI owns both stations")
    world._menu(false)
    world.command("take",0)
    verify(not main.rig.armor.can_fire("L") and main.rig.armor.can_fire("R"),"chambers retained on handover")
    both(true)
    for i in 15:world.step_battle(.025)
    verify(not main.rig.armor.can_fire() and main.shots==2,"only one remaining round after handover")
    both(false)
    check_cover(main)
    main.rig.armor.damage.HUMAN=99
    world.step_battle(.025)
    var wreck=world.units[0].wreck
    verify(wreck!=null and wreck.hull.is_inside_tree() and main.mount.get_parent()==wreck.hull and main.guns.L.mount.get_parent()==wreck.hull,"pair retained on physical wreck")
    print("R04 CHECKS ",pass_count," passed, ",failures," failed")
    get_tree().quit(0 if failures==0 else 1)
