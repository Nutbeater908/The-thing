extends RefCounted
## 一步为战区一分钟，距离为千米。部队编号始终是数组下标。
const RANGE:=1.6
const CLAIM:=1.35
const LABELS:=["南方","北方"]
const COLS:=[6.,15.,24.]
const N:=60
const MAX_UNITS:=24
const FEED:=36

var sector
var sites:Array[Dictionary]=[]
var units:Array[Dictionary]=[]
var control:=PackedInt32Array()
var events:Array[String]=[]
var minute:=0
var locked:Array[int]=[]
var _terrain:=PackedFloat32Array()
var _neighbors:Array=[]
var _homes:=[0,14]
var _disconnected:=[false,false]
var _repair:=[0,0]
var _rail:=[0,0]

func setup(map):
    sector=map
    minute=0
    locked.clear()
    units.clear()
    events.clear()
    sites=sector.make_sites()
    _neighbors.clear()
    for s in sites:
        if s.kind=="hq":_homes[s.owner]=s.id
        _neighbors.append([])
    for edge in sector.links:
        _neighbors[edge.x].append(edge.y)
        _neighbors[edge.y].append(edge.x)
    control.resize(N*N)
    control.fill(0)
    _terrain.resize(N*N)
    _network()
    for side in 2:
        var back:=1. if side==0 else -1.
        for number in 12:
            var lane:=number%3
            var row:=floori(number/3.)
            var bridge:Dictionary=sites[6+lane]
            var y:=15.+back*((1.05 if bridge.owner==side else 3.75)+row*1.35)
            if row==3:y=15.+back*8.8
            var x:float=COLS[lane]+[-.56,.54,-.7,.3][row]
            var u:=_unit(side,number,sector.nearest(Vector2(x,y)))
            units.append(u)
            _plan(u)
    _territory()
    log_event("双方机群向三座渡桥展开")

func _unit(team:int,number:int,at:Vector2)->Dictionary:
    return {"id":units.size(),"team":team,"number":number,"name":("南" if team==0 else "北")+"%02d"%(number+1),
        "pos":at,"goal":at,"hp":10,"supply":100.,"foe":-1,"state":"待命",
        "mode":"待命","path":PackedVector2Array(),"leg":0,"target":-1,"next":0,
        "attrition":0.,"withdraw":false,"refit":0,"issued":false,"hold":0}

func log_event(text:String):
    events.append("%02d:%02d  %s"%[floori(minute/60.),minute%60,text])
    if events.size()>FEED:events.pop_front()

func _ready_unit(u:Dictionary)->bool:
    return u.hp>0 and u.id not in locked

func _near(pos:Vector2,team:int=-1)->int:
    var best:=INF
    var found:=-1
    for s in sites:
        if team>=0 and s.owner!=team:continue
        var d:=pos.distance_squared_to(s.pos)
        if d<best:
            found=s.id
            best=d
    return found

## 只沿本方实际控制的相邻道路补给。断桥或本部失守会切断前方的接济。
func _network():
    for s in sites:
        s.linked=false
        s.depth=99
    for side in 2:
        var home:Dictionary=sites[_homes[side]]
        _disconnected[side]=home.owner!=side
        _repair[side]=0
        _rail[side]=0
        if _disconnected[side]:continue
        home.linked=true
        home.depth=0
        var todo:=[home.id]
        while not todo.is_empty():
            var here:Dictionary=sites[todo.pop_front()]
            if here.kind=="factory":_repair[side]+=1
            if here.kind=="rail":_rail[side]+=1
            for adjacent in _neighbors[here.id]:
                var s:Dictionary=sites[adjacent]
                if not s.linked and s.owner==side:
                    s.linked=true
                    s.depth=here.depth+1
                    todo.append(s.id)
    # 据点形成稳定底色，移动兵力在其上推动局部控制线。
    for y in N:
        for x in N:
            var p:=Vector2(x*.5+.25,y*.5+.25)
            var north:=1600.
            var south:=1600.
            for s in sites:
                var d:=p.distance_squared_to(s.pos)
                if s.owner==0:south=minf(south,d)
                else:north=minf(north,d)
            _terrain[y*N+x]=clampf((north-south)*.08,-2.,2.)

func _territory():
    var pressure:=_terrain.duplicate()
    for u in units:
        if u.hp<=0:continue
        var p:Vector2=u.pos*2.-Vector2(.5,.5)
        var strength:float=(1. if u.team==0 else -1.)*(.35+.165*u.hp)
        if u.withdraw:strength*=.3
        for y in range(maxi(0,roundi(p.y)-6),mini(N,roundi(p.y)+7)):
            for x in range(maxi(0,roundi(p.x)-6),mini(N,roundi(p.x)+7)):
                var d:=p.distance_squared_to(Vector2(x,y))
                if d<36:pressure[y*N+x]+=strength*(1.-d/36.)
    for i in N*N:
        if absf(pressure[i])>.06:control[i]=0 if pressure[i]>0 else 1

