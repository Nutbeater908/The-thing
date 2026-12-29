extends RefCounted
## Remote displays cut from the cabin's existing instrument panel.
const Symbol=preload("symbols.gd")
const Hull=preload("hull.gd")
const GOLD:=Color("ffcf78")
const MILK:=Color("ede2c8")
const LIVE:=Color("93eca1")
const DIM:=Color("69a579")
const ALERT:=Color("ff865f")
const STEEL:=Color("b0ae96")
static var plate:StyleBoxTexture
static var skin:Texture2D

static func glass(w,r:Rect2,green:=true):
    if not plate:
        skin=load("res://showcase/combat/jy04/deck.png")
        plate=StyleBoxTexture.new()
        plate.texture=skin
        plate.region_rect=Rect2(1025,292,510,187)
        plate.set_texture_margin(SIDE_LEFT,54)
        plate.set_texture_margin(SIDE_RIGHT,54)
        plate.set_texture_margin(SIDE_TOP,37)
        plate.set_texture_margin(SIDE_BOTTOM,32)
    var k:=.39
    w.draw_set_transform(r.position.round(),0.,Vector2.ONE*k)
    w.draw_style_box(plate,Rect2(Vector2.ZERO,r.size/k))
    w.draw_set_transform(Vector2.ZERO)
    if green:
        w.draw_texture_rect_region(skin,r.grow_individual(-16,-11,-16,-9),Rect2(83,198,330,244))

static func write(w,p:Vector2,s:String,px:int,color:Color,align:=0,num:=false):
    var font:Font=w.digits if num else w.face
    if align:p.x-=font.get_string_size(preload("res://content/words.gd").display(s),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*(.5 if align==1 else 1.)
    w.draw_string(font,p.round(),preload("res://content/words.gd").display(s),HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

static func strip(w,origin:Vector2,width:float,fill:float,color:Color):
    var at:=origin.round()
    w.draw_rect(Rect2(at,Vector2(width,3)),Color(color,.2))
    if fill>0.:w.draw_rect(Rect2(at,Vector2(width*minf(1.,fill),3.)),color)

static func tape(w):
    var a:float=w.heading(w.site.gaze)
    var mid:=Vector2(w.center.x,45.)
    glass(w,Rect2(mid-Vector2(197,29),Vector2(394,59)),false)
    for i in range(floori(a/5.)-6,floori(a/5.)+7):
        var dx:float=(i*5.-a)*6.
        if absf(dx)>165. or absf(dx)<25.:continue
        var x:=mid.x+dx
        var n:=posmod(i*5,360)
        var major:=i%3==0
        var color:=Color(MILK,1.-smoothstep(130.,173.,absf(dx))*.7)
        w.draw_line(Vector2(x,52.),Vector2(x,52.-(8. if major else 4.)),color,1.25,true)
        if major and absf(dx)>34.:
            var name:String=["N","E","S","W"][n/90] if n%90==0 else str(n)
            write(w,Vector2(x,40.),name,12,color,1,true)
    w.draw_rect(Rect2(mid-Vector2(23,15),Vector2(46,22)),Color("151413"))
    w.draw_rect(Rect2(mid-Vector2(23,15),Vector2(46,22)),Color("8e744c"),false,1.)
    write(w,mid+Vector2(0,2),"%03d°"%posmod(roundi(a),360),17,GOLD,1,true)
    var delta:=rad_to_deg(angle_difference(w.site.gaze,w.rig.cabin_heading()))
    var lower:=rad_to_deg(angle_difference(w.site.gaze,w.rig.heading))
    w.tri(mid+Vector2(clampf(delta*6.,-166.,166.),12.),Vector2.UP if absf(delta)<28. else Vector2(signf(delta),0.),5.,GOLD)
    if w.rig.bearing:
        var x:=mid.x+clampf(lower*6.,-166.,166.)
        w.draw_rect(Rect2(x-6,62.,12.,2.),Symbol.MINT)

static func message(w,center:Vector2,s:String,tone:Color):
    var width:=maxf(182.,w.face.get_string_size(preload("res://content/words.gd").display(s),HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+58.)
    glass(w,Rect2(center-Vector2(width*.5,25.),Vector2(width,50.)))
    write(w,center+Vector2(0,6),s,15,tone,1)

static func vehicle(w):
    var rig=w.rig
    var c=w.control
    var a=rig.armor
    var k:=clampf(minf(w.size.x/1440.,w.size.y/810.),.82,1.28)
    var radius:=113.*k
    var p:=Vector2(radius+22,w.size.y-radius-22.)
    Hull.instrument(w,rig,c,p,radius,angle_difference(w.site.gaze,rig.heading))
    var pos:Vector2=(p+Vector2(radius+5.,-75.)).round()
    var recent:bool=a!=null and not a.last.is_empty() and a.last_age<1.7
    var h:=151. if recent else 129.
    glass(w,Rect2(pos,Vector2(248,h)),false)
    var speed:float=rig.drive.length()
    write(w,pos+Vector2(24,36),"%.1f"%speed,25,MILK,0,true)
    write(w,pos+Vector2(68,36),"m/s",14,STEEL,0,true)
    write(w,pos+Vector2(224,34),"底架",13,STEEL,2)
    write(w,pos+Vector2(184,35),"%03d°"%posmod(roundi(w.heading(rig.heading)),360),18,GOLD,2,true)
    var status:String=a.reason() if a else "机动正常"
    var color:=GOLD if a and not a.damage.is_empty() else LIVE
    var assigned:bool=w.f.shared_roster and w.site.current_id>=0
    var id:="本机" if not assigned else "%02d 号机"%(w.site.current_id+1)
    write(w,pos+Vector2(24,56),id,13,STEEL)
    write(w,pos+Vector2(224,56),status,14,color,2)
    w.draw_line(pos+Vector2(24,61),pos+Vector2(224,61),Color("8e744c96"))
    if c.guns.is_empty():
        write(w,pos+Vector2(124,95),"挂架空置",15,GOLD,1)
    for side in ["L","R"]:
        if not c.guns.has(side):continue
        var g=c.guns[side]
        var info:=Symbol.readout(g,a,side)
        var y:=94 if c.guns.size()==1 else (81 if side=="L" else 107)
        var tone:=ALERT if info.hue==Symbol.RED else GOLD
        var name:String="T73-C" if g.cfg.is_pod() else g.cfg.short_name
        var ammo:String=g.cfg.cartridge(w.f.proof).label
        write(w,pos+Vector2(24,y),side,14,tone,0,true)
        write(w,pos+Vector2(41,y),name,15,tone,0,true)
        write(w,pos+Vector2(120,y),ammo,13,tone,1,true)
        write(w,pos+Vector2(169,y),info.state,13,tone,1)
        write(w,pos+Vector2(224,y),info.ammo,16,tone,2)
        strip(w,pos+Vector2(24,y+5),200.,info.ready,tone)
    if recent:
        write(w,pos+Vector2(24,135),a.last.zone+"  ·  "+a.last.result,13,ALERT)
