extends RefCounted
## Positions in the original review units, X forward, Y up, +Z machine right.
## A key identifies an installed instance by its incoming socket in this small tree.
const LABELS = {"cab":"焊接机舱", "frame":"下挂底架", "foundry":"重型逆关节腿", "reverse":"标准逆关节腿"}
const PORTS = {
	"bed":{"parent":"cab", "name":"底架座", "family":"bed.1", "p":Vector3(.1825,-.622,0)},
	"L":{"parent":"bed", "name":"左髋", "family":"saddle.02", "p":Vector3(-.2925,-.406,-1.096)},
	"R":{"parent":"bed", "name":"右髋", "family":"saddle.02", "p":Vector3(-.2925,-.406,1.096)}
}
const INLET = {"frame":"bed.1","foundry":"saddle.02","reverse":"saddle.02"}
const ANGLES = [0, -24, -110]
const FORMAT = "assembly-bay3d/1"
const START = {"cab":{"part":"cab","parent":"","socket":"","pitch":0}}
const PLUG = Transform3D.IDENTITY
const FLIP = Transform3D(Basis(Vector3.RIGHT, PI), Vector3.ZERO)
const DATA_DIR = "user://assembly_3d"
var state: Dictionary = START.duplicate(true)
var past: Array = []
var future: Array = []

static func leg(kind: String) -> bool:
	return kind in ["foundry","reverse"]

static func side(s: String) -> float:
	return -1.0 if s == "L" else 1.0

static func hip(s: String) -> Vector3:
	return Vector3(.062,-.562,side(s)*.72)

static func socket_transform(s: String) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, PI), PORTS[s].p)

static func mount(s: String) -> Transform3D:
	# Parent and child have opposite outward Y normals. Keep local X as key.
	return socket_transform(s) * FLIP * PLUG.affine_inverse()

static func limb(s: String, pitch: int) -> Transform3D:
	return Transform3D(Basis(Vector3.BACK,deg_to_rad(pitch)),hip(s))

func matches(kind: String, s: String) -> bool:
	return PORTS.has(s) and state.has(PORTS[s].parent) and INLET.get(kind) == PORTS[s].family

func title(s: String) -> String:
	if not state.has(s): return ""
	return (("左侧 · " if s == "L" else "右侧 · ") if s in ["L","R"] else "") + LABELS[state[s].part]

# Conservative interior volumes. Leave the four feet, mating faces and bearings open.
# Positions are in root space, independent of camera and hoist transforms.
static func balls(s: String, entry: Dictionary) -> Array:
	var xf := mount("bed") * mount(s) * limb(s, entry.pitch)
	var knee := Vector3(-1.396,-1.125,0) if entry.part == "foundry" else Vector3(-1.554,-1.288,0)
	var ankle := Vector3(-.207,-4.215,0)
	var samples := []
	for span in [[Vector3.ZERO,knee,.39],[knee,ankle,.35],[ankle+Vector3(-.72,-.4,0),ankle+Vector3(1.53,-.4,0),.29]]:
		for i in range(8):
			samples.append([xf * span[0].lerp(span[1],i/7.0),span[2]])
	return samples

static func interference(next: Dictionary) -> Dictionary:
	var solids := [
		["cab",Vector3(.06,1.05,0),Vector3(2.61,1.19,1.48)],
		["cab",Vector3(-1.59,1.12,0),Vector3(.96,1.04,1.94)],
		["bed",Vector3(.12,-.806,0),Vector3(1.52,.17,1.28)]
	]
	var previous := []
	for s in ["L","R"]:
		if not next.has(s): continue
		var samples := balls(s,next[s])
		for sample in samples:
			var p: Vector3 = sample[0]
			var r: float = sample[1]
			for solid in solids:
				var q: Vector3 = p.clamp(solid[1]-solid[2], solid[1]+solid[2])
				if p.distance_to(q) < r-.035:
					return {"why":"与%s干涉" % LABELS[next[solid[0]].part],"at":q}
			for other in previous:
				if p.distance_to(other[0]) < r+other[1]-.035:
					return {"why":"两腿相互干涉","at":p.lerp(other[0],.5)}
		previous = samples
	return {}

func plan(kind: String, s: String, pair: bool, pitch: int) -> Dictionary:
	if not matches(kind,s): return {"why":"接口不匹配"}
	if pitch not in ANGLES or (kind == "frame" and pitch != 0): return {"why":"角度无效"}
	var targets := [s]
	if pair and leg(kind): targets.append("L" if s == "R" else "R")
	var next := state.duplicate(true)
	for key in targets:
		if next.has(key):
			return {"why":PORTS[key].name + "已占用", "targets":targets}
		next[key] = {"part":kind, "parent":PORTS[key].parent, "socket":key, "pitch":pitch}
	var result := interference(next)
	result.targets = targets
	if not result.has("why"): result.after = next
	return result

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

func snapshot() -> Dictionary:
	return {"format":FORMAT, "parts":state.duplicate(true)}

static func validate(doc: Variant) -> Dictionary:
	if not doc is Dictionary or doc.get("format") != FORMAT: return {}
	var rows = doc.get("parts")
	if not rows is Dictionary or not rows.get("cab") is Dictionary: return {}
	# JSON parses numeric literals as floats. Validate values before canonicalizing.
	for key in START.cab:
		if rows.cab.get(key) != START.cab[key]: return {}
	var temp := new()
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
	var folder := ProjectSettings.globalize_path(DATA_DIR).simplify_path()
	return folder.path_join("check.json" if test else "bench01.json")

func save(test: bool) -> bool:
	var dest := path(test)
	DirAccess.make_dir_recursive_absolute(dest.get_base_dir())
	var tmp := dest + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if not f: return false
	f.store_string(JSON.stringify(snapshot(),"  "))
	f.close()
	if validate(JSON.parse_string(FileAccess.get_file_as_string(tmp))) != state: return false
	return DirAccess.rename_absolute(tmp, dest) == OK

func restore(test: bool) -> bool:
	var dest := path(test)
	if not FileAccess.file_exists(dest): return false
	var next := validate(JSON.parse_string(FileAccess.get_file_as_string(dest)))
	if next.is_empty(): return false
	if next != state: record(next)
	return true
