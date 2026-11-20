class_name KFDuel
extends KFConquest
## Duel: two Knights in a small arena, best of three rounds. No flags, no
## building, no respawns inside a round: a round ends when one side is down
## (or on time, by remaining health), then both reset after a short pause.

const ROUNDS_TO_WIN: int = 2
const ROUND_TIME: float = 60.0
const ROUND_PAUSE: float = 2.5

var round_number: int = 1
var pause: float = 0.0


func setup(owner: KFSession, meta: Dictionary, settings: Dictionary) -> void:
	var s: Dictionary = settings.duplicate()
	s["build_time"] = 0.0
	s["war_time"] = ROUND_TIME
	super.setup(owner, meta, s)
	has_flags = false


func combat_allowed() -> bool:
	return phase == Phase.WAR and pause <= 0.0


func respawn_time() -> float:
	return 999.0


func in_base(_p: KFPlayerSim) -> bool:
	return false


func can_build(_cell: Vector2i, _team: int) -> bool:
	return false


func constrain(_p: KFPlayerSim) -> void:
	pass


func blocks_projectile(_pos: Vector2) -> bool:
	return false


func drop_flag(p: KFPlayerSim) -> void:
	p.carrying = -1


func step(dt: float) -> void:
	if phase == Phase.ENDED:
		return
	var s: KFSession = session
	if pause > 0.0:
		pause -= dt
		if pause <= 0.0:
			_reset_round()
		return
	time_left -= dt
	var alive: Array[int] = [0, 0]
	var health: Array[int] = [0, 0]
	for p: KFPlayerSim in s.players:
		if p.alive:
			alive[p.team] += 1
			health[p.team] += p.health
	var round_winner: int = -2
	if alive[0] == 0 or alive[1] == 0:
		round_winner = -1 if alive[0] == alive[1] else (0 if alive[0] > 0 else 1)
	elif time_left <= 0.0:
		round_winner = -1 if health[0] == health[1] else (0 if health[0] > health[1] else 1)
	if round_winner == -2:
		return
	if round_winner >= 0:
		score[round_winner] += 1
	s.events.append({"type": "round_won", "team": round_winner, "round": round_number})
	if round_winner >= 0 and score[round_winner] >= ROUNDS_TO_WIN:
		_end(round_winner)
		return
	pause = ROUND_PAUSE


func _reset_round() -> void:
	var s: KFSession = session
	round_number += 1
	time_left = ROUND_TIME
	s.projectiles.clear()
	for p: KFPlayerSim in s.players:
		p.spawn_as(p.cls, s.respawn_point(p))
		p.invuln = 0.6
	s.events.append({"type": "round_start", "round": round_number})
