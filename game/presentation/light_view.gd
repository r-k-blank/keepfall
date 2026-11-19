class_name KFLightView
extends Sprite2D
## Uploads KFLightMap levels into a 1-pixel-per-tile texture drawn over the
## world with the multiply shader.

const SHADER_PATH: String = "res://game/presentation/light.gdshader"

var light: KFLightMap
var _image: Image
var _texture: ImageTexture


func setup(map: KFLightMap) -> void:
	light = map
	var w: int = light.world.width
	var h: int = light.world.height
	_image = Image.create(w, h, false, Image.FORMAT_L8)
	_write(Rect2i(0, 0, w, h))
	_texture = ImageTexture.create_from_image(_image)
	texture = _texture
	centered = false
	scale = Vector2(KFBlocks.TILE, KFBlocks.TILE)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	z_index = 20
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load(SHADER_PATH)
	material = mat


func refresh(changed: Rect2i) -> void:
	_write(light.recompute(changed))
	_texture.update(_image)


func _write(rect: Rect2i) -> void:
	var w: int = light.world.width
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			var v: float = float(light.levels[y * w + x]) / float(KFLightMap.MAX_LEVEL)
			_image.set_pixel(x, y, Color(v, v, v))
