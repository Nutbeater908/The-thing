extends Control
const Fit = preload("res://showcase/bay/fit.gd")
const GRID = preload("res://showcase/bay/workstation_grid_card.tscn")
const LIST = preload("res://showcase/bay/workstation_list_card.tscn")
const GROUP = preload("res://showcase/bay/property_group.tscn")
const PLATE = preload("res://resources/ui/workstation/nested.tres")
const AMBER = Color("edb466")
const PALE = Color("ddd7c9")
const MUTED = Color("b4ada0")
var types: Array = Fit.Catalog.warehouse()
const DIR = {"Left":Vector2.LEFT,"Right":Vector2.RIGHT,"Top":Vector2.UP,"Bottom":Vector2.DOWN}
var station
var font: Font
var controls := {}
var cards := {}
var thumbnails := {}
var drawers := {}
var hidden_view := false
var restore_open := {}
var mode_grid := true
var category := "全部"
var details := ""
var manual_right := false
var search: LineEdit
var rack: GridContainer
var quote: Label
var details_cost: Label
var count_label: Label
var empty: Label
var status: Label
var instruction: Label
var title: Label
var title_sub: Label
var preview: TextureRect
var spec
var links

func row(parent: Node, gap:=6) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation",gap)
	parent.add_child(box)
	return box

func column(parent: Node, gap:=10) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation",gap)
	parent.add_child(box)
	return box

func space(parent: Node, vertical := false):
	var filler := Control.new()
	filler.mouse_filter = MOUSE_FILTER_IGNORE
	if vertical: filler.size_flags_vertical = SIZE_EXPAND_FILL
	else: filler.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(filler)

func label(parent: Node, text: String, px:=16, ink:=PALE) -> Label:
	var item := Label.new()
	item.text = text
	item.mouse_filter = MOUSE_FILTER_IGNORE
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	item.add_theme_font_size_override("font_size",px)
	item.add_theme_color_override("font_color",ink)
	parent.add_child(item)
	return item

func button(parent: Node, key: String, caption: String, wide: int, tip: String, act:=Callable()) -> Button:
	var item := Button.new()
	item.text = caption
	item.focus_mode = FOCUS_NONE
	item.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	item.custom_minimum_size = Vector2(wide,36)
	item.add_theme_font_size_override("font_size",16)
	item.tooltip_text = tip
	parent.add_child(item)
	item.pressed.connect(act if act.is_valid() else station.action.bind(key))
	controls[key] = item
	return item

func emphasize(item: Button, enabled: bool):
	item.theme_type_variation = &"PrimaryButton" if enabled else &""
	item.add_theme_color_override("font_color",AMBER if enabled else PALE)

func bar(parent: Control) -> HBoxContainer:
	var box := row(parent,9)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 40
	box.offset_right = -40
	box.offset_top = 8
	box.offset_bottom = -8
	return box

func setup(bay):
	search = LineEdit.new()
	rack = GridContainer.new()
	preview = TextureRect.new()
	station = bay
	font = theme.default_font
	for kind in types+["cab"]:
		thumbnails[kind] = station.parts.thumbnail(self,kind)
	setup_bars()
	setup_rack()
	setup_info()
	for key in DIR:
		var panel: Control = get_node(key)
		var grip := button(self,"grip"+key,"",0,"收起面板",toggle.bind(key))
		grip.theme_type_variation = &"IconButton"
		var side: bool = DIR[key].x != 0
		grip.custom_minimum_size = Vector2(32,105) if side else Vector2(68,25)
		grip.add_theme_font_size_override("font_size",14)
		grip.size = grip.custom_minimum_size
		var delta: Vector2 = DIR[key] * (panel.size.x+9.0 if side else panel.size.y+1.0)
		drawers[key] = {"node":panel,"grip":grip,"open":true,"origin":panel.position,"shift":delta,"tween":null}
		slide(key,key!="Right",false)
	resized.connect(layout_drawers)
	get_viewport().size_changed.connect(fit_thumbnails)
	fit_thumbnails()
	layout_drawers()
	sync()

func fit_thumbnails():
	# The largest use is the 170-unit detail preview. Only redraw cached
	# stills when the actual display outgrows the cached texture.
	var factor := get_viewport().get_stretch_transform().get_scale().y
	var steps := maxi(4,ceili(170.*factor/88.))
	var pixels := Vector2i(100,88)*steps
	for vp in thumbnails.values():
		if vp.size == pixels: continue
		vp.size = pixels
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE

