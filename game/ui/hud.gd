class_name KFHud
extends Control
## Health, resources, Conquest score and timer, kill feed, announcements and
## the respawn countdown. Reads the focused player and the session; reacts to
## session events through consume().

const UI_DIR: String = "res://game/assets/generated/ui/"
const TEXT: Color = Color(0.98, 0.96, 0.9)
const DIM: Color = Color(0.73, 0.68, 0.6)
const GOLD: Color = Color(1.0, 0.84, 0.37)
const FEED_TIME: float = 5.0

var player: KFPlayerSim
var session: KFSession
var show_fps: bool = true
var show_special: bool = false
var net_status: String = ""
var _tip: String = ""
## Redraws per second; text drawing is the costliest UI work on weak phones.
var redraw_rate: float = 20.0
## The camera's view of the world in art pixels (UI pixels match art pixels).
var view_rect: Rect2 = Rect2()
var _redraw_wait: float = 0.0
var _tip_time: float = 0.0
var _tex: Dictionary = {}
var _keys: PackedStringArray = ["wood", "stone", "gold"]
var _feed: Array[Dictionary] = []
var _banner: String = ""
var _banner_color: Color = TEXT
var _banner_time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for key: String in ["icon_wood", "icon_stone", "icon_gold", "heart_full", "heart_half", "heart_empty",
			"icon_flag_red", "icon_flag_blue", "icon_kill", "icon_rush", "icon_rope", "icon_scaffold"]:
		_tex[key] = load(UI_DIR + key + ".png")


func consume(events: Array[Dictionary]) -> void:
	if session == null:
		return
	var me: int = player.id if player != null else -1
	var my_team: int = player.team if player != null else 0
	for e: Dictionary in events:
		match String(e["type"]):
			"killed":
				var victim: KFPlayerSim = session.player_by_id(int(e["victim"]))
				var killer: KFPlayerSim = session.player_by_id(int(e["killer"]))
				_feed.append({"killer": killer, "victim": victim, "t": FEED_TIME})
				if _feed.size() > 4:
					_feed.pop_front()
				if killer != null and killer.id == me:
					_announce("YOU DEFEATED %s" % victim.name, GOLD, 1.6)
			"phase":
				var goal_text: String = "WAR! TAKE THEIR FLAG"
				if session.mode is KFSiege:
					goal_text = "WAR! DESTROY THE THRONE" if my_team != KFSiege.DEFENDERS else "WAR! GUARD THE THRONE"
				_announce(goal_text, TEXT, 2.5)
			"flag_taken":
				var t: int = int(e["team"])
				_announce("YOUR FLAG WAS TAKEN!" if t == my_team else "ENEMY FLAG TAKEN!", KFTeams.COLORS[t].lightened(0.2), 2.2)
			"flag_returned":
				_announce("%s FLAG RETURNED" % KFTeams.LABELS[int(e["team"])], DIM, 1.8)
			"flag_dropped":
				_announce("%s FLAG DROPPED" % KFTeams.LABELS[int(e["team"])], DIM, 1.8)
			"flag_captured":
				var scorer: int = int(e["team"])
				_announce("%s SCORES!" % KFTeams.LABELS[scorer], KFTeams.COLORS[scorer].lightened(0.25), 2.8)
			"round_won":
				var rw: int = int(e["team"])
				if rw < 0:
					_announce("DRAW ROUND", DIM, 2.2)
				else:
					_announce("YOU WIN THE ROUND!" if rw == my_team else "ROUND LOST", KFTeams.COLORS[rw].lightened(0.25), 2.2)
			"round_start":
				_announce("ROUND %d - FIGHT!" % int(e["round"]), TEXT, 1.6)


func show_tip(text: String) -> void:
	_tip = text
	_tip_time = 6.0


func _announce(text: String, color: Color, seconds: float) -> void:
	_redraw_wait = 0.0
	_banner = text
	_banner_color = color
	_banner_time = seconds


