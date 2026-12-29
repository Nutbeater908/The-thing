extends Node3D
var cannon=preload("res://showcase/combat/fire_control.gd").new()
const Walker=preload("res://showcase/mill/walker.gd")
const Trial=preload("res://showcase/t2/trial.gd")
const Hud=preload("res://showcase/mill/hud.gd")
const R:=1.78
const DT:=1./120.
const Driver=preload("res://showcase/driver.gd")
var rig:Driver:
    get:
        if rig==null:rig=Walker.new()
        return rig
var cam:=Camera3D.new()
var sun:=DirectionalLight3D.new()
var env:=Environment.new()
var hud:=Hud.new()
var clay:=ShaderMaterial.new()
var paving:=ShaderMaterial.new()
var district_enabled:="--grey" not in OS.get_cmdline_user_args()
var area_extent:=Vector2(160.,176.)
var flat_site:=false
var solids:Array[AABB]=[]
var camera_bounds:Array[AABB]=[]
var ceilings:Array[AABB]=[]
var buckets:Dictionary={}
var data:Dictionary
var roofs:Node3D
var guide:=Node3D.new()
var gaze:=-PI*.5
var pitch:=-.19
var view:=0
var full_map:=false
var hidden:=false
var inspect_ui
var sandbox_panel
var cut:=false
var far_view:=false
var remain:=0.
var orbit:=.44
var zoom:=1.
var captured:=false
var look=preload("res://look.gd").new()
var debug:=false

func _ready():
    get_window().content_scale_size=Vector2i(1440,810)
    if Trial.equipped(get_window()):
        var outfit=Trial.selection(get_window())
        rig=Trial.walker(outfit.model,outfit)
    data=JSON.parse_string(FileAccess.get_file_as_string("res://showcase/mill/layout.json"))
    DisplayServer.window_set_title("THE THING   /   轧钢区    ·    装甲与内构   V8.1")
    _geometry()
    _lighting()
    preload("res://showcase/drive/stage.gd").install(self)
    rig.site=self
    add_child(rig)
    rig.select_gait(int(get_window().get_meta("gait_index",2)))
    for m in rig.inks:
        m.set_shader_parameter("weather",1)
        m.set_shader_parameter("proof",true)
    add_child(cam)
    cam.current=true
    add_child(hud)
    hud.world=self
    _warp(0)
    _capture(true)
    cannon.setup(self,false)
    if cannon.field.lab:
        view=1
        _warp(0)
        if Trial.equipped(get_window()):
            cannon.field.zoom=false
            cannon.switch_view(0)
            _frame()
            cannon.tick(0.,true)
    if cannon.field.duel:
        print("V8 READY mode=",("lab" if cannon.field.lab else ("duo" if cannon.field.duo else "live"))," front=",rig.armor.cfg.mm.front," slots=",rig.armor.slots.size())
    if cannon.field.duo:DisplayServer.window_set_title("THE THING   /   轧钢区    ·    双机挑战   V8.1")
    elif not cannon.field.duel:DisplayServer.window_set_title("THE THING   /   轧钢区    ·    训练场   V8.1")

    if cannon.field.duel and not "--self-test" in OS.get_cmdline_user_args():
        inspect_ui=preload("res://showcase/inspection/viewer.gd").new()
        inspect_ui.setup(self,false)
        sandbox_panel=preload('res://showcase/combat/sandbox_panel.gd').new()
        sandbox_panel.setup(self)
        DisplayServer.window_set_title("THE THING   /   轧钢区战斗沙盒 V8    ·    F7 生成靶机    F9 靶场控制")

        if Trial.equipped(get_window()):
            DisplayServer.window_set_title("THE THING   /   "+Trial.title(Trial.selection(get_window()))+"     ·     F5 返回试装台")
        if "--impact-lab" in OS.get_cmdline_user_args():
            var lab=preload("../impact/lab.gd").new()
            lab.name="ImpactLab"
            add_child(lab)

# Ramp surface. Both the body and each planted foot use these samples.
func level(p:Vector3)->float:
    if flat_site:return 0.
    if absf(p.x-132.)>6.1:return 0.
    return minf(clampf((p.z-24.)/22.,0.,1.),clampf((88.-p.z)/22.,0.,1.))*3.
func tilt(p:Vector3)->float:
    if flat_site:return 0.
    if absf(p.x-132.)>6.1:return 0.
    if p.z>24. and p.z<46.:return -atan(3./22.)
    if p.z>66. and p.z<88.:return atan(3./22.)
    return 0.

