extends Control
## The terrain camera and the plotted orders use the same orthographic projection.
## Horizontal coordinates are kilometres. +X east, +Y south, heights exaggerated.
const SIDE:=30.
const N:=180
const STEP:=SIDE/N
const ORIGIN:=Vector2(15,15)
const EYE_HEIGHT:=.38
const Relief=preload("atlas_relief.gdshader")
const Overlay=preload("atlas_overlay.gd")

var sector
var sim
var player:=Vector2(15,27)
var route:=PackedVector2Array()
var selected_site:=-1
var selected_point:=Vector2.INF
var selected_unit:=-1
var dispatch
var highlighted_job:=-1

func pick_job(local:Vector2)->int:
    return _overlay.pick_job(local)


var center:=ORIGIN
var zoom:=1.
var ppm:=1.
var tilt:=.6
var lift:=.8
var _samples:=PackedFloat32Array()
var _viewport:=SubViewport.new()
var _camera:=Camera3D.new()
var _surface:=TextureRect.new()
var _overlay:=Overlay.new()
var _control:=ImageTexture.new()
var _fingerprint:=-1
var _drag:=false
var _loaded:=false
var _terrain:MeshInstance3D
var table
var modeled:=false

func setup(world,simulation):
    sector=world
    sim=simulation
    if _loaded:
        refresh()
        return
    clip_contents=true
    mouse_filter=MOUSE_FILTER_STOP
    add_child(_viewport)
    _viewport.own_world_3d=true
    _viewport.transparent_bg=true
    _viewport.handle_input_locally=false
    _viewport.gui_disable_input=true
    _viewport.add_child(_camera)
    _camera.current=true
    _surface.mouse_filter=MOUSE_FILTER_IGNORE
    _surface.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
    _surface.texture=_viewport.get_texture()
    add_child(_surface)
    _surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(_overlay)
    _overlay.mouse_filter=MOUSE_FILTER_IGNORE
    _overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _sample_terrain()
    _build_mesh()
    _overlay.setup(self)
    _loaded=true
    resized.connect(_resize)
    get_viewport().size_changed.connect(_resize)
    _resize()
    refresh()
    if DisplayServer.get_name()!="headless" and get_window().get_meta("front_relief",true):
        toggle_relief()

func toggle_relief():
    if not _loaded:return
    if not table:
        var source=load("res://showcase/campaign/sandtable/table.gd")
        if not source or not source.can_instantiate():return
        table=source.new()
        _viewport.add_child(table)
    modeled=not modeled
    _terrain.visible=not modeled
    table.visible=modeled
    get_window().set_meta("front_relief",modeled)
    _resize()

func _sample_terrain():
    # Limit the north/south slope so every pointer on the relief has one ground position.
    var noise:=FastNoiseLite.new()
    noise.seed=2441
    noise.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH
    noise.fractal_octaves=4
    noise.frequency=.96
    _samples.resize((N+1)*(N+1))
    for x in N+1:
        for y in N+1:
            var p:=Vector2(x,y)*STEP
            var raw:=clampf(sector.height(p),0,1)
            var ridge:=noise.get_noise_2dv(p)
            var detail:=lerpf(.038,.34,raw)*ridge
            var h:=maxf(.01,1.26*raw+detail)
            var fade:=smoothstep(0.,1.8,minf(p.y,SIDE-p.y))
            _samples[y*(N+1)+x]=lerpf(EYE_HEIGHT,h,fade)
        for k in 2:
            var previous:=EYE_HEIGHT
            for i in N+1:
                var index:=(i if k==0 else N-i)*(N+1)+x
                previous=clampf(_samples[index],previous-STEP*.45,previous+STEP*.45)
                _samples[index]=previous

func _build_mesh():
    var vertices:=PackedVector3Array()
    var normals:=PackedVector3Array()
    var triangles:=PackedInt32Array()
    vertices.resize(_samples.size())
    normals.resize(_samples.size())
    triangles.resize(N*N*6)
    for y in N+1:
        for x in N+1:
            var i:=y*(N+1)+x
            vertices[i]=Vector3(x*STEP,_samples[i],y*STEP)
            var dx:=_samples[i-1 if x>0 else i]-_samples[i+1 if x<N else i]
            var dy:=_samples[i-N-1 if y>0 else i]-_samples[i+N+1 if y<N else i]
            normals[i]=Vector3(dx,STEP*2.,dy).normalized()
            if x==N or y==N:continue
            var j:=(y*N+x)*6
            triangles[j]=i
            triangles[j+1]=i+1
            triangles[j+2]=i+N+1
            triangles[j+3]=i+1
            triangles[j+4]=i+N+2
            triangles[j+5]=i+N+1
    var arrays:=[]
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX]=vertices
    arrays[Mesh.ARRAY_NORMAL]=normals
    arrays[Mesh.ARRAY_INDEX]=triangles
    var terrain:=MeshInstance3D.new()
    var geometry:=ArrayMesh.new()
    geometry.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
    var mat:=ShaderMaterial.new()
    mat.shader=Relief
    _control.set_image(Image.create(60,60,false,Image.FORMAT_R8))
    mat.set_shader_parameter("territory",_control)
    terrain.mesh=geometry
    terrain.material_override=mat
    _terrain=terrain
    _viewport.add_child(terrain)

