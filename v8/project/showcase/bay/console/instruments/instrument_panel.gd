extends "res://showcase/bay/console/desk.gd"
## No. 6 workshop. Cards propose. The dispatch order transfers the physical parts.
const Face=preload("key_face.gd")
const Machines=preload("res://parts/machines.tres")
const Tube=preload("library/zs6/display.tscn")
const Lamp=preload("library/controls/l1-0/module.tscn")
const CAP={
	"base":"a1-1","shell":"b2-1","armor":"b2-1","xray":"b2-1","range":"b1-1","battle":"b3-4",
	"undo":"a1-1","redo":"a1-1","load":"a1-1","save":"a1-1","mirror":"b2-1",
	"rack":"b2-3","shop":"b1-1","submit":"b3-4","revert":"a1-1","grid":"a1-1",
	"swap":"b3-1","clear":"a1-1","remove":"b3-4","cancel":"a1-1","pickside":"a1-1","pick":"a1-1","rotate":"a1-1",
	"seal":"b3-4","amend":"a1-1"
}
var caps={}
var prepared:=false
var online
var badges:Dictionary={}
var status_ip
var machine_name
var job_summary
var order_panel:ColorRect
var form:Control
var order_rows:Label
var order_total:Label
var order_title:Label
var signed:Dictionary={}
var deploying:=false
var spare_id:=""
var stock_heading:Label
var stock_foot:Label

# The same sheet handles the arena and company. Here it stages physical
# inventory changes against the selected pilot. Only sign_order can commit.
var company_mode:=false
var company_menu
var company_rows:Array[Button]=[]
var company_drafts:Dictionary={}
var company_controls:Array=[]

func _setup_company():
	company_menu=preload("slot_menu.gd").new()
	add_child(company_menu)
	company_menu.setup(self,company_sheet,company_apply)
	status.text="分队机库"
	stock.hide()
	stock_heading.hide()
	quote.hide()
	details_cost.hide()
	stock_foot.text="换机保留试装，逐台核对实装"
	stock_foot.position.y=689
	controls.rack.text="整机数据"
	controls.rack.tooltip_text="查看当前方案全部参数    I"
	controls.submit.text="核对整套方案"
	controls.revert.text="还原实装"
	controls.submit.reparent($Right,false)
	controls.revert.reparent($Right,false)
	machine_name.hide()
	for id in ["clear","focus","pick","pickside","remove","swap","cancel","rotate"]:
		controls[id].reparent($Bottom,false)
	for idx in station.order.ledger.fleet.size():
		var row=button($Left,"pilot_"+str(idx),"",0,"切换机体，保留各自草稿",company_select.bind(idx))
		row.position=Vector2(16,67+200*idx)
		row.size=Vector2(FACE_W,191)
		row.flat=true
		row.draw.connect(_company_card.bind(row,idx))
		row.mouse_entered.connect(row.queue_redraw)
		row.mouse_exited.connect(row.queue_redraw)
		company_rows.append(row)

func _company_card(row:Button,idx:int):
	var order=station.order
	var machine=order.ledger.fleet[idx]
	var active:bool=idx==order.machine
	var state:Dictionary=station.active_fit() if active else company_drafts.get(idx,{}).get("state",{})
	var dirty:bool=state!=order.actual() if active else company_drafts.get(idx,{}).get("dirty",false)
	var build=Fit.Catalog.resolve(state,true) if not state.is_empty() else Fit.Catalog.from_slots(machine.slots)
	var hot:=row.is_hovered()
	var area=Rect2(Vector2.ZERO,row.size)
	var rim=Metal.GOLD if active else Metal.TEXT if hot else Metal.EDGE
	row.draw_style_box(Metal.box(Color("202720"),Color("0d100c"),5,2,3),area)
	row.draw_style_box(Metal.box(Color("414639") if active or hot else Color("31382e"),rim,4,2 if active else 1),area.grow(-3))
	Metal.lamp(row,Vector2(21,25),Metal.MINT,active)
	row.draw_string(font,Vector2(37,32),preload("res://content/words.gd").display(machine.name),0,117,18,Metal.TEXT)
	row.draw_string(font,Vector2(163,31),preload("res://content/words.gd").display("草稿" if dirty else "当前" if active else "待命" if order.ledger.ready(idx) else "缺件"),2,89,16,Metal.GOLD if dirty else Metal.MINT if active else Metal.OFF)
	var pane=Rect2(12,45,113,102)
	row.draw_style_box(Metal.box(Color("1a211c"),Color("10140f"),2,2),pane)
	var image=thumbnails.cab.get_texture()
	if image:
		var span:Vector2=image.get_size()
		var bounds=span*minf(109./span.x,98./span.y)
		row.draw_texture_rect(image,Rect2(pane.get_center()-bounds*.5,bounds),false)
	for i in 2:
		var arm=build.weapons.get("L" if i==0 else "R")
		row.draw_string(font,Vector2(136,68+30*i),preload("res://content/words.gd").display("左" if i==0 else "右"),0,25,15,Metal.OFF)
		row.draw_string(font,Vector2(164,68+30*i),preload("res://content/words.gd").display(arm.short_name if arm else "空置"),2,91,16,Metal.TEXT)
	row.draw_string(font,Vector2(135,132),preload("res://content/words.gd").display(build.armor.short_name),2,120,16,Metal.TEXT)
	row.draw_string(font,Vector2(19,173),preload("res://content/words.gd").display(machine.pilot),0,108,15,Metal.OFF)
	row.draw_string(font,Vector2(126,173),preload("res://content/words.gd").display("M1    /    %d IP"%build.total()),2,128,15,Metal.OFF)

