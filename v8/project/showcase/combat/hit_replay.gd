extends Control
## Read-only after-action camera. All points and pose transforms are in the
## victim's armor frame at impact. Never retain a live target or run shoot().
const Film = preload("../trace_optics/proof_scope.gd")
const Interior = preload("interior.gd")
const Metal = preload("echo_metal.gdshader")
const Section = preload("echo_section.gdshader")
const BEZEL=preload("res://resources/ui/workstation/nested.tres")
const SIGNAL=Color("a4e2be")
const IVORY=Color("eee9d7")
const WINDOW = Vector2(360,222)
const IMAGE = Rect2(0,0,360,222)
const HEAT = [Color("ffdf26"),Color("ff8214"),Color("fa2814"),Color("171515")]
const LEAD = .185
const CROSS = .335
const JET_CROSS = .62
const HOLD = 1.88
const FADE = .30
const HISTORY := 1.52
const LIMIT := 32
const OPTICS := ["OPT_UP","OPT_LOW","OPT"]
const DETAIL = ["ENG","GEN","BAT","BUS","MAG","FEED","HUMAN","FUEL","RAD","OPT"]
var glass:GradientTexture2D
var rim:StyleBoxTexture
var start_angle:Vector3
var last_arc:=-1
var last_heat:={}
var camera_time:=0.
var frame_size:=2.21
var next_focus:=Vector3.ZERO
var prepare_stage:=-1
var projectile:MeshInstance3D
var round_art:ArrayMesh
var missile_art:ArrayMesh
var spare_rounds:Array[MeshInstance3D]=[]

var view:SubViewport
var camera:Camera3D
var shell:Array = []
var innards:Dictionary = {}
var layout_key:="__unset"
var materials:Dictionary = {}
var shot:Dictionary = {}
var tracks:Array[Dictionary]=[]
var elapsed := 0.0
var burst := 0
var cutaway := false
var revealed := -1
var face:Font
var digits:Font
var rendered := 0
var focus := Vector3.ZERO
var bearing := Vector3.ZERO

func _ready():
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    clip_contents = true
    z_index = 9
    size = WINDOW
    hide()
    set_process(false)

# The optical surface stays off while idle. Stage its reusable pieces only
# after play has begun. A shot can interrupt this sequence at any point.
func prepare():
    if view:return
    prepare_stage=0
    set_process(true)

func _prepare():
    if prepare_stage<0:return
    prepare_stage+=1
    match prepare_stage:
        1:
            _setup_scope()
        2:
            Film.texture()
        3:
            _paint("metal",Color("b6b7b3"))
            _paint("outline",Color("c5cdd05b"),1)
            _heat(0)
        4:
            missile_art=_round_mesh(true)
            prepare_stage=-1
            set_process(false)

func _paint(key:String,tint:Color,mode:=0) -> ShaderMaterial:
    if not materials.has(key):
        var mat:=ShaderMaterial.new()
        mat.shader = Metal if mode==0 else Section
        mat.set_shader_parameter("tint",tint)
        if mode>0:
            mat.set_shader_parameter("highlight",mode==2)
            mat.render_priority = 10 if mode==2 else 2
        materials[key]=mat
    return materials[key]

func _piece(mesh:Mesh) -> MeshInstance3D:
    var part:=MeshInstance3D.new()
    part.mesh=mesh
    part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    view.add_child(part)
    return part

func _setup_scope():
    view=SubViewport.new()
    view.own_world_3d=true
    view.transparent_bg=true
    view.size=Vector2i(IMAGE.size*2.)
    view.render_target_update_mode=SubViewport.UPDATE_DISABLED
    view.gui_disable_input=true
    add_child(view)
    camera=Camera3D.new()
    camera.projection=Camera3D.PROJECTION_ORTHOGONAL
    camera.keep_aspect=Camera3D.KEEP_HEIGHT
    camera.near=.02
    camera.far=24.
    view.add_child(camera)
    camera.current=true
    round_art=_round_mesh()
    projectile=_piece(round_art)
    projectile.hide()
    spare_rounds.append(projectile)
 
# Swap only the immutable mesh references when targets change. Materials,
# the SubViewport and projectile pool stay alive through the entire fight.
func _fit_section(armor):
    var key:String=armor.cfg.generator
    if layout_key==key:return
    layout_key=key
    var meshes:Dictionary=armor.art.meshes
    for id in innards.keys():
        if not meshes.has(id):
            innards[id].queue_free()
            innards.erase(id)
    for id in meshes:
        if not innards.has(id):innards[id]=_piece(meshes[id])
        var part:MeshInstance3D=innards[id]
        part.mesh=meshes[id]
        part.hide()

