extends "res://showcase/bay/interface.gd"
## No. 6 shop. Inventory previews are reversible. Only the latch records an edit.
const Metal=preload("metal.gd")
const Tray=preload("tray.gd")
const Meter=preload("crt/display.tscn")
const Trace=preload("signal.gd")
const SLOTS=["cab","bed","L","R",Fit.LEFT,Fit.RIGHT]
const LABELS={"cab":"主体","bed":"下挂","L":"左髋","R":"右髋",Fit.LEFT:"左挂",Fit.RIGHT:"右挂"}
const PANEL_W=306.
const PANEL_H=746.
const MARGIN=16.
const FACE_W=PANEL_W-MARGIN*2
var installed={}
var stock:Control
var assembly:Control
var screen
var trace
var readout:Label
var mode_lamp:Control
var subtitle:Label
var current_price:Label
var socket_lock:=""
var proposal:={}
var tryout:Node3D
var covered=[]
var catalog_open:=false
var stock_slot:=""
var trial_pitch:=0
var fast:=SystemFont.new()

func prepare_thumbnails():
	for kind in types+["cab"]:
		thumbnails[kind]=station.parts.thumbnail(self,kind)

func setup(bay):
	station=bay
	font=theme.default_font
	fast.font_names=PackedStringArray(["Consolas","Lucida Console"])
	fast.font_weight=700
	fast.fallbacks=[font]
	manual_right=true
	prepare_thumbnails()
	for key in DIR:
		var node=get_node(key)
		var side=DIR[key].x!=0
		node.size=Vector2(PANEL_W,PANEL_H) if side else Vector2(size.x,68 if key=="Top" else 58)
		Metal.skin(node,side)
		var grip=keycap(self,"grip"+key,"",0,0,20,72 if side else 20,"收起面板",toggle.bind(key))
		grip.visible=side
		grip.add_theme_font_size_override("font_size",14)
		drawers[key]={"node":node,"grip":grip,"open":true,"origin":node.position,"shift":Vector2.ZERO,"tween":null}
	setup_bars()
	setup_rack()
	setup_info()
	resized.connect(layout_drawers)
	get_viewport().size_changed.connect(fit_thumbnails)
	layout_drawers()
	fit_thumbnails()
	sync()

func block(parent:Node,area:Rect2)->Control:
	var node:=Control.new()
	node.position=area.position
	node.size=area.size
	node.mouse_filter=MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node
func plate(parent:Node,x,y,w,h,fill:Color,line:Color,radius:=4):
	var p=Panel.new()
	p.position=Vector2(x,y)
	p.size=Vector2(w,h)
	p.add_theme_stylebox_override("panel",Metal.box(fill,line,radius,2))
	p.mouse_filter=MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p

func tag(parent:Node,msg:String,x,y,w,h,px:=16,ink:=Metal.TEXT,align:=0)->Label:
	var l=label(parent,msg,px,ink)
	l.clip_text=true
	l.position=Vector2(x,y)
	l.size=Vector2(w,h)
	l.horizontal_alignment=align
	return l

func keycap(parent:Node,id:String,txt:String,x,y,w,h,tip:String,act:=Callable(),look:="normal")->Button:
	var b=button(parent,id,txt,0,tip,act)
	b.position=Vector2(x,y)
	b.custom_minimum_size=Vector2.ZERO
	b.clip_text=true
	Metal.key(b,look)
	b.size=Vector2(w,h)
	return b
func light(parent,x,y):
	var bank=block(parent,Rect2(x-8,y-8,16,16))
	bank.draw.connect(func():Metal.lamp(bank,Vector2(8,8),bank.get_meta("hue",Metal.MINT),bank.get_meta("on",true)))
	return bank

