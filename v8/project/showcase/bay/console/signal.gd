extends Control
## ZS-6 monochrome signal. The host supplies the glass, keycaps and controls.
const Fit=preload("../fit.gd")
const Rack=preload("rack_diagram.gd")
const Dots=preload("crt/dot_type.gd")
const ORIGIN="res://showcase/bay/console/"
const WINDOW=Rect2(24,58,252,147)
var dots=Dots.new()
var bay
var title=""
var code=""
var status=""
var rows=[]
var parts=[]
var bounds:=Rect2()
var weapon_diagram
var outlines=[]
var sprites:Dictionary={}
var sections:Dictionary={}
var field

func crt_diagram()->Rect2:
	return WINDOW.grow(4.)

func configure(host):
	bay=host
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	# Shared orthographic coordinates let a removed part disappear immediately.
	if host.has_method("refit_station"):
		field=preload("arena_signal.gd").new()
	var source=FileAccess.open(ORIGIN+("sections_field.bin" if field else "sections_cast.bin"),FileAccess.READ)
	while source.get_position()<source.get_length():
		var key=source.get_pascal_string()
		var coords=source.get_buffer(8)
		var pos=Vector2(coords.decode_s32(0),coords.decode_s32(4))
		var length=source.get_32()
		sections[key]=[pos,source.get_buffer(length)]
	source.close()
	if field:
		sync("cab","","whole")
		return
	var vectors=JSON.parse_string(FileAccess.get_file_as_string(ORIGIN+"profile.json"))
	outlines.clear()
	for group in vectors:
		var paths=[]
		for strip in group:
			var line=PackedVector2Array()
			for i in range(0,strip.size(),2):
				line.append(Vector2(strip[i],strip[i+1]))
			paths.append(line)
		outlines.append(paths)
	sync("cab","","whole")

func _section(slot,kind,pitch):
	# Use the R04 socket as the common origin, even for a shorter launcher.
	var guided=Fit.is_weapon(kind) and Fit.Catalog.gun(kind).is_missile()
	if Fit.is_weapon(kind):kind=Fit.Catalog.player_default.part_id
	var key="%s-%s-%d"%[slot,kind,pitch]
	add_section(key,slot,guided)

func add_section(key:String,slot:String,guided:=false):
	if not sections.has(key):return
	if not sprites.has(key):
		var pic=Image.new()
		pic.load_png_from_buffer(sections[key][1])
		pic.convert(Image.FORMAT_LA8)
		sprites[key]=ImageTexture.create_from_image(pic)
	var texture:Texture2D=sprites[key]
	var box=Rect2(sections[key][0],texture.get_size())
	if guided:
		box.position.y-=box.size.y*.23
		box.size*=Vector2(.55,1.46)
		texture=null
	bounds=box if parts.is_empty() else bounds.merge(box)
	parts.append([texture,box,slot])

func sync(kind:String,slot:String,source:String):
	if not bay:return
	if field:
		field.sync(self,kind,slot,source)
		return
	var fit=bay.fit
	var state=fit.state
	var data=Fit.Catalog.find(kind)
	if not data:return
	var machine=fit.resolve()
	var armor=machine.armor
	var guns=machine.weapon_label(true)
	var pitch:int=bay.angle if source=="held" else state.get(slot,{}).get("pitch",0) if source=="installed" else 0
	parts.clear()
	weapon_diagram=null
	title=data.display_name
	code={"whole":"SYS","stock":"STK","held":"FIT","installed":"SET"}.get(source,"SYS")
	status={"whole":"整机","stock":"库存","held":"待对位","installed":"已装"}.get(source,"")
	if source=="held" and bay.snap!="":status="受阻" if bay.preview.has("why") else "对准"
	if source=="installed" and not bay.pending.is_empty():status="待拆"
	if source=="whole":
		title="整机检测"
		var n=0
		for s in [Fit.LEFT,"L","bed","cab","R",Fit.RIGHT]:
			if not state.has(s):continue
			_section(s,state[s].part,state[s].pitch)
			if s in ["L","R"]:n+=1
		rows=[["挂载",guns],["装甲",armor.short_name],["腿组","%d / 2"%n],["连接","%02d / %02d"%[state.size()-1,Fit.PORTS.size()]]]
	elif Fit.is_weapon(kind):
		weapon_diagram=data
		if data.is_missile():
			title=data.short_name+" 双联"
			rows=[["弹种",data.primary.label],["挂弹","2 枚"],["射程","%s M"%String.num(data.effective_range(),1)],["制导","视线指令"]]
		else:
			title=data.short_name+" 机炮"
			rows=[["弹种",data.primary.label],["射速","%d RPM"%data.rpm],["射程","%s M"%String.num(data.effective_range(),1)],["散布","%.2f°"%data.base_cone]]
	elif Fit.leg(kind):
		var side=slot if slot in ["L","R"] else "R"
		_section(side,kind,pitch)
		title=data.short_name+(" / "+side if source=="installed" else "")
		rows=[["髋轴","%d°"%pitch]]
		if data.mobility:
			rows.append_array([["前进","%.1f M/S"%data.mobility.forward],["后退","%.1f M/S"%data.mobility.reverse],["横移","%.1f M/S"%data.mobility.strafe]])
		else:
			rows.append_array([["适配",["无","左髋","右髋","双髋"][data.sides]],["用途","仅试装"],["出击",Fit.Catalog.combat_leg.get("short_name")]])
	elif kind==Fit.Catalog.frame.part_id:
		_section("bed",kind,0)
		rows=[["上联","底架座"],["左髋",_joint("L")],["右髋",_joint("R")],["状态",status]]
	else:
		_section("cab",kind,0)
		rows=[["正面","%s MM"%String.num(armor.front,1)],["侧面","%s MM"%String.num(armor.side,1)],["后部","%s MM"%String.num(armor.rear,1)],["挂载",guns]]
	queue_redraw()

