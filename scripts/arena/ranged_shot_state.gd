extends RefCounted
## 本次装备的散布和后坐状态，按已发射子弹的时间更新。

var _weapon: RangedWeaponData
var _last_shot := -INF
var _burst_spread := 0.0
var _recoil_pitch := 0.0
var _mount_slide := 0.0
var rng := RandomNumberGenerator.new()


func _init(weapon: RangedWeaponData) -> void:
	_weapon = weapon


func spread_degrees(time: float, movement_fraction: float, airborne: bool) -> float:
	var movement := _weapon.movement_spread_deg * clampf(movement_fraction, 0.0, 1.0)
	var air := _weapon.airborne_spread_deg if airborne else 0.0
	return minf(89.0, _weapon.base_spread_deg + movement + air + _burst_spread_at(time))


func sample_spread_radians(half_angle_deg: float) -> float:
	# Two samples give a triangular distribution with more shots near the center.
	return deg_to_rad(half_angle_deg * (rng.randf() - rng.randf()))


func pitch_degrees(time: float) -> float:
	return _recoil_pitch * _remaining(time, 0.0, _weapon.pitch_recovery_seconds)


func barrel_sway_degrees(time: float) -> float:
	if _weapon.barrel_sway_max_deg <= 0.0 or _weapon.max_burst_spread_deg <= 0.0:
		return 0.0
	var amount := _burst_spread_at(time) / _weapon.max_burst_spread_deg
	return sin(time * TAU * _weapon.barrel_sway_frequency_hz) * amount * _weapon.barrel_sway_max_deg


func mount_slide(time: float) -> float:
	return _mount_slide * _remaining(time, 0.0, _weapon.mount_slide_recovery_seconds)


func record_shot(time: float) -> void:
	_burst_spread = minf(_burst_spread_at(time) + _weapon.spread_per_shot_deg, _weapon.max_burst_spread_deg)
	_recoil_pitch = minf(pitch_degrees(time) + _weapon.pitch_per_shot_deg, _weapon.max_recoil_pitch_deg)
	_mount_slide = minf(mount_slide(time) + _weapon.mount_slide_per_shot_px, _weapon.max_mount_slide_px)
	_last_shot = time


func _burst_spread_at(time: float) -> float:
	return _burst_spread * _remaining(time, _weapon.spread_recovery_delay, _weapon.spread_recovery_seconds)


func _remaining(time: float, delay: float, duration: float) -> float:
	var elapsed := time - _last_shot - delay
	if elapsed <= 0.0:
		return 1.0
	if duration <= 0.0:
		return 0.0
	return 1.0 - smoothstep(0.0, duration, elapsed)
