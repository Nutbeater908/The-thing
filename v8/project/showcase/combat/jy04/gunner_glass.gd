extends RefCounted
## Optical reticle for the shared cabin sight. Drawing reads the live field
## solutions only. The two stations do not share a muzzle or a ballistic zero.
const Symbols=preload("symbols.gd")
const INK:=Color("171913eb")
const EDGE:=Color("fbf5d781")
const AMBER:=Color("ffc572")
const BONE:=Color("dedabb")
const SIGNAL:=Color("a1ead0")
const ALERT:=Color("ff7960")
# Use the 810-unit reference height to scale glyphs directly. Scaling the
# already rasterised canvas would blur the numbers in narrower windows.
const REFERENCE_RADIUS:=405.
static var lens:GradientTexture2D

static func _glass(w,radius:float):
    # A circular aperture uses square UVs. Fill the two remaining strips
    # separately so ultrawide windows do not stretch or crop the lens.
    if not lens:
        lens=GradientTexture2D.new()
        lens.width=768
        lens.height=768
        lens.fill=GradientTexture2D.FILL_RADIAL
        lens.fill_from=Vector2(.5,.5)
        lens.fill_to=Vector2(1.,.5)
        lens.gradient=Gradient.new()
        lens.gradient.offsets=PackedFloat32Array([0.,.38,.72,.86,.921,.946,.950,.954,.961,.965,1.])
        lens.gradient.colors=PackedColorArray([Color("938c3700"),Color("928c3a08"),Color("282b1516"),
            Color("171b1132"),Color("11160faa"),Color("090b08ec"),Color("4d4b3afb"),
            Color("131511ff"),Color("23231dff"),Color("0a0c0aff"),Color("060706ff")])
    var margin:Vector2=w.center-Vector2.ONE*radius
    var side:=Vector2.ONE*(radius*2.)
    var shade:=Color("060706")
    # Cover subpixel edges underneath the opaque rim.
    if margin.x>0.:
        w.draw_rect(Rect2(0.,0.,margin.x+1.,side.y),shade)
        w.draw_rect(Rect2(margin.x+side.x-1.,0.,margin.x+1.,side.y),shade)
    elif margin.y>0.:
        w.draw_rect(Rect2(0.,0.,side.x,margin.y+1.),shade)
        w.draw_rect(Rect2(0.,margin.y+side.y-1.,side.x,margin.y+1.),shade)
    w.draw_texture_rect(lens,Rect2(margin,side),false)

static func _line(w,p:Vector2,q:Vector2,width:=1.):
    w.draw_line(p+Vector2(.55,.6),q+Vector2(.55,.6),EDGE,width+.54,true)
    w.draw_line(p,q,INK,width,true)

static func _engrave(w,p:Vector2,s:String,points:=12):
    var font:Font=w.digits
    p.x-=font.get_string_size(preload("res://content/words.gd").display(s),HORIZONTAL_ALIGNMENT_LEFT,-1,points).x*.5
    w.draw_string(font,(p+Vector2.ONE).round(),preload("res://content/words.gd").display(s),HORIZONTAL_ALIGNMENT_LEFT,-1,points,EDGE)
    w.draw_string(font,p.round(),preload("res://content/words.gd").display(s),HORIZONTAL_ALIGNMENT_LEFT,-1,points,INK)

