extends Node2D
## The paper is cached by CanvasItem. The player, designation, reported
## contacts and view cone are the only moving parts.
const Symbol=preload("symbols.gd")
const Repeater=preload("repeaters.gd")
const INK:=Color("f9ca79")
const PAPER:=Color("201c15")
var pixels_per_metre:=1.11
var extent:=Vector2(160,176)*pixels_per_metre
var blockout:=false
var hud

func setup(parent_hud):
    hud=parent_hud
    blockout=hud.site.data.get("key","")=="blockout"
    if blockout:
        pixels_per_metre=.5
        extent=hud.site.data.arena_extent*pixels_per_metre
    show_behind_parent=true
    hud.add_child(self)

func _draw():
    var r:=Rect2(Vector2.ZERO,extent)
    Repeater.glass(self,r.grow_individual(18,14,18,13),false)
    draw_rect(r.grow(1),PAPER)
    for item in hud.site.data.objects:
        if item[6] not in ["road","track"] and item[7] not in ["tank","solid","deck"]:continue
        var span:=Vector2(item[2],item[3])*pixels_per_metre
        var rect:=Rect2(Vector2(item[0],item[1])*pixels_per_metre-span*.5,span).intersection(r)
        if not rect.has_area():continue
        if item[6]=="road":draw_rect(rect,Color("51452b"))
        elif item[6]=="track":
            if span.x>span.y:
                var middle:=rect.get_center().y
                for off in [-1.,1.]:
                    draw_line(Vector2(rect.position.x,middle+off),Vector2(rect.end.x,middle+off),Color("b38a51"),.82)
                for xx in range(ceili(rect.position.x),floori(rect.end.x),5):
                    draw_line(Vector2(xx,middle-2),Vector2(xx,middle+2),Color("b38a51"),.76)
                continue
            var x:=rect.get_center().x
            for j in [-1.7,1.7]:
                draw_line(Vector2(x+j,rect.position.y),Vector2(x+j,rect.end.y),Color("b38a51"),.95)
            for y in range(ceili(rect.position.y),floori(rect.end.y),5):
                draw_line(Vector2(x-3,y),Vector2(x+3,y),Color("b38a51"),.7)
        elif item[7]=="tank":
            draw_circle(rect.get_center(),span.x*.5,Color("e9b16194"))
            draw_circle(rect.get_center(),span.x*.5,INK,false,.84,true)
        else:
            draw_rect(rect,Color("cf9f5170") if item[6]=="sill" else Color("ffb95b7d"))
            if rect.size.x>3. and rect.size.y>3.:draw_rect(rect,Color("ffcb789c"),false,.82)
    var tone:=Color("af814759")
    var grid:=(40. if blockout else 20.)*pixels_per_metre
    for i in range(1,ceili(extent.y/grid)):
        draw_line(Vector2(0,i*grid),Vector2(extent.x,i*grid),tone,.72)
    for i in range(1,ceili(extent.x/grid)):
        draw_line(Vector2(i*grid,0),Vector2(i*grid,extent.y),tone,.72)
    draw_rect(r,INK,false,1.)
    var bar:=50 if blockout else 20
    draw_rect(Rect2(2,extent.y-25,36,23),Color("251f16e8"))
    draw_rect(Rect2(2,2,18,27),Color("251f16e8"))
    draw_line(Vector2(7,extent.y-8),Vector2(7+bar*pixels_per_metre,extent.y-8),INK,2.)
    draw_string(hud.digits,Vector2(7,extent.y-12),preload("res://content/words.gd").display("%d m"%bar),HORIZONTAL_ALIGNMENT_LEFT,-1,10,INK)
    draw_string(hud.digits,Vector2(7,14),preload("res://content/words.gd").display("N"),HORIZONTAL_ALIGNMENT_LEFT,-1,13,INK)
    draw_colored_polygon(PackedVector2Array([Vector2(11,16),Vector2(8,27),Vector2(11,24),Vector2(14,27)]),INK)

func coord(p:Vector3)->Vector2:return Vector2(p.x,p.z)*pixels_per_metre

func signals(accent:Color,alt:bool):
    var w=hud
    var p:=position+coord(w.rig.position)
    var view:=Vector2.from_angle(w.site.gaze)
    var fan:=PackedVector2Array([p])
    var half:=atan(tan(deg_to_rad(w.cam.fov)*.5)*w.size.x/w.size.y)
    for i in range(-8,9):
        var d:=view.rotated(i*half/8.)
        var dist:=75.
        if absf(d.x)>.001:dist=minf(dist,((position.x if d.x<0 else position.x+extent.x)-p.x)/d.x)
        if absf(d.y)>.001:dist=minf(dist,((position.y if d.y<0 else position.y+extent.y)-p.y)/d.y)
        fan.append(p+d*maxf(0.,dist))
    w.draw_colored_polygon(fan,Color("fcb85e35"))
    w.draw_line(p,fan[9],Color("ffd379c9"),1.25,true)
    for i in [1,17]:w.draw_line(p,fan[i],Color("ffce7499"),1.,true)
    var site=w.site
    var occupied:=[p]
    if w.f.shared_roster:
        var goal:=position+coord(site.convoy.aim_point() if site.convoy else site.objective)
        if not site.convoy:
            w.draw_circle(goal,site.radius*pixels_per_metre,Color("f2b45732"))
            w.draw_circle(goal,site.radius*pixels_per_metre,Symbol.GOLD,false,1.2,true)
            if blockout:
                var label:=goal+Vector2(0,17 if p.y<goal.y else -17)
                w.draw_line(goal,label,Symbol.GOLD,1.)
                goal=label
        w.draw_circle(goal,8.25,PAPER)
        w.text(goal+Vector2(0,4),"T" if site.convoy else "A",12,accent,1,true)
        occupied.append(goal)
    var contacts:Array=w.f.walkers if w.f.shared_roster else w.f.targets
    for t in contacts:
        if t.node==w.rig or t.get("disabled",false) or not t.node.visible:continue
        var hostile:bool=not w.f.shared_roster or t.team==1
        if hostile and (w.f.shared_roster or w.f.mobile) and not t.seen:continue
        var at:=position+coord(t.center)
        var q:=Symbol.position_free(position+extent*.5,at,occupied,12. if blockout else 10.5,extent.length()*.5).clamp(position+Vector2.ONE*6,position+extent-Vector2.ONE*6)
        occupied.append(q)
        if q.distance_to(at)>3.:w.draw_line(at,q,Color("e9d0a0a0"),1.)
        var kind:=2 if hostile else (0 if site.op.roster[t.uid].owner=="player" else 1)
        Symbol.paint(w,q+Vector2(0,4.5),kind,6.3,alt)
    w.draw_circle(p,9.,PAPER)
    w.tri(p,Vector2.from_angle(w.rig.heading),8.55,Symbol.MINT)
    w.draw_circle(p,9.,Symbol.MINT,false,1.2,true)
    if w.rig.bearing:
        var turret:=Vector2.from_angle(w.rig.cabin_heading())
        w.stroke(p+turret*9.,p+turret*16.,Symbol.GOLD,1.6)
