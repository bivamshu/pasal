class_name Sfx
extends Node
## Plays one-shot sounds and holds loops whose volume follows the simulation.

var _streams: Dictionary[String, AudioStream] = {}
var _loops: Dictionary[String, AudioStreamPlayer] = {}
var _pool: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	for n in ["sizzle", "clink", "put", "coin", "fold", "done", "no", "spoon", "splash", "bell", "knob", "sigh", "step", "chop", "toss", "clang", "cheer", "pool", "shake"]:
		_streams[n] = load("res://assets/sfx/%s.wav" % n)
	for n in ["boil", "foam", "steam", "pour", "street", "fry"]:
		var s := load("res://assets/sfx/%s.wav" % n) as AudioStreamWAV
		s = s.duplicate()
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = int(s.get_length() * s.mix_rate)
		var p := AudioStreamPlayer.new()
		p.stream = s
		p.volume_db = -80.0
		add_child(p)
		_loops[n] = p
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)


## Browsers allow sound only after a click, so loops start with the first button press.
func start() -> void:
	for p: AudioStreamPlayer in _loops.values():
		if not p.playing:
			p.play()


func play(sound: String, volume := 1.0, pitch := 1.0) -> void:
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = _streams[sound]
	p.volume_db = linear_to_db(volume)
	p.pitch_scale = pitch
	p.play()


func loop(sound: String, volume: float, pitch := 1.0) -> void:
	var p := _loops[sound]
	var now := db_to_linear(p.volume_db)
	p.volume_db = linear_to_db(maxf(lerpf(now, volume, 0.18), 0.0001))
	p.pitch_scale = maxf(pitch, 0.05)