func setup_bars():
	var hd=$Top
	var emblem=block(hd,Rect2(31,11,46,46))
	emblem.draw.connect(func():
		var pen=Metal.GOLD
		var path=PackedVector2Array([Vector2(3,3),Vector2(43,3),Vector2(43,30),Vector2(23,44),Vector2(3,30),Vector2(3,3)])
		emblem.draw_polyline(path,pen,1.6,true)
		for j in 2:
			var span=16-j*6
			var y=11+j*12
			emblem.draw_polyline(PackedVector2Array([Vector2(23-span,y+span),Vector2(23,y),Vector2(23+span,y+span)]),pen,4.,true))
	tag(hd,"机体装配",89,6,135,32,23)
	tag(hd,"北河  /  第六整备间",90,35,152,23,14,Color("c6c6ae"))
	var navs=[["shell","外观",82,"返回整机",0],["armor","装甲   Z",99,"查看装甲分布",1],["xray","内构   X",99,"查看内部模块",2],["probe","受弹分析   P",137,"打开受弹分析",8],["range","靶场   F5",110,"用当前配置进入靶场",3]]
	var x=266
	for entry in navs:
		var idx:int=entry[4]
		keycap(hd,entry[0],entry[1],x,13,entry[2],42,entry[3],nav.bind(idx),"down" if idx==0 else "normal")
		x+=entry[2]+8
	keycap(hd,"base","主菜单   F4" if get_window().has_meta("sandbox_from_title") else "整备基地   F4",0,13,144,42,"返回整备基地或开始界面",nav.bind(10))
	keycap(hd,"save","保存配置",0,13,108,42,"保存到试验机 01   Ctrl + S")
	keycap(hd,"battle","战斗部署   F6",0,12,158,44,"使用当前试装配置进入独立战斗",nav.bind(9),"amber")
	var ft=$Bottom
	for data in [["undo","撤销",29,68,"Ctrl + Z"],["redo","重做",103,68,"Ctrl + Y"],["load","载入",177,69,"载入试验机 01   Ctrl + O"],["mirror","对称",254,105,"双腿同时装配   M"]]:
		keycap(ft,data[0],data[1],data[2],11,data[3],36,data[4])
	instruction=tag(ft,"",374,12,600,34,16,Metal.TEXT,HORIZONTAL_ALIGNMENT_CENTER)
	keycap(ft,"sound","音效",0,11,65,36,"切换装配音效")
	keycap(ft,"camera","机位   V",0,11,90,36,"轮换整机、机舱、腿部和后舱机位",func():station.study_view(station.view_index+1))
	keycap(ft,"home","复位",0,11,72,36,"恢复整机视角   Home")
	keycap(ft,"hide","观察   Tab",0,11,106,36,"隐藏界面，再按 Tab 恢复",toggle_view)
func nav(idx:int):
	if not station.inspect_ui:return
	if idx in [3,9,10] and details!="":station.cancel()
	if idx==0:
		station.choose("")
		station.home()
	else:station.inspect_ui.buttons[idx].pressed.emit()
func layout_drawers():
	if drawers.is_empty():return
	var top=roundf((size.y-PANEL_H)*.5+5)
	for key in drawers:
		var d=drawers[key]
		if key in ["Left","Right"]:
			d.origin=Vector2(14 if key=="Left" else size.x-PANEL_W-14,top)
			d.shift=DIR[key]*(PANEL_W+14)
		else:
			d.node.size.x=size.x
			d.origin=Vector2(0,0 if key=="Top" else size.y-d.node.size.y)
			d.shift=DIR[key]*(d.node.size.y+12.)
		slide(key,d.open,false)
	for pair in [["battle",188],["save",305],["base",458],["hide",136],["home",215],["camera",312],["sound",384]]:
		controls[pair[0]].position.x=size.x-pair[1]
	instruction.size.x=size.x-775
func position_panel(pos: Vector2,key:String):
	var d:Dictionary=drawers[key]
	d.node.position=pos
	d.grip.position=pos+Vector2(PANEL_W if key=="Left" else -20,(PANEL_H-72.)*.5)
func slide(key:String,opened:bool,animate:=true):
	super.slide(key,opened,animate)
	var edge=drawers[key].grip
	edge.visible=not hidden_view and key in ["Left","Right"]
	edge.text=("‹" if (key=="Left")==opened else "›")
	edge.add_theme_font_size_override("font_size",22)
	station.update_marks()
