extends Node3D
# Rigid mechanical hierarchy. All pivot points come from the neutral C assembly.
const LegKit=preload("res://showcase/t2/leg_kit.gd")
var _t2_leg:=[false,false]
var _ankles:=[Vector3.ZERO,Vector3.ZERO]
var _footprints:=[PackedVector3Array(),PackedVector3Array()]
var sole_points:=PackedVector3Array()
var _hoses:Array=[]
var _jacks:Array=[]
var _unposed_time:=0.
var _lit_count:=-1
var _last_sunlight:=-1.
const BASE:="res://showcase/walker/"
const ID:=["Mount","Bank","Link","Case","Slide","Foot"]
# Only the mesh buffers are shared. Each machine has its own joints and foot contacts.
var chassis_source
var separation:Callable
var cabin:=Node3D.new()
var frame:=Node3D.new()
var steel:=ShaderMaterial.new()
var links:=ShaderMaterial.new()
var inks:Array[ShaderMaterial]=[]
var model_scale:=1.
var plant:=Vector4.ZERO
var tracks:=Vector2.ZERO
var shoe_axes:=Vector4.ZERO
var anchor:Vector3
var eyes:Vector3
var pieces:Dictionary={}
var pivot:Dictionary={}
var members:Dictionary={}
var standing:float
var axis:Vector3
var height:=0.
var neutral_ankle:Vector3
var seat_y:=0.
var targets:=[Vector3.ZERO,Vector3.ZERO]
var angles:=[0.,0.]
var lifts:=[0.,0.]
var tips:=[0.,0.]
var strokes:=[0.,0.]
var errors:=[0.,0.]
var bobs:=[0.,0.]
var swivel:=[0.,0.]
var shift:=0.
var heave:=0.
var cab_pitch:=0.
var moving:=-1
var step_from:=Vector3.ZERO
var step_to:=Vector3.ZERO
var from_yaw:=0.
var to_yaw:=0.
var swing:=0.
var swing_time:=.46
var next_foot:=1
var delay:=0.
var step_scale:=1.
var drive:=Vector3.ZERO
var turn_rate:=0.
var armor # Optional. Legacy plate range leaves this unset.
var heading:=0.
# Body, stance and IK always use heading. Only a chassis with a live bearing
# can move its armoured upper body independently of the saddle.
const RingDrive=preload("res://showcase/t2/ring_drive.gd")
var bearing:RingDrive

func cabin_heading()->float:
    return bearing.azimuth if bearing else heading

func armor_frame()->Node3D:
    return cabin if bearing else frame
var compress:=0.
var press_rate:=0.
var nod_rate:=0.
var inertia:=0.
var pitch_velocity:=0.
var last_power:=0.
var contact:=9.
var step_count:=0
var feedback
var effort:=0.
var stopped:=true
var spin:=[0.,0.]
var bank_error:=[0.,0.]
var site:Node
const Catalog=preload("res://parts/catalog.tres")
const DriveProfile=preload("res://parts/definitions/mobility_profile.gd")
var cfg:DriveProfile=Catalog.combat_leg.mobility
var reach_drop:=0.
var roll:=0.
var is_yard:=false
const SPRING:=19.0
const Gaits=preload("res://showcase/gaits.gd")
var gait_index:=0
var active_step:=0
var brake_axis:=Vector3.ZERO
var last_goal:=0.
var follow_rate:=0.
var arc_rate:=0.
var tick_residual:=0.
var cadence:=0.
var intervals:Array[float]=[]
var since_touch:=0.
var has_touch:=false

func select_gait(index:int):
    gait_index=clampi(index,0,2)
    get_window().set_meta("gait_index",gait_index)
    if moving<0:active_step=gait_index
    tick_residual=0.
    clear_meter()

func clear_meter():
    intervals.clear()
    cadence=0.
    has_touch=false
    since_touch=0.

func gait_label()->String:
    var rate:="%.2f 步/秒"%cadence if cadence>0. else "— 步/秒"
    if active_step!=gait_index:rate="落脚后切换"
    return "Q  ‹    %s    ›  E      %s"%[Gaits.NAMES[gait_index],rate]

func record_touch():
    if has_touch and since_touch>.05 and since_touch<.65:
        intervals.append(since_touch)
        if intervals.size()>6:intervals.pop_front()
        cadence=float(intervals.size())/float(intervals.reduce(func(a,b):return a+b,0.))
    has_touch=true
    since_touch=0.

func vec(a)->Vector3:
    return Vector3(a[0],a[1],a[2])

func _ready():
    _assemble(false)

func ankle_height(i:int)->float:
    return _ankles[i].y

func _assemble(t2_host:bool):
    frame.name="Saddle"
    add_child(frame)
    if t2_host:
        bearing=RingDrive.new()
        frame.add_child(cabin)
        cabin.name="Welded"
        steel.shader=load("res://showcase/yard/cabin.gdshader" if is_yard else "res://showcase/mill/cabin.gdshader")
        steel.set_shader_parameter("use_welded_atlas",false)
        inks.append(steel)
    else:
        _load_cabin()
    links=steel.duplicate()
    links.set_shader_parameter("undercarriage",true)
    inks.append(links)
    LegKit.install(self,t2_host)
    var stage=site.get_node_or_null("DriveFeedback") if site is Node else null
    if stage:feedback=stage.attach(self)

