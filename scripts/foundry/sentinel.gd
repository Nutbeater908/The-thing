extends StaticBody2D

signal fired(origin: Vector2, direction: Vector2, kind: int)
signal alerted
signal destroyed(unit: StaticBody2D)

const HALO = preload("res://art/foundry/halo.png")
const MODELS := [
	preload("res://art/foundry/unit0.png"), preload("res://art/foundry/unit1.png"),
	preload("res://art/foundry/unit2.png"), preload("res://art/foundry/unit3.png")
]
const PIVOT = preload("res://art/foundry/pivot.png")
const SIZE := [Vector2(230, 290), Vector2(236, 162), Vector2(205, 114), Vector2(470, 425)]
const HULL := [13.0, 9.0, 6.0, 85.0]
const NAMES := ["哨戒机", "巡逻机", "巡飞单元", "炉心守卫"]
const INK := Color("101821")
const PLATE := Color("4e5960")
const RED := Color("ff5938")
var kind: int
var home: float
var roam: float
var hull: float
var district: Node2D
var sector: int
var time := 0.0
var charge := 0.0
var cooldown := 0.0
var flash := 0.0
var aware := false
var facing := -1.0
var bearing := PI
var last_seen := Vector2.ZERO
var dead := false
var salvaged := false
var overloaded := false
var ground_wave := true


func configure(data: Array, map: Node2D) -> void:
	kind = data[0]
	home = data[1]
	roam = data[2]
	district = map
	sector = map.sector(home)
	hull = HULL[kind]
	collision_layer = 2048
	collision_mask = 0
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = SIZE[kind]
	shape.shape = box
	add_child(shape)
	position = Vector2(home, -SIZE[kind].y / 2.0)
	if kind == 2:
		position.y = -555.0
	time = home / 130.0
	z_index = 2


func damage(amount: float) -> void:
	if dead:
		return
	hull = maxf(0.0, hull - amount)
	flash = 0.095
	if hull <= 0:
		dead = true
		aware = false
		collision_layer = 0
		destroyed.emit(self)
	queue_redraw()


func advance(delta: float, target: Vector2) -> void:
	time += delta
	flash = maxf(0.0, flash - delta)
	if dead:
		position.y = move_toward(position.y, district.floor_at(position.x) - 24, 990 * delta)
		queue_redraw()
		return
	overloaded = kind == 3 and hull <= HULL[3] * 0.5
	cooldown = maxf(0, cooldown - delta)
	if kind == 2:
		position.y = -530.0 + sin(time * 1.85) * 124.0
		position.x = home + roam * sin(time * 0.81)
	elif roam > 0:
		var goal := home + roam * sin(time * 0.7)
		if aware:
			goal = clampf(target.x + signf(position.x - target.x) * 470.0, home - roam, home + roam)
		var next_x := move_toward(position.x, goal, delta * (285 if kind == 1 else 144))
		if district.floor_at(next_x + signf(goal - position.x) * SIZE[kind].x * 0.5) >= 0:
			position.x = next_x
	var offset := target - position
	var in_range := offset.length() < (1950 if kind == 3 else 1550)
	var visible_target := in_range and (kind != 0 or offset.x < 0.0)
	if visible_target:
		var query := PhysicsRayQueryParameters2D.create(position, target, 256)
		visible_target = get_world_2d().direct_space_state.intersect_ray(query).is_empty()
	if not visible_target:
		aware = false
		charge = 0
		queue_redraw()
		return
	if not aware:
		alerted.emit()
	aware = true
	facing = signf(offset.x)
	if charge < 0.68:
		last_seen = target
	bearing = rotate_toward(bearing, (last_seen - position).angle(), delta * 3.4)
	if cooldown <= 0.0 and absf(angle_difference(bearing, (last_seen - position).angle())) < 0.08:
		charge += delta / (0.68 if overloaded else 0.98)
		if charge >= 1.0:
			var axis := Vector2.from_angle(bearing)
			var muzzle: Vector2 = position + axis * SIZE[kind].x * 0.61
			var check := PhysicsRayQueryParameters2D.create(position, muzzle, 256)
			if get_world_2d().direct_space_state.intersect_ray(check).is_empty():
				if kind == 3 and ground_wave:
					fired.emit(Vector2(position.x, -30), Vector2(signf(axis.x), 0), 4)
				else:
					fired.emit(muzzle, axis, kind)
				if kind == 3:
					ground_wave = not ground_wave
			charge = 0
			cooldown = 0.55 if overloaded else 1.04
	queue_redraw()


func _box(x: float, y: float, w: float, h: float, color: Color) -> void:
	draw_rect(Rect2(x, y, w, h), color)


func _draw() -> void:
	if dead:
		_box(-97, -6, 194, 30, INK)
		for i in range(-2, 3):
			_box(i * 34 - 12, -23 + i * 7, 30, 35, PLATE.darkened(0.44))
		if not salvaged:
			draw_texture_rect(HALO, Rect2(-120, -162, 240, 240), false, Color("88e5be76"))
			_box(-27, -32, 54, 6, Color("ffcd7a"))
		return
	var scale_factor: float = SIZE[kind].x / 232.0
	var body_scale: float = [0.58, 0.54, 0.46, 1.08][kind]
	var glow := Color("ff693b") if overloaded else Color("ffac59")
	var tint := Color.WHITE.lerp(Color(2.6, 2.0, 1.6), flash * 10.0)
	draw_set_transform(Vector2.ZERO, 0, Vector2(-1 if facing > 0 else 1, 1) * body_scale)
	draw_texture(MODELS[kind], Vector2(-256, -251), tint)
	if kind == 2:
		for x in [-202, 210]:
			draw_texture_rect(HALO, Rect2(x - 95, -40, 190, 270), false, Color(glow, 0.76))
	draw_set_transform(Vector2.ZERO, bearing, Vector2.ONE * scale_factor)
	draw_texture_rect(PIVOT, Rect2(-44, -44, 185, 88), false, tint)
	draw_circle(Vector2.ZERO, 16, RED)
	draw_circle(Vector2.ZERO, 7, Color("ffefc9"))
	draw_texture_rect(HALO, Rect2(-90, -90, 180, 180), false, Color(RED, 0.5 + charge * 0.5))
	if charge > 0:
		draw_arc(Vector2.ZERO, 50, -PI, -PI + charge * TAU, 46, Color("ffb964"), 6, true)
		draw_texture_rect(HALO, Rect2(82, -60, 120, 120), false, Color(glow, charge))
	draw_set_transform(Vector2.ZERO, 0)
	if kind == 3 and ground_wave and charge > 0.0:
		var anchor := Vector2(0, 178)
		draw_line(anchor, anchor + Vector2(facing * 540, 0), Color("ff8851", charge), 6)
		for step in 4:
			var x := facing * (210 + step * 90 + charge * 90)
			draw_polyline(PackedVector2Array([Vector2(x, 161), Vector2(x + facing * 18, 178), Vector2(x, 195)]), Color("ffb965", charge), 5)
	if hull < HULL[kind] and kind != 3:
		var y: float = -SIZE[kind].y / 2 - 38
		_box(-76, y, 152, 9, INK)
		_box(-76, y, 152 * hull / HULL[kind], 6, RED)
