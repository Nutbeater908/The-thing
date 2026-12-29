extends Node2D
# Read-only instrument signals. On the unarmoured range only the motion and
# firing channels exist. Never add simulated damage to a training rig.
const G:=Color("acffb9")
const LIVE:=Color("78e591")
const DIM:=Color("48965c")
const FAINT:=Color("3e9d5660")
const GOLD:=Color("ffcf78")
const HONEY:=Color("f2b457")
const OX:=Color("ff8352")
const MUTE:=Color("bb8934a0")
const WHITE:=Color("e7ffe3")
var deck
var refresh:=0.0
var hud
var unit
var gun
var field
var world
var armor
var scope_center:=Vector2.ZERO
var span:=0.0
var state_text:=""
var powered:=true
var faults:=[]
var firing_ok:=true
var mode_text:=""
var glow:=GradientTexture2D.new()
var dots:=PackedVector2Array()
var bands:=PackedVector2Array()
var ticks:=PackedVector2Array()
var grid:=PackedVector2Array()

func _ready():
    texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    glow.width=64
    glow.height=64
    glow.fill=GradientTexture2D.FILL_RADIAL
    glow.fill_from=Vector2(.5,.5)
    glow.fill_to=Vector2(1.,.5)
    glow.gradient=Gradient.new()
    glow.gradient.offsets=PackedFloat32Array([0.,.29,.68,1.])
    glow.gradient.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.66),Color(1,1,1,.17),Color(1,1,1,0.)])
    # Register static tick marks once. The drawing server gets one batch per scale.
    for j in range(-3,4):
        for i in range(-3,4):
            dots.append(Vector2(i*10.-.64,j*10.))
            dots.append(Vector2(i*10.+.64,j*10.))
    for j in range(56,193,3):
        bands.append(Vector2(40,j))
        bands.append(Vector2(210,j))
    var o:=Vector2(1144,115)
    for j in range(-3,4):
        var x:=14.*j
        var y:=sqrt(56.*56.-x*x)
        grid.append_array(PackedVector2Array([o+Vector2(x,-y),o+Vector2(x,y),o+Vector2(-y,x),o+Vector2(y,x)]))
    for j in 36:
        var vec:=Vector2.from_angle(TAU*j/36.)
        ticks.append(o+vec*57.)
        ticks.append(o+vec*(62. if j%3==0 else 59.))

func sync(dt:float):
    refresh-=dt
    if refresh>0.:return
    # CRT and repeater operate at 20 Hz. Sight and world render every frame.
    refresh=fmod(refresh,.05)+.05
    queue_redraw()

func letters(x:float,y:float,s:String,h:=13,col:=G,align:=0,numeric:=false):
    var font:Font= hud.digits if numeric else hud.face
    var pos:=Vector2(x,y)
    if align!=0:pos.x-=font.get_string_size(preload("res://content/words.gd").display(s),HORIZONTAL_ALIGNMENT_LEFT,-1,h).x*(.5 if align==1 else 1.)
    draw_string(font,pos,preload("res://content/words.gd").display(s),HORIZONTAL_ALIGNMENT_LEFT,-1,h,col)

func ln(x:float,y:float,x1:float,y1:float,c:=LIVE,t:=1.):
    draw_line(Vector2(x,y),Vector2(x1,y1),c,t,true)

func wire(points:Array,c:=G,width:=1.):
    draw_polyline(PackedVector2Array(points),c,width,true)

func box(x:float,y:float,w:float,h:float,c:=LIVE,fill:=false):
    draw_rect(Rect2(x,y,w,h),c,fill,-1. if fill else 1.)

func ring(p:Vector2,r:float,c:Color,w:=1.):
    draw_arc(p,r,0.,TAU,44,c,w,true)

func beam(p:Vector2,r:float,c:Color):
    draw_circle(p,r,c,true,-1,true)

func bloom(p:Vector2,r:float,col:Color,intensity:float):
    draw_texture_rect(glow,Rect2(p-Vector2.ONE*r,Vector2.ONE*r*2.),false,Color(col,intensity))

func broken(id:String)->bool:
    return armor!=null and armor.broken(id)

