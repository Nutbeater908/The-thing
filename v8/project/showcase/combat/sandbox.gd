extends RefCounted
# The live array is shared with ray queries. Slot numbers can change during
# cleanup, so visible IDs and retained reports use a separate serial number.
const MODES=["静止","移动","交战"]
const Trial=preload("../t2/trial.gd")
var target_model:=Trial.M1
var field
var world
var focus:=-1
var serial:=0
var distance:=30
var facing:=1
var behavior:=0
var message:=""
var until:=0

func _init(owner):
    field=owner
    world=field.world

func notice(text:String):
    message=text
    until=Time.get_ticks_msec()+2500

func title(t:Dictionary)->String:
    var prefix:="T2 " if t.node.has_method("t2_chassis") else ""
    return prefix+("残骸" if t.wreck else ("敌机" if t.behavior==2 else "靶机"))+" %02d"%t.number

func current()->Dictionary:
    if focus>=0 and focus<field.walkers.size():return field.walkers[focus]
    return {}

func inspection_index()->int:
    if world.rig.armor.inactive():return 0
    return focus+1 if not current().is_empty() else 0

func equip(i:int,initial:bool,outfit:Dictionary={}):
    var t:Dictionary=field.walkers[i]
    var op=field.Guard.new()
    field.guards.append(op)
    field.add_child(op)
    serial+=1
    t.number=serial
    t.initial=initial
    t.start_path=t.node.path_points.duplicate()
    t.behavior=0
    t.disabled=false
    t.fatal={}
    t.aspect=field.aspect
    op.setup(field,t.node,i,Trial.resolve(outfit) if not outfit.is_empty() else null)
    t.node.armor=field.Armor.new(op.build)
    field.add_weapon(op.mount,t.node.surfaces)

func before_change():
    if world.inspect_ui:world.inspect_ui.drop_fleet()

func finish_change():
    var ui=world.inspect_ui
    if not ui:return
    ui.actor=inspection_index()
    if ui.mode:ui.populate()
    ui.queue_redraw()

func erase_at(i:int):
    var t:Dictionary=field.walkers[i]
    if t.wreck:field.clear_wreck(t)
    field.guards[i].queue_free()
    t.node.hide()
    t.node.queue_free()
    field.walkers.remove_at(i)
    field.guards.remove_at(i)
    if focus==i:focus=-1
    elif focus>i:focus-=1

func clear(only_wrecks:bool):
    before_change()
    for i in range(field.walkers.size()-1,-1,-1):
        if not only_wrecks or field.walkers[i].wreck:erase_at(i)
    for i in field.guards.size():field.guards[i].idx=i
    field.sent={}
    field.incoming.clear()
    field.last_id=-1
    field.feedback=0.
    world.cannon.impact={}
    world.cannon.aim={}
    if focus<0 and field.walkers.size():focus=0
    finish_change()
    field.contact_shadows()
    notice("已清理残骸" if only_wrecks else "已清空靶机和残骸")

func prepare_reset():
    before_change()
    for i in range(field.walkers.size()-1,-1,-1):
        if not field.walkers[i].initial:erase_at(i)
    var n:=2 if field.duo else 1
    if field.walkers.size()!=n:
        for i in range(field.walkers.size()-1,-1,-1):erase_at(i)
        for i in n:
            make_default(i)
    for i in n:
        field.walkers[i].node.path_points=field.walkers[i].start_path.duplicate()
        field.walkers[i].number=i+1
        field.walkers[i].aspect=field.aspect
        field.guards[i].idx=i
    serial=n
    focus=0 if field.lab else -1
    message=""

func make_default(i:int):
    var patrol=[Vector3(66,0,100),Vector3(66,0,106)] if i==0 else [Vector3(94,0,106),Vector3(91,0,99)]
    field.patrol(patrol,field.rules.patrol_speed,false,0.)
    equip(field.walkers.size()-1,true)

func repair():
    world.rig.armor.reset()
    world.cannon.pods.reload_all(world.cannon)
    field.guidance.sync_stores(world.cannon)
    field.damage_arcs.clear()
    if world.rig.feedback:world.rig.feedback.stage.impacts.reset()
    world.cannon.release_triggers()
    notice("自机已修复，场上目标保持原状")

func collapse(t:Dictionary):
    var bot=t.node
    var op=bot.operator
    var hit:Dictionary=t.fatal
    var force:Vector3=hit.get("dir",Vector3.ZERO)
    if hit.is_empty():
        # Electrical failure may occur seconds after the last shot.
        hit={"point":bot.frame.global_position,"piece":"Frame"}
    t.disabled=true
    t.seen=false
    t.time=0.
    t.wreck=field.Wreck.new()
    field.add_child(t.wreck)
    t.wreck.setup(bot,field.hull_shapes,hit,force)
    op.fall(t.wreck)
    op.axes=Vector2.ZERO
    bot.hide()
    field.kills+=1
    focus=op.idx

func heading(aspect:int)->float:
    return wrapf(world.gaze-PI*.5*(1.+aspect),-PI,PI)

