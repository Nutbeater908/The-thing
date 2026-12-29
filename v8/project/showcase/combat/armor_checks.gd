extends Node
var w
var c
var f
var bot
var a
var passed:=0
var failed:=0

func _ready():run.call_deferred()
func check(ok:bool,key:String):
    if ok:passed+=1
    else:
        failed+=1
        print("FAIL ",key)
func strike(pos:Vector3,d:Vector3,proof:=true,dist:=30.0)->Dictionary:
    var xf:Transform3D=bot.frame.global_transform
    var ray:Vector3=xf.basis*d
    var start:=xf*pos
    var h:Dictionary=bot.trace(start,start+ray*5.)
    if h.is_empty():
        check(false,"ray miss "+str(pos))
        return {"result":"miss","events":[],"path":[],"zone":"miss","nominal":-1.0,"required":-1.}
    h.distance=dist
    return a.shoot(xf,h,ray,proof)
func advance(n:int):
    for i in n:
        w.advance(1./60.,Vector2.ZERO)
        w._frame()
        c.tick(1./60.)

func run():
    # Replay the V8.1 reference rays with the original plate set.
    get_window().set_meta("front_pack",false)
    get_tree().change_scene_to_file("res://showcase/mill/mill.tscn")
    await get_tree().scene_changed
    w=get_tree().current_scene
    w.set_process(false)
    w.set_process_input(false)
    w.captured=true
    c=w.cannon
    f=c.field
    bot=f.targets[0].node
    a=bot.armor
    c.rng.seed=343
    check(f.lab and not f.proof,"lab setup")
    advance(5)
    print("TRACE start ",w.cam.global_position," ",c.aim," ",c.impact," face ",bot.heading," target ",bot.frame.global_position)
    c.trigger(true)
    advance(30)
    c.trigger(false)
    print("TRACE AP ",c.shots," ", f.sent)
    check(c.shots==ceili(.5*c.cfg.rpm/60.) and a.damage.is_empty() and f.sent.get("result","")=="未击穿","cannon default AP")
    f.change_test(KEY_F2)
    advance(32)
    c.trigger(true)
    advance(16)
    c.trigger(false)
    print("TRACE proof ",f.sent," ",a.damage)
    check(not a.damage.is_empty(),"physical gun proof")
    w._warp(0)
    check(a.damage.is_empty() and f.sent.is_empty() and f.kills==0 and f.proof,"reset")
    for k in 4:
        advance(1)
        print("TRACE view ",f.ASPECTS[f.aspect]," ",c.impact.get("piece","-")," ",c.impact.get("id",-1))
        check(c.impact.get("id",-1)==0,"clear sight "+str(k))
        f.change_test(KEY_F3)
    for mount in [Vector3(0,.74,-1.6),Vector3(0,.88,-1.6),Vector3(.605,.47,-1.6),Vector3(.805,.50,-1.6)]:
        a.reset()
        var r:=strike(mount,Vector3.BACK)
        print("TRACE slice ",mount," ",r.result," ",r.zone," ",r.path)
        if mount.x==0. and mount.y<.8:check(a.damage=={"BAT":2} and r.left==0.,"liner stops")
        elif mount.x==0.:check(a.broken("HUMAN") and not a.can_fire(),"driver")
        elif mount.x<.7:
            check(r.events.size()==1 and r.events[0].get("feature","")=="左小腿" and absf(r.events[0].point.z+.188738)<.0001,"occupied footwell mesh")
        else:check(a.damage=={"BUS":2},"bus")
    a.reset()
    var empty:=strike(Vector3(.605,.36,-1.6),Vector3.BACK)
    check(empty.result=="击穿空舱" and empty.contacts.is_empty() and a.damage.is_empty(),"footwell true gap")
    var gap:=strike(Vector3(.0415,.64,-1.6),Vector3.BACK)
    print("TRACE between cells ",gap.contacts.map(func(h):return [h.id,h.point,h.feature]))
    check(not a.damage.has("BAT") and gap.contacts[0].id=="LINL" and a.damage.has("HUMAN"),"7 mm cell gap keeps downstream contacts")
    a.reset()
    var on_cell:=strike(Vector3(.034,.64,-1.6),Vector3.BACK)
    check(a.damage=={"BAT":2} and on_cell.contacts.size()==2 and on_cell.contacts[1].id=="LINL","beside cell gap and stop")
    check(on_cell.segment_end==on_cell.contacts.back().point,"stop path")
    check(a.first_module(Vector3(.0415,.64,-.66),Vector3(.0415,.64,.66))=="HUMAN","sight through cells")
    check(a.first_module(Vector3(.034,.64,-.66),Vector3(.034,.64,.66))=="BAT","sight on cell")
    check(a.first_module(Vector3(.605,.36,-.66),Vector3(.605,.36,.66))=="","no phantom first part")
    check(a.first_module(Vector3(-.045,1.08,-.66),Vector3(-.045,1.08,.66))=="HUMAN","full head outside old proxy")
    check(a.crossings(Vector3(.605,.47,-.5),Vector3(.605,.47,-.19)).is_empty(),"segment ends before leg")
    var reverse:Array=a.crossings(Vector3(.605,.47,.65),Vector3(.605,.47,-.65))
    check(reverse.size()==1 and reverse[0].feature=="右小腿","reverse leg and one contact")
    var stack:Array=a.crossings(Vector3(0,.74,-.61),Vector3(0,.74,.61))
    check(stack.map(func(h):return h.id)==["BAT","LINL","HUMAN","LINR","MAG"],"real cross-section order")
    var sleeve:Array=a.crossings(Vector3(-.36,.835,-.425),Vector3(-.28,.835,-.425))
    check(sleeve.map(func(h):return h.id).find("BULK")==-1,"firewall bushing opening")
    check(a.crossings(Vector3(-.36,.835,-.347),Vector3(-.28,.835,-.347))[0].id=="BULK","firewall around opening")
    var round_gen:Array=a.crossings(Vector3(-.6,.85,.205),Vector3(-.6,.38,.205))
    check(round_gen.is_empty(),"clear of curved generator inside legacy volume")
    check(a.slots.size()==22 and a.slots[0].surface==w.rig.armor.slots[0].surface,"shared acceleration but separate state")
    a.reset()
    var misc:=strike(Vector3(.605,.59,-1.6),Vector3.BACK)
    check(misc.contacts.size()==1 and misc.contacts[0].id=="POWER" and a.damage.is_empty(),"non-damageable geometry")
    var r:=strike(Vector3(2,.88,0),Vector3.LEFT)
    print("TRACE slope ",r)
    check(r.result=="未击穿" and absf(r.required-85.)<1.,"slope")
    r=strike(Vector3(2,.67,0),Vector3.LEFT)
    # Independent -X mesh intersections in saddle coordinates, using identical Y/Z test rays.
    var cast_shell:bool=a.build.cabin.hull_layout=="res://showcase/walker/cabin_cast.json"
    var wall_x:=1.374643 if cast_shell else 1.376474
    var prism_x:=.761920 if cast_shell else .718505
    var observer_x:=1.634565 if cast_shell else 1.625565
    check(not r.has("optic") and r.nominal==45. and absf(r.entry.x-wall_x)<.001,"former optical wall now solid")
    for sight in [Vector3(prism_x,1.354,0),Vector3(observer_x,.465,-.105)]:
        a.reset()
        r=strike(Vector3(2.,sight.y,sight.z),Vector3.LEFT)
        print("TRACE exterior sight ",sight," ",r)
        var key:="OPT_UP" if sight.y>1. else "OPT_LOW"
        check(r.zone==a.cfg.modules[key].label and r.entry.distance_to(sight)<.001,"exposed optical surface "+str(sight))
        check(r.events[0].id==key and a.broken(key) and not a.broken("OPT"),"one independent optic lost")
        check(r.events.filter(func(e):return e.id==key).size()==1,"no duplicate optical contact")
        if key=="OPT_UP":
            check(not r.has("segment_end") and r.events.size()==1,"clear over roof")
        else:
            check(r.contacts[1].kind=="plate" and r.has("segment_end") and not r.shell_stop,"proof enters front hull")
    a.reset()
    r=strike(Vector3(2.,1.354,0.),Vector3.LEFT,false)
    check(a.broken("OPT_UP") and not a.broken("OPT_LOW") and not a.broken("OPT"),"loss of upper sight only")
    r=strike(Vector3(2.,.465,-.105),Vector3.LEFT,false)
    check(a.broken("OPT") and r.shell_stop and r.events.size()==1 and r.nominal==6.,"front stops AP after lower sight breaks")
    r=strike(Vector3(2.,.465,-.105),Vector3.LEFT,false)
    check(r.nominal==2. and r.shell_stop and r.shell_required==45. and r.events[0].before==r.events[0].after,"spent sight leaves bracket but intact armor")
    a.reset()
    for k in 3:r=strike(Vector3(-2,.6,0),Vector3.RIGHT)
    check(a.broken("ENG") and not a.main_power() and a.powered() and a.speed_cap()==2.,"emergency")
    a.tick(2.)
    strike(Vector3(-2,.6,0),Vector3.RIGHT)
    check(a.reserve==1. and a.can_fire(),"timer never refresh")
    a.tick(1.)
    check(a.inactive(),"battery exhausted")
    a.reset()
    r=strike(Vector3(-.75,1.85,0),Vector3.DOWN,false)
    check(r.nominal==20. and a.broken("RAD"),"deck")
    a.reset()
    check(a.penetration(300,false)==36. and a.penetration(450,false)==32. and a.penetration(900,false)==20. and a.penetration(901,true)==0.,"distance")
    check(c.Ball.trace_length(c)==900.,"combat ray length follows ammunition")
    r=strike(Vector3(0,.74,-1.6),Vector3.BACK,false,900.)
    check(r.pen==20. and r.result=="未击穿","900 m physical plate")
    r=strike(Vector3(0,.74,-1.6),Vector3.BACK,true,901.)
    check(a.damage.is_empty() and r.result=="超出射程","range")
    var ext:={"piece":"R_Bank","normal":Vector3.UP,"point":Vector3.ZERO,"distance":20.}
    r=a.shoot(Transform3D.IDENTITY,ext,Vector3(1,-.1,0).normalized(),false)
    check(r.result=="跳弹" and a.damage.is_empty(),"bounce")
    for i in 3:a.shoot(Transform3D.IDENTITY,ext,Vector3.DOWN,false)
    check(a.broken("R") and a.can_move() and a.speed_cap()==2. and is_equal_approx(rad_to_deg(a.turn_cap(4.)),60.),"single drive")
    ext.piece="L_Mount"
    for i in 3:a.shoot(Transform3D.IDENTITY,ext,Vector3.DOWN,false)
    check(not a.can_move() and a.can_fire() and not a.inactive(),"both drives")
    ext.piece="BELT"
    a.shoot(Transform3D.IDENTITY,ext,Vector3.DOWN,false)
    check(not a.feed() and a.can_fire(),"chambered")
    a.discharge()
    check(a.inactive(),"feed loss")
    f.resolve()
    check(f.outcome=="" and not bot.visible and f.kills==1 and f.walkers[0].wreck!=null,"disabled becomes wreck")
    w._warp(0)
    f.change_test(KEY_F4)
    check(not f.lab and not f.proof and f.outcome=="" and a.damage.is_empty(),"live restart")
    w._warp(0)
    w.gaze=-2.2
    w.rig.reset(Vector3(85.,0.,123.),w.gaze)
    w._frame()
    f.guards[0].rng.seed=4567
    advance(300)
    print("TRACE live ",f.guards[0].shots," ",f.received," ",w.rig.armor.last)
    check(f.guards[0].shots>=3 and f.received>0,"live return fire")
    check(not w.rig.armor.broken("HUMAN"),"AP cannot kill behind main plate")
    var external_hits:=0
    for report in f.records:
        if report.report.get("zone","") in ["左髋","右髋","机炮","弹链"]:external_hits+=1
    print("STEP guard external hits ",external_hits)
    check(external_hits>0,"guard moves fire to external modules")
    f.change_test(KEY_F4)
    check(f.lab,"return lab")
    w._warp(0)
    # Shoot the live moving mesh, without test doubles.
    var guard=f.guards[0]
    for ang in [Vector2.ZERO,Vector2(-6.,18.),Vector2(10.,-15.)]:
        guard.mount.pose(ang.x,ang.y,.5)
        bot.refresh_bounds()
        var p:Vector3=guard.mount.muzzle()-guard.mount.line()*.25
        var side:Vector3=guard.mount.carriage.global_basis.z
        var real:Dictionary=bot.trace(p+side*.8,p-side*.8)
        check(real.get("piece","")=="GUN","moving gun "+str(ang))
    guard.mount.pose(0.,0.,1.)
    bot.refresh_bounds()
    var link_contact:=false
    for unit in guard.mount.feed:
        var cell=unit[1]
        var v:Vector3=cell.global_transform*cell.get_aabb().get_center()
        for axis in [Vector3.RIGHT,Vector3.UP,Vector3.BACK]:
            var h:Dictionary=bot.trace(v+axis*.16,v-axis*.16)
            if h.get("piece","")=="BELT":link_contact=true
    check(link_contact,"live belt contact")
    for side in ["R_","L_"]:
        var tip:Vector3=bot.members[side+"Mount"].global_position
        var h:Dictionary=bot.trace(tip+bot.frame.global_basis.z*(1. if side=="R_" else -1.),tip)
        print("STEP drive contact ",side,h)
        check(str(h.get("piece","")).begins_with(side),"left and right "+side)
    var player=w.rig.armor
    var incoming:={"piece":"BELT","normal":Vector3.UP,"point":Vector3.ZERO,"distance":10.}
    player.shoot(Transform3D.IDENTITY,incoming,Vector3.DOWN,false)
    c.trigger(true)
    advance(57)
    c.trigger(false)
    check(c.shots==1 and not player.can_fire(),"only chambered shot")
    w._warp(0)
    var xf:Transform3D=w.rig.frame.global_transform
    for k in 3:
        var h:Dictionary={"point":xf*Vector3(-1.25,.6,0),"normal":-xf.basis.x,"piece":"Welded","distance":10.}
        player.shoot(xf,h,xf.basis.x,true)
    w.captured=false
    c.tick(.2)
    check(player.reserve==3.,"pause energy")
    w.captured=true
    for k in 60:
        w.advance(1./60.,Vector2.UP)
        w._frame()
        c.tick(1./60.)
    check(absf(w.rig.drive.length()-2.)<.05 and absf(player.reserve-2.)<.001,"actual emergency speed and time")
    advance(125)
    check(f.outcome=="" and player.reason()=="动力耗尽" and not player.can_fire(),"actual loss")
    w._warp(0)
    check(f.outcome=="" and player.damage.is_empty() and player.loaded and player.reserve==3.,"pilot restore")
    a.reset()
    var fed:=strike(Vector3(.415,.745,.80),Vector3.FORWARD)
    check(a.broken("FEED") and fed.zone=="右侧甲" and not a.broken("HUMAN"),"right feeder")
    a.reset()
    for i in 2:strike(Vector3(.805,.50,-1.6),Vector3.BACK)
    check(a.broken("BUS") and a.inactive() and a.main_power(),"distribution disconnect")
    a.reset()
    for i in 2:strike(Vector3(0,.74,-1.6),Vector3.BACK)
    check(a.broken("BAT") and a.powered() and a.can_fire(),"battery only")
    for i in 3:strike(Vector3(-2,.6,0),Vector3.RIGHT)
    check(a.inactive() and not a.powered(),"no backup")
    w._warp(0)
    var saved_angle:float=w.rig.heading
    var h0:={"piece":"R_Bank","normal":Vector3.UP,"point":Vector3.ZERO,"distance":20.}
    for i in 3:player.shoot(Transform3D.IDENTITY,h0,Vector3.DOWN,false)
    for i in 60:
        w.rig.simulate(1./120.,Vector2.UP,saved_angle+2.,saved_angle)
        if absf(w.rig.turn_rate)>1.0473 or w.rig.drive.length()>2.001:
            check(false,"drive limit exceeded")
            break
    check(absf(w.rig.heading-saved_angle)>.01,"limp movement")
    h0.piece="L_Bank"
    for i in 3:player.shoot(Transform3D.IDENTITY,h0,Vector3.DOWN,false)
    var stopped_at:Vector3=w.rig.position
    var stopped_heading:float=w.rig.heading
    for i in 20:w.rig.simulate(1./120.,Vector2.UP,saved_angle+2.,saved_angle)
    check(w.rig.position.is_equal_approx(stopped_at) and is_equal_approx(stopped_heading,w.rig.heading) and player.can_fire(),"immobile yet armed")
    w._warp(0)
    # Both sides lose control on one frame. Disabled hulls should still occlude.
    var d:Vector3=bot.frame.global_basis.z
    var muzzle:Vector3=bot.frame.to_global(Vector3(0,.88,-1.6))
    var fatal:Dictionary=f.ray(muzzle,d,4.)
    fatal.source=-1
    fatal.start=muzzle
    fatal.dir=d
    f.proof=true
    var pd:Vector3=w.rig.frame.global_basis.z
    var enemy_origin:Vector3=w.rig.frame.to_global(Vector3(0,.88,-1.6))
    var return_hit:Dictionary=f.ray(enemy_origin,pd,4.,0)
    return_hit.source=0
    return_hit.start=enemy_origin
    return_hit.dir=pd
    f.incoming.append(return_hit)
    f.strike(fatal,c.cfg,d)
    f.resolve()
    check(f.outcome=="" and player.inactive() and f.kills==1 and f.records.size()==2,"simultaneous")
    check(f.ray(muzzle,d,4.).get("debris",-1)==0,"disabled hull occlusion")
    w._warp(0)
    check(f.outcome=="" and f.kills==0 and f.records.is_empty() and f.sent.is_empty(),"clear all")
    w.captured=false
    c.fx.clear_all()
    for g in f.guards:g.fx.clear_all()
    await get_tree().process_frame
    await get_tree().create_timer(.22).timeout
    print("TEST passed=",passed," failed=",failed)
    get_tree().quit(1 if failed else 0)
