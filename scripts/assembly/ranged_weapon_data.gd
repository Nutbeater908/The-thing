## 武器基础参数。试射改动和射击状态由关卡实例维护。
class_name RangedWeaponData
extends Resource

enum FireMode { SEMI_AUTO, FULL_AUTO }

const MIN_RPM := 50.0

@export_group("射击")
@export var ammunition_label := ""
@export var fire_mode: FireMode = FireMode.SEMI_AUTO
@export_range(50.0, 900.0, 1.0, "or_greater", "suffix:RPM") var rounds_per_minute := 150.0

@export_group("精度与连射")
## 全部为枪口两侧的半角。移动散布随水平速度比例增加，空中另加一档。
@export_range(0.0, 30.0, 0.01, "degrees") var base_spread_deg := 0.0
@export_range(0.0, 30.0, 0.01, "degrees") var movement_spread_deg := 0.0
@export_range(0.0, 30.0, 0.01, "degrees") var airborne_spread_deg := 0.0
@export_range(0.0, 30.0, 0.01, "degrees") var spread_per_shot_deg := 0.0
@export_range(0.0, 30.0, 0.01, "degrees") var max_burst_spread_deg := 0.0
@export_range(0.0, 2.0, 0.01, "suffix:s") var spread_recovery_delay := 0.11
@export_range(0.0, 3.0, 0.01, "suffix:s") var spread_recovery_seconds := 0.22

@export_group("后坐与回正")
## 每发结算后叠加随机角速度。实际力度在零与此值之间。
@export_range(0, 120, 0.1, "suffix:°/s") var barrel_impulse_deg_s := 24.0
## 向上施加冲量的概率。0.5 时上下均衡。
@export_range(0, 1, 0.01) var barrel_up_chance := 0.75
## 枪口相对瞄准线的最大偏角，越接近边界，外移越缓。
@export_range(0.0, 15.0, 0.01, "degrees") var barrel_sway_max_deg := 0.0
## 动量衰减的时间常数，越大越能保留上一发的运动。
@export_range(0.01, 0.5, 0.001, "suffix:s") var barrel_momentum_seconds := 0.04
## 偏角回正的时间常数，越大回正越慢。
@export_range(0.01, 0.5, 0.001, "suffix:s") var barrel_return_seconds := 0.05

@export_group("枪架与机体后坐")
@export_range(0.0, 40.0, 0.1, "suffix:px") var mount_slide_per_shot_px := 0.0
@export_range(0.0, 40.0, 0.1, "suffix:px") var max_mount_slide_px := 0.0
@export_range(0.0, 3.0, 0.005, "suffix:s") var mount_slide_recovery_seconds := 0.085
## 施加到机体的水平冲量换算成速度。0 表示枪架吸收，机体无位移。
@export_range(0.0, 600.0, 1.0, "or_greater", "suffix:px/s") var body_recoil_speed := 0.0
@export_range(0.0, 3.0, 0.01) var airborne_body_recoil_multiplier := 1.25

@export_group("射程与威力")
## 最大命中距离，从枪口沿射线测量。
@export_range(1.0, 3000.0, 1.0, "or_greater", "suffix:px") var range_px := 1000.0
## 在此距离内保留完整威力。0 表示有效射程等于最大射程。
@export_range(0.0, 3000.0, 1.0, "or_greater", "suffix:px") var effective_range_px := 0.0
## 最大射程边界保留的威力比例。
@export_range(0.0, 1.0, 0.01) var min_range_damage_multiplier := 0.45
## 1.0 为基准单发威力。
@export_range(0.0, 10.0, 0.01, "or_greater") var shot_damage_scale := 1.0

@export_group("弹匣")
@export_range(1, 200, 1, "or_greater") var magazine_capacity := 10
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var reload_seconds := 2.4


func full_damage_range() -> float:
	return minf(effective_range_px, range_px) if effective_range_px > 0.0 else range_px


func damage_at(distance: float) -> float:
	if distance > range_px:
		return 0.0
	var full_range := full_damage_range()
	if distance <= full_range:
		return shot_damage_scale
	var falloff := (distance - full_range) / (range_px - full_range)
	return shot_damage_scale * lerpf(1.0, min_range_damage_multiplier, falloff)