func refresh():
    if not _loaded:return
    var key:=hash(sim.control)
    if key!=_fingerprint and sim.control.size()==3600:
        _fingerprint=key
        var bytes:=PackedByteArray()
        bytes.resize(3600)
        for i in bytes.size():bytes[i]=255 if sim.control[i]==1 else 0
        _control.update(Image.create_from_data(60,60,false,Image.FORMAT_R8,bytes))
        if modeled:_overlay.update_camera()
        else:_viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
    _overlay.layout()

func _resize():
    if size.x<4 or size.y<4:return
    var ratio:=get_screen_transform().get_scale().abs()
    var pixels:=(size*ratio).ceil().clamp(Vector2(64,64),Vector2(4096,4096))
    _viewport.size=Vector2i(pixels)
    tilt=clampf((size.y-35.)/maxf(1.,size.x-44.),.52,.86)
    if modeled:tilt=clampf(tilt,.60,.82)
    lift=sqrt(1.-tilt*tilt)
    _camera_update()

func _camera_update():
    if not _loaded or size.x<4 or size.y<4:return
    ppm=maxf(1.,minf((size.x-44.)/SIDE,(size.y-35.)/(SIDE*tilt)))*zoom
    var target:=Vector3(center.x,EYE_HEIGHT,center.y)
    _camera.set_orthogonal(size.y/ppm,.1,110.)
    _camera.position=target+Vector3(0.,tilt,lift)*45.
    _camera.look_at(target)
    _viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
    _overlay.update_camera()

func ground(p:Vector2)->float:
    if modeled:return maxf(.0,table.land.ground(p.x,p.y))
    if _samples.is_empty():return EYE_HEIGHT
    var v:=(p/STEP).clamp(Vector2.ZERO,Vector2(N,N))
    var x:=mini(int(v.x),N-1)
    var y:=mini(int(v.y),N-1)
    var i:=y*(N+1)+x
    var u:=v.x-x
    var w:=v.y-y
    if u+w<1.:
        return _samples[i]*(1.-u-w)+_samples[i+1]*u+_samples[i+N+1]*w
    return _samples[i+N+2]*(u+w-1.)+_samples[i+1]*(1.-w)+_samples[i+N+1]*(1.-u)

func project(p:Vector2)->Vector2:
    return size*.5+Vector2(p.x-center.x,(p.y-center.y)*tilt-(ground(p)-EYE_HEIGHT)*lift)*ppm

func unproject(local:Vector2)->Vector2:
    var x:=center.x+(local.x-size.x*.5)/ppm
    var low:=-30.
    var high:=60.
    if modeled:
        # The sculpted hills can occlude each other. Bracket the visible
        # (southern) intersection first, then refine it with the normal inverse.
        var plane:=center.y+(local.y-size.y*.5)/ppm/tilt
        high=plane+(5.-EYE_HEIGHT)*lift/tilt
        low=plane-EYE_HEIGHT*lift/tilt-.001
        var step:=(high-low)/240.
        for i in 240:
            var pos:=high-step
            if project(Vector2(x,pos)).y<=local.y:
                low=pos
                break
            high=pos
    for i in 21:
        var y:=(low+high)*.5
        if project(Vector2(x,y)).y<local.y:low=y
        else:high=y
    return Vector2(x,(low+high)*.5)

func pick_unit(local:Vector2)->int:
    return _overlay.pick_unit(local)

func pick_site(local:Vector2)->int:
    return _overlay.pick_site(local)

func focus(p:Vector2):
    if not _loaded:return
    center=Vector2(p.x,p.y-(ground(p)-EYE_HEIGHT)*lift/tilt)
    _camera_update()

func reset_view():
    center=ORIGIN
    zoom=1.
    _camera_update()

func _pan(dt:Vector2):
    center-=dt/Vector2(ppm,ppm*tilt)
    center=center.clamp(Vector2.ZERO,Vector2(SIDE,SIDE))
    _camera_update()

func zoom_at(local:Vector2,factor:float):
    var prev:=zoom
    zoom=clampf(zoom*factor,1.,10. if modeled else 4.5)
    if is_equal_approx(prev,zoom):return
    if zoom==1.:
        reset_view()
        return
    _pan((local-size*.5)*(prev/zoom-1.))

func _gui_input(event):
    if not _loaded:return
    if event is InputEventMouseButton:
        if event.button_index==MOUSE_BUTTON_MIDDLE:
            _drag=event.pressed
            accept_event()
        elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
            zoom_at(event.position,1.22 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1./1.22)
            accept_event()
    elif event is InputEventMouseMotion and _drag:
        _drag=(event.button_mask&MOUSE_BUTTON_MASK_MIDDLE)!=0
        if _drag:_pan(event.relative)
