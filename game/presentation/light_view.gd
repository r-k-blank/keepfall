class_name KFLightView
extends Sprite2D
## Uploads KFLightMap levels (R: sky light, G: torch and crystal glow) into a
## 1-pixel-per-tile texture drawn over the world with the multiply shader.

const SHADER_PATH: String = "res://game/presentation/light.gdshader"

var light: KFLightMap
var _image: Image
var _texture: ImageTexture


func setup(map: KFLightMap, tint: Color = Color.WHITE) -> void:
	light = map
	var w: int = light.world.width
	var h: int = light.world.height
	_image = Image.create(w, h, false, Image.FORMAT_RGB8)
	_write(Rect2i(0, 0, w, h))
	_texture = ImageTexture.create_from_image(_image)
	texture = _texture
	centered = false
	scale = Vector2(KFBlocks.TILE, KFBlocks.TILE)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	z_index = 20
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load(SHADER_PATH)
	mat.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	material = mat


func refresh(changed: Rect2i) -> void:
	_write(light.recompute(changed))
	_texture.update(_image)


func _write(rect: Rect2i) -> void:
	var w: int = light.world.width
	var top: float = float(KFLightMap.MAX_LEVEL)
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			var i: int = y * w + x
			_image.set_pixel(x, y, Color(light.levels[i] / top, light.glow[i] / top, 0.0))
