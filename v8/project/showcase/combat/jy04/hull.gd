extends RefCounted
## A single, precomputed orthographic atlas shared by the CRT and the HUD.
## Mesh source and repeatable bake: tests/jy04_cutaway.gd. +X right, -Y forward.
const ATLAS:Texture2D=preload("cutaway.res")
const Drum=preload("../pod_flight.gd")
const FAULT:=Color(1.23,.38,.24)
const HURT:=Color(1.25,.925,.27)
const Lamps=preload("telltales.gd")
const GREEN:=Color(.65,1.19,.76)
const TRACK:=Color(.41,.85,.55)
const IDS:=["BAT","BUS","GEN","ENG","FUEL","MAG","FEED","HUMAN","OPT_UP","OPT_LOW","RAD"]
const BRIGHTNESS:=[.87,.87,1.,1.,.84,1.04,1.05,1.30,1.12,1.12,.93]
static var areas:Dictionary=ATLAS.get_meta("regions")
static var extent:Dictionary=ATLAS.get_meta("bounds")
static var bands:=PackedVector2Array()

static func layer(w,key:String,tone:Color,shift:=Vector2.ZERO,stretch:=Vector2.ONE):
    var dst:Rect2=extent[key]
    dst.position=dst.position*stretch+shift
    dst.size*=stretch
    w.draw_texture_rect_region(ATLAS,dst,areas[key],tone)

static func shade(a,id:String,ink:Color)->Color:
    if not a or a.damage.get(id,0)==0:return ink
    return FAULT if a.broken(id) else HURT

# Project live pivots onto the same ground plane used for the upper works.
# The table of offsets is measured in the original atlas (metres, starboard
# leg), never used as a stance. Mixed legs are located by their actual pins.
const ANKLE_PINS:=[Vector2(.831009,.116684),Vector2(.893997,.072006)]
const HIP_PINS:=[Vector2(.831009,.021973),Vector2(.893997,.003006)]

static func pin(u,key:String)->Vector2:
    var delta:Vector3=u.members[key].global_position-u.frame.global_position
    var horizontal:=delta.rotated(Vector3.UP,u.heading)
    return Vector2(horizontal.z,-horizontal.x)

static func legs(w,u,body:String,p:Vector2,base:float,unit:float):
    w.draw_set_transform(p,base,Vector2.ONE*unit)
    layer(w,body+"BEAM",TRACK)
    for i in 2:
        var leg:=int(u._t2_leg[i])
        var key:="T2_" if leg else "M1_"
        var id:="R" if i==0 else "L"
        var side:=id+"_"
        var scale:=Vector2(1. if i==0 else -1.,1.)*unit
        var tone:=shade(u.armor,id,TRACK)
        var heel:=pin(u,side+"Foot")
        var hip:=pin(u,side+"Link")
        var knee:=pin(u,side+"Case")
        w.draw_set_transform(p,base,Vector2.ONE*unit)
        w.draw_line(hip,knee,Color(tone,.52),.19,true)
        w.draw_line(knee,heel,Color(tone,.71),.12,true)
        w.draw_set_transform(p+heel.rotated(base)*unit,base+angle_difference(u.heading,u.angles[i]),scale)
        layer(w,key+"PAD",Color(tone,.46 if u.lifts[i]>.02 else .91),-ANKLE_PINS[leg])
        w.draw_set_transform(p+hip.rotated(base)*unit,base+u.spin[i],scale)
        layer(w,key+"STRUT",tone,-HIP_PINS[leg])

