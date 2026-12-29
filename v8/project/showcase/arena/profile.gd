extends SubViewport
## Assemble the two actual garage configurations in a separate portrait stage.
## Keep only the snapshot; there are no preview actors in combat or ray tests.
const Trial=preload("../t2/trial.gd")
const Paint=preload("../livery/paint.gd")
const Wardrobe=preload("../livery/wardrobe.gd")

# Bounded to a few recent loadouts. Never retain actors or their viewport.
# A drum swap changes the ammo, not the appearance of the closed pod.
static var _portraits:Dictionary={}

static func muster(desk,formation:Array):
    var pending:={}
    for i in formation.size():
        var kit:Dictionary=formation[i]
        var paint=Wardrobe.read(desk.get_window(),kit.model)
        var key:=JSON.stringify([kit.model,kit.L,kit.R,Trial.Fit.slots(kit),kit.get("skin",""),paint])
        if _portraits.has(key):
            desk.portraits[i]=_portraits[key]
            continue
        if not pending.has(key):pending[key]=[]
        pending[key].append(i)
    if not desk.portraits.is_empty():desk.queue_redraw()
    for key in pending:
        var slots:Array=pending[key]
        var viewport=new()
        viewport.size=Vector2i(320,364)
        viewport.transparent_bg=true
        viewport.own_world_3d=true
        viewport.msaa_3d=Viewport.MSAA_2X
        viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
        desk.add_child(viewport)
        viewport._stage(desk,formation[slots[0]],slots,key)

func level(_p:Vector3)->float:return 0.
func tilt(_p:Vector3)->float:return 0.

func _stage(desk,kit:Dictionary,slots:Array,key:String):
    var rig=Trial.walker(kit.model,kit)
    rig.site=self
    add_child(rig)
    rig.cfg=Trial.resolve(kit).leg.mobility.duplicate()
    rig.reset(Vector3.ZERO)
    var paint=Wardrobe.read(get_window(),kit.model)
    # Portraits are immutable, just like fielded vehicles. They may briefly
    # coexist with the next scene while the viewport is being read back.
    var finishes:={}
    Paint.paint_walker(rig,paint,finishes)
    for side in ["L","R"]:
        var cfg=Trial.loaded(kit,side)
        if not cfg:continue
        var gun=cfg.runtime_copy()
        var mount=gun.assembly.instantiate()
        mount.setup(rig,1,gun,side)
        mount.pose(0.,0.,1.)
        Paint.paint_gun(mount,paint,side,finishes)
    var camera=Camera3D.new()
    add_child(camera)
    camera.projection=Camera3D.PROJECTION_ORTHOGONAL
    var eye:=Vector3(.72,.23,.86).normalized()
    camera.basis=Basis.looking_at(-eye,Vector3.UP)
    var bounds:=AABB()
    for mesh in rig.find_children("*","MeshInstance3D",true,false):
        if not mesh.is_visible_in_tree() or not mesh.mesh:continue
        preload("../combat/rig_triangles.gd").warm(mesh.mesh)
        var rect:AABB=Transform3D(camera.basis.inverse(),Vector3.ZERO)*mesh.global_transform*mesh.get_aabb()
        bounds=rect if not bounds.has_volume() else bounds.merge(rect)
    camera.position=camera.basis*bounds.get_center()+eye*14.
    camera.size=maxf(bounds.size.x*float(size.y)/size.x,bounds.size.y)*1.02
    camera.current=true
    for dir in [Vector3(7,11,4),Vector3(-5,5,-4)]:
        var sun:=DirectionalLight3D.new()
        add_child(sun)
        sun.basis=Basis.looking_at(-dir)
        sun.light_energy=.91 if dir.x>0 else .49
    var environment=Environment.new()
    environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color=Color("dde5f3")
    environment.ambient_light_energy=.48
    camera.environment=environment
    for i in 2:await RenderingServer.frame_post_draw
    var image:=get_texture().get_image()
    if image and not image.is_empty():
        var area:=image.get_used_rect().grow(2).intersection(Rect2i(Vector2i.ZERO,size))
        if area.has_area():
            image=image.get_region(area)
            image.fix_alpha_edges()
            image.generate_mipmaps()
            var photo:=ImageTexture.create_from_image(image)
            if _portraits.size()>=8:_portraits.erase(_portraits.keys()[0])
            _portraits[key]=photo
            for id in slots:desk.portraits[id]=photo
            desk.queue_redraw()
    render_target_update_mode=SubViewport.UPDATE_DISABLED
    queue_free()