func port_label(v:Vector2)->Vector2:
	if drawers.is_empty():return v
	return v.clamp(Vector2(407 if drawers.Left.open else 86,106),Vector2(size.x-(407 if drawers.Right.open else 86),size.y-96))

func setup_rack():
	status=tag($Left,"试验机    01",22,11,164,36,21)
	plate($Left,184,15,99,28,Color("16201b"),Color("0c100b"))
	mode_lamp=light($Left,201,29)
	subtitle=tag($Left,"",214,15,69,27,14,Metal.MINT)
	keycap($Left,"fitted","在装部件",16,66,134,37,"查看当前机体",show_fitted)
	keycap($Left,"stock","部件仓库",157,66,133,37,"浏览所有可试装部件",open_stock)
	assembly=block($Left,Rect2(16,116,FACE_W,458))
	for i in SLOTS.size():
		var k:String=SLOTS[i]
		var card=Tray.new()
		assembly.add_child(card)
		card.slot=k
		card.position.y=i*92
		card.size=Vector2(FACE_W,85)
		card.details_requested.connect(select_slot.bind(k))
		installed[k]=card
	stock=block($Left,Rect2(16,116,FACE_W,460))
	search=LineEdit.new()
	search.placeholder_text="查找部件"
	search.clear_button_enabled=true
	search.add_theme_font_size_override("font_size",15)
	search.add_theme_stylebox_override("normal",Metal.box(Color("171d19"),Color("666857"),3))
	stock.add_child(search)
	search.size=Vector2(184,34)
	search.text_changed.connect(func(_text):apply_filter())
	search.text_submitted.connect(func(_text):search.release_focus())
	keycap(stock,"grid","网格",190,0,84,34,"切换网格和列表",func():switch_mode(not mode_grid))
	var x=0
	for group in ["全部","结构","运动","武器"]:
		keycap(stock,group,group,x,43,65,32,"查看"+group+"部件",filter_by.bind(group))
		x+=70
	var scroll=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.position=Vector2(0,84)
	scroll.size=Vector2(FACE_W,352)
	stock.add_child(scroll)
	rack=GridContainer.new()
	rack.size_flags_horizontal=SIZE_EXPAND_FILL
	rack.add_theme_constant_override("h_separation",6)
	rack.add_theme_constant_override("v_separation",7)
	scroll.add_child(rack)
	empty=tag(stock,"没有匹配的部件",0,105,FACE_W,30,16,Metal.OFF,1)
	count_label=tag(stock,"",0,438,FACE_W,22,14,Metal.TEXT,1)
	keycap($Left,"armor_pack","",16,585,FACE_W,37,"切换正面加强或均质装甲",toggle_armor)
	plate($Left,16,630,FACE_W,92,Metal.DARK,Color("0c0f0c"))
	details_cost=tag($Left,"",22,636,FACE_W-12,28,15,Color("cac9b4"),1)
	quote=tag($Left,"",22,669,FACE_W-12,39,19,Metal.GOLD,1)
	quote.mouse_filter=MOUSE_FILTER_PASS
	switch_mode(true)
	set_tray(false)

func set_tray(warehouse:bool):
	catalog_open=warehouse
	stock.visible=warehouse
	assembly.visible=not warehouse
	if not warehouse:
		search.release_focus()
		socket_lock=""
	Metal.key(controls.stock,"down" if warehouse else "normal")
	Metal.key(controls.fitted,"normal" if warehouse else "down")

func show_fitted():
	set_tray(false)
	station.choose("")
func open_stock(slot:=""):
	station.cancel()
	set_tray(true)
	if not hidden_view and not drawers.Left.open:slide("Left",true)
	socket_lock=slot
	search.clear()
	var group:String="武器" if slot in Fit.WEAPON_SLOTS else "运动" if slot in ["L","R"] else "结构" if slot=="bed" else "全部"
	filter_by(group)
	if slot!="":
		if station.nodes.has(slot):station.choose(slot)
		else:station.choose("")
	station.cue("select")
	sync()
func select_slot(slot:String):
	if station.nodes.has(slot):
		station.choose(slot if station.selected!=slot else "")
	else:
		station.choose("")
		open_stock(slot)
	if not drawers.Right.open:slide("Right",true)
	station.cue("select")
