class_name ThingRadiator
extends "res://parts/definitions/internal_definition.gd"
## 散热器失效后保留的目标移动速度比例。
@export_range(0,1,.01) var damaged_speed_ratio := .7
