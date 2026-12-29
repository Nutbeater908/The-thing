class_name ThingMachineDefinition
extends Resource
## 机型的设计归属与出战阵营、玩家编组名分开。编号与 chapter.gd 的 SIDES 顺序一致。
@export var model_id: String
@export_enum("南方", "北方") var origin_side: int = 0
@export_range(1, 9999) var number: int = 1
## 试制号与是否能出战是两件事。试验车也可能在部队试用。
@export var experimental := false
@export var vehicle_class: String
@export var aliases: PackedStringArray
## 供机库档案显示。此开关不改变任何机体的可驾驶性。
@export var in_service := false
