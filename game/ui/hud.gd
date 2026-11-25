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
var _keys: PackedStringArray = ["wood", "stone", "iron", "coal", "gold"]
## The engine the player crews, or could crew from here.
var crewed: KFMachine = null
var near_engine: KFMachine = null
var touch_ui: bool = false
var _feed: Array[Dictionary] = []
var _banner: String = ""
var _banner_color: Color = TEXT
var _banner_time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for key: String in ["icon_wood", "icon_stone", "icon_gold", "icon_coal", "icon_iron", "heart_full", "heart_half", "heart_empty",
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
			"lesson":
				if String(e["id"]) == "done":
					_announce("TRAINING COMPLETE!", GOLD, 3.0)
				else:
					_announce("WELL DONE!", Color(0.6, 0.95, 0.55), 1.4)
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
		_ribbon_text(_banner, 58.0, c, a)
	if _tip_time > 0.0 and player.alive:
		var w: float = KFPixelText.width(_tip) + 12.0
		var a: float = clampf(_tip_time, 0.0, 1.0)
		var r: Rect2 = Rect2(roundf(size.x * 0.5 - w * 0.5), 38, w, 12)
		KFUISkin.plate(self, r, a)
		draw_rect(Rect2(r.position.x + 2, r.position.y + 1, 2, r.size.y - 2), Color(GOLD, 0.9 * a))
		KFPixelText.draw(self, _tip, r.position + Vector2(7, 4), Color(TEXT, a))
	_draw_engine_hint()
	if not player.alive:
		_ribbon_text("RESPAWN IN %d" % ceili(maxf(0.0, player.respawn_timer)), 82.0, TEXT, 1.0)
	if show_special and player.alive:
		var tex: Texture2D = _tex[["icon_rush", "icon_rope", "icon_scaffold"][player.cls]]
		var ready: bool = player.special_cd <= 0.0
		var label: String = "E " + (KFClasses.SPECIAL_NAMES[player.cls] if ready else "%d" % ceili(player.special_cd))
		var box: Rect2 = Rect2(3, size.y - 19, tex.get_width() + KFPixelText.width(label) + 12, 16)
		KFUISkin.plate(self, box)
		draw_texture(tex, Vector2(box.position.x + 3, roundf(box.get_center().y - tex.get_height() * 0.5)), Color.WHITE if ready else Color(0.45, 0.45, 0.5))
		KFPixelText.draw(self, label, Vector2(box.position.x + tex.get_width() + 6, box.position.y + 6), TEXT if ready else DIM)
	if net_status != "":
		var nw: float = KFPixelText.width(net_status) + 8.0
		KFUISkin.plate(self, Rect2(2, 30, nw, 10), 0.8)
		KFPixelText.draw(self, net_status, Vector2(6, 33), Color(0.7, 0.9, 1.0))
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
	var with_resources: bool = player.cls == KFClasses.BUILDER or session == null or session.mode == null
	var w: float = hearts * 9.0 + 5.0
	if with_resources:
		w = maxf(w, _resources_width() + 6.0)
	KFUISkin.plate(self, Rect2(2, 2, w, 24.0 if with_resources else 13.0))
	for i: int in hearts:
		var key: String = "heart_empty"
		if hp >= (i + 1) * 2:
			key = "heart_full"
		elif hp == i * 2 + 1:
			key = "heart_half"
		draw_texture(_tex[key], Vector2(4 + i * 9, 4))


func _resources_width() -> float:
	var total: float = 0.0
	for key: String in _keys:
		var icon: Texture2D = _tex["icon_" + key]
		total += icon.get_width() + 6 + KFPixelText.width(str(player.supply(key))) + 4
	return total - 4.0


func _draw_resources() -> void:
	var x: float = 5.0
	for key: String in _keys:
		var icon: Texture2D = _tex["icon_" + key]
		draw_texture(icon, Vector2(x, 14))
		var value: String = str(player.supply(key))
		KFPixelText.draw(self, value, Vector2(x + icon.get_width() + 2, 16), TEXT)
		x += icon.get_width() + 6 + KFPixelText.width(value) + 4


## Prompt to take a siege engine, and how to work it once seated.
func _draw_engine_hint() -> void:
	if not player.alive:
		return
	var text: String = ""
	if crewed != null:
		match crewed.kind:
			KFMachine.Kind.RAM:
				text = "HOLD TO BATTER. MOVE TO PUSH"
			_:
				text = "HOLD TO WIND UP, AIM, RELEASE. MOVE TO PUSH"
		if not touch_ui:
			text += ". R TO LEAVE"
	elif near_engine != null and player.carrying < 0:
		text = ("TAP THE HAND: " if touch_ui else "R: ") + "CREW THE " + KFMachine.LABELS[near_engine.kind]
	if text == "":
		return
	var w: float = KFPixelText.width(text) + 12.0
	var r: Rect2 = Rect2(roundf(size.x * 0.5 - w * 0.5), size.y - 52.0, w, 12)
	KFUISkin.plate(self, r, 0.9)
	KFPixelText.draw(self, text, r.position + Vector2(6, 4), GOLD)


## Lesson texts: id -> [keyboard and mouse, touch].
const LESSONS: Dictionary = {
	"move": ["WALK WITH A AND D TO THE MARKER", "DRAG THE JOYSTICK TO WALK TO THE MARKER"],
	"jump": ["JUMP OVER THE ROCK WITH SPACE", "TAP THE ARROW BUTTON TO JUMP THE ROCK"],
	"ladder": ["CLIMB THE LADDER: HOLD W", "CLIMB THE LADDER: PUSH THE JOYSTICK UP"],
	"walljump": ["JUMP AT THE WALL, THEN JUMP AGAIN TO HOP UP", "JUMP AT THE WALL, THEN JUMP AGAIN TO HOP UP"],
	"slash": ["CLICK TO SLASH THE DUMMY", "TAP THE BIG BUTTON TO SLASH THE DUMMY"],
	"charge": ["HOLD CLICK, THEN RELEASE: A CHARGED SLASH BREAKS WOOD", "HOLD THE BIG BUTTON, RELEASE: A CHARGED SLASH BREAKS WOOD"],
	"block": ["HOLD RIGHT CLICK TO RAISE YOUR SHIELD AND BLOCK ARROWS", "HOLD THE SHIELD BUTTON TO BLOCK ARROWS"],
	"bomb": ["PRESS 2 FOR A BOMB, CLICK TO THROW IT AT THE GATE", "PICK THE BOMB BELOW, TAP THE BIG BUTTON TO THROW IT"],
	"shoot": ["HOLD CLICK TO DRAW, AIM WITH THE MOUSE, RELEASE", "HOLD THE BIG BUTTON, DRAG TO AIM, RELEASE"],
	"tree": ["ARCHERS CLIMB TREES: HOLD W AT THE TRUNK", "ARCHERS CLIMB TREES: JOYSTICK UP AT THE TRUNK"],
	"rope": ["PRESS E FOR A ROPE ARROW, THEN CLIMB TO THE CLIFF TOP", "TAP THE SMALL TOP BUTTON FOR A ROPE ARROW, THEN CLIMB IT"],
	"dagger": ["RIGHT CLICK STABS WITH YOUR DAGGER", "THE SECOND BUTTON STABS WITH YOUR DAGGER"],
	"dig": ["HOLD CLICK ON THE DIRT TO DIG THROUGH IT", "TOUCH AND HOLD THE DIRT TO DIG THROUGH IT"],
	"bridge": ["PICK A BLOCK WITH 2, CLICK OVER THE PIT TO BRIDGE IT", "PICK A BLOCK BELOW, TAP OVER THE PIT TO BRIDGE IT"],
	"tower": ["TAB SHOWS PAGE 2. PICK THE TOWER PLAN, CLICK THE GROUND", "FLIP THE HOTBAR PAGE, PICK THE TOWER PLAN, TAP THE GROUND"],
	"engine": ["PICK THE CATAPULT, PLACE IT, THEN PRESS R TO CREW IT", "PICK THE CATAPULT, PLACE IT, TAP THE HAND TO CREW IT"],
	"fire": ["HOLD CLICK TO WIND UP, AIM AT THE WALL, RELEASE", "HOLD THE BIG BUTTON, DRAG TO AIM AT THE WALL, RELEASE"],
	"finish": ["WELL DONE! WALK TO THE LAST MARKER (R LEAVES AN ENGINE)", "WELL DONE! WALK TO THE LAST MARKER"],
}


static func lesson_text(id: String, touch: bool) -> String:
	var texts: Array = LESSONS.get(id, ["", ""])
	return String(texts[1 if touch else 0])


## Lesson card at the top and a bouncing marker over the goal.
func _draw_training(m: KFTraining) -> void:
	var cx: float = floorf(size.x * 0.5)
	var lesson: Dictionary = m.current()
	var text: String = lesson_text(String(lesson["id"]), touch_ui)
	var title: String = "LESSON %d / %d" % [mini(m.lesson_index + 1, m.lessons.size()), m.lessons.size()]
	if lesson.has("count"):
		title += "   %d / %d" % [mini(m.progress, int(lesson["count"])), int(lesson["count"])]
	var w: float = maxf(KFPixelText.width(text), KFPixelText.width_big(title)) + 16.0
	var box: Rect2 = Rect2(roundf(cx - w * 0.5), 3, w, 23)
	KFUISkin.plate(self, box)
	KFPixelText.draw_big_centered(self, title, Vector2(cx, box.position.y + 3), GOLD)
	KFPixelText.draw(self, text, Vector2(roundf(cx - KFPixelText.width(text) * 0.5), box.position.y + 14), TEXT)
	if view_rect.size == Vector2.ZERO or m.phase == KFConquest.Phase.ENDED:
		return
	var at: Vector2 = (lesson["at"] as Vector2) - view_rect.position
	var bob: float = roundf(sin(Time.get_ticks_msec() / 150.0) * 2.0)
	if Rect2(Vector2(8, 30), size - Vector2(16, 40)).has_point(at):
		var tip: Vector2 = (at + Vector2(0, -6 + bob)).round()
		draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-5, -7), tip + Vector2(5, -7)]), Color(0.1, 0.08, 0.15))
		draw_colored_polygon(PackedVector2Array([tip + Vector2(0, -1.5), tip + Vector2(-3.5, -6), tip + Vector2(3.5, -6)]), GOLD)
		draw_rect(Rect2(tip + Vector2(-1, -13), Vector2(3, 7)), Color(0.1, 0.08, 0.15))
		draw_rect(Rect2(tip + Vector2(0, -12), Vector2(1, 6)), GOLD)
		return
	var center: Vector2 = size * 0.5
	var dir: Vector2 = (at - center).normalized()
	var half: Vector2 = size * 0.5 - Vector2(14, 20)
	var t: float = minf(absf(half.x / dir.x) if dir.x != 0.0 else INF, absf(half.y / dir.y) if dir.y != 0.0 else INF)
	var spot: Vector2 = (center + dir * t).round()
	var side: Vector2 = Vector2(-dir.y, dir.x) * 5.0
	draw_colored_polygon(PackedVector2Array([spot + dir * 9.0, spot + side, spot - side]), GOLD)


