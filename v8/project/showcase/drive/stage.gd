extends Node3D
## Shared by the range, the yard and each sortie. Keep all FX out of the
## walker hierarchy: the collision and cockpit passes enumerate its meshes.
const Observer=preload("observer.gd")
const MAX_PADS:=14
var cfg=preload("default.tres").duplicate()
var mixer=preload("mixer.gd").new()
var impacts=preload("../impact/response.gd").new()
var units:Array=[]
var world
var particles:=ArrayMesh.new()
var footprints:Array=[]
var glass:=ColorRect.new()
var pulse_age:=1.
var pulse_strength:=0.
var pulse_unit
var serial:=0
var notice:=Label.new()
var notice_time:=0.

static func install(site):
    var stage=new()
    stage.name="DriveFeedback"
    site.add_child(stage)

func _ready():
    world=get_parent()
    add_child(mixer)
    mixer.setup(world,cfg)
    add_child(impacts)
    impacts.setup(world)
    var layer:=CanvasLayer.new()
    layer.layer=3
    add_child(layer)
    layer.add_child(glass)
    glass.mouse_filter=Control.MOUSE_FILTER_IGNORE
    glass.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    glass.material=ShaderMaterial.new()
    glass.material.shader=preload("edge.gdshader")
    glass.hide()
    var top:=CanvasLayer.new()
    top.layer=9
    add_child(top)
    top.add_child(notice)
    notice.mouse_filter=Control.MOUSE_FILTER_IGNORE
    notice.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
    notice.grow_horizontal=Control.GROW_DIRECTION_BOTH
    notice.position.y=106.
    notice.add_theme_color_override("font_color",Color("f6d295"))
    notice.add_theme_color_override("font_outline_color",Color("111a1f"))
    notice.add_theme_constant_override("outline_size",6)
    notice.hide()
    # One draw per contact, including the dust lobes and tiny ballistic chips.
    var st:=SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    for i in 40:
        for uv in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
            st.set_uv(uv)
            st.set_uv2(Vector2(i,float(i>=21)))
            st.add_vertex(Vector3(uv.x-.5,uv.y-.5,0.))
    particles=st.commit()
    particles.custom_aabb=AABB(Vector3(-2.2,-.45,-2.),Vector3(4.4,1.6,4.))

func attach(rig):
    var obs=Observer.new(self,rig,serial)
    serial+=1
    units.append(obs)
    rig.tree_exiting.connect(_detach.bind(obs),CONNECT_ONE_SHOT)
    return obs

func _detach(obs):
    clear_unit(obs)
    units.erase(obs)

func clear_unit(obs):
    mixer.stop_unit(obs)
    if pulse_unit==obs:
        pulse_unit=null
        pulse_age=1.
        glass.hide()
    for mark in footprints:
        if mark.owner==obs:mark.mesh.hide()

func emit_sound(obs,clip:AudioStream,at:Vector3,level:float,foot:=-1):
    mixer.one_shot(obs,clip,at,level,foot)

func _pad(pilot:bool):
    for mark in footprints:
        if not mark.mesh.visible:return mark
    if footprints.size()>=MAX_PADS:
        if pilot:return footprints.reduce(func(a,b):return a if a.age>b.age else b)
        return null
    var node:=MeshInstance3D.new()
    node.mesh=particles
    node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var mat:=ShaderMaterial.new()
    mat.shader=preload("grit.gdshader")
    node.material_override=mat
    add_child(node)
    var item={"mesh":node,"mat":mat,"owner":null,"age":0.}
    footprints.append(item)
    return item

func touch(obs,pad:Transform3D,force:float,side:int):
    var pilot:bool=mixer.is_pilot(obs)
    if pilot and not world.cannon.field.zoom:
        pulse_age=0.
        pulse_strength=force
        pulse_unit=obs
        glass.material.set_shader_parameter("side",1. if side==0 else -1.)
    if not cfg.dust_enabled or cfg.dust_gain<=0.:return
    var d:float=world.cam.global_position.distance_to(pad.origin)
    if d>=cfg.dust_radius:return
    var mark=_pad(pilot)
    if not mark:return
    mark.owner=obs
    mark.mesh.global_transform=pad
    mark.age=0.
    var mat:ShaderMaterial=mark.mat
    mat.set_shader_parameter("age",0.)
    mat.set_shader_parameter("weight",force)
    mat.set_shader_parameter("gain",cfg.dust_gain*(1.-smoothstep(.62,1.,d/cfg.dust_radius)))
    mat.set_shader_parameter("seed",float((obs.count*43+obs.serial*13)%79))
    mat.set_shader_parameter("light",[1.,.73,.85,.36][world.weather] if obs.rig.is_yard else 1.)
    mark.mesh.show()

func toggle_space():
    mixer.switch_mode(not mixer.space.enabled)
    notice.text="F10    /    B   机体与环境声场" if mixer.space.enabled else "F10    /    A   原始混音"
    notice.show()
    notice_time=1.65

func _input(event):
    if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_F10:
        if world.captured and not mixer.suspended:
            toggle_space()
            get_viewport().set_input_as_handled()

func _process(dt:float):
    if notice_time>0.:
        notice_time-=dt
        if notice_time<=0.:notice.hide()
    var freeze:bool=world.get("paused")==true
    if not world.cannon.field.shared_roster:freeze=not world.cannon.enabled()
    if world.get("clearing") and not world.captured:freeze=true
    if world.get("inspect_ui") and world.inspect_ui.inspecting:freeze=true
    if world.get("op") and world.op.result!="" and not world.get("clearing"):freeze=true
    if world.cannon.field.outcome!="":freeze=true
    if not freeze:
        for u in units:u.idle_tick(dt)
    mixer.update(units,dt,freeze)
    impacts.tick(dt,freeze)
    if freeze:
        glass.hide()
        return
    for mark in footprints:
        if not mark.mesh.visible:continue
        mark.age+=dt
        if mark.age>=.5 or not cfg.dust_enabled:mark.mesh.hide()
        else:mark.mat.set_shader_parameter("age",mark.age)
    var gain:float=cfg.cockpit_response if world.view==1 else cfg.exterior_response
    if pulse_unit and pulse_age<.15 and mixer.is_pilot(pulse_unit) and not world.cannon.field.zoom and gain>0.:
        var k:=1.-smoothstep(.018,.15,pulse_age)
        glass.material.set_shader_parameter("amplitude",.13*k*gain*pulse_strength)
        glass.show()
    else:
        glass.hide()
    pulse_age+=dt
