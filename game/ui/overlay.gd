class_name KFOverlay
extends Control
## Modal screens: main menu, respawn class picker, pause and match results.
## Buttons work with the mouse (_gui_input) and with touch (registered in the
## touch router, which reports clicks). Both paths emit `pressed(id)`.

signal pressed(id: String)

enum Screen { NONE, MENU, DEAD, PAUSE, RESULTS, HELP }

const UI_DIR: String = "res://game/assets/generated/ui/"
const TEXT: Color = Color(0.98, 0.96, 0.9)
const DIM: Color = Color(0.73, 0.68, 0.6)
const GOLD: Color = Color(1.0, 0.84, 0.37)
const PANEL: Color = Color(0.14, 0.11, 0.15, 0.88)
const EDGE: Color = Color(0.48, 0.29, 0.18)
const EDGE_HI: Color = Color(1.0, 0.84, 0.37)

var screen: int = Screen.NONE
var router: KFTouchRouter
var session: KFSession
var player: KFPlayerSim
var chosen_class: int = KFClasses.KNIGHT
var difficulty: int = 1
var version: String = ""
## A match is running: show the pause button when no screen is open.
var in_match: bool = false
var sound_on: bool = true
var left_handed: bool = false
## One line under the title for network status and errors.
var status: String = ""
var profile: KFProfile
var rewards: Dictionary = {}
var _address: LineEdit
var _buttons: Dictionary = {}          # id -> Rect2
var _labels: Dictionary = {}           # id -> String
var _selected: Dictionary = {}         # id -> bool
var _hover: String = ""
var _class_icons: Array[Texture2D] = []
var _time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	for n: String in KFClasses.NAMES:
		_class_icons.append(load(UI_DIR + "class_%s.png" % n))


func show_screen(which: int) -> void:
	screen = which
	_layout()


func _process(delta: float) -> void:
	_time += delta
	if screen == Screen.DEAD and player != null and player.alive:
		show_screen(Screen.NONE)
	_layout()
	if router != null:
		var id: String = router.take_clicked()
		while id != "":
			_emit(id)
			id = router.take_clicked()
	queue_redraw()


func _has_point(point: Vector2) -> bool:
	if screen == Screen.DEAD or screen == Screen.NONE:
		return _button_at(point) != ""
	return true


func _gui_input(event: InputEvent) -> void:
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null:
		_hover = _button_at(motion.position)
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		var id: String = _button_at(button.position)
		if id != "":
			_emit(id)
		accept_event()


func _emit(id: String) -> void:
	if id.begins_with("class_"):
		chosen_class = int(id.trim_prefix("class_"))
	elif id == "difficulty":
		difficulty = (difficulty + 1) % KFBot.LEVELS.size()
	pressed.emit(id)


func _button_at(p: Vector2) -> String:
	for id: String in _buttons:
		if (_buttons[id] as Rect2).has_point(p):
			return id
	return ""


func _add(id: String, rect: Rect2, label: String, selected: bool = false) -> void:
	_buttons[id] = rect
	_labels[id] = label
	_selected[id] = selected


