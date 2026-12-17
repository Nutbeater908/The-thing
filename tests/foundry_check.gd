extends SceneTree

var errors := 0
var room


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	if not ok:
		errors += 1
		printerr("FAILED ", label)
	else:
		print("PASS ", label)


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	var screen = load("res://scenes/assembly/assembly_workstation.tscn").instantiate()
	screen.configuration_path = "res://foundry-test-only.json"
	root.add_child(screen)
	current_scene = screen
	await frames(8)
	check(screen.get_node("StationAmbience").playing, "workstation score plays")
	var initial := Blueprint.to_dict(screen.current_assembly())
	screen.get_node("%Deploy").pressed.emit()
	room = current_scene
	await frames(4)
	check(room.mode == "briefing" and room.loadout.borrowed, "deploy from empty station")
	check(not screen.get_node("StationAmbience").playing, "station score stops on deployment")
	room.hud.key(KEY_ENTER)
	await frames(24)
	check(room.player.is_on_floor(), "spawn grounded")
	room.menu("pause")
	var time: float = room.elapsed
	await frames(10)
	check(room.elapsed == time, "pause freezes world")
	room.choose("resume")
	room.player.set_walk_intent(1.0)
	await frames(37)
	room.player.set_walk_intent(0.0)
	await frames(10)
	var unit = room.units.get_child(0)
	for i in 19:
		await physics_frame
		room.player.facing = 1.0
		room.player._update_mounted_aim(unit.position)
		room.combat.fire()
		if unit.dead:
			break
	check(unit.dead and room.kills == 1, "real muzzle hit destroys unit")
	await frames(6)
	room.player.position = Vector2(unit.position.x, 0)
	room.player._gait._has_hip = false
	room.interact()
	check(room.loadout.bag.size() == 1 and room.loadout.scrap == 2, "recover wreck")
	room.menu("bag")
	room.choose("equip", &"armor_plate")
	check(room.loadout.reduction > 0.2, "field refit")
	room.combat.rounds = 0
	room.combat.reserve = 0
	room.combat.reload()
	room.combat.advance(5.0)
	check(room.combat.rounds > 0, "emergency supply")
	room.player.position = Vector2(3770, 0)
	room.player._gait._has_hip = false
	room.interact()
	room.choose("scan", &"leg_heavy")
	check(room.loadout.scan == &"leg_heavy", "sample selection")
	room.units.get_child(1).damage(100)
	await frames(4)
	check(not room.district.gates.has(0), "sector unlock")
	room.player.position = Vector2(3400, 0)
	room.player._gait._has_hip = false
	room.interact()
	room.choose("equip", &"leg_heavy")
	check(room.player.tuning.walk_speed < 810, "heavy leg installed")
	room.player.position = Vector2(16100, 0)
	room.player._gait._has_hip = false
	await frames(4)
	room.interact()
	room.player.hp = 45
	room.choose("repair")
	check(room.player.hp == 85 and room.loadout.scrap == 2, "shop repair")
	room.choose("exchange")
	room.choose("buy", &"leg_standard")
	check(room.loadout.scrap == 0 and room.player.tuning.walk_speed > 810, "purchased and installed")
	room.choose("resume")
	room.loadout.scrap = 4
	room.menu("exchange")
	room.choose("buy", &"air_mobility_light")
	check(room.player.air_control_enabled and room.loadout.scrap == 0, "powered module activates and charges once")
	room.choose("resume")
	room.player.position = Vector2(17100, 0)
	room.player._gait._has_hip = false
	room.interact()
	room.choose("perk", 2)
	check(room.loadout.perk == 2, "perk active")
	room.player.position = Vector2(18100, 0)
	room.player._gait._has_hip = false
	await frames(55)
	room.player.position = Vector2(27700, 0)
	room.player._gait._has_hip = false
	await frames(38)
	for u in room.units.get_children():
		if not u.dead:
			u.damage(1000.0)
	await frames(5)
	room.player.position = Vector2(30400, 0)
	room.player._gait._has_hip = false
	room.interact()
	check(room.mode == "clear", "extract")
	room.choose("restart")
	await frames(12)
	room = current_scene
	check(room.mode == "briefing" and room.kills == 0 and room.loadout.scrap == 0, "retry resets run")
	room.choose("start")
	room.player.take_hit(200.0, Vector2.ZERO)
	check(room.mode == "loss", "death")
	room.choose("return")
	await create_timer(0.6).timeout
	check(current_scene == screen and Blueprint.to_dict(screen.current_assembly()) == initial, "station retained")
	check(screen.get_node("StationAmbience").playing, "workstation score resumes")
	screen.queue_free()
	await create_timer(0.4).timeout
	print("FOUNDRY_CHECK errors=", errors)
	quit(errors)
