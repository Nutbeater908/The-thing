extends "res://scripts/prototypes/movement_range_2d.gd"

const DEFAULT_MAX_TEST_RPM := 900.0
const MIN_TEST_RANGE := 100.0
const DEFAULT_MAX_TEST_RANGE := 4000.0
const TIMER_EPSILON := 0.00001
const TRACE_LIFETIME := 0.3
const TERRAIN_MASK := 1 << 8
const METAL_MASK := 1 << 11
const METAL = preload("res://resources/effects/rifle-metal-impact.tres")
const TERRAIN = preload("res://resources/effects/rifle-terrain-impact.tres")
const METAL_SOUND = preload("res://audio/rifle/selected-v1/impact-metal.wav")
const TERRAIN_SOUND = preload("res://audio/rifle/selected-v1/impact-packed-earth.wav")
const ShotAudio = preload("res://scripts/prototypes/rifle_shot_audio.gd")
const ShotState = preload("res://scripts/arena/ranged_shot_state.gd")

@onready var muzzle_flash: AnimatedSprite2D = $MuzzleFlash
@onready var shot_audio: ShotAudio = $ShotAudio
@onready var rate_controls: HBoxContainer = $HUD/Margin/Box/FireRate
@onready var rate_slider: HSlider = $HUD/Margin/Box/FireRate/Slider
@onready var rate_value: Label = $HUD/Margin/Box/FireRate/Value
@onready var shot_range_controls: HBoxContainer = $HUD/Margin/Box/TestRange
@onready var shot_range_slider: HSlider = $HUD/Margin/Box/TestRange/Slider
@onready var shot_range_value: Label = $HUD/Margin/Box/TestRange/Value
@onready var range_controls: HBoxContainer = $HUD/Margin/Box/TargetDistance
@onready var range_slider: HSlider = $HUD/Margin/Box/TargetDistance/Slider
@onready var range_value: Label = $HUD/Margin/Box/TargetDistance/Value
@onready var trace_toggle: CheckButton = $HUD/Margin/Box/TargetDistance/TraceToggle
@onready var shot_traces: Node2D = $ShotTraces
@onready var burst_tuning: VBoxContainer = $HUD/BurstTuning
@onready var burst_panel: PanelContainer = $HUD/BurstTuning/Panel
@onready var burst_rows: VBoxContainer = $HUD/BurstTuning/Panel/Rows
var _burst_defaults: Dictionary[StringName, float] = {}

@onready var aim_status: Label = $HUD/Margin/Box/AimStatus
@onready var aim_reticle: Node2D = $HUD/AimReticle
@onready var metal_target: StaticBody2D = $MetalTarget
@onready var target_shape: CollisionShape2D = $MetalTarget/TargetShape

var weapon: RangedWeaponData
var effective_rpm := 0.0
var shot_state: ShotState
var target_hits := 0
var target_damage := 0.0
var last_hit_distance := 0.0
var last_hit_damage := 0.0
var _full_damage_range_fraction := 1.0
var _range_origin_x := 0.0
var _target_half_width := 0.0

var shot_pending := false
var trigger_held := false
var shot_cooldown := 0.0
var _shot_clock := 0.0


func _ready() -> void:
	super._ready()
	muzzle_flash.animation_finished.connect(muzzle_flash.hide)
	get_window().focus_exited.connect(_clear_trigger)
	rate_slider.value_changed.connect(_set_test_rpm)
	shot_range_slider.value_changed.connect(_set_test_range)
	range_slider.value_changed.connect(_set_target_distance)
	trace_toggle.toggled.connect(_toggle_shot_traces)
	$HUD/BurstTuning/Toggle.toggled.connect(burst_panel.set_visible)
	burst_rows.get_node("Reset").pressed.connect(_reset_burst_tuning)
	aim_reticle.draw.connect(_draw_aim_reticle)
	notice.text = "瞄准金属靶、地面或空处，比较反馈。"


