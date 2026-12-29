class_name ThingMountProfile
extends Resource
## 挂架定义，左右共用一份。角度均为相对机体的非负极限，侧别在瞄准时换算。
@export var code:String="R04"
@export_group("射界（度）")
@export_range(0.,90.,.1) var inward:=10.
@export_range(0.,90.,.1) var outward:=8.
@export_range(0.,90.,.1) var depression:=15.
@export_range(0.,90.,.1) var elevation:=20.
@export_group("转速（度每秒）与稳定")
@export var yaw_rate:=70.
@export var pitch_rate:=85.
@export_range(0.,1.,.01) var stabilization:=1.
