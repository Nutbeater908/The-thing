extends Node3D
# Render-only addition. Keep the original meshes visible to the ballistic query.
const ROOT:="res://showcase/mill/south/"
var covers:=Node3D.new()
var world
func raw_map(file:String,w:int,h:int):
    var im:=Image.create_from_data(w,h,false,Image.FORMAT_RGB8,FileAccess.get_file_as_bytes(ROOT+file+".bin"))
    im.generate_mipmaps()
    return ImageTexture.create_from_image(im)
func yard_map(file:String):
    if file=="rusty_metal_02":return raw_map(file,1024,1024)
    var n:=1536 if file=="concrete_wall_007" else 2048
    var im:=Image.create_from_data(n,n,false,Image.FORMAT_R8,FileAccess.get_file_as_bytes(ROOT+file+".bin"))
    im.generate_mipmaps()
    return ImageTexture.create_from_image(im)
func install(site):
    world=site
    name="RollingMill"
    covers.name="UpperWorks"
    add_child(covers)
    for part in ["Structures","Removable_roofs"]:
        var original=site.get_node(part)
        original.layers=0
        original.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var walls:=ShaderMaterial.new()
    walls.shader=preload("plant.gdshader")
    var metal=yard_map("rusty_metal_02")
    var wall=yard_map("concrete_wall_007")
    var floor_map=yard_map("concrete_floor_02")
    var contact=load("res://showcase/mill/contact.png")
    walls.set_shader_parameter("metal_map",metal)
    walls.set_shader_parameter("wall_map",wall)
    walls.set_shader_parameter("dirt",floor_map)
    walls.set_shader_parameter("contact",contact)
    var floor_mat:=ShaderMaterial.new()
    floor_mat.shader=preload("apron.gdshader")
    floor_mat.set_shader_parameter("contact",contact)
    floor_mat.set_shader_parameter("dirt",floor_map)
    floor_mat.set_shader_parameter("road",yard_map("aerial_asphalt_01"))
    floor_mat.set_shader_parameter("wear",raw_map("grime",1600,1760))
    site.paving=floor_mat
    site.get_node("Ground").material_override=floor_mat
    var table=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"plant.json"))
    var f=FileAccess.open(ROOT+"plant.bin",FileAccess.READ)
    for row in table:
        var id:String=row[0]
        var n:=int(row[1])
        var streams:=[]
        streams.resize(Mesh.ARRAY_MAX)
        streams[Mesh.ARRAY_VERTEX]=f.get_buffer(n*12).to_vector3_array()
        streams[Mesh.ARRAY_NORMAL]=f.get_buffer(n*12).to_vector3_array()
        streams[Mesh.ARRAY_TEX_UV]=f.get_buffer(n*8).to_vector2_array()
        streams[Mesh.ARRAY_COLOR]=f.get_buffer(n*16).to_color_array()
        streams[Mesh.ARRAY_TEX_UV2]=f.get_buffer(n*8).to_vector2_array()
        streams[Mesh.ARRAY_INDEX]=f.get_buffer(int(row[2])*4).to_int32_array()
        var shell:=ArrayMesh.new()
        shell.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,streams)
        var batch:=MeshInstance3D.new()
        batch.name=id
        batch.mesh=shell
        batch.material_override=walls
        batch.layers=1<<5
        if id.begins_with("far"):batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        if id.begins_with("roof"):covers.add_child(batch)
        else:add_child(batch)
    assert(f.get_position()==f.get_length())
    f.close()
    var clouds:=ShaderMaterial.new()
    clouds.shader=preload("cloud.gdshader")
    clouds.set_shader_parameter("overcast",raw_map("overcast",2048,512))
    site.env.sky.sky_material=clouds
    load_volume()
    prepare(walls)
    prepare(floor_mat)
    clouds.set_shader_parameter("linear_space",enhanced)
    var env:Environment=site.env
    env.ambient_light_color=Color("afc2d4")
    env.ambient_light_energy=.098 if enhanced else .092
    env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
    env.fog_light_color=Color("a9bbc6")
    env.fog_light_energy=.78
    env.fog_density=.00129 if enhanced else .00241
    env.fog_sky_affect=.02
    env.fog_aerial_perspective=.12
    var sun:DirectionalLight3D=site.sun
    sun.light_color=Color("ffdcaf")
    sun.light_energy=1.03 if enhanced else .596
    sun.rotation_degrees=Vector3(-24.,-53.60,0.)
    sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
    sun.directional_shadow_split_1=.373
    sun.shadow_bias=.061
    sun.shadow_normal_bias=1.44
    sun.shadow_blur=1.08
    if enhanced:
        env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
        env.tonemap_exposure=1.055
        env.tonemap_white=2.71
        env.adjustment_enabled=true
        env.adjustment_contrast=1.041
        env.adjustment_saturation=.957
        env.adjustment_brightness=1.024
        env.ssao_enabled=true
        env.ssao_radius=1.37
        env.ssao_intensity=1.45
        env.ssao_detail=.52
        env.ssao_light_affect=.50
        env.ssao_ao_channel_affect=.54
        env.glow_enabled=true
        env.glow_blend_mode=Environment.GLOW_BLEND_MODE_ADDITIVE
        env.glow_intensity=.157
        env.glow_hdr_threshold=1.10
        env.volumetric_fog_enabled=true
        env.volumetric_fog_density=.0031
        env.volumetric_fog_albedo=Color("8e9aa4")
        env.volumetric_fog_ambient_inject=.39
        env.volumetric_fog_length=104.
        env.volumetric_fog_sky_affect=.13
        env.volumetric_fog_anisotropy=.37
        env.volumetric_fog_temporal_reprojection_enabled=false
        env.ssil_enabled=false
        if not "--lite" in OS.get_cmdline_user_args():
            reflections()
            var mist:=FogVolume.new()
            mist.size=Vector3(51,14,69)
            mist.position=Vector3(80,7.,79)
            var profile=ShaderMaterial.new()
            profile.shader=preload("shafts.gdshader")
            mist.material=profile
            covers.add_child(mist)
    for x in [71,89]:
        bulb(Vector3(x,7.07,115.89),8.,1.98)
        bulb(Vector3(x,7.47,157),8.86,1.1,true)
    for x in [75.65,84.35]:
        for z in [98.96,93.04,64.96,59.04]:
            bulb(Vector3(x,5.97,z),6.24,1.53)
    if enhanced:
        for x in [61,69,91,99]:
            for z in [56,76,96,106]:
                bulb(Vector3(x,13.9,z),17.,2.98,true)
        for x in [60,79,100]:bulb(Vector3(x,12.09,128),13.8,1.62)
        for x in [71,89]:bulb(Vector3(x,7.2,42.9),8.6,1.95)
        for z in [47,103]:bulb(Vector3(18,10.22,z),13.5,1.56)
        for z in [41,70]:bulb(Vector3(132,9.16,z),10.6,2.14,true)
        for x in [120,128,136,144]:
            for z in [97,107,117]:bulb(Vector3(x,9.68,z),11.74,2.31,true)
        for x in [30,49,111,151]:bulb(Vector3(x,4.25,17.3),6.17,1.42)
    for x in [72,88]:bulb(Vector3(x,9.19,16),11.74,1.92)
    for z in [95,125]:bulb(Vector3(132,7.3,z),10.55,1.9,true)
    air()
    print("Mill District V3 | cells=",table.size()," | ",RenderingServer.get_current_rendering_method())

