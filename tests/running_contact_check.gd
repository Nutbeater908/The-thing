extends SceneTree

var failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)
		printerr("FAIL: ", label)


func _run() -> void:
	var screen = load("res://scenes/assembly/assembly_workstation.tscn").instantiate()
	screen.configuration_path = "res://isolated-gait-contact-configs.json"
	root.add_child(screen)
	current_scene = screen
	await process_frame
	var assembly: Assembly = screen.current_assembly()
	_check(assembly.add_root(PartsLibrary.get_part(&"chassis")), "install test chassis")
	_check(assembly.attach(PartsLibrary.get_part(&"leg_heavy"), 0, &"hip"), "install forward knee leg")
	screen.get_node("%MovementTrial").pressed.emit()
	var room := current_scene
	if room == screen:
		_check(false, "enter movement range from workstation")
		_finish()
		return
	var player = room.player
	player.tuning = player.tuning.duplicate()
	var walking := await _measure(room, 130.0)
	var threshold := await _measure(room, 235.0)
	var running := await _measure(room, 325.0)
	var sprinting := await _measure(room, 1000.0)
	var slope := await _measure(room, 650.0, 1, 72, 44)
	_check(not walking.running and not threshold.running, "walking remains the low-speed gait")
	_check(running.running and sprinting.running, "both high speeds use the running gait")
	_check(running.span > threshold.span * 1.45, "running stride is clearly longer than brisk walking")
	_check(sprinting.span > threshold.span * 1.45, "sprint retains a longer stride than brisk walking")
	_check(sprinting.span > running.span * 1.15, "sprint expands the swing at fixed hip height")
	_check(slope.height_change > 60.0 and slope.running, "slope sample covers a running ascent")
	for entry in [walking, threshold, running, sprinting, slope]:
		var contact_minimum := 8 if entry.height_change > 60.0 else 14
		_check(entry.contacts >= contact_minimum, "enough consecutive ground contacts at %s" % entry.speed)
		_check(entry.slip < 0.12, "planted foot stays pinned at %s" % entry.speed)
		_check(entry.sole_gap < 0.2, "planted sole remains on terrain at %s" % entry.speed)
		_check(entry.cadence <= player.run_max_steps_per_second + 0.1, "running cadence stays capped at %s" % entry.speed)
		_check(entry.hip_error < 0.01, "movement preserves mounted hip height at %s" % entry.speed)
		print("GAIT_CONTACT ", entry)
	room.return_to_build()
	await process_frame
	_finish()


func _measure(room, speed: float, zone := 0, warmup := 110, frame_count := 88) -> Dictionary:
	var player = room.player
	room.respawn_at(zone)
	player.tuning.walk_speed = speed
	player.set_walk_intent(1.0)
	for i in warmup:
		await physics_frame
	var start_y: float = player.global_position.y
	var initial_phase: float = player._gait._run_phase
	var previous_phase := initial_phase
	var cycle_progress := 0.0
	var min_relative_x := INF
	var max_relative_x := -INF
	var max_slip := 0.0
	var max_hip_error := 0.0
	var max_sole_gap := 0.0
	var contacts := 0
	var previous_x := [0.0, 0.0]
	var previous_contact := [false, false]
	for i in frame_count:
		await physics_frame
		var gait: GaitController = player._gait
		if gait.running:
			cycle_progress += fposmod(gait._run_phase - previous_phase, 1.0)
		previous_phase = gait._run_phase
		for side in 2:
			var rig: LimbRig = player._rigs[side]
			var points: PackedVector2Array = rig._points
			max_hip_error = maxf(max_hip_error, absf(points[0].y - player._locomotion_part.anchor_position().y))
			var foot := points[2]
			var relative := foot.x - points[0].x
			min_relative_x = minf(min_relative_x, relative)
			max_relative_x = maxf(max_relative_x, relative)
			if rig.facing < 0.0:
				foot.x = rig.mirror_pivot - foot.x
			var sole: Vector2 = player.to_global(foot + Vector2(0.0, gait.sole_offset))
			var plant: bool
			if gait.running:
				plant = gait._near_run.planted if side == 0 else gait._far_run.planted
			else:
				plant = gait.state != (GaitController.State.NEAR_SWING if side == 0 else GaitController.State.FAR_SWING)
			if plant:
				var query := PhysicsRayQueryParameters2D.create(sole - Vector2(0, 4), sole + Vector2(0, 4), player.collision_mask, [player.get_rid()])
				var floor: Dictionary = player.get_world_2d().direct_space_state.intersect_ray(query)
				var gap := absf(sole.y - floor.position.y) if not floor.is_empty() else INF
				max_sole_gap = maxf(max_sole_gap, gap)
				if previous_contact[side]:
					max_slip = maxf(max_slip, absf(sole.x - previous_x[side]))
					contacts += 1
			previous_contact[side] = plant
			previous_x[side] = sole.x
	return {
		"speed": speed, "running": player._gait.running, "span": max_relative_x - min_relative_x,
		"hip_error": max_hip_error, "slip": max_slip, "contacts": contacts,
		"cadence": cycle_progress * 2.0 * 60.0 / frame_count, "sole_gap": max_sole_gap,
		"height_change": absf(player.global_position.y - start_y)
	}


func _finish() -> void:
	print("RUNNING_CONTACT_CHECK ", "PASS" if failures.is_empty() else "FAIL", " failures=", failures)
	quit(0 if failures.is_empty() else 1)