# A reusable, enlarged shot marker made from rings in local space. The nose
# is at Z=0. Changing its basis shortens it as it passes through the plate.
func _round_mesh(missile:=false)->ArrayMesh:
    var mat:=StandardMaterial3D.new()
    mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.vertex_color_use_as_albedo=true
    mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    mat.no_depth_test=true
    mat.render_priority=24
    var st:=SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    st.set_material(mat)
    var profile:=[Vector2(0.,0.),Vector2(.032,.052),Vector2(.041,.10),Vector2(.041,.168),
        Vector2(.043,.172),Vector2(.043,.193),Vector2(.039,.201),Vector2(.038,.227),Vector2(.032,.232),Vector2(0.,.232)]
    if missile:
        # Small schematic silhouette for the incoming leg of the replay only.
        # The missile never enters the x-ray view with the jet.
        profile=[Vector2.ZERO,Vector2(.04,.023),Vector2(.055,.065),Vector2(.056,.103),
            Vector2(.056,.124),Vector2(.056,.558),Vector2(.057,.584),Vector2(.048,.616),Vector2(0.,.616)]
        for k in 4:
            var axis:=Vector3.UP.rotated(Vector3.BACK,k*PI*.5+PI*.25)
            for i in [0,1,2,2,1,3,0,2,1,2,3,1]:
                var v:Vector2=[Vector2(.04,.248),Vector2(.15,.38),Vector2(.04,.575),Vector2(.15,.52)][i]
                st.set_color(Color("929370") if k%2 else Color("626e52"))
                st.add_vertex(axis*v.x+Vector3.BACK*v.y)
    for i in profile.size()-1:
        var tone:=Color("cfcbc2")
        if i in [3,4,5]:tone=Color("fdb451")
        if i==6:tone=Color("696562")
        if i>=7:tone=Color("ff5418")
        if missile:
            tone=Color("a7af87") if i<5 else Color("737968")
            if i==3:tone=Color("ffc354")
            if i==7:tone=Color("fff7c2")
        for j in 18:
            for index in [0,1,2,2,1,3]:
                var v:Vector2=profile[i+(index>>1)]
                var a:float=TAU*(j+(index&1))/18.
                var brightness:=.22+.78*maxf(.0,cos(a-1.8))
                if i>=7:brightness=1.
                st.set_color(Color(tone.r*brightness,tone.g*brightness,tone.b*brightness))
                st.add_vertex(Vector3(cos(a)*v.x,sin(a)*v.x,v.y))
    return st.commit()

func _flight(track:Dictionary,progress:float)->bool:
    var elapsed_time:float=track.age
    var live:bool=not track.nearby and (elapsed_time<LEAD or (track.blast.is_empty() and track.jet.is_empty() and (track.inside or track.result=="跳弹") and progress<1.))
    if not live:
        if not track.round:return false
        _return_round(track)
        return true
    var tick:=int(elapsed_time*40.)
    if track.tick==tick:return false
    track.tick=tick
    var round_mesh:MeshInstance3D=track.round
    var dir:Vector3=track.direction
    var pt:Vector3=track.entry
    var flatten:=0.
    if elapsed_time<LEAD:
        pt-=dir*1.42*(1.-elapsed_time/LEAD)
    else:
        pt=pt.lerp(track.end,progress)
        if track.result=="跳弹":dir=(track.end-track.entry).normalized()
        else:flatten=smoothstep(.0,.33,progress)
    var axes:=Basis.looking_at(dir,Vector3.UP if absf(dir.y)<.98 else Vector3.RIGHT)
    var deformation:=Basis.from_scale(Vector3(1.+.16*flatten,1.+.16*flatten,1.-.39*flatten))
    round_mesh.transform=Transform3D(axes*deformation,pt)
    round_mesh.show()
    return true

func _return_round(track:Dictionary):
    if not track.round:return
    track.round.hide()
    spare_rounds.append(track.round)
    track.round=null

func _release_tracks():
    for track in tracks:_return_round(track)
    tracks.clear()

static func _group(piece:String) -> String:
    if piece.ends_with("_Bank") or piece.ends_with("_Mount"):return piece.left(1)
    return piece

static func _grade(value:float,capacity:float)->int:
    if value>=capacity:return 3
    if value*4.>=capacity*3.:return 2
    return 1 if value*2.>=capacity else 0