func _process(delta: float) -> void:
	_banner_time = maxf(0.0, _banner_time - delta)
	_tip_time = maxf(0.0, _tip_time - delta)
	var i: int = 0
	while i < _feed.size():
		_feed[i]["t"] = float(_feed[i]["t"]) - delta
		if float(_feed[i]["t"]) <= 0.0:
			_feed.remove_at(i)
		else:
			i += 1
	_redraw_wait -= delta
	if _redraw_wait <= 0.0:
		_redraw_wait = 1.0 / redraw_rate
		queue_redraw()


func _draw() -> void:
	if player == null:
		return
	_draw_danger()
	_draw_health()
	if player.cls == KFClasses.BUILDER or session == null or session.mode == null:
		_draw_resources()
	if session != null and session.mode != null:
		_draw_score(session.mode)
		_draw_flag_markers(session.mode)
	_draw_feed()
	if _banner_time > 0.0:
		var a: float = clampf(_banner_time * 2.0, 0.0, 1.0)
		var c: Color = _banner_color
		c.a = a
		_text_big(_banner, Vector2(size.x * 0.5, 54.0), 2, c)
	if _tip_time > 0.0 and player.alive:
		var w: float = KFPixelText.width(_tip) + 12.0
		var a: float = clampf(_tip_time, 0.0, 1.0)
		var r: Rect2 = Rect2(roundf(size.x * 0.5 - w * 0.5), 36, w, 11)
		draw_rect(r, Color(0.1, 0.08, 0.14, 0.75 * a))
		draw_rect(r.grow(-0.5), Color(1.0, 0.84, 0.37, 0.8 * a), false, 1.0)
		KFPixelText.draw(self, _tip, r.position + Vector2(6, 3), Color(0.98, 0.96, 0.9, a))
	if not player.alive:
		_text_big("RESPAWN IN %d" % ceili(maxf(0.0, player.respawn_timer)), Vector2(size.x * 0.5, 74.0), 2, TEXT)
	if show_special and player.alive:
		var tex: Texture2D = _tex[["icon_rush", "icon_rope", "icon_scaffold"][player.cls]]
		var at: Vector2 = Vector2(6, size.y - 18)
		var ready: bool = player.special_cd <= 0.0
		draw_texture(tex, at, Color.WHITE if ready else Color(0.45, 0.45, 0.5))
		var label: String = "E " + (KFClasses.SPECIAL_NAMES[player.cls] if ready else "%d" % ceili(player.special_cd))
		KFPixelText.draw(self, label, at + Vector2(tex.get_width() + 3, 3), TEXT if ready else DIM)
	if net_status != "":
		KFPixelText.draw(self, net_status, Vector2(5, size.y - 9), Color(0.7, 0.9, 1.0))
	if show_fps:
		var fps: String = "%d FPS" % Engine.get_frames_per_second()
		KFPixelText.draw(self, fps, Vector2(size.x - KFPixelText.width(fps) - 5, size.y - 9), Color(0.75, 0.9, 0.75))


## Red edges when the player is hit, a slow pulse when nearly dead.
func _draw_danger() -> void:
	if not player.alive:
		return
	var a: float = 0.0
	if player.hurt_flash > 0.0:
		a = player.hurt_flash * 2.5
	if player.health <= maxi(2, player.max_health / 4):
		a = maxf(a, 0.18 + 0.12 * sin(Time.get_ticks_msec() / 160.0))
	if a <= 0.01:
		return
	var c: Color = Color(0.85, 0.08, 0.1, clampf(a, 0.0, 0.6))
	for i: int in 4:
		var w: float = 6.0 - i * 1.5
		var cc: Color = Color(c, c.a * (1.0 - i * 0.25))
		draw_rect(Rect2(0, 0, size.x, w), cc)
		draw_rect(Rect2(0, size.y - w, size.x, w), cc)
		draw_rect(Rect2(0, 0, w, size.y), cc)
		draw_rect(Rect2(size.x - w, 0, w, size.y), cc)


