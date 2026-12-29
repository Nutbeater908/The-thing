extends RefCounted
# View-only adapter. No physics bodies or additions to the ballistic surface lists.
const SECTION=preload("section.gdshader")
const SKIN=preload("skin.gdshader")
const PLATE=preload("plate.gdshader")
const Armor=preload("../combat/armor.gd")
const Trace=preload("../combat/piece_trace.gd")
const U=.4576043068640646
const Interior=preload("../combat/interior.gd")
const LABELS={
    "LINL":["左隔板","分隔电池与驾驶位"],"LINR":["右隔板","分隔弹箱与驾驶位"],
    "BULK":["防火隔板","分隔动力舱与驾驶舱"],
    "CONTROL":["驾驶操纵总成","座椅、双杆、机械仪表与踏板"],
    "RACK":["机内承架","支承机组与舱内设备"],
    "POWER":["电力线束","连接发电机、电池与配电组件"],
    "PLUMB":["油水管组","供油与冷却短接"],
    "COUPLING":["联轴器","发动机与发电机的机械连接"],
    "DRIVE_TERMS":["双髋出线","配电组件下行电缆与底板接头"],
    "CONTROL_LOOM":["仪表线束","观瞄与仪表台之间的电缆"],
    "TRANSFER":["可拆过渡段","弹箱至供弹机的过渡接头"]}
const STATES=["正常","轻损","重损","失效"]
const SWATCH=["8caebc","f6cd42","e84a37","0f1419"]
const PLATE_COLORS={6:"339d99",12:"359b73",20:"649962",24:"8ea94c",30:"a3b14e",40:"c9a046",45:"d88b3f",60:"d65539"}
var armor
var frame:Node3D
var ext=[]
var inner=[]
var mat={}
var title:String
var mode=0
var root:Node3D
var sel=""
var plane=-2
var palette={}
var geometry={}
var through=ShaderMaterial.new()
var cycling=false
var analyzing=false
static var optics_by_layout:Dictionary={}

# The cast baker joins the shell, prism, and low viewer in order. Read
# their actual index ranges once so the heatmap respects the lens outlines.
static func optic_ranges(layout:String,mesh:Mesh)->Vector2i:
    if optics_by_layout.has(layout):return optics_by_layout[layout]
    var meta=JSON.parse_string(FileAccess.get_file_as_string(layout))
    var groups:Dictionary=meta.get("groups",{})
    var result:=Vector2i(2147483647,2147483647)
    if meta.get("batches",[]).size()==1 and groups.has("prism") and groups.has("low"):
        var indices:PackedInt32Array=mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
        var low:=indices.size()-int(groups.low)*3
        var up:=low-int(groups.prism)*3
        if up>=0 and up<low and low<indices.size():
            for i in range(up,low):result.x=mini(result.x,indices[i])
            for i in range(low,indices.size()):result.y=mini(result.y,indices[i])
    optics_by_layout[layout]=result
    return result

static func paint(mm:float)->Color:
    if mm==int(mm) and PLATE_COLORS.has(int(mm)):return Color(PLATE_COLORS[int(mm)])
    if mm>45.:return Color("d2ac43").lerp(Color("c75135"),clampf((mm-45.)/25.,0.,1.))
    return Color("409e9d").lerp(Color("d2ac43"),mm/45.)

static func load_art()->Dictionary:
    return Interior.load_art()

# The bay fits in original authoring units. Put the flat hull in that basis, preserving its sockets.
static func flat_cabin()->ArrayMesh:
    var layout=Armor.Catalog.cabin.hull_layout
    var meta=JSON.parse_string(FileAccess.get_file_as_string(layout))
    var f=FileAccess.open(layout.get_basename()+".bin",FileAccess.READ)
    var m=ArrayMesh.new()
    var offset=Vector3(-meta.pivot_blender[0],meta.pivot_blender[2],0)
    for batch in meta.batches:
        var a=[]
        a.resize(Mesh.ARRAY_MAX)
        var n=int(batch[0])
        a[Mesh.ARRAY_VERTEX]=Transform3D(Basis.IDENTITY.scaled(Vector3.ONE/U),offset)*f.get_buffer(n*12).to_vector3_array()
        a[Mesh.ARRAY_NORMAL]=f.get_buffer(n*12).to_vector3_array()
        # The welded hull stores occlusion. Both bay shaders expect visibility
        # and add .035 to the channel. Keep the source mesh and battle UVs intact.
        var uv=f.get_buffer(n*8).to_vector2_array()
        for i in n:
            uv[i].x=.965-.68*.86*uv[i].x
        a[Mesh.ARRAY_TEX_UV]=uv
        a[Mesh.ARRAY_COLOR]=f.get_buffer(n*16).to_color_array()
        a[Mesh.ARRAY_INDEX]=f.get_buffer(int(batch[1])*4).to_int32_array()
        m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
    return m

