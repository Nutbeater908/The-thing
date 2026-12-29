extends Control
## A sheet describes one slot. Only the station callback may edit a draft.
const Metal=preload("../metal.gd")
const Tray=preload("../tray.gd")
const Arena=preload("arena_sheet.gd")
const ROW:=67
const GAP:=4
var _sheet:Callable
var _apply:Callable
var _content:Control
var _anchor:=Vector2.INF
var slot:=""

func _init():
	name="SlotMenu"
	hide()
	mouse_filter=Control.MOUSE_FILTER_STOP
	mouse_force_pass_scroll_events=false
	z_index=160

func setup(station,sheet:=Callable(),apply:=Callable()):
	if not sheet.is_valid():
		sheet=Arena.sheet.bind(station)
		apply=Arena.apply_row.bind(station)
	_sheet=sheet
	_apply=apply
	Metal.skin(self,true)
	get_viewport().size_changed.connect(close)

func close():
	hide()
	slot=""

# Return from the station's _input for GUI dispatch over controls. An outside
# left click must reach the new 3D target in the same frame.
func intercept(event:InputEvent)->bool:
	if not visible:return false
	if event is InputEventKey:
		if event.keycode==KEY_ALT:return false
		if event.pressed and event.keycode==KEY_ESCAPE:
			close()
			get_viewport().set_input_as_handled()
		return true
	if not event is InputEventMouse:return false
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
		close()
		get_viewport().set_input_as_handled()
		return true
	if get_global_rect().has_point(event.position):return true
	if event is InputEventMouseButton and event.pressed:close()
	return false

func open_stats():
	open_slot("stats")

func open_slot(id:String,pixel:=Vector2.INF):
	var data:Dictionary=_sheet.call(id)
	if data.is_empty():
		close()
		return
	if is_instance_valid(_content):
		_content.hide()
		_content.queue_free()
	_content=Control.new()
	_content.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(_content)
	_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	slot=id
	_anchor=pixel
	var view:=get_viewport_rect().size
	if id=="stats":
		_stats(data)
		global_position=((view-size)*.5).round()
	else:
		if not _anchor.is_finite():_anchor=view*.5
		_options(data,view)
		# Prefer the outer side of the click, leaving the machine exposed.
		var left:=_anchor.x<view.x*.5
		if _anchor.x<size.x+28:left=false
		elif view.x-_anchor.x<size.x+28:left=true
		var x:=_anchor.x-size.x-22 if left else _anchor.x+22
		var y:=_anchor.y-148.
		global_position=Vector2(clampf(x,12,view.x-size.x-12),clampf(y,82,view.y-size.y-76)).round()
	_label(data.get("title","整机数据"),Rect2(26,9,size.x-150,36),20,Metal.TEXT)
	_label(data.get("code",""),Rect2(size.x-198,9,126,36),15,Metal.GOLD,true)
	_key("×",Rect2(size.x-60,11,36,32),close)
	show()
	move_to_front()

func _label(value:String,r:Rect2,px:int,color:Color,right:=false):
	var label:=Label.new()
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.text=value
	label.clip_text=true
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	if right:label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",color)
	label.position=r.position
	label.size=r.size
	_content.add_child(label)

func _key(value:String,r:Rect2,action:Callable,lit:=false):
	var key:=Button.new()
	key.text=value
	key.position=r.position
	key.size=r.size
	key.focus_mode=Control.FOCUS_NONE
	key.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	key.add_theme_font_size_override("font_size",16)
	Metal.key(key,"down" if lit else "normal")
	_content.add_child(key)
	key.pressed.connect(action)

