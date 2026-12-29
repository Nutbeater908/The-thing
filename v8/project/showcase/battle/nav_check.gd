extends SceneTree
# Headless smoke test for pilots in the actual mill. Suppress damage so both
# squads must share the doors and the objective throughout the run.
class Mill:
    extends "res://showcase/mill/mill.gd"
    var objective:=Vector3(80,0,80)
    var radius:=15.
    var nav
    func _ready():
        process_mode=Node.PROCESS_MODE_DISABLED
        data=JSON.parse_string(FileAccess.get_file_as_string("res://showcase/mill/layout.json"))
        _geometry()
        rig.site=self
        add_child(rig)
        rig.hide()
        var f=cannon.field
        add_child(f)
        f.setup(self,false,true)
        rig.armor=f.Armor.new(rig.Catalog.machine(rig.Catalog.guard_default,true))
        nav=preload("navigation.gd").new(self)
        for i in 10:
            var team:=i%2
            var column:=floori(i*.5)
            var at:=Vector3(74+12*(column%2),0,139+5*(column>>1) if team==0 else 25-5*(column>>1))
            var dir:=Vector3.FORWARD if team==0 else Vector3.BACK
            f.patrol([at,at+dir],4.,false,0.)
            var t:Dictionary=f.walkers[i]
            t.team=team
            t.disabled=false
            t.uid=i
            var ai=preload("combatant.gd").new()
            f.guards.append(ai)
            f.add_child(ai)
            ai.setup(f,t.node,i)
            t.node.armor=f.Armor.new(ai.build)
            f.add_weapon(ai.mount,t.node.surfaces)
            ai.restart()
            ai.rng.seed=1234+i
            t.node.reset(at,atan2(dir.z,dir.x))
            ai.resume_ai()
    func _exit_tree():
        cannon.optics.free()
        cannon.overlay.free()
        cannon.free()
        sun.free()
        hud.free()
        cam.free()

func _initialize():
    call_deferred("run")

func run():
    var m:=Mill.new()
    root.add_child(m)
    var f=m.cannon.field
    var reached:={}
    var hits:=[0,0]
    var friendly:=0
    var first_shot:=INF
    var dt:=1./20.
    for frame in 600:
        var now:=frame*dt
        var line:=""
        for ai in f.guards:
            ai.think(now,dt)
            ai.rig.move_patrol(dt)
            var p:Vector3=ai.rig.position
            if p.distance_to(m.objective)<=m.radius:reached[ai.idx]=true
            if frame%100==99:line+=" %d(%d,%d)/%d"%[ai.idx,p.x,p.z,ai.shots]
        for h in f.incoming:
            first_shot=minf(first_shot,now)
            if h.id<0:continue
            if f.walkers[h.source].team==f.walkers[h.id].team:friendly+=1
            else:hits[f.walkers[h.source].team]+=1
        f.incoming.clear()
        if frame%100==99:print(roundi(now),"s ",line)
    print("NAV CHECK reached=",reached.size(),"/10 first=",first_shot," hits=",hits," friendly=",friendly)
    # Close target under the barrel. The next frame must not cancel the relocation.
    var pilot=f.guards[0]
    pilot.seeing=true
    pilot.ready_at=pilot.clock-4.
    pilot.last=pilot.clock-4.
    pilot.moving_until=0.
    pilot.obstruction=0.
    pilot.predicted=pilot.rig.position+Vector3.BACK*5.
    var before=pilot.station_id
    pilot._advance(true)
    pilot.clock+=dt
    var direction=pilot._advance(true)
    var moved:bool=pilot.station_id!=before and pilot.moving_until>pilot.clock and direction.length()>.01
    print("CLOSE TARGET REPOSITION ",moved)
    m.free()
    quit(0 if moved and first_shot>=6. and reached.size()>=8 and hits[0]>0 and hits[1]>0 else 1)

