extends RefCounted
## One in-flight command channel per chassis. The camera supplies a point,
## never a target entity. Flight and all effects advance on the battle clock.
const Plume=preload("flight_plume.gd")
var flights:Array=[]
var effects=Plume.new()

func status(g)->String:
    var lost:=false
    for m in flights:
        if m.rig!=g.rig:continue
        if m.guided:return "制导" if g.side==m.side else "占用"
        if g.side==m.side:lost=true
    return "失导" if lost else ""

func take_control(rig):
    # An AI shot still in flight follows the new pilot's reticle.
    for m in flights:
        if m.rig==rig and m.guided:m.manual=true

func release(rig):
    for m in flights:
        if m.rig==rig:m.guided=false

func clear():
    for m in flights:
        if is_instance_valid(m.model):m.model.free()
    flights.clear()
    effects.clear()

func sync_stores(pilot):
    if not pilot or not pilot.rig.armor:return
    for g in pilot.guns.values():
        if g.cfg.is_missile():g.mount.set_stores(int(g.rig.armor.stores.get(g.side,0)))

func launch(g,shooter:int,manual:bool)->bool:
    if g.blocked or g.clock+1e-7<g.due:return false
    var field=g.field
    var a=g.rig.armor
    if a and not a.can_fire(g.side):return false
    for m in flights:
        if m.rig==g.rig and m.guided:return false
    if manual:
        var view=field.world.cannon.look
        if view.free or view.returning:return false
    var mask:int=a.stores.get(g.side,0) if a else g.mount.store_mask
    if mask==0:return false
    var i:=0 if (mask&1)!=0 else 1
    var model:Node3D=g.mount.missile_visual(i)
    var point:Vector3=g.mount.missile_origin(i)
    var d:Vector3=g.mount.line()
    var offset:float=point.distance_to(g.mount.muzzle())
    field.add_child(model)
    model.global_transform=Transform3D(g.mount.carriage.global_basis.orthonormalized(),point)
    var m:Dictionary={"station":g,"rig":g.rig,"cfg":g.cfg,"source":shooter,"side":g.side,"paired":g.paired,
        "model":model,"dir":d,"pos":point,"start":point,"guided":true,"manual":manual,
        "distance":0.,"offset":offset,"smoke":0.,"elapsed":0.}
    flights.append(m)
    effects.depart(field,m)
    g.last=g.clock
    g.shots+=1
    g.due=g.clock+60./maxf(g.cfg.rpm,.1)
    if a:
        a.discharge(g.side)
        mask=int(a.stores[g.side])
    else:mask=mask&(mask-1)
    g.mount.set_stores(mask)
    if field.duel and not field.shared_roster and shooter==-1:
        for op in field.guards:
            if op.rig.visible and field.walkers[op.idx].behavior==2:op.hear(point)
    return true

func _cursor(field,m:Dictionary)->Vector3:
    var a=m.rig.armor
    if not m.rig.visible or (a and (not a.powered() or a.broken("OPT") or a.broken("HUMAN") or a.broken("GUN_L" if m.side=="L" else "GUN"))):
        m.guided=false
        return Vector3.ZERO
    var goal:Vector3
    if m.manual:
        var c=field.world.cannon
        if not field.world.captured or c.rig!=m.rig or c.look.free or c.look.returning or c.aim.is_empty():
            m.guided=false
            return Vector3.ZERO
        goal=c.target_point
    else:
        var bot=field.guards[m.source]
        if not bot.seeing:
            m.guided=false
            return Vector3.ZERO
        goal=bot.predicted
    # A third-person camera above a wall does not grant vision through it.
    var eye:Vector3=m.rig.eyes
    var delta:=goal-eye
    if delta.length()>.5:
        var obstruction:Dictionary=field.ray(eye,delta.normalized(),delta.length(),m.source)
        if obstruction.hit and obstruction.distance+.55<delta.length() and (obstruction.id<0 or obstruction.has("debris")):
            m.guided=false
    return goal

func tick(field,dt:float):
    if dt<=0.:return
    effects.tick(dt)
    for k in range(flights.size()-1,-1,-1):
        var m:Dictionary=flights[k]
        if not is_instance_valid(m.rig) or not is_instance_valid(m.station):
            effects.retire(m)
            flights.remove_at(k)
            continue
        var goal:=_cursor(field,m) if m.guided else Vector3.ZERO
        var n:=maxi(1,ceili(dt*90.))
        var step:=dt/n
        var done:=false
        for j in n:
            var prev:Vector3=m.pos+m.dir*m.offset
            var d:Vector3=m.dir
            var v:=goal-prev
            if m.guided and v.dot(d)>.02:
                d=d.slerp(v.normalized(),1.-exp(-m.cfg.guidance_response*step)).normalized()
            var travel:=minf(m.cfg.missile_speed*step,maxf(0.,m.cfg.maximum_range-m.distance))
            var next:Vector3=m.pos+d*(travel+m.offset)
            var sweep:=next-prev
            var h:Dictionary=field.ray(prev,sweep.normalized(),sweep.length(),m.source)
            m.pos+=d*travel
            m.distance+=travel
            m.dir=d
            m.elapsed+=step
            if h.hit:
                h.start=m.start
                h.distance=m.distance
                h.dir=d
                h.source=m.source
                h.source_side=m.side
                h.source_pair=m.paired
                h.weapon_cfg=m.cfg
                h.proof=false
                h.guided=m.guided
                h.flight_time=m.elapsed
                effects.impact(field,m,h)
                m.station.last_hit=h
                if m.source>=0:field.incoming.append(h)
                else:field.strike(h,m.cfg,d)
                done=true
                break
            if m.distance>=m.cfg.maximum_range-.0001:
                done=true
                break
        if done:
            effects.retire(m)
            flights.remove_at(k)
        else:
            m.model.global_transform=Transform3D(Basis.looking_at(m.dir,Vector3.UP)*Basis(Vector3.UP,PI/2),m.pos)
            effects.trail(field,m,dt)
