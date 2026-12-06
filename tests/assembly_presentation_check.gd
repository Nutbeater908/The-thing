extends SceneTree
const Presentation = preload("res://scripts/ui/part_presentation.gd")
const Inspection = preload("res://scripts/ui/assembly_inspection.gd")
var failures: Array[String] = []
func _initialize() -> void: run.call_deferred()
func check(ok: bool, name: String) -> void:
	if not ok: failures.append(name); printerr("FAIL ", name)
func run() -> void:
	var lib := PartsLibrary.catalog()
	var original: PartData = lib[&"chassis"]
	var part := original.duplicate(true) as PartData
	part.subtype_name = "测试细类"
	part.description = "多行简介\n只用于显示"
	check(Presentation.subtype(part) == "测试细类", "subtype data")
	check(Presentation.details(part).contains(part.description), "description shared")
	check(original.description.is_empty(), "original not mutated")
	var fallback := PartData.new()
	check(Presentation.subtype(fallback) == "机架", "fallback category")
	check(Presentation.introduction(fallback) == "部件简介未配置", "empty description explicit")
	for path in ["res://scenes/ui/components/workstation_list_card.tscn", "res://scenes/ui/components/workstation_grid_card.tscn"]:
		var card = load(path).instantiate()
		root.add_child(card)
		card.setup(part)
		check(card.get_node("%Title").text.contains("测试细类"), "card subtype")
		check(card.get_node("%Description").text == part.description, "card introduction")
		check(card.tooltip_text.contains(part.description), "tooltip matches")
		check(not card.get_node("%SubtypeIcon").visible, "absent icon hidden")
		card.queue_free()
	var a := Assembly.new()
	a.add_root(lib[&"chassis"], Vector2.ZERO)
	a.attach(lib[&"arm_standard"],0,&"shoulder")
	check(a.parts.size() == 2, "arm attached")
	var empty: Dictionary = Inspection.structure(a)
	check(a.bind_tool(1,lib[&"claw_tool"]), "tool bound")
	var bound: Dictionary = Inspection.structure(a)
	check(bound.used == empty.used+1 and bound.tool_used == 1, "bound tool consumes one socket")
	var before: Dictionary = Blueprint.to_dict(a)
	Inspection.structure(a)
	check(before == Blueprint.to_dict(a), "inspection read only")
	var p = a.parts[1]
	p.rotation = 1
	var measured: Dictionary = Inspection.structure(a)
	for pos in [Vector2.ZERO, Vector2(p.data.size.x,0),p.data.size,Vector2(0,p.data.size.y)]:
		var world: Vector2 = p.position + SocketData.rotate_vec(pos,p.rotation)
		check(world.x >= measured.bounds.position.x and world.x <= measured.bounds.end.x and world.y >= measured.bounds.position.y and world.y <= measured.bounds.end.y, "rotated bounds included")
	print("ASSEMBLY_PRESENTATION_CHECK ", "PASS" if failures.is_empty() else "FAIL", failures)
	quit(0 if failures.is_empty() else 1)
