extends "../mill/mill.gd"

const Catalog=preload("res://parts/catalog.tres")
const Ball=preload("../combat/ballistics.gd")
const Pilot=preload("combatant.gd")
const Operation=preload("operation.gd")
const Shadows=preload("../combat/cockpit_shadows.gd")
const EASY=preload("easy.tres")
const DEPLOYMENT="res://showcase/battle/battle.tscn"

var field=cannon.field
var panel=preload("deployment.gd").new()
var op
var convoy
var squad_inside:=0
var nav
var objective:=Vector3(80,0,80)
var radius:=15.
var spawns:=[Vector3(74,0,139),Vector3(86,0,139)]
var started:=false
var paused:=false
var message:=""
var current_id:=-1
var following:=-1
var player_weapon
var units:Dictionary={}
var supply_check:=0.
var inside:=[0,0]
var hit_label:=""
var ring:=StandardMaterial3D.new()
var sense_at:=0.
var audit:="--audit" in OS.get_cmdline_user_args()

func _ready():
    var win=get_window()
    win.content_scale_size=Vector2i(1440,810)
    DisplayServer.window_set_title("THE THING   /   轧钢区争夺战    ·    V8")
    _prepare_roster(win)
    data=JSON.parse_string(FileAccess.get_file_as_string("res://showcase/mill/layout.json"))
    _geometry()
    _lighting()
    if not op.mission or op.mission.truck_team<0:_mark_zone()
    if op.mission and op.mission.kind=="recover":_mark_case()
    nav=preload("navigation.gd").new(self)
    # Load common meshes once, before the first deployment. No extra pilot collider.
    preload("res://showcase/drive/stage.gd").install(self)
    rig.site=self
    add_child(rig)
    rig.hide()
    add_child(cam)
    cam.current=true
    add_child(hud)
    hud.world=self
    hud.hide()
    cannon.site=self
    cannon.rig=rig
    cannon.cam=cam
    cannon.look=look
    add_child(cannon)
    cannon.add_child(field)
    field.setup(self,false,true)
    cannon.overlay.free()
    cannon.overlay=preload("battle_hud.gd").new()
    cannon.setup_display()
    var layer:=CanvasLayer.new()
    layer.layer=10
    add_child(layer)
    layer.add_child(panel)
    panel.setup(self)
    _overview()
    _menu(false)
    print("BATTLE READY   roster=",op.roster.size(),"   zones=",spawns.size())

func _match_rules(win):
    return EASY if win.get_meta("easy_battle",true) else Operation.DEFAULT

func switch_difficulty():
    if started or op.result!="" or not panel.visible:return
    var win=get_window()
    win.set_meta("easy_battle",op.rules!=EASY)
    # No walkers exist before deployment. Rebuild just the operation, preserving
    # the selected chassis, lane and the company's actual loadouts.
    _prepare_roster(win)

func _prepare_roster(win):
    op=Operation.new(win.get_meta("front_pack",true),_match_rules(win))
    var row=op.roster[0]
    var chosen=_player_build(win,row.reinforced)
    player_weapon=chosen.weapon
    if player_weapon:
        row.weapon_name=chosen.weapon_label(true)
        row.cost+=Catalog.weapon_dp(chosen.weapons.L.part_id if chosen.weapons.has("L") else "",chosen.weapons.R.part_id if chosen.weapons.has("R") else "")
    else:
        row.status="unavailable"
        row.weapon_name="未装"
        message="先锋未装备武器"

func _player_build(win,pack:bool):
    if win.has_meta("bay_state"):return Catalog.resolve(win.get_meta("bay_state"),pack)
    if "--r04" in OS.get_cmdline_user_args() or "--ss11" in OS.get_cmdline_user_args():return Catalog.drill_pair(pack)
    return Catalog.machine(Catalog.player_default,pack)

func _loadout(row):
    if row.owner=="player" and row.id==0:return _player_build(get_window(),row.reinforced)
    var weapon=Catalog.player_default if row.owner=="player" else Catalog.guard_default
    var loadout=Catalog.machine(weapon,row.reinforced)
    if row.owner=="enemy" and op.rules.enemy_armor:
        loadout.armor=op.rules.enemy_armor
        loadout.reinforced=false
    return loadout

