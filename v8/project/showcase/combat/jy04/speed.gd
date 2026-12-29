extends Node2D
var deck
var needle:=-1.
var shown:=-1
var value:=0.0

func sync(v:float,dt:float):
    var alpha:=1.-exp(-dt*22.)
    var s:=v if needle<0. or absf(v-needle)<.003 else lerpf(needle,v,alpha)
    if absf(s-needle)>.00005 or shown!=roundi(v*10.):
        needle=s
        shown=roundi(v*10.)
        value=v
        queue_redraw()

func _draw():
    if needle<0.:return
    var axis:=Vector2(331,118)
    var dir:=Vector2.UP.rotated(-2.345+4.69*clampf(needle/7.,0.,1.))
    var glow:=Color("ffda96")
    draw_string(deck.hud.digits,Vector2(312,150),preload("res://content/words.gd").display("%.1f"%value),HORIZONTAL_ALIGNMENT_CENTER,38,13,glow)
    draw_line(axis-11*dir+Vector2(1.1,1.6),axis+51*dir+Vector2(1.1,1.6),Color("0e110f98"),2.75,true)
    draw_line(axis-12*dir,axis+dir*11,Color("eee2be"),3.,true)
    draw_line(axis+10*dir,axis+dir*51,Color("f8efcf"),1.9,true)
    draw_line(axis+31*dir,axis+dir*52,Color("ff6031"),1.65,true)
    draw_circle(axis,5.6,Color("171815"),true,-1,true)
    draw_circle(axis,4.,Color("ac9872"),true,-1,true)
    draw_circle(axis+Vector2(0,.45),3.,Color("383630"),true,-1,true)
    draw_arc(axis,3.8,-2.7,-.68,16,Color("eee1c1"),.92,true)
