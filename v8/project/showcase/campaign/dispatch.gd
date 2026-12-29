extends RefCounted
## One strategic minute per step, after the simulation. Payment is handled only
## by the career ledger. Convoys are shared targets, never two independent rolls.
const NAMES:=["南方","北方"]
const TITLES:={"support":"紧急支援","defense":"据点防御","escort":"护送","intercept":"截击"}
const RATES:={"support":450,"defense":520,"escort":500,"intercept":580}
const HISTORY:=16
const CAPACITY:=40
const TRAVEL:=.18

var sim
var jobs:Array[Dictionary]=[]
var convoys:Array[Dictionary]=[]
var history:Array[String]=[]
var active_id:=-1
var player_side:=0
var _serial:=0
var _next:Dictionary={}
var _stores:Dictionary={}

func setup(model):
    sim=model
    jobs.clear()
    convoys.clear()
    history.clear()
    _serial=0
    _next.clear()
    _stores.clear()
    active_id=-1
    _scan()

func find(id:int)->Dictionary:
    for j in jobs:
        if j.id==id:return j
    return {}

func _truck(id:int)->Dictionary:
    for c in convoys:
        if c.id==id:return c
    return {}

func _nearest(p:Vector2,team:=-1)->int:
    var index:=-1
    var best:=INF
    for s in sim.sites:
        if team>=0 and s.owner!=team:continue
        var d:float=p.distance_squared_to(s.pos)
        if d<best:
            index=s.id
            best=d
    return index

func _ready(u:Dictionary)->bool:
    return u.hp>0 and u.id not in sim.locked

func _count(p:Vector2,team:int,radius:float)->int:
    var n:=0
    for u in sim.units:
        if u.team==team and _ready(u) and u.pos.distance_squared_to(p)<=radius*radius:n+=u.hp
    return n

func _record(text:String,announce:=true):
    history.append("%02d:%02d  %s"%[floori(sim.minute/60.),int(sim.minute)%60,text])
    if history.size()>HISTORY:history.pop_front()
    if announce:sim.log_event(text)

func _new(kind:String,team:int,s:Dictionary,desc:String,urgent:bool,minutes:int,unit:=-1,truck:=-1)->int:
    _serial+=1
    var p:Vector2=s.pos
    if unit>=0:p=sim.units[unit].pos
    if truck>=0:p=_truck(truck).pos
    jobs.append({"id":_serial,"team":team,"site":s.id,"kind":kind,"title":TITLES[kind]+" · "+s.name,
        "pos":p,"expires":sim.minute+minutes,"pay":RATES[kind]+(120 if urgent else 0),
        "reputation":3 if urgent else 2,"convoy":truck,"unit":unit,"desc":desc,
        "priority":"A" if urgent else "B","issued":sim.minute,"response":-1})
    return _serial

func _post(kind:String,team:int,reference:int,urgent:bool)->int:
    if kind=="support":
        var u:Dictionary=sim.units[reference]
        var s:Dictionary=sim.sites[_nearest(u.pos)]
        var desc:="%s 在%s附近请求支援。\n赶到交火区，保全友军并击退敌军。"%[u.name,s.name]
        return _new(kind,team,s,desc,urgent,48,reference)
    var site:Dictionary=sim.sites[reference]
    var desc:="%s守备队请求增援。\n守住阵地，阻止敌方夺取据点。"%site.name
    return _new(kind,team,site,desc,urgent,55)

# Trace the supply chain from a depot, railhead or headquarters to the front.
# Only the selected road segments and their bends are traversed by the trucks.
func _road_to(dest:Dictionary,team:int)->Dictionary:
    var costs:={dest.id:0.}
    var hops:={}
    var visited:={}
    var source:=-1
    while true:
        var node:=-1
        for id in costs:
            if not visited.has(id) and (node<0 or costs[id]<costs[node]):node=id
        if node<0:break
        visited[node]=true
        var s:Dictionary=sim.sites[node]
        if node!=dest.id and s.owner==team and s.linked and s.kind in ["hq","depot","rail"]:
            source=node
            break
        for i in sim.sector.links.size():
            var link:Vector2i=sim.sector.links[i]
            if node!=link.x and node!=link.y:continue
            var other:=link.y if link.x==node else link.x
            var next:Dictionary=sim.sites[other]
            var charge:float=costs[node]+s.pos.distance_to(next.pos)+(40. if next.owner!=team else 0.)
            if charge<costs.get(other,INF):
                hops[other]=[i,node]
                costs[other]=charge
    var path:=PackedVector2Array()
    if source<0:
        # If HQ itself is besieged, approach from the rear map edge.
        var start:=Vector2(15.,29.5 if team==0 else .5)
        path.append(start)
        path.append_array(sim.sector.route(start,dest.pos))
        return {"name":"后方基地","path":path}
    var index:=source
    path.append(sim.sites[index].pos)
    while index!=dest.id:
        var leg:Array=hops[index]
        path.append(sim.sector.roads[leg[0]][1])
        index=leg[1]
        path.append(sim.sites[index].pos)
    return {"name":sim.sites[source].name,"path":path}