func damage(id:String)->int:
    return int(armor.damage.get(id,0)) if armor!=null else 0

func state(id:String)->String:
    if broken(id):return "失效"
    if damage(id)>0:return "受损"
    return "正常"

func flag(ids:Array)->Color:
    for id in ids:
        if damage(id)>0:return WHITE
    return LIVE

func _draw():
    hud=deck.hud
    world=hud.site
    unit=world.rig
    if not unit or not is_instance_valid(unit):return
    armor=unit.armor
    gun=hud.control
    field=gun.field
    powered=armor==null or armor.powered()
    firing_ok=gun.cfg!=null and (armor==null or armor.can_fire())
    var armed:bool=gun.cfg!=null
    var hip_ok:=not broken("L") and not broken("R") and not broken("HUMAN")
    var severe:bool=armor!=null and not armor.damage.is_empty()
    faults=[powered, powered and hip_ok, powered and not broken("OPT"), firing_ok, powered and damage("RAD")>0, severe]
    state_text=armor.reason() if armor else ("机体监视" if armed else "挂架空置")
    # Lens patches share the exact same centre, scale and metal ring as the plate.
    for i in 6:
        if not faults[i]:continue
        var p:=Vector2(962+((i%3)-1)*133*.322,116+((219. if i<3 else 361.)-401.)*.322)
        var idx:=2 if i==5 else (1 if i==2 or i==4 else 0)
        var tone:Color=[LIVE,HONEY,OX][idx]
        var src:=Vector2(830+90*idx,20)
        var uv:=PackedVector2Array()
        var polygon:=PackedVector2Array()
        for j in 24:
            var d:=Vector2.from_angle(j*TAU/24.)
            polygon.append(p+d*6.55)
            uv.append((src*2.+d*17.1)/deck.sheet.get_size())
        draw_colored_polygon(polygon,Color.WHITE,uv,deck.sheet)
        bloom(p,20.,tone,.21)
        beam(p,3.7,Color(tone,.15))
    if not powered:
        mode_text="断电"
        return
    monitor()
    repeater()
    radar()
    draw_set_transform(Vector2.ZERO)

const Hull=preload("hull.gd")
const Symbol=preload("symbols.gd")

func monitor():
    var p:=Vector2(125.,119.)
    var angle:=angle_difference(world.gaze,unit.heading)
    Hull.instrument(self,unit,gun,p,69.,angle)
    if armor and not armor.main_power():
        letters(184,185,"%.1f"%armor.reserve,11,GOLD,1,true)

func repeater():
    mode_text="挂架空置"
    bloom(Vector2(577,148),53.,HONEY,.044)
    bloom(Vector2(710,157),46.,HONEY,.041)
    if not gun.cfg:
        letters(640,160,mode_text,18,HONEY,1)
        return
    if gun.guns.size()==2:
        mode_text="双挂"
        for side in ["L","R"]:
            var g=gun.guns[side]
            var info:=Symbol.readout(g,armor,side)
            var y:=146 if side=="L" else 176
            var col:=OX if info.hue==Symbol.RED else GOLD
            letters(544,y,side,15,col,0,true)
            letters(562,y,"T73-C" if g.cfg.is_pod() else g.cfg.short_name,18,col,0,true)
            letters(639,y,g.cfg.cartridge(field.proof).label,14,GOLD,1,true)
            letters(701,y,info.state,14,col,1)
            letters(735,y,info.ammo,15,col,2)
            for j in 19:box(545+10*j,y+6,8,2,col if j/19.<info.ready else MUTE,true)
        return
    var round_name:String=gun.cfg.cartridge(field.proof).label
    var ready:=clampf((gun.clock-gun.last)*gun.cfg.rpm/60.,0.,1.)
    var hue:=GOLD if firing_ok and not gun.blocked else OX
    mode_text="自动"
    if gun.blocked:mode_text="受阻"
    if armor and not armor.feed():mode_text="余弹 1"
    if not firing_ok:mode_text="停机"
    var feed:="供弹正常" if not armor or armor.feed() else "供弹中断"
    if broken("GUN") or broken("GUN_L"):feed="机炮失效"
    if gun.cfg.is_missile() or gun.cfg.is_pod():
        var info:=Symbol.readout(gun.guns[gun.side],armor,gun.side)
        mode_text=info.state
        feed=gun.side+"  "+info.ammo+" / "+(str(gun.cfg.round_count) if gun.cfg.is_pod() else "2")
        ready=info.ready
        hue=OX if info.hue==Symbol.RED else GOLD
    letters(544,147,"T73-C" if gun.cfg.is_pod() else gun.cfg.short_name,24,hue,0,true)
    letters(639,146,round_name,16,GOLD,1,true)
    letters(734,146,mode_text,15,hue,2)
    ln(544,154,735,154,MUTE)
    var dir:="+" if gun.mount.pitch_deg>0 else ""
    letters(544,177,"%03d°"%posmod(roundi(hud.heading(unit.heading)),360),16,HONEY,0,true)
    letters(635,177,dir+"%.1f°"%gun.mount.pitch_deg,15,GOLD,1,true)
    letters(735,176,feed,13,hue,2)
    for j in 19:box(545+10*j,182,8,2,hue if firing_ok and j/19.<ready else MUTE,true)

