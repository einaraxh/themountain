class_name BasinPaint
extends RefCounted
## The small textures for the basin, painted in code: the rock, snow and wood of
## TexturePaint, and three more. Shades around middle grey that brighten or darken the
## colour of a surface. And the materials that use them.

enum { ROCK, SNOW, WOOD, GRASS, PALE, EARTH }

const SIZE := 64

static var _all: Texture2DArray
static var _land: ShaderMaterial
static var _plain := {}


static func all() -> Texture2DArray:
	if _all == null:
		var images: Array[Image] = []
		for kind in 3:
			images.append(TexturePaint._paint(kind))
		for kind: int in [GRASS, PALE, EARTH]:
			images.append(_paint(kind))
		_all = Texture2DArray.new()
		_all.create_from_images(images)
	return _all


static func land() -> ShaderMaterial:
	if _land == null:
		_land = ShaderMaterial.new()
		_land.shader = preload("res://shaders/basin_land.gdshader")
		_land.set_shader_parameter(&"textures", all())
	return _land


static func leaf(sway: float, upright := 1.0) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/basin_leaf.gdshader")
	paint.set_shader_parameter(&"sway", sway)
	paint.set_shader_parameter(&"upright", upright)
	return paint


## For things that move about. The graphics style swaps it for its own version.
static func plain(color: Color, glow := 0.0) -> StandardMaterial3D:
	var key := [color, glow]
	if not _plain.has(key):
		var paint := StandardMaterial3D.new()
		paint.albedo_color = color
		paint.roughness = 1.0
		if glow > 0.0:
			paint.emission_enabled = true
			paint.emission = color
			paint.emission_energy_multiplier = glow
			paint.disable_fog = true
		_plain[key] = paint
	return _plain[key]


static func _paint(kind: int) -> Image:
	var broad := TexturePaint._noise(kind + 31, 0.04, 3)
	var fine := TexturePaint._noise(kind + 41, 0.2, 2)
	var tones: Array[Color] = []
	match kind:
		GRASS: tones = [Color(0.38, 0.40, 0.36), Color(0.45, 0.46, 0.42), Color(0.5, 0.5, 0.48), Color(0.54, 0.54, 0.47), Color(0.6, 0.59, 0.48)]
		PALE: tones = [Color(0.36, 0.33, 0.32), Color(0.45, 0.43, 0.42), Color(0.5, 0.49, 0.48), Color(0.54, 0.53, 0.51), Color(0.58, 0.57, 0.54)]
		EARTH: tones = [Color(0.41, 0.40, 0.40), Color(0.47, 0.46, 0.45), Color(0.51, 0.5, 0.49), Color(0.57, 0.56, 0.53)]
	var image := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = kind
	for y in SIZE:
		for x in SIZE:
			var shade := 0.5
			match kind:
				GRASS:
					shade = 0.5 + TexturePaint._tiled(broad, x, y) * 0.7 + TexturePaint._tiled(fine, x, y) * 0.45 + rng.randf_range(-0.1, 0.1)
				PALE:
					# Level layers with a dark gap under each: something to hold on to.
					var bend := TexturePaint._tiled(broad, x, y) * 7.0
					var layer := fposmod(y + bend, 16.0)
					shade = 0.66 + TexturePaint._tiled(broad, x, y) * 0.35 + TexturePaint._tiled(fine, x, y) * 0.22
					if layer < 1.3 and TexturePaint._tiled(broad, x * 1.7, floorf(y / 16.0) * 23.0) > 0.0:
						shade = 0.05
					elif layer < 3.2:
						shade += 0.22
				EARTH:
					shade = 0.5 + TexturePaint._tiled(broad, x, y) * 0.5 + TexturePaint._tiled(fine, x, y) * 0.6
			image.set_pixel(x, y, tones[clampi(int(shade * tones.size()), 0, tones.size() - 1)])
	image.generate_mipmaps()
	return image
