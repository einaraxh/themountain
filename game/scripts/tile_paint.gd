class_name TilePaint
extends RefCounted
## The painted textures of the tiles, images/tiles, as one stack for the shader. They are
## 128 pixels and cover 9 metres, so a pixel is 7 cm on every material, as on the rock of
## the ledge. Made by test-tools/paint_tiles.py; any of them can be painted over by hand.

## The ground comes first: where two kinds meet, the earlier one lies on top.
enum { GRASS, FLOOR, STONE, PATH, SAND, DARK_ROCK, CUT_STONE, TIMBER, SILVER, LOG_END, BARK, NEEDLES, LEAVES, IRON, RED, ROPE, HANGING, PLAIN, CLIMBABLE, LOOSE, BIRCH, HIDE, BONE, STEEL, SNOW }

const FILES: Array[String] = ["grass", "forest_floor", "bare_stone", "path", "sand", "dark_rock", "cut_stone",
		"timber", "silver_wood", "log_end", "bark", "needles", "leaves", "iron", "red_paint", "rope", "hanging", "showroom_floor", "climbable_rock", "loose_rock", "birch_bark", "hide", "bone", "steel", "snow"]
const SIZE := 128
const METRES := 9.0
const PIXEL := METRES / SIZE

static var _all: Texture2DArray
static var _surface: ShaderMaterial


static func all() -> Texture2DArray:
	if _all == null:
		var images: Array[Image] = []
		for file in FILES:
			var image := _picture("res://images/tiles/%s.png" % file)
			image.convert(Image.FORMAT_RGBA8)
			image.generate_mipmaps()
			images.append(image)
		_all = Texture2DArray.new()
		_all.create_from_images(images)
	return _all


## The one material that every tile and structure shares.
static func surface() -> ShaderMaterial:
	if _surface == null:
		_surface = ShaderMaterial.new()
		_surface.shader = preload("res://shaders/tile.gdshader")
		_surface.set_shader_parameter(&"textures", all())
	return _surface


static func water() -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/tile_water.gdshader")
	return paint


## A picture that Godot has not imported yet, because it has just been added, is read as it is.
static func _picture(path: String) -> Image:
	if ResourceLoader.exists(path):
		return (load(path) as Texture2D).get_image()
	return Image.load_from_file(path)
