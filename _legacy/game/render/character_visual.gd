class_name PACharacterVisual
extends RefCounted
## Sprite-sheet animator with stable body proportions and a physical foot anchor.
##
## configure(texture) expects six columns and three rows by default:
## row 0: run 0..5; row 1: idle 0..1, rise 2, fall 3, land 4..5;
## row 2: attack 0..3, work 4..5. All source frames face right.
## Attack/work are remaining seconds; attack_duration defaults to 0.32 seconds.
## Landing is a normalized strength, from 1 on impact to 0 after recovery.
## Optional run_phase counts animation frames and can be integrated from speed.
## Dedicated run sheets use movement_distance in world pixels, not elapsed time.
## Eight-column role atlases add two run frames and aim/guard in row 2, cols 6..7.
## Presentation never changes collision, reach, damage, or movement state.

const DEFAULT_SIZE: Vector2 = Vector2(48.0, 48.0)
const SheetCache = preload("res://game/render/character_sheet_cache.gd")
const BAKE_SCHEMA_VERSION: int = 2
const CACHE_STATE_FIELDS: Array[String] = [
	"columns", "rows", "draw_size", "_role", "_cell_size", "_frame_sources", "_frame_bodies",
	"_reference_height", "_reference_center", "_run_reference_height", "_upper_parts", "_upper_scale",
	"motion_columns", "motion_rows", "_motion_sources", "_motion_bodies", "_motion_anchors",
	"_motion_scale", "_motion_row_facing", "_motion_row_edges", "_motion_parts",
	"run_columns", "run_rows", "_run_sources", "_run_bodies", "_run_anchors", "_run_scale", "_run_cycle_distance",
]
const OUTLINE: Color = Color("203039")
const SKIN: Color = Color("d9ad80")
const SKIN_SHADE: Color = Color("a97552")
const LEATHER: Color = Color("795537")
const COPPER: Color = Color("c79c5e")
const STEEL: Color = Color("c8d3c3")

var texture: Texture2D
var columns: int = 6
var rows: int = 3
var draw_size: Vector2 = DEFAULT_SIZE
var _cell_size: Vector2 = Vector2.ZERO
var _role: String = "builder"
var _frame_sources: Array[Rect2] = []
var _frame_bodies: Array[Rect2] = []
var _reference_height: float = 1.0
var _reference_center: float = 0.5
var _run_reference_height: float = 1.0
var _upper_parts: Dictionary = {}
var _upper_scale: float = 1.0
var motion_texture: Texture2D
var motion_columns: int = 8
var motion_rows: int = 3
var _motion_sources: Array[Rect2] = []
var _motion_bodies: Array[Rect2] = []
var _motion_anchors: Array[Vector2] = []
var _motion_scale: float = 1.0
var _motion_row_facing: Array[int] = []
var _motion_row_edges: Array[int] = []
var _motion_parts: Dictionary = {}
var run_texture: Texture2D
var run_columns: int = 6
var run_rows: int = 2
var _run_sources: Array[Rect2] = []
var _run_bodies: Array[Rect2] = []
var _run_anchors: Array[Vector2] = []
var _run_scale: float = 1.0
var _run_cycle_distance: float = 60.0


static func bake_schema_version() -> int:
	return BAKE_SCHEMA_VERSION


func create_cache() -> Resource:
	## Run offline after configure/configure_motion/configure_run. Native ImageTexture
	## resources preserve the exact masks without baking another PNG atlas.
	var result = SheetCache.new()
	var state: Dictionary = {}
	for field: String in CACHE_STATE_FIELDS:
		state[field] = get(field)
	result.data = {"schema_version": BAKE_SCHEMA_VERSION, "role": _role,
		"base": _cache_texture_identity(texture), "motion": _cache_texture_identity(motion_texture), "run": _cache_texture_identity(run_texture),
		"state": state.duplicate(true)}
	return result


static func _cache_texture_identity(atlas: Texture2D) -> Dictionary:
	return {"path": atlas.resource_path, "size": atlas.get_size()} if atlas != null else {"path": "", "size": Vector2.ZERO}


func configure_cached(base: Texture2D, motion: Texture2D, cached: Resource, run_atlas: Texture2D = null) -> bool:
	## The fast path never requests an Image or analyzes alpha. Failure leaves
	## this visual unchanged; the caller knows its role and owns any fallback.
	if not cached is SheetCache:
		return false
	var data: Dictionary = cached.data
	if data.get("schema_version", 0) != BAKE_SCHEMA_VERSION or data.get("role", "") not in ["builder", "sword", "archer"]:
		return false
	if not data.get("base") is Dictionary or not data.get("motion") is Dictionary or not data.get("run") is Dictionary or not data.get("state") is Dictionary:
		return false
	if data["base"] != _cache_texture_identity(base) or data["motion"] != _cache_texture_identity(motion) or data["run"] != _cache_texture_identity(run_atlas):
		return false
	var state: Dictionary = data["state"]
	if not _cache_state_valid(state, base, motion, run_atlas) or state["_role"] != data["role"]:
		return false
	# Assign typed arrays explicitly; ResourceSaver retains their values, while
	# assign() also accepts the untyped arrays of older native-resource writers.
	texture = base
	motion_texture = motion
	run_texture = run_atlas
	columns = int(state["columns"])
	rows = int(state["rows"])
	draw_size = state["draw_size"]
	_role = str(state["_role"])
	_cell_size = state["_cell_size"]
	_frame_sources.assign(state["_frame_sources"])
	_frame_bodies.assign(state["_frame_bodies"])
	_reference_height = float(state["_reference_height"])
	_reference_center = float(state["_reference_center"])
	_run_reference_height = float(state["_run_reference_height"])
	_upper_parts = state["_upper_parts"].duplicate()
	_upper_scale = float(state["_upper_scale"])
	motion_columns = int(state["motion_columns"])
	motion_rows = int(state["motion_rows"])
	_motion_sources.assign(state["_motion_sources"])
	_motion_bodies.assign(state["_motion_bodies"])
	_motion_anchors.assign(state["_motion_anchors"])
	_motion_scale = float(state["_motion_scale"])
	_motion_row_facing.assign(state["_motion_row_facing"])
	_motion_row_edges.assign(state["_motion_row_edges"])
	_motion_parts = state["_motion_parts"].duplicate()
	run_columns = int(state["run_columns"])
	run_rows = int(state["run_rows"])
	_run_sources.assign(state["_run_sources"])
	_run_bodies.assign(state["_run_bodies"])
	_run_anchors.assign(state["_run_anchors"])
	_run_scale = float(state["_run_scale"])
	_run_cycle_distance = float(state["_run_cycle_distance"])
	return true


