class_name Patterns
extends RefCounted
## Bricks, tiles, planks and plaster, painted pixel by pixel at start-up. Nothing to download.

## How many metres one copy of the picture covers.
const SIZES := {"brick": 0.5, "tile": 0.32, "floor": 1.0, "stone": 1.4, "plank": 0.6, "plaster": 1.7, "carved": 0.24, "checker": 1.0, "marble": 2.0, "mosaic": 0.6, "stripes": 0.5}
const N := 64

static var _made := {}


static func get_texture(kind: String) -> ImageTexture:
	if not _made.has(kind):
		var img := Image.create(N, N, false, Image.FORMAT_RGB8)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(kind)
		var tones := PackedFloat32Array()
		for i in 64:
			tones.append(rng.randf())
		for y in N:
			for x in N:
				var v := clampf(_shade(kind, x, y, tones) + rng.randf_range(-0.018, 0.018), 0.0, 1.0)
				img.set_pixel(x, y, Color(v, v, v))
		img.generate_mipmaps()
		_made[kind] = ImageTexture.create_from_image(img)
	return _made[kind]


static func _shade(kind: String, x: int, y: int, tones: PackedFloat32Array) -> float:
	match kind:
		"brick":  # two across, six up, every other row shifted
			var row := y * 6 / N
			var sx := (x + (N / 4 if row % 2 == 1 else 0)) % N
			if y - row * N / 6 < 1 or sx % (N / 2) < 1:
				return 0.72
			return 0.84 + 0.16 * tones[row * 2 + sx * 2 / N]
		"tile":
			return 0.74 if x < 1 or y < 1 else 0.97
		"floor":  # four tiles, two shades
			if x % (N / 2) < 1 or y % (N / 2) < 1:
				return 0.7
			return 0.96 if (x * 2 / N + y * 2 / N) % 2 == 0 else 0.85
		"stone":  # uneven slabs
			var row := y * 3 / N
			var sx := (x + row * 23) % N
			var cut := 26 + int(tones[row] * 12.0)
			if y - row * N / 3 < 1 or sx < 1 or sx == cut:
				return 0.74
			return 0.86 + 0.13 * tones[8 + row * 2 + int(sx > cut)]
		"checker":
			return 1.0 if (x * 2 / N + y * 2 / N) % 2 == 0 else 0.16
		"marble":
			var vein := absf(sin((x + y * 0.6) * TAU / N + 2.2 * sin(y * TAU / N + tones[3] * 6.0)))
			return (0.72 if x < 1 or y < 1 else 0.97) - 0.13 * pow(1.0 - vein, 6.0)
		"mosaic":
			if x % 8 < 1 or y % 8 < 1:
				return 0.7
			return 0.72 + 0.28 * tones[(x / 8 * 5 + y / 8 * 3) % 64]
		"stripes":
			return 1.0 if x % 32 < 16 else (0.82 if x % 32 > 17 and x % 32 < 30 else 0.7)
		"plank":
			var plank := y * 5 / N
			if y - plank * N / 5 < 1:
				return 0.68
			return 0.86 + 0.09 * tones[plank] + 0.04 * sin(x * TAU / N * 2.0 + tones[plank + 9] * 9.0 + y)
		"carved":  # a lattice, for Newari windows
			return 1.0 if (x + y) % 16 < 5 or (x - y + N) % 16 < 5 else 0.45
	return 0.95 + 0.025 * sin((x + tones[y / 16] * 3.0) * TAU / N) + 0.025 * cos(y * TAU / N * 2.0)
