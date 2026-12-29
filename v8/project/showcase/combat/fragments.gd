extends RefCounted

# Local game rules shared by the live target, the inspection bench and replay.
# All report points belong to the struck frame. Only visibility tests use world space.
const Interior=preload("interior.gd")
const Trace=preload("piece_trace.gd")
const STEP=2.39996323
const MAX_EMPTY_PATHS=4

static func _available(armor,id:String)->bool:
    if id=="" or not armor.cfg.modules.has(id) or armor.broken(id):return false
    if armor.store_parts.has(id):
        var slot:Array=armor.store_parts[id]
        if (int(armor.stores[slot[0]]) & int(slot[1]))==0:return false
    return true

static func _hurt(armor,r:Dictionary,id:String,amount:int,kind:String,point:Vector3)->bool:
    if amount<=0 or not _available(armor,id):return false
    for event in r.events:
        if event.id==id:return false
    armor.hurt_module(id,r,amount)
    r.events.back().point=point
    r.events.back().kind=kind
    r.path[-1]=("破片·" if kind=="fragment" else "爆风·")+r.path[-1]
    return true

# Draw a small, repeatable fan even on an empty hit. A damaged module still
# screens the next one. Never feed these contacts back into the main ray.
static func spall(armor,r:Dictionary,gate:Vector3,ammo):
    var count:=clampi(ammo.fragment_count,0,32)
    var reach:float=ammo.fragment_reach
    if ammo.shaped_charge:
        var exposed:=gate.distance_to(r.entry) if r.has("optic") else 0.
        reach=minf(reach,ammo.jet_length-exposed)
    if count==0 or reach<=.003:return
    # A marginal penetration produces few strong paths. Peripheral fragments
    # can wound a pilot, but cannot each disable a fresh one outright.
    var margin:=clampf((r.pen-r.required)/maxf(r.pen,.01),0.,1.)
    var strong:=maxi(2 if ammo.shaped_charge else 1,roundi(count*minf(.4,margin)))
    var d:Vector3=r.direction
    var x:=d.cross(Vector3.UP if absf(d.y)<.9 else Vector3.RIGHT).normalized()
    var y:=d.cross(x)
    var spread:=tan(deg_to_rad(clampf(ammo.fragment_spread_deg,0.,75.)))
    var start:=gate+d*.0005
    var hits:=0
    var empty:=0
    for i in count:
        var offset:=sqrt((i+.5)/count)*spread
        if ammo.high_explosive and i==0:offset=0.
        # Give the central pair equal spread on opposite sides of the axis.
        # Other paths continue outwards in a repeatable low-discrepancy fan.
        var phase:=i*STEP
        if ammo.shaped_charge and i<2:
            phase=-PI*.25+i*PI
            offset=spread/sqrt(count)
        var v:Vector3=(d+offset*(x*cos(phase)+y*sin(phase))).normalized()
        var cell:Dictionary=armor.envelope(start,v)
        if cell.is_empty() or cell.start>.001:continue
        var stop:Vector3=start+v*minf(reach,cell.end)
        var id:=""
        var barrier:=""
        var damaged:=false
        for hit in armor.crossings(start,stop):
            if hit.kind=="structure" or hit.id in Interior.OPTICS:continue
            stop=hit.point
            if hit.kind=="partition":barrier=hit.id
            else:
                id=hit.id
                var power:int=ammo.fragment_damage if i<strong else 1
                damaged=_hurt(armor,r,id,power,"fragment",stop)
            break
        if i==0 and ammo.high_explosive:r.segment_end=stop
        if damaged or empty<MAX_EMPTY_PATHS:
            r.fragments.append({"start":gate,"end":stop,"kind":"fragment","id":id,
                "barrier":barrier,"damaged":damaged})
        if damaged:
            hits+=1
            if hits>=ammo.fragment_limit:break
        else:empty+=1

# A leg has one actuator per side in this damage model. A lower limb can
# transmit limited blast damage to it. The usual shell path is unchanged.
static func _id(piece:String)->String:
    if piece.begins_with("L_") or piece.begins_with("R_"):return piece.left(1)
    if piece=="GUN_R":return "GUN"
    if piece=="BELT_R":return "BELT"
    return piece if Trace.weapon_part(piece) else ""

