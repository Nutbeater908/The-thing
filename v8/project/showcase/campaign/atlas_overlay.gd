extends Control
## Screen-space layer. Crowded unit counters fan out, with leaders to actual positions.
const INK:=Color("10191c")
const FG:=Color("eeeade")
const GOLD:=Color("ffd170")
const TEAM:=[Color("72dafa"),Color("ff9279")]
const FILL:=[Color("164359"),Color("602e26")]
const FIRE:=Color("ffb74d")
const FONT:=14
const HIT:=Vector2(24,21)
var map
var face:=SystemFont.new()
var numbers:=SystemFont.new()
var labels:Dictionary={}
var anchors:Dictionary={}
var pins:Dictionary={}
var notices:Dictionary={}
var _reserved:Array[Rect2]=[]
var _view:=Rect2()
var _static:=Node2D.new()

func setup(host):
    map=host
    face.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC"])
    face.font_weight=600
    numbers.font_names=PackedStringArray(["Bahnschrift","Consolas","Microsoft YaHei"])
    add_child(_static)
    _static.show_behind_parent=true
    _static.draw.connect(_draw_infrastructure)

func update_camera():
    _static.queue_redraw()
    layout()

func _space(r:Rect2)->bool:
    for other in _reserved:
        if r.intersects(other):return false
    return true

func _locate(p:Vector2)->Vector2:
    var best:=p
    for ring in 5:
        var count:=maxi(1,ring*8)
        for j in count:
            var at:Vector2=(p+Vector2.from_angle(TAU*j/count)*HIT*ring).round()
            if _space(Rect2(at-HIT*.5,HIT)):
                return at
    return best.round()

func layout():
    if not map:return
    anchors.clear()
    pins.clear()
    labels.clear()
    _reserved.clear()
    _view=Rect2(Vector2.ZERO,map.size).grow(64)
    var pilot:Vector2=map.project(map.player)
    _reserved.append(Rect2(pilot-Vector2(15,15),Vector2(30,30)))
    for site in map.sim.sites:
        var pos:Vector2=map.project(site.pos).round()
        if not _view.has_point(pos):continue
        anchors[site.id]=pos
        _reserved.append(Rect2(pos-Vector2(13,13),Vector2(26,26)))
    for u in map.sim.units:
        if u.hp<=0:continue
        var origin:Vector2=map.project(u.pos)
        if not _view.has_point(origin):continue
        var mark:=_locate(origin)
        pins[u.id]=mark
        _reserved.append(Rect2(mark-HIT*.5,HIT))
    notices.clear()
    if map.dispatch:
        for job in map.dispatch.jobs:
            if job.team!=map.dispatch.player_side and job.id!=map.highlighted_job:continue
            var src:Vector2=map.project(job.pos)
            if not _view.has_point(src):continue
            var p:=_locate(src)
            notices[job.id]=p
            _reserved.append(Rect2(p-HIT*.5,HIT))
    for site in map.sim.sites:
        if not anchors.has(site.id):continue
        var at:Vector2=anchors[site.id]
        var width:=ceili(face.get_string_size(preload("res://content/words.gd").display(site.name),HORIZONTAL_ALIGNMENT_LEFT,-1,FONT).x)+13
        var dims:=Vector2(width,21)
        var best:=Rect2(at+Vector2(15,-10),dims)
        for shift in [Vector2(17,-10),Vector2(-width-17,-10),Vector2(-width*.5,17),Vector2(-width*.5,-37),Vector2(17,13),Vector2(-width-17,13),Vector2(17,-34),Vector2(-width-17,-34)]:
            var r:=Rect2((at+shift).round(),dims)
            if _space(r) and Rect2(Vector2.ZERO,map.size).encloses(r):
                best=r
                break
        if not _space(best) and map.selected_site!=site.id:continue
        labels[site.id]=best
        _reserved.append(best.grow(2.))
    queue_redraw()

func pick_unit(local:Vector2)->int:
    for id in pins:
        if Rect2(pins[id]-HIT*.5,HIT).has_point(local):return id
    return -1

func pick_site(local:Vector2)->int:
    for id in anchors:
        if local.distance_to(anchors[id])<=14. or (labels.has(id) and labels[id].has_point(local)):return id
    return -1

func _path(line:PackedVector2Array)->PackedVector2Array:
    var pts:=PackedVector2Array()
    for j in range(1,line.size()):
        var a:=line[j-1]
        var b:=line[j]
        var n:=maxi(1,ceili(a.distance_to(b)*6))
        for k in n:pts.append(map.project(a.lerp(b,float(k)/n)))
    pts.append(map.project(line[-1]))
    return pts

