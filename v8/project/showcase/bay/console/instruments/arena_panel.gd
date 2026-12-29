extends "res://showcase/bay/console/instruments/instrument_panel.gd"
## Same room, workstation, drawers, keycap recipes, ZS-6, labels and inspection
## controls as the company workshop. This exercise issues no company stores.
const Trial=preload("res://showcase/t2/trial.gd")
const Kit=Trial.Fit
const MODELS=[Trial.M1,Trial.T2]
const ROUNDS=preload("../arena_signal.gd").ROUNDS
const QUICK_SLOTS=[Fit.LEFT,Fit.RIGHT,"skin"]
var catalog:Dictionary={}
var pictures:Dictionary={}
var target_slot:=Fit.RIGHT

func prepare_thumbnails():
	# Roster pictures are shared stills. No live thumbnail viewports in the arena.
	types.clear()
	populate()

func photo(id:String)->Texture2D:
	if pictures.has(id):return pictures[id]
	var path:="res://showcase/t2/thumbnails/"+id+".png"
	var tex:Texture2D
	if ResourceLoader.exists(path):
		tex=load(path)
	elif FileAccess.file_exists(path):
		var img:=Image.new()
		if img.load_png_from_buffer(FileAccess.get_file_as_bytes(path))==OK:
			img.generate_mipmaps()
			tex=ImageTexture.create_from_image(img)
	pictures[id]=tex
	return tex

func model_id()->String:
	return "T2" if station.selection.model==Trial.T2 else "M1"

func populate():
	catalog.clear()
	var data=station.selection
	for kind in Trial.options(data.model==Trial.T2):
		if kind=="":continue
		var gun=Trial.weapon(kind)
		catalog[kind]=["武器",gun.short_name,gun.mount_profile.code+"   /   "+ROUNDS.get(gun.primary.label,gun.primary.label),kind,"gun",gun.description]
	for model in [Trial.M1,Trial.T2]:
		catalog[model]=["运动",Kit.LEG_NAMES[model],"通用髋座","leg_m1" if model==Trial.M1 else "leg_t2","leg","可单独更换任一侧，或同时更换两腿"]
	for shield in Kit.STOCK[data.model]:
		catalog[shield.part_id]=["结构",shield.short_name,"装甲   /   %d mm"%shield.front,"cab_"+model_id().to_lower(),"skin",shield.description]
	for key in Kit.KITS:
		for item in Kit.KITS[key]:
			catalog[item.part_id]=["结构",item.short_name,Kit.NAMES[key],key.to_lower(),key,item.description]

func setup(bay):
	super.setup(bay)
	controls.rack.text="整机数据"
	controls.rack.tooltip_text="查看当前机体的完整参数    I"
	controls.shop.text="涂装"
	controls.shop.tooltip_text="整机与部件涂装    G"
	controls.base.text="主菜单"
	controls.base.tooltip_text="返回主菜单"
	controls.battle.tooltip_text="进入战前部署    F8"
	controls.range.tooltip_text="前往靶场    F5"
	controls.save.text="左右换位"
	controls.save.tooltip_text="交换左右武器和弹鼓"
	controls.load.text="试转挂架"
	controls.load.tooltip_text="演示挂架的水平和俯仰行程    空格"
	controls.submit.text="确认整套方案"
	controls.submit.tooltip_text="保存两台机体的配装、涂装和当前出战机体"
	controls.revert.text="放弃草稿"
	controls.revert.tooltip_text="撤销两台机体尚未确认的更改"
	controls.rotate.text="单机对抗"
	controls.rotate.tooltip_text="在钢厂中对抗一台移动机    F6"
	machine_name.hide()
	buttons_for([])
	controls.rotate.reparent($Bottom,false)
	controls.rotate.show()
	controls.submit.reparent($Right,false)
	controls.revert.reparent($Right,false)
	layout_drawers()
	sync()

