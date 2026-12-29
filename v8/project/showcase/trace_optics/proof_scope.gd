extends RefCounted
## Baked film, used both on the hit camera glass and on the workshop's
## world-space shot ribbon. The atlas has no timing or damage logic.
const PROJECTED=preload("proof_scope.gdshader")
const FILE="res://showcase/trace_optics/proof_scope.bin"
const APPROACH=0
const TRACER=1
const JET=2
const GLANCE=3
const SCAR=4
const SPALL=5
const GLINT=6
const INDEX=7
const RETICLE=8
const SHELL=9
const MISSILE=10
const BLOOM=11
static var atlas:ImageTexture

static func texture()->ImageTexture:
    if atlas==null:
        var payload:=FileAccess.get_file_as_bytes(FILE).decompress(512*512*4,FileAccess.COMPRESSION_DEFLATE)
        assert(payload.size()==512*512*4)
        atlas=ImageTexture.create_from_image(Image.create_from_data(512,512,false,Image.FORMAT_RGBA8,payload))
    return atlas

static func tile(id:int)->Rect2:
    if id<4:return Rect2(0,id*64,512,64)
    return Rect2((id%4)*128,256+(128 if id>=8 else 0),128,128)

static func print_at(canvas:CanvasItem,id:int,pt:Vector2,span:Vector2,tone:Color,rotation:=0.):
    if tone.a<=.004:return
    canvas.draw_set_transform(pt,rotation)
    canvas.draw_texture_rect_region(texture(),Rect2(-span*.5,span),tile(id),tone)
    canvas.draw_set_transform(Vector2.ZERO,0.)

static func streak(canvas:CanvasItem,id:int,start:Vector2,end:Vector2,span:float,alpha:float):
    var v:=end-start
    if v.length_squared()<.09 or alpha<=.004:return
    print_at(canvas,id,(start+end)*.5,Vector2(v.length(),span),Color(1,1,1,alpha),v.angle())

static func plate(priority:int,multi:=false)->ShaderMaterial:
    var ink:=ShaderMaterial.new()
    ink.shader=PROJECTED
    ink.set_shader_parameter("sheet",texture())
    ink.set_shader_parameter("batch",multi)
    ink.render_priority=priority
    return ink
