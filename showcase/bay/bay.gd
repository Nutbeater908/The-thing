extends Node3D

const Fit = preload("res://showcase/bay/fit.gd")
const Parts = preload("res://showcase/bay/parts.gd")
const CONTACT = preload("res://showcase/bay/contact.gdshader")
const VIEWS = [
	["整机",Vector3.ZERO,0.,0.,0.],
	["机舱",Vector3(.16,1.13,.14),10.6,.72,.22],
	["右腿",Vector3(-.86,-4.35,1.85),6.85,.73,.075],
	["髋座",Vector3(-.18,-.98,1.1),6.45,-.87,-.18],
	["后舱",Vector3(-1.48,1.12,.5),6.7,-.99,.29]]
var view_index := 0
var contact := MeshInstance3D.new()
const GREEN = Color("87f5b3")
const RED = Color("ff745a")
const BLUE = Color("92dce6")
const CENTER = Vector2(720,450)
const WHOLE = Vector3(.08,-1.94,0)
const WHOLE_DISTANCE = 23.6
var fit := Fit.new()
var parts
@onready var cam: Camera3D = $Camera
@onready var hud = $Layer/HUD
@onready var rig: Node3D = $Suspended
@onready var trial: Node3D = $Trial
var nodes := {}
var selected := ""
var holding := ""
var paired := false
var angle := 0
var snap := ""
var preview := {}
var pending := []
var marks := {}
var pointer := CENTER
var rack_drag := false
var pin := false
var pivot := Vector3.ZERO
var yaw := .72
var elevation := .19
var distance := 15.
var sound := true
var clips := {}
var note := ""
var note_time := 0.
var testing := false
var instant := false
var flying: Tween
var loose: Node3D
var inspect_from := Vector2.ZERO

func _ready():
	instant = testing
	parts = Parts.new()
	hud.setup(self)
	var plane := QuadMesh.new()
	plane.size = Vector2(2,2)
	contact.mesh = plane
	contact.extra_cull_margin = 128
	contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var occlusion := ShaderMaterial.new()
	occlusion.shader = CONTACT
	occlusion.render_priority = -100
	contact.material_override = occlusion
	cam.add_child(contact)
	set_quality(2)
	if not testing:
		fit.state = fit.plan("frame","bed",false,0).after
		fit.state = fit.plan("foundry","R",true,0).after
	for key in ["select","servo","land"]:
		clips[key] = load("res://showcase/bay/art/"+key+".wav")
	var room: AudioStreamOggVorbis = load("res://showcase/bay/art/idle.ogg")
	room.loop = true
	$RoomTone.stream = room
	$RoomTone.volume_db = -27
	if not testing: $RoomTone.play()
	refresh()
	home(false)

func set_quality(mode: int):
	parts.quality = mode
	contact.visible = mode!=0
	for s in nodes:
		parts.shade(nodes[s].get_meta("paint"),fit.state[s].part,mode)
	update_paint()
	get_window().title = "The Thing   /   %s    |    F1 原版    F2 光影    F3 光影与材质    ·    V 换机位    Tab 收放面板" % ["A 原版","B 光影","C 光影与材质"][mode]

func study_view(index: int):
	view_index = wrapi(index,0,VIEWS.size())
	if view_index==0:
		home(false)
		return
	var preset: Array = VIEWS[view_index]
	yaw = preset[3]
	elevation = preset[4]
	reframe(preset[1],preset[2],false)

func cue(key: String, gain := -11., rate := 1.0):
	if testing or not sound: return
	$Latch.stream = clips[key]
	$Latch.volume_db = gain
	$Latch.pitch_scale = rate
	$Latch.play()

func say(message: String):
	note = message
	note_time = 2.3
	hud.sync()

func _process(delta):
	if note_time > 0:
		note_time -= delta
		if note_time <= 0:
			note = ""
			hud.sync()

func refresh(animate := []):
	for child in rig.get_children(): child.free()
	nodes.clear()
	for s in ["cab","bed","L","R"]:
		if not fit.state.has(s): continue
		var item = fit.state[s]
		var instance: Node3D = parts.make(item.part,s,item.pitch)
		nodes[s] = instance
		if s == "cab":
			rig.add_child(instance)
		else:
			var socket: Marker3D = nodes[item.parent].get_node("Socket_"+s)
			socket.add_child(instance)
			instance.transform = Fit.FLIP * Fit.PLUG.affine_inverse()
			if s in animate and not instant:
				# Move just the shells so the connection frames are exact from frame one.
				for child in instance.get_children():
					if child is MeshInstance3D:
						var end: Vector3 = child.position
						child.position.y -= .21
						child.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_property(child,"position",end,.19)
	if not nodes.has(selected): selected = ""
	update_paint()
	update_marks()
	hud.sync()

