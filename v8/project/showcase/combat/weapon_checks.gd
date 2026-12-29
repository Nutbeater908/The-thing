extends Node
const Fit=preload("../bay/fit.gd")
const Catalog=preload("res://parts/catalog.tres")
const SLOT=Fit.RIGHT
var count:=0
var fails:=0
var folder:=""

func check(ok:bool,label:String):
    count+=1
    if not ok:
        fails+=1
        print("FAIL ",label)

func snap(name:String):
    if folder.is_empty():return
    await get_tree().create_timer(.36).timeout
    await RenderingServer.frame_post_draw
    var img=get_viewport().get_texture().get_image()
    print("VIEW ",name," ",img.get_size()," ",img.save_png(folder+"/"+name+".png"))

func _ready():
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--shots="):folder=arg.trim_prefix("--shots=")
    run.call_deferred()

func run():
    get_tree().change_scene_to_file("res://showcase/bay/bay.tscn")
    await get_tree().scene_changed
    # Let queued viewports and graphical resources complete an actual frame.
    if DisplayServer.get_name()!="headless":
        await RenderingServer.frame_post_draw
        await get_tree().process_frame
    var bay=get_tree().current_scene
    var exercise=bay.order.ledger
    var gun=Catalog.player_default
    var initial_rpm=gun.rpm
    var id=gun.part_id
    if "--weapon-reopen" in OS.get_cmdline_user_args():
        var ok=bay.fit.restore(true) and not bay.fit.state.has(SLOT)
        print("REOPEN empty weapon slot ",ok)
        get_tree().quit(0 if ok else 1)
        return
    var ui=bay.hud
    check(bay.fit.state[SLOT].part==id and bay.nodes.has(SLOT),"initial equipment")
    check(ui.cards.has(id) and ui.quote.text.contains("7007"),"warehouse and total")
    check(bay.nodes[SLOT].get_child_count()>8,"complete assembly")
    var position=bay.socket_position(SLOT)
    check(bay.nodes[SLOT].global_position.distance_to(position)<.0001,"right attachment")
    check(not bay.fit.matches(id,"bed") and not bay.fit.matches(id,"L"),"socket family")
    check(not bay.fit.plan(id,SLOT,false,0).has("after"),"occupied")
    ui.filter_by("武器")
    check(ui.cards[id].visible and not ui.cards.frame.visible,"weapon filter")
    ui.switch_mode(false)
    ui.cards[id].details_requested.emit()
    check(ui.details==id and ui.title.text==gun.display_name and ui.spec.lines[2].contains("0.12"),"resource details")
    await snap("weapon-card")
    ui.switch_mode(true)
    ui.filter_by("全部")
    ui.manual_right=false
    bay.choose(SLOT)
    var model=bay.nodes[SLOT]
    var detected:=false
    for m in model.get_children():
        if m is MeshInstance3D and m.get_meta("region")=="GUN":
            var pt=bay.cam.unproject_position(m.to_global(m.get_aabb().get_center()))
            if bay.parts.pick(bay.nodes,bay.cam,pt)==SLOT:
                detected=true
                break
    check(detected,"mesh selection")
    bay.instant=true
    bay.detach()
    check(not bay.nodes.has(SLOT) and ui.quote.text.contains("6338"),"detach and cost")
    check(bay.marks.has(SLOT),"right marker")
    await snap("socket")
    bay.history(true)
    check(bay.nodes.has(SLOT),"undo")
    bay.history(false)
    check(not bay.nodes.has(SLOT),"redo")
    bay.work_click(bay.marks[SLOT].label)
    # Empty sockets open the compatible inventory, without picking a weapon.
    check(ui.catalog_open and ui.socket_lock==SLOT and ui.category=="武器" and ui.cards[id].visible and bay.holding=="","click right socket")
    bay.cancel()
    ui.cards[id].button_down.emit()
    bay.point(bay.marks[SLOT].face,true)
    check(bay.preview.has("after") and bay.preview.targets==[SLOT],"drag snap as one part")
    check(bay.trial.get_child(0).global_position.distance_to(position)<.0001,"ghost alignment")
    await snap("weapon-snap")
    bay.confirm()
    check(not bay.nodes.has(SLOT) and ui.details==id and ui.stock_slot==SLOT and ui.proposal.has("after"),"preview before fitting")
    ui.commit_trial()
    check(bay.nodes.has(SLOT) and ui.quote.text.contains("7007"),"install")
    var saved:bool=bay.fit.save(true)
    check(saved,"armed save")
    if not saved:
        get_tree().quit(1)
        return
    bay.detach()
    check(bay.fit.restore(true) and bay.fit.state.get(SLOT,{}).get("part")==id,"armed restore")
    bay.refresh()
    var invalid=bay.fit.snapshot()
    invalid.parts[SLOT].part="unknown"
    check(Fit.validate(invalid).is_empty(),"reject unknown part")
    bay.choose(SLOT)
    bay.detach()
    check(bay.fit.save(true),"unarmed save")
    bay.inspect_ui.select_mode(2)
    var demo=bay.inspect_ui.fleet[0]
    check(demo.inner.size()==19 and not demo.armor.cfg.modules.has("GUN"),"no ghost magazine")
    bay.inspect_ui.change_site()
    await get_tree().scene_changed
    # Let queued viewports and graphical resources complete an actual frame.
    if DisplayServer.get_name()!="headless":
        await RenderingServer.frame_post_draw
        await get_tree().process_frame
    var w=get_tree().current_scene
    var c=w.cannon
    var f=c.field
    check(c.cfg==null and c.mount==null and not w.rig.armor.can_fire(),"unarmed deployment")
    check(w.rig.armor.can_move() and w.rig.armor.slots.size()==19,"unarmed drives")
    check(not f.pilot_parts.any(func(s):return s.size()>3 and s[3] in ["GUN","BELT"]),"no ghost hitbox")
    c.trigger(true)
    c.tick(.1)
    c.fire()
    check(c.shots==0 and not c.held and not c.fx.voice.playing,"no invisible gun")
    check(f.guards[0].cfg.part_id==id and f.guards[0].rig.armor.can_fire(),"guard still armed")
    await snap("unarmed")
    w.inspect_ui.toggle_inspect()
    w.inspect_ui.next_actor()
    check(w.inspect_ui.fleet[0].inner.size()==19 and w.inspect_ui.fleet[1].inner.size()==22,"per-machine interior")
    w.inspect_ui.toggle_inspect()
    f.sandbox.clear(false)
    check(f.sandbox.spawn(2),"opponent independent of player")
    if f.guards.size():
        for i in 150:c.tick(1./60.)
        check(f.guards[0].shots>0,"enemy can fire on unarmed pilot")
    for op in f.guards:op.fx.clear_all()
    f.sandbox.repair()
    w._warp(0)
    check(not w.rig.armor.can_fire() and w.rig.armor.can_move(),"repair and reset cannot add weapon")
    w.inspect_ui.change_site()
    await get_tree().scene_changed
    # Let queued viewports and graphical resources complete an actual frame.
    if DisplayServer.get_name()!="headless":
        await RenderingServer.frame_post_draw
        await get_tree().process_frame
    bay=get_tree().current_scene
    # The new bench opens the ledger's actual machine. An unarmed inspection
    # draft is deliberately separate and must be reloaded explicitly.
    check(bay.fit.restore(true),"restore empty inspection draft")
    bay.refresh()
    check(not bay.nodes.has(SLOT) and bay.hud.quote.text.contains("6338"),"empty state returns")
    bay.begin(id)
    bay.dock(SLOT)
    bay.confirm()
    bay.hud.commit_trial()
    var socket=bay.rig.to_local(bay.socket_position(SLOT))*preload("../inspection/model.gd").U
    bay.inspect_ui.change_site()
    await get_tree().scene_changed
    # Let queued viewports and graphical resources complete an actual frame.
    if DisplayServer.get_name()!="headless":
        await RenderingServer.frame_post_draw
        await get_tree().process_frame
    w=get_tree().current_scene
    c=w.cannon
    f=c.field
    var guard=f.guards[0]
    check(c.cfg.part_id==id and c.mount!=null and w.rig.armor.can_fire(),"armed deployment")
    check(w.rig.frame.to_local(c.mount.global_position).distance_to(socket)<.0001,"bay and combat coordinate parity")
    check(f.pilot_parts.any(func(s):return s.size()==4 and s[3]=="GUN"),"gun hitbox")
    check(c.cfg!=gun and c.cfg!=guard.cfg and c.cfg.primary!=guard.cfg.primary,"independent resources")
    check(w.rig.cfg!=guard.rig.cfg and w.rig.cfg!=Catalog.combat_leg.mobility and w.rig.cfg.forward==6.,"independent drive profiles")
    check(c.cfg.shot==c.fx.voice.stream and c.mount.anim.has_animation(c.mount.action),"audio and animation")
    c.cfg.rpm=400.
    c.cfg.primary.penetration_mm=PackedVector2Array([Vector2(0,58),Vector2(90,58)])
    check(guard.cfg.rpm==initial_rpm and gun.rpm==initial_rpm,"per-actor fire rate")
    var target=guard.rig.armor
    var hit={"piece":"R_Mount","point":Vector3.ZERO,"normal":Vector3.UP,"distance":30.}
    var own=target.shoot(Transform3D.IDENTITY,hit,Vector3.DOWN,false,c.cfg)
    var theirs=w.rig.armor.shoot(Transform3D.IDENTITY,hit,Vector3.DOWN,false,guard.cfg)
    check(own.pen==58. and is_equal_approx(theirs.pen,39.6) and is_equal_approx(gun.primary.penetration(30.),39.6),"shooter owns ammo")
    check(c.cfg.calibration.penetration(30.)==62.,"calibration separate")
    c.fire()
    check(c.shots==1 and c.fx.flashes==1 and c.last_hit.start.is_equal_approx(c.mount.muzzle()),"armed shot")
    var target_point=w.rig.frame.to_global(Vector3(40,1,0))
    var original=w.rig.frame.basis
    w.rig.frame.rotate_object_local(Vector3.BACK,.09)
    var stabilized=c.mount.desired(target_point)
    c.cfg.stabilization=0.
    check(stabilized.distance_to(c.mount.desired(target_point))>4.,"optional lean compensation")
    w.rig.frame.basis=original
    w._capture(false)
    await get_tree().create_timer(.42).timeout
    c.fx.clear_all()
    # Register a temporary copy, with no new asset files and no production save.
    var other=gun.runtime_copy()
    other.part_id="qa_variant"
    other.display_name="校验用副本"
    other.cost=100
    other.rpm=420.
    other.base_cone=.08
    other.primary.label="QA"
    other.primary.penetration_mm=PackedVector2Array([Vector2(0,50),Vector2(30,50),Vector2(150,25)])
    other.maximum_range=135.
    other.calibration=null
    Catalog.weapons.append(other)
    # Register the new ID in the already-created exercise ledger, just as
    # stock initialization does for catalog parts loaded before the session.
    exercise.stock[other.part_id]=1
    w.inspect_ui.change_site()
    await get_tree().scene_changed
    # Let queued viewports and graphical resources complete an actual frame.
    if DisplayServer.get_name()!="headless":
        await RenderingServer.frame_post_draw
        await get_tree().process_frame
    bay=get_tree().current_scene
    check(bay.hud.cards.has(other.part_id),"additional profile listed")
    check(Catalog.validate().is_empty(),"variant registered once")
    bay.hud.filter_by("武器")
    check(bay.hud.cards[other.part_id].visible,"variant filtered")
    bay.hud.cards[other.part_id].details_requested.emit()
    check(bay.hud.title.text==other.display_name and bay.hud.spec.lines[2].contains("0.08"),"variant detail values")
    bay.hud.filter_by("全部")
    bay.instant=true
    bay.choose(SLOT)
    bay.detach()
    bay.hud.cards[other.part_id].button_down.emit()
    bay.dock(SLOT)
    bay.confirm()
    bay.hud.commit_trial()
    check(bay.hud.quote.text.contains("6438") and bay.fit.state[SLOT].part==other.part_id,"variant slot and price")
    var pending:Dictionary=bay.order.quote(bay.fit.state)
    check(pending.error=="" and pending.stock[other.part_id]==0 and exercise.stock[other.part_id]==1,"trial quotes one unit without committing it")
    check(Fit.validate(bay.fit.snapshot())==bay.fit.state,"variant validates")
    check(bay.nodes[SLOT].get_child_count()>8,"variant articulated preview")
    bay.inspect_ui.toggle_analysis()
    var panel=bay.inspect_ui.analysis
    var index=panel.configs.find(other)
    check(index>=0 and panel.controls.weapon.get_item_text(index)==other.display_name,"variant attacker listed")
    if index>=0:
        panel.set_weapon(index)
        panel.controls.distance.value=30.
        check(panel.sim.power()==50. and panel.controls.ammo.item_count==1,"variant analysis primary only")
        panel.controls.distance.value=136.
        check(panel.sim.power()==0 and panel.sim.original.equipped==other,"range capped by weapon")
    bay.inspect_ui.toggle_analysis()
    bay.inspect_ui.change_site()
    await get_tree().scene_changed
    # Let queued viewports and graphical resources complete an actual frame.
    if DisplayServer.get_name()!="headless":
        await RenderingServer.frame_post_draw
        await get_tree().process_frame
    w=get_tree().current_scene
    c=w.cannon
    check(c.cfg.rpm==420. and c.cfg.primary.label=="QA" and c.cfg.base_cone==.08,"variant carried into battle")
    check(c.field.guards[0].cfg.part_id==id and c.field.guards[0].cfg.rpm==initial_rpm,"guard retains own loadout")
    check(c.field.guards[0].rig.armor.penetration(30.,false,c.cfg)==50.,"variant power parity")
    check(not c.field.targets[0].has("hp"),"armored target has no training HP")
    exercise.stock.erase(other.part_id)
    Catalog.weapons.erase(other)
    w._capture(false)
    w.queue_free()
    await get_tree().process_frame
    await get_tree().create_timer(.3).timeout
    print("WEAPON checks=",count," failed=",fails)
    get_tree().quit(int(fails>0))
