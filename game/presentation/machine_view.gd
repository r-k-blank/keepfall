class_name KFMachineView
extends Node2D
## One siege engine assembled from Pixel Forge parts (tools/pixelforge/machines.py):
## rolling wheels, the catapult's arm, the ballista's aiming bow, the ram's log.
## Everything is drawn facing right and mirrored by scale.

const GEN: String = "res://game/assets/generated/"
const ARM_REST: float = -PI - 0.2
const ARM_WOUND: float = -PI - 0.42
const ARM_THROWN: float = -0.85

static var _meta: Dictionary = {}

var machine: KFMachine
var _spec: Dictionary = {}
var _base: Texture2D
var _wheel: Texture2D
var _part: Texture2D
var _boulder: Texture2D
var _time: float = 0.0


func setup(source: KFMachine) -> void:
	machine = source
	z_index = 2
	if _meta.is_empty():
		_meta = JSON.parse_string(FileAccess.get_file_as_string(GEN + "machines.json"))
	var kind_name: String = KFMachine.NAMES[machine.kind]
	_spec = _meta[kind_name]
	_base = load(GEN + "%s_%s.png" % [kind_name, KFTeams.NAMES[machine.team]])
	_wheel = load(GEN + "wheel_%d.png" % int(_spec["wheel"]))
	match machine.kind:
		KFMachine.Kind.CATAPULT:
			_part = load(GEN + "catapult_arm.png")
			_boulder = load(GEN + "boulder.png")
		KFMachine.Kind.BALLISTA:
			_part = load(GEN + "ballista_bow.png")
		KFMachine.Kind.RAM:
			_part = load(GEN + "ram_log.png")


func sync(delta: float) -> void:
	_time += delta
	position = machine.prev_pos.lerp(machine.pos, Engine.get_physics_interpolation_fraction()).round()
	var flash: bool = machine.hit_flash > 0.0
	modulate = Color(1.6, 1.3, 1.3) if flash else Color.WHITE
	queue_redraw()


func _v(key: String) -> Vector2:
	var a: Array = _spec[key]
	return Vector2(float(a[0]), float(a[1]))


func _draw() -> void:
	var f: float = float(machine.facing)
	var shake: Vector2 = Vector2.ZERO
	if machine.charge > 0.0:
		shake.x = roundf(sin(_time * 40.0) * 0.5 * machine.charge)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(f, 1.0))
	if machine.kind == KFMachine.Kind.RAM:
		_draw_log()
	draw_texture(_base, _v("base") + shake)
	_draw_wheels(f)
	match machine.kind:
		KFMachine.Kind.CATAPULT:
			_draw_arm(f)
		KFMachine.Kind.BALLISTA:
			_draw_bow(f)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_bars()


func _draw_wheels(f: float) -> void:
	var size: Vector2 = _wheel.get_size()
	var turn: float = roundf(machine.roll / (size.x * 0.5) / (PI / 8.0)) * (PI / 8.0)
	for w: Array in _spec["wheels"]:
		draw_set_transform(Vector2(float(w[0]) * f, float(w[1])), turn * f, Vector2(f, 1.0))
		draw_texture(_wheel, -size * 0.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(f, 1.0))


func arm_angle() -> float:
	if machine.swing > 0.0:
		var k: float = 1.0 - machine.swing / KFMachine.SWING_TIME
		return lerpf(ARM_WOUND, ARM_THROWN, clampf(k * 2.4, 0.0, 1.0))
	if machine.reload > 0.0:
		var r: float = 1.0 - machine.reload / KFMachine.RELOAD[machine.kind]
		return lerpf(ARM_THROWN, ARM_REST, smoothstep(0.12, 0.95, r))
	return lerpf(ARM_REST, ARM_WOUND, machine.charge)


func _draw_arm(f: float) -> void:
	var pivot: Vector2 = _v("arm")
	var angle: float = snappedf(arm_angle(), PI / 24.0)
	draw_set_transform(Vector2(pivot.x * f, pivot.y), angle * f, Vector2(f, 1.0))
	draw_texture(_part, -_v("arm_pivot"))
	if machine.swing <= 0.0 and machine.reload < KFMachine.RELOAD[machine.kind] * 0.3:
		draw_texture(_boulder, Vector2(float(_spec["bucket"]) - 4.0, -6.0))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(f, 1.0))


func _draw_bow(f: float) -> void:
	var pivot: Vector2 = _v("bow")
	var local: Vector2 = Vector2(machine.aim.x * f, machine.aim.y)
	var angle: float = snappedf(local.angle(), PI / 24.0)
	var stage: int = 1
	if machine.reload > KFMachine.RELOAD[machine.kind] * 0.35:
		stage = 0
	elif machine.charge > 0.8:
		stage = 3
	elif machine.charge > 0.25:
		stage = 2
	var kick: float = -2.0 if machine.swing > KFMachine.SWING_TIME * 0.6 else 0.0
	draw_set_transform(Vector2(pivot.x * f, pivot.y), angle * f, Vector2(f, 1.0))
	draw_texture_rect_region(_part, Rect2(-_v("bow_pivot") + Vector2(kick, 0), Vector2(28, 21)), Rect2(stage * 28, 0, 28, 21))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(f, 1.0))


func _draw_log() -> void:
	var slide: float = 0.0
	if machine.swing > 0.0:
		var k: float = 1.0 - machine.swing / KFMachine.SWING_TIME
		slide = 9.0 * sin(clampf(k * 1.6, 0.0, 1.0) * PI * 0.5) if k < 0.6 else 9.0 * (1.0 - (k - 0.6) / 0.4)
	elif machine.reload > 0.0:
		slide = -3.0 * sin((1.0 - machine.reload / KFMachine.RELOAD[machine.kind]) * PI)
	draw_texture(_part, _v("log") + Vector2(roundf(slide), roundf(absf(slide) * -0.15)))


## Health when damaged, wind-up while charging.
func _draw_bars() -> void:
	var top: float = -KFMachine.SIZES[machine.kind].y - 13.0
	var max_hp: int = KFMachine.MAX_HP[machine.kind]
	if machine.hp < max_hp:
		draw_rect(Rect2(-9, top, 18, 3), Color(0.1, 0.08, 0.15, 0.85))
		draw_rect(Rect2(-8, top + 1, 16.0 * clampf(float(machine.hp) / max_hp, 0.0, 1.0), 1), KFTeams.COLORS[machine.team].lightened(0.15))
	if machine.charge > 0.0:
		draw_rect(Rect2(-9, top + 4, 18, 3), Color(0.1, 0.08, 0.15, 0.85))
		draw_rect(Rect2(-8, top + 5, 16.0 * machine.charge, 1), Color(1.0, 0.85, 0.35))
