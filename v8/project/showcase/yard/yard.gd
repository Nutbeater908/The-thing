extends Node3D
var cannon=preload("res://showcase/combat/fire_control.gd").new()
const ART := "res://showcase/yard/art/"
const W:=1280.0
const H:=720.0
const NAMES := ["第三人称","第一人称"]
const LABELS := ["夕阳","黄昏","阴天","入夜"]
var weather:=1
var sky_mat:=ShaderMaterial.new()
var skies:Array[Texture2D]=[]
var sun:=DirectionalLight3D.new()
var smoke_materials:Array[ShaderMaterial]=[]
var scatter_material:ShaderMaterial
var cam:=Camera3D.new()
var roads:Array[ShaderMaterial]=[]
var rig
var lens_material:ShaderMaterial
var surfaces:Array[ShaderMaterial]=[]
var look_control=preload("res://look.gd").new()
var debug:=false
const HZ:=120
const DT:=1./HZ
const START:=Vector3(-10.4,0.,-.42)
var accumulator:=0.
var reflected_cam:=Camera3D.new()
var reflect_pass:=SubViewport.new()
var view:=0
var mode:="demo"
var captured:=false
var defocused:=false
var running:=true
var elapsed:=0.
var walk:=START

var facing:=0.
var gaze:=0.
var pitch:=-.1228
var zoom:=0.
var closing:=false
var interface:CanvasLayer

func fit_mirror():
    var canvas:=get_viewport().get_visible_rect().size
    reflect_pass.size=Vector2i(roundi(288.*canvas.x/canvas.y),288)

func setup_mirror():
    fit_mirror()
    get_viewport().size_changed.connect(fit_mirror)
    reflect_pass.render_target_update_mode=SubViewport.UPDATE_ALWAYS
    reflect_pass.world_3d=get_viewport().world_3d
    add_child(reflect_pass)
    reflected_cam.environment=cam.environment
    reflect_pass.add_child(reflected_cam)
    reflected_cam.keep_aspect=Camera3D.KEEP_HEIGHT
    reflected_cam.cull_mask=5
    reflected_cam.current=true

func sync_mirror():
    var forward:=-cam.global_basis.z
    var eye:=cam.global_position
    reflected_cam.position=Vector3(eye.x,-eye.y,eye.z)
    reflected_cam.look_at(reflected_cam.position+Vector3(forward.x,-forward.y,forward.z),Vector3.UP)
    if cam.projection==Camera3D.PROJECTION_FRUSTUM:
        reflected_cam.set_frustum(cam.size,Vector2(0,-cam.frustum_offset.y),cam.near,cam.far)
    else:reflected_cam.set_perspective(cam.fov,cam.near,cam.far)

func _ready():
    get_window().content_scale_size=Vector2i(1280,720)
    var sky := MeshInstance3D.new()
    var quad := QuadMesh.new()
    quad.size=Vector2(2,2)
    sky.extra_cull_margin=1100.
    sky.mesh = quad
    for filename in ["sky.png","sky1.png","sky2.png","sky3.png"]:
        skies.append(load(ART+filename))
    sky_mat.shader = load("res://showcase/yard/sky.gdshader")
    sky_mat.set_shader_parameter("tex",load(ART+"sky.png"))
    sky.material_override = sky_mat
    sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(sky)
    sky.position.z = 0.
    var env := Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = Color(0.4,0.13,0.15)
    env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
    env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
    cam.environment = env
    add_child(cam)
    cam.keep_aspect = Camera3D.KEEP_HEIGHT
    cam.set_frustum(H*0.4/920.0, Vector2(0,-30.0*0.4/920.0),0.4,780)
    cam.current = true
    cam.position = Vector3(0,3.8,23)
    sun.name = "Last sun"
    add_child(sun)
    sun.look_at(Vector3(-.32,-.174,1))
    sun.shadow_enabled = true
    sun.directional_shadow_max_distance = 78
    sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
    sun.directional_shadow_split_1=.42
    sun.directional_shadow_blend_splits = true
    sun.shadow_bias = .06
    sun.shadow_normal_bias = .9
    setup_mirror()
    _site()
    _vapour()
    _mist_lights()
    print("DEVICE ",RenderingServer.get_video_adapter_name()," / ",RenderingServer.get_current_rendering_method())

    rig=load("res://showcase/yard/walker.gd").new()
    rig.is_yard=true
    preload("res://showcase/drive/stage.gd").install(self)
    rig.site=self
    add_child(rig)
    rig.select_gait(int(get_window().get_meta("gait_index",2)))
    var lens := CanvasLayer.new()
    add_child(lens)
    var overlay := ColorRect.new()
    overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
    lens.add_child(overlay)
    overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var optical := ShaderMaterial.new()
    optical.shader = load("res://showcase/yard/lens.gdshader")
    overlay.material=optical
    lens_material=optical
    _ui()
    _light(weather)
    _reset()
    _capture_mouse(true)
    cannon.setup(self,true)