static func snapshot(bot,hit:Dictionary,report:Dictionary,number:int) -> Dictionary:
    var inverse:Transform3D=bot.armor_frame().global_transform.affine_inverse()
    var direction:Vector3=report.direction
    var normal:Vector3=(inverse.basis*hit.normal).normalized()
    if hit.piece=="Welded":
        for plate in bot.armor.cfg.plates:
            if plate.name==report.zone:
                normal=plate.n
                break
    var entry:Vector3=report.entry
    var end:Vector3=report.get("segment_end",entry)
    if report.result=="跳弹":
        # Only a short visual cue. No secondary hit is inferred.
        end=entry+direction.bounce(normal)*.64
    var pose:=[]
    for row in bot.surfaces:
        var ob:MeshInstance3D=row[0]
        if not ob.mesh or not ob.visible:continue
        var part:=preload("piece_trace.gd").piece(row)
        pose.append([ob.mesh,inverse*ob.global_transform,_group(part)])
    var marks:=[]
    var existing:={}
    for key in bot.armor.damage:
        if bot.armor.damage[key]>0 and bot.armor.cfg.modules.has(key):
            existing[key]=_grade(bot.armor.damage[key],bot.armor.cfg.modules[key].points)
    var rank:=1 if report.has("segment_end") else 0
    for item in report.events:
        var info:Dictionary=bot.armor.cfg.modules[item.id]
        var broken:bool=item.after>=info.points
        var grade:=_grade(item.after,info.points)
        if item.before>0:existing[item.id]=_grade(item.before,info.points)
        else:existing.erase(item.id)
        var point:Vector3=item.get("point",entry)
        var portion:=clampf(entry.distance_to(point)/maxf(.001,entry.distance_to(end)),0.,1.)
        match item.get("kind",""):
            "blast":
                portion=.10+.40*clampf(report.blast.origin.distance_to(point)/maxf(.01,report.blast.radius),0.,1.)
            "fragment":
                portion=clampf(.17+.56*entry.distance_to(point),.22,.88)
        var change:bool=item.after>item.before
        var label:String=info.label
        var consequence:="失效" if broken else ("重损" if grade>=1 else "受损")
        if broken and item.id=="HUMAN":consequence="失能"
        if broken and not change:consequence="已失效"
        marks.append({"name":label,"id":item.id,"pt":point,"at":portion,"grade":grade,"label":label+" "+consequence,"change":change})
        if change:rank=maxi(rank,4 if broken else mini(3,2+grade))
    if bot.armor.inactive():rank=5
    var barrier:=""
    var shell_at:=0.
    for contact in report.contacts:
        if contact.kind=="plate":shell_at=clampf(entry.distance_to(contact.point)/maxf(.001,entry.distance_to(end)),0.,1.)
        if contact.kind=="partition" and contact.after<=0.:
            barrier=contact.label+"截停"
    var saddle:Transform3D=Transform3D.IDENTITY if bot.armor_frame()==bot.frame else inverse*bot.frame.global_transform
    return {"target":bot.get_instance_id(),"number":number,"pose":pose,"entry":entry,"saddle":saddle,
        "end":end,"direction":direction,"result":report.result,"zone":report.zone,
        "range":report.distance,"inside":report.has("segment_end"),"rank":rank,
        "marks":marks,"existing":existing,"barrier":barrier,"piece":str(hit.piece),
        "equipped":bot.armor.cfg.modules.has("MAG"),"source_side":hit.get("source_side",""),
        "jet":report.get("jet",{}).duplicate(true),"shell_stop":report.get("shell_stop",false),"shell_at":shell_at,
        "blast":report.get("blast",{}).duplicate(true),"nearby":hit.has("blast_origin"),
        "missile":hit.weapon_cfg.is_missile() if hit.get("weapon_cfg") else hit.get("guided",false),
        "additional":maxi(0,hit.get("burst_group",{}).get("count",1)-1),
        "fragments":report.get("fragments",[]).duplicate(true),
        "source_pair":hit.get("source_pair",false)}

static func _lower(piece:String)->bool:
    return piece in ["Frame","Saddle","L","R"] or piece.begins_with("L_") or piece.begins_with("R_")

# Each new contact replaces the silhouette but keeps earlier trails. Rebase
# the saddle trails into that pose, keeping the live damage records untouched.
# An exterior blast can span both halves, so its endpoints move separately.
static func _rebase_saddle(track:Dictionary,delta:Transform3D):
    var lower:=_lower(track.piece)
    if lower:
        track.entry=delta*track.entry
        track.end=delta*track.end
        track.direction=delta.basis*track.direction
        track.tick=-1
        if not track.blast.is_empty():track.blast.origin=delta*track.blast.origin
        for sample in track.jet.get("samples",[]):sample.point=delta*sample.point
    for mark in track.marks:
        if _lower(mark.id):mark.pt=delta*mark.pt
    for ray in track.fragments:
        if ray.kind!="blast":continue
        if lower:ray.start=delta*ray.start
        if _lower(ray.id):ray.end=delta*ray.end

