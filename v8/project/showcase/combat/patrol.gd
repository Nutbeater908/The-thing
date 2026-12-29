extends "res://showcase/driver.gd"

const DT:=1./120.
var path_points:PackedVector3Array
var speed:float
var lateral_run:=false
var waypoint:=1
var operator:Node
var carry:=0.
var stall:=0.
var hold:=0.
var surfaces:Array=[]
var bounds:=AABB()
var start_delay:=0.
var previous_pose:Dictionary={}
var sample_dt:=0.

func setup(field,route:PackedVector3Array,pace:float,strafe:bool,delay_s:float,shared:Dictionary):
    site=field.world
    separation=field.separate
    chassis_source=site.rig
    # The actor that last occupied the player seat may have a different
    # cabin. Only M1s can donate a cast hull to another M1.
    if has_meta("station_adapter"):chassis_source=null
    elif chassis_source.has_meta("station_adapter"):
        chassis_source=null
        for row in field.walkers:
            if not row.node.has_meta("station_adapter"):
                chassis_source=row.node
                break
    is_yard=field.yard
    field.add_child(self)
    path_points=route
    speed=pace
    start_delay=delay_s
    lateral_run=strafe
    for material in inks:
        material.set_shader_parameter("patrol",true)
        material.set_shader_parameter("weather",site.weather if is_yard else 1)
        material.set_shader_parameter("proof",not is_yard)
    # Do not write the player's selected preset to the window.
    gait_index=2
    for ob in find_children("*","MeshInstance3D",true,false):
        ob.layers=1
        if not shared.has(ob.mesh):
            shared[ob.mesh]=preload("rig_triangles.gd").acquire(ob.mesh)
        surfaces.append([ob,ob.get_aabb(),shared[ob.mesh]])
    spawn(0,true)

func spawn(i:int,initial:=false):
    waypoint=(i+1)%path_points.size()
    var delta:=path_points[waypoint]-path_points[i]
    var face:=atan2(delta.z,delta.x)
    if lateral_run:face=PI if is_yard else PI*.5
    reset(path_points[i],face)
    hold=start_delay if initial else .17
    stall=0.
    carry=0.
    sample_dt=0.
    previous_pose.clear()
    show()
    refresh_bounds()

func move_patrol(dt:float):
    carry+=minf(.25,dt)
    if carry+1e-9>=DT:
        for key in ["Frame","R_Link","R_Case","R_Foot","L_Link","L_Case","L_Foot"]:
            previous_pose[key]=members[key].global_transform
        sample_dt=floor((carry+1e-9)/DT)*DT
    while carry+1e-9>=DT:
        carry-=DT
        advance_patrol(carry+1e-9<DT)
    refresh_bounds()

func advance_patrol(publish_pose:=true):
    if operator:
        simulate(DT,operator.axes,operator.face,operator.face,false,publish_pose)
        return
    var to:=path_points[waypoint]-position
    var dist:=to.length()
    var desired:=atan2(to.z,to.x)
    var keys:=Vector2.ZERO
    if hold>0.:
        hold-=DT
        desired=heading
    elif dist<.36 or stall>.5:
        waypoint=(waypoint+1)%path_points.size()
        hold=.13 if lateral_run else .04
        stall=0.
        desired=heading
    else:
        var v:=minf(speed,sqrt(dist*2.*cfg.brake)*.8)
        var target:=to.normalized()
        if lateral_run:
            var d:Vector3=site.rig.position-position
            var facing:=PI if is_yard else PI*.5
            desired=facing+clampf(angle_difference(facing,atan2(d.z,d.x)),-.34,.34)
        else:
            v*=clampf(1.-absf(angle_difference(heading,desired))/1.72,.0,1.)
        # Convert the desired patrol velocity to the same input axes as the player.
        var f:=ahead(desired)
        var along:=target.dot(f)
        keys=Vector2(target.dot(Vector3(-f.z,0.,f.x))*v/cfg.strafe,-along*v/(cfg.forward if along>=0. else cfg.reverse))
        if drive.length()<.15 and v>.5:stall+=DT
        else:stall=0.
    simulate(DT,keys,desired,desired,false,publish_pose)

# Each rigid piece uses its animated local space, including mirrored left parts.
func refresh_bounds():
    bounds=AABB(global_position,Vector3.ZERO)
    for s in surfaces:
        var ob:MeshInstance3D=s[0]
        bounds=bounds.merge(ob.global_transform*s[1])

func trace(a:Vector3,b:Vector3)->Dictionary:
    return preload("piece_trace.gd").cast(bounds,surfaces,a,b)