func _light(id:int):
    weather=id
    cannon.field.weather_changed(id)
    sky_mat.set_shader_parameter("tex",skies[id])
    sky_mat.set_shader_parameter("weather",id)
    for sm in surfaces:sm.set_shader_parameter("weather",id)
    for sm in smoke_materials:sm.set_shader_parameter("weather",id)
    for sm in rig.inks:sm.set_shader_parameter("weather",id)
    if scatter_material:scatter_material.set_shader_parameter("weather",id)
    lens_material.set_shader_parameter("weather",id)
    sun.visible=id<2
    _title()


func _site():
    var data := FileAccess.open(ART+"full02.bin",FileAccess.READ)
    var proximity := ImageTexture.create_from_image(Image.create_from_data(960,768,false,Image.FORMAT_R8,FileAccess.get_file_as_bytes(ART+"ground.bin")))
    var rows = JSON.parse_string(FileAccess.get_file_as_string(ART+"full02.json"))
    var tex = {"stone":"concrete_wall_007_diff_2k.jpg","pavement":"concrete_floor_02_diff_2k.jpg","rust":"rusty_metal_02_diff_2k.jpg","flakes":"aerial_asphalt_01_diff_2k.jpg","wear":"wear.png"}
    for k in tex: tex[k] = load(ART+tex[k])
    var shader = load("res://showcase/yard/foundry.gdshader")
    var groups = {}
    var count := 0
    for row in rows:
        var bank : String = row[0]
        var k = int(row[1])
        var nv = int(row[2])
        var ni = int(row[3])
        var arr := []
        arr.resize(Mesh.ARRAY_MAX)
        arr[Mesh.ARRAY_VERTEX] = data.get_buffer(12*nv).to_vector3_array()
        arr[Mesh.ARRAY_NORMAL] = data.get_buffer(12*nv).to_vector3_array()
        arr[Mesh.ARRAY_TEX_UV] = data.get_buffer(8*nv).to_vector2_array()
        arr[Mesh.ARRAY_COLOR] = data.get_buffer(16*nv).to_color_array()
        arr[Mesh.ARRAY_INDEX] = data.get_buffer(4*ni).to_int32_array()
        var geo := ArrayMesh.new()
        geo.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
        if bank.begins_with("leg"):
            continue
        var obj := MeshInstance3D.new()
        obj.name = "Material_%02d" % k
        obj.mesh = geo
        var sm := ShaderMaterial.new()
        sm.shader = shader
        if bank=="03 Apron" or bank=="05 Verge":obj.layers=2
        if k==1 or k==5:
            sm.set_shader_parameter("ground",proximity)
            sm.set_shader_parameter("pool_view",reflect_pass.get_texture())
        sm.set_shader_parameter("gantry",k==13)
        sm.set_shader_parameter("cabin",k==14)
        if k==13: k=6
        if k==14: k=2
        if k==15: clouds.append(sm)
        surfaces.append(sm)
        for key in tex: sm.set_shader_parameter(key,tex[key])
        sm.set_shader_parameter("bank",float(bank.left(2)))
        sm.set_shader_parameter("kind",k)
        if k==1: roads.append(sm)
        if k==1 or k==5 or bank.begins_with("02"):
            obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        obj.material_override = sm
        if not bank in groups:
            var n := Node3D.new()
            n.name = bank
            add_child(n)
            groups[bank] = n
        groups[bank].add_child(obj)
        if k!=15:cannon.field.surface(obj)
        count += ni/3
    print("YARD ",rows.size()," parts, ",count," triangles")
    assert(data.get_position()==data.get_length())


var clouds: Array[ShaderMaterial]=[]
func plume(x:float,y:float,z:float,w:float,h:float,steam:bool):
    var ob:=MeshInstance3D.new()
    var mesh:=QuadMesh.new()
    mesh.size=Vector2(w,h)
    ob.mesh=mesh
    ob.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var mat:=ShaderMaterial.new()
    mat.shader=load("res://showcase/yard/vapour.gdshader")
    mat.set_shader_parameter("seed",x)
    mat.set_shader_parameter("opacity",.27 if y<30 else (.63 if steam else .48))
    mat.set_shader_parameter("color",Vector3(.99,.924,.84) if steam else Vector3(.54,.506,.47))
    ob.position=Vector3(x-w*.19,z+h*.5,-y)
    ob.material_override=mat
    smoke_materials.append(mat)
    clouds.append(mat)
    add_child(ob)
