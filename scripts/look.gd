class_name Look
extends Node
## Different graphics styles for the same game, picked in the settings. F4 goes to
## the next one. To add a style, copy an entry in LOOKS and change its numbers.

## What each entry can set; anything left out keeps the value from here.
const PLAIN := {
	"title": "", "about": "",
	"picture": "", # Shown in the settings: images/looks/<picture>.jpg.
	"hidden": false, # Left out of the settings and skipped by F4, but kept.
	"surface": "", # "retro", "baked", "storybook", or empty for the normal materials.
	"settings": {}, # Values for that surface shader.
	"lines": 0, # Height of the picture in pixels. 0 is as sharp as the window.
	"soft": false, # Blow a small picture up smoothly instead of in blocks.
	"screen": {}, # Values for the last step over the whole picture.
	"ink": false,
	"real_shadows": true, # Off: a round spot under the dwarf instead.
	"sun": 1.0, "lamps": 1.0, "ambient": 1.0, "fog": 1.0, # 2 brings the fog twice as near.
	"haze": 2300.0, # Where the valley has melted into the sky, in metres.
}

## The first one is the default.
const LOOKS: Array[Dictionary] = [
	{"title": "Painted, hard pixels", "picture": "painted_hard", "about": "A sharp picture with small, blocky textures. Light is painted into the rock.",
		"surface": "baked", "settings": {"textured": true, "grain": 0.22, "grain_size": 0.1, "underside": 0.45},
		"real_shadows": false, "lamps": 1.6, "haze": 2100.0},
	{"title": "Clean low-poly", "picture": "clean", "about": "Sharp facets, plain colours, soft shadows."},
	{"title": "Painted, soft pixels", "picture": "painted_soft", "about": "The same, but the textures are smoothed out.",
		"surface": "baked", "settings": {"textured": true, "soft_pixels": true, "underside": 0.45},
		"real_shadows": false, "lamps": 1.6, "haze": 2100.0},
	{"title": "PlayStation 1", "picture": "ps1", "about": "Few, large pixels. Corners wobble, rock is grainy, colours are dotted.",
		"surface": "retro", "settings": {"snap_lines": 240.0, "grain": 0.55, "grain_size": 0.22},
		"lines": 240, "screen": {"steps": 31.0, "dots": 1.0, "saturation": 0.9, "contrast": 1.08},
		"real_shadows": false, "lamps": 3.0, "ambient": 1.4, "fog": 1.6, "haze": 1500.0},
	{"title": "PlayStation 1, painted light", "picture": "ps1_painted", "about": "Light and shadow are baked into the rock. Figures get one tint from where they stand.",
		"surface": "baked", "settings": {"snap_lines": 240.0, "grain": 0.5, "grain_size": 0.22},
		"lines": 240, "screen": {"steps": 31.0, "dots": 1.0, "contrast": 1.05},
		"real_shadows": false, "lamps": 1.6, "ambient": 1.0, "fog": 1.3, "haze": 1800.0},
	{"title": "Nintendo 64", "hidden": true, "about": "Rounded, softly blended shapes, a slightly blurry picture and thick fog.",
		"surface": "retro", "settings": {"roundness": 1.0, "color_blend": 0.65, "grain": 0.1, "grain_size": 0.9},
		"lines": 300, "soft": true, "screen": {"blur": 0.45, "saturation": 1.3, "tint": Color(1.03, 1.0, 0.96)},
		"real_shadows": false, "lamps": 3.0, "ambient": 1.4, "fog": 1.8, "haze": 1400.0},
	{"title": "Storybook", "hidden": true, "about": "Flat colours with pen lines around shapes, like a comic.",
		"surface": "storybook", "ink": true, "screen": {"saturation": 1.2}, "sun": 0.72, "ambient": 1.3},
	{"title": "Sixteen colours", "hidden": true, "about": "An old home computer: sixteen fixed colours, mixed with dots.",
		"lines": 300, "screen": {"palette": true, "contrast": 1.12, "saturation": 1.2}, "fog": 1.3},
]

const PALETTE: Array[Color] = [
	Color("0d0b1a"), Color("6e1f2a"), Color("34406b"), Color("4f6396"), Color("7189bd"), Color("9db4d8"),
	Color("cbdaec"), Color("f7f8f5"), Color("2b4a4a"), Color("3f9aa3"), Color("35502f"), Color("5a3524"),
	Color("96603a"), Color("d99a3c"), Color("ffd97a"), Color("c0352b")]

