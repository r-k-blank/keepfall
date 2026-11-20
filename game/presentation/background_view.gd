class_name KFBackgroundView
extends Node2D
## Sky gradient, sun and seamless parallax layers (512 px period).
## Each layer scrolls at `factor` of the camera horizontally (plus `drift`
## pixels per second for clouds) and keeps `depth` of its screen position
## vertically (1 = fixed like the sky). Art comes from Pixel Forge
## (tools/pixelforge/backgrounds.py); Frostpeak files end in "_frost".

const PERIOD: float = 512.0
const GEN: String = "res://game/assets/generated/"
const LAYERS: Array[Dictionary] = [
	{"name": "bg_clouds_far", "factor": 0.03, "depth": 0.97, "offset": -168.0, "drift": 1.5},
	{"name": "bg_mountains_far", "factor": 0.06, "depth": 0.9, "offset": -122.0},
	{"name": "bg_clouds", "factor": 0.08, "depth": 0.94, "offset": -158.0, "drift": 4.0},
	{"name": "bg_mountains", "factor": 0.12, "depth": 0.85, "offset": -112.0},
	{"name": "bg_treeline", "factor": 0.2, "depth": 0.72, "offset": -76.0, "fill": "tree"},
	{"name": "bg_hills", "factor": 0.32, "depth": 0.6, "offset": -60.0, "fill": "hill"},
]
## Bottom-row colours of the filled layers (backgrounds.py palettes).
const FILLS: Dictionary = {
	"greenvale": {"tree": Color8(64, 102, 100), "hill": Color8(70, 111, 102)},
	"frostpeak": {"tree": Color8(74, 102, 112), "hill": Color8(190, 206, 224)},
}
## Sun position as a fraction of the view.
const SUN_AT: Vector2 = Vector2(0.78, 0.17)

var _layers: Array[Dictionary] = []
var _ground_y: float = 0.0
var _time: float = 0.0
var _sun: Sprite2D


func setup(ground_y: float, biome: String = "greenvale") -> void:
	_ground_y = ground_y
	var suffix: String = "_frost" if biome == "frostpeak" else ""
	var fills: Dictionary = FILLS.get(biome, FILLS["greenvale"])
	var canvas: CanvasLayer = CanvasLayer.new()
	canvas.layer = -20
	add_child(canvas)
	var sky: TextureRect = TextureRect.new()
	sky.texture = _load("bg_sky", suffix)
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky.stretch_mode = TextureRect.STRETCH_SCALE
	sky.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(sky)
	_sun = Sprite2D.new()
	_sun.texture = _load("bg_sun", suffix)
	canvas.add_child(_sun)
	for spec: Dictionary in LAYERS:
		var node: Node2D = Node2D.new()
		node.z_index = -10
		add_child(node)
		var texture: Texture2D = _load(String(spec["name"]), suffix)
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


func _load(name: String, suffix: String) -> Texture2D:
	var path: String = GEN + name + suffix + ".png"
	if suffix != "" and not ResourceLoader.exists(path):
		path = GEN + name + ".png"
	return load(path)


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