func _mark_zone():
    var st:=SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    for i in 96:
        var a:=Vector3.RIGHT.rotated(Vector3.UP,TAU*i/96.)
        var b:=Vector3.RIGHT.rotated(Vector3.UP,TAU*(i+.79)/96.)
        var inner:=radius-(.9 if i%4==0 else .25)
        for p in [a*inner,a*radius,b*radius,b*radius,b*inner,a*inner]:
            st.add_vertex(objective+p+Vector3.UP*.036)
    var strip:=MeshInstance3D.new()
    strip.mesh=st.commit()
    ring.cull_mode=BaseMaterial3D.CULL_DISABLED
    ring.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    ring.albedo_color=Color("ffbe5f")
    strip.material_override=ring
    strip.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(strip)

# A sealed drawer on the south face of the existing conveyor. Its solid
# already blocks projectiles and walkers, so the two aisles remain open.
func _mark_case():
    var parts:=[
        [Vector3.ZERO,Vector3(3.55,1.32,.19),"262c2c"],
        [Vector3(0,0,.12),Vector3(3.36,1.15,.11),"b87832"],
        [Vector3(0,0,.18),Vector3(2.92,.85,.06),"404c4e"],
        [Vector3(0,0,.22),Vector3(1.06,.4,.06),"e8d9ad"],
        [Vector3(0,0,.26),Vector3(.72,.13,.04),"362f2a"]]
    for x in [-1.28,1.28]:
        parts.append([Vector3(x,0,.22),Vector3(.24,1.26,.1),"262c2c"])
        parts.append([Vector3(x,.22,.29),Vector3(.35,.28,.08),"91958e"])
        parts.append([Vector3(x,.22,.34),Vector3(.20,.10,.04),"3d4142"])
    var mesh:=SurfaceTool.new()
    var cube:=BoxMesh.new().get_mesh_arrays()
    mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
    for part in parts:
        mesh.set_color(Color(part[2]))
        for i in cube[Mesh.ARRAY_INDEX]:
            mesh.set_normal(cube[Mesh.ARRAY_NORMAL][i])
            mesh.add_vertex(part[0]+part[1]*cube[Mesh.ARRAY_VERTEX][i])
    var drawer:=MeshInstance3D.new()
    drawer.name="SealedCase"
    drawer.position=op.mission.CASE_AT
    drawer.mesh=mesh.commit()
    drawer.material_override=clay
    add_child(drawer)

func _position(t)->Vector3:
    return t.wreck.hull.global_position if t.wreck else t.node.position

func contacts()->Array:
    var dots:=[]
    for t in field.walkers:
        if t.team==1 and not t.seen and op.result=="":continue
        dots.append({"id":t.uid,"team":t.team,"position":_position(t),"heading":t.node.heading,"disabled":t.disabled})
    return dots

func _drop(row,lane:int)->Vector3:
    var p:Vector3=spawns[lane]
    if row.team==1:p.z=25.
    if op.mission:p=op.mission.drop(row.id,p)
    for dz in [0.,-5.,5.,-10.,10.]:
        for side in [0.,-4.8,4.8]:
            var q:=p+Vector3(side,0,dz)
            var blocked:=false
            for b in solids:
                if q.x>b.position.x-.4 and q.x<b.end.x+.4 and q.z>b.position.z-.4 and q.z<b.end.z+.4:
                    blocked=true
                    break
            if blocked:continue
            for t in field.walkers:
                if _position(t).distance_to(q)<4.2:
                    blocked=true
                    break
            if not blocked:return q
    return Vector3.INF

func _new_pilot():
    return Pilot.new()

func _arrival_heading(team:int)->float:
    return -PI*.5 if team==0 else PI*.5

func _deploy(id:int,lane:int)->bool:
    if lane not in [0,1] or not op.can_deploy(id):return false
    var row=op.roster[id]
    var p:=_drop(row,lane)
    if not p.is_finite() or not op.deploy(id,lane):return false
    var i:int=field.walkers.size()
    var angle:=_arrival_heading(row.team)
    var forward:=Vector3(cos(angle),0.,sin(angle))
    field.patrol([p,p+forward*6.],4.,false,0.,row.get("outfit",{}))
    var t=field.walkers[i]
    var g=_new_pilot()
    t.merge({"team":row.team,"uid":id,"disabled":false,"gun":g,"shadows":null,"visuals":[],"fatal":{}})
    units[id]=t
    field.guards.append(g)
    field.add_child(g)
    g.setup(field,t.node,i,_loadout(row))
    if row.owner=="enemy" and op.rules.enemy_pilot:g.rules=op.rules.enemy_pilot
    for mat in t.node.inks:mat.set_shader_parameter("patrol",row.team==1)
    t.node.armor=field.Armor.new(g.build)
    for gun in g.guns.values():field.add_weapon(gun.mount,t.node.surfaces)
    g.restart()
    g.pods.reload_all(g)
    g.face=angle
    t.node.reset(p,g.face)
    t.node.refresh_bounds()
    t.center=t.node.frame.global_position
    g.clock=op.elapsed
    g.resume_ai()
    if op.mission:op.mission.prepare(id,t)
    _finish_pilot(t,row)
    if row.owner=="player":_prepare_cockpit(t)
    return true

