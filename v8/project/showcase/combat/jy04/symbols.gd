extends RefCounted
## Two optical masks. All sizes are design pixels. Ballistics, locomotion
## and spotting are read-only; the ring always uses the projected gun ray.
const INK:=Color("0b151bea")
const LIME:=Color("9efdaa")
const MINT:=Color("98ffe7")
const SKY:=Color("70dafa")
const RED:=Color("ff8062")
const GOLD:=Color("ffcd6e")
const MILK:=Color("fcf6dc")

static func paint(w,p:Vector2,id:int,s:float,alternate:bool,crt:=false):
    # id 0 section, 1 ally, 2 hostile. Unique silhouette as well as colour.
    var c:Color=[MINT,SKY,RED][id]
    if crt:c=[Color("fcf6bd"),Color("d99c4c"),Color("ff8a51")][id]
    var points:PackedVector2Array
    if id==2:
        points=PackedVector2Array([Vector2(-1,-.7),Vector2(0,-1.42),Vector2(1,-.7),Vector2(0,.07),Vector2(-1,-.7)])
        if alternate:points=PackedVector2Array([Vector2(-.88,0),Vector2(0,-1.38),Vector2(.88,0),Vector2(-.88,0)])
    elif id==1:
        points=PackedVector2Array([Vector2(-1,-.8),Vector2(0,0),Vector2(1,-.8)])
        if alternate:points=PackedVector2Array([Vector2(-.78,-1.1),Vector2(-.78,0),Vector2(.78,0),Vector2(.78,-1.1)])
    else:
        points=PackedVector2Array([Vector2(-.82,-1.2),Vector2(-.82,-.48),Vector2(0,0),Vector2(.82,-.48),Vector2(.82,-1.2),Vector2(-.82,-1.2)])
    for i in points.size():points[i]=p+points[i]*s
    var width:=clampf(s*.245,1.,1.95)
    if id!=1:w.draw_colored_polygon(points,Color(INK,.76))
    w.draw_polyline(points,INK,width+1.85,true)
    w.draw_polyline(points,c,width,true)
    if id==2 and s>6.:w.draw_line(p+Vector2(-.44,-.7)*s,p+Vector2(.44,-.7)*s,c,width*.8,true)
    if id==0 and s>6.:w.draw_line(p+Vector2(-.65,-1.61)*s,p+Vector2(.65,-1.61)*s,c,width*.8,true)

const CLEAR:=7.
const INDEX:=15.
const HAIR:=.93

# A fixed three-post graticule remains visible with failed electrical optics.
# The central aperture and the approach from above stay completely clear.
static func _engrave(w,alt:bool):
    var o:Vector2=w.center
    var tone:=Color("d7f1bf") if w.in_cab() else MILK
    for sign_x in [-1.,1.]:
        var axis:=Vector2(sign_x,0.)
        w.stroke(o+axis*CLEAR,o+axis*(12. if alt else 11.),tone,HAIR)
    w.stroke(o+Vector2(0,CLEAR),o+Vector2(0,15.),tone,HAIR)
    if alt:
        w.stroke(o+Vector2(-2.,15.),o+Vector2(2.,15.),tone,HAIR)

static func sight(w,alternate:bool):
    if w.control.guns.size()==2:
        paired_sight(w,alternate)
        return
    _optics(w,alternate,false)

static func readout(g,a,side:String)->Dictionary:
    if g.cfg.is_missile():return _launcher(g,a,side)
    if g.cfg.is_pod():return _drum(g,a,side)
    # Obscured is a foreground warning. Only a barrel obstruction or a fault prevents firing.
    var failed:bool=a!=null and not a.can_fire(side)
    var reserve:bool=a!=null and not a.feed(side)
    var hue:=MINT
    var state:="自动"
    if reserve:
        hue=GOLD
        state="余 1"
    if g.limited:
        hue=GOLD
        state="到限"
    if g.obscured:
        hue=RED
        state="遮挡"
    if g.blocked:
        hue=RED
        state="受阻"
    if failed:
        hue=RED
        state="失效" if a.broken("GUN_L" if side=="L" else "GUN") else ("断供" if reserve else "停机")
    return {"failed":failed,"hue":hue,"state":state,"ammo":"×" if failed else ("1" if reserve else "∞"),
        "ready":0. if failed else clampf((g.clock-g.last)*g.cfg.rpm/60.,0.,1.)}

