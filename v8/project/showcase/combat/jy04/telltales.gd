extends RefCounted
## Twelve annunciators surround the common compass. Clockwise from optics
## at 12 o'clock, local left/right always describe the installed station.
const ATLAS:Texture2D=preload("annunciator.res")
const GROUPS:=[["OPT_UP","OPT_LOW","OPT"],["HUMAN"],["GUN","GUN_M0","GUN_M1"],["BELT"],
    ["R"],["RAD"],["ENG"],["GEN","BUS","BAT"],["L"],["BELT_L"],["GUN_L","GUN_L_M0","GUN_L_M1"],["FUEL"]]
const OFF:=Color("546859")
const HURT:=Color("ffcd66")
const FAULT:=Color("ff5a34")

static func state(a,index:int)->int:
    if not a or a.damage.is_empty():return 0
    var light:=0
    for key in GROUPS[index]:
        if a.damage.get(key,0)<=0:continue
        if a.broken(key):return 2
        light=1
    # The inboard magazine is shared only by belt-fed guns. An external
    # drum is self-contained and an empty missile station is not a fault.
    if index==3 or index==9:
        var g=a.build.weapons.get("R" if index==3 else "L")
        if g and not g.is_pod() and not g.is_missile():
            for key in ["FEED","MAG"]:
                if a.damage.get(key,0)<=0:continue
                if a.broken(key):return 2
                light=1
    return light

static func face(w,p:Vector2,r:float,a):
    var half:=Vector2.ONE*r
    w.draw_texture_rect_region(ATLAS,Rect2(p-half,half*2.),Rect2(0.,0.,512.,512.))
    var glyph:=Vector2.ONE*r*.109
    for i in 12:
        var arm:=Vector2.UP.rotated(TAU*i/12.)
        var at:=p+arm*r*.863
        var mode:=state(a,i)
        var tone:=OFF
        if mode:
            tone=HURT if mode==1 else FAULT
            var halo:=glyph*1.75
            w.draw_texture_rect_region(ATLAS,Rect2(at-halo,halo*2.),Rect2(448,576,64,64),Color(tone,.78))
            var tangent:=arm.orthogonal()*(.069*r)
            var edge:=p+arm*r*.956
            w.draw_line(edge-tangent,edge+tangent,tone,maxf(1.1,r*.018),true)
        w.draw_texture_rect_region(ATLAS,Rect2(at-glyph,glyph*2.),Rect2((i%8)*64,512+(i>>3)*64,64,64),tone)
