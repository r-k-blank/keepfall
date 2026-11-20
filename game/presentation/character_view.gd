class_name KFCharacterView
extends Node2D
## One player on screen: an animated class sheet (Pixel Forge sheet + JSON),
## the Archer's bow rotated toward the aim, a carried flag, hit flashes and a
## small health bar over damaged characters.

const GEN: String = "res://game/assets/generated/"
const HEALTH_SHOW: float = 2.5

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
var _bow_textures: Array[AtlasTexture] = []
var _last_serial: int = -1
var _last_attack: int = 0
var _health_timer: float = 0.0
var _last_health: int = -1
var _player: KFPlayerSim
var _time: float = 0.0


func _ready() -> void:
	z_index = 3
	sprite = AnimatedSprite2D.new()
	sprite.centered = false
	add_child(sprite)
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
		for i: int in 3:
			var region: AtlasTexture = AtlasTexture.new()
			region.atlas = sheet
			region.region = Rect2(i * int(bs[0]), 0, int(bs[0]), int(bs[1]))
			_bow_textures.append(region)
		bow.texture = _bow_textures[0]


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
	if p.cls != _cls or p.team != _team:
		_apply_class(p.cls, p.team)
	visible = p.alive
	if not p.alive:
		_last_health = -1
		return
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


func _animate(p: KFPlayerSim) -> void:
	var wanted: String = _base_anim(p)
	var restart: bool = false
	match p.cls:
		KFClasses.KNIGHT:
			if p.shielding:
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
				wanted = "swing"
		KFClasses.ARCHER:
			if p.attack == KFCombat.Attack.STAB:
				wanted = "stab"
			elif p.charging and p.grounded and absf(p.vel.x) < 8.0:
				wanted = "draw"
		KFClasses.BUILDER:
			if p.swing_timer > 0.0 or p.attack == KFCombat.Attack.PICK:
				wanted = "swing"
	if p.action_serial != _last_serial or p.attack != _last_attack:
		restart = p.attack != KFCombat.Attack.NONE or wanted == "swing"
		_last_serial = p.action_serial
		_last_attack = p.attack
	if restart and sprite.sprite_frames.has_animation(wanted):
		sprite.play(wanted)
		sprite.frame = 0
	elif sprite.animation != wanted and sprite.sprite_frames.has_animation(wanted):
		var one_shot: bool = sprite.animation in ["slash", "power", "spin", "stab", "swing"] and sprite.is_playing()
		if not one_shot or wanted in ["block", "charge"]:
			sprite.play(wanted)
	sprite.speed_scale = 1.0
	if wanted == "run":
		sprite.speed_scale = clampf(absf(p.vel.x) / KFPlayerSim.RUN_SPEED, 0.4, 1.3)
	elif wanted == "climb":
		sprite.speed_scale = 1.0 if absf(p.vel.y) > 1.0 or absf(p.vel.x) > 1.0 else 0.0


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
	if p.hurt_flash > 0.0:
		c = Color(1.8, 1.2, 1.2)
	elif p.charging and p.cls == KFClasses.KNIGHT and p.charge >= KFCombat.POWER_CHARGE:
		var pulse: float = 0.5 + 0.5 * sin(_time * 30.0)
		c = Color(1.0 + 0.4 * pulse, 1.0 + 0.4 * pulse, 1.0 + 0.2 * pulse)
	if p.invuln > 0.0 and fmod(_time, 0.2) < 0.1:
		c.a = 0.45
	if p.stun > 0.25:
		c = c * Color(0.85, 0.85, 1.0)
	sprite.modulate = c
	bow.modulate = c
	if _last_health >= 0 and p.health < _last_health:
		_health_timer = HEALTH_SHOW
	_last_health = p.health
	_health_timer = maxf(0.0, _health_timer - delta)


func _sync_bow(p: KFPlayerSim) -> void:
	if _bow_textures.is_empty():
		return
	bow.visible = not p.climbing and p.attack != KFCombat.Attack.STAB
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
	bow.texture = _bow_textures[stage]
	var snapped: float = roundf(angle / (PI / 16.0)) * (PI / 16.0)
	var flip: bool = absf(wrapf(snapped, -PI, PI)) > PI * 0.5
	bow.flip_v = flip
	bow.rotation = snapped
	var pivot: Vector2 = _bow_pivot
	if p.facing < 0:
		pivot.x = -pivot.x - 1.0
	bow.position = pivot


## A short smear arc right after a blow lands: makes every swing readable.
func _draw_trail() -> void:
	var p: KFPlayerSim = _player
	if p.attack == KFCombat.Attack.NONE:
		return
	var spec: Dictionary = KFCombat.SPECS[p.attack]
	var since_hit: float = p.attack_t - float(spec["hit"])
	if since_hit < -0.03 or since_hit > 0.12:
		return
	var a: float = clampf(1.0 - since_hit / 0.12, 0.0, 1.0)
	var shoulder: Vector2 = Vector2(0, -12)
	var reach: float = float(spec["reach"])
	var f: float = float(p.facing)
	match p.attack:
		KFCombat.Attack.SPIN:
			draw_arc(shoulder, reach - 2.0, 0.0, TAU, 24, Color(1, 1, 1, 0.55 * a), 2.0)
		KFCombat.Attack.STAB, KFCombat.Attack.PICK:
			draw_line(shoulder + Vector2(f * 4.0, 0), shoulder + Vector2(f * reach, 0), Color(1, 1, 1, 0.6 * a), 1.0)
		_:
			var heavy: bool = p.attack == KFCombat.Attack.POWER
			var color: Color = Color(1.0, 0.92, 0.6, 0.75 * a) if heavy else Color(1, 1, 1, 0.65 * a)
			var start: float = -1.1 if f > 0.0 else PI + 1.1
			var end: float = 0.9 if f > 0.0 else PI - 0.9
			draw_arc(shoulder, reach - 3.0, start, end, 12, color, 3.0 if heavy else 2.0)
			draw_arc(shoulder, reach - 6.0, start, end, 12, Color(color, color.a * 0.4), 1.0)


func _draw() -> void:
	if _player == null or not _player.alive:
		return
	_draw_trail()
	if _health_timer <= 0.0 or _player.max_health <= 0:
		return
	var w: float = 12.0
	var y: float = -_anchor.y + 2.0
	var frac: float = clampf(float(_player.health) / _player.max_health, 0.0, 1.0)
	draw_rect(Rect2(-w * 0.5 - 1.0, y - 1.0, w + 2.0, 3.0), Color(0.1, 0.08, 0.15, 0.85))
	draw_rect(Rect2(-w * 0.5, y, w * frac, 1.0), KFTeams.COLORS[_player.team].lightened(0.15))