func _draw_infrastructure():
    if not map:return
    if map.modeled:
        _frontline()
        return
    var s:float=map.ppm
    var zoom:float=map.zoom
    var river:=_path(map.sector.river)
    var water_width:float=s*map.tilt*.60
    _static.draw_polyline(river,Color("709c9a"),water_width+2.4,true)
    _static.draw_polyline(river,Color("0a212c"),water_width+1.,true)
    _static.draw_polyline(river,Color("17445a"),water_width*.72,true)
    _static.draw_polyline(river,Color("295769"),water_width*.34,true)
    for road in map.sector.roads:
        var pts:=_path(road)
        _static.draw_polyline(pts,Color("162224b0"),2.5+zoom,true)
        _static.draw_polyline(pts,Color("d1c4a58e"),.6+zoom*.83,true)
    for rail in map.sector.rails:
        var pts:=_path(rail)
        _static.draw_polyline(pts,Color("09151ae6"),2.8+zoom,true)
        _static.draw_polyline(pts,Color("a1b3b2c5"),.8+zoom*.34,true)
        for i in range(1,pts.size()):
            var p:=pts[i]
            var d:=(pts[i]-pts[i-1]).normalized().orthogonal()*(2.+zoom*.65)
            _static.draw_line(p-d,p+d,Color("0a181ccb"),1.3,true)
    for site in map.sim.sites:
        if site.kind!="bridge":continue
        var top:Vector2=map.project(site.pos-Vector2(0,.65))
        var bottom:Vector2=map.project(site.pos+Vector2(0,.65))
        _static.draw_line(top,bottom,Color("141e22"),zoom*5.+6.)
        _static.draw_line(top,bottom,Color("c0b59e"),zoom*5.+3.)
        _static.draw_line(top,bottom,Color("545551"),zoom*5.)

func _frontline():
    # Contours of the campaign's live half-kilometre ownership grid.
    var cells:PackedInt32Array=map.sim.control
    if cells.size()!=3600:return
    var strokes:=PackedVector2Array()
    for y in 60:
        for x in 60:
            var i:=60*y+x
            var id:=cells[i]
            var p:=Vector2(x,y)*.5
            if x<59 and cells[i+1]!=id:
                strokes.append(map.project(p+Vector2(.5,0)))
                strokes.append(map.project(p+Vector2(.5,.5)))
            if y<59 and cells[i+60]!=id:
                strokes.append(map.project(p+Vector2(0,.5)))
                strokes.append(map.project(p+Vector2(.5,.5)))
    if not strokes.is_empty():
        _static.draw_multiline(strokes,Color("34241ea5"),3.,true)
        _static.draw_multiline(strokes,Color("fcd280e0"),1.4,true)

func _text(at:Vector2,s:String,col:Color=FG,px:int=FONT,use_num:=false):
    var f=numbers if use_num else face
    draw_string(f,at.round(),preload("res://content/words.gd").display(s),HORIZONTAL_ALIGNMENT_LEFT,-1,px,col)

func _dot(p:Vector2,r:float,color:Color):
    draw_circle(p,r,color,true,-1,true)

func _ring(p:Vector2,r:float,color:Color,w:=1.5):
    draw_circle(p,r,color,false,w,true)

func _line(a:Vector2,b:Vector2,col:Color,w:=1.):
    draw_line(a,b,col,w,true)

func _tile(at:Vector2,extent:Vector2,c:Color):
    draw_rect(Rect2(at,extent),c)

func _symbol(kind:String,at:Vector2,color:Color):
    draw_set_transform(at)
    match kind:
        "hq":
            _line(Vector2(-4,6),Vector2(-4,-6),color,1.8)
            draw_colored_polygon(PackedVector2Array([Vector2(-4,-6),Vector2(6,-6),Vector2(3,-3),Vector2(6,0),Vector2(-4,0)]),color)
        "rail":
            for x in [-3,3]:_line(Vector2(x,-6),Vector2(x,6),color,1.6)
            for y in [-4,0,4]:_line(Vector2(-6,y),Vector2(6,y),color,1.4)
        "bridge":
            draw_arc(Vector2(0,4),6,PI,TAU,12,color,1.5,true)
            _line(Vector2(-7,-4),Vector2(7,-4),color,1.5)
            for x in [-6,6]:_line(Vector2(x,-5),Vector2(x,5),color,1.6)
        "factory":
            _tile(Vector2(-6,0),Vector2(12,5),color)
            _tile(Vector2(3,-6),Vector2(3,7),color)
            for x in [-6,-2]:
                draw_colored_polygon(PackedVector2Array([Vector2(x,0),Vector2(x+4,-4),Vector2(x+4,0)]),color)
        "fort":
            _tile(Vector2(-6,-3),Vector2(12,8),color)
            for x in [-6,-1,4]:_tile(Vector2(x,-6),Vector2(2,4),color)
            _tile(Vector2(-1,1),Vector2(2,4),INK)
        "depot":
            for p in [Vector2(-2,-5),Vector2(-5,1),Vector2(1,1)]:_tile(p,Vector2(4,4),color)
        _:
            for x in [-5,1]:
                for y in [-5,1]:_tile(Vector2(x,y),Vector2(4,4),color)
    draw_set_transform(Vector2.ZERO)

