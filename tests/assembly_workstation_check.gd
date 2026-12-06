extends SceneTree
const Store = preload("res://scripts/ui/workstation_store.gd")
var failures: Array[String] = []
func _initialize() -> void:
	run.call_deferred()
func check(value: bool, label: String) -> void:
	if not value: failures.append(label); printerr("FAIL ",label)
func run() -> void:
	var screen = load("res://scenes/assembly/assembly_workstation.tscn").instantiate()
	screen.configuration_path = "res://isolated-workstation-configs.json"
	root.add_child(screen)
	current_scene = screen
	for i in 8: await process_frame
	var library := PartsLibrary.catalog()
	check(screen.visible_ids.size() == library.size(),"real parts listed")
	var movement_button: Button = screen.get_node("%MovementTrial")
	movement_button.pressed.emit()
	check(current_scene == screen and screen.get_node("%Info").text.contains("先装上机身"),"movement trial explains empty assembly")
	screen.select_part(library[&"chassis"])
	screen.view._on_left(screen.view.size*0.5)
	for i in 3: await process_frame
	check(screen.view.assembly.parts.size() == 1,"place chassis")
	check(screen.dirty(),"dirty after assembly")
	check(screen.view.assembly.attach(library[&"leg_standard"],0,&"hip"),"attach leg")
	check(screen.view.assembly.attach(library[&"power_core"],0,&"bay_power"),"attach power")
	check(screen.view.assembly.attach(library[&"air_mobility_light"],0,&"utility_rear"),"attach thruster")
	screen.view._record("测试装配")
	screen.refresh_board()
	check("空中机动：有效" in screen.get_node("Layout/Middle/Stats/Body/Scroll/Groups/Movement").lines,"air capability actual")
	var initial: Dictionary = Blueprint.to_dict(screen.view.assembly)
	screen.view._pick_up(1)
	check(screen.view.assembly.parts.size() == 3,"pickup removes branch temporarily")
	screen.view.cancel_pending()
	check(Blueprint.to_dict(screen.view.assembly) == initial,"cancel pickup restores exact assembly")
	screen.get_node("%ConfigName").text = "隔离测试配置"
	check(screen.save_slot(0,"隔离测试配置"),"save dedicated file")
	check(not screen.dirty(),"saved clean")
	screen.clear_configuration()
	check(screen.view.assembly.parts.is_empty(),"clear")
	screen.view.undo()
	check(screen.view.assembly.parts.size() == 4,"undo clear")
	screen.view.redo()
	check(screen.view.assembly.parts.is_empty(),"redo clear")
	check(screen.load_slot(0),"reload configuration")
	check(Blueprint.to_dict(screen.view.assembly) == initial,"round trip exact")
	check(screen.save_slot(0,"覆盖验证"),"replace existing file safely")
	var readback: Dictionary = Store.read_slots(screen.configuration_path)
	check(readback.ok and readback.slots["0"].name == "覆盖验证","persisted file readable")
	screen.quick_save()
	check(screen.get_node("%ConfirmAction").visible,"quick save asks before overwrite")
	screen.get_node("%ConfirmAction").hide()
	screen.get_node("%Search").text = "姿态"
	screen.update_library()
	check(screen.visible_ids == [&"air_mobility_light"],"filter actual names")
	screen.get_node("%Search").text = ""
	screen.mode_grid = true
	for c in [2,3,4]:
		screen.get_node("%Grids").columns = c
		screen.update_library()
		for i in 5: await process_frame
		var grid: GridContainer = screen.get_node("%Grids")
		check(grid.size.x <= grid.get_parent().size.x+2,"grid fits "+str(c))
	var bad: Dictionary = Store.decode({"blueprint":{"v":1,"parts":[{"id":"unknown","pos":[0,0]}]}},library)
	check(not bad.ok,"reject unknown part")
	screen.mode_grid = false
	screen.update_library()
	await check_movement_round_trip(screen, movement_button, library[&"leg_heavy"])
	print("ASSEMBLY_WORKSTATION_CHECK ","PASS" if failures.is_empty() else "FAIL",failures)
	quit(0 if failures.is_empty() else 1)


func check_movement_round_trip(screen, button: Button, heavy_leg: PartData) -> void:
	var body: Assembly = screen.current_assembly()
	body.remove(1)
	check(body.attach(heavy_leg, 0, &"hip"), "fit heavy leg before movement trial")
	screen.view._record("试装重装腿")
	var before := Blueprint.to_dict(body)
	var journal_size: int = screen.view.journal.entries.size()
	var saved_signature: String = screen.saved_signature
	check(screen.dirty(), "unsaved build before movement trial")
	button.pressed.emit()
	var trial := current_scene
	check(trial.scene_file_path == "res://scenes/prototypes/movement_range_2d.tscn", "footer button enters existing movement trial")
	if trial == screen:
		return
	check(trial.player._locomotion_part.data == heavy_leg, "movement trial uses equipped heavy leg")
	check(not screen.visible and screen.process_mode == Node.PROCESS_MODE_DISABLED, "original workstation suspended")
	var escape := InputEventKey.new()
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	trial._unhandled_input(escape)
	await process_frame
	check(current_scene == screen and screen.visible, "Escape returns to the same workstation")
	check(screen.view.assembly == body and Blueprint.to_dict(body) == before, "trial preserves installed parts")
	check(screen.view.journal.entries.size() == journal_size, "trial preserves undo history")
	check(screen.saved_signature == saved_signature and screen.dirty(), "trial preserves unsaved state")