func _finish_pilot(t,row):
    if row.owner=="player":preload("../livery/wardrobe.gd").apply_pilot(t.gun)

func _prepare_cockpit(t):
    if t.shadows:return
    var g=t.gun
    t.visuals=t.node.find_children("*","GeometryInstance3D",true,false)
    t.shadows=Shadows.new()
    t.shadows.setup(t.node)

func _reinforce():
    for attempt in op.roster.size():
        var id:int=op.next_ai()
        if id<0:break
        var lane:int=op.roster[id].lane
        if not _deploy(id,lane):_deploy(id,1-lane)
    supply_check=op.elapsed+.55

# A seat transfer never reconstructs a walker, its shot timer or internal state.
func _handover():
    cannon.release_triggers()
    cannon.overlay.clear_hit()
    cannon.scope_power=0
    cannon.prism_settle=0.
    # A second pilot must not inherit the previous HUD hit marker or label.
    field.feedback=0.
    field.last_dead=false
    hit_label=""
    if current_id<0 or not captured:return
    var t=units[current_id]
    for mesh in t.visuals:mesh.layers=1
    for mesh in t.shadows.parts:mesh.hide()
    t.shadows.previous_mask=-1
    for gun in t.gun.guns.values():
        gun.fx.remote=true
        if not gun.cfg.is_missile():gun.mount.alloy.set_shader_parameter("upper_prism",false)
    cannon.prism_active=false
    t.gun.resume_ai()

func _drive(id:int):
    var t=units[id]
    _handover()
    if current_id>=0 and current_id!=id:field.guidance.release(units[current_id].node)
    var resume_aim:bool=paused and current_id==id and not look.returning
    current_id=id
    following=-1
    rig=t.node
    field.guidance.take_control(rig)
    rig.feedback.stage.impacts.reset()
    rig.previous_pose.clear()
    rig.sample_dt=0.
    for mesh in t.visuals:mesh.layers=4
    var g=t.gun
    for gun in g.guns.values():gun.fx.remote=false
    cannon.guns=g.guns
    cannon.pods=g.pods
    cannon.paired=g.paired
    cannon.side=g.side
    cannon.mount=g.mount
    cannon.rig=rig
    cannon.cfg=g.cfg
    cannon.build=g.build
    cannon.aim={}
    cannon.impact={}
    cannon.release_triggers()
    look.reset()
    if not resume_aim:
        gaze=rig.cabin_heading()
        pitch=-.045
    remain=0.
    paused=false
    message=""
    panel.hide()
    cannon.overlay.visible=not hidden
    _capture(true)
    field.pause_wrecks(false)
    _frame()
    _manual(g,0.)

func _menu(stop:bool):
    if not panel.visible:
        _handover()
        message=""
    if op.result!="":current_id=-1
    paused=stop and started and op.result==""
    _capture(false)
    field.pause_wrecks(paused or op.result!="")
    cannon.overlay.hide()
    cannon.optics.hide()
    panel.open_screen()

func _overview():
    cam.set_cull_mask_value(3,true)
    cam.position=Vector3(129.,74.,157.)
    cam.set_perspective(56.,.22,420.)
    cam.look_at(objective)

func _spectate(cycle:=false):
    var team:=[]
    for t in field.walkers:
        if t.team==0 and not t.disabled:team.append(t.uid)
    if team.is_empty():
        following=-1
        _overview()
        return
    if following not in team:following=team[0]
    elif cycle:following=team[(team.find(following)+1)%team.size()]
    rig=units[following].node
    view=0
    field.zoom=false
    gaze=rig.cabin_heading()
    pitch=-.17
    _frame()

