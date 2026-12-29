class_name ThingWeapon
extends "res://parts/definitions/part_definition.gd"
const Cartridge = preload("ammunition.gd")
const MountProfile = preload("mount_profile.gd")

@export_group("弹药")
## 常规弹。右侧箭头可进入弹药资源，编辑距离与穿深曲线。
@export var primary: Cartridge
## 仅用于测试的第二种弹，可留空。
@export var calibration: Cartridge
@export_group("制导")
## 制导武器使用独立弹体和外挂余弹状态。机炮保持默认值。
@export_enum("机炮", "视线指令制导", "独立弹舱抛射") var guidance_mode: int = 0
@export_range(.1,300,.1,"or_greater","suffix:m/s") var missile_speed := 64.
## 游戏瞄准跟随系数，越高越灵敏。
@export_range(.1,20,.1,"or_greater") var guidance_response := 4.5
@export_group("独立弹舱")
## 总弹数包括膛内。T73-C 使用八个可见弹位。
@export_range(1,8,1) var round_count:=8
# Each station resolves its own loaded round. Never cache this across a drum swap.
var flight_speed:float:
    get:return primary.flight_speed if primary else 0.
@export_range(0.,50.,.1,"suffix:m/s²") var flight_fall:=9.8
@export_group("声音与枪口效果")
@export var shot: AudioStream
## 跟随在飞弹体的循环声，机炮留空。由音频导入选项指定循环段。
@export var flight_loop: AudioStream
@export var metal_hit: AudioStream
@export var ground_hit: AudioStream
@export_range(.1,2.,.01) var shot_pitch := .76
@export_range(.005,.2,.001) var flash_seconds := .064
@export var flash_color := Color("ff9945")
@export_group("射击")
## 机炮射速，每分钟发数。
@export_range(1,3000,1,"or_greater","suffix:发/分") var rpm:=300.
## 武器允许的最大距离，实际穿深还受所选弹药曲线末点限制。
@export_range(.1,5000,.1,"or_greater","suffix:m") var maximum_range:=90.
@export_group("配套挂架")
## 挂架随枪安装。侧别属于机舱插槽，库存不区分左右。
@export var mount_profile: MountProfile = preload("res://parts/profiles/mounts/r04.tres")
# 保持射击控制和调参台访问原接口。运行副本的挂架参数互相隔离。
var inward:float:
    get:return mount_profile.inward
    set(value):mount_profile.inward=value
var outward:float:
    get:return mount_profile.outward
    set(value):mount_profile.outward=value
var depression:float:
    get:return mount_profile.depression
    set(value):mount_profile.depression=value
var elevation:float:
    get:return mount_profile.elevation
    set(value):mount_profile.elevation=value
var yaw_rate:float:
    get:return mount_profile.yaw_rate
    set(value):mount_profile.yaw_rate=value
var pitch_rate:float:
    get:return mount_profile.pitch_rate
    set(value):mount_profile.pitch_rate=value
var stabilization:float:
    get:return mount_profile.stabilization
    set(value):mount_profile.stabilization=value
@export_group("散布（度）与恢复（秒）")
## 静止首发的圆锥半角。
@export var base_cone:=.12
## 满速移动时增加的散布角。
@export var move_cone:=.14
## 每发后的散布增量，累计至 Max Bloom。
@export var bloom_per_round:=.09
@export var max_bloom:=.54
@export var recovery_delay:=.22
@export var recovery_time:=.26
@export_group("后坐（度）与回正（秒）")
@export var max_kick:=.9
@export var kick_up:=12.
@export var kick_right:=5.
## 单次后坐向上的概率。
@export_range(0,1,.01) var upward_chance:=.75
@export var impulse_tau:=.045
@export var recenter_tau:=.12

# Per-operator balance values are mutable. Meshes, sounds and scenes stay shared.
func runtime_copy():
    var copy=duplicate()
    copy.mount_profile=mount_profile.duplicate()
    copy.primary=primary.duplicate()
    if calibration:copy.calibration=calibration.duplicate()
    return copy

func cartridge(proof:bool)->Cartridge:
    return calibration if proof and calibration else primary

func category() -> String:
    return "武器"

func is_pod() -> bool:
    return guidance_mode==2

func is_missile() -> bool:
    return guidance_mode == 1

func effective_range(proof:bool=false) -> float:
    var ammo=cartridge(proof)
    if not ammo or ammo.penetration_mm.is_empty():return 0.
    return minf(maximum_range,ammo.penetration_mm[-1].x)