func _joint(slot):
	var item=bay.fit.state.get(slot)
	return Fit.Catalog.find(item.part).short_name if item else "空置"

func _ink(v:float):return Color(v,v,v)
func _type(x,y,text,scale:=24,level:=.94):
	dots.write(self,Vector2(x,y),text,scale,_ink(level))
func _rule(x,y,u,v,p:=.6,w:=1.):
	draw_line(Vector2(x,y),Vector2(u,v),_ink(p),w,true)
func _draw():
	if rows.is_empty():return
	draw_rect(Rect2(0,0,300,358),Color.BLACK)
	draw_rect(Rect2(23,17,52,27),_ink(.93))
	_type(25,39,{"SYS":"整机","STK":"试装","FIT":"选件","SET":"在装"}.get(code,code),24,.018)
	_type(83,39,title,24,1.)
	if code!="SYS":_type(275-dots.measure(status,16),36,status,16,.78)
	else:
		var connected:int=field.connected if field else bay.fit.state.size()-1
		for i in 4:draw_rect(Rect2(230+12*i,24,8,14),_ink(.94 if i<connected else .19))
	_rule(20,51,280,51,.72,1.4)
	for i in range(1,14):
		for j in range(1,8):
			draw_rect(Rect2(24+18*i,57+18*j,1.7,1.7),_ink(.32))
	for i in 2:
		for j in 2:
			var x=22+i*256
			var y=60+j*141
			_rule(x,y,x+15*(1-2*i),y,.86,1.4)
			_rule(x,y,x,y+12*(1-2*j),.86,1.4)
	for n in 13:
		var y=71+n*10
		_rule(23,y,27+(5 if n%3==0 else 0),y,.47)
		_rule(277,y,273-(5 if n%3==0 else 0),y,.47)
	if weapon_diagram and weapon_diagram.is_missile():
		Rack.draw(self,Rect2(46,75,208,108),_ink(.96))
	elif weapon_diagram:
		_type(47,86,"EL +%s°"%String.num(weapon_diagram.elevation,0),16,.82)
		_type(47,188,"DP -%s°"%String.num(weapon_diagram.depression,0),16,.82)
		_rule(117,80,245,80,.34)
		_rule(117,182,245,182,.34)
		for x in range(128,246,12):
			_rule(x,77,x,83,.55)
			_rule(x,179,x,185,.55)
		for group in outlines.size():
			for path in outlines[group]:
				var p=Transform2D(0.,Vector2(14,71)).scaled_local(Vector2(.338,.338))*path
				draw_polyline(p,_ink(.43 if group==0 else .98),.71 if group==0 else 1.42,true)
	elif not parts.is_empty():
		var k=minf(225./bounds.size.x,144./bounds.size.y)
		var origin=WINDOW.get_center()-bounds.get_center()*k
		for piece in parts:
			var box:Rect2=piece[1]
			var rect:=Rect2(origin+box.position*k,box.size*k)
			if piece[0]==null:Rack.draw(self,rect,_ink(.94))
			else:draw_texture_rect(piece[0],rect,false,_ink(.62 if piece[2]=="L" and code=="SYS" else .94))
	_rule(20,209,280,209,.72,1.45)
	for idx in rows.size():
		var row=rows[idx]
		var base=237+32*idx
		_type(25,base,row[0],24,.81)
		var h=16 if dots.measure(row[1],24)>182 else 24
		_type(275-dots.measure(row[1],h),base,row[1],h,1.)
		if idx<rows.size()-1:_rule(23,base+8,277,base+8,.21)
