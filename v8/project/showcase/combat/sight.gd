extends Control
const Glass=preload("jy04/gunner_glass.gd")
const Repeater=preload("jy04/repeaters.gd")
const Instruments=preload("instruments.gd")
const Paired=preload("jy04/symbols.gd")
var control
var face:=SystemFont.new()
var digits:=SystemFont.new()
const INK:=Color("0a141ce2")
const GLASS:=Color("101d26be")
const WHITE:=Color("f5f6ec")
const AMBER:=Color("ffd183")
const RED:=Color("ff8859")
const MINT:=Color("9bf4dd")
const DIM:=Color("c6d5d8")
const GRID:=Color("b3d4db44")
const NAMES:=["原始步态","重型跨步","大步奔跑"]
const PLACES:=["夕阳","黄昏","阴天","入夜"]
var center:Vector2
var site
var rig
var cam:Camera3D
var f
var instruments
var hit_replay
var lab_chart
var replay_wait:=5

func _ensure_replay():
    if not hit_replay:
        hit_replay=preload("hit_replay.gd").new()
        add_child(hit_replay)

func show_hit(bot,hit:Dictionary,report:Dictionary,number:int):
    if not is_visible_in_tree() or site.hidden:return
    _ensure_replay()
    hit_replay.record(bot,hit,report,number)

func replaying()->bool:
    return hit_replay!=null and hit_replay.visible

func clear_hit():
    if hit_replay:hit_replay.clear()

func replay_area()->Rect2:
    return Rect2(hit_replay.position,hit_replay.size*hit_replay.scale) if replaying() else Rect2()

func controls_open()->bool:
    return not control.yard and not f.shared_roster and not site.captured and f.sandbox!=null

func in_cab()->bool:
    if controls_open():return false
    return not control.scope_power and control.physical and site.view==1 and (not f.shared_roster or (site.captured and site.started))

func _process(dt:float):
    if not hit_replay and not control.yard and site.captured and is_visible_in_tree() and DisplayServer.get_name()!="headless":
        replay_wait-=1
        if replay_wait==0:
            _ensure_replay()
            hit_replay.prepare()
    if replaying():
        if not is_visible_in_tree() or not site.captured or (f.shared_roster and (site.current_id<0 or site.op.result!="")) or (not f.shared_roster and f.sent.is_empty()):
            clear_hit()
    var on:bool=in_cab() and is_visible_in_tree() and not control.impact.is_empty()
    if on and not instruments:
        instruments=preload("jy04/deck.gd").new()
        instruments.attach(self)
    if instruments:instruments.sync_panel(on,dt)


func _ready():
    mouse_filter=MOUSE_FILTER_IGNORE
    texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    face.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC"])
    face.font_weight=550
    digits.font_names=PackedStringArray(["Bahnschrift","Consolas","Microsoft YaHei UI"])
    digits.font_weight=600
    site=control.site
    rig=site.rig
    cam=site.cam
    f=control.field
    if not control.yard and not f.shared_roster and f.duel:
        lab_chart=preload("jy04/map.gd").new()
        lab_chart.setup(self)
        lab_chart.hide()

func text(p:Vector2,s:String,h:=16,c:=WHITE,align:=0,num:=false):
    var font:=digits if num else face
    if align!=0:p.x-=font.get_string_size(preload("res://content/words.gd").display(s),HORIZONTAL_ALIGNMENT_LEFT,-1,h).x*(.5 if align==1 else 1.)
    p=p.round()
    draw_string_outline(font,p,preload("res://content/words.gd").display(s),HORIZONTAL_ALIGNMENT_LEFT,-1,h,2 if h<=13 and num else 4,INK)
    draw_string(font,p,preload("res://content/words.gd").display(s),HORIZONTAL_ALIGNMENT_LEFT,-1,h,c)

func stroke(a:Vector2,b:Vector2,c:=WHITE,w:=1.65):
    if w<1.:
        draw_line(a+Vector2(.55,.65),b+Vector2(.55,.65),Color(INK,.65),w,true)
        draw_line(a,b,c,w,true)
        return
    draw_line(a,b,INK,w+2.3,true)
    draw_line(a,b,c,w,true)

func arc(p:Vector2,r:float,a:float,b:float,c:Color,w:=1.8):
    if w<1.:
        draw_arc(p+Vector2(.55,.65),r,a,b,10,Color(INK,.65),w,true)
        draw_arc(p,r,a,b,10,c,w,true)
        return
    draw_arc(p,r,a,b,54,INK,w+2.15,true)
    draw_arc(p,r,a,b,54,c,w,true)

