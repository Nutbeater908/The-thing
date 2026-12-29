extends "arena_checks.gd"
## --audit --arena-check --r3. Use real scene actions and fire control. The
## second phase deliberately places actors to isolate the blast and cover.
var solo
var other
var target
var he
var shooter_idx:int

func run():
    if not "--audit" in args:
        get_tree().quit(2)
        return
    var win=get_window()
    win.set_meta("field_draft",{"keep":true})
    win.set_meta("arena_site","pad")
    var base=Trial.opening(win)
    verify(Trial.arm(win,base),"garage opens")
    await scene(Trial.BAY)
    await picture("01-garage")
    world.select_slot(world.BayFit.RIGHT)
    world.slot_menu.close()
    world.ammo("R",true)
    verify(Trial.explosive(world.selection,"R") and world.outfit_build.weapons.R.primary.high_explosive,"HE chosen at bench")
    world.choose("L","t73_c")
    verify(not world.outfit_build.weapons.L.primary.high_explosive and Trial.POD.primary.shaped_charge,"unchanged HEAT in left pod and catalog")
    world.exchange()
    verify(Trial.explosive(world.selection,"L") and not Trial.explosive(world.selection,"R"),"drum moves with side")
    world.exchange()
    await picture("02-mixed-drums")
    world.hud.controls.battle.pressed.emit()
    verify(world.pending_action=="部署","require confirmation before deploying new drums")
    world.hud.controls.seal.pressed.emit()
    await enter()
    verify(w.is_blockout() and w.panel.is_pad() and w.data.arena_extent==Vector2(560,360),"pad bounds")
    verify(w.panel.plan.role==[0,2,2] and w.panel.plan.check(w)=="","one pilot, two reserves")
    verify(w.panel.drums.R.host.visible and w.panel.drums.L.host.visible,"independent drum keys")
    w.panel.drums.L.host.pressed.emit()
    w.panel.drums.R.host.pressed.emit()
    verify(Trial.explosive(w.op.roster[0].outfit,"L") and not Trial.explosive(w.op.roster[0].outfit,"R"),"deployment load override")
    verify(not Trial.explosive(w.op.roster[2].outfit,"L") and Trial.explosive(w.op.roster[2].outfit,"R"),"reserve drums untouched")
    w.panel.buttons.exercise.pressed.emit()
    await enter()
    verify(not w.is_blockout() and not w.panel.is_pad() and w.objective==Vector3(80,0,80) and w.panel.plan.check(w)=="","mill chart and legal positions")
    verify(Trial.explosive(w.op.roster[0].outfit,"L"),"kept drum when changing site")
    await picture("03-steel")
    w.panel.buttons.exercise.pressed.emit()
    await enter()
    verify(w.is_blockout() and w.op.objective_name=="调车场","switch back to pad")
    var plan=w.panel.plan
    var slot=Vector3(112.,0.,150.)
    verify(w.panel._point(w.panel._project(slot))==slot,"metric map round trip")
    verify(not w.panel.arrange(0,w.objective) and w.panel.arrange(0,slot),"reject outside band, allow west position")
    w.panel.face_at(w.panel._project(Vector3(170.,0.,150.)))
    w.panel.select_unit(1)
    w.panel.buttons.wing.pressed.emit()
    verify(plan.check(w)=="" and plan.cost(w.op)==560,"pilot and wingman combined DP")
    w.panel.select_unit(2)
    w.panel.buttons.wing.pressed.emit()
    verify(not w.panel.commit_plan() and not w.started and w.op.dp.player==610,"over budget leaves roster and balance intact")
    w.panel.buttons.hold.pressed.emit()
    w.panel.select_unit(0)
    w.panel.buttons.difficulty.pressed.emit()
    verify(Trial.explosive(w.op.roster[0].outfit,"L") and plan.check(w)=="","difficulty preserves loadout and orders")
    await picture("04-plotted")
    w.panel.buttons.commit.pressed.emit()
    verify(w.started and w.current_id==0 and w.op.dp.player==50 and field.walkers.size()==7,"deploy both without double debit")
    if not w.started:
        get_tree().quit(1)
        return
    verify(w.rig.global_position.distance_to(slot)<.01 and is_zero_approx(w.rig.heading),"driver position & heading")
    verify(c.guns.L.cfg.primary.high_explosive and c.guns.R.cfg.primary.shaped_charge,"mixed drums in battle")
    verify(win.get_meta("field_draft")=={"keep":true},"campaign draft untouched")
    w.choose_drum(0,"R")
    verify(not Trial.explosive(w.op.roster[0].outfit,"R"),"no rearming deployed squad")
    solo=w.units[0]
    shooter_idx=solo.gun.idx
    he=c.guns.L.cfg
    target=field.walkers.filter(func(t):return t.team==1 and not t.node.has_method("t2_chassis"))[0]
    other=field.walkers.filter(func(t):return t.team==1 and t.node.has_method("t2_chassis"))[0]
    c.switch_view(1)
    field.zoom=true
    place(solo,Vector3(245,0,180),0.)
    place(target,Vector3(295,0,180),PI)
    w.gaze=0.
    w.pitch=-.008
    step(22)
    verify(c.aim.id==target.gun.idx,"M1 in sight")
    c.guns.L.rng.seed=723
    c.trigger(true,MOUSE_BUTTON_LEFT)
    c.trigger(false,MOUSE_BUTTON_LEFT)
    step(1)
    verify(c.guns.L.shots==1 and c.guns.R.shots==0 and c.pods.flights.size()==1,"single HE round in flight")
    step(16)
    var h=c.guns.L.last_hit
    print("LIVE HE ",h.get("id",-9),"  ",h.get("report",{}).get("result","no report"),"  ",h.get("report",{}).get("path",[]))
    verify(h.get("report",{}).has("blast") and not h.report.has("jet"),"HE impact instead of jet")
    verify(solo.node.armor.pod_rounds=={"L":7,"R":8},"independent drum consumption")
    verify(c.overlay.hit_replay!=null,"HE opens the hit camera")
    if c.overlay.hit_replay and h.has("report"):
        var replay=c.overlay.hit_replay
        verify(not replay.shot.blast.is_empty() and replay.shot.fragments==h.report.fragments,"projected fragment evidence")
        verify(not replay.shot.missile and replay.shot.jet.is_empty(),"HE shows a shell, never a missile or jet")
        replay._process(.25)
        await picture("05-he-impact")
        replay._process(.15)
        await picture("06-he-replay")
    check_blast()
    check_roof()
    w._menu(true)
    w.command("retreat")
    w.command("retry")
    await enter()
    verify(w.is_blockout() and Trial.explosive(w.op.roster[0].outfit,"L") and w.op.dp.player==610,"fresh match, preserve selected ammo")
    w.command("bay")
    await get_tree().scene_changed
    world=get_tree().current_scene
    world.set_process(false)
    verify(Trial.explosive(world.selection,"R") and not Trial.explosive(world.selection,"L"),"garage is independent from temporary deployment choice")
    world.choose("L","b8b_r02")
    await open_lab()
    c.guns.R.rng.seed=723
    fire_once(MOUSE_BUTTON_RIGHT)
    advance(24)
    verify(c.guns.R.last_hit.get("report",{}).has("blast"),"range uses same HE resolver")
    await picture("07-lab")
    await return_bench()
    await check_projectile("t73_c",false)
    await check_projectile("ss11",true)
    verify(world.scene_file_path==Trial.BAY,"returned to garage after final range shot")
    # Let the final hangar sky render before tearing down its GL textures.
    for frame in 2:await get_tree().process_frame
    get_tree().unload_current_scene()
    # The dummy audio device consumes wall time even with accelerated rendering.
    # Bound the frame count too, so --fixed-fps cannot exhaust --quit-after.
    for i in 13:
        await get_tree().process_frame
        OS.delay_msec(20)
    print("R3 INTEGRATION ",pass_count," passed ",failures," failed")
    get_tree().quit(0 if failures==0 else 1)