func workshop(bay,art,cache):
    frame=bay.nodes.cab
    armor=Armor.new(bay.fit.resolve())
    geometry=cache
    title="装配台"
    for key in bay.nodes:
        for ob in bay.nodes[key].get_children():
            if not ob is MeshInstance3D:continue
            if ob.has_meta("region"):
                outside(ob,ob.get_meta("region"))
                continue
            var side=key if key in ["L","R"] else ""
            outside(ob,"Welded" if key=="cab" else ("Saddle" if key=="bed" else side+("_Bank" if str(ob.name).ends_with("_base") else "_Leg")))
    install(art,1./U,1)

func battle(machine,parts,_art,cache,who,mask):
    frame=machine.armor_frame()
    armor=machine.armor
    geometry=cache
    title=who
    if not armor.cfg.generator.is_empty():title+="   /   T2"
    for row in parts:
        var ob=row[0]
        geometry[ob.mesh]=row[2]
        outside(ob,Trace.piece(row))
    install(armor.art.meshes,1.,mask)

func install(art,ratio,mask):
    through.shader=preload("through.gdshader")
    through.render_priority=20
    root=Node3D.new()
    root.name="InteriorView"
    root.scale=Vector3.ONE*ratio
    root.hide()
    frame.add_child(root)
    for key in art:
        if not armor.cfg.modules.has("MAG") and key in ["MAG","FEED","TRANSFER"]:continue
        var ob=MeshInstance3D.new()
        ob.name=key
        ob.mesh=art[key]
        geometry[ob.mesh]=armor.art.traces[key]
        ob.layers=mask
        ob.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        root.add_child(ob)
        ob.material_override=xmaterial(key)
        inner.append([ob,key,key])
    for r in ext:
        r[4]=plate_material(r[0],r[1],r[2])
        if r[1] in ["L","R"] or Trace.weapon_part(r[1]):r[5]=xmaterial(r[1])
        else:
            var ghost=r[1]=="Welded"
            var id="body" if ghost else "support"
            if not palette.has(id):
                var s=ShaderMaterial.new()
                s.shader=SKIN
                s.render_priority=6
                s.set_shader_parameter("shell",ghost)
                palette[id]=s
            r[5]=palette[id]

func outside(ob,piece):
    var zone="base"
    var id=piece
    if Trace.weapon_part(piece):zone="gun" if piece.begins_with("GUN") else "feed"
    elif piece.ends_with("_Bank") or piece.ends_with("_Mount"):
        id=piece.left(1)
        zone=armor.leg_zone("hip",id)
    elif piece.begins_with("R_") or piece.begins_with("L_"):zone=armor.leg_zone("leg",piece.left(1))
    ext.append([ob,id,zone,ob.material_override,null,null,piece])

func xmaterial(key):
    if mat.has(key):return mat[key]
    var m=ShaderMaterial.new()
    m.shader=SECTION
    if not armor.cfg.modules.has(key):
        m.shader=SKIN
        m.render_priority=3
        m.set_shader_parameter("shell",key in ["BULK","LINL","LINR"])
        if key in ["CONTROL","PLUMB","COUPLING","POWER","CONTROL_LOOM","TRANSFER","DRIVE_TERMS","RACK"]:
            m.shader=SECTION
            m.set_shader_parameter("opacity",.56 if key=="CONTROL" else .44)
            m.set_shader_parameter("tone",Color("6d8792"))
            m.render_priority=-1
    mat[key]=m
    return m

func plate_material(ob,id,zone):
    var code=id if id=="Welded" else zone+id
    if palette.has(code):return palette[code]
    var p=ShaderMaterial.new()
    p.shader=PLATE
    p.set_shader_parameter("tint",paint(armor.cfg.mm[zone]))
    p.set_shader_parameter("thickness",armor.cfg.mm[zone])
    if id=="Welded":
        var eq=PackedVector4Array()
        var film=PackedVector4Array()
        for s in armor.cfg.plates:
            eq.append(Vector4(s.n.x,s.n.y,s.n.z,s.offset_m))
            var c=paint(armor.cfg.mm[s.zone])
            film.append(Vector4(c.r,c.g,c.b,armor.cfg.mm[s.zone]))
        p.set_shader_parameter("shell",true)
        var ends=armor.cfg.ends
        var n=eq.size()
        p.set_shader_parameter("cells",Vector3i(int(ends[0]),int(ends[1]) if ends.size()>1 else n,n))
        # Full uniform buffers for the GL compatibility renderer.
        eq.resize(40)
        film.resize(40)
        if not armor.cfg.generator.is_empty():
            p.set_shader_parameter("split_hull",true)
            const Glass=preload("../t2/geometry/furniture.gd")
            p.set_shader_parameter("top_lens",Glass.MAIN)
            p.set_shader_parameter("low_lens",Glass.LOW)
        else:p.set_shader_parameter("optic_first",optic_ranges(armor.build.cabin.hull_layout,ob.mesh))
        p.set_shader_parameter("plane",eq)
        p.set_shader_parameter("film",film)
        p.set_shader_parameter("local_frame",root.global_transform.affine_inverse()*ob.global_transform)
    palette[code]=p
    return p

