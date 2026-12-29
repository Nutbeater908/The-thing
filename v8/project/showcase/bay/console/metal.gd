extends RefCounted
const STEEL=preload("case.gdshader")
const TEXT=Color("eee9d7")
const OFF=Color("b3b5a7")
const GOLD=Color("ffc46d")
const MINT=Color("a1ed9c")
const DARK=Color("111713")
const EDGE=Color("777a69")
static func box(bg:Color,edge:Color=Color.TRANSPARENT,r:=3,width:=1,shadow:=0)->StyleBoxFlat:
	var b=StyleBoxFlat.new()
	b.bg_color=bg
	b.set_corner_radius_all(r)
	b.set_border_width_all(width)
	b.border_color=edge
	b.shadow_size=shadow
	b.shadow_color=Color(0,0,0,.56)
	b.shadow_offset=Vector2(0,shadow*.55)
	return b
static func lamp(panel:Control,p:Vector2,c:Color,on:=true):
	panel.draw_circle(p,7.,Color("888576"),true,-1,true)
	panel.draw_circle(p-Vector2(0,.6),6.,Color("0a0e0c"),true,-1,true)
	if on:
		for i in range(16,5,-2):panel.draw_circle(p,i,Color(c,.044),true,-1,true)
	panel.draw_circle(p,4.2,c if on else Color("33392d"),true,-1,true)
	panel.draw_circle(p-Vector2(1.5,1.6),1.55,Color(1,1,.9,.68 if on else .31),true,-1,true)
static func bolt(panel:Control,p:Vector2,angle:float):
	panel.draw_circle(p+Vector2(0,1),6.,Color("878778"),true,-1,true)
	panel.draw_circle(p,6.,Color("161c18"),true,-1,true)
	panel.draw_circle(p-Vector2(0,.35),4.9,Color("666959"),true,-1,true)
	panel.draw_arc(p,4.55,3.6,5.3,12,Color("a4a087"),.95,true)
	var d:=Vector2.from_angle(angle)*4.4
	panel.draw_line(p-d,p+d,Color("151611"),1.85,true)
static func skin(node:Control,side:bool):
	var under=Control.new()
	under.mouse_filter=Control.MOUSE_FILTER_IGNORE
	node.add_child(under)
	under.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg=ColorRect.new()
	bg.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var mat=ShaderMaterial.new()
	mat.shader=STEEL
	mat.set_shader_parameter("side",float(side))
	bg.material=mat
	node.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var trim=Control.new()
	trim.mouse_filter=Control.MOUSE_FILTER_IGNORE
	node.add_child(trim)
	trim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	under.draw.connect(func():
		under.draw_style_box(box(Color("11130f"),Color("0b100c"),4,2,10),Rect2(Vector2(-2,-2),under.size+Vector2(4,4))))
	trim.draw.connect(func():
		var v=trim.size
		for i in 4:
			var p=Vector2(12 if i%2==0 else v.x-12,12 if i<2 else v.y-12)
			bolt(trim,p,[.8,-.75,-1.02,.41][i])
		if side:
			trim.draw_line(Vector2(16,53),Vector2(v.x-16,53),Color("292f28"),1.)
			trim.draw_line(Vector2(16,54),Vector2(v.x-16,54),Color("7c806c"),1.))
	bg.resized.connect(func():mat.set_shader_parameter("extent",bg.size))
	mat.set_shader_parameter("extent",bg.size)
static func key(b:Button,style:="normal"):
	var hot:=style=="amber"
	var lit:=style=="down"
	var back:=Color("d7aa60") if hot else Color("191f1b") if lit else Color("484e44")
	var face:=Color("201b0d") if hot else GOLD if lit else TEXT
	b.add_theme_stylebox_override("normal",box(back,Color("ffe1a4") if hot else Color("090e0b") if lit else Color("7a7e6d"),3,1,3))
	b.add_theme_stylebox_override("hover",box(back.lightened(.11),Color("efbc72"),3,1,3))
	b.add_theme_stylebox_override("pressed",box(Color("24271e"),Color("ae8b50"),3,1,1))
	b.add_theme_stylebox_override("disabled",box(Color("333932"),Color("51594c"),3))
	b.add_theme_color_override("font_color",face)
	b.add_theme_color_override("font_hover_color",Color("1b1810") if hot else Color("fff2d6"))
	b.add_theme_color_override("font_pressed_color",GOLD)
	b.add_theme_color_override("font_disabled_color",Color("898d7e"))
	b.add_theme_color_override("font_shadow_color",Color(0,0,0,0 if hot else .4))
	b.add_theme_constant_override("shadow_offset_y",1)
	b.add_theme_constant_override("shadow_offset_x",0)
