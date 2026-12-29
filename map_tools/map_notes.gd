@tool
class_name MapNotes
extends Node2D
## What is written and drawn over a picture of a map from above (MapPicture): a grid in metres, a
## line along every ledge in the colour of its kind, and the name and height of every platform.

const GRID := 10
const NUMBERS := 20
## Metres between the places that are looked at to find room for a name.
const LOOK := 1.0
const LEDGE := 3.5
const INK := Color(1.0, 0.98, 0.92)
const EDGE := Color(0.05, 0.06, 0.09, 0.9)
## Higher platforms are lighter by this much for each metre.
const LIGHTER := 0.0028
const LIGHTEST := 0.3
const BOLD := preload("res://fonts/AlegreyaSans-Bold.ttf")
const TITLE := 44
const NUMBER := 30
## From what is easy to read down to what fits on a small rock.
const SIZES: Array[int] = [42, 32, 24]

## Without them there are only the ledges, and lighter colours for what is high.
var has_words := true

var _map: PlatformMap
var _picture: MapPicture
var _title := ""
## Each with "text", "small", "at" and "size", in pixels.
var _words: Array[Dictionary] = []


func _init(map: PlatformMap = null, picture: MapPicture = null, title := "") -> void:
	_map = map
	_picture = picture
	_title = title


func _ready() -> void:
	_find_words()
	# With textures and trees there is enough to see.
	if _map.stage < 3:
		_lighten()


## Lays light over the map, more of it the higher a platform is. The light is drawn by itself first,
## where a higher platform covers a lower one, and then added to the picture.
func _lighten() -> void:
	var apart := SubViewport.new()
	apart.size = _picture.size
	apart.disable_3d = true
	apart.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var sheet := Node2D.new()
	sheet.draw.connect(func() -> void:
		sheet.draw_rect(Rect2(Vector2.ZERO, _picture.size), Color.BLACK)
		var all := _solid()
		all.reverse()
		for one: MapPlatform in all:
			var around := PackedVector2Array()
			for p in one.outline():
				around.append(_picture.on_picture(p))
			var light := clampf(one.top * LIGHTER, 0.0, LIGHTEST)
			sheet.draw_colored_polygon(around, Color(light, light, light * 0.9)))
	apart.add_child(sheet)
	add_child(apart)
	var shown := TextureRect.new()
	shown.texture = apart.get_texture()
	shown.show_behind_parent = true
	var adds := CanvasItemMaterial.new()
	adds.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	shown.material = adds
	add_child(shown)


## The highest first.
func _solid() -> Array[MapPlatform]:
	var all := _map.platforms().filter(func(one: MapPlatform) -> bool: return one.solid)
	all.sort_custom(func(a: MapPlatform, b: MapPlatform) -> bool: return a.top > b.top)
	return all


## Every platform gets its words where it has the most room: as far as can be from its own edges
## and from what stands on it.
func _find_words() -> void:
	var all := _solid()
	var box := _picture.shows
	var wide := floori(box.size.x / LOOK)
	var high := floori(box.size.y / LOOK)
	var whose := PackedInt32Array()
	whose.resize(wide * high)
	for y in high:
		for x in wide:
			var p := box.position + (Vector2(x, y) + Vector2.ONE * 0.5) * LOOK
			whose[y * wide + x] = all.find_custom(func(one: MapPlatform) -> bool: return one.height_at(p.x, p.y) > -INF)
	# How many places it is to something else, from two sides and then from the other two.
	var room := PackedInt32Array()
	room.resize(whose.size())
	for turn in 2:
		for i in whose.size():
			var k := i if turn == 0 else whose.size() - 1 - i
			var x := k % wide
			var y := floori(float(k) / wide)
			var by := -1 if turn == 0 else 1
			var least := 0
			if x > 0 and y > 0 and x < wide - 1 and y < high - 1 and whose[k] == whose[k + by] and whose[k] == whose[k + by * wide]:
				least = mini(room[k + by], room[k + by * wide]) + 1
			room[k] = least if turn == 0 else mini(room[k], least)
	var best := PackedInt32Array()
	best.resize(all.size())
	best.fill(-1)
	for i in whose.size():
		if whose[i] >= 0 and (best[whose[i]] < 0 or room[i] > room[best[whose[i]]]):
			best[whose[i]] = i
	var order := range(all.size()).filter(func(n: int) -> bool: return best[n] >= 0)
	order.sort_custom(func(a: int, b: int) -> bool: return room[best[a]] > room[best[b]])
	for n: int in order:
		var at := box.position + (Vector2(best[n] % wide, floori(float(best[n]) / wide)) + Vector2.ONE * 0.5) * LOOK
		_place(String(all[n].name).capitalize(), _height_of(all[n]), _picture.on_picture(at))


func _height_of(one: MapPlatform) -> String:
	var high := String.num(one.top, 1).trim_suffix(".0")
	return "%s to %s m" % [String.num(one.rise.low, 1).trim_suffix(".0"), high] if one.rise else high + " m"


