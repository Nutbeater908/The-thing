extends Node3D
## North River bay 06. The machine is the live assembly in ../bay.gd.
## Environment lengths follow Parts.U; the bay's socket transforms remain untouched.
const Builder=preload("builder.gd")
const Enamel=preload("enamel.gdshader")
const U=preload("res://showcase/inspection/model.gd").U
const ORIGIN=Vector3(0,-7.08,0)
const BED_TOP=preload("foundry.gd").H
const BED_Y=ORIGIN.y+BED_TOP/U
var room=Node3D.new()
var separate_slings:=false
var slings:Node3D
var env=Environment.new()
var key=DirectionalLight3D.new()
var walls:ShaderMaterial
var grain:Texture2D
var signs:Array[Label3D]=[]
var forward:=false
func world_at(p:Vector3)->Vector3:
	return ORIGIN+p/U

func _ready():
	forward=RenderingServer.get_current_rendering_method()=="forward_plus"
	room.position=ORIGIN
	room.scale=Vector3.ONE/U
	add_child(room)
	var kit=Builder.new(room)
	for tool in [preload("foundry.gd"),preload("yard.gd"),preload("work.gd"),preload("crane.gd")]:
		tool.new().build(kit)
	# Only the A/B bench swaps hulls. Keep the standard foundry batched.
	if separate_slings:
		kit.commit()
		slings=Node3D.new()
		slings.name="M1_Slings"
		room.add_child(slings)
		kit.root=slings
		kit.total=0
	preload("crane.gd").new().m1_slings(kit)
	kit.commit()
	for item in room.get_children():
		if item is Label3D:signs.append(item)
	walls=kit.mat
	grain=kit.grain
	lighting()

func camera_height(_y:float):
	var cam=get_viewport().get_camera_3d()
	if not cam:return
	walls.set_shader_parameter("eye_position",cam.global_position)
	# Hide the small equipment labels with their supports during orbit.
	var eye=room.to_local(cam.global_position)
	var anchor=Vector3(0,2.15,0)
	var dir=eye-anchor
	var span=maxf(1.95,dir.length())
	for item in signs:
		var depth=(item.position-anchor).dot(dir)/span
		item.visible=depth<=2.95 and not (eye.y<.27 and item.position.y<3.35 and Vector2(item.position.x,item.position.z).length()<7.9)

func contacts(state:Dictionary):
	# Only the resting pair of heavy legs lies on the steel beds.
	var feet=Vector2.ZERO
	for i in 2:
		var leg=state.get(["L","R"][i],{})
		if leg.get("part")=="foundry" and leg.get("pitch",0)==0:feet[i]=1.
	walls.set_shader_parameter("load_on_beds",feet)

func paint(mat:ShaderMaterial,kind:String,cannon:bool):
	mat.shader=Enamel
	mat.set_shader_parameter("dirt",grain)
	mat.set_shader_parameter("cannon",cannon)
	mat.set_shader_parameter("cabin",kind=="cab")
	mat.set_shader_parameter("standard",kind=="reverse")

func spot(p:Vector3,to:Vector3,hue:String,power:float,angle:float,reach:float,cast=false,fog=.18):
	var l=SpotLight3D.new()
	add_child(l)
	l.position=world_at(p)
	l.look_at(world_at(to),Vector3.RIGHT if absf(to.direction_to(p).y)>.99 else Vector3.UP)
	l.light_color=Color(hue)
	l.light_energy=power/(U*U)*(1. if forward else (.66 if cast else .47))
	l.spot_range=reach/U
	l.spot_angle=angle
	l.spot_angle_attenuation=.68
	l.spot_attenuation=1.45
	l.shadow_enabled=cast and forward
	l.shadow_bias=.032
	l.shadow_normal_bias=.37
	l.light_size=.21/U
	l.light_volumetric_fog_energy=fog
	return l