static func _impact(armor,r:Dictionary,ammo,s:Dictionary,piece:String,at:Vector3)->bool:
    var id:=str(s.get("id",""))
    if id=="":id=_id(piece)
    var radius:float=ammo.blast_radius
    var distance:float=at.distance_to(r.blast.origin)
    if distance>radius or r.pen<=armor.cfg.mm[s.zone]:return false
    var scale:=clampf((r.pen-armor.cfg.mm[s.zone])/(r.pen*.5),0.,1.)
    var amount:=roundi(maxf(1.,ammo.blast_damage*scale)*(1.-distance/maxf(radius,.001)))
    if s.zone.begins_with("leg"):amount=mini(2,amount)
    if not _hurt(armor,r,id,amount,"blast",at):return false
    if distance>.001:
        r.fragments.append({"start":r.blast.origin,"end":at,"id":id,"kind":"blast","damaged":true})
    return true

# Group the many meshes of each moving weapon/leg before casting. Sample the
# two nearest distinct parts, not every belt link. A point is only a candidate,
# never a hit until the real surface is visible from the burst.
static func _offer(groups:Dictionary,id:String,at:Vector3,origin:Vector3,unit:float):
    if not groups.has(id):groups[id]=[]
    var group:Array=groups[id]
    var sq:=at.distance_squared_to(origin)
    for i in group.size():
        if sq<group[i].sq:
            group.insert(i,{"at":at,"sq":sq})
            if group.size()>2:group.resize(2)
            return
        if at.distance_squared_to(group[i].at)<.01*unit*unit:return
    if group.size()<2:group.append({"at":at,"sq":sq})

static func burst(armor,r:Dictionary,frame:Transform3D,origin:Vector3,parts:Array,ammo,
        clear_path:Callable,normal:=Vector3.ZERO,piece:="",surface:Dictionary={}):
    var inv:=frame.affine_inverse()
    var radius:float=ammo.blast_radius
    r.blast={"origin":inv*origin,"radius":radius,"piece":piece}
    if not surface.is_empty():_impact(armor,r,ammo,surface,piece,r.entry)
    if parts.is_empty() or radius<=0. or r.events.size()>=ammo.blast_limit:return
    var direct:String=r.events[0].id if not r.events.is_empty() else ""
    # The inspection hall scales the whole rig. Sample lengths are local
    # metres, even though scene ray casts and clearance use world coordinates.
    var unit:=frame.basis.x.length()
    var world_radius:=radius*unit
    var probe:=origin+normal.normalized()*(.012*unit)
    var bounds:=AABB(probe-Vector3.ONE*world_radius,Vector3.ONE*(world_radius*2.))
    var groups:={}
    for row in parts:
        var tag:=Trace.piece(row)
        var id:=_id(tag)
        if id=="" or id==direct or not _available(armor,id):continue
        var ob:MeshInstance3D=row[0]
        if not ob.visible and tag in Trace.STORED:continue
        var box:AABB=row[1]
        var xf:=ob.global_transform
        var local:=xf.affine_inverse()*probe
        var near:=local.clamp(box.position,box.end)
        if (xf*near).distance_squared_to(origin)>world_radius*world_radius:continue
        _offer(groups,id,xf*near.lerp(box.get_center(),.25),origin,unit)
        if box.get_longest_axis_size()>.5:_offer(groups,id,xf*box.get_center(),origin,unit)
    for id in Interior.OPTICS:
        if id==direct or not _available(armor,id):continue
        var at:Vector3=frame*armor.art.meshes[id].get_aabb().get_center()
        if at.distance_to(origin)<=world_radius:_offer(groups,id,at,origin,unit)
    var exposed:=[]
    for id in groups:
        for option in groups[id]:
            var dir:Vector3=probe.direction_to(option.at)
            if dir.is_zero_approx():continue
            var hit:=Trace.cast(bounds,parts,probe,option.at+dir*(.04*unit))
            if hit.is_empty():continue
            var pos:Vector3=inv*hit.point
            var s:Dictionary=armor.surface_hit(hit.piece,pos,(inv.basis*dir).normalized(),
                    (inv.basis*hit.normal).normalized())
            var target:String=s.get("id","")
            if target=="":target=_id(hit.piece)
            if target!=id:continue
            if clear_path.is_valid() and not clear_path.call(probe,hit.point):continue
            exposed.append({"pos":pos,"s":s,"piece":hit.piece,"distance":origin.distance_to(hit.point)})
            break
    exposed.sort_custom(func(a,b):return a.distance<b.distance)
    for item in exposed:
        if _impact(armor,r,ammo,item.s,item.piece,item.pos) and r.events.size()>=ammo.blast_limit:break
