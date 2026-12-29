class_name ThingArmor
extends "res://parts/definitions/part_definition.gd"
@export_group("机舱主甲（毫米）")
@export var cabin_id: String
@export_range(0,500,.1,"suffix:mm") var front := 45.
@export_range(0,500,.1,"suffix:mm") var side := 45.
@export_range(0,500,.1,"suffix:mm") var rear := 45.
## 复合外壳可覆盖共用区域或声明独立装甲面。未指定的区域沿用防护资源。
@export var sections: Dictionary = {}

func category() -> String:
    return "装甲"