const SAVE := "user://settings.cfg"

## Kept between scenes, and on disk by choose().
static var current := _remembered()
static var _running: Look

## The place is dressed and any light has been baked.
signal dressed

var player: Player

var _look := PLAIN
var _shaders := {"retro": preload("res://shaders/retro.gdshader"), "baked": preload("res://shaders/baked.gdshader"),
		"storybook": preload("res://shaders/storybook.gdshader")}
## Normal material -> its version in this look.
var _dressed := {}
var _fogless := {}
var _baker: LightBaker
## Moving things and the tint they have now.
var _tints := {}
var _tint_wait := 0.0

var _screen := ColorRect.new()
var _screen_material := ShaderMaterial.new()
var _ink := MeshInstance3D.new()
var _spot := MeshInstance3D.new()

@onready var _stage := get_parent() as Node3D
@onready var _smoothing := get_viewport().msaa_3d


static func choose(index: int) -> void:
	current = index
	var file := ConfigFile.new()
	file.load(SAVE)
	file.set_value("graphics", "style", title())
	file.save(SAVE)
	if _running:
		_running.apply()


## Saved by name, so that the list can be reordered.
static func _remembered() -> int:
	var file := ConfigFile.new()
	if file.load(SAVE) == OK:
		for i in LOOKS.size():
			if LOOKS[i].title == file.get_value("graphics", "style", ""):
				return i
	return 0


## The look of the place being played, or null in the start menu.
static func running() -> Look:
	return _running


func _ready() -> void:
	_running = self
	process_mode = PROCESS_MODE_ALWAYS # The settings change it while the game is paused.
	var layer := CanvasLayer.new()
	layer.layer = -1 # Above the game, below the HUD.
	add_child(layer)
	_screen_material.shader = preload("res://shaders/screen.gdshader")
	_screen.material = _screen_material
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_screen)

	_ink.mesh = QuadMesh.new()
	var pen := ShaderMaterial.new()
	pen.shader = preload("res://shaders/ink.gdshader")
	pen.render_priority = 100
	_ink.material_override = pen
	_ink.extra_cull_margin = 16000.0

	var sheet := PlaneMesh.new()
	sheet.size = Vector2.ONE * 1.25
	_spot.mesh = sheet
	var shade := RopeMesh.material(Color(0.05, 0.07, 0.15, 0.7), true)
	var fade := GradientTexture2D.new()
	fade.gradient = Gradient.new()
	fade.gradient.colors = [Color.WHITE, Color(1, 1, 1, 0)]
	fade.gradient.offsets = [0.35, 1.0]
	fade.fill = GradientTexture2D.FILL_RADIAL
	fade.fill_from = Vector2(0.5, 0.5)
	fade.fill_to = Vector2(1.0, 0.5)
	shade.albedo_texture = fade
	_spot.material_override = shade
	_spot.top_level = true
	_spot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for part: MeshInstance3D in [_ink, _spot]:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.set_meta(&"no_look", true)
		add_child(part)

	get_tree().node_added.connect(_on_node_added)
	apply()


func _exit_tree() -> void:
	if _running == self:
		_running = null
	# The window outlives this place, so leave it as it was.
	get_viewport().scaling_3d_scale = 1.0
	get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	get_viewport().msaa_3d = _smoothing


func next() -> void:
	var index := (current + 1) % LOOKS.size()
	while LOOKS[index].get("hidden", false):
		index = (index + 1) % LOOKS.size()
	choose(index)


static func title() -> String:
	return LOOKS[current].title


func apply() -> void:
	_look = PLAIN.merged(LOOKS[current], true)
	_dressed.clear()
	_tints.clear()
	_baker = null
	get_tree().call_group(&"moving_lights", &"fit_look", is_painted())
	_apply_screen()
	_apply_light()
	if _look.surface == "baked":
		_bake_and_dress()
	else:
		_dress_all()
		dressed.emit.call_deferred()
	_ink.visible = _look.ink


## Whether light is painted into everything, so that normal lights do nothing.
func is_painted() -> bool:
	return _look.surface == "baked"


func _dress_all() -> void:
	for node: Node in _stage.find_children("*", "GeometryInstance3D", true, false):
		_dress(node)


## The rock needs a moment after arriving or rebuilding before rays can find it.
func _bake_and_dress() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	if is_inside_tree() and _look.surface == "baked" and _baker == null:
		_baker = LightBaker.new(_stage, player, _look.lamps)
		_dress_all()
		dressed.emit()