func _register(bb:AABB):
    var b:=bb.grow(R)
    solids.append(b)
    var j:=solids.size()-1
    for x in range(floori(b.position.x/8.),floori(b.end.x/8.)+1):
        for z in range(floori(b.position.z/8.),floori(b.end.z/8.)+1):
            var key:=Vector2i(x,z)
            if not buckets.has(key):buckets[key]=[]
            buckets[key].append(j)

# Sweep X and Z through expanded rectangles, preserving a tangential step.
func slide(a:Vector3,b:Vector3)->Vector3:
    var k:=Vector2i(floori(a.x/8.),floori(a.z/8.))
    var l:=Vector2i(floori(b.x/8.),floori(b.z/8.))
    var hits:Array=buckets.get(k,[])
    if l!=k:hits=hits+buckets.get(l,[])
    for i in hits:
        var wall:=solids[i]
        if a.z<=wall.position.z or a.z>=wall.end.z:continue
        if a.x<=wall.position.x:b.x=minf(b.x,wall.position.x)
        elif a.x>=wall.end.x:b.x=maxf(b.x,wall.end.x)
    for i in hits:
        var wall:=solids[i]
        if b.x<=wall.position.x or b.x>=wall.end.x:continue
        if a.z<=wall.position.z:b.z=minf(b.z,wall.position.z)
        elif a.z>=wall.end.z:b.z=maxf(b.z,wall.end.z)
    b.x=clampf(b.x,R,area_extent.x-R)
    b.z=clampf(b.z,R,area_extent.y-R)
    b.y=level(b)
    return b

func _geometry():
    clay.shader=load("res://showcase/mill/clay.gdshader")
    clay.set_shader_parameter("contact",load("res://showcase/mill/contact.png"))
    if not district_enabled:clay.set_shader_parameter("paving",load("res://showcase/mill/paving.png"))
    paving=clay.duplicate()
    paving.set_shader_parameter("terrain",true)
    var block:=BoxMesh.new()
    var tube:=CylinderMesh.new()
    tube.radial_segments=24
    tube.rings=1
    tube.height=1.
    var forms=[block.get_mesh_arrays(),tube.get_mesh_arrays()]
    var batches=[SurfaceTool.new(),SurfaceTool.new(),SurfaceTool.new()]
    for t in batches:t.begin(Mesh.PRIMITIVE_TRIANGLES)
    for o in data.objects:
        var kind:String=o[7]
        var color:String=o[6]
        if kind=="mark" or (kind=="floor" and color!="ground"):continue
        var size:=Vector3(o[2],o[5],o[3])
        var center:=Vector3(o[0],o[4]+size.y*.5,o[1])
        var bb:=AABB(center-size*.5,size)
        if kind in ["solid","tank","edge"]:_register(bb)
        if kind=="roof":ceilings.append(bb.grow(.26))
        if kind in ["solid","tank","over","deck","pipe","edge"]:
            if kind=="edge":bb.size.y=4.16
            camera_bounds.append(bb.grow(.32))
        var idx:=1 if kind=="roof" else 2 if kind=="floor" else 0
        var st:SurfaceTool=batches[idx]
        var arr:Array=forms[1 if kind in ["tank","ring","pipe"] else 0]
        var rgb:=Color.from_string(data.palette[color],Color.WHITE)
        var model:=Basis.from_scale(size)
        if kind=="pipe":model=Basis(Vector3.RIGHT,PI*.5)*Basis.from_scale(Vector3(o[2],o[3],o[2]))
        if kind in ["north","south"]:
            model.z.y=3. if kind=="south" else -3.
            center.y=0.
        var normal:=model.inverse().transposed()
        for i in ([] if kind=="edge" else arr[Mesh.ARRAY_INDEX]):
            var pos:Vector3=model*arr[Mesh.ARRAY_VERTEX][i]+center
            st.set_color(rgb)
            st.set_normal((normal*arr[Mesh.ARRAY_NORMAL][i]).normalized())
            st.add_vertex(pos)
        if kind=="edge":
            for q in [[24.,46.,0.,3.],[46.,66.,3.,3.],[66.,88.,3.,0.]]:
                for rail in [false,true]:
                    for i in forms[0][Mesh.ARRAY_INDEX]:
                        var pt:Vector3=forms[0][Mesh.ARRAY_VERTEX][i]
                        var f:=pt.z+.5
                        var y:=lerpf(q[2],q[3],f)
                        var pos:=Vector3(center.x+pt.x*(.27 if rail else .68),y+1.1+pt.y*.17 if rail else (y+.12)*(pt.y+.5),lerpf(q[0],q[1],f))
                        st.set_color(Color("db9a48") if rail else rgb)
                        st.set_normal(forms[0][Mesh.ARRAY_NORMAL][i])
                        st.add_vertex(pos)
    if district_enabled:_roller_surfaces(batches[0])
    for j in 3:
        var mesh:=MeshInstance3D.new()
        batches[j].index()
        mesh.mesh=batches[j].commit()
        mesh.material_override=paving if j==2 else clay
        mesh.name=["Structures","Removable_roofs","Ground"][j]
        add_child(mesh)
        cannon.field.surface(mesh)
        if j==1:roofs=mesh
    _routes()
    print("SITE ",solids.size()," solid bounds, ",camera_bounds.size()," camera bounds")