func _set_route(u:Dictionary,p:Vector2,mode:String,target:=-1)->bool:
    var end:Vector2=sector.nearest(p)
    var path:PackedVector2Array=sector.route(u.pos,end)
    if path.is_empty():return false
    u.goal=end
    u.path=path
    u.leg=0
    u.mode=mode
    u.state=mode
    u.target=target
    return true

func _towards(u:Dictionary):
    var budget:float=.255*sector.travel(u.pos)
    if u.supply<15.:budget*=.69
    if u.withdraw:budget*=1.18
    var path:PackedVector2Array=u.path
    while u.leg<path.size() and budget>.0001:
        var prior:Vector2=u.pos
        var aim:Vector2=path[u.leg]
        var pos:=prior.move_toward(aim,budget)
        if not sector.passable(pos):
            # 对齐格心，避免从非中心位置斜切狭窄桥头的阻挡格。
            u.pos=sector.center(sector.cell(prior))
            _set_route(u,u.goal,u.mode,u.target)
            return
        budget-=prior.distance_to(pos)
        u.pos=pos
        if pos==aim:u.leg+=1

func _distance(u:Dictionary,s:Dictionary)->float:
    return u.pos.distance_squared_to(s.pos)

func _base_pos(side:int)->Vector2:
    if _disconnected[side]:return Vector2(15.,29.4 if side==0 else .6)
    return sites[_homes[side]].pos

func _contact(u:Dictionary)->int:
    var best:=RANGE*RANGE
    var found:=-1
    for v in units:
        if u.team==v.team or not _ready_unit(v):continue
        var d:=_distance(u,v)
        if d<best:
            best=d
            found=v.id
    return found

func _fallback(u:Dictionary):
    var point:=_base_pos(u.team)
    var best:=INF
    for s in sites:
        if s.owner!=u.team or not s.linked:continue
        var d:=_distance(u,s)
        if d<5. or d>=best:continue
        var safe:=true
        for v in units:
            if _ready_unit(v) and v.team!=u.team and _distance(v,s)<9.:
                safe=false
                break
        if safe:
            point=s.pos
            best=d
    u.issued=false
    u.withdraw=true
    u.hold=0
    _set_route(u,point,"撤退")
    u.next=minute+10

## 一线按西、中、东分区，预备队优先救援被突破的据点，其余向主攻方向集结。
func _plan(u:Dictionary):
    var team:int=u.team
    if _disconnected[team]:
        _set_route(u,sites[_homes[team]].pos,"反攻",_homes[team])
        u.next=minute+5
        return
    var lane:int=u.number%3
    var reserve:bool=u.number>=9
    var focus:=(floori(minute/63.)+1+2*team)%3
    if reserve and u.number!=11:lane=focus
    var choice:=-1
    var best:=-INF
    for s in sites:
        var own:bool=s.owner==team
        if own and not reserve:continue
        var adjoining:=false
        for n in _neighbors[s.id]:
            if sites[n].owner==team and sites[n].linked:
                adjoining=true
                break
        if not adjoining:continue
        var score:float=-absf(s.pos.x-COLS[lane])*.82-u.pos.distance_to(s.pos)
        if own:
            var risk:=0
            for v in units:
                if v.team!=team and _ready_unit(v) and _distance(v,s)<12.:risk+=v.hp
            if risk==0:continue
            score+=minf(10.,risk*.42)+s.progress*6.
            if s.kind=="hq":score+=20.
            if s.depth<=1:score+=10.
        else:
            if s.kind=="factory" or s.kind=="rail":score+=1.75
            if s.kind=="bridge":score+=1.
            if s.kind=="fort":score-=1.
            score+=s.progress*3.
            if reserve and absf(s.pos.x-COLS[focus])<2.:score+=3.
        for v in units:
            if v.team==team and v.id!=u.id and v.target==s.id and _ready_unit(v):score-=.8
        if score>best:
            choice=s.id
            best=score
    u.next=minute+13+u.id%4
    if choice<0:
        u.state="驻防"
        return
    if choice==u.target and u.leg<u.path.size():return
    var goal:Dictionary=sites[choice]
    var offset:=Vector2.from_angle(u.id*2.4)*.61
    if goal.kind=="bridge":offset.x*=.48
    _set_route(u,goal.pos+offset,"驰援" if goal.owner==team else "推进",choice)

