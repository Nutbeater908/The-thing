extends Node3D
## Static rail ribbons and bridge decks are batched by landmark.
## The moving models are a visual layer only, never campaign units.
const Draft=preload("casting.gd")
const Bridges=preload("bridges.gd")
const Rolling=preload("rolling.gd")
const TOP:=.0265
const ROAD:=.014
const GRAVEL:=Color("63594b")
const CUT:=Color("897960")
const RAIL:=Color("b2b0a2")
const LAMP:=Color("eebe57")
const IRON:=Color("59554a")
var material:=StandardMaterial3D.new()
var rolling:=[]
var truck_mesh:=[]
var rail_mesh:=[]
var rail_routes:=[]
var fleets:=[]
var time:=0.
var running:=true
var active:=false

class Alignment:
    var line:=PackedVector3Array()
    var total:=0.
    var loop:=false
    var step:=0.

    func _init(points:PackedVector2Array,land,closed:bool):
        loop=closed
        var chain:=PackedFloat32Array([0.])
        var shape:=PackedVector2Array([points[0]])
        for p in points:
            var dist:float=shape[-1].distance_to(p)
            if dist<.0001:continue
            total+=dist
            shape.append(p)
            chain.append(total)
        if closed and shape[-1].distance_to(shape[0])>.0001:
            total+=shape[-1].distance_to(shape[0])
            chain.append(total)
            shape.append(shape[0])
        # Arc-length stations. Use one tiny rounding pass for right-angle road
        # junctions; the visual lane stays inside the original road footprint.
        var n:=maxi(2,ceili(total/.036))
        step=total/n
        var plan:=PackedVector2Array()
        var j:=1
        for i in n+1:
            var t:=i*step
            while j<chain.size()-1 and t>chain[j]:j+=1
            plan.append(shape[j-1].lerp(shape[j],clampf(inverse_lerp(chain[j-1],chain[j],t),0.,1.)))
        if closed:
            plan[-1]=plan[0]
            for _pass in 3:
                var copy:=plan.duplicate()
                for i in n:
                    plan[i]=(copy[posmod(i-1,n)]+copy[i]*2.+copy[i+1])*.25
                plan[-1]=plan[0]
        for p in plan:
            var y:float=land.ground(p.x,p.y)
            if absf(p.y-15.)<=1.:y=.24
            line.append(Vector3(p.x,y,p.y))

    func at(s:float)->Vector3:
        var distance:=fposmod(s,total) if loop else clampf(s,0.,total)
        var f:=distance/step
        var i:=mini(line.size()-2,floori(f))
        return line[i].lerp(line[i+1],clampf(f-i,0.,1.))

    func pose(s:float,truck:=false)->Transform3D:
        var a:=.049 if truck else .085
        var u:=at(s-a)
        var v:=at(s+a)
        var p:=at(s)
        var z:=(u-v).normalized()
        var x:=Vector3.UP.cross(z).normalized()
        var y:=z.cross(x)
        if truck:
            p+=x*.038
            p.y+=ROAD
        else:
            p.y=maxf(p.y,(u.y+v.y)*.5)+TOP
        return Transform3D(Basis(x,y,z),p)

func set_running(value:bool):
    running=value
    set_process(value and active)

func piece(label:String,mesh:Mesh,at:=Vector3.ZERO)->MeshInstance3D:
    var part:=MeshInstance3D.new()
    part.name=label
    part.mesh=mesh
    part.position=at
    add_child(part)
    return part

func build(land):
    if active:return
    material.vertex_color_use_as_albedo=true
    material.vertex_color_is_srgb=true
    material.roughness=.79
    material.metallic=.065
    for i in 3:
        piece(["WestStone","CentralBowstring","EastDouble"][i],Bridges.cast(i,material),Vector3(6.+i*9.,0.,15.))
    for i in 4:
        truck_mesh.append(Rolling.truck(material,i))
        rail_mesh.append(Rolling.wagon(material,i))
    var index:=0
    for line in land.railways:
        var track:=Alignment.new(line,land,false)
        rail_routes.append(track)
        piece("PermanentWay_%02d"%index,track_mesh(track,index==0))
        index+=1
    if rail_routes.size():
        var freight:=[0,3,3,2,1,1,2,0]
        var offset:=-2.5*.259-.297
        for i in freight.size():
            var wagon:=piece("Freight_%02d"%i,rail_mesh[freight[i]])
            rolling.append([wagon,offset])
            offset+=.297 if i==0 or i==6 else .259
        for j in range(1,rail_routes.size()):
            var branch:Alignment=rail_routes[j]
            for i in 3:
                var wagon:=piece("Siding_%d_%d"%[j,i],rail_mesh[[2,3,1][i]])
                wagon.transform=branch.pose(4.5+i*.26)
    add_fleet(land,[4,7,10,11,8,5,4],.182,[0.,8.16,19.4],0)
    add_fleet(land,[10,7,4,3,6,9,10],.143,[.78,17.74],1)
    active=true
    set_running(running)
    move_all()

