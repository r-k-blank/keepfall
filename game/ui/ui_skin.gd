class_name KFUISkin
extends RefCounted
## Pixel Forge UI kit: nine-slice panels, plates and buttons, plus ribbons.
## Margins must match NINE in tools/pixelforge/uikit.py.

const UI_DIR: String = "res://game/assets/generated/ui/"
## Frame texture -> [left, top, right, bottom] margins in art pixels.
const MARGINS: Dictionary = {
	"panel": [4, 4, 4, 4],
	"plate": [3, 3, 3, 3],
	"btn": [3, 3, 3, 4],
	"btn_hot": [3, 3, 3, 4],
	"btn_sel": [3, 3, 3, 4],
	"btn_go": [3, 3, 3, 4],
	"btn_down": [3, 3, 3, 4],
}
const GOLD: Color = Color(1.0, 0.84, 0.37)

static var _textures: Dictionary = {}


static func texture(name: String) -> Texture2D:
	if not _textures.has(name):
		_textures[name] = load(UI_DIR + name + ".png")
	return _textures[name]


## Draws a nine-slice frame; the centre and edges stretch, corners stay crisp.
static func frame(canvas: CanvasItem, name: String, rect: Rect2, modulate: Color = Color.WHITE) -> void:
	var tex: Texture2D = texture(name)
	var m: Array = MARGINS[name]
	RenderingServer.canvas_item_add_nine_patch(canvas.get_canvas_item(), rect.abs(), Rect2(Vector2.ZERO, tex.get_size()),
		tex.get_rid(), Vector2(m[0], m[1]), Vector2(m[2], m[3]),
		RenderingServer.NINE_PATCH_STRETCH, RenderingServer.NINE_PATCH_STRETCH, true, modulate)


static func panel(canvas: CanvasItem, rect: Rect2, alpha: float = 1.0) -> void:
	frame(canvas, "panel", rect, Color(1, 1, 1, alpha))


static func plate(canvas: CanvasItem, rect: Rect2, alpha: float = 1.0) -> void:
	frame(canvas, "plate", rect, Color(1, 1, 1, alpha))


## Top of the text inside a button face (the bottom 3 px are the lip).
static func text_top(rect: Rect2, text_height: float, pressed: bool) -> float:
	return roundf(rect.position.y + (rect.size.y - 3.0) * 0.5 - text_height * 0.5) + (1.0 if pressed else 0.0)


## A dark band with gold rules and soft ends, behind announcements.
static func ribbon(canvas: CanvasItem, center: Vector2, half_width: float, height: float, alpha: float) -> void:
	var top: float = roundf(center.y - height * 0.5)
	var fade: float = 14.0
	var band: Color = Color(0.07, 0.05, 0.1, 0.62 * alpha)
	var rule: Color = Color(GOLD, 0.75 * alpha)
	var x0: float = roundf(center.x - half_width)
	var x1: float = roundf(center.x + half_width)
	canvas.draw_rect(Rect2(x0, top, x1 - x0, height), band)
	canvas.draw_rect(Rect2(x0, top, x1 - x0, 1), rule)
	canvas.draw_rect(Rect2(x0, top + height - 1, x1 - x0, 1), rule)
	var steps: int = int(fade)
	for i: int in steps:
		var k: float = 1.0 - float(i + 1) / float(steps + 1)
		k *= k
		var w: float = 1.0
		var c: Color = Color(band, band.a * k)
		var r: Color = Color(rule, rule.a * k)
		for x: float in [x0 - (i + 1) * w, x1 + i * w]:
			canvas.draw_rect(Rect2(x, top, w, height), c)
			canvas.draw_rect(Rect2(x, top, w, 1), r)
			canvas.draw_rect(Rect2(x, top + height - 1, w, 1), r)


## A thin framed progress bar.
static func bar(canvas: CanvasItem, rect: Rect2, fraction: float, fill: Color) -> void:
	canvas.draw_rect(rect, Color(0.1, 0.08, 0.15, 0.9))
	var inner: Rect2 = rect.grow(-1.0)
	canvas.draw_rect(inner, Color(0.22, 0.17, 0.25))
	var w: float = roundf(inner.size.x * clampf(fraction, 0.0, 1.0))
	if w > 0.0:
		canvas.draw_rect(Rect2(inner.position, Vector2(w, inner.size.y)), fill)
		canvas.draw_rect(Rect2(inner.position, Vector2(w, 1)), fill.lightened(0.35))