static func _graticule(w,radius:float):
    var o:Vector2=w.center
    var u:=radius/REFERENCE_RADIUS
    # Camera3D keeps vertical FOV. The aperture limits scale length only,
    # never the focal length used to place the milliradian ticks.
    var f:=o.y/tan(deg_to_rad(w.cam.fov)*.5)
    var width:=radius*.87
    var count:=floori(atan(width/f)*1000.)
    var inner:=radius*.065
    for hand in [-1.,1.]:
        var axis:=Vector2(hand,0.)
        _line(w,o+axis*inner,o+axis*width,u)
        _line(w,o+axis*width,o+axis*(radius*.92),2.5*u)
        for i in range(2,count+1,2):
            var dx:=f*tan(.001*i)
            if dx<inner+3.:continue
            var t:=(10. if i%20==0 else (6. if i%10==0 else 2.5))*u
            var mark:=o+axis*dx
            _line(w,mark+Vector2.UP*t,mark+Vector2.DOWN*t*.42,.9*u)
            if i%20==0:_engrave(w,mark+Vector2(0,-15.)*u,str(i),roundi(12*u))
    var length:=radius*.47
    _line(w,o+Vector2.DOWN*inner,o+Vector2.DOWN*length,u)
    for i in range(2,floori(atan(length/f)*1000.)+1,2):
        var dy:=f*tan(.001*i)
        if dy<inner+3.:continue
        var tip:=o+Vector2.DOWN*dy
        var bar:=Vector2(11. if i%20==0 else (6. if i%10==0 else 2.5),0.)*u
        _line(w,tip-bar,tip+bar,.9*u)
        if i%20==0:_engrave(w,tip+Vector2(23.,4.)*u,str(i),roundi(12*u))
    # The chevron tip is the optical centre. No line crosses the target.
    for hand in [-1.,1.]:
        _line(w,o+Vector2(hand*.4,0.)*u,o+Vector2(6.*hand,7.)*u,1.55*u)

static func _bearing(w,aperture:float):
    var o:Vector2=w.center
    var u:=aperture/REFERENCE_RADIUS
    var middle:=o+Vector2.UP*aperture*.725
    var radius:=aperture*.38
    var heading:float=w.rig.cabin_heading()
    var delta:=angle_difference(w.site.gaze,heading)
    var travel:=angle_difference(w.site.gaze,w.rig.heading)
    var scale:=radius/30.
    for i in range(-30,31,5):
        var base:=middle+Vector2(float(i)*scale,0.)
        var n:=10. if i==0 else (6. if i%10==0 else 3.)
        _line(w,base,base+Vector2.UP*n*u,u)
        if i%10==0 and i!=0:_engrave(w,base+Vector2(0,-11)*u,str(absi(i)),roundi(12*u))
    var seat:=middle+Vector2(clampf(rad_to_deg(delta),-30.,30.)*scale,7.*u)
    var foot:=middle+Vector2(clampf(rad_to_deg(travel),-30.,30.)*scale,18.*u)
    w.tri(seat,Vector2.UP if absf(delta)<=PI/6. else Vector2(signf(delta),0.),4.8*u,AMBER)
    w.stroke(foot-Vector2(6,0)*u,foot+Vector2(6,0)*u,SIGNAL,1.35*u)
    w.text(middle-Vector2(0,16)*u,"%03d°"%posmod(roundi(w.heading(w.site.gaze)),360),roundi(16*u),BONE,1,true)
    if absf(delta)>PI/6.:
        var side:=signf(delta)
        w.text(seat+Vector2(34.*side,5.)*u,"%d°"%roundi(absf(rad_to_deg(delta))),roundi(14*u),AMBER,1,true)

static func _projection(w,g)->Vector3:
    var at:Vector3=g.impact.point
    # Outside the pad the old straight-line ray lacks the low-pressure
    # projectile's fall. Display its height at the observed range only.
    if g.cfg.is_pod() and not g.blocked and not g.impact.get("arc",false):
        var muzzle:Vector3=g.mount.muzzle()
        var travel:=minf(g.impact.distance,muzzle.distance_to(w.control.target_point))
        var seconds:float=travel/g.cfg.flight_speed
        at=muzzle+g.mount.line()*travel+Vector3.DOWN*(.5*g.cfg.flight_fall*seconds*seconds)
    return at

