extends "res://showcase/bay/bay.gd"
## The physical fit remains a draft until the work order is signed.
const FACE=preload("instrument_panel.gd")
const Order=preload("order.gd")
const Session=preload("res://showcase/career/session.gd")
const RETURN_TAG="bench_r2_return"
var order
var hovered:=""
var labels_held:=false
var transitioning:=false

func _ready():
	if not depot_preview:
		order=Order.new(get_window())
		fit.reinforced=order.ledger.fleet[order.machine].slots.armor=="reinforced"
		if hud.get_script()!=FACE:hud.set_script(FACE)
	super._ready()
	if depot_preview:return
	get_window().title="THE THING    /    北河 · 第六整备间"
	if get_window().has_meta(RETURN_TAG):
		var previous=get_window().get_meta(RETURN_TAG)
		get_window().remove_meta(RETURN_TAG)
		hud.company_drafts=previous.get("company_drafts",{})
		fit.state=previous.state
		fit.past=previous.past
		fit.future=previous.future
		paired=previous.paired
		selected=previous.selected
		refresh()
		hud.filter_by(previous.filter)
		hud.search.text=previous.search
		hud.apply_filter()
		hud.socket_lock=previous.socket_lock
		if previous.detail!="":hud.inspect(previous.detail)
		hud.slide("Left",previous.left,false)
		hud.slide("Right",previous.right,false)
		yaw=previous.yaw
		elevation=previous.elevation
		reframe(previous.pivot,previous.distance,false)
		hud.sync()
	else:
		fit.state=order.actual()
		fit.reinforced=order.ledger.fleet[order.machine].slots.armor=="reinforced"
		refresh()
		home(false)
		var win=get_window()
		if win.has_meta("fit_candidate"):
			var item=win.get_meta("fit_candidate")
			var slot=win.get_meta("fit_slot","")
			win.remove_meta("fit_candidate")
			if win.has_meta("fit_slot"):win.remove_meta("fit_slot")
			hud.open_stock(slot if slot in Fit.PORTS else "")
			if slot=="armor":hud.select_plate(item)
			elif item in hud.cards and order.ledger.fleet[order.machine].slots.get(slot,"")!=item:hud.inspect(item)
			else:say("已装此件" if order.ledger.ready(order.machine) else "请核对实装缺件")

func origin()->String:
	return get_window().get_meta("workshop_origin","menu")

func strategic()->bool:
	return not order.ledger.campaign_state.is_empty() and not get_window().has_meta("campaign_engagement")

func field_return()->bool:
	return origin()=="field" and get_window().has_meta("campaign_engagement")

func can_shop()->bool:
	return origin() not in ["menu","field"] and holding=="" and pending.is_empty() and fit.state==order.actual()

func leave_bench(to_map:=false,to_shop:=false):
	if transitioning:return
	var win=get_window()
	var path=origin()
	if win.has_meta("return_to_depot"):win.remove_meta("return_to_depot")
	if win.has_meta(RETURN_TAG):win.remove_meta(RETURN_TAG)
	transitioning=true
	if to_map or path=="field":
		var return_map=to_map or field_return()
		for k in ["campaign_engagement","field_draft","depot_candidate"]:
			if win.has_meta(k):win.remove_meta(k)
		if return_map:get_tree().change_scene_to_file(Session.THEATER)
		else:Session.show_base(get_tree(),"hangar")
	elif path=="menu":
		get_tree().change_scene_to_file(Session.MENU)
	else:
		Session.show_base(get_tree(),"shop" if to_shop or path=="shop" else "hangar")

func active_fit():
	return hud.proposal.get("after",fit.state) if hud.details!="" else fit.state

func store_config():
	var tag="bench_draft_%d"%order.machine
	get_window().set_meta(tag,active_fit().duplicate(true))
	cue("select")
	say("本次演习已暂存    /    "+order.ledger.fleet[order.machine].name)

func read_config():
	var tag="bench_draft_%d"%order.machine
	if not get_window().has_meta(tag):
		say("本机暂无暂存方案")
		return
	cancel()
	var snap_state=get_window().get_meta(tag)
	if fit.state!=snap_state:fit.record(snap_state)
	selected=""
	refresh()
	home()
	say("已恢复暂存方案    /    "+order.ledger.fleet[order.machine].name)

func launch_trial():
	if transitioning:return
	if holding!="" or not pending.is_empty():cancel()
	var candidate=active_fit().duplicate(true)
	if not candidate.has(Fit.RIGHT) and not candidate.has(Fit.LEFT):
		say("请先选择武器")
		return
	transitioning=true
	var win=get_window()
	win.set_meta(RETURN_TAG,{"state":fit.state.duplicate(true),"past":fit.past.duplicate(true),"future":fit.future.duplicate(true),"company_drafts":hud.company_drafts,
		"paired":paired,"selected":selected,"detail":hud.details,"filter":hud.category,"search":hud.search.text,
		"left":hud.drawers.Left.open,"right":hud.drawers.Right.open,"socket_lock":hud.socket_lock,
		"yaw":yaw,"elevation":elevation,"pivot":pivot,"distance":distance})
	win.set_meta("bay_state",candidate)
	win.set_meta("front_pack",Fit.Catalog.resolve(candidate,fit.reinforced).reinforced)
	get_tree().change_scene_to_file("res://showcase/mill/mill.tscn")

