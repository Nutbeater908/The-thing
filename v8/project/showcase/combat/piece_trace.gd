extends RefCounted
# Shared narrow phase for walking rigs and their moving wrecks.
const STORED=["GUN_M0","GUN_M1","GUN_L_M0","GUN_L_M1"]

static func weapon_part(piece:String)->bool:
    return piece in ["GUN","BELT","GUN_L","BELT_L"] or piece in STORED

# A cast bridge and a moving thigh can each include part of a hip.
# The rigid transform belongs to the parent; the damage zone belongs to the mesh.
static func physical_part(ob:MeshInstance3D)->String:
    return String(ob.get_meta("hit_piece",ob.get_parent().name))

static func piece(row:Array)->String:
    return String(row[3]) if row.size()>3 else physical_part(row[0])

static func cast(bounds:AABB,surfaces:Array,a:Vector3,b:Vector3)->Dictionary:
    if not bounds.has_point(a) and bounds.intersects_segment(a,b)==null:return {}
    var best:Dictionary={}
    for s in surfaces:
        var ob:MeshInstance3D=s[0]
        if not ob.visible and s.size()>3 and s[3] in STORED:continue
        var xf:=ob.global_transform
        var inv:=xf.affine_inverse()
        var local:=inv*a
        var end:=inv*b
        var box:AABB=s[1]
        if not box.has_point(local) and box.intersects_segment(local,end)==null:continue
        var mesh:TriangleMesh=s[2]
        var h:=mesh.intersect_segment(local,end)
        if h.is_empty():continue
        b=xf*h.position
        best={"point":b,"normal":(xf.basis*h.normal).normalized(),"piece":piece(s)}
    return best
