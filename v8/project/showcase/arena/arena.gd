extends "../battle/plotting/station.gd"
## Isolated arena. The plotting table and both sites use the live V8 loadouts.
const Pad=preload("blockout/ground.gd")
const Plan=preload("blockout/layout.gd")
var _blockout:=true
const Ruleset=preload("arena.tres")
const RELAXED=preload("relaxed.tres")
const CALLS=["先锋","侧卫","预备"]
const M1=Trial.M1
const T2=Trial.T2
const PRESS=Trial.PRESS
const ESCORT=Trial.ESCORT
const FLANK={"model":M1,"L":"b8b_fast","R":"b8b_ap","skin":"original","ENG":"diesel_s","BAT":"battery_s"}
const COVER={"model":T2,"L":"b8b_ap","R":"t73_c","skin":"t2_guard","leg_R":M1}
const PUSH={"model":T2,"L":"t73_c","R":"b8b_r02","skin":"t2_lite","RAD":"radiator_s"}
const SUPPORT={"model":M1,"L":"ss11","R":"b8b_r02","skin":"flank","leg_L":T2}
const COLUMN=[PRESS,FLANK,ESCORT,COVER,SUPPORT,PUSH,FLANK]
var formation:Array=[]
var spatial_voices=preload("shot_voices.gd").new()


func is_blockout()->bool:
    return _blockout

func _ready():
    var win=get_window()
    _blockout=win.get_meta("arena_site","steel" if "--steel" in OS.get_cmdline_user_args() else "pad")=="pad"
    win.set_meta("arena_site","pad" if _blockout else "steel")
    if _blockout:
        spawns.assign(Plan.spawns(0))
        objective=Plan.OBJECTIVE
        radius=16.
    super._ready()
    field.add_child(spatial_voices)
    if DisplayServer.get_name()!="headless":preload("profile.gd").muster(panel,formation)
    win.title="THE THING    /    %s竞技场     ·     V8   R6"%("调车场" if _blockout else "轧钢区")
    var order:Dictionary=win.get_meta("arena_plans",{}).get(win.get_meta("arena_site"),{})
    if not order.is_empty():panel.select_unit(order.selected)
    panel.buttons.exercise.tooltip_text="切换至%s，保留本场布阵和配装"%("钢厂" if _blockout else "白盒调车场")
    panel.buttons.bay.text="返回整备"
    panel.buttons.retry.text="再战一局"
    panel.buttons.difficulty.tooltip_text="只调整对方驾驶员的反应。所有机体使用实装防护。"

func configure_draft(plan):
    plan.role=[plan.PILOT,plan.HOLD,plan.HOLD]
    if _blockout:
        plan.band=Rect2(79.,143.,50.,74.)
        plan.positions=[Vector3(118,0,146),Vector3(118,0,214),Vector3(94,0,180)]
        plan.headings=[0.,0.,0.]
    var win=get_window()
    var saved:Dictionary=win.get_meta("arena_plans",{}).get(win.get_meta("arena_site"),{})
    if saved.is_empty():return
    plan.role=saved.role.duplicate()
    plan.positions=saved.positions.duplicate()
    plan.headings=saved.headings.duplicate()

func _store_orders():
    # Never carry scene objects, live damage, points or career orders across sites.
    var win=get_window()
    var drafts:Dictionary=win.get_meta("arena_plans",{})
    var plan=panel.plan
    drafts[win.get_meta("arena_site")]={"role":plan.role.duplicate(),
        "positions":plan.positions.duplicate(),"headings":plan.headings.duplicate(),
        "selected":clampi(panel.selected,0,2)}
    win.set_meta("arena_plans",drafts)

func launch_formation()->bool:
    if not super():return false
    _store_orders()
    return true

func next_exercise(_direction:=1):
    if started or not panel.visible:return
    _store_orders()
    get_window().set_meta("arena_site","steel" if _blockout else "pad")
    get_tree().change_scene_to_file(Trial.ARENA)

func _geometry():
    if _blockout:Pad.install(self)
    else:super()

func _lighting():
    super()
    if _blockout:Pad.light(self)

func _arrival_heading(team:int)->float:
    if not _blockout:return super(team)
    return 0. if team==0 else PI

func _deployment_lane(p:Vector3)->int:
    if not _blockout:return super(p)
    return int(p.z>=objective.z)

func _drop(row,lane:int)->Vector3:
    if not _blockout:return super(row,lane)
    if committing and row.owner=="player":return panel.plan.positions[row.id]
    var origin:Vector3=Plan.spawns(row.team)[lane]
    for dx in [0.,-6.,-12.,6.]:
        for dz in [0.,-6.,6.,-12.,12.]:
            var q:=origin+Vector3(dx if row.team==0 else -dx,0.,dz)
            if solids.any(func(b):return b.grow(1.8).has_point(q)):continue
            if field.walkers.any(func(unit):return _position(unit).distance_to(q)<5.):continue
            return q
    return Vector3.INF

func _overview():
    if not _blockout:
        super()
        return
    cam.set_cull_mask_value(3,true)
    cam.position=objective+Vector3(-167.,144.,109.)
    cam.set_perspective(58.,.22,900.)
    cam.look_at(objective)

func _new_pilot():
    return preload("squad_pilot.gd").new()

