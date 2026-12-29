extends Node
const Session=preload("res://showcase/career/session.gd")

func _enter_tree():
    preload("res://content/desk.gd").boot()
    var win=get_window()
    if not win.has_node("FieldConsole"):
        var menu=preload("res://review/console.gd").new()
        menu.name="FieldConsole"
        win.add_child.call_deferred(menu)
    win.set_meta("bench_deploy_scene",Session.FIELD)

func _ready():
    var issues=preload("res://parts/catalog.tres").validate()
    if not issues.is_empty():
        for issue in issues:push_error("部件目录 · "+issue)
        get_tree().quit(2)
        return
    if "--self-test" in OS.get_cmdline_user_args():
        get_tree().root.add_child.call_deferred(load("res://showcase/combat/armor_checks.gd").new())
        return
    var args=OS.get_cmdline_user_args()
    if "--content" in args:
        get_tree().change_scene_to_file.call_deferred("res://content/screen.tscn")
        return
    if "--audit" in args and "--check-content" in args:
        get_tree().root.add_child.call_deferred(load("res://content/checks.gd").new())
        return
    if "--audit" in args and ("--fit-check" in args or "--arena-check" in args):
        var suite="arena_checks" if "--arena-check" in args else "fit_checks"
        if "--r3" in args:suite="integration_checks"
        if "--r4" in args:suite="gunnery_checks"
        if "--r5" in args or "--r6" in args:suite="workshop_checks"
        get_tree().root.add_child.call_deferred(load("res://showcase/arena/"+suite+".gd").new())
        return
    if "--arena" in args:
        var station=preload("res://showcase/t2/trial.gd")
        var win=get_window()
        station.arm(win,station.opening(win))
        # The normal executable opens the shared home menu. The direct shortcuts
        # use this same package and deliberately bypass its background scene.
        var path=station.ARENA if "--deploy" in args else (station.RANGE if "--range" in args else station.BAY)
        get_tree().change_scene_to_file.call_deferred(path)
        return
    if "--t2" in args:
        var trial=preload("res://showcase/t2/trial.gd")
        var win=get_window()
        if "--t73-check" in args and "--audit" in args:
            get_tree().root.add_child.call_deferred(load("res://showcase/t2/t73_checks.gd").new())
            return
        if "--t2-check" in args and "--audit" in args:
            get_tree().root.add_child.call_deferred(load("res://showcase/t2/checks.gd").new())
            return
        trial.arm(win,trial.selection(win))
        get_tree().change_scene_to_file.call_deferred(trial.RANGE if "--range" in args else trial.BAY)
        return
    if "--ss11-check" in args and "--audit" in args:
        get_tree().root.add_child.call_deferred(load("res://showcase/combat/ss11_checks.gd").new())
        return
    if "--r04-check" in args and "--audit" in args:
        get_tree().root.add_child.call_deferred(load("res://showcase/combat/paired_checks.gd").new())
        return
    # Dedicated quick-start uses a temporary company, never an existing career.
    if ("--r04" in args or "--ss11" in args) and ("--battle" in args or "--range" in args):
        Session.free_bench(get_window())
        var drill=Session.account(get_window())
        drill.fleet[1].slots.weapon_l=drill.fleet[1].slots.weapon_r
        drill.fleet[1].slots.weapon_r=""
        if "--battle" in args:Session.select_run(get_window(),drill,false)
    if "--story-test" in args:
        get_tree().root.add_child.call_deferred(load("res://showcase/career/story_checks.gd").new())
        return
    if "--missions-test" in args:
        get_tree().root.add_child.call_deferred(load("res://showcase/campaign/mission_checks.gd").new())
        return
    if "--front-test" in args:
        get_tree().root.add_child.call_deferred(load("res://showcase/campaign/checks.gd").new())
        return
    if "--campaign" in args:
        get_tree().change_scene_to_file.call_deferred("res://showcase/campaign/theater.tscn")
        return
    if "--career-test" in args:
        get_tree().root.add_child.call_deferred(load("res://showcase/career/checks.gd").new())
        return
    if "--career-battle" in args or "--battle" in args:
        get_tree().change_scene_to_file.call_deferred("res://showcase/career/sortie.tscn")
        return
    if "--battle-test" in args:
        get_tree().root.add_child.call_deferred(load("res://showcase/battle/checks.gd").new())
        return
    if "--skirmish" in args:
        get_tree().change_scene_to_file.call_deferred("res://showcase/battle/battle.tscn")
        return
    if "--parts-test" in args:
        get_tree().root.add_child.call_deferred(load("res://showcase/part_checks.gd").new())
        return
    if "--analysis-test" in args:
        get_tree().root.add_child.call_deferred(load("res://showcase/inspection/analysis_checks.gd").new())
        return
    if "--weapon-test" in args:
        get_tree().root.add_child.call_deferred(load("res://showcase/combat/weapon_checks.gd").new())
        return
    if "--sandbox-test" in args:
        get_tree().root.add_child.call_deferred(load("res://showcase/combat/sandbox_checks.gd").new())
        return
    if "--inspect-test" in args:
        get_tree().root.add_child.call_deferred(load("res://showcase/inspection/checks.gd").new())
        return
    if args.is_empty() or "--story" in args or args==PackedStringArray(["--audit"]):
        get_tree().change_scene_to_file.call_deferred("res://showcase/career/start.tscn")
        return
    var target := "yard" if "--yard" in args else ("mill" if "--live" in args or "--range" in args or "--duo" in args or "--training" in args else "bay")
    var path := "res://showcase/%s/%s.tscn" % [target,target]
    if target=="bay" and "--analysis" not in args and "--workshop" not in args:
        path=Session.BASE
    elif target=="bay":
        Session.free_bench(get_window())
    get_tree().change_scene_to_file.call_deferred(path)
