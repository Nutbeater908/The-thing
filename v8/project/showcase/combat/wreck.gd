extends Node3D
# Seven free rigid bodies, constrained about the live axes at the instant of failure.
const ROOT:="Frame"
const T2_PREFIX:="foreman/"
const Mech=preload("wreck_linkage.gd")
var linkage:Mech
const PIECES:=["Frame","R_Link","R_Case","R_Foot","L_Link","L_Case","L_Foot"]
const MASSES:=[340.,68.,92.,46.,68.,92.,46.]
var bodies:Dictionary={}
var shapes:Dictionary={}
var joints:Array=[]
var surfaces:Array=[]
var bounds:=AABB()
var held:Dictionary={}
var hull:RigidBody3D
var armor
var frame:RigidBody3D:
    get:return hull
var _armor_frame:Node3D

func armor_frame()->Node3D:
    return _armor_frame

static func load_shapes()->Dictionary:
    var table:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://showcase/combat/hulls.json"))
    var cabin=preload("res://parts/catalog.tres").cabin
    var hull:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(cabin.hull_layout))
    if hull.has("wreck_points"):table["Welded"]=hull.wreck_points
    var out:Dictionary={}
    for key in table:
        for z in ([1.,-1.] if key.begins_with("R_") else [1.]):
            var v:=PackedVector3Array()
            for p in table[key]:v.append(Vector3(p[0],p[1],p[2]*z))
            var shape:=ConvexPolygonShape3D.new()
            shape.points=v
            shape.margin=.008
            out[key if z>0. else key.replace("R_","L_")]=shape
    # T2 left and right leg meshes have different bind poses. Never reflect
    # one side or replace the M1 entry in the shared range cache.
    var t2:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://showcase/combat/wreck_t2.json"))
    for key in t2:
        var sites:=PackedVector3Array()
        for p in t2[key]:sites.append(Vector3(p[0],p[1],p[2]))
        var shape:=ConvexPolygonShape3D.new()
        shape.points=sites
        shape.margin=.008
        out[T2_PREFIX+key]=shape
    return out

# Hip bearings remain with the chassis. Each telescopic pair locks at its current length.
static func group(piece:String)->String:
    match piece.get_slice("_",1):
        "KneeBarrel":return piece.left(2)+"Link"
        "Slide","KneeRod","AnkleBarrel":return piece.left(2)+"Case"
        "AnkleRod":return piece.left(2)+"Foot"
    return piece if piece in PIECES else ROOT