func switch_mode(grid:bool):
	mode_grid=grid
	controls.grid.text="列表" if grid else "网格"
	rack.columns=2 if grid else 1
	for old in rack.get_children():old.free()
	cards.clear()
	for kind in types:
		var def=Fit.Catalog.find(kind)
		var item=Tray.new()
		item.compact=grid
		item.kind=kind
		item.caption=Fit.label(kind)
		item.sub=def.category()+"  /  "+def.short_name
		item.picture=def.icon if def.icon else thumbnails[kind].get_texture()
		item.custom_minimum_size=Vector2(121,112) if grid else Vector2(244,74)
		item.tooltip_text="%s\n%s\n单击试装或拖至兼容接口试换"%[item.caption,def.description]
		item.details_requested.connect(inspect.bind(kind))
		item.button_down.connect(take.bind(kind))
		rack.add_child(item)
		cards[kind]=item
	apply_filter()
func apply_filter():
	var count=0
	var query=search.text.strip_edges()
	for group in ["全部","结构","运动","武器"]:Metal.key(controls[group],"down" if group==category else "normal")
	for kind in cards:
		var part=Fit.Catalog.find(kind)
		cards[kind].visible=(category=="全部" or part.category()==category) and (query.is_empty() or (part.display_name+" "+part.short_name).containsn(query))
		if cards[kind].visible:count+=1
	empty.visible=count==0
	count_label.text="%02d 种   /   单击试装    拖动试换"%count
	rack.get_parent().scroll_vertical=0

func setup_info():
	tag($Right,"检修终端",23,11,144,35,20)
	light($Right,211,29)
	tag($Right,"在线",230,11,67,35,17,Color("dfddc5"))

	plate($Right,10,62,286,344,Color("0c0e0c"),Color("737566"),20)
	screen=Meter.instantiate()
	screen.raster=Vector2i(300,358)
	screen.size=Vector2(FACE_W,328)
	screen.position=Vector2(16,70)
	screen.dot_supersampling=true
	screen.look=get_window().get_meta("zs6_look",1 if "--zs6-b" in OS.get_cmdline_user_args() else 2)
	screen.phosphor=Color("76ff97")
	$Right.add_child(screen)
	trace=Trace.new()
	screen.set_content(trace)
	trace.configure(station)
	title=tag($Right,"",19,412,FACE_W-1,37,20,Metal.TEXT)
	title_sub=tag($Right,"",19,448,FACE_W,25,15,Metal.GOLD)
	plate($Right,16,481,FACE_W,119,Color("262c25"),Color("161c17"))
	readout=tag($Right,"",28,485,FACE_W-20,110,15,Color("e1dfce"))
	readout.add_theme_constant_override("line_spacing",6)
	readout.mouse_filter=MOUSE_FILTER_PASS
	current_price=tag($Right,"",16,607,FACE_W,29,16,Metal.GOLD,1)
	for pair in [["focus","聚焦   F"],["clear","整机"],["rotate","换角度  R"],["cancel","取消试装"],["pick","拿取部件"],["swap","更换部件"],["remove","卸下"],["pickside","左髋"]]:
		var id=pair[0]
		keycap($Right,id,pair[1],16,643,131,36,pair[1],operate.bind(id))
	# Retain the shared specification formatter and full numerical tooltip.
	var record=block($Right,Rect2(0,0,1,1))
	record.hide()
	preview=TextureRect.new()
	record.add_child(preview)
	spec=GROUP.instantiate()
	links=GROUP.instantiate()
	record.add_child(spec)
	record.add_child(links)

func update_quote():
	var plan=station.fit.resolve()
	var armor=plan.armor
	var arm=controls.armor_pack
	arm.text=(armor.short_name+"装甲" if plan.reinforced else "均质装甲")+"     /    切换"
	details_cost.text="前 %s     侧 %s     后 %s   mm"%[String.num(armor.front,1),String.num(armor.side,1),String.num(armor.rear,1)]
	quote.text="出击造价    %d  工业点"%plan.total()
	quote.tooltip_text="机体与重腿 %d    武器 %d\n出击使用重腿，试装腿不影响报价。"%[plan.subtotal(),plan.total()-plan.subtotal()]

