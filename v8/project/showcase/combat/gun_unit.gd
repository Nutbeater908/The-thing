extends Node
## Additional physical station. A single-gun pilot still exposes the original
## fields used by instruments and scripted range checks. Both stations run
## the same pose, spread, firing and collision functions.
var side:String
var rig
var field
var cfg
var mount
var fx=preload("effects.gd").new()
var socket:Transform3D
var rng:=RandomNumberGenerator.new()
var clock:=0.
var last:=-10.
var due:=0.
var shots:=0
var fired:=0
var angle:=Vector2.ZERO
var kick:=Vector2.ZERO
var impulse:=Vector2.ZERO
var bloom:=0.
var cone:=0.
var blocked:=false
var limited:=false
var obscured:=false
var locked:=false
var impact:Dictionary={}
var last_hit:Dictionary={}
var paired:=true

static func install(pilot,weather:int,remote:bool):
    # Install only after the unarmed hull has been captured for ray tests.
    var arms:Dictionary=pilot.build.weapons
    pilot.paired=arms.size()==2
    for slot in ["R","L"]:
        if not arms.has(slot):continue
        var g=pilot
        if not pilot.guns.is_empty():
            g=new()
            g.name="Auxiliary_"+slot
            pilot.add_child(g)
            g.field=pilot.field
            g.rig=pilot.rig
        g.side=slot
        g.cfg=arms[slot].runtime_copy()
        g.mount=g.cfg.assembly.instantiate()
        g.mount.setup(g.rig,weather,g.cfg,slot)
        g.socket=g.mount.transform
        if remote:
            for ob in g.mount.find_children("*","GeometryInstance3D",true,false):
                ob.layers=1
        if not g.fx:g.fx=preload("effects.gd").new()
        g.add_child(g.fx)
        g.fx.setup(g.mount,g.cfg,remote,pilot.paired)
        pilot.guns[slot]=g
        arms[slot]=g.cfg
    if pilot.cfg:pilot.build.weapon=pilot.cfg