func _process(_dt:float):
    # Hoses update once per rendered frame rather than at each 120 Hz IK substep.
    if _hoses.is_empty() or not is_visible_in_tree():return
    for h in _hoses:
        var to_pin:Transform3D=h[1].global_transform.affine_inverse()*h[2].global_transform
        var rest:PackedVector3Array=h[4]
        var moved:=rest.duplicate()
        for i in rest.size():
            moved[i]=rest[i].lerp(to_pin*(rest[i]+h[3]),h[5][i])
        h[0].surface_update_vertex_region(0,0,moved.to_byte_array())

# Deployed actors, portrait rigs and subsequent visits to the garage share
# only the rigid geometry. Materials, node layers and transforms are per rig.
static var _cast_hulls:Dictionary={}
static var _occlusion:ImageTexture

func _load_cabin():
    frame.add_child(cabin)
    cabin.name="Welded"
    if chassis_source:
        model_scale=chassis_source.model_scale
        cabin.position=chassis_source.cabin.position
        steel=chassis_source.steel.duplicate()
        inks.append(steel)
        for original in chassis_source.cabin.get_children():
            if not original is MeshInstance3D:continue
            var shell:=MeshInstance3D.new()
            shell.name=original.name
            shell.mesh=original.mesh
            shell.transform=original.transform
            shell.material_override=steel
            cabin.add_child(shell)
        return
    var path:String=Catalog.cabin.hull_layout
    if not _cast_hulls.has(path):_cast_hulls[path]=_read_hull(path)
    var meta:Dictionary=_cast_hulls[path]
    model_scale=float(meta.scale)
    var origin:=vec(meta.pivot_blender)
    cabin.position=Vector3(-origin.x,origin.z,0)*float(meta.scale)
    steel.shader=load("res://showcase/yard/cabin.gdshader" if is_yard else "res://showcase/mill/cabin.gdshader")
    steel.set_shader_parameter("use_welded_atlas",Catalog.cabin.use_welded_atlas)
    if not _occlusion:
        var atlas:=Image.create_from_data(768,480,false,Image.FORMAT_RGBA8,FileAccess.get_file_as_bytes(BASE+"occlusion.bin"))
        atlas.generate_mipmaps()
        _occlusion=ImageTexture.create_from_image(atlas)
    steel.set_shader_parameter("details",_occlusion)
    inks.append(steel)
    for i in meta.meshes.size():
        var ob:=MeshInstance3D.new()
        ob.name="Hull" if i==0 else "Inside ring"
        ob.layers=4
        ob.mesh=meta.meshes[i]
        ob.material_override=steel
        cabin.add_child(ob)

static func _read_hull(path:String)->Dictionary:
    var data:=FileAccess.open(path.get_basename()+".bin",FileAccess.READ)
    var meta:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
    meta.meshes=[]
    for batch in meta.batches:
        var nv:=int(batch[0])
        var ni:=int(batch[1])
        var arrays:=[]
        arrays.resize(Mesh.ARRAY_MAX)
        arrays[Mesh.ARRAY_VERTEX]=data.get_buffer(nv*12).to_vector3_array()
        arrays[Mesh.ARRAY_NORMAL]=data.get_buffer(nv*12).to_vector3_array()
        arrays[Mesh.ARRAY_TEX_UV]=data.get_buffer(nv*8).to_vector2_array()
        arrays[Mesh.ARRAY_COLOR]=data.get_buffer(nv*16).to_color_array()
        arrays[Mesh.ARRAY_INDEX]=data.get_buffer(ni*4).to_int32_array()
        var g:=ArrayMesh.new()
        g.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
        meta.meshes.append(g)
    assert(data.get_position()==data.get_length())
    return meta




