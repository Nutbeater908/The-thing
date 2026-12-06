extends SceneTree

var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(value: bool, label: String) -> void:
	if not value:
		failures.append(label)
		printerr("FAIL: ", label)


func _check_pose(part: PartData) -> void:
	var preview := LegGeometry.make_preview(part)
	if preview == null or preview.textures.size() != 3:
		_check(false, str(part.id) + " renders all three textures")
		return
	var spec := LegGeometry.from_part(part)
	var hip := preview.transforms[0] * spec.hip
	var upper_knee := preview.transforms[0] * spec.knee_upper
	var lower_knee := preview.transforms[1] * spec.knee_lower
	var lower_ankle := preview.transforms[1] * spec.ankle_shin
	var foot_ankle := preview.transforms[2] * spec.ankle_foot
	_check(hip.is_zero_approx(), str(part.id) + " hip at preview anchor")
	_check(upper_knee.is_equal_approx(lower_knee), str(part.id) + " knee matches after rotation")
	_check(lower_ankle.is_equal_approx(foot_ankle), str(part.id) + " ankle matches after rotation")
	_check(is_equal_approx(upper_knee.distance_to(hip), spec.upper_length), str(part.id) + " thigh preview matches world length")
	_check(is_equal_approx(lower_ankle.distance_to(lower_knee), spec.lower_length), str(part.id) + " shin preview matches world length")
	_check(upper_knee.x * float(part.knee_bend) > 0.0, str(part.id) + " uses the configured fold")
	for i in preview.textures.size():
		var bounds := preview.transforms[i] * Rect2(Vector2.ZERO, preview.textures[i].get_size())
		_check(preview.bounds.grow(0.01).encloses(bounds), str(part.id) + " thumbnail bounds enclose segment")


func _check_cards(container: Control) -> void:
	var count := 0
	for card in container.get_children():
		var part: PartData = card.part
		if part == null or part.category != PartData.Category.LOCOMOTION:
			continue
		count += 1
		var preview = card.get_node("%Preview")
		_check(preview._leg_pose != null and preview._leg_pose.textures.size() == 3, str(part.id) + " in " + str(container.name))
		_check(not card.get_node("%PreviewPlaceholder").visible, str(part.id) + " thumbnail suppresses placeholder")
	_check(count == 2, str(container.name) + " shows both leg variants")


func _capture(name: String) -> void:
	if "--capture" not in OS.get_cmdline_user_args():
		return
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image.save_png("res://" + name + ".png") == OK, "capture " + name)


func _run() -> void:
	var library := PartsLibrary.catalog()
	_check_pose(library[&"leg_standard"])
	_check_pose(library[&"leg_heavy"])
	var screen = load("res://scenes/assembly/assembly_workstation.tscn").instantiate()
	screen.configuration_path = "res://isolated-leg-preview-configs.json"
	root.add_child(screen)
	current_scene = screen
	for i in 4:
		await process_frame
	screen.get_node("%Search").text = "机械腿"
	screen.update_library()
	await process_frame
	_check_cards(screen.get_node("%Lists"))

	screen.select_part(library[&"chassis"])
	screen.view._on_left(screen.view.size * 0.5)
	var assembly: Assembly = screen.view.assembly
	_check(assembly.root_index() == 0, "place chassis")
	if assembly.root_index() == 0:
		screen.view.zoom = 1.4
		screen.view.pan = screen.view.size * 0.5 - (assembly.parts[0].position + Vector2(50.0, 171.0)) * screen.view.zoom
		screen.select_part(library[&"leg_heavy"])
		var hip := assembly.socket_position(0, &"hip")
		var free_cursor := hip + Vector2(192.0, -96.0)
		screen.view.held_rotation = 1
		screen.view._update_held(screen.view.world_to_screen(free_cursor))
		var off := SocketData.rotate_vec(screen.view.held.anchor.offset, 1)
		_check(screen.view.held_anchor == screen.view.snap_to_grid(free_cursor - off), "rotated held leg keeps its hip at the cursor")
		screen.view.held_rotation = 0
		var cursor: Vector2 = screen.view.world_to_screen(hip)
		screen.view._update_held(cursor)
		_check(screen.view.snap.get("socket") == &"hip", "held leg snaps to hip")
		screen.view._on_left(cursor)
		_check(assembly.parts.size() == 2 and assembly.parts[1].data.id == &"leg_heavy", "install held leg")
		_check(assembly.parts[1].position + assembly.parts[1].data.anchor.offset == hip, "installed hip matches chassis")
		screen.view.queue_redraw()
		await process_frame
		await _capture("leg-preview-list-check")
	screen.mode_grid = true
	screen.update_library()
	await process_frame
	_check_cards(screen.get_node("%Grids"))
	await _capture("leg-preview-grid-check")
	print("SEGMENTED_LEG_PREVIEW_CHECK ", "PASS" if failures.is_empty() else "FAIL", " failures=", failures)
	quit(0 if failures.is_empty() else 1)
