extends RefCounted
## Positions in the original review units, X forward, Y up, +Z machine right.
## A key identifies an installed instance by its incoming socket in this small tree.
const Catalog = preload("res://parts/catalog.tres")
const Leg = preload("res://parts/definitions/leg_definition.gd")
const RIGHT = preload("res://parts/definitions/catalog.gd").PORT
const LEFT = preload("res://parts/definitions/catalog.gd").LEFT_PORT
const WEAPON_SLOTS = [LEFT,RIGHT]
static var PORTS: Dictionary:
	get: return Catalog.ports()
const FORMAT = "assembly-bay3d/1"
const START = {"cab":{"part":"cab","parent":"","socket":"","pitch":0}}
const PLUG = Transform3D.IDENTITY
const FLIP = Transform3D(Basis(Vector3.RIGHT, PI), Vector3.ZERO)
const DATA_DIR = "user://assembly_3d"
var state: Dictionary = START.duplicate(true)
var reinforced := true
var past: Array = []
var future: Array = []

func resolve():
	return Catalog.resolve(state,reinforced)

static func label(kind: String) -> String:
	var part = Catalog.find(kind)
	return part.display_name if part else kind

static func is_weapon(kind: String) -> bool:
	return Catalog.gun(kind) != null

static func leg(kind: String) -> bool:
	return Catalog.find(kind) is Leg

static func side(s: String) -> float:
	return -1.0 if s == "L" else 1.0

static func socket_transform(s: String) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, PI), PORTS[s].p)

static func mount(s: String) -> Transform3D:
	# Parent and child have opposite outward Y normals. Keep local X as key.
	return socket_transform(s) * FLIP * PLUG.affine_inverse()

static func limb(s: String, pitch: int, part: Leg) -> Transform3D:
	var hip := part.hip
	hip.z *= side(s)
	return Transform3D(Basis(Vector3.BACK,deg_to_rad(pitch)),hip)

func matches(kind: String, s: String) -> bool:
	return Catalog.matches(kind,s) and state.has(PORTS[s].parent)

func title(s: String) -> String:
	if not state.has(s): return ""
	if s in WEAPON_SLOTS:return PORTS[s].name+" · "+label(state[s].part)
	return (("左侧 · " if s == "L" else "右侧 · ") if s in ["L","R"] else "") + label(state[s].part)

# Conservative interior volumes. Leave the four feet, mating faces and bearings open.
# Positions are in root space, independent of camera and hoist transforms.
static func balls(s: String, entry: Dictionary) -> Array:
	var def: Leg = Catalog.find(entry.part)
	var xf := mount("bed") * mount(s) * limb(s, entry.pitch, def)
	var samples := []
	for span in [[Vector3.ZERO,def.knee,def.radii.x],[def.knee,def.ankle,def.radii.y],[def.ankle+def.heel,def.ankle+def.toe,def.radii.z]]:
		for i in range(8):
			samples.append([xf * span[0].lerp(span[1],i/7.0),span[2]])
	return samples

static func interference(next: Dictionary) -> Dictionary:
	var solids := [["cab",Catalog.cabin.front_bounds],["cab",Catalog.cabin.rear_bounds],["bed",Catalog.frame.bounds]]
	var previous := []
	for s in ["L","R"]:
		if not next.has(s): continue
		var samples := balls(s,next[s])
		for sample in samples:
			var p: Vector3 = sample[0]
			var r: float = sample[1]
			for solid in solids:
				var q: Vector3 = p.clamp(solid[1].position,solid[1].end)
				if p.distance_to(q) < r-.035:
					return {"why":"与%s干涉" % label(next[solid[0]].part),"at":q}
			for other in previous:
				if p.distance_to(other[0]) < r+other[1]-.035:
					return {"why":"两腿相互干涉","at":p.lerp(other[0],.5)}
		previous = samples
	return {}

func plan(kind: String, s: String, pair: bool, pitch: int) -> Dictionary:
	if not matches(kind,s): return {"why":"接口不匹配"}
	if leg(kind):
		if not Catalog.find(kind).pitch_degrees.has(pitch): return {"why":"角度无效"}
	elif pitch != 0: return {"why":"角度无效"}
	var targets := [s]
	if pair and leg(kind): targets.append("L" if s == "R" else "R")
	var next := state.duplicate(true)
	for key in targets:
		if not matches(kind,key): return {"why":"接口不匹配"}
		if next.has(key):
			return {"why":PORTS[key].name + "已占用", "targets":targets}
		next[key] = {"part":kind, "parent":PORTS[key].parent, "socket":key, "pitch":pitch}
	var result := interference(next)
	result.targets = targets
	if not result.has("why"): result.after = next
	return result

