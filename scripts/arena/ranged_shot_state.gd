extends RefCounted
## 本次装备的散布和后坐状态，按已发射子弹的时间更新。

var _weapon: RangedWeaponData
var _last_shot := -INF
var _burst_spread := 0.0
# x 为未限幅的角度，y 为每发累加的角速度输入。向上为正。
var _barrel := Vector2.ZERO
var _barrel_time := 0.0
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
	var limit := _weapon.barrel_sway_max_deg
	if limit <= 0.0:
		return 0.0
	return limit * tanh(_barrel_at(time).x / limit)


func sync_barrel(time: float) -> void:
	_barrel = _barrel_at(time)
	_barrel_time = time


func reset_barrel(time: float) -> void:
	_barrel = Vector2.ZERO
	_barrel_time = time


func _barrel_at(time: float) -> Vector2:
	# 连续解：角速度输入按阻尼衰减，偏角同时向准线恢复。绘制次数不影响结果。
	var elapsed := maxf(0.0, time - _barrel_time)
	var drag := 1.0 / maxf(0.001, _weapon.barrel_momentum_seconds)
	var spring := 1.0 / maxf(0.001, _weapon.barrel_return_seconds)
	var carry := exp(-drag * elapsed)
	var center := exp(-spring * elapsed)
	var response := elapsed * center if is_equal_approx(spring, drag) else (carry - center) / (spring - drag)
	return Vector2(_barrel.x * center + _barrel.y * response, _barrel.y * carry)


func mount_slide(time: float) -> float:
	return _mount_slide * _remaining(time, 0.0, _weapon.mount_slide_recovery_seconds)


func record_shot(time: float) -> void:
	_burst_spread = minf(_burst_spread_at(time) + _weapon.spread_per_shot_deg, _weapon.max_burst_spread_deg)
	sync_barrel(time)
	if _weapon.barrel_sway_max_deg > 0.0:
		var kick := rng.randf() * _weapon.barrel_impulse_deg_s
		_barrel.y += kick if rng.randf() < _weapon.barrel_up_chance else -kick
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