func layout_drawers():
	# Rebase both the open and the folded position. Never use a tween's
	# intermediate position as the origin on the next resize.
	for key in drawers:
		var d: Dictionary = drawers[key]
		var panel: Control = d.node
		if key in ["Left","Right"]:
			panel.size.y = size.y-128.
			d.origin = Vector2(8. if key=="Left" else size.x-panel.size.x-8.,64.)
		else:
			panel.size.x = size.x
			d.origin = Vector2(0.,0. if key=="Top" else size.y-panel.size.y)
		slide(key,d.open,false)

func setup_bars():
	var head := bar($Top)
	label(head,"整备终端  ",20)
	var plate := PanelContainer.new()
	plate.custom_minimum_size.x = 196
	plate.add_theme_stylebox_override("panel",PLATE)
	head.add_child(plate)
	label(plate,"试验机  01",16).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status = label(head,"",16)
	space(head)
	label(head,"右键环绕    中键平移    滚轮缩放    ",15,MUTED)
	button(head,"home","视角复位",93,"恢复整机视角  Home")
	button(head,"sound","音效",65,"开关环境声和操作声")
	button(head,"hide","观察  Tab",100,"隐藏面板，再按 Tab 恢复",toggle_view)
	var foot := bar($Bottom)
	button(foot,"undo","撤销",71,"撤销  Ctrl + Z")
	button(foot,"redo","重做",71,"重做  Ctrl + Y")
	emphasize(button(foot,"save","保存配置",115,"覆盖试验机 01  Ctrl + S"),true)
	button(foot,"load","载入配置",110,"载入试验机 01  Ctrl + O")
	instruction = label(foot,"",16)
	instruction.size_flags_horizontal = SIZE_EXPAND_FILL
	instruction.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	instruction.clip_text = true
	button(foot,"mirror","对称  关",126,"切换左右同时装配  M")
	button(foot,"rotate","换角度  R",110,"轮换机械腿的试装角度")
	button(foot,"focus","聚焦  F",93,"观察已选部件或对准的接口")
	button(foot,"remove","卸下  Del",108,"拆下所选部件及相连子件")
	button(foot,"cancel","取消  Esc",108,"取消当前操作",func(): station.key_action(KEY_ESCAPE,false,false))

func setup_rack():
	var body := column($Left,12)
	var head := row(body)
	label(head,"部件仓库",21)
	space(head)
	button(head,"grid","网格",84,"按网格陈列",switch_mode.bind(true))
	button(head,"list","列表",84,"按列表陈列",switch_mode.bind(false))
	var tabs := row(body)
	for group in ["全部","结构","运动","武器"]:
		var item := button(tabs,group,group,60,"显示"+group+"部件",filter_by.bind(group))
		item.size_flags_horizontal = SIZE_EXPAND_FILL
	search.placeholder_text = "搜索部件"
	search.clear_button_enabled = true
	search.custom_minimum_size.y = 40
	search.add_theme_font_size_override("font_size",16)
	search.text_changed.connect(func(_text): apply_filter())
	search.text_submitted.connect(func(_text): search.release_focus())
	body.add_child(search)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_child(scroll)
	var content := column(scroll)
	content.size_flags_horizontal = SIZE_EXPAND_FILL
	content.add_child(rack)
	rack.add_theme_constant_override("h_separation",8)
	rack.add_theme_constant_override("v_separation",10)
	empty = label(content,"没有匹配的部件",15,MUTED)
	empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count_label = label(body,"",15,MUTED)
	var cost := PanelContainer.new()
	cost.add_theme_stylebox_override("panel",PLATE)
	body.add_child(cost)
	var box := column(cost,5)
	quote = label(box,"",18,AMBER)
	details_cost = label(box,"",14,PALE)
	button(body,"armor_pack","",180,"切换正面加强或旧版均质主甲，出击时敌我使用同一方案",toggle_armor)

	switch_mode(true)

func toggle_armor():
	station.fit.reinforced = not station.fit.reinforced
	station.cue("select")
	if station.inspect_ui: station.inspect_ui.invalidate_bay()
	sync()

func update_quote():
	var plan = station.fit.resolve()
	var kit:String=plan.weapon_label()+("  +%d"%(plan.total()-plan.subtotal()) if plan.weapon else "")
	var plate=plan.armor
	var rates=plan.quote
	quote.text = "重腿出击    %d 工业点" % plan.total()
	details_cost.text = "机体 %d    ·    %s\n前 %s   侧 %s   后 %s   上斜 %s mm" % [plan.subtotal(),kit,String.num(plate.front,1),String.num(plate.side,1),String.num(plate.rear,1),String.num(plan.protection.main,1)]
	quote.tooltip_text = "机架与重腿 %d  /  油电 %d  /  观瞄 %d\n附件与总装 %d  /  舱甲与隔板 %d\n按重腿整机与已装武器计价。试装腿不影响出击报价。" % [rates.frame_and_legs,rates.power,rates.optics,rates.assembly,plate.cost]
	quote.mouse_filter = MOUSE_FILTER_PASS
	controls.armor_pack.text = plate.short_name + ("" if plan.reinforced else " %s mm"%String.num(plate.front,1)) + "    ⇄    切换装甲"

