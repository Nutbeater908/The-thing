extends RefCounted
# A shot in the assembly bay is a transaction on a disposable copy of Armor.
# The renderer may seek arbitrarily without advancing the committed simulation.
const Armor=preload("../combat/armor.gd")
const Trace=preload("../combat/piece_trace.gd")
const Catalog=preload("res://parts/catalog.tres")
const BAND=2.
var unit
var original
var current
var sample
var display
var surfaces=[]
var hidden=[]
var bounds=AABB()
var plates=[]
var weapon=Catalog.player_default
var proof=false
var meters=30.
var cumulative=false
var shots=0
var last={}
var forecast={}
var linger=0.
var rows=[]
var primary_count=0
var arrivals={}
var before={}
var before_stores={}
var elapsed=1.
var running=false
var marks=[]
var seen=0
var duration=1.5

func _init(model,bay):
    unit=model
    original=model.armor
    current=original.clean_copy()
    sample=original.clean_copy()
    display=original.clean_copy()
    unit.armor=display
    unit.analysis_view(true)
    var parts=[] if bay.has_method("refit_station") else bay.nodes.values()
    for part in parts:
        for child in part.get_children():
            if child.visible and not child.get_meta("ballistic",true):
                hidden.append(child)
                child.hide()
    for r in unit.ext:
        var ob=r[0]
        if not ob.is_visible_in_tree():continue
        var box=ob.get_aabb()
        if not unit.geometry.has(ob.mesh):unit.geometry[ob.mesh]=ob.mesh.generate_triangle_mesh()
        surfaces.append([ob,box,unit.geometry[ob.mesh],r[6]])
        var outside=ob.global_transform*box
        bounds=bounds.merge(outside) if bounds.has_volume() else outside
        if not r[4] in plates:plates.append(r[4])
    # Include the moving shell of a newly fitted part as its installation tween settles.
    bounds=bounds.grow(.25)

func close():
    heat(false)
    unit.highlight("",-2)
    unit.armor=original
    unit.analysis_view(false)
    for ob in hidden:ob.show()

func heat(active):
    unit.update_optics(current if cumulative else original)
    var ammo=weapon.cartridge(proof)
    for p in plates:
        p.set_shader_parameter("protection",active)
        p.set_shader_parameter("penetration",power())
        p.set_shader_parameter("bounce_cos",-1. if ammo.shaped_charge or ammo.high_explosive else cos(deg_to_rad(ammo.bounce_deg)))
        p.set_shader_parameter("explosive",ammo.high_explosive)
        p.set_shader_parameter("threshold_mm",BAND)
        p.set_shader_parameter("jet",Vector2(ammo.jet_length,ammo.jet_falloff) if ammo.shaped_charge else Vector2.ZERO)

func power():
    return current.penetration(meters,proof,weapon)

func cast(origin,dir):
    var h=Trace.cast(bounds,surfaces,origin,origin+dir*200.)
    if not h.is_empty():h.dir=dir
    return h

func at(camera,pixel):
    var d=camera.project_ray_normal(pixel)
    return cast(camera.project_ray_origin(pixel)+d*camera.near,d)

func copy_state(src,dst):
    dst.damage=src.damage.duplicate()
    dst.chambers=src.chambers.duplicate()
    dst.stores=src.stores.duplicate()
    dst.pod_rounds=src.pod_rounds.duplicate()
    dst.reserve=src.reserve

func clear():
    shots=0
    running=false
    current.reset()
    display.reset()
    sample.reset()
    last={}
    forecast={}
    rows=[]
    primary_count=0
    arrivals.clear()
    marks=[]
    seen=0
    elapsed=1.
    linger=0.
    unit.highlight("",-2)
    unit.update_damage()
    unit.update_optics(current)

# The live cursor and the last shot never share a result or a control state.
func preview(h):
    forecast={}
    if h.is_empty():return
    if cumulative:copy_state(current,sample)
    else:sample.reset()
    h.distance=meters
    if weapon.cartridge(proof).high_explosive:
        h=h.duplicate()
        h.blast_parts=surfaces
    forecast=sample.shoot(unit.root.global_transform,h,h.dir,proof,weapon)

