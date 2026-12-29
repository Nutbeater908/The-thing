extends RefCounted
## Each side plans from friendly loadouts, positions and the public capture
## state. Contact acquisition and the decision to fire stay with each pilot.
const POINT:="point"
const COVER:="cover"
const RAIL:="rail"
const SOUTH:="south"
const RELIEF:="relief"
const RESERVE:="reserve"
var assigned:=[{},{}]
var next_order:=[0.,0.]
var disputed_since:=[-1.,-1.]

func role(pilot)->String:
    var team:int=pilot.field.walkers[pilot.idx].team
    var now:float=pilot.clock
    if now>=next_order[team] or not assigned[team].has(pilot.idx):
        _assign(pilot.field,team,now)
        next_order[team]=now+.65
    return assigned[team].get(pilot.idx,RESERVE)

func _assign(field,team:int,now:float):
    var w=field.world
    var jobs:Dictionary={}
    var candidates:Dictionary={}
    var fixed:=0
    for i in field.walkers.size():
        var t=field.walkers[i]
        if t.team!=team or t.disabled:continue
        var body=t.node
        var distance:float=Vector2(body.position.x-w.objective.x,body.position.z-w.objective.z).length()
        if (w.captured and t.uid==w.current_id) or not body.armor.can_move():
            if distance<w.radius:fixed+=1
            continue
        var missiles:=false
        var cannon:=false
        for g in t.gun.guns.values():
            if body.armor.broken("GUN_L" if g.side=="L" else "GUN"):continue
            if not (body.armor.feed(g.side) or body.armor.can_fire(g.side)):continue
            if g.cfg.is_pod():cannon=true
            if g.cfg.is_missile() and not body.armor.broken("OPT"):missiles=true
        var pace:float=body.cfg.forward
        if body.armor.broken("L") or body.armor.broken("R"):pace*=.5
        # Prefer a mobile autocannon for the first entry. Replacements come
        # from the nearest available vehicle, including one with a lost gun.
        var eta:=maxf(0.,distance-w.radius)/maxf(1.,pace)
        var point:=eta+(3. if cannon else 0.)+(6. if missiles else 0.)
        if distance<w.radius:point=-10.
        # A dry missile carrier can still cut south from the rail embankment.
        # Do not send its replacement on a long detour with an autocannon.
        var north:bool=body.position.z<130. and assigned[team].get(i)==RAIL
        var rail:=-10. if missiles else (0. if north else INF)
        candidates[i]={POINT:point,RELIEF:eta,COVER:-6. if cannon else 0.,
            RAIL:rail,SOUTH:eta}
    if fixed==0:_take(POINT,team,candidates,jobs)
    # Reinforce a persistent contest, or try to break a decisive enemy hold.
    # A manned or immobilised ally inside the circle also counts.
    if not w.op.contested:disputed_since[team]=-1.
    elif disputed_since[team]<0.:disputed_since[team]=now
    var enemy:=1-team
    var critical:bool=w.op.holder==enemy and (w.op.goal-w.op.score[enemy]<20. or w.op.duration-now<30.)
    var pressure:bool=disputed_since[team]>=0. and now-disputed_since[team]>=10.
    if fixed<2 and (critical or pressure):
        _take(RELIEF,team,candidates,jobs)
    if candidates.size()>=4:
        for i in candidates:
            candidates[i][RAIL]=minf(candidates[i][RAIL],5.)
    _take(RAIL,team,candidates,jobs)
    _take(COVER,team,candidates,jobs)
    _take(SOUTH,team,candidates,jobs)
    for i in candidates:jobs[i]=RESERVE
    assigned[team]=jobs

func _take(job:String,team:int,candidates:Dictionary,jobs:Dictionary):
    var best:=-1
    var cost:=INF
    for i in candidates:
        var score:float=candidates[i][job]
        if assigned[team].get(i)==job:score-=4.
        if score<cost:
            cost=score
            best=i
    if best<0:return
    jobs[best]=job
    candidates.erase(best)
