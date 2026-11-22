class_name KFAmbientView
extends Node2D
## Life around the battle, drawn only inside the camera view: weather per
## biome (snow, falling leaves, dust, pollen, fireflies), birds by day, torch
## flames and fuse sparks. Nothing here touches the simulation.

const FLAKES: int = 70
const WEATHER: Dictionary = {
	"greenvale": {"kind": "pollen", "count": 18, "colors": [Color8(255, 250, 200), Color8(224, 246, 170)]},
	"emberwood": {"kind": "leaf", "count": 30, "colors": [Color8(255, 181, 74), Color8(229, 122, 51), Color8(194, 65, 47)]},
	"frostpeak": {"kind": "snow", "count": 52, "colors": [Color8(255, 255, 255), Color8(220, 234, 248)]},
	"sunscar": {"kind": "dust", "count": 26, "colors": [Color8(255, 232, 178), Color8(240, 206, 140)]},
	"gloomfen": {"kind": "firefly", "count": 26, "colors": [Color8(200, 255, 140), Color8(150, 240, 190)]},
}

var world: KFWorldGrid
var session: KFSession
## Set to lower the cost on weak phones.
var density: float = 1.0
var _kind: String = ""
var _colors: Array = []
var _night: bool = false
var _birds_on: bool = false
var _flakes: PackedVector2Array = PackedVector2Array()
var _seeds: PackedFloat32Array = PackedFloat32Array()
var _birds: Array[Vector4] = []          ## x, y, speed, phase
var _bird_wait: float = 3.0
var _torches: Dictionary = {}
var _view: Rect2 = Rect2()
var _time: float = 0.0


func setup(source: KFSession) -> void:
	session = source
	world = source.world
	z_index = 7
	var spec: Dictionary = WEATHER.get(source.biome, WEATHER["greenvale"])
	_kind = String(spec["kind"])
	_colors = spec["colors"]
	_night = source.sky == "night"
	if _night and _kind == "pollen":
		_kind = "firefly"
		_colors = WEATHER["gloomfen"]["colors"]
	_birds_on = source.sky != "night" and source.biome != "gloomfen"
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	for i: int in int(spec["count"]):
		_flakes.append(Vector2(rng.randf() * 600.0, rng.randf() * 300.0))
		_seeds.append(rng.randf())
	for y: int in world.height:
		for x: int in world.width:
			track(Vector2i(x, y))


## Call for every changed cell: keeps the list of burning torches.
func track(cell: Vector2i) -> void:
	if world.get_block(cell.x, cell.y) == KFBlocks.TORCH:
		_torches[cell] = true
	else:
		_torches.erase(cell)


func update_view(view: Rect2, delta: float) -> void:
	_time += delta
	_view = view
	var size: Vector2 = view.size + Vector2(40, 40)
	for i: int in _flakes.size():
		_flakes[i] = _flakes[i] + _velocity(i) * delta
		_flakes[i].x = view.position.x - 20.0 + fposmod(_flakes[i].x - view.position.x + 20.0, size.x)
		_flakes[i].y = view.position.y - 20.0 + fposmod(_flakes[i].y - view.position.y + 20.0, size.y)
	_step_birds(view, delta)
	queue_redraw()


func _velocity(i: int) -> Vector2:
	var s: float = _seeds[i]
	var sway: float = sin(_time * (0.8 + s) + s * 40.0)
	match _kind:
		"snow":
			return Vector2(-9.0 + sway * 8.0, 20.0 + s * 22.0)
		"leaf":
			return Vector2(-16.0 + sway * 20.0, 13.0 + s * 12.0)
		"dust":
			return Vector2(-46.0 - s * 50.0, sway * 6.0)
		"firefly":
			return Vector2(sway * 11.0, cos(_time * (0.6 + s) + s * 25.0) * 8.0)
	return Vector2(6.0 + sway * 7.0, -3.0 + sin(_time * 0.9 + s * 30.0) * 5.0)


func _step_birds(view: Rect2, delta: float) -> void:
	if not _birds_on:
		return
	_bird_wait -= delta
	if _bird_wait <= 0.0:
		_bird_wait = randf_range(9.0, 20.0)
		var y: float = view.position.y + randf_range(14.0, view.size.y * 0.3)
		var from_left: bool = randf() < 0.5
		for k: int in randi_range(2, 5):
			var x: float = view.position.x - 12.0 - k * 9.0 if from_left else view.end.x + 12.0 + k * 9.0
			_birds.append(Vector4(x, y + randf_range(-6.0, 6.0) + k * 2.0, 34.0 if from_left else -34.0, randf() * TAU))
	var i: int = 0
	while i < _birds.size():
		var b: Vector4 = _birds[i]
		b.x += b.z * delta
		if b.x < view.position.x - 120.0 or b.x > view.end.x + 120.0:
			_birds.remove_at(i)
			continue
		_birds[i] = b
		i += 1


