extends RefCounted
## Greybox with full collision. Static shell and ground are each one draw.
## Survey markings are paint, never additional collision or navigation solids.
const Plan=preload("layout.gd")
const LABELS=preload("labels.gd")

static func install(site):
    site.district_enabled=false
    site.flat_site=true
    site.area_extent=Plan.SIZE
    site.data=Plan.layout()
    site.roofs=Node3D.new()
    site.roofs.name="Removable_roofs"
    site.add_child(site.roofs)
    var forms=[SurfaceTool.new(),SurfaceTool.new()]
    for st in forms:st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var cube:=BoxMesh.new().get_mesh_arrays()
    var shade:=Image.create(1120,720,false,Image.FORMAT_R8)
    shade.fill(Color.WHITE)
    for item in site.data.objects:
        var kind:String=item[7]
        var finish:String=item[6]
        if kind=="floor" and finish!="ground":continue
        var ground:=kind=="floor"
        var size:=Vector3(item[2],item[5],item[3])
        var center:=Vector3(item[0],item[4]+size.y*.5,item[1])
        var bb:=AABB(center-size*.5,size)
        if kind in ["solid","edge"]:
            site._register(bb)
            _footprint(shade,bb)
        if not ground:site.camera_bounds.append(bb.grow(.32))
        var color:=Color.from_string(Plan.COLORS[finish],Color.WHITE)
        # Alpha is a quantised paint ID. This opaque shell has no alpha blend.
        color.a=LABELS.code(item[8],finish)/255.
        _box(forms[1 if ground else 0],cube,size,center,color)
    _perimeter(forms[0],cube)
    shade.generate_mipmaps()
    _materials(site,shade)
    for i in 2:
        var batch:=MeshInstance3D.new()
        batch.name="Ground" if i==1 else "Structures"
        batch.material_override=site.paving if i==1 else site.clay
        forms[i].index()
        batch.mesh=forms[i].commit()
        site.add_child(batch)
        site.cannon.field.surface(batch)
    site.add_child(site.guide)
    site.guide.hide()
    print("Test Pad 12 | ",Plan.SIZE," / ",site.solids.size()," footprints / ",site.camera_bounds.size()," camera bounds")

# Out-of-bounds silhouettes give the driver a fixed bearing on each side.
# They stay in the same triangle batch as the walls for scopes and shots.
static func _perimeter(st:SurfaceTool,cube:Array):
    var shade:=Color("8b9a9a",1./255.)
    var dark:=Color("617273",1./255.)
    var stack:=Color("a7a59a",40./255.)
    var stripe:=Color("904d3c",1./255.)
    # Keep the ground visible over the low outer barrier at the end of a lane.
    _box(st,cube,Vector3(710.,1.,510.),Vector3(280.,-1.15,180.),dark)
    # Tall stacks identify the north rail line, the crane marks the south.
    for start in [Vector3(74.,0.,-39.),Vector3(397.,0.,-47.)]:
        _box(st,cube,Vector3(87.,17.,25.),start+Vector3(13.,7.75,0.),shade)
        _box(st,cube,Vector3(50.,6.,17.),start+Vector3(19.,19.25,0.),dark)
        for dx in [-18.,0.]:
            _box(st,cube,Vector3(5.,57.,5.),start+Vector3(dx,44.75,3.),stack)
    for q in [Vector3(170.,0.,409.),Vector3(425.,0.,398.)]:
        for dx in [-34.,34.]:
            _box(st,cube,Vector3(4.,40.,5.),q+Vector3(dx,19.,0.),dark)
        _box(st,cube,Vector3(95.,4.,6.),q+Vector3(4.,41.,0.),stripe)
        _box(st,cube,Vector3(12.,7.,6.),q+Vector3(19.,35.5,0.),shade)
        _box(st,cube,Vector3(83.,14.,20.),q+Vector3(-13.,6.,-19.),shade)
    # East and west have different numbers of storage silos.
    for side in 2:
        var x:=-42. if side==0 else 602.
        for index in range(2+side):
            var z:=78.+float(index)*18.
            _box(st,cube,Vector3(14.,37.,14.),Vector3(x,17.5,z),shade)
            _box(st,cube,Vector3(11.,3.,11.),Vector3(x,37.5,z),dark)
        _box(st,cube,Vector3(37.,14.,77.),Vector3(x,6.,279.),shade)
        _box(st,cube,Vector3(12.,23.,26.),Vector3(x,24.5,261.),dark)

