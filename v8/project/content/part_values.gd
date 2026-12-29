extends RefCounted
## JSON boundary. Never use str_to_var/bytes_to_var on user-supplied input.
static func json_value(v):
    match typeof(v):
        TYPE_OBJECT:
            if v is Resource:
                if "model_id" in v:return v.model_id
                return v.resource_path
            return ""
        TYPE_NIL:return ""
        TYPE_VECTOR2:return [v.x,v.y]
        TYPE_VECTOR3:return [v.x,v.y,v.z]
        TYPE_COLOR:return [v.r,v.g,v.b,v.a]
        TYPE_AABB:return [json_value(v.position),json_value(v.size)]
        TYPE_ARRAY,TYPE_PACKED_VECTOR2_ARRAY,TYPE_PACKED_INT32_ARRAY,TYPE_PACKED_STRING_ARRAY:
            var list:Array=[]
            for item in v:list.append(json_value(item))
            return list
        TYPE_DICTIONARY:
            var result:Dictionary={}
            for key in v:result[str(key)]=json_value(v[key])
            return result
        TYPE_BOOL,TYPE_INT,TYPE_FLOAT,TYPE_STRING:return v
    return str(v)

static func _number(v)->bool:
    return (v is int or v is float) and is_finite(float(v)) and absf(float(v))<=1.e12

static func plain(v,depth:=0)->bool:
    if depth>8:return false
    match typeof(v):
        TYPE_DICTIONARY:
            for k in v:
                if not k is String or not plain(v[k],depth+1):return false
        TYPE_ARRAY:
            for item in v:
                if not plain(item,depth+1):return false
        TYPE_INT,TYPE_FLOAT:return _number(v)
        TYPE_STRING,TYPE_BOOL,TYPE_NIL:return true
        _:return false
    return true

static func _numbers(v,n:int)->bool:
    if not v is Array or v.size()!=n:return false
    for component in v:
        if not _number(component):return false
    return true

static func decode(row:Dictionary,format_id:int,value,old,field:String)->Dictionary:
    if row.kind=="readonly":return {"error":"固定接口、资源引用或标识不可修改"}
    match format_id:
        TYPE_INT,TYPE_FLOAT:
            if not _number(value):return {"error":"请填写有限数值"}
            if format_id==TYPE_INT and floorf(value)!=value:return {"error":"请填写整数"}
            if row.kind=="enum" and (value<0 or value>=row.options.size()):return {"error":"无效选项"}
            if row.has("min") and value<row.min:return {"error":"最小值为 "+str(row.min)}
            if row.has("max") and value>row.max:return {"error":"最大值为 "+str(row.max)}
            if format_id==TYPE_INT:return {"value":int(value)}
            return {"value":float(value)}
        TYPE_BOOL:
            if not value is bool:return {"error":"需要布尔值"}
            return {"value":value}
        TYPE_STRING:
            if not value is String:return {"error":"需要文本"}
            if value.strip_edges()=="" and field in ["label","vehicle_class","title"]:return {"error":"名称不可为空"}
            return {"value":value}
        TYPE_VECTOR2:
            if not _numbers(value,2):return {"error":"需要两个数字 [x, y]"}
            if field=="sensitivity" and minf(value[0],value[1])<=0.:return {"error":"水平、垂直灵敏度须大于零"}
            return {"value":Vector2(value[0],value[1])}
        TYPE_VECTOR3:
            if not _numbers(value,3):return {"error":"需要三个数字 [x, y, z]"}
            if field=="radii" and minf(value[0],minf(value[1],value[2]))<=0.:return {"error":"关节半径须大于零"}
            return {"value":Vector3(value[0],value[1],value[2])}
        TYPE_COLOR:
            if not _numbers(value,4):return {"error":"需要四个通道 [r, g, b, a]"}
            for channel in value:
                if channel<0 or channel>1:return {"error":"颜色通道须在 0 到 1 之间"}
            return {"value":Color(value[0],value[1],value[2],value[3])}
        TYPE_PACKED_VECTOR2_ARRAY:
            if not value is Array:return {"error":"需要坐标点数组"}
            if field=="penetration_mm" and value.is_empty():return {"error":"穿深曲线不可为空"}
            var points:=PackedVector2Array()
            for pair in value:
                if not _numbers(pair,2):return {"error":"每个点均须是两个数字"}
                var point:=Vector2(pair[0],pair[1])
                if field=="penetration_mm" and (point.x<0. or point.y<0. or (not points.is_empty() and point.x<=points[-1].x)):
                    return {"error":"穿深、距离须非负，距离须严格递增"}
                points.append(point)
            if field=="penetration_mm" and points[-1].x<=0.:return {"error":"穿深曲线须覆盖正距离"}
            return {"value":points}
        TYPE_PACKED_INT32_ARRAY:
            if not value is Array:return {"error":"需要整数数组"}
            var ints:=PackedInt32Array()
            for v in value:
                if not _number(v) or v!=floorf(v) or v< -2147483648 or v>2147483647:return {"error":"需要有效的整数"}
                ints.append(int(v))
            if field=="pitch_degrees" and not ints.has(0):return {"error":"须保留 0° 安装角"}
            return {"value":ints}
        TYPE_PACKED_STRING_ARRAY:
            if not value is Array:return {"error":"需要字符串数组"}
            if field in ["patterns","series","trial_patterns"] and old.size()!=value.size():return {"error":"请保持与阵营数量一致"}
            for name in value:
                if not name is String:return {"error":"名称只能使用文本"}
                if field=="patterns" or (field=="trial_patterns" and name!=""):
                    if not "{number}" in name:return {"error":"请保留 {number} 占位符"}
            return {"value":PackedStringArray(value)}
        TYPE_ARRAY:
            if not value is Array or not plain(value):return {"error":"需要有效数组"}
            return {"value":value.duplicate(true)}
        TYPE_DICTIONARY:
            if not value is Dictionary or not plain(value):return {"error":"需要有效字典"}
            if field=="sections":
                var sections:Dictionary={}
                for key in value:
                    if not old.has(key) and not key in ["main","cheek","lower","belly","cooler","sponson","deck","hip","leg","gun","feed","base","LINR","LINL","BULK"]:
                        return {"error":"未知装甲区 "+key}
                    if not _number(value[key]) or value[key]<0 or value[key]>500:return {"error":"厚度须在 0 到 500 mm 之间"}
                    sections[key]=float(value[key])
                return {"value":sections}
            return {"value":value.duplicate(true)}
    return {"error":"暂不支持编辑此类型"}
