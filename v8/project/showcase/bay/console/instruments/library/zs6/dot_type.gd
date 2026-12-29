extends RefCounted
## Fixed-pitch signal generator. Every cached glyph is a one-bit mask.
const Latin=preload("latin8.gd")
static var rom:=PackedByteArray()
static var loaded:=false
var glyphs:Dictionary={}
func _init():
	if loaded:return
	loaded=true
	var table:=(get_script() as Script).resource_path.get_base_dir().path_join("zs6-dots.bin")
	rom=FileAccess.get_file_as_bytes(table)
	if rom.size()!=33*65536:
		rom.clear()
		push_error("Invalid ZS-6 dot table at "+table+". Export *.bin and *.txt alongside the scene.")
func cell_width(code:int)->int:
	if code<128:return 8
	if code>=65536 or code*33>=rom.size():return 16
	return 8 if rom[code*33]==8 else 16
func texture(code:int)->Texture2D:
	if glyphs.has(code):return glyphs[code]
	var w:=cell_width(code)
	var bits:PackedByteArray
	if code>=128 and rom.is_empty():
		bits=PackedByteArray()
		for row in 16:
			bits.append_array(PackedByteArray([127,254] if row in [1,14] else [64,2] if row in range(2,14) else [0,0]))
	elif code<128:
		bits=Latin.rows(code)
	else:
		if code>=65536 or code*33>=rom.size() or rom[code*33]==0:code=0x25a1
		bits=rom.slice(code*33+1,code*33+1+2*w)
	var pixels:=PackedByteArray()
	pixels.resize(w*16*2)
	for i in 16*w:
		pixels[i*2]=255
		pixels[i*2+1]=255 if bits[i>>3]&(128>>(i%8)) else 0
	var shape:=Image.create_from_data(w,16,false,Image.FORMAT_LA8,pixels)
	var t:=ImageTexture.create_from_image(shape)
	glyphs[code]=t
	return t
func size_for(h:int)->int:
	if h>36:return 48
	if h>16:return 24
	return 16
func measure(text:String,h:int)->float:
	var units:=0
	for c in text:units+=cell_width(c.unicode_at(0))
	return units*size_for(h)/16.0
func write(target:CanvasItem,where:Vector2,text:String,h:int,color:Color):
	var px:=size_for(h)
	var cursor:=where.round()-Vector2(0,roundf(px*.84))
	for c in text:
		var code:=c.unicode_at(0)
		var span:=cell_width(code)*px/16.
		if code!=32:
			target.draw_texture_rect(texture(code),Rect2(cursor,Vector2(span,px)),false,color)
		cursor.x+=span
