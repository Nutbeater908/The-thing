extends Node3D

@onready var player: AnimationPlayer = $Model.find_children("*","AnimationPlayer",true,false)[0]
var center := Vector3.ZERO
var distance := 1.0
var yaw := -.42
var pitch := .28
var zoom := 1.0

func _ready():
	var bounds := AABB()
	for mesh:MeshInstance3D in $Model.find_children("*","MeshInstance3D",true,false):
		var box: AABB = mesh.global_transform * mesh.get_aabb()
		bounds = bounds.merge(box) if bounds.has_volume() else box
	center = bounds.get_center() - Vector3.RIGHT * bounds.size.x * .065
	distance = bounds.size.length()*1.02
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("18212b")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b2c2d6")
	env.ambient_light_energy = .75
	$Camera.environment = env
	$Camera.fov = 42
	for angle in [Vector3(-42,40,0),Vector3(-26,-130,0)]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = angle
		light.light_energy = 2.2
		add_child(light)
	update_view()
	var clip := player.get_animation_list()[0]
	player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	player.play(clip)

func update_view():
	$Camera.position = center + Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))*distance*zoom
	$Camera.look_at(center)

func _input(event):
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		yaw -= event.relative.x*.008
		pitch = clampf(pitch+event.relative.y*.008,-1.5,1.5)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP: zoom = maxf(.35,zoom*.9)
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN: zoom = minf(2,zoom*1.1)
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_SPACE:
		if player.is_playing(): player.pause()
		else: player.play()
	update_view()