func update_paint():
	for s in nodes:
		var mat: ShaderMaterial = nodes[s].get_meta("paint")
		mat.set_shader_parameter("highlight",1. if s == selected and pending.is_empty() else 0.)
		mat.set_shader_parameter("verdict",-1. if s in pending else 0.)

func home(smooth := true):
	view_index = 0
	var full := Fit.leg(holding) or nodes.has("L") or nodes.has("R")
	yaw = .72
	elevation = .178 if full else .205
	reframe(WHOLE if full else Vector3(.08,.76,0),WHOLE_DISTANCE if full else 13.9,smooth)

func reframe(where: Vector3, radius: float, smooth := true):
	if flying: flying.kill()
	if not smooth or instant:
		pivot = where
		distance = radius
		place_camera()
		return
	flying = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	var old := pivot
	var initial := distance
	flying.tween_method(func(factor: float):
		pivot = old.lerp(where,factor)
		distance = lerpf(initial,radius,factor)
		place_camera(),0.,1.,.35)

func place_camera():
	cam.position = pivot + distance*Vector3(sin(yaw)*cos(elevation),sin(elevation),cos(yaw)*cos(elevation))
	cam.look_at(pivot)
	$Shop.camera_height(cam.position.y)
	update_marks()
	if loose: move_loose()

func orbit(motion: Vector2):
	if flying: flying.kill()
	yaw -= motion.x*.007
	elevation = clampf(elevation+motion.y*.006,-1.47,1.47)
	place_camera()

func pan(motion: Vector2):
	if flying: flying.kill()
	var step := distance*2.*tan(deg_to_rad(cam.fov*.5))/900.
	pivot += (cam.global_basis.y*motion.y-cam.global_basis.x*motion.x)*step
	pivot = pivot.clamp(Vector3(-9,-9,-9),Vector3(9,7,9))
	place_camera()

func zoom(amount: float):
	if flying: flying.kill()
	distance = clampf(distance*pow(.865,amount),2.8,29.)
	place_camera()

func focus():
	if selected in nodes:
		var bounds: AABB = parts.bounds(nodes[selected])
		reframe(bounds.get_center(),clampf(bounds.size.length()*1.68,6.8,18.))
	elif snap != "":
		reframe(socket_position(snap),10.5)
	else:
		home()

func socket_position(s: String) -> Vector3:
	return nodes[Fit.PORTS[s].parent].get_node("Socket_"+s).global_position

func update_marks():
	marks.clear()
	var offset := Vector2(1,0)
	if nodes.has("bed"):
		var ab := cam.unproject_position(socket_position("R"))-cam.unproject_position(socket_position("L"))
		if ab.length() > 5: offset = ab.normalized()
		if absf(offset.x)<.54: offset = Vector2(1 if offset.x>=0 else -1,offset.y*.51).normalized()
	for s in Fit.PORTS:
		var parent: String = Fit.PORTS[s].parent
		if not nodes.has(parent): continue
		if holding != "" and not fit.matches(holding,s): continue
		if holding == "" and selected == "" and nodes.has(s): continue
		if holding == "" and selected != "" and s != selected and parent != selected: continue
		if not pending.is_empty(): continue
		var p := socket_position(s)
		if cam.is_position_behind(p): continue
		var px := cam.unproject_position(p)
		var lead := Vector2(0,81) if s == "bed" else offset*Fit.side(s)*146.0+Vector2(0,29)
		if s == "bed" and nodes.has("bed"): lead = Vector2(0,-55)
		var label := px+lead
		if label.y>805: label.y = px.y-64
		if label.x<247: label.x = px.x+78
		marks[s] = {"face":px,"label":label}
	hud.queue_redraw()

func nearest(pos: Vector2, radius: float) -> String:
	var best := ""
	for s in marks:
		var rect := Rect2(marks[s].label-Vector2(45,18),Vector2(90,36))
		if s=="bed": rect = rect.grow_individual(12,0,12,0)
		if rect.has_point(pos): return s
		var d := minf(pos.distance_to(marks[s].face),pos.distance_to(marks[s].label))
		if d < radius:
			best = s
			radius = d
	return best

