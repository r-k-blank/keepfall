class_name KFPropsView
extends Node2D
## Mode props: spawn tents, waving flags on their stands (or dropped), the
## build-phase barrier and explosion flashes.

const GEN: String = "res://game/assets/generated/"
const FLAG_FRAMES: int = 3

var session: KFSession
var _flag_frames: Array = [[], []]
var _flags: Array[Sprite2D] = []
var _time: float = 0.0
var _flashes: Array[Vector3] = []     # x, y, time left


func setup(source: KFSession) -> void:
	session = source
	z_index = 1
	for team: int in 2:
		var sheet: Texture2D = load(GEN + "flag_%s.png" % KFTeams.NAMES[team])
		var w: int = sheet.get_width() / FLAG_FRAMES
		for i: int in FLAG_FRAMES:
			var region: AtlasTexture = AtlasTexture.new()
			region.atlas = sheet
			region.region = Rect2(i * w, 0, w, sheet.get_height())
			_flag_frames[team].append(region)
	if session.mode == null:
		return
	for team: int in 2:
		var tent: Sprite2D = Sprite2D.new()
		tent.texture = load(GEN + "tent_%s.png" % KFTeams.NAMES[team])
		tent.centered = false
		tent.offset = Vector2(-tent.texture.get_width() * 0.5, -tent.texture.get_height() + 1)
		tent.position = session.mode.spawns[team] + Vector2(0, 0)
		tent.flip_h = team == 1
		tent.z_index = -1
		add_child(tent)
		var flag: Sprite2D = Sprite2D.new()
		flag.centered = false
		add_child(flag)
		_flags.append(flag)


func flag_frame(team: int) -> Texture2D:
	var frames: Array = _flag_frames[team]
	return frames[int(_time * 6.0 + team) % frames.size()]


func flash(pos: Vector2, radius: float) -> void:
	_flashes.append(Vector3(pos.x, pos.y, 0.18))
	if radius > 0.0:
		queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	var m: KFConquest = session.mode
	if m != null:
		for team: int in 2:
			var flag: Sprite2D = _flags[team]
			if not m.has_flags:
				flag.visible = false
				continue
			flag.visible = m.flag_state[team] != KFConquest.Flag.CARRIED
			var tex: Texture2D = flag_frame(team)
			flag.texture = tex
			flag.flip_h = team == 1
			flag.offset = Vector2(-3.0 if team == 0 else -tex.get_width() + 3.0, -tex.get_height())
			flag.position = m.flag_pos[team].round()
			flag.modulate.a = 1.0
			if m.flag_state[team] == KFConquest.Flag.DROPPED and m.flag_timer[team] < 4.0:
				flag.modulate.a = 0.5 if fmod(_time, 0.3) < 0.15 else 1.0
	var i: int = 0
	while i < _flashes.size():
		_flashes[i].z -= delta
		if _flashes[i].z <= 0.0:
			_flashes.remove_at(i)
		else:
			i += 1
	queue_redraw()


func _draw() -> void:
	var m: KFConquest = session.mode
	if m != null and m.phase == KFConquest.Phase.BUILD:
		var h: float = session.world.height * KFBlocks.TILE
		var x0: float = m.mid_x - KFConquest.BARRIER_HALF
		var w: float = KFConquest.BARRIER_HALF * 2.0
		draw_rect(Rect2(x0, 0, w, h), Color(0.55, 0.8, 1.0, 0.12))
		var stripe: float = fmod(_time * 20.0, 16.0)
		var y: float = -16.0 + stripe
		while y < h:
			draw_rect(Rect2(x0, y, w, 2), Color(0.7, 0.9, 1.0, 0.18))
			y += 16.0
		draw_rect(Rect2(x0, 0, 1, h), Color(0.75, 0.92, 1.0, 0.5))
		draw_rect(Rect2(x0 + w - 1.0, 0, 1, h), Color(0.75, 0.92, 1.0, 0.5))
	for f: Vector3 in _flashes:
		var r: float = KFCombat.BOMB_RADIUS * (1.2 - f.z * 2.0)
		draw_circle(Vector2(f.x, f.y), r, Color(1.0, 0.95, 0.7, f.z * 3.5))
