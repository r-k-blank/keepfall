class_name PAHydraulics
extends RefCounted
## Deterministic, integer-volume hydraulics for authored gravity-fed channels.
## Call tick() exactly five times per game second, independently of rendering.
## Basin geometry belongs to the world renderer; this class owns only volumes.
## Valve 0 powers the wheel; valve 1 fills the float-platform basin.

const SAVE_VERSION: int = 1
const TICKS_PER_SECOND: int = 5
const SOURCE_REFILL: int = 4
const WHEEL_DRAIN: int = 12
const FLOAT_DRAIN: int = 3
const GATE_REQUIRED_VOLUME: int = 240
const INITIAL_VOLUME: int = 480
const MAX_SAVED_COUNTER: int = 1_000_000_000_000

var basins: Array[Dictionary] = []
var valves: Array[Dictionary] = []
var gate_open: bool = false
var gate_progress: float = 0.0
var platform_ratio: float = 0.0
var total_ticks: int = 0
var source_added: int = 0
var drained: int = 0
var wheel_work: int = 0


func _init() -> void:
	reset()


func reset() -> void:
	basins = [
		{"id": "reservoir", "volume": INITIAL_VOLUME, "capacity": 480},
		{"id": "wheel", "volume": 0, "capacity": 120},
		{"id": "float", "volume": 0, "capacity": 240},
	]
	valves = [
		{"id": "wheel", "open": false, "from": 0, "to": 1, "rate": 12},
		{"id": "float", "open": false, "from": 0, "to": 2, "rate": 12},
	]
	gate_open = false
	gate_progress = 0.0
	platform_ratio = 0.0
	total_ticks = 0
	source_added = 0
	drained = 0
	wheel_work = 0


func set_valve(index: int, open: bool) -> void:
	if index < 0 or index >= valves.size():
		return
	valves[index]["open"] = open


## Returns the resulting open state; invalid indices return false.
func toggle_valve(index: int) -> bool:
	if index < 0 or index >= valves.size():
		return false
	var next_state: bool = not bool(valves[index]["open"])
	set_valve(index, next_state)
	return next_state


func tick() -> void:
	# Source accounting records only water that actually fits into the reservoir.
	var reservoir_volume: int = int(basins[0]["volume"])
	var refill: int = mini(SOURCE_REFILL, int(basins[0]["capacity"]) - reservoir_volume)
	reservoir_volume += refill
	source_added += refill
	basins[0]["volume"] = reservoir_volume

	# Read all requests before transferring. When the source is nearly empty,
	# divide flow fairly rather than allowing the first valve to starve the other.
	var requested: PackedInt32Array = PackedInt32Array([0, 0])
	var allocated: PackedInt32Array = PackedInt32Array([0, 0])
	var total_requested: int = 0
	for index: int in range(valves.size()):
		var valve: Dictionary = valves[index]
		if not bool(valve["open"]):
			continue
		var target_index: int = int(valve["to"])
		var target: Dictionary = basins[target_index]
		var free_space: int = int(target["capacity"]) - int(target["volume"])
		requested[index] = mini(int(valve["rate"]), free_space)
		total_requested += requested[index]

	if total_requested <= reservoir_volume:
		allocated = requested.duplicate()
	elif total_requested > 0:
		var remaining: int = reservoir_volume
		for index: int in range(valves.size()):
			allocated[index] = floori(float(requested[index]) * float(reservoir_volume) / float(total_requested))
			remaining -= allocated[index]
		# At most one rounding unit per valve is left by proportional allocation.
		# Rotate the tie-breaker deterministically to avoid a permanent preference.
		for offset: int in range(valves.size()):
			var index: int = (total_ticks + offset) % valves.size()
			if remaining > 0 and allocated[index] < requested[index]:
				allocated[index] += 1
				remaining -= 1

	for index: int in range(valves.size()):
		var amount: int = allocated[index]
		var target_index: int = int(valves[index]["to"])
		basins[0]["volume"] = int(basins[0]["volume"]) - amount
		basins[target_index]["volume"] = int(basins[target_index]["volume"]) + amount

	# The wheel consumes flow; the mechanical gate latches open after four
	# seconds at full flow. Closing its valve can never trap the player again.
	var wheel_outflow: int = mini(WHEEL_DRAIN, int(basins[1]["volume"]))
	basins[1]["volume"] = int(basins[1]["volume"]) - wheel_outflow
	drained += wheel_outflow
	wheel_work = mini(GATE_REQUIRED_VOLUME, wheel_work + wheel_outflow)
	if wheel_work >= GATE_REQUIRED_VOLUME:
		gate_open = true

	# A slow, visible outlet lowers the platform after its supply is closed.
	var float_outflow: int = mini(FLOAT_DRAIN, int(basins[2]["volume"]))
	basins[2]["volume"] = int(basins[2]["volume"]) - float_outflow
	drained += float_outflow
	total_ticks += 1
	_refresh_derived_values()


