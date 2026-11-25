class_name KFOverlay
extends Control
## Modal screens: main menu, respawn class picker, pause and match results.
## Buttons work with the mouse (_gui_input) and with touch (registered in the
## touch router, which reports clicks). Both paths emit `pressed(id)`.
## Frames and buttons come from the Pixel Forge UI kit (KFUISkin).

signal pressed(id: String)

enum Screen { NONE, MENU, DEAD, PAUSE, RESULTS, HELP, REPORT }

const UI_DIR: String = "res://game/assets/generated/ui/"
const TEXT: Color = Color(0.98, 0.96, 0.9)
const DIM: Color = Color(0.73, 0.68, 0.6)
const GOLD: Color = Color(1.0, 0.84, 0.37)
const BAD: Color = Color(0.92, 0.42, 0.38)
const GOOD: Color = Color(0.6, 0.9, 0.55)
const MUSIC_CREDIT: String = "MUSIC CREATED IN COLLABORATION WITH ELEVENLABS"
const FLASH_TIME: float = 0.14
const FADE_TIME: float = 0.35
## Menu modes: id, title, subtitle, icon.
const MODES: Array = [
	["conquest", "CONQUEST", "3V3 CAPTURE FLAGS", "mode_conquest"],
	["siege", "SIEGE", "BREAK THE THRONE", "mode_siege"],
	["duel", "DUEL 1V1", "BEST OF 3 ROUNDS", "mode_duel"],
]
## Buttons drawn in the green "go" style.
const GO_BUTTONS: PackedStringArray = ["play", "resume", "again", "help_back", "report_back"]

var screen: int = Screen.NONE
var router: KFTouchRouter
var session: KFSession
var player: KFPlayerSim
var chosen_class: int = KFClasses.KNIGHT
var chosen_mode: String = "conquest"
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
## The TRAINING button glows until the player has trained once.
var suggest_training: bool = false
var low_quality: bool = false
## Lines for the TEST REPORT screen, filled by main.gd: [label, value].
var report: Array = []
var _address: LineEdit
var _buttons: Dictionary = {}          # id -> Rect2
var _labels: Dictionary = {}           # id -> String
var _selected: Dictionary = {}         # id -> bool
var _hover: String = ""
var _flash_id: String = ""
var _flash: float = 0.0
var _fade: float = 0.0
var _textures: Dictionary = {}
var _class_icons: Array[Texture2D] = []
var _time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	for n: String in KFClasses.NAMES:
		_class_icons.append(load(UI_DIR + "class_%s.png" % n))
	for key: String in ["logo", "mode_conquest", "mode_siege", "mode_duel", "icon_crown", "icon_sound_on",
			"icon_sound_off", "icon_flag_red", "icon_flag_blue", "icon_pick", "icon_sword", "icon_bp_tower"]:
		_textures[key] = load(UI_DIR + key + ".png")


func show_screen(which: int) -> void:
	screen = which
	_layout()


## Fades the whole screen in from black (called when a new world appears).
func fade_in() -> void:
	_fade = FADE_TIME


func _process(delta: float) -> void:
	_time += delta
	_flash = maxf(0.0, _flash - delta)
	_fade = maxf(0.0, _fade - delta)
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
	_flash_id = id
	_flash = FLASH_TIME
	if id.begins_with("class_"):
		chosen_class = int(id.trim_prefix("class_"))
	elif id.begins_with("mode_"):
		chosen_mode = id.trim_prefix("mode_")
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