func _setup_shooting_trial() -> void:
	super._setup_shooting_trial()
	$HUD/Margin/Box/Title.text = "射击测试场"
	$HUD/Margin/Box/Instructions.text = "鼠标瞄准 · 左键开火 · A/D 跑动 · 空格跳跃 · R 复位 · Esc 返回"
	var mount: AssemblyBridge.Placed = player._aimed_mount
	var equipped: RangedWeaponData = mount.data.ranged_weapon if mount != null else null
	weapon = equipped.duplicate() as RangedWeaponData if equipped != null else null
	rate_controls.visible = weapon != null
	shot_range_controls.visible = weapon != null
	range_controls.visible = weapon != null
	aim_status.visible = weapon != null
	burst_tuning.visible = weapon != null
	if weapon == null:
		body_label.text = "未装远程武器，可测试移动。"
		return
	shot_state = ShotState.new(weapon)
	_setup_burst_tuning()
	body_label.text = mount.data.display_name
	_full_damage_range_fraction = weapon.full_damage_range() / weapon.range_px
	shot_range_slider.min_value = minf(MIN_TEST_RANGE, weapon.range_px)
	shot_range_slider.max_value = maxf(DEFAULT_MAX_TEST_RANGE, weapon.range_px)
	shot_range_slider.set_value_no_signal(weapon.range_px)
	_update_test_range_label()
	rate_slider.min_value = RangedWeaponData.MIN_RPM
	rate_slider.max_value = maxf(DEFAULT_MAX_TEST_RPM, weapon.rounds_per_minute)
	rate_slider.set_value_no_signal(weapon.rounds_per_minute)
	_set_test_rpm(rate_slider.value)

	# 固定靶道原点在出生位置的枪口站位，机体移动时靶位保持在场景里。
	var plate := target_shape.shape as RectangleShape2D
	_target_half_width = plate.size.x * 0.5
	_range_origin_x = checkpoints[0].global_position.x + mount.anchor_position().x + mount.data.mounted_muzzle_offset.x
	range_slider.min_value = maxf(1.0, minf(50.0, floorf(weapon.range_px * 0.25)))
	range_slider.max_value = maxf(100.0, ceilf(weapon.range_px * 1.2))
	range_slider.set_value_no_signal(metal_target.global_position.x - _target_half_width - _range_origin_x)
	_set_target_distance(range_slider.value)


func _setup_burst_tuning() -> void:
	for row in burst_rows.get_children():
		if row is HBoxContainer:
			var field := row.name
			var slider: HSlider = row.get_node("Slider")
			_burst_defaults[field] = weapon.get(field)
			_show_burst_value(row)
			slider.value_changed.connect(_change_burst_value.bind(row))


func _show_burst_value(row: HBoxContainer) -> void:
	var slider: HSlider = row.get_node("Slider")
	var value := float(weapon.get(row.name)) * float(slider.get_meta("display_scale"))
	slider.set_value_no_signal(value)
	var label: Label = row.get_node("Value")
	label.text = String.num(value, step_decimals(slider.step)) + str(slider.get_meta("unit"))


func _change_burst_value(value: float, row: HBoxContainer) -> void:
	var slider: HSlider = row.get_node("Slider")
	shot_state.sync_barrel(_shot_clock)
	weapon.set(row.name, value / float(slider.get_meta("display_scale")))
	if weapon.barrel_sway_max_deg <= 0.0:
		shot_state.reset_barrel(_shot_clock)
	_show_burst_value(row)


func _reset_burst_tuning() -> void:
	for field in _burst_defaults:
		weapon.set(field, _burst_defaults[field])
		_show_burst_value(burst_rows.get_node(NodePath(field)))
	shot_state.reset_barrel(_shot_clock)


func _set_target_distance(distance: float) -> void:
	if weapon == null:
		return
	metal_target.global_position.x = _range_origin_x + distance + _target_half_width
	_refresh_target_measurement()
	notice.text = "已移动金属靶，重新计数。"


func _set_test_range(distance: float) -> void:
	if weapon == null:
		return
	weapon.range_px = distance
	weapon.effective_range_px = distance * _full_damage_range_fraction
	# 只延长靶道可选范围，缩短武器射程时原来的靶位仍可用于对照。
	range_slider.max_value = maxf(range_slider.max_value, ceilf(distance * 1.2))
	_update_test_range_label()
	_refresh_target_measurement()
	notice.text = "已调整测试射程，金属靶留在原位。"


func _update_test_range_label() -> void:
	shot_range_value.text = "最大 %.0f px · 有效 %.0f px" % [weapon.range_px, weapon.full_damage_range()]


func _refresh_target_measurement() -> void:
	target_hits = 0
	target_damage = 0.0
	var distance := range_slider.value
	if distance > weapon.range_px:
		range_value.text = "%.0f px · 超出最大射程" % distance
	else:
		range_value.text = "%.0f px · 预计威力 %.0f%%" % [distance, weapon.damage_at(distance) / maxf(weapon.shot_damage_scale, 0.001) * 100.0]


func _toggle_shot_traces(enabled: bool) -> void:
	shot_traces.visible = enabled
	if not enabled:
		for trace in shot_traces.get_children():
			trace.hide()
			trace.queue_free()