static func _cache_state_valid(state: Dictionary, base: Texture2D, motion: Texture2D, run_atlas: Texture2D = null) -> bool:
	if base == null:
		return false
	for field: String in CACHE_STATE_FIELDS:
		if not state.has(field):
			return false
	for field: String in ["columns", "rows", "motion_columns", "motion_rows", "run_columns", "run_rows"]:
		if not state[field] is int or int(state[field]) < 1 or int(state[field]) > 64:
			return false
	if not state["draw_size"] is Vector2 or not state["_cell_size"] is Vector2:
		return false
	if not state["draw_size"].is_finite() or state["draw_size"].x <= 0 or state["draw_size"].y <= 0:
		return false
	if state["_cell_size"] != base.get_size() / Vector2(state["columns"], state["rows"]):
		return false
	for field: String in ["_reference_height", "_reference_center", "_run_reference_height", "_upper_scale", "_motion_scale", "_run_scale", "_run_cycle_distance"]:
		if not (state[field] is float or state[field] is int) or not is_finite(float(state[field])) or float(state[field]) <= 0:
			return false
	for field: String in ["_frame_sources", "_frame_bodies", "_motion_sources", "_motion_bodies", "_motion_anchors", "_motion_row_facing", "_motion_row_edges", "_run_sources", "_run_bodies", "_run_anchors"]:
		if not state[field] is Array:
			return false
	var base_count: int = int(state["columns"]) * int(state["rows"])
	if state["_frame_sources"].size() != base_count or state["_frame_bodies"].size() != base_count:
		return false
	for field: String in ["_frame_sources", "_frame_bodies", "_motion_sources", "_motion_bodies", "_run_sources", "_run_bodies"]:
		for value: Variant in state[field]:
			if not value is Rect2 or not value.position.is_finite() or not value.size.is_finite() or value.size.x <= 0 or value.size.y <= 0:
				return false
	for field: String in ["_motion_anchors", "_run_anchors"]:
		for value: Variant in state[field]:
			if not value is Vector2 or not value.is_finite():
				return false
	for value: Variant in state["_motion_row_facing"]:
		if not value is int or value not in [-1, 1]:
			return false
	for value: Variant in state["_motion_row_edges"]:
		if not value is int:
			return false
	if not state["_upper_parts"] is Dictionary or not state["_motion_parts"] is Dictionary:
		return false
	for key: Variant in state["_upper_parts"]:
		var part: Variant = state["_upper_parts"][key]
		if not key is Vector2i or not part is Dictionary or not _cache_texture_valid(part.get("texture")):
			return false
		if not part.get("face") is Vector2 or not part["face"].is_finite() or not part.get("source") is Rect2:
			return false
	if motion == null:
		if not (state["_motion_sources"].is_empty() and state["_motion_bodies"].is_empty() and state["_motion_anchors"].is_empty() and state["_motion_parts"].is_empty()):
			return false
	else:
		var motion_count: int = int(state["motion_columns"]) * int(state["motion_rows"])
		if state["_motion_sources"].size() != motion_count or state["_motion_bodies"].size() != motion_count or state["_motion_anchors"].size() != state["motion_rows"]:
			return false
		if state["_motion_row_facing"].size() != state["motion_rows"] or state["_motion_row_edges"].size() != int(state["motion_rows"]) + 1:
			return false
		if state["_motion_row_edges"][0] != 0 or state["_motion_row_edges"][-1] != motion.get_height():
			return false
		for key: Variant in state["_motion_parts"]:
			var part: Variant = state["_motion_parts"][key]
			if not key is int or int(key) < 0 or int(key) >= motion_count or not part is Dictionary or not _cache_texture_valid(part.get("lower")):
				return false
			if not part.get("split") is int or int(part["split"]) < 0 or int(part["split"]) >= state["_motion_sources"][key].size.y:
				return false
			if state["_role"] == "archer" and not _cache_texture_valid(part.get("upper")):
				return false
	if run_atlas == null:
		return state["_run_sources"].is_empty() and state["_run_bodies"].is_empty() and state["_run_anchors"].is_empty()
	var run_count: int = int(state["run_columns"]) * int(state["run_rows"])
	if state["_run_sources"].size() != run_count or state["_run_bodies"].size() != run_count or state["_run_anchors"].size() != run_count:
		return false
	var atlas_rect: Rect2 = Rect2(Vector2.ZERO, run_atlas.get_size())
	for source: Rect2 in state["_run_sources"]:
		if not atlas_rect.encloses(source):
			return false
	return true


static func _cache_texture_valid(value: Variant) -> bool:
	return value is Texture2D and value.get_width() > 0 and value.get_height() > 0


func configure(atlas: Texture2D, atlas_columns: int = 6, atlas_rows: int = 3, role: String = "builder") -> void:
	texture = atlas
	columns = maxi(1, atlas_columns)
	rows = maxi(1, atlas_rows)
	_role = role
	_cell_size = Vector2.ZERO
	_frame_sources.clear()
	_frame_bodies.clear()
	_upper_parts.clear()
	configure_motion(null)
	configure_run(null)
	if texture == null:
		return
	_cell_size = texture.get_size() / Vector2(columns, rows)
	if _cell_size.x < 1.0 or _cell_size.y < 1.0:
		texture = null
		return
	# Analyze once when loading, never in the render loop. Each grid boundary is
	# rounded independently: a 1774px / 6 sheet must not accumulate a 4px error.
	var image: Image = texture.get_image()
	if image != null and image.is_compressed() and image.decompress() != OK:
		image = null
	for index: int in range(columns * rows):
		var column: int = index % columns
		var row: int = index / columns
		var origin: Vector2i = Vector2i(column * texture.get_width() / columns, row * texture.get_height() / rows)
		var end: Vector2i = Vector2i((column + 1) * texture.get_width() / columns, (row + 1) * texture.get_height() / rows)
		var source: Rect2 = Rect2(Vector2(origin), Vector2(end - origin))
		_frame_sources.append(source)
		_frame_bodies.append(_measure_body(image, source))
	var idle_index: int = mini(columns, _frame_bodies.size() - 1)
	_reference_height = maxf(1.0, _frame_bodies[idle_index].size.y)
	_reference_center = _frame_bodies[idle_index].get_center().x
	var run_heights: Array[float] = []
	for column: int in range(columns):
		run_heights.append(_frame_bodies[column].size.y)
	run_heights.sort()
	_run_reference_height = maxf(1.0, run_heights[run_heights.size() / 2])
	if columns >= 8 and rows >= 3 and _role in ["sword", "archer"] and image != null:
		_prepare_attack_upper(image)


func _prepare_attack_upper(image: Image) -> void:
	# Only the already-painted attack torso is separated. Feet are always
	# complete drawn animation poses; there are no rotating leg pieces.
	_upper_scale = DEFAULT_SIZE.y * 0.82 / _reference_height
	for frame: Vector2i in [Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 2)]:
		var source: Rect2 = _frame_sources[frame.y * columns + frame.x]
		var face: Vector2 = _find_face(image, source)
		if _role == "sword" and frame == Vector2i(2, 2):
			# This painted thrust extends beyond its nominal grid cell. Preserve the
			# blade, then discard the disconnected neighbouring sprite below.
			source.size.x = minf(source.size.x * 1.36, image.get_width() - source.position.x)
		var part: Image = image.get_region(Rect2i(source))
		part.convert(Image.FORMAT_RGBA8)
		var pixels: PackedByteArray = part.get_data()
		var hem: float = face.y + 20.0 / _upper_scale
		for y: int in range(part.get_height()):
			for x: int in range(part.get_width()):
				if y <= hem:
					continue
				var keep_blade: bool = false
				if _role == "sword" and frame == Vector2i(3, 2):
					var start: Vector2 = Vector2(source.size.x * 0.52, source.size.y * 0.66)
					var end: Vector2 = Vector2(source.size.x * 0.99, source.size.y * 0.88)
					keep_blade = _distance_to_segment(Vector2(x, y), start, end) < source.size.x * 0.036
				if not keep_blade:
					pixels[(y * part.get_width() + x) * 4 + 3] = 0
		# The old attack painting can include a neighbour's blade/arrow sliver
		# at a cell edge. Keep only the connected painted actor and its weapon.
		pixels = _largest_alpha_component(pixels, part.get_width(), part.get_height())
		part.set_data(part.get_width(), part.get_height(), false, Image.FORMAT_RGBA8, pixels)
		_upper_parts[frame] = {"texture": ImageTexture.create_from_image(part), "face": face, "source": source, "hem": hem}


