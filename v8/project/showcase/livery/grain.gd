extends RefCounted
## The workshop, rolling mill and open-air proving ground use the same
## seamless enamel texture. Generate once per process, never per vehicle.
static var _grain:ImageTexture
static var _job:GrainTask

# Generate the same image while the deployment controls are loading.
# The texture and material are still created on the main thread.
class GrainTask extends RefCounted:
    var image:Image
    var id:=-1

    func build():
        var noise:=FastNoiseLite.new()
        noise.seed=326
        noise.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH
        noise.frequency=.026
        noise.fractal_octaves=6
        noise.fractal_gain=.56
        image=noise.get_seamless_image(512,512,false,false,.13)
        image.generate_mipmaps()
        join.call_deferred()

    func join():
        if id<0:return
        WorkerThreadPool.wait_for_task_completion(id)
        id=-1

static func warm():
    if _job or _grain:return
    _job=GrainTask.new()
    _job.id=WorkerThreadPool.add_task(_job.build,false,"Enamel finish")

static func texture()->ImageTexture:
    if not _grain:
        warm()
        _job.join()
        _grain=ImageTexture.create_from_image(_job.image)
        _job=null
    return _grain
