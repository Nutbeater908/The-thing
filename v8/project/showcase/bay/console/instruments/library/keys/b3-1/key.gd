extends Control
## One switch, including the label, pilot lamp, travel and mechanical sounds.
## Momentary and heavy switches emit pressed once on release inside the cap.
signal pressed
signal toggled(active:bool)
signal key_down
signal key_up
signal sample_requested
signal finish_requested(direction:int)

@export var caption:="装甲":
	set(v):
		caption=v
		queue_redraw()
@export var legend:="Z":
	set(v):
		legend=v
		queue_redraw()
@export var up:Texture2D
@export var lock:Texture2D
@export var down:Texture2D
@export var sound_down:AudioStream
@export var sound_up:AudioStream
@export var recipe:Dictionary={}
@export var sound_enabled:=true
@export_range(-40.,0.,.5) var volume_db:=-3.
@export var disabled:=false:
	set(v):
		disabled=v
		if is_node_ready():
			if v:cancel()
			mouse_default_cursor_shape=CURSOR_ARROW if v else CURSOR_POINTING_HAND
			queue_redraw()
var engaged:=false
var held:=false
var hover:=false
var pressure:=0.
var stamp:=0.
var intensity:=0.
var bench_input:=false
var letter=SystemFont.new()
var number=SystemFont.new()
var speakers=[]
var role:int:
	get:return int(recipe.get("slot",0))
var paint_index:int:
	get:return int(recipe.get("material",0))

func _ready():
	mouse_filter=MOUSE_FILTER_STOP
	mouse_default_cursor_shape=CURSOR_ARROW if disabled else CURSOR_POINTING_HAND
	letter.font_names=PackedStringArray(["SimHei","Microsoft YaHei","Noto Sans CJK SC","DengXian"])
	letter.font_weight=700
	number.font_names=PackedStringArray(["Bahnschrift","Consolas","Lucida Console"])
	number.font_weight=600
	number.fallbacks=[letter]
	for i in 2:
		var p=AudioStreamPlayer.new()
		p.max_polyphony=3
		add_child(p)
		speakers.append(p)
	mouse_entered.connect(func():hover=true;set_process(true))
	mouse_exited.connect(func():hover=false;set_process(true))
	visibility_changed.connect(func():
		if not is_visible_in_tree():cancel())
	set_process(false)

func _has_point(point:Vector2)->bool:
	var bounds=Vector2(recipe.get("width",282),recipe.get("height",100))*size/Vector2(360,144)
	return Rect2((size-bounds)*.5,bounds).has_point(point)
func _gui_input(event):
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:push()
			else:release_key(_has_point(event.position))
			accept_event()
		elif event.pressed and bench_input:
			if event.button_index==MOUSE_BUTTON_RIGHT:sample_requested.emit()
			elif event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				finish_requested.emit(1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1)
			accept_event()
	if event is InputEventMouseMotion and held:
		hover=_has_point(event.position)
		set_process(true)
func _notification(what):
	if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT and held:cancel()
func sound(which:int):
	if not sound_enabled or not is_inside_tree():return
	var p=speakers[which]
	var stream=sound_up if which else sound_down
	if not stream:return
	if p.stream!=stream:p.stream=stream
	p.volume_db=volume_db
	p.play()

func push():
	if held or disabled:return
	held=true
	stamp=[.072,.085,.114][role]
	set_process(true)
	sound(0)
	key_down.emit()

func release_key(inside:=true):
	if not held:return
	held=false
	sound(1)
	key_up.emit()
	if inside and not disabled:
		if role==1:
			engaged=not engaged
			toggled.emit(engaged)
		pressed.emit()
	set_process(true)
func cancel():
	if held:release_key(false)
	stamp=0
	pressure=.55 if engaged else 0.
	queue_redraw()
func set_latched(v:bool):
	if role==1:
		engaged=v
		set_process(true)
func _process(delta:float):
	var target=1. if held or stamp>0. else .55 if engaged else 0.
	stamp=maxf(0.,stamp-delta)
	var shine=1. if hover and not disabled else 0.
	var duration:float=[.038,.052,.078][role] if target>pressure else [.073,.097,.132][role]
	pressure=move_toward(pressure,target,delta/duration)
	intensity=move_toward(intensity,shine,delta*10.)
	queue_redraw()
	if pressure==target and intensity==shine and stamp==0. and (held or target!=1.):set_process(false)
func glass(p:Vector2,k:float):
	var color=Color("ffad30")
	for r in range(27,9,-2):draw_circle(p,r,Color(color,.040*k),true,-1,true)
	draw_circle(p,9.5,Color("cb6711",k),true,-1,true)
	draw_circle(p,8.1,Color("ffb329",k),true,-1,true)
	draw_circle(p+Vector2(0,1),6.,Color("ffe990",k),true,-1,true)
	draw_circle(p+Vector2(-3,-3),2.43,Color("fff8d2",k),true,-1,true)
	draw_arc(p+Vector2(0,-1),7.,.72,2.5,12,Color(1.,1.,.8,.67*k),1.1,true)
func ink(t:String,p:Vector2,pen:Font,px:int,col:Color):
	var w=pen.get_string_size(preload("res://content/words.gd").display(t),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var place=p+Vector2(-.5*w,(pen.get_ascent(px)-pen.get_descent(px))*.5)
	draw_string(pen,place+Vector2(0,1.05),preload("res://content/words.gd").display(t),HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color(0.,0.,0.,.48))
	draw_string(pen,place,preload("res://content/words.gd").display(t),HORIZONTAL_ALIGNMENT_LEFT,-1,px,col)
func _draw():
	if not up or recipe.is_empty():return
	var factor=size/Vector2(360,144)
	draw_set_transform(size*.5,0.,factor)
	var progress=pressure if pressure>.06 else 0.
	var shape:Texture2D=down if progress>.80 else lock if progress>.28 else up
	var step=1. if progress>.80 else .55 if progress>.28 else 0.
	var value=.51 if disabled else 1.+.13*intensity
	var plate=Vector2(recipe.width,recipe.height)
	for i in range(9,0,-2):
		var shade=StyleBoxFlat.new()
		shade.set_corner_radius_all(11+i)
		shade.bg_color=Color(0,0,0,.132)
		draw_style_box(shade,Rect2(-plate*.5+Vector2(1,4),plate).grow(i*.89))
	draw_texture_rect(shape,Rect2(-180,-72,360,144),false,Color(value,value,value,1))
	var y=-float(recipe.center)+float(recipe.stroke)*step
	var pale=paint_index in [0,1,4]
	var tint=Color("f4e9ce") if pale else Color("282722")
	if disabled:tint=tint.darkened(.4) if pale else Color("443e30")
	var title=caption.substr(0,1)+" "+caption.substr(1) if caption.length()==2 else caption
	var px=32 if role!=2 else 31
	while px>12 and letter.get_string_size(preload("res://content/words.gd").display(title),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>recipe.key*2-47:px-=1
	ink(title,Vector2(-2,y),letter,px,tint)
	ink(legend,Vector2(recipe.key,y-.5),number,22 if legend.length()<=2 else 15,Color("efe5ca") if not disabled else Color("887f65"))
	if role==1 and engaged and not disabled:
		glass(Vector2(recipe.lamp,y-3.2),1.)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
