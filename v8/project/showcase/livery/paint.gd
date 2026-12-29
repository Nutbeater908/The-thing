extends RefCounted
## Paint an existing material in place so weather, workshop highlights and battle
## state continue to use the original ShaderMaterial and its original uniforms.
## Instance uniforms keep colour local to each rendered part, including mirrors.
const LAYER=preload("res://showcase/livery/coat.gdshaderinc")
const UNITS=preload("res://showcase/inspection/model.gd").U
const KEYS=["cab","bed","L","R","gun_L","gun_R"]
const NAMES=["原漆","沙色","城市","森林"]
const ALIAS={"frame":"bed","weapon_l":"gun_L","weapon_r":"gun_R"}
const BRACKETS=["R04_root","R04_pitch","R04_port","SS11_Harness","T2_Shoe_R","T2_Shoe_L"]
static var variants:Dictionary={}
static var originals:Dictionary={}
static var fixed_shaders:Dictionary={}

static func scheme(config:Dictionary,key:String)->int:
    var id:=int(config.get(ALIAS.get(key,key),-1))
    return clampi(int(config.get("all",0)) if id<0 else id,0,3)

static func _layer(mat:ShaderMaterial,fixed:=false)->bool:
    var src:=mat.shader
    if not src:return false
    var cache:=fixed_shaders if fixed else variants
    if cache.has(src):
        if cache[src]!=src:mat.shader=cache[src]
        return true
    var code:=src.code
    # A runtime shader has no resource directory. Resolve the steelworks'
    # relative include while the authored source is still known.
    if code.contains('#include "indirect.gdshaderinc"'):
        code=code.replace('#include "indirect.gdshaderinc"',preload("../mill/south/indirect.gdshaderinc").code)
    if code.contains('#include "finish.gdshaderinc"'):
        code=code.replace('#include "finish.gdshaderinc"',preload("../mill/south/finish.gdshaderinc").code)
    if code.contains("instance uniform vec4 tt_coat"):return true
    var vertex:=code.find("void vertex()")
    if vertex<0:return false
    var mark:=code.find("{",vertex)
    if mark<0:return false
    var start:="""
    tt_pos=VERTEX*tt_coat.z+vec3(.0,.0,tt_coat.w);
    tt_mask=tt_mask_for(COLOR.rgb,UV.y,tt_coat.y);
    """
    code=code.insert(mark+1,start)
    var layer=LAYER.code
    if fixed:layer=layer.replace("instance uniform vec4 tt_coat","uniform vec4 tt_coat")
    code=code.insert(vertex,layer+"\n")
    # Hook the source colour before illumination, scratches, focus and damage.
    if code.contains("c=field_pigment(c);"):
        code=code.replace("c=field_pigment(c);","c=tt_mixcoat(c,false);")
    elif code.contains("vec3 c=COLOR.rgb*(.927"):
        code=code.replace("vec3 c=COLOR.rgb*(.927","vec3 c=tt_fieldcoat(COLOR.rgb)*(.927")
    elif code.contains("float rubbed=") and code.contains("uniform bool cannon"):
        code=code.replace("float rubbed=","col=tt_mixcoat(col,true);\n float rubbed=")
        code=code.replace("if(standard)col*=","if(standard && (tt_mask<.5 || tt_coat.x<.5))col*=")
    elif code.contains("float sky =") and code.contains("varying vec3 metal;"):
        code=code.replace("float sky =","c=tt_fieldcoat(c);\n    float sky =")
    elif code.contains("vec3 base=pow(COLOR.rgb,vec3(2.2))"):
        var blend:=code.find("smoothstep(.28,.72,metal)")
        if blend<0:return false
        code=code.insert(code.find(";",blend)+1,"\n    base=tt_mixcoat(base,true);")
    else:
        # Leave ghost, optic, inspection, x-ray, VFX and unknown shaders intact.
        return false
    var shader:=Shader.new()
    shader.code=code
    if fixed:shader.set_meta("deployed_paint",true)
    cache[src]=shader
    cache[shader]=shader
    if not fixed:originals[shader]=src
    mat.shader=shader
    return true

