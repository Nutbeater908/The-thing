extends RefCounted
## Campaign data survives independently of the visual map. The ledger owns the
## published state, so one commit covers both settlement and the local battle.
const Sector=preload("sector.gd")
const Simulation=preload("simulation.gd")
const Dispatch=preload("dispatch.gd")
const TYPES={"support":"支援","defense":"防御","escort":"护送","intercept":"截击","assault":"夺取","recover":"回收"}
const CONTACT:=1.95
const AREA:=3.
const HOME:=Vector2(15,20.25)
const FORMAT:="mill-front/1"
var sector=Sector.new()
var sim=Simulation.new()
var dispatch=Dispatch.new()
var side:=0:
    set(value):
        side=value
        dispatch.player_side=value
var role:="regular"
var standings:=[0,0]
var contract_end:=0
const TERM:=90
const NAMES:=["南方","北方"]
var chapter=preload("chapter.gd").new()
var pursuing:=false
var player:=HOME
var route:=PackedVector2Array()
var round_id:=""
var warning:=""
var scout_until:=-1
var held_minutes:=0

func _init():
    reset()

func reset():
    if sim.minute>0:contract_end=maxi(0,contract_end-sim.minute)
    if chapter.active():chapter.cancel(self)
    sim.setup(sector)
    dispatch.setup(sim)
    pursuing=false
    player=_rear()
    route.clear()
    round_id="%s-%s"%[OS.get_process_id(),Time.get_ticks_usec()]
    scout_until=-1
    held_minutes=0

func set_side(team:int)->bool:
    if team not in [0,1]:return false
    if chapter.active():chapter.cancel(self)
    if dispatch.active_id>=0:dispatch.cancel()
    side=team
    player=_rear()
    route.clear()
    pursuing=false
    held_minutes=0
    scout_until=-1
    return true

func contract_block()->String:
    if role!="merc":return "正规军服役期间不能换约"
    if contract_end>sim.minute:return "合同还剩 %d 个战区分钟"%(contract_end-sim.minute)
    if dispatch.active_id>=0 or chapter.active():return "请先完成或放下当前任务"
    return ""

func change_employer()->bool:
    if not contract_block().is_empty():return false
    var old:=side
    if not set_side(1-old):return false
    standings[old]=maxi(0,standings[old]-2)
    contract_end=sim.minute+TERM
    sim.log_event("本队与%s签署新约"%NAMES[side])
    return true

func current_job()->Dictionary:
    if chapter.active():
        var job:Dictionary=chapter.target(self)
        if not job.is_empty():return job
    return dispatch.find(dispatch.active_id)

# Start behind the friendly factory. If that sector was lost, find a secure
# allied position close to HQ, or use the rear edge during a total retreat.
func _rear()->Vector2:
    var start:=HOME if side==0 else Vector2(HOME.x,Sector.SIZE-HOME.y)
    if sim.sites[nearest_site(start)].owner==side and enemy_near(start,3.)<0:return start
    return _safe_position(Vector2(15.,27. if side==0 else 3.))

func _safe_position(at:Vector2)->Vector2:
    var back:=Vector2(15.,29.5 if side==0 else .5)
    var distance:=INF
    for s in sim.sites:
        if s.owner!=side or enemy_near(s.pos,2.)>=0:continue
        var d:=at.distance_squared_to(s.pos)
        if d<distance:
            distance=d
            back=s.pos
    return sector.nearest(back)

func encode()->String:
    var data:={"format":FORMAT,"id":round_id,"side":side,"player":player,"route":route,"front":sim.snapshot(),
        "chapter":chapter.snapshot(),"role":role,"contract_end":contract_end,"standings":standings.duplicate(),
        "safe":scout_until,"hold":held_minutes,"dispatch":dispatch.snapshot(),"pursuing":pursuing}
    return Marshalls.variant_to_base64(data,false)

