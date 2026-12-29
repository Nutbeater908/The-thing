extends RefCounted
## One shared set of indexed R04 meshes for both sides, all units and the bay.
## The approved inboard seat and bearing offsets are baked into frame coordinates.
static var cache:Dictionary={}
static var belt_shaders:Dictionary={}

static func meshes()->Dictionary:
    if not cache.is_empty():return cache
    var layout:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://showcase/combat/r04/mesh.json"))
    var f:=FileAccess.open("res://showcase/combat/r04/mesh.bin",FileAccess.READ)
    for key in layout:
        var span:Array=layout[key]
        var count:=int(span[0])
        var arrays:=[]
        arrays.resize(Mesh.ARRAY_MAX)
        arrays[Mesh.ARRAY_VERTEX]=f.get_buffer(count*12).to_vector3_array()
        arrays[Mesh.ARRAY_NORMAL]=f.get_buffer(count*12).to_vector3_array()
        arrays[Mesh.ARRAY_COLOR]=f.get_buffer(count*16).to_color_array()
        arrays[Mesh.ARRAY_INDEX]=f.get_buffer(int(span[1])*4).to_int32_array()
        var mid:=f.get_buffer(int(span[2])*4).to_int32_array()
        var far:=f.get_buffer(int(span[3])*4).to_int32_array()
        var lods:={}
        if mid.size()<arrays[Mesh.ARRAY_INDEX].size():lods[.009]=mid
        if far.size()<mid.size():lods[.026]=far
        var shape:=ArrayMesh.new()
        shape.resource_name="R04_"+key
        shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],lods)
        cache[key]=shape
    assert(f.get_position()==f.get_length())
    return cache

static func flexible_shader(source:Shader)->Shader:
    # Both environments deform the same strip in the station's local frame.
    if not belt_shaders.has(source):
        var anchor:="void vertex(){"
        assert(source.code.contains(anchor))
        var belt_shader=Shader.new()
        belt_shader.code=source.code.replace(anchor,"""
uniform mat4 belt_end;
void vertex(){
    float k = clamp((VERTEX.z-.78943)/.27956,0.,1.);
    VERTEX = mix(VERTEX,(belt_end * vec4(VERTEX,1.)).xyz,k);
    NORMAL = normalize(mix(NORMAL,mat3(belt_end)*NORMAL,k));""")
        belt_shaders[source]=belt_shader
    return belt_shaders[source]

static func flexible_alloy(alloy:ShaderMaterial)->ShaderMaterial:
    var out:=ShaderMaterial.new()
    out.shader=flexible_shader(preload("../alloy.gdshader"))
    for key in ["weather","proof"]:
        out.set_shader_parameter(key,alloy.get_shader_parameter(key))
    return out
