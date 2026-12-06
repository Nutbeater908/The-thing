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

	var standard_speed := await _check_leg(screen, standard, SCENE_TUNING.walk_speed, SCENE_TUNING.acceleration)
	var heavy_speed := await _check_leg(screen, heavy, heavy.ground_speed_limit, SCENE_TUNING.acceleration)
	await _check_leg(screen, customized, heavy.ground_speed_limit, customized.ground_acceleration)
	_check(heavy_speed > 0.0 and heavy_speed < standard_speed, "heavy leg is slower in actual movement")
	_check(heavy.ground_acceleration < 0.0 and SCENE_TUNING.acceleration == 3000.0, "trial changes do not mutate the saved resources")
	print("GROUND_MOBILITY_CHECK ", "PASS" if failures.is_empty() else "FAIL", " failures=", failures)
	quit(0 if failures.is_empty() else 1)


func _check_leg(screen, leg: PartData, expected_speed: float, expected_acceleration: float) -> float:
	var body: Assembly = screen.current_assembly()
	if body.parts.size() > 1:
		body.remove(1)
	if not body.attach(leg, 0, &"hip"):
		_check(false, "attach " + str(leg.id))
		return 0.0
	screen.refresh_board()
	var lines: PackedStringArray = screen.get_node("Layout/Middle/Stats/Body/Scroll/Groups/Movement").lines
	_check("地面最高速度 %.0f px/s" % expected_speed in lines, "board speed matches selected leg")
	_check("地面加速度 %.0f px/s²" % expected_acceleration in lines, "board acceleration matches selected leg")
	screen.get_node("%MovementTrial").pressed.emit()
	var trial := current_scene
	if trial == screen:
		_check(false, "enter movement trial")
		return 0.0
	var player = trial.player
	for i in 15:
		await physics_frame
	_check(is_equal_approx(player.tuning.walk_speed, expected_speed), "movement uses configured speed")
	_check(is_equal_approx(player.tuning.acceleration, expected_acceleration), "movement uses configured acceleration")
	_check(is_equal_approx(player.tuning.jump_speed, SCENE_TUNING.jump_speed), "ground setting preserves jump tuning")
	player.set_walk_intent(1.0)
	for i in 4:
		await physics_frame
		if player.motor_speed > 0.0:
			break
	var first_step: float = player.motor_speed
	_check(absf(first_step - expected_acceleration * DT) < 0.02, "measured acceleration matches the data")
	for i in 72:
		await physics_frame
	var actual_speed: float = player.get_position_delta().x / DT
	_check(absf(actual_speed - expected_speed) < 0.2, "measured flat speed matches the data")
	print("GROUND_MOBILITY_SAMPLE ", leg.id, " speed=", actual_speed, " acceleration=", first_step / DT)

	# Reapplying a standard assembly in the same player must clear the previous leg's overrides.
	var next := Assembly.new()
	next.add_root(PartsLibrary.get_part(&"chassis"))
	next.attach(PartsLibrary.get_part(&"leg_standard"), 0, &"hip")
	var bridge := AssemblyBridge.from_assembly(next)
	player.apply_body(AssemblyBridge.from_assembly(next, AssemblyBridge.hip_ground_lift(bridge)))
	_check(player.tuning.walk_speed == SCENE_TUNING.walk_speed and player.tuning.acceleration == SCENE_TUNING.acceleration, "replacing a leg restores scene defaults")
	trial.return_to_build()
	await process_frame
	_check(current_scene == screen, "return restores same workstation")
	return actual_speed