# ------------------------------------------------------------------ layout
func _layout() -> void:
	_buttons.clear()
	_labels.clear()
	_selected.clear()
	var cx: float = floorf(size.x * 0.5)
	match screen:
		Screen.NONE:
			if in_match:
				_add("pause", Rect2(size.x - 16, 3, 13, 13), "II")
		Screen.MENU:
			_layout_menu(cx)
		Screen.DEAD:
			_class_row(cx, 114.0)
			if in_match:
				_add("pause", Rect2(size.x - 16, 3, 13, 13), "II")
		Screen.PAUSE:
			var y: float = _pause_rect().position.y + 30.0
			_add("resume", Rect2(cx - 56, y, 112, 20), "RESUME")
			_add("respawn", Rect2(cx - 56, y + 25, 112, 17), "STUCK? RESPAWN")
			_add("menu", Rect2(cx - 56, y + 46, 112, 17), "MAIN MENU")
			_add("sound", Rect2(cx - 56, y + 69, 112, 14), "SOUND: " + ("ON" if sound_on else "OFF"))
			_add("hand", Rect2(cx - 56, y + 86, 112, 14), "LEFT-HANDED: " + ("ON" if left_handed else "OFF"))
			_add("quality", Rect2(cx - 56, y + 103, 112, 14), "GRAPHICS: " + ("LOW" if low_quality else "HIGH"))
		Screen.HELP:
			_add("help_back", Rect2(cx - 40, size.y - 26, 80, 18), "GOT IT")
		Screen.REPORT:
			_add("report_back", Rect2(cx - 40, size.y - 26, 80, 18), "BACK")
		Screen.RESULTS:
			_add("again", Rect2(cx - 106, size.y - 28, 102, 22), "PLAY AGAIN")
			_add("menu", Rect2(cx + 4, size.y - 28, 102, 22), "MAIN MENU")
	if router != null:
		router.buttons = _buttons.duplicate()
		router.modal = screen == Screen.MENU or screen == Screen.PAUSE or screen == Screen.RESULTS


## Laid out from the bottom up so short screens (216 px at scale 5) fit.
func _layout_menu(cx: float) -> void:
	var y: float = size.y - 16.0
	_add("help", Rect2(4, y, 62, 13), "HOW TO PLAY")
	_add("sound", Rect2(size.x - 24, y, 20, 13), "")
	_add("report", Rect2(size.x - 66, y, 39, 13), "REPORT")
	var lan_x: float = cx - 108.0
	_add("training", Rect2(lan_x, y, 52, 13), "TRAINING", false)
	_add("host", Rect2(lan_x + 55, y, 52, 13), "HOST LAN")
	_add("join", Rect2(lan_x + 110, y, 52, 13), "JOIN LAN")
	if _address != null and _address.visible:
		_add("connect_ip", Rect2(lan_x + 165, y, 52, 13), "CONNECT", true)
	else:
		_add("join_ip", Rect2(lan_x + 165, y, 52, 13), "JOIN IP")
	y -= 28.0
	_add("play", Rect2(cx - 50, y, 100, 22), "PLAY")
	_add("difficulty", Rect2(cx + 56, y + 3, 60, 17), "BOTS\n" + String(KFBot.LEVELS[difficulty]["name"]))
	y -= 36.0
	for i: int in MODES.size():
		var spec: Array = MODES[i]
		_add("mode_" + String(spec[0]), Rect2(cx - 115 + i * 78, y, 74, 30), String(spec[1]), chosen_mode == String(spec[0]))
	_class_row(cx, y - 54.0)


func _class_row(cx: float, y: float) -> void:
	for c: int in KFClasses.COUNT:
		_add("class_%d" % c, Rect2(cx - 78 + c * 54, y, 48, 46), KFClasses.LABELS[c], c == chosen_class)


func _pause_rect() -> Rect2:
	var cx: float = floorf(size.x * 0.5)
	var h: float = 151.0
	return Rect2(cx - 68, floorf((size.y - h) * 0.5), 136, h)


# ------------------------------------------------------------------ drawing
func _draw() -> void:
	match screen:
		Screen.MENU:
			_draw_menu()
		Screen.DEAD:
			_text_center("NEXT LIFE AS", Vector2(size.x * 0.5, 105), TEXT)
		Screen.PAUSE:
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.04, 0.08, 0.55))
			var r: Rect2 = _pause_rect()
			KFUISkin.panel(self, r)
			KFPixelText.draw_big_centered(self, "PAUSED", Vector2(size.x * 0.5, r.position.y + 8), GOLD, 2, true)
		Screen.RESULTS:
			_draw_results()
		Screen.HELP:
			_draw_help()
		Screen.REPORT:
			_draw_report()
	for id: String in _buttons:
		_draw_button(id)
	if _fade > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.02, 0.04, _fade / FADE_TIME))


