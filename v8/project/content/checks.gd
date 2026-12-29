extends "res://showcase/arena/gunnery_checks.gd"
const Desk=preload("res://content/desk.gd")
const Words=preload("res://content/words.gd")
const SPEED="ammunition/t73_heat.tres#flight_speed"
const LABEL="text/战术竞技场"
const COUNTER="第 %d 份    /    共 %d 份"

func run():
    if "--audit" not in args:
        get_tree().quit(2)
        return
    var backend=Desk.new()
    var rows=backend.rows()
    var ids:={}
    var count:=0
    var editable:=0
    for r in rows:
        ids[r.id]=r
        if r.id.begins_with("text/"):count+=1
        elif r.kind!="readonly":editable+=1
    print("Fields ",rows.size()-count," editable ",editable," texts ",count)
    verify(rows.size()==ids.size() and count>1500 and editable>500,"content enumeration")
    verify(ids.has(SPEED) and ids.has(LABEL),"player fields")
    verify(Desk.problem.is_empty(),"valid file "+Desk.problem)
    if "--write" in args:
        verify(not backend.save({SPEED:-4.}).is_empty(),"invalid speed rejected")
        verify(not backend.save({"text/"+COUNTER:"缺少变量"}).is_empty(),"missing token rejected")
        var changes={SPEED:423.0,LABEL:"训练对局","text/"+COUNTER:"第 %d / %d 份","text/系统暂停":"暂停演习"}
        var result:String=backend.save(changes)
        verify(result=="","save "+result)
        verify(Trial.POD.flight_speed==400.,"no live mutation")
    if "--read" in args:
        verify(backend.values().get(SPEED)==423.,"settings read")
        verify(ids[SPEED].value==400.,"defaults preserved")
        verify(Trial.POD.flight_speed==423. and Trial.HE.flight_speed==290.,"actual ammo loaded")
        verify(Words.display("战术竞技场")=="训练对局","display caption")
        verify(Words.display(COUNTER%[2,41])=="第 2 / 41 份","format variables")
        verify(TranslationServer.translate("战术竞技场")==&"训练对局","standard controls")
        verify(TranslationServer.translate(COUNTER%[3,4])==&"第 3 / 4 份","standard dynamic templates")
        await scene(Session.MENU)
        verify(world.buttons.has("arena"),"action key unchanged")
        await picture("00-edited")
        var win=get_window()
        win.set_meta("arena_site","pad")
        var kit=Trial.opening(win)
        verify(Trial.arm(win,kit),"default weapon")
        await scene(Trial.ARENA)
        w=world
        field=w.field
        c=w.cannon
        verify(w.launch_formation(),"deploy")
        pilot=w.units[0]
        enemy=field.walkers.filter(func(t):return t.team==1 and not t.node.has_method("t2_chassis"))[0]
        line_up(200.,-.35)
        key(KEY_SHIFT)
        for i in 60:drive()
        c.guns.R.cone=0.
        both(true)
        c.manual_fire(1./60.,pilot.gun.idx)
        both(false)
        verify(c.pods.flights.size()==1,"live flight")
        for f in c.pods.flights:
            print("Live speed ",f.velocity.length())
            verify(absf(f.velocity.length()-423.)<.001,"live shot reads edited value")
        verify(backend.save({})=="","return to defaults")
        verify(FileAccess.file_exists(Desk.location()+".bak"),"backup created")
    if "--restore" in args:
        verify(backend.values().is_empty() and Trial.POD.flight_speed==400.,"restored")
    if "--page" in args:
        await scene(Session.MENU)
        world.buttons.editor.pressed.emit()
        await get_tree().scene_changed
        var page=get_tree().current_scene
        for i in 4:await get_tree().process_frame
        var ui=page.get_node("ContentEditor")
        verify(ui.locate(SPEED),"find actual speed")
        await picture("01-ammo")
        verify(ui.locate(LABEL),"find menu caption")
        await picture("02-text")
    get_tree().unload_current_scene()
    for i in 8:await get_tree().process_frame
    print("CONTENT ",pass_count," passed ",failures," failed")
    get_tree().quit(0 if failures==0 else 1)
