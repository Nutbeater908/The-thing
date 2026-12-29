extends RefCounted
## Local board coordinates are mirrored for the eastern team. Only the first
## and relief vehicles enter A. Others look into A from different approaches.
const Job=preload("tasking.gd")
const STATIONS:={
    Job.POINT:[Vector2(266,180),Vector2(268,172),Vector2(268,188),Vector2(270,176)],
    Job.RELIEF:[Vector2(274,192),Vector2(272,168),Vector2(276,168),Vector2(274,174)],
    Job.COVER:[Vector2(180,190),Vector2(192,168),Vector2(205,194),Vector2(206,170)],
    Job.RAIL:[Vector2(118,54),Vector2(205,60),Vector2(226,102),Vector2(212,124)],
    Job.SOUTH:[Vector2(256,244),Vector2(249,219),Vector2(234,194),Vector2(204,192)],
    Job.RESERVE:[Vector2(178,170),Vector2(212,184),Vector2(198,172),Vector2(224,168)]
}
var job:=""
var slot:=0
var next_change:=0.
var arrived:=-1.
var blocked_since:=-1.
var last_move:=0
var withdrawing:=false
var recover_at:=0.
var retreat:=Vector2.ZERO
var retry_at:=0.
var destination:=Vector3.INF

func _post(w,team:int)->Vector3:
    var offset:Vector2=STATIONS[job][slot]
    if withdrawing:offset=retreat
    if job in [Job.POINT,Job.RELIEF] and team==1:
        offset.y=2.*w.objective.z-offset.y
    var p:=Vector3(offset.x if team==0 else w.data.arena_extent.x-offset.x,0.,offset.y)
    p.y=w.level(p)
    return p

func _reposition(now:float):
    slot=(slot+1)%STATIONS[job].size()
    # Once through the rail channel, favour the two crossfire posts.
    if job==Job.RAIL and slot==0:slot=2
    next_change=now+5.
    blocked_since=-1.
    arrived=-1.

func _peel(pos:Vector3,team:int,w,now:float):
    # Peel behind the closest corner, keeping a clear path on our own side.
    # Commit to the withdrawal even if cover briefly breaks line of sight.
    var x:float=pos.x if team==0 else w.data.arena_extent.x-pos.x
    if job==Job.RAIL:retreat=Vector2(204,82) if x>205. else Vector2(108,54)
    elif job==Job.SOUTH:retreat=Vector2(184,240)
    else:retreat=Vector2(130,146 if pos.z<w.objective.z else 214)
    withdrawing=true
    recover_at=now+7.

func _route(p,stalled:bool)->Vector3:
    if p.clock<retry_at:return Vector3.ZERO
    var nav=p.field.world.nav
    var pos:Vector3=p.rig.position
    if p.clock>=p.plan_at or stalled:
        p.path=nav.route(p.field,p.idx,destination,stalled)
        p.cursor=0
        p.plan_at=p.clock+2.6+.14*(p.idx%5)
        if p.path.is_empty():
            retry_at=p.clock+.8
            withdrawing=false
            _reposition(p.clock)
            return Vector3.ZERO
    if p.path.is_empty():return Vector3.ZERO
    # A wreck may have forced the nearest free tile outside the station.
    # Change angle instead of waiting indefinitely just outside the circle.
    if pos.distance_to(p.path[-1])<1.3 and destination.distance_to(p.path[-1])>=1.9:
        withdrawing=false
        _reposition(p.clock)
        return Vector3.ZERO
    # Aim ahead on straights so the pilot does not brake every two metres.
    while p.cursor+1<p.path.size() and pos.distance_to(p.path[p.cursor])<2.4:p.cursor+=1
    var end:int=p.cursor
    var limit:int=mini(p.path.size()-1,end+4)
    while end<limit:
        if end>0 and p.path[end]-p.path[end-1]!=p.path[end+1]-p.path[end]:break
        end+=1
    var delta:Vector3=p.path[end]-pos
    delta.y=0.
    return delta

func advance(p,in_zone:bool)->Vector3:
    var w=p.field.world
    var now:float=p.clock
    var team:int=p.field.walkers[p.idx].team
    var order:String=w.nav.tasking.role(p)
    if order!=job:
        job=order
        slot=0
        last_move=p.maneuvers
        arrived=-1.
        withdrawing=false
        blocked_since=-1.
        next_change=now+4.
        # A replacement already close to A should not return to its spawn.
        if job==Job.RAIL and (p.rig.position.distance_to(w.objective)<150. or not p.has_missiles()):slot=2
    var assault:=job in [Job.POINT,Job.RELIEF]
    var pos:Vector3=p.rig.position
    var guiding:bool=p.guiding()
    if guiding and p.seeing:return Vector3.ZERO
    # The rail duel opens at 320 m. With the last guided round spent,
    # move down the line and bring the other mount to bear on the junction.
    if job==Job.RAIL and slot==0 and not p.has_missiles():_reposition(now)
    if not assault:
        if not withdrawing and p.seeing and pos.distance_to(p.predicted)<42.:_peel(pos,team,w,now)
        elif withdrawing and now>=recover_at and (not p.seeing or pos.distance_to(p.predicted)>75.):
            withdrawing=false
    var settled:=pos.distance_to(destination)<1.9 and (not assault or in_zone)
    if settled and arrived<0.:arrived=now
    var stalled:=false
    if now>=p.progress_at:
        stalled=p.axes.length()>.25 and p.last_sample.distance_to(pos)<.5
        p.progress_at=now+.95
        p.last_sample=pos
        if stalled:
            if blocked_since<0.:blocked_since=now
        else:blocked_since=-1.
    # Change a poor angle after repeated ineffective bursts, a blocked barrel,
    # or an empty sector. A point vehicle keeps a foothold inside the circle.
    if now>=next_change and not withdrawing:
        var jammed:=blocked_since>=0. and now-blocked_since>1.8
        var ineffective:bool=p.maneuvers!=last_move or p.obstruction>.95
        if job==Job.RAIL and slot==1 and p.seeing and not p.has_missiles() and pos.distance_to(p.predicted)>230.:
            ineffective=settled
        var quiet:bool=arrived>=0. and not p.seeing and now-maxf(p.remembered,arrived)>4.5
        if jammed or (ineffective and (not assault or in_zone)) or (quiet and not assault):
            _reposition(now)
            last_move=p.maneuvers
    var goal:=_post(w,team)
    if goal!=destination:
        destination=goal
        p.plan_at=0.
        arrived=-1.
    elif settled:return Vector3.ZERO
    return _route(p,stalled)

func watch(p)->float:
    var team:int=p.field.walkers[p.idx].team
    var d:Vector3=p.field.world.objective-p.rig.position
    var course:=atan2(d.z,d.x)
    if d.length()<19. or (job==Job.RAIL and slot<2):
        course=0. if team==0 else PI
    return course+.35*sin(.67*p.clock+p.idx)
