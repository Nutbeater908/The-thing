extends RefCounted
## Dedicated new-format file. Never accesses legacy .save files.
const PATH := "user://workstation_configs_v1.json"
const COUNT := 6

static func read_slots(path: String = PATH) -> Dictionary:
	if not FileAccess.file_exists(path): return {"ok":true,"slots":{}}
	var file := FileAccess.open(path,FileAccess.READ)
	if file == null: return {"ok":false,"error":"无法读取配置文件"}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary or parsed.get("version") != 1 or not parsed.get("slots") is Dictionary:
		return {"ok":false,"error":"配置文件格式错误，未覆盖原文件"}
	return {"ok":true,"slots":parsed.slots}

static func save_slots(slots: Dictionary, path: String = PATH) -> Error:
	var staged := path + ".tmp"
	var file := FileAccess.open(staged,FileAccess.WRITE)
	if file == null: return FileAccess.get_open_error()
	file.store_string(JSON.stringify({"version":1,"slots":slots},"\t"))
	file.flush()
	var err := file.get_error()
	file.close()
	if err != OK: return err
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(staged),ProjectSettings.globalize_path(path))

static func decode(config: Dictionary, library: Dictionary) -> Dictionary:
	var bp: Variant = config.get("blueprint")
	if not bp is Dictionary or bp.get("v") != 1 or not bp.get("parts") is Array:
		return {"ok":false,"error":"蓝图版本或格式无效"}
	var assembly := Assembly.new()
	for entry in bp.parts:
		if not entry is Dictionary: return {"ok":false,"error":"部件记录无效"}
		var data: PartData = library.get(StringName(str(entry.get("id",""))))
		var position: Variant = entry.get("pos")
		if data == null or not position is Array or position.size() != 2:
			return {"ok":false,"error":"部件不存在或位置无效"}
		if not (position[0] is float or position[0] is int) or not (position[1] is float or position[1] is int):
			return {"ok":false,"error":"坐标类型无效"}
		var pos := Vector2(float(position[0]),float(position[1]))
		if not is_finite(pos.x) or not is_finite(pos.y): return {"ok":false,"error":"坐标无效"}
		var parent := int(entry.get("parent",-1))
		var rot := int(entry.get("rot",0))
		var attached := assembly.add_root(data,pos) if parent < 0 else assembly.attach(data,parent,StringName(str(entry.get("socket",""))),rot)
		if not attached: return {"ok":false,"error":"蓝图接口连接无效，未替换当前配置"}
		var placed = assembly.parts.back()
		placed.position = pos
		placed.rotation = rot
		placed.hp = float(entry.get("hp",data.max_hp))
		var tool_id := str(entry.get("tool",""))
		if not tool_id.is_empty():
			var tool: PartData = library.get(StringName(tool_id))
			if tool == null or not assembly.bind_tool(assembly.parts.size()-1,tool):
				return {"ok":false,"error":"工具连接无效"}
	assembly.palette.restore(bp.get("paint"))
	return {"ok":true,"assembly":assembly}