func _layout() -> void:
	_buttons.clear()
	_labels.clear()
	_selected.clear()
	var cx: float = floorf(size.x * 0.5)
	match screen:
		Screen.NONE:
			if in_match:
				_add("pause", Rect2(size.x - 15, 3, 12, 12), "II")
		Screen.MENU:
			# Laid out from the bottom up so short screens (216 px at scale 5) fit.
			var y: float = size.y - 26.0
			_add("sandbox", Rect2(cx - 104, y, 64, 14), "SANDBOX")
			_add("host", Rect2(cx - 34, y, 68, 14), "HOST LAN")
			_add("join", Rect2(cx + 40, y, 64, 14), "JOIN LAN")
			if _address != null and _address.visible:
				_add("connect_ip", Rect2(cx + 110, y, 50, 14), "CONNECT")
			else:
				_add("join_ip", Rect2(cx + 110, y, 50, 14), "JOIN IP")
			y -= 26.0
			_add("play", Rect2(cx - 104, y, 66, 22), "CONQUEST", true)
			_add("siege", Rect2(cx - 34, y, 68, 22), "SIEGE")
			_add("duel", Rect2(cx + 38, y, 66, 22), "DUEL 1V1")
			y -= 20.0
			_add("difficulty", Rect2(cx - 50, y, 100, 16), "BOTS: " + String(KFBot.LEVELS[difficulty]["name"]))
			_class_row(cx, y - 52.0)
			_add("sound", Rect2(size.x - 62, size.y - 18, 58, 14), "SOUND: " + ("ON" if sound_on else "OFF"))
			_add("help", Rect2(4, size.y - 18, 70, 14), "HOW TO PLAY")
		Screen.DEAD:
			_class_row(cx, 100.0)
			if in_match:
				_add("pause", Rect2(size.x - 15, 3, 12, 12), "II")
		Screen.PAUSE:
			_add("resume", Rect2(cx - 50, 96, 100, 20), "RESUME", true)
			_add("respawn", Rect2(cx - 50, 122, 100, 16), "STUCK? RESPAWN")
			_add("menu", Rect2(cx - 50, 144, 100, 16), "MAIN MENU")
			_add("sound", Rect2(cx - 50, 166, 100, 14), "SOUND: " + ("ON" if sound_on else "OFF"))
			_add("hand", Rect2(cx - 50, 184, 100, 14), "LEFT-HANDED: " + ("ON" if left_handed else "OFF"))
		Screen.HELP:
			_add("help_back", Rect2(cx - 40, size.y - 22, 80, 16), "GOT IT", true)
		Screen.RESULTS:
			_add("again", Rect2(cx - 104, size.y - 30, 100, 20), "PLAY AGAIN", true)
			_add("menu", Rect2(cx + 4, size.y - 30, 100, 20), "MAIN MENU")
	if router != null:
		router.buttons = _buttons.duplicate()
		router.modal = screen == Screen.MENU or screen == Screen.PAUSE or screen == Screen.RESULTS


func _class_row(cx: float, y: float) -> void:
	for c: int in KFClasses.COUNT:
		_add("class_%d" % c, Rect2(cx - 78 + c * 54, y, 48, 46), KFClasses.LABELS[c], c == chosen_class)


func _draw() -> void:
	match screen:
		Screen.MENU:
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.04, 0.08, 0.45))
			_text_big("KEEPFALL", Vector2(size.x * 0.5, 22), 5, GOLD)
			_text_center("BUILD. SIEGE. TOPPLE THEIR KEEP.", Vector2(size.x * 0.5, 54), TEXT)
			if status != "":
				_text_center(status, Vector2(size.x * 0.5, 64), GOLD)
			if _buttons.has("class_0"):
				_text_center("CHOOSE YOUR CLASS", Vector2(size.x * 0.5, (_buttons["class_0"] as Rect2).position.y - 11.0), DIM)
			_text_center(version, Vector2(size.x * 0.5, size.y - 9), DIM)
			_draw_profile_panel()
		Screen.DEAD:
			_text_center("NEXT LIFE AS", Vector2(size.x * 0.5, 90), DIM)
		Screen.PAUSE:
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.04, 0.08, 0.6))
			_text_big("PAUSED", Vector2(size.x * 0.5, 60), 3, TEXT)
		Screen.RESULTS:
			_draw_results()
		Screen.HELP:
			_draw_help()
	for id: String in _buttons:
		_draw_button(id)


func _draw_button(id: String) -> void:
	var r: Rect2 = _buttons[id]
	var selected: bool = _selected.get(id, false)
	var hot: bool = id == _hover
	draw_rect(r, PANEL if not selected else Color(0.24, 0.17, 0.12, 0.92))
	draw_rect(r.grow(-0.5), EDGE_HI if selected or hot else EDGE, false, 1.0)
	var label: String = _labels[id]
	if id.begins_with("class_"):
		var c: int = int(id.trim_prefix("class_"))
		var icon: Texture2D = _class_icons[c]
		var bob: float = roundf(sin(_time * 4.0)) if selected else 0.0
		draw_set_transform(Vector2(roundf(r.get_center().x - icon.get_width()), r.position.y + 5 + bob), 0.0, Vector2(2, 2))
		draw_texture(icon, Vector2.ZERO)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		_text_center(label, Vector2(r.get_center().x, r.end.y - 9), GOLD if selected else TEXT)
		return
	_text_center(label, Vector2(r.get_center().x, r.get_center().y - 2), GOLD if selected else TEXT)