func fire(h):
    if h.is_empty():return false
    before=current.damage.duplicate() if cumulative else {}
    before_stores=(current.stores if cumulative else original.stores).duplicate()
    preview(h)
    last=forecast
    forecast={}
    last.source=weapon.short_name
    var frame=unit.root.global_transform
    var normal=(frame.basis.inverse()*h.normal).normalized()
    if h.piece=="Welded":
        for p in sample.cfg.plates:
            if p.name==last.zone:
                normal=p.n
                break
    last.axis=normal if normal.dot(last.direction)<=0. else -normal
    rows=last.contacts.duplicate()
    if rows.is_empty() and not last.events.is_empty() and not last.events[0].has("kind"):
        var e=last.events[0]
        rows.append({"kind":"module","id":e.id,"point":last.entry,"feature":"",
            "label":last.zone,"before":e.residual,"after":last.left})
    # Secondary events have their own timing and branch from the impact.
    # They must never make the primary projectile curve between modules.
    primary_count=rows.size()
    for e in last.events:
        if e.get("kind","") not in ["fragment","blast"]:continue
        rows.append({"kind":e.kind,"id":e.id,"point":e.point,"feature":"",
            "label":sample.cfg.modules[e.id].label,"before":e.before,"after":e.after})
    marks=[0.,.22]
    arrivals.clear()
    for i in rows.size():
        marks.append(.22+.60*(i+1.)/maxi(1,rows.size()))
        if i>=primary_count:arrivals[rows[i].id]=marks.back()
    marks.append(1.)
    duration=1.05+minf(.95,.22*rows.size())
    copy_state(sample,current)
    if cumulative:unit.update_optics(current)
    shots=shots+1 if cumulative else 1
    replay()
    return true

func showing():
    return not last.is_empty() and (elapsed<1. or linger>0.)

func finish():
    running=false
    if not last.is_empty():seek(1.)
    linger=0.

func replay():
    if last.is_empty():return
    running=true
    seek(0.)

func step(direction):
    if last.is_empty():return
    running=false
    if direction>0:
        for value in marks:
            if value>elapsed+.0001:
                seek(value)
                return
    else:
        for i in range(marks.size()-1,-1,-1):
            if marks[i]<elapsed-.0001:
                seek(marks[i])
                return

func seek(t):
    if last.is_empty():return
    elapsed=clampf(t,0.,1.)
    if elapsed>=1.:running=false
    linger=.72
    seen=0
    display.damage=before.duplicate()
    display.chambers=current.chambers.duplicate()
    display.stores=before_stores.duplicate()
    display.reserve=current.reserve
    var flash=""
    for i in rows.size():
        if elapsed+.00001<marks[i+2]:break
        seen+=1
        var row=rows[i]
        if elapsed-marks[i+2]<.106:flash=row.id
        for e in last.events:
            if e.id!=row.id:continue
            display.damage[e.id]=e.after
            if display.store_parts.has(e.id) and display.broken(e.id):
                var slot=display.store_parts[e.id]
                display.stores[slot[0]] &= ~int(slot[1])
    if elapsed>=1.:
        display.damage=current.damage.duplicate()
        display.stores=current.stores.duplicate()
    for side in display.stores:display.chambers[side]=display.stores[side]!=0
    unit.update_damage()
    if unit.mode==2:unit.highlight(flash,-2)

func tick(dt):
    if running:
        seek(elapsed+dt/duration)
        return true
    if elapsed<1.:return false
    var changed=linger>0.
    linger=maxf(0.,linger-dt)
    if not current.main_power() and current.powered():
        current.tick(dt)
        display.reserve=current.reserve
        return true
    return changed

func end_point():
    if last.has("blast"):return last.entry
    if last.result=="跳弹":
        # The short reflected segment is visual only, with no secondary strike.
        return last.entry+last.direction.bounce(last.axis)*.52
    return last.get("segment_end",last.entry)

func origin():
    return last.entry-last.direction*.92

func progress_point():
    if elapsed<marks[1]:return origin().lerp(last.entry,elapsed/marks[1])
    var previous=last.entry
    for i in primary_count+1:
        var pt=end_point() if i==primary_count else rows[i].point
        if elapsed<=marks[i+2]:
            return previous.lerp(pt,inverse_lerp(marks[i+1],marks[i+2],elapsed))
        previous=pt
    return end_point()
