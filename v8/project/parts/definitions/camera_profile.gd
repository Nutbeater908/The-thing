class_name ThingCameraProfile
extends Resource
@export_group("观察控制")
## 每个像素的水平和垂直转角，单位弧度。
@export var sensitivity := Vector2(.0027,.0024)
@export_range(.01,3,.01,"suffix:s") var return_time := .30