func command(action:String,id:int=-1,lane:int=0):
    if not panel.visible:return
    if action=="bay" and (not started or op.result!=""):
        get_tree().change_scene_to_file("res://showcase/bay/bay.tscn")
        return
    if op.result!="":
        if action=="retry":get_tree().change_scene_to_file(DEPLOYMENT)
        return
    match action:
        "drive","ai","take","resume":
            if action=="resume":id=current_id
            if id<0 or id>=op.roster.size() or op.roster[id].owner!="player":return
            if action in ["drive","ai"]:
                if not _deploy(id,lane):
                    message="无法出击，请检查部署点数或更换出发区"
                    return
                if not started:
                    started=true
                    if op.mission and op.mission.truck_team>=0:
                        convoy=load("res://showcase/battle/convoy.gd").new()
                        add_child(convoy)
                        convoy.setup(self,op.mission.truck_team,get_window().get_meta("easy_battle",true),op.mission.initial_hp)
                    _reinforce()
                if action=="ai":
                    message=op.roster[id].name+"  ·  已交由分队驾驶员"
                    return
            elif op.roster[id].status!="active":return
            _drive(id)
        "watch":
            if not started:return
            current_id=-1
            paused=false
            panel.hide()
            cannon.overlay.show()
            field.pause_wrecks(false)
            _spectate()
        "retreat":
            if not started:return
            op.withdraw()
            _end()

func _manual(g,dt:float):
    g.clock=op.elapsed
    cannon.sync_visuals(units[current_id].shadows)
    cannon.track(dt,false,g,g.idx)
    cannon.manual_fire(dt,g.idx)
    cannon.last=g.last
    cannon.clock=g.clock
    cannon.cone=g.cone
    cannon.shots=g.shots
    if g.paired:cannon.shots+=g.guns.L.shots
    cannon.optics.visible=not cannon.scope_power and cannon.classic and not cannon.physical and view==1 and not hidden

func _resolve():
    # All shots for a step already exist. Losing a pilot cannot cancel a round in flight.
    for h in field.incoming:
        if h.has("convoy"):
            if convoy:convoy.impact(h)
            continue
        if h.has("debris"):
            field.walkers[h.debris].wreck.push(h,h.dir)
            continue
        if h.id<0:continue
        var t=field.walkers[h.id]
        var shooter=field.walkers[h.source]
        if t.team==shooter.team or t.disabled:continue
        var bot=t.node
        var source=h.get("weapon_cfg",shooter.gun.cfg)
        var already_lost:bool=bot.armor.inactive()
        var main_online:bool=bot.armor.main_power()
        var report=field.resolve_hit(bot,bot.surfaces,h,h.dir,h.get("proof",false),source)
        if report.is_empty():continue
        h.report=report
        field.guidance.sync_stores(t.gun)
        if not already_lost:
            if bot.armor.inactive() and t.fatal.is_empty():t.fatal=h
            if main_online and not bot.armor.main_power():t.power_source=h.source
            for damage in report.events:
                if damage.after<=damage.before or not bot.armor.broken(damage.id):continue
                if damage.id in ["L","R","GUN","GUN_L","BELT","BELT_L","MAG","FEED","TRANSFER"] or bot.armor.store_parts.has(damage.id):
                    t.component_source=h.source
                elif not bot.armor.stores.is_empty() and str(damage.id).begins_with("OPT") and bot.armor.broken("OPT"):
                    t.component_source=h.source
        field.rate_effect(h,bot)
        if captured and t.uid==current_id:
            bot.feedback.stage.impacts.accept(bot,report,h,source.metal_hit)
    if captured:
        for h in field.incoming:
            if not h.has("report") or not field.primary_effect(h) or field.walkers[h.source].uid!=current_id:continue
            var t=field.walkers[h.id]
            field.last_pos=h.point
            field.last_dead=t.node.armor.inactive()
            field.feedback=.54
            hit_label=h.report.result
            var call_sign:=str(op.roster[t.uid].name).get_slice(" ",1)
            cannon.overlay.show_hit(t.node,h,h.report,int(call_sign) if call_sign.is_valid_int() else t.uid+1)
    field.incoming.clear()
    inside=[0,0]
    squad_inside=0
    for t in field.walkers:
        if t.disabled:continue
        if t.node.armor.inactive():
            # Emergency power and a chambered round can outlive the damaging
            # hit. Keep its attribution, without replaying the impact impulse.
            if t.fatal.is_empty():
                var delayed:int=t.get("component_source",-1) if t.node.armor.powered() else t.get("power_source",-1)
                if delayed>=0:t.fatal={"piece":"Frame","point":t.center,"dir":Vector3.ZERO,"source":delayed,"delayed":true}
            _disable(t)
            continue
        var d:Vector3=t.node.position-objective
        if d.x*d.x+d.z*d.z<=radius*radius:
            inside[t.team]+=1
            if op.roster[t.uid].owner=="player":squad_inside+=1

