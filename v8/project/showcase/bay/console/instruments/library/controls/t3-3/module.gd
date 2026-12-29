extends Control
## Self-contained instrument. A linked input is intentionally silent.
signal changed(value:float)
signal cover_changed(open:bool)
signal sample_requested
signal inspecting
@export var profile:Dictionary
@export var atlas:Texture2D
@export var act:AudioStream
@export var alt:AudioStream
@export var tick:AudioStream
@export var legend:="READY":
	set(t):
		legend=t
		queue_redraw()
@export var sound_enabled:=true
@export_range(-40.,0.,.5) var volume_db:=-3.
@export var interactive:=true:
	set(v):
		interactive=v
		if not v:cancel_drag()
		if is_node_ready():cursor()
@export_range(0.,1.,.01) var brightness:=1.:
	set(b):
		brightness=clampf(b,0.,1.)
		wake()
@export var initial_value:=0.
var value:=0.
var cover_open:=false
var bench_input:=false
var hovering:=false
var dragging:=false
var slid:=false
var origin:=Vector2.ZERO
var original:=0.
var angle_drag:=false
var previous_angle:=0.
var running_angle:=0.
var level:=0.
var stage:=0.
var phase:=0.
var highlight:=0.
var last_rub:=-100
var typeset=SystemFont.new()
var captions=SystemFont.new()
var speakers=[]
var kind:String:
	get:return str(profile.get("id","l1-0")).left(2)
var family:String:
	get:return kind[0]
var finish:int:
	get:return int(str(profile.get("id","l1-0"))[3])
var limit:float:
	get:return float({"l1":2,"l2":2,"l3":2,"t1":1,"t2":2,"t3":1,"r1":100,"r2":5,"r3":3}.get(kind,1))

func _ready():
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	typeset.font_names=PackedStringArray(["Bahnschrift","Consolas","Arial"])
	typeset.font_weight=650
	captions.font_names=PackedStringArray(["Bahnschrift","Microsoft YaHei","Noto Sans CJK SC"])
	captions.font_weight=720
	for j in 3:
		var sound=AudioStreamPlayer.new()
		sound.max_polyphony=3
		speakers.append(sound)
		add_child(sound)
	cursor()
	mouse_entered.connect(func():hovering=true;wake();inspecting.emit())
	mouse_exited.connect(func():hovering=false;wake())
	visibility_changed.connect(func():
		if not is_visible_in_tree():cancel_drag())
	set_value(initial_value)
	snap()
func cursor():
	mouse_default_cursor_shape=(CURSOR_DRAG if family=="r" else CURSOR_POINTING_HAND) if interactive else CURSOR_ARROW
	mouse_filter=MOUSE_FILTER_STOP if interactive or bench_input else MOUSE_FILTER_IGNORE
func wake():
	if is_inside_tree():
		set_process(true)
		queue_redraw()
func sound(index:int,pitch:=1.):
	if not sound_enabled or speakers.size()<3:return
	var player=speakers[index]
	var clip=[act,alt,tick][index]
	if not clip:return
	if player.stream!=clip:player.stream=clip
	player.volume_db=volume_db
	player.pitch_scale=pitch
	player.play()
func set_value(number:float):
	var next=clampf(number,0.,limit)
	if kind!="r1":next=roundf(next)
	if kind=="t3" and next>0.:cover_open=true
	if next!=value:phase=0.
	value=next
	wake()
func set_cover(open:bool):
	if kind!="t3":return
	if not open:set_value(0.)
	cover_open=open
	wake()
func flip_cover():
	if kind!="t3" or not interactive:return
	var was=value
	set_cover(not cover_open)
	sound(1 if cover_open else 2)
	cover_changed.emit(cover_open)
	if value!=was:changed.emit(value)
func user_set(number:float):
	if not interactive or (kind=="t3" and not cover_open):return
	var old=value
	set_value(number)
	if value==old:return
	if family=="l":sound(0 if value else 1)
	elif kind=="t2":sound(2 if value==1 else 0 if value else 1)
	elif kind=="t3":sound(0,1. if value else .9)
	elif family=="t":sound(0 if value else 1)
	elif kind=="r1":
		if value==0. or value==100.:sound(2)
		elif Time.get_ticks_msec()-last_rub>48:
			last_rub=Time.get_ticks_msec()
			sound(0 if value>old else 1,.94+.12*fmod(value*.233,1.))
	else:sound(0 if value>old else 1,.965+value*.018)
	changed.emit(value)
