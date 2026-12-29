extends RefCounted
## Adapts the moving, nested combat meshes to the six workshop sockets.
## The plate and the guns are children of the cab, not part of its pick hull.
const Fit=preload("../bay/fit.gd")
const Triangles=preload("../combat/rig_triangles.gd")
var _groups:Dictionary={}
var _slots:Dictionary={}
var _lit:=""
var _overlay:ShaderMaterial

class Surface:
    var body:MeshInstance3D
    var box:AABB
    var inverse:Transform3D
    var world:Transform3D
    var tree:TriangleMesh

    func _init(part:MeshInstance3D):
        body=part
        box=part.get_aabb()

class Group:
    var items:Array[Surface]=[]
    var frame:=-1
    var transform:Transform3D
    var bounds:AABB
    var moving:=false

func rebuild(station):
    highlight("")
    _groups.clear()
    station.nodes.clear()
    var rig=station.rig
    var nodes:Dictionary=station.nodes
    nodes.cab=rig.cabin
    nodes.bed=rig.frame
    for side in ["L","R"]:
        nodes[side]=rig.members[side+"_Mount"]
        if station.mounts.has(side):
            nodes[Fit.LEFT if side=="L" else Fit.RIGHT]=station.mounts[side]
    _slots.clear()
    for slot in nodes:
        var group:=Group.new()
        group.moving=slot in Fit.WEAPON_SLOTS
        _groups[nodes[slot]]=group
        _slots[slot]=group
    # Start shared, static acceleration structures before the first hover.
    # The helper excludes mutable meshes such as flexible hydraulic hoses.
    for part in rig.frame.find_children("*","MeshInstance3D",true,false):
        if not part.mesh:continue
        var root=part
        while not _groups.has(root):
            root=root.get_parent()
        var item:=Surface.new(part)
        var group:Group=_groups[root]
        group.items.append(item)
        if part.visible:Triangles.warm(part.mesh)
    if not _overlay:
        # Keep the coat and its per-instance uniforms intact, including the
        # shared metal used by both legs. No additional pass on unlit parts.
        var shader:=Shader.new()
        shader.code="""shader_type spatial;
render_mode unshaded,blend_add,cull_disabled,depth_draw_never;
void fragment() {
    float edge=pow(1.0-clamp(abs(dot(NORMAL,VIEW)),0.0,1.0),3.);
    ALBEDO=vec3(.86,.94,1.);
    ALPHA=.036+.245*edge;
}"""
        _overlay=ShaderMaterial.new()
        _overlay.shader=shader

func highlight(slot:String):
    if _lit==slot:return
    if _slots.has(_lit):
        for old in _slots[_lit].items:
            if is_instance_valid(old.body) and old.body.material_overlay==_overlay:
                old.body.material_overlay=null
    _lit=slot
    if not _slots.has(slot):return
    for item in _slots[slot].items:
        if is_instance_valid(item.body) and not item.body.material_overlay:
            item.body.material_overlay=_overlay

func bounds(node:Node3D)->AABB:
    var group:Group=_groups.get(node)
    if not group or not is_instance_valid(node):return AABB()
    # Recheck articulated stations at most once per frame during an arc test.
    # A stationary camera orbit does not invalidate any world-space boxes.
    var frame:=Engine.get_process_frames()
    if group.frame>=0 and group.transform==node.global_transform and (not group.moving or group.frame==frame):
        return group.bounds
    group.transform=node.global_transform
    group.frame=frame
    var result:=AABB()
    for item in group.items:
        if not item.body.is_visible_in_tree():continue
        item.world=item.body.global_transform
        if item.world.basis.determinant()==0.:continue
        item.inverse=item.world.affine_inverse()
        var box:=item.world*item.box
        result=result.merge(box) if result.has_surface() else box
    group.bounds=result
    return result

func pick(nodes:Dictionary,cam:Camera3D,pos:Vector2)->String:
    var src:=cam.project_ray_origin(pos)
    var dir:=cam.project_ray_normal(pos)
    var nearest:=cam.far*cam.far
    var key:=""
    for slot in nodes:
        var node:Node3D=nodes[slot]
        if not node or not _groups.has(node) or not node.is_visible_in_tree():continue
        var outer:=bounds(node)
        if not outer.has_point(src) and outer.intersects_ray(src,dir)==null:continue
        var group:Group=_groups[node]
        for item in group.items:
            if not item.body.is_visible_in_tree() or not (item.body.layers & cam.cull_mask):continue
            var local:=item.inverse*src
            var direction:=item.inverse.basis*dir
            if not item.box.has_point(local) and item.box.intersects_ray(local,direction)==null:continue
            if not item.tree:
                item.tree=Triangles.acquire(item.body.mesh)
                if not item.tree:continue
            var hit:=item.tree.intersect_ray(local,direction)
            if hit.is_empty():continue
            # Compare world-space distances across differently scaled and
            # mirrored parts. A large camera far plane needn't be transformed.
            var distance:=src.distance_squared_to(item.world*hit.position)
            if distance<nearest:
                nearest=distance
                key=slot
    return key