func _site(site):
    var p:Vector2=anchors[site.id]
    var col:Color=TEAM[site.owner]
    var selected:bool=site.id==map.selected_site
    var r:=13. if site.kind=="hq" else 10.
    _dot(p,r+2.,INK)
    _dot(p,r,FILL[site.owner])
    _ring(p,r,col,1.6)
    if selected:_ring(p,r+5.,GOLD,2.)
    if site.progress>.001:
        draw_arc(p,r+3.,-PI*.5,TAU*site.progress-PI*.5,48,TEAM[1-site.owner],2.7,true)
    _symbol(site.kind,p,FG)
    if labels.has(site.id):
        var box:Rect2=labels[site.id]
        var nearest:=box.get_center()
        _line(p.direction_to(nearest)*r+p,nearest,col,1.3)
        draw_rect(box,Color("0a1418e6"))
        _tile(box.position,Vector2(2,box.size.y),GOLD if selected else col)
        _text(box.position+Vector2(7,16),site.name,GOLD if selected else FG)

func _fight(u):
    if u.foe<0 or not pins.has(u.foe):return
    if u.foe<u.id and map.sim.units[u.foe].foe==u.id:return
    var a:Vector2=pins[u.id]
    var b:Vector2=pins[u.foe]
    _line(a,b,INK,4.)
    _line(a,b,FIRE,2.)
    var mid:Vector2=(a+b)*.5
    _dot(mid,8.,Color("562406"))
    for i in 4:
        var d:=Vector2.from_angle(PI*i/4.)
        var r:=8 if i%2 else 4
        _line(mid-d*r,mid+d*r,FIRE,2.)
    _dot(mid,2.,Color.WHITE)

func _counter(u):
    var p:Vector2=pins[u.id]
    var col:Color=TEAM[u.team]
    var active:bool=map.selected_unit==u.id
    var box:=Rect2(p-Vector2(10,7),Vector2(20,14))
    draw_rect(box.grow(2.),INK)
    draw_rect(box,FILL[u.team])
    draw_rect(box,col,false,1.4)
    if active:draw_rect(box.grow(4.),GOLD,false,1.8)
    # Armoured formation oval. The underbar is the number of surviving chassis.
    draw_arc(p+Vector2(-3,0),3.,PI*.5,PI*1.5,8,col,1.4,true)
    draw_arc(p+Vector2(3,0),3.,-PI*.5,PI*.5,8,col,1.4,true)
    for y in [-3,3]:_line(p+Vector2(-3,y),p+Vector2(3,y),col,1.4)
    _tile(p+Vector2(-10,9),Vector2(20,2),INK)
    _tile(p+Vector2(-10,9),Vector2(minf(20,u.hp*2.),2),col if u.supply>20 else FIRE)

func pick_job(local:Vector2)->int:
    for key in notices:
        if Rect2(notices[key]-HIT*.5,HIT).has_point(local):return key
    return -1

func _contracts():
    if not map.dispatch:return
    for key in notices:
        var task:Dictionary=map.dispatch.find(key)
        if task.is_empty():continue
        var selected:bool=map.highlighted_job==key or map.dispatch.active_id==key
        var p:Vector2=notices[key]
        var pos:Vector2=map.project(task.pos)
        var c:Color=GOLD if selected else TEAM[task.team]
        if p.distance_to(pos)>3.:
            _line(p,pos,INK,2.5)
            _line(p,pos,c,1.)
        if task.convoy>=0:
            for truck in map.dispatch.convoys:
                if truck.id!=task.convoy:continue
                var side:Color=TEAM[truck.team]
                if selected:
                    var line:=PackedVector2Array([truck.pos])
                    line.append_array(truck.path.slice(truck.leg))
                    if line.size()>1:draw_polyline(_path(line),Color(side,.84),2.,true)
                _tile(p-Vector2(11,9),Vector2(22,18),INK)
                _tile(p-Vector2(9,5),Vector2(11,8),side)
                _tile(p+Vector2(3,-3),Vector2(5,6),side)
                for offset in [-6.,5.]:_dot(p+Vector2(offset,5),2.,side)
                break
        else:
            _dot(p,10.,INK)
            _ring(p,8.5,c)
            var glyph:="援" if task.kind=="support" else "防"
            _text(p+Vector2(-6,4.5),glyph,c,12)
        if selected:
            _ring(p,14.,GOLD,1.9)
            _ring(pos,3.,GOLD,1.)

