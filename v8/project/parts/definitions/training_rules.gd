class_name ThingTrainingRules
extends Resource
## 只供堆场与 --training 的传统靶标使用。三维对抗使用穿深、装甲和内部件。
@export_group("训练靶")
@export_range(1,10000,1) var target_hp := 100.
@export_range(.1,1000,.1) var hit_points := 24.
@export_range(0,5000,.1,"suffix:m") var falloff_start_m := 450.
@export_range(0,1,.01) var end_ratio := .5
@export_range(.1,60,.1,"suffix:s") var respawn_seconds := 2.4

func hit_loss(distance:float, limit:float) -> float:
    if distance > limit:return 0.
    if distance <= falloff_start_m:return hit_points
    return hit_points * lerpf(1.,end_ratio,inverse_lerp(falloff_start_m,limit,distance))
