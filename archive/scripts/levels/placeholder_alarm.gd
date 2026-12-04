class_name PlaceholderAlarm
extends AudioStreamPlayer
## TEMPORARY alarm sound: a two-tone beep generated in code (no asset files).
## TODO(D): replace with a real sound from assets/sfx/.

const MIX_RATE: int = 22050

## Length of one of the two tones.
@export_range(0.05, 1.0, 0.01, "suffix:s") var tone_length: float = 0.22
@export var low_frequency: float = 520.0
@export var high_frequency: float = 780.0
## How many low-high pairs to play.
@export_range(1, 20) var repeats: int = 4


func sound() -> void:
	var data := PackedByteArray()
	var samples_per_tone: int = int(MIX_RATE * tone_length)
	data.resize(samples_per_tone * 2 * repeats * 2)
	var offset: int = 0
	for i in repeats:
		for frequency: float in [low_frequency, high_frequency]:
			for n in samples_per_tone:
				# Square wave, quiet.
				var high: bool = fmod(float(n) * frequency / MIX_RATE, 1.0) < 0.5
				data.encode_s16(offset, 3500 if high else -3500)
				offset += 2
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.data = data
	stream = wav
	play()


func _exit_tree() -> void:
	stop()