func _set_test_rpm(rpm: float) -> void:
	if weapon == null:
		return
	if effective_rpm > 0.0:
		shot_cooldown *= effective_rpm / rpm
	effective_rpm = rpm
	rate_value.text = "%.0f RPM" % rpm


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		shot_pending = true
		trigger_held = true
		get_viewport().set_input_as_handled()
		return
	super._unhandled_input(event)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	trigger_held = trigger_held and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	_advance_trigger(delta, trigger_held)


func _clear_trigger() -> void:
	trigger_held = false
	shot_pending = false


func _advance_trigger(delta: float, held: bool) -> void:
	_shot_clock += delta
	var automatic := held and weapon != null and weapon.fire_mode == RangedWeaponData.FireMode.FULL_AUTO
	shot_audio.keep_timeline = automatic
	if shot_cooldown > 0.0:
		shot_cooldown -= delta
	var should_fire := shot_pending or automatic
	shot_pending = false
	if not should_fire or shot_cooldown > TIMER_EPSILON:
		shot_cooldown = maxf(0.0, shot_cooldown)
		return
	if not automatic:
		shot_cooldown = 0.0
	# Carry the fractional interval so 650 RPM is not rounded to 600 by a 60 Hz tick.
	while shot_cooldown <= TIMER_EPSILON:
		match _fire():
			&"metal": notice.text = "命中金属靶 · %.0f px · 本发 %.2f · 累计 %d 发 / %.2f" % [
				last_hit_distance, last_hit_damage, target_hits, target_damage
			]
			&"terrain": notice.text = "命中地形"
			&"miss": notice.text = "未命中"
			&"unarmed":
				trigger_held = false
				notice.text = "先在整备站装上远程武器。"
				break
			&"cooldown": break
		if not automatic:
			break


func _process(delta: float) -> void:
	super._process(delta)
	_update_shot_gain()
	if shot_state == null:
		return
	_apply_mount_pose(_shot_clock)
	aim_status.text = "散布 ±%.2f° · 枪口偏角 %+.2f°（上扬为正）" % [
		_spread_degrees(_shot_clock), shot_state.pitch_degrees(_shot_clock)
	]
	aim_reticle.queue_redraw()
	if muzzle_flash.visible and player._aimed_mount != null:
		muzzle_flash.global_transform = player.global_transform * player._mounted_muzzle_transform()


func _update_shot_gain() -> void:
	# Use the actual view center after camera scroll and a stable point on the machine.
	shot_audio.update_listener_distance(camera.get_screen_center_position().distance_to(player.global_position))


func _spread_degrees(time: float) -> float:
	var speed_fraction := absf(player.get_real_velocity().x) / maxf(player.tuning.walk_speed, 1.0)
	return shot_state.spread_degrees(time, speed_fraction, not player.is_on_floor())


func _apply_mount_pose(time: float) -> void:
	var upward_pitch := shot_state.pitch_degrees(time)
	player.set_mounted_recoil(deg_to_rad(upward_pitch), shot_state.mount_slide(time))


func _draw_aim_reticle() -> void:
	if shot_state == null or leaving:
		return
	var mouse := get_viewport().get_mouse_position()
	if burst_panel.is_visible_in_tree() and burst_panel.get_global_rect().has_point(mouse):
		return
	if $HUD/BurstTuning/Toggle.get_global_rect().has_point(mouse):
		return
	if rate_slider.get_global_rect().has_point(mouse) or shot_range_slider.get_global_rect().has_point(mouse) or range_controls.get_global_rect().has_point(mouse):
		return
	var muzzle: Transform2D = player.global_transform * player._mounted_muzzle_transform()
	var forward := muzzle.x.normalized()
	var depth := (get_global_mouse_position() - muzzle.origin).dot(forward)
	if depth <= 0.0:
		return
	var canvas := get_viewport().get_canvas_transform()
	var center := canvas * (muzzle.origin + forward * depth)
	var half_angle := deg_to_rad(_spread_degrees(_shot_clock))
	var edge := canvas * (muzzle.origin + (forward + forward.orthogonal() * tan(half_angle)) * depth)
	var radius := 5.0 + minf(center.distance_to(edge), 85.0)
	var mark := Color(0.92, 0.8, 0.58, 0.9)
	aim_reticle.draw_arc(center, radius, 0.0, TAU, 28, mark, 1.0, true)
	aim_reticle.draw_circle(center, 1.5, mark)


