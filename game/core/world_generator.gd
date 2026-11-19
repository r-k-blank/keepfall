class_name PAWorldGenerator
extends RefCounted
## The hydraulic puzzle has fixed anchors. Around it, seeded terrain offers
## a ridge, a traversable cave loop and a defended hill at the outpost.

const WorldData = preload("res://game/core/world_state.gd")
const Expedition = preload("res://game/core/expedition_generator.gd")
const VERSION: int = 4
const WIDTH: int = 144
const HEIGHT: int = 48
const GROUND_Y: int = 30
const BODY: Vector2 = Vector2(18, 32)
const JUMP_SPEED: float = 220.0
const GRAVITY: float = 650.0
const RUN_SPEED: float = 112.0


class StableRng:
	extends RefCounted
	var state: int

	func _init(initial_state: int) -> void:
		state = initial_state & 0xffffffff

	func next_int(exclusive_max: int) -> int:
		state = (state * 1664525 + 1013904223) & 0xffffffff
		return int(state % maxi(1, exclusive_max))


static func generate(seed_text: String) -> WorldData:
	var normalized_seed: String = seed_text.strip_edges().substr(0, 64)
	if normalized_seed.is_empty():
		normalized_seed = "PIATRA-001"
	var world: WorldData = WorldData.new()
	world.init_grid(WIDTH, HEIGHT)
	var terrain_rng: StableRng = StableRng.new(stable_hash(normalized_seed + "|terrain|v2"))
	var detail_rng: StableRng = StableRng.new(stable_hash(normalized_seed + "|details|v2"))
	var heights: Array[int] = _terrain_profile(terrain_rng)
	_fill_terrain(world, heights, terrain_rng)
	_carve_dry_route(world)
	_build_upper_route(world)
	var basins: Array = [
		{"id": "reservoir", "rect": Rect2(704, 512, 176, 112), "capacity": 1000, "volume": 850},
		{"id": "wheel", "rect": Rect2(928, 544, 128, 112), "capacity": 1000, "volume": 120},
		{"id": "float", "rect": Rect2(1248, 544, 128, 112), "capacity": 1000, "volume": 80},
	]
	for basin: Dictionary in basins:
		_carve_basin(world, basin["rect"])
	# Repair equipment and the starting pad without erasing the two routes.
	_repair_critical_route(world)
	_build_block_forts(world)
	var expedition: Dictionary = Expedition.build(world, normalized_seed, Vector2(440, heights[27] * 16 - 16))
	heights = _surface_heights(world)
	world.metadata = {
		"seed": normalized_seed, "version": VERSION,
		"expedition": expedition,
		"spawn": Vector2(136, 464), "goal": Vector2(1768, 464),
		"gate_cell": Vector2i(74, 27), "valve_position": Vector2(776, 464),
		"bounds_rect": Rect2(0, 0, WIDTH * WorldData.TILE, HEIGHT * WorldData.TILE),
		"basins": basins,
		"platform_rect": Rect2(1120, 464, 48, 6), "platform_top_y": 352.0,
		"protected_rects": [Rect2i(47, 28, 6, 2), Rect2i(74, 27, 1, 3), Rect2i(109, 27, 3, 3), Rect2i(70, 22, 3, 8)],
		"surface_heights": heights,
		"tower_rects": [Rect2i(95, 23, 9, 8), Rect2i(107, 22, 10, 10)],
		"tower_ladders": [Rect2i(100, 23, 1, 6), Rect2i(113, 22, 1, 8)],
		"fort_backgrounds": [Rect2(1520, 384, 144, 80), Rect2(1712, 368, 160, 112)],
		"tower_waypoints": [Vector2(1576, 368), Vector2(1792, 352)],
		"decorations": _scenery(world, heights, detail_rng),
		"enemy_spawns": [
			{"kind": "sword", "position": Vector2(1432, heights[89] * 16 - 16), "patrol_left": 1384.0, "patrol_right": 1496.0},
			{"kind": "archer", "position": Vector2(1576, 368), "patrol_left": 1552.0, "patrol_right": 1584.0},
			{"kind": "builder", "position": Vector2(1688, heights[105] * 16 - 16), "patrol_left": 1648.0, "patrol_right": 1712.0},
		],
		"crate_positions": [Vector2(392, heights[24] * 16 - 12), Vector2(472, 548), Vector2(1680, 468)],
		"upper_waypoint": Vector2(440, heights[27] * 16 - 16),
		"underground_waypoint": Vector2(472, 544),
		"landmarks": [
			{"kind": "bridge", "position": Vector2(224, 448), "size": Vector2(80, 48)},
			{"kind": "cave_mouth", "position": Vector2(224, 512), "size": Vector2(64, 64)},
			{"kind": "ruin", "position": Vector2(440, heights[27] * 16), "size": Vector2(96, 64)},
			{"kind": "grove", "position": Vector2(648, heights[40] * 16), "size": Vector2(80, 112)},
			{"kind": "archer_tower", "position": Vector2(1576, 448), "size": Vector2(96, 96)},
			{"kind": "resource_cache", "position": Vector2(472, 560), "size": Vector2(64, 48)},
		],
		"mission": {
			"id": "mill_gate_v2", "title": "Poarta Morii",
			"objective": "Alege drumul peste creastă sau prin galerie, apoi recuperează avanpostul",
			"critical_route": [Vector2i(8, 29), Vector2i(48, 29), Vector2i(74, 29), Vector2i(110, 29)],
			"tasks": [
				{"id": "valve", "title": "Ajungi la vana de cupru", "kind": "reach_valve"},
				{"id": "water", "title": "Alimentează un mecanism", "kind": "power_mechanism"},
				{"id": "build", "title": "Construiește o piesă", "kind": "place_piece", "optional": true},
				{"id": "outpost", "title": "Recuperează avanpostul", "kind": "reach_goal"},
			],
		},
	}
	return world


