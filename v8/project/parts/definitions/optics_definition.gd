class_name ThingOptics
extends "res://parts/definitions/internal_definition.gd"
## 每个独立镜体分别使用上方的耐久、穿透阻力。击坏后只保留镜座残余阻力。
@export_range(0.,500.,.1,"suffix:mm") var spent_drag_mm:=2.

func damage_data() -> Dictionary:
    var def:=super.damage_data()
    def.spent_drag=clampf(spent_drag_mm,0.,drag_mm)
    return def