func _supply(u:Dictionary):
    var nearest:=INF
    var depth:=0
    for s in sites:
        if s.owner==u.team and s.linked and _distance(u,s)<nearest:
            nearest=_distance(u,s)
            depth=s.depth
    if _disconnected[u.team]:nearest=u.pos.distance_squared_to(_base_pos(u.team))
    var rate:=3.2 if nearest<5. else (1. if nearest<22.+_rail[u.team]*8. else 0.)
    if depth>=3:rate*=.42
    var use:=2.45 if u.foe>=0 else (.72 if u.leg<u.path.size() else .25)
    u.supply=clampf(u.supply+rate-use,0.,100.)
    if nearest<5. and u.foe<0 and u.hp<10 and u.supply>=35.:
        if (minute+u.id)%(5+mini(depth,5)-_repair[u.team])==0:u.hp+=1

func _mobilize(u:Dictionary):
    if u.hp==0:
        if minute<u.refit:return
        u.hp=7
        u.supply=85.
        u.pos=_base_pos(u.team)
        u.next=minute
        log_event(u.name+" 重编归队")
    u.foe=_contact(u)
    _supply(u)
    if u.withdraw:
        if u.leg>=u.path.size():
            if u.hp>=8 and u.supply>=68.:
                u.withdraw=false
                u.next=minute
            elif minute>=u.next and (u.foe>=0 or u.supply<15.):
                _fallback(u)
            else:
                u.state="整补"
                return
    elif (u.hp<=3 or u.supply<10.) and not u.issued:
        _fallback(u)
    if u.issued:
        if u.leg>=u.path.size():
            if u.hold==0:u.hold=minute+15
            if u.hold<=minute:
                u.issued=false
                u.next=minute
    if not u.withdraw and not u.issued and u.next<=minute and u.foe<0:_plan(u)
    if u.foe>=0 and not u.withdraw and not u.issued:
        u.state="交战"
        return
    if u.leg>=u.path.size():u.state="驻防"
    else:
        u.state=u.mode
        _towards(u)

func _attrition(u:Dictionary,enemy:Dictionary)->float:
    var strength:float=(.17+.034*u.hp)*(.38+.0062*u.supply)
    var p:Dictionary=sites[_near(enemy.pos)]
    if p.owner==enemy.team and _distance(enemy,p)<CLAIM*CLAIM:
        strength*=.5 if p.kind=="hq" else (.66 if p.kind=="fort" else .86)
    # 队列与阵地共同决定每分钟的损耗，固定序列确保读档不重掷。
    var stretch:float=absf(sites[_homes[u.team]].pos.y-u.pos.y)
    strength*=clampf(1.-(stretch-11.)*.061,.35,1.)
    var roll:float=((u.id*23+minute*29+enemy.id*11)%17)/16.
    return strength*(.7+.6*roll)

func _lose(u:Dictionary,count:int):
    u.hp=maxi(0,u.hp-count)
    if u.hp>0:return
    u.state="重编"
    u.goal=u.pos
    u.supply=0.
    u.foe=-1
    u.target=-1
    u.attrition=0.
    u.issued=false
    u.withdraw=false
    u.path=PackedVector2Array()
    u.leg=0
    u.refit=minute+56-8*_repair[u.team]
    log_event("%s 在%s附近失去战力，转入重编"%[u.name,sites[_near(u.pos)].name])

func _duels():
    # 同一分钟双方先计算火力，再同时结算损失。
    for u in units:
        if not _ready_unit(u):continue
        u.foe=_contact(u)
        if u.foe<0 or u.withdraw:continue
        var foe:Dictionary=units[u.foe]
        foe.attrition+=_attrition(u,foe)
        u.state="交战"
    for u in units:
        if not _ready_unit(u) or u.attrition<1.:continue
        var count:=floori(u.attrition)
        u.attrition-=count
        _lose(u,count)
        if u.hp>0 and u.hp<=3 and not u.withdraw:_fallback(u)
    for u in units:
        if u.foe>=0 and units[u.foe].hp==0 and u.id not in locked:u.foe=-1

func _seize(s:Dictionary,side:int):
    s.progress=0.
    if s.owner==side:return
    s.owner=side
    _network()
    log_event("%s部队夺取%s"%[LABELS[side],s.name])
    for u in units:
        if u.target==s.id and u.team==side and _ready_unit(u) and not u.issued:
            u.next=minute+5+u.id%4

func _occupation():
    for s in sites:
        var strength:=0
        var guarded:=false
        var reserved:=false
        for u in units:
            if u.hp<=0:continue
            var d:=_distance(u,s)
            if u.id in locked and d<9.:
                reserved=true
                break
            if d>CLAIM*CLAIM or u.withdraw:continue
            if u.team==s.owner:guarded=true
            else:
                strength+=u.hp
                if u.foe<0:u.state="夺取"
        if reserved:continue
        if strength==0:
            s.progress=move_toward(s.progress,0.,.06)
        elif not guarded:
            if s.progress==0.:log_event(s.name+" 遭到进攻")
            var rate:=.054+minf(.16,.007*strength)
            if s.kind in ["fort","hq"]:rate*=.65
            s.progress+=rate
            if s.progress>=1.:_seize(s,1-s.owner)

