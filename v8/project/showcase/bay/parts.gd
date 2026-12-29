extends RefCounted
const Fit = preload("res://showcase/bay/fit.gd")
const STEEL = preload("res://showcase/bay/steel.gdshader")
const RELIT = preload("res://showcase/bay/lit_steel.gdshader")
var probe := Cubemap.new()
var quality := 0
var stage
const GHOST = preload("res://showcase/bay/ghost.gdshader")
const STORES = preload("res://showcase/combat/ss11/surfaces.gd")
const COLORS = {"reverse":Vector3(.33,.607,.9)}
const U = preload("res://showcase/inspection/model.gd").U
var weapons := {}
var catalog := {}
var picks := {}
const Stage = preload("foundry/stage.gd")
var foot_levels := {}

# Rigid bay pieces are in assembly units, without the driver's floor origin.
# Cache the supporting vertex for each mount pose. A rotated bounding box
# includes empty space beyond the heel and would leave the foot in the air.
func foot_y(side: String, entry: Dictionary) -> float:
	var key := "%s/%s/%d" % [entry.part,side,entry.pitch]
	if not foot_levels.has(key):
		var def = Fit.Catalog.find(entry.part)
		var xf := Fit.mount("bed") * Fit.mount(side) * Fit.limb(side,entry.pitch,def)
		var mesh: ArrayMesh = catalog[def.rig_key+side]
		var low := INF
		var up := xf.basis.transposed() * Vector3.UP
		for surface in mesh.get_surface_count():
			var vertices: PackedVector3Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for point in vertices:
				low = minf(low,up.dot(point))
		foot_levels[key] = xf.origin.y+low
	return foot_levels[key]

func seat(rig: Node3D, state: Dictionary):
	var low := INF
	var feet := {}
	for side in ["L","R"]:
		if state.has(side):
			feet[side] = foot_y(side,state[side])
			low = minf(low,feet[side])
	rig.position.y = Stage.BED_Y-low if is_finite(low) else 0.
	# Mixed leg sets remain rigid at the hip. Support the shorter side with
	# a workshop spacer that stays outside the assembly and picking trees.
	var block := rig.get_node_or_null("ServiceRiser") as MeshInstance3D
	for side in feet:
		var gap:float = feet[side]-low
		if gap*U < .001: continue
		if not block:
			block = MeshInstance3D.new()
			block.name = "ServiceRiser"
			block.mesh = BoxMesh.new()
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color("494d48")
			mat.metallic = .63
			mat.roughness = .76
			block.material_override = mat
			rig.add_child(block)
		block.scale = Vector3(1.72/U,gap,.79/U)
		block.position = Vector3(.085/U,low+gap*.5,Fit.side(side)*.84/U)
		return
	if block: block.free()

func _init():
	var cube := FileAccess.open("res://showcase/bay/art/empty-shop.cube",FileAccess.READ)
	var faces: Array[Image] = []
	for i in 6:
		var face := Image.create_from_data(512,512,false,Image.FORMAT_RGB8,cube.get_buffer(512*512*3))
		face.generate_mipmaps()
		faces.append(face)
	var err := probe.create_from_images(faces)
	if err != OK: push_error("Empty bay probe error %d" % err)
	var manifest = JSON.parse_string(FileAccess.get_file_as_string("res://showcase/bay/art/rig_v2.json"))
	var f := FileAccess.open_compressed("res://showcase/bay/art/rig_v2.bin.zst",FileAccess.READ,FileAccess.COMPRESSION_ZSTD)
	for group in manifest.batches:
		var m := ArrayMesh.new()
		var n := int(group[1])
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = f.get_buffer(12*n).to_vector3_array()
		a[Mesh.ARRAY_NORMAL] = f.get_buffer(12*n).to_vector3_array()
		a[Mesh.ARRAY_TEX_UV] = f.get_buffer(8*n).to_vector2_array()
		a[Mesh.ARRAY_COLOR] = f.get_buffer(16*n).to_color_array()
		a[Mesh.ARRAY_INDEX] = f.get_buffer(4*int(group[2])).to_int32_array()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		catalog[group[0]] = m
		# Build the ray acceleration structures at startup instead of on first touch.
		picks[m] = m.generate_triangle_mesh()
	assert(f.get_position() == f.get_length())
	picks.erase(catalog.cab)
	catalog.cab = preload("res://showcase/inspection/model.gd").flat_cabin()
	picks[catalog.cab] = catalog.cab.generate_triangle_mesh()

# Read the resting pose once. Preview, drag ghost and fitted object share
# mesh buffers with the articulated scene. Local transforms are in bay units.
func cache_weapons(host: Node3D):
	# Mesh resources are shared between ammo variants. The left and right
	# bracket, belt path and damage labels require separate local transforms.
	var by_scene:Dictionary={}
	for id in Fit.Catalog.weapon_ids():
		var gun=Fit.Catalog.gun(id)
		if not by_scene.has(gun.assembly):
			by_scene[gun.assembly]={}
			for slot in Fit.WEAPON_SLOTS:
				by_scene[gun.assembly][slot]=_cache_side(host,gun,slot)
		weapons[id]=by_scene[gun.assembly]

