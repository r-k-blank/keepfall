extends Node
## Boot: session (simulation) -> pixel viewport + world view (presentation)
## -> UI -> input routing. The simulation steps at the fixed physics rate.
##
## User args (after `--`):
##   --seed=TEXT          map seed (default KEEPFALL)
##   --touch-ui           force the touch controls on desktop
##   --capture=PATH       save a screenshot after --frames=N simulation ticks, then quit
##   --demo=collapse      knock out the demo tower's base at tick 30
##   --demo=dig           hold the pickaxe aimed down (digs a shaft)
##   --demo=build         paint a wooden wall and a platform with line placement
##   --teleport=X,Y       start the player at cell X,Y (feet on that cell's top)

const DEFAULT_SEED: String = "KEEPFALL"

var session: KFSession
var pixel_view: KFPixelViewport
var world_view: KFWorldView
var ui: KFUIRoot
var input: KFInputRouter
var _args: Dictionary = {}
var _frames: int = 0
var _capturing: bool = false


func _ready() -> void:
	_args = _parse_args()
	session = KFSession.new()
	session.setup(String(_args.get("seed", DEFAULT_SEED)))
	if _args.has("teleport"):
		var parts: PackedStringArray = String(_args["teleport"]).split(",")
		if parts.size() == 2:
			session.players[0].pos = Vector2(int(parts[0]) * KFBlocks.TILE + 4, int(parts[1]) * KFBlocks.TILE)
	pixel_view = KFPixelViewport.new()
	add_child(pixel_view)
	world_view = KFWorldView.new()
	pixel_view.viewport.add_child(world_view)
	world_view.setup(session)
	var touch_enabled: bool = DisplayServer.is_touchscreen_available() or _args.has("touch-ui")
	ui = KFUIRoot.new()
	add_child(ui)
	ui.setup(pixel_view, world_view.terrain.terrain_texture, touch_enabled)
	ui.hud.show_fps = OS.is_debug_build()
	input = KFInputRouter.new()
	add_child(input)
	input.setup(pixel_view, ui)


func _physics_process(delta: float) -> void:
	var intent: KFIntent = input.build_intent(session.players[0])
	_run_demo(intent)
	var intents: Array[KFIntent] = [intent]
	session.step(delta, intents)
	world_view.consume(session.take_events())


func _process(_delta: float) -> void:
	ui.sync(session.players[0])
	_frames += 1
	# --frames counts simulation ticks so captures line up with --demo timing.
	if _args.has("capture") and not _capturing and session.tick >= int(_args.get("frames", 30)):
		_capturing = true
		_capture(String(_args["capture"]))


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if ui != null:
			ui.touch.cancel_all()


## Scripted inputs for automated captures; never active in normal play.
func _run_demo(intent: KFIntent) -> void:
	var demo: String = String(_args.get("demo", ""))
	var ground: int = floori(session.spawn.y / KFBlocks.TILE)
	match demo:
		"collapse":
			if session.tick == 30:
				session.remove_block(Vector2i(52, ground - 1))
				session.remove_block(Vector2i(53, ground - 1))
		"dig":
			intent.use_held = true
			intent.has_target = false
			intent.aim = Vector2(0.15, 1.0)
		"build":
			# Column 44 holds a tree on the default seed; the rest is in reach.
			if session.tick == 5:
				intent.select_slot = 1
			elif session.tick == 10:
				for y: int in range(ground - 1, ground - 5, -1):
					intent.line_cells.append(Vector2i(42, y))
				for x: int in range(43, 46):
					intent.line_cells.append(Vector2i(x, ground - 4))
			elif session.tick == 50:
				intent.select_slot = 4
			elif session.tick == 55:
				for y: int in range(ground - 1, ground - 5, -1):
					intent.line_cells.append(Vector2i(37, y))
			elif session.tick == 80:
				intent.select_slot = 3
			elif session.tick == 85:
				for x: int in range(38, 41):
					intent.line_cells.append(Vector2i(x, ground - 4))


func _capture(path: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var err: Error = image.save_png(path)
	print("capture %s -> %s" % [path, error_string(err)])
	get_tree().quit()


static func _parse_args() -> Dictionary:
	var out: Dictionary = {}
	for arg: String in OS.get_cmdline_user_args():
		if not arg.begins_with("--"):
			continue
		var body: String = arg.substr(2)
		var eq: int = body.find("=")
		if eq < 0:
			out[body] = true
		else:
			out[body.substr(0, eq)] = body.substr(eq + 1)
	return out
