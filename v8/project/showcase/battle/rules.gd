extends Resource
const EnemyPilot=preload("../combat/rules.gd")
## 轧钢区争夺战。时间使用本场战斗的秒数，部署点与整机工业点分开。

@export_group("任务")
@export_range(1,3600,1,"suffix:s") var duration := 210.
## 从中立占领需要的时间。夺取敌方控制区时需先中立化。
@export_range(1,120,1,"suffix:s") var capture_time := 8.
## 单独控制且圈内有本方机体时，每秒累积一分。
@export_range(1,3600,1) var score_goal := 60.
## 仅竞技场启用。双方在据点内时，多数方半速推进。同数冻结。
@export var majority_capture := false

@export_group("分队与装备")
@export_range(0,10000,1,"suffix:DP") var player_dp := 520
@export_range(1,10000,1,"suffix:DP") var original_dp := 220
@export_range(1,10000,1,"suffix:DP") var reinforced_dp := 260
@export_range(1,600,1,"suffix:s") var supply_period := 20.
@export_range(1,10000,1,"suffix:DP") var supply_dp := 80

@export_group("友军与敌军")
## 每个数字代表一台机体及其配套部署额度的到达时刻，0 为开局就绪。
@export var ally_arrivals := PackedFloat32Array([0,0,0,25,55,90,120])
@export var enemy_arrivals := PackedFloat32Array([0,0,0,0,24,32,54,66,92,120])
## 留空时沿用普通机体及驾驶员配置。只供敌方部队使用。
@export var enemy_armor:ThingArmor
@export var enemy_pilot:EnemyPilot
## 预备队到达后，如该部队在场已满，则留在后方等待空位。
@export_range(1,12,1) var ally_limit := 4
@export_range(1,12,1) var enemy_limit := 5
