extends "../t2/checks.gd"
var w
var field
var args=OS.get_cmdline_user_args()

func enter():
    await get_tree().scene_changed
    w=get_tree().current_scene
    w.set_process(false)
    w.set_process_input(false)
    world=w
    c=w.cannon
    field=w.field

func begin():
    var win=get_window()
    var outfit=Trial.opening(win)
    if "--m1" in args:outfit={"model":Trial.M1,"L":"b8b_ap","R":"ss11"}
    if "--swap" in args:outfit.leg_R=Trial.M1 if outfit.model==Trial.T2 else Trial.T2
    if "--double" in args:outfit.L="t73_c"
    if "--solo" in args:outfit.L=""
    win.set_meta("easy_battle","--standard" not in args)
    verify(Trial.arm(win,outfit),"valid opening kit")
    await scene(Trial.BAY)
    world.hud.controls.battle.pressed.emit()
    await enter()
    verify(w.panel.visible and not w.started and w.op.roster[0].outfit==outfit,"deploy station card")
    verify(w.op.roster[1].outfit.model!=outfit.model and w.op.roster[2].outfit==outfit,"reserve and escort")
    await picture("10-deploy")

func step(n:int,hz:=60.):
    for i in n:w.step_battle(1./hz)

func summary():
    var fired:=0
    var hits:=0
    var down:=[0,0]
    var active:=[0,0]
    var stores:=[]
    var shifts:=0
    for t in field.walkers:
        if t.disabled:down[t.team]+=1
        else:active[t.team]+=1
        for gun in t.gun.guns.values():
            fired+=gun.shots
            if gun.cfg.is_pod():stores.append([t.uid,gun.shots])
        hits+=int(w.op.roster[t.uid].hits)
        shifts+=t.gun.maneuvers
    print("CLOCK ",snappedf(w.op.elapsed,.1)," alive ",active," at A ",w.inside," disabled ",down," score ",w.op.score," shots ",fired," on target ",hits," shifts ",shifts," pods ",stores," ms ",Time.get_ticks_msec())

func verify_scoring():
    var Operation=preload("../battle/operation.gd")
    var rules=preload("arena.tres")
    var match_op=Operation.new(true,rules)
    match_op.tick(10.,1,1)
    verify(match_op.progress==0. and match_op.majority==-1,"equal pressure freezes")
    match_op.tick(12.,2,1)
    verify(match_op.holder==0 and match_op.majority==0 and match_op.score[0]==0.,"blue wins at half speed")
    match_op.tick(6.,3,1)
    verify(match_op.points(0)==3,"numerical advantage scores at half speed")
    match_op.tick(12.,1,2)
    verify(match_op.majority==1 and match_op.holder==-1 and is_zero_approx(match_op.progress),"red neutralizes")
    match_op.tick(8.,0,1)
    verify(match_op.holder==1 and match_op.points(1)==2,"uncontested takeover at full speed")
    var short_op=Operation.new(true,rules)
    short_op.tick(6.58,1,0)
    short_op.tick(180.,1,1)
    verify(short_op.points(0)==short_op.points(1) and short_op.result=="平局","displayed tie stays a tie")
    var slow=Operation.new(true,rules)
    slow.tick(150.,1,3)
    verify(slow.result=="失利" and slow.points(1)==45 and is_equal_approx(slow.elapsed,102.),"resolve inside a long frame")
    var normal=Operation.new()
    normal.tick(18.,3,1)
    verify(normal.progress==0. and normal.majority==-1,"unchanged campaign contest")

