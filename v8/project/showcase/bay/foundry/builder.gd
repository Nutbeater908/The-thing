extends RefCounted
# Each region batches identical primitives. The material receives raw sRGB pigment and a finish ID.
const Surface=preload("res://showcase/bay/foundry/works.gdshader")
const FINISH={"paint":0,"floor":1,"wall":2,"brick":3,"glass":4,"grate":5,"danger":6,"glow":7,"day":8,"stripe":9,"steel":10,"rubber":11,"wood":12,"tin":13,"lamp":14}
var groups:Dictionary={}
var root:Node3D
var grain:Texture2D
var face:=SystemFont.new()
var mat:=ShaderMaterial.new()
var paints:Dictionary={}
var total:=0
func _init(scene:Node3D):
	root=scene
	face.font_names=PackedStringArray(["Bahnschrift","Arial Black","SimHei","Microsoft YaHei"])
	face.font_weight=780
	grain=preload("../../livery/grain.gd").texture()
	mat.shader=Surface
	mat.set_shader_parameter("dirt",grain)
func push(xf:Transform3D,pigment:String,sides:int):
	if not paints.has(pigment):
		var pair=pigment.split(":")
		var c=Color(pair[-1])
		c.a=FINISH.get(pair[0],0)
		paints[pigment]=c
	var code:Color=paints[pigment]
	var p=xf.origin
	var key=Vector4i(sides,floori(p.x/12.),floori(p.z/12.),int(1 if code.a==8 or code.a==7 or code.a==14 else 0))
	if not groups.has(key):groups[key]=[]
	groups[key].push_back([xf,code])
	total+=1
func box(center:Vector3,span:Vector3,paint:String,rot:=Vector3.ZERO):
	if span.x==0 or span.y==0 or span.z==0:return
	push(Transform3D(Basis.from_euler(rot)*Basis.from_scale(span.abs()),center),paint,0)
func frame(a:Vector3,b:Vector3,w:float,d:float):
	var up:Vector3=(b-a).normalized()
	var side:Vector3=up.cross(Vector3.FORWARD if absf(up.z)<.98 else Vector3.RIGHT).normalized()
	return Transform3D(Basis(side*w,b-a,side.cross(up)*d),(a+b)*.5)
func rod(a:Vector3,b:Vector3,r:float,paint:String,sides:int=10):
	if a.distance_squared_to(b)<.00000001:return
	push(frame(a,b,r*2,r*2),paint,clampi(sides,3,32))
func beam(a:Vector3,b:Vector3,width:float,depth:float,paint:String):
	if a.distance_squared_to(b)<.00000001:return
	push(frame(a,b,width,depth),paint,0)
func cable(a:Vector3,b:Vector3,sag:float,r:float,paint:String):
	var last=a
	for i in range(1,11):
		var k:=i*.1
		var next=a.lerp(b,k)-Vector3.UP*sag*4*k*(1.-k)
		rod(last,next,r,paint,7)
		last=next
func sign(txt:String,pos:Vector3,height:float,color:String,yaw:=0.):
	var label:=Label3D.new()
	label.text=txt
	label.font=face
	label.position=pos
	label.rotation.y=yaw
	label.pixel_size=height/88.
	label.font_size=120
	label.outline_size=0
	label.shaded=true
	label.double_sided=false
	label.alpha_cut=Label3D.ALPHA_CUT_DISCARD
	label.modulate=Color(color)
	label.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(label)
func commit():
	var library:Dictionary={}
	for k in groups:
		if not library.has(k.x):
			if k.x==0:library[k.x]=BoxMesh.new()
			else:
				var t:=CylinderMesh.new()
				t.radial_segments=k.x
				t.height=1.
				t.top_radius=.5
				t.bottom_radius=.5
				t.rings=0
				library[k.x]=t
		var mm:=MultiMesh.new()
		mm.mesh=library[k.x]
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_custom_data=true
		mm.instance_count=groups[k].size()
		for i in groups[k].size():
			var el=groups[k][i]
			mm.set_instance_transform(i,el[0])
			mm.set_instance_custom_data(i,el[1])
		var inst:=MultiMeshInstance3D.new()
		inst.material_override=mat
		inst.multimesh=mm
		if k.w==1:inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(inst)
	print("HALL ",total," features / ",groups.size()," batches")
	groups.clear()

