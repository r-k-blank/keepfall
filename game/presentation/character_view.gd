class_name KFCharacterView
extends Node2D
## One player on screen: an animated class sheet (Pixel Forge sheet + JSON),
## the Archer's bow rotated toward the aim, a carried flag, hit flashes and a
## small health bar over damaged characters.

const GEN: String = "res://game/assets/generated/"
const HEALTH_SHOW: float = 2.5
const FLASH_SHADER: String = "res://game/presentation/flash.gdshader"
## Animations that play to their end once started.
const ONE_SHOTS: PackedStringArray = ["slash", "power", "spin", "stab", "swing", "hammer", "place", "throw", "land"]
const BOW_RELEASE: float = 0.16

static var _frames_cache: Dictionary = {}
static var _meta_cache: Dictionary = {}

var sprite: AnimatedSprite2D
var bow: Sprite2D
var flag: Sprite2D
var _cls: int = -1
var _team: int = -1
var _anchor: Vector2 = Vector2(12, 27)
var _frame_w: int = 24
var _bow_pivot: Vector2 = Vector2.ZERO
var _bow_center: Vector2 = Vector2.ZERO
var _bow_textures: Array[AtlasTexture] = []
var _last_serial: int = -1
var _last_attack: int = 0
var _health_timer: float = 0.0
var _last_health: int = -1
var _player: KFPlayerSim
var _time: float = 0.0
var _was_grounded: bool = true
var _fall_speed: float = 0.0
var _was_charging: bool = false
var _release: float = 0.0
## Hit stop: the animation holds for a moment when a blow lands.
var _freeze: float = 0.0
var _material: ShaderMaterial
## Set by the world view: the focused player cannot see this one (in leaves).
var concealed: bool = false
## Fall speed of a landing that happened this frame, else 0 (dust).
var landed: float = 0.0


func _ready() -> void:
	z_index = 3
	sprite = AnimatedSprite2D.new()
	sprite.centered = false
	add_child(sprite)
	_material = ShaderMaterial.new()
	_material.shader = load(FLASH_SHADER)
	sprite.material = _material
	bow = Sprite2D.new()
	bow.centered = true
	bow.visible = false
	add_child(bow)
	flag = Sprite2D.new()
	flag.visible = false
	flag.z_index = -1
	add_child(flag)


func setup(p: KFPlayerSim) -> void:
	_player = p
	_apply_class(p.cls, p.team)


func _apply_class(cls: int, team: int) -> void:
	_cls = cls
	_team = team
	var cls_name: String = KFClasses.NAMES[cls]
	var team_name: String = KFTeams.NAMES[team]
	var meta: Dictionary = _meta(cls_name)
	var size: Array = meta["frame_size"]
	_frame_w = int(size[0])
	var anchor: Array = meta["anchor"]
	_anchor = Vector2(float(anchor[0]), float(anchor[1]))
	sprite.sprite_frames = _frames(cls_name, team_name, meta)
	sprite.play("idle")
	_bow_textures.clear()
	bow.visible = false
	if meta.has("bow_pivot"):
		var pivot: Array = meta["bow_pivot"]
		_bow_pivot = Vector2(float(pivot[0]), float(pivot[1]))
		var sheet: Texture2D = load(GEN + "bow_%s.png" % team_name)
		var bs: Array = meta["bow_size"]
		for i: int in int(meta.get("bow_frames", 3)):
			var region: AtlasTexture = AtlasTexture.new()
			region.atlas = sheet
			region.region = Rect2(i * int(bs[0]), 0, int(bs[0]), int(bs[1]))
			_bow_textures.append(region)
		bow.texture = _bow_textures[0]
		var center: Array = meta["bow_center"]
		bow.centered = false
		_bow_center = Vector2(float(center[0]), float(center[1]))


static func _meta(cls_name: String) -> Dictionary:
	if not _meta_cache.has(cls_name):
		_meta_cache[cls_name] = JSON.parse_string(FileAccess.get_file_as_string(GEN + "%s.json" % cls_name))
	return _meta_cache[cls_name]