func _disable(t):
    if not op.disable(t.uid):return
    if current_id==t.uid:
        _handover()
        current_id=-1
        _menu(false)
        message=op.roster[t.uid].name+"  ·  "+t.node.armor.reason()+"，可换机或观战"
    t.disabled=true
    var fatal:Dictionary=t.fatal
    if fatal.is_empty():fatal={"piece":"Frame","point":t.center,"dir":Vector3.ZERO}
    t.wreck=field.Wreck.new()
    field.add_child(t.wreck)
    t.wreck.setup(t.node,field.hull_shapes,fatal,fatal.dir)
    t.gun.fall(t.wreck)
    t.node.hide()

func _end():
    field.guidance.clear()
    message=""
    _menu(false)
    print("BATTLE END   ",op.result,"   ",op.reason,"   ",op.elapsed,"s   ",op.score)

func _sightings():
    # Relay a contact only while a surviving friendly has line of sight.
    for t in field.walkers:
        if t.team!=1 or t.disabled:continue
        t.seen=false
        for a in field.walkers:
            if a.team==1 or a.disabled:continue
            var p:Vector3=a.node.eyes
            var d:Vector3=t.center-p
            if not field.scenery(p,d.normalized(),d.length()).hit:
                t.seen=true
                break
    sense_at=op.elapsed+.16

func step_battle(dt:float):
    if not started or paused or op.result!="":return
    if op.elapsed>=supply_check:_reinforce()
    if convoy:convoy.tick(dt)
    field.feedback=maxf(field.feedback-dt,0.)
    for t in field.walkers:
        for gun in t.gun.guns.values():gun.fx.tick(dt)
        if t.disabled:
            t.wreck.refresh()
            continue
        var bot=t.node
        bot.armor.tick(dt)
        if captured and current_id==t.uid:
            advance(dt,look.axes())
            bot.refresh_bounds()
        else:bot.move_patrol(dt)
        t.center=bot.frame.global_position
    if captured:_frame()
    elif not panel.visible:_spectate()
    for t in field.walkers:
        if t.disabled:continue
        if captured and t.uid==current_id:_manual(t.gun,dt)
        else:t.gun.think(op.elapsed,dt)
    field.guidance.tick(field,dt)
    # Each carrier retains its own reload clock. Rounds already airborne
    # keep their source station and resolve even when its pilot changes.
    for g in field.guards:
        if not g.pods.flights.is_empty():g.pods.tick(field,dt)
    _resolve()
    op.tick(dt,inside[0],inside[1],squad_inside,convoy)
    if op.elapsed>=sense_at:_sightings()
    ring.albedo_color=Color("ffbe5f") if op.contested or op.holder<0 else (Color("70d5ed") if op.holder==0 else Color("fa775c"))
    field.contact_shadows()
    cannon.overlay.visible=not hidden and not panel.visible
    cannon.overlay.queue_redraw()
    if op.result!="":_end()

func _process(dt:float):
    step_battle(minf(dt,.2))

func _notification(what):
    if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and not audit and started and op.result=="":
        _menu(true)

func _input(e:InputEvent):
    if not is_node_ready() or op.result!="":return
    if captured and cannon.sight_input(e):return
    if e is InputEventKey and e.pressed and not e.echo:
        if e.keycode in [KEY_M,KEY_ESCAPE]:
            if not started:return
            if not panel.visible:_menu(e.keycode==KEY_ESCAPE)
            elif e.keycode==KEY_ESCAPE and not paused:_menu(true)
            else:command("resume" if current_id>=0 else "watch")
            get_viewport().set_input_as_handled()
            return
        if panel.visible:return
        if e.keycode==KEY_H:hidden=not hidden
        if not captured:
            if e.keycode==KEY_TAB:_spectate(true)
            return
        match e.keycode:
            KEY_TAB:cannon.switch_view(1 if view==0 else 0)
            KEY_V:far_view=not far_view
            KEY_F1:field.zoom=not field.zoom
            KEY_F8:cannon.toggle_instruments()
            KEY_HOME:
                look.reset()
                gaze=rig.cabin_heading()
                pitch=-.045
    if not captured:return
    if e is InputEventKey and e.keycode==KEY_C and not e.echo:
        if e.pressed:look.hold(self)
        else:look.release(self)
    elif e is InputEventMouseMotion:look.mouse(self,cannon.sight_motion(e.screen_relative))
    elif e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:cannon.trigger(e.pressed,e.button_index)