func state(id):
    if not armor.cfg.modules.has(id):return -1
    var points=int(armor.cfg.modules[id].points)
    var used=int(armor.damage.get(id,0))
    if used>=points:return 3
    if used==0:return 0
    return 1 if used*2<points else 2

func update_optics(source):
    if not palette.has("Welded"):return
    var plate=palette.Welded
    var pair=Vector2(source.optic_mm("OPT_UP"),source.optic_mm("OPT_LOW"))
    if plate.get_meta("optic_cost",Vector2(-1,-1))==pair:return
    plate.set_meta("optic_cost",pair)
    plate.set_shader_parameter("optic_cost",pair)
    plate.set_shader_parameter("upper_tint",paint(pair.x))
    plate.set_shader_parameter("lower_tint",paint(pair.y))

func update_damage():
    if not analyzing:update_optics(armor)
    if not armor.store_parts.is_empty():
        for r in ext:
            if not armor.store_parts.has(r[1]):continue
            var slot=armor.store_parts[r[1]]
            r[0].visible=(int(armor.stores[slot[0]]) & int(slot[1]))!=0
    if mode!=2:return
    for id in mat:
        var value=state(id)
        if value<0:continue
        var m=mat[id]
        if m.get_meta("grade",-1)==value:continue
        m.set_meta("grade",value)
        m.set_shader_parameter("tone",Color(SWATCH[value]))
        if m.next_pass!=null:through.set_shader_parameter("tint",Color(SWATCH[value]))
        m.set_shader_parameter("failed",value==3)
        m.set_shader_parameter("opacity",[.57 if analyzing else .83,.92,.96,.985][value])

func analysis_view(enabled):
    analyzing=enabled
    for material in mat.values():material.set_meta("grade",-1)
    update_damage()

func apply(next):
    highlight("",-2)
    mode=next
    root.visible=mode==2
    for r in ext:r[0].material_override=r[3+mode]
    update_damage()

func highlight(id,idx,stripped=false):
    if sel==id and plane==idx and cycling==stripped:return
    cycling=stripped
    if mode==1:
        for r in ext:
            r[4].set_shader_parameter("selected",idx if r[1]==id else -2)
    elif mode==2:
        for key in [sel,id]:
            if not mat.has(key):continue
            mat[key].next_pass=through if key==id and cycling else null
            if cycling and key==id:through.set_shader_parameter("tint",Color(SWATCH[maxi(0,state(id))]))
            if mat[key].shader==SKIN:mat[key].set_shader_parameter("focused",key==id)
            else:mat[key].set_shader_parameter("hot",key==id)
    sel=id
    plane=idx

func trace(camera:Camera3D,pt:Vector2,out:Array):
    if not frame.is_visible_in_tree() or not mode:return
    var src=camera.project_ray_origin(pt)
    var dir=camera.project_ray_normal(pt)
    var mask=camera.cull_mask
    var inv=root.global_transform.affine_inverse()
    var ray=(inv.basis*dir).normalized()
    var list=inner+ext if mode==2 else ext
    for r in list:
        var ob:MeshInstance3D=r[0]
        var id=r[1]
        if mode==2 and not mat.has(id):continue
        if not (mask&ob.layers) or not ob.is_visible_in_tree():continue
        var tr=ob.global_transform
        var local=tr.affine_inverse()
        var a=local*src
        var d=(local.basis*dir).normalized()
        var box=ob.get_aabb()
        if not box.has_point(a) and box.intersects_ray(a,d)==null:continue
        var mesh=ob.mesh
        if not geometry.has(mesh):geometry[mesh]=mesh.generate_triangle_mesh()
        var units=Interior.SCALE if ob.get_parent()==root else 1.
        var h=geometry[mesh].intersect_ray(a*units,d)
        if h==null or h.is_empty():continue
        var pos=tr*(h.position/units)
        var info={"model":self,"id":id,"idx":-1,"dist":src.distance_to(pos),"position":pos}
        if mode==1:
            var normal=(inv.basis*tr.basis*h.normal).normalized()
            var p=armor.surface_hit(r[6],inv*pos,ray,normal)
            info.label=p.label
            info.mm=armor.cfg.mm[p.zone]
            info.cosine=clampf(p.cosine,.001,1.)
            info.angle=rad_to_deg(acos(info.cosine))
            info.los=info.mm/info.cosine
            info.slope=rad_to_deg(asin(absf(normal.y)))
            if p.get("id","") in Interior.OPTICS:
                info.idx=armor.cfg.plates.size()+int(p.id=="OPT_LOW")
                info.optic=p.id
                info.shell=""
                if p.has("hull"):
                    info.shell=p.hull.label
                    info.los+=armor.cfg.mm[p.hull.zone]/maxf(.001,p.hull.cosine)
            elif id=="Welded" and p.has("start"):
                for j in armor.cfg.plates.size():
                    var s=armor.cfg.plates[j]
                    if s.name==p.label:
                        info.idx=j
                        info.slope=rad_to_deg(asin(clampf(absf(s.n.y),0.,1.)))
                        break
        if id=="HUMAN":info.feature=Interior.component(id,h.face_index)
        out.append(info)