static func _frames(cls_name: String, team_name: String, meta: Dictionary) -> SpriteFrames:
	var key: String = cls_name + ":" + team_name
	if _frames_cache.has(key):
		return _frames_cache[key]
	var sheet: Texture2D = load(GEN + "%s_%s.png" % [cls_name, team_name])
	var size: Array = meta["frame_size"]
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
			region.region = Rect2(int(index) * int(size[0]), 0, int(size[0]), int(size[1]))
			frames.add_frame(anim_name, region)
	_frames_cache[key] = frames
	return frames


func sync(p: KFPlayerSim, delta: float, flag_texture: Texture2D) -> void:
	_time += delta
	_freeze = maxf(0.0, _freeze - delta)
	_release = maxf(0.0, _release - delta)
	if p.cls != _cls or p.team != _team:
		_apply_class(p.cls, p.team)
	visible = p.alive
	if not p.alive:
		_last_health = -1
		return
	_track_motion(p)
	position = p.prev_pos.lerp(p.pos, Engine.get_physics_interpolation_fraction()).round()
	var flip: bool = p.facing < 0
	sprite.flip_h = flip
	sprite.offset = Vector2(-(_frame_w - _anchor.x), -_anchor.y) if flip else -_anchor
	_animate(p)
	_tint(p, delta)
	_sync_bow(p)
	flag.visible = p.carrying >= 0 and flag_texture != null
	if flag.visible:
		flag.texture = flag_texture
		flag.flip_h = flip
		flag.offset = Vector2(-flag_texture.get_width() * 0.5 - p.facing * 4.0, -flag_texture.get_height() - 6.0)
	queue_redraw()


func _track_motion(p: KFPlayerSim) -> void:
	landed = 0.0
	if p.grounded and not _was_grounded and p.machine < 0:
		landed = _fall_speed
	if not p.grounded:
		_fall_speed = maxf(p.vel.y, 0.0)
	_was_grounded = p.grounded
	if _was_charging and not p.charging and p.cls == KFClasses.ARCHER:
		_release = BOW_RELEASE
	_was_charging = p.charging


## Holds the pose briefly; called for both sides of a hit.
func freeze(seconds: float) -> void:
	_freeze = maxf(_freeze, seconds)


func _animate(p: KFPlayerSim) -> void:
	var wanted: String = _base_anim(p)
	var restart: bool = false
	match p.cls:
		KFClasses.KNIGHT:
			if p.rush_timer > 0.0:
				wanted = "rush"
			elif p.shielding:
				wanted = "block"
			elif p.attack == KFCombat.Attack.SLASH:
				wanted = "slash"
			elif p.attack == KFCombat.Attack.POWER:
				wanted = "power"
			elif p.attack == KFCombat.Attack.SPIN:
				wanted = "spin"
			elif p.charging:
				wanted = "charge"
			elif p.swing_timer > 0.0:
				wanted = "throw"
		KFClasses.ARCHER:
			if p.attack == KFCombat.Attack.STAB:
				wanted = "stab"
			elif p.charging and p.grounded and absf(p.vel.x) < 8.0:
				wanted = "draw"
		KFClasses.BUILDER:
			if p.attack == KFCombat.Attack.PICK:
				wanted = "swing"
			elif p.swing_timer > 0.0:
				wanted = "hammer" if p.repair_timer > 0.0 else ("swing" if p.current_item() == KFItems.PICKAXE else "place")
	if p.machine >= 0:
		wanted = "crew"
	elif p.stun > 0.18 and p.attack == KFCombat.Attack.NONE:
		wanted = "hurt"
	elif landed > 150.0 and wanted == "idle":
		wanted = "land"
		restart = true
	if p.action_serial != _last_serial or p.attack != _last_attack:
		restart = p.attack != KFCombat.Attack.NONE or wanted in ["swing", "hammer", "place", "throw"]
		_last_serial = p.action_serial
		_last_attack = p.attack
	if restart and sprite.sprite_frames.has_animation(wanted):
		sprite.play(wanted)
		sprite.frame = 0
	elif sprite.animation != wanted and sprite.sprite_frames.has_animation(wanted):
		var one_shot: bool = String(sprite.animation) in ONE_SHOTS and sprite.is_playing()
		if sprite.animation == "land" and wanted == "run":
			one_shot = false
		if not one_shot or wanted in ["block", "charge", "hurt", "jump", "fall", "rush", "crew"]:
			sprite.play(wanted)
	sprite.speed_scale = 1.0
	if wanted == "run":
		sprite.speed_scale = clampf(absf(p.vel.x) / KFPlayerSim.RUN_SPEED, 0.4, 1.3)
	elif wanted == "climb":
		sprite.speed_scale = 1.0 if absf(p.vel.y) > 1.0 or absf(p.vel.x) > 1.0 else 0.0
	if _freeze > 0.0:
		sprite.speed_scale = 0.0


