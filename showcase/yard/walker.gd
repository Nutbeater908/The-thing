extends Node3D
# Rigid mechanical hierarchy. All pivot points come from the neutral C assembly.
const BASE:="res://showcase/walker/"
const ID:=["Mount","Bank","Link","Case","Slide","Foot"]
var cabin:=Node3D.new()
var frame:=Node3D.new()
var steel:=ShaderMaterial.new()
var links:=ShaderMaterial.new()
var inks:Array[ShaderMaterial]=[]
var socket_z:=0.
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
var heading:=0.
var compress:=0.
var press_rate:=0.
var nod_rate:=0.
var inertia:=0.
var pitch_velocity:=0.
var last_power:=0.
var contact:=9.
var step_count:=0
var weight_time:=0.
var effort:=0.
var stopped:=true
var spin:=[0.,0.]
var bank_error:=[0.,0.]
const MIN_POS:=Vector3(-14.,0.,-2.03)
const MAX_POS:=Vector3(10.,0.,4.4)
const MAX_SPEED:=1.96
const STEER:=.87
const MAX_YAW:=.304
const LEAD_TIME:=.293
const SWING_SECS:=.475
const TAKE_LOAD:=.125
const SPRING:=19.0

func vec(a)->Vector3:
    return Vector3(a[0],a[1],a[2])
func _ready():
    frame.name="Saddle"
    add_child(frame)
    _load_cabin()
    links=steel.duplicate()
    links.set_shader_parameter("undercarriage",true)
    inks.append(links)
    var cfg=JSON.parse_string(FileAccess.get_file_as_string(BASE+"walker.json"))
    var buf=FileAccess.open(BASE+"walker.bin",FileAccess.READ)
    standing=-float(cfg.ground)
    axis=vec(cfg.axis)
    var count:=0
    for label in cfg.parts:
        var row=cfg.parts[label]
        var nv:=int(row.count)
        var ni:=int(row.indices)
        var buffers:=[]
        buffers.resize(Mesh.ARRAY_MAX)
        for info in [[Mesh.ARRAY_VERTEX,12],[Mesh.ARRAY_NORMAL,12],[Mesh.ARRAY_TEX_UV,8],[Mesh.ARRAY_COLOR,16]]:
            var raw:PackedByteArray=buf.get_buffer(nv*info[1])
            match info[1]:
                12: buffers[info[0]]=raw.to_vector3_array()
                8: buffers[info[0]]=raw.to_vector2_array()
                16: buffers[info[0]]=raw.to_color_array()
        buffers[Mesh.ARRAY_INDEX]=buf.get_buffer(ni*4).to_int32_array()
        var mesh=ArrayMesh.new()
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,buffers)
        pieces[label]=mesh
        pivot[label]=vec(row.pivot)
        count+=ni/3*(1 if label=="Frame" else 2)
    assert(buf.get_position()==buf.get_length())
    print("WALKER ",count," tris. Seat ",standing,"m; axis ",axis)
    members["Frame"]=frame
    make_part(frame,"Frame",1.)
    for i in 2:
        var side:String="R_" if i==0 else "L_"
        var sign_z:float=1. if i==0 else -1.
        for key in ID:
            var spec=cfg.parts["R_"+key]
            var parent:String=str(spec.parent).replace("R_",side)
            var anchor_point:Vector3=vec(spec.pivot)*Vector3(1.,1.,sign_z)
            pivot[side+key]=anchor_point
            var joint:=Node3D.new()
            joint.name=side+key
            members[parent].add_child(joint)
            joint.position=anchor_point-pivot[parent]
            members[joint.name]=joint
            make_part(joint,"R_"+key,sign_z)
    neutral_ankle=pivot["R_Foot"]
    neutral_ankle.y+=standing
    seat_y=neutral_ankle.y

func make_part(parent:Node3D,key:String,sign_z:float):
    var visual:=MeshInstance3D.new()
    visual.layers=4
    visual.mesh=pieces[key]
    visual.material_override=links
    parent.add_child(visual)
    visual.scale=Vector3(1.,1.,sign_z)
    visual.name=key.replace("R_","")+"Mesh"