func expose_shells():
	for mesh in covered:
		if is_instance_valid(mesh):mesh.show()
	covered.clear()
func cover_shells(slots:Array):
	for s in slots:
		if not station.nodes.has(s):continue
		for mesh in station.nodes[s].get_children():
			if mesh is GeometryInstance3D and mesh.visible:
				mesh.hide()
				covered.append(mesh)
func end_preview():
	expose_shells()
	if tryout:
		station.align_bed(station.fit.state)
		tryout.free()
		tryout=null
	proposal.clear()
	details=""
	stock_slot=""
func inspect(kind:String):
	var prior=station.selected
	station.cancel()
	station.selected=""
	station.update_paint()
	station.update_marks()
	trial_pitch=0
	set_tray(true)
	details=kind
	if not drawers.Right.open:slide("Right",true)
	stock_slot="bed"
	if Fit.is_weapon(kind):
		# Direct selection and drag keep their target. A plain warehouse click
		# offers the empty side before replacing an installed gun.
		stock_slot=prior if prior in Fit.WEAPON_SLOTS else socket_lock if socket_lock in Fit.WEAPON_SLOTS else Fit.LEFT if station.nodes.has(Fit.RIGHT) and not station.nodes.has(Fit.LEFT) else Fit.RIGHT
	if Fit.leg(kind):
		stock_slot=prior if prior in ["L","R"] else socket_lock if socket_lock in ["L","R"] else "L" if not station.nodes.has("L") else "R"
	try_part()
	station.cue("select")
	sync()

func try_part():
	var k=details
	var slot=stock_slot
	end_preview()
	details=k
	stock_slot=slot
	if slot in ["L","R"] or slot in Fit.WEAPON_SLOTS:socket_lock=slot
	var fit=station.fit
	var mirror=Fit.leg(k) and station.paired
	proposal={"pair":mirror,"before":fit.state.duplicate(true)}
	var result=fit.replace_plan(k,slot,mirror,trial_pitch)
	proposal.merge(result)
	if not result.has("after"):return
	tryout=Node3D.new()
	station.trial.add_child(tryout)
	cover_shells(result.targets)
	station.align_bed(result.after)
	for s in result.targets:
		var p=station.parts.make(k,s,trial_pitch)
		tryout.add_child(p)
		preload("res://showcase/livery/wardrobe.gd").apply_kit(get_window(),{s:p})
		p.global_transform=station.nodes[Fit.PORTS[s].parent].global_transform*Fit.mount(s)
		p.get_meta("paint").set_shader_parameter("highlight",.76)


func commit_trial():
	if not proposal.has("after"):return
	if proposal.before!=station.fit.state:
		station.cancel()
		station.say("配置已变，请重新试装")
		return
	var result=proposal.duplicate(true)
	var slot=stock_slot
	var part=Fit.label(details)
	station.cancel()
	station.fit.record(result.after)
	station.selected=slot
	set_tray(false)
	station.refresh(result.targets)
	station.cue("land",-7.,1.04)
	station.say("已加入方案    /    "+part)

func operate(id:String):
	var b=station
	match id:
		"swap":
			if details!="":commit_trial()
			elif catalog_open and station.selected=="":show_fitted()
			else:open_stock(b.selected if b.selected!="cab" else "")
		"pickside":
			if details=="" and b.selected in Fit.WEAPON_SLOTS:
				if b.fit.swap_weapons():
					b.selected=Fit.RIGHT if b.selected==Fit.LEFT else Fit.LEFT
					socket_lock=b.selected
					b.refresh(Fit.WEAPON_SLOTS)
					b.focus()
					b.say("左右换位已加入方案")
				return
			if stock_slot in Fit.WEAPON_SLOTS:stock_slot=Fit.RIGHT if stock_slot==Fit.LEFT else Fit.LEFT
			else:stock_slot="R" if stock_slot=="L" else "L"
			socket_lock=stock_slot
			try_part()
			sync()
		"clear":
			if details!="":b.cancel()
			else:show_fitted()
		"pick":take(details,false)
		"cancel":b.cancel()
		"focus":b.focus()
		"remove":b.detach()
		"rotate":b.rotate_leg()

