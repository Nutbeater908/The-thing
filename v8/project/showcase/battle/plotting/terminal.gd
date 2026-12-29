extends "../deployment.gd"
## The physical controls forward all orders to V8. Only selection and presentation live here.
const Metal=preload("../../bay/console/metal.gd")
const Key=preload("../../bay/console/instruments/key_face.gd")
const Tube=preload("../../bay/console/instruments/library/zs6/display.tscn")
const Parts="res://showcase/bay/console/instruments/library/controls/"
const Plot=preload("glass.gd")
const Readout=preload("signal.gd")
const ORIGINAL=preload("profile_cast_original.png")
const REINFORCED=preload("profile_cast_reinforced.png")
const IV=Color("ede8cd")
const ASH=Color("c1c4b1")
const AMBER=Color("ffd080")
const WELL=Color("121613")
const CAPS={"ai":"b1-1","drive":"b3-4","take":"b3-4","resume":"b3-1","bay":"a1-1","retry":"b3-1","difficulty":"a1-1","exercise":"b1-1","watch":"a1-1","pilot":"b1-1","wing":"b1-1","hold":"b1-1","commit":"b3-4","paper":"a1-1"}
var drums={}
var portraits={}
var plates=[]
var caps={}
var bulbs=[]
var tube
var signal_view
var glass
var guard
var deployment_timer:=0.
var booted:=false
var hover_lane:=-1
var status_light
var screen_rect:Rect2
var ready_drops:=[Vector3.INF,Vector3.INF]
var active_id:=-1
var seat_lamp=ShaderMaterial.new()

const Draft=preload("formation.gd")
var plan=Draft.new()
var paper_variant:=0
var dragging:=-1
var drag_origin:=Vector2.ZERO
var ghost:=Vector3.INF
var drag_note:=""
var warning:=""
var note:=""
var note_until:=0
var assignment_rect:Rect2
var form_rect:Rect2
const NEW_KEYS={"pilot":"亲驾","wing":"AI","hold":"预备","commit":"确认出击","paper":"米白纸"}

func is_pad()->bool:
    return scene!=null and scene.has_method("is_blockout") and scene.is_blockout()

func gate(index:int)->String:
    return ["西场 · 北","西场 · 南"][index] if is_pad() else ["南门 · 左","南门 · 右"][index]

func preparing()->bool:
    return not scene.started and op.result==""

func change_paper():
    paper_variant=1-paper_variant
    get_window().set_meta("field_paper",paper_variant)
    _sync()

func _assign(job:int):
    if not preparing() or op.roster[selected].status!="reserve":return
    note=""
    if job==Draft.PILOT and scene.has_method("arena_order"):
        var previous:=plan.pilot()
        if previous>=0 and previous!=selected:plan.assign(previous,plan.role[selected])
    plan.assign(selected,job)
    _sync()

func cancel_local()->bool:
    if dragging>=0:
        dragging=-1
        ghost=Vector3.INF
        drag_note=""
        _sync()
        return true
    if guard and guard.cover_open:
        guard.set_cover(false)
        confirming=false
        return true
    return false

func commit_plan()->bool:
    if not visible or not preparing() or dragging>=0:return false
    if not scene.launch_formation():
        _sync()
        return false
    return true

func _alert(reason:String):
    note=reason
    note_until=Time.get_ticks_msec()+2300
    queue_redraw()

func _point(at:Vector2)->Vector3:
    var v:Vector2=((at-region.position)/ppm).snapped(Vector2.ONE*.5)
    return Vector3(v.x,0,v.y)

func _drag_position(at:Vector2)->Vector3:
    # Keep the grabbed point under the cursor even when picked near a badge edge.
    var anchor:Vector3=plan.positions[dragging]
    var offset:=at-drag_origin
    if offset.length_squared()<=9.:return anchor
    return _point(_project(anchor)+offset)

func arrange(id:int,world:Vector3)->bool:
    if not preparing() or not cards.has(id) or op.roster[id].status!="reserve":return false
    var reason:String=plan.check_spot(scene,id,world)
    if reason!="":
        _alert(reason)
        return false
    note=""
    plan.positions[id]=world
    if plan.role[id]==Draft.HOLD:plan.assign(id,Draft.AUTO)
    _sync()
    return true

