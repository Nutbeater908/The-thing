extends RefCounted
## All strategic coordinates are in kilometres. +Y points south.
const SIZE:=30.
const N:=60
const PLACES=[
    ["南方司令部","hq",15,27,0],["西岭仓库","depot",6,24,0],["南站","rail",24,24,0],
    ["西口要塞","fort",6,19,0],["轧钢厂","factory",15,19,0],["东港","town",24,19,0],
    ["西峡桥","bridge",6,15,0],["中央桥","bridge",15,15,1],["东铁桥","bridge",24,15,0],
    ["矿工镇","town",6,11,1],["北厂","factory",15,11,1],["东岸堡","fort",24,11,1],
    ["北岭仓库","depot",6,6,1],["北站","rail",24,6,1],["北方司令部","hq",15,3,1]]
var links:Array[Vector2i]=[]
var roads:Array[PackedVector2Array]=[]
var rails:Array[PackedVector2Array]=[]
var river:=PackedVector2Array([
    Vector2(0,15.6),Vector2(2,15.8),Vector2(4.4,14.45),Vector2(6,15),Vector2(7.5,15.75),
    Vector2(9.6,15.55),Vector2(11.5,14.25),Vector2(13.3,14.12),Vector2(15,15),
    Vector2(16.8,15.85),Vector2(19.2,15.4),Vector2(21,14.4),Vector2(22.4,14.5),
    Vector2(24,15),Vector2(25.4,15.8),Vector2(27,15.77),Vector2(30,14.2)])
var grid:=AStarGrid2D.new()
var speed:=PackedFloat32Array()
var noise:=FastNoiseLite.new()

func _init():
    noise.seed=1949
    noise.frequency=.41
    noise.fractal_octaves=4
    var sites:=make_sites()
    for pair in [[0,1],[0,2],[0,4],[1,3],[2,5],[3,4],[4,5],[3,6],[6,9],[4,7],[7,10],[5,8],[8,11],[9,10],[10,11],[9,12],[11,13],[10,14],[12,14],[13,14]]:
        links.append(Vector2i(pair[0],pair[1]))
        var a:Vector2=sites[pair[0]].pos
        var b:Vector2=sites[pair[1]].pos
        var mid:=(a+b)*.5
        if absf(a.x-b.x)>1:mid.y+=.6*signf(mid.y-15.)
        elif absf(a.y-b.y)>5:mid.x+=.85
        roads.append(PackedVector2Array([a,mid,b]))
    rails.append(PackedVector2Array([Vector2(25,30),Vector2(25,26),Vector2(24,24),Vector2(24.3,21),Vector2(24.3,16),Vector2(24.1,15),Vector2(24.3,14),Vector2(24.3,9),Vector2(24,6),Vector2(25,4),Vector2(25,0)]))
    for yy in [11.,19.]:
        rails.append(PackedVector2Array([Vector2(15,yy),Vector2(17,yy-.4),Vector2(22,yy-.4),Vector2(24.3,yy)]))
    grid.region=Rect2i(0,0,N,N)
    grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
    grid.default_compute_heuristic=AStarGrid2D.HEURISTIC_OCTILE
    grid.default_estimate_heuristic=AStarGrid2D.HEURISTIC_OCTILE
    grid.update()
    speed.resize(N*N)
    for y in N:
        for x in N:
            var key:=Vector2i(x,y)
            var p:=center(key)
            var road:=_road(p)
            var h:=height(p)
            var factor:=1.45 if road else clampf(1.07-h*.8,.45,1.)
            if (absf(p.y-river_y(p.x))<.55 and not _bridge(p)) or (h>.82 and not road):
                grid.set_point_solid(key,true)
                factor=0.
            else:grid.set_point_weight_scale(key,1.45/factor)
            speed[y*N+x]=factor

func make_sites()->Array[Dictionary]:
    var rows:Array[Dictionary]=[]
    for a in PLACES:
        rows.append({"id":rows.size(),"name":a[0],"kind":a[1],"pos":Vector2(a[2],a[3]),"owner":a[4],"progress":0.})
    return rows

func river_y(x:float)->float:
    for i in range(1,river.size()):
        var b:=river[i]
        if x<=b.x:
            var a:=river[i-1]
            return lerpf(a.y,b.y,inverse_lerp(a.x,b.x,x))
    return river[-1].y

func _bridge(p:Vector2)->bool:
    return absf(p.x-6.)<.5 or absf(p.x-15.)<.5 or absf(p.x-24.)<.5

func _road(p:Vector2)->bool:
    for line in roads:
        for i in range(1,line.size()):
            if Geometry2D.get_closest_point_to_segment(p,line[i-1],line[i]).distance_squared_to(p)<.19:return true
    return false

func height(p:Vector2)->float:
    var edge:=maxf(0.,(absf(p.x-15.)-10.)*.18)
    var n:=noise.get_noise_2dv(p)
    var ridges:=0.
    for peak in [Vector2(9.7,7.2),Vector2(19.8,3.2),Vector2(10.7,23.5),Vector2(20.1,26.3),Vector2(2.5,12.),Vector2(28,19.4)]:
        ridges=maxf(ridges,.84*exp(-p.distance_squared_to(peak)*.16))
    var bank:=smoothstep(.28,2.4,absf(p.y-river_y(p.x)))
    return clampf((.12+n*.15+(ridges+edge)*(.92+n*.34))*bank,0.,1.)

func cell(p:Vector2)->Vector2i:
    return Vector2i((p*2.).floor()).clamp(Vector2i.ZERO,Vector2i(N-1,N-1))
func center(k:Vector2i)->Vector2:
    return Vector2(k)*.5+Vector2(.25,.25)
func travel(p:Vector2)->float:
    var k:=cell(p)
    return speed[k.y*N+k.x]
func passable(p:Vector2)->bool:
    return p.x>=0 and p.y>=0 and p.x<=SIZE and p.y<=SIZE and travel(p)>0.
func nearest(p:Vector2)->Vector2:
    p=p.clamp(Vector2(.1,.1),Vector2(29.9,29.9))
    if passable(p):return p
    var k:=cell(p)
    for radius in range(1,N):
        var best:=INF
        var candidate:=Vector2.ZERO
        for y in range(maxi(0,k.y-radius),mini(N,k.y+radius+1)):
            for x in range(maxi(0,k.x-radius),mini(N,k.x+radius+1)):
                var v:=center(Vector2i(x,y))
                if v.distance_squared_to(p)<best and passable(v):
                    candidate=v
                    best=v.distance_squared_to(p)
        if best<INF:return candidate
    return Vector2(15,27)

func route(a:Vector2,b:Vector2)->PackedVector2Array:
    a=nearest(a)
    b=nearest(b)
    var path:=grid.get_id_path(cell(a),cell(b))
    var result:=PackedVector2Array()
    if path.is_empty():return result
    for i in range(1,path.size()-1):
        if path[i+1]-path[i]!=path[i]-path[i-1]:result.append(center(path[i]))
    result.append(b)
    return result