func _draw_menu() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.04, 0.08, 0.3))
	# darker towards the bottom, where the buttons are
	var bands: int = 10
	for i: int in bands:
		var h: float = 12.0
		draw_rect(Rect2(0, size.y - (bands - i) * h, size.x, h), Color(0.04, 0.03, 0.07, 0.05 * (i + 1)))
	var label_y: float = (_buttons["class_0"] as Rect2).position.y - 10.0 if _buttons.has("class_0") else 80.0
	var logo: Texture2D = _textures["logo"]
	var logo_y: float = roundf(maxf(2.0, (label_y - 50.0) * 0.4 + 2.0))
	draw_texture(logo, Vector2(roundf(size.x * 0.5 - logo.get_width() * 0.5), logo_y))
	_text_center("BUILD. SIEGE. TOPPLE THEIR KEEP.", Vector2(size.x * 0.5, logo_y + logo.get_height() + 2), TEXT)
	if status != "":
		_text_center(status, Vector2(size.x * 0.5, logo_y + logo.get_height() + 11), GOLD)
	var duel: bool = chosen_mode == "duel"
	_text_center("DUEL: KNIGHTS ONLY" if duel else "CHOOSE YOUR CLASS", Vector2(size.x * 0.5, label_y), GOLD if duel else DIM)
	KFPixelText.draw(self, version, Vector2(size.x - KFPixelText.width(version) - 4, 4), DIM)
	_draw_profile_panel(label_y - 2.0)


func _style_for(id: String, pressed_now: bool) -> String:
	if pressed_now:
		return "btn_down"
	if bool(_selected.get(id, false)):
		return "btn_sel"
	if id in GO_BUTTONS:
		return "btn_go"
	if id == _hover:
		return "btn_hot"
	return "btn"


func _draw_button(id: String) -> void:
	var r: Rect2 = _buttons[id]
	var pressed_now: bool = id == _flash_id and _flash > 0.0
	var selected: bool = bool(_selected.get(id, false))
	var dimmed: bool = id.begins_with("class_") and screen == Screen.MENU and chosen_mode == "duel"
	KFUISkin.frame(self, _style_for(id, pressed_now), r, Color(1, 1, 1, 0.55) if dimmed else Color.WHITE)
	var push: float = 1.0 if pressed_now else 0.0
	var label: String = _labels[id]
	if id.begins_with("class_"):
		var c: int = int(id.trim_prefix("class_"))
		var icon: Texture2D = _class_icons[c]
		var bob: float = roundf(sin(_time * 4.0)) if selected and not dimmed else 0.0
		draw_set_transform(Vector2(roundf(r.get_center().x - icon.get_width()), r.position.y + 5 + bob + push), 0.0, Vector2(2, 2))
		draw_texture(icon, Vector2.ZERO, Color(1, 1, 1, 0.5) if dimmed else Color.WHITE)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		_text_center(label, Vector2(r.get_center().x, r.end.y - 11 + push), TEXT if selected else (DIM if dimmed else TEXT))
		return
	if id.begins_with("mode_"):
		_draw_mode_card(id, r, push, selected)
		return
	if id == "sound" and label == "":
		var tex: Texture2D = _textures["icon_sound_on" if sound_on else "icon_sound_off"]
		draw_texture(tex, Vector2(roundf(r.get_center().x - tex.get_width() * 0.5), KFUISkin.text_top(r, tex.get_height(), pressed_now)))
		return
	if id == "training" and suggest_training and screen == Screen.MENU:
		var pulse: float = 0.5 + 0.5 * sin(_time * 5.0)
		draw_rect(r.grow(1.0), Color(GOLD, 0.25 + 0.5 * pulse), false, 1.0)
	if id == "pause":
		var py: float = r.position.y + 3 + push
		draw_rect(Rect2(r.position.x + 4, py, 2, 6), TEXT)
		draw_rect(Rect2(r.position.x + 7, py, 2, 6), TEXT)
		return
	if label.contains("\n"):
		var parts: PackedStringArray = label.split("\n")
		var top: float = KFUISkin.text_top(r, 11.0, pressed_now)
		_text_center(parts[0], Vector2(r.get_center().x, top), DIM if not selected else TEXT)
		_text_center(parts[1], Vector2(r.get_center().x, top + 6), GOLD)
		return
	var color: Color = TEXT
	if r.size.y >= 16.0:
		var factor: int = 2 if r.size.y >= 22.0 and KFPixelText.width_big(label) * 2 <= r.size.x - 12.0 else 1
		var th: float = KFPixelText.BIG_HEIGHT * factor
		KFPixelText.draw_big_centered(self, label, Vector2(r.get_center().x, KFUISkin.text_top(r, th, pressed_now)), color, factor)
	else:
		_text_center(label, Vector2(r.get_center().x, KFUISkin.text_top(r, 5.0, pressed_now)), color)


