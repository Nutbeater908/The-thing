class_name ThingSocket
extends Resource
## 接口 ID 与存档键对应。坐标沿用装配网格单位，X 前、Y 上、Z 右。
@export var slot: String
@export var title: String
@export var family: String
@export var position: Vector3

func entry(parent:String) -> Dictionary:
    return {"parent":parent,"name":title,"family":family,"p":position}
