extends Node2D

const HALO = preload("res://art/foundry/halo.png")
const METAL = preload("res://resources/effects/rifle-metal-impact.tres")
const EARTH = preload("res://resources/effects/rifle-terrain-impact.tres")
var fragments: Array[Dictionary] = []
var pulses: Array[Dictionary] = []


func impact(at: Vector2, normal: Vector2, metal: bool) -> void:
	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = METAL if metal else EARTH
	sprite.position = at
	sprite.rotation = normal.angle() - PI
	sprite.centered = false
	sprite.offset = Vector2(-20, -12)
	add_child(sprite)
	sprite.animation_finished.connect(sprite.queue_free)
	sprite.play()
	burst(at, 6, 270.0)


func burst(at: Vector2, count: int, power: float) -> void:
	for i in count:
		var velocity := Vector2.from_angle(randf_range(-PI, 0.0)) * randf_range(0.28, 1.0) * power
		fragments.append({"pos": at, "velocity": velocity, "life": randf_range(0.16, 0.57)})
	if count > 10:
		pulses.append({"pos": at, "life": 0.46})


func _physics_process(delta: float) -> void:
	for i in range(fragments.size() - 1, -1, -1):
		var particle := fragments[i]
		particle.life -= delta
		particle.velocity.y += delta * 830.0
		particle.pos += particle.velocity * delta
		if particle.life <= 0:
			fragments.remove_at(i)
	for i in range(pulses.size() - 1, -1, -1):
		pulses[i].life -= delta
		if pulses[i].life <= 0:
			pulses.remove_at(i)
	queue_redraw()


func _draw() -> void:
	for p in fragments:
		draw_line(p.pos, p.pos - p.velocity * 0.042, Color("ffcf78", minf(1, p.life * 6)), 3)
	for pulse in pulses:
		var strength: float = pulse.life / 0.46
		var radius := lerpf(268.0, 65.0, strength)
		draw_texture_rect(HALO, Rect2(pulse.pos - Vector2.ONE * radius, Vector2.ONE * radius * 2), false, Color("ff8c3a", strength))
		draw_arc(pulse.pos, radius * 0.62, 0.0, TAU, 40, Color("fff3b9", strength * strength), 8 * strength)