func company_select(idx:int):
	var b=station
	var order=b.order
	if idx==order.machine or idx<0 or idx>=order.ledger.fleet.size() or order_panel.visible:return
	company_menu.close()
	# Preserve a legacy preview arriving from procurement as a draft too.
	if details!="" and proposal.has("after"):commit_trial()
	b.cancel()
	company_drafts[order.machine]={"state":b.fit.state,"past":b.fit.past,"future":b.fit.future,"dirty":b.fit.state!=order.actual()}
	order.machine=idx
	get_window().set_meta("fleet_index",idx)
	var cached:Dictionary=company_drafts.get(idx,{})
	company_drafts.erase(idx)
	b.fit.state=cached.get("state",order.actual())
	b.fit.past=cached.get("past",[])
	b.fit.future=cached.get("future",[])
	b.fit.reinforced=order.ledger.fleet[idx].slots.armor=="reinforced"
	b.selected=""
	b.hovered=""
	socket_lock=""
	b.refresh()
	b.home()
	b.cue("select")

func company_open(slot:String,pos:Vector2):
	station.cancel()
	socket_lock=slot
	filter_by("武器" if slot in Fit.WEAPON_SLOTS else "运动" if slot in ["L","R"] else "结构")
	catalog_open=true
	station.selected=slot if station.nodes.has(slot) else ""
	station.update_marks()
	station.update_paint()
	sync()
	if not drawers.Right.open:slide("Right",true)
	company_menu.open_slot(slot,pos)
	station.cue("select")

func company_sheet(slot:String)->Dictionary:
	var b=station
	var ledger=b.order.ledger
	if slot=="stats":
		return {"title":"整机数据","code":ledger.fleet[b.order.machine].name,"build":Fit.Catalog.resolve(b.active_fit(),b.fit.reinforced)}
	var spare:=slot.begins_with("buy/")
	var key:=slot.trim_prefix("buy/")
	if key=="cab":key="armor"
	if key not in b.order.Supply.SLOTS:return {}
	var tabs:=[["armor","机舱装甲"],["bed","底架"],["L","左腿"],["R","右腿"],[Fit.LEFT,"左挂"],[Fit.RIGHT,"右挂"]]
	var sheet:={"title":b.order.Supply.LABELS[key],"code":"%d IP"%ledger.ip,"active_tab":key,"tabs":tabs,"rows":[],"note":"选件加入整机试装，核对实装后扣费"}
	if spare:
		for tab in tabs:tab[0]="buy/"+tab[0]
		sheet.title="采购备件"
		sheet.note="选件核对采购，单独入库，保留试装"
		sheet.active_tab="buy/"+key
	var part:String=b.fit.state.cab.plate if key=="armor" and b.fit.state.cab.has("plate") else b.fit.state.get(key,{}).get("part","")
	for id in b.order.Supply.slot_ids(key):
		var data=Fit.Catalog.find(id)
		var active:bool=not spare and id==part
		var result:Dictionary={} if spare or active or key=="armor" else b.fit.replace_plan(id,key,false,0)
		var tip:String=result.get("why",data.description)
		var label:String=data.short_name
		if key=="armor":label+="    %d / %d / %d mm"%[data.front,data.side,data.rear]
		elif key in Fit.WEAPON_SLOTS:label+="    "+data.primary.label
		var cost:int=ledger.price(id)
		var detail:="方案在装" if active else "库存 %d    单价 %d IP"%[ledger.stock.get(id,0),cost]
		sheet.rows.append({"id":id,"slot":key,"title":label,"text":result.get("why",detail),"tip":tip,"disabled":result.has("why"),"active":active,"photo":thumbnails["cab" if key=="armor" else id].get_texture()})
	if not spare and key!="armor" and not part.is_empty():
		var count:int=b.fit.branch(key).size()
		sheet.rows.append({"id":"","slot":key,"title":"拆下并归库","text":"连同下挂拆下 %d 件"%count if count>1 else "核对实装后归库"})
	return sheet

