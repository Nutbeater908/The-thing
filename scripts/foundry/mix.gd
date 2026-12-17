extends Node

const BUS_NAMES := ["FoundryScore", "FoundryAir", "FoundryAction", "FoundryMotor", "FoundryUI"]
const TRACKS := ["idle", "transit", "alert", "warden", "ambience"]
var layers: Array[AudioStreamPlayer] = []
var effects: Dictionary = {}
var state := "idle"


static func ensure_buses() -> void:
	for bus_name in BUS_NAMES:
		if AudioServer.get_bus_index(bus_name) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus_name)


func _ready() -> void:
	ensure_buses()
	for key in TRACKS:
		var track := AudioStreamPlayer.new()
		track.stream = load("res://audio/foundry/" + key + ".ogg")
		track.stream.loop = true
		track.bus = BUS_NAMES[1] if key == "ambience" else BUS_NAMES[0]
		track.volume_db = -65.0
		add_child(track)
		layers.append(track)
		track.play()


func _exit_tree() -> void:
	for source: AudioStreamPlayer in get_children():
		source.stop()


func _process(delta: float) -> void:
	for i in TRACKS.size():
		var target := -62.0
		if state == TRACKS[i]:
			target = -11.0 if i < 2 else -12.5
		elif i == 4:
			target = -23.0
		elif i == 1 and state in ["alert", "warden"]:
			target = -16.0
		layers[i].volume_db = move_toward(layers[i].volume_db, target, delta * 35.0)


func cue(key: String, db := -10.0, pitch := 1.0) -> void:
	if not effects.has(key):
		var sound := AudioStreamPlayer.new()
		sound.stream = load("res://audio/foundry/" + key + ".wav")
		sound.bus = BUS_NAMES[2]
		if key in ["stride", "servo", "launch", "land"]:
			sound.bus = BUS_NAMES[3]
		elif key in ["select", "salvage", "repair", "clear", "loss"]:
			sound.bus = BUS_NAMES[4]
		sound.max_polyphony = 3
		add_child(sound)
		effects[key] = sound
	var effect: AudioStreamPlayer = effects[key]
	effect.volume_db = db
	effect.pitch_scale = pitch
	effect.play()
