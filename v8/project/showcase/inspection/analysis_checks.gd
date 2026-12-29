extends Node
var count=0
var fails=0
var folder=""
var ui
var site
var panel
var sim
var target=Vector3(0.,.74,0.)
var sample={}
func check(ok,msg):
    count+=1
    if not ok:
        print("FAIL ",msg)
        fails+=1

# A headless Godot process uses the dummy renderer, which cannot read back
# MultiMesh transforms. Replay the same upload path into a buffer that also
# loses all prior instances on resize. Keep real GPU readback in rendered runs.
class UploadAudit:
    var visible_instance_count:=0
    var transforms:={}
    var tints:={}
    var frames:={}
    var instance_count:=0:
        set(value):
            instance_count=value
            transforms.clear()
            tints.clear()
            frames.clear()
    func set_instance_transform(index,xf):transforms[index]=xf
    func set_instance_color(index,color):tints[index]=color
    func set_instance_custom_data(index,data):frames[index]=data

func check_impacts(history,expected,label):
    var n=expected.size()
    check(history.points.size()==n and history.impacts.visible_instance_count==n,label+" count")
    if history.points.size()!=n:return
    var headless:=DisplayServer.get_name()=="headless"
    var audit:=UploadAudit.new()
    if headless:
        var transforms=[]
        var tints=[]
        var frames=[]
        for i in n:
            var tile=history.stamps[i]
            history.append(audit,transforms,tints,frames,history.points[i],history.colors[i],roundi(tile.r*15.),tile.g*64.)
        check(audit.instance_count==history.impacts.instance_count,label+" capacity")
    for i in n:
        var uploaded=audit.transforms.get(i) if headless else history.impacts.get_instance_transform(i)
        check(history.points[i].origin.distance_to(expected[i])<.0001,label+" source "+str(i))
        check(uploaded is Transform3D and uploaded.origin.distance_to(expected[i])<.0001,label+" "+str(i))
        if headless:
            check(audit.tints.get(i)==history.colors[i] and audit.frames.get(i)==history.stamps[i],label+" tint and frame "+str(i))

func snap(id):
    if folder.is_empty():return
    await get_tree().process_frame
    await RenderingServer.frame_post_draw
    var img=get_viewport().get_texture().get_image()
    print("VIEW ",id," ",img.get_size()," ",img.save_png(folder+"/"+id+".png"))

func side_color(tag):
    if folder.is_empty():return
    await get_tree().process_frame
    await RenderingServer.frame_post_draw
    var img=get_viewport().get_texture().get_image()
    var px=Vector2i(img.get_size()/2)+Vector2i(-36,0)
    var c=img.get_pixelv(px)
    print("PIXEL ",tag," ",c)
    if tag=="blocked":check(c.r>c.g*1.6 and c.r>c.b,"red on side plate")
    if tag=="penetrated":check(c.g>c.r*1.3 and c.g>c.b,"green on side plate")
    if tag=="distant":check(absf(c.g-c.r)<.075 and absf(c.g-c.b)<.075,"gray beyond range")

func _ready():
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--shots="):folder=arg.trim_prefix("--shots=")
    run.call_deferred()

func press(code):
    var e=InputEventKey.new()
    e.keycode=code
    e.pressed=true
    ui.handle(e)

func click(pt):
    var e=InputEventMouseButton.new()
    e.position=pt
    e.pressed=true
    e.button_index=MOUSE_BUTTON_LEFT
    ui.handle(e)

func trace_local(p,d):
    var tr=sim.unit.root.global_transform
    var h=sim.cast(tr*p,(tr.basis*d).normalized())
    sim.preview(h)
    return sim.forecast

func point(yaw,elevation,center=Vector3(0.,.74,0.)):
    site.yaw=yaw
    site.elevation=elevation
    var c=sim.unit.root.to_global(center)
    site.reframe(c,10.5,false)
    ui.cursor=site.cam.unproject_position(c)
    panel.suppress=false
    panel.scan(ui.cursor)
    return ui.cursor

