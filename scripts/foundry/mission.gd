extends Node2D

const Loadout = preload("res://scripts/foundry/loadout.gd")
const Combat = preload("res://scripts/foundry/combat.gd")
const Sentinel = preload("res://scripts/foundry/sentinel.gd")
const Map = preload("res://scripts/foundry/district.gd")
const Mixer = preload("res://scripts/foundry/mix.gd")
const Display = preload("res://scripts/foundry/hud.gd")
const Particles = preload("res://scripts/foundry/particles.gd")

@onready var player = $World/Player
@onready var world: Node2D = $World
@onready var camera: Camera2D = $World/Camera
@onready var district: Map = $World/District
@onready var units: Node2D = $World/Sentinels
@onready var mix: Mixer = $Mix
@onready var hud: Display = $Canvas/HUD
@onready var particles: Particles = $World/Particles
@onready var flash: AnimatedSprite2D = $World/Flash
@onready var shot_audio = $World/Shots

var station: Control
var previous_mode := 0
var loadout: Loadout
var combat: Combat
var mode := "briefing"
var sector := 0
var elapsed := 0.0
var kills := 0
var remaining := 0
var banner_time := 0.0
var message := ""
var message_time := 0.0
var hit_flash := 0.0
var hit_side := 0.0
var hurt_time := 0.0
var shake := 0.0
var nearest: Sentinel
var marker := 0
var active_marker := 0
var boss: Sentinel
var _step := 0.0
var _grounded := false
var _last_thrust := false
var _leaving := false
var _walk_left := false
var _walk_right := false
var _look := false


func enter_from(build: Control) -> void:
	station = build
	previous_mode = build.process_mode
	loadout = Loadout.new(build.current_assembly())
	var tree := build.get_tree()
	build.get_parent().remove_child(build)
	build.process_mode = Node.PROCESS_MODE_DISABLED
	build.hide()
	add_child(build)
	tree.root.add_child(self)
	tree.current_scene = self


func _ready() -> void:
	if loadout == null:
		loadout = Loadout.new(Assembly.new())
	player.position = Vector2(535, -2)
	player.collision_mask |= 4096
	loadout.apply_to(player)
	player.hp = player.max_hp
	player.hurt.connect(_hurt)
	player.died.connect(_defeat)
	camera.position = Vector2(980, -365)
	$Backdrop/Atmosphere.cam = camera
	combat = Combat.new(self)
	particles.draw.connect(combat.draw_threats.bind(particles))
	for entry in Map.ROSTER:
		var unit := Sentinel.new()
		unit.configure(entry, district)
		unit.alerted.connect(_alert)
		unit.fired.connect(combat.incoming)
		unit.destroyed.connect(_destroyed)
		units.add_child(unit)
		if unit.kind == 3:
			boss = unit
	get_window().focus_exited.connect(_lose_focus)
	hud.mission = self
	menu("briefing")


func menu(next: String) -> void:
	mode = next
	var live := mode == "run"
	world.process_mode = Node.PROCESS_MODE_INHERIT if live else Node.PROCESS_MODE_DISABLED
	if not live:
		combat.stop()
		_walk_left = false
		_walk_right = false
		_look = false
		player.set_walk_intent(0.0)
		mix.state = "idle"
	else:
		_walk_left = Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)
		_walk_right = Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)
		player.set_walk_intent(float(_walk_right) - float(_walk_left))
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if live else Input.MOUSE_MODE_VISIBLE
	hud.refresh()


func start() -> void:
	menu("run")
	banner_time = 3.2
	mix.state = "transit"


func _lose_focus() -> void:
	if mode == "run" and not _leaving:
		menu("pause")


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func leave(restart := false) -> void:
	if _leaving:
		return
	_leaving = true
	combat.stop()
	var tree := get_tree()
	if is_instance_valid(station):
		var build := station
		remove_child(build)
		tree.root.add_child(build)
		build.process_mode = previous_mode
		build.show()
		tree.current_scene = build
		build.on_run_finished("已返回整备站  ·  灰炉转运站  /  击毁 %d" % kills)
		if restart:
			build.call_deferred("_open_foundry")
	else:
		tree.change_scene_to_file("res://scenes/foundry/foundry.tscn" if restart else "res://scenes/assembly/assembly_workstation.tscn")
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if _leaving:
		return
	if mode != "run":
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode == KEY_ESCAPE:
				close_menu()
			else:
				hud.key(event.keycode)
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			hud.click(event.position)
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		combat.trigger = event.pressed
		combat.pending = combat.pending or event.pressed
	if not event is InputEventKey or event.echo:
		return
	var code: int = event.physical_keycode
	if code in [KEY_A, KEY_LEFT]:
		_walk_left = event.pressed
	if code in [KEY_D, KEY_RIGHT]:
		_walk_right = event.pressed
	if code == KEY_SHIFT:
		_look = event.pressed
	player.set_walk_intent(float(_walk_right) - float(_walk_left))
	if not event.pressed:
		return
	match code:
		KEY_SPACE:
			if player.request_jump():
				mix.cue("launch")
		KEY_R: combat.reload()
		KEY_E: interact()
		KEY_TAB: menu("bag")
		KEY_ESCAPE: menu("pause")


func close_menu() -> void:
	if mode in ["briefing", "loss", "clear"]:
		leave()
	elif mode in ["exchange", "repair_bag"]:
		menu("shop")
	else:
		menu("run")


func toast(note: String) -> void:
	message = note
	message_time = 2.35


func _hurt() -> void:
	hurt_time = 0.45
	shake = 15.0
	mix.cue("damage", -6.0)


func _defeat() -> void:
	menu("loss")
	mix.cue("loss")


func _alert() -> void:
	mix.cue("alarm", -16)