func _orders():
    if map.selected_point.is_finite():
        var cursor:Vector2=map.project(map.selected_point)
        _ring(cursor,8.,INK,3.)
        _ring(cursor,8.,GOLD)
        for i in 4:
            var axis:=Vector2.from_angle(i*PI*.5)
            _line(cursor+axis*4.,cursor+axis*14.,GOLD,1.4)
    if map.selected_unit>=0:
        var unit=map.sim.units[map.selected_unit]
        var march:PackedVector2Array=unit.get("path",PackedVector2Array())
        var leg:int=unit.get("leg",0)
        if leg<march.size():
            var path:=PackedVector2Array([unit.pos])
            path.append_array(march.slice(leg))
            var line:=_path(path)
            draw_polyline(line,INK,3.6,true)
            draw_polyline(line,GOLD,1.3,true)
            _ring(line[-1],6.,GOLD)
    var at:Vector2=map.project(map.player)
    if map.route.size()>0:
        var line:=PackedVector2Array([map.player])
        line.append_array(map.route)
        var points:=_path(line)
        draw_polyline(points,INK,4.,true)
        draw_polyline(points,GOLD,2.,true)
        _ring(points[-1],8.,GOLD)
        _dot(points[-1],2.,GOLD)
        for turn in map.route:_dot(map.project(turn),2.5,GOLD)
    for u in map.sim.units:
        if not pins.has(u.id):continue
        var q:Vector2=map.project(u.pos)
        var p:Vector2=pins[u.id]
        if q.distance_to(p)>6:
            _line(q,p,INK,3.)
            _line(q,p,TEAM[u.team],1.2)
            _dot(q,2.5,TEAM[u.team])
    for u in map.sim.units:
        if pins.has(u.id):_fight(u)

func _player():
    var p:Vector2=map.project(map.player)
    var facing:=Vector2.UP
    if map.route.size()>0:
        var target:Vector2=map.project(map.route[0])
        if p.distance_to(target)>.1:facing=p.direction_to(target)
    var side:=facing.orthogonal()
    var ray:=PackedVector2Array([p+facing*10,p-facing*7+side*7,p-facing*4,p-facing*7-side*7])
    _dot(p,15.,INK)
    _ring(p,13.6,GOLD,1.5)
    draw_colored_polygon(ray,GOLD)
    for i in 4:
        var dir:=Vector2.from_angle(i*PI*.5)
        _line(p+dir*13.,p+dir*18.,GOLD,2.)

func _guide():
    var a:Vector2=map.project(Vector2.ZERO)
    var b:Vector2=map.project(Vector2(30,30))
    var muted:=Color("97acae")
    if not map.modeled:draw_rect(Rect2(a,b-a),Color("738786"),false,1.)
    for km in range(0,31,5):
        var x:=lerpf(a.x,b.x,km/30.)
        var y:=lerpf(a.y,b.y,km/30.)
        _text(Vector2(x-6,13),"%02d"%km,muted,12,true)
        if km>0 and km<30:_text(Vector2(3,y+4),"%02d"%km,muted,12,true)
    var p:=Vector2(size.x-49,46)
    _dot(p,20,Color("0c171bd2"))
    _ring(p,19,muted,1.)
    _text(p+Vector2(-4,-4),"N",FG,12,true)
    _line(p+Vector2(-6,11),p+Vector2(0,0),FG,2.)
    _line(p+Vector2(6,11),p+Vector2(0,0),FG,2.)
    var steps:=2 if map.ppm<75. else 1
    p=Vector2(38,size.y-37)
    var span:float=steps*map.ppm
    _tile(p-Vector2(8,15),Vector2(span+62,23),Color("0c171bd2"))
    _text(p+Vector2(span+6,1),"%d km"%steps,FG,13,true)
    _tile(p-Vector2(0,5),Vector2(span,4),muted)
    _tile(p-Vector2(0,5),Vector2(span*.5,4),FG)

func _draw():
    if not map:return
    _guide()
    _orders()
    for site in map.sim.sites:
        if anchors.has(site.id):_site(site)
    for unit in map.sim.units:
        if pins.has(unit.id):_counter(unit)
    _contracts()
    _player()