func lighting():
	var world=WorldEnvironment.new()
	add_child(world)
	world.environment=env
	env.background_mode=Environment.BG_SKY
	env.sky=Sky.new()
	var paint=ProceduralSkyMaterial.new()
	paint.sky_top_color=Color("5a748e")
	paint.sky_horizon_color=Color("dce1dd")
	paint.ground_horizon_color=Color("d7d8ce")
	paint.ground_bottom_color=Color("494944")
	env.sky.sky_material=paint
	env.background_energy_multiplier=1.19
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("b0c5dc")
	env.ambient_light_energy=.242 if forward else .52
	env.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode=Environment.TONE_MAPPER_ACES if forward else Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure=.94
	env.adjustment_enabled=true
	env.adjustment_contrast=1.048 if forward else 1.
	env.adjustment_saturation=.86
	env.tonemap_white=5.
	env.ssao_enabled=forward
	env.ssao_radius=1.65/U
	env.ssao_intensity=3.6
	env.ssao_power=1.42
	env.ssao_detail=.72
	env.ssao_sharpness=.95
	env.ssao_light_affect=.49
	env.volumetric_fog_enabled=forward
	env.volumetric_fog_length=52./U
	env.volumetric_fog_density=.0049*U
	env.volumetric_fog_anisotropy=.52
	env.volumetric_fog_albedo=Color("d2d6db")
	env.volumetric_fog_ambient_inject=.028
	env.volumetric_fog_sky_affect=.36
	env.volumetric_fog_temporal_reprojection_amount=.82
	env.fog_enabled=true
	env.fog_density=(.00078 if forward else .0045)*U
	env.fog_light_color=Color("abb5cb")
	env.fog_light_energy=.4
	env.fog_sky_affect=.14
	env.glow_enabled=true
	env.glow_intensity=.34
	env.glow_bloom=.05
	env.glow_hdr_threshold=1.26
	env.glow_blend_mode=Environment.GLOW_BLEND_MODE_ADDITIVE
	add_child(key)
	key.position=world_at(Vector3(7.1,16,-11.25))
	key.look_at(world_at(Vector3.ZERO))
	key.light_energy=3.62 if forward else 1.6
	key.light_color=Color("d9e9ff")
	key.shadow_enabled=true
	key.shadow_bias=.022 if forward else .15
	key.shadow_normal_bias=.52 if forward else 1.45
	key.light_volumetric_fog_energy=2.37
	key.directional_shadow_max_distance=(69. if forward else 53.)/U
	key.directional_shadow_blend_splits=true
	key.light_angular_distance=.29
	spot(Vector3(3.74,7.3,3.96),Vector3(.4,2.26,.7),"ffebcc",23.,33.,12.,true,.1)
	spot(Vector3(-4.8,7.99,-4.45),Vector3(0,2.5,0),"bad9ff",47.,27.,12.,true,.21)
	spot(Vector3(-3.45,2.13,2.30),Vector3(0,2.,0),"ffb569",3.1,37.,5.8,true,.035)
	spot(Vector3(3.9,5.5,-1.81),Vector3(.04,3.,-.35),"d9eeff",8.,37.,7.,true,.05)
	spot(Vector3(-.43,.09,.14),Vector3(.03,2.66,0),"ffcc8c",1.44,67.,3.4,false,.005)
	for z in [-12.,12.]:
		spot(Vector3(2.42,7.88,z+2.),Vector3(0,2,z),"ffe0ad",10.,36.,10.8)
	for s in [-1.,1.]:
		for z in [-21,-15,-9,-3,3,9,15,21]:
			spot(Vector3(s*9.425,4.,z),Vector3(s*10.33,.9,z),"ffc47b",4.5,54.,6.,false,.1)
	# Pools of light on crew, travelling bridge and the rolling stock.
	spot(Vector3(5.8,6.,-5.2),Vector3(3.,.52,-5.3),"fff2d8",9.1,38.,9.,false,.08)
	spot(Vector3(-5.4,6.15,1.55),Vector3(-4.22,.92,.6),"ffe1b6",8.,40.,8.5,false,.07)
	spot(Vector3(-5.9,5.87,-6.32),Vector3(-6.01,.5,-3.),"a4cdeb",8.,34.,8.,false,.085)
	spot(Vector3(.2,10.85,6.28),Vector3(-1.,9.6,.58),"ffd694",11.,52.,10.,false,.06)
	spot(Vector3(-3.8,7.7,-17.),Vector3(-9,5.8,-23.5),"ffd195",17.,25.,11.,false,.02)
	spot(Vector3(1.3,8.1,-23.64),Vector3(1,0,-28.),"ffd896",21.,45.,13.,false,.09)
	spot(Vector3(-5.8,8.3,-31.5),Vector3(-4.,1.,-35.),"ffb975",27.,44.,14.,false,.11)
	spot(Vector3(3.15,7.72,-42.),Vector3(6.,1.3,-43.),"ffb975",26.,44.,13.,false,.11)
	spot(Vector3(5.62,5.06,3.33),Vector3(3.6,1.,-3.4),"cce6ff",8.8,24.,10.9,false,.06)
	if forward:add_motes()
func add_motes():
	var cloud=GPUParticles3D.new()
	cloud.amount=1450
	cloud.lifetime=21.
	cloud.preprocess=3.
	cloud.randomness=.65
	cloud.position=Vector3(0,4.,0)
	cloud.visibility_aabb=AABB(Vector3(-10,-5,-11),Vector3(21,15,22))
	cloud.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm=ParticleProcessMaterial.new()
	pm.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents=Vector3(6.,3.8,6.5)
	pm.direction=Vector3(.44,-.08,.02)
	pm.spread=62.
	pm.initial_velocity_min=.024
	pm.initial_velocity_max=.071
	pm.gravity=Vector3(0,-.003,0)
	pm.scale_min=.27
	pm.scale_max=1.28
	var ramp=GradientTexture1D.new()
	ramp.gradient=Gradient.new()
	ramp.gradient.offsets=PackedFloat32Array([0.,.12,.81,1.])
	ramp.gradient.colors=PackedColorArray([Color(1,1,1,0),Color.WHITE,Color.WHITE,Color(1,1,1,0)])
	pm.color_ramp=ramp
	cloud.process_material=pm
	var shape=QuadMesh.new()
	shape.size=Vector2.ONE*.009
	var fx=StandardMaterial3D.new()
	fx.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	fx.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	fx.billboard_keep_scale=true
	fx.albedo_color=Color(1.,.94,.8,.28)
	fx.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	fx.cull_mode=BaseMaterial3D.CULL_DISABLED
	shape.material=fx
	cloud.draw_pass_1=shape
	room.add_child(cloud)