func _draw_mode_card(id: String, r: Rect2, push: float, selected: bool) -> void:
	var spec: Array = []
	for m: Array in MODES:
		if "mode_" + String(m[0]) == id:
			spec = m
	if spec.is_empty():
		return
	var icon: Texture2D = _textures[String(spec[3])]
	var title: String = String(spec[1])
	var title_w: float = KFPixelText.width_big(title)
	var block_w: float = icon.get_width() + 3.0 + title_w
	var x0: float = roundf(r.get_center().x - block_w * 0.5)
	var top: float = r.position.y + 5.0 + push
	draw_texture(icon, Vector2(x0, roundf(top + 3.5 - icon.get_height() * 0.5)))
	KFPixelText.draw_big(self, title, Vector2(x0 + icon.get_width() + 3.0, top), TEXT)
	_text_center(String(spec[2]), Vector2(r.get_center().x, r.position.y + 17.0 + push), TEXT if selected else DIM)


func _draw_results() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.04, 0.08, 0.7))
	if session == null or session.mode == null:
		return
	var m: KFConquest = session.mode
	if m is KFTraining:
		var minutes: int = int((m as KFTraining).elapsed) / 60
		var seconds: int = int((m as KFTraining).elapsed) % 60
		KFPixelText.draw_big_centered(self, "TRAINING COMPLETE", Vector2(size.x * 0.5, 40), GOLD, 2, true)
		_text_center("FINISHED IN %d:%02d. NOW TRY A REAL MATCH!" % [minutes, seconds], Vector2(size.x * 0.5, 64), TEXT)
		return
	var my_team: int = player.team if player != null else 0
	var title: String = "DRAW"
	var color: Color = TEXT
	if m.winner >= 0:
		title = "VICTORY!" if m.winner == my_team else "DEFEAT"
		color = GOLD if m.winner == my_team else BAD
	KFPixelText.draw_big_centered(self, title, Vector2(size.x * 0.5, 6), color, 3, true)
	var sub_y: float = 33.0
	if m is KFSiege:
		var siege: KFSiege = m as KFSiege
		var line: String = "THE THRONE FELL" if siege.winner == siege.attackers() else "THE THRONE STANDS"
		KFPixelText.draw_big_centered(self, line, Vector2(size.x * 0.5, sub_y), TEXT, 1, true)
	else:
		var flag_r: Texture2D = _textures["icon_flag_red"]
		var flag_b: Texture2D = _textures["icon_flag_blue"]
		var score_text: String = "%d : %d" % [m.score[0], m.score[1]]
		var sw: float = KFPixelText.width_big(score_text) * 2
		draw_texture(flag_r, Vector2(roundf(size.x * 0.5 - sw * 0.5 - flag_r.get_width() - 5), sub_y + 3))
		draw_texture(flag_b, Vector2(roundf(size.x * 0.5 + sw * 0.5 + 5), sub_y + 3))
		KFPixelText.draw_big_centered(self, score_text, Vector2(size.x * 0.5, sub_y), TEXT, 2, true)
	if m.won_on_kills():
		var kills: Array[int] = m.team_kills()
		_text_center("WON ON KILLS %d : %d" % [kills[0], kills[1]], Vector2(size.x * 0.5, 50), DIM)
	var wide: bool = size.x >= 420.0 and not rewards.is_empty()
	var table_w: float = 248.0
	var x0: float = floorf(size.x * 0.5 - table_w * 0.5) if not wide else 10.0
	var y: float = 60.0
	var rows: int = session.players.size()
	var table: Rect2 = Rect2(x0 - 6, y - 5, table_w + 12, 10 + rows * 9 + 4 + 8)
	KFUISkin.panel(self, table)
	if wide:
		_draw_rewards(Rect2(table.end.x + 8, table.position.y, size.x - table.end.x - 14, table.size.y))
	var cols: Array[float] = [10.0, 92.0, 148.0, 172.0, 196.0, 228.0]
	for i: int in 5:
		KFPixelText.draw(self, ["PLAYER", "CLASS", "K", "D", "CAPS"][i], Vector2(x0 + cols[i], y), DIM)
	y += 10.0
	var best: KFPlayerSim = _mvp()
	var me: int = player.id if player != null else -1
	var crown: Texture2D = _textures["icon_crown"]
	for team: int in 2:
		for p: KFPlayerSim in session.players:
			if p.team != team:
				continue
			var band: Color = Color(KFTeams.COLORS[team], 0.22 if p.id != me else 0.4)
			draw_rect(Rect2(x0 - 2, y - 2, table_w + 4, 9), band)
			var c: Color = KFTeams.COLORS[team].lightened(0.35 if p.id != me else 0.65)
			KFPixelText.draw(self, p.name + (" (BOT)" if p.is_bot else ""), Vector2(x0 + cols[0], y), c)
			KFPixelText.draw(self, KFClasses.LABELS[p.cls], Vector2(x0 + cols[1], y), TEXT)
			KFPixelText.draw(self, str(p.kills), Vector2(x0 + cols[2], y), TEXT)
			KFPixelText.draw(self, str(p.deaths), Vector2(x0 + cols[3], y), TEXT)
			KFPixelText.draw(self, str(p.captures), Vector2(x0 + cols[4], y), TEXT)
			if p == best:
				draw_texture(crown, Vector2(x0 + 1, y - 1))
				KFPixelText.draw(self, "MVP", Vector2(x0 + cols[5], y), GOLD)
			y += 9.0
		y += 2.0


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
	_address.position = Vector2(floorf(size.x * 0.5) + 83 - 60, size.y - 34)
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
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.04, 0.08, 0.6))
	var cx: float = floorf(size.x * 0.5)
	KFUISkin.panel(self, Rect2(cx - 116, 3, 232, size.y - 6))
	KFPixelText.draw_big_centered(self, "HOW TO PLAY", Vector2(cx, 10), GOLD, 2, true)
	var steps: Array = [
		["icon_bp_tower", "1. BUILD", "CHOP TREES, MINE IRON AND COAL.", "RAISE TOWERS, WALLS AND ENGINES."],
		["icon_sword", "2. SIEGE", "CREW CATAPULTS AND RAMS, LIGHT KEGS,", "SMASH THE GATE WITH HEAVY SLASHES."],
		["icon_flag_red", "3. CAPTURE", "GRAB THEIR FLAG, BRING IT TO YOURS.", "3 CAPTURES WIN. MORE KILLS BREAK TIES."],
	]
	var y: float = 32.0
	var x: float = cx - 100.0
	for step: Array in steps:
		var icon: Texture2D = _textures[String(step[0])]
		KFUISkin.plate(self, Rect2(x - 4, y - 2, 18, 18))
		draw_texture(icon, Vector2(roundf(x + 5 - icon.get_width() * 0.5), roundf(y + 7 - icon.get_height() * 0.5)))
		KFPixelText.draw_big(self, String(step[1]), Vector2(x + 20, y - 1), GOLD)
		KFPixelText.draw(self, String(step[2]), Vector2(x + 20, y + 9), TEXT)
		KFPixelText.draw(self, String(step[3]), Vector2(x + 20, y + 16), TEXT)
		y += 28.0
	var tips: Array = [
		"KNIGHT: HOLD ATTACK TO CHARGE, SHIELD BLOCKS ARROWS",
		"ARCHER: HOLD, AIM, RELEASE. CLIMB TREES AND HIDE",
		"BUILDER: PICK A PLAN OR ENGINE, TAP THE GROUND",
		"CUT A TREE AND IT FALLS ON WHOEVER STANDS THERE",
		"USE BUTTON (R): CREW YOUR TEAM'S SIEGE ENGINES",
	]
	draw_rect(Rect2(cx - 104, y - 3, 208, 1), Color(GOLD, 0.35))
	y += 2.0
	for tip: String in tips:
		_text_center(tip, Vector2(cx, y), DIM)
		y += 8.0
	_text_center(MUSIC_CREDIT, Vector2(cx, size.y - 36.0), Color(DIM, 0.75))


