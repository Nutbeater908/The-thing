extends RefCounted
## Shared monochrome symbol for the vertical pair on the bay and stores CRTs.
static func draw(canvas:CanvasItem,box:Rect2,ink:Color):
	var scale:=box.size/Vector2(100,50)
	var xf:=Transform2D(0.,box.position).scaled_local(scale)
	var width:=clampf(scale.x*.8,1.,1.55)
	canvas.draw_rect(xf*Rect2(32,12,18,25),ink,false,width)
	for y in [13,37]:
		var t:=xf.translated_local(Vector2(0,y))
		var outline:=PackedVector2Array([Vector2(4,-4),Vector2(16,-4),Vector2(12,-11),Vector2(21,-11),
			Vector2(35,-5),Vector2(79,-5),Vector2(97,0),Vector2(79,5),Vector2(35,5),
			Vector2(21,11),Vector2(12,11),Vector2(16,4),Vector2(4,4),Vector2(4,-4)])
		canvas.draw_polyline(t*outline,ink,width,true)
		if box.size.x<55.:continue
		canvas.draw_line(t*Vector2(8,0),t*Vector2(64,0),ink*.7,width,true)
		for x in [42,64,77]:
			canvas.draw_line(t*Vector2(x,-5),t*Vector2(x,5),ink,width,true)
