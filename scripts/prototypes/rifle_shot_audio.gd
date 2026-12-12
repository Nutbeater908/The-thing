extends AudioStreamPlayer
## Mix accepted shots at their scheduled sample offsets, including overlapping tails.

const SHOT = preload("res://audio/rifle/selected-v1/full_power_heavy_01.wav")
const MIN_QUEUE_SECONDS := 0.052
# The headless mixer reports zero latency and consumes audio in larger blocks.
const NO_LATENCY_INFO_QUEUE_SECONDS := 0.105
const SCHEDULING_MARGIN_SECONDS := 0.006
const FULL_GAIN_DISTANCE := 700.0
const FULL_FADE_DISTANCE := 3300.0
const MAX_FADE_DB := 6.0

@onready var _near_gain_db: float = volume_db

var keep_timeline := false

var _sample := PackedFloat32Array()
var _playback: AudioStreamGeneratorPlayback
var _capacity := 0
var _queue_frames := 0
var _lead_frames := 0
var _write_frame := 0
var _origin_frame := 0
var _start_time := 0.0
var _starts: Array[int] = []


func _ready() -> void:
	# Import this sample as mono PCM so each shot can be mixed at a sample offset.
	assert(SHOT.format == AudioStreamWAV.FORMAT_16_BITS and not SHOT.stereo)
	var bytes := SHOT.data
	_sample.resize(bytes.size() / 2)
	for i in _sample.size():
		_sample[i] = bytes.decode_s16(i * 2) / 32768.0
	var device_latency := AudioServer.get_output_latency()
	var queue_seconds := maxf(MIN_QUEUE_SECONDS, device_latency + 0.016)
	if device_latency <= 0.0:
		queue_seconds = NO_LATENCY_INFO_QUEUE_SECONDS
	_queue_frames = ceili(queue_seconds * SHOT.mix_rate)
	# Leave room to schedule shots whose ideal times belong to the previous physics tick.
	_lead_frames = _queue_frames + ceili((1.0 / Engine.physics_ticks_per_second + SCHEDULING_MARGIN_SECONDS) * SHOT.mix_rate)
	var generator := AudioStreamGenerator.new()
	generator.mix_rate_mode = AudioStreamGenerator.MIX_RATE_CUSTOM
	generator.mix_rate = SHOT.mix_rate
	generator.buffer_length = queue_seconds * 2.0
	stream = generator
	set_process(false)


func update_listener_distance(distance: float) -> void:
	volume_db = _near_gain_db - MAX_FADE_DB * smoothstep(FULL_GAIN_DISTANCE, FULL_FADE_DISTANCE, distance)


func schedule(shot_time: float) -> float:
	var starting := _playback == null
	if starting:
		play()
		_playback = get_stream_playback() as AudioStreamGeneratorPlayback
		_capacity = _playback.get_frames_available()
		_write_frame = 0
		_start_time = shot_time
		_origin_frame = _lead_frames
		set_process(true)
	var start := _origin_frame + roundi((shot_time - _start_time) * SHOT.mix_rate)
	if start < _write_frame:
		# Resync after a stall without changing the spacing of following shots.
		_origin_frame += _write_frame - start
		start = _write_frame
	_starts.append(start)
	if starting:
		_fill_queue()
	var queued := _capacity - _playback.get_frames_available()
	return maxf(0.0, float(start - _write_frame + queued) / SHOT.mix_rate)


func _process(_delta: float) -> void:
	_fill_queue()


func _exit_tree() -> void:
	if _playback != null:
		stop()
		_playback = null


func _fill_queue() -> void:
	var available := _playback.get_frames_available()
	if _starts.is_empty() and not keep_timeline:
		if available == _capacity:
			stop()
			_playback = null
			set_process(false)
		return
	var count := mini(available, _queue_frames - (_capacity - available))
	if count <= 0:
		return
	var block := PackedVector2Array()
	block.resize(count)
	var end_frame := _write_frame + count
	for i in range(_starts.size() - 1, -1, -1):
		var start := _starts[i]
		var voice_end := start + _sample.size()
		for frame in range(maxi(_write_frame, start), mini(end_frame, voice_end)):
			var value := _sample[frame - start]
			block[frame - _write_frame] += Vector2(value, value)
		if voice_end <= end_frame:
			_starts.remove_at(i)
	_playback.push_buffer(block)
	_write_frame = end_frame