func restore(blob:String)->bool:
    if blob.is_empty():return false
    var state=Marshalls.base64_to_variant(blob,false)
    if not state is Dictionary or state.get("format")!=FORMAT:return false
    if not state.get("player") is Vector2 or not state.get("route") is PackedVector2Array:return false
    if not state.get("id") is String or not state.get("front") is Dictionary:return false
    if not state.get("side",0) is int or state.get("side",0) not in [0,1]:return false
    if not sim.restore(state.front):return false
    side=state.get("side",0)
    if state.has("dispatch"):
        if not state.dispatch is Dictionary or not dispatch.restore(state.dispatch):return false
    else:
        dispatch.setup(sim)
    if state.get("role","regular") not in ["regular","merc"]:return false
    role=state.get("role","regular")
    if not state.get("contract_end",0) is int:return false
    contract_end=state.get("contract_end",0)
    var values=state.get("standings",[0,0])
    if not values is Array or values.size()!=2:return false
    for rep in values:
        if not rep is int or rep<0:return false
    standings=values.duplicate()
    if state.has("chapter"):
        if not state.chapter is Dictionary or not chapter.restore(state.chapter):return false
    else:chapter=preload("chapter.gd").new()
    pursuing=state.get("pursuing",false) and (dispatch.active_id>=0 or chapter.active())
    player=state.player
    route=state.route
    round_id=state.id
    scout_until=state.get("safe",-1)
    held_minutes=state.get("hold",0)
    sim.locked.clear()
    return true

func distance_left()->float:
    var p:=player
    var d:=0.
    for q in route:
        d+=p.distance_to(q)
        p=q
    return d

func march(target:Vector2):
    pursuing=false
    var dest:Vector2=sector.nearest(target)
    route=sector.route(player,dest)
    held_minutes=0
    if not route.is_empty() and player.distance_to(dest)<.12:route.clear()

func nearest_site(point:Vector2,radius:=100.)->int:
    var closest:=-1
    for s in sim.sites:
        var d:=point.distance_to(s.pos)
        if d<=radius:
            closest=s.id
            radius=d
    return closest

func enemy_near(p:Vector2,radius:=CONTACT)->int:
    var closest:=-1
    for u in sim.units:
        if u.team==side or u.hp<=0:continue
        var d:=p.distance_to(u.pos)
        if d<=radius:
            closest=u.id
            radius=d
    return closest

func _walk():
    var remain:=.43*maxf(.45,sector.travel(player))
    while not route.is_empty() and remain>0.:
        var d:=player.distance_to(route[0])
        player=player.move_toward(route[0],remain)
        remain-=d
        if d>0. and remain<0.:break
        route.remove_at(0)

# Pause once on interception. Time can always resume for an observer.
func tick()->String:
    var traveling:=not route.is_empty()
    var active:int=dispatch.active_id
    sim.step()
    dispatch.step()
    var message:String=chapter.sync(self)
    if not message.is_empty():
        if pursuing:route.clear()
        pursuing=false
        return message
    if active>=0 and active!=dispatch.active_id:
        if pursuing:route.clear()
        pursuing=false
        return "任务已结束  /  "+(dispatch.history[-1] if not dispatch.history.is_empty() else "查看记录")
    if pursuing:
        var task:Dictionary=current_job()
        if not task.is_empty():
            if route.is_empty() or route[-1].distance_to(task.pos)>.3:
                route=sector.route(player,task.pos)
            _walk()
            if player.distance_to(task.pos)<=CONTACT:
                route.clear()
                pursuing=false
                return "已进入任务区域  /  按 F6 部署"
            return ""
    if traveling:_walk()
    var enemy:=enemy_near(player)
    if enemy>=0:
        held_minutes=0
        if sim.minute>=scout_until and traveling:
            scout_until=sim.minute+6
            route.clear()
            return "接敌  /  可亲自参战，或继续推进时间"
    elif not traveling:
        var i:=nearest_site(player,.85)
        if i>=0 and sim.sites[i].owner!=side and enemy_near(player,3.)<0:
            held_minutes+=1
            if held_minutes>=6:
                sim.capture(i,side)
                held_minutes=0
                sim.log_event("本队接管 "+sim.sites[i].name)
        else:held_minutes=0
    if traveling and route.is_empty():return "分队抵达目标位置"
    return ""

func _contact_battle()->Dictionary:
    var foe:=enemy_near(player)
    if foe<0:return {}
    var center:=player.lerp(sim.units[foe].pos,.5)
    var at:=nearest_site(center,AREA)
    var near:=nearest_site(center)
    var kind:="遭遇"
    if at>=0:kind="防御" if sim.sites[at].owner==side else "攻坚"
    var data:=_battle_forces(center)
    data.merge({"name":sim.sites[near].name+("外围" if at<0 else ""),"type":kind,
        "x":center.x,"y":center.y,"site":at,"round_id":round_id,"minute":sim.minute})
    return data

func pursue():
    var job:Dictionary=current_job()
    if job.is_empty():return
    held_minutes=0
    pursuing=player.distance_to(job.pos)>CONTACT
    route=sector.route(player,job.pos) if pursuing else PackedVector2Array()

