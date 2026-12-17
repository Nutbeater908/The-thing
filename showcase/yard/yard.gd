extends Node3D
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
var slow:=false
var cinematic:=false
const HZ:=120
const DT:=1./HZ
const PERIOD:=16.
const START:=Vector3(-10.4,0.,-.42)
var ticks:=0
var accumulator:=0.
var step_note:Label
var reflected_cam:=Camera3D.new()
var reflect_pass:=SubViewport.new()
var view:=0
var mode:="demo"
var manual:=true
var captured:=false
var defocused:=false
var view_override:=false
var running:=true
var elapsed:=0.
var walk:=START

var travelled:=0.
var facing:=0.
var gaze:=0.
var pitch:=0.
var speed:=Vector3.ZERO
var zoom:=0.
var closing:=false
var help_line:Label
var interface:CanvasLayer

func setup_mirror():
    reflect_pass.size=Vector2i(512,288)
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
    add_child(rig)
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
    _reset(mode=="demo")
    _capture_mouse(true)

func _light(id:int):
    weather=id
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
    var box:=PanelContainer.new()
    var style:=StyleBoxFlat.new()
    style.bg_color=Color(.055,.068,.075,.79)
    style.border_color=Color(.91,.69,.38)
    style.border_width_left=3
    style.set_content_margin_all(9)
    style.content_margin_left=15
    style.content_margin_right=15
    box.add_theme_stylebox_override("panel",style)
    interface.add_child(box)
    box.position=Vector2(22,21)
    help_line=Label.new()
    var font:=SystemFont.new()
    font.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC"])
    help_line.add_theme_font_override("font",font)
    help_line.add_theme_font_size_override("font_size",15)
    help_line.add_theme_color_override("font_color",Color(.956,.935,.863))
    box.add_child(help_line)
    interface.visible=mode=="demo"
    step_note=Label.new()
    step_note.add_theme_font_override("font",font)
    step_note.add_theme_font_size_override("font_size",14)
    step_note.add_theme_color_override("font_color",Color(.99,.96,.84))
    step_note.add_theme_constant_override("shadow_outline_size",4)
    step_note.add_theme_color_override("font_shadow_color",Color(.05,.045,.038,.82))
    interface.add_child(step_note)
    step_note.position=Vector2(29,666)


func _title():
    var look:="鼠标环顾" if captured else "点击画面控制"
    help_line.text="C   /   %s   ·   %s     %s     WASD 移动     Tab 切换     H 隐藏"%[NAMES[view],LABELS[weather],look]
    if mode=="demo":
        DisplayServer.window_set_title("钢厂板坯堆场    /    C 版行走    ·    "+NAMES[view]+"     Home 回正     Esc 释放鼠标 / 返回目录")

func _camera():
    var cam_yaw:=gaze
    var ease:=smoothstep(0.,1.,zoom)
    var high:=clampf(pitch-.191,-.72,.14)
    var gap:=8.28-1.08*ease
    var shoulder:=.93
    var aim_y:=2.54
    if cinematic and view==0:
        var t:=elapsed
        cam_yaw=-.93-.58*smoothstep(.1,4.9,t)+1.41*smoothstep(5.6,10.7,t)-1.04*smoothstep(11.55,15.74,t)
        gap=7.79+.46*cos(1.25*t*.5)
        high=-.095-.091*smoothstep(4.,8.,t)+.12*smoothstep(11.,14.,t)
        aim_y=2.29
        shoulder=.24-.78*smoothstep(5.8,9.,t)+.65*smoothstep(11.3,13.,t)
    var a:=Vector3(cos(cam_yaw),0,sin(cam_yaw))
    var right:=Vector3(-a.z,0,a.x)
    cam.set_cull_mask_value(3,view==0)
    if view==0:
        cam.set_perspective((48.8-4.3*ease) if not cinematic else 46.9,.12,730.)
        var dir:=a*cos(high)+Vector3.UP*sin(high)
        var aim:Vector3=walk+Vector3.UP*(aim_y+rig.heave*.052)+right*shoulder
        var eye:=aim-dir*gap
        if not cinematic:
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
        cam.position=eye
        cam.look_at(eye+dir*4.,Vector3.UP)
    else:
        cam.set_perspective(65.-16.*ease,.069,730.)
        cam.position=rig.eyes
        var pitched:float=pitch-.124+rig.cab_pitch*.169
        cam.look_at(cam.position+a*cos(pitched)+Vector3.UP*sin(pitched),Vector3.UP)
    sync_mirror()