func face_at(at:Vector2):
    if plan.role[selected]==Draft.HOLD:
        _alert("先将预备机放入布阵区")
        return
    var diff=at-_project(plan.positions[selected])
    if diff.length()>3.:
        plan.headings[selected]=diff.angle()
        note=""
        _sync()

func setup(b):
    if b.has_method("is_blockout"):preload("../../livery/grain.gd").warm()
    _typeset(600)
    super(b)
    texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    seat_lamp.shader=preload("white_lens.gdshader")
    var backing=ColorRect.new()
    backing.color=Color("131612")
    backing.show_behind_parent=true
    backing.mouse_filter=MOUSE_FILTER_IGNORE
    add_child(backing)
    backing.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    for i in 6:
        var plate=ColorRect.new()
        plate.show_behind_parent=true
        plate.material=ShaderMaterial.new()
        plate.material.shader=preload("housing.gdshader")
        plate.material.set_shader_parameter("shift",Vector2(181*i,311*i))
        plate.material.set_shader_parameter("side",[.74,.14,.7,.96,.91,.94][i])
        plate.mouse_filter=MOUSE_FILTER_IGNORE
        add_child(plate)
        plates.append(plate)
    glass=Plot.new()
    glass.host=self
    glass.mouse_filter=MOUSE_FILTER_IGNORE
    add_child(glass)
    glass.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    if b.has_method("cancel_sortie"):
        buttons.exercise=_button("取消出击",b.cancel_sortie)
        buttons.exercise.tooltip_text="取消本次布阵，不消耗部署点"
    else:
        buttons.exercise=_button("切换任务",func():scene.next_exercise())
        buttons.exercise.tooltip_text="T 切换任务，Shift + T 反向切换。首台出击后锁定。"
    paper_variant=get_window().get_meta("field_paper",0)
    buttons.pilot=_button("",_assign.bind(Draft.PILOT))
    buttons.wing=_button("",_assign.bind(Draft.AUTO))
    buttons.hold=_button("",_assign.bind(Draft.HOLD))
    buttons.commit=_button("",commit_plan)
    buttons.paper=_button("",change_paper)
    buttons.commit.tooltip_text="确认全队部署，扣除部署点，开始计时。Enter"
    buttons.paper.tooltip_text="切换纸张样本。F6"
    buttons.pilot.tooltip_text="与原亲驾机换席。原机接替所选机的预备或 AI 角色。" if b.has_method("arena_order") else "接管所选机体，原亲驾机体转交 AI。"
    buttons.wing.tooltip_text="分队驾驶员随第一批出击。"
    buttons.hold.tooltip_text="暂不出击，不消耗部署点，战斗中可增援。"
    for id in _slots:
        if op.roster[id].status!="reserve":plan.role[id]=Draft.HOLD
    if plan.pilot()==-1:
        for id in _slots:
            if op.roster[id].status=="reserve":
                plan.assign(id,Draft.PILOT)
                break
    if b.has_method("choose_drum"):
        for side in ["L","R"]:
            var key=Key.new()
            var button=_button("",_swap_drum.bind(side))
            button.add_child(key)
            key.attach(button,"b1-1","","")
            drums[side]=key
    for id in CAPS:
        if not buttons.has(id):continue
        var key=Key.new()
        var button=buttons[id]
        button.custom_minimum_size=Vector2.ZERO
        button.text=""
        button.add_theme_font_size_override("font_size",1)
        button.add_child(key)
        key.attach(button,CAPS[id],COMMANDS.get(id,""),"")
        caps[id]=key
    for id in _slots:
        var bulb=control("l1-0")
        bulbs.append(bulb)
    status_light=control("l1-1")
    guard=control("t3-3",true)
    guard.tooltip_text="掀开保险盖，再拨动开关确认撤退。按下上盖取消。"
    guard.cover_changed.connect(func(open):
        confirming=open
        queue_redraw())
    guard.changed.connect(func(value):
        if value>0 and confirming and guard.cover_open and guard.visible and scene.started and op.result=="":
            confirming=false
            scene.command("retreat",selected,lane))
    for i in 2:
        spawns[i].mouse_entered.connect(preview_lane.bind(i))
        spawns[i].mouse_exited.connect(preview_lane.bind(-1))
    mouse_exited.connect(clear_target)
    tube=Tube.instantiate()
    tube.raster=Vector2i(432,330)
    tube.look=1 if "--zs6-b" in OS.get_cmdline_user_args() else 2
    tube.brightness=.95
    add_child(tube)
    signal_view=Readout.new()
    signal_view.host=self
    tube.set_content(signal_view)
    booted=true
    _layout()