func begin(kind: String, drag := false):
	cancel()
	selected = ""
	holding = kind
	angle = 0
	rack_drag = drag
	update_paint()
	if Fit.leg(kind) and not nodes.has("bed"):
		cancel()
		say("先把底架装到机舱下方")
		return
	if Fit.leg(kind) and (distance<19. or pivot.y>-.7):
		reframe(WHOLE,WHOLE_DISTANCE)
	elif kind=="frame" and distance<10.:
		reframe(Vector3(0,.6,0),13.9)
	cue("select")
	update_marks()
	if not drag: point(pointer)
	hud.sync()

func clear_trial():
	loose = null
	for item in trial.get_children(): item.free()
	preview.clear()

func cancel():
	clear_trial()
	holding = ""
	rack_drag = false
	pin = false
	snap = ""
	pending.clear()
	note = ""
	note_time = 0
	update_paint()
	update_marks()
	hud.sync()

func move_loose():
	var depth := maxf(distance*.88,6.5)
	var placement := cam.project_position(pointer,depth)
	loose.global_position = placement
	loose.visible = not hud.over_panel(pointer) and not hud.hidden_view

func point(pos: Vector2, force_update := false):
	pointer = pos
	if holding == "": return
	var s := nearest(pos,57.)
	if not force_update and snap != "" and s == "" and marks.has(snap):
		var mark = marks[snap]
		if minf(pos.distance_to(mark.face),pos.distance_to(mark.label))<73.: s=snap
	if not force_update and s == snap and trial.get_child_count()>0:
		if loose: move_loose()
		return
	dock(s)

func dock(s: String):
	clear_trial()
	snap = s
	if s == "":
		loose = parts.make(holding,"R" if Fit.leg(holding) else "bed",angle,true)
		loose.get_meta("paint").set_shader_parameter("ink",BLUE)
		trial.add_child(loose)
		move_loose()
	else:
		preview = fit.plan(holding,s,paired,angle)
		for key in preview.get("targets",[]):
			var item: Node3D = parts.make(holding,key,angle,true)
			trial.add_child(item)
			item.global_transform = nodes[Fit.PORTS[key].parent].global_transform * Fit.mount(key)
			item.get_meta("paint").set_shader_parameter("ink",GREEN if preview.has("after") else RED)
		cue("servo",-17.,1.17)
	hud.sync()

func confirm():
	if holding == "" or snap == "": return
	var result := fit.plan(holding,snap,paired,angle)
	if not result.has("after"):
		cue("select",-12.,.64)
		return
	selected = snap
	var keys: Array = result.targets
	fit.record(result.after)
	cancel()
	refresh(keys)
	cue("land",-7.,1.04)
	say("两侧已锁紧" if keys.size()>1 else fit.title(selected)+"已锁紧")

func toggle_pair():
	paired = not paired
	if Fit.leg(holding) and (snap != "" or loose): dock(snap)
	hud.sync()

func rotate_leg():
	if not Fit.leg(holding): return
	angle = Fit.ANGLES[(Fit.ANGLES.find(angle)+1)%Fit.ANGLES.size()]
	dock(snap)

func choose(s: String):
	cancel()
	selected = s
	update_paint()
	update_marks()
	hud.sync()

func detach():
	if not pending.is_empty():
		var count := pending.size()
		if not instant:
			var release: Node3D = nodes[selected]
			release.reparent(self,true)
			var drop := release.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			drop.tween_property(release,"position:y",release.position.y-.49,.18)
			drop.tween_callback(release.queue_free)
		fit.remove(selected)
		selected = ""
		cancel()
		refresh()
		cue("servo",-8.,.76)
		say("已卸下 %d 件  ·  Ctrl + Z 可恢复" % count)
		return
	if holding != "" or not selected in nodes: return
	pending = fit.branch(selected)
	if pending.is_empty():
		say("机舱由吊架固定")
		return
	if pending.size()==1:
		detach()
		return
	update_marks()
	update_paint()
	hud.sync()

func history(back: bool):
	cancel()
	if fit.step(back):
		selected = ""
		refresh()
		if (nodes.has("L") or nodes.has("R")) and distance<19: home()
		say("已撤销" if back else "已重做")

func store_config():
	cancel()
	if fit.save(testing):
		cue("select")
		say("已保存至试验机 01  ·  %d 件" % nodes.size())
	else: say("写入失败  ·  请检查测试配置目录")