func _base_anim(p: KFPlayerSim) -> String:
	if p.climbing:
		return "climb"
	if not p.grounded:
		return "jump" if p.vel.y < 0.0 else "fall"
	if absf(p.vel.x) > 8.0:
		return "run"
	return "idle"


func _tint(p: KFPlayerSim, delta: float) -> void:
	var c: Color = Color.WHITE
	var flash: float = 0.0
	if p.hurt_flash > 0.0:
		flash = clampf(p.hurt_flash / 0.2, 0.0, 1.0) * 0.85
	elif p.charging and p.cls == KFClasses.KNIGHT and p.charge >= KFCombat.POWER_CHARGE:
		var pulse: float = 0.5 + 0.5 * sin(_time * 30.0)
		flash = 0.35 * pulse
	if p.invuln > 0.0 and fmod(_time, 0.2) < 0.1:
		c.a = 0.45
	if p.stun > 0.25:
		c = c * Color(0.85, 0.85, 1.0)
	if concealed:
		c.a *= 0.1
	_material.set_shader_parameter("flash", flash)
	sprite.modulate = c
	bow.modulate = c
	if _last_health >= 0 and p.health < _last_health:
		_health_timer = HEALTH_SHOW
	_last_health = p.health
	_health_timer = maxf(0.0, _health_timer - delta)


func _sync_bow(p: KFPlayerSim) -> void:
	if _bow_textures.is_empty():
		return
	bow.visible = p.attack != KFCombat.Attack.STAB and p.machine < 0 and (not p.climbing or p.charging)
	if not bow.visible:
		return
	var stage: int = 0
	var angle: float
	if p.charging:
		stage = 1 + mini(1, KFCombat.bow_stage(p.charge))
		var dir: Vector2 = p.aim_dir if p.aim_manual else Vector2(p.facing, -0.06)
		angle = dir.angle()
	else:
		angle = Vector2(p.facing, 0.7).angle()
		if _release > 0.0:
			stage = 3
			angle = (p.aim_dir if p.aim_dir.x * p.facing > 0.0 else Vector2(p.facing, 0.0)).angle()
	bow.texture = _bow_textures[stage]
	var snapped: float = roundf(angle / (PI / 16.0)) * (PI / 16.0)
	var flip: bool = absf(wrapf(snapped, -PI, PI)) > PI * 0.5
	bow.flip_v = flip
	bow.rotation = snapped
	bow.offset = -_bow_center if not flip else Vector2(-_bow_center.x, _bow_center.y - bow.texture.get_height())
	var pivot: Vector2 = _bow_pivot
	if p.facing < 0:
		pivot.x = -pivot.x - 1.0
	bow.position = pivot


func _draw() -> void:
	if _player == null or not _player.alive or concealed:
		return
	if _health_timer <= 0.0 or _player.max_health <= 0:
		return
	var w: float = 12.0
	var y: float = -32.0
	var frac: float = clampf(float(_player.health) / _player.max_health, 0.0, 1.0)
	draw_rect(Rect2(-w * 0.5 - 1.0, y - 1.0, w + 2.0, 3.0), Color(0.1, 0.08, 0.15, 0.85))
	draw_rect(Rect2(-w * 0.5, y, w * frac, 1.0), KFTeams.COLORS[_player.team].lightened(0.15))
