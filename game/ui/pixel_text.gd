class_name KFPixelText
extends RefCounted
## Draws text with the 3x5 Pixel Forge font and a 1 px outline.

const FONT_PATH: String = "res://game/assets/generated/ui/font.png"
const OUTLINE_PATH: String = "res://game/assets/generated/ui/font_outline.png"
const GLYPHS: String = " 0123456789:/+-.ABCDEFGHIJKLMNOPQRSTUVWXYZ!?',()%><="
const ADVANCE: int = 4
const OUTLINE: Color = Color(0.1, 0.08, 0.15, 1.0)
const OFFSETS: Array[Vector2] = [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]

static var _font: Texture2D
static var _outline: Texture2D


static func font() -> Texture2D:
	if _font == null:
		_font = load(FONT_PATH)
	return _font


static func width(text: String) -> int:
	return maxi(0, text.length() * ADVANCE - 1)


## Two draws per glyph: the baked outline (all glyphs first, so the batch
## keeps one texture), then the fill.
static func draw(canvas: CanvasItem, text: String, pos: Vector2, color: Color) -> void:
	var tex: Texture2D = font()
	if _outline == null:
		_outline = load(OUTLINE_PATH)
	var upper: String = text.to_upper()
	var indices: PackedInt32Array = PackedInt32Array()
	indices.resize(upper.length())
	for i: int in upper.length():
		indices[i] = maxi(0, GLYPHS.find(upper[i]))
	var outline: Color = Color(OUTLINE, OUTLINE.a * color.a)
	var x: float = pos.x
	for index: int in indices:
		canvas.draw_texture_rect_region(_outline, Rect2(Vector2(x - 1.0, pos.y - 1.0), Vector2(5, 7)), Rect2(index * 5, 0, 5, 7), outline)
		x += ADVANCE
	x = pos.x
	for index: int in indices:
		canvas.draw_texture_rect_region(tex, Rect2(Vector2(x, pos.y), Vector2(3, 5)), Rect2(index * ADVANCE, 0, 3, 5), color)
		x += ADVANCE