func tri(p:Vector2,d:Vector2,r:float,c:Color):
    var a:=p+r*d
    var b:=p-r*.72*d
    var n:=d.orthogonal()*r*.72
    draw_colored_polygon(PackedVector2Array([a,b+n,b-n]),c)
    draw_polyline(PackedVector2Array([a,b+n,b-n,a]),INK,1.4,true)

func heading(rad:float)->float:return fposmod(rad_to_deg(rad)+90.,360.)

func compass():
    Repeater.tape(self)

func radar():
    var origin:=Vector2(size.x-184.,size.y-184.)
    var dim:=Vector2(160,160)
    var middle:=origin+dim*.5
    if control.classic:Instruments.map_frame(self,origin)
    else:draw_rect(Rect2(origin,dim),GLASS)
    var home:Vector2
    var k:float
    if control.yard:
        k=4.2
        home=middle+Vector2(-1.,0.)*k
        for x in [-14.,10.]:
            draw_rect(Rect2(home+Vector2(x,-2.03)*k,Vector2(1,6.43*k)),GRID)
        for z in [-2.5,5.]:
            draw_rect(Rect2(home+Vector2(-18.,z)*k,Vector2(36.*k,1.)),DIM)
        for z in [-3.37,8.68]:
            for x in [-15.5,15.7]:
                draw_rect(Rect2(home+Vector2(x,z)*k-Vector2(3.,3.),Vector2(6.,6.)),DIM)
    else:
        k=.88
        home=middle-Vector2(80,88)*k
        for b in site.solids:
            var rect:=Rect2(home+Vector2(b.position.x+1.78,b.position.z+1.78)*k,Vector2(maxf(1.,b.size.x-3.56),maxf(1.,b.size.z-3.56))*k)
            draw_rect(rect,Color("8c9ca981"))
    for i in 5:
        draw_line(origin+Vector2(i*40.,0),origin+Vector2(i*40.,160),GRID)
        draw_line(origin+Vector2(0,i*40.),origin+Vector2(160,i*40.),GRID)
    draw_rect(Rect2(origin,dim),GRID,false,1.5)
    var p:=home+Vector2(rig.position.x,rig.position.z)*k
    var ahead:=Vector2.from_angle(site.gaze)
    var fan:=PackedVector2Array([p])
    for i in range(-10,11):
        var d:=ahead.rotated(i*deg_to_rad(cam.fov)*.075)
        var r:=58.
        if absf(d.x)>.001:r=minf(r,(middle.x+78.*signf(d.x)-p.x)/d.x)
        if absf(d.y)>.001:r=minf(r,(middle.y+78.*signf(d.y)-p.y)/d.y)
        fan.append(p+d*maxf(0.,r))
    draw_colored_polygon(fan,Color("abf6ee33"))
    for t in f.targets:
        if t.node.visible and (not f.mobile or t.seen):
            var q:=home+Vector2(t.center.x,t.center.z)*k
            draw_circle(q,4.,INK)
            draw_circle(q,2.65,RED)
    tri(p,Vector2.from_angle(rig.heading),8.,WHITE)
    text(origin+Vector2(7,16),"N",13,DIM,0,true)
    if site.debug:text(origin+Vector2(160,-18),"堆场" if control.yard else "M   轧钢区",14,DIM,2)

func drive_info():
    var p:=Vector2(80,size.y-82)
    if control.classic:
        p=Vector2(82,size.y-84)
        Instruments.trim(self,p,65.)
        Instruments.speedometer(self,p+Vector2(138.,0.),rig.drive.length())
    else:draw_circle(p,54.,GLASS,true,-1.,true)
    arc(p,51.,.73*PI,2.27*PI,DIM,1.1)
    if rig.drive.length()>.001:
        arc(p,51.,.73*PI,PI*(.73+1.54*minf(1.,rig.drive.length()/6.)),MINT,3.1)
    var rot:float=angle_difference(site.gaze,rig.heading)
    draw_set_transform(p,rot)
    for j in [-1,1]:
        var grounded:bool=rig.lifts[0 if j==1 else 1]<.015
        draw_rect(Rect2(j*16-4,-13,8,30),MINT if grounded else GRID)
    draw_rect(Rect2(-9,-16,18,32),WHITE)
    for side in control.guns:
        var id:="GUN_L" if side=="L" else "GUN"
        var hue:=RED if rig.armor and rig.armor.broken(id) else AMBER
        draw_rect(Rect2(-10 if side=="L" else 7,-31,3,27),hue)
    tri(Vector2(0,-28),Vector2.UP,6.,WHITE)
    draw_set_transform(Vector2.ZERO)
    if rig.drive.length()>.08:
        var v:=Vector2(rig.drive.x,rig.drive.z).normalized().rotated(-site.gaze-PI*.5)
        tri(p+v*44.,v,5.8,MINT)
    text(p+Vector2(0,47),"%03d°"%posmod(roundi(heading(rig.heading)),360),14,AMBER,1,true)
    if control.classic:return
    text(p+Vector2(71,3),"%.1f"%rig.drive.length(),36,WHITE,0,true)
    text(p+Vector2(132,2),"m/s",17,DIM,0,true)

