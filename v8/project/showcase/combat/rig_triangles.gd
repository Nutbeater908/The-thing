extends RefCounted
## The large cast shell takes noticeably longer to build than the other parts.
## Snapshot indexed faces on the render thread, then only build a private CPU
## triangle tree in the pool. No worker touches the scene, renderer or materials.
## The owning Mesh already lives in the shared part library.
const SLOT:=&"_tt_static_ray_tree"
const MIN_INDICES:=12000

class Pending extends RefCounted:
    var result:=TriangleMesh.new()
    var task:=-1

    func build(vertices:PackedVector3Array,indices:PackedInt32Array):
        var faces:=PackedVector3Array()
        faces.resize(indices.size())
        for i in indices.size():faces[i]=vertices[indices[i]]
        result.create_from_faces(faces)
        finish.call_deferred()

    func finish():
        if task<0:return
        WorkerThreadPool.wait_for_task_completion(task)
        task=-1

static func warm(mesh:Mesh):
    if not mesh is ArrayMesh or mesh.has_meta(SLOT) or mesh.get_surface_count()!=1:return
    if mesh.surface_get_primitive_type(0)!=Mesh.PRIMITIVE_TRIANGLES:return
    if mesh.surface_get_format(0)&Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE:return
    if mesh.surface_get_array_index_len(0)<MIN_INDICES:return
    var arrays:=mesh.surface_get_arrays(0)
    var job:=Pending.new()
    mesh.set_meta(SLOT,job)
    job.task=WorkerThreadPool.add_task(job.build.bind(arrays[Mesh.ARRAY_VERTEX],arrays[Mesh.ARRAY_INDEX]),false,"Walker hit mesh")

static func acquire(mesh:Mesh)->TriangleMesh:
    if mesh.has_meta(SLOT):
        var job:Pending=mesh.get_meta(SLOT)
        job.finish()
        return job.result
    return mesh.generate_triangle_mesh()