func _draw_results() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.04, 0.08, 0.7))
	if session == null or session.mode == null:
		return
	var m: KFConquest = session.mode
	var my_team: int = player.team if player != null else 0
	var title: String = "DRAW"
	var color: Color = TEXT
	if m.winner >= 0:
		title = "VICTORY!" if m.winner == my_team else "DEFEAT"
		color = GOLD if m.winner == my_team else Color(0.9, 0.45, 0.4)
	_text_big(title, Vector2(size.x * 0.5, 14), 4, color)
	_text_big("%d : %d" % [m.score[0], m.score[1]], Vector2(size.x * 0.5, 40), 2, TEXT)
	if m.won_on_kills():
		var kills: Array[int] = m.team_kills()
		_text_center("WON ON KILLS %d : %d" % [kills[0], kills[1]], Vector2(size.x * 0.5, 54), DIM)
	var wide: bool = size.x >= 420.0 and not rewards.is_empty()
	var x0: float = floorf(size.x * 0.5 - 120) if not wide else 8.0
	if wide:
		_draw_rewards(size.x - 140.0, 62.0)
	var y: float = 62.0
	var cols: Array[float] = [0.0, 84.0, 140.0, 168.0, 196.0, 222.0]
	for i: int in 6:
		KFPixelText.draw(self, ["PLAYER", "CLASS", "K", "D", "CAPS", ""][i], Vector2(x0 + cols[i], y), DIM)
	y += 10.0
	var best: KFPlayerSim = _mvp()
	for team: int in 2:
		for p: KFPlayerSim in session.players:
			if p.team != team:
				continue
			var c: Color = KFTeams.COLORS[team].lightened(0.3 if p.id != (player.id if player != null else -1) else 0.6)
			KFPixelText.draw(self, p.name + (" (BOT)" if p.is_bot else ""), Vector2(x0 + cols[0], y), c)
			KFPixelText.draw(self, KFClasses.LABELS[p.cls], Vector2(x0 + cols[1], y), TEXT)
			KFPixelText.draw(self, str(p.kills), Vector2(x0 + cols[2], y), TEXT)
			KFPixelText.draw(self, str(p.deaths), Vector2(x0 + cols[3], y), TEXT)
			KFPixelText.draw(self, str(p.captures), Vector2(x0 + cols[4], y), TEXT)
			if p == best:
				KFPixelText.draw(self, "MVP", Vector2(x0 + cols[5], y), GOLD)
			y += 9.0
		y += 4.0


## A text box for a host address (internet play or a LAN without broadcast).
func show_address_entry(initial: String) -> void:
	if _address == null:
		_address = LineEdit.new()
		_address.placeholder_text = "HOST ADDRESS"
		_address.alignment = HORIZONTAL_ALIGNMENT_CENTER
		_address.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_URL
		add_child(_address)
	_address.text = initial
	_address.size = Vector2(120, 14)
	_address.position = Vector2(floorf(size.x * 0.5) + 75, size.y - 42)
	_address.add_theme_font_size_override("font_size", 9)
	_address.visible = true
	_address.grab_focus()


func hide_address_entry() -> void:
	if _address != null:
		_address.visible = false
		_address.release_focus()


func address_text() -> String:
	return _address.text.strip_edges() if _address != null else ""


## Three steps a stranger needs: build, break in, bring the flag home.
func _draw_help() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.04, 0.08, 0.82))
	_text_big("HOW TO PLAY", Vector2(size.x * 0.5, 10), 2, GOLD)
	var steps: Array = [
		["1. BUILD", "90 SECONDS BEHIND A BARRIER.", "BUILDERS RAISE TOWERS, GATES, WALLS."],
		["2. SIEGE", "BREAK THEIR GATE: CHARGED SLASHES,", "BOMBS, PICKAXES. ARROWS FROM AFAR."],
		["3. CAPTURE", "GRAB THEIR FLAG, BRING IT TO YOURS.", "3 CAPTURES WIN. MORE KILLS BREAK TIES."],
	]
	var y: float = 34.0
	for step: Array in steps:
		KFPixelText.draw(self, String(step[0]), Vector2(roundf(size.x * 0.5 - 90), y), GOLD)
		KFPixelText.draw(self, String(step[1]), Vector2(roundf(size.x * 0.5 - 90), y + 9), TEXT)
		KFPixelText.draw(self, String(step[2]), Vector2(roundf(size.x * 0.5 - 90), y + 17), TEXT)
		y += 30.0
	var tips: Array = [
		"KNIGHT: HOLD ATTACK TO CHARGE, SHIELD BLOCKS ARROWS",
		"ARCHER: HOLD, DRAG TO AIM, RELEASE. TAP = AUTO-AIM",
		"BUILDER: PICK A BLUEPRINT, TAP THE GROUND",
		"TEAM DOORS LET ONLY YOUR TEAM THROUGH",
		"JUMP AGAIN AGAINST A WALL TO CLIMB",
	]
	for tip: String in tips:
		_text_center(tip, Vector2(size.x * 0.5, y), DIM)
		y += 9.0