func _load_cabin():
    frame.add_child(cabin)
    cabin.name="Welded"
    var data:=FileAccess.open(BASE+"cabin.bin",FileAccess.READ)
    var meta=JSON.parse_string(FileAccess.get_file_as_string(BASE+"cabin.json"))
    socket_z=meta.socket_z
    var origin:=vec(meta.pivot_blender)
    cabin.position=Vector3(-origin.x,origin.z,0)*float(meta.scale)
    steel.shader=load("res://showcase/yard/cabin.gdshader")
    var atlas:=Image.create_from_data(768,480,false,Image.FORMAT_RGBA8,FileAccess.get_file_as_bytes(BASE+"occlusion.bin"))
    atlas.generate_mipmaps()
    steel.set_shader_parameter("details",ImageTexture.create_from_image(atlas))
    inks.append(steel)
    var index:=0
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
        var ob:=MeshInstance3D.new()
        ob.name="Hull" if index==0 else "Inside ring"
        ob.layers=4
        ob.mesh=g
        ob.material_override=steel
        cabin.add_child(ob)
        index+=1
    assert(data.get_position()==data.get_length())
    print("CABIN triangles ",meta.triangles," surfaces ",index," pivot Z ",socket_z)




# Coordinates are forward/up/starboard. Solve the transverse hip bank first.
# The sliding axis is offset from the knee, so its effect on reach is a vector.
func solve(i:int):
    var s:String="R_" if i==0 else "L_"
    var table:Node3D=members[s+"Mount"]
    var bank:Node3D=members[s+"Bank"]
    var upper:Node3D=members[s+"Link"]
    var barrel:Node3D=members[s+"Case"]
    var slider:Node3D=members[s+"Slide"]
    var pad:Node3D=members[s+"Foot"]
    var goal:Vector3=targets[i]+Vector3.UP*lifts[i]
    # Yaw belongs to the bearing above the hip. Both ankle cheeks stay with the leg.
    var tangent:=frame.global_basis.transposed()*Vector3.RIGHT.rotated(Vector3.UP,-angles[i])
    spin[i]=atan2(tangent.z,tangent.x)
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
    pad.global_basis=Basis(Vector3.UP,-angles[i])*Basis(Vector3.BACK,tips[i])
    bank_error[i]=acos(clampf(pad.global_basis.z.dot(slider.global_basis.z),-1.,1.))
    strokes[i]=stroke
    errors[i]=pad.global_position.distance_to(goal)
    swivel[i]=ang
    var toe:Vector3=pad.to_global(Vector3(.255,-seat_y,0.))
    plant[i*2]=toe.x
    plant[i*2+1]=1.-smoothstep(.0,.238,lifts[i])
    tracks[i]=toe.z
    shoe_axes[i*2]=pad.global_basis.x.x
    shoe_axes[i*2+1]=pad.global_basis.x.z

func pose(location:Vector3,yaw:float):
    position=location
    rotation.y=-yaw
    height=standing+heave
    frame.position=Vector3(inertia,height,shift)
    frame.basis=Basis(Vector3.RIGHT,-shift*.205)*Basis(Vector3.BACK,cab_pitch)
    solve(0)
    solve(1)
    anchor=cabin.global_position
    var sight:=cabin.to_global(Vector3(1.792,.435,0.))
    eyes=to_global(Vector3(1.624+.41*inertia,standing+.425+.255*heave,.31*shift)).lerp(sight,.105)
    var light:=smoothstep(-5.4,-3.,position.x)*(1.-smoothstep(8.8,12.4,position.x))
    for m in inks:m.set_shader_parameter("sunlight",light)

func stance(i:int,pos:Vector3,yaw:float)->Vector3:
    return pos+Vector3(neutral_ankle.x,seat_y,neutral_ankle.z*(1. if i==0 else -1.)).rotated(Vector3.UP,-yaw)
func ahead(a:float)->Vector3:
    return Vector3(cos(a),0.,sin(a))

func reset(at:Vector3):
    drive=Vector3.ZERO
    heading=0.
    turn_rate=0.
    swing=0.
    delay=0.
    heave=0.
    shift=0.
    contact=9.
    last_power=0.
    step_count=0
    weight_time=0.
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
        angles[i]=0.
        lifts[i]=0.
        tips[i]=0.
        bobs[i]=0.
        targets[i]=stance(i,at,0.)
    pose(at,0.)