func setup_rack():
	status=tag($Left,"演习机库",22,11,158,36,21)
	plate($Left,184,15,99,28,Color("16201b"),Color("0c100b"))
	mode_lamp=light($Left,201,29)
	subtitle=tag($Left,"",214,15,69,27,15,Metal.MINT,1)
	# Base panel expects a search focus target and a grid key during setup.
	search=LineEdit.new()
	$Left.add_child(search)
	search.hide()
	keycap($Left,"grid","",0,0,2,2,"").hide()
	for i in MODELS.size():
		var model:String=MODELS[i]
		var b=button($Left,model,"",0,"切换至 "+Trial.Names.display_name(model),select_machine.bind(model))
		b.position=Vector2(16,69+318*i)
		b.size=Vector2(FACE_W,306)
		b.flat=true
		b.draw.connect(draw_machine.bind(b,model))
		b.mouse_entered.connect(b.queue_redraw)
		b.mouse_exited.connect(b.queue_redraw)
		photo("cab_t2" if model==Trial.T2 else "cab_m1")
	for i in QUICK_SLOTS.size():
		var slot:String=QUICK_SLOTS[i]
		var access=button($Left,slot,"",0,["更换左侧武器","更换右侧武器","更换装甲"][i],open_row.bind(slot))
		access.flat=true
		access.custom_minimum_size=Vector2.ZERO
		access.size=Vector2(250,30)
		access.add_theme_stylebox_override("hover",Metal.box(Color("ffc46d16"),Color("ffc46d88")))
		access.add_theme_stylebox_override("pressed",Metal.box(Color("ffc46d32"),Metal.GOLD))
	stock_foot=tag($Left,"切换机体保留草稿",12,695,282,34,15,Metal.TEXT,1)

func open_row(slot:String):
	var target:Rect2=controls[slot].get_global_rect()
	station.select_slot(slot,Vector2(target.end.x,target.get_center().y))

func select_machine(model:String):
	if station.selection.model!=model:station.switch_model(model)

func gun_caption(cfg:Dictionary,hand:String)->String:
	var weapon=Trial.weapon(cfg[hand])
	if not weapon:return "空置"
	if weapon.is_pod():return weapon.short_name+("  高爆弹" if Trial.explosive(cfg,hand) else "  破甲弹")
	return weapon.short_name+("  双联导弹" if weapon.is_missile() else "  机炮")

func draw_machine(b:Button,model:String):
	if not prepared:return
	var cfg:Dictionary=station.draft_for(model)
	var active:bool=station.selection.model==model
	var dirty:bool=station.has_draft(model)
	var hot:bool=b.is_hovered()
	var rim=Metal.GOLD if active else Metal.TEXT if hot else Metal.EDGE
	var area=Rect2(Vector2.ZERO,b.size)
	b.draw_style_box(Metal.box(Color("202720"),Color("0d100c"),5,2,3),area)
	b.draw_style_box(Metal.box(Color("414639") if active or hot else Color("31382e"),rim,4,2 if active else 1),area.grow(-3))
	Metal.lamp(b,Vector2(21,25),Metal.MINT,active)
	b.draw_string(font,Vector2(37,32),preload("res://content/words.gd").display(Trial.Names.display_name(model)),0,171,18,Metal.TEXT)
	b.draw_string(font,Vector2(208,31),preload("res://content/words.gd").display("草稿" if dirty else "当前" if active else "待命"),1,53,16,Metal.GOLD if dirty else Metal.MINT if active else Metal.OFF)
	var pane=Rect2(12,46,250,153)
	b.draw_style_box(Metal.box(Color("1e2520") if hot or active else Color("181e1a"),Color("10140f"),2,2),pane)
	for i in range(1,10):
		b.draw_line(Vector2(12+i*25,48),Vector2(12+i*25,197),Color("ffffff0b"))
	for i in range(1,6):
		b.draw_line(Vector2(14,48+i*25),Vector2(260,48+i*25),Color("ffffff0b"))
	var image=photo("cab_t2" if model==Trial.T2 else "cab_m1")
	if image:
		var span:Vector2=image.get_size()
		var bounds=span*minf(244./span.x,149./span.y)
		b.draw_texture_rect(image,Rect2(pane.get_center()-bounds*.5,bounds),false)
	var values=[gun_caption(cfg,"L"),gun_caption(cfg,"R"),Kit.pick(cfg,"skin").short_name]
	for i in 3:
		var y=225+i*31
		b.draw_string(font,Vector2(18,y),preload("res://content/words.gd").display(["左挂","右挂","装甲"][i]),0,56,16,Metal.OFF)
		var blank=values[i]=="空置"
		var value="挂载武器" if active and blank else values[i]
		b.draw_string(font,Vector2(76,y),preload("res://content/words.gd").display(value),2,157 if active else 178,16,Metal.GOLD if active and blank else Metal.TEXT)
		if active:
			var point=Vector2(247,y-6)
			b.draw_polyline(PackedVector2Array([point+Vector2(-5,-5),point,point+Vector2(-5,5)]),Metal.GOLD,1.7,true)
		if i!=2:b.draw_line(Vector2(16,y+9),Vector2(258,y+9),Color("12171299"))

