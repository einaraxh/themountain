extends Control
## The title of the game, in gold and copper against the snow. A gleam passes over it when
## it has come, and then every now and then, and strikes a spark at the end.

## Seconds between two gleams, and how long one takes.
const BETWEEN := 7.0
const GLEAM := 0.85
## How large "The" is next to "Mountain".
const THE := 0.62
## Outline and the copper sides of the letters.
const INK := Color(0.13, 0.04, 0.07)
const COPPER := Color(0.43, 0.17, 0.08)

var _paints: Array[ShaderMaterial] = []
var _spark := Spark.new()


func _init(size_ := 141) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	var foot := size_ * 1.08
	var end := _add("Mountain", size_, Vector2(0.0, foot))
	# After the M and over the o, with air under it.
	_add("The", roundi(size_ * THE), Vector2(size_ * 0.90, foot - size_ * 0.617))
	var line := Line.new()
	line.reach = end * 0.46
	line.high = size_ * 0.17
	line.position = Vector2(end * 0.5, foot + size_ * 0.40)
	add_child(line)
	custom_minimum_size = Vector2(end, foot + size_ * 0.40)
	# On the shoulder of the last letter.
	_spark.reach = size_ * 0.3
	_spark.position = Vector2(end - size_ * 0.04, foot - size_ * 0.44)
	add_child(_spark)


## `at` is where the word begins on its base line. Gives how wide it is.
func _add(word: String, size_: int, at: Vector2) -> float:
	var letters := Ui.label(word, size_, Color.WHITE)
	var font := letters.get_theme_font(&"font")
	var foot := font.get_ascent(size_)
	var wide := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x
	var origin := at - Vector2(0.0, foot)
	var outline := maxi(roundi(size_ * 0.025), 2)
	var depth := Vector2(0.036, 0.060) * size_
	# Stamp from back to front so the dark outside edge follows the copper side.
	for layer in [1.0, 0.66, 0.33]:
		var side := Ui.label(word, size_, COPPER.darkened(layer * 0.4))
		side.add_theme_color_override(&"font_outline_color", INK)
		side.add_theme_constant_override(&"outline_size", outline)
		side.mouse_filter = MOUSE_FILTER_IGNORE
		side.position = origin + depth * layer
		add_child(side)
	var span := Vector2(foot - size_ * 0.70, foot)
	var rim := Ui.label(word, size_, Color.WHITE)
	rim.add_theme_color_override(&"font_outline_color", INK)
	rim.add_theme_constant_override(&"outline_size", outline)
	rim.material = _paint(span, wide, true)
	rim.mouse_filter = MOUSE_FILTER_IGNORE
	rim.position = origin - Vector2(0.014, 0.022) * size_
	add_child(rim)
	letters.material = _paint(span, wide, false)
	letters.mouse_filter = MOUSE_FILTER_IGNORE
	letters.position = origin
	add_child(letters)
	return wide


func _paint(span: Vector2, wide: float, rim: bool) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/title.gdshader")
	paint.set_shader_parameter(&"span", span)
	paint.set_shader_parameter(&"wide", wide)
	paint.set_shader_parameter(&"rim", rim)
	_paints.append(paint)
	return paint


## Begins with the first gleam, after so many seconds.
func gleam(after := 0.0) -> void:
	create_tween().tween_interval(maxf(after, 0.01)).finished.connect(_go_on)


func _go_on() -> void:
	var tween := create_tween().set_loops()
	tween.tween_method(_glint, 0.0, 1.0, GLEAM).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_property(_spark, ^"bright", 1.0, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_spark, ^"bright", 0.0, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_interval(BETWEEN)


func _glint(share: float) -> void:
	for paint in _paints:
		paint.set_shader_parameter(&"glint", share)


## A star with four points, cut like a stone.
class Spark extends Control:
	var reach := 50.0
	## From 0, where it is not seen, to 1.
	var bright := 0.0:
		set(value):
			bright = value
			queue_redraw()

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if bright <= 0.01:
			return
		draw_set_transform(Vector2.ZERO, (1.0 - bright) * 0.5)
		for i in 4:
			var out := Vector2.UP.rotated(i * PI / 2) * reach * bright * (1.0 if i % 2 == 0 else 0.72)
			var side := out.normalized().rotated(PI / 4) * reach * bright * 0.13
			var other := out.normalized().rotated(-PI / 4) * reach * bright * 0.13
			draw_colored_polygon(PackedVector2Array([Vector2.ZERO, side, out]), Color(1.0, 0.97, 0.85))
			draw_colored_polygon(PackedVector2Array([Vector2.ZERO, out, other]), Color(1.0, 0.80, 0.42))


## The line under the title: three peaks in the middle, and from them a line to either side that
## thins out, with a cut stone on it. Its foot in the middle is where this node is.
class Line extends Control:
	const LIGHT := Color(0.98, 0.58, 0.18)
	const DARK := Color(0.66, 0.13, 0.10)
	## Half its length, and the height of the middle peak.
	var reach := 260.0
	var high := 24.0

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		# The shadow first, then the thing itself.
		draw_set_transform(Vector2(0.0, high * 0.16))
		_all(Color(INK, 0.6), Color(INK, 0.6))
		draw_set_transform(Vector2.ZERO)
		_all(LIGHT, DARK)

	func _all(light: Color, dark: Color) -> void:
		for side: float in [-1.0, 1.0]:
			_peak(side * high * 0.95, high * 0.62, light.lerp(dark, 0.25), dark)
			var from := side * high * 1.85
			var stone := side * (high * 1.85 + reach * 0.16)
			var middle := -high * 0.16
			_cut(PackedVector2Array([Vector2(from, middle - high * 0.075), Vector2(side * reach, middle), Vector2(from, middle + high * 0.075)]), light)
			var r := high * 0.21
			_cut(PackedVector2Array([Vector2(stone - r, middle), Vector2(stone, middle - r), Vector2(stone, middle + r)]), light)
			_cut(PackedVector2Array([Vector2(stone + r, middle), Vector2(stone, middle - r), Vector2(stone, middle + r)]), dark)
		_peak(0.0, high, light, dark)

	## A light side and a dark one.
	func _peak(x: float, tall: float, light: Color, dark: Color) -> void:
		var top := Vector2(x, -tall)
		var foot := Vector2(x + tall * 0.12, 0.0)
		_cut(PackedVector2Array([Vector2(x - tall * 0.72, 0.0), top, foot]), light)
		_cut(PackedVector2Array([foot, top, Vector2(x + tall * 0.72, 0.0)]), dark)

	func _cut(points: PackedVector2Array, color: Color) -> void:
		draw_colored_polygon(points, color)
		points.append(points[0])
		draw_polyline(points, color, 1.0, true)
