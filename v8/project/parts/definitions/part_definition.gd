class_name ThingPart
extends Resource
## 机库、装配与战场共用的只读定义。存档只保存 part_id。
@export_group("部件资料")
## 注册后保持不变。复制部件时先换成新的唯一 ID。
@export var part_id: String
@export var display_name: String
@export var short_name: String
@export_multiline var description: String
@export var icon: Texture2D
@export_group("安装与报价")
## 接收端的接口系列，只有系列相同才能锁紧。
@export var socket_family: String
## 采购单价。自由试装报价单列武器与主甲，其余部件已计入 profiles/quote/standard.tres。
@export_range(0,100000,1) var cost := 0
## 0 表示暂未称重。当前不影响机动。
@export_range(0,10000,.1,"suffix:kg") var mass_kg := 0.
## 关节模型由适配场景生成，静态件由 rig_key 选取已烘焙网格。
@export var assembly: PackedScene
@export var rig_key: String

func category() -> String:
    return "结构"
