extends RefCounted

const SLOTS := {&"leg_standard": &"hip", &"leg_heavy": &"hip", &"air_mobility_light": &"utility_rear", &"armor_plate": &"utility_rear"}
const PRICES := {&"leg_standard": 2, &"leg_heavy": 4, &"air_mobility_light": 4, &"armor_plate": 3}
const DESCRIPTIONS := {
	&"leg_standard": "轻量化步行机构，提高地面速度与跳跃高度",
	&"leg_heavy": "重型承力结构，减伤 18%，降低机动性",
	&"air_mobility_light": "空中主动变向，需要供能与负载余量",
	&"armor_plate": "附加防护，减伤 24%，占用后部接口"
}
const PERKS := [
	["超频驱动", "地面速度与加速度提升 18%"],
	["缓冲内衬", "所有受击伤害降低 20%"],
	["循环供能", "每次击毁敌人恢复 8 点耐久"]
]
const CAPACITY := 4
var assembly: Assembly
var bag: Array[StringName] = []
var scrap := 0
var perk := -1
var scan: StringName = &""
var borrowed := false
var reduction := 0.0
var last_message := ""


func _init(source: Assembly) -> void:
	assembly = Blueprint.from_dict(Blueprint.to_dict(source), PartsLibrary.catalog())
	if assembly.root_index() < 0:
		assembly.add_root(PartsLibrary.get_part(&"chassis"))
	if not assembly.parts.any(func(p): return p.data.ranged_weapon != null):
		borrowed = true
		_supply(&"shoulder", &"rifle_shoulder")
	if AssemblyBridge.primary_leg_index(assembly.parts) == -1:
		borrowed = true
		_supply(&"hip", &"leg_standard")


func occupant(socket: StringName) -> int:
	for i in assembly.parts.size():
		var p := assembly.parts[i]
		if p.parent == assembly.root_index() and p.parent_socket == socket:
			return i
	return -1


func _supply(socket: StringName, id: StringName) -> void:
	var index := occupant(socket)
	if index >= 0:
		assembly.remove(index)
	assembly.attach(PartsLibrary.get_part(id), assembly.root_index(), socket)


func apply_to(player) -> void:
	var body := AssemblyBridge.from_assembly(assembly)
	player.apply_body(AssemblyBridge.from_assembly(assembly, AssemblyBridge.hip_ground_lift(body)))
	player.tuning.max_hp = 100.0
	player.tuning.invulnerability_duration = 0.48
	player.tuning.hit_knockback = Vector2(85, 0)
	reduction = 0.20 if perk == 1 else 0.0
	if perk == 0:
		player.tuning.walk_speed *= 1.18
		player.tuning.acceleration *= 1.18
	for part in assembly.parts:
		if part.data.id == &"leg_heavy":
			reduction += 0.18
		if part.data.id == &"armor_plate":
			reduction += 0.24


func collect(kind: int) -> String:
	var item: StringName = [&"armor_plate", &"leg_heavy", &"air_mobility_light", &"leg_standard"][kind]
	if scan != &"":
		item = scan
		scan = &""
	scrap += 2
	if bag.size() >= CAPACITY or bag.has(item):
		scrap += 2
		return "已拆解   +4 零件"
	bag.append(item)
	return "回收  " + PartsLibrary.get_part(item).display_name + "    +2 零件"


func equip(id: StringName, purchase: bool) -> bool:
	last_message = ""
	var socket: StringName = SLOTS[id]
	var old := occupant(socket)
	if old >= 0:
		if assembly.parts[old].data.id == id:
			last_message = "已装备该部件"
			return false
		if not assembly.children(old).is_empty() or assembly.parts[old].tool != null:
			last_message = "原部件含有子件，需在出击前调整"
			return false
	var cost := int(PRICES[id]) if purchase else 0
	if scrap < cost or (not purchase and not bag.has(id)):
		last_message = "回收零件不足"
		return false
	var original := assembly
	assembly = Blueprint.from_dict(Blueprint.to_dict(original), PartsLibrary.catalog())
	_supply(socket, id)
	# 临时供能件与推进器配套，离开任务后还原整备站配置。
	if id == &"air_mobility_light" and occupant(&"bay_power") < 0:
		_supply(&"bay_power", &"power_core")
	if id == &"air_mobility_light":
		var flight := preload("res://scripts/assembly/air_mobility_summary.gd").evaluate(assembly)
		if not flight.active:
			assembly = original
			last_message = flight.reason
			return false
	if occupant(socket) < 0:
		assembly = original
		last_message = "没有兼容接口"
		return false
	scrap -= cost
	if not purchase:
		bag.erase(id)
	if old >= 0:
		var removed := original.parts[old].data.id
		if SLOTS.has(removed) and bag.size() < CAPACITY and not bag.has(removed):
			bag.append(removed)
		else:
			scrap += 1
	last_message = "已安装  " + PartsLibrary.get_part(id).display_name
	return true