# Coordinates are forward/up/starboard. Solve the transverse hip bank first.
# The sliding axis is offset from the knee, so its effect on reach is a vector.
func solve(i:int):
    if _t2_leg[i]:
        _solve_t2(i)
        return
    var s:String="R_" if i==0 else "L_"
    var table:Node3D=members[s+"Mount"]
    var bank:Node3D=members[s+"Bank"]
    var upper:Node3D=members[s+"Link"]
    var barrel:Node3D=members[s+"Case"]
    var slider:Node3D=members[s+"Slide"]
    var pad:Node3D=members[s+"Foot"]
    var goal:Vector3=targets[i]+Vector3.UP*lifts[i]
    var sole:=Basis(Vector3.UP,-angles[i])*Basis(Vector3.BACK,tips[i])
    # Support a rigid sole across a ramp seam. Fit a chord to the fore/aft
    # footprint on world Z, then lift it enough to clear the convex break.
    var extent:=absf(sole.x.z)*.745+absf(sole.z.z)*.344
    var center:=goal+sole.x*.234
    var back:float=site.level(center-Vector3.BACK*extent)
    var rise:float=site.level(center+Vector3.BACK*extent)-back
    sole=Basis(Vector3.RIGHT,-atan2(rise,2.*extent))*sole
    var support:=back+ankle_height(i)
    if rise!=0. or tips[i]!=0. or site.level(center)!=back:
        # Only solid pads can support the foot at a break in the ramp.
        support=-INF
        for p in _footprints[i]:
            var tip:Vector3=sole*p
            support=maxf(support,site.level(goal+tip)-tip.y)
    goal.y=maxf(support,goal.y) if lifts[i]>.0 else support
    # Yaw belongs to the bearing above the hip. Both ankle cheeks stay with the leg.
    var tangent:=frame.global_basis.transposed()*Vector3.RIGHT.rotated(Vector3.UP,-angles[i])
    spin[i]=clampf(atan2(tangent.z,tangent.x),-deg_to_rad(cfg.hip_limit_deg),deg_to_rad(cfg.hip_limit_deg))
    table.rotation.y=-spin[i]
    var rel:Vector3=table.to_local(goal)-bank.position
    var zoff:float=upper.position.z
    var ang:float=asin(clampf(zoff/maxf(.01,Vector2(rel.y,rel.z).length()),-.99,.99))-atan2(rel.z,-rel.y)
    bank.rotation=Vector3(ang,0.,0.)
    var v:Vector3=bank.basis.transposed()*rel-upper.position
    var delta:=Vector2(v.x,v.y)
    var rest:Vector3=pivot[s+"Slide"]-pivot[s+"Case"]
    var t:float=lifts[i]/.273
    var stroke:=clampf(.46*(delta.length()-1.94)-.051*t-.016*bobs[i],-.131,.124)
    var bone:=Vector2(barrel.position.x,barrel.position.y)
    # Minimum travel required when stretching to an extreme foothold.
    var long:=delta.length()-bone.length()+.018
    var proj:float=-rest.dot(axis)
    var need:float=sqrt(maxf(0.,long*long-rest.length_squared()+proj*proj))-proj
    stroke=maxf(stroke,minf(need,.177))
    var vector:=rest-axis*stroke
    slider.position=vector
    var lower:=Vector2(vector.x,vector.y)
    var d:=maxf(.0001,delta.length())
    var cosine:float=(bone.length_squared()+d*d-lower.length_squared())/(2.*d*bone.length())
    var angle:=delta.angle()-acos(clampf(cosine,-1.,1.))
    var thigh:=angle-bone.angle()
    var shank:float=(delta-bone.rotated(thigh)).angle()-lower.angle()
    upper.rotation=Vector3(0,0,thigh)
    barrel.rotation=Vector3(0,0,shank-thigh)
    pad.global_basis=sole
    bank_error[i]=acos(clampf(pad.global_basis.z.dot(slider.global_basis.z),-1.,1.))
    strokes[i]=stroke
    errors[i]=pad.global_position.distance_to(goal)
    swivel[i]=ang
    var toe:Vector3=pad.to_global(Vector3(.255,-ankle_height(i),0.))
    plant[i*2]=toe.x
    plant[i*2+1]=1.-smoothstep(.0,.238,lifts[i])
    tracks[i]=toe.z
    shoe_axes[i*2]=pad.global_basis.x.x
    shoe_axes[i*2+1]=pad.global_basis.x.z

func _solve_t2(i:int):
    var s:String="R_" if i==0 else "L_"
    var table:Node3D=members[s+"Mount"]
    var bank:Node3D=members[s+"Bank"]
    var upper:Node3D=members[s+"Link"]
    var lower:Node3D=members[s+"Case"]
    var slide:Node3D=members[s+"Slide"]
    var foot:Node3D=members[s+"Foot"]
    var goal:Vector3=targets[i]+Vector3.UP*lifts[i]
    var sole:=Basis(Vector3.UP,-angles[i])*Basis(Vector3.BACK,tips[i])
    var extent:=maxf(.01,absf(sole.x.z)*.7235+absf(sole.z.z)*.4035)
    var rise:float=site.level(goal+Vector3.BACK*extent)-site.level(goal-Vector3.BACK*extent)
    sole=Basis(Vector3.RIGHT,-atan2(rise,2.*extent))*sole
    var support:=-INF
    for p in _footprints[i]:
        var tip:Vector3=sole*p
        support=maxf(support,site.level(goal+tip)-tip.y)
    goal.y=maxf(support,goal.y) if lifts[i]>.0 else support
    var tangent:=frame.global_basis.transposed()*Vector3.RIGHT.rotated(Vector3.UP,-angles[i])
    spin[i]=clampf(atan2(tangent.z,tangent.x),-deg_to_rad(cfg.hip_limit_deg),deg_to_rad(cfg.hip_limit_deg))
    table.basis=Basis(Vector3.UP,-spin[i])
    var rel:Vector3=table.global_basis.transposed()*(goal-table.global_position)
    var lateral:float=upper.position.z
    var ang:=asin(clampf(lateral/maxf(.01,Vector2(rel.y,rel.z).length()),-.99,.99))-atan2(rel.z,-rel.y)
    bank.basis=Basis(Vector3.RIGHT,ang)
    var v:=bank.basis.transposed()*rel-upper.position
    var delta:=Vector2(v.x,v.y)
    var arm:=Vector2(lower.position.x,lower.position.y)
    var rest:Vector3=pivot[s+"Slide"]-pivot[s+"Case"]
    var d:=maxf(delta.length(),.0001)
    var stroke:=clampf(.46*(d-1.943)-.17*lifts[i]-.016*bobs[i],-.131,.124)
    var reach:=maxf(d-arm.length()+.018,rest.length()+stroke)
    slide.position=rest.normalized()*reach
    var cosine:float=(arm.length_squared()+d*d-reach*reach)/(2.*d*arm.length())
    var thigh:=delta.angle()-acos(clampf(cosine,-1.,1.))-arm.angle()
    var shank:float=(delta-arm.rotated(thigh)).angle()-Vector2(rest.x,rest.y).angle()
    upper.basis=Basis(Vector3.BACK,thigh)
    lower.basis=Basis(Vector3.BACK,shank-thigh)
    # Setting global_basis also converts the origin back through the parent.
    # Leave the local ankle pin fixed to avoid accumulated origin drift.
    foot.basis=slide.global_basis.transposed()*sole
    bank_error[i]=acos(clampf(foot.global_basis.z.dot(slide.global_basis.z),-1.,1.))
    strokes[i]=reach-rest.length()
    errors[i]=foot.global_position.distance_to(goal)
    swivel[i]=ang
    var toe:=foot.to_global(Vector3(.027,-ankle_height(i),0.))
    plant[i*2]=toe.x
    plant[i*2+1]=1.-smoothstep(.0,.238,lifts[i])
    tracks[i]=toe.z
    shoe_axes[i*2]=foot.global_basis.x.x
    shoe_axes[i*2+1]=foot.global_basis.x.z