func pressure():
    # Render all 14 sets of paint, including invisible pilots and the wrecks
    # sharing their finishes. The GL driver previously ran out of slots at six.
    w.command("drive",0,0)
    w._menu(true)
    w.op.tick(90.,0,0)
    verify(w._deploy(1,1) and w._deploy(2,0),"dispatch full reserve")
    for round_index in 4:
        if w.units.size()==w.op.roster.size():break
        for t in field.walkers:
            if t.disabled or w.op.roster[t.uid].owner=="player":continue
            t.node.armor.damage.BUS=t.node.armor.cfg.modules.BUS.points
        w._resolve()
        w._reinforce()
        for wait in 3:await get_tree().process_frame
    verify(w.units.size()==14,"full column arrived")
    verify(field.walkers.filter(func(t):return t.disabled and is_instance_valid(t.wreck)).size()>=7,"retained wrecks")
    var fixed=RenderingServer.get_current_rendering_method()=="gl_compatibility"
    var colored:=0
    var instanced:=0
    for t in field.walkers:
        var seen:=false
        for ob in t.node.find_children("*","MeshInstance3D",true,false):
            var mat=ob.material_override
            if not mat is ShaderMaterial or mat.shader==null:continue
            var src=mat.shader.code
            if not src.contains("uniform vec4 tt_coat"):continue
            var local=src.contains("instance uniform vec4 tt_coat")
            if local:instanced+=1
            var v=ob.get_instance_shader_parameter("tt_coat") if local else mat.get_shader_parameter("tt_coat")
            if v is Vector4 and v.x>0.:seen=true
        if seen:colored+=1
        else:print("STOCK ",t.uid," ",w.op.roster[t.uid].outfit.model," ",t.node.steel.shader.resource_path)
    print("COATS drivers=",field.walkers.size()," painted=",colored," per-mesh uniforms=",instanced)
    verify(colored>=13,"coating retained on player, enemies and escorts")
    verify(not fixed or instanced==0,"GL constant paint has no mesh quota")
    w.command("take",2)
    step(8)
    for wait in 5:await get_tree().process_frame
    verify(w.captured and w.current_id==2,"reserve amid wrecks")
    await picture("18-stress")

func simulate_match():
    w.command("ai",0,0)
    w.command("watch")
    var tick:=0
    var fielded=1
    var dt:=1./24.
    while w.op.result=="" and tick<4500:
        if tick%240==0:summary()
        if fielded<3 and (w.units[0].disabled or (fielded==1 and w.op.elapsed>=32.) or (fielded==2 and w.op.elapsed>=70.)) and w.op.can_deploy(fielded):
            if w._deploy(fielded,fielded%2):fielded+=1
        w.step_battle(dt)
        tick+=1
        await get_tree().process_frame
    summary()
    for t in field.walkers:
        var row=w.op.roster[t.uid]
        var a=t.node.armor
        print("UNIT ",t.uid," ",row.owner," ",row.outfit.model," ",row.weapon_name," ",row.status," ",a.reason()," dmg ",a.damage," hits ",row.hits," stops ",row.stops," loc ",t.node.position)
    verify(w.op.result!="" and w.panel.visible,"natural end screen")
    await picture("17-result")
    verify(w.op.roster.any(func(r):return r.hits>0 and r.owner=="enemy"),"red hits")
    verify(w.op.roster.any(func(r):return r.hits>0 and r.team==0),"blue hits")
    verify(field.walkers.any(func(t):return t.team==1 and t.node.has_method("t2_chassis") and t.gun.guns.values().any(func(g):return g.cfg.is_pod() and g.shots>0)),"enemy pod live")

