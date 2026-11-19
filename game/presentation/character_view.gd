class_name KFCharacterView
extends AnimatedSprite2D
## Animated character built from a Pixel Forge sheet and its JSON metadata.

const META_PATH: String = "res://game/assets/generated/builder.json"
const SHEET_PATTERN: String = "res://game/assets/generated/builder_%s.png"

var _anchor: Vector2 = Vector2(12, 27)
var _frame_w: int = 24
var _last_serial: int = -1


func setup(team: String) -> void:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(META_PATH))
	var sheet: Texture2D = load(SHEET_PATTERN % team)
	var size: Array = meta["frame_size"]
	_frame_w = int(size[0])
	var frame_h: int = int(size[1])
	var anchor: Array = meta["anchor"]
	_anchor = Vector2(float(anchor[0]), float(anchor[1]))
	var frames: SpriteFrames = SpriteFrames.new()
	frames.remove_animation("default")
	var animations: Dictionary = meta["animations"]
	for anim_name: String in animations:
		var spec: Dictionary = animations[anim_name]
		frames.add_animation(anim_name)
		frames.set_animation_speed(anim_name, float(spec["fps"]))
		frames.set_animation_loop(anim_name, bool(spec["loop"]))
		for index: Variant in spec["frames"]:
			var region: AtlasTexture = AtlasTexture.new()
			region.atlas = sheet
			region.region = Rect2(int(index) * _frame_w, 0, _frame_w, frame_h)
			frames.add_frame(anim_name, region)
	sprite_frames = frames
	centered = false
	offset = -_anchor
	z_index = 3
	play("idle")


func sync(p: KFPlayerSim) -> void:
	position = p.pos.round()
	flip_h = p.facing < 0
	offset = Vector2(-(_frame_w - _anchor.x), -_anchor.y) if flip_h else -_anchor
	var wanted: String = "idle"
	if p.swing_timer > 0.0:
		wanted = "swing"
	elif p.climbing:
		wanted = "climb"
	elif not p.grounded:
		wanted = "jump" if p.vel.y < 0.0 else "fall"
	elif absf(p.vel.x) > 8.0:
		wanted = "run"
	if wanted == "swing" and p.action_serial != _last_serial:
		_last_serial = p.action_serial
		play("swing")
		frame = 0
	elif animation != wanted and not (animation == "swing" and wanted == "swing"):
		play(wanted)
	speed_scale = 1.0
	if wanted == "run":
		speed_scale = clampf(absf(p.vel.x) / KFPlayerSim.RUN_SPEED, 0.4, 1.2)
	elif wanted == "climb":
		speed_scale = 1.0 if absf(p.vel.y) > 1.0 or absf(p.vel.x) > 1.0 else 0.0