## The name with the height under it, or else in small, or only the height.
func _place(title: String, height: String, at: Vector2) -> void:
	for tries: Array in SIZES.map(func(tall: int) -> Array: return [title, height, tall]) + [["", height, SIZES[-1]]]:
		var its := BOLD.get_string_size(tries[0], HORIZONTAL_ALIGNMENT_LEFT, -1, tries[2])
		its.x = maxf(its.x, BOLD.get_string_size(height, HORIZONTAL_ALIGNMENT_LEFT, -1, tries[2]).x)
		its.y = BOLD.get_height(tries[2]) * (2.0 if tries[0] else 1.0)
		var box := Rect2(at - its / 2.0, its)
		if not _words.any(func(other: Dictionary) -> bool: return other.box.grow(4.0).intersects(box)):
			_words.append({"title": tries[0], "height": height, "size": tries[2], "box": box})
			return


func _draw() -> void:
	# Seas and lakes can go on past the end of the map.
	var corner := _picture.on_picture(_picture.shows.position)
	var end := _picture.on_picture(_picture.shows.end)
	var all := Vector2(_picture.size)
	for rim: Rect2 in [Rect2(0, 0, all.x, corner.y), Rect2(0, end.y, all.x, all.y - end.y), Rect2(0, 0, corner.x, all.y), Rect2(end.x, 0, all.x - end.x, all.y)]:
		draw_rect(rim, MapPicture.BACKGROUND)
	if has_words:
		_draw_grid()
	var slopes := _map.slopes()
	for ledge in slopes.ledges() if _map.is_smoothed() else _map.ledges():
		var line := PackedVector2Array()
		for p in ledge.points:
			line.append(_picture.on_picture(Vector2(p.x, p.z)))
		draw_polyline(line, EDGE, LEDGE + 2.5, true)
		draw_polyline(line, MapHeights.RANGES[ledge.category].get("rope", Color.WHITE), LEDGE, true)
	if not has_words:
		return
	for word in _words:
		var y: float = word.box.position.y + BOLD.get_ascent(word.size)
		for text: String in [word.title, word.height]:
			if text:
				_write(text, Vector2(word.box.get_center().x, y), word.size)
				y += BOLD.get_height(word.size)
	_draw_key()


## `at` is the middle of its line.
func _write(text: String, at: Vector2, tall: int, color := INK) -> void:
	at.x -= BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall).x / 2.0
	draw_string_outline(BOLD, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, 7, EDGE)
	draw_string(BOLD, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, color)


func _draw_grid() -> void:
	var box := _picture.shows
	var corner := _picture.on_picture(box.position)
	var end := _picture.on_picture(box.end)
	for x in range(ceili(box.position.x / GRID) * GRID, floori(box.end.x) + 1, GRID):
		var at := _picture.on_picture(Vector2(x, 0.0)).x
		draw_line(Vector2(at, corner.y), Vector2(at, end.y), Color(INK, 0.22 if x % NUMBERS == 0 else 0.1), 1.0)
		if x % NUMBERS == 0:
			_write(str(x), Vector2(at, end.y + 34.0), NUMBER)
	for z in range(ceili(box.position.y / GRID) * GRID, floori(box.end.y) + 1, GRID):
		var at := _picture.on_picture(Vector2(0.0, z)).y
		draw_line(Vector2(corner.x, at), Vector2(end.x, at), Color(INK, 0.22 if z % NUMBERS == 0 else 0.1), 1.0)
		if z % NUMBERS == 0:
			_write(str(z), Vector2(corner.x - 40.0, at + 10.0), NUMBER)


## Below the map: a scale, and what the colours of the ledges mean. Above it: what it is.
func _draw_key() -> void:
	var box := _picture.shows
	var y := _picture.size.y - 22.0
	var x := float(MapPicture.MARGIN)
	draw_line(Vector2(x, y - 9.0), Vector2(x + 20.0 * _picture.scaled, y - 9.0), INK, 5.0)
	x += 20.0 * _picture.scaled + 14.0
	x = _write_on("20 m", x, y) + 40.0
	var used := {}
	for ledge in _map.slopes().ledges() if _map.is_smoothed() else _map.ledges():
		used[ledge.category] = true
	for n in MapHeights.RANGES.size():
		if used.has(n):
			draw_line(Vector2(x, y - 9.0), Vector2(x + 44.0, y - 9.0), MapHeights.RANGES[n].get("rope", Color.WHITE), 8.0)
			x = _write_on(MapHeights.RANGES[n].title, x + 54.0, y) + 40.0
	_write_on("%s, %d x %d m. X to the right, Z down, in metres" % [_title.replace("_", " ").capitalize(), roundi(box.size.x), roundi(box.size.y)], MapPicture.MARGIN, 66.0, TITLE)


func _write_on(text: String, x: float, y: float, tall := NUMBER) -> float:
	draw_string(BOLD, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, INK)
	return x + BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall).x
