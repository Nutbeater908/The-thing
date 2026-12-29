extends SceneTree
## Run from V8 with --headless --script res://showcase/battle/deployment_check.gd.
const Operation=preload("operation.gd")
const Deployment=preload("deployment.gd")
class Simulation:
    var op=Operation.new()
    var current_id:=-1
    var started:=false
    var paused:=false
    var objective:=Vector3(80,0,80)
    var spawns:=[Vector3(74,0,139),Vector3(86,0,139)]
    var radius:=15.
    var data=JSON.parse_string(FileAccess.get_file_as_string("res://showcase/mill/layout.json"))
    var message:=""
    func command(action:String,id:int,lane:int):
        match action:
            "drive","ai":
                started=op.deploy(id,lane)
                if action=="drive" and started:current_id=id
            "take":current_id=id
            "retreat":op.withdraw()
    func contacts():
        return [{"id":0,"team":0,"position":Vector3(45,0,80),"heading":.2,"disabled":false},
                {"id":8,"team":1,"position":Vector3(80,0,62),"heading":1.5,"disabled":true}]

func _initialize():
    call_deferred("_test")

func _test():
    var test:=Simulation.new()
    var p=Deployment.new()
    root.add_child(p)
    p.setup(test)
    p.set_anchors_preset(Control.PRESET_TOP_LEFT)
    p.size=Vector2(1440,810)
    p.open_screen()
    await process_frame
    await process_frame
    assert(p.selected==0 and p.buttons.drive.visible and p.buttons.bay.visible)
    assert(p.left.encloses(p.cards[2].get_rect()))
    assert(p.chart.encloses(p.spawns[0].get_rect()))
    assert(not p.spawns[0].get_rect().intersects(p.spawns[1].get_rect()))
    assert(p.right.encloses(p.buttons.drive.get_rect()))
    assert(not p.buttons.ai.get_rect().intersects(p.buttons.drive.get_rect()))
    p.spawns[1].pressed.emit()
    p.buttons.ai.pressed.emit()
    await process_frame
    assert(test.op.roster[0].lane==1 and p.selected!=0)
    assert(test.started and p.buttons.watch.visible)
    p.cards[1].pressed.emit()
    p.buttons.drive.pressed.emit()
    p.open_screen()
    await process_frame
    assert(p.selected==1 and p.buttons.resume.visible)
    p.cards[0].pressed.emit()
    p.buttons.take.pressed.emit()
    assert(test.current_id==0)
    test.op.disable(0)
    test.current_id=-1
    p.open_screen()
    assert(p.selected==1 and p.buttons.take.visible)
    p.select_unit(2)
    assert(p.buttons.drive.disabled)
    test.op.tick(61.,0,0)
    p.open_screen()
    p.select_lane(0)
    assert(p.selected==2 and not p.buttons.drive.disabled)
    p.buttons.retreat.pressed.emit()
    assert(p.confirming and test.op.result=="")
    p.buttons.retreat.pressed.emit()
    p.open_screen()
    await process_frame
    assert(p.buttons.retry.visible and p.buttons.bay.visible)
    assert(p.size==Vector2(1440,810))
    p.size=Vector2(1920,1080)
    await process_frame
    assert(p.right.encloses(p.buttons.retry.get_rect()))
    print("Deployment interface checks passed at 1440x810 / 1920x1080")
    quit()