func check_projectile(id:String,missile:bool):
    # Re-selecting the mounted T73 turns the lab HE drum back into HEAT.
    world.choose("R",id)
    await open_lab()
    c.guns.R.rng.seed=723
    fire_once(MOUSE_BUTTON_RIGHT)
    advance(62 if missile else 24)
    var hit=c.guns.R.last_hit
    var replay=c.overlay.hit_replay
    verify(hit.get("report",{}).has("jet") and replay!=null,id+" produces a real HEAT contact")
    if replay and hit.has("report"):
        verify(not replay.shot.jet.is_empty() and replay.shot.missile==missile,id+" jet is independent of projectile type")
        verify(replay.projectile.mesh==(replay.missile_art if missile else replay.round_art),id+" correct projectile mesh")
        if missile:
            var unguided=hit.duplicate()
            unguided.guided=false
            var photo=preload("../combat/hit_replay.gd").snapshot(c.field.walkers[hit.id].node,unguided,hit.report,1)
            verify(photo.missile,"guidance loss does not turn a missile into a shell")
    await return_bench()

func place(t,p:Vector3,angle:float):
    t.node.reset(p,angle)
    t.node.refresh_bounds()
    t.center=t.node.frame.global_position

func ground_shot(p:Vector3)->Array:
    var start=p+Vector3.UP*12.
    var h=field.scenery(start,Vector3.DOWN,13.)
    verify(h.hit and absf(h.point.y)<.02,"real floor at "+str(p))
    h.merge({"source":shooter_idx,"source_side":"L","start":start,"weapon_cfg":he,"dir":Vector3.DOWN,"proof":false})
    field.land_round(h,he,Vector3.DOWN)
    var waves=field.incoming.duplicate()
    w._resolve()
    return waves.filter(func(row):return row.has("report"))

