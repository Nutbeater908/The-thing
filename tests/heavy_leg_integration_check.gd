extends SceneTree

const WALK_SPEED := 325.0
var failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)
		printerr("FAIL: ", label)

func _run() -> void:
	var library := PartsLibrary.catalog()
	var heavy: PartData = library.get(&"leg_heavy")
	var standard: PartData = library.get(&"leg_standard")
	if heavy == null or standard == null:
		_check(false, "both legs load through the parts library")
		_finish()
		return
	_check(heavy.segment_textures.size() == 3 and heavy.audit().is_empty(), "heavy uses three valid textures")
	_check([heavy.mass, heavy.power, heavy.max_hp, heavy.cost] == [standard.mass, standard.power, standard.max_hp, standard.cost], "heavy keeps test baseline values")

	var workstation = load("res://scenes/assembly/assembly_workstation.tscn").instantiate()
	workstation.configuration_path = "res://isolated-heavy-leg-workstation.json"
	root.add_child(workstation)
	current_scene = workstation
	await process_frame
	_check(&"leg_heavy" in workstation.visible_ids, "heavy leg listed in current main workstation")
	workstation.select_part(library[&"chassis"])
	workstation.view._on_left(workstation.view.size * 0.5)
	_check(workstation.view.assembly.attach(heavy, 0, &"hip"), "heavy leg mounts to standard hip")
	var encoded := Blueprint.to_dict(workstation.view.assembly)
	_check(workstation.save_slot(0, "重装腿隔离验证"), "save heavy workbench configuration")
	workstation.clear_configuration()
	_check(workstation.load_slot(0) and Blueprint.to_dict(workstation.view.assembly) == encoded, "heavy workbench configuration round trip")
	workstation.queue_free()
	await process_frame

	var screen = load("res://scenes/assembly/assembly_screen.tscn").instantiate()
	root.add_child(screen)
	current_scene = screen
	screen._load_test_template()
	for leg in [standard, heavy, standard]:
		var assembly: Assembly = screen.current_assembly()
		assembly.remove(1)
		if not assembly.attach(leg, 0, &"hip"):
			_check(false, "mount " + str(leg.id))
			break
		screen._on_movement_trial()
		var room = current_scene
		var player = room.player
		for i in 20:
			await physics_frame
		_check(player.is_on_floor(), "grounded with " + str(leg.id))
		_check_pose(player, leg)
		if leg == heavy:
			await _check_heavy_motion(player, leg)
		room.return_to_build()
		await process_frame
		_check(current_scene == screen, "return to the same assembly screen")
	screen.queue_free()
	await process_frame
	_finish()

func _check_pose(player, leg: PartData) -> void:
	var tag := str(leg.id)
	_check(player._locomotion_part.data == leg, tag + " selected from the mounted assembly")
	_check(player._rigs.size() == 2, tag + " has two driven legs")
	var spec := LegGeometry.from_part(leg)
	_check(is_equal_approx(player._gait.stand_height, spec.standing_height(leg.standing_leg_ratio)), tag + " uses its own standing height")
	var step_height := leg.leg_step_height if leg.leg_step_height >= 0.0 else 48.0
	_check(is_equal_approx(player._gait.step_height, step_height), tag + " uses its own swing lift")
	_check(is_equal_approx(player._idle_hip_lift, leg.idle_leg_extension), tag + " applies idle extension")
	_check(absf(player._locomotion_part.anchor_position().y + player._gait.stand_height) < 0.01, tag + " bridge aligns foot to floor")
	for rig in player._rigs:
		_check(rig.segment_textures == leg.segment_textures, tag + " uses installed textures")
		_check(is_equal_approx(rig.segment_scale, spec.segment_scale), tag + " rendered segments use physical scale")
		var points: PackedVector2Array = rig._points
		_check(points.size() == 3, tag + " draws three pivots")
		if points.size() == 3:
			var side := (points[1] - points[0]).cross(points[2] - points[0])
			_check(side * float(leg.knee_bend) > 0.0, tag + " bends in resource direction")
			_check(absf(points[0].distance_to(points[1]) - spec.upper_length) < 0.02, tag + " thigh length")
			_check(absf(points[1].distance_to(points[2]) - spec.lower_length) < 0.02, tag + " shin length")
			var sole: Vector2 = player.to_global(points[2] + Vector2(0.0, spec.foot_offset.y))
			var query := PhysicsRayQueryParameters2D.create(
				sole - Vector2(0.0, 10.0), sole + Vector2(0.0, 10.0),
				player.collision_mask, [player.get_rid()]
			)
			var contact: Dictionary = player.get_world_2d().direct_space_state.intersect_ray(query)
			_check(not contact.is_empty() and absf(sole.y - contact.position.y) < 1.0, tag + " sole aligns with terrain")

func _check_heavy_motion(player, leg: PartData) -> void:
	player.tuning = player.tuning.duplicate()
	player.tuning.walk_speed = WALK_SPEED
	player.set_walk_intent(0.5)
	var saw_walk := false
	for i in 55:
		await physics_frame
		saw_walk = saw_walk or player._gait.state in [GaitController.State.NEAR_SWING, GaitController.State.FAR_SWING]
	_check(saw_walk, "heavy completes a walking swing")
	player.set_walk_intent(1.0)
	for i in 48:
		await physics_frame
	_check(player._gait.running, "heavy enters run")
	_check(absf(player._gait.run_step_height - 44.0) < 0.02, "heavy uses agreed run lift")
	player.set_walk_intent(0.0)
	for i in 45:
		await physics_frame
	_check(player.request_jump(), "heavy starts native jump")
	var airborne := false
	var landed := false
	var max_preload := 0.0
	var max_landing := 0.0
	for i in 110:
		await physics_frame
		airborne = airborne or not player.is_on_floor()
		landed = landed or (airborne and player.is_on_floor())
		if player._jump_phase == player.JumpPhase.CROUCH or player._jump_phase == player.JumpPhase.PUSH_OFF:
			max_preload = maxf(max_preload, player._body_offset_y)
		if player._jump_phase == player.JumpPhase.LAND:
			max_landing = maxf(max_landing, player._body_offset_y)
	_check(airborne and landed, "heavy takes off and lands")
	_check(absf(max_preload - 15.0) < 0.1 and absf(max_landing - 15.0) < 0.2, "heavy crouch and landing use 15 px compression")
	_check_pose(player, leg)

func _finish() -> void:
	print("HEAVY_LEG_INTEGRATION_CHECK ", "PASS" if failures.is_empty() else "FAIL", " failures=", failures)
	quit(0 if failures.is_empty() else 1)
