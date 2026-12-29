extends RefCounted
## Non-destructive T2 skin revision. Ranges are half-open, in the unmodified
## Cab surface of geometry/body.bin. Only complete, disconnected islands are cut.
const AERIAL_SHIFT:=Vector3(-.57,.072,-.252)
const SILENCER_Z:=1.001
const PIPE_RATIO:=.8
# Each row is [first vertex, end vertex, first triangle, end triangle].
# Keep the real lid and its hinge, strip its two obsolete scopes and the
# extra grab loop along with the old three slits, hood and low chin window.
const CUTS:=[[2821,3427,3924,4324],[4418,4530,5266,5334]]
const EXHAUSTS:=[Vector2i(5216,5864),Vector2i(6734,7382)]
static var cached:Array=[]

static func rebuild(arrays:Array)->Array:
    if not cached.is_empty():return cached
    var pos:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
    var normal:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
    var faces:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
    if pos.size()!=12114 or faces.size()!=12860*3:
        push_error("T2 source hull changed, re-export cabin island ranges before applying the optics revision.")
        return arrays
    # Draw the silencers into the side recess, including U-clamps, feeder
    # and both elbows. A round tube stays round, and its end caps stay put.
    for bounds in EXHAUSTS:
        for i in range(bounds.x,bounds.y):
            var p:=pos[i]
            p.z=signf(p.z)*(SILENCER_Z+(absf(p.z)-1.078)*PIPE_RATIO)
            p.y=.555+(p.y-.555)*PIPE_RATIO
            pos[i]=p
            normal[i]=(normal[i]*Vector3(PIPE_RATIO,1.,1.)).normalized()
    for i in range(8206,8584):pos[i]+=AERIAL_SHIFT
    arrays[Mesh.ARRAY_VERTEX]=pos
    arrays[Mesh.ARRAY_NORMAL]=normal
    # Remove unused vertices too. Hull inspection and clearance tools inspect
    # vertex arrays directly, not just the rendered triangles.
    for j in range(CUTS.size()-1,-1,-1):
        var cut:Array=CUTS[j]
        for channel in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_COLOR]:
            var kept=arrays[channel].slice(0,cut[0])
            kept.append_array(arrays[channel].slice(cut[1]))
            arrays[channel]=kept
        faces=faces.slice(0,cut[2]*3)+faces.slice(cut[3]*3)
        for i in range(cut[2]*3,faces.size()):
            if faces[i]>=cut[1]:faces[i]-=cut[1]-cut[0]
    arrays[Mesh.ARRAY_INDEX]=faces
    cached=arrays
    return cached