func switch_mode(grid: bool):
	mode_grid = grid
	rack.columns = 2 if grid else 1
	for card in rack.get_children(): card.free()
	cards.clear()
	for kind in types:
		var card = (GRID if grid else LIST).instantiate()
		rack.add_child(card)
		card.setup(kind,thumbnails[kind].get_texture(),grid,cards.size()+1)
		card.button_down.connect(take.bind(kind))
		card.details_requested.connect(inspect.bind(kind))
		cards[kind] = card
	emphasize(controls.grid,grid)
	emphasize(controls.list,not grid)
	apply_filter()
	if not drawers.is_empty(): sync()

func filter_by(group: String):
	category = group
	apply_filter()

func apply_filter():
	var count := 0
	var query := search.text.strip_edges()
	for group in ["全部","结构","运动","武器"]:
		emphasize(controls[group],group==category)
	for kind in cards:
		var matches: bool = category=="全部" or category==Fit.Catalog.find(kind).category()
		cards[kind].visible = matches and (query.is_empty() or Fit.label(kind).containsn(query))
		if cards[kind].visible: count += 1
	empty.visible = count==0
	count_label.text = "共 %d 种     ·     点击拿取或拖至接口" % count

func setup_info():
	var body := column($Right,10)
	label(body,"机体信息",21)
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel",PLATE)
	body.add_child(plate)
	preview.custom_minimum_size = Vector2(0,170)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	plate.add_child(preview)
	title = label(body,"",19)
	title_sub = label(body,"",15,AMBER)
	spec = GROUP.instantiate()
	links = GROUP.instantiate()
	for group in [spec,links]:
		body.add_child(group)
		group.get_node("Header").focus_mode = FOCUS_NONE
		group.get_node("Header").add_theme_font_size_override("font_size",16)
		for item in group.get_node("Content").get_children():
			item.add_theme_font_size_override("font_size",15)
		group.get_node("Content").add_theme_constant_override("separation",7)
	space(body,true)
	button(body,"pick","拿取部件",120,"从仓库拿取该部件",func(): take(details,false))
	button(body,"clear","返回整机",120,"清除当前选择",func(): details=""; station.choose(""))

func inspect(kind: String):
	station.choose("")
	details = kind
	manual_right = true
	slide("Right",true)
	sync()

func take(kind: String, drag:=true):
	details = ""
	station.begin(kind,drag)