func _vapour():
    plume(-21,254,80.6,64,52,false)
    plume(-83,237,59.6,67,56,false)
    plume(133,217,59.7,61,50,false)
    plume(-43,206,31,54,43,true)
    plume(-24,201,16,53,38,true)
    plume(42,248,9,54,36,true)
    plume(51,245,10,38,28,true)
    plume(23.91,6.47,4.49,3.36,3.94,true)
    plume(-20.9,20.81,16.15,6.14,6.74,true)

func _mist_lights():
    # One translucent batch. These are the luminous faces on the existing
    # crane, high poles, bay soffit, and four enamel shades. Positions in metres.
    var sources:=[ [25.601,6.564,-5.627,3.914,1.,1.,.746],
        [19.27,2.887,-3.456,1.657,.787,1.,.861],
        [23.125,2.887,-3.456,1.657,.787,1.,.861],
        [20.155,1.846,-4.247,.909,.799,1.,0.],
        [-13.8,11.91,-20.34,5.87,1.,.174,.531],
        [25.2,11.91,-30.31,6.59,1.,.29,.513],
        [-25.7,11.614,-6.068,4.86,.934,.55,.627],
        [-22.80,3.968,-15.532,3.42,.528,.87,.747],
    ]
    for x in [-24.8,-20.8]:sources.append([x,7.61,-12.76,2.61,.81,.812,.676])
    for x in [-26.56,-19.28]:
        for h in [4.701,7.391]:sources.append([x,h,-13.548,1.728,.65,.843,.52])
    for i in 6:sources.append([-7.2+i*8.4,13.84,-36.114,3.614,.849,.688,.621])
    var vert:=PackedVector3Array()
    var index:=PackedInt32Array()
    var uv:=PackedVector2Array()
    var shade:=PackedColorArray()
    for p in sources:
        var start:=vert.size()
        var scale:float=p[3]
        var origin:=Vector3(p[0],p[1],p[2])
        for q in [Vector2(-1.,-.721),Vector2(1.,-.721),Vector2(1.,1.54),Vector2(-1.,1.54)]:
            vert.append(origin+Vector3(q.x,-q.y,0)*scale)
            uv.append(q)
            shade.append(Color(p[4],p[5],p[6],1.))
        for j in [0,1,2,2,3,0]:index.append(j+start)
    var arrays:=[]
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX]=vert
    arrays[Mesh.ARRAY_TEX_UV]=uv
    arrays[Mesh.ARRAY_COLOR]=shade
    arrays[Mesh.ARRAY_INDEX]=index
    var fog_mesh:=ArrayMesh.new()
    fog_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
    var beams:=MeshInstance3D.new()
    beams.name="Light in the air"
    beams.mesh=fog_mesh
    scatter_material=ShaderMaterial.new()
    scatter_material.shader=load("res://showcase/yard/scatter.gdshader")
    beams.material_override=scatter_material
    beams.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(beams)


func _ui():
    interface=CanvasLayer.new()
    interface.layer=5
    add_child(interface)
    interface.visible=mode=="demo"

func _title():
    if mode=="demo":
        DisplayServer.window_set_title("钢厂板坯堆场    /    训练  V5    ·    "+NAMES[view]+"     Home 回正     Esc 释放鼠标 / 退出")

func _camera():
    var cam_yaw:=gaze
    var ease:=smoothstep(0.,1.,zoom)
    var high:=pitch
    var gap:=11.75-3.15*ease
    var shoulder:=2.44
    var aim_y:=4.65
    var a:=Vector3(cos(cam_yaw),0,sin(cam_yaw))
    var right:=Vector3(-a.z,0,a.x)
    cam.set_cull_mask_value(3,view==0)
    if view==0:
        cam.set_perspective(54.-6.*ease,.12,730.)
        var dir:=a*cos(high)+Vector3.UP*sin(high)
        var aim:Vector3=walk+Vector3.UP*(aim_y+rig.heave*.052)+right*shoulder
        var eye:=aim-dir*gap
        for beam_x in [15.7,-20.2]:
            for beam_z in [-3.37,8.68]:
                var v:=Vector3(beam_x-aim.x,0.,beam_z-aim.z)
                var distance:=-v.dot(a)
                var edge:=absf(v.dot(right))
                if distance>1.2 and edge<1.58:
                    gap=lerpf(minf(gap,maxf(2.5,(distance-1.24)/cos(high))),gap,smoothstep(.75,1.58,edge))
        eye=aim-dir*gap
        if eye.x < -6.0:
            eye.y=maxf(eye.y,4.36*smoothstep(-2.55,-4.68,eye.z)*smoothstep(-6.,-8.,eye.x))
        eye.y=maxf(.7,eye.y)
        cam.position=eye
        cam.look_at(eye+dir*4.,Vector3.UP)
    else:
        cam.set_perspective(65.-16.*ease,.069,730.)
        cam.position=rig.eyes
        var pitched:float=pitch+rig.cab_pitch*.10
        cam.look_at(cam.position+a*cos(pitched)+Vector3.UP*sin(pitched),Vector3.UP)
    sync_mirror()