func deploy():
	if transitioning:return
	if strategic():
		leave_bench(true)
		return
	if not order.ledger.ready(order.machine) and not get_window().has_meta("field_draft"):
		say("当前实装缺件，请先补齐")
		return
	var win=get_window()
	for key in ["return_to_depot","depot_candidate"]:
		if win.has_meta(key):win.remove_meta(key)
	win.set_meta("bay_state",order.actual())
	win.set_meta("front_pack",order.ledger.fleet[order.machine].slots.armor!="original")
	transitioning=true
	get_tree().change_scene_to_file(win.get_meta("bench_deploy_scene","res://showcase/battle/battle.tscn"))

func update_marks():
	super.update_marks()
	if depot_preview or not is_node_ready():return
	if holding=="":
		for k in marks.keys():
			if nodes.has(k):marks.erase(k)
	hud.queue_redraw()

func update_paint():
	super.update_paint()
	if hovered in nodes and hovered!=selected and holding=="" and pending.is_empty():
		nodes[hovered].get_meta("paint").set_shader_parameter("highlight",.78)

func choose(s:String):
	super.choose(s)
	if depot_preview:return
	hovered=""
	update_paint()
	if s!="":
		cue("select")
		focus()
	elif not hud.hidden_view: home()

func dock(s:String):
	hud.expose_shells()
	super.dock(s)
	if preview.has("after"):hud.cover_shells(preview.targets)

func point(pos:Vector2,force_update:=false):
	if holding!="" and nearest(pos,57.)=="" and not hud.over_panel(pos):
		var key=parts.pick(nodes,cam,pos)
		if marks.has(key):
			pointer=pos
			if snap!=key or force_update:dock(key)
			return
	super.point(pos,force_update)

func confirm():
	if holding=="" or snap=="" or not preview.has("after"):return
	var k=holding
	var slot=snap
	var rotation=angle
	hud.socket_lock=slot
	hud.inspect(k)
	if rotation!=0:
		hud.trial_pitch=rotation
		hud.try_part()
		hud.sync()

func work_click(pos:Vector2):
	if not hud.details.is_empty():
		cancel()
		return
	if hud.company_mode:
		super.work_click(pos)
		return
	if holding=="" and pending.is_empty():
		for s in hud.badges:
			if hud.badges[s].has_point(pos):
				choose(s)
				return
		var slot=nearest(pos,25.)
		if slot!="" and not nodes.has(slot):
			hud.open_stock(slot)
			return
	super.work_click(pos)

func has_local_back()->bool:
	if finishes and finishes.visible and finishes.sheet.visible:return true
	return inspect_ui.mode!=0 or hud.search.has_focus() or hud.hidden_view or hud.order_panel.visible or hud.details!="" or holding!="" or not pending.is_empty() or (hud.company_menu.visible if hud.company_mode else hud.drawers.Left.open) or selected!=""

func _input(e):
	if testing or depot_preview or not is_node_ready() or transitioning:return
	if hud.company_mode and hud.company_menu.intercept(e):return
	if finishes and not hud.search.has_focus() and finishes.intercept(e):return
	if hud.order_panel.visible:
		if e is InputEventKey:
			get_viewport().set_input_as_handled()
			if e.pressed and not e.echo:
				if e.keycode==KEY_ESCAPE:hud.close_order()
				if e.keycode in [KEY_ENTER,KEY_KP_ENTER]:hud.sign_order()
		return
	if e is InputEventKey and not hud.search.has_focus() and not e.echo:
		if e.keycode==KEY_ALT:
			labels_held=e.pressed
			hud.queue_redraw()
		if e.pressed and not e.ctrl_pressed and not e.alt_pressed:
			if e.keycode==KEY_F5:
				get_viewport().set_input_as_handled()
				launch_trial()
				return
			if e.keycode==KEY_F6:
				get_viewport().set_input_as_handled()
				if inspect_ui.mode:inspect_ui.select_mode(0)
				hud.request_deploy()
				return
			if e.keycode==KEY_F4:
				get_viewport().set_input_as_handled()
				leave_bench()
				return
			if e.keycode==KEY_V:return
			if e.keycode==KEY_ESCAPE:
				if not has_local_back():return
				if not inspect_ui.mode and not hud.hidden_view:
					get_viewport().set_input_as_handled()
					if holding!="" or not pending.is_empty() or hud.details!="":cancel()
					elif not hud.company_mode and hud.drawers.Left.open:hud.slide("Left",false)
					else:choose("")
					return
	if e is InputEventMouseMotion:
		var next=""
		if not e.button_mask and not hud.hidden_view and not hud.over_panel(e.position) and holding=="" and pending.is_empty() and hud.details=="":
			next=parts.pick(nodes,cam,e.position)
		if hovered!=next:
			hovered=next
			update_paint()
			hud.queue_redraw()
	super._input(e)

func _unhandled_input(event):
	if hud.order_panel.visible:return
	super._unhandled_input(event)

func _notification(what):
	if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT and labels_held:
		labels_held=false
		hud.queue_redraw()