## After rock was rebuilt.
func refresh() -> void:
	if _look.surface == "baked":
		apply()


# --- Surfaces ----------------------------------------------------------------------

func _on_node_added(node: Node) -> void:
	# A moment later, when whoever made it has finished setting it up.
	if _look.surface and node is GeometryInstance3D:
		_dress_later.call_deferred(node.get_instance_id())


func _dress_later(id: int) -> void:
	var node := instance_from_id(id) as GeometryInstance3D
	if node and node.is_inside_tree():
		_dress(node)


## Swaps the material for one that fits the look, or puts the normal one back.
func _dress(node: GeometryInstance3D) -> void:
	if node is CPUParticles3D or node.has_meta(&"no_look"):
		return
	if node.has_meta(&"normal_material"):
		node.material_override = node.get_meta(&"normal_material")
		node.remove_meta(&"normal_material")
	if node.has_meta(&"normal_mesh"):
		# A rebuild may have replaced the baked mesh already; then keep the new one.
		if node.mesh == node.get_meta(&"baked_mesh"):
			node.mesh = node.get_meta(&"normal_mesh")
		node.remove_meta(&"normal_mesh")
	if _look.surface.is_empty() or (_look.surface == "baked" and _baker == null):
		return
	var plain := _material_of(node)
	# See-through and glowing helpers, such as outlines, stay readable as they are.
	if plain == null or plain.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED \
			or plain.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		return
	node.set_meta(&"normal_material", node.material_override)
	node.material_override = _version_of(plain)
	if _baker == null:
		return
	if plain.vertex_color_use_as_albedo and node is MeshInstance3D:
		node.set_meta(&"normal_mesh", node.mesh)
		node.mesh = _baker.bake(node, "%s/%s" % [_stage.scene_file_path, _stage.get_path_to(node)])
		node.set_meta(&"baked_mesh", node.mesh)
	else:
		_tint(node, _baker.tint_at(_figure_of(node).global_position + Vector3.UP * 0.3))


## Parts of one figure share a tint, so it is looked up for the figure as a whole.
func _figure_of(node: Node3D) -> Node3D:
	var up: Node = node
	while up and up != _stage:
		if up is PhysicsBody3D or up is Son:
			return up
		up = up.get_parent()
	return node


func _tint(node: GeometryInstance3D, light: Vector3) -> void:
	node.set_instance_shader_parameter(&"tint", light)


## A few times a second, moving figures take on the light of where they are now.
func _follow_figures(delta: float) -> void:
	_tint_wait -= delta
	if _baker == null or _tint_wait > 0.0:
		return
	_tint_wait = 0.07
	var figures: Array[Node3D] = [player, player.son]
	for enemy: Node3D in get_tree().get_nodes_in_group(&"enemies"):
		figures.append(enemy)
	# Other things that move about, such as heavy cargo and the mine cart.
	for thing: Node3D in get_tree().get_nodes_in_group(&"figures"):
		figures.append(thing)
	var kept := {}
	for figure in figures:
		var goal := _baker.tint_at(figure.global_position + Vector3.UP * float(figure.get_meta(&"light_height", 0.3)))
		var now: Vector3 = _tints.get(figure, goal)
		kept[figure] = now.lerp(goal, 0.3)
		for part: GeometryInstance3D in figure.find_children("*", "GeometryInstance3D", true, false):
			if part.material_override is ShaderMaterial and not part.has_meta(&"normal_mesh"):
				_tint(part, kept[figure])
				part.set_instance_shader_parameter(&"figure", true)
	_tints = kept


func _material_of(node: GeometryInstance3D) -> StandardMaterial3D:
	if node.material_override:
		return node.material_override as StandardMaterial3D
	if node is MeshInstance3D and node.mesh and node.mesh.get_surface_count() > 0:
		return node.get_active_material(0) as StandardMaterial3D
	return node.get(&"material") as StandardMaterial3D


func _version_of(plain: StandardMaterial3D) -> ShaderMaterial:
	if not _dressed.has(plain):
		var version := ShaderMaterial.new()
		version.shader = _without_fog(_shaders[_look.surface]) if plain.disable_fog else _shaders[_look.surface]
		version.set_shader_parameter(&"color", plain.albedo_color)
		version.set_shader_parameter(&"faceted", plain.vertex_color_use_as_albedo)
		if plain.emission_enabled:
			version.set_shader_parameter(&"glow", plain.emission)
			version.set_shader_parameter(&"glow_energy", plain.emission_energy_multiplier)
		for key: String in _look.settings:
			version.set_shader_parameter(key, _look.settings[key])
		if _look.settings.get("textured", false):
			version.set_shader_parameter(&"textures", TexturePaint.all())
		_dressed[plain] = version
	return _dressed[plain]


