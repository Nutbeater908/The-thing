extends RefCounted
# The mill's movement solver has already expanded solids by the walker's footprint.
# Use the same boxes, with a small margin to allow for braking at corners.
var world
var grid:=AStarGrid2D.new()
var bounds:Rect2i
var pitch:=1.
var tasking
const BOUNDS:=Rect2i(3,3,155,171)

func _init(site):
    world=site
    bounds=BOUNDS
    if site.has_method("is_blockout") and site.is_blockout():
        # Open ground uses 2 m cells. Obstacles already include the walker's radius.
        var extent:Vector2=site.data.arena_extent
        pitch=2.
        bounds=Rect2i(Vector2i(2,2),Vector2i(extent/pitch)-Vector2i(3,3))
        tasking=preload("../arena/tasking.gd").new()
    grid.region=bounds
    grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
    grid.default_compute_heuristic=AStarGrid2D.HEURISTIC_OCTILE
    grid.default_estimate_heuristic=AStarGrid2D.HEURISTIC_OCTILE
    grid.update()
    for wall in world.solids:
        var margin:=pitch*.8
        var low:=Vector2i(ceili((wall.position.x-margin)/pitch),ceili((wall.position.z-margin)/pitch))
        var high:=Vector2i(floori((wall.end.x+margin)/pitch),floori((wall.end.z+margin)/pitch))
        var area:=Rect2i(low,high-low+Vector2i.ONE).intersection(bounds)
        if area.has_area():grid.fill_solid_region(area)

func cell(at:Vector3)->Vector2i:
    return Vector2i(roundi(at.x/pitch),roundi(at.z/pitch))

func nearest(point:Vector2i)->Vector2i:
    if bounds.has_point(point) and not grid.is_point_solid(point):return point
    var best:=Vector2i(-1,-1)
    var distance:=INF
    for z in range(-6,7):
        for x in range(-6,7):
            var offset:=Vector2i(x,z)
            var p:=point+offset
            var d:=offset.length_squared()
            if d<distance and bounds.has_point(p) and not grid.is_point_solid(p):
                best=p
                distance=d
    return best

# Overlay wrecks and traffic just for this route. Walkers can move away while a
# unit is en route, so they add cost instead of severing narrow doorways.
func route(field,index:int,destination:Vector3,stalled:bool)->PackedVector3Array:
    var from:Vector3=field.walkers[index].node.position
    var hard:Array[Vector2i]=[]
    var soft:Array[Vector2i]=[]
    for other in field.walkers:
        if other.node==field.walkers[index].node:continue
        var p:Vector3=other.wreck.hull.global_position if other.wreck else other.node.position
        # Friendlies share their routes. An unseen opponent at the far end of
        # the map should not reveal itself by bending our path around it.
        if tasking and not other.wreck and other.team!=field.walkers[index].team and p.distance_squared_to(from)>144.:continue
        var center:=cell(p)
        for z in range(-4,5):
            for x in range(-4,5):
                var tile:=center+Vector2i(x,z)
                if not bounds.has_point(tile) or grid.is_point_solid(tile):continue
                var d2:float=(p.x-tile.x*pitch)**2+(p.z-tile.y*pitch)**2
                if (other.wreck and d2<10.) or (tasking and stalled and d2<12.):
                    hard.append(tile)
                    grid.set_point_solid(tile,true)
                elif d2<16.:
                    soft.append(tile)
                    grid.set_point_weight_scale(tile,12. if stalled else 4.)
    var start:=nearest(cell(from))
    var goal:=nearest(cell(destination))
    var path:=PackedVector3Array()
    if start.x>=0 and goal.x>=0:
        for c in grid.get_id_path(start,goal):
            var v:=Vector3(c.x*pitch,0,c.y*pitch)
            v.y=world.level(v)
            path.append(v)
    for c in hard:grid.set_point_solid(c,false)
    for c in soft:grid.set_point_weight_scale(c,1.)
    return path

# Split the front rank between the two aisles through the mill. Later squads
# occupy the transverse aisle and can cover the opposite flank.
func station(index:int,team:int,flank:int)->Vector3:
    var offset:Vector2=[Vector2(12,6),Vector2(8,0),Vector2(3,1),Vector2(12,-2)][index%4]
    var at:Vector3=world.objective+Vector3(flank*offset.x,0,offset.y*(1 if team==0 else -1))
    at.y=world.level(at)
    return at
