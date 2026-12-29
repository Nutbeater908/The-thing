class_name ThingFrame
extends "res://parts/definitions/part_definition.gd"

const Port=preload("socket.gd")
@export_group("底架与双髋")
@export var left: Port
@export var right: Port
## 装配干涉检测盒，使用机舱根坐标。
@export var bounds: AABB