func gun_info():
    var p:=Vector2(center.x,size.y-44.)
    var paired:bool=control.guns.size()==2
    if paired or (control.cfg and (control.cfg.is_missile() or control.cfg.is_pod())):
        for side in ["L","R"]:
            if not control.guns.has(side):continue
            var g=control.guns[side]
            var info:=Paired.readout(g,rig.armor,side)
            var at:=p+Vector2(-104 if side=="L" else 104,0) if paired else p
            if control.classic:Instruments.guns(self,at)
            else:draw_rect(Rect2(at-Vector2(90,20),Vector2(180,40)),GLASS)
            text(at+Vector2(-79,6),side,15,info.hue,0,true)
            text(at+Vector2(-59,6),g.cfg.short_name,18,WHITE,0,true)
            text(at+Vector2(27,6),info.state,14,info.hue,1)
            text(at+Vector2(77,7),info.ammo,19,info.hue,2)
            draw_rect(Rect2(at.x-88,at.y+14,176.*info.ready,2),info.hue)
        return
    if control.classic:Instruments.guns(self,p)
    else:draw_rect(Rect2(p-Vector2(90,20),Vector2(180,40)),GLASS)
    if not control.cfg:
        text(p+Vector2(0,6),"挂架空置",16,DIM,1)
        return
    text(p+Vector2(-76,7),control.cfg.short_name,20,WHITE,0,true)
    text(p+Vector2(3,6),"全自动",14,DIM,1)
    var ammo:="∞"
    if f.duel and not rig.armor.can_fire():ammo="×"
    elif f.duel and not rig.armor.feed():ammo="1"
    text(p+Vector2(74,7),ammo,23,RED if ammo=="×" else WHITE,2)
    var ready:=clampf((control.clock-control.last)*control.cfg.rpm/60.,0.,1.)
    draw_rect(Rect2(p.x-90,p.y+18,180.*ready,2),RED if control.blocked else MINT)

func marks():
    if not f.mobile:return
    var used:Array[Vector2]=[]
    for i in f.targets.size():
        var t:Dictionary=f.targets[i]
        var top:Vector3=t.center+Vector3.UP*1.42
        if f.duel and t.disabled:continue
        if not t.seen or not t.node.visible or cam.is_position_behind(top):continue
        var p:=cam.unproject_position(top)
        if p.y<109. or p.y>size.y-55. or p.x<12. or p.x>size.x-12.:continue
        if absf(p.x-center.x)<35. and absf(p.y-center.y)<38.:p.y=center.y-38.
        var desired:=p
        for prior in used:
            if absf(p.x-prior.x)<22. and absf(p.y-prior.y)<30.:
                p.y=prior.y-31.
        if p.y<109. or (p.y<133. and (p.x<355. or p.x>size.x-365.)):continue
        if replaying() and replay_area().grow(23.).has_point(p):continue
        if desired.y>p.y+20.:stroke(p+Vector2.DOWN*3.,p+Vector2.DOWN*8.,AMBER,Paired.HAIR)
        used.append(p)
        var col:=Color("ff9f71")
        Paired.paint(self,p,2,6.3,false)
        if f.duel:text(p+Vector2(0,-14),"%02d"%t.number,12,AMBER,1,true)
        if site.debug and not f.duel and t.hp<f.Training.target_hp:
            draw_rect(Rect2(p.x-21,p.y-14,42,5),INK)
            draw_rect(Rect2(p.x-20,p.y-13,40.*t.hp/f.Training.target_hp,3),col)

func sight():
    Paired.sight(self,false)


