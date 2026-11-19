class_name KFTargetMarker
extends Node2D
## Outlines the cell the player's tool will act on: pulsing white when the
## action is valid, red when it is not.

var _cell: Vector2i = Vector2i.ZERO
var _valid: bool = false
var _active: bool = false
var _time: float = 0.0


func _ready() -> void:
	z_index = 30


func sync(p: KFPlayerSim, delta: float) -> void:
	_time += delta
	var changed: bool = _active != p.aim_active or _cell != p.aim_cell or _valid != p.aim_valid
	_active = p.aim_active
	_cell = p.aim_cell
	_valid = p.aim_valid
	if changed or _active:
		queue_redraw()


func _draw() -> void:
	if not _active:
		return
	var t: float = KFBlocks.TILE
	var origin: Vector2 = Vector2(_cell.x * t, _cell.y * t)
	var color: Color = Color(1, 1, 1, 0.55 + 0.35 * sin(_time * 9.0)) if _valid else Color(1.0, 0.36, 0.3, 0.85)
	var shadow: Color = Color(0.1, 0.08, 0.15, 0.6)
	draw_rect(Rect2(origin + Vector2(-0.5, -0.5), Vector2(t + 1, t + 1)), shadow, false, 1.0)
	draw_rect(Rect2(origin + Vector2(0.5, 0.5), Vector2(t - 1, t - 1)), color, false, 1.0)
	if not _valid:
		draw_line(origin + Vector2(2, 2), origin + Vector2(t - 2, t - 2), color, 1.0)
		draw_line(origin + Vector2(t - 2, 2), origin + Vector2(2, t - 2), color, 1.0)