func pose(location:Vector3,yaw:float):
    position=location
    rotation.y=-yaw
    height=standing+heave
    frame.position=Vector3(inertia,height,shift)
    frame.basis=Basis(Vector3.RIGHT,-shift*.205-roll)*Basis(Vector3.BACK,cab_pitch)
    solve(0)
    solve(1)
    for jack in _jacks:
        var socket:Node3D=jack[0]
        var rod:Node3D=jack[1]
        var line:=rod.global_position-socket.global_position
        for end in [socket,rod]:
            var rel:Vector3=end.get_parent().global_basis.transposed()*line
            var cross:Vector3=jack[2].cross(rel)
            var off:=cross.length()
            end.basis=Basis(cross/off,atan2(off,jack[2].dot(rel))) if off>.000001 else Basis.IDENTITY
    if bearing:bearing.place(cabin,yaw)
    anchor=cabin.global_position
    var sight:=cabin.to_global(Vector3(1.792,.435,0.))
    eyes=to_global(Vector3(1.624+.41*inertia,standing+.425+.255*heave,.31*shift)).lerp(sight,.105)
    var light:=smoothstep(-5.4,-3.,position.x)*(1.-smoothstep(8.8,12.4,position.x)) if is_yard else .7
    # Equipment can add new finish instances after spawn. Keep the driver
    # from re-submitting unchanged material uniforms on every physics step.
    if _last_sunlight!=light or _lit_count!=inks.size():
        for m in inks:m.set_shader_parameter("sunlight",light)
        _last_sunlight=light
        _lit_count=inks.size()

func stance(i:int,pos:Vector3,yaw:float)->Vector3:
    var p:Vector3=pos+_ankles[i].rotated(Vector3.UP,-yaw)
    p.y=ankle_height(i)+site.level(p)
    return p
func ahead(a:float)->Vector3:
    return Vector3(cos(a),0.,sin(a))

func reset(at:Vector3,yaw:float=0.):
    _unposed_time=0.
    _lit_count=-1
    active_step=gait_index
    brake_axis=Vector3.ZERO
    clear_meter()
    tick_residual=0.
    roll=0.
    reach_drop=0.
    drive=Vector3.ZERO
    heading=yaw
    if bearing:bearing.reset(yaw)
    last_goal=yaw
    follow_rate=0.
    arc_rate=0.
    turn_rate=0.
    swing=0.
    delay=0.
    heave=0.
    shift=0.
    contact=9.
    last_power=0.
    step_count=0
    effort=0.
    stopped=true
    inertia=0.
    cab_pitch=0.
    pitch_velocity=0.
    compress=0.
    press_rate=0.
    nod_rate=0.
    moving=-1
    next_foot=0
    for i in 2:
        angles[i]=yaw
        lifts[i]=0.
        tips[i]=0.
        bobs[i]=0.
        targets[i]=stance(i,at,yaw)
    pose(at,yaw)
    if feedback:feedback.reset()