func _display():
    for mat in roads:
        mat.set_shader_parameter("feet",rig.plant)
        mat.set_shader_parameter("tracks",rig.tracks)
        mat.set_shader_parameter("shoe_axes",rig.shoe_axes)
    for m in clouds:m.set_shader_parameter("seconds",elapsed)
    if mode=="demo" and interface.visible:
        var state:="手动" if manual else "起停与换向演示"
        if not running:state="暂停"
        if slow:state+="  ×0.35"
        var support:="双脚支撑"
        if rig.lifts[0]>.001:support="左脚支撑"
        if rig.lifts[1]>.001:support="右脚支撑"
        step_note.text="%s    /    %s     %.1f m/s      空格 暂停     T 慢放     R 演示     F1–F4 光照     Esc 释放鼠标"%[state,support,speed.length()]
    _camera()

func _reset(hand:bool):
    ticks=0
    elapsed=0.
    accumulator=0.
    travelled=0.
    manual=hand
    running=true
    view_override=false
    zoom=0.
    closing=false
    gaze=0.
    pitch=0.
    walk=START
    speed=Vector3.ZERO
    facing=0.
    rig.reset(walk)
    _display()

# Playback sends the same intent as manual control to the fixed-step gait.
func _sequence(t:float)->Vector3:
    var moving:= (t>=.55 and t<5.1) or (t>=6.58 and t<10.13) or (t>=11.37 and t<14.52)
    var a:=.891*smoothstep(6.03,6.65,t)-1.056*smoothstep(8.59,9.09,t)+.165*smoothstep(10.86,11.37,t)
    return Vector3(0.,-1. if moving else 0.,a)

func _step(keys:Vector2,angle:float):
    ticks+=1
    elapsed=ticks*DT
    var prev:=walk
    rig.simulate(DT,keys,angle)
    walk=rig.position
    facing=rig.heading
    speed=(walk-prev)/DT
    travelled+=prev.distance_to(walk)

func _advance(keys:Vector2):
    if manual:_step(keys,gaze)
    else:
        var event:=_sequence(elapsed)
        if not view_override:gaze=event.z
        _step(Vector2(event.x,event.y),event.z)

func _switch(i:int):
    view=i
    _title()
    _display()

func _capture_mouse(enable:bool):
    captured=enable
    Input.mouse_mode=Input.MOUSE_MODE_CAPTURED if enable else Input.MOUSE_MODE_VISIBLE
    _title()

func _look(motion:Vector2):
    view_override=true
    pitch=clampf(pitch-motion.y*.00238,-.52,.33)
    gaze=wrapf(gaze+motion.x*.00282,-PI,PI)

func _input(event):
    if mode!="demo":return
    if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed and not captured:
        _capture_mouse(true)
        return
    if event is InputEventMouseMotion and captured and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
        _look(event.screen_relative)
        return
    if event is not InputEventKey or not event.pressed or event.echo:return
    match event.keycode:
        KEY_1:_switch(0)
        KEY_2:_switch(1)
        KEY_TAB:_switch(1-view)
        KEY_F1,KEY_F2,KEY_F3,KEY_F4:_light(event.keycode-KEY_F1)
        KEY_SPACE:running=not running
        KEY_T:slow=not slow
        KEY_V:closing=not closing
        KEY_H:interface.visible=not interface.visible
        KEY_R:_reset(false)
        KEY_HOME:
            pitch=0.
            gaze=facing
            view_override=true
        KEY_A,KEY_S,KEY_D,KEY_W,KEY_RIGHT,KEY_DOWN,KEY_UP,KEY_LEFT:
            manual=true
            running=true
        KEY_ESCAPE:
            if captured:_capture_mouse(false)
            else:get_tree().change_scene_to_file("res://showcase/start.tscn")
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
    if running:
        var x:=float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
        var y:=float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))-float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))
        if x or y:manual=true
        if not manual and elapsed>PERIOD+.5:_reset(false)
        accumulator+=minf(dt,.15)*(.35 if slow else 1.)
        while accumulator>=DT:
            _advance(Vector2(x,y))
            accumulator-=DT
    _display()