# The contact patch is stored in world space between liftoff and the next transfer.
func swing_leg(i:int,u:float):
    var r:=clampf(u,0.,1.)
    var h:=sin(PI*pow(r,.97))
    var carry:=smoothstep(.018,.942,r)
    var f:=lerpf(carry,carry*carry*(3.-2.*carry),.29)
    var along:=(step_to-step_from).dot(ahead(from_yaw))
    # Toe clears early, then the heavy sole descends with finite velocity.
    lifts[i]=maxf(0.,.259*step_scale*h*smoothstep(0.,.32,r)*(1.-.24*smoothstep(.55,1.,r)))
    tips[i]=-.143*sin(TAU*r)*h*clampf(along,-1.,1.)*step_scale
    tips[i]=clampf(tips[i],-.90*lifts[i],1.69*lifts[i])
    targets[i]=step_from.lerp(step_to,f)
    angles[i]=lerp_angle(from_yaw,to_yaw,f)
    if r>=1.:
        lifts[i]=0.
        tips[i]=0.
        angles[i]=to_yaw
        targets[i]=step_to

func starting_foot(pos:Vector3,wish:Vector3,w:float)->int:
    var score:=[0.,0.]
    for j in 2:
        var point:=stance(j,pos+(drive+wish)*.143,heading+w*.24)
        score[j]=targets[j].distance_to(point)+.83*absf(angle_difference(angles[j],heading+w*.24))
    var k:=next_foot
    if score[1-k]>score[k]+.285 or score[k]<.044:k=1-k
    if maxf(score[0],score[1])<.041 and wish.length()<.015 and absf(w)<.025 and drive.length()<.04:return -1
    return k

# At touchdown the body is still behind the next contact. Predict braking,
# but finish the last part of the swing without chasing a moving target.
func landing(pos:Vector3,wish:Vector3,w:float,dt:float):
    var time:float=swing_time*(1.-swing)+LEAD_TIME
    var future:=drive.move_toward(wish,2.45*time)
    var travel:=(drive*.28+future*.72)*time
    if wish.length_squared()<.0001:travel=drive*minf(time,drive.length()*.129)
    var tip:=clampf(w*time,-.435,.435)
    var aim:=heading+tip
    var at:=(pos+travel).clamp(MIN_POS,MAX_POS)
    var i:=moving
    var k:=1-i
    aim=rotate_toward(angles[k],aim,.487)
    var planned:=stance(i,at,aim)
    var update:=1. if swing==0. else (1.-exp(-dt*23.))*(1.-smoothstep(.47,.87,swing))
    step_to=step_to.lerp(planned,update)
    to_yaw=lerp_angle(to_yaw,aim,update)

func _contact():
    contact=0.
    step_count+=1
    last_power=step_scale
    next_foot=1-moving
    moving=-1
    # Negative heave is down. Impulse is applied only once, on contact.
    press_rate-=2.57*last_power
    pitch_velocity-=.335*last_power
    delay=TAKE_LOAD+1./120.