func _find_face(image: Image, source: Rect2) -> Vector2:
	# Pick a compact skin highlight near the head; bow wood and the drawing
	# hand must never become the upper-body anchor.
	var candidates: Dictionary = {}
	for y: int in range(floori(source.size.y * 0.10), floori(source.size.y * 0.42)):
		for x: int in range(floori(source.size.x * 0.35), floori(source.size.x * 0.75)):
			var color: Color = image.get_pixel(int(source.position.x) + x, int(source.position.y) + y)
			if color.a > 0.5 and color.r > 0.64 and color.g > 0.39 and color.r > color.g * 1.12 and color.g > color.b * 1.12 and color.r - color.b > 0.18:
				candidates[Vector2i(x, y)] = true
	var expected: Vector2 = source.size * Vector2(0.57, 0.25)
	var best: Vector2 = expected
	var score: float = INF
	while not candidates.is_empty():
		var first: Vector2i = candidates.keys()[0]
		var component: Array[Vector2i] = [first]
		candidates.erase(first)
		var cursor: int = 0
		var total: Vector2 = Vector2.ZERO
		while cursor < component.size():
			var current: Vector2i = component[cursor]
			total += Vector2(current)
			cursor += 1
			for direction: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var next: Vector2i = current + direction
				if candidates.has(next):
					candidates.erase(next)
					component.append(next)
		if component.size() < 10:
			continue
		var center: Vector2 = total / component.size()
		var value: float = center.distance_squared_to(expected) - mini(250, component.size()) * 0.25
		if value < score:
			score = value
			best = center
	return best


static func _distance_to_segment(point: Vector2, start: Vector2, finish: Vector2) -> float:
	var direction: Vector2 = finish - start
	var ratio: float = clampf((point - start).dot(direction) / maxf(0.001, direction.length_squared()), 0.0, 1.0)
	return point.distance_to(start + direction * ratio)


func _largest_alpha_component(pixels: PackedByteArray, width: int, height: int) -> PackedByteArray:
	var visited: PackedByteArray = PackedByteArray()
	visited.resize(width * height)
	visited.fill(0)
	var largest: PackedInt32Array = PackedInt32Array()
	for index: int in range(width * height):
		if visited[index] != 0 or pixels[index * 4 + 3] < 110:
			continue
		var component: PackedInt32Array = PackedInt32Array([index])
		visited[index] = 1
		var cursor: int = 0
		while cursor < component.size():
			var current: int = component[cursor]
			cursor += 1
			var x: int = current % width
			var y: int = current / width
			for dy: int in range(-1, 2):
				for dx: int in range(-1, 2):
					var next_x: int = x + dx
					var next_y: int = y + dy
					if next_x < 0 or next_y < 0 or next_x >= width or next_y >= height:
						continue
					var next: int = next_y * width + next_x
					if visited[next] == 0 and pixels[next * 4 + 3] >= 110:
						visited[next] = 1
						component.append(next)
		if component.size() > largest.size():
			largest = component
	var keep: PackedByteArray = PackedByteArray()
	keep.resize(width * height)
	keep.fill(0)
	for index: int in largest:
		keep[index] = 1
	for index: int in range(width * height):
		if keep[index] == 0:
			pixels[index * 4 + 3] = 0
	return pixels


func _measure_body(image: Image, source: Rect2) -> Rect2:
	var width: int = int(source.size.x)
	var height: int = int(source.size.y)
	var fallback: Rect2 = Rect2(width * 0.36, height * 0.10, width * 0.28, height * 0.82)
	if image == null or image.is_empty():
		return fallback
	# Ignore a flaring cape, a sword tip and stray transparent-edge pixels when
	# finding the body. Hands and weapons must not drag the character sideways.
	var left: int = floori(width * 0.23)
	var right: int = ceili(width * 0.77)
	var minimum_pixels: int = maxi(2, floori(width * 0.035))
	var top: int = height
	var bottom: int = 0
	for y: int in range(height):
		var count: int = 0
		for x: int in range(left, right):
			if image.get_pixel(int(source.position.x) + x, int(source.position.y) + y).a > 0.5:
				count += 1
		if count >= minimum_pixels:
			top = mini(top, y)
			bottom = y + 1
	if bottom <= top:
		return fallback
	bottom = _connected_foot_row(image, source, top + (bottom - top) / 2, left, right, bottom)
	# The median of three waist bands is much less sensitive to a moving arm
	# than the alpha bounding-box centre. Keep the whole frame for rendering.
	var centers: Array[float] = []
	for proportion: float in [0.42, 0.50, 0.58]:
		var y: int = clampi(top + floori((bottom - top) * proportion), 0, height - 1)
		var run_start: int = -1
		var best_start: int = left
		var best_length: int = 0
		for x: int in range(left, right + 1):
			var opaque: bool = x < right and image.get_pixel(int(source.position.x) + x, int(source.position.y) + y).a > 0.5
			if opaque and run_start < 0:
				run_start = x
			elif not opaque and run_start >= 0:
				if x - run_start > best_length:
					best_start = run_start
					best_length = x - run_start
				run_start = -1
		if best_length >= minimum_pixels:
			centers.append(best_start + best_length * 0.5)
	centers.sort()
	var center: float = centers[centers.size() / 2] if not centers.is_empty() else width * 0.5
	return Rect2(center - width * 0.14, top, width * 0.28, bottom - top)


func _connected_foot_row(image: Image, source: Rect2, start_y: int, body_left: int, body_right: int, fallback: int) -> int:
	# Follow the connected lower silhouette from the hips to both boots. A long
	# stride can leave the central analysis strip; detached dust/tool pixels do
	# not become a false floor. Row runs also follow a diagonal shin correctly.
	var previous_left: int = body_left
	var previous_right: int = body_right
	var bottom: int = fallback
	var width: int = int(source.size.x)
	var height: int = int(source.size.y)
	for y: int in range(start_y, height):
		var next_left: int = width
		var next_right: int = -1
		var run_start: int = -1
		for x: int in range(width + 1):
			var opaque: bool = x < width and image.get_pixel(int(source.position.x) + x, int(source.position.y) + y).a > 0.5
			if opaque and run_start < 0:
				run_start = x
			elif not opaque and run_start >= 0:
				if x > previous_left - 2 and run_start < previous_right + 2:
					next_left = mini(next_left, run_start)
					next_right = maxi(next_right, x)
				run_start = -1
		if next_right < 0:
			break
		previous_left = next_left
		previous_right = next_right
		bottom = y + 1
	return bottom


