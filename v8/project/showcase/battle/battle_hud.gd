extends "../combat/sight.gd"
const Symbol=preload("../combat/jy04/symbols.gd")
const Hull=preload("../combat/jy04/hull.gd")
const Chart=preload("../combat/jy04/map.gd")
const BLUE:=Color("87dafa")
const HOSTILE:=Color("ff876c")
const PHOSPHOR:=Color("b4ffae")
var alternate:=false
var paper
var flash_until:=0

func _ready():
    super()
    texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    alternate=get_window().get_meta("jy04_alternate",false)
    paper=Chart.new()
    paper.setup(self)
    paper.hide()

func _unhandled_key_input(e:InputEvent):
    if e.is_pressed() and not e.is_echo() and e.keycode==KEY_F7 and is_visible_in_tree() and site.captured:
        alternate=not alternate
        get_window().set_meta("jy04_alternate",alternate)
        flash_until=Time.get_ticks_msec()+1250
        get_viewport().set_input_as_handled()

func _draw():
    paper.hide()
    if not site or not site.started:return
    center=size*.5
    rig=site.rig
    var op=site.op
    if op.result=="胜利":
        if site.captured:
            if not in_cab():_vehicle()
            Repeater.message(self,Vector2(211,54),"停火     M  打开战场清扫与结算",PHOSPHOR)
            stroke(center-Vector2(7,0),center+Vector2(7,0),WHITE)
            stroke(center-Vector2(0,7),center+Vector2(0,7),WHITE)
        return
    if control.scope_power and site.captured and not control.impact.is_empty():
        Glass.draw(self,control.scope_power)
        return
    var tint:=AMBER if op.contested or op.holder<0 else (BLUE if op.holder==0 else HOSTILE)
    compass()
    _comms(op,tint)
    _markers(tint)
    if site.captured and not control.impact.is_empty():
        Symbol.sight(self,alternate)
        if not in_cab():
            _vehicle()
            paper.position=(size-paper.extent-Vector2(33,29)).round()
            paper.show()
            paper.signals(tint,alternate)
        if f.feedback>0. and not replaying() and site.hit_label!="":
            Repeater.message(self,Vector2(center.x,107.),site.hit_label,AMBER)
        if flash_until>Time.get_ticks_msec():
            Repeater.message(self,Vector2(center.x,107.),"识别标记  ·  三角" if alternate else "识别标记  ·  菱形",AMBER)
    else:
        var name_tag:String=op.roster[site.following].name if site.following>=0 else "等待增援"
        Repeater.message(self,Vector2(center.x,size.y-52),"观战   ·   "+name_tag+"        Tab   下一台        M   部署",PHOSPHOR)

