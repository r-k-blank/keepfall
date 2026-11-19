extends SceneTree
## Run: Godot --headless --path . --script game/tests/test_hydraulics.gd

const Simulator = preload("res://game/core/hydraulics.gd")

var failures: int = 0
var checks: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_closed_and_indices()
	_test_gate_and_platform()
	_test_conservation_and_determinism()
	_test_save_restore()
	print("Hydraulics: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(description)


func _total(simulation: Simulator) -> int:
	var total: int = 0
	for basin: Dictionary in simulation.basins:
		total += int(basin["volume"])
	return total


func _valid_volumes(simulation: Simulator) -> bool:
	for basin: Dictionary in simulation.basins:
		if int(basin["volume"]) < 0 or int(basin["volume"]) > int(basin["capacity"]):
			return false
	return true


func _test_closed_and_indices() -> void:
	var simulation: Simulator = Simulator.new()
	for index: int in range(100):
		simulation.tick()
	_check(_total(simulation) == Simulator.INITIAL_VOLUME, "Closed valves must not lose water from a full reservoir")
	_check(int(simulation.basins[1]["volume"]) == 0 and int(simulation.basins[2]["volume"]) == 0, "Closed valves must not feed either branch")
	_check(simulation.gate_progress == 0.0 and not simulation.gate_open, "Gate must remain closed without wheel flow")
	_check(simulation.platform_ratio == 0.0, "Platform must remain down without supply")
	var before: Dictionary = simulation.serialize()
	simulation.set_valve(-1, true)
	simulation.set_valve(2, true)
	_check(not simulation.toggle_valve(99), "Invalid toggle should return false")
	_check(simulation.serialize() == before, "Invalid valve index must not change simulation")
	_check(simulation.toggle_valve(0), "First valid toggle should open the valve")
	_check(not simulation.toggle_valve(0), "Second valid toggle should close the valve")


func _test_gate_and_platform() -> void:
	var simulation: Simulator = Simulator.new()
	simulation.set_valve(0, true)
	for index: int in range(19):
		simulation.tick()
	_check(not simulation.gate_open, "Wheel gate must not open before the required work")
	_check(simulation.gate_progress > 0.9 and simulation.gate_progress < 1.0, "Gate should indicate near-completion")
	simulation.tick()
	_check(simulation.gate_open and simulation.gate_progress == 1.0, "Wheel should latch gate after 20 full-flow ticks")
	simulation.set_valve(0, false)
	for index: int in range(120):
		simulation.tick()
	_check(simulation.gate_open, "Closing supply must not close an already latched gate")

	simulation.reset()
	simulation.set_valve(1, true)
	for index: int in range(30):
		simulation.tick()
	_check(simulation.platform_ratio > 0.95, "Float route must independently raise the platform")
	_check(not simulation.gate_open and simulation.gate_progress == 0.0, "Float route must not perform wheel work")
	var high_ratio: float = simulation.platform_ratio
	simulation.set_valve(1, false)
	for index: int in range(10):
		simulation.tick()
	_check(simulation.platform_ratio < high_ratio and simulation.platform_ratio > 0.5, "Platform should lower gradually after its supply closes")
	for index: int in range(100):
		simulation.tick()
	_check(simulation.platform_ratio == 0.0, "Float outlet must eventually empty the basin")


func _test_conservation_and_determinism() -> void:
	var first: Simulator = Simulator.new()
	var second: Simulator = Simulator.new()
	var bounded: bool = true
	var conserved: bool = true
	var identical: bool = true
	for step: int in range(6000):
		if step % 17 == 0:
			first.toggle_valve(0)
			second.toggle_valve(0)
		if step % 29 == 0:
			first.toggle_valve(1)
			second.toggle_valve(1)
		first.tick()
		second.tick()
		bounded = bounded and _valid_volumes(first)
		conserved = conserved and _total(first) == Simulator.INITIAL_VOLUME + first.source_added - first.drained
		identical = identical and first.serialize() == second.serialize()
	_check(bounded, "All basin volumes must remain within capacity over 6000 mixed ticks")
	_check(conserved, "Water must be conserved after explicitly accounting for source and outlets")
	_check(identical, "Identical input schedules must produce identical states")
	_check(first.source_added > 0 and first.drained > 0, "Stress schedule must exercise both refill and drainage")

	# Long operation with both valves open exercises near-empty source sharing.
	first.reset()
	first.set_valve(0, true)
	first.set_valve(1, true)
	var both_received_flow: bool = false
	for step: int in range(2000):
		first.tick()
		if step > 100 and int(first.basins[2]["volume"]) > 0:
			both_received_flow = true
	_check(_valid_volumes(first), "Both open valves must not overdraw the source")
	_check(_total(first) == Simulator.INITIAL_VOLUME + first.source_added - first.drained, "Both-open steady state must conserve water")
	_check(both_received_flow and first.gate_open, "Both branches should receive water instead of the second being starved")


func _test_save_restore() -> void:
	var simulation: Simulator = Simulator.new()
	simulation.set_valve(1, true)
	for index: int in range(11):
		simulation.tick()
	var saved: Dictionary = simulation.serialize()
	var encoded: String = JSON.stringify(saved)
	var decoded: Variant = JSON.parse_string(encoded)
	var restored: Simulator = Simulator.new()
	_check(decoded is Dictionary and restored.restore(decoded), "A JSON round trip must restore a valid snapshot")
	_check(restored.serialize() == saved, "Restored canonical state must match saved state")
	_check(is_equal_approx(restored.platform_ratio, simulation.platform_ratio), "Derived platform height must be reconstructed")
	for index: int in range(100):
		simulation.tick()
		restored.tick()
	_check(restored.serialize() == simulation.serialize(), "Restored state must continue the same deterministic trajectory")

	# serialize() must not expose live simulation dictionaries.
	var detached: Dictionary = simulation.serialize()
	detached["basins"][0]["volume"] = 0
	_check(int(simulation.basins[0]["volume"]) != 0, "Mutating a snapshot must not mutate the simulation")

	var corruptions: Array[Dictionary] = []
	var bad: Dictionary = saved.duplicate(true)
	bad["version"] = 99
	corruptions.append(bad)
	bad = saved.duplicate(true)
	bad["basins"][2]["volume"] = 241
	corruptions.append(bad)
	bad = saved.duplicate(true)
	bad["basins"][0]["volume"] = -1
	corruptions.append(bad)
	bad = saved.duplicate(true)
	bad["valves"][0]["to"] = 9
	corruptions.append(bad)
	bad = saved.duplicate(true)
	bad["valves"][0]["open"] = "yes"
	corruptions.append(bad)
	bad = saved.duplicate(true)
	bad["gate_open"] = true
	corruptions.append(bad)
	bad = saved.duplicate(true)
	bad["drained"] = int(saved["drained"]) + 1
	corruptions.append(bad)
	bad = saved.duplicate(true)
	bad["total_ticks"] = 1.25
	corruptions.append(bad)
	bad = saved.duplicate(true)
	bad.erase("source_added")
	corruptions.append(bad)
	bad = saved.duplicate(true)
	bad["basins"] = "invalid"
	corruptions.append(bad)
	var stable_state: Dictionary = restored.serialize()
	for index: int in range(corruptions.size()):
		_check(not restored.restore(corruptions[index]), "Corrupt snapshot %d must be rejected" % index)
		_check(restored.serialize() == stable_state, "Rejected snapshot %d must leave current state untouched" % index)

	# Loading an open gate preserves its latch even after supply is turned off.
	simulation.reset()
	simulation.set_valve(0, true)
	for index: int in range(20):
		simulation.tick()
	simulation.set_valve(0, false)
	_check(restored.restore(simulation.serialize()), "A legitimately latched gate must restore")
	restored.tick()
	_check(restored.gate_open, "Restoring and then ticking must preserve the mechanical latch")
	restored.reset()
	_check(restored.serialize() == Simulator.new().serialize(), "Reset must reconstruct the initial deterministic state")
