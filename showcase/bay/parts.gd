extends RefCounted
const Fit = preload("res://showcase/bay/fit.gd")
const STEEL = preload("res://showcase/bay/steel.gdshader")
const RELIT = preload("res://showcase/bay/lit_steel.gdshader")
var probe := Cubemap.new()
var quality := 0
const GHOST = preload("res://showcase/bay/ghost.gdshader")
const COLORS = {"reverse":Vector3(.33,.607,.9)}
var catalog := {}
var picks := {}

func _init():
	var cube := FileAccess.open("res://showcase/bay/art/empty-shop.cube",FileAccess.READ)
	var faces: Array[Image] = []
	for i in 6:
		var face := Image.create_from_data(512,512,false,Image.FORMAT_RGB8,cube.get_buffer(512*512*3))
		face.generate_mipmaps()
		faces.append(face)
	var err := probe.create_from_images(faces)
	if err != OK: push_error("Empty bay probe error %d" % err)
	var manifest = JSON.parse_string(FileAccess.get_file_as_string("res://showcase/bay/art/rig.json"))
	var f := FileAccess.open_compressed("res://showcase/bay/art/rig.bin.zst",FileAccess.READ,FileAccess.COMPRESSION_ZSTD)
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

func piece(parent: Node3D, key: String, material: ShaderMaterial, xf := Transform3D.IDENTITY):
	var body := MeshInstance3D.new()
	body.mesh = catalog[key]
	body.name = key
	body.material_override = material
	body.transform = xf
	parent.add_child(body)

func shade(mat: ShaderMaterial, kind: String, mode: int):
	mat.shader = STEEL if mode==0 else RELIT
	mat.set_shader_parameter("enamel",COLORS.get(kind,Vector3.ONE))
	mat.set_shader_parameter("underbody",0. if kind=="cab" else 1.)
	if mode != 0:
		mat.set_shader_parameter("finish",mode==2)
		mat.set_shader_parameter("standard",kind=="reverse")
		mat.set_shader_parameter("workshop",probe)

func make(kind: String, socket: String, pitch: int, ghost := false, card := false) -> Node3D:
	var root := Node3D.new()
	root.name = socket
	var mat := ShaderMaterial.new()
	if ghost: mat.shader = GHOST
	else: shade(mat,kind,0 if card else quality)
	root.set_meta("paint",mat)
	if Fit.leg(kind):
		piece(root, kind+socket+"_base",mat)
		piece(root, kind+socket,mat,Fit.limb(socket,pitch))
	else:
		piece(root,kind,mat)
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
			if hit != null:
				var dist := a.distance_to(hit.position)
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
	camera.look_at(center)
	camera.current = true
	return vp