func _refresh_derived_values() -> void:
	gate_progress = clampf(float(wheel_work) / float(GATE_REQUIRED_VOLUME), 0.0, 1.0)
	platform_ratio = clampf(float(basins[2]["volume"]) / float(basins[2]["capacity"]), 0.0, 1.0)


## A detached, JSON-safe snapshot. Progress and platform height are derived
## from canonical integer state when loading, never trusted as separate inputs.
func serialize() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"basins": basins.duplicate(true),
		"valves": valves.duplicate(true),
		"gate_open": gate_open,
		"wheel_work": wheel_work,
		"total_ticks": total_ticks,
		"source_added": source_added,
		"drained": drained,
	}


## Rejects unknown layouts, corrupt counters, inconsistent latches and broken
## conservation without changing any existing state. JSON numbers are accepted
## only when finite, nonnegative and exactly integral.
func restore(data: Dictionary) -> bool:
	if _read_integer(data.get("version"), SAVE_VERSION) != SAVE_VERSION:
		return false
	var saved_basins: Variant = data.get("basins")
	var saved_valves: Variant = data.get("valves")
	if not saved_basins is Array or not saved_valves is Array:
		return false
	if saved_basins.size() != 3 or saved_valves.size() != 2:
		return false

	var expected_ids: Array[String] = ["reservoir", "wheel", "float"]
	var expected_capacities: Array[int] = [480, 120, 240]
	var next_basins: Array[Dictionary] = []
	var total_volume: int = 0
	for index: int in range(3):
		var entry: Variant = saved_basins[index]
		if not entry is Dictionary or entry.get("id") != expected_ids[index]:
			return false
		var capacity: int = _read_integer(entry.get("capacity"), 480)
		var volume: int = _read_integer(entry.get("volume"), 480)
		if capacity != expected_capacities[index] or volume < 0 or volume > capacity:
			return false
		next_basins.append({"id": expected_ids[index], "volume": volume, "capacity": capacity})
		total_volume += volume

	var next_valves: Array[Dictionary] = []
	for index: int in range(2):
		var entry: Variant = saved_valves[index]
		if not entry is Dictionary:
			return false
		if entry.get("id") != expected_ids[index + 1]:
			return false
		if typeof(entry.get("open")) != TYPE_BOOL:
			return false
		if _read_integer(entry.get("from"), 2) != 0:
			return false
		if _read_integer(entry.get("to"), 2) != index + 1:
			return false
		if _read_integer(entry.get("rate"), 12) != 12:
			return false
		next_valves.append({
			"id": expected_ids[index + 1], "open": bool(entry["open"]),
			"from": 0, "to": index + 1, "rate": 12,
		})

	var next_work: int = _read_integer(data.get("wheel_work"), GATE_REQUIRED_VOLUME)
	var next_ticks: int = _read_integer(data.get("total_ticks"), MAX_SAVED_COUNTER)
	var next_added: int = _read_integer(data.get("source_added"), MAX_SAVED_COUNTER)
	var next_drained: int = _read_integer(data.get("drained"), MAX_SAVED_COUNTER)
	if next_work < 0 or next_ticks < 0 or next_added < 0 or next_drained < 0:
		return false
	if typeof(data.get("gate_open")) != TYPE_BOOL:
		return false
	var next_open: bool = bool(data["gate_open"])
	if next_open != (next_work == GATE_REQUIRED_VOLUME):
		return false
	if total_volume != INITIAL_VOLUME + next_added - next_drained:
		return false
	if next_added > next_ticks * SOURCE_REFILL or next_drained > next_ticks * (WHEEL_DRAIN + FLOAT_DRAIN):
		return false
	if next_work > next_drained or next_work > next_ticks * WHEEL_DRAIN:
		return false

	basins = next_basins
	valves = next_valves
	wheel_work = next_work
	gate_open = next_open
	total_ticks = next_ticks
	source_added = next_added
	drained = next_drained
	_refresh_derived_values()
	return true


func _read_integer(value: Variant, maximum: int) -> int:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return -1
	var number: float = float(value)
	if not is_finite(number) or number < 0.0 or number > float(maximum) or number != floor(number):
		return -1
	return int(value)