func _swap_drum(side:String):
    if selected>=0 and visible:scene.choose_drum(selected,side)

func _has_drum(row)->bool:
    return not drums.is_empty() and row.status=="reserve" and op.result=="" and "t73_c" in [row.outfit.L,row.outfit.R]

func _sync_drums(row):
    if drums.is_empty():return
    for side in drums:
        var key=drums[side]
        key.host.visible=_has_drum(row) and row.outfit[side]=="t73_c"
        if not key.host.visible:continue
        var both:bool=row.outfit.L==row.outfit.R
        var width=assignment_rect.size.x-16
        if both:width=width*.5-2
        _place(key.host,Rect2(assignment_rect.position+Vector2(8+(width+4 if both and side=="R" else 0),93),Vector2(width,47)))
        var active:bool=row.outfit.get("he_"+side,false)
        var mark=("左" if side=="L" else "右")+("舱  " if both else "舱   T73   /   ")
        key.host.tooltip_text="切换这台机体的整鼓弹种。破甲适合穿甲，高爆适合破坏外部构件。"
        key.sync(mark+("高爆" if active else "破甲")+(" ×8" if both else "   × 8"),"",active,true)

# Keep the scene resources, not the live controls or any signal connections.
# Atlas textures and system faces otherwise reload on every lamp transition.
static var _modules:Dictionary={}
static var _instrument_faces:Array[SystemFont]=[]

static func _instrument(code:String):
    if not _modules.has(code):_modules[code]=load(Parts+code+"/module.tscn")
    return _modules[code].instantiate()

func control(code:String,enable:=false):
    var part=_instrument(code)
    if _instrument_faces.is_empty():
        _instrument_faces.assign([part.typeset,part.captions])
    else:
        part.typeset=_instrument_faces[0]
        part.captions=_instrument_faces[1]
    part.custom_minimum_size=Vector2.ZERO
    part.interactive=enable
    add_child(part)
    return part

func lamp(node,index:int,mode:int):
    var variant="l1-"+str(index)
    if node.profile.id!=variant:
        var part=_instrument(variant)
        node.profile=part.profile
        node.atlas=part.atlas
        part.free()
        node.queue_redraw()
    node.modulate=Color(0.95,1,1) if index==0 else Color.WHITE
    if node.value!=mode:node.set_value(mode)

func preview_lane(index:int):
    hover_lane=index
    queue_redraw()
    glass.queue_redraw()

func clear_target():
    if active_id<0:return
    active_id=-1
    mouse_default_cursor_shape=CURSOR_ARROW
    glass.queue_redraw()

func choose_position(at:Vector2)->bool:
    var picked=glass.pick(at)
    if picked>=0:
        select_unit(picked)
        return true
    if preparing():
        var loc=_point(at)
        if plan.band.has_point(Vector2(loc.x,loc.z)):return arrange(selected,loc)
        return false
    if op.roster[selected].status=="reserve" and op.result=="":
        for i in 2:
            var pos=ready_drops[i] if ready_drops[i].is_finite() else scene.spawns[i]
            if at.distance_to(_project(pos))<20:
                select_lane(i)
                return true
    return false

func select_lane(index:int):
    if selected>=0 and op.roster[selected].status!="reserve":return
    if guard and guard.cover_open:guard.set_cover(false)
    super(index)

func select_unit(id:int):
    if guard and guard.cover_open:guard.set_cover(false)
    note=""
    super(id)

func _gui_input(e):
    if not e is InputEventMouse:return
    if not booted:return
    if preparing():
        if e is InputEventMouseMotion and dragging>=0:
            ghost=_drag_position(e.position)
            drag_note=plan.check_spot(scene,dragging,ghost)
            glass.queue_redraw()
            queue_redraw()
            accept_event()
            return
        if e is InputEventMouseButton:
            if e.button_index==MOUSE_BUTTON_LEFT and not e.pressed and dragging>=0:
                var id=dragging
                var target:=_drag_position(e.position)
                dragging=-1
                ghost=Vector3.INF
                drag_note=""
                if target!=plan.positions[id]:arrange(id,target)
                _sync()
                accept_event()
                return
            if e.pressed and region.has_point(e.position):
                if e.button_index==MOUSE_BUTTON_RIGHT:
                    if not cancel_local():face_at(e.position)
                    accept_event()
                    return
                if e.button_index==MOUSE_BUTTON_LEFT:
                    var id=glass.pick(e.position)
                    if id>=0:
                        select_unit(id)
                        dragging=id
                        drag_origin=e.position
                        ghost=plan.positions[id]
                        accept_event()
                        return
    if not region.has_point(e.position):
        clear_target()
        return
    if e is InputEventMouseMotion:
        var next=glass.pick(e.position)
        if next!=active_id:
            active_id=next
            mouse_default_cursor_shape=CURSOR_POINTING_HAND if next>=0 else CURSOR_ARROW
            glass.queue_redraw()
    if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.pressed:
        if choose_position(e.position):accept_event()