func slide(key:String,opened:bool,animate:=true):
	super.slide(key,not hidden_view if key=="Left" else opened,animate)
	if key=="Left":
		drawers.Left.grip.hide()
		catalog_open=false

func toggle(key:String):
	if key=="Left":
		if station.finishes.sheet.visible:station.finishes.toggle()
		station.slot_menu.open_stats()
	else:super.toggle(key)

func layout_drawers():
	super.layout_drawers()
	if not prepared:return
	for i in 4:
		place(["undo","redo","save","load"][i],[24,122,220,346][i],10,96 if i<2 else 124,48)
	place("mirror",474,10,125,48)
	place("rotate",size.x-162,9,137,50)
	place("submit",13,636,280,51)
	place("revert",13,688,280,45)
	job_summary.position.x=size.x-364
	sync_hint()

func setup_order():
	super.setup_order()
	controls.amend.text="取消"
	controls.amend.tooltip_text="回到装配台，保留草稿"
	controls.seal.text="确认并继续"
	controls.seal.tooltip_text="保存两台机体和当前出战机体，再继续"
	place("amend",27,320,116,60)
	place("seal",344,320,211,60)
	var discard=keycap(form,"discard","放弃并继续",145,320,197,60,"放弃更改，继续使用上次确认的方案",drop_and_continue)
	caps.discard=Face.new()
	discard.add_child(caps.discard)
	caps.discard.attach(discard,"a1-1",discard.text,"")

func show_pending(action:String):
	order_title.text="装配尚未确认    /    "+action
	var lines=PackedStringArray()
	for model in MODELS:
		var data:Dictionary=station.draft_for(model)
		var state="有更改" if station.has_draft(model) else "未更改"
		lines.append("%s    %s    左  %s    右  %s"%["T2" if model==Trial.T2 else "M1",state,gun_caption(data,"L"),gun_caption(data,"R")])
	lines.append("")
	lines.append("出战机体    "+Trial.Names.display_name(station.selection.model))
	order_rows.text="\n".join(lines)
	order_total.text="每台机体至少需要一件武器" if controls.seal.disabled else "放弃后将使用上次确认的机体与配装"
	order_panel.move_to_front()
	order_panel.show()
	sync_faces()

func hide_pending():order_panel.hide()
func close_order():station.resolve_pending("cancel")
func sign_order():station.resolve_pending("apply")
func drop_and_continue():station.resolve_pending("discard")

func nav(idx:int):
	match idx:
		0:station.whole()
		1,2:station.inspect_ui.select_mode(idx)
		3:station.launch()
		9:station.launch_arena()
		10:station.leave_bench()

func shop():station.finishes.toggle()
func revert():station.discard_draft()
func review():station.apply_draft()

func operate(id:String):
	if id=="rotate":station.launch(true)

func sync_hint():
	if not prepared:return
	instruction.text=station.note if station.note!="" else "点选机体部件更换    /    按住 Alt 查看标注"
	instruction.position=Vector2(605 if controls.mirror.visible else 475,10)
	instruction.size=Vector2(size.x-instruction.position.x-370,48)
	instruction.add_theme_color_override("font_color",Metal.GOLD if station.note!="" else Metal.TEXT)

func installed_label(slot:String)->String:
	if slot=="cab":return model_id()+" 机舱"
	if slot=="bed":return model_id()+" 底架"
	if slot in Fit.WEAPON_SLOTS:
		var gun=Trial.weapon(station.selection[side(slot)])
		if gun and gun.is_pod():return gun_caption(station.selection,side(slot))
		return gun.short_name if gun else "空置"
	if slot in ["L","R"]:return Kit.LEG_NAMES[Kit.pick(station.selection,"leg_"+slot)]
	if slot in Kit.NAMES:return Kit.pick(station.selection,slot).short_name
	return ""

func side(slot:String)->String:
	return "L" if slot in ["L",Fit.LEFT] else "R"

func compatible(kind:String,slot:String)->bool:
	if not catalog.has(kind):return false
	match catalog[kind][4]:
		"gun":return slot in Fit.WEAPON_SLOTS
		"leg":return slot in ["L","R"]
	return slot in ["cab","bed"]

func current(slot:String)->String:
	var data=station.selection
	if slot in Fit.WEAPON_SLOTS:return data[side(slot)]
	if slot in ["L","R"]:return Kit.pick(data,"leg_"+slot)
	if slot in Kit.NAMES:return Kit.part_id(Kit.pick(data,slot))
	return ""