# The contact patch is stored in world space between liftoff and the next transfer.
func swing_leg(i:int,u:float):
    var r:=clampf(u,0.,1.)
    var h:=sin(PI*pow(r,.97))
    var carry:=smoothstep(.018,.942,r)
    var f:=lerpf(carry,carry*carry*(3.-2.*carry),.29)
    var along:=(step_to-step_from).dot(ahead(from_yaw))
    # Toe clears early, then the heavy sole descends with finite velocity.
    lifts[i]=maxf(0.,cfg.lift_height*step_scale*h*smoothstep(0.,.32,r)*(1.-.24*smoothstep(.55,1.,r)))
    if active_step!=0:
        # Unload quickly, extend in the air and set the full pad down before transfer.
        var flight:=sin(PI*pow(r,.90))
        var step_height:float=(cfg.c_lift_m if active_step==2 else cfg.b_lift_m)*step_scale
        lifts[i]=maxf(0.,flight*step_height*smoothstep(0.,.19,r))
        f=smoothstep(.012,.974,r)
    tips[i]=-.143*sin(TAU*r)*h*clampf(along,-1.,1.)*step_scale
    tips[i]=clampf(tips[i],-.90*lifts[i],1.69*lifts[i])
    targets[i]=step_from.lerp(step_to,f)
    angles[i]=lerp_angle(from_yaw,to_yaw,f)
    if r>=1.:
        lifts[i]=0.
        tips[i]=0.
        angles[i]=to_yaw
        targets[i]=step_to
    # Only the airborne foot may be moved sideways to clear the loaded shoe.
    var j:=1-i
    var side:=Vector3(-sin(heading),0.,cos(heading))*(1. if i==0 else -1.)
    var extent:=0.
    for k in 2:
        var projection:=ahead(angles[k]).dot(side)
        if k==i:projection=-projection
        if _t2_leg[k]:
            extent+=.4035*sqrt(maxf(0.,1.-projection*projection))+maxf(-.613*projection,.834*projection)
        else:
            extent+=.345*sqrt(maxf(0.,1.-projection*projection))+maxf(-.506*projection,.978*projection)
    var clearance:=minf(extent+.045,1.30)
    var need:=clearance-side.dot(targets[i]-targets[j])
    if need>0.:
        targets[i]+=side*need*smoothstep(0.,.28,r)
    targets[i].y=ankle_height(i)+site.level(targets[i])

func starting_foot(pos:Vector3,w:float,steer_goal:float)->int:
    if gait_index!=0 and drive.length()<.015:
        # Keep a balanced stagger instead of squaring up after every stop.
        var biggest:=0.
        var worst:=next_foot
        for j in 2:
            var d:Vector3=(targets[j]-stance(j,pos,heading)).rotated(Vector3.UP,heading)
            var yaw_gap:=absf(angle_difference(angles[j],heading))
            var need:=maxf(absf(d.x)/.58,absf(d.z)/.31)
            need=maxf(need,yaw_gap/deg_to_rad(cfg.c_rest_deg if gait_index==2 else cfg.b_rest_deg))
            if need>biggest:
                biggest=need
                worst=j
        if biggest<=1. and absf(w)<.025:return -1
        if biggest<=1. and absf(w)>0. and absf(angle_difference(heading,steer_goal))<.27:return -1
        if biggest>1. and absf(w)<.025:return worst
    var score:=[0.,0.]
    for j in 2:
        var point:=stance(j,pos+drive*.286,heading+w*.24)
        score[j]=targets[j].distance_to(point)+.83*absf(angle_difference(angles[j],heading+w*.24))
    var k:=next_foot
    if score[1-k]>score[k]+.285 or score[k]<.044:k=1-k
    if drive.length()<.015 and absf(w)<.025:
        if maxf(score[0],score[1])<.039:return -1
        k=0 if score[0]>score[1] else 1
    return k

# Predict where the hip will be at the middle of the next support phase.
func landing(pos:Vector3,wish:Vector3,aim:float,dt:float):
    var t:=swing_time*(1.-swing)+(swing_time+cfg.transfer)*cfg.lead
    var acc:=rate_for(wish)
    var t1:=minf(t,drive.distance_to(wish)/acc)
    var v:=drive.move_toward(wish,t1*acc)
    var travel:=(drive+v)*(.5*t1)+v*(t-t1)
    var yaw_error:=angle_difference(heading,aim)
    var cap:=deg_to_rad(cfg.yaw_speed_deg)
    var projected:=clampf(turn_rate+clampf(yaw_error*4.-turn_rate,-t*5.,t*5.),-cap,cap)
    var tip:=clampf(projected*t,-.67,.67)
    if tip*yaw_error>=0.: tip=signf(tip)*minf(absf(tip),absf(yaw_error))
    var yaw:=heading+tip
    var at:Vector3=site.slide(pos,pos+travel)
    if active_step==2:
        # Aim the next support into the bend, including the turn of the
        # travel vector itself, rather than extending the current tangent.
        var following:=clampf(follow_rate,-cap,cap)
        var future_yaw:=yaw_error+following*t
        yaw=heading+clampf(future_yaw,-cap*t,cap*t)
        var bend:=clampf(following*t*.5,-.50,.50)
        at=site.slide(pos,pos+travel.rotated(Vector3.UP,-bend))
    var planned:=stance(moving,at,yaw)
    if active_step==2:
        var side:=Vector3(-sin(yaw),0.,cos(yaw))
        var width:=.205*smoothstep(1.2,3.6,absf(v.dot(side)))
        planned+=side*width*(1. if moving==0 else -1.)
    if active_step!=0 and brake_axis!=Vector3.ZERO and v.length()<.08:
        # During a stop, place the free foot on the opposite side of the
        # projected centre from the loaded one, rather than matching both feet.
        var other:Vector3=targets[1-moving]-stance(1-moving,at,yaw)
        var along:=brake_axis.dot(ahead(yaw))
        var stagger:=.11+.20*along*along
        var sign_move:float=-1. if other.dot(brake_axis)>.04 else 1.
        planned+=brake_axis*stagger*sign_move
        planned.y=ankle_height(moving)+site.level(planned)
    var update:=1. if swing==0. else (1.-exp(-dt*43.))*(1.-smoothstep(.61,.94,swing))
    if active_step==2 and swing>0.:
        # Limit airborne redirection after a sharp input. Never move a planted foot.
        var target:=step_to.lerp(planned,update)
        step_to=step_to.move_toward(target,dt*lerpf(13.,5.,smoothstep(.25,.85,swing)))
    else:
        step_to=step_to.lerp(planned,update)
    to_yaw=lerp_angle(to_yaw,yaw,update)

