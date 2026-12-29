extends RefCounted

# Fictional game rules. One contact consumes the missile. A short, narrow
# damage trace can then cross the struck hull, never a second vehicle.
# No fragments or area damage are inferred by the replay.
static func resolve(armor,report:Dictionary,surface:Dictionary,ammo):
    var r:=report
    var jet:Dictionary=r.jet
    r.bounce_deg=90.
    if r.pen<=0.:
        r.result="超出射程"
        return
    if r.left<=0.:return
    if not r.has("optic"):jet.strength=r.left
    if not surface.has("end"):
        # A direct hit on an exterior module does not add an invented
        # path through the chassis behind it.
        if surface.id!="":
            r.result="击穿"
            armor.hurt_module(surface.id,r,severity(r.left,r.pen))
            r.events.back().point=r.entry
        else:r.result="构件贯穿"
        jet.stop="external"
        r.left=0.
        return
    var d:Vector3=r.direction
    var entry:Vector3=r.entry
    var gate:float=maxf(0.,surface.start)
    var reach:float=maxf(0.,ammo.jet_length)
    var extent:=minf(surface.end,reach if r.has("optic") else gate+reach)
    if extent<=gate:return
    var first:=entry+d*gate
    r.segment_end=entry+d*extent
    r.result="击穿"
    jet.stop="hull" if extent>=surface.end else "spent"
    if not r.has("optic"):jet.samples.append({"point":entry,"remaining":1.})
    var falloff:float=jet.strength*clampf(ammo.jet_falloff,0.,1.)/maxf(ammo.jet_length,.001)
    var travel:=0.
    for contact in armor.crossings(first,r.segment_end):
        if contact.id==r.get("optic",""):continue
        # Projection over the actual mesh order; clips the visible end to
        # the same location as the final damage event.
        var delta:float=maxf(0.,contact.distance-travel)
        if r.left<=delta*falloff and falloff>0.:break
        r.left=maxf(0.,r.left-delta*falloff)
        travel=contact.distance
        if r.has("optic"):contact.distance+=gate
        contact.before=r.left
        match contact.kind:
            "partition":
                r.left=maxf(0.,r.left-armor.cfg.mm[contact.id])
                r.path.append(contact.label+("截停" if r.left<=0. else "穿透"))
            "module":
                var cost:float=armor.resistance(contact.id)
                armor.hurt_module(contact.id,r,severity(r.left,r.pen))
                r.events.back().point=contact.point
                r.events.back().feature=contact.feature
                if contact.feature!="":r.path[-1]+="·"+contact.feature
                r.left=maxf(0.,r.left-cost)
        contact.after=r.left
        r.contacts.append(contact)
        jet.samples.append({"point":contact.point,"remaining":r.left/jet.strength})
        if r.left<=0.:
            jet.stop=contact.kind
            r.segment_end=contact.point
            break
    if r.left>0.:
        var rest:float=maxf(0.,extent-gate-travel)
        if falloff>0. and r.left<=rest*falloff:
            r.segment_end=first+d*(travel+r.left/falloff)
            jet.stop="spent"
            r.left=0.
        else:
            r.left=maxf(0.,r.left-rest*falloff)
        if jet.stop=="spent":r.left=0.
        jet.samples.append({"point":r.segment_end,"remaining":r.left/jet.strength})
    if r.contacts.is_empty():r.result="击穿空舱"
    elif r.path.is_empty():r.path.append(r.contacts[0].label+"接触")

static func severity(remaining:float,nominal:float)->int:
    # The old AP damage threshold is deliberately not consulted.
    if remaining>=nominal*.29:return 4
    if remaining>=nominal*.11:return 2
    return 1