# One clock per round, one camera per target. Serial playback loses a shot
# whenever the two cannons hit in the same frame, and delays feedback at speed.
func record(bot,hit:Dictionary,report:Dictionary,number:int):
    prepare_stage=-1
    var data:=snapshot(bot,hit,report,number)
    var change:bool=shot.is_empty() or shot.target!=data.target or elapsed>=HOLD+FADE
    if not view:_setup_scope()
    _fit_section(bot.armor)
    if change:
        _release_tracks()
        burst=0
        camera_time=0.
        last_arc=-1
        last_heat.clear()
        cutaway=false
    elif not data.saddle.is_equal_approx(shot.saddle):
        var delta:Transform3D=data.saddle*shot.saddle.affine_inverse()
        for track in tracks:_rebase_saddle(track,delta)
    # The cap is a bound on visible afterglow, never a queue of future hits.
    if tracks.size()>=LIMIT:_return_round(tracks.pop_front())
    burst+=1
    elapsed=0.
    if data.missile and not missile_art:missile_art=_round_mesh(true)
    projectile=spare_rounds.pop_back() if not spare_rounds.is_empty() else _piece(round_art)
    projectile.mesh=missile_art if data.missile else round_art
    data.merge({"round":projectile,"tick":-1,"age":0.,"index":burst})
    if not shot.is_empty():shot.erase("pose") # Only the latest frame needs rigid mesh references.
    tracks.append(data)
    shot=data
    var hud=get_parent()
    face=hud.face
    digits=hud.digits
    revealed=-1
    var center:=Vector3(.035,.585,0) if layout_key.is_empty() else Vector3(.14,.65,-.06)
    var outside:bool=not shot.inside and shot.entry.distance_to(center)>1.36
    var wanted:Vector3=shot.entry.lerp(center,.10) if outside else center.lerp(shot.entry,.19)
    if not shot.jet.is_empty() and shot.inside:wanted=shot.entry.lerp(shot.end,.5)
    if change:
        focus=wanted
        next_focus=wanted
        frame_size=(2.21 if shot.inside else 2.38) if layout_key.is_empty() else (2.90 if shot.inside else 2.64)
        if not shot.jet.is_empty() and shot.inside:
            frame_size=clampf(shot.entry.distance_to(shot.end)*1.28,1.67,2.45)
        if not shot.blast.is_empty():
            frame_size=3.6
            focus=shot.entry.lerp(shot.blast.origin,.38)
            next_focus=focus
        var dir:Vector3=shot.direction
        var tangent:=dir.cross(Vector3.UP)
        if tangent.length_squared()<.04:tangent=Vector3.BACK
        # Only the first hit establishes a camera. Stay in that projection
        # while the player sweeps aim or alternates weapons.
        var up:=tangent.normalized().cross(dir).normalized()
        start_angle=(-dir*.92+tangent.normalized()*.33+up*.19).normalized()
        bearing=(tangent.normalized()*(.88 if shot.inside else .52)-dir*(.49 if shot.inside else .83)+up*.19).normalized()
        if not shot.jet.is_empty():
            start_angle=(-dir*.78+tangent.normalized()*.64+up*.20).normalized()
            if shot.inside:bearing=(tangent.normalized()-.24*dir+up*.20).normalized()
    else:
        # Nudge framing only when a new hit would fall under the captions.
        # Always keep the lens and its rotation continuous.
        var lane:=IMAGE.grow_individual(-18.,-33.,-18.,-31.)
        if not lane.has_point(_screen(shot.entry)) or not lane.has_point(_screen(shot.end)):
            next_focus=shot.entry.lerp(shot.end,.5)
    if not glass:
        rim=BEZEL.duplicate()
        rim.draw_center=false
        glass=GradientTexture2D.new()
        glass.fill_from=Vector2(.5,0)
        glass.fill_to=Vector2(.5,1)
        glass.gradient=Gradient.new()
        glass.gradient.offsets=PackedFloat32Array([0.,.17,.66,1.])
        glass.gradient.colors=PackedColorArray([Color("22272bf5"),Color("6b7176f2"),Color("484e52f4"),Color("181c20f6")])
    while shell.size()<shot.pose.size():shell.append(_piece(null))
    for i in shell.size():
        var copy:MeshInstance3D=shell[i]
        copy.visible=i<shot.pose.size()
        if not copy.visible:continue
        var row:Array=shot.pose[i]
        if copy.mesh!=row[0]:copy.mesh=row[0]
        if copy.transform!=row[1]:copy.transform=row[1]
    _update_section(true)
    modulate.a=1.
    _layout()
    show()
    set_process(true)
    queue_redraw()