## Lanterns and eyes shine through the fog. That can only be set in the shader itself.
func _without_fog(shader: Shader) -> Shader:
	if not _fogless.has(shader):
		var copy := Shader.new()
		copy.code = shader.code.replace("render_mode ", "render_mode fog_disabled, ")
		_fogless[shader] = copy
	return _fogless[shader]


# --- Light, fog and picture -----------------------------------------------------------

func _apply_light() -> void:
	for light: Light3D in _stage.find_children("*", "Light3D", true, false):
		if not light.has_meta(&"normal"):
			light.set_meta(&"normal", [light.light_energy, light.shadow_enabled])
		var before: Array = light.get_meta(&"normal")
		light.light_energy = before[0] * (_look.sun if light is DirectionalLight3D else _look.lamps)
		light.shadow_enabled = before[1] and (_look.real_shadows or _stage.has_meta(&"real_shadows"))
	for world: WorldEnvironment in _stage.find_children("*", "WorldEnvironment", true, false):
		var air := world.environment
		# The environment is shared between visits, so remember what it was at first.
		if not air.has_meta(&"normal"):
			air.set_meta(&"normal", [air.fog_depth_begin, air.fog_depth_end, air.ambient_light_energy, air.ssao_enabled, air.glow_enabled])
		var normal: Array = air.get_meta(&"normal")
		air.fog_depth_begin = normal[0] / _look.fog
		air.fog_depth_end = normal[1] / _look.fog
		air.ambient_light_energy = normal[2] * _look.ambient
		air.ssao_enabled = normal[3] and _look.surface.is_empty() and _look.lines == 0
		air.glow_enabled = normal[4] and not is_painted() # A soft haze does not suit hard pixels.
	for valley: Valley in _stage.find_children("*", "Valley", true, false):
		(valley.material_override as ShaderMaterial).set_shader_parameter(&"haze_distance", _look.haze)


func _apply_screen() -> void:
	var small: bool = _look.lines > 0
	var view := get_viewport()
	view.msaa_3d = Viewport.MSAA_DISABLED if small else _smoothing
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_NEAREST if small and not _look.soft else Viewport.SCALING_3D_MODE_BILINEAR
	_screen.visible = not _look.screen.is_empty()
	for key: String in ["blur", "saturation", "contrast", "tint", "steps", "dots"]:
		_screen_material.set_shader_parameter(key, _look.screen.get(key))
	var colors := PackedVector3Array()
	for color in PALETTE:
		colors.append(Vector3(color.r, color.g, color.b))
	_screen_material.set_shader_parameter(&"palette", colors)
	_screen_material.set_shader_parameter(&"palette_size", colors.size() if _look.screen.get("palette", false) else 0)
	_fit_window()


func _fit_window() -> void:
	var window := Vector2(get_window().size)
	var share := clampf(_look.lines / window.y, 0.1, 1.0) if _look.lines > 0 else 1.0
	if not is_equal_approx(get_viewport().scaling_3d_scale, share):
		get_viewport().scaling_3d_scale = share
	_screen_material.set_shader_parameter(&"picture", (window * share).floor())


func _process(delta: float) -> void:
	_fit_window()
	_follow_figures(delta)
	_spot.visible = false
	if _look.real_shadows or _stage.has_meta(&"real_shadows") or player == null:
		return
	var from := player.get_global_transform_interpolated().origin
	var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 8.0, player.collision_mask, [player.get_rid()])
	var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or player.state == Player.State.CLIMB:
		return
	var height := from.distance_to(hit.position)
	_spot.visible = true
	_spot.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, hit.normal)), hit.position + hit.normal * 0.03)
	_spot.scale = Vector3.ONE * clampf(1.15 - height * 0.12, 0.3, 1.0)


## False while the light of this place is still being worked out.
func is_lit() -> bool:
	return _look.surface != "baked" or _baker != null


## New colours for whoever moves about, where the light changes with the hour.
func relight(fill: Color, sun: Color, sun_energy: float) -> void:
	if _baker:
		_baker.relight(fill, sun, sun_energy)