static func _build_block_forts(world: WorldData) -> void:
	for spec: Vector3i in [Vector3i(95, 103, 24), Vector3i(107, 116, 23)]:
		var floor_row: int = 29 if spec.x == 95 else 30
		var ladder_x: int = 100 if spec.x == 95 else 113
		for x: int in range(spec.x, spec.y + 1):
			for y: int in range(spec.z - 1, floor_row + 2):
				var kind: int = WorldData.Cell.AIR
				if y >= floor_row:
					kind = WorldData.Cell.STONE
				elif y == spec.z:
					kind = WorldData.Cell.PLATFORM
				elif x == spec.y or (x == spec.x and (y < floor_row - 3 or y == spec.z - 1)):
					kind = WorldData.Cell.STONE
				elif x == ladder_x:
					kind = WorldData.Cell.LADDER
				elif spec.x == 107 and y == 26:
					kind = WorldData.Cell.PLATFORM
				world.set_cell(Vector2i(x, y), kind)
		# A few separated merlons preserve clear space for an 18px body.
		for x: int in [spec.x, spec.y]:
			world.set_cell(Vector2i(x, spec.z - 1), WorldData.Cell.STONE)


static func stable_hash(text: String) -> int:
	# Explicit 32-bit FNV-1a, independent of Godot's hash/RNG implementation.
	var hash_value: int = 2166136261
	for byte_value: int in text.to_utf8_buffer():
		hash_value = ((hash_value ^ byte_value) * 16777619) & 0xffffffff
	return hash_value