func point_at(p:Vector3)->Vector2:
    var delta:Vector3=p-unit.position
    return scope_center+Vector2(delta.x,delta.z).rotated(-unit.heading-PI*.5)*span

func radar():
    # Always hull-up. Use the visibility decisions of the existing range and
    # battle. A target is never drawn from an undiscovered enemy position.
    var o:=Vector2(1144,115)
    scope_center=o
    var metres:=25. if gun.yard else 95.
    if field.shared_roster and world.data.get("key","")=="blockout":metres=200.
    span=56./metres
    beam(o,64.5,Color("170d03b0"))
    bloom(o,62.,HONEY,.17)
    var fan:=PackedVector2Array([o])
    var axis:float=angle_difference(unit.heading,world.gaze)-PI*.5
    for t in range(-11,12):
        fan.append(o+Vector2.from_angle(axis+deg_to_rad(hud.cam.fov)*.068*t)*56.)
    draw_colored_polygon(fan,Color("ffb5461c"))
    draw_multiline(grid,Color("dc9e364c"),.8,true)
    for r in [14.,28.,42.,56.]:ring(o,r,MUTE,.75)
    draw_multiline(ticks,HONEY,.89,true)
    var north:=o+Vector2.UP.rotated(-deg_to_rad(hud.heading(unit.heading)))*57.
    letters(north.x,north.y+3.5,"N",11,GOLD,1,true)
    var occupied:=[o]
    if field.shared_roster:
        var goal:Vector3=world.convoy.aim_point() if world.convoy else world.objective
        var objective:=o+(point_at(goal)-o).limit_length(51.)
        if objective.distance_to(o)<14.:objective=o+Vector2(14,-5)
        occupied.append(objective)
        ring(objective,6.,GOLD)
        letters(objective.x,objective.y+3.4,"A" if not world.convoy else "T",10,GOLD,1,true)
    for t in field.targets:
        if t.node==unit or not t.node.visible or t.get("disabled",false):continue
        var ally:bool=field.shared_roster and t.team==0
        if not ally and (field.mobile or field.shared_roster) and not t.seen:continue
        var p:=point_at(t.center)
        if p.distance_to(o)>55.:continue
        var q:=Symbol.position_free(o,p,occupied,10.,51.)
        if q.distance_to(p)>3.:draw_line(p,q,MUTE,.85,true)
        occupied.append(q)
        var kind:=2 if not ally else (0 if world.op.roster[t.uid].owner=="player" else 1)
        Symbol.paint(self,q+Vector2(0,3),kind,4.75,get_window().get_meta("jy04_alternate",false),true)
    draw_line(o,o+Vector2.from_angle(axis)*55.,Color("f9cc7896"),1.15,true)
    var arrow:=PackedVector2Array([o+Vector2(0,-6),o+Vector2(4,5),o+Vector2(0,3),o+Vector2(-4,5)])
    draw_colored_polygon(arrow,Color("fff0c1"))
    letters(o.x,o.y+41,"%d m"%int(metres),11,GOLD,1,true)