func read_config():
	cancel()
	if fit.restore(testing):
		selected = ""
		refresh()
		home()
		say("已载入试验机 01  ·  %d 件" % nodes.size())
	else: say("暂无有效配置  ·  保留当前机体")

func action(key: String):
	match key:
		"mirror": toggle_pair()
		"undo": history(true)
		"redo": history(false)
		"save": store_config()
		"load": read_config()
		"home": home()
		"remove": detach()
		"focus": focus()
		"cancel": cancel()
		"rotate": rotate_leg()
		"sound":
			sound = not sound
			$RoomTone.stream_paused = not sound
			$Latch.stop()
			hud.sync()

func work_click(pos: Vector2):
	if not pending.is_empty():
		if parts.pick(nodes,cam,pos) in pending: detach()
		else: cancel()
		return
	if holding != "":
		if snap=="": point(pos)
		confirm()
		return
	var s := nearest(pos,25.)
	if s != "":
		if nodes.has(s): choose(s)
		else:
			begin("frame" if s=="bed" else "foundry")
			if snap!=s: dock(s)
			inspect_from = pos
			pin = true
	else:
		choose(parts.pick(nodes,cam,pos))

func key_action(key: int, ctrl: bool, shift: bool):
	if ctrl:
		match key:
			KEY_Z: history(not shift)
			KEY_Y: history(false)
			KEY_S: store_config()
			KEY_O: read_config()
		return
	match key:
		KEY_ESCAPE:
			if holding != "" or not pending.is_empty(): cancel()
			else: choose("")
		KEY_HOME: home()
		KEY_F: focus()
		KEY_M: toggle_pair()
		KEY_R: rotate_leg()
		KEY_DELETE: detach()
		KEY_1: begin("frame")
		KEY_2: begin("foundry")
		KEY_3: begin("reverse")
		KEY_ENTER, KEY_KP_ENTER:
			if not pending.is_empty(): detach()
			else: confirm()

func _input(event):
	if testing or not is_node_ready(): return
	if hud.search.has_focus():
		if event is InputEventKey:
			if event.pressed and event.keycode==KEY_ESCAPE:
				hud.search.release_focus()
				get_viewport().set_input_as_handled()
			return
		if event is InputEventMouseButton and event.pressed and not hud.search.get_global_rect().has_point(event.position):
			hud.search.release_focus()
	if event is InputEventKey and event.pressed and not event.echo and not event.ctrl_pressed and not event.alt_pressed:
		var switches := [KEY_F1,KEY_F2,KEY_F3]
		if event.keycode in switches or event.keycode == KEY_V:
			if event.keycode == KEY_V: study_view(view_index+(-1 if event.shift_pressed else 1))
			else: set_quality(switches.find(event.keycode))
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_TAB:
		hud.toggle_view()
		get_viewport().set_input_as_handled()
		return
	if hud.hidden_view and event is InputEventKey:
		if event.pressed and event.keycode==KEY_ESCAPE: hud.toggle_view()
		elif event.pressed and event.keycode in [KEY_HOME,KEY_F]: key_action(event.keycode,false,false)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		key_action(event.keycode,event.ctrl_pressed,event.shift_pressed)
	elif event is InputEventMouseMotion:
		pointer = event.position
		if event.button_mask & (MOUSE_BUTTON_MASK_RIGHT|MOUSE_BUTTON_MASK_MIDDLE):
			pin = snap != ""
			inspect_from = pointer
			if event.button_mask & MOUSE_BUTTON_MASK_RIGHT: orbit(event.relative)
			else: pan(event.relative)
		elif holding != "" and not hud.hidden_view:
			if hud.over_panel(pointer):
				if loose: loose.hide()
				return
			if pin and pointer.distance_to(inspect_from)<22.: return
			pin = false
			point(pointer)
	elif event is InputEventMouseButton:
		pointer = event.position
		if not event.pressed and event.button_index == MOUSE_BUTTON_LEFT and rack_drag:
			rack_drag = false
			if not hud.over_panel(pointer) and not hud.hidden_view:
				if snap=="" or not pin: point(pointer)
				confirm()

func _unhandled_input(event):
	if testing: return
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				if not hud.hidden_view and not hud.over_panel(event.position): work_click(event.position)
			MOUSE_BUTTON_WHEEL_UP: zoom(event.factor)
			MOUSE_BUTTON_WHEEL_DOWN: zoom(-event.factor)