func command(event:InputEvent)->bool:
	if search.has_focus() or hidden_view or not event is InputEventKey or not event.pressed or event.echo:return false
	if event.keycode==KEY_F11:
		get_window().mode=Window.MODE_WINDOWED if get_window().mode==Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
	elif details!="" and event.keycode in [KEY_ENTER,KEY_KP_ENTER]:commit_trial()
	elif details!="" and event.keycode==KEY_ESCAPE:station.cancel()
	elif event.keycode==KEY_ESCAPE and catalog_open and station.holding=="" and station.pending.is_empty():show_fitted()
	else:return false
	get_viewport().set_input_as_handled()
	return true

func buttons_for(ids:Array):
	for id in ["focus","clear","rotate","cancel","pick","swap","remove","pickside"]:controls[id].hide()
	for i in ids.size():
		var id=ids[i]
		var btn=controls[id]
		btn.show()
		var whole=ids.size()%2==1 and i==0
		var j=i+ids.size()%2
		btn.position=Vector2(16 if whole else 16+140*(j%2),641+44*floorf(j*.5))
		btn.size=Vector2(FACE_W if whole else 134,37)
		Metal.key(btn,"amber" if id=="swap" or id=="remove" and not station.pending.is_empty() else "normal")

func sync():
	if not station or not is_instance_valid(spec):return
	if not hidden_view and not drawers.Right.open and (station.selected!="" or station.holding!=""):slide("Right",true)
	var b=station
	if details!="" and Fit.leg(details) and proposal.get("pair",false)!=b.paired:try_part()
	update_quote()
	var full=b.nodes.size()==SLOTS.size()
	subtitle.text="已锁紧" if full else "有空位"
	mode_lamp.set_meta("hue",Metal.MINT if full else Metal.GOLD)
	mode_lamp.queue_redraw()
	controls.undo.disabled=b.fit.past.is_empty()
	controls.redo.disabled=b.fit.future.is_empty()
	controls.sound.text="音效" if b.sound else "静音"
	controls.mirror.text="对称 "+("开" if b.paired else "关")+"  M"
	Metal.key(controls.mirror,"down" if b.paired else "normal")
	for id in installed:
		var card=installed[id]
		var code=b.fit.state.get(id,{}).get("part","")
		card.kind=code
		card.lit=false
		card.caption=Fit.label(code) if code else "空置"
		card.sub=LABELS[id]+"    /    "+{"cab":"C-01","bed":"FRM","L":"L-01","R":"R-01",Fit.LEFT:"R04-L",Fit.RIGHT:"R04-R"}[id]
		card.picture=thumbnails[code].get_texture() if code else null
		card.picked=b.selected==id or id in b.pending
		card.tooltip_text=("查看"+card.caption) if code else ("选装"+LABELS[id]+"部件")
		card.restyle()
	for id in cards:
		var item=cards[id]
		item.lit=false

		item.picked=b.holding==id or details==id
		item.restyle()
	sync_info()
	sync_hint()
	queue_redraw()

func guided_comparison(old,fresh)->String:
	return "                现装       试装\n弹种    %s    →    %s\n穿深        %d    →    %d mm\n射程        %d    →    %d m"%[old.primary.label,fresh.primary.label,old.primary.penetration(0.),fresh.primary.penetration(0.),old.effective_range(),fresh.effective_range()]

