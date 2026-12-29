extends RefCounted
## The same indexed geometry supplies the live view, hangar and hit triangles.
## Exported from tools/source/ss11-vertical by tests/bake_ss11.cjs.
const BASE="res://showcase/combat/ss11/"
const SKINS=["upper","lower"]
static var library:Dictionary={}
static var layout:Dictionary={}
static var texture:Texture2D
static var variants:Dictionary={}

static func _bytes(filename:String,amount:int)->PackedByteArray:
    var packed:=FileAccess.get_file_as_bytes(BASE+filename)
    var result:=packed.decompress(amount,FileAccess.COMPRESSION_DEFLATE)
    assert(result.size()==amount)
    return result

static func meshes()->Dictionary:
    if not library.is_empty():return library
    var desc:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(BASE+"mesh.json"))
    layout=desc.art
    var all:=_bytes("mesh.bin",int(desc.bytes))
    var offset:=0
    for key in ["upper","lower","Harness"]:
        var count:=int(desc.parts[key][0])
        var cap:=int(desc.parts[key][1])
        var a:=[]
        a.resize(Mesh.ARRAY_MAX)
        a[Mesh.ARRAY_VERTEX]=all.slice(offset,offset+count*12).to_vector3_array()
        offset+=count*12
        a[Mesh.ARRAY_NORMAL]=all.slice(offset,offset+count*12).to_vector3_array()
        offset+=count*12
        a[Mesh.ARRAY_COLOR]=all.slice(offset,offset+count*16).to_color_array()
        offset+=count*16
        a[Mesh.ARRAY_TEX_UV]=all.slice(offset,offset+count*8).to_vector2_array()
        offset+=count*8
        a[Mesh.ARRAY_INDEX]=all.slice(offset,offset+cap*4).to_int32_array()
        offset+=cap*4
        var model:=ArrayMesh.new()
        model.resource_name="SS11_"+key
        model.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
        library[key]=model
    assert(offset==all.size())
    var w:=int(desc.atlasW)
    var h:=int(desc.atlasH)
    var img:=Image.create_from_data(w,h,false,Image.FORMAT_RGB8,_bytes("paint.bin",w*h*3))
    img.generate_mipmaps()
    texture=ImageTexture.create_from_image(img)
    return library

static func center(index:int)->Vector3:
    return Vector3(layout.x,layout.high if index==0 else layout.low,layout.z)

# Surface colours for the standard rig remain untextured. The SS.11 variant uses
# its review atlas, retaining the same hangar lighting, weather and highlights.
static func paint(mat:ShaderMaterial):
    meshes()
    var src:=mat.shader
    if not variants.has(src):
        var code:=src.code
        var foundry:=code.contains("uniform bool cannon")
        var anchor:="float rubbed=" if foundry else "float sky ="
        var target:="col" if foundry else "c"
        var sample:="texture(store_paint, UV).rgb"
        if foundry:sample="pow("+sample+", vec3(2.2))"
        assert(code.contains(anchor))
        code=code.replace("void fragment(){","uniform sampler2D store_paint : repeat_disable, filter_linear_mipmap_anisotropic;\nvoid fragment(){")
        code=code.replace(anchor,"if (UV.y > 0.00001) "+target+" *= "+sample+";\n    "+anchor)
        var shaded:=Shader.new()
        shaded.code=code
        variants[src]=shaded
    mat.shader=variants[src]
    mat.set_shader_parameter("store_paint",texture)
