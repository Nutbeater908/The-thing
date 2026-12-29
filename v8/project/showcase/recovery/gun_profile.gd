extends RefCounted
## Orthographic B8-B reference plate. Only the resulting luminance/alpha map persists.
const WIDTH:=840
const HEIGHT:=226
const MODEL:="res://showcase/combat/B8-B.glb"
static var _cached:Texture2D

static func build()->Texture2D:
    if _cached!=null:return _cached
    var source:=load(MODEL) as PackedScene
    var root:=source.instantiate() as Node3D
    var pieces:Array=[]
    # +X is the bore axis. Roll the view about it to expose the top of the carriage.
    _collect(root,Transform3D(Basis(Vector3.RIGHT,deg_to_rad(14.)),Vector3.ZERO),pieces)
    root.free()
    var bounds:AABB=pieces[0][2]
    for part in pieces:bounds=bounds.merge(part[2])
    var scale_px:=minf((WIDTH-16.)/bounds.size.x,(HEIGHT-12.)/bounds.size.y)
    var axes:=Basis.from_scale(Vector3(scale_px,-scale_px,scale_px))
    var center:=Vector3((WIDTH-1)*.5,(HEIGHT-1)*.5,0.)
    var fit:=Transform3D(axes,center-axes*bounds.get_center())
    var depth:=PackedFloat32Array()
    depth.resize(WIDTH*HEIGHT)
    depth.fill(-INF)
    var ink:=PackedByteArray()
    ink.resize(WIDTH*HEIGHT)
    for part in pieces:
        var mesh:Mesh=part[0]
        var projection:Transform3D=fit*part[1]
        for surface in mesh.get_surface_count():
            var arrays:=mesh.surface_get_arrays(surface)
            var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
            var points:PackedVector3Array=projection*vertices
            var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
            var material:=mesh.surface_get_material(surface)
            var tint:=0
            if material!=null:
                match material.resource_name:
                    "Black rubber":tint=-34
                    "Enamel":tint=-15
                    "Worn steel":tint=19
            for i in range(0,indices.size(),3):
                _face(points[indices[i]],points[indices[i+1]],points[indices[i+2]],tint,depth,ink)

    # Brighten only the near side of a depth break, never the triangle boundaries.
    var pixels:=PackedByteArray()
    pixels.resize(WIDTH*HEIGHT*2)
    for p in ink.size():
        if ink[p]==0:continue
        var z:=depth[p]
        var rim:=z-minf(minf(depth[p-1],depth[p+1]),minf(depth[p-WIDTH],depth[p+WIDTH]))
        var outer:=is_inf(rim) or is_inf(depth[p-2]) or is_inf(depth[p+2]) or is_inf(depth[p-2*WIDTH]) or is_inf(depth[p+2*WIDTH])
        pixels[2*p]=255 if outer else (222 if rim>3.2 else ink[p])
        pixels[2*p+1]=255
    var image:=Image.create_from_data(WIDTH,HEIGHT,false,Image.FORMAT_LA8,pixels)
    _cached=ImageTexture.create_from_image(image)
    return _cached

static func _collect(node:Node3D,parent:Transform3D,pieces:Array)->void:
    var view:=parent*node.transform
    # The GLB hides empty cartridge and feed placeholders at scale 0.0001.
    if not node.visible or absf(view.basis.determinant())<1e-9:return
    if node is MeshInstance3D and node.mesh!=null:
        pieces.append([node.mesh,view,view*node.mesh.get_aabb()])
    for child in node.get_children():
        if child is Node3D:_collect(child,view,pieces)

static func _face(a:Vector3,b:Vector3,c:Vector3,tint:int,depth:PackedFloat32Array,ink:PackedByteArray)->void:
    # Scan horizontal spans instead of visiting the empty bounding boxes of long bevels.
    var tmp:Vector3
    if b.y<a.y:
        tmp=a
        a=b
        b=tmp
    if c.y<b.y:
        tmp=b
        b=c
        c=tmp
    if b.y<a.y:
        tmp=a
        a=b
        b=tmp
    var top:=ceili(a.y)
    var bottom:=ceili(c.y)
    if top>=bottom:return
    var n:=(b-a).cross(c-a)
    if absf(n.z)<.00001:return
    var dx:=-n.x/n.z
    var dy:=-n.y/n.z
    var light:=n.normalized().dot(Vector3(-.32,-.79,.52))*signf(n.z)
    var value:=clampi(roundi(96.+light*75.)+tint,48,197)
    var long_slope:=(c.x-a.x)/(c.y-a.y)
    var upper:=(b.x-a.x)/(b.y-a.y) if b.y>a.y else 0.
    var lower:=(c.x-b.x)/(c.y-b.y) if c.y>b.y else 0.
    for y in range(top,bottom):
        var x0:=a.x+(y-a.y)*long_slope
        var x1:=a.x+(y-a.y)*upper if y<b.y else b.x+(y-b.y)*lower
        var left:=ceili(minf(x0,x1))
        var right:=ceili(maxf(x0,x1))
        var z:=a.z+dx*(left-a.x)+dy*(y-a.y)
        var offset:=y*WIDTH
        for p in range(offset+left,offset+right):
            if z>depth[p]:
                depth[p]=z
                ink[p]=value
            z+=dx