func check_blast():
    # Same collision triangles as the two-player engagement. Move actors, not the arena.
    if target.disabled:target=field.walkers.filter(func(t):return t.team==1 and not t.disabled and t!=other)[0]
    target.node.armor.reset()
    other.node.armor.reset()
    var origin=Vector3(283.,0.,180.)
    place(target,origin+Vector3(0,0,2.4),PI)
    place(other,origin-Vector3(0,0,2.4),PI)
    var score=w.op.roster[solo.uid]
    var before_hits:int=score.hits
    var waves=ground_shot(origin)
    print("FLOOR ",waves.map(func(h):return [h.id,h.report.path]))
    verify(waves.size()==2 and waves[0].id!=waves[1].id,"floor damages two exposed machines once each")
    verify(score.hits==before_hits+1 and waves.filter(field.primary_effect).size()==1,"one hit credit for two affected machines")
    verify(waves.all(func(h):return not h.report.fragments.is_empty() and h.report.fragments.all(func(edge):return edge.kind=="blast" and edge.damaged and edge.start.distance_to(edge.end)>.01)),"floor produces nonempty blast tracks without internal rays")
    var replay=c.overlay.hit_replay
    if replay:
        var shot:Dictionary=replay.shot
        verify(shot.nearby and shot.additional==1 and not shot.fragments.is_empty(),"splash replay contains real tracks and one other victim")
        verify(waves.any(func(wave):return field.primary_effect(wave) and shot.target==field.walkers[wave.id].node.get_instance_id() and shot.fragments==wave.report.fragments),"camera follows selected splash report")
    var exposed:=waves.duplicate()
    var friendly=w.units[1]
    place(friendly,Vector3(263.,0.,181.6),0.)
    var before=friendly.node.armor.damage.duplicate()
    verify(ground_shot(Vector3(263,0,180)).is_empty() and friendly.node.armor.damage==before,"friendly splash suppressed")
    var block:=MeshInstance3D.new()
    var box:=BoxMesh.new()
    box.size=Vector3(9.,9.,.15)
    block.mesh=box
    block.mesh=scaled_box(box,origin+Vector3(0,3.,.56))
    field.add_child(block)
    field.surface(block)
    print("WALL ",block.get_aabb()," probe ",field.scenery(origin+Vector3.UP*.018,Vector3.BACK,3.))
    verify(not field._clear_for_blast(origin+Vector3.UP*.018,origin+Vector3.BACK*2.+Vector3.UP*2.,target.gun.idx),"physical barrier between burst & victim")
    for event in target.node.armor.last.events:
        print("EXPOSURE ",event.id," ",target.node.frame.global_transform*event.point-origin)
    target.node.armor.reset()
    other.node.armor.reset()
    waves=ground_shot(origin)
    print("SHIELDED ",waves.map(func(h):return [h.id,h.report.path]))
    verify(waves.size()==1 and waves[0].id==other.gun.idx and target.node.armor.damage.is_empty(),"solid barrier blocks only the covered side")
    field.surfaces.pop_back()
    block.queue_free()
    verify(ground_shot(origin+Vector3(11,0,0)).is_empty(),"no damage at distance")
    var fake={"id":-1,"hit":false,"source":shooter_idx,"dir":Vector3.DOWN,"start":origin+Vector3.UP,"point":origin,"weapon_cfg":he}
    field.land_round(fake,he,Vector3.DOWN)
    verify(field.incoming.size()==1,"range timeout cannot detonate")
    w._resolve()
    verify(score.hits==before_hits+2,"friendly, distant and timed out shots get no hit credit")
    if exposed.size()==2:check_priority(origin,exposed[0])