static func validate(world: WorldData) -> Dictionary:
	var errors: Array[String] = []
	if world.width != WIDTH or world.height != HEIGHT or world.cells.size() != WIDTH * HEIGHT:
		return {"valid": false, "errors": ["Dimensiuni incorecte"]}
	for key: String in ["spawn", "goal", "valve_position"]:
		var point: Vector2 = world.metadata.get(key, Vector2(-1, -1))
		if not _standing_clear(world, point):
			errors.append("Punct critic fără spațiu sau podea: " + key)
	for spawn: Dictionary in world.metadata.get("enemy_spawns", []):
		if not _standing_clear(world, spawn["position"]):
			errors.append("Apărător fără spațiu sau podea: " + str(spawn["kind"]))
	for x: int in range(43, 86):
		if not world.is_solid(Vector2i(x, GROUND_Y)):
			errors.append("Lipsește fundația mecanismelor la %d" % x)
		for y: int in range(27, 30):
			if world.get_cell(Vector2i(x, y)) != WorldData.Cell.AIR:
				errors.append("Sector hidraulic blocat la %s" % Vector2i(x, y))
	var basin_ids: Array[String] = []
	for basin: Dictionary in world.metadata.get("basins", []):
		basin_ids.append(str(basin.get("id", "")))
	if basin_ids != ["reservoir", "wheel", "float"]:
		errors.append("Lipsesc bazinele misiunii")
	if not errors.is_empty():
		return {"valid": false, "errors": errors}
	# Use the 18x32 body and real jump constants, rather than a flat-row rule.
	var graph: Dictionary = _traversal_graph(world)
	var reachable: Dictionary = _reachable_nodes(world, graph, world.metadata["spawn"])
	for key: String in ["valve_position", "goal", "upper_waypoint", "underground_waypoint"]:
		if not _point_reachable(graph, reachable, world.metadata[key]):
			errors.append("Rută inaccesibilă: " + key)
	var cave_reachable: Dictionary = _reachable_nodes(world, graph, world.metadata["underground_waypoint"])
	if not _point_reachable(graph, cave_reachable, world.metadata["valve_position"]):
		errors.append("Galeria nu are ieșire practicabilă")
	for spawn: Dictionary in world.metadata.get("enemy_spawns", []):
		if not _point_reachable(graph, reachable, spawn["position"]):
			errors.append("Apărător fără rută de abordare: " + str(spawn["kind"]))
	for point: Vector2 in world.metadata.get("tower_waypoints", []):
		if not _point_reachable(graph, reachable, point):
			errors.append("Acoperiș fără acces pe scară: " + str(point))
	var expedition: Variant = world.metadata.get("expedition")
	if expedition is Dictionary:
		var archive: Vector2 = Vector2.ZERO
		var has_archive: bool = false
		for objective: Dictionary in expedition.get("objectives", []):
			var point: Vector2 = objective.get("position", Vector2(-1, -1))
			if not _standing_clear(world, point) or not _point_reachable(graph, reachable, point):
				errors.append("Obiectiv de explorare inaccesibil: " + str(objective.get("id", "")))
			if objective.get("id") == "mine_archive":
				archive = point
				has_archive = true
		for point: Vector2 in expedition.get("entrances", []):
			if not _standing_clear(world, point) or not _point_reachable(graph, reachable, point):
				errors.append("Intrare de mină inaccesibilă: " + str(point))
		if has_archive:
			var return_route: Dictionary = _reachable_nodes(world, graph, archive)
			var has_exit: bool = false
			for point: Vector2 in expedition.get("entrances", []):
				if _point_reachable(graph, return_route, point):
					has_exit = true
			if not has_exit or not _point_reachable(graph, return_route, world.metadata["goal"]):
				errors.append("Mina nu are întoarcere practicabilă la avanpost")
	return {"valid": errors.is_empty(), "errors": errors}


