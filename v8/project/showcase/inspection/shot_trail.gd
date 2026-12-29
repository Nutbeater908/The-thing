extends Node3D
# The paths live in the cabin's frame. The shader expands a strip toward
# the camera at render time, even if the user paused and orbited afterwards.
const Film=preload("../trace_optics/proof_scope.gd")
var live=Node3D.new()
var history=preload("trace_history.gd").new()
var result_color=Color.WHITE
var inbound=[]
var onward=[]
var head
var pulse
var contact
var plate_mesh:=QuadMesh.new()
var strands:Array=[]
var branches:Array=[]

func _init():
    name="ProtectionTrace"
    add_child(live)
    add_child(history)
    history.setup(plate_mesh)
    for path in [inbound,onward]:
        path.append(piece(60))
        path.append(piece(61))
    pulse=piece(63)
    contact=piece(64)
    head=piece(65)
    hide()

func piece(priority:int)->MeshInstance3D:
    var m:=MeshInstance3D.new()
    m.mesh=plate_mesh
    m.material_override=Film.plate(priority)
    m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    m.extra_cull_margin=.25
    live.add_child(m)
    return m

func ink(ob:MeshInstance3D,tile:int,span:float,opacity:float,color:=Color.WHITE):
    var mat:ShaderMaterial=ob.material_override
    mat.set_shader_parameter("frame",float(tile))
    mat.set_shader_parameter("pixels",span)
    mat.set_shader_parameter("pigment",Color(color,opacity))

func stroke(ob:MeshInstance3D,a:Vector3,b:Vector3,tile:int,span:float,opacity:float):
    var v:=b-a
    ob.visible=v.length_squared()>.00000001 and opacity>.001
    if not ob.visible:return
    var basis:=Basis(Quaternion(Vector3.UP,v.normalized()))
    ob.transform=Transform3D(basis*Basis.from_scale(Vector3(.04,v.length(),.04)),(a+b)*.5)
    ink(ob,tile,span,opacity)

func spark(ob:MeshInstance3D,point:Vector3,tile:int,span:float,opacity:float,color:=Color.WHITE,direction:=Vector3.RIGHT):
    ob.visible=opacity>.001
    if not ob.visible:return
    var axis:=Basis(Quaternion(Vector3.RIGHT,direction.normalized())) if direction.length_squared()>.0001 else Basis.IDENTITY
    ob.transform=Transform3D(axis.scaled(Vector3.ONE*.03),point)
    ink(ob,tile,span,opacity,color)

func record(trial,verdict):
    result_color=verdict
    history.record(trial,verdict)

func jet(hit:Dictionary,tip:Vector3,alpha:float):
    var a:Vector3=hit.entry
    var v:Vector3=tip-a
    var energy:=1.
    var used:=0
    for row in hit.jet.samples:
        var next:Vector3=row.point
        var stop:bool=(next-tip).dot(v)>=0.
        if stop:next=tip
        if not a.is_equal_approx(next):
            if used==strands.size():strands.append(piece(61))
            stroke(strands[used],a,next,Film.JET,10.+10.*energy,alpha*(.7+.3*energy))
            used+=1
            a=next
        if stop:break
        energy=row.remaining
    for i in range(used,strands.size()):strands[i].hide()

# A pool keeps paused scrubbing allocation-free. Show only the paths actually
# recorded by the solver, with the hit end keyed to the corresponding row.
func secondary(trial,alpha:float):
    var used:=0
    var start:float=trial.marks[1]
    if trial.elapsed>start:
        for f in trial.last.get("fragments",[]):
            var arrival:float=trial.arrivals.get(f.id,start+.19) if f.damaged else start+.19
            var phase:=clampf((trial.elapsed-start)/maxf(.001,arrival-start),0.,1.)
            if used==branches.size():branches.append(piece(62))
            var end:Vector3=f.start.lerp(f.end,phase)
            var width:=7. if f.kind=="blast" else 5.
            stroke(branches[used],f.start,end,Film.TRACER,width,alpha*(.89 if f.damaged else .34))
            used+=1
    for i in range(used,branches.size()):branches[i].hide()

func present(trial):
    live.visible=trial.showing() and trial.last.pen>0.
    history.present(live.visible and trial.cumulative)
    visible=live.visible or history.visible
    if not live.visible:return
    var hit:Dictionary=trial.last
    var t:float=trial.elapsed
    var progress:Vector3=trial.progress_point()
    var arrived:bool=t>=trial.marks[1]
    var alpha:=1. if trial.cumulative else clampf(trial.linger/.32,0.,1.)
    var flash:=maxf(0.,1.-(t-trial.marks[1])/.171) if arrived else 0.
    var bounce:bool=hit.result=="跳弹"
    var heat:=hit.has("jet")
    var blast:=hit.has("blast")
    var show_jet:=heat and arrived and hit.has("segment_end")
    stroke(inbound[1],trial.origin(),hit.entry if arrived else progress,Film.APPROACH,12.,alpha*(.68 if arrived else 1.))
    var tip:Vector3=progress if arrived else hit.entry
    stroke(onward[1],hit.entry,tip,Film.GLANCE if bounce else Film.TRACER,10.,0. if heat else alpha)
    if show_jet:jet(hit,progress,alpha)
    else:
        for strand in strands:strand.hide()
    secondary(trial,alpha)
    # Discrete flashes are keyed to the actual scrub cursor, never shader TIME.
    var v:Vector3=trial.end_point()-hit.entry
    spark(inbound[0],hit.entry,Film.SCAR,28.,alpha if arrived else 0.)
    spark(contact,hit.entry,Film.INDEX,16.,alpha if arrived else 0.,result_color)
    if blast:spark(pulse,hit.entry,Film.BLOOM,130.-flash*85.,flash)
    else:spark(pulse,hit.entry,Film.SPALL,74.-flash*28.,flash)
    var blink:=0.
    var center:Vector3=hit.entry
    if arrived and trial.seen>0:
        blink=maxf(0.,1.-(t-trial.marks[trial.seen+1])/.114)
        center=trial.rows[trial.seen-1].point
    spark(onward[0],center,Film.SPALL,39.,blink*.84)
    var moving:bool=not arrived or bounce or (not blast and hit.has("segment_end"))
    var power:=clampf((1.-t)/.09,0.,1.) if moving else 0.
    if heat and arrived:spark(head,progress,Film.GLINT,24.,power)
    else:spark(head,progress,Film.MISSILE if heat else Film.SHELL,44. if heat else 29.,power,Color.WHITE,v if arrived else hit.direction)