func frame_layout(frame: Vector2i, grounded: bool = true) -> Dictionary:
	## Useful for preview/export tools too: reports the exact region and anchor.
	if not has_atlas():
		return {}
	var safe_frame: Vector2i = Vector2i(clampi(frame.x, 0, columns - 1), clampi(frame.y, 0, rows - 1))
	var index: int = safe_frame.y * columns + safe_frame.x
	var source: Rect2 = _frame_sources[index]
	var body: Rect2 = _frame_bodies[index]
	var scale_factor: float = draw_size.y * 0.82 / _reference_height
	if safe_frame.y == 0:
		# Use one pixel scale for the gait. A tucked running leg is a flight pose,
		# not a reason to enlarge the character's head and shoulders by 10%.
		scale_factor = draw_size.y * 0.82 / _run_reference_height
		scale_factor *= minf(1.0, (draw_size.y * 0.82 + 1.0) / (body.size.y * scale_factor))
	elif safe_frame.y == 1 and safe_frame.x < 2:
		scale_factor *= clampf(_reference_height / maxf(1.0, body.size.y), 0.90, 1.10)
	var center: float = _reference_center + clampf(body.get_center().x - _reference_center, -source.size.x * 0.08, source.size.x * 0.08)
	var offset_y: float = -body.end.y * scale_factor
	if not grounded or (safe_frame.y == 0 and body.size.y * scale_factor < draw_size.y * 0.82):
		# In the air, anchor the upper body. A tucked foot must not pull the torso
		# down to an imaginary floor at the character's collision-box bottom.
		offset_y = -draw_size.y * 0.82 - body.position.y * scale_factor
	var destination: Rect2 = Rect2(Vector2(-center * scale_factor, offset_y), source.size * scale_factor)
	return {"source": source, "destination": destination, "body": body, "scale": scale_factor}


func has_atlas() -> bool:
	return texture != null and _cell_size.x > 0.0 and _cell_size.y > 0.0


func draw_character(canvas: CanvasItem, position: Vector2, state: Dictionary) -> void:
	var velocity: Vector2 = state.get("velocity", Vector2.ZERO)
	var facing: float = -1.0 if float(state.get("facing", 1.0)) < 0.0 else 1.0
	var grounded: bool = bool(state.get("grounded", true))
	var time: float = float(state.get("time", 0.0))
	var landing: float = clampf(float(state.get("landing", 0.0)), 0.0, 1.0)
	var attack: float = maxf(0.0, float(state.get("attack", 0.0)))
	var attack_duration: float = maxf(0.01, float(state.get("attack_duration", 0.32)))
	var attack_progress: float = clampf(1.0 - attack / attack_duration, 0.0, 1.0)
	if state.has("attack_progress"):
		attack_progress = clampf(float(state["attack_progress"]), 0.0, 1.0)
	var work: float = maxf(0.0, float(state.get("work", 0.0)))
	var running: bool = grounded and absf(velocity.x) > 7.0
	var run_phase: float = float(state.get("run_phase", time * clampf(absf(velocity.x) / 112.0, 0.25, 1.5) * 10.0))
	var role: String = str(state.get("role", _role))
	var feet: Vector2 = position + Vector2(0.0, 16.0)
	if grounded:
		_draw_shadow(canvas, feet, landing)
	var compression: float = landing * (0.035 if running else 0.075)
	var stretch: Vector2 = Vector2(1.0 + compression * 0.4, 1.0 - compression)
	if grounded and not running and attack <= 0.0 and work <= 0.0:
		stretch.y += sin(time * 2.7) * 0.009
	canvas.draw_set_transform(feet, 0.0, Vector2(facing * stretch.x, stretch.y))
	var tint: Color = Color.WHITE
	if not bool(state.get("is_player", true)):
		tint = Color(1.0, 0.77, 0.65) if str(state.get("kind", "guard")) == "guard" else Color(0.81, 0.91, 0.72)
	if state.get("tint") is Color:
		tint = state["tint"]
	if bool(state.get("hurt", false)):
		tint = Color(1.35, 1.16, 0.93, 0.92)
	var run: Dictionary = run_pose(state)
	if not run.is_empty() and bool(run["active"]):
		# A running pose is one complete authored frame. Landing stretch and
		# upper-body cutaways must not change the proportions of its legs.
		canvas.draw_set_transform(feet, 0.0, Vector2(run["draw_facing"], 1.0))
		canvas.draw_texture_rect_region(run_texture, run["destination"], run["source"], tint)
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	if has_motion_atlas() and grounded and running:
		_draw_motion(canvas, feet, state, tint)
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	if has_atlas():
		var frame: Vector2i = _frame(velocity, grounded, time, landing, attack, attack_progress, work, run_phase, role == "archer" and bool(state.get("aiming", false)), role == "sword" and bool(state.get("blocking", false)), float(state.get("arrow_charge", 0.0)))
		var layout: Dictionary = frame_layout(frame, grounded)
		canvas.draw_texture_rect_region(texture, layout["destination"], layout["source"], tint)
	else:
		_draw_fallback(canvas, state, velocity, grounded, run_phase, time, attack, attack_progress, work, tint)
	if role != "archer" and attack > 0.0 and attack_progress > 0.28 and attack_progress < 0.84:
		_draw_swing(canvas, attack_progress)
	# Production role sheets already contain their weapon. The old six-column
	# builder sheet alone needs a legacy enemy weapon overlay.
	if columns < 8 and has_atlas() and not bool(state.get("is_player", true)):
		_draw_enemy_weapon(canvas, str(state.get("kind", "guard")), attack_progress if attack > 0.0 else 0.0)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func configure_run(atlas: Texture2D, atlas_columns: int = 6, atlas_rows: int = 2) -> void:
	## Sequential full-body poses: both rows form ONE twelve-frame cycle.
	## This is independent of weapon-held walks and attacks in the motion sheet.
	run_texture = atlas
	run_columns = maxi(1, atlas_columns)
	run_rows = maxi(1, atlas_rows)
	_run_sources.clear()
	_run_bodies.clear()
	_run_anchors.clear()
	_run_scale = 1.0
	_run_cycle_distance = 60.0
	if atlas == null:
		return
	if atlas.get_width() < run_columns or atlas.get_height() < run_rows:
		run_texture = null
		return
	var image: Image = atlas.get_image()
	if image == null or image.is_empty() or (image.is_compressed() and image.decompress() != OK):
		run_texture = null
		return
	var heights: Array[float] = []
	var row_tops: Array[float] = []
	for row: int in range(run_rows):
		var tops: Array[float] = []
		for column: int in range(run_columns):
			# Independent integer boundaries include odd-size source images too.
			var origin: Vector2i = Vector2i(column * atlas.get_width() / run_columns, row * atlas.get_height() / run_rows)
			var end: Vector2i = Vector2i((column + 1) * atlas.get_width() / run_columns, (row + 1) * atlas.get_height() / run_rows)
			var source: Rect2 = Rect2(Vector2(origin), Vector2(end - origin))
			var body: Rect2 = _measure_body(image, source)
			_run_sources.append(source)
			_run_bodies.append(body)
			heights.append(body.size.y)
			tops.append(body.position.y)
		tops.sort()
		row_tops.append(tops[tops.size() / 2])
	# Transparent padding can differ between the two rows. Register their
	# median head height first, then use one support line for the WHOLE cycle.
	# A tucked foot remains above that line instead of pulling the torso down.
	var sorted_tops: Array[float] = row_tops.duplicate()
	sorted_tops.sort()
	var common_top: float = sorted_tops[sorted_tops.size() / 2]
	heights.sort()
	var reference_height: float = heights[mini(heights.size() - 1, floori(heights.size() * 0.95))]
	_run_scale = draw_size.y * 0.82 / maxf(1.0, reference_height)
	var vertical_shifts: Array[float] = []
	var floor_y: float = 0.0
	for index: int in range(_run_bodies.size()):
		var body: Rect2 = _run_bodies[index]
		var row_shift: float = row_tops[index / run_columns] - common_top
		# Keep the painted whole-body bounce but constrain registration noise.
		# This moves the complete sprite, never individual joints or pixels.
		var raw_bob: float = body.position.y - row_shift - common_top
		var bob: float = clampf(raw_bob * _run_scale, -0.6, 0.6) / _run_scale
		var shift: float = body.position.y - common_top - bob
		vertical_shifts.append(shift)
		floor_y = maxf(floor_y, _run_bodies[index].end.y - shift)
	for index: int in range(_run_bodies.size()):
		var body: Rect2 = _run_bodies[index]
		# Register at the waist, never at the bow, hammer, or flaring cloak.
		_run_anchors.append(Vector2(body.get_center().x, floor_y + vertical_shifts[index]))


