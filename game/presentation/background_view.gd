class_name KFBackgroundView
extends Node2D
## Sky gradient plus seamless parallax layers (512 px period).
## Each layer scrolls at `factor` of the camera horizontally and keeps
## `depth` of its screen position vertically (1 = fixed like the sky).

const PERIOD: float = 512.0
const SKY_PATH: String = "res://game/assets/generated/bg_sky.png"
const LAYERS: Array[Dictionary] = [
	{"path": "res://game/assets/generated/bg_clouds.png", "factor": 0.05, "depth": 0.95, "offset": -150.0},
	{"path": "res://game/assets/generated/bg_mountains.png", "factor": 0.12, "depth": 0.85, "offset": -104.0},
	{"path": "res://game/assets/generated/bg_hills.png", "factor": 0.3, "depth": 0.6, "offset": -62.0, "fill": Color8(70, 111, 102)},
]

var _layers: Array[Dictionary] = []
var _ground_y: float = 0.0


func setup(ground_y: float, biome: String = "greenvale") -> void:
	_ground_y = ground_y
	var frost: bool = biome == "frostpeak"
	var canvas: CanvasLayer = CanvasLayer.new()
	canvas.layer = -20
	add_child(canvas)
	var sky: TextureRect = TextureRect.new()
	sky.texture = load(SKY_PATH.replace(".png", "_frost.png") if frost else SKY_PATH)
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky.stretch_mode = TextureRect.STRETCH_SCALE
	sky.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(sky)
	for spec: Dictionary in LAYERS:
		var node: Node2D = Node2D.new()
		node.z_index = -10
		add_child(node)
		var path: String = String(spec["path"])
		var frost_path: String = path.replace(".png", "_frost.png")
		if frost and ResourceLoader.exists(frost_path):
			path = frost_path
		var texture: Texture2D = load(path)
		for i: int in 3:
			var sprite: Sprite2D = Sprite2D.new()
			sprite.texture = texture
			sprite.centered = false
			sprite.position = Vector2(i * PERIOD, 0.0)
			node.add_child(sprite)
		if spec.has("fill"):
			var filler: ColorRect = ColorRect.new()
			filler.color = Color8(150, 168, 192) if frost else spec["fill"]
			filler.position = Vector2(0.0, texture.get_height() - 1)
			filler.size = Vector2(PERIOD * 3.0, 400.0)
			filler.mouse_filter = Control.MOUSE_FILTER_IGNORE
			node.add_child(filler)
		_layers.append({"node": node, "factor": spec["factor"], "depth": spec["depth"], "offset": spec["offset"]})


func update_view(view: Rect2) -> void:
	var reference_y: float = _ground_y - 22.0
	for layer: Dictionary in _layers:
		var node: Node2D = layer["node"]
		var factor: float = layer["factor"]
		var depth: float = layer["depth"]
		var left: float = view.position.x
		var x: float = left - fposmod(left * factor, PERIOD)
		var y: float = _ground_y + float(layer["offset"]) + (view.get_center().y - reference_y) * depth
		node.position = Vector2(roundf(x), roundf(y))
