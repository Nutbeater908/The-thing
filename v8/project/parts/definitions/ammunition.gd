class_name ThingAmmo
extends Resource
@export_group("弹药与穿深")
@export var label: String
## 独立弹舱的弹体初速。制导弹和机炮保留各自的飞行与命中方式。
@export_range(1.,1200.,1.,"or_greater","suffix:m/s") var flight_speed:=250.
## X 为递增距离（米），Y 为穿深（毫米）。两点间线性插值，越过末点穿深归零。
@export var penetration_mm: PackedVector2Array
## 达到该入射角时跳弹。
@export_range(0,90,.1,"degrees") var bounce_deg := 70.
## 命中内部件时剩余穿深达到此值，造成两点损伤，否则一点。
@export_range(0,100,.1,"suffix:mm") var full_damage_mm := 8.
@export_group("破甲命中")
## 与飞行方式分开。直射弹和制导弹可共用破甲判定。
@export var shaped_charge:=false
## 仅用于破甲命中的游戏内舱内射流长度和沿途衰减。
@export_range(.01,8,.01,"or_greater") var jet_length := 1.8
@export_range(0.,1.,.01) var jet_falloff := .45
@export_group("高爆范围")
## 高爆弹在接触处爆炸，只有穿入薄板时才会向舱内产生破片。
@export var high_explosive:=false
## 场景内外露部件的最大受影响距离，随距离衰减，实体遮挡有效。
@export_range(0.,12.,.1,"suffix:m") var blast_radius:=0.
## 单件最大外部损伤点数。一个部件在同次爆炸中只结算一次。
@export_range(1,8,1) var blast_damage:=4
## 单次爆炸对每台机体最多影响几个外部组件，包含直击。
@export_range(1,6,1) var blast_limit:=3
@export_group("穿后破片")
## 舱内确定性取样。零表示只保留该弹种的主弹道。
@export_range(0,32,1) var fragment_count:=0
@export_range(0.,75.,1.,"degrees") var fragment_spread_deg:=30.
@export_range(.01,4.,.01,"suffix:m") var fragment_reach:=1.2
## 每个受波及的组件只取一次损伤，主弹道已命中的部件不再受伤。
@export_range(1,4,1) var fragment_damage:=1
## 破片最多影响几个舱内组件，独立于主弹道。
@export_range(1,4,1) var fragment_limit:=2

func penetration(distance:float)->float:
    var curve:=penetration_mm
    if curve.is_empty() or distance>curve[-1].x:return 0.
    if distance<=curve[0].x:return curve[0].y
    for i in range(1,curve.size()):
        var a:=curve[i-1]
        var b:=curve[i]
        if distance<=b.x:return lerpf(a.y,b.y,clampf(inverse_lerp(a.x,b.x,distance),0.,1.))
    return 0.