func _draw() -> void:
	var shown: int = int(_flakes.size() * density)
	for i: int in shown:
		_draw_flake(i)
	for b: Vector4 in _birds:
		var up: float = sin(_time * 9.0 + b.w)
		var at: Vector2 = Vector2(b.x, b.y + sin(_time * 1.3 + b.w) * 2.0).round()
		var c: Color = Color(0.16, 0.14, 0.24, 0.85)
		var tip: float = -2.0 if up > 0.3 else (1.0 if up < -0.3 else -1.0)
		draw_rect(Rect2(at, Vector2(1, 1)), c)
		draw_rect(Rect2(at + Vector2(-1, tip * 0.5), Vector2(1, 1)), c)
		draw_rect(Rect2(at + Vector2(1, tip * 0.5), Vector2(1, 1)), c)
		draw_rect(Rect2(at + Vector2(-2, tip), Vector2(1, 1)), c)
		draw_rect(Rect2(at + Vector2(2, tip), Vector2(1, 1)), c)
	var area: Rect2 = _view.grow(10.0)
	for cell: Vector2i in _torches:
		var at: Vector2 = Vector2(cell.x * 8 + 4, cell.y * 8 + 3)
		if area.has_point(at):
			_draw_flame(at, float(cell.x * 3 + cell.y))
	for keg: Dictionary in session.lit_kegs:
		var k: Vector2 = KFWorldGrid.cell_center(keg["cell"]) + Vector2(0, -4)
		for j: int in 4:
			draw_rect(Rect2((k + Vector2(randf_range(-2, 2), randf_range(-4, 1))).round(), Vector2(1, 1)), Color(1.0, 0.8 + randf() * 0.2, 0.3))


func _draw_flake(i: int) -> void:
	var at: Vector2 = _flakes[i].round()
	var s: float = _seeds[i]
	var color: Color = _colors[i % _colors.size()]
	var cell: Vector2i = KFWorldGrid.cell_at(at)
	# no weather underground (a back wall of earth or stone is behind it)
	var wall: int = world.get_wall(cell.x, cell.y)
	if wall == KFBlocks.Wall.DIRT or wall == KFBlocks.Wall.STONE or KFBlocks.is_solid(world.get_block(cell.x, cell.y)):
		if _kind != "firefly":
			return
	match _kind:
		"snow":
			var big: float = 2.0 if s > 0.75 else 1.0
			draw_rect(Rect2(at, Vector2(big, big)), Color(color, 0.85))
		"leaf":
			var flat: bool = sin(_time * 4.0 + s * 30.0) > 0.0
			draw_rect(Rect2(at, Vector2(2, 1) if flat else Vector2(1, 2)), color)
		"dust":
			draw_rect(Rect2(at, Vector2(3.0 + s * 4.0, 1)), Color(color, 0.4))
		"firefly":
			var pulse: float = maxf(0.0, sin(_time * (1.4 + s) + s * 50.0))
			draw_rect(Rect2(at - Vector2(1, 1), Vector2(3, 3)), Color(color, 0.18 * pulse))
			draw_rect(Rect2(at, Vector2(1, 1)), Color(color, 0.25 + 0.75 * pulse))
		_:
			draw_rect(Rect2(at, Vector2(1, 1)), Color(color, 0.4 + 0.4 * sin(_time * 2.0 + s * 20.0)))


func _draw_flame(at: Vector2, phase: float) -> void:
	var f: float = sin(_time * 11.0 + phase) + sin(_time * 17.0 + phase * 2.0) * 0.5
	var lean: float = roundf(sin(_time * 3.0 + phase) * 0.8)
	draw_rect(Rect2(at + Vector2(-2, -2), Vector2(4, 3)), Color8(224, 88, 47))
	draw_rect(Rect2(at + Vector2(-1 + lean * 0.5, -4), Vector2(2, 3)), Color8(255, 150, 60))
	if f > 0.0:
		draw_rect(Rect2((at + Vector2(lean, -6)).round(), Vector2(1, 2)), Color8(255, 179, 71))
	draw_rect(Rect2(at + Vector2(-1, -2), Vector2(2, 2)), Color8(255, 243, 168))
	var rise: float = fmod(_time * 1.3 + phase * 0.37, 1.0)
	draw_rect(Rect2((at + Vector2(sin(phase + rise * 6.0) * 2.0, -5.0 - rise * 9.0)).round(), Vector2(1, 1)), Color(1.0, 0.7, 0.3, 1.0 - rise))
