class_name TexturePaint
extends RefCounted
## Paints the small rock, snow and wood textures in code, a few tones each. They
## hold shades around middle grey that brighten or darken the colour of a surface.
## Replace them with hand-painted ones of any size when there are some.

enum { ROCK, SNOW, WOOD }

const SIZE := 64
## Dark to light. 0.5 leaves the colour as it is.
const TONES: Array[Array] = [
	[Color(0.37, 0.36, 0.37), Color(0.43, 0.43, 0.44), Color(0.49, 0.49, 0.49), Color(0.55, 0.54, 0.52), Color(0.62, 0.60, 0.55)],
	[Color(0.42, 0.45, 0.50), Color(0.47, 0.485, 0.51), Color(0.50, 0.505, 0.51), Color(0.52, 0.52, 0.52)],
	[Color(0.29, 0.27, 0.28), Color(0.40, 0.39, 0.38), Color(0.49, 0.48, 0.47), Color(0.57, 0.56, 0.53), Color(0.66, 0.64, 0.58)],
]

static var _all: Texture2DArray


static func all() -> Texture2DArray:
	if _all == null:
		var images: Array[Image] = [_paint(ROCK), _paint(SNOW), _paint(WOOD)]
		_all = Texture2DArray.new()
		_all.create_from_images(images)
	return _all


static func _paint(kind: int) -> Image:
	var broad := _noise(kind + 1, 0.035, 3)
	var fine := _noise(kind + 11, 0.16, 2)
	var cracks := _noise(kind + 21, 0.028, 1)
	cracks.noise_type = FastNoiseLite.TYPE_CELLULAR
	cracks.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	cracks.cellular_jitter = 0.9
	var image := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			var shade := 0.0
			match kind:
				ROCK:
					# Tilted layers, broken up, with dark cracks between blocks.
					var layers := sin(TAU * (y * 4.0 + x) / SIZE + _tiled(broad, x, y) * 6.0)
					shade = 0.52 + layers * 0.2 + _tiled(fine, x, y) * 0.55 + _tiled(broad, x, y) * 0.35
					if _tiled(cracks, x, y) < -0.93:
						shade -= 0.35
				SNOW:
					shade = 0.62 + _tiled(broad, x, y) * 0.8 + _tiled(fine, x, y) * 0.3
				WOOD:
					# Grain runs along x.
					var bend := _tiled(broad, x, y)
					var grain := sin(TAU * y * 7.0 / SIZE + bend * 7.0)
					shade = 0.55 + grain * 0.24 + _tiled(fine, x * 0.125, y * 2.0, 16.0, SIZE * 2.0) * 0.6
			var tones: Array = TONES[kind]
			image.set_pixel(x, y, tones[clampi(int(shade * tones.size()), 0, tones.size() - 1)])
	image.generate_mipmaps()
	return image


static func _noise(noise_seed: int, frequency: float, octaves: int) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = noise_seed
	noise.frequency = frequency
	noise.fractal_octaves = octaves
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM if octaves > 1 else FastNoiseLite.FRACTAL_NONE
	return noise


## Blends the noise with a shifted copy of itself, so that the edges match up.
static func _tiled(noise: FastNoiseLite, x: float, y: float, wide := float(SIZE), high := float(SIZE)) -> float:
	var across := x / wide
	var down := y / high
	var top := lerpf(noise.get_noise_2d(x, y), noise.get_noise_2d(x - wide, y), across)
	var bottom := lerpf(noise.get_noise_2d(x, y - high), noise.get_noise_2d(x - wide, y - high), across)
	return lerpf(top, bottom, down)