func company_apply(slot:String,row:Dictionary):
	var b=station
	var key:String=row.get("slot",slot)
	var id:String=row.id
	if slot.begins_with("buy/"):
		_purchase_spare(id)
		return
	if key=="armor":
		select_plate(id)
		return
	if key not in Fit.PORTS:return
	if id!="" and id not in b.order.Supply.slot_ids(key):return
	b.cancel()
	if id=="":
		b.fit.remove(key)
	else:
		var change:Dictionary=b.fit.replace_plan(id,key,false,0)
		if not change.has("after"):
			b.say(change.why)
			return
		b.fit.record(change.after)
	b.selected=""
	b.hovered=""
	b.refresh([] if id.is_empty() else [key])
	b.cue("land")
	b.say("试装    /    "+b.order.Supply.LABELS[key]+"    "+(Fit.label(id) if id!="" else "空置"))

func toggle(key:String):
	if company_mode and key=="Left":company_menu.open_stats()
	else:super.toggle(key)

func setup(bay):
	company_mode=bay.has_method("active_fit") and "order" in bay
	theme=theme.duplicate()
	var ink=SystemFont.new()
	ink.font_names=PackedStringArray(["Bahnschrift","Microsoft YaHei UI","SimHei"])
	ink.font_weight=580
	ink.fallbacks=[theme.default_font]
	theme.default_font=ink
	super.setup(bay)
	setup_order()
	for key in ["Left","Right"]:
		var edge=drawers[key].grip
		edge.self_modulate=Color(1,1,1,0)
		var handle=block(edge,Rect2(0,0,42,70))
		handle.draw.connect(draw_grip.bind(handle,key))
		edge.mouse_entered.connect(handle.queue_redraw)
		edge.mouse_exited.connect(handle.queue_redraw)
		edge.set_meta("handle",handle)
	for id in CAP:
		var button=controls[id]
		var key=Face.new()
		button.add_child(key)
		key.attach(button,CAP[id],button.text,"")
		caps[id]=key
	if company_mode:_setup_company()
	prepared=true
	layout_drawers()
	slide("Left",false,false)
	sync()

func draw_grip(handle:Control,key:String):
	var edge=drawers[key].grip
	var tone=Metal.GOLD if edge.is_hovered() or edge.button_pressed else Metal.TEXT
	var sign=1 if (key=="Left")!=drawers[key].open else -1
	var track=Rect2(4,3,34,64)
	handle.draw_style_box(Metal.box(Color("252a23"),Color("111510"),5,2,4),track)
	handle.draw_style_box(Metal.box(Color("515748") if not edge.button_pressed else Color("323a30"),Color("838572"),3),track.grow(-4))
	for y in [14,18,52,56]:
		handle.draw_line(Vector2(14,y),Vector2(28,y),Color("282f25"),2.)
		handle.draw_line(Vector2(14,y+1),Vector2(28,y+1),Color("787b66"))
	handle.draw_polyline(PackedVector2Array([Vector2(21-4*sign,26),Vector2(21+4*sign,35),Vector2(21-4*sign,44)]),tone,2.3,true)

func setup_bars():
	super.setup_bars()
	$Top.size.y=76
	$Bottom.size.y=68
	for id in ["probe","camera","home","sound","hide"]:controls[id].hide()
	controls.base.text={"menu":"主菜单","field":"返回战区" if station.field_return() else "分队机库","shop":"返回采购"}.get(station.origin(),"分队机库")
	controls.base.tooltip_text="返回上级，不提交试装。离开战区部署时撤销本次待命。"
	controls.base.show()
	controls.shell.text="外观"
	controls.armor.text="装甲"
	controls.xray.text="内构"
	controls.range.text="靶场试射"
	controls.battle.text="战区地图" if station.strategic() else "战前部署"
	controls.battle.tooltip_text="在战区接敌后参战" if station.strategic() else "部署只使用已实装配置"
	controls.range.tooltip_text="用当前试装武器去靶场，F5 返回"
	controls.save.reparent($Bottom,false)
	controls.save.text="存方案"
	controls.save.tooltip_text="暂存当前机体的试装方案，切换档案或退出时清空"
	controls.load.tooltip_text="恢复当前机体当前会话暂存的方案"
	controls.load.text="读方案"
	var band=plate($Top,233,8,353,60,Color("101713"),Color("636655"))
	$Top.move_child(band,controls.shell.get_index())
	keycap($Top,"rack","部件仓库",620,9,145,57,"打开或收起仓库    I",toggle.bind("Left"))
	keycap($Top,"shop","军需采购",767,9,140,57,"在仓库选择一件，独立采购至分队库存",shop)
	status_ip=tag($Top,"",0,18,186,40,22,Metal.GOLD,1)
	status_ip.add_theme_font_override("font",fast)
	keycap($Bottom,"revert","还原实装",0,9,124,50,"将演习机恢复为已实装配置",revert)
	keycap($Bottom,"submit","核对实装",0,6,156,56,"核对缺件、归库和费用后统一实装",review)
	job_summary=tag($Bottom,"",0,12,195,44,17,Metal.GOLD,1)
	instruction.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	instruction.add_theme_font_size_override("font_size",16)

