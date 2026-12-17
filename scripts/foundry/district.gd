extends Node2D

const TERMINAL = preload("res://art/foundry/terminal.png")
const DECK = preload("res://art/foundry/deck.png")
const CARGO = preload("res://art/foundry/cargo.png")
const HALO = preload("res://art/foundry/halo.png")
const SECTORS := ["设施入口", "露天堆场", "输送通廊", "维修车间", "精炼车间", "炉心大厅"]
const STARTS := [0, 4200, 9500, 14900, 17400, 24200]
const ENDS := [4100, 9400, 14800, 17300, 24100, 31100]
const BEACONS := {3770: "scan", 9110: "cache", 14320: "scan", 16100: "shop", 17100: "perk", 23740: "cache", 30400: "exit"}
# 类型、起点、巡逻半径。位置与静态布景共用相同的地面坐标。
const ROSTER := [
	[0, 2240, 0], [1, 3400, 420],
	[1, 5420, 390], [2, 6110, 550], [0, 7980, 0], [1, 8660, 385],
	[2, 10280, 410], [1, 11550, 410], [0, 13250, 0], [2, 13830, 410],
	[1, 18400, 455], [2, 19150, 610], [0, 21300, 0], [1, 22250, 595], [2, 23250, 415],
	[0, 25350, 0], [2, 25800, 445], [3, 28900, 640]
]
# 两侧斜坡连接平顶货箱，所有腿型均可从静止起步。
const RISERS := [[4680, 2], [6540, 4], [9700, 2], [11980, 4], [19400, 5], [22680, 2], [26450, 4]]
const WALKS := [Vector3(4820, -208, 730), Vector3(7170, -349, 1050), Vector3(10210, -200, 960), Vector3(12530, -365, 1130), Vector3(20200, -425, 1170), Vector3(27100, -373, 1330)]
var ramps: Array[PackedVector2Array] = []
var gates: Dictionary = {}
var markers: Dictionary = {}


func _wall(box: Rect2) -> StaticBody2D:
	var wall := StaticBody2D.new()
	wall.collision_layer = 256
	wall.collision_mask = 512
	var shape := CollisionShape2D.new()
	var bounds := RectangleShape2D.new()
	bounds.size = box.size
	shape.shape = bounds
	wall.position = box.get_center()
	wall.add_child(shape)
	add_child(wall)
	return wall


func _ready() -> void:
	_wall(Rect2(-1300, 0, 34100, 800))
	_wall(Rect2(-140, -1800, 160, 1800))
	_wall(Rect2(31100, -1800, 180, 1800))
	for group in RISERS:
		var count: int = group[1]
		var x: float = group[0]
		var run := (count - 1) * 162.0
		var top := -run * 0.4
		var polygon := PackedVector2Array([Vector2(x, 0), Vector2(x + run, top), Vector2(x + run + 162, top), Vector2(x + run * 2 + 162, 0)])
		ramps.append(polygon)
		var ramp := StaticBody2D.new()
		ramp.collision_layer = 256
		ramp.collision_mask = 512
		var shape := CollisionPolygon2D.new()
		shape.polygon = polygon
		ramp.add_child(shape)
		add_child(ramp)
	for data in WALKS:
		var walkway := _wall(Rect2(data.x, data.y, data.z, 21))
		walkway.collision_layer = 4096
		walkway.get_child(0).one_way_collision = true
	for i in [0, 1, 2, 4]:
		gates[i] = _wall(Rect2(ENDS[i], -1520, 90, 1520))
	for x in BEACONS:
		markers[x] = BEACONS[x]


func floor_at(x: float) -> float:
	for polygon in ramps:
		if x >= polygon[0].x and x <= polygon[3].x:
			return maxf(polygon[1].y, -0.4 * minf(x - polygon[0].x, polygon[3].x - x))
	return 0.0


func sector(x: float) -> int:
	for i in range(STARTS.size() - 1, -1, -1):
		if x >= STARTS[i]:
			return i
	return 0


func release(index: int) -> void:
	if gates.has(index):
		gates[index].queue_free()
		gates.erase(index)
		queue_redraw()


func _draw() -> void:
	for i in range(-1, 22):
		draw_texture(DECK, Vector2(i * 1536, 0))
		draw_rect(Rect2(i * 1536, 480, 1536, 700), Color("0a1119"))
	for polygon in ramps:
		var start := polygon[0]
		var end := polygon[3]
		var height := -polygon[1].y
		draw_colored_polygon(polygon, Color("1c2b35"))
		for i in range(0, int(end.x - start.x) - 79, 80):
			var h := -floor_at(start.x + i + 39)
			draw_line(Vector2(start.x + i, -h + 16), Vector2(start.x + i + 78, -6), Color("35434c"), 9)
		var middle := (start.x + end.x) * 0.5
		draw_texture_rect_region(CARGO, Rect2(polygon[1], Vector2(162, height)), Rect2(0, 0, 162, minf(height, 256.0)))
		for edge in [-1.0, 1.0]:
			var base := start if edge < 0.0 else end
			var peak := polygon[1] if edge < 0.0 else polygon[2]
			var span := peak - base
			for i in range(60, int(span.length()), 68):
				var at := base + span.normalized() * i
				draw_line(at + Vector2(0, 5), at + Vector2(-edge * 26, 5), Color("d5954f"), 7)
			for i in range(28, int(height), 52):
				var inset := (i + 14) / 0.4
				draw_line(Vector2(base.x - edge * inset, -i), Vector2(middle + edge * 86, -i), Color("0d161f"), 8)
				draw_line(Vector2(base.x - edge * inset, -i - 3), Vector2(middle + edge * 86, -i - 3), Color("586064"), 2)
		draw_polyline(polygon, Color("131f28"), 22, true)
		draw_polyline(polygon, Color("8d928d"), 12, true)
		draw_polyline(polygon, Color("ffe4aa"), 3, true)
	for data in WALKS:
		draw_texture_rect_region(DECK, Rect2(data.x, data.y, data.z, 33), Rect2(0, 0, data.z, 62))
		for x in range(int(data.x), int(data.x + data.z) - 54, 120):
			draw_line(Vector2(x, data.y), Vector2(x + 55, data.y), Color("85e2d4"), 4)
	for i in ENDS.size():
		if i == 3:
			continue
		var x: int = ENDS[i]
		draw_rect(Rect2(x - 32, -1480, 156, 1480), Color("18232d"))
		for u in [x - 40, x + 96]:
			draw_rect(Rect2(u, -1480, 30, 1480), Color("425059"))
			draw_rect(Rect2(u, -1480, 6, 1480), Color("8f9389"))
		if not gates.has(i) and i != 5:
			draw_rect(Rect2(x - 44, -768, 172, 768), Color("2b4249"))
			draw_rect(Rect2(x - 41, -766, 166, 10), Color("74ebd3"))
			continue
		for y in range(-1430, -20, 80):
			draw_rect(Rect2(x, y, 88, 61), Color("38424c"))
			draw_line(Vector2(x, y + 51), Vector2(x + 83, y + 9), Color("bb763e"), 13)
		draw_rect(Rect2(x - 39, -890, 6, 890), Color("ff6641"))
	for x in markers:
		var color := Color("85ecd9") if markers[x] in ["shop", "exit"] else Color("ffd48a")
		draw_texture_rect(TERMINAL, Rect2(x - 80, -225, 160, 225), false)
		draw_rect(Rect2(x - 40, -173, 80, 3), color)
		draw_texture_rect(HALO, Rect2(x - 174, -303, 348, 348), false, Color(color, 0.46))