# Match the X-axis rollers in mill_district_v3/machinery.cjs. Model both
# shaft and working face so the nip stays open. No walk or camera bounds.
func _roller_surfaces(st:SurfaceTool):
    var roller:=CylinderMesh.new()
    roller.radial_segments=16
    roller.rings=0
    var axis:=Basis(Vector3.BACK,-PI*.5)
    for profile in [Vector2(7.06,.69),Vector2(6.,.72)]:
        roller.height=profile.x
        roller.top_radius=profile.y
        roller.bottom_radius=profile.y
        var arr:=roller.get_mesh_arrays()
        for z in [96.,62.]:
            for y in [2.83,4.66]:
                var center:=Vector3(80.,y,z)
                for i in arr[Mesh.ARRAY_INDEX]:
                    st.set_color(Color.WHITE)
                    st.set_normal(axis*arr[Mesh.ARRAY_NORMAL][i])
                    st.add_vertex(center+axis*arr[Mesh.ARRAY_VERTEX][i])

func _routes():
    add_child(guide)
    guide.visible=false
    for r in data.routes:
        for outline in [true,false]:_stripe(r,outline)

func _stripe(r:Dictionary,outline:bool):
    var st:=SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    for i in range(1,r.p.size()):
        var a:=Vector3(r.p[i-1][0],0.,r.p[i-1][1])
        var b:=Vector3(r.p[i][0],0.,r.p[i][1])
        var d:=(b-a).normalized().cross(Vector3.UP)*(.59 if outline else .375)
        var n:=ceili(a.distance_to(b)*2.)
        for j in n:
            if r.key=="X" and j%5>=3:continue
            var p:=a.lerp(b,float(j)/n)
            var q:=a.lerp(b,float(j+1)/n)
            p.y=level(p)+(.038 if outline else .074)
            q.y=level(q)+(.038 if outline else .074)
            for pt in [p-d,p+d,q+d,p-d,q+d,q-d]:st.add_vertex(pt)
    var mesh:=MeshInstance3D.new()
    mesh.mesh=st.commit()
    var m:=StandardMaterial3D.new()
    m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    m.cull_mode=BaseMaterial3D.CULL_DISABLED
    m.albedo_color=Color("34424b") if outline else Color.from_string(r.color,Color.WHITE)
    mesh.material_override=m
    mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    guide.add_child(mesh)

func _lighting():
    env.background_mode=Environment.BG_SKY
    var sky:=Sky.new()
    var mat:=ProceduralSkyMaterial.new()
    mat.sky_top_color=Color("6b869b")
    mat.sky_horizon_color=Color("e1e2db")
    mat.ground_horizon_color=Color("deded8")
    mat.ground_bottom_color=Color("929faa")
    mat.sun_angle_max=3.
    sky.sky_material=mat
    env.sky=sky
    env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color=Color("b8cadd")
    env.ambient_light_energy=.57
    env.fog_enabled=true
    env.fog_light_color=Color("c4cdd1")
    env.fog_density=.0035
    env.fog_sky_affect=.15
    cam.environment=env
    sun.light_color=Color("ffeed4")
    sun.light_energy=.47
    sun.rotation_degrees=Vector3(-42.,-36.,0.)
    sun.shadow_enabled=true
    sun.directional_shadow_max_distance=150.
    sun.directional_shadow_blend_splits=true
    sun.shadow_bias=.07
    sun.shadow_normal_bias=1.1
    add_child(sun)
    # Range and deployed combat share this visual layer. Geometry registration
    # above keeps its original meshes for ballistics, navigation and cameras.
    if district_enabled:
        var district=preload("res://showcase/mill/south/art.gd").new()
        add_child(district)
        district.install(self)

