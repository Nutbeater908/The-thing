extends Node2D

const SERVICE = preload("res://art/foundry/service.png")
const DUSK = preload("res://art/foundry/dusk.png")
const REFINERY = preload("res://art/foundry/refinery.png")
const GANTRY = preload("res://art/foundry/viaduct.png")
const HALL = preload("res://art/foundry/turbines.png")
const HALO = preload("res://art/foundry/halo.png")
var clock := 0.0
var cam: Camera2D


func _process(delta: float) -> void:
	clock += delta
	queue_redraw()


func _layer(texture: Texture2D, speed: float, tint: Color, floor_y: float, width: float) -> void:
	var scroll := fposmod(cam.position.x * speed, 2560.0)
	for i in ceili((width + scroll) / 2560.0):
		draw_texture(texture, Vector2(i * 2560 - scroll, floor_y - 714.0), tint)


func _draw() -> void:
	if not is_instance_valid(cam):
		return
	var size := get_viewport_rect().size
	var scale_ui := maxf(1.0, size.y / 720.0)
	var extent := size / scale_ui
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * scale_ui)
	var inside := smoothstep(8500.0, 11900.0, cam.position.x)
	var heat := smoothstep(20800.0, 25100.0, cam.position.x)
	var floor_y := 529.0 - (cam.position.y + 365.0) * 0.16
	draw_rect(Rect2(Vector2.ZERO, extent), Color("0f1921"))
	_layer(DUSK, 0.028, Color.WHITE, floor_y, extent.x)
	_layer(REFINERY, 0.087, Color.WHITE, floor_y, extent.x)
	if inside > 0.0:
		var light := Color("78b9d6").lerp(Color("ffdfbb"), heat)
		light.a = inside
		_layer(HALL, 0.108, light, floor_y, extent.x)
	var service := smoothstep(13640.0, 15210.0, cam.position.x) * (1.0 - smoothstep(17100.0, 18550.0, cam.position.x))
	if service > 0:
		var offset := 0.16 * (cam.position.x - 16100)
		for i in range(-1, ceili(extent.x / 1800.0) + 1):
			draw_texture(SERVICE, Vector2(extent.x * 0.5 - 900 - offset + i * 1800, floor_y - 854), Color(Color.WHITE, service))
	var fog := Color("e59c71").lerp(Color("89b8cc"), inside).lerp(Color("f08048"), heat)
	for i in 9:
		var x := fposmod(i * 821.0 + clock * (3 + i) - cam.position.x * 0.14, extent.x + 650) - 330
		var y := 330 + sin(i * 9.71 + clock * 0.17) * 85
		draw_texture_rect(HALO, Rect2(x - 480, y - 270, 960, 540), false, Color(fog, 0.29))
	_layer(GANTRY, 0.283, Color.WHITE.lerp(Color("829aad"), inside), floor_y, extent.x)
	# 灯下缓慢飘过的蒸汽。固定粒子相位，切换区域时不会闪跳。
	for i in 6:
		var vent := fposmod(i * 421 - cam.position.x * 0.32, 2526.0)
		if vent > extent.x + 200:
			continue
		for j in 5:
			var fraction := fposmod(clock * 0.16 + j * 0.2 + i * 0.17, 1.0)
			var radius := 48.0 + fraction * 182.0
			var plume := Vector2(vent + fraction * 94 + sin(fraction * 8 + i) * 20, floor_y - 46 - fraction * 220)
			draw_texture_rect(HALO, Rect2(plume - Vector2.ONE * radius, Vector2.ONE * radius * 2), false, Color(fog, 0.22 * (1.0 - fraction)))
	for i in 95:
		var x := fposmod(539.4 * i - cam.position.x * 0.35 + sin(i + clock) * 16, extent.x)
		var y := fposmod(i * 53.7 - clock * (8 + i % 26), 570)
		draw_line(Vector2(x, y), Vector2(x + 1, y - i % 5), Color("ffcb89", 0.18 + 0.18 * sin(i + clock)), 1.6)
