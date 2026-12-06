## 桥接：把新装配系统（Assembly）换算成关卡需要的世界坐标数据。
## 独立文件，不改动任何现有脚本；先写、先测，再接进 playable_slice。
class_name AssemblyBridge
extends RefCounted

## 一个部件在世界里的摆放
class Placed:
	var data: PartData
	var position: Vector2        ## 左上角的世界坐标
	var rotation := 0
	var tool: PartData = null

	func anchor_position() -> Vector2:
		if data.anchor == null:
			return position
		return position + SocketData.rotate_vec(data.anchor.offset, rotation)


## 整台机体：部件列表 + 包围盒 + 各接口的世界坐标
class Body:
	var parts: Array[Placed] = []
	var root_index := -1
	var bounds := Rect2()
	## 接口世界坐标：{ "shoulder": Vector2, ... }
	var sockets := {}


static func from_assembly(assembly: Assembly, origin := Vector2.ZERO) -> Body:
	var body := Body.new()
	if assembly == null:
		return body

	# 根部件左上角对齐到 origin，其余部件按差值平移
	var root := assembly.root_index()
	var shift := Vector2.ZERO
	if root >= 0:
		shift = origin - assembly.parts[root].position
		body.root_index = root

	var min_p := Vector2(INF, INF)
	var max_p := Vector2(-INF, -INF)
	for i in assembly.parts.size():
		var src := assembly.parts[i]
		var p := Placed.new()
		p.data = src.data
		p.rotation = src.rotation
		p.tool = src.tool
		p.position = src.position + shift
		body.parts.append(p)
		min_p = Vector2(minf(min_p.x, p.position.x), minf(min_p.y, p.position.y))
		max_p = Vector2(maxf(max_p.x, p.position.x + p.data.size.x),
						maxf(max_p.y, p.position.y + p.data.size.y))
	if body.parts.is_empty():
		return body
	body.bounds = Rect2(min_p, max_p - min_p)

	# 接口世界坐标
	for i in assembly.parts.size():
		for s in assembly.parts[i].data.sockets:
			body.sockets[s.uid] = assembly.socket_position(i, s.uid) + shift
	return body


## 某个接口的世界坐标（没有返回 origin）
static func socket_of(body: Body, uid: StringName, fallback := Vector2.ZERO) -> Vector2:
	return body.sockets.get(uid, fallback)


## 机体高度（脚底到头顶），用于镜头与脚底对齐
## 用根部件（机身）的底边对齐到给定 y，默认 0 = 玩家脚底
static func root_bottom_at(body: Body, bottom_y := 0.0) -> Vector2:
	if body.root_index < 0:
		return Vector2.ZERO
	var root: Placed = body.parts[body.root_index]
	var bottom := root.position.y + root.data.size.y
	return Vector2(0.0, bottom_y - bottom)


## 当前走跑协调器使用第一个有完整分段几何的运动部件。
static func primary_leg(body: Body) -> Placed:
	var index := primary_leg_index(body.parts)
	return body.parts[index] if index >= 0 else null


## Assembly.Part 与 Placed 均提供 data，整备站与关卡使用同一选腿规则。
static func primary_leg_index(parts: Array) -> int:
	for i in parts.size():
		var part: PartData = parts[i].data
		if part.category != PartData.Category.LOCOMOTION:
			continue
		var spec := LegGeometry.from_part(part)
		if spec.upper_length > 0.0 and spec.lower_length > 0.0:
			return i
	return -1


static func ground_mobility(part: PartData, defaults: Resource) -> Dictionary:
	var speed_limit: float = defaults.walk_speed
	var acceleration: float = defaults.acceleration
	if part != null:
		if part.ground_speed_limit >= 0.0:
			speed_limit = part.ground_speed_limit
		if part.ground_acceleration >= 0.0:
			acceleration = part.ground_acceleration
	return {"speed_limit": speed_limit, "acceleration": acceleration}


## 让实际安装的腿以关卡站高对齐地面。
static func hip_ground_lift(body: Body, ground_y := 0.0, standing_bend := -1.0) -> Vector2:
	var leg := primary_leg(body)
	if leg == null:
		return Vector2.ZERO
	var spec := LegGeometry.from_part(leg.data)
	var ratio := leg.data.standing_leg_ratio if standing_bend < 0.0 else standing_bend
	return Vector2(0.0, ground_y - spec.standing_height(ratio) - leg.anchor_position().y)


static func height(body: Body) -> float:
	return body.bounds.size.y