func _warp(i:int):
    look.reset()
    remain=0.
    var spot=data.spots[i]
    gaze=deg_to_rad(spot[2])
    pitch=-.0552 if get_window().get_meta("mobile_range",true) else -.08428
    if cannon.field.lab:
        view=1
        pitch=.0067 if "--ss11" in OS.get_cmdline_user_args() else .022
        if Trial.equipped(get_window()):pitch=.0067
    var p:=Vector3(spot[0],0.,spot[1])
    p.y=level(p)
    rig.reset(p,gaze)
    if cannon.field.lab and rig.has_method("t2_chassis"):
        var delta:Vector3=Trial.TARGET-rig.eyes
        pitch=atan2(delta.y+Trial.SIGHT_HEIGHT,Vector2(delta.x,delta.z).length())
    _frame()
    if cannon.is_inside_tree():cannon.reset()

func _frame():
    var p:=rig.position
    var bird:=view==2
    env.fog_enabled=not bird
    env.background_mode=Environment.BG_COLOR if bird else Environment.BG_SKY
    env.background_color=Color("212d36")
    sun.directional_shadow_max_distance=480. if bird else (215. if flat_site else (82. if district_enabled else 150.))
    roofs.visible=not cut
    for mat in [clay,paving]:
        mat.set_shader_parameter("foot",p)
        mat.set_shader_parameter("pad_l",rig.targets[0]-Vector3.UP*rig.ankle_height(0))
        mat.set_shader_parameter("pad_r",rig.targets[1]-Vector3.UP*rig.ankle_height(1))
    var scoped:bool=cannon.scope_power>0 and not bird
    if scoped:cannon.settle_scope()
    cam.set_cull_mask_value(3,view!=1 and not scoped)
    if bird:
        cam.set_orthogonal((552. if flat_site else 197.)*zoom,.8,1320. if flat_site else 680.)
        var at:=Vector3(area_extent.x*.5,2,area_extent.y*.5)
        cam.position=at+Vector3(sin(orbit)*153.,218.,cos(orbit)*153.)*(2.6 if flat_site else 1.)
        cam.look_at(at)
    else:
        var a:=Vector3(cos(gaze),0.,sin(gaze))
        var right:=Vector3(-a.z,0.,a.x)
        var f:=a*cos(pitch)+Vector3.UP*sin(pitch)
        var lens:=22. if cannon.field.zoom else (58. if view==0 else 68.)
        cam.set_perspective(cannon.scope_fov() if scoped else lens,.09 if scoped else .13,760. if flat_site else 420.)
        if scoped:
            # Both stations keep their own barrel solutions and obstruction tests.
            cam.position=rig.eyes
        elif view==0:
            var middle:=p+Vector3.UP*4.75+right*2.44
            if flat_site:
                # The offset shoulder can enter a wall before the camera arm.
                var axis:=p+Vector3.UP*4.75
                for wall in camera_bounds:
                    var crossing=wall.intersects_segment(axis,middle)
                    if crossing!=null:middle=axis+right*maxf(0.,axis.distance_to(crossing)-.12)
            var gap:=15.5 if far_view else 12.1
            if flat_site and f.y>.001:
                # Trace the real camera arm. Raising an underground endpoint
                # afterwards could put the camera inside the back of a wall.
                gap=minf(gap,(middle.y-.7)/f.y)
            var eye:=middle-f*gap
            for bb in (camera_bounds if cut else camera_bounds+ceilings):
                if not bb.has_point(middle):
                    var hit=bb.intersects_segment(middle,eye)
                    if hit!=null:gap=minf(gap,middle.distance_to(hit)-.06)
            if gap<2.8:
                cam.set_cull_mask_value(3,false)
                cam.position=p+Vector3.UP*3.38
            else:
                cam.position=middle-f*gap
                cam.position.y=maxf(cam.position.y,level(cam.position)+.7)
        elif rig.has_method("t2_chassis"):
            # T2 already supplies a stabilised exterior eye. The legacy
            # M1 setback would move it behind the new upper glass.
            cam.position=rig.eyes
        else:
            var offset:=rig.eyes-p
            cam.position=p+Vector3.UP*offset.y+Vector3(offset.x,0.,offset.z)*.82
        cam.look_at(cam.position+f)
    hud.visible=full_map or (view==2 and not hidden)
    if hud.visible:hud.queue_redraw()