func _layout():
    if not booted:return
    var h=floorf(minf(size.y-16.,minf((size.x-718.)*1.10+20.,928.)))
    var middle=floorf((h-68.)/1.10)+58.
    var side=minf(floorf((size.x-middle-28.)*.5),394.)
    var width=side*2+middle+12
    main=Rect2(((size-Vector2(width,h))*.5).round(),Vector2(width,h))
    left=Rect2(main.position,Vector2(side,h))
    chart=Rect2(left.end.x+6,left.position.y,middle,h)
    right=Rect2(chart.end.x+6,left.position.y,side,h)
    var extent:Vector2=scene.data.arena_extent if is_pad() else Vector2(160,176)
    ppm=minf((middle-58.)/extent.x,(h-68.)/extent.y)
    region=Rect2((chart.get_center()-extent*ppm*.5).round(),extent*ppm)
    var card_h=floorf((h-409.)/3.)
    assignment_rect=Rect2(left.position+Vector2(16,119+3*card_h),Vector2(side-32,h-205-3*card_h))
    var key_w=(side-27.)/3.
    for i in 3:
        _place(buttons[["pilot","wing","hold"][i]],Rect2(left.position.x+14+key_w*i,assignment_rect.end.y-57,key_w,55))
    for i in 3:
        var slot=Rect2(left.position+Vector2(10,107+i*card_h),Vector2(side-20,card_h-5))
        _place(cards[_slots[i]],slot)
        place_control(bulbs[i],Rect2(slot.end.x-40,slot.position.y+8,32,32))
        skin(i+3,slot)
    skin(0,left)
    skin(1,chart)
    skin(2,right)
    var x=right.position.x+18
    var y=right.position.y
    var width_r=side-36.
    screen_rect=Rect2(x+7,y+140,width_r-14,roundf((width_r-14)*330./432.))
    place_control(tube,screen_rect)
    place_control(status_light,Rect2(right.end.x-57,y+10,40,40))
    for i in 2:
        var p=_project(scene.spawns[i])
        _place(spawns[i],Rect2(region.get_center().x+(-165 if i==0 else 25),region.end.y+55 if is_pad() else p.y+25,140,46))
    form_rect=Rect2(x,y+screen_rect.size.y+165,width_r,right.end.y-171-y-screen_rect.size.y-165)
    _place(buttons.paper,Rect2(right.end.x-151,right.end.y-73,137,53))
    _place(buttons.commit,Rect2(x-4,right.end.y-158,width_r+8,65))
    _place(buttons.ai,Rect2(x-4,right.end.y-158,129,65))
    _place(buttons.drive,Rect2(x+126,right.end.y-158,width_r-122,65))
    for id in ["take","retry"]:
        _place(buttons[id],Rect2(x-4,right.end.y-158,width_r+8,65))
    _place(buttons.bay,Rect2(x-4,right.end.y-73,142,53))
    _place(buttons.exercise,Rect2(left.position.x+14,left.end.y-68,side*.49-14,54))
    _place(buttons.difficulty,Rect2(left.position.x+side*.49,left.end.y-68,side*.51-14,54))
    place_control(guard,Rect2(right.end.x-88,right.end.y-86,78,78))
    _sync()

func skin(i:int,r:Rect2):
    var p=plates[i]
    place_control(p,r)
    p.material.set_shader_parameter("extent",r.size)

func place_control(c:Control,r:Rect2):
    c.size=r.size.round()
    c.position=r.position.round()