func _contact():
    record_touch()
    contact=0.
    step_count+=1
    last_power=step_scale
    next_foot=1-moving
    moving=-1
    press_rate-=cfg.impact*last_power
    pitch_velocity-=.25*last_power
    delay=cfg.transfer if active_step==0 else cfg.transfer+1./120.
    active_step=gait_index

func rate_for(wish:Vector3)->float:
    return cfg.brake if drive.dot(wish-drive)<-.0001 else cfg.acceleration

# C is driven by the stride, not by a requested animation rate.
# A period is measured from one touchdown to the next (swing + load transfer).
func stride_period(dt:float)->float:
    return ceilf(1.0/(dt*cfg.c_rate))*dt

func support_time(dt:float)->float:
    if moving>=0:
        return (1.-swing)*swing_time+cfg.transfer
    return stride_period(dt)+maxf(0.,delay-dt)

func stride_velocity(request:Vector3,dt:float)->Vector3:
    if request.is_zero_approx():return Vector3.ZERO
    var period:=stride_period(dt)
    var fore:=ahead(heading)
    var side:=Vector3(-fore.z,0.,fore.x)
    # Each turn consumes an arc on the outside of the chassis. Bound both
    # hips by solving the ellipse for the usable fraction of this stride.
    var arc:=arc_rate*maxf(absf(_ankles[0].z),absf(_ankles[1].z))*period
    var x:=absf(request.dot(fore))*period/cfg.c_forward_m
    var z:=absf(request.dot(side))*period/cfg.c_side_m
    var u:=minf(.99,arc/cfg.c_forward_m)
    var k:=x*x+z*z
    var scale_step:=minf(1.,(sqrt(maxf(0.,k-u*u*z*z))-u*x)/maxf(k,.000001))
    var stride:=request*period*scale_step
    # Check the loaded leg too. A late change of direction can leave its
    # actual contact far from the nominal centre of the support interval.
    if moving>=0:
        var leg:=1-moving
        var left:=support_time(dt)
        var advance:=clampf(turn_rate*left,-.84,.84)
        var base:Vector3=stance(leg,position,heading+advance)-targets[leg]
        base.y=0.
        var dir:=stride.normalized().rotated(Vector3.UP,-advance*.5)
        var along:=base.dot(dir)
        var cross_sq:=maxf(0.,base.length_squared()-along*along)
        var remaining:=sqrt(maxf(0.,cfg.c_reach_m*cfg.c_reach_m-cross_sq))-along
        var safe:=maxf(0.,remaining)/maxf(dt,left)
        stride=stride.limit_length(safe*period)
    return stride/period

func bearing_rate(cmd:float,dt:float)->float:
    if absf(cmd)<.0001:return cmd
    var j:=1-moving if moving>=0 else 1-next_foot
    var used:=angle_difference(angles[j],heading)*signf(cmd)
    var margin:=deg_to_rad(cfg.hip_limit_deg-2.5)-used
    var available:=maxf(0.,margin)/maxf(dt,support_time(dt))
    return signf(cmd)*minf(absf(cmd),available)

func steer(dt:float,aim:float):
    var d:=angle_difference(heading,aim)
    if absf(absf(d)-PI)<.00001 and absf(turn_rate)>.001:
        d=signf(turn_rate)*absf(d)
    var a:=deg_to_rad(lerpf(cfg.fine_accel_deg,cfg.yaw_accel_deg,smoothstep(.0,cfg.fine_angle_deg,rad_to_deg(absf(d)))))
    a=lerpf(a,deg_to_rad(cfg.reversal_accel_deg),smoothstep(PI*.60,PI*.91,absf(d)))
    var limit:=deg_to_rad(cfg.yaw_speed_deg)
    if armor:
        limit=armor.turn_cap(limit)
        turn_rate=clampf(turn_rate,-limit,limit)
        if limit<=0.:return
    # Discrete stopping distance, with a half-step allowance.
    var safe:=sqrt(2.*a*absf(d)+.25*a*a*dt*dt)-.5*a*dt
    var cmd:=signf(d)*minf(limit,safe)
    if active_step==2 and (moving>=0 or absf(d)>.29):
        cmd=bearing_rate(cmd,dt)
    # On a T2 the goal can change between the moving and stationary modes.
    # A final snap must not consume a second braking step in this same tick.
    var can_settle:=not bearing or absf(turn_rate)<=a*dt
    turn_rate=move_toward(turn_rate,cmd,a*dt)
    if can_settle and absf(d)<.00015 and absf(turn_rate)<a*dt:
        heading=aim
        turn_rate=0.
    else:
        heading=wrapf(heading+turn_rate*dt,-PI,PI)