func component_color(a,id:String)->Color:
    if a.broken(id):return Color("79888f")
    var damage=int(a.damage.get(id,0))
    if damage>0:return RED if 2*damage>=a.cfg.modules[id].points else AMBER
    return Color("94b6c6")

func first_slot(bot)->String:
    var h:Dictionary=control.impact
    if h.id!=f.sandbox.focus or not h.has("piece"):return ""
    var key:=str(h.piece)
    if preload("piece_trace.gd").weapon_part(key) and bot.armor.cfg.modules.has(key):return key
    if key.ends_with("_Mount") or key.ends_with("_Bank"):return key.left(1)
    if key!="Welded":return ""
    var xf:Transform3D=bot.armor_frame().global_transform.affine_inverse()
    var pos:Vector3=xf*h.point
    var d:Vector3=(xf.basis*control.mount.line()).normalized()
    var face_hit:Dictionary=bot.armor.envelope(pos,d)
    if face_hit.is_empty():return ""
    return bot.armor.first_module(pos+d*face_hit.start,pos+d*face_hit.end)

func highlights():
    var selected:Dictionary=f.sandbox.current()
    if selected.is_empty() or selected.wreck:return
    var bot=selected.node
    var a=bot.armor
    var shell:Node3D=bot.armor_frame()
    if cam.is_position_behind(shell.global_position):return
    var focus:=first_slot(bot)
    if focus!="" and not site.debug and f.outcome=="":
        var p:=Vector2(34,112)
        Repeater.glass(self,Rect2(p,Vector2(303,50)))
        Repeater.write(self,p+Vector2(24,31),"炮线首件    "+a.cfg.modules[focus].label,14,Repeater.GOLD)
        Repeater.write(self,p+Vector2(279,31),"忽略装甲阻挡",13,Repeater.DIM,2)
    if not a.last.is_empty():
        var hit:Vector3=bot.frame.to_global(a.last.saddle_entry) if a.last.has("saddle_entry") else shell.to_global(a.last.entry)
        if not cam.is_position_behind(hit):
            var pt:=cam.unproject_position(hit)
            if pt.distance_to(center)>27.:
                draw_arc(pt,3.,0.,TAU,12,Color(AMBER,.76),.95,true)

func armor_display():
    var a=rig.armor
    var selected:Dictionary=f.sandbox.current()
    var target:bool=not selected.is_empty() and not selected.wreck
    var top:=Vector2(34,20)
    if not site.debug:
        Repeater.glass(self,Rect2(top,Vector2(303,87)))
        var mode:String=a.build.armor.short_name
        if target:mode+="  ·  "+f.sandbox.MODES[selected.behavior]
        Repeater.write(self,top+Vector2(24,32),"靶场   "+mode,15,Repeater.LIVE)
        if control.cfg:
            var mun=control.cfg.cartridge(f.proof)
            var label:String=mun.label+("  %d mm"%mun.penetration(0.) if f.proof else "")
            Repeater.write(self,top+Vector2(279,32),label,14,Repeater.GOLD,2,true)
        draw_line(top+Vector2(24,42),top+Vector2(279,42),Color("69a57960"))
        Repeater.write(self,top+Vector2(24,64),"Shift  炮镜       J  诊断       F9  控制",14,Repeater.DIM)
    if f.duel and not f.lab and f.duo and control.clock<8. and not site.debug and f.outcome=="" and control.shots==0:
        Repeater.message(self,Vector2(186,139),"沿通道前进，警戒机在左前方",Repeater.GOLD)
    if replaying():return
    var x:=size.x-350.
    var y:=20.
    if target:
        var state=selected.node.armor
        var p:=Vector2(x,y)
        var details:bool=site.debug or f.xray
        var rows:=ceili(state.cfg.modules.size()*.5) if details else 0
        var high:=85. if not details else 86.+rows*21.
        Repeater.glass(self,Rect2(p,Vector2(316,high)))
        var hue:=Repeater.LIVE if state.damage.is_empty() else Repeater.GOLD
        Repeater.write(self,p+Vector2(23,32),f.sandbox.title(selected),15,hue)
        Repeater.write(self,p+Vector2(293,32),state.reason(),14,hue,2)
        draw_line(p+Vector2(24,42),p+Vector2(292,42),Color("69a57960"))
        if details:
            var k:=0
            for key in state.cfg.modules:
                var row:=p+Vector2(24+139*(k%2),60+21*floori(k/2.))
                var val=state.cfg.modules[key]
                var col:=component_color(state,key)
                Repeater.write(self,row,val.label,13,col)
                var count:=int(val.points)
                var step:=minf(7.,48./maxi(1,count))
                for i in count:
                    var ink:=col if i<count-state.damage.get(key,0) else Color("614d39")
                    draw_rect(Rect2(row+Vector2(77+i*step,-9),Vector2(step-1.,9)),ink)
                k+=1
            for grade in 4:
                var code=preload("res://showcase/inspection/model.gd")
                var pos:=p+Vector2(24+grade*68,high-29)
                draw_rect(Rect2(pos,Vector2(10,10)),Color(code.SWATCH[grade]))
                Repeater.write(self,pos+Vector2(15,10),code.STATES[grade],12,MINT)
        else:
            var damaged:=PackedStringArray()
            for id in state.damage:
                if state.cfg.modules.has(id):
                    damaged.append(str(state.cfg.modules[id].label)+("失效" if state.broken(id) else "受损"))
            var detail:="  ·  ".join(damaged) if not damaged.is_empty() else "靶机完好"
            if detail.length()>17:detail=detail.left(16)+"…"
            Repeater.write(self,p+Vector2(24,64),detail,14,Repeater.DIM if damaged.is_empty() else hue)
            Repeater.write(self,p+Vector2(293,64),"X  内构",13,Repeater.DIM,2)
        y+=high+5.
    if not f.sent.is_empty() and (f.lab or control.clock-f.sent_at<3. or f.outcome!=""):
        var h:Dictionary=f.sent
        var origin:=Vector2(size.x-405.,y)
        var tint:=Repeater.GOLD if h.events.size()>0 else Repeater.MILK
        var route:String="  ›  ".join(h.path)
        if route.length()>22:route=route.left(21)+"…"
        Repeater.glass(self,Rect2(origin,Vector2(371,105 if route!="" else 82)),false)
        Repeater.write(self,origin+Vector2(23,32),"#%02d    "%int(h.get("number",0))+h.ammo+"    "+h.zone+"    "+h.result,15,tint)
        var eff:="—" if h.angle>=h.bounce_deg else "%.1f"%h.required
        Repeater.write(self,origin+Vector2(23,58),"%.1f m    %.0f°    穿深 %.1f    等效 %s mm"%[h.distance,h.angle,h.pen,eff],14,Repeater.MILK)
        if route!="":Repeater.write(self,origin+Vector2(23,82),route,14,tint)

