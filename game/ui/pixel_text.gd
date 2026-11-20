class_name KFPixelText
extends RefCounted
## Draws text with the Pixel Forge fonts, always with a 1 px outline:
## the dense 3x5 font (draw/width) and the 5x7 display font with variable
## glyph widths (draw_big/width_big; metrics in font_big.json).

const FONT_PATH: String = "res://game/assets/generated/ui/font.png"
const OUTLINE_PATH: String = "res://game/assets/generated/ui/font_outline.png"
const BIG_PATH: String = "res://game/assets/generated/ui/font_big.png"
const BIG_OUTLINE_PATH: String = "res://game/assets/generated/ui/font_big_outline.png"
const BIG_META_PATH: String = "res://game/assets/generated/ui/font_big.json"
const GLYPHS: String = " 0123456789:/+-.ABCDEFGHIJKLMNOPQRSTUVWXYZ!?',()%><="
const ADVANCE: int = 4
## Height of a line of the display font (without its outline).
const BIG_HEIGHT: int = 7
const OUTLINE: Color = Color(0.1, 0.08, 0.15, 1.0)

static var _font: Texture2D
static var _outline: Texture2D
static var _big: Texture2D
static var _big_outline: Texture2D
static var _big_widths: PackedInt32Array = PackedInt32Array()
static var _big_cell: int = 7


static func font() -> Texture2D:
	if _font == null:
		_font = load(FONT_PATH)
	return _font


static func width(text: String) -> int:
	return maxi(0, text.length() * ADVANCE - 1)


static func glyph_index(ch: String) -> int:
	return maxi(0, GLYPHS.find(ch))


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
		indices[i] = glyph_index(upper[i])
	var outline: Color = Color(OUTLINE, OUTLINE.a * color.a)
	var x: float = pos.x
	for index: int in indices:
		canvas.draw_texture_rect_region(_outline, Rect2(Vector2(x - 1.0, pos.y - 1.0), Vector2(5, 7)), Rect2(index * 5, 0, 5, 7), outline)
		x += ADVANCE
	x = pos.x
	for index: int in indices:
		canvas.draw_texture_rect_region(tex, Rect2(Vector2(x, pos.y), Vector2(3, 5)), Rect2(index * ADVANCE, 0, 3, 5), color)
		x += ADVANCE


static func _load_big() -> void:
	if _big != null:
		return
	_big = load(BIG_PATH)
	_big_outline = load(BIG_OUTLINE_PATH)
	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(BIG_META_PATH))
	var widths: Array = (meta as Dictionary).get("widths", []) if meta is Dictionary else []
	_big_widths.resize(GLYPHS.length())
	for i: int in GLYPHS.length():
		_big_widths[i] = int(widths[i]) if i < widths.size() else 5
	if meta is Dictionary:
		_big_cell = int((meta as Dictionary).get("cell", 7))


static func big_glyph_width(ch: String) -> int:
	_load_big()
	return _big_widths[glyph_index(ch)]


static func width_big(text: String) -> int:
	_load_big()
	var upper: String = text.to_upper()
	var total: int = 0
	for i: int in upper.length():
		total += _big_widths[glyph_index(upper[i])] + 1
	return maxi(0, total - 1)


## Display font. `shadow` adds a darker copy of the outline 1 px lower.
static func draw_big(canvas: CanvasItem, text: String, pos: Vector2, color: Color, shadow: bool = false) -> void:
	_load_big()
	var upper: String = text.to_upper()
	var count: int = upper.length()
	var indices: PackedInt32Array = PackedInt32Array()
	var xs: PackedFloat32Array = PackedFloat32Array()
	indices.resize(count)
	xs.resize(count)
	var x: float = pos.x
	for i: int in count:
		indices[i] = glyph_index(upper[i])
		xs[i] = x
		x += _big_widths[indices[i]] + 1
	var outline: Color = Color(OUTLINE, OUTLINE.a * color.a)
	var cell_h: float = BIG_HEIGHT + 2
	if shadow:
		var drop: Color = Color(OUTLINE, 0.55 * color.a)
		for i: int in count:
			var w: float = _big_widths[indices[i]] + 2
			canvas.draw_texture_rect_region(_big_outline, Rect2(xs[i] - 1.0, pos.y + 0.0, w, cell_h), Rect2(indices[i] * _big_cell, 0, w, cell_h), drop)
	for i: int in count:
		var w2: float = _big_widths[indices[i]] + 2
		canvas.draw_texture_rect_region(_big_outline, Rect2(xs[i] - 1.0, pos.y - 1.0, w2, cell_h), Rect2(indices[i] * _big_cell, 0, w2, cell_h), outline)
	for i: int in count:
		var w3: float = _big_widths[indices[i]]
		canvas.draw_texture_rect_region(_big, Rect2(xs[i], pos.y, w3, BIG_HEIGHT), Rect2(indices[i] * _big_cell + 1, 1, w3, BIG_HEIGHT), color)


## Display font scaled by an integer factor, centred horizontally on `center.x`
## with its top at `center.y`.
static func draw_big_centered(canvas: CanvasItem, text: String, center: Vector2, color: Color, factor: int = 1, shadow: bool = false) -> void:
	var w: float = width_big(text) * factor
	if factor == 1:
		draw_big(canvas, text, Vector2(roundf(center.x - w * 0.5), roundf(center.y)), color, shadow)
		return
	canvas.draw_set_transform(Vector2(roundf(center.x - w * 0.5), roundf(center.y)), 0.0, Vector2(factor, factor))
	draw_big(canvas, text, Vector2.ZERO, color, shadow)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