func _update_section(force:=false):
    var count:=0
    # Start at the damage state before the oldest retained contact. Each
    # later contact contributes only after its own trace reaches the module.
    var highlights:Dictionary=tracks[0].existing.duplicate()
    var inside:=cutaway
    var moved:=false
    for hit in tracks:
        var progress:=_fraction(hit)
        if _flight(hit,progress):moved=true
        if hit.age<LEAD:continue
        if hit.inside and not hit.shell_stop and progress>=hit.shell_at:inside=true
        for mark in hit.marks:
            if progress+.0001<mark.at:continue
            if hit.index==burst:count+=1
            var age:float=hit.age-LEAD-_duration(hit)*mark.at
            var grade:int=2 if mark.grade==3 and mark.change and age<.16 else mark.grade
            highlights[mark.id]=maxi(grade,highlights.get(mark.id,-1))
    var arc:=mini(12,int(camera_time*25.))
    var update:bool=force or inside!=cutaway or count!=revealed or highlights!=last_heat
    var weight:=smoothstep(.12,1.,float(arc)/12.)
    var sight:Vector3=start_angle.slerp(bearing,weight).normalized()
    var at:=focus+sight*10.
    if last_arc==arc and not update and not moved and camera.position.is_equal_approx(at):return
    last_arc=arc
    camera.position=at
    camera.look_at(focus,Vector3.UP if absf(sight.y)<.985 else Vector3.RIGHT)
    camera.size=lerpf(2.79,frame_size,weight)
    cutaway=inside
    revealed=count
    if update:
        last_heat=highlights
        for key in innards:
            var ob:MeshInstance3D=innards[key]
            var external_optic:bool=key in OPTICS and highlights.has(key)
            ob.visible=(inside or external_optic) and (shot.equipped or key not in ["MAG","FEED","TRANSFER"])
            if not ob.visible:continue
            if highlights.has(key):
                ob.material_override=_heat(highlights[key])
            elif key=="HUMAN":
                ob.material_override=_paint("crew",Color("ebeae6"))
            elif key in DETAIL or key in OPTICS:
                ob.material_override=_paint("inside",Color("b6b9bb"))
            elif key in ["BULK","LINL","LINR"]:
                ob.material_override=_paint("baffle",Color("b8c1c56a"),1)
            else:
                ob.material_override=_paint("frame",Color("929ca130"),1)
        var finish:=_paint("outline",Color("c5cdd05b"),1) if inside else _paint("metal",Color("b6b7b3"))
        for i in shot.pose.size():
            var key:String=shot.pose[i][2]
            var ob:MeshInstance3D=shell[i]
            var surface:=_heat(highlights[key]) if highlights.has(key) else finish
            if ob.material_override!=surface:ob.material_override=surface
    view.render_target_update_mode=SubViewport.UPDATE_ONCE
    rendered+=1

func _heat(grade:int) -> ShaderMaterial:
    return _paint(str(grade),HEAT[grade],2)

func clear():
    if shot.is_empty():return
    shot={}
    _release_tracks()
    last_heat.clear()
    cutaway=false
    burst=0
    if view:view.render_target_update_mode=SubViewport.UPDATE_DISABLED
    hide()
    set_process(false)
    get_parent().queue_redraw()

func _layout():
    var hud=get_parent()
    var k:=clampf(minf(hud.size.x/1440.,hud.size.y/810.),.7,1.35)
    scale=Vector2.ONE*k
    position=Vector2(hud.size.x-(19.+size.x)*k,21.*k).round()

func _process(dt:float):
    if shot.is_empty():
        _prepare()
        return
    if not is_visible_in_tree():
        clear()
        return
    _layout()
    elapsed+=dt
    camera_time+=dt
    if elapsed>=HOLD+FADE:
        clear()
        return
    focus=focus.lerp(next_focus,1.-exp(-dt*11.))
    if focus.distance_squared_to(next_focus)<.00001:focus=next_focus
    for hit in tracks:hit.age+=dt
    while tracks.size()>1 and tracks[0].age>=HISTORY:
        _return_round(tracks.pop_front())
    modulate.a=1.-smoothstep(HOLD,HOLD+FADE,elapsed)
    _update_section()
    queue_redraw()

func _progress() -> float:
    return _fraction(shot)

func _fraction(data:Dictionary)->float:
    return clampf((data.age-LEAD)/_duration(data),0.,1.)

