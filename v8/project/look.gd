extends RefCounted
var tuning := preload("res://parts/profiles/mobility/camera.tres")
var free := false
var returning := false
var base := 0.0
var frozen := 0.0
var origin := 0.0
var old_pitch := 0.0
var return_pitch := 0.0
var elapsed := 0.0
var mouse_delta := Vector2.ZERO

func reset():
    free = false
    returning = false
    mouse_delta = Vector2.ZERO

func hold(world):
    if free: return
    free = true
    base = world.rig.cabin_heading() if returning else world.gaze
    frozen = world.rig.cabin_heading()
    old_pitch = world.pitch
    returning = false
    world.rig.turn_rate = 0.0

func release(world):
    if not free: return
    free = false
    returning = true
    origin = world.gaze
    return_pitch = world.pitch
    elapsed = 0.
    mouse_delta = Vector2.ZERO

func mouse(world, motion: Vector2):
    var d := motion * tuning.sensitivity
    if returning: mouse_delta += d
    world.gaze = wrapf(world.gaze+d.x,-PI,PI)
    world.pitch = clampf(world.pitch-d.y,-.96,.69)

func tick(world, dt:float, keys:Vector2, publish_pose:=true):
    var aim:float = world.gaze
    var basis_yaw:float = aim
    if free:
        aim = frozen
        basis_yaw = base
    elif returning:
        elapsed += dt
        var t := smoothstep(0.,tuning.return_time,elapsed)
        world.gaze = wrapf(lerp_angle(origin,frozen,t)+mouse_delta.x,-PI,PI)
        world.pitch = clampf(lerpf(return_pitch,old_pitch,t)-mouse_delta.y,-.96,.69)
        aim = frozen
        basis_yaw = lerp_angle(base,frozen,t)
        if t>=1.: returning = false
    world.rig.simulate(dt,keys,aim,basis_yaw,free or returning,publish_pose)

func axes()->Vector2:
    return Vector2(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W))).limit_length()

func telemetry(world)->String:
    var r=world.rig
    var state := "自由观察" if free else ("回正" if returning else "追踪")
    # Use the same north reference as the azimuth scale and tactical map.
    var lower:=posmod(roundi(rad_to_deg(r.heading)+90.),360)
    var gaze:=posmod(roundi(rad_to_deg(world.gaze)+90.),360)
    return "%s    底架 %03d°    镜头 %03d°    偏差 %+.1f°    转速 %+.1f°/s    %d FPS" % [state,lower,gaze,rad_to_deg(angle_difference(r.heading,world.gaze)),rad_to_deg(r.turn_rate),Engine.get_frames_per_second()]