func has_run_atlas() -> bool:
	return run_texture != null and _run_sources.size() == run_columns * run_rows and _run_anchors.size() == _run_sources.size()


func run_pose(state: Dictionary) -> Dictionary:
	## Every pose uses the same pixel scale. Actual distance owns the cycle,
	## so stopping, changing direction, or a variable frame rate cannot slide it.
	if not has_run_atlas():
		return {}
	var velocity: Vector2 = state.get("velocity", Vector2.ZERO)
	var facing: float = -1.0 if float(state.get("facing", 1.0)) < 0.0 else 1.0
	var distance: float = float(state.get("movement_distance", float(state.get("run_phase", 0.0)) * _run_cycle_distance / 8.0))
	if not is_finite(distance):
		distance = 0.0
	# Reduce the float before converting to an integer; very long sessions
	# retain a valid index and never overflow a frame counter.
	var phase: float = fposmod(distance, _run_cycle_distance) / _run_cycle_distance
	var index: int = clampi(floori(phase * _run_sources.size()), 0, _run_sources.size() - 1)
	var source: Rect2 = _run_sources[index]
	var anchor: Vector2 = _run_anchors[index]
	var free: bool = not bool(state.get("aiming", false)) and not bool(state.get("blocking", false)) and float(state.get("attack", 0.0)) <= 0.0 and float(state.get("work", 0.0)) <= 0.0
	# An archer walking away while facing the target retains the authored
	# backward motion row and its intact bow-handling animation.
	var forward: bool = velocity.x * facing > 7.0
	return {"index": index, "frame": Vector2i(index % run_columns, index / run_columns),
		"source": source, "destination": Rect2(-anchor * _run_scale, source.size * _run_scale),
		"body": _run_bodies[index], "anchor": anchor, "scale": _run_scale, "draw_facing": facing,
		"active": _role in ["archer", "builder"] and bool(state.get("grounded", true)) and forward and free}


func configure_motion(atlas: Texture2D, atlas_columns: int = 8, atlas_rows: int = 3, atlas_row_facing: Array = []) -> void:
	## Eight full-body poses per row: run, held-weapon walk, held backstep.
	## Pixels retain one scale across every pose, with fixed anchors per row.
	motion_texture = atlas
	motion_columns = maxi(1, atlas_columns)
	motion_rows = maxi(1, atlas_rows)
	_motion_sources.clear()
	_motion_bodies.clear()
	_motion_anchors.clear()
	_motion_row_facing.clear()
	_motion_row_edges.clear()
	_motion_parts.clear()
	for row: int in range(motion_rows):
		_motion_row_facing.append(-1 if row < atlas_row_facing.size() and atlas_row_facing[row] < 0 else 1)
	if atlas == null:
		return
	var image: Image = atlas.get_image()
	if image == null or image.is_empty():
		motion_texture = null
		return
	if image.is_compressed() and image.decompress() != OK:
		motion_texture = null
		return
	_motion_row_edges = _motion_row_boundaries(image)
	var reference_heights: Array[float] = []
	for row: int in range(motion_rows):
		var centers: Array[float] = []
		var bottom: float = 0.0
		for column: int in range(motion_columns):
			var origin: Vector2i = Vector2i(column * atlas.get_width() / motion_columns, _motion_row_edges[row])
			var end: Vector2i = Vector2i((column + 1) * atlas.get_width() / motion_columns, _motion_row_edges[row + 1])
			var source: Rect2 = Rect2(Vector2(origin), Vector2(end - origin))
			var body: Rect2 = _measure_body(image, source)
			_motion_sources.append(source)
			_motion_bodies.append(body)
			centers.append(body.get_center().x)
			bottom = maxf(bottom, body.end.y)
			if row == 0:
				reference_heights.append(body.size.y)
		centers.sort()
		_motion_anchors.append(Vector2(centers[centers.size() / 2], bottom))
	reference_heights.sort()
	var reference: float = reference_heights[mini(reference_heights.size() - 1, floori(reference_heights.size() * 0.75))]
	_motion_scale = draw_size.y * 0.82 / maxf(1, reference)
	_prepare_motion_parts(image)


func _prepare_motion_parts(image: Image) -> void:
	# Only weapon-aware movement needs a cutaway. Complete authored sprites
	# remain the cheap default; these masks are baked once, never per frame.
	var rows_to_prepare: Array = [1, 2] if _role == "archer" else ([1] if _role == "sword" else [])
	for row: int in rows_to_prepare:
		if row >= motion_rows:
			continue
		for column: int in range(motion_columns):
			var index: int = row * motion_columns + column
			var source: Rect2 = _motion_sources[index]
			var part: Image = image.get_region(Rect2i(source))
			part.convert(Image.FORMAT_RGBA8)
			var width: int = part.get_width()
			var height: int = part.get_height()
			var split: int = clampi(roundi(_motion_anchors[row].y - 15.0 / _motion_scale), 0, height - 1)
			var pixels: PackedByteArray = part.get_data()
			# A preceding arrowhead can cross a generated cell's left gutter.
			# The figure itself always has clear padding here.
			var gutter: int = maxi(1, floori(width * 0.06))
			for y: int in range(height):
				for x: int in range(gutter):
					pixels[(y * width + x) * 4 + 3] = 0
			part.set_data(width, height, false, Image.FORMAT_RGBA8, pixels)
			var mask: PackedByteArray = _connected_drawn_legs(pixels, width, height, split, _motion_anchors[row].x)
			var lower: Image = part.get_region(Rect2i(0, split, width, height - split))
			var lower_pixels: PackedByteArray = lower.get_data()
			var leg_pixels: int = 0
			var weapon_pixels: int = 0
			for y: int in range(split, height):
				for x: int in range(width):
					var full_index: int = y * width + x
					if mask[full_index] == 0:
						lower_pixels[((y - split) * width + x) * 4 + 3] = 0
						if pixels[full_index * 4 + 3] > 64:
							weapon_pixels += 1
					else:
						leg_pixels += 1
						pixels[full_index * 4 + 3] = 0
			lower.set_data(width, height - split, false, Image.FORMAT_RGBA8, lower_pixels)
			var result: Dictionary = {"lower": ImageTexture.create_from_image(lower), "split": split,
				"legs": leg_pixels, "weapon_below": weapon_pixels}
			if _role == "archer":
				part.set_data(width, height, false, Image.FORMAT_RGBA8, pixels)
				result["upper"] = ImageTexture.create_from_image(part)
			_motion_parts[index] = result


