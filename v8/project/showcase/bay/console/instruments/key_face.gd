extends Control
## KJ-09 faceplate. Parent Button remains authoritative for input and actions.
const PATH = "res://showcase/bay/console/instruments/library/keys/"
var host: Button
var code := ""
var caption := ""
var legend := ""
var lit := false
var muted := false
var disabled := false
var pressed := false
var pressure := 0.
var stamp := 0.
var shine := 0.
var recipe: Dictionary
var frames: Array[Texture2D] = []
var speakers: Array[AudioStreamPlayer] = []
var cut: Rect2
var role: int
static var print_font: SystemFont
static var key_font: SystemFont
# The key library is finite. Only immutable fragments survive a scene change.
static var _faces: Dictionary = {}

static func _read_face(code_id: String) -> Dictionary:
	if _faces.has(code_id): return _faces[code_id]
	var path := PATH + code_id + "/"
	var textures: Array[Texture2D] = []
	for state in ["up", "lock", "down"]:
		textures.append(load(path + state + ".png"))
	_faces[code_id] = {
		"recipe": JSON.parse_string(FileAccess.get_file_as_string(path + "key.json")),
		"frames": textures, "down": load(path + "down.wav"), "up": load(path + "up.wav")
	}
	return _faces[code_id]

func attach(btn: Button, variant: String, title: String, shortcut: String):
	host = btn
	code = variant.to_lower()
	name = "KJ09"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# A transparent self-modulate hides even the text shadows reapplied by
	# Metal.key(), without tinting this child or touching the button's theme.
	host.self_modulate = Color(1, 1, 1, 0)
	var face := _read_face(code)
	recipe = face.recipe
	role = int(recipe.slot)
	cut = [Rect2(34,33,652,239), Rect2(34,33,652,239), Rect2(16,23,688,259)][role]
	if int(recipe.frame) == 0:
		cut = Rect2(64,43,592,219)
	frames = face.frames
	for state in ["down", "up"]:
		var speaker := AudioStreamPlayer.new()
		speaker.stream = face[state]
		speaker.volume_db = -5.
		speaker.max_polyphony = 3
		add_child(speaker)
		speakers.append(speaker)
	if print_font == null:
		print_font = SystemFont.new()
		print_font.font_weight = 670
		print_font.font_names = PackedStringArray(["Microsoft YaHei","SimHei","Noto Sans CJK SC"])
		key_font = SystemFont.new()
		key_font.font_weight = 650
		key_font.font_names = PackedStringArray(["Bahnschrift","Consolas","Lucida Console"])
		key_font.fallbacks = [print_font]
	host.mouse_entered.connect(wake)
	host.mouse_exited.connect(wake)
	host.focus_entered.connect(wake)
	host.focus_exited.connect(wake)
	host.button_down.connect(push)
	host.button_up.connect(release_key)
	host.visibility_changed.connect(cancel)
	sync(title, shortcut, false, true)

func sync(title: String, shortcut: String, engaged: bool, sound_enabled: bool):
	if not sound_enabled and not muted:
		for p in speakers: p.stop()
	muted = not sound_enabled
	if caption == title and legend == shortcut and lit == engaged and disabled == host.disabled: return
	caption = title
	legend = shortcut
	lit = engaged
	disabled = host.disabled
	if disabled: cancel()
	wake()

func wake():
	set_process(true)
	queue_redraw()

func cancel():
	pressed = false
	stamp = 0.
	pressure = .55 if lit and role == 1 else 0.
	wake()

func push():
	if pressed or host.disabled: return
	pressed = true
	stamp = [.072,.085,.114][role]
	if not muted: speakers[0].play()
	wake()

func release_key():
	if not pressed: return
	pressed = false
	if not muted and not host.disabled and is_inside_tree(): speakers[1].play()
	wake()

func _notification(what):
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and pressed: cancel()

func _process(dt):
	if not host: return
	var target := 1. if pressed or stamp > 0. else .55 if lit and role == 1 else 0.
	stamp = maxf(0., stamp-dt)
	var focus := 1. if (host.is_hovered() or host.has_focus()) and not host.disabled else 0.
	var travel: float = [.038,.052,.078][role] if target > pressure else [.073,.097,.132][role]
	pressure = move_toward(pressure, target, dt/travel)
	shine = move_toward(shine, focus, dt*11.)
	queue_redraw()
	if pressure == target and shine == focus and stamp == 0. and (pressed or target != 1.):
		set_process(false)

