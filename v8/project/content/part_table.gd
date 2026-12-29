extends RefCounted
## The content editor and game share the same resource instances. Only explicitly
## exported values are eligible. External data never selects a file to load.
const Names=preload("part_labels.gd")
const Codec=preload("part_values.gd")
const ROOT:="res://parts/"
const STRUCTURE:=[
    "part_id","model_id","socket_family","cabin_id","rig_key","role","code","family",
    "slot","position","sides","use_welded_atlas","surface_entry","guidance_mode"
]
const POSITIVE:=[
    "acceleration","brake","yaw_speed_deg","yaw_accel_deg","reversal_accel_deg","fine_accel_deg",
    "walk_time","stride_time","side_time","spin_time","minimum_time","hip_limit_deg",
    "b_side_seconds","b_turn_seconds","b_slow_seconds","c_forward_m","c_side_m","c_reach_m",
    "yaw_rate","pitch_rate","recovery_time","impulse_tau","recenter_tau"
]
# Retain the live resources even when an entire scene is unloaded. In particular
# T2 and the HE drum are referenced outside of catalog.tres.
static var _sources:Dictionary={}
static var _index:Dictionary={}
static var _error:=""

static func rows()->Array:
    _ensure_index()
    var out:Array=[]
    for entry in _index.values():
        var row:Dictionary=entry.row.duplicate(true)
        row.value=Codec.json_value(entry.object.get(entry.field))
        out.append(row)
    return out

static func validate_changes(values:Dictionary)->String:
    return _transact(values,false)

static func apply(values:Dictionary)->String:
    return _transact(values,true)

static func _files(path:String,dest:Array[String]):
    # list_directory translates .remap paths back to logical .tres names in PCK.
    for item in ResourceLoader.list_directory(path):
        if item.begins_with("."):continue
        if item.ends_with("/"):
            _files(path+item,dest)
        elif item.get_extension()=="tres":
            dest.append(path+item)

static func _ensure_index():
    if not _index.is_empty() or not _error.is_empty():return
    var files:Array[String]=[]
    _files(ROOT,files)
    files.sort()
    var seen:Dictionary={}
    for path in files:
        var item:=ResourceLoader.load(path)
        if not item:
            _error="部件资源载入失败 "+path
            return
        _sources[path]=item
        _visit(item,path.trim_prefix(ROOT),"",seen)
    if not _sources.has(ROOT+"catalog.tres"):_error="未找到装配目录"

static func _visit(item:Resource,path:String,branch:String,seen:Dictionary):
    if seen.has(item):return
    seen[item]=true
    var group:=Names.group(path)
    var section:=Names.section(item,path)
    var block:=""
    for prop in item.get_property_list():
        if int(prop.usage)&PROPERTY_USAGE_GROUP:
            block="" if prop.name=="Resource" else String(prop.name)
            continue
        if not (int(prop.usage)&PROPERTY_USAGE_SCRIPT_VARIABLE and int(prop.usage)&PROPERTY_USAGE_STORAGE):continue
        var field:=String(prop.name)
        var value=item.get(field)
        var id:=path+"#"+branch+field
        var kind:=_kind(field,prop,value)
        var row:={"id":id,"group":group,"section":section,"label":Names.label(path,field),"kind":kind}
        var note:String=Names.DETAILS.get(field,"")
        if kind=="enum":row.options=Array(String(prop.hint_string).split(","))
        if kind in ["int","number"]:_limits(row,prop,field)
        if kind=="readonly":note="固定接口或资源引用，仅供核对。"
        row.hint=("\n".join(PackedStringArray([block,note])).strip_edges()+"\n"+branch+field+" · "+ROOT+path).strip_edges()
        _index[id]={"row":row,"object":item,"field":field,"type":int(prop.type)}
        # External references have their own path and section. Use stable model
        # IDs for embedded records, so ordering the array never changes an ID.
        if value is Resource:
            _child(value,path,branch+field,seen)
        elif value is Array:
            for i in value.size():
                var child=value[i]
                if child is Resource:
                    var key:String=str(child.model_id) if "model_id" in child else str(i)
                    _child(child,path,branch+field+"["+key+"]",seen)

