extends Node3D
## Minimal hanging fixture and a backdrop. Never part of the selectable assembly.
const DECK_Y := -7.08
var paints := {}
var deck: Node3D
var hoist: Node3D

func paint(hex: String, glow := false) -> StandardMaterial3D:
	var k := hex+str(glow)
	if paints.has(k): return paints[k]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(hex)
	mat.roughness = .74
	if glow: mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paints[k] = mat
	return mat

func solid(owner_node: Node3D, mesh: Mesh, at: Vector3, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = at
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	owner_node.add_child(node)
	return node

func box(parent: Node3D, loc: Vector3, size: Vector3, color: String, glow:=false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return solid(parent,mesh,loc,paint(color,glow))

func shaft(parent: Node3D, a: Vector3, b: Vector3, r: float, color: String):
	var mesh := CylinderMesh.new()
	mesh.height = a.distance_to(b)
	mesh.top_radius = r
	mesh.bottom_radius = r
	mesh.radial_segments = 12
	mesh.rings = 1
	var n := solid(parent,mesh,(a+b)*.5,paint(color))
	n.quaternion = Quaternion(Vector3.UP,(b-a).normalized())

var stage
func _ready():
	var station:=get_parent().has_method("refit_station")
	if station or (not get_parent().get("depot_preview") and DisplayServer.get_name() != "headless"):
		stage = preload("res://showcase/bay/foundry/stage.gd").new()
		stage.separate_slings=station
		add_child(stage)
		return
	var environment := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("141d23")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("a4b6c4")
	env.ambient_light_energy = .42
	env.fog_enabled = true
	env.fog_light_color = Color("13212c")
	env.fog_light_energy = .78
	env.fog_density = .018
	env.fog_sky_affect = .18
	environment.environment = env
	add_child(environment)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-61,36,0)
	key.light_color = Color("ffe8c7")
	key.light_energy = .85
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 34
	key.shadow_normal_bias = .55
	add_child(key)
	deck=Node3D.new()
	add_child(deck)
	var plane := PlaneMesh.new()
	plane.size = Vector2(110,110)
	var floor_mat := ShaderMaterial.new()
	floor_mat.shader = preload("res://showcase/bay/concrete.gdshader")
	var bitmap: Image = preload("res://showcase/yard/art/concrete_floor_02_diff_2k.jpg").get_image()
	bitmap.generate_mipmaps()
	floor_mat.set_shader_parameter("stone", ImageTexture.create_from_image(bitmap))
	solid(deck,plane,Vector3(0,DECK_Y,0),floor_mat)
	for j in 24:
		var a := TAU*j/24.0
		var loc := Vector3(cos(a)*4.32,DECK_Y,sin(a)*4.32)
		shaft(deck,loc,loc+Vector3.UP*.038,.062,"777973")
	for i in 4:
		var wall := Node3D.new()
		add_child(wall)
		wall.rotation.y = i*PI/2
		build_wall(wall)
	hoist=Node3D.new()
	add_child(hoist)
	# Forged eyes on the actual roof. Sling endpoints remain in cabin space.
	for s in [-1,1]:
		for loc in [Vector3(2.288,2.248,s*.657),Vector3(-2.01,2.993,s*.843)]:
			var target := Vector3(loc.x*.64,7.1,loc.z*.72)
			var unit: Vector3 = loc.direction_to(target)
			shaft(hoist,loc-Vector3.BACK*.127,loc+Vector3.BACK*.127,.048,"ac9a74")
			for k in [-1,1]:
				shaft(hoist,loc+Vector3.BACK*k*.083,loc+unit*.275,.034,"bf8a38")
			shaft(hoist,loc+unit*.24,loc+unit*.53,.068,"69563a")
			shaft(hoist,loc+unit*.27,target,.031,"62666a")
			shaft(hoist,loc+unit*.32,loc+unit*.366,.072,"d29a41")
			shaft(hoist,target-Vector3.UP*.22,target,.075,"ab7926")
	box(hoist,Vector3(0,7.245,0),Vector3(3.6,.32,1.54),"946528")
	for y in [7.1,7.4]: box(hoist,Vector3(0,y,0),Vector3(3.77,.066,1.62),"564832")
	for s in [-1,1]:
		shaft(hoist,Vector3(s,7.38,0),Vector3(s*.55,10,0),.079,"393d41")
		shaft(hoist,Vector3(s*.55,10,0),Vector3(s*.55,35,0),.061,"45494a")

func build_wall(w: Node3D):
	box(w,Vector3(0,5,-36),Vector3(73,45,1),"222b30")
	for x in range(-32,33,8):
		var door := box(w,Vector3(x,2,-35),Vector3(7.65,16,.54),"343e41")
		var panel := ShaderMaterial.new()
		panel.shader = preload("res://showcase/bay/shutter.gdshader")
		door.material_override = panel
		for step in 7:
			box(w,Vector3(x,step*.9-4.8,-34.67),Vector3(7.6,.045,.08),"141b1d")
		box(w,Vector3(x-4,4,-34.3),Vector3(.65,32,1.66),"20272b")
		box(w,Vector3(x-4,4,-33.42),Vector3(.93,32,.29),"333c40")
		box(w,Vector3(x-4,-4,-33.24),Vector3(.9,4,.11),"453722")
		box(w,Vector3(x,6.85,-34.22),Vector3(6.88,4.12,.26),"27343b")
		for j in 6:
			box(w,Vector3(x-2.75+j*1.1,6.85,-34.01),Vector3(1.01,3.7,.16),"587080",true)
		box(w,Vector3(x,6.8,-33.9),Vector3(6.8,.13,.11),"232f36")
		box(w,Vector3(x,2.05,-32.0),Vector3(4.25,.28,.55),"1c2429")
		box(w,Vector3(x,1.89,-31.91),Vector3(3.92,.103,.62),"ffe4b3",true)
		box(w,Vector3(x-3.13,-2.91,-33.5),Vector3(.13,.31,.14),"ec8844",true)
		for k in 4:
			box(w,Vector3(x-4+k*2.,3.2,-31.4),Vector3(.068,1.48,.069),"665137")
	for z in [3.18,3.84]: box(w,Vector3(0,z,-31.4),Vector3(71,.075,.08),"97703a")
	box(w,Vector3(0,2.32,-32.57),Vector3(72,.53,2.6),"1d2429")
	for y in [10.,10.47,11.2,-1.3]: box(w,Vector3(0,y,-33.7),Vector3(71,.26,.28),"11181c")
	box(w,Vector3(0,16,-32),Vector3(71,1.2,1.45),"282d2d")
	for z in range(-32,0,8):
		box(w,Vector3(0,27,z),Vector3(70,1.46,.51),"353d42")
		for x in [-24,-8,8,24]:
			box(w,Vector3(x,26.23,z),Vector3(5.2,.17,1.03),"485455")
			box(w,Vector3(x,26.08,z),Vector3(4.8,.14,.79),"859799",true)

func camera_height(y: float):
	if stage:
		stage.camera_height(y)
		return
	deck.visible = y > DECK_Y+.05