func step(direction:int):
	if not interactive:return
	if kind=="t3" and not cover_open:return
	if family=="l":user_set(wrapi(int(value)+direction,0,3))
	else:user_set(value+direction*(5 if kind=="r1" else 1))
func activate():
	if not interactive:return
	if family=="l" or kind=="t2":user_set(wrapi(int(value)+1,0,3))
	elif kind=="t3" and not cover_open:flip_cover()
	elif family=="t":user_set(1.-value)
	else:user_set(value+(10 if kind=="r1" else 1) if value<limit else 0.)
func cancel_drag():
	dragging=false
	slid=false
func _notification(what):
	if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:cancel_drag()
func logical(point:Vector2)->Vector2:
	return (point-size*.5)*(192./maxf(minf(size.x,size.y),1.))
func _has_point(point:Vector2)->bool:
	var p=logical(point).abs()
	match kind:
		"l1":return p.length()<=66
		"l2":return p.length()<=76
		"l3":return p.x<92 and p.y<58
		"t3":return p.x<74 and p.y<93
	return p.length()<94
func begin(p:Vector2):
	if not interactive:return
	origin=p
	original=value
	angle_drag=family=="r" and p.length()>=48.
	previous_angle=atan2(p.x,-p.y)
	running_angle=clampf(previous_angle,-.75*PI,.75*PI)
	dragging=true
	slid=false
func slide(p:Vector2):
	if not dragging:return
	var offset=p-origin
	if offset.length()<5 and not slid:return
	slid=true
	if family=="r":
		if angle_drag:
			if p.length()<20.:return
			var angle=atan2(p.x,-p.y)
			running_angle=clampf(running_angle+angle_difference(previous_angle,angle),-.75*PI,.75*PI)
			previous_angle=angle
			user_set((running_angle/(PI*1.5)+.5)*limit)
		else:
			var travel=(offset.x-offset.y)*limit/145.
			user_set(original+travel)
	elif family=="t" and not (kind=="t3" and (not cover_open or origin.y< -40)):
		if kind=="t2":user_set(original-roundf(offset.y/38.))
		elif absf(offset.y)>10:user_set(1. if offset.y<0 else 0.)
func end(p:Vector2,inside:bool):
	if not dragging:return
	dragging=false
	if not inside:return
	if kind=="t3" and (not cover_open or origin.y< -40):
		if not slid or (p.y-origin.y)*(1 if cover_open else -1)>12:flip_cover()
		return
	if slid:return
	if family=="r":
		if p.length()<22.:activate()
		else:user_set((clampf(rad_to_deg(atan2(p.x,-p.y)),-135.,135.)+135.)*limit/270.)
	else:activate()
func _gui_input(e):
	if e is InputEventMouseButton:
		if bench_input and e.pressed and e.button_index==MOUSE_BUTTON_RIGHT:
			sample_requested.emit()
			accept_event()
			return
		if not interactive:return
		if e.button_index==MOUSE_BUTTON_LEFT:
			if e.pressed:begin(logical(e.position))
			else:end(logical(e.position),_has_point(e.position))
			accept_event()
		elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			step(1 if e.button_index==MOUSE_BUTTON_WHEEL_UP else -1)
			accept_event()
	elif e is InputEventMouseMotion and dragging:
		slide(logical(e.position))
		accept_event()
func stage_target()->float:
	if kind=="t3":return (2.+4.*value) if cover_open else 0.
	if family=="t":return 4.*value/limit
	if kind in ["r2","r3"]:return value
	return 0.
func lamp_target()->float:
	return brightness if value==1 or (value==2 and phase<.44) else 0.
func snap():
	stage=stage_target()
	level=lamp_target() if family=="l" else 0.
	wake()
func _process(dt):
	var blink=family=="l" and value==2
	if blink:phase=fmod(phase+dt,.98)
	var light=lamp_target() if family=="l" else 0.
	var dst=stage_target()
	var sheen=1. if hovering and interactive else 0.
	highlight=move_toward(highlight,sheen,dt*12.)
	level=move_toward(level,light,dt*(16 if light>level else 9))
	if family=="r":stage=dst
	else:
		var guard_move=kind=="t3" and (stage<2. or (dst<2. and stage<=2.))
		if kind=="t3" and dst==0. and stage>2.:dst=2.
		stage=move_toward(stage,dst,dt*(13. if guard_move else 45.))
	queue_redraw()
	if not blink and level==light and stage==stage_target() and highlight==sheen:set_process(false)