func _remaining(c:Dictionary)->float:
    var length:=0.
    var p:Vector2=c.pos
    for k in range(c.leg,c.path.size()):
        length+=p.distance_to(c.path[k])
        p=c.path[k]
    return length

func _send(team:int,dest:Dictionary,urgent:bool)->int:
    var trip:=_road_to(dest,team)
    _serial+=1
    var truck:={"id":_serial,"team":team,"site":dest.id,"path":trip.path,"pos":trip.path[0],"leg":1,
        "hp":100,"cargo":CAPACITY,"speed":TRAVEL}
    convoys.append(truck)
    truck.speed=minf(TRAVEL,_remaining(truck)/48.)
    var expires:=ceili(_remaining(truck)/truck.speed)+8
    var escort:="%s发出 %d 单位补给。\n护送车队抵达%s。"%[trip.name,CAPACITY,dest.name]
    var intercept:="敌方运输队正驶向%s。\n在抵达前截断补给。"%dest.name
    var offer:=_new("escort",team,dest,escort,urgent,expires,-1,truck.id)
    _new("intercept",1-team,dest,intercept,urgent,expires,-1,truck.id)
    return offer

func _existing(team:int,kind:String,site_id:=-1)->int:
    for j in jobs:
        if j.team==team and j.kind==kind and (site_id<0 or site_id==j.site):return j.id
    return -1

func _eligible(team:int,kind:String)->bool:
    return sim.minute>=_next.get(str(team)+kind,0) and _existing(team,kind)<0

func _scan():
    for side in 2:
        if _eligible(side,"support"):
            var target:=-1
            var best:=0.
            for u in sim.units:
                if u.team!=side or not _ready(u) or u.withdraw:continue
                var enemy:=_count(u.pos,1-side,5.)
                if enemy==0:continue
                var own:=_count(u.pos,side,3.)
                var risk:float=enemy-own*.3+10-u.hp+(15 if u.foe>=0 else 0)
                if risk>best:
                    best=risk
                    target=u.id
            if target>=0:_post("support",side,target,best>=12.)
        var demand:=-1
        var danger:=-1
        var need:=0.
        var risk:=0.
        for s in sim.sites:
            if s.owner!=side:continue
            var threat:=_count(s.pos,1-side,4.8)
            var front:float=threat+_count(s.pos,1-side,1.5)+s.progress*40.+(5. if threat>0 and s.kind in ["bridge","fort"] else 0.)
            if front>risk:
                risk=front
                danger=s.id
            var score:=front*.45+(14. if not s.linked else 0.)
            for u in sim.units:
                if u.team==side and _ready(u) and u.pos.distance_squared_to(s.pos)<=12.25:
                    score+=maxf(0.,70.-u.supply)*.25
            if score>need:
                need=score
                demand=s.id
        if danger>=0 and _eligible(side,"defense"):_post("defense",side,danger,risk>=20.)
        if demand>=0 and _eligible(side,"escort"):_send(side,sim.sites[demand],need>=20.)

func _respond(j:Dictionary):
    # Reassign one available local reserve, respecting both F9 orders and combat locks.
    var candidate:=-1
    var best:=INF
    var point:Vector2=j.pos
    if j.convoy>=0:
        var c:=_truck(j.convoy)
        point=c.path[mini(c.leg+1,c.path.size()-1)]
    for u in sim.units:
        if u.team!=j.team or not _ready(u) or u.issued or u.withdraw or u.foe>=0 or u.hp<5:continue
        var d:float=u.pos.distance_to(point)+(0. if u.number>=9 else 4.)
        if d<best:
            candidate=u.id
            best=d
    if candidate>=0 and sim.order(candidate,point):j.response=candidate

func _supply(at:Vector2,team:int,amount:int):
    for u in sim.units:
        if u.team==team and _ready(u) and at.distance_squared_to(u.pos)<=12.25:
            u.supply=clampf(u.supply+amount,0.,100.)

