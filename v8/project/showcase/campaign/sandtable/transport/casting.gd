extends RefCounted
## Flat-faceted miniature castings. Build a single indexed mesh per landmark
## or rolling stock type. Distances are in the local units of the relief map.
var xyz:=PackedVector3Array()
var tint:=PackedColorArray()
var norm:=PackedVector3Array()
var faces:=PackedInt32Array()

func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,col:Color):
    var n:=xyz.size()
    var normal:=(b-a).cross(c-a).normalized()
    xyz.append(a)
    xyz.append(b)
    xyz.append(c)
    xyz.append(d)
    for i in 4:
        norm.append(normal)
        tint.append(col)
    faces.append(n)
    faces.append(n+2)
    faces.append(n+1)
    faces.append(n)
    faces.append(n+3)
    faces.append(n+2)

func cap(a:Vector3,b:Vector3,c:Vector3,col:Color):
    var n:=xyz.size()
    var normal:=(b-a).cross(c-a).normalized()
    xyz.append(a)
    xyz.append(b)
    xyz.append(c)
    for i in 3:
        norm.append(normal)
        tint.append(col)
    faces.append(n)
    faces.append(n+2)
    faces.append(n+1)

func plane(at:Vector3,u:Vector3,v:Vector3,c:Color):
    quad(at-u-v,at+u-v,at+u+v,at-u+v,c)

func cuboid(p:Vector3,u:Vector3,v:Vector3,w:Vector3,c:Color,open:=false):
    plane(p+v,w,u,c)
    plane(p+u,v,w,c.darkened(.085))
    plane(p-u,w,v,c.darkened(.055))
    if not open:
        plane(p-v,u,w,c.darkened(.24))
        plane(p+w,u,v,c.darkened(.08))
        plane(p-w,v,u,c.darkened(.08))

func box(x:float,y:float,z:float,w:float,h:float,l:float,c:Color):
    cuboid(Vector3(x,y,z),Vector3(w*.5,0.,0.),Vector3(0.,h*.5,0.),Vector3(0.,0.,l*.5),c)

func beam(a:Vector3,b:Vector3,w:float,h:float,c:Color,open:=false):
    var z:=(b-a).normalized()
    var x:=(Vector3.UP.cross(z)).normalized() if absf(z.y)<.996 else Vector3.RIGHT
    var y:=z.cross(x)
    cuboid((a+b)*.5,x*w*.5,y*h*.5,(b-a)*.5,c,open)

func tube(a:Vector3,b:Vector3,r:float,c:Color,sides:=10):
    var z:=(b-a).normalized()
    var x:=(Vector3.UP.cross(z)).normalized() if absf(z.y)<.996 else Vector3.RIGHT
    var y:=z.cross(x)
    var prev:=x*r
    for k in range(1,sides+1):
        var angle:=TAU*k/sides
        var off:=(cos(angle)*x+sin(angle)*y)*r
        quad(a+prev,a+off,b+off,b+prev,c)
        cap(b+prev,b+off,b,c.darkened(.025))
        cap(a+off,a+prev,a,c.darkened(.025))
        prev=off

func finish(mat:Material)->ArrayMesh:
    var array:=[]
    array.resize(Mesh.ARRAY_MAX)
    array[Mesh.ARRAY_VERTEX]=xyz
    array[Mesh.ARRAY_INDEX]=faces
    array[Mesh.ARRAY_NORMAL]=norm
    array[Mesh.ARRAY_COLOR]=tint
    var result:=ArrayMesh.new()
    result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,array)
    result.surface_set_material(0,mat)
    return result