func simulate(dt:float,input:Vector2,gaze:float,move_yaw:float,hold_view:=false,publish_pose:=true):
    var swing_before:=moving
    if bearing:
        gaze=bearing.guide(self,dt,gaze,input,hold_view)
    var pos:=position
    var axes:=input.limit_length()
    var look:=ahead(move_yaw)
    var lateral:=Vector3(-look.z,0,look.x)
    var wish:=look*(-axes.y)*(cfg.forward if axes.y<0. else cfg.reverse)+lateral*axes.x*cfg.strafe
    if armor:
        if armor.broken("RAD"):wish*=armor.cfg.radiator_ratio
        var cap:float=armor.speed_cap()
        wish=wish.limit_length(cap)
        drive=drive.limit_length(cap)
    var previous:=drive
    if wish.length_squared()>.01 or absf(angle_difference(gaze,heading))>.25:
        brake_axis=Vector3.ZERO
    elif drive.length()>1.5:
        brake_axis=drive.normalized()
    var goal_motion:=angle_difference(last_goal,gaze)/dt
    var max_spin:=deg_to_rad(cfg.yaw_speed_deg)
    follow_rate=lerpf(follow_rate,clampf(goal_motion,-max_spin*5.,max_spin*5.),1.-exp(-dt*14.))
    last_goal=gaze
    steer(dt,gaze)
    arc_rate=lerpf(arc_rate,absf(turn_rate),1.-exp(-dt*28.))
    if arc_rate<.0005:arc_rate=0.
    if active_step==2:
        wish=stride_velocity(wish,dt)
    var rate:float=rate_for(wish)
    if armor and armor.broken("BAT") and drive.dot(wish-drive)>=0.:rate*=armor.cfg.battery_ratio
    drive=drive.move_toward(wish,dt*rate)
    if armor:drive=drive.limit_length(armor.speed_cap())
    var desired:=pos+(previous+drive)*(.5*dt)
    var actual:Vector3=site.slide(pos,desired)
    if separation.is_valid():actual=separation.call(self,pos,actual)
    # A wall cancels only the incident velocity component.
    if absf(actual.x-desired.x)>.000001: drive.x=0.
    if absf(actual.z-desired.z)>.000001: drive.z=0.
    pos=actual
    var accel:=((drive-previous)/dt).limit_length(cfg.brake)
    var fore:=ahead(heading)
    var side:=Vector3(-fore.z,0,fore.x)
    var speed:=drive.length()
    var w:=turn_rate
    var power:=clampf(speed/cfg.forward,0.,1.)
    var spin_power:=absf(w)/deg_to_rad(cfg.yaw_speed_deg)
    var side_speed:=absf(drive.dot(side))
    var strength:=maxf(power,spin_power*.76)
    effort=move_toward(effort,strength,dt*6.)
    since_touch+=dt
    if since_touch>.65 and has_touch:clear_meter()
    contact+=dt
    delay=maxf(0.,delay-dt)
    # Choose a faster transfer when a sideways component or outer hip sweeps far.
    var pace:=lerpf(cfg.walk_time,cfg.stride_time,power)
    pace=minf(pace,lerpf(cfg.walk_time,cfg.side_time,clampf(side_speed/cfg.strafe,0.,1.)))
    pace=minf(pace,lerpf(cfg.walk_time,cfg.spin_time,spin_power))
    pace=maxf(cfg.minimum_time,pace-.038*power*spin_power)
    if active_step==2:
        # No mid-swing compression, even on snap turns or reversals.
        pace=stride_period(dt)-roundf(cfg.transfer/dt)*dt
    elif active_step==1:
        pace=Gaits.duration(cfg,power,side_speed/cfg.strafe,spin_power,cfg.transfer)
        # Sudden reversals and tight corners need a faster transfer, not less speed.
        var pivot_load:=maxf(spin_power,smoothstep(.24,1.1,absf(angle_difference(heading,gaze))))
        if speed>.01:
            var direction_change:=clampf((wish-drive).length()/cfg.forward,0.,1.) if wish.length_squared()>.01 else 0.
            var change:=maxf(direction_change*smoothstep(.8,3.,speed),pivot_load)
            pace=minf(pace,lerpf(.42,.194,change))
            pace=minf(pace,lerpf(.36,.171,spin_power*smoothstep(.28,.80,power)))
            pace=minf(pace,lerpf(.4,.185,smoothstep(.65,1.,side_speed/cfg.strafe)*spin_power))
        # Estimate the loaded bearing's yaw at the next transfer. A first turn
        # from square stance needs less time than later, pre-positioned steps.
        if absf(w)>.04:
            var support:=1-moving if moving>=0 else 1-next_foot
            var used:=angle_difference(angles[support],heading)*signf(w)
            var margin:=deg_to_rad(cfg.hip_limit_deg-2.)-used
            var left:=maxf(.06,1.-swing) if moving>=0 else 1.
            var budget:=(margin/absf(w)-cfg.transfer-.025)/left
            if absf(angle_difference(heading,gaze))>margin and budget<pace:
                pace=maxf(.165,minf(pace,budget))
    if moving<0 and delay<.00001:
        var leg:=starting_foot(pos,w,gaze)
        if leg>=0:
            stopped=false
            moving=leg
            step_from=targets[leg]
            from_yaw=angles[leg]
            swing=0.
            swing_time=pace
            if active_step==2:
                swing_time=maxf(pace,stride_period(dt)-contact+dt)
            elif active_step==1:
                # Error diffusion keeps the mean period accurate at 120 Hz.
                var ticks:=pace/dt+tick_residual
                swing_time=roundf(ticks)*dt
                tick_residual=ticks-roundf(ticks)
            landing(pos,wish,gaze,dt)
            var exchange:=absf(angle_difference(from_yaw,to_yaw))
            step_scale=clampf(.20+.41*step_to.distance_to(step_from)+.49*exchange,.21,1.)
        else:
            stopped=true
            brake_axis=Vector3.ZERO
    var lateral_goal:=0.
    var bounce:=0.
    if moving>=0:
        if active_step==0:
            swing_time=minf(swing_time,pace)
        elif active_step==1 and pace<swing_time-dt:
            swing_time=pace
        landing(pos,wish,gaze,dt)
        swing=minf(1.,swing+dt/swing_time)
        if swing>.99999:swing=1.
        swing_leg(moving,swing)
        var bias:=-1. if moving==0 else 1.
        var arch:=sin(PI*swing)
        lateral_goal=bias*(.036+.066*arch)*step_scale
        bounce=(.071*arch-.038)*step_scale
        if active_step!=0:
            bounce=(.085*arch-.043)*step_scale
            lateral_goal*=.86
        if swing>=1.:_contact()
    elif not stopped:
        bounce=-.032*effort
    shift=lerpf(shift,lateral_goal,1.-exp(-dt*15.))
    var force:=accel.dot(fore)
    var braking:=clampf(-accel.dot(previous.normalized())/cfg.brake,0.,1.)
    var dip:=-.054*braking-.035*power
    press_rate+=dt*(SPRING*SPRING*(bounce+dip-compress)-26.*press_rate)
    compress+=press_rate*dt
    heave=compress
    nod_rate+=dt*(100.*(-.009*force-inertia)-16.*nod_rate)
    inertia+=nod_rate*dt
    roll=lerpf(roll,-cfg.roll*accel.dot(side)/cfg.brake,1.-exp(-dt*9.))
    var aim_pitch:=cfg.lean*force/cfg.brake-.026*drive.dot(fore)/cfg.forward+.11*heave
    pitch_velocity+=dt*(135.*(aim_pitch-cab_pitch)-18.*pitch_velocity)
    cab_pitch+=pitch_velocity*dt
    # Reach compensation lowers the common saddle, never drags the support foot.
    var drop:=0.
    for j in 2:
        bobs[j]=last_power*exp(-contact*9.) if next_foot!=j else 0.
        var rest:Vector3=pivot["R_Link" if j==0 else "L_Link"]
        var hip:=pos+(rest+Vector3(inertia,standing+heave,shift)).rotated(Vector3.UP,-heading)
        var offset:Vector3=hip-targets[j]-Vector3.UP*lifts[j]
        drop=maxf(drop,offset.y-sqrt(maxf(1.,2.39*2.39-offset.x*offset.x-offset.z*offset.z)))
    reach_drop=maxf(minf(drop,.38),reach_drop-1.7*dt)
    heave-=reach_drop
    # The fixed clock owns all motion, inertia and foot placements. Guns,
    # armor rays and rendering read only the final pose of a frame. Handle
    # contact and lift immediately so the audio observer sees the real sole.
    _unposed_time+=dt
    if not publish_pose and swing_before==moving and braking<.78 and _unposed_time<.033:
        position=pos
        return
    pose(pos,heading)
    if feedback:feedback.sample(_unposed_time,accel,braking)
    _unposed_time=0.


func xyz(v:Vector3)->Array:return [v.x,v.y,v.z]
func sample()->Dictionary:
    var rows={}
    for key in members:
        var m:Transform3D=global_transform.affine_inverse()*members[key].global_transform
        rows[key]=[xyz(m.origin),xyz(m.basis.x),xyz(m.basis.y),xyz(m.basis.z)]
    return rows

func lowest(i:int)->float:
    var foot:Node3D=members[("R_" if i==0 else "L_")+"Foot"]
    var low:=INF
    for p in _footprints[i]:low=minf(low,foot.to_global(p).y)
    return low
