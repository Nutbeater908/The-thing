extends RefCounted


# Each gun owns its pose, impulse, clock, and random stream. Only the operator differs.
static func reset(g):
    g.angle=Vector2.ZERO
    g.kick=Vector2.ZERO
    g.impulse=Vector2.ZERO
    g.bloom=0.
    g.due=g.clock
    g.last=g.clock-10.
    g.shots=0
    g.blocked=false
    g.limited=false

static func spread(g)->float:
    var drive=g.rig.cfg
    var v:Vector3=g.rig.global_basis.inverse()*g.rig.drive
    var rate:=Vector2(v.x/(drive.forward if v.x>=0. else drive.reverse),v.z/drive.strafe).length()
    return g.cfg.base_cone+g.cfg.move_cone*minf(1.,rate)+g.bloom

static func recover(g,dt:float):
    var c=g.cfg
    var e:=exp(-dt/c.impulse_tau)
    var ret:=exp(-dt/c.recenter_tau)
    var denom:float=1./c.impulse_tau-1./c.recenter_tau
    g.kick=(g.kick*ret+g.impulse*((ret-e)/denom if absf(denom)>.00001 else dt*ret)).limit_length(c.max_kick)
    g.impulse*=e
    var period:=minf(dt,maxf(0.,g.clock-g.last-c.recovery_delay))
    g.bloom=move_toward(g.bloom,0.,c.max_bloom*period/c.recovery_time)
    g.cone=spread(g)

static func limit(c,v:Vector2,side:String="R")->Vector2:
    if side=="L":return v.clamp(Vector2(-c.outward,-c.depression),Vector2(c.inward,c.elevation))
    return v.clamp(Vector2(-c.inward,-c.depression),Vector2(c.outward,c.elevation))

static func slew(g,need:Vector2,dt:float,snap:=false):
    var req:=limit(g.cfg,need,g.side)
    g.limited=need.distance_to(req)>.04
    g.angle=Vector2(move_toward(g.angle.x,req.x,g.cfg.yaw_rate*dt),move_toward(g.angle.y,req.y,g.cfg.pitch_rate*dt))
    if snap:g.angle=req

static func pose(g,shooter:int)->Dictionary:
    var m=g.mount
    var a:=limit(g.cfg,g.angle+g.kick,g.side)
    m.pose(a.x,a.y,clampf((g.clock-g.last)*g.cfg.rpm/60.,0.,1.))
    var p:Vector3=m.breech()
    var d:Vector3=m.line()
    var plug:Dictionary=g.field.ray(p,d,p.distance_to(m.muzzle())+.04,shooter)
    if not plug.hit:
        var start:Vector3=g.rig.global_position
        start.y=p.y
        var join:=p-start
        plug=g.field.ray(start,join.normalized(),join.length(),shooter)
    g.blocked=plug.hit
    return plug

# Keep a minimum reference plane for aiming. Long-range rounds extend the combat ray.
static func trace_length(g) -> float:
    if not g.cfg or not g.field.duel:return 240.
    return maxf(240.,g.cfg.effective_range(g.field.proof))

static func fire(g,shooter:int,instant:=true)->Dictionary:
    var m=g.mount
    var c=g.cfg
    var theta:float=g.rng.randf_range(0.,TAU)
    var side:Vector3=m.carriage.global_basis.y*cos(theta)+m.carriage.global_basis.z*sin(theta)
    var dir:Vector3=(m.line()+side*tan(deg_to_rad(g.cone))*sqrt(g.rng.randf())).normalized()
    var hit:Dictionary=g.field.ray(m.muzzle(),dir,trace_length(g),shooter) if instant else {"hit":false}
    hit.dir=dir
    hit.start=m.muzzle()
    hit.source=shooter
    # The shot must keep its original ammunition across seat and weapon changes.
    hit.source_side=g.side
    hit.source_pair=g.paired
    hit.weapon_cfg=c
    hit.proof=g.field.proof
    g.last=g.clock
    g.shots+=1
    g.bloom=minf(c.max_bloom,g.bloom+c.bloom_per_round)
    g.impulse+=Vector2(g.rng.randf_range(-c.kick_right,c.kick_right),g.rng.randf_range(0.,c.kick_up)*(1. if g.rng.randf()<c.upward_chance else -1.))
    return hit
