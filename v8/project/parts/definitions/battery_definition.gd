class_name ThingBattery
extends "res://parts/definitions/internal_definition.gd"
## 主发电中断且电池和母线完好时的应急供电时间。
@export_range(0,120,.1,"suffix:s") var emergency_seconds := 3.
## 电池失效时保留的加速比例，制动能力不变。
@export_range(0,1,.01) var damaged_accel_ratio := .6