static func _terrain_profile(rng: StableRng) -> Array[int]:
	var heights: Array[int] = []
	heights.resize(WIDTH)
	heights.fill(GROUND_Y)
	var peak: int = 26 + rng.next_int(2)
	var ridge_start: int = 21 + rng.next_int(3)
	var ridge_end: int = 27 + rng.next_int(4)
	for x: int in range(17, 40):
		var slope: int = ceili(float(maxi(0, ridge_start - x) + maxi(0, x - ridge_end)) / 3.0)
		heights[x] = mini(GROUND_Y, peak + slope)
	var hill_start: int = 89 + rng.next_int(3)
	var hill_end: int = 97 + rng.next_int(3)
	for x: int in range(86, 108):
		var slope: int = ceili(float(maxi(0, hill_start - x) + maxi(0, x - hill_end)) / 3.0)
		heights[x] = mini(GROUND_Y, 28 + slope)
	for x: int in range(87, 92):
		heights[x] = 29
	for x: int in range(103, 113):
		heights[x] = 30
	var final_peak: int = 27 + rng.next_int(2)
	var final_center: int = 125 + rng.next_int(6)
	for x: int in range(117, 140):
		heights[x] = mini(30, final_peak + absi(x - final_center) / 3)
	return heights


static func _fill_terrain(world: WorldData, heights: Array[int], rng: StableRng) -> void:
	# Broad strata and contiguous deposits replace isolated checkerboard ore.
	var stone_depth: int = 40 + rng.next_int(3)
	for x: int in range(WIDTH):
		if x % 9 == 0:
			stone_depth = clampi(stone_depth + rng.next_int(3) - 1, 39, 43)
		for y: int in range(HEIGHT):
			var kind: int = WorldData.Cell.AIR
			if y >= heights[x]:
				kind = WorldData.Cell.STONE if y >= stone_depth else WorldData.Cell.DIRT
			if x == 0 or x == WIDTH - 1 or y == HEIGHT - 1:
				kind = WorldData.Cell.BEDROCK
			world.set_cell(Vector2i(x, y), kind)
	for index: int in range(13):
		var center: Vector2i = Vector2i(17 + rng.next_int(117), 33 + rng.next_int(10))
		var radius_x: int = 2 + rng.next_int(4)
		var radius_y: int = 1 + rng.next_int(2)
		for dx: int in range(-radius_x, radius_x + 1):
			for dy: int in range(-radius_y, radius_y + 1):
				if float(dx * dx) / float(radius_x * radius_x) + float(dy * dy) / float(radius_y * radius_y) <= 1.15:
					var cell: Vector2i = center + Vector2i(dx, dy)
					if world.get_cell(cell) == WorldData.Cell.DIRT:
						world.set_cell(cell, WorldData.Cell.STONE)
	for x: int in range(24, 31):
		world.set_cell(Vector2i(x, 35), WorldData.Cell.STONE)
		world.set_cell(Vector2i(x, 36), WorldData.Cell.STONE)


static func _carve_dry_route(world: WorldData) -> void:
	for x: int in range(12, 43):
		var floor_y: int = 35
		if x < 22:
			floor_y = 31 + (x - 12) / 2
		elif x >= 33:
			floor_y = 34 - (x - 33) / 2
		floor_y = clampi(floor_y, 30, 35)
		for y: int in range(floor_y - 5, floor_y):
			world.set_cell(Vector2i(x, y), WorldData.Cell.AIR)
		if not world.is_solid(Vector2i(x, floor_y)):
			world.set_cell(Vector2i(x, floor_y), WorldData.Cell.DIRT)


static func _build_upper_route(world: WorldData) -> void:
	# One-way timber permits entering the gallery from below. Broad ledges
	# make the upper route forgiving on a touch screen.
	for x: int in range(12, 17):
		world.set_cell(Vector2i(x, 29 if x < 14 else 28), WorldData.Cell.PLATFORM)
	for x: int in range(35, 41):
		world.set_cell(Vector2i(x, 28 + (x - 35) / 2), WorldData.Cell.PLATFORM)


static func _carve_basin(world: WorldData, world_rect: Rect2) -> void:
	var first: Vector2i = Vector2i(world_rect.position / WorldData.TILE)
	var size_cells: Vector2i = Vector2i(world_rect.size / WorldData.TILE)
	for y: int in range(first.y - 1, first.y + size_cells.y + 1):
		for x: int in range(first.x - 1, first.x + size_cells.x + 1):
			var interior: bool = x >= first.x and x < first.x + size_cells.x and y >= first.y and y < first.y + size_cells.y
			world.set_cell(Vector2i(x, y), WorldData.Cell.AIR if interior else WorldData.Cell.BEDROCK)


