
extends SceneTree

const ShotState = preload("res://scripts/arena/ranged_shot_state.gd")

var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)


func _run() -> void:
	var screen = load("res://scenes/assembly/assembly_workstation.tscn").instantiate()
	screen.configuration_path = "res://isolated-rifle-feedback-configs.json"
	root.add_child(screen)
	current_scene = screen
	await process_frame
	var button: Button = screen.get_node("%RifleFeedbackTrial")
	button.pressed.emit()
	check(current_scene == screen, "empty build stays at workstation")
	var assembly: Assembly = screen.current_assembly()
	assembly.add_root(PartsLibrary.get_part(&"chassis"))
	assembly.attach(PartsLibrary.get_part(&"leg_heavy"), 0, &"hip")
	button.pressed.emit()
	var room = current_scene
	await physics_frame
	check(room._fire() == &"unarmed", "missing rifle produces no shot")
	check(not room.muzzle_flash.visible, "missing rifle produces no flash")
	check(not room.burst_tuning.visible and not room.rate_controls.visible and not room.range_controls.visible and not room.shot_range_controls.visible, "unarmed trial hides shot controls")
	room.return_to_build()
	await process_frame
	assembly.attach(PartsLibrary.get_part(&"rifle_shoulder"), 0, &"shoulder")
	var original := Blueprint.to_dict(assembly)
	button.pressed.emit()
	room = current_scene
	for i in 4:
		await physics_frame
	var player = room.player
	var stock: RangedWeaponData = PartsLibrary.get_part(&"rifle_shoulder").ranged_weapon
	check(stock.fire_mode == RangedWeaponData.FireMode.FULL_AUTO, "T-R75 is fully automatic")
	check(room.rate_slider.min_value == 50.0 and room.rate_slider.max_value == 900.0, "standard slider range is 50 to 900")
	check(room.rate_slider.value == 650.0 and stock.rounds_per_minute == 650.0, "trial starts at the weapon's native rate")
	check(room.shot_range_slider.value == 2500.0 and room.weapon.range_px == 2500.0, "maximum shot range starts at the resource value")
	check_shot_distance(room)
	check_weapon_state(stock)
	check_burst_panel(room, stock)
	check(not room.trace_toggle.button_pressed and not room.shot_traces.visible, "shot trace display starts off")
	player.facing = 1.0
	player._update_mounted_aim(room.metal_target.global_position)
	var firing_origin: Vector2 = player.to_global(player._mounted_muzzle_transform().origin)
	check(room._fire() == &"metal", "first shot hits the metal target")
	check(room.target_hits == 1 and is_equal_approx(room.target_damage, stock.shot_damage_scale), "near target records full damage")
	check(room.shot_traces.get_child_count() == 0, "disabled display does not create a trace")
	check(is_zero_approx(room.shot_state.pitch_degrees(room._shot_clock)) and room.shot_state.mount_slide(room._shot_clock) > 0.0, "the accepted shot applies recoil after resolving")
	check(room.muzzle_flash.visible and room.muzzle_flash.is_playing(), "shot plays muzzle animation")
	check(room.shot_audio.SHOT.resource_path.ends_with("/full_power_heavy_01.wav") and count_shot_sounds(room) == 1, "full-power shot is queued")
	check(not has_sound(room, "impact-metal.wav", -4.0), "impact sound waits for the queued shot")
	check(room.muzzle_flash.global_position.is_equal_approx(firing_origin), "flash starts at the firing muzzle before recoil")
	var metal_hit := find_impact(room, room.METAL)
	var plate_face: float = room.metal_target.global_position.x - room._target_half_width
	check(metal_hit != null and absf(metal_hit.global_position.x - plate_face) < 0.05, "metal impact starts at the collider face")
	check(room._fire() == &"cooldown", "repeated shot respects interval")
	check(await wait_until(func(): return has_sound(room, "impact-metal.wav", -4.0), 24), "metal impact plays at the existing gain")
	for i in 28:
		await physics_frame
	check(not room.muzzle_flash.visible and not is_instance_valid(metal_hit), "flash and impact clean up after the burst")
	player.facing = 1.0
	player._update_mounted_aim(Vector2(375, 550))
	check(room._fire() == &"terrain", "floor hit selects terrain feedback")
	var terrain_hit := find_impact(room, room.TERRAIN)
	check(terrain_hit != null and absf(terrain_hit.global_position.y - 550.0) < 0.05, "terrain impact starts at surface")
	check(await wait_until(func(): return has_sound(room, "impact-packed-earth.wav", -2.5), 24), "packed-earth impact plays at the existing gain")
	for i in 28:
		await physics_frame
	player.facing = -1.0
	player._update_mounted_aim(Vector2(-300, -400))
	check(room._fire() == &"miss", "empty space still fires without an impact")
	check(find_impact(room, room.TERRAIN) == null and find_impact(room, room.METAL) == null, "miss has no impact animation")
	check(await wait_until(func(): return audio_is_idle(room), 90), "shot playback stops and impact players clean up after their tails")
	await check_range_trial(room, stock)
	await physics_frame
	player.facing = 1.0
	player._update_mounted_aim(Vector2(560, 253))
	room.rate_slider.value = 50.0
	check(room.effective_rpm == 50.0 and stock.rounds_per_minute == 650.0, "slider changes trial cadence without changing weapon")
	room.shot_pending = true
	room._advance_trigger(0.0, true)
	var after_first := count_shot_sounds(room)
	for tick in 71:
		room._advance_trigger(1.0 / 60.0, true)
	check(count_shot_sounds(room) == after_first, "50 RPM holds for 71 physics ticks")
	room._advance_trigger(1.0 / 60.0, true)
	check(count_shot_sounds(room) == after_first + 1, "held trigger fires after 1.2 seconds at the slider minimum")
	var after_second := count_shot_sounds(room)
	room.rate_slider.value = 650.0
	for tick in 30:
		room._advance_trigger(1.0 / 60.0, false)
	check(count_shot_sounds(room) == after_second, "released trigger stops automatic fire")
	room.shot_pending = true
	room._advance_trigger(0.0, false)
	check(count_shot_sounds(room) == after_second + 1, "quick press still fires a single round")
	var before_burst := count_shot_sounds(room)
	for tick in 17:
		room._advance_trigger(1.0 / 60.0, true)
	check(count_shot_sounds(room) == before_burst + 3, "650 RPM keeps fractional cooldown and repeats the same shot sample")
	var starts: Array[int] = room.shot_audio._starts
	if starts.size() == before_burst + 3:
		var interval := float(room.shot_audio.SHOT.mix_rate) * 60.0 / 650.0
		for i in range(before_burst, starts.size()):
			check(absf(float(starts[i] - starts[i - 1]) - interval) < 1.0, "650 RPM shots reach the mixer one sample interval apart")
	check(await wait_until(func(): return audio_is_idle(room), 210), "queued burst and impacts finish")
	room.return_to_build()
	await process_frame
	check(current_scene == screen and Blueprint.to_dict(assembly) == original, "return preserves assembly")
	await check_other_weapon(screen, button, assembly)
	print("RIFLE_FEEDBACK_CHECK ", "PASS" if failures.is_empty() else "FAIL", " ", failures)
	quit(0 if failures.is_empty() else 1)