func _draw_score(m: KFConquest) -> void:
	if m is KFTraining:
		_draw_training(m as KFTraining)
		return
	var cx: float = size.x * 0.5
	if m is KFSiege:
		_draw_siege(m as KFSiege, cx)
		return
	cx = floorf(cx)
	KFUISkin.plate(self, Rect2(cx - 44, 2, 88, 21))
	draw_texture(_tex["icon_flag_red"], Vector2(cx - 41, 6))
	draw_texture(_tex["icon_flag_blue"], Vector2(cx + 32, 6))
	KFPixelText.draw_big_centered(self, str(m.score[0]), Vector2(cx - 18, 5), KFTeams.COLORS[0].lightened(0.25), 2)
	KFPixelText.draw_big_centered(self, str(m.score[1]), Vector2(cx + 19, 5), KFTeams.COLORS[1].lightened(0.25), 2)
	KFPixelText.draw_big(self, ":", Vector2(cx, 9), TEXT)
	var secs: int = ceili(maxf(0.0, m.time_left))
	var clock: String = "%d:%02d" % [secs / 60, secs % 60]
	var label: String = clock
	var color: Color = TEXT
	if not m.has_flags:
		var duel: KFDuel = m as KFDuel
		label = "ROUND %d  %s" % [duel.round_number if duel != null else 1, clock]
		if secs <= 10:
			color = Color(1.0, 0.5, 0.4)
	elif m.phase == KFConquest.Phase.BUILD:
		label = "BUILD " + clock
		color = Color(0.7, 0.9, 1.0)
	elif m.phase == KFConquest.Phase.WAR and secs <= 30:
		color = Color(1.0, 0.5, 0.4)
	_clock_plate(label, cx, 24.0, color)
	if not m.has_flags:
		return
	for team: int in 2:
		if m.flag_state[team] != KFConquest.Flag.HOME:
			var icon: Texture2D = _tex["icon_flag_" + KFTeams.NAMES[team]]
			var x: float = cx - 58 if team == 0 else cx + 47
			if fmod(Time.get_ticks_msec() / 1000.0, 0.6) < 0.4:
				draw_texture(icon, Vector2(x, 8), Color(1, 1, 1, 0.9))