static func _repair_critical_route(world: WorldData) -> void:
	for x: int in range(4, 12):
		_clear_pad(world, x)
	for x: int in range(43, 86):
		_clear_pad(world, x)
	for x: int in range(108, 114):
		_clear_pad(world, x)


static func _clear_pad(world: WorldData, x: int) -> void:
	for y: int in range(26, GROUND_Y):
		world.set_cell(Vector2i(x, y), WorldData.Cell.AIR)
	world.set_cell(Vector2i(x, GROUND_Y), WorldData.Cell.DIRT)


static func _surface_heights(world: WorldData) -> Array[int]:
	var heights: Array[int] = []
	for x: int in range(WIDTH):
		var surface: int = GROUND_Y
		for y: int in range(16, HEIGHT):
			if world.is_solid(Vector2i(x, y)):
				surface = y
				break
		heights.append(surface)
	return heights


static func _scenery(world: WorldData, heights: Array[int], rng: StableRng) -> Array:
	var details: Array = []
	for x: int in range(5, WIDTH - 4):
		var y: int = heights[x]
		if world.get_cell(Vector2i(x, y)) != WorldData.Cell.DIRT:
			continue
		if rng.next_int(100) < 52:
			details.append({"kind": "grass", "position": Vector2(x * 16, y * 16), "variant": rng.next_int(4)})
		if x % 4 == 0 and rng.next_int(100) < 55 and x not in range(47, 54) and x not in range(70, 76):
			details.append({"kind": "rock" if rng.next_int(3) == 0 else "shrub", "position": Vector2(x * 16, y * 16), "variant": rng.next_int(4)})
	return details


static func _standing_clear(world: WorldData, center: Vector2) -> bool:
	return _clear_body(world, center, false, center.y + 16.0) and world.is_solid(Vector2i(floori(center.x / 16.0), floori((center.y + 16.1) / 16.0)))


static func _clear_body(world: WorldData, center: Vector2, descending: bool, previous_bottom: float) -> bool:
	var rect: Rect2 = Rect2(center - BODY * 0.5, BODY)
	for y: int in range(floori(rect.position.y / 16.0), floori((rect.end.y - 0.01) / 16.0) + 1):
		for x: int in range(floori(rect.position.x / 16.0), floori((rect.end.x - 0.01) / 16.0) + 1):
			var kind: int = world.get_cell(Vector2i(x, y))
			if kind == WorldData.Cell.PLATFORM:
				if descending and previous_bottom <= y * 16.0 + 0.01:
					return false
			elif kind not in [WorldData.Cell.AIR, WorldData.Cell.LADDER]:
				return false
	return true


static func _traversal_graph(world: WorldData) -> Dictionary:
	var points: Array[Vector2] = []
	var columns: Dictionary = {}
	for x: int in range(64, (WIDTH - 4) * 16, 8):
		for row: int in range(20, 42):
			var center: Vector2 = Vector2(x, row * 16 - 16)
			if _standing_clear(world, center):
				if not columns.has(x):
					columns[x] = []
				columns[x].append(points.size())
				points.append(center)
	return {"points": points, "columns": columns, "edges": {}}


static func _reachable_nodes(world: WorldData, graph: Dictionary, origin: Vector2) -> Dictionary:
	var points: Array[Vector2] = graph["points"]
	var closest: int = -1
	var distance: float = 9.0
	for index: int in range(points.size()):
		var candidate: float = points[index].distance_to(origin)
		if candidate < distance:
			closest = index
			distance = candidate
	if closest < 0:
		return {}
	var visited: Dictionary = {closest: true}
	var queue: Array[int] = [closest]
	var cursor: int = 0
	while cursor < queue.size():
		var current: int = queue[cursor]
		cursor += 1
		if not graph["edges"].has(current):
			var edges: Array[int] = []
			var from: Vector2 = points[current]
			for x: int in range(int(from.x) - 72, int(from.x) + 73, 8):
				for target: int in graph["columns"].get(x, []):
					if current != target and _can_traverse(world, from, points[target]):
						edges.append(target)
			graph["edges"][current] = edges
		for target: int in graph["edges"][current]:
			if not visited.has(target):
				visited[target] = true
				queue.append(target)
	return visited