func _draw_health() -> void:
	var hearts: int = ceili(player.max_health / 2.0)
	var hp: int = maxi(0, player.health)
	for i: int in hearts:
		var key: String = "heart_empty"
		if hp >= (i + 1) * 2:
			key = "heart_full"
		elif hp == i * 2 + 1:
			key = "heart_half"
		draw_texture(_tex[key], Vector2(4 + i * 9, 4))


func _draw_resources() -> void:
	var x: float = 5.0
	for key: String in _keys:
		var icon: Texture2D = _tex["icon_" + key]
		draw_texture(icon, Vector2(x, 14))
		var value: String = str(int(player.inventory.get(key, 0)))
		KFPixelText.draw(self, value, Vector2(x + icon.get_width() + 2, 16), TEXT)
		x += icon.get_width() + 6 + KFPixelText.width(value) + 4


func _draw_score(m: KFConquest) -> void:
	var cx: float = size.x * 0.5
	if m is KFSiege:
		_draw_siege(m as KFSiege, cx)
		return
	var red: String = str(m.score[0])
	var blue: String = str(m.score[1])
	draw_rect(Rect2(cx - 42, 2, 84, 20), Color(0.1, 0.08, 0.14, 0.55))
	draw_texture(_tex["icon_flag_red"], Vector2(cx - 40, 4))
	_text_big(red, Vector2(cx - 22, 6), 2, KFTeams.COLORS[0].lightened(0.2))
	KFPixelText.draw(self, ":", Vector2(cx - 1, 8), TEXT)
	_text_big(blue, Vector2(cx + 22, 6), 2, KFTeams.COLORS[1].lightened(0.2))
	draw_texture(_tex["icon_flag_blue"], Vector2(cx + 31, 4))
	if not m.has_flags:
		var duel: KFDuel = m as KFDuel
		var secs_r: int = ceili(maxf(0.0, m.time_left))
		var label_r: String = "ROUND %d  %d:%02d" % [duel.round_number if duel != null else 1, secs_r / 60, secs_r % 60]
		KFPixelText.draw(self, label_r, Vector2(cx - KFPixelText.width(label_r) * 0.5, 25), TEXT if secs_r > 10 else Color(1.0, 0.5, 0.4))
		return
	var secs: int = ceili(maxf(0.0, m.time_left))
	var clock: String = "%d:%02d" % [secs / 60, secs % 60]
	var label: String = clock
	var color: Color = TEXT
	if m.phase == KFConquest.Phase.BUILD:
		label = "BUILD " + clock
		color = Color(0.7, 0.9, 1.0)
	elif m.phase == KFConquest.Phase.WAR and secs <= 30:
		color = Color(1.0, 0.5, 0.4)
	KFPixelText.draw(self, label, Vector2(cx - KFPixelText.width(label) * 0.5, 25), color)
	for team: int in 2:
		if m.flag_state[team] != KFConquest.Flag.HOME:
			var icon: Texture2D = _tex["icon_flag_" + KFTeams.NAMES[team]]
			var x: float = cx - 52 if team == 0 else cx + 44
			if fmod(Time.get_ticks_msec() / 1000.0, 0.6) < 0.4:
				draw_texture(icon, Vector2(x, 10), Color(1, 1, 1, 0.8))