func check_other_weapon(screen, button: Button, assembly: Assembly) -> void:
	var alternate := PartsLibrary.get_part(&"rifle_shoulder").duplicate(true) as PartData
	alternate.id = &"test_other_weapon"
	alternate.ranged_weapon = alternate.ranged_weapon.duplicate() as RangedWeaponData
	alternate.ranged_weapon.rounds_per_minute = 1050.0
	alternate.ranged_weapon.fire_mode = RangedWeaponData.FireMode.SEMI_AUTO
	alternate.ranged_weapon.effective_range_px = 220.0
	alternate.ranged_weapon.range_px = 400.0
	alternate.ranged_weapon.body_recoil_speed = 40.0
	assembly.remove(2)
	check(assembly.attach(alternate, 0, &"shoulder"), "mount a different ranged weapon")
	button.pressed.emit()
	var room = current_scene
	await physics_frame
	check(room != screen and room.rate_slider.max_value == 1050.0, "slider ceiling rises to another weapon's native rate")
	check(room.rate_slider.value == 1050.0, "new trial initializes from the other weapon's native rate")
	check(room.range_slider.max_value == 480.0 and room.shot_range_slider.value == 400.0 and room.shot_range_value.text.contains("220"), "range controls adapt to the equipped weapon")
	room.player.facing = 1.0
	room.player._update_mounted_aim(room.metal_target.global_position)
	room.rate_slider.value = 750.0
	var before := count_shot_sounds(room)
	room.shot_pending = true
	room._advance_trigger(0.0, true)
	check(count_shot_sounds(room) == before + 1, "semi-auto fires on press")
	check(room.player.external_velocity.x < 0.0, "weapons can opt into mass-adjusted body recoil")
	var after := count_shot_sounds(room)
	for tick in 24:
		room._advance_trigger(1.0 / 60.0, true)
	check(count_shot_sounds(room) == after, "holding a semi-auto does not repeat")
	check(alternate.ranged_weapon.rounds_per_minute == 1050.0, "test override leaves the other weapon data intact")
	var pending_audio: AudioStreamPlayer = room.shot_audio
	room.return_to_build()
	for i in 12:
		await physics_frame
	check(not is_instance_valid(pending_audio), "returning with a queued shot frees the audio player")


