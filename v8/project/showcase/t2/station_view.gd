extends "../inspection/viewer.gd"
## Adapter for the full-size drivable rig on the turntable. Viewer and
## damage analysis continue to use the same combat parts and triangle sets.
var passive:Array=[]
var camera_before:Dictionary={}
var close_view:=true

func populate():
    if not fleet.is_empty():return
    var unit=Model.new()
    var rig=site.rig
    var parts=[]
    var mounted:Dictionary={}
    for gun in site.mounts.values():
        for pair in gun.ballistic_parts():mounted[pair[0]]=String(pair[1])
    for ob in rig.find_children("*","MeshInstance3D",true,false):
        if not ob.visible or not ob.mesh:continue
        var accessory:=false
        for gun in site.mounts.values():
            if gun.is_ancestor_of(ob):
                accessory=true
                break
        if accessory and not mounted.has(ob):
            # The yaw bearing is itself a mesh and the parent of the gun.
            # Hiding it hides the ballistic meshes as well. Ghost the support
            # but never admit it into the set of surfaces that stop a shot.
            var ghost=ShaderMaterial.new()
            ghost.shader=Model.SKIN
            ghost.render_priority=4
            passive.append([ob,ob.material_override])
            ob.material_override=ghost
            continue
        if not cache.has(ob.mesh):cache[ob.mesh]=preload("../combat/rig_triangles.gd").acquire(ob.mesh)
        var name_in_rig=mounted.get(ob,Model.Trace.physical_part(ob))
        parts.append([ob,ob.get_aabb(),cache[ob.mesh],name_in_rig])
    unit.battle(rig,parts,null,cache,"试装台",1)
    fleet.append(unit)
    unit.apply(mode)

func drop_fleet():
    super.drop_fleet()
    for row in passive:
        if is_instance_valid(row[0]):row[0].material_override=row[1]
    passive.clear()
    cache.clear()

func select_mode(next):
    if next==mode:return
    if next==0:
        if analysis.visible:analysis.stop()
        drop_fleet()
        mode=0
        site.refit_station(false)
        if not camera_before.is_empty():
            site.yaw=camera_before.yaw
            site.elevation=camera_before.elevation
            site.radius=camera_before.radius
            site.focus=camera_before.focus
            site.default_view=camera_before.default_view
            site.place()
        camera_before={}
    else:
        if not mode:
            camera_before={"yaw":site.yaw,"elevation":site.elevation,"radius":site.radius,"focus":site.focus,"default_view":site.default_view}
            site.refit_station(true)
            close_view=true
            site.study_frame(false)
        mode=next
        clear_pick()
        populate()
        for m in fleet:m.apply(mode)
        if analysis.visible:analysis.sync()
    layout_bar()
    queue_redraw()

func open_battle():
    site.launch_arena()

func change_site():
    site.launch()

func focus():
    close_view=not close_view
    if close_view:site.study_frame(analysis.visible)
    else:site.home()

func handle(e):
    if e is InputEventKey and e.pressed and not e.echo:
        if e.keycode==KEY_P:
            toggle_analysis()
            return true
        if e.keycode==KEY_F5:change_site();return true
        if e.keycode==KEY_F8:open_battle();return true
        if e.keycode==KEY_F6:site.launch(true);return true
    if analysis.visible and analysis.handle(e):return true
    if e is InputEventKey and e.pressed and not e.echo:
        if e.keycode in [KEY_Z,KEY_X]:
            var which=1 if e.keycode==KEY_Z else 2
            select_mode(0 if mode==which else which)
            return true
        if e.keycode in [KEY_ESCAPE,KEY_TAB]:
            select_mode(0)
            return true
        if e.keycode==KEY_F:focus();return true
        if e.keycode==KEY_HOME:
            close_view=true
            site.study_frame(analysis.visible)
            return true
    if e is InputEventMouse:
        cursor=e.position
        if cursor.distance_to(lock_point)>9.:depth=0
        if over_bar(cursor):return true
        if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
            if e.pressed:scan(cursor,true)
            return true
    return false
