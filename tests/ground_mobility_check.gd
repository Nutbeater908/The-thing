extends SceneTree

const SCENE_TUNING = preload("res://resources/arena/slice_movement_tuning.tres")
const DT := 1.0 / 60.0
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, detail: String) -> void:
	if not ok:
		failures.append(detail)
		printerr("FAIL: ", detail)


func _run() -> void:
	var screen = load("res://scenes/assembly/assembly_workstation.tscn").instantiate()
	screen.configuration_path = "res://isolated-ground-mobility-configs.json"
	root.add_child(screen)
	current_scene = screen
	for i in 4:
		await process_frame
	var body: Assembly = screen.current_assembly()
	_check(body.add_root(PartsLibrary.get_part(&"chassis")), "install test chassis")
	var standard := PartsLibrary.get_part(&"leg_standard")
	var heavy := PartsLibrary.get_part(&"leg_heavy")
	var customized := heavy.duplicate() as PartData
	customized.ground_acceleration = 1200.0
	customized.ground_inertia = 0.02
	customized.jump_speed = 470.0
	customized.jump_rise_gravity_scale = 1.2
	customized.jump_fall_gravity_scale = 1.4
	customized.jump_can_turn_in_air = false
	customized.jump_pose_shorten = 18.0

	var light := await _check_leg(screen, standard, false)
	var loaded := await _check_leg(screen, standard, true)
	var plated := await _check_leg(screen, heavy, false)
	await _check_leg(screen, customized, false)
	if not light.is_empty() and not loaded.is_empty() and not plated.is_empty():
		_check(loaded.speed < light.speed and loaded.jump < light.jump, "additional part and tool mass lower ground speed and launch speed")
		_check(plated.speed < light.speed and plated.jump < light.jump, "heavier legs trade speed and jump height")
	_check(heavy.ground_acceleration == 5600.0 and SCENE_TUNING.acceleration == 3000.0, "test does not mutate part or scene resources")
	print("GROUND_MOBILITY_CHECK ", "PASS" if failures.is_empty() else "FAIL", " failures=", failures)
	quit(0 if failures.is_empty() else 1)


func _check_leg(screen, leg: PartData, loaded: bool) -> Dictionary:
	var body: Assembly = screen.current_assembly()
	while body.parts.size() > 1:
		body.remove(body.parts.size() - 1)
	if not body.attach(leg, 0, &"hip"):
		_check(false, "attach " + str(leg.id))
		return {}
	var load_mass := 24.0 + leg.mass
	if loaded:
		_check(body.attach(PartsLibrary.get_part(&"arm_standard"), 0, &"shoulder"), "attach load-bearing arm")
		_check(body.bind_tool(2, PartsLibrary.get_part(&"claw_tool")), "attach tool whose mass counts")
		load_mass += 14.0
	var ground := AssemblyBridge.leg_mobility(leg, SCENE_TUNING, load_mass)
	screen.refresh_board()
	var lines: PackedStringArray = screen.get_node("Layout/Middle/Stats/Body/Scroll/Groups/Movement").lines
	_check("地面最高速度 %.0f px/s" % ground.speed_limit in lines, "board speed matches assembled load")
	_check("起跳速度 %.0f px/s" % ground.jump_speed in lines, "board jump matches assembled load")
	screen.get_node("%MovementTrial").pressed.emit()
	var trial := current_scene
	if trial == screen:
		_check(false, "enter movement trial")
		return {}
	var player = trial.player
	for i in 15:
		await physics_frame
	_check(is_equal_approx(player.air_mobility_status.mass, load_mass), "mass totals all installed pieces and tools")
	_check(is_equal_approx(player.tuning.walk_speed, ground.speed_limit), "movement uses load-adjusted speed")
	_check(is_equal_approx(player.tuning.acceleration, ground.acceleration), "movement uses load-adjusted acceleration")
	_check(player.tuning.jump_rise_gravity_scale == leg.jump_rise_gravity_scale and player.tuning.jump_fall_gravity_scale == leg.jump_fall_gravity_scale, "leg gravity fields drive runtime")
	_check(player.ability_turn_in_air == leg.jump_can_turn_in_air and player._gait.air_mid_shorten == leg.jump_pose_shorten, "leg air turn and pose fields drive runtime")
	player.set_walk_intent(1.0)
	await physics_frame
	_check(absf(player.motor_speed - ground.acceleration * DT) < 0.02, "first motion step uses the effective acceleration")
	for i in 72:
		await physics_frame
	var actual_speed: float = player.get_position_delta().x / DT
	_check(absf(actual_speed - ground.speed_limit) < 1.0, "measured flat speed matches the data")
	player.set_walk_intent(0.0)
	var stop_ticks := 0
	while player.motor_speed > 0.01 and stop_ticks < 12:
		await physics_frame
		stop_ticks += 1
	_check(stop_ticks == ceili(ground.stop_time / DT - 0.0001), "release reaches zero at the leg's configured time")
	player.motor_speed = ground.speed_limit
	player.set_walk_intent(-1.0)
	for i in stop_ticks:
		await physics_frame
	_check(player.motor_speed <= 0.01, "reverse brakes the old direction at the same speed")
	player.set_walk_intent(0.0)
	for i in 12:
		await physics_frame
	var launch_y: float = player.global_position.y
	_check(player.request_jump(), "leg accepts jump while grounded")
	await physics_frame
	var launch_speed: float = -player.vertical_speed
	_check(not player.is_on_floor() and player.global_position.y < launch_y, "jump leaves floor on the first physics tick")
	_check(is_equal_approx(launch_speed, ground.jump_speed), "takeoff impulse matches adjusted leg field")
	var gravity: float = player.get_gravity().y
	await physics_frame
	_check(is_equal_approx(player.vertical_speed + launch_speed, gravity * leg.jump_rise_gravity_scale * DT), "ascending movement uses the leg's gravity")
	var verified_fall := false
	for i in 110:
		if player.is_on_floor():
			break
		var previous: float = player.vertical_speed
		await physics_frame
		if not verified_fall and previous > 0.0 and not player.is_on_floor():
			verified_fall = is_equal_approx(player.vertical_speed - previous, gravity * leg.jump_fall_gravity_scale * DT)
	_check(verified_fall, "falling movement uses the leg's gravity")
	_check(player.is_on_floor() and not player.motor_locked and player.request_jump(), "landing immediately allows another jump")
	print("GROUND_MOBILITY_SAMPLE ", leg.id, " mass=", load_mass, " speed=", actual_speed, " stop_ticks=", stop_ticks, " launch=", launch_speed)

	var next := Assembly.new()
	var standard := PartsLibrary.get_part(&"leg_standard")
	next.add_root(PartsLibrary.get_part(&"chassis"))
	next.attach(standard, 0, &"hip")
	var bridge := AssemblyBridge.from_assembly(next)
	player.apply_body(AssemblyBridge.from_assembly(next, AssemblyBridge.hip_ground_lift(bridge)))
	_check(player.tuning.walk_speed == standard.ground_speed_limit and player.tuning.jump_speed == standard.jump_speed, "reapplying a light leg clears previous mass and part overrides")
	trial.return_to_build()
	await process_frame
	_check(current_scene == screen, "return restores same workstation")
	return {"speed": actual_speed, "jump": launch_speed}