func check_weapon_state(weapon: RangedWeaponData) -> void:
	var state := ShotState.new(weapon)
	var steady := state.spread_degrees(0.0, 0.0, false)
	check(is_equal_approx(steady, weapon.base_spread_deg), "first shot uses base spread")
	check(is_zero_approx(state.pitch_degrees(0.0)), "barrel stays steady before firing")
	check(weapon.full_damage_range() == 1550.0 and weapon.range_px == 2500.0, "T-R75 uses the intended default range profile")
	check(is_equal_approx(state.spread_degrees(0.0, 1.0, true) - steady, weapon.movement_spread_deg + weapon.airborne_spread_deg), "running and air change accuracy")
	var interval := 60.0 / weapon.rounds_per_minute
	for i in 9:
		state.record_shot(float(i) * interval)
	var last := 8.0 * interval
	check(is_equal_approx(state.spread_degrees(last, 0.0, false) - steady, weapon.max_burst_spread_deg), "burst spread grows and caps")
	check(is_equal_approx(state.spread_degrees(last + weapon.spread_recovery_delay * 0.5, 0.0, false), steady + weapon.max_burst_spread_deg), "held bloom stays until recovery delay")
	var burst := ShotState.new(weapon)
	burst.rng.seed = 231
	var upward := 0
	var downward := 0
	var mean_pitch := 0.0
	for i in 300:
		var now := i * interval
		var before := burst.pitch_degrees(now)
		burst.record_shot(now)
		check(is_equal_approx(before, burst.pitch_degrees(now)), "each impulse preserves the instantaneous barrel direction")
		var pitch := burst.pitch_degrees(now + 0.025)
		upward += int(pitch > 0.01)
		downward += int(pitch < -0.01)
		mean_pitch += pitch / 300.0
		for j in 10:
			check(absf(burst.pitch_degrees(now + j * interval / 10.0)) <= weapon.barrel_sway_max_deg, "sampled barrel angles stay bounded")
	check(upward > downward and downward > 0 and mean_pitch > 0.0, "bursts wander in both directions with an overall upward bias")
	print("BURST_SAMPLE up=", upward, " down=", downward, " mean_deg=", mean_pitch)
	var settled := last + 1.0
	check(is_equal_approx(state.spread_degrees(settled, 0.0, false), steady) and is_zero_approx(state.pitch_degrees(settled)) and is_zero_approx(state.mount_slide(settled)), "spread and barrel pose return to neutral")
	state.rng.seed = 21
	for i in 100:
		check(absf(state.sample_spread_radians(steady)) <= deg_to_rad(steady), "each sampled shot stays inside spread")
	check(is_equal_approx(weapon.damage_at(weapon.full_damage_range()), weapon.shot_damage_scale), "effective range remains full damage")
	check(is_equal_approx(weapon.damage_at(weapon.range_px), weapon.shot_damage_scale * weapon.min_range_damage_multiplier), "maximum range retains the configured minimum damage")
	check(is_zero_approx(weapon.damage_at(weapon.range_px + 1.0)), "past maximum range does no damage")


func check_burst_panel(room, stock: RangedWeaponData) -> void:
	var toggle: Button = room.get_node("HUD/BurstTuning/Toggle")
	check(not room.burst_panel.visible, "burst panel starts collapsed")
	toggle.button_pressed = true
	check(room.burst_panel.is_visible_in_tree(), "burst controls expand")
	for row in room.burst_rows.get_children():
		if row is HBoxContainer:
			var slider: HSlider = row.get_node("Slider")
			var scale_factor := float(slider.get_meta("display_scale"))
			var original := float(stock.get(row.name))
			check(is_equal_approx(slider.value, original * scale_factor), "panel reads equipped weapon defaults")
			slider.value = slider.min_value
			check(is_equal_approx(float(room.weapon.get(row.name)), slider.value / scale_factor), "panel controls the live trial weapon")
			check(is_equal_approx(float(stock.get(row.name)), original), "tuning leaves stock untouched")
	var rows: VBoxContainer = room.burst_rows
	rows.get_node("barrel_up_chance/Slider").value = 100
	rows.get_node("barrel_impulse_deg_s/Slider").value = 120
	rows.get_node("barrel_sway_max_deg/Slider").value = 0.1
	room.shot_state.rng.seed = 231
	for i in 30:
		room.shot_state.record_shot(room._shot_clock)
	var extreme: float = room.shot_state.pitch_degrees(room._shot_clock + 0.01)
	check(extreme > 0.09 and extreme <= 0.1, "maximum impulses respect a small live limit with equal time constants")
	rows.get_node("Reset").pressed.emit()
	for field in room._burst_defaults:
		check(is_equal_approx(float(room.weapon.get(field)), float(stock.get(field))), "reset restores each stock parameter")
	check(is_zero_approx(room.shot_state.pitch_degrees(room._shot_clock + 0.02)), "reset also settles the barrel")
	# 面板验证里的合成射击不应影响接下来的首发和音频测试。
	room.shot_state = ShotState.new(room.weapon)
	toggle.button_pressed = false


