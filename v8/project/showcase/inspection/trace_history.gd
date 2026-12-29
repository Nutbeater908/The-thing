extends Node3D
# In cabin metres. Only the latest shot needs animation. Older shots are
# instances in two shared meshes, even when there are hundreds of them.
const Film=preload("../trace_optics/proof_scope.gd")
var types:Array[Color]=[]
var stamps:Array[Color]=[]
var strokes:MultiMesh
var impacts:MultiMesh
var lines:Array[Transform3D]=[]
var tones:Array[Color]=[]
var points:Array[Transform3D]=[]
var colors:Array[Color]=[]
var prior_lines=0

func setup(plate):
    name="CumulativeTraces"
    strokes=batch(plate,54)
    impacts=batch(plate,56)

func batch(mesh,priority):
    var mm=MultiMesh.new()
    mm.transform_format=MultiMesh.TRANSFORM_3D
    mm.use_colors=true
    mm.use_custom_data=true
    mm.mesh=mesh
    var mat=Film.plate(priority,true)
    var instance=MultiMeshInstance3D.new()
    instance.multimesh=mm
    instance.extra_cull_margin=.25
    instance.material_override=mat
    instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(instance)
    return mm

# Increasing instance_count invalidates the buffer. Grow geometrically, and
# only repopulate earlier transforms when the allocation actually changes.
func append(mm,transforms,tints,frames,xf,tint,tile:int,pixels:float):
    var start=transforms.size()
    transforms.append(xf)
    tints.append(tint)
    frames.append(Color(tile/15.,pixels/64.,0.,1.))
    if mm.instance_count<transforms.size():
        mm.instance_count=maxi(16,mm.instance_count*2)
        mm.visible_instance_count=0
        start=0
    for i in range(start,transforms.size()):
        mm.set_instance_transform(i,transforms[i])
        mm.set_instance_color(i,tints[i])
        mm.set_instance_custom_data(i,frames[i])

func line(a,b,tile,pixels,opacity):
    var delta=b-a
    if delta.length_squared()<.00000001:return
    var basis=Basis(Quaternion(Vector3.UP,delta.normalized()))
    var xf=Transform3D(basis*Basis.from_scale(Vector3(.04,delta.length(),.04)),(a+b)*.5)
    append(strokes,lines,tones,types,xf,Color(1.,1.,1.,opacity),tile,pixels)

func record(trial,result_color):
    if not trial.cumulative or trial.last.pen<=0.:return
    prior_lines=lines.size()
    var p=trial.last.entry
    var tile:=Film.JET if trial.last.has("jet") else (Film.GLANCE if trial.last.result=="跳弹" else Film.TRACER)
    line(trial.origin(),p,Film.APPROACH,8.,.81)
    line(p,trial.end_point(),tile,12. if tile==Film.JET else 8.,.80)
    for f in trial.last.get("fragments",[]):
        line(f.start,f.end,Film.TRACER,4. if f.kind=="blast" else 3.,.63 if f.damaged else .22)
    append(impacts,points,colors,stamps,Transform3D(Basis.from_scale(Vector3.ONE*.03),p),result_color,Film.INDEX,15.)

func present(animated):
    # The moving head replaces only its own static trace during replay.
    var hide_latest=animated and not points.is_empty()
    var count=points.size()-int(hide_latest)
    visible=count>0
    if not points.is_empty():
        strokes.visible_instance_count=prior_lines if hide_latest else lines.size()
        impacts.visible_instance_count=count

func clear():
    points.clear()
    colors.clear()
    types.clear()
    stamps.clear()
    lines.clear()
    tones.clear()
    prior_lines=0
    strokes.instance_count=0
    impacts.instance_count=0
    hide()