static func _witness(w,g,side:String,radius:float):
    if g.impact.is_empty():return
    var o:Vector2=w.center
    var hand:=-1. if side=="L" else 1.
    var at:=_projection(w,g)
    var tint:Color=ALERT if g.blocked or g.obscured else (AMBER if g.limited else SIGNAL)
    var offset:Vector2
    if w.cam.is_position_behind(at):
        var local:Vector3=w.cam.to_local(at)
        offset=Vector2(signf(local.x) if absf(local.x)>.001 else hand,0.)*o.x*2.
    else:offset=w.cam.unproject_position(at)-o
    # Constrain off-axis indicators to the usable disc. Keep the absolute
    # projection within it, with space for the heading and station strips.
    var u:=radius/REFERENCE_RADIUS
    var edge:=offset.length()/(radius*.845)
    edge=maxf(edge,offset.y/(radius*.52))
    edge=maxf(edge,-offset.y/(radius*.60))
    if edge>1.:
        var dir:=offset.normalized()
        var stagger:=Vector2(-dir.y,dir.x)*hand*10.*u if w.control.guns.size()>1 else Vector2.ZERO
        var arrow:=o+offset/edge+stagger
        w.tri(arrow,dir,5.*u,tint)
        w.text(arrow-dir*16.*u+Vector2(0,4)*u,side,roundi(12*u),tint,1,true)
        return
    var p:=o+offset
    var axis:=PI if hand<0. else 0.
    var r:=radius*.037
    # Short, opposed marks can coincide without painting over the optical tip.
    for i in [-1.,1.]:
        var middle:float=axis+i*.37
        if (offset+Vector2.from_angle(middle)*r).length()<8.*u:continue
        w.arc(p,r,middle-.25,middle+.25,tint,1.05*u)
    if offset.length()>r*1.35:
        var tick:=p+Vector2(hand*7.,0.)*u
        if tick.distance_to(o)>10.*u:
            w.stroke(tick,tick+Vector2(hand*7.,0.)*u,tint,u)
    if g.blocked or g.obscured:
        var tip:=p+Vector2(hand*(r+6.*u),0.)
        if tip.distance_to(o)>11.*u:
            w.stroke(tip-Vector2(3,3)*u,tip+Vector2(3,3)*u,tint,1.2*u)
            w.stroke(tip-Vector2(3,-3)*u,tip+Vector2(3,-3)*u,tint,1.2*u)

static func _station(w,side:String,live:bool,radius:float):
    if not w.control.guns.has(side):return
    var g=w.control.guns[side]
    var info:=Symbols.readout(g,w.rig.armor,side)
    if live and (not info.failed or info.state=="制导"):_witness(w,g,side,radius)
    var o:Vector2=w.center
    var hand:=-1. if side=="L" else 1.
    var u:=radius/REFERENCE_RADIUS
    var p:=o+Vector2(hand*.374,.614)*radius
    var label:String="T73 "+g.cfg.primary.label if g.cfg.is_pod() else g.cfg.short_name
    w.text(p+Vector2(-84,0)*u,side,roundi(18*u),AMBER,0,true)
    w.text(p+Vector2(-62,0)*u,label,roundi(16*u),BONE,0,true)
    w.text(p+Vector2(82,0)*u,info.ammo,roundi(18*u),info.hue,2,true)
    var step:=p+Vector2(-82.,16.)*u
    w.stroke(step,step+Vector2(98.,0.)*u,Color("404538"),2.*u)
    if info.ready>.001:w.stroke(step,step+Vector2(98.*info.ready,0.)*u,info.hue,1.5*u)
    w.text(p+Vector2(82.,21.)*u,info.state,roundi(14*u),info.hue,2)

static func draw(w,power:int):
    var o:Vector2=w.center
    var radius:=minf(o.x,o.y)
    if radius<=0.:return
    _glass(w,radius)
    var u:=radius/REFERENCE_RADIUS
    _graticule(w,radius)
    var broken:bool=w.rig.armor!=null and w.rig.armor.broken("OPT")
    var free:bool=w.control.look.free or w.control.look.returning
    var label:=o+Vector2.DOWN*radius*.725
    if broken:
        w.text(label,"观瞄失效",roundi(16*u),ALERT,1)
        return
    _bearing(w,radius)
    for side in ["L","R"]:_station(w,side,not free,radius)
    var metres:="—"
    if w.control.aim.get("hit",false):
        metres="%d m"%roundi(w.rig.global_position.distance_to(w.control.aim.point))
    w.text(label,metres,roundi(21*u),SIGNAL,1,true)
    w.text(label+Vector2(0,22)*u,"自由观察" if free else "×%d"%power,roundi(16*u),AMBER,1,not free)