func setup_rack():
	super.setup_rack()
	for id in ["fitted","stock","armor_pack"]:controls[id].hide()
	assembly.hide()
	stock.show()
	status.text="部件仓库"
	stock_heading=tag($Left,"分队库存    /    可试装目录",16,63,FACE_W,36,16,Metal.GOLD,1)
	stock.position.y=109
	stock_foot=tag($Left,"缺件可以先试装，实装时再补购",16,576,FACE_W,39,15,Metal.TEXT,1)
	switch_mode(false)
	controls.grid.position=Vector2(191,-3)
	controls.grid.size=Vector2(82,40)

func setup_info():
	super.setup_info()
	var old=screen
	trace.get_parent().remove_child(trace)
	screen=Tube.instantiate()
	screen.name="ZS6"
	screen.raster=old.raster
	screen.size=old.size
	screen.position=old.position
	screen.dot_supersampling=true
	screen.look=old.look
	screen.phosphor=old.phosphor
	$Right.add_child(screen)
	$Right.move_child(screen,old.get_index())
	screen.set_content(trace)
	$Right.remove_child(old)
	old.queue_free()
	for n in $Right.get_children():
		if n is Control and n.position==Vector2(203,21) and n.size==Vector2(16,16):n.hide()
	online=Lamp.instantiate()
	online.interactive=false
	online.size=Vector2(37,37)
	online.position=Vector2(190,10)
	$Right.add_child(online)
	machine_name=tag($Right,"",17,646,FACE_W,65,17,Metal.OFF,1)
	machine_name.add_theme_constant_override("line_spacing",6)

func setup_order():
	order_panel=ColorRect.new()
	order_panel.color=Color(0.016,0.029,0.021,.73)
	add_child(order_panel)
	order_panel.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	form=block(order_panel,Rect2(0,0,582,407))
	Metal.skin(form,true)
	order_title=tag(form,"",37,7,510,40,21)
	plate(form,28,75,526,174,Metal.DARK,Color("697460"))
	order_rows=tag(form,"",49,80,485,165,17,Metal.TEXT)
	order_rows.add_theme_constant_override("line_spacing",7)
	order_total=tag(form,"",28,256,526,51,20,Metal.GOLD,1)
	keycap(form,"amend","返回工位",27,320,214,60,"返回修改",close_order)
	keycap(form,"seal","确认实装",258,320,295,60,"核对清单后执行",sign_order)
	order_panel.hide()

func layout_drawers():
	if drawers.size()!=4:return
	super.layout_drawers()
	if not prepared:return
	var w=size.x
	for i in 3:place(["shell","armor","xray"][i],239+114*i,12,113,52)
	place("rack",600,10,120,56)
	place("shop",722,10,121,56)
	place("base",w-593,10,119,56)
	place("battle",w-187,8,158,60)
	place("range",w-340,10,149,56)
	status_ip.position.x=w-473
	status_ip.size.x=128
	status_ip.add_theme_font_size_override("font_size",19)
	for i in 4:place(["undo","redo","save","load"][i],24+100*i,10,99,48)
	place("revert",w-308,8,124,52)
	place("submit",w-184,6,159,56)
	place("mirror",430,9,163,50)
	job_summary.position.x=w-499
	if company_mode:
		place("submit",13,636,280,51)
		place("revert",13,688,280,45)
		job_summary.position.x=w-221
		buttons_for(company_controls)
	form.position=((size-form.size)*.5).round()
	sync_hint()

func place(id,x,y,w,h):
	controls[id].position=Vector2(x,y)
	controls[id].size=Vector2(w,h)

func position_panel(pos:Vector2,key:String):
	super.position_panel(pos,key)
	if key in ["Left","Right"]:
		drawers[key].grip.position=pos+Vector2(PANEL_W-2 if key=="Left" else -40,(PANEL_H-70)*.5)
		drawers[key].grip.size=Vector2(42,70)

func slide(key:String,opened:bool,animate:=true):
	if company_mode and key=="Left":opened=not hidden_view
	super.slide(key,opened,animate)
	if company_mode and key=="Left":drawers.Left.grip.hide()
	elif key=="Left":catalog_open=opened
	if drawers[key].grip.has_meta("handle"):drawers[key].grip.get_meta("handle").queue_redraw()
	if prepared:sync_faces()