## The timer on its own small plate under the score, readable over clouds.
func _clock_plate(label: String, cx: float, y: float, color: Color) -> void:
	var w: float = KFPixelText.width_big(label) + 10.0
	KFUISkin.plate(self, Rect2(roundf(cx - w * 0.5), y, w, 12))
	KFPixelText.draw_big_centered(self, label, Vector2(cx, y + 3), color)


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
	cx = floorf(cx)
	var pct: int = roundi(100.0 * m.throne_hp() / maxf(1.0, m.throne_hp_max))
	var line1: String = "THRONE %d%%" % pct
	var line2: String = "TICKETS %d" % maxi(0, m.tickets)
	KFUISkin.plate(self, Rect2(cx - 64, 2, 128, 25))
	KFPixelText.draw_big(self, line1, Vector2(cx - 60, 5), GOLD)
	var tickets_w: float = KFPixelText.width(line2)
	KFPixelText.draw(self, line2, Vector2(cx + 60 - tickets_w, 6), KFTeams.COLORS[m.attackers()].lightened(0.35))
	KFUISkin.bar(self, Rect2(cx - 60, 16, 120, 7), pct / 100.0, KFTeams.COLORS[m.DEFENDERS])
	var secs: int = ceili(maxf(0.0, m.time_left))
	var clock: String = ("BUILD " if m.phase == KFConquest.Phase.BUILD else "") + "%d:%02d" % [secs / 60, secs % 60]
	var color: Color = Color(0.7, 0.9, 1.0) if m.phase == KFConquest.Phase.BUILD else (Color(1.0, 0.5, 0.4) if secs <= 30 else TEXT)
	_clock_plate(clock, cx, 28.0, color)