func setup(bot,mesh_shapes:Dictionary,hit:Dictionary,dir:Vector3):
    var steel:=PhysicsMaterial.new()
    steel.friction=.68
    steel.bounce=.025
    for i in PIECES.size():
        var key:String=PIECES[i]
        var bone:Node3D=bot.members[key]
        var body:=RigidBody3D.new()
        body.name=key
        body.mass=MASSES[i]
        body.physics_material_override=steel
        body.collision_layer=2
        body.collision_mask=3
        body.linear_damp=.2
        body.angular_damp=1.12
        body.continuous_cd=true
        body.transform=global_transform.affine_inverse()*bone.global_transform
        bodies[key]=body
    hull=bodies[ROOT]
    # The cabin and engine carry most of the mass above the hip. A long
    # barrel collider must not drag the hull's mass towards the muzzle.
    hull.center_of_mass_mode=RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
    var t2_host:bool=bot.has_method("t2_chassis") and bot.t2_chassis()
    _armor_frame=hull
    if t2_host:
        # Lock the cabin at its last bearing. The rigid body stays in saddle
        # space so hip hinges and the seven-body linkage do not change axes.
        _armor_frame=Node3D.new()
        _armor_frame.name="LockedCabin"
        hull.add_child(_armor_frame)
        _armor_frame.transform=bot.frame.global_transform.affine_inverse()*bot.armor_frame().global_transform
        hull.center_of_mass=_armor_frame.transform*Vector3(-.095,.51,.025)
    else:
        hull.center_of_mass=Vector3(-.16,.77,.16)
    # Inspect installed joints. A generation-I saddle can carry T2 legs on
    # either side and a T2 can retain either legacy leg.
    var fitted:={"R_":bot.members.has("R_KneeBarrel"),"L_":bot.members.has("L_KneeBarrel")}
    if fitted.R_ or fitted.L_:linkage=Mech.new()
    armor=bot.armor
    for s in bot.surfaces:
        # The actual weapon, mount and belt move with the hull in Guard.fall().
        if s.size()>3 and preload("piece_trace.gd").weapon_part(s[3]):continue
        var source:MeshInstance3D=s[0]
        var piece:String=ROOT if source.get_parent()==bot.frame else source.get_parent().name
        var body:RigidBody3D=bodies[group(piece)]
        var visual:=MeshInstance3D.new()
        visual.mesh=source.mesh
        visual.material_override=source.material_override
        visual.name=piece+"Shell"
        visual.transform=(global_transform*body.transform).affine_inverse()*source.global_transform
        body.add_child(visual)
        if source.has_meta("coat_applied"):
            visual.set_instance_shader_parameter("tt_coat",source.get_instance_shader_parameter("tt_coat"))
        if linkage:linkage.register(piece,source,visual)
        surfaces.append([visual,s[1],s[2],s[3] if s.size()>3 else source.get_meta("hit_piece",piece)])
        # The hull trim, optics and flexible hoses share their carrier's
        # physical shell. They still receive exact ray hits as separate meshes.
        if shapes.has(piece):continue
        var is_t2:bool=t2_host if piece in [ROOT,"Welded"] else fitted.get(piece.left(2),false)
        var id:=T2_PREFIX+piece if is_t2 and mesh_shapes.has(T2_PREFIX+piece) else piece
        if not mesh_shapes.has(id):continue
        var collider:=CollisionShape3D.new()
        collider.shape=mesh_shapes[id]
        # Mirroring is baked into the convex hull, never into the physics transform.
        var carrier:Transform3D=(global_transform*body.transform).affine_inverse()*source.get_parent().global_transform
        collider.transform=carrier.orthonormalized()
        if t2_host and piece.ends_with("_Bank"):
            # Short transverse adapter for a legacy leg on the deeper T2 bridge.
            var adapter:=ConvexPolygonShape3D.new()
            var points:PackedVector3Array=collider.shape.points
            for j in points.size():points[j]=points[j]*source.scale.abs()+source.position
            adapter.points=points
            adapter.margin=.008
            collider.shape=adapter
        body.add_child(collider)
        shapes[piece]=collider
        if piece.ends_with("Foot"):
            # Flat sole contact supports both ends under side loads.
            var sole:=CollisionShape3D.new()
            var pad:=BoxShape3D.new()
            pad.size=Vector3(1.399,.158,.759) if is_t2 else Vector3(1.39,.205,.643)
            sole.shape=pad
            sole.position=Vector3(.111,-.287,0.) if is_t2 else Vector3(.227,-.232,0.)
            body.add_child(sole)
    if linkage:linkage.bind(bot)
    var sample_dt:float=bot.sample_dt if "sample_dt" in bot else 0.
    for key in PIECES:
        var body:RigidBody3D=bodies[key]
        add_child(body)
        body.linear_velocity=bot.drive
        if sample_dt>0. and bot.previous_pose.has(key):
            var last:Transform3D=bot.previous_pose[key]
            var now:=body.global_transform
            var center:=Vector3(.03,.27,0.) if key==ROOT else (Vector3(-.3,-.24,0.) if key.ends_with("Link") else (Vector3(.13,-.62,0.) if key.ends_with("Case") else Vector3(.21,-.15,0.)))
            var rot:=(now.basis*last.basis.inverse()).orthonormalized().get_rotation_quaternion()
            if rot.w<0.:rot=-rot
            var omega:Vector3=rot.get_axis()*rot.get_angle()/sample_dt
            var velocity:Vector3=((now*center)-(last*center))/sample_dt
            body.linear_velocity=velocity.limit_length(8.)
            if omega.is_finite():body.angular_velocity=omega.limit_length(5.)
    for side in ["R_","L_"]:
        var thigh:RigidBody3D=bodies[side+"Link"]
        var shin:RigidBody3D=bodies[side+"Case"]
        var foot:RigidBody3D=bodies[side+"Foot"]
        hinge(hull,thigh,thigh.global_transform,-105.,76.)
        hinge(thigh,shin,shin.global_transform,-40.,96.)
        ankle(shin,foot,foot.global_transform)
    refresh()
    push(hit,dir,true)

