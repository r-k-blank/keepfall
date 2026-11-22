class_name KFBackgroundView
extends Node2D
## Sky gradient, sun or moon, stars and seamless parallax layers (512 px
## period). Each layer scrolls at `factor` of the camera horizontally (plus
## `drift` pixels per second for clouds) and keeps `depth` of its screen
## position vertically (1 = fixed like the sky). Art comes from Pixel Forge
## (tools/pixelforge/backgrounds.py): skies per time of day, the rest per biome.

const PERIOD: float = 512.0
const GEN: String = "res://game/assets/generated/"
const LAYERS: Array[Dictionary] = [
	{"name": "bg_clouds_far", "factor": 0.03, "depth": 0.97, "offset": -168.0, "drift": 1.5, "cloud": true},
	{"name": "bg_mountains_far", "factor": 0.06, "depth": 0.9, "offset": -122.0},
	{"name": "bg_clouds", "factor": 0.08, "depth": 0.94, "offset": -158.0, "drift": 4.0, "cloud": true},
	{"name": "bg_mountains", "factor": 0.12, "depth": 0.85, "offset": -112.0},
	{"name": "bg_treeline", "factor": 0.2, "depth": 0.72, "offset": -76.0, "fill": "tree"},
	{"name": "bg_hills", "factor": 0.32, "depth": 0.6, "offset": -60.0, "fill": "hill"},
]
## Bottom-row colours of the filled layers (backgrounds.py palettes).
const FILLS: Dictionary = {
	"greenvale": {"tree": Color8(66, 112, 104), "hill": Color8(82, 132, 108)},
	"emberwood": {"tree": Color8(164, 88, 62), "hill": Color8(186, 130, 74)},
	"frostpeak": {"tree": Color8(74, 102, 112), "hill": Color8(190, 206, 224)},
	"sunscar": {"tree": Color8(198, 150, 92), "hill": Color8(230, 186, 114)},
	"gloomfen": {"tree": Color8(54, 76, 76), "hill": Color8(64, 88, 78)},
}
## Tints of the parallax layers and the clouds per sky.
const LAYER_TINT: Dictionary = {
	"day": Color(1, 1, 1), "dawn": Color(1.0, 0.9, 0.9), "dusk": Color(0.96, 0.78, 0.78),
	"overcast": Color(0.88, 0.9, 0.93), "night": Color(0.66, 0.72, 0.9),
}
const CLOUD_TINT: Dictionary = {
	"day": Color(1, 1, 1), "dawn": Color(1.0, 0.88, 0.86), "dusk": Color(1.0, 0.76, 0.7),
	"overcast": Color(0.84, 0.86, 0.9), "night": Color(0.5, 0.58, 0.82),
}
## Multiplied over the whole scene by the light shader.
const SCENE_TINT: Dictionary = {
	"day": Color(1, 1, 1), "dawn": Color(1.0, 0.94, 0.91), "dusk": Color(1.0, 0.88, 0.83),
	"overcast": Color(0.93, 0.95, 0.97), "night": Color(0.68, 0.75, 0.94),
}
## Sun position as a fraction of the view.
const SUN_AT: Vector2 = Vector2(0.78, 0.17)

var _layers: Array[Dictionary] = []
var _ground_y: float = 0.0
var _time: float = 0.0
var _sun: Sprite2D


func setup(ground_y: float, biome: String = "greenvale", sky_name: String = "day") -> void:
	_ground_y = ground_y
	var fills: Dictionary = FILLS.get(biome, FILLS["greenvale"])
	var canvas: CanvasLayer = CanvasLayer.new()
	canvas.layer = -20
	add_child(canvas)
	var sky: TextureRect = TextureRect.new()
	sky.texture = load(GEN + "bg_sky_%s.png" % sky_name)
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky.stretch_mode = TextureRect.STRETCH_SCALE
	sky.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(sky)
	if sky_name == "night":
		for i: int in 4:
			var stars: Sprite2D = Sprite2D.new()
			stars.texture = load(GEN + "bg_stars.png")
			stars.centered = false
			stars.position = Vector2(i * 256, 0)
			canvas.add_child(stars)
	_sun = Sprite2D.new()
	_sun.texture = load(GEN + "bg_sun_%s.png" % sky_name)
	canvas.add_child(_sun)
	for spec: Dictionary in LAYERS:
		var node: Node2D = Node2D.new()
		node.z_index = -10
		node.modulate = CLOUD_TINT[sky_name] if spec.has("cloud") else LAYER_TINT[sky_name]
		add_child(node)
		var texture: Texture2D = KFTerrainView.load_art(String(spec["name"]), biome)
		for i: int in 3:
			var sprite: Sprite2D = Sprite2D.new()
			sprite.texture = texture
			sprite.centered = false
			sprite.position = Vector2(i * PERIOD, 0.0)
			node.add_child(sprite)
		if spec.has("fill"):
			var filler: ColorRect = ColorRect.new()
			filler.color = fills[String(spec["fill"])]
			filler.position = Vector2(0.0, texture.get_height())
			filler.size = Vector2(PERIOD * 3.0, 400.0)
			filler.mouse_filter = Control.MOUSE_FILTER_IGNORE
			node.add_child(filler)
		_layers.append({"node": node, "factor": spec["factor"], "depth": spec["depth"], "offset": spec["offset"],
			"drift": float(spec.get("drift", 0.0))})


func _process(delta: float) -> void:
	_time += delta


func update_view(view: Rect2) -> void:
	var reference_y: float = _ground_y - 22.0
	for layer: Dictionary in _layers:
		var node: Node2D = layer["node"]
		var factor: float = layer["factor"]
		var depth: float = layer["depth"]
		var left: float = view.position.x
		var scroll: float = left * factor + _time * float(layer["drift"])
		var x: float = left - fposmod(scroll, PERIOD)
		var y: float = _ground_y + float(layer["offset"]) + (view.get_center().y - reference_y) * depth
		node.position = Vector2(roundf(x), roundf(y))
	if _sun != null:
		_sun.position = (view.size * SUN_AT).round()
