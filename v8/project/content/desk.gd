extends RefCounted
const Words=preload("res://content/words.gd")
const Paths=preload("res://showcase/portable.gd")
const SCREEN="res://content/screen.tscn"
const FILENAME="content-edits.json"
const TABLE="res://content/part_table.gd"
static var defaults:={}
static var loaded:={}
static var _at_boot:={}
static var _retired:={}
static var problem:=""
static var _signature:=""
static var _baseline: Array=[]

static func open(host:Node):
    host.get_tree().change_scene_to_file(SCREEN)

static func location()->String:
    var editor:=OS.has_feature("editor")
    var root:=ProjectSettings.globalize_path("res://../play").simplify_path() if editor else Paths.root()
    if "--audit" in OS.get_cmdline_user_args():
        # Never read a player profile in QA. Give test sessions their own path.
        root=ProjectSettings.globalize_path("res://../logs/arena-r6/content").simplify_path() if editor else root.path_join("content-tests")
        var tag:=str(OS.get_process_id())
        for arg in OS.get_cmdline_user_args():
            if arg.begins_with("--content-id=") and arg.trim_prefix("--content-id=").is_valid_int():tag=arg.trim_prefix("--content-id=")
        return root.path_join("trial-"+tag+".json")
    return root.path_join(FILENAME)

static func _rows()->Array:
    if _baseline.is_empty():
        _baseline=Words.rows().duplicate()
        _baseline.append_array(load(TABLE).rows())
        for row in _baseline:defaults[row.id]=row
    return _baseline

static func _validate(changes:Dictionary,parts:Dictionary)->String:
    for id in changes:
        if not id is String or not defaults.has(id):return "找不到对应项目  "+str(id)
        if id.begins_with(Words.PREFIX):
            var why:=Words.check(defaults[id].value,changes[id])
            if why!="":return why+"  ·  "+defaults[id].label
        else:parts[id]=changes[id]
    return "" if parts.is_empty() else load(TABLE).validate_changes(parts)

static func boot()->void:
    var file:=location()
    if not FileAccess.file_exists(file):return
    _signature=FileAccess.get_sha256(file)
    var parser:=JSON.new()
    if parser.parse(FileAccess.get_file_as_string(file))!=OK or not parser.data is Dictionary or parser.data.get("version",0)!=1 or not parser.data.get("changes") is Dictionary:
        problem="修改文件损坏，已使用原数据。请检查 "+file
        push_warning(problem)
        return
    _rows()
    var changes:Dictionary=parser.data.changes
    # Keep retired keys round-trippable when a later release renames a line or
    # replaces a part. Removed entries never take part in the running game.
    for id in changes.keys():
        if not defaults.has(id):
            _retired[id]=changes[id]
            changes.erase(id)
    var parts:={}
    problem=_validate(changes,parts)
    if problem=="" and not parts.is_empty():problem=load(TABLE).apply(parts)
    if problem!="":
        push_warning("未加载修改。"+problem)
        return
    loaded=changes.duplicate(true)
    _at_boot=loaded.duplicate(true)
    Words.install(loaded)

func rows()->Array:return _rows()
func values()->Dictionary:return loaded.duplicate(true)
func warning()->String:return problem
func leave()->void:
    var tree:=Engine.get_main_loop() as SceneTree
    tree.change_scene_to_file("res://showcase/career/start.tscn")

func save(changes:Dictionary)->String:
    if problem!="":return problem+"。原文件未改动。"
    _rows()
    # A future boot loads the stock resources first. Include a reverted field
    # in the validation pass even if an earlier run had changed it.
    var candidate:=changes.duplicate(true)
    for id in defaults:
        if not id.begins_with(Words.PREFIX) and _at_boot.has(id) and not candidate.has(id):
            candidate[id]=defaults[id].value
    var reason:=_validate(candidate,{})
    if reason!="":return reason
    var dest:=location()
    var current:=FileAccess.get_sha256(dest) if FileAccess.file_exists(dest) else ""
    if current!=_signature:return "磁盘上的修改已变化。请重启游戏，避免覆盖。"
    if DirAccess.make_dir_recursive_absolute(dest.get_base_dir())!=OK:return "无法写入 "+dest.get_base_dir()
    var tmp:=dest+".tmp-"+str(OS.get_process_id())
    var payload:=JSON.stringify({"version":1,"changes":_retired.merged(changes,true)},"  ",true,true)
    var f:=FileAccess.open(tmp,FileAccess.WRITE)
    if not f:return "无法写入 "+dest
    f.store_string(payload)
    f.close()
    if FileAccess.get_file_as_string(tmp)!=payload:return "写入校验失败，未替换原文件"
    if current!="" and DirAccess.copy_absolute(dest,dest+".bak")!=OK:return "无法备份，未替换原文件"
    if DirAccess.rename_absolute(tmp,dest)!=OK:return "无法替换 "+dest
    _signature=FileAccess.get_sha256(dest)
    loaded=changes.duplicate(true)
    return ""