func step():
    minute+=1
    for u in units:
        if u.id not in locked:_mobilize(u)
    _duels()
    _occupation()
    _territory()

func order(id:int,target:Vector2)->bool:
    if id<0 or id>=units.size() or not target.is_finite():return false
    var u:=units[id]
    if not _ready_unit(u) or not _set_route(u,target,"调动"):return false
    u.withdraw=false
    u.issued=true
    u.hold=0
    log_event("%s 奉命调往%s附近"%[u.name,sites[_near(u.goal)].name])
    return true

func reinforce(team:int,at:Vector2)->bool:
    if team not in [0,1] or not at.is_finite():return false
    var n:=0
    var u:Dictionary={}
    for v in units:
        if v.team!=team:continue
        n+=1
        if v.hp<=0 and v.id not in locked:u=v
    if u.is_empty():
        if n>=MAX_UNITS:return false
        u=_unit(team,n,sector.nearest(at))
        units.append(u)
    else:
        u.hp=10
        u.supply=100.
        u.refit=0
        u.pos=sector.nearest(at)
    u.goal=u.pos
    u.issued=true
    u.hold=minute+10
    u.state="增援"
    _territory()
    log_event("%s 抵达%s附近"%[u.name,sites[_near(at)].name])
    return true

func capture(site_id:int,team:int)->bool:
    if team not in [0,1] or site_id<0 or site_id>=sites.size():return false
    _seize(sites[site_id],team)
    _territory()
    return true

func resolve(at:Vector2,winner:int,loss_blue:int,loss_red:int,ids:Array=[])->bool:
    if winner not in [-1,0,1] or not at.is_finite() or mini(loss_blue,loss_red)<0:return false
    var loss:=[loss_blue,loss_red]
    var post:Dictionary=sites[_near(at)]
    var engaged:Array[Dictionary]=[]
    for u in units:
        # A mission may bring a named relief column from outside the local radius.
        if not _ready_unit(u):continue
        if (u.id in ids if not ids.is_empty() else at.distance_squared_to(u.pos)<=9.):engaged.append(u)
    engaged.sort_custom(func(a,b):return at.distance_squared_to(a.pos)<at.distance_squared_to(b.pos))
    if winner!=-1 and at.distance_squared_to(post.pos)<=9.:_seize(post,winner)
    for u in engaged:
        var hit:=mini(loss[u.team],u.hp)
        loss[u.team]-=hit
        if hit>0:_lose(u,hit)
        if u.hp==0:continue
        u.foe=-1
        if winner!=-1 and u.team!=winner:_fallback(u)
        elif winner==u.team and u.hp>3:
            u.issued=true
            u.withdraw=false
            u.hold=minute+12
            _set_route(u,u.pos,"驻防")
    _territory()
    log_event("%s附近交战结束，%s"%[post.name,"双方脱离" if winner<0 else LABELS[winner]+"占优"])
    return true

func snapshot()->Dictionary:
    return {"version":1,"minute":minute,"sites":sites.duplicate(true),"units":units.duplicate(true),
        "events":events.duplicate(),"control":control.duplicate(),"locked":locked.duplicate()}

func restore(data:Dictionary)->bool:
    if data.get("version")!=1 or not data.get("minute") is int or data.minute<0:return false
    if not data.get("sites") is Array or data.sites.size()!=sites.size():return false
    if not data.get("units") is Array or data.units.size()<24 or data.units.size()>2*MAX_UNITS:return false
    if not data.get("events") is Array or not data.get("locked") is Array:return false
    if not data.get("control") is PackedInt32Array or data.control.size()!=N*N:return false
    for id in data.sites.size():
        var s=data.sites[id]
        if not s is Dictionary or not s.has_all(sites[0].keys()) or s.id!=id or s.owner not in [0,1] or s.pos!=sites[id].pos:return false
    for id in data.units.size():
        var u=data.units[id]
        if not u is Dictionary or not u.has_all(units[0].keys()) or u.id!=id or u.team not in [0,1]:return false
        if not u.pos is Vector2 or not sector.passable(u.pos) or not u.goal is Vector2 or not sector.passable(u.goal):return false
        if not u.path is PackedVector2Array or u.leg<0 or u.leg>u.path.size():return false
        if u.foe< -1 or u.foe>=data.units.size() or u.hp<0 or u.hp>10:return false
    for id in data.locked:
        if not id is int or id<0 or id>=data.units.size():return false
    for line in data.events:
        if not line is String:return false
    sites.assign(data.sites.duplicate(true))
    units.assign(data.units.duplicate(true))
    events.assign(data.events)
    locked.assign(data.locked)
    control=data.control.duplicate()
    minute=data.minute
    _network()
    return true