func check_priority(origin:Vector3,exposure:Dictionary):
    # The first target has one remaining hip with 1 point. The same blast
    # should disable it and damage the second, without switching focus twice.
    target.node.armor.reset()
    other.node.armor.reset()
    var victim=field.walkers[exposure.id]
    var armor=victim.node.armor
    var leg_hits=exposure.report.events.filter(func(event):return event.id in ["L","R"])
    verify(not leg_hits.is_empty(),"first exposed victim has a visible leg")
    if leg_hits.is_empty():return
    for key in ["L","R","GUN","GUN_L"]:
        if armor.cfg.modules.has(key):armor.damage[key]=armor.cfg.modules[key].points
    armor.damage[leg_hits[0].id]-=1
    verify(not armor.inactive(),"damaged fixture still active before blast")
    var score=w.op.roster[solo.uid]
    var old_stops:int=score.stops
    var old_hits:int=score.hits
    var pair=ground_shot(origin)
    verify(pair.size()==2 and victim.disabled and score.stops==old_stops+1 and score.hits==old_hits+1,"one fatality, one credited round, two reports")
    verify(pair.size()==2 and field.primary_effect(pair[0]) and not field.primary_effect(pair[1]),"fatal effect outranks later superficial damage")
    var replay=c.overlay.hit_replay
    verify(replay and replay.shot.target==victim.node.get_instance_id() and replay.shot.rank==5 and replay.shot.additional==1,"replay stays on the disabled victim")

func check_roof():
    # Pick one actual thin roof triangle on a fresh target. Probes use an
    # isolated armor state. Only the chosen shot goes through live resolution.
    var choices=field.walkers.filter(func(t):return t.team==1 and not t.disabled and not t.node.has_method("t2_chassis"))
    verify(not choices.is_empty(),"light target available for a roof hit")
    if choices.is_empty():return
    var victim=choices[0]
    victim.node.armor.reset()
    place(victim,Vector3(305,0,180),PI)
    var frame:Transform3D=victim.node.frame.global_transform
    var sample=victim.node.armor.clean_copy()
    var hit:Dictionary={}
    for x in range(-8,9):
        for z in range(-4,5):
            var start:=frame*Vector3(x*.18,6.,z*.18)
            var h:Dictionary=field.ray(start,Vector3.DOWN,12.,shooter_idx)
            if h.id!=victim.gun.idx or h.get("piece","")!="Welded":continue
            sample.reset()
            var report:Dictionary=sample.shoot(frame,h,Vector3.DOWN,false,he)
            if not report.events.any(func(e):return e.get("kind","")=="fragment"):continue
            h.merge({"source":shooter_idx,"source_side":"L","start":start,"weapon_cfg":he,"dir":Vector3.DOWN,"proof":false})
            hit=h
            break
        if not hit.is_empty():break
    verify(not hit.is_empty() and victim.node.armor.damage.is_empty(),"thin plate candidate selected without live damage")
    if hit.is_empty():return
    c.overlay.clear_hit()
    field.land_round(hit,he,Vector3.DOWN)
    w._resolve()
    var replay=c.overlay.hit_replay
    verify(hit.has("report") and hit.report.blast.breach and replay and replay.visible,"HE roof breach opens a hit replay")
    if not replay or not hit.has("report"):return
    var shards=hit.report.fragments.filter(func(ray):return ray.kind=="fragment" and ray.damaged)
    print("ROOF ",hit.report.zone," ",hit.report.path)
    verify(not shards.is_empty() and replay.shot.fragments==hit.report.fragments,"real internal damage rays survive snapshot")
    var before=victim.node.armor.damage.duplicate()
    replay._process(.54)
    verify(replay.cutaway and shards.all(func(ray):return replay.last_heat.has(ray.id)),"cutaway reveals affected internals")
    verify(victim.node.armor.damage==before,"playing fragment tracks cannot deal damage twice")

func scaled_box(box:BoxMesh,at:Vector3)->ArrayMesh:
    var st=SurfaceTool.new()
    st.append_from(box,0,Transform3D(Basis.IDENTITY,at))
    return st.commit()