func _connected_drawn_legs(pixels: PackedByteArray, width: int, height: int, split: int, center_x: float) -> PackedByteArray:
	var mask: PackedByteArray = PackedByteArray()
	mask.resize(width * height)
	mask.fill(0)
	var queue: PackedInt32Array = PackedInt32Array()
	var half_band: int = maxi(8, roundi(width * 0.095))
	for y: int in range(split, mini(height, split + 8)):
		for x: int in range(maxi(0, floori(center_x) - half_band), mini(width, ceili(center_x) + half_band)):
			var index: int = y * width + x
			if pixels[index * 4 + 3] > 8 and mask[index] == 0:
				mask[index] = 1
				queue.append(index)
	var cursor: int = 0
	while cursor < queue.size():
		var index: int = queue[cursor]
		cursor += 1
		var x: int = index % width
		var y: int = index / width
		for dy: int in range(-1, 2):
			for dx: int in range(-1, 2):
				var next_x: int = x + dx
				var next_y: int = y + dy
				if next_x < 0 or next_x >= width or next_y < split or next_y >= height:
					continue
				var next: int = next_y * width + next_x
				if mask[next] == 0 and pixels[next * 4 + 3] > 8:
					mask[next] = 1
					queue.append(next)
	return mask


func _motion_row_boundaries(image: Image) -> Array[int]:
	# Authored sheets occasionally use a few pixels across the nominal grid.
	# Choose the transparent separator, preserving the entire painted boot.
	var result: Array[int] = [0]
	var nominal_height: int = image.get_height() / motion_rows
	for row: int in range(1, motion_rows):
		var nominal: int = row * image.get_height() / motion_rows
		var radius: int = maxi(2, nominal_height / 6)
		var first: int = maxi(result[-1] + 1, nominal - radius)
		var last: int = mini(image.get_height() - 1, nominal + radius)
		var run_start: int = -1
		var selected: int = nominal
		var best_distance: int = 1000000
		for y: int in range(first, last + 2):
			var occupied: bool = false
			if y <= last:
				for x: int in range(image.get_width()):
					if image.get_pixel(x, y).a > 0.5:
						occupied = true
						break
			if y <= last and not occupied and run_start < 0:
				run_start = y
			elif (occupied or y > last) and run_start >= 0:
				var middle: int = (run_start + y) / 2
				var distance: int = absi(middle - nominal)
				if distance < best_distance:
					best_distance = distance
					selected = middle
				run_start = -1
		result.append(selected)
	result.append(image.get_height())
	return result


func has_motion_atlas() -> bool:
	return motion_texture != null and _motion_sources.size() == motion_columns * motion_rows


func motion_pose(state: Dictionary) -> Dictionary:
	## Exposes the same authored frame used by rendering, useful for previews.
	if not has_motion_atlas():
		return {}
	var velocity: Vector2 = state.get("velocity", Vector2.ZERO)
	var facing: float = -1.0 if float(state.get("facing", 1)) < 0 else 1.0
	var held: bool = bool(state.get("blocking", false)) or bool(state.get("aiming", false)) or (_role == "archer" and float(state.get("attack", 0)) > 0)
	var backward: bool = velocity.x * facing < -7.0
	var row: int = 2 if backward else (1 if held else 0)
	row = mini(row, motion_rows - 1)
	var column: int = posmod(floori(float(state.get("run_phase", 0))), motion_columns)
	var index: int = row * motion_columns + column
	var source: Rect2 = _motion_sources[index]
	var anchor: Vector2 = _motion_anchors[row]
	var destination: Rect2 = Rect2(-anchor * _motion_scale, source.size * _motion_scale)
	return {"frame": Vector2i(column, row), "source": source, "destination": destination, "scale": _motion_scale,
		"body": _motion_bodies[index], "anchor": anchor, "facing": facing, "backward": backward, "held": held,
		"draw_facing": facing * _motion_row_facing[row], "source_facing": _motion_row_facing[row],
		"active": bool(state.get("grounded", true)) and absf(velocity.x) > 7.0}


func _draw_motion(canvas: CanvasItem, feet: Vector2, state: Dictionary, tint: Color) -> void:
	var pose: Dictionary = motion_pose(state)
	var facing: float = float(pose["facing"])
	var source: Rect2 = pose["source"]
	var destination: Rect2 = pose["destination"]
	var attack: float = float(state.get("attack", 0))
	var attack_progress: float = float(state.get("attack_progress", 1.0 - attack / maxf(0.01, float(state.get("attack_duration", 0.32)))))
	var composite_attack: bool = attack > 0 and not _upper_parts.is_empty()
	var source_facing: float = float(pose["source_facing"])
	var part_index: int = int(pose["frame"].y) * motion_columns + int(pose["frame"].x)
	if composite_attack and _role == "sword":
		# The free-run sword crosses the knees in the source painting. Use the
		# held-weapon row for attack legs so no second blade survives the crop.
		var column: int = int(pose["frame"].x)
		if bool(pose["backward"]):
			column = posmod(-column, motion_columns)
		var row: int = mini(1, motion_rows - 1)
		part_index = row * motion_columns + column
		source = _motion_sources[row * motion_columns + column]
		destination = Rect2(-_motion_anchors[row] * _motion_scale, source.size * _motion_scale)
		source_facing = float(_motion_row_facing[row])
	var tilt: float = 0.0
	if _role == "archer" and (bool(state.get("aiming", false)) or attack > 0):
		var aim: Vector2 = state.get("aim_direction", Vector2(facing, 0))
		tilt = clampf(atan2(aim.y, absf(aim.x)), -0.65, 0.65)
	canvas.draw_set_transform(feet, 0, Vector2(facing * source_facing, 1))
	if not composite_attack and absf(tilt) < 0.12:
		_draw_motion_frame(canvas, destination, source, tint)
		return
	# Whole painted legs are one cached image. The disconnected lower bow limb
	# stays in the upper-body image and cannot be left behind during aiming.
	var parts: Dictionary = _motion_parts.get(part_index, {})
	if parts.is_empty():
		_draw_motion_frame(canvas, destination, source, tint)
		return
	var split: float = float(parts["split"])
	var lower_destination: Rect2 = Rect2(destination.position + Vector2(0, split * _motion_scale), parts["lower"].get_size() * _motion_scale)
	canvas.draw_texture_rect(parts["lower"], lower_destination, false, tint)
	var pivot: Vector2 = Vector2(0, -15)
	canvas.draw_set_transform(feet + Vector2(0, pivot.y), tilt * facing, Vector2(facing, 1))
	if composite_attack:
		var frame: Vector2i = Vector2i(clampi(floori(attack_progress * 4), 0, 3), 2)
		var upper: Dictionary = _upper_parts[frame]
		var upper_destination: Rect2 = Rect2(Vector2(3, -33) - pivot - Vector2(upper["face"]) * _upper_scale, upper["texture"].get_size() * _upper_scale)
		canvas.draw_texture_rect(upper["texture"], upper_destination, false, tint)
	else:
		var upper_destination: Rect2 = Rect2(destination.position - pivot, parts["upper"].get_size() * _motion_scale)
		canvas.draw_texture_rect(parts["upper"], upper_destination, false, tint)
	if _role == "sword" and attack_progress > 0.28 and attack_progress < 0.84:
		canvas.draw_set_transform(feet, 0, Vector2(facing, 1))
		_draw_swing(canvas, attack_progress)