func check_range_trial(room, weapon: RangedWeaponData) -> void:
	var slider: HSlider = room.range_slider
	var target: StaticBody2D = room.metal_target
	var original := slider.value
	check(slider.visible and slider.max_value > weapon.range_px, "target slider spans effective and beyond maximum range")
	room.trace_toggle.button_pressed = true
	check(room.shot_traces.visible, "switch enables shot trace display")
	slider.value = (weapon.full_damage_range() + weapon.range_px) / 2.0
	check(is_equal_approx(target.global_position.x, room._range_origin_x + slider.value + room._target_half_width), "slider immediately moves the metal collider and visual")
	check(room.target_hits == 0 and room.target_damage == 0.0, "new target distance clears prior measurements")
	for i in 2:
		await physics_frame
	room.player.facing = 1.0
	room.player._update_mounted_aim(target.global_position)
	check(room._fire() == &"metal", "shot can hit beyond effective range")
	var hit_trace: Line2D = room.shot_traces.get_child(0) as Line2D if room.shot_traces.get_child_count() > 0 else null
	var impact := find_impact(room, room.METAL)
	check(hit_trace != null and impact != null and room.shot_traces.to_global(hit_trace.points[1]).is_equal_approx(impact.global_position), "hit trace ends at the actual impact")
	check(room.last_hit_distance > weapon.full_damage_range() and room.last_hit_distance < weapon.range_px, "shot records its actual traveled distance")
	check(is_equal_approx(room.target_damage, weapon.damage_at(room.last_hit_distance)) and room.target_damage < weapon.shot_damage_scale, "far target records reduced damage")
	slider.value = slider.max_value
	check(room.range_value.text.contains("超出最大射程"), "slider identifies the out-of-range segment")
	check(await wait_until(func(): return room.shot_traces.get_child_count() == 0, 30), "a visible trace fades and removes itself")
	room.player.facing = 1.0
	room.player._update_mounted_aim(target.global_position)
	# 固定种子构造一段连射，用实际枪管和轨迹核对出射方向。
	var sample_time: float = room._shot_clock + 0.3
	room.shot_state.rng.seed = 231
	room._shot_clock = sample_time
	for i in range(5, 0, -1):
		room.shot_state.record_shot(sample_time - i * 0.05)
	var recoil: float = room.shot_state.pitch_degrees(sample_time)
	room.player.facing = -1.0
	room.player._update_mounted_aim(room.player.global_position + Vector2(-1800, -80))
	room.player.set_mounted_recoil(0.0, 0.0)
	var left_axis: Vector2 = room.player._mounted_muzzle_transform().x
	room._apply_mount_pose(sample_time)
	var left_bore: Vector2 = room.player._mounted_muzzle_transform().x
	check(is_equal_approx(left_axis.angle_to(left_bore), deg_to_rad(recoil)), "facing left mirrors the barrel rotation")
	room.player.facing = 1.0
	room.player._update_mounted_aim(target.global_position)
	room.player.set_mounted_recoil(0.0, 0.0)
	var base_axis: Vector2 = room.player.global_transform.basis_xform(room.player._mounted_transform().x)
	room._apply_mount_pose(sample_time)
	var barrel: Transform2D = room.player.global_transform * room.player._mounted_muzzle_transform()
	var half_angle := deg_to_rad(room._spread_degrees(sample_time))
	check(absf(recoil) > 0.001 and is_equal_approx(base_axis.angle_to(barrel.x), -deg_to_rad(recoil)), "burst sway visibly rotates the mounted barrel")
	check(room._fire() == &"miss" and room.target_hits == 0, "hit scan stops before the out-of-range target")
	var traces: Array[Node] = room.shot_traces.get_children()
	var miss_trace := traces.back() as Line2D if not traces.is_empty() else null
	check(miss_trace != null and is_equal_approx(miss_trace.points[0].distance_to(miss_trace.points[1]), weapon.range_px), "miss trace ends at maximum range")
	if miss_trace != null:
		var origin: Vector2 = room.shot_traces.to_global(miss_trace.points[0])
		var end: Vector2 = room.shot_traces.to_global(miss_trace.points[1])
		check(origin.is_equal_approx(barrel.origin) and absf(barrel.x.angle_to(end - origin)) <= half_angle + 0.00001, "the ray starts at the animated muzzle and only accuracy perturbs its direction")
	room.trace_toggle.button_pressed = false
	check(not room.shot_traces.visible, "switch immediately hides existing traces")
	await process_frame
	check(room.shot_traces.get_child_count() == 0, "switch disposes of existing traces")
	# The same target changes from a miss to a hit as only the test range increases.
	var fixed_target := target.global_position
	room.shot_range_slider.value = 3500.0
	check(target.global_position.is_equal_approx(fixed_target), "changing shot range keeps the target's position")
	check(room.weapon.range_px == 3500.0 and is_equal_approx(room.weapon.full_damage_range(), 2170.0), "shot override scales the full-damage range")
	check(weapon.range_px == 2500.0 and weapon.full_damage_range() == 1550.0, "shot override leaves the weapon resource intact")
	for i in 12:
		await physics_frame
	room.player.facing = 1.0
	room.player._update_mounted_aim(target.global_position)
	check(room._fire() == &"metal" and room.target_damage > 0.0, "increased maximum range reaches the previously unreachable target")
	room.shot_range_slider.value = 2500.0
	check(target.global_position.is_equal_approx(fixed_target) and room.range_value.text.contains("超出最大射程"), "decreasing range retains the far target and updates the estimate")
	slider.value = original
	check(await wait_until(func(): return audio_is_idle(room), 120), "range probes finish before cadence checks")