func _destroyed(unit: Sentinel) -> void:
	kills += 1
	particles.burst(unit.position, 66 if unit.kind == 3 else 30, 760)
	mix.cue("fracture", -6, 0.78 if unit.kind == 3 else randf_range(0.9, 1.09))
	shake = 20.0 if unit.kind == 3 else 7.0
	if loadout.perk == 2:
		player.hp = minf(player.max_hp, player.hp + 8)


func _find_interaction() -> void:
	nearest = null
	marker = 0
	var best := 275.0
	for unit: Sentinel in units.get_children():
		if unit.dead and not unit.salvaged:
			var distance: float = player.position.distance_to(unit.position)
			if distance < best:
				best = distance
				nearest = unit
	for x in district.markers:
		if absf(player.position.x - x) < best:
			best = absf(player.position.x - x)
			marker = x
			nearest = null


func interact() -> void:
	_find_interaction()
	if nearest != null:
		nearest.salvaged = true
		nearest.queue_redraw()
		combat.replenish(combat.capacity)
		toast(loadout.collect(nearest.kind) + "    ·    Tab 改装")
		mix.cue("salvage")
	elif marker != 0:
		active_marker = marker
		match district.markers[marker]:
			"shop": menu("shop")
			"scan": menu("scan")
			"perk": menu("perk")
			"cache":
				combat.replenish(2 * combat.capacity)
				loadout.scrap += 3
				toast("补给完成    +3 零件")
				mix.cue("salvage")
				_use_marker()
			"exit":
				if remaining == 0 and boss.dead:
					menu("clear")
					mix.cue("clear")
				else:
					toast("清除本区剩余威胁后撤离")


func _use_marker() -> void:
	district.markers.erase(active_marker)
	district.queue_redraw()
	active_marker = 0
	marker = 0


func choose(action: String, value: Variant = null) -> void:
	mix.cue("select", -13.0)
	match action:
		"start": start()
		"resume": menu("run")
		"return": leave()
		"restart": leave(true)
		"back": close_menu()
		"shop", "exchange", "repair_bag": menu(action)
		"repair":
			if player.hp >= player.max_hp:
				toast("机体耐久已满")
			elif loadout.scrap < 2:
				toast("需要 2 个零件")
			else:
				loadout.scrap -= 2
				player.hp = minf(player.max_hp, player.hp + 40)
				mix.cue("repair")
				toast("维修完成")
		"equip", "buy":
			if loadout.equip(value, action == "buy"):
				loadout.apply_to(player)
				mix.cue("repair")
				menu("shop" if mode in ["exchange", "repair_bag"] else "run")
			toast(loadout.last_message)
		"scan":
			loadout.scan = value
			toast("下一份残骸优先回收  " + PartsLibrary.get_part(value).display_name)
			_use_marker()
			menu("run")
		"perk":
			loadout.perk = value
			loadout.apply_to(player)
			toast("强化生效  ·  " + Loadout.PERKS[value][0])
			_use_marker()
			menu("run")


func _physics_process(delta: float) -> void:
	if mode != "run" or _leaving:
		return
	elapsed += delta
	var zone := district.sector(player.position.x)
	if zone != sector:
		sector = zone
		banner_time = 2.5
		mix.cue("select")
	combat.advance(delta)
	var danger := false
	remaining = 0
	var target: Vector2 = player.to_global(player._torso_shape.position)
	for unit: Sentinel in units.get_children():
		if unit.sector != sector:
			unit.aware = false
			continue
		unit.advance(delta, target)
		if not unit.dead:
			remaining += 1
			danger = danger or unit.aware
	if remaining == 0 and district.gates.has(sector):
		district.release(sector)
		mix.cue("repair", -10.0, 0.72)
		toast("区域安全   /   闸门已解锁")
	mix.state = "idle" if sector == 3 else "transit"
	if danger:
		mix.state = "warden" if boss.aware else "alert"
	combat.update_threats(delta)
	_find_interaction()
	_movement_audio(delta)


func _movement_audio(delta: float) -> void:
	var grounded: bool = player.is_on_floor()
	if grounded:
		if not _grounded and elapsed > 0.25:
			mix.cue("land", -13)
			particles.burst(player.position + Vector2(46, -10), 8, 160)
		_step += absf(player.get_real_velocity().x) * delta
		if _step > 227:
			_step -= 227
			mix.cue("stride", -16, randf_range(0.92, 1.07))
	var active_thrust := not is_zero_approx(player._air_thrust)
	if active_thrust and not _last_thrust:
		mix.cue("servo")
	_last_thrust = active_thrust
	_grounded = grounded


func _process(delta: float) -> void:
	message_time = maxf(0.0, message_time - delta)
	if mode != "run":
		return
	hit_flash = maxf(0, hit_flash - delta)
	hurt_time = maxf(0, hurt_time - delta)
	banner_time = maxf(0, banner_time - delta)
	shake = maxf(0, shake - delta * 64.0)
	var viewport_size := get_viewport_rect().size
	var ratio := get_viewport().get_mouse_position() / viewport_size - Vector2(0.5, 0.5)
	var lead := ratio.clamp(Vector2(-0.5, -0.5), Vector2(0.5, 0.5)) * Vector2(0.74 if _look else 0.47, 0.19)
	var desired: Vector2 = player.position + Vector2(46, -365) + lead * viewport_size / camera.zoom
	camera.position = camera.position.lerp(desired, 1 - exp(-delta * 8.0))
	camera.position.x = clampf(camera.position.x, 930, 30550)
	camera.offset = Vector2(randf_range(-shake, shake), randf_range(-shake, shake))
	player.modulate = Color(1.19, 1.15, 1.1).lerp(Color(2.5, 0.9, 0.6), hurt_time * 1.8)