func display()->String:
	if kind=="t3":return "已合盖" if not cover_open else "接通" if value else "开盖 · 断开"
	if family=="l":return ["熄灭","常亮","闪烁"][int(value)]
	if kind=="t2":return ["断开","自动","接通"][int(value)]
	if kind=="t1":return "接通" if value else "断开"
	if kind=="r1":return "%03d %%"%roundi(value)
	return "%d / %d"%[int(value)+1,int(limit)+1]
func writing(p:Vector2,s:String,sz:int,ink:Color,face:Font):
	var w=face.get_string_size(preload("res://content/words.gd").display(s),HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x
	var at=p+Vector2(-w*.5,(face.get_ascent(sz)-face.get_descent(sz))*.5)
	draw_string(face,at+Vector2(0,1),preload("res://content/words.gd").display(s),HORIZONTAL_ALIGNMENT_LEFT,-1,sz,Color(0,0,0,.36))
	draw_string(face,at,preload("res://content/words.gd").display(s),HORIZONTAL_ALIGNMENT_LEFT,-1,sz,ink)
func paint_frame(n:int,tint:Color):
	var unit=atlas.get_height()
	draw_texture_rect_region(atlas,Rect2(-96,-96,192,192),Rect2(n*unit,0,unit,unit),tint)
func gauge():
	var marks=40 if kind=="r1" else int(limit)
	var pale=Color("dfd9ba")
	var base=Color("1a1c19")
	draw_arc(Vector2.ZERO,68.,deg_to_rad(-225),deg_to_rad(45),96,base,2.6,true)
	for i in marks+1:
		var d=Vector2.UP.rotated(deg_to_rad(-135.+270.*i/marks))
		var large=kind!="r1" or i%5==0
		var color=Color("f7bf60") if large and i==roundi(value*marks/limit) else pale
		draw_line(d*(59 if large else 64),d*(72 if large else 68),color,2.75 if large else 1.25,true)
		if kind!="r1" or i%10==0:
			writing(d*84,str(roundi(i*2.5)) if kind=="r1" else str(i+1),12 if kind=="r1" else 15,color,typeset)
func _draw():
	if not atlas or profile.is_empty():return
	var zoom=minf(size.x,size.y)/192.
	draw_set_transform(size*.5,0.,Vector2.ONE*zoom)
	var radius=float({"l1":51,"l2":65,"l3":0,"t1":72,"t2":0,"t3":0}.get(kind,54))
	var rect_size=Vector2(170,94) if kind=="l3" else Vector2(120,147) if kind=="t2" else Vector2(116,148)
	for i in range(12,0,-2):
		var color=Color(0.,0.,0.,.114)
		if radius>0:draw_circle(Vector2(1,5),radius+i*.72,color,true,-1,true)
		else:
			var shade=StyleBoxFlat.new()
			shade.set_corner_radius_all(10+i)
			shade.bg_color=color
			draw_style_box(shade,Rect2(rect_size*-.5+Vector2(1,4),rect_size).grow(i*.68))
	if family=="r":gauge()
	var mult=1.+highlight*.14
	paint_frame(roundi(stage),Color(mult,mult,mult))
	if family=="l":
		if level>0:
			paint_frame(1,Color(1,1,1,level))
			var glow=Color(["51ee7a","ffad32","ff4f33","fff1be"][finish])
			if kind!="l3":
				for r in range(11,0,-1):
					draw_circle(Vector2.ZERO,32.+r*3.+(6 if kind=="l2" else 0),Color(glow,level*.019),true,-1,true)
		if kind=="l3":
			var px=25
			while px>9 and captions.get_string_size(preload("res://content/words.gd").display(legend),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>110.:px-=1
			writing(Vector2.ZERO,legend,px,Color("171a11") if level>.24 else Color("aaa99b"),captions)
	elif kind=="r1":
		var d=Vector2.UP.rotated(deg_to_rad(-135.+2.7*value))
		draw_line(d*13,d*43,Color("11130f") if finish==2 else Color("fff3d4"),4.,true)
		draw_circle(d*39,2.7,Color("1a1916") if finish==2 else Color("f4c663"),true,-1,true)
	draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)