func drill():
    w.panel.buttons.difficulty.pressed.emit()
    verify(w.op.rules.enemy_pilot==null,"normal response")
    w.panel.buttons.difficulty.pressed.emit()
    verify(w.op.rules.enemy_armor==null and w.op.rules.enemy_pilot!=null,"real plates in relaxed play")
    verify(w.panel.has_method("commit_plan") and w.panel.preparing(),"live plotting station")
    verify(w.panel.plan.check(w)=="","valid landing zone "+w.panel.plan.check(w))
    w.panel.buttons.commit.pressed.emit()
    verify(w.current_id==0 and w.started and w.captured and field.walkers.size()==6,"own drive and 5 AI")
    verify(c.build.cabin.part_id=="cab_t2" and c.guns.R.cfg.is_pod(),"T2 pilot")
    verify(field.walkers.filter(func(t):return t.team==1 and t.node.has_method("t2_chassis")).size()==1,"enemy T2")
    var enemy=field.walkers.filter(func(t):return t.team==1 and t.node.has_method("t2_chassis"))[0]
    var m1=field.walkers.filter(func(t):return t.team==1 and not t.node.has_method("t2_chassis"))[0]
    var source=w.units[0]
    verify(source.node.armor!=enemy.node.armor and enemy.node.armor.art.meshes.ENG!=m1.node.armor.art.meshes.ENG,"independent machines")
    step(25)
    await picture("11-departure")
    c.switch_view(1)
    step(8)
    verify(w.cam.global_position.distance_to(source.node.eyes)<.05,"T2 initial lens")
    await picture("12-prism")
    # A clear 50 m firing lane on either map, independent of AI routing.
    var origin:=Vector3(245,0,180) if w.is_blockout() else Vector3(80,0,166)
    var heading:=0. if w.is_blockout() else -PI*.5
    source.node.reset(origin,heading)
    source.node.refresh_bounds()
    enemy.node.reset(origin+Vector3(cos(heading),0,sin(heading))*50.,heading+PI)
    enemy.node.refresh_bounds()
    w.gaze=heading
    w.pitch=-.008
    w.field.zoom=true
    step(22)
    print("TRACK ",c.aim," ",c.guns.R.impact)
    verify(c.aim.id==enemy.gun.idx,"target T2 on reticle")
    both(true)
    step(1)
    both(false)
    verify(c.guns.L.shots==1 and c.guns.R.shots==1 and c.pods.flights.size()==1,"one real flight and B8")
    verify(not source.node.armor.can_fire("R") and source.node.armor.pod_rounds.R==7,"drum indexed")
    step(24)
    verify(c.pods.flights.is_empty() and c.guns.R.last_hit.has("report") and c.guns.R.last_hit.report.has("jet"),"T73 routed to battle report")
    var replay=c.overlay.hit_replay
    verify(replay and replay.burst>=2 and replay.innards.ENG.mesh==enemy.node.armor.art.meshes.ENG,"successive T2 replay")
    if replay:replay._process(.42)
    await picture("13-hit")
    var remaining=source.gun.guns.R.due-w.op.elapsed
    w._menu(true)
    var at=w.op.elapsed
    step(22)
    verify(w.paused and w.op.elapsed==at,"pause")
    w.command("drive",1,1)
    verify(w.current_id==1 and not w.rig.has_method("t2_chassis") and c.guns.R.cfg.is_missile(),"take reserve M1")
    verify(c.pods!=source.gun.pods and is_equal_approx(source.gun.guns.R.due-w.op.elapsed,remaining),"independent reload at handoff")
    verify(field.feedback==0. and w.hit_label.is_empty() and not c.overlay.replaying(),"no old hit label after changing seats")
    step(12)
    await picture("14-escort")
    w._menu(false)
    w.command("take",0)
    verify(c.pods==source.gun.pods and not w.rig.armor.chambers.R,"rejoin T2 reload")
    step(303)
    verify(w.rig.armor.chambers.R and w.rig.armor.pod_rounds.R==7,"reload completed once")
    summary()
    # Inject terminal component damage to exercise both loss and handoff.
    # All shot traces and the separate full AI matches are unscripted.
    var a=enemy.node.armor
    a.damage.BUS=a.cfg.modules.BUS.points
    w._resolve()
    verify(enemy.disabled and is_instance_valid(enemy.wreck) and not enemy.node.visible,"T2 ragdoll")
    for i in 70:await get_tree().physics_frame
    verify(is_instance_valid(enemy.wreck) and enemy.wreck.hull.global_position.is_finite(),"wreck retained")
    a=source.node.armor
    a.damage.HUMAN=a.cfg.modules.HUMAN.points
    w._resolve()
    verify(w.panel.visible and source.disabled and w.current_id<0 and w.op.result=="","loss returns to reserve")
    await picture("15-redeploy")
    w.command("take",1)
    verify(w.current_id==1 and w.captured,"back in battle")
    w._menu(false)
    w.command("retreat")
    verify(w.op.result=="撤退" and w.panel.visible,"result")
    await picture("16-result")
    w.command("retry")
    await enter()
    verify(w.op.elapsed==0 and w.field.walkers.is_empty() and w.op.roster[0].outfit==Trial.selection(get_window()),"clean rematch")
    w.command("bay")
    await get_tree().scene_changed
    verify(get_tree().current_scene.selection==Trial.selection(get_window()),"return to garage")

func run():
    var win=get_window()
    var before=win.get_meta_list()
    verify_scoring()
    await begin()
    if "--pressure" in args:await pressure()
    elif "--sim" in args:await simulate_match()
    else:await drill()
    for key in [&"bay_state",&"front_pack",&"career_roster"]:
        verify((key in before)==win.has_meta(key),"campaign isolated "+key)
    print("ARENA SUITE ",pass_count," passed ",failures," failed")
    get_tree().quit(0 if failures==0 else 1)
