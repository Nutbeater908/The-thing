extends Control
signal button_down
signal details_requested
const M=preload("metal.gd")
var kind:=""
var slot:=""
var picked:=false
var lit:=true
var caption:=""
var sub:=""
var picture:Texture2D
var down:=false
var start:=Vector2.ZERO
var over:=false
var compact:=false
func _ready():
	mouse_filter=Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	size_flags_horizontal=SIZE_EXPAND_FILL
	mouse_entered.connect(func(): over=true;queue_redraw())
	mouse_exited.connect(func(): over=false;queue_redraw())
func restyle():queue_redraw()
func _gui_input(e):
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
		if e.pressed:
			down=true
			start=e.position
		elif down:
			down=false
			if Rect2(Vector2.ZERO,size).has_point(e.position):details_requested.emit()
		accept_event()
	if e is InputEventMouseMotion and down and slot=="" and e.position.distance_to(start)>6.:
		down=false
		if e.button_mask&MOUSE_BUTTON_MASK_LEFT:
			button_down.emit()
			accept_event()
func _draw():
	var w=size.x
	var h=size.y
	var line:=M.GOLD if picked else Color("b9b49a") if over else Color("141714")
	var bg:=Color("423b28") if picked else Color("28302a") if over else Color("181f1b")
	draw_style_box(M.box(bg,line,4,2,1),Rect2(Vector2.ZERO,size))
	draw_line(Vector2(3,h),Vector2(w-3,h),Color("78806e"),1.)
	if picked:draw_rect(Rect2(2,4,3,h-8),M.GOLD)
	var plane:=Rect2(7,5,w-14 if compact else 88,h-32 if compact else h-10)
	var tint:=Color(.78,.88,.8,.084)
	for y in range(7,int(plane.size.y),14):draw_line(plane.position+Vector2(1,y),plane.position+Vector2(plane.size.x-1,y),tint)
	for x in range(8,int(plane.size.x),14):draw_line(plane.position+Vector2(x,1),plane.position+Vector2(x,plane.size.y-1),tint)
	var f=get_theme_default_font()
	if picture:
		var ratio=minf(plane.size.x/picture.get_width(),plane.size.y/picture.get_height())
		var extent=picture.get_size()*ratio
		draw_texture_rect(picture,Rect2(plane.get_center()-extent*.5,extent),false,Color(1.19,1.16,1.09))
	else:
		draw_arc(plane.get_center(),17,0,TAU,32,Color("69705f"),1.5,true)
		for d in [Vector2.UP,Vector2.LEFT]:draw_line(plane.get_center()-d*8,plane.get_center()+d*8,M.OFF,1.5)
	if compact:
		draw_string(f,Vector2(2,h-10),preload("res://content/words.gd").display(caption),HORIZONTAL_ALIGNMENT_CENTER,w-4,14,M.GOLD if picked else M.TEXT)
		return
	var x=104
	draw_line(Vector2(95,11),Vector2(95,h-11),Color("565b4d"))
	draw_string(f,Vector2(x,roundf(h*.5)-6),preload("res://content/words.gd").display(sub),HORIZONTAL_ALIGNMENT_LEFT,w-x-24,14,M.GOLD if picked else Color("b0bbac"))
	draw_string(f,Vector2(x,roundf(h*.5)+20),preload("res://content/words.gd").display(caption),HORIZONTAL_ALIGNMENT_LEFT,w-x-4,17,M.GOLD if picked else M.TEXT)
	M.lamp(self,Vector2(w-17,roundf(h*.5)-11),M.GOLD if picked else M.MINT,picked or lit)