# A delivery transfers one finite load. Unused stock remains at the destination
# until another unit passes through or the depot changes hands.
func _distribute(id:int):
    var s:Dictionary=sim.sites[id]
    var box:Dictionary=_stores[id]
    if s.owner!=box.team:
        _stores.erase(id)
        return
    for u in sim.units:
        if u.team!=box.team or not _ready(u) or u.pos.distance_squared_to(s.pos)>12.25:continue
        var transfer:=minf(100.-u.supply,box.stock)
        u.supply+=transfer
        box.stock-=transfer
        if box.stock<=.0001:
            _stores.erase(id)
            return

func _close(j:Dictionary):
    if active_id==j.id:active_id=-1
    _next[str(j.team)+j.kind]=sim.minute+12
    jobs.erase(j)

func _finish(j:Dictionary,success:bool,reason:String):
    var player:bool=j.id==active_id
    var tag:String="本队" if player else NAMES[j.team]
    if j.convoy>=0:
        var c:=_truck(j.convoy)
        var arrived:=success if j.kind=="escort" else not success
        var s:Dictionary=sim.sites[c.site]
        if arrived:
            if not _stores.has(s.id) or _stores[s.id].team!=c.team:
                _stores[s.id]={"team":c.team,"stock":0.}
            _stores[s.id].stock+=c.cargo
            _distribute(s.id)
        else:_supply(s.pos,c.team,-int(c.cargo*.5))
        var info:="补给送达" if arrived else "运输中断"
        _record("%s · %s%s"%[s.name,NAMES[c.team],info])
        for pair in jobs.duplicate():
            if pair.convoy!=c.id:continue
            if pair.id==active_id:
                _record("本队%s · %s"%[TITLES[pair.kind],reason],false)
            _close(pair)
        convoys.erase(c)
    else:
        _record("%s%s · %s"%[tag,j.title,reason],player)
        _close(j)

func _transport(c:Dictionary):
    var budget:float=c.speed
    while c.leg<c.path.size() and budget>0.:
        var next:Vector2=c.path[c.leg]
        var d:float=c.pos.distance_to(next)
        c.pos=c.pos.move_toward(next,budget)
        budget-=d
        if c.pos==next:c.leg+=1
    var threat:=_count(c.pos,1-c.team,1.65)
    var guards:=_count(c.pos,c.team,1.8)
    if threat>0:c.hp=maxi(0,c.hp-maxi(1,ceili(.48*threat-.28*guards)))
    var escort:Dictionary={}
    for j in jobs:
        if j.convoy==c.id:
            j.pos=c.pos
            if j.kind=="escort":escort=j
    var site:Dictionary=sim.sites[c.site]
    if c.hp<=0:_finish(escort,false,"车队损毁")
    elif site.owner!=c.team:_finish(escort,false,"目的地失守")
    elif c.leg>=c.path.size():_finish(escort,true,"车队抵达")
    elif sim.minute>=escort.expires:_finish(escort,false,"车队超时")

func step(locked_id:=-1):
    for id in _stores.keys():_distribute(id)
    var locked:=find(locked_id)
    var held:int=locked.get("convoy",-1)
    for c in convoys.duplicate():
        if c.id!=held:_transport(c)
    for j in jobs.duplicate():
        if j.id==locked_id or (held>=0 and j.convoy==held):
            j.expires+=1
            continue
        if j.kind=="support":
            var u:Dictionary=sim.units[j.unit]
            j.pos=u.pos
            if u.hp<=0:
                _finish(j,false,"友军失能")
                continue
            if sim.minute>=j.issued+12 and _count(j.pos,1-j.team,5.)==0:
                _finish(j,true,"脱离危险")
                continue
        if j.kind=="defense" and sim.sites[j.site].owner!=j.team:
            _finish(j,false,"据点失守")
            continue
        if sim.minute>=j.expires:
            _finish(j,j.kind=="defense","防线守住" if j.kind=="defense" else "支援过期")
            continue
        if sim.minute>=j.issued+8 and j.response<0 and sim.minute%4==0:_respond(j)
    if sim.minute%5==0:_scan()

func accept(id:int)->bool:
    var j:=find(id)
    if active_id>=0 or j.is_empty() or j.team!=player_side or j.expires<=sim.minute:return false
    active_id=id
    # A short road still needs time for the player to reach the convoy.
    # Re-accepting a contract cannot extend the window a second time.
    if not j.get("mobilized",false):
        j.mobilized=true
        if j.convoy>=0:
            var c:=_truck(j.convoy)
            c.speed=minf(c.speed,_remaining(c)/42.)
            for pair in jobs:
                if pair.convoy==c.id:pair.expires=maxi(pair.expires,sim.minute+50)
        else:j.expires=maxi(j.expires,sim.minute+36)
    sim.log_event("本队接令 · "+j.title)
    return true

func cancel()->bool:
    var j:=find(active_id)
    if j.is_empty():return false
    active_id=-1
    _record("本队放弃 · "+j.title)
    return true