static func _point_reachable(graph: Dictionary, reached: Dictionary, point: Vector2) -> bool:
	var points: Array[Vector2] = graph["points"]
	for index: int in reached:
		if points[index].distance_to(point) <= 9.0:
			return true
	return false


static func _can_traverse(world: WorldData, from: Vector2, to: Vector2) -> bool:
	if _can_climb(world, from, to):
		return true
	var dx: float = absf(to.x - from.x)
	var dy: float = to.y - from.y
	if dx <= 16.0 and is_equal_approx(dy, 0.0):
		var walk_steps: int = maxi(1, ceili(dx / 3.0))
		for step: int in range(1, walk_steps + 1):
			if not _clear_body(world, from.lerp(to, float(step) / walk_steps), false, from.y + 16.0):
				return false
		return true
	var discriminant: float = JUMP_SPEED * JUMP_SPEED + 2.0 * GRAVITY * dy
	if discriminant < 0.0 or dy > 112.0:
		return false
	var duration: float = (JUMP_SPEED + sqrt(discriminant)) / GRAVITY
	if duration <= 0.0 or dx / duration > RUN_SPEED:
		return false
	var steps: int = maxi(4, ceili(duration * 60.0))
	var previous_bottom: float = from.y + 16.0
	for step: int in range(1, steps + 1):
		var time: float = duration * float(step) / steps
		var center: Vector2 = Vector2(lerpf(from.x, to.x, float(step) / steps), from.y - JUMP_SPEED * time + 0.5 * GRAVITY * time * time)
		if not _clear_body(world, center, time * GRAVITY > JUMP_SPEED, previous_bottom):
			# Walking off a timber ledge enters the lower route without jumping
			# back onto that ledge. Test the actual gravity-driven fall as well.
			return dy >= 0.0 and _can_walk_or_fall(world, from, to)
		previous_bottom = center.y + 16.0
	return true


static func _can_climb(world: WorldData, from: Vector2, to: Vector2) -> bool:
	if absf(from.x - to.x) > 8.0 or absf(from.y - to.y) < 16.0:
		return false
	var steps: int = maxi(1, ceili(from.distance_to(to) / 4.0))
	for step: int in range(steps + 1):
		var point: Vector2 = from.lerp(to, float(step) / steps)
		var cell: Vector2i = Vector2i(floori(point.x / 16), floori(point.y / 16))
		if not _clear_body(world, point, false, point.y + 16):
			return false
		if world.get_cell(cell) != WorldData.Cell.LADDER and world.get_cell(cell + Vector2i.DOWN) != WorldData.Cell.LADDER:
			return false
	return true


static func _can_walk_or_fall(world: WorldData, from: Vector2, to: Vector2) -> bool:
	var point: Vector2 = from
	var fall_speed: float = 0.0
	for frame: int in range(50):
		var candidate: Vector2 = Vector2(move_toward(point.x, to.x, RUN_SPEED / 30.0), point.y)
		if not _clear_body(world, candidate, false, point.y + 16.0):
			return false
		point.x = candidate.x
		fall_speed = minf(400.0, fall_speed + GRAVITY / 30.0)
		candidate.y = point.y + fall_speed / 30.0
		if _clear_body(world, candidate, true, point.y + 16.0):
			point.y = candidate.y
		else:
			fall_speed = 0.0
			if is_equal_approx(point.x, to.x) and absf(point.y - to.y) <= 2.0:
				return true
		if point.y > to.y + 2.0:
			return false
	return false