func stats_for(slot:String)->String:
	var build=station.outfit_build
	var mob=build.leg.mobility
	var ar=build.armor
	if slot in Fit.WEAPON_SLOTS:
		var w=build.weapons.get(side(slot))
		if not w:return "挂座空置\n点选左栏的挂载武器即可装配"
		var value="%s    /    %s\n"%[w.mount_profile.code,ROUNDS.get(w.primary.label,w.primary.label)]
		value+=("爆炸半径    %.1f m"%w.primary.blast_radius if w.primary.high_explosive else "穿深    %d mm"%w.primary.penetration(0.))
		if w.is_pod():return value+"\n初速    %d m/s    弹鼓  %d 发\n射速    %d 发/分"%[w.flight_speed,w.round_count,w.rpm]
		return value+"\n有效射程    %d m\n"%w.effective_range()+("双联装    指令制导" if w.is_missile() else "射速    %d 发/分"%w.rpm)
	if slot in Kit.KITS and build.modules.has(slot):
		var item=build.modules[slot]
		return "耐久    %d\n"%item.points+item.description
	if slot=="skin" or slot=="cab":
		return ar.short_name+"\n正面    %d mm\n侧面    %d mm\n后部    %d mm"%[ar.front,ar.side,ar.rear]
	if slot in ["L","R"]:
		return "髋座    %d mm   腿甲    %d mm\n耐久    %d\n前进    %.1f m/s\n横移    %.1f m/s"%[build.leg_protection["hip_"+slot],build.leg_protection["leg_"+slot],build.modules[slot].points,mob.forward,mob.strafe]
	return "左挂    %s\n右挂    %s\n前进    %.1f    后退    %.1f m/s\n横移    %.1f    底架    %d°/s"%[installed_label(Fit.LEFT),installed_label(Fit.RIGHT),mob.forward,mob.reverse,mob.strafe,mob.yaw_speed_deg]

func sync_faces():
	for id in caps:
		var b=controls[id]
		var lit=id=="shell" or (id=="mirror" and station.paired) or (id=="load" and station.sweep)
		caps[id].sync(b.text,"",lit,station.sound)
	online.set_value(1 if station.selected!="" else 0)

func sync():
	if not prepared or not station.rig:return
	var b=station
	var s:String=b.selected
	if s!="" and not drawers.Right.open and not hidden_view:slide("Right",true)
	var dirty:bool=b.has_draft()
	var empty_model:=""
	for model in MODELS:
		controls[model].queue_redraw()
		if not Trial.valid(b.draft_for(model)):empty_model="T2" if model==Trial.T2 else "M1"
	for i in QUICK_SLOTS.size():
		controls[QUICK_SLOTS[i]].position=controls[b.selection.model].position+Vector2(12,203+31*i)
	controls.undo.disabled=b.fit.past.is_empty()
	controls.redo.disabled=b.fit.future.is_empty()
	for id in ["load","save"]:controls[id].disabled=b.mounts.is_empty()
	controls.mirror.visible=s in ["L","R"]
	controls.mirror.text="双腿联动" if b.paired else "单腿更换"
	controls.submit.disabled=not dirty or empty_model!=""
	controls.seal.disabled=empty_model!=""
	controls.revert.disabled=not dirty
	controls.load.text="停止试转" if b.sweep else "试转挂架"
	status_ip.text=model_id()+"  /  演习"
	job_summary.text="挂架试转中" if b.sweep else ""
	subtitle.text="就绪" if not b.mounts.is_empty() else "空置"
	mode_lamp.set_meta("hue",Metal.MINT if not b.mounts.is_empty() else Metal.GOLD)
	mode_lamp.queue_redraw()
	var code=current(s)
	var nameplate:String=Trial.Names.display_name(b.selection.model)
	title.text=catalog[code][1] if catalog.has(code) else installed_label(s) if s in SLOTS else nameplate
	var place_name:String=LABELS.get(s,Kit.NAMES.get(s,"整机"))
	title_sub.text=(place_name+"    /    "+nameplate) if s!="" else ("机舱独立回转" if b.selection.model==Trial.T2 else "整机转向")
	readout.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	readout.clip_text=true
	readout.text=stats_for(s)
	readout.tooltip_text=readout.text
	current_price.text=(empty_model+" 缺少武器") if empty_model!="" else ("方案尚未确认" if dirty else "方案已确认")
	current_price.add_theme_color_override("font_color",Metal.GOLD if dirty else Metal.MINT)
	trace.sync("cab" if code=="" else code,s,("stock" if b.has_draft(b.selection.model) else "installed") if s!="" else "whole")
	screen.clear_memory()
	sync_hint()
	sync_faces()
	queue_redraw()
