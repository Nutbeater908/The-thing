extends RefCounted
## Geometry shared by the T2 cutaway, the hit test and the replay.
## Everything is built in Frame metres. +X is forward, +Z is the right side.
const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK
var output:Dictionary={}
var tool:SurfaceTool
var label:String

func part(id:String):
    if tool!=null:finish()
    label=id
    tool=SurfaceTool.new()
    tool.begin(Mesh.PRIMITIVE_TRIANGLES)

func finish():
    tool.index()
    var mesh:=tool.commit()
    mesh.resource_name="T2_"+label
    output[label]=mesh
    tool=null

func tri(a:Vector3,b:Vector3,c:Vector3):
    var n:=(b-a).cross(c-a).normalized()
    if n.length_squared()<.9:return
    tool.set_normal(n)
    tool.add_vertex(a)
    tool.add_vertex(c)
    tool.add_vertex(b)

func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3):
    tri(a,b,c)
    tri(a,c,d)

# A real plate with an outer lip. Convex contour, counterclockwise in u/v.
func plate(center:Vector3,u:Vector3,v:Vector3,outline:Array,depth:float,bevel:=.004):
    var normal:=u.cross(v)
    var d:=depth*.5
    var b:=minf(d*.48,bevel)
    var path:Array[Vector3]=[]
    var mid:=Vector3.ZERO
    for p in outline:
        var q:=center+u*float(p[0])+v*float(p[1])
        path.append(q)
        mid+=q
    mid/=path.size()
    var shift:=normal*d
    var edge:=normal*(d-b)
    for i in path.size():
        var j:=(i+1)%path.size()
        var a:=path[i]
        var c:=path[j]
        var a1:=a+(mid-a).normalized()*b
        var c1:=c+(mid-c).normalized()*b
        tri(mid+shift,a1+shift,c1+shift)
        tri(mid-shift,c1-shift,a1-shift)
        quad(a-edge,c-edge,c+edge,a+edge)
        if b>0.:
            quad(a+edge,c+edge,c1+shift,a1+shift)
            quad(a1-shift,c1-shift,c-edge,a-edge)

func pad(pos:Vector3,u:Vector3,v:Vector3,w:float,h:float,d:float,r:=.012):
    var a:=w*.5
    var b:=h*.5
    var c:=minf(minf(a,b)*.7,r)
    if c<=0.:
        plate(pos,u,v,[[-a,-b],[a,-b],[a,b],[-a,b]],d,0.)
    else:
        plate(pos,u,v,[[-a+c,-b],[a-c,-b],[a,-b+c],[a,b-c],[a-c,b],[-a+c,b],[-a,b-c],[-a,-b+c]],d,c*.42)

func box(x:float,y:float,z:float,w:float,h:float,d:float,r:=.012):
    pad(Vector3(x,y,z),X,Y,w,h,d,r)

# Turned housings, terminals and bosses. Open profiles can form hollow rings.
func turn(p:Vector3,axis:Vector3,profile:Array,steps:=12):
    var up:=axis.cross(Z if absf(axis.z)<.9 else X).normalized()
    var side:=axis.cross(up)
    for i in steps:
        var a:=TAU*i/steps
        var c:=TAU*(i+1)/steps
        var n:=up*cos(a)+side*sin(a)
        var m:=up*cos(c)+side*sin(c)
        for j in range(1,profile.size()):
            var q:=p+axis*float(profile[j-1][0])
            var r:=p+axis*float(profile[j][0])
            var h:=float(profile[j-1][1])
            var t:=float(profile[j][1])
            if h>0.:tri(q+n*h,q+m*h,r+m*t)
            if t>0.:tri(q+n*h,r+m*t,r+n*t)

func drum(p:Vector3,axis:Vector3,length:float,r:float,n:=12,b:=.003):
    var k:=minf(b,minf(length*.2,r*.25))
    var d:=length*.5
    if k>0.:
        turn(p,axis,[[-d,0],[-d,r-k],[k-d,r],[d-k,r],[d,r-k],[d,0]],n)
    else:turn(p,axis,[[-d,0],[-d,r],[d,r],[d,0]],n)

func ring(p:Vector3,axis:Vector3,d:float,r:float,width:float,n:=18):
    turn(p,axis,[[-d*.5,r-width],[-d*.5,r],[d*.5,r],[d*.5,r-width],[-d*.5,r-width]],n)

func bar(a:Vector3,b:Vector3,r:float,n:=8):
    drum((a+b)*.5,(b-a).normalized(),a.distance_to(b),r,n,0.)

func pipe(path:Array,r:float,n:=8):
    # Shared, mitred elbow rings keep a continuous silhouette without spheres.
    var previous:Array[Vector3]=[]
    var u:=Vector3.ZERO
    for i in path.size():
        var p:Vector3=path[i]
        var prev:Vector3=p-path[maxi(0,i-1)]
        var next:Vector3=path[mini(i+1,path.size()-1)]-p
        var axis:=(prev.normalized()+next.normalized()).normalized()
        if i==0:u=axis.cross(Z if absf(axis.z)<.86 else Y).normalized()
        var v:=axis.cross(u).normalized()
        if v.length_squared()<.5:v=axis.cross(X if absf(axis.x)<.86 else Z).normalized()
        u=v.cross(axis).normalized()
        var current:Array[Vector3]=[]
        for j in n:
            var a:=TAU*j/n
            current.append(p+(u*cos(a)+v*sin(a))*r)
        for j in n:
            var k:=(j+1)%n
            if i>0:quad(previous[j],previous[k],current[k],current[j])
            else:tri(p,current[k],current[j])
            if i==path.size()-1:tri(p,current[j],current[k])
        previous=current

func stud(p:Vector3,axis:Vector3,r:=.011):
    drum(p+axis*r*.18,axis,r*.66,r,6,0.)

func bolts(p:Vector3,axis:Vector3,r:float,count:=6,size:=.011):
    var u:=axis.cross(Z if absf(axis.z)<.9 else X).normalized()
    for k in count:stud(p+r*u.rotated(axis,TAU*k/count),axis,size)