var volume:=ImageTexture3D.new()
var enhanced:=RenderingServer.get_current_rendering_method()=="forward_plus"
const NEW_HULL=preload("hull.gdshader")
const NEW_WEAPON=preload("barrel.gdshader")
func load_volume():
    var f=FileAccess.open(ROOT+"bounce.bin",FileAccess.READ)
    var slices:Array[Image]=[]
    for i in 48:
        slices.append(Image.create_from_data(320,352,false,Image.FORMAT_RGBA8,f.get_buffer(320*352*4)))
    f.close()
    var code=volume.create(Image.FORMAT_RGBA8,320,352,48,false,slices)
    if code!=OK:push_error("Indirect lighting volume "+str(code))
func prepare(mat:ShaderMaterial):
    mat.set_shader_parameter("bounce_map",volume)
    mat.set_shader_parameter("linear_space",enhanced)
func dress(body):
    dress_field(body,volume)

# One material family for both proving grounds. Only the mill supplies
# precomputed bounce. All colours and part masks survive the shader swap.
static func dress_field(body,bounce:Texture3D=null):
    if not is_instance_valid(body) or body.inks.is_empty():return
    for paint in body.inks:
        if not is_instance_valid(paint) or not paint.shader:continue
        if paint.shader==NEW_HULL or paint.shader==NEW_WEAPON or paint.shader.has_meta("deployed_paint"):continue
        var origin:String=paint.shader.resource_path
        var hull:bool=origin.ends_with("/mill/cabin.gdshader")
        # The flexible feed and the SS.11 atlas use shader variants created at
        # runtime. Their resource paths are empty in editor and exported builds.
        var feed:bool=origin.is_empty() and paint.shader.code.contains("uniform mat4 belt_end")
        var stores:bool=origin.is_empty() and paint.shader.code.contains("uniform sampler2D store_paint")
        if not (hull or feed or stores or origin.ends_with("/combat/alloy.gdshader")):continue
        var attrs:={}
        for param in paint.shader.get_shader_uniform_list():
            var value=paint.get_shader_parameter(param.name)
            if value!=null:attrs[param.name]=value
        paint.shader=NEW_HULL if hull else NEW_WEAPON
        if stores:paint.set_shader_parameter("has_store_paint",true)
        if feed:paint.set_shader_parameter("flexible_belt",true)
        for key in attrs:paint.set_shader_parameter(key,attrs[key])
        paint.set_shader_parameter("dirt",preload("../../livery/grain.gd").texture())
        paint.set_shader_parameter("linear_space",RenderingServer.get_current_rendering_method()=="forward_plus")
        paint.set_shader_parameter("open_field",bounce==null)
        if bounce:paint.set_shader_parameter("bounce_map",bounce)