func _fire() -> StringName:
	if leaving or weapon == null:
		return &"unarmed"
	if shot_cooldown > TIMER_EPSILON:
		return &"cooldown"
	var shot_time := _shot_clock + minf(shot_cooldown, 0.0)
	shot_cooldown += 60.0 / effective_rpm
	_apply_mount_pose(_shot_clock)
	var muzzle: Transform2D = player.global_transform * player._mounted_muzzle_transform()
	muzzle_flash.global_transform = muzzle
	muzzle_flash.show()
	muzzle_flash.stop()
	muzzle_flash.play()
	var sound_delay := shot_audio.schedule(shot_time)

	# 用本发的枪口与散布做判定，本发产生的后坐留给后续射击。
	var angle := shot_state.sample_spread_radians(_spread_degrees(_shot_clock))
	var direction := muzzle.x.normalized().rotated(angle)
	var pivot: Vector2 = player.to_global(player._mounted_pivot())
	var ray_end := muzzle.origin + direction * weapon.range_px
	var hit := _cast(pivot, muzzle.origin)
	var blocked_at_mount := not hit.is_empty()
	if not blocked_at_mount:
		hit = _cast(muzzle.origin, ray_end)
	if shot_traces.visible:
		var trace_end: Vector2 = hit.get("position", ray_end)
		_show_shot_trace(pivot if blocked_at_mount else muzzle.origin, trace_end)
	shot_state.record_shot(_shot_clock)
	_apply_mount_pose(_shot_clock)
	_apply_body_recoil(muzzle.x.normalized())
	if hit.is_empty():
		return &"miss"

	var collider := hit["collider"] as CollisionObject2D
	var metal := (collider.collision_layer & METAL_MASK) != 0
	_spawn_impact(hit["position"], hit["normal"], metal, sound_delay)
	if metal:
		var point: Vector2 = hit["position"]
		last_hit_distance = 0.0 if blocked_at_mount else muzzle.origin.distance_to(point)
		last_hit_damage = weapon.damage_at(last_hit_distance)
		if collider == metal_target:
			target_hits += 1
			target_damage += last_hit_damage
	return &"metal" if metal else &"terrain"


func _show_shot_trace(from: Vector2, to: Vector2) -> void:
	var trace := Line2D.new()
	trace.points = PackedVector2Array([shot_traces.to_local(from), shot_traces.to_local(to)])
	trace.width = 2.0 / camera.zoom.x
	trace.default_color = Color(1.0, 0.76, 0.36, 0.85)
	trace.antialiased = true
	shot_traces.add_child(trace)
	var fade := trace.create_tween()
	fade.tween_property(trace, "modulate:a", 0.0, TRACE_LIFETIME)
	fade.tween_callback(trace.queue_free)


func _apply_body_recoil(forward: Vector2) -> void:
	if weapon.body_recoil_speed <= 0.0:
		return
	var mass_factor := AssemblyBridge.MOBILITY_REFERENCE_MASS / maxf(1.0, float(player.air_mobility_status.mass))
	var support := 1.0 if player.is_on_floor() else weapon.airborne_body_recoil_multiplier
	player.add_knockback(Vector2(-forward.x * weapon.body_recoil_speed * mass_factor * support, 0.0))


func _cast(from: Vector2, to: Vector2) -> Dictionary:
	var query := PhysicsRayQueryParameters2D.create(from, to, TERRAIN_MASK | METAL_MASK, [player.get_rid()])
	return get_world_2d().direct_space_state.intersect_ray(query)


func _spawn_impact(point: Vector2, normal: Vector2, metal: bool, sound_delay: float) -> void:
	var effect := AnimatedSprite2D.new()
	effect.sprite_frames = METAL if metal else TERRAIN
	effect.centered = false
	effect.offset = Vector2(-20, -12)
	effect.z_index = 8
	add_child(effect)
	effect.global_position = point
	effect.global_rotation = normal.angle() - PI
	effect.animation_finished.connect(effect.queue_free)
	effect.play()
	_play_sound(METAL_SOUND if metal else TERRAIN_SOUND, point, -4.0 if metal else -2.5, sound_delay)


func _play_sound(stream: AudioStream, point: Vector2, gain_db: float, delay: float) -> void:
	var sound := AudioStreamPlayer2D.new()
	sound.stream = stream
	sound.volume_db = gain_db
	sound.max_distance = 1700.0
	add_child(sound)
	sound.global_position = point
	sound.finished.connect(sound.queue_free)
	var cue := Timer.new()
	cue.one_shot = true
	sound.add_child(cue)
	cue.timeout.connect(sound.play)
	cue.start(maxf(delay, 0.001))
