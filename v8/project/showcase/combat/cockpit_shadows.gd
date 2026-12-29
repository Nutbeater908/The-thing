extends RefCounted
# The driver's body sits on layer 3, which the cockpit camera excludes.
# Reuse the original vertex buffers and joint transforms in the shadow pass.
# Layer 2 is in the main camera mask and excluded from the yard reflection.
var parts:Array[GeometryInstance3D]=[]
var previous_mask:=-1
var previous_layers:Array=[]

func setup(rig:Node3D):
    for source in rig.find_children("*","GeometryInstance3D",true,false):
        if not source.visible or source.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:continue
        var shadow:GeometryInstance3D
        if source is MeshInstance3D:
            shadow=MeshInstance3D.new()
            shadow.mesh=source.mesh
        elif source is MultiMeshInstance3D:
            shadow=MultiMeshInstance3D.new()
            shadow.multimesh=source.multimesh
        else:continue
        shadow.layers=2
        shadow.name="CabShadow"
        shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
        shadow.hide()
        source.add_child(shadow)
        parts.append(shadow)

func sync(cam:Camera3D,barrel):
    # Either barrel can independently enter/leave the first-person rendering layer.
    var barrels:Array=barrel if barrel is Array else [barrel]
    var changed:=previous_mask!=cam.cull_mask or previous_layers.size()!=barrels.size()
    if changed:previous_layers.resize(barrels.size())
    for i in barrels.size():
        var layer:int=barrels[i].layers if barrels[i] else 0
        if previous_layers[i]!=layer:
            changed=true
            previous_layers[i]=layer
    if not changed:return
    previous_mask=cam.cull_mask
    for part in parts:
        part.visible=(part.get_parent().layers & cam.cull_mask)==0