func _capture(v:bool):
    if not v:
        if cannon.scope_power:cannon.set_scope(0)
        look.release(self)
        cannon.cancel()
    captured=v
    if sandbox_panel:sandbox_panel.sync_state()
    if "--audit" in OS.get_cmdline_user_args() or "--self-test" in OS.get_cmdline_user_args():return
    Input.mouse_mode=Input.MOUSE_MODE_CAPTURED if v else Input.MOUSE_MODE_VISIBLE

func _input(e:InputEvent):
    if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_F12 and cannon.field.lab:
        _capture(false)
        get_tree().change_scene_to_file(Trial.BAY)
        return
    if sandbox_panel and sandbox_panel.handle(e):return
    if inspect_ui and inspect_ui.handle(e):return
    if cannon.sight_input(e):return
    if e is InputEventMouseMotion and captured and not full_map:
        if view==2:orbit-=e.screen_relative.x*.004
        else:
            look.mouse(self,cannon.sight_motion(e.screen_relative))
    if e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
        cannon.trigger(e.pressed,e.button_index)
    if e is InputEventMouseButton and e.pressed:
        if e.button_index==MOUSE_BUTTON_LEFT:_capture(true)
        if view==2:
            if e.button_index==MOUSE_BUTTON_WHEEL_UP:zoom=maxf(.51,zoom-.075)
            if e.button_index==MOUSE_BUTTON_WHEEL_DOWN:zoom=minf(1.8,zoom+.075)
    if e is InputEventKey and e.keycode==KEY_C and not e.echo:
        if e.pressed and captured and not full_map and view!=2:look.hold(self)
        elif not e.pressed:look.release(self)
    if not (e is InputEventKey and e.pressed and not e.echo):return
    if cannon.field.duel and e.keycode in [KEY_F,KEY_G,KEY_O,KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7]:return
    match e.keycode:
        KEY_F1,KEY_F2,KEY_F3,KEY_F4,KEY_X:
            if captured and not full_map:
                cannon.field.change_test(e.keycode)
                if inspect_ui:cannon.field.xray=inspect_ui.mode==2
        KEY_SPACE:
            if not full_map:_capture(not captured)
        KEY_Q,KEY_E:
            rig.select_gait(posmod(rig.gait_index+(1 if e.keycode==KEY_E else -1),3))
        KEY_ESCAPE:
            if full_map:full_map=false
            elif captured:_capture(false)
            elif get_window().has_meta("sandbox_from_title"):
                get_window().remove_meta("sandbox_from_title")
                get_tree().change_scene_to_file("res://showcase/career/start.tscn")
            else:get_tree().quit()
        KEY_T:cannon.field.toggle()
        KEY_F8:cannon.toggle_instruments()
        KEY_J:debug=not debug
        KEY_F6:
            if Trial.equipped(get_window()):inspect_ui.change_site()
            else:get_tree().change_scene_to_file("res://showcase/yard/yard.tscn")
        KEY_R:
            _capture(true)
            view=mini(view,1)
            full_map=false
            _warp(0)
        KEY_M:full_map=not full_map
        KEY_H:hidden=not hidden
        KEY_TAB:
            full_map=false
            cannon.switch_view(1 if view==0 else 0)
        KEY_O:
            full_map=false
            view=0 if view==2 else 2
        KEY_V:far_view=not far_view
        KEY_G:guide.visible=not guide.visible
        KEY_F:cut=not cut
        KEY_HOME:
            look.reset()
            gaze=rig.cabin_heading()
            orbit=.44
            zoom=1.
            pitch=-.0552 if get_window().get_meta("mobile_range",true) else -.08428
        KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7:
            full_map=false
            view=mini(view,1)
            _warp(e.keycode-KEY_1)

func _notification(what):
    if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and not cannon.field.shared_roster:_capture(false)

func advance(dt:float,axes:Vector2):
    if cannon.field.outcome!="":return
    remain+=minf(.25,dt)
    while remain+1e-9>=DT:
        remain-=DT
        look.tick(self,DT,axes,remain+1e-9<DT)

func _process(dt:float):
    if inspect_ui and inspect_ui.inspecting:return
    if captured and not full_map and view!=2:
        advance(dt,look.axes())
    _frame()
    cannon.tick(dt)
