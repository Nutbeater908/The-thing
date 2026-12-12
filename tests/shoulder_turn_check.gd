
extends SceneTree

var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)
		printerr("FAIL: ", label)

func _run() -> void:
	var screen = load("res://scenes/assembly/assembly_workstation.tscn").instantiate()
	screen.configuration_path = "res://isolated-turn-configs.json"
	root.add_child(screen)
	current_scene = screen
	await process_frame
	var assembly: Assembly = screen.current_assembly()
	_check(assembly.add_root(PartsLibrary.get_part(&"chassis")), "install chassis")
	_check(assembly.attach(PartsLibrary.get_part(&"leg_heavy"), 0, &"hip"), "install heavy legs")
	_check(assembly.attach(PartsLibrary.get_part(&"rifle_shoulder"), 0, &"shoulder"), "install shoulder rifle")
	screen.get_node("%MovementTrial").pressed.emit()
	var room := current_scene
	if room == screen:
		_check(false, "enter movement trial")
		_finish()
		return
	var player = room.player
	for i in 48:
		await physics_frame
	_check(player.is_on_floor(), "spawn grounded")
	_check(player._rigs.size() == 2, "rifle doesn't spawn a phantom mechanical arm")
	var body = player._assembly_body
	var chassis: AssemblyBridge.Placed = body.parts[body.root_index]
	_check(body.bounds.size.x > chassis.data.size.x + 50.0, "test includes a long asymmetrical attachment")
	var leg: AssemblyBridge.Placed = player._locomotion_part
	var support := Rect2(chassis.position, chassis.data.size).merge(Rect2(leg.position, leg.data.size))
	var axis := chassis.position.x + support.size.x * 0.5
	_check(absf(player._shape_node.position.x - axis) < 0.001, "rifle does not change movement support width")
	_check(absf(player._torso_shape.position.x - (chassis.position.x + chassis.data.size.x * 0.5)) < 0.001, "torso collision stays centered on chassis")
	var rig: LimbRig = player._rigs[0]
	_check(absf(rig.mirror_pivot - axis * 2.0) < 0.001, "leg art mirrors around chassis center")
	player.facing = 1.0
	player._animate_walk(1.0 / 60.0)
	var right_foot := rig._points[2]
	player.facing = -1.0
	player._animate_walk(1.0 / 60.0)
	var hip := rig._points[0]
	var knee := rig._points[1]
	var left_foot := rig._points[2]
	var probe_x: float = player.to_global(Vector2(axis * 2.0 - hip.x, hip.y)).x
	_check(absf(player._gait._hip.x - probe_x) < 0.001, "left-facing ground probe tracks mirrored hip")
	_check(absf((axis * 2.0 - left_foot.x) - right_foot.x) < 0.01, "turn in place preserves planted foot")
	var expected_hurt_x := axis * 2.0 - (hip.x + knee.x) * 0.5
	_check(absf(player._hurt_thigh.position.x - expected_hurt_x) < 0.01, "thigh hitbox follows mirrored art")
	_check(player._aimed_mount != null, "assembled rifle is selected for aiming")
	if player._aimed_mount != null:
		_check_aim(player)
	await _check_unbobbing_jump(player)
	assembly.remove(2)
	_check(assembly.attach(PartsLibrary.get_part(&"arm_standard"), 0, &"shoulder"), "install standard arm")
	var arm_body = AssemblyBridge.from_assembly(assembly, chassis.position)
	player.apply_body(arm_body)
	_check(player._rigs.size() == 3, "standard arm still produces its moving rig")
	_check(player._aimed_mount == null, "removing rifle clears the rotating mount")
	room.return_to_build()
	await process_frame
	_finish()

func _check_aim(player) -> void:
	for direction in [1.0, -1.0]:
		player.facing = direction
		var shoulder: Vector2 = player._mounted_pivot()
		var aim := shoulder + Vector2(direction * 520.0, -160.0)
		player._update_mounted_aim(player.to_global(aim))
		var transform: Transform2D = player._mounted_transform()
		var muzzle: Transform2D = player._mounted_muzzle_transform()
		_check(transform.origin.is_equal_approx(shoulder), "pitch keeps mounting axis fixed")
		_check(muzzle.x.x * direction > 0.0, "barrel faces selected side")
		_check(absf(muzzle.x.cross((aim - muzzle.origin).normalized())) < 0.001, "actual muzzle line meets cursor")
		player._update_mounted_aim(player.to_global(shoulder + Vector2(direction, -500.0)))
		_check(absf(rad_to_deg(player._mounted_pitch) + 70.0) < 0.01, "upper pitch respects its arc")
		player._update_mounted_aim(player.to_global(shoulder + Vector2(direction, 500.0)))
		_check(absf(rad_to_deg(player._mounted_pitch) - 70.0) < 0.01, "lower pitch respects its arc")


func _check_unbobbing_jump(player) -> void:
	var initial_offset: float = player._pose_offset_y()
	var initial_y: float = player.global_position.y
	var peak_y := initial_y
	_check(player.request_jump(), "jump starts from ground")
	await physics_frame
	_check(not player.is_on_floor(), "jump leaves the floor on the first tick")
	var stable := true
	for i in 130:
		peak_y = minf(peak_y, player.global_position.y)
		stable = stable and is_equal_approx(player._pose_offset_y(), initial_offset)
		if player.is_on_floor():
			break
		await physics_frame
	_check(peak_y < initial_y - 20.0 and player.is_on_floor(), "takeoff and landing still work")
	_check(stable, "takeoff and landing add no local body bounce")


func _finish() -> void:
	print("SHOULDER_TURN_CHECK ", "PASS" if failures.is_empty() else "FAIL", " ", failures)
	quit(0 if failures.is_empty() else 1)

