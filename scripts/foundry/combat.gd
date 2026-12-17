extends RefCounted

const State = preload("res://scripts/arena/ranged_shot_state.gd")
const HALO = preload("res://art/foundry/halo.png")
const METAL_SOUND = preload("res://audio/rifle/selected-v1/impact-metal.wav")
const DUST_SOUND = preload("res://audio/rifle/selected-v1/impact-packed-earth.wav")
var mission: Node2D
var player: CharacterBody2D
var weapon: RangedWeaponData
var recoil: State
var rounds: int
var capacity: int
var reserve: int
var reload_time := 0.0
var cooldown := 0.0
var clock := 0.0
var trigger := false
var pending := false
var shots := 0
var hits := 0
var threats: Array[Dictionary] = []


func _init(scene: Node2D) -> void:
	mission = scene
	player = mission.player
	weapon = player._aimed_mount.data.ranged_weapon
	recoil = State.new(weapon)
	# 本关将三份标准供弹量合并为一段机内供给。
	capacity = 3 * weapon.magazine_capacity
	rounds = capacity
	reserve = 3 * capacity
	mission.flash.animation_finished.connect(mission.flash.hide)
	mission.shot_audio.bus = "FoundryAction"


func stop() -> void:
	trigger = false
	pending = false
	mission.shot_audio.keep_timeline = false


func replenish(count: int) -> void:
	reserve = mini(capacity * 5, reserve + count)


func reload() -> void:
	if reload_time > 0.0 or rounds == capacity:
		return
	reload_time = maxf(0.2, weapon.reload_seconds)
	if reserve == 0:
		reload_time += 2.0
		mission.toast("应急供给启动")
	mission.mix.cue("reload")


func _set_pose() -> void:
	player.set_mounted_recoil(deg_to_rad(recoil.pitch_degrees(clock)), recoil.mount_slide(clock))


func advance(delta: float) -> void:
	clock += delta
	_set_pose()
	mission.shot_audio.update_listener_distance(mission.camera.get_screen_center_position().distance_to(player.position))
	if mission.flash.visible:
		mission.flash.global_transform = player.global_transform * player._mounted_muzzle_transform()
	cooldown -= delta
	if reload_time > 0:
		reload_time = maxf(0.0, reload_time - delta)
		if reload_time <= 0.0:
			if reserve == 0:
				reserve = capacity
			var fill := mini(capacity - rounds, reserve)
			reserve -= fill
			rounds += fill
			mission.mix.cue("servo")
		cooldown = 0.0
		pending = false
		return
	var automatic := trigger and weapon.fire_mode == RangedWeaponData.FireMode.FULL_AUTO
	mission.shot_audio.keep_timeline = automatic
	if not automatic and not pending:
		cooldown = maxf(cooldown, 0.0)
		return
	pending = false
	if cooldown <= 0.00001 and rounds > 0:
		fire()
		cooldown += 60.0 / weapon.rounds_per_minute
		if rounds == 0:
			mission.shot_audio.keep_timeline = false
			reload()


func _cast(origin: Vector2, end: Vector2, layers: int) -> Dictionary:
	return mission.get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(origin, end, layers))


func fire() -> void:
	var transform: Transform2D = player.global_transform * player._mounted_muzzle_transform()
	var origin := transform.origin
	mission.flash.global_transform = transform
	mission.flash.show()
	mission.flash.stop()
	mission.flash.play()
	mission.shot_audio.schedule(clock + minf(0.0, cooldown))
	var speed := absf(player.get_real_velocity().x) / maxf(1.0, player.tuning.walk_speed)
	var spread := recoil.spread_degrees(clock, speed, not player.is_on_floor())
	var axis := transform.x.rotated(recoil.sample_spread_radians(spread))
	var result := _cast(player.to_global(player._mounted_pivot()), origin, 256 | 2048)
	if result.is_empty():
		result = _cast(origin, origin + axis * weapon.range_px, 256 | 2048)
	rounds -= 1
	shots += 1
	recoil.record_shot(clock)
	_set_pose()
	if result.is_empty():
		return
	var point: Vector2 = result.position
	var metal: bool = result.collider.has_method("damage")
	mission.particles.impact(point, result.normal, metal)
	var impact := AudioStreamPlayer2D.new()
	impact.stream = METAL_SOUND if metal else DUST_SOUND
	impact.volume_db = -13.0
	impact.bus = "FoundryAction"
	impact.position = point
	impact.max_distance = 1900
	mission.world.add_child(impact)
	impact.finished.connect(impact.queue_free)
	impact.play()
	if metal:
		hits += 1
		mission.hit_flash = 0.12
		result.collider.damage(weapon.damage_at(origin.distance_to(point)))


func incoming(origin: Vector2, direction: Vector2, kind: int) -> void:
	var speed := 1120.0 if kind == 2 else 1350.0
	if kind == 4:
		speed = 1620.0
		mission.shake = 10.0
		mission.mix.cue("land", -8.0, 0.6)
	var offsets := [-0.18, 0.0, 0.18] if kind == 3 else [0.0]
	for angle in offsets:
		threats.append({"pos": origin, "velocity": direction.rotated(angle) * speed, "life": 1.76, "kind": kind})
	mission.mix.cue("pulse", -12.0, 0.75 if kind == 3 else 1.0)


func update_threats(delta: float) -> void:
	for i in range(threats.size() - 1, -1, -1):
		var p := threats[i]
		var end: Vector2 = p.pos + p.velocity * delta
		var hit := _cast(p.pos, end, 256 | 512)
		p.life -= delta
		if not hit.is_empty() or p.life <= 0:
			threats.remove_at(i)
			if not hit.is_empty():
				mission.particles.burst(hit.position, 9, 360)
				if hit.collider == player:
					mission.hit_side = signf(p.pos.x - player.position.x)
					var damage: float = [12, 9, 8, 13, 14][p.kind]
					player.take_hit(damage * (1.0 - mission.loadout.reduction), p.pos)
		else:
			p.pos = end


func draw_threats(canvas: Node2D) -> void:
	for p in threats:
		if p.kind == 4:
			var base: Vector2 = p.pos + Vector2.DOWN * 30
			canvas.draw_line(base, base + Vector2.UP * 72, Color("ff833e"), 20)
			canvas.draw_line(base, base + Vector2.UP * 56, Color("fff4bd"), 11)
		canvas.draw_texture_rect(HALO, Rect2(p.pos - Vector2(80, 80), Vector2(160, 160)), false, Color("ff6433"))
		canvas.draw_line(p.pos, p.pos - p.velocity * 0.056, Color("ff501d"), 14.0)
		canvas.draw_line(p.pos, p.pos - p.velocity * 0.036, Color("fff7b4"), 5.0)