# The GL renderer has a small hardware-limited instance-uniform buffer.
# In battle the paint never changes. Share one ordinary material per source
# and finish within a vehicle. Ragdolls inherit it without one slot per mesh.
static func deployed(pilot,config:Dictionary):
    var groups={}
    paint_walker(pilot.rig,config,groups)
    for side in pilot.guns:paint_gun(pilot.guns[side].mount,config,side,groups)
    for source in groups:
        if source not in pilot.rig.inks:continue
        for finish in groups[source].values():pilot.rig.inks.append(finish)

static func _surface(node:MeshInstance3D,key:String,config:Dictionary,bay:bool,groups=null):
    var mat:=node.material_override as ShaderMaterial
    if mat==null or mat.shader==null:return
    var id:=scheme(config,key)
    var label:=String(node.get_meta("paint_mesh",node.name))
    var mark:=String(node.get_meta("paint_mask",""))
    if node.has_meta("paintable"):mark="shell" if node.get_meta("paintable") else "skip"
    var arm:=key.begins_with("gun_")
    var mask:=1
    if mark=="skip" or label.begins_with("Hose"):return
    if mark=="full":mask=4
    elif arm:
        # Bare barrels, actuators, belts, cartridges and missiles are excluded.
        if mark!="shell" and label not in BRACKETS:return
        mask=3
    elif label.begins_with("reverse"):mask=2
    if id==0:
        if node.has_meta("coat_applied"):node.set_instance_shader_parameter("tt_coat",Vector4.ZERO)
        # Hull and frame may share a material. Only unload the layer when the
        # entire rig is stock, so a stock leg cannot strip a painted neighbour.
        if originals.has(mat.shader) and not KEYS.any(func(k):return scheme(config,k)>0):
            mat.shader=originals[mat.shader]
        return
    var scale_units:float=UNITS if bay and not arm else 1.
    var phase:=1.734 if key in ["L","gun_L"] else 0.
    var brush=Vector4(id,mask,scale_units,phase)
    if groups!=null:
        if not groups.has(mat):groups[mat]={}
        if not groups[mat].has(brush):
            var finish=mat.duplicate()
            if not _layer(finish,true):return
            finish.set_shader_parameter("tt_coat",brush)
            groups[mat][brush]=finish
        node.material_override=groups[mat][brush]
        return
    if not _layer(mat):return
    node.set_instance_shader_parameter("tt_coat",brush)
    node.set_meta("coat_applied",true)

static func paint_walker(w,config:Dictionary,groups=null):
    if not w or not is_instance_valid(w.frame):return
    for body in w.frame.get_children():
        if body==w.cabin:
            for skin in body.get_children():
                if skin is MeshInstance3D:_surface(skin,"cab",config,false,groups)
                elif skin is Node3D and not skin.has_method("ballistic_parts"):
                    for panel in skin.find_children("*","MeshInstance3D",true,false):
                        if panel.has_meta("paint_mask"):_surface(panel,"cab",config,false,groups)
        elif body is MeshInstance3D:_surface(body,"bed",config,false,groups)
        elif body.name in [&"L_Mount",&"R_Mount"]:
            var side:=String(body.name).left(1)
            for part in body.find_children("*","MeshInstance3D",true,false):
                _surface(part,side,config,false,groups)

static func paint_gun(mount,config:Dictionary,side:String,groups=null):
    if not is_instance_valid(mount):return
    for part in mount.find_children("*","MeshInstance3D",true,false):
        _surface(part,"gun_"+side,config,false,groups)

static func paint_part(node:Node,key:String,config:Dictionary):
    if not is_instance_valid(node):return
    key=ALIAS.get(key,key)
    if not key in KEYS:return
    for piece in node.get_children():
        if piece is MeshInstance3D:_surface(piece,key,config,true)