func check_shot_distance(room) -> void:
	var camera: Camera2D = room.camera
	var player: Node2D = room.player
	var origin := camera.global_position
	var offset := camera.offset
	camera.global_position = player.global_position
	camera.offset = Vector2.ZERO
	camera.force_update_scroll()
	room._update_shot_gain()
	var near: float = room.shot_audio.volume_db
	check(is_equal_approx(near, -3.5), "centered camera retains the original shot gain")
	player.facing = 1.0
	room.player._update_mounted_aim(player.global_position + Vector2(200, 40))
	room._update_shot_gain()
	var near_aim: float = room.shot_audio.volume_db
	room.player._update_mounted_aim(player.global_position + Vector2(5000, -2300))
	room._update_shot_gain()
	check(is_equal_approx(room.shot_audio.volume_db, near_aim), "aim distance and direction leave shot gain unchanged")

	camera.offset = Vector2(1280, 0)
	camera.force_update_scroll()
	room._update_shot_gain()
	var normal_lead: float = room.shot_audio.volume_db
	check(normal_lead < near and normal_lead > near - 1.0, "normal camera lead has less than 1 dB of falloff")
	camera.offset = Vector2(2350, 0)
	camera.force_update_scroll()
	room._update_shot_gain()
	var observe: float = room.shot_audio.volume_db
	check(observe < normal_lead and observe > near - 6.0, "wide camera lead remains audible")
	camera.offset = Vector2(4000, 0)
	camera.force_update_scroll()
	room._update_shot_gain()
	check(is_equal_approx(room.shot_audio.volume_db, near - 6.0), "far camera distance caps falloff at 6 dB")

	camera.global_position = origin
	camera.offset = offset
	camera.force_update_scroll()
	room._update_shot_gain()


func wait_until(condition: Callable, ticks: int) -> bool:
	for i in ticks:
		if condition.call():
			return true
		await physics_frame
	return condition.call()


func audio_is_idle(room: Node) -> bool:
	return not room.shot_audio.playing and not room.get_children().any(
		func(child: Node): return child is AudioStreamPlayer2D
	)


func count_shot_sounds(room: Node) -> int:
	return room.shot_audio._starts.size()


func has_sound(room: Node, filename: String, gain_db: float) -> bool:
	for child in room.get_children():
		if child is AudioStreamPlayer2D and child.playing and child.stream.resource_path == "res://audio/rifle/selected-v1/" + filename:
			if is_equal_approx(child.volume_db, gain_db):
				return true
	return false


func find_impact(room: Node, frames: SpriteFrames) -> AnimatedSprite2D:
	for child in room.get_children():
		if child is AnimatedSprite2D and child.sprite_frames == frames:
			return child
	return null

