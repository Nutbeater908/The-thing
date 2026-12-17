extends Node

const STATIONS = [
	["三维装配台", "bay/bay.tscn", Vector2i(1440,900), "选择零件，对准接口锁紧。右键环绕，Tab 隐藏界面。"],
	["钢厂堆场", "yard/yard.tscn", Vector2i(1280,720), "WASD 行走，Tab 切换驾驶舱，F1–F4 切换光照。"],
	["轧钢区地图", "mill/mill.tscn", Vector2i(1440,810), "WASD 行走，Shift 加速，M 地图，O 俯瞰。"],
	["B8-B 动作预览", "prop.tscn", Vector2i(1280,720), "检查供弹与抛壳循环。拖动旋转，空格暂停。"],
	["二维整备与出击", "res://scenes/assembly/assembly_workstation.tscn", Vector2i(1280,720), "原版装配、试射与灰炉转运站。返回前请先保存配置。"]
]
const GOLD = Color("efb754")
var hint: Label
var opening := false

func _ready():
	var win := get_window()
	win.title = "The Thing   /   技术预览   2026.12"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	win.content_scale_size = Vector2i(1280,720)
	win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	win.msaa_3d = Viewport.MSAA_DISABLED
	if not win.has_node("ShowcaseReturn"):
		var nav := Node.new()
		nav.name = "ShowcaseReturn"
		nav.set_script(preload("res://showcase/return.gd"))
		win.add_child.call_deferred(nav)
	var bg := TextureRect.new()
	bg.texture = preload("res://showcase/yard.jpg")
	bg.position = Vector2(140,0)
	bg.size = Vector2(1280,720)
	add_child(bg)
	var fade := GradientTexture2D.new()
	fade.gradient = Gradient.new()
	fade.gradient.offsets = PackedFloat32Array([0,.28,.52,1])
	fade.gradient.colors = PackedColorArray([Color("0e1419"),Color("0e1419fc"),Color("0e141900"),Color("0e141900")])
	var veil := TextureRect.new()
	veil.texture = fade
	veil.size = Vector2(1280,720)
	add_child(veil)
	label("T  /  01       •       技术预览     2026.12", 64, 74, 16, GOLD)
	label("THE THING", 60, 110, 56, Color.WHITE)
	label("选择试验项目", 64, 196, 18, Color("a4b6bf"))
	hint = label("", 64, 565, 15, Color("cdd8dc"))
	for i in STATIONS.size():
		var btn := Button.new()
		btn.position = Vector2(64,250+i*58)
		btn.size = Vector2(328,49)
		btn.text = "  0%d      %s" % [i+1,STATIONS[i][0]]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.flat = true
		btn.add_theme_font_size_override("font_size",20)
		for key in ["hover","focus","pressed","hover_pressed","normal"]:
			var style := StyleBoxFlat.new()
			style.bg_color = Color("263239") if key=="normal" else Color("77552a")
			style.border_width_left = 3
			style.border_color = Color("55636b") if key=="normal" else GOLD
			btn.add_theme_stylebox_override(key,style)
		btn.mouse_entered.connect(btn.grab_focus)
		btn.focus_entered.connect(func(): hint.text = STATIONS[i][3])
		btn.pressed.connect(launch.bind(i))
		add_child(btn)
		if i==0: btn.grab_focus()
	label("F10   返回目录     /     未保存的修改会丢失",64,648,15,GOLD)

func label(value:String, x:int, y:int, px:int, tint:Color) -> Label:
	var l := Label.new()
	l.position = Vector2(x,y)
	l.text = value
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",tint)
	add_child(l)
	return l

func launch(i:int):
	if opening: return
	opening = true
	hint.text = "载入中…"
	await RenderingServer.frame_post_draw
	var win := get_window()
	var path: String = STATIONS[i][1]
	var scene := load(path if path.begins_with("res://") else "res://showcase/"+path) as PackedScene
	if not scene:
		hint.text = "载入失败，请检查资源导入。"
		opening = false
		return
	win.content_scale_size = STATIONS[i][2]
	if i in [1,2]: win.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	if i==4: win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	win.msaa_3d = Viewport.MSAA_DISABLED if i==4 else Viewport.MSAA_4X
	get_tree().change_scene_to_packed(scene)