func vitals():
    armor_display()
    if site.captured:
        var b=f.sandbox
        var note:String=b.message if Time.get_ticks_msec()<b.until else ""
        if rig.armor.inactive():note="自机失能    ·    F9 修复自机    /    I 检查"
        if note!="" and not site.debug:
            Repeater.message(self,Vector2(center.x,109),note,Repeater.GOLD)
    for d in f.damage_arcs:
        var a:float=d.angle-site.gaze-PI*.5
        var fade:=clampf(d.ttl/f.rules.incoming_duration,0.,1.)
        var dist:=center.y*.68+8.*(1.-fade)
        var u:=Vector2.from_angle(a)
        for j in 3:
            var offset:float=(j-1)*.209
            var alpha:=pow(fade,.48)*(1. if j==1 else .64)
            draw_arc(center,dist,a+offset-.099,a+offset+.099,18,Color(.19,.04,.02,.8*alpha),8.,true)
            draw_arc(center,dist,a+offset-.099,a+offset+.099,18,Color(1.,.34,.15,alpha),4.5,true)
        tri(center+u*(dist-10.),-u,5.,Color("ffba79"))

func encounter():
    vitals()
    if f.outcome!="":
        var t:float=control.clock-f.ended_at
        var won:bool=not rig.armor.inactive()
        if not won:draw_rect(Rect2(Vector2.ZERO,size),Color(.11,.025,.012,.32*smoothstep(0.,.48,t)))
        if t<.33:return
        var p:=Vector2(center.x,size.y*.77)
        var r:=Rect2(p-Vector2(177,41),Vector2(354,82))
        var accent:=MINT if won else RED
        draw_rect(r,Color("0a1215ed"))
        draw_rect(Rect2(r.position,Vector2(4,r.size.y)),accent)
        text(p+Vector2(-154,-3),f.outcome,26,accent)
        text(p+Vector2(-154,22),"轧钢区    /    %.1f s"%f.ended_at,14,DIM)
        draw_rect(Rect2(p+Vector2(54,-15),Vector2(31,30)),WHITE,false,1.)
        text(p+Vector2(69,6),"R",18,WHITE,1,true)
        text(p+Vector2(97,6),"再战",17,WHITE)
        return