func _draw_profile_panel() -> void:
	if profile == null or size.x < 360:
		return
	var x: float = 6.0
	var y: float = 82.0
	var w: float = floorf(size.x * 0.5) - 92.0
	if w < 96.0:
		return
	draw_rect(Rect2(x - 2, y - 3, w + 4, 74), Color(0.1, 0.08, 0.14, 0.6))
	KFPixelText.draw(self, "LEVEL %d" % profile.level(), Vector2(x, y), GOLD)
	KFPixelText.draw(self, profile.title(), Vector2(x, y + 8), TEXT)
	var prog: Vector2i = profile.level_progress()
	draw_rect(Rect2(x, y + 16, w, 3), Color(0.2, 0.16, 0.22))
	draw_rect(Rect2(x, y + 16, w * float(prog.x) / maxf(1.0, prog.y), 3), GOLD)
	KFPixelText.draw(self, "DAILY QUESTS", Vector2(x, y + 24), DIM)
	var qy: float = y + 33
	for q: Dictionary in profile.quests:
		var done: bool = bool(q["done"])
		var line: String = KFProfile.quest_text(q)
		KFPixelText.draw(self, line, Vector2(x, qy), Color(0.6, 0.9, 0.6) if done else TEXT)
		var tally: String = "OK" if done else "%d/%d" % [int(q["progress"]), int(q["goal"])]
		KFPixelText.draw(self, tally, Vector2(x + w - KFPixelText.width(tally), qy + 7), GOLD if done else DIM)
		qy += 14


func _draw_rewards(x: float, y: float) -> void:
	if rewards.is_empty() or profile == null:
		return
	KFPixelText.draw(self, "REWARDS", Vector2(x, y), GOLD)
	var ly: float = y + 9
	for line: Array in rewards.get("lines", []):
		KFPixelText.draw(self, String(line[0]), Vector2(x, ly), TEXT)
		var value: String = "+%d" % int(line[1])
		KFPixelText.draw(self, value, Vector2(x + 128 - KFPixelText.width(value), ly), GOLD)
		ly += 8
	ly += 3
	var level_line: String = "LEVEL %d  %s" % [profile.level(), "LEVEL UP!" if bool(rewards.get("level_up", false)) else ""]
	KFPixelText.draw(self, level_line, Vector2(x, ly), GOLD)
	var prog: Vector2i = profile.level_progress()
	draw_rect(Rect2(x, ly + 8, 128, 3), Color(0.2, 0.16, 0.22))
	draw_rect(Rect2(x, ly + 8, 128.0 * float(prog.x) / maxf(1.0, prog.y), 3), GOLD)


func _mvp() -> KFPlayerSim:
	var best: KFPlayerSim = null
	var best_score: int = -1
	for p: KFPlayerSim in session.players:
		var score: int = p.captures * 5 + p.kills * 2 - p.deaths + p.blocks_placed / 10
		if score > best_score:
			best = p
			best_score = score
	return best


func _text_center(text: String, center: Vector2, color: Color) -> void:
	KFPixelText.draw(self, text, Vector2(roundf(center.x - KFPixelText.width(text) * 0.5), roundf(center.y)), color)


func _text_big(text: String, center: Vector2, factor: int, color: Color) -> void:
	var w: float = KFPixelText.width(text) * factor
	draw_set_transform(Vector2(roundf(center.x - w * 0.5), roundf(center.y)), 0.0, Vector2(factor, factor))
	KFPixelText.draw(self, text, Vector2.ZERO, color)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
