extends RefCounted
## Strings are substituted at the display boundary. Save data, state labels,
## format arguments and event keys always use their original values.
const INDEX := "res://content/words.json"
const PREFIX := "text/"
const TOKEN := "%[-+0 #]*[0-9]*(?:\\.[0-9]+)?[sdiufgxcXo]"
static var _labels := {}
static var _templates := []
static var _cache := {}
static var _inventory: Array = []
static var _native: Translation
class Captions extends Translation:
    var render:Callable
    func _get_message(key:StringName,_context:StringName)->StringName:
        if not render.is_valid():return &""
        var shown:String=render.call(String(key))
        return StringName(shown) if shown!=String(key) else &""

static func detach():
    if _native==null:return
    TranslationServer.remove_translation(_native)
    _native=null

static func rows() -> Array:
    if not _inventory.is_empty():return _inventory
    var entries = JSON.parse_string(FileAccess.get_file_as_string(INDEX))
    if not (entries is Array):return []
    for r in entries:
        var original:String = r.value
        _inventory.append({"id":PREFIX+original,"group":"游戏文字","section":r.section,
            "label":original,"kind":"text","value":original,
            "hint":"同文共用。保留 %s、%d 等变量及顺序。\n"+"\n".join(r.refs)})
    return _inventory

static func _parts(source:String)->Array:
    var token:=RegEx.new()
    token.compile("%%|"+TOKEN)
    var out:=[]
    for m in token.search_all(source):
        if m.get_string()!="%%":out.append(m.get_string())
    return out

static func check(source:String,value:Variant)->String:
    if not value is String or value.strip_edges().is_empty() or value.length()>4096:
        return "文字不能为空或超过 4096 字"
    if _parts(source)!=_parts(value):return "请保留原文中各个格式变量及顺序"
    return ""

static func _escape(s:String)->String:
    var out:=""
    for c in s.replace("%%","%"):
        if "\\.[]()+*?{}^$|".contains(c):out+="\\"
        out+=c
    return out

static func _template(source:String,translation:String):
    var token:=RegEx.new()
    token.compile("%%|"+TOKEN)
    var pattern:=""
    var start:=0

    for m in token.search_all(source):
        if m.get_string()=="%%":continue

        pattern+=_escape(source.substr(start,m.get_start()-start))
        var type:=m.get_string().right(1)
        pattern+="(.+?)" if type=="s" else "([ ]*[-+]?\\d+(?:\\.\\d+)?)"
        start=m.get_end()
    pattern+=_escape(source.substr(start))
    if start==0:return
    var chunks:=[]
    start=0
    for m in token.search_all(translation):
        if m.get_string()=="%%":continue
        chunks.append(translation.substr(start,m.get_start()-start).replace("%%","%"))
        start=m.get_end()
    chunks.append(translation.substr(start).replace("%%","%"))
    var expr:=RegEx.new()
    if expr.compile("(?s)^"+pattern+"$")==OK:
        _templates.append([expr,chunks])



static func install(changes:Dictionary)->void:
    detach()
    _labels.clear()
    _templates.clear()
    _cache.clear()
    for id in changes:
        if not str(id).begins_with(PREFIX):continue
        var source:=str(id).trim_prefix(PREFIX)
        if check(source,changes[id])!="":continue
        _labels[source]=changes[id]
        if source.contains("%"):_template(source,changes[id])
    if _labels.is_empty():return
    var captions:=Captions.new()
    captions.render=display
    captions.locale=TranslationServer.get_locale()
    for k in _labels:captions.add_message(k,_labels[k])
    _native=captions
    TranslationServer.add_translation(captions)
    # Drop the translation before the engine releases GDScript. This avoids a
    # callback into a destroyed script during shutdown with a modified profile.
    var tree:=Engine.get_main_loop() as SceneTree
    if tree and not tree.root.tree_exiting.is_connected(detach):
        tree.root.tree_exiting.connect(detach,CONNECT_ONE_SHOT)

static func display(s:String)->String:
    if _labels.is_empty() or s.is_empty():return s
    if _labels.has(s):return _labels[s]
    if _cache.has(s):return _cache[s]
    var result:=s
    for tag in _templates:
        var m:RegExMatch=tag[0].search(s)
        if m==null:continue
        result=tag[1][0]
        for i in range(1,tag[1].size()):result+=m.get_string(i)+tag[1][i]
        break
    if result==s:
        # A caption may be assembled out of label, line breaks and dynamic values.
        if s.contains("\n"):
            var lines:=s.split("\n")
            for i in lines.size():lines[i]=display(lines[i])
            result="\n".join(lines)
        else:
            var short:=s.strip_edges()
            if short!=s and _labels.has(short):result=s.replace(short,_labels[short])
            else:
                for key in _labels:
                    if key.length()<2 or key.contains("%") or not s.contains(key):continue
                    if s.begins_with(key) or s.ends_with(key) or key.strip_edges().length()>=3:
                        result=s.replace(key,_labels[key])
                        break
    if _cache.size()>=2048:_cache.clear()
    _cache[s]=result
    return result