func simulate(dt:float,input:Vector2,gaze:float):
    var pos:=position
    var axes:=input.limit_length(1.)
    var look:=ahead(gaze)
    var lateral:=Vector3(-look.z,0,look.x)
    var effort_in:=axes.length()
    var turning:=angle_difference(heading,gaze) if effort_in>.01 else 0.
    if absf(turning)<.002:turning=0.
    # Do not let a sharp camera pan drag the hull or planted ankles around.
    var w:=clampf(turning*3.85,-STEER,STEER)
    var wish:=look*(-axes.y)*(MAX_SPEED if axes.y<0. else 1.36)+lateral*axes.x*.74
    wish*=1.-smoothstep(.12,.83,absf(turning))
    var edge:=(pos+wish*.295).clamp(MIN_POS,MAX_POS)
    wish=(edge-pos)/.295
    if wish.length_squared()<.00056:wish=Vector3.ZERO
    if stopped and (absf(w)>.02 or wish.length()>.01):
        stopped=false
        weight_time=0.
        if absf(w)>.21:next_foot=0 if w>0. else 1
        elif absf(axes.x)>.26:next_foot=0 if axes.x>0. else 1
        delay=.135
    weight_time+=dt
    var release:=smoothstep(.034,.182,weight_time)
    var previous:=drive
    drive=drive.move_toward(wish,dt*(3.91 if drive.dot(wish-drive)<0. else 2.61)*release)
    turn_rate=move_toward(turn_rate,w,dt*5.35*release)
    var new_angle:=heading+turn_rate*dt
    # The supporting hip has a limited yaw range. The free leg may take a short turning step.
    for j in 2:
        if moving!=j:new_angle=rotate_toward(angles[j],new_angle,MAX_YAW)
    heading=wrapf(new_angle,-PI,PI)
    var proposed:=(pos+drive*dt).clamp(MIN_POS,MAX_POS)
    # Bound the reach of the loaded leg. This also limits crossover on rapid reversals.
    for j in 2:
        if moving==j:continue
        var ref:Vector3=targets[j]-stance(j,Vector3.ZERO,heading)
        var diff:Vector3=(proposed-ref).rotated(Vector3.UP,angles[j])
        var limited:=Vector3(clampf(diff.x,-.814,.814),0.,clampf(diff.z,-.304,.304))
        if diff!=limited:proposed=ref+limited.rotated(Vector3.UP,-angles[j])
    proposed=proposed.clamp(MIN_POS,MAX_POS)
    pos=proposed
    var accel:=(drive-previous)/dt
    var fore:=ahead(heading)
    var power:=maxf(drive.length()/MAX_SPEED,.76*absf(turn_rate)/STEER)
    var strength:=clampf(maxf(power,effort_in*.67),0.,1.)
    effort=move_toward(effort,strength,dt*3.95)
    contact+=dt
    delay=maxf(0.,delay-dt)
    if moving<0 and delay<.00001:
        var leg:=starting_foot(pos,wish,w)
        if leg>=0:
            moving=leg
            step_from=targets[leg]
            from_yaw=angles[leg]
            swing=0.
            swing_time=lerpf(.326,SWING_SECS,clampf(maxf(wish.length(),drive.length())/MAX_SPEED,0.,1.))
            landing(pos,wish,w,dt)
            var exchange:=absf(angle_difference(from_yaw,to_yaw))
            step_scale=clampf(.28+.397*step_to.distance_to(step_from)+.46*exchange,.29,1.)
            if drive.length()>.32:step_scale=maxf(step_scale,.56)
        elif drive.length_squared()<.0001 and absf(turn_rate)<.012:
            stopped=true
    var lateral_goal:=0.
    var arch:=0.
    var bounce:=0.
    if moving>=0:
        landing(pos,wish,w,dt)
        swing=minf(1.,swing+dt/swing_time)
        if swing>.99999:swing=1.
        swing_leg(moving,swing)
        var bias:=-1. if moving==0 else 1.
        arch=sin(PI*swing)
        lateral_goal=bias*(.064+.086*arch)*step_scale
        bounce=(.058*arch-.025)*step_scale
        if swing>=1.:_contact()
    if moving<0 and not stopped:
        var transfer:=1.-clampf(delay/.135,0.,1.)
        lateral_goal=(-1. if next_foot==0 else 1.)*lerpf(-.048,.096,transfer)*maxf(effort,.53)
        bounce=-.026*effort
    shift=lerpf(shift,lateral_goal,1.-exp(-dt*13.3))
    # Delayed load response. Damping arrests the second oscillation.
    var force:=accel.dot(fore)
    var braking:=clampf(-accel.dot(drive.normalized())*.22,0.,1.)
    var dip:=-.038*braking-.046*(1.-smoothstep(.125,.39,weight_time))*float(not stopped)
    press_rate+=dt*(SPRING*SPRING*(bounce+dip-compress)-24.8*press_rate)
    compress+=press_rate*dt
    heave=compress
    nod_rate+=dt*(84.*(-.030*force-inertia)-13.1*nod_rate)
    inertia+=nod_rate*dt
    var aim_pitch:=.0155*force-.020*drive.dot(fore)/MAX_SPEED+.129*heave
    pitch_velocity+=dt*(110.*(aim_pitch-cab_pitch)-14.3*pitch_velocity)
    cab_pitch+=pitch_velocity*dt
    for j in 2:
        bobs[j]=last_power*exp(-contact*9.) if next_foot!=j else 0.
    pose(pos,heading)

func xyz(v:Vector3)->Array:return [v.x,v.y,v.z]
func sample()->Dictionary:
    var rows={}
    for key in members:
        var m:Transform3D=global_transform.affine_inverse()*members[key].global_transform
        rows[key]=[xyz(m.origin),xyz(m.basis.x),xyz(m.basis.y),xyz(m.basis.z)]
    return rows

func lowest(i:int)->float:
    var foot:Node3D=members[("R_" if i==0 else "L_")+"Foot"]
    return minf(foot.to_global(Vector3(.973,-seat_y,0.)).y,foot.to_global(Vector3(-.506,-seat_y,0.)).y)