func _match_rules(win):
    var rules=Ruleset.duplicate()
    if win.get_meta("easy_battle",true):rules.enemy_pilot=RELAXED
    return rules

func switch_difficulty():
    if started or op.result!="" or not panel.visible:return
    var win=get_window()
    win.set_meta("easy_battle",not win.get_meta("easy_battle",true))
    _prepare_roster(win)

func arena_order(win)->Array:
    var primary=Trial.selection(win)
    var secondary=ESCORT if primary.model==T2 else PRESS
    var saved=win.get_meta("trial_outfits",{}).get(secondary.model,{})
    if Trial.valid(saved):
        secondary=saved
    var order:=[primary,secondary.duplicate(),primary.duplicate()]
    var drums:Dictionary=win.get_meta("arena_drums",{})
    for id in drums:
        for side in drums[id]:
            Trial.set_explosive(order[id],side,drums[id][side])
    return order

func choose_drum(id:int,side:String):
    if id<0 or id>=formation.size() or side not in ["L","R"]:return
    var row=op.roster[id]
    if op.result!="" or row.status!="reserve" or row.outfit[side]!=Trial.POD.part_id:return
    var active:=not Trial.explosive(row.outfit,side)
    Trial.set_explosive(row.outfit,side,active)
    var drums:Dictionary=get_window().get_meta("arena_drums",{})
    if not drums.has(id):drums[id]={}
    drums[id][side]=active
    get_window().set_meta("arena_drums",drums)
    formation[id]=row.outfit.duplicate()
    var build=Trial.resolve(row.outfit)
    row.weapon_name=_label_guns(build)
    if id==0:player_weapon=build.weapon
    panel._sync()

func _label_guns(build)->String:
    if build.weapons.size()==2 and build.weapons.L.is_pod() and build.weapons.R.is_pod():
        var left:String=build.weapons.L.primary.label
        var right:String=build.weapons.R.primary.label
        if left!=right:return "T73 "+left+"/"+right
    return build.weapon_label(true)

func _prepare_roster(win):
    op=Operation.new(true,_match_rules(win))
    if _blockout:op.objective_name="调车场"
    formation=arena_order(win)
    op.dp.ally=0
    op.dp.enemy=0
    var serial={"ally":0,"enemy":0}
    for row in op.roster:
        var kit:Dictionary
        if row.owner=="player":
            kit=formation[row.id].duplicate()
        else:
            var ix:int=serial[row.owner]
            kit=COLUMN[(ix+(1 if row.owner=="ally" else 0))%COLUMN.size()].duplicate()
            serial[row.owner]=ix+1
        row.outfit=kit
        var build=Trial.resolve(kit)
        var sign_id:="T2" if kit.model==T2 else "M1"
        if row.owner=="player":row.name="%s  ·  %s"%[sign_id,CALLS[row.id]]
        if row.id==0:player_weapon=build.weapon
        row.armor_name=build.armor.short_name
        row.weapon_name=_label_guns(build)
        row.reinforced=build.reinforced
        var legs:=Trial.Fit.slots(kit)
        var code:=("T2" if legs[0]==T2 else "M1")+" · "+("T2" if legs[1]==T2 else "M1")
        row.fit_note="腿 %s   %.1f m/s   备电 %ss"%[code,build.leg.mobility.forward,String.num(build.modules.BAT.emergency_seconds,1)]
        row.hits=0
        row.stops=0
        row.cost=270 if kit.model==T2 else 200
        for g in build.weapons.values():row.cost+=25 if g.is_pod() or g.is_missile() else 15
        if row.owner!="player" and row.eta==0.:op.dp[row.owner]+=row.cost

func _loadout(row):
    return Trial.resolve(row.outfit)

func _finish_pilot(t,row):
    # Set the final district lighting first. A reinforcement may copy an
    # already-lit M1 shell while the first rank still uses the yard shader.
    var district=get_node_or_null("RollingMill")
    if district:district.dress(t.node)
    elif _blockout:preload("../mill/south/art.gd").dress_field(t.node)
    for gun in t.gun.guns.values():
        gun.fx.spatial_voices=spatial_voices
        if not district and not _blockout and not gun.cfg.is_missile():gun.mount.alloy.set_shader_parameter("field_steel",true)
    var style={"all":2 if row.team==1 else 3}
    if row.owner=="player":
        style=preload("../livery/wardrobe.gd").read(get_window(),row.outfit.model)
    preload("../livery/paint.gd").deployed(t.gun,style)

func _resolve():
    var rounds=field.incoming.duplicate()
    super._resolve()
    for h in rounds:
        if not h.has("report"):continue
        var source=field.walkers[h.source]
        if field.primary_effect(h):op.roster[source.uid].hits+=1
        if not source.disabled and (not captured or current_id!=source.uid):
            source.gun.impact_result(h.id,h.report)

func _disable(t):
    var source:int=t.fatal.get("source",-1)
    if source>=0:op.roster[field.walkers[source].uid].stops+=1
    super._disable(t)

func command(action:String,id:int=-1,lane:int=0):
    if not panel.visible:return
    if action=="bay" and (not started or op.result!=""):
        if not started:_store_orders()
        get_tree().change_scene_to_file(Trial.BAY)
        return
    if action=="retry" and op.result!="":
        get_tree().change_scene_to_file(Trial.ARENA)
        return
    super.command(action,id,lane)