func _draw_motion_frame(canvas: CanvasItem, destination: Rect2, source: Rect2, tint: Color) -> void:
	var gutter: float = maxf(1, floorf(source.size.x * 0.06))
	source.position.x += gutter
	source.size.x -= gutter
	destination.position.x += gutter * _motion_scale
	destination.size.x -= gutter * _motion_scale
	canvas.draw_texture_rect_region(motion_texture, destination, source, tint)


func _frame(velocity: Vector2, grounded: bool, time: float, landing: float, attack: float, attack_progress: float, work: float, run_phase: float, aiming: bool = false, guarding: bool = false, charge: float = 0.0) -> Vector2i:
	var frame: Vector2i
	if guarding and columns >= 8:
		frame = Vector2i(6, 2)
	elif aiming and columns >= 8:
		frame = Vector2i(6 if charge < 0.4 else 7, 2)
	elif attack > 0.0:
		frame = Vector2i(mini(3, floori(attack_progress * 4.0)), 2)
	elif work > 0.0:
		frame = Vector2i(4 + (floori(time * 10.0) % 2), 2)
	elif not grounded:
		frame = Vector2i(2 if velocity.y < -15.0 else 3, 1)
	elif landing > 0.15 and absf(velocity.x) < 15.0:
		frame = Vector2i(4 if landing > 0.5 else 5, 1)
	elif absf(velocity.x) > 7.0:
		frame = Vector2i(posmod(floori(run_phase), columns), 0)
	else:
		frame = Vector2i(floori(time * 2.0) % 2, 1)
	return Vector2i(clampi(frame.x, 0, columns - 1), clampi(frame.y, 0, rows - 1))


func _draw_shadow(canvas: CanvasItem, feet: Vector2, landing: float) -> void:
	var width: float = 17.0 + landing * 3.0
	canvas.draw_rect(Rect2(feet + Vector2(-width * 0.5, -1.0), Vector2(width, 2.0)), Color(0.05, 0.10, 0.11, 0.28))
	canvas.draw_rect(Rect2(feet + Vector2(-width * 0.5 + 3.0, -2.0), Vector2(width - 6.0, 1.0)), Color(0.05, 0.10, 0.11, 0.15))


func _limb(canvas: CanvasItem, root: Vector2, joint: Vector2, tip: Vector2, color: Color, thickness: float) -> void:
	canvas.draw_line(root.round(), joint.round(), OUTLINE, thickness + 2.0)
	canvas.draw_line(joint.round(), tip.round(), OUTLINE, thickness + 2.0)
	canvas.draw_line(root.round(), joint.round(), color, thickness)
	canvas.draw_line(joint.round(), tip.round(), color, thickness)