func location()->String:
    if control.yard:return "板坯堆场   /   "+PLACES[site.weather]
    var pos:Vector3=rig.position
    var zone:="厂间通道"
    if pos.z>151.:zone="南门"
    elif pos.z>123.:zone="板坯堆场"
    elif pos.z<15.:zone="北门" if absf(pos.x-80.)<10. else "北侧厂区"
    elif pos.z<35.:zone="发运场"
    elif pos.x<53.:zone="铁路装卸区"
    elif pos.x>113.:zone="检修库" if pos.z>91. else ("检修高台  +%.1f m"%pos.y if pos.y>0. else "罐区")
    elif pos.z>44. and pos.z<114.:zone="轧制大厅"
    return "轧钢区   /   "+zone

func _draw():
    if lab_chart:lab_chart.hide()
    if controls_open() or control.impact.is_empty():return
    center=size*.5
    if control.scope_power and f.outcome=="":
        Glass.draw(self,control.scope_power)
        return
    if f.duel and f.xray and control.cfg:highlights()
    compass()
    if not in_cab():
        if f.duel:Repeater.vehicle(self)
        else:
            drive_info()
            gun_info()
        if lab_chart:
            lab_chart.position=(size-lab_chart.extent-Vector2(33,29)).round()
            lab_chart.show()
            lab_chart.signals(AMBER,false)
        else:radar()
    if f.outcome=="":
        marks()
        sight()
    if f.duel:encounter()
    if site.debug and control.cfg:
        var gait:String=NAMES[rig.gait_index] if rig.gait_index==rig.active_step else "落脚后切换"
        var state:String="右脚支撑" if rig.lifts[1]>.015 else ("左脚支撑" if rig.lifts[0]>.015 else "双脚支撑")
        var count:int=mini(f.guards.size(),3) if f.duel else 0
        var extra:int=24+count*21 if f.duel else 0
        Repeater.glass(self,Rect2(25,84,694,150+extra))
        var mode:String=("双机挑战" if f.duo else "警戒机") if f.duel else ("移动靶" if f.mobile else "固定靶")
        if f.lab:mode="靶场"
        Repeater.write(self,Vector2(50,116),"%s      %s       /   %s      %s   %s"%[location(),"驾驶舱" if site.view==1 else "第三人称",mode,["A","B","C"][rig.gait_index],gait],15,Repeater.LIVE)
        Repeater.write(self,Vector2(50,140),control.look.telemetry(site),15,Repeater.LIVE)
        Repeater.write(self,Vector2(50,164),"炮架  %+.2f°     俯仰  %+.2f°     散布  %.2f°     %.2f 步/秒     %s"%[control.mount.yaw_deg,control.mount.pitch_deg,control.cone,rig.cadence,state],15,Repeater.MILK)
        Repeater.write(self,Vector2(50,188),"%d RPM     已发射 %d     命中 %d     摧毁 %d     %s"%[control.cfg.rpm,control.shots,f.hits,f.kills,"炮架到限" if control.limited else ""],15,Repeater.MILK)
        var keys:="左右键  分侧开火" if control.guns.size()==2 else "左键  开火"
        Repeater.write(self,Vector2(50,212),keys+"     C  观察     Tab  视角     Q / E  步态     F8  仪表     R  重置     H  隐藏     Esc  菜单",14,Repeater.LIVE)
        if f.duel:
            var mm=rig.armor.cfg.mm
            Repeater.write(self,Vector2(50,236),"本机装甲    前 %.1f    侧 %.1f    后 %.1f    上斜 %.1f mm       F2  切弹    F3  换面    F4  模式"%[mm.front,mm.side,mm.rear,mm.main],14,Repeater.DIM)
            var first:=maxi(0,f.guards.size()-count)
            for i in count:
                var enemy=f.guards[first+i]
                Repeater.write(self,Vector2(50,257+21*i),"%s    %s    %d 发     %s     本机中弹 %d 次     空格  暂停"%[f.sandbox.title(f.walkers[enemy.idx]),enemy.phase,enemy.shots,enemy.rig.armor.reason(),f.received],14,Repeater.GOLD)
    if not f.duel and (not site.captured or (control.yard and not site.running)):
        draw_rect(Rect2(center.x-150,86,300,42),INK)
        text(Vector2(center.x,114),"点击画面继续    Esc  退出" if not site.captured else "暂停    空格  继续",19,WHITE,1)