func _sync():
    if not booted or selected<0:return
    super()
    var row=op.roster[selected]
    _sync_drums(row)
    var completed:bool=op.result!=""
    var draft:=preparing()
    var deploying:bool=row.status=="reserve" and not completed and not draft
    if draft:
        buttons.ai.hide()
        buttons.drive.hide()
        warning=plan.check(scene)
    for action in ["pilot","wing","hold"]:
        buttons[action].visible=draft
        buttons[action].disabled=row.status!="reserve"
    buttons.commit.visible=draft
    buttons.commit.disabled=warning!=""
    buttons.paper.visible=draft or completed
    for i in 2:
        spawns[i].visible=deploying
        ready_drops[i]=scene._drop(row,i) if deploying else Vector3.INF
    if deploying and not ready_drops[lane].is_finite():
        buttons.ai.disabled=true
        buttons.drive.disabled=true
    buttons.exercise.visible=not scene.started and not completed
    _place(buttons.watch,Rect2(left.position.x+17,left.end.y-67,133,52))
    buttons.retreat.hide()
    guard.visible=scene.started and not completed
    if guard.cover_open and (not guard.visible or not confirming):guard.set_cover(false)
    if not deploying:hover_lane=-1
    if buttons.resume.visible:
        var current=selected==scene.current_id
        _place(buttons.resume,Rect2(right.position.x+14,right.end.y-158,right.size.x-28,65) if current else Rect2(left.position.x+158,left.end.y-67,left.size.x-173,52))
    for id in caps:
        var nameplate=COMMANDS.get(id,"")
        if id=="difficulty":nameplate="难度   "+("轻松" if get_window().get_meta("easy_battle",true) else "标准")
        if id=="exercise":
            nameplate="切换任务"
            if scene.has_method("is_blockout"):nameplate="切至钢厂" if is_pad() else "切至白盒"
            if scene.has_method("cancel_sortie"):nameplate="返回战区" if not campaign.is_empty() else "返回机库"
        if id=="resume" and selected!=scene.current_id:nameplate="返回"
        if id=="bay":nameplate="调整装配" if scene.has_method("cancel_sortie") else "回整备间"
        if NEW_KEYS.has(id):nameplate=NEW_KEYS[id]
        if id=="paper":nameplate="暖灰纸" if paper_variant else "米白纸"
        var engaged=id==["pilot","wing","hold"][plan.role[selected]]
        caps[id].sync(nameplate,"",engaged,true)
    for id in _slots:
        var item=op.roster[id]
        var dark:bool=item.status in ["unavailable","withdrawn"]
        bulbs[id].material=seat_lamp if id==scene.current_id and item.status=="active" else null
        var tone=2 if item.status=="disabled" else 1 if item.status=="reserve" and not op.can_deploy(id) and not completed else 0
        lamp(bulbs[id],tone,0 if dark or (draft and id!=selected) else 2 if item.status=="active" and id!=scene.current_id and not completed and not scene.paused else 1)
    lamp(status_light,1 if scene.paused or not scene.started else 0,1)
    signal_view.queue_redraw()
    glass.queue_redraw()
    queue_redraw()

func _process(dt):
    if not booted or not visible or selected<0:return
    if note!="" and Time.get_ticks_msec()>note_until:
        note=""
        queue_redraw()
    deployment_timer+=dt
    if deployment_timer<.085:return
    deployment_timer=0.
    if scene.started and not scene.paused and op.result=="":_sync()

func inset(r:Rect2,c:=WELL):
    draw_rect(Rect2(r.position+Vector2(0,2),r.size),Color("989781"))
    draw_rect(r,Color("080b08"))
    draw_rect(r.grow(-2),Color("252920"))
    draw_rect(r.grow(-4),c)

func seam(x,y,w):
    _line(Vector2(x,y),Vector2(x+w,y),Color("1b1e17"))
    _line(Vector2(x,y+1),Vector2(x+w,y+1),Color("828571"))

func print_at(p:Vector2,s:String,px:=16,c:=IV,align:=0,num:=false):
    _txt(p+Vector2(0,1),s,px,Color(0,0,0,.68),align,num)
    _txt(p,s,px,c,align,num)

func _draw():
    if not booted or not scene or selected<0:return
    for r in [left,chart,right]:
        for i in 4:
            var x=r.position.x+12 if i%2==0 else r.end.x-12
            var y=r.position.y+12 if i<2 else r.end.y-12
            Metal.bolt(self,Vector2(x,y),[.84,-.58,-.93,.41][i])
    _draw_roster()
    _draw_orders()

