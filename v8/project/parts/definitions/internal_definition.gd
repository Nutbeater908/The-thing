class_name ThingInternal
extends "res://parts/definitions/part_definition.gd"
@export_group("内部件与受损")
## 功能位沿用内构网格 ID。part_id 是部件编号，role 是损伤判定对应的功能。
@export_enum("ENG","GEN","FUEL","RAD","BAT","MAG","FEED","BUS","OPT","HUMAN","L","R","GUN","BELT") var role: String
## 损伤值累计到此点数时失效。
@export_range(1,100,1) var points := 2
## 穿过该件后消耗的剩余穿深。
@export_range(0,500,.1,"suffix:mm") var drag_mm := 0.
## 同一服务接口可选不同规格总成，倍率仅在装配解析时应用一次。
@export_group("出力与负荷")
@export_range(.50,1.50,.01) var speed_factor := 1.0
@export_range(.50,1.50,.01) var thrust_factor := 1.0
@export_range(.50,1.50,.01) var traverse_factor := 1.0

func category() -> String:
    return "内构"

func damage_data() -> Dictionary:
    return {"label":short_name,"points":points,"drag":drag_mm,"title":display_name,"description":description}