## Arrows at the screen edge toward flags that are out of view, with the
## distance in tiles, so the objective is never lost.
func _draw_flag_markers(m: KFConquest) -> void:
	if view_rect.size == Vector2.ZERO or m.phase != KFConquest.Phase.WAR or not m.has_flags:
		return
	var center: Vector2 = view_rect.get_center()
	for team: int in 2:
		var at: Vector2 = m.flag_pos[team] + Vector2(0, -8)
		if view_rect.grow(-6.0).has_point(at):
			continue
		var dir: Vector2 = (at - center).normalized()
		var half: Vector2 = size * 0.5 - Vector2(16, 18)
		var t: float = minf(absf(half.x / dir.x) if dir.x != 0.0 else INF, absf(half.y / dir.y) if dir.y != 0.0 else INF)
		var spot: Vector2 = (size * 0.5 + dir * t).round()
		var color: Color = KFTeams.COLORS[team]
		var tip: Vector2 = spot + dir * 9.0
		var side: Vector2 = Vector2(-dir.y, dir.x) * 4.0
		draw_colored_polygon(PackedVector2Array([tip, spot + dir * 4.0 + side, spot + dir * 4.0 - side]), color)
		var icon: Texture2D = _tex["icon_flag_" + KFTeams.NAMES[team]]
		draw_texture(icon, (spot - icon.get_size() * 0.5).round())
		var tiles: String = str(int(at.distance_to(center) / KFBlocks.TILE))
		KFPixelText.draw(self, tiles, (spot + Vector2(-KFPixelText.width(tiles) * 0.5, 6)).round(), color.lightened(0.4))


func _draw_siege(m: KFSiege, cx: float) -> void:
	var pct: int = roundi(100.0 * m.throne_hp() / maxf(1.0, m.throne_hp_max))
	var line1: String = "THRONE %d%%" % pct
	var line2: String = "TICKETS %d" % maxi(0, m.tickets)
	var secs: int = ceili(maxf(0.0, m.time_left))
	var clock: String = ("BUILD " if m.phase == KFConquest.Phase.BUILD else "") + "%d:%02d" % [secs / 60, secs % 60]
	draw_rect(Rect2(cx - 50, 2, 100, 30), Color(0.1, 0.08, 0.14, 0.55))
	KFPixelText.draw(self, line1, Vector2(cx - 46, 6), Color(1.0, 0.84, 0.37))
	draw_rect(Rect2(cx - 46, 13, 92, 3), Color(0.2, 0.16, 0.22))
	draw_rect(Rect2(cx - 46, 13, 92.0 * pct / 100.0, 3), KFTeams.COLORS[m.DEFENDERS])
	KFPixelText.draw(self, line2, Vector2(cx - 46, 19), KFTeams.COLORS[m.attackers()].lightened(0.3))
	KFPixelText.draw(self, clock, Vector2(cx + 46 - KFPixelText.width(clock), 19), TEXT)


func _draw_feed() -> void:
	var y: float = 5.0
	for entry: Dictionary in _feed:
		var killer: KFPlayerSim = entry["killer"]
		var victim: KFPlayerSim = entry["victim"]
		var a: float = clampf(float(entry["t"]), 0.0, 1.0)
		var right: float = size.x - 20.0
		var vw: int = KFPixelText.width(victim.name)
		KFPixelText.draw(self, victim.name, Vector2(right - vw, y), KFTeams.COLORS[victim.team].lightened(0.3) * Color(1, 1, 1, a))
		var icon: Texture2D = _tex["icon_kill"]
		var ix: float = right - vw - icon.get_width() - 2
		draw_texture(icon, Vector2(ix, y - 1), Color(1, 1, 1, a))
		if killer != null:
			var kw: int = KFPixelText.width(killer.name)
			KFPixelText.draw(self, killer.name, Vector2(ix - kw - 2, y), KFTeams.COLORS[killer.team].lightened(0.3) * Color(1, 1, 1, a))
		y += 9.0


## Pixel text scaled by an integer factor, centred on `center`.
func _text_big(text: String, center: Vector2, factor: int, color: Color) -> void:
	var w: float = KFPixelText.width(text) * factor
	draw_set_transform(Vector2(roundf(center.x - w * 0.5), roundf(center.y)), 0.0, Vector2(factor, factor))
	KFPixelText.draw(self, text, Vector2.ZERO, color)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
