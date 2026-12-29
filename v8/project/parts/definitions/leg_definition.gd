class_name ThingLeg
extends "res://parts/definitions/part_definition.gd"

const Drive=preload("mobility_profile.gd")
@export_group("机动")
## 未配置驱动的机腿只在装配台试装。实战按目录指定的机腿运行。
@export var mobility: Drive
@export_file("*.json") var walker_layout: String
@export_group("装配与干涉检测（网格单位）")
@export_flags("左","右") var sides: int = 3
@export var pitch_degrees := PackedInt32Array([0,-24,-110])
## 右侧髋轴偏移，左侧镜像。
@export var hip := Vector3(.062,-.562,.72)
@export var knee: Vector3
@export var ankle := Vector3(-.207,-4.215,0)
@export var radii := Vector3(.39,.35,.29)
@export var heel := Vector3(-.72,-.4,0)
@export var toe := Vector3(1.53,-.4,0)

func category() -> String:
    return "运动"
