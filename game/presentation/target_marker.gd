class_name KFTargetMarker
extends Node2D
## Shows what the focused player is about to do: the target cell (pulsing
## white when valid, red when not), the ghost of a blueprint, or the arc of an
## arrow being drawn with a manual aim.

var session: KFSession
var _player: KFPlayerSim
var _time: float = 0.0


func _ready() -> void:
	z_index = 30


func sync(p: KFPlayerSim, delta: float) -> void:
	_time += delta
	_player = p
	queue_redraw()


func _draw() -> void:
	if _player == null or not _player.alive:
		return
	if _player.cls == KFClasses.ARCHER and _player.charging and _player.aim_manual:
		_draw_arc()
		return
	if not _player.aim_active:
		return
	var item: int = _player.current_item()
	if KFItems.is_blueprint(item):
		_draw_ghost(KFItems.blueprint_index(item))
		return
	_draw_cell(_player.aim_cell, _player.aim_valid)


func _color(valid: bool) -> Color:
	return Color(1, 1, 1, 0.55 + 0.35 * sin(_time * 9.0)) if valid else Color(1.0, 0.36, 0.3, 0.85)


func _draw_cell(cell: Vector2i, valid: bool) -> void:
	var t: float = KFBlocks.TILE
	var origin: Vector2 = Vector2(cell.x * t, cell.y * t)
	var color: Color = _color(valid)
	draw_rect(Rect2(origin + Vector2(-0.5, -0.5), Vector2(t + 1, t + 1)), Color(0.1, 0.08, 0.15, 0.6), false, 1.0)
	draw_rect(Rect2(origin + Vector2(0.5, 0.5), Vector2(t - 1, t - 1)), color, false, 1.0)
	if not valid:
		draw_line(origin + Vector2(2, 2), origin + Vector2(t - 2, t - 2), color, 1.0)
		draw_line(origin + Vector2(t - 2, 2), origin + Vector2(2, t - 2), color, 1.0)


func _draw_ghost(index: int) -> void:
	var t: float = KFBlocks.TILE
	var valid: bool = _player.aim_valid
	var fill: Color = Color(0.55, 0.85, 1.0, 0.28) if valid else Color(1.0, 0.4, 0.35, 0.28)
	var edge: Color = Color(0.7, 0.92, 1.0, 0.75) if valid else Color(1.0, 0.45, 0.4, 0.8)
	for e: Vector3i in KFBlueprints.cells(index, _player.aim_cell, _player.team, _player.team == 1):
		var r: Rect2 = Rect2(e.x * t, e.y * t, t, t)
		draw_rect(r, fill)
		draw_rect(r.grow(-0.5), edge, false, 1.0)
		if KFBlocks.door_team(e.z) >= 0:
			draw_rect(Rect2(e.x * t + 2, e.y * t + 3, t - 4, 2), KFTeams.COLORS[_player.team] * Color(1, 1, 1, 0.8))


func _draw_arc() -> void:
	var stage: int = KFCombat.bow_stage(_player.charge)
	var speed: float = KFCombat.ARROW_SPEED[stage]
	var pos: Vector2 = _player.chest() + _player.aim_dir * 4.0
	var vel: Vector2 = _player.aim_dir * speed
	var dt: float = 1.0 / 60.0
	var color: Color = Color(1, 1, 1, 0.75)
	for i: int in 50:
		vel.y += KFProjectile.ARROW_GRAVITY * dt
		pos += vel * dt
		var cell: Vector2i = KFWorldGrid.cell_at(pos)
		if session != null and KFBlocks.blocks_team(session.world.get_block(cell.x, cell.y), _player.team):
			break
		if i % 4 == 3:
			color.a = 0.75 * (1.0 - i / 60.0)
			draw_rect(Rect2(pos.round(), Vector2(1, 1)), color)