func _cache_side(host:Node3D,gun,slot:String)->Array:
	var assembly=gun.assembly.instantiate()
	var left:=slot==Fit.LEFT
	assembly.preview(host,"L" if left else "R",1.)
	# preview() emits metres around the frame origin; make() is parented to the socket.
	var xf:=Transform3D(Basis.IDENTITY.scaled(Vector3.ONE/U),-Fit.PORTS[slot].p)
	xf=xf*host.global_transform.affine_inverse()
	var ballistic:Dictionary={}
	for pair in assembly.ballistic_parts():ballistic[pair[0]]=pair[1]
	var pieces:Array=[]
	for body in assembly.find_children("*","GeometryInstance3D",true,false):
		if not body.is_visible_in_tree():continue
		if body is MeshInstance3D and body.mesh:
			if not picks.has(body.mesh):picks[body.mesh]=body.mesh.generate_triangle_mesh()
			var region:String=ballistic.get(body,"GUN")
			if left and region in ["GUN","BELT"]:region+="_L"
			# Keep the original artist's surface tag when flattening the mount.
			pieces.append([body.mesh,xf*body.global_transform,region,ballistic.has(body),
				String(body.name),body.get_meta("paint_mask","")])
		elif body is MultiMeshInstance3D and body.multimesh:
			pieces.append([body.multimesh,xf*body.global_transform,"BELT_L" if left else "BELT",false])
	assembly.free()
	return pieces

func piece(parent: Node3D, key: String, material: ShaderMaterial, xf := Transform3D.IDENTITY):
	var body := MeshInstance3D.new()
	body.mesh = catalog[key]
	body.name = key
	body.material_override = material
	body.transform = xf
	parent.add_child(body)

func shade(mat: ShaderMaterial, kind: String, mode: int):
	if stage and mode>=1:
		stage.paint(mat,kind,weapons.has(kind))
		if kind=="ss11":STORES.paint(mat)
		mat.set_shader_parameter("finish",mode==2)
		return
	if weapons.has(kind):
		mat.shader = preload("res://showcase/combat/alloy.gdshader")
		if kind=="ss11":STORES.paint(mat)
		mat.set_shader_parameter("proof",true)
		return
	mat.shader = STEEL if mode==0 else RELIT
	mat.set_shader_parameter("enamel",COLORS.get(Fit.Catalog.find(kind).rig_key,Vector3.ONE))
	mat.set_shader_parameter("underbody",0. if kind=="cab" else 1.)
	if mode != 0:
		mat.set_shader_parameter("finish",mode==2)
		mat.set_shader_parameter("standard",Fit.Catalog.find(kind).rig_key=="reverse")
		mat.set_shader_parameter("workshop",probe)

func make(kind: String, socket: String, pitch: int, ghost := false, card := false) -> Node3D:
	var root := Node3D.new()
	root.name = socket
	var mat := ShaderMaterial.new()
	if ghost: mat.shader = GHOST
	else: shade(mat,kind,0 if card else quality)
	root.set_meta("paint",mat)
	if weapons.has(kind):
		for row in weapons[kind][Fit.LEFT if socket==Fit.LEFT else Fit.RIGHT]:
			var body: GeometryInstance3D
			if row[0] is MultiMesh:
				body = MultiMeshInstance3D.new()
				body.multimesh = row[0]
			else:
				body = MeshInstance3D.new()
				body.mesh = row[0]
			body.name = row[2]
			body.set_meta("region",row[2])
			body.set_meta("ballistic",row[3])
			if row.size()>=6:
				body.set_meta("paint_mesh",row[4])
				body.set_meta("paint_mask",row[5])
			body.material_override = mat
			body.transform = row[1]
			root.add_child(body)
	elif Fit.leg(kind):
		var leg = Fit.Catalog.find(kind)
		piece(root, leg.rig_key+socket+"_base",mat)
		piece(root, leg.rig_key+socket,mat,Fit.limb(socket,pitch,leg))
	else:
		piece(root,Fit.Catalog.find(kind).rig_key,mat)
	for s in Fit.PORTS:
		if Fit.PORTS[s].parent == socket:
			var marker := Marker3D.new()
			marker.name = "Socket_"+s
			marker.transform = Fit.socket_transform(s)
			root.add_child(marker)
	return root

func bounds(node: Node3D) -> AABB:
	var result := AABB()
	for body in node.get_children():
		if body is MeshInstance3D:
			var box: AABB = body.global_transform * body.get_aabb()
			result = result.merge(box) if result.has_volume() else box
	return result

# Use the visible triangles for picking even where two legs overlap in projection.
func pick(nodes: Dictionary, camera: Camera3D, pixel: Vector2) -> String:
	var src := camera.project_ray_origin(pixel)
	var dir := camera.project_ray_normal(pixel)
	var nearest := INF
	var key := ""
	for s in nodes:
		for body in nodes[s].get_children():
			if not body is MeshInstance3D: continue
			var inv: Transform3D = body.global_transform.affine_inverse()
			var a := inv * src
			var d := inv.basis * dir
			if body.get_aabb().intersects_ray(a,d) == null: continue
			var mesh: Mesh = body.mesh
			var hit = picks[mesh].intersect_ray(a,d)
			if hit != null and not hit.is_empty():
				var dist := src.distance_to(body.to_global(hit.position))
				if dist < nearest:
					nearest = dist
					key = s
	return key

func thumbnail(parent: Node, kind: String) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = Vector2i(400,352)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	parent.add_child(vp)
	var node := make(kind, "R" if Fit.leg(kind) else ("cab" if kind=="cab" else "bed"),0,false,true)
	node.get_meta("paint").set_shader_parameter("card",true)
	vp.add_child(node)
	var camera := Camera3D.new()
	vp.add_child(camera)
	var b := bounds(node)
	var center := b.get_center()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 6.9 if kind=="cab" else (6.12 if Fit.leg(kind) else 4.05)
	camera.position = center + (Vector3(4,2,10) if Fit.leg(kind) else Vector3(6,6,8))
	if weapons.has(kind):
		camera.size = maxf(3., b.size.x*1.04)
		camera.position = center + Vector3(3,3,12)
	camera.look_at(center)
	camera.current = true
	return vp