func sync_info():
	var b = station
	if b.holding!="" or b.selected!="": details = ""
	var key: String = b.selected if b.fit.state.has(b.selected) else ""
	var kind: String = b.holding if b.holding!="" else (b.fit.state[key].part if key!="" else details)
	if kind=="": kind="cab"
	var data=Fit.Catalog.find(kind)
	preview.texture = data.icon if data and data.icon else thumbnails[kind].get_texture()
	title.text = Fit.label(kind)
	title_sub.text = "固定在吊架上"
	if details!="": title_sub.text = "仓库部件"
	elif b.holding!="": title_sub.text = "手持  ·  等待对位" if b.snap=="" else b.preview.get("why","已对准  ·  等待锁紧")
	elif not b.pending.is_empty(): title_sub.text = "待卸下  ·  共 %d 件" % b.pending.size()
	elif key in Fit.PORTS: title_sub.text = "已安装  ·  "+Fit.PORTS[key].name
	var rows := PackedStringArray()
	spec.tooltip_text = ""
	if Fit.leg(kind):
		var pitch: int = b.fit.state[key].pitch if key!="" else b.angle if b.holding!="" else 0
		rows.append("类型      运动件")
		rows.append("适配      "+["无","左髋","右髋","左髋、右髋"][data.sides])
		rows.append("髋轴      %d°" % pitch)
		if data.mobility:
			rows.append("前进 %.1f    后退 %.1f    横移 %.1f m/s" % [data.mobility.forward,data.mobility.reverse,data.mobility.strafe])
		else:rows.append("仅供试装    ·    出击使用重腿")
	elif Fit.is_weapon(kind):
		var gun = Fit.Catalog.gun(kind)
		rows.append("R04 通用      %d 工业点" % gun.cost)
		spec.tooltip_text = "武器上限 %s m，主弹穿深曲线至 %s m" % [String.num(gun.maximum_range,1),String.num(gun.primary.penetration_mm[-1].x,1)]
		if gun.is_missile():
			rows.append("%s     2 枚     有效 %d m" % [gun.primary.label,gun.effective_range()])
			rows.append("破甲穿深    %d mm" % gun.primary.penetration(0.))
			rows.append("发射后保持准星跟随目标")
		else:
			rows.append("%s     %d 发/分     有效 %s m" % [gun.primary.label,gun.rpm,String.num(gun.effective_range(),1)])
			rows.append("固有散布    %.2f°    每发 +%.2f°" % [gun.base_cone,gun.bloom_per_round])
			rows.append("连射增量上限    %.2f°" % gun.max_bloom)
		if gun.mass_kg>0:rows.append("质量    %.1f kg" % gun.mass_kg)
	elif kind==Fit.Catalog.frame.part_id:
		rows.append("类型      结构件")
		rows.append("适配      底架座")
		rows.append("下挂      左髋、右髋")
	else:
		rows.append("类型      机舱")
		rows.append("下挂      底架座")
	spec.heading = "部件资料"
	spec.lines = rows
	if Fit.is_weapon(kind):spec.get_node("Content/Value1").tooltip_text=spec.tooltip_text
	var sockets := PackedStringArray()
	for s in Fit.PORTS:
		var part: String = Fit.label(b.fit.state[s].part) if b.fit.state.has(s) else ("空闲" if b.fit.state.has(Fit.PORTS[s].parent) else "未装底架")
		sockets.append(Fit.PORTS[s].name+"    "+part)
	links.heading = "整机接口"
	links.lines = sockets
	controls.pick.visible = details!=""
	controls.clear.visible = details!="" or b.selected!=""
	if not manual_right and not hidden_view:
		var wanted: bool = key!="" or b.holding!=""
		if wanted!=drawers.Right.open: slide("Right",wanted)

func sync():
	if not station or drawers.is_empty(): return
	var b = station
	update_quote()
	status.text = "   部件  %d     |     底架  %s     |     髋位  %d / 2" % [b.nodes.size(),"已装" if b.nodes.has("bed") else "未装",int(b.nodes.has("L"))+int(b.nodes.has("R"))]
	controls.undo.disabled = b.fit.past.is_empty()
	controls.redo.disabled = b.fit.future.is_empty()
	controls.sound.text = "音效" if b.sound else "静音"
	controls.mirror.text = "对称  "+("开" if b.paired else "关")+"  M"
	emphasize(controls.mirror,b.paired)
	for k in cards:
		cards[k].picked = b.holding==k or details==k
		cards[k].restyle()
	controls.rotate.visible = Fit.leg(b.holding)
	controls.cancel.visible = b.holding!="" or not b.pending.is_empty()
	controls.focus.visible = b.holding=="" and b.pending.is_empty()
	controls.focus.disabled = b.selected==""
	controls.remove.visible = b.holding==""
	controls.remove.disabled = b.selected in ["","cab"]
	controls.remove.text = "确认卸下" if not b.pending.is_empty() else "卸下  Del"
	sync_info()
	sync_hint()
	queue_redraw()

func sync_hint():
	var b = station
	var hint := "点选部件查看连接  ·  Del 卸下  ·  Ctrl + S 保存"
	var color := PALE
	if b.holding!="":
		hint = "移到青色接口试装   ·   左键锁紧   /   Esc 放回"
		if b.snap!="":
			if b.preview.has("why"):
				hint = b.preview.why + ("   ·   R 换角度" if b.preview.has("at") else "   ·   可先拆下原件")
				if Fit.leg(b.holding) and b.paired and not b.nodes.has(b.snap) and not b.preview.has("at"):
					hint = b.preview.why+"   ·   按 M 切换单侧"
				color = b.RED
			else:
				hint = ("两侧已对准" if b.preview.targets.size()==2 else Fit.PORTS[b.snap].name+"已对准")+"   ·   左键锁紧   /   Esc 放回"
				color = b.GREEN
	elif not b.pending.is_empty():
		hint = "将连同子件卸下 %d 件   ·   再按 Del 确认   /   Esc 取消" % b.pending.size()
		color = AMBER
	elif b.note!="":
		hint = b.note
		color = AMBER
	elif b.selected!="":
		hint = "F 聚焦   ·   Del 卸下   ·   Esc 取消选择" if b.selected!="cab" else "机舱固定在吊架上   ·   F 聚焦"
	elif not b.nodes.has("bed"):
		hint = "拿起底架，移到机舱下方的青色接口"
	elif not b.nodes.has("L") and not b.nodes.has("R"):
		hint = "拿起机械腿   ·   M 切换双侧安装"
	instruction.text = hint
	instruction.add_theme_color_override("font_color",color)