func sync_info():
	super.sync_info()
	var b=station
	var source="stock" if details else "held" if b.holding else "installed" if b.selected else "whole"
	var key=stock_slot if details else b.snap if b.holding else b.selected
	var kind=details if details else b.holding if b.holding else b.fit.state.get(key,{}).get("part","cab")
	trace.sync(kind,key,source)
	screen.clear_memory()
	readout.tooltip_text=spec.tooltip_text
	var desc=Fit.Catalog.find(kind)
	var whole=b.fit.resolve()
	current_price.text=""
	controls.swap.disabled=false
	controls.clear.text="返回整机"
	controls.remove.text="卸下   Del"
	controls.focus.disabled=false
	controls.swap.text="更换部件"
	controls.pick.text="手动安装"
	controls.cancel.text="取消操作"
	readout.text="\n".join(spec.lines)
	if Fit.is_weapon(kind):
		var gun=Fit.Catalog.gun(kind)
		if gun.is_missile():
			readout.text="弹种      %s      双联 / 2 枚\n有效射程             %d m\n破甲穿深             %d mm\n发射后保持准星跟随目标"%[gun.primary.label,gun.effective_range(),gun.primary.penetration(0.)]
		else:
			readout.text="弹种      %s       %d 发/分\n有效射程             %s m\n连射散布     +%.2f° / 发\n增量上限             %.2f°"%[gun.primary.label,gun.rpm,String.num(gun.effective_range(),1),gun.bloom_per_round,gun.max_bloom]
		current_price.text="部件造价      %d  工业点"%gun.cost
	if source=="whole":
		title.text="试验机  01    /    整机"
		title_sub.text="整备记录"
		readout.text="机舱        "+Fit.label("cab")+"\n底架        "+(Fit.label(b.fit.state.bed.part) if b.nodes.has("bed") else "空置")+"\n武器        "+whole.weapon_label()+"\n行走        "+("双腿在位" if b.nodes.has("L") and b.nodes.has("R") else "未装齐")
		current_price.text="已装   %d 件      /      接口   %d / 5"%[b.nodes.size(),b.nodes.size()-1]
		controls.swap.text="浏览部件仓库" if not catalog_open else "返回在装部件"
		buttons_for(["swap"])
	elif source=="stock":
		var slots="双髋" if proposal.pair else LABELS[key]
		title_sub.text=slots+"    /    "+("试装中" if proposal.has("after") else str(proposal.get("why","不可装配")))
		controls.swap.disabled=not proposal.has("after")
		controls.swap.text=("确认更换" if b.nodes.has(key) else "确认安装")+"  ·  "+slots
		controls.clear.text="取消试装"
		controls.pickside.text="改试右髋" if key=="L" else "改试左髋"
		if Fit.is_weapon(kind):controls.pickside.text="改试右挂" if key==Fit.LEFT else "改试左挂"
		buttons_for(["swap","pickside" if Fit.is_weapon(kind) or (Fit.leg(kind) and not proposal.pair) else "pick","clear"])
		if proposal.has("after"):
			var next=Fit.Catalog.resolve(proposal.after,b.fit.reinforced)
			var diff:int=next.total()-whole.total()
			current_price.text="出击   %d    →    %d    (%+d)"%[whole.total(),next.total(),diff] if diff else "出击造价不变"
			if Fit.is_weapon(kind) and b.fit.state.has(key):
				var old=Fit.Catalog.gun(b.fit.state[key].part)
				if old.is_missile() or desc.is_missile():readout.text=guided_comparison(old,desc)
				else:readout.text="                 在装        试装\n射速        %d    →    %d\n散布     %.2f°    →    %.2f°\n造价        %d    →    %d"%[old.rpm,desc.rpm,old.base_cone,desc.base_cone,old.cost,desc.cost]
	elif source=="held":
		buttons_for(["rotate","cancel"] if Fit.leg(kind) else ["cancel"])
	elif not b.pending.is_empty():
		controls.remove.text="确认卸下"
		buttons_for(["remove","cancel"])
	else:
		if key=="cab":
			controls.swap.text="浏览部件仓库"
			buttons_for(["swap","focus","clear"])
		else:
			buttons_for(["swap","focus","remove"])
func sync_hint():
	super.sync_hint()
	if details!="":
		instruction.text="Enter 确认    /    Esc 取消试装" if proposal.has("after") else str(proposal.get("why",""))+"    /    Esc 返回"
	elif station.holding=="" and station.selected=="" and station.note=="":
		instruction.text="右键 环绕     中键 平移     滚轮 缩放     左键 选件"