func _display():
    for mat in roads:
        mat.set_shader_parameter("feet",rig.plant)
        mat.set_shader_parameter("tracks",rig.tracks)
        mat.set_shader_parameter("shoe_axes",rig.shoe_axes)
    for m in clouds:m.set_shader_parameter("seconds",elapsed)
    _camera()

func _reset():
    look_control.reset()
    elapsed=0.
    accumulator=0.
    running=true
    zoom=0.
    closing=false
    gaze=0.
    pitch=-.0789 if get_window().get_meta("mobile_range",true) else -.1228
    walk=START
    facing=0.
    rig.reset(walk)
    _display()
    if cannon.is_inside_tree():cannon.reset()

func level(_p:Vector3)->float:return 0.
func tilt(_p:Vector3)->float:return 0.
func slide(_a:Vector3,b:Vector3)->Vector3:
    return b.clamp(Vector3(-14.,0.,-2.03),Vector3(10.,0.,4.4))

func advance(dt:float,keys:Vector2):
    accumulator+=minf(dt,.25)
    while accumulator+1e-9>=DT:
        elapsed+=DT
        look_control.tick(self,DT,keys)
        walk=rig.position
        facing=rig.heading
        accumulator-=DT

func _switch(i:int):
    cannon.switch_view(i)
    _title()
    _display()

func _capture_mouse(enable:bool):
    if not enable:
        look_control.release(self)
        cannon.cancel()
    captured=enable
    if "--audit" not in OS.get_cmdline_user_args():
        Input.mouse_mode=Input.MOUSE_MODE_CAPTURED if enable else Input.MOUSE_MODE_VISIBLE
    _title()


func _input(event):
    if mode!="demo":return
    if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
        cannon.trigger(event.pressed,event.button_index)
    if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed and not captured:
        _capture_mouse(true)
        return
    if event is InputEventMouseMotion and captured and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
        look_control.mouse(self,event.screen_relative)
        return
    if event is InputEventKey and not event.echo and event.keycode==KEY_C:
        if event.pressed and captured:look_control.hold(self)
        elif not event.pressed:look_control.release(self)
    if event is not InputEventKey or not event.pressed or event.echo:return
    match event.keycode:
        KEY_Q,KEY_E:
            rig.select_gait(posmod(rig.gait_index+(1 if event.keycode==KEY_E else -1),3))
        KEY_1:_switch(0)
        KEY_2:_switch(1)
        KEY_TAB:_switch(1-view)
        KEY_F1,KEY_F2,KEY_F3,KEY_F4:_light(event.keycode-KEY_F1)
        KEY_SPACE:running=not running
        KEY_T:cannon.field.toggle()
        KEY_F8:cannon.toggle_instruments()
        KEY_J:debug=not debug
        KEY_F6:get_tree().change_scene_to_file("res://showcase/mill/mill.tscn")
        KEY_V:closing=not closing
        KEY_H:interface.visible=not interface.visible
        KEY_R:_reset()
        KEY_HOME:
            look_control.reset()
            pitch=-.0789 if get_window().get_meta("mobile_range",true) else -.1228
            gaze=facing
        KEY_A,KEY_S,KEY_D,KEY_W:
            running=true
        KEY_ESCAPE:
            if captured:_capture_mouse(false)
            else:get_tree().quit()
    _display()

func _notification(what):
    if mode!="demo" or not is_node_ready():return
    if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
        defocused=true
        _capture_mouse(false)
    if what==NOTIFICATION_APPLICATION_FOCUS_IN:defocused=false

func _process(dt):
    if mode!="demo" or defocused:return
    zoom=move_toward(zoom,float(closing),minf(.055,dt)*1.65)
    if running and captured:advance(dt,look_control.axes())
    _display()
    cannon.tick(dt)