## Everything a playtester should send back, on one screen for a screenshot.
func _draw_report() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.04, 0.08, 0.7))
	var cx: float = floorf(size.x * 0.5)
	KFUISkin.panel(self, Rect2(cx - 116, 3, 232, size.y - 6))
	KFPixelText.draw_big_centered(self, "TEST REPORT", Vector2(cx, 10), GOLD, 2, true)
	var y: float = 32.0
	for line: Array in report:
		var label: String = String(line[0])
		if label == "":
			y += 4.0
			continue
		KFPixelText.draw(self, label, Vector2(cx - 104, y), DIM)
		var value: String = String(line[1])
		KFPixelText.draw(self, value, Vector2(cx + 104 - KFPixelText.width(value), y), TEXT)
		y += 8.0
	_text_center("TAKE A SCREENSHOT AND SEND IT TO THE DEVELOPER", Vector2(cx, size.y - 38.0), GOLD)


func _draw_profile_panel(top: float) -> void:
	if profile == null:
		return
	var x: float = 4.0
	var w: float = floorf(size.x * 0.5) - 125.0
	if w < 104.0:
		return
	var bottom: float = size.y - 22.0
	KFUISkin.panel(self, Rect2(x, top, w, bottom - top))
	var ix: float = x + 6.0
	var iw: float = w - 12.0
	var y: float = top + 6.0
	KFPixelText.draw_big(self, "LEVEL %d" % profile.level(), Vector2(ix, y), GOLD)
	KFPixelText.draw(self, profile.title(), Vector2(ix + iw - KFPixelText.width(profile.title()), y + 1), TEXT)
	var prog: Vector2i = profile.level_progress()
	KFUISkin.bar(self, Rect2(ix, y + 10, iw, 5), float(prog.x) / maxf(1.0, prog.y), GOLD)
	y += 21.0
	KFPixelText.draw(self, "DAILY QUESTS", Vector2(ix, y), DIM)
	draw_rect(Rect2(ix, y + 7, iw, 1), Color(GOLD, 0.25))
	y += 11.0
	for q: Dictionary in profile.quests:
		if y + 12.0 > bottom - 4.0:
			break
		var done: bool = bool(q["done"])
		KFPixelText.draw(self, KFProfile.quest_text(q), Vector2(ix, y), GOOD if done else TEXT)
		var goal: int = maxi(1, int(q["goal"]))
		var tally: String = "DONE" if done else "%d/%d" % [int(q["progress"]), goal]
		var tw: float = KFPixelText.width(tally)
		KFUISkin.bar(self, Rect2(ix, y + 7, iw - tw - 4, 4), 1.0 if done else float(q["progress"]) / goal, GOOD if done else GOLD)
		KFPixelText.draw(self, tally, Vector2(ix + iw - tw, y + 7), GOOD if done else DIM)
		y += 16.0