static func _footprint(img:Image,box:AABB):
    var extent:=Rect2i(Vector2i.ZERO,img.get_size())
    var rect:=Rect2i(roundi(box.position.x*2.),roundi(box.position.z*2.),roundi(box.size.x*2.),roundi(box.size.z*2.))
    for i in range(6,-1,-1):
        var area:=rect.grow(i).intersection(extent)
        if area.has_area():img.fill_rect(area,Color(1.-.56*exp(-.57*i),0.,0.))

static func _box(st:SurfaceTool,arr:Array,size:Vector3,at:Vector3,c:Color):
    for i in arr[Mesh.ARRAY_INDEX]:
        var n:Vector3=arr[Mesh.ARRAY_NORMAL][i]
        var offset:Vector3=arr[Mesh.ARRAY_VERTEX][i]*size
        var across:=Vector3(n.z,0.,-n.x) if absf(n.y)<.5 else Vector3.RIGHT
        var vertical:=Vector3.UP if absf(n.y)<.5 else Vector3.BACK
        st.set_color(c)
        st.set_normal(n)
        st.set_uv(Vector2(across.dot(offset),vertical.dot(offset)))
        st.set_uv2(Vector2(absf(across.dot(size)),absf(vertical.dot(size))))
        st.add_vertex(at+offset)

static func _materials(site,shade:Image):
    site.clay.shader=preload("pad.gdshader")
    var texture:=FileAccess.get_file_as_bytes("res://showcase/mill/south/concrete_floor_02.bin")
    var concrete:=Image.create_from_data(2048,2048,false,Image.FORMAT_R8,texture)
    concrete.generate_mipmaps()
    site.clay.set_shader_parameter("concrete",ImageTexture.create_from_image(concrete))
    site.clay.set_shader_parameter("signs",ImageTexture.create_from_image(LABELS.atlas()))
    site.clay.set_shader_parameter("contact",ImageTexture.create_from_image(shade))
    site.paving=site.clay.duplicate()
    site.paving.set_shader_parameter("terrain",true)

static func light(site):
    site.env.fog_enabled=true
    site.env.fog_density=.00092
    site.env.fog_sky_affect=.12
    site.env.fog_light_color=Color("cbd4d0")
    site.env.ambient_light_color=Color("bdd2df")
    site.env.ambient_light_energy=.46
    site.sun.light_color=Color("fff1d5")
    site.sun.light_energy=.57
    site.sun.rotation_degrees=Vector3(-43.,-28.,0.)
    site.sun.directional_shadow_max_distance=215.
    site.sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
    site.sun.directional_shadow_split_1=.20
    # Closed hulls and the deep slab allow back-face shadows. This avoids
    # visible shadow-map ripple along the entire 360 m track in GL.
    site.sun.shadow_reverse_cull_face=true
    site.sun.shadow_bias=.052
    site.sun.shadow_normal_bias=1.18
    site.sun.shadow_blur=1.2
    if RenderingServer.get_current_rendering_method()!="forward_plus":return
    # Keep the sun brighter than the fill to separate steel, paint and deep
    # recesses. Tonemap the highlights on the same curve as the mill.
    site.env.ambient_light_energy=.27
    site.sun.light_energy=.98
    site.env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
    site.env.tonemap_exposure=1.055
    site.env.tonemap_white=2.71
    site.env.adjustment_enabled=true
    site.env.adjustment_contrast=1.045
    site.env.adjustment_brightness=1.02
    if not "--lite" in OS.get_cmdline_user_args():
        site.env.ssao_enabled=true
        site.env.ssao_radius=1.03
        site.env.ssao_intensity=2.24
        site.env.ssao_power=1.32
        site.env.ssao_detail=.68
        site.env.ssao_light_affect=.52
        site.env.ssao_ao_channel_affect=.66