func resolve(id:int,success:bool)->bool:
    var j:=find(id)
    if j.is_empty():return false
    if j.kind=="defense":
        sim.capture(j.site,j.team if success else 1-j.team)
    if j.convoy<0:_supply(j.pos,j.team,20 if success else -15)
    _finish(j,success,"完成" if success else "失败")
    return true

func force(kind:String,site_id:int,team:int=0)->int:
    if not TITLES.has(kind) or team not in [0,1] or site_id<0 or site_id>=sim.sites.size():return -1
    var p:Vector2=sim.sites[site_id].pos
    if kind=="support":
        var best:=INF
        var target:=-1
        for u in sim.units:
            if u.team!=team or not _ready(u):continue
            var d:float=u.pos.distance_squared_to(p)
            if d<best:
                best=d
                target=u.id
        if target<0:return -1
        for j in jobs:
            if j.kind=="support" and j.unit==target:return j.id
        return _post(kind,team,target,true)
    var side:=1-team if kind=="intercept" else team
    var dest:=_nearest(p,side)
    if dest<0:return -1
    var previous:=_existing(team,kind,dest)
    if previous>=0:return previous
    if kind=="defense":return _post(kind,team,dest,true)
    _send(side,sim.sites[dest],true)
    return _existing(team,kind,dest)

func crisis(site_id:int,team:int)->int:
    var id:=force("escort",site_id,team)
    if id>=0:
        var job:=find(id)
        var point:Dictionary=sim.sites[job.site]
        _stores.erase(point.id)
        _supply(point.pos,team,-80)
        job.priority="A"
        sim.log_event(point.name+" 补给告急")
    return id

func snapshot()->Dictionary:
    return {"version":1,"jobs":jobs.duplicate(true),"convoys":convoys.duplicate(true),
        "history":history.duplicate(),"stores":_stores.duplicate(true),"next":_next.duplicate(),"serial":_serial,"active_id":active_id}

func restore(data:Dictionary)->bool:
    if data.get("version")!=1 or not data.get("serial") is int or not data.get("active_id") is int:return false
    if not data.get("jobs") is Array or not data.get("convoys") is Array or not data.get("history") is Array or not data.get("next") is Dictionary:return false
    for line in data.history:
        if not line is String:return false
    var stores=data.get("stores",{})
    if not stores is Dictionary:return false
    for key in stores:
        var item=stores[key]
        if not key is int or key<0 or key>=sim.sites.size() or not item is Dictionary:return false
        if item.get("team") not in [0,1] or not item.get("stock") is float or item.stock<0 or not is_finite(item.stock):return false
    var seen:={}
    var trucks:={}
    for batch in [data.jobs,data.convoys]:
        for row in batch:
            if not row is Dictionary or not row.get("id") is int or row.id<=0 or row.id>data.serial or seen.has(row.id):return false
            if row.get("team") not in [0,1] or not row.get("pos") is Vector2 or not row.pos.is_finite():return false
            if not row.get("site") is int or row.site<0 or row.site>=sim.sites.size():return false
            seen[row.id]=row
    for c in data.convoys:
        if not c.get("path") is PackedVector2Array or not c.get("leg") is int or c.leg<1 or c.leg>=c.path.size():return false
        if not c.get("speed") is float or c.speed<=0 or not c.get("hp") is int or c.hp<1 or c.hp>100 or c.get("cargo")!=CAPACITY:return false
        trucks[c.id]=[]
    var active:bool=data.active_id==-1
    for j in data.jobs:
        if not TITLES.has(j.get("kind")) or not j.has_all(["title","desc","priority","pay","reputation","unit","convoy","response","issued","expires"]):return false
        if j.kind=="support" and (not j.unit is int or j.unit<0 or j.unit>=sim.units.size() or sim.units[j.unit].team!=j.team):return false
        if j.kind in ["escort","intercept"]:
            if not trucks.has(j.convoy) or j.kind in trucks[j.convoy]:return false
            var c:Dictionary=seen[j.convoy]
            if (j.kind=="escort")!=(j.team==c.team) or j.site!=c.site:return false
            trucks[j.convoy].append(j.kind)
        elif j.convoy!=-1:return false
        if j.id==data.active_id:active=j.team==player_side
    for pair in trucks.values():
        if pair.size()!=2:return false
    if not active:return false
    jobs.assign(data.jobs.duplicate(true))
    convoys.assign(data.convoys.duplicate(true))
    history.assign(data.history)
    _serial=data.serial
    _next=data.next.duplicate()
    _stores=stores.duplicate(true)
    active_id=data.active_id
    return true