func run():
    get_tree().change_scene_to_file("res://showcase/bay/bay.tscn")
    await get_tree().scene_changed
    await get_tree().process_frame
    site=get_tree().current_scene
    ui=site.inspect_ui
    panel=ui.analysis
    var start_cam=site.cam.global_transform
    var original=site.fit.snapshot()
    var mesh=site.nodes.cab.get_child(0)
    var material=mesh.material_override
    ui.buttons[8].pressed.emit()
    sim=panel.sim
    check(ui.mode==1 and panel.visible,"analysis from exterior")
    check(panel.controls.ammo.item_count==2 and panel.controls.weapon.item_count>=1,"weapons and associated ammo")
    check(sim.surfaces.any(func(r):return r[3]=="GUN") and sim.surfaces.any(func(r):return r[3]=="BELT"),"gun and feed active")
    check(sim.unit.mode==1 and panel.heatmap and panel.controls.map.button_pressed,"default protection map")
    check(sim.plates.all(func(p):return p.get_shader_parameter("protection")),"initial protection enabled on all hit regions")
    panel.controls.map.button_pressed=false
    check(sim.unit.mode==0 and sim.hidden.all(func(ob):return ob.visible),"normal material and full assembly optional")
    check(mesh.material_override==material and not panel.heatmap,"original paint")
    check(ui.buttons.values().all(func(b):return not b.visible),"single panel")
    check(is_equal_approx(sim.power(),39.6),"default AP at 30 m")
    ui.cursor=site.cam.unproject_position(sim.unit.root.to_global(target))
    panel.scan(ui.cursor)
    await snap("standard")
    if folder!="":check(panel.hint.has_area() and not panel.left.intersects(panel.hint),"compact hover")
    check(Rect2(Vector2.ZERO,ui.size).encloses(panel.left),"panel in view")
    click(panel.controls.weapon.position+Vector2(5,5))
    check(sim.shots==0,"control never fires")
    panel.controls.map.button_pressed=true
    check(sim.hidden.all(func(ob):return not ob.visible),"cosmetic-only supports hidden on map")
    check(sim.unit.mode==1 and sim.plates.all(func(p):return p.get_shader_parameter("protection")),"optional map")
    await snap("protection")
    var pt=point(PI,0.)
    check(sim.forecast.zone=="左侧甲" and sim.forecast.result=="未击穿" and absf(sim.forecast.required-40.)<.01,"side AP blocked")
    check(panel.verdict(sim.forecast)==panel.EDGE,"30 m AP near threshold")
    panel.controls.distance.value=300.
    check(sim.power()==36. and sim.forecast.result=="未击穿","300 m side plate")
    check(panel.verdict(sim.forecast)==panel.STOP and panel.STOP.r>panel.STOP.g,"blocked red reticle")
    await side_color("blocked")
    click(pt)
    check(sim.running and sim.shots==1 and sim.current.damage.is_empty(),"shot starts immediately")
    check(sim.last.axis.dot(sim.last.direction)<-.99999,"outward plate normal")
    panel.scrub(.62)
    check(sim.progress_point().is_equal_approx(sim.last.entry) and not panel.trail.head.visible,"stops on surface")
    panel.controls.distance.value=30.
    panel.controls.ammo.item_selected.emit(1)
    check(sim.last.pen==36 and sim.forecast.pen==62 and sim.current.damage.is_empty(),"ammo changes preview only")
    check(sim.plates[0].get_shader_parameter("penetration")==62.,"shader penetration")
    await side_color("penetrated")
    click(pt)
    check(sim.current.damage=={"BAT":2,"HUMAN":1},"second click fires immediately")
    check(sim.last.contacts.map(func(c):return c.id)==["BAT","LINL","HUMAN"],"cell / liner / pilot")
    check(sim.running and sim.seen==0 and sim.display.damage.is_empty(),"replay begins clean")
    check(sim.unit.mode==2 and ui.mode==1 and panel.trail.visible,"automatic temporary interior")
    var entry=sim.last.entry
    sample=sim.last.duplicate(true)
    press(KEY_SPACE)
    check(not sim.running,"pause")
    check(is_equal_approx(sim.unit.mat.BAT.get_shader_parameter("opacity"),.57),"transparent healthy cell")
    panel.scrub(.72)
    var before=site.cam.unproject_position(panel.trail.contact.global_position)
    site.orbit(Vector2(133.,38.))
    site.pan(Vector2(12.,-8.))
    site.zoom(.3)
    await snap("path")
    var after=site.cam.unproject_position(panel.trail.contact.global_position)
    check(before.distance_to(after)>45.,"paused marker moves in screen space")
    check(sim.last.entry==entry and panel.trail.contact.global_position.distance_to(sim.unit.root.to_global(entry))<.0001,"world entry follows rig")
    check(panel.trail.head.global_position.distance_to(sim.unit.root.to_global(sim.progress_point()))<.0001,"head in 3D")
    check(panel.trail.onward[1].visible and panel.trail.onward[1].is_visible_in_tree(),"internal trace visible")
    if folder!="":
        var screen=get_viewport().get_texture().get_image()
        var scale_px=Vector2(screen.get_size())/ui.size
        var glowing=false
        for dx in range(-3,4):
            for dy in range(-3,4):
                var px=screen.get_pixelv(Vector2i(after*scale_px)+Vector2i(dx,dy))
                if px.g>.68 and px.g>px.r*1.3 and px.b>.4:glowing=true
        check(glowing,"rendered contact pixel follows after pan/zoom/rotate")
    panel.controls.details.pressed.emit()
    check(panel.advanced and panel.controls.seek.visible and not panel.controls.weapon.visible,"details in place")
    panel.controls.seek.value=0.
    press(KEY_RIGHT)
    press(KEY_RIGHT)
    check(sim.seen==1 and sim.display.damage=={"BAT":2},"step cell only")
    check(sim.unit.mat.BAT.get_shader_parameter("hot") and sim.unit.mat.BAT.get_meta("grade")==2,"brief flash and persistent grade")
    await snap("cell")
    press(KEY_LEFT)
    check(sim.seen==0 and sim.display.damage.is_empty(),"rewind")
    panel.controls.seek.value=1.
    check(sim.display.damage==sim.current.damage,"slider finish")
    await snap("report")
    press(KEY_B)
    panel._process(2.5)
    check(sim.shots==1 and sim.display.damage=={"BAT":2,"HUMAN":1},"replay does not commit")
    panel._process(1.)
    check(not panel.trail.visible and sim.unit.mode==1,"restore map when completed")
    panel.controls.details.pressed.emit()
    panel.controls.map.button_pressed=false
    check(sim.unit.mode==0 and mesh.material_override==material,"map off")
    pt=point(PI,0.)
    click(pt)
    click(pt)
    check(sim.shots==1 and sim.current.damage=={"BAT":2,"HUMAN":1},"direct repeat resets single")
    var pt2=site.cam.unproject_position(sim.unit.root.to_global(Vector3(.605,.36,-.675)))
    click(pt2)
    check(sim.running and sim.last.entry.distance_to(entry)>.2,"replace shot in flight")
    panel._process(3.)
    panel._process(1.)
    check(sim.unit.mode==0 and not panel.trail.visible,"restore original coating")
    panel.controls.multi.button_pressed=true
    pt=point(PI,0.)
    click(pt)
    panel.scrub(.4)
    click(pt)
    check(sim.shots==2 and sim.current.damage=={"BAT":4,"HUMAN":2} and sim.current.inactive(),"two-shot stop during paused replay")
    press(KEY_X)
    site.orbit(Vector2(102.,41.))
    panel._process(2.)
    await snap("cumulative")
    panel._process(1.)
    check(ui.mode==2 and sim.unit.mode==2,"return to chosen X")
    var history=panel.trail.history
    check(history.points.size()==2 and history.impacts.visible_instance_count==2,"both shots retained after linger")
    check(history.lines.size()==4 and history.strokes.visible_instance_count==4,"retained inbound and interior segments")
    press(KEY_B)
    check(history.impacts.visible_instance_count==1 and panel.trail.live.visible,"animated latest replaces its static copy")
    panel.scrub(.25)
    panel._process(.5)
    check(history.points.size()==2 and sim.shots==2,"seeking never adds a shot")
    panel.controls.clear.pressed.emit()
    check(history.points.is_empty() and history.lines.is_empty() and not history.visible,"clear traces with damage")
    panel.set_ammo(0)
    panel.controls.distance.value=300.
    var impacts=[Vector3(-.76,.56,0),Vector3(-.18,1.04,0),Vector3(.46,.53,0),
        Vector3(.05,.74,0),Vector3(-.65,.98,0),Vector3(.5,.92,0)]
    var expected=[]
    for i in impacts.size():
        if i==3:panel.set_ammo(1)
        var spot=point(PI,0.,impacts[i])
        click(spot)
        expected.append(sim.last.entry)
        check(history.points.size()==i+1 and history.impacts.visible_instance_count==i,"preempted shot "+str(i))
        check(sim.last.zone=="左侧甲","sample plate "+str(i))
        check(history.colors.back()==(panel.STOP if i<3 else panel.THROUGH),"captured impact color "+str(i))
    panel._process(3.)
    panel._process(1.)
    check(history.impacts.visible_instance_count==6 and panel.trail.visible and not panel.trail.live.visible,"all tracks after playback")
    site.yaw=PI-.87
    site.elevation=.22
    site.reframe(Vector3(.15,1.22,0),12.9,false)
    ui.cursor=panel.left.get_center()
    await snap("history-x")
    check_impacts(history,expected,"retained local position")
    press(KEY_Z)
    panel.controls.map.button_pressed=true
    panel.set_ammo(0)
    panel.controls.distance.value=60.
    check(sim.unit.mode==1 and history.impacts.visible_instance_count==6 and history.colors.back()==panel.THROUGH,"map and conditions preserve original outcomes")
    await snap("history-armor")
    if folder!="":
        var frame_img=get_viewport().get_texture().get_image()
        var ratio=Vector2(frame_img.get_size())/ui.size
        for i in [0,4]:
            var p=Vector2i(site.cam.unproject_position(sim.unit.root.to_global(expected[i]))*ratio)
            var rgb=frame_img.get_pixelv(p)
            print("IMPACT ",i," ",rgb)
            check(rgb.r>rgb.g if i==0 else rgb.g>rgb.r,"rendered earlier outcome "+str(i))
    panel.controls.map.button_pressed=false
    await snap("history-paint")
    panel.controls.distance.value=901.
    click(point(PI,0.))
    check(history.points.size()==6 and history.impacts.visible_instance_count==6,"no phantom path beyond range")
    panel.controls.distance.value=30.
    var batch_size=history.get_child_count()
    for i in 96:
        click(pt)
        expected.append(sim.last.entry)
    panel._process(3.)
    panel._process(1.)
    check(history.get_child_count()==batch_size and batch_size==2,"fixed number of draw batches")
    check(history.impacts.visible_instance_count==102 and history.strokes.visible_instance_count==history.lines.size(),"no truncation after expansion")
    check_impacts(history,expected,"buffer growth keeps shot")
    panel.controls.multi.button_pressed=false
    check(not panel.trail.visible and history.impacts.instance_count==0 and sim.current.damage.is_empty(),"disable clears cumulative state")
    panel.set_ammo(1)
    panel.controls.multi.button_pressed=true
    panel.controls.clear.pressed.emit()
    check(sim.current.damage.is_empty() and sim.display.damage.is_empty() and sim.shots==0,"reset")
    click(point(PI,0.))
    var node=panel.trail
    var final_cam=site.cam.global_transform
    press(KEY_ESCAPE)
    check(ui.mode==0 and not panel.visible and not site.hud.hidden_view,"one step exit during shot")
    check(not is_instance_valid(node),"no retained meshes")
    check(mesh.material_override==material and sim.hidden.all(func(ob):return ob.visible),"materials and supports restored")
    check(not start_cam.is_equal_approx(final_cam) and site.cam.global_transform.is_equal_approx(final_cam),"workbench keeps inspection camera on exit")
    check(original==site.fit.snapshot() and sim.unit.armor.damage.is_empty(),"loadout and original armor untouched")
    press(KEY_X)
    sim=panel.sim
    check(ui.mode==2 and panel.visible and panel.controls.map.visible,"X direct start")
    point(PI,0.)
    check(sim.forecast.zone=="左侧甲" and sim.forecast.nominal==40,"X still tests outer shell")
    panel.controls.distance.value=900
    check(sim.power()==20,"end of range")
    panel.controls.distance.value=901
    check(sim.power()==0 and sim.forecast.result=="超出射程" and sim.forecast.contacts.is_empty(),"beyond cutoff")
    panel.controls.map.button_pressed=true
    check(sim.plates[0].get_shader_parameter("penetration")==0.,"no data gray")
    await side_color("distant")
    panel.controls.distance.value=30
    var front=trace_local(Vector3(2,.67,0),Vector3.LEFT)
    check(front.nominal==60. and front.result=="未击穿","reinforced front")
    var upper=trace_local(Vector3(2,.88,0),Vector3.LEFT)
    check(upper.zone=="上斜板" and absf(upper.required-85.)<1.,"slope")
    var deck=trace_local(Vector3(-.75,1.85,0),Vector3.DOWN)
    check(deck.nominal==20 and deck.result=="击穿","deck")
    var glance=trace_local(Vector3(-1.78,1.48,0),Vector3(1,-.2,0).normalized())
    print("GLANCE ",glance.get("zone")," ",glance.get("result")," ",glance.get("angle"))
    check(glance.get("result")=="跳弹" and glance.left==0 and glance.events.is_empty(),"ricochet rule")
    var xf0=sim.unit.root.global_transform
    sim.fire(sim.cast(xf0*Vector3(-1.78,1.48,0),(xf0.basis*Vector3(1,-.2,0)).normalized()))
    panel.scrub(.65)
    check(panel.trail.onward[1].visible and sim.end_point().y>sim.last.entry.y,"short outward ricochet")
    panel.set_mode(true)
    sim.fire(sim.cast(xf0*Vector3(-1.78,1.48,0),(xf0.basis*Vector3(1,-.2,0)).normalized()))
    panel.trail.record(sim,panel.verdict(sim.last))
    sim.finish()
    panel.present()
    check(panel.trail.history.colors==[panel.BLUE] and panel.trail.history.lines.size()==2,"persistent ricochet")
    panel.set_mode(false)
    panel.reset()
    var carrier=sim.surfaces.filter(func(r):return r[3]=="GUN")[0][0]
    var bore=sim.unit.root.to_local(carrier.to_global(Vector3(2.,preload("../combat/mount.gd").TIP.y,0)))
    var gun=trace_local(bore+Vector3.BACK,Vector3.FORWARD)
    print("GUN ",gun.get("zone")," ",gun.get("result"))
    check(gun.get("zone")==sim.current.cfg.modules.GUN.label and sim.forecast.events.size()==1 and sim.forecast.events[0].id=="GUN","right carriage intercept")
    panel.controls.ammo.item_selected.emit(1)
    var empty=trace_local(Vector3(.605,.36,-1.6),Vector3.BACK)
    check(empty.result=="击穿空舱" and empty.contacts.is_empty() and empty.has("segment_end"),"through empty section")
    var gap=trace_local(Vector3(.0415,.64,-1.6),Vector3.BACK)
    check(gap.contacts[0].id=="LINL" and not sim.sample.damage.has("BAT"),"real mesh opening")
    var near_cell=trace_local(Vector3(.034,.64,-1.6),Vector3.BACK)
    check(near_cell.contacts[0].id=="BAT","adjacent cell stops")
    panel.set_mode(true)
    var tr=sim.unit.root.global_transform
    for i in 3:
        sim.fire(sim.cast(tr*Vector3(-2,.6,0),tr.basis.x.normalized()))
        sim.tick(2.)
    check(sim.current.broken("ENG") and sim.current.powered(),"emergency supply")
    sim.tick(1.)
    check(sim.current.reserve==2. and sim.display.reserve==2.,"power timer")
    panel.replay()
    sim.tick(2.)
    check(sim.current.reserve==2. and sim.shots==3,"playback freezes time")
    sim.tick(2.)
    check(sim.current.inactive() and sim.display.inactive(),"battery drains")
    panel.reset()
    panel.set_ammo(0)
    press(KEY_Z)
    point(-2.09,.34)
    site.reframe(Vector3(0.,1.22,0),13.3,false)
    ui.cursor=site.cam.unproject_position(sim.unit.root.to_global(Vector3(-1.25,.68,0)))
    panel.scan(ui.cursor)
    await snap("rear")
    panel.controls.fit.pressed.emit()
    ui.cursor=site.cam.unproject_position(sim.unit.root.to_global(Vector3(-.12,-.64,-.75)))
    panel.scan(ui.cursor)
    await snap("overview")
    press(KEY_X)
    press(KEY_P)
    check(not panel.visible and ui.mode==0,"P returns to assembly")
    check(is_equal_approx(sim.unit.mat.BAT.get_shader_parameter("opacity"),.83),"restore normal X opacity")
    press(KEY_Z)
    sim=panel.sim
    check(panel.visible and ui.mode==1,"Z direct start")
    site.fit.reinforced=false
    site.fit.state.cab.plate=site.fit.Catalog.original.part_id
    site.fit.state.erase("weapon_r")
    site.refresh()
    await get_tree().process_frame
    check(not panel.visible,"rebuild closes a stale analysis")
    ui.select_mode(0)
    press(KEY_P)
    sim=panel.sim
    check(not sim.surfaces.any(func(r):return r[3] in ["GUN","BELT"]),"no ghost gun")
    check(sim.original.equipped==null and sim.weapon.short_name=="B8-B","unarmed target independent attacker")
    var regular=trace_local(Vector3(0,.74,-1.6),Vector3.BACK)
    check(regular.nominal==45 and regular.result=="未击穿","original plates")
    panel.controls.clear.pressed.emit()
    ui.select_mode(0)
    check(not panel.visible and not site.hud.hidden_view,"exit to assembly")
    site.fit.reinforced=original.reinforced
    site.fit.state=original.parts.duplicate(true)
    site.refresh()
    press(KEY_P)
    sim=panel.sim
    panel.set_ammo(1)
    click(point(PI,0.))
    press(KEY_X)
    var shot_state=sim.current.damage.duplicate()
    check(shot_state=={"BAT":2,"HUMAN":1},"snapshot before deployment")
    press(KEY_F5)
    await get_tree().scene_changed
    var world=get_tree().current_scene
    var f=world.cannon.field
    var bot=f.walkers[0].node
    check(world.rig.armor.damage.is_empty() and bot.armor.damage.is_empty(),"F5 clean pilot and bot")
    var xf=bot.frame.global_transform
    var ray=xf.basis.z
    var p=xf*Vector3(0.,.74,-1.6)
    var h=bot.trace(p,p+ray*5.)
    h.id=0
    h.distance=30.
    f.proof=true
    f.strike(h,world.cannon.cfg,ray)
    var real=f.sent
    print("PARITY ",real.zone," ",real.pen," / ",real.required," ",real.path," ",bot.armor.damage)
    check(real.zone==sample.zone and real.result==sample.result and absf(real.required-sample.required)<.01,"same plate and verdict")
    check(real.path==sample.path and bot.armor.damage==shot_state,"same damage chain")
    check(real.contacts.size()==sample.contacts.size(),"same contact count")
    for i in mini(real.contacts.size(),sample.contacts.size()):
        var a=sample.contacts[i]
        var b=real.contacts[i]
        check(a.id==b.id and a.point.distance_to(b.point)<.001,"same contact point "+a.id)
        check(absf(a.before-b.before)<.01 and absf(a.after-b.after)<.01,"same residual "+a.id)
    check(real.segment_end.distance_to(sample.segment_end)<.001,"same path end")
    world.inspect_ui.change_site()
    await get_tree().scene_changed
    await get_tree().process_frame
    site=get_tree().current_scene
    check(original==site.fit.snapshot(),"round trip preserves loadout")
    site.inspect_ui.toggle_analysis()
    check(site.inspect_ui.analysis.sim.current.damage.is_empty(),"new session clean")
    site.inspect_ui.toggle_analysis()
    site.queue_free()
    await get_tree().process_frame
    await get_tree().create_timer(.2).timeout
    print("ANALYSIS checked=",count," failed=",fails)
    get_tree().quit(1 if fails else 0)