func _process(_dt):
    covers.visible=not world.cut
    dress(world.rig)
    for t in world.cannon.field.walkers:
        if t is Dictionary and t.has("node"):dress(t.node)
func bulb(at:Vector3,r:float,power:float,cold:=false):
    var a:=OmniLight3D.new()
    a.position=at
    a.light_color=Color("c5e0ee") if cold else Color("ffb364")
    a.light_energy=power*(1. if enhanced else .88)
    a.omni_range=r
    a.omni_attenuation=1.23
    a.light_specular=.69
    a.light_volumetric_fog_energy=.62
    a.distance_fade_enabled=true
    a.distance_fade_begin=43.
    a.distance_fade_length=17.
    if at.y>13.:covers.add_child(a)
    else:add_child(a)
func reflections():
    for c in [Vector3(80,6,135),Vector3(80,6,88)]:
        var a:=ReflectionProbe.new()
        a.position=c
        a.size=Vector3(60,24,42) if c.z>120 else Vector3(51,21,53)
        a.max_distance=78.
        a.box_projection=true
        a.intensity=.68
        a.interior=c.z<120
        a.cull_mask=1<<5
        a.enable_shadows=false
        a.update_mode=ReflectionProbe.UPDATE_ONCE
        add_child(a)

func air():
    var im:=Image.create_from_data(512,512,false,Image.FORMAT_L8,FileAccess.get_file_as_bytes(ROOT+"vapour.bin"))
    im.generate_mipmaps()
    var fx:=ShaderMaterial.new()
    fx.shader=preload("air.gdshader")
    fx.set_shader_parameter("mist",ImageTexture.create_from_image(im))
    var lamps=[]
    var high=[]
    var stacks=[]
    lamps.append([70.48,3.96,161.9,0,3.17])
    for x in [71,89]:
        lamps.append([x,7.56,115.17,0,3.79])
        lamps.append([x,7.64,157,1,3.36])
    for x in [58,102]:lamps.append([x,2.58,114.95,0,2.91])
    for x in [60,79,100]:
        for z in [125.4,128.6]:lamps.append([x,12.68,z,0,4.4])
    for x in [68.5,91.5]:
        for z in [155.85,158.15]:lamps.append([x,6.21,z,0,2.48])
    for x in [61,69,91,99]:
        for z in range(46,114,10):high.append([x,14.57,z,1,4.35])
    for x in [56.22,103.78]:
        for z in [51,65,76,94,106]:lamps.append([x,8.43,z,0,4.81])
    for x in [75.65,84.35]:
        for z in [62,96]:
            for s in [-1,1]:lamps.append([x,6.16,z+2.84*s,0,3.55])
    for z in [47,103]:
        for x in [9,18,26]:lamps.append([x,10.72,z,0,3.71])
    for z in [41,70]:
        for x in [129,135]:lamps.append([x,9.62,z,1,3.53])
    for x in [125,139]:
        for z in [94.07,125.93]:lamps.append([x,7.47,z,1,3.3])
    for x in [72,80,88]:lamps.append([x,9.51,16,0,4.3])
    for x in [30,49,111,151]:lamps.append([x,4.57,16.91,0,2.89])
    for x in [120,128,136,144]:
        for z in [97,107,117]:high.append([x,9.97,z,1,3.87])
    for pos in [[47.5,46.,56,2,11.6],[47.5,40.,67,2,8.2],[18,64,-56,3,42],[66,46,-38,3,34],[208,47,69,3,36],[-59,56,167,3,42],[184,60,224,3,42],[-23,81,27,2,17],[43,84,-53,2,18],[173,68,91,2,16],[38,71,215,2,17],[120,57,222,2,16],[-23,70,144,2,16],[114,76,-51,2,21]]:
        for i in 19:stacks.append(pos)
    for pos in [[150,18.23,55.5,4,4.6],[43,8.34,89.9,4,3.79],[118,14.04,101,4,3.1],[64,10.13,114.7,4,3.7],[59.4,19.84,109,4,6.31],[97.5,19.84,107,4,5.7],[77,1.8,100,4,2.8],[60,4.42,90,4,3.84],[83,2.,60.,4,4.]]:
        for i in 7:stacks.append(pos)
    sprites(stacks,fx,self)
    sprites(lamps,fx,self)
    sprites(high,fx,covers)
func sprites(data,fx,parent):
    var s:=SurfaceTool.new()
    s.begin(Mesh.PRIMITIVE_TRIANGLES)
    var rng:=RandomNumberGenerator.new()
    rng.seed=15342
    for p in data:
        s.set_color(Color(rng.randf(),rng.randf(),1))
        s.set_uv2(Vector2(p[3],p[4]))
        for k in [0,1,2,0,2,3]:
            s.set_uv([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN][k])
            s.add_vertex(Vector3(p[0],p[1],p[2]))
    var obj:=MeshInstance3D.new()
    obj.mesh=s.commit()
    obj.material_override=fx
    obj.extra_cull_margin=44.
    obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(obj)