static func _drum(g,a,side:String)->Dictionary:
    var pod=preload("../pod_flight.gd")
    var count:int=pod.rounds(g)
    var faulty:bool=pod.failed(g)
    var jam:bool=a!=null and not a.feed(side) and not a.chambers.get(side,false)
    var delay:=maxf(0.,g.due-g.clock)
    var progress:=clampf(1.-delay*g.cfg.rpm/60.,0.,1.)
    var hue:=MINT
    var state:="就绪"
    if count==0:
        state="弹尽"
        hue=GOLD
    elif faulty or jam:
        state="失效" if faulty else "断供"
        hue=RED
    elif delay>.001:
        state="%.1fs"%delay
        hue=GOLD
    elif g.blocked:
        state="受阻"
        hue=RED
    elif g.obscured and g.impact.get("arc",false):
        state="遮挡"
        hue=RED
    elif g.limited:
        state="到限"
        hue=GOLD
    return {"hue":hue,"state":state,"ammo":str(count),"ready":progress if count>0 and not (jam or faulty) else 0.,"failed":faulty or count==0 or jam}

static func _launcher(g,a,side:String)->Dictionary:
    var mask:int=g.mount.store_mask
    var count:=(mask & 1)+((mask >> 1) & 1)
    var active:String=g.field.guidance.status(g)
    var failed:bool=count==0 or (a!=null and not a.can_fire(side))
    var delay:float=g.due-g.clock
    var ready:=clampf(1.-delay*g.cfg.rpm/60.,0.,1.)
    var hue:=MINT
    var state:="就绪"
    # Keep the link visible while the last round is in flight.
    if active=="制导" or active=="失导":
        state=active
        hue=SKY if active=="制导" else RED
    elif count==0:
        state="空架"
        hue=GOLD
    elif failed:
        state="失效" if a.broken("GUN_L" if side=="L" else "GUN") else ("观瞄" if a.broken("OPT") else "停机")
        hue=RED
    elif active=="占用":
        state=active
        hue=GOLD
    elif g.blocked:
        state="受阻"
        hue=RED
    elif delay>1e-7:
        state="未就绪"
        hue=GOLD
    elif g.obscured:
        state="遮挡"
        hue=RED
    elif g.limited:
        state="到限"
        hue=GOLD
    if failed or active!="" or g.blocked:ready=0.
    return {"failed":failed,"hue":hue,"state":state,"ammo":str(count),"ready":ready}

static func _color(g,scope:bool,failed:bool)->Color:
    if failed:return Color("9ea9a5")
    if g.obscured or g.blocked:return RED
    if g.limited:return GOLD
    if g.locked:return LIME if scope else MINT
    return MILK

static func _draw_half(w,g,side:String,p:Vector2,radius:float,free:bool,alternate:bool,station:String):
    var origin:Vector2=w.center
    var v:=p-origin
    var left:=side=="L"
    var sign_dir:=-1. if left else 1.
    var failed:bool=w.rig.armor!=null and not w.rig.armor.can_fire(station)
    if "mount" in g and g.mount.t73_mode:
        failed=preload("../pod_flight.gd").failed(g) or preload("../pod_flight.gd").rounds(g)==0
    if "mount" in g and g.mount.missile_mode:
        failed=g.field.guidance.status(g)!="制导" and (failed or g.mount.store_mask==0)
    var color:=_color(g,w.in_cab(),failed)
    var lo:=origin-Vector2(56.,86.)
    var hi:=origin-Vector2(56.,w.size.y-w.instruments.base.y+46. if w.in_cab() and w.instruments else 90.)
    var edge:=maxf(absf(v.x)/maxf(1.,lo.x),absf(v.y)/maxf(1.,lo.y if v.y<0. else hi.y))
    if edge>1.:
        if side==station:
            var end:=origin+v/edge
            w.tri(end,v.normalized(),6.,color)
            if w.control.guns.size()>1:w.text(end-v.normalized()*15.+Vector2(0.,4.),side,12,color,1,true)
        return
    # Short witness sectors stay centred on the physical gun ray. Exclude
    # segments passing through the reticle while a gun slews past the sight.
    var sweep:=.58 if alternate else .47
    var axis:=PI if left else 0.
    var count:=6 if failed else 2
    var gap:=.048 if failed else .092
    var head:=wrapf((-v).angle()-axis,-PI,PI)+axis
    var cut:=not free and absf(v.length()-radius)<CLEAR
    var guard:=asin(minf(1.,CLEAR/radius))
    for j in count:
        var a:=axis-sweep+2.*sweep*j/count+gap
        var b:=axis-sweep+2.*sweep*(j+1)/count-gap
        if cut and head+guard>a and head-guard<b:
            if head-guard>a:w.arc(p,radius,a,head-guard,color,HAIR)
            if head+guard<b:w.arc(p,radius,head+guard,b,color,HAIR)
        else:w.arc(p,radius,a,b,color,HAIR)
    if failed or g.blocked or g.obscured:
        var tick:=p+Vector2(sign_dir*(radius+5.),0.)
        if not free and tick.distance_to(origin)<12.:return
        w.stroke(tick+Vector2(-2,3),tick+Vector2(2,-3),color,HAIR)
        if failed or g.blocked:w.stroke(tick+Vector2(-2,-3),tick+Vector2(2,3),color,HAIR)
    # A displaced barrel gets an independent index on its own half. Never
    # paint a dot at the point of impact, even while steering a missile.
    elif v.length()>10. or free:
        var u:=Vector2(sign_dir,0.)
        if free or (p+u*8.).distance_to(origin)>10.:
            w.stroke(p+u*5.,p+u*10.,color,HAIR)