func set_tray(warehouse:bool):
	if company_mode:
		catalog_open=warehouse
		if not warehouse:socket_lock=""
		return
	stock.show()
	assembly.hide()
	if not warehouse:
		search.release_focus()
		socket_lock=""
	if prepared and not hidden_view:slide("Left",warehouse)

func nav(idx:int):
	if not station.inspect_ui:return
	match idx:
		0:
			station.choose("")
		1,2:
			var ui=station.inspect_ui
			ui.return_mode=0
			ui.select_mode(idx)
			if not ui.analysis.visible:ui.analysis.start()
		3:station.launch_trial()
		9:request_deploy()
		10:station.leave_bench()

func buttons_for(ids:Array):
	super.buttons_for(ids)
	if company_mode:
		company_controls=ids
		instruction.visible=ids.is_empty()
		var start:=607 if controls.mirror.visible else 430
		var span:=minf(153.,(size.x-start-225.)/maxi(1,ids.size()))
		for i in ids.size():place(ids[i],start+i*span,10,span-3.,48)
		return
	for i in ids.size():
		var whole=ids.size()%2==1 and i==0
		var j=i+ids.size()%2
		place(ids[i],14 if whole else 14+140*(j%2),637+47*floorf(j*.5),FACE_W+4 if whole else 138,47 if ids.size()!=1 else 59)

func command(event:InputEvent)->bool:
	if not hidden_view and not search.has_focus() and event is InputEventKey and event.pressed and not event.echo and not event.ctrl_pressed and not event.alt_pressed and event.keycode==KEY_I:
		toggle("Left")
		get_viewport().set_input_as_handled()
		return true
	return super.command(event)

func operate(id:String):
	if company_mode and id=="swap" and details=="" and station.selected!="":
		company_open(station.selected,size*.5)
		return
	super.operate(id)

func shop():
	if details=="" and station.can_shop():
		station.leave_bench(false,true)
		return
	if details=="":
		if company_mode:
			company_menu.open_slot("buy/"+(station.selected if station.selected!="" else Fit.RIGHT))
			return
		open_stock(station.selected if station.selected!="" and station.selected!="cab" else Fit.RIGHT)
		station.say("选择备件，再点军需采购可单独入库")
		return
	_purchase_spare(details)

func _purchase_spare(id:String):
	var ledger=station.order.ledger
	var cost=ledger.price(id)
	if not cost:
		station.say("该部件仅供试装")
		return
	spare_id=id
	deploying=false
	signed={"cost":cost,"balance":ledger.ip,"source":details}
	order_title.text="备件采购    /    分队仓库"
	order_rows.text="采购     %s     × 1\n\n库存     %d → %d\n仅入库，不更改机体。"%[Fit.label(id),ledger.stock[id],ledger.stock[id]+1]
	order_total.text="工业点不足" if ledger.ip<cost else "本次支出   %d IP      /      余额   %d → %d"%[cost,ledger.ip,ledger.ip-cost]
	controls.seal.text="确认采购入库"
	controls.seal.disabled=ledger.ip<cost
	order_panel.show()
	sync_faces()

func revert():
	station.cancel()
	var state=station.order.actual()
	if state!=station.fit.state:station.fit.record(state)
	station.selected=""
	station.refresh()
	station.home()
	station.say("已还原至当前实装配置")

func request_deploy():
	if order_panel.visible:return
	if station.strategic():
		station.leave_bench(true)
		return
	if station.active_fit()==station.order.actual() and details=="" and station.holding=="":
		station.deploy()
		return
	deploying=true
	signed={}
	order_title.text="出击核对    /    "+station.order.ledger.fleet[station.order.machine].name
	var current=Fit.Catalog.resolve(station.order.actual(),station.fit.reinforced).weapon_label()
	order_rows.text="工位有尚未实装的改动。\n\n出击使用当前实装    /    "+current+"\n试装方案不会带入战场。"
	order_total.text="未签收的部件不会扣费"
	controls.seal.text="按实装部署"
	controls.seal.disabled=not station.order.ledger.ready(station.order.machine)
	order_panel.show()
	sync_faces()

