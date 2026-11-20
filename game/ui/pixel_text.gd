class_name KFPixelText
extends RefCounted
## Draws text with the 3x5 Pixel Forge font and a 1 px outline.

const FONT_PATH: String = "res://game/assets/generated/ui/font.png"
const GLYPHS: String = " 0123456789:/+-.ABCDEFGHIJKLMNOPQRSTUVWXYZ!?',()%><="
const ADVANCE: int = 4
const OUTLINE: Color = Color(0.1, 0.08, 0.15, 1.0)
const OFFSETS: Array[Vector2] = [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]

static var _font: Texture2D


static func font() -> Texture2D:
	if _font == null:
		_font = load(FONT_PATH)
	return _font


static func width(text: String) -> int:
	return maxi(0, text.length() * ADVANCE - 1)


static func draw(canvas: CanvasItem, text: String, pos: Vector2, color: Color) -> void:
	var tex: Texture2D = font()
	var upper: String = text.to_upper()
	for pass_index: int in 2:
		var x: float = pos.x
		for ch: String in upper:
			var index: int = maxi(0, GLYPHS.find(ch))
			var src: Rect2 = Rect2(index * ADVANCE, 0, 3, 5)
			if pass_index == 0:
				for o: Vector2 in OFFSETS:
					canvas.draw_texture_rect_region(tex, Rect2(Vector2(x, pos.y) + o, Vector2(3, 5)), src, OUTLINE)
			else:
				canvas.draw_texture_rect_region(tex, Rect2(Vector2(x, pos.y), Vector2(3, 5)), src, color)
			x += ADVANCE
