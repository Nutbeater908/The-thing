class_name ThingMobility
extends Resource
@export_group("平移（米每秒）与加减速（米每二次方秒）")
@export_range(0.1,15.0,0.1) var forward := 6.0
@export_range(0.1,15.0,0.1) var reverse := 4.0
@export_range(0.1,15.0,0.1) var strafe := 3.6
@export var acceleration := 12.0
@export var brake := 16.0
@export_group("转向（度、秒）")
@export var yaw_speed_deg := 135.0
@export var yaw_accel_deg := 900.0
@export var reversal_accel_deg := 635.0
@export var fine_accel_deg := 1250.0
@export var fine_angle_deg := 20.0
@export_group("A 步态（秒）")
@export var walk_time := .335
@export var stride_time := .216
@export var side_time := .194
@export var spin_time := .208
@export var minimum_time := .157
@export_group("支撑与车身惯性")
@export var transfer := .025
@export var lead := .50
@export var hip_limit_deg := 39.0
@export var lean := .065
@export var roll := .048
@export var impact := 1.85
@export_group("A 步态抬脚")
@export_range(.01,1,.01,"suffix:m") var lift_height := .32
@export_group("B 重型跨步")
@export_range(.1,8,.01,"suffix:步/秒") var b_rate := 3.2
@export var b_lift_m := .40
@export var b_rest_deg := 16.
@export var b_side_seconds := .225
@export var b_turn_seconds := .263
@export var b_slow_seconds := .385
@export_group("C 大步奔跑")
## 交替落脚的最高频率，由物理步长向下取整。
@export_range(.1,8,.01,"suffix:步/秒") var c_rate := 2.8
@export var c_lift_m := .46
@export var c_rest_deg := 18.
## 每次落脚允许的最大髋部前进距离，单位米。
@export var c_forward_m := 2.15
@export var c_side_m := 1.29
@export var c_reach_m := 1.34
@export_group("失能限制")
@export var limp_speed := 2.
@export var limp_turn := 60.