func _draw_feed() -> void:
	var y: float = 5.0
	for entry: Dictionary in _feed:
		var killer: KFPlayerSim = entry["killer"]
		var victim: KFPlayerSim = entry["victim"]
		var a: float = clampf(float(entry["t"]), 0.0, 1.0)
		var right: float = size.x - 21.0
		var vw: int = KFPixelText.width(victim.name)
		var icon: Texture2D = _tex["icon_kill"]
		var ix: float = right - vw - icon.get_width() - 2
		var kw: int = KFPixelText.width(killer.name) if killer != null else 0
		var left: float = ix - (kw + 2 if killer != null else 0)
		KFUISkin.plate(self, Rect2(left - 4, y - 3, right - left + 8, 11), 0.85 * a)
		KFPixelText.draw(self, victim.name, Vector2(right - vw, y), KFTeams.COLORS[victim.team].lightened(0.3) * Color(1, 1, 1, a))
		draw_texture(icon, Vector2(ix, y - 1), Color(1, 1, 1, a))
		if killer != null:
			KFPixelText.draw(self, killer.name, Vector2(ix - kw - 2, y), KFTeams.COLORS[killer.team].lightened(0.3) * Color(1, 1, 1, a))
		y += 12.0


## Big text on a ribbon across the screen (announcements, respawn timer).
func _ribbon_text(text: String, y: float, color: Color, alpha: float) -> void:
	var w: float = KFPixelText.width_big(text) * 2.0
	KFUISkin.ribbon(self, Vector2(size.x * 0.5, y + 7.0), w * 0.5 + 14.0, 22.0, alpha)
	KFPixelText.draw_big_centered(self, text, Vector2(size.x * 0.5, y), color, 2, true)