func convoy(id:int)->Dictionary:
    for c in dispatch.convoys:
        if c.id==id:return c
    return {}

func local_forces(at:Vector2,with_reserves:=false)->Dictionary:
    var ids:Array[int]=[]
    var counts:=[0,0]
    var supply:=[0.,0.]
    var delay:=[0,0]
    var closest:=[-1,-1]
    var distances:=[INF,INF]
    for u in sim.units:
        if u.hp<=0:continue
        var d:float=at.distance_to(u.pos)
        if d<distances[u.team]:
            closest[u.team]=u.id
            distances[u.team]=d
        if d>AREA:continue
        ids.append(u.id)
        counts[u.team]+=u.hp
        supply[u.team]+=u.hp*u.supply
    for team in 2:
        if with_reserves and counts[team]==0 and closest[team]>=0:
            var unit:Dictionary=sim.units[closest[team]]
            ids.append(unit.id)
            counts[team]=unit.hp
            supply[team]=unit.hp*unit.supply
            delay[team]=mini(28,roundi(distances[team]*2.))
        delay[team]+=roundi(15.+.31*(100.-supply[team]/maxi(counts[team],1)))
    return {"ids":ids,"blue":counts[0],"red":counts[1],"blue_eta":delay[0],"red_eta":delay[1]}

# The map uses fixed south/north colours. Tactical deployment always assigns
# blue to the player's allies, including when the company fights for the north.
func _battle_forces(at:Vector2,with_reserves:=false)->Dictionary:
    var data:=local_forces(at,with_reserves)
    data.side=side
    if side==1:
        data.merge({"blue":data.red,"red":data.blue,"blue_eta":data.red_eta,"red_eta":data.blue_eta},true)
    return data

func encounter()->Dictionary:
    var job:Dictionary=current_job()
    if job.is_empty() or player.distance_to(job.pos)>CONTACT:return _contact_battle()
    # Only JSON-safe contract fields travel through the after-action report.
    var m:Dictionary={}
    for key in ["id","kind","title","desc","priority","pay","reputation","site","convoy"]:
        m[key]=job[key]
    if job.has("story"):m.story=job.story
    var truck:=convoy(job.convoy)
    m.hp=clampi(roundi(truck.get("hp",100)),1,100)
    m.cargo=int(truck.get("cargo",0))
    var data:=_battle_forces(job.pos,true)
    data.merge({"name":sim.sites[job.site].name,"type":TYPES[job.kind],
        "x":job.pos.x,"y":job.pos.y,"site":job.site,"round_id":round_id,
        "minute":sim.minute,"mission":m})
    return data

func apply_battle(report:Dictionary)->bool:
    var e:Dictionary=report.campaign
    if e.round_id!=round_id or e.minute!=sim.minute or e.get("side",0)!=side:return false
    var m:Dictionary=e.get("mission",{})
    var job_id:int=m.get("id",-1)
    if not m.is_empty():
        var task:Dictionary=current_job()
        if task.is_empty() or task.id!=job_id or task.get("team",side)!=side:return false
        if task.get("story",0)!=m.get("story",0) or task.site!=m.site:return false
        if task.kind!=m.kind or task.pay!=m.pay or task.reputation!=m.reputation:return false
        if player.distance_to(task.pos)>CONTACT:return false
    var p:=Vector2(e.x,e.y)
    var delta:=clampi(ceili(report.elapsed/5.),1,60)
    sim.locked.assign(e.ids)
    for i in delta:
        sim.step()
        dispatch.step(job_id)
    sim.locked.clear()
    var winner:=side if report.result=="胜利" else (1-side if report.result=="失利" else -1)
    var losses:=[report.losses.ally,report.losses.enemy]
    # Mission objectives decide control separately. Only an ordinary encounter
    # changes the nearest town automatically.
    sim.resolve(p,winner if m.is_empty() else -1,losses[side],losses[1-side],e.ids)
    if job_id>=0 and not dispatch.resolve(job_id,winner==side):return false
    if m.has("story"):
        if m.story==3 and winner>=0:sim.capture(m.site,winner)
        chapter.settle(self,report)
    else:chapter.sync(self)
    pursuing=false
    # A withdrawal does not automatically surrender a position still held by allies.
    if winner==1-side or report.result=="撤退":
        player=_safe_position(p)
    route.clear()
    scout_until=sim.minute+5
    held_minutes=0
    sim.log_event("%s · 本队%s  /  经过 %d 分钟"%[e.name,report.result,delta])
    return true
