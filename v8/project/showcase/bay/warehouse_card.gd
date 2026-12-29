extends PanelContainer
## The original workstation cards retain their scene hierarchy and nested frame.
signal button_down
signal details_requested
const Fit = preload("res://showcase/bay/fit.gd")
const SLOT = preload("res://resources/ui/workstation/nested.tres")
var kind: String
var grid_mode: bool
var picked := false
var over := false

func setup(id: String, image: Texture2D, grid: bool, number: int):
	kind = id
	grid_mode = grid
	mouse_filter = MOUSE_FILTER_STOP
	var part=Fit.Catalog.find(id)
	var gun=Fit.Catalog.gun(id)
	%Preview.texture = part.icon if part.icon else image
	%PreviewPlaceholder.hide()
	%Title.text = Fit.label(id)
	%Title.add_theme_font_size_override("font_size", 14 if grid else 16)
	%Details.focus_mode = FOCUS_NONE
	%Details.pressed.connect(func(): details_requested.emit())
	%Details.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	%Details.tooltip_text = "查看"+Fit.label(id)
	%Details.custom_minimum_size = Vector2(26,28) if grid else Vector2(64,30)
	%Details.theme_type_variation = &"IconButton" if grid else &""
	%Cost.hide()
	$Body/PreviewFrame.custom_minimum_size = Vector2(0,118) if grid else Vector2(98,108)
	if grid:
		%Title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		$Body.move_child($Body/Header,1)
		$Body.add_theme_constant_override("separation",2)
	else:
		%Attributes.text = "结构件  /  底架座"
		if Fit.leg(id):%Attributes.text="运动件  /  "+["无","左髋位","右髋位","左右髋位"][part.sides]
		if gun:%Attributes.text="R04  /  %d 工业点"%gun.cost
		%Description.hide()
		%Attributes.add_theme_font_size_override("font_size",14)
		%Attributes.add_theme_color_override("font_color",Color("b6a689"))
	tooltip_text = "%s   ·   %d\n点击拿取，也可以拖到接口" % [Fit.label(id),number]
	if not part.description.is_empty():tooltip_text+="\n"+part.description
	var key := Label.new()
	key.text = str(number)
	key.position = Vector2(4,1)
	key.add_theme_font_size_override("font_size",13)
	key.add_theme_color_override("font_color", Color("b6a689"))
	key.mouse_filter = MOUSE_FILTER_IGNORE
	$Body/PreviewFrame.add_child(key)
	mouse_entered.connect(func(): over=true; restyle())
	mouse_exited.connect(func(): over=false; restyle())
	restyle()

func restyle():
	self_modulate = Color(1.45,1.15,.8) if picked else Color.WHITE
	queue_redraw()
	%Title.add_theme_color_override("font_color",Color("ffd08a") if picked or over else Color("e0dacd"))
	%Preview.self_modulate = Color(1.28,1.22,1.11) if over else Color.WHITE

func _draw():
	if picked:
		for x in [2.,size.x-5.]:
			draw_rect(Rect2(x,16,3,size.y-32),Color("d2923e"))

func _gui_input(event: InputEvent):
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		button_down.emit()
		accept_event()
