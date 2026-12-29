extends RefCounted
## A failed ram keeps both pins on the simulated segments. Its sleeve can
## slide over the rod without introducing more bodies or solver constraints.
var ends:Dictionary={}
var hoses:Dictionary={}
var pairs:Array=[]
var pipes:Array=[]
var settled:=false

func register(piece:String,source:MeshInstance3D,visual:MeshInstance3D):
    if piece.ends_with("Barrel") or piece.ends_with("Rod"):
        ends[piece]=visual
    elif String(source.name).begins_with("Hose"):
        hoses[source.mesh]=visual

func bind(bot):
    for jack in bot._jacks:
        var sleeve=ends.get(jack[0].name)
        var piston=ends.get(jack[1].name)
        if sleeve and piston:pairs.append([sleeve,piston,jack[2]])
    for h in bot._hoses:
        var hose:MeshInstance3D=hoses.get(h[0])
        var pin:MeshInstance3D=ends.get(h[2].name)
        if not hose or not pin:continue
        # A replacement walker may reclaim the original dynamic mesh. Leave
        # its buffers intact; only a few hundred vertices are flexible.
        var mesh:=ArrayMesh.new()
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,hose.mesh.surface_get_arrays(0),[],{},Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE)
        hose.mesh=mesh
        hose.extra_cull_margin=.55
        pipes.append([hose,pin,h[3],h[4],h[5]])
    ends.clear()
    hoses.clear()

func follow():
    # Update once when the last segment comes to rest, even if the chassis
    # slept earlier. Long-lived wrecks need no further hose-buffer uploads.
    var idle:=true
    for pair in pairs:
        for i in 2:
            var carrier:RigidBody3D=pair[i].get_parent()
            if not (carrier.freeze or carrier.sleeping):
                idle=false
                break
        if not idle:break
    if idle and settled:return
    settled=idle
    for pair in pairs:
        var delta:Vector3=pair[1].global_position-pair[0].global_position
        if delta.is_zero_approx():continue
        var line:=delta.normalized()
        for i in 2:
            var cap:MeshInstance3D=pair[i]
            var local:Vector3=cap.get_parent().global_basis.transposed()*line
            cap.basis=Basis(Quaternion(pair[2],local.normalized()))
    for joint in pipes:
        var hose:MeshInstance3D=joint[0]
        var relative:Transform3D=hose.global_transform.affine_inverse()*joint[1].global_transform
        var rest:PackedVector3Array=joint[3]
        var positions:=rest.duplicate()
        for i in rest.size():
            positions[i]=rest[i].lerp(relative*(rest[i]+joint[2]),joint[4][i])
        hose.mesh.surface_update_vertex_region(0,0,positions.to_byte_array())