func review():
	if station.holding!="" or not station.pending.is_empty():return
	var plan=station.active_fit()
	signed=station.order.quote(plan)
	deploying=false
	order_title.text="实装核对单    /    "+station.order.ledger.fleet[station.order.machine].name
	var rows=[]
	if signed.slots.weapon_l!=station.order.ledger.fleet[station.order.machine].slots.weapon_l or signed.slots.weapon_r!=station.order.ledger.fleet[station.order.machine].slots.weapon_r:
		var dp:int=station.order.ledger.dp_cost_for_slots(signed.slots)
		var availability="%d DP"%dp if dp>0 else "未齐装"
		rows.append("武器     "+Fit.Catalog.from_slots(signed.slots).weapon_label()+"    /    "+availability)
	if signed.slots.armor!=station.order.ledger.fleet[station.order.machine].slots.armor:
		rows.append("主甲     "+Fit.label(signed.slots.armor))
	for id in signed.bill:
		rows.append("补购     %s   × %d      %d IP"%[Fit.label(id),signed.bill[id],signed.bill[id]*station.order.ledger.price(id)])
	var names=[]
	for id in signed.returned:names.append(Fit.Catalog.find(id).short_name)
	if not names.is_empty():rows.append("归库     "+"  /  ".join(names))
	if signed.bill.is_empty():rows.append("本次无需补购")
	rows.append("作业     %d 处变更     /     分队库存优先"%signed.edits)
	order_rows.add_theme_font_size_override("font_size",15 if rows.size()>5 else 17)
	order_rows.add_theme_constant_override("line_spacing",3 if rows.size()>5 else 7)
	order_rows.text="\n".join(rows)
	order_total.text=signed.error if signed.error else "本次支出   %d IP      /      余额   %d → %d"%[signed.cost,signed.ip,signed.ip-signed.cost]
	controls.seal.text="确认补购并实装" if signed.cost else "确认实装"
	controls.seal.disabled=signed.error!="" or not signed.edits
	order_panel.show()
	sync_faces()

func close_order():
	spare_id=""
	order_panel.hide()
	signed={}
	deploying=false

func sign_order():
	if not order_panel.visible or controls.seal.disabled:return
	if spare_id!="":
		var ledger=station.order.ledger
		var part:=spare_id
		if signed.source!=details or signed.cost!=ledger.price(part) or signed.balance!=ledger.ip:
			close_order()
			_purchase_spare(part)
			return
		if not ledger.buy(spare_id):
			order_total.text=ledger.error
			return
		close_order()
		station.cue("select")
		sync()
		station.say("采购入库    /    "+Fit.label(part))
		return
	if deploying:
		close_order()
		station.deploy()
		return
	if not station.order.submit(station.active_fit(),signed):
		review()
		order_title.text="库存已变，请重新核对"
		if station.order.ledger.error!="":order_total.text=station.order.ledger.error
		return
	var cost=signed.cost
	var returned:int=signed.returned.size()
	close_order()
	if details!="":commit_trial()
	station.fit.reinforced=station.order.ledger.fleet[station.order.machine].slots.armor=="reinforced"
	station.fit.state=station.order.actual()
	station.refresh()
	station.fit.past.clear()
	station.fit.future.clear()
	station.cue("land")
	station.say("已实装    /    支出 %d IP"%cost+("    /    归库 %d 件"%returned if returned else ""))
	sync()

func sync():
	super.sync()
	if not prepared:return
	sync_faces()
	queue_redraw()

func sync_faces():
	for id in caps:
		var b=controls[id]
		var lit=(id=="shell") or (id=="rack" and drawers.Left.open and not company_mode) or (id=="mirror" and station.paired)
		caps[id].sync(b.text,"",lit,station.sound)
	online.set_value(1 if station.selected!="" or details!="" or station.holding!="" else 0)

func update_quote():
	if not station:return
	var build=Fit.Catalog.resolve(station.active_fit(),station.fit.reinforced)
	var armor=build.armor
	details_cost.text="前 %d     侧 %d     后 %d   mm"%[armor.front,armor.side,armor.rear]
	quote.text="方案造价    %d IP"%build.total()
	quote.tooltip_text="完整机体参考价格，实装仅补购缺件"