func counter(x,y,value:String,px,shade):
    var w=roundf(px*.71)
    for i in value.length():
        var p=Vector2(x+w*i,y)
        if value[i]!=":":
            draw_rect(Rect2(p,Vector2(w-1,px+7)),Color("10120e"))
            draw_rect(Rect2(p+Vector2(1,1),Vector2(w-3,(px+5)*.5)),Color("242620"))
        _txt(p+Vector2(w*.5,px),value[i],px,shade,1,true)

# DP is always right-aligned. Leave the gap intact even for long variant names.
func weapon_line(label:String,available:float)->Dictionary:
    var px:=17
    while px>13 and numbers.get_string_size(preload("res://content/words.gd").display(label),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>available:
        px-=1
    if numbers.get_string_size(preload("res://content/words.gd").display(label),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>available:
        while not label.is_empty() and numbers.get_string_size(preload("res://content/words.gd").display(label+"…"),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>available:
            label=label.left(-1)
        label=label+"…" if not label.is_empty() else ""
    return {"text":label,"size_px":px}

func _draw_roster():
    var a=left.position
    var b=left.end
    var w=left.size.x
    print_at(a+Vector2(25,36),"分队机库",23)
    print_at(Vector2(b.x-24,a.y+34),"ROSTER    /    03",15,ASH,2,true)
    seam(a.x+20,a.y+51,w-40)
    print_at(a+Vector2(22,78),"部署点",16,ASH)
    counter(a.x+82,a.y+60,"%04d"%op.dp.player,28,AMBER)
    print_at(a+Vector2(169,85),"DP",18,AMBER,0,true)
    var eta:float=op.next_support("player")
    print_at(Vector2(b.x-22,a.y+83),"补给  "+(_time(eta) if eta>=0 else "--:--"),16,IV,2)
    for id in _slots:
        var row=op.roster[id]
        var slot=cards[id].get_rect()
        var chosen=id==selected
        var dead:bool=row.status=="disabled"
        var color=AMBER if chosen else IV
        var label=Draft.ROLES[plan.role[id]] if preparing() else "预备"
        if dead:label="失能"
        elif row.status=="active":label="本机" if id==scene.current_id else "AI 作战"
        elif row.status=="withdrawn":label="已撤离"
        elif row.status=="unavailable":label="缺件"
        elif not preparing() and op.result=="" and not op.can_deploy(id):label="待补给"
        if chosen or cards[id].is_hovered():
            draw_rect(slot.grow(-3),Color("ffbc490e") if chosen else Color("ffffff0f"))
            draw_rect(slot.grow(-4),color,false,1.5)
            if chosen:draw_rect(Rect2(slot.position+Vector2(4,6),Vector2(4,slot.size.y-12)),AMBER)
        var p=slot.position
        var frame=Rect2(p+Vector2(15,10),Vector2(slot.size.x*.287,slot.size.y-20))
        inset(frame,Color("1d241f"))
        var image=portraits.get(id,REINFORCED if row.reinforced else ORIGINAL)
        var factor=minf((frame.size.x-11)/image.get_width(),(frame.size.y-10)/image.get_height())
        var dims=image.get_size()*factor
        var box=Rect2(frame.get_center()-dims*.5,dims)
        draw_texture_rect(image,Rect2(box.position+Vector2(2,3),dims),false,Color(0,0,0,.65))
        draw_texture_rect(image,box,false,Color(.5,.49,.46) if dead else (Color.WHITE if portraits.has(id) else Color(1.21,1.20,1.17)))
        var tx=frame.end.x+14
        print_at(Vector2(tx,p.y+31),row.name,19,color)
        print_at(Vector2(slot.end.x-42,p.y+30),label,16,RED if dead else IV,2)
        if row.has("fit_note") and slot.size.y>=97.:
            var summary=weapon_line(row.fit_note,slot.end.x-tx-15.)
            print_at(Vector2(tx,slot.get_center().y+5),summary.text,summary.size_px,ASH,0,true)
        var y=slot.end.y-22
        var bill:="%d DP"%row.cost
        var label_x:float=slot.end.x-19
        var available:float=label_x-tx-numbers.get_string_size(preload("res://content/words.gd").display(bill),HORIZONTAL_ALIGNMENT_LEFT,-1,18).x-12.
        var gun_line=weapon_line(row.get("weapon_name",CATALOG.player_default.get("short_name")),available)
        print_at(Vector2(tx,y),gun_line.text,gun_line.size_px,ASH,0,true)
        print_at(Vector2(label_x,y),bill,18,color,2,true)
    var rack=assignment_rect
    inset(rack,Color("252c25"))
    var x=rack.position.x+14
    var end=rack.end.x-14
    var top=rack.position.y
    var item=op.roster[selected]
    print_at(Vector2(x,top+28),"单机配置",18)
    print_at(Vector2(end,top+28),"UNIT   /   %02d"%(selected+1),15,AMBER,2,true)
    seam(x,top+42,end-x)
    var plate=CATALOG.reinforced if item.reinforced else CATALOG.original
    var heading=roundi(wrapf(rad_to_deg(plan.headings[selected])+90.,0.,360.))%360
    var direction="待命" if plan.role[selected]==Draft.HOLD else "%03d°"%heading
    if not preparing():direction="在场" if item.status=="active" else "预备" if item.status=="reserve" else "离队"
    var info=[item.pilot,item.get("armor_name",plate.display_name),direction]
    if _has_drum(item):
        print_at(Vector2(x,top+72),info[1],16,IV)
        print_at(Vector2(end,top+72),"朝向  "+direction if preparing() else "预备",16,IV,2)
    else:
        for i in 3:
            print_at(Vector2(x,top+69+28*i),["驾驶员","主装甲","初始朝向" if preparing() else "状态"][i],15,ASH)
            print_at(Vector2(end,top+69+28*i),info[i],16,IV,2)
    if not preparing():
        seam(x,top+142,end-x)
        print_at(Vector2(x,top+172),"补给周期    +%d DP  /  %d s"%[op.rules.supply_dp,op.rules.supply_period],16,ASH)
    if op.result!="":
        print_at(Vector2(left.get_center().x,b.y-34),"战斗结束    /    "+op.result,20,AMBER,1)
    elif scene.started and scene.current_id<0:
        print_at(Vector2(b.x-25,b.y-34),"选择机体接管",16,IV,2)

func _draw_orders():
    var p=right.position
    var b=right.end
    var width=right.size.x
    var c=right.get_center().x
    var done=op.result!=""
    var state="作战结束" if done else "战术暂停" if scene.paused else "实时调度" if scene.started else "战前部署"
    var site_name:String=campaign.get("name","调车场" if is_pad() else "轧钢区")
    print_at(p+Vector2(25,36),site_name,clampi(floori((width-169)/maxi(1,site_name.length())),14,23))
    print_at(Vector2(b.x-61,p.y+35),state,19,AMBER if not scene.started or scene.paused else Metal.MINT,2)
    seam(p.x+20,p.y+51,width-40)
    print_at(p+Vector2(23,81),"任务时限" if not scene.started else "剩余时间",16,IV)
    var hint="确认出击后计时" if not scene.started else "战局冻结" if scene.paused else "战斗进行中"
    print_at(p+Vector2(23,106),hint if not done else "行动终止",14,ASH)
    counter(b.x-154,p.y+64,_time(op.duration-op.elapsed),36,IV)
    draw_style_box(Metal.box(Color("1d221b"),Color("949378"),17,2,5),screen_rect.grow(12))
    draw_style_box(Metal.box(Color("060a06"),Color("080b09"),13,3,0),screen_rect.grow(8))
    if preparing():
        _draw_form()
        seam(p.x+18,b.y-89,width-36)
        return
    var top=screen_rect.end.y+14
    var row=op.roster[selected]
    var reserve=row.status=="reserve"
    var pad=b.y-165
    var extra=(pad-top-136.)*.5
    var info=Rect2(p.x+19,top+maxf(10.,extra*.6),width-38,pad-top-maxf(16.,extra*1.2))
    inset(info,Color("212620"))
    var x=info.position.x+15
    var y=info.position.y
    var end=info.end.x-15
    var line=info.size.y/4.
    var tag=gate(lane)
    var label="出击后剩余"
    var desc="%d DP"%(op.dp.player-row.cost)
    var note="选择西侧入口" if is_pad() else "在地图南侧选择入口"
    var tint=AMBER
    if done:
        tag=op.result
        label="行动用时"
        desc=_time(op.elapsed)
        note=op.reason
    elif reserve:
        if not ready_drops[lane].is_finite():
            note="入口被阻挡，请更换位置"
            tint=RED
        elif row.cost>op.dp.player:
            label="部署点不足"
            desc="还差 %d DP"%(row.cost-op.dp.player)
            note="等待补给或接管在场机体"
            tint=AMBER
        elif scene.started:note="确认出击后扣除部署点"
        if ready_drops[lane].is_finite() and row.cost<=op.dp.player and hover_lane>=0:
            var target=ready_drops[hover_lane]
            note="入口阻塞，请换侧" if not target.is_finite() else "预览   %s   /   朝%s进场"%[gate(hover_lane),"东" if is_pad() else "北"]
    elif row.status=="active":
        tag="在场  /  "+("本机" if selected==scene.current_id else "AI")
        label="接管费用"
        desc="0 DP"
        note="战斗已暂停" if scene.paused else "调度期间由 AI 代驾" if selected==scene.current_id else "保留机体当前战损"
        tint=Metal.MINT
    else:
        tag="失能" if row.status=="disabled" else "不可出击"
        label="作战状态"
        desc="本场退出" if row.status=="disabled" else "装配不全"
        note="请选择其他机体"
        tint=RED
    print_at(Vector2(x,y+line*.83),row.name,19)
    print_at(Vector2(end,y+line*.83),tag,17,tint,2)
    seam(x,y+line*1.2,end-x)
    print_at(Vector2(x,y+line*2.22),label,16,ASH)
    print_at(Vector2(end,y+line*2.22),desc,19,tint,2)
    print_at(Vector2(x,y+line*3.43),note,15,ASH)
    if not reserve and row.status!="active" and not done:
        print_at(Vector2(c,b.y-116),"出击锁定",19,RED,1)
    seam(p.x+18,b.y-89,width-36)
    if guard.visible:
        print_at(Vector2(p.x+25,b.y-53),"撤退保险" if not confirming else "拨动确认撤退",17,RED if confirming else IV)
        print_at(Vector2(p.x+25,b.y-28),"打开护盖以解除锁定" if not confirming else "合盖取消",15,ASH)

func _draw_form():
    var r=form_rect
    var a=r.position
    var ink=Color("2a3537")
    var stamp=Color("9c4228")
    draw_rect(Rect2(a+Vector2(2,4),r.size),Color("121510be"))
    draw_rect(r,Color("e2dac1"))
    var stock=glass.STOCK
    draw_texture_rect_region(stock,r,Rect2(stock.get_size()*.1,stock.get_size()*.8))
    draw_rect(r.grow(-6),Color("494c4499"),false,1.)
    var x=a.x+16
    var end=r.end.x-16
    _txt(Vector2(x,a.y+28),"分 队 命 令 单",17,ink)
    var contract:Dictionary=campaign.get("mission",{})
    var task:String=("OP  /  12" if is_pad() else "OP  /  07") if contract.is_empty() else "任务 +%d IP"%int(contract.get("pay",0))
    _txt(Vector2(end,a.y+27),task,15,stamp,2,contract.is_empty())
    var top=a.y+38
    var h=(r.size.y-103.)/3.
    for i in 4:
        _line(Vector2(x,top+h*i),Vector2(end,top+h*i),Color("354545ad"),1.5 if i in [0,3] else .7)
        if i==3:break
        var y=top+(i+.5)*h+6
        var row=op.roster[i]
        var job=plan.role[i]
        var shade=stamp if job==Draft.PILOT else ink
        _txt(Vector2(x,y),row.name,16,shade)
        _txt(Vector2(x+r.size.x*.39,y),["亲自驾驶","AI 随行","留守预备"][job],15,shade,1)
        _txt(Vector2(end,y),"—" if job==Draft.HOLD else "%d DP"%row.cost,16,shade,2,true)
    var cost=plan.cost(op)
    _txt(Vector2(x,r.end.y-39),"预计支出   %d"%cost,16,ink)
    _txt(Vector2(end,r.end.y-39),"余   %d DP"%(op.dp.player-cost),17,stamp,2,true)
    var alert=drag_note if dragging>=0 else note if note!="" else warning
    var guide="左键布阵，右键指定机首朝向" if plan.role[selected]!=Draft.HOLD else "点绿色区域加入首批，或留作预备"
    _txt(Vector2(x,r.end.y-15),alert if alert!="" else guide,14,stamp if alert!="" else ink)