static func instrument(w,u,gun,p:Vector2,radius:float,base:float):
    var a=u.armor
    var heavy:bool=u.bearing!=null
    var body:="T2_" if heavy else "M1_"
    var turret:=base+angle_difference(u.heading,u.cabin_heading())
    var unit:=radius*(.249 if heavy else .307)
    Lamps.face(w,p,radius,a)
    legs(w,u,body,p,base,unit)
    w.draw_set_transform(p,turret,Vector2.ONE*unit)
    layer(w,body+"SHELL",Color(GREEN,.81))
    layer(w,body+"SPINE",Color(GREEN,.58))
    var belt:bool=a.cfg.modules.has("MAG") if a else false
    if not a:
        for g in gun.guns.values():
            if not g.cfg.is_pod() and not g.cfg.is_missile():belt=true
    for i in IDS.size():
        var id:String=IDS[i]
        if not belt and id in ["MAG","FEED"]:continue
        var light:float=BRIGHTNESS[i]
        var tone:=shade(a,id,GREEN*Color(light,light,light))
        var shift:=Vector2.ZERO
        var stretch:=Vector2.ONE
        # Fold up the roof cooler and the upper prism to reveal the
        # machinery and operator that would otherwise lie behind them.
        match id:
            "RAD":
                stretch.y=.56
                shift.y=1.04 if heavy else .61
            "OPT_UP":
                shift.y=-.37 if heavy else -.32
            "FEED":
                if heavy:stretch.y=.46
            "HUMAN":
                shift.y=.04
        layer(w,body+id,tone,shift,stretch)
    for hand in gun.guns:
        var g=gun.guns[hand]
        var m=g.mount
        if not m:continue
        var left:bool=hand=="L"
        var gun_id:="GUN_L" if left else "GUN"
        var feed_id:="BELT_L" if left else "BELT"
        var hand_sign:=-1. if left else 1.
        var tone:=shade(a,gun_id,GREEN)
        var hatch:=shade(a,feed_id,GREEN)
        var hinge:=Vector2((1.549 if heavy else 1.094)*hand_sign,-.551 if heavy else -.331)
        var axis:=p+hinge.rotated(turret)*unit
        var yaw:=turret+deg_to_rad(m.yaw_deg)
        var carrier:=Vector2(hand_sign*unit,radius*.118)
        w.draw_set_transform(axis,yaw,carrier)
        if m.t73_mode:
            layer(w,"GUN",tone)
            layer(w,"POD",hatch)
            var filled:=Drum.rounds(g)
            for j in g.cfg.round_count:
                var y:float=.63+.145*j
                w.draw_line(Vector2(.25,y),Vector2(.58,y),hatch if j<filled else Color("132324"),.071)
        elif m.missile_mode:
            layer(w,"CAGE",tone)
            for j in 2:
                var round_tone:=shade(a,gun_id+"_M"+str(j),GREEN)
                if (m.store_mask & (1<<j))==0 and round_tone!=FAULT:continue
                layer(w,"STORE",round_tone,Vector2(.025+.29*j,-.45),Vector2(.52,1.47))
        else:
            layer(w,"BODY",tone)
            layer(w,"BELT",hatch)
    # The C-shaped base tick and amber azimuth stay inside the annulus.
    w.draw_set_transform(Vector2.ZERO)
    var fore:=Vector2.UP.rotated(base)
    var sight:=Vector2.UP.rotated(turret)
    var tab:=p+fore*radius*.686
    var glyph:=fore*radius*.039
    w.draw_line(tab-glyph+glyph.orthogonal(),tab,GREEN,maxf(1.4,radius*.021),true)
    w.draw_line(tab-glyph-glyph.orthogonal(),tab,GREEN,maxf(1.4,radius*.021),true)
    if heavy:
        w.draw_line(p+sight*(radius*.692),p+sight*(radius*.766),Color("ffce7d"),maxf(1.5,radius*.022),true)
    if bands.is_empty():
        for i in range(-24,25):
            var y:=i*.028
            var width:=sqrt(.49-y*y)
            bands.append(Vector2(-width,y))
            bands.append(Vector2(width,y))
    w.draw_set_transform(p,0.,Vector2.ONE*radius)
    w.draw_multiline(bands,Color("020c0730"),.008,true)
    w.draw_set_transform(Vector2.ZERO)

# The original entry point remains usable by standalone display checks.
static func render(w,u,gun,p:Vector2,k:float,base:float,_crt:bool):
    instrument(w,u,gun,p,k*106.,base)