func _ink(s: String, center: Vector2, width: float, font: Font, px: int, color: Color):
	if s.is_empty() or width < 4: return
	var w := font.get_string_size(preload("res://content/words.gd").display(s),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	while w > width and px > 9:
		px -= 1
		w = font.get_string_size(preload("res://content/words.gd").display(s),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var start := Vector2(center.x-minf(w,width)*.5,center.y+(font.get_ascent(px)-font.get_descent(px))*.5).round()
	draw_set_transform(start,0.,Vector2(minf(1.,width/maxf(w,1.)),1.))
	if color.r > .4:
		draw_string(font,Vector2.DOWN,preload("res://content/words.gd").display(s),HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color(0,0,0,.60))
	draw_string(font,Vector2.ZERO,preload("res://content/words.gd").display(s),HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)
	draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)

func _draw():
	if not host or frames.size() != 3 or size.x < 8. or size.y < 8.: return
	var i := 2 if pressure > .80 else 1 if pressure > .28 else 0
	var step: float = [0.,.55,1.][i]
	var image := frames[i]
	var sy := size.y/cut.size.y
	var y := (144.-float(recipe.center)*2.+2.*float(recipe.stroke)*step-cut.position.y)*sy
	# Horizontal strips keep screws, lamp, lever guards and key wells round
	# on both short panel keys and the wide part confirmation bar.
	var left := 222. if role == 1 else 208.
	var socket := 360.+float(recipe.key)*2.
	var right := socket+45.
	var legend_px := int(clampf(size.y*.285,10.,14.))
	var min_socket := 0. if legend.is_empty() else key_font.get_string_size(preload("res://content/words.gd").display(legend),HORIZONTAL_ALIGNMENT_LEFT,-1,10).x+4.
	var target_px := int(clampf(size.y*(.34 if role == 2 else .385),14.,19.))
	var want := print_font.get_string_size(preload("res://content/words.gd").display(caption),HORIZONTAL_ALIGNMENT_LEFT,-1,target_px).x+3.
	var width := left-cut.position.x + cut.end.x-right
	if role != 1 and want+min_socket+width*sy*.8 > size.x:
		width -= left-141.
		left = 141.
	var sx := clampf((size.x-want-min_socket)/width,sy*.74,sy)
	if not legend.is_empty(): sx = minf(sx,clampf((size.x-want)/(width+90.),sy*.74,sy))
	var a := roundf((left-cut.position.x)*sx)
	var slot := 0. if legend.is_empty() else maxf(min_socket,roundf(90.*sx))
	var end := size.x-roundf((cut.end.x-right)*sx)
	var b := end-slot
	if b <= a: return
	var shade := .53 if host.disabled else 1.+.23*shine
	var tint := Color(shade,shade,shade)
	var sections := [[cut.position.x,left,0.,a],[222.,468.,a,b],[right,cut.end.x,end,size.x]]
	if slot>0: sections.append([socket-45.,right,b,end])
	for segment in sections:
		var src := Rect2(segment[0],cut.position.y,segment[1]-segment[0],cut.size.y)
		var dst := Rect2(segment[2],0.,segment[3]-segment[2],size.y)
		draw_texture_rect_region(image,dst,src,tint)
	var pale := int(recipe.material) != 3
	var pigment := Color("f6edd7") if pale else Color("292215")
	if host.disabled: pigment = Color("a19d8e") if pale else Color("504627")
	_ink(caption,Vector2((a+b)*.5,y),b-a-1.,print_font,target_px,pigment)
	if not legend.is_empty():
		_ink(legend,Vector2(b+slot*.5,y),slot-3.,key_font,legend_px,Color("f6edd7") if not host.disabled else Color("979386"))
	if lit and role == 1 and not host.disabled:
		var led := Vector2((360.+float(recipe.lamp)*2.-cut.position.x)*a/(left-cut.position.x), y-2.*sy)
		var r := maxf(3.1,minf(sx,sy)*20.)
		for j in range(6,0,-1):
			draw_circle(led,r+j*r*.34,Color(1.,.52,.06,.067),true,-1,true)
		draw_circle(led,r,Color("ff932c"),true,-1,true)
		draw_circle(led,r*.73,Color("ffe587"),true,-1,true)
		draw_circle(led-Vector2(r*.21,r*.24),r*.41,Color("fffee6"),true,-1,true)