func rotate_target():
    var t:=current()
    if t.is_empty() or t.wreck or t.behavior==2:
        notice("请先瞄准静止靶或移动靶")
        return
    field.aspect=(int(t.aspect)+1)%4
    t.aspect=field.aspect
    var op=t.node.operator
    op.standby=heading(t.aspect)
    op.face=op.standby
    t.node.reset(t.node.position,op.face)
    t.node.sample_dt=0.
    t.node.refresh_bounds()

func toggle_live():
    if field.duo:return
    # Change the exercise without removing other targets, shots or wrecks.
    var t:=current()
    if t.is_empty() or t.wreck:
        for candidate in field.walkers:
            if not candidate.wreck:
                t=candidate
                break
    field.lab=(t.behavior==2) if not t.is_empty() and not t.wreck else not field.lab
    field.zoom=field.lab
    field.proof=false
    world.cannon.switch_view(1 if field.lab else 0)
    if t.is_empty() or t.wreck:
        spawn(0 if field.lab else 2)
        return
    var op=t.node.operator
    focus=op.idx
    t.behavior=0 if field.lab else 2
    op.custom_route=true
    op.axes=Vector2.ZERO
    op.face=t.node.heading
    op.standby=op.face if field.lab else atan2(world.rig.position.z-t.node.position.z,world.rig.position.x-t.node.position.x)
    op.alerted=true
    op.interrupt()
    op.seeing=false
    op.remembered=-10.
    op.noise_until=-1.
    op.confirmed=false
    op.trail.clear()
    if not field.lab:
        t.node.path_points=route(t.node.position,op.standby)
        t.node.waypoint=1
    op.phase="静止靶" if field.lab else "警戒"
    notice(title(t)+("   停火" if field.lab else "   已进入交战"))

func valid_floor(p:Vector3)->bool:
    if p.x<2.5 or p.z<2.5 or p.x>157.5 or p.z>173.5:return false
    for wall in world.solids:
        if p.x>wall.position.x-.4 and p.x<wall.end.x+.4 and p.z>wall.position.z-.4 and p.z<wall.end.z+.4:return false
    var volume:=AABB(p+Vector3(-1.7,.48,-1.7),Vector3(3.4,4.5,3.4))
    for b in world.camera_bounds:
        if b.intersects(volume) and b.end.y>p.y+.55:return false
    for b in world.ceilings:
        if b.intersects(volume):return false
    for x in [-1.45,1.45]:
        for z in [-1.45,1.45]:
            if absf(world.level(p+Vector3(x,0,z))-p.y)>.26:return false
    return true

func route(p:Vector3,face:float)->PackedVector3Array:
    var path:=PackedVector3Array([p])
    for rotation in [PI*.5,0.]:
        var axis:=Vector3(cos(face+rotation),0,sin(face+rotation))
        for direction in [1.,-1.]:
            var q:=p
            for j in range(1,9):
                var at:Vector3=p+axis*float(j)*direction
                at.y=world.level(at)
                if not valid_floor(at):break
                q=at
            if q.distance_to(p)>2.:path.append(q)
        if path.size()>1:break
    if path.size()==1:path.append(p)
    return path

func placement()->Vector3:
    var origin:Vector3=world.cam.global_position
    var dir:=Vector3(cos(world.gaze),0,sin(world.gaze))
    var side:=Vector3(-dir.z,0,dir.x)
    # Prefer the selected line. An occupied line fans out in short lanes.
    for lane in [0.,1.,-1.,2.,-2.,3.,-3.]:
        var offset:float=lane*5.
        if absf(offset)>distance*.56:continue
        var p:=origin+dir*sqrt(float(distance*distance)-offset*offset)+side*offset
        p.y=world.level(p)
        if not valid_floor(p) or p.distance_to(world.rig.position)<5.:continue
        var clear:=true
        for t in field.walkers:
            if t.wreck:
                if t.wreck.bounds.grow(2.1).has_point(p+Vector3.UP):clear=false
            elif p.distance_to(t.node.position)<4.8:clear=false
        if not clear:continue
        var delta:=p+Vector3.UP*3.3-origin
        if field.ray(origin,delta.normalized(),delta.length()).hit:continue
        return p
    return Vector3.INF

func spawn(kind:=-1)->bool:
    if kind<0:kind=behavior
    var p:=placement()
    if not p.is_finite():
        notice("前方无安全落点，请换方向或距离")
        return false
    var face:=heading(facing)
    var path:=route(p,face)
    if kind==1 and path[0]==path[1]:
        notice("此处没有足够的巡移空间")
        return false
    before_change()
    var i:int=field.walkers.size()
    # Standard single-cannon target enables like-for-like armor trials.
    var outfit={"model":Trial.T2,"L":"","R":Trial.Catalog.guard_default.part_id} if target_model==Trial.T2 else {}
    field.patrol(Array(path),field.rules.patrol_speed,false,0.,outfit)
    equip(i,false,outfit)
    var t:Dictionary=field.walkers[i]
    var op=field.guards[i]
    op.restart()
    op.clock=world.cannon.clock
    op.custom_route=true
    op.standby=face
    op.face=face
    op.alerted=kind==2
    op.phase=MODES[kind]
    t.behavior=kind
    t.aspect=facing
    t.node.reset(p,face)
    t.node.refresh_bounds()
    t.center=t.node.frame.global_position
    focus=i
    finish_change()
    notice("%s   %s   %d m"%[title(t),MODES[kind],distance])
    return true