# Shared by drag and click. The current assembly is read-only during a trial.
func replace_plan(kind: String, s: String, pair: bool, pitch: int)->Dictionary:
	if not matches(kind,s):return {"why":"接口不匹配"}
	var slots=[s]
	if pair and leg(kind):slots.append("L" if s=="R" else "R")
	var tmp=new()
	tmp.state=state.duplicate(true)
	var changed=false
	for key in slots:
		if tmp.state.get(key,{}).get("part","")!=kind or tmp.state.get(key,{}).get("pitch",0)!=pitch:
			changed=true
			if tmp.branch(key).size()>1:return {"why":"请先拆下相连部件","targets":slots}
		tmp.state.erase(key)
	if not changed:return {"why":"当前已安装","targets":slots}
	return tmp.plan(kind,s,pair,pitch)

func record(next: Dictionary):
	past.append(state)
	if past.size() > 100: past.pop_front()
	future.clear()
	state = next.duplicate(true)

func step(back: bool) -> bool:
	var source := past if back else future
	if source.is_empty(): return false
	(future if back else past).append(state)
	state = source.pop_back()
	return true

func branch(s: String) -> Array:
	if s == "cab" or not state.has(s): return []
	var keys := [s]
	for k in state:
		if state[k].parent in keys: keys.append(k)
	return keys

func remove(s: String) -> void:
	var keys := branch(s)
	if keys.is_empty(): return
	var next := state.duplicate(true)
	for k in keys: next.erase(k)
	record(next)

func swap_weapons() -> bool:
	if state.get(LEFT,{}).get("part","")==state.get(RIGHT,{}).get("part",""):return false
	var next:=state.duplicate(true)
	for key in WEAPON_SLOTS:
		var opposite:=RIGHT if key==LEFT else LEFT
		if not state.has(opposite):
			next.erase(key)
			continue
		if not matches(state[opposite].part,key):return false
		next[key]=state[opposite].duplicate()
		next[key].socket=key
	record(next)
	return true

func snapshot() -> Dictionary:
	return {"format":FORMAT, "parts":state.duplicate(true),"reinforced":reinforced}

static func validate(doc: Variant) -> Dictionary:
	if not doc is Dictionary or doc.get("format") != FORMAT: return {}
	if not doc.get("reinforced",true) is bool: return {}
	var rows = doc.get("parts")
	if not rows is Dictionary or not rows.get("cab") is Dictionary: return {}
	# JSON parses numeric literals as floats. Validate values before canonicalizing.
	for key in START.cab:
		if rows.cab.get(key) != START.cab[key]: return {}
	var temp := new()
	if rows.cab.has("plate"):
		if not rows.cab.plate is String:return {}
		var armor=Catalog.find(rows.cab.plate)
		if not armor or armor not in [Catalog.original,Catalog.reinforced]+Catalog.extra_armor:return {}
		temp.state.cab.plate=rows.cab.plate
	for s in PORTS:
		if not rows.has(s): continue
		var item = rows[s]
		if not item is Dictionary or not item.get("part") is String: return {}
		if item.get("parent") != PORTS[s].parent or item.get("socket") != s: return {}
		var a = item.get("pitch")
		if not (a is float or a is int) or not is_finite(a) or int(a) != a: return {}
		var result := temp.plan(item.part, s, false, int(a))
		if not result.has("after"): return {}
		temp.state = result.after
	return temp.state if temp.state.size() == rows.size() else {}

static func path(test: bool) -> String:
	# Keep the portable build's profiles next to its executable.
	var folder := ProjectSettings.globalize_path(DATA_DIR).simplify_path()
	if not OS.has_feature("editor"):
		folder = preload("res://showcase/portable.gd").root().path_join("test-config")
	if test and "--weapon-test" in OS.get_cmdline_user_args():return folder.path_join("weapon-check.json")
	return folder.path_join("check.json" if test else "bench01.json")

func save(test: bool) -> bool:
	var dest := path(test)
	var status := DirAccess.make_dir_recursive_absolute(dest.get_base_dir())
	if status != OK:
		push_error("Config directory " + error_string(status))
		return false
	var tmp := dest + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if not f:
		push_error("Config open " + error_string(FileAccess.get_open_error()))
		return false
	f.store_string(JSON.stringify(snapshot(),"  "))
	f.close()
	var doc = JSON.parse_string(FileAccess.get_file_as_string(tmp))
	if validate(doc) != state or doc.get("reinforced") != reinforced:
		push_error("Config verification failed")
		return false
	status = DirAccess.rename_absolute(tmp, dest)
	if status != OK: push_error("Config publish " + error_string(status))
	return status == OK

func restore(test: bool) -> bool:
	var dest := path(test)
	if not FileAccess.file_exists(dest): return false
	var doc = JSON.parse_string(FileAccess.get_file_as_string(dest))
	var next := validate(doc)
	if next.is_empty(): return false
	if not doc.get("reinforced",true) is bool: return false
	reinforced = doc.get("reinforced",true)
	if next != state: record(next)
	return true