func sync_info():
	super.sync_info()
	if not prepared:return
	var b=station
	var order=b.order
	var ledger=order.ledger
	var summary=order.quote(b.active_fit())
	var working=b.holding!="" or not b.pending.is_empty()
	var both=Fit.leg(details) or Fit.leg(b.holding)
	controls.shop.disabled=details!="" and not ledger.price(details)
	controls.shop.text="采购备件" if details!="" else "军需采购"
	controls.shop.tooltip_text="进入军需采购台" if details=="" and b.can_shop() else "在仓库选一件，单独采购入库，保留当前试装"
	controls.mirror.visible=both
	controls.mirror.text="双髋    × 2" if b.paired else "单侧    × 1"
	controls.submit.disabled=working or not summary.edits or summary.error!=""
	controls.submit.tooltip_text=summary.error if summary.error else "核对缺件、退库及支出"
	controls.revert.disabled=b.active_fit()==order.actual() and details=="" and not working
	controls.revert.tooltip_text="放弃试装并恢复当前实装"
	status_ip.text="%05d IP"%ledger.ip
	job_summary.text=summary.error if summary.error else "待补购     %d IP"%summary.cost if summary.cost else "待实装   %02d 处"%summary.edits if summary.edits else "实装一致"
	controls.remove.text="确认拆除" if not b.pending.is_empty() else "拆下"
	controls.pick.text="手动对位"
	controls.clear.text="取消试装" if details!="" else "整机"
	controls.rotate.text="调整角度"
	controls.cancel.text="取消"
	controls.swap.text="加入方案" if details!="" else "更换部件"
	var whole=b.selected=="" and details=="" and not working
	machine_name.visible=whole and not company_mode
	for row in company_rows:row.queue_redraw()
	if whole:
		title.text=ledger.fleet[order.machine].name+"   /   整机"
		title_sub.text=Machines.nameplate()
		var projected:int=ledger.dp_cost_for_slots(summary.slots)
		var active:int=ledger.dp_cost(order.machine)
		var dp_line="部署消耗     %d DP"%projected if projected else "方案缺件    /    无法部署"
		if projected and active and projected!=active:dp_line="部署消耗     %d → %d DP"%[active,projected]
		machine_name.text="已装   %02d 件      接口   %02d / %02d\n"%[b.nodes.size(),b.nodes.size()-1,Fit.PORTS.size()]+dp_line
		current_price.text="机体造价    %d IP"%b.fit.resolve().total()
		buttons_for([])
	elif details!="":
		if proposal.has("after"):
			var count=proposal.targets.size()
			var unit=ledger.price(details)
			current_price.text="所需 %d    库存 %d    单价 %d IP"%[count,ledger.stock.get(details,0),unit] if unit else "试验件    /    仅供预览"
			if Fit.is_weapon(details):
				var fresh=Fit.Catalog.gun(details)
				var old=Fit.Catalog.gun(b.fit.state.get(stock_slot,{}).get("part",""))
				if old:
					if old.is_missile() or fresh.is_missile():readout.text=guided_comparison(old,fresh)
					else:readout.text="               方案       试装\n射速        %d    →    %d\n穿深          %d    →    %d mm\n散布       %.2f°    →    %.2f°"%[old.rpm,fresh.rpm,old.primary.penetration_mm[0].y,fresh.primary.penetration_mm[0].y,old.base_cone,fresh.base_cone]
		else:
			buttons_for(["pickside","clear"] if Fit.is_weapon(details) or (Fit.leg(details) and not proposal.pair) else ["clear"])
	elif not working:
		if b.selected=="cab":buttons_for(["clear"])
		elif b.selected in Fit.WEAPON_SLOTS and b.fit.state.get(Fit.LEFT,{}).get("part","")!=b.fit.state.get(Fit.RIGHT,{}).get("part",""):
			controls.pickside.text="左右换位" if b.fit.state.has(Fit.LEFT) and b.fit.state.has(Fit.RIGHT) else "移到右挂" if b.selected==Fit.LEFT else "移到左挂"
			buttons_for(["swap","pickside","remove","clear"])
		else:buttons_for(["swap","remove","clear"])
	for key in cards:
		var item=cards[key]
		item.lit=key==b.fit.state.get("cab",{}).get("plate","")
		var cost=ledger.price(key)
		item.sub="备件 %02d   /   %d IP"%[ledger.stock.get(key,0),cost] if cost>0 else "试验件"
		item.tooltip_text=Fit.label(key)+"\n"+item.sub+"\n单击试装或拖至同类部件替换"
		if key in station.order.Supply.slot_ids("armor"):
			var plate=Fit.Catalog.find(key)
			item.tooltip_text="%s   /   正面 %d   侧面 %d   后部 %d mm\n单击加入方案，核对实装后生效"%[plate.display_name,plate.front,plate.side,plate.rear]
		item.restyle()

func switch_mode(grid:bool):
	super.switch_mode(grid)
	for kind in station.order.Supply.slot_ids("armor"):
		var item=Tray.new()
		item.kind=kind
		item.slot="armor"
		item.compact=grid
		item.caption=Fit.label(kind)
		item.picture=thumbnails["cab"].get_texture()
		item.custom_minimum_size=Vector2(121,112) if grid else Vector2(244,74)
		item.details_requested.connect(select_plate.bind(kind))
		rack.add_child(item)
		cards[kind]=item
	apply_filter()
	if prepared:sync_info()

func select_plate(id:String):
	if id not in station.order.Supply.slot_ids("armor"):return
	station.cancel()
	var state=station.fit.state.duplicate(true)
	if state.cab.get("plate","")==id:
		station.say("当前方案已选    /    "+Fit.label(id))
		return
	state.cab.plate=id
	station.fit.record(state)
	station.selected=""
	station.refresh()
	station.say("方案主甲    /    "+Fit.label(id)+"    ·    核对实装后生效")