func _comms(op,tint:Color):
    var seconds:=maxi(0,ceili(op.duration-op.elapsed))
    var duration:="%02d:%02d"%[floori(seconds/60.),seconds%60]
    var state:="争夺中" if op.contested else ("我方控制" if op.holder==0 else ("敌方控制" if op.holder==1 else "待占领"))
    if not op.contested and op.holder<0 and site.inside.max()>0:state="占领中" if site.inside[0]>0 else "敌方占领中"
    if op.majority>=0:state="我方占优" if op.majority==0 else "敌方占优"
    var label:String="A  "+op.objective_name+"  ·  "+state
    var progress:float=op.progress
    var info:="部署点  %03d"%op.dp.player
    if op.mission:
        label=op.mission.title+"   /   "+op.mission.status()
        progress=op.mission.breach/op.mission.BREACH_SECONDS if op.mission.breach>0 else op.mission.progress
    var top:=Vector2(34,20)
    var width:=minf(center.x-256.,maxf(292.,face.get_string_size(preload("res://content/words.gd").display(label),HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+132.))
    if op.mission:width=minf(center.x-256.,maxf(width,face.get_string_size(preload("res://content/words.gd").display(op.mission.detail()),HORIZONTAL_ALIGNMENT_LEFT,-1,13).x+54.))
    var height:=112. if op.mission else 87.
    Repeater.glass(self,Rect2(top,Vector2(width,height)))
    Repeater.write(self,top+Vector2(23,31),label,15,PHOSPHOR)
    Repeater.write(self,top+Vector2(width-23,31),duration,18,PHOSPHOR,2,true)
    draw_line(top+Vector2(23,38),top+Vector2(width-23,38),Color(PHOSPHOR,.24))
    for i in 2:
        var x:=24. if i==0 else 97.
        var tone:=Symbol.SKY if i==0 else Symbol.RED
        draw_circle(top+Vector2(x+3.,52.),3.,tone)
        Repeater.write(self,top+Vector2(x+12.,59.),"%02d"%op.points(i),18,tone,0,true)
        Repeater.strip(self,top+Vector2(x,63),59.,op.score[i]/float(op.goal),tone)
    Repeater.write(self,top+Vector2(width-23,60),info,14,PHOSPHOR,2)
    if op.mission:Repeater.write(self,top+Vector2(24,87),op.mission.detail(),13,PHOSPHOR)
    var line:=top+Vector2(23,height-15)
    draw_rect(Rect2(line,Vector2(width-46,2)),Color(PHOSPHOR,.19))
    _progress(line,width-46,progress,op.mission!=null,tint)

func _progress(at:Vector2,width:float,progress:float,is_mission:bool,col:Color):
    var span:=width if is_mission else width*.5
    var start:=0. if is_mission else (1.+minf(0.,progress))*span
    if absf(progress)>.001:draw_rect(Rect2(at+Vector2(start,0.),Vector2(clampf(absf(progress),0.,1.)*span,2.)),col)

func _vehicle():
    Repeater.vehicle(self)

func _waypoint(world:Vector3,label:String,dist:float,tone:Color,used:Array):
    var pt:=cam.unproject_position(world)
    var behind:=cam.is_position_behind(world)
    if behind:
        var local:=cam.to_local(world)
        pt=center+Vector2(signf(local.x) if absf(local.x)>.01 else 1.,clampf(-local.y*.04,-.3,.3))*size.x
    var top:=160. if site.op.mission else 134.
    var bottom:=size.y-(235. if in_cab() else 245.)
    var cap:=pt.clamp(Vector2(106,top),Vector2(size.x-106,bottom))
    if replaying() and replay_area().grow(64.).has_point(cap):
        cap.y=minf(bottom,hit_replay.position.y+hit_replay.size.y*hit_replay.scale.y+36.)
    var arrow:=pt-cap
    var protected:=Rect2(center-Vector2(102,88),Vector2(204,173))
    var desired:=cap
    if protected.has_point(cap):
        desired=Vector2(clampf(cap.x,center.x-52.,center.x+52.),center.y-106.)
    var result:=desired
    for k in 7:
        var collision:=replaying() and replay_area().grow(32.).has_point(result)
        for pos in used:
            var diff:Vector2=(pos-result).abs()
            if diff.x<64. and diff.y<24.:
                collision=true
                break
        if not collision:break
        result=Vector2(desired.x,desired.y-(k+1)*27.)
        if result.y<top:result=Vector2(clampf(desired.x+90.+k*11.,106.,size.x-106.),desired.y)
    if arrow.length_squared()>1.:
        var dir:=arrow.normalized()
        tri(result+dir*(61. if absf(dir.x)>.65 else 18.),dir,5.8,tone)
    elif result.distance_to(pt)>24.:
        var d:=result.direction_to(pt)
        stroke(result+d*15.,result+d*minf(31.,result.distance_to(pt)*.65),Color(tone,.73),1.12)
    var plate:=Rect2(result-Vector2(12,11),Vector2(75,22))
    draw_rect(plate,Color("101918b0"))
    draw_rect(Rect2(plate.position,Vector2(22,22)),tone)
    Repeater.write(self,result+Vector2(-1,5),label,15,INK,1,true)
    Repeater.write(self,result+Vector2(36,5),"%d m"%roundi(dist),14,tone,1,true)
    used.append(result)

func _markers(tint:Color):
    var used:=[]
    var impacts:Array[Vector2]=[center]
    for g in control.guns.values():
        if not g.impact.is_empty() and not cam.is_position_behind(g.impact.point):
            impacts.append(cam.unproject_position(g.impact.point))
    for team in [1,0]:
        for t in f.walkers:
            if t.disabled or t.node==rig or t.team!=team:continue
            var point:Vector3=t.center+Vector3.UP*2.2
            if not cam.is_position_in_frustum(point):continue
            if team==1:
                if not t.seen:continue
                var delta:Vector3=t.center-cam.global_position
                if f.scenery(cam.global_position,delta.normalized(),delta.length()).hit:continue
            var at:=cam.unproject_position(point)
            if at.y<96. or at.x<11. or at.x>size.x-11.:continue
            if at.x<480. and at.y<(156. if site.op.mission else 126.):continue
            var q:=at
            if replaying() and replay_area().grow(22.).has_point(at):continue
            for k in 8:
                var overlap:=false
                for at_impact in impacts:
                    if q.distance_squared_to(at_impact)<39.*39.:overlap=true
                for prev in used:
                    if q.distance_squared_to(prev)<20.*20.:overlap=true
                if not overlap:break
                q-=Vector2(0,14.)
            if q.y<93. or (q.x<480. and q.y<(156. if site.op.mission else 126.)):continue
            var kind:=2 if team==1 else (0 if site.op.roster[t.uid].owner=="player" else 1)
            var col:Color=[MINT,BLUE,HOSTILE][kind]
            var near_aim:=q.distance_squared_to(center)<120.*120.
            if at.distance_to(q)>14.:stroke(q+Vector2.DOWN*2.,q+Vector2.DOWN*6.,col,Symbol.HAIR)
            Symbol.paint(self,q,kind,5.1 if near_aim else (7.7 if in_cab() else 8.6),alternate)
            used.append(q)
            if site.op.mission and site.op.mission.kind=="support" and t.uid in site.op.mission.protected:
                text(q+Vector2(0,-19),"接应",14,BLUE,1)
    if site.convoy:
        var goal:Vector3=site.convoy.aim_point()
        _waypoint(goal+Vector3.UP*2.45,"T",rig.position.distance_to(goal),BLUE if site.convoy.team==0 else HOSTILE,used)
    else:
        _waypoint(site.objective+Vector3.UP*6.5,"A",rig.position.distance_to(site.objective),tint,used)
        if site.op.mission and site.op.mission.kind=="recover":
            var task=site.op.mission
            _waypoint(task.CASE_AT+Vector3.UP*1.65,"B",rig.position.distance_to(task.CASE_AT),BLUE if task.sealed else AMBER,used)