static func paired_sight(w,alternate:bool):
    _optics(w,alternate,true)

static func _optics(w,alternate:bool,paired:bool):
    var c=w.control
    var o:Vector2=w.center
    var cam:Camera3D=w.cam
    var free:bool=c.look.free or c.look.returning
    var intact:bool=not w.rig.armor or not w.rig.armor.broken("OPT")
    var scale:=o.y/tan(deg_to_rad(cam.fov)*.5)
    var radius:=INDEX
    if not free:_engrave(w,alternate)
    if c.guns.is_empty():return
    if intact:
        var points:Dictionary={}
        var radii:Dictionary={}
        var direction:=1. if angle_difference(w.site.gaze,w.rig.cabin_heading())>=0. else -1.
        for side in c.guns:
            var g=c.guns[side]
            if g.impact.is_empty():continue
            var hit:Vector3=g.impact.point
            if g.cfg.is_pod() and not g.blocked and not g.impact.get("arc",false):
                var muzzle:Vector3=g.mount.muzzle()
                var travel:float=minf(g.impact.distance,muzzle.distance_to(c.target_point))
                var seconds:float=travel/g.cfg.flight_speed
                hit=muzzle+g.mount.line()*travel+Vector3.DOWN*g.cfg.flight_fall*.5*seconds*seconds
            points[side]=o+Vector2(direction*w.size.x*2.,0.) if cam.is_position_behind(hit) else cam.unproject_position(hit)
            radii[side]=INDEX+tan(deg_to_rad(g.cone))*scale
            radius=maxf(radius,radii[side])
        # Shared range below and to one side, clear of the target's legs.
        var joined:bool=points.size()==2 and points.L.distance_to(points.R)<2.
        for side in ["L","R"]:
            var key:String=side if paired else c.side
            if not points.has(key):continue
            _draw_half(w,c.guns[key],side,points[key],radius if joined else radii[key],free,alternate,key)
        if not free and not c.aim.is_empty():
            var metres:float=w.rig.global_position.distance_to(c.aim.point)
            var far:=false
            # The pad's drum shows the same measured target range alone or
            # paired. Its reticle already projects the actual arc collision.
            var surveyed:bool=paired or c.impact.get("arc",false)
            if not surveyed:
                metres=c.impact.distance
                far=c.impact.hit and metres>c.cfg.effective_range(c.field.proof)
            var valid:bool=c.aim.hit if surveyed else c.impact.hit
            if valid:
                var offset:=Vector2(maxf(51.,radius+32.),24.)
                for point in points.values():
                    if point.distance_to(o+offset)<radius+24.:offset.x=-absf(offset.x)
                w.text(o+offset,"%d m"%roundi(metres),13,GOLD if far else MILK,1,true)
    if not paired and c.blocked:w.text(o+Vector2(0,72),"发射受阻" if c.cfg.is_missile() else "炮管受阻",15,RED,1)
    if w.f.feedback>.39 and not cam.is_position_behind(w.f.last_pos):
        var q:=cam.unproject_position(w.f.last_pos)
        for i in 4:
            var u:=Vector2.from_angle(i*PI*.5+PI*.25)
            if (q+u*(radius+7.)).distance_to(o)>10.:
                w.stroke(q+u*(radius+4.),q+u*(radius+9.),GOLD if w.f.last_dead else MILK,HAIR)

static func position_free(origin:Vector2,point:Vector2,prior:Array,min_sep:float,max_range:float)->Vector2:
    # Displace a crowded contact by the least possible distance. The map's
    # actual location stays marked with a tiny anchor in the caller.
    for r in [0.,1.,1.8,2.7,3.6]:
        for j in (1 if r==0. else 12):
            var at:Vector2=point+Vector2.from_angle(j*TAU/12.)*min_sep*r
            if at.distance_to(origin)>max_range:continue
            var ok:=true
            for other in prior:
                if at.distance_squared_to(other)<min_sep*min_sep:
                    ok=false
                    break
            if ok:return at
    return point