func sync_hint():
	if not prepared:return
	var b=station
	var text=""
	if b.holding!="":
		text="移至同类部件或接口进行试装" if b.snap=="" else b.preview.get("why","松开试装" if b.rack_drag else "单击试装")
	elif not b.pending.is_empty():text="连同附件拆下 %d 件，确认后加入方案"%b.pending.size()
	elif b.note!="":text=b.note
	elif details!="":text="试装中    /    尚未扣费" if proposal.has("after") else proposal.get("why","")
	elif b.selected!="":text="已选    /    "+b.fit.title(b.selected)
	elif not b.nodes.has("bed"):text="先安装底架"
	else:text="点选机体部件    /    按住 Alt 查看标注"
	instruction.text=text
	var start=604 if controls.mirror.visible else 439
	instruction.position=Vector2(start,10)
	instruction.size=Vector2(size.x-start-(225 if company_mode else 500),48)
	instruction.add_theme_color_override("font_color",Metal.GOLD if details!="" or b.note!="" else Metal.OFF)

func installed_label(slot:String)->String:
	return Fit.label(station.fit.state[slot].part)

func _draw():
	badges.clear()
	if not prepared or hidden_view or not station:return
	super._draw()
	var b=station
	if b.holding!="" or not b.pending.is_empty() or details!="":return
	var lanes=[]
	for s in ["cab",Fit.LEFT,Fit.RIGHT,"bed","L","R"]:
		if not b.nodes.has(s) or not (b.labels_held or s==b.hovered or s==b.selected):continue
		var world=b.parts.bounds(b.nodes[s]).get_center()
		if b.cam.is_position_behind(world):continue
		var src=b.cam.unproject_position(world)
		if not Rect2(Vector2.ZERO,size).has_point(src):continue
		var side=-1 if s in ["cab","bed"] else 1
		if s in ["L","R"] and b.nodes.has("R") and b.nodes.has("L"):
			var other=b.parts.bounds(b.nodes["R" if s=="L" else "L"]).get_center()
			side=-1 if src.x<b.cam.unproject_position(other).x else 1
		if s in Fit.WEAPON_SLOTS:
			var opposite=Fit.RIGHT if s==Fit.LEFT else Fit.LEFT
			if b.nodes.has(opposite):
				var center_other=b.parts.bounds(b.nodes[opposite]).get_center()
				side=-1 if src.x<b.cam.unproject_position(center_other).x else 1
			else:side=-1 if s==Fit.LEFT else 1
			# A gun's bounding box also spans the hanging feed, below its body.
			var found=false
			for dy in [0,-.025,-.048,-.08,.025,.055]:
				for dx2 in [0,.065,.12,-.095]:
					var candidate=src+Vector2(dx2,dy)*size.y
					if b.parts.pick(b.nodes,b.cam,candidate)==s:
						src=candidate
						found=true
						break
				if found:break
		var dx=clampf(size.x*.26,285.,485.)
		var center=port_label(src+Vector2(side*dx,{"cab":-55,Fit.LEFT:-110,Fit.RIGHT:-70,"bed":20,"L":95,"R":65}[s]))
		var left=460. if drawers.Left.open else 122.
		var right=size.x-(460. if drawers.Right.open else 122.)
		center.x=clampf(center.x,left,right)
		if absf(center.x-src.x)<125:center.x=left if side<0 else right
		for prev in lanes:
			if absf(center.x-prev.x)<210 and absf(center.y-prev.y)<53:center.y=prev.y+53 if prev.y<size.y-165 else prev.y-53
		lanes.append(center)
		var selected=s==b.selected
		var ink=Metal.GOLD if selected else Color("efe1bf")
		var box=Rect2(center-Vector2(103,21),Vector2(206,42))
		badges[s]=box
		var sign=signf(center.x-src.x)
		var path=PackedVector2Array([src,Vector2(center.x-122*sign,center.y),Vector2(center.x-102*sign,center.y)])
		draw_polyline(path,Color("101812aa"),3.,true)
		draw_polyline(path,ink,1.15,true)
		draw_circle(src,5,Color("0c100e"))
		draw_arc(src,4,0,TAU,16,ink,1.5,true)
		draw_style_box(Metal.box(Color("171f1aed"),Color(ink,.67),3,1,2),box)
		Metal.lamp(self,box.position+Vector2(17,21),Metal.GOLD,selected)
		draw_string(font,box.position+Vector2(32,27),preload("res://content/words.gd").display(LABELS[s]),0,39,15,Metal.OFF)
		draw_string(font,box.position+Vector2(75,27),preload("res://content/words.gd").display(installed_label(s)),0,129,16,ink)