func _draw_rewards(area: Rect2) -> void:
	if rewards.is_empty() or profile == null:
		return
	KFUISkin.panel(self, area)
	var x: float = area.position.x + 6.0
	var w: float = area.size.x - 12.0
	KFPixelText.draw_big(self, "REWARDS", Vector2(x, area.position.y + 6), GOLD)
	var ly: float = area.position.y + 18.0
	for line: Array in rewards.get("lines", []):
		KFPixelText.draw(self, String(line[0]), Vector2(x, ly), TEXT)
		var value: String = "+%d XP" % int(line[1])
		KFPixelText.draw(self, value, Vector2(x + w - KFPixelText.width(value), ly), GOLD)
		ly += 8.0
	ly += 3.0
	var level_up: bool = bool(rewards.get("level_up", false))
	KFPixelText.draw(self, "LEVEL %d" % profile.level(), Vector2(x, ly), GOLD)
	if level_up:
		var pulse: Color = GOLD.lerp(TEXT, 0.5 + 0.5 * sin(_time * 6.0))
		KFPixelText.draw(self, "LEVEL UP!", Vector2(x + w - KFPixelText.width("LEVEL UP!"), ly), pulse)
	var prog: Vector2i = profile.level_progress()
	KFUISkin.bar(self, Rect2(x, ly + 8, w, 5), float(prog.x) / maxf(1.0, prog.y), GOLD)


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
