extends RefCounted
const MENU="res://showcase/career/start.tscn"
const THEATER="res://showcase/campaign/theater.tscn"
const BASE="res://showcase/recovery/depot.tscn"
const FIELD="res://showcase/career/sortie.tscn"
const BAY="res://showcase/bay/bay.tscn"
const SAVE="user://career_v8/company.json"
const QA="user://career_test/"
const ACCOUNT=&"company_ledger"

static func records()->String:
    var args:=OS.get_cmdline_user_args()
    var sandbox:="--audit" in args or "--story-test" in args
    var folder:="career_v8/records"
    if sandbox:
        var tag:=str(OS.get_process_id())
        for a in args:
            if a.begins_with("--qa-id=") and a.trim_prefix("--qa-id=").is_valid_int():tag=a.trim_prefix("--qa-id=")
        folder="career_test/story_"+tag
    var base:="user://" if OS.has_feature("editor") else preload("res://showcase/portable.gd").root()
    return ProjectSettings.globalize_path(base.path_join(folder))

static func list_runs()->Array:
    var list:Array=[]
    var path:=records()
    if DirAccess.dir_exists_absolute(path):
        for name in DirAccess.get_files_at(path):
            if not name.begins_with("run_") or not name.ends_with(".json"):continue
            var no:=name.get_basename().trim_prefix("run_")
            if not no.is_valid_int():continue
            var file:=path.path_join(name)
            list.append({"path":file,"id":int(no),"modified":FileAccess.get_modified_time(file)})
    list.sort_custom(func(a,b):return a.modified>b.modified if a.modified!=b.modified else a.id>b.id)
    return list

static func next_run()->String:
    var highest:=0
    for row in list_runs():highest=maxi(highest,row.id)
    return records().path_join("run_%03d.json"%(highest+1))

static func select_run(win,ledger,open_file:=true):
    for tag in ["campaign_engagement","ledger_blocked","fleet_index","base_page","show_telegram","sandbox_from_title","bench_r2_return","return_to_depot","depot_candidate","fit_slot","fit_candidate","field_draft","bay_state","front_pack","bay_plate","bench_draft_0","bench_draft_1","bench_draft_2","exercise_index","workshop_origin","fit_armor","saved_draft"]:
        if win.has_meta(tag):win.remove_meta(tag)
    win.set_meta(ACCOUNT,ledger)
    win.set_meta("bench_deploy_scene",FIELD)
    if open_file:win.set_meta("show_telegram",true)

static func account(win):
    if win.has_meta(ACCOUNT):return win.get_meta(ACCOUNT)
    if win.has_meta("ledger_blocked"):win.remove_meta("ledger_blocked")
    var ledger=preload("ledger.gd").new()
    var args=OS.get_cmdline_user_args()
    var file:=SAVE
    if "--audit" in args or "--story-test" in args or "--career-test" in args or "--front-test" in args or "--missions-test" in args:
        file=QA+"check_%d_%d.json"%[OS.get_process_id(),Time.get_unix_time_from_system()]
        if "--career-test" in args or "--front-test" in args or "--missions-test" in args:
            for arg in args:
                if arg.begins_with("--qa-id=") and arg.trim_prefix("--qa-id=").is_valid_int():
                    file=QA+"check_"+arg.trim_prefix("--qa-id=")+".json"
    if not OS.has_feature("editor"):
        file=preload("res://showcase/portable.gd").root().path_join(file.trim_prefix("user://"))
    if not ledger.load_profile(file):
        push_error("机库档案 %s · %s"%[ledger._path,ledger.error])
        win.set_meta("ledger_blocked",ledger.error)
    win.set_meta(ACCOUNT,ledger)
    return ledger

static func show_base(tree,page:="home"):
    var win=tree.root
    win.set_meta("base_page",page)
    win.set_meta("bench_deploy_scene",FIELD)
    if page=="fit":
        account(win)
        if not win.has_meta("ledger_blocked"):
            win.set_meta("workshop_origin",win.get_meta("return_to_depot","field" if win.has_meta("campaign_engagement") or win.has_meta("field_draft") else "theater"))
            tree.change_scene_to_file(BAY)
            return
    tree.change_scene_to_file(BASE)

static func drill_company():
    var temp=preload("ledger.gd").new()
    temp.ip=1470
    temp.stock.b8b_r02=2
    var args:=OS.get_cmdline_user_args()
    if "--r04" in args or "--ss11" in args:
        var kit=preload("res://parts/catalog.tres").drill_pair(true)
        temp.fleet[0].slots.weapon_l=kit.weapons.L.part_id
        temp.fleet[0].slots.weapon_r=kit.weapons.R.part_id
        if "--ss11" in args:temp.stock.ss11=1
    return temp

static func free_bench(win):
    var temp=drill_company()
    select_run(win,temp,false)
    win.set_meta("sandbox_from_title",true)
    win.set_meta("workshop_origin","menu")
    win.set_meta("bench_deploy_scene","res://showcase/battle/plotting/station.tscn")