func _options(data:Dictionary,view:Vector2):
	var tabs:Array=data.get("tabs",[])
	var rows:Array=data.get("rows",[])
	var note:String=data.get("note","")
	var width:=minf(440.,view.x-24)
	var cols:=mini(tabs.size(),4)
	var y:=65
	for i in tabs.size():
		var entry=tabs[i]
		var w:=floorf((width-30)/cols)
		_key(entry[1],Rect2(17+w*(i%cols),y,w-4,33),open_slot.bind(entry[0],_anchor),entry[0]==data.get("active_tab",slot))
		if i%cols==cols-1 or i==tabs.size()-1:y+=40
	var foot:=45 if not note.is_empty() else 21
	var height:=mini((ROW+GAP)*maxi(rows.size(),1)-GAP,maxi(ROW,int(view.y)-y-foot-162))
	size=Vector2(width,y+height+foot)
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.position=Vector2(16,y)
	scroll.size=Vector2(width-32,height)
	_content.add_child(scroll)
	var list:=VBoxContainer.new()
	list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",GAP)
	scroll.add_child(list)
	for row in rows:
		var tray:=Tray.new()
		tray.slot=slot
		tray.kind=row.id
		tray.caption=row.title
		tray.sub=row.get("text","")
		tray.picture=row.get("photo")
		tray.picked=row.get("active",false)
		tray.lit=false
		tray.tooltip_text=row.get("tip","")
		tray.custom_minimum_size.y=ROW
		list.add_child(tray)
		if row.get("disabled",false):
			tray.modulate=Color(.65,.65,.65)
			tray.mouse_default_cursor_shape=Control.CURSOR_ARROW
		else:
			tray.details_requested.connect(_choose.bind(slot,row))
	if rows.is_empty():_label(data.get("empty","没有兼容部件"),Rect2(24,y,width-48,height),17,Metal.OFF)
	if not note.is_empty():_label(note,Rect2(24,size.y-40,width-48,30),14,Metal.OFF)

func _choose(id:String,row:Dictionary):
	close()
	_apply.call(id,row)

func _stats(data:Dictionary):
	var b=data.build
	var drive=b.leg.mobility
	var plate=b.armor
	var ring:=preload("res://parts/profiles/mobility/t2_ring.tres")
	var motion:=[
		["前进速度","%.2f m/s"%drive.forward],
		["倒车速度","%.2f m/s"%drive.reverse],
		["横移速度","%.2f m/s"%drive.strafe],
		["加速 / 制动","%.1f  /  %.1f m/s²"%[drive.acceleration,drive.brake]],
		["底架转向","%.1f °/s"%drive.yaw_speed_deg],
		["机舱回转","%.1f °/s"%ring.rate if b.cabin.rig_key==Arena.Trial.T2 else "随底架"]]
	var hull:=[
		["机舱",b.cabin.display_name],
		["底架",b.frame.display_name],
		["装甲方案",plate.short_name],
		["正 / 侧 / 后","%d  /  %d  /  %d mm"%[plate.front,plate.side,plate.rear]]]
	for side in ["L","R"]:
		var leg=b.legs.get(side,b.leg)
		var mm=b.leg_protection.get("leg_"+side,b.protection.leg)
		hull.append(["左腿" if side=="L" else "右腿","%s    %d mm"%[leg.short_name,mm]])
	var units:=[]
	for id in ["ENG","GEN","BAT","RAD","BUS","FEED"]:
		var item=b.modules.get(id)
		var value:String=item.short_name if item else "—"
		if item and id=="BAT":value+="    %.1f s"%item.emergency_seconds
		if item and id=="RAD":value+="    受损保速 %d%%"%roundi(item.damaged_speed_ratio*100.)
		units.append([Arena.Kit.NAMES[id],value])
	var arms:=[]
	for side in ["L","R"]:
		var gun=b.weapons.get(side)
		var label:="左挂点" if side=="L" else "右挂点"
		if gun:
			arms.append([label,Arena.model_label(gun)+"    "+gun.mount_profile.code])
			arms.append(["弹种 / 射程","%s    %d m"%[Arena.ammo_label(gun),gun.effective_range()]])
			arms.append(["效能",Arena.ballistics(gun)])
		else:arms.append([label,"空置"])
	size=Vector2(792,586)
	_group(19,65,"车体与防护",hull)
	_group(400,65,"机动性能",motion)
	_group(19,316,"内部设备",units)
	_group(400,316,"武器系统",arms)

func _group(x:int,y:int,heading:String,rows:Array):
	var panel:=Panel.new()
	panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	panel.position=Vector2(x,y)
	panel.size=Vector2(372,243)
	panel.add_theme_stylebox_override("panel",Metal.box(Color("151d19"),Metal.EDGE))
	_content.add_child(panel)
	_label(heading,Rect2(x+16,y+5,336,32),17,Metal.GOLD)
	for i in rows.size():
		var top:=y+38+i*33
		var band:=ColorRect.new()
		band.mouse_filter=Control.MOUSE_FILTER_IGNORE
		band.color=Color(1,1,1,.046 if i%2==0 else .01)
		band.position=Vector2(x+5,top)
		band.size=Vector2(362,32)
		_content.add_child(band)
		_label(rows[i][0],Rect2(x+16,top,150,32),15,Metal.OFF)
		_label(rows[i][1],Rect2(x+111,top,245,32),16,Metal.MINT,true)