# Keep the ankle's lateral articulation; a planted foot must roll as the body banks.
func ankle(a:RigidBody3D,b:RigidBody3D,axis:Transform3D):
    var joint:=ConeTwistJoint3D.new()
    joint.transform=global_transform.affine_inverse()*axis*Transform3D(Basis(Vector3.UP,-PI*.5),Vector3.ZERO)
    joint.exclude_nodes_from_collision=true
    joint.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN,deg_to_rad(32.))
    joint.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN,deg_to_rad(62.))
    add_child(joint)
    joint.node_a=joint.get_path_to(a)
    joint.node_b=joint.get_path_to(b)
    joints.append([a,b,a.to_local(axis.origin),b.to_local(axis.origin)])

func hinge(a:RigidBody3D,b:RigidBody3D,axis:Transform3D,lo:float,hi:float):
    var joint:=HingeJoint3D.new()
    joint.transform=global_transform.affine_inverse()*axis
    joint.exclude_nodes_from_collision=true
    joint.set_param(HingeJoint3D.PARAM_LIMIT_LOWER,deg_to_rad(lo))
    joint.set_param(HingeJoint3D.PARAM_LIMIT_UPPER,deg_to_rad(hi))
    joint.set_flag(HingeJoint3D.FLAG_USE_LIMIT,true)
    add_child(joint)
    joint.node_a=joint.get_path_to(a)
    joint.node_b=joint.get_path_to(b)
    joints.append([a,b,a.to_local(axis.origin),b.to_local(axis.origin)])
    
func push(hit:Dictionary,dir:Vector3,fatal:=false):
    var body:RigidBody3D=bodies[group(str(hit.get("piece",ROOT)))]
    var point:Vector3=hit.point
    # Distribute the load across the saddle; a hit to a light foot cannot launch it.
    var impulse:=dir*(840. if fatal else 94.)
    body.sleeping=false
    hull.sleeping=false
    if fatal:
        hull.apply_impulse(impulse*.7,(point-hull.global_position).limit_length(1.05))
    body.apply_impulse(impulse*(.3 if fatal else 1.),(point-body.global_position).limit_length(.88))

func refresh():
    if linkage:linkage.follow()
    bounds=AABB(hull.global_position,Vector3.ZERO)
    for s in surfaces:
        var ob:MeshInstance3D=s[0]
        bounds=bounds.merge(ob.global_transform*s[1])

func trace(start:Vector3,end:Vector3)->Dictionary:
    return preload("piece_trace.gd").cast(bounds,surfaces,start,end)

func pause_physics(value:bool):
    if value==(not held.is_empty()):return
    if value:
        for b in bodies.values():
            held[b]=[b.linear_velocity,b.angular_velocity,b.sleeping]
            var pose:Transform3D=b.global_transform
            b.freeze=true
            PhysicsServer3D.body_set_state(b.get_rid(),PhysicsServer3D.BODY_STATE_TRANSFORM,pose)
    else:
        for b in held:
            b.freeze=false
            b.linear_velocity=held[b][0]
            b.angular_velocity=held[b][1]
            b.sleeping=held[b][2]
        held.clear()

func retire():
    hide()
    for b in bodies.values():
        b.collision_layer=0
        b.collision_mask=0
    queue_free()