func _draw_fallback(canvas: CanvasItem, state: Dictionary, velocity: Vector2, grounded: bool, phase: float, time: float, attack: float, attack_progress: float, work: float, tint: Color) -> void:
	# Authored pixel clusters and jointed poses are a graceful fallback while
	# the production atlas is unavailable. The same fixed foot anchor is used.
	var is_player: bool = bool(state.get("is_player", true))
	var role: String = str(state.get("role", _role))
	var coat: Color = Color("578b66") if role == "archer" else (Color("587b91") if role == "sword" else Color("ae8753"))
	if not is_player:
		coat = coat.lerp(Color("a66457"), 0.35)
	coat *= tint
	var run: float = clampf(absf(velocity.x) / 112.0, 0.0, 1.0) if grounded else 0.0
	var cycle: float = phase * TAU / float(columns)
	var stride: float = sin(cycle) * 5.0 * run
	var bounce: float = -absf(cos(cycle)) * run
	var lean: float = run * 1.5
	var rear_hip: Vector2 = Vector2(-3.0 + lean, -14.0 + bounce)
	var front_hip: Vector2 = Vector2(3.0 + lean, -14.0 + bounce)
	var rear_knee: Vector2 = Vector2(-3.0 - stride * 0.55, -7.0)
	var front_knee: Vector2 = Vector2(3.0 + stride * 0.55, -7.0)
	var rear_foot: Vector2 = Vector2(-4.0 - stride, -maxf(0.0, cos(cycle)) * 3.0 * run)
	var front_foot: Vector2 = Vector2(3.0 + stride, -maxf(0.0, -cos(cycle)) * 3.0 * run)
	if not grounded:
		rear_knee = Vector2(-6.0, -11.0)
		front_knee = Vector2(6.0, -11.0)
		rear_foot = Vector2(-7.0, -5.0)
		front_foot = Vector2(8.0, -4.0 if velocity.y < 0.0 else -1.0)
	_limb(canvas, rear_hip, rear_knee, rear_foot, Color("344750"), 4.0)
	_limb(canvas, front_hip, front_knee, front_foot, Color("4b5c5b"), 4.0)
	canvas.draw_rect(Rect2(rear_foot.round() + Vector2(-3, -2), Vector2(7, 3)), Color("473e34"))
	canvas.draw_rect(Rect2(front_foot.round() + Vector2(-2, -2), Vector2(8, 3)), Color("594834"))
	# Rear arm/cape are rendered behind the body and respond to gait.
	var shoulder: Vector2 = Vector2(lean + 4.0, -27.0 + bounce)
	var rear_hand: Vector2 = Vector2(-8.0 - stride * 0.6, -15.0 + bounce)
	_limb(canvas, Vector2(-4.0 + lean, -26.0 + bounce), Vector2(-8.0, -21.0), rear_hand, coat.darkened(0.22), 4.0)
	var cape_wave: float = sin(time * 7.0 + phase) * 1.5 + run * 3.0
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(-6 + lean, -29 + bounce), Vector2(-10 - cape_wave, -22), Vector2(-11 - cape_wave, -12), Vector2(-3, -14), Vector2(-1, -26)]), coat.darkened(0.34))
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(-5 + lean, -29 + bounce), Vector2(5 + lean, -29 + bounce), Vector2(8 + lean, -16 + bounce), Vector2(5 + lean, -11 + bounce), Vector2(-6 + lean, -12 + bounce), Vector2(-8 + lean, -17 + bounce)]), OUTLINE)
	canvas.draw_rect(Rect2(Vector2(-5 + lean, -27 + bounce).round(), Vector2(10, 14)), coat)
	canvas.draw_rect(Rect2(Vector2(-4 + lean, -27 + bounce).round(), Vector2(3, 12)), coat.lightened(0.19))
	canvas.draw_rect(Rect2(Vector2(-6 + lean, -15 + bounce).round(), Vector2(13, 3)), LEATHER)
	canvas.draw_rect(Rect2(Vector2(1 + lean, -15 + bounce).round(), Vector2(3, 3)), COPPER)
	canvas.draw_rect(Rect2(Vector2(-6 + lean, -20 + bounce).round(), Vector2(4, 5)), Color("a17b49"))
	# Hood, profile and highlights preserve a recognisable silhouette.
	canvas.draw_rect(Rect2(Vector2(-5 + lean, -37 + bounce).round(), Vector2(10, 10)), OUTLINE)
	canvas.draw_rect(Rect2(Vector2(-4 + lean, -37 + bounce).round(), Vector2(9, 6)), coat.darkened(0.25))
	canvas.draw_rect(Rect2(Vector2(-2 + lean, -32 + bounce).round(), Vector2(8, 7)), SKIN * tint)
	canvas.draw_rect(Rect2(Vector2(5 + lean, -30 + bounce).round(), Vector2(2, 3)), SKIN * tint)
	canvas.draw_rect(Rect2(Vector2(3 + lean, -31 + bounce).round(), Vector2(2, 1)), OUTLINE)
	canvas.draw_rect(Rect2(Vector2(-2 + lean, -27 + bounce).round(), Vector2(6, 2)), SKIN_SHADE * tint)
	canvas.draw_rect(Rect2(Vector2(-5 + lean, -38 + bounce).round(), Vector2(7, 2)), coat.lightened(0.28))
	var hand: Vector2 = Vector2(9.0 - stride * 0.6, -17.0 + bounce)
	var hammer_angle: float = -0.2
	if attack > 0.0:
		# Anticipation, fast strike, slower recovery; no hitbox changes.
		var swing: float = _swing_angle(attack_progress)
		hand = shoulder + Vector2.from_angle(swing) * 12.0
		hammer_angle = swing + PI * 0.5
	elif work > 0.0:
		var work_phase: float = (sin(time * 18.0) + 1.0) * 0.5
		hand = shoulder + Vector2(9.0, lerpf(-8.0, 10.0, work_phase))
		hammer_angle = lerpf(-1.0, 0.8, work_phase)
	_limb(canvas, shoulder, (shoulder + hand) * 0.5 + Vector2(1, 2), hand, coat.lightened(0.07), 4.0)
	canvas.draw_rect(Rect2(hand.round() - Vector2(2, 2), Vector2(4, 4)), SKIN * tint)
	var tool_tip: Vector2 = hand + Vector2.from_angle(hammer_angle - PI * 0.5) * 10.0
	if role == "archer":
		var bow: Vector2 = hand + Vector2(3.0, -3.0)
		canvas.draw_arc(bow, 9.0, -1.2, 1.2, 9, OUTLINE, 4.0)
		canvas.draw_arc(bow, 9.0, -1.2, 1.2, 9, COPPER, 2.0)
		var drawn: float = clampf(float(state.get("arrow_charge", 0.0)), 0.0, 1.0)
		var string_mid: Vector2 = bow + Vector2(3.0 - drawn * 7.0, 0.0)
		canvas.draw_line(bow + Vector2(3.0, -8.0), string_mid, Color("ddd8bb"), 1.0)
		canvas.draw_line(string_mid, bow + Vector2(3.0, 8.0), Color("ddd8bb"), 1.0)
		if bool(state.get("aiming", false)):
			canvas.draw_line(string_mid, bow + Vector2(18.0, 0.0), LEATHER, 1.0)
			canvas.draw_line(bow + Vector2(15.0, -2.0), bow + Vector2(18.0, 0.0), STEEL, 1.0)
		return
	if role == "sword":
		canvas.draw_line(hand.round(), tool_tip.round(), OUTLINE, 5.0)
		canvas.draw_line(hand.round(), tool_tip.round(), STEEL * tint, 3.0)
		canvas.draw_line(hand + Vector2(-4, -1), hand + Vector2(4, 1), COPPER, 2.0)
		var shield_x: float = 6.0 if bool(state.get("blocking", false)) else -8.0
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(shield_x - 5, -25), Vector2(shield_x + 5, -25), Vector2(shield_x + 5, -16), Vector2(shield_x, -11), Vector2(shield_x - 5, -16)]), OUTLINE)
		canvas.draw_rect(Rect2(shield_x - 3, -23, 6, 9), coat.lightened(0.2))
		canvas.draw_line(Vector2(shield_x, -22), Vector2(shield_x, -15), COPPER, 2.0)
		return
	canvas.draw_line(hand.round(), tool_tip.round(), OUTLINE, 4.0)
	canvas.draw_line(hand.round(), tool_tip.round(), LEATHER.lightened(0.18), 2.0)
	canvas.draw_rect(Rect2(tool_tip.round() - Vector2(5, 3), Vector2(10, 6)), OUTLINE)
	canvas.draw_rect(Rect2(tool_tip.round() - Vector2(4, 2), Vector2(8, 4)), STEEL * tint)
	canvas.draw_rect(Rect2(tool_tip.round() - Vector2(4, 2), Vector2(8, 1)), Color("e6e5c9"))


func _swing_angle(progress: float) -> float:
	if progress < 0.28:
		return lerpf(-0.5, -2.0, progress / 0.28)
	if progress < 0.63:
		return lerpf(-2.0, 0.7, ease((progress - 0.28) / 0.35, 0.55))
	return lerpf(0.7, -0.2, (progress - 0.63) / 0.37)


func _draw_swing(canvas: CanvasItem, progress: float) -> void:
	var tip: float = _swing_angle(progress)
	var center: Vector2 = Vector2(3.0, -25.0)
	var points: PackedVector2Array = PackedVector2Array()
	for index: int in range(5):
		points.append((center + Vector2.from_angle(tip - 0.6 + index * 0.15) * 26.0).round())
	canvas.draw_polyline(points, Color(0.95, 0.84, 0.58, 0.65), 1.0)


func _draw_enemy_weapon(canvas: CanvasItem, kind: String, attack_progress: float) -> void:
	if kind == "archer":
		canvas.draw_arc(Vector2(13, -19), 9, -1.25, 1.25, 7, LEATHER.lightened(0.3), 2.0)
		canvas.draw_line(Vector2(16, -27), Vector2(16, -11), Color("d9c9a2"), 1.0)
	else:
		var reach: float = sin(attack_progress * PI) * 6.0
		canvas.draw_line(Vector2(12 + reach, -4), Vector2(12 + reach, -37), OUTLINE, 4.0)
		canvas.draw_line(Vector2(12 + reach, -4), Vector2(12 + reach, -37), LEATHER, 2.0)
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(9 + reach, -36), Vector2(12 + reach, -43), Vector2(15 + reach, -36)]), STEEL)