func toggle(key: String):
	if key=="Right": manual_right = true
	slide(key,not drawers[key].open)

func slide(key: String, opened: bool, animate:=true):
	var d: Dictionary = drawers[key]
	if d.tween: d.tween.kill()
	if key=="Left" and not opened: search.release_focus()
	d.open = opened
	var exposed: Vector2 = d.origin
	var target: Vector2 = exposed if opened else exposed+d.shift
	var edge: Button = d.grip
	match key:
		"Left": edge.text = ("◀" if opened else "▶")+"\n仓\n库"
		"Right": edge.text = ("▶" if opened else "◀")+"\n机\n体"
		"Top": edge.text = "▲" if opened else "▼"
		"Bottom": edge.text = "▼" if opened else "▲"
	edge.tooltip_text = "收起面板" if opened else "展开面板"
	if animate and not station.instant:
		d.tween = create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN_OUT)
		d.tween.tween_method(position_panel.bind(key),d.node.position,target,.28)
	else: position_panel(target,key)

func position_panel(pos: Vector2, key: String):
	var d: Dictionary = drawers[key]
	d.node.position = pos
	match key:
		"Left": d.grip.position = pos+Vector2(d.node.size.x,round((d.node.size.y-d.grip.size.y)*.5))
		"Right": d.grip.position = pos+Vector2(-d.grip.size.x,round((d.node.size.y-d.grip.size.y)*.5))
		"Top": d.grip.position = pos+Vector2(394,d.node.size.y)
		"Bottom": d.grip.position = pos+Vector2(394,-d.grip.size.y)

func toggle_view():
	hidden_view = not hidden_view
	for key in drawers:
		if hidden_view: restore_open[key] = drawers[key].open
		drawers[key].grip.visible = not hidden_view
		slide(key,false if hidden_view else restore_open[key])
	queue_redraw()

func over_panel(pos: Vector2) -> bool:
	for d in drawers.values():
		if d.node.get_global_rect().has_point(pos): return true
		if d.grip.visible and d.grip.get_global_rect().has_point(pos): return true
	return false

func _draw():
	if station and not hidden_view: draw_ports()

func draw_ports():
	var b = station
	for s in b.marks:
		var p: Vector2 = b.marks[s].face
		var a: Vector2 = b.marks[s].label
		var used: bool = b.nodes.has(s)
		var active_port: bool = s in b.preview.get("targets",[])
		var c: Color = Color("9ca5a8") if used else b.BLUE
		if active_port: c = b.RED if b.preview.has("why") else b.GREEN
		draw_line(p,a,Color("0b161ac0"),4.,true)
		draw_line(p,a,c,1.5,true)
		if not used: draw_joint(s,c)
		draw_circle(p,5,Color("0e1519"))
		draw_circle(p,3,c)
		var w := 57. if s=="bed" else 45.
		draw_style_box(PLATE,Rect2(a-Vector2(w,19),Vector2(2*w,38)))
		var middle := a+Vector2(-w+18,0)
		draw_circle(middle,6.,c,used,2.0 if not used else -1.,true)
		if active_port and not used: draw_circle(middle,2.8,c)
		draw_string(font,Vector2(a.x-w+32,a.y+6),preload("res://content/words.gd").display(Fit.PORTS[s].name),HORIZONTAL_ALIGNMENT_LEFT,-1,16,c)
	if b.preview.has("at"):
		var hit: Vector2 = b.cam.unproject_position(b.rig.to_global(b.preview.at))
		draw_arc(hit,26,0,TAU,48,b.RED,2.,true)
		for d in [-1,1]: draw_line(hit-Vector2(8,8*d),hit+Vector2(8,8*d),b.RED,3.,true)

func draw_joint(s: String, color: Color):
	var center: Vector3 = station.socket_position(s)
	var points := PackedVector2Array()
	var radius := .7 if s=="bed" else .34
	for i in 49:
		var angle := TAU*i/48.
		var v := Vector3(cos(angle),0,sin(angle))*radius
		if s in Fit.WEAPON_SLOTS: v=Vector3(v.x,v.z,0)
		var p: Vector3 = center+station.rig.global_basis*v
		if station.cam.is_position_behind(p): return
		points.append(station.cam.unproject_position(p))
	draw_polyline(points,Color(color,.75),2.,true)