static func _child(child:Resource,path:String,key:String,seen:Dictionary):
    if child.get_script() and (child.resource_path.is_empty() or child.resource_path.contains("::")):
        _visit(child,path,key+".",seen)

static func _kind(field:String,prop:Dictionary,value)->String:
    if field in STRUCTURE or field.ends_with("_layout") or field.ends_with("_generator"):return "readonly"
    if prop.hint in [PROPERTY_HINT_FILE,PROPERTY_HINT_DIR,PROPERTY_HINT_GLOBAL_FILE,PROPERTY_HINT_GLOBAL_DIR,PROPERTY_HINT_FLAGS]:return "readonly"
    if prop.type==TYPE_INT and prop.hint==PROPERTY_HINT_ENUM and not ":" in prop.hint_string:return "enum"
    match int(prop.type):
        TYPE_BOOL:return "bool"
        TYPE_INT:return "int"
        TYPE_FLOAT:return "number"
        TYPE_STRING:return "text"
        TYPE_DICTIONARY,TYPE_ARRAY:
            return "json" if Codec.plain(value) and prop.hint!=PROPERTY_HINT_ARRAY_TYPE else "readonly"
        TYPE_VECTOR2,TYPE_VECTOR3,TYPE_COLOR,TYPE_PACKED_VECTOR2_ARRAY,TYPE_PACKED_INT32_ARRAY,TYPE_PACKED_STRING_ARRAY:
            return "json"
    return "readonly"

static func _limits(row:Dictionary,prop:Dictionary,field:String):
    if prop.hint==PROPERTY_HINT_RANGE:
        var specs:=String(prop.hint_string).split(",")
        for i in specs.size():specs[i]=specs[i].strip_edges()
        if specs.size()>1:
            if "or_less" not in specs:row.min=float(specs[0])
            if "or_greater" not in specs:row.max=float(specs[1])
        if specs.size()>2 and specs[2].is_valid_float():row.step=float(specs[2])
        for s in specs:
            if s.begins_with("suffix:") and not "（" in row.label:row.label+="（"+s.trim_prefix("suffix:")+"）"
    elif field in POSITIVE:
        row.min=.0001
    elif field in Names.FIELDS:
        row.min=0.
    if row.kind=="int":row.step=1

static func _transact(values:Dictionary,persist:bool)->String:
    if values.is_empty():return ""
    _ensure_index()
    if _error!="":return _error
    var changes:Array=[]
    var touched:Dictionary={}
    for id in values:
        if not (id is String or id is StringName) or not _index.has(id):return "未知参数 "+str(id)
        var e:Dictionary=_index[id]
        var old=e.object.get(e.field)
        var decoded:=Codec.decode(e.row,e.type,values[id],old,e.field)
        if decoded.has("error"):
            return "%s · %s（%s）%s"%[e.row.section,e.row.label,id,decoded.error]
        changes.append([e.object,e.field,old,decoded.value])
        touched[e.object]=e.row.section
    for edit in changes:edit[0].set(edit[1],edit[3])
    var issue:=_check(touched)
    if not persist or issue!="":
        for edit in changes:edit[0].set(edit[1],edit[2])
    return issue

static func _check(touched:Dictionary)->String:
    var issues:PackedStringArray=_sources[ROOT+"catalog.tres"].validate()
    if not issues.is_empty():return "装配目录校验失败　"+" / ".join(issues)
    for obj in touched:
        var prefix:String=touched[obj]+" · "
        if obj.get("display_name") is String and obj.get("display_name").strip_edges()=="":return prefix+"全称不可为空"
        if "c_rate" in obj and obj.transfer*maxf(obj.b_rate,obj.c_rate)>=1.:return prefix+"换脚支撑时间必须短于最短步时"
        if "stationary_rest" in obj and obj.stationary_rest>=obj.stationary_start:return prefix+"跟转停止角须小于起始角"
        if "moving_rest" in obj and obj.moving_rest>=obj.moving_start:return prefix+"移动停止角须小于起始角"
        if "spent_drag_mm" in obj and obj.spent_drag_mm>obj.drag_mm:return prefix+"残余阻力不能高于完好阻力"
        if "shaped_charge" in obj and obj.shaped_charge and obj.high_explosive:return prefix+"破甲射流与高爆范围伤害不可同时启用"
    return ""
