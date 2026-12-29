class_name ThingCabin
extends "res://parts/definitions/part_definition.gd"

const Port=preload("socket.gd")
@export_group("装配接口")
@export var left_mount: Port
@export var right_mount: Port
@export var frame_mount: Port
@export_group("模型与布局")
@export_file("*.json") var hull_layout: String
@export_file("*.json") var interior_layout: String
## 程序化内构使用米制机架坐标，提供 meshes()。
@export_file("*.gd") var interior_generator: String
@export_file("*.json") var plate_layout: String
## 旧焊接舱侧视细节图只适用于原来的外壳。
@export var use_welded_atlas: bool = true
## 观瞄模型相对共用内构的调整，单位米。
@export var periscope_offset: Vector3
@export var low_viewer_offset: Vector3
## 铸造圆肩的实物表面与简化分区面之间可能存在距离。
@export var surface_entry: bool = false
## 装配干涉检测盒，坐标与接口一致。
@export var front_bounds: AABB
@export var rear_bounds: AABB

func category() -> String:
    return "机舱"