func _duration(data:Dictionary)->float:
    return CROSS if data.jet.is_empty() else JET_CROSS

func _screen(point:Vector3) -> Vector2:
    return IMAGE.position+camera.unproject_position(point)*.5

func _caption(where:Vector2,s:String,px:int,tint:Color,font:Font):
    var at:Vector2=(where-Vector2(.5*font.get_string_size(preload("res://content/words.gd").display(s),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x,0)).round()
    draw_string_outline(font,at,preload("res://content/words.gd").display(s),HORIZONTAL_ALIGNMENT_LEFT,-1,px,2,Color("090b0dd1"))
    draw_string(font,at,preload("res://content/words.gd").display(s),HORIZONTAL_ALIGNMENT_LEFT,-1,px,tint)
    # Overprint the title with the loaded HUD face. Duplicating a SystemFont
    # for a heavier weight would scan the OS font library on first impact.
    if px==18:draw_string(font,at+Vector2.RIGHT,preload("res://content/words.gd").display(s),HORIZONTAL_ALIGNMENT_LEFT,-1,px,tint)

# Preserve a short, readable damage caption while later projectiles are
# already moving. The count still belongs to the whole salvo.
func _priority(hit:Dictionary)->int:
    if hit.age>LEAD+_duration(hit)+.42:return 0
    var amount:=_fraction(hit)
    for mark in hit.marks:
        if mark.change and mark.grade==3 and mark.at<=amount+.0001:return 3
    if not hit.jet.is_empty() and hit.inside and amount<1.:return 2
    return 1

func _frame():
    # Keep the previous projectile projection. Only the outer few pixels
    # of the same image get a metal lip and two narrow glass readouts.
    draw_rect(Rect2(4,4,352,28),Color("0c1919ce"))
    draw_rect(Rect2(4,192,352,26),Color("0c1919ce"))
    for y in [32,192]:
        draw_line(Vector2(5,y),Vector2(355,y),Color("9baa8d90"),1.)
    draw_style_box(rim,IMAGE)
    for x in [8,352]:
        draw_line(Vector2(x,107),Vector2(x,115),Color("f6d29cbd"),1.)

func _draw():
    if shot.is_empty():return
    draw_texture_rect(glass,IMAGE,false)
    draw_texture_rect(view.get_texture(),IMAGE,false)
    var latest:Dictionary={}
    var shown:=0
    var best:=-1
    for hit in tracks:
        _trace(hit)
        if hit.age<LEAD:continue
        shown=hit.index
        var priority:=_priority(hit)
        if priority>=best:
            best=priority
            latest=hit
    _frame()
    if latest.is_empty():
        _caption(Vector2(180,24),"命中回放",16,IVORY,face)
        _caption(Vector2(180,210),"%d m"%roundi(shot.range),15,SIGNAL,digits)
        return
    var crew:=int(last_heat.get("HUMAN",0)!=3)
    var names:=PackedStringArray()
    var critical:=false
    var amount:=_fraction(latest)
    var resolved:=true
    for mark in latest.marks:
        if mark.at>amount+.0001:
            resolved=false
            continue
        if mark.id=="HUMAN" and mark.grade==3:crew=0
        if mark.change:
            names.append(mark.name)
            critical=critical or mark.grade==3
    var outcome:String=latest.result
    var tone:=IVORY
    if not names.is_empty() and not latest.shell_stop:
        outcome="命中"
        if critical:outcome="严重损伤"
        if critical:tone=Color("ffba51")
        if latest.rank==5 and resolved:
            outcome="目标失能"
            tone=Color("ff6951")
    var footer:String="  ·  ".join(names)
    if footer.is_empty():footer=latest.barrier if amount>=1. and latest.barrier!="" else latest.zone
    if not latest.jet.is_empty() and latest.inside:
        if amount<1.:footer="金属射流  ·  "+latest.zone
        elif latest.barrier!="":footer=latest.barrier
    if not latest.blast.is_empty():
        if not names.is_empty() and outcome=="命中":outcome="爆风" if latest.nearby else "高爆命中"
        if names.is_empty():footer="高爆  ·  "+latest.zone
        if latest.additional>0:_caption(Vector2(84,24),"波及 +%d"%latest.additional,13,Color("eac782"),face)
    if face.get_string_size(preload("res://content/words.gd").display(footer),HORIZONTAL_ALIGNMENT_LEFT,-1,16).x>325. and names.size()>2:
        footer=names[0]+"  ·  "+names[1]+"  +%d"%(names.size()-2)
    _caption(Vector2(180,25),outcome,18,tone,face)
    var caption_size:=15
    while caption_size>12 and face.get_string_size(preload("res://content/words.gd").display(footer),HORIZONTAL_ALIGNMENT_LEFT,-1,caption_size).x>255.:caption_size-=1
    draw_string(face,Vector2(14,210),preload("res://content/words.gd").display(footer),HORIZONTAL_ALIGNMENT_LEFT,255,caption_size,IVORY)
    draw_line(Vector2(277,196),Vector2(277,213),Color("425950"))
    _caption(Vector2(313,210),"%d m"%roundi(latest.range),15,SIGNAL,digits)
    if latest.source_pair and latest.source_side in ["L","R"]:
        _caption(Vector2(336,24),latest.source_side,16,SIGNAL,digits)
    if shown>1:
        _caption(Vector2(296,24),"×"+str(shown),15,Color("e6cf9d"),digits)
    if cutaway:
        var c:=Color("e6e9e9") if crew else Color("ff6951")
        draw_circle(Vector2(21,15),3.55,c)
        draw_colored_polygon(PackedVector2Array([Vector2(14,25),Vector2(15,21),Vector2(18,19),Vector2(24,19),Vector2(27,21),Vector2(28,25)]),c)
        _caption(Vector2(40,24),str(crew),16,c,digits)
    elif latest.additional==0:
        draw_circle(Vector2(22,19),4.,SIGNAL)
        draw_circle(Vector2(21,18),1.,IVORY)

func _stamp(id:int,at:Vector2,span:float,opacity:float,angle:=0.):
    Film.print_at(self,id,at,Vector2.ONE*span,Color(1.,1.,1.,opacity),angle)

func _flash(at:Vector2,unit:Vector2,t:float,spread:float,reach:float,energy:float):
    if t<0. or t>=1. or not IMAGE.has_point(at):return
    var fade:=1.-t
    var span:=minf(72.,reach)*(.55+.47*sqrt(t))
    _stamp(Film.SPALL,at,span,fade*energy,unit.angle())
    # A few illuminated fragments on the entry side. These have no hit data.
    for i in 8:
        var amount:=fmod(.17+i*.414213,1.)
        var v:=unit.rotated(spread*(fmod(i*.618034,1.)*2.-1.))*reach*(.18+amount*.56)
        var p:=at+v*(1.-fade*fade)
        var q:=at+v*maxf(0.,1.-fade*fade-.17*fade-.025)
        Film.streak(self,Film.APPROACH,q,p,4.+amount*3.,fade*energy)

# Every streak below belongs to a recorded secondary ray. Never retrace against
# the current pose, and never replace the accumulated camera during a volley.
func _secondary(track:Dictionary,t:float):
    if t<0. or t>1.32:return
    var alpha:float=(1.-smoothstep(.42,1.28,t))*(1. if track.index==burst else .51)
    if not track.blast.is_empty():
        var origin:=_screen(track.blast.origin)
        if t<.32:_stamp(Film.SPALL,origin,48.+t*184.,1.-t/.32)
    for ray in track.fragments:
        var exterior:bool=ray.kind=="blast"
        var from:=_screen(ray.start)
        var to:=_screen(ray.end)
        var duration:=_duration(track)*(.1+.40*clampf(ray.start.distance_to(ray.end)/maxf(.01,track.blast.radius),0.,1.) if exterior else clampf(.17+.56*track.entry.distance_to(ray.end),.22,.88))
        var tip:=from.lerp(to,clampf(t/maxf(.02,duration),0.,1.))
        var opacity:float=alpha*(.90 if ray.damaged else .26)
        Film.streak(self,Film.GLANCE if exterior else Film.TRACER,from,tip,6. if ray.damaged else 3.5,opacity)
        if t>=duration and ray.damaged:
            _stamp(Film.GLINT,to,13.,opacity)
        elif t>=duration and ray.get("barrier","")!="":
            _stamp(Film.SCAR,to,8.,opacity)

func _trace(recorded:Dictionary):
    var age:float=recorded.age
    var time:=age-LEAD
    var p:=_fraction(recorded)
    _secondary(recorded,time)
    if recorded.nearby:return
    if recorded.index<burst and time>=_duration(recorded):
        var fade:float=(1.-smoothstep(.45,HISTORY,age))*.54
        var start:=_screen(recorded.entry)
        var finish:=_screen(recorded.end)
        var heading:=(start-_screen(recorded.entry-recorded.direction)).angle()
        _stamp(Film.SCAR,start,14.,fade,heading)
        if recorded.blast.is_empty() and (recorded.inside or recorded.result=="跳弹"):
            var jet:bool=not recorded.jet.is_empty()
            var ink:=Film.JET if jet else (Film.GLANCE if recorded.result=="跳弹" else Film.TRACER)
            Film.streak(self,ink,start,finish,8. if jet else 6.,fade)
        return
    var moving:MeshInstance3D=recorded.round
    if not recorded.jet.is_empty():
        _trace_jet(recorded,moving,time,p)
        return
    var d:Vector3=recorded.direction
    var a:=_screen(recorded.entry-d*1.42)
    var b:=_screen(recorded.entry)
    var c:=_screen(recorded.end)
    var forward:=(b-a).normalized()
    var bounce:bool=recorded.result=="跳弹"
    var tail:=_screen(moving.transform*Vector3(0,0,.224)) if moving!=null else b
    var incoming:=b if time>=0. else a.lerp(b,clampf((tail-a).dot(forward)/maxf(.01,a.distance_to(b)),0.,1.))
    Film.streak(self,Film.APPROACH,a,incoming,9.,1.-.76*smoothstep(.16,.7,time))
    if time<0.:return
    if recorded.blast.is_empty() and (recorded.inside or bounce):
        var amount:=clampf((tail-b).dot(c-b)/maxf(.001,c.distance_squared_to(b)),0.,p) if moving!=null else p
        Film.streak(self,Film.GLANCE if bounce else Film.TRACER,b,b.lerp(c,amount),9.,1.-.36*smoothstep(CROSS+.02,CROSS+.62,time))
    _stamp(Film.SCAR,b,18.,.95,forward.angle())
    _flash(b,-forward,time/.255,1.4,53.,.98)
    if recorded.inside:
        _flash(b,forward,time/.33,.54,minf(b.distance_to(c)*.83,43.),.88)
    for mark in recorded.marks:
        if mark.at>p or not mark.change:continue
        _flash(_screen(mark.pt),forward,(time-mark.at*CROSS)/.245,1.1,21.,.86)
    if p==1. and (recorded.shell_stop or recorded.barrier!=""):_flash(c,-forward,(time-CROSS)/.21,1.3,19.,.9)

func _trace_jet(recorded:Dictionary,moving:MeshInstance3D,t:float,progress:float):
    var entry:=_screen(recorded.entry)
    var previous:=_screen(recorded.entry-recorded.direction*1.42)
    var dir:Vector2=(entry-previous).normalized()
    if t<0.:
        var tail:=_screen(moving.transform*Vector3(0,0,.616))
        Film.streak(self,Film.APPROACH,previous-dir*32.,tail,15.,.97)
        _stamp(Film.GLINT,tail,21.,.94,dir.angle())
        return
    _stamp(Film.SCAR,entry,21.,.99,dir.angle())
    _flash(entry,-dir,t/.39,1.46,73.,1.)
    if not recorded.inside:return
    var end:=_screen(recorded.end)
    var tip:=entry.lerp(end,progress)
    var fade:=1.-.58*smoothstep(JET_CROSS+.1,JET_CROSS+.62,t)
    var total:=maxf(.001,recorded.entry.distance_to(recorded.end))
    var last:=entry
    var energy:=1.
    # Narrow the luminous kernel at the recorded contacts. Entry, timing
    # and stopping point are never inferred from the decorative artwork.
    for sample in recorded.jet.samples:
        var along:float=recorded.entry.distance_to(sample.point)/total
        var stop:=entry.lerp(end,minf(progress,along))
        Film.streak(self,Film.JET,last,stop,8.+9.*energy,fade*(.71+.29*energy))
        if along>=progress:break
        energy=sample.remaining
        last=stop
    var live:=1.-smoothstep(.7,1.04,t)
    if live>0.:
        for i in 7:
            var phase:=fmod(t*1.54+float(i)*.6180339,1.)
            if phase>progress:continue
            var tail:=maxf(0.,phase-.088)
            var side:float=1. if i%2 else -1.
            var spread:=dir.orthogonal()*side*(1.7+float(i%4)*1.12)
            var a:=entry.lerp(end,tail)+spread*tail
            var b:=entry.lerp(end,phase)+spread*phase
            Film.streak(self,Film.APPROACH,a,b,5.2,fade*live*.86)
        _stamp(Film.GLINT,tip,21.*(.72+.28*energy),live,dir.angle())
    for mark in recorded.marks:
        if mark.at>progress or not mark.change:continue
        _flash(_screen(mark.pt),dir,(t-mark.at*JET_CROSS)/.21,.84,23.,.95)
    if recorded.jet.stop=="partition" or recorded.jet.stop=="shell":_flash(end,-dir,(t-JET_CROSS)/.26,1.44,29.,.9)