func add_fleet(land,sites:Array,speed:float,starts:Array,side:int):
    var line:=PackedVector2Array()
    for i in sites.size()-1:
        var pair:=Vector2i(sites[i],sites[i+1])
        var index:int=land.sector.links.find(pair)
        if index<0:index=land.sector.links.find(Vector2i(pair.y,pair.x))
        if index<0 or index>=land.highways.size():return
        var points:PackedVector2Array=land.highways[index]
        var place:Array=land.sector.PLACES[sites[i]]
        var origin:=Vector2(place[2],place[3])
        if points[0].distance_to(origin)>points[-1].distance_to(origin):
            points=points.duplicate()
            points.reverse()
        line.append_array(points)
    var track:=Alignment.new(line,land,true)
    var cars:=[]
    for i in starts.size():
        # The entry convoy is already partly on the central bridge.
        for k in (4 if i==0 else 3):
            var mesh:Mesh=truck_mesh[(k+i+side*2)%4]
            var car:=piece("Convoy_%d_%d_%d"%[side,i,k],mesh)
            cars.append([car,4.39+starts[i]-k*.286])
    fleets.append([track,speed,cars])

func track_mesh(route:Alignment,main:bool)->ArrayMesh:
    var d:=Draft.new()
    # Sleepers and rails overlap slightly at joints. Ends stop exactly at
    # the edge of the table, so the train never runs through the frame.
    var n:=ceili(route.total/.093)
    for i in n:
        var a:=route.at(route.total*(float(i)/n))
        var b:=route.at(route.total*((i+1.)/n))
        var z:=(b-a).normalized()
        var across:=Vector3.UP.cross(z).normalized()
        var bed:=Vector3.UP*.0035
        var overlap:=z*.0012
        d.beam(a+bed-overlap,b+bed+overlap,.147,.014,GRAVEL,true)
        for s:float in [-1.,1.]:
            var off:=across*s
            var upper:=off*.071+Vector3.UP*.011
            var lower:=off*.084-Vector3.UP*.006
            if s>0.:d.quad(a+upper,b+upper,b+lower,a+lower,CUT)
            else:d.quad(a+upper,a+lower,b+lower,b+upper,CUT)
            var head:=off*.038+Vector3.UP*(TOP-.004)
            d.beam(a+head-overlap,b+head+overlap,.0078,.008,RAIL,true)
    n=ceili(route.total/.052)
    for i in n:
        var s:=(i+.5)*route.total/n
        var frame:=route.pose(s)
        var tint:Color=[Color("473e34"),Color("574735"),Color("594f3e"),Color("53463a")][i%4]
        var p:=frame.origin-Vector3.UP*(TOP-.0145)
        d.cuboid(p,frame.basis.x*.061,frame.basis.y*.0045,frame.basis.z*.010,tint)
    if main:
        for distance:float in [4.9,7.26,13.69,16.56,23.05,25.21]:
            var mat:=route.pose(distance)
            var p:=mat.origin+mat.basis.x*.13-Vector3.UP*TOP
            d.box(p.x,p.y+.016,p.z,.043,.032,.046,GRAVEL)
            d.box(p.x,p.y+.103,p.z,.014,.172,.015,IRON)
            d.box(p.x,p.y+.176,p.z,.041,.067,.020,Color("34332e"))
            d.box(p.x,p.y+.200,p.z,.052,.010,.046,CUT)
            d.box(p.x,p.y+.170,p.z,.020,.024,.022,LAMP)
    return d.finish(material)

func _process(dt:float):
    if active and running:
        time+=dt
        move_all()

func move_all():
    if rolling.size()>0:
        var track:Alignment=rail_routes[0]
        var extent:=track.total*.5-1.32
        # Symmetric double-ended locomotive set. Velocity goes continuously
        # through zero at each terminal, no popping on the edge of the model.
        var head:=track.total*.5+extent*sin(.024*time)
        for i in rolling.size():
            var row:Array=rolling[i]
            row[0].transform=track.pose(head+row[1])
    for fleet in fleets:
        var route:Alignment=fleet[0]
        for car in fleet[2]:
            car[0].transform=route.pose(fleet[1]*time+car[1],true)
